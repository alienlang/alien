// [Alien pure view (go) | 326 fns, 0 structs | 0 effectful]
// effects: pmap=2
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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

// Maps one capability name to its bitmask (`io`=1, `fs-ro`=2, `fs-rw`=4, `fs`=6, `net`=8, `exec`=16,
// `actors`=32, `jit`=64, `try`=128, `dyn`=256, `ffi`=512; composites `io+ffi`, `io+fs-ro`, `io+fs-rw` OR theirs).
func xaCapOneMask(c any) any {
	return xaStrCase(
		c,
		"io"(1),
		"fs-ro"(2),
		"fs-rw"(4),
		"fs"(6),
		"net"(8),
		"exec"(16),
		"actors"(32),
		"jit"(64),
		"try"(128),
		"dyn"(256),
		"ffi"(512),
		"io+ffi"(513),
		"io+fs-ro"(3),
		"io+fs-rw"(5),
		t(0),
	)
}

// Folds a list of capability names into a combined capability bitmask.
func xaCapsToMaskLoop(caps any, acc any) any {
	if (caps == nil) {
		return acc
	} else {
		return xaCapsToMaskLoop(alTail(caps), (acc | xaCapOneMask(alHead(caps))))
	}
}

// Converts a list of capability name strings into a single integer bitmask.
func xaCapsToMask(caps any) any {
	return xaCapsToMaskLoop(caps, 0)
}

// Decodes a capability bitmask back into its ordered list of capability name strings.
func xaMaskToCaps(mask any) any {
	c9 := func() any { if (!(alEqual((mask & 512), 0))) { return []any{"ffi"} }; return nil }()
	c8 := func() any { if (!(alEqual((mask & 256), 0))) { return alCons("dyn", c9) }; return c9 }()
	c7 := func() any { if (!(alEqual((mask & 128), 0))) { return alCons("try", c8) }; return c8 }()
	c6 := func() any { if (!(alEqual((mask & 64), 0))) { return alCons("jit", c7) }; return c7 }()
	c5 := func() any { if (!(alEqual((mask & 32), 0))) { return alCons("actors", c6) }; return c6 }()
	c4 := func() any { if (!(alEqual((mask & 16), 0))) { return alCons("exec", c5) }; return c5 }()
	c3 := func() any { if (!(alEqual((mask & 8), 0))) { return alCons("net", c4) }; return c4 }()
	c2 := func() any { if (!(alEqual((mask & 4), 0))) { return alCons("fs-rw", c3) }; return c3 }()
	c1 := func() any { if (!(alEqual((mask & 2), 0))) { return alCons("fs-ro", c2) }; return c2 }()
	if (!(alEqual((mask & 1), 0))) {
		return alCons("io", c1)
	} else {
		return c1
	}
}

// Inserts a non-nil string into a small deduplicated capability/callee list.
func xaFncapAddCap(c any, acc any) any {
	if (c == nil) {
		return acc
	} else if stringp(c) {
		if alTruthy(xaStrInListP(c, acc)) {
			return acc
		} else {
			return alCons(c, acc)
		}
	} else if alTruthy(xaFncapCapMemberP(c, acc)) {
		return acc
	} else {
		return alCons(c, acc)
	}
}

// Structural membership test for a non-string capability item, so an instantiated call-site effect
// variable `("euv" e)` merges into an effect union without tripping the string-only fast path.
func xaFncapCapMemberP(c any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), c) {
		return true
	} else {
		return xaFncapCapMemberP(c, alTail(xs))
	}
}

// Unions two deduplicated string lists used during per-function capability and escape scanning.
func xaFncapUnionCaps(cs any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		return xaFncapUnionCaps(alTail(cs), xaFncapAddCap(alHead(cs), acc))
	}
}

// Separates `"dyn"` from concrete capability names in a function's declared capability list.
func xaFncapSplitDyn(cs any, hasdyn any, acc any) any {
	if (cs == nil) {
		return alCons(hasdyn, reverse(acc))
	} else if alEqual(alHead(cs), "dyn") {
		return xaFncapSplitDyn(alTail(cs), true, acc)
	} else {
		return xaFncapSplitDyn(alTail(cs), hasdyn, alCons(alHead(cs), acc))
	}
}

// Looks up an external `.xao2` function's recorded capability bitmask under `" ?xc <name>"` in `globs`.
func xaFncapExtLookup(nm any, globs any) any {
	if (globs == nil) {
		return nil
	} else {
		h1 := xaSbGet(alCat(" ?xc ", stringDowncase(nm)), globs)
		if ((h1 == nil) == nil) {
			return h1
		} else {
			return xaSbGet(alCat(" ?xc ", nm), globs)
		}
	}
}

// Pushes all test and body expressions of `cond` clauses onto the per-function capability scan stack.
func xaFncapPushCond(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		s1 := func() any { if pairp(cl) { return xaPushExprsWith(bnd, stk, cl) }; return stk }()
		return xaFncapPushCond(alTail(cls), bnd, s1)
	}
}

// Pushes all `case` clause bodies onto the per-function capability scan stack.
func xaFncapPushCase(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		s1 := func() any { if pairp(cl) { return xaPushExprsWith(bnd, stk, alTail(cl)) }; return stk }()
		return xaFncapPushCase(alTail(cls), bnd, s1)
	}
}

// Pushes `let` initializer RHS expressions onto the per-function capability scan stack.
func xaFncapPushLetRhss(bnds any, bnd any, stk any) any {
	if (bnds == nil) {
		return stk
	} else {
		b := alHead(bnds)
		s1 := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), bnd), stk) }; return stk }()
		return xaFncapPushLetRhss(alTail(bnds), bnd, s1)
	}
}

// Sequentially pushes `let*` initializer RHSs while extending lexical shadowing `bnd` for capability scanning.
func xaFncapPushLetstar(bnds any, bnd any, stk any) any {
	if (bnds == nil) {
		return alCons(bnd, stk)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return xaFncapPushLetstar(alTail(bnds), bnd, stk)
		} else {
			s1 := alCons(alCons(nth(1, b), bnd), stk)
			nm := alStr(xaMacBndVar(b))
			return xaFncapPushLetstar(alTail(bnds), xaAvlPut(nm, true, bnd), s1)
		}
	}
}

// Scan state: (caps_mask calset callist ind effesc escfns esclams pmapfns pmaplams escbis hasu targs evars)
// Allocates an empty 13-slot capability scan state seeded with initial capability mask `caps0`.
func xaFncapStNew(caps0 any) any {
	return []any{caps0, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0, nil, nil}
}

// Sets a required capability's bit in slot 0 of the capability scan state.
func xaFncapStCap(st any, rc any) any {
	if (rc == nil) {
		return st
	} else {
		cm := xaCapOneMask(rc)
		oldm := nth(0, st)
		if alEqual((oldm & cm), cm) {
			return st
		} else {
			return []any{
				(oldm | cm),
				nth(1, st),
				nth(2, st),
				nth(3, st),
				nth(4, st),
				nth(5, st),
				nth(6, st),
				nth(7, st),
				nth(8, st),
				nth(9, st),
				nth(10, st),
				nth(11, st),
				nth(12, st),
			}
		}
	}
}

// Bitwise-ORs a capability bitmask directly into slot 0 of the capability scan state.
func xaFncapStMask(st any, mask any) any {
	oldm := nth(0, st)
	if alEqual((oldm & mask), mask) {
		return st
	} else {
		return []any{
			(oldm | mask),
			nth(1, st),
			nth(2, st),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			nth(10, st),
			nth(11, st),
			nth(12, st),
		}
	}
}

// Unions invoked polymorphic effect variable names `evs` into slot 12 (`evars`) of the capability scan state.
func xaFncapStEvars(st any, evs any) any {
	if (evs == nil) {
		return st
	} else {
		return []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			nth(10, st),
			nth(11, st),
			xaFncapUnionCaps(evs, nth(12, st)),
		}
	}
}

// Records a typed-effect call-site argument entry in slot 11 (`targs`) of the capability scan state.
func xaFncapStTarg(st any, item any) any {
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		nth(7, st),
		nth(8, st),
		nth(9, st),
		nth(10, st),
		alCons(item, nth(11, st)),
		nth(12, st),
	}
}

// Records a direct user-function call dependency in slots 1–2 of the capability scan state.
func xaFncapStCallee(st any, hn any) any {
	if (!(xaSbHasP(hn, nth(1, st)) == nil)) {
		return st
	} else {
		return []any{
			nth(0, st),
			xaAvlPut(hn, true, nth(1, st)),
			alCons(hn, nth(2, st)),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			nth(10, st),
			nth(11, st),
			nth(12, st),
		}
	}
}

// Marks slot 3 (`ind`) when a function performs an indirect/dynamic closure call whose target carries no
// tracked effect; `t` always wins over an earlier effect-tracked `'tracked` marker.
func xaFncapStInd(st any) any {
	if alEq(nth(3, st), true) {
		return st
	} else {
		return []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			true,
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			nth(10, st),
			nth(11, st),
			nth(12, st),
		}
	}
}

// Marks slot 3 (`ind`) as an EFFECT-TRACKED dynamic closure call: the target's effect is published by a
// type the effect checker already charges the caller for (a callback read out of an `(Router !e)` field,
// say), so `!dyn` isolation does not have to cover it even when the module has escaping effectful closures.
func xaFncapStIndTracked(st any) any {
	if (nth(3, st) == nil) {
		return []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			alSym("tracked"),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			nth(10, st),
			nth(11, st),
			nth(12, st),
		}
	} else {
		return st
	}
}

// Joins two indirection markers: an untracked call (`t`) wins over an effect-tracked one (`'tracked`),
// which wins over no indirection at all.
func xaFncapIndJoin(a any, b any) any {
	if (alEq(a, true) || alEq(b, true)) {
		return true
	} else if ((a == nil) && (b == nil)) {
		return nil
	} else if (((a == nil) || alEq(a, alSym("tracked"))) && ((b == nil) || alEq(b, alSym("tracked")))) {
		return alSym("tracked")
	} else {
		return true
	}
}

// Records an effectful builtin escaping as a first-class value (setting `effesc`, `caps_mask`, and `escbis`).
func xaFncapStEscbi(st any, nm any, rc any) any {
	nc := (nth(0, st) | xaCapOneMask(rc))
	nb := xaFncapAddCap(nm, nth(9, st))
	return []any{
		nc,
		nth(1, st),
		nth(2, st),
		nth(3, st),
		true,
		nth(5, st),
		nth(6, st),
		nth(7, st),
		nth(8, st),
		nb,
		nth(10, st),
		nth(11, st),
		nth(12, st),
	}
}

// Records an effect-carrying parameter or binding escaping as a first-class value: same bookkeeping as
// `xa-fncap-st-escbi`, but tagged so the `!dyn` diagnostic does not call it an effectful builtin.
func xaFncapStEscpv(st any, nm any, rc any) any {
	return xaFncapStEscbi(st, alCat(" ?pv ", nm), rc)
}

// Records a user function escaping as a first-class value in `escfns` (slot 5) for post-fixpoint effect checks.
func xaFncapStEscfn(st any, nm any) any {
	nf := xaFncapAddCap(nm, nth(5, st))
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nf,
		nth(6, st),
		nth(7, st),
		nth(8, st),
		nth(9, st),
		nth(10, st),
		nth(11, st),
		nth(12, st),
	}
}

// Records an escaping `lambda` `(bnd body)` in `esclams` (slot 6) for deferred nested effect analysis.
func xaFncapStEsclam(st any, nbnd any, lbody any) any {
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nth(5, st),
		alCons([]any{nbnd, lbody}, nth(6, st)),
		nth(7, st),
		nth(8, st),
		nth(9, st),
		nth(10, st),
		nth(11, st),
		nth(12, st),
	}
}

// Records a user function passed as a parallel worker (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) for
// purity verification.
func xaFncapStPmapfn(st any, nm any) any {
	np := xaFncapAddCap(nm, nth(7, st))
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		np,
		nth(8, st),
		nth(9, st),
		nth(10, st),
		nth(11, st),
		nth(12, st),
	}
}

// Records an inline lambda passed as a parallel worker in `pmaplams` (slot 8) for worker-purity verification.
func xaFncapStPmaplam(st any, nbnd any, lbody any) any {
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		nth(7, st),
		alCons([]any{nbnd, lbody}, nth(8, st)),
		nth(9, st),
		nth(10, st),
		nth(11, st),
		nth(12, st),
	}
}

// Sets bitmask flags in `hasu` (slot 10): bit 1 marks real uniqueness/arena use, bit 2 marks a typed
// `let`/`let*`/`lambda`/`bind` annotation wrapper requiring `xa-gtyp-check-mod-lim` and post-typecheck stripping.
func xaFncapStUniqBit(st any, bit any) any {
	old := nth(10, st)
	if ((old & bit) == bit) {
		return st
	} else {
		return []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
			(old | bit),
			nth(11, st),
			nth(12, st),
		}
	}
}

// Sets bit 1 of `hasu` (slot 10) when `__xa_uniq`, `with-arena`, or a `!T` lambda param is encountered to
// trigger uniqueness checking.
func xaFncapStUniq(st any) any {
	return xaFncapStUniqBit(st, 1)
}

// Parses a raw parameter type as an explicit effect-annotated `(fn (A ...) R eff)` (unwrapping `(? ...)`), returning `("eff" mask evars)` or `nil`.
func xaFncapRawtFnEff(rawt any) any {
	if (pairp(rawt) &&
		alTruthy(xaProperListP(rawt)) &&
		symbolp(alHead(rawt)) &&
		alEqual(stringDowncase(alStr(alHead(rawt))), "?") &&
		alEqual(xaListLen(alTail(rawt)), 1)) {
		return xaFncapRawtFnEff(nth(1, rawt))
	} else if (pairp(rawt) &&
		alTruthy(xaProperListP(rawt)) &&
		symbolp(alHead(rawt)) &&
		alEqual(stringDowncase(alStr(alHead(rawt))), "or")) {
		return xaFncapRawtOrFnEff(alTail(rawt))
	} else if (pairp(rawt) &&
		alTruthy(xaProperListP(rawt)) &&
		symbolp(alHead(rawt)) &&
		alEqual(stringDowncase(alStr(alHead(rawt))), "fn") &&
		alEqual(xaListLen(alTail(rawt)), 3)) {
		return xaParseFnTypeEff(nth(3, rawt), nil, nil)
	} else {
		return nil
	}
}

// Returns the effect spec of the first effect-annotated `(fn ...)` member of a union annotation, so a
// union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still counts as an effect-carrying parameter.
func xaFncapRawtOrFnEff(ms any) any {
	if (pairp(ms) == nil) {
		return nil
	} else {
		pe := xaFncapRawtFnEff(alHead(ms))
		if (pe == nil) {
			return xaFncapRawtOrFnEff(alTail(ms))
		} else {
			return pe
		}
	}
}

// Builds initial lexical binding map `bnd0` mapping each parameter to `("eff" mask evars)` if effect-annotated,
// to `("eff" mask evars "cont")` if it is a CONTAINER of effect-polymorphic callbacks, else `t`. A `"cont"`
// entry is read only by the effect-tracking test (`xa-fncap-eff-tracked-p`): every escape rule keeps
// ignoring it, because merely projecting a callback out of such a parameter is not an escape.
// Binds `nm` to `val` in `bnd`, recording `" ?has_eff_bnd"` whenever `val` carries an effect or tracked status.
func xaFncapPutBnd(nm any, val any, bnd any) any {
	if alEq(val, true) {
		return xaAvlPut(nm, true, bnd)
	} else {
		return xaAvlPut(" ?has_eff_bnd", true, xaAvlPut(nm, val, bnd))
	}
}

// Seeds the capability scanner's lexical binding map `bnd` from function parameters with effect-annotated entries marked.
func xaFncapInitBnd(params any, rawps any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		nm := alStr(alHead(params))
		rt := func() any { if pairp(rawps) { return alHead(rawps) }; return nil }()
		pe := xaFncapRawtFnEff(rt)
		ce := func() any { if (pe == nil) { return xaFncapRawtContEff(rt) }; return nil }()
		rnext := func() any { if pairp(rawps) { return alTail(rawps) }; return nil }()
		return xaFncapInitBnd(
			alTail(params),
			rnext,
			xaFncapPutBnd(
				nm,
				func() any {
					if (!(pe == nil)) {
						return pe
					} else if (!(ce == nil)) {
						return ce
					} else {
						return true
					}
				}(),
				acc,
			),
		)
	}
}

// Effect spec of a parameter whose effect-polymorphic callbacks sit inside a container type
// (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`), tagged `"cont"`, or `nil` when it carries none or when any
// other slot of it could hold an unannotated callable (`xa-fncap-rawt-calls-eff-p`), which a projection could read.
func xaFncapRawtContEff(rawt any) any {
	pe := xaFncapRawtArgEff(rawt)
	if (pairp(pe) && (!(nth(2, pe) == nil)) && alTruthy(xaFncapRawtCallsEffP([]any{rawt}))) {
		return []any{"eff", nth(1, pe), nth(2, pe), "cont"}
	} else {
		return nil
	}
}

// Extends `bnd` with lambda parameters from `rawps` as plain opaque bindings, never trusting a `(fn ... eff)`
// annotation on them: nothing verifies what a caller passes to a lambda, so calling one must stay an `ind`/`!dyn` call.
func xaFncapBindLamParams(rawps any, bnd any) any {
	if (rawps == nil) {
		return bnd
	} else {
		p := alHead(rawps)
		if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p))) {
			return xaFncapBindLamParams(alTail(rawps), xaAvlPut(alStr(alHead(p)), true, bnd))
		} else if symbolp(p) {
			return xaFncapBindLamParams(alTail(rawps), xaAvlPut(alStr(p), true, bnd))
		} else {
			return xaFncapBindLamParams(alTail(rawps), bnd)
		}
	}
}

// True when `ps` is a proper list of plain 2-element `(param type)` pairs with no `&rest`, refinements, or
// `error` parameter shadowing the builtin `error`.
func xaFncapStubParamsOkP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) &&
			alTruthy(xaProperListP(p)) &&
			alEqual(xaListLen(p), 2) &&
			symbolp(alHead(p)) &&
			(!(alEqual(stringDowncase(alStr(alHead(p))), "error"))) &&
			(!(alEqual(stringDowncase(alStr(alHead(p))), "&rest")))) {
			return xaFncapStubParamsOkP(alTail(ps))
		} else {
			return nil
		}
	}
}

// True when `val` is a literal 5-element `(lambda ((p0 T0) ...) -> R (error "<msg>"))` stub with no header
// contracts/refinements and unshadowed builtin `error` (not in `bnd`, `funs`, or its own parameters), so its
// declared effect annotation stays sound even under `--no-typecheck`.
func xaFncapPureErrLamP(val any, bnd any, funs any) any {
	return alAnd(
		pairp(val),
		func() any {
			return alAnd(
				xaProperListP(val),
				func() any {
					return alAnd(
						alEqual(xaListLen(val), 5),
						func() any {
							return alAnd(
								symbolp(alHead(val)),
								func() any {
									return alAnd(
										alEqual(stringDowncase(alStr(alHead(val))), "lambda"),
										func() any {
											return alAnd(
												xaFncapStubParamsOkP(nth(1, val)),
												func() any {
													return alAnd(
														symbolp(nth(2, val)),
														func() any {
															return alAnd(
																alEqual(alStr(nth(2, val)), "->"),
																func() any {
																	return alAnd(
																		(xaSbHasP("error", bnd) == nil),
																		func() any {
																			return alAnd(
																				(xaSbHasP("error", funs) == nil),
																				func() any {
																					return func() any {
																						body := nth(4, val)
																						return alAnd(
																							pairp(body),
																							func() any {
																								return alAnd(
																									xaProperListP(body),
																									func() any {
																										return (alEqual(xaListLen(body), 2) &&
																											symbolp(alHead(body)) &&
																											alEqual(alStr(alHead(body)), "error") &&
																											stringp(nth(1, body)))
																									},
																								)
																							},
																						)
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

// Extracts an explicit `(fn ... eff)` effect annotation from a typed `let` binding's 3-arg `(__xa_uniq _ rhs (quote T))`
// RHS, trusting it only for a literal lambda whose body the checker itself walks (or an unshadowed pure
// `(error "<msg>")` stub when `--no-typecheck` is set), never for an opaque value.
func xaFncapLetBndPeff(b any, notc any, bnd any, funs any) any {
	if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
		return nil
	} else {
		rhs := nth(1, b)
		if (pairp(rhs) &&
			symbolp(alHead(rhs)) &&
			alEqual(alStr(alHead(rhs)), "__xa_uniq") &&
			pairp(alTail(rhs)) &&
			pairp(alTail(alTail(rhs))) &&
			pairp(alTail(alTail(alTail(rhs)))) &&
			pairp(nth(3, rhs)) &&
			alEqual(alHead(nth(3, rhs)), alSym("quote")) &&
			pairp(alTail(nth(3, rhs)))) {
			pe := xaFncapRawtFnEff(nth(1, nth(3, rhs)))
			val := nth(2, rhs)
			if (pairp(val) &&
				symbolp(alHead(val)) &&
				alEqual(stringDowncase(alStr(alHead(val))), "lambda") &&
				((notc == nil) ||
					((!(alEq(funs, alSym("no-funs")))) && alTruthy(xaFncapPureErrLamP(val, bnd, funs))))) {
				return pe
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Extends `bnd` with parallel `let` bindings, preserving typed `(fn ... eff)` annotations when typechecking is enabled.
func xaFncapBindLetBnds(bnds any, bnd any, notc any) any {
	if (bnds == nil) {
		return bnd
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			nm := alStr(xaMacBndVar(b))
			pe := xaFncapLetBndPeff(b, notc, bnd, alSym("no-funs"))
			return xaFncapBindLetBnds(
				alTail(bnds),
				xaFncapPutBnd(nm, func() any { if (pe == nil) { return true }; return pe }(), bnd),
				notc,
			)
		} else {
			return xaFncapBindLetBnds(alTail(bnds), bnd, notc)
		}
	}
}

// Sequentially pushes `let*` initializer RHSs while extending `bnd` with explicit `(fn ... eff)` annotations when typechecking is enabled.
func xaFncapPushLetstarEff(bnds any, bnd any, stk any, notc any) any {
	if (bnds == nil) {
		return alCons(bnd, stk)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return xaFncapPushLetstarEff(alTail(bnds), bnd, stk, notc)
		} else {
			s1 := alCons(alCons(nth(1, b), bnd), stk)
			nm := alStr(xaMacBndVar(b))
			pe := xaFncapLetBndPeff(b, notc, bnd, alSym("no-funs"))
			return xaFncapPushLetstarEff(
				alTail(bnds),
				xaFncapPutBnd(nm, func() any { if (pe == nil) { return true }; return pe }(), bnd),
				s1,
				notc,
			)
		}
	}
}

// Effect carried by a parameter whose EFFECT-POLYMORPHIC callbacks sit INSIDE a container
// (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`, `(tuple i64 (fn (A) R !e))`), so an effectful function
// may be built into such an argument exactly as it may be passed directly, bounded by the effect the call
// site instantiates. Only the argument-checking path uses this wider search; a parameter's own binding
// keeps the narrow `xa-fncap-rawt-fn-eff` reading, and a nominal effect argument such as `(Router !e)` is
// left to the precise generic checker.
func xaFncapRawtArgEff(rawt any) any {
	direct := xaFncapRawtFnEff(rawt)
	if (!(direct == nil)) {
		return direct
	} else if ((pairp(rawt) == nil) || (xaProperListP(rawt) == nil) || (symbolp(alHead(rawt)) == nil)) {
		return nil
	} else {
		hs := stringDowncase(alStr(alHead(rawt)))
		if alEqual(hs, "fn") {
			return nil
		} else {
			return xaFncapRawtArgEffList(alTail(rawt), nil)
		}
	}
}

// Returns the single EFFECT-POLYMORPHIC callback effect a container type's arguments agree on, `nil` when
// there is none, or `'multi` when two different ones appear (which no single positional effect can
// describe). Only an effect variable widens the escape rule: a container of concretely effectful callbacks
// keeps the historical "cannot escape as first-class value without !dyn" treatment.
func xaFncapRawtArgEffList(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return acc
	} else {
		pe := xaFncapRawtArgEff(alHead(xs))
		if alEq(pe, alSym("multi")) {
			return alSym("multi")
		} else if ((pe == nil) || (nth(2, pe) == nil)) {
			return xaFncapRawtArgEffList(alTail(xs), acc)
		} else if (acc == nil) {
			return xaFncapRawtArgEffList(alTail(xs), pe)
		} else if alEqual(acc, pe) {
			return xaFncapRawtArgEffList(alTail(xs), acc)
		} else {
			return alSym("multi")
		}
	}
}

// Collects `(idx . ("eff" mask evars))` entries for all effect-carrying parameters of `rawps`.
// Effect an argument at this parameter must satisfy. A direct `(fn ... eff)` annotation always counts; a
// container's element effect counts only when the callee itself declares every effect variable it names,
// because only then can the callee propagate that effect to its own caller.
func xaFncapParamEff(rawt any, decl any) any {
	direct := xaFncapRawtFnEff(rawt)
	if (!(direct == nil)) {
		return direct
	} else {
		pe := xaFncapRawtArgEff(rawt)
		if (pairp(pe) && alTruthy(xaFncapEvarsAllInP(nth(2, pe), decl))) {
			return pe
		} else {
			return nil
		}
	}
}

// Tests whether every effect variable name in `evs` is declared in `target`.
func xaFncapEvarsAllInP(evs any, target any) any {
	if (evs == nil) {
		return true
	} else if (stringp(alHead(evs)) && alTruthy(xaStrInListP(alHead(evs), target))) {
		return xaFncapEvarsAllInP(alTail(evs), target)
	} else {
		return nil
	}
}

func xaFncapEffParamsLoop(rawps any, idx any, decl any, acc any) any {
	if (rawps == nil) {
		return reverse(acc)
	} else {
		pe := xaFncapParamEff(alHead(rawps), decl)
		return xaFncapEffParamsLoop(
			alTail(rawps),
			(idx + 1),
			decl,
			func() any { if (pe == nil) { return acc }; return alCons(alCons(idx, pe), acc) }(),
		)
	}
}

// Looks up the list of effect-annotated `(idx . eff)` parameters for `callee` from `stypes` (`nil` if none).
func xaFncapCalleeEffParams(callee any, stypes any) any {
	if (stypes == nil) {
		return nil
	} else {
		ghit := xaSbGetVal(alCat(" ?gfn:", callee), stypes)
		if (ghit == nil) {
			return nil
		} else {
			return xaFncapEffParamsLoop(alHead(ghit), 0, xaSbGetVal(alCat(" ?fneffdecl:", callee), stypes), nil)
		}
	}
}

// Returns the `("eff" mask evars)` spec for positional index `idx` from an `eps` alist, or `nil`.
func xaFncapEffParamAt(idx any, eps any) any {
	if (eps == nil) {
		return nil
	} else if alEqual(alHead(alHead(eps)), idx) {
		return alTail(alHead(eps))
	} else {
		return xaFncapEffParamAt(idx, alTail(eps))
	}
}

// Checks whether `bnd` binds `nm` to an unshadowed effect-annotated parameter `("eff" mask evars)`, returning it or `nil`.
// A `"cont"` container binding is deliberately NOT returned here: projecting a callback out of a container
// is not a call of it and not an escape of it, so every caller of this lookup keeps its previous behavior.
func xaFncapBndPeff(nm any, bnd any) any {
	pe := xaFncapBndPeffAny(nm, bnd)
	if ((!(pe == nil)) && (xaNthSafe(3, pe) == nil)) {
		return pe
	} else {
		return nil
	}
}

// Same lookup as `xa-fncap-bnd-peff`, but container (`"cont"`) bindings count too: used only to decide
// whether a dynamic call target is effect-tracked.
func xaFncapBndPeffAny(nm any, bnd any) any {
	bh := xaAvlGet(nm, bnd)
	if ((!(bh == nil)) && pairp(alTail(bh)) && alEqual(alHead(alTail(bh)), "eff")) {
		return alTail(bh)
	} else {
		return nil
	}
}

// Builtins that read a callback back out of a container: the effect an effect-tracked container publishes
// travels with the element, so calling that element is still an accounted dynamic call.
func xaFncapProjBiP(bn any) any {
	return xaStrIn(
		bn,
		"car",
		"cdr",
		"at",
		"vec-ref",
		"pvec-get",
		"get",
		"get-or",
		"map-get",
		"map-get-or",
		"vec-get-or",
		"pvec-get-or",
		"list-head-or",
		"first",
		"second",
		"third",
		"last",
		"rest",
	)
}

// True when module function `fn` publishes an effect variable in its declared return type, EVERY such variable
// also occurs in one of its parameter types, and every callable slot of that return type is an effect-annotated
// function type (`xa-fncap-rawt-calls-eff-p`), so whatever a projection reads out of the result carries an effect
// the call site binds from an argument (a generated `Router-routes` field accessor, say). A return effect variable
// no parameter mentions is bound by nothing at a call site (`(def (get-h !e) ((r any)) -> (fn (map) map !e) ...)`),
// and an `any` or effect-less slot (`(pair (fn (i64) i64 !e) any)`) charges no effect, so neither makes a dynamic
// call through the result effect-tracked.
func xaFncapFnRetEvarsP(fn any, stypes any) any {
	ghit := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?gfn:", fn), stypes) }()
	if (ghit == nil) {
		return nil
	} else {
		revs := xaFncapRawtEvars([]any{alTail(ghit)}, nil)
		return alAnd(
			(!(revs == nil)),
			func() any {
				return alAnd(
					xaFncapEvarsAllInP(revs, xaFncapRawtEvars(alHead(ghit), nil)),
					func() any {
						return xaFncapRawtCallsEffP([]any{alTail(ghit)})
					},
				)
			},
		)
	}
}

// True when every component of the raw types in worklist `stk` that can hold a callable is a function type with an
// explicit effect annotation. Scalars qualify; `any`, a bare `fn`, an effect-less `(fn (A) R)`, a bare container
// name, a type parameter and a nominal type do not, since a call through such a slot charges no known effect.
func xaFncapRawtCallsEffP(stk any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if numberp(x) {
			return xaFncapRawtCallsEffP(rem)
		} else if symbolp(x) {
			if alTruthy(xaFncapRawtScalarP(stringDowncase(alStr(x)))) {
				return xaFncapRawtCallsEffP(rem)
			} else {
				return nil
			}
		} else if ((pairp(x) == nil) || (xaProperListP(x) == nil) || (symbolp(alHead(x)) == nil)) {
			return nil
		} else {
			hs := stringDowncase(alStr(alHead(x)))
			if alEqual(hs, "fn") {
				if (xaFncapRawtFnEff(x) == nil) {
					return nil
				} else {
					return xaFncapRawtCallsEffP(rem)
				}
			} else if alTruthy(xaStrIn(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "map", "future")) {
				return xaFncapRawtCallsEffP(xaRevPrepend(alTail(x), rem))
			} else if alTruthy(xaFncapRawtScalarP(hs)) {
				return xaFncapRawtCallsEffP(rem)
			} else {
				return nil
			}
		}
	}
}

// Base type names whose values are never callable (numbers, strings, symbols, actor handles, strbuf, packed vectors).
func xaFncapRawtScalarP(s any) any {
	return alOr(
		xaStrIn(
			s,
			"i64",
			"f64",
			"f32",
			"i32",
			"u8",
			"bool",
			"str",
			"sym",
			"nil",
			"slice",
			"strbuf",
			"pid",
		),
		func() any {
			return xaStrIn(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
		},
	)
}

// Collects the effect variables a worklist of raw types passes as NOMINAL effect arguments (the `!e` of
// `(r (Router !e))` or `(r (Router (!e !io)))`). A function type's own effect slot is skipped: the typed-effect
// argument checks already cover a callback passed there, while nothing outside the type checker sees a nominal arg.
func xaFncapRawtNomEvars(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			ev := xaEffTokenName(x)
			return xaFncapRawtNomEvars(
				rem,
				func() any { if stringp(ev) { return xaFncapAddCap(ev, acc) }; return acc }(),
			)
		} else if ((pairp(x) == nil) || (xaProperListP(x) == nil)) {
			return xaFncapRawtNomEvars(rem, acc)
		} else if (symbolp(alHead(x)) && alEqual(stringDowncase(alStr(alHead(x))), "fn")) {
			ps := xaNthSafe(1, x)
			r1 := alCons(xaNthSafe(2, x), rem)
			return xaFncapRawtNomEvars(
				func() any { if alTruthy(xaProperListP(ps)) { return xaRevPrepend(ps, r1) }; return r1 }(),
				acc,
			)
		} else if alTruthy(xaEffListTargP(x)) {
			return xaFncapRawtNomEvars(xaRevPrepend(x, rem), acc)
		} else {
			return xaFncapRawtNomEvars(xaRevPrepend(alTail(x), rem), acc)
		}
	}
}

// True when module function `fn` declares an effect variable that one of its parameters takes as a nominal
// effect argument (`(r (Router !e))`). Only a DIRECT call lets the type checker instantiate that variable from
// the argument and charge the caller for it, so a `funcall`/`apply`/`spawn` naming `fn` is an unaccounted
// dynamic call (`(funcall dispatch io-router req)` would otherwise run the `!io` handler uncharged).
func xaFncapFnNomEvarsP(fn any, stypes any) any {
	ghit := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?gfn:", fn), stypes) }()
	return ((!(ghit == nil)) &&
		(!(xaSbGetVal(alCat(" ?fneffdecl:", fn), stypes) == nil)) &&
		(!(xaFncapRawtNomEvars(alHead(ghit), nil) == nil)))
}

// Tests whether a dynamic call target expression is EFFECT-TRACKED: an effect-annotated binding, a
// projection out of one, or a call to a function whose declared return type publishes an effect variable.
// The effect checker already charges the caller for such a call, so it is not the unaccounted `any`-typed
// dynamic call that `!dyn` isolation exists to catch; `xa-fncap-pass2-loop` exempts it.
func xaFncapEffTrackedP(e any, bnd any, stypes any, depth any) any {
	if (depth > 8) {
		return nil
	} else if symbolp(e) {
		bh := xaAvlGet(alStr(e), bnd)
		return ((!(bh == nil)) &&
			(alEq(alTail(bh), alSym("tracked-val")) || (!(xaFncapBndPeffAny(alStr(e), bnd) == nil))))
	} else if ((pairp(e) == nil) ||
		(xaProperListP(e) == nil) ||
		(symbolp(alHead(e)) == nil) ||
		(pairp(alTail(e)) == nil)) {
		return nil
	} else if (!(xaSbHasP(alStr(alHead(e)), bnd) == nil)) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if alTruthy(xaFncapFnRetEvarsP(hn, stypes)) {
			return true
		} else if alEqual(xaBiName(hn), "nth") {
			return xaFncapEffTrackedP(xaNthSafe(2, e), bnd, stypes, (depth + 1))
		} else if alTruthy(xaFncapProjBiP(xaBiName(hn))) {
			return xaFncapEffTrackedP(nth(1, e), bnd, stypes, (depth + 1))
		} else {
			return nil
		}
	}
}

// Marks `bnd` as being OUTSIDE the enclosing function's return position, so an effect-polymorphic value
// escaping here is not covered by the declared return type's effect variables. Only a function whose return
// type publishes an effect variable pays for the marker, so the common path allocates nothing.
func xaFncapNoret(bnd any, effctx any) any {
	if ((xaNthSafe(4, effctx) == nil) || (!(xaSbHasP(" ?noret", bnd) == nil))) {
		return bnd
	} else {
		return xaAvlPut(" ?noret", true, bnd)
	}
}

// Pure constructors that build the returned value itself (including the in-place field update a generated
// struct updater emits): return-position status propagates into their arguments and into nothing else, so a
// callback reaching the return value through one of them is still published by the declared return type.
// `values` is excluded on purpose: nothing here says WHICH component a callback lands in, and C2's
// `(values (NoBox 0) (vec-set slot 0 f))` hides `f` in the component that publishes no effect.
func xaFncapRetCtorP(hn any, bnd any) any {
	return alAnd(
		(xaSbHasP(hn, bnd) == nil),
		func() any {
			return xaStrIn(
				xaBiName(hn),
				"list",
				"vec",
				"__xa_vec_lit",
				"cons",
				"tuple",
				"pair",
				"vec-set",
				"put",
				"map-put",
				"__xa_raw_i64_struct",
				"__xa_raw_f64_struct",
			)
		},
	)
}

// Fast-guarded wrapper around `xa-fncap-eff-tracked-p` skipping the walk when neither `bnd` has effect-tracked
// bindings nor the module declares any return-effect-polymorphic functions.
func xaFncapEffTrackedCtxP(rhs any, bnd any, effctx any) any {
	idx := xaNthSafe(6, effctx)
	if ((!(idx == nil)) && (alAt(idx, 3) == nil) && (xaSbHasP(" ?has_eff_bnd", bnd) == nil)) {
		return nil
	} else {
		return xaFncapEffTrackedP(rhs, bnd, nth(0, effctx), 0)
	}
}

// Binding value a `let`/`let*` name takes in the capability scanner: a trusted explicit `(fn ... eff)`
// annotation when there is one, `'tracked-val` when the initializer is an effect-tracked projection (so
// calling the name later stays an accounted dynamic call), else an opaque `t`.
func xaFncapLetBndVal(b any, rhs any, bnd any, funs any, effctx any) any {
	pe := xaFncapLetBndPeff(b, xaNthSafe(3, effctx), bnd, funs)
	if (!(pe == nil)) {
		return pe
	} else if alTruthy(xaFncapEffTrackedCtxP(rhs, bnd, effctx)) {
		return alSym("tracked-val")
	} else {
		return true
	}
}

// Verifies every effect variable in `evars` is declared in `effdecl-set` on `curfn`, raising a capability error if missing.
func xaFncapChkEvarsDecl(evars any, effdeclSet any, curfn any, what any) any {
	if (evars == nil) {
		return true
	} else if ((!(effdeclSet == nil)) && alTruthy(xaSbHasP(alHead(evars), effdeclSet))) {
		return xaFncapChkEvarsDecl(alTail(evars), effdeclSet, curfn, what)
	} else {
		panic(alCat("Capability error in ", alCat(curfn, alCat(": ", alCat(what, alCat(" requires effect !", alCat(alHead(evars), alCat(" not declared on ", curfn))))))))
	}
}

// Formats a capability bitmask as `()`, `!cap`, or `(!c1 !c2 ...)` for effect error diagnostics.
func xaFncapFmtMaskLoop(cs any, acc any) any {
	if (cs == nil) {
		return alCat(acc, ")")
	} else {
		sep := func() any { if alEqual(alLen(acc), 1) { return "" }; return " " }()
		return xaFncapFmtMaskLoop(alTail(cs), alCat(acc, alCat(sep, alCat("!", alHead(cs)))))
	}
}

// Formats a capability bitmask into readable surface syntax (`()`, `!io`, `(!io !fs)`).
func xaFncapFmtMask(mask any) any {
	if alEqual(mask, 0) {
		return "()"
	} else {
		cs := xaMaskToCaps(mask)
		if (alTail(cs) == nil) {
			return alCat("!", alHead(cs))
		} else {
			return xaFncapFmtMaskLoop(cs, "(")
		}
	}
}

// Tests whether any effect variable in `evs` appears in `target-list`.
func xaFncapAnyInListP(evs any, targetList any) any {
	if ((evs == nil) || (targetList == nil)) {
		return nil
	} else if alTruthy(xaStrInListP(alHead(evs), targetList)) {
		return true
	} else {
		return xaFncapAnyInListP(alTail(evs), targetList)
	}
}

// Classifies higher-order builtins (`spawn`=0, `xa-try`=1, `pmap`=2, `funcall`/`apply`=3, `pmap-vec`=4,
// `pfold`=5, `__xa_future`=6, `__xa_par_run`=7), stripping `__xa_b_` builtin aliases.
func xaFncapHoKind(hn0 any) any {
	hn := xaBiName(hn0)
	if (alLen(hn) < 4) {
		return nil
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 95:
			if alEqual(hn, "__xa_future") {
				return 6
			} else if alEqual(hn, "__xa_par_run") {
				return 7
			} else {
				return nil
			}
		case 97:
			if alEqual(hn, "apply") {
				return 3
			} else {
				return nil
			}
		case 102:
			if alEqual(hn, "funcall") {
				return 3
			} else {
				return nil
			}
		case 112:
			if alEqual(hn, "pmap") {
				return 2
			} else if alEqual(hn, "pmap-vec") {
				return 4
			} else if alEqual(hn, "pfold") {
				return 5
			} else {
				return nil
			}
		case 115:
			if alEqual(hn, "spawn") {
				return 0
			} else {
				return nil
			}
		case 120:
			if alEqual(hn, "xa-try") {
				return 1
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Returns the capability required directly by a higher-order op (`"actors"` for `spawn`/`pmap`, `"try"` for `xa-try`).
func xaFncapHoReq(kind any) any {
	if (alEqual(kind, 0) || alEqual(kind, 2)) {
		return "actors"
	} else if alEqual(kind, 1) {
		return "try"
	} else {
		return nil
	}
}

// Recognizes an inline `(lambda ...)` argument so higher-order calls can analyze its body directly.
func xaFncapIsInlineLamP(x any) any {
	return (pairp(x) && symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "lambda") && pairp(alTail(x)))
}

// Identifies parallel worker forms (`pmap`, `pmap-vec`, `pfold`, `__xa_future`, `__xa_par_run`) whose
// worker must be pure.
func xaFncapPureWorkerKindP(kind any) any {
	return (alEqual(kind, 2) ||
		alEqual(kind, 4) ||
		alEqual(kind, 5) ||
		alEqual(kind, 6) ||
		alEqual(kind, 7))
}

// Validates a worker argument passed to a parallel form, rejecting effectful builtins and `extern-c` foreign
// functions (`stypes`) and recording user fns/lambdas for purity checks.
func xaFncapScanPureArg(targ any, kind any, bnd any, funs any, stypes any, st any, sr any) any {
	if (symbolp(targ) && (xaSbHasP(alStr(targ), bnd) == nil)) {
		tn := alStr(targ)
		if alTruthy(xaSbHasP(tn, funs)) {
			return alCons(xaFncapStPmapfn(st, tn), sr)
		} else {
			extP := xaExternCP(tn, stypes)
			rc := func() any { if alTruthy(extP) { return "ffi" }; return xaOpRequiredCap(tn) }()
			thk := func() any { if alTruthy(extP) { return nil }; return xaFncapHoKind(tn) }()
			if (!(rc == nil)) {
				panic(func() any { if alEqual(kind, 2) { return "Capability error: pmap worker function must be pure" }; return "Capability error: worker function must be pure" }())
			} else if (alEqual(thk, 4) || alEqual(thk, 5) || alEqual(thk, 6) || alEqual(thk, 7)) {
				panic(alCat("Capability error: ", alCat(tn, " cannot be used as first-class value (worker purity requires direct call)")))
			} else if alEqual(thk, 2) {
				panic("Capability error: indirect pmap call cannot verify worker purity")
			} else if ((!(thk == nil)) || (xaBuiltinInfo(tn) == nil)) {
				return alCons(xaFncapStPmaplam(st, bnd, []any{[]any{alSym("funcall"), nil}}), sr)
			} else {
				return alCons(st, sr)
			}
		}
	} else if (symbolp(targ) && (!(xaFncapBndPeff(alStr(targ), bnd) == nil))) {
		pe := xaFncapBndPeff(alStr(targ), bnd)
		if (alEqual(nth(1, pe), 0) && (nth(2, pe) == nil)) {
			return alCons(st, sr)
		} else {
			panic(func() any { if alEqual(kind, 2) { return "Capability error: pmap worker function must be pure" }; return "Capability error: worker function must be pure" }())
		}
	} else if alTruthy(xaFncapIsInlineLamP(targ)) {
		lh := xaParseLambdaHdr(alTail(targ))
		_lhok := xaChkLamHdrTypes(lh)
		nbnd := xaSymSetAddList(nth(1, lh), bnd)
		lbody := nth(4, lh)
		st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st) }; return st }()
		st2 := func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return xaFncapStUniqBit(st1, 2) }; return st1 }()
		return alCons(xaFncapStPmaplam(st2, nbnd, lbody), sr)
	} else {
		return alCons(xaFncapStPmaplam(st, bnd, []any{[]any{alSym("funcall"), nil}}), alCons(alCons(targ, bnd), sr))
	}
}

// Scans every thunk inside `(__xa_par_vec ...)` for `par-let` worker purity.
func xaFncapScanParVec(elems any, kind any, bnd any, funs any, stypes any, st any, sr any) any {
	if (elems == nil) {
		return alCons(st, sr)
	} else {
		res := xaFncapScanPureArg(alHead(elems), kind, bnd, funs, stypes, st, sr)
		return xaFncapScanParVec(alTail(elems), kind, bnd, funs, stypes, alHead(res), alTail(res))
	}
}

// Analyzes higher-order calls (`spawn`, `xa-try`, `funcall`/`apply`, `pmap*`, `pfold`, `par-let`, `future`)
// for caps, indirection, and worker purity.
func xaFncapScanHo(kind any, args any, bnd any, rem any, funs any, st any, effctx any) any {
	st0 := xaFncapStCap(st, xaFncapHoReq(kind))
	nbd := xaFncapNoret(bnd, effctx)
	if (pairp(args) == nil) {
		if alEqual(kind, 7) {
			return xaFncapScanLoop(
				rem,
				funs,
				xaFncapStPmaplam(st0, bnd, []any{[]any{alSym("funcall"), nil}}),
				effctx,
			)
		} else {
			return xaFncapScanLoop(rem, funs, st0, effctx)
		}
	} else if alEqual(kind, 7) {
		a0 := alHead(args)
		if ((alTail(args) == nil) &&
			pairp(a0) &&
			symbolp(alHead(a0)) &&
			alEqual(alStr(alHead(a0)), "__xa_par_vec")) {
			pr := xaFncapScanParVec(alTail(a0), kind, bnd, funs, nth(0, effctx), st0, rem)
			return xaFncapScanLoop(alTail(pr), funs, alHead(pr), effctx)
		} else {
			return xaFncapScanLoop(
				xaPushExprsWith(nbd, rem, args),
				funs,
				xaFncapStPmaplam(st0, bnd, []any{[]any{alSym("funcall"), nil}}),
				effctx,
			)
		}
	} else if alEqual(kind, 5) {
		rest1 := alTail(args)
		if pairp(rest1) {
			sr0 := xaPushExprsWith(nbd, rem, alTail(rest1))
			p0 := xaFncapScanPureArg(alHead(args), kind, bnd, funs, nth(0, effctx), st0, sr0)
			p1 := xaFncapScanPureArg(alHead(rest1), kind, bnd, funs, nth(0, effctx), alHead(p0), alTail(p0))
			return xaFncapScanLoop(alTail(p1), funs, alHead(p1), effctx)
		} else {
			p0 := xaFncapScanPureArg(alHead(args), kind, bnd, funs, nth(0, effctx), st0, rem)
			return xaFncapScanLoop(alTail(p0), funs, alHead(p0), effctx)
		}
	} else if alTruthy(xaFncapPureWorkerKindP(kind)) {
		sr0 := xaPushExprsWith(nbd, rem, alTail(args))
		p0 := xaFncapScanPureArg(alHead(args), kind, bnd, funs, nth(0, effctx), st0, sr0)
		return xaFncapScanLoop(alTail(p0), funs, alHead(p0), effctx)
	} else {
		targ := alHead(args)
		sr := xaPushExprsWith(nbd, rem, alTail(args))
		if (symbolp(targ) && (!(xaFncapBndPeff(alStr(targ), bnd) == nil))) {
			pe := xaFncapBndPeff(alStr(targ), bnd)
			_evok := xaFncapChkEvarsDecl(nth(2, pe), nth(2, effctx), nth(1, effctx), alCat("calling ", alStr(targ)))
			return xaFncapScanLoop(sr, funs, xaFncapStEvars(xaFncapStMask(st0, nth(1, pe)), nth(2, pe)), effctx)
		} else if (symbolp(targ) && (xaSbHasP(alStr(targ), bnd) == nil)) {
			tn := alStr(targ)
			if alTruthy(xaSbHasP(tn, funs)) {
				return xaFncapScanLoop(
					sr,
					funs,
					xaFncapStCallee(
						func() any { if alTruthy(xaFncapFnNomEvarsP(tn, nth(0, effctx))) { return xaFncapStInd(st0) }; return st0 }(),
						tn,
					),
					effctx,
				)
			} else {
				extP := xaExternCP(tn, nth(0, effctx))
				rc := func() any { if alTruthy(extP) { return "ffi" }; return xaOpRequiredCap(tn) }()
				thk := func() any { if alTruthy(extP) { return nil }; return xaFncapHoKind(tn) }()
				if (!(rc == nil)) {
					if alEqual(thk, 2) {
						panic("Capability error: indirect pmap call cannot verify worker purity")
					} else {
						st1 := xaFncapStCap(st0, rc)
						st2 := func() any { if (alTruthy(extP) || (!(thk == nil))) { return xaFncapStInd(st1) }; return st1 }()
						return xaFncapScanLoop(sr, funs, st2, effctx)
					}
				} else if (alEqual(thk, 4) || alEqual(thk, 5) || alEqual(thk, 6) || alEqual(thk, 7)) {
					panic(alCat("Capability error: ", alCat(tn, " cannot be used as first-class value (worker purity requires direct call)")))
				} else if ((!(thk == nil)) || (xaBuiltinInfo(tn) == nil)) {
					return xaFncapScanLoop(sr, funs, xaFncapStInd(st0), effctx)
				} else {
					return xaFncapScanLoop(sr, funs, st0, effctx)
				}
			}
		} else if alTruthy(xaFncapIsInlineLamP(targ)) {
			lh := xaParseLambdaHdr(alTail(targ))
			_lhok := xaChkLamHdrTypes(lh)
			nbnd := xaSymSetAddList(nth(1, lh), bnd)
			lbody := nth(4, lh)
			st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st0) }; return st0 }()
			st2 := xaFncapStUniqBit(
				st1,
				func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return 10 }; return 8 }(),
			)
			return xaFncapScanLoop(xaPushExprsWith(nbnd, sr, lbody), funs, st2, effctx)
		} else {
			return xaFncapScanLoop(
				alCons(alCons(targ, nbd), sr),
				funs,
				func() any {
					if (alEqual(kind, 3) &&
						(xaNthSafe(3, effctx) == nil) &&
						alTruthy(xaFncapEffTrackedCtxP(targ, bnd, effctx))) {
						return xaFncapStIndTracked(st0)
					} else {
						return xaFncapStInd(st0)
					}
				}(),
				effctx,
			)
		}
	}
}

// Checks direct call arguments against a callee's effect-annotated parameters, expanding an inline
// container constructor in an effect-checked position first so its elements are checked one by one.
func xaFncapScanEffArgs(callee any, args any, idx any, eps any, bnd any, funs any, stypes any, notc any, st any, sr any) any {
	ex := xaFncapExpandEffArgs(args, idx, eps, bnd, nil, nil, idx)
	return xaFncapScanEffArgsLoop(callee, alHead(ex), idx, alTail(ex), bnd, funs, stypes, notc, st, sr)
}

// Expands an inline container constructor sitting in an effect-checked argument position into its own
// elements (each inheriting the container's element effect), returning `(args . eps)` for one flat
// tail-recursive scan. The non-element parts of the constructor (a `put` receiver and key) follow the
// elements with no effect entry, so they are still scanned as ordinary arguments. Everything else is
// passed through unchanged.
func xaFncapExpandEffArgs(args any, idx any, eps any, bnd any, aacc any, eacc any, nidx any) any {
	if (args == nil) {
		return alCons(reverse(aacc), eacc)
	} else {
		a := alHead(args)
		pe := xaFncapEffParamAt(idx, eps)
		sp := func() any { if (pe == nil) { return nil }; return xaFncapContSplit(a, bnd) }()
		if (!(sp == nil)) {
			es := alHead(sp)
			os := alTail(sp)
			ne := xaListLen(es)
			return xaFncapExpandEffArgs(
				alTail(args),
				(idx + 1),
				eps,
				bnd,
				xaRevPrepend(os, xaRevPrepend(es, aacc)),
				xaFncapAllEffEps(es, nidx, pe, eacc),
				(nidx + (ne + xaListLen(os))),
			)
		} else {
			return xaFncapExpandEffArgs(
				alTail(args),
				(idx + 1),
				eps,
				bnd,
				alCons(a, aacc),
				func() any { if (pe == nil) { return eacc }; return alCons(alCons(nidx, pe), eacc) }(),
				(nidx + 1),
			)
		}
	}
}

// Worker of `xa-fncap-scan-eff-args` partitioning already-expanded call arguments into `targs` vs normal
func xaFncapScanEffArgsLoop(callee any, args any, idx any, eps any, bnd any, funs any, stypes any, notc any, st any, sr any) any {
	if (args == nil) {
		return alCons(st, sr)
	} else {
		a := alHead(args)
		pe := xaFncapEffParamAt(idx, eps)
		if (pe == nil) {
			return xaFncapScanEffArgsLoop(
				callee,
				alTail(args),
				(idx + 1),
				eps,
				bnd,
				funs,
				stypes,
				notc,
				st,
				alCons(alCons(a, bnd), sr),
			)
		} else {
			emask := nth(1, pe)
			eevars := nth(2, pe)
			ecnt := xaNthSafe(3, pe)
			if ((a == nil) || numberp(a) || stringp(a)) {
				return xaFncapScanEffArgsLoop(callee, alTail(args), (idx + 1), eps, bnd, funs, stypes, notc, st, sr)
			} else if alTruthy(xaFncapIsInlineLamP(a)) {
				lh := xaParseLambdaHdr(alTail(a))
				_lhok := xaChkLamHdrTypes(lh)
				nbnd := xaSymSetAddList(nth(1, lh), bnd)
				st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st) }; return st }()
				st2 := func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return xaFncapStUniqBit(st1, 2) }; return st1 }()
				st3 := xaFncapStTarg(st2, []any{callee, emask, eevars, alSym("lam"), []any{nbnd, nth(4, lh)}, ecnt})
				return xaFncapScanEffArgsLoop(callee, alTail(args), (idx + 1), eps, bnd, funs, stypes, notc, st3, sr)
			} else if (symbolp(a) && (!(xaFncapBndPeff(alStr(a), bnd) == nil))) {
				st1 := xaFncapStTarg(
					st,
					[]any{callee, emask, eevars, alSym("peff"), xaFncapBndPeff(alStr(a), bnd), ecnt},
				)
				return xaFncapScanEffArgsLoop(callee, alTail(args), (idx + 1), eps, bnd, funs, stypes, notc, st1, sr)
			} else if (symbolp(a) && (xaSbHasP(alStr(a), bnd) == nil)) {
				sn := alStr(a)
				if alTruthy(xaSbHasP(sn, funs)) {
					return xaFncapScanEffArgsLoop(
						callee,
						alTail(args),
						(idx + 1),
						eps,
						bnd,
						funs,
						stypes,
						notc,
						func() any {
							if (!(xaFncapCalleeEffParams(sn, stypes) == nil)) {
								return xaFncapStTarg(
									xaFncapStCallee(xaFncapStInd(st), sn),
									[]any{callee, emask, eevars, alSym("dyn"), nil, ecnt},
								)
							} else if ((!(stypes == nil)) && (!(xaSbGetVal(alCat(" ?fneffdecl:", sn), stypes) == nil))) {
								return xaFncapStTarg(xaFncapStInd(st), []any{callee, emask, eevars, alSym("dyn"), nil, ecnt})
							} else {
								return xaFncapStTarg(st, []any{callee, emask, eevars, alSym("fn"), sn, ecnt})
							}
						}(),
						sr,
					)
				} else if (!(xaBuiltinInfo(xaBiName(sn)) == nil)) {
					extP := xaExternCP(sn, stypes)
					rc := func() any { if alTruthy(extP) { return "ffi" }; return xaOpRequiredCap(sn) }()
					thk := func() any { if alTruthy(extP) { return nil }; return xaFncapHoKind(sn) }()
					bm := func() any { if (rc == nil) { return 0 }; return xaCapOneMask(rc) }()
					if (alEqual(thk, 2) || alEqual(thk, 4) || alEqual(thk, 5) || alEqual(thk, 6) || alEqual(thk, 7)) {
						panic(alCat("Capability error: ", alCat(sn, " cannot be used as first-class value (worker purity requires direct call)")))
					} else if (!(thk == nil)) {
						return xaFncapScanEffArgsLoop(
							callee,
							alTail(args),
							(idx + 1),
							eps,
							bnd,
							funs,
							stypes,
							notc,
							xaFncapStTarg(
								xaFncapStMask(xaFncapStInd(st), bm),
								[]any{callee, emask, eevars, alSym("dyn"), nil, ecnt},
							),
							sr,
						)
					} else {
						return xaFncapScanEffArgsLoop(
							callee,
							alTail(args),
							(idx + 1),
							eps,
							bnd,
							funs,
							stypes,
							notc,
							xaFncapStTarg(st, []any{callee, emask, eevars, alSym("bi"), alCons(sn, bm), ecnt}),
							sr,
						)
					}
				} else {
					return xaFncapScanEffArgsLoop(
						callee,
						alTail(args),
						(idx + 1),
						eps,
						bnd,
						funs,
						stypes,
						notc,
						xaFncapStTarg(xaFncapStInd(st), []any{callee, emask, eevars, alSym("dyn"), nil, ecnt}),
						alCons(alCons(a, bnd), sr),
					)
				}
			} else {
				return xaFncapScanEffArgsLoop(
					callee,
					alTail(args),
					(idx + 1),
					eps,
					bnd,
					funs,
					stypes,
					notc,
					xaFncapStTarg(
						func() any { if ((notc == nil) && alTruthy(xaFncapEffTrackedP(a, bnd, stypes, 0))) { return xaFncapStIndTracked(st) }; return xaFncapStInd(st) }(),
						[]any{callee, emask, eevars, alSym("dyn"), nil, ecnt},
					),
					alCons(alCons(a, bnd), sr),
				)
			}
		}
	}
}

// Classifies an inline container constructor argument whose elements land in a parameter whose element
// type carries the callee's effect: `1` for a `list`/`vec` literal (every argument is an element), `2` for
// a `put`/`map-put` insertion (only the value is), `0` for anything else.
func xaFncapContKind(a any, bnd any) any {
	if ((pairp(a) == nil) ||
		(symbolp(alHead(a)) == nil) ||
		(xaProperListP(a) == nil) ||
		(pairp(alTail(a)) == nil) ||
		(!(xaSbHasP(alStr(alHead(a)), bnd) == nil))) {
		return 0
	} else {
		bn := xaBiName(alStr(alHead(a)))
		if alTruthy(xaStrIn(bn, "list", "vec", "__xa_vec_lit")) {
			return 1
		} else if (alTruthy(xaStrIn(bn, "put", "map-put")) && alEqual(xaListLen(alTail(a)), 3)) {
			return 2
		} else {
			return 0
		}
	}
}

// Recognizes an inline container constructor argument (`(list ...)`, `(vec ...)`, `#(...)`,
// `(put m k v)`) whose elements land in a parameter whose element type carries the callee's effect, so
// each element is checked against that effect instead of counting as an unconstrained escape.
func xaFncapContainerCtorP(a any, bnd any) any {
	return (xaFncapContKind(a, bnd) > 0)
}

// Tags each argument of a `list`/`vec` literal as an element candidate for `xa-fncap-cont-split-loop`.
func xaFncapContItems(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		return xaFncapContItems(alTail(xs), alCons(alCons(alHead(xs), true), acc))
	}
}

// Worklist flattening nested container constructors into `(elems . others)`: an item marked an element
// candidate becomes an element unless it is itself a container, in which case its own parts are queued.
// `n` bounds the work so a pathological literal cannot blow up the scan; exceeding it gives up (`nil`),
// which leaves the argument opaque exactly as before this expansion existed.
func xaFncapContSplitLoop(stk any, bnd any, elems any, others any, n any) any {
	if (stk == nil) {
		return alCons(reverse(elems), reverse(others))
	} else if (n > 512) {
		return nil
	} else {
		it := alHead(stk)
		x := alHead(it)
		rem := alTail(stk)
		k := xaFncapContKind(x, bnd)
		if alEqual(k, 1) {
			return xaFncapContSplitLoop(
				xaAppendFast(xaFncapContItems(alTail(x), nil), rem),
				bnd,
				elems,
				others,
				(n + 1),
			)
		} else if alEqual(k, 2) {
			as := alTail(x)
			return xaFncapContSplitLoop(
				alCons(alCons(nth(0, as), nil), alCons(alCons(nth(1, as), nil), alCons(alCons(nth(2, as), true), rem))),
				bnd,
				elems,
				others,
				(n + 1),
			)
		} else if (alTail(it) == nil) {
			return xaFncapContSplitLoop(rem, bnd, elems, alCons(x, others), (n + 1))
		} else {
			return xaFncapContSplitLoop(rem, bnd, alCons(x, elems), others, (n + 1))
		}
	}
}

// Splits a container-constructor argument into the element expressions that inherit the parameter's
// element effect and the remaining sub-expressions that stay ordinary arguments, flattening nested
// containers so `(list (list io-fn))` and `(put (make-map) "k" io-fn)` are checked element by element.
// Returns `(elems . others)`, or `nil` when the argument is not a container constructor.
func xaFncapContSplit(a any, bnd any) any {
	if (xaFncapContainerCtorP(a, bnd) == nil) {
		return nil
	} else {
		return xaFncapContSplitLoop([]any{alCons(a, true)}, bnd, nil, nil, 0)
	}
}

// Prepends onto `acc` a positional effect entry for EVERY element of a container constructor, each
// carrying the element effect `pe` of the parameter the container flows into, tagged `"cont"` so the
// module-wide laundering check can tell a closure built into a container from one passed directly.
func xaFncapAllEffEps(xs any, idx any, pe any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaFncapAllEffEps(
			alTail(xs),
			(idx + 1),
			pe,
			alCons(alCons(idx, []any{"eff", nth(1, pe), nth(2, pe), "cont"}), acc),
		)
	}
}

// Returns `(name . eps)` when the target of a `funcall`/`apply`/`spawn` is an unshadowed user function with
// effect-typed callback parameters (whose arguments must be checked like a direct call's), else `nil`.
func xaFncapCbTarget(args any, bnd any, funs any, stypes any) any {
	if (pairp(args) &&
		symbolp(alHead(args)) &&
		(!(alHead(args) == nil)) &&
		(xaSbHasP(alStr(alHead(args)), bnd) == nil)) {
		tn := alStr(alHead(args))
		if alTruthy(xaSbHasP(tn, funs)) {
			eps := xaFncapCalleeEffParams(tn, stypes)
			if (eps == nil) {
				return nil
			} else {
				return alCons(tn, eps)
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Records an unchecked dynamic (`'dyn`, plus `ind`) argument for every effect-typed parameter at index >= `from`
// (the ones an `apply`/`spawn` feeds from a runtime list).
func xaFncapDynEffParams(callee any, eps any, from any, st any) any {
	if (eps == nil) {
		return st
	} else if (alHead(alHead(eps)) >= from) {
		pe := alTail(alHead(eps))
		return xaFncapDynEffParams(
			callee,
			alTail(eps),
			from,
			xaFncapStTarg(xaFncapStInd(st), []any{callee, nth(1, pe), nth(2, pe), alSym("dyn"), nil}),
		)
	} else {
		return xaFncapDynEffParams(callee, alTail(eps), from, st)
	}
}

// Scans `(funcall F a ...)`, `(apply F a ... xs)` or `(spawn F xs)` for a user function F with effect-typed
// callback parameters: positional arguments get the direct-call typed-effect checks, list-fed ones count as `'dyn`.
func xaFncapScanHoCb(bn any, cbt any, args any, bnd any, rem any, funs any, st any, effctx any) any {
	tn := alHead(cbt)
	eps := alTail(cbt)
	rest := alTail(args)
	nrest := xaListLen(rest)
	abnd := xaFncapNoret(bnd, effctx)
	npos := func() any {
		if alEqual(bn, "funcall") {
			return nrest
		} else if (alEqual(bn, "apply") && (nrest > 0)) {
			return (nrest - 1)
		} else {
			return 0
		}
	}()
	td := xaTakeDrop(rest, npos, nil)
	pr := xaFncapScanEffArgs(
		tn,
		alHead(td),
		0,
		eps,
		abnd,
		funs,
		nth(0, effctx),
		xaNthSafe(3, effctx),
		xaFncapStCallee(st, tn),
		xaPushExprsWith(abnd, rem, alTail(td)),
	)
	st1 := func() any { if alEqual(bn, "funcall") { return alHead(pr) }; return xaFncapDynEffParams(tn, eps, npos, alHead(pr)) }()
	st2 := func() any { if alTruthy(xaFncapFnNomEvarsP(tn, nth(0, effctx))) { return xaFncapStInd(st1) }; return st1 }()
	return xaFncapScanLoop(alTail(pr), funs, st2, effctx)
}

// Pushes only compound expressions and symbols from `xs` paired with `bnd` onto the capability scan stack,
// skipping inert literals (numbers, strings, `nil`, `t`, floats).
func xaFncapPushExprs(bnd any, acc any, xs any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		return xaFncapPushExprs(
			bnd,
			func() any { if (pairp(x) || symbolp(x)) { return alCons(alCons(x, bnd), acc) }; return acc }(),
			alTail(xs),
		)
	}
}

// Sets `hasu` bit 16 on capability scan state `st` when `nm` names a function with `!unique` parameters in `fidx`.
func xaFncapMarkUqName(st any, nm any, effctx any) any {
	idx := xaNthSafe(6, effctx)
	if ((idx == nil) || (alLen(idx) < 5)) {
		return st
	} else {
		up := alAt(idx, 4)
		if (up == nil) {
			return st
		} else if alHas(alHead(up), nm) {
			return xaFncapStUniqBit(st, 16)
		} else if (alTruthy(xaStrHasUpperP(nm, 0, alLen(nm))) && alHas(alTail(up), stringDowncase(nm))) {
			return xaFncapStUniqBit(st, 16)
		} else {
			return st
		}
	}
}

// True when any name in list `nms` matches an entry in string-keyed uniqueness table `up` `(exact-map . low-map)`.
func xaFncapNamesInUpP(nms any, up any) any {
	if (nms == nil) {
		return nil
	} else {
		nm := alHead(nms)
		if (alHas(alHead(up), nm) ||
			(alTruthy(xaStrHasUpperP(nm, 0, alLen(nm))) && alHas(alTail(up), stringDowncase(nm)))) {
			return true
		} else {
			return xaFncapNamesInUpP(alTail(nms), up)
		}
	}
}

// True when any typed-effect argument in `targs` (recursing into `'lamrec`) references a `!unique`-param function in `up`.
func xaFncapTargsInUpP(stk any, up any) any {
	if (stk == nil) {
		return nil
	} else {
		ta := alHead(stk)
		rem := alTail(stk)
		kind := nth(3, ta)
		aval := nth(4, ta)
		if alEq(kind, alSym("fn")) {
			if (alHas(alHead(up), aval) ||
				(alTruthy(xaStrHasUpperP(aval, 0, alLen(aval))) && alHas(alTail(up), stringDowncase(aval)))) {
				return true
			} else {
				return xaFncapTargsInUpP(rem, up)
			}
		} else if alEq(kind, alSym("lamrec")) {
			return xaFncapTargsInUpP(xaAppendFast(nth(9, aval), rem), up)
		} else {
			return xaFncapTargsInUpP(rem, up)
		}
	}
}

// Builds a string-keyed `(exact-map . low-map)` of `!unique`-parameter function names from `utbl` for fused scanning.
func xaFncapBuildUpstrLoop(ks any, utbl any, em any, lm any) any {
	if (ks == nil) {
		if (alLen(em) == 0) {
			return nil
		} else {
			return alCons(em, lm)
		}
	} else {
		fn := alHead(ks)
		uhit := xaSbGetVal(fn, utbl)
		if (pairp(uhit) && (!(alHead(uhit) == nil))) {
			return xaFncapBuildUpstrLoop(
				alTail(ks),
				utbl,
				alPut(em, fn, true),
				alPut(lm, stringDowncase(fn), true),
			)
		} else {
			return xaFncapBuildUpstrLoop(alTail(ks), utbl, em, lm)
		}
	}
}

// Builds the string-keyed `!unique`-parameter set from `utbl`'s `" ?uq_pfns"` list (falling back to all `utbl` keys).
func xaFncapBuildUpstr(utbl any) any {
	if (utbl == nil) {
		return nil
	} else {
		pfns := xaSbGetVal(" ?uq_pfns", utbl)
		if (!(pfns == nil)) {
			return xaFncapBuildUpstrLoop(pfns, utbl, map[any]any{}, map[any]any{})
		} else {
			return xaFncapBuildUpstrLoop(mapKeys(utbl), utbl, map[any]any{}, map[any]any{})
		}
	}
}

// True when capability summary `rec1` needs uniqueness checking (uses `with-arena`/`__xa_uniq`/unique lambda or
// references any `!unique`-parameter function via calls, escapes, parallel workers, or typed-effect args).
func xaFncapRecNeedsUqP(rec1 any, fidx any) any {
	h := nth(9, rec1)
	if (!((h & 17) == 0)) {
		return true
	} else if ((fidx == nil) || (alLen(fidx) < 5) || (alAt(fidx, 4) == nil)) {
		return nil
	} else {
		up := alAt(fidx, 4)
		return alOr(
			xaFncapNamesInUpP(nth(2, rec1), up),
			func() any {
				return alOr(
					xaFncapNamesInUpP(nth(6, rec1), up),
					func() any {
						return alAnd((!(nth(10, rec1) == nil)), func() any { return xaFncapTargsInUpP(nth(10, rec1), up) })
					},
				)
			},
		)
	}
}

// Scans a non-special call form `(hn args...)`, validating `xa-try` thunk arity, higher-order calls,
// `extern-c` calls, local effect variables, and callee typed-effect arguments.
func xaFncapScanCall(hn any, args any, bnd any, rem any, funs any, st any, effctx any) any {
	abnd := func() any { if ((xaNthSafe(4, effctx) == nil) || alTruthy(xaFncapRetCtorP(hn, bnd))) { return bnd }; return xaFncapNoret(bnd, effctx) }()
	s1 := xaFncapPushExprs(abnd, rem, args)
	st_2 := xaFncapMarkUqName(st, hn, effctx)
	if ((alEqual(hn, "__xa_b_xa-try") ||
			(alEqual(hn, "xa-try") &&
				(xaSbHasP(hn, bnd) == nil) &&
				(xaSbGetVal(hn, funs) == nil) &&
				(xaExternCP(hn, nth(0, effctx)) == nil))) &&
		pairp(args) &&
		(alTail(args) == nil) &&
		alTruthy(xaFncapIsInlineLamP(alHead(args))) &&
		pairp(alHead(alTail(alHead(args))))) {
		panic(alCat("Type error: xa-try expects a 0-argument thunk, got ", alCat(alStr(xaListLen(alHead(alTail(alHead(args))))), "-arg lambda")))
	} else if (alEqual(hn, "__xa_par_run") || alEqual(hn, "__xa_future")) {
		return xaFncapScanHo(xaFncapHoKind(hn), args, bnd, rem, funs, st_2, effctx)
	} else if (alEqual(hn, "__xa_par_vec") || alEqual(hn, "__xa_par_ref")) {
		return xaFncapScanLoop(s1, funs, st_2, effctx)
	} else {
		bh := xaAvlGet(hn, bnd)
		if (!(bh == nil)) {
			bv := alTail(bh)
			if (pairp(bv) && alEqual(alHead(bv), "eff") && (xaNthSafe(3, bv) == nil)) {
				_evok := xaFncapChkEvarsDecl(nth(2, bv), nth(2, effctx), nth(1, effctx), alCat("calling ", hn))
				st1 := xaFncapStEvars(xaFncapStMask(st_2, nth(1, bv)), nth(2, bv))
				return xaFncapScanLoop(s1, funs, st1, effctx)
			} else if alEq(bv, alSym("local-lam")) {
				return xaFncapScanLoop(s1, funs, st_2, effctx)
			} else {
				return xaFncapScanLoop(s1, funs, xaFncapStInd(st_2), effctx)
			}
		} else if alTruthy(xaExternCP(hn, nth(0, effctx))) {
			return xaFncapScanLoop(s1, funs, xaFncapStCap(st_2, "ffi"), effctx)
		} else {
			frec := xaSbGetVal(hn, funs)
			if (!(frec == nil)) {
				if (xaListLen(args) == nth(1, frec)) {
					st1 := xaFncapStCallee(st_2, hn)
					idx := xaNthSafe(6, effctx)
					eps := func() any {
						if (!(idx == nil)) {
							epm := alAt(idx, 2)
							if (epm == nil) {
								return nil
							} else {
								return alGet(epm, hn)
							}
						} else {
							return xaFncapCalleeEffParams(hn, nth(0, effctx))
						}
					}()
					if (eps == nil) {
						return xaFncapScanLoop(s1, funs, st1, effctx)
					} else {
						pr := xaFncapScanEffArgs(hn, args, 0, eps, abnd, funs, nth(0, effctx), xaNthSafe(3, effctx), st1, rem)
						return xaFncapScanLoop(alTail(pr), funs, alHead(pr), effctx)
					}
				} else {
					return xaFncapScanLoop(s1, funs, xaFncapStInd(st_2), effctx)
				}
			} else {
				hk := xaFncapHoKind(hn)
				cbt := func() any { if (alEqual(hk, 0) || alEqual(hk, 3)) { return xaFncapCbTarget(args, bnd, funs, nth(0, effctx)) }; return nil }()
				if (!(cbt == nil)) {
					return xaFncapScanHoCb(
						xaBiName(hn),
						cbt,
						args,
						bnd,
						rem,
						funs,
						xaFncapStCap(st_2, xaFncapHoReq(hk)),
						effctx,
					)
				} else if (!(hk == nil)) {
					return xaFncapScanHo(hk, args, bnd, rem, funs, st_2, effctx)
				} else {
					bn := xaBiName(hn)
					s2 := func() any {
						if ((alEqual(bn, "null") || alEqual(bn, "not") || alEqual(bn, "functionp")) &&
							pairp(args) &&
							(alTail(args) == nil) &&
							symbolp(alHead(args)) &&
							alTruthy(xaSbHasP(" ?has_eff_bnd", bnd)) &&
							(!(xaFncapBndPeff(alStr(alHead(args)), bnd) == nil))) {
							return rem
						} else {
							return s1
						}
					}()
					return xaFncapScanLoop(s2, funs, xaFncapStCap(st_2, xaOpCallRequiredCap(hn, args)), effctx)
				}
			}
		}
	}
}

// Tests whether symbol name `nm` appears in a list of binding symbols `syms`.
func xaFncapSymInListP(nm any, syms any) any {
	if (syms == nil) {
		return nil
	} else if (symbolp(alHead(syms)) && alEqual(alStr(alHead(syms)), nm)) {
		return true
	} else {
		return xaFncapSymInListP(nm, alTail(syms))
	}
}

// Counts bindings in `bnds` whose bound variable name equals `nm` to detect duplicate parallel `let` binders.
func xaFncapDupBndP(nm any, bnds any, cnt any) any {
	if (pairp(bnds) == nil) {
		return (cnt > 1)
	} else if (pairp(alHead(bnds)) &&
		symbolp(xaMacBndVar(alHead(bnds))) &&
		alEqual(alStr(xaMacBndVar(alHead(bnds))), nm)) {
		return xaFncapDupBndP(nm, alTail(bnds), (cnt + 1))
	} else {
		return xaFncapDupBndP(nm, alTail(bnds), cnt)
	}
}

// Tests whether any parameter spec in a lambda's `rawps` carries an explicit `(fn ... eff)` effect annotation.
func xaFncapLamHasEffParamP(rawps any) any {
	if (pairp(rawps) == nil) {
		return nil
	} else if (pairp(alHead(rawps)) &&
		pairp(alTail(alHead(rawps))) &&
		(!(xaFncapRawtFnEff(nth(1, alHead(rawps))) == nil))) {
		return true
	} else {
		return xaFncapLamHasEffParamP(alTail(rawps))
	}
}

// Pushes every RHS of a `let` binding list onto the direct-call escape-check stack, returning `'bad` on malformed entries.
func xaFncapDirectPushLetRhss(bnds any, inLam any, stk any) any {
	if (bnds == nil) {
		return stk
	} else if (pairp(bnds) == nil) {
		return alSym("bad")
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return alSym("bad")
		} else {
			return xaFncapDirectPushLetRhss(alTail(bnds), inLam, alCons(alCons(nth(1, b), inLam), stk))
		}
	}
}

// Checks whether any binding in a `let` binding list shadows `nm`, returning `'bad` on malformed binding lists.
func xaFncapDirectLetShadowsP(bnds any, nm any) any {
	if (bnds == nil) {
		return nil
	} else if (pairp(bnds) == nil) {
		return alSym("bad")
	} else if ((pairp(alHead(bnds)) == nil) || (symbolp(xaMacBndVar(alHead(bnds))) == nil)) {
		return alSym("bad")
	} else if alEqual(alStr(xaMacBndVar(alHead(bnds))), nm) {
		return true
	} else {
		return xaFncapDirectLetShadowsP(alTail(bnds), nm)
	}
}

// Sequentially pushes `let*` RHSs (and `body` if `nm` is never shadowed) onto the direct-call escape-check stack.
func xaFncapDirectPushLetstar(bnds any, body any, nm any, inLam any, stk any) any {
	if (bnds == nil) {
		return xaPushExprsWith(inLam, stk, body)
	} else if (pairp(bnds) == nil) {
		return alSym("bad")
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil) || (symbolp(xaMacBndVar(b)) == nil)) {
			return alSym("bad")
		} else {
			s1 := alCons(alCons(nth(1, b), inLam), stk)
			if alEqual(alStr(xaMacBndVar(b)), nm) {
				return s1
			} else {
				return xaFncapDirectPushLetstar(alTail(bnds), body, nm, inLam, s1)
			}
		}
	}
}

// Pushes all `cond` clause expressions onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
func xaFncapDirectPushCond(cls any, inLam any, stk any) any {
	if (cls == nil) {
		return stk
	} else if ((pairp(cls) == nil) || (pairp(alHead(cls)) == nil) || (xaProperListP(alHead(cls)) == nil)) {
		return alSym("bad")
	} else {
		return xaFncapDirectPushCond(alTail(cls), inLam, xaPushExprsWith(inLam, stk, alHead(cls)))
	}
}

// Pushes all `case` clause bodies (skipping key datums) onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
func xaFncapDirectPushCase(cls any, inLam any, stk any) any {
	if (cls == nil) {
		return stk
	} else if ((pairp(cls) == nil) || (pairp(alHead(cls)) == nil) || (xaProperListP(alHead(cls)) == nil)) {
		return alSym("bad")
	} else {
		return xaFncapDirectPushCase(alTail(cls), inLam, xaPushExprsWith(inLam, stk, alTail(alHead(cls))))
	}
}

// Explicit-stack escape verifier proving local binding `nm` is never mutated, never captured by any nested `lambda`,
// and never referenced outside direct same-level call head position `(nm arg ...)`.
func xaFncapVarDirectLoop(stk any, nm any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := alHead(it)
		inLam := alTail(it)
		if symbolp(expr) {
			if alEqual(alStr(expr), nm) {
				return nil
			} else {
				return xaFncapVarDirectLoop(rem, nm)
			}
		} else if (pairp(expr) == nil) {
			return xaFncapVarDirectLoop(rem, nm)
		} else if (xaProperListP(expr) == nil) {
			return nil
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, expr), nm)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaFncapVarDirectLoop(rem, nm)
				case alSym("let"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						s1 := xaFncapDirectPushLetRhss(alHead(args), inLam, rem)
						sh := xaFncapDirectLetShadowsP(alHead(args), nm)
						if (alEq(s1, alSym("bad")) || alEq(sh, alSym("bad"))) {
							return nil
						} else {
							return xaFncapVarDirectLoop(
								func() any { if alTruthy(sh) { return s1 }; return xaPushExprsWith(inLam, s1, alTail(args)) }(),
								nm,
							)
						}
					}
				case alSym("let*"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						s1 := xaFncapDirectPushLetstar(alHead(args), alTail(args), nm, inLam, rem)
						if alEq(s1, alSym("bad")) {
							return nil
						} else {
							return xaFncapVarDirectLoop(s1, nm)
						}
					}
				case alSym("mv-let"), alSym("bind"):
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(xaProperListP(alHead(args)) == nil)) {
						return nil
					} else {
						sh := xaFncapSymInListP(nm, xaPureParamNames(alHead(args), nil))
						s1 := alCons(alCons(nth(1, args), inLam), func() any { if alTruthy(sh) { return rem }; return xaPushExprsWith(inLam, rem, alTail(alTail(args))) }())
						return xaFncapVarDirectLoop(s1, nm)
					}
				case alSym("lambda"):
					if (pairp(args) == nil) {
						return nil
					} else {
						lh := xaParseLambdaHdr(args)
						if alTruthy(xaFncapSymInListP(nm, nth(1, lh))) {
							return xaFncapVarDirectLoop(rem, nm)
						} else {
							return xaFncapVarDirectLoop(xaPushExprsWith(true, rem, nth(4, lh)), nm)
						}
					}
				case alSym("cond"):
					s1 := xaFncapDirectPushCond(args, inLam, rem)
					if alEq(s1, alSym("bad")) {
						return nil
					} else {
						return xaFncapVarDirectLoop(s1, nm)
					}
				case alSym("case"):
					if (pairp(args) == nil) {
						return nil
					} else {
						s1 := xaFncapDirectPushCase(alTail(args), inLam, alCons(alCons(alHead(args), inLam), rem))
						if alEq(s1, alSym("bad")) {
							return nil
						} else {
							return xaFncapVarDirectLoop(s1, nm)
						}
					}
				case alSym("if"), alSym("and"), alSym("or"), alSym("progn"), alSym("catch-return"), alSym("return-val"), alSym("values"), alSym("with-arena"):
					return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm)
				default:
					hn := alStr(hd)
					if alEqual(hn, "__xa_vec_lit") {
						return xaFncapVarDirectLoop(rem, nm)
					} else if alEqual(hn, "__xa_setq") {
						if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (symbolp(alHead(args)) == nil)) {
							return nil
						} else if alEqual(alStr(alHead(args)), nm) {
							return nil
						} else {
							return xaFncapVarDirectLoop(alCons(alCons(nth(1, args), inLam), rem), nm)
						}
					} else if alEqual(hn, "__xa_uniq") {
						if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
							return nil
						} else {
							return xaFncapVarDirectLoop(alCons(alCons(nth(1, args), inLam), rem), nm)
						}
					} else if alEqual(hn, "__xa_while") {
						return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm)
					} else if alEqual(hn, nm) {
						if alTruthy(inLam) {
							return nil
						} else {
							return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm)
						}
					} else {
						return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm)
					}
				}
			}
		}
	}
}

// Processes parallel `let` bindings for `xa-fncap-scan-loop`: inlines non-escaping local lambda bodies directly into
// the enclosing scan state (binding `'local-lam` in `nbnd`) so direct calls require no `!dyn`. An initializer is
// scanned outside return position, and a name bound to an effect-tracked projection keeps that status.
func xaFncapScanLetBnds(bnds any, allb any, body any, obnd any, nbnd any, funs any, st any, stk any, effctx any) any {
	if (pairp(bnds) == nil) {
		return []any{nbnd, st, stk}
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return xaFncapScanLetBnds(alTail(bnds), allb, body, obnd, nbnd, funs, st, stk, effctx)
		} else {
			v0 := alHead(b)
			rhs := nth(1, b)
			nm := alStr(xaMacBndVar(b))
			if (symbolp(v0) &&
				(!(v0 == nil)) &&
				(alTail(alTail(b)) == nil) &&
				alTruthy(xaFncapIsInlineLamP(rhs)) &&
				(xaFncapDupBndP(nm, allb, 0) == nil) &&
				alTruthy(func() any {
					lh := xaParseLambdaHdr(alTail(rhs))
					return alAnd(
						(xaFncapLamHasEffParamP(nth(0, lh)) == nil),
						func() any {
							return xaFncapVarDirectLoop(xaPushExprsWith(nil, nil, body), nm)
						},
					)
				}())) {
				lh := xaParseLambdaHdr(alTail(rhs))
				lbnd := xaFncapBindLamParams(nth(0, lh), obnd)
				st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st) }; return st }()
				st2 := xaFncapStUniqBit(
					st1,
					func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return 10 }; return 8 }(),
				)
				stk1 := xaPushExprsWith(lbnd, stk, nth(4, lh))
				return xaFncapScanLetBnds(
					alTail(bnds),
					allb,
					body,
					obnd,
					xaAvlPut(nm, alSym("local-lam"), nbnd),
					funs,
					st2,
					stk1,
					effctx,
				)
			} else {
				return xaFncapScanLetBnds(
					alTail(bnds),
					allb,
					body,
					obnd,
					xaFncapPutBnd(nm, xaFncapLetBndVal(b, rhs, obnd, funs, effctx), nbnd),
					funs,
					st,
					alCons(alCons(rhs, xaFncapNoret(obnd, effctx)), stk),
					effctx,
				)
			}
		}
	}
}

// Processes sequential `let*` bindings for `xa-fncap-scan-loop`, inlining non-escaping local lambda bodies directly
// into the enclosing scan state (binding `'local-lam`) when remaining bindings and body only direct-call it.
func xaFncapScanLetstarBnds(bnds any, body any, cbnd any, funs any, st any, stk any, effctx any) any {
	if (pairp(bnds) == nil) {
		return []any{cbnd, st, stk}
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return xaFncapScanLetstarBnds(alTail(bnds), body, cbnd, funs, st, stk, effctx)
		} else {
			v0 := alHead(b)
			rhs := nth(1, b)
			nm := alStr(xaMacBndVar(b))
			tail := alTail(bnds)
			if (symbolp(v0) &&
				(!(v0 == nil)) &&
				(alTail(alTail(b)) == nil) &&
				alTruthy(xaFncapIsInlineLamP(rhs)) &&
				alTruthy(func() any {
					lh := xaParseLambdaHdr(alTail(rhs))
					return alAnd(
						(xaFncapLamHasEffParamP(nth(0, lh)) == nil),
						func() any {
							return func() any {
								s0 := xaFncapDirectPushLetstar(tail, body, nm, nil, nil)
								return alAnd((!(alEq(s0, alSym("bad")))), func() any { return xaFncapVarDirectLoop(s0, nm) })
							}()
						},
					)
				}())) {
				lh := xaParseLambdaHdr(alTail(rhs))
				lbnd := xaFncapBindLamParams(nth(0, lh), cbnd)
				st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st) }; return st }()
				st2 := xaFncapStUniqBit(
					st1,
					func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return 10 }; return 8 }(),
				)
				stk1 := xaPushExprsWith(lbnd, stk, nth(4, lh))
				return xaFncapScanLetstarBnds(
					tail,
					body,
					xaAvlPut(nm, alSym("local-lam"), cbnd),
					funs,
					st2,
					stk1,
					effctx,
				)
			} else {
				return xaFncapScanLetstarBnds(
					tail,
					body,
					xaFncapPutBnd(nm, xaFncapLetBndVal(b, rhs, cbnd, funs, effctx), cbnd),
					funs,
					st,
					alCons(alCons(rhs, xaFncapNoret(cbnd, effctx)), stk),
					effctx,
				)
			}
		}
	}
}

// Component types of a declared `(values T0 T1 ...)` return type, or `nil` for any other return type.
func xaFncapValuesComps(rawret any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		symbolp(alHead(rawret)) &&
		alEqual(stringDowncase(alStr(alHead(rawret))), "values")) {
		return alTail(rawret)
	} else {
		return nil
	}
}

// Pushes the operands of a `(values ...)`, keeping return-position status only on the components whose
// declared return-type slot publishes an effect variable. C2 hid an effectful callback in the `(vec any)`
// component of a `(values (Box !e) (vec any))` return, which publishes none and must not be covered.
func xaFncapPushValuesLoop(args any, idx any, comps any, bnd any, nbnd any, stk any) any {
	if (pairp(args) == nil) {
		return stk
	} else {
		return xaFncapPushValuesLoop(
			alTail(args),
			(idx + 1),
			comps,
			bnd,
			nbnd,
			alCons(alCons(alHead(args), func() any { if (xaFncapRawtEvars([]any{xaNthSafe(idx, comps)}, nil) == nil) { return nbnd }; return bnd }()), stk),
		)
	}
}

// Entry point of `xa-fncap-push-values-loop`, skipped when the function publishes no effect variable at all.
func xaFncapPushValues(args any, bnd any, rem any, effctx any) any {
	if (xaNthSafe(4, effctx) == nil) {
		return xaPushExprsWith(bnd, rem, args)
	} else {
		return xaFncapPushValuesLoop(
			args,
			0,
			xaFncapValuesComps(xaNthSafe(5, effctx)),
			bnd,
			xaFncapNoret(bnd, effctx),
			rem,
		)
	}
}

// Explicit-stack per-function capability/effect scanner tracking caps, callees, escapes (escaping `!e` callbacks need
// `!e` declared), parallel workers, typed-effect args, and `!T`/typed binders (alias-expanded `!` binders rejected).
func xaFncapScanLoop(stk any, funs any, st any, effctx any) any {
	if (stk == nil) {
		return st
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := alHead(it)
		bnd := alTail(it)
		if symbolp(expr) {
			nm := alStr(expr)
			bh := xaAvlGet(nm, bnd)
			if (bh == nil) {
				if (((alLen(nm) > 0) &&
						(alAt(nm, 0) == 95) &&
						(alEqual(nm, "__xa_par_run") || alEqual(nm, "__xa_future"))) ||
					alEq(expr, alSym("pmap")) ||
					alEq(expr, alSym("pmap-vec")) ||
					alEq(expr, alSym("pfold"))) {
					panic(alCat("Capability error: ", alCat(nm, " cannot be used as first-class value (worker purity requires direct call)")))
				} else {
					st0 := xaFncapMarkUqName(st, nm, effctx)
					rc := func() any { if alTruthy(xaExternCP(nm, nth(0, effctx))) { return "ffi" }; return xaOpRequiredCap(nm) }()
					if (!(rc == nil)) {
						return xaFncapScanLoop(rem, funs, xaFncapStEscbi(st0, nm, rc), effctx)
					} else if alTruthy(xaSbHasP(nm, funs)) {
						return xaFncapScanLoop(rem, funs, xaFncapStEscfn(st0, nm), effctx)
					} else {
						return xaFncapScanLoop(rem, funs, st0, effctx)
					}
				}
			} else if (xaSbHasP(" ?has_eff_bnd", bnd) == nil) {
				return xaFncapScanLoop(rem, funs, st, effctx)
			} else {
				bv := alTail(bh)
				if (pairp(bv) &&
					alEqual(alHead(bv), "eff") &&
					(xaNthSafe(3, bv) == nil) &&
					((!(alEqual(nth(1, bv), 0))) || (!(nth(2, bv) == nil)))) {
					_evok := xaFncapChkEvarsDecl(nth(2, bv), nth(2, effctx), nth(1, effctx), alCat("escaping ", nm))
					retok := alAnd(
						(xaSbHasP(" ?noret", bnd) == nil),
						func() any {
							return xaFncapEvarsAllInP(nth(2, bv), xaNthSafe(4, effctx))
						},
					)
					st1 := xaFncapStEvars(xaFncapStMask(st, nth(1, bv)), nth(2, bv))
					return xaFncapScanLoop(
						rem,
						funs,
						func() any {
							if (!(alEqual(nth(1, bv), 0))) {
								return xaFncapStEscpv(st1, nm, alHead(xaMaskToCaps(nth(1, bv))))
							} else if alTruthy(retok) {
								return st1
							} else {
								return xaFncapStEscpv(st1, nm, "dyn")
							}
						}(),
						effctx,
					)
				} else {
					return xaFncapScanLoop(rem, funs, st, effctx)
				}
			}
		} else if (pairp(expr) == nil) {
			return xaFncapScanLoop(rem, funs, st, effctx)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaFncapScanLoop(xaPushExprsWith(bnd, rem, expr), funs, xaFncapStInd(st), effctx)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaFncapScanLoop(rem, funs, st, effctx)
				case alSym("let"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapScanLoop(rem, funs, st, effctx)
					} else {
						bnds := alHead(args)
						body := alTail(args)
						lr := xaFncapScanLetBnds(bnds, bnds, body, bnd, bnd, funs, st, rem, effctx)
						return xaFncapScanLoop(xaPushExprsWith(nth(0, lr), nth(2, lr), body), funs, nth(1, lr), effctx)
					}
				case alSym("let*"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapScanLoop(rem, funs, st, effctx)
					} else {
						body := alTail(args)
						lr := xaFncapScanLetstarBnds(alHead(args), body, bnd, funs, st, rem, effctx)
						return xaFncapScanLoop(xaPushExprsWith(nth(0, lr), nth(2, lr), body), funs, nth(1, lr), effctx)
					}
				case alSym("mv-let"), alSym("bind"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaFncapScanLoop(rem, funs, st, effctx)
					} else {
						_uqok := xaChkBinderUniqLoop(alHead(args))
						_nvok := xaChkBinderNotValuesLoop(alHead(args))
						nbnd := xaSymSetAddList(xaPureParamNames(alHead(args), nil), bnd)
						st1 := func() any { if alTruthy(xaPureTypedBinderP(alHead(args))) { return xaFncapStUniqBit(st, 10) }; return st }()
						s1 := alCons(alCons(nth(1, args), xaFncapNoret(bnd, effctx)), xaPushExprsWith(nbnd, rem, alTail(alTail(args))))
						return xaFncapScanLoop(s1, funs, st1, effctx)
					}
				case alSym("lambda"):
					if (pairp(args) == nil) {
						return xaFncapScanLoop(rem, funs, st, effctx)
					} else {
						lh := xaParseLambdaHdr(args)
						_rtok := func() any { if (alTruthy(nth(2, lh)) && alTruthy(xaLamRetHasUniqP(nth(3, lh)))) { return func() any { panic("Type error: uniqueness annotation ! is not supported in lambda return type") }() }; return true }()
						_lhok := xaChkLamHdrTypes(lh)
						nbnd := xaSymSetAddList(nth(1, lh), bnd)
						st1 := func() any { if alTruthy(xaUqPsHasUniqP(nth(0, lh))) { return xaFncapStUniq(st) }; return st }()
						st2 := xaFncapStUniqBit(
							st1,
							func() any { if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) { return 10 }; return 8 }(),
						)
						return xaFncapScanLoop(rem, funs, xaFncapStEsclam(st2, nbnd, nth(4, lh)), effctx)
					}
				case alSym("cond"):
					return xaFncapScanLoop(xaFncapPushCond(args, bnd, rem), funs, st, effctx)
				case alSym("case"):
					if (pairp(args) == nil) {
						return xaFncapScanLoop(rem, funs, st, effctx)
					} else {
						s1 := alCons(alCons(alHead(args), bnd), rem)
						return xaFncapScanLoop(xaFncapPushCase(alTail(args), bnd, s1), funs, st, effctx)
					}
				case alSym("if"):
					s1 := func() any {
						if (pairp(args) &&
							symbolp(alHead(args)) &&
							alTruthy(xaSbHasP(" ?has_eff_bnd", bnd)) &&
							(!(xaFncapBndPeff(alStr(alHead(args)), bnd) == nil))) {
							return xaFncapPushExprs(bnd, rem, alTail(args))
						} else {
							return xaFncapPushExprs(bnd, rem, args)
						}
					}()
					return xaFncapScanLoop(s1, funs, st, effctx)
				case alSym("and"), alSym("or"), alSym("progn"), alSym("catch-return"), alSym("return-val"):
					return xaFncapScanLoop(xaFncapPushExprs(bnd, rem, args), funs, st, effctx)
				case alSym("values"):
					return xaFncapScanLoop(xaFncapPushValues(args, bnd, rem, effctx), funs, st, effctx)
				case alSym("with-arena"):
					return xaFncapScanLoop(xaPushExprsWith(bnd, rem, args), funs, xaFncapStUniq(st), effctx)
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							return xaFncapScanLoop(rem, funs, st, effctx)
						} else if alEqual(hn, "__xa_setq") {
							s1 := func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), bnd), rem) }; return rem }()
							return xaFncapScanLoop(s1, funs, xaFncapStUniqBit(st, 4), effctx)
						} else if alEqual(hn, "__xa_uniq") {
							s1 := func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), bnd), rem) }; return rem }()
							b1 := func() any { if (pairp(args) && (!(alHead(args) == nil))) { return 1 }; return 0 }()
							b2 := func() any { if (pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return 2 }; return 0 }()
							bits := (8 | (b1 | b2))
							st1 := xaFncapStUniqBit(st, bits)
							return xaFncapScanLoop(s1, funs, st1, effctx)
						} else if alEqual(hn, "__xa_while") {
							return xaFncapScanLoop(xaPushExprsWith(bnd, rem, args), funs, st, effctx)
						} else {
							return xaFncapScanCall(hn, args, bnd, rem, funs, st, effctx)
						}
					} else {
						return xaFncapScanCall(hn, args, bnd, rem, funs, st, effctx)
					}
				}
			}
		}
	}
}

// Extracts `'lam` payload `(nbnd lbody)` entries from `targs` onto `acc` for transitive worklist scanning.
func xaFncapTargsLams(targs any, acc any) any {
	if (targs == nil) {
		return acc
	} else {
		ta := alHead(targs)
		return xaFncapTargsLams(
			alTail(targs),
			func() any { if alEq(nth(3, ta), alSym("lam")) { return alCons(nth(4, ta), acc) }; return acc }(),
		)
	}
}

// Bitwise-ORs required capability masks of escaping effectful builtins from typed-effect callbacks into `mask`;
// a name an `(extern-c ...)` of the module binds (`stypes`) is a foreign function, charged `!ffi`.
func xaFncapEscbisMask(escbis any, stypes any, mask any) any {
	if (escbis == nil) {
		return mask
	} else {
		rc := func() any { if alTruthy(xaExternCP(alHead(escbis), stypes)) { return "ffi" }; return xaOpRequiredCap(alHead(escbis)) }()
		return xaFncapEscbisMask(
			alTail(escbis),
			stypes,
			func() any { if (rc == nil) { return mask }; return (mask | xaCapOneMask(rc)) }(),
		)
	}
}

// Explicit-worklist analyzer computing transitive caps, indirection, escaping/worker refs, nested typed-effect
// args, invoked effect variables, and nested escaping lambdas of an escaping or worker lambda.
func xaFncapAnalyzeLamWork(work any, funs any, caps any, ind any, effesc any, callist any, escfns any, pmapfns any, pmaplams any, escbis any, hasu any, targs any, evars any, esclams any, effctx any) any {
	if (work == nil) {
		return []any{
			caps,
			ind,
			effesc,
			callist,
			escfns,
			pmapfns,
			pmaplams,
			escbis,
			hasu,
			targs,
			evars,
			esclams,
		}
	} else {
		lam := alHead(work)
		nbnd := nth(0, lam)
		lbody := nth(1, lam)
		lst := xaFncapScanLoop(xaPushExprsWith(nbnd, nil, lbody), funs, xaFncapStNew(0), effctx)
		nwork0 := xaAppendFast(nth(6, lst), alTail(work))
		nwork := xaFncapTargsLams(nth(11, lst), nwork0)
		return xaFncapAnalyzeLamWork(
			nwork,
			funs,
			(nth(0, lst) | caps),
			alOr(ind, func() any { return nth(3, lst) }),
			alOr(effesc, func() any { return nth(4, lst) }),
			xaFncapUnionCaps(nth(2, lst), callist),
			xaFncapUnionCaps(nth(5, lst), escfns),
			xaFncapUnionCaps(nth(7, lst), pmapfns),
			xaAppendFast(nth(8, lst), pmaplams),
			xaFncapUnionCaps(nth(9, lst), escbis),
			(hasu | nth(10, lst)),
			xaAppendFast(nth(11, lst), targs),
			xaFncapUnionCaps(nth(12, lst), evars),
			xaAppendFast(nth(6, lst), esclams),
			effctx,
		)
	}
}

// Analyzes all typed-effect call-site arguments (`'lam` entries scanned into `'lamrec` records that keep slot 5, the
// container-expansion flag `xa-fncap-targs-cont-ee-p` reads), propagating worker-purity targets, indirection, `hasu`,
// and nested escaping closures/fns/builtins while keeping outer callbacks out of `esclams`.
func xaFncapAnalyzeTargsLoop(todo any, funs any, effctx any, ind any, effesc any, escfns any, pmapfns any, pmaplams any, escbis any, hasu any, esclams any, acc any) any {
	if (todo == nil) {
		return []any{ind, pmapfns, pmaplams, hasu, reverse(acc), effesc, escfns, escbis, esclams}
	} else {
		ta := alHead(todo)
		kind := nth(3, ta)
		if alEq(kind, alSym("lam")) {
			lr := xaFncapAnalyzeLamWork(
				[]any{nth(4, ta)},
				funs,
				0,
				nil,
				nil,
				nil,
				nil,
				nil,
				nil,
				nil,
				0,
				nil,
				nil,
				nil,
				effctx,
			)
			ntodo := xaAppendFast(nth(9, lr), alTail(todo))
			nta := []any{nth(0, ta), nth(1, ta), nth(2, ta), alSym("lamrec"), lr, xaNthSafe(5, ta)}
			return xaFncapAnalyzeTargsLoop(
				ntodo,
				funs,
				effctx,
				alOr(ind, func() any { return nth(1, lr) }),
				alOr(effesc, func() any { return nth(2, lr) }),
				xaFncapUnionCaps(nth(4, lr), escfns),
				xaFncapUnionCaps(nth(5, lr), pmapfns),
				xaAppendFast(nth(6, lr), pmaplams),
				xaFncapUnionCaps(nth(7, lr), escbis),
				(hasu | nth(8, lr)),
				xaAppendFast(nth(11, lr), esclams),
				alCons(nta, acc),
			)
		} else {
			return xaFncapAnalyzeTargsLoop(
				alTail(todo),
				funs,
				effctx,
				ind,
				effesc,
				escfns,
				pmapfns,
				pmaplams,
				escbis,
				hasu,
				esclams,
				alCons(ta, acc),
			)
		}
	}
}

// Analyzes a list of captured lambdas individually (including nested typed-effect call args) and aggregates
// their combined capabilities, dependencies, uniqueness flags, and analyzed typed-effect arguments.
func xaFncapAnalyzeLams(lams any, funs any, caps any, ind any, callist any, escfns any, pmapfns any, pmaplams any, hasu any, targs any, effctx any, acc any) any {
	if (lams == nil) {
		return []any{caps, ind, callist, escfns, pmapfns, pmaplams, hasu, reverse(acc), targs}
	} else {
		r0 := xaFncapAnalyzeLamWork(
			[]any{alHead(lams)},
			funs,
			0,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			0,
			nil,
			nil,
			nil,
			effctx,
		)
		tr := func() any { if (nth(9, r0) == nil) { return []any{nil, nil, nil, 0, nil, nil, nil, nil, nil} }; return xaFncapAnalyzeTargsLoop(nth(9, r0), funs, effctx, nil, nil, nil, nil, nil, nil, 0, nil, nil) }()
		atargs := nth(4, tr)
		r := []any{
			nth(0, r0),
			alOr(nth(1, r0), func() any { return nth(0, tr) }),
			alOr(nth(2, r0), func() any { return nth(5, tr) }),
			nth(3, r0),
			xaFncapUnionCaps(nth(6, tr), nth(4, r0)),
			xaFncapUnionCaps(nth(1, tr), nth(5, r0)),
			xaAppendFast(nth(2, tr), nth(6, r0)),
			xaFncapUnionCaps(nth(7, tr), nth(7, r0)),
			(nth(8, r0) | nth(3, tr)),
			atargs,
			nth(10, r0),
		}
		return xaFncapAnalyzeLams(
			alTail(lams),
			funs,
			(nth(0, r) | caps),
			alOr(ind, func() any { return nth(1, r) }),
			xaFncapUnionCaps(nth(3, r), callist),
			xaFncapUnionCaps(nth(4, r), escfns),
			xaFncapUnionCaps(nth(5, r), pmapfns),
			xaAppendFast(nth(6, r), pmaplams),
			(hasu | nth(8, r)),
			xaAppendFast(atargs, targs),
			effctx,
			alCons(r, acc),
		)
	}
}

// Tests whether any callee dependency is an external declaration lacking `.xao2` capability metadata
// (forcing conservative `ind`).
func xaFncapHasUnknownExtP(deps any, funs any, globs any) any {
	if (deps == nil) {
		return nil
	} else {
		d := alHead(deps)
		frec := xaSbGetVal(d, funs)
		if ((!(frec == nil)) && (nth(3, frec) == nil) && (xaFncapExtLookup(d, globs) == nil)) {
			return true
		} else {
			return xaFncapHasUnknownExtP(alTail(deps), funs, globs)
		}
	}
}

// Transitively analyzes nested parallel-worker lambdas discovered inside outer parallel workers,
// preserving all nested typed-effect arguments for capability propagation and checking.
func xaFncapCollectPlamsLoop(todo any, funs any, ind any, pmapfns any, pelams any, hasu any, ptargs any, effctx any) any {
	if (todo == nil) {
		return []any{ind, pmapfns, pelams, hasu, ptargs}
	} else {
		pr := xaFncapAnalyzeLams(todo, funs, 0, nil, nil, nil, nil, nil, 0, nil, effctx, nil)
		return xaFncapCollectPlamsLoop(
			nth(5, pr),
			funs,
			alOr(ind, func() any { return nth(1, pr) }),
			xaFncapUnionCaps(nth(4, pr), pmapfns),
			xaAppendFast(nth(7, pr), pelams),
			(hasu | nth(6, pr)),
			xaAppendFast(nth(8, pr), ptargs),
			effctx,
		)
	}
}

// Pushes a function body onto the scan stack, marking every form but the last as outside return position:
// only the value the function actually returns is published by its declared return type, so a callback
// escaping into an earlier statement is not covered by the return type's effect variables.
func xaFncapPushBodyLoop(bnd any, nbnd any, exprs any, acc any) any {
	if (pairp(exprs) == nil) {
		return acc
	} else if (pairp(alTail(exprs)) == nil) {
		return alCons(alCons(alHead(exprs), bnd), acc)
	} else {
		return xaFncapPushBodyLoop(bnd, nbnd, alTail(exprs), alCons(alCons(alHead(exprs), nbnd), acc))
	}
}

// Entry point of `xa-fncap-push-body-loop`, skipped entirely when the function publishes no effect
// variable in its return type (then no escape is ever covered and the marker would only cost work).
func xaFncapPushBody(bnd any, exprs any, effctx any) any {
	if (xaNthSafe(4, effctx) == nil) {
		return xaPushExprsWith(bnd, nil, exprs)
	} else {
		return xaFncapPushBodyLoop(bnd, xaFncapNoret(bnd, effctx), exprs, nil)
	}
}

// Scans an expression list and all nested escaping/worker/typed-effect lambdas into an 11-slot function capability summary record.
func xaFncapScanExprs(exprs any, bnd0 any, funs any, globs any, effctx any) any {
	st0 := xaFncapScanLoop(xaFncapPushBody(bnd0, exprs, effctx), funs, xaFncapStNew(0), effctx)
	if ((nth(6, st0) == nil) && (nth(8, st0) == nil) && (nth(11, st0) == nil)) {
		prop0 := xaFncapUnionCaps(nth(5, st0), nth(2, st0))
		ownInd := xaFncapIndJoin(
			nth(3, st0),
			func() any { if alTruthy(xaFncapHasUnknownExtP(prop0, funs, globs)) { return true }; return nil }(),
		)
		return []any{
			nth(0, st0),
			ownInd,
			prop0,
			nth(4, st0),
			nth(5, st0),
			nil,
			nth(7, st0),
			nil,
			nth(9, st0),
			nth(10, st0),
			nil,
		}
	} else {
		tr := xaFncapAnalyzeTargsLoop(nth(11, st0), funs, effctx, nil, nil, nil, nil, nil, nil, 0, nil, nil)
		allElamRaw := xaAppendFast(nth(8, tr), nth(6, st0))
		er := xaFncapAnalyzeLams(allElamRaw, funs, 0, nil, nil, nil, nil, nil, 0, nil, effctx, nil)
		allPlams := xaAppendFast(nth(2, tr), xaAppendFast(nth(8, st0), nth(5, er)))
		pr := xaFncapCollectPlamsLoop(allPlams, funs, nil, nil, nil, 0, nil, effctx)
		allTargs := xaAppendFast(nth(4, tr), xaAppendFast(nth(8, er), nth(4, pr)))
		allEffesc := alOr(nth(4, st0), func() any { return nth(5, tr) })
		allEscfns := xaFncapUnionCaps(nth(6, tr), nth(5, st0))
		allEscbis := xaFncapUnionCaps(nth(7, tr), nth(9, st0))
		prop0 := xaFncapUnionCaps(
			nth(3, er),
			xaFncapUnionCaps(nth(2, er), xaFncapUnionCaps(allEscfns, nth(2, st0))),
		)
		ownInd := xaFncapIndJoin(
			nth(3, st0),
			xaFncapIndJoin(
				nth(1, er),
				xaFncapIndJoin(
					nth(0, tr),
					xaFncapIndJoin(
						nth(0, pr),
						func() any { if alTruthy(xaFncapHasUnknownExtP(prop0, funs, globs)) { return true }; return nil }(),
					),
				),
			),
		)
		caps0 := (xaFncapEscbisMask(nth(7, tr), nth(0, effctx), 0) | (nth(0, er) | nth(0, st0)))
		allPfns := xaFncapUnionCaps(
			nth(1, tr),
			xaFncapUnionCaps(nth(1, pr), xaFncapUnionCaps(nth(4, er), nth(7, st0))),
		)
		hasu := (nth(10, st0) | (nth(6, er) | (nth(3, tr) | nth(3, pr))))
		return []any{
			caps0,
			ownInd,
			prop0,
			allEffesc,
			allEscfns,
			nth(7, er),
			allPfns,
			nth(2, pr),
			allEscbis,
			hasu,
			allTargs,
		}
	}
}

// Collects every effect variable a raw type expression mentions, so an escaping effect-polymorphic value
// is allowed exactly when the function's declared return type publishes that effect to its caller.
func xaFncapRawtEvars(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			ev := xaEffTokenName(x)
			return xaFncapRawtEvars(
				rem,
				func() any { if stringp(ev) { return xaFncapAddCap(ev, acc) }; return acc }(),
			)
		} else if pairp(x) {
			return xaFncapRawtEvars(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else {
			return xaFncapRawtEvars(rem, acc)
		}
	}
}

// Early-out predicate testing whether a raw type expression tree contains any `!e` effect variable token.
func xaFncapRawtHasEvarP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if stringp(xaEffTokenName(x)) {
				return true
			} else {
				return xaFncapRawtHasEvarP(rem)
			}
		} else if pairp(x) {
			return xaFncapRawtHasEvarP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaFncapRawtHasEvarP(rem)
		}
	}
}

// True when any element of a raw parameter type list is a compound list (only compound types can carry `(fn ... eff)`).
func xaFncapRawpsHasPairP(ps any) any {
	if (ps == nil) {
		return nil
	} else if pairp(alHead(ps)) {
		return true
	} else {
		return xaFncapRawpsHasPairP(alTail(ps))
	}
}

// Single pass over `stypes` keys indexing `" ?gfn:"` and `" ?fneffdecl:"` entries and detecting return-effect polymorphism.
func xaFncapIndexStypes(ks any, stypes any, gfn any, fneff any, retp any) any {
	if (ks == nil) {
		return []any{gfn, fneff, retp}
	} else {
		k := alHead(ks)
		n := alLen(k)
		if ((n >= 6) && alTruthy(stringEqAt(k, 0, " ?gfn:"))) {
			fn := alSub(k, 6, n)
			g := alGet(stypes, k)
			nretp := func() any { if (alTruthy(retp) || (alTail(g) == nil)) { return retp }; return xaFncapRawtHasEvarP([]any{alTail(g)}) }()
			return xaFncapIndexStypes(alTail(ks), stypes, alPut(gfn, fn, g), fneff, nretp)
		} else if ((n >= 12) && alTruthy(stringEqAt(k, 0, " ?fneffdecl:"))) {
			return xaFncapIndexStypes(
				alTail(ks),
				stypes,
				gfn,
				alPut(fneff, alSub(k, 12, n), alGet(stypes, k)),
				retp,
			)
		} else {
			return xaFncapIndexStypes(alTail(ks), stypes, gfn, fneff, retp)
		}
	}
}

// Precomputes effect-annotated parameter lists for every function in `gfn` that declares compound parameter types.
func xaFncapBuildEpm(ks any, gfn any, fneff any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		fn := alHead(ks)
		rawps := alHead(alGet(gfn, fn))
		if alTruthy(xaFncapRawpsHasPairP(rawps)) {
			eps := xaFncapEffParamsLoop(
				rawps,
				0,
				func() any { if (fneff == nil) { return nil }; return alGet(fneff, fn) }(),
				nil,
			)
			return xaFncapBuildEpm(
				alTail(ks),
				gfn,
				fneff,
				func() any { if (eps == nil) { return acc }; return alPut(acc, fn, eps) }(),
			)
		} else {
			return xaFncapBuildEpm(alTail(ks), gfn, fneff, acc)
		}
	}
}

// Builds compact lookup tables `#(gfn-idx fneff-idx eff-params-idx has-ret-evars-p upstr)` once per `xa-check-fn-caps-mod`.
func xaFncapBuildIdx(stypes any, upstr any) any {
	if ((stypes == nil) ||
		((xaSbHasP(" ?has_gen", stypes) == nil) && (xaSbHasP(" ?has_fneffdecl", stypes) == nil))) {
		return []any{nil, nil, nil, nil, upstr}
	} else {
		ir := xaFncapIndexStypes(mapKeys(stypes), stypes, map[any]any{}, map[any]any{}, nil)
		gfn0 := nth(0, ir)
		fneff0 := nth(1, ir)
		retp := nth(2, ir)
		gfn := func() any { if (alLen(gfn0) == 0) { return nil }; return gfn0 }()
		fneff := func() any { if (alLen(fneff0) == 0) { return nil }; return fneff0 }()
		epm0 := func() any { if (gfn == nil) { return nil }; return xaFncapBuildEpm(mapKeys(gfn), gfn, fneff, map[any]any{}) }()
		epm := func() any { if ((epm0 == nil) || (alLen(epm0) == 0)) { return nil }; return epm0 }()
		return []any{gfn, fneff, epm, retp, upstr}
	}
}

// Scans one function into `(rec1 . has5-p)`, or `nil` for extern/bodyless declarations, using precomputed `fidx`.
func xaFncapInitOne(fn any, fncaps any, funs any, globs any, stypes any, notc any, fidx any) any {
	frec := xaSbGetVal(fn, funs)
	if ((frec == nil) || (nth(3, frec) == nil)) {
		return nil
	} else {
		params := nth(2, frec)
		body := nth(3, frec)
		gfn := func() any { if (fidx == nil) { return nil }; return alAt(fidx, 0) }()
		fneff := func() any { if (fidx == nil) { return nil }; return alAt(fidx, 1) }()
		ghit := func() any {
			if (!(fidx == nil)) {
				if (gfn == nil) {
					return nil
				} else {
					return alGet(gfn, fn)
				}
			} else if (stypes == nil) {
				return nil
			} else {
				return xaSbGetVal(alCat(" ?gfn:", fn), stypes)
			}
		}()
		rawps := func() any { if (ghit == nil) { return nil }; return alHead(ghit) }()
		bnd0 := xaFncapInitBnd(params, rawps, nil)
		efdecl := func() any {
			if (!(fidx == nil)) {
				if (fneff == nil) {
					return nil
				} else {
					return alGet(fneff, fn)
				}
			} else if ((stypes == nil) || (xaSbHasP(" ?has_fneffdecl", stypes) == nil)) {
				return nil
			} else {
				return xaSbGetVal(alCat(" ?fneffdecl:", fn), stypes)
			}
		}()
		efset := func() any { if (efdecl == nil) { return nil }; return xaStrListToAvl(efdecl, nil) }()
		retefs := func() any { if ((ghit == nil) || (alTail(ghit) == nil) || ((!(fidx == nil)) && (alAt(fidx, 3) == nil))) { return nil }; return xaFncapRawtEvars([]any{alTail(ghit)}, nil) }()
		effctx := []any{
			stypes,
			fn,
			efset,
			notc,
			retefs,
			func() any { if (ghit == nil) { return nil }; return alTail(ghit) }(),
			fidx,
		}
		rec := xaFncapScanExprs(body, bnd0, funs, globs, effctx)
		chit := xaSbGet(fn, fncaps)
		cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
		dcaps := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
		rec1 := func() any {
			if alTruthy(xaStrInListP("dyn", dcaps)) {
				c1 := (256 | nth(0, rec))
				return []any{
					c1,
					nth(1, rec),
					nth(2, rec),
					nth(3, rec),
					nth(4, rec),
					nth(5, rec),
					nth(6, rec),
					nth(7, rec),
					nth(8, rec),
					nth(9, rec),
					nth(10, rec),
				}
			} else {
				return rec
			}
		}()
		return alCons(rec1, (!(alTail(alTail(alTail(alTail(frec)))) == nil)))
	}
}

// True when a scanned function summary may need post-typecheck let/lambda annotation stripping.
func xaFncapRecNeedsLaP(rec1 any, has5 any) any {
	return alOr(
		has5,
		func() any {
			return ((!((nth(9, rec1) & 10) == 0)) ||
				(!(nth(5, rec1) == nil)) ||
				(!(nth(7, rec1) == nil)) ||
				(!(nth(10, rec1) == nil)))
		},
	)
}

// Sequential capability-summary scanner over `names`, collecting `tbl`, `depnames`, `hasu`, and per-feature function sets.
func xaFncapInitInfoSeq(names any, fncaps any, funs any, globs any, stypes any, notc any, fidx any, tbl any, depnames any, hasu any, uqfns any, lafns any, sqfns any) any {
	if (names == nil) {
		return []any{tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)}
	} else {
		fn := alHead(names)
		r := xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx)
		if (r == nil) {
			return xaFncapInitInfoSeq(
				alTail(names),
				fncaps,
				funs,
				globs,
				stypes,
				notc,
				fidx,
				tbl,
				depnames,
				hasu,
				uqfns,
				lafns,
				sqfns,
			)
		} else {
			rec1 := alHead(r)
			has5 := alTail(r)
			h := nth(9, rec1)
			ndep := func() any { if ((nth(2, rec1) == nil) && (nth(10, rec1) == nil)) { return depnames }; return alCons(fn, depnames) }()
			nuq := func() any { if alTruthy(xaFncapRecNeedsUqP(rec1, fidx)) { return alPut(uqfns, fn, true) }; return uqfns }()
			nla := func() any { if alTruthy(xaFncapRecNeedsLaP(rec1, has5)) { return alCons(fn, lafns) }; return lafns }()
			nsq := func() any { if ((h & 4) == 0) { return sqfns }; return alCons(fn, sqfns) }()
			return xaFncapInitInfoSeq(
				alTail(names),
				fncaps,
				funs,
				globs,
				stypes,
				notc,
				fidx,
				xaSbPut(fn, rec1, tbl),
				ndep,
				(hasu | h),
				nuq,
				nla,
				nsq,
			)
		}
	}
}

// Worker loop scanning one slice of function names into IPC-safe `(fn rec1 has5)` or `('deep . fn)` entries.
func xaFncapInitChunkLoop(names any, fncaps any, funs any, globs any, stypes any, notc any, fidx any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		r := xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx)
		if (r == nil) {
			return xaFncapInitChunkLoop(alTail(names), fncaps, funs, globs, stypes, notc, fidx, acc)
		} else {
			rec1 := alHead(r)
			has5 := alTail(r)
			return xaFncapInitChunkLoop(
				alTail(names),
				fncaps,
				funs,
				globs,
				stypes,
				notc,
				fidx,
				alCons(func() any { if alTruthy(xaAstExceedsDepthP(rec1, 200)) { return alCons(alSym("deep"), fn) }; return []any{fn, rec1, has5} }(), acc),
			)
		}
	}
}

// `pmap-vec` worker entry scanning one slice of functions for `xa-fncap-init-info-par`.
func xaFncapInitChunkWorker(task any) any {
	return xaFncapInitChunkLoop(
		alAt(task, 0),
		alAt(task, 1),
		alAt(task, 2),
		alAt(task, 3),
		alAt(task, 4),
		alAt(task, 5),
		alAt(task, 6),
		nil,
	)
}

// Builds the vector of chunk tasks for parallel `xa-fncap-init-info-par`.
func xaFncapMkInitTasks(chunks any, fncaps any, funs any, globs any, stypes any, notc any, fidx any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaFncapMkInitTasks(
			alTail(chunks),
			fncaps,
			funs,
			globs,
			stypes,
			notc,
			fidx,
			alCons([]any{alHead(chunks), fncaps, funs, globs, stypes, notc, fidx}, acc),
		)
	}
}

// Merges one chunk's `(fn rec1 has5)` / `('deep . fn)` records into the capability summary tables in exact order.
func xaFncapMergeInitItems(items any, tbl any, depnames any, hasu any, uqfns any, lafns any, sqfns any, fncaps any, funs any, globs any, stypes any, notc any, fidx any) any {
	if (items == nil) {
		return []any{tbl, depnames, hasu, uqfns, lafns, sqfns}
	} else {
		it := alHead(items)
		if alEq(alHead(it), alSym("deep")) {
			fn := alTail(it)
			r := xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx)
			rec1 := alHead(r)
			has5 := alTail(r)
			h := nth(9, rec1)
			ndep := func() any { if ((nth(2, rec1) == nil) && (nth(10, rec1) == nil)) { return depnames }; return alCons(fn, depnames) }()
			nuq := func() any { if alTruthy(xaFncapRecNeedsUqP(rec1, fidx)) { return alPut(uqfns, fn, true) }; return uqfns }()
			nla := func() any { if alTruthy(xaFncapRecNeedsLaP(rec1, has5)) { return alCons(fn, lafns) }; return lafns }()
			nsq := func() any { if ((h & 4) == 0) { return sqfns }; return alCons(fn, sqfns) }()
			return xaFncapMergeInitItems(
				alTail(items),
				xaSbPut(fn, rec1, tbl),
				ndep,
				(hasu | h),
				nuq,
				nla,
				nsq,
				fncaps,
				funs,
				globs,
				stypes,
				notc,
				fidx,
			)
		} else {
			fn := nth(0, it)
			rec1 := nth(1, it)
			has5 := nth(2, it)
			h := nth(9, rec1)
			ndep := func() any { if ((nth(2, rec1) == nil) && (nth(10, rec1) == nil)) { return depnames }; return alCons(fn, depnames) }()
			nuq := func() any { if alTruthy(xaFncapRecNeedsUqP(rec1, fidx)) { return alPut(uqfns, fn, true) }; return uqfns }()
			nla := func() any { if alTruthy(xaFncapRecNeedsLaP(rec1, has5)) { return alCons(fn, lafns) }; return lafns }()
			nsq := func() any { if ((h & 4) == 0) { return sqfns }; return alCons(fn, sqfns) }()
			return xaFncapMergeInitItems(
				alTail(items),
				xaSbPut(fn, rec1, tbl),
				ndep,
				(hasu | h),
				nuq,
				nla,
				nsq,
				fncaps,
				funs,
				globs,
				stypes,
				notc,
				fidx,
			)
		}
	}
}

// Merges all parallel chunk vectors from `xa-fncap-init-info-par` in exact chunk order.
func xaFncapMergeInitVec(resVec any, idx any, n any, tbl any, depnames any, hasu any, uqfns any, lafns any, sqfns any, fncaps any, funs any, globs any, stypes any, notc any, fidx any) any {
	if (idx >= n) {
		return []any{tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)}
	} else {
		m := xaFncapMergeInitItems(
			alAt(resVec, idx),
			tbl,
			depnames,
			hasu,
			uqfns,
			lafns,
			sqfns,
			fncaps,
			funs,
			globs,
			stypes,
			notc,
			fidx,
		)
		return xaFncapMergeInitVec(
			resVec,
			alWrap((idx + 1)),
			n,
			nth(0, m),
			nth(1, m),
			nth(2, m),
			nth(3, m),
			nth(4, m),
			nth(5, m),
			fncaps,
			funs,
			globs,
			stypes,
			notc,
			fidx,
		)
	}
}

// Scans all module functions to build initial capability records using precomputed `fidx`, parallelizing via
// `pmap-vec` only for large non-sandbox modules (>=1024 defs) so small/medium compiles stay single-threaded with no extra GC.
func xaFncapInitInfoPar(names any, fncaps any, funs any, globs any, stypes any, notc any, fidx any, sb any) any {
	n := xaListLen(names)
	if ((sb == nil) && (n >= 1024)) {
		nw := 8
		chunks := xaO2SplitNamesLoop(names, nw, alWrap(alDiv(n, nw)), alMod(n, nw), nil)
		tasks := xaFncapMkInitTasks(chunks, fncaps, funs, globs, stypes, notc, fidx, nil)
		rv := pmapVec(xaFncapInitChunkWorker, tasks)
		return xaFncapMergeInitVec(
			rv,
			0,
			alLen(rv),
			map[any]any{},
			nil,
			0,
			map[any]any{},
			nil,
			nil,
			fncaps,
			funs,
			globs,
			stypes,
			notc,
			fidx,
		)
	} else {
		return xaFncapInitInfoSeq(
			names,
			fncaps,
			funs,
			globs,
			stypes,
			notc,
			fidx,
			map[any]any{},
			nil,
			0,
			map[any]any{},
			nil,
			nil,
		)
	}
}

// Scans all module functions to build initial capability records (adding bit 256 for `!dyn`, seeding effect-annotated
// params in `bnd0`) and tracks uniqueness/typed-binder usage.
func xaFncapInitInfo(names any, fncaps any, funs any, globs any, stypes any, tbl any, depnames any, hasu any, notc any) any {
	fidx := xaFncapBuildIdx(stypes, nil)
	r := xaFncapInitInfoSeq(
		names,
		fncaps,
		funs,
		globs,
		stypes,
		notc,
		fidx,
		func() any { if (tbl == nil) { return map[any]any{} }; return tbl }(),
		depnames,
		hasu,
		map[any]any{},
		nil,
		nil,
	)
	return []any{nth(0, r), nth(1, r), nth(2, r)}
}

// Bitwise-ORs inferred capability masks from all direct and external `.xao2` dependencies into `mask`.
func xaFncapMergeDeps(deps any, info any, globs any, mask any) any {
	if (deps == nil) {
		return mask
	} else {
		d := alHead(deps)
		irec := xaSbGetVal(d, info)
		if (!(irec == nil)) {
			return xaFncapMergeDeps(alTail(deps), info, globs, (nth(0, irec) | mask))
		} else {
			xhit := xaFncapExtLookup(d, globs)
			if (xhit == nil) {
				return xaFncapMergeDeps(alTail(deps), info, globs, mask)
			} else {
				return xaFncapMergeDeps(alTail(deps), info, globs, (alTail(xhit) | mask))
			}
		}
	}
}

// Explicit-worklist helper computing the transitive capability bitmask of analyzed typed-effect arguments.
func xaFncapTargMaskWork(stk any, info any, globs any, stypes any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		ta := alHead(stk)
		rem := alTail(stk)
		kind := nth(3, ta)
		aval := nth(4, ta)
		if alEq(kind, alSym("fn")) {
			return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | xaFncapFnMask(aval, info, globs)))
		} else if alEq(kind, alSym("bi")) {
			return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | alTail(aval)))
		} else if alEq(kind, alSym("peff")) {
			return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | nth(1, aval)))
		} else if alEq(kind, alSym("lamrec")) {
			m1 := xaFncapMergeDeps(nth(3, aval), info, globs, nth(0, aval))
			m2 := xaFncapMergeDeps(nth(4, aval), info, globs, m1)
			nrem := xaAppendFast(nth(9, aval), rem)
			return xaFncapTargMaskWork(nrem, info, globs, stypes, (acc | m2))
		} else {
			return xaFncapTargMaskWork(rem, info, globs, stypes, acc)
		}
	}
}

// Explicit-worklist predicate testing whether any typed-effect arg (including those nested in analyzed lambda
// arguments) passes an unchecked dynamic value (`'dyn`).
func xaFncapTargsHasDynP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		ta := alHead(stk)
		kind := nth(3, ta)
		if alEq(kind, alSym("dyn")) {
			return true
		} else if alEq(kind, alSym("lamrec")) {
			return xaFncapTargsHasDynP(xaAppendFast(nth(9, nth(4, ta)), alTail(stk)))
		} else {
			return xaFncapTargsHasDynP(alTail(stk))
		}
	}
}

// Explicit-worklist predicate testing whether any typed-effect arg invokes a polymorphic effect var, effect-poly fn, or dynamic call (`ind`).
func xaFncapTargsHasPolyOrIndP(stk any, funs any, info any, globs any, stypes any) any {
	if (stk == nil) {
		return nil
	} else {
		ta := alHead(stk)
		rem := alTail(stk)
		kind := nth(3, ta)
		aval := nth(4, ta)
		if alEq(kind, alSym("dyn")) {
			return true
		} else if (alEq(kind, alSym("peff")) && (!(nth(2, aval) == nil))) {
			return true
		} else if alEq(kind, alSym("fn")) {
			irec := xaSbGetVal(aval, info)
			if (((!(stypes == nil)) && (!(xaSbGetVal(alCat(" ?fneffdecl:", aval), stypes) == nil))) ||
				alTruthy(xaFncapUnknownExtP(aval, funs, info, globs)) ||
				((!(irec == nil)) && alTruthy(nth(1, irec)))) {
				return true
			} else {
				return xaFncapTargsHasPolyOrIndP(rem, funs, info, globs, stypes)
			}
		} else if alEq(kind, alSym("lamrec")) {
			if (alTruthy(nth(1, aval)) || (!(nth(10, aval) == nil))) {
				return true
			} else {
				return xaFncapTargsHasPolyOrIndP(xaAppendFast(nth(9, aval), rem), funs, info, globs, stypes)
			}
		} else {
			return xaFncapTargsHasPolyOrIndP(rem, funs, info, globs, stypes)
		}
	}
}

// Propagates polymorphic call-site argument capability masks into the caller's bitmask when `callee` declares `!e` or `!dyn`.
func xaFncapMergeTargs(targs any, fncaps any, info any, globs any, stypes any, mask any) any {
	if (targs == nil) {
		return mask
	} else {
		ta := alHead(targs)
		callee := nth(0, ta)
		eevars := nth(2, ta)
		cdecl := func() any { if ((eevars == nil) || (stypes == nil)) { return nil }; return xaSbGetVal(alCat(" ?fneffdecl:", callee), stypes) }()
		prop := alOr(
			xaFncapAnyInListP(eevars, cdecl),
			func() any {
				return alAnd((!(eevars == nil)), func() any { return xaFncapFnHasdynP(callee, fncaps, info, globs) })
			},
		)
		if alTruthy(prop) {
			am := xaFncapTargMaskWork([]any{ta}, info, globs, stypes, 0)
			return xaFncapMergeTargs(alTail(targs), fncaps, info, globs, stypes, (mask | am))
		} else {
			return xaFncapMergeTargs(alTail(targs), fncaps, info, globs, stypes, mask)
		}
	}
}

// Enforces monomorphic and polymorphic capability bounds on all typed-effect call-site arguments in `targs`.
func xaFncapCheckTargsLoop(fn any, effdeclSet any, targs any, funs any, fncaps any, info any, globs any, stypes any) any {
	if (targs == nil) {
		return true
	} else {
		ta := alHead(targs)
		callee := nth(0, ta)
		emask := nth(1, ta)
		eevars := nth(2, ta)
		kind := nth(3, ta)
		aval := nth(4, ta)
		amask := xaFncapTargMaskWork([]any{ta}, info, globs, stypes, 0)
		if (eevars == nil) {
			if (!(alEqual((amask & emask), amask))) {
				panic(alCat("Capability error in ", alCat(fn, alCat(": argument to ", alCat(callee, alCat(" has effect ", alCat(xaFncapFmtMask(amask), alCat(" exceeding expected ", xaFncapFmtMask(emask)))))))))
			} else if alTruthy(xaFncapTargsHasPolyOrIndP([]any{ta}, funs, info, globs, stypes)) {
				panic(alCat("Capability error in ", alCat(fn, alCat(": polymorphic or dynamic effect argument to ", alCat(callee, alCat(" exceeds expected ", xaFncapFmtMask(emask)))))))
			} else {
				return xaFncapCheckTargsLoop(fn, effdeclSet, alTail(targs), funs, fncaps, info, globs, stypes)
			}
		} else {
			cdecl := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?fneffdecl:", callee), stypes) }()
			prop := alOr(
				xaFncapAnyInListP(eevars, cdecl),
				func() any {
					return xaFncapFnHasdynP(callee, fncaps, info, globs)
				},
			)
			_evok := func() any {
				if (alEq(kind, alSym("peff")) && alTruthy(prop)) {
					return xaFncapChkEvarsDecl(nth(2, aval), effdeclSet, fn, alCat("call to ", callee))
				} else if (alEq(kind, alSym("lamrec")) && alTruthy(prop) && (!(nth(10, aval) == nil))) {
					return xaFncapChkEvarsDecl(nth(10, aval), effdeclSet, fn, alCat("call to ", callee))
				} else {
					return true
				}
			}()
			return xaFncapCheckTargsLoop(fn, effdeclSet, alTail(targs), funs, fncaps, info, globs, stypes)
		}
	}
}

// Tests whether any typed-effect call-site argument passes an effectful callable into a `!dyn` callee (escaping effects).
func xaFncapTargsDynEeP(targs any, funs any, fncaps any, info any, globs any, stypes any) any {
	if (targs == nil) {
		return nil
	} else {
		ta := alHead(targs)
		callee := nth(0, ta)
		eevars := nth(2, ta)
		if ((!(eevars == nil)) &&
			alTruthy(xaFncapFnHasdynP(callee, fncaps, info, globs)) &&
			((!(alEqual(xaFncapTargMaskWork([]any{ta}, info, globs, stypes, 0), 0))) ||
				alTruthy(xaFncapTargsHasPolyOrUnkP([]any{ta}, funs, info, globs)))) {
			return true
		} else {
			return xaFncapTargsDynEeP(alTail(targs), funs, fncaps, info, globs, stypes)
		}
	}
}

// Tests whether any typed-effect call-site argument admitted an EFFECTFUL (or effect-unknown) callable where it
// becomes a first-class value the callee hands back: a container expanded at an effect-checked parameter, or a
// parameter whose effect variable the callee publishes in its declared return type, so the callable may come
// back out through the return value (a generated constructor such as `make-Router` or `HBox` always does, and
// so does `(def (wrap !e) ((f (fn (i64) i64 !e))) -> (fn (i64) i64 !e) !e f)`). Either way the closure can reach
// an `any`-typed or otherwise untyped slot, where an unaccounted dynamic call invokes it with no effect charged.
// Marking the module `has-ee` forces every such unaccounted dynamic call to declare `!dyn` (and every parallel
// worker to stay free of dynamic calls), while an effect-tracked one stays legal. `encl` names the function whose
// arguments `targs` are (nil at top level): a merely polymorphic argument it re-publishes is left to its callers.
func xaFncapTargsContEeP(targs any, encl any, funs any, info any, globs any, stypes any) any {
	if (targs == nil) {
		return nil
	} else {
		ta := alHead(targs)
		cont := (!(xaNthSafe(5, ta) == nil))
		if ((alTruthy(cont) || alTruthy(xaFncapRetPubsEvarsP(nth(0, ta), nth(2, ta), stypes))) &&
			((!(alEqual(xaFncapTargMaskWork([]any{ta}, info, globs, stypes, 0), 0))) ||
				(alTruthy(xaFncapTargsHasPolyOrUnkP([]any{ta}, funs, info, globs)) &&
					(alTruthy(cont) || (xaFncapTargRepubP(ta, encl, funs, info, globs, stypes) == nil))))) {
			return true
		} else {
			return xaFncapTargsContEeP(alTail(targs), encl, funs, info, globs, stypes)
		}
	}
}

// True when a polymorphic typed-effect argument `ta` carries only effect variables (a parameter's own `!e`, or
// those a lambda calls through) that the enclosing function `encl` publishes in its declared return type, as
// `(acr-child-spec id start)` does passing `start` on to `make-ChildSpec`. The callable then leaves `encl` only
// with a value whose type names those variables, so every caller instantiating them with an effectful callable
// is itself marked by `xa-fncap-targs-cont-ee-p`, the same rule that lets `encl` return such a value at all.
func xaFncapTargRepubP(ta any, encl any, funs any, info any, globs any, stypes any) any {
	kind := nth(3, ta)
	aval := nth(4, ta)
	evs := func() any {
		if alEq(kind, alSym("peff")) {
			return nth(2, aval)
		} else if (alEq(kind, alSym("lamrec")) &&
			(xaFncapTargsHasPolyOrUnkP(nth(9, aval), funs, info, globs) == nil)) {
			return nth(10, aval)
		} else {
			return nil
		}
	}()
	ghit := func() any { if ((encl == nil) || (stypes == nil)) { return nil }; return xaSbGetVal(alCat(" ?gfn:", encl), stypes) }()
	return ((!(evs == nil)) &&
		(!(ghit == nil)) &&
		(xaGtypEvarsMinus(evs, xaFncapRawtEvars([]any{alTail(ghit)}, nil), nil) == nil))
}

// True when `callee`'s declared return type mentions one of the effect variables `evs` that a typed-effect
// parameter of it carries, so a callable passed at that parameter may be returned or built into the result.
func xaFncapRetPubsEvarsP(callee any, evs any, stypes any) any {
	if ((evs == nil) || (stypes == nil)) {
		return nil
	} else {
		ghit := xaSbGetVal(alCat(" ?gfn:", callee), stypes)
		return alAnd(
			(!(ghit == nil)),
			func() any {
				return xaFncapAnyInListP(evs, xaFncapRawtEvars([]any{alTail(ghit)}, nil))
			},
		)
	}
}

// Module-wide `xa-fncap-targs-cont-ee-p` sweep across every analyzed function record.
func xaFncapAnyContEeP(names any, funs any, info any, globs any, stypes any) any {
	if (names == nil) {
		return nil
	} else {
		rec := xaSbGetVal(alHead(names), info)
		if ((!(rec == nil)) &&
			alTruthy(xaFncapTargsContEeP(nth(10, rec), alHead(names), funs, info, globs, stypes))) {
			return true
		} else {
			return xaFncapAnyContEeP(alTail(names), funs, info, globs, stypes)
		}
	}
}

// Runs one inter-procedural capability propagation sweep across functions with dependencies or polymorphic effect calls.
func xaFncapFpStep(names any, fncaps any, info any, globs any, stypes any, changed any) any {
	if (names == nil) {
		return alCons(changed, info)
	} else {
		fn := alHead(names)
		rec := xaSbGetVal(fn, info)
		if (rec == nil) {
			return xaFncapFpStep(alTail(names), fncaps, info, globs, stypes, changed)
		} else {
			ocaps := nth(0, rec)
			ncaps0 := xaFncapMergeDeps(nth(2, rec), info, globs, ocaps)
			ncaps := xaFncapMergeTargs(nth(10, rec), fncaps, info, globs, stypes, ncaps0)
			if (!(alEqual(ncaps, ocaps))) {
				nrec := []any{
					ncaps,
					nth(1, rec),
					nth(2, rec),
					nth(3, rec),
					nth(4, rec),
					nth(5, rec),
					nth(6, rec),
					nth(7, rec),
					nth(8, rec),
					nth(9, rec),
					nth(10, rec),
				}
				return xaFncapFpStep(alTail(names), fncaps, xaSbPut(fn, nrec, info), globs, stypes, true)
			} else {
				return xaFncapFpStep(alTail(names), fncaps, info, globs, stypes, changed)
			}
		}
	}
}

// Iterates `xa-fncap-fp-step` to a least fixpoint computing transitive capability masks across the call graph.
func xaFncapFpLoop(names any, fncaps any, info any, globs any, stypes any) any {
	if (names == nil) {
		return info
	} else {
		st := xaFncapFpStep(names, fncaps, info, globs, stypes, nil)
		if alTruthy(alHead(st)) {
			return xaFncapFpLoop(names, fncaps, alTail(st), globs, stypes)
		} else {
			return alTail(st)
		}
	}
}

// Verifies every capability declared on a function (other than `!dyn`) is permitted by the module's `--caps` allowlist.
func xaFncapChkDeclAllowed(fn any, dcaps any, allowed any) any {
	if (dcaps == nil) {
		return true
	} else {
		dc := alHead(dcaps)
		if (alEqual(dc, "dyn") || alTruthy(xaCapAllowedP(dc, allowed))) {
			return xaFncapChkDeclAllowed(fn, alTail(dcaps), allowed)
		} else {
			panic(alCat("Capability error in ", alCat(fn, alCat(": declared !", alCat(dc, " not allowed by module --caps")))))
		}
	}
}

// Verifies every transitively required capability is declared on the function (enforcing pure-by-default semantics).
func xaFncapChkInfCaps(fn any, icaps any, deffcaps any, hasdecl any, rawstr any) any {
	if (icaps == nil) {
		return true
	} else {
		ic := alHead(icaps)
		if alTruthy(xaCapAllowedP(ic, deffcaps)) {
			return xaFncapChkInfCaps(fn, alTail(icaps), deffcaps, hasdecl, rawstr)
		} else if alTruthy(hasdecl) {
			panic(alCat("Capability error in ", alCat(fn, alCat(": requires !", alCat(ic, alCat(" not in ", rawstr))))))
		} else {
			panic(alCat("Capability error in ", alCat(fn, alCat(": requires !", alCat(ic, alCat(" (functions are pure by default; annotate !", alCat(ic, " if intended)")))))))
		}
	}
}

// Looks up a function's transitive capability bitmask from local `info` or external `.xao2` `globs`.
func xaFncapFnMask(nm any, info any, globs any) any {
	irec := xaSbGetVal(nm, info)
	if (!(irec == nil)) {
		return nth(0, irec)
	} else {
		xhit := xaFncapExtLookup(nm, globs)
		if (xhit == nil) {
			return 0
		} else {
			return alTail(xhit)
		}
	}
}

// Checks whether a function is an external declaration with no `.xao2` capability summary (treated as
// potentially effectful).
func xaFncapUnknownExtP(nm any, funs any, info any, globs any) any {
	return alAnd(
		(xaSbHasP(nm, info) == nil),
		func() any {
			return alAnd(
				(xaFncapExtLookup(nm, globs) == nil),
				func() any {
					return func() any {
						frec := xaSbGetVal(nm, funs)
						return ((!(frec == nil)) && (nth(3, frec) == nil))
					}()
				},
			)
		},
	)
}

// Tests whether a local or external function carries the `!dyn` dynamic-effect permission.
func xaFncapFnHasdynP(nm any, fncaps any, info any, globs any) any {
	irec := xaSbGetVal(nm, info)
	if (!(irec == nil)) {
		if (!(alEqual((nth(0, irec) & 256), 0))) {
			return true
		} else {
			chit := xaSbGet(nm, fncaps)
			if ((chit == nil) || (alTail(chit) == nil)) {
				return nil
			} else {
				return alHead(xaFncapSplitDyn(alHead(alTail(chit)), nil, nil))
			}
		}
	} else {
		xhit := xaFncapExtLookup(nm, globs)
		if (xhit == nil) {
			return nil
		} else {
			return (!(alEqual((alTail(xhit) & 256), 0)))
		}
	}
}

// Enforces that every user function passed as a parallel worker
// (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) is strictly pure.
func xaFncapCheckPmapfns(fn any, pmapfns any, funs any, info any, globs any) any {
	if (pmapfns == nil) {
		return true
	} else {
		pfn := alHead(pmapfns)
		if ((!(alEqual(xaFncapFnMask(pfn, info, globs), 0))) ||
			alTruthy(xaFncapUnknownExtP(pfn, funs, info, globs))) {
			panic(alCat("Capability error in ", alCat(fn, alCat(": pmap target ", alCat(pfn, " must be pure")))))
		} else {
			return xaFncapCheckPmapfns(fn, alTail(pmapfns), funs, info, globs)
		}
	}
}

// Tests whether any dependency of a lambda is effectful, unknown-extern, or (when `chk-dyn`) carries `!dyn`.
func xaFncapAnyDepEffP(deps any, funs any, info any, globs any, chkDyn any, fncaps any) any {
	if (deps == nil) {
		return nil
	} else {
		d := alHead(deps)
		if ((!(alEqual(xaFncapFnMask(d, info, globs), 0))) ||
			alTruthy(xaFncapUnknownExtP(d, funs, info, globs)) ||
			(alTruthy(chkDyn) && alTruthy(xaFncapFnHasdynP(d, fncaps, info, globs)))) {
			return true
		} else {
			return xaFncapAnyDepEffP(alTail(deps), funs, info, globs, chkDyn, fncaps)
		}
	}
}

// Explicit-worklist predicate testing whether any typed-effect arg inside an escaping or worker lambda
// invokes a polymorphic effect var or passes an unknown external function (excluding plain `'dyn` indirection,
// which already sets `ind` and is enforced by pass 2 and `xa-fncap-check-pmap-ind`).
func xaFncapTargsHasPolyOrUnkP(stk any, funs any, info any, globs any) any {
	if (stk == nil) {
		return nil
	} else {
		ta := alHead(stk)
		rem := alTail(stk)
		kind := nth(3, ta)
		aval := nth(4, ta)
		if (alEq(kind, alSym("peff")) && (!(nth(2, aval) == nil))) {
			return true
		} else if (alEq(kind, alSym("fn")) && alTruthy(xaFncapUnknownExtP(aval, funs, info, globs))) {
			return true
		} else if alEq(kind, alSym("lamrec")) {
			if (!(nth(10, aval) == nil)) {
				return true
			} else {
				return xaFncapTargsHasPolyOrUnkP(xaAppendFast(nth(9, aval), rem), funs, info, globs)
			}
		} else {
			return xaFncapTargsHasPolyOrUnkP(rem, funs, info, globs)
		}
	}
}

// Decides whether a lambda record can perform or escape any side effect (directly or via callees,
// polymorphic effect vars, nested typed-effect calls, or nested escapes).
func xaFncapLamEffP(lam any, funs any, info any, globs any, fncaps any, stypes any) any {
	return alOr(
		(!(alEqual(nth(0, lam), 0))),
		func() any {
			return alOr(
				nth(2, lam),
				func() any {
					return alOr(
						(!(nth(7, lam) == nil)),
						func() any {
							return alOr(
								(!(xaNthSafe(10, lam) == nil)),
								func() any {
									return alOr(
										(!(alEqual(xaFncapTargMaskWork(nth(9, lam), info, globs, stypes, 0), 0))),
										func() any {
											return alOr(
												xaFncapTargsHasPolyOrUnkP(nth(9, lam), funs, info, globs),
												func() any {
													return alOr(
														xaFncapAnyDepEffP(nth(3, lam), funs, info, globs, true, fncaps),
														func() any {
															return alOr(
																xaFncapAnyDepEffP(nth(4, lam), funs, info, globs, true, fncaps),
																func() any {
																	return xaFncapAnyDepEffP(nth(5, lam), funs, info, globs, true, fncaps)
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
				},
			)
		},
	)
}

// Enforces that every inline parallel-worker lambda is strictly pure.
func xaFncapCheckPelams(fn any, pelams any, funs any, info any, globs any, fncaps any, stypes any) any {
	if (pelams == nil) {
		return true
	} else if alTruthy(xaFncapLamEffP(alHead(pelams), funs, info, globs, fncaps, stypes)) {
		panic(alCat("Capability error in ", alCat(fn, ": pmap worker function must be pure")))
	} else {
		return xaFncapCheckPelams(fn, alTail(pelams), funs, info, globs, fncaps, stypes)
	}
}

// Describes an escaping first-class value in the `!dyn` diagnostic: an effect-carrying parameter or
// binding recorded by `xa-fncap-st-escpv` reads as one (a struct field carrying both `!e` and a concrete
// effect is not a builtin), every other entry is an effectful builtin.
func xaFncapEscWhat(nm any) any {
	if ((alLen(nm) > 5) && alEqual(alSub(nm, 0, 5), " ?pv ")) {
		return alCat("effect-carrying value ", alSub(nm, 5, alLen(nm)))
	} else {
		return alCat("effectful builtin ", nm)
	}
}

// Enforces that effectful builtins cannot escape as first-class values from non-`!dyn` functions and tracks
// module-wide `has-ee`.
func xaFncapCheckEscbis(fn any, hasdyn any, istop any, escbis any, hasEe any) any {
	if (escbis == nil) {
		return hasEe
	} else if ((istop == nil) && (hasdyn == nil)) {
		panic(alCat("Capability error in ", alCat(fn, alCat(": ", alCat(xaFncapEscWhat(alHead(escbis)), " cannot escape as first-class value without !dyn")))))
	} else {
		return true
	}
}

// Enforces that effectful user functions cannot escape as first-class values from non-`!dyn` functions and
// updates `has-ee`.
func xaFncapCheckEscfns(fn any, hasdyn any, istop any, escfns any, funs any, info any, globs any, hasEe any) any {
	if (escfns == nil) {
		return hasEe
	} else {
		efn := alHead(escfns)
		if ((!(alEqual(xaFncapFnMask(efn, info, globs), 0))) ||
			alTruthy(xaFncapUnknownExtP(efn, funs, info, globs))) {
			if ((istop == nil) && (hasdyn == nil)) {
				panic(alCat("Capability error in ", alCat(fn, alCat(": effectful function ", alCat(efn, " cannot escape as first-class value without !dyn")))))
			} else {
				return xaFncapCheckEscfns(fn, hasdyn, istop, alTail(escfns), funs, info, globs, true)
			}
		} else {
			return xaFncapCheckEscfns(fn, hasdyn, istop, alTail(escfns), funs, info, globs, hasEe)
		}
	}
}

// Enforces that effectful closures cannot escape as first-class values from non-`!dyn` functions and updates `has-ee`.
func xaFncapCheckElams(fn any, hasdyn any, istop any, elams any, funs any, info any, globs any, fncaps any, stypes any, hasEe any) any {
	if (elams == nil) {
		return hasEe
	} else if alTruthy(xaFncapLamEffP(alHead(elams), funs, info, globs, fncaps, stypes)) {
		if ((istop == nil) && (hasdyn == nil)) {
			panic(alCat("Capability error in ", alCat(fn, ": effectful closure cannot escape as first-class value without !dyn")))
		} else {
			return xaFncapCheckElams(fn, hasdyn, istop, alTail(elams), funs, info, globs, fncaps, stypes, true)
		}
	} else {
		return xaFncapCheckElams(fn, hasdyn, istop, alTail(elams), funs, info, globs, fncaps, stypes, hasEe)
	}
}

// Checks whether any external `.xao2` dependency carries `!dyn` (bit 256), propagating `has-ee` across
// compilation units.
func xaFncapDepsExtDyneffP(deps any, info any, globs any) any {
	if (deps == nil) {
		return nil
	} else {
		d := alHead(deps)
		if (xaSbHasP(d, info) == nil) {
			xhit := xaFncapExtLookup(d, globs)
			if ((!(xhit == nil)) && numberp(alTail(xhit)) && (!(alEqual((alTail(xhit) & 256), 0)))) {
				return true
			} else {
				return xaFncapDepsExtDyneffP(alTail(deps), info, globs)
			}
		} else {
			return xaFncapDepsExtDyneffP(alTail(deps), info, globs)
		}
	}
}

// Pass 1 of capability enforcement: checks declared caps, typed-effect call-site bounds, parallel-worker purity,
// effectful escapes, and records ` ?xf <fn>` masks.
func xaFncapPass1Loop(names any, fncaps any, funs any, info any, globs any, stypes any, checkModP any, allowedMod any, hasModcaps any, hasEe any) any {
	if (names == nil) {
		return alCons(hasEe, globs)
	} else {
		fn := alHead(names)
		rec := xaSbGetVal(fn, info)
		if (rec == nil) {
			return xaFncapPass1Loop(
				alTail(names),
				fncaps,
				funs,
				info,
				globs,
				stypes,
				checkModP,
				allowedMod,
				hasModcaps,
				hasEe,
			)
		} else {
			chit := xaSbGet(fn, fncaps)
			cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
			hasdecl := (!(cspec == nil))
			dcaps := func() any { if alTruthy(hasdecl) { return alHead(cspec) }; return nil }()
			rawstr := func() any { if alTruthy(hasdecl) { return alTail(cspec) }; return "" }()
			hasdyn := xaStrInListP("dyn", dcaps)
			efdecl := func() any { if ((stypes == nil) || (xaSbHasP(" ?has_fneffdecl", stypes) == nil)) { return nil }; return xaSbGetVal(alCat(" ?fneffdecl:", fn), stypes) }()
			efset := func() any { if (efdecl == nil) { return nil }; return xaStrListToAvl(efdecl, nil) }()
			_mck := func() any { if (alTruthy(checkModP) && alTruthy(hasModcaps)) { return xaFncapChkDeclAllowed(fn, dcaps, allowedMod) }; return true }()
			_tck := xaFncapCheckTargsLoop(fn, efset, nth(10, rec), funs, fncaps, info, globs, stypes)
			_pfk := xaFncapCheckPmapfns(fn, nth(6, rec), funs, info, globs)
			_plk := xaFncapCheckPelams(fn, nth(7, rec), funs, info, globs, fncaps, stypes)
			ee1 := xaFncapCheckEscbis(fn, hasdyn, nil, nth(8, rec), hasEe)
			ee2 := xaFncapCheckEscfns(fn, hasdyn, nil, nth(4, rec), funs, info, globs, ee1)
			ee3 := xaFncapCheckElams(fn, hasdyn, nil, nth(5, rec), funs, info, globs, fncaps, stypes, ee2)
			imask := nth(0, rec)
			_cck := func() any { if alEqual(imask, 0) { return true }; return xaFncapChkInfCaps(fn, xaMaskToCaps(imask), dcaps, hasdecl, rawstr) }()
			ee4 := alOr(
				ee3,
				func() any {
					return alOr(
						xaFncapTargsDynEeP(nth(10, rec), funs, fncaps, info, globs, stypes),
						func() any {
							return xaFncapDepsExtDyneffP(nth(2, rec), info, globs)
						},
					)
				},
			)
			dmask := xaCapsToMask(dcaps)
			globs1 := xaSbPut(
				alCat(" ?xd ", stringDowncase(fn)),
				dmask,
				xaSbPut(alCat(" ?xf ", stringDowncase(fn)), imask, globs),
			)
			return xaFncapPass1Loop(
				alTail(names),
				fncaps,
				funs,
				info,
				globs1,
				stypes,
				checkModP,
				allowedMod,
				hasModcaps,
				ee4,
			)
		}
	}
}

// Checks whether any parallel-worker lambda performs an indirect/dynamic closure call, directly or through a callee
// it calls (`xa-fncap-deps-poly-or-ind-p`).
func xaFncapPelamsIndP(pelams any, info any, stypes any) any {
	if (pelams == nil) {
		return nil
	} else if alTruthy(nth(1, alHead(pelams))) {
		return true
	} else if alTruthy(xaFncapDepsPolyOrIndP(nth(3, alHead(pelams)), info, stypes)) {
		return true
	} else {
		return xaFncapPelamsIndP(alTail(pelams), info, stypes)
	}
}

// True when one of the direct callees `deps` of a parallel worker is effect-polymorphic (` ?fneffdecl:`), so its
// effect at the call depends on arguments this pass cannot see (`(dispatch r x)` on an `(Router !io)`), or makes an
// effect-tracked dynamic call of its own (`ind` = `'tracked`), whose callback the type checker charges only to that
// callee's caller. Once effectful closures escape, either can run one inside the worker, which must stay pure. A
// callee with an untracked dynamic call is left to pass 2, which requires `!dyn` of it (and so purity checks reject it).
func xaFncapDepsPolyOrIndP(deps any, info any, stypes any) any {
	if (deps == nil) {
		return nil
	} else if alTruthy(xaFncapDepPolyOrIndP(alHead(deps), info, stypes)) {
		return true
	} else {
		return xaFncapDepsPolyOrIndP(alTail(deps), info, stypes)
	}
}

// One callee of `xa-fncap-deps-poly-or-ind-p`.
func xaFncapDepPolyOrIndP(d any, info any, stypes any) any {
	irec := xaSbGetVal(d, info)
	return (((!(irec == nil)) && alEq(nth(1, irec), alSym("tracked"))) ||
		((!(stypes == nil)) && (!(xaSbGetVal(alCat(" ?fneffdecl:", d), stypes) == nil))))
}

// Checks whether any parallel-worker target function performs an indirect/dynamic or effect-polymorphic call, itself
// or through a direct callee (`xa-fncap-deps-poly-or-ind-p`); a worker with effect-typed callback parameters counts
// too, since its arguments (list elements, fold accumulators) are unchecked.
func xaFncapPmapfnsIndP(pmapfns any, info any, stypes any) any {
	if (pmapfns == nil) {
		return nil
	} else {
		pfn := alHead(pmapfns)
		irec := xaSbGetVal(pfn, info)
		if (((!(irec == nil)) && alTruthy(nth(1, irec))) ||
			((!(irec == nil)) && alTruthy(xaFncapDepsPolyOrIndP(nth(2, irec), info, stypes))) ||
			((!(stypes == nil)) && (!(xaSbGetVal(alCat(" ?fneffdecl:", pfn), stypes) == nil))) ||
			(!(xaFncapCalleeEffParams(pfn, stypes) == nil))) {
			return true
		} else {
			return xaFncapPmapfnsIndP(alTail(pmapfns), info, stypes)
		}
	}
}

// Rejects dynamic closure calls inside parallel workers whenever the module has escaping effectful closures (`has-ee`).
func xaFncapCheckPmapInd(fn any, pmapfns any, pelams any, info any, stypes any, hasEe any, hasPi any) any {
	if ((pmapfns == nil) && (pelams == nil)) {
		return hasPi
	} else {
		lInd := xaFncapPelamsIndP(pelams, info, stypes)
		fInd := xaFncapPmapfnsIndP(pmapfns, info, stypes)
		if (alTruthy(lInd) && alTruthy(hasEe)) {
			panic("Capability error: pmap worker lambda cannot perform dynamic closure call when module has escaping effectful closures")
		} else if (alTruthy(fInd) && alTruthy(hasEe)) {
			panic(alCat("Capability error in ", alCat(fn, ": pmap target cannot perform dynamic closure call when module has escaping effectful closures")))
		} else {
			return alOr(hasPi, func() any { return alOr(lInd, func() any { return fInd }) })
		}
	}
}

// Maps each parameter symbol of a function to its 0-based positional index (keyed by name string) in an AVL table.
func xaFncapParamIdxMap(pnames any, idx any, acc any) any {
	if (pnames == nil) {
		return acc
	} else {
		return xaFncapParamIdxMap(alTail(pnames), (idx + 1), xaAvlPut(alStr(alHead(pnames)), idx, acc))
	}
}

// Checks whether an integer parameter index is already recorded in `xs`.
func xaFncapIntInListP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaFncapIntInListP(x, alTail(xs))
	}
}

// Walks a function body to verify all dynamic calls target unshadowed parameters of the function directly,
// returning the list of invoked parameter indices or `'bad` if any other indirect call occurs.
func xaFncapParamIndLoop(stk any, pmap any, pset any, funs any, info any, globs any, stypes any, pidxs any) any {
	if (stk == nil) {
		return pidxs
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := alHead(it)
		sh := alTail(it)
		if (pairp(expr) == nil) {
			return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return alSym("bad")
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
				case alSym("let"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else {
						bnds := alHead(args)
						s1 := xaFncapPushLetRhss(bnds, sh, rem)
						nsh := xaSymSetAddList(xaO2LetBndNames(bnds, nil), sh)
						return xaFncapParamIndLoop(
							xaPushExprsWith(nsh, s1, alTail(args)),
							pmap,
							pset,
							funs,
							info,
							globs,
							stypes,
							pidxs,
						)
					}
				case alSym("let*"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else {
						lr := xaFncapPushLetstar(alHead(args), sh, rem)
						return xaFncapParamIndLoop(
							xaPushExprsWith(alHead(lr), alTail(lr), alTail(args)),
							pmap,
							pset,
							funs,
							info,
							globs,
							stypes,
							pidxs,
						)
					}
				case alSym("mv-let"), alSym("bind"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else {
						nsh := xaSymSetAddList(xaPureParamNames(alHead(args), nil), sh)
						s1 := alCons(alCons(nth(1, args), sh), xaPushExprsWith(nsh, rem, alTail(alTail(args))))
						return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
					}
				case alSym("lambda"):
					if (pairp(args) == nil) {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else {
						lh := xaParseLambdaHdr(args)
						allb := xaSymSetAddList(nth(1, lh), xaSymSetAddList(pset, sh))
						lr := xaFncapAnalyzeLamWork(
							[]any{[]any{allb, nth(4, lh)}},
							funs,
							0,
							nil,
							nil,
							nil,
							nil,
							nil,
							nil,
							nil,
							0,
							nil,
							nil,
							nil,
							[]any{stypes, "", nil},
						)
						if (alTruthy(nth(1, lr)) || alTruthy(xaFncapHasUnknownExtP(nth(3, lr), funs, globs))) {
							return alSym("bad")
						} else {
							return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
						}
					}
				case alSym("cond"):
					return xaFncapParamIndLoop(
						xaFncapPushCond(args, sh, rem),
						pmap,
						pset,
						funs,
						info,
						globs,
						stypes,
						pidxs,
					)
				case alSym("case"):
					if (pairp(args) == nil) {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else {
						return xaFncapParamIndLoop(
							alCons(alCons(alHead(args), sh), xaFncapPushCase(alTail(args), sh, rem)),
							pmap,
							pset,
							funs,
							info,
							globs,
							stypes,
							pidxs,
						)
					}
				case alSym("if"), alSym("and"), alSym("or"), alSym("progn"), alSym("catch-return"), alSym("return-val"), alSym("values"), alSym("with-arena"):
					return xaFncapParamIndLoop(
						xaPushExprsWith(sh, rem, args),
						pmap,
						pset,
						funs,
						info,
						globs,
						stypes,
						pidxs,
					)
				default:
					hn := alStr(hd)
					if alEqual(hn, "__xa_vec_lit") {
						return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
					} else if (alEqual(hn, "__xa_setq") || alEqual(hn, "__xa_uniq")) {
						s1 := func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), sh), rem) }; return rem }()
						return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
					} else if alEqual(hn, "__xa_while") {
						return xaFncapParamIndLoop(
							xaPushExprsWith(sh, rem, args),
							pmap,
							pset,
							funs,
							info,
							globs,
							stypes,
							pidxs,
						)
					} else if alTruthy(xaSbHasP(hn, sh)) {
						return alSym("bad")
					} else if (!(xaAvlGet(hn, pmap) == nil)) {
						pidx := alTail(xaAvlGet(hn, pmap))
						np := func() any { if alTruthy(xaFncapIntInListP(pidx, pidxs)) { return pidxs }; return alCons(pidx, pidxs) }()
						return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, np)
					} else if (!(xaSbGetVal(hn, funs) == nil)) {
						frec := xaSbGetVal(hn, funs)
						if ((xaListLen(args) == nth(1, frec)) &&
							(xaFncapUnknownExtP(hn, funs, info, globs) == nil) &&
							(xaFncapCalleeEffParams(hn, stypes) == nil) &&
							((stypes == nil) || (xaSbGetVal(alCat(" ?fneffdecl:", hn), stypes) == nil))) {
							return xaFncapParamIndLoop(
								xaPushExprsWith(sh, rem, args),
								pmap,
								pset,
								funs,
								info,
								globs,
								stypes,
								pidxs,
							)
						} else {
							return alSym("bad")
						}
					} else {
						hk := xaFncapHoKind(hn)
						if (hk == nil) {
							return xaFncapParamIndLoop(
								xaPushExprsWith(sh, rem, args),
								pmap,
								pset,
								funs,
								info,
								globs,
								stypes,
								pidxs,
							)
						} else if alEqual(hk, 3) {
							if (pairp(args) == nil) {
								return alSym("bad")
							} else {
								t0 := alHead(args)
								s1 := xaPushExprsWith(sh, rem, alTail(args))
								if (symbolp(t0) && (xaSbHasP(alStr(t0), sh) == nil)) {
									tn := alStr(t0)
									ph := xaAvlGet(tn, pmap)
									if (!(ph == nil)) {
										pidx := alTail(ph)
										np := func() any { if alTruthy(xaFncapIntInListP(pidx, pidxs)) { return pidxs }; return alCons(pidx, pidxs) }()
										return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, np)
									} else if (alTruthy(xaSbHasP(tn, funs)) &&
										(xaFncapUnknownExtP(tn, funs, info, globs) == nil) &&
										((stypes == nil) || (xaSbGetVal(alCat(" ?fneffdecl:", tn), stypes) == nil))) {
										return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
									} else if ((!(xaBuiltinInfo(xaBiName(tn)) == nil)) &&
										(xaFncapHoKind(tn) == nil) &&
										(xaExternCP(tn, stypes) == nil)) {
										return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
									} else {
										return alSym("bad")
									}
								} else if alTruthy(xaFncapIsInlineLamP(t0)) {
									lh := xaParseLambdaHdr(alTail(t0))
									nsh := xaSymSetAddList(nth(1, lh), sh)
									return xaFncapParamIndLoop(
										xaPushExprsWith(nsh, s1, nth(4, lh)),
										pmap,
										pset,
										funs,
										info,
										globs,
										stypes,
										pidxs,
									)
								} else {
									return alSym("bad")
								}
							}
						} else if (alEqual(hk, 0) || alEqual(hk, 1)) {
							if (pairp(args) == nil) {
								return alSym("bad")
							} else {
								t0 := alHead(args)
								s1 := xaPushExprsWith(sh, rem, alTail(args))
								if alTruthy(xaFncapIsInlineLamP(t0)) {
									lh := xaParseLambdaHdr(alTail(t0))
									nsh := xaSymSetAddList(nth(1, lh), sh)
									return xaFncapParamIndLoop(
										xaPushExprsWith(nsh, s1, nth(4, lh)),
										pmap,
										pset,
										funs,
										info,
										globs,
										stypes,
										pidxs,
									)
								} else if (symbolp(t0) &&
									(xaSbHasP(alStr(t0), sh) == nil) &&
									alTruthy(xaSbHasP(alStr(t0), funs)) &&
									(xaFncapUnknownExtP(alStr(t0), funs, info, globs) == nil) &&
									((stypes == nil) || (xaSbGetVal(alCat(" ?fneffdecl:", alStr(t0)), stypes) == nil))) {
									return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
								} else {
									return alSym("bad")
								}
							}
						} else {
							return xaFncapParamIndLoop(
								xaPushExprsWith(sh, rem, args),
								pmap,
								pset,
								funs,
								info,
								globs,
								stypes,
								pidxs,
							)
						}
					}
				}
			}
		}
	}
}

// Seeds candidate non-`!dyn` indirect-calling functions whose only dynamic calls target unshadowed parameters
// (a function passing an unchecked `'dyn` value to an effect-typed callback parameter never qualifies).
func xaFncapInitCands(names any, fncaps any, funs any, info any, globs any, stypes any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		rec := xaSbGetVal(fn, info)
		if ((rec == nil) || (nth(1, rec) == nil) || alTruthy(xaFncapTargsHasDynP(nth(10, rec)))) {
			return xaFncapInitCands(alTail(names), fncaps, funs, info, globs, stypes, acc)
		} else {
			chit := xaSbGet(fn, fncaps)
			cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
			dcaps := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
			hasdyn := xaStrInListP("dyn", dcaps)
			if alTruthy(hasdyn) {
				return xaFncapInitCands(alTail(names), fncaps, funs, info, globs, stypes, acc)
			} else {
				frec := xaSbGetVal(fn, funs)
				if ((frec == nil) || (nth(3, frec) == nil)) {
					return xaFncapInitCands(alTail(names), fncaps, funs, info, globs, stypes, acc)
				} else {
					pnames := xaPureParamNames(nth(2, frec), nil)
					pmap := xaFncapParamIdxMap(pnames, 0, nil)
					pidxs := xaFncapParamIndLoop(
						xaPushExprsWith(nil, nil, nth(3, frec)),
						pmap,
						pnames,
						funs,
						info,
						globs,
						stypes,
						nil,
					)
					if (alEq(pidxs, alSym("bad")) || (pidxs == nil)) {
						return xaFncapInitCands(alTail(names), fncaps, funs, info, globs, stypes, acc)
					} else {
						return xaFncapInitCands(
							alTail(names),
							fncaps,
							funs,
							info,
							globs,
							stypes,
							xaSbPut(fn, alCons(true, pidxs), acc),
						)
					}
				}
			}
		}
	}
}

// Pushes a list of expressions tagged with `(sh . all-lex)` onto the call-site verification stack.
func xaFncapSPush(exprs any, sh any, allLex any, stk any) any {
	if (exprs == nil) {
		return stk
	} else {
		return xaFncapSPush(alTail(exprs), sh, allLex, alCons([]any{alHead(exprs), sh, allLex}, stk))
	}
}

// Pushes `let` RHS expressions onto the call-site verification stack.
func xaFncapSPushLetRhss(bnds any, sh any, allLex any, stk any) any {
	if (bnds == nil) {
		return stk
	} else {
		b := alHead(bnds)
		s1 := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons([]any{nth(1, b), sh, allLex}, stk) }; return stk }()
		return xaFncapSPushLetRhss(alTail(bnds), sh, allLex, s1)
	}
}

// Pushes sequential `let*` RHS expressions onto the call-site verification stack, returning `(final-sh final-lex . stk)`.
func xaFncapSPushLetstar(bnds any, sh any, allLex any, stk any) any {
	if (bnds == nil) {
		return alCons(alCons(sh, allLex), stk)
	} else {
		b := alHead(bnds)
		s1 := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons([]any{nth(1, b), sh, allLex}, stk) }; return stk }()
		bns := xaO2LetBndNames([]any{b}, nil)
		nsh := xaSymSetAddList(bns, sh)
		nlex := xaSymSetAddList(bns, allLex)
		return xaFncapSPushLetstar(alTail(bnds), nsh, nlex, s1)
	}
}

// Pushes `cond` clause expressions onto the call-site verification stack.
func xaFncapSPushCond(cls any, sh any, allLex any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		s1 := func() any { if pairp(cl) { return xaFncapSPush(cl, sh, allLex, stk) }; return stk }()
		return xaFncapSPushCond(alTail(cls), sh, allLex, s1)
	}
}

// Pushes `case` arm bodies onto the call-site verification stack.
func xaFncapSPushCase(cls any, sh any, allLex any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		s1 := func() any { if pairp(cl) { return xaFncapSPush(alTail(cl), sh, allLex, stk) }; return stk }()
		return xaFncapSPushCase(alTail(cls), sh, allLex, s1)
	}
}

// Tests whether one argument passed to a candidate pure HO function is statically pure and indirection-free (a function
// with effect-typed callback parameters never is: the candidate calls it with unchecked arguments).
func xaFncapPureHoArgP(arg any, sh any, allLex any, curFn any, curPmap any, targetFn any, targetIdx any, funs any, info any, globs any, fncaps any, stypes any) any {
	if ((!(curFn == nil)) &&
		alEqual(curFn, targetFn) &&
		symbolp(arg) &&
		(xaSbHasP(alStr(arg), sh) == nil)) {
		ph := xaAvlGet(alStr(arg), curPmap)
		return ((!(ph == nil)) && alEqual(alTail(ph), targetIdx))
	} else if alTruthy(xaFncapIsInlineLamP(arg)) {
		lh := xaParseLambdaHdr(alTail(arg))
		nbnd := xaSymSetAddList(nth(1, lh), allLex)
		lr := xaFncapAnalyzeLamWork(
			[]any{[]any{nbnd, nth(4, lh)}},
			funs,
			0,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			0,
			nil,
			nil,
			nil,
			[]any{stypes, func() any { if (curFn == nil) { return "<top-level>" }; return curFn }(), nil},
		)
		return ((nth(1, lr) == nil) &&
			(xaFncapLamEffP(lr, funs, info, globs, fncaps, stypes) == nil) &&
			(xaFncapHasUnknownExtP(nth(3, lr), funs, globs) == nil))
	} else if (symbolp(arg) && (xaSbHasP(alStr(arg), allLex) == nil)) {
		anm := alStr(arg)
		if alTruthy(xaSbHasP(anm, funs)) {
			arec := xaSbGetVal(anm, info)
			return (alEqual(xaFncapFnMask(anm, info, globs), 0) &&
				(xaFncapUnknownExtP(anm, funs, info, globs) == nil) &&
				(xaFncapFnHasdynP(anm, fncaps, info, globs) == nil) &&
				((stypes == nil) || (xaSbGetVal(alCat(" ?fneffdecl:", anm), stypes) == nil)) &&
				(!(arec == nil)) &&
				(nth(1, arec) == nil) &&
				(xaFncapCalleeEffParams(anm, stypes) == nil))
		} else {
			return ((!(xaBuiltinInfo(xaBiName(anm)) == nil)) &&
				(xaExternCP(anm, stypes) == nil) &&
				(xaOpRequiredCap(anm) == nil) &&
				(xaFncapHoKind(anm) == nil))
		}
	} else {
		return nil
	}
}

// Verifies every dynamically-called parameter index of `target-fn` receives a statically pure argument at one call site.
func xaFncapCandArgsOkP(pidxs any, args any, sh any, allLex any, curFn any, curPmap any, targetFn any, funs any, info any, globs any, fncaps any, stypes any) any {
	if (pidxs == nil) {
		return true
	} else if alTruthy(xaFncapPureHoArgP(
		nth(alHead(pidxs), args),
		sh,
		allLex,
		curFn,
		curPmap,
		targetFn,
		alHead(pidxs),
		funs,
		info,
		globs,
		fncaps,
		stypes,
	)) {
		return xaFncapCandArgsOkP(
			alTail(pidxs),
			args,
			sh,
			allLex,
			curFn,
			curPmap,
			targetFn,
			funs,
			info,
			globs,
			fncaps,
			stypes,
		)
	} else {
		return nil
	}
}

// Walks expressions to disqualify any candidate HO function that escapes as a value or receives a non-pure arg.
func xaFncapVerifySitesLoop(stk any, curFn any, curPmap any, funs any, info any, globs any, fncaps any, stypes any, cands any) any {
	if ((stk == nil) || (cands == nil)) {
		return cands
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		sh := nth(1, it)
		allLex := nth(2, it)
		if symbolp(expr) {
			nm := alStr(expr)
			if ((xaSbHasP(nm, allLex) == nil) && (!(xaSbGetVal(nm, cands) == nil))) {
				return xaFncapVerifySitesLoop(
					rem,
					curFn,
					curPmap,
					funs,
					info,
					globs,
					fncaps,
					stypes,
					xaSbPut(nm, nil, cands),
				)
			} else {
				return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
			}
		} else if (pairp(expr) == nil) {
			return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaFncapVerifySitesLoop(
					xaFncapSPush(expr, sh, allLex, rem),
					curFn,
					curPmap,
					funs,
					info,
					globs,
					fncaps,
					stypes,
					cands,
				)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
				case alSym("let"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else {
						bnds := alHead(args)
						s1 := xaFncapSPushLetRhss(bnds, sh, allLex, rem)
						bns := xaO2LetBndNames(bnds, nil)
						nsh := xaSymSetAddList(bns, sh)
						nlex := xaSymSetAddList(bns, allLex)
						return xaFncapVerifySitesLoop(
							xaFncapSPush(alTail(args), nsh, nlex, s1),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					}
				case alSym("let*"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else {
						lr := xaFncapSPushLetstar(alHead(args), sh, allLex, rem)
						nsh := alHead(alHead(lr))
						nlex := alTail(alHead(lr))
						return xaFncapVerifySitesLoop(
							xaFncapSPush(alTail(args), nsh, nlex, alTail(lr)),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					}
				case alSym("mv-let"), alSym("bind"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else {
						pns := xaPureParamNames(alHead(args), nil)
						nsh := xaSymSetAddList(pns, sh)
						nlex := xaSymSetAddList(pns, allLex)
						s1 := alCons([]any{nth(1, args), sh, allLex}, xaFncapSPush(alTail(alTail(args)), nsh, nlex, rem))
						return xaFncapVerifySitesLoop(s1, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					}
				case alSym("lambda"):
					if (pairp(args) == nil) {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else {
						lh := xaParseLambdaHdr(args)
						pns := nth(1, lh)
						nsh := xaSymSetAddList(pns, sh)
						nlex := xaSymSetAddList(pns, allLex)
						return xaFncapVerifySitesLoop(
							xaFncapSPush(nth(4, lh), nsh, nlex, rem),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					}
				case alSym("cond"):
					return xaFncapVerifySitesLoop(
						xaFncapSPushCond(args, sh, allLex, rem),
						curFn,
						curPmap,
						funs,
						info,
						globs,
						fncaps,
						stypes,
						cands,
					)
				case alSym("case"):
					if (pairp(args) == nil) {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else {
						return xaFncapVerifySitesLoop(
							alCons([]any{alHead(args), sh, allLex}, xaFncapSPushCase(alTail(args), sh, allLex, rem)),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					}
				case alSym("if"), alSym("and"), alSym("or"), alSym("progn"), alSym("catch-return"), alSym("return-val"), alSym("values"), alSym("with-arena"):
					return xaFncapVerifySitesLoop(
						xaFncapSPush(args, sh, allLex, rem),
						curFn,
						curPmap,
						funs,
						info,
						globs,
						fncaps,
						stypes,
						cands,
					)
				default:
					hn := alStr(hd)
					if alEqual(hn, "__xa_vec_lit") {
						return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else if (alEqual(hn, "__xa_setq") || alEqual(hn, "__xa_uniq")) {
						s1 := func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), sh, allLex}, rem) }; return rem }()
						return xaFncapVerifySitesLoop(s1, curFn, curPmap, funs, info, globs, fncaps, stypes, cands)
					} else if alEqual(hn, "__xa_while") {
						return xaFncapVerifySitesLoop(
							xaFncapSPush(args, sh, allLex, rem),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					} else if ((xaSbHasP(hn, allLex) == nil) && (!(xaSbGetVal(hn, cands) == nil))) {
						ce := xaSbGetVal(hn, cands)
						frec := xaSbGetVal(hn, funs)
						ok := alAnd(
							(!(frec == nil)),
							func() any {
								return alAnd(
									(xaListLen(args) == nth(1, frec)),
									func() any {
										return xaFncapCandArgsOkP(
											alTail(ce),
											args,
											sh,
											allLex,
											curFn,
											curPmap,
											hn,
											funs,
											info,
											globs,
											fncaps,
											stypes,
										)
									},
								)
							},
						)
						cands1 := func() any { if alTruthy(ok) { return cands }; return xaSbPut(hn, nil, cands) }()
						return xaFncapVerifySitesLoop(
							xaFncapSPush(args, sh, allLex, rem),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands1,
						)
					} else {
						return xaFncapVerifySitesLoop(
							xaFncapSPush(args, sh, allLex, rem),
							curFn,
							curPmap,
							funs,
							info,
							globs,
							fncaps,
							stypes,
							cands,
						)
					}
				}
			}
		}
	}
}

// Runs call-site and escape verification for candidate pure HO functions across all module function bodies.
func xaFncapVerifyAllFns(names any, funs any, info any, globs any, fncaps any, stypes any, cands any) any {
	if ((names == nil) || (cands == nil)) {
		return cands
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if ((frec == nil) || (nth(3, frec) == nil)) {
			return xaFncapVerifyAllFns(alTail(names), funs, info, globs, fncaps, stypes, cands)
		} else {
			pnames := xaPureParamNames(nth(2, frec), nil)
			pmap := xaFncapParamIdxMap(pnames, 0, nil)
			plex := xaSymSetAddList(pnames, nil)
			cands1 := xaFncapVerifySitesLoop(
				xaFncapSPush(nth(3, frec), nil, plex, nil),
				fn,
				pmap,
				funs,
				info,
				globs,
				fncaps,
				stypes,
				cands,
			)
			return xaFncapVerifyAllFns(alTail(names), funs, info, globs, fncaps, stypes, cands1)
		}
	}
}

// Computes verified pure-HO candidates for whole-program `has-ee` builds (functions whose only dynamic calls
// target unshadowed parameters, never escape as values, and receive only statically pure indirection-free args).
func xaFncapSafeIndInfo(names any, funs any, info any, globs any, fncaps any, stypes any, xcmtops any) any {
	__th_1 := nil
	__th_2 := xaFncapInitCands(names, fncaps, funs, info, globs, stypes, __th_1)
	__th_3 := xaFncapVerifyAllFns(names, funs, info, globs, fncaps, stypes, __th_2)
	return xaFncapVerifySitesLoop(
		xaFncapSPush(xcmtops, nil, nil, nil),
		nil,
		nil,
		funs,
		info,
		globs,
		fncaps,
		stypes,
		__th_3,
	)
}

// Pass 2 of capability enforcement: requires `!dyn` on any function making an UNACCOUNTED dynamic closure
// call when `has-ee` is set. A call whose target the effect checker already charges (`'tracked`, a callback
// read out of an effect-parameterized container or struct field) is exempt, and never counts as the
// `PURE_IND_CALL` an escaping effectful closure may not be linked against.
func xaFncapPass2Loop(names any, fncaps any, info any, stypes any, hasEe any, hasPi any, safeInfo any) any {
	if (names == nil) {
		return hasPi
	} else {
		fn := alHead(names)
		rec := xaSbGetVal(fn, info)
		if (rec == nil) {
			return xaFncapPass2Loop(alTail(names), fncaps, info, stypes, hasEe, hasPi, safeInfo)
		} else {
			pi0 := xaFncapCheckPmapInd(fn, nth(6, rec), nth(7, rec), info, stypes, hasEe, hasPi)
			if (nth(1, rec) == nil) {
				return xaFncapPass2Loop(alTail(names), fncaps, info, stypes, hasEe, pi0, safeInfo)
			} else {
				chit := xaSbGet(fn, fncaps)
				cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
				dcaps := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
				trkd := alEq(nth(1, rec), alSym("tracked"))
				hasdyn := xaStrInListP("dyn", dcaps)
				if alTruthy(hasEe) {
					if (alTruthy(hasdyn) ||
						alTruthy(trkd) ||
						((!(safeInfo == nil)) && (!(xaSbGetVal(fn, safeInfo) == nil)))) {
						return xaFncapPass2Loop(alTail(names), fncaps, info, stypes, hasEe, pi0, safeInfo)
					} else {
						panic(alCat("Capability error in ", alCat(fn, ": dynamic closure call requires !dyn when module has escaping effectful closures")))
					}
				} else {
					return xaFncapPass2Loop(
						alTail(names),
						fncaps,
						info,
						stypes,
						hasEe,
						alOr(pi0, func() any { return ((hasdyn == nil) && (trkd == nil)) }),
						safeInfo,
					)
				}
			}
		}
	}
}

// Collects verified non-escaping `'fn` target names from `targs` (recursing into `'lamrec`) into `globs` as `" ?xcok <name>" -> mask`.
func xaFncapMarkTargsCloOk(stk any, info any, globs any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		ta := alHead(stk)
		rem := alTail(stk)
		kind := nth(3, ta)
		aval := nth(4, ta)
		if alEq(kind, alSym("fn")) {
			m := xaFncapFnMask(aval, info, globs)
			return xaFncapMarkTargsCloOk(
				rem,
				info,
				globs,
				func() any { if (!(alEqual(m, 0))) { return xaSbPut(alCat(" ?xcok ", stringDowncase(aval)), m, acc) }; return acc }(),
			)
		} else if alEq(kind, alSym("lamrec")) {
			return xaFncapMarkTargsCloOk(xaAppendFast(nth(9, aval), rem), info, globs, acc)
		} else {
			return xaFncapMarkTargsCloOk(rem, info, globs, acc)
		}
	}
}

// Records `" ?xcok <name>"` for every verified effect-typed/effect-poly `'fn` argument across all functions in `info`.
func xaFncapMarkAllCloOk(names any, info any, globs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		rec := xaSbGetVal(alHead(names), info)
		return xaFncapMarkAllCloOk(
			alTail(names),
			info,
			globs,
			func() any { if ((rec == nil) || (nth(10, rec) == nil)) { return acc }; return xaFncapMarkTargsCloOk(nth(10, rec), info, globs, acc) }(),
		)
	}
}

// Records `" ?xsafe <fn>" -> pidxs` in `globs` for every verified pure higher-order candidate in `safe-info` (its
// dynamically called parameter indices), so `xa-gtyp-chk-pure-ho-args` checks each argument passed there against the
// types the checker inferred, including the parameters of an unannotated lambda, which this pass cannot see.
func xaFncapMarkSafe(names any, safeInfo any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		ce := xaSbGetVal(alHead(names), safeInfo)
		return xaFncapMarkSafe(
			alTail(names),
			safeInfo,
			func() any { if (pairp(ce) && pairp(alTail(ce))) { return xaSbPut(alCat(" ?xsafe ", stringDowncase(alHead(names))), alTail(ce), acc) }; return acc }(),
		)
	}
}

// Top-level per-function capability verifier enforcing pure-by-default, effect-annotated/polymorphic function
// bounds, `!dyn` isolation, worker purity, and `.xao2` ` ?xf`/` ?xe`/` ?xi` metadata.
func xaCheckFnCapsMod(mod any, checkModP any) any {
	_ = "Enforce pure-by-default functions, effect-checked closures, !dyn, and cross-XAO2 caps across module."
	_cbv := xaFfiCheckCallbacksEarly(mod)
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	globs0 := xaCmodXcmglobs(mod)
	fncaps := xaCmodFncaps(mod)
	tt0 := xaCmodTyptbl(mod)
	stypes := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	modcaps := xaCmodCaps(mod)
	hasmc := (!(modcaps == nil))
	allowed := func() any { if alTruthy(hasmc) { return alTail(modcaps) }; return nil }()
	notc := (!(xaNthSafe(6, xaCmodCflags(mod)) == nil))
	utPre := xaUqBuildTbl(funs, xaCmodUtbl(mod), globs0)
	upstr := xaFncapBuildUpstr(utPre)
	fidx := xaFncapBuildIdx(stypes, upstr)
	ir := xaFncapInitInfoPar(names, fncaps, funs, globs0, stypes, notc, fidx, xaCmodSandboxP(mod))
	info0 := nth(0, ir)
	depnames := nth(1, ir)
	hasu0 := nth(2, ir)
	uqfns := nth(3, ir)
	lafns := nth(4, ir)
	sqfns := nth(5, ir)
	info1 := xaFncapFpLoop(depnames, fncaps, info0, globs0, stypes)
	trec := xaFncapScanExprs(
		xaCmodXcmtops(mod),
		nil,
		funs,
		globs0,
		[]any{stypes, "<top-level>", nil, notc, nil, nil, fidx},
	)
	hasu := (hasu0 | nth(9, trec))
	p1 := xaFncapPass1Loop(names, fncaps, funs, info1, globs0, stypes, checkModP, allowed, hasmc, nil)
	ee1 := alHead(p1)
	globs1 := alTail(p1)
	_ttg := xaFncapCheckTargsLoop("<top-level>", nil, nth(10, trec), funs, fncaps, info1, globs0, stypes)
	_tpf := xaFncapCheckPmapfns("<top-level>", nth(6, trec), funs, info1, globs0)
	_tpl := xaFncapCheckPelams("<top-level>", nth(7, trec), funs, info1, globs0, fncaps, stypes)
	ee2 := xaFncapCheckEscbis("<top-level>", nil, true, nth(8, trec), ee1)
	ee3 := xaFncapCheckEscfns("<top-level>", nil, true, nth(4, trec), funs, info1, globs0, ee2)
	ee4 := xaFncapCheckElams(
		"<top-level>",
		nil,
		true,
		nth(5, trec),
		funs,
		info1,
		globs0,
		fncaps,
		stypes,
		ee3,
	)
	hasEe := alOr(
		ee4,
		func() any {
			return alOr(
				xaFncapTargsDynEeP(nth(10, trec), funs, fncaps, info1, globs0, stypes),
				func() any {
					return alOr(
						xaFncapDepsExtDyneffP(nth(2, trec), info1, globs0),
						func() any {
							return alOr(
								xaFncapTargsContEeP(nth(10, trec), nil, funs, info1, globs0, stypes),
								func() any {
									return xaFncapAnyContEeP(names, funs, info1, globs0, stypes)
								},
							)
						},
					)
				},
			)
		},
	)
	pi0 := xaFncapCheckPmapInd("<top-level>", nth(6, trec), nth(7, trec), info1, stypes, hasEe, nil)
	_tind := func() any {
		if (alEq(nth(1, trec), true) && alTruthy(hasEe)) {
			panic("Capability error: top-level dynamic closure call not allowed when module has escaping effectful closures")
		} else {
			tmask0 := xaFncapMergeDeps(nth(2, trec), info1, globs0, nth(0, trec))
			tmask := xaFncapMergeTargs(nth(10, trec), fncaps, info1, globs0, stypes, tmask0)
			if (!(alEqual((tmask & 256), 0))) {
				panic("Capability error in <top-level>: requires !dyn (top-level has no !dyn declaration)")
			} else {
				return true
			}
		}
	}()
	safeInfo := func() any { if (alTruthy(hasEe) && alEqual(xaCmodXcmobjpfx(mod), "")) { return xaFncapSafeIndInfo(names, funs, info1, globs0, fncaps, stypes, xaCmodXcmtops(mod)) }; return nil }()
	pi1 := xaFncapPass2Loop(names, fncaps, info1, stypes, hasEe, pi0, safeInfo)
	hasPi := alOr(pi1, func() any { return alEq(nth(1, trec), true) })
	globs1b := xaFncapMarkTargsCloOk(
		nth(10, trec),
		info1,
		globs0,
		xaFncapMarkAllCloOk(names, info1, globs0, globs1),
	)
	globs1c := func() any { if (safeInfo == nil) { return globs1b }; return xaFncapMarkSafe(mapKeys(safeInfo), safeInfo, globs1b) }()
	globs2 := xaSbPut(
		" ?xi ",
		func() any { if alTruthy(hasPi) { return 1 }; return 0 }(),
		xaSbPut(" ?xe ", func() any { if alTruthy(hasEe) { return 1 }; return 0 }(), globs1c),
	)
	mod1 := xaCmodWithV(mod, alPut(alTail(alTail(alTail(mod))), 2, globs2))
	hasRealU := (!(alEqual((hasu & 1), 0)))
	hasLetAnn := (!(alEqual((hasu & 2), 0)))
	ut0 := xaCmodUtbl(mod1)
	ut1 := func() any { if alTruthy(xaSbHasP(" ?saw_uq_scan", ut0)) { return ut0 }; return xaSbPut(" ?saw_uq_scan", true, ut0) }()
	ut2 := func() any { if (alTruthy(hasRealU) && (xaSbHasP(" ?has_uniq_use", ut1) == nil)) { return xaSbPut(" ?has_uniq_use", true, ut1) }; return ut1 }()
	ut3 := func() any { if ((globs0 == nil) && (xaSbHasP(" ?no_xu", ut2) == nil)) { return xaSbPut(" ?no_xu", true, ut2) }; return ut2 }()
	ut4 := xaSbPut(
		" ?saw_uq_mentions",
		true,
		xaSbPut(
			" ?uq_hasu_funs",
			func() any { if (alLen(uqfns) == 0) { return nil }; return uqfns }(),
			xaSbPut(
				" ?saw_uq_hasu",
				true,
				xaSbPut(" ?setq_fns", sqfns, xaSbPut(" ?saw_setq_scan", true, ut3)),
			),
		),
	)
	mod2 := xaCmodSetUtbl(mod1, ut4)
	if alTruthy(hasLetAnn) {
		tt := xaCmodTyptbl(mod2)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		__th_1 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		__th_2 := xaSbPut(" ?has_gen", true, __th_1)
		__th_3 := xaSbPut(" ?has_let_ann", true, __th_2)
		__th_4 := xaSbPut(" ?let_ann_fns", lafns, __th_3)
		__th_5 := []any{ft, __th_4}
		return xaCmodSetTyptbl(mod2, __th_5)
	} else {
		return mod2
	}
}

// Tests whether unique variable id `uid` has already been consumed in the `dead` state `(map . uid-list)`.
func xaUqDeadHasP(uid any, dead any) any {
	return xaSbHasP(uid, alHead(dead))
}

// Marks unique variable id `uid` as consumed in `dead` (idempotently recording it in both map and branch log).
func xaUqDeadMark(uid any, dead any) any {
	if alTruthy(xaUqDeadHasP(uid, dead)) {
		return dead
	} else {
		return alCons(xaSbPut(uid, true, alHead(dead)), alCons(uid, alTail(dead)))
	}
}

// Joins consumed uids produced inside a branch (stopping at pre-branch tail) into acc.
func xaUqDeadJoin(brUids any, stopUids any, acc any) any {
	if ((brUids == nil) || alEq(brUids, stopUids)) {
		return acc
	} else {
		return xaUqDeadJoin(alTail(brUids), stopUids, xaUqDeadMark(alHead(brUids), acc))
	}
}

// Extracts the lexical variable ownership AVL map from slot 0 of a uniqueness environment.
func xaUqEnvVars(env any) any {
	return nth(0, env)
}

// Extracts the enclosing `__xa_while` loop nesting depth from slot 1 of a uniqueness environment.
func xaUqEnvLdepth(env any) any {
	return nth(1, env)
}

// Extracts the enclosing `with-arena` nesting depth from slot 2 of a uniqueness environment.
func xaUqEnvAdepth(env any) any {
	return nth(2, env)
}

// Extracts the closure-entry `uid` floor from slot 3 of a uniqueness environment to reject capturing outer
// `!T` variables.
func xaUqEnvLamfloor(env any) any {
	return nth(3, env)
}

// Replaces slot 0 (`vars`) in a uniqueness environment while preserving loop/arena/lambda depths.
func xaUqEnvSetVars(env any, nvars any) any {
	return []any{nvars, xaUqEnvLdepth(env), xaUqEnvAdepth(env), xaUqEnvLamfloor(env)}
}

// Binds a list of non-unique (shared) variables into `vars` with monotonically increasing uids.
func xaUqBindSharedList(syms any, vars any, ld any, ad any, uid any) any {
	if (syms == nil) {
		return alCons(vars, uid)
	} else {
		nm := alStr(alHead(syms))
		return xaUqBindSharedList(alTail(syms), xaAvlPut(nm, []any{nil, ld, ad, uid}, vars), ld, ad, (uid + 1))
	}
}

// Binds a function's formal parameters with their optional `!T` unique container base types at depth 0.
func xaUqBindParams(params any, puniques any, vars any, uid any) any {
	if (params == nil) {
		return alCons(vars, uid)
	} else {
		nm := alStr(alHead(params))
		ub := func() any { if (puniques == nil) { return nil }; return alHead(puniques) }()
		rpu := func() any { if (puniques == nil) { return nil }; return alTail(puniques) }()
		ent := []any{ub, 0, 0, uid}
		return xaUqBindParams(alTail(params), rpu, xaAvlPut(nm, ent, vars), (uid + 1))
	}
}

// Consumes a `'uvar` ownership token into `'ufresh` (rejecting double-use or consuming outer unique vars inside loops).
func xaUqConsumeAny(val any, env any, dead any, fn any) any {
	if (pairp(val) && alEq(alHead(val), alSym("uvar"))) {
		ubase := nth(1, val)
		vuid := nth(2, val)
		vnm := nth(3, val)
		vbld := nth(4, val)
		if alTruthy(xaUqDeadHasP(vuid, dead)) {
			panic(alCat("Uniqueness error: aliased/double use of unique variable ", vnm))
		} else if (vbld < xaUqEnvLdepth(env)) {
			panic(alCat("Uniqueness error: cannot consume outer unique variable ", alCat(vnm, " inside loop")))
		} else {
			return alCons([]any{alSym("ufresh"), ubase}, xaUqDeadMark(vuid, dead))
		}
	} else {
		return alCons(val, dead)
	}
}

// Requires a value to be an unconsumed unique handle matching `want` (or `"!any"`), consuming `'uvar` and
// verifying container base type.
func xaUqConsumeToUniq(val any, want any, msg any, env any, dead any) any {
	if alEq(val, alSym("err")) {
		return alCons(func() any { if alEqual(want, "!any") { return alSym("err") }; return []any{alSym("ufresh"), want} }(), dead)
	} else if (pairp(val) && alEq(alHead(val), alSym("uvar"))) {
		ubase := nth(1, val)
		vuid := nth(2, val)
		vnm := nth(3, val)
		vbld := nth(4, val)
		if (!(alEqual(want, "!any") || alEqual(ubase, want))) {
			panic(alCat(msg, alCat(" (expected !", alCat(want, alCat(", got !", alCat(ubase, ")"))))))
		} else if alTruthy(xaUqDeadHasP(vuid, dead)) {
			panic(alCat("Uniqueness error: aliased/double use of unique variable ", vnm))
		} else if (vbld < xaUqEnvLdepth(env)) {
			panic(alCat("Uniqueness error: cannot consume outer unique variable ", alCat(vnm, " inside loop")))
		} else {
			return alCons([]any{alSym("ufresh"), ubase}, xaUqDeadMark(vuid, dead))
		}
	} else if (pairp(val) && alEq(alHead(val), alSym("ufresh"))) {
		ubase := nth(1, val)
		if (alEqual(want, "!any") || alEqual(ubase, want)) {
			return alCons(val, dead)
		} else {
			panic(alCat(msg, alCat(" (expected !", alCat(want, alCat(", got !", alCat(ubase, ")"))))))
		}
	} else {
		panic(msg)
	}
}

// Joins uniqueness ownership results across control-flow branches: preserves `'ufresh` only when both
// reachable branches yield the same `!T`.
func xaUqJoinVals(v1 any, v2 any) any {
	if alEq(v1, alSym("err")) {
		return v2
	} else if alEq(v2, alSym("err")) {
		return v1
	} else if (pairp(v1) &&
		pairp(v2) &&
		alEq(alHead(v1), alSym("ufresh")) &&
		alEq(alHead(v2), alSym("ufresh")) &&
		alEqual(nth(1, v1), nth(1, v2))) {
		return v1
	} else {
		return alSym("shared")
	}
}

// Unary read-only builtins (predicates, lengths, sums) that borrow a `!T` argument without consuming ownership.
func xaUqRo1argP(hn any) any {
	return xaStrIn(
		hn,
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"functionp",
		"futurep",
		"vecp",
		"pvecp",
		"__xa_plain_vec_p",
		"mapp",
		"pidp",
		"slicep",
		"f64p",
		"i64-vecp",
		"f64-vecp",
		"f32-vecp",
		"i32-vecp",
		"u8-vecp",
		"len",
		"length",
		"vec-len",
		"i64-vec-len",
		"f64-vec-len",
		"f32-vec-len",
		"i32-vec-len",
		"u8-vec-len",
		"map-len",
		"map-keys",
		"strbuf-len",
		"strbuf-to-str",
		"strbufp",
		"i64-vec-sum",
		"f64-vec-sum",
		"f32-vec-sum",
		"i32-vec-sum",
		"u8-vec-sum",
	)
}

// Binary read-only builtins (indexing, map lookups, equality, dot products) that borrow `!T` arguments
// without consuming ownership.
func xaUqRo2argP(hn any) any {
	return xaStrIn(
		hn,
		"vec-ref",
		"__xa_par_ref",
		"i64-vec-ref",
		"f64-vec-ref",
		"f32-vec-ref",
		"i32-vec-ref",
		"u8-vec-ref",
		"at",
		"get",
		"has",
		"map-get",
		"map-has",
		"eq",
		"equal",
		"f64-vec-dot",
		"f32-vec-dot",
		"i32-vec-dot",
		"__xa_raw_f64_ref",
		"__xa_raw_i64_ref",
	)
}

// Maps fresh-allocating container constructors (`vec`, `make-map`, `*-vec-make`/`from-list`/`add`/`scale`)
// to their `!T` base type.
func xaUqFreshProdType(hn any, argc any) any {
	if (alEqual(argc, 1) && alEqual(hn, "strbuf-new")) {
		return "strbuf"
	} else if alTruthy(xaStrIn(hn, "vec", "__xa_par_vec")) {
		return "vec"
	} else if (alTruthy(xaStrIn(hn, "make-map", "map")) && alEqual(argc, 0)) {
		return "map"
	} else if ((alEqual(argc, 2) && alTruthy(xaStrIn(hn, "i64-vec-make", "ffi-read-i64-vec"))) ||
		(alEqual(argc, 1) && alEqual(hn, "i64-vec-from-list"))) {
		return "i64-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "f64-vec-from-list")) ||
		(alEqual(argc, 2) &&
			alTruthy(xaStrIn(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "ffi-read-f64-vec")))) {
		return "f64-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "f32-vec-from-list")) ||
		(alEqual(argc, 2) && alTruthy(xaStrIn(hn, "f32-vec-make", "f32-vec-add", "f32-vec-scale")))) {
		return "f32-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "i32-vec-from-list")) ||
		(alEqual(argc, 2) && alTruthy(xaStrIn(hn, "i32-vec-make", "i32-vec-add")))) {
		return "i32-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "u8-vec-from-list")) ||
		(alEqual(argc, 2) &&
			alTruthy(xaStrIn(hn, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes")))) {
		return "u8-vec"
	} else {
		return nil
	}
}

// Recognizes fresh-allocating SIMD builtins that only borrow their input vectors read-only.
func xaUqFreshRoP(hn any, argc any) any {
	return alAnd(
		alEqual(argc, 2),
		func() any {
			return xaStrIn(
				hn,
				"f64-vec-add",
				"f64-vec-mul",
				"f64-vec-scale",
				"f32-vec-add",
				"f32-vec-scale",
				"i32-vec-add",
			)
		},
	)
}

// Maps an in-place container updater (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`) to the `!T`
// base type it returns.
func xaUqUpdResultBase(hn any, vbase any) any {
	if alEqual(hn, "i64-vec-set") {
		return "i64-vec"
	} else if (alEqual(hn, "f64-vec-set") ||
		alEqual(hn, "f64-vec-axpy") ||
		alEqual(hn, "ffi-read-f64-vec-into!")) {
		return "f64-vec"
	} else if alEqual(hn, "f32-vec-set") {
		return "f32-vec"
	} else if alEqual(hn, "i32-vec-set") {
		return "i32-vec"
	} else if alTruthy(xaStrIn(hn, "u8-vec-set", "u8-vec-copy-str")) {
		return "u8-vec"
	} else if alEqual(hn, "vec-set") {
		return "vec"
	} else if (alEqual(hn, "map-put") || alEqual(hn, "map-del") || alEqual(hn, "del")) {
		return "map"
	} else {
		return vbase
	}
}

// Returns the argument index of the consumed container target for an in-place updater (`2` for
// `f64-vec-axpy`, `0` for `*-set`/`put`/`del`, else `-1`).
func xaUqUpdTargetIdx(hn any, argc any) any {
	if (alTruthy(xaStrbufUpdateP(hn, argc)) || (alEqual(argc, 1) && alEqual(hn, "strbuf-clear!"))) {
		return 0
	} else if (alEqual(argc, 3) && alEqual(hn, "f64-vec-axpy")) {
		return 2
	} else if ((alEqual(argc, 3) &&
			(alEqual(hn, "put") ||
				alEqual(hn, "vec-set") ||
				alEqual(hn, "i64-vec-set") ||
				alEqual(hn, "f64-vec-set") ||
				alEqual(hn, "f32-vec-set") ||
				alEqual(hn, "i32-vec-set") ||
				alEqual(hn, "u8-vec-set") ||
				alEqual(hn, "u8-vec-copy-str") ||
				alEqual(hn, "map-put") ||
				alEqual(hn, "ffi-read-f64-vec-into!"))) ||
		(alEqual(argc, 2) && (alEqual(hn, "map-del") || alEqual(hn, "del")))) {
		return 0
	} else {
		return -1
	}
}

// Looks up a variable in the uniqueness env, rejecting use-after-consume and closure capture, returning
// `'shared` on borrow or `'uvar` on move.
func xaUqSymReadableEnt(nm any, borrowP any, env any, dead any) any {
	hit := xaAvlGet(nm, xaUqEnvVars(env))
	if (hit == nil) {
		return alSym("shared")
	} else {
		ent := alTail(hit)
		ubase := nth(0, ent)
		if (ubase == nil) {
			return alSym("shared")
		} else {
			vbld := nth(1, ent)
			vbad := nth(2, ent)
			vuid := nth(3, ent)
			if alTruthy(xaUqDeadHasP(vuid, dead)) {
				panic(alCat(func() any { if alTruthy(borrowP) { return "Uniqueness error: use after consume of " }; return "Uniqueness error: aliased/double use of unique variable " }(), nm))
			} else if (vuid <= xaUqEnvLamfloor(env)) {
				panic(alCat("Uniqueness error: cannot capture unique variable in closure: ", nm))
			} else if alTruthy(borrowP) {
				return alSym("shared")
			} else {
				return []any{alSym("uvar"), ubase, vuid, nm, vbld, vbad}
			}
		}
	}
}

// Tests whether a function's parameter-uniqueness list contains at least one `!T` parameter.
func xaUqAnyNonnullP(xs any) any {
	if (xs == nil) {
		return nil
	} else if ((alHead(xs) == nil) == nil) {
		return true
	} else {
		return xaUqAnyNonnullP(alTail(xs))
	}
}

// Looks up a function's uniqueness signature in `utbl` (trying exact name then lowercased name).
func xaUqUtblGet(fname any, utbl any) any {
	h := xaSbGet(fname, utbl)
	if (h == nil) {
		return xaSbGet(stringDowncase(fname), utbl)
	} else {
		return h
	}
}

// Checks whether a named function requires any `!unique` parameter in `utbl`.
func xaUqHasUniqParamP(fname any, state any) any {
	uhit := xaUqUtblGet(fname, nth(1, state))
	return alAnd(
		(!(uhit == nil)),
		func() any {
			return alAnd((!(alTail(uhit) == nil)), func() any { return xaUqAnyNonnullP(alHead(alTail(uhit))) })
		},
	)
}

// Rejects first-class value references to functions with `!unique` parameters (which cannot be checked
// across `funcall`/`apply`).
func xaUqChkFnVal(sym any, env any, state any) any {
	nm := alStr(sym)
	if ((xaSbHasP(nm, xaUqEnvVars(env)) == nil) && alTruthy(xaUqHasUniqParamP(nm, state))) {
		panic(alCat("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: ", nm))
	} else {
		return true
	}
}

// Rejects `(function 'fn)` references to functions with `!unique` parameters.
func xaUqChkQuoteFn(arg any, env any, state any) any {
	if (pairp(arg) &&
		symbolp(alHead(arg)) &&
		alEqual(alStr(alHead(arg)), "quote") &&
		pairp(alTail(arg)) &&
		symbolp(nth(1, arg))) {
		qnm := alStr(nth(1, arg))
		if alTruthy(xaUqHasUniqParamP(qnm, state)) {
			panic(alCat("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: ", qnm))
		} else {
			return true
		}
	} else {
		return true
	}
}

// Evaluates a sequence of forms in the uniqueness checker, forwarding only the final form's ownership result.
func xaUqEvalSeq(forms any, env any, dead any, uid any, kstk any, state any) any {
	if (forms == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else if (alTail(forms) == nil) {
		return xaUqEval(alHead(forms), nil, env, dead, uid, kstk, state)
	} else {
		return xaUqEval(
			alHead(forms),
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("seq"), alTail(forms), env}, kstk),
			state,
		)
	}
}

// Core explicit-stack affine/linear uniqueness checker evaluating literals, variable borrows/moves, and
// special/call forms.
func xaUqEval(expr any, borrowP any, env any, dead any, uid any, kstk any, state any) any {
	if ((expr == nil) || numberp(expr) || stringp(expr) || alEq(expr, true)) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else if symbolp(expr) {
		_fchk := xaUqChkFnVal(expr, env, state)
		return xaUqCont(xaUqSymReadableEnt(alStr(expr), borrowP, env, dead), dead, uid, kstk, state)
	} else if (pairp(expr) == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaUqEvalFnArgs(expr, 0, nil, nil, env, dead, uid, kstk, state)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaUqCont(alSym("shared"), dead, uid, kstk, state)
			} else {
				return xaUqEvalForm(hn, args, borrowP, env, dead, uid, kstk, state)
			}
		}
	}
}

// Recognizes compiler-generated `(__xa_par_ref gsym idx)` extraction forms inside `par-let` to restore `!T`
// fresh ownership.
func xaUqParRefFormP(rhs any) any {
	return (pairp(rhs) &&
		symbolp(alHead(rhs)) &&
		alEqual(alStr(alHead(rhs)), "__xa_par_ref") &&
		pairp(alTail(rhs)) &&
		symbolp(alHead(alTail(rhs))) &&
		pairp(alTail(alTail(rhs))) &&
		numberp(alHead(alTail(alTail(rhs)))) &&
		(alTail(alTail(alTail(rhs))) == nil))
}

// Special-form dispatcher for the uniqueness checker handling `__xa_uniq`, `with-arena`, `let*`, `mv-let`,
// `lambda`, loops, branches, and calls.
func xaUqEvalForm(hn any, args any, borrowP any, env any, dead any, uid any, kstk any, state any) any {
	if alEqual(hn, "__xa_uniq") {
		ubase := func() any { if pairp(args) { return alHead(args) }; return nil }()
		rhs := func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }()
		if alTruthy(xaCcCopyTagP(xaNthSafe(2, args))) {
			return xaUqEval(rhs, nil, env, dead, uid, alCons([]any{alSym("ret-fresh"), ubase}, kstk), state)
		} else if ((ubase == nil) && alEq(xaNthSafe(2, args), alSym("cc-borrow"))) {
			return xaUqEval(rhs, true, env, dead, uid, alCons([]any{alSym("ret-shared")}, kstk), state)
		} else if (ubase == nil) {
			if pairp(alTail(args)) {
				return xaUqEval(rhs, borrowP, env, dead, uid, kstk, state)
			} else {
				return xaUqCont(alSym("shared"), dead, uid, kstk, state)
			}
		} else if (pairp(alTail(args)) && alTruthy(xaUqParRefFormP(rhs))) {
			return xaUqEvalRoArgs(
				alTail(rhs),
				env,
				dead,
				uid,
				alCons([]any{alSym("ret-fresh"), ubase}, kstk),
				state,
			)
		} else {
			return xaUqEval(rhs, nil, env, dead, uid, alCons([]any{alSym("uniq-cast"), ubase, env}, kstk), state)
		}
	} else if alEqual(hn, "progn") {
		return xaUqEvalSeq(args, env, dead, uid, kstk, state)
	} else if alEqual(hn, "with-arena") {
		aenv := []any{xaUqEnvVars(env), xaUqEnvLdepth(env), (xaUqEnvAdepth(env) + 1), xaUqEnvLamfloor(env)}
		return xaUqEvalSeq(args, aenv, dead, uid, kstk, state)
	} else if alEqual(hn, "let") {
		if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		} else {
			return xaUqEvalLet(alHead(args), alTail(args), env, dead, uid, kstk, state)
		}
	} else if alEqual(hn, "let*") {
		if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		} else {
			return xaUqEvalLetstar(alHead(args), alTail(args), env, dead, uid, kstk, state)
		}
	} else if alEqual(hn, "mv-let") {
		if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		} else {
			return xaUqEval(
				nth(1, args),
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("mvlet"), alHead(args), alTail(alTail(args)), env}, kstk),
				state,
			)
		}
	} else if alEqual(hn, "lambda") {
		if (pairp(args) == nil) {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		} else {
			lh := xaParseLambdaHdr(args)
			ps := nth(0, lh)
			_lchk := func() any { if alTruthy(alTail(xaParseParamUniques(ps, nil, nil))) { return func() any { panic("Uniqueness error: lambda cannot have !unique parameters") }() }; return true }()
			pnames := nth(1, lh)
			pr := xaUqBindSharedList(pnames, xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid)
			lenv := []any{alHead(pr), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid}
			return xaUqEvalSeq(
				nth(4, lh),
				lenv,
				dead,
				alTail(pr),
				alCons([]any{alSym("lambda-done")}, kstk),
				state,
			)
		}
	} else if alEqual(hn, "__xa_while") {
		wenv := []any{xaUqEnvVars(env), (xaUqEnvLdepth(env) + 1), xaUqEnvAdepth(env), xaUqEnvLamfloor(env)}
		if (pairp(args) == nil) {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		} else {
			tst := alHead(args)
			return xaUqEval(
				tst,
				symbolp(tst),
				wenv,
				dead,
				uid,
				alCons([]any{alSym("while-body"), alTail(args), wenv}, kstk),
				state,
			)
		}
	} else if alEqual(hn, "if") {
		return xaUqEvalIf(args, env, dead, uid, kstk, state)
	} else if alEqual(hn, "cond") {
		return xaUqEvalCond(args, env, dead, alTail(dead), nil, alSym("err"), uid, kstk, state)
	} else if alEqual(hn, "case") {
		return xaUqEvalCase(args, env, dead, uid, kstk, state)
	} else if alEqual(hn, "and") {
		return xaUqEvalAndor(true, args, borrowP, env, dead, uid, kstk, state)
	} else if alEqual(hn, "or") {
		return xaUqEvalAndor(nil, args, nil, env, dead, uid, kstk, state)
	} else if alEqual(hn, "__xa_setq") {
		return xaUqEvalSetq(args, env, dead, uid, kstk, state)
	} else if alEqual(hn, "function") {
		_fnchk := func() any { if pairp(args) { return func() any { if symbolp(alHead(args)) { return xaUqChkFnVal(alHead(args), env, state) }; return xaUqChkQuoteFn(alHead(args), env, state) }() }; return true }()
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else if (alEqual(hn, "catch-return") || alEqual(hn, "return-val") || alEqual(hn, "values")) {
		if alEqual(hn, "return-val") {
			return xaUqEvalFnArgs(args, 0, nil, nil, env, dead, uid, alCons([]any{alSym("ret-err")}, kstk), state)
		} else {
			return xaUqEvalFnArgs(
				args,
				0,
				nil,
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("drop-shared"), env}, kstk),
				state,
			)
		}
	} else {
		return xaUqEvalCall(hn, args, borrowP, env, dead, uid, kstk, state)
	}
}

// Initiates parallel `let` uniqueness checking by evaluating initializers sequentially under outer `env`
// before binding all vars.
func xaUqEvalLet(bnds any, body any, env any, dead any, uid any, kstk any, state any) any {
	if (bnds == nil) {
		return xaUqEvalSeq(body, env, dead, uid, kstk, state)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil)) {
			return xaUqEvalLet(alTail(bnds), body, env, dead, uid, kstk, state)
		} else {
			return xaUqEval(
				nth(1, b0),
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("let-bnd"), b0, nil, alTail(bnds), body, env}, kstk),
				state,
			)
		}
	}
}

// Initiates sequential `let*` uniqueness checking binding each initializer's ownership before evaluating the next.
func xaUqEvalLetstar(bnds any, body any, env any, dead any, uid any, kstk any, state any) any {
	if (bnds == nil) {
		return xaUqEvalSeq(body, env, dead, uid, kstk, state)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil)) {
			return xaUqEvalLetstar(alTail(bnds), body, env, dead, uid, kstk, state)
		} else {
			return xaUqEval(
				nth(1, b0),
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("letstar-bnd"), b0, alTail(bnds), body, env}, kstk),
				state,
			)
		}
	}
}

// Uniqueness checker step for `if`: borrows bare-symbol conditions and branches on the pre-branch `dead` state.
func xaUqEvalIf(args any, env any, dead any, uid any, kstk any, state any) any {
	argc := xaListLen(args)
	if ((argc < 2) || (argc > 3)) {
		return xaUqEvalFnArgs(
			args,
			0,
			nil,
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("drop-shared"), env}, kstk),
			state,
		)
	} else {
		tst := alHead(args)
		els := func() any { if alEqual(argc, 3) { return nth(2, args) }; return nil }()
		return xaUqEval(
			tst,
			symbolp(tst),
			env,
			dead,
			uid,
			alCons([]any{alSym("if-thn"), nth(1, args), els, alEqual(argc, 3), env}, kstk),
			state,
		)
	}
}

// Uniqueness checker driver for `cond` threading test-consumed `dead` states and joining consumed uids across arms.
func xaUqEvalCond(cls any, env any, tdead any, rootuids any, accdead any, accval any, uid any, kstk any, state any) any {
	if (cls == nil) {
		fdead := func() any { if (accdead == nil) { return tdead }; return xaUqDeadJoin(alTail(tdead), rootuids, accdead) }()
		return xaUqCont(
			func() any { if (accdead == nil) { return alSym("shared") }; return xaUqJoinVals(accval, alSym("shared")) }(),
			fdead,
			uid,
			kstk,
			state,
		)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaUqEvalCond(alTail(cls), env, tdead, rootuids, accdead, accval, uid, kstk, state)
		} else {
			tst := alHead(cl)
			hasb := pairp(alTail(cl))
			isdef := alAnd(
				hasb,
				func() any {
					return alAnd(
						(alTail(cls) == nil),
						func() any {
							return xaTypCondCatchAllP(tst, xaUqEnvVars(env), nth(0, state))
						},
					)
				},
			)
			return xaUqEval(
				tst,
				func() any { if alTruthy(hasb) { return symbolp(tst) }; return nil }(),
				env,
				tdead,
				uid,
				alCons([]any{alSym("cond-tst"), cl, alTail(cls), isdef, env, rootuids, accdead, accval}, kstk),
				state,
			)
		}
	}
}

// Uniqueness checker entry for `case`: borrows bare-symbol keys before branching across arms via `xa-uq-eval-case-cls`.
func xaUqEvalCase(args any, env any, dead any, uid any, kstk any, state any) any {
	if (pairp(args) == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else {
		keye := alHead(args)
		return xaUqEval(
			keye,
			symbolp(keye),
			env,
			dead,
			uid,
			alCons([]any{alSym("case-key"), alTail(args), env}, kstk),
			state,
		)
	}
}

// Evaluates every `case` clause against the pre-branch `dead` state and joins their consumed sets and ownership values.
func xaUqEvalCaseCls(cls any, hasdef any, predead any, accdead any, accval any, env any, uid any, kstk any, state any) any {
	if (cls == nil) {
		fdead := func() any {
			if (accdead == nil) {
				return predead
			} else if alTruthy(hasdef) {
				return accdead
			} else {
				return xaUqDeadJoin(alTail(predead), alTail(predead), accdead)
			}
		}()
		fval := func() any {
			if (accdead == nil) {
				return alSym("shared")
			} else if alTruthy(hasdef) {
				return accval
			} else {
				return xaUqJoinVals(accval, alSym("shared"))
			}
		}()
		return xaUqCont(fval, fdead, uid, kstk, state)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return xaUqEvalCaseCls(alTail(cls), hasdef, predead, accdead, accval, env, uid, kstk, state)
		} else {
			nd := alOr(hasdef, func() any { return xaCaseIsDefHeadP(alHead(cl)) })
			return xaUqEvalSeq(
				alTail(cl),
				env,
				predead,
				uid,
				alCons([]any{alSym("case-cl"), alTail(cls), nd, predead, accdead, accval, env}, kstk),
				state,
			)
		}
	}
}

// Uniqueness checker step for short-circuiting `and`/`or` (borrowing prefix symbol tests in `and` and
// joining consumed sets).
func xaUqEvalAndor(isand any, args any, borrowP any, env any, dead any, uid any, kstk any, state any) any {
	if (args == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else if (alTail(args) == nil) {
		return xaUqEval(
			alHead(args),
			func() any { if alTruthy(isand) { return borrowP }; return nil }(),
			env,
			dead,
			uid,
			kstk,
			state,
		)
	} else {
		e0 := alHead(args)
		return xaUqEval(
			e0,
			func() any { if alTruthy(isand) { return symbolp(e0) }; return nil }(),
			env,
			dead,
			uid,
			alCons([]any{
				alSym("andor"),
				isand,
				alTail(args),
				func() any { if alTruthy(isand) { return borrowP }; return nil }(),
				env,
			}, kstk),
			state,
		)
	}
}

// Enforces `with-arena` outer-mutation bans and rejects assigning to `!unique` variables in `__xa_setq`.
func xaUqEvalSetq(args any, env any, dead any, uid any, kstk any, state any) any {
	if (pairp(args) == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else {
		v := alHead(args)
		if symbolp(v) {
			vn := alStr(v)
			hit := xaAvlGet(vn, xaUqEnvVars(env))
			if ((xaUqEnvAdepth(env) > 0) && ((hit == nil) || (nth(2, alTail(hit)) < xaUqEnvAdepth(env)))) {
				panic("with-arena forbids mutating outer/global state")
			} else if ((!(hit == nil)) && (!(nth(0, alTail(hit)) == nil))) {
				panic(alCat("Uniqueness error: cannot assign to unique variable ", vn))
			} else if pairp(alTail(args)) {
				return xaUqEval(
					nth(1, args),
					nil,
					env,
					dead,
					uid,
					alCons([]any{alSym("drop-shared"), env}, kstk),
					state,
				)
			} else {
				return xaUqCont(alSym("shared"), dead, uid, kstk, state)
			}
		} else if pairp(alTail(args)) {
			return xaUqEval(
				nth(1, args),
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("drop-shared"), env}, kstk),
				state,
			)
		} else {
			return xaUqCont(alSym("shared"), dead, uid, kstk, state)
		}
	}
}

// Evaluates call arguments left-to-right in the uniqueness checker, validating each `!T` parameter slot via `call-arg`.
func xaUqEvalFnArgs(args any, idx any, pu any, fname any, env any, dead any, uid any, kstk any, state any) any {
	if (args == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else {
		pt := func() any { if (pu == nil) { return nil }; return alHead(pu) }()
		rpu := func() any { if (pu == nil) { return nil }; return alTail(pu) }()
		return xaUqEval(
			alHead(args),
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("call-arg"), pt, alTail(args), (idx + 1), rpu, fname, env}, kstk),
			state,
		)
	}
}

// Collects `(vuid . var-name)` pairs for every bare-symbol `!T` argument borrowed by a call so sibling args cannot consume them.
func xaUqCollectRoBorrows(args any, env any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		a0 := alHead(args)
		if symbolp(a0) {
			nm := alStr(a0)
			hit := xaAvlGet(nm, xaUqEnvVars(env))
			if ((!(hit == nil)) && (!(nth(0, alTail(hit)) == nil))) {
				return xaUqCollectRoBorrows(alTail(args), env, alCons(alCons(nth(3, alTail(hit)), nm), acc))
			} else {
				return xaUqCollectRoBorrows(alTail(args), env, acc)
			}
		} else {
			return xaUqCollectRoBorrows(alTail(args), env, acc)
		}
	}
}

// Verifies that no `!T` variable borrowed by an earlier argument of a call was consumed by a later sibling argument.
func xaUqCheckBorrows(borrows any, dead any) any {
	if (borrows == nil) {
		return true
	} else {
		b := alHead(borrows)
		if alTruthy(xaUqDeadHasP(alHead(b), dead)) {
			panic(alCat("Uniqueness error: cannot consume borrowed unique variable ", alCat(alTail(b), " in sibling argument")))
		} else {
			return xaUqCheckBorrows(alTail(borrows), dead)
		}
	}
}

// Evaluates read-only builtin arguments, borrowing bare-symbol `!T` variables while rejecting consumption in sibling args.
func xaUqEvalRoArgsLoop(args any, env any, dead any, uid any, kstk any, state any) any {
	if (args == nil) {
		return xaUqCont(alSym("shared"), dead, uid, kstk, state)
	} else {
		a0 := alHead(args)
		return xaUqEval(
			a0,
			symbolp(a0),
			env,
			dead,
			uid,
			alCons([]any{alSym("ro-arg"), alTail(args), env}, kstk),
			state,
		)
	}
}

// Entry point for read-only builtin argument evaluation that guards all borrowed `!T` symbols against sibling consumption.
func xaUqEvalRoArgs(args any, env any, dead any, uid any, kstk any, state any) any {
	bs := xaUqCollectRoBorrows(args, env, nil)
	return xaUqEvalRoArgsLoop(
		args,
		env,
		dead,
		uid,
		func() any { if (bs == nil) { return kstk }; return alCons([]any{alSym("chk-borrows"), bs}, kstk) }(),
		state,
	)
}

// Call dispatcher for the uniqueness checker handling parallel ops, user fns with `!T` params/returns,
// read-only borrows, updaters, and fresh constructors.
func xaUqEvalCall(hn any, args any, borrowP any, env any, dead any, uid any, kstk any, state any) any {
	if alEqual(hn, "__xa_par_vec") {
		return xaUqEvalFnArgs(
			args,
			0,
			nil,
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("ret-fresh"), "vec"}, kstk),
			state,
		)
	} else if alEqual(hn, "__xa_par_ref") {
		if alEqual(xaListLen(args), 2) {
			return xaUqEvalRoArgs(args, env, dead, uid, kstk, state)
		} else {
			return xaUqEvalFnArgs(
				args,
				0,
				nil,
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("ret-shared")}, kstk),
				state,
			)
		}
	} else if (alEqual(hn, "__xa_par_run") || alEqual(hn, "__xa_future")) {
		return xaUqEvalFnArgs(
			args,
			0,
			nil,
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("ret-shared")}, kstk),
			state,
		)
	} else {
		isBi := xaBiAliasP(hn)
		bhn := func() any { if alTruthy(isBi) { return xaBiName(hn) }; return hn }()
		vars := xaUqEnvVars(env)
		funs := nth(0, state)
		if ((isBi == nil) && (!(xaSbHasP(hn, vars) == nil))) {
			_chk := xaUqSymReadableEnt(hn, nil, env, dead)
			return xaUqEvalFnArgs(
				args,
				0,
				nil,
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("ret-shared")}, kstk),
				state,
			)
		} else {
			stypes := xaNthSafe(4, state)
			if ((alEqual(bhn, "map-get-or") || alEqual(bhn, "get-or") || alEqual(bhn, "vec-get-or")) &&
				alEqual(xaListLen(args), 3) &&
				(alTruthy(isBi) || (stypes == nil) || (xaSbGetVal(alCat(" ?user_std:", bhn), stypes) == nil))) {
				roPair := []any{nth(0, args), nth(1, args)}
				bs := xaUqCollectRoBorrows(roPair, env, nil)
				k1 := alCons([]any{alSym("ret-shared")}, kstk)
				k2 := func() any { if (bs == nil) { return k1 }; return alCons([]any{alSym("chk-borrows"), bs}, k1) }()
				return xaUqEvalRoArgsLoop(
					roPair,
					env,
					dead,
					uid,
					alCons([]any{alSym("call-arg"), nil, []any{nth(2, args)}, 2, nil, bhn, env}, k2),
					state,
				)
			} else {
				frec := func() any {
					if alTruthy(isBi) {
						return nil
					} else {
						fh0 := xaSbGetVal(hn, funs)
						if (fh0 == nil) {
							return xaSbGetVal(stringDowncase(hn), funs)
						} else {
							return fh0
						}
					}
				}()
				if (!(frec == nil)) {
					utbl := nth(1, state)
					uhit := xaUqUtblGet(hn, utbl)
					pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
					ru := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alTail(alTail(uhit)) }()
					return xaUqEvalFnArgs(args, 0, pu, hn, env, dead, uid, alCons([]any{alSym("ret-fn"), ru}, kstk), state)
				} else {
					argc := xaListLen(args)
					if (alEqual(bhn, "error") || alEqual(bhn, "__xa_contract_fail")) {
						return xaUqEvalFnArgs(args, 0, nil, nil, env, dead, uid, alCons([]any{alSym("ret-err")}, kstk), state)
					} else if ((alEqual(argc, 1) && alTruthy(xaUqRo1argP(bhn))) ||
						(alEqual(argc, 2) && alTruthy(xaUqRo2argP(bhn))) ||
						(alEqual(argc, 3) &&
							alTruthy(xaStrIn(bhn, "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")))) {
						return xaUqEvalRoArgs(args, env, dead, uid, kstk, state)
					} else {
						tidx := xaUqUpdTargetIdx(bhn, argc)
						if (tidx >= 0) {
							return xaUqEvalUpd(bhn, args, argc, tidx, env, dead, uid, kstk, state)
						} else {
							fprod := xaUqFreshProdType(bhn, argc)
							if (!(fprod == nil)) {
								if alTruthy(xaUqFreshRoP(bhn, argc)) {
									return xaUqEvalRoArgs(args, env, dead, uid, alCons([]any{alSym("ret-fresh"), fprod}, kstk), state)
								} else {
									return xaUqEvalFnArgs(
										args,
										0,
										nil,
										nil,
										env,
										dead,
										uid,
										alCons([]any{alSym("ret-fresh"), fprod}, kstk),
										state,
									)
								}
							} else {
								_qchk := func() any { if ((alEqual(bhn, "funcall") || alEqual(bhn, "apply")) && pairp(args)) { return xaUqChkQuoteFn(alHead(args), env, state) }; return true }()
								return xaUqEvalFnArgs(
									args,
									0,
									nil,
									nil,
									env,
									dead,
									uid,
									alCons([]any{alSym("ret-shared")}, kstk),
									state,
								)
							}
						}
					}
				}
			}
		}
	}
}

// Evaluates in-place container updaters (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`),
// consuming the target and propagating `'ufresh`.
func xaUqEvalUpd(hn any, args any, argc any, tidx any, env any, dead any, uid any, kstk any, state any) any {
	targ := nth(tidx, args)
	if symbolp(targ) {
		_fchk := xaUqChkFnVal(targ, env, state)
		_alive := xaUqSymReadableEnt(alStr(targ), nil, env, dead)
		if alEqual(hn, "f64-vec-axpy") {
			return xaUqEval(
				nth(0, args),
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("upd-sym-axpy"), targ, nth(1, args), env}, kstk),
				state,
			)
		} else {
			return xaUqEvalFnArgs(
				alTail(args),
				0,
				nil,
				nil,
				env,
				dead,
				uid,
				alCons([]any{alSym("upd-sym-finish"), hn, targ, env}, kstk),
				state,
			)
		}
	} else if alEqual(hn, "f64-vec-axpy") {
		return xaUqEval(
			nth(0, args),
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("upd-cmpd-axpy"), nth(1, args), nth(2, args), env}, kstk),
			state,
		)
	} else {
		return xaUqEval(
			alHead(args),
			nil,
			env,
			dead,
			uid,
			alCons([]any{alSym("upd-cmpd-target"), hn, alTail(args), env}, kstk),
			state,
		)
	}
}

// Primary continuation handler for `xa-uq-eval` managing sequences, `__xa_uniq` casts, `let`/`let*`,
// `mv-let`, `lambda`, and loops.
func xaUqCont(val any, dead any, uid any, kstk any, state any) any {
	if (kstk == nil) {
		return []any{val, dead, uid}
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEq(kind, alSym("seq")) {
			c := xaUqConsumeAny(val, nth(2, fr), dead, nth(3, state))
			return xaUqEvalSeq(nth(1, fr), nth(2, fr), alTail(c), uid, rem, state)
		} else if alEq(kind, alSym("uniq-cast")) {
			ubase := nth(1, fr)
			msg := alCat("Uniqueness error: non-unique value bound to !", ubase)
			c := xaUqConsumeToUniq(val, ubase, msg, nth(2, fr), dead)
			return xaUqCont(alHead(c), alTail(c), uid, rem, state)
		} else if alEq(kind, alSym("let-bnd")) {
			b0 := nth(1, fr)
			done := nth(2, fr)
			btodo := nth(3, fr)
			body := nth(4, fr)
			env := nth(5, fr)
			c := xaUqConsumeAny(val, env, dead, nth(3, state))
			vn := alStr(xaMacBndVar(b0))
			rhs := nth(1, b0)
			isuniq := (pairp(rhs) && symbolp(alHead(rhs)) && alEqual(alStr(alHead(rhs)), "__xa_uniq"))
			ubase := func() any { if alTruthy(isuniq) { return alHead(alTail(rhs)) }; return nil }()
			ndone := alCons([]any{vn, ubase}, done)
			if (btodo == nil) {
				pr := xaUqBindLetList(reverse(ndone), xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid)
				return xaUqEvalSeq(body, xaUqEnvSetVars(env, alHead(pr)), alTail(c), alTail(pr), rem, state)
			} else {
				bn := alHead(btodo)
				return xaUqEval(
					nth(1, bn),
					nil,
					env,
					alTail(c),
					uid,
					alCons([]any{alSym("let-bnd"), bn, ndone, alTail(btodo), body, env}, rem),
					state,
				)
			}
		} else if alEq(kind, alSym("letstar-bnd")) {
			b0 := nth(1, fr)
			btodo := nth(2, fr)
			body := nth(3, fr)
			env := nth(4, fr)
			c := xaUqConsumeAny(val, env, dead, nth(3, state))
			vn := alStr(xaMacBndVar(b0))
			rhs := nth(1, b0)
			ubase := func() any { if (pairp(rhs) && symbolp(alHead(rhs)) && alEqual(alStr(alHead(rhs)), "__xa_uniq")) { return alHead(alTail(rhs)) }; return nil }()
			ent := []any{ubase, xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid}
			nenv := xaUqEnvSetVars(env, xaAvlPut(vn, ent, xaUqEnvVars(env)))
			return xaUqEvalLetstar(btodo, body, nenv, alTail(c), (uid + 1), rem, state)
		} else if alEq(kind, alSym("mvlet")) {
			env := nth(3, fr)
			c := xaUqConsumeAny(val, env, dead, nth(3, state))
			pnames := xaPureParamNames(nth(1, fr), nil)
			pr := xaUqBindSharedList(pnames, xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid)
			return xaUqEvalSeq(nth(2, fr), xaUqEnvSetVars(env, alHead(pr)), alTail(c), alTail(pr), rem, state)
		} else if alEq(kind, alSym("lambda-done")) {
			return xaUqCont(alSym("shared"), dead, uid, rem, state)
		} else if alEq(kind, alSym("while-body")) {
			wenv := nth(2, fr)
			c := xaUqConsumeAny(val, wenv, dead, nth(3, state))
			return xaUqEvalSeq(
				nth(1, fr),
				wenv,
				alTail(c),
				uid,
				alCons([]any{alSym("drop-shared"), wenv}, rem),
				state,
			)
		} else if alEq(kind, alSym("drop-shared")) {
			c := xaUqConsumeAny(val, nth(1, fr), dead, nth(3, state))
			return xaUqCont(alSym("shared"), alTail(c), uid, rem, state)
		} else {
			return xaUqCont2(kind, fr, val, dead, uid, rem, state)
		}
	}
}

// Branch continuation handler for `xa-uq-eval` joining consumed uid sets and ownership tokens across `if`,
// `cond`, and `case` arms.
func xaUqCont2(kind any, fr any, val any, dead any, uid any, rem any, state any) any {
	if alEq(kind, alSym("if-thn")) {
		env := nth(4, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		predead := alTail(c)
		return xaUqEval(
			nth(1, fr),
			nil,
			env,
			predead,
			uid,
			alCons([]any{alSym("if-els"), nth(2, fr), nth(3, fr), predead, env}, rem),
			state,
		)
	} else if alEq(kind, alSym("if-els")) {
		env := nth(4, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		predead := nth(3, fr)
		if alTruthy(nth(2, fr)) {
			return xaUqEval(
				nth(1, fr),
				nil,
				env,
				predead,
				uid,
				alCons([]any{alSym("if-done"), alHead(c), alTail(c), predead, env}, rem),
				state,
			)
		} else {
			return xaUqCont(xaUqJoinVals(alHead(c), alSym("shared")), alTail(c), uid, rem, state)
		}
	} else if alEq(kind, alSym("if-done")) {
		env := nth(4, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		predead := nth(3, fr)
		jdead := xaUqDeadJoin(alTail(alTail(c)), alTail(predead), nth(2, fr))
		return xaUqCont(xaUqJoinVals(nth(1, fr), alHead(c)), jdead, uid, rem, state)
	} else if alEq(kind, alSym("cond-tst")) {
		cl := nth(1, fr)
		rest := nth(2, fr)
		isdef := nth(3, fr)
		env := nth(4, fr)
		rootuids := nth(5, fr)
		accdead := nth(6, fr)
		accval := nth(7, fr)
		hasb := pairp(alTail(cl))
		ctst := func() any { if alTruthy(hasb) { return alCons(val, dead) }; return xaUqConsumeAny(val, env, dead, nth(3, state)) }()
		ntdead := alTail(ctst)
		if alTruthy(hasb) {
			return xaUqEvalSeq(
				alTail(cl),
				env,
				ntdead,
				uid,
				alCons([]any{alSym("cond-arm"), rest, isdef, ntdead, rootuids, accdead, accval, env}, rem),
				state,
			)
		} else {
			naccdead := func() any { if (accdead == nil) { return ntdead }; return xaUqDeadJoin(alTail(ntdead), rootuids, accdead) }()
			naccval := func() any { if (accdead == nil) { return alSym("shared") }; return xaUqJoinVals(accval, alSym("shared")) }()
			return xaUqEvalCond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state)
		}
	} else if alEq(kind, alSym("cond-arm")) {
		rest := nth(1, fr)
		isdef := nth(2, fr)
		ntdead := nth(3, fr)
		rootuids := nth(4, fr)
		accdead := nth(5, fr)
		accval := nth(6, fr)
		env := nth(7, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		naccdead := func() any { if (accdead == nil) { return alTail(c) }; return xaUqDeadJoin(alTail(alTail(c)), rootuids, accdead) }()
		naccval := func() any { if (accdead == nil) { return alHead(c) }; return xaUqJoinVals(accval, alHead(c)) }()
		if alTruthy(isdef) {
			fdead := xaUqDeadJoin(alTail(ntdead), rootuids, naccdead)
			return xaUqCont(naccval, fdead, uid, rem, state)
		} else {
			return xaUqEvalCond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state)
		}
	} else if alEq(kind, alSym("case-key")) {
		env := nth(2, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		return xaUqEvalCaseCls(nth(1, fr), nil, alTail(c), nil, alSym("err"), env, uid, rem, state)
	} else if alEq(kind, alSym("case-cl")) {
		env := nth(6, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		predead := nth(3, fr)
		accdead := nth(4, fr)
		accval := nth(5, fr)
		naccdead := func() any { if (accdead == nil) { return alTail(c) }; return xaUqDeadJoin(alTail(alTail(c)), alTail(predead), accdead) }()
		naccval := func() any { if (accdead == nil) { return alHead(c) }; return xaUqJoinVals(accval, alHead(c)) }()
		return xaUqEvalCaseCls(nth(1, fr), nth(2, fr), predead, naccdead, naccval, env, uid, rem, state)
	} else {
		return xaUqCont3(kind, fr, val, dead, uid, rem, state)
	}
}

// Call/short-circuit continuation handler for `xa-uq-eval` managing `and`/`or`, `!T` call arguments,
// borrows, and return-ownership frames.
func xaUqCont3(kind any, fr any, val any, dead any, uid any, rem any, state any) any {
	if alEq(kind, alSym("andor")) {
		isand := nth(1, fr)
		rest := nth(2, fr)
		borrowP := nth(3, fr)
		env := nth(4, fr)
		c := func() any { if alTruthy(isand) { return alCons(val, dead) }; return xaUqConsumeAny(val, env, dead, nth(3, state)) }()
		if (alTail(rest) == nil) {
			return xaUqEval(
				alHead(rest),
				borrowP,
				env,
				alTail(c),
				uid,
				func() any { if alTruthy(borrowP) { return rem }; return alCons([]any{alSym("drop-shared"), env}, rem) }(),
				state,
			)
		} else {
			return xaUqEvalAndor(isand, rest, borrowP, env, alTail(c), uid, rem, state)
		}
	} else if alEq(kind, alSym("call-arg")) {
		pt := nth(1, fr)
		rest := nth(2, fr)
		idx := nth(3, fr)
		rpu := nth(4, fr)
		fname := nth(5, fr)
		env := nth(6, fr)
		c := func() any {
			if (pt == nil) {
				return xaUqConsumeAny(val, env, dead, nth(3, state))
			} else {
				emsg := func() any { if alEqual(pt, "!any") { return alCat("Uniqueness error: non-unique value passed to !T param of ", fname) }; return alCat("Uniqueness error: non-unique value passed to !param of ", alCat(fname, alCat(" (expected !", alCat(pt, ")")))) }()
				return xaUqConsumeToUniq(val, pt, emsg, env, dead)
			}
		}()
		return xaUqEvalFnArgs(rest, idx, rpu, fname, env, alTail(c), uid, rem, state)
	} else if alEq(kind, alSym("ro-arg")) {
		rest := nth(1, fr)
		env := nth(2, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		return xaUqEvalRoArgsLoop(rest, env, alTail(c), uid, rem, state)
	} else if alEq(kind, alSym("chk-borrows")) {
		_ok := xaUqCheckBorrows(nth(1, fr), dead)
		return xaUqCont(val, dead, uid, rem, state)
	} else if alEq(kind, alSym("ret-shared")) {
		return xaUqCont(alSym("shared"), dead, uid, rem, state)
	} else if alEq(kind, alSym("ret-err")) {
		return xaUqCont(alSym("err"), dead, uid, rem, state)
	} else if alEq(kind, alSym("ret-fresh")) {
		return xaUqCont([]any{alSym("ufresh"), nth(1, fr)}, dead, uid, rem, state)
	} else if alEq(kind, alSym("ret-fn")) {
		ru := nth(1, fr)
		return xaUqCont(
			func() any { if (ru == nil) { return alSym("shared") }; return []any{alSym("ufresh"), ru} }(),
			dead,
			uid,
			rem,
			state,
		)
	} else {
		return xaUqCont4(kind, fr, val, dead, uid, rem, state)
	}
}

// Updater continuation handler for `xa-uq-eval` completing symbol and compound-target `f64-vec-axpy` and
// `*-set`/`put` ownership transfers.
func xaUqCont4(kind any, fr any, val any, dead any, uid any, rem any, state any) any {
	if alEq(kind, alSym("upd-sym-axpy")) {
		targ := nth(1, fr)
		a1 := nth(2, fr)
		env := nth(3, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		return xaUqEval(
			a1,
			symbolp(a1),
			env,
			alTail(c),
			uid,
			alCons([]any{alSym("upd-sym-finish"), "f64-vec-axpy", targ, env}, rem),
			state,
		)
	} else if alEq(kind, alSym("upd-sym-finish")) {
		hn := nth(1, fr)
		targ := nth(2, fr)
		env := nth(3, fr)
		cs := func() any { if alEqual(hn, "f64-vec-axpy") { return alCons(val, dead) }; return xaUqConsumeAny(val, env, dead, nth(3, state)) }()
		c1 := xaUqSymReadableEnt(alStr(targ), nil, env, alTail(cs))
		if (pairp(c1) && alEq(alHead(c1), alSym("uvar"))) {
			cu := xaUqConsumeAny(c1, env, alTail(cs), nth(3, state))
			return xaUqCont([]any{alSym("ufresh"), xaUqUpdResultBase(hn, nth(1, c1))}, alTail(cu), uid, rem, state)
		} else {
			return xaUqCont(alSym("shared"), alTail(cs), uid, rem, state)
		}
	} else if alEq(kind, alSym("upd-cmpd-axpy")) {
		a1 := nth(1, fr)
		a2 := nth(2, fr)
		env := nth(3, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		bs := xaUqCollectRoBorrows([]any{a1}, env, nil)
		return xaUqEval(
			a1,
			symbolp(a1),
			env,
			alTail(c),
			uid,
			alCons([]any{alSym("upd-cmpd-axpy2"), a2, env, bs}, rem),
			state,
		)
	} else if alEq(kind, alSym("upd-cmpd-axpy2")) {
		env := nth(2, fr)
		bs := nth(3, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		k3 := alCons([]any{alSym("upd-cmpd-axpy3"), env}, rem)
		return xaUqEval(
			nth(1, fr),
			nil,
			env,
			alTail(c),
			uid,
			func() any { if (bs == nil) { return k3 }; return alCons([]any{alSym("chk-borrows"), bs}, k3) }(),
			state,
		)
	} else if alEq(kind, alSym("upd-cmpd-axpy3")) {
		env := nth(1, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		wasu := (pairp(alHead(c)) && alEq(alHead(alHead(c)), alSym("ufresh")))
		return xaUqCont(
			func() any { if alTruthy(wasu) { return []any{alSym("ufresh"), "f64-vec"} }; return alSym("shared") }(),
			alTail(c),
			uid,
			rem,
			state,
		)
	} else if alEq(kind, alSym("upd-cmpd-target")) {
		hn := nth(1, fr)
		rest := nth(2, fr)
		env := nth(3, fr)
		c := xaUqConsumeAny(val, env, dead, nth(3, state))
		v0 := alHead(c)
		resbase := func() any { if (pairp(v0) && alEq(alHead(v0), alSym("ufresh"))) { return xaUqUpdResultBase(hn, nth(1, v0)) }; return nil }()
		return xaUqEvalFnArgs(
			rest,
			0,
			nil,
			nil,
			env,
			alTail(c),
			uid,
			alCons([]any{alSym("upd-cmpd-done"), resbase}, rem),
			state,
		)
	} else {
		resbase := nth(1, fr)
		return xaUqCont(
			func() any { if (resbase == nil) { return alSym("shared") }; return []any{alSym("ufresh"), resbase} }(),
			dead,
			uid,
			rem,
			state,
		)
	}
}

// Binds all parallel `let` variables (shared or `!T`) into `vars` with fresh monotonic uids.
func xaUqBindLetList(pairs any, vars any, ld any, ad any, uid any) any {
	if (pairs == nil) {
		return alCons(vars, uid)
	} else {
		p := alHead(pairs)
		vn := nth(0, p)
		ub := nth(1, p)
		ent := []any{ub, ld, ad, uid}
		return xaUqBindLetList(alTail(pairs), xaAvlPut(vn, ent, vars), ld, ad, (uid + 1))
	}
}

// Checks whether a function name in `utbl` declares at least one `!unique` parameter.
func xaUqFnHasUparamP(nm any, utbl any) any {
	uhit := xaUqUtblGet(nm, utbl)
	return alAnd(
		(!(uhit == nil)),
		func() any {
			return alAnd((!(alTail(uhit) == nil)), func() any { return xaUqAnyNonnullP(alHead(alTail(uhit))) })
		},
	)
}

// Inserts `nm` and its lowercased spelling into the `(sym-map . low-map)` lookup pair for `!unique`-param functions.
func xaUqUpsetAdd(nm any, sm any, lm any) any {
	low := stringDowncase(nm)
	sm1 := alPut(sm, alSym(nm), true)
	sm2 := func() any { if alEqual(low, nm) { return sm1 }; return alPut(sm1, alSym(low), true) }()
	return alCons(sm2, alPut(lm, low, true))
}

// Builds the `(sym-map . low-map)` pair from an explicit list of candidate `!unique`-param function names.
func xaUqUpsetFromList(fns any, utbl any, sm any, lm any) any {
	if (fns == nil) {
		if (alLen(sm) == 0) {
			return nil
		} else {
			return alCons(sm, lm)
		}
	} else {
		fn := alHead(fns)
		if alTruthy(xaUqFnHasUparamP(fn, utbl)) {
			pr := xaUqUpsetAdd(fn, sm, lm)
			return xaUqUpsetFromList(alTail(fns), utbl, alHead(pr), alTail(pr))
		} else {
			return xaUqUpsetFromList(alTail(fns), utbl, sm, lm)
		}
	}
}

// Fallback builder scanning all non-metadata keys of `utbl` for `!unique`-param functions.
func xaUqUpsetFromKeys(ks any, utbl any, sm any, lm any) any {
	if (ks == nil) {
		if (alLen(sm) == 0) {
			return nil
		} else {
			return alCons(sm, lm)
		}
	} else {
		k := alHead(ks)
		if (stringp(k) &&
			(!((alLen(k) >= 2) && alTruthy(stringEqAt(k, 0, " ?")))) &&
			alTruthy(xaUqFnHasUparamP(k, utbl))) {
			pr := xaUqUpsetAdd(k, sm, lm)
			return xaUqUpsetFromKeys(alTail(ks), utbl, alHead(pr), alTail(pr))
		} else {
			return xaUqUpsetFromKeys(alTail(ks), utbl, sm, lm)
		}
	}
}

// Builds the module's `(sym-map . low-map)` of `!unique`-param functions (or `nil` when none exist).
func xaUqBuildUpset(utbl any) any {
	if (utbl == nil) {
		return nil
	} else if alTruthy(xaSbHasP(" ?saw_fnmeta", utbl)) {
		return xaUqUpsetFromList(xaSbGetVal(" ?uq_pfns", utbl), utbl, map[any]any{}, map[any]any{})
	} else {
		return xaUqUpsetFromKeys(mapKeys(utbl), utbl, map[any]any{}, map[any]any{})
	}
}

// Tests whether symbol `a` matches any `!unique`-param function name (exact or case-folded).
func xaUqSymInUpsetP(a any, sm any, lm any) any {
	if alHas(sm, a) {
		return true
	} else {
		s := alStr(a)
		n := alLen(s)
		return alAnd(xaStrHasUpperP(s, 0, n), func() any { return alHas(lm, stringDowncase(s)) })
	}
}

// Spine-walking step testing whether any symbol in a non-datum expression list mentions a `!unique`-param function.
func xaUqMentionsSpine(e any, stk any, sm any, lm any) any {
	if pairp(e) {
		a := alHead(e)
		if pairp(a) {
			return xaUqMentionsSpine(alTail(e), alCons(a, stk), sm, lm)
		} else if symbolp(a) {
			if alTruthy(xaUqSymInUpsetP(a, sm, lm)) {
				return true
			} else {
				return xaUqMentionsSpine(alTail(e), stk, sm, lm)
			}
		} else {
			return xaUqMentionsSpine(alTail(e), stk, sm, lm)
		}
	} else if (symbolp(e) && alTruthy(xaUqSymInUpsetP(e, sm, lm))) {
		return true
	} else {
		return xaUqMentionsLoop(stk, sm, lm)
	}
}

// Explicit-stack scan testing whether an expression list mentions any `!unique`-param function (including `(quote f)`).
func xaUqMentionsLoop(stk any, sm any, lm any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if (pairp(e) == nil) {
			if (symbolp(e) && alTruthy(xaUqSymInUpsetP(e, sm, lm))) {
				return true
			} else {
				return xaUqMentionsLoop(alTail(stk), sm, lm)
			}
		} else if alEq(alHead(e), alSym("quote")) {
			if (pairp(alTail(e)) &&
				symbolp(alHead(alTail(e))) &&
				alTruthy(xaUqSymInUpsetP(alHead(alTail(e)), sm, lm))) {
				return true
			} else {
				return xaUqMentionsLoop(alTail(stk), sm, lm)
			}
		} else if alEq(alHead(e), alSym("__xa_vec_lit")) {
			return xaUqMentionsLoop(alTail(stk), sm, lm)
		} else {
			return xaUqMentionsSpine(e, alTail(stk), sm, lm)
		}
	}
}

// Runs affine/linear uniqueness and `with-arena` purity checking on a slice of function names, skipping functions
// proven free of `!unique` signatures, `with-arena`/`__xa_uniq`/unique lambdas, and `!unique`-param references.
func xaUqCheckFunsFast(names any, funs any, utbl any, globs any, stypes any, sawHasu any, hasuMap any, upset any) any {
	if (names == nil) {
		return true
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if ((frec == nil) || (nth(3, frec) == nil)) {
			return xaUqCheckFunsFast(alTail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset)
		} else {
			params := nth(2, frec)
			body := nth(3, frec)
			uhit := xaUqUtblGet(fn, utbl)
			pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
			ru := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alTail(alTail(uhit)) }()
			need := alOr(
				(!(pu == nil)),
				func() any {
					return alOr(
						(!(ru == nil)),
						func() any {
							return alOr(
								func() any { if alTruthy(sawHasu) { return ((!(hasuMap == nil)) && alHas(hasuMap, fn)) }; return xaUqScanExprsP(body) }(),
								func() any {
									return alAnd(
										(!(upset == nil)),
										func() any {
											return xaUqMentionsLoop(body, alHead(upset), alTail(upset))
										},
									)
								},
							)
						},
					)
				},
			)
			if (need == nil) {
				return xaUqCheckFunsFast(alTail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset)
			} else {
				bp := xaUqBindParams(params, pu, nil, 1)
				env0 := []any{alHead(bp), 0, 0, 0}
				res := xaUqEvalSeq(body, env0, alCons(nil, nil), alTail(bp), nil, []any{funs, utbl, globs, fn, stypes})
				_rchk := func() any {
					if (ru == nil) {
						return true
					} else {
						return xaUqConsumeToUniq(
							nth(0, res),
							ru,
							alCat("Uniqueness error in ", alCat(fn, alCat(": return must be unique !", ru))),
							env0,
							nth(1, res),
						)
					}
				}()
				return xaUqCheckFunsFast(alTail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset)
			}
		}
	}
}

// `pmap-vec` worker entry checking uniqueness over one slice of functions (returns `t` or raises on first error).
func xaUqCheckChunkWorker(task any) any {
	return xaUqCheckFunsFast(
		alAt(task, 0),
		alAt(task, 1),
		alAt(task, 2),
		alAt(task, 3),
		alAt(task, 4),
		alAt(task, 5),
		alAt(task, 6),
		alAt(task, 7),
	)
}

// Builds the vector of chunk tasks for parallel `xa-uq-check-funs-par`.
func xaUqMkCheckTasks(chunks any, funs any, utbl any, globs any, stypes any, sawHasu any, hasuMap any, upset any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaUqMkCheckTasks(
			alTail(chunks),
			funs,
			utbl,
			globs,
			stypes,
			sawHasu,
			hasuMap,
			upset,
			alCons([]any{alHead(chunks), funs, utbl, globs, stypes, sawHasu, hasuMap, upset}, acc),
		)
	}
}

// Runs uniqueness checking across `names`, parallelizing via `pmap-vec` only for large modules (>=1024 non-sandbox
// functions) so smaller compiles never pay an early multicore promotion barrier.
func xaUqCheckFunsPar(names any, funs any, utbl any, globs any, stypes any, sb any) any {
	sawHasu := xaSbHasP(" ?saw_uq_hasu", utbl)
	sawMent := xaSbHasP(" ?saw_uq_mentions", utbl)
	hasuMap := func() any { if alTruthy(sawHasu) { return xaSbGetVal(" ?uq_hasu_funs", utbl) }; return nil }()
	upset := func() any { if alTruthy(sawMent) { return nil }; return xaUqBuildUpset(utbl) }()
	n := xaListLen(names)
	if ((sb == nil) && (!(upset == nil)) && (n >= 1024)) {
		nw := 8
		chunks := xaO2SplitNamesLoop(names, nw, alWrap(alDiv(n, nw)), alMod(n, nw), nil)
		tasks := xaUqMkCheckTasks(chunks, funs, utbl, globs, stypes, sawHasu, hasuMap, upset, nil)
		_rv := pmapVec(xaUqCheckChunkWorker, tasks)
		return true
	} else {
		return xaUqCheckFunsFast(names, funs, utbl, globs, stypes, sawHasu, hasuMap, upset)
	}
}

// Runs affine/linear uniqueness and `with-arena` purity checking on every function body, verifying `!T`
// return annotations.
func xaUqCheckFunsLoop(names any, funs any, utbl any, globs any, stypes any) any {
	return xaUqCheckFunsPar(names, funs, utbl, globs, stypes, true)
}

// Runs affine/linear uniqueness and `with-arena` purity checking across top-level expressions.
func xaUqCheckTopsLoop(tops any, funs any, utbl any, globs any, stypes any, dead any, uid any) any {
	if (tops == nil) {
		return true
	} else {
		e := alHead(tops)
		res := xaUqEval(
			e,
			nil,
			[]any{nil, 0, 0, 0},
			dead,
			uid,
			nil,
			[]any{funs, utbl, globs, "<top-level>", stypes},
		)
		c := xaUqConsumeAny(nth(0, res), []any{nil, 0, 0, 0}, nth(1, res), "<top-level>")
		return xaUqCheckTopsLoop(alTail(tops), funs, utbl, globs, stypes, alTail(c), nth(2, res))
	}
}

// Decodes an external `.xao2` ` ?xu <fn>` bitmask into a parameter-uniqueness list (`"!any"` for set bits).
func xaUqMaskToPu(umask any, idx any, ar any, acc any) any {
	if (idx >= ar) {
		return reverse(acc)
	} else {
		isU := func() any { if (idx < 60) { return (!(alEqual((umask & alWrap(alShl(1, idx))), 0))) }; return nil }()
		return xaUqMaskToPu(
			umask,
			(idx + 1),
			ar,
			alCons(func() any { if alTruthy(isU) { return "!any" }; return nil }(), acc),
		)
	}
}

// Populates `utbl` with external `.xao2` ` ?xu <fn>` uniqueness parameter masks so cross-module calls
// enforce `!T` ownership.
func xaUqBuildTblLoop(ks any, globs any, funs any, utbl any) any {
	if (ks == nil) {
		return utbl
	} else {
		k := alHead(ks)
		if ((alLen(k) >= 6) && alEqual(alSub(k, 0, 5), " ?xu ")) {
			nm := alSub(k, 5, alLen(k))
			vhit := xaSbGet(k, globs)
			umask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(umask) && (umask > 0)) {
				fhit := xaSbGet(nm, funs)
				if ((!(fhit == nil)) && (xaSbHasP(nm, utbl) == nil)) {
					ar := nth(1, alTail(fhit))
					if (ar > 0) {
						pu := xaUqMaskToPu(umask, 0, ar, nil)
						ut1 := xaSbPut(" ?has_uniq", true, xaSbPut(nm, alCons(pu, nil), utbl))
						ut2 := func() any { if alTruthy(xaSbHasP(" ?saw_fnmeta", ut1)) { return xaSbPut(" ?uq_pfns", alCons(nm, xaSbGetVal(" ?uq_pfns", ut1)), ut1) }; return ut1 }()
						return xaUqBuildTblLoop(alTail(ks), globs, funs, ut2)
					} else {
						return xaUqBuildTblLoop(alTail(ks), globs, funs, utbl)
					}
				} else {
					return xaUqBuildTblLoop(alTail(ks), globs, funs, utbl)
				}
			} else {
				return xaUqBuildTblLoop(alTail(ks), globs, funs, utbl)
			}
		} else {
			return xaUqBuildTblLoop(alTail(ks), globs, funs, utbl)
		}
	}
}

// Augments the module's uniqueness table with external `.xao2` uniqueness metadata from `globs`.
func xaUqBuildTbl(funs any, utbl any, globs any) any {
	if ((globs == nil) || alTruthy(xaSbHasP(" ?no_xu", utbl))) {
		return utbl
	} else {
		return xaUqBuildTblLoop(mapKeys(globs), globs, funs, utbl)
	}
}

// Fallback scan checking whether any entry in `utbl` holds a non-nil uniqueness signature.
func xaUqUtblAnyNonnilP(ks any, utbl any) any {
	if (ks == nil) {
		return nil
	} else if (!(xaSbGetVal(alHead(ks), utbl) == nil)) {
		return true
	} else {
		return xaUqUtblAnyNonnilP(alTail(ks), utbl)
	}
}

// Fast-path check testing whether the module has any `!T`-annotated function signatures.
func xaUqUtblNonemptyP(utbl any) any {
	if (utbl == nil) {
		return nil
	} else if (alTruthy(xaSbHasP(" ?saw_fnmeta", utbl)) || alTruthy(xaSbHasP(" ?saw_uq_scan", utbl))) {
		return xaSbHasP(" ?has_uniq", utbl)
	} else {
		return xaUqUtblAnyNonnilP(mapKeys(utbl), utbl)
	}
}

// Checks whether a `lambda` parameter list contains any `!T` uniqueness annotation (which triggers
// uniqueness checking to reject it).
func xaUqPsHasUniqP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && alTruthy(xaTypeIsUniqueP(nth(1, p)))) {
			return true
		} else {
			return xaUqPsHasUniqP(alTail(ps))
		}
	}
}

// Fast-path scan detecting whether an expression tree uses `__xa_uniq`, `with-arena`, or `!T` lambda params.
func xaUqScanExprsP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaUqScanExprsP(rem)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if symbolp(hd) {
				hn := alStr(hd)
				if alEqual(hn, "with-arena") {
					return true
				} else if alEqual(hn, "__xa_uniq") {
					if (pairp(args) && (!(alHead(args) == nil))) {
						return true
					} else {
						return xaUqScanExprsP(func() any { if pairp(alTail(args)) { return alCons(nth(1, args), rem) }; return rem }())
					}
				} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaUqScanExprsP(rem)
				} else if alEqual(hn, "lambda") {
					if (pairp(args) && alTruthy(xaUqPsHasUniqP(alHead(args)))) {
						return true
					} else {
						lbody := func() any { if pairp(args) { return nth(4, xaParseLambdaHdr(args)) }; return nil }()
						return xaUqScanExprsP(func() any { if pairp(lbody) { return alCons(lbody, rem) }; return rem }())
					}
				} else {
					return xaUqScanExprsP(func() any { if pairp(args) { return alCons(args, rem) }; return rem }())
				}
			} else {
				s1 := func() any { if pairp(args) { return alCons(args, rem) }; return rem }()
				s2 := func() any { if pairp(hd) { return alCons(hd, s1) }; return s1 }()
				return xaUqScanExprsP(s2)
			}
		}
	}
}

// Fast-path scan checking whether any function body in the module requires running the uniqueness/arena checker.
func xaUqScanFunsUsesP(names any, funs any) any {
	if (names == nil) {
		return nil
	} else {
		frec := xaSbGetVal(alHead(names), funs)
		if ((!(frec == nil)) && (!(nth(3, frec) == nil)) && alTruthy(xaUqScanExprsP(nth(3, frec)))) {
			return true
		} else {
			return xaUqScanFunsUsesP(alTail(names), funs)
		}
	}
}

// Top-level uniqueness (`!vec`/`!map`/`!*-vec`) and `with-arena` purity verifier, fast-skipping modules
// with no unique or arena constructs.
func xaCheckUniqueMod(mod any) any {
	_ = "Enforce linear uniqueness (!vec/!map/!*-vec) and with-arena purity across module."
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	globs := xaCmodXcmglobs(mod)
	utbl := xaUqBuildTbl(funs, xaCmodUtbl(mod), globs)
	tops := xaCmodXcmtops(mod)
	if ((xaUqUtblNonemptyP(utbl) == nil) &&
		alTruthy(func() any { if alTruthy(xaSbHasP(" ?saw_uq_scan", utbl)) { return (xaSbHasP(" ?has_uniq_use", utbl) == nil) }; return ((xaUqScanFunsUsesP(names, funs) == nil) && (xaUqScanExprsP(tops) == nil)) }())) {
		return mod
	} else {
		tt := xaCmodTyptbl(mod)
		stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		_ok1 := xaUqCheckFunsPar(names, funs, utbl, globs, stypes, xaCmodSandboxP(mod))
		_ok2 := xaUqCheckTopsLoop(tops, funs, utbl, globs, stypes, alCons(nil, nil), 1)
		return mod
	}
}

// Rest-map entry of a name: `(fixed-count . lambda-p)`, or `nil` when the name is not a variadic callee.
func xaRstlGet(nm any, rmap any) any {
	hit := xaSbGet(nm, rmap)
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// Fixed-parameter count of a rest-map entry, or `-1` for a plain or shadowed name.
func xaRstlK(ent any) any {
	if (ent == nil) {
		return -1
	} else {
		return alHead(ent)
	}
}

// Shadows a binder name so a local binding of a variadic function name never packs its call sites.
func xaRstlMask(nm any, rmap any) any {
	return xaSbPut(nm, alCons(-1, nil), rmap)
}

// Shadows one binder spec (bare `x` or typed `(x T)`) in the rest map.
func xaRstlMaskBinder(b any, rmap any) any {
	nm := xaChkBinderName(b)
	if (nm == nil) {
		return rmap
	} else {
		return xaRstlMask(alStr(nm), rmap)
	}
}

// Shadows every binder of a `lambda`, `bind`, or `mv-let` parameter list.
func xaRstlMaskBinders(bs any, rmap any) any {
	if (pairp(bs) == nil) {
		return rmap
	} else {
		return xaRstlMaskBinders(alTail(bs), xaRstlMaskBinder(alHead(bs), rmap))
	}
}

// Drops the `&rest` marker from a parameter list, leaving the rest binder as the final fixed parameter.
func xaRstlStripLoop(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else if alTruthy(xaRestMarkerP(alHead(ps))) {
		return xaRstlStripLoop(alTail(ps), acc)
	} else {
		return xaRstlStripLoop(alTail(ps), alCons(alHead(ps), acc))
	}
}

// Compiled parameter list of a variadic function or lambda: the `&rest` marker names no slot of its own.
func xaRstlStripParams(ps any) any {
	if (xaRestMarkerIdx(ps, 0) < 0) {
		return ps
	} else {
		return xaRstlStripLoop(ps, nil)
	}
}

// Fixed-parameter count a `(lambda ...)` literal declares before `&rest`, or `-1` when it is not variadic.
func xaRstlLamRidx(e any) any {
	if (pairp(e) &&
		alTruthy(xaProperListP(e)) &&
		symbolp(alHead(e)) &&
		alEqual(stringDowncase(alStr(alHead(e))), "lambda") &&
		pairp(alTail(e)) &&
		alTruthy(xaProperListP(nth(1, e)))) {
		return xaRestMarkerIdx(nth(1, e), 0)
	} else {
		return -1
	}
}

// Builds the rest list of one call site: `nil` for no extra arguments, else a shadow-proof `list` call.
func xaRstlPack(xs any) any {
	if (xs == nil) {
		return nil
	} else {
		return alCons(alSym("__xa_b_list"), xs)
	}
}

// Splits a call's argument list after the `k` fixed arguments, returning `(fixed . extra)`.
func xaRstlSplit(args any, k any, acc any) any {
	if ((k <= 0) || (pairp(args) == nil)) {
		return alCons(reverse(acc), args)
	} else {
		return xaRstlSplit(alTail(args), (k - 1), alCons(alHead(args), acc))
	}
}

// Builds `(nth i tmp)` accessors for the fixed arguments an `apply` rest list still has to supply.
func xaRstlNths(tmp any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaRstlNths(tmp, (i + 1), n, alCons([]any{alSym("__xa_b_nth"), i, tmp}, acc))
	}
}

// Builds `(cdr (cdr ... tmp))` dropping the `n` leading elements an `apply` rest list spends on fixed arguments.
func xaRstlCdrs(e any, n any) any {
	if (n <= 0) {
		return e
	} else {
		return xaRstlCdrs([]any{alSym("__xa_b_cdr"), e}, (n - 1))
	}
}

// Rebuilds a variadic call from its final argument list: `("d" . hd)` is a direct call and
// `("f" hd . callee)` a `funcall`/`apply` head whose callee expression is already rewritten.
func xaRstlRebuild(shape any, args any) any {
	if alEqual(alHead(shape), "d") {
		return alCons(alTail(shape), args)
	} else {
		return alCons(alHead(alTail(shape)), alCons(alTail(alTail(shape)), args))
	}
}

// True when a rewritten `apply` tail is syntactically a proper list, so the lowering can skip the runtime
// check: the shadow-proof `__xa_b_list` the packer emits, a literal `nil`, a `list` call naming the builtin
// (no local binder and no module function or global called `list`, see `xa-rstl-mask-user-builtins`), and
// a quoted proper list are the only shapes proven here.
func xaRstlTailProperP(e any, rmap any) any {
	if (e == nil) {
		return true
	} else if (pairp(e) == nil) {
		return nil
	} else if (xaProperListP(e) == nil) {
		return nil
	} else if (symbolp(alHead(e)) == nil) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if alEqual(hn, "__xa_b_list") {
			return true
		} else if alEqual(hn, "quote") {
			return alAnd(pairp(alTail(e)), func() any { return xaProperListP(nth(1, e)) })
		} else if alEqual(hn, "list") {
			return (xaRstlGet("list", rmap) == nil)
		} else {
			return nil
		}
	}
}

// Re-raises `apply`'s own diagnostic for a tail the guard has just proved is not a proper list. The packed
// call shape has no runtime `apply` op left to raise it, so the runtime one is called on a tail that is
// certain to fail, which words the error exactly as the evaluator does. `error` and `str` never run: they
// only give this branch the diverging type the call's result type needs.
func xaRstlApplyRaise() any {
	return []any{
		alSym("__xa_b_error"),
		[]any{
			alSym("__xa_b_str"),
			[]any{alSym("__xa_b_apply"), alSym("__xa_b_list"), alSym("__xa_rest_apply_tail")},
		},
	}
}

// Wraps a lowered `apply` body in the proper-list guard, leaving a statically proven tail untouched.
func xaRstlApplyGuard(body any, proper any) any {
	if alTruthy(proper) {
		return body
	} else {
		return []any{
			alSym("if"),
			[]any{alSym("xa-std-proper-list-p"), alSym("__xa_rest_apply_tail")},
			body,
			xaRstlApplyRaise(),
		}
	}
}

// Rewrites `(apply f a1 ... an L)` when every fixed argument is supplied syntactically: the surplus
// leading arguments are appended in front of `L` to form the packed rest list.
func xaRstlApplyWide(shape any, lead any, k any, tail any) any {
	sp := xaRstlSplit(lead, k, nil)
	extra := alTail(sp)
	rst := func() any { if (extra == nil) { return tail }; return []any{alSym("__xa_b_append"), xaRstlPack(extra), tail} }()
	return xaRstlRebuild(shape, xaAppendFast(alHead(sp), []any{rst}))
}

// Temporary name holding the i-th leading argument of a narrow `apply` rewrite.
func xaRstlTmpSym(i any) any {
	return alSym(alCat("__xa_rest_apply_a", alStr(i)))
}

// Binds each leading `apply` argument to its own temporary, in source order, so hoisting the rest list
// out in front of them cannot reorder their side effects.
func xaRstlApplyBnds(lead any, i any, acc any) any {
	if (pairp(lead) == nil) {
		return reverse(acc)
	} else {
		return xaRstlApplyBnds(alTail(lead), (i + 1), alCons([]any{xaRstlTmpSym(i), alHead(lead)}, acc))
	}
}

// The temporaries standing in for the leading `apply` arguments, in order.
func xaRstlApplyNames(lead any, i any, acc any) any {
	if (pairp(lead) == nil) {
		return reverse(acc)
	} else {
		return xaRstlApplyNames(alTail(lead), (i + 1), alCons(xaRstlTmpSym(i), acc))
	}
}

// Diagnostic for an `apply` whose rest list is too short to cover the callee's fixed parameters, worded
// exactly as the evaluator and the runtime's own arity errors word it, trailing newline included, so an
// `xa-try` sees the same message in every mode. A tail that is not a proper list never reaches here:
// `xa-rstl-apply-guard` has already raised `apply`'s own diagnostic for it.
func xaRstlApplyErr(shape any, k any, nlead any) any {
	return []any{
		alSym("__xa_b_error"),
		[]any{
			alSym("__xa_b_cat"),
			[]any{
				alSym("__xa_b_cat"),
				alCat("Arity mismatch: ", alCat(func() any { if alEqual(alHead(shape), "d") { return alStr(alTail(shape)) }; return "function" }(), alCat(" expects at least ", alCat(alStr(k), func() any { if alEqual(k, 1) { return " argument, got " }; return " arguments, got " }())))),
				[]any{
					alSym("__xa_b_number-to-string"),
					[]any{alSym("__xa_b_fx+"), nlead, []any{alSym("__xa_b_len"), alSym("__xa_rest_apply_tail")}},
				},
			},
			"\n",
		},
	}
}

// Rewrites `(apply f a1 ... an L)` when `L` still has to supply `need` fixed arguments: temporaries bind
// the leading arguments and then `L`, the proper-list guard rejects a tail `apply` would reject, a second
// guard rejects a list too short to cover the fixed parameters, and the remaining elements of `L` become
// the missing fixed arguments plus the packed rest list.
func xaRstlApplyNarrow(shape any, lead any, need any, tail any, proper any) any {
	nlead := xaListLen(lead)
	bnds := xaAppendFast(xaRstlApplyBnds(lead, 0, nil), []any{[]any{alSym("__xa_rest_apply_tail"), tail}})
	call := xaRstlRebuild(
		shape,
		xaAppendFast(
			xaRstlApplyNames(lead, 0, nil),
			xaAppendFast(
				xaRstlNths(alSym("__xa_rest_apply_tail"), 0, need, nil),
				[]any{xaRstlCdrs(alSym("__xa_rest_apply_tail"), need)},
			),
		),
	)
	short := []any{
		alSym("if"),
		[]any{alSym("__xa_b_pairp"), xaRstlCdrs(alSym("__xa_rest_apply_tail"), (need - 1))},
		call,
		xaRstlApplyErr(shape, (nlead + need), nlead),
	}
	return []any{alSym("let*"), bnds, xaRstlApplyGuard(short, proper)}
}

// Rewrites one `apply` argument list `(a1 ... an L)` against a variadic callee with `k` fixed parameters.
// A tail that is not statically a proper list is bound to a temporary and checked once before it is
// sliced or forwarded: the packed call shape replaces the runtime `apply` op, so without that check a
// non-list or dotted tail would silently land in the rest slot instead of raising.
func xaRstlMkApply(shape any, args any, k any, rmap any) any {
	n := (xaListLen(args) - 1)
	sp := xaRstlSplit(args, n, nil)
	lead := alHead(sp)
	tl := alHead(alTail(sp))
	proper := xaRstlTailProperP(tl, rmap)
	if (n < k) {
		return xaRstlApplyNarrow(shape, lead, (k - n), tl, proper)
	} else if alTruthy(proper) {
		return xaRstlApplyWide(shape, lead, k, tl)
	} else {
		return []any{
			alSym("let*"),
			xaAppendFast(xaRstlApplyBnds(lead, 0, nil), []any{[]any{alSym("__xa_rest_apply_tail"), tl}}),
			xaRstlApplyGuard(
				xaRstlApplyWide(shape, xaRstlApplyNames(lead, 0, nil), k, alSym("__xa_rest_apply_tail")),
				nil,
			),
		}
	}
}

// Packs a direct or `funcall` variadic call site from its rewritten argument list.
func xaRstlMkCall(shape any, args any, k any) any {
	sp := xaRstlSplit(args, k, nil)
	return xaRstlRebuild(shape, xaAppendFast(alHead(sp), []any{xaRstlPack(alTail(sp))}))
}

// Raises the diagnostic for a `&rest` function or lambda value that leaves the statically packable call
// positions. Its compiled signature is the packed `fixed + 1` one, so letting the reference escape would
// call it against the un-packed source shape.
func xaRstlEscapeErr() any {
	panic(alCat("Type error: a &rest function or lambda must be called directly, through funcall/apply, ", "or bound by let/let*; it cannot escape as a value"))
}

// Rewrites a list of expressions, then hands the rebuilt list to the frame on top of the stack.
func xaRstlList(xs any, rmap any, kstk any) any {
	if (pairp(xs) == nil) {
		return xaRstlCont(nil, kstk)
	} else {
		return xaRstlExpr(alHead(xs), rmap, alCons([]any{0, nil, alTail(xs), rmap}, kstk))
	}
}

// Rewrites the callee of a `funcall`/`apply`, where a `&rest` lambda name or literal is a legal operand.
func xaRstlCallee(e any, rmap any, kstk any) any {
	if symbolp(e) {
		return xaRstlCont(e, kstk)
	} else if (xaRstlLamRidx(e) >= 0) {
		return xaRstlLambda(e, rmap, kstk)
	} else {
		return xaRstlExpr(e, rmap, kstk)
	}
}

// Rewrites a `(lambda params . body)` literal, dropping its `&rest` marker and masking its parameters.
// The marker is validated here because stripping it runs before the typechecker sees the lambda. The
// `-> RetType` and capability prefixes are spliced back untouched: a type expression is not an expression,
// so walking it would pack or reject a type whose head happens to name a variadic function.
func xaRstlLambda(e any, rmap any, kstk any) any {
	ps := nth(1, e)
	ridx := xaRestMarkerIdx(ps, 0)
	_sh := func() any { if (ridx < 0) { return true }; return xaChkRestTail(xaNthCdrSafe((ridx + 1), ps)) }()
	_ty := func() any { if (ridx < 0) { return true }; return xaChkRestTailType(xaNthCdrSafe((ridx + 1), ps)) }()
	sig := xaSplitDefunSig(alTail(alTail(e)))
	pre0 := []any{alHead(e), xaRstlStripParams(ps)}
	pre1 := func() any { if alTruthy(alHead(sig)) { return xaAppendFast(pre0, []any{alSym("->"), nth(1, sig)}) }; return pre0 }()
	pre := func() any { if alTruthy(nth(2, sig)) { return xaAppendFast(pre1, []any{nth(3, sig)}) }; return pre1 }()
	return xaRstlList(nth(4, sig), xaRstlMaskBinders(ps, rmap), alCons([]any{1, pre}, kstk))
}

// The `n`-th tail of a list, or `nil` when the list is shorter (used to reach a `&rest` tail).
func xaNthCdrSafe(n any, xs any) any {
	if (n <= 0) {
		return xs
	} else if pairp(xs) {
		return xaNthCdrSafe((n - 1), alTail(xs))
	} else {
		return nil
	}
}

// Rewrites `let`/`let*` bindings left to right, threading `&rest` lambda bindings into the body scope.
func xaRstlLet(hd any, bnds any, body any, rmapInit any, rmapBody any, star any, kstk any) any {
	if (pairp(bnds) == nil) {
		return xaRstlList(body, rmapBody, alCons([]any{1, []any{hd, nil}}, kstk))
	} else {
		b0 := alHead(bnds)
		return xaRstlInit(
			nth(1, b0),
			rmapInit,
			alCons([]any{
				2,
				hd,
				nil,
				alTail(bnds),
				body,
				rmapInit,
				rmapBody,
				star,
				alHead(b0),
				xaRstlInitRidx(nth(1, b0)),
			}, kstk),
		)
	}
}

// Unwraps the `__xa_uniq` tag the macro rewriter puts around a typed `let`/`let*` initializer, returning
// the initializer it wraps or `nil` when the expression is not such a wrapper.
func xaRstlUniqInner(e any) any {
	if (pairp(e) &&
		alTruthy(xaProperListP(e)) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "__xa_uniq") &&
		alEqual(xaListLen(e), 4)) {
		return nth(2, e)
	} else {
		return nil
	}
}

// Fixed-parameter count a `let`/`let*` initializer declares, seen through the `__xa_uniq` tag a typed
// binder adds, or `-1` when the initializer is not a `&rest` lambda.
func xaRstlInitRidx(e any) any {
	k := xaRstlLamRidx(e)
	if (k >= 0) {
		return k
	} else {
		return xaRstlLamRidx(xaRstlUniqInner(e))
	}
}

// Rewrites a `let` binding initializer, where a `&rest` lambda literal is a legal right-hand side, both
// bare and inside the `__xa_uniq` tag a typed binder wraps it in.
func xaRstlInit(e any, rmap any, kstk any) any {
	inner := xaRstlUniqInner(e)
	if (xaRstlLamRidx(e) >= 0) {
		return xaRstlLambda(e, rmap, kstk)
	} else if (xaRstlLamRidx(inner) >= 0) {
		return xaRstlLambda(inner, rmap, alCons([]any{9, []any{alHead(e), nth(1, e)}, []any{nth(3, e)}}, kstk))
	} else {
		return xaRstlExpr(e, rmap, kstk)
	}
}

// Binds one `let`/`let*` variable in the body scope: a `&rest` lambda initializer records its fixed
// count so its call sites pack, every other initializer only shadows the name.
func xaRstlBindVar(bvar any, k any, rmap any) any {
	nm := xaChkBinderName(bvar)
	if (nm == nil) {
		return rmap
	} else if (k >= 0) {
		return xaSbPut(alStr(nm), alCons(k, true), rmap)
	} else {
		return xaRstlMask(alStr(nm), rmap)
	}
}

// Rewrites `case` clause bodies, keeping each clause's datum head intact.
func xaRstlCaseCls(pfx any, done any, todo any, rmap any, kstk any) any {
	if (pairp(todo) == nil) {
		return xaRstlCont(xaAppendFast(pfx, reverse(done)), kstk)
	} else {
		cl := alHead(todo)
		if (pairp(cl) == nil) {
			return xaRstlCaseCls(pfx, alCons(cl, done), alTail(todo), rmap, kstk)
		} else {
			return xaRstlList(alTail(cl), rmap, alCons([]any{5, pfx, done, alTail(todo), rmap, alHead(cl)}, kstk))
		}
	}
}

// Rewrites `cond` clauses, where the test and every body form is an ordinary expression.
func xaRstlCondCls(pfx any, done any, todo any, rmap any, kstk any) any {
	if (pairp(todo) == nil) {
		return xaRstlCont(xaAppendFast(pfx, reverse(done)), kstk)
	} else {
		cl := alHead(todo)
		if (pairp(cl) == nil) {
			return xaRstlCondCls(pfx, alCons(cl, done), alTail(todo), rmap, kstk)
		} else {
			return xaRstlList(cl, rmap, alCons([]any{7, pfx, done, alTail(todo), rmap}, kstk))
		}
	}
}

// Fixed-parameter count of a `funcall`/`apply` callee expression, or `-1` when it is not variadic.
func xaRstlCalleeK(e any, rmap any) any {
	if symbolp(e) {
		return xaRstlK(xaRstlGet(alStr(e), rmap))
	} else if pairp(e) {
		return xaRstlLamRidx(e)
	} else {
		return -1
	}
}

// Call shape a rewritten variadic callee rebuilds into: a direct call for a module function named by a
// symbol, otherwise a shadow-proof `funcall` on the closure value.
func xaRstlCalleeShape(orig any, rewritten any, rmap any) any {
	ent := func() any { if symbolp(orig) { return xaRstlGet(alStr(orig), rmap) }; return nil }()
	if (symbolp(orig) && (!(ent == nil)) && (alTail(ent) == nil)) {
		return alCons("d", orig)
	} else {
		return alCons("f", alCons(alSym("__xa_b_funcall"), rewritten))
	}
}

// Rejects a `&rest` function used as a `->>` pipeline step, where the threaded value would silently
// become one more fixed argument instead of a packed rest element.
func xaRstlThreadChk(steps any, rmap any) any {
	if (pairp(steps) == nil) {
		return true
	} else {
		s := alHead(steps)
		nm := func() any {
			if symbolp(s) {
				return alStr(s)
			} else if (pairp(s) && symbolp(alHead(s))) {
				return alStr(alHead(s))
			} else {
				return nil
			}
		}()
		if ((!(nm == nil)) && (xaRstlK(xaRstlGet(nm, rmap)) >= 0)) {
			panic(alCat("Type error: &rest function ", alCat(nm, " cannot be a ->> pipeline step")))
		} else {
			return xaRstlThreadChk(alTail(steps), rmap)
		}
	}
}

// Rewrites one expression, packing every statically known variadic call site it contains. A `&rest`
// lambda literal in head position is an immediate application, so it packs like a `funcall` instead of
// being walked as an escaping operand.
func xaRstlExpr(e any, rmap any, kstk any) any {
	if symbolp(e) {
		if (xaRstlK(xaRstlGet(alStr(e), rmap)) >= 0) {
			return xaRstlEscapeErr()
		} else {
			return xaRstlCont(e, kstk)
		}
	} else if (pairp(e) == nil) {
		return xaRstlCont(e, kstk)
	} else if (xaProperListP(e) == nil) {
		return xaRstlCont(e, kstk)
	} else if (xaRstlLamRidx(alHead(e)) >= 0) {
		return xaRstlCallee(
			alHead(e),
			rmap,
			alCons([]any{8, alTail(e), rmap, xaRstlLamRidx(alHead(e)), nil, alHead(e)}, kstk),
		)
	} else if (symbolp(alHead(e)) == nil) {
		return xaRstlList(e, rmap, kstk)
	} else {
		return xaRstlForm(alHead(e), alStr(alHead(e)), alTail(e), rmap, kstk)
	}
}

// True when a name is bound by an enclosing binder or masked as a module definition, so a head spelled
// `funcall` or `apply` names that value instead of the builtin.
func xaRstlShadowedP(nm any, rmap any) any {
	return (!(xaSbGet(nm, rmap) == nil))
}

// Dispatches one compound form: `quote` and `#(...)` literals are data and stay untouched, binding forms
// rescope the rest map, an unshadowed `funcall`/`apply` resolves its callee first, and every other head
// falls through to a plain argument rewrite. A shadowed `funcall`/`apply` (a local binder, or a module
// function masked by `xa-rstl-mask-user-builtins`) names that value, not the builtin: the call is an
// ordinary call whose operands are all ordinary arguments, so a `&rest` name among them escapes exactly
// as it would into any other function.
func xaRstlForm(hd any, hn any, args any, rmap any, kstk any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return xaRstlCont(alCons(hd, args), kstk)
	} else if alEqual(hn, "lambda") {
		if (xaRestMarkerIdx(func() any { if pairp(args) { return alHead(args) }; return nil }(), 0) >= 0) {
			return xaRstlEscapeErr()
		} else {
			return xaRstlLambda(alCons(hd, args), rmap, kstk)
		}
	} else if ((alEqual(hn, "let") || alEqual(hn, "let*")) && pairp(args)) {
		return xaRstlLet(hd, alHead(args), alTail(args), rmap, rmap, alEqual(hn, "let*"), kstk)
	} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) && pairp(args) && pairp(alTail(args))) {
		return xaRstlExpr(
			nth(1, args),
			rmap,
			alCons([]any{6, hd, alHead(args), alTail(alTail(args)), rmap}, kstk),
		)
	} else if (alEqual(hn, "case") && pairp(args)) {
		return xaRstlExpr(alHead(args), rmap, alCons([]any{4, hd, alTail(args), rmap}, kstk))
	} else if alEqual(hn, "cond") {
		return xaRstlCondCls([]any{hd}, nil, args, rmap, kstk)
	} else if alEqual(hn, "->>") {
		_ok := xaRstlThreadChk(func() any { if pairp(args) { return alTail(args) }; return nil }(), rmap)
		return xaRstlList(args, rmap, alCons([]any{1, []any{hd}}, kstk))
	} else if ((alEqual(hn, "funcall") || alEqual(hn, "apply")) &&
		pairp(args) &&
		(xaRstlShadowedP(hn, rmap) == nil) &&
		(xaRstlCalleeK(alHead(args), rmap) >= 0) &&
		(alEqual(hn, "funcall") || pairp(alTail(args)))) {
		return xaRstlCallee(
			alHead(args),
			rmap,
			alCons([]any{
				8,
				alTail(args),
				rmap,
				xaRstlCalleeK(alHead(args), rmap),
				alEqual(hn, "apply"),
				alHead(args),
			}, kstk),
		)
	} else {
		k := xaRstlK(xaRstlGet(hn, rmap))
		if (k < 0) {
			return xaRstlList(args, rmap, alCons([]any{1, []any{hd}}, kstk))
		} else {
			return xaRstlList(args, rmap, alCons([]any{3, alCons("d", hd), k, nil, rmap}, kstk))
		}
	}
}

// Continuation handler rebuilding each rewritten form and packing the variadic call sites.
func xaRstlCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (pairp(todo) == nil) {
				return xaRstlCont(reverse(ndone), rem)
			} else {
				return xaRstlExpr(alHead(todo), nth(3, fr), alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem))
			}
		} else if alEqual(kind, 1) {
			return xaRstlCont(xaAppendFast(nth(1, fr), val), rem)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			bvar := nth(8, fr)
			ndone := alCons([]any{bvar, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			star := nth(7, fr)
			nbodyMap := xaRstlBindVar(bvar, nth(9, fr), nth(6, fr))
			ninitMap := func() any { if alTruthy(star) { return nbodyMap }; return nth(5, fr) }()
			if (pairp(btodo) == nil) {
				return xaRstlList(body, nbodyMap, alCons([]any{1, []any{hd, reverse(ndone)}}, rem))
			} else {
				return xaRstlInit(
					nth(1, alHead(btodo)),
					ninitMap,
					alCons([]any{
						2,
						hd,
						ndone,
						alTail(btodo),
						body,
						ninitMap,
						nbodyMap,
						star,
						alHead(alHead(btodo)),
						xaRstlInitRidx(nth(1, alHead(btodo))),
					}, rem),
				)
			}
		} else if alEqual(kind, 3) {
			return xaRstlCont(
				func() any { if (nth(3, fr) == nil) { return xaRstlMkCall(nth(1, fr), val, nth(2, fr)) }; return xaRstlMkApply(nth(1, fr), val, nth(2, fr), nth(4, fr)) }(),
				rem,
			)
		} else if alEqual(kind, 4) {
			return xaRstlCaseCls([]any{nth(1, fr), val}, nil, nth(2, fr), nth(3, fr), rem)
		} else if alEqual(kind, 5) {
			return xaRstlCaseCls(
				nth(1, fr),
				alCons(alCons(nth(5, fr), val), nth(2, fr)),
				nth(3, fr),
				nth(4, fr),
				rem,
			)
		} else if alEqual(kind, 6) {
			return xaRstlList(
				nth(3, fr),
				xaRstlMaskBinders(nth(2, fr), nth(4, fr)),
				alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem),
			)
		} else if alEqual(kind, 7) {
			return xaRstlCondCls(nth(1, fr), alCons(val, nth(2, fr)), nth(3, fr), nth(4, fr), rem)
		} else if alEqual(kind, 8) {
			return xaRstlList(
				nth(1, fr),
				nth(2, fr),
				alCons([]any{3, xaRstlCalleeShape(nth(5, fr), val, nth(2, fr)), nth(3, fr), nth(4, fr), nth(2, fr)}, rem),
			)
		} else {
			return xaRstlCont(xaAppendFast(nth(1, fr), alCons(val, nth(2, fr))), rem)
		}
	}
}

// Rewrites one top-level expression or function body form list.
func xaRstlBody(body any, rmap any) any {
	return xaRstlList(body, rmap, nil)
}

// Collects variadic functions as rest-map entries keyed by function name, reading the fixed-parameter
// counts `xa-scan-record-rest` (own definitions) and `xa-xif-apply-sig-if` (imported sibling signatures)
// stored under `" ?rest:<name>"`. A name already in `acc` that carries no entry is masked, so a local
// non-variadic definition shadows a same-named imported variadic one instead of packing its call sites.
func xaRstlCollect(names any, st0 any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		rhit := xaSbGet(alCat(" ?rest:", fn), st0)
		return xaRstlCollect(
			alTail(names),
			st0,
			func() any {
				if (!(rhit == nil)) {
					return xaSbPut(fn, alCons(alTail(rhit), nil), acc)
				} else if (xaRstlGet(fn, acc) == nil) {
					return acc
				} else {
					return xaRstlMask(fn, acc)
				}
			}(),
		)
	}
}

// Cheap structural pre-check for a `&rest` marker anywhere in code, so a module with no variadic function
// and no `&rest` lambda skips the rewrite entirely. `quote` and `#(...)` data are skipped: a datum is never a
// parameter list, and `quote` / `__xa_vec_lit` are rejected as binder names, so no parameter list starts
// with them. A `quasiquote` template is not data (its unquoted operands are code), so `xa-rstl-has-rest-qq`
// searches it whole. Atoms are tested in place by the spine walker below (the inline `eq` is
// `xa-rest-marker-p`), so the scan allocates one stack cell per nested list rather than two per cons.
func xaRstlHasRestLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if (pairp(e) == nil) {
			if alEq(e, alSym("&rest")) {
				return true
			} else {
				return xaRstlHasRestLoop(alTail(stk))
			}
		} else if alTruthy(xaRstlDatumFormP(e)) {
			return xaRstlHasRestLoop(alTail(stk))
		} else if alEq(alHead(e), alSym("quasiquote")) {
			return xaRstlHasRestQq(alTail(e), nil, alTail(stk))
		} else if (alEq(alHead(e), alSym("case")) && pairp(alTail(e))) {
			return xaRstlHasRestCase(alTail(alTail(e)), alCons(alHead(alTail(e)), alTail(stk)))
		} else {
			return xaRstlHasRestSpine(e, alTail(stk))
		}
	}
}

// Searches an unexpanded `quasiquote` template for `xa-rstl-has-rest-loop`, then resumes its stack `stk`.
// The pre-check of `xa-air-rest-apply-plp-p` runs before quasiquote expansion, and a `,`/`,@` operand is code
// even inside a `quote` or `#(...)` sub-template (`` `#(,x) `` and `` `(quote ,x) `` both evaluate `x`), so
// nothing in the template is skipped as a datum: every atom is tested, and nested lists and raw vectors wait on
// the template's own worklist `qs`. A `&rest` symbol that is only template data is a harmless false positive.
func xaRstlHasRestQq(e any, qs any, stk any) any {
	if pairp(e) {
		a := alHead(e)
		if (pairp(a) || vecp(a)) {
			return xaRstlHasRestQq(alTail(e), alCons(a, qs), stk)
		} else if alEq(a, alSym("&rest")) {
			return true
		} else {
			return xaRstlHasRestQq(alTail(e), qs, stk)
		}
	} else if vecp(e) {
		return xaRstlHasRestQq(xaQqVecToList(e, (alLen(e) - 1), nil), qs, stk)
	} else if alEq(e, alSym("&rest")) {
		return true
	} else if pairp(qs) {
		return xaRstlHasRestQq(alHead(qs), alTail(qs), stk)
	} else {
		return xaRstlHasRestLoop(stk)
	}
}

// Walks the clauses of a `case` form for `xa-rstl-has-rest-loop`, mirroring `xa-rstl-case-cls`: a clause head
// is a datum, possibly the symbol `quote` (a clause written `'(...)` matches the symbol `quote`), so only that
// head is skipped and every body form is pushed as code instead of the clause being skipped as a quoted list.
func xaRstlHasRestCase(cls any, stk any) any {
	if (pairp(cls) == nil) {
		if alEq(cls, alSym("&rest")) {
			return true
		} else {
			return xaRstlHasRestLoop(stk)
		}
	} else if pairp(alHead(cls)) {
		return xaRstlHasRestCase(alTail(cls), xaRstlPushForms(alTail(alHead(cls)), stk))
	} else if alEq(alHead(cls), alSym("&rest")) {
		return true
	} else {
		return xaRstlHasRestCase(alTail(cls), stk)
	}
}

// Pushes every form of a body list (and a dotted tail atom) onto the `xa-rstl-has-rest-loop` stack.
func xaRstlPushForms(xs any, stk any) any {
	if pairp(xs) {
		return xaRstlPushForms(alTail(xs), alCons(alHead(xs), stk))
	} else if (xs == nil) {
		return stk
	} else {
		return alCons(xs, stk)
	}
}

// Walks one list spine for `xa-rstl-has-rest-loop`: an atom element or dotted tail is tested on the spot and
// every nested list is pushed for the outer loop.
func xaRstlHasRestSpine(e any, stk any) any {
	if pairp(e) {
		a := alHead(e)
		if pairp(a) {
			return xaRstlHasRestSpine(alTail(e), alCons(a, stk))
		} else if alEq(a, alSym("&rest")) {
			return true
		} else {
			return xaRstlHasRestSpine(alTail(e), stk)
		}
	} else if alEq(e, alSym("&rest")) {
		return true
	} else {
		return xaRstlHasRestLoop(stk)
	}
}

// True for a `(quote ...)` or `(__xa_vec_lit ...)` literal, whose contents are data rather than code.
func xaRstlDatumFormP(e any) any {
	h := alHead(e)
	return (alEq(h, alSym("quote")) || alEq(h, alSym("__xa_vec_lit")))
}

// True when any function body or top-level form still contains a `&rest` lambda.
func xaRstlAnyLamRestP(names any, funs any, tops any) any {
	if alTruthy(xaRstlHasRestLoop(tops)) {
		return true
	} else if (names == nil) {
		return nil
	} else {
		frec := xaSbGetVal(alHead(names), funs)
		if ((!(frec == nil)) && alTruthy(xaRstlHasRestLoop(nth(3, frec)))) {
			return true
		} else {
			return xaRstlAnyLamRestP(alTail(names), funs, tops)
		}
	}
}

// Lowers one function record: compiled parameters lose the `&rest` marker, the recorded arity becomes
// `fixed + 1`, and the body's variadic call sites pack their extra arguments.
func xaRstlFnLoop(names any, funs any, rmap any) any {
	if (names == nil) {
		return funs
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if (frec == nil) {
			return xaRstlFnLoop(alTail(names), funs, rmap)
		} else {
			ps := xaRstlStripParams(nth(2, frec))
			nbody := xaRstlBody(nth(3, frec), xaRstlMaskBinders(nth(2, frec), rmap))
			nrec := []any{nth(0, frec), xaListLen(ps), ps, nbody}
			return xaRstlFnLoop(alTail(names), xaSbPut(fn, nrec, funs), rmap)
		}
	}
}

// Masks one builtin name the module redefines as a function or global (a variadic user definition keeps its
// own rest-map entry).
func xaRstlMaskUserName(nm any, funs any, globs any, rmap any) any {
	if ((alTruthy(xaSbHasP(nm, funs)) || alTruthy(xaSbHasP(nm, globs))) &&
		(xaRstlGet(nm, rmap) == nil)) {
		return xaRstlMask(nm, rmap)
	} else {
		return rmap
	}
}

// Rest map the rewrite runs with: a module function or global named `list`, `apply` or `funcall` shadows
// the builtin, so the name is masked. `xa-rstl-tail-proper-p` then stops taking a `(list ...)` tail of
// `apply` as a proven proper list, and a call through a user `apply`/`funcall` is an ordinary call.
func xaRstlMaskUserBuiltins(funs any, globs any, rmap any) any {
	return xaRstlMaskUserName(
		"funcall",
		funs,
		globs,
		xaRstlMaskUserName("apply", funs, globs, xaRstlMaskUserName("list", funs, globs, rmap)),
	)
}

// Lowers every `&rest` function, lambda and call site of a scanned module to fixed arity, leaving the
// module unchanged when it declares no variadic function, imports none, and contains no `&rest` lambda.
// Imported variadic siblings (` ?rest_ext`, filled from their XIF1 stubs) are collected first so a
// cross-unit call packs exactly like a same-file one; the module's own definitions override them. The
// pass runs once per module: `" ?rest_lowered"` records that its variadic call sites are packed, so the
// safety-net call in `xa-air-l-scan-cmod` never packs a second rest list around the first, and the soft
// `" ?rest_none"` (which `xa-typ-st-has-only-ho-p` ignores, so no typing decision changes) records that the
// scan found nothing, so that call does not rescan the module either.
func xaRstlLowerCmod(cmod any) any {
	tt := xaCmodTyptbl(cmod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if (alTruthy(xaSbHasP(" ?rest_lowered", st0)) || alTruthy(xaSbHasP(" ?rest_none", st0))) {
		return cmod
	} else {
		names := xaCmodXcmfunord(cmod)
		funs := xaCmodXcmfuns(cmod)
		tops := xaCmodXcmtops(cmod)
		rmap := func() any { if alTruthy(xaRestAnyP(st0)) { return xaRstlCollect(names, st0, xaRstlCollect(xaSbGetVal(" ?rest_ext", st0), st0, nil)) }; return nil }()
		if ((!(rmap == nil)) || alTruthy(xaRstlAnyLamRestP(names, funs, tops))) {
			rmap1 := xaRstlMaskUserBuiltins(funs, xaCmodXcmglobs(cmod), rmap)
			return xaCmodUpd(
				xaCmodSetTyptbl(cmod, []any{ft, xaSbPut(" ?rest_lowered", true, st0)}),
				_funs,
				xaRstlFnLoop(names, funs, rmap1),
				_tops,
				xaRstlBody(tops, rmap1),
			)
		} else if (st0 == nil) {
			return cmod
		} else {
			return xaCmodSetTyptbl(cmod, []any{ft, xaSbPut(" ?rest_none", true, st0)})
		}
	}
}

// Splits a `(trait ...)` form's arguments for `xa-check-internal-loop`: validates the header, `:super` clauses
// and body-less method headers with `xa-chk-decl-loop`, while pushing default `(def ...)` / `(defun ...)`
// members onto `rem` as top-level forms so quoted literals (`'ok`) and expressions in their bodies are checked
// as code rather than rejected as declaration binders.
func xaChkTraitArgs(args any, rem any) any {
	if (pairp(args) == nil) {
		return rem
	} else {
		it := alHead(args)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			alTruthy(func() any {
				h := stringDowncase(alStr(alHead(it)))
				return (alEqual(h, "def") || alEqual(h, "defun"))
			}())) {
			return xaChkTraitArgs(alTail(args), alCons(alCons(it, true), rem))
		} else {
			_dok := xaChkDeclLoop([]any{it})
			return xaChkTraitArgs(alTail(args), rem)
		}
	}
}

// Counts the `!`-prefixed effect parameters of one declaration's type-parameter list.
func xaGtypEvNeff(tps any, n any) any {
	if (pairp(tps) == nil) {
		return n
	} else {
		return xaGtypEvNeff(
			alTail(tps),
			func() any { if (stringp(alHead(tps)) && (alLen(alHead(tps)) > 1) && (alAt(alHead(tps), 0) == 33)) { return (n + 1) }; return n }(),
		)
	}
}

// Total effect parameters across every variance declaration: each changing fixpoint pass demotes at least one of
// them, so this count plus one bounds `xa-gtyp-ev-fix` without ever truncating a converging iteration.
func xaGtypEvNparams(decls any, n any) any {
	if (decls == nil) {
		return n
	} else {
		return xaGtypEvNparams(alTail(decls), xaGtypEvNeff(nth(1, alHead(decls)), n))
	}
}

// Folds one normalized operand base into the exactness class of an arithmetic or comparison call: `exact` while
// every known operand is `i64`/`int`, `f64` while every one is `f64`, nil while none is known, and `bad` on a
// `num` operand or an exact-with-float mix, both of which the runtime, `alien-verify` and Lean 4 reject.
func xaNumExactJoin(acc any, t0 any) any {
	if alEq(acc, alSym("bad")) {
		return alSym("bad")
	} else if alEqual(t0, "num") {
		return alSym("bad")
	} else if (alEqual(t0, "i64") || alEqual(t0, "int")) {
		if ((acc == nil) || alEq(acc, alSym("exact"))) {
			return alSym("exact")
		} else {
			return alSym("bad")
		}
	} else if alEqual(t0, "f64") {
		if ((acc == nil) || alEq(acc, alSym("f64"))) {
			return alSym("f64")
		} else {
			return alSym("bad")
		}
	} else {
		return acc
	}
}

// The one diagnostic both passes raise when an arithmetic or comparison call mixes exactness.
func xaNumExactErr(fname any, hn any) any {
	panic(alCat("Type error in ", alCat(fname, alCat(": operands of ", alCat(hn, " must be all exact integers or all f64")))))
}

// Exactness class of a generic-pass builtin call's already-inferred argument types.
func xaGtypNumFold(args any, subst any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		return xaGtypNumFold(alTail(args), subst, xaNumExactJoin(acc, xaGtypDeref(alHead(args), subst)))
	}
}

// Argument gate of the generic arithmetic and comparison builtins: the exactness rule, then the known-non-numeric
// check (`=` keeps its gradual argument contract and is held only to exactness).
func xaGtypChkNumOps(hn any, args any, state any, dyn any) any {
	_x := func() any { if alEq(xaGtypNumFold(args, alHead(dyn), nil), alSym("bad")) { return xaNumExactErr(alVecRef(state, 0), hn) }; return true }()
	if alEqual(hn, "=") {
		return dyn
	} else {
		return xaGtypChkNumArgs(hn, args, state, dyn)
	}
}

// Exactness class of a Pass A builtin call's operands, read through the generic checker's base normalization.
func xaTypNumFold(args any, env any, state any, acc any) any {
	if (pairp(args) == nil) {
		return acc
	} else {
		return xaTypNumFold(
			alTail(args),
			env,
			state,
			xaNumExactJoin(acc, xaGtypNormBase(xaTypInferVal(alHead(args), env, state))),
		)
	}
}

// Expected argument type at position `idx` of a builtin call, gated by the all-operand exactness rule of the
// arithmetic and comparison builtins: at position 0 a `num` operand or an exact-with-float mix is rejected
// before any single position is checked, because the runtime traps on both.
func xaTypBiArgk(hn any, argc any, args any, idx any, env any, state any) any {
	_x := func() any {
		if (alEqual(idx, 0) &&
			alTruthy(xaStrIn(hn, "+", "-", "*", "/", "<", "<=", ">", ">=", "=")) &&
			alEq(xaTypNumFold(args, env, state, nil), alSym("bad"))) {
			return xaNumExactErr(alHead(state), hn)
		} else {
			return true
		}
	}()
	return xaTypBuiltinArgType(hn, argc, idx)
}

// Lowercase names of a symbol list, dropping every element that is not a symbol.
func xaTrLows(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		return xaTrLows(
			alTail(xs),
			func() any { if symbolp(alHead(xs)) { return alCons(stringDowncase(alStr(alHead(xs))), acc) }; return acc }(),
		)
	}
}

// Constraint slot of a blanket-impl coherence record: one `("<tparam>" "<trait>" ...)` entry per constrained type
// parameter, the shape `xal-xif-impl-constraints-p` validates (an unconstrained parameter contributes none).
func xaTrBimplCons(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		e := func() any { if (pairp(alHead(xs)) && alTruthy(xaProperListP(alHead(xs)))) { return xaTrLows(alHead(xs), nil) }; return nil }()
		return xaTrBimplCons(
			alTail(xs),
			func() any { if (xaListLen(e) >= 2) { return alCons(e, acc) }; return acc }(),
		)
	}
}

// Validates the optional constraint slot of a seeded `__xa_impl_meta` record, mirroring
// `xal-xif-impl-constraints-p` in `tools/xa_xao_linker.aln` so both ends accept the same records.
func xaTrValidImplConsP(cs any) any {
	if (cs == nil) {
		return true
	} else if (pairp(cs) == nil) {
		return nil
	} else if (pairp(alHead(cs)) &&
		alTruthy(xaProperListP(alHead(cs))) &&
		(xaListLen(alHead(cs)) >= 2) &&
		alTruthy(xaTrValidSupersP(alHead(cs)))) {
		return xaTrValidImplConsP(alTail(cs))
	} else {
		return nil
	}
}

