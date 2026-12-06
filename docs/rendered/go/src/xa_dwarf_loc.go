// [Alien pure view (go) | 34 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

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

// True when a type-table parameter type is `f64` (aliases are already resolved there; a refinement keeps the base
// type at its head).
func xaDwlF64TypeP(ty any) any {
	if stringp(ty) {
		return alEqual(ty, "f64")
	} else if symbolp(ty) {
		return alEqual(alStr(ty), "f64")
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

// Mask of the registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are preserved,
// r12, r13, rbp and rsp pinned).
func xaDwlCallMask() any {
	return 4039
}

// Bit of hardware register `r`.
func xaDwlBit(r any) any {
	return alWrap(alShl(1, r))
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

// Initial states of `n` parameters: parameter k in the k-th argument register when k < 6.
func xaDwlInit(k any, n any, acc any) any {
	if (k >= n) {
		return reverse(acc)
	} else {
		r := func() any { if (k < 6) { return nth(k, []any{7, 6, 2, 1, 8, 9}) }; return -1 }()
		return xaDwlInit(
			alWrap((k + 1)),
			n,
			alCons([]any{func() any { if (r < 0) { return 0 }; return xaDwlBit(r) }(), r, 0, nil}, acc),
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
func xaDwlStep(p any, eff any, i any, nxt any) any {
	mask := alAt(p, 0)
	k := alHead(eff)
	m2 := func() any {
		if (k == 1) {
			return (mask & xaDwlNot(alHead(alTail(eff))))
		} else if (k == 2) {
			if ((mask & xaDwlBit(nth(2, eff))) == 0) {
				return (mask & xaDwlNot(xaDwlBit(alHead(alTail(eff)))))
			} else {
				return ((mask & xaDwlNot(xaDwlBit(alHead(alTail(eff))))) | xaDwlBit(alHead(alTail(eff))))
			}
		} else if (k == 3) {
			return (mask & xaDwlNot(xaDwlCallMask()))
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

// Complement of `x` within the 16 register bits.
func xaDwlNot(x any) any {
	return ((x ^ 65535) & 65535)
}

// States of all parameters after effect `eff` of the instruction `[i, nxt)`.
func xaDwlStepAll(ps any, eff any, i any, nxt any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaDwlStepAll(alTail(ps), eff, i, nxt, alCons(xaDwlStep(alHead(ps), eff, i, nxt), acc))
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
func xaDwlCallStubP(s any, off any, fnlen any, nxt any, pk any, tcnt any) any {
	if ((xaDwcPkKind(pk) == 10) && alEqual(alGet(tcnt, nxt), 1)) {
		ctgt := alWrap((nxt + xaDwcPkArg(pk)))
		if ((ctgt >= 0) && (ctgt < fnlen) && alEqual(alGet(tcnt, ctgt), 1)) {
			pk1 := xaDwcDecode(s, alWrap((off + ctgt)), alWrap((off + fnlen)))
			if ((!(pk1 == 0)) && (xaDwcPkKind(pk1) == 18)) {
				c2 := alWrap((ctgt + xaDwcPkLen(pk1)))
				pk2 := xaDwcDecode(s, alWrap((off + c2)), alWrap((off + fnlen)))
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

// Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
// `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub.
func xaDwlWalk(s any, off any, fnlen any, i any, tcnt any, skipP any, ps any) any {
	if ((i >= fnlen) || ((!alTruthy(skipP)) && (i > 0) && alHas(tcnt, i))) {
		return xaDwlClose(ps, i, nil)
	} else {
		pk := xaDwcDecode(s, alWrap((off + i)), alWrap((off + fnlen)))
		if (pk == 0) {
			return xaDwlClose(ps, i, nil)
		} else {
			nxt := alWrap((i + xaDwcPkLen(pk)))
			stubP := xaDwlCallStubP(s, off, fnlen, nxt, pk, tcnt)
			eff := func() any { if alTruthy(stubP) { return []any{3} }; return xaDwlEffect(s, alWrap((off + i)), alWrap((off + nxt))) }()
			ps2 := xaDwlStepAll(ps, eff, i, nxt, nil)
			if (alHead(eff) == 0) {
				return xaDwlClose(ps2, nxt, nil)
			} else {
				return xaDwlWalk(s, off, fnlen, nxt, tcnt, stubP, ps2)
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
func xaDwlFnLocs(s any, off any, fnlen any, n any) any {
	dec := xaDwcFnDecode(s, off, alWrap((off + fnlen)), off, nil, nil)
	if (!alTruthy(alHead(dec))) {
		return nil
	} else {
		return xaDwlWalk(
			s,
			off,
			fnlen,
			0,
			xaDwlTargetCounts(xaDwcFnTargets(reverse(alTail(dec)), fnlen, nil), map[any]any{}),
			nil,
			xaDwlInit(0, n, nil),
		)
	}
}

// DWARF number of x86-64 hardware register `r` (rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15).
func xaDwlDwreg(r any) any {
	if (r >= 8) {
		return r
	} else {
		return nth(r, []any{0, 2, 1, 3, 7, 6, 4, 5})
	}
}

// Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
// (low three bits clear), as a computed value.
func xaDwlExpr(r any) any {
	return xaDwcBytes(reverse([]any{alWrap((112 + xaDwlDwreg(r))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159}))
}

// Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
func xaDwlLoclist(rs any, base any, acc any) any {
	if (rs == nil) {
		return xaDwJoin(reverse(alCons(xaDwJoin([]any{xaDwU64(0), xaDwU64(0)}), acc)))
	} else {
		r := alHead(rs)
		e := xaDwlExpr(nth(2, r))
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
		)
	}
}

// Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
// strings, `pos` bytes so far); returns `(entries pos . loc)`.
func xaDwlFnParams(names any, ranges any, base any, pos any, loc any, acc any) any {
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
			)
		} else {
			ll := xaDwlLoclist(rs, base, nil)
			return xaDwlFnParams(
				alTail(names),
				alTail(ranges),
				base,
				alWrap((pos + alLen(ll))),
				alCons(ll, loc),
				alCons(alCons(alHead(names), pos), acc),
			)
		}
	}
}

// Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
// and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
func xaDwlCuParams(fs any, funs any, ftypes any, img any, vb any, m any, pos any, loc any) any {
	if (fs == nil) {
		return alCons(m, xaDwJoin(reverse(loc)))
	} else {
		f := alHead(fs)
		names := func() any { if (alTruthy(alAt(f, 3)) && (alAt(f, 6) == 0) && (!(alTruthy(xaDwlF64FnP(alAt(f, 2), ftypes))))) { return xaDwlParams(xaSbGetVal(alAt(f, 2), funs)) }; return nil }()
		if (names == nil) {
			return xaDwlCuParams(alTail(fs), funs, ftypes, img, vb, m, pos, loc)
		} else {
			rngs := xaDwlFnLocs(img, alWrap((alAt(f, 0) - vb)), alWrap((alAt(f, 1) - alAt(f, 0))), alLen(names))
			r := xaDwlFnParams(names, rngs, alAt(f, 0), pos, loc, nil)
			return xaDwlCuParams(
				alTail(fs),
				funs,
				ftypes,
				img,
				vb,
				alPut(m, alAt(f, 0), alHead(r)),
				alHead(alTail(r)),
				alTail(alTail(r)),
			)
		}
	}
}

