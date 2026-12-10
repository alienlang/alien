// [Alien pure view (go) | 78 fns, 0 structs | 0 effectful]
// effects: pmap=1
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

// Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns.
func xaDwlParamName(p any) any {
	if symbolp(p) {
		n := alStr(p)
		if ((alLen(n) == 0) || (alAt(n, 0) == 38)) {
			return nil
		} else {
			return n
		}
	} else if (pairp(p) && symbolp(alHead(p))) {
		return xaDwlParamName(alHead(p))
	} else {
		return nil
	}
}

// True when a type-table parameter type is an FP/SIMD type (passed in xmm/v0..v7 rather than GPRs; aliases are
// already resolved there; a refinement keeps the base type at its head).
func xaDwlF64TypeP(ty any) any {
	if stringp(ty) {
		return (alEqual(ty, "f64") ||
			alEqual(ty, "f32") ||
			alEqual(ty, "f64x2") ||
			alEqual(ty, "f32x4") ||
			alEqual(ty, "i64x2") ||
			alEqual(ty, "i32x4") ||
			alEqual(ty, "i16x8") ||
			alEqual(ty, "i8x16"))
	} else if symbolp(ty) {
		return xaDwlF64TypeP(alStr(ty))
	} else if pairp(ty) {
		return xaDwlF64TypeP(alHead(ty))
	} else {
		return nil
	}
}

// True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`).
func xaDwlF64FnP(name any, ftypes any) any {
	hit := func() any { if (ftypes == nil) { return nil }; return xaSbGet(name, ftypes) }()
	return alAnd(
		pairp(hit),
		func() any {
			return alAnd(pairp(alTail(hit)), func() any { return xaDwlAnyF64P(alHead(alTail(hit))) })
		},
	)
}

// True when a parameter type list holds an `f64`.
func xaDwlAnyF64P(tys any) any {
	if (!pairp(tys)) {
		return nil
	} else if alTruthy(xaDwlF64TypeP(alHead(tys))) {
		return true
	} else {
		return xaDwlAnyF64P(alTail(tys))
	}
}

// Parameter names of the function table entry `rec`, or nil (none, or not describable).
func xaDwlParams(rec any) any {
	if (pairp(rec) && pairp(alTail(rec)) && pairp(alTail(alTail(rec)))) {
		return xaDwlParamsLoop(nth(2, rec), nil)
	} else {
		return nil
	}
}

// Collect the names of the parameter specs `ps`; nil as soon as one cannot be described.
func xaDwlParamsLoop(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (!pairp(ps)) {
		return nil
	} else {
		n := xaDwlParamName(alHead(ps))
		if (n == nil) {
			return nil
		} else {
			return xaDwlParamsLoop(alTail(ps), alCons(n, acc))
		}
	}
}

// Mask of the x86-64 registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are
// preserved, r12, r13, rbp and rsp pinned).
func xaDwlCallMask() any {
	return 4039
}

// Mask of the AArch64 registers a call may change: x0..x18, x26, x27 and x30 (x19..x25, x28 and x29 survive calls).
func xaDwlCallMaskA64() any {
	return 1275592703
}

// Bit of hardware register `r`.
func xaDwlBit(r any) any {
	return alWrap(alShl(1, r))
}

// Bit of AArch64 GPR `r` (0 for xzr/sp = 31).
func xaDwlA64Bit(r any) any {
	if ((r < 0) || (r >= 31)) {
		return 0
	} else {
		return alWrap(alShl(1, r))
	}
}

// Write-mask effect for a single AArch64 destination GPR `r` (xzr/sp writes no tracked register).
func xaDwlA64W1(r any) any {
	return []any{1, xaDwlA64Bit(r)}
}

// ModRM reg field extended by REX.R.
func xaDwlReg(m any, rex any) any {
	return ((alShr(m, 3) & 7) | func() any { if ((rex & 4) == 0) { return 0 }; return 8 }())
}

// ModRM rm field extended by REX.B.
func xaDwlRm(m any, rex any) any {
	return ((m & 7) | func() any { if ((rex & 1) == 0) { return 0 }; return 8 }())
}

// Register in the low three opcode bits, extended by REX.B.
func xaDwlOpreg(op any, rex any) any {
	return ((op & 7) | func() any { if ((rex & 1) == 0) { return 0 }; return 8 }())
}

// Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory.
func xaDwlRmWrite(m any, rex any) any {
	return []any{1, func() any { if (alShr(m, 6) == 3) { return xaDwlBit(xaDwlRm(m, rex)) }; return 0 }()}
}

// Effect of the instruction `[i, end)` of `s` (decoded length known).
func xaDwlEffect(s any, i any, end any) any {
	return xaDwlEffPfx(s, i, end)
}

// Skip legacy prefixes, then a REX byte, and classify the opcode.
func xaDwlEffPfx(s any, i any, end any) any {
	if (i >= end) {
		return []any{4}
	} else {
		b := alAt(s, i)
		if alTruthy(xaDwcLegacyPfxP(b)) {
			return xaDwlEffPfx(s, alWrap((i + 1)), end)
		} else if ((b >= 64) && (b <= 79)) {
			return xaDwlEffOp(s, alWrap((i + 1)), end, b)
		} else {
			return xaDwlEffOp(s, i, end, 0)
		}
	}
}

// ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing.
func xaDwlEffAlu(op any, m any, rex any) any {
	lo := (op & 7)
	if (lo >= 6) {
		return []any{4}
	} else if ((op & 56) == 56) {
		return []any{1, 0}
	} else if (lo < 2) {
		return xaDwlRmWrite(m, rex)
	} else if (lo < 4) {
		return []any{1, xaDwlBit(xaDwlReg(m, rex))}
	} else {
		return []any{1, 1}
	}
}

// Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`.
func xaDwlEffGrp(op any, g any, m any, rex any) any {
	if (op < 254) {
		if (g < 2) {
			return []any{1, 0}
		} else if (g < 4) {
			return xaDwlRmWrite(m, rex)
		} else {
			return []any{1, 5}
		}
	} else if (g < 2) {
		return xaDwlRmWrite(m, rex)
	} else if (g < 4) {
		return []any{3}
	} else if (g < 6) {
		return []any{0}
	} else if (g == 6) {
		return []any{1, 0}
	} else {
		return []any{4}
	}
}

// One-byte opcodes `40`-`FF`.
func xaDwlEff1b(op any, m any, rex any) any {
	w := (!((rex & 8) == 0))
	mod3 := (alShr(m, 6) == 3)
	reg := xaDwlReg(m, rex)
	if ((op >= 80) && (op <= 87)) {
		return []any{1, 0}
	} else if ((op >= 88) && (op <= 95)) {
		return []any{1, xaDwlBit(xaDwlOpreg(op, rex))}
	} else if ((op == 104) || (op == 106) || (op == 132) || (op == 133) || (op == 168) || (op == 169)) {
		return []any{1, 0}
	} else if ((op == 105) || (op == 107) || (op == 138) || (op == 141)) {
		return []any{1, xaDwlBit(reg)}
	} else if ((op >= 112) && (op <= 127)) {
		return []any{1, 0}
	} else if ((op >= 128) && (op <= 131)) {
		if ((alShr(m, 3) & 7) == 7) {
			return []any{1, 0}
		} else {
			return xaDwlRmWrite(m, rex)
		}
	} else if ((op == 134) || (op == 135)) {
		return []any{
			1,
			(xaDwlBit(reg) | func() any { if alTruthy(mod3) { return xaDwlBit(xaDwlRm(m, rex)) }; return 0 }()),
		}
	} else if (op == 136) {
		return xaDwlRmWrite(m, rex)
	} else if (op == 137) {
		if (alTruthy(mod3) && alTruthy(w)) {
			return []any{2, xaDwlRm(m, rex), reg}
		} else {
			return xaDwlRmWrite(m, rex)
		}
	} else if (op == 139) {
		if (alTruthy(mod3) && alTruthy(w)) {
			return []any{2, reg, xaDwlRm(m, rex)}
		} else {
			return []any{1, xaDwlBit(reg)}
		}
	} else if ((op >= 144) && (op <= 151)) {
		r := xaDwlOpreg(op, rex)
		if (r == 0) {
			return []any{1, 0}
		} else {
			return []any{1, (1 | xaDwlBit(r))}
		}
	} else if (op == 152) {
		return []any{1, 1}
	} else if (op == 153) {
		return []any{1, 4}
	} else if ((op >= 176) && (op <= 191)) {
		return []any{1, xaDwlBit(xaDwlOpreg(op, rex))}
	} else if ((op == 192) || (op == 193) || ((op >= 208) && (op <= 211)) || (op == 198) || (op == 199)) {
		return xaDwlRmWrite(m, rex)
	} else if ((op == 194) || (op == 195) || (op == 204) || (op == 205) || (op == 233) || (op == 235)) {
		return []any{0}
	} else if (op == 201) {
		return []any{1, 48}
	} else if (op == 232) {
		return []any{3}
	} else if ((op == 246) || (op == 247) || (op == 254) || (op == 255)) {
		return xaDwlEffGrp(op, (alShr(m, 3) & 7), m, rex)
	} else {
		return []any{4}
	}
}

// Opcode at `i` (after prefixes and REX `rex`).
func xaDwlEffOp(s any, i any, end any, rex any) any {
	if (i >= end) {
		return []any{4}
	} else {
		op := alAt(s, i)
		m := func() any { if (alWrap((i + 1)) < end) { return alAt(s, alWrap((i + 1))) }; return 0 }()
		if (op == 15) {
			return xaDwlEff0f(s, alWrap((i + 1)), end, rex)
		} else if (op < 64) {
			return xaDwlEffAlu(op, m, rex)
		} else {
			return xaDwlEff1b(op, m, rex)
		}
	}
}

// Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
// destination is a vector register (or memory or flags).
func xaDwlEff0f(s any, i any, end any, rex any) any {
	if (i >= end) {
		return []any{4}
	} else {
		op := alAt(s, i)
		m := func() any { if (alWrap((i + 1)) < end) { return alAt(s, alWrap((i + 1))) }; return 0 }()
		reg := xaDwlReg(m, rex)
		if (op == 5) {
			return []any{1, 2051}
		} else if (op == 11) {
			return []any{0}
		} else if ((op == 31) || (op == 163) || ((op >= 128) && (op <= 143))) {
			return []any{1, 0}
		} else if (op == 49) {
			return []any{1, 5}
		} else if (op == 162) {
			return []any{1, 15}
		} else if (((op >= 64) && (op <= 79)) ||
			(op == 175) ||
			(op == 182) ||
			(op == 183) ||
			(op == 190) ||
			(op == 191) ||
			(op == 188) ||
			(op == 189) ||
			(op == 184) ||
			(op == 44) ||
			(op == 45) ||
			(op == 80) ||
			(op == 197) ||
			(op == 215)) {
			return []any{1, xaDwlBit(reg)}
		} else if (((op >= 144) && (op <= 159)) ||
			(op == 171) ||
			(op == 179) ||
			(op == 187) ||
			(op == 164) ||
			(op == 165) ||
			(op == 172) ||
			(op == 173) ||
			(op == 126)) {
			return xaDwlRmWrite(m, rex)
		} else if (op == 186) {
			if ((alShr(m, 3) & 7) == 4) {
				return []any{1, 0}
			} else {
				return xaDwlRmWrite(m, rex)
			}
		} else if ((op >= 200) && (op <= 207)) {
			return []any{1, xaDwlBit(xaDwlOpreg(op, rex))}
		} else if ((op == 16) ||
			(op == 17) ||
			(op == 40) ||
			(op == 41) ||
			(op == 46) ||
			(op == 47) ||
			((op >= 81) && (op <= 95)) ||
			(op == 110) ||
			(op == 194) ||
			(op == 198) ||
			(op == 214) ||
			(op == 127) ||
			(op == 111)) {
			return []any{1, 0}
		} else {
			return []any{4}
		}
	}
}

// AArch64 branch, exception and system register effects.
func xaDwlEffA64Br(w any) any {
	if ((w & 4227858432) == 335544320) {
		return []any{0}
	} else if ((w & 4227858432) == 2483027968) {
		return []any{3}
	} else if (((w & 4278190096) == 1409286144) ||
		((w & 2113929216) == 872415232) ||
		((w & 2113929216) == 905969664)) {
		return []any{1, 0}
	} else if ((w & 4294966303) == 3592355840) {
		return []any{0}
	} else if ((w & 4294966303) == 3594452992) {
		return []any{3}
	} else if ((w & 4294966303) == 3596550144) {
		return []any{0}
	} else if (((w & 4292870175) == 3558866944) || (alShr(w, 16) == 0)) {
		return []any{0}
	} else if ((((w & 4294967071) == 3573751839) && (w <= 3573751999)) ||
		((w & 4294967103) == 3573752863) ||
		(w == 3573752479) ||
		((w & 4294963231) == 3573755935)) {
		return []any{1, 0}
	} else if ((w & 4293918720) == 3576692736) {
		return xaDwlA64W1((w & 31))
	} else {
		return []any{4}
	}
}

// AArch64 data-processing immediate register effects.
func xaDwlEffA64Imm(w any) any {
	rd := (w & 31)
	rn := (alShr(w, 5) & 31)
	if (((w & 4294966272) == 2432696320) && (rd < 31) && (rn < 31)) {
		return []any{2, rd, rn}
	} else if (((w & 520093696) == 268435456) ||
		((w & 520093696) == 285212672) ||
		((w & 528482304) == 301989888) ||
		((w & 528482304) == 310378496) ||
		((w & 528482304) == 318767104) ||
		((w & 528482304) == 327155712)) {
		return xaDwlA64W1(rd)
	} else {
		return []any{4}
	}
}

// AArch64 data-processing register effects (GPR instructions).
func xaDwlEffA64Reg(w any) any {
	rd := (w & 31)
	rm := (alShr(w, 16) & 31)
	if ((w & 4292935648) == 2852127712) {
		if ((rd < 31) && (rm < 31)) {
			return []any{2, rd, rm}
		} else {
			return xaDwlA64W1(rd)
		}
	} else if ((w & 534773760) == 440401920) {
		return []any{1, 0}
	} else {
		return xaDwlA64W1(rd)
	}
}

// AArch64 load/store register effects (pairs, single-reg unscaled/scaled/reg-offset, literals).
func xaDwlEffA64Ldst(w any) any {
	rt := (w & 31)
	rn := (alShr(w, 5) & 31)
	rt2 := (alShr(w, 10) & 31)
	v := (!((w & 67108864) == 0))
	if ((w & 973078528) == 671088640) {
		load := (!((w & 4194304) == 0))
		idx := (alShr(w, 23) & 3)
		wb := ((idx == 1) || (idx == 3))
		m0 := func() any { if (alTruthy(load) && (!alTruthy(v))) { return (xaDwlA64Bit(rt) | xaDwlA64Bit(rt2)) }; return 0 }()
		return []any{1, func() any { if alTruthy(wb) { return (m0 | xaDwlA64Bit(rn)) }; return m0 }()}
	} else if (((w & 991952896) == 941621248) && (!((w & 3072) == 2048))) {
		return []any{4}
	} else if (((w & 989855744) == 939524096) || ((w & 989855744) == 956301312)) {
		opc := (alShr(w, 22) & 3)
		wb := ((w & 18875392) == 1024)
		m0 := func() any { if ((!alTruthy(v)) && (!(opc == 0))) { return xaDwlA64Bit(rt) }; return 0 }()
		return []any{1, func() any { if alTruthy(wb) { return (m0 | xaDwlA64Bit(rn)) }; return m0 }()}
	} else if ((w & 989855744) == 402653184) {
		if alTruthy(v) {
			return []any{1, 0}
		} else {
			return xaDwlA64W1(rt)
		}
	} else {
		return []any{4}
	}
}

// AArch64 scalar FP and Advanced SIMD register effects (vector-only ops write no GPR; FP/SIMD-to-GPR writes Rd).
func xaDwlEffA64Fp(w any) any {
	if (((w & 1595935744) == 505415680) ||
		((w & 1595964416) == 505430016) ||
		((w & 1593835520) == 520093696) ||
		((w & 1595935744) == 505416704) ||
		((w & 1595939840) == 505417728) ||
		((w & 1595948032) == 505421824)) {
		return []any{1, 0}
	} else if ((w & 520093696) == 234881024) {
		if (((w & 3219192832) == 234892288) || ((w & 3219192832) == 234896384)) {
			return xaDwlA64W1((w & 31))
		} else {
			return []any{1, 0}
		}
	} else {
		return xaDwlA64W1((w & 31))
	}
}

// General-register effect of one 32-bit AArch64 instruction word `w`.
func xaDwlEffectA64(w any) any {
	op0 := (alShr(w, 25) & 15)
	if ((op0 & 14) == 10) {
		return xaDwlEffA64Br(w)
	} else if ((op0 & 14) == 8) {
		return xaDwlEffA64Imm(w)
	} else if ((op0 & 5) == 4) {
		return xaDwlEffA64Ldst(w)
	} else if ((op0 & 7) == 5) {
		return xaDwlEffA64Reg(w)
	} else if ((op0 & 7) == 7) {
		return xaDwlEffA64Fp(w)
	} else {
		if (alShr(w, 16) == 0) {
			return []any{0}
		} else {
			return []any{4}
		}
	}
}

// Initial states of `n` parameters: parameter k in the k-th ABI argument register (k < 6 on x86-64, k < 8 on AArch64).
func xaDwlInit(k any, n any, acc any, a64 any) any {
	if (k >= n) {
		return reverse(acc)
	} else {
		r := func() any {
			if alTruthy(a64) {
				if (k < 8) {
					return k
				} else {
					return -1
				}
			} else if (k < 6) {
				return nth(k, []any{7, 6, 2, 1, 8, 9})
			} else {
				return -1
			}
		}()
		return xaDwlInit(
			alWrap((k + 1)),
			n,
			alCons([]any{func() any { if (r < 0) { return 0 }; return xaDwlBit(r) }(), r, 0, nil}, acc),
			a64,
		)
	}
}

// Lowest register of a non-zero mask.
func xaDwlLow(mask any, r any) any {
	if ((mask & xaDwlBit(r)) == 0) {
		return xaDwlLow(mask, alWrap((r + 1)))
	} else {
		return r
	}
}

// One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
// range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
// address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
// (after a call, a callee-saved one) takes over from the same point.
func xaDwlStep(p any, eff any, i any, nxt any, a64 any) any {
	mask := alAt(p, 0)
	k := alHead(eff)
	m2 := func() any {
		if (k == 1) {
			return (mask & xaDwlNot(alHead(alTail(eff)), a64))
		} else if (k == 2) {
			if ((mask & xaDwlBit(nth(2, eff))) == 0) {
				return (mask & xaDwlNot(xaDwlBit(alHead(alTail(eff))), a64))
			} else {
				return ((mask & xaDwlNot(xaDwlBit(alHead(alTail(eff))), a64)) | xaDwlBit(alHead(alTail(eff))))
			}
		} else if (k == 3) {
			return (mask & xaDwlNot(
				func() any { if alTruthy(a64) { return xaDwlCallMaskA64() }; return xaDwlCallMask() }(),
				a64,
			))
		} else if (k == 4) {
			return 0
		} else {
			return mask
		}
	}()
	prim := alAt(p, 1)
	cut := func() any { if (k == 3) { return i }; return nxt }()
	if ((prim >= 0) && (!((m2 & xaDwlBit(prim)) == 0))) {
		return []any{m2, prim, alAt(p, 2), alAt(p, 3)}
	} else {
		return []any{
			m2,
			func() any { if (m2 == 0) { return -1 }; return xaDwlLow(m2, 0) }(),
			cut,
			func() any { if ((prim >= 0) && (alAt(p, 2) < cut)) { return alCons([]any{alAt(p, 2), cut, prim}, alAt(p, 3)) }; return alAt(p, 3) }(),
		}
	}
}

// Complement of `x` within the target's general-purpose register bits (16 on x86-64, 31 on AArch64).
func xaDwlNot(x any, a64 any) any {
	all := func() any { if alTruthy(a64) { return 2147483647 }; return 65535 }()
	return ((x ^ all) & all)
}

// States of all parameters after effect `eff` of the instruction `[i, nxt)`.
func xaDwlStepAll(ps any, eff any, i any, nxt any, acc any, a64 any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaDwlStepAll(alTail(ps), eff, i, nxt, alCons(xaDwlStep(alHead(ps), eff, i, nxt, a64), acc), a64)
	}
}

// Ranges of all parameters, closing every open range at `e`; each list ascending.
func xaDwlClose(ps any, e any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		rs := func() any { if ((alAt(p, 1) >= 0) && (alAt(p, 2) < e)) { return alCons([]any{alAt(p, 2), e, alAt(p, 1)}, alAt(p, 3)) }; return alAt(p, 3) }()
		return xaDwlClose(alTail(ps), e, alCons(reverse(rs), acc))
	}
}

// True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
// that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
func xaDwlCallStubP(s any, off any, fnlen any, nxt any, pk any, tcnt any, a64 any) any {
	if ((xaDwcPkKind(pk) == 10) && alEqual(alGet(tcnt, nxt), 1)) {
		ctgt := alWrap((nxt + xaDwcPkArg(pk)))
		if ((ctgt >= 0) && (ctgt < fnlen) && alEqual(alGet(tcnt, ctgt), 1)) {
			pk1 := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + ctgt)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + ctgt)), alWrap((off + fnlen))) }()
			if ((!(pk1 == 0)) && (xaDwcPkKind(pk1) == 18)) {
				c2 := alWrap((ctgt + xaDwcPkLen(pk1)))
				pk2 := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + c2)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + c2)), alWrap((off + fnlen))) }()
				return ((!(pk2 == 0)) &&
					(xaDwcPkKind(pk2) == 9) &&
					(alWrap((alWrap((c2 + xaDwcPkLen(pk2))) + xaDwcPkArg(pk2))) == nxt))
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

// True when an AArch64 conditional branch `pk` at `[i, nxt)` is a widened external branch `(b.cond i+8; b external)`
// whose resume offset `i+8` has no other internal predecessor (`tcnt[i+8] == 1`), as emitted by the stack guard.
func xaDwlA64FarTrapP(s any, off any, fnlen any, nxt any, pk any, tcnt any, a64 any) any {
	if (alTruthy(a64) &&
		(xaDwcPkKind(pk) == 10) &&
		(xaDwcPkArg(pk) == 4) &&
		(alWrap((nxt + 4)) < fnlen) &&
		alEqual(alGet(tcnt, alWrap((nxt + 4))), 1)) {
		pk1 := xaDwaDecode(s, alWrap((off + nxt)), alWrap((off + fnlen)))
		return alAnd(
			(!(pk1 == 0)),
			func() any {
				return alOr(
					(xaDwcPkKind(pk1) == 12),
					func() any {
						return alAnd(
							(xaDwcPkKind(pk1) == 9),
							func() any {
								return func() any {
									tg := alWrap((alWrap((nxt + 4)) + xaDwcPkArg(pk1)))
									return ((tg < 0) || (tg >= fnlen))
								}()
							},
						)
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
// `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub or AArch64
// widened external trap branch.
func xaDwlWalk(s any, off any, fnlen any, i any, tcnt any, skipP any, ps any, a64 any) any {
	if ((i >= fnlen) || ((!alTruthy(skipP)) && (i > 0) && alHas(tcnt, i))) {
		return xaDwlClose(ps, i, nil)
	} else {
		pk := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + i)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + i)), alWrap((off + fnlen))) }()
		if (pk == 0) {
			return xaDwlClose(ps, i, nil)
		} else {
			nxt := alWrap((i + xaDwcPkLen(pk)))
			farP := xaDwlA64FarTrapP(s, off, fnlen, nxt, pk, tcnt, a64)
			if alTruthy(farP) {
				return xaDwlWalk(s, off, fnlen, alWrap((nxt + 4)), tcnt, true, ps, a64)
			} else {
				stubP := xaDwlCallStubP(s, off, fnlen, nxt, pk, tcnt, a64)
				eff := func() any {
					if alTruthy(stubP) {
						return []any{3}
					} else if alTruthy(a64) {
						return xaDwlEffectA64(xaDwaWord(s, alWrap((off + i))))
					} else {
						return xaDwlEffect(s, alWrap((off + i)), alWrap((off + nxt)))
					}
				}()
				ps2 := xaDwlStepAll(ps, eff, i, nxt, nil, a64)
				if (alHead(eff) == 0) {
					return xaDwlClose(ps2, nxt, nil)
				} else {
					return xaDwlWalk(s, off, fnlen, nxt, tcnt, stubP, ps2, a64)
				}
			}
		}
	}
}

// Count occurrences of each internal branch target offset in `xs`.
func xaDwlTargetCounts(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		k := alHead(xs)
		c := alGet(m, k)
		return xaDwlTargetCounts(
			alTail(xs),
			alPut(m, k, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
// function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
func xaDwlFnLocs(s any, off any, fnlen any, n any, a64 any) any {
	dec := xaDwcFnDecode(s, off, alWrap((off + fnlen)), off, nil, a64)
	if (!alTruthy(alHead(dec))) {
		return nil
	} else {
		return xaDwlWalk(
			s,
			off,
			fnlen,
			0,
			xaDwlTargetCounts(xaDwcFnTargets(reverse(alTail(dec)), fnlen, nil, a64), map[any]any{}),
			nil,
			xaDwlInit(0, n, nil, a64),
			a64,
		)
	}
}

// DWARF register number of hardware register `r`: on AArch64 x0..x30 map directly to 0..30; on x86-64
// rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15.
func xaDwlDwreg(r any, a64 any) any {
	if alTruthy(a64) {
		return r
	} else if (r >= 8) {
		return r
	} else {
		return nth(r, []any{0, 2, 1, 3, 7, 6, 4, 5})
	}
}

// True when DWARF type key `ty` names a tagged heap struct/ADT pointer (`struct:*` or `data:*`).
func xaDwlPtrTypeP(ty any) any {
	return alAnd(
		stringp(ty),
		func() any {
			return alOr(xaDwPrefixP(ty, "struct:"), func() any { return xaDwPrefixP(ty, "data:") })
		},
	)
}

// Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
// (low three bits clear), as a computed value.
func xaDwlExpr(r any, a64 any) any {
	return xaDwcBytes(reverse([]any{alWrap((112 + xaDwlDwreg(r, a64))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159}))
}

// Location expression of a tagged heap pointer in register `r`: clears the 3-bit low heap tag (`word & ~7`)
// before `DW_OP_stack_value` so `DW_TAG_pointer_type` dereferences (`p *p`) read the real heap object.
func xaDwlExprPtr(r any, a64 any) any {
	return xaDwcBytes(reverse([]any{alWrap((112 + xaDwlDwreg(r, a64))), 0, 55, 32, 26, 159}))
}

// Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
func xaDwlLoclist(rs any, base any, acc any, a64 any, ptrP any) any {
	if (rs == nil) {
		return xaDwJoin(reverse(alCons(xaDwJoin([]any{xaDwU64(0), xaDwU64(0)}), acc)))
	} else {
		r := alHead(rs)
		e := func() any { if alTruthy(ptrP) { return xaDwlExprPtr(nth(2, r), a64) }; return xaDwlExpr(nth(2, r), a64) }()
		return xaDwlLoclist(
			alTail(rs),
			base,
			alCons(xaDwJoin(
				[]any{
					xaDwU64(alWrap((base + nth(0, r)))),
					xaDwU64(alWrap((base + nth(1, r)))),
					xaDwU16(alLen(e)),
					e,
				},
			), acc),
			a64,
			ptrP,
		)
	}
}

// Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
// strings, `pos` bytes so far); returns `(entries pos . loc)`.
func xaDwlFnParams(names any, ranges any, base any, pos any, loc any, acc any, a64 any) any {
	if (names == nil) {
		return alCons(reverse(acc), alCons(pos, loc))
	} else {
		rs := func() any { if pairp(ranges) { return alHead(ranges) }; return nil }()
		if (rs == nil) {
			return xaDwlFnParams(
				alTail(names),
				func() any { if pairp(ranges) { return alTail(ranges) }; return nil }(),
				base,
				pos,
				loc,
				alCons(alCons(alHead(names), nil), acc),
				a64,
			)
		} else {
			ll := xaDwlLoclist(rs, base, nil, a64, nil)
			return xaDwlFnParams(
				alTail(names),
				alTail(ranges),
				base,
				alWrap((pos + alLen(ll))),
				alCons(ll, loc),
				alCons(alCons(alHead(names), pos), acc),
				a64,
			)
		}
	}
}

// Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
// and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
func xaDwlCuParams(fs any, funs any, ftypes any, img any, vb any, m any, pos any, loc any, a64 any) any {
	if (fs == nil) {
		return alCons(m, xaDwJoin(reverse(loc)))
	} else {
		f := alHead(fs)
		names := func() any { if (alTruthy(alAt(f, 3)) && (alAt(f, 6) == 0) && (!(alTruthy(xaDwlF64FnP(alAt(f, 2), ftypes))))) { return xaDwlParams(xaSbGetVal(alAt(f, 2), funs)) }; return nil }()
		if (names == nil) {
			return xaDwlCuParams(alTail(fs), funs, ftypes, img, vb, m, pos, loc, a64)
		} else {
			rngs := xaDwlFnLocs(
				img,
				alWrap((alAt(f, 0) - vb)),
				alWrap((alAt(f, 1) - alAt(f, 0))),
				alLen(names),
				a64,
			)
			r := xaDwlFnParams(names, rngs, alAt(f, 0), pos, loc, nil, a64)
			return xaDwlCuParams(
				alTail(fs),
				funs,
				ftypes,
				img,
				vb,
				alPut(m, alAt(f, 0), alHead(r)),
				alHead(alTail(r)),
				alTail(alTail(r)),
				a64,
			)
		}
	}
}

// DWARF 4 location expression bytes for local variable type `vty` (`"val"`, `"i64"`, `"f64"`, `"b1"`, or
// `"struct:*"`/`"data:*"`) at resolved location `xloc` (`(gpr . r)`, `(xmm . r)`, `(fpr . r)`, or `(mem . fp-off)`).
func xaDwlLocalExpr(vty any, xloc any, a64 any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	ptrP := xaDwlPtrTypeP(vty)
	if alEq(tag, alSym("gpr")) {
		if alTruthy(ptrP) {
			return xaDwlExprPtr(val, a64)
		} else if alEqual(vty, "val") {
			return xaDwlExpr(val, a64)
		} else {
			return xaDwU8(alWrap((80 + xaDwlDwreg(val, a64))))
		}
	} else if (alEq(tag, alSym("xmm")) || alEq(tag, alSym("fpr"))) {
		dwr := func() any { if alTruthy(a64) { return alWrap((64 + val)) }; return alWrap((17 + val)) }()
		if (dwr < 32) {
			return xaDwU8(alWrap((80 + dwr)))
		} else {
			return alCat(xaDwU8(144), xaDwUleb(dwr))
		}
	} else if alEq(tag, alSym("mem")) {
		fb := alCat(xaDwU8(145), xaDwSleb(alWrap((val - 16))))
		if alTruthy(ptrP) {
			return alCat(fb, xaDwcBytes(reverse([]any{6, 55, 32, 26, 159})))
		} else if alEqual(vty, "val") {
			return alCat(fb, xaDwcBytes(reverse([]any{6, 18, 55, 26, 40, 2, 0, 51, 38, 159})))
		} else {
			return fb
		}
	} else {
		return ""
	}
}

// Sign-extend an 8-bit unsigned byte `b`.
func xaDwlS8(b any) any {
	if (b >= 128) {
		return alWrap((b - 256))
	} else {
		return b
	}
}

// Read a signed 32-bit little-endian integer at byte offset `i` of `s`.
func xaDwlS32(s any, i any) any {
	u := (alAt(s, i) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | (alWrap(alShl(alAt(s, alWrap((i + 2))), 16)) | alWrap(alShl(alAt(s, alWrap((i + 3))), 24)))))
	if (u >= 2147483648) {
		return alWrap((u - 4294967296))
	} else {
		return u
	}
}

// Skip x86-64 legacy prefixes and optional REX byte: returns `#(op-idx rex has-f2f3)`.
func xaDwlX64Pfx(s any, i any, end any, f2f3 any) any {
	if (i >= end) {
		return []any{i, 0, f2f3}
	} else {
		b := alAt(s, i)
		if alTruthy(xaDwcLegacyPfxP(b)) {
			return xaDwlX64Pfx(
				s,
				alWrap((i + 1)),
				end,
				alOr(f2f3, func() any { return ((b == 242) || (b == 243)) }),
			)
		} else if ((b >= 64) && (b <= 79)) {
			return []any{alWrap((i + 1)), b, f2f3}
		} else {
			return []any{i, 0, f2f3}
		}
	}
}

// True when x86-64 instruction `[i, end)` of `s` may store to frame slot `[rbp + val, rbp + val + 8)`.
// When `def-p` is nil (clobber check), unknown/VEX/indexed stores fail closed as t; when `def-p` is t
// (defining-store check), only proven overlapping stores to `[rbp + disp]` return t.
func xaDwlX64FpStoreP(s any, i any, end any, val any, defP any) any {
	pf := xaDwlX64Pfx(s, i, end, nil)
	oi := alAt(pf, 0)
	rex := alAt(pf, 1)
	f2f3 := alAt(pf, 2)
	if (oi >= end) {
		return nil
	} else {
		op := alAt(s, oi)
		if ((op == 196) || (op == 197)) {
			return (!alTruthy(defP))
		} else if (op == 15) {
			if (alWrap((oi + 2)) >= end) {
				return nil
			} else {
				op2 := alAt(s, alWrap((oi + 1)))
				mi := alWrap((oi + 2))
				m := alAt(s, mi)
				if ((op2 == 56) || (op2 == 58)) {
					return (!alTruthy(defP))
				} else {
					isW := ((op2 == 17) ||
						(op2 == 19) ||
						(op2 == 23) ||
						(op2 == 41) ||
						(op2 == 43) ||
						(op2 == 126) ||
						(op2 == 127) ||
						(op2 == 214) ||
						(op2 == 231) ||
						(op2 == 171) ||
						(op2 == 179) ||
						(op2 == 187) ||
						(op2 == 186) ||
						(op2 == 164) ||
						(op2 == 165) ||
						(op2 == 172) ||
						(op2 == 173) ||
						(op2 == 176) ||
						(op2 == 177) ||
						(op2 == 192) ||
						(op2 == 193) ||
						(op2 == 199) ||
						((op2 >= 144) && (op2 <= 159)))
					sz := func() any {
						if ((op2 == 41) ||
							(op2 == 43) ||
							(op2 == 127) ||
							(op2 == 231) ||
							((op2 == 17) && (!alTruthy(f2f3)))) {
							return 16
						} else {
							return 8
						}
					}()
					if alTruthy(isW) {
						return xaDwlX64RbpHitP(s, mi, end, m, rex, val, sz, defP)
					} else {
						return nil
					}
				}
			}
		} else {
			if (alWrap((oi + 1)) >= end) {
				return nil
			} else {
				mi := alWrap((oi + 1))
				m := alAt(s, mi)
				g := (alShr(m, 3) & 7)
				isW := (((op < 56) && ((op & 7) < 2)) ||
					((op >= 128) && (op <= 131) && (!(g == 7))) ||
					(op == 134) ||
					(op == 135) ||
					(op == 136) ||
					(op == 137) ||
					((op == 143) && (g == 0)) ||
					(op == 192) ||
					(op == 193) ||
					(op == 198) ||
					(op == 199) ||
					((op >= 208) && (op <= 211)) ||
					(((op == 246) || (op == 247)) && ((g == 2) || (g == 3))) ||
					(((op == 254) || (op == 255)) && (g < 2)))
				if alTruthy(isW) {
					return xaDwlX64RbpHitP(s, mi, end, m, rex, val, 8, defP)
				} else {
					return nil
				}
			}
		}
	}
}

// True when ModRM `m` at `mi` targets `[rbp + disp]` overlapping `[rbp + val, rbp + val + 8)` with store width `sz`.
func xaDwlX64RbpHitP(s any, mi any, end any, m any, rex any, val any, sz any, defP any) any {
	md := alShr(m, 6)
	rm := (m & 7)
	if (!((rex & 1) == 0)) {
		return nil
	} else if (rm == 5) {
		if ((md == 1) && (alWrap((mi + 1)) < end)) {
			d := xaDwlS8(alAt(s, alWrap((mi + 1))))
			return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
		} else if ((md == 2) && (alWrap((mi + 4)) < end)) {
			d := xaDwlS32(s, alWrap((mi + 1)))
			return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
		} else {
			return nil
		}
	} else if ((rm == 4) && ((md == 1) || (md == 2)) && (alWrap((mi + 1)) < end)) {
		sib := alAt(s, alWrap((mi + 1)))
		if (!((sib & 7) == 5)) {
			return nil
		} else if (!(((rex & 2) == 0) && ((alShr(sib, 3) & 7) == 4))) {
			return (!alTruthy(defP))
		} else if ((md == 1) && (alWrap((mi + 2)) < end)) {
			d := xaDwlS8(alAt(s, alWrap((mi + 2))))
			return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
		} else if ((md == 2) && (alWrap((mi + 5)) < end)) {
			d := xaDwlS32(s, alWrap((mi + 2)))
			return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when 32-bit AArch64 instruction `w` may store to frame slot `[x29 + val, x29 + val + 8)`.
// Tracks `x16`/`x17` relative to `x29` via `x16o`/`x17o`; fails closed as `(not def-p)` on untracked base or writeback.
func xaDwlA64FpStoreP(w any, val any, x16o any, x17o any, defP any) any {
	op0 := (alShr(w, 25) & 15)
	if (!((op0 & 5) == 4)) {
		return nil
	} else {
		rn := (alShr(w, 5) & 31)
		v := (!((w & 67108864) == 0))
		hasB := ((rn == 29) || (rn == 16) || (rn == 17))
		boff := func() any {
			if (rn == 29) {
				return 0
			} else if (rn == 16) {
				return x16o
			} else if (rn == 17) {
				return x17o
			} else {
				return nil
			}
		}()
		if (!alTruthy(hasB)) {
			return nil
		} else if ((w & 973078528) == 671088640) {
			if (!((w & 4194304) == 0)) {
				return nil
			} else if (boff == nil) {
				return (!alTruthy(defP))
			} else {
				imm7 := (alShr(w, 15) & 127)
				si7 := func() any { if (imm7 >= 64) { return alWrap((imm7 - 128)) }; return imm7 }()
				opc := (alShr(w, 30) & 3)
				sc := func() any {
					if alTruthy(v) {
						return alWrap(alShl(4, opc))
					} else if (opc == 2) {
						return 8
					} else {
						return 4
					}
				}()
				d := alWrap((boff + alWrap((si7 * sc))))
				return ((d < alWrap((val + 8))) && (alWrap((d + alWrap((2 * sc)))) > val))
			}
		} else if ((w & 989855744) == 939524096) {
			opc := (alShr(w, 22) & 3)
			if (!((opc == 0) || (alTruthy(v) && (opc == 2)))) {
				return nil
			} else if ((boff == nil) || (!((w & 3072) == 0))) {
				return (!alTruthy(defP))
			} else {
				imm9 := (alShr(w, 12) & 511)
				d := alWrap((boff + func() any { if (imm9 >= 256) { return alWrap((imm9 - 512)) }; return imm9 }()))
				sz := func() any { if (alTruthy(v) && (opc == 2)) { return 16 }; return alWrap(alShl(1, (alShr(w, 30) & 3))) }()
				return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
			}
		} else if ((w & 989855744) == 956301312) {
			opc := (alShr(w, 22) & 3)
			if (!((opc == 0) || (alTruthy(v) && (opc == 2)))) {
				return nil
			} else if (boff == nil) {
				return (!alTruthy(defP))
			} else {
				imm12 := (alShr(w, 10) & 4095)
				sz := func() any { if (alTruthy(v) && (opc == 2)) { return 16 }; return alWrap(alShl(1, (alShr(w, 30) & 3))) }()
				d := alWrap((boff + alWrap((imm12 * sz))))
				return ((d < alWrap((val + 8))) && (alWrap((d + sz)) > val))
			}
		} else {
			return nil
		}
	}
}

// Update tracked `(x16-off . x17-off)` offsets relative to `x29` after 32-bit AArch64 instruction `w` with `eff`.
func xaDwlA64TrackX1617(w any, eff any, x16o any, x17o any) any {
	k := alHead(eff)
	wm := func() any {
		if (k == 1) {
			return alHead(alTail(eff))
		} else if (k == 2) {
			return xaDwlA64Bit(alHead(alTail(eff)))
		} else {
			return -1
		}
	}()
	n16 := func() any { if ((wm < 0) || (!((wm & 65536) == 0))) { return nil }; return x16o }()
	n17 := func() any { if ((wm < 0) || (!((wm & 131072) == 0))) { return nil }; return x17o }()
	hi9 := (w & 4286578688)
	isAdd := (hi9 == 2432696320)
	isSub := (hi9 == 3506438144)
	if (!(alTruthy(isAdd) || alTruthy(isSub))) {
		return alCons(n16, n17)
	} else {
		rd := (w & 31)
		rn := (alShr(w, 5) & 31)
		if (!((rd == 16) || (rd == 17))) {
			return alCons(n16, n17)
		} else {
			base := func() any {
				if (rn == 29) {
					return 0
				} else if (rn == 16) {
					return x16o
				} else if (rn == 17) {
					return x17o
				} else {
					return nil
				}
			}()
			imm12 := (alShr(w, 10) & 4095)
			sh := (alShr(w, 22) & 1)
			mag := func() any { if (sh == 1) { return alWrap(alShl(imm12, 12)) }; return imm12 }()
			nv := func() any {
				if (base == nil) {
					return nil
				} else if alTruthy(isAdd) {
					return alWrap((base + mag))
				} else {
					return alWrap((base - mag))
				}
			}()
			if (rd == 16) {
				return alCons(nv, n17)
			} else {
				return alCons(n16, nv)
			}
		}
	}
}

// Bitmask of XMM registers written by x86-64 instruction `[i, end)` of `s`, or -1 when unknown/VEX.
func xaDwlFpWriteMaskX64(s any, i any, end any) any {
	pf := xaDwlX64Pfx(s, i, end, nil)
	oi := alAt(pf, 0)
	rex := alAt(pf, 1)
	f2f3 := alAt(pf, 2)
	if (oi >= end) {
		return 0
	} else {
		op := alAt(s, oi)
		if ((op == 196) || (op == 197)) {
			return -1
		} else if (!(op == 15)) {
			return 0
		} else if (alWrap((oi + 2)) >= end) {
			return 0
		} else {
			op2 := alAt(s, alWrap((oi + 1)))
			m := alAt(s, alWrap((oi + 2)))
			reg := xaDwlReg(m, rex)
			mod3 := (alShr(m, 6) == 3)
			if ((op2 == 16) ||
				((op2 >= 18) && (op2 <= 22)) ||
				(op2 == 40) ||
				(op2 == 42) ||
				((op2 >= 81) && (op2 <= 95)) ||
				(op2 == 110) ||
				(op2 == 111) ||
				((op2 == 126) && alTruthy(f2f3)) ||
				(op2 == 194) ||
				(op2 == 198) ||
				((op2 >= 208) && (op2 <= 213)) ||
				((op2 >= 216) && (op2 <= 255))) {
				return xaDwlBit(reg)
			} else if ((op2 == 17) || (op2 == 41) || (op2 == 127) || (op2 == 214)) {
				if alTruthy(mod3) {
					return xaDwlBit(xaDwlRm(m, rex))
				} else {
					return 0
				}
			} else if (op2 == 126) {
				return 0
			} else if ((op2 == 46) ||
				(op2 == 47) ||
				(op2 == 44) ||
				(op2 == 45) ||
				(op2 == 80) ||
				(op2 == 197) ||
				(op2 == 215) ||
				(op2 == 5) ||
				(op2 == 11) ||
				(op2 == 31) ||
				(op2 == 49) ||
				(op2 == 162) ||
				(op2 == 163) ||
				((op2 >= 64) && (op2 <= 79)) ||
				((op2 >= 128) && (op2 <= 159)) ||
				(op2 == 164) ||
				(op2 == 165) ||
				(op2 == 171) ||
				(op2 == 172) ||
				(op2 == 173) ||
				(op2 == 175) ||
				(op2 == 179) ||
				(op2 == 182) ||
				(op2 == 183) ||
				(op2 == 184) ||
				(op2 == 186) ||
				(op2 == 187) ||
				(op2 == 188) ||
				(op2 == 189) ||
				(op2 == 190) ||
				(op2 == 191) ||
				((op2 >= 200) && (op2 <= 207))) {
				return 0
			} else {
				return -1
			}
		}
	}
}

// Bitmask of AArch64 FP/SIMD registers `v0..v31` written by 32-bit instruction `w`, or -1 when unknown.
func xaDwlFpWriteMaskA64(w any) any {
	op0 := (alShr(w, 25) & 15)
	if ((op0 & 7) == 7) {
		if (((w & 4280351751) == 505421824) || ((w & 4280290304) == 505414656)) {
			return 0
		} else {
			return alWrap(alShl(1, (w & 31)))
		}
	} else if ((op0 & 5) == 4) {
		if ((w & 67108864) == 0) {
			return 0
		} else {
			rt := (w & 31)
			rt2 := (alShr(w, 10) & 31)
			if ((w & 973078528) == 671088640) {
				if (!((w & 4194304) == 0)) {
					return (alWrap(alShl(1, rt)) | alWrap(alShl(1, rt2)))
				} else {
					return 0
				}
			} else if (((w & 989855744) == 939524096) || ((w & 989855744) == 956301312)) {
				opc := (alShr(w, 22) & 3)
				if ((opc == 0) || (opc == 2)) {
					return 0
				} else {
					return alWrap(alShl(1, rt))
				}
			} else if ((w & 989855744) == 402653184) {
				return alWrap(alShl(1, rt))
			} else {
				return -1
			}
		}
	} else {
		return 0
	}
}

// Map each instruction's end offset `nxt` to its start offset `rel` across `[off, off + fnlen)`.
func xaDwlPrevMap(s any, off any, fnlen any, rel any, m any, a64 any) any {
	if (rel >= fnlen) {
		return m
	} else {
		pk := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + rel)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + rel)), alWrap((off + fnlen))) }()
		if (pk == 0) {
			return m
		} else {
			nxt := alWrap((rel + xaDwcPkLen(pk)))
			return xaDwlPrevMap(s, off, fnlen, nxt, alPut(m, nxt, rel), a64)
		}
	}
}

// True when the single machine instruction `[i, end)` of `s` writes the register in `xloc` (`gpr`/`xmm`/`fpr`),
// or unconditionally true for `mem` locations.
func xaDwlInstWritesLocP(s any, i any, end any, xloc any, a64 any) any {
	tag := alHead(xloc)
	if alEq(tag, alSym("mem")) {
		return true
	} else if alEq(tag, alSym("gpr")) {
		r := alTail(xloc)
		bit := func() any { if alTruthy(a64) { return xaDwlA64Bit(r) }; return xaDwlBit(r) }()
		eff := func() any { if alTruthy(a64) { return xaDwlEffectA64(xaDwaWord(s, i)) }; return xaDwlEffect(s, i, end) }()
		k := alHead(eff)
		if (k == 1) {
			return (!((alHead(alTail(eff)) & bit) == 0))
		} else if (k == 2) {
			return (alHead(alTail(eff)) == r)
		} else if (k == 3) {
			return alOr(
				(r == 0),
				func() any {
					return func() any { if alTruthy(a64) { return (r == 1) }; return (r == 2) }()
				},
			)
		} else {
			return nil
		}
	} else {
		r := alTail(xloc)
		w := func() any { if alTruthy(a64) { return xaDwaWord(s, i) }; return 0 }()
		eff := func() any { if alTruthy(a64) { return xaDwlEffectA64(w) }; return xaDwlEffect(s, i, end) }()
		fpm := func() any { if alTruthy(a64) { return xaDwlFpWriteMaskA64(w) }; return xaDwlFpWriteMaskX64(s, i, end) }()
		if (alHead(eff) == 3) {
			return (r == 0)
		} else if (fpm < 0) {
			return nil
		} else {
			return (!((fpm & alWrap(alShl(1, r))) == 0))
		}
	}
}

// Collect sorted addresses of jump-table landing labels (`xjta_`/`xjtd_`/`xjtb_`) in `tbl` within `[lo, hi)`.
func xaDwlJtAddrs(lbls any, tbl any, lo any, hi any, acc any) any {
	if (lbls == nil) {
		return xaDwcIsort(acc)
	} else {
		l := alHead(lbls)
		if (stringp(l) &&
			(alTruthy(xaDwPrefixP(l, "xjta_")) ||
				alTruthy(xaDwPrefixP(l, "xjtd_")) ||
				alTruthy(xaDwPrefixP(l, "xjtb_")))) {
			a := xaDwLblAddr(alGet(tbl, l))
			return xaDwlJtAddrs(
				alTail(lbls),
				tbl,
				lo,
				hi,
				func() any { if (numberp(a) && (a >= lo) && (a < hi)) { return alCons(a, acc) }; return acc }(),
			)
		} else {
			return xaDwlJtAddrs(alTail(lbls), tbl, lo, hi, acc)
		}
	}
}

// Mark any jump-table landing addresses in `jts` falling within `[flo, fhi)` as internal branch targets in `tcnt`.
func xaDwlAddJtTargets(jts any, flo any, fhi any, tcnt any) any {
	if ((jts == nil) || (alHead(jts) >= fhi)) {
		return tcnt
	} else if (alHead(jts) < flo) {
		return xaDwlAddJtTargets(alTail(jts), flo, fhi, tcnt)
	} else {
		rel := alWrap((alHead(jts) - flo))
		return xaDwlAddJtTargets(
			alTail(jts),
			flo,
			fhi,
			alPut(tcnt, rel, alWrap((func() any { if alHas(tcnt, rel) { return alGet(tcnt, rel) }; return 0 }() + 1))),
		)
	}
}

// Collect offsets immediately following no-fall-through instructions in decoded list `decs` of `[off, off+fnlen)`.
func xaDwlNofallSet(s any, off any, decs any, m any, a64 any) any {
	if (decs == nil) {
		return m
	} else {
		d := alHead(decs)
		rel := alHead(d)
		pk := alTail(d)
		nxt := alWrap((rel + xaDwcPkLen(pk)))
		eff := func() any { if alTruthy(a64) { return xaDwlEffectA64(xaDwaWord(s, alWrap((off + rel)))) }; return xaDwlEffect(s, alWrap((off + rel)), alWrap((off + nxt))) }()
		return xaDwlNofallSet(
			s,
			off,
			alTail(decs),
			func() any { if (alHead(eff) == 0) { return alPut(m, nxt, true) }; return m }(),
			a64,
		)
	}
}

// True when decoded instruction `pk` tears down or modifies the frame pointer (`rbp`/`x29`).
func xaDwlFrameTeardownP(pk any, a64 any) any {
	kind := xaDwcPkKind(pk)
	if alTruthy(a64) {
		return ((kind == 5) || (kind == 6) || (kind == 14) || (kind == 15) || (kind == 20))
	} else {
		return ((kind == 5) ||
			(kind == 6) ||
			(kind == 7) ||
			(kind == 14) ||
			(kind == 15) ||
			(kind == 17) ||
			((kind == 2) && (xaDwcPkArg(pk) == 5)))
	}
}

// Walk final machine code `[off + i, off + fnlen)` to find the sound end offset of a local variable at `xloc`,
// stopping at overwrites (GPR/FPR/frame-slot), calls, frame teardown, unknown ops, terminators, and branch targets.
func xaDwlLocalEndOff(s any, off any, fnlen any, i any, startOff any, tcnt any, xloc any, x16o any, x17o any, a64 any) any {
	if ((i >= fnlen) || ((i > startOff) && mapp(tcnt) && alHas(tcnt, i))) {
		return i
	} else {
		pk := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + i)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + i)), alWrap((off + fnlen))) }()
		if (pk == 0) {
			return i
		} else {
			nxt := alWrap((i + xaDwcPkLen(pk)))
			tag := alHead(xloc)
			w := func() any { if alTruthy(a64) { return xaDwaWord(s, alWrap((off + i))) }; return 0 }()
			eff := func() any { if alTruthy(a64) { return xaDwlEffectA64(w) }; return xaDwlEffect(s, alWrap((off + i)), alWrap((off + nxt))) }()
			k := alHead(eff)
			if alEq(tag, alSym("mem")) {
				td := xaDwlFrameTeardownP(pk, a64)
				if (alTruthy(td) || (k == 4)) {
					return i
				} else if (k == 0) {
					return nxt
				} else if alTruthy(func() any { if alTruthy(a64) { return xaDwlA64FpStoreP(w, alTail(xloc), x16o, x17o, nil) }; return xaDwlX64FpStoreP(s, alWrap((off + i)), alWrap((off + nxt)), alTail(xloc), nil) }()) {
					return i
				} else {
					nx := func() any { if alTruthy(a64) { return xaDwlA64TrackX1617(w, eff, x16o, x17o) }; return nil }()
					return xaDwlLocalEndOff(
						s,
						off,
						fnlen,
						nxt,
						startOff,
						tcnt,
						xloc,
						func() any { if alTruthy(a64) { return alHead(nx) }; return nil }(),
						func() any { if alTruthy(a64) { return alTail(nx) }; return nil }(),
						a64,
					)
				}
			} else if (k == 4) {
				return i
			} else if (k == 0) {
				return nxt
			} else if alEq(tag, alSym("gpr")) {
				r := alTail(xloc)
				bit := func() any { if alTruthy(a64) { return xaDwlA64Bit(r) }; return xaDwlBit(r) }()
				cs := xaDwsCsGprP(r, a64)
				if ((k == 3) && (!alTruthy(cs))) {
					return i
				} else if ((k == 1) && (!((alHead(alTail(eff)) & bit) == 0))) {
					return i
				} else if ((k == 2) && (alHead(alTail(eff)) == r)) {
					return i
				} else {
					return xaDwlLocalEndOff(s, off, fnlen, nxt, startOff, tcnt, xloc, x16o, x17o, a64)
				}
			} else {
				r := alTail(xloc)
				csFp := alAnd(a64, func() any { return ((r >= 8) && (r <= 15)) })
				fpm := func() any { if alTruthy(a64) { return xaDwlFpWriteMaskA64(w) }; return xaDwlFpWriteMaskX64(s, alWrap((off + i)), alWrap((off + nxt))) }()
				if ((k == 3) && (!alTruthy(csFp))) {
					return i
				} else if ((fpm < 0) || (!((fpm & alWrap(alShl(1, r))) == 0))) {
					return i
				} else {
					return xaDwlLocalEndOff(s, off, fnlen, nxt, startOff, tcnt, xloc, x16o, x17o, a64)
				}
			}
		}
	}
}

// Recover `(x16o . x17o)` offsets relative to `x29` from up to two straight-line AArch64 instructions before `rel`.
func xaDwlA64PrevX1617(s any, off any, rel any, tcnt any, nofall any, pmap any) any {
	p1 := func() any { if (mapp(pmap) && (!(mapp(tcnt) && alHas(tcnt, rel))) && (!(mapp(nofall) && alHas(nofall, rel)))) { return alGet(pmap, rel) }; return nil }()
	if (!numberp(p1)) {
		return alCons(nil, nil)
	} else {
		p2 := func() any { if ((!(mapp(tcnt) && alHas(tcnt, p1))) && (!(mapp(nofall) && alHas(nofall, p1)))) { return alGet(pmap, p1) }; return nil }()
		st0 := func() any {
			if numberp(p2) {
				w2 := xaDwaWord(s, alWrap((off + p2)))
				return xaDwlA64TrackX1617(w2, xaDwlEffectA64(w2), nil, nil)
			} else {
				return alCons(nil, nil)
			}
		}()
		w1 := xaDwaWord(s, alWrap((off + p1)))
		return xaDwlA64TrackX1617(w1, xaDwlEffectA64(w1), alHead(st0), alTail(st0))
	}
}

// True when a proven straight-line store to frame slot `[fp + val, fp + val + 8)` precedes `cur` within `steps`
// instructions without crossing a branch target, call, frame teardown, or unknown instruction.
func xaDwlMemWrittenP(s any, off any, fnlen any, cur any, soff any, val any, tcnt any, nofall any, pmap any, a64 any, steps any) any {
	if ((steps <= 0) ||
		((cur < soff) && ((mapp(tcnt) && alHas(tcnt, cur)) || (mapp(nofall) && alHas(nofall, cur))))) {
		return nil
	} else {
		prel := func() any { if mapp(pmap) { return alGet(pmap, cur) }; return nil }()
		if (!numberp(prel)) {
			return nil
		} else {
			pk := func() any { if alTruthy(a64) { return xaDwaDecode(s, alWrap((off + prel)), alWrap((off + fnlen))) }; return xaDwcDecode(s, alWrap((off + prel)), alWrap((off + fnlen))) }()
			if ((pk == 0) || alTruthy(xaDwlFrameTeardownP(pk, a64))) {
				return nil
			} else {
				w := func() any { if alTruthy(a64) { return xaDwaWord(s, alWrap((off + prel))) }; return 0 }()
				eff := func() any { if alTruthy(a64) { return xaDwlEffectA64(w) }; return xaDwlEffect(s, alWrap((off + prel)), alWrap((off + cur))) }()
				k := alHead(eff)
				if ((k == 0) || (k == 3) || (k == 4)) {
					return nil
				} else if alTruthy(func() any {
					if alTruthy(a64) {
						xo := xaDwlA64PrevX1617(s, off, prel, tcnt, nofall, pmap)
						return xaDwlA64FpStoreP(w, val, alHead(xo), alTail(xo), true)
					} else {
						return xaDwlX64FpStoreP(s, alWrap((off + prel)), alWrap((off + cur)), val, true)
					}
				}()) {
					return true
				} else {
					return xaDwlMemWrittenP(s, off, fnlen, prel, soff, val, tcnt, nofall, pmap, a64, alWrap((steps - 1)))
				}
			}
		}
	}
}

// Find the first label in `lbls` that has an entry in `m`, returning `(lbl . val)` or nil.
func xaDwlFindFnEntry(lbls any, m any) any {
	if ((lbls == nil) || (!mapp(m))) {
		return nil
	} else if alHas(m, alHead(lbls)) {
		return alCons(alHead(lbls), alGet(m, alHead(lbls)))
	} else {
		return xaDwlFindFnEntry(alTail(lbls), m)
	}
}

// Append one `.debug_loc` single-range list `(saddr, eaddr, expr)` at offset `pos`, returning `(bytes . relocs)`.
func xaDwlOneLoclist(saddr any, eaddr any, expr any, pos any, rel1 any) any {
	bytes := xaDwJoin([]any{xaDwU64(saddr), xaDwU64(eaddr), xaDwU16(alLen(expr)), expr, xaDwU64(0), xaDwU64(0)})
	rels := func() any { if (rel1 == nil) { return nil }; return []any{alCons(alWrap((pos + 8)), rel1), alCons(pos, rel1)} }()
	return alCons(bytes, rels)
}

// Validate one local record `rec` at its `xdbg_vs_*` start address, verifying branch-target, no-fall-through, and
// preceding-instruction register/frame-slot write checks; returns `#(nm file line vty saddr eaddr expr nil)` or nil.
func xaDwlTryOneVar(rec any, fstarts any, flo any, fhi any, img any, vb any, tcnt any, nofall any, pmap any, a64 any) any {
	idx := alAt(rec, 0)
	saddr := func() any { if mapp(fstarts) { return alGet(fstarts, idx) }; return nil }()
	if ((!numberp(saddr)) || (saddr < flo) || (saddr >= fhi)) {
		return nil
	} else {
		soff := alWrap((saddr - flo))
		if ((mapp(tcnt) && alHas(tcnt, soff)) || (mapp(nofall) && alHas(nofall, soff))) {
			return nil
		} else {
			xloc := alAt(rec, 5)
			off := alWrap((flo - vb))
			fnlen := alWrap((fhi - flo))
			prel := func() any { if mapp(pmap) { return alGet(pmap, soff) }; return nil }()
			wOk := func() any {
				if alEq(alHead(xloc), alSym("mem")) {
					return xaDwlMemWrittenP(img, off, fnlen, soff, soff, alTail(xloc), tcnt, nofall, pmap, a64, 4)
				} else {
					return alAnd(
						numberp(prel),
						func() any {
							return xaDwlInstWritesLocP(img, alWrap((off + prel)), alWrap((off + soff)), xloc, a64)
						},
					)
				}
			}()
			if (!alTruthy(wOk)) {
				return nil
			} else {
				eoff := xaDwlLocalEndOff(img, off, fnlen, soff, soff, tcnt, xloc, nil, nil, a64)
				eaddr := alWrap((flo + eoff))
				expr := xaDwlLocalExpr(alAt(rec, 4), xloc, a64)
				if ((eaddr <= saddr) || (eaddr > fhi) || (alLen(expr) == 0)) {
					return nil
				} else {
					return []any{alAt(rec, 1), alAt(rec, 2), alAt(rec, 3), alAt(rec, 4), saddr, eaddr, expr, nil}
				}
			}
		}
	}
}

// Collect raw local variable records for one function, falling back to the boxed `val` record (slot 7) if an
// unboxed candidate fails machine-byte verification.
func xaDwlCollectRawVars(recs any, fstarts any, flo any, fhi any, img any, vb any, tcnt any, nofall any, pmap any, a64 any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		rec := alHead(recs)
		hit0 := xaDwlTryOneVar(rec, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64)
		fb := func() any { if ((hit0 == nil) && (alLen(rec) > 7)) { return alAt(rec, 7) }; return nil }()
		hit := func() any {
			if (!(hit0 == nil)) {
				return hit0
			} else if vecp(fb) {
				return xaDwlTryOneVar(fb, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64)
			} else {
				return nil
			}
		}()
		return xaDwlCollectRawVars(
			alTail(recs),
			fstarts,
			flo,
			fhi,
			img,
			vb,
			tcnt,
			nofall,
			pmap,
			a64,
			func() any { if (hit == nil) { return acc }; return alCons(hit, acc) }(),
		)
	}
}

// Clip any earlier local record in `done` with the same name as `nm` that overlaps `[inner-s, inner-e)`.
func xaDwlClipOuter(done any, nm any, innerS any, innerE any, acc any) any {
	if (done == nil) {
		return reverse(acc)
	} else {
		it := alHead(done)
		if (alEqual(alAt(it, 0), nm) && (alAt(it, 4) < innerE) && (alAt(it, 5) > innerS)) {
			return xaDwlClipOuter(
				alTail(done),
				nm,
				innerS,
				innerE,
				func() any {
					if (alAt(it, 4) < innerS) {
						return alCons([]any{
							alAt(it, 0),
							alAt(it, 1),
							alAt(it, 2),
							alAt(it, 3),
							alAt(it, 4),
							innerS,
							alAt(it, 6),
							alAt(it, 7),
						}, acc)
					} else if (alAt(it, 5) > innerE) {
						return alCons([]any{
							alAt(it, 0),
							alAt(it, 1),
							alAt(it, 2),
							alAt(it, 3),
							innerE,
							alAt(it, 5),
							alAt(it, 6),
							alAt(it, 7),
						}, acc)
					} else {
						return acc
					}
				}(),
			)
		} else {
			return xaDwlClipOuter(alTail(done), nm, innerS, innerE, alCons(it, acc))
		}
	}
}

// Resolve shadowed `let` bindings in `raws`: mark each shadowed inner binding for `DW_TAG_lexical_block` and clip
// any overlapping earlier binding of the same name while preserving disjoint sibling-branch bindings.
func xaDwlResolveShadows(raws any, seen any, done any) any {
	if (raws == nil) {
		return done
	} else {
		it := alHead(raws)
		nm := alAt(it, 0)
		if alHas(seen, nm) {
			done1 := xaDwlClipOuter(done, nm, alAt(it, 4), alAt(it, 5), nil)
			nit := []any{
				alAt(it, 0),
				alAt(it, 1),
				alAt(it, 2),
				alAt(it, 3),
				alAt(it, 4),
				alAt(it, 5),
				alAt(it, 6),
				true,
			}
			return xaDwlResolveShadows(alTail(raws), seen, append(done1, []any{nit}))
		} else {
			return xaDwlResolveShadows(alTail(raws), alPut(seen, nm, true), append(done, []any{it}))
		}
	}
}

// Emit `.debug_loc` entries for shadow-resolved local records, producing
// `#(nm file line vty loc-off expr-or-nil block-p saddr eaddr)`: `(entries pos loc rels)`.
func xaDwlEmitVarLocs(items any, pos any, loc any, rels any, rel1 any, acc any) any {
	if (items == nil) {
		return []any{reverse(acc), pos, loc, rels}
	} else {
		it := alHead(items)
		saddr := alAt(it, 4)
		eaddr := alAt(it, 5)
		ll := xaDwlOneLoclist(saddr, eaddr, alAt(it, 6), pos, rel1)
		return xaDwlEmitVarLocs(
			alTail(items),
			alWrap((pos + alLen(alHead(ll)))),
			alCons(alHead(ll), loc),
			append(alTail(ll), rels),
			rel1,
			alCons([]any{alAt(it, 0), alAt(it, 1), alAt(it, 2), alAt(it, 3), pos, nil, alAt(it, 7), saddr, eaddr}, acc),
		)
	}
}

// Build `DW_TAG_variable` entries for one function's resolved locals using branch-target, no-fall-through, and
// preceding-instruction write guards. Fails closed (drops locals) when instruction decoding fails.
func xaDwlFnVars(recs any, fstarts any, flo any, fhi any, img any, vb any, pos any, loc any, rels any, a64 any, rel1 any, jts any, acc any) any {
	off := alWrap((flo - vb))
	fnlen := alWrap((fhi - flo))
	dec := xaDwcFnDecode(img, off, alWrap((off + fnlen)), off, nil, a64)
	if (!alTruthy(alHead(dec))) {
		return []any{nil, pos, loc, rels}
	} else {
		decs := reverse(alTail(dec))
		tcnt0 := xaDwlTargetCounts(xaDwcFnTargets(decs, fnlen, nil, a64), map[any]any{})
		tcnt := xaDwlAddJtTargets(jts, flo, fhi, tcnt0)
		nofall := xaDwlNofallSet(img, off, decs, map[any]any{}, a64)
		pmap := xaDwlPrevMap(img, off, fnlen, 0, map[any]any{}, a64)
		raws := xaDwlCollectRawVars(recs, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64, nil)
		resolved := xaDwlResolveShadows(raws, map[any]any{}, nil)
		return xaDwlEmitVarLocs(resolved, pos, loc, rels, rel1, acc)
	}
}

// Parameter location-list relocations for Mach-O 64 (`rel1` non-nil) across ranges `rs` starting at `pos`.
func xaDwlParamLocRels(rs any, pos any, rel1 any, ptrP any, acc any) any {
	if ((rs == nil) || (rel1 == nil)) {
		return acc
	} else {
		r := alHead(rs)
		e := func() any { if alTruthy(ptrP) { return xaDwlExprPtr(nth(2, r), true) }; return xaDwlExpr(nth(2, r), true) }()
		esz := alWrap((18 + alLen(e)))
		return xaDwlParamLocRels(
			alTail(rs),
			alWrap((pos + esz)),
			rel1,
			ptrP,
			alCons(alCons(alWrap((pos + 8)), rel1), alCons(alCons(pos, rel1), acc)),
		)
	}
}

// Normalize a type-table parameter type into a DWARF type-map key (`"struct:<name>"`, `"data:<name>"`, or `"val"`).
func xaDwlParamTypeKey(ty any) any {
	if stringp(ty) {
		s := stringDowncase(ty)
		if (alTruthy(xaDwPrefixP(s, "struct:")) || alTruthy(xaDwPrefixP(s, "data:"))) {
			return s
		} else {
			return "val"
		}
	} else if symbolp(ty) {
		return xaDwlParamTypeKey(alStr(ty))
	} else if pairp(ty) {
		return xaDwlParamTypeKey(alHead(ty))
	} else {
		return "val"
	}
}

// Parameter type-key list for function `name` from `ftypes` (nil when unavailable).
func xaDwlFnPtypes(name any, ftypes any) any {
	hit := func() any { if (ftypes == nil) { return nil }; return xaSbGet(name, ftypes) }()
	if (pairp(hit) && pairp(alTail(hit)) && pairp(alHead(alTail(hit)))) {
		return alHead(alTail(hit))
	} else {
		return nil
	}
}

// Like `xa-dwl-fn-params`, also collecting Mach-O 64 `rel1` relocations on `.debug_loc` range entries and
// carrying per-parameter type keys `(list name loc-off-or-nil ty-key)`.
func xaDwlFnParamsRel(names any, ptys any, ranges any, base any, pos any, loc any, rels any, acc any, a64 any, rel1 any) any {
	if (names == nil) {
		return []any{reverse(acc), pos, loc, rels}
	} else {
		rs := func() any { if pairp(ranges) { return alHead(ranges) }; return nil }()
		tk := func() any { if pairp(ptys) { return xaDwlParamTypeKey(alHead(ptys)) }; return "val" }()
		pt1 := func() any { if pairp(ptys) { return alTail(ptys) }; return nil }()
		if (rs == nil) {
			return xaDwlFnParamsRel(
				alTail(names),
				pt1,
				func() any { if pairp(ranges) { return alTail(ranges) }; return nil }(),
				base,
				pos,
				loc,
				rels,
				alCons([]any{alHead(names), nil, tk}, acc),
				a64,
				rel1,
			)
		} else {
			ptrP := xaDwlPtrTypeP(tk)
			ll := xaDwlLoclist(rs, base, nil, a64, ptrP)
			pr := xaDwlParamLocRels(rs, pos, rel1, ptrP, rels)
			return xaDwlFnParamsRel(
				alTail(names),
				pt1,
				alTail(ranges),
				base,
				alWrap((pos + alLen(ll))),
				alCons(ll, loc),
				pr,
				alCons([]any{alHead(names), pos, tk}, acc),
				a64,
				rel1,
			)
		}
	}
}

// Compute both formal parameters and local variables for all user records `fs`:
// returns `#(param-map var-map debug-loc-bytes loc-rels)`.
func xaDwlCuAll(fs any, funs any, ftypes any, img any, vb any, fnLocalsMap any, varStarts any, jts any, a64 any, rel1 any, pm any, vm any, pos any, loc any, rels any) any {
	if (fs == nil) {
		return []any{pm, vm, xaDwJoin(reverse(loc)), rels}
	} else {
		f := alHead(fs)
		flo := alAt(f, 0)
		fhi := alAt(f, 1)
		jts1 := xaDwsSkipBelow(jts, flo)
		pnames := func() any {
			if ((!(funs == nil)) &&
				alTruthy(alAt(f, 3)) &&
				(alAt(f, 6) == 0) &&
				(!(alTruthy(xaDwlF64FnP(alAt(f, 2), ftypes))))) {
				return xaDwlParams(xaSbGetVal(alAt(f, 2), funs))
			} else {
				return nil
			}
		}()
		ptys := func() any { if (pnames == nil) { return nil }; return xaDwlFnPtypes(alAt(f, 2), ftypes) }()
		pr := func() any {
			if (pnames == nil) {
				return []any{nil, pos, loc, rels}
			} else {
				return xaDwlFnParamsRel(
					pnames,
					ptys,
					xaDwlFnLocs(img, alWrap((flo - vb)), alWrap((fhi - flo)), alLen(pnames), a64),
					flo,
					pos,
					loc,
					rels,
					nil,
					a64,
					rel1,
				)
			}
		}()
		pm1 := func() any { if (nth(0, pr) == nil) { return pm }; return alPut(pm, flo, nth(0, pr)) }()
		lhit := func() any { if (alTruthy(alAt(f, 3)) && mapp(fnLocalsMap)) { return xaDwlFindFnEntry(alAt(f, 7), fnLocalsMap) }; return nil }()
		vr := func() any {
			if (lhit == nil) {
				return []any{nil, nth(1, pr), nth(2, pr), nth(3, pr)}
			} else {
				return xaDwlFnVars(
					alTail(lhit),
					func() any { if mapp(varStarts) { return alGet(varStarts, alHead(lhit)) }; return nil }(),
					flo,
					fhi,
					img,
					vb,
					nth(1, pr),
					nth(2, pr),
					nth(3, pr),
					a64,
					rel1,
					jts1,
					nil,
				)
			}
		}()
		vm1 := func() any { if (nth(0, vr) == nil) { return vm }; return alPut(vm, flo, nth(0, vr)) }()
		return xaDwlCuAll(
			alTail(fs),
			funs,
			ftypes,
			img,
			vb,
			fnLocalsMap,
			varStarts,
			jts1,
			a64,
			rel1,
			pm1,
			vm1,
			nth(1, vr),
			nth(2, vr),
			nth(3, vr),
		)
	}
}

