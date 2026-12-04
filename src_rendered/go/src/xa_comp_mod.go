// [Alien pure view (go) | 950 fns, 0 structs | 142 effectful]
// effects: sys-exec=2, xa-jit-call=2, io=8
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
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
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

// List of strings used across compiler-driver symbol, export, and path tables.
type XaCompStrList = []string

// Pair of strings used for compiler-driver name/label mappings.
type XaCompStrPair = struct{ Head string; Tail string }

// Map from string labels or symbols to 64-bit offsets or indices.
type XaCompU64Map = map[string]int64

// Generic association list mapping keys of type `k` to values of type `v`.
type XaCompAlist[K any, V any] = []struct{ Head K; Tail V }

// String-keyed association list alias for compiler-driver tables.
type XaCompStrAlist[V any] = []struct{ Head string; Tail V }

// Fixnum-keyed association list alias for compiler-driver tables.
type XaCompFxAlist[V any] = []struct{ Head int64; Tail V }

// Checked unary predicate function type used by compiler-driver filters.
type XaCompPred[A any] = func(A) bool

// Assign function parameters to available GPRs or frame spill slots (always spilling boxed parameters).
func xaAssignParams(params any, regs any, boxed any, slot any, env any, locs any) any {
	if (params == nil) {
		return []any{env, reverse(locs), slot, regs}
	} else {
		pname := alStr(alHead(params))
		isbox := ((xaAvlGet(pname, boxed) == nil) == nil)
		if ((isbox == nil) && ((regs == nil) == nil)) {
			return xaAssignParamReg(pname, alHead(regs), alTail(params), alTail(regs), boxed, slot, env, locs)
		} else {
			boxflag := 0
			if alTruthy(isbox) {
				return xaAssignParamSlot(pname, 1, alTail(params), regs, boxed, slot, env, locs)
			} else {
				return xaAssignParamSlot(pname, 0, alTail(params), regs, boxed, slot, env, locs)
			}
		}
	}
}

// Bind one parameter to a GPR location (`kind 0`) and recurse on the remaining parameters.
func xaAssignParamReg(pname any, reg any, rem any, rregs any, boxed any, slot any, env any, locs any) any {
	loc := []any{0, reg, 0}
	nenv := alCons(alCons(pname, loc), env)
	return xaAssignParams(rem, rregs, boxed, slot, nenv, alCons(loc, locs))
}

// Bind one parameter to a stack frame slot (`kind 1`, recording its boxed flag) and advance the slot counter.
func xaAssignParamSlot(pname any, bflag any, rem any, regs any, boxed any, slot any, env any, locs any) any {
	loc := []any{1, slot, bflag}
	nenv := alCons(alCons(pname, loc), env)
	return xaAssignParams(rem, regs, boxed, (slot + 1), nenv, alCons(loc, locs))
}

// Populate a lambda's initial lexical environment with closure-captured free-variable slots (`kind 2`).
func xaAddFvarEnv(fspecs any, idx any, env any) any {
	if (fspecs == nil) {
		return env
	} else {
		sp := alHead(fspecs)
		nm := alHead(sp)
		box := alTail(sp)
		loc := []any{2, idx, box}
		return xaAddFvarEnv(alTail(fspecs), (idx + 1), alCons(alCons(nm, loc), env))
	}
}

// Emit a 3-bit low-tag runtime type check on `reg`, jumping to `rt_err_type` on mismatch.
func xaEmitTgTag(reg any, scr any, tag any, acc any) any {
	return xaAsm(acc, leaRm(scr, reg, (0 - tag)), testRi(scr, 7), jcc("ne", "rt_err_type"))
}

// Emit a tag-5 heap object + header subtag type check on `reg`, jumping to `rt_err_type` on mismatch.
func xaEmitTgBoxSub(reg any, scr any, sub any, acc any) any {
	return xaAsm(
		acc,
		xaEmitTgTag(reg, scr, 5),
		movRm(scr, reg, -5),
		andRi(scr, 248),
		cmpRi(scr, sub),
		jcc("ne", "rt_err_type"),
	)
}

// Map a `struct:<name>` type string to its runtime tag symbol name (`__struct_<name>`).
func xaStructTagSymName(pt any) any {
	low := stringDowncase(pt)
	if ((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "struct:")) {
		return alCat("__struct_", alSub(low, 7, alLen(low)))
	} else {
		return alCat("__struct_", low)
	}
}

// Emit a struct-tag symbol pointer comparison at `off` against the interned `__struct_*` global slot.
func xaEmitTgStructTag(reg any, scr any, scr2 any, off any, pt any, mod any, acc any) any {
	symnm := xaStructTagSymName(pt)
	hit := xaSbGet(symnm, xaCmodXcmsyms(mod))
	if (hit == nil) {
		return acc
	} else {
		slbl := xaObjSym("xsym_", alTail(hit), mod)
		return xaAsm(
			acc,
			movRm(scr, reg, off),
			movRrip(scr2, slbl),
			cmpRr(scr, scr2),
			jcc("ne", "rt_err_type"),
		)
	}
}

// Emit a runtime type guard for persistent vectors (`vec` subtag 104, length 5, slot 0 == `'__pvec`) that also
// enforces the `xa-pvec-ok-p` invariants (N-10): a forged pvec never passes a `(pvec T)` parameter/return guard.
func xaEmitTgPvec(reg any, scr any, scr2 any, lok any, mod any, acc any) any {
	hit := func() any { if (mod == nil) { return nil }; return xaSbGet("__pvec", xaCmodXcmsyms(mod)) }()
	b1 := xaAsm(
		acc,
		xaEmitTgBoxSub(reg, scr, 104),
		movRm(scr, reg, 3),
		cmpRi(scr, 5),
		jcc("ne", "rt_err_type"),
	)
	b2 := func() any {
		if (!(hit == nil)) {
			slbl := xaObjSym("xsym_", alTail(hit), mod)
			return xaAsm(b1, movRm(scr, reg, 11), movRrip(scr2, slbl), cmpRr(scr, scr2), jcc("ne", "rt_err_type"))
		} else {
			return xaAsm(
				b1,
				movRm(scr, reg, 11),
				leaRm(scr2, scr, -3),
				testRi(scr2, 7),
				jcc("ne", "rt_err_type"),
				movRm(scr, scr, 5),
				movRm(scr2, scr, 6),
				cmpRi(scr2, 6),
				jcc("ne", "rt_err_type"),
				movRm(scr2, scr, 14),
				shlRi(scr2, 16),
				shrRi(scr2, 16),
				movRi(scr, 109287429922655),
				cmpRr(scr2, scr),
				jcc("ne", "rt_err_type"),
			)
		}
	}()
	return xaEmitTgPvecFields(reg, scr, scr2, lok, b2)
}

// Emit a heap vector check (tag 5, vec subtag 104/120/152, like the `vec` guard) on `reg` using scratch `scr`.
func xaEmitTgAnyvec(reg any, scr any, lok any, acc any) any {
	return xaAsm(
		acc,
		xaEmitTgTag(reg, scr, 5),
		movRm(scr, reg, -5),
		andRi(scr, 248),
		cmpRi(scr, 104),
		jcc("e", lok),
		cmpRi(scr, 120),
		jcc("e", lok),
		cmpRi(scr, 152),
		jcc("ne", "rt_err_type"),
		label(lok),
	)
}

// Emit the pvec field checks: `cnt` a non-negative fixnum, `shift` one of 5,10,...,60 (tagged 40..480), `tail` a
// 32-slot vector and `root` nil or a 32-slot vector; any violation jumps to `rt_err_type`. Local labels derive from
// the guard's unique label `lok` (a string or a numeric label id).
func xaEmitTgPvecFields(reg any, scr any, scr2 any, lok any, acc any) any {
	base := alCat(".Lpv", alStr(lok))
	ls := alCat(base, "s")
	lt := alCat(base, "t")
	lr := alCat(base, "r")
	lr1 := alCat(base, "q")
	b1 := xaAsm(
		acc,
		movRm(scr, reg, 19),
		testRi(scr, 7),
		jcc("ne", "rt_err_type"),
		testRr(scr, scr),
		jcc("s", "rt_err_type"),
		movRm(scr, reg, 27),
	)
	b2 := xaEmitTgPvecShiftLoop(scr, 40, ls, b1)
	return xaAsm(
		b2,
		jmp("rt_err_type"),
		label(ls),
		movRm(scr, reg, 43),
		xaEmitTgAnyvec(scr, scr2, lt),
		movRm(scr2, scr, 3),
		cmpRi(scr2, 32),
		jcc("ne", "rt_err_type"),
		movRm(scr, reg, 35),
		cmpRi(scr, 7),
		jcc("e", lr),
		xaEmitTgAnyvec(scr, scr2, lr1),
		movRm(scr2, scr, 3),
		cmpRi(scr2, 32),
		jcc("ne", "rt_err_type"),
		label(lr),
	)
}

// Emit `cmp scr, v; je ls` for every tagged shift value v = 40, 80, ..., 480 (shift 5..60 in steps of 5).
func xaEmitTgPvecShiftLoop(scr any, v any, ls any, acc any) any {
	if (v > 480) {
		return acc
	} else {
		return xaEmitTgPvecShiftLoop(scr, (v + 40), ls, xaAsm(acc, cmpRi(scr, v), jcc("e", ls)))
	}
}

// Emit runtime type guards for raw `f64`/`i64` structs, boxed structs (length + tag symbol), and ADTs (variant tag range).
func xaEmitTgStruct(reg any, scr any, scr2 any, pt any, mod any, acc any) any {
	nf := xaTypStructNf(pt, mod)
	if numberp(nf) {
		if alTruthy(xaRawF64StructP(pt, mod)) {
			return xaAsm(
				acc,
				xaEmitTgBoxSub(reg, scr, 120),
				movRm(scr, reg, -5),
				shrRi(scr, 8),
				cmpRi(scr, (16 + (nf * 8))),
				jcc("ne", "rt_err_type"),
				xaEmitTgStructTag(reg, scr, scr2, 3, pt, mod),
			)
		} else if alTruthy(xaRawI64StructP(pt, mod)) {
			return xaAsm(
				acc,
				xaEmitTgBoxSub(reg, scr, 152),
				movRm(scr, reg, -5),
				shrRi(scr, 8),
				cmpRi(scr, (16 + (nf * 8))),
				jcc("ne", "rt_err_type"),
				xaEmitTgStructTag(reg, scr, scr2, 3, pt, mod),
			)
		} else {
			return xaAsm(
				acc,
				xaEmitTgBoxSub(reg, scr, 104),
				movRm(scr, reg, 3),
				cmpRi(scr, (nf + 1)),
				jcc("ne", "rt_err_type"),
				xaEmitTgStructTag(reg, scr, scr2, 11, pt, mod),
			)
		}
	} else if alTruthy(xaAdtTypeP(pt, mod)) {
		b1 := xaEmitTgBoxSub(reg, scr, 104, acc)
		b2 := xaAsm(b1, movRm(scr, reg, 3))
		b3 := xaAsm(b2, cmpRi(scr, 1))
		b4 := xaAsm(b3, jcc("b", "rt_err_type"))
		drec := xaTypDataRec(pt, mod)
		base := alHead(drec)
		nvars := xaListLen(nth(1, drec))
		return xaAsm(
			b4,
			movRm(scr, reg, 11),
			testRi(scr, 7),
			jcc("ne", "rt_err_type"),
			cmpRi(scr, (base * 8)),
			jcc("l", "rt_err_type"),
			cmpRi(scr, ((base + nvars) * 8)),
			jcc("ge", "rt_err_type"),
		)
	} else {
		return acc
	}
}

// Parameter guard of a raw all-i64 struct constructor / -with- updater: the value must be a fixnum or a bignum that fits
// in 64 bits. A non-integer raises the same "Type error: expected i64, got <type>" as every other typed i64 field
// (rt_err_i64_r<reg>); a bignum outside the 64-bit range raises one "i64 overflow" message from every entry point.
func xaEmitRawI64Guard(reg any, scr any, scr2 any, lok any, acc any) any {
	errn := alCat("rt_err_i64_r", alStr(reg))
	lneg := alCat(lok, "n")
	return xaAsm(
		acc,
		testRi(reg, 7),
		jcc("e", lok),
		leaRm(scr, reg, -6),
		testRi(scr, 7),
		jcc("ne", errn),
		movRm(scr, reg, 10),
		cmpRi(scr, 2),
		jcc("a", "rt_err_i64raw_ovf"),
		jcc("b", lok),
		movRm(scr, reg, 18),
		movRm(scr2, reg, 2),
		cmpRi(scr2, 0),
		jcc("l", lneg),
		testRr(scr, scr),
		jcc("s", "rt_err_i64raw_ovf"),
		jmp(lok),
		label(lneg),
		movRi(scr2, -9223372036854775808),
		cmpRr(scr, scr2),
		jcc("a", "rt_err_i64raw_ovf"),
		label(lok),
	)
}

// Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
func xaTgParseUintLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaTgParseUintLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
func xaTgParseUint(s any) any {
	if (stringp(s) && (alLen(s) > 0)) {
		return xaTgParseUintLoop(s, 0, alLen(s), 0)
	} else {
		return nil
	}
}

// Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
func xaTgStripOptPfx(s any) any {
	if (stringp(s) && (alLen(s) >= 5) && alEqual(alSub(s, 0, 4), "opt:")) {
		return xaTgStripOptPfx(alSub(s, 4, alLen(s)))
	} else {
		return s
	}
}

// Non-optional runtime type guard emitter for fixnums, raw i64s, primitives, futures, tuples, vectors, structs, and ADTs.
func xaEmitTypeGuardNonopt(pt any, reg any, scr any, scr2 any, lok any, allowbig any, mod any, acc any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return acc
	} else if alEqual(pt, 1) {
		if alTruthy(allowbig) {
			return xaEmitRawI64Guard(reg, scr, scr2, lok, acc)
		} else {
			b1 := xaAsm(acc, testRi(reg, 7))
			return xaAsm(b1, jcc("ne", alCat("rt_err_i64_r", alStr(reg))))
		}
	} else if alEqual(pt, "f64") {
		return xaEmitTgBoxSub(reg, scr, 216, acc)
	} else if alEqual(pt, "str") {
		return xaEmitTgTag(reg, scr, 2, acc)
	} else if alEqual(pt, "sym") {
		return xaEmitTgTag(reg, scr, 3, acc)
	} else if alEqual(pt, "pair") {
		return xaEmitTgTag(reg, scr, 1, acc)
	} else if alEqual(pt, "fn") {
		return xaEmitTgTag(reg, scr, 4, acc)
	} else if alEqual(pt, "list") {
		return xaAsm(acc, cmpRi(reg, 7), jcc("e", lok), xaEmitTgTag(reg, scr, 1), label(lok))
	} else if alEqual(pt, "f64-vec") {
		return xaEmitTgBoxSub(reg, scr, 56, acc)
	} else if alEqual(pt, "i64-vec") {
		return xaEmitTgBoxSub(reg, scr, 136, acc)
	} else if alEqual(pt, "f32-vec") {
		return xaEmitTgBoxSub(reg, scr, 88, acc)
	} else if alEqual(pt, "i32-vec") {
		return xaEmitTgBoxSub(reg, scr, 184, acc)
	} else if alEqual(pt, "u8-vec") {
		return xaEmitTgBoxSub(reg, scr, 248, acc)
	} else if alEqual(pt, "map") {
		return xaEmitTgBoxSub(reg, scr, 168, acc)
	} else if alEqual(pt, "slice") {
		return xaEmitTgBoxSub(reg, scr, 200, acc)
	} else if alEqual(pt, "pid") {
		return xaEmitTgBoxSub(reg, scr, 72, acc)
	} else if alEqual(pt, "future") {
		return xaEmitTgBoxSub(reg, scr, 176, acc)
	} else if alEqual(pt, "vec") {
		return xaAsm(
			acc,
			xaEmitTgTag(reg, scr, 5),
			movRm(scr, reg, -5),
			andRi(scr, 248),
			cmpRi(scr, 104),
			jcc("e", lok),
			cmpRi(scr, 120),
			jcc("e", lok),
			cmpRi(scr, 152),
			jcc("ne", "rt_err_type"),
			label(lok),
		)
	} else if alEqual(pt, "pvec") {
		return xaEmitTgPvec(reg, scr, scr2, lok, mod, acc)
	} else if (stringp(pt) && (alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "tup:")) {
		n := xaTgParseUint(alSub(pt, 4, alLen(pt)))
		if (n == nil) {
			return acc
		} else {
			return xaAsm(
				acc,
				xaEmitTgBoxSub(reg, scr, 104),
				movRm(scr, reg, 3),
				cmpRi(scr, n),
				jcc("ne", "rt_err_type"),
			)
		}
	} else if stringp(pt) {
		return xaEmitTgStruct(reg, scr, scr2, pt, mod, acc)
	} else {
		return acc
	}
}

// Core emitter for declared parameter/return runtime type guards across fixnums, raw i64s, primitives, futures, tuples, optionals, vectors, structs, and ADTs.
func xaEmitTypeGuardCore(pt any, reg any, scr any, scr2 any, lok any, allowbig any, mod any, acc any) any {
	if (stringp(pt) && (alLen(pt) >= 5) && alEqual(alSub(pt, 0, 4), "opt:")) {
		inner := xaTgStripOptPfx(pt)
		if (alEqual(inner, "") || alEqual(inner, "any") || alEqual(inner, "bool")) {
			return acc
		} else {
			innerPt := func() any { if alEqual(inner, "i64") { return 1 }; return inner }()
			innerLok := func() any { if stringp(lok) { return alCat(lok, "o") }; return alWrap((lok + 536870912)) }()
			b1 := xaAsm(acc, cmpRi(reg, 7), jcc("e", lok))
			b2 := xaEmitTypeGuardNonopt(innerPt, reg, scr, scr2, innerLok, nil, mod, b1)
			return xaAsm(b2, label(lok))
		}
	} else {
		return xaEmitTypeGuardNonopt(pt, reg, scr, scr2, lok, allowbig, mod, acc)
	}
}

// Emit a labeled runtime type guard for a single function parameter at entry, choosing non-clobbering scratch registers.
func xaEmitParamTypeGuard(pt any, reg any, idx any, flbl any, allowbig any, mod any, acc any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return acc
	} else {
		scr := func() any { if alEqual(reg, 0) { return 11 }; return 0 }()
		scr2 := func() any { if alEqual(reg, 0) { return 7 }; return 11 }()
		lok := xaCat3(flbl, "_tg", alStr(idx))
		return xaEmitTypeGuardCore(pt, reg, scr, scr2, lok, allowbig, mod, acc)
	}
}

// Detect whether a call-free `-O2` self-TCO function allocates parameters into caller-saved `r8`/`r9`/`r11` (and not leaf `r10`).
func xaParlocsHasExtNonleafP(parlocs any, hasext any, has10 any) any {
	if (parlocs == nil) {
		return alAnd(hasext, func() any { return (has10 == nil) })
	} else {
		loc := alHead(parlocs)
		if alEqual(alHead(loc), 0) {
			r := nth(1, loc)
			nh10 := alOr(has10, func() any { return alEqual(r, 10) })
			nhext := alOr(hasext, func() any { return (alEqual(r, 8) || alEqual(r, 9) || alEqual(r, 11)) })
			return xaParlocsHasExtNonleafP(alTail(parlocs), nhext, nh10)
		} else {
			return xaParlocsHasExtNonleafP(alTail(parlocs), hasext, has10)
		}
	}
}

// Run all parameter entry type guards on System V argument registers before moving arguments into their home locations.
func xaEmitParamGuardsPass(ptypes any, idx any, flbl any, allowbig any, mod any, acc any, arity any) any {
	if (idx >= arity) {
		return acc
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		reg := xaArgReg(idx)
		b1 := xaEmitParamTypeGuard(pt, reg, idx, flbl, allowbig, mod, acc)
		return xaEmitParamGuardsPass(rpt, (idx + 1), flbl, allowbig, mod, b1, arity)
	}
}

// Map parameter index to its staged source register (`r10` for arg 4, `rax` for arg 5) when `r8`/`r9` are used as parameter homes.
func xaCfSrcReg(idx any) any {
	if alEqual(idx, 4) {
		return 10
	} else if alEqual(idx, 5) {
		return 0
	} else {
		return xaArgReg(idx)
	}
}

// Move staged arguments into their call-free extended parameter homes after preserving `r8`/`r9`.
func xaEmitParamStoresCf(parlocs any, idx any, acc any) any {
	if (parlocs == nil) {
		return acc
	} else {
		b1 := xaEmitStoreLocAcc(alHead(parlocs), xaCfSrcReg(idx), acc)
		return xaEmitParamStoresCf(alTail(parlocs), (idx + 1), b1)
	}
}

// Emit function-entry parameter type guards and stores from System V regs (0..5) and thread-local extra-arg slots (`gs:[512+]`).
func xaEmitParamEntryTyped(parlocs any, ptypes any, idx any, flbl any, allowbig any, mod any, acc any) any {
	if (alEqual(idx, 0) &&
		(xaListLen(parlocs) <= 6) &&
		alTruthy(xaParlocsHasExtNonleafP(parlocs, nil, nil))) {
		arity := xaListLen(parlocs)
		b1 := xaEmitParamGuardsPass(ptypes, 0, flbl, allowbig, mod, acc, arity)
		b2 := func() any { if (arity >= 5) { return xaAsm(b1, movRr(10, 8)) }; return b1 }()
		b3 := func() any { if (arity >= 6) { return xaAsm(b2, movRr(0, 9)) }; return b2 }()
		return xaEmitParamStoresCf(parlocs, 0, b3)
	} else if (parlocs == nil) {
		return acc
	} else {
		loc := alHead(parlocs)
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if (idx < 6) {
			reg := xaArgReg(idx)
			__th_1 := acc
			__th_2 := xaEmitParamTypeGuard(pt, reg, idx, flbl, allowbig, mod, __th_1)
			__th_3 := xaEmitStoreLocAcc(loc, reg, __th_2)
			return xaEmitParamEntryTyped(alTail(parlocs), rpt, (idx + 1), flbl, allowbig, mod, __th_3)
		} else {
			xidx := (idx - 6)
			if (xidx >= 1024) {
				panic("Too many function parameters (max 1030)")
			} else {
				x8 := (xidx * 8)
				xoff := (512 + x8)
				return xaAsm(
					acc,
					movRgs(11, 0),
					movRm(0, 11, xoff),
					xaEmitParamTypeGuard(pt, 0, idx, flbl, allowbig, mod),
					xaEmitStoreLocAcc(loc, 0),
					xaEmitParamEntryTyped(alTail(parlocs), rpt, (idx + 1), flbl, allowbig, mod),
				)
			}
		}
	}
}

// Emit unchecked function-entry parameter stores (used by `$u` unchecked entries after guards already ran).
func xaEmitParamEntry(parlocs any, idx any, acc any) any {
	return xaEmitParamEntryTyped(parlocs, nil, idx, "", nil, nil, acc)
}

// Append a single parameter-entry move into a GPR, unboxed XMM (`movsd [reg+3]`), `rsp`-relative slot, or `rbp` frame slot.
func xaEmitStoreLocAcc(loc any, reg any, acc any) any {
	kind := alHead(loc)
	idx := nth(1, loc)
	if alEqual(kind, 0) {
		return xaAsm(acc, movRr(idx, reg))
	} else if alEqual(kind, 3) {
		return alCons([]any{95, idx, reg, 3}, acc)
	} else if alEqual(kind, 4) {
		return xaAsm(acc, movMr(4, (idx * 8), reg))
	} else {
		return xaAsm(acc, movMr(5, xaSlotOff(idx), reg))
	}
}

// Clear the thread-local extra-argument count (`gs:[200]`) after copying arguments beyond index 5.
func xaEmitResetExtra(arity any, acc any) any {
	if (arity <= 6) {
		return acc
	} else {
		buf := xaAsm(acc, movRi(0, 0))
		return xaAsm(buf, movGsr(200, 0))
	}
}

// Look up a function's original uninstrumented body in the module table (used when `--trace` wraps the compiled body).
func xaOrigFnBody(fname any, body any, mod any) any {
	if alEqual(alLen(fname), 0) {
		return body
	} else {
		fhit := xaSbGet(fname, xaCmodXcmfuns(mod))
		if (fhit == nil) {
			return body
		} else {
			return nth(3, alTail(fhit))
		}
	}
}

// Check whether a single-expression body is an internal `__xa_raw_i64_ref` getter (which may return a bignum outside fixnum range).
func xaBodyIsRawI64RefP(body any) any {
	if (pairp(body) && (alTail(body) == nil)) {
		e := alHead(body)
		return (pairp(e) && symbolp(alHead(e)) && alEqual(alStr(alHead(e)), "__xa_raw_i64_ref"))
	} else {
		return nil
	}
}

// Check whether a named function is a raw `i64` struct field getter whose return value can promote to a bignum.
func xaFnReturnsRawI64P(fname any, mod any) any {
	fhit := xaSbGet(fname, xaCmodXcmfuns(mod))
	if (fhit == nil) {
		return nil
	} else {
		return xaBodyIsRawI64RefP(nth(3, alTail(fhit)))
	}
}

// Identify generated raw `i64` struct constructors and `-with-` updaters whose `i64` parameters accept 64-bit bignums.
func xaBodyIsRawI64CtorP(fname any, body any, mod any) any {
	if (xaRawI64StructP(xaTypFnRet(fname, mod), mod) == nil) {
		return nil
	} else if (pairp(body) && (alTail(body) == nil)) {
		e := alHead(body)
		if (pairp(e) && symbolp(alHead(e))) {
			hn := alStr(alHead(e))
			if alEqual(hn, "__xa_raw_i64_struct") {
				return true
			} else if alEqual(hn, "vec-set") {
				return (alEqual(xaListLen(alTail(e)), 3) &&
					symbolp(nth(1, e)) &&
					numberp(nth(2, e)) &&
					symbolp(nth(3, e)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Seed the initial static type/fixnum table for function parameters from inferred fixnum flags and declared parameter types.
func xaSeedParamFixLoop(pnames any, flags any, typs any, mset any, allowbig any, acc any) any {
	if (pnames == nil) {
		return acc
	} else {
		pn := alHead(pnames)
		fpFlag := func() any { if (flags == nil) { return 0 }; return alHead(flags) }()
		declType := func() any { if (typs == nil) { return nil }; return alHead(typs) }()
		remFlags := func() any { if (flags == nil) { return nil }; return alTail(flags) }()
		remTyps := func() any { if (typs == nil) { return nil }; return alTail(typs) }()
		ismut := (!(xaAvlGet(pn, mset) == nil))
		val := func() any {
			if alTruthy(ismut) {
				return 0
			} else if ((!(declType == nil)) && (!(alEqual(declType, 0)))) {
				if (alTruthy(allowbig) && alEqual(declType, 1)) {
					return 0
				} else {
					return declType
				}
			} else if (alEqual(fpFlag, 1) && (allowbig == nil)) {
				return 1
			} else {
				return 0
			}
		}()
		ent := alCons(pn, val)
		return xaSeedParamFixLoop(alTail(pnames), remFlags, remTyps, mset, allowbig, alCons(ent, acc))
	}
}

// Seed initial FBIP unique-ownership entries (`__u:<param>`) at arena depth 0 for immutable `!`-annotated parameters.
func xaSeedUniqParamFixLoop(pnames any, puniqs any, mset any, acc any) any {
	if ((pnames == nil) || (puniqs == nil)) {
		return acc
	} else {
		pn := alHead(pnames)
		ub := alHead(puniqs)
		nacc := func() any { if ((!(ub == nil)) && (xaAvlGet(pn, mset) == nil)) { return alCons(alCons(alCat("__u:", pn), alCons(ub, 0)), acc) }; return acc }()
		return xaSeedUniqParamFixLoop(alTail(pnames), alTail(puniqs), mset, nacc)
	}
}

// Look up a function's uniqueness signature in `utbl` and add its unique-parameter entries to the initial fix map.
func xaSeedUniqParamFix(fname any, pnames any, mset any, mod any, acc any) any {
	uhit := xaUqUtblGet(fname, xaCmodUtbl(mod))
	if ((uhit == nil) || (alTail(uhit) == nil)) {
		return acc
	} else {
		return xaSeedUniqParamFixLoop(pnames, alHead(alTail(uhit)), mset, acc)
	}
}

// Build the complete initial flow-sensitive type and uniqueness fact table for compiling a function body.
func xaSeedParamFix(fname any, pnames any, mset any, allowbig any, mod any) any {
	if alEqual(alLen(fname), 0) {
		return nil
	} else {
		hit := xaSbGet(fname, xaCmodXcmfixparams(mod))
		flags := func() any { if (hit == nil) { return nil }; return alTail(hit) }()
		typs := xaTypFnParams(fname, mod)
		base := func() any { if ((flags == nil) && (typs == nil)) { return nil }; return xaSeedParamFixLoop(pnames, flags, typs, mset, allowbig, nil) }()
		return xaSeedUniqParamFix(fname, pnames, mset, mod, base)
	}
}

// Construct a placeholder lexical environment for a parameter list to support static return-type and call-free pre-checks.
func xaMkDummyEnv(pnames any, acc any) any {
	if (pnames == nil) {
		return acc
	} else {
		return xaMkDummyEnv(alTail(pnames), alCons(alCons(alHead(pnames), []any{0, 0, 0}), acc))
	}
}

// Determine whether a function needs a runtime return-type guard or whether static inference already proves its declared return type.
func xaFnRetGuardType(fname any, params any, body any, origbody any, mset any, allowbig any, mod any) any {
	if (alEqual(alLen(fname), 0) || (body == nil)) {
		return nil
	} else {
		rt := xaTypFnRet(fname, mod)
		if ((rt == nil) || alEqual(rt, 0) || alEqual(rt, "bool")) {
			return nil
		} else if (alEqual(rt, 1) && alTruthy(xaBodyIsRawI64RefP(origbody))) {
			return nil
		} else {
			pnames := xaParamNamesList(params, nil)
			pfix := xaSeedParamFix(fname, pnames, mset, allowbig, mod)
			env := xaMkDummyEnv(pnames, nil)
			tctx := makeXaFnctx(fname, "", env, nil, 0, 0, nil, nil, pnames, mset, nil, nil, 0, pfix)
			bty := xaExprType(xaTypeLastExpr(body), tctx, mod)
			if alEqual(bty, rt) {
				return nil
			} else {
				return rt
			}
		}
	}
}

// Predicate checking whether calling/inlining a function requires enforcing a runtime return-type guard.
func xaFnNeedsRetGuardP(fname any, mod any) any {
	rt := xaTypFnRet(fname, mod)
	if ((rt == nil) || alEqual(rt, 0) || alEqual(rt, "bool")) {
		return nil
	} else {
		fhit := xaSbGet(fname, xaCmodXcmfuns(mod))
		if (fhit == nil) {
			return nil
		} else {
			frec := alTail(fhit)
			params := nth(2, frec)
			body := nth(3, frec)
			mset := nth(2, xaAnalyzeFnBodyWith(params, body))
			allowbig := xaBodyIsRawI64CtorP(fname, body, mod)
			return (!(xaFnRetGuardType(fname, params, body, body, mset, allowbig, mod) == nil))
		}
	}
}

// Emit function-entry profiling instrumentation incrementing the call counter and recording entry RDTSC at `[rsp]`.
func xaEmitProfEntry(fname any, mod any, acc any) any {
	if (xaCmodXcmprof(mod) == nil) {
		return acc
	} else if alEqual(alLen(fname), 0) {
		return acc
	} else {
		hit := xaSbGet(fname, xaCmodXcmfuns(mod))
		if (hit == nil) {
			return acc
		} else {
			fid := alHead(alTail(hit))
			clbl := xaCat3("xpc_", alStr(fid), "_c")
			return xaAsm(
				acc,
				movRrip(10, clbl),
				addRi(10, 1),
				movRipr(clbl, 10),
				rdtsc(),
				shlRi(2, 32),
				orRr(0, 2),
				movMr(4, 0, 0),
			)
		}
	}
}

// Emit function-entry sandbox fuel decrement and stack-limit check into an accumulator.
func xaEmitSandboxFuel(mod any, acc any) any {
	if (xaCmodSandboxP(mod) == nil) {
		return acc
	} else {
		return xaAsm(
			acc,
			movRgs(0, 328),
			subRi(0, 1),
			movGsr(328, 0),
			jcc("l", "rt_sandbox_fuel_err"),
			movRgs(0, 504),
			cmpRr(4, 0),
			jcc("be", "rt_sb_stack_err"),
		)
	}
}

// Emit a non-sandbox stack-overflow check comparing `rsp` against `gs:[504]` at function entry.
func xaEmitPrologueStackGuard(mod any, acc any) any {
	if alTruthy(xaCmodSandboxP(mod)) {
		return acc
	} else {
		return xaAsm(acc, movRgs(11, 504), cmpRr(4, 11), jcc("be", "rt_sb_stack_err"))
	}
}

// Sandbox stack budget: reject huge frames (> 4096 slots) at compile time and before the frame
// is built check that rsp minus the frame size stays above gs:[65472] (the 16 MiB sandbox stack
// limit published by rt_b_xa_jit_sandbox); r11 is dead at function entry.
func xaEmitSandboxStackchk(mod any, nslots any, acc any) any {
	if (xaCmodSandboxP(mod) == nil) {
		return acc
	} else if (nslots > 4096) {
		panic("Sandbox frame size limit exceeded")
	} else {
		return xaAsm(
			acc,
			movRgs(11, 65472),
			addRi(11, (8 * (nslots + 4))),
			cmpRr(4, 11),
			jcc("be", "rt_sb_stack_err"),
		)
	}
}

// Dispatch a non-leaf function or lambda to `xa-compile-fn-setup` (reserving frame slot 0 for a lambda's closure pointer).
func xaCompileFnNonleaf(flbl any, fname any, params any, body any, fspecs any, islam any, boxed any, cset any, mset any, mod any) any {
	if alTruthy(islam) {
		return xaCompileFnSetup(flbl, fname, params, body, fspecs, true, boxed, cset, mset, 1, mod)
	} else {
		return xaCompileFnSetup(flbl, fname, params, body, fspecs, nil, boxed, cset, mset, 0, mod)
	}
}

// Extract the list of captured free-variable names from a lambda's `(name . boxed)` free-variable spec list.
func xaFspecsNames(fspecs any, acc any) any {
	if (fspecs == nil) {
		return reverse(acc)
	} else {
		return xaFspecsNames(alTail(fspecs), alCons(alHead(alHead(fspecs)), acc))
	}
}

// Partition a `$f64` ABI function's parameters into GPR parameters and unboxed XMM `f64` parameters with their ABI indices.
func xaF64abiSplitParams(params any, ptypes any, idx any, gidx any, fidx any, gprs any, f64s any) any {
	if (params == nil) {
		return alCons(reverse(gprs), reverse(f64s))
	} else {
		pn := alStr(alHead(params))
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alEqual(pt, "f64") {
			return xaF64abiSplitParams(
				alTail(params),
				rpt,
				(idx + 1),
				gidx,
				(fidx + 1),
				gprs,
				alCons([]any{pn, idx, fidx}, f64s),
			)
		} else {
			return xaF64abiSplitParams(
				alTail(params),
				rpt,
				(idx + 1),
				(gidx + 1),
				fidx,
				alCons([]any{pn, pt, idx, gidx}, gprs),
				f64s,
			)
		}
	}
}

// Allocate `rsp`-relative slots for unboxed `f64` parameters and emit entry stores from `xmm0..k-1`.
func xaF64abiBindF64s(f64s any, slot any, env any, fix any, acc any) any {
	if (f64s == nil) {
		return []any{env, fix, slot, acc}
	} else {
		it := alHead(f64s)
		pn := nth(0, it)
		fidx := nth(2, it)
		loc := []any{4, slot, 0}
		nacc := xaAsm(acc, movsdMx(4, (slot * 8), fidx))
		return xaF64abiBindF64s(
			alTail(f64s),
			(slot + 1),
			alCons(alCons(pn, loc), env),
			alCons(alCons(pn, "f64"), fix),
			nacc,
		)
	}
}

// Allocate `rsp`-relative slots for GPR parameters of a `$f64` ABI function and emit entry stores from System V regs.
func xaF64abiBindGprs(gprs any, slot any, env any, fix any, acc any) any {
	if (gprs == nil) {
		return []any{env, fix, slot, acc}
	} else {
		it := alHead(gprs)
		pn := nth(0, it)
		pt := nth(1, it)
		gidx := nth(3, it)
		loc := []any{4, slot, 0}
		ft := func() any { if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) { return 0 }; return pt }()
		nacc := xaAsm(acc, movMr(4, (slot * 8), xaArgReg(gidx)))
		return xaF64abiBindGprs(
			alTail(gprs),
			(slot + 1),
			alCons(alCons(pn, loc), env),
			alCons(alCons(pn, ft), fix),
			nacc,
		)
	}
}

// Build the parameter-location vector in source parameter order from a `$f64` ABI lexical environment.
func xaF64abiOrderParlocs(params any, env any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		loc := xaLexLookup(alStr(alHead(params)), env)
		return xaF64abiOrderParlocs(alTail(params), env, alCons(loc, acc))
	}
}

// Emit the boxed-wrapper stub instructions unboxing tagged `f64` arguments into `xmm0..k-1` before calling `$f64`.
func xaF64abiEmitUnboxF64s(f64s any, acc any) any {
	if (f64s == nil) {
		return acc
	} else {
		it := alHead(f64s)
		oidx := nth(1, it)
		fidx := nth(2, it)
		return xaF64abiEmitUnboxF64s(alTail(f64s), xaAsm(acc, movsdXm(fidx, xaArgReg(oidx), 3)))
	}
}

// Compact remaining GPR arguments into contiguous System V registers for the boxed-to-`$f64` wrapper stub.
func xaF64abiEmitPackGprs(gprs any, acc any) any {
	if (gprs == nil) {
		return acc
	} else {
		it := alHead(gprs)
		oidx := nth(2, it)
		gidx := nth(3, it)
		nacc := func() any { if alEqual(oidx, gidx) { return acc }; return xaAsm(acc, movRr(xaArgReg(gidx), xaArgReg(oidx))) }()
		return xaF64abiEmitPackGprs(alTail(gprs), nacc)
	}
}

// Scan compiled `$f64` ABI IR for `call` instructions (opcode 9) to decide whether 16-byte stack alignment padding is needed.
func xaF64abiIrHasCallsP(insts any) any {
	if (insts == nil) {
		return nil
	} else if alEqual(alHead(alHead(insts)), 9) {
		return true
	} else {
		return xaF64abiIrHasCallsP(alTail(insts))
	}
}

// Emit deferred tail-call trampolines that deallocate the frameless `$f64` stack frame before jumping to callee `$f64` entries.
func xaF64abiEmitThunks(thunks any, framesz any, acc any) any {
	if (thunks == nil) {
		return acc
	} else {
		it := alHead(thunks)
		b1 := xaAsm(acc, label(alHead(it)))
		return xaAsm(
			func() any { if (framesz > 0) { return xaAsm(b1, addRi(4, framesz)) }; return b1 }(),
			jmp(alTail(it)),
			xaF64abiEmitThunks(alTail(thunks), framesz),
		)
	}
}

// Compile an `-O2` dual-entry `$f64` function: guarded boxed wrapper (`flbl`/`flbl$u`) plus unboxed XMM body (`flbl$f64`).
func xaCompileF64abiFn(flbl any, fname any, params any, body any, mod any) any {
	ptypes := xaTypFnParams(fname, mod)
	arity := xaListLen(params)
	pnames := xaParamNamesList(params, nil)
	sp := xaF64abiSplitParams(params, ptypes, 0, 0, 0, nil, nil)
	gprs := alHead(sp)
	f64s := alTail(sp)
	bf := xaF64abiBindF64s(f64s, 0, nil, nil, nil)
	bg := xaF64abiBindGprs(gprs, nth(2, bf), nth(0, bf), nth(1, bf), nth(3, bf))
	env1 := nth(0, bg)
	pfix := xaSeedUniqParamFix(fname, pnames, nil, mod, nth(1, bg))
	nslot0 := nth(2, bg)
	psavecode := reverse(nth(3, bg))
	parlocs := xaF64abiOrderParlocs(params, env1, nil)
	bodylbl := alCat(flbl, "$f64_body")
	retlbl := alCat(flbl, "$f64_ret")
	ctx0 := makeXaFnctx(
		fname,
		bodylbl,
		env1,
		parlocs,
		nslot0,
		nslot0,
		nil,
		nil,
		pnames,
		nil,
		nil,
		nil,
		0,
		pfix,
	)
	savedcode := xaCmodXcmcode(mod)
	savedcold := xaCmodXcmcold(mod)
	bmod0 := xaCmodUpd(mod, _code, nil, _cold, nil)
	res := xaCgF64abiFn(body, retlbl, ctx0, bmod0)
	ctxf := alHead(res)
	thunks := nth(1, res)
	bmod1 := nth(2, res)
	bodycode := reverse(xaCmodXcmcode(bmod1))
	coldcode := reverse(xaCmodXcmcold(bmod1))
	mx := xaFnctxXfcmaxslot(ctxf)
	hascalls := alOr(xaF64abiIrHasCallsP(bodycode), func() any { return xaF64abiIrHasCallsP(coldcode) })
	slots := func() any { if (alTruthy(hascalls) && alEqual(alMod(mx, 2), 0)) { return (mx + 1) }; return mx }()
	framesz := (slots * 8)
	f64lbl := alCat(flbl, "$f64")
	buf := xaAsm(savedcode, label(flbl))
	buf_2 := xaEmitParamGuardsPass(ptypes, 0, flbl, nil, bmod1, buf, arity)
	buf_3 := xaAsm(buf_2, label(alCat(flbl, "$u")))
	buf_4 := xaF64abiEmitUnboxF64s(f64s, buf_3)
	buf_5 := xaF64abiEmitPackGprs(gprs, buf_4)
	buf_6 := xaAsm(buf_5, subRi(4, 8))
	buf_7 := xaAsm(buf_6, call(f64lbl))
	buf_8 := xaAsm(buf_7, addRi(4, 8))
	buf_9 := xaAsm(buf_8, jmp("rt_f64_box"))
	buf_10 := xaAsm(buf_9, align16())
	buf_11 := xaAsm(buf_10, label(f64lbl))
	buf_12 := xaEmitPrologueStackGuard(bmod1, buf_11)
	buf_13 := func() any { if (framesz > 0) { return xaAsm(buf_12, subRi(4, framesz)) }; return buf_12 }()
	buf_14 := xaRevPrepend(psavecode, buf_13)
	buf_15 := xaAsm(buf_14, label(bodylbl))
	buf_16 := xaRevPrepend(bodycode, buf_15)
	buf_17 := xaAsm(buf_16, label(retlbl))
	buf_18 := func() any { if (framesz > 0) { return xaAsm(buf_17, addRi(4, framesz)) }; return buf_17 }()
	buf_19 := xaAsm(buf_18, ret())
	buf_20 := xaF64abiEmitThunks(reverse(thunks), framesz, buf_19)
	buf_21 := xaRevPrepend(coldcode, buf_20)
	return xaCmodUpd(bmod1, _code, buf_21, _cold, savedcold, _o2, xaCmodXcmo2(mod))
}

// Top-level function/lambda compiler routing to charstr stubs, `$f64` dual-entry, leaf (`-O1`/`-O2`), or full frame setup.
func xaCompileFnCommon(flbl any, fname any, params any, body any, fspecs any, islam any, mod any) any {
	if alEqual(fname, "xa-std-lparen") {
		return xaEmitCharstrFn(flbl, 33600, mod)
	} else if alEqual(fname, "xa-std-rparen") {
		return xaEmitCharstrFn(flbl, 33608, mod)
	} else {
		fres := xaAnalyzeFnBodyWith(xaAppendFast(params, xaFspecsNames(fspecs, nil)), body)
		boxed := alHead(fres)
		cset := nth(1, fres)
		mset := nth(2, fres)
		if ((boxed == nil) == nil) {
			panic("Pure error: TAG_CELL mutable closure box is not supported")
		} else if alTruthy(xaCmodSandboxP(mod)) {
			return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)
		} else {
			profon := alAnd(xaCmodXcmprof(mod), func() any { return (alLen(fname) > 0) })
			if ((profon == nil) &&
				alTruthy(xaCmodO2P(mod)) &&
				(islam == nil) &&
				(boxed == nil) &&
				(cset == nil) &&
				alEqual(alLen(xaCmodXcmobjpfx(mod)), 0) &&
				(xaCmodRetguard(mod) == nil) &&
				(xaCmodContractsP(mod) == nil) &&
				alTruthy(xaO2FnF64abiP(fname, mod))) {
				return xaCompileF64abiFn(flbl, fname, params, body, mod)
			} else {
				isxmm := xaXmmTcoEligibleP(fname, params, body, mset, boxed, mod)
				if ((profon == nil) && alTruthy(xaCmodO2P(mod))) {
					if ((isxmm == nil) &&
						alTruthy(xaIsLeafFnO2P(fname, params, body, mset, cset, islam, xaCmodXcmfuns(mod)))) {
						return xaCompileLeafFnO2(flbl, fname, params, body, mod)
					} else {
						return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)
					}
				} else {
					isleaf := alAnd(
						(profon == nil),
						func() any {
							return alAnd(
								(isxmm == nil),
								func() any {
									return xaIsLeafFnP(params, body, mset, cset, islam, xaCmodXcmfuns(mod))
								},
							)
						},
					)
					if alTruthy(isleaf) {
						return xaCompileLeafFn(flbl, fname, params, body, mod)
					} else {
						return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)
					}
				}
			}
		}
	}
}

// Encode an optional return-type guard into the module's `o2` metadata word for expression codegen.
func xaO2RetguardO2val(rg any, mod any) any {
	if (rg == nil) {
		return xaCmodXcmo2(mod)
	} else {
		return xaCmodXcmo2(xaCmodSetRetguard(mod, rg))
	}
}

// Compile a frameless `-O1` leaf function using scratch registers `r9`/`r10`/`r11` without building an `rbp` stack frame.
func xaCompileLeafFn(flbl any, fname any, params any, body any, mod any) any {
	lregs := []any{9, 10, 11}
	pas := xaAssignParams(params, lregs, nil, 0, nil, nil)
	env1 := alHead(pas)
	parlocs := nth(1, pas)
	pnames := xaParamNamesList(params, nil)
	origbody := xaOrigFnBody(fname, body, mod)
	allowbig := xaBodyIsRawI64CtorP(fname, origbody, mod)
	pfix := xaSeedParamFix(fname, pnames, nil, allowbig, mod)
	rg := xaFnRetGuardType(fname, params, body, origbody, nil, allowbig, mod)
	ctx0 := makeXaFnctx(fname, "", env1, parlocs, 0, 0, nil, nil, pnames, nil, true, nil, 0, pfix)
	savedcode := xaCmodXcmcode(mod)
	savedcold := xaCmodXcmcold(mod)
	bo2 := xaO2RetguardO2val(rg, mod)
	bmod0 := xaCmodUpd(mod, _code, nil, _cold, nil, _o2, bo2)
	rb := xaCgSeq(body, true, ctx0, bmod0)
	bmod1 := alTail(rb)
	bodycode := reverse(xaCmodXcmcode(bmod1))
	coldcode := reverse(xaCmodXcmcold(bmod1))
	buf := xaAsm(savedcode, label(flbl))
	buf_2 := xaEmitParamEntryTyped(parlocs, xaTypFnParams(fname, bmod1), 0, flbl, allowbig, bmod1, buf)
	buf_3 := xaRevPrepend(bodycode, buf_2)
	buf_4 := xaRevPrepend(coldcode, buf_3)
	return xaCmodUpd(bmod1, _code, buf_4, _cold, savedcold, _o2, xaCmodXcmo2(mod))
}

// Decide whether to emit a dual unchecked `$u` entry point bypassing parameter type guards at `-O2`.
func xaFnEmitUEntryP(ptypes any, arity any, islam any, mod any) any {
	return alAnd(
		xaCmodO2P(mod),
		func() any {
			return alAnd(
				(islam == nil),
				func() any {
					return alAnd(
						(arity <= 6),
						func() any {
							return alAnd(
								(xaCmodXcmprof(mod) == nil),
								func() any {
									return alAnd(
										(xaCmodSandboxP(mod) == nil),
										func() any {
											return alAnd((xaTraceActiveP(mod) == nil), func() any { return xaPtypesHasGuardP(ptypes) })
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

// Seed interprocedural `-O2` non-negativity (`>= 0`) BCE facts onto function parameters at function entry.
func xaSeedBceGe0Loop(ge0s any, fix any, ctx any) any {
	if (ge0s == nil) {
		return fix
	} else {
		return xaSeedBceGe0Loop(alTail(ge0s), xaBceAddGe0(alHead(ge0s), fix, ctx), ctx)
	}
}

// Seed interprocedural `-O2` `n <= len v` BCE facts onto function parameters at function entry.
func xaSeedBceLelenLoop(pairs any, fix any, ctx any) any {
	if (pairs == nil) {
		return fix
	} else {
		p := alHead(pairs)
		nnm := alHead(p)
		vnm := alTail(p)
		nst := xaBceVarStamp(nnm, ctx)
		nf := xaBceAddLelen(nnm, vnm, nst, fix, ctx)
		return xaSeedBceLelenLoop(alTail(pairs), nf, ctx)
	}
}

// Enrich a function's initial context with module-inferred interprocedural BCE parameter facts at `-O2`.
func xaSeedO2BceFacts(fname any, ctx any, mod any) any {
	if ((xaCmodO2P(mod) == nil) || alEqual(alLen(fname), 0)) {
		return ctx
	} else {
		facts := xaO2FnBceFacts(fname, mod)
		if (facts == nil) {
			return ctx
		} else {
			fix1 := xaSeedBceGe0Loop(alHead(facts), xaFnctxXfcfix(ctx), ctx)
			fix2 := xaSeedBceLelenLoop(alTail(facts), fix1, ctx)
			return xaCtxWithFix(ctx, fix2)
		}
	}
}

// Construct the self-TCO loop-target label (`<flbl>_body` or `xbody:<flbl>` in XAO object mode).
func xaFnBodyLabel(flbl any, mod any) any {
	if alEqual(alLen(xaCmodXcmobjpfx(mod)), 0) {
		return alCat(flbl, "_body")
	} else {
		return alCat("xbody:", flbl)
	}
}

// Compile a frameless `-O2` leaf function with scratch regs `r8..r11`, `$u` entry, interprocedural BCE, and tight-TCO unrolling.
func xaCompileLeafFnO2(flbl any, fname any, params any, body any, mod any) any {
	lregs := []any{8, 9, 10, 11}
	pas := xaAssignParams(params, lregs, nil, 0, nil, nil)
	env1 := alHead(pas)
	parlocs := nth(1, pas)
	freeregs := nth(3, pas)
	pnames := xaParamNamesList(params, nil)
	origbody := xaOrigFnBody(fname, body, mod)
	allowbig := xaBodyIsRawI64CtorP(fname, origbody, mod)
	pfix := xaSeedParamFix(fname, pnames, nil, allowbig, mod)
	rg := xaFnRetGuardType(fname, params, body, origbody, nil, allowbig, mod)
	bodylbl := func() any { if (alLen(fname) > 0) { return xaFnBodyLabel(flbl, mod) }; return "" }()
	ctx00 := makeXaFnctx(fname, bodylbl, env1, parlocs, 0, 0, nil, nil, pnames, nil, true, freeregs, 0, pfix)
	ctx0 := xaSeedO2BceFacts(fname, ctx00, mod)
	savedcode := xaCmodXcmcode(mod)
	savedcold := xaCmodXcmcold(mod)
	bo2 := xaO2RetguardO2val(rg, mod)
	bmod0 := xaCmodUpd(mod, _code, nil, _cold, nil, _o2, bo2)
	rb := xaCgTightTcoSeq(body, true, ctx0, bmod0)
	bmod1 := alTail(rb)
	bodycode := reverse(xaCmodXcmcode(bmod1))
	coldcode := reverse(xaCmodXcmcold(bmod1))
	ptypes := xaTypFnParams(fname, bmod1)
	arity := xaListLen(params)
	hasu := xaFnEmitUEntryP(ptypes, arity, nil, bmod1)
	buf := xaAsm(savedcode, label(flbl))
	buf_2 := func() any {
		if alTruthy(hasu) {
			return xaAsm(
				xaEmitParamGuardsPass(ptypes, 0, flbl, allowbig, bmod1, buf, arity),
				label(alCat(flbl, "$u")),
			)
		} else {
			return buf
		}
	}()
	buf_3 := func() any { if alTruthy(hasu) { return xaEmitParamEntry(parlocs, 0, buf_2) }; return xaEmitParamEntryTyped(parlocs, ptypes, 0, flbl, allowbig, bmod1, buf_2) }()
	buf_4 := xaEmitOptLabel(bodylbl, buf_3)
	buf_5 := xaRevPrepend(bodycode, buf_4)
	buf_6 := xaRevPrepend(coldcode, buf_5)
	return xaCmodUpd(bmod1, _code, buf_6, _cold, savedcold, _o2, xaCmodXcmo2(mod))
}

// Emit a tiny 3-instruction stub function returning the preallocated singleton `(` or `)` string from `xa_bss_base`.
func xaEmitCharstrFn(flbl any, bssoff any, mod any) any {
	return xaEmit(mod, label(flbl), leaRip(0, "xa_bss_base"), movRm(0, 0, bssoff), ret())
}

// Look up a parameter name in the `-O2` register-assignment alist.
func xaO2AlistGet(k any, al any) any {
	if (al == nil) {
		return nil
	} else if alEqual(k, alHead(alHead(al))) {
		return alHead(al)
	} else {
		return xaO2AlistGet(k, alTail(al))
	}
}

// Pair priority-ordered parameter names with available registers, returning the assignment alist and leftover registers.
func xaO2BuildRegmap[A any, B any](names []A, regs []B, rmap XaCompAlist[A, B]) struct{ Head XaCompAlist[A, B]; Tail []B } {
	if ((names == nil) || (regs == nil)) {
		return alCons(rmap, regs)
	} else {
		return xaO2BuildRegmap(alTail(names), alTail(regs), alCons(alCons(alHead(names), alHead(regs)), rmap))
	}
}

// Assign parameters using the `-O2` hotness-ordered register map, spilling remaining or boxed parameters to frame slots.
func xaAssignParamsO2(params any, rmap any, boxed any, slot any, env any, locs any, remregs any) any {
	if (params == nil) {
		return []any{env, reverse(locs), slot, remregs}
	} else {
		pname := alStr(alHead(params))
		isbox := ((xaAvlGet(pname, boxed) == nil) == nil)
		hit := func() any { if alTruthy(isbox) { return nil }; return xaO2AlistGet(pname, rmap) }()
		if ((hit == nil) == nil) {
			loc := []any{0, alTail(hit), 0}
			return xaAssignParamsO2(
				alTail(params),
				rmap,
				boxed,
				slot,
				alCons(alCons(pname, loc), env),
				alCons(loc, locs),
				remregs,
			)
		} else {
			bflag := func() any { if alTruthy(isbox) { return 1 }; return 0 }()
			loc := []any{1, slot, bflag}
			return xaAssignParamsO2(
				alTail(params),
				rmap,
				boxed,
				(slot + 1),
				alCons(alCons(pname, loc), env),
				alCons(loc, locs),
				remregs,
			)
		}
	}
}

// Order function parameters by `-O2` hotness/usage frequency and assign the hottest ones to available registers.
func xaAssignParamsO2Entry(fname any, params any, body any, regs any, boxed any, startslot any, env0 any) any {
	ordered := xaO2OrderParams(fname, params, body, boxed)
	mp := xaO2BuildRegmap(ordered, regs, nil)
	return xaAssignParamsO2(params, alHead(mp), boxed, startslot, env0, nil, alTail(mp))
}

// Filter out `f64`-typed parameters so GPR register prioritization runs only on non-`f64` parameters.
func xaFilterNonf64Params(params any, ptypes any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alEqual(pt, "f64") {
			return xaFilterNonf64Params(alTail(params), rpt, acc)
		} else {
			return xaFilterNonf64Params(alTail(params), rpt, alCons(alHead(params), acc))
		}
	}
}

// Collect parameter names that do not require heap boxing for linear register assignment.
func xaFilterUnboxedNames(params any, boxed any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		pn := alStr(alHead(params))
		if (xaAvlGet(pn, boxed) == nil) {
			return xaFilterUnboxedNames(alTail(params), boxed, alCons(pn, acc))
		} else {
			return xaFilterUnboxedNames(alTail(params), boxed, acc)
		}
	}
}

// Assign `f64` parameters to unboxed `xmm8+` registers (`kind 3`) and remaining parameters to GPRs or frame slots.
func xaAssignParamsXmmLoop(params any, ptypes any, rmap any, boxed any, slot any, env any, locs any, xmmreg any, remregs any) any {
	if (params == nil) {
		return []any{env, reverse(locs), slot, remregs}
	} else {
		pname := alStr(alHead(params))
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alEqual(pt, "f64") {
			loc := []any{3, xmmreg, 0}
			return xaAssignParamsXmmLoop(
				alTail(params),
				rpt,
				rmap,
				boxed,
				slot,
				alCons(alCons(pname, loc), env),
				alCons(loc, locs),
				(xmmreg + 1),
				remregs,
			)
		} else {
			isbox := ((xaAvlGet(pname, boxed) == nil) == nil)
			hit := func() any { if alTruthy(isbox) { return nil }; return xaO2AlistGet(pname, rmap) }()
			if ((hit == nil) == nil) {
				loc := []any{0, alTail(hit), 0}
				return xaAssignParamsXmmLoop(
					alTail(params),
					rpt,
					rmap,
					boxed,
					slot,
					alCons(alCons(pname, loc), env),
					alCons(loc, locs),
					xmmreg,
					remregs,
				)
			} else {
				bflag := func() any { if alTruthy(isbox) { return 1 }; return 0 }()
				loc := []any{1, slot, bflag}
				return xaAssignParamsXmmLoop(
					alTail(params),
					rpt,
					rmap,
					boxed,
					(slot + 1),
					alCons(alCons(pname, loc), env),
					alCons(loc, locs),
					xmmreg,
					remregs,
				)
			}
		}
	}
}

// Entry point assigning mixed XMM (`f64`) and GPR/slot parameter locations for XMM-TCO functions.
func xaAssignParamsXmm(fname any, params any, body any, ptypes any, regs any, boxed any, startslot any, env0 any, mod any) any {
	nonf64 := xaFilterNonf64Params(params, ptypes, nil)
	mp := func() any { if (alTruthy(xaCmodO2P(mod)) && (xaListLen(nonf64) > 3)) { return xaO2BuildRegmap(xaO2OrderParams(fname, nonf64, body, boxed), regs, nil) }; return xaO2BuildRegmap(xaFilterUnboxedNames(nonf64, boxed, nil), regs, nil) }()
	return xaAssignParamsXmmLoop(params, ptypes, alHead(mp), boxed, startslot, env0, nil, 8, alTail(mp))
}

// Determine whether a 4-6 arg self-TCO function is call-free and can safely use caller-saved `r11`/`r9`/`r8` as parameter homes.
func xaO2CfLoopRegs(fname any, params any, body any, mset any, mod any) any {
	pnames := xaParamNamesList(params, nil)
	origbody := xaOrigFnBody(fname, body, mod)
	allowbig := xaBodyIsRawI64CtorP(fname, origbody, mod)
	pfix := xaSeedParamFix(fname, pnames, mset, allowbig, mod)
	env := xaMkDummyEnv(pnames, nil)
	ctx0 := makeXaFnctx(fname, "", env, nil, 0, 0, nil, nil, pnames, mset, nil, nil, 0, pfix)
	return xaO2CfLoopExtRegs(fname, body, ctx0, mod)
}

// Run `-O2` self-TCO LICM on a function body: collect hoistable candidates, emit preheader code, and rewrite the body.
func xaMaybeLicmFn(body any, bodylbl any, pnames any, mset any, boxed any, ctx0 any, bmod0 any) any {
	if ((xaCmodO2P(bmod0) == nil) || alEqual(alLen(bodylbl), 0)) {
		return []any{body, ctx0, nil, nil, bmod0}
	} else if (alTruthy(xaStrIsLicmP(xaFnctxXfcfn(ctx0))) ||
		alTruthy(xaStrListMentionsLicmP(pnames)) ||
		alTruthy(xaExprMentionsLicmP(body))) {
		return []any{body, ctx0, nil, nil, bmod0}
	} else {
		invset := xaLicmInvParams(xaFnctxXfcfn(ctx0), pnames, mset, boxed, body)
		if (invset == nil) {
			return []any{body, ctx0, nil, nil, bmod0}
		} else {
			cands := xaLicmCollectCands(body, invset, ctx0, bmod0)
			if (cands == nil) {
				return []any{body, ctx0, nil, nil, bmod0}
			} else {
				al := xaLicmAssignLocs(cands, 0, ctx0, nil)
				acands := alHead(al)
				ctxa := alTail(al)
				pr := xaLicmEmitPreheader(acands, xaFnctxXfcslot(ctxa), ctxa, bmod0)
				bm := alTail(pr)
				licmcode := reverse(xaCmodXcmcode(bm))
				licmcold := reverse(xaCmodXcmcold(bm))
				bmod1 := xaCmodUpd(bm, _code, nil, _cold, nil)
				ctx1 := xaLicmBindCtx(acands, 0, alHead(pr), bmod1)
				compbody := xaLicmSubstSeq(body, xaLicmExtractExprs(acands, nil))
				return []any{compbody, ctx1, licmcode, licmcold, bmod1}
			}
		}
	}
}

// Choose parameter register strategy (XMM-TCO, call-free extended regs, `-O2` hotness ordering, or default) and invoke body compilation.
func xaCompileFnSetup(flbl any, fname any, params any, body any, fspecs any, islam any, boxed any, cset any, mset any, startslot any, mod any) any {
	env0 := xaAddFvarEnv(fspecs, 0, nil)
	isxmm := xaXmmTcoEligibleP(fname, params, body, mset, boxed, mod)
	arity := xaListLen(params)
	cfregs := func() any {
		if (alTruthy(xaCmodO2P(mod)) &&
			(islam == nil) &&
			(cset == nil) &&
			(mset == nil) &&
			(boxed == nil) &&
			(xaCmodXcmprof(mod) == nil) &&
			(xaCmodSandboxP(mod) == nil) &&
			alEqual(xaCmodTraceFn(mod), nil) &&
			(alLen(fname) > 0) &&
			(isxmm == nil) &&
			(arity >= 4) &&
			(arity <= 6) &&
			alTruthy(xaFnHasSelfTco(fname, arity, body))) {
			return xaO2CfLoopRegs(fname, params, body, mset, mod)
		} else {
			return nil
		}
	}()
	regs := func() any { if (cfregs == nil) { return []any{3, 14, 15} }; return cfregs }()
	pas := func() any {
		if alTruthy(isxmm) {
			return xaAssignParamsXmm(
				fname,
				params,
				body,
				xaTypFnParams(fname, mod),
				regs,
				boxed,
				startslot,
				env0,
				mod,
			)
		} else if (alTruthy(xaCmodO2P(mod)) && (arity > 3)) {
			return xaAssignParamsO2Entry(fname, params, body, regs, boxed, startslot, env0)
		} else {
			return xaAssignParams(params, regs, boxed, startslot, env0, nil)
		}
	}()
	env1 := alHead(pas)
	parlocs := nth(1, pas)
	nextslot := nth(2, pas)
	freeregs := nth(3, pas)
	canself := ((islam == nil) && (cset == nil))
	if alTruthy(canself) {
		return xaCompileFnBody(
			flbl,
			fname,
			xaFnBodyLabel(flbl, mod),
			params,
			body,
			islam,
			boxed,
			cset,
			mset,
			env1,
			parlocs,
			nextslot,
			freeregs,
			mod,
		)
	} else {
		return xaCompileFnBody(
			flbl,
			fname,
			"",
			params,
			body,
			islam,
			boxed,
			cset,
			mset,
			env1,
			parlocs,
			nextslot,
			freeregs,
			mod,
		)
	}
}

// Emit a streamlined `-O2` function prologue for proven non-allocating functions without zero-initializing GC spill slots.
func xaRtProNoalloc(nslots any, acc any) any {
	buf := xaAsm(acc, push(5))
	buf_2 := xaAsm(buf, movRr(5, 4))
	buf_3 := xaAsm(buf_2, pushI(0))
	buf_4 := xaAsm(buf_3, push(3))
	buf_5 := xaAsm(buf_4, push(14))
	buf_6 := xaAsm(buf_5, push(15))
	extra := (nslots - 3)
	if (extra > 0) {
		return xaAsm(buf_6, subRi(4, (extra * 8)))
	} else {
		return buf_6
	}
}

// Check that a form or builtin name is not shadowed by function parameters, module functions, or globals for shrink-wrapping.
func xaSwUnshadP(hn any, pnames any, mod any) any {
	low := stringDowncase(hn)
	return ((xaPnamesFindIdx(hn, pnames, 0) == nil) &&
		(xaPnamesFindIdx(low, pnames, 0) == nil) &&
		(xaSbGet(hn, xaCmodXcmfuns(mod)) == nil) &&
		(xaSbGet(low, xaCmodXcmfuns(mod)) == nil) &&
		(xaSbGet(low, xaCmodXcmglobs(mod)) == nil))
}

// Classify a quoted datum (`nil`, fixnum, or symbol) as a shrink-wrap fast-return atom descriptor.
func xaSwQvalAtom(qv any) any {
	if (qv == nil) {
		return []any{alSym("imm"), 7}
	} else if (numberp(qv) && alTruthy(xaFixnumFits(qv))) {
		return []any{alSym("imm"), (qv * 8)}
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		if alEqual(low, "t") {
			return []any{alSym("rt-t")}
		} else {
			return []any{alSym("sym"), low}
		}
	} else {
		return nil
	}
}

// Classify a trivial expression (parameter register, `nil`, `t`, fixnum, or quoted atom) returnable without building a frame.
func xaSwLeafVal(expr any, pnames any, mod any) any {
	if (expr == nil) {
		return []any{alSym("imm"), 7}
	} else if (numberp(expr) && alTruthy(xaFixnumFits(expr))) {
		return []any{alSym("imm"), (expr * 8)}
	} else if symbolp(expr) {
		nm := alStr(expr)
		pidx := xaPnamesFindIdx(nm, pnames, 0)
		if ((pidx == nil) == nil) {
			return []any{alSym("reg"), xaArgReg(pidx)}
		} else if (alEqual(nm, "nil") && (xaSbGet("nil", xaCmodXcmglobs(mod)) == nil)) {
			return []any{alSym("imm"), 7}
		} else if (alEqual(nm, "t") && (xaSbGet("t", xaCmodXcmglobs(mod)) == nil)) {
			return []any{alSym("rt-t")}
		} else {
			return nil
		}
	} else if (pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "quote") &&
		pairp(alTail(expr)) &&
		(alTail(alTail(expr)) == nil)) {
		return xaSwQvalAtom(nth(1, expr))
	} else {
		return nil
	}
}

// Match a shrink-wrap fixnum comparison operand (literal or unboxed fixnum-typed parameter register).
func xaSwFxOperand(e any, pnames any, ctx any, allowbig any) any {
	if (numberp(e) && alTruthy(xaFixnumFits(e))) {
		return []any{alSym("imm"), (e * 8)}
	} else if symbolp(e) {
		nm := alStr(e)
		pidx := xaPnamesFindIdx(nm, pnames, 0)
		if (((pidx == nil) == nil) && (allowbig == nil) && alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1)) {
			return []any{alSym("reg"), xaArgReg(pidx)}
		} else {
			return nil
		}
	} else if (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "quote") &&
		pairp(alTail(e)) &&
		(alTail(alTail(e)) == nil) &&
		numberp(nth(1, e)) &&
		alTruthy(xaFixnumFits(nth(1, e)))) {
		return []any{alSym("imm"), (nth(1, e) * 8)}
	} else {
		return nil
	}
}

// Match both operands of an `(eq a b)` shrink-wrap guard as register/immediate/symbol atoms.
func xaSwMatchEqArgs(e1 any, e2 any, pnames any, mod any) any {
	v1 := xaSwLeafVal(e1, pnames, mod)
	if (v1 == nil) {
		return nil
	} else {
		v2 := xaSwLeafVal(e2, pnames, mod)
		if (v2 == nil) {
			return nil
		} else {
			return alCons(v1, v2)
		}
	}
}

// Match both operands of a fixnum comparison shrink-wrap guard as fixnum literals or fixnum-typed parameters.
func xaSwMatchFxArgs(e1 any, e2 any, pnames any, ctx any, allowbig any) any {
	v1 := xaSwFxOperand(e1, pnames, ctx, allowbig)
	if (v1 == nil) {
		return nil
	} else {
		v2 := xaSwFxOperand(e2, pnames, ctx, allowbig)
		if (v2 == nil) {
			return nil
		} else {
			return alCons(v1, v2)
		}
	}
}

// Map a low-tag predicate name (`pairp`/`stringp`/`symbolp`/`functionp`) to its 3-bit runtime tag for shrink-wrapping.
func xaSwTagOfPred(hn any) any {
	if alEqual(hn, "pairp") {
		return 1
	} else if alEqual(hn, "stringp") {
		return 2
	} else if alEqual(hn, "symbolp") {
		return 3
	} else if alEqual(hn, "functionp") {
		return 4
	} else {
		return nil
	}
}

// Map a fixnum comparison builtin name to its x86-64 condition code string for shrink-wrapping.
func xaSwFxcmpCc(hn any) any {
	if alEqual(hn, "fx<") {
		return "l"
	} else if alEqual(hn, "fx<=") {
		return "le"
	} else if alEqual(hn, "fx>") {
		return "g"
	} else if alEqual(hn, "fx>=") {
		return "ge"
	} else if alEqual(hn, "fx=") {
		return "e"
	} else {
		return nil
	}
}

// Push sub-conditions of `and`/`or` with incremented nesting depth onto the shrink-wrap guard validator worklist.
func xaSwPushArgsDepth(args any, depth any, wl any) any {
	if (args == nil) {
		return wl
	} else {
		return xaSwPushArgsDepth(alTail(args), depth, alCons(alCons(alHead(args), depth), wl))
	}
}

// Validate that an entry branch condition (up to depth 4) can execute framelessly using only argument registers and `r10`.
func xaSwTestLoop(wl any, pnames any, ctx any, allowbig any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		it := alHead(wl)
		rem := alTail(wl)
		expr := alHead(it)
		depth := alTail(it)
		if (depth > 4) {
			return nil
		} else if ((expr == nil) || (numberp(expr) && alTruthy(xaFixnumFits(expr)))) {
			return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
		} else if symbolp(expr) {
			nm := alStr(expr)
			if (((xaPnamesFindIdx(nm, pnames, 0) == nil) == nil) ||
				((alEqual(nm, "t") || alEqual(nm, "nil")) &&
					(xaSbGet(stringDowncase(nm), xaCmodXcmglobs(mod)) == nil))) {
				return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			argc := xaListLen(args)
			if (xaSwUnshadP(hn, pnames, mod) == nil) {
				return nil
			} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
				return xaSwTestLoop(xaSwPushArgsDepth(args, (depth + 1), rem), pnames, ctx, allowbig, mod)
			} else if (alEqual(argc, 1) && (alEqual(hn, "null") || alEqual(hn, "not"))) {
				return xaSwTestLoop(alCons(alCons(alHead(args), (depth + 1)), rem), pnames, ctx, allowbig, mod)
			} else if (alEqual(argc, 1) && (!(xaSwTagOfPred(hn) == nil))) {
				if (symbolp(alHead(args)) && (!(xaPnamesFindIdx(alStr(alHead(args)), pnames, 0) == nil))) {
					return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
				} else {
					return nil
				}
			} else if (alEqual(argc, 1) && alEqual(hn, "numberp")) {
				if (symbolp(alHead(args)) && (!(xaPnamesFindIdx(alStr(alHead(args)), pnames, 0) == nil))) {
					return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
				} else {
					return nil
				}
			} else if (alEqual(argc, 2) && alEqual(hn, "eq")) {
				if ((xaSwMatchEqArgs(alHead(args), nth(1, args), pnames, mod) == nil) == nil) {
					return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
				} else {
					return nil
				}
			} else if (alEqual(argc, 2) &&
				(!(xaSwFxcmpCc(hn) == nil)) &&
				((xaSwMatchFxArgs(alHead(args), nth(1, args), pnames, ctx, allowbig) == nil) == nil)) {
				return xaSwTestLoop(rem, pnames, ctx, allowbig, mod)
			} else {
				return nil
			}
		}
	}
}

// Recognize an unshadowed 3-argument `(if test then else)` form for shrink-wrap analysis.
func xaSwIsIf3P(expr any, pnames any, mod any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				symbolp(alHead(expr)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(expr)), "if"),
						func() any {
							return alAnd(alEqual(xaListLen(alTail(expr)), 3), func() any { return xaSwUnshadP("if", pnames, mod) })
						},
					)
				},
			)
		},
	)
}

// Recognize a frameless leaf return or 1-level nested `(if ...)` with at least one frameless leaf arm for shrink-wrapping.
func xaSwBranch1(e any, pnames any, ctx any, allowbig any, mod any) any {
	lv := xaSwLeafVal(e, pnames, mod)
	if ((lv == nil) == nil) {
		return []any{alSym("leaf"), lv}
	} else if alTruthy(xaSwIsIf3P(e, pnames, mod)) {
		tst := nth(1, e)
		if (xaSwTestLoop([]any{alCons(tst, 0)}, pnames, ctx, allowbig, mod) == nil) {
			return nil
		} else {
			l1 := xaSwLeafVal(nth(2, e), pnames, mod)
			l2 := xaSwLeafVal(nth(3, e), pnames, mod)
			if ((l1 == nil) && (l2 == nil)) {
				return nil
			} else {
				p1 := func() any { if (l1 == nil) { return nil }; return []any{alSym("leaf"), l1} }()
				p2 := func() any { if (l2 == nil) { return nil }; return []any{alSym("leaf"), l2} }()
				return []any{alSym("if"), tst, p1, p2}
			}
		}
	} else {
		return nil
	}
}

// Analyze a function body for `-O2` shrink-wrapping: detect an entry `(if ...)` whose fast path returns without a stack frame.
func xaSwAnalyze(body any, pnames any, ctx any, allowbig any, mod any) any {
	if ((pairp(body) == nil) || (!(alTail(body) == nil))) {
		return nil
	} else {
		e0 := alHead(body)
		if (xaSwIsIf3P(e0, pnames, mod) == nil) {
			return nil
		} else {
			tst := nth(1, e0)
			if (xaSwTestLoop([]any{alCons(tst, 0)}, pnames, ctx, allowbig, mod) == nil) {
				return nil
			} else {
				tp := xaSwBranch1(nth(2, e0), pnames, ctx, allowbig, mod)
				ep := xaSwBranch1(nth(3, e0), pnames, ctx, allowbig, mod)
				if ((tp == nil) && (ep == nil)) {
					return nil
				} else {
					return []any{alSym("if"), tst, tp, ep}
				}
			}
		}
	}
}

// Emit frameless shrink-wrap code loading an atom descriptor (`reg`/`imm`/`rt-t`/`sym`) into a register.
func xaSwEmitValInto(val any, reg any, mod any) any {
	k := alHead(val)
	if alEq(k, alSym("reg")) {
		if alEqual(nth(1, val), reg) {
			return mod
		} else {
			return xaEmit(mod, movRr(reg, nth(1, val)))
		}
	} else if alEq(k, alSym("imm")) {
		return xaEmit(mod, movRi(reg, nth(1, val)))
	} else if alEq(k, alSym("rt-t")) {
		return xaEmit(mod, movRrip(reg, "rt_val_t"))
	} else {
		pair := xaCmodInternSym(nth(1, val), mod)
		slbl := xaObjSym("xsym_", alHead(pair), alTail(pair))
		return xaEmit(alTail(pair), movRrip(reg, slbl))
	}
}

// Swap `<`/`>` and `<=`/`>=` condition codes when commuting operands of a shrink-wrap comparison.
func xaSwFlipCmpCc(cc any) any {
	if alEqual(cc, "l") {
		return "g"
	} else if alEqual(cc, "g") {
		return "l"
	} else if alEqual(cc, "le") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "le"
	} else {
		return cc
	}
}

// Emit a shrink-wrap comparison between an argument register and a register/immediate/symbol value followed by `jcc`.
func xaSwEmitCmpRegVal(reg any, val any, cc any, lbl any, mod any) any {
	k := alHead(val)
	if alEq(k, alSym("reg")) {
		m1 := xaEmit(mod, cmpRr(reg, nth(1, val)))
		return xaEmit(m1, jcc(cc, lbl))
	} else if (alEq(k, alSym("imm")) && alTruthy(xaI32Fits(nth(1, val)))) {
		m1 := xaEmit(mod, cmpRi(reg, nth(1, val)))
		return xaEmit(m1, jcc(cc, lbl))
	} else {
		return xaEmit(mod, xaSwEmitValInto(val, 10), cmpRr(reg, 10), jcc(cc, lbl))
	}
}

// Emit a frameless `(eq a b)` shrink-wrap conditional branch.
func xaSwEmitEq(v1 any, v2 any, wanttrue any, lbl any, mod any) any {
	cc := func() any { if alTruthy(wanttrue) { return "e" }; return "ne" }()
	if alEq(alHead(v1), alSym("reg")) {
		return xaSwEmitCmpRegVal(nth(1, v1), v2, cc, lbl, mod)
	} else if alEq(alHead(v2), alSym("reg")) {
		return xaSwEmitCmpRegVal(nth(1, v2), v1, cc, lbl, mod)
	} else {
		return xaEmit(mod, xaSwEmitValInto(v1, 0), xaSwEmitValInto(v2, 10), cmpRr(0, 10), jcc(cc, lbl))
	}
}

// Emit a frameless fixnum comparison shrink-wrap conditional branch.
func xaSwEmitFxcmp(v1 any, v2 any, cc any, wanttrue any, lbl any, mod any) any {
	jcc := func() any { if alTruthy(wanttrue) { return cc }; return xaInvCc(cc) }()
	if alEq(alHead(v1), alSym("reg")) {
		return xaSwEmitCmpRegVal(nth(1, v1), v2, jcc, lbl, mod)
	} else if alEq(alHead(v2), alSym("reg")) {
		return xaSwEmitCmpRegVal(nth(1, v2), v1, xaSwFlipCmpCc(jcc), lbl, mod)
	} else {
		return xaEmit(mod, xaSwEmitValInto(v1, 0), xaSwEmitValInto(v2, 10), cmpRr(0, 10), jcc(jcc, lbl))
	}
}

// Emit a frameless `numberp` (fixnum tag 0 or bignum tag 6) shrink-wrap conditional branch.
func xaSwEmitNump(reg any, wanttrue any, lbl any, mod any) any {
	if alTruthy(wanttrue) {
		return xaEmit(mod, testRi(reg, 7), jcc("e", lbl), leaRm(10, reg, -6), testRi(10, 7), jcc("e", lbl))
	} else {
		lp := xaCmodLabel(".Lsn", mod)
		lok := alHead(lp)
		return xaEmit(
			xaEmit(alTail(lp), testRi(reg, 7)),
			jcc("e", lok),
			leaRm(10, reg, -6),
			testRi(10, 7),
			jcc("ne", lbl),
			label(lok),
		)
	}
}

// Push a sequence of short-circuit branch items onto the shrink-wrap branch emission stack.
func xaSwPushChainBrs(revargs any, lastwt any, lastlbl any, midwt any, midlbl any, rem any) any {
	if (revargs == nil) {
		return rem
	} else {
		it := []any{
			alSym("br"),
			alHead(revargs),
			func() any { if (rem == nil) { return lastwt }; return midwt }(),
			func() any { if (rem == nil) { return lastlbl }; return midlbl }(),
		}
		return xaSwPushChainBrs(alTail(revargs), lastwt, lastlbl, midwt, midlbl, alCons(it, rem))
	}
}

// Expand `and`/`or` into short-circuit branch items and optional skip labels for shrink-wrap emission.
func xaSwPushAndor(isand any, args any, wanttrue any, lbl any, rem any, mod any) any {
	if (args == nil) {
		hits := func() any { if alTruthy(isand) { return wanttrue }; return (wanttrue == nil) }()
		return alCons(func() any { if alTruthy(hits) { return xaEmit(mod, jmp(lbl)) }; return mod }(), rem)
	} else if (alTail(args) == nil) {
		return alCons(mod, alCons([]any{alSym("br"), alHead(args), wanttrue, lbl}, rem))
	} else if alTruthy(func() any { if alTruthy(isand) { return (wanttrue == nil) }; return wanttrue }()) {
		return alCons(mod, xaSwPushChainBrs(reverse(args), wanttrue, lbl, wanttrue, lbl, rem))
	} else {
		lp := xaCmodLabel(".Lsws", mod)
		lskip := alHead(lp)
		nrem := alCons([]any{alSym("lbl"), lskip}, rem)
		midwt := func() any { if alTruthy(isand) { return nil }; return true }()
		s1 := alCons([]any{alSym("br"), alHead(reverse(args)), wanttrue, lbl}, nrem)
		return alCons(alTail(lp), xaSwPushChainBrs(alTail(reverse(args)), midwt, lskip, midwt, lskip, s1))
	}
}

// Emit frameless shrink-wrap branch instructions for `and`/`or`/`not`/tag-pred/`numberp`/`eq`/`fx*` comparisons.
func xaSwEmitBrHead(expr any, wanttrue any, lbl any, rem any, pnames any, ctx any, allowbig any, mod any) any {
	hn := alStr(alHead(expr))
	args := alTail(expr)
	if alEqual(hn, "and") {
		ar := xaSwPushAndor(true, args, wanttrue, lbl, rem, mod)
		return xaSwBrLoop(alTail(ar), pnames, ctx, allowbig, alHead(ar))
	} else if alEqual(hn, "or") {
		ar := xaSwPushAndor(nil, args, wanttrue, lbl, rem, mod)
		return xaSwBrLoop(alTail(ar), pnames, ctx, allowbig, alHead(ar))
	} else if (alEqual(hn, "null") || alEqual(hn, "not")) {
		return xaSwBrLoop(
			alCons([]any{alSym("br"), alHead(args), (wanttrue == nil), lbl}, rem),
			pnames,
			ctx,
			allowbig,
			mod,
		)
	} else {
		tag := xaSwTagOfPred(hn)
		if ((tag == nil) == nil) {
			reg := xaArgReg(xaPnamesFindIdx(alStr(alHead(args)), pnames, 0))
			return xaEmit(
				mod,
				leaRm(10, reg, (0 - tag)),
				testRi(10, 7),
				jcc(func() any { if alTruthy(wanttrue) { return "e" }; return "ne" }(), lbl),
				xaSwBrLoop(rem, pnames, ctx, allowbig),
			)
		} else if alEqual(hn, "numberp") {
			reg := xaArgReg(xaPnamesFindIdx(alStr(alHead(args)), pnames, 0))
			return xaSwBrLoop(rem, pnames, ctx, allowbig, xaSwEmitNump(reg, wanttrue, lbl, mod))
		} else if alEqual(hn, "eq") {
			ep := xaSwMatchEqArgs(alHead(args), nth(1, args), pnames, mod)
			return xaSwBrLoop(rem, pnames, ctx, allowbig, xaSwEmitEq(alHead(ep), alTail(ep), wanttrue, lbl, mod))
		} else {
			cc := xaSwFxcmpCc(hn)
			fp := xaSwMatchFxArgs(alHead(args), nth(1, args), pnames, ctx, allowbig)
			return xaSwBrLoop(
				rem,
				pnames,
				ctx,
				allowbig,
				xaSwEmitFxcmp(alHead(fp), alTail(fp), cc, wanttrue, lbl, mod),
			)
		}
	}
}

// Worklist emitter lowering validated shrink-wrap test expressions into conditional branches without clobbering arg regs.
func xaSwBrLoop(stk any, pnames any, ctx any, allowbig any, mod any) any {
	if (stk == nil) {
		return mod
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		if alEq(alHead(it), alSym("lbl")) {
			return xaSwBrLoop(rem, pnames, ctx, allowbig, xaEmit(mod, label(nth(1, it))))
		} else {
			expr := nth(1, it)
			wanttrue := nth(2, it)
			lbl := nth(3, it)
			if (expr == nil) {
				m1 := func() any { if (wanttrue == nil) { return xaEmit(mod, jmp(lbl)) }; return mod }()
				return xaSwBrLoop(rem, pnames, ctx, allowbig, m1)
			} else if numberp(expr) {
				m1 := func() any { if alTruthy(wanttrue) { return xaEmit(mod, jmp(lbl)) }; return mod }()
				return xaSwBrLoop(rem, pnames, ctx, allowbig, m1)
			} else if symbolp(expr) {
				nm := alStr(expr)
				pidx := xaPnamesFindIdx(nm, pnames, 0)
				if ((pidx == nil) == nil) {
					return xaEmit(
						mod,
						cmpRi(xaArgReg(pidx), 7),
						jcc(func() any { if alTruthy(wanttrue) { return "ne" }; return "e" }(), lbl),
						xaSwBrLoop(rem, pnames, ctx, allowbig),
					)
				} else {
					truthy := alEqual(nm, "t")
					m1 := func() any { if alEqual(truthy, wanttrue) { return xaEmit(mod, jmp(lbl)) }; return mod }()
					return xaSwBrLoop(rem, pnames, ctx, allowbig, m1)
				}
			} else {
				return xaSwEmitBrHead(expr, wanttrue, lbl, rem, pnames, ctx, allowbig, mod)
			}
		}
	}
}

// Lower a shrink-wrap decision tree into frameless fast-return `ret` paths and jumps to the heavy prologue label `lheavy`.
func xaSwPlanLoop(stk any, lheavy any, pnames any, ctx any, allowbig any, mod any) any {
	if (stk == nil) {
		return mod
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		if alEq(alHead(it), alSym("lbl")) {
			return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(mod, label(nth(1, it))))
		} else {
			p := nth(1, it)
			if (p == nil) {
				return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(mod, jmp(lheavy)))
			} else if alEq(alHead(p), alSym("leaf")) {
				m1 := xaSwEmitValInto(nth(1, p), 0, mod)
				return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(m1, ret()))
			} else {
				tst := nth(1, p)
				tp := nth(2, p)
				ep := nth(3, p)
				if (tp == nil) {
					m1 := xaSwBrLoop([]any{[]any{alSym("br"), tst, true, lheavy}}, pnames, ctx, allowbig, mod)
					return xaSwPlanLoop(alCons([]any{alSym("plan"), ep}, rem), lheavy, pnames, ctx, allowbig, m1)
				} else if (ep == nil) {
					m1 := xaSwBrLoop([]any{[]any{alSym("br"), tst, nil, lheavy}}, pnames, ctx, allowbig, mod)
					return xaSwPlanLoop(alCons([]any{alSym("plan"), tp}, rem), lheavy, pnames, ctx, allowbig, m1)
				} else {
					lp := xaCmodLabel(".Lswe", mod)
					lels := alHead(lp)
					m1 := xaSwBrLoop([]any{[]any{alSym("br"), tst, nil, lels}}, pnames, ctx, allowbig, alTail(lp))
					s1 := alCons([]any{alSym("plan"), tp}, alCons([]any{alSym("lbl"), lels}, alCons([]any{alSym("plan"), ep}, rem)))
					return xaSwPlanLoop(s1, lheavy, pnames, ctx, allowbig, m1)
				}
			}
		}
	}
}

// Attempt `-O2` shrink-wrapping on a function body, returning `(lheavy . swmod)` when a frameless fast path is emitted.
func xaMaybeEmitShrinkwrap(compbody any, pnames any, ctx0 any, allowbig any, mod any) any {
	plan := xaSwAnalyze(compbody, pnames, ctx0, allowbig, mod)
	if (plan == nil) {
		return nil
	} else {
		swmod0 := xaCmodUpd(mod, _code, nil, _cold, nil)
		lp := xaCmodLabel(".LswH", swmod0)
		lheavy := alHead(lp)
		swmod1 := xaSwPlanLoop([]any{[]any{alSym("plan"), plan}}, lheavy, pnames, ctx0, allowbig, alTail(lp))
		return alCons(lheavy, swmod1)
	}
}

// Compile a full non-leaf function: LICM preheader, body + cold paths, `$u` entry, shrink-wrap prefix, prologue, and entry guards.
func xaCompileFnBody(flbl any, fname any, bodylbl any, params any, body any, islam any, boxed any, cset any, mset any, env1 any, parlocs any, nextslot any, freeregs any, mod any) any {
	pnames := xaParamNamesList(params, nil)
	origbody := xaOrigFnBody(fname, body, mod)
	allowbig := xaBodyIsRawI64CtorP(fname, origbody, mod)
	pfix := xaSeedParamFix(fname, pnames, mset, allowbig, mod)
	rg := xaFnRetGuardType(fname, params, body, origbody, mset, allowbig, mod)
	ctx00 := makeXaFnctx(
		fname,
		bodylbl,
		env1,
		parlocs,
		nextslot,
		nextslot,
		boxed,
		cset,
		pnames,
		mset,
		nil,
		freeregs,
		0,
		pfix,
	)
	ctx0 := xaSeedO2BceFacts(fname, ctx00, mod)
	savedcode := xaCmodXcmcode(mod)
	savedcold := xaCmodXcmcold(mod)
	bo2 := xaO2RetguardO2val(rg, mod)
	bmod0 := xaCmodUpd(mod, _code, nil, _cold, nil, _o2, bo2)
	lr := xaMaybeLicmFn(body, bodylbl, pnames, mset, boxed, ctx0, bmod0)
	compbody := alHead(lr)
	ctx_in := nth(1, lr)
	licmcode := nth(2, lr)
	licmcold := nth(3, lr)
	bmod_in := nth(4, lr)
	rb := xaCgTightTcoSeq(compbody, true, ctx_in, bmod_in)
	ctxf := alHead(rb)
	bmod1 := alTail(rb)
	bodycode := reverse(xaCmodXcmcode(bmod1))
	coldcode := reverse(xaCmodXcmcold(bmod1))
	nslots := (3 + xaFnctxXfcmaxslot(ctxf))
	arity := xaListLen(params)
	profraw := xaProfRawBytes(fname, bmod1)
	ptypes := xaTypFnParams(fname, bmod1)
	hasu := xaFnEmitUEntryP(ptypes, arity, islam, bmod1)
	cansw := alAnd(
		xaCmodO2P(bmod1),
		func() any {
			return ((xaCmodXcmprof(bmod1) == nil) &&
				(xaCmodSandboxP(bmod1) == nil) &&
				(xaTraceActiveP(bmod1) == nil) &&
				(islam == nil) &&
				(boxed == nil) &&
				(cset == nil) &&
				(xaParlocsHasKind3P(parlocs) == nil) &&
				(rg == nil) &&
				(arity <= 6))
		},
	)
	swres := func() any { if alTruthy(cansw) { return xaMaybeEmitShrinkwrap(compbody, pnames, ctx0, allowbig, bmod1) }; return nil }()
	bmod2 := func() any { if (swres == nil) { return bmod1 }; return alTail(swres) }()
	buf := xaAsm(savedcode, label(flbl))
	buf_2 := func() any {
		if alTruthy(hasu) {
			return xaAsm(
				xaEmitParamGuardsPass(ptypes, 0, flbl, allowbig, bmod2, buf, arity),
				label(alCat(flbl, "$u")),
			)
		} else {
			return buf
		}
	}()
	buf_3 := func() any { if (swres == nil) { return buf_2 }; return xaAsm(xaRevPrepend(reverse(xaCmodXcmcode(bmod2)), buf_2), label(alHead(swres))) }()
	isnoalloc := alAnd(
		xaCmodO2P(bmod2),
		func() any {
			return alAnd(
				(xaCmodXcmprof(bmod2) == nil),
				func() any {
					return alAnd(
						(xaCmodSandboxP(bmod2) == nil),
						func() any {
							return alAnd(
								(islam == nil),
								func() any {
									return alAnd(
										(boxed == nil),
										func() any {
											return alAnd(
												(cset == nil),
												func() any {
													return alAnd(
														(xaParlocsHasKind3P(parlocs) == nil),
														func() any {
															return alAnd(
																(!(alTruthy(xaTraceMatchesP(xaCmodTraceFn(bmod2), fname)))),
																func() any {
																	return xaO2FnNoallocP(fname, bmod2)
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
	pfx := xaEmitPrologueStackGuard(bmod2, nil)
	pfx_2 := xaEmitLamCloSave(islam, pfx)
	pfx_3 := func() any { if alTruthy(hasu) { return xaEmitParamEntry(parlocs, 0, pfx_2) }; return xaEmitParamEntryTyped(parlocs, ptypes, 0, flbl, allowbig, bmod2, pfx_2) }()
	pfx_4 := xaEmitResetExtra(arity, pfx_3)
	pfx_5 := xaEmitProfEntry(fname, bmod2, pfx_4)
	pfx_6 := xaRevPrepend(licmcode, pfx_5)
	pfx_7 := xaEmitOptLabel(bodylbl, pfx_6)
	pfx_8 := xaEmitSandboxFuel(bmod2, pfx_7)
	chunks := []any{reverse(pfx_8), bodycode, coldcode, licmcold}
	dyn := func() any {
		if (alTruthy(isnoalloc) || (!alTruthy(xaCmodO2P(bmod2)))) {
			return nil
		} else {
			return xaGcdRun(
				chunks,
				nslots,
				3,
				xaCmodXcmdata(bmod2),
				xaCmodXcmdata(mod),
				map[any]any{},
				alWrap((alLen(alHead(chunks)) + alLen(bodycode))),
			)
		}
	}()
	buf_4 := func() any {
		if alTruthy(isnoalloc) {
			return xaRtProNoalloc(nslots, buf_3)
		} else if (dyn == nil) {
			return xaRtProWith(nslots, profraw, xaEmitSandboxStackchk(bmod2, nslots, buf_3))
		} else {
			return xaRtProDyn(
				nslots,
				profraw,
				nth(2, dyn),
				alHead(dyn),
				xaEmitSandboxStackchk(bmod2, nslots, buf_3),
			)
		}
	}()
	buf_5 := func() any { if (dyn == nil) { return xaGcdPushChunks(chunks, buf_4) }; return xaGcdRewrite(alHead(chunks), alTail(chunks), 0, nth(1, dyn), buf_4) }()
	return xaCmodUpd(bmod2, _code, buf_5, _cold, savedcold, _o2, xaCmodXcmo2(mod))
}

// Emit the counted-frame prologue of xa-gcd-run: push rbp, the initial count (3 = rbx/r14/r15 in running mode, the
// largest needed count in static mode) and rbx/r14/r15, then reserve the other GC slots and raw scratch without
// nil-filling them, nil-filling only the slots in INITMASK.
func xaRtProDyn(nslots any, rawb any, count any, initmask any, acc any) any {
	buf := xaAsm(acc, push(5))
	buf_2 := xaAsm(buf, movRr(5, 4))
	buf_3 := xaAsm(buf_2, pushI(count))
	buf_4 := xaAsm(buf_3, push(3))
	buf_5 := xaAsm(buf_4, push(14))
	buf_6 := xaAsm(buf_5, push(15))
	sub := ((8 * (nslots - 3)) + rawb)
	buf_7 := func() any { if (sub > 0) { return xaAsm(buf_6, subRi(4, sub)) }; return buf_6 }()
	return xaGcdEmitFills(initmask, 0, buf_7)
}

// Reserve 8 raw stack bytes for the entry RDTSC timestamp when profiling a named function.
func xaProfRawBytes(fname any, mod any) any {
	if (alTruthy(xaCmodXcmprof(mod)) && (alLen(fname) > 0)) {
		return 8
	} else {
		return 0
	}
}

// Store a lambda's incoming closure pointer (`r10`) into frame slot 0 (`[rbp-40]`) at lambda entry.
func xaEmitLamCloSave(islam any, acc any) any {
	if (islam == nil) {
		return acc
	} else {
		return xaAsm(acc, movMr(5, -40, 10))
	}
}

// Emit a 16-byte-aligned label when non-empty (used for self-TCO loop headers).
func xaEmitOptLabel(lbl any, acc any) any {
	if alEqual(alLen(lbl), 0) {
		return acc
	} else {
		buf := xaAsm(acc, align16())
		return xaAsm(buf, label(lbl))
	}
}

// Convert a 0..15 nibble to its lowercase hexadecimal character for JSON string escaping.
func xaHexDigit(d any) any {
	return alSub("0123456789abcdef", d, (d + 1))
}

// Format a control character code (`< 32`) as a JSON `\u00xx` escape sequence.
func xaJsonU00(c any) any {
	hi := alDiv(c, 16)
	lo := alMod(c, 16)
	return alCat("\\u00", alCat(xaHexDigit(hi), xaHexDigit(lo)))
}

// Iteratively escape quotes, backslashes, and control characters for `--trace` JSON output.
func xaJsonEscLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return xaJoinRev(acc)
	} else {
		c := alAt(s, i)
		p := func() any {
			if alEqual(c, 34) {
				return "\\\""
			} else if alEqual(c, 92) {
				return "\\\\"
			} else if alEqual(c, 10) {
				return "\\n"
			} else if alEqual(c, 13) {
				return "\\r"
			} else if alEqual(c, 9) {
				return "\\t"
			} else if (c < 32) {
				return xaJsonU00(c)
			} else {
				return alSub(s, i, (i + 1))
			}
		}()
		return xaJsonEscLoop(s, (i + 1), n, alCons(p, acc))
	}
}

// Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
func xaJsonEscStr(s any) any {
	return xaStdJxLoop(s, 0, alLen(s), nil)
}

// Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
func xaTraceFreshParams(params any, idx any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaTraceFreshParams(
			alTail(params),
			(idx + 1),
			alCons(alSym(alCat("__xa_tr_p", alStr(idx))), acc),
		)
	}
}

// Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
func xaTraceParamBnds(params any, tparams any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaTraceParamBnds(
			alTail(params),
			alTail(tparams),
			alCons([]any{alHead(params), alHead(tparams)}, acc),
		)
	}
}

// Reuse AIR's return-arity analysis on the uninstrumented functions. A
// dynamic tail call reserves all result slots so its caller can still bind
// any of the values, including the nils supplied for unavailable slots.
func xaTraceRetcntDefs(names any, funs any, declarations any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		fn := xaSbGetVal(name, funs)
		body := nth(3, fn)
		externP := (body == nil)
		params := xaParamNamesList(nth(2, fn), nil)
		scalarP := alEqual(xaSbGetVal(name, declarations), 1)
		arity := func() any { if (alTruthy(externP) && (!alTruthy(scalarP))) { return -1 }; return 1 }()
		item := []any{
			name,
			nil,
			arity,
			0,
			body,
			nil,
			nil,
			nil,
			alOr(externP, func() any { return scalarP }),
			params,
		}
		return xaTraceRetcntDefs(alTail(names), funs, declarations, alCons(item, acc))
	}
}

// Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
func xaTraceRetcounts(mod any) any {
	funs := xaCmodXcmfuns(mod)
	declarations := xaNthSafe(5, xaCmodCflags(mod))
	defs := xaTraceRetcntDefs(
		func() any { if (funs == nil) { return nil }; return mapKeys(funs) }(),
		funs,
		declarations,
		nil,
	)
	seed := xaAirLFnsigsToRetmapDefs(defs, map[any]any{})
	return xaAirLRetcntFpLoop(defs, seed, alWrap((xaListLen(defs) + 2)))
}

// Test whether a compiler runtime flag consumes the following argv element as its value.
func xaCliValFlagP(a any) any {
	return xaStrIn(
		a,
		"--call",
		"--args",
		"--arg",
		"--int-arg",
		"--file-arg",
		"--file-arg2",
		"--aln-file-arg",
		"--aln-manifest",
		"--out",
		"--out-elf",
		"--out-elf-hex",
		"--out-elf-raw",
		"--jit-aln",
		"--gc-size",
		"--gc-thresh",
		"-s",
		"--bench",
		"--repl-init",
		"--repl-step",
		"--repl-reply",
		"--turn-sep",
		"--script-file",
	)
}

// Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
func xaCliNoTypecheckLoop(argv any) any {
	if (pairp(argv) == nil) {
		return nil
	} else {
		a := alHead(argv)
		if alEqual(a, "--") {
			return nil
		} else if alEqual(a, "--no-typecheck") {
			return true
		} else if alTruthy(xaCliValFlagP(a)) {
			rest := alTail(argv)
			if pairp(rest) {
				return xaCliNoTypecheckLoop(alTail(rest))
			} else {
				return nil
			}
		} else {
			return xaCliNoTypecheckLoop(alTail(argv))
		}
	}
}

// Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
// !caps: !io
func xaCliNoTypecheckDirectP() any {
	av := sysArgv()
	if pairp(av) {
		return xaCliNoTypecheckLoop(alTail(av))
	} else {
		return nil
	}
}

// Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
func xaCliNoTypecheckP() any {
	r := xaTry(
		func() any {
			return sysArgv()
		},
	)
	if (alEq(alVecRef(r, 0), alSym("ok")) && pairp(alVecRef(r, 1))) {
		return xaCliNoTypecheckLoop(alTail(alVecRef(r, 1)))
	} else {
		return nil
	}
}

// Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
func xaCliStrictTypesLoop(argv any) any {
	if (pairp(argv) == nil) {
		return nil
	} else {
		a := alHead(argv)
		if alEqual(a, "--") {
			return nil
		} else if alEqual(a, "--strict-types") {
			return true
		} else if alTruthy(xaCliValFlagP(a)) {
			rest := alTail(argv)
			if pairp(rest) {
				return xaCliStrictTypesLoop(alTail(rest))
			} else {
				return nil
			}
		} else {
			return xaCliStrictTypesLoop(alTail(argv))
		}
	}
}

// Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
// !caps: !io
func xaCliStrictTypesDirectP() any {
	av := sysArgv()
	if pairp(av) {
		return xaCliStrictTypesLoop(alTail(av))
	} else {
		return nil
	}
}

// Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
func xaCliStrictTypesP() any {
	r := xaTry(
		func() any {
			return sysArgv()
		},
	)
	if (alEq(alVecRef(r, 0), alSym("ok")) && pairp(alVecRef(r, 1))) {
		return xaCliStrictTypesLoop(alTail(alVecRef(r, 1)))
	} else {
		return nil
	}
}

// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5 and slot 7 (`pend`).
func xaCflagsWithTc(cflags any, noTc any, strictTc any) any {
	pend := xaNthSafe(7, cflags)
	if ((noTc == nil) && (strictTc == nil)) {
		return cflags
	} else if (strictTc == nil) {
		if (pend == nil) {
			return []any{
				xaNthSafe(0, cflags),
				xaNthSafe(1, cflags),
				xaNthSafe(2, cflags),
				xaNthSafe(3, cflags),
				xaNthSafe(4, cflags),
				xaNthSafe(5, cflags),
				true,
			}
		} else {
			return []any{
				xaNthSafe(0, cflags),
				xaNthSafe(1, cflags),
				xaNthSafe(2, cflags),
				xaNthSafe(3, cflags),
				xaNthSafe(4, cflags),
				xaNthSafe(5, cflags),
				true,
				pend,
			}
		}
	} else {
		return []any{
			xaNthSafe(0, cflags),
			xaNthSafe(1, cflags),
			xaNthSafe(2, cflags),
			xaNthSafe(3, cflags),
			xaNthSafe(4, cflags),
			xaNthSafe(5, cflags),
			(!(noTc == nil)),
			pend,
			true,
		}
	}
}

// Return `cflags` with slot 6 (`no-tc`) set to `t` when `no-tc` is truthy, preserving slots 0..5, slot 7 (`pend`), and slot 8 (`strict-tc`).
func xaCflagsWithNoTc(cflags any, noTc any) any {
	if (noTc == nil) {
		return cflags
	} else {
		return xaCflagsWithTc(cflags, true, xaNthSafe(8, cflags))
	}
}

// Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
func xaCmodNoTypecheckP(mod any) any {
	return (!(xaNthSafe(6, xaCmodCflags(mod)) == nil))
}

// Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
func xaCmodStrictTypesP(mod any) any {
	cf := xaCmodCflags(mod)
	return ((xaNthSafe(6, cf) == nil) && (!(xaNthSafe(8, cf) == nil)))
}

// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
func xaTraceCacheRetcounts(mod any) any {
	if (xaCmodTraceFn(mod) == nil) {
		return mod
	} else {
		cf := xaCmodCflags(mod)
		return xaCmodSetCflags(
			mod,
			xaCflagsWithTc(
				[]any{
					nth(0, cf),
					nth(1, cf),
					nth(2, cf),
					nth(3, cf),
					xaTraceRetcounts(mod),
					xaNthSafe(5, cf),
					nil,
					xaNthSafe(7, cf),
				},
				xaNthSafe(6, cf),
				xaNthSafe(8, cf),
			),
		)
	}
}

// Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
func xaTraceRetcnt(name any, params any, body any, mod any) any {
	if alEqual(xaCmodDeclaredRetcnt(name, mod), 1) {
		return 1
	} else {
		cached := xaNthSafe(4, xaCmodCflags(mod))
		counts := func() any { if (cached == nil) { return xaTraceRetcounts(mod) }; return cached }()
		return xaAirLRetcntCapacity(xaAirLInferFnRetcnt(body, xaParamNamesList(params, nil), counts))
	}
}

// Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
func xaTraceResultNames(n any, idx any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		return xaTraceResultNames(n, alWrap((idx + 1)), alCons(alSym(alCat("__xa_tr_r", alStr(idx))), acc))
	}
}

// Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
func xaWrapTraceBody(fname any, params any, tparams any, body any, retcnt any) any {
	pbnds := xaTraceParamBnds(params, tparams, nil)
	bodyExpr := func() any {
		if (pbnds == nil) {
			if (body == nil) {
				return nil
			} else if (alTail(body) == nil) {
				return alHead(body)
			} else {
				return alCons(alSym("let"), alCons(nil, body))
			}
		} else if (body == nil) {
			return []any{alSym("let"), pbnds, nil}
		} else {
			return alCons(alSym("let"), alCons(pbnds, body))
		}
	}()
	efn := xaJsonEscStr(fname)
	results := xaTraceResultNames(retcnt, 0, nil)
	primary := alHead(results)
	emit := []any{
		alSym("print-err"),
		[]any{
			alSym("cat"),
			alCat("TRACE {\"fn\":\"", alCat(efn, "\",\"args\":")),
			[]any{
				alSym("cat"),
				alSym("__xa_tr_args"),
				[]any{
					alSym("cat"),
					",\"ret\":",
					[]any{
						alSym("cat"),
						[]any{alSym("xa-std-json-str"), []any{alSym("format-sexp"), primary}},
						[]any{
							alSym("cat"),
							",\"ns\":",
							[]any{
								alSym("cat"),
								[]any{alSym("str"), []any{alSym("-"), []any{alSym("sys-time-ns")}, alSym("__xa_tr_t0")}},
								"}",
							},
						},
					},
				},
			},
		},
	}
	resultExpr := func() any { if (retcnt == 1) { return []any{alSym("let"), []any{[]any{primary, bodyExpr}}, emit, primary} }; return []any{alSym("mv-let"), results, bodyExpr, emit, alCons(alSym("values"), results)} }()
	return []any{
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("__xa_tr_args"),
					[]any{alSym("xa-std-json-str"), []any{alSym("format-sexp"), alCons(alSym("list"), tparams)}},
				},
			},
			[]any{alSym("let"), []any{[]any{alSym("__xa_tr_t0"), []any{alSym("sys-time-ns")}}}, resultExpr},
		},
	}
}

// Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
func xaMaybeTraceFn(fname any, params any, body any, mod any) any {
	if alTruthy(xaTraceMatchesP(xaCmodTraceFn(mod), fname)) {
		tparams := xaTraceFreshParams(params, 0, nil)
		retcnt := xaTraceRetcnt(fname, params, body, mod)
		return alCons(tparams, xaWrapTraceBody(fname, params, tparams, body, retcnt))
	} else {
		return alCons(params, body)
	}
}

// Compile every top-level function and its immediate lifted lambdas in module order into the module's IR buffer.
func xaCompileDefunsLoop(names any, mod any) any {
	if (names == nil) {
		return mod
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		params := nth(2, frec)
		body := nth(3, frec)
		flbl := xaFnLblOf(fid, fname, mod)
		tr := xaMaybeTraceFn(fname, params, body, mod)
		__th_1 := mod
		__th_2 := xaCompileFnCommon(flbl, fname, alHead(tr), alTail(tr), nil, nil, __th_1)
		__th_3 := xaCompileLambdasLoop(__th_2)
		return xaCompileDefunsLoop(alTail(names), __th_3)
	}
}

// Drain and compile all lifted lambda bodies (including nested lambdas discovered during lambda compilation) until empty.
func xaCompileLambdasLoop(mod any) any {
	lams := xaCmodXcmlams(mod)
	if (lams == nil) {
		return mod
	} else {
		__th_1 := xaCmodUpd(mod, _lams, nil)
		__th_2 := xaCompileLamBatch(reverse(lams), __th_1)
		return xaCompileLambdasLoop(__th_2)
	}
}

// Compile one batch of lifted `(lid params body fspecs)` lambda records into `xlam_*` functions.
func xaCompileLamBatch(lams any, mod any) any {
	if (lams == nil) {
		return mod
	} else {
		lr := alHead(lams)
		lid := alHead(lr)
		ps := nth(1, lr)
		body := nth(2, lr)
		fspecs := nth(3, lr)
		llbl := xaObjSym("xlam_", lid, mod)
		mod2 := xaCompileFnCommon(llbl, "", ps, body, fspecs, true, mod)
		return xaCompileLamBatch(alTail(lams), mod2)
	}
}

// Emit a fixed runtime-hook trampoline (`xfn___xa_*`) jumping to the stdlib implementation or `rt_err_type` if shaken out.
func xaEmitHookAlias(hlbl any, fname any, mod any) any {
	if alTruthy(xaStrInListP(fname, xaCmodXcmfunord(mod))) {
		hit := xaSbGet(fname, xaCmodXcmfuns(mod))
		fid := alHead(alTail(hit))
		flbl := xaFnLblOf(fid, fname, mod)
		m1 := xaEmit(mod, label(hlbl))
		return xaEmit(m1, jmp(flbl))
	} else {
		m1 := xaEmit(mod, label(hlbl))
		return xaEmit(m1, jmp("rt_err_type"))
	}
}

// Emit all fixed runtime-to-stdlib bridge hooks (`parse-lisp`, `format-sexp`, `format-program`, `sort-keys`, `f64-parse`).
func xaEmitStdlibHooksIn(mod any) any {
	__th_1 := mod
	__th_2 := xaEmitHookAlias("xfn___xa_parse_lisp", "xa-std-parse-lisp", __th_1)
	__th_3 := xaEmitHookAlias("xfn___xa_format_sexp", "xa-std-format-sexp", __th_2)
	__th_4 := xaEmitHookAlias("xfn___xa_format_program", "xa-std-format-program", __th_3)
	__th_5 := xaEmitHookAlias("xfn___xa_sort_keys", "xa-std-sort-keys", __th_4)
	return xaEmitHookAlias("xfn___xa_f64_parse", "xa-std-f64-parse", __th_5)
}

// Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
func xaObjSym(pfx any, id any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat(pfx, alStr(id))
	} else {
		return xaCat3(op, pfx, alStr(id))
	}
}

// Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
func xaIsLocalFnP(fname any, mod any) any {
	hit := xaSbGet(fname, xaCmodXcmlocals(mod))
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
func xaFnLblOf(fid any, fname any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat("xfn_", alStr(fid))
	} else if alTruthy(xaIsLocalFnP(fname, mod)) {
		return xaCat3(op, "xfn:", fname)
	} else {
		return alCat("xfn:", fname)
	}
}

// Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
func xaCloLblOf(fid any, fname any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat("xclo_", alStr(fid))
	} else if alTruthy(xaIsLocalFnP(fname, mod)) {
		return xaCat3(op, "xclo:", fname)
	} else {
		return alCat("xclo:", fname)
	}
}

// Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
func xaCtxAllocSlot(ctx any) any {
	s := xaFnctxXfcslot(ctx)
	ns := (s + 1)
	mx := xaMax2(xaFnctxXfcmaxslot(ctx), ns)
	nctx := xaFnctxUpd(ctx, _slot, ns, _maxslot, mx)
	return alCons(s, nctx)
}

// Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
func xaCtxAllocSlots(cnt any, ctx any) any {
	s := xaFnctxXfcslot(ctx)
	ns := (s + cnt)
	mx := xaMax2(xaFnctxXfcmaxslot(ctx), ns)
	nctx := xaFnctxUpd(ctx, _slot, ns, _maxslot, mx)
	return alCons(s, nctx)
}

// Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
func xaCtxRestoreSlot(saved any, ctx any) any {
	return xaFnctxUpd(ctx, _slot, saved)
}

// Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
func xaCgIntInto(n any, reg any, mod any) any {
	if alTruthy(xaFixnumFits(n)) {
		return xaCgIntFixInto(n, reg, mod)
	} else {
		pair := xaCmodInternBig(alStr(n), mod)
		bid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xbig_", bid, mod2)
		return xaEmit(mod2, movRrip(reg, lbl))
	}
}

// Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
func xaCgIntFixInto(n any, reg any, mod any) any {
	n8 := (n * 8)
	return xaEmit(mod, movRi(reg, n8))
}

// Materialize an integer literal into the primary result register rax.
func xaCgInt(n any, mod any) any {
	return xaCgIntInto(n, 0, mod)
}

// Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
func xaCgStrInto(s any, reg any, mod any) any {
	if alEqual(alLen(s), 0) {
		return xaEmit(mod, movRrip(reg, "rt_val_empty_str"))
	} else {
		pair := xaCmodInternStr(s, mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xstr_", sid, mod2)
		mod3 := xaEmit(mod2, leaRip(reg, lbl))
		return xaEmit(mod3, addRi(reg, 2))
	}
}

// Materialize a string literal into rax.
func xaCgStr(s any, mod any) any {
	return xaCgStrInto(s, 0, mod)
}

// Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
func xaCgSymLitInto(sname any, reg any, mod any) any {
	low := stringDowncase(sname)
	if alEqual(low, "t") {
		return xaEmit(mod, movRrip(reg, "rt_val_t"))
	} else {
		pair := xaCmodInternSym(low, mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xsym_", sid, mod2)
		return xaEmit(mod2, movRrip(reg, lbl))
	}
}

// Materialize a symbol literal into rax.
func xaCgSymLit(sname any, mod any) any {
	return xaCgSymLitInto(sname, 0, mod)
}

// Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
func xaInitSymsBuf(symord any, objpfx any, buf any) any {
	if (symord == nil) {
		return buf
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		idstr := alStr(sid)
		slbl := func() any { if (alLen(objpfx) == 0) { return alCat("xsym_", idstr) }; return xaCat3(objpfx, "xsym_", idstr) }()
		nlbl := func() any { if (alLen(objpfx) == 0) { return alCat("xsymn_", idstr) }; return xaCat3(objpfx, "xsymn_", idstr) }()
		b1 := xaAsm(buf, leaRip(7, nlbl), movRi(6, alLen(nm)), call("rt_intern_buf"), movRipr(slbl, 0))
		return xaInitSymsBuf(alTail(symord), objpfx, b1)
	}
}

// Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
func xaInitBigsBuf(bigord any, objpfx any, buf any) any {
	if (bigord == nil) {
		return buf
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		idstr := alStr(bid)
		blbl := func() any { if (alLen(objpfx) == 0) { return alCat("xbig_", idstr) }; return xaCat3(objpfx, "xbig_", idstr) }()
		nlbl := func() any { if (alLen(objpfx) == 0) { return alCat("xbign_", idstr) }; return xaCat3(objpfx, "xbign_", idstr) }()
		b1 := xaAsm(buf, leaRip(7, nlbl), movRi(6, alLen(dec)), call("rt_cstr_to_num"), movRipr(blbl, 0))
		return xaInitBigsBuf(alTail(bigord), objpfx, b1)
	}
}

// Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
func xaInitQenvLbl(pfx any, id any, objpfx any) any {
	if (alLen(objpfx) == 0) {
		return alCat(pfx, alStr(id))
	} else {
		return xaCat3(objpfx, pfx, alStr(id))
	}
}

// Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
func xaInitPreinternQelems(xs any, slot any, maxs any, w any, mod any) any {
	if (xs == nil) {
		return []any{maxs, w, mod}
	} else {
		r := xaInitPreinternQval(alHead(xs), slot, maxs, w, mod)
		return xaInitPreinternQelems(alTail(xs), slot, nth(0, r), nth(1, r), nth(2, r))
	}
}

// Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
func xaInitPreinternQmap(pairs any, slot any, maxs any, w any, mod any) any {
	return xaInitPreinternQval(pairs, slot, maxs, alWrap((w + 2)), mod)
}

// Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark.
func xaInitPreinternQvec(elems any, slot any, maxs any, w any, mod any) any {
	if (xaChkPlen(elems, 0) < 0) {
		panic("Malformed vector literal: improper argument list")
	} else {
		n := xaListLen(elems)
		if (n == 0) {
			return []any{maxs, alWrap((w + 3)), mod}
		} else {
			slot1 := alWrap((slot + n))
			max1 := func() any { if (slot1 > maxs) { return slot1 }; return maxs }()
			return xaInitPreinternQelems(elems, slot1, max1, alWrap((w + 3)), mod)
		}
	}
}

// Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
func xaInitPreinternQlist(qv any, slot any, maxs any, w any, mod any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	slot1 := alWrap((slot + 1))
	max1 := func() any { if (slot1 > maxs) { return slot1 }; return maxs }()
	rt := xaInitPreinternQval(tail, slot1, max1, alWrap((w + 1)), mod)
	return xaInitPreinternQelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))
}

// Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
func xaInitPreinternQval(qv any, slot any, maxs any, w any, mod any) any {
	if (qv == nil) {
		return []any{maxs, alWrap((w + 1)), mod}
	} else if numberp(qv) {
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if alTruthy(xaFixnumFits(qv)) { return mod }; return alTail(xaCmodInternBig(alStr(qv), mod)) }(),
		}
	} else if stringp(qv) {
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if (alLen(qv) == 0) { return mod }; return alTail(xaCmodInternStr(qv, mod)) }(),
		}
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if alEqual(low, "t") { return mod }; return alTail(xaCmodInternSym(low, mod)) }(),
		}
	} else if f64p(qv) {
		fs := f64ToStr(qv)
		return []any{
			maxs,
			alWrap((w + 2)),
			func() any { if (alLen(fs) == 0) { return mod }; return alTail(xaCmodInternStr(fs, mod)) }(),
		}
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		return xaInitPreinternQvec(alTail(qv), slot, maxs, w, mod)
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		return xaInitPreinternQmap(alTail(qv), slot, maxs, w, mod)
	} else {
		return xaInitPreinternQlist(qv, slot, maxs, w, mod)
	}
}

// Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
func xaInitPreinternQuotes(quos any, slot any, maxs any, totw any, wacc any, mod any) any {
	if (quos == nil) {
		return []any{maxs, totw, reverse(wacc), mod}
	} else {
		ent := alHead(quos)
		r := xaInitPreinternQval(alTail(ent), slot, maxs, 0, mod)
		nmax := nth(0, r)
		qw := nth(1, r)
		nmod := nth(2, r)
		return xaInitPreinternQuotes(
			alTail(quos),
			slot,
			nmax,
			alWrap((totw + qw)),
			alCons(alCons(qw, ent), wacc),
			nmod,
		)
	}
}

// Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitStrBuf(s any, reg any, qenv any, acc any) any {
	if (alLen(s) == 0) {
		return alCons([]any{16, reg, "rt_val_empty_str"}, acc)
	} else {
		lbl := xaInitQenvLbl("xstr_", alGet(alAt(qenv, 1), s), alAt(qenv, 3))
		return alCons([]any{11, reg, 2}, alCons([]any{15, reg, lbl}, acc))
	}
}

// Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
func xaInitQvalAtomP(qv any) any {
	return ((qv == nil) || (numberp(qv) && (!f64p(qv))) || stringp(qv) || symbolp(qv))
}

// Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitQmapBuf(pairs any, slot any, qenv any, acc any) any {
	a1 := xaInitEmitQvalDst(pairs, 7, slot, qenv, acc)
	return alCons([]any{9, "rt_b_map_from_pairs"}, a1)
}

// Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitQvecLoopBuf(elems any, sl any, slot1 any, qenv any, acc any) any {
	if (elems == nil) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaInitEmitQvalDst(alHead(elems), 0, slot1, qenv, __th_1)
		__th_3 := alCons([]any{3, 5, xaSlotOff(sl), 0}, __th_2)
		return xaInitEmitQvecLoopBuf(alTail(elems), alWrap((sl - 1)), slot1, qenv, __th_3)
	}
}

// Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitQvecBuf(elems any, slot any, qenv any, acc any) any {
	n := xaListLen(elems)
	if (n == 0) {
		return alCons([]any{9, "rt_b_vec"}, alCons([]any{4, 6, 0}, alCons([]any{4, 7, 0}, acc)))
	} else {
		slot1 := alWrap((slot + n))
		topsl := alWrap((slot1 - 1))
		a1 := xaInitEmitQvecLoopBuf(elems, topsl, slot1, qenv, acc)
		return alCons([]any{9, "rt_b_vec"}, alCons([]any{14, 6, 5, xaSlotOff(topsl)}, alCons([]any{4, 7, n}, a1)))
	}
}

// Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
// steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
func xaInitEmitQlistConsBuf(revs any, toff any, slot1 any, qenv any, acc any) any {
	if (revs == nil) {
		return acc
	} else {
		el := alHead(revs)
		if alTruthy(xaInitQvalAtomP(el)) {
			__th_1 := acc
			__th_2 := alCons([]any{1, 6, 0}, __th_1)
			__th_3 := xaInitEmitQvalDst(el, 7, slot1, qenv, __th_2)
			__th_4 := alCons([]any{9, "rt_b_cons"}, __th_3)
			return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, __th_4)
		} else {
			a1 := alCons([]any{3, 5, toff, 0}, acc)
			a2 := xaInitEmitQvalDst(el, 7, slot1, qenv, a1)
			a3 := alCons([]any{9, "rt_b_cons"}, alCons([]any{2, 6, 5, toff}, a2))
			return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, a3)
		}
	}
}

// Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
func xaInitEmitQlistBuf(qv any, slot any, qenv any, acc any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	toff := xaSlotOff(slot)
	slot1 := alWrap((slot + 1))
	el0 := alHead(revs)
	if alTruthy(xaInitQvalAtomP(el0)) {
		__th_1 := acc
		__th_2 := xaInitEmitQvalDst(tail, 6, slot1, qenv, __th_1)
		__th_3 := xaInitEmitQvalDst(el0, 7, slot1, qenv, __th_2)
		__th_4 := alCons([]any{9, "rt_b_cons"}, __th_3)
		return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, __th_4)
	} else {
		a1 := xaInitEmitQvalDst(tail, 0, slot1, qenv, acc)
		a2 := alCons([]any{3, 5, toff, 0}, a1)
		a3 := xaInitEmitQvalDst(el0, 7, slot1, qenv, a2)
		a4 := alCons([]any{9, "rt_b_cons"}, alCons([]any{2, 6, 5, toff}, a3))
		return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, a4)
	}
}

// Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
func xaInitEmitQvalDst(qv any, dst any, slot any, qenv any, acc any) any {
	if (qv == nil) {
		return alCons([]any{4, dst, 7}, acc)
	} else if (numberp(qv) && (!f64p(qv))) {
		if alTruthy(xaFixnumFits(qv)) {
			return alCons([]any{4, dst, (qv * 8)}, acc)
		} else {
			lbl := xaInitQenvLbl("xbig_", alGet(alAt(qenv, 2), alStr(qv)), alAt(qenv, 3))
			return alCons([]any{16, dst, lbl}, acc)
		}
	} else if stringp(qv) {
		return xaInitEmitStrBuf(qv, dst, qenv, acc)
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		if alEqual(low, "t") {
			return alCons([]any{16, dst, "rt_val_t"}, acc)
		} else {
			lbl := xaInitQenvLbl("xsym_", alGet(alAt(qenv, 0), low), alAt(qenv, 3))
			return alCons([]any{16, dst, lbl}, acc)
		}
	} else if f64p(qv) {
		a1 := alCons([]any{9, "rt_b_f64"}, xaInitEmitStrBuf(f64ToStr(qv), 7, qenv, acc))
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		a1 := xaInitEmitQvecBuf(alTail(qv), slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		a1 := xaInitEmitQmapBuf(alTail(qv), slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else {
		a1 := xaInitEmitQlistBuf(qv, slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	}
}

// Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
func xaInitEmitQvalBuf(qv any, slot any, qenv any, acc any) any {
	return xaInitEmitQvalDst(qv, 0, slot, qenv, acc)
}

// Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
func xaInitParQuotesLoop(quos any, slot any, o2p any, qenv any, csst any) any {
	if (quos == nil) {
		return csst
	} else {
		ent := alHead(quos)
		qid := alHead(ent)
		qv := alTail(ent)
		qlbl := xaInitQenvLbl("xq_", qid, alAt(qenv, 3))
		a1 := xaInitEmitQvalDst(qv, 0, slot, qenv, nil)
		a2 := alCons([]any{17, qlbl, 0}, a1)
		ir := reverse(a2)
		nsst := xaStreamAddFnIrNorm(ir, alHead(csst), 0, nth(1, csst), nth(2, csst))
		return xaInitParQuotesLoop(alTail(quos), slot, o2p, qenv, nsst)
	}
}

// `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
func xaInitParQuoteChunk(task any) any {
	quos := nth(0, task)
	slot := nth(1, task)
	o2p := nth(2, task)
	qenv := nth(3, task)
	csst := xaInitParQuotesLoop(quos, slot, o2p, qenv, xaStreamNew(0, nil))
	cpos := alHead(csst)
	packed := xaParPackCacc(nth(2, csst), 0, nil, nil)
	return []any{cpos, nth(0, packed), nth(1, packed), nth(2, packed)}
}

// Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
func xaInitSplitWquos(wquos any, remk any, target any, cur any, curw any, acc any) any {
	if (wquos == nil) {
		return reverse(func() any { if (cur == nil) { return acc }; return alCons(reverse(cur), acc) }())
	} else if (remk <= 1) {
		return xaInitSplitWquos(alTail(wquos), 1, target, alCons(alTail(alHead(wquos)), cur), curw, acc)
	} else {
		it := alHead(wquos)
		w := alHead(it)
		ent := alTail(it)
		nw := alWrap((curw + w))
		if ((!(cur == nil)) && (nw >= target)) {
			return xaInitSplitWquos(
				alTail(wquos),
				alWrap((remk - 1)),
				target,
				[]any{ent},
				w,
				alCons(reverse(cur), acc),
			)
		} else {
			return xaInitSplitWquos(alTail(wquos), remk, target, alCons(ent, cur), nw, acc)
		}
	}
}

// Build a vector of parallel quote-worker tasks from partitioned quote chunks.
func xaInitMkQtasks(chunks any, slot any, o2p any, qenv any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaInitMkQtasks(
			alTail(chunks),
			slot,
			o2p,
			qenv,
			alCons([]any{alHead(chunks), slot, o2p, qenv}, acc),
		)
	}
}

// Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
func xaInitMergeQchunks(resVec any, idx any, n any, vbase any, pos any, gtbl any, acc any) any {
	if (idx >= n) {
		return []any{pos, gtbl, acc}
	} else {
		ch := alAt(resVec, idx)
		cpos := nth(0, ch)
		plen := nth(1, ch)
		pvec := nth(2, ch)
		rels := nth(3, ch)
		cvbase := alWrap((vbase + pos))
		nacc := func() any { if (plen == 0) { return acc }; return alCons([]any{pvec, plen, rels, cvbase}, acc) }()
		return xaInitMergeQchunks(resVec, alWrap((idx + 1)), n, vbase, alWrap((pos + cpos)), gtbl, nacc)
	}
}

// Compile pre-interned weighted quotes in parallel chunks and stream their packed byte chunks onto `sst`.
func xaInitStreamParQuotes(wquos any, totw any, slot any, o2p any, mod any, vbase any, sst any) any {
	nw := func() any { if (totw >= 4000) { return 8 }; return 4 }()
	target := func() any {
		t0 := alWrap(alDiv(alWrap((totw + alWrap((nw - 1)))), nw))
		if (t0 < 1) {
			return 1
		} else {
			return t0
		}
	}()
	chunks := xaInitSplitWquos(wquos, nw, target, nil, 0, nil)
	qenv := []any{xaCmodXcmsyms(mod), xaCmodXcmstrs(mod), xaCmodXcmbigs(mod), xaCmodXcmobjpfx(mod)}
	tasks := xaInitMkQtasks(chunks, slot, o2p, qenv, nil)
	resVec := pmapVec(xaInitParQuoteChunk, tasks)
	return xaInitMergeQchunks(resVec, 0, alLen(resVec), vbase, alHead(sst), nth(1, sst), nth(2, sst))
}

// Emit startup code interning every module symbol literal via `rt_intern_buf` into its `xsym_*` global slot.
func xaInitSymsLoop(symord any, mod any) any {
	if (symord == nil) {
		return mod
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		slbl := xaObjSym("xsym_", sid, mod)
		nlbl := xaObjSym("xsymn_", sid, mod)
		return xaEmit(
			mod,
			leaRip(7, nlbl),
			movRi(6, alLen(nm)),
			call("rt_intern_buf"),
			movRipr(slbl, 0),
			xaInitSymsLoop(alTail(symord)),
		)
	}
}

// Emit startup code parsing every module bignum literal via `rt_cstr_to_num` into its `xbig_*` global slot.
func xaInitBigsLoop(bigord any, mod any) any {
	if (bigord == nil) {
		return mod
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		blbl := xaObjSym("xbig_", bid, mod)
		nlbl := xaObjSym("xbign_", bid, mod)
		return xaEmit(
			mod,
			leaRip(7, nlbl),
			movRi(6, alLen(dec)),
			call("rt_cstr_to_num"),
			movRipr(blbl, 0),
			xaInitBigsLoop(alTail(bigord)),
		)
	}
}

// Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
// An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
func xaInitBuildQval(qv any, ctx any, mod any) any {
	if (qv == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else if numberp(qv) {
		return alCons(ctx, xaCgInt(qv, mod))
	} else if stringp(qv) {
		return alCons(ctx, xaCgStr(qv, mod))
	} else if symbolp(qv) {
		return alCons(ctx, xaCgSymLit(alStr(qv), mod))
	} else if f64p(qv) {
		return alCons(ctx, xaEmit(xaCgStrInto(f64ToStr(qv), 7, mod), call("rt_b_f64")))
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		return xaInitBuildQvec(alTail(qv), ctx, mod)
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		return xaInitBuildQmap(alTail(qv), ctx, mod)
	} else {
		return xaInitBuildQlistSpine(qv, ctx, mod)
	}
}

// Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
func xaInitBuildQmap(pairs any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaInitBuildQval(pairs, ctx, mod)
	ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
	m1 := xaEmit(alTail(rr), movRr(7, 0), call("rt_b_map_from_pairs"))
	return alCons(ctx1, m1)
}

// Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
func xaInitBuildQvecLoop(elems any, sl any, ctx any, mod any) any {
	if (elems == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaInitBuildQval(alHead(elems), ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff(sl), 0))
		return xaInitBuildQvecLoop(alTail(elems), (sl - 1), ctx1, m1)
	}
}

// Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`.
func xaInitBuildQvec(elems any, ctx any, mod any) any {
	if (xaChkPlen(elems, 0) < 0) {
		panic("Malformed vector literal: improper argument list")
	} else {
		n := xaListLen(elems)
		if alEqual(n, 0) {
			return xaInitBuildQvec0In(ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			sp := xaCtxAllocSlots(n, ctx)
			base := alHead(sp)
			ctx1 := alTail(sp)
			topsl := ((base + n) - 1)
			ev := xaInitBuildQvecLoop(elems, topsl, ctx1, mod)
			ctx2 := xaCtxRestoreSlot(saved, alHead(ev))
			return alCons(ctx2, xaEmit(xaEmit(alTail(ev), movRi(7, n)), leaRm(6, 5, xaSlotOff(topsl)), call("rt_b_vec")))
		}
	}
}

// Fast path emitting startup construction of an empty quoted vector `#()`.
func xaInitBuildQvec0In(ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, movRi(7, 0), movRi(6, 0), call("rt_b_vec")))
}

// Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
func xaQpairSplit(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return alCons(acc, xs)
	} else if (symbolp(alHead(xs)) &&
		(alEqual(alStr(alHead(xs)), "__xa_vec_lit") || alEqual(alStr(alHead(xs)), "__xa_map_lit"))) {
		return alCons(acc, xs)
	} else {
		return xaQpairSplit(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
func xaInitQlistConsLoop(revs any, stail any, ctx any, mod any) any {
	if (revs == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaInitBuildQval(alHead(revs), ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(r1))
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		m2 := xaEmit(m1, movRm(6, 5, xaSlotOff(stail)))
		m3 := xaEmit(m2, call("rt_b_cons"))
		if (alTail(revs) == nil) {
			return alCons(ctx1, m3)
		} else {
			m4 := xaEmit(m3, movMr(5, xaSlotOff(stail), 0))
			return xaInitQlistConsLoop(alTail(revs), stail, ctx1, m4)
		}
	}
}

// Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
func xaInitBuildQlistSpine(qv any, ctx any, mod any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	saved := xaFnctxXfcslot(ctx)
	slp := xaCtxAllocSlot(ctx)
	stail := alHead(slp)
	ctx1 := alTail(slp)
	rt := xaInitBuildQval(tail, ctx1, mod)
	ctx2 := xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), alHead(rt))
	m1 := xaEmit(alTail(rt), movMr(5, xaSlotOff(stail), 0))
	rl := xaInitQlistConsLoop(revs, stail, ctx2, m1)
	return alCons(xaCtxRestoreSlot(saved, alHead(rl)), alTail(rl))
}

// Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
func xaInitQuotesLoop(quos any, ctx any, mod any) any {
	if (quos == nil) {
		return alCons(ctx, mod)
	} else {
		ent := alHead(quos)
		qid := alHead(ent)
		qv := alTail(ent)
		saved := xaFnctxXfcslot(ctx)
		rr := xaInitBuildQval(qv, ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		qlbl := xaObjSym("xq_", qid, alTail(rr))
		m1 := xaEmit(alTail(rr), movRipr(qlbl, 0))
		return xaInitQuotesLoop(alTail(quos), ctx1, m1)
	}
}

// Emit startup code executing top-level expressions in source order (with sandbox fuel checks when sandboxed).
func xaInitTopsLoop(tops any, ctx any, mod any) any {
	if (tops == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		m0 := xaCgEmitSandboxFuel(mod)
		rr := xaCgExpr(alHead(tops), nil, ctx, m0)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		return xaInitTopsLoop(alTail(tops), ctx1, alTail(rr))
	}
}

// Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
func xaEmitInitTopcode(topcode any, allowskip any, mod any, buf any) any {
	if (topcode == nil) {
		return alCons(buf, mod)
	} else if (allowskip == nil) {
		return alCons(xaRevPrepend(topcode, buf), mod)
	} else {
		lp := xaCmodLabel(".Lst", mod)
		skiplbl := alHead(lp)
		mod2 := alTail(lp)
		b1 := alCons([]any{16, 0, "rt_opt_sbworker"}, buf)
		b2 := alCons([]any{10, 0, 0}, b1)
		b3 := alCons([]any{5, "ne", skiplbl}, b2)
		b4 := xaRevPrepend(topcode, b3)
		return alCons(alCons([]any{0, skiplbl}, b4), mod2)
	}
}

// Compile module initialization under `initlbl`; for XAO units, split top-level exprs into `xa_top_<objid>` so the linker freezes all units' constants first.
func xaCompileInitProgramAs(initlbl any, mod any) any {
	fres := xaAnalyzeFnBodyWith(nil, xaCmodXcmtops(mod))
	boxed := alHead(fres)
	cset := nth(1, fres)
	mset := nth(2, fres)
	if (alTruthy(xaCmodXcmpure(mod)) && ((boxed == nil) == nil)) {
		panic("Pure mode forbids captured mutable cell")
	} else {
		initregs := []any{3, 14, 15}
		ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, boxed, cset, nil, mset, nil, initregs, 0, nil)
		savedcode := xaCmodXcmcode(mod)
		tmod0 := xaCmodUpd(mod, _code, nil, _cold, nil)
		rtop := xaInitTopsLoop(xaCmodXcmtops(tmod0), ctx0, tmod0)
		ctx1 := alHead(rtop)
		tmod1 := alTail(rtop)
		topcode := reverse(xaCmodXcmcode(tmod1))
		topcold := reverse(xaCmodXcmcold(tmod1))
		hasTlam := (alEqual(initlbl, "xa_init_program") && (!(xaCmodXcmlams(tmod1) == nil)))
		tmod2 := xaCmodUpd(
			tmod1,
			_code,
			func() any { if alTruthy(hasTlam) { return alCons([]any{0, "xa_bt_top_bar"}, savedcode) }; return savedcode }(),
			_cold,
			nil,
		)
		tmod2b := func() any { if alTruthy(hasTlam) { return xaCmodEmitData([]any{0, "xa_bt_top_bar_mark"}, tmod2) }; return tmod2 }()
		tmod3 := xaCompileLambdasLoop(tmod2b)
		savedcode2 := xaCmodXcmcode(tmod3)
		qmod0 := xaCmodUpd(tmod3, _code, nil)
		rq := xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx1, qmod0)
		ctx2 := alHead(rq)
		qmod1 := alTail(rq)
		quocode := reverse(xaCmodXcmcode(qmod1))
		smod0 := xaCmodUpd(qmod1, _code, nil)
		smod1 := xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0)
		smod2 := xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1)
		symbigcode := reverse(xaCmodXcmcode(smod2))
		nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
		nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
		splitXao := ((xaCmodSandboxP(smod2) == nil) && (!(alEqual(initlbl, "xa_init_program"))))
		buf := xaAsm(savedcode2, label(initlbl))
		buf_2 := xaEmitSandboxStackchk(smod2, nslots, buf)
		buf_3 := xaRtProWith(nslots, 0, buf_2)
		buf_4 := xaRevPrepend(symbigcode, buf_3)
		buf_5 := xaRevPrepend(quocode, buf_4)
		if alTruthy(splitXao) {
			buf1 := xaRtEpiOnto(buf_5)
			if (topcode == nil) {
				return xaCmodUpd(smod2, _code, buf1)
			} else {
				toplbl := alCat("xa_top_", xaCmodXcmobjpfx(smod2))
				buf2 := xaRtProWith(nslots, 0, xaAsm(buf1, label(toplbl)))
				tpr := xaEmitInitTopcode(topcode, true, smod2, buf2)
				smod2b := alTail(tpr)
				buf3 := xaRevPrepend(topcold, xaRtEpiOnto(alHead(tpr)))
				return xaCmodUpd(smod2b, _code, buf3)
			}
		} else {
			buf1 := func() any { if ((xaCmodSandboxP(smod2) == nil) && alEqual(initlbl, "xa_init_program")) { return xaAsm(buf_5, call("rt_freeze_const_globals")) }; return buf_5 }()
			tpr := xaEmitInitTopcode(topcode, (xaCmodSandboxP(smod2) == nil), smod2, buf1)
			smod2b := alTail(tpr)
			buf2 := xaRevPrepend(topcold, xaRtEpiOnto(alHead(tpr)))
			return xaCmodUpd(smod2b, _code, buf2)
		}
	}
}

// Compile the standard standalone program entry initializer `xa_init_program`.
func xaCompileInitProgram(mod any) any {
	return xaCompileInitProgramAs("xa_init_program", mod)
}

// Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
func xaEmitDataGlobs(globord any, mod any, acc any) any {
	if (globord == nil) {
		return acc
	} else {
		panic(alCat("Pure error: mutable globals are not supported: ", alTail(alHead(globord))))
	}
}

// Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
func xaEmitDataBigslots(bigord any, mod any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		bid := alHead(alHead(bigord))
		lbl := xaObjSym("xbig_", bid, mod)
		return xaAsm(acc, label(lbl), quadData(0), xaEmitDataBigslots(alTail(bigord), mod))
	}
}

// Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
func xaEmitDataQuoslots(quos any, mod any, acc any) any {
	if (quos == nil) {
		return acc
	} else {
		qid := alHead(alHead(quos))
		lbl := xaObjSym("xq_", qid, mod)
		return xaAsm(acc, label(lbl), quadData(7), xaEmitDataQuoslots(alTail(quos), mod))
	}
}

// Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
func xaEmitDataSymslots(symord any, mod any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		slbl := xaObjSym("xsym_", sid, mod)
		return xaAsm(acc, label(slbl), quadData(7), xaEmitDataSymslots(alTail(symord), mod))
	}
}

// Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
func xaEmitDataSymstrs(symord any, mod any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		nlbl := xaObjSym("xsymn_", sid, mod)
		buf := xaRtDataCstr(nlbl, nm, acc)
		return xaEmitDataSymstrs(alTail(symord), mod, buf)
	}
}

// Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
func xaEmitDataBigstrs(bigord any, mod any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		nlbl := xaObjSym("xbign_", bid, mod)
		buf := xaRtDataCstr(nlbl, dec, acc)
		return xaEmitDataBigstrs(alTail(bigord), mod, buf)
	}
}

// Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
func xaEmitDataStrs(strord any, mod any, acc any) any {
	if (strord == nil) {
		return acc
	} else {
		ent := alHead(strord)
		sid := alHead(ent)
		sval := alTail(ent)
		slen := alLen(sval)
		rawlen := (17 + slen)
		pad8 := xaAlign8Pad(rawlen)
		aligned := (rawlen + pad8)
		hshift := (aligned * 256)
		hdr := (hshift + 16)
		zpad := (1 + pad8)
		lbl := xaObjSym("xstr_", sid, mod)
		return xaAsm(
			acc,
			label(lbl),
			quadData(hdr),
			quadData(slen),
			ascii(sval),
			zeroBytes(zpad),
			xaEmitDataStrs(alTail(strord), mod),
		)
	}
}

// Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
func xaEmitDataFnclos(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		flbl := xaFnLblOf(fid, fname, mod)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		__th_1 := acc
		__th_2 := xaRtDataCstr(elbl, fname, __th_1)
		__th_3 := xaRtDataBclo(clbl, flbl, arity, __th_2)
		return xaEmitDataFnclos(alTail(names), mod, __th_3)
	}
}

// Convert a list of exported function names into an AVL string set for O(log n) filtering.
func xaBuildNameSet(names any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		return xaBuildNameSet(alTail(names), xaSbPut(alHead(names), true, tbl))
	}
}

// Filter the module's function order down to names present in the explicit `(export ...)` set.
func xaFilterExportNames(names any, eset any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if ((xaSbGet(nm, eset) == nil) == nil) {
			return xaFilterExportNames(alTail(names), eset, alCons(nm, acc))
		} else {
			return xaFilterExportNames(alTail(names), eset, acc)
		}
	}
}

// Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
func xaExportNamesFor(mod any) any {
	exps := xaCmodXcmexports(mod)
	if ((exps == nil) == nil) {
		return xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, nil), nil)
	} else {
		return xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	}
}

// Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
func xaJitExportUniqLoop(names any, utbl any) any {
	if (names == nil) {
		return true
	} else {
		uhit := xaUqUtblGet(alHead(names), utbl)
		if ((!(uhit == nil)) &&
			(!(alTail(uhit) == nil)) &&
			alTruthy(xaUqAnyNonnullP(alHead(alTail(uhit))))) {
			panic(alCat("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: ", alCat(alHead(names), " (host-provided arguments are shared; use def- for helpers that take unique parameters)")))
		} else {
			return xaJitExportUniqLoop(alTail(names), utbl)
		}
	}
}

// JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
// check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
// updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
// xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
func xaCheckJitExportUniq(mod any) any {
	_ok := xaJitExportUniqLoop(xaExportNamesFor(mod), xaCmodUtbl(mod))
	return mod
}

// Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
func xaEmitDataExportsBody(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		return xaAsm(
			acc,
			quadLabel(elbl),
			quadLabel(clbl),
			quadData(arity),
			xaEmitDataExportsBody(alTail(names), mod),
		)
	}
}

// Emit the function exports table entries followed by the three-qword zero terminator.
func xaEmitDataExports(names any, mod any, acc any) any {
	return xaEmitExportsTermOnto(xaEmitDataExportsBody(names, mod, acc))
}

// Emit the three-qword zero terminator closing an exports or profiling table.
func xaEmitExportsTermOnto(acc any) any {
	return xaAsm(acc, quadData(0), quadData(0), quadData(0))
}

// Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
func xaEmitExportsBtblTermOnto(acc any) any {
	return xaAsm(acc, quadData(0), quadData(1112817986), quadData(0))
}

// Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
func xaParseUintUntil(s any, i any, n any, endCh any, acc any, gotP any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if alEqual(c, endCh) {
			if alTruthy(gotP) {
				return acc
			} else {
				return nil
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaParseUintUntil(
				s,
				alWrap((i + 1)),
				n,
				endCh,
				alWrap((alWrap((acc * 10)) + alWrap((c - 48)))),
				true,
			)
		} else {
			return nil
		}
	}
}

// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
func xaParseLamBtblFid(lbl any, objpfx any) any {
	pl := alLen(objpfx)
	n := alLen(lbl)
	if ((n >= alWrap((pl + 12))) &&
		((pl == 0) || alTruthy(stringEqAt(lbl, 0, objpfx))) &&
		alTruthy(stringEqAt(lbl, pl, "xclo_lam_f"))) {
		return xaParseUintUntil(lbl, alWrap((pl + 10)), n, 95, 0, nil)
	} else {
		return nil
	}
}

// Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
// plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
func xaEmitDataLamBtblLoop(items any, mod any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			if alEqual(clbl, "xa_bt_top_bar_mark") {
				return xaAsm(
					acc,
					quadData(1),
					quadData(0),
					quadLabel("xa_bt_top_bar"),
					xaEmitDataLamBtblLoop(alTail(items), mod),
				)
			} else {
				fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
				if (fid == nil) {
					return xaEmitDataLamBtblLoop(alTail(items), mod, acc)
				} else {
					elbl := xaObjSym("xen_", fid, mod)
					return xaAsm(
						acc,
						quadLabel(elbl),
						quadLabel(clbl),
						quadData(0),
						xaEmitDataLamBtblLoop(alTail(items), mod),
					)
				}
			}
		} else {
			return xaEmitDataLamBtblLoop(alTail(items), mod, acc)
		}
	}
}

// Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
func xaEmitDataProfLoop(names any, mod any, acc any) any {
	if (names == nil) {
		return xaEmitExportsTermOnto(acc)
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		elbl := xaObjSym("xen_", fid, mod)
		clbl := xaCat3("xpc_", alStr(fid), "_c")
		tlbl := xaCat3("xpc_", alStr(fid), "_t")
		return xaAsm(
			acc,
			quadLabel(elbl),
			label(clbl),
			quadData(0),
			label(tlbl),
			quadData(0),
			xaEmitDataProfLoop(alTail(names), mod),
		)
	}
}

// Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
func xaEmitDataProfTable(mod any, acc any) any {
	b0 := xaAsm(acc, align8())
	b1 := xaAsm(b0, label("xa_prof_table"))
	if (xaCmodXcmprof(mod) == nil) {
		return xaAsm(b1, quadData(0))
	} else {
		return xaEmitDataProfLoop(xaCmodXcmfunord(mod), mod, b1)
	}
}

// Assemble the entire user `.data` IR section: GC-root global ranges, strings, jump tables, closures, exports, and prof table.
func xaBuildUserData(mod any) any {
	d0 := xaAsm(nil, label("xa_user_globals_start"))
	d1 := xaAsm(d0, label("xa_const_globals_start"))
	d2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod)), mod, d1)
	d3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, d2)
	d4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod)), mod, d3)
	d4b := xaAsm(d4, label("xa_const_globals_end"))
	d4c := xaAsm(d4b, label("xa_mut_globals_start"))
	d4d := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, d4c)
	d4e := xaAsm(d4d, label("xa_mut_globals_end"))
	d5 := xaAsm(d4e, label("xa_user_globals_end"))
	d6 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod)), mod, d5)
	d7 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod)), mod, d6)
	d8 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod)), mod, d7)
	d8b := xaRevPrepend(reverse(xaCmodXcmdata(mod)), d8)
	d9 := xaEmitDataFnclos(xaCmodXcmfunord(mod), mod, d8b)
	d10 := xaAsm(d9, label("xa_exports_table"))
	expnames := xaExportNamesFor(mod)
	__th_1 := d10
	__th_2 := xaEmitDataExportsBody(expnames, mod, __th_1)
	__th_3 := xaEmitExportsBtblTermOnto(__th_2)
	__th_4 := xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_3)
	__th_5 := xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_4)
	__th_6 := xaEmitExportsTermOnto(__th_5)
	__th_7 := xaEmitDataProfTable(mod, __th_6)
	return reverse(__th_7)
}

// Pre-emit and relax the shared runtime code and data prefix once at virtual base `0x400000` for fast repeated compiles.
func xaRtBuildPrefix() any {
	rtcode := reverse(xaRtEmitAllCodeOnto(nil))
	rel := xaRelaxCodeChunk(rtcode, 176, 4194304, nil)
	rtend := alHead(rel)
	rttbl := nth(1, rel)
	rtrcode := nth(2, rel)
	rtdata := reverse(xaRtEmitAllDataOnto(nil))
	return []any{rtrcode, rtend, rttbl, rtdata}
}

// Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
func xaPeepholeForMod(insts any, mod any) any {
	if alTruthy(xaCmodO2P(mod)) {
		return xaPeepholeO2(insts)
	} else {
		return xaPeephole(insts)
	}
}

// Exclude functions matched by `--trace` from the inline table so traced calls are never silently inlined away.
func xaFilterUntracedNames(names any, tfn any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if alTruthy(xaTraceMatchesP(tfn, nm)) {
			return xaFilterUntracedNames(alTail(names), tfn, acc)
		} else {
			return xaFilterUntracedNames(alTail(names), tfn, alCons(nm, acc))
		}
	}
}

// Build the module's function-inlining table (`-O1` or `-O2`), excluding traced functions.
func xaBuildInlineTblMod(mod any, o2 any) any {
	tfn := xaCmodTraceFn(mod)
	names := func() any { if ((tfn == nil) || alEqual(alLen(tfn), 0)) { return xaCmodXcmfunord(mod) }; return xaFilterUntracedNames(xaCmodXcmfunord(mod), tfn, nil) }()
	if alTruthy(o2) {
		return xaBuildInlineTblO2(names, xaCmodXcmfuns(mod), nil)
	} else {
		return xaBuildInlineTblLoop(names, xaCmodXcmfuns(mod), nil)
	}
}

// Compile user S-expression forms into `(code-ir . data-ir)` without tree-shaking.
// !caps: (!jit !io !try)
func xaBuildUserIr(forms any) any {
	return xaBuildUserIrShk(forms, nil)
}

// Full non-streaming frontend+codegen pipeline compiling user forms (with optional tree-shaking) into `(code-ir . data-ir)`.
// !caps: (!jit !io !try)
func xaBuildUserIrShk(forms any, shk any) any {
	uforms := xaExpandUserMacros(forms)
	pforms := xaPrepForms(uforms)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0 := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod1 := xaScanTopLoopPre(pforms, mod0)
	mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil)), shk)
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	inltbl := xaBuildInlineTblMod(mod1ty, nil)
	mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
	mod2 := xaCompileDefunsLoop(xaCmodXcmfunord(mod1b), mod1b)
	mod3 := xaCompileLambdasLoop(mod2)
	mod4 := xaEmitStdlibHooksIn(mod3)
	mod5 := xaCompileInitProgram(mod4)
	optuser := xaPeepholeForMod(reverse(xaCmodXcmcode(mod5)), mod5)
	udata := xaBuildUserData(mod5)
	return alCons(optuser, udata)
}

// Combine user-compiled IR with the full runtime code and data IR into a standalone `(fullcode . fulldata)` pair.
// !caps: (!jit !io !try)
func xaBuildModuleIr(forms any) any {
	uir := xaBuildUserIr(forms)
	rtcode := xaRtEmitAllCodeOnto(nil)
	fullcode := xaRevPrepend(rtcode, alHead(uir))
	rtdata := xaRtEmitAllDataOnto(nil)
	fulldata := xaRevPrepend(rtdata, alTail(uir))
	return alCons(fullcode, fulldata)
}

// Pre-stream the runtime code IR into a reusable streaming-assembler state paired with runtime data IR.
func xaRtStreamPrefix() any {
	rtcode := reverse(xaRtEmitAllCodeOnto(nil))
	sst0 := xaStreamNew(176, nil)
	sst1 := xaStreamAddIr(rtcode, 4194304, sst0)
	rtdata := reverse(xaRtEmitAllDataOnto(nil))
	return alCons(sst1, rtdata)
}

// Peephole-optimize and feed the module's accumulated code IR into the streaming assembler, then clear the buffer.
func xaStreamFlushMod(mod any, vbase any, sst any) any {
	raw := xaCmodXcmcode(mod)
	if (raw == nil) {
		return alCons(mod, sst)
	} else {
		opt := xaPeepholeForMod(reverse(raw), mod)
		nsst := xaStreamAddIr(opt, vbase, sst)
		mod2 := xaCmodUpd(mod, _code, nil)
		return alCons(mod2, nsst)
	}
}

// Compile and stream all lifted lambda bodies (including nested ones) into the streaming assembler.
func xaStreamCompileLambdas(mod any, vbase any, sst any) any {
	lams := xaCmodXcmlams(mod)
	if (lams == nil) {
		return alCons(mod, sst)
	} else {
		mod0 := xaCmodUpd(mod, _lams, nil)
		pr := xaStreamLamBatch(reverse(lams), mod0, vbase, sst)
		return xaStreamCompileLambdas(alHead(pr), vbase, alTail(pr))
	}
}

// Compile and flush one batch of lifted lambda bodies into the streaming assembler.
func xaStreamLamBatch(lams any, mod any, vbase any, sst any) any {
	if (lams == nil) {
		return alCons(mod, sst)
	} else {
		lr := alHead(lams)
		lid := alHead(lr)
		ps := nth(1, lr)
		body := nth(2, lr)
		fspecs := nth(3, lr)
		llbl := xaObjSym("xlam_", lid, mod)
		m0 := xaCmodUpd(mod, _code, nil)
		m1 := xaCompileFnCommon(llbl, "", ps, body, fspecs, true, m0)
		fl := xaStreamFlushMod(m1, vbase, sst)
		return xaStreamLamBatch(alTail(lams), alHead(fl), vbase, alTail(fl))
	}
}

// Compile each top-level function and its nested lambdas one at a time, streaming bytes incrementally to bound memory.
func xaStreamCompileDefuns(names any, mod any, vbase any, sst any) any {
	if (names == nil) {
		return alCons(mod, sst)
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		params := nth(2, frec)
		body := nth(3, frec)
		flbl := xaFnLblOf(fid, fname, mod)
		m0 := xaCmodUpd(mod, _code, nil)
		tr := xaMaybeTraceFn(fname, params, body, m0)
		m1 := xaCompileFnCommon(flbl, fname, alHead(tr), alTail(tr), nil, nil, m0)
		fl := xaStreamFlushMod(m1, vbase, sst)
		lm := xaStreamCompileLambdas(alHead(fl), vbase, alTail(fl))
		return xaStreamCompileDefuns(alTail(names), alHead(lm), vbase, alTail(lm))
	}
}

// Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
func xaTakeDrop(xs any, k any, acc any) any {
	if ((k <= 0) || (xs == nil)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaTakeDrop(alTail(xs), (k - 1), alCons(alHead(xs), acc))
	}
}

// Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
func xaParResetCode(mod any) any {
	return alCons(nil, alTail(mod))
}

// Clear the pending lambda list in `cmod` slot 5 during parallel chunk compilation.
func xaParClearLams(mod any) any {
	v := alTail(alTail(alTail(mod)))
	return xaCmodWithV(mod, alPut(v, 5, nil))
}

// Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
func xaParCollectStrDefs(insts any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		if (alHead(ins) == 0) {
			lbl := nth(1, ins)
			if stringp(lbl) {
				addr := xaSbGetVal(lbl, tbl)
				if (addr == nil) {
					return xaParCollectStrDefs(alTail(insts), tbl, acc)
				} else {
					return xaParCollectStrDefs(alTail(insts), tbl, alCons(alCons(lbl, addr), acc))
				}
			} else {
				return xaParCollectStrDefs(alTail(insts), tbl, acc)
			}
		} else {
			return xaParCollectStrDefs(alTail(insts), tbl, acc)
		}
	}
}

// Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
func xaParStreamFn(insts any, sst any, sdefs any) any {
	pos := alHead(sst)
	gtbl := nth(1, sst)
	acc := nth(2, sst)
	p1 := xaStreamPass1AlignFn(insts, pos, 0, nil, 0)
	if (p1 == nil) {
		out := xaStreamAddFnIr(insts, 0, sst)
		return alCons(out, xaParCollectStrDefs(insts, nth(1, out), sdefs))
	} else {
		nlbls := nth(3, p1)
		if (nlbls == 0) {
			return alCons([]any{alHead(p1), gtbl, xaStreamFnPass2Loop(insts, pos, gtbl, nil, nil, acc)}, sdefs)
		} else {
			evts := reverse(nth(2, p1))
			usemap := (nlbls > 8)
			ltbl := func() any { if alTruthy(usemap) { return map[any]any{} }; return nil }()
			lay := func() any {
				if alTruthy(nth(4, p1)) {
					tbla := func() any { if alTruthy(usemap) { return xaBuildTblaMap(evts, map[any]any{}) }; return xaBuildTblaAlist(evts, nil) }()
					rel := xaRelaxFnEvents(evts, pos, 0, tbla, usemap, gtbl, ltbl, nil)
					return alCons(alWrap((alHead(rel) + nth(1, p1))), alTail(rel))
				} else {
					tp := xaApplyEvtsNobr(evts, 0, usemap, gtbl, ltbl)
					return []any{alHead(p1), alHead(tp), alTail(tp), nil}
				}
			}()
			g1 := nth(1, lay)
			a1 := xaStreamFnPass2Loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc)
			return alCons([]any{alHead(lay), g1, a1}, xaParAddEventDefs(evts, g1, sdefs))
		}
	}
}

// Export only named labels, in reverse definition order matching the worker's original IR walk.
func xaParAddEventDefs(evts any, tbl any, acc any) any {
	if (evts == nil) {
		return acc
	} else {
		ev := alHead(evts)
		if (pairp(ev) && ((alHead(ev) & 63) == 0)) {
			lbl := alTail(alTail(ev))
			if stringp(lbl) {
				return xaParAddEventDefs(alTail(evts), tbl, alCons(alCons(lbl, alGet(tbl, lbl)), acc))
			} else {
				return xaParAddEventDefs(alTail(evts), tbl, acc)
			}
		} else {
			return xaParAddEventDefs(alTail(evts), tbl, acc)
		}
	}
}

// Peephole-optimize and assemble one function into a parallel worker's chunk stream, recording exported string label offsets.
func xaParFlushIr(mod any, sst any, sdefs any) any {
	raw := xaCmodXcmcode(mod)
	if (raw == nil) {
		return []any{mod, sst, sdefs}
	} else {
		opt := xaPeepholeForMod(reverse(raw), mod)
		out := xaParStreamFn(opt, sst, sdefs)
		return []any{xaParResetCode(mod), alHead(out), alTail(out)}
	}
}

// Compile and flush a batch of lifted lambdas inside a parallel chunk worker.
func xaParLamBatch(lams any, mod any, sst any, sdefs any) any {
	if (lams == nil) {
		return []any{mod, sst, sdefs}
	} else {
		lr := alHead(lams)
		lid := alHead(lr)
		ps := nth(1, lr)
		body := nth(2, lr)
		fspecs := nth(3, lr)
		llbl := xaObjSym("xlam_", lid, mod)
		m0 := xaParResetCode(mod)
		m1 := xaCompileFnCommon(llbl, "", ps, body, fspecs, true, m0)
		fl := xaParFlushIr(m1, sst, sdefs)
		return xaParLamBatch(alTail(lams), alHead(fl), nth(1, fl), nth(2, fl))
	}
}

// Drain and compile all lifted lambdas generated inside a parallel chunk worker.
func xaParCompileLambdas(mod any, sst any, sdefs any) any {
	lams := xaCmodXcmlams(mod)
	if (lams == nil) {
		return []any{mod, sst, sdefs}
	} else {
		mod0 := xaParClearLams(mod)
		pr := xaParLamBatch(reverse(lams), mod0, sst, sdefs)
		return xaParCompileLambdas(alHead(pr), nth(1, pr), nth(2, pr))
	}
}

// Compile a worker's assigned slice of top-level functions and their lambdas into a relocatable chunk byte stream.
func xaParCompileDefunsLoop(names any, mod any, sst any, sdefs any) any {
	if (names == nil) {
		return []any{mod, sst, sdefs}
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		params := nth(2, frec)
		body := nth(3, frec)
		flbl := xaFnLblOf(fid, fname, mod)
		m0 := xaParResetCode(mod)
		tr := xaMaybeTraceFn(fname, params, body, m0)
		m1 := xaCompileFnCommon(flbl, fname, alHead(tr), alTail(tr), nil, nil, m0)
		fl := xaParFlushIr(m1, sst, sdefs)
		lm := xaParCompileLambdas(alHead(fl), nth(1, fl), nth(2, fl))
		return xaParCompileDefunsLoop(alTail(names), alHead(lm), nth(1, lm), nth(2, lm))
	}
}

// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
func xaParPackCacc(cacc any, revIdx any, pkFwd any, relsFwd any) any {
	if (cacc == nil) {
		return []any{revIdx, alVecFromList(pkFwd), relsFwd}
	} else {
		el := alHead(cacc)
		if pairp(el) {
			return xaParPackCacc(
				alTail(cacc),
				alWrap((revIdx + 1)),
				alCons(0, pkFwd),
				alCons(alCons(revIdx, el), relsFwd),
			)
		} else {
			return xaParPackCacc(alTail(cacc), alWrap((revIdx + 1)), alCons(el, pkFwd), relsFwd)
		}
	}
}

// Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
func xaPushNops(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaPushNops(alWrap((n - 1)), alCons(xaPk1(144), acc))
	}
}

// Parallel worker entry point compiling one slice of defuns into packed code bytes, relocations, label offsets, and interned tables.
func xaParCompileChunk(task any) any {
	baseId := alHead(task)
	chunkNames := nth(1, task)
	mod1b := nth(2, task)
	m0 := xaCmodUpd(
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
	res := xaParCompileDefunsLoop(chunkNames, m0, xaStreamNew(0, nil), nil)
	mf := alHead(res)
	csst := nth(1, res)
	sdefs := nth(2, res)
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
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
}

// Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
func xaParShiftDefs(sdefs any, chunkVbase any, gtbl any) any {
	if (sdefs == nil) {
		return gtbl
	} else {
		d := alHead(sdefs)
		return xaParShiftDefs(
			alTail(sdefs),
			chunkVbase,
			xaLblPut(alHead(d), alWrap((chunkVbase + alTail(d))), gtbl),
		)
	}
}

// Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
func xaParUnpackPvec(pvec any, idx any, plen any, last any, rels any, chunkVbase any, acc any) any {
	if (idx >= plen) {
		return acc
	} else if ((!(rels == nil)) && (idx == alWrap((last - alHead(alHead(rels)))))) {
		el := alTail(alHead(rels))
		ref := alCons(alHead(el), alWrap((chunkVbase + alTail(el))))
		return xaParUnpackPvec(pvec, alWrap((idx + 1)), plen, last, alTail(rels), chunkVbase, alCons(ref, acc))
	} else {
		return xaParUnpackPvec(
			pvec,
			alWrap((idx + 1)),
			plen,
			last,
			rels,
			chunkVbase,
			alCons(alVecRef(pvec, idx), acc),
		)
	}
}

// Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
func xaParMergeInternMap(ord any, tbl any) any {
	if (ord == nil) {
		return tbl
	} else {
		it := alHead(ord)
		if (xaSbGet(alTail(it), tbl) == nil) {
			return xaParMergeInternMap(alTail(ord), xaSbPut(alTail(it), alHead(it), tbl))
		} else {
			return xaParMergeInternMap(alTail(ord), tbl)
		}
	}
}

// Push all elements of a vector onto the pre-interning traversal stack.
func xaParPushVec(v any, idx any, acc any) any {
	if (idx < 0) {
		return acc
	} else {
		return xaParPushVec(v, (idx - 1), alCons(alAt(v, idx), acc))
	}
}

// Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
func xaParPreinternCaseKey(k any, mod any) any {
	if (k == nil) {
		return mod
	} else if stringp(k) {
		return alTail(xaCmodInternStr(k, mod))
	} else if numberp(k) {
		if alTruthy(xaFixnumFits(k)) {
			return mod
		} else {
			return alTail(xaCmodInternBig(alStr(k), mod))
		}
	} else if symbolp(k) {
		low := stringDowncase(alStr(k))
		if (alEq(k, true) || alEqual(low, "else") || alEqual(low, "otherwise") || alEqual(low, "default")) {
			return mod
		} else {
			return alTail(xaCmodInternSym(low, mod))
		}
	} else {
		return mod
	}
}

// Pre-intern a list of `case` datums before parallel compilation.
func xaParPreinternCaseKeys(ks any, mod any) any {
	if (pairp(ks) == nil) {
		return mod
	} else {
		return xaParPreinternCaseKeys(alTail(ks), xaParPreinternCaseKey(alHead(ks), mod))
	}
}

// Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
func xaParPreinternCaseCls(cls any, mod any, stk any) any {
	if (pairp(cls) == nil) {
		return alCons(mod, stk)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			kh := alHead(cl)
			m1 := func() any { if pairp(kh) { return xaParPreinternCaseKeys(kh, mod) }; return xaParPreinternCaseKey(kh, mod) }()
			return xaParPreinternCaseCls(alTail(cls), m1, alCons(alTail(cl), stk))
		} else {
			return xaParPreinternCaseCls(alTail(cls), mod, stk)
		}
	}
}

// Read a pair head only when its length could match a special literal form.
func xaParPreinternHead(hd any) any {
	if symbolp(hd) {
		s := alStr(hd)
		n := alLen(s)
		if ((n == 4) || (n == 5)) {
			return stringDowncase(s)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Pre-intern one node; descend into its left child without consing it onto the traversal stack.
func xaParPreinternNode(cur any, rem any, mod any) any {
	if stringp(cur) {
		return xaParPreinternLoop(rem, alTail(xaCmodInternStr(cur, mod)))
	} else if numberp(cur) {
		if alTruthy(xaFixnumFits(cur)) {
			return xaParPreinternLoop(rem, mod)
		} else {
			return xaParPreinternLoop(rem, alTail(xaCmodInternBig(alStr(cur), mod)))
		}
	} else if pairp(cur) {
		hd := alHead(cur)
		tl := alTail(cur)
		name := xaParPreinternHead(hd)
		if alEqual(name, "quote") {
			return xaParPreinternLoop(
				rem,
				func() any {
					if pairp(tl) {
						qv := alHead(tl)
						if stringp(qv) {
							return alTail(xaCmodInternStr(qv, mod))
						} else if numberp(qv) {
							if alTruthy(xaFixnumFits(qv)) {
								return mod
							} else {
								return alTail(xaCmodInternBig(alStr(qv), mod))
							}
						} else if (symbolp(qv) && (!(qv == nil)) && (!(alEq(qv, true)))) {
							return alTail(xaCmodInternSym(alStr(qv), mod))
						} else {
							return mod
						}
					} else {
						return mod
					}
				}(),
			)
		} else if (alEqual(name, "case") && pairp(tl)) {
			pr := xaParPreinternCaseCls(alTail(tl), mod, alCons(alHead(tl), rem))
			return xaParPreinternLoop(alTail(pr), alHead(pr))
		} else if symbolp(hd) {
			return xaParPreinternNode(tl, rem, mod)
		} else {
			return xaParPreinternNode(hd, alCons(tl, rem), mod)
		}
	} else if vecp(cur) {
		return xaParPreinternLoop(xaParPushVec(cur, (alLen(cur) - 1), rem), mod)
	} else {
		return xaParPreinternLoop(rem, mod)
	}
}

// Visit literals in source order so parallel workers share the same pre-assigned IDs.
func xaParPreinternLoop(stk any, mod any) any {
	if (stk == nil) {
		return mod
	} else {
		return xaParPreinternNode(alHead(stk), alTail(stk), mod)
	}
}

// Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
func xaParPreinternDefuns(names any, mod any) any {
	if (names == nil) {
		return mod
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		tr := xaMaybeTraceFn(fname, nth(2, frec), nth(3, frec), mod)
		return xaParPreinternDefuns(alTail(names), xaParPreinternLoop([]any{alTail(tr)}, mod))
	}
}

// Merge 4 parallel worker chunk outputs (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
func xaParMergeChunksOpts(resVec any, idx any, mod1b any, vbase any, pos any, gtbl any, acc any, cold any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any, keepVecP any) any {
	if (idx >= alLen(resVec)) {
		mod2 := xaCmodUpd(
			mod1b,
			_code,
			nil,
			_cold,
			cold,
			_id,
			(xaCmodXcmid(mod1b) + ((alLen(resVec) + 1) * 10000000)),
			_lams,
			nil,
			_syms,
			syms,
			_symord,
			symord,
			_strs,
			strs,
			_strord,
			strord,
			_bigs,
			bigs,
			_bigord,
			bigord,
			_quos,
			quos,
			_data,
			data,
		)
		return alCons(mod2, []any{pos, gtbl, acc})
	} else {
		cres := alAt(resVec, idx)
		cpos := nth(0, cres)
		plen := nth(1, cres)
		pvec := nth(2, cres)
		rels := nth(3, cres)
		sdefs := nth(4, cres)
		cvbase := alWrap((vbase + pos))
		gtbl1 := xaParShiftDefs(sdefs, cvbase, gtbl)
		acc1 := func() any { if alTruthy(keepVecP) { return func() any { if (plen == 0) { return acc }; return alCons([]any{pvec, plen, rels, cvbase}, acc) }() }; return xaParUnpackPvec(pvec, 0, plen, alWrap((plen - 1)), rels, cvbase, acc) }()
		cold1 := xaAppendFast(nth(5, cres), cold)
		csyms := nth(6, cres)
		cstrs := nth(7, cres)
		cbigs := nth(8, cres)
		syms1 := xaParMergeInternMap(csyms, syms)
		symord1 := xaAppendFast(csyms, symord)
		strs1 := xaParMergeInternMap(cstrs, strs)
		strord1 := xaAppendFast(cstrs, strord)
		bigs1 := xaParMergeInternMap(cbigs, bigs)
		bigord1 := xaAppendFast(cbigs, bigord)
		quos1 := xaAppendFast(nth(9, cres), quos)
		data1 := xaAppendFast(nth(10, cres), data)
		return xaParMergeChunksOpts(
			resVec,
			(idx + 1),
			mod1b,
			vbase,
			alWrap((pos + cpos)),
			gtbl1,
			acc1,
			cold1,
			syms1,
			symord1,
			strs1,
			strord1,
			bigs1,
			bigord1,
			quos1,
			data1,
			keepVecP,
		)
	}
}

// Merge parallel worker chunks unpacking each chunk's `i64-vec` directly into the streaming code accumulator.
func xaParMergeChunks(resVec any, idx any, mod1b any, vbase any, pos any, gtbl any, acc any, cold any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	return xaParMergeChunksOpts(
		resVec,
		idx,
		mod1b,
		vbase,
		pos,
		gtbl,
		acc,
		cold,
		syms,
		symord,
		strs,
		strord,
		bigs,
		bigord,
		quos,
		data,
		nil,
	)
}

// Partition top-level function names into `nw` contiguous parallel codegen tasks with disjoint label ID ranges.
func xaParMkDefunTasks(names any, idx any, nw any, q any, r any, id0 any, mod1p any, acc any) any {
	if (idx >= nw) {
		return xaAirListToVec(reverse(acc))
	} else {
		sz := alWrap((q + func() any { if (idx < r) { return 1 }; return 0 }()))
		sp := xaTakeDrop(names, sz, nil)
		baseId := (id0 + ((idx + 1) * 10000000))
		return xaParMkDefunTasks(
			alTail(sp),
			alWrap((idx + 1)),
			nw,
			q,
			r,
			id0,
			mod1p,
			alCons([]any{baseId, alHead(sp), mod1p}, acc),
		)
	}
}

// Compile top-level functions via parallel `pmap-vec` workers (16-way work-stealing for >=640 defs, 8-way for >=320, 4-way for >=160) when non-sandbox, else stream sequentially.
func xaParCompileDefuns(names any, mod1b any, vbase any, sst0 any) any {
	nDefuns := xaListLen(names)
	if ((nDefuns >= 160) && (xaCmodSandboxP(mod1b) == nil)) {
		mod1p := xaParPreinternDefuns(names, mod1b)
		nw := func() any {
			if (nDefuns >= 640) {
				return 16
			} else if (nDefuns >= 320) {
				return 8
			} else {
				return 4
			}
		}()
		q := alWrap(alDiv(nDefuns, nw))
		r := alMod(nDefuns, nw)
		tasks := xaParMkDefunTasks(names, 0, nw, q, r, xaCmodXcmid(mod1p), mod1p, nil)
		resVec := pmapVec(xaParCompileChunk, tasks)
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		return xaParMergeChunksOpts(
			resVec,
			0,
			mod1p,
			vbase,
			pos0a,
			nth(1, sst0),
			acc0a,
			xaCmodXcmcold(mod1p),
			xaCmodXcmsyms(mod1p),
			xaCmodXcmsymord(mod1p),
			xaCmodXcmstrs(mod1p),
			xaCmodXcmstrord(mod1p),
			xaCmodXcmbigs(mod1p),
			xaCmodXcmbigord(mod1p),
			xaCmodXcmquos(mod1p),
			xaCmodXcmdata(mod1p),
			true,
		)
	} else {
		return xaStreamCompileDefuns(names, mod1b, vbase, sst0)
	}
}

// Emit startup code setting `rt_flag_pure_binary = 1` in standalone `--pure` ELF binaries.
func xaEmitPureFlag(initlbl any, vbase any, mod any, acc any) any {
	if (alTruthy(xaCmodXcmpure(mod)) &&
		(xaCmodSandboxP(mod) == nil) &&
		alEqual(initlbl, "xa_init_program") &&
		alEqual(vbase, 4194304)) {
		return xaAsm(acc, movRi(0, 1), movRipr("rt_flag_pure_binary", 0))
	} else {
		return acc
	}
}

// Install the compiled `xa-std-sort-keys` function pointer into the sandbox TLS hook slot at sandbox unit initialization.
func xaEmitSbSortHook(mod any, acc any) any {
	if (xaCmodSandboxP(mod) == nil) {
		return acc
	} else {
		hit := xaSbGet("xa-std-sort-keys", xaCmodXcmfuns(mod))
		if (hit == nil) {
			return acc
		} else {
			flbl := xaFnLblOf(alHead(alTail(hit)), "xa-std-sort-keys", mod)
			return xaAsm(acc, leaRip(0, flbl), movGsr(xaRtTlsSortkeysOff(), 0))
		}
	}
}

// Compile and stream the module init routine (`initlbl`) along with its lambdas, quotes, symbols, bignums, and top-level forms.
func xaStreamCompileInitAs(initlbl any, mod any, vbase any, sst any) any {
	fres := xaAnalyzeFnBodyWith(nil, xaCmodXcmtops(mod))
	boxed := alHead(fres)
	cset := nth(1, fres)
	mset := nth(2, fres)
	if (alTruthy(xaCmodXcmpure(mod)) && ((boxed == nil) == nil)) {
		panic("Pure mode forbids captured mutable cell")
	} else {
		initregs := []any{3, 14, 15}
		ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, boxed, cset, nil, mset, nil, initregs, 0, nil)
		tmod0 := xaCmodUpd(mod, _code, nil, _cold, nil)
		rtop := xaInitTopsLoop(xaCmodXcmtops(tmod0), ctx0, tmod0)
		ctx1 := alHead(rtop)
		tmod1 := alTail(rtop)
		topcode := reverse(xaCmodXcmcode(tmod1))
		topcold := reverse(xaCmodXcmcold(tmod1))
		tmod2 := xaCmodUpd(tmod1, _code, nil, _cold, nil)
		hasTlam := (alEqual(initlbl, "xa_init_program") && (!(xaCmodXcmlams(tmod2) == nil)))
		sst0b := func() any { if alTruthy(hasTlam) { return xaStreamAddIr([]any{[]any{0, "xa_bt_top_bar"}}, vbase, sst) }; return sst }()
		tmod2b := func() any { if alTruthy(hasTlam) { return xaCmodEmitData([]any{0, "xa_bt_top_bar_mark"}, tmod2) }; return tmod2 }()
		lpr := xaStreamCompileLambdas(tmod2b, vbase, sst0b)
		tmod3 := alHead(lpr)
		sst1 := alTail(lpr)
		qmod0 := xaCmodUpd(tmod3, _code, nil)
		rquos := reverse(xaCmodXcmquos(qmod0))
		allowskip := ((xaCmodSandboxP(qmod0) == nil) &&
			alEqual(initlbl, "xa_init_program") &&
			alEqual(vbase, 4194304))
		if ((xaCmodSandboxP(qmod0) == nil) && alEqual(vbase, 4194304) && (xaListLen(rquos) >= 16)) {
			pi := xaInitPreinternQuotes(rquos, xaFnctxXfcslot(ctx1), xaFnctxXfcmaxslot(ctx1), 0, nil, qmod0)
			maxs := nth(0, pi)
			totw := nth(1, pi)
			wquos := nth(2, pi)
			smod2 := nth(3, pi)
			nslots0 := (3 + maxs)
			nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
			objpfx := xaCmodXcmobjpfx(smod2)
			pbuf0 := xaAsm(nil, label(initlbl))
			pbuf1 := xaRtProWith(nslots, 0, pbuf0)
			pbuf2 := xaEmitSbSortHook(smod2, xaEmitPureFlag(initlbl, vbase, smod2, pbuf1))
			pbuf3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, pbuf2)
			pbuf4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf3)
			sst2 := xaStreamAddIr(xaPeepholeForMod(reverse(pbuf4), smod2), vbase, sst1)
			sst3 := xaInitStreamParQuotes(wquos, totw, xaFnctxXfcslot(ctx1), xaCmodO2P(smod2), smod2, vbase, sst2)
			fbuf := func() any { if alTruthy(allowskip) { return xaAsm(nil, call("rt_freeze_const_globals")) }; return nil }()
			tpr := xaEmitInitTopcode(topcode, allowskip, smod2, fbuf)
			smod2b := alTail(tpr)
			tbuf := xaRevPrepend(topcold, xaRtEpiOnto(alHead(tpr)))
			sst4 := xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), vbase, sst3)
			smod3 := xaCmodUpd(smod2b, _code, nil)
			return alCons(smod3, sst4)
		} else {
			rq := xaInitQuotesLoop(rquos, ctx1, qmod0)
			ctx2 := alHead(rq)
			qmod1 := alTail(rq)
			quocode := reverse(xaCmodXcmcode(qmod1))
			smod2 := xaCmodUpd(qmod1, _code, nil)
			objpfx := xaCmodXcmobjpfx(smod2)
			nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
			nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
			buf := xaAsm(nil, label(initlbl))
			buf_2 := xaEmitSandboxStackchk(smod2, nslots, buf)
			buf_3 := xaRtProWith(nslots, 0, buf_2)
			buf_4 := xaEmitSbSortHook(smod2, xaEmitPureFlag(initlbl, vbase, smod2, buf_3))
			buf_5 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_4)
			buf_6 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_5)
			buf_7 := xaRevPrepend(quocode, buf_6)
			buf_8 := func() any { if alTruthy(allowskip) { return xaAsm(buf_7, call("rt_freeze_const_globals")) }; return buf_7 }()
			tpr := xaEmitInitTopcode(topcode, allowskip, smod2, buf_8)
			smod2b := alTail(tpr)
			buf_9 := xaRtEpiOnto(alHead(tpr))
			buf_10 := xaRevPrepend(topcold, buf_9)
			opt := xaPeepholeForMod(reverse(buf_10), smod2b)
			sst2 := xaStreamAddIr(opt, vbase, sst1)
			smod3 := xaCmodUpd(smod2b, _code, nil)
			return alCons(smod3, sst2)
		}
	}
}

// Expand user macros and compile forms into a streaming ELF/JIT image with full option flags (`pfx`, `shk`, `prof`, `pure`, `o2`, `cflags`).
// !caps: (!jit !io !try)
func xaCompileStreamOpts3(forms any, pfx any, shk any, prof any, pure any, o2 any, cflags any) any {
	cf := xaCflagsWithTc(
		cflags,
		alOr(xaNthSafe(6, cflags), func() any { return xaCliNoTypecheckP() }),
		alOr(xaNthSafe(8, cflags), func() any { return xaCliStrictTypesP() }),
	)
	return xaCompileStreamOpts3Core(xaExpandUserMacros(forms), pfx, shk, prof, pure, o2, cf)
}

// Compile pre-macro-expanded forms into a streaming ELF/JIT image with full option flags.
func xaCompileStreamOpts3Pre(forms any, pfx any, shk any, prof any, pure any, o2 any, cflags any) any {
	return xaCompileStreamOpts3Core(forms, pfx, shk, prof, pure, o2, cflags)
}

// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
// reusing precomputed `mres-tbl` entries during fixparam inference.
func xaO2PrecheckTypesWith(mod any, mresTbl any) any {
	if (alTruthy(xaCmodNoTypecheckP(mod)) || alTruthy(xaTypTableEmptyP(xaCmodTyptbl(mod)))) {
		return nil
	} else {
		return xaInferTypesModOpts(xaInferFixparamsWith(mod, mresTbl), true, nil)
	}
}

// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away.
func xaO2PrecheckTypes(mod any) any {
	return xaO2PrecheckTypesWith(mod, nil)
}

// Transfer precomputed fixparams and inferred types from `prety` onto an unchanged `-O2` module and attach `$f64` ABI.
func xaO2ReusePrety(mod1t any, prety any) any {
	v := alTail(alTail(alTail(mod1t)))
	mod1f := xaCmodWithV(mod1t, alPut(v, 17, xaCmodXcmfixparams(prety)))
	mod1ty := xaCmodSetTyptbl(mod1f, xaCmodTyptbl(prety))
	return xaO2AttachF64abi(mod1ty)
}

// Core streaming compilation pipeline: scan, uniqueness/caps/shake, `-O2` transforms, type/fixnum inference,
// parallel codegen, and ELF finish (optionally allowing host stash ops in trusted evaluator builds).
func xaCompileStreamOpts3CoreOpts(forms any, pfx any, shk any, prof any, pure any, o2 any, cflags any, allowStash any) any {
	pforms := xaPrepFormsOpts(forms, true, allowStash)
	mod0a := xaCmodNew()
	xcmo2 := func() any { if (alTruthy(o2) || (!(cflags == nil))) { return []any{o2, nil, nil, cflags} }; return nil }()
	mod0 := xaCmodUpd(mod0a, _prof, prof, _pure, true, _o2, xcmo2)
	mod1 := xaScanTopLoopPre(pforms, mod0)
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, (shk == nil)))
	mod1s := xaShakeMod(mod1u, shk)
	mod1c := xaCheckCapsMod(func() any { if ((shk == nil) || (xaCmodCaps(mod1s) == nil)) { return mod1s }; return xaCheckFnCapsMod(mod1s, true) }())
	mres0 := func() any { if alTruthy(o2) { return xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), nil) }; return nil }()
	prety := func() any { if alTruthy(o2) { return xaO2PrecheckTypesWith(mod1c, mres0) }; return nil }()
	mod1pre := func() any { if alTruthy(o2) { return xaO2PrecheckModWith(mod1c, mres0) }; return mod1c }()
	tr := func() any { if alTruthy(o2) { return xaO2TransformModMresOpts(mod1pre, mres0, (!(prety == nil))) }; return []any{mod1pre, true, nil} }()
	mod1t := nth(0, tr)
	rwchg := nth(1, tr)
	mres1 := nth(2, tr)
	mod1ty := func() any { if (alTruthy(o2) && (!(prety == nil)) && (rwchg == nil)) { return xaO2ReusePrety(mod1t, prety) }; return xaInferTypesModOpts(xaInferFixparamsWith(mod1t, mres1), (prety == nil), true) }()
	inltbl := xaBuildInlineTblMod(mod1ty, o2)
	mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
	sst0 := alHead(pfx)
	rtdata := alTail(pfx)
	dpr := xaParCompileDefuns(xaCmodXcmfunord(mod1b), xaTraceCacheRetcounts(mod1b), 4194304, sst0)
	mod2 := alHead(dpr)
	sst1 := alTail(dpr)
	mod2c := xaCmodUpd(mod2, _code, nil)
	hmod := xaEmitStdlibHooksIn(mod2c)
	hpr := xaStreamFlushMod(hmod, 4194304, sst1)
	ipr := xaStreamCompileInitAs("xa_init_program", alHead(hpr), 4194304, alTail(hpr))
	modf := alHead(ipr)
	sstf := alTail(ipr)
	udata := xaBuildUserData(modf)
	return xaStreamFinishElf(sstf, rtdata, udata, 180224)
}

// Compile forms into a streaming ELF image with optional shaking, profiling, purity, and `-O2` (no extra `cflags`).
// !caps: (!jit !io !try)
func xaCompileStreamOpts2(forms any, pfx any, shk any, prof any, pure any, o2 any) any {
	return xaCompileStreamOpts3(forms, pfx, shk, prof, pure, o2, nil)
}

// Compile forms into a streaming ELF image at `-O1` with shaking, profiling, and purity options.
// !caps: (!jit !io !try)
func xaCompileStreamOpts(forms any, pfx any, shk any, prof any, pure any) any {
	return xaCompileStreamOpts2(forms, pfx, shk, prof, pure, nil)
}

// Compile forms into a pure streaming ELF image at `-O1` using a pre-built runtime stream prefix.
// !caps: (!jit !io !try)
func xaCompileStreamCore(forms any, pfx any, shk any, prof any) any {
	return xaCompileStreamOpts(forms, pfx, shk, prof, true)
}

// Compile forms at `-O1` without shaking or profiling against a pre-built runtime stream prefix.
// !caps: (!jit !io !try)
func xaStreamCompilePfx(forms any, pfx any) any {
	return xaCompileStreamCore(forms, pfx, nil, nil)
}

// Compile forms into GNU assembler (`.s`) text using the non-streaming full module IR builder.
// !caps: (!jit !io !try)
func xaCompileToGas(forms any) any {
	ir := xaBuildModuleIr(forms)
	code := alHead(ir)
	data := alTail(ir)
	return xaEmitGas(code, data, 180224)
}

// Compile forms into a hex-encoded ELF64 binary string via the non-streaming module IR path.
// !caps: (!jit !io !try)
func xaCompileToElfRes(forms any) any {
	ir := xaBuildModuleIr(forms)
	code := alHead(ir)
	data := alTail(ir)
	return xaEmitElfHex(code, data, 180224)
}

// Core streaming compilation pipeline for normal user code (strict internal-op checks).
func xaCompileStreamOpts3Core(forms any, pfx any, shk any, prof any, pure any, o2 any, cflags any) any {
	return xaCompileStreamOpts3CoreOpts(forms, pfx, shk, prof, pure, o2, cflags, nil)
}

// Compile forms at `-O1` into a packed `(size . byte-chunks)` ELF64 image with a fresh runtime stream prefix.
// !caps: (!jit !io !try)
func xaCompileToElfPacked(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamCore(forms, pfx, nil, nil)
}

// Compile trusted `tools/xa_eval_ext.aln` into a packed ELF64 image with host `TLS[65480]` stash ops enabled.
// !caps: (!jit !io !try)
func xaCompileToElfEval(forms any) any {
	pfx := xaRtStreamPrefix()
	cf := xaCflagsWithTc(nil, xaCliNoTypecheckP(), xaCliStrictTypesP())
	return xaCompileStreamOpts3CoreOpts(
		xaExpandUserMacrosOpts(forms, true),
		pfx,
		nil,
		nil,
		nil,
		nil,
		cf,
		true,
	)
}

// Compile forms at `-O1` with tree-shaking enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
func xaCompileToElfShaken(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamCore(forms, pfx, true, nil)
}

// Compile forms at `-O2` without tree-shaking into a packed ELF64 image.
// !caps: (!jit !io !try)
func xaCompileToElfO2(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamOpts2(forms, pfx, nil, nil, nil, true)
}

// Compile forms at `-O2` with tree-shaking enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
func xaCompileToElfShakenO2(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamOpts2(forms, pfx, true, nil, nil, true)
}

// Compile forms at `-O1` with `--profile` RDTSC instrumentation into a packed ELF64 image.
// !caps: (!jit !io !try)
func xaCompileToElfProfiled(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamCore(forms, pfx, nil, true)
}

// Compile forms at `-O1` with both tree-shaking and `--profile` enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
func xaCompileToElfShakenProfiled(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamCore(forms, pfx, true, true)
}

// Compile forms at `-O1` with runtime `requires`/`ensures` contract checks enabled.
// !caps: (!jit !io !try)
func xaCompileToElfContracts(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamOpts3(forms, pfx, nil, nil, nil, nil, []any{true, nil, nil})
}

// Compile forms at `-O2` with runtime `requires`/`ensures` contract checks enabled.
// !caps: (!jit !io !try)
func xaCompileToElfContractsO2(forms any) any {
	pfx := xaRtStreamPrefix()
	return xaCompileStreamOpts3(forms, pfx, nil, nil, nil, true, []any{true, nil, nil})
}

// Full-featured ELF64 entrypoint accepting capability specs, shaking, profiling, purity, `-O2`, contracts, and `--trace`.
// !caps: (!jit !io !try)
func xaCompileToElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	cspec := xaParseCapsSpec(capsStr)
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	cflags := func() any { if (alTruthy(contracts) || (!(cspec == nil)) || (!(tfn == nil))) { return []any{contracts, cspec, nil, tfn} }; return nil }()
	pfx := xaRtStreamPrefix()
	return xaCompileStreamOpts3(forms, pfx, shk, prof, pure, o2, cflags)
}

// ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, contracts, and `--trace` flags (profiling off).
// !caps: (!jit !io !try)
func xaCompileToElfFull(forms any, capsStr any, shk any, pure any, o2 any, contracts any, traceFn any) any {
	return xaCompileToElfFullProf(forms, capsStr, shk, nil, pure, o2, contracts, traceFn)
}

// ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, and contracts flags (profiling and tracing off).
// !caps: (!jit !io !try)
func xaCompileToElfCaps(forms any, capsStr any, shk any, pure any, o2 any, contracts any) any {
	return xaCompileToElfFull(forms, capsStr, shk, pure, o2, contracts, nil)
}

// Compile forms at `-O1` and serialize the resulting ELF64 image to a lowercase hex string.
// !caps: (!jit !io !try)
func xaCompileToElfHexStr(forms any) any {
	packed := xaCompileToElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Compile forms via non-streaming user IR against a pre-relaxed runtime prefix into an ELF64 image.
// !caps: (!jit !io !try)
func xaCompilePfx(forms any, pfx any) any {
	uir := xaBuildUserIr(forms)
	return xaEmitElfPfx(pfx, alHead(uir), alTail(uir), 180224)
}

// Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: (!jit !io !try)
func xaCompileAirA64ToJit(forms any, symalist any, jitvbase any) any {
	return xaBeA64CompileJit(forms, symalist, jitvbase)
}

// Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: !io
func xaCompileAirA64ToJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps)
}

// Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: (!jit !io !try)
func xaCompileAirX64ToJit(forms any, symalist any, jitvbase any) any {
	return xaBeX64CompileJit(forms, symalist, jitvbase)
}

// Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: !io
func xaCompileAirX64ToJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps)
}

// Find the two runtime architecture markers without building a throwaway assembler label map.
// AArch64 takes precedence if both markers are present, just as in the legacy table lookup.
func xaJitHostKind(symalist any, airX64P any) any {
	if (symalist == nil) {
		if alTruthy(airX64P) {
			return alSym("air-x64")
		} else {
			return alSym("legacy")
		}
	} else {
		nm := alHead(alHead(symalist))
		if alEqual(nm, "__xa_arch_a64") {
			return alSym("air-a64")
		} else if alEqual(nm, "__xa_arch_x64_air") {
			return xaJitHostKind(alTail(symalist), true)
		} else {
			return xaJitHostKind(alTail(symalist), airX64P)
		}
	}
}

// Compile user forms into a relocatable W^X JIT code/data payload at `jitvbase`, routed by the host runtime's
// `rt_jit_symtab` marker. Only the legacy path needs an assembler label map here.
// !caps: (!jit !io !try)
func xaJitCompile(forms any, symalist any, jitvbase any) any {
	__xar_case_k := xaJitHostKind(symalist, nil)
	switch __xar_case_k {
	case alSym("air-a64"):
		return xaBeA64CompileJit(forms, symalist, jitvbase)
	case alSym("air-x64"):
		return xaBeX64CompileJit(forms, symalist, jitvbase)
	default:
		seedtbl := xaBuildSymTblLoop(symalist, nil)
		uforms := xaExpandUserMacros(forms)
		mforms := xaPrepFormsWith(uforms, xaFormsUseStdP([]any{uforms}))
		noTc := xaCliNoTypecheckP()
		strictTc := xaCliStrictTypesP()
		mod0a := xaCmodNew()
		mod0 := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
		mod1 := xaScanTopLoopPre(mforms, mod0)
		mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), nil)), nil)
		mod1f := xaInferFixparams(mod1s)
		mod1ty := xaInferTypesMod(mod1f)
		inltbl := xaBuildInlineTblMod(mod1ty, nil)
		mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
		sst0 := xaStreamNew(0, seedtbl)
		dpr := xaStreamCompileDefuns(xaCmodXcmfunord(mod1b), mod1b, jitvbase, sst0)
		ipr := xaStreamCompileInitAs("xa_init_program", alHead(dpr), jitvbase, alTail(dpr))
		modf := alHead(ipr)
		sstf := alTail(ipr)
		udata := xaBuildUserData(modf)
		return xaStreamFinishJit(sstf, udata, jitvbase)
	}
}

// Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
// source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
// deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
// minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
// nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
// capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
// Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
// list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
// total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
// form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
// captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
// the captured references). Worst-case compile time at the limits is
// ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
func xaSbxPushKids(x any, d any, ld any, inq any, wlim any, n any, syms any, stk any) any {
	if pairp(x) {
		if (n >= wlim) {
			return "wide"
		} else {
			stk1 := func() any { if pairp(alHead(x)) { return alCons([]any{alHead(x), d, ld, inq}, stk) }; return stk }()
			syms1 := func() any { if symbolp(alHead(x)) { return (syms + 1) }; return syms }()
			return xaSbxPushKids(alTail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
		}
	} else {
		return []any{stk, n, syms}
	}
}

// Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
func xaSbxHeadIs(form any, nm any) any {
	if pairp(form) {
		hd := alHead(form)
		if symbolp(hd) {
			return alEqual(alStr(hd), nm)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
func xaSbxArithHeadP(form any) any {
	if alTruthy(xaSbxHeadIs(form, "+")) {
		return true
	} else if alTruthy(xaSbxHeadIs(form, "-")) {
		return true
	} else {
		return xaSbxHeadIs(form, "*")
	}
}

// Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
func xaSbxMsgShape() any {
	return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"
}

// Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
func xaSbxMsgCost() any {
	return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"
}

// Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
func xaSbxStep(r any, form any, ld any, tot any, wtot any, lw any, maxd any) any {
	tot2 := (tot + nth(1, r))
	if (tot2 > 10000) {
		return xaSbxMsgShape()
	} else {
		argc := (nth(1, r) - 1)
		w2 := func() any { if alTruthy(xaSbxArithHeadP(form)) { return (wtot + (argc * argc)) }; return wtot }()
		lw2 := (lw + (ld * nth(2, r)))
		if (w2 > 131072) {
			return xaSbxMsgCost()
		} else if (lw2 > 1500) {
			return xaSbxMsgCost()
		} else {
			return xaSbxDepthLoop(alHead(r), maxd, tot2, w2, lw2)
		}
	}
}

// Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
func xaSbxDepthLoop(stk any, maxd any, tot any, wtot any, lw any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		form := alHead(top)
		d := nth(1, top)
		ld := (nth(2, top) + func() any { if alTruthy(xaSbxHeadIs(form, "lambda")) { return 1 }; return 0 }())
		inq := alOr(nth(3, top), func() any { return xaSbxHeadIs(form, "quote") })
		if (d > maxd) {
			return xaSbxMsgShape()
		} else if (ld > 24) {
			return xaSbxMsgCost()
		} else {
			r := xaSbxPushKids(
				form,
				(d + 1),
				ld,
				inq,
				func() any { if alTruthy(inq) { return 4096 }; return 2048 }(),
				0,
				0,
				alTail(stk),
			)
			if stringp(r) {
				return xaSbxMsgShape()
			} else {
				return xaSbxStep(r, form, ld, tot, wtot, lw, maxd)
			}
		}
	}
}

// Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
func xaSbxCheckDepth(forms any) any {
	r := xaSbxDepthLoop([]any{[]any{forms, 0, 0, nil}}, 256, 0, 0, 0)
	if stringp(r) {
		panic(r)
	} else {
		return true
	}
}

// Hardened sandbox JIT compiler enforcing AST shape/cost limits, purity, capability isolation, fuel checks, and
// no-defmacro rules, routed like `xa-jit-compile` (AIR AArch64, AIR x86-64 on air-m4b hosts, else legacy x86-64).
// !caps: !io
func xaJitCompileSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	__xar_case_k := xaJitHostKind(symalist, nil)
	switch __xar_case_k {
	case alSym("air-a64"):
		return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps)
	case alSym("air-x64"):
		return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps)
	default:
		seedtbl := xaBuildSymTblLoop(symalist, nil)
		forms := xaNormVecLits(forms0)
		_dchk := xaSbxCheckDepth(forms)
		_chk := xaCheckNoInternalOps(forms)
		_pchk := xaCheckPureSyntax(forms)
		_sbok := xaSbValidateAst(forms)
		_nchk := xaModChkNestedModimp(forms)
		mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModules(forms) }; return forms }()
		_nomac := func() any { if alTruthy(xaUmacHasDefmacroP(mforms)) { return func() any { panic("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first") }() }; return true }()
		expanded := xaExpandMacrosLim(mforms, 20000)
		_dchk2 := xaSbxCheckDepth(expanded)
		_nstd := xaSbCheckNoStdRedef(expanded)
		pforms := xaAppendFast(xaPrepStdForms(expanded), expanded)
		cspec := xaSandboxCapsSpec(caps)
		cf := xaCflagsWithTc([]any{nil, cspec, true}, xaCliNoTypecheckDirectP(), xaCliStrictTypesDirectP())
		mod0a := xaCmodNew()
		mod0 := xaCmodUpd(mod0a, _pure, true, _o2, []any{nil, nil, nil, cf})
		mod1 := xaScanTopLoop(pforms, mod0)
		mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true))
		mod1s := xaShakeMod(mod1u, nil)
		mod1c := xaCheckCapsMod(mod1s)
		mod1f := xaInferFixparams(mod1c)
		mod1ty := xaInferTypesMod(mod1f)
		inltbl := nil
		mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
		sst0 := xaStreamNew(0, seedtbl)
		dpr := xaStreamCompileDefuns(xaCmodXcmfunord(mod1b), mod1b, jitvbase, sst0)
		ipr := xaStreamCompileInitAs("xa_init_program", alHead(dpr), jitvbase, alTail(dpr))
		modf := alHead(ipr)
		sstf := alTail(ipr)
		udata := xaBuildUserData(modf)
		return xaStreamFinishJit(sstf, udata, jitvbase)
	}
}

// Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
func xaXaoTextRel5(opc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextLoop(
			rem,
			(pos + 5),
			tbl,
			alCons(xaPk1U32(opc, 0), chs),
			defs,
			alCons(alCons((pos + 1), lbl), rels),
		)
	} else {
		return xaXaoTextLoop(rem, (pos + 5), tbl, xaEncRel5Raw(opc, lbl, pos, tbl, chs), defs, rels)
	}
}

// Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
func xaXaoTextJcc(cc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextJccExt(cc, lbl, pos, rem, tbl, chs, defs, rels)
	} else {
		return xaXaoTextLoop(rem, (pos + 6), tbl, xaEncJccRaw(cc, lbl, pos, tbl, chs), defs, rels)
	}
}

// Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
func xaXaoTextJccExt(cc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	ccnum := xaCcCode(cc)
	opc2 := (128 + ccnum)
	pk := xaPk2U32(15, opc2, 0)
	return xaXaoTextLoop(rem, (pos + 6), tbl, alCons(pk, chs), defs, alCons(alCons((pos + 2), lbl), rels))
}

// Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
func xaXaoTextRipop(opc any, r any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextRipopExt(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
	} else {
		return xaXaoTextLoop(rem, (pos + 7), tbl, xaEncRipopRaw(opc, r, lbl, pos, tbl, chs), defs, rels)
	}
}

// Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
func xaXaoTextRipopExt(opc any, r any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	rex := xaRex(1, xaRegHi(r), 0, 0)
	mrm := xaModrm(0, xaRegLo(r), 5)
	pk := xaPk3U32(rex, opc, mrm, 0)
	return xaXaoTextLoop(rem, (pos + 7), tbl, alCons(pk, chs), defs, alCons(alCons((pos + 3), lbl), rels))
}

// Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
func xaXaoTextLoop(insts any, pos any, tbl any, chs any, defs any, rels any) any {
	if (insts == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rels)}
	} else {
		ins := alHead(insts)
		rem := alTail(insts)
		op := alHead(ins)
		if alEqual(op, 0) {
			return xaXaoTextLbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 7) {
			return xaXaoTextRel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 9) {
			return xaXaoTextRel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 5) {
			return xaXaoTextJcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 15) {
			return xaXaoTextRipop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 16) {
			return xaXaoTextRipop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 17) {
			return xaXaoTextRipop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else {
			sz := xaInstSize(ins, pos)
			nchs := xaEncInstRaw(ins, pos, tbl, chs)
			return xaXaoTextLoop(rem, (pos + sz), tbl, nchs, defs, rels)
		}
	}
}

// Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
func xaXaoTextLbl(lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if stringp(lbl) {
		return xaXaoTextLoop(rem, pos, tbl, chs, alCons(alCons(lbl, pos), defs), rels)
	} else {
		return xaXaoTextLoop(rem, pos, tbl, chs, defs, rels)
	}
}

// Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
func xaXaoEncTextChs(codeinsts any) any {
	rel := xaRelaxCodeChunk(codeinsts, 0, 0, nil)
	tbl := nth(1, rel)
	rcode := nth(2, rel)
	return xaXaoTextLoop(rcode, 0, tbl, nil, nil, nil)
}

// Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
func xaXaoEncText(codeinsts any) any {
	r := xaXaoEncTextChs(codeinsts)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
func xaXaoEncTextBin(codeinsts any) any {
	r := xaXaoEncTextChs(codeinsts)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
func xaXaoDataLoop(insts any, pos any, chs any, defs any, rels any) any {
	if (insts == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rels)}
	} else {
		ins := alHead(insts)
		rem := alTail(insts)
		op := alHead(ins)
		if alEqual(op, 0) {
			return xaXaoDataLbl(nth(1, ins), pos, rem, chs, defs, rels)
		} else if alEqual(op, 47) {
			return xaXaoDataLoop(rem, (pos + 8), alCons(-8, chs), defs, alCons(alCons(pos, nth(1, ins)), rels))
		} else {
			sz := xaInstSize(ins, pos)
			nchs := xaEncInstRaw(ins, pos, nil, chs)
			return xaXaoDataLoop(rem, (pos + sz), nchs, defs, rels)
		}
	}
}

// Record a string-named label's data-section byte offset into the XAO symbol-definition list.
func xaXaoDataLbl(lbl any, pos any, rem any, chs any, defs any, rels any) any {
	if stringp(lbl) {
		return xaXaoDataLoop(rem, pos, chs, alCons(alCons(lbl, pos), defs), rels)
	} else {
		return xaXaoDataLoop(rem, pos, chs, defs, rels)
	}
}

// Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
func xaXaoEncDataChs(datainsts any) any {
	dnorm := xaNormInsts(datainsts)
	return xaXaoDataLoop(dnorm, 0, nil, nil, nil)
}

// Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
func xaXaoEncData(datainsts any) any {
	r := xaXaoEncDataChs(datainsts)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
func xaXaoEncDataBin(datainsts any) any {
	r := xaXaoEncDataChs(datainsts)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
// (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
func xaXaoEscRep(c any) any {
	if alEqual(c, 92) {
		return "\\\\"
	} else if alEqual(c, 32) {
		return "\\s"
	} else if alEqual(c, 9) {
		return "\\t"
	} else if alEqual(c, 10) {
		return "\\n"
	} else if alEqual(c, 13) {
		return "\\r"
	} else {
		return nil
	}
}

// Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
func xaXaoEscLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return xaJoinRev(alCons(alSub(s, start, n), acc))
	} else {
		r := xaXaoEscRep(alAt(s, i))
		if (r == nil) {
			return xaXaoEscLoop(s, (i + 1), n, start, acc)
		} else {
			return xaXaoEscLoop(s, (i + 1), n, (i + 1), alCons(r, alCons(alSub(s, start, i), acc)))
		}
	}
}

// Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
func xaXaoEsc(s any) any {
	if alEqual(alLen(s), 0) {
		return "\\e"
	} else {
		return xaXaoEscLoop(s, 0, alLen(s), 0, nil)
	}
}

// Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
func xaXaoFmtDefs(tag any, defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		ln := xaCat5(tag, " ", xaXaoEsc(alHead(d)), " ", alCat(alStr(alTail(d)), "\n"))
		return xaXaoFmtDefs(tag, alTail(defs), alCons(ln, acc))
	}
}

// Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
func xaXaoFmtRels(tag any, rels any, acc any) any {
	if (rels == nil) {
		return acc
	} else {
		r := alHead(rels)
		ln := xaCat5(tag, " ", alStr(alHead(r)), " ", alCat(xaXaoEsc(alTail(r)), "\n"))
		return xaXaoFmtRels(tag, alTail(rels), alCons(ln, acc))
	}
}

// Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
func xaXaoFmtExports(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		p1 := xaCat4("EXPORT ", xaXaoEsc(fname), " ", xaXaoEsc(clbl))
		p2 := xaCat5(" ", xaXaoEsc(elbl), " ", alStr(arity), "\n")
		return xaXaoFmtExports(alTail(names), mod, alCons(alCat(p1, p2), acc))
	}
}

// Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
func xaXaoExtractUserTextEnd(defs any, lbl any, acc any) any {
	if (defs == nil) {
		return alCons(nil, reverse(acc))
	} else {
		d := alHead(defs)
		if alEqual(alHead(d), lbl) {
			return alCons(alTail(d), xaRevPrepend(acc, alTail(defs)))
		} else {
			return xaXaoExtractUserTextEnd(alTail(defs), lbl, alCons(d, acc))
		}
	}
}

// Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
func xaXaoFmtBtblFuns(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		ln := xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n")
		return xaXaoFmtBtblFuns(alTail(names), mod, alCons(ln, acc))
	}
}

// Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
func xaXaoFmtBtblLams(items any, mod any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
			if (fid == nil) {
				return xaXaoFmtBtblLams(alTail(items), mod, acc)
			} else {
				elbl := xaObjSym("xen_", fid, mod)
				ln := xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n")
				return xaXaoFmtBtblLams(alTail(items), mod, alCons(ln, acc))
			}
		} else {
			return xaXaoFmtBtblLams(alTail(items), mod, acc)
		}
	}
}

// Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
func xaXaoFmtUserTextEnd(ute any, acc any) any {
	if (ute == nil) {
		return acc
	} else {
		return alCons(xaCat3("USER_TEXT_END ", alStr(ute), "\n"), acc)
	}
}

// Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
func xaXaoPuMask(pu any, idx any, acc any) any {
	if (pu == nil) {
		return acc
	} else {
		nacc := func() any { if ((idx < 60) && (!(alHead(pu) == nil))) { return (acc | alWrap(alShl(1, idx))) }; return acc }()
		return xaXaoPuMask(alTail(pu), (idx + 1), nacc)
	}
}

// Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
func xaXaoFmtUniqExports(names any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		uhit := func() any {
			if (utbl == nil) {
				return nil
			} else {
				h1 := xaSbGet(fname, utbl)
				if (h1 == nil) {
					return xaSbGet(stringDowncase(fname), utbl)
				} else {
					return h1
				}
			}
		}()
		if ((uhit == nil) || (alTail(uhit) == nil)) {
			return xaXaoFmtUniqExports(alTail(names), utbl, acc)
		} else {
			umask := xaXaoPuMask(alHead(alTail(uhit)), 0, 0)
			if (umask > 0) {
				ln := xaCat5("UNIQ_EXPORT ", xaXaoEsc(stringDowncase(fname)), " ", alStr(umask), "\n")
				return xaXaoFmtUniqExports(alTail(names), utbl, alCons(ln, acc))
			} else {
				return xaXaoFmtUniqExports(alTail(names), utbl, acc)
			}
		}
	}
}

// Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
func xaXaoInsPairLoop[V any](p struct{ Head string; Tail V }, xs XaCompStrAlist[V], revpfx XaCompStrAlist[V]) XaCompStrAlist[V] {
	if ((xs == nil) || (xaStrCmp(alHead(p), alHead(alHead(xs))) <= 0)) {
		return xaRevPrepend(revpfx, alCons(p, xs))
	} else {
		return xaXaoInsPairLoop(p, alTail(xs), alCons(alHead(xs), revpfx))
	}
}

// Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
func xaXaoSortPairs[V any](xs XaCompStrAlist[V], acc XaCompStrAlist[V]) XaCompStrAlist[V] {
	if (xs == nil) {
		return acc
	} else {
		return xaXaoSortPairs(alTail(xs), xaXaoInsPairLoop(alHead(xs), acc, nil))
	}
}

// Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
func xaXaoCollectCheckedUniq(ks any, globs any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if ((alLen(k) >= 6) && alEqual(alSub(k, 0, 5), " ?xu ")) {
			vhit := xaSbGet(k, globs)
			umask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(umask) && (umask > 0)) {
				return xaXaoCollectCheckedUniq(alTail(ks), globs, alCons(alCons(alSub(k, 5, alLen(k)), umask), acc))
			} else {
				return xaXaoCollectCheckedUniq(alTail(ks), globs, acc)
			}
		} else {
			return xaXaoCollectCheckedUniq(alTail(ks), globs, acc)
		}
	}
}

// Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
func xaXaoEmitUniqChecked(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		ln := xaCat5("UNIQ_CHECKED ", xaXaoEsc(alHead(p)), " ", alStr(alTail(p)), "\n")
		return xaXaoEmitUniqChecked(alTail(pairs), alCons(ln, acc))
	}
}

// Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
func xaXaoFmtUniqChecked(mod any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return acc
	} else {
		pairs := xaXaoCollectCheckedUniq(mapKeys(globs), globs, nil)
		if (pairs == nil) {
			return acc
		} else {
			return xaXaoEmitUniqChecked(xaXaoSortPairs(pairs, nil), acc)
		}
	}
}

// Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
func xaXaoFmtCapExports(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		low := stringDowncase(fname)
		globs := xaCmodXcmglobs(mod)
		xhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", low), globs) }()
		xmask := func() any { if (xhit == nil) { return 0 }; return alTail(xhit) }()
		fchit := xaSbGet(fname, xaCmodFncaps(mod))
		dcaps := func() any { if ((fchit == nil) || (alTail(fchit) == nil)) { return nil }; return alHead(alTail(fchit)) }()
		cmask := (xmask | xaCapsToMask(dcaps))
		if (cmask > 0) {
			ln := xaCat5("CAP_EXPORT ", xaXaoEsc(low), " ", alStr(cmask), "\n")
			return xaXaoFmtCapExports(alTail(names), mod, alCons(ln, acc))
		} else {
			return xaXaoFmtCapExports(alTail(names), mod, acc)
		}
	}
}

// Collect `?xc <name>` cross-module capability masks checked against external callees.
func xaXaoCollectCheckedCaps(ks any, globs any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if ((alLen(k) >= 6) && alEqual(alSub(k, 0, 5), " ?xc ")) {
			vhit := xaSbGet(k, globs)
			cmask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(cmask) && (cmask > 0)) {
				return xaXaoCollectCheckedCaps(alTail(ks), globs, alCons(alCons(alSub(k, 5, alLen(k)), cmask), acc))
			} else {
				return xaXaoCollectCheckedCaps(alTail(ks), globs, acc)
			}
		} else {
			return xaXaoCollectCheckedCaps(alTail(ks), globs, acc)
		}
	}
}

// Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
func xaXaoEmitCapChecked(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		ln := xaCat5("CAP_CHECKED ", xaXaoEsc(alHead(p)), " ", alStr(alTail(p)), "\n")
		return xaXaoEmitCapChecked(alTail(pairs), alCons(ln, acc))
	}
}

// Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
func xaXaoFmtCapChecked(mod any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return acc
	} else {
		pairs := xaXaoCollectCheckedCaps(mapKeys(globs), globs, nil)
		if (pairs == nil) {
			return acc
		} else {
			return xaXaoEmitCapChecked(xaXaoSortPairs(pairs, nil), acc)
		}
	}
}

// Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
func xaXaoFmtGlobFlag(mod any, key any, line any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	hit := func() any { if (globs == nil) { return nil }; return xaSbGet(key, globs) }()
	if ((!(hit == nil)) && alEqual(alTail(hit), 1)) {
		return alCons(line, acc)
	} else {
		return acc
	}
}

// Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
func xaXaoFormat(objid any, initsym any, tres any, gres any, mres any, cres any, expnames any, mod any, userTextEnd any) any {
	a0 := alCons(xaCat3("XAO1 ", objid, "\n"), nil)
	a1 := alCons(xaCat3("INIT ", initsym, "\n"), a0)
	a2 := alCons(xaCat3("TEXT_LEN ", alStr(alHead(tres)), "\n"), a1)
	a3 := alCons(xaCat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
	a4 := xaXaoFmtDefs("TEXT_DEF", nth(2, tres), a3)
	a5 := xaXaoFmtRels("TEXT_REL32", nth(3, tres), a4)
	a6 := alCons(xaCat3("GDATA_LEN ", alStr(alHead(gres)), "\n"), a5)
	a7 := alCons(xaCat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
	a8 := xaXaoFmtDefs("GDATA_DEF", nth(2, gres), a7)
	a8b := alCons(xaCat3("MDATA_LEN ", alStr(alHead(mres)), "\n"), a8)
	a8c := alCons(xaCat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
	a8d := xaXaoFmtDefs("MDATA_DEF", nth(2, mres), a8c)
	a9 := alCons(xaCat3("CDATA_LEN ", alStr(alHead(cres)), "\n"), a8d)
	a10 := alCons(xaCat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
	a11 := xaXaoFmtDefs("CDATA_DEF", nth(2, cres), a10)
	a12 := xaXaoFmtRels("CDATA_REL64", nth(3, cres), a11)
	a13 := xaXaoFmtExports(expnames, mod, a12)
	a13b := xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13)
	a13c := xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b)
	a13d := xaXaoFmtUserTextEnd(userTextEnd, a13c)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	__th_1 := a13d
	__th_2 := xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1)
	__th_3 := xaXaoFmtUniqChecked(mod, __th_2)
	__th_4 := xaXaoFmtCapExports(pubs, mod, __th_3)
	__th_5 := xaXaoFmtCapChecked(mod, __th_4)
	__th_6 := xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
	__th_7 := xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
	__th_8 := alCons("END\n", __th_7)
	return xaJoinRev(__th_8)
}

// Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
func xaXaoSeedExterns(extlist any, mod any) any {
	if (extlist == nil) {
		return mod
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		rest := func() any { if pairp(raw) { return alTail(raw) }; return 0 }()
		umask := func() any { if pairp(rest) { return alHead(rest) }; return rest }()
		cmask0 := func() any { if pairp(rest) { return alTail(rest) }; return 0 }()
		cmask := func() any { if numberp(cmask0) { return cmask0 }; return 0 }()
		nm := xaXaoExtName(sym)
		if alEqual(ar, -2) {
			panic(alCat("Pure error: extern mutable globals are not supported: ", nm))
		} else {
			rec := []any{0, ar, nil, nil}
			nfuns := xaSbPut(nm, rec, xaCmodXcmfuns(mod))
			nglobs0 := func() any { if ((ar > 0) && numberp(umask) && (umask > 0)) { return xaSbPut(alCat(" ?xu ", nm), umask, xaCmodXcmglobs(mod)) }; return xaCmodXcmglobs(mod) }()
			nglobs := xaSbPut(alCat(" ?xc ", nm), cmask, nglobs0)
			mod2 := xaCmodUpd(mod, _funs, nfuns, _globs, nglobs)
			return xaXaoSeedExterns(alTail(extlist), mod2)
		}
	}
}

// Normalize an external symbol or string name to lowercase for XAO extern table lookup.
func xaXaoExtName(sym any) any {
	if symbolp(sym) {
		return stringDowncase(alStr(sym))
	} else {
		return stringDowncase(sym)
	}
}

// Emit stdlib runtime-bridge hooks into an XAO unit when forced or when the unit defines `xa-std-parse-lisp`.
func xaXaoOptHooks(mod any, force any) any {
	if alTruthy(force) {
		return xaEmitStdlibHooksIn(mod)
	} else {
		hit := xaSbGet("xa-std-parse-lisp", xaCmodXcmfuns(mod))
		if (hit == nil) {
			return mod
		} else if (alHead(alTail(hit)) > 0) {
			return xaEmitStdlibHooksIn(mod)
		} else {
			return mod
		}
	}
}

// Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
func xaZeroBytesLoop(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else if (n >= 8) {
		return xaZeroBytesLoop(alWrap((n - 8)), alCons(bytesU64(0), acc))
	} else if (n >= 4) {
		return xaZeroBytesLoop(alWrap((n - 4)), alCons(bytesU32(0), acc))
	} else {
		return xaZeroBytesLoop(alWrap((n - 1)), alCons(bytesByte(0), acc))
	}
}

// Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
func xaPkBytesLoop(val any, cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else if (cnt >= 4) {
		return xaPkBytesLoop(alShr(val, 32), alWrap((cnt - 4)), alCons(bytesU32((val & 4294967295)), acc))
	} else {
		return xaPkBytesLoop(alShr(val, 8), alWrap((cnt - 1)), alCons(bytesByte((val & 255)), acc))
	}
}

// Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
func xaChunksToBytesLoop(xs any, acc any) any {
	if (xs == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		ch := alHead(xs)
		if stringp(ch) {
			return xaChunksToBytesLoop(alTail(xs), alCons(ch, acc))
		} else if (ch < 0) {
			return xaChunksToBytesLoop(alTail(xs), xaZeroBytesLoop((0 - ch), acc))
		} else {
			cnt := alShr(ch, 56)
			if (cnt == 4) {
				return xaChunksToBytesLoop(alTail(xs), alCons(bytesU32((ch & 4294967295)), acc))
			} else {
				return xaChunksToBytesLoop(alTail(xs), xaPkBytesLoop(ch, cnt, acc))
			}
		}
	}
}

// Entry point materializing an assembler chunk list into a contiguous raw binary string.
func xaChunksToBytes(xs any) any {
	return xaChunksToBytesLoop(xs, nil)
}

// Decode one ASCII hexadecimal character into its 0..15 nibble value.
func xaXao6HexNib(c any) any {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else {
		panic("Invalid hex digit in XAO7")
	}
}

// Decode the trailing `< 4` bytes of a hex string into raw bytes.
func xaXao6HexDecTail(s any, i any, end any, acc any) any {
	if (i >= end) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		hi := xaXao6HexNib(alAt(s, i))
		lo := xaXao6HexNib(alAt(s, alWrap((i + 1))))
		return xaXao6HexDecTail(s, alWrap((i + 2)), end, alCons(bytesByte((alWrap(alShl(hi, 4)) | lo)), acc))
	}
}

// Fast-path decode 8 hex characters at a time into little-endian 32-bit binary chunks.
func xaXao6HexDecU32(s any, i any, lim any, end any, acc any) any {
	if (i > lim) {
		return xaXao6HexDecTail(s, i, end, acc)
	} else {
		b0 := (alWrap(alShl(xaXao6HexNib(alAt(s, i)), 4)) | xaXao6HexNib(alAt(s, alWrap((i + 1)))))
		b1 := (alWrap(alShl(xaXao6HexNib(alAt(s, alWrap((i + 2)))), 4)) | xaXao6HexNib(alAt(s, alWrap((i + 3)))))
		b2 := (alWrap(alShl(xaXao6HexNib(alAt(s, alWrap((i + 4)))), 4)) | xaXao6HexNib(alAt(s, alWrap((i + 5)))))
		b3 := (alWrap(alShl(xaXao6HexNib(alAt(s, alWrap((i + 6)))), 4)) | xaXao6HexNib(alAt(s, alWrap((i + 7)))))
		w := (b0 | (alWrap(alShl(b1, 8)) | (alWrap(alShl(b2, 16)) | alWrap(alShl(b3, 24)))))
		return xaXao6HexDecU32(s, alWrap((i + 8)), lim, end, alCons(bytesU32(w), acc))
	}
}

// Decode an even-length hexadecimal string into a raw byte string.
func xaXao6HexDecode(s any) any {
	n := alLen(s)
	if (n == 0) {
		return ""
	} else {
		return xaXao6HexDecU32(s, 0, alWrap((n - 8)), n, nil)
	}
}

// Lexicographically compare two strings byte-by-byte up to `lim`.
func xaXao6StrCmpLoop(a any, b any, i any, lim any) any {
	if (i >= lim) {
		return 0
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca == cb) {
			return xaXao6StrCmpLoop(a, b, alWrap((i + 1)), lim)
		} else if (ca < cb) {
			return -1
		} else {
			return 1
		}
	}
}

// Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
func xaXao6StrLt(a any, b any) any {
	la := alLen(a)
	lb := alLen(b)
	lim := func() any { if (la < lb) { return la }; return lb }()
	c := xaXao6StrCmpLoop(a, b, 0, lim)
	if (c == 0) {
		return (la < lb)
	} else {
		return (c < 0)
	}
}

// Merge two sorted lists of strings in ascending lexicographical order.
func xaXao6MergeStr(a XaCompStrList, b XaCompStrList, acc XaCompStrList) XaCompStrList {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if alTruthy(xaXao6StrLt(alHead(b), alHead(a))) {
		return xaXao6MergeStr(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaXao6MergeStr(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Perform one bottom-up natural merge-sort pass over sorted string runs.
func xaXao6MergeStrPass(runs []XaCompStrList, acc []XaCompStrList) []XaCompStrList {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaXao6MergeStrPass(
			alTail(alTail(runs)),
			alCons(xaXao6MergeStr(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Partition a string list into ascending runs for bottom-up natural merge sort.
func xaXao6RunsStr(xs XaCompStrList, curRev XaCompStrList, runs []XaCompStrList) []XaCompStrList {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (!(alTruthy(xaXao6StrLt(x, alHead(curRev)))))) {
			return xaXao6RunsStr(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xaXao6RunsStr(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge string runs until a single sorted list remains.
func xaXao6MsortStrRuns(runs []XaCompStrList) XaCompStrList {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaXao6MsortStrRuns(xaXao6MergeStrPass(runs, nil))
	}
}

// Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
func xaXao6SortStrList(xs XaCompStrList) XaCompStrList {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaXao6MsortStrRuns(xaXao6RunsStr(xs, nil, nil))
	}
}

// Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
func xaXao6MergeFx[V any](a XaCompFxAlist[V], b XaCompFxAlist[V], acc XaCompFxAlist[V]) XaCompFxAlist[V] {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(b)) < alHead(alHead(a))) {
		return xaXao6MergeFx(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaXao6MergeFx(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Perform one pairwise merge pass over sorted fixnum-keyed runs.
func xaXao6MergeFxPass[V any](runs []XaCompFxAlist[V], acc []XaCompFxAlist[V]) []XaCompFxAlist[V] {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaXao6MergeFxPass(
			alTail(alTail(runs)),
			alCons(xaXao6MergeFx(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Split a fixnum-keyed pair list into ascending runs for natural merge sort.
func xaXao6RunsFx[V any](xs XaCompFxAlist[V], curRev XaCompFxAlist[V], runs []XaCompFxAlist[V]) []XaCompFxAlist[V] {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (alHead(x) >= alHead(alHead(curRev)))) {
			return xaXao6RunsFx(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xaXao6RunsFx(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Iteratively merge fixnum-keyed runs until one sorted list remains.
func xaXao6MsortFxRuns[V any](runs []XaCompFxAlist[V]) XaCompFxAlist[V] {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaXao6MsortFxRuns(xaXao6MergeFxPass(runs, nil))
	}
}

// Sort relocation pairs ascending by byte offset via natural merge sort.
func xaXao6SortByCarFx[V any](xs XaCompFxAlist[V]) XaCompFxAlist[V] {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaXao6MsortFxRuns(xaXao6RunsFx(xs, nil, nil))
	}
}

// Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
func xaXao6HasStartDef(defs any) any {
	if (defs == nil) {
		return nil
	} else if alEqual(alHead(alHead(defs)), "_start") {
		return true
	} else {
		return xaXao6HasStartDef(alTail(defs))
	}
}

// Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
func xaXao6ObjHasLocalPfx(objId any) any {
	n := alLen(objId)
	return ((n >= 3) &&
		(!(alEqual(objId, "_runtime"))) &&
		(alAt(objId, 0) == 111) &&
		(alAt(objId, alWrap((n - 1))) == 95))
}

// Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
func xaXao6IsPrivateSym(sym any, objId any, hasPfx any, isText any) any {
	return alOr(
		alAnd(hasPfx, func() any { return stringEqAt(sym, 0, objId) }),
		func() any {
			return alAnd(isText, func() any { return stringEqAt(sym, 0, "xbody:") })
		},
	)
}

// Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
func xaXao6SplitDefsLoop(defs any, objId any, hasPfx any, sec any, secLen any, locMap any, gacc any) any {
	if (defs == nil) {
		return alCons(func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(), locMap)
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) ||
			(off > secLen) ||
			(off >= 536870912) ||
			(((sec == 1) || (sec == 2)) && (secLen == 0))) {
			panic(alCat("Object ", alCat(objId, alCat(": def ", alCat(sym, alCat(" offset ", alCat(alStr(off), " out of range")))))))
		} else if alTruthy(xaXao6IsPrivateSym(sym, objId, hasPfx, (sec == 0))) {
			code := (2147483648 | (alWrap(alShl(sec, 29)) | off))
			return xaXao6SplitDefsLoop(alTail(defs), objId, hasPfx, sec, secLen, alPut(locMap, sym, code), gacc)
		} else {
			return xaXao6SplitDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				sec,
				secLen,
				locMap,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
			)
		}
	}
}

// Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
func xaXao6SplitCdataDefsLoop(defs any, objId any, hasPfx any, clen any, locMap any, xcloMap any, gacc any, xacc any) any {
	if (defs == nil) {
		return []any{
			func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(),
			func() any { if (xacc == nil) { return "" }; return bytesConcat(reverse(xacc)) }(),
			locMap,
			xcloMap,
		}
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
			panic(alCat("Object ", alCat(objId, alCat(": CDATA_DEF ", alCat(sym, alCat(" offset ", alCat(alStr(off), " out of range")))))))
		} else if alTruthy(xaXao6IsPrivateSym(sym, objId, hasPfx, nil)) {
			code := (2147483648 | (1610612736 | off))
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				alPut(locMap, sym, code),
				xcloMap,
				gacc,
				xacc,
			)
		} else if ((alLen(sym) >= 5) && alTruthy(stringEqAt(sym, 0, "xclo:"))) {
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				alPut(xcloMap, sym, off),
				gacc,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), xacc))),
			)
		} else {
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				xcloMap,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
				xacc,
			)
		}
	}
}

// Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
func xaXao6A64RelKind(tag any) any {
	if alEqual(tag, "TEXT_REL_A64_CALL26") {
		return 0
	} else if alEqual(tag, "TEXT_REL_A64_JUMP26") {
		return 1
	} else if alEqual(tag, "TEXT_REL_A64_ADR21") {
		return 2
	} else if alEqual(tag, "TEXT_REL_A64_ABS64") {
		return 3
	} else {
		panic(alCat("Unknown AArch64 reloc tag: ", tag))
	}
}

// Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
func xaXao6PackA64Trels(rels any, acc any) any {
	if (rels == nil) {
		return reverse(acc)
	} else {
		r := alHead(rels)
		kind := xaXao6A64RelKind(nth(0, r))
		off := nth(1, r)
		sym := nth(2, r)
		if ((off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
			return xaXao6PackA64Trels(alTail(rels), alCons(alCons((alWrap(alShl(kind, 29)) | off), sym), acc))
		} else {
			panic(alCat("Malformed AArch64 XAO7 text reloc offset: ", alStr(off)))
		}
	}
}

// Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
func xaXao6InternRelsLoop(rels any, locMap any, smap any, srev any, cnt any, out any) any {
	if (rels == nil) {
		return []any{reverse(out), smap, srev, cnt}
	} else {
		r := alHead(rels)
		off := alHead(r)
		sym := alTail(r)
		lv := alGet(locMap, sym)
		if alTruthy(lv) {
			return xaXao6InternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, lv), out))
		} else {
			sv := alGet(smap, sym)
			if alTruthy(sv) {
				return xaXao6InternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, sv), out))
			} else {
				return xaXao6InternRelsLoop(
					alTail(rels),
					locMap,
					alPut(smap, sym, cnt),
					alCons(sym, srev),
					alWrap((cnt + 1)),
					alCons(alCons(off, cnt), out),
				)
			}
		}
	}
}

// Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
func xaXao6PackRelPairsLoop(rps any, acc any) any {
	if (rps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := alHead(rps)
		return xaXao6PackRelPairsLoop(
			alTail(rps),
			alCons(bytesU32(alTail(p)), alCons(bytesU32(alHead(p)), acc)),
		)
	}
}

// Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
func xaXao6PackRelPairs(rps any) any {
	if (rps == nil) {
		return ""
	} else {
		return xaXao6PackRelPairsLoop(xaXao6SortByCarFx(rps), nil)
	}
}

// Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
func xaXao6TagOff29(rps any, acc any) any {
	if (rps == nil) {
		return reverse(acc)
	} else {
		p := alHead(rps)
		return xaXao6TagOff29(alTail(rps), alCons(alCons((alHead(p) & 536870911), p), acc))
	}
}

// Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
func xaXao6UntagRelPairs(tagged any, acc any) any {
	if (tagged == nil) {
		return reverse(acc)
	} else {
		return xaXao6UntagRelPairs(alTail(tagged), alCons(alTail(alHead(tagged)), acc))
	}
}

// Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
func xaXao6PackRelPairsA64(rps any) any {
	if (rps == nil) {
		return ""
	} else {
		return xaXao6PackRelPairsLoop(
			xaXao6UntagRelPairs(xaXao6SortByCarFx(xaXao6TagOff29(rps, nil)), nil),
			nil,
		)
	}
}

// Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
func xaXao6PackSymsLoop(syms any, acc any) any {
	if (syms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alHead(syms)
		return xaXao6PackSymsLoop(alTail(syms), alCons(s, alCons(bytesU32(alLen(s)), acc)))
	}
}

// Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
func xaXao6PackExportsLoop(names any, mod any, locMap any, xcloMap any, acc any) any {
	if (names == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		ar := nth(1, frec)
		clo := xaCloLblOf(fid, fn, mod)
		cstr := xaObjSym("xen_", fid, mod)
		a0 := alCons(fn, alCons(bytesU32(alLen(fn)), acc))
		xoff := alGet(xcloMap, clo)
		a1 := func() any { if alTruthy(xoff) { return alCons(bytesU32(xoff), a0) }; return alCons(clo, alCons(bytesU32(alLen(clo)), alCons(bytesU32(4294967295), a0))) }()
		lv := alGet(locMap, cstr)
		if (alTruthy(lv) && ((alShr(lv, 29) & 3) == 3)) {
			coff := (lv & 536870911)
			return xaXao6PackExportsLoop(
				alTail(names),
				mod,
				locMap,
				xcloMap,
				alCons(bytesU32(ar), alCons(bytesU32(coff), a1)),
			)
		} else {
			return xaXao6PackExportsLoop(
				alTail(names),
				mod,
				locMap,
				xcloMap,
				alCons(bytesU32(ar), alCons(cstr, alCons(bytesU32(alLen(cstr)), alCons(bytesU32(4294967295), a1)))),
			)
		}
	}
}

// Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
func xaXao6PackU64MapLoop(keys XaCompStrList, mp XaCompU64Map, acc XaCompStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		return xaXao6PackU64MapLoop(
			alTail(keys),
			mp,
			alCons(bytesU64(alGet(mp, k)), alCons(k, alCons(bytesU32(alLen(k)), acc))),
		)
	}
}

// Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
func xaXao6PackU64Map(mp XaCompU64Map) string {
	keys := mapKeys(mp)
	if (keys == nil) {
		return ""
	} else {
		return xaXao6PackU64MapLoop(xaXao6SortStrList(keys), mp, nil)
	}
}

// Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
func xaXao6CollectUexp(names any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		uhit := func() any {
			if (utbl == nil) {
				return nil
			} else {
				h1 := xaSbGet(fname, utbl)
				if (h1 == nil) {
					return xaSbGet(stringDowncase(fname), utbl)
				} else {
					return h1
				}
			}
		}()
		if ((uhit == nil) || (alTail(uhit) == nil)) {
			return xaXao6CollectUexp(alTail(names), utbl, acc)
		} else {
			umask := xaXaoPuMask(alHead(alTail(uhit)), 0, 0)
			return xaXao6CollectUexp(
				alTail(names),
				utbl,
				func() any { if (umask > 0) { return alPut(acc, stringDowncase(fname), umask) }; return acc }(),
			)
		}
	}
}

// Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
func xaXao6PairsToMap[V any](pairs XaCompStrAlist[V], mp map[string]V) map[string]V {
	if (pairs == nil) {
		return mp
	} else {
		p := alHead(pairs)
		return xaXao6PairsToMap(alTail(pairs), alPut(mp, stringDowncase(alHead(p)), alTail(p)))
	}
}

// Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
func xaXao6CollectUchk(mod any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return map[any]any{}
	} else {
		return xaXao6PairsToMap(xaXaoCollectCheckedUniq(mapKeys(globs), globs, nil), map[any]any{})
	}
}

// Collect exported functions' required capability bitmasks into a map for `XAO7`.
func xaXao6CollectCexp(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		low := stringDowncase(fname)
		globs := xaCmodXcmglobs(mod)
		xhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", low), globs) }()
		xmask := func() any { if (xhit == nil) { return 0 }; return alTail(xhit) }()
		fchit := xaSbGet(fname, xaCmodFncaps(mod))
		dcaps := func() any { if ((fchit == nil) || (alTail(fchit) == nil)) { return nil }; return alHead(alTail(fchit)) }()
		cmask := (xmask | xaCapsToMask(dcaps))
		return xaXao6CollectCexp(
			alTail(names),
			mod,
			func() any { if (cmask > 0) { return alPut(acc, low, cmask) }; return acc }(),
		)
	}
}

// Collect caller-checked extern capability bitmasks into a map for `XAO7`.
func xaXao6CollectCchk(mod any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return map[any]any{}
	} else {
		return xaXao6PairsToMap(xaXaoCollectCheckedCaps(mapKeys(globs), globs, nil), map[any]any{})
	}
}

// Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
func xaXao6GlobFlagP(mod any, key any) any {
	globs := xaCmodXcmglobs(mod)
	hit := func() any { if (globs == nil) { return nil }; return xaSbGet(key, globs) }()
	return ((!(hit == nil)) && alEqual(alTail(hit), 1))
}

// Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
func xaXao7BuildCdataMap(defs any, mp any) any {
	if (defs == nil) {
		return mp
	} else {
		d := alHead(defs)
		return xaXao7BuildCdataMap(alTail(defs), alPut(mp, alHead(d), alTail(d)))
	}
}

// Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
func xaXao7PackBtblField(sym any, cmap any, clen any, need any, acc any) any {
	off := alGet(cmap, sym)
	if (!(off == nil)) {
		if ((off >= 0) && (alWrap((off + need)) <= clen)) {
			return alCons(bytesU32(off), acc)
		} else {
			panic(alCat("Malformed XAO7 BTBL local .cdata offset: ", sym))
		}
	} else {
		return alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(4294967295), acc)))
	}
}

// Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
func xaXao7PackBtblFuns(names any, mod any, cmap any, clen any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		__th_1 := acc
		__th_2 := xaXao7PackBtblField(clbl, cmap, clen, 16, __th_1)
		__th_3 := xaXao7PackBtblField(elbl, cmap, clen, 1, __th_2)
		return xaXao7PackBtblFuns(alTail(names), mod, cmap, clen, __th_3)
	}
}

// Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
func xaXao7PackBtblLams(items any, mod any, cmap any, clen any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
			if (fid == nil) {
				return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, acc)
			} else {
				elbl := xaObjSym("xen_", fid, mod)
				__th_1 := acc
				__th_2 := xaXao7PackBtblField(clbl, cmap, clen, 16, __th_1)
				__th_3 := xaXao7PackBtblField(elbl, cmap, clen, 1, __th_2)
				return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, __th_3)
			}
		} else {
			return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, acc)
		}
	}
}

// Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
func xaXao7Format(objid any, initsym any, isRt any, tres any, gres any, mres any, cres any, expnames any, mod any, isA64 any, userTextEnd any) any {
	tb := nth(1, tres)
	tdefs := nth(2, tres)
	trels0 := nth(3, tres)
	gb := nth(1, gres)
	gdefs := nth(2, gres)
	mb := nth(1, mres)
	mdefs := nth(2, mres)
	cb := nth(1, cres)
	cdefs := nth(2, cres)
	crels := nth(3, cres)
	rt := alOr(
		isRt,
		func() any {
			return alOr(
				alEqual(objid, "_runtime"),
				func() any {
					return alOr(
						alEqual(objid, "rt"),
						func() any {
							return alOr(alEqual(objid, "runtime"), func() any { return xaXao6HasStartDef(tdefs) })
						},
					)
				},
			)
		},
	)
	hasPfx := alAnd((!alTruthy(rt)), func() any { return xaXao6ObjHasLocalPfx(objid) })
	tdPr := xaXao6SplitDefsLoop(tdefs, objid, hasPfx, 0, alLen(tb), map[any]any{}, nil)
	gdPr := xaXao6SplitDefsLoop(gdefs, objid, hasPfx, 1, alLen(gb), alTail(tdPr), nil)
	mdPr := xaXao6SplitDefsLoop(mdefs, objid, hasPfx, 2, alLen(mb), alTail(gdPr), nil)
	cdRes := xaXao6SplitCdataDefsLoop(cdefs, objid, hasPfx, alLen(cb), alTail(mdPr), map[any]any{}, nil, nil)
	lm4 := nth(2, cdRes)
	xcloMap := nth(3, cdRes)
	trels := func() any { if alTruthy(isA64) { return xaXao6PackA64Trels(trels0, nil) }; return trels0 }()
	ir1 := xaXao6InternRelsLoop(trels, lm4, map[any]any{}, nil, 0, nil)
	ir2 := xaXao6InternRelsLoop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), nil)
	trBin := func() any { if alTruthy(isA64) { return xaXao6PackRelPairsA64(nth(0, ir1)) }; return xaXao6PackRelPairs(nth(0, ir1)) }()
	crBin := xaXao6PackRelPairs(nth(0, ir2))
	srev2 := nth(2, ir2)
	rsBin := func() any { if (srev2 == nil) { return "" }; return xaXao6PackSymsLoop(reverse(srev2), nil) }()
	exBin := func() any { if (expnames == nil) { return "" }; return xaXao6PackExportsLoop(expnames, mod, lm4, xcloMap, nil) }()
	cmap := xaXao7BuildCdataMap(cdefs, map[any]any{})
	btAcc0 := xaXao7PackBtblFuns(xaCmodXcmfunord(mod), mod, cmap, alLen(cb), nil)
	btAcc1 := xaXao7PackBtblLams(xaCmodXcmdata(mod), mod, cmap, alLen(cb), btAcc0)
	btBin := func() any { if (btAcc1 == nil) { return "" }; return bytesConcat(reverse(btAcc1)) }()
	uteU32 := func() any { if (userTextEnd == nil) { return 4294967295 }; return userTextEnd }()
	tdBin := alHead(tdPr)
	gdBin := alHead(gdPr)
	mdBin := alHead(mdPr)
	cdBin := nth(0, cdRes)
	xcBin := nth(1, cdRes)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	ueBin := xaXao6PackU64Map(xaXao6CollectUexp(pubs, xaCmodUtbl(mod), map[any]any{}))
	ucBin := xaXao6PackU64Map(xaXao6CollectUchk(mod))
	ceBin := xaXao6PackU64Map(xaXao6CollectCexp(pubs, mod, map[any]any{}))
	ccBin := xaXao6PackU64Map(xaXao6CollectCchk(mod))
	effEsc := xaXao6GlobFlagP(mod, " ?xe ")
	pureInd := xaXao6GlobFlagP(mod, " ?xi ")
	initS := func() any { if alTruthy(initsym) { return initsym }; return "" }()
	flags := (func() any { if alTruthy(rt) { return 1 }; return 0 }() | (func() any { if alTruthy(initsym) { return 2 }; return 0 }() | (func() any { if alTruthy(effEsc) { return 4 }; return 0 }() | (func() any { if alTruthy(pureInd) { return 8 }; return 0 }() | func() any { if alTruthy(isA64) { return 16 }; return 0 }()))))
	return bytesConcat(
		[]any{
			"XAO7",
			bytesU32(flags),
			bytesU32(alLen(objid)),
			bytesU32(alLen(initS)),
			bytesU32(alLen(tb)),
			bytesU32(alLen(gb)),
			bytesU32(alLen(mb)),
			bytesU32(alLen(cb)),
			bytesU32(alLen(tdBin)),
			bytesU32(alLen(gdBin)),
			bytesU32(alLen(mdBin)),
			bytesU32(alLen(cdBin)),
			bytesU32(alLen(trBin)),
			bytesU32(alLen(crBin)),
			bytesU32(alLen(rsBin)),
			bytesU32(alLen(exBin)),
			bytesU32(alLen(xcBin)),
			bytesU32(alLen(ueBin)),
			bytesU32(alLen(ucBin)),
			bytesU32(alLen(ceBin)),
			bytesU32(alLen(ccBin)),
			bytesU32(alLen(btBin)),
			bytesU32(uteU32),
			objid,
			initS,
			tb,
			gb,
			mb,
			cb,
			tdBin,
			gdBin,
			mdBin,
			cdBin,
			trBin,
			crBin,
			rsBin,
			exBin,
			xcBin,
			ueBin,
			ucBin,
			ceBin,
			ccBin,
			btBin,
		},
	)
}

// Compile one x86-64 incremental module with externs and cross-module interface items into either `XAO1` text or `XAO7` binary.
// !caps: (!jit !io !try)
func xaCompileXaoCoreFmt(forms0 any, objid any, extalist any, forcehooks any, ifitems any, xao7P any) any {
	ifm := xaXifPickItemMetas(ifitems, nil)
	mforms := xaExpandProgramIf(forms0, ifm)
	_pchk := xaCheckPureSyntax(mforms)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0b := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod0 := xaCmodUpd(mod0b, _objpfx, objid)
	mod0e := xaXaoSeedExterns(extalist, mod0)
	mod1a := xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e)
	mod1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) == nil)) { return mod1a }; return xaXaoSeedExterns([]any{alCons("xa-std-proper-list-p", 1)}, mod1a) }()
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil))
	mod1s0 := xaShakeMod(mod1u, nil)
	mod1s := func() any { if alEq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u)) { return mod1s0 }; return xaCheckFnCapsMod(mod1s0, nil) }()
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	inltbl := xaBuildInlineTblMod(mod1ty, nil)
	mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
	mod2 := xaCompileDefunsLoop(xaCmodXcmfunord(mod1b), mod1b)
	mod3 := xaCompileLambdasLoop(mod2)
	btEndLbl := alCat(objid, "xbt_end")
	mod3b := xaEmit(mod3, label(btEndLbl))
	mod4 := xaXaoOptHooks(mod3b, forcehooks)
	initlbl := alCat("xa_init_", objid)
	mod5 := xaCompileInitProgramAs(initlbl, mod4)
	optcode := xaPeepholeForMod(reverse(xaCmodXcmcode(mod5)), mod5)
	tres0 := func() any { if alTruthy(xao7P) { return xaXaoEncTextBin(optcode) }; return xaXaoEncText(optcode) }()
	utePr := xaXaoExtractUserTextEnd(nth(2, tres0), btEndLbl, nil)
	userTextEnd := alHead(utePr)
	tres := []any{nth(0, tres0), nth(1, tres0), alTail(utePr), nth(3, tres0)}
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3)
	gres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(g4)) }; return xaXaoEncData(reverse(g4)) }()
	m1 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, nil)
	mres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(m1)) }; return xaXaoEncData(reverse(m1)) }()
	c1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, nil)
	c2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1)
	c3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2)
	c4 := xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3)
	c5 := xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4)
	cres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(c5)) }; return xaXaoEncData(reverse(c5)) }()
	expnames := xaExportNamesFor(mod5)
	if alTruthy(xao7P) {
		return xaXao7Format(objid, initlbl, nil, tres, gres, mres, cres, expnames, mod5, nil, userTextEnd)
	} else {
		return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd)
	}
}

// Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
func xaXaoStdConflict(std any, defs any) any {
	if (std == nil) {
		return nil
	} else {
		f := alHead(std)
		if (pairp(f) && pairp(alTail(f)) && symbolp(nth(1, f))) {
			nm := stringDowncase(alStr(nth(1, f)))
			if (alTruthy(xaPrepStdNameP(nm)) && alTruthy(xaSbHasP(nm, defs))) {
				return nm
			} else {
				return xaXaoStdConflict(alTail(std), defs)
			}
		} else {
			return xaXaoStdConflict(alTail(std), defs)
		}
	}
}

// Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
// self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
func xaXaoChkReservedDefs(forms any) any {
	if (xaXaoHasXaDefP(forms) == nil) {
		return true
	} else {
		defs := xaPrepUserStdDefs(forms, nil)
		std := xaStdEmbeddedForms()
		pdef := xaPrepFirstPrivateDef(forms, xaPrepStdPrivateNames(std, nil))
		conflict := func() any { if (defs == nil) { return nil }; return xaXaoStdConflict(std, defs) }()
		if alTruthy(pdef) {
			panic(alCat("Reserved internal name: ", pdef))
		} else if (alTruthy(conflict) && alTruthy(xaPrepStdMissing(std, defs))) {
			panic(alCat("Reserved internal name: ", conflict))
		} else {
			return true
		}
	}
}

// Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
func xaXaoHasXaDefP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		nm := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f)))))) {
				return xaDefHdrName(nth(1, f))
			} else {
				return nil
			}
		}()
		ns := func() any { if (nm == nil) { return "" }; return stringDowncase(alStr(nm)) }()
		if ((alLen(ns) >= 3) && alEqual(alSub(ns, 0, 3), "xa-")) {
			return true
		} else {
			return xaXaoHasXaDefP(alTail(forms))
		}
	}
}

// Compile one x86-64 module into text-format `XAO1` object representation.
// !caps: (!jit !io !try)
func xaCompileXaoCore(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoCoreFmt(forms0, objid, extalist, forcehooks, ifitems, nil)
}

// Compile one x86-64 module into compact binary `XAO7` object representation.
// !caps: (!jit !io !try)
func xaCompileXao7Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoCoreFmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

// Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO1` text object.
func xaCompileRtXao() any {
	rtcode := reverse(xaRtEmitAllCodeOnto(nil))
	rtdata := reverse(xaRtEmitAllDataOnto(nil))
	tres := xaXaoEncText(rtcode)
	gres := []any{0, "", nil, nil}
	mres := []any{0, "", nil, nil}
	cres := xaXaoEncData(rtdata)
	return xaXaoFormat("_runtime", "NONE", tres, gres, mres, cres, nil, xaCmodNew(), 0)
}

// Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO7` binary object.
func xaCompileRtXao7() any {
	rtcode := reverse(xaRtEmitAllCodeOnto(nil))
	rtdata := reverse(xaRtEmitAllDataOnto(nil))
	tres := xaXaoEncTextBin(rtcode)
	gres := []any{0, "", nil, nil}
	mres := []any{0, "", nil, nil}
	cres := xaXaoEncDataBin(rtdata)
	return xaXao7Format("_runtime", nil, true, tres, gres, mres, cres, nil, xaCmodNew(), nil, 0)
}

// Compile the embedded standard library into a linkable `std_` `XAO1` text object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXao() any {
	return xaCompileXaoCore(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Compile the embedded standard library into a linkable `std_` `XAO7` binary object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXao7() any {
	return xaCompileXao7Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
func xaXaoChkExtalist(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		panic("Malformed XAO externs list")
	} else {
		e := alHead(xs)
		if (!pairp(e)) {
			panic("Malformed XAO externs entry")
		} else {
			k := alHead(e)
			v := alTail(e)
			kok := ((symbolp(k) && (!(k == nil))) || stringp(k))
			vok := func() any {
				if numberp(v) {
					return true
				} else if (pairp(v) && numberp(alHead(v))) {
					r := alTail(v)
					return (numberp(r) || (pairp(r) && numberp(alHead(r)) && numberp(alTail(r))))
				} else {
					return nil
				}
			}()
			if (alTruthy(kok) && alTruthy(vok)) {
				return xaXaoChkExtalist(alTail(xs))
			} else {
				panic("Malformed XAO externs entry")
			}
		}
	}
}

// Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
func xaXaoChkIfitems(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		panic("Malformed XAO interface items")
	} else {
		it := alHead(xs)
		if alTruthy(xaXifItemKindP(it, "xif-meta")) {
			if (pairp(alTail(it)) &&
				(alTail(alTail(it)) == nil) &&
				alTruthy(func() any {
					m := nth(1, it)
					return alAnd(
						pairp(m),
						func() any {
							return alAnd(
								symbolp(alHead(m)),
								func() any {
									return func() any {
										mh := stringDowncase(alStr(alHead(m)))
										return alOr(
											alEqual(mh, "__xa_struct_meta"),
											func() any {
												return alOr(
													alEqual(mh, "__xa_data_meta"),
													func() any {
														return alAnd(alEqual(mh, "__xa_type_meta"), func() any { return xaTaValidMetaP(m) })
													},
												)
											},
										)
									}()
								},
							)
						},
					)
				}())) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface meta item")
			}
		} else if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			if (pairp(alTail(it)) &&
				pairp(alTail(alTail(it))) &&
				pairp(alTail(alTail(alTail(it)))) &&
				(alTail(alTail(alTail(alTail(it)))) == nil) &&
				stringp(nth(1, it)) &&
				numberp(nth(2, it)) &&
				alTruthy(func() any {
					st := nth(3, it)
					return alAnd(
						pairp(st),
						func() any {
							return alAnd(
								symbolp(alHead(st)),
								func() any {
									return alAnd(
										func() any {
											sh := stringDowncase(alStr(alHead(st)))
											return (alEqual(sh, "def") || alEqual(sh, "defun"))
										}(),
										func() any {
											return alAnd(
												pairp(alTail(st)),
												func() any {
													return alAnd(
														pairp(alTail(alTail(st))),
														func() any {
															return func() any {
																hdn := xaDefHdrName(nth(1, st))
																return (symbolp(hdn) && alEqual(stringDowncase(alStr(hdn)), stringDowncase(nth(1, it))))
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
				}())) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface sig item")
			}
		} else if alTruthy(xaXifItemKindP(it, "xif-ustd")) {
			if (pairp(alTail(it)) &&
				(alTail(alTail(it)) == nil) &&
				stringp(nth(1, it)) &&
				(alLen(nth(1, it)) > 0)) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface ustd item")
			}
		} else {
			panic("Unknown XAO interface item")
		}
	}
}

// Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
func xaXaoUnpackExtforms(extforms any) any {
	if (extforms == nil) {
		return alCons(nil, nil)
	} else if (!pairp(extforms)) {
		panic("Malformed XAO extforms")
	} else if (alTail(extforms) == nil) {
		_ok := xaXaoChkExtalist(alHead(extforms))
		return alCons(alHead(extforms), nil)
	} else if (pairp(alTail(extforms)) && (alTail(alTail(extforms)) == nil)) {
		_ok1 := xaXaoChkExtalist(alHead(extforms))
		_ok2 := xaXaoChkIfitems(alHead(alTail(extforms)))
		return alCons(alHead(extforms), alHead(alTail(extforms)))
	} else {
		panic("Malformed XAO extforms: unexpected trailing forms")
	}
}

// Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO1` text object.
// !caps: (!jit !io !try)
func xaCompileXao(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoCore(forms, objid, alHead(u), nil, alTail(u))
}

// Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO7` binary object.
// !caps: (!jit !io !try)
func xaCompileXao7(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXao7Core(forms, objid, alHead(u), nil, alTail(u))
}

// Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
func xaXaoFmtRelsA64(rels any, acc any) any {
	if (rels == nil) {
		return acc
	} else {
		r := alHead(rels)
		ln := xaCat5(nth(0, r), " ", alStr(nth(1, r)), " ", alCat(xaXaoEsc(nth(2, r)), "\n"))
		return xaXaoFmtRelsA64(alTail(rels), alCons(ln, acc))
	}
}

// Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
func xaXaoFormatA64(objid any, initsym any, tres any, gres any, mres any, cres any, expnames any, mod any, userTextEnd any) any {
	a0 := alCons(xaCat3("XAO1 ", objid, "\n"), nil)
	a0a := alCons("ARCH aarch64\n", a0)
	a1 := alCons(xaCat3("INIT ", initsym, "\n"), a0a)
	a2 := alCons(xaCat3("TEXT_LEN ", alStr(alHead(tres)), "\n"), a1)
	a3 := alCons(xaCat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
	a4 := xaXaoFmtDefs("TEXT_DEF", nth(2, tres), a3)
	a5 := xaXaoFmtRelsA64(nth(3, tres), a4)
	a6 := alCons(xaCat3("GDATA_LEN ", alStr(alHead(gres)), "\n"), a5)
	a7 := alCons(xaCat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
	a8 := xaXaoFmtDefs("GDATA_DEF", nth(2, gres), a7)
	a8b := alCons(xaCat3("MDATA_LEN ", alStr(alHead(mres)), "\n"), a8)
	a8c := alCons(xaCat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
	a8d := xaXaoFmtDefs("MDATA_DEF", nth(2, mres), a8c)
	a9 := alCons(xaCat3("CDATA_LEN ", alStr(alHead(cres)), "\n"), a8d)
	a10 := alCons(xaCat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
	a11 := xaXaoFmtDefs("CDATA_DEF", nth(2, cres), a10)
	a12 := xaXaoFmtRels("CDATA_REL64", nth(3, cres), a11)
	a13 := xaXaoFmtExports(expnames, mod, a12)
	a13b := xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13)
	a13c := xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b)
	a13d := xaXaoFmtUserTextEnd(userTextEnd, a13c)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	__th_1 := a13d
	__th_2 := xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1)
	__th_3 := xaXaoFmtUniqChecked(mod, __th_2)
	__th_4 := xaXaoFmtCapExports(pubs, mod, __th_3)
	__th_5 := xaXaoFmtCapChecked(mod, __th_4)
	__th_6 := xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
	__th_7 := xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
	__th_8 := alCons("END\n", __th_7)
	return xaJoinRev(__th_8)
}

// Extract non-scalar return counts from sibling `xif-sig` interface stubs so AArch64 AIR lowering knows extern MV arities.
func xaXaoA64MvRetMap(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			nm := stringDowncase(nth(1, it))
			stub := nth(3, it)
			sig := xaSplitDefunSig(alTail(alTail(alTail(stub))))
			rawret := func() any { if alTruthy(alHead(sig)) { return nth(1, sig) }; return nil }()
			rc := func() any { if alTruthy(alHead(sig)) { return xaAirLRetCountFromType(rawret) }; return 1 }()
			sname := func() any { if (pairp(alTail(stub)) && symbolp(nth(1, stub))) { return stringDowncase(alStr(nth(1, stub))) }; return nm }()
			acc1 := func() any { if (!(alEqual(rc, 1))) { return xaSbPut(nm, rc, acc) }; return acc }()
			acc2 := func() any { if ((!(alEqual(rc, 1))) && (!(alEqual(sname, nm)))) { return xaSbPut(sname, rc, acc1) }; return acc1 }()
			return xaXaoA64MvRetMap(alTail(items), acc2)
		} else {
			return xaXaoA64MvRetMap(alTail(items), acc)
		}
	}
}

// Build the extern `(arity retcnt capmask)` signature table consumed by AArch64 AIR lowering.
func xaXaoA64ExtSigsLoop(extlist any, localSet any, mvRetMap any, acc any) any {
	if (extlist == nil) {
		return acc
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		rest := func() any { if pairp(raw) { return alTail(raw) }; return 0 }()
		cmask0 := func() any { if pairp(rest) { return alTail(rest) }; return 0 }()
		cmask := func() any { if numberp(cmask0) { return cmask0 }; return 0 }()
		nm := xaXaoExtName(sym)
		if (!(xaSbGet(nm, localSet) == nil)) {
			return xaXaoA64ExtSigsLoop(alTail(extlist), localSet, mvRetMap, acc)
		} else {
			mvh := xaSbGet(nm, mvRetMap)
			rc := func() any { if (mvh == nil) { return 1 }; return alTail(mvh) }()
			return xaXaoA64ExtSigsLoop(alTail(extlist), localSet, mvRetMap, xaSbPut(nm, []any{ar, rc, cmask}, acc))
		}
	}
}

// Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
func xaXaoA64ExtLblsLoop(extlist any, localSet any, acc any) any {
	if (extlist == nil) {
		return acc
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		nm := xaXaoExtName(sym)
		if (!(xaSbGet(nm, localSet) == nil)) {
			return xaXaoA64ExtLblsLoop(alTail(extlist), localSet, acc)
		} else {
			return xaXaoA64ExtLblsLoop(
				alTail(extlist),
				localSet,
				xaSbPut(nm, []any{alCat("xfn:", nm), alCat("xclo:", nm), ar}, acc),
			)
		}
	}
}

// Overlay local module function labels on top of the extern label map so local definitions shadow externs.
func xaXaoA64OverlayMap[Tk any, Tv any](keys []Tk, src map[Tk]Tv, dst map[Tk]Tv) map[Tk]Tv {
	if (keys == nil) {
		return dst
	} else {
		k := alHead(keys)
		h := xaSbGet(k, src)
		return xaXaoA64OverlayMap(
			alTail(keys),
			src,
			func() any { if (h == nil) { return dst }; return xaSbPut(k, alTail(h), dst) }(),
		)
	}
}

// Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
func xaXaoOptHooksA64(localSet any, force any) any {
	if (!(alTruthy(force) || (!(xaSbGet("xa-std-parse-lisp", localSet) == nil)))) {
		return nil
	} else {
		return []any{
			[]any{alSym("lbl"), "xfn___xa_parse_lisp"},
			[]any{alSym("b"), "xfn:xa-std-parse-lisp"},
			[]any{alSym("lbl"), "xfn___xa_format_sexp"},
			[]any{alSym("b"), "xfn:xa-std-format-sexp"},
			[]any{alSym("lbl"), "xfn___xa_format_program"},
			[]any{alSym("b"), "xfn:xa-std-format-program"},
			[]any{alSym("lbl"), "xfn___xa_sort_keys"},
			[]any{alSym("b"), "xfn:xa-std-sort-keys"},
			[]any{alSym("lbl"), "xfn___xa_f64_parse"},
			[]any{alSym("b"), "xfn:xa-std-f64-parse"},
		}
	}
}

// Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXaoA64CoreFmt(forms0 any, objid any, extalist any, forcehooks any, ifitems any, xao7P any) any {
	ifm := xaXifPickItemMetas(ifitems, nil)
	mforms := xaExpandProgramIf(forms0, ifm)
	_pchk := xaCheckPureSyntax(mforms)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0b := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod0 := xaCmodUpd(mod0b, _objpfx, objid)
	mod0e := xaXaoSeedExterns(extalist, mod0)
	mod1a := xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e)
	mod1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) == nil)) { return mod1a }; return xaXaoSeedExterns([]any{alCons("xa-std-proper-list-p", 1)}, mod1a) }()
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil))
	mod1s0 := xaShakeMod(mod1u, nil)
	mod1s := func() any { if alEq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u)) { return mod1s0 }; return xaCheckFnCapsMod(mod1s0, nil) }()
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	localSet := xaBuildNameSet(xaCmodXcmfunord(mod1ty), nil)
	extalist1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", localSet) == nil)) { return extalist }; return alCons(alCons("xa-std-proper-list-p", 1), extalist) }()
	mvRetMap := xaXaoA64MvRetMap(ifitems, map[any]any{})
	extSigs := xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, map[any]any{})
	fnLblMapExt := xaXaoA64ExtLblsLoop(extalist1, localSet, map[any]any{})
	topFn := xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, alCat("xa_top_", objid), 0)
	lr := xaAirLLowerModCmodOpts(mod1ty, topFn, []any{alCat("xao_", objid), true, extSigs})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMapLoc := xaAirBuildFnLblMap(mod1ty, topFn)
	fnLblMap0 := xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt)
	fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0)
	lamDacc := xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(mod1ty), xaCmodXcmdata(mod1ty))
	cmod0b := xaBeA64CmodSetData(mod1ty, lamDacc)
	dataMap := xaBeA64BuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	uRes := xaBeA64CompileModLoopOpts(alHead(fSp), fnLblMap, dataMap, cmod0b, nil, nil, nil)
	uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
	uIrs := nth(0, uPl)
	cmod0c1 := xaBeA64CmodResetCode(nth(1, uPl))
	tRes := func() any { if (alTail(fSp) == nil) { return xaAirOk([]any{nil, cmod0c1}) }; return xaBeA64CompileModLoopOpts(alTail(fSp), fnLblMap, dataMap, cmod0c1, nil, nil, nil) }()
	tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
	tIrs := nth(0, tPl)
	cmod0c := xaBeA64CmodResetCode(nth(1, tPl))
	hookIr := xaXaoOptHooksA64(localSet, forcehooks)
	initlbl := alCat("xa_init_", objid)
	ipr := xaBeA64InitProgramIrAs(initlbl, true, cmod0c, topFn, fnLblMap)
	mod5 := alHead(ipr)
	initIr := alTail(ipr)
	btEndLbl := alCat(objid, "xbt_end")
	codeForms := reverse(
		xaRevPrepend(
			initIr,
			xaRevPrepend(
				hookIr,
				xaBeA64FlattenIrs(tIrs, alCons([]any{alSym("lbl"), btEndLbl}, xaBeA64FlattenIrs(uIrs, nil))),
			),
		),
	)
	tres0 := func() any { if alTruthy(xao7P) { return xaBeA64EncTextXaoBin(codeForms) }; return xaBeA64EncTextXao(codeForms) }()
	utePr := xaXaoExtractUserTextEnd(nth(2, tres0), btEndLbl, nil)
	userTextEnd := alHead(utePr)
	tres := []any{nth(0, tres0), nth(1, tres0), alTail(utePr), nth(3, tres0)}
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3)
	ga := xaBeA64X86dataToA64Loop(reverse(g4), nil)
	gres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ga) }; return xaBeA64EncDataXao(ga) }()
	m1 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, nil)
	ma := xaBeA64X86dataToA64Loop(reverse(m1), nil)
	mres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ma) }; return xaBeA64EncDataXao(ma) }()
	c1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, nil)
	c2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1)
	c3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2)
	c4 := xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3)
	c5 := xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4)
	ca := xaBeA64X86dataToA64Loop(reverse(c5), nil)
	cres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ca) }; return xaBeA64EncDataXao(ca) }()
	expnames := xaExportNamesFor(mod5)
	if alTruthy(xao7P) {
		return xaXao7Format(objid, initlbl, nil, tres, gres, mres, cres, expnames, mod5, true, userTextEnd)
	} else {
		return xaXaoFormatA64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd)
	}
}

// Compile one AArch64 module into `XAO1` text format.
// !caps: (!jit !io !try)
func xaCompileXaoA64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, nil)
}

// Compile one AArch64 module into `XAO7` binary format.
// !caps: (!jit !io !try)
func xaCompileXao7A64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

// Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
func xaCompileRtXaoA64Fmt(xao7P any) any {
	rtPr := xaAirRtFullModAndLblMap("aarch64")
	rtMod := alHead(rtPr)
	rtFnLblMap := alTail(rtPr)
	cmod0 := xaCmodUpd(xaCmodNew(), _objpfx, "_rt_")
	rtRes := xaBeA64CompileModParOpts(rtMod, rtFnLblMap, cmod0, nil, true, nil, nil)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtIrs := nth(0, rtPl)
	cmod1 := xaBeA64CmodResetCode(nth(1, rtPl))
	rtCode := reverse(xaBeA64FlattenIrs(rtIrs, xaRevPrepend(xaBeA64TrampolineIr(), nil)))
	bcloRefs := mapKeys(xaAirRtBcloTable())
	extraC := xaBeA64X86dataToA64Loop(
		reverse(
			xaRevPrepend(
				reverse(xaCmodXcmdata(cmod1)),
				xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod1)), cmod1, nil),
			),
		),
		nil,
	)
	rtData0 := xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, nil), extraC)
	defLbls := func() any {
		__th_1 := xaSbPut("xa_bss_base", true, map[any]any{})
		__th_2 := xaBeA64CollectLblsInto(rtCode, __th_1)
		return xaBeA64CollectLblsInto(rtData0, __th_2)
	}()
	jitSyms := xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
	rtData := xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), extraC)
	tres := func() any { if alTruthy(xao7P) { return xaBeA64EncTextXaoBin(rtCode) }; return xaBeA64EncTextXao(rtCode) }()
	gres := []any{0, "", nil, nil}
	mres := []any{0, "", nil, nil}
	cres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(rtData) }; return xaBeA64EncDataXao(rtData) }()
	if alTruthy(xao7P) {
		return xaXao7Format("_runtime", nil, true, tres, gres, mres, cres, nil, xaCmodNew(), true, 0)
	} else {
		return xaXaoFormatA64("_runtime", "NONE", tres, gres, mres, cres, nil, xaCmodNew(), 0)
	}
}

// Compile the AArch64 runtime into `XAO1` text format.
func xaCompileRtXaoA64() any {
	return xaCompileRtXaoA64Fmt(nil)
}

// Compile the AArch64 runtime into `XAO7` binary format.
func xaCompileRtXao7A64() any {
	return xaCompileRtXaoA64Fmt(true)
}

// Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
// !caps: (!jit !io !try)
func xaCompileStdlibXaoA64() any {
	return xaCompileXaoA64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
// !caps: (!jit !io !try)
func xaCompileStdlibXao7A64() any {
	return xaCompileXao7A64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
// !caps: (!jit !io !try)
func xaCompileXaoA64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoA64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
// !caps: (!jit !io !try)
func xaCompileXao7A64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXao7A64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
// when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
func xaXaoOptHooksAirX64(localSet any, force any) any {
	if (!(alTruthy(force) || (!(xaSbGet("xa-std-parse-lisp", localSet) == nil)))) {
		return nil
	} else {
		return reverse(
			xaAsm(
				nil,
				label("xfn___xa_parse_lisp"),
				jmp("xfn:xa-std-parse-lisp"),
				label("xfn___xa_format_sexp"),
				jmp("xfn:xa-std-format-sexp"),
				label("xfn___xa_format_program"),
				jmp("xfn:xa-std-format-program"),
				label("xfn___xa_sort_keys"),
				jmp("xfn:xa-std-sort-keys"),
				label("xfn___xa_f64_parse"),
				jmp("xfn:xa-std-f64-parse"),
			),
		)
	}
}

// Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
func xaAirXaoX64FlattenIrs(irs any, mod any, acc any) any {
	if (irs == nil) {
		return acc
	} else {
		opt := xaPeepholeForMod(alHead(irs), mod)
		return xaAirXaoX64FlattenIrs(alTail(irs), mod, xaRevPrepend(opt, acc))
	}
}

// Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
// accumulator, using M4b's buffer-based quote emitter so AIR XAO7 init never reaches the legacy code generator.
func xaAirXaoX64QuotesBuf(wquos any, qenv any, acc any) any {
	if (wquos == nil) {
		return acc
	} else {
		ent := alTail(alHead(wquos))
		qlbl := xaInitQenvLbl("xq_", alHead(ent), alAt(qenv, 3))
		a1 := xaInitEmitQvalBuf(alTail(ent), 0, qenv, acc)
		return xaAirXaoX64QuotesBuf(alTail(wquos), qenv, xaAsm(a1, movRipr(qlbl, 0)))
	}
}

// Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
// a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
// the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
// any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
// 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
func xaAirXaoX64InitIrAs(initlbl any, allowskip any, cmod any, topFn any, fnLblMap any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	pi := xaInitPreinternQuotes(reverse(xaCmodXcmquos(qmod0)), 0, 0, 0, nil, qmod0)
	smod2 := nth(3, pi)
	objpfx := xaCmodXcmobjpfx(smod2)
	qenv := []any{xaCmodXcmsyms(smod2), xaCmodXcmstrs(smod2), xaCmodXcmbigs(smod2), objpfx}
	nslots0 := (3 + nth(0, pi))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	buf := xaAsm(nil, label(initlbl))
	buf_2 := xaRtProWith(nslots, 0, buf)
	buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2)
	buf_4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3)
	buf_5 := xaAirXaoX64QuotesBuf(nth(2, pi), qenv, buf_4)
	hasTop := alOr((!(xaCmodXcmtops(smod2) == nil)), func() any { return xaSbHasP(topFn, fnLblMap) })
	topcode := func() any { if alTruthy(hasTop) { return xaAsm(nil, call(xaBeX64FnLbl(topFn, fnLblMap))) }; return nil }()
	splitP := alAnd(allowskip, func() any { return (xaCmodSandboxP(smod2) == nil) })
	tpr := func() any {
		if (!alTruthy(splitP)) {
			return xaEmitInitTopcode(topcode, allowskip, smod2, buf_5)
		} else if (topcode == nil) {
			return alCons(buf_5, smod2)
		} else {
			return xaEmitInitTopcode(
				topcode,
				true,
				smod2,
				xaRtProWith(nslots, 0, xaAsm(xaRtEpiOnto(buf_5), label(alCat("xa_top_", objpfx)))),
			)
		}
	}()
	smod2b := alTail(tpr)
	buf_6 := xaRtEpiOnto(alHead(tpr))
	opt := xaPeepholeForMod(reverse(buf_6), smod2b)
	smod3 := xaCmodUpd(smod2b, _code, nil)
	return alCons(smod3, opt)
}

// Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
// the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
func xaAirXaoX64ParChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	m0 := xaCmodUpd(
		cmod,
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
	return xaBeX64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, nil, nil, nil)
}

// Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
// symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
func xaAirXaoX64ParMerge(resVec any, idx any, nchunks any, cmod any, newId any, irsRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(irsRev),
				xaCmodUpd(
					cmod,
					_code,
					nil,
					_cold,
					nil,
					_id,
					newId,
					_syms,
					syms,
					_symord,
					symord,
					_strs,
					strs,
					_strord,
					strord,
					_bigs,
					bigs,
					_bigord,
					bigord,
					_quos,
					quos,
					_data,
					data,
				),
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			cirs := nth(0, pl)
			cm := nth(1, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			return xaAirXaoX64ParMerge(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				cmod,
				newId,
				xaRevPrepend(cirs, irsRev),
				xaParMergeInternMap(csymord, syms),
				xaAppendFast(csymord, symord),
				xaParMergeInternMap(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaParMergeInternMap(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(xaCmodXcmquos(cm), quos),
				xaAppendFast(xaCmodXcmdata(cm), data),
			)
		}
	}
}

// Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
// else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
func xaAirXaoX64CompilePar(funcs any, modData any, fnLblMap any, dataMap any, cmod any) any {
	nfuncs := xaListLen(funcs)
	if (nfuncs < 32) {
		return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, nil, nil, nil)
	} else {
		cmodp := func() any { if (modData == nil) { return cmod }; return xaAirPreinternDataLoop(modData, cmod) }()
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksLoop(
			funcs,
			0,
			nworkers,
			q,
			r,
			id0,
			10000000,
			cmodp,
			fnLblMap,
			dataMap,
			nil,
			nil,
			nil,
		)
		resVec := pmapVec(xaAirXaoX64ParChunk, tasks)
		newId := (id0 + ((nworkers + 1) * 10000000))
		return xaAirXaoX64ParMerge(
			resVec,
			0,
			nworkers,
			cmodp,
			newId,
			nil,
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
		)
	}
}

// Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
// x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64CoreFmt(forms0 any, objid any, extalist any, forcehooks any, ifitems any, xao7P any) any {
	ifm := xaXifPickItemMetas(ifitems, nil)
	mforms := xaExpandProgramIf(forms0, ifm)
	_pchk := xaCheckPureSyntax(mforms)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0b := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod0 := xaCmodUpd(mod0b, _objpfx, objid)
	mod0e := xaXaoSeedExterns(extalist, mod0)
	mod1a := xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e)
	mod1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) == nil)) { return mod1a }; return xaXaoSeedExterns([]any{alCons("xa-std-proper-list-p", 1)}, mod1a) }()
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil))
	mod1s0 := xaShakeMod(mod1u, nil)
	mod1s := func() any { if alEq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u)) { return mod1s0 }; return xaCheckFnCapsMod(mod1s0, nil) }()
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	localSet := xaBuildNameSet(xaCmodXcmfunord(mod1ty), nil)
	extalist1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", localSet) == nil)) { return extalist }; return alCons(alCons("xa-std-proper-list-p", 1), extalist) }()
	mvRetMap := xaXaoA64MvRetMap(ifitems, map[any]any{})
	extSigs := xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, map[any]any{})
	fnLblMapExt := xaXaoA64ExtLblsLoop(extalist1, localSet, map[any]any{})
	topFn := xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, alCat("xa_top_", objid), 0)
	lr := xaAirLLowerModCmodOpts(mod1ty, topFn, []any{alCat("xao_", objid), true, extSigs})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMapLoc := xaAirBuildFnLblMap(mod1ty, topFn)
	fnLblMap0 := xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt)
	fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, mod1ty)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	uRes := xaAirXaoX64CompilePar(alHead(fSp), modData, fnLblMap, dataMap, cmod0b)
	uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
	uIrs := nth(0, uPl)
	cmod0c1 := xaCmodUpd(nth(1, uPl), _code, nil)
	tRes := func() any { if (alTail(fSp) == nil) { return xaAirOk([]any{nil, cmod0c1}) }; return xaAirXaoX64CompilePar(alTail(fSp), modData, fnLblMap, dataMap, cmod0c1) }()
	tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
	tIrs := nth(0, tPl)
	cmod0c := xaCmodUpd(nth(1, tPl), _code, nil)
	hookIr := xaXaoOptHooksAirX64(localSet, forcehooks)
	initlbl := alCat("xa_init_", objid)
	ipr := xaAirXaoX64InitIrAs(initlbl, true, cmod0c, topFn, fnLblMap)
	mod5 := alHead(ipr)
	initIr := alTail(ipr)
	btEndLbl := alCat(objid, "xbt_end")
	codeForms := reverse(
		xaRevPrepend(
			initIr,
			xaRevPrepend(
				hookIr,
				xaAirXaoX64FlattenIrs(
					tIrs,
					mod5,
					xaAsm(xaAirXaoX64FlattenIrs(uIrs, mod5, nil), label(btEndLbl)),
				),
			),
		),
	)
	tres0 := func() any { if alTruthy(xao7P) { return xaXaoEncTextBin(codeForms) }; return xaXaoEncText(codeForms) }()
	utePr := xaXaoExtractUserTextEnd(nth(2, tres0), btEndLbl, nil)
	userTextEnd := alHead(utePr)
	tres := []any{nth(0, tres0), nth(1, tres0), alTail(utePr), nth(3, tres0)}
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3)
	gres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(g4)) }; return xaXaoEncData(reverse(g4)) }()
	m1 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, nil)
	mres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(m1)) }; return xaXaoEncData(reverse(m1)) }()
	c1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, nil)
	c2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1)
	c3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2)
	c4 := xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3)
	c5 := xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4)
	cres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(c5)) }; return xaXaoEncData(reverse(c5)) }()
	expnames := xaExportNamesFor(mod5)
	if alTruthy(xao7P) {
		return xaXao7Format(objid, initlbl, nil, tres, gres, mres, cres, expnames, mod5, nil, userTextEnd)
	} else {
		return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd)
	}
}

// Compile one x86-64 AIR module into text-format `XAO1`.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, nil)
}

// Compile one x86-64 AIR module into binary `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXao7AirX64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

// Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
// a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
func xaCompileRtXaoAirX64Fmt(xao7P any) any {
	rtPr := xaAirRtFullModAndLblMap("x86-64")
	rtMod := alHead(rtPr)
	rtFnLblMap := alTail(rtPr)
	cmod0 := xaCmodUpd(xaCmodNew(), _objpfx, "_rt_")
	rtDm := xaBeX64BuildDataMapLoop(xaAirModData(rtMod), map[any]any{})
	rtRes := xaAirXaoX64CompilePar(xaAirModFuncs(rtMod), xaAirModData(rtMod), rtFnLblMap, rtDm, cmod0)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtIrs := nth(0, rtPl)
	cmod1 := xaCmodUpd(nth(1, rtPl), _code, nil)
	needInit := ((!(xaCmodXcmquos(cmod1) == nil)) ||
		(!(xaCmodXcmsymord(cmod1) == nil)) ||
		(!(xaCmodXcmbigord(cmod1) == nil)))
	ipr := func() any { if alTruthy(needInit) { return xaAirXaoX64InitIrAs("xa_init__rt_", nil, cmod1, "", map[any]any{}) }; return alCons(cmod1, nil) }()
	cmod2 := alHead(ipr)
	initIr := alTail(ipr)
	trampCode := xaAppendFast(xaAirM4bTrampolineIr(), xaAirM4bJitCompatIr())
	rtCode0 := xaAirXaoX64FlattenIrs(rtIrs, cmod2, xaRevPrepend(trampCode, nil))
	rtCode := reverse(func() any { if alTruthy(needInit) { return xaRevPrepend(initIr, rtCode0) }; return rtCode0 }())
	bcloRefs := mapKeys(xaAirRtBcloTable())
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(cmod2)), cmod2, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(cmod2)), cmod2, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(cmod2)), cmod2, g3)
	ec1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(cmod2)), cmod2, nil)
	ec2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(cmod2)), cmod2, ec1)
	ec3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod2)), cmod2, ec2)
	extraC := reverse(xaRevPrepend(reverse(xaCmodXcmdata(cmod2)), ec3))
	rtData0 := xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, nil), extraC)
	defLbls := xaAirM4bCollectDataLbls(
		rtCode,
		xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nil)),
	)
	jitSyms := xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
	rtData := xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, jitSyms), extraC)
	tres := func() any { if alTruthy(xao7P) { return xaXaoEncTextBin(rtCode) }; return xaXaoEncText(rtCode) }()
	gres := func() any {
		if (g4 == nil) {
			return []any{0, "", nil, nil}
		} else if alTruthy(xao7P) {
			return xaXaoEncDataBin(reverse(g4))
		} else {
			return xaXaoEncData(reverse(g4))
		}
	}()
	mres := []any{0, "", nil, nil}
	cres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(rtData) }; return xaXaoEncData(rtData) }()
	if alTruthy(xao7P) {
		return xaXao7Format(
			"_runtime",
			func() any { if alTruthy(needInit) { return "xa_init__rt_" }; return nil }(),
			true,
			tres,
			gres,
			mres,
			cres,
			nil,
			xaCmodNew(),
			nil,
			0,
		)
	} else {
		return xaXaoFormat(
			"_runtime",
			func() any { if alTruthy(needInit) { return "xa_init__rt_" }; return "NONE" }(),
			tres,
			gres,
			mres,
			cres,
			nil,
			xaCmodNew(),
			0,
		)
	}
}

// Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
func xaCompileRtXaoAirX64() any {
	return xaCompileRtXaoAirX64Fmt(nil)
}

// Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
func xaCompileRtXao7AirX64() any {
	return xaCompileRtXaoAirX64Fmt(true)
}

// Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXaoAirX64() any {
	return xaCompileXaoAirX64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXao7AirX64() any {
	return xaCompileXao7AirX64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoAirX64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXao7AirX64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXao7AirX64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
func xaXifHeadInP(f any, names any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := stringDowncase(alStr(alHead(f)))
		return xaXifNameInP(hn, names)
	} else {
		return nil
	}
}

// Linear membership test for a lowercased string in a list of head names.
func xaXifNameInP(hn any, names any) any {
	if (names == nil) {
		return nil
	} else if alEqual(hn, alHead(names)) {
		return true
	} else {
		return xaXifNameInP(hn, alTail(names))
	}
}

// Filter a list of top-level forms down to those whose head symbol appears in `names`.
func xaXifPick(forms any, names any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		return xaXifPick(
			alTail(forms),
			names,
			func() any { if alTruthy(xaXifHeadInP(alHead(forms), names)) { return alCons(alHead(forms), acc) }; return acc }(),
		)
	}
}

// Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
func xaXifStripParams(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaXifStripParams(
			alTail(ps),
			alCons(func() any { if (pairp(p) && pairp(alTail(p))) { return []any{alHead(p), nth(1, p)} }; return p }(), acc),
		)
	}
}

// Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
func xaXifParamsTypedP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if pairp(alHead(ps)) {
		return true
	} else {
		return xaXifParamsTypedP(alTail(ps))
	}
}

// Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
func xaXifStripRetRef(rawret any, fntpset any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil) &&
		pairp(nth(1, rawret))) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		resIsTp := ((!(fntpset == nil)) && (!(xaSbHasP("result", fntpset) == nil)))
		mentRes := alAnd((resIsTp == nil), func() any { return xaRetMentionsResultP(p0) })
		if (symbolp(t0) &&
			(alEqual(stringDowncase(alStr(t0)), "values") ||
				alEqual(stringDowncase(alStr(t0)), "fn") ||
				alEqual(stringDowncase(alStr(t0)), "struct") ||
				alEqual(stringDowncase(alStr(t0)), "?") ||
				alEqual(stringDowncase(alStr(t0)), "tuple") ||
				alEqual(stringDowncase(alStr(t0)), "future"))) {
			return rawret
		} else if (alTruthy(mentRes) || alTruthy(xaRetPredHeadP(p0))) {
			return t0
		} else {
			return rawret
		}
	} else {
		return rawret
	}
}

// Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect vars.
func xaXifHdrTpset(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		p := alHead(ps)
		if (symbolp(p) && (xaSymBangP(p) == nil)) {
			return xaXifHdrTpset(alTail(ps), xaAvlPut(stringDowncase(alStr(p)), true, acc))
		} else {
			return xaXifHdrTpset(alTail(ps), acc)
		}
	}
}

// Test whether a generic function header tail declares any `!e` effect variable.
func xaXifHdrHasEffvarP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if alTruthy(xaSymBangP(alHead(ps))) {
		return true
	} else {
		return xaXifHdrHasEffvarP(alTail(ps))
	}
}

// Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
func xaXifRawHasFnEffP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) &&
			symbolp(alHead(x)) &&
			alEqual(stringDowncase(alStr(alHead(x))), "fn") &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x))) &&
			pairp(alTail(alTail(alTail(x)))) &&
			alTruthy(func() any {
				ef := nth(3, x)
				return alOr(
					xaSymBangP(ef),
					func() any {
						return alAnd(pairp(ef), func() any { return xaSymBangP(alHead(ef)) })
					},
				)
			}())) {
			return true
		} else if pairp(x) {
			return xaXifRawHasFnEffP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaXifRawHasFnEffP(rem)
		}
	}
}

// Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
func xaXifEscLineRep(c any) any {
	if alEqual(c, 92) {
		return "\\\\"
	} else if alEqual(c, 10) {
		return "\\n"
	} else if alEqual(c, 13) {
		return "\\r"
	} else {
		return nil
	}
}

// Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
func xaXifEscLineLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return xaJoinRev(alCons(alSub(s, start, n), acc))
	} else {
		r := xaXifEscLineRep(alAt(s, i))
		if (r == nil) {
			return xaXifEscLineLoop(s, (i + 1), n, start, acc)
		} else {
			return xaXifEscLineLoop(s, (i + 1), n, (i + 1), alCons(r, alCons(alSub(s, start, i), acc)))
		}
	}
}

// Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
func xaXifEscLine(s any) any {
	return xaXifEscLineLoop(s, 0, alLen(s), 0, nil)
}

// Format a typed, generic, unique-annotated, effect-polymorphic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
// without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
func xaXifSigLine(f any, stypes any, isgen any) any {
	hdr := nth(1, f)
	isgenfn := pairp(hdr)
	hdn := xaDefHdrName(hdr)
	fname := func() any { if symbolp(hdn) { return stringDowncase(alStr(hdn)) }; return stringDowncase(alStr(hdr)) }()
	fntpset := func() any { if alTruthy(isgenfn) { return xaXifHdrTpset(alTail(hdr), nil) }; return nil }()
	params := nth(2, f)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	hasret := alHead(sig)
	rawret := func() any { if alTruthy(hasret) { return xaXifStripRetRef(nth(1, sig), fntpset) }; return nil }()
	hascap := nth(2, sig)
	rawcap := nth(3, sig)
	if (alTruthy(isgen) ||
		alTruthy(isgenfn) ||
		alTruthy(hasret) ||
		alTruthy(xaXifParamsTypedP(params))) {
		sp := xaXifStripParams(params, nil)
		pts := xaXifParamRawTypes(sp, nil)
		rawtypes := func() any { if alTruthy(hasret) { return alCons(rawret, pts) }; return pts }()
		keepCap := alAnd(
			hascap,
			func() any {
				return alOr(
					alAnd(isgenfn, func() any { return xaXifHdrHasEffvarP(alTail(hdr)) }),
					func() any {
						return xaXifRawHasFnEffP(rawtypes)
					},
				)
			},
		)
		stub := func() any {
			if (alTruthy(hasret) && alTruthy(keepCap)) {
				return []any{alSym("def"), hdr, sp, alSym("->"), rawret, rawcap, nil}
			} else if alTruthy(hasret) {
				return []any{alSym("def"), hdr, sp, alSym("->"), rawret, nil}
			} else if alTruthy(keepCap) {
				return []any{alSym("def"), hdr, sp, rawcap, nil}
			} else {
				return []any{alSym("def"), hdr, sp, nil}
			}
		}()
		return xaCat5(
			"S ",
			xaXaoEsc(fname),
			" ",
			alStr(xaListLen(params)),
			alCat(" ", xaXifEscLine(xaStdFormatSexp(stub)), "\n"),
		)
	} else {
		return nil
	}
}

// Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator.
func xaXifSigLines(defs any, stypes any, isgen any, seen any, acc any) any {
	if (defs == nil) {
		return alCons(acc, seen)
	} else {
		f := alHead(defs)
		nm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
		if alTruthy(xaSbGet(nm, seen)) {
			return xaXifSigLines(alTail(defs), stypes, isgen, seen, acc)
		} else {
			ln := xaXifSigLine(f, stypes, isgen)
			if (ln == nil) {
				return xaXifSigLines(alTail(defs), stypes, isgen, seen, acc)
			} else {
				return xaXifSigLines(alTail(defs), stypes, isgen, xaSbPut(nm, true, seen), alCons(ln, acc))
			}
		}
	}
}

// Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
func xaXifVariantNames(vmeta any, acc any) any {
	if (vmeta == nil) {
		return acc
	} else {
		return xaXifVariantNames(alTail(vmeta), alCons(stringDowncase(alStr(alHead(alHead(vmeta)))), acc))
	}
}

// Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
func xaXifMetaTriggers(metas any, acc any) any {
	if (metas == nil) {
		return acc
	} else {
		m := alHead(metas)
		if alEqual(alHead(m), alSym("__xa_data_meta")) {
			return xaXifMetaTriggers(
				alTail(metas),
				xaXifVariantNames(nth(3, m), alCons(stringDowncase(alStr(nth(1, m))), acc)),
			)
		} else {
			return xaXifMetaTriggers(alTail(metas), alCons(stringDowncase(alStr(nth(1, m))), acc))
		}
	}
}

// Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
func xaXifDefTriggers(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		return xaXifDefTriggers(
			alTail(defs),
			alCons(stringDowncase(alStr(xaDefHdrName(nth(1, alHead(defs))))), acc),
		)
	}
}

// Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
func xaXifModTriggers(forms any, seen any, acc any) any {
	if (forms == nil) {
		return alCons(seen, acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f))) {
			mp := stringDowncase(alStr(nth(1, f)))
			if (xaAvlGet(mp, seen) == nil) {
				return xaXifModTriggers(alTail(forms), xaAvlPut(mp, true, seen), alCons(alCat("mod:", mp), acc))
			} else {
				return xaXifModTriggers(alTail(forms), seen, acc)
			}
		} else {
			return xaXifModTriggers(alTail(forms), seen, acc)
		}
	}
}

// Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
func xaXifSlashModTriggers(names any, seen any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		sl := stringFind(nm, "/", 0)
		if ((sl > 0) && (xaAvlGet(alSub(nm, 0, sl), seen) == nil)) {
			mp := alSub(nm, 0, sl)
			return xaXifSlashModTriggers(alTail(names), xaAvlPut(mp, true, seen), alCons(alCat("mod:", mp), acc))
		} else {
			return xaXifSlashModTriggers(alTail(names), seen, acc)
		}
	}
}

// Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
func xaXifMetaLines(metas any, acc any) any {
	if (metas == nil) {
		return acc
	} else {
		return xaXifMetaLines(
			alTail(metas),
			alCons(alCat("M ", xaXifEscLine(xaStdFormatSexp(alHead(metas))), "\n"), acc),
		)
	}
}

// Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
func xaXifJoinNames(ns XaCompStrList, acc XaCompStrList) XaCompStrList {
	if (ns == nil) {
		return acc
	} else {
		return xaXifJoinNames(alTail(ns), alCons(alCat(" ", xaXaoEsc(alHead(ns))), acc))
	}
}

// Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction.
func xaXifStripForms(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		return xaXifStripForms(alTail(forms), alCons(xaXifStripDef(alHead(forms)), acc))
	}
}

// Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
func xaXifStripDef(f any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := stringDowncase(alStr(alHead(f)))
		if (alEqual(hn, "def") || alEqual(hn, "defun")) {
			if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && pairp(alTail(alTail(alTail(f))))) {
				tail := alTail(alTail(alTail(f)))
				sig := xaSplitDefunSig(tail)
				if (alTruthy(alHead(sig)) && alTruthy(nth(2, sig))) {
					return []any{alHead(f), nth(1, f), nth(2, f), alSym("->"), nth(1, sig), nth(3, sig), nil}
				} else if alTruthy(alHead(sig)) {
					return []any{alHead(f), nth(1, f), nth(2, f), alSym("->"), nth(1, sig), nil}
				} else if alTruthy(nth(2, sig)) {
					return []any{alHead(f), nth(1, f), nth(2, f), nth(3, sig), nil}
				} else {
					return []any{alHead(f), nth(1, f), nth(2, f), nil}
				}
			} else {
				return f
			}
		} else if (alEqual(hn, "module") && pairp(alTail(f))) {
			return alCons(alHead(f), alCons(nth(1, f), xaXifStripForms(alTail(alTail(f)), nil)))
		} else {
			return f
		}
	} else {
		return f
	}
}

// Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
// !caps: !jit
func xaXaoIface(forms0 any) any {
	return xaXaoIfaceCore(forms0, nil, true)
}

// Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
// unit's own compile will see, so its struct/data metas use cross-unit aliases and type names exactly as compiled.
// !caps: !jit
func xaXaoIfaceWith(forms0 any, extforms any) any {
	_shape := func() any { if ((extforms == nil) || (pairp(extforms) && (alTail(extforms) == nil))) { return true }; return func() any { panic("Malformed XAO extforms") }() }()
	items := func() any { if pairp(extforms) { return alHead(extforms) }; return nil }()
	_ok := xaXaoChkIfitems(items)
	return xaXaoIfaceCore(forms0, xaXifPickItemMetas(items, nil), nil)
}

// Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table.
// !caps: !jit
func xaXaoIfaceCore(forms0 any, ifm any, partial any) any {
	hasMac := xaUmacHasDefmacroP(forms0)
	hasMod := func() any { if alTruthy(hasMac) { return nil }; return xaModHasFormsP(forms0) }()
	mforms0 := func() any {
		if alTruthy(hasMac) {
			return xaExpandProgramIf(forms0, ifm)
		} else if alTruthy(hasMod) {
			return xaExpandModulesIfOpt(xaXifStripForms(forms0, nil), ifm, partial)
		} else {
			return forms0
		}
	}()
	tares := xaTaXifExpandIf(mforms0, ifm)
	mforms := alHead(tares)
	tmetas := alTail(tares)
	sd0 := xaXifPick(mforms, []any{"struct", "defstruct", "data"}, nil)
	sd := func() any { if alTruthy(hasMac) { return sd0 }; return xaNormVecLits(sd0) }()
	init := func() any { if alTruthy(partial) { return xaAvlPut("__xif_partial_fields", true, nil) }; return nil }()
	seed := xaMacSeedMetas(ifm, init, nil)
	alltp := alTail(xaAvlGet("__all_tparams", seed))
	stbl := xaMacCollectBodies(sd, xaMacCollectHdrs(sd, seed, alltp))
	exp := xaMacExpandTopLoop(sd, stbl, alCons(1, nil), nil)
	sdmetas := xaXifPick(exp, []any{"__xa_struct_meta", "__xa_data_meta"}, nil)
	metas := xaAppendFast(tmetas, sdmetas)
	mod1 := xaScanPreMetas(sdmetas, xaCmodNew())
	tt := xaCmodTyptbl(mod1)
	stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	gdefs := xaXifPick(exp, []any{"defun"}, nil)
	_rsv := xaXaoChkReservedDefs(xaAppendFast(mforms, gdefs))
	udefs := xaXifPick(mforms, []any{"def", "defun"}, nil)
	r1 := xaXifSigLines(gdefs, stypes, true, nil, nil)
	r2 := xaXifSigLines(udefs, stypes, nil, alTail(r1), alHead(r1))
	trigs0 := xaXifDefTriggers(gdefs, xaXifMetaTriggers(metas, nil))
	mtrig := xaXifModTriggers(forms0, nil, trigs0)
	trigs := xaXifSlashModTriggers(trigs0, alHead(mtrig), alTail(mtrig))
	tline := xaJoinRev(alCons("\n", xaXifJoinNames(trigs, []any{"T"})))
	mlines := xaXifMetaLines(metas, nil)
	return xaJoinRev(xaRevPrepend(reverse(alHead(r2)), xaRevPrepend(reverse(mlines), []any{tline, "XIF1\n"})))
}

// Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
// Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
func xaXifItemKindP(it any, kind any) any {
	return (pairp(it) && symbolp(alHead(it)) && alEqual(stringDowncase(alStr(alHead(it))), kind))
}

// Extract the list of raw `__xa_struct_meta`/`__xa_data_meta` forms from XIF interface items.
func xaXifPickItemMetas(items any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		return xaXifPickItemMetas(
			alTail(items),
			func() any { if alTruthy(xaXifItemKindP(it, "xif-meta")) { return alCons(nth(1, it), acc) }; return acc }(),
		)
	}
}

// Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
func xaXifRecordXu(name any, pu any, mod any) any {
	umask := xaXaoPuMask(pu, 0, 0)
	if (umask > 0) {
		k := alCat(" ?xu ", stringDowncase(name))
		nglobs := xaSbPut(k, umask, xaCmodXcmglobs(mod))
		return xaCmodUpd(mod, _globs, nglobs)
	} else {
		return mod
	}
}

// Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
func xaXifRawHasParamP(stk any, stypes any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) && symbolp(alHead(x)) && pairp(alTail(x))) {
			hs := stringDowncase(alStr(alHead(x)))
			if (alEqual(hs, "vec") ||
				alEqual(hs, "!vec") ||
				alEqual(hs, "list") ||
				alEqual(hs, "pvec") ||
				alEqual(hs, "map") ||
				alEqual(hs, "!map") ||
				alEqual(hs, "pair") ||
				alEqual(hs, "slice") ||
				alEqual(hs, "fn") ||
				alEqual(hs, "?") ||
				alEqual(hs, "tuple") ||
				alEqual(hs, "future") ||
				alEqual(hs, "values")) {
				return true
			} else if alEqual(hs, "struct") {
				return xaXifRawHasParamP(rem, stypes)
			} else {
				tm := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?typmeta:", hs), stypes) }()
				if ((!(tm == nil)) && (nth(0, tm) > 0)) {
					return true
				} else {
					return xaXifRawHasParamP(xaRevPrepend(alTail(x), rem), stypes)
				}
			}
		} else if pairp(x) {
			return xaXifRawHasParamP(alCons(alHead(x), alCons(alTail(x), rem)), stypes)
		} else {
			return xaXifRawHasParamP(rem, stypes)
		}
	}
}

// Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
func xaXifRecordGfn(fname any, rawptypes any, rawret any, hasret any, fntps any, needGen any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	st1 := func() any {
		if ((alTruthy(needGen) || (!(fntps == nil))) &&
			((st0 == nil) || (xaSbGet(" ?has_gen", st0) == nil))) {
			return xaSbPut(" ?has_gen", true, st0)
		} else {
			return st0
		}
	}()
	if ((st1 == nil) || (xaSbGet(" ?has_gen", st1) == nil)) {
		return mod
	} else {
		st2 := xaSbPut(
			alCat(" ?gfn:", fname),
			alCons(rawptypes, func() any { if alTruthy(hasret) { return rawret }; return nil }()),
			st1,
		)
		st3 := func() any { if (fntps == nil) { return st2 }; return xaSbPut(alCat(" ?gfntp:", fname), fntps, st2) }()
		return xaCmodSetTyptbl(mod, []any{ft, st3})
	}
}

// Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
// (strictly: an unknown bare name is not assumed to be a struct).
func xaXifTypeKnownP(rawt any, stypes any, fntpset any) any {
	return xaIsTypeExprLoop([]any{alCons(rawt, nil)}, stypes, true, fntpset, true, true)
}

// Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
// struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
// an alias name as a struct.
func xaXifChkKnownType(rawt any, stypes any, fntpset any, name any) any {
	if alTruthy(xaXifTypeKnownP(rawt, stypes, fntpset)) {
		return true
	} else {
		panic(alCat("Link error: interface of ", alCat(name, alCat(" references unknown type ", xaStdFormatSexp(rawt)))))
	}
}

// Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a legacy string-spelled type
// (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
func xaXifSanitizeParams(ps any, stypes any, fntpset any, name any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if ((pairp(p) && pairp(alTail(p))) == nil) {
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(p, acc))
		} else if stringp(nth(1, p)) {
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(alHead(p), acc))
		} else {
			_ok := xaXifChkKnownType(nth(1, p), stypes, fntpset, name)
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(p, acc))
		}
	}
}

// Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
func xaXifApplySigIf(name any, stub0 any, ifm any, mod any) any {
	stub := func() any {
		if (ifm == nil) {
			return stub0
		} else {
			ex := xaExpandTypeAliasesIf([]any{stub0}, ifm)
			if pairp(ex) {
				return alHead(ex)
			} else {
				return stub0
			}
		}
	}()
	tt0 := xaCmodTyptbl(mod)
	stypes := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	hdr := func() any { if pairp(alTail(stub)) { return nth(1, stub) }; return nil }()
	isgenfn := pairp(hdr)
	hinfo := func() any { if alTruthy(isgenfn) { return xaParseFnHdr(hdr, "Function error") }; return nil }()
	fntps := func() any { if alTruthy(isgenfn) { return nth(2, hinfo) }; return nil }()
	fneff := func() any { if alTruthy(isgenfn) { return nth(3, hinfo) }; return nil }()
	fntpset := func() any { if (fntps == nil) { return nil }; return xaStrListToAvl(fntps, nil) }()
	effset := func() any { if (fneff == nil) { return nil }; return xaStrListToAvl(fneff, nil) }()
	rawparams := nth(2, stub)
	pu := xaParseParamUniques(rawparams, nil, nil)
	params := xaXifSanitizeParams(rawparams, stypes, fntpset, name, nil)
	pr := xaParseTypedParamsTp(params, stypes, fntpset, nil, nil, nil, nil, nil)
	sig := xaSplitDefunSig(alTail(alTail(alTail(stub))))
	rawret0 := func() any { if alTruthy(alHead(sig)) { return alHead(xaSplitRetRefinementTp(nth(1, sig), stypes, true, fntpset)) }; return nil }()
	retOk := alAnd(
		alHead(sig),
		func() any {
			return alAnd(
				(!stringp(rawret0)),
				func() any {
					return xaXifChkKnownType(rawret0, stypes, fntpset, name)
				},
			)
		},
	)
	rawret := func() any { if alTruthy(retOk) { return rawret0 }; return nil }()
	rtype := func() any { if alTruthy(retOk) { return xaNormTypeValIn(rawret, stypes, true, fntpset, true) }; return 0 }()
	runiq := func() any { if (alTruthy(alHead(sig)) && alTruthy(xaTypeIsUniqueP(rawret0))) { return xaTypeUniqueBase(rawret0) }; return nil }()
	sname := func() any {
		if alTruthy(isgenfn) {
			return alStr(alHead(hdr))
		} else if symbolp(hdr) {
			return alStr(hdr)
		} else {
			return name
		}
	}()
	rawptypes := nth(4, pr)
	_effok := xaValidateFnTypeEffs(
		func() any { if alTruthy(retOk) { return alCons(rawret, rawptypes) }; return rawptypes }(),
		effset,
	)
	cres := func() any { if alTruthy(nth(2, sig)) { return xaParseFnCapSpecIn(nth(3, sig), effset) }; return nil }()
	fneffdecl := func() any { if (cres == nil) { return nil }; return nth(1, cres) }()
	needGen := alOr(
		isgenfn,
		func() any {
			return alOr(
				(!(fneff == nil)),
				func() any {
					return alOr(
						(!(fneffdecl == nil)),
						func() any {
							return xaXifRawHasParamP(
								func() any { if alTruthy(retOk) { return alCons(rawret, rawptypes) }; return rawptypes }(),
								stypes,
							)
						},
					)
				},
			)
		},
	)
	mod1 := xaXifRecordXu(
		name,
		alHead(pu),
		xaScanRecordFnmeta(sname, alCons(alTail(pu), alHead(pu)), runiq, nil, mod),
	)
	mod2 := xaXifPutExtft(name, nth(1, pr), rtype, nth(2, pr), mod1)
	mod3 := func() any { if alEqual(sname, name) { return mod2 }; return xaXifPutExtft(sname, nth(1, pr), rtype, nth(2, pr), mod2) }()
	mod4 := xaXifRecordGfn(name, rawptypes, rawret, retOk, fntps, needGen, mod3)
	mod5 := func() any { if alEqual(sname, name) { return mod4 }; return xaXifRecordGfn(sname, rawptypes, rawret, retOk, fntps, needGen, mod4) }()
	mod6 := xaScanRecordFneff(name, fneff, fneffdecl, mod5)
	if alEqual(sname, name) {
		return mod6
	} else {
		return xaScanRecordFneff(sname, fneff, fneffdecl, mod6)
	}
}

// Wrapper registering a single `xif-sig` stub without sibling type-alias metas.
func xaXifApplySig(name any, stub any, mod any) any {
	return xaXifApplySigIf(name, stub, nil, mod)
}

// Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
func xaXifPutExtft(name any, ptypes any, rtype any, hastyp any, mod any) any {
	if (alTruthy(hastyp) || (!(alEqual(rtype, 0)))) {
		tt := xaCmodTyptbl(mod)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		old := func() any {
			h := xaSbGet(" ?extft", st)
			if (h == nil) {
				return nil
			} else {
				return alTail(h)
			}
		}()
		return xaCmodSetTyptbl(
			mod,
			[]any{ft, xaSbPut(" ?extft", alCons(alCons(name, alCons(ptypes, rtype)), old), st)},
		)
	} else {
		return mod
	}
}

// Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
// `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
func xaXifApplySigsLoop(items any, ifm any, mod any) any {
	if (items == nil) {
		return mod
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			return xaXifApplySigsLoop(alTail(items), ifm, xaXifApplySigIf(nth(1, it), nth(3, it), ifm, mod))
		} else if alTruthy(xaXifItemKindP(it, "xif-ustd")) {
			return xaXifApplySigsLoop(alTail(items), ifm, xaScanPreMarkUserStd(nth(1, it), mod))
		} else {
			return xaXifApplySigsLoop(alTail(items), ifm, mod)
		}
	}
}

// Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
func xaXifStubRawTypes(stub any) any {
	ps := func() any { if pairp(alTail(alTail(stub))) { return nth(2, stub) }; return nil }()
	sig := xaSplitDefunSig(func() any { if pairp(alTail(alTail(stub))) { return alTail(alTail(alTail(stub))) }; return nil }())
	pts := xaXifParamRawTypes(ps, nil)
	if (alTruthy(alHead(sig)) && (!(stringp(nth(1, sig))))) {
		return alCons(nth(1, sig), pts)
	} else {
		return pts
	}
}

// Collects the declared raw types of a stub parameter list (non-string annotations only).
func xaXifParamRawTypes(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps))) && (!(stringp(nth(1, alHead(ps)))))) {
		return xaXifParamRawTypes(alTail(ps), alCons(nth(1, alHead(ps)), acc))
	} else {
		return xaXifParamRawTypes(alTail(ps), acc)
	}
}

// Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
// whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
func xaXifSigsNeedGenP(items any, ifm any, stypes any) any {
	if (items == nil) {
		return nil
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			stub0 := nth(3, it)
			stub := func() any {
				if (ifm == nil) {
					return stub0
				} else {
					ex := xaExpandTypeAliasesIf([]any{stub0}, ifm)
					if pairp(ex) {
						return alHead(ex)
					} else {
						return stub0
					}
				}
			}()
			hdr := func() any { if pairp(alTail(stub)) { return nth(1, stub) }; return nil }()
			if (pairp(hdr) || alTruthy(xaXifRawHasParamP(xaXifStubRawTypes(stub), stypes))) {
				return true
			} else {
				return xaXifSigsNeedGenP(alTail(items), ifm, stypes)
			}
		} else {
			return xaXifSigsNeedGenP(alTail(items), ifm, stypes)
		}
	}
}

// Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
// BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
func xaXifPreMarkGen(items any, ifm any, mod any) any {
	tt := xaCmodTyptbl(mod)
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((!(st == nil)) && alTruthy(xaSbHasP(" ?has_gen", st))) {
		return mod
	} else if alTruthy(xaXifSigsNeedGenP(items, ifm, st)) {
		return xaScanPreMarkGen(mod)
	} else {
		return mod
	}
}

// Apply all `xif-sig` items from sibling modules before scanning and type-checking the current XAO unit.
func xaXifApplySigs(items any, mod any) any {
	return xaXifApplySigsLoop(items, xaXifPickItemMetas(items, nil), mod)
}

// Expand built-in macros (`struct`/`data`/type aliases) against sibling metas, enforce reserved stdlib names on
// expanded defs (unless compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
func xaXifScanUnit(forms any, objid any, items any, ifm any, mod any) any {
	_pchk := xaCheckPureSyntax(forms)
	_nchk := xaModChkNestedModimp(forms)
	mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModulesIf(forms, ifm) }; return forms }()
	xforms := xaExpandMacrosSeeded(mforms, ifm)
	_rsv := func() any { if alEqual(objid, "std_") { return true }; return xaXaoChkReservedDefs(xforms) }()
	aliasMetas := xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm))
	__th_1 := mod
	__th_2 := xaScanPreMetas(ifm, __th_1)
	__th_3 := xaXifPreMarkGen(items, aliasMetas, __th_2)
	__th_4 := xaScanPreMetas(xforms, __th_3)
	__th_5 := xaScanTopRaw(xforms, __th_4)
	return xaXifApplySigsLoop(items, aliasMetas, __th_5)
}

// Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
func xaUxdWsP(ch int64) bool {
	return (alEqual(ch, 32) || alEqual(ch, 9) || alEqual(ch, 13))
}

// Advance an index past leading horizontal whitespace in a daemon manifest line.
func xaUxdSkipWsL(s string, i int64, end int64) int64 {
	if (i >= end) {
		return i
	} else if alTruthy(xaUxdWsP(alAt(s, i))) {
		return xaUxdSkipWsL(s, (i + 1), end)
	} else {
		return i
	}
}

// Trim trailing horizontal whitespace from a daemon manifest line.
func xaUxdTrimWsR(s string, l0 int64, i int64) int64 {
	if (i <= l0) {
		return i
	} else if alTruthy(xaUxdWsP(alAt(s, (i - 1)))) {
		return xaUxdTrimWsR(s, l0, (i - 1))
	} else {
		return i
	}
}

// Join a base directory and relative file path for daemon manifest resolution.
func xaUxdJoinPath(dir string, rel string) string {
	if alEqual(dir, ".") {
		return rel
	} else if alEqual(dir, "/") {
		return alCat("/", rel)
	} else {
		return alCat(dir, alCat("/", rel))
	}
}

// Check via `sys-stat` whether a path exists and is a regular non-directory file.
// !caps: !fs-ro
func xaUxdRegfileP(p any) any {
	st := sysStat(p)
	if (st == nil) {
		return nil
	} else {
		return (nth(3, st) == nil)
	}
}

// Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
// !caps: !fs-ro
func xaUxdManLoop(text any, pos any, n any, mdir any, acc any) any {
	if (pos >= n) {
		return alCons(true, reverse(acc))
	} else {
		nl := stringFind(text, "\n", pos)
		rawEnd := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return (nl + 1) }()
		l0 := xaUxdSkipWsL(text, pos, rawEnd)
		l1 := xaUxdTrimWsR(text, l0, rawEnd)
		if ((l0 >= l1) || alEqual(alAt(text, l0), 35)) {
			return xaUxdManLoop(text, nxt, n, mdir, acc)
		} else {
			entry := alSub(text, l0, l1)
			fpath := func() any { if alEqual(alAt(entry, 0), 47) { return entry }; return xaUxdJoinPath(mdir, entry) }()
			if (xaUxdRegfileP(fpath) == nil) {
				return alCons(nil, alCat("manifest entry not found: ", entry))
			} else {
				pforms := xaStdParseLisp(readFile(fpath))
				return xaUxdManLoop(text, nxt, n, mdir, xaRevPrepend(pforms, acc))
			}
		}
	}
}

// Load and parse all source files listed in a compiler-daemon manifest file.
// !caps: !fs-ro
func xaUxdReadManifest(mpath any, cwd any) any {
	if (xaUxdRegfileP(mpath) == nil) {
		return alCons(nil, alCat("manifest file not found: ", mpath))
	} else {
		text := readFile(mpath)
		return xaUxdManLoop(text, 0, alLen(text), cwd, nil)
	}
}

// Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
func xaUxdOneLineLoop(s string, i int64, n int64, acc XaCompStrList) string {
	if (i >= n) {
		return xaJoinRev(acc)
	} else {
		c := alAt(s, i)
		p := func() any { if (alEqual(c, 10) || alEqual(c, 13)) { return " " }; return alSub(s, i, (i + 1)) }()
		return xaUxdOneLineLoop(s, (i + 1), n, alCons(p, acc))
	}
}

// Sanitize an arbitrary message string into a single-line daemon response.
func xaUxdOneLine(s string) string {
	return xaUxdOneLineLoop(s, 0, alLen(s), nil)
}

// Write a bounded-timeout reply to a client Unix socket fd and close it.
// !caps: !net
func xaUxdReplyClose(cfd any, msg any) any {
	_ = unixWriteBounded(cfd, msg, 2000)
	return unixClose(cfd)
}

// Verify a single capability token requested for daemon eval is empty or `none`.
func xaUxdEvalCapSafeP(c string) bool {
	return (alEqual(c, "") || alEqual(c, "none"))
}

// Verify every comma-separated capability token in a daemon eval request is safe (`none`).
func xaUxdEvalCapsListOkP(xs XaCompStrList) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(xaUxdEvalCapSafeP(alHead(xs))) {
		return xaUxdEvalCapsListOkP(alTail(xs))
	} else {
		return nil
	}
}

// Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
func xaUxdEvalCapsOkP(caps any) any {
	if (caps == nil) {
		return true
	} else if stringp(caps) {
		if (alEqual(caps, "") || alEqual(caps, "none")) {
			return true
		} else {
			return xaUxdEvalCapsListOkP(xaSplitComma(caps))
		}
	} else {
		return nil
	}
}

// Check that a daemon compile request path is a non-empty absolute path starting with `/`.
func xaUxdAbsolutePathP(path any) any {
	return (stringp(path) && (alLen(path) > 0) && alEqual(alAt(path, 0), 47))
}

// Backend a `compile-v2` request selects: its optional 15th element ("elf" or "air-m4b"), "elf" for the 13- and
// 14-element forms, or nil for any other value.
func xaUxdReqBackend(req any) any {
	b := xaNthSafe(14, req)
	if ((b == nil) || alEqual(b, "elf")) {
		return "elf"
	} else if alEqual(b, "air-m4b") {
		return "air-m4b"
	} else {
		return nil
	}
}

// Validate a 13-, 14- or 15-element `compile-v2` daemon request (compiler binary fingerprint, a backend this daemon
// serves: `elf` needs the legacy daemon, `legacy-p`) and read/parse its source or manifest.
// !caps: !fs
func xaUxdReadCompileReq(req any, fingerprint any, legacyP any) any {
	rlen := xaListLen(req)
	backend := xaUxdReqBackend(req)
	if (((!(alEqual(rlen, 13))) && (!(alEqual(rlen, 14))) && (!(alEqual(rlen, 15)))) ||
		(!(alEqual(nth(11, req), fingerprint)))) {
		return alCons(nil, "bad compile request or compiler identity mismatch")
	} else if (backend == nil) {
		return alCons(nil, "unsupported compile backend")
	} else if (alEqual(backend, "elf") && (!alTruthy(legacyP))) {
		return alCons(nil, "backend elf unavailable: this daemon serves --backend air-m4b only")
	} else {
		srcPath := nth(1, req)
		outPath := nth(2, req)
		isMan := nth(9, req)
		if ((xaUxdAbsolutePathP(srcPath) == nil) ||
			(xaUxdAbsolutePathP(outPath) == nil) ||
			(xaUxdAbsolutePathP(nth(12, req)) == nil)) {
			return alCons(nil, "bad compile paths")
		} else if alTruthy(isMan) {
			return xaUxdReadManifest(srcPath, nth(12, req))
		} else if (xaUxdRegfileP(srcPath) == nil) {
			return alCons(nil, "file not found")
		} else {
			return alCons(true, xaStdParseLisp(readFile(srcPath)))
		}
	}
}

// Compile pre-macro-expanded forms for a daemon `compile-v2` request against the cached runtime prefix and write the ELF output.
// !caps: !fs
func xaUxdHandleCompilePre(forms any, req any, pfx any) any {
	outPath := nth(2, req)
	caps := nth(3, req)
	shk := nth(4, req)
	pure := nth(5, req)
	o2 := nth(6, req)
	contracts := nth(7, req)
	traceFn := nth(8, req)
	prof := nth(10, req)
	tcRaw := xaNthSafe(13, req)
	strictTc := alEq(tcRaw, alSym("strict"))
	noTc := ((!alTruthy(strictTc)) && (!(tcRaw == nil)))
	cspec := func() any { if (caps == nil) { return nil }; return xaParseCapsSpec(caps) }()
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	cflags0 := func() any { if (alTruthy(contracts) || (!(cspec == nil)) || (!(tfn == nil))) { return []any{contracts, cspec, nil, tfn} }; return nil }()
	cflags := xaCflagsWithTc(cflags0, noTc, strictTc)
	packed := xaCompileStreamOpts3Pre(forms, pfx, shk, prof, pure, o2, cflags)
	_ = xaWriteElfRaw(outPath, packed)
	return alCat("OK ", alCat(alStr(alHead(packed)), "\n"))
}

// Compile pre-macro-expanded forms for an `air-m4b` daemon request through the portable M4b pipeline (request caps,
// shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold `alien --backend air-m4b` build) and write the ELF.
// !caps: (!jit !try !fs)
func xaUxdHandleCompileAir(forms any, req any) any {
	caps := nth(3, req)
	traceFn := nth(8, req)
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	tcRaw := xaNthSafe(13, req)
	tcMode := func() any {
		if alEq(tcRaw, alSym("strict")) {
			return alSym("strict")
		} else if (!(tcRaw == nil)) {
			return true
		} else {
			return nil
		}
	}()
	cmod := xaAirPrepCmodTc(
		forms,
		func() any { if (caps == nil) { return "all" }; return caps }(),
		nth(4, req),
		nth(10, req),
		nth(5, req),
		nth(6, req),
		nth(7, req),
		tfn,
		true,
		tcMode,
		true,
	)
	packed := xaCompileAirM4bCmodElf(cmod, nth(10, req))
	_ = xaWriteElfRaw(nth(2, req), packed)
	return alCat("OK ", alCat(alStr(alHead(packed)), "\n"))
}

// Error payload of a failed `xa-try` (or an error message) as text.
func xaUxdErrText(v any) any {
	if stringp(v) {
		return v
	} else {
		return formatSexp(v)
	}
}

// Single-line `ERR <msg>` daemon reply for an error payload.
func xaUxdErrLine(v any) any {
	return alCat("ERR ", alCat(xaUxdOneLine(xaUxdErrText(v)), "\n"))
}

// Compile a prepared `air-m4b` request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
// !caps: (!jit !try !fs)
func xaUxdCompileAirReply(req any, forms any) any {
	res := xaTry(
		func() any {
			return xaUxdHandleCompileAir(forms, req)
		},
	)
	if alEqual(alAt(res, 0), alSym("ok")) {
		return alAt(res, 1)
	} else {
		return xaUxdErrLine(alAt(res, 1))
	}
}

// Compile a prepared `elf` request against the legacy runtime prefix `pfx` (built under `xa-try` on the first `elf`
// request), reply, and return the prefix boxed in a list so the daemon keeps it warm for later `elf` requests.
// !caps: (!try !fs !net)
func xaUxdCompileElfReply(cfd any, req any, forms any, pfx any) any {
	pres := func() any {
		if (pfx == nil) {
			return xaTry(
				func() any {
					return xaRtStreamPrefix()
				},
			)
		} else {
			return []any{alSym("ok"), pfx}
		}
	}()
	if (!(alEqual(alAt(pres, 0), alSym("ok")))) {
		_ = xaUxdReplyClose(cfd, xaUxdErrLine(alAt(pres, 1)))
		return []any{nil}
	} else {
		p := alAt(pres, 1)
		res := xaTry(
			func() any {
				return xaUxdHandleCompilePre(forms, req, p)
			},
		)
		_ = xaUxdReplyClose(
			cfd,
			func() any { if alEqual(alAt(res, 0), alSym("ok")) { return alAt(res, 1) }; return xaUxdErrLine(alAt(res, 1)) }(),
		)
		return []any{p}
	}
}

// Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
func xaUxdEvalParse(req any) any {
	rlen := xaListLen(req)
	if ((!(alEqual(rlen, 7))) && (!(alEqual(rlen, 8)))) {
		return alCons(nil, "bad eval request")
	} else {
		formsRaw := nth(1, req)
		fnName := nth(2, req)
		argsRaw := nth(3, req)
		caps := nth(4, req)
		mbRaw := nth(5, req)
		msRaw := nth(6, req)
		tcRaw := xaNthSafe(7, req)
		tcMode := func() any {
			if alEq(tcRaw, alSym("strict")) {
				return alSym("strict")
			} else if (!(tcRaw == nil)) {
				return true
			} else {
				return nil
			}
		}()
		if (stringp(fnName) == nil) {
			return alCons(nil, "bad eval fn name")
		} else if (xaUxdEvalCapsOkP(caps) == nil) {
			return alCons(nil, "eval daemon forbids requested capability")
		} else {
			maxBytes := func() any { if (numberp(mbRaw) && (mbRaw > 0)) { return func() any { if (mbRaw > 67108864) { return 67108864 }; return mbRaw }() }; return 1048576 }()
			maxSteps := func() any { if (numberp(msRaw) && (msRaw > 0)) { return func() any { if (msRaw > 10000000) { return 10000000 }; return msRaw }() }; return 1000000 }()
			forms := func() any { if stringp(formsRaw) { return xaStdParseLisp(formsRaw) }; return formsRaw }()
			args := func() any {
				if stringp(argsRaw) {
					if (alEqual(argsRaw, "") || alEqual(argsRaw, "()")) {
						return nil
					} else {
						ap := xaStdParseLisp(argsRaw)
						if (ap == nil) {
							return nil
						} else {
							return alHead(ap)
						}
					}
				} else {
					return argsRaw
				}
			}()
			return alCons(true, []any{
				forms,
				fnName,
				args,
				func() any { if (caps == nil) { return "none" }; return caps }(),
				maxBytes,
				maxSteps,
				tcMode,
			})
		}
	}
}

// Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
// !caps: !jit
func xaUxdRunEval(line any) any {
	parsed := xaStdParseLisp(line)
	if ((pairp(alHead(parsed)) == nil) ||
		alTruthy(alTail(parsed)) ||
		(!(alEq(alHead(alHead(parsed)), alSym("eval"))))) {
		return "ERR bad eval request"
	} else {
		p := xaUxdEvalParse(alHead(parsed))
		if (alHead(p) == nil) {
			return alCat("ERR ", alTail(p))
		} else {
			spec := alTail(p)
			res := xaJitSandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec))
			if alEqual(alAt(res, 0), alSym("ok")) {
				return alCat("OK ", xaUxdOneLine(formatSexp(alAt(res, 1))))
			} else {
				value := alAt(res, 1)
				return alCat("ERR ", xaUxdOneLine(func() any { if stringp(value) { return value }; return formatSexp(value) }()))
			}
		}
	}
}

// Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
// !caps: (!io !jit)
func xaUxdEvalWorker() any {
	return xaUxdRunEval(readLine())
}

// Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
func xaUxdEvalTcMode(line string) any {
	pres := xaStdParseLispTry(line)
	if (!(alEq(alAt(pres, 0), alSym("ok")))) {
		return nil
	} else {
		parsed := alAt(pres, 1)
		if (pairp(alHead(parsed)) &&
			(alTail(parsed) == nil) &&
			alEq(alHead(alHead(parsed)), alSym("eval"))) {
			v := xaNthSafe(7, alHead(parsed))
			if alEq(v, alSym("strict")) {
				return alSym("strict")
			} else if (!(v == nil)) {
				return true
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Inspect a raw daemon `(eval ...)` wire line to check whether its optional 8th element requests `--no-typecheck`.
func xaUxdEvalNoTcP(line string) bool {
	return alEq(xaUxdEvalTcMode(line), true)
}

// Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
// !caps: (!exec !net)
func xaUxdHandleEval(cfd any, line string) any {
	tcm := xaUxdEvalTcMode(line)
	cmd := func() any {
		if alEq(tcm, alSym("strict")) {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker"
		} else if (!(tcm == nil)) {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker"
		} else {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"
		}
	}()
	res := sysExec([]any{"/bin/sh", "-c", cmd}, alCat(line, "\n"))
	out := alHead(alTail(res))
	if (alEqual(alHead(res), 0) && (alLen(out) > 0) && (alLen(out) <= 262144)) {
		return xaUxdReplyClose(cfd, alCat(xaUxdOneLine(out), "\n"))
	} else {
		return xaUxdReplyClose(cfd, "ERR eval worker failed or exceeded a resource limit\n")
	}
}

// Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try` (`legacy-p`: this
// daemon also serves `elf`), read its sources and expand user macros: `(t req . forms)` or `(nil . err-msg)`.
// !caps: (!try !fs !jit)
func xaUxdPrepCompile(line string, fingerprint any, legacyP any) any {
	pres := xaStdParseLispTry(line)
	if (!(alEq(alAt(pres, 0), alSym("ok")))) {
		return alCons(nil, "parse error")
	} else {
		parsed := alAt(pres, 1)
		if (!(pairp(alHead(parsed)) &&
			(alTail(parsed) == nil) &&
			alEq(alHead(alHead(parsed)), alSym("compile-v2")))) {
			return alCons(nil, "bad compile request")
		} else {
			req := alHead(parsed)
			rres := xaTry(
				func() any {
					return xaUxdReadCompileReq(req, fingerprint, legacyP)
				},
			)
			if (!(alEqual(alAt(rres, 0), alSym("ok")))) {
				return alCons(nil, xaUxdErrText(alAt(rres, 1)))
			} else if (alHead(alAt(rres, 1)) == nil) {
				return alCons(nil, alTail(alAt(rres, 1)))
			} else {
				ures := xaExpandUserMacrosTry(alTail(alAt(rres, 1)))
				if (alHead(ures) == nil) {
					return ures
				} else {
					return alCons(true, alCons(req, alTail(ures)))
				}
			}
		}
	}
}

// Handle the backend-neutral daemon commands of one request line (`(ping)`, `(identity)`, `(flavor)` (the backend the
// daemon compiles: "elf" or "air-m4b"), `(eval ...)`, oversized and unknown requests reply and return t; `(quit)`
// replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
// !caps: (!exec !net)
func xaUxdDispatchControl(cfd any, line any, fingerprint any, flavor any) any {
	if alEqual(line, "(ping)") {
		_ = xaUxdReplyClose(cfd, "PONG\n")
		return true
	} else if alEqual(line, "(identity)") {
		_ = xaUxdReplyClose(cfd, alCat("PONG ", alCat(fingerprint, "\n")))
		return true
	} else if alEqual(line, "(flavor)") {
		_ = xaUxdReplyClose(cfd, alCat("FLAVOR ", alCat(flavor, "\n")))
		return true
	} else if alEqual(line, "(quit)") {
		_ = xaUxdReplyClose(cfd, "BYE\n")
		return nil
	} else if (alLen(line) > 65535) {
		_ = xaUxdReplyClose(cfd, "ERR daemon request too large\n")
		return true
	} else if alTruthy(stringEqAt(line, 0, "(eval ")) {
		_ = xaUxdHandleEval(cfd, line)
		return true
	} else if alTruthy(stringEqAt(line, 0, "(compile-v2 ")) {
		return alSym("compile")
	} else {
		_ = xaUxdReplyClose(cfd, "ERR unknown command\n")
		return true
	}
}

// Route one portable-daemon request: control and eval commands plus `air-m4b` compiles (an `elf` compile is refused,
// so the client falls back to a cold compile); returns nil after `(quit)`.
// !caps: (!exec !net !try !fs !jit)
func xaUxdDispatchAir(cfd any, line any, fingerprint any) any {
	ctl := xaUxdDispatchControl(cfd, line, fingerprint, "air-m4b")
	if (!(alEq(ctl, alSym("compile")))) {
		return ctl
	} else {
		pr := xaUxdPrepCompile(line, fingerprint, nil)
		_ = xaUxdReplyClose(
			cfd,
			func() any { if alTruthy(alHead(pr)) { return xaUxdCompileAirReply(alHead(alTail(pr)), alTail(alTail(pr))) }; return xaUxdErrLine(alTail(pr)) }(),
		)
		return true
	}
}

// Route one legacy-daemon request like `xa-uxd-dispatch-air`, also serving `elf` compiles against the lazily built
// legacy runtime prefix `pfx`; returns nil after `(quit)`, else the (possibly new) prefix boxed in a list.
// !caps: (!exec !net !try !fs !jit)
func xaUxdDispatch(cfd any, line any, pfx any, fingerprint any) any {
	ctl := xaUxdDispatchControl(cfd, line, fingerprint, "elf")
	if (ctl == nil) {
		return nil
	} else if (!(alEq(ctl, alSym("compile")))) {
		return []any{pfx}
	} else {
		pr := xaUxdPrepCompile(line, fingerprint, true)
		if (alHead(pr) == nil) {
			_ = xaUxdReplyClose(cfd, xaUxdErrLine(alTail(pr)))
			return []any{pfx}
		} else if alEqual(xaUxdReqBackend(alHead(alTail(pr))), "air-m4b") {
			_ = xaUxdReplyClose(cfd, xaUxdCompileAirReply(alHead(alTail(pr)), alTail(alTail(pr))))
			return []any{pfx}
		} else {
			return xaUxdCompileElfReply(cfd, alHead(alTail(pr)), alTail(alTail(pr)), pfx)
		}
	}
}

// Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
// !caps: (!net !fs)
func xaUxdShutdown(lfd any, sockPath any) any {
	_ = unixClose(lfd)
	_2 := sysUnlink(sockPath)
	return 0
}

// Accept loop of the portable warm daemon: serve one bounded request line per connection until `(quit)`.
// !caps: (!exec !net !try !fs !jit)
func xaUxdLoopAir(lfd any, sockPath any, fingerprint any) any {
	cfd := unixAccept(lfd)
	if (cfd == nil) {
		return xaUxdShutdown(lfd, sockPath)
	} else {
		line := unixReadLineBounded(cfd, 65535, 2000)
		if ((line == nil) || alEqual(alLen(line), 0)) {
			_ = unixClose(cfd)
			return xaUxdLoopAir(lfd, sockPath, fingerprint)
		} else if alTruthy(xaUxdDispatchAir(cfd, line, fingerprint)) {
			return xaUxdLoopAir(lfd, sockPath, fingerprint)
		} else {
			return xaUxdShutdown(lfd, sockPath)
		}
	}
}

// Accept loop of the legacy warm daemon, threading the lazily built legacy runtime prefix `pfx` between requests.
// !caps: (!exec !net !try !fs !jit)
func xaUxdLoop(lfd any, sockPath any, pfx any, fingerprint any) any {
	cfd := unixAccept(lfd)
	if (cfd == nil) {
		return xaUxdShutdown(lfd, sockPath)
	} else {
		line := unixReadLineBounded(cfd, 65535, 2000)
		if ((line == nil) || alEqual(alLen(line), 0)) {
			_ = unixClose(cfd)
			return xaUxdLoop(lfd, sockPath, pfx, fingerprint)
		} else {
			st := xaUxdDispatch(cfd, line, pfx, fingerprint)
			if (st == nil) {
				return xaUxdShutdown(lfd, sockPath)
			} else {
				return xaUxdLoop(lfd, sockPath, alHead(st), fingerprint)
			}
		}
	}
}

// Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
// !caps: !exec
func xaUxdSelfFingerprint() any {
	identity := sysExec(
		[]any{"/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""},
		"",
	)
	if (!(alEqual(alHead(identity), 0))) {
		panic("could not fingerprint running compiler")
	} else {
		fp := alHead(alTail(identity))
		return alSub(fp, 0, (alLen(fp) - 1))
	}
}

// Portable warm compiler daemon (`alien --backend air-m4b --daemon-start`): listens on `sock-path` and serves
// `air-m4b` compiles, evals and control requests with zero legacy x86-64 codegen.
// !caps: (!exec !net !try !fs !jit)
func xaUnixDaemonServeAir(sockPath any) any {
	fingerprint := xaUxdSelfFingerprint()
	lfd := unixListen(sockPath)
	if (lfd == nil) {
		panic(alCat("unix-listen failed: ", sockPath))
	} else {
		return xaUxdLoopAir(lfd, sockPath, fingerprint)
	}
}

// Legacy warm compiler daemon (`alien --daemon-start`): like `xa-unix-daemon-serve-air`, plus `elf` compiles against
// the legacy runtime prefix, built on the first `elf` request.
// !caps: (!exec !net !try !fs !jit)
func xaUnixDaemonServe(sockPath any) any {
	fingerprint := xaUxdSelfFingerprint()
	lfd := unixListen(sockPath)
	if (lfd == nil) {
		panic(alCat("unix-listen failed: ", sockPath))
	} else {
		return xaUxdLoop(lfd, sockPath, nil, fingerprint)
	}
}

// Tail-recursive generic list filter retaining elements satisfying `pred` in original order.
func xaCompFilterList[A any](pred XaCompPred[A], xs []A, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if alTruthy(pred(x)) {
			return xaCompFilterList(pred, alTail(xs), alCons(x, acc))
		} else {
			return xaCompFilterList(pred, alTail(xs), acc)
		}
	}
}

// Predicate recognizing embedded `xa-std-*` stdlib function names.
func xaCompStdFunnameP(nm string) bool {
	return ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "xa-std-"))
}

// Predicate recognizing non-stdlib (user/compiler) function names.
func xaCompUserFunnameP(nm string) bool {
	return (!alTruthy(xaCompStdFunnameP(nm)))
}

// Filter module function names to exclude embedded `xa-std-*` stdlib functions for Lean 4 IR export.
func xaFilterUserFunnames(names XaCompStrList, acc XaCompStrList) XaCompStrList {
	return xaCompFilterList(xaCompUserFunnameP, names, acc)
}

// Filter module function names to keep only embedded `xa-std-*` stdlib functions for Lean 4 IR export.
func xaFilterStdFunnames(names XaCompStrList, acc XaCompStrList) XaCompStrList {
	return xaCompFilterList(xaCompStdFunnameP, names, acc)
}

// Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
func xaLeanNat(n any) any {
	if (numberp(n) && (n >= 0)) {
		return alStr(n)
	} else {
		return "999"
	}
}

// Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
func xaLeanInt(n any) any {
	if (numberp(n) == nil) {
		return "18446744073709551616"
	} else if (n < 0) {
		return xaCat3("(", alStr(n), ")")
	} else {
		return alStr(n)
	}
}

// Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
func xaLeanPushInvalid(op any, acc any) any {
	return alCons(alCat(".invalidOp ", xaLeanNat(op)), acc)
}

// Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
func xaLeanPushBr(op any, lbl any, nextva any, tbl any, acc any) any {
	dst := xaSbGetVal(lbl, tbl)
	if (dst == nil) {
		return xaLeanPushInvalid(op, acc)
	} else {
		rel := (dst - nextva)
		return alCons(xaCat4(".branchRel ", xaLeanNat(op), " ", xaLeanInt(rel)), acc)
	}
}

// Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
func xaLeanPushBr8(op any, lbl any, nextva any, tbl any, acc any) any {
	dst := xaSbGetVal(lbl, tbl)
	if (dst == nil) {
		return xaLeanPushInvalid(op, acc)
	} else {
		rel := (dst - nextva)
		return alCons(xaCat4(".branchRel8 ", xaLeanNat(op), " ", xaLeanInt(rel)), acc)
	}
}

// Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
func xaLeanPushRegreg(op any, dst any, src any, acc any) any {
	return alCons(xaCat5(".regReg ", xaLeanNat(op), " ", xaLeanNat(dst), alCat(" ", xaLeanNat(src))), acc)
}

// Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
func xaLeanPushRegmem(op any, reg any, base any, disp any, acc any) any {
	p1 := xaCat5(".regMem ", xaLeanNat(op), " ", xaLeanNat(reg), " ")
	return alCons(xaCat4(p1, xaLeanNat(base), " ", xaLeanInt(disp)), acc)
}

// Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
// `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
func xaLeanPushMemimm(op any, base any, disp any, imm any, acc any) any {
	p1 := xaCat5(".memImm32 ", xaLeanNat(op), " ", xaLeanNat(base), " ")
	return alCons(xaCat4(p1, xaLeanInt(disp), " ", xaLeanInt(imm)), acc)
}

// Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
func xaLeanPushSib(op any, reg any, base any, idx any, scale any, disp any, acc any) any {
	p1 := xaCat5(".sibOp ", xaLeanNat(op), " ", xaLeanNat(reg), " ")
	p2 := xaCat5(xaLeanNat(base), " ", xaLeanNat(idx), " ", xaLeanNat(scale))
	return alCons(xaCat4(p1, p2, " ", xaLeanInt(disp)), acc)
}

// Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
func xaLeanPushVex(op any, dst any, src1 any, src2 any, acc any) any {
	p1 := xaCat5(".vexOp ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(xaCat4(p1, xaLeanNat(src1), " ", xaLeanNat(src2)), acc)
}

// Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
func xaLeanPushVeximm(op any, dst any, src any, imm8 any, acc any) any {
	p1 := xaCat5(".vexImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(xaCat4(p1, xaLeanNat(src), " ", xaLeanNat(imm8)), acc)
}

// Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
func xaLeanPushAluimm(op any, dst any, imm any, acc any) any {
	p1 := xaCat5(".aluImm32 ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(alCat(p1, xaLeanInt(imm)), acc)
}

// Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
func xaLeanPushShiftimm(op any, dst any, imm any, acc any) any {
	p1 := xaCat5(".shiftImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(alCat(p1, xaLeanInt(imm)), acc)
}

// Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
func xaLeanPushMovimm(dst any, imm any, acc any) any {
	return alCons(xaCat4(".movImm64 ", xaLeanNat(dst), " ", xaLeanInt(imm)), acc)
}

// Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations.
func xaLeanInstChecks(ins any, va any, tbl any, acc any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 21, 46, 48, 49, 50, 51, 52, 53, 54, 55, 68, 75, 103, 104, 105:
		return acc
	case 47:
		if (!(alTruthy(xaSbHasP(nth(1, ins), tbl)))) {
			return xaLeanPushInvalid(47, acc)
		} else {
			return acc
		}
	case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 78, 139, 79, 80, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 99, 100, 101, 102, 116, 117, 118, 119, 132, 133, 152, 153, 154, 156, 158, 159, 160, 163:
		return xaLeanPushRegreg(op, nth(1, ins), nth(2, ins), acc)
	case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135:
		return xaLeanPushRegmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 151:
		return xaLeanPushRegmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 4:
		return xaLeanPushMovimm(nth(1, ins), nth(2, ins), acc)
	case 142:
		return xaLeanPushMemimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 5:
		return xaLeanPushBr(5, nth(2, ins), (va + 6), tbl, acc)
	case 6:
		return xaLeanPushBr8(6, nth(2, ins), (va + 2), tbl, acc)
	case 7:
		return xaLeanPushBr(7, nth(1, ins), (va + 5), tbl, acc)
	case 8:
		return xaLeanPushBr8(8, nth(1, ins), (va + 2), tbl, acc)
	case 9:
		return xaLeanPushBr(9, nth(1, ins), (va + 5), tbl, acc)
	case 10, 11, 12, 13, 31, 32, 33, 70:
		return xaLeanPushAluimm(op, nth(1, ins), nth(2, ins), acc)
	case 15, 16:
		a1 := xaLeanPushRegreg(op, nth(1, ins), nth(1, ins), acc)
		return xaLeanPushBr(op, nth(2, ins), (va + 7), tbl, a1)
	case 17:
		a1 := xaLeanPushRegreg(17, nth(2, ins), nth(2, ins), acc)
		return xaLeanPushBr(17, nth(1, ins), (va + 7), tbl, a1)
	case 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67:
		return xaLeanPushRegreg(op, nth(1, ins), nth(1, ins), acc)
	case 20:
		return xaLeanPushAluimm(20, 0, nth(1, ins), acc)
	case 34, 35, 36:
		return xaLeanPushShiftimm(op, nth(1, ins), nth(2, ins), acc)
	case 40:
		return xaLeanPushSib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xaIdxDisp(ins), acc)
	case 41:
		return xaLeanPushSib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xaIdxDisp(ins), acc)
	case 42:
		return xaLeanPushSib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 120:
		return xaLeanPushSib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 43:
		return xaLeanPushSib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xaIdxDisp(ins), acc)
	case 44:
		return xaLeanPushSib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xaIdxDisp(ins), acc)
	case 45:
		return xaLeanPushSib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xaIdxDisp(ins), acc)
	case 71:
		return xaLeanPushAluimm(71, nth(2, ins), nth(1, ins), acc)
	case 76:
		return xaLeanPushRegreg(76, nth(2, ins), nth(3, ins), acc)
	case 77:
		a1 := xaLeanPushRegreg(77, nth(1, ins), nth(2, ins), acc)
		return xaLeanPushAluimm(77, nth(1, ins), nth(3, ins), a1)
	case 108, 109, 110, 113, 123, 124, 125, 129, 130, 131, 161, 162:
		return xaLeanPushVex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 112, 155, 157:
		return xaLeanPushVeximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	default:
		return xaLeanPushInvalid(op, acc)
	}
}

// Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
func xaLeanCollectIrRaw(insts any, pos any, vbase any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		va := alWrap((vbase + pos))
		nacc := xaLeanInstChecks(ins, va, tbl, acc)
		return xaLeanCollectIrRaw(alTail(insts), alWrap((pos + sz)), vbase, tbl, nacc)
	}
}

// Collect Lean 4 `RawEncCheck` items for an IR stream in forward instruction order.
func xaLeanCollectIrLoop(insts any, pos any, vbase any, tbl any, acc any) any {
	return reverse(xaLeanCollectIrRaw(insts, pos, vbase, tbl, acc))
}

// Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
func xaLeanCollectRtVexLoop(insts any, pos any, vbase any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		op := alHead(ins)
		if (((op >= 106) && (op <= 135)) ||
			(op == 142) ||
			((op >= 151) && (op <= 163)) ||
			((op >= 40) && (op <= 45))) {
			va := alWrap((vbase + pos))
			nacc := xaLeanInstChecks(ins, va, tbl, acc)
			return xaLeanCollectRtVexLoop(alTail(insts), alWrap((pos + sz)), vbase, tbl, nacc)
		} else {
			return xaLeanCollectRtVexLoop(alTail(insts), alWrap((pos + sz)), vbase, tbl, acc)
		}
	}
}

// Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
func xaLeanFmtItemsLoop(items any, first any, acc any) any {
	if (items == nil) {
		return xaJoinRev(alCons("  ]\n", acc))
	} else {
		pfx := func() any { if alTruthy(first) { return "  [ " }; return "  , " }()
		return xaLeanFmtItemsLoop(alTail(items), nil, alCons(xaCat3(pfx, alHead(items), "\n"), acc))
	}
}

// Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
func xaLeanFmtChecks(items any) any {
	if (items == nil) {
		return "  []\n"
	} else {
		return xaLeanFmtItemsLoop(items, true, nil)
	}
}

// Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
func xaLeanFormatLiveIr(items any) any {
	hdr := "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n"
	body := xaLeanFmtChecks(items)
	ftr := "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n"
	return xaCat3(hdr, body, ftr)
}

// Compile forms separating stdlib (`optstd`) and user (`optuser`) IR + `udata` for Lean 4 live-IR verification.
// !caps: (!jit !io !try)
func xaBuildUserIrForLean(forms any, o2 any) any {
	uforms := xaExpandUserMacros(forms)
	pforms := xaPrepForms(uforms)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	cflags := xaCflagsWithTc(nil, noTc, strictTc)
	mod0a := xaCmodNew()
	xcmo2 := func() any { if (alTruthy(o2) || (!(cflags == nil))) { return []any{o2, nil, nil, cflags} }; return nil }()
	mod0 := xaCmodUpd(mod0a, _o2, xcmo2)
	mod1 := xaScanTopLoopPre(pforms, mod0)
	mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil)), nil)
	_prety := func() any { if alTruthy(o2) { return xaO2PrecheckTypes(mod1s) }; return nil }()
	mod1t := func() any { if alTruthy(o2) { return nth(0, xaO2TransformModMresOpts(mod1s, nil, (!(_prety == nil)))) }; return mod1s }()
	mod1f := xaInferFixparams(mod1t)
	mod1ty := xaInferTypesMod(mod1f)
	inltbl := xaBuildInlineTblMod(mod1ty, o2)
	mod1b := xaCmodUpd(mod1ty, _inline, inltbl)
	allnames := xaCmodXcmfunord(mod1b)
	unames := xaFilterUserFunnames(allnames, nil)
	snames := func() any { if (unames == nil) { return nil }; return xaFilterStdFunnames(allnames, nil) }()
	cnames := func() any { if (unames == nil) { return allnames }; return unames }()
	mods1 := xaCompileDefunsLoop(snames, mod1b)
	mods2 := xaCompileLambdasLoop(mods1)
	mods3 := func() any { if (snames == nil) { return mods2 }; return xaEmitStdlibHooksIn(mods2) }()
	rawstd := xaAppendFast(reverse(xaCmodXcmcode(mods3)), reverse(xaCmodXcmcold(mods3)))
	optstd := xaPeepholeForMod(rawstd, mods3)
	modu0 := xaCmodUpd(mods3, _code, nil, _cold, nil)
	mod2 := xaCompileDefunsLoop(cnames, modu0)
	mod3 := xaCompileLambdasLoop(mod2)
	mod3h := func() any { if (snames == nil) { return xaEmitStdlibHooksIn(mod3) }; return mod3 }()
	mod4 := xaCompileInitProgram(mod3h)
	rawuser := xaAppendFast(reverse(xaCmodXcmcode(mod4)), reverse(xaCmodXcmcold(mod4)))
	optuser := xaPeepholeForMod(rawuser, mod4)
	udata := xaBuildUserData(mod4)
	return []any{optstd, optuser, udata}
}

// Relax full runtime, stdlib, user code, and data sections to compute exact VAs and emit a Lean 4 verification file.
// !caps: (!jit !io !try)
func xaDumpIrLeanCore(forms any, o2 any) any {
	pfx := xaRtBuildPrefix()
	rtrcode := alHead(pfx)
	rtend := nth(1, pfx)
	rttbl := nth(2, pfx)
	rtdata := nth(3, pfx)
	uir := xaBuildUserIrForLean(forms, o2)
	optstd := alHead(uir)
	optuser := nth(1, uir)
	udata := nth(2, uir)
	srel := xaRelaxCodeChunk(optstd, rtend, 4194304, rttbl)
	stdend := alHead(srel)
	tbls := nth(1, srel)
	urel := xaRelaxCodeChunk(optuser, stdend, 4194304, tbls)
	codeend := alHead(urel)
	tbl1 := nth(1, urel)
	rcode := nth(2, urel)
	rtnorm := xaNormInsts(rtdata)
	unorm := xaNormInsts(udata)
	dataoff := xaPageAlign(codeend)
	datavaddr := (4194304 + dataoff)
	p1rd := xaPass1Loop(rtnorm, 0, datavaddr, tbl1)
	rtdsz := alHead(p1rd)
	p1ud := xaPass1Loop(unorm, rtdsz, datavaddr, alTail(p1rd))
	datasz := alHead(p1ud)
	tbl2 := alTail(p1ud)
	bsspad := xaAlign8Pad(datasz)
	bssvaddr := ((datavaddr + datasz) + bsspad)
	fulltbl := xaLblPut("xa_bss_base", bssvaddr, tbl2)
	__th_1 := nil
	__th_2 := xaLeanCollectRtVexLoop(rtrcode, 176, 4194304, fulltbl, __th_1)
	__th_3 := xaLeanCollectIrRaw(rcode, stdend, 4194304, fulltbl, __th_2)
	__th_4 := xaLeanCollectIrRaw(unorm, rtdsz, datavaddr, fulltbl, __th_3)
	__th_5 := reverse(__th_4)
	return xaLeanFormatLiveIr(__th_5)
}

// Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O1`.
// !caps: (!jit !io !try)
func xaDumpIrLean(forms any) any {
	return xaDumpIrLeanCore(forms, nil)
}

// Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O2`.
// !caps: (!jit !io !try)
func xaDumpIrLeanO2(forms any) any {
	return xaDumpIrLeanCore(forms, true)
}

// Compile forms at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpIrLeanTo(forms any, outPath any) any {
	src := xaDumpIrLeanCore(forms, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Compile forms at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpIrLeanO2To(forms any, outPath any) any {
	src := xaDumpIrLeanCore(forms, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
func xaIrSexpEscLoop(s any, i any, start any, n any, acc any) any {
	if (i >= n) {
		if (acc == nil) {
			return xaCat3("\"", s, "\"")
		} else {
			tail := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return xaJoinRev(alCons("\"", tail))
		}
	} else {
		c := alAt(s, i)
		esc := func() any {
			__xar_case_k := c
			switch __xar_case_k {
			case 92:
				return "\\\\"
			case 34:
				return "\\\""
			case 10:
				return "\\n"
			case 13:
				return "\\r"
			case 9:
				return "\\t"
			default:
				return nil
			}
		}()
		if (esc == nil) {
			return xaIrSexpEscLoop(s, alWrap((i + 1)), start, n, acc)
		} else {
			a1 := func() any { if (acc == nil) { return alCons("\"", acc) }; return acc }()
			a2 := func() any { if (start < i) { return alCons(alSub(s, start, i), a1) }; return a1 }()
			return xaIrSexpEscLoop(s, alWrap((i + 1)), alWrap((i + 1)), n, alCons(esc, a2))
		}
	}
}

// Serialize a string as a double-quoted escaped S-expression literal.
func xaIrSexpEsc(s any) any {
	return xaIrSexpEscLoop(s, 0, 0, alLen(s), nil)
}

// Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
func xaIrSexpArg(v any) any {
	if numberp(v) {
		return alStr(v)
	} else if stringp(v) {
		return xaIrSexpEsc(v)
	} else if (v == nil) {
		return "nil"
	} else if alEq(v, true) {
		return "t"
	} else if symbolp(v) {
		return alStr(v)
	} else {
		return xaIrSexpEsc(alStr(v))
	}
}

// Format remaining operands of an instruction with 4+ arguments into an S-expression line.
func xaIrSexpArgsLoop(args any, acc any) any {
	if (args == nil) {
		return xaJoinRev(alCons(")\n", acc))
	} else {
		return xaIrSexpArgsLoop(alTail(args), alCons(xaIrSexpArg(alHead(args)), alCons(" ", acc)))
	}
}

// Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
func xaIrSexpInst(ins any) any {
	op := alHead(ins)
	if (op == 48) {
		arg := nth(1, ins)
		n := func() any {
			if stringp(arg) {
				return alLen(arg)
			} else if numberp(arg) {
				return arg
			} else {
				return 0
			}
		}()
		return xaCat3("(48 ", alStr(n), ")\n")
	} else {
		args := alTail(ins)
		if (args == nil) {
			return xaCat3("(", alStr(op), ")\n")
		} else {
			a0 := xaIrSexpArg(alHead(args))
			r1 := alTail(args)
			if (r1 == nil) {
				return xaCat5("(", alStr(op), " ", a0, ")\n")
			} else {
				a1 := xaIrSexpArg(alHead(r1))
				r2 := alTail(r1)
				if (r2 == nil) {
					return xaCat4(xaCat4("(", alStr(op), " ", a0), " ", a1, ")\n")
				} else {
					a2 := xaIrSexpArg(alHead(r2))
					r3 := alTail(r2)
					if (r3 == nil) {
						return xaCat4(xaCat4("(", alStr(op), " ", a0), xaCat3(" ", a1, " "), a2, ")\n")
					} else {
						return xaIrSexpArgsLoop(args, alCons(alStr(op), alCons("(", nil)))
					}
				}
			}
		}
	}
}

// Serialize a list of IR instructions into an S-expression list body.
func xaIrSexpListLoop(insts any, acc any) any {
	if (insts == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		return xaIrSexpListLoop(alTail(insts), alCons(xaIrSexpInst(alHead(insts)), acc))
	}
}

// Serialize an IR instruction sequence as a parenthesized S-expression list.
func xaIrSexpList(insts any) any {
	if (insts == nil) {
		return "()"
	} else {
		return xaIrSexpListLoop(insts, alCons("(\n", nil))
	}
}

// Build `(xa-ir-dump <o2?> <std-ir> <user-ir>)` S-expression text for differential and encoder tooling.
// !caps: (!jit !io !try)
func xaDumpIrSexpCore(forms any, o2 any) any {
	uir := xaBuildUserIrForLean(forms, o2)
	optstd := xaNormInsts(alHead(uir))
	optuser := xaNormInsts(nth(1, uir))
	flag := func() any { if alTruthy(o2) { return "t" }; return "nil" }()
	sstd := xaIrSexpList(optstd)
	susr := xaIrSexpList(optuser)
	return xaCat5(xaCat3("(xa-ir-dump ", flag, "\n"), sstd, "\n", susr, ")\n")
}

// Dump `-O1` compiled IR as S-expressions to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpIrSexpTo(forms any, outPath any) any {
	src := xaDumpIrSexpCore(forms, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Dump `-O2` compiled IR as S-expressions to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpIrSexpO2To(forms any, outPath any) any {
	src := xaDumpIrSexpCore(forms, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
func xaAssembleRawIrElf(codeinsts any) any {
	return xaEmitElfPacked(codeinsts, nil, 0)
}

// Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
// !caps: !fs-rw
func xaEmitRawIrGasTo(codeinsts any, outPath any) any {
	txt := xaEmitGas(codeinsts, nil, 0)
	_ = writeFile(outPath, txt)
	return "OK"
}

// Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
func xaEncChunkLen(ch any) any {
	if stringp(ch) {
		return alLen(ch)
	} else if (ch < 0) {
		return (0 - ch)
	} else {
		return alShr(ch, 56)
	}
}

// Sum the encoded byte lengths of all chunks produced for a single IR instruction.
func xaEncChunksLen(chs any, acc any) any {
	if (chs == nil) {
		return acc
	} else {
		return xaEncChunksLen(alTail(chs), (acc + xaEncChunkLen(alHead(chs))))
	}
}

// Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
func xaCheckEncSizesLoop(insts any, pos any, codeend any, tbl any, idx any) any {
	if (insts == nil) {
		if (!(alEqual(pos, codeend))) {
			panic(xaCat4("enc-size total mismatch: pos=", alStr(pos), " codeend=", alStr(codeend)))
		} else {
			return alCat("OK:", alStr(idx))
		}
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		va := (4194304 + pos)
		chs := xaEncInstRaw(ins, va, tbl, nil)
		actual := xaEncChunksLen(chs, 0)
		if (!(alEqual(actual, sz))) {
			panic(xaCat5(
	xaCat4("enc-size mismatch at idx=", alStr(idx), " op=", alStr(alHead(ins))),
	" expected=",
	alStr(sz),
	" actual=",
	alStr(actual),
))
		} else {
			return xaCheckEncSizesLoop(alTail(insts), (pos + sz), codeend, tbl, (idx + 1))
		}
	}
}

// Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
func xaCheckEncSizes(codeinsts any) any {
	ninsts := xaNormInsts(codeinsts)
	rel := xaRelaxCodeChunk(ninsts, 176, 4194304, nil)
	codeend := alHead(rel)
	tbl1 := nth(1, rel)
	rcode := nth(2, rel)
	return xaCheckEncSizesLoop(rcode, 176, codeend, tbl1, 0)
}

// Check whether an S-expression form is a `(defmacro ...)` definition.
func xaUmacFormIsDefmacroP(f any) any {
	return (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "defmacro"))
}

// Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
func xaUmacHasDefmacroLoop(stk any) any {
	if (pairp(stk) == nil) {
		return nil
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			return true
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f)))) {
			return xaUmacHasDefmacroLoop(xaModPushAny(alTail(alTail(f)), rem))
		} else {
			return xaUmacHasDefmacroLoop(rem)
		}
	}
}

// Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
func xaUmacHasDefmacroP(forms any) any {
	return xaUmacHasDefmacroLoop(forms)
}

// Push all elements of a vector literal onto a symbol-scanning worklist.
func xaUmacPushVec(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaUmacPushVec(v, (i + 1), n, alCons(alAt(v, i), stk))
	}
}

// Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
func xaUmacXamPfxP(s any) any {
	return ((alLen(s) >= 6) &&
		(alAt(s, 0) == 95) &&
		(alAt(s, 1) == 95) &&
		alEqual(alSub(stringDowncase(s), 0, 6), "__xam_"))
}

// Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
func xaUmacXamPreDigitsP(low any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(low, i)
		if alEqual(c, 95) {
			return ((i > 7) && ((i + 1) < n))
		} else if ((c >= 48) && (c <= 57)) {
			return xaUmacXamPreDigitsP(low, (i + 1), n)
		} else {
			return nil
		}
	}
}

// Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
func xaUmacXamPreP(s any) any {
	low := stringDowncase(s)
	n := alLen(low)
	return alAnd(
		(n >= 10),
		func() any {
			return alAnd(
				alEqual(alSub(low, 0, 7), "__xam_p"),
				func() any {
					return xaUmacXamPreDigitsP(low, 7, n)
				},
			)
		},
	)
}

// Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
func xaUmacXamBadP(s any, allowPre any) any {
	return alAnd(xaUmacXamPfxP(s), func() any { return ((allowPre == nil) || (xaUmacXamPreP(s) == nil)) })
}

// Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
func xaUmacChkNoXamIn(stk any, allowPre any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alTruthy(xaUmacXamBadP(alStr(e), allowPre)) {
				panic(alCat("Forbidden internal macro symbol in user code: ", alStr(e)))
			} else {
				return xaUmacChkNoXamIn(rem, allowPre)
			}
		} else if pairp(e) {
			return xaUmacChkNoXamIn(alCons(alHead(e), alCons(alTail(e), rem)), allowPre)
		} else if vecp(e) {
			return xaUmacChkNoXamIn(xaUmacPushVec(e, 0, alLen(e), rem), allowPre)
		} else {
			return xaUmacChkNoXamIn(rem, allowPre)
		}
	}
}

// Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
func xaUmacChkNoXamPreOnly(stk any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alTruthy(xaUmacXamPreP(alStr(e))) {
				panic(alCat("Forbidden internal macro symbol in user code: ", alStr(e)))
			} else {
				return xaUmacChkNoXamPreOnly(rem)
			}
		} else if pairp(e) {
			return xaUmacChkNoXamPreOnly(alCons(alHead(e), alCons(alTail(e), rem)))
		} else if vecp(e) {
			return xaUmacChkNoXamPreOnly(xaUmacPushVec(e, 0, alLen(e), rem))
		} else {
			return xaUmacChkNoXamPreOnly(rem)
		}
	}
}

// Reject every `__xam_*` symbol anywhere in user source before macro expansion.
func xaUmacChkNoXamLoop(stk any) any {
	return xaUmacChkNoXamIn(stk, nil)
}

// Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
func xaUmacCapAtomP(x any) any {
	return (symbolp(x) && (alLen(alStr(x)) > 1) && alEqual(alAt(alStr(x), 0), 33))
}

// Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
func xaUmacCapSpecP(x any) any {
	return alOr(
		xaUmacCapAtomP(x),
		func() any {
			return alAnd(pairp(x), func() any { return xaUmacCapAtomP(alHead(x)) })
		},
	)
}

// Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
func xaUmacReservedP(hn any) any {
	return (alEqual(hn, "nil") ||
		alEqual(hn, "t") ||
		alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "law") ||
		alEqual(hn, "bidi-law") ||
		alEqual(hn, "verify-theorem") ||
		alEqual(hn, "requires") ||
		alEqual(hn, "ensures") ||
		alEqual(hn, "decreases") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>") ||
		((alLen(hn) >= 5) && alEqual(alSub(hn, 0, 5), "__xa_")) ||
		((alLen(hn) >= 6) && alEqual(alSub(hn, 0, 6), "__xam_")) ||
		((alLen(hn) >= 7) && alEqual(alSub(hn, 0, 7), "xa-std-")) ||
		((alLen(hn) >= 8) && alEqual(alSub(hn, 0, 8), "xa-pvec-")))
}

// Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
func xaUmacParseParamsLoop(ps any, seen any, fixed any, mname any) any {
	if (ps == nil) {
		return alCons(reverse(fixed), nil)
	} else if symbolp(ps) {
		pn := stringDowncase(alStr(ps))
		if (alEqual(pn, "nil") ||
			alEqual(pn, "t") ||
			alEqual(pn, "&rest") ||
			alTruthy(xaUmacXamPfxP(pn)) ||
			alTruthy(xaChkBadBindP(pn, nil))) {
			panic(alCat("Invalid defmacro rest parameter in ", mname))
		} else if (!(xaAvlGet(pn, seen) == nil)) {
			panic(alCat("Duplicate defmacro parameter ", alCat(pn, alCat(" in ", mname))))
		} else {
			return alCons(reverse(fixed), ps)
		}
	} else if pairp(ps) {
		p := alHead(ps)
		tl := alTail(ps)
		if ((symbolp(p) == nil) || (p == nil) || alEq(p, true)) {
			panic(alCat("Invalid defmacro parameter in ", mname))
		} else {
			pn := stringDowncase(alStr(p))
			if alEqual(pn, "&rest") {
				if ((pairp(tl) == nil) ||
					(!(alTail(tl) == nil)) ||
					(symbolp(alHead(tl)) == nil) ||
					(alHead(tl) == nil) ||
					alEq(alHead(tl), true)) {
					panic(alCat("Malformed &rest parameter in defmacro ", mname))
				} else {
					rn := stringDowncase(alStr(alHead(tl)))
					if (alEqual(rn, "&rest") || alTruthy(xaUmacXamPfxP(rn)) || alTruthy(xaChkBadBindP(rn, nil))) {
						panic(alCat("Invalid &rest parameter name in defmacro ", mname))
					} else if (!(xaAvlGet(rn, seen) == nil)) {
						panic(alCat("Duplicate defmacro parameter ", alCat(rn, alCat(" in ", mname))))
					} else {
						return alCons(reverse(fixed), alHead(tl))
					}
				}
			} else if (alTruthy(xaUmacXamPfxP(pn)) || alTruthy(xaChkBadBindP(pn, nil))) {
				panic(alCat("Invalid defmacro parameter ", alCat(pn, alCat(" in ", mname))))
			} else if (!(xaAvlGet(pn, seen) == nil)) {
				panic(alCat("Duplicate defmacro parameter ", alCat(pn, alCat(" in ", mname))))
			} else {
				return xaUmacParseParamsLoop(tl, xaAvlPut(pn, true, seen), alCons(p, fixed), mname)
			}
		}
	} else {
		panic(alCat("Malformed parameter list in defmacro ", mname))
	}
}

// Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
func xaUmacGsPrefix(s any) any {
	if (symbolp(s) == nil) {
		return nil
	} else {
		st := alStr(s)
		n := alLen(st)
		if ((n >= 2) && alEqual(alAt(st, (n - 1)), 35)) {
			return alSub(st, 0, (n - 1))
		} else {
			return nil
		}
	}
}

// CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
func xaUmacRwGsEval(expr any, qqmode any, depth any, kstk any) any {
	if (pairp(expr) == nil) {
		if (alTruthy(qqmode) && alEqual(depth, 0)) {
			pfx := xaUmacGsPrefix(expr)
			if (pfx == nil) {
				return xaUmacRwGsCont(expr, kstk)
			} else {
				return xaUmacRwGsCont([]any{alSym("unquote"), []any{alSym("__xam_mg"), alSym("__xam_mid"), pfx}}, kstk)
			}
		} else {
			return xaUmacRwGsCont(expr, kstk)
		}
	} else if alTruthy(qqmode) {
		hd := alHead(expr)
		tl := alTail(expr)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if alEqual(depth, 0) {
				return xaUmacRwGsEval(
					alHead(tl),
					nil,
					0,
					alCons([]any{
						func() any { if alEqual(stringDowncase(alStr(hd)), "unquote-splicing") { return 3 }; return 2 }(),
						hd,
					}, kstk),
				)
			} else {
				return xaUmacRwGsEval(alHead(tl), true, (depth - 1), alCons([]any{2, hd}, kstk))
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaUmacRwGsEval(alHead(tl), true, (depth + 1), alCons([]any{2, hd}, kstk))
		} else {
			return xaUmacRwGsEval(hd, true, depth, alCons([]any{0, tl, true, depth}, kstk))
		}
	} else {
		hd := alHead(expr)
		tl := alTail(expr)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "quote") ||
				alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit"))) {
			return xaUmacRwGsCont(expr, kstk)
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaUmacRwGsEval(alHead(tl), true, 0, alCons([]any{2, hd}, kstk))
		} else {
			return xaUmacRwGsEval(hd, nil, 0, alCons([]any{0, tl, nil, 0}, kstk))
		}
	}
}

// Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
func xaUmacRwGsCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			return xaUmacRwGsEval(nth(1, fr), nth(2, fr), nth(3, fr), alCons([]any{1, val}, rem))
		} else if alEqual(kind, 1) {
			return xaUmacRwGsCont(alCons(nth(1, fr), val), rem)
		} else if alEqual(kind, 3) {
			return xaUmacRwGsCont([]any{nth(1, fr), []any{alSym("__xam_spl"), val}}, rem)
		} else {
			return xaUmacRwGsCont([]any{nth(1, fr), val}, rem)
		}
	}
}

// Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
func xaUmacParseMgIdLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if alEqual(c, 95) {
			if (i > 5) {
				return acc
			} else {
				return -1
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaUmacParseMgIdLoop(s, (i + 1), n, ((acc * 10) + (c - 48)))
		} else {
			return -1
		}
	}
}

// Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
func xaUmacMaxMgLoop(stk any, best any) any {
	if (stk == nil) {
		return best
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				if alEqual(alSub(s, 0, 5), "__mg_") {
					v := xaUmacParseMgIdLoop(s, 5, n, 0)
					return xaUmacMaxMgLoop(rem, func() any { if (v > best) { return v }; return best }())
				} else {
					return xaUmacMaxMgLoop(rem, best)
				}
			} else {
				return xaUmacMaxMgLoop(rem, best)
			}
		} else if pairp(x) {
			return xaUmacMaxMgLoop(alCons(alHead(x), alCons(alTail(x), rem)), best)
		} else if vecp(x) {
			return xaUmacMaxMgLoop(xaUmacPushVec(x, 0, alLen(x), rem), best)
		} else {
			return xaUmacMaxMgLoop(rem, best)
		}
	}
}

// Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
func xaUmacMgUniqLoop(stk any, seen any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				v := func() any { if alEqual(alSub(s, 0, 5), "__mg_") { return xaUmacParseMgIdLoop(s, 5, n, 0) }; return -1 }()
				if ((v >= 0) && (xaSbHasP(s, seen) == nil)) {
					return xaUmacMgUniqLoop(rem, xaAvlPut(s, true, seen), alCons(s, acc))
				} else {
					return xaUmacMgUniqLoop(rem, seen, acc)
				}
			} else {
				return xaUmacMgUniqLoop(rem, seen, acc)
			}
		} else if pairp(x) {
			return xaUmacMgUniqLoop(alCons(alHead(x), alCons(alTail(x), rem)), seen, acc)
		} else if vecp(x) {
			return xaUmacMgUniqLoop(xaUmacPushVec(x, 0, alLen(x), rem), seen, acc)
		} else {
			return xaUmacMgUniqLoop(rem, seen, acc)
		}
	}
}

// Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
func xaUmacListToAvl(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaUmacListToAvl(alTail(xs), xaAvlPut(alHead(xs), true, acc))
	}
}

// Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
func xaUmacMgIdsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				v := func() any { if alEqual(alSub(s, 0, 5), "__mg_") { return xaUmacParseMgIdLoop(s, 5, n, 0) }; return -1 }()
				return xaUmacMgIdsLoop(rem, func() any { if (v >= 0) { return alCons(s, acc) }; return acc }())
			} else {
				return xaUmacMgIdsLoop(rem, acc)
			}
		} else if pairp(x) {
			return xaUmacMgIdsLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else if vecp(x) {
			return xaUmacMgIdsLoop(xaUmacPushVec(x, 0, alLen(x), rem), acc)
		} else {
			return xaUmacMgIdsLoop(rem, acc)
		}
	}
}

// Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form.
func xaUmacAddStructOps(sname any, fields any, f any, hmap any) any {
	if (fields == nil) {
		return hmap
	} else {
		fl := alHead(fields)
		fn := stringDowncase(alStr(func() any { if pairp(fl) { return alHead(fl) }; return fl }()))
		__th_1 := hmap
		__th_2 := xaAvlPut(alCat(sname, alCat("-", fn)), f, __th_1)
		__th_3 := xaAvlPut(alCat(sname, alCat("-with-", fn)), f, __th_2)
		return xaUmacAddStructOps(sname, alTail(fields), f, __th_3)
	}
}

// Index generated ADT constructor variant names back to their defining `data` form.
func xaUmacAddDataOps(vars any, f any, hmap any) any {
	if (vars == nil) {
		return hmap
	} else {
		v := alHead(vars)
		vn := stringDowncase(alStr(func() any { if pairp(v) { return alHead(v) }; return v }()))
		h1 := xaAvlPut(vn, f, hmap)
		return xaUmacAddDataOps(alTail(vars), f, h1)
	}
}

// Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
func xaUmacIndexHelpersIn(forms any, vmap any, tmap any, allowPre any) any {
	if (forms == nil) {
		return alCons(vmap, tmap)
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(xaListLen(f) >= 4) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
				if (alTruthy(nth(2, sig)) || alTruthy(xaUmacXamBadP(nm, allowPre))) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					return xaUmacIndexHelpersIn(alTail(forms), xaAvlPut(nm, f, vmap), tmap, allowPre)
				}
			} else if (alEqual(hn, "type") &&
				alEqual(xaListLen(f), 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(tn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, xaAvlPut(tn, f, tmap), allowPre)
				}
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(sn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					tpset := xaStrListToAvl(nth(2, hinfo), nil)
					fields := xaMacStructFieldsInWith(f, nil, tpset)
					v1 := xaAvlPut(alCat("make-", sn), f, xaAvlPut(alCat(sn, "-p"), f, vmap))
					v2 := xaUmacAddStructOps(sn, fields, f, v1)
					t1 := xaAvlPut(sn, f, tmap)
					return xaUmacIndexHelpersIn(alTail(forms), v2, t1, allowPre)
				}
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(tn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					v1 := xaAvlPut(alCat(tn, "-p"), f, vmap)
					v2 := xaUmacAddDataOps(alTail(alTail(f)), f, v1)
					t1 := xaAvlPut(tn, f, tmap)
					return xaUmacIndexHelpersIn(alTail(forms), v2, t1, allowPre)
				}
			} else {
				return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
			}
		} else {
			return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
		}
	}
}

// Wrapper around `xa-umac-index-helpers-in` disallowing `__xam_p*` placeholder names.
func xaUmacIndexHelpers(forms any, vmap any) any {
	return xaUmacIndexHelpersIn(forms, vmap, nil, nil)
}

// Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
func xaUmacBindOneAvl(p any, lex any) any {
	s := func() any { if pairp(p) { return alHead(p) }; return p }()
	if (symbolp(s) && (!(s == nil))) {
		sn := stringDowncase(alStr(s))
		if alEqual(sn, "&rest") {
			return lex
		} else {
			return xaAvlPut(sn, true, lex)
		}
	} else {
		return lex
	}
}

// Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
func xaUmacBindPsAvl(ps any, lex any) any {
	if (ps == nil) {
		return lex
	} else if pairp(ps) {
		return xaUmacBindPsAvl(alTail(ps), xaUmacBindOneAvl(alHead(ps), lex))
	} else {
		return xaUmacBindOneAvl(ps, lex)
	}
}

// Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
// a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
func xaUmacPatLexAvl(stk any, lex any) any {
	if (stk == nil) {
		return lex
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || alEq(p, true) || numberp(p) || stringp(p)) {
			return xaUmacPatLexAvl(rem, lex)
		} else if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if alEqual(sn, "_") {
				return xaUmacPatLexAvl(rem, lex)
			} else {
				return xaUmacPatLexAvl(rem, xaAvlPut(sn, true, lex))
			}
		} else if pairp(p) {
			if (symbolp(alHead(p)) &&
				(alEqual(stringDowncase(alStr(alHead(p))), "quote") ||
					alEqual(stringDowncase(alStr(alHead(p))), "__xa_vec_lit"))) {
				return xaUmacPatLexAvl(rem, lex)
			} else {
				return xaUmacPatLexAvl(xaModPushAny(alTail(p), rem), lex)
			}
		} else {
			return xaUmacPatLexAvl(rem, lex)
		}
	}
}

// Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
// `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
func xaUmacClausePatLexAvl(pat any, lex any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return lex
	} else {
		return xaUmacPatLexAvl([]any{pat}, lex)
	}
}

// Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
func xaUmacPushLexList(xs any, lex any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaUmacPushLexList(alTail(xs), lex, alCons(alCons(alHead(xs), lex), stk))
	} else {
		return alCons(alCons(xs, lex), stk)
	}
}

// Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
func xaUmacPushQqUnq(stk any, lex any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaUmacPushQqUnq(rem, lex, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaUmacPushQqUnq(rem, lex, alCons(alCons(alHead(tl), lex), out))
				} else {
					return xaUmacPushQqUnq(alCons(alCons(alHead(tl), (d - 1)), rem), lex, out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaUmacPushQqUnq(alCons(alCons(alHead(tl), (d + 1)), rem), lex, out)
			} else {
				return xaUmacPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), lex, out)
			}
		}
	}
}

// Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
func xaUmacScanLetBnds(bnds any, lex any, blex any, isSt any, stk any) any {
	if (pairp(bnds) == nil) {
		return alCons(stk, blex)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			s1 := alCons(alCons(nth(1, b), func() any { if alTruthy(isSt) { return blex }; return lex }()), stk)
			nb := xaUmacBindOneAvl(alHead(b), blex)
			return xaUmacScanLetBnds(alTail(bnds), lex, nb, isSt, s1)
		} else {
			nb := func() any { if pairp(b) { return xaUmacBindOneAvl(alHead(b), blex) }; return xaUmacBindOneAvl(b, blex) }()
			return xaUmacScanLetBnds(alTail(bnds), lex, nb, isSt, stk)
		}
	}
}

// Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
func xaUmacScanCaseCls(cls any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaUmacScanCaseCls(alTail(cls), lex, xaUmacPushLexList(alTail(cl), lex, stk))
		} else {
			return xaUmacScanCaseCls(alTail(cls), lex, stk)
		}
	}
}

// Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
func xaUmacPushPatCtors(pstk any, lex any, stk any) any {
	if (pstk == nil) {
		return stk
	} else {
		p := alHead(pstk)
		rem := alTail(pstk)
		if (pairp(p) == nil) {
			return xaUmacPushPatCtors(rem, lex, stk)
		} else {
			hd := alHead(p)
			if (symbolp(hd) == nil) {
				return xaUmacPushPatCtors(rem, lex, stk)
			} else {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaUmacPushPatCtors(rem, lex, stk)
				} else if (alEqual(hn, "or") ||
					alEqual(hn, "cons") ||
					alEqual(hn, "list") ||
					alEqual(hn, "vec") ||
					alEqual(hn, "and") ||
					alEqual(hn, "as")) {
					return xaUmacPushPatCtors(xaModPushAny(alTail(p), rem), lex, stk)
				} else {
					return xaUmacPushPatCtors(xaModPushAny(alTail(p), rem), lex, alCons(alCons(hd, lex), stk))
				}
			}
		}
	}
}

// Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
func xaUmacScanMatchCls(cls any, isrecv any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaUmacScanMatchCls(alTail(cls), isrecv, lex, stk)
		} else {
			pat := alHead(cl)
			crem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				return xaUmacScanMatchCls(
					alTail(cls),
					isrecv,
					lex,
					alCons(alCons(nth(1, pat), lex), xaUmacPushLexList(crem, lex, stk)),
				)
			} else {
				nlex := xaUmacClausePatLexAvl(pat, lex)
				stk1 := xaUmacPushPatCtors([]any{pat}, lex, xaUmacPushLexList(crem, nlex, stk))
				return xaUmacScanMatchCls(alTail(cls), isrecv, lex, stk1)
			}
		}
	}
}

// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
func xaUmacScanEvalSyms(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		lex := alTail(it)
		if symbolp(e) {
			sn := stringDowncase(alStr(e))
			if (!(xaAvlGet(sn, lex) == nil)) {
				return xaUmacScanEvalSyms(rem, out)
			} else {
				return xaUmacScanEvalSyms(rem, alCons(sn, out))
			}
		} else if (pairp(e) == nil) {
			return xaUmacScanEvalSyms(rem, out)
		} else if (symbolp(alHead(e)) == nil) {
			return xaUmacScanEvalSyms(xaUmacPushLexList(e, lex, rem), out)
		} else {
			hd := alHead(e)
			args := alTail(e)
			hn := stringDowncase(alStr(alHead(e)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaUmacScanEvalSyms(rem, out)
			} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
				return xaUmacScanEvalSyms(xaUmacPushQqUnq([]any{alCons(alHead(args), 0)}, lex, rem), out)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(args)) {
				pr := xaUmacScanLetBnds(alHead(args), lex, lex, alEqual(hn, "let*"), rem)
				return xaUmacScanEvalSyms(xaUmacPushLexList(alTail(args), alTail(pr), alHead(pr)), out)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(args) && pairp(alTail(args))) {
				nlex := xaUmacBindPsAvl(alHead(args), lex)
				return xaUmacScanEvalSyms(
					alCons(alCons(nth(1, args), lex), xaUmacPushLexList(alTail(alTail(args)), nlex, rem)),
					out,
				)
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				nlex := xaUmacBindPsAvl(alHead(args), lex)
				return xaUmacScanEvalSyms(xaUmacPushLexList(alTail(args), nlex, rem), out)
			} else if (alEqual(hn, "case") && pairp(args)) {
				return xaUmacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xaUmacScanCaseCls(alTail(args), lex, rem)),
					out,
				)
			} else if (alEqual(hn, "match") && pairp(args)) {
				return xaUmacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xaUmacScanMatchCls(alTail(args), nil, lex, rem)),
					out,
				)
			} else if alEqual(hn, "recv-match") {
				return xaUmacScanEvalSyms(xaUmacScanMatchCls(args, true, lex, rem), out)
			} else {
				return xaUmacScanEvalSyms(alCons(alCons(hd, lex), xaUmacPushLexList(args, lex, rem)), out)
			}
		}
	}
}

// Check whether any symbol in a list matches an active macro name in `mset`.
func xaUmacSymsHitMsetP(syms any, mset any) any {
	if (syms == nil) {
		return nil
	} else if (!(xaAvlGet(alHead(syms), mset) == nil)) {
		return true
	} else {
		return xaUmacSymsHitMsetP(alTail(syms), mset)
	}
}

// Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
func xaUmacAllSymsLoop(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xaUmacAllSymsLoop(rem, alCons(stringDowncase(alStr(e)), out))
		} else if pairp(e) {
			return xaUmacAllSymsLoop(alCons(alHead(e), alCons(alTail(e), rem)), out)
		} else if vecp(e) {
			return xaUmacAllSymsLoop(xaUmacPushVec(e, 0, alLen(e), rem), out)
		} else {
			return xaUmacAllSymsLoop(rem, out)
		}
	}
}

// Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
func xaUmacTagTypeSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaUmacTagTypeSyms(alTail(syms), alCons(alCons(true, alHead(syms)), acc))
	}
}

// Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
func xaUmacTagValSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaUmacTagValSyms(alTail(syms), alCons(alCons(nil, alHead(syms)), acc))
	}
}

// Collect type-namespace symbols referenced in a `struct` definition's field annotations.
func xaUmacStructFieldTypeSyms(fields any, acc any) any {
	if (pairp(fields) == nil) {
		return acc
	} else {
		fl := alHead(fields)
		if (pairp(fl) && pairp(alTail(fl))) {
			return xaUmacStructFieldTypeSyms(
				alTail(fields),
				xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(1, fl)}, nil), acc),
			)
		} else {
			return xaUmacStructFieldTypeSyms(alTail(fields), acc)
		}
	}
}

// Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
func xaUmacDataVarTypeSyms(vars any, acc any) any {
	if (pairp(vars) == nil) {
		return acc
	} else {
		v := alHead(vars)
		if (pairp(v) && pairp(alTail(v))) {
			return xaUmacDataVarTypeSyms(alTail(vars), xaUmacStructFieldTypeSyms(alTail(v), acc))
		} else {
			return xaUmacDataVarTypeSyms(alTail(vars), acc)
		}
	}
}

// Collect type-namespace symbols referenced in a function's parameter type annotations.
func xaUmacParamTypeSyms(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p))) {
			return xaUmacParamTypeSyms(
				alTail(ps),
				xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(1, p)}, nil), acc),
			)
		} else {
			return xaUmacParamTypeSyms(alTail(ps), acc)
		}
	}
}

// Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
func xaUmacParamRefEvals(ps any, lex any, stk any) any {
	if (pairp(ps) == nil) {
		return stk
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			return xaUmacParamRefEvals(alTail(ps), lex, alCons(alCons(nth(2, p), lex), stk))
		} else {
			return xaUmacParamRefEvals(alTail(ps), lex, stk)
		}
	}
}

// Check whether a return type annotation carries a refinement predicate.
func xaUmacRetRefP(rt any) any {
	return (!(alTail(xaSplitRetRefinementIn(rt, nil, nil)) == nil))
}

// Collect type-namespace symbols referenced inside a return-type annotation.
func xaUmacRetTypeSyms(rt any, acc any) any {
	return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{rt}, nil), acc)
}

// Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
func xaUmacRetRefEvals(rt any, lex any, stk any) any {
	if alTruthy(xaUmacRetRefP(rt)) {
		return alCons(alCons(nth(1, rt), xaAvlPut("result", true, lex)), stk)
	} else {
		return stk
	}
}

// Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
func xaUmacFilterDataSyms(syms any, vmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		hit := xaAvlGet(nm, vmap)
		if ((!(hit == nil)) &&
			pairp(alTail(hit)) &&
			symbolp(alHead(alTail(hit))) &&
			alEqual(stringDowncase(alStr(alHead(alTail(hit)))), "data")) {
			return xaUmacFilterDataSyms(alTail(syms), vmap, alCons(alCons(nil, nm), acc))
		} else {
			return xaUmacFilterDataSyms(alTail(syms), vmap, acc)
		}
	}
}

// Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
func xaUmacHelperExtraSyms(hf any, vmap any) any {
	hhd := stringDowncase(alStr(alHead(hf)))
	if (alEqual(hhd, "struct") || alEqual(hhd, "defstruct")) {
		return xaUmacStructFieldTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "data") {
		return xaUmacDataVarTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "type") {
		return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(2, hf)}, nil), nil)
	} else if (alEqual(hhd, "def") ||
		alEqual(hhd, "defun") ||
		alEqual(hhd, "def-") ||
		alEqual(hhd, "defun-local")) {
		sig := xaSplitDefunSig(alTail(alTail(alTail(hf))))
		hlex := xaUmacBindPsAvl(nth(2, hf), nil)
		ts1 := xaUmacParamTypeSyms(nth(2, hf), nil)
		ts2 := func() any { if alTruthy(alHead(sig)) { return xaUmacRetTypeSyms(nth(1, sig), ts1) }; return ts1 }()
		rstk0 := xaUmacParamRefEvals(nth(2, hf), hlex, nil)
		rstk := func() any { if alTruthy(alHead(sig)) { return xaUmacRetRefEvals(nth(1, sig), hlex, rstk0) }; return rstk0 }()
		rsyms := xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, nil), ts2)
		hbody := nth(4, sig)
		return xaUmacFilterDataSyms(xaUmacAllSymsLoop([]any{hbody}, nil), vmap, rsyms)
	} else {
		return nil
	}
}

// Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
func xaUmacReachLoop(todo any, vmap any, tmap any, allMset any, vseen any, tseen any, formsAcc any) any {
	if (todo == nil) {
		return alCons(true, formsAcc)
	} else {
		it := alHead(todo)
		isTreq := alHead(it)
		nm := alTail(it)
		rem := alTail(todo)
		if alTruthy(isTreq) {
			if (!(xaAvlGet(nm, tseen) == nil)) {
				return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc)
			} else {
				hit := xaAvlGet(nm, tmap)
				if (hit == nil) {
					return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, xaAvlPut(nm, true, tseen), formsAcc)
				} else {
					hf := alTail(hit)
					hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
					already := (!(xaAvlGet(hnm0, tseen) == nil))
					tseen1 := xaAvlPut(nm, true, xaAvlPut(hnm0, true, tseen))
					facc1 := func() any { if alTruthy(already) { return formsAcc }; return alCons(hf, formsAcc) }()
					hsyms := func() any { if alTruthy(already) { return nil }; return xaUmacHelperExtraSyms(hf, vmap) }()
					return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen, tseen1, facc1)
				}
			}
		} else if (!(xaAvlGet(nm, allMset) == nil)) {
			return alCons(nil, nil)
		} else if (!(xaAvlGet(nm, vseen) == nil)) {
			return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc)
		} else {
			hit := xaAvlGet(nm, vmap)
			if (hit == nil) {
				return xaUmacReachLoop(rem, vmap, tmap, allMset, xaAvlPut(nm, true, vseen), tseen, formsAcc)
			} else {
				hf := alTail(hit)
				hhd := stringDowncase(alStr(alHead(hf)))
				isType := (alEqual(hhd, "struct") ||
					alEqual(hhd, "defstruct") ||
					alEqual(hhd, "data") ||
					alEqual(hhd, "type"))
				hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
				vseen1 := func() any { if alTruthy(isType) { return xaAvlPut(nm, true, vseen) }; return xaAvlPut(nm, true, xaAvlPut(hnm0, true, vseen)) }()
				tseen1 := func() any { if alTruthy(isType) { return xaAvlPut(hnm0, true, tseen) }; return tseen }()
				already := func() any { if alTruthy(isType) { return (!(xaAvlGet(hnm0, tseen) == nil)) }; return (!(xaAvlGet(hnm0, vseen) == nil)) }()
				facc1 := func() any { if alTruthy(already) { return formsAcc }; return alCons(hf, formsAcc) }()
				isDef := (alEqual(hhd, "def") ||
					alEqual(hhd, "defun") ||
					alEqual(hhd, "def-") ||
					alEqual(hhd, "defun-local"))
				hbody := func() any { if (alTruthy(isDef) && (already == nil)) { return nth(4, xaSplitDefunSig(alTail(alTail(alTail(hf))))) }; return nil }()
				hlex := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacBindPsAvl(nth(2, hf), nil) }; return nil }()
				hsyms0 := func() any { if alTruthy(already) { return nil }; return xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, nil), nil), nil) }()
				hsyms1 := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacFilterTypeSyms(xaUmacAllSymsLoop([]any{hbody}, nil), tmap, hsyms0) }; return hsyms0 }()
				hsyms := func() any { if alTruthy(already) { return nil }; return xaRevPrepend(xaUmacHelperExtraSyms(hf, vmap), hsyms1) }()
				return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen1, tseen1, facc1)
			}
		}
	}
}

// Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
func xaUmacMergeHelpers(hfs any, hseen any, acc any) any {
	if (hfs == nil) {
		return alCons(hseen, acc)
	} else {
		hf := alHead(hfs)
		hhd := stringDowncase(alStr(alHead(hf)))
		isType := (alEqual(hhd, "struct") ||
			alEqual(hhd, "defstruct") ||
			alEqual(hhd, "data") ||
			alEqual(hhd, "type"))
		hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
		vs := alHead(hseen)
		ts := alTail(hseen)
		if alTruthy(isType) {
			if (!(xaAvlGet(hnm0, ts) == nil)) {
				return xaUmacMergeHelpers(alTail(hfs), hseen, acc)
			} else {
				return xaUmacMergeHelpers(alTail(hfs), alCons(vs, xaAvlPut(hnm0, true, ts)), alCons(hf, acc))
			}
		} else if (!(xaAvlGet(hnm0, vs) == nil)) {
			return xaUmacMergeHelpers(alTail(hfs), hseen, acc)
		} else {
			return xaUmacMergeHelpers(alTail(hfs), alCons(xaAvlPut(hnm0, true, vs), ts), alCons(hf, acc))
		}
	}
}

// Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
func xaUmacCollectMacros(forms any, mset any, macs any) any {
	if (forms == nil) {
		return alCons(mset, reverse(macs))
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					return xaUmacCollectMacros(alTail(forms), xaAvlPut(mnm, true, mset), alCons(f, macs))
				}
			}
		} else {
			return xaUmacCollectMacros(alTail(forms), mset, macs)
		}
	}
}

// Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
func xaUmacFilterTypeSyms(syms any, tmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		if (!(xaAvlGet(nm, tmap) == nil)) {
			return xaUmacFilterTypeSyms(alTail(syms), tmap, alCons(alCons(true, nm), acc))
		} else {
			return xaUmacFilterTypeSyms(alTail(syms), tmap, acc)
		}
	}
}

// Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
func xaUmacSplitReady(macs any, allMset any, vmap any, tmap any, ready any, defer_ any, hseen any, hacc any) any {
	if (macs == nil) {
		return []any{reverse(ready), reverse(defer_), reverse(hacc)}
	} else {
		mf := alHead(macs)
		body := alTail(alTail(alTail(mf)))
		mlex := xaUmacBindPsAvl(nth(2, mf), nil)
		allS := xaUmacAllSymsLoop([]any{body}, nil)
		bsyms0 := xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, nil), nil), nil)
		bsyms1 := xaUmacFilterDataSyms(allS, vmap, bsyms0)
		bsyms := xaUmacFilterTypeSyms(allS, tmap, bsyms1)
		rr := xaUmacReachLoop(bsyms, vmap, tmap, allMset, nil, nil, nil)
		if (alHead(rr) == nil) {
			return xaUmacSplitReady(alTail(macs), allMset, vmap, tmap, ready, alCons(mf, defer_), hseen, hacc)
		} else {
			mg := xaUmacMergeHelpers(alTail(rr), hseen, hacc)
			return xaUmacSplitReady(
				alTail(macs),
				allMset,
				vmap,
				tmap,
				alCons(mf, ready),
				defer_,
				alHead(mg),
				alTail(mg),
			)
		}
	}
}

// Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
func xaUmacBuildBnds(fixed any, restSym any, idx any, acc any) any {
	if (fixed == nil) {
		return reverse(func() any { if (restSym == nil) { return acc }; return alCons([]any{restSym, []any{alSym("__xam_drop"), idx, alSym("__xam_args")}}, acc) }())
	} else {
		return xaUmacBuildBnds(
			alTail(fixed),
			restSym,
			(idx + 1),
			alCons([]any{alHead(fixed), []any{alSym("nth"), idx, alSym("__xam_args")}}, acc),
		)
	}
}

// Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
func xaUmacCompileOne(idx any, mf any) any {
	mname := stringDowncase(alStr(nth(1, mf)))
	ps := xaUmacParseParamsLoop(nth(2, mf), nil, nil, mname)
	fixed := alHead(ps)
	restSym := alTail(ps)
	nfix := xaListLen(fixed)
	rawBody := alTail(alTail(alTail(mf)))
	body0 := func() any { if (alTail(rawBody) == nil) { return alHead(rawBody) }; return alCons(alSym("progn"), rawBody) }()
	body1 := xaUmacRwGsEval(body0, nil, 0, nil)
	bnds := xaUmacBuildBnds(fixed, restSym, 0, nil)
	inner := func() any { if (bnds == nil) { return body1 }; return []any{alSym("let"), bnds, body1} }()
	chk := func() any {
		if (restSym == nil) {
			return []any{
				alSym("if"),
				[]any{
					alSym("not"),
					[]any{alSym("fx="), []any{alSym("__xam_len"), alSym("__xam_args"), 0}, nfix},
				},
				[]any{
					alSym("error"),
					alCat("Macro ", alCat(mname, alCat(" expects ", alCat(alStr(nfix), " arg(s)")))),
				},
				inner,
			}
		} else {
			return []any{
				alSym("if"),
				[]any{alSym("fx<"), []any{alSym("__xam_len"), alSym("__xam_args"), 0}, nfix},
				[]any{
					alSym("error"),
					alCat("Macro ", alCat(mname, alCat(" expects at least ", alCat(alStr(nfix), " arg(s)")))),
				},
				inner,
			}
		}
	}()
	fnSym := alSym(alCat("__xam_m", alStr(idx)))
	return []any{alSym("def"), fnSym, []any{alSym("__xam_args"), alSym("__xam_mid")}, chk}
}

// Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, and `__xam_defids` dispatchers.
func xaUmacCompileReady(ready any, idx any, fnsAcc any, dispAcc any, isAcc any, idsAcc any) any {
	if (ready == nil) {
		isFn := []any{alSym("def"), alSym("__xam_is"), []any{alSym("h")}, alCons(alSym("or"), reverse(isAcc))}
		dispFn := []any{
			alSym("def"),
			alSym("__xam_call"),
			[]any{alSym("h"), alSym("a"), alSym("m")},
			alCons(alSym("cond"), reverse(alCons([]any{true, []any{alSym("error"), []any{alSym("cat"), "Unknown macro: ", alSym("h")}}}, dispAcc))),
		}
		idsFn := []any{
			alSym("def"),
			alSym("__xam_defids"),
			[]any{alSym("h")},
			alCons(alSym("cond"), reverse(alCons([]any{true, nil}, idsAcc))),
		}
		return xaAppendFast(reverse(fnsAcc), []any{isFn, dispFn, idsFn})
	} else {
		mf := alHead(ready)
		mname := stringDowncase(alStr(nth(1, mf)))
		fnSym := alSym(alCat("__xam_m", alStr(idx)))
		fdef := xaUmacCompileOne(idx, mf)
		dcl := []any{[]any{alSym("equal"), alSym("h"), mname}, []any{fnSym, alSym("a"), alSym("m")}}
		icl := []any{alSym("equal"), alSym("h"), mname}
		mids := xaUmacMgIdsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
		idcl := []any{[]any{alSym("equal"), alSym("h"), mname}, []any{alSym("quote"), mids}}
		return xaUmacCompileReady(
			alTail(ready),
			(idx + 1),
			alCons(fdef, fnsAcc),
			alCons(dcl, dispAcc),
			alCons(icl, isAcc),
			alCons(idcl, idsAcc),
		)
	}
}

// Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
func xaUmacWalkerSrc() any {
	return xaJoinRev(
		func() any {
			__th_1 := nil
			__th_2 := alCons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1)
			__th_3 := alCons("(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n", __th_2)
			__th_4 := alCons("(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n", __th_3)
			__th_5 := alCons("(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n", __th_4)
			__th_6 := alCons("(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n", __th_5)
			__th_7 := alCons("(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n", __th_6)
			__th_8 := alCons("(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n", __th_7)
			__th_9 := alCons("(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n", __th_8)
			__th_10 := alCons("(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n", __th_9)
			__th_11 := alCons("(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n", __th_10)
			__th_12 := alCons("(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) (t (__xam_chk_out_l rem args mid am hn gm))))))\n", __th_11)
			__th_13 := alCons("(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n", __th_12)
			__th_14 := alCons("(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n", __th_13)
			__th_15 := alCons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_14)
			__th_16 := alCons("(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n", __th_15)
			__th_17 := alCons("(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n", __th_16)
			__th_18 := alCons("(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n", __th_17)
			__th_19 := alCons("(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n", __th_18)
			__th_20 := alCons("(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n", __th_19)
			__th_21 := alCons("(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n", __th_20)
			__th_22 := alCons("(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n", __th_21)
			__th_23 := alCons("(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n", __th_22)
			__th_24 := alCons("(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n", __th_23)
			__th_25 := alCons("(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n", __th_24)
			__th_26 := alCons("(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", __th_25)
			__th_27 := alCons("(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", __th_26)
			__th_28 := alCons("(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n", __th_27)
			__th_29 := alCons("(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n", __th_28)
			__th_30 := alCons("(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n", __th_29)
			__th_31 := alCons("(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (__xam_ev_list (cdr args) (__xam_bind_ps (car args) lex) mid tot (cons (list 1 (list hd (car args))) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n", __th_30)
			__th_32 := alCons("(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n", __th_31)
			__th_33 := alCons("(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n", __th_32)
			__th_34 := alCons("(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n", __th_33)
			__th_35 := alCons("(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n", __th_34)
			__th_36 := alCons("(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n", __th_35)
			__th_37 := alCons("(def __xam_tctor_p (x) (and (pairp x) (symbolp (car x)) (let ((hn (string-downcase (str (car x))))) (or (equal hn \"vec\") (equal hn \"list\") (equal hn \"values\") (equal hn \"fn\") (equal hn \"struct\")))))\n", __th_36)
			__th_38 := alCons("(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (symbolp t0) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"struct\")) nil) ((or (equal ts \"list\") (equal ts \"vec\")) (or (__xam_has_res_l (list p0)) (not (__xam_tctor_p p0)))) (t t))) t)) nil))\n", __th_37)
			__th_39 := alCons("(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n", __th_38)
			__th_40 := alCons("(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"export\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n", __th_39)
			__th_41 := alCons("(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n", __th_40)
			return alCons("(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n", __th_41)
		}(),
	)
}

// Build an AVL set of lowercase macro names ready to expand in the current wave.
func xaUmacReadySet(ready any, acc any) any {
	if (ready == nil) {
		return acc
	} else {
		mn := stringDowncase(alStr(nth(1, alHead(ready))))
		return xaUmacReadySet(alTail(ready), xaAvlPut(mn, true, acc))
	}
}

// Scan one cdr spine for macro name mentions, queuing only nested pairs.
func xaUmacMentionsSpine(x any, rem any, rset any) any {
	if pairp(x) {
		hd := alHead(x)
		if pairp(hd) {
			return xaUmacMentionsSpine(hd, alCons(alTail(x), rem), rset)
		} else if (symbolp(hd) && alTruthy(xaSbHasP(stringDowncase(alStr(hd)), rset))) {
			return true
		} else {
			return xaUmacMentionsSpine(alTail(x), rem, rset)
		}
	} else if (symbolp(x) && alTruthy(xaSbHasP(stringDowncase(alStr(x)), rset))) {
		return true
	} else {
		return xaUmacMentionsAny(rem, rset)
	}
}

// Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
func xaUmacMentionsAny(stk any, rset any) any {
	if (stk == nil) {
		return nil
	} else {
		return xaUmacMentionsSpine(alHead(stk), alTail(stk), rset)
	}
}

// Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
func xaUmacPartition(forms any, rset any, idx any, skel any, work any) any {
	if (forms == nil) {
		return alCons(reverse(skel), reverse(work))
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "defmacro") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(xaAvlGet(stringDowncase(alStr(nth(1, f))), rset) == nil))) {
			return xaUmacPartition(alTail(forms), rset, idx, skel, work)
		} else if alTruthy(xaUmacMentionsAny([]any{f}, rset)) {
			return xaUmacPartition(
				alTail(forms),
				rset,
				(idx + 1),
				alCons(alCons(alSym("slot"), idx), skel),
				alCons(alCons(idx, f), work),
			)
		} else {
			return xaUmacPartition(alTail(forms), rset, idx, alCons(alCons(alSym("keep"), f), skel), work)
		}
	}
}

// Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
func xaUmacTakeN(xs any, n any, acc any) any {
	if ((xs == nil) || (n <= 0)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaUmacTakeN(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
func xaUmacPutBatch(pairs any, amap any) any {
	if (pairs == nil) {
		return amap
	} else {
		p := alHead(pairs)
		return xaUmacPutBatch(alTail(pairs), xaAvlPut(alStr(alHead(p)), alTail(p), amap))
	}
}

// Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
func xaUmacSpliceSkel(skel any, amap any, acc any) any {
	if (skel == nil) {
		return reverse(acc)
	} else {
		it := alHead(skel)
		if alEq(alHead(it), alSym("keep")) {
			return xaUmacSpliceSkel(alTail(skel), amap, alCons(alTail(it), acc))
		} else {
			hit := xaAvlGet(alStr(alTail(it)), amap)
			return xaUmacSpliceSkel(
				alTail(skel),
				amap,
				xaRevPrepend(func() any { if (hit == nil) { return nil }; return alTail(hit) }(), acc),
			)
		}
	}
}

// Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
func xaUmacIsOomErrP(msg any) any {
	return (stringp(msg) && alEqual(msg, "Sandbox memory limit exceeded"))
}

// Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
// xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
// head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
// bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
// xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
// call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
func xaUmacBatchFuel() any {
	return 50000000
}

// Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
func xaUmacTotalFuel() any {
	return 200000000
}

// Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
func xaUmacSiteFuel() any {
	return 1000000
}

// Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
func xaUmacFuelCap() any {
	return 1000000000
}

// Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
func xaUmacPairFuel() any {
	return 30000
}

// Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
func xaUmacFuelErrP(msg any) any {
	return (stringp(msg) && alEqual(msg, "Sandbox fuel limit exceeded"))
}

// Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
func xaUmacUnqForms(ents any, acc any) any {
	if (ents == nil) {
		return acc
	} else {
		return xaUmacUnqForms(alTail(ents), alCons(alHead(alHead(ents)), acc))
	}
}

// (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
// operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
func xaUmacCountSites(stk any, rset any, n any, p any) any {
	if (stk == nil) {
		return alCons(n, p)
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) == nil) {
			return xaUmacCountSites(rem, rset, n, p)
		} else {
			hd := alHead(x)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") ||
					alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit"))) {
				return xaUmacCountSites(rem, rset, n, (p + 1))
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(alTail(x)) &&
				(alTail(alTail(x)) == nil)) {
				return xaUmacCountSites(
					xaUmacUnqForms(xaUmacPushQqUnq([]any{alCons(nth(1, x), 0)}, nil, nil), rem),
					rset,
					n,
					(p + 1),
				)
			} else {
				return xaUmacCountSites(
					xaModPushAny(x, rem),
					rset,
					func() any { if (symbolp(hd) && (!(xaAvlGet(stringDowncase(alStr(hd)), rset) == nil))) { return (n + 1) }; return n }(),
					(p + 1),
				)
			}
		}
	}
}

// Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
func xaUmacAllow(stk any, rset any) any {
	cp := xaUmacCountSites(stk, rset, 0, 0)
	a := (xaUmacSiteFuel() * alHead(cp))
	b := (xaUmacPairFuel() * alTail(cp))
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Run macro-expansion batches inside `--caps none` `xa-jit-sandbox-stats`, halving batch size on OOM and accounting fuel.
// !caps: !jit
func xaUmacExecBatches(bundle any, work any, curId any, curTot any, amap any, firstP any, bsize any, left any, rset any, seedMgs any) any {
	if ((work == nil) && (firstP == nil)) {
		return alCons(true, []any{amap, curId, curTot, left})
	} else {
		tk := xaUmacTakeN(work, bsize, nil)
		chunk := alHead(tk)
		rem := alTail(tk)
		allow := xaUmacAllow([]any{chunk}, rset)
		avail := func() any {
			a := (left + allow)
			if (a < xaUmacFuelCap()) {
				return a
			} else {
				return xaUmacFuelCap()
			}
		}()
		blim := (xaUmacBatchFuel() + allow)
		cap_2 := func() any { if (avail < blim) { return avail }; return blim }()
		res := func() any {
			if (cap_2 <= 0) {
				return []any{alSym("err"), "Macro expansion step budget exceeded", 0, 0}
			} else {
				return xaJitSandboxStats(
					bundle,
					"__xam_expand_batch",
					[]any{chunk, curId, curTot, seedMgs},
					"none",
					67108864,
					cap_2,
				)
			}
		}()
		used := func() any { if (vecp(res) && (alLen(res) > 2) && numberp(alAt(res, 2))) { return alAt(res, 2) }; return 0 }()
		left2 := (avail - used)
		if (!(alEqual(alAt(res, 0), alSym("ok")))) {
			emsg0 := func() any { if stringp(alAt(res, 1)) { return alAt(res, 1) }; return formatSexp(alAt(res, 1)) }()
			emsg := func() any { if (alTruthy(xaUmacFuelErrP(emsg0)) && (avail < blim)) { return "Macro expansion step budget exceeded" }; return emsg0 }()
			clen := xaListLen(chunk)
			if ((clen > 1) && alTruthy(xaUmacIsOomErrP(emsg))) {
				return xaUmacExecBatches(
					bundle,
					work,
					curId,
					curTot,
					amap,
					firstP,
					alDiv(clen, 2),
					left2,
					rset,
					seedMgs,
				)
			} else {
				return alCons(nil, emsg)
			}
		} else {
			out := alAt(res, 1)
			pairs := nth(0, out)
			nid := nth(1, out)
			ntot := nth(2, out)
			amap2 := xaUmacPutBatch(pairs, amap)
			seed2 := func() any { if (rem == nil) { return seedMgs }; return xaUmacMgUniqLoop([]any{pairs}, xaUmacListToAvl(seedMgs, nil), seedMgs) }()
			return xaUmacExecBatches(bundle, rem, nid, ntot, amap2, nil, bsize, left2, rset, seed2)
		}
	}
}

// Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
func xaUmacChkNoXamDefsLoop(stk any) any {
	if (pairp(stk) == nil) {
		return true
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun-local")) {
				fn := xaDefHdrName(nth(1, f))
				if ((!(fn == nil)) && alTruthy(xaUmacXamPfxP(alStr(fn)))) {
					panic(alCat("Forbidden internal macro symbol in user code: ", alStr(fn)))
				} else {
					return xaUmacChkNoXamDefsLoop(rem)
				}
			} else if (alEqual(hn, "module") && pairp(alTail(alTail(f)))) {
				return xaUmacChkNoXamDefsLoop(xaModPushAny(alTail(alTail(f)), rem))
			} else if alEqual(hn, "progn") {
				return xaUmacChkNoXamDefsLoop(xaModPushAny(alTail(f), rem))
			} else if (alEqual(hn, "__xa_mod_top") && pairp(alTail(alTail(f)))) {
				return xaUmacChkNoXamDefsLoop(alCons(nth(2, f), rem))
			} else {
				return xaUmacChkNoXamDefsLoop(rem)
			}
		} else {
			return xaUmacChkNoXamDefsLoop(rem)
		}
	}
}

// A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the
// sandbox walker's helpers); matches alien-eval's "Forbidden internal macro symbol in user code".
func xaUmacChkNoXamDefs(forms any) any {
	return xaUmacChkNoXamDefsLoop(forms)
}

// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
// check fn/macro clashes), optionally allowing host stash ops in trusted evaluator builds.
func xaUmacPrepOpts(forms0 any, allowStash any, ifm any) any {
	forms := xaNormVecLits(forms0)
	_chk := xaCheckNoInternalSymsOnlyOpts(forms, allowStash)
	_chkx := xaUmacChkNoXamDefs(forms)
	_nchk := xaModChkNestedModimp(forms)
	hasm := xaModHasFormsP(forms)
	mforms := func() any { if alTruthy(hasm) { return xaExpandModulesIf(forms, ifm) }; return forms }()
	_pchk := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(mforms) }; return nil }()
	_clash := xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, nil))
	startId := (xaUmacMaxMgLoop([]any{mforms}, 0) + 1)
	return []any{hasm, mforms, startId}
}

// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
func xaUmacPrep(forms0 any) any {
	return xaUmacPrepOpts(forms0, nil, nil)
}

// Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
func xaUmacTopMacroNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) && pairp(alTail(f)) && symbolp(nth(1, f))) {
			return xaUmacTopMacroNames(alTail(forms), xaAvlPut(stringDowncase(alStr(nth(1, f))), true, acc))
		} else {
			return xaUmacTopMacroNames(alTail(forms), acc)
		}
	}
}

// Reject programs that define the same name as both a function and a macro.
func xaUmacChkFnMacroClash(forms any, mset any) any {
	if (forms == nil) {
		return true
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			nm := stringDowncase(alStr(fn))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(!(xaAvlGet(nm, mset) == nil))) {
				panic(alCat("Name defined as both a function and a macro: ", nm))
			} else {
				return xaUmacChkFnMacroClash(alTail(forms), mset)
			}
		} else {
			return xaUmacChkFnMacroClash(alTail(forms), mset)
		}
	}
}

// Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
// pulled into a macro expansion wave and are unreferenced by surviving runtime code.
func xaUmacPrivDefName(f any) any {
	if (pairp(f) &&
		symbolp(alHead(f)) &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f))) &&
		pairp(alTail(alTail(alTail(f))))) {
		hd := stringDowncase(alStr(alHead(f)))
		fn := xaDefHdrName(nth(1, f))
		if ((!(fn == nil)) && (alEqual(hd, "def-") || alEqual(hd, "defun-local"))) {
			return stringDowncase(alStr(fn))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
func xaUmacAnyDefName(f any) any {
	if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
		hd := stringDowncase(alStr(alHead(f)))
		fn := xaDefHdrName(nth(1, f))
		if ((!(fn == nil)) &&
			(alEqual(hd, "def") ||
				alEqual(hd, "defun") ||
				alEqual(hd, "def-") ||
				alEqual(hd, "defun-local"))) {
			return stringDowncase(alStr(fn))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
// the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
func xaUmacMhOrigName(nm any) any {
	i := stringFind(nm, "/__xa_mh_", 0)
	if (i < 0) {
		return nil
	} else {
		return alCat(alSub(nm, 0, (i + 1)), alSub(nm, (i + 9), alLen(nm)))
	}
}

// Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
func xaUmacRecordPrivHelpers(helpers any, hset any) any {
	if (helpers == nil) {
		return hset
	} else {
		nm := xaUmacPrivDefName(alHead(helpers))
		if (nm == nil) {
			return xaUmacRecordPrivHelpers(alTail(helpers), hset)
		} else {
			orig := xaUmacMhOrigName(nm)
			return xaUmacRecordPrivHelpers(
				alTail(helpers),
				xaAvlPut(
					nm,
					true,
					func() any { if (orig == nil) { return hset }; return xaAvlPut(orig, true, hset) }(),
				),
			)
		}
	}
}

// Check whether any parameter in a definition carries a refinement predicate.
func xaUmacParamsHaveRefP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			return true
		} else {
			return xaUmacParamsHaveRefP(alTail(ps))
		}
	}
}

// Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
func xaUmacDefHasSpecP(f any) any {
	if ((pairp(f) == nil) ||
		(pairp(alTail(f)) == nil) ||
		(pairp(alTail(alTail(f))) == nil) ||
		(pairp(alTail(alTail(alTail(f)))) == nil)) {
		return nil
	} else {
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		cs := xaSplitDefunContracts(nth(4, sig), nil, nil, nil)
		return alOr(
			xaUmacParamsHaveRefP(nth(2, f)),
			func() any {
				return alOr(
					alAnd(alHead(sig), func() any { return xaUmacRetRefP(nth(1, sig)) }),
					func() any {
						return ((!(nth(0, cs) == nil)) || (!(nth(1, cs) == nil)) || (!(nth(2, cs) == nil)))
					},
				)
			},
		)
	}
}

// Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
func xaUmacIndexPruneCands(forms any, hset any, cmap any, dups any) any {
	if (forms == nil) {
		return alCons(cmap, dups)
	} else {
		f := alHead(forms)
		anm := xaUmacAnyDefName(f)
		if ((anm == nil) || (xaAvlGet(anm, hset) == nil)) {
			return xaUmacIndexPruneCands(alTail(forms), hset, cmap, dups)
		} else {
			pnm := xaUmacPrivDefName(f)
			if ((pnm == nil) ||
				alTruthy(xaUmacDefHasSpecP(f)) ||
				(!(xaAvlGet(anm, cmap) == nil)) ||
				(!(xaAvlGet(anm, dups) == nil))) {
				return xaUmacIndexPruneCands(alTail(forms), hset, cmap, xaAvlPut(anm, true, dups))
			} else {
				return xaUmacIndexPruneCands(alTail(forms), hset, xaAvlPut(pnm, f, cmap), dups)
			}
		}
	}
}

// Check whether a top-level form is a non-duplicate prunable private macro helper.
func xaUmacIsPrunableCandP(f any, cmap any, dups any) any {
	nm := xaUmacPrivDefName(f)
	return ((!(nm == nil)) && (!(xaAvlGet(nm, cmap) == nil)) && (xaAvlGet(nm, dups) == nil))
}

// Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
func xaUmacAllSymsInLoop(stk any, cmap any, out any) any {
	if (stk == nil) {
		return out
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			s := stringDowncase(alStr(e))
			if alTruthy(xaSbHasP(s, cmap)) {
				return xaUmacAllSymsInLoop(rem, cmap, alCons(s, out))
			} else {
				return xaUmacAllSymsInLoop(rem, cmap, out)
			}
		} else if pairp(e) {
			return xaUmacAllSymsInLoop(alCons(alHead(e), alCons(alTail(e), rem)), cmap, out)
		} else if vecp(e) {
			return xaUmacAllSymsInLoop(xaUmacPushVec(e, 0, alLen(e), rem), cmap, out)
		} else {
			return xaUmacAllSymsInLoop(rem, cmap, out)
		}
	}
}

// Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
func xaUmacCollectNoncandSyms(forms any, cmap any, dups any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacIsPrunableCandP(f, cmap, dups)) {
			return xaUmacCollectNoncandSyms(alTail(forms), cmap, dups, acc)
		} else {
			return xaUmacCollectNoncandSyms(alTail(forms), cmap, dups, xaUmacAllSymsInLoop([]any{f}, cmap, acc))
		}
	}
}

// Compute the transitive set of private macro helpers still referenced by surviving runtime code.
func xaUmacLivePrivLoop(todo any, cmap any, dups any, live any) any {
	if (todo == nil) {
		return live
	} else {
		nm := alHead(todo)
		rem := alTail(todo)
		hit := xaAvlGet(nm, cmap)
		if ((!(hit == nil)) && (xaAvlGet(nm, dups) == nil) && (xaAvlGet(nm, live) == nil)) {
			f := alTail(hit)
			return xaUmacLivePrivLoop(
				xaUmacAllSymsLoop([]any{alTail(alTail(f))}, rem),
				cmap,
				dups,
				xaAvlPut(nm, true, live),
			)
		} else {
			return xaUmacLivePrivLoop(rem, cmap, dups, live)
		}
	}
}

// Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
func xaUmacFilterLivePrivs(forms any, cmap any, dups any, live any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacIsPrunableCandP(f, cmap, dups)) &&
			(xaAvlGet(xaUmacPrivDefName(f), live) == nil)) {
			return xaUmacFilterLivePrivs(alTail(forms), cmap, dups, live, acc)
		} else {
			return xaUmacFilterLivePrivs(alTail(forms), cmap, dups, live, alCons(f, acc))
		}
	}
}

// Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
func xaUmacPruneDeadHelpers(forms any, hset any) any {
	if (hset == nil) {
		return forms
	} else {
		idx := xaUmacIndexPruneCands(forms, hset, nil, nil)
		cmap := alHead(idx)
		dups := alTail(idx)
		if (cmap == nil) {
			return forms
		} else {
			seeds := xaUmacCollectNoncandSyms(forms, cmap, dups, nil)
			live := xaUmacLivePrivLoop(seeds, cmap, dups, nil)
			return xaUmacFilterLivePrivs(forms, cmap, dups, live, nil)
		}
	}
}

// Plan one macro-expansion wave: split ready macros, compile dispatchers+walker bundle, and partition forms into work batches.
func xaUmacPlanPassIn(forms any, allowPre any) any {
	col := xaUmacCollectMacros(forms, nil, nil)
	allMset := alHead(col)
	macs := alTail(col)
	hm := xaUmacIndexHelpersIn(forms, nil, nil, allowPre)
	sp := xaUmacSplitReady(macs, allMset, alHead(hm), alTail(hm), nil, nil, alCons(nil, nil), nil)
	ready := nth(0, sp)
	helpers := nth(2, sp)
	if (ready == nil) {
		return alCons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro")
	} else {
		_xchk1 := xaUmacChkNoXamIn(ready, allowPre)
		_xchk2 := xaUmacChkNoXamIn(helpers, allowPre)
		macFns := xaUmacCompileReady(ready, 0, nil, nil, nil, nil)
		walker := xaStdParseLisp(xaUmacWalkerSrc())
		bundle := xaAppendFast(helpers, xaAppendFast(macFns, walker))
		rset := xaUmacReadySet(ready, nil)
		part := xaUmacPartition(forms, rset, 0, nil, nil)
		return alCons(true, []any{bundle, alHead(part), alTail(part), rset, helpers})
	}
}

// Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
func xaUmacPlanPass(forms any) any {
	return xaUmacPlanPassIn(forms, nil)
}

// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, accumulating private macro helper candidates.
// !caps: !jit
func xaUmacRunPassH(forms any, startId any, passNum any, allowPre any, hset any, left any) any {
	if (xaUmacHasDefmacroP(forms) == nil) {
		return alCons(true, alCons(forms, hset))
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		plan := xaUmacPlanPassIn(forms, allowPre)
		if (alHead(plan) == nil) {
			return plan
		} else {
			pinfo := alTail(plan)
			bundle := nth(0, pinfo)
			skel := nth(1, pinfo)
			work := nth(2, pinfo)
			hset2 := xaUmacRecordPrivHelpers(nth(4, pinfo), hset)
			smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
			bres := xaUmacExecBatches(bundle, work, startId, 0, nil, true, 512, left, nth(3, pinfo), smgs)
			if (alHead(bres) == nil) {
				return bres
			} else {
				bo := alTail(bres)
				nforms := xaUmacSpliceSkel(skel, nth(0, bo), nil)
				nid := nth(1, bo)
				if alTruthy(xaUmacHasDefmacroP(nforms)) {
					return xaUmacRunPassH(nforms, nid, (passNum + 1), allowPre, hset2, nth(3, bo))
				} else {
					return alCons(true, alCons(nforms, hset2))
				}
			}
		}
	}
}

// Run macro-expansion waves returning `(t . expanded-forms)` or `(nil . err-msg)` without exposing the helper set.
// !caps: !jit
func xaUmacRunPassIn(forms any, startId any, passNum any, allowPre any, left any) any {
	r := xaUmacRunPassH(forms, startId, passNum, allowPre, nil, left)
	if alTruthy(alHead(r)) {
		return alCons(true, alHead(alTail(r)))
	} else {
		return r
	}
}

// Standard macro-expansion wave driver starting with the full per-compilation fuel budget.
// !caps: !jit
func xaUmacRunPass(forms any, startId any, passNum any) any {
	return xaUmacRunPassIn(forms, startId, passNum, nil, xaUmacTotalFuel())
}

// Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
// !caps: (!try !jit)
func xaUmacRunPassTryH(forms any, startId any, passNum any, hset any, left any) any {
	htry := xaTry(
		func() any {
			return xaUmacHasDefmacroP(forms)
		},
	)
	if (!(alEqual(alAt(htry, 0), alSym("ok")))) {
		return alCons(nil, func() any { if stringp(alAt(htry, 1)) { return alAt(htry, 1) }; return formatSexp(alAt(htry, 1)) }())
	} else if (alAt(htry, 1) == nil) {
		return alCons(true, alCons(forms, hset))
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		ptry := xaTry(
			func() any {
				return xaUmacPlanPass(forms)
			},
		)
		if (!(alEqual(alAt(ptry, 0), alSym("ok")))) {
			return alCons(nil, func() any { if stringp(alAt(ptry, 1)) { return alAt(ptry, 1) }; return formatSexp(alAt(ptry, 1)) }())
		} else {
			plan := alAt(ptry, 1)
			if (alHead(plan) == nil) {
				return plan
			} else {
				pinfo := alTail(plan)
				bundle := nth(0, pinfo)
				skel := nth(1, pinfo)
				work := nth(2, pinfo)
				hset2 := xaUmacRecordPrivHelpers(nth(4, pinfo), hset)
				smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
				bres := xaUmacExecBatches(bundle, work, startId, 0, nil, true, 512, left, nth(3, pinfo), smgs)
				if (alHead(bres) == nil) {
					return bres
				} else {
					bo := alTail(bres)
					stry := xaTry(
						func() any {
							return xaUmacSpliceSkel(skel, nth(0, bo), nil)
						},
					)
					if (!(alEqual(alAt(stry, 0), alSym("ok")))) {
						return alCons(nil, func() any { if stringp(alAt(stry, 1)) { return alAt(stry, 1) }; return formatSexp(alAt(stry, 1)) }())
					} else {
						nforms := alAt(stry, 1)
						nid := nth(1, bo)
						return xaUmacRunPassTryH(nforms, nid, (passNum + 1), hset2, nth(3, bo))
					}
				}
			}
		}
	}
}

// Exception-safe macro-expansion wave driver returning `(t . expanded-forms)` or `(nil . err-msg)`.
// !caps: (!try !jit)
func xaUmacRunPassTry(forms any, startId any, passNum any, left any) any {
	r := xaUmacRunPassTryH(forms, startId, passNum, nil, left)
	if alTruthy(alHead(r)) {
		return alCons(true, alHead(alTail(r)))
	} else {
		return r
	}
}

// macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
// from the expanded program so the run-time code is exactly the module's own definitions
func xaMhCopyFormP(f any) any {
	fn := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
	return alAnd(
		(!(fn == nil)),
		func() any {
			return alAnd(
				func() any {
					hn := stringDowncase(alStr(alHead(f)))
					return (alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local"))
				}(),
				func() any {
					return (stringFind(stringDowncase(alStr(fn)), "/__xa_mh_", 0) >= 0)
				},
			)
		},
	)
}

// Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
func xaMhStripLoop(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else if alTruthy(xaMhCopyFormP(alHead(forms))) {
		return xaMhStripLoop(alTail(forms), acc)
	} else {
		return xaMhStripLoop(alTail(forms), alCons(alHead(forms), acc))
	}
}

// Entry point removing module-internal macro-time helper copies after macro expansion finishes.
func xaMhStrip(forms any) any {
	return xaMhStripLoop(forms, nil)
}

// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
// dead private helpers (optionally allowing host stash ops in trusted evaluator builds).
// !caps: !jit
func xaExpandUserMacrosSafeOpts(forms0 any, allowStash any, ifm any) any {
	if (xaUmacHasDefmacroP(forms0) == nil) {
		_chkx := xaUmacChkNoXamDefs(forms0)
		return alCons(true, forms0)
	} else {
		pr := xaUmacPrepOpts(forms0, allowStash, ifm)
		hasm := nth(0, pr)
		mforms := nth(1, pr)
		startId := nth(2, pr)
		res := xaUmacRunPassH(mforms, startId, 0, nil, nil, xaUmacTotalFuel())
		if (alHead(res) == nil) {
			return res
		} else {
			out0 := alHead(alTail(res))
			hset := alTail(alTail(res))
			out1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(out0)) }; return out0 }()
			_chk := xaCheckNoInternalOpsOpts(out1, allowStash)
			out := xaUmacPruneDeadHelpers(out1, hset)
			return alCons(true, out)
		}
	}
}

// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune dead private helpers.
// !caps: !jit
func xaExpandUserMacrosSafe(forms0 any) any {
	return xaExpandUserMacrosSafeOpts(forms0, nil, nil)
}

// Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t . forms)` or `(nil . err-msg)`.
// !caps: (!try !jit)
func xaExpandUserMacrosTry(forms0 any) any {
	htry := xaTry(
		func() any {
			return xaUmacHasDefmacroP(forms0)
		},
	)
	if (!(alEqual(alAt(htry, 0), alSym("ok")))) {
		return alCons(nil, func() any { if stringp(alAt(htry, 1)) { return alAt(htry, 1) }; return formatSexp(alAt(htry, 1)) }())
	} else if (alAt(htry, 1) == nil) {
		xtry := xaTry(
			func() any {
				return xaUmacChkNoXamDefs(forms0)
			},
		)
		if alEqual(alAt(xtry, 0), alSym("ok")) {
			return alCons(true, forms0)
		} else {
			return alCons(nil, func() any { if stringp(alAt(xtry, 1)) { return alAt(xtry, 1) }; return formatSexp(alAt(xtry, 1)) }())
		}
	} else {
		ptry := xaTry(
			func() any {
				return xaUmacPrep(forms0)
			},
		)
		if (!(alEqual(alAt(ptry, 0), alSym("ok")))) {
			return alCons(nil, func() any { if stringp(alAt(ptry, 1)) { return alAt(ptry, 1) }; return formatSexp(alAt(ptry, 1)) }())
		} else {
			pr := alAt(ptry, 1)
			hasm := nth(0, pr)
			mforms := nth(1, pr)
			startId := nth(2, pr)
			res := xaUmacRunPassTryH(mforms, startId, 0, nil, xaUmacTotalFuel())
			if (alHead(res) == nil) {
				return res
			} else {
				etry := xaTry(
					func() any {
						out0 := alHead(alTail(res))
						hset := alTail(alTail(res))
						out1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(out0)) }; return out0 }()
						_chk := xaCheckNoInternalOps(out1)
						return xaUmacPruneDeadHelpers(out1, hset)
					},
				)
				if alEqual(alAt(etry, 0), alSym("ok")) {
					return alCons(true, alAt(etry, 1))
				} else {
					return alCons(nil, func() any { if stringp(alAt(etry, 1)) { return alAt(etry, 1) }; return formatSexp(alAt(etry, 1)) }())
				}
			}
		}
	}
}

// Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
// !caps: !jit
func xaExpandUserMacrosOpts(forms0 any, allowStash any) any {
	return xaExpandUserMacrosIf(forms0, allowStash, nil)
}

// Expand user macros after recognizing field type names supplied by sibling XIF metadata.
// !caps: !jit
func xaExpandUserMacrosIf(forms0 any, allowStash any, ifm any) any {
	if (xaUmacHasDefmacroP(forms0) == nil) {
		_chkx := xaUmacChkNoXamDefs(forms0)
		return forms0
	} else {
		r := xaExpandUserMacrosSafeOpts(forms0, allowStash, ifm)
		if alTruthy(alHead(r)) {
			return alTail(r)
		} else {
			panic(alCat("Macro expansion error: ", alTail(r)))
		}
	}
}

// Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
// !caps: !jit
func xaExpandUserMacros(forms0 any) any {
	return xaExpandUserMacrosOpts(forms0, nil)
}

// Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
// !caps: !jit
func xaExpandProgram(forms0 any) any {
	return xaExpandProgramIf(forms0, nil)
}

// Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
// !caps: !jit
func xaExpandProgramIf(forms0 any, ifm any) any {
	if alTruthy(xaUmacHasDefmacroP(forms0)) {
		return xaExpandUserMacrosIf(forms0, nil, ifm)
	} else {
		forms := xaNormVecLits(forms0)
		_chk := xaCheckNoInternalOps(forms)
		_chkx := xaUmacChkNoXamDefs(forms)
		_nchk := xaModChkNestedModimp(forms)
		hasm := xaModHasFormsP(forms)
		if alTruthy(hasm) {
			return xaModEnforcePrivs(xaExpandModulesIf(forms, ifm))
		} else {
			return forms
		}
	}
}

// Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
func xaFmtF64HasDotExpP(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		cc := alAt(s, i)
		if (alEqual(cc, 46) || alEqual(cc, 101) || alEqual(cc, 69)) {
			return true
		} else {
			return xaFmtF64HasDotExpP(s, (i + 1), n)
		}
	}
}

// Format an `f64` value as valid readable Alien source (`(f64 "nan")`, `1e999`, `-1e999`, or decimal with `.0`).
func xaFmtSrcF64(x any) any {
	if (!(x == x)) {
		return "(f64 \"nan\")"
	} else {
		s := f64ToStr(x)
		if alEqual(s, "inf") {
			return "1e999"
		} else if alEqual(s, "-inf") {
			return "-1e999"
		} else if alTruthy(xaFmtF64HasDotExpP(s, 0, alLen(s))) {
			return s
		} else {
			return alCat(s, ".0")
		}
	}
}

// Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
func xaFmtSrcIsVeclitP(v any) any {
	if (pairp(v) == nil) {
		return nil
	} else {
		hd := alHead(v)
		return alAnd(
			symbolp(hd),
			func() any {
				return alAnd(alEqual(alStr(hd), "__xa_vec_lit"), func() any { return xaStdProperListP(alTail(v)) })
			},
		)
	}
}

// Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
func xaFmtSrcPushRevElems(relems any, mode any, stk any) any {
	if (relems == nil) {
		return stk
	} else {
		itm := alHead(relems)
		nxt := alTail(relems)
		s1 := alCons(alCons(1, alCons(mode, itm)), stk)
		if (nxt == nil) {
			return s1
		} else {
			s2 := alCons(alCons(0, " "), s1)
			return xaFmtSrcPushRevElems(nxt, mode, s2)
		}
	}
}

// Push vector elements separated by spaces onto the iterative source-printer worklist in quoted-datum mode.
func xaFmtSrcPushVecElems(v any, i any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		s1 := alCons(alCons(1, alCons(4, alVecRef(v, i))), stk)
		s2 := func() any { if (i > 0) { return alCons(alCons(0, " "), s1) }; return s1 }()
		return xaFmtSrcPushVecElems(v, (i - 1), s2)
	}
}

// Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
func xaFmtSrcPairTail(tail any, mode any, stk any) any {
	if (tail == nil) {
		return stk
	} else {
		s1 := alCons(alCons(1, alCons(mode, tail)), stk)
		return alCons(alCons(0, " . "), s1)
	}
}

// Collect a list spine in reverse order paired with its terminating tail, stopping before embedded `__xa_vec_lit` forms.
func xaFmtSrcCollectList(cur any, acc any) any {
	if (pairp(cur) == nil) {
		return alCons(acc, cur)
	} else if alTruthy(xaFmtSrcIsVeclitP(cur)) {
		return alCons(acc, cur)
	} else {
		return xaFmtSrcCollectList(alTail(cur), alCons(alHead(cur), acc))
	}
}

// Render a pair form as `#(...)`, `'datum` (or unquoted f64 in code mode), or a proper/dotted parenthesized list.
func xaFmtSrcPair(item any, mode any, stk any, out any, lp any, rp any) any {
	if alTruthy(xaFmtSrcIsVeclitP(item)) {
		elems := alTail(item)
		if (elems == nil) {
			return xaFmtSrcLoop(stk, alCons("#()", out), lp, rp)
		} else {
			s1 := alCons(alCons(0, rp), stk)
			s2 := xaFmtSrcPushRevElems(reverse(elems), 4, s1)
			return xaFmtSrcLoop(s2, alCons(alCat("#", lp), out), lp, rp)
		}
	} else if alTruthy(xaStdIsQuoteForm(item)) {
		qval := nth(1, item)
		if (alEqual(mode, 1) && f64p(qval)) {
			return xaFmtSrcLoop(stk, alCons(xaFmtSrcF64(qval), out), lp, rp)
		} else {
			return xaFmtSrcLoop(alCons(alCons(1, alCons(4, qval)), stk), alCons("'", out), lp, rp)
		}
	} else {
		col := xaFmtSrcCollectList(item, nil)
		relems := alHead(col)
		tail := alTail(col)
		s1 := alCons(alCons(0, rp), stk)
		s2 := xaFmtSrcPairTail(tail, mode, s1)
		s3 := xaFmtSrcPushRevElems(relems, mode, s2)
		return xaFmtSrcLoop(s3, alCons(lp, out), lp, rp)
	}
}

// Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
func xaFmtSrcLoop(stk any, out any, lp any, rp any) any {
	if (stk == nil) {
		return xaStdJoinRev(out)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		if alEqual(tag, 0) {
			return xaFmtSrcLoop(rem, alCons(alTail(top), out), lp, rp)
		} else {
			payload := alTail(top)
			mode := alHead(payload)
			item := alTail(payload)
			if (item == nil) {
				return xaFmtSrcLoop(rem, alCons("nil", out), lp, rp)
			} else if symbolp(item) {
				return xaFmtSrcLoop(rem, alCons(xaStdSymRepr(alStr(item)), out), lp, rp)
			} else if f64p(item) {
				return xaFmtSrcLoop(rem, alCons(xaFmtSrcF64(item), out), lp, rp)
			} else if numberp(item) {
				return xaFmtSrcLoop(rem, alCons(alStr(item), out), lp, rp)
			} else if stringp(item) {
				return xaFmtSrcLoop(rem, alCons(xaStdEscapeStr(item), out), lp, rp)
			} else if vecp(item) {
				n := alLen(item)
				if alEqual(n, 0) {
					return xaFmtSrcLoop(rem, alCons("#()", out), lp, rp)
				} else {
					s1 := alCons(alCons(0, rp), rem)
					s2 := xaFmtSrcPushVecElems(item, (n - 1), s1)
					return xaFmtSrcLoop(s2, alCons(alCat("#", lp), out), lp, rp)
				}
			} else if pairp(item) {
				return xaFmtSrcPair(item, mode, rem, out, lp, rp)
			} else {
				return xaFmtSrcLoop(rem, alCons(formatSexp(item), out), lp, rp)
			}
		}
	}
}

// Format a single expanded AST expression as Alien source text.
func xaFmtSrcSexp(val any) any {
	lp := xaStdLparen()
	rp := xaStdRparen()
	job := alCons(1, alCons(1, val))
	return xaFmtSrcLoop([]any{job}, nil, lp, rp)
}

// Format a sequence of top-level expanded forms separated by blank lines into a source program string.
func xaFmtSrcProgLoop(forms any, acc any, lp any, rp any) any {
	if (forms == nil) {
		return xaStdJoinRev(alCons("\n", acc))
	} else {
		job := alCons(1, alCons(1, alHead(forms)))
		fstr := xaFmtSrcLoop([]any{job}, nil, lp, rp)
		nxt := alTail(forms)
		if (nxt == nil) {
			return xaFmtSrcProgLoop(nxt, alCons(fstr, acc), lp, rp)
		} else {
			return xaFmtSrcProgLoop(nxt, alCons("\n\n", alCons(fstr, acc)), lp, rp)
		}
	}
}

// Expand macros and modules in `forms0` and print the resulting canonical Alien source program.
// !caps: !jit
func xaExpandProgramSource(forms0 any) any {
	forms := xaExpandProgram(forms0)
	if (forms == nil) {
		return ""
	} else {
		lp := xaStdLparen()
		rp := xaStdRparen()
		return xaFmtSrcProgLoop(forms, nil, lp, rp)
	}
}

// Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
func xaXaoAddModExps(mname any, syms any, acc any) any {
	if (pairp(syms) == nil) {
		return acc
	} else {
		s := alHead(syms)
		if symbolp(s) {
			return xaXaoAddModExps(
				mname,
				alTail(syms),
				xaAvlPut(alCat(mname, alCat("/", stringDowncase(alStr(s)))), true, acc),
			)
		} else {
			return xaXaoAddModExps(mname, alTail(syms), acc)
		}
	}
}

// Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
func xaXaoScanModExps(mname any, body any, acc any) any {
	if (pairp(body) == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "export")) {
			return xaXaoScanModExps(mname, alTail(body), xaXaoAddModExps(mname, alTail(f), acc))
		} else {
			return xaXaoScanModExps(mname, alTail(body), acc)
		}
	}
}

// Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
func xaXaoUnitModExports(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f))) {
			return xaXaoUnitModExports(
				alTail(forms),
				xaXaoScanModExps(stringDowncase(alStr(nth(1, f))), alTail(alTail(f)), acc),
			)
		} else {
			return xaXaoUnitModExports(alTail(forms), acc)
		}
	}
}

// Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
func xaXaoCollectPrivRmap(forms any, uid any, rmap any) any {
	if (pairp(forms) == nil) {
		return rmap
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && (xaListLen(f) >= 4)) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def-") || alEqual(hn, "defun-local")) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(fn))
				if alTruthy(nth(2, sig)) {
					return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
				} else {
					mangled := alSym(alCat("__xam_p", alCat(alStr(uid), alCat("_", nm))))
					return xaXaoCollectPrivRmap(alTail(forms), uid, xaAvlPut(nm, mangled, rmap))
				}
			} else {
				return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
			}
		} else {
			return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
		}
	}
}

// CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
func xaXaoArwList(xs any, rmap any, lex any, kstk any) any {
	if (xs == nil) {
		return xaXaoArwCo(nil, kstk)
	} else if pairp(xs) {
		return xaXaoArwEv(alHead(xs), rmap, lex, alCons([]any{0, nil, alTail(xs), rmap, lex}, kstk))
	} else {
		return xaXaoArwEv(xs, rmap, lex, kstk)
	}
}

// CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
func xaXaoArwQq(form any, depth any, rmap any, lex any, kstk any) any {
	if (pairp(form) == nil) {
		return xaXaoArwCo(form, kstk)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if alEqual(depth, 0) {
				return xaXaoArwEv(alHead(tl), rmap, lex, alCons([]any{5, hd}, kstk))
			} else {
				return xaXaoArwQq(alHead(tl), (depth - 1), rmap, lex, alCons([]any{5, hd}, kstk))
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaXaoArwQq(alHead(tl), (depth + 1), rmap, lex, alCons([]any{5, hd}, kstk))
		} else {
			return xaXaoArwQq(hd, depth, rmap, lex, alCons([]any{3, tl, depth, rmap, lex}, kstk))
		}
	}
}

// CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
func xaXaoArwLetStep(hd any, nd any, td any, body any, blex any, isSt any, olex any, rmap any, kstk any) any {
	if (td == nil) {
		return xaXaoArwList(body, rmap, blex, alCons([]any{1, []any{hd, reverse(nd)}}, kstk))
	} else {
		b0 := alHead(td)
		nlex := func() any { if alTruthy(isSt) { return blex }; return olex }()
		if (pairp(b0) && pairp(alTail(b0)) && (alTail(alTail(b0)) == nil)) {
			return xaXaoArwEv(
				nth(1, b0),
				rmap,
				nlex,
				alCons([]any{
					2,
					hd,
					nd,
					alTail(td),
					body,
					alHead(b0),
					xaUmacBindOneAvl(alHead(b0), blex),
					isSt,
					olex,
					rmap,
				}, kstk),
			)
		} else if (pairp(b0) && (alTail(b0) == nil)) {
			return xaXaoArwLetStep(
				hd,
				alCons(b0, nd),
				alTail(td),
				body,
				xaUmacBindOneAvl(alHead(b0), blex),
				isSt,
				olex,
				rmap,
				kstk,
			)
		} else if symbolp(b0) {
			return xaXaoArwLetStep(
				hd,
				alCons(b0, nd),
				alTail(td),
				body,
				xaUmacBindOneAvl(b0, blex),
				isSt,
				olex,
				rmap,
				kstk,
			)
		} else {
			return xaXaoArwList(body, rmap, blex, alCons([]any{1, []any{hd, xaAppendFast(reverse(nd), td)}}, kstk))
		}
	}
}

// CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
func xaXaoArwCase(cls any, rmap any, lex any, kstk any) any {
	if (pairp(cls) == nil) {
		return xaXaoArwCo(cls, kstk)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaXaoArwList(
				alTail(cl),
				rmap,
				lex,
				alCons([]any{6, nil, alTail(cls), alHead(cl), rmap, lex}, kstk),
			)
		} else {
			return xaXaoArwCo(cls, kstk)
		}
	}
}

// CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
func xaXaoArwMatchCl(cl any, done any, rest any, isrecv any, rmap any, lex any, kstk any) any {
	if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
		return xaXaoArwCo(cl, alCons([]any{8, done, rest, isrecv, rmap, lex}, kstk))
	} else {
		pat := alHead(cl)
		crem := alTail(cl)
		if (alTruthy(isrecv) &&
			pairp(pat) &&
			symbolp(alHead(pat)) &&
			alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
			pairp(alTail(pat))) {
			return xaXaoArwEv(
				nth(1, pat),
				rmap,
				lex,
				alCons([]any{9, done, rest, alHead(pat), crem, isrecv, rmap, lex}, kstk),
			)
		} else {
			nlex := xaUmacClausePatLexAvl(pat, lex)
			return xaXaoArwList(crem, rmap, nlex, alCons([]any{7, done, rest, pat, isrecv, rmap, lex}, kstk))
		}
	}
}

// CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
func xaXaoArwEv(expr any, rmap any, lex any, kstk any) any {
	if symbolp(expr) {
		sn := stringDowncase(alStr(expr))
		if (xaAvlGet(sn, lex) == nil) {
			hit := xaAvlGet(sn, rmap)
			return xaXaoArwCo(func() any { if (hit == nil) { return expr }; return alTail(hit) }(), kstk)
		} else {
			return xaXaoArwCo(expr, kstk)
		}
	} else if (pairp(expr) == nil) {
		return xaXaoArwCo(expr, kstk)
	} else if (symbolp(alHead(expr)) == nil) {
		return xaXaoArwList(expr, rmap, lex, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		hn := stringDowncase(alStr(alHead(expr)))
		if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
			return xaXaoArwCo(expr, kstk)
		} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
			return xaXaoArwQq(alHead(args), 0, rmap, lex, alCons([]any{5, hd}, kstk))
		} else if ((alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) && pairp(args)) {
			if pairp(alHead(args)) {
				return xaXaoArwLetStep(hd, nil, alHead(args), alTail(args), lex, alEqual(hn, "let*"), lex, rmap, kstk)
			} else {
				return xaXaoArwList(alTail(args), rmap, lex, alCons([]any{1, []any{hd, alHead(args)}}, kstk))
			}
		} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) && pairp(args) && pairp(alTail(args))) {
			nlex := xaUmacBindPsAvl(alHead(args), lex)
			return xaXaoArwEv(
				nth(1, args),
				rmap,
				lex,
				alCons([]any{10, hd, alHead(args), alTail(alTail(args)), rmap, nlex}, kstk),
			)
		} else if (alEqual(hn, "lambda") && pairp(args)) {
			nlex := xaUmacBindPsAvl(alHead(args), lex)
			return xaXaoArwList(alTail(args), rmap, nlex, alCons([]any{1, []any{hd, alHead(args)}}, kstk))
		} else if (alEqual(hn, "case") && pairp(args)) {
			return xaXaoArwEv(alHead(args), rmap, lex, alCons([]any{11, hd, alTail(args), rmap, lex}, kstk))
		} else if (alEqual(hn, "match") && pairp(args)) {
			return xaXaoArwEv(alHead(args), rmap, lex, alCons([]any{12, hd, alTail(args), rmap, lex}, kstk))
		} else if alEqual(hn, "recv-match") {
			if pairp(args) {
				return xaXaoArwMatchCl(
					alHead(args),
					nil,
					alTail(args),
					true,
					rmap,
					lex,
					alCons([]any{1, []any{hd}}, kstk),
				)
			} else {
				return xaXaoArwCo(expr, kstk)
			}
		} else {
			hit := func() any { if (xaAvlGet(hn, lex) == nil) { return xaAvlGet(hn, rmap) }; return nil }()
			nhd := func() any { if (hit == nil) { return hd }; return alTail(hit) }()
			return xaXaoArwList(args, rmap, lex, alCons([]any{1, []any{nhd}}, kstk))
		}
	}
}

// Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
func xaXaoArwCo(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if alEqual(k, 0) {
			nd := alCons(val, nth(1, fr))
			td := nth(2, fr)
			if (td == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else if pairp(td) {
				return xaXaoArwEv(
					alHead(td),
					nth(3, fr),
					nth(4, fr),
					alCons([]any{0, nd, alTail(td), nth(3, fr), nth(4, fr)}, rem),
				)
			} else {
				return xaXaoArwEv(td, nth(3, fr), nth(4, fr), alCons([]any{13, reverse(nd)}, rem))
			}
		} else if alEqual(k, 1) {
			return xaXaoArwCo(xaAppendFast(nth(1, fr), val), rem)
		} else if alEqual(k, 2) {
			return xaXaoArwLetStep(
				nth(1, fr),
				alCons([]any{nth(5, fr), val}, nth(2, fr)),
				nth(3, fr),
				nth(4, fr),
				nth(6, fr),
				nth(7, fr),
				nth(8, fr),
				nth(9, fr),
				rem,
			)
		} else if alEqual(k, 3) {
			return xaXaoArwQq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), alCons([]any{4, val}, rem))
		} else if alEqual(k, 4) {
			return xaXaoArwCo(alCons(nth(1, fr), val), rem)
		} else if alEqual(k, 5) {
			return xaXaoArwCo([]any{nth(1, fr), val}, rem)
		} else if alEqual(k, 6) {
			nd := alCons(alCons(nth(3, fr), val), nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				cl := alHead(td)
				if pairp(cl) {
					return xaXaoArwList(
						alTail(cl),
						nth(4, fr),
						nth(5, fr),
						alCons([]any{6, nd, alTail(td), alHead(cl), nth(4, fr), nth(5, fr)}, rem),
					)
				} else {
					return xaXaoArwCo(xaAppendFast(reverse(nd), td), rem)
				}
			}
		} else if alEqual(k, 7) {
			nd := alCons(alCons(nth(3, fr), val), nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				return xaXaoArwMatchCl(alHead(td), nd, alTail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
			}
		} else if alEqual(k, 8) {
			nd := alCons(val, nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				return xaXaoArwMatchCl(alHead(td), nd, alTail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
			}
		} else if alEqual(k, 9) {
			return xaXaoArwList(
				nth(4, fr),
				nth(6, fr),
				nth(7, fr),
				alCons([]any{7, nth(1, fr), nth(2, fr), []any{nth(3, fr), val}, nth(5, fr), nth(6, fr), nth(7, fr)}, rem),
			)
		} else if alEqual(k, 10) {
			return xaXaoArwList(
				nth(3, fr),
				nth(4, fr),
				nth(5, fr),
				alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem),
			)
		} else if alEqual(k, 11) {
			return xaXaoArwCase(nth(2, fr), nth(3, fr), nth(4, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem))
		} else if alEqual(k, 12) {
			cls := nth(2, fr)
			if pairp(cls) {
				return xaXaoArwMatchCl(
					alHead(cls),
					nil,
					alTail(cls),
					nil,
					nth(3, fr),
					nth(4, fr),
					alCons([]any{1, []any{nth(1, fr), val}}, rem),
				)
			} else {
				return xaXaoArwCo([]any{nth(1, fr), val}, rem)
			}
		} else {
			return xaXaoArwCo(xaXaoAppendDotted(nth(1, fr), val), rem)
		}
	}
}

// Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
func xaXaoAppendDotted(xs any, tl any) any {
	return xaXaoRevDotted(reverse(xs), tl)
}

// Tail-recursive helper reversing a prefix onto a possibly improper tail.
func xaXaoRevDotted(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaXaoRevDotted(alTail(rxs), alCons(alHead(rxs), acc))
	}
}

// Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
func xaXaoArwExprs(exprs any, rmap any, lex any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		return xaXaoArwExprs(alTail(exprs), rmap, lex, alCons(xaXaoArwEv(alHead(exprs), rmap, lex, nil), acc))
	}
}

// Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
func xaXaoArwParamsLoop(ps any, rmap any, lex any, acc any) any {
	if (pairp(ps) == nil) {
		if (ps == nil) {
			return reverse(acc)
		} else {
			return xaXaoAppendDotted(reverse(acc), ps)
		}
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			np := []any{alHead(p), nth(1, p), xaXaoArwEv(nth(2, p), rmap, lex, nil)}
			return xaXaoArwParamsLoop(alTail(ps), rmap, lex, alCons(np, acc))
		} else {
			return xaXaoArwParamsLoop(alTail(ps), rmap, lex, alCons(p, acc))
		}
	}
}

// Alpha-rename a return-type refinement predicate (with `result` shadowed).
func xaXaoArwRet(rt any, rmap any, lex any) any {
	if alTruthy(xaUmacRetRefP(rt)) {
		return []any{alHead(rt), xaXaoArwEv(nth(1, rt), rmap, xaAvlPut("result", true, lex), nil)}
	} else {
		return rt
	}
}

// Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
func xaXaoArwDefForm(f any, rmap any) any {
	if (rmap == nil) {
		return f
	} else {
		hdr := nth(1, f)
		fn := xaDefHdrName(hdr)
		nm := stringDowncase(alStr(fn))
		hit := xaAvlGet(nm, rmap)
		outHd := func() any { if (hit == nil) { return alHead(f) }; return alSym("def") }()
		outHdr := func() any {
			if (hit == nil) {
				return hdr
			} else if pairp(hdr) {
				return alCons(alTail(hit), alTail(hdr))
			} else {
				return alTail(hit)
			}
		}()
		ps := nth(2, f)
		lex := xaUmacBindPsAvl(ps, nil)
		nps := xaXaoArwParamsLoop(ps, rmap, lex, nil)
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		nret := func() any { if alTruthy(alHead(sig)) { return xaXaoArwRet(nth(1, sig), rmap, lex) }; return nil }()
		nbody := xaXaoArwExprs(nth(4, sig), rmap, lex, nil)
		withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), nbody) }; return nbody }()
		nrest := func() any { if alTruthy(alHead(sig)) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
		return alCons(outHd, alCons(outHdr, alCons(nps, nrest)))
	}
}

// Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
func xaXaoArwMacForm(mf any, rmap any) any {
	if (rmap == nil) {
		return mf
	} else {
		ps := nth(2, mf)
		lex := xaUmacBindPsAvl(ps, nil)
		nbody := xaXaoArwExprs(alTail(alTail(alTail(mf))), rmap, lex, nil)
		return alCons(alSym("defmacro"), alCons(nth(1, mf), alCons(ps, nbody)))
	}
}

// Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
func xaXaoMacExportedP(mf any, modExps any) any {
	mnm := stringDowncase(alStr(nth(1, mf)))
	sl := stringFind(mnm, "/", 0)
	if (sl < 0) {
		return true
	} else {
		return (!(xaAvlGet(mnm, modExps) == nil))
	}
}

// Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
func xaXaoCollectPubRmap(forms any, uid any, rmap any) any {
	if (pairp(forms) == nil) {
		return rmap
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && (xaListLen(f) >= 4)) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def") || alEqual(hn, "defun")) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(fn))
				if alTruthy(nth(2, sig)) {
					return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
				} else {
					mangled := alSym(alCat("__xam_p", alCat(alStr(uid), alCat("_", nm))))
					return xaXaoCollectPubRmap(alTail(forms), uid, xaAvlPut(nm, mangled, rmap))
				}
			} else {
				return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
			}
		} else {
			return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
		}
	}
}

// Copy entries for `ks` from one AVL map into another.
func xaXaoMergeAvlKeys(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		hit := xaAvlGet(k, src)
		return xaXaoMergeAvlKeys(
			alTail(ks),
			src,
			func() any { if (hit == nil) { return dst }; return xaAvlPut(k, alTail(hit), dst) }(),
		)
	}
}

// Overlay a unit's private mangling map on top of the shared public mangling map.
func xaXaoMergeAvl(over any, base any) any {
	if (over == nil) {
		return base
	} else {
		return xaXaoMergeAvlKeys(xaAvlKeysStk([]any{over}, nil), over, base)
	}
}

// Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
func xaXaoSplitUnitMacs(forms any, modExps any, privMacs any, expMacs any, otherForms any) any {
	if (forms == nil) {
		return []any{reverse(privMacs), reverse(expMacs), reverse(otherForms)}
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) &&
			alTruthy(xaProperListP(f)) &&
			(xaListLen(f) >= 4) &&
			symbolp(nth(1, f))) {
			if alTruthy(xaXaoMacExportedP(f, modExps)) {
				return xaXaoSplitUnitMacs(alTail(forms), modExps, privMacs, alCons(f, expMacs), otherForms)
			} else {
				return xaXaoSplitUnitMacs(alTail(forms), modExps, alCons(f, privMacs), expMacs, otherForms)
			}
		} else {
			return xaXaoSplitUnitMacs(alTail(forms), modExps, privMacs, expMacs, alCons(f, otherForms))
		}
	}
}

// Filter a form list down to `defmacro` forms whose names appear in `mset`.
func xaXaoPickMsetMacs(forms any, mset any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(xaAvlGet(stringDowncase(alStr(nth(1, f))), mset) == nil))) {
			return xaXaoPickMsetMacs(alTail(forms), mset, alCons(f, acc))
		} else {
			return xaXaoPickMsetMacs(alTail(forms), mset, acc)
		}
	}
}

// Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
// !caps: !jit
func xaXaoRunBaseWaves(forms any, baseMset any, startId any, passNum any, allowPre any, left any) any {
	actMacs := xaXaoPickMsetMacs(forms, baseMset, nil)
	if (actMacs == nil) {
		return alCons(true, forms)
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		col := xaUmacCollectMacros(actMacs, nil, nil)
		allMset := alHead(col)
		macs := alTail(col)
		hm := xaUmacIndexHelpersIn(forms, nil, nil, allowPre)
		sp := xaUmacSplitReady(macs, allMset, alHead(hm), alTail(hm), nil, nil, alCons(nil, nil), nil)
		ready := nth(0, sp)
		helpers := nth(2, sp)
		if (ready == nil) {
			return alCons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro")
		} else {
			_xchk1 := xaUmacChkNoXamIn(ready, allowPre)
			_xchk2 := xaUmacChkNoXamIn(helpers, allowPre)
			macFns := xaUmacCompileReady(ready, 0, nil, nil, nil, nil)
			walker := xaStdParseLisp(xaUmacWalkerSrc())
			bundle := xaAppendFast(helpers, xaAppendFast(macFns, walker))
			rset := xaUmacReadySet(ready, nil)
			part := xaUmacPartition(forms, rset, 0, nil, nil)
			smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
			bres := xaUmacExecBatches(bundle, alTail(part), startId, 0, nil, true, 512, left, rset, smgs)
			if (alHead(bres) == nil) {
				return bres
			} else {
				bo := alTail(bres)
				nforms := xaUmacSpliceSkel(alHead(part), nth(0, bo), nil)
				nid := nth(1, bo)
				return xaXaoRunBaseWaves(nforms, baseMset, nid, (passNum + 1), allowPre, nth(3, bo))
			}
		}
	}
}

// Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
// !caps: !jit
func xaXaoExpandPrivModMacs(um any, modExps any) any {
	sp := xaXaoSplitUnitMacs(um, modExps, nil, nil, nil)
	pmacs := nth(0, sp)
	emacs := nth(1, sp)
	others := nth(2, sp)
	if (pmacs == nil) {
		return um
	} else {
		pmset := alHead(xaUmacCollectMacros(pmacs, nil, nil))
		if (alOr(xaUmacMentionsAny(emacs, pmset), func() any { return xaUmacMentionsAny(others, pmset) }) == nil) {
			return um
		} else {
			startId := (xaUmacMaxMgLoop([]any{um}, 0) + 1)
			comb := xaAppendFast(pmacs, alCons([]any{alSym("__xa_xao_unit_sep__")}, xaAppendFast(others, emacs)))
			res := xaXaoRunBaseWaves(comb, pmset, startId, 0, nil, xaUmacTotalFuel())
			if (alHead(res) == nil) {
				panic(alCat("Macro expansion error: ", alTail(res)))
			} else {
				newAfter := xaXaoAfterSep(alTail(res))
				return xaAppendFast(pmacs, newAfter)
			}
		}
	}
}

// Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
func xaXaoIndexUnitHelpers(forms any, uid any, rmap any, hmap any, tmap any, privRaw any, pubRaw any) any {
	if (forms == nil) {
		return []any{hmap, tmap, alCons(privRaw, pubRaw)}
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(xaListLen(f) >= 4) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				if alTruthy(nth(2, sig)) {
					return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
				} else {
					origNm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
					isPub := (alEqual(hn, "def") || alEqual(hn, "defun"))
					isModPriv := ((isPub == nil) && (stringFind(origNm, "/", 0) >= 0))
					nf := xaXaoArwDefForm(f, rmap)
					nfn := xaDefHdrName(nth(1, nf))
					nm := stringDowncase(alStr(nfn))
					entry := []any{uid, origNm, nth(2, f), nfn}
					pr1 := func() any { if (alTruthy(isPub) || alTruthy(isModPriv)) { return privRaw }; return xaAvlPut(alCat(alStr(uid), alCat(":", origNm)), entry, privRaw) }()
					pu1 := func() any { if alTruthy(isPub) { return xaAvlPut(origNm, entry, pubRaw) }; return pubRaw }()
					return xaXaoIndexUnitHelpers(
						alTail(forms),
						uid,
						rmap,
						xaAvlPut(nm, alCons(uid, nf), hmap),
						tmap,
						pr1,
						pu1,
					)
				}
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				fields := xaMacStructFieldsInWith(f, nil, tpset)
				tagf := alCons(uid, f)
				h1 := xaAvlPut(alCat("make-", sn), tagf, xaAvlPut(alCat(sn, "-p"), tagf, hmap))
				h2 := xaUmacAddStructOps(sn, fields, tagf, h1)
				t1 := xaAvlPut(sn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, h2, t1, privRaw, pubRaw)
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				tagf := alCons(uid, f)
				h1 := xaAvlPut(alCat(tn, "-p"), tagf, hmap)
				h2 := xaUmacAddDataOps(alTail(alTail(f)), tagf, h1)
				t1 := xaAvlPut(tn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, h2, t1, privRaw, pubRaw)
			} else if (alEqual(hn, "type") &&
				alEqual(xaListLen(f), 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tn := nth(0, hinfo)
				tagf := alCons(uid, f)
				t1 := xaAvlPut(tn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, t1, privRaw, pubRaw)
			} else {
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
			}
		} else {
			return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
		}
	}
}

// Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
func xaXaoCollectUnitMacs(forms any, uid any, modExps any, rmap any, mset any, macsAcc any) any {
	if (forms == nil) {
		return alCons(mset, macsAcc)
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					if alTruthy(xaXaoMacExportedP(f, modExps)) {
						nf := xaXaoArwMacForm(f, rmap)
						return xaXaoCollectUnitMacs(
							alTail(forms),
							uid,
							modExps,
							rmap,
							xaAvlPut(mnm, true, mset),
							alCons(alCons(uid, nf), macsAcc),
						)
					} else {
						return xaXaoCollectUnitMacs(alTail(forms), uid, modExps, rmap, mset, macsAcc)
					}
				}
			}
		} else {
			return xaXaoCollectUnitMacs(alTail(forms), uid, modExps, rmap, mset, macsAcc)
		}
	}
}

// Collect global type headers before the macro pass flattens any unit's modules.
func xaXaoPrescanTypes(units any, acc any) any {
	if (units == nil) {
		return acc
	} else {
		return xaXaoPrescanTypes(alTail(units), xaModPrescanTypes(alHead(units), acc))
	}
}

// Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
// !caps: !jit
func xaXaoPass1Units(units any, uid any, pubRmap any, uinfoAcc any, outerTypes any) any {
	if (units == nil) {
		return alCons(pubRmap, reverse(uinfoAcc))
	} else {
		u0 := xaNormVecLits(alHead(units))
		_chk1 := xaCheckNoInternalSymsOnly(u0)
		_chk2 := xaModChkNestedModimp(u0)
		_chk3 := xaUmacChkNoXamPreOnly(u0)
		hasm := xaModHasFormsP(u0)
		modExps := func() any { if alTruthy(hasm) { return xaXaoUnitModExports(u0, nil) }; return nil }()
		um0 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaExpandModulesWithTypes(u0, outerTypes)) }; return u0 }()
		um := func() any { if alTruthy(hasm) { return xaXaoExpandPrivModMacs(um0, modExps) }; return um0 }()
		privRmap := xaXaoCollectPrivRmap(um, uid, nil)
		pubRmap1 := xaXaoCollectPubRmap(um, uid, pubRmap)
		return xaXaoPass1Units(
			alTail(units),
			(uid + 1),
			pubRmap1,
			alCons([]any{uid, modExps, um, privRmap}, uinfoAcc),
			outerTypes,
		)
	}
}

// Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
func xaXaoPass2Units(uinfos any, pubRmap any, mset any, macsAcc any, hmap any, tmap any, rawPair any, rmapsAcc any) any {
	if (uinfos == nil) {
		return []any{reverse(macsAcc), hmap, tmap, rawPair, rmapsAcc}
	} else {
		ui := alHead(uinfos)
		uid := nth(0, ui)
		modExps := nth(1, ui)
		um := nth(2, ui)
		privRmap := nth(3, ui)
		rmap := xaXaoMergeAvl(privRmap, pubRmap)
		hr := xaXaoIndexUnitHelpers(um, uid, rmap, hmap, tmap, alHead(rawPair), alTail(rawPair))
		mr := xaXaoCollectUnitMacs(um, uid, modExps, rmap, mset, macsAcc)
		return xaXaoPass2Units(
			alTail(uinfos),
			pubRmap,
			alHead(mr),
			alTail(mr),
			nth(0, hr),
			nth(1, hr),
			nth(2, hr),
			xaAvlPut(alStr(uid), rmap, rmapsAcc),
		)
	}
}

// Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
func xaXaoIndexMacMap(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		mnm := stringDowncase(alStr(nth(1, mf)))
		return xaXaoIndexMacMap(alTail(tmacs), xaAvlPut(mnm, mf, acc))
	}
}

// Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
func xaXaoSymInListP(target string, xs XaCompStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xaXaoSymInListP(target, alTail(xs))
	}
}

// Filter symbols down to ADT constructors registered in the unit-tagged helper map.
func xaXaoFilterTaggedDataSyms(syms any, hmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		hit := xaAvlGet(nm, hmap)
		if ((!(hit == nil)) &&
			pairp(alTail(hit)) &&
			pairp(alTail(alTail(hit))) &&
			symbolp(alHead(alTail(alTail(hit)))) &&
			alEqual(stringDowncase(alStr(alHead(alTail(alTail(hit))))), "data")) {
			return xaXaoFilterTaggedDataSyms(alTail(syms), hmap, alCons(alCons(nil, nm), acc))
		} else {
			return xaXaoFilterTaggedDataSyms(alTail(syms), hmap, acc)
		}
	}
}

// Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
func xaXaoSeedMacSyms(tmacs any, hmap any, tmap any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		body := alTail(alTail(alTail(mf)))
		mlex := xaUmacBindPsAvl(nth(2, mf), nil)
		bsyms := xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, nil), nil)
		allS := xaUmacAllSymsLoop([]any{body}, nil)
		acc0 := xaUmacTagValSyms(bsyms, acc)
		acc1 := xaXaoFilterTaggedDataSyms(allS, hmap, acc0)
		acc1b := xaUmacFilterTypeSyms(allS, tmap, acc1)
		acc2 := func() any { if alTruthy(xaXaoSymInListP("defmacro", allS)) { return xaUmacTagValSyms(allS, acc1b) }; return acc1b }()
		return xaXaoSeedMacSyms(alTail(tmacs), hmap, tmap, acc2)
	}
}

// Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
func xaXaoTaggedExtraSyms(hf any, hmap any) any {
	hhd := stringDowncase(alStr(alHead(hf)))
	if (alEqual(hhd, "struct") || alEqual(hhd, "defstruct")) {
		return xaUmacStructFieldTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "data") {
		return xaUmacDataVarTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "type") {
		return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(2, hf)}, nil), nil)
	} else if (alEqual(hhd, "def") ||
		alEqual(hhd, "defun") ||
		alEqual(hhd, "def-") ||
		alEqual(hhd, "defun-local")) {
		sig := xaSplitDefunSig(alTail(alTail(alTail(hf))))
		hlex := xaUmacBindPsAvl(nth(2, hf), nil)
		ts1 := xaUmacParamTypeSyms(nth(2, hf), nil)
		ts2 := func() any { if alTruthy(alHead(sig)) { return xaUmacRetTypeSyms(nth(1, sig), ts1) }; return ts1 }()
		rstk0 := xaUmacParamRefEvals(nth(2, hf), hlex, nil)
		rstk := func() any { if alTruthy(alHead(sig)) { return xaUmacRetRefEvals(nth(1, sig), hlex, rstk0) }; return rstk0 }()
		rsyms := xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, nil), ts2)
		hbody := nth(4, sig)
		return xaXaoFilterTaggedDataSyms(xaUmacAllSymsLoop([]any{hbody}, nil), hmap, rsyms)
	} else {
		return nil
	}
}

// Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
func xaXaoReachAll(todo any, hmap any, tmap any, mmap any, vseen any, tseen any, mseen any, facc any) any {
	if (todo == nil) {
		return reverse(facc)
	} else {
		it := alHead(todo)
		isTreq := alHead(it)
		nm := alTail(it)
		rem := alTail(todo)
		if alTruthy(isTreq) {
			tvis := alHead(tseen)
			temit := alTail(tseen)
			if (!(xaAvlGet(nm, tvis) == nil)) {
				return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
			} else {
				hit := xaAvlGet(nm, tmap)
				if (hit == nil) {
					return xaXaoReachAll(
						rem,
						hmap,
						tmap,
						mmap,
						vseen,
						alCons(xaAvlPut(nm, true, tvis), temit),
						mseen,
						facc,
					)
				} else {
					tagf := alTail(hit)
					uid := alHead(tagf)
					hf := alTail(tagf)
					hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
					tkey := alCat(alStr(uid), alCat(":", hnm0))
					already := (!(xaAvlGet(tkey, temit) == nil))
					tseen1 := alCons(xaAvlPut(nm, true, tvis), xaAvlPut(tkey, true, temit))
					facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
					hsyms := func() any { if alTruthy(already) { return nil }; return xaXaoTaggedExtraSyms(hf, hmap) }()
					return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
				}
			}
		} else {
			vvis := alHead(vseen)
			vemit := alTail(vseen)
			if (!(xaAvlGet(nm, vvis) == nil)) {
				return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
			} else {
				mhit := xaAvlGet(nm, mmap)
				if ((!(mhit == nil)) && (xaAvlGet(nm, mseen) == nil)) {
					mf := alTail(mhit)
					msyms := xaUmacTagValSyms(xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil), nil)
					return xaXaoReachAll(
						xaRevPrepend(msyms, rem),
						hmap,
						tmap,
						mmap,
						alCons(xaAvlPut(nm, true, vvis), vemit),
						tseen,
						xaAvlPut(nm, true, mseen),
						facc,
					)
				} else {
					hit := xaAvlGet(nm, hmap)
					if (hit == nil) {
						return xaXaoReachAll(
							rem,
							hmap,
							tmap,
							mmap,
							alCons(xaAvlPut(nm, true, vvis), vemit),
							tseen,
							mseen,
							facc,
						)
					} else {
						tagf := alTail(hit)
						uid := alHead(tagf)
						hf := alTail(tagf)
						hhd := stringDowncase(alStr(alHead(hf)))
						isType := (alEqual(hhd, "struct") ||
							alEqual(hhd, "defstruct") ||
							alEqual(hhd, "data") ||
							alEqual(hhd, "type"))
						hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
						fkey := alCat(alStr(uid), alCat(":", hnm0))
						if alTruthy(isType) {
							tvis := alHead(tseen)
							temit := alTail(tseen)
							already := (!(xaAvlGet(fkey, temit) == nil))
							vseen1 := alCons(xaAvlPut(nm, true, vvis), vemit)
							tseen1 := alCons(tvis, xaAvlPut(fkey, true, temit))
							facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
							hsyms := func() any { if alTruthy(already) { return nil }; return xaXaoTaggedExtraSyms(hf, hmap) }()
							return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
						} else {
							already := (!(xaAvlGet(fkey, vemit) == nil))
							vseen1 := alCons(xaAvlPut(nm, true, vvis), xaAvlPut(fkey, true, vemit))
							facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
							isDef := (alEqual(hhd, "def") ||
								alEqual(hhd, "defun") ||
								alEqual(hhd, "def-") ||
								alEqual(hhd, "defun-local"))
							hbody := func() any { if (alTruthy(isDef) && (already == nil)) { return nth(4, xaSplitDefunSig(alTail(alTail(alTail(hf))))) }; return nil }()
							hlex := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacBindPsAvl(nth(2, hf), nil) }; return nil }()
							hsyms0 := func() any { if alTruthy(already) { return nil }; return xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, nil), nil), nil) }()
							hsyms := func() any { if alTruthy(already) { return nil }; return xaRevPrepend(xaXaoTaggedExtraSyms(hf, hmap), hsyms0) }()
							return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)
						}
					}
				}
			}
		}
	}
}

// Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
func xaXaoMacgenSet(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		mnm := stringDowncase(alStr(nth(1, mf)))
		allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
		if alTruthy(xaXaoSymInListP("defmacro", allS)) {
			return xaXaoMacgenSet(alTail(tmacs), xaAvlPut(mnm, true, acc))
		} else {
			return xaXaoMacgenSet(alTail(tmacs), acc)
		}
	}
}

// Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
func xaXaoPickTopCalls(forms any, mgset any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(!(xaAvlGet(stringDowncase(alStr(alHead(f))), mgset) == nil))) {
			return xaXaoPickTopCalls(alTail(forms), mgset, alCons(f, acc))
		} else {
			return xaXaoPickTopCalls(alTail(forms), mgset, acc)
		}
	}
}

// Strip leading unit-id tags from `(uid . form)` pairs.
func xaXaoStripTags(tforms any, acc any) any {
	if (tforms == nil) {
		return reverse(acc)
	} else {
		return xaXaoStripTags(alTail(tforms), alCons(alTail(alHead(tforms)), acc))
	}
}

// Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
func xaXaoPickGenMacs(forms any, uid any, modExps any, rmap any, mset any, acc any) any {
	if (forms == nil) {
		return alCons(mset, acc)
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					if alTruthy(xaXaoMacExportedP(f, modExps)) {
						nf := xaXaoArwMacForm(f, rmap)
						return xaXaoPickGenMacs(
							alTail(forms),
							uid,
							modExps,
							rmap,
							xaAvlPut(mnm, true, mset),
							alCons(alCons(uid, nf), acc),
						)
					} else {
						return xaXaoPickGenMacs(alTail(forms), uid, modExps, rmap, mset, acc)
					}
				}
			}
		} else {
			return xaXaoPickGenMacs(alTail(forms), uid, modExps, rmap, mset, acc)
		}
	}
}

// Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
// !caps: !jit
func xaXaoHarvestMacgenUnits(uinfos any, mgset any, baseForms any, baseMset any, rmaps any, mset any, acc any) any {
	if (uinfos == nil) {
		return acc
	} else {
		ui := alHead(uinfos)
		uid := nth(0, ui)
		modExps := nth(1, ui)
		uforms := nth(2, ui)
		calls := xaXaoPickTopCalls(uforms, mgset, nil)
		if (calls == nil) {
			return xaXaoHarvestMacgenUnits(alTail(uinfos), mgset, baseForms, baseMset, rmaps, mset, acc)
		} else {
			startId := (xaUmacMaxMgLoop([]any{baseForms, calls}, 0) + 1)
			combined := xaAppendFast(baseForms, alCons([]any{alSym("__xa_xao_unit_sep__")}, calls))
			res := xaXaoRunBaseWaves(combined, baseMset, startId, 0, true, xaUmacTotalFuel())
			if (alHead(res) == nil) {
				panic(alCat("Macro expansion error: ", alTail(res)))
			} else {
				out := xaXaoAfterSep(alTail(res))
				rhit := xaAvlGet(alStr(uid), rmaps)
				urmap := func() any { if (rhit == nil) { return nil }; return alTail(rhit) }()
				pk := xaXaoPickGenMacs(out, uid, modExps, urmap, mset, acc)
				return xaXaoHarvestMacgenUnits(
					alTail(uinfos),
					mgset,
					baseForms,
					baseMset,
					rmaps,
					alHead(pk),
					alTail(pk),
				)
			}
		}
	}
}

// Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
func xaXaoParamNamesOnly(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaXaoParamNamesOnly(
			alTail(ps),
			alCons(func() any { if pairp(p) { return alHead(p) }; return p }(), acc),
		)
	}
}

// Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
func xaXaoCollectMgPubSyms(syms any, pubRaw any, seen any, extraTodo any, aliases any) any {
	if (syms == nil) {
		return []any{seen, extraTodo, aliases}
	} else {
		nm := alHead(syms)
		if (!(xaAvlGet(nm, seen) == nil)) {
			return xaXaoCollectMgPubSyms(alTail(syms), pubRaw, seen, extraTodo, aliases)
		} else {
			hit := xaAvlGet(nm, pubRaw)
			if (hit == nil) {
				return xaXaoCollectMgPubSyms(alTail(syms), pubRaw, seen, extraTodo, aliases)
			} else {
				info := alTail(hit)
				huid := nth(0, info)
				onm := nth(1, info)
				ps := xaXaoParamNamesOnly(nth(2, info), nil)
				msym := nth(3, info)
				fdef := []any{alSym("def"), alSym(onm), ps, alCons(msym, ps)}
				aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
				return xaXaoCollectMgPubSyms(
					alTail(syms),
					pubRaw,
					xaAvlPut(nm, true, seen),
					alCons(alCons(nil, stringDowncase(alStr(msym))), extraTodo),
					alCons(aitem, aliases),
				)
			}
		}
	}
}

// Collect public helper forwarding aliases across all macro-generating macros.
func xaXaoCollectMgPub(tmacs any, mgset any, pubRaw any, seen any, extraTodo any, aliases any) any {
	if (tmacs == nil) {
		return []any{seen, extraTodo, aliases}
	} else {
		tm := alHead(tmacs)
		mf := alTail(tm)
		mnm := stringDowncase(alStr(nth(1, mf)))
		if (xaAvlGet(mnm, mgset) == nil) {
			return xaXaoCollectMgPub(alTail(tmacs), mgset, pubRaw, seen, extraTodo, aliases)
		} else {
			allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
			r := xaXaoCollectMgPubSyms(allS, pubRaw, seen, extraTodo, aliases)
			return xaXaoCollectMgPub(alTail(tmacs), mgset, pubRaw, nth(0, r), nth(1, r), nth(2, r))
		}
	}
}

// Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
func xaXaoCollectMgPrivSyms(syms any, muid any, privRaw any, pubRaw any, seen any, privOwners any, extraTodo any, aliases any) any {
	if (syms == nil) {
		return []any{seen, privOwners, extraTodo, aliases}
	} else {
		nm := alHead(syms)
		phit := xaAvlGet(alCat(alStr(muid), alCat(":", nm)), privRaw)
		if ((phit == nil) || (!(xaAvlGet(nm, pubRaw) == nil))) {
			return xaXaoCollectMgPrivSyms(
				alTail(syms),
				muid,
				privRaw,
				pubRaw,
				seen,
				privOwners,
				extraTodo,
				aliases,
			)
		} else {
			info := alTail(phit)
			huid := nth(0, info)
			ohit := xaAvlGet(nm, privOwners)
			if ((!(ohit == nil)) && (!(alEqual(alTail(ohit), huid)))) {
				panic(alCat("Ambiguous cross-unit private macro-generator helper: ", nm))
			} else if (!(xaAvlGet(nm, seen) == nil)) {
				return xaXaoCollectMgPrivSyms(
					alTail(syms),
					muid,
					privRaw,
					pubRaw,
					seen,
					privOwners,
					extraTodo,
					aliases,
				)
			} else {
				onm := nth(1, info)
				ps := xaXaoParamNamesOnly(nth(2, info), nil)
				msym := nth(3, info)
				fdef := []any{alSym("def"), alSym(onm), ps, alCons(msym, ps)}
				aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
				return xaXaoCollectMgPrivSyms(
					alTail(syms),
					muid,
					privRaw,
					pubRaw,
					xaAvlPut(nm, true, seen),
					xaAvlPut(nm, huid, privOwners),
					alCons(alCons(nil, stringDowncase(alStr(msym))), extraTodo),
					alCons(aitem, aliases),
				)
			}
		}
	}
}

// Collect private helper forwarding aliases across all macro-generating macros.
func xaXaoCollectMgPriv(tmacs any, mgset any, privRaw any, pubRaw any, seen any, privOwners any, extraTodo any, aliases any) any {
	if (tmacs == nil) {
		return alCons(extraTodo, reverse(aliases))
	} else {
		tm := alHead(tmacs)
		muid := alHead(tm)
		mf := alTail(tm)
		mnm := stringDowncase(alStr(nth(1, mf)))
		if (xaAvlGet(mnm, mgset) == nil) {
			return xaXaoCollectMgPriv(alTail(tmacs), mgset, privRaw, pubRaw, seen, privOwners, extraTodo, aliases)
		} else {
			allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
			r := xaXaoCollectMgPrivSyms(allS, muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases)
			return xaXaoCollectMgPriv(
				alTail(tmacs),
				mgset,
				privRaw,
				pubRaw,
				nth(0, r),
				nth(1, r),
				nth(2, r),
				nth(3, r),
			)
		}
	}
}

// Collect both public and private forwarding aliases needed by macro-generating macros.
func xaXaoCollectMgAliases(tmacs any, mgset any, privRaw any, pubRaw any) any {
	pr := xaXaoCollectMgPub(tmacs, mgset, pubRaw, nil, nil, nil)
	return xaXaoCollectMgPriv(tmacs, mgset, privRaw, pubRaw, nth(0, pr), nil, nth(1, pr), nth(2, pr))
}

// Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
func xaXaoWrapPreItems(tforms any, acc any) any {
	if (tforms == nil) {
		return reverse(acc)
	} else {
		it := alHead(tforms)
		return xaXaoWrapPreItems(
			alTail(tforms),
			alCons([]any{alSym("xao-pre-item"), alHead(it), alTail(it)}, acc),
		)
	}
}

// Build an AVL set of lowercase macro names from unit-tagged macro records.
func xaXaoMacNamesSet(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mnm := stringDowncase(alStr(nth(1, alTail(alHead(tmacs)))))
		return xaXaoMacNamesSet(alTail(tmacs), xaAvlPut(mnm, true, acc))
	}
}

// Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
func xaXaoMangledOrigName(s any) any {
	low := stringDowncase(s)
	n := alLen(low)
	if alTruthy(xaUmacXamPreP(low)) {
		us := stringFind(low, "_", 7)
		if ((us > 7) && ((us + 1) < n)) {
			return alSub(low, (us + 1), n)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
func xaXaoCollectPubAliases(helpers any, pubRaw any, seen any, acc any) any {
	if (helpers == nil) {
		return alCons(seen, reverse(acc))
	} else {
		it := alHead(helpers)
		hf := alTail(it)
		if alTruthy(xaXaoIsMangledHelperP(hf)) {
			onm := xaXaoMangledOrigName(alStr(xaDefHdrName(nth(1, hf))))
			if ((onm == nil) || (!(xaAvlGet(onm, seen) == nil))) {
				return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
			} else {
				hit := xaAvlGet(onm, pubRaw)
				if ((hit == nil) || (!(alEqual(nth(0, alTail(hit)), alHead(it))))) {
					return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
				} else {
					info := alTail(hit)
					huid := nth(0, info)
					ps := xaXaoParamNamesOnly(nth(2, info), nil)
					msym := nth(3, info)
					fdef := []any{alSym("def"), alSym(onm), ps, alCons(msym, ps)}
					aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
					return xaXaoCollectPubAliases(alTail(helpers), pubRaw, xaAvlPut(onm, true, seen), alCons(aitem, acc))
				}
			}
		} else {
			return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
		}
	}
}

// Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
func xaXaoPreTypeEntries(keys any, types any, acc any) any {
	if (keys == nil) {
		return reverse(acc)
	} else {
		key := alHead(keys)
		return xaXaoPreTypeEntries(alTail(keys), types, alCons([]any{key, alTail(xaAvlGet(key, types))}, acc))
	}
}

// Include the header lookup in the prelude so its consumer uses the same struct field syntax as prelude extraction.
// !caps: !jit
func xaXaoMacroPrelude(units any) any {
	outerTypes := xaXaoPrescanTypes(units, nil)
	items := xaXaoMacroPreludeWithTypes(units, outerTypes)
	if (alTruthy(items) && alTruthy(outerTypes)) {
		return alCons([]any{
			alSym("xao-pre-types"),
			xaXaoPreTypeEntries(xaAvlKeysStk([]any{outerTypes}, nil), outerTypes, nil),
		}, items)
	} else {
		return items
	}
}

// Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
// !caps: !jit
func xaXaoMacroPreludeWithTypes(units any, outerTypes any) any {
	p1 := xaXaoPass1Units(units, 0, nil, nil, outerTypes)
	pubRmap := alHead(p1)
	uinfos := alTail(p1)
	p2 := xaXaoPass2Units(uinfos, pubRmap, nil, nil, nil, nil, alCons(nil, nil), nil)
	tmacs0 := nth(0, p2)
	hmap := nth(1, p2)
	tmap := nth(2, p2)
	rawPair := nth(3, p2)
	privRaw := alHead(rawPair)
	pubRaw := alTail(rawPair)
	rmaps := nth(4, p2)
	if (tmacs0 == nil) {
		return nil
	} else {
		mmap0 := xaXaoIndexMacMap(tmacs0, nil)
		todo0 := xaXaoSeedMacSyms(tmacs0, hmap, tmap, nil)
		helpers0 := xaXaoReachAll(todo0, hmap, tmap, mmap0, alCons(nil, nil), alCons(nil, nil), nil, nil)
		mgset := xaXaoMacgenSet(tmacs0, nil)
		if (mgset == nil) {
			pal := xaXaoCollectPubAliases(helpers0, pubRaw, nil, nil)
			items := xaXaoWrapPreItems(xaAppendFast(helpers0, tmacs0), nil)
			return xaAppendFast(items, alTail(pal))
		} else {
			alr := xaXaoCollectMgAliases(tmacs0, mgset, privRaw, pubRaw)
			alTodo := alHead(alr)
			mgAliases := alTail(alr)
			baseForms := xaAppendFast(xaXaoStripTags(helpers0, nil), xaXaoStripTags(tmacs0, nil))
			mset0 := xaXaoMacNamesSet(tmacs0, nil)
			extraTmacs := xaXaoHarvestMacgenUnits(uinfos, mgset, baseForms, mset0, rmaps, mset0, nil)
			tmacs1 := func() any { if (extraTmacs == nil) { return tmacs0 }; return xaAppendFast(tmacs0, reverse(extraTmacs)) }()
			mmap1 := xaXaoIndexMacMap(tmacs1, nil)
			todo1 := xaRevPrepend(alTodo, xaXaoSeedMacSyms(tmacs1, hmap, tmap, nil))
			helpers1 := xaXaoReachAll(todo1, hmap, tmap, mmap1, alCons(nil, nil), alCons(nil, nil), nil, nil)
			mgSeen := xaXaoAliasNamesSet(mgAliases, nil)
			pal := xaXaoCollectPubAliases(helpers1, pubRaw, mgSeen, nil)
			items := xaXaoWrapPreItems(xaAppendFast(helpers1, tmacs1), nil)
			return xaAppendFast(items, xaAppendFast(mgAliases, alTail(pal)))
		}
	}
}

// Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
func xaXaoCheckUnitSrcs(srcs any, n any) any {
	if (srcs == nil) {
		return n
	} else if (pairp(srcs) == nil) {
		panic("Malformed XAO unit source entry")
	} else if (stringp(alHead(srcs)) == nil) {
		panic("Malformed XAO unit source entry")
	} else {
		return xaXaoCheckUnitSrcs(alTail(srcs), alWrap((n + 1)))
	}
}

// Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
func xaXaoParseUnitWorker(s any) any {
	parsed := xaStdParseLisp(s)
	if alTruthy(xaAstExceedsDepthP(parsed, 200)) {
		return alSym("__xa_deep_unit")
	} else {
		return parsed
	}
}

// Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
func xaXaoVecToListRev(v any, srcv any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		it := alAt(v, i)
		val := func() any { if alEq(it, alSym("__xa_deep_unit")) { return xaStdParseLisp(alAt(srcv, i)) }; return it }()
		return xaXaoVecToListRev(v, srcv, alWrap((i - 1)), alCons(val, acc))
	}
}

// Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
func xaXaoParseUnitSrcs(srcs any, acc any) any {
	if ((acc == nil) && pairp(srcs)) {
		n := xaXaoCheckUnitSrcs(srcs, 0)
		if (n >= 4) {
			srcv := xaAirListToVec(srcs)
			pv := pmapVec(xaXaoParseUnitWorker, srcv)
			return xaXaoVecToListRev(pv, srcv, alWrap((alLen(pv) - 1)), nil)
		} else {
			return xaXaoParseUnitSrcsSeq(srcs, nil)
		}
	} else {
		return xaXaoParseUnitSrcsSeq(srcs, acc)
	}
}

// Sequential fallback parsing unit source strings into S-expression lists.
func xaXaoParseUnitSrcsSeq(srcs any, acc any) any {
	if (srcs == nil) {
		return reverse(acc)
	} else if (pairp(srcs) == nil) {
		panic("Malformed XAO unit source entry")
	} else {
		s := alHead(srcs)
		if (stringp(s) == nil) {
			panic("Malformed XAO unit source entry")
		} else {
			return xaXaoParseUnitSrcsSeq(alTail(srcs), alCons(xaStdParseLisp(s), acc))
		}
	}
}

// Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
// !caps: !jit
func xaXaoMacroPreludeSrcs(unitSrcs any) any {
	return xaXaoMacroPrelude(xaXaoParseUnitSrcs(unitSrcs, nil))
}

// Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
func xaXaoAliasNamesSet(aliases any, acc any) any {
	if (aliases == nil) {
		return acc
	} else {
		return xaXaoAliasNamesSet(alTail(aliases), xaAvlPut(nth(2, alHead(aliases)), true, acc))
	}
}

// Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
func xaXaoAfterSep(forms any) any {
	if (forms == nil) {
		panic("Internal error: XAO macro unit separator missing")
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "__xa_xao_unit_sep__")) {
			return alTail(forms)
		} else {
			return xaXaoAfterSep(alTail(forms))
		}
	}
}

// Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
func xaXaoUnitFnNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				return xaXaoUnitFnNames(
					alTail(forms),
					xaAvlPut(stringDowncase(alStr(xaDefHdrName(nth(1, f)))), true, acc),
				)
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				fields := xaMacStructFieldsInWith(f, nil, tpset)
				__th_1 := xaAvlPut(alCat("make-", sn), true, xaAvlPut(alCat(sn, "-p"), true, acc))
				__th_2 := xaUmacAddStructOps(sn, fields, true, __th_1)
				return xaXaoUnitFnNames(alTail(forms), __th_2)
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				__th_1 := acc
				__th_2 := xaAvlPut(alCat(tn, "-p"), true, __th_1)
				__th_3 := xaUmacAddDataOps(alTail(alTail(f)), true, __th_2)
				return xaXaoUnitFnNames(alTail(forms), __th_3)
			} else {
				return xaXaoUnitFnNames(alTail(forms), acc)
			}
		} else {
			return xaXaoUnitFnNames(alTail(forms), acc)
		}
	}
}

// Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
func xaXaoIsMangledHelperP(f any) any {
	fn := func() any {
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "def")) {
			return xaDefHdrName(nth(1, f))
		} else {
			return nil
		}
	}()
	return alAnd((!(fn == nil)), func() any { return xaUmacXamPreP(alStr(fn)) })
}

// Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
func xaXaoExtractOtherPrelude(pitems any, uidStr any, ufnNames any, acc any) any {
	if (pitems == nil) {
		return reverse(acc)
	} else {
		it := alHead(pitems)
		if (pairp(it) && alTruthy(xaProperListP(it)) && symbolp(alHead(it))) {
			tag := stringDowncase(alStr(alHead(it)))
			if (alEqual(tag, "xao-pre-item") && alEqual(xaListLen(it), 3)) {
				form := nth(2, it)
				if (alEqual(alStr(nth(1, it)), uidStr) && (xaXaoIsMangledHelperP(form) == nil)) {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, acc)
				} else {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, alCons(form, acc))
				}
			} else if (alEqual(tag, "xao-pre-alias") && alEqual(xaListLen(it), 4)) {
				if (alEqual(alStr(nth(1, it)), uidStr) ||
					(!(xaAvlGet(stringDowncase(alStr(nth(2, it))), ufnNames) == nil))) {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, acc)
				} else {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, alCons(nth(3, it), acc))
				}
			} else {
				panic("Malformed XAO macro prelude item")
			}
		} else {
			panic("Malformed XAO macro prelude item")
		}
	}
}

// Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
func xaXaoReadPreTypes(entries any, acc any) any {
	if (entries == nil) {
		return acc
	} else if (!pairp(entries)) {
		panic("Malformed XAO macro prelude type headers")
	} else {
		e := alHead(entries)
		if (pairp(e) &&
			stringp(alHead(e)) &&
			pairp(alTail(e)) &&
			(alTail(alTail(e)) == nil) &&
			numberp(nth(1, e)) &&
			alTruthy(xaFixnumFits(nth(1, e))) &&
			(nth(1, e) >= 0)) {
			return xaXaoReadPreTypes(alTail(entries), xaAvlPut(stringDowncase(alHead(e)), nth(1, e), acc))
		} else {
			panic("Malformed XAO macro prelude type header")
		}
	}
}

// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
// !caps: !jit
func xaXaoExpandUnit(unitForms any, preludeItems any, unitIdxStr any) any {
	uforms := xaNormVecLits(unitForms)
	prelude := xaNormVecLits(preludeItems)
	_chk1 := xaCheckNoInternalSymsOnly(uforms)
	_chk2 := xaCheckNoInternalSymsOnly(prelude)
	hasTypes := (pairp(prelude) &&
		pairp(alHead(prelude)) &&
		alEqual(alHead(alHead(prelude)), alSym("xao-pre-types")))
	_thdr := func() any {
		if (alTruthy(hasTypes) &&
			(!(pairp(alTail(alHead(prelude))) && (alTail(alTail(alHead(prelude))) == nil)))) {
			panic("Malformed XAO macro prelude type headers")
		} else {
			return true
		}
	}()
	outerTypes := func() any { if alTruthy(hasTypes) { return xaXaoReadPreTypes(nth(1, alHead(prelude)), nil) }; return nil }()
	pitems := func() any { if alTruthy(hasTypes) { return alTail(prelude) }; return prelude }()
	_chk3 := xaUmacChkNoXamPreOnly(uforms)
	_chk3b := xaUmacChkNoXamDefs(uforms)
	_chk3p := xaUmacChkNoXamIn(pitems, true)
	_nchk := xaModChkNestedModimp(uforms)
	hasm := xaModHasFormsP(uforms)
	umforms := func() any { if alTruthy(hasm) { return xaExpandModulesWithTypes(uforms, outerTypes) }; return uforms }()
	umchk := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(umforms) }; return umforms }()
	ufnNames := xaXaoUnitFnNames(umchk, nil)
	otherP := xaXaoExtractOtherPrelude(pitems, unitIdxStr, ufnNames, nil)
	pcol := xaUmacCollectMacros(otherP, nil, nil)
	pmset := alHead(pcol)
	if ((xaUmacHasDefmacroP(uforms) == nil) &&
		(hasm == nil) &&
		(xaUmacMentionsAny(uforms, pmset) == nil)) {
		return uforms
	} else {
		_clash0 := xaUmacChkFnMacroClash(umforms, xaUmacTopMacroNames(umforms, nil))
		startId := (xaUmacMaxMgLoop([]any{otherP, umforms}, 0) + 1)
		combined := xaAppendFast(otherP, alCons([]any{alSym("__xa_xao_unit_sep__")}, umforms))
		res := xaUmacRunPassH(combined, startId, 0, true, nil, xaUmacTotalFuel())
		if (alHead(res) == nil) {
			panic(alCat("Macro expansion error: ", alTail(res)))
		} else {
			uout0 := xaXaoAfterSep(alHead(alTail(res)))
			hset := alTail(alTail(res))
			uout1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(uout0)) }; return uout0 }()
			_chk4 := xaCheckNoInternalOps(uout1)
			return xaUmacPruneDeadHelpers(uout1, hset)
		}
	}
}

// Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
func xaAirDrvJoinErrs(errs any, acc any) any {
	if (errs == nil) {
		return acc
	} else if pairp(errs) {
		hd := alHead(errs)
		s := func() any { if stringp(hd) { return hd }; return alStr(hd) }()
		nxt := func() any { if alEqual(acc, "") { return s }; return xaCat3(acc, "; ", s) }()
		return xaAirDrvJoinErrs(alTail(errs), nxt)
	} else {
		s := func() any { if stringp(errs) { return errs }; return alStr(errs) }()
		if alEqual(acc, "") {
			return s
		} else {
			return xaCat3(acc, "; ", s)
		}
	}
}

// Convert a legacy compiler type code (`1` -> `i64`, primitive string -> symbol; skip struct/adt/bool/pvec/future/tup/opt) for AIR def reconstruction.
func xaAirTypeCodeToSym(tc any) any {
	if ((tc == nil) ||
		alEqual(tc, 0) ||
		alEqual(tc, "bool") ||
		alEqual(tc, "pvec") ||
		alEqual(tc, "future")) {
		return nil
	} else if alEqual(tc, 1) {
		return alSym("i64")
	} else if stringp(tc) {
		if (((alLen(tc) >= 7) && alEqual(alSub(tc, 0, 7), "struct:")) ||
			((alLen(tc) >= 4) && alEqual(alSub(tc, 0, 4), "adt:")) ||
			((alLen(tc) >= 5) && alEqual(alSub(tc, 0, 4), "tup:")) ||
			((alLen(tc) >= 5) && alEqual(alSub(tc, 0, 4), "opt:"))) {
			return nil
		} else {
			return alSym(tc)
		}
	} else {
		return nil
	}
}

// Linear membership test for a string in a capability list.
func xaAirInStrListP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaAirInStrListP(s, alTail(xs))
	}
}

// Synthesize an explicit S-expression runtime type-check predicate for a struct, ADT, or `pvec` annotation lowered to AIR.
func xaAirStructGuardExpr(varSym any, pt any, cmod any) any {
	return xaAirLCmodStructGuardExpr(varSym, pt, cmod)
}

// Wrap a multi-expression function body list in `(progn ...)` (or return its single expression / `nil`).
func xaAirBodyExpr(body any) any {
	return xaAirLCmodBodyExpr(body)
}

// Wrap a function body with an explicit runtime struct/ADT return-type check when lowering to AIR.
func xaAirWrapRetGuard(body any, rtype any, cmod any) any {
	return xaAirLCmodWrapRetGuard(body, rtype, cmod)
}

// Pair and reverse parameter names with their declared types for nested guard wrapping.
func xaAirRevParamTypes(params any, ptypes any, pacc any, tacc any) any {
	return xaAirLCmodRevParamTypes(params, ptypes, pacc, tacc)
}

// Wrap a function body in nested `(if guard ... (__xa_b_error ...))` checks for struct/ADT parameter annotations in AIR.
func xaAirWrapParamGuardsRev(rparams any, rptypes any, body any, cmod any) any {
	return xaAirLCmodWrapParamGuardsRev(rparams, rptypes, body, cmod)
}

// Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
func xaAirPickTopFn(funs any, idx any) any {
	cand := func() any { if (idx == 0) { return "__air_top_init" }; return alCat("__air_top_init_", alStr(idx)) }()
	if (xaSbGet(cand, funs) == nil) {
		return cand
	} else {
		return xaAirPickTopFn(funs, alWrap((idx + 1)))
	}
}

// Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
// and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
func xaAirPickTopFnPfx(funs any, extMap any, pfx any, idx any) any {
	cand := func() any { if (idx == 0) { return pfx }; return alCat(pfx, alCat("_", alStr(idx))) }()
	if ((xaSbGet(cand, funs) == nil) && ((extMap == nil) || (xaSbGet(cand, extMap) == nil))) {
		return cand
	} else {
		return xaAirPickTopFnPfx(funs, extMap, pfx, alWrap((idx + 1)))
	}
}

// Reattach non-struct/non-ADT type annotations onto parameter names for AIR frontend reconstruction.
func xaAirRebuildParams(params any, ptypes any, allowbig any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		p := alHead(params)
		pt := func() any { if pairp(ptypes) { return alHead(ptypes) }; return 0 }()
		tsym := func() any { if (alTruthy(allowbig) && alEqual(pt, 1)) { return nil }; return xaAirTypeCodeToSym(pt) }()
		item := func() any { if (tsym == nil) { return p }; return []any{p, tsym} }()
		npt := func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }()
		return xaAirRebuildParams(alTail(params), npt, allowbig, alCons(item, acc))
	}
}

// Format a list of capability names as `!cap` or `(!cap ...)` syntax for AIR def reconstruction.
func xaAirCapsToForm(dcaps any, acc any) any {
	if (dcaps == nil) {
		cs := reverse(acc)
		if (alTail(cs) == nil) {
			return alHead(cs)
		} else {
			return cs
		}
	} else {
		return xaAirCapsToForm(alTail(dcaps), alCons(alSym(alCat("!", alHead(dcaps))), acc))
	}
}

// Check whether any parameter type in `ptypes` needs a reconstructed struct, ADT, or `pvec` runtime guard.
func xaAirHasStructParamP(ptypes any, cmod any) any {
	if (ptypes == nil) {
		return nil
	} else {
		pt := alHead(ptypes)
		if (stringp(pt) && (!(xaAirStructGuardExpr(alSym("p"), pt, cmod) == nil))) {
			return true
		} else {
			return xaAirHasStructParamP(alTail(ptypes), cmod)
		}
	}
}

// Reconstruct a standalone typed, capability-annotated, guard-wrapped, optionally traced `(def ...)` form for AIR lowering.
func xaAirReconstructDef(fname any, frec any, cmod any) any {
	if alEqual(fname, "xa-std-lparen") {
		return []any{alSym("def"), alSym(fname), nil, xaStdLparen()}
	} else if alEqual(fname, "xa-std-rparen") {
		return []any{alSym("def"), alSym(fname), nil, xaStdRparen()}
	} else {
		oparams0 := nth(2, frec)
		body0 := nth(3, frec)
		obody1 := func() any { if (body0 == nil) { return []any{nil} }; return body0 }()
		tt := xaCmodTyptbl(cmod)
		ftypes := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		fthit := func() any { if (ftypes == nil) { return nil }; return xaSbGet(fname, ftypes) }()
		ptypes := func() any { if (fthit == nil) { return nil }; return alHead(alTail(fthit)) }()
		rtype := func() any { if (fthit == nil) { return 0 }; return alTail(alTail(fthit)) }()
		guardP := alOr(
			xaAirLCmodHasStructParamP(ptypes, cmod),
			func() any {
				return (!(xaAirStructGuardExpr(alSym("__air_ret"), rtype, cmod) == nil))
			},
		)
		renameP := alAnd(guardP, func() any { return xaAirLCmodAnyReservedParamP(oparams0) })
		params0 := func() any { if alTruthy(renameP) { return xaAirLCmodGuardFreshParams(oparams0, 0, nil) }; return oparams0 }()
		body1 := func() any { if alTruthy(renameP) { return []any{alCons(alSym("let"), alCons(xaTraceParamBnds(oparams0, params0, nil), obody1))} }; return obody1 }()
		body2 := xaAirWrapRetGuard(body1, rtype, cmod)
		tfn := xaCmodTraceFn(cmod)
		tracedP := xaTraceMatchesP(tfn, fname)
		tr := func() any { if alTruthy(tracedP) { return xaMaybeTraceFn(fname, params0, body2, cmod) }; return alCons(params0, body2) }()
		useParams := alHead(tr)
		body3 := alTail(tr)
		body := func() any {
			if (xaAirLCmodHasStructParamP(ptypes, cmod) == nil) {
				return body3
			} else {
				rp := xaAirRevParamTypes(useParams, ptypes, nil, nil)
				return xaAirWrapParamGuardsRev(alHead(rp), alTail(rp), body3, cmod)
			}
		}()
		allowbig := xaBodyIsRawI64CtorP(fname, obody1, cmod)
		tparams := xaAirRebuildParams(useParams, ptypes, allowbig, nil)
		rsym := func() any {
			if (alEqual(rtype, 1) && alTruthy(xaBodyIsRawI64RefP(obody1))) {
				return nil
			} else if (alEqual(rtype, 0) && alEqual(xaCmodDeclaredRetcnt(fname, cmod), 1)) {
				return alSym("any")
			} else {
				return xaAirTypeCodeToSym(rtype)
			}
		}()
		fncaps := xaCmodFncaps(cmod)
		chit := func() any { if (fncaps == nil) { return nil }; return xaSbGet(fname, fncaps) }()
		cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
		dcaps0 := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
		needIo := alAnd(
			(!(tfn == nil)),
			func() any {
				return alOr(
					tracedP,
					func() any {
						return ((alLen(fname) < 7) || (!(alEqual(alSub(fname, 0, 7), "xa-std-"))))
					},
				)
			},
		)
		dcaps := func() any { if (alTruthy(needIo) && (xaAirInStrListP("io", dcaps0) == nil)) { return alCons("io", dcaps0) }; return dcaps0 }()
		tail1 := func() any { if (dcaps == nil) { return body }; return alCons(xaAirCapsToForm(dcaps, nil), body) }()
		tail2 := func() any { if (rsym == nil) { return tail1 }; return alCons(alSym("->"), alCons(rsym, tail1)) }()
		return alCons(alSym("def"), alCons(alSym(fname), alCons(tparams, tail2)))
	}
}

// Reconstruct all top-level function definitions from a scanned `cmod` in declaration order for AIR lowering.
func xaAirReconstructDefsLoop(names any, cmod any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fname := alHead(names)
		fhit := xaSbGet(fname, xaCmodXcmfuns(cmod))
		if (fhit == nil) {
			return xaAirReconstructDefsLoop(alTail(names), cmod, acc)
		} else {
			return xaAirReconstructDefsLoop(
				alTail(names),
				cmod,
				alCons(xaAirReconstructDef(fname, alTail(fhit), cmod), acc),
			)
		}
	}
}

// Reconstruct the full list of top-level defs and init expressions from a `cmod` for AIR lowering.
func xaAirReconstructForms(cmod any) any {
	return xaAppendFast(xaAirReconstructDefsLoop(xaCmodXcmfunord(cmod), cmod, nil), xaCmodXcmtops(cmod))
}

// Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
func xaAirBuildFnLblMapLoop(names any, cmod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		fhit := xaSbGet(fname, xaCmodXcmfuns(cmod))
		if (fhit == nil) {
			return xaAirBuildFnLblMapLoop(alTail(names), cmod, acc)
		} else {
			frec := alTail(fhit)
			fid := alHead(frec)
			arity := nth(1, frec)
			flbl := xaFnLblOf(fid, fname, cmod)
			clbl := xaCloLblOf(fid, fname, cmod)
			return xaAirBuildFnLblMapLoop(alTail(names), cmod, xaSbPut(fname, []any{flbl, clbl, arity, fid}, acc))
		}
	}
}

// Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
func xaAirBuildFnLblMap(cmod any, topFn any) any {
	m0 := xaAirBuildFnLblMapLoop(xaCmodXcmfunord(cmod), cmod, map[any]any{})
	if (xaCmodXcmtops(cmod) == nil) {
		return m0
	} else {
		return xaSbPut(topFn, []any{alCat("xfn_", topFn), alCat("xclo_", topFn), 0, nil}, m0)
	}
}

// Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
func xaAirBuildDataMapLoop(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		lbl := nth(0, it)
		kind := nth(1, it)
		payload := nth(2, it)
		return xaAirBuildDataMapLoop(alTail(items), xaSbPut(lbl, []any{kind, payload}, acc))
	}
}

// Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
func xaAirExtraPubStdP(nm any) any {
	return (alEqual(nm, "map-get-or") ||
		alEqual(nm, "get-or") ||
		alEqual(nm, "vec-get-or") ||
		alEqual(nm, "pvec-get-or") ||
		alEqual(nm, "list-head-or") ||
		alEqual(nm, "try-parse-lisp"))
}

// Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
// functions vs user-defined roots.
func xaAirEmbeddedStdFnP(nm any, locals any) any {
	n := alLen(nm)
	return alOr(
		((n >= 7) && alEqual(alSub(nm, 0, 7), "xa-std-")),
		func() any {
			return alOr(
				alAnd(
					(n >= 8),
					func() any {
						return alAnd(alEqual(alSub(nm, 0, 8), "xa-pvec-"), func() any { return xaSbGetVal(nm, locals) })
					},
				),
				func() any {
					return alOr(
						xaStdTwinNameP(nm),
						func() any {
							return alOr(xaPubStdNameP(nm), func() any { return xaAirExtraPubStdP(nm) })
						},
					)
				},
			)
		},
	)
}

// Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
func xaAirCollectUserRoots(names any, locals any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		return xaAirCollectUserRoots(
			alTail(names),
			locals,
			func() any { if alTruthy(xaAirEmbeddedStdFnP(nm, locals)) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a symbol needs.
func xaAirHookMaskSym(sn0 any, mask any) any {
	sn := xaBiName(sn0)
	if alEqual(sn, "parse-lisp") {
		return (mask | 1)
	} else if alEqual(sn, "format-program") {
		return (mask | 2)
	} else if alEqual(sn, "map-keys") {
		return (mask | 4)
	} else if (alEqual(sn, "eval") || ((alLen(sn) >= 7) && alEqual(alSub(sn, 0, 7), "xa-jit-"))) {
		return (mask | 16)
	} else if (alEqual(sn, "try-parse-lisp") || alEqual(sn, "xa-std-parse-lisp-try")) {
		return (mask | 33)
	} else if alTruthy(xaStdTwinNameP(sn)) {
		return (mask | 32)
	} else if (alTruthy(xaPubStdNameP(sn)) ||
		alTruthy(xaAirExtraPubStdP(sn)) ||
		alEqual(sn, "unquote-splicing")) {
		return (mask | 32)
	} else {
		return mask
	}
}

// Walk expanded forms only until all requested hooks are found. Keep the active subtree out of the worklist.
func xaAirHookMaskWalk(x any, stk any, mask any, want any) any {
	if ((mask & want) == want) {
		return mask
	} else if pairp(x) {
		return xaAirHookMaskWalk(alHead(x), alCons(alTail(x), stk), mask, want)
	} else {
		next := func() any { if symbolp(x) { return xaAirHookMaskSym(stringDowncase(alStr(x)), mask) }; return mask }()
		if (stk == nil) {
			return next
		} else {
			return xaAirHookMaskWalk(alHead(stk), alTail(stk), next, want)
		}
	}
}

// Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
func xaAirNeededHookMask(forms any, noStdHooksP any, hasUserStd any) any {
	if alTruthy(hasUserStd) {
		return 0
	} else {
		return xaAirHookMaskWalk(
			forms,
			nil,
			0,
			func() any { if alTruthy(noStdHooksP) { return 32 }; return 53 }(),
		)
	}
}

// Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
func xaAirStdRoots(noStdHooksP any, mask any, tfn any) any {
	r0 := func() any { if ((!(tfn == nil)) && (alLen(tfn) > 0)) { return []any{"xa-std-json-str"} }; return nil }()
	r1 := func() any { if ((noStdHooksP == nil) && ((!((mask & 4) == 0)) || (!((mask & 16) == 0)))) { return alCons("xa-std-sort-keys", r0) }; return r0 }()
	r2 := func() any { if (noStdHooksP == nil) { return alCons("xa-std-format-program", r1) }; return r1 }()
	r3 := func() any { if ((noStdHooksP == nil) && ((!((mask & 1) == 0)) || (!((mask & 16) == 0)))) { return alCons("xa-std-parse-lisp", r2) }; return r2 }()
	r4 := func() any { if (noStdHooksP == nil) { return alCons("xa-std-f64-parse", alCons("xa-std-format-sexp", r3)) }; return r3 }()
	if (!((mask & 32) == 0)) {
		return alCons("pvec-empty", alCons("pvecp", alCons("pvec-len", alCons("pvec-ref", alCons("pvec-set", alCons("pvec-push", alCons("map-get-or", alCons("get-or", alCons("vec-get-or", alCons("pvec-get-or", alCons("list-head-or", alCons("try-parse-lisp", r4))))))))))))
	} else {
		return r4
	}
}

// Seed and visit public roots, stopping when every definition is already proven reachable.
func xaAirShakeAllLoop(work any, funs any, vis any, remaining any) any {
	if (alLen(vis) == remaining) {
		return nil
	} else if (work == nil) {
		return vis
	} else {
		frec := xaSbGetVal(alHead(work), funs)
		res := xaRefScanLoop(nth(3, frec), funs, vis, alTail(work))
		return xaAirShakeAllLoop(alTail(res), funs, alHead(res), remaining)
	}
}

// Use a saturated reachable set to retain the original function order without walking every public body.
func xaAirShakeAllStd(mod any) any {
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	pubs := xaShakeCollectPub(names, xaCmodXcmlocals(mod), nil)
	stds := []any{
		"xa-std-parse-lisp",
		"xa-std-format-sexp",
		"xa-std-format-program",
		"xa-std-sort-keys",
		"xa-std-f64-parse",
	}
	tfn := xaCmodTraceFn(mod)
	roots := func() any { if ((!(tfn == nil)) && (alLen(tfn) > 0)) { return alCons("xa-std-json-str", stds) }; return stds }()
	seeds := xaShakeSeedNames(roots, funs, map[any]any{}, nil)
	r1 := xaShakeSeedNames(pubs, funs, alHead(seeds), alTail(seeds))
	r2 := xaRefScanLoop(xaCmodXcmtops(mod), funs, alHead(r1), alTail(r1))
	vis := xaAirShakeAllLoop(alTail(r2), funs, alHead(r2), alLen(funs))
	if (vis == nil) {
		return mod
	} else {
		kept := xaShakeFilterOrd(names, vis, nil)
		v := alTail(alTail(alTail(mod)))
		return xaCmodWithV(mod, alPut(v, 1, kept))
	}
}

// Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required stdlib hook roots.
func xaAirShakeMod(mod any, force any, stdRoots any, keepAllStdP any) any {
	if alTruthy(keepAllStdP) {
		if (alTruthy(force) && (xaCmodXcmexports(mod) == nil) && (!(xaCmodXcmfuns(mod) == nil))) {
			return xaAirShakeAllStd(mod)
		} else {
			return xaShakeModOpts(mod, force, true)
		}
	} else {
		exps := xaCmodXcmexports(mod)
		funs := xaCmodXcmfuns(mod)
		r0 := xaShakeSeedNames(stdRoots, funs, nil, nil)
		if ((exps == nil) && (force == nil)) {
			return xaShakeModFinish(
				mod,
				xaAirCollectUserRoots(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil),
				r0,
			)
		} else if (exps == nil) {
			return xaShakeModPub(mod, r0)
		} else {
			return xaShakeModFinish(mod, exps, r0)
		}
	}
}

// Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
// !caps: (!jit !io !try)
func xaAirPrepCmodOpts(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any) any {
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	tcMode := func() any {
		if (alTruthy(noTc) && alTruthy(strictTc)) {
			panic("CLI error: --strict-types cannot be combined with --no-typecheck")
		} else if alTruthy(noTc) {
			return true
		} else if alTruthy(strictTc) {
			return alSym("strict")
		} else {
			return nil
		}
	}()
	return xaAirPrepCmodTc(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		noStdHooksP,
		tcMode,
		nil,
	)
}

// `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
// instead of reading process argv (so it needs no `!io`), and `pre-p` for pre-macro-expanded forms.
// !caps: (!jit !try)
func xaAirPrepCmodTc(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any, tcMode any, preP any) any {
	cspec := xaParseCapsSpec(capsStr)
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	cflags0 := func() any { if (alTruthy(contracts) || (!(cspec == nil)) || (!(tfn == nil))) { return []any{contracts, cspec, nil, tfn} }; return nil }()
	strictTc := alEq(tcMode, alSym("strict"))
	noTc := ((!alTruthy(strictTc)) && (!(tcMode == nil)))
	cflags := xaCflagsWithTc(cflags0, noTc, strictTc)
	uforms := func() any { if alTruthy(preP) { return forms }; return xaExpandUserMacros(forms) }()
	hasUserStd := (!(xaPrepUserStdDefs(uforms, nil) == nil))
	hmask := xaAirNeededHookMask(uforms, noStdHooksP, hasUserStd)
	needEmbed := alOr(
		(noStdHooksP == nil),
		func() any {
			return alOr(hasUserStd, func() any { return ((!(tfn == nil)) || (!((hmask & 32) == 0))) })
		},
	)
	pforms := xaPrepFormsWith(uforms, needEmbed)
	stdRoots := xaAirStdRoots(noStdHooksP, hmask, tfn)
	mod0a := xaCmodNew()
	xcmo2 := func() any { if (alTruthy(o2) || (!(cflags == nil))) { return []any{o2, nil, nil, cflags} }; return nil }()
	mod0 := xaCmodUpd(
		mod0a,
		_prof,
		prof,
		_pure,
		func() any { if alTruthy(pure) { return true }; return true }(),
		_o2,
		xcmo2,
	)
	mod1 := xaScanTopLoopPre(pforms, mod0)
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, (shk == nil)))
	mod1s := xaAirShakeMod(mod1u, shk, stdRoots, hasUserStd)
	mod1c := xaCheckCapsMod(func() any { if ((shk == nil) || (xaCmodCaps(mod1s) == nil)) { return mod1s }; return xaCheckFnCapsMod(mod1s, true) }())
	mres0 := func() any { if alTruthy(o2) { return xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), nil) }; return nil }()
	prety := func() any { if alTruthy(o2) { return xaO2PrecheckTypesWith(mod1c, mres0) }; return nil }()
	mod1pre := func() any { if alTruthy(o2) { return xaO2PrecheckModWith(mod1c, mres0) }; return mod1c }()
	mod1t := func() any { if alTruthy(o2) { return nth(0, xaO2TransformModMresOpts(mod1pre, mres0, (!(prety == nil)))) }; return mod1pre }()
	return xaTraceCacheRetcounts(xaInferTypesModOpts(mod1t, (prety == nil), true))
}

// Standard AIR frontend preparation wrapper with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaAirPrepCmod(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, nil)
}

// Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
// function's intermediate forms are live at a time (no materialized H-opt or H2L module).
func xaAirOptHlFnsLoop(fns any, dataKinds any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHlFnsLoop(
			alTail(fns),
			dataKinds,
			alCons(xaAirOptLFn(xaAirH2lFnWithData(xaAirOptHFn(alHead(fns)), dataKinds)), acc),
		)
	}
}

// Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
// The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
// final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
// before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
func xaAirOptCompileHmodOpts(fastP any, hmod any, noInlineP any) any {
	if alTruthy(fastP) {
		hlr := xaAirH2lMod(hmod)
		if alTruthy(xaAirErrP(hlr)) {
			panic(alTail(hlr))
		} else {
			return alTail(hlr)
		}
	} else if (!(pairp(hmod) && alEq(alHead(hmod), alSym("air-mod")))) {
		panic("xa-air-opt-h-mod: expected air-mod record")
	} else {
		hmod1 := func() any { if alTruthy(noInlineP) { return hmod }; return xaAirOptHInlineMod(hmod) }()
		dataKinds := xaAirH2lBuildDataKinds(xaAirModData(hmod1), map[any]any{})
		privP := xaAirVHasAttrP(xaAirModAttrs(hmod1), "privileged")
		lfns := xaAirLFixEffectsOpts(xaAirOptHlFnsLoop(xaAirModFuncs(hmod1), dataKinds, nil), privP)
		return xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), lfns, xaAirModAttrs(hmod1))
	}
}

// Optimize and lower an AIR-H module to AIR-L with inlining enabled.
func xaAirOptCompileHmod(fastP any, hmod any) any {
	return xaAirOptCompileHmodOpts(fastP, hmod, nil)
}

// Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
func xaAirOptVerifyHmodOpts(sb any, hmod any, noInlineP any) any {
	hor := func() any { if alTruthy(sb) { return xaAirOk(hmod) }; return xaAirOptHModOpts(hmod, noInlineP) }()
	if alTruthy(xaAirErrP(hor)) {
		panic(alTail(hor))
	} else {
		hmod1 := alTail(hor)
		vr1 := xaAirVerifyMod(hmod1)
		if (alHead(vr1) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr1), ""))
		} else {
			hlr := xaAirH2lMod(hmod1)
			if alTruthy(xaAirErrP(hlr)) {
				panic(alTail(hlr))
			} else {
				lor := func() any { if alTruthy(sb) { return hlr }; return xaAirOptLMod(alTail(hlr)) }()
				if alTruthy(xaAirErrP(lor)) {
					panic(alTail(lor))
				} else {
					lmod := alTail(lor)
					vr2 := xaAirVerifyMod(lmod)
					if (alHead(vr2) == nil) {
						panic(xaAirDrvJoinErrs(nth(1, vr2), ""))
					} else {
						return lmod
					}
				}
			}
		}
	}
}

// Optimize, lower, and verify an AIR-H module with inlining enabled.
func xaAirOptVerifyHmod(sb any, hmod any) any {
	return xaAirOptVerifyHmodOpts(sb, hmod, nil)
}

// Lower reconstructed forms into AIR-H and run verified H->L optimization for AIR text emission.
func xaAirLowerAndOpt(cmod any, rforms any, topFn any) any {
	lr := xaAirLowerModFormsOpts("module", rforms, topFn, xaAirLCmodPureCloP(cmod, true))
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		return xaAirOptVerifyHmod(xaCmodSandboxP(cmod), alTail(lr))
	}
}

// Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
func xaStrLastByte(s any, ch any, i any) any {
	if (i < 0) {
		return -1
	} else if alEqual(alAt(s, i), ch) {
		return i
	} else {
		return xaStrLastByte(s, ch, (i - 1))
	}
}

// Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
func xaAirLamOwner(fname any) any {
	n := alLen(fname)
	if ((n > 10) && alEqual(alSub(fname, 0, 10), "__air_lam_")) {
		us := xaStrLastByte(fname, 95, alWrap((n - 1)))
		if (us > 10) {
			return alSub(fname, 10, us)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
func xaAirRegLiftedLamsPfxLoop(funcs any, fnLblMap any, objpfx any, idx any) any {
	if (funcs == nil) {
		return fnLblMap
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		if (xaSbGet(fname, fnLblMap) == nil) {
			owner := xaAirLamOwner(fname)
			ohit := func() any { if (owner == nil) { return nil }; return xaSbGet(owner, fnLblMap) }()
			ofid := func() any { if ((!(ohit == nil)) && pairp(alTail(alTail(alTail(alTail(ohit)))))) { return nth(3, alTail(ohit)) }; return nil }()
			flbl := xaCat3(objpfx, "xfn_lam_", alStr(idx))
			clbl := func() any { if (ofid == nil) { return xaCat3(objpfx, "xclo_lam_t_", alStr(idx)) }; return xaCat4(objpfx, "xclo_lam_f", alStr(ofid), alCat("_", alStr(idx))) }()
			arity := xaListLen(xaAirFnParams(afn))
			return xaAirRegLiftedLamsPfxLoop(
				alTail(funcs),
				xaSbPut(fname, []any{flbl, clbl, arity}, fnLblMap),
				objpfx,
				(idx + 1),
			)
		} else {
			return xaAirRegLiftedLamsPfxLoop(alTail(funcs), fnLblMap, objpfx, idx)
		}
	}
}

// Register lifted AIR lambda labels with an empty object prefix.
func xaAirRegLiftedLamsLoop(funcs any, fnLblMap any, idx any) any {
	return xaAirRegLiftedLamsPfxLoop(funcs, fnLblMap, "", idx)
}

// Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
func xaAirEmitLamClosLoop(funcs any, fnLblMap any, topFn any, funs any, dacc any) any {
	if (funcs == nil) {
		return dacc
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		if ((xaSbGet(fname, funs) == nil) && (!(alEqual(fname, topFn)))) {
			hit := xaSbGet(fname, fnLblMap)
			if (hit == nil) {
				return xaAirEmitLamClosLoop(alTail(funcs), fnLblMap, topFn, funs, dacc)
			} else {
				spec := alTail(hit)
				flbl := nth(0, spec)
				clbl := nth(1, spec)
				arity := nth(2, spec)
				return xaAirEmitLamClosLoop(
					alTail(funcs),
					fnLblMap,
					topFn,
					funs,
					xaRtDataBclo(clbl, flbl, arity, dacc),
				)
			}
		} else {
			return xaAirEmitLamClosLoop(alTail(funcs), fnLblMap, topFn, funs, dacc)
		}
	}
}

// Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
func xaAirEmitLamClos(funcs any, fnLblMap any, topFn any, cmod any) any {
	dacc := xaAirEmitLamClosLoop(funcs, fnLblMap, topFn, xaCmodXcmfuns(cmod), xaCmodXcmdata(cmod))
	return xaCmodUpd(cmod, _data, dacc)
}

// Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
func xaAirAttachProfFidOne(afn any, funs any, topFn any) any {
	fname := xaAirFnName(afn)
	fhit := func() any { if alEqual(fname, topFn) { return nil }; return xaSbGet(fname, funs) }()
	if (fhit == nil) {
		return afn
	} else {
		return xaAirMkFn(
			xaAirFnName(afn),
			xaAirFnParams(afn),
			xaAirFnRets(afn),
			xaAirFnEffects(afn),
			xaAirFnCaps(afn),
			xaAirFnBlocks(afn),
			xaAirFnValtbl(afn),
			xaAirFnValord(afn),
			xaAirFnBlkidx(afn),
			alCons([]any{"prof-fid", alHead(alTail(fhit))}, xaAirFnAttrs(afn)),
		)
	}
}

// Attach profiling function IDs across a list of AIR functions.
func xaAirAttachProfFidsLoop(funcs any, funs any, topFn any, acc any) any {
	if (funcs == nil) {
		return reverse(acc)
	} else {
		return xaAirAttachProfFidsLoop(
			alTail(funcs),
			funs,
			topFn,
			alCons(xaAirAttachProfFidOne(alHead(funcs), funs, topFn), acc),
		)
	}
}

// Pre-intern AIR module strings, symbols, and bignums into `cmod` before parallel x86-64 codegen workers fork.
func xaAirPreinternDataLoop(items any, mod any) any {
	if (items == nil) {
		return mod
	} else {
		it := alHead(items)
		kind := nth(1, it)
		payload := nth(2, it)
		if (alEqual(kind, "string") || (alEqual(kind, "bytes") && stringp(payload))) {
			if (alLen(payload) > 0) {
				return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternStr(payload, mod)))
			} else {
				return xaAirPreinternDataLoop(alTail(items), mod)
			}
		} else if alEqual(kind, "symbol") {
			low := stringDowncase(alStr(payload))
			if alEqual(low, "t") {
				return xaAirPreinternDataLoop(alTail(items), mod)
			} else {
				return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternSym(low, mod)))
			}
		} else if alEqual(kind, "bigint") {
			dec := func() any { if stringp(payload) { return payload }; return numberToString(payload) }()
			return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternBig(dec, mod)))
		} else {
			return xaAirPreinternDataLoop(alTail(items), mod)
		}
	}
}

// Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
// !caps: (!jit !io !try)
func xaEmitAirText(forms any, capsStr any, shk any, o2 any) any {
	cmod := xaAirPrepCmod(forms, capsStr, shk, nil, true, o2, nil, nil)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hmod := alTail(lr)
		vr := xaAirVerifyMod(hmod)
		if (alHead(vr) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr), ""))
		} else {
			return xaAirPrintMod(hmod)
		}
	}
}

// Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
// !caps: (!jit !io !try)
func xaEmitAirLText(forms any, capsStr any, shk any, o2 any) any {
	cmod := xaAirPrepCmod(forms, capsStr, shk, nil, true, o2, nil, nil)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		lmod := xaAirOptVerifyHmod(xaCmodSandboxP(cmod), alTail(lr))
		return xaAirPrintMod(lmod)
	}
}

// Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
func xaAirH2lText(src any) any {
	pr := xaAirParseStr(src)
	if (alHead(pr) == nil) {
		panic(alTail(pr))
	} else {
		hmod := alTail(pr)
		vr1 := xaAirVerifyMod(hmod)
		if (alHead(vr1) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr1), ""))
		} else {
			lr := xaAirH2lMod(hmod)
			if alTruthy(xaAirErrP(lr)) {
				panic(alTail(lr))
			} else {
				lmod := alTail(lr)
				vr2 := xaAirVerifyMod(lmod)
				if (alHead(vr2) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr2), ""))
				} else {
					return xaAirPrintMod(lmod)
				}
			}
		}
	}
}

// Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
func xaAirLowerSrcHText(src any) any {
	r := xaAirLowerToText("src_mod", src)
	if alTruthy(xaAirErrP(r)) {
		panic(alTail(r))
	} else {
		return alTail(r)
	}
}

// Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
func xaAirLowerSrcLText(src any) any {
	r := xaAirLowerToLText("src_mod", src)
	if alTruthy(xaAirErrP(r)) {
		panic(alTail(r))
	} else {
		return alTail(r)
	}
}

// Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --air).
// Format:
//   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts>) ...))
func xaDumpAirMirFnsLoop(funcs any, fnLblMap any, dataMap any, cmod any, acc any) any {
	if (funcs == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, nil, true)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			meta := nth(2, payload)
			nGcSlots := nth(1, meta)
			totBytes := nth(2, meta)
			noguardP := xaAirVHasAttrP(xaAirFnAttrs(afn), "noguard")
			opt := xaPeepholeForMod(irList, newCmod)
			ninsts := xaNormInsts(opt)
			flbl := xaBeX64FnLbl(xaAirFnName(afn), fnLblMap)
			entry := xaCat5(
				xaCat5("(", xaIrSexpEsc(flbl), " ", alStr(nGcSlots), " "),
				alStr(totBytes),
				func() any { if alTruthy(noguardP) { return " t\n" }; return " nil\n" }(),
				xaIrSexpList(ninsts),
				")\n",
			)
			return xaDumpAirMirFnsLoop(alTail(funcs), fnLblMap, dataMap, newCmod, alCons(entry, acc))
		}
	}
}

// Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
// stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
// !caps: (!jit !io !try)
func xaDumpAirMirSexpCore(forms any, m4bP any, o2 any) any {
	cmod0 := func() any { if alTruthy(m4bP) { return xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true) }; return xaAirPrepCmod(forms, "all", nil, nil, true, o2, nil, nil) }()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	sh := xaAirPrintMod(hmod)
	sl := xaAirPrintMod(lmod)
	smir := xaDumpAirMirFnsLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, alCons("(\n", nil))
	modeStr := func() any {
		if alTruthy(m4bP) {
			if alTruthy(o2) {
				return "\"air-m4b-o2\""
			} else {
				return "\"air-m4b\""
			}
		} else if alTruthy(o2) {
			return "\"air-o2\""
		} else {
			return "\"air\""
		}
	}()
	return xaCat5(xaCat4("(xa-air-mir-dump ", modeStr, "\n", sh), "\n", sl, "\n", alCat(smir, ")\n"))
}

// Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirMirTo(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, nil, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirMirO2To(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, nil, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirM4bMirTo(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, true, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
func xaAirCompileFnsTgtLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any, target any) any {
	if (funcs == nil) {
		return alCons(cmod, sst)
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithTgt(
			afn,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
			target,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			opt := xaPeepholeForMod(irList, newCmod)
			nsst := xaStreamAddFnIr(opt, 4194304, sst)
			return xaAirCompileFnsTgtLoop(alTail(funcs), fnLblMap, dataMap, newCmod, fastRaP, nsst, target)
		}
	}
}

// Sequentially compile AIR-L functions using the default x86-64 RA target.
func xaAirCompileFnsLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any) any {
	return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64())
}

// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
func xaAirParCompileChunkLoop(funcs any, fnLblMap any, dataMap any, mod any, fastRaP any, sst any, sdefs any, target any) any {
	if (funcs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithTgt(
			afn,
			fnLblMap,
			dataMap,
			mod,
			fastRaP,
			(!(xaCmodSandboxP(mod) == nil)),
			target,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(irList, newMod) }; return xaPeepholeO2(irList) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirParCompileChunkLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaParResetCode(newMod),
				fastRaP,
				nsst,
				nsdefs,
				target,
			)
		}
	}
}

// Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
func xaAirParCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	m0 := xaCmodUpd(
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
	target := xaAirRaTargetX64()
	res := xaAirParCompileChunkLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		fastRaP,
		xaStreamNew(0, nil),
		nil,
		target,
	)
	mf := alHead(res)
	csst := nth(1, res)
	sdefs := nth(2, res)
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
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
}

// Deterministic round-robin bucket distributor for balanced parallel compilation chunks
func xaAirRrDealLoop(items any, k any, nworkers any, bmap any) any {
	if (items == nil) {
		return bmap
	} else {
		cur := xaSbGetVal(k, bmap)
		nbmap := xaSbPut(k, alCons(alHead(items), cur), bmap)
		nk := alWrap((k + 1))
		nk2 := func() any { if (nk >= nworkers) { return 0 }; return nk }()
		return xaAirRrDealLoop(alTail(items), nk2, nworkers, nbmap)
	}
}

// Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
func xaAirRrBuildChunksLoop(bmap any, k any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{(id0 + ((k + 1) * idStep)), reverse(xaSbGetVal(k, bmap)), a1, a2, a3, a4, a5}
		return xaAirRrBuildChunksLoop(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
func xaAirSplitChunksRr(items any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any) any {
	bmap := xaAirRrDealLoop(items, 0, nworkers, map[any]any{})
	return xaAirRrBuildChunksLoop(bmap, 0, nworkers, id0, idStep, a1, a2, a3, a4, a5, nil)
}

// Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
func xaAirStripCmodWorker(cmodp any, prof any) any {
	if (prof == nil) {
		m1 := xaCmodUpd(cmodp, _funs, nil, _tops, nil)
		if (xaCmodTyptbl(m1) == nil) {
			return m1
		} else {
			return xaCmodSetTyptbl(m1, nil)
		}
	} else {
		return cmodp
	}
}

// Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
func xaAirParCompileFns(funcs any, modData any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst0 any) any {
	nAirFns := xaListLen(funcs)
	if ((nAirFns >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaAirPreinternDataLoop(modData, cmod)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksRr(funcs, nworkers, id0, 10000000, cmodw, fnLblMap, dataMap, fastRaP, nil)
		resVec := pmapVec(xaAirParCompileChunk, tasks)
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		return xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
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
	} else {
		return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0)
	}
}

// Compile one native runtime routine on the live path, retaining any module data it emits.
func xaAirParRtCompileOne(form any, targetS any, sigs any, fnLblMap any, dataMap any, mod any, target any) any {
	afn := xaAirRtLowerRoutineSigs(form, targetS, sigs)
	res := xaBeX64CompileFnWithTgt(
		afn,
		fnLblMap,
		dataMap,
		mod,
		nil,
		(!(xaCmodSandboxP(mod) == nil)),
		target,
	)
	if alTruthy(xaAirErrP(res)) {
		panic(alTail(res))
	} else {
		payload := alTail(res)
		newMod := nth(1, payload)
		ir := alHead(payload)
		opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(ir, newMod) }; return xaPeepholeO2(ir) }()
		return []any{opt, xaParResetCode(newMod), afn}
	}
}

// Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
// has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
// boundary, so a single template layout reproduces the live bytes at any chunk position.
func xaAirParRtLowerCompileLoop(rforms any, targetS any, sigs any, bcloTbl any, fnLblMap any, dataMap any, mod any, sst any, sdefs any, target any, bacc any, tmpl any) any {
	if (rforms == nil) {
		return []any{mod, sst, sdefs, reverse(bacc)}
	} else {
		form := alHead(rforms)
		start := xaAirM4bTmplFind(tmpl, xaAirRtRoutineName(form), mod)
		if (start == nil) {
			res := xaAirParRtCompileOne(form, targetS, sigs, fnLblMap, dataMap, mod, target)
			opt := alHead(res)
			sst1 := func() any { if alTruthy(xaAirM4bTmplAlignP(opt)) { return xaAirM4bTmplAlign(sst) }; return sst }()
			nsst := xaStreamAddFnIr(opt, 0, sst1)
			nsdefs := xaParCollectStrDefs(opt, nth(1, nsst), sdefs)
			nbacc := func() any { if (bcloTbl == nil) { return bacc }; return alCons(xaAirRtFnBcloList(nth(2, res), bcloTbl), bacc) }()
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				nth(1, res),
				nsst,
				nsdefs,
				target,
				nbacc,
				tmpl,
			)
		} else {
			res := xaAirM4bTmplLink(tmpl, start, mod, sst, sdefs)
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				alHead(res),
				nth(1, res),
				nth(2, res),
				target,
				func() any { if (bcloTbl == nil) { return bacc }; return alCons(nth(3, res), bacc) }(),
				tmpl,
			)
		}
	}
}

// Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
// record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
func xaAirParRtLowerCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkRforms := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	sigs := nth(5, task)
	opts := nth(6, task)
	m0 := xaCmodUpd(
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
	target := xaAirRaTargetX64()
	res := xaAirParRtLowerCompileLoop(
		chunkRforms,
		nth(0, opts),
		sigs,
		nth(1, opts),
		fnLblMap,
		dataMap,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		nil,
		nth(2, opts),
	)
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
		nth(3, res),
	}
}

// Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
func xaAirRrUnchunkLoop(cvecs any, j any, n any, nworkers any, acc any) any {
	if (j >= n) {
		return reverse(acc)
	} else {
		return xaAirRrUnchunkLoop(
			cvecs,
			alWrap((j + 1)),
			n,
			nworkers,
			alCons(alAt(alAt(cvecs, alMod(j, nworkers)), alDiv(j, nworkers)), acc),
		)
	}
}

// Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
func xaAirRrChunkVecsLoop(resVec any, idx any, acc any) any {
	if (idx >= alLen(resVec)) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRrChunkVecsLoop(
			resVec,
			alWrap((idx + 1)),
			alCons(xaAirListToVec(nth(11, alAt(resVec, idx))), acc),
		)
	}
}

// Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
// but with lowering fused into the parallel workers instead of serialized on the main thread.
// Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
func xaAirParLowerCompileRt(rforms any, targetS any, sigs any, bcloTbl any, modData any, fnLblMap any, dataMap any, cmod any, sst0 any) any {
	n := xaListLen(rforms)
	if ((n >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaAirPreinternDataLoop(modData, cmod)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		tmpl := xaAirM4bTmplIndex(xaAirM4bTmplText())
		tasks := xaAirSplitChunksRr(
			rforms,
			nworkers,
			id0,
			10000000,
			cmodw,
			fnLblMap,
			dataMap,
			sigs,
			[]any{targetS, bcloTbl, tmpl},
		)
		resVec := pmapVec(xaAirParRtLowerCompileChunk, tasks)
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		mpr := xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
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
		return []any{
			alHead(mpr),
			alTail(mpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRrUnchunkLoop(xaAirRrChunkVecsLoop(resVec, 0, nil), 0, n, nworkers, nil) }(),
		}
	} else {
		fns := xaAirRtLowerRoutines(rforms, targetS, sigs)
		cpr := xaAirCompileFnsLoop(fns, fnLblMap, dataMap, cmod, nil, sst0)
		return []any{
			alHead(cpr),
			alTail(cpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRtFnsBcloLists(fns, bcloTbl, nil) }(),
		}
	}
}

// Compile the AIR ELF `xa_init_program` routine initializing symbols, bignums, quotes, pure/sandbox hooks, and calling `top-fn`.
func xaAirCompileInitProgram(cmod any, topFn any, sst any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	rq := xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0)
	ctx2 := alHead(rq)
	qmod1 := alTail(rq)
	quocode := reverse(xaCmodXcmcode(qmod1))
	smod0 := xaCmodUpd(qmod1, _code, nil)
	smod1 := xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0)
	smod2 := xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1)
	symbigcode := reverse(xaCmodXcmcode(smod2))
	nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	buf := xaAsm(nil, label("xa_init_program"))
	buf_2 := xaEmitSandboxStackchk(smod2, nslots, buf)
	buf_3 := xaRtProWith(nslots, 0, buf_2)
	buf_4 := xaEmitSbSortHook(smod2, xaEmitPureFlag("xa_init_program", 4194304, smod2, buf_3))
	buf_5 := xaRevPrepend(symbigcode, buf_4)
	buf_6 := xaRevPrepend(quocode, buf_5)
	allowskip := (xaCmodSandboxP(smod2) == nil)
	buf_7 := func() any { if alTruthy(allowskip) { return xaAsm(buf_6, call("rt_freeze_const_globals")) }; return buf_6 }()
	topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
	tpr := xaEmitInitTopcode(topcode, allowskip, smod2, buf_7)
	smod2b := alTail(tpr)
	buf_8 := xaRtEpiOnto(alHead(tpr))
	opt := xaPeepholeForMod(reverse(buf_8), smod2b)
	sst2 := xaStreamAddIr(opt, 4194304, sst)
	smod3 := xaCmodUpd(smod2b, _code, nil)
	return alCons(smod3, sst2)
}

// Build a signature-only function header map (checking for duplicate names) for parallel per-function AIR verification.
func xaAirBuildFnHdrMapLoop(fns any, fm any, errs any) any {
	if (fns == nil) {
		return alCons(fm, errs)
	} else {
		f := alHead(fns)
		nm := xaAirFnName(f)
		stub := xaAirMkFn(
			nm,
			xaAirFnParams(f),
			xaAirFnRets(f),
			xaAirFnEffects(f),
			xaAirFnCaps(f),
			[]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			xaAirFnAttrs(f),
		)
		if (!(xaSbGet(nm, fm) == nil)) {
			return xaAirBuildFnHdrMapLoop(alTail(fns), fm, alCons(alCat("Duplicate AIR function: ", nm), errs))
		} else {
			return xaAirBuildFnHdrMapLoop(alTail(fns), xaSbPut(nm, stub, fm), errs)
		}
	}
}

// Concatenate a vector of worker-produced function lists back into a single flat list in chunk order.
func xaAirParFlattenVec(v any, idx any, accRev any) any {
	if (idx >= alLen(v)) {
		return reverse(accRev)
	} else {
		return xaAirParFlattenVec(v, alWrap((idx + 1)), xaRevPrepend(alAt(v, idx), accRev))
	}
}

// Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
func xaAirParVhlList(fns any, dataKinds any, vctx any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		afn1 := xaAirOptHFn(alHead(fns))
		_vr1 := func() any {
			if (vctx == nil) {
				return nil
			} else {
				vr := xaAirVVerifyFnOpts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), nil)
				if (alHead(vr) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr), ""))
				} else {
					return nil
				}
			}
		}()
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		return xaAirParVhlList(alTail(fns), dataKinds, vctx, alCons(afn3, acc))
	}
}

// Parallel worker entrypoint running H-opt -> verify -> H2L -> L-opt on one slice of AIR functions.
func xaAirParVhlChunk(task any) any {
	fns := nth(1, task)
	dataKinds := nth(2, task)
	vctx := nth(3, task)
	return xaAirParVhlList(fns, dataKinds, vctx, nil)
}

// Worker inner loop verifying AIR-L functions (when `vctx` is set) and compiling them to x86-64 IR/bytes.
func xaAirParOptCompileChunkLoop(funcs any, fnLblMap any, dataMap any, vctx any, mod any, fastRaP any, sst any, sdefs any, target any) any {
	if (funcs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		afn := alHead(funcs)
		_vr := func() any {
			if (vctx == nil) {
				return nil
			} else {
				vr := xaAirVVerifyFnOpts(afn, nth(0, vctx), nth(1, vctx), nth(2, vctx), nil)
				if (alHead(vr) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr), ""))
				} else {
					return nil
				}
			}
		}()
		res := xaBeX64CompileFnWithTgt(afn, fnLblMap, dataMap, mod, fastRaP, nil, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(irList, newMod) }; return xaPeepholeO2(irList) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirParOptCompileChunkLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				vctx,
				xaParResetCode(newMod),
				fastRaP,
				nsst,
				nsdefs,
				target,
			)
		}
	}
}

// Parallel worker entrypoint combining optional AIR-L verification with x86-64 backend compilation into a packed chunk.
func xaAirParOptCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	vctx := nth(5, task)
	fastRaP := nth(6, task)
	m0 := xaCmodUpd(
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
	target := xaAirRaTargetX64()
	res := xaAirParOptCompileChunkLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		vctx,
		m0,
		fastRaP,
		xaStreamNew(0, nil),
		nil,
		target,
	)
	mf := alHead(res)
	csst := nth(1, res)
	sdefs := nth(2, res)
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
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
}

// Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
func xaAirSplitChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaTakeDrop(items, ck, nil)
		task := []any{(id0 + ((k + 1) * idStep)), alHead(pr), a1, a2, a3, a4, a5}
		return xaAirSplitChunksLoop(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
func xaAirParLowerChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureCloP := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureCloP, nil, nil, topFn)
	return xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
}

// Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
func xaAirMergeLowerChunks(resVec any, idx any, faccRev any, daccRev any) any {
	if (idx >= alLen(resVec)) {
		return alCons(reverse(faccRev), reverse(daccRev))
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			panic(alTail(cr))
		} else {
			payload := alTail(cr)
			return xaAirMergeLowerChunks(
				resVec,
				alWrap((idx + 1)),
				xaRevPrepend(alHead(payload), faccRev),
				xaRevPrepend(alTail(payload), daccRev),
			)
		}
	}
}

// Scan top-level forms and lower definitions in 8-way parallel into AIR-H, optionally running cross-function effect fixpoint.
func xaAirParLowerModOpts(rforms any, topFn any, fixEffP any) any {
	sr := xaAirLScanTopLoop(rforms, map[any]any{}, nil, nil, topFn)
	if alTruthy(xaAirErrP(sr)) {
		panic(alTail(sr))
	} else {
		fnSigs := nth(0, alTail(sr))
		defs := nth(1, alTail(sr))
		nDefs := xaListLen(defs)
		nworkers := 8
		qd := alDiv(nDefs, nworkers)
		rd := alMod(nDefs, nworkers)
		tasks := xaAirSplitChunksLoop(defs, 0, nworkers, qd, rd, 0, 1000000, fnSigs, topFn, nil, nil, nil, nil)
		resVec := pmapVec(xaAirParLowerChunk, tasks)
		mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
		return alCons(func() any { if alTruthy(fixEffP) { return xaAirLFixEffects(alHead(mpr)) }; return alHead(mpr) }(), alTail(mpr))
	}
}

// Scan a compiled module (`cmod0`) directly and lower definitions in 8-way parallel into AIR-H with optional effect fixpoint.
func xaAirParLowerCmodOpts(cmod0 any, topFn any, fixEffP any) any {
	sr := xaAirLScanCmod(cmod0, topFn, nil)
	if alTruthy(xaAirErrP(sr)) {
		panic(alTail(sr))
	} else {
		fnSigs := nth(0, alTail(sr))
		defs := nth(1, alTail(sr))
		pureCloP := xaAirLCmodPureCloP(cmod0, true)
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
			pureCloP,
			nil,
			nil,
			nil,
		)
		resVec := pmapVec(xaAirParLowerChunk, tasks)
		mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
		return alCons(func() any { if alTruthy(fixEffP) { return xaAirLFixEffects(alHead(mpr)) }; return alHead(mpr) }(), alTail(mpr))
	}
}

// Parallel AIR-H module lowering wrapper with cross-function effect fixpoint enabled.
func xaAirParLowerMod(rforms any, topFn any) any {
	return xaAirParLowerModOpts(rforms, topFn, true)
}

// Partition definitions into 8 fused worker tasks carrying disjoint code IDs and data-label ID ranges.
func xaAirRrBuildFusedLoop(bmap any, k any, nworkers any, id0 any, cmodp any, fnSigs any, fnLblMap0 any, topFn any, prof any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			reverse(xaSbGetVal(k, bmap)),
			cmodp,
			fnSigs,
			fnLblMap0,
			topFn,
			prof,
		}
		return xaAirRrBuildFusedLoop(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			cmodp,
			fnSigs,
			fnLblMap0,
			topFn,
			prof,
			alCons(task, acc),
		)
	}
}

// Partition definitions round-robin into fused parallel worker tasks with disjoint ID ranges.
func xaAirSplitFusedChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, cmodp any, fnSigs any, fnLblMap0 any, topFn any, prof any, acc any) any {
	bmap := xaAirRrDealLoop(items, 0, nworkers, map[any]any{})
	return xaAirRrBuildFusedLoop(bmap, 0, nworkers, id0, cmodp, fnSigs, fnLblMap0, topFn, prof, nil)
}

// Inner loop of a fused worker: H-opt -> H2L -> L-opt -> optional prof-fid -> x86-64 codegen -> peephole -> stream.
func xaAirParFusedChunkLoop(hfuncs any, dataKinds any, funs any, topFn any, prof any, fnLblMap any, dataMap any, mod any, sst any, sdefs any, target any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		afn1 := xaAirOptHFn(alHead(hfuncs))
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		afn4 := func() any { if (prof == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, funs, topFn) }()
		res := xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, nil, nil, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(irList, newMod) }; return xaPeepholeO2(irList) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirParFusedChunkLoop(
				alTail(hfuncs),
				dataKinds,
				funs,
				topFn,
				prof,
				fnLblMap,
				dataMap,
				xaParResetCode(newMod),
				nsst,
				nsdefs,
				target,
			)
		}
	}
}

// Fused 8-way worker performing lowering, lifted-lambda registration, H/L optimization, and x86-64 codegen in one pass.
func xaAirParFusedChunk(task any) any {
	k := nth(0, task)
	baseId := nth(1, task)
	baseDid := nth(2, task)
	chunkDefs := nth(3, task)
	cmodp := nth(4, task)
	fnSigs := nth(5, task)
	fnLblMap0 := nth(6, task)
	topFn := nth(7, task)
	prof := nth(8, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, xaAirLCmodPureCloP(cmodp, true), nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataMap := xaAirBuildDataMapLoop(chunkData, map[any]any{})
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		objpfx := xaCat3("_c", alStr(k), "_")
		fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs, fnLblMap0, objpfx, 0)
		m0a := xaCmodUpd(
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
			nil,
		)
		m0 := xaCmodUpd(
			m0a,
			_data,
			xaAirEmitLamClosLoop(hfuncs, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)),
		)
		target := xaAirRaTargetX64()
		res := xaAirParFusedChunkLoop(
			hfuncs,
			dataKinds,
			xaCmodXcmfuns(m0),
			topFn,
			prof,
			fnLblMap,
			dataMap,
			m0,
			xaStreamNew(0, nil),
			nil,
			target,
		)
		mf := alHead(res)
		csst := nth(1, res)
		sdefs := nth(2, res)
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
			sdefs,
			xaCmodXcmcold(mf),
			xaCmodXcmsymord(mf),
			xaCmodXcmstrord(mf),
			xaCmodXcmbigord(mf),
			xaCmodXcmquos(mf),
			xaCmodXcmdata(mf),
		}
	}
}

// Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
func xaAirTopFnP(fname any, topFn any, funs any) any {
	return alOr(
		alEqual(fname, topFn),
		func() any {
			return alAnd(
				(xaSbGet(fname, funs) == nil),
				func() any {
					return func() any {
						pfx := alCat("__air_lam_", alCat(topFn, "_"))
						pl := alLen(pfx)
						return ((alLen(fname) >= pl) && alEqual(alSub(fname, 0, pl), pfx))
					}()
				},
			)
		},
	)
}

// Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
func xaAirSplitTopFn(funcs any, topFn any, funs any, nonAcc any, topAcc any) any {
	if (funcs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		afn := alHead(funcs)
		if alTruthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs)) {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, nonAcc, alCons(afn, topAcc))
		} else {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, alCons(afn, nonAcc), topAcc)
		}
	}
}

// Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
func xaAirSplitTopDefs(defs any, topFn any, nonAcc any, topAcc any) any {
	if (defs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		d := alHead(defs)
		if alEqual(nth(0, d), topFn) {
			return xaAirSplitTopDefs(alTail(defs), topFn, nonAcc, alCons(d, topAcc))
		} else {
			return xaAirSplitTopDefs(alTail(defs), topFn, alCons(d, nonAcc), topAcc)
		}
	}
}

// Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
func xaAirCompileTopIrs(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		res := xaBeX64CompileFnOpts(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			return xaAirCompileTopIrs(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(newCmod, _code, nil),
				fastRaP,
				alCons(xaPeepholeForMod(irList, newCmod), acc),
			)
		}
	}
}

// Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
func xaAirStreamIrs(irs any, sst any) any {
	if (irs == nil) {
		return sst
	} else {
		return xaAirStreamIrs(alTail(irs), xaStreamAddFnIr(alHead(irs), 4194304, sst))
	}
}

// Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
func xaAirMergeChunkCmod(cres any, mod any) any {
	csyms := nth(6, cres)
	cstrs := nth(7, cres)
	cbigs := nth(8, cres)
	return xaCmodUpd(
		mod,
		_code,
		nil,
		_cold,
		xaAppendFast(nth(5, cres), xaCmodXcmcold(mod)),
		_id,
		(xaCmodXcmid(mod) + 10000000),
		_syms,
		xaParMergeInternMap(csyms, xaCmodXcmsyms(mod)),
		_symord,
		xaAppendFast(csyms, xaCmodXcmsymord(mod)),
		_strs,
		xaParMergeInternMap(cstrs, xaCmodXcmstrs(mod)),
		_strord,
		xaAppendFast(cstrs, xaCmodXcmstrord(mod)),
		_bigs,
		xaParMergeInternMap(cbigs, xaCmodXcmbigs(mod)),
		_bigord,
		xaAppendFast(cbigs, xaCmodXcmbigord(mod)),
		_quos,
		xaAppendFast(nth(9, cres), xaCmodXcmquos(mod)),
		_data,
		xaAppendFast(nth(10, cres), xaCmodXcmdata(mod)),
	)
}

// Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
func xaAirAppendChunkCode(cres any, vbase any, sst any) any {
	pos0 := alHead(sst)
	pad0 := xaAlign16Pad(pos0)
	pos0a := alWrap((pos0 + pad0))
	acc0a := xaPushNops(pad0, nth(2, sst))
	cpos := nth(0, cres)
	plen := nth(1, cres)
	pvec := nth(2, cres)
	rels := nth(3, cres)
	sdefs := nth(4, cres)
	cvbase := alWrap((vbase + pos0a))
	gtbl1 := xaParShiftDefs(sdefs, cvbase, nth(1, sst))
	acc1 := func() any { if (plen == 0) { return acc0a }; return alCons([]any{pvec, plen, rels, cvbase}, acc0a) }()
	return []any{alWrap((pos0a + cpos)), gtbl1, acc1}
}

// Full x86-64 AIR-to-ELF64 compiler choosing fused parallel, split parallel-verified, or sequential pipelines with full flags.
// !caps: (!jit !io !try)
func xaCompileAirToElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	cmod0 := xaAirPrepCmod(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	parLowerP := ((sb == nil) && (nF0 >= 160))
	pfx := xaRtStreamPrefix()
	sst0 := alHead(pfx)
	rtdata := alTail(pfx)
	fastRaP := sb
	fpr := func() any {
		if (alTruthy(parLowerP) && (verifyP == nil)) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
				defs := alHead(dSp)
				topDefs := alTail(dSp)
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
				cmodw := xaAirStripCmodWorker(cmodp, prof)
				id0 := xaCmodXcmid(cmodp)
				tasks := xaAirSplitFusedChunksLoop(
					defs,
					0,
					nworkers,
					qd,
					rd,
					id0,
					cmodw,
					fnSigs,
					fnLblMap0,
					topFn,
					prof,
					nil,
				)
				resVec := pmapVec(xaAirParFusedChunk, tasks)
				topCres := func() any {
					if (topDefs == nil) {
						return nil
					} else {
						return xaAirParFusedChunk(
							[]any{
								nworkers,
								(id0 + ((nworkers + 1) * 10000000)),
								((nworkers + 1) * 1000000),
								topDefs,
								cmodw,
								fnSigs,
								fnLblMap0,
								topFn,
								prof,
							},
						)
					}
				}()
				pos0 := alHead(sst0)
				pad0 := xaAlign16Pad(pos0)
				pos0a := alWrap((pos0 + pad0))
				acc0a := xaPushNops(pad0, nth(2, sst0))
				mpr := xaParMergeChunksOpts(
					resVec,
					0,
					cmodp,
					4194304,
					pos0a,
					nth(1, sst0),
					acc0a,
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
				cm1 := func() any { if (topCres == nil) { return alHead(mpr) }; return xaAirMergeChunkCmod(topCres, alHead(mpr)) }()
				return []any{
					cm1,
					alTail(mpr),
					func() any { if (topCres == nil) { return nil }; return alSym("chunk") }(),
					topCres,
				}
			}
		} else {
			lres := func() any {
				if alTruthy(parLowerP) {
					pr := xaAirParLowerCmodOpts(cmod0, topFn, verifyP)
					return []any{nil, alHead(pr), alTail(pr)}
				} else {
					lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
					if alTruthy(xaAirErrP(lr)) {
						panic(alTail(lr))
					} else {
						hm := alTail(lr)
						return []any{hm, xaAirModFuncs(hm), xaAirModData(hm)}
					}
				}
			}()
			hmod := nth(0, lres)
			hfuncs0 := nth(1, lres)
			modData := nth(2, lres)
			nAirFns := xaListLen(hfuncs0)
			fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
			cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			if ((sb == nil) && (alTruthy(parLowerP) || (nAirFns >= 160))) {
				modAttrs := func() any { if alTruthy(verifyP) { return []any{"target-independent"} }; return nil }()
				vDataMap := func() any {
					if alTruthy(verifyP) {
						dmRes := xaAirVBuildDataMap(modData, map[any]any{}, nil)
						if (alTail(dmRes) == nil) {
							return alHead(dmRes)
						} else {
							panic(xaAirDrvJoinErrs(reverse(alTail(dmRes)), ""))
						}
					} else {
						return nil
					}
				}()
				dataKinds := xaAirH2lBuildDataKinds(modData, map[any]any{})
				vctxH := func() any {
					if alTruthy(verifyP) {
						fmRes := xaAirBuildFnHdrMapLoop(hfuncs0, map[any]any{}, nil)
						if (alTail(fmRes) == nil) {
							return []any{modAttrs, alHead(fmRes), vDataMap}
						} else {
							panic(xaAirDrvJoinErrs(reverse(alTail(fmRes)), ""))
						}
					} else {
						return nil
					}
				}()
				nworkers := 8
				q := alDiv(nAirFns, nworkers)
				r := alMod(nAirFns, nworkers)
				tVhl := xaAirSplitChunksLoop(hfuncs0, 0, nworkers, q, r, 0, 1, dataKinds, vctxH, nil, nil, nil, nil)
				lfuncs0 := func() any {
					lf0 := xaAirParFlattenVec(pmapVec(xaAirParVhlChunk, tVhl), 0, nil)
					if alTruthy(verifyP) {
						return xaAirLFixEffects(lf0)
					} else {
						return lf0
					}
				}()
				lfuncs := func() any { if (prof == nil) { return lfuncs0 }; return xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, nil) }()
				fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
				vctx := func() any {
					if alTruthy(verifyP) {
						lfmRes := xaAirBuildFnHdrMapLoop(lfuncs, map[any]any{}, nil)
						if (alTail(lfmRes) == nil) {
							return []any{modAttrs, alHead(lfmRes), vDataMap}
						} else {
							panic(xaAirDrvJoinErrs(reverse(alTail(lfmRes)), ""))
						}
					} else {
						return nil
					}
				}()
				cmodp := xaAirPreinternDataLoop(modData, cmod0b)
				cmodw := xaAirStripCmodWorker(cmodp, prof)
				id0 := xaCmodXcmid(cmodp)
				nMain := xaListLen(alHead(fSp))
				qm := alDiv(nMain, nworkers)
				rm := alMod(nMain, nworkers)
				tasks := xaAirSplitChunksLoop(
					alHead(fSp),
					0,
					nworkers,
					qm,
					rm,
					id0,
					10000000,
					cmodw,
					fnLblMap,
					dataMap,
					vctx,
					fastRaP,
					nil,
				)
				resVec := pmapVec(xaAirParOptCompileChunk, tasks)
				topCres := func() any { if (alTail(fSp) == nil) { return nil }; return xaAirParOptCompileChunk([]any{(id0 + ((nworkers + 1) * 10000000)), alTail(fSp), cmodw, fnLblMap, dataMap, vctx, fastRaP}) }()
				pos0 := alHead(sst0)
				pad0 := xaAlign16Pad(pos0)
				pos0a := alWrap((pos0 + pad0))
				acc0a := xaPushNops(pad0, nth(2, sst0))
				mpr := xaParMergeChunksOpts(
					resVec,
					0,
					cmodp,
					4194304,
					pos0a,
					nth(1, sst0),
					acc0a,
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
				cm1 := func() any { if (topCres == nil) { return alHead(mpr) }; return xaAirMergeChunkCmod(topCres, alHead(mpr)) }()
				return []any{
					cm1,
					alTail(mpr),
					func() any { if (topCres == nil) { return nil }; return alSym("chunk") }(),
					topCres,
				}
			} else {
				noInl := (!(prof == nil))
				lmod := func() any { if alTruthy(verifyP) { return xaAirOptVerifyHmodOpts(sb, hmod, noInl) }; return xaAirOptCompileHmodOpts(nil, hmod, noInl) }()
				lfuncs0 := xaAirModFuncs(lmod)
				lfuncs := func() any { if (prof == nil) { return lfuncs0 }; return xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, nil) }()
				fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
				mpr := xaAirCompileFnsLoop(alHead(fSp), fnLblMap, dataMap, cmod0b, fastRaP, sst0)
				tpr := xaAirCompileTopIrs(alTail(fSp), fnLblMap, dataMap, alHead(mpr), fastRaP, nil)
				return []any{
					alHead(tpr),
					alTail(mpr),
					func() any { if (alTail(tpr) == nil) { return nil }; return alSym("irs") }(),
					alTail(tpr),
				}
			}
		}
	}()
	cmod1 := xaCmodUpd(nth(0, fpr), _code, nil)
	sst1 := nth(1, fpr)
	topKind := nth(2, fpr)
	topVal := nth(3, fpr)
	hmodIr := xaEmitStdlibHooksIn(cmod1)
	hpr := xaStreamFlushMod(hmodIr, 4194304, sst1)
	ipr := xaAirCompileInitProgram(alHead(hpr), topFn, alTail(hpr))
	modf := alHead(ipr)
	sstInit := alTail(ipr)
	sstf := func() any {
		if alEq(topKind, alSym("chunk")) {
			return xaAirAppendChunkCode(topVal, 4194304, sstInit)
		} else if alEq(topKind, alSym("irs")) {
			return xaAirStreamIrs(topVal, sstInit)
		} else {
			return sstInit
		}
	}()
	udata := xaBuildUserData(modf)
	return xaStreamFinishElf(sstf, rtdata, udata, 180224)
}

// x86-64 AIR-to-ELF64 entrypoint with caps, shaking, purity, `-O2`, contracts, and `--trace` (profiling off).
// !caps: (!jit !io !try)
func xaCompileAirToElfFull(forms any, capsStr any, shk any, pure any, o2 any, contracts any, traceFn any) any {
	return xaCompileAirToElfFullProf(forms, capsStr, shk, nil, pure, o2, contracts, traceFn)
}

// Default x86-64 AIR-to-ELF64 packed-binary entrypoint (`--caps all`, pure, `-O1`).
// !caps: (!jit !io !try)
func xaCompileAirToElfPacked(forms any) any {
	return xaCompileAirToElfFull(forms, "all", nil, true, nil, nil, nil)
}

// Emit minimal static runtime `.data` symbols (`rt_str_empty`, `rt_val_empty_str`, `rt_val_t`) for M4a ELF binaries.
func xaAirM4aRtData() any {
	return reverse(
		func() any {
			__th_1 := xaAsm(nil, align8(), label("m4a_str_t_raw"), ascii("t"), zeroBytes(7))
			__th_2 := xaRtDataCstr("m4a_fl_dashdash", "--", __th_1)
			__th_3 := xaRtDataCstr("m4a_fl_gcsize", "--gc-size", __th_2)
			__th_4 := xaRtDataCstr("m4a_fl_gcs", "-s", __th_3)
			__th_5 := xaRtDataCstr("m4a_fl_call", "--call", __th_4)
			__th_6 := xaRtDataCstr("m4a_fl_profile", "--profile", __th_5)
			__th_7 := xaRtDataCstr("m4a_fl_profjson", "--profile-json", __th_6)
			__th_8 := xaAirM4bDataTstr("m4a_msg_nl", "\n", __th_7)
			__th_9 := xaAirM4bDataTstr("m4a_msg_bad_call", "Unknown exported function", __th_8)
			__th_10 := xaAirM4bDataTstr("m4a_msg_bad_cli", "Invalid CLI option\n", __th_9)
			__th_11 := xaRtDataQ("rt_cli_envp", 0, __th_10)
			__th_12 := xaRtDataQ("m4a_opt_call_cstr", 0, __th_11)
			__th_13 := xaRtDataQ("m4a_opt_profile", 0, __th_12)
			__th_14 := xaRtDataQ("m4a_opt_profjson", 0, __th_13)
			return xaAsmM4aTail(__th_14)
		}(),
	)
}

// Append the M4a static GC-root region (`rt_str_empty`, `rt_val_empty_str`, `m4a_static_roots_start`, `rt_val_t`).
func xaAsmM4aTail(acc any) any {
	return xaAsm(
		acc,
		align8(),
		label("rt_str_empty"),
		quadData(6160),
		quadData(0),
		quadData(0),
		label("rt_val_empty_str"),
		quadData(7),
		label("m4a_static_roots_start"),
		label("rt_val_t"),
		quadData(7),
	)
}

// Emit the minimal M4a `_start` bootstrap (parsing `-s`/`--gc-size`, mmap TC+nursery, init, exit) and `rt_gc_entry`.
func xaAirM4aTrampolineIr() any {
	return reverse(
		xaAsm(
			nil,
			label("_start"),
			movRm(14, 4, 0),
			leaRm(15, 4, 8),
			movRr(2, 14),
			addRi(2, 1),
			shlRi(2, 3),
			addRr(2, 15),
			movRipr("rt_cli_envp", 2),
			andRi(4, -16),
			movRi(3, 4194304),
			movRi(8, 1),
			label(".Lm4a_arg_lp"),
			cmpRr(8, 14),
			jcc("ge", ".Lm4a_arg_dn"),
			movRx64(9, 15, 8),
			cmpRi(9, 0),
			jcc("e", ".Lm4a_arg_dn"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_dashdash"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("ne", ".Lm4a_arg_dn"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_profile"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_arg_pj"),
			movRi(0, 1),
			movRipr("m4a_opt_profile", 0),
			jmp(".Lm4a_arg_nx"),
			label(".Lm4a_arg_pj"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_profjson"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_arg_cl"),
			movRi(0, 1),
			movRipr("m4a_opt_profile", 0),
			movRipr("m4a_opt_profjson", 0),
			jmp(".Lm4a_arg_nx"),
			label(".Lm4a_arg_cl"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_call"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_arg_gc"),
			addRi(8, 1),
			cmpRr(8, 14),
			jcc("ge", ".Lm4a_bad_cli"),
			movRx64(0, 15, 8),
			movRipr("m4a_opt_call_cstr", 0),
			jmp(".Lm4a_arg_nx"),
			label(".Lm4a_arg_gc"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_gcsize"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("ne", ".Lm4a_arg_sz"),
			movRr(7, 9),
			leaRip(6, "m4a_fl_gcs"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_arg_nx"),
			label(".Lm4a_arg_sz"),
			addRi(8, 1),
			cmpRr(8, 14),
			jcc("ge", ".Lm4a_bad_cli"),
			movRx64(9, 15, 8),
			cmpRi(9, 0),
			jcc("e", ".Lm4a_arg_dn"),
			movRi(0, 0),
			movRi(1, 0),
			label(".Lm4a_num_lp"),
			movzxRx8(2, 9, 1),
			subRi(2, 48),
			cmpRi(2, 0),
			jcc("l", ".Lm4a_num_dn"),
			cmpRi(2, 9),
			jcc("g", ".Lm4a_num_dn"),
			imulRri(0, 0, 10),
			addRr(0, 2),
			cmpRi(0, 1073741824),
			jcc("le", ".Lm4a_num_nx"),
			movRi(0, 1073741824),
			label(".Lm4a_num_nx"),
			addRi(1, 1),
			jmp(".Lm4a_num_lp"),
			label(".Lm4a_num_dn"),
			cmpRi(1, 0),
			jcc("e", ".Lm4a_arg_nx"),
			cmpRi(0, 65536),
			jcc("ae", ".Lm4a_num_ok"),
			movRi(0, 65536),
			label(".Lm4a_num_ok"),
			addRi(0, 4095),
			andRi(0, -4096),
			movRr(3, 0),
			label(".Lm4a_arg_nx"),
			addRi(8, 1),
			jmp(".Lm4a_arg_lp"),
			label(".Lm4a_arg_dn"),
			movRi(7, 0),
			movRi(6, 131072),
			movRi(2, 3),
			movRi(10, 34),
			movRi(8, -1),
			movRi(9, 0),
			movRi(0, 9),
			syscall(),
			cmpRi(0, 0),
			jcc("le", ".Lm4a_oom"),
			movRr(14, 0),
			movRi(7, 4097),
			movRr(6, 14),
			movRi(0, 158),
			syscall(),
			cmpRi(0, 0),
			jcc("l", ".Lm4a_oom"),
			movGsr(0, 14),
			movRi(7, 0),
			movRr(6, 3),
			movRi(2, 3),
			movRi(10, 34),
			movRi(8, -1),
			movRi(9, 0),
			movRi(0, 9),
			syscall(),
			cmpRi(0, 0),
			jcc("le", ".Lm4a_oom"),
			movRr(2, 0),
			addRr(2, 3),
			movGsr(16, 0),
			movGsr(24, 2),
			movGsr(32, 3),
			movRr(12, 0),
			movRr(13, 2),
			movRr(0, 4),
			subRi(0, 6291456),
			movGsr(504, 0),
			leaRip(0, "m4a_static_roots_start"),
			movGsr(280, 0),
			leaRip(0, "xa_const_globals_end"),
			movGsr(288, 0),
			leaRip(0, "rt_str_empty"),
			addRi(0, 2),
			movRipr("rt_val_empty_str", 0),
			movRi(5, 0),
			movRi(3, 7),
			movRi(14, 7),
			movRi(15, 7),
			call("rt_cli_env_telemetry"),
			testRi(0, 2),
			jcc("e", ".Lm4a_env_noprof"),
			movRi(1, 1),
			movRipr("m4a_opt_profile", 1),
			movRipr("m4a_opt_profjson", 1),
			label(".Lm4a_env_noprof"),
			leaRip(7, "m4a_str_t_raw"),
			movRi(6, 1),
			call("rt_intern_buf"),
			movRipr("rt_val_t", 0),
			call("xa_init_program"),
			movRrip(0, "m4a_opt_call_cstr"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_after_call"),
			call("m4a_run_call"),
			label(".Lm4a_after_call"),
			movRrip(0, "m4a_opt_profile"),
			movRrip(1, "m4a_opt_profjson"),
			orRr(0, 1),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_exit0"),
			movRr(7, 1),
			call("rt_print_profile"),
			label(".Lm4a_exit0"),
			movRi(7, 0),
			movRi(0, 231),
			syscall(),
			label(".Lm4a_bad_cli"),
			movRi(7, 2),
			leaRip(6, "m4a_msg_bad_cli"),
			addRi(6, 16),
			movRi(2, 19),
			movRi(0, 1),
			syscall(),
			movRi(7, 2),
			movRi(0, 231),
			syscall(),
			label(".Lm4a_oom"),
			movRi(7, 1),
			movRi(0, 231),
			syscall(),
			label("m4a_cstr_eq"),
			movRi(2, 0),
			label(".Lm4a_ce_lp"),
			movzxRx8(0, 7, 2),
			movzxRx8(1, 6, 2),
			cmpRr(0, 1),
			jcc("ne", ".Lm4a_ce_no"),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_ce_yes"),
			addRi(2, 1),
			jmp(".Lm4a_ce_lp"),
			label(".Lm4a_ce_yes"),
			movRi(0, 1),
			ret(),
			label(".Lm4a_ce_no"),
			movRi(0, 0),
			ret(),
			label("m4a_run_call"),
			push(5),
			movRr(5, 4),
			pushI(0),
			subRi(4, 8),
			leaRip(8, "xa_exports_table"),
			label(".Lm4a_fe_lp"),
			movRm(7, 8, 0),
			cmpRi(7, 0),
			jcc("e", ".Lm4a_fe_miss"),
			movRrip(6, "m4a_opt_call_cstr"),
			call("m4a_cstr_eq"),
			cmpRi(0, 0),
			jcc("ne", ".Lm4a_fe_hit"),
			addRi(8, 24),
			jmp(".Lm4a_fe_lp"),
			label(".Lm4a_fe_miss"),
			leaRip(7, "m4a_msg_bad_call"),
			addRi(7, 2),
			call("rt_fatal_str"),
			label(".Lm4a_fe_hit"),
			movRm(0, 8, 16),
			cmpRi(0, 0),
			jcc("e", ".Lm4a_fe_ar_ok"),
			call("rt_err_arity"),
			label(".Lm4a_fe_ar_ok"),
			movRm(10, 8, 8),
			movRm(11, 10, 8),
			addRi(10, 4),
			callR(11),
			movRr(7, 0),
			call("rt_b_format_sexp"),
			movRi(7, 1),
			movRr(6, 0),
			call("rt_write_cstr"),
			movRi(7, 1),
			leaRip(6, "m4a_msg_nl"),
			addRi(6, 2),
			call("rt_write_cstr"),
			movRr(4, 5),
			pop(5),
			ret(),
			label("rt_gc_entry"),
			push(5),
			movRr(5, 4),
			pushI(3),
			push(3),
			push(14),
			push(15),
			call("rt_gc_run"),
			pop(15),
			pop(14),
			pop(3),
			addRi(4, 8),
			pop(5),
			ret(),
			xaAirRtEmitTailGuardX64Onto,
		),
	)
}

// Peephole-optimize and stream compiled M4a AIR core-runtime IR lists into the streaming assembler.
func xaAirM4aStreamRtIrs(irs any, cmod any, sst any) any {
	if (irs == nil) {
		return alCons(cmod, sst)
	} else {
		opt := xaPeepholeForMod(alHead(irs), cmod)
		nsst := xaStreamAddIr(opt, 4194304, sst)
		return xaAirM4aStreamRtIrs(alTail(irs), cmod, nsst)
	}
}

// Compile `xa_init_program` for M4a standalone AIR-runtime ELF binaries with odd-slot 16-byte stack alignment.
func xaAirM4aCompileInitProgram(cmod any, topFn any, sst any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	rq := xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0)
	ctx2 := alHead(rq)
	qmod1 := alTail(rq)
	quocode := reverse(xaCmodXcmcode(qmod1))
	smod0 := xaCmodUpd(qmod1, _code, nil)
	smod1 := xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0)
	smod2 := xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1)
	symbigcode := reverse(xaCmodXcmcode(smod2))
	nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	buf := xaAsm(nil, label("xa_init_program"))
	buf_2 := xaRtProWith(nslots, 0, buf)
	buf_3 := xaRevPrepend(symbigcode, buf_2)
	buf_4 := xaRevPrepend(quocode, buf_3)
	topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
	tpr := xaEmitInitTopcode(topcode, nil, smod2, buf_4)
	smod2b := alTail(tpr)
	buf_5 := xaRtEpiOnto(alHead(tpr))
	opt := xaPeepholeForMod(reverse(buf_5), smod2b)
	sst2 := xaStreamAddIr(opt, 4194304, sst)
	smod3 := xaCmodUpd(smod2b, _code, nil)
	return alCons(smod3, sst2)
}

// True if a relocation names a runtime symbol that the minimal M4a image does not define.
func xaAirM4aMissingRtLabelP(lbl any, tbl any) any {
	return (stringp(lbl) &&
		(alLen(lbl) >= 3) &&
		alEqual(alSub(lbl, 0, 3), "rt_") &&
		(xaLblGetVal(lbl, tbl) == nil))
}

// Scan the serial M4a code stream's deferred rel32/RIP-relative references.
func xaAirM4aMissingCodeRtP(revCode any, tbl any) any {
	if (revCode == nil) {
		return nil
	} else {
		chunk := alHead(revCode)
		if (pairp(chunk) && alTruthy(xaAirM4aMissingRtLabelP(alHead(chunk), tbl))) {
			return true
		} else {
			return xaAirM4aMissingCodeRtP(alTail(revCode), tbl)
		}
	}
}

// Include absolute runtime relocations in static closure and export data.
func xaAirM4aMissingDataRtP(data any, tbl any) any {
	if (data == nil) {
		return nil
	} else {
		ins := alHead(data)
		if (alEqual(alHead(ins), 47) && alTruthy(xaAirM4aMissingRtLabelP(nth(1, ins), tbl))) {
			return true
		} else {
			return xaAirM4aMissingDataRtP(alTail(data), tbl)
		}
	}
}

// Keep the historical small runtime for core-only binaries; link the shared full runtime on demand.
// Inspect emitted relocations rather than maintaining a separate list of AIR-lowering dependencies.
// !caps: (!jit !try)
func xaAirM4aFinishElf(sst any, rtdata any, udata any, cmod any, prof any) any {
	rt := xaNormInsts(rtdata)
	user := xaNormInsts(udata)
	tbl := xaAirM4bCollectDataLbls(user, xaAirM4bCollectDataLbls(rt, nth(1, sst)))
	if (alTruthy(xaAirM4aMissingCodeRtP(nth(2, sst), tbl)) ||
		alTruthy(xaAirM4aMissingDataRtP(rt, tbl)) ||
		alTruthy(xaAirM4aMissingDataRtP(user, tbl))) {
		return xaCompileAirM4bCmodElf(cmod, prof)
	} else {
		return xaStreamFinishElf(sst, rt, user, 0)
	}
}

// Compile forms into a self-contained M4a x86-64 ELF64 binary, honoring
// `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
func xaCompileAirM4aElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	cmod0 := xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	sst0 := xaStreamNew(176, nil)
	sst1 := xaStreamAddIr(xaAirM4aTrampolineIr(), 4194304, sst0)
	rtMod := xaAirRtCoreMod("x86-64")
	rtFnLblMap := xaAirRtCoreFnLblMap()
	rtRes := xaBeX64CompileModFullOpts(rtMod, rtFnLblMap, cmod0b, nil, true, nil, nil)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtIrs := nth(0, rtPl)
	cmod0c := nth(1, rtPl)
	rpr := xaAirM4aStreamRtIrs(rtIrs, cmod0c, sst1)
	cmod0d := alHead(rpr)
	sst2 := alTail(rpr)
	rtdata := xaAirM4aRtData()
	noInl := ((!(prof == nil)) || (!(xaCmodTraceFn(cmod0) == nil)))
	lmod := xaAirOptCompileHmodOpts(nil, hmod, noInl)
	lfuncs0 := xaAirModFuncs(lmod)
	lfuncs := func() any { if (prof == nil) { return lfuncs0 }; return xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0d), topFn, nil) }()
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), nil, nil)
	fpr := xaAirCompileFnsLoop(alHead(fSp), fnLblMap, dataMap, cmod0d, nil, sst2)
	cmod1 := xaCmodUpd(alHead(fpr), _code, nil)
	sst3 := alTail(fpr)
	tpr := xaAirCompileTopIrs(alTail(fSp), fnLblMap, dataMap, cmod1, nil, nil)
	ipr := xaAirM4aCompileInitProgram(alHead(tpr), topFn, sst3)
	modf := alHead(ipr)
	sstf := xaAirStreamIrs(alTail(tpr), alTail(ipr))
	udata := xaBuildUserData(modf)
	return xaAirM4aFinishElf(sstf, rtdata, udata, cmod0, prof)
}

// Default-option M4a build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
func xaCompileAirM4aElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaCompileAirM4aElfFullProf(forms, capsStr, shk, nil, pure, o2, nil, nil)
}

// Compile forms into a packed shaken M4a AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4aElfPacked(forms any) any {
	return xaCompileAirM4aElfFull(forms, "all", true, true, nil)
}

// Compile forms into a hex-encoded M4a AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4aElf(forms any) any {
	packed := xaCompileAirM4aElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
}

// Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaBeA64BuildElfFromAir(forms, capsStr, shk, pure, o2)
}

// Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfPacked(forms any) any {
	return xaBeA64CompileElfPacked(forms)
}

// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElf(forms any) any {
	packed := xaCompileAirA64ToElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
func xaAirM4bDataTstr(lbl any, sval any, acc any) any {
	slen := alLen(sval)
	rawlen := (17 + slen)
	pad8 := xaAlign8Pad(rawlen)
	aligned := (rawlen + pad8)
	hdr := ((aligned * 256) + 16)
	zpad := (1 + pad8)
	return xaAsm(acc, align8(), label(lbl), quadData(hdr), quadData(slen), ascii(sval), zeroBytes(zpad))
}

// Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
func xaAirM4bDataBclos(refs any, tbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		clbl := alHead(refs)
		hit := xaSbGet(clbl, tbl)
		if (hit == nil) {
			return xaAirM4bDataBclos(alTail(refs), tbl, acc)
		} else {
			spec := alTail(hit)
			flbl := nth(0, spec)
			arity := nth(1, spec)
			return xaAirM4bDataBclos(alTail(refs), tbl, xaRtDataBclo(clbl, flbl, arity, acc))
		}
	}
}

// Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
func xaAirM4bDataZ(lbl any, n any, acc any) any {
	return xaAsm(acc, label(lbl), zeroBytes(n))
}

// Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
func xaAirM4bRtDataScalars(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataQ("rt_cli_argc", 0, __th_1)
	__th_3 := xaRtDataQ("rt_cli_argv", 0, __th_2)
	__th_4 := xaRtDataQ("rt_cli_envp", 0, __th_3)
	__th_5 := xaRtDataQ("rt_main_stk_limit", 0, __th_4)
	__th_6 := xaRtDataQ("rt_const_frozen", 0, __th_5)
	__th_7 := xaRtDataQ("rt_perm_lock", 0, __th_6)
	__th_8 := xaRtDataQ("rt_perm_ptr", 0, __th_7)
	__th_9 := xaRtDataQ("rt_perm_end", 0, __th_8)
	__th_10 := xaRtDataQ("rt_sym_lock", 0, __th_9)
	__th_11 := xaRtDataQ("rt_hash_seed", 0, __th_10)
	__th_12 := xaRtDataQ("rt_semi_size", 33554432, __th_11)
	__th_13 := xaRtDataQ("rt_multicore_active", 0, __th_12)
	__th_14 := xaRtDataQ("rt_weak_swept", 0, __th_13)
	__th_15 := xaRtDataQ("rt_node_id", 0, __th_14)
	__th_16 := xaRtDataQ("rt_next_local_id", 2, __th_15)
	__th_17 := xaRtDataQ("rt_actor_lock", 0, __th_16)
	__th_18 := xaRtDataQ("rt_mon_fl_lock", 0, __th_17)
	__th_19 := xaRtDataQ("rt_mon_freelist", 0, __th_18)
	__th_20 := xaRtDataQ("rt_msg_slab_lock", 0, __th_19)
	__th_21 := xaRtDataQ("rt_msg_slab_head", 0, __th_20)
	__th_22 := xaRtDataQ("rt_msg_slab_cnt", 0, __th_21)
	__th_23 := xaRtDataQ("rt_xf_blk_lock", 0, __th_22)
	__th_24 := xaAirM4bDataZ("rt_xf_blk_head", 40, __th_23)
	__th_25 := xaAirM4bDataZ("rt_xf_blk_cnt", 40, __th_24)
	__th_26 := xaRtDataQ("rt_dead_thr_lock", 0, __th_25)
	__th_27 := xaRtDataQ("rt_dead_thr_head", 0, __th_26)
	__th_28 := xaRtDataQ("rt_pool_lock", 0, __th_27)
	__th_29 := xaRtDataQ("rt_pool_inited", 0, __th_28)
	__th_30 := xaRtDataQ("rt_pool_nworkers", 0, __th_29)
	__th_31 := xaRtDataQ("rt_pool_wake_seq", 0, __th_30)
	__th_32 := xaRtDataQ("rt_pool_l0_lock", 0, __th_31)
	__th_33 := xaRtDataQ("rt_pool_l0_job", 0, __th_32)
	__th_34 := xaRtDataQ("rt_pool_l0_gen", 0, __th_33)
	__th_35 := xaRtDataQ("rt_pool_l0_done", 0, __th_34)
	__th_36 := xaRtDataQ("rt_pool_l0_scratch", 0, __th_35)
	__th_37 := xaRtDataQ("rt_pool_l1_lock", 0, __th_36)
	__th_38 := xaRtDataQ("rt_pool_l1_job", 0, __th_37)
	__th_39 := xaRtDataQ("rt_pool_l1_done", 0, __th_38)
	__th_40 := xaRtDataQ("rt_pool_l1_helpers", 0, __th_39)
	__th_41 := xaRtDataQ("rt_pool_fut_lock", 0, __th_40)
	__th_42 := xaRtDataQ("rt_pool_fut_ring", 0, __th_41)
	__th_43 := xaRtDataQ("rt_pool_fut_head", 0, __th_42)
	__th_44 := xaRtDataQ("rt_pool_fut_tail", 0, __th_43)
	__th_45 := xaRtDataQ("rt_peer_lock", 0, __th_44)
	__th_46 := xaRtDataQ("rt_listen_fd", -1, __th_45)
	__th_47 := xaRtDataQ("rt_listen_port", 0, __th_46)
	__th_48 := xaRtDataQ("rt_tcp_conn_cnt", 0, __th_47)
	__th_49 := xaRtDataQ("rt_remote_pend", 0, __th_48)
	__th_50 := xaRtDataQ("rt_cpend_next", 0, __th_49)
	__th_51 := xaRtDataQ("rt_hs_next", 0, __th_50)
	__th_52 := xaRtDataQ("rt_ux_fd_lock", 0, __th_51)
	__th_53 := xaRtDataQ("rt_ux_fd_generation", 0, __th_52)
	__th_54 := xaRtDataQ("rt_proc_lock", 0, __th_53)
	__th_55 := xaRtDataQ("rt_proc_generation", 0, __th_54)
	__th_56 := xaRtDataQ("rt_rl_stdin_poison", 0, __th_55)
	__th_57 := xaRtDataQ("rt_opt_sbworker", 0, __th_56)
	__th_58 := xaRtDataQ("m4b_opt_call_cstr", 0, __th_57)
	__th_59 := xaRtDataQ("m4b_opt_out_cstr", 0, __th_58)
	__th_60 := xaRtDataQ("m4b_opt_outelf_cstr", 0, __th_59)
	__th_61 := xaRtDataQ("m4b_opt_outelfhex_cstr", 0, __th_60)
	__th_62 := xaRtDataQ("m4b_opt_jit_cstr", 0, __th_61)
	__th_63 := xaRtDataQ("m4b_opt_bench", 0, __th_62)
	__th_64 := xaRtDataQ("m4b_opt_gcstats", 0, __th_63)
	__th_65 := xaRtDataQ("m4b_opt_raw", 0, __th_64)
	__th_66 := xaRtDataQ("m4b_opt_fmtprog", 0, __th_65)
	__th_67 := xaRtDataQ("m4b_opt_profile", 0, __th_66)
	__th_68 := xaRtDataQ("m4b_opt_profjson", 0, __th_67)
	__th_69 := xaRtDataQ("m4b_opt_compd", 0, __th_68)
	__th_70 := xaRtDataQ("m4b_opt_rinit", 0, __th_69)
	__th_71 := xaRtDataQ("m4b_opt_rstep", 0, __th_70)
	__th_72 := xaRtDataQ("m4b_opt_rreply", 0, __th_71)
	__th_73 := xaRtDataQ("m4b_opt_tsep", 0, __th_72)
	__th_74 := xaRtDataQ("m4b_opt_sfile", 0, __th_73)
	__th_75 := xaRtDataQ("rt_has_avx2_fma", 0, __th_74)
	__th_76 := xaRtDataQ("rt_has_sha_ni", 0, __th_75)
	__th_77 := xaRtDataQ("rt_nur_rsv_base", 0, __th_76)
	return xaRtDataQ("rt_nur_rsv_end", 0, __th_77)
}

// Emit CLI flag C-strings and tagged runtime error/bench/GC-stats messages for M4b.
func xaAirM4bRtDataCstrs(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataCstr("m4b_str_t_raw", "t", __th_1)
	__th_3 := xaRtDataCstr("m4b_str_ok_raw", "ok", __th_2)
	__th_4 := xaRtDataCstr("m4b_str_err_raw", "err", __th_3)
	__th_5 := xaRtDataCstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
	__th_6 := xaRtDataCstr("m4b_fl_dashdash", "--", __th_5)
	__th_7 := xaRtDataCstr("m4b_fl_gcsize", "--gc-size", __th_6)
	__th_8 := xaRtDataCstr("m4b_fl_gcthresh", "--gc-thresh", __th_7)
	__th_9 := xaRtDataCstr("m4b_fl_gcs", "-s", __th_8)
	__th_10 := xaRtDataCstr("m4b_fl_sbworker", "--sandbox-worker", __th_9)
	__th_11 := xaRtDataCstr("m4b_fl_call", "--call", __th_10)
	__th_12 := xaRtDataCstr("m4b_fl_arg", "--arg", __th_11)
	__th_13 := xaRtDataCstr("m4b_fl_intarg", "--int-arg", __th_12)
	__th_14 := xaRtDataCstr("m4b_fl_args", "--args", __th_13)
	__th_15 := xaRtDataCstr("m4b_fl_filearg", "--file-arg", __th_14)
	__th_16 := xaRtDataCstr("m4b_fl_filearg2", "--file-arg2", __th_15)
	__th_17 := xaRtDataCstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_16)
	__th_18 := xaRtDataCstr("m4b_fl_alnmanifest", "--aln-manifest", __th_17)
	__th_19 := xaRtDataCstr("m4b_fl_out", "--out", __th_18)
	__th_20 := xaRtDataCstr("m4b_fl_outelf", "--out-elf", __th_19)
	__th_21 := xaRtDataCstr("m4b_fl_outelfhex", "--out-elf-hex", __th_20)
	__th_22 := xaRtDataCstr("m4b_fl_jitaln", "--jit-aln", __th_21)
	__th_23 := xaRtDataCstr("m4b_fl_bench", "--bench", __th_22)
	__th_24 := xaRtDataCstr("m4b_fl_gcstats", "--gc-stats", __th_23)
	__th_25 := xaRtDataCstr("m4b_fl_raw", "--raw", __th_24)
	__th_26 := xaRtDataCstr("m4b_fl_fmtprog", "--format-program", __th_25)
	__th_27 := xaRtDataCstr("m4b_fl_profile", "--profile", __th_26)
	__th_28 := xaRtDataCstr("m4b_fl_profjson", "--profile-json", __th_27)
	__th_29 := xaRtDataCstr("m4b_fl_compd", "--compile-daemon", __th_28)
	__th_30 := xaRtDataCstr("m4b_fl_rinit", "--repl-init", __th_29)
	__th_31 := xaRtDataCstr("m4b_fl_rstep", "--repl-step", __th_30)
	__th_32 := xaRtDataCstr("m4b_fl_rreply", "--repl-reply", __th_31)
	__th_33 := xaRtDataCstr("m4b_fl_tsep", "--turn-sep", __th_32)
	__th_34 := xaRtDataCstr("m4b_fl_sfile", "--script-file", __th_33)
	__th_35 := xaRtDataCstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_34)
	__th_36 := xaAirM4bDataTstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_35)
	__th_37 := xaAirM4bDataTstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_36)
	__th_38 := xaAirM4bDataTstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_37)
	__th_39 := xaAirM4bDataTstr("m4b_msg_bad_call", "Unknown exported function\n", __th_38)
	__th_40 := xaAirM4bDataTstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_39)
	__th_41 := xaAirM4bDataTstr("m4b_msg_nl", "\n", __th_40)
	__th_42 := xaAirM4bDataTstr("m4b_msg_dot", ".", __th_41)
	__th_43 := xaAirM4bDataTstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_42)
	__th_44 := xaAirM4bDataTstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_43)
	__th_45 := xaAirM4bDataTstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_44)
	__th_46 := xaAirM4bDataTstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_45)
	__th_47 := xaAirM4bDataTstr("m4b_msg_gc_minor", " MINOR=", __th_46)
	__th_48 := xaAirM4bDataTstr("m4b_msg_gc_major", " MAJOR=", __th_47)
	return xaAirM4bDataTstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_48)
}

// Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
func xaAirM4bRtJsymStrs(syms any, idx any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaAirM4bRtJsymStrs(
			alTail(syms),
			(idx + 1),
			xaRtDataCstr(alCat("rt_js_", alStr(idx)), alHead(syms), acc),
		)
	}
}

// Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
func xaAirM4bRtJsymEnts(syms any, idx any, acc any) any {
	if (syms == nil) {
		return xaAsm(acc, quadData(0), quadData(0))
	} else {
		lbl := alCat("rt_js_", alStr(idx))
		return xaAsm(acc, quadLabel(lbl), quadLabel(alHead(syms)), xaAirM4bRtJsymEnts(alTail(syms), (idx + 1)))
	}
}

// Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
// AIR x86-64 JIT, never the legacy codegen) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
func xaAirM4bRtSymtabOnto(jitSyms any, acc any) any {
	if (jitSyms == nil) {
		return xaAsm(acc, label("rt_jit_symtab"), quadData(0), quadData(0))
	} else {
		acc1 := xaAsm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zeroBytes(1), align8())
		__th_1 := acc1
		__th_2 := xaAirM4bRtJsymStrs(jitSyms, 0, __th_1)
		__th_3 := xaAsmLbl("rt_jit_symtab", __th_2)
		__th_4 := xaOp1("quad-label", "rt_js_arch", __th_3)
		__th_5 := xaOp1("quad-data", 1, __th_4)
		return xaAirM4bRtJsymEnts(jitSyms, 0, __th_5)
	}
}

// Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
func xaAsmLbl(nm any, acc any) any {
	return alCons([]any{0, nm}, acc)
}

// Record all string-named label definitions from an IR data list into an assembler label table.
func xaAirM4bCollectDataLbls(xs any, tbl any) any {
	if (xs == nil) {
		return tbl
	} else {
		f := alHead(xs)
		if (pairp(f) && alEqual(alHead(f), 0) && stringp(nth(1, f))) {
			return xaAirM4bCollectDataLbls(alTail(xs), xaLblPut(nth(1, f), true, tbl))
		} else {
			return xaAirM4bCollectDataLbls(alTail(xs), tbl)
		}
	}
}

// Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
func xaAirM4bRtDataOpts(bcloRefs any, jitSyms any) any {
	__th_1 := xaAsm(
		nil,
		align8(),
		label("rt_static_roots_start"),
		label("rt_val_t"),
		quadData(7),
		label("rt_val_empty_str"),
		quadData(7),
		label("rt_user_cli_list"),
		quadData(7),
		label("rt_cli_call_args"),
		quadData(7),
		label("rt_static_roots_end"),
		label("rt_str_empty"),
		quadData(6160),
		quadData(0),
		quadData(0),
		label("m4b_bench_ts0"),
		zeroBytes(16),
		label("m4b_bench_ts1"),
		zeroBytes(16),
		label("rt_sym_buckets"),
		zeroBytes(8),
		label("rt_actor_buckets"),
		zeroBytes(8192),
		label("rt_pool_l0_inline_job"),
		zeroBytes(2112),
		label("rt_pool_l1_inline_job"),
		zeroBytes(320),
		label("rt_peer_buckets"),
		zeroBytes(2048),
		label("rt_conn_pend"),
		zeroBytes(2048),
		label("rt_hs_slots"),
		zeroBytes(256),
		label("rt_unix_fd_tab"),
		zeroBytes(32768),
		label("rt_proc_tab"),
		zeroBytes(2048),
		align8(),
		label("m4b_shani_shuf"),
		xaRtActEmitU32sOnto([]any{66051, 67438087, 134810123, 202182159}),
		label("m4b_shani_k32"),
		xaRtActEmitU32sOnto(xaRtActShaKList()),
		align8(),
	)
	__th_2 := xaAirM4bRtDataScalars(__th_1)
	__th_3 := xaAirM4bRtDataCstrs(__th_2)
	__th_4 := xaAirM4bDataBclos(bcloRefs, xaAirRtBcloTable(), __th_3)
	__th_5 := xaAirM4bRtSymtabOnto(jitSyms, __th_4)
	return reverse(__th_5)
}

// Assemble M4b runtime `.data` without a JIT symbol table.
func xaAirM4bRtData(bcloRefs any) any {
	return xaAirM4bRtDataOpts(bcloRefs, nil)
}

// Emit the M4b `_start` entry: pre-scan GC/worker flags, mmap TC+nursery, detect CPU features, run init, dispatch `xa-cli-main` or `--call`.
func xaAirM4bTrampStartIr(acc any) any {
	return xaAsm(
		acc,
		label("_start"),
		movRm(7, 4, 0),
		leaRm(6, 4, 8),
		movRipr("rt_cli_argc", 7),
		movRipr("rt_cli_argv", 6),
		movRr(2, 7),
		addRi(2, 1),
		shlRi(2, 3),
		addRr(2, 6),
		movRipr("rt_cli_envp", 2),
		andRi(4, -16),
		movRi(15, 1),
		label(".Lm4b_pre_lp"),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_sbworker"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_gc"),
		movRi(0, 1),
		movRipr("rt_opt_sbworker", 0),
		jmp(".Lm4b_pre_nx"),
		label(".Lm4b_pre_gc"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcsize"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcthresh"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcs"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_nx"),
		label(".Lm4b_pre_gcsz"),
		addRi(15, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_num_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_num_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_pre_nx"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_pre_nx"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		cmpRi(0, 1073741824),
		jcc("le", ".Lm4b_num_nx"),
		movRi(0, 1073741824),
		label(".Lm4b_num_nx"),
		addRi(1, 1),
		jmp(".Lm4b_num_lp"),
		label(".Lm4b_num_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_pre_nx"),
		cmpRi(0, 65536),
		jcc("ae", ".Lm4b_num_ok"),
		movRi(0, 65536),
		label(".Lm4b_num_ok"),
		addRi(0, 4095),
		andRi(0, -4096),
		movRipr("rt_semi_size", 0),
		label(".Lm4b_pre_nx"),
		addRi(15, 1),
		jmp(".Lm4b_pre_lp"),
		label(".Lm4b_pre_dn"),
		movRi(7, 0),
		movRi(6, 131072),
		movRi(2, 3),
		movRi(10, 34),
		movRi(8, -1),
		movRi(9, 0),
		movRi(0, 9),
		syscall(),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(14, 0),
		movRi(7, 4097),
		movRr(6, 14),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_oom"),
		movGsr(0, 14),
		movRi(11, 7),
		movGsr(65480, 11),
		movRrip(3, "rt_semi_size"),
		movRr(7, 3),
		call("rt_w1s_init_heap"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(2, 0),
		addRr(2, 3),
		movGsr(16, 0),
		movGsr(24, 2),
		movGsr(32, 3),
		movRr(12, 0),
		movRr(13, 2),
		movRr(0, 4),
		subRi(0, 6291456),
		movGsr(504, 0),
		leaRip(0, "rt_str_empty"),
		addRi(0, 2),
		movRipr("rt_val_empty_str", 0),
		movRi(5, 0),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		call("rt_sigaction_ign_pipe"),
		call("rt_init_main_stk"),
		call("m4b_detect_cpu_features"),
		call("rt_cli_env_telemetry"),
		testRi(0, 1),
		jcc("e", ".Lm4b_env_nogc"),
		movRi(1, 1),
		movRipr("m4b_opt_gcstats", 1),
		label(".Lm4b_env_nogc"),
		testRi(0, 2),
		jcc("e", ".Lm4b_env_noprof"),
		movRi(1, 1),
		movRipr("m4b_opt_profile", 1),
		movRipr("m4b_opt_profjson", 1),
		label(".Lm4b_env_noprof"),
		leaRip(7, "m4b_str_t_raw"),
		movRi(6, 1),
		call("rt_intern_buf"),
		movRipr("rt_val_t", 0),
		call("m4b_parse_cli_dashdash"),
		call("xa_init_program"),
		call("rt_freeze_const_globals"),
		movRrip(0, "rt_opt_sbworker"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_chk_climain"),
		jmp("rt_sandbox_worker_main"),
		label(".Lm4b_chk_climain"),
		leaRip(7, "xa_exports_table"),
		leaRip(6, "m4b_cstr_xa_cli_main"),
		call("rt_find_export"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_nocli"),
		movRr(7, 0),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movRr(14, 0),
		movRrip(0, "m4b_opt_profile"),
		movRrip(1, "m4b_opt_profjson"),
		orRr(0, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_climain_gc"),
		movRr(7, 1),
		call("rt_print_profile"),
		label(".Lm4b_climain_gc"),
		movRrip(0, "m4b_opt_gcstats"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_climain_exit"),
		call("m4b_print_gc_stats"),
		label(".Lm4b_climain_exit"),
		movRi(7, 0),
		testRi(14, 7),
		jcc("ne", ".Lm4b_do_exit"),
		movRr(7, 14),
		sarRi(7, 3),
		jmp(".Lm4b_do_exit"),
		label(".Lm4b_nocli"),
		call("rt_cli_validate_flags"),
		call("m4b_run_cli_call"),
		movRrip(0, "m4b_opt_profile"),
		movRrip(1, "m4b_opt_profjson"),
		orRr(0, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_nocli_gc"),
		movRr(7, 1),
		call("rt_print_profile"),
		label(".Lm4b_nocli_gc"),
		movRrip(0, "m4b_opt_gcstats"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_exit0"),
		call("m4b_print_gc_stats"),
		label(".Lm4b_exit0"),
		movRi(7, 0),
		label(".Lm4b_do_exit"),
		movRi(0, 231),
		syscall(),
		label(".Lm4b_oom"),
		movRi(7, 1),
		movRi(0, 231),
		syscall(),
	)
}

// Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
func xaAirM4bTrampCliHelpersIr(acc any) any {
	return xaAsm(
		acc,
		label("m4b_detect_cpu_features"),
		push(3),
		movRi(0, 0),
		movRipr("rt_has_avx2_fma", 0),
		movRipr("rt_has_sha_ni", 0),
		cpuid(),
		movRr(8, 0),
		cmpRi(8, 7),
		jcc("b", ".Lm4b_cpu_done"),
		movRi(0, 1),
		cpuid(),
		movRr(9, 1),
		movRr(10, 9),
		andRi(10, 402657280),
		cmpRi(10, 402657280),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		xorRr(1, 1),
		xgetbv(),
		andRi(0, 6),
		cmpRi(0, 6),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 32),
		jcc("e", ".Lm4b_cpu_chk_shani"),
		movRi(0, 1),
		movRipr("rt_has_avx2_fma", 0),
		label(".Lm4b_cpu_chk_shani"),
		movRr(10, 9),
		andRi(10, 524800),
		cmpRi(10, 524800),
		jcc("ne", ".Lm4b_cpu_done"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 536870912),
		jcc("e", ".Lm4b_cpu_done"),
		movRrip(8, "rt_cli_envp"),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		label(".Lm4b_shani_env_lp"),
		movRm(9, 8, 0),
		cmpRi(9, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		addRi(8, 8),
		leaRip(10, "m4b_env_no_shani"),
		movRi(11, 16),
		label(".Lm4b_shani_env_cmp"),
		cmpRi(11, 0),
		jcc("e", ".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_shani_env_lp"),
		addRi(9, 1),
		addRi(10, 1),
		subRi(11, 1),
		jmp(".Lm4b_shani_env_cmp"),
		label(".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		cmpRi(0, 49),
		jcc("ne", ".Lm4b_cpu_set_shani"),
		movzxRm8(0, 9, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cpu_done"),
		label(".Lm4b_cpu_set_shani"),
		movRi(0, 1),
		movRipr("rt_has_sha_ni", 0),
		label(".Lm4b_cpu_done"),
		pop(3),
		ret(),
		label("m4b_cstr_eq"),
		movRi(2, 0),
		label(".Lm4b_ce_lp"),
		movzxRx8(0, 7, 2),
		movzxRx8(1, 6, 2),
		cmpRr(0, 1),
		jcc("ne", ".Lm4b_ce_no"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ce_yes"),
		addRi(2, 1),
		jmp(".Lm4b_ce_lp"),
		label(".Lm4b_ce_yes"),
		movRi(0, 1),
		ret(),
		label(".Lm4b_ce_no"),
		movRi(0, 0),
		ret(),
		label("m4b_cstr_len"),
		movRi(0, 0),
		label(".Lm4b_cl_lp"),
		movzxRx8(1, 7, 0),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cl_dn"),
		addRi(0, 1),
		jmp(".Lm4b_cl_lp"),
		label(".Lm4b_cl_dn"),
		ret(),
		label("m4b_write_u64"),
		push(5),
		movRr(5, 4),
		subRi(4, 32),
		movMr(5, -32, 7),
		movRr(0, 6),
		movRr(8, 5),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_wu_lp"),
		subRi(8, 1),
		movRi(2, 48),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_wr"),
		label(".Lm4b_wu_lp"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_wu_wr"),
		movRi(2, 0),
		movRi(1, 10),
		divR(1),
		addRi(2, 48),
		subRi(8, 1),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_lp"),
		label(".Lm4b_wu_wr"),
		movRm(7, 5, -32),
		movRr(6, 8),
		movRr(2, 5),
		subRr(2, 8),
		call("rt_write_all"),
		movRr(4, 5),
		pop(5),
		ret(),
		label("m4b_print_gc_stats"),
		push(5),
		movRr(5, 4),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_pfx"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 144),
		movRgs(0, 152),
		addRr(6, 0),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_peak"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 168),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_alloc"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 160),
		movRr(0, 12),
		movRgs(1, 16),
		subRr(0, 1),
		addRr(6, 0),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_minor"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 144),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_major"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 152),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_wswept"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRrip(6, "rt_weak_swept"),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_nl"),
		addRi(6, 2),
		call("rt_write_cstr"),
		pop(5),
		ret(),
		label("m4b_parse_cli_dashdash"),
		push(5),
		movRr(5, 4),
		pushI(1),
		pushI(7),
		subRi(4, 16),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		movRi(10, 1),
		label(".Lm4b_dd_find"),
		cmpRr(10, 8),
		jcc("ge", ".Lm4b_dd_dn"),
		movMr(5, -24, 10),
		movRx64(7, 9, 10),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		movRm(10, 5, -24),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_dd_build"),
		addRi(10, 1),
		jmp(".Lm4b_dd_find"),
		label(".Lm4b_dd_build"),
		addRi(10, 1),
		movMr(5, -24, 10),
		subRi(8, 1),
		movMr(5, -32, 8),
		movRi(0, 7),
		movMr(5, -16, 0),
		label(".Lm4b_dd_lp"),
		movRm(1, 5, -32),
		movRm(2, 5, -24),
		cmpRr(1, 2),
		jcc("l", ".Lm4b_dd_st"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		movRm(1, 5, -32),
		subRi(1, 1),
		movMr(5, -32, 1),
		jmp(".Lm4b_dd_lp"),
		label(".Lm4b_dd_st"),
		movRm(0, 5, -16),
		movRipr("rt_user_cli_list", 0),
		label(".Lm4b_dd_dn"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
func xaAirM4bTrampCliCallIr(acc any) any {
	return xaAsm(
		acc,
		label("m4b_run_cli_call"),
		push(5),
		movRr(5, 4),
		pushI(3),
		pushI(7),
		pushI(7),
		pushI(7),
		subRi(4, 48),
		movRi(0, 1),
		movMr(5, -40, 0),
		label(".Lm4b_cf_lp"),
		movRm(1, 5, -40),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_dn"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_call"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_arg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_call_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_arg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_arg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_intarg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_intarg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_intarg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_args"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		movMr(5, -48, 7),
		call("m4b_cstr_len"),
		movRm(7, 5, -48),
		movRr(6, 0),
		call("rt_cstr_to_num"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_args"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_args"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_bench"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		call("rt_b_parse_lisp"),
		movRr(7, 0),
		call("rt_cli_args_list"),
		movMr(5, -24, 0),
		label(".Lm4b_cfa_lp"),
		movRm(0, 5, -24),
		movRr(1, 0),
		andRi(1, 7),
		cmpRi(1, 1),
		jcc("ne", ".Lm4b_cf_nx"),
		movRm(7, 0, 7),
		movRm(2, 0, 15),
		movMr(5, -24, 2),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cfa_lp"),
		label(".Lm4b_cf_bench"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_bench"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_gcs"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_bn_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_bn_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_cf_bad"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_cf_bad"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		addRi(1, 1),
		cmpRi(1, 18),
		jcc("g", ".Lm4b_cf_bad"),
		jmp(".Lm4b_bn_lp"),
		label(".Lm4b_bn_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cf_bad"),
		movRipr("m4b_opt_bench", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_gcs"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcstats"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_raw"),
		movRi(0, 1),
		movRipr("m4b_opt_gcstats", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_raw"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_raw"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_skipgc"),
		movRi(0, 1),
		movRipr("m4b_opt_raw", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_skipgc"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_filearg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_do_filearg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_filearg2"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_alnfilearg"),
		label(".Lm4b_cf_do_filearg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_file_arg"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_alnfilearg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_alnfilearg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_alnmanifest"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_aln_file_arg"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_alnmanifest"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_alnmanifest"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_out"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_aln_manifest"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_out"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_out"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_outelf"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_out_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_outelf"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_outelf"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_outelfhex"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_outelf_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_outelfhex"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_outelfhex"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_jitaln"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_outelfhex_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_jitaln"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_jitaln"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_prof"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_jit_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_prof"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_profile"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_profj"),
		movRi(0, 1),
		movRipr("m4b_opt_profile", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_profj"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_profjson"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_fmtp"),
		movRi(0, 1),
		movRipr("m4b_opt_profile", 0),
		movRipr("m4b_opt_profjson", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_fmtp"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_fmtprog"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_compd"),
		movRi(0, 1),
		movRipr("m4b_opt_fmtprog", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_compd"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_compd"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rinit"),
		movRi(0, 1),
		movRipr("m4b_opt_compd", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rinit"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rinit"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rstep"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rinit", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rstep"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rstep"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rreply"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rstep", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rreply"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rreply"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_tsep"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rreply", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_tsep"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_tsep"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_sfile"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_tsep", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_sfile"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_sfile"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_skgc2"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_sfile", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_skgc2"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcsize"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcthresh"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcs"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_nx"),
		label(".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		label(".Lm4b_cf_nx"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movMr(5, -40, 1),
		jmp(".Lm4b_cf_lp"),
		label(".Lm4b_cf_dn"),
		movRm(7, 5, -16),
		call("rt_b_reverse"),
		movRipr("rt_cli_call_args", 0),
		movRrip(0, "m4b_opt_compd"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_rc_chkrepl"),
		call("rt_cli_run_comp_daemon"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkrepl"),
		movRrip(7, "m4b_opt_rinit"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_chkjit"),
		movRrip(6, "m4b_opt_rstep"),
		movRrip(2, "m4b_opt_rreply"),
		movRrip(1, "m4b_opt_tsep"),
		movRrip(8, "m4b_opt_sfile"),
		movRrip(9, "m4b_opt_raw"),
		call("rt_cli_run_repl"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkjit"),
		movRrip(7, "m4b_opt_jit_cstr"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_nojit"),
		call("rt_cli_aln_file_arg"),
		movRr(7, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		movRrip(2, "rt_cli_call_args"),
		call("rt_w2s_jit_cli_exec"),
		movMr(5, -32, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		jmp(".Lm4b_rc_out"),
		label(".Lm4b_rc_nojit"),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		leaRip(7, "xa_exports_table"),
		call("rt_find_export"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_rc_found"),
		leaRip(7, "m4b_msg_bad_call"),
		addRi(7, 2),
		call("rt_fatal_str"),
		label(".Lm4b_rc_found"),
		movMr(5, -64, 0),
		movRrip(1, "m4b_opt_bench"),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_hi"),
		movRi(1, 1),
		label(".Lm4b_rc_hi"),
		movMr(5, -48, 1),
		movMr(5, -56, 1),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_blp"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts0"),
		syscall(),
		label(".Lm4b_rc_blp"),
		movRm(7, 5, -64),
		movRrip(6, "rt_cli_call_args"),
		call("rt_apply_list"),
		movMr(5, -32, 0),
		movRm(1, 5, -56),
		subRi(1, 1),
		movMr(5, -56, 1),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_blp"),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_out"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts1"),
		syscall(),
		movRrip(0, "m4b_bench_ts1"),
		movRrip(1, "m4b_bench_ts0"),
		subRr(0, 1),
		movRi(2, 1000000000),
		imulRr(0, 2),
		leaRip(8, "m4b_bench_ts1"),
		movRm(1, 8, 8),
		addRr(0, 1),
		leaRip(8, "m4b_bench_ts0"),
		movRm(1, 8, 8),
		subRr(0, 1),
		movRm(1, 5, -48),
		movRi(2, 1000),
		imulRr(1, 2),
		movRi(2, 0),
		divR(1),
		movRi(1, 1000),
		movRi(2, 0),
		divR(1),
		movMr(5, -72, 0),
		movMr(5, -80, 2),
		movRi(7, 2),
		leaRip(6, "m4b_msg_bench_pfx"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRm(6, 5, -72),
		movRi(7, 2),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_dot"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRm(6, 5, -80),
		movRi(7, 2),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_nl"),
		addRi(6, 2),
		call("rt_write_cstr"),
		label(".Lm4b_rc_out"),
		movRm(7, 5, -32),
		movRrip(6, "m4b_opt_fmtprog"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_raw"),
		movRi(6, 2),
		jmp(".Lm4b_rc_emit"),
		label(".Lm4b_rc_raw"),
		movRrip(6, "m4b_opt_raw"),
		label(".Lm4b_rc_emit"),
		movRrip(2, "m4b_opt_out_cstr"),
		movRrip(1, "m4b_opt_outelf_cstr"),
		movRrip(8, "m4b_opt_outelfhex_cstr"),
		call("rt_cli_emit_result"),
		call("rt_w2s_jit_cli_cleanup"),
		label(".Lm4b_rc_ret"),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_cf_bad"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_bad_cli"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRi(0, 231),
		syscall(),
	)
}

// Emit M4b assembly trampolines `rt_gc_entry`, `rt_call_clo` (with 6+ arg unpacker), and `rt_call_clo_vec`.
func xaAirM4bTrampCloIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_gc_entry"),
		push(5),
		movRr(5, 4),
		pushI(3),
		push(3),
		push(14),
		push(15),
		call("rt_gc_run"),
		pop(15),
		pop(14),
		pop(3),
		movRr(4, 5),
		pop(5),
		ret(),
		label("rt_call_clo"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		cmpRi(0, -1),
		jcc("ne", ".Lm4b_cclo_chk"),
		movRr(7, 6),
		movRr(6, 2),
		jmpR(11),
		label(".Lm4b_cclo_chk"),
		cmpRr(0, 6),
		jcc("ne", "rt_err_arity_clo"),
		label(".Lm4b_cclo_unpack"),
		cmpRi(6, 6),
		jcc("le", ".Lm4b_cclo_regs"),
		movRgs(8, 0),
		addRi(8, 512),
		movRr(1, 6),
		subRi(1, 6),
		cmpRi(1, 1024),
		jcc("a", "rt_err_arity"),
		movGsr(200, 1),
		movRi(9, 0),
		label(".Lm4b_cclo_xlp"),
		cmpRr(9, 1),
		jcc("ae", ".Lm4b_cclo_regs"),
		movRr(0, 9),
		addRi(0, 6),
		movRx64(7, 2, 0),
		movXr64(8, 9, 7),
		addRi(9, 1),
		jmp(".Lm4b_cclo_xlp"),
		label(".Lm4b_cclo_regs"),
		movRr(0, 2),
		cmpRi(6, 1),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(7, 0, 0),
		cmpRi(6, 2),
		jcc("l", ".Lm4b_cclo_go"),
		movRr(1, 6),
		movRm(6, 0, 8),
		cmpRi(1, 3),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(2, 0, 16),
		cmpRi(1, 4),
		jcc("l", ".Lm4b_cclo_go"),
		cmpRi(1, 5),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(8, 0, 32),
		cmpRi(1, 6),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(9, 0, 40),
		label(".Lm4b_cclo_4"),
		movRm(1, 0, 24),
		label(".Lm4b_cclo_go"),
		jmpR(11),
		xaAirRtEmitTailGuardX64Onto,
		label("rt_call_clo_vec"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(0, 6),
		andRi(0, 7),
		cmpRi(0, 5),
		jcc("ne", "rt_err_type"),
		movRm(0, 6, -5),
		andRi(0, 248),
		cmpRi(0, 104),
		jcc("ne", "rt_err_type"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		movRm(2, 6, 3),
		leaRm(6, 6, 11),
		cmpRi(0, -1),
		jcc("e", ".Lm4b_ccv_var"),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_ccv_arerr"),
		movRr(0, 6),
		movRr(6, 2),
		movRr(2, 0),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_ccv_arerr"),
		movRr(6, 2),
		jmp("rt_err_arity_clo"),
		label(".Lm4b_ccv_var"),
		cmpRi(2, 1030),
		jcc("a", "rt_prim_oob"),
		movRr(0, 2),
		shlRi(0, 3),
		addRi(0, 32),
		movRgs(8, 504),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_ccv_stk"),
		addRr(8, 0),
		cmpRr(4, 8),
		jcc("be", "rt_sb_stack_err"),
		label(".Lm4b_ccv_stk"),
		push(5),
		movRr(5, 4),
		movRr(1, 2),
		orRi(1, 1),
		push(1),
		movRr(0, 1),
		shlRi(0, 3),
		subRr(4, 0),
		movRi(0, 7),
		movMr(5, -16, 0),
		movRi(8, 0),
		label(".Lm4b_ccv_cp"),
		cmpRr(8, 2),
		jcc("ae", ".Lm4b_ccv_call"),
		movRx64(0, 6, 8),
		movXr64(4, 8, 0),
		addRi(8, 1),
		jmp(".Lm4b_ccv_cp"),
		label(".Lm4b_ccv_call"),
		movRr(7, 2),
		movRr(6, 4),
		callR(11),
		movRgs(11, 224),
		cmpRr(11, 4),
		jcc("ne", ".Lm4b_ccv_nomv"),
		leaRm(11, 5, 16),
		movGsr(224, 11),
		label(".Lm4b_ccv_nomv"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
func xaAirM4bTrampTryUnwindIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_catch_barrier"),
		push(0),
		push(1),
		push(2),
		movRgs(1, 208),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cb_zero"),
		leaRm(2, 1, 32),
		movRgs(0, 0),
		addRi(0, 63392),
		cmpRr(2, 0),
		jcc("ne", ".Lm4b_cb_nj"),
		movRgs(2, 0),
		addRi(2, 66624),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_nj"),
		cmpRr(2, 0),
		jcc("b", ".Lm4b_cb_push"),
		movRgs(0, 0),
		addRi(0, 69632),
		cmpRr(2, 0),
		jcc("ae", "rt_err_catch_depth"),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_zero"),
		movRgs(2, 0),
		addRi(2, 8704),
		label(".Lm4b_cb_push"),
		movMr(2, 0, 1),
		movMr(2, 8, 5),
		leaRm(0, 4, 32),
		movMr(2, 16, 0),
		leaRip(0, "rt_bad_ret"),
		movMr(2, 24, 0),
		movGsr(208, 2),
		pop(2),
		pop(1),
		pop(0),
		ret(),
		label("rt_bad_ret"),
		leaRip(7, "m4b_msg_bad_ret"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label("rt_unwind_return"),
		movRgs(9, 208),
		cmpRi(9, 0),
		jcc("e", "rt_bad_ret"),
		movRgs(0, 65496),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ur_noar"),
		push(7),
		push(9),
		movRr(10, 4),
		andRi(4, -16),
		push(10),
		subRi(4, 8),
		movRm(7, 9, 8),
		movRr(6, 9),
		call("rt_arena_unwind_to"),
		addRi(4, 8),
		pop(10),
		movRr(4, 10),
		pop(9),
		pop(7),
		label(".Lm4b_ur_noar"),
		movRm(10, 9, 0),
		movGsr(208, 10),
		movRm(5, 9, 8),
		movRm(4, 9, 16),
		movRi(11, 0),
		movGsr(224, 11),
		movRm(11, 9, 24),
		movRr(0, 7),
		jmpR(11),
		label("rt_b_xa_try"),
		movRgs(0, 320),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_try_mok"),
		cmpRi(0, 3),
		jcc("ne", ".Lm4b_try_nested"),
		label(".Lm4b_try_mok"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", ".Lm4b_try_notfn"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		push(7),
		pushI(7),
		subRi(4, 176),
		movRgs(8, 320),
		movMr(5, -56, 8),
		movRgs(8, 344),
		movMr(5, -64, 8),
		movRgs(8, 352),
		movMr(5, -72, 8),
		movRgs(8, 360),
		movMr(5, -80, 8),
		movRgs(8, 376),
		movMr(5, -88, 8),
		movRgs(8, 384),
		movMr(5, -96, 8),
		movRgs(8, 392),
		movMr(5, -104, 8),
		movRgs(8, 208),
		movMr(5, -112, 8),
		movRgs(8, 224),
		movMr(5, -120, 8),
		movRgs(8, 504),
		movMr(5, -128, 8),
		movRgs(8, 65496),
		movMr(5, -136, 8),
		movRgs(8, 496),
		movMr(5, -144, 8),
		movRgs(8, 63400),
		movMr(5, -152, 8),
		movRgs(8, 65528),
		movMr(5, -160, 8),
		movRgs(8, 69696),
		movMr(5, -168, 8),
		movRgs(8, 63408),
		movMr(5, -176, 8),
		movRgs(8, 69656),
		movMr(5, -184, 8),
		movRgs(8, 69664),
		movMr(5, -192, 8),
		movRgs(8, 69672),
		movMr(5, -200, 8),
		movRgs(8, 69680),
		movMr(5, -208, 8),
		movRgs(8, 69688),
		movMr(5, -216, 8),
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_try_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRi(0, 0),
		movGsr(69656, 0),
		movGsr(69664, 0),
		movGsr(69672, 0),
		movGsr(69680, 0),
		movGsr(69688, 0),
		movGsr(69696, 0),
		movRgs(0, 400),
		movGsr(63408, 0),
		movRr(0, 4),
		subRi(0, 1048576),
		cmpRr(0, 4),
		jcc("b", ".Lm4b_try_nw"),
		movRi(0, 0),
		label(".Lm4b_try_nw"),
		movRgs(1, 504),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_try_fok"),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_try_fok"),
		movRr(0, 1),
		label(".Lm4b_try_fok"),
		movGsr(504, 0),
		movRi(0, 3),
		movGsr(320, 0),
		movRm(7, 5, -40),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movMr(5, -40, 0),
		movRm(8, 5, -56),
		movGsr(320, 8),
		movRm(8, 5, -64),
		movGsr(344, 8),
		movRm(8, 5, -72),
		movGsr(352, 8),
		movRm(8, 5, -80),
		movGsr(360, 8),
		movRm(8, 5, -88),
		movGsr(376, 8),
		movRm(8, 5, -96),
		movGsr(384, 8),
		movRm(8, 5, -104),
		movGsr(392, 8),
		movRm(8, 5, -112),
		movGsr(208, 8),
		movRm(8, 5, -120),
		movGsr(224, 8),
		movRm(8, 5, -128),
		movGsr(504, 8),
		movRm(8, 5, -144),
		movGsr(496, 8),
		movRm(8, 5, -152),
		movGsr(63400, 8),
		movRm(8, 5, -160),
		movGsr(65528, 8),
		movRm(8, 5, -168),
		movGsr(69696, 8),
		movRm(8, 5, -176),
		movGsr(63408, 8),
		movRm(8, 5, -184),
		movGsr(69656, 8),
		movRm(8, 5, -192),
		movGsr(69664, 8),
		movRm(8, 5, -200),
		movGsr(69672, 8),
		movRm(8, 5, -208),
		movGsr(69680, 8),
		movRm(8, 5, -216),
		movGsr(69688, 8),
		movRi(8, 0),
		movGsr(200, 8),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_try_mkvec"),
		label("rt_try_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		movRm(8, 5, -56),
		movGsr(320, 8),
		movRm(8, 5, -64),
		movGsr(344, 8),
		movRm(8, 5, -72),
		movGsr(352, 8),
		movRm(8, 5, -80),
		movGsr(360, 8),
		movRm(8, 5, -88),
		movGsr(376, 8),
		movRm(8, 5, -96),
		movGsr(384, 8),
		movRm(8, 5, -104),
		movGsr(392, 8),
		movRm(8, 5, -112),
		movGsr(208, 8),
		movRm(8, 5, -120),
		movGsr(224, 8),
		movRm(8, 5, -128),
		movGsr(504, 8),
		movRm(8, 5, -144),
		movGsr(496, 8),
		movRm(8, 5, -152),
		movGsr(63400, 8),
		movRm(8, 5, -160),
		movGsr(65528, 8),
		movRm(8, 5, -168),
		movGsr(69696, 8),
		movRm(8, 5, -176),
		movGsr(63408, 8),
		movRm(8, 5, -184),
		movGsr(69656, 8),
		movRm(8, 5, -192),
		movGsr(69664, 8),
		movRm(8, 5, -200),
		movGsr(69672, 8),
		movRm(8, 5, -208),
		movGsr(69680, 8),
		movRm(8, 5, -216),
		movGsr(69688, 8),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -136),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_try_noar"),
		movRr(7, 5),
		movRi(6, 0),
		call("rt_arena_unwind_to"),
		label(".Lm4b_try_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_try_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_try_notfn"),
		leaRip(7, "m4b_msg_bad_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label(".Lm4b_try_nested"),
		leaRip(7, "m4b_msg_sb_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
	)
}

// Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
func xaAirM4bTrampParSbIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_clone_thread"),
		andRi(2, -16),
		subRi(2, 32),
		movMr(2, 0, 7),
		movMr(2, 8, 6),
		movMr(2, 16, 1),
		movRi(0, 0),
		movMr(2, 24, 0),
		movRi(7, 331520),
		movRr(6, 2),
		movRi(2, 0),
		movRi(10, 0),
		movRi(8, 0),
		movRi(0, 56),
		syscall(),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_parent"),
		movRm(14, 4, 0),
		movRm(15, 4, 8),
		movRm(3, 4, 16),
		addRi(4, 32),
		movRi(7, 4097),
		movRr(6, 3),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_ct_fail"),
		movGsr(0, 3),
		movRi(5, 0),
		movRgs(12, 16),
		movRgs(13, 24),
		movRgs(0, 504),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_slok"),
		movRr(0, 4),
		subRi(0, 262144),
		movGsr(504, 0),
		label(".Lm4b_ct_slok"),
		movRr(0, 14),
		movRr(7, 15),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		callR(0),
		xorRr(7, 7),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_fail"),
		movRi(7, 1),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_parent"),
		ret(),
		label("rt_sb_longjmp"),
		movRr(0, 7),
		movRgs(5, 344),
		movRgs(4, 352),
		movRgs(3, 376),
		movRgs(14, 384),
		movRgs(15, 392),
		movRgs(11, 360),
		jmpR(11),
		label("rt_jit_invoke_tramp"),
		movRgs(10, 512),
		movRi(0, 0),
		movGsr(200, 0),
		cmpRi(1, 0),
		jcc("ne", ".Lm4b_jit_sb"),
		movRr(11, 7),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_jit_sb"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		pushI(7),
		pushI(7),
		subRi(4, 192),
		movMr(5, -56, 7),
		movMr(5, -64, 6),
		movMr(5, -72, 2),
		movMr(5, -80, 1),
		movMr(5, -88, 8),
		movMr(5, -96, 9),
		movMr(5, -104, 10),
		movRgs(11, 320),
		movMr(5, -112, 11),
		movRgs(11, 344),
		movMr(5, -120, 11),
		movRgs(11, 352),
		movMr(5, -128, 11),
		movRgs(11, 360),
		movMr(5, -136, 11),
		movRgs(11, 376),
		movMr(5, -144, 11),
		movRgs(11, 384),
		movMr(5, -152, 11),
		movRgs(11, 392),
		movMr(5, -160, 11),
		movRgs(11, 208),
		movMr(5, -168, 11),
		movRgs(11, 224),
		movMr(5, -176, 11),
		movRgs(11, 496),
		movMr(5, -184, 11),
		movRgs(11, 504),
		movMr(5, -192, 11),
		movRgs(11, 65496),
		movMr(5, -200, 11),
		movRgs(11, 408),
		movMr(5, -208, 11),
		movRgs(11, 416),
		movMr(5, -216, 11),
		movRgs(11, 424),
		movMr(5, -224, 11),
		movRgs(11, 368),
		movMr(5, -232, 11),
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_sb_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRm(0, 5, -88),
		movGsr(328, 0),
		movRm(0, 5, -96),
		movGsr(336, 0),
		movRm(0, 5, -104),
		movGsr(496, 0),
		movRm(0, 5, -80),
		movGsr(320, 0),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_stk"),
		movGsr(408, 12),
		movGsr(368, 13),
		movRi(0, 0),
		movGsr(416, 0),
		movGsr(424, 0),
		movRr(0, 12),
		movRm(1, 5, -96),
		addRr(0, 1),
		jcc("b", ".Lm4b_jit_stk"),
		cmpRr(0, 13),
		jcc("ae", ".Lm4b_jit_stk"),
		movRr(13, 0),
		label(".Lm4b_jit_stk"),
		movRgs(0, 65472),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_hstk"),
		movGsr(504, 0),
		addRi(0, 16646128),
		movRr(4, 0),
		jmp(".Lm4b_jit_invoke"),
		label(".Lm4b_jit_hstk"),
		movRr(0, 4),
		movRi(1, 1048576),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_jit_sub"),
		movRi(0, 0),
		jmp(".Lm4b_jit_max"),
		label(".Lm4b_jit_sub"),
		subRr(0, 1),
		label(".Lm4b_jit_max"),
		movRgs(1, 504),
		cmpRr(1, 0),
		jcc("ae", ".Lm4b_jit_invoke"),
		movGsr(504, 0),
		label(".Lm4b_jit_invoke"),
		movRm(11, 5, -56),
		movRm(6, 5, -64),
		movRm(2, 5, -72),
		call(".Lm4b_cclo_unpack"),
		movRgs(4, 352),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_rst"),
		movRr(13, 0),
		label(".Lm4b_jit_rst"),
		movRm(8, 5, -112),
		movGsr(320, 8),
		movRm(8, 5, -120),
		movGsr(344, 8),
		movRm(8, 5, -128),
		movGsr(352, 8),
		movRm(8, 5, -136),
		movGsr(360, 8),
		movRm(8, 5, -144),
		movGsr(376, 8),
		movRm(8, 5, -152),
		movGsr(384, 8),
		movRm(8, 5, -160),
		movGsr(392, 8),
		movRm(8, 5, -168),
		movGsr(208, 8),
		movRm(8, 5, -176),
		movGsr(224, 8),
		movRm(8, 5, -184),
		movGsr(496, 8),
		movRm(8, 5, -192),
		movGsr(504, 8),
		movRm(8, 5, -232),
		movGsr(368, 8),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jit_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jit_noar"),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_jit_mkvec"),
		label("rt_sb_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jcat_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jcat_rst"),
		movRr(13, 0),
		label(".Lm4b_jcat_rst"),
		movRm(8, 5, -112),
		movGsr(320, 8),
		movRm(8, 5, -120),
		movGsr(344, 8),
		movRm(8, 5, -128),
		movGsr(352, 8),
		movRm(8, 5, -136),
		movGsr(360, 8),
		movRm(8, 5, -144),
		movGsr(376, 8),
		movRm(8, 5, -152),
		movGsr(384, 8),
		movRm(8, 5, -160),
		movGsr(392, 8),
		movRm(8, 5, -168),
		movGsr(208, 8),
		movRm(8, 5, -176),
		movGsr(224, 8),
		movRm(8, 5, -184),
		movGsr(496, 8),
		movRm(8, 5, -192),
		movGsr(504, 8),
		movRm(8, 5, -232),
		movGsr(368, 8),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jcat_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jcat_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_jit_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
// Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
func xaAirM4bTrampShaniIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_sha256_blocks_shani"),
		cmpRi(2, 0),
		jcc("le", ".Lm4b_shani_ret"),
		movdquXm(4, 7, 0),
		movdquXm(5, 7, 16),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdqaXx(1, 5),
		punpckhqdqXx(1, 4),
		movdqaXx(2, 5),
		punpcklqdqXx(2, 4),
		leaRip(8, "m4b_shani_shuf"),
		movdquXm(8, 8, 0),
		leaRip(8, "m4b_shani_k32"),
		label(".Lm4b_shani_blk_lp"),
		xaRtActEmitShani64roundsOnto,
		addRi(6, 64),
		subRi(2, 1),
		jcc("ne", ".Lm4b_shani_blk_lp"),
		movdqaXx(4, 2),
		punpckhqdqXx(4, 1),
		movdqaXx(5, 2),
		punpcklqdqXx(5, 1),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdquMx(7, 0, 4),
		movdquMx(7, 16, 5),
		label(".Lm4b_shani_ret"),
		ret(),
	)
}

// Concatenate all seven M4b x86-64 assembly trampoline blocks into a single forward IR list.
func xaAirM4bTrampolineIr() any {
	return reverse(
		func() any {
			__th_1 := nil
			__th_2 := xaAirM4bTrampStartIr(__th_1)
			__th_3 := xaAirM4bTrampCliHelpersIr(__th_2)
			__th_4 := xaAirM4bTrampCliCallIr(__th_3)
			__th_5 := xaAirM4bTrampCloIr(__th_4)
			__th_6 := xaAirM4bTrampTryUnwindIr(__th_5)
			__th_7 := xaAirM4bTrampParSbIr(__th_6)
			return xaAirM4bTrampShaniIr(__th_7)
		}(),
	)
}

// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
func xaAirM4bCompileInitProgram(cmod any, topFn any, sst any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	rquos := reverse(xaCmodXcmquos(qmod0))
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
		pbuf2 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, pbuf1)
		pbuf3 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2)
		sst1 := xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304, sst)
		sst2 := xaInitStreamParQuotes(wquos, totw, 0, xaCmodO2P(smod2), smod2, 4194304, sst1)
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
		buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2)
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

// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
func xaAirM4bExtraRootsOpts(cmod any, bcloRefs any, bcloTbl any, usesJitP any) any {
	r0a := []any{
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
		"rt_b_format_sexp",
		"rt_write_cstr",
		"rt_write_all",
		"rt_b_string_to_number",
		"rt_b_number_to_string",
		"rt_w1s_str_from_cstr",
		"rt_b_cons",
		"rt_b_reverse",
		"rt_b_parse_lisp",
		"rt_cli_args_list",
		"rt_b_car",
		"rt_apply_list",
		"rt_cstr_to_num",
		"rt_w2s_cstr_len",
		"rt_prim_oob",
		"rt_sb_stack_err",
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_cli_file_arg",
		"rt_cli_aln_file_arg",
		"rt_cli_aln_manifest",
		"rt_cli_env_telemetry",
		"rt_cli_validate_flags",
		"rt_cli_run_repl",
		"rt_cli_run_comp_daemon",
		"rt_cli_emit_result",
		"rt_print_profile",
	}
	r0 := func() any { if alTruthy(usesJitP) { return alCons("rt_sandbox_worker_main", alCons("rt_w2s_jit_cli_exec", alCons("rt_w2s_jit_cli_cleanup", r0a))) }; return r0a }()
	r1 := func() any { if (xaCmodXcmbigord(cmod) == nil) { return r0 }; return alCons("rt_cstr_to_num", r0) }()
	r2 := func() any { if (xaCmodXcmquos(cmod) == nil) { return r1 }; return alCons("rt_b_cons", alCons("rt_b_map_from_pairs", alCons("rt_b_f64", alCons("rt_cstr_to_num", r1)))) }()
	return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, r2)
}

// Wrapper returning M4b non-JIT runtime tree-shaking roots.
func xaAirM4bExtraRoots(cmod any, bcloRefs any, bcloTbl any) any {
	return xaAirM4bExtraRootsOpts(cmod, bcloRefs, bcloTbl, nil)
}

// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
// `rt-names` is the name -> t membership map of the kept runtime routines.
func xaAirM4bNonjitStubsIr(rtNames any) any {
	a0 := nil
	a1 := func() any { if (xaSbHasP("rt_sandbox_worker_main", rtNames) == nil) { return xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7, 1), movRi(0, 231), syscall()) }; return a0 }()
	a2 := func() any { if (xaSbHasP("rt_w2s_jit_cli_exec", rtNames) == nil) { return xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7, 1), movRi(0, 231), syscall()) }; return a1 }()
	a3 := func() any { if (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) == nil) { return xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret()) }; return a2 }()
	return reverse(a3)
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

// Emit legacy-JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
func xaAirM4bJitCompatIr() any {
	return reverse(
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

// Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
// -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
func xaAirM4bParFusedChunkLoop(hfuncs any, dataKinds any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, sdefs any, target any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any, pctx any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		afn1 := xaAirOptHFn(alHead(hfuncs))
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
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
						return alOr(xaAirRtAnyJitRefP(fnRefs), func() any { return xaAirRtAnyJitRefP(nbAcc) })
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		res := xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, nil, nil, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := xaPeepholeO2(irList)
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirM4bParFusedChunkLoop(
				alTail(hfuncs),
				dataKinds,
				fnLblMap,
				dataMap,
				bcloTbl,
				xaParResetCode(newMod),
				nsst,
				nsdefs,
				target,
				jit1,
				nbSeen,
				nbAcc,
				alHead(rr),
				alTail(rr),
				pctx,
			)
		}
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

// Find private inlinees using the legacy 95-node AST screen, without admitting a self-recursive peel.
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

// Reuse the legacy call-site cost estimate. Dead-definition removal separately proves there are no references.
func xaAirM4bInlinePlan(cmod any) any {
	locals := xaCmodXcmlocals(cmod)
	names := xaCmodXcmfunord(cmod)
	exports := xaBuildNameSet(xaCmodXcmexports(cmod), nil)
	private := xaAirM4bInlinePrivate(names, locals, exports, nil)
	if (private == nil) {
		return map[any]any{}
	} else {
		funs := xaCmodXcmfuns(cmod)
		counts := xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, map[any]any{}))
		return xaAirM4bInlineCandidates(private, funs, counts, xaCmodUtbl(cmod), map[any]any{})
	}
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
											xaAirOptHInlineDataOkP(xaAirInstArgs(ins), kinds),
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
			nil,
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

// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
func xaAirM4bInlineAirCandidates(fns any, plan any, sigs any, kinds any, acc any) any {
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
				alTruthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn)))) {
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
			func() any { if alTruthy(new_2) { return alPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_2))) }; return acc }(),
		)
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
func xaAirM4bInlineBlock(ins any, i any, n any, curName any, params any, attrs any, term any, caller any, candidates any, acc any, ctx any) any {
	if (i >= n) {
		return []any{
			alCons(xaAirMkBlk(0, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4, ctx)),
			nth(0, ctx),
			nth(1, ctx),
			nth(2, ctx),
			nth(3, ctx),
			nth(5, ctx),
		}
	} else {
		site := alAt(ins, i)
		cand := func() any { if (nth(5, ctx) < 3) { return xaAirM4bInlineCallCandidate(site, caller, candidates) }; return nil }()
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
				src,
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
				alWrap((nth(5, ctx) + 1)),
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
		if (nth(5, ctx) == 0) {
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
			[]any{nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)},
		)
	}
}

// Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
func xaAirM4bInlineAirFns(fns any, candidates any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		nf := xaAirM4bInlineBlocks(
			blocks,
			0,
			nb,
			fn,
			candidates,
			[]any{xaAirFnValtbl(fn), 0, xaAirOptHInlineSeedBnames(blocks, 0, nb, map[any]any{}), 0, nil, 0},
		)
		return xaAirM4bInlineAirFns(alTail(fns), candidates, alCons(nf, acc))
	}
}

// Lower the whole module once to make cross-worker call replacement and dead-definition removal agree.
func xaAirM4bInlineModule(cmod any, topFn any, plan any) any {
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	defs := nth(1, alTail(sr))
	n := xaListLen(defs)
	pureClo := xaAirLCmodPureCloP(cmod, true)
	hd := func() any {
		if (n >= 64) {
			return xaAirMergeLowerChunks(
				pmapVec(
					xaAirParLowerChunk,
					xaAirSplitChunksLoop(
						defs,
						0,
						8,
						alWrap(alDiv(n, 8)),
						alMod(n, 8),
						0,
						1000000,
						sigs,
						topFn,
						pureClo,
						nil,
						nil,
						nil,
					),
				),
				0,
				nil,
				nil,
			)
		} else {
			r := xaAirParLowerChunk([]any{0, defs, sigs, topFn, pureClo})
			if alTruthy(xaAirErrP(r)) {
				panic(alTail(r))
			} else {
				return alTail(r)
			}
		}
	}()
	fns := alHead(hd)
	data := alTail(hd)
	kinds := xaAirOptHInlineBuildDataKinds(data, map[any]any{})
	cands := xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, map[any]any{})
	if (alLen(cands) == 0) {
		return nil
	} else {
		rw := xaAirM4bInlineAirFns(fns, cands, nil)
		live := xaAirM4bInlineLiveFns(rw, cands, map[any]any{})
		shaken := xaAirM4bInlineShakeFns(rw, cands, live, map[any]any{}, nil)
		return alCons(xaAirMkMod("module", data, alHead(shaken), []any{"target-independent"}), alTail(shaken))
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
	fnLblMap0 := nth(6, task)
	topFn := nth(7, task)
	wopts := nth(8, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	inlineP := nth(2, wopts)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, true, nil, nil, topFn)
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
		m0a := xaCmodUpd(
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
			nil,
		)
		m0 := xaCmodUpd(
			m0a,
			_data,
			xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)),
		)
		bcloTbl := func() any { if alTruthy(initJitP) { return map[any]any{} }; return xaAirRtBcloTable() }()
		target := xaAirRaTargetX64()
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
		)
		mf := nth(0, res)
		csst := nth(1, res)
		sdefs := nth(2, res)
		jit0 := nth(3, res)
		bseen0 := nth(4, res)
		bacc0 := nth(5, res)
		rtRefs := nth(6, res)
		b1 := func() any { if alTruthy(jit0) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0) }()
		b2 := func() any { if alTruthy(jit0) { return b1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, alHead(b1), alTail(b1)) }()
		b3 := func() any { if alTruthy(jit0) { return b2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, alHead(b2), alTail(b2)) }()
		bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
		jitF := alOr(jit0, func() any { return xaAirRtAnyJitRefP(bclos) })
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
			xaCmodXcmquos(mf),
			xaCmodXcmdata(mf),
		}
		return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
	}
}

// Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
func xaAirM4bUnpackFusedLoop(rawVec any, idx any, n any, chunksRev any, jitP any, bseen any, bacc any, rseen any, racc any, hasQuosP any) any {
	if (idx >= n) {
		return []any{xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, hasQuosP}
	} else {
		it := alAt(rawVec, idx)
		pch := nth(0, it)
		cjit := nth(1, it)
		cbclos := nth(2, it)
		crefs := nth(3, it)
		njit := alOr(jitP, func() any { return cjit })
		nhq := alOr(hasQuosP, func() any { return (!(nth(9, pch) == nil)) })
		br := func() any { if alTruthy(njit) { return alCons(bseen, bacc) }; return xaAirM4bDedupRefsLoop(cbclos, bseen, bacc) }()
		rr := func() any { if alTruthy(njit) { return alCons(rseen, racc) }; return xaAirM4bDedupRefsLoop(crefs, rseen, racc) }()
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
			nhq,
		)
	}
}

// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
// runtime when the program can JIT, else the routines its references reach plus element 4, the kept-name set.
func xaAirM4bSelectRtRaw(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any) any {
	if alTruthy(usesJitP) {
		return xaAirRtFullRawAndLblMap()
	} else {
		er0 := xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, nil)
		extraRoots := func() any { if alTruthy(hasQuosP) { return alCons("rt_b_cons", alCons("rt_b_map_from_pairs", alCons("rt_b_f64", alCons("rt_cstr_to_num", er0)))) }; return er0 }()
		r1 := xaAirRtShakenRawFromRefs("x86-64", uRefs, extraRoots)
		nm1 := xaAirRtRformNamesMap(nth(1, r1), map[any]any{})
		if (alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", nm1)) &&
			(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", nm1))))) {
			r2 := xaAirRtShakenRawFromRefs("x86-64", uRefs, alCons("rt_sandbox_worker_main", extraRoots))
			return xaAppendFast(r2, []any{xaAirRtRformNamesMap(nth(1, r2), map[any]any{})})
		} else {
			return xaAppendFast(r1, []any{nm1})
		}
	}
}

// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
func xaAirM4bStage2RtFromRefs(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any) any {
	bcloTbl := xaAirRtBcloTable()
	raw := xaAirM4bSelectRtRaw(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl)
	rtData := nth(0, raw)
	rtRforms := nth(1, raw)
	rtFnLblMap := nth(3, raw)
	sst0 := xaStreamNew(
		func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return 176 }(),
		nil,
	)
	sst1a := xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304, sst0)
	sst1 := func() any {
		if alTruthy(usesJitP) {
			return xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
		} else {
			stubs := xaAirM4bNonjitStubsIr(nth(4, raw))
			if (stubs == nil) {
				return sst1a
			} else {
				return xaStreamAddIr(stubs, 4194304, sst1a)
			}
		}
	}()
	rtDm := xaBeX64BuildDataMapLoop(rtData, map[any]any{})
	rpr := xaAirParLowerCompileRt(
		rtRforms,
		"x86-64",
		nth(2, raw),
		func() any { if alTruthy(usesJitP) { return nil }; return bcloTbl }(),
		rtData,
		rtFnLblMap,
		rtDm,
		cmod0b,
		sst1,
	)
	cmod0d := nth(0, rpr)
	sst2 := nth(1, rpr)
	bcloRefs := func() any { if alTruthy(usesJitP) { return mapKeys(bcloTbl) }; return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2, rpr), rtData, cmod0b, bcloTbl)) }()
	jitSyms := func() any {
		if alTruthy(usesJitP) {
			rtData0 := xaAirM4bRtDataOpts(bcloRefs, nil)
			defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
			return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
		} else {
			return nil
		}
	}()
	return []any{cmod0d, sst2, bcloRefs, jitSyms}
}

// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
func xaAirM4bParVhlChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, true, nil, nil, topFn)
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
	cmod0 := xaAirPrepCmodOpts(forms, capsStr, shk, nil, pure, o2, nil, nil, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	parP := ((sb == nil) && (verifyP == nil) && (nF0 >= 160))
	resPr := func() any {
		if alTruthy(parP) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				defs := nth(1, alTail(sr))
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				tasks := xaAirSplitChunksLoop(defs, 0, nworkers, qd, rd, 0, 1000000, fnSigs, topFn, nil, nil, nil, nil)
				resVec := pmapVec(xaAirM4bParVhlChunk, tasks)
				mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
				lfuncs := alHead(mpr)
				modData := alTail(mpr)
				fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
				cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
				dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
				lmod := xaAirMkMod("module", modData, lfuncs, []any{"target-independent"})
				return []any{fnLblMap, cmod0b, dataMap, lmod}
			}
		} else {
			lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
			hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
			hfuncs0 := xaAirModFuncs(hmod)
			modData := xaAirModData(hmod)
			fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
			cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			lmod := xaAirOptCompileHmod(nil, hmod)
			return []any{fnLblMap, cmod0b, dataMap, lmod}
		}
	}()
	fnLblMap := nth(0, resPr)
	cmod0b := nth(1, resPr)
	dataMap := nth(2, resPr)
	lmod := nth(3, resPr)
	usesJitP := xaAirRtModUsesJitP(lmod)
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	return []any{topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0}
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
func xaAirM4bStage2RtOpts(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any) any {
	uRefs := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(lmod), nil) }()
	return xaAirM4bStage2RtFromRefs(uRefs, cmod0b, usesJitP, bcloRefs0, nil, jitNoteP)
}

// M4b Stage 2: select full or shaken AIR runtime, emit trampolines + compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
func xaAirM4bStage2Rt(lmod any, cmod0b any, usesJitP any, bcloRefs0 any) any {
	return xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, nil)
}

// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --backend air-m4b --jit-aln` requires.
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
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaCompileAirM4bCmodElf(
		xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true),
		prof,
	)
}

// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
// Select the compiled image only when the inlining delta stays below 1% of the original ELF size.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElf(cmod any, prof any) any {
	verifyP := alOr(xaCmodSandboxP(cmod), func() any { return (!(xaCmodCaps(cmod) == nil)) })
	enabled := alAnd(
		xaCmodO2P(cmod),
		func() any {
			return ((!alTruthy(verifyP)) && (!(alTruthy(xaAirM4bNoInlineP(cmod, prof)))))
		},
	)
	plan := func() any { if alTruthy(enabled) { return xaAirM4bInlinePlan(cmod) }; return map[any]any{} }()
	baseline := xaCompileAirM4bCmodElfPlan(cmod, prof)
	alt := func() any { if (alLen(plan) == 0) { return nil }; return xaAirM4bInlineElf(cmod, plan) }()
	if (alTruthy(alt) && ((alHead(alt) * 100) <= (alHead(baseline) * 101))) {
		return alt
	} else {
		return baseline
	}
}

// Compile the rewritten module with the normal M4b runtime and codegen stages.
func xaAirM4bInlineElf(cmod any, plan any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	rw := xaAirM4bInlineModule(cmod, topFn, plan)
	if (rw == nil) {
		return nil
	} else {
		ord := xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), alTail(rw), nil)
		next := xaCmodUpd(cmod, _funord, ord)
		return xaAirM4bFinishHmod(next, topFn, nil, true, true, alHead(rw))
	}
}

// Emit the unchanged M4b pipeline for normal builds and as the size-guard reference.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfPlan(cmod0 any, prof any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	noInl := xaAirM4bNoInlineP(cmod0, prof)
	inlineP := alAnd(xaCmodO2P(cmod0), func() any { return ((noInl == nil) && (verifyP == nil)) })
	parFusedP := ((sb == nil) && (verifyP == nil) && (nF0 >= 64))
	if alTruthy(parFusedP) {
		fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
		sr := xaAirLScanCmod(cmod0, topFn, nil)
		if alTruthy(xaAirErrP(sr)) {
			panic(alTail(sr))
		} else {
			fnSigs := nth(0, alTail(sr))
			dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
			defs := alHead(dSp)
			topDefs := alTail(dSp)
			funs0 := xaCmodXcmfuns(cmod0)
			preJitP := ((!(xaSbGet("xa-jit-compile", funs0) == nil)) ||
				(!(xaSbGet("xa-jit-compile-sandbox", funs0) == nil)) ||
				(!(xaSbGet("xa_jit_compile", funs0) == nil)) ||
				(!(xaSbGet("xa_jit_compile_sandbox", funs0) == nil)))
			nworkers := func() any { if (nF0 >= 160) { return 8 }; return 4 }()
			cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
			cmodw := xaAirM4bWorkerCmod(cmodp, prof)
			id0 := xaCmodXcmid(cmodp)
			wopts := []any{preJitP, prof, inlineP}
			tasks := xaAirSplitFusedChunksLoop(
				defs,
				0,
				nworkers,
				0,
				0,
				id0,
				cmodw,
				fnSigs,
				fnLblMap0,
				topFn,
				wopts,
				nil,
			)
			rawVec := pmapVec(xaAirM4bParFusedChunk, tasks)
			topRaw := func() any {
				if (topDefs == nil) {
					return nil
				} else {
					return xaAirM4bParFusedChunk(
						[]any{
							nworkers,
							(id0 + ((nworkers + 1) * 10000000)),
							((nworkers + 1) * 1000000),
							topDefs,
							cmodw,
							fnSigs,
							fnLblMap0,
							topFn,
							wopts,
						},
					)
				}
			}()
			unp0 := xaAirM4bUnpackFusedLoop(
				rawVec,
				0,
				alLen(rawVec),
				nil,
				preJitP,
				map[any]any{},
				nil,
				map[any]any{},
				nil,
				nil,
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
			hasQuosP := nth(4, unp)
			cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return xaAirRtCollectBcloRefs(nil, cmodp) }()
			bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, cmodBclos) }()
			usesJitP := alOr(jitChunks, func() any { return xaAirRtAnyJitRefP(bcloRefs0) })
			jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
			cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + 100000000))
			s2 := xaAirM4bStage2RtFromRefs(uRefs, cmodRt0, usesJitP, bcloRefs0, hasQuosP, jitNoteP)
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
			ipr := xaAirM4bCompileInitProgram(cmod1, topFn, sst3)
			modf := alHead(ipr)
			sstf0 := alTail(ipr)
			sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
			bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
			rtdata := xaAirM4bRtDataOpts(bcloRefsF, jitSyms)
			udata := xaBuildUserData(modf)
			return xaStreamFinishElfOpts(
				sstf,
				rtdata,
				udata,
				0,
				func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
			)
		}
	} else {
		lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod)
	}
}

// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
func xaAirM4bFinishHmod(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, map[any]any{})) }; return hfuncs0 }()
	hmod1 := func() any { if alTruthy(inlineP) { return xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod)) }; return hmod }()
	lmod0 := xaAirOptCompileHmodOpts(nil, hmod1, alOr(inlineP, func() any { return noInl }))
	lmod := func() any {
		if (prof == nil) {
			return lmod0
		} else {
			return xaAirMkMod(
				xaAirModName(lmod0),
				xaAirModData(lmod0),
				xaAirAttachProfFidsLoop(xaAirModFuncs(lmod0), xaCmodXcmfuns(cmod0b), topFn, nil),
				xaAirModAttrs(lmod0),
			)
		}
	}()
	usesJitP := xaAirRtModUsesJitP(lmod)
	jitNoteP := xaAirM4bJitNoteP(usesJitP, cmod0b)
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	s2 := xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP)
	cmod0d := nth(0, s2)
	sst2 := nth(1, s2)
	bcloRefs := nth(2, s2)
	jitSyms := nth(3, s2)
	ipr := xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
	modf := alHead(ipr)
	sstf := alTail(ipr)
	bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
	rtdata := xaAirM4bRtDataOpts(bcloRefsF, jitSyms)
	udata := xaBuildUserData(modf)
	return xaStreamFinishElfOpts(
		sstf,
		rtdata,
		udata,
		0,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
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

// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4bElf(forms any) any {
	packed := xaCompileAirM4bElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
func xaDaemonPrefix() any {
	return nil
}

// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
// prefix is unused), so a portable-runtime compiler's daemon never reaches the legacy x86-64 pipeline.
// !caps: (!jit !io !try)
func xaDaemonCompile(forms any, _pfx any) any {
	return xaCompileAirM4bElfPacked(forms)
}

