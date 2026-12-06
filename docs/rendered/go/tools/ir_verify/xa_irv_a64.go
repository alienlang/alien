// [Alien pure view (go) | 86 fns, 0 structs | 4 effectful]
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

// Return true when `x` is a fixnum integer (not a float or BigInt).
// local
func xavA64FxP(x any) bool {
	return fixnump(x)
}

// Return true when `r` is a valid AArch64 register index in `0..31`.
// local
func xavA64Reg31P(r any) bool {
	return (alTruthy(fixnump(r)) && (r >= 0) && (r <= 31))
}

// Return true when `r` is a valid non-SP/XZR GPR index in `0..30`.
// local
func xavA64Gpr30P(r any) bool {
	return (alTruthy(fixnump(r)) && (r >= 0) && (r <= 30))
}

// Return true when `cc` is a valid ARMv8 condition code string.
// local
func xavA64CcP(cc any) bool {
	return (stringp(cc) &&
		(alEqual(cc, "eq") ||
			alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "cs") ||
			alEqual(cc, "hs") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "cc") ||
			alEqual(cc, "lo") ||
			alEqual(cc, "b") ||
			alEqual(cc, "mi") ||
			alEqual(cc, "s") ||
			alEqual(cc, "pl") ||
			alEqual(cc, "ns") ||
			alEqual(cc, "vs") ||
			alEqual(cc, "o") ||
			alEqual(cc, "vc") ||
			alEqual(cc, "no") ||
			alEqual(cc, "hi") ||
			alEqual(cc, "a") ||
			alEqual(cc, "ls") ||
			alEqual(cc, "be") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "lt") ||
			alEqual(cc, "l") ||
			alEqual(cc, "gt") ||
			alEqual(cc, "g") ||
			alEqual(cc, "le") ||
			alEqual(cc, "al")))
}

// Return true when `op` is a forbidden privileged, exception, system-register, PAC/BTI, or cache-maintenance mnemonic.
func xavA64PrivOpP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("svc"), alSym("hvc"), alSym("smc"), alSym("eret"), alSym("msr"), alSym("mrs"), alSym("msr-tpidr"), alSym("mrs-tpidr"), alSym("mrs-ctr-el0"), alSym("mrs-cntvct"), alSym("dc-cvau"), alSym("dc-zva"), alSym("dc-civac"), alSym("dc-cvac"), alSym("ic-ivau"), alSym("ic-iallu"), alSym("sys"), alSym("sysl"), alSym("at"), alSym("tlbi"), alSym("paciasp"), alSym("autiasp"), alSym("pacibsp"), alSym("autibsp"), alSym("pacia"), alSym("autia"), alSym("pacib"), alSym("autib"), alSym("bti"), alSym("retaa"), alSym("retab"), alSym("braa"), alSym("brab"), alSym("blraa"), alSym("blrab"), alSym("xpaclri"):
		return true
	default:
		return nil
	}
}

// Return true when `arr` is an encodable NEON arrangement for vector opcode `op`.
// local
func xavA64VArrP(op any, arr any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-fcmgt"):
		return (alEq(arr, alSym("s2")) || alEq(arr, alSym("s4")) || alEq(arr, alSym("d2")))
	case alSym("v-mul"), alSym("v-mla"):
		return (alEq(arr, alSym("b8")) ||
			alEq(arr, alSym("b16")) ||
			alEq(arr, alSym("h4")) ||
			alEq(arr, alSym("h8")) ||
			alEq(arr, alSym("s2")) ||
			alEq(arr, alSym("s4")))
	case alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"):
		return (alEq(arr, alSym("b8")) ||
			alEq(arr, alSym("b16")) ||
			alEq(arr, alSym("h4")) ||
			alEq(arr, alSym("h8")) ||
			alEq(arr, alSym("s4")))
	case alSym("v-orr"):
		return (alEq(arr, alSym("b8")) || alEq(arr, alSym("b16")))
	default:
		return (alEq(arr, alSym("b8")) ||
			alEq(arr, alSym("b16")) ||
			alEq(arr, alSym("h4")) ||
			alEq(arr, alSym("h8")) ||
			alEq(arr, alSym("s2")) ||
			alEq(arr, alSym("s4")) ||
			alEq(arr, alSym("d2")))
	}
}

// Return the element bit-width for a NEON arrangement symbol, or 0 if invalid.
// local
func xavA64VEbits(arr any) int64 {
	__xar_case_k := arr
	switch __xar_case_k {
	case alSym("b8"), alSym("b16"):
		return 8
	case alSym("h4"), alSym("h8"):
		return 16
	case alSym("s2"), alSym("s4"):
		return 32
	case alSym("d2"):
		return 64
	default:
		return 0
	}
}

// Return true when `idx` is a valid lane index for `ebits`-bit elements inside a 128-bit NEON register.
// local
func xavA64VLaneP(ebits int64, idx any) bool {
	return (alTruthy(fixnump(idx)) &&
		(idx >= 0) &&
		(idx <= func() any {
			__xar_case_k := ebits
			switch __xar_case_k {
			case 8:
				return 15
			case 16:
				return 7
			case 32:
				return 3
			case 64:
				return 1
			default:
				return -1
			}
		}()))
}

// Return scaled byte alignment for a scaled AArch64 load/store mnemonic.
// local
func xavA64MemScale(op any) int64 {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-x"), alSym("str-x"), alSym("ldr-d"), alSym("str-d"):
		return 8
	case alSym("ldr-w"), alSym("str-w"), alSym("ldrsw-x"), alSym("ldr-s"), alSym("str-s"):
		return 4
	case alSym("ldr-h"), alSym("str-h"), alSym("ldrsh-x"):
		return 2
	case alSym("ldr-q"), alSym("str-q"):
		return 16
	default:
		return 1
	}
}

// Validate operands for AArch64 instruction group 1 (ALU, bitfield, select, scalar/vector memory).
// local
func xavA64ChkInstG1(ins []any, fnName string, idx int64, op any) string {
	n := xavListLen(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"):
		if ((n == 2) && (!(nth(1, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid lbl")
		}
	case alSym("movz"), alSym("movk"), alSym("movn"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 65535) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 3)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid movw operand")
		}
	case alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("fsqrt-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("fmov-xd"), alSym("scvtf-dx"), alSym("fcvtzs-xd"), alSym("fsqrt-s"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("fmov-xs"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("cnt-8b"), alSym("addv-8b"), alSym("ldar-x"), alSym("stlr-x"), alSym("ldar-w"), alSym("stlr-w"), alSym("ldar-h"), alSym("stlr-h"), alSym("ldar-b"), alSym("stlr-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("fcmp-d"), alSym("fcmp-s"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("tst-r"):
		if ((n == 3) && alTruthy(xavA64Reg31P(nth(1, ins))) && alTruthy(xavA64Reg31P(nth(2, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid 2-reg operand")
		}
	case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			(!(nth(1, ins) == nth(3, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid stlxr operand")
		}
	case alSym("add-r"), alSym("adds-r"), alSym("sub-r"), alSym("subs-r"), alSym("add-ext"), alSym("sub-ext"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("crc32cb"), alSym("crc32ch"), alSym("crc32cw"), alSym("crc32cx"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su1"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid 3-reg operand")
		}
	case alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= 0) &&
			(nth(4, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid shifted 3-reg operand")
		}
	case alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid shifted cmp/tst operand")
		}
	case alSym("msub"), alSym("madd"), alSym("fmadd-d"), alSym("fmadd-s"), alSym("fmsub-d"), alSym("fmsub-s"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64Reg31P(nth(4, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid 4-reg operand")
		}
	case alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("adds-i"), alSym("adds-i12"), alSym("subs-i"), alSym("subs-i12"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 4095)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid imm12 operand")
		}
	case alSym("cmp-i"), alSym("cmp-i12"), alSym("cmn-i"), alSym("cmn-i12"):
		if ((n == 3) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 4095)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid cmp-i operand")
		}
	case alSym("ccmp-i"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 31) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 15) &&
			alTruthy(xavA64CcP(nth(4, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid ccmp-i operand")
		}
	case alSym("ror-i32"), alSym("ror-i64"):
		lim := func() any { if alEq(op, alSym("ror-i32")) { return 31 }; return 63 }()
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= lim)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid rotate operand")
		}
	case alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("and-bm0"), alSym("orr-bm0"), alSym("eor-bm0"):
		if ((n == 5) &&
			alTruthy(xavA64Gpr30P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 63) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= 0) &&
			(nth(4, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid logical bitmask operand (rd=31 writes sp)")
		}
	case alSym("ubfm"), alSym("sbfm"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 63) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= 0) &&
			(nth(4, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid bitfield operand")
		}
	case alSym("tst-bm"), alSym("tst-bm0"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 63) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid tst-bm operand")
		}
	case alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("fcsel-d"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64CcP(nth(4, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid csel operand")
		}
	case alSym("cset"):
		if ((n == 3) && alTruthy(xavA64Reg31P(nth(1, ins))) && alTruthy(xavA64CcP(nth(2, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid cset operand")
		}
	default:
		return xavA64ChkInstG2(ins, fnName, idx, op, n)
	}
}

// Validate operands for AArch64 instruction group 2 (loads/stores, pairs, branches, barriers, NEON).
// local
func xavA64ChkInstG2(ins []any, fnName string, idx int64, op any, n int64) string {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldur-x"), alSym("stur-x"), alSym("ldur-w"), alSym("stur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("stur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("stur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("stur-d"), alSym("ldur-s"), alSym("stur-s"), alSym("ldur-q"), alSym("stur-q"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= -256) &&
			(nth(3, ins) <= 255)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid unscaled mem simm9 operand")
		}
	case alSym("ldr-x"), alSym("str-x"), alSym("ldr-w"), alSym("str-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("str-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("str-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("str-d"), alSym("ldr-s"), alSym("str-s"), alSym("ldr-q"), alSym("str-q"):
		sc := xavA64MemScale(op)
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= alWrap((4095 * sc))) &&
			(alMod(nth(3, ins), sc) == 0)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid scaled mem operand")
		}
	case alSym("ldr-rx"), alSym("str-rx"), alSym("ldr-rw"), alSym("str-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("str-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("str-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("str-rd"), alSym("ldr-rs"), alSym("str-rs"), alSym("ldr-rq"), alSym("str-rq"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			((nth(4, ins) == 0) || (nth(4, ins) == 1))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid reg-offset mem operand")
		}
	case alSym("stp-pre"):
		if (!((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= -64) &&
			(nth(4, ins) <= 63))) {
			return alCat(fnName, "@", alStr(idx), ": invalid stp-pre operand")
		} else if (!(nth(3, ins) == 31)) {
			return alCat(fnName, "@", alStr(idx), ": forbidden stp-pre writeback on non-sp base x", alStr(nth(3, ins)))
		} else {
			return ""
		}
	case alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= -64) &&
			(nth(4, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid stp pair operand")
		}
	case alSym("ldp-post"):
		if (!((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= -64) &&
			(nth(4, ins) <= 63))) {
			return alCat(fnName, "@", alStr(idx), ": invalid ldp-post operand")
		} else if (!(nth(3, ins) == 31)) {
			return alCat(fnName, "@", alStr(idx), ": forbidden ldp-post writeback on non-sp base x", alStr(nth(3, ins)))
		} else {
			return ""
		}
	case alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"):
		if ((n == 5) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= -64) &&
			(nth(4, ins) <= 63)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid ldp pair operand")
		}
	case alSym("b"), alSym("bl"):
		if ((n == 2) && (!(nth(1, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": missing branch target")
		}
	case alSym("bcond"):
		if ((n == 3) && alTruthy(xavA64CcP(nth(1, ins))) && (!(nth(2, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid bcond operand")
		}
	case alSym("cbz"), alSym("cbnz"):
		if ((n == 3) && alTruthy(xavA64Gpr30P(nth(1, ins))) && (!(nth(2, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid cbz/cbnz operand")
		}
	case alSym("tbz"), alSym("tbnz"):
		if ((n == 4) &&
			alTruthy(xavA64Gpr30P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 63) &&
			(!(nth(3, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid tbz/tbnz operand")
		}
	case alSym("adr-lbl"):
		if ((n == 3) && alTruthy(xavA64Reg31P(nth(1, ins))) && (!(nth(2, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid adr-lbl operand")
		}
	case alSym("adr-lbl-add"):
		if ((n == 4) &&
			alTruthy(xavA64Gpr30P(nth(1, ins))) &&
			(!(nth(2, ins) == nil)) &&
			alTruthy(xavA64FxP(nth(3, ins))) &&
			(nth(3, ins) >= 0) &&
			(nth(3, ins) <= 7)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid adr-lbl-add operand")
		}
	case alSym("adr-ldr-x"):
		if ((n == 3) && alTruthy(xavA64Gpr30P(nth(1, ins))) && (!(nth(2, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid adr-ldr-x operand")
		}
	case alSym("adr-str-x"):
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Gpr30P(nth(2, ins))) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			(!(nth(3, ins) == nil))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid adr-str-x operand")
		}
	case alSym("br"), alSym("blr"):
		if ((n == 2) && alTruthy(xavA64Gpr30P(nth(1, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid indirect branch operand")
		}
	case alSym("ret"), alSym("nop"), alSym("dmb-ish"), alSym("dmb-oshld"), alSym("dmb-osh"), alSym("dsb-ish"), alSym("dsb-sy"), alSym("isb"), alSym("yield"), alSym("clrex"):
		if (n == 1) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": unexpected operand on nullary op")
		}
	case alSym("align32"):
		if ((n == 1) && (idx == 0)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": align32 is only allowed at function entry (index 0)")
		}
	case alSym("brk"):
		if ((n == 2) && alTruthy(xavA64FxP(nth(1, ins))) && (nth(1, ins) == 0)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid brk immediate")
		}
	case alSym("v-add"), alSym("v-mul"), alSym("v-mla"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"):
		if ((n == 5) &&
			alTruthy(xavA64VArrP(op, nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64Reg31P(nth(4, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON 3-reg operand")
		}
	case alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-rev32"), alSym("v-sha256su0"):
		if ((n == 3) && alTruthy(xavA64Reg31P(nth(1, ins))) && alTruthy(xavA64Reg31P(nth(2, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON 2-reg operand")
		}
	case alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-gpr"):
		if ((n == 4) &&
			alTruthy(xavA64VArrP(op, nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON 2-reg-arr operand")
		}
	case alSym("v-ushr"), alSym("v-usra"):
		if ((n == 5) &&
			alTruthy(xavA64VArrP(op, nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64FxP(nth(4, ins))) &&
			(nth(4, ins) >= 1) &&
			(nth(4, ins) <= xavA64VEbits(nth(1, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON shift operand")
		}
	case alSym("v-dup-elt"):
		if ((n == 5) &&
			alTruthy(xavA64VArrP(op, nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64Reg31P(nth(3, ins))) &&
			alTruthy(xavA64VLaneP(xavA64VEbits(nth(1, ins)), nth(4, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON dup-elt operand")
		}
	case alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"):
		eb := func() any {
			__xar_case_k_2 := op
			switch __xar_case_k_2 {
			case alSym("v-umov-b"), alSym("v-smov-b"):
				return 8
			case alSym("v-umov-h"), alSym("v-smov-h"):
				return 16
			case alSym("v-dup-s"), alSym("v-umov-s"), alSym("v-smov-s"):
				return 32
			default:
				return 64
			}
		}()
		if ((n == 4) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64Reg31P(nth(2, ins))) &&
			alTruthy(xavA64VLaneP(eb, nth(3, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON lane operand")
		}
	case alSym("v-movi0"):
		if ((n == 2) && alTruthy(xavA64Reg31P(nth(1, ins)))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid NEON movi0 operand")
		}
	case alSym("fmov-di"):
		if ((n == 3) &&
			alTruthy(xavA64Reg31P(nth(1, ins))) &&
			alTruthy(xavA64FxP(nth(2, ins))) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 255)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": invalid fmov immediate operand")
		}
	default:
		return alCat(fnName, "@", alStr(idx), ": unknown or disallowed AArch64 opcode: ", alStr(op))
	}
}

// Validate one symbolic AArch64 instruction for privileged opcodes, standalone `brk`, and operand legality.
func xavA64CheckInstOp(ins any, fnName string, idx int64, prevTrapBl bool) string {
	if (!pairp(ins)) {
		return alCat(fnName, "@", alStr(idx), ": non-list AArch64 instruction")
	} else if alTruthy(xavA64PrivOpP(alHead(ins))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction: ", alStr(alHead(ins)))
	} else if (alEq(alHead(ins), alSym("brk")) && (!alTruthy(prevTrapBl))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden standalone brk instruction outside trap stub")
	} else {
		return xavA64ChkInstG1(ins, fnName, idx, alHead(ins))
	}
}

// Return true when `lbl` names an intra-function local block or trampoline label.
func xavA64LocalLblP(lbl any) bool {
	if alTruthy(fixnump(lbl)) {
		return true
	} else if (!stringp(lbl)) {
		return nil
	} else if ((alLen(lbl) >= 2) && alTruthy(stringEqAt(lbl, 0, ".L"))) {
		return true
	} else if ((alLen(lbl) >= 5) &&
		(alTruthy(stringEqAt(lbl, 0, "xjta_")) ||
			alTruthy(stringEqAt(lbl, 0, "xjtd_")) ||
			alTruthy(stringEqAt(lbl, 0, "xjtb_")))) {
		return true
	} else {
		return nil
	}
}

// Return true when `lbl` names a static data/table/closure object that must never be jumped or called directly.
// local
func xavA64DataLblP(lbl any) bool {
	if (!stringp(lbl)) {
		return nil
	} else {
		return (alTruthy(xavStrStartsWithP(lbl, "xjtbl_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xstr_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xraw_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xglb_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xbig_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xsym_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xquo_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xf64_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xclo_")) ||
			alTruthy(xavStrStartsWithP(lbl, "xrt_")) ||
			alTruthy(xavStrStartsWithP(lbl, "rt_clo_")) ||
			alTruthy(xavStrStartsWithP(lbl, "rt_acr_clo_")))
	}
}

// Return true when `lbl` is a noreturn runtime trap or unwind label (never wildcarding `rt_sb_`, since
// `rt_sandbox_tick` and `rt_sb_chk_cap` return normally).
func xavA64TrapLblP(lbl any) bool {
	return (stringp(lbl) &&
		(alTruthy(xavTrapLabelP(lbl)) ||
			alTruthy(xavStrStartsWithP(lbl, "rt_err_")) ||
			alEqual(lbl, "rt_sb_stack_err") ||
			alEqual(lbl, "rt_sb_cap_err") ||
			alEqual(lbl, "rt_sandbox_fuel_err") ||
			alEqual(lbl, "rt_prim_oob") ||
			alEqual(lbl, "rt_div_zero") ||
			alEqual(lbl, "rt_fx_ovf") ||
			alEqual(lbl, "rt_type_err") ||
			alEqual(lbl, "rt_gc_oom") ||
			alEqual(lbl, "rt_fatal_str") ||
			alEqual(lbl, "rt_bad_ret") ||
			alEqual(lbl, "rt_error") ||
			alEqual(lbl, "rt_b_error") ||
			alEqual(lbl, "rt_unwind_return")))
}

// Check call/tail-branch target `tgt` against Tier A and Tier B (`--strict-unpriv`) runtime/module policies.
func xavA64TargetPolicyErr(tgt any, fnEntries XaiStrSet, strictP bool, fnName string, idx int64) string {
	if (!stringp(tgt)) {
		return alCat(fnName, "@", alStr(idx), ": invalid non-string external target: ", alStr(tgt))
	} else if alTruthy(xavA64DataLblP(tgt)) {
		return alCat(fnName, "@", alStr(idx), ": forbidden transfer to data/closure label: ", tgt)
	} else if alTruthy(xavStrStartsWithP(tgt, "rt_")) {
		if (!alTruthy(xavAmirRtCallableP(tgt))) {
			return alCat(fnName, "@", alStr(idx), ": non-user-callable runtime routine: ", tgt)
		} else if (alTruthy(strictP) && (!alTruthy(xavAmirRtStrictUnprivP(tgt)))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden effectful runtime routine under --strict-unpriv: ", tgt)
		} else {
			return ""
		}
	} else if (alTruthy(strictP) && (!(alHas(fnEntries, tgt)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden cross-unit call/jump under --strict-unpriv: ", tgt)
	} else {
		return ""
	}
}

// Check `adr-lbl` / `adr-lbl-add` target `lbl` against Tier B `--strict-unpriv` closure and cross-unit policies.
// local
func xavA64AdrPolicyErr(lbl any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64) string {
	if (!stringp(lbl)) {
		if (alTruthy(fixnump(lbl)) && alHas(localLbls, xavLblKey(lbl))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": adr-lbl references undefined local label: ", alStr(lbl))
		}
	} else if alTruthy(xavA64LocalLblP(lbl)) {
		if alHas(localLbls, lbl) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": adr-lbl references undefined local label: ", lbl)
		}
	} else if (alTruthy(strictP) && (!alTruthy(xavAmirCloStrictUnprivP(lbl)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden adr-lbl of effectful builtin closure under --strict-unpriv: ", lbl)
	} else if (alTruthy(strictP) &&
		(alTruthy(xavStrStartsWithP(lbl, "xfn_")) || alTruthy(xavStrStartsWithP(lbl, "std_xfn:"))) &&
		(!(alHas(fnEntries, lbl)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden cross-unit code address under --strict-unpriv: ", lbl)
	} else {
		return ""
	}
}

// Return the bitmask of GPRs `0..30` written by `ins` (excluding `sp=31`, including `stp-pre`/`ldp-post` base
// writeback and `bl`/`blr` caller-saved `x0..x17` + `x30`).
// local
func xavA64GprWriteMask(ins []any) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("br"), alSym("ret"), alSym("nop"), alSym("align32"), alSym("dmb-ish"), alSym("dmb-oshld"), alSym("dmb-osh"), alSym("dsb-ish"), alSym("dsb-sy"), alSym("isb"), alSym("yield"), alSym("clrex"), alSym("brk"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("cmp-i"), alSym("cmp-i12"), alSym("cmn-i"), alSym("cmn-i12"), alSym("ccmp-i"), alSym("tst-r"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("tst-bm"), alSym("tst-bm0"), alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("str-d"), alSym("str-s"), alSym("str-q"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("stur-d"), alSym("stur-s"), alSym("stur-q"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldr-q"), alSym("ldur-d"), alSym("ldur-s"), alSym("ldur-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcmp-d"), alSym("fcsel-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("scvtf-dx"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fcmp-s"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-add"), alSym("v-mul"), alSym("v-mla"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-ushr"), alSym("v-usra"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-dup-gpr"), alSym("v-dup-elt"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-movi0"), alSym("fmov-di"), alSym("v-rev32"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su0"), alSym("v-sha256su1"):
		return 0
	case alSym("bl"), alSym("blr"):
		return (262143 | xavBit(30))
	case alSym("stp-pre"):
		rb := nth(3, ins)
		if (rb < 31) {
			return xavBit(rb)
		} else {
			return 0
		}
	case alSym("ldp-post"):
		r1 := nth(1, ins)
		r2 := nth(2, ins)
		rb := nth(3, ins)
		return (func() any { if (r1 < 31) { return xavBit(r1) }; return 0 }() | (func() any { if (r2 < 31) { return xavBit(r2) }; return 0 }() | func() any { if (rb < 31) { return xavBit(rb) }; return 0 }()))
	case alSym("ldp-off"):
		r1 := nth(1, ins)
		r2 := nth(2, ins)
		return (func() any { if (r1 < 31) { return xavBit(r1) }; return 0 }() | func() any { if (r2 < 31) { return xavBit(r2) }; return 0 }())
	case alSym("adr-str-x"):
		r2 := nth(2, ins)
		if (r2 < 31) {
			return xavBit(r2)
		} else {
			return 0
		}
	case alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
		rs := nth(1, ins)
		if (rs < 31) {
			return xavBit(rs)
		} else {
			return 0
		}
	case alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		rt := nth(2, ins)
		if (rt < 31) {
			return xavBit(rt)
		} else {
			return 0
		}
	default:
		r1 := nth(1, ins)
		if (alTruthy(fixnump(r1)) && (r1 >= 0) && (r1 < 31)) {
			return xavBit(r1)
		} else {
			return 0
		}
	}
}

// Return bitmask `(1 << r)` for GPR `r`, including bit 31 only when `sp-p` is true (`reg 31` is SP, not XZR).
// local
func xavA64RegBit(r int64, spP bool) int64 {
	if ((r < 0) || (r > 31)) {
		return 0
	} else if (r == 31) {
		if alTruthy(spP) {
			return xavBit(31)
		} else {
			return 0
		}
	} else {
		return xavBit(r)
	}
}

// Return the bitmask of GPR value-source operands read by `ins` (excluding memory base registers on loads/stores,
// and distinguishing `reg 31` = SP vs XZR per opcode matching `xa-be-a64-inst-word`).
// local
func xavA64GprValReadMask(ins []any) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"), alSym("b"), alSym("bl"), alSym("bcond"), alSym("ret"), alSym("nop"), alSym("align32"), alSym("dmb-ish"), alSym("dmb-oshld"), alSym("dmb-osh"), alSym("dsb-ish"), alSym("dsb-sy"), alSym("isb"), alSym("yield"), alSym("clrex"), alSym("brk"), alSym("movz"), alSym("movn"), alSym("cset"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("ldr-x"), alSym("ldr-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldr-q"), alSym("ldur-x"), alSym("ldur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("ldur-s"), alSym("ldur-q"), alSym("ldp-post"), alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcmp-d"), alSym("fcsel-d"), alSym("fmov-dd"), alSym("fmov-xd"), alSym("fcvtzs-xd"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fcmp-s"), alSym("fmov-ss"), alSym("fmov-xs"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-add"), alSym("v-mul"), alSym("v-mla"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-ushr"), alSym("v-usra"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-dup-elt"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-movi0"), alSym("fmov-di"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("v-rev32"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su0"), alSym("v-sha256su1"):
		return 0
	case alSym("movk"):
		return xavA64RegBit(nth(1, ins), nil)
	case alSym("mov-rr"), alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("adds-i"), alSym("adds-i12"), alSym("subs-i"), alSym("subs-i12"):
		return xavA64RegBit(nth(2, ins), true)
	case alSym("add-ext"), alSym("sub-ext"):
		return (xavA64RegBit(nth(2, ins), true) | xavA64RegBit(nth(3, ins), nil))
	case alSym("cmp-i"), alSym("cmp-i12"), alSym("cmn-i"), alSym("cmn-i12"):
		return xavA64RegBit(nth(1, ins), true)
	case alSym("cmp-sp"):
		return (xavA64RegBit(nth(1, ins), true) | xavA64RegBit(nth(2, ins), nil))
	case alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("fmov-dx"), alSym("fmov-sx"), alSym("scvtf-dx"), alSym("ror-i32"), alSym("ror-i64"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("and-bm0"), alSym("orr-bm0"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"):
		return xavA64RegBit(nth(2, ins), nil)
	case alSym("v-dup-gpr"):
		return xavA64RegBit(nth(3, ins), nil)
	case alSym("add-r"), alSym("adds-r"), alSym("sub-r"), alSym("subs-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("crc32cb"), alSym("crc32ch"), alSym("crc32cw"), alSym("crc32cx"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"):
		return (xavA64RegBit(nth(2, ins), nil) | xavA64RegBit(nth(3, ins), nil))
	case alSym("madd"), alSym("msub"):
		return (xavA64RegBit(nth(2, ins), nil) | (xavA64RegBit(nth(3, ins), nil) | xavA64RegBit(nth(4, ins), nil)))
	case alSym("cmp-r"), alSym("cmp-r-asr63"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"):
		return (xavA64RegBit(nth(1, ins), nil) | xavA64RegBit(nth(2, ins), nil))
	case alSym("ccmp-i"), alSym("tst-bm"), alSym("tst-bm0"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("br"), alSym("blr"), alSym("adr-str-x"), alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"):
		return xavA64RegBit(nth(1, ins), nil)
	case alSym("stp-pre"), alSym("stp-off"):
		return (xavA64RegBit(nth(1, ins), nil) | xavA64RegBit(nth(2, ins), nil))
	case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"):
		return xavA64RegBit(nth(2, ins), nil)
	case alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
		return (xavA64RegBit(nth(1, ins), nil) | xavA64RegBit(nth(2, ins), nil))
	case alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		return xavA64RegBit(nth(1, ins), nil)
	default:
		return 0
	}
}

// Construct a 22-slot AArch64 abstract state vector:
//   0:sp-off 1:framed 2:fp-saved 3:fp-off 4:cs-dirty 5:cs-saves
//   6:ubnds 7:um 8:hp-pre 9:hp-cand 10:hp-rem 11:clo-m 12:clofn-m
//   13:consts 14:tc-ptrs 15:stk-ptrs 16:unk-m 17:ctop-m 18:ccand-m 19:crec-m
//   20:flags 21:x9-save-sp (0 when unsaved, else exact negative sp-off of saved x9)
// local
func xavA64MkSt(spOff int64, framed any, fpSaved any, fpOff int64, csDirty int64, csSaves XaiIntIntMap, ubnds XaiIntIntMap, um int64, hpPre XaiIntIntMap, hpCand int64, hpRem int64, cloM int64, clofnM int64, consts XaiIntIntMap, tcPtrs XaiIntIntMap, stkPtrs XaiIntIntMap, unkM int64, ctopM int64, ccandM int64, crecM int64, flags int64, x9SaveSp int64) []any {
	return []any{
		spOff,
		framed,
		fpSaved,
		fpOff,
		csDirty,
		csSaves,
		ubnds,
		um,
		hpPre,
		hpCand,
		hpRem,
		cloM,
		clofnM,
		consts,
		tcPtrs,
		stkPtrs,
		unkM,
		ctopM,
		ccandM,
		crecM,
		flags,
		x9SaveSp,
	}
}

// Return the initial AArch64 entry state (sp-off=0, unframed, all callee-saved clean, x28 -> TC+0).
// local
func xavA64EntrySt() []any {
	return xavA64MkSt(
		0,
		nil,
		nil,
		0,
		0,
		map[any]any{},
		map[any]any{},
		0,
		map[any]any{},
		0,
		0,
		0,
		0,
		map[any]any{},
		alPut(map[any]any{}, 28, 0),
		map[any]any{},
		0,
		0,
		0,
		0,
		0,
		0,
	)
}

// Intersect two `int -> int` maps keeping only keys mapped to the exact same value on both sides.
// local
func xavA64MapEqInterLoop(ks XaiIntList, a XaiIntIntMap, b XaiIntIntMap, acc XaiIntIntMap) XaiIntIntMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if (alHas(b, k) && (alGet(a, k) == alGet(b, k))) {
			return xavA64MapEqInterLoop(alTail(ks), a, b, alPut(acc, k, alGet(a, k)))
		} else {
			return xavA64MapEqInterLoop(alTail(ks), a, b, acc)
		}
	}
}

// Exact equality check for two small `int -> int` maps.
// local
func xavA64MapEqLoop(ks XaiIntList, a XaiIntIntMap, b XaiIntIntMap) bool {
	if (ks == nil) {
		return true
	} else if (alHas(b, alHead(ks)) && (alGet(a, alHead(ks)) == alGet(b, alHead(ks)))) {
		return xavA64MapEqLoop(alTail(ks), a, b)
	} else {
		return nil
	}
}

// Compare two `int -> int` maps by pointer identity, length, then entries.
// local
func xavA64ImapEqP(a XaiIntIntMap, b XaiIntIntMap) bool {
	if alEq(a, b) {
		return true
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else if (alLen(a) == 0) {
		return true
	} else {
		return xavA64MapEqLoop(mapKeys(a), a, b)
	}
}

// Merge two AArch64 unsigned upper-bound maps (`r in 0..30`, bitmask `um`), keeping `max` on common regs.
// local
func xavA64UbndMergeLoop(ks XaiIntList, u1 XaiIntIntMap, u2 XaiIntIntMap, acc XaiIntIntMap, am int64) (XaiIntIntMap, int64) {
	if (ks == nil) {
		return acc, am
	} else {
		r := alHead(ks)
		if alHas(u2, r) {
			v1 := alGet(u1, r)
			v2 := alGet(u2, r)
			return xavA64UbndMergeLoop(
				alTail(ks),
				u1,
				u2,
				alPut(acc, r, func() any { if (v2 > v1) { return v2 }; return v1 }()),
				(am | xavBit(r)),
			)
		} else {
			return xavA64UbndMergeLoop(alTail(ks), u1, u2, acc, am)
		}
	}
}

// Delete every GPR in 31-bit mask `kill` from an `int -> int` map.
// local
func xavA64DelMaskLoop(m XaiIntIntMap, kill int64, r int64) XaiIntIntMap {
	if ((kill == 0) || (alLen(m) == 0)) {
		return m
	} else if ((kill & 1) == 0) {
		return xavA64DelMaskLoop(m, alShr(kill, 1), alWrap((r + 1)))
	} else {
		return xavA64DelMaskLoop(alDel(m, r), alShr(kill, 1), alWrap((r + 1)))
	}
}

// Clear bitmask `kill` from `(ubnds, um)` for GPRs `0..30`.
// local
func xavA64UbndKill(ubnds XaiIntIntMap, um int64, kill int64) (XaiIntIntMap, int64) {
	k := (um & kill)
	if (k == 0) {
		return ubnds, um
	} else {
		return xavA64DelMaskLoop(ubnds, k, 0), (um & (k ^ 2147483647))
	}
}

// Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`).
// local
func xavA64UbndTighten(ubnds XaiIntIntMap, um int64, r int64, u int64) (XaiIntIntMap, int64) {
	if ((r < 0) || (r >= 31) || (u <= 0)) {
		return ubnds, um
	} else {
		bit := xavBit(r)
		if (!((um & bit) == 0)) {
			if (u < alGet(ubnds, r)) {
				return alPut(ubnds, r, u), um
			} else {
				return ubnds, um
			}
		} else {
			return alPut(ubnds, r, u), (um | bit)
		}
	}
}

// Exact structural equality of two AArch64 abstract states.
// local
func xavA64StEqP(a []any, b []any) bool {
	return ((alAt(a, 0) == alAt(b, 0)) &&
		alEq(alAt(a, 1), alAt(b, 1)) &&
		alEq(alAt(a, 2), alAt(b, 2)) &&
		(alAt(a, 3) == alAt(b, 3)) &&
		(alAt(a, 4) == alAt(b, 4)) &&
		(alAt(a, 7) == alAt(b, 7)) &&
		(alAt(a, 9) == alAt(b, 9)) &&
		(alAt(a, 10) == alAt(b, 10)) &&
		(alAt(a, 11) == alAt(b, 11)) &&
		(alAt(a, 12) == alAt(b, 12)) &&
		(alAt(a, 16) == alAt(b, 16)) &&
		(alAt(a, 17) == alAt(b, 17)) &&
		(alAt(a, 18) == alAt(b, 18)) &&
		(alAt(a, 19) == alAt(b, 19)) &&
		(alAt(a, 20) == alAt(b, 20)) &&
		(alAt(a, 21) == alAt(b, 21)) &&
		alTruthy(xavA64ImapEqP(alAt(a, 5), alAt(b, 5))) &&
		alTruthy(xavA64ImapEqP(alAt(a, 6), alAt(b, 6))) &&
		alTruthy(xavA64ImapEqP(alAt(a, 8), alAt(b, 8))) &&
		alTruthy(xavA64ImapEqP(alAt(a, 13), alAt(b, 13))) &&
		alTruthy(xavA64ImapEqP(alAt(a, 14), alAt(b, 14))) &&
		alTruthy(xavA64ImapEqP(alAt(a, 15), alAt(b, 15))))
}

// Collect bitmask of keys in `ks` that are missing from `other`, for union tainting at CFG merge.
// local
func xavA64PtrOnlyBLoop(ks XaiIntList, other XaiIntIntMap, unk int64) int64 {
	if (ks == nil) {
		return unk
	} else {
		k := alHead(ks)
		return xavA64PtrOnlyBLoop(
			alTail(ks),
			other,
			func() any { if alHas(other, k) { return unk }; return (unk | xavBit(k)) }(),
		)
	}
}

// Merge two `tc-ptrs` or `stk-ptrs` maps over their key UNION: identical offsets stay exact; one-sided or
// disagreeing keys are tainted into `unk` (with `crec-keep` masking registers proven valid catch records on both edges).
// local
func xavA64PtrMergeA(ks XaiIntList, a XaiIntIntMap, b XaiIntIntMap, crecKeep int64, acc XaiIntIntMap, unk int64) (XaiIntIntMap, int64) {
	if (ks == nil) {
		return acc, unk
	} else {
		k := alHead(ks)
		if (alHas(b, k) && (alGet(a, k) == alGet(b, k))) {
			return xavA64PtrMergeA(alTail(ks), a, b, crecKeep, alPut(acc, k, alGet(a, k)), unk)
		} else if (!((crecKeep & xavBit(k)) == 0)) {
			return xavA64PtrMergeA(alTail(ks), a, b, crecKeep, acc, unk)
		} else {
			return xavA64PtrMergeA(alTail(ks), a, b, crecKeep, acc, (unk | xavBit(k)))
		}
	}
}

// Collect bitmask of GPRs mapped to exact catch-record base offset `8704` in `tc-ptrs`.
// local
func xavA64TcCrecMask(ks XaiIntList, tc XaiIntIntMap, acc int64) int64 {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xavA64TcCrecMask(
			alTail(ks),
			tc,
			func() any { if (alGet(tc, k) == 8704) { return (acc | xavBit(k)) }; return acc }(),
		)
	}
}

// Merge two AArch64 abstract states at a CFG join; fails closed when stack depth or frame status disagrees.
// local
func xavA64StMerge(a []any, b []any, fnName string, blk int64) (bool, []any, string) {
	if (!((alAt(a, 0) == alAt(b, 0)) &&
		alEq(alAt(a, 1), alAt(b, 1)) &&
		alEq(alAt(a, 2), alAt(b, 2)) &&
		(alAt(a, 3) == alAt(b, 3)))) {
		return nil, a, alCat(fnName, "@B", alStr(blk), ": stack/frame mismatch at CFG merge (sp=", alStr(alAt(a, 0)), " vs ", alStr(alAt(b, 0)), ", framed=", alStr(alAt(a, 1)), " vs ", alStr(alAt(b, 1)), ")")
	} else if alTruthy(xavA64StEqP(a, b)) {
		return true, a, ""
	} else {
		nu, num := func() any { if ((alAt(a, 7) & alAt(b, 7)) == 0) { return alValues(map[any]any{}, 0) }; return xavA64UbndMergeLoop(mapKeys(alAt(a, 6)), alAt(a, 6), alAt(b, 6), map[any]any{}, 0) }()
		crecA := (alAt(a, 19) | xavA64TcCrecMask(mapKeys(alAt(a, 14)), alAt(a, 14), 0))
		crecB := (alAt(b, 19) | xavA64TcCrecMask(mapKeys(alAt(b, 14)), alAt(b, 14), 0))
		ncrec := (crecA & crecB)
		notCrec := (ncrec ^ 2147483647)
		diffBm := (((alAt(a, 17) ^ alAt(b, 17)) | ((alAt(a, 18) ^ alAt(b, 18)) | (crecA ^ crecB))) & notCrec)
		unk0 := (((alAt(a, 16) | alAt(b, 16)) & notCrec) | diffBm)
		ntc, unk1 := xavA64PtrMergeA(mapKeys(alAt(a, 14)), alAt(a, 14), alAt(b, 14), ncrec, map[any]any{}, unk0)
		unk1b := (xavA64PtrOnlyBLoop(mapKeys(alAt(b, 14)), alAt(a, 14), unk1) & notCrec)
		nstk, unk2 := xavA64PtrMergeA(mapKeys(alAt(a, 15)), alAt(a, 15), alAt(b, 15), 0, map[any]any{}, unk1b)
		unk3 := xavA64PtrOnlyBLoop(mapKeys(alAt(b, 15)), alAt(a, 15), unk2)
		csSaves := func() any { if ((alLen(alAt(a, 5)) == 0) || (alLen(alAt(b, 5)) == 0)) { return map[any]any{} }; return xavA64MapEqInterLoop(mapKeys(alAt(a, 5)), alAt(a, 5), alAt(b, 5), map[any]any{}) }()
		hpPre := func() any { if ((alLen(alAt(a, 8)) == 0) || (alLen(alAt(b, 8)) == 0)) { return map[any]any{} }; return xavA64MapEqInterLoop(mapKeys(alAt(a, 8)), alAt(a, 8), alAt(b, 8), map[any]any{}) }()
		consts := func() any { if ((alLen(alAt(a, 13)) == 0) || (alLen(alAt(b, 13)) == 0)) { return map[any]any{} }; return xavA64MapEqInterLoop(mapKeys(alAt(a, 13)), alAt(a, 13), alAt(b, 13), map[any]any{}) }()
		hpRem := func() any { if (alAt(a, 10) < alAt(b, 10)) { return alAt(a, 10) }; return alAt(b, 10) }()
		sameX9s := ((alAt(a, 21) < 0) && (alAt(a, 21) == alAt(b, 21)))
		nx9s := func() any { if alTruthy(sameX9s) { return alAt(a, 21) }; return 0 }()
		nflags := func() any {
			fm := (alAt(a, 20) & alAt(b, 20))
			if alTruthy(sameX9s) {
				return fm
			} else {
				return (fm & (4 ^ 63))
			}
		}()
		return true, xavA64MkSt(
			alAt(a, 0),
			alAt(a, 1),
			alAt(a, 2),
			alAt(a, 3),
			(alAt(a, 4) | alAt(b, 4)),
			csSaves,
			nu,
			num,
			hpPre,
			(alAt(a, 9) & alAt(b, 9)),
			hpRem,
			(alAt(a, 11) & alAt(b, 11)),
			(alAt(a, 12) & alAt(b, 12)),
			consts,
			ntc,
			nstk,
			unk3,
			(alAt(a, 17) & alAt(b, 17)),
			(alAt(a, 18) & alAt(b, 18)),
			ncrec,
			nflags,
			nx9s,
		), ""
	}
}

// Return true when byte span `[elo, ehi)` is completely contained within audited public writable Thread-Context
// (`x28`) slots (Appendix B of docs/AIR.md: 200=extra-argc, 208=catch-top, 216=mv-count, 224=mv-marker,
// 232..263=mv-roots, 328=sandbox-fuel, 512..8703=extra-args [zero control/cap fields], 8704..8735=initial
// catch frame; FFI slots 70016/70024/70056 forbidden under --strict-unpriv). Rejects wide stores spilling out.
// local
func xavA64TcStoreSpanOkP(elo int64, ehi int64, strictP bool) bool {
	w := alWrap((ehi - elo))
	return (((w == 8) &&
			((elo == 200) ||
				(elo == 208) ||
				(elo == 216) ||
				(elo == 224) ||
				(elo == 328) ||
				((!alTruthy(strictP)) && ((elo == 70016) || (elo == 70024) || (elo == 70056))))) ||
		((elo >= 232) && (ehi <= 264) && ((elo & 7) == 0)) ||
		((elo >= 512) && (ehi <= 8704) && ((elo & 7) == 0)) ||
		((elo >= 8704) && (ehi <= 8736) && ((elo & 7) == 0)))
}

// Return true when byte offset `off` is a plain-data/GC-value Thread-Context (`x28`) load slot
// (any other TC load such as 0=base, 208=catch-top, 224=mv-marker, 504=stack-limit, 63424=arena-stack
// yields an internal pointer and must taint the loaded register into `unk-m`).
// local
func xavA64TcPlainLoadOffP(off int64) bool {
	return ((off == 144) ||
		(off == 152) ||
		(off == 160) ||
		(off == 168) ||
		(off == 200) ||
		(off == 216) ||
		((off >= 232) && (off <= 256)) ||
		((off >= 320) && (off < 400)) ||
		(off == 496) ||
		((off >= 512) && (off < 8704)) ||
		(off == 65496))
}

// Compute `[lo, hi)` byte bounds of a memory store relative to its base register, or `(values nil -1 0 0)`.
// local
func xavA64StoreSpan(ins []any) (bool, int64, int64, int64) {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stur-x"), alSym("str-x"), alSym("stur-d"), alSym("str-d"):
		o := nth(3, ins)
		return true, nth(2, ins), o, alWrap((o + 8))
	case alSym("stur-w"), alSym("str-w"), alSym("stur-s"), alSym("str-s"):
		o := nth(3, ins)
		return true, nth(2, ins), o, alWrap((o + 4))
	case alSym("stur-h"), alSym("str-h"):
		o := nth(3, ins)
		return true, nth(2, ins), o, alWrap((o + 2))
	case alSym("stur-b"), alSym("str-b"):
		o := nth(3, ins)
		return true, nth(2, ins), o, alWrap((o + 1))
	case alSym("stur-q"), alSym("str-q"):
		o := nth(3, ins)
		return true, nth(2, ins), o, alWrap((o + 16))
	case alSym("stp-off"), alSym("stp-d-off"):
		o := alWrap((8 * nth(4, ins)))
		return true, nth(3, ins), o, alWrap((o + 16))
	case alSym("stp-q-off"):
		o := alWrap((16 * nth(4, ins)))
		return true, nth(3, ins), o, alWrap((o + 32))
	case alSym("stp-pre"):
		o := alWrap((8 * nth(4, ins)))
		return true, nth(3, ins), o, alWrap((o + 16))
	default:
		return nil, -1, 0, 0
	}
}

// Return base register for an indexed or atomic store (`str-r*`, `stlr-*`, `stlxr-*`, LSE atomics), or -1.
// local
func xavA64DynStoreBase(ins []any) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"):
		return nth(2, ins)
	case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		return nth(3, ins)
	default:
		return -1
	}
}

// Return the bitmask of all GPRs (bits 0..30) currently holding TC/stack/catch/unknown pointer provenance.
// local
func xavA64MapBitmaskLoop(ks XaiIntList, acc int64) int64 {
	if (ks == nil) {
		return acc
	} else {
		r := alHead(ks)
		return xavA64MapBitmaskLoop(
			alTail(ks),
			func() any { if ((r >= 0) && (r < 31)) { return (acc | xavBit(r)) }; return acc }(),
		)
	}
}

// Return the bitmask of all GPRs (0..30) holding tracked or unknown TC/frame/stack/catch pointer provenance.
// local
func xavA64AllPtrMask(st []any) int64 {
	return (xavBit(28) | (xavBit(29) | (alAt(st, 16) | (alAt(st, 17) | (alAt(st, 18) | (alAt(st, 19) | (xavA64MapBitmaskLoop(mapKeys(alAt(st, 14)), 0) | xavA64MapBitmaskLoop(mapKeys(alAt(st, 15)), 0))))))))
}

// Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer into unchecked memory.
// local
func xavA64CheckPtrEscape(ins []any, st []any, base int64, lo int64, fnName string, idx int64) string {
	op := alHead(ins)
	vrm := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
			return xavA64RegBit(nth(2, ins), nil)
		default:
			return xavA64GprValReadMask(ins)
		}
	}()
	pm := xavA64AllPtrMask(st)
	esc := (vrm & pm)
	if (esc == 0) {
		return ""
	} else {
		tcPtrs := alAt(st, 14)
		crecM := alAt(st, 19)
		isTc := ((base == 28) || alHas(tcPtrs, base))
		tcOff := func() any { if alTruthy(isTc) { return alWrap((func() any { if (base == 28) { return 0 }; return alGet(tcPtrs, base) }() + lo)) }; return -1 }()
		isCrec := alOr(
			((base < 31) && (!((crecM & xavBit(base)) == 0))),
			func() any {
				return alAnd(isTc, func() any { return ((tcOff >= 8704) && (tcOff <= 8728)) })
			},
		)
		if alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) {
			return ""
		} else if (alEqual(ins, []any{alSym("stp-pre"), 9, 30, 31, -2}) && (!((alAt(st, 20) & 2) == 0))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isTc) &&
			(tcOff == 224) &&
			(alHas(alAt(st, 15), nth(1, ins)) || (nth(1, ins) == 29))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isTc) &&
			(tcOff == 208) &&
			((!(((crecM | alAt(st, 17)) & xavBit(nth(1, ins))) == 0)) ||
				(alHas(tcPtrs, nth(1, ins)) && (alGet(tcPtrs, nth(1, ins)) == 8704)))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isCrec) &&
			(((lo == 0) && (!((alAt(st, 17) & xavBit(nth(1, ins))) == 0))) ||
				((lo == 8) && (nth(1, ins) == 29)) ||
				((lo == 16) && alHas(alAt(st, 15), nth(1, ins))))) {
			return ""
		} else if (alEq(op, alSym("stp-off")) &&
			alTruthy(isCrec) &&
			(lo == 0) &&
			(nth(2, ins) == 29) &&
			(!((alAt(st, 17) & xavBit(nth(1, ins))) == 0))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": forbidden store escaping TC/frame/stack pointer to memory")
		}
	}
}

// Resolve a stack base register (`31`=SP, `29`=FP when framed, or `stk-ptrs`) to its entry-SP-relative offset.
// local
func xavA64StkBaseOff(base int64, st []any) (bool, int64) {
	if (base == 31) {
		return true, alAt(st, 0)
	} else if ((base == 29) && alTruthy(alAt(st, 1))) {
		return true, alAt(st, 3)
	} else if alHas(alAt(st, 15), base) {
		return true, alGet(alAt(st, 15), base)
	} else {
		return nil, 0
	}
}

// Marker value in `consts` (slot 13) of a register holding a local code label address from `adr-lbl` (a catch
// handler); a far-negative fixnum, so arithmetic with it never yields an accepted offset or size.
// local
func xavA64CodeLblMark() int64 {
	return -1152921504606846975
}

// True when register rt may be stored into catch record field f (byte offset): 0 the previous catch top (catch-top
// provenance), 8 the frame pointer x29, 16 a stack pointer, 24 a local code label (the handler).
// local
func xavA64CrecFieldOkP(rt int64, f int64, st []any) bool {
	if (f == 0) {
		return ((rt < 31) && (!((alAt(st, 17) & xavBit(rt)) == 0)))
	} else if (f == 8) {
		return (rt == 29)
	} else if (f == 16) {
		return alHas(alAt(st, 15), rt)
	} else if (f == 24) {
		return (alHas(alAt(st, 13), rt) && (alGet(alAt(st, 13), rt) == xavA64CodeLblMark()))
	} else {
		return nil
	}
}

// True when store ins writes catch record fields from field offset f only with verified values: one `str-x` field,
// or the `stp-off` {previous top, x29} head at field 0.
// local
func xavA64CrecStoreOkP(ins []any, f int64, st []any) bool {
	if alEq(alHead(ins), alSym("str-x")) {
		return xavA64CrecFieldOkP(nth(1, ins), f, st)
	} else if alEq(alHead(ins), alSym("stp-off")) {
		return ((f == 0) &&
			alTruthy(xavA64CrecFieldOkP(nth(1, ins), 0, st)) &&
			alTruthy(xavA64CrecFieldOkP(nth(2, ins), 8, st)))
	} else {
		return nil
	}
}

// True when a store to the catch top [x28 + 208] installs a verified catch record, restores a previous catch top or
// installs the TC initial catch frame (x28 + 8704).
// local
func xavA64CatchTopSrcOkP(ins []any, st []any) bool {
	rt := nth(1, ins)
	return (alEq(alHead(ins), alSym("str-x")) &&
		(rt < 31) &&
		((!(((alAt(st, 17) | alAt(st, 19)) & xavBit(rt)) == 0)) ||
			(alHas(alAt(st, 14), rt) && (alGet(alAt(st, 14), rt) == 8704))))
}

// Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, or `unk-m`
// for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, and pointer escape.
// local
func xavA64CheckStore(ins []any, st []any, strictP bool, fnName string, idx int64) string {
	op := alHead(ins)
	tcPtrs := alAt(st, 14)
	stkPtrs := alAt(st, 15)
	unkM := alAt(st, 16)
	crecM := alAt(st, 19)
	dbase := xavA64DynStoreBase(ins)
	if (dbase >= 0) {
		if ((dbase == 28) ||
			(dbase == 29) ||
			(dbase == 31) ||
			alHas(tcPtrs, dbase) ||
			alHas(stkPtrs, dbase) ||
			((dbase < 31) && (!(((unkM | (alAt(st, 17) | (alAt(st, 18) | crecM))) & xavBit(dbase)) == 0)))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden indexed/atomic store through frame/stack/TC base x", alStr(dbase))
		} else {
			return xavA64CheckPtrEscape(ins, st, dbase, 0, fnName, idx)
		}
	} else {
		isSt, base, lo, hi := xavA64StoreSpan(ins)
		if (!alTruthy(isSt)) {
			return ""
		} else {
			eEsc := xavA64CheckPtrEscape(ins, st, base, lo, fnName, idx)
			if (!(alEqual(eEsc, ""))) {
				return eEsc
			} else if alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) {
				return ""
			} else if (alEq(op, alSym("stp-pre")) && (base == 31)) {
				nsp := alWrap((alAt(st, 0) + lo))
				lim := func() any { if (alTruthy(alAt(st, 1)) || alTruthy(alAt(st, 2))) { return alAt(st, 3) }; return 0 }()
				if ((lo < 0) && ((nsp & 15) == 0) && (alWrap((nsp + 16)) <= lim)) {
					return ""
				} else {
					return alCat(fnName, "@", alStr(idx), ": unbalanced or out-of-frame stp-pre on sp")
				}
			} else if ((base == 31) || (base == 29) || alHas(stkPtrs, base)) {
				if ((base == 29) && (!(alTruthy(alAt(st, 1))))) {
					return alCat(fnName, "@", alStr(idx), ": store through x29 in unframed function")
				} else {
					_, boff := xavA64StkBaseOff(base, st)
					elo := alWrap((boff + lo))
					ehi := alWrap((boff + hi))
					lim := func() any { if (alTruthy(alAt(st, 1)) || alTruthy(alAt(st, 2))) { return alAt(st, 3) }; return 0 }()
					if ((base == 31) && (!((alAt(st, 0) & 15) == 0))) {
						return alCat(fnName, "@", alStr(idx), ": unaligned stack pointer sp on sp-relative store")
					} else if (elo < alAt(st, 0)) {
						return alCat(fnName, "@", alStr(idx), ": write below stack pointer sp at offset ", alStr(elo))
					} else if (ehi > lim) {
						return alCat(fnName, "@", alStr(idx), ": store overwrites saved x29/x30 or caller frame")
					} else {
						return ""
					}
				}
			} else if ((base == 28) || alHas(tcPtrs, base)) {
				boff := func() any { if (base == 28) { return 0 }; return alGet(tcPtrs, base) }()
				elo := alWrap((boff + lo))
				ehi := alWrap((boff + hi))
				if (!(alTruthy(xavA64TcStoreSpanOkP(elo, ehi, strictP)))) {
					return alCat(fnName, "@", alStr(idx), ": forbidden write to private TC slot [x28 + ", alStr(elo), "]")
				} else if ((elo < 8736) &&
					(ehi > 8704) &&
					(!(alTruthy(xavA64CrecStoreOkP(ins, alWrap((elo - 8704)), st))))) {
					return alCat(fnName, "@", alStr(idx), ": unverified catch record field store at [x28 + ", alStr(elo), "]")
				} else if ((elo < 216) &&
					(ehi > 208) &&
					((!(elo == 208)) || (!(ehi == 216)) || (!(alTruthy(xavA64CatchTopSrcOkP(ins, st)))))) {
					return alCat(fnName, "@", alStr(idx), ": catch top [x28 + 208] set to an unverified catch record")
				} else {
					return ""
				}
			} else if ((base < 31) && (!((crecM & xavBit(base)) == 0))) {
				if alTruthy(xavA64CrecStoreOkP(ins, lo, st)) {
					return ""
				} else {
					return alCat(fnName, "@", alStr(idx), ": unverified catch record field store at offset ", alStr(lo))
				}
			} else if ((base < 31) && (!(((unkM | (alAt(st, 17) | alAt(st, 18))) & xavBit(base)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": store through unknown-offset frame/TC pointer x", alStr(base))
			} else {
				return ""
			}
		}
	}
}

// Invalidate any callee-saved slot entry in `cs-saves` whose 8-byte slot overlaps `[lo, hi)` (except `keep1`/`keep2`).
// local
func xavA64InvalCsSlots(ks XaiIntList, cs XaiIntIntMap, lo int64, hi int64, keep1 int64, keep2 int64) XaiIntIntMap {
	if (ks == nil) {
		return cs
	} else {
		r := alHead(ks)
		off := alGet(cs, r)
		if ((!(r == keep1)) && (!(r == keep2)) && (off < hi) && (alWrap((off + 8)) > lo)) {
			return xavA64InvalCsSlots(alTail(ks), alDel(cs, r), lo, hi, keep1, keep2)
		} else {
			return xavA64InvalCsSlots(alTail(ks), cs, lo, hi, keep1, keep2)
		}
	}
}

// Update callee-saved `(cs-dirty, cs-saves)` across one instruction in unified entry-SP-relative coordinates
// (covering `x29`, `sp`, and derived `stk-ptrs` saves, reloads, and clobbering stores).
// local
func xavA64StepCs(ins []any, st []any, wmask int64) (int64, XaiIntIntMap) {
	op := alHead(ins)
	dirty := alAt(st, 4)
	saves := alAt(st, 5)
	if (alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) {
		isStk, boff := xavA64StkBaseOff(nth(2, ins), st)
		if (!alTruthy(isStk)) {
			return dirty, saves
		} else {
			rt := nth(1, ins)
			off := alWrap((boff + nth(3, ins)))
			isSave := ((rt >= 19) && (rt <= 25) && ((dirty & xavBit(alWrap((rt - 19)))) == 0))
			s1 := xavA64InvalCsSlots(
				mapKeys(saves),
				saves,
				off,
				alWrap((off + 8)),
				func() any { if alTruthy(isSave) { return rt }; return -1 }(),
				-1,
			)
			return dirty, func() any { if alTruthy(isSave) { return alPut(s1, rt, off) }; return s1 }()
		}
	} else if alEq(op, alSym("stp-off")) {
		isStk, boff := xavA64StkBaseOff(nth(3, ins), st)
		if (!alTruthy(isStk)) {
			return dirty, saves
		} else {
			r1 := nth(1, ins)
			r2 := nth(2, ins)
			off := alWrap((boff + alWrap((8 * nth(4, ins)))))
			s1Ok := ((r1 >= 19) && (r1 <= 25) && ((dirty & xavBit(alWrap((r1 - 19)))) == 0))
			s2Ok := ((r2 >= 19) && (r2 <= 25) && ((dirty & xavBit(alWrap((r2 - 19)))) == 0))
			s0 := xavA64InvalCsSlots(
				mapKeys(saves),
				saves,
				off,
				alWrap((off + 16)),
				func() any { if alTruthy(s1Ok) { return r1 }; return -1 }(),
				func() any { if alTruthy(s2Ok) { return r2 }; return -1 }(),
			)
			s1 := func() any { if alTruthy(s1Ok) { return alPut(s0, r1, off) }; return s0 }()
			s2 := func() any { if alTruthy(s2Ok) { return alPut(s1, r2, alWrap((off + 8))) }; return s1 }()
			return dirty, s2
		}
	} else if (alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) {
		rt := nth(1, ins)
		isStk, boff := xavA64StkBaseOff(nth(2, ins), st)
		if (alTruthy(isStk) && (rt >= 19) && (rt <= 25)) {
			b := xavBit(alWrap((rt - 19)))
			off := alWrap((boff + nth(3, ins)))
			if (alHas(saves, rt) && (alGet(saves, rt) == off)) {
				return (dirty & (b ^ 127)), saves
			} else {
				return (dirty | b), saves
			}
		} else {
			return (dirty | (alShr(wmask, 19) & 127)), saves
		}
	} else if alEq(op, alSym("ldp-off")) {
		isStk, boff := xavA64StkBaseOff(nth(3, ins), st)
		if (!alTruthy(isStk)) {
			return (dirty | (alShr(wmask, 19) & 127)), saves
		} else {
			r1 := nth(1, ins)
			r2 := nth(2, ins)
			off := alWrap((boff + alWrap((8 * nth(4, ins)))))
			d1 := func() any {
				if ((r1 >= 19) && (r1 <= 25)) {
					b := xavBit(alWrap((r1 - 19)))
					if (alHas(saves, r1) && (alGet(saves, r1) == off)) {
						return (dirty & (b ^ 127))
					} else {
						return (dirty | b)
					}
				} else {
					return dirty
				}
			}()
			d2 := func() any {
				if ((r2 >= 19) && (r2 <= 25)) {
					b := xavBit(alWrap((r2 - 19)))
					if (alHas(saves, r2) && (alGet(saves, r2) == alWrap((off + 8)))) {
						return (d1 & (b ^ 127))
					} else {
						return (d1 | b)
					}
				} else {
					return d1
				}
			}()
			return d2, saves
		}
	} else {
		isSt, base, lo, hi := xavA64StoreSpan(ins)
		isStk, boff := func() any { if alTruthy(isSt) { return xavA64StkBaseOff(base, st) }; return alValues(nil, 0) }()
		s1 := func() any { if alTruthy(isStk) { return xavA64InvalCsSlots(mapKeys(saves), saves, alWrap((boff + lo)), alWrap((boff + hi)), -1, -1) }; return saves }()
		csW := (alShr(wmask, 19) & 127)
		return (dirty | csW), s1
	}
}

// Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
// local
func xavA64TcBaseOff(base int64, tcPtrs XaiIntIntMap) (bool, int64) {
	if (base == 28) {
		return true, 0
	} else if alHas(tcPtrs, base) {
		return true, alGet(tcPtrs, base)
	} else {
		return nil, 0
	}
}

// Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
// `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
// local
func xavA64CheckReservedWrites(ins []any, st []any, wmask int64, strictP bool, fnName string, idx int64) (string, int64) {
	op := alHead(ins)
	hpRem := alAt(st, 10)
	consts := alAt(st, 13)
	tcPtrs := alAt(st, 14)
	flags := alAt(st, 20)
	if (!((wmask & xavBit(18)) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": forbidden write to platform register x18"), 0
	} else if (!((wmask & xavBit(28)) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": forbidden modification of TC register x28"), 0
	} else if (!((wmask & xavBit(26)) == 0)) {
		if ((!alTruthy(strictP)) &&
			(alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) &&
			(nth(1, ins) == 26)) {
			isTc, toff := xavA64TcBaseOff(nth(2, ins), tcPtrs)
			if (alTruthy(isTc) && (alWrap((toff + nth(3, ins))) == 70024)) {
				return "", 0
			} else {
				return alCat(fnName, "@", alStr(idx), ": forbidden modification of heap-limit register x26"), 0
			}
		} else {
			return alCat(fnName, "@", alStr(idx), ": forbidden modification of heap-limit register x26"), 0
		}
	} else if (!((wmask & xavBit(27)) == 0)) {
		if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) &&
			(nth(1, ins) == 27) &&
			(nth(2, ins) == 27)) {
			step := func() any { if alEq(op, alSym("add-i12")) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
			if ((step <= 0) || (!((step & 7) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": unaligned or non-positive heap pointer bump on x27"), 0
			} else if (step > hpRem) {
				return alCat(fnName, "@", alStr(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0
			} else {
				return "", alWrap((hpRem - step))
			}
		} else if ((alEq(op, alSym("add-r")) || alEq(op, alSym("add-ext"))) &&
			(nth(1, ins) == 27) &&
			(nth(2, ins) == 27) &&
			alHas(consts, nth(3, ins))) {
			step := alGet(consts, nth(3, ins))
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0
			}
		} else if (alEq(op, alSym("mov-rr")) &&
			(nth(1, ins) == 27) &&
			(nth(2, ins) < 31) &&
			(!((alAt(st, 9) & xavBit(nth(2, ins))) == 0))) {
			return "", 0
		} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) &&
			(nth(1, ins) == 27) &&
			(nth(2, ins) == 0) &&
			(!((flags & 1) == 0))) {
			step := func() any { if alEq(op, alSym("add-i12")) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0
			}
		} else if (alEq(op, alSym("add-r")) &&
			(nth(1, ins) == 27) &&
			(nth(2, ins) == 0) &&
			(!((flags & 1) == 0)) &&
			alHas(consts, nth(3, ins))) {
			step := alGet(consts, nth(3, ins))
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0
			}
		} else if ((!alTruthy(strictP)) &&
			(alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) &&
			(nth(1, ins) == 27)) {
			isTc, toff := xavA64TcBaseOff(nth(2, ins), tcPtrs)
			if (alTruthy(isTc) && (alWrap((toff + nth(3, ins))) == 70016)) {
				return "", 0
			} else {
				return alCat(fnName, "@", alStr(idx), ": corrupted heap pointer x27"), 0
			}
		} else {
			return alCat(fnName, "@", alStr(idx), ": corrupted heap pointer x27"), 0
		}
	} else {
		if (alEq(op, alSym("bl")) && alEqual(nth(1, ins), "rt_alloc")) {
			return "", func() any { if (alHas(consts, 0) && (alGet(consts, 0) > 0)) { return alGet(consts, 0) }; return 0 }()
		} else if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
			return "", 0
		} else {
			return "", hpRem
		}
	}
}

// Advance per-GPR unsigned upper bounds `(ubnds, um)` across one AArch64 instruction.
// local
func xavA64StepUbnds(ins []any, ubnds XaiIntIntMap, um int64, wmask int64) (XaiIntIntMap, int64) {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"):
		rd := nth(1, ins)
		imm := nth(2, ins)
		hw := nth(3, ins)
		if ((rd < 31) && (hw == 0)) {
			return alPut(ubnds, rd, alWrap((imm + 1))), (um | xavBit(rd))
		} else {
			return xavA64UbndKill(ubnds, um, wmask)
		}
	case alSym("mov-rr"):
		rd := nth(1, ins)
		rn := nth(2, ins)
		if ((rd < 31) && (rn < 31) && (!((um & xavBit(rn)) == 0))) {
			return alPut(ubnds, rd, alGet(ubnds, rn)), (um | xavBit(rd))
		} else {
			return xavA64UbndKill(ubnds, um, wmask)
		}
	case alSym("and-bm"):
		rd := nth(1, ins)
		immr := nth(3, ins)
		imms := nth(4, ins)
		if ((rd < 31) && (immr == 0) && (imms >= 0) && (imms <= 30)) {
			return alPut(ubnds, rd, alWrap(alShl(1, alWrap((imms + 1))))), (um | xavBit(rd))
		} else {
			return xavA64UbndKill(ubnds, um, wmask)
		}
	case alSym("ubfm"):
		rd := nth(1, ins)
		immr := nth(3, ins)
		imms := nth(4, ins)
		if ((rd < 31) && (imms == 63) && (immr >= 33)) {
			return alPut(ubnds, rd, alWrap(alShl(1, alWrap((64 - immr))))), (um | xavBit(rd))
		} else if ((rd < 31) && (imms >= immr) && (alWrap((imms - immr)) <= 30)) {
			return alPut(ubnds, rd, alWrap(alShl(1, alWrap((alWrap((imms - immr)) + 1))))), (um | xavBit(rd))
		} else {
			return xavA64UbndKill(ubnds, um, wmask)
		}
	case alSym("ldr-b"), alSym("ldur-b"), alSym("ldr-rb"):
		rd := nth(1, ins)
		if (rd < 31) {
			return alPut(ubnds, rd, 256), (um | xavBit(rd))
		} else {
			return ubnds, um
		}
	case alSym("ldr-h"), alSym("ldur-h"), alSym("ldr-rh"):
		rd := nth(1, ins)
		if (rd < 31) {
			return alPut(ubnds, rd, 65536), (um | xavBit(rd))
		} else {
			return ubnds, um
		}
	case alSym("cset"):
		rd := nth(1, ins)
		if (rd < 31) {
			return alPut(ubnds, rd, 2), (um | xavBit(rd))
		} else {
			return ubnds, um
		}
	default:
		return xavA64UbndKill(ubnds, um, wmask)
	}
}

// Advance tracked small GPR constants `consts` (used for large `sub-ext sp` and `add-r x27` checks).
// local
func xavA64StepConsts(ins []any, consts XaiIntIntMap, wmask int64) XaiIntIntMap {
	op := alHead(ins)
	if (alEq(op, alSym("adr-lbl")) && (nth(1, ins) < 31) && alTruthy(xavA64LocalLblP(nth(2, ins)))) {
		return alNarrow[XaiIntIntMap](alPut(consts, nth(1, ins), xavA64CodeLblMark()))
	} else if (alEq(op, alSym("movz")) && (nth(1, ins) < 31)) {
		rd := nth(1, ins)
		imm := nth(2, ins)
		hw := nth(3, ins)
		if (hw <= 2) {
			return alNarrow[XaiIntIntMap](alPut(consts, rd, alWrap(alShl(imm, alWrap((hw * 16))))))
		} else {
			return alNarrow[XaiIntIntMap](alDel(consts, rd))
		}
	} else if (alEq(op, alSym("movk")) &&
		(nth(1, ins) < 31) &&
		alHas(consts, nth(1, ins)) &&
		(nth(3, ins) <= 2)) {
		rd := nth(1, ins)
		imm := nth(2, ins)
		sh := alWrap((nth(3, ins) * 16))
		old := alGet(consts, rd)
		cleared := (old & (alWrap(alShl(65535, sh)) ^ 281474976710655))
		return alNarrow[XaiIntIntMap](alPut(consts, rd, (cleared | alWrap(alShl(imm, sh)))))
	} else if (alEq(op, alSym("mov-rr")) &&
		(nth(1, ins) < 31) &&
		(nth(2, ins) < 31) &&
		alHas(consts, nth(2, ins))) {
		return alNarrow[XaiIntIntMap](alPut(consts, nth(1, ins), alGet(consts, nth(2, ins))))
	} else {
		return xavA64DelMaskLoop(consts, wmask, 0)
	}
}

// Advance stack/frame fields `(sp-off framed fp-saved fp-off)` and check `x29`/`x30`/`sp` invariants.
// local
func xavA64StepFrame(ins []any, st []any, wmask int64, fnName string, idx int64, nextBrk bool) (bool, int64, bool, bool, int64, string) {
	op := alHead(ins)
	sp := alAt(st, 0)
	fr := alAt(st, 1)
	fps := alAt(st, 2)
	fpo := alAt(st, 3)
	consts := alAt(st, 13)
	if alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) {
		if (alTruthy(fr) || alTruthy(fps)) {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": nested stp-pre x29/x30 while frame is active")
		} else {
			return true, alWrap((sp - 16)), nil, true, alWrap((sp - 16)), ""
		}
	} else if (alEq(op, alSym("stp-pre")) && (nth(3, ins) == 31)) {
		d := alWrap((8 * nth(4, ins)))
		if ((d < 0) && ((d & 15) == 0)) {
			return true, alWrap((sp + d)), fr, fps, fpo, ""
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unaligned or non-negative stp-pre on sp")
		}
	} else if alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2}) {
		if (alTruthy(fps) && (sp == fpo)) {
			return true, alWrap((sp + 16)), nil, nil, 0, ""
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unbalanced ldp-post x29/x30 (fps=", alStr(fps), " sp=", alStr(sp), " fp=", alStr(fpo), ")")
		}
	} else if (alEq(op, alSym("ldp-post")) && (nth(3, ins) == 31)) {
		d := alWrap((8 * nth(4, ins)))
		nsp := alWrap((sp + d))
		if ((!((wmask & (xavBit(29) | xavBit(30))) == 0)) &&
			(!(alEqual(ins, []any{alSym("ldp-post"), 9, 30, 31, 2}) &&
				(!((alAt(st, 20) & 4) == 0)) &&
				(alAt(st, 21) < 0) &&
				(sp == alAt(st, 21))))) {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": ldp-post reloads x29/x30 from an unverified stack slot")
		} else if ((d > 0) &&
			((d & 15) == 0) &&
			(nsp <= func() any { if (alTruthy(fr) || alTruthy(fps)) { return fpo }; return 0 }())) {
			return true, nsp, fr, fps, fpo, ""
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unbalanced ldp-post on sp")
		}
	} else if alEqual(ins, []any{alSym("mov-rr"), 29, 31}) {
		if (alTruthy(fps) && (!alTruthy(fr)) && (sp == fpo)) {
			return true, sp, true, true, fpo, ""
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": corrupted frame pointer x29 setup")
		}
	} else if alEqual(ins, []any{alSym("mov-rr"), 31, 29}) {
		if alTruthy(fr) {
			return true, fpo, fr, fps, fpo, ""
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": mov sp, x29 without active frame")
		}
	} else if (alEq(op, alSym("mov-rr")) && (nth(1, ins) == 31)) {
		return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": untracked modification of sp")
	} else if ((alEq(op, alSym("sub-i")) ||
			alEq(op, alSym("sub-i12")) ||
			alEq(op, alSym("add-i")) ||
			alEq(op, alSym("add-i12"))) &&
		(nth(1, ins) == 31)) {
		if (!(nth(2, ins) == 31)) {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": sp set from non-sp base register")
		} else {
			mag := func() any { if (alEq(op, alSym("sub-i12")) || alEq(op, alSym("add-i12"))) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
			nsp := func() any { if (alEq(op, alSym("sub-i")) || alEq(op, alSym("sub-i12"))) { return alWrap((sp - mag)) }; return alWrap((sp + mag)) }()
			if (!((nsp & 15) == 0)) {
				return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unaligned stack pointer sp (", alStr(nsp), ")")
			} else if (nsp > func() any { if (alTruthy(fr) || alTruthy(fps)) { return fpo }; return 0 }()) {
				return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": stack pointer sp raised above frame base")
			} else {
				return true, nsp, fr, fps, fpo, ""
			}
		}
	} else if ((alEq(op, alSym("sub-ext")) || alEq(op, alSym("add-ext"))) && (nth(1, ins) == 31)) {
		if ((nth(2, ins) == 31) && alHas(consts, nth(3, ins))) {
			mag := alGet(consts, nth(3, ins))
			nsp := func() any { if alEq(op, alSym("sub-ext")) { return alWrap((sp - mag)) }; return alWrap((sp + mag)) }()
			if ((mag > 0) &&
				((nsp & 15) == 0) &&
				(nsp <= func() any { if (alTruthy(fr) || alTruthy(fps)) { return fpo }; return 0 }())) {
				return true, nsp, fr, fps, fpo, ""
			} else {
				return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unaligned or out-of-range sp ext adjustment")
			}
		} else {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unknown dynamic sp adjustment")
		}
	} else if (!((wmask & xavBit(29)) == 0)) {
		return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": corrupted frame pointer x29")
	} else if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
		noreturnTrap := alAnd(
			alEq(op, alSym("bl")),
			func() any {
				return alAnd(xavA64TrapLblP(nth(1, ins)), func() any { return nextBrk })
			},
		)
		if (!((sp & 15) == 0)) {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": unaligned stack pointer sp at call")
		} else if ((!alTruthy(fps)) && (!alTruthy(noreturnTrap))) {
			return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": call clobbers unsaved link register x30")
		} else {
			return true, sp, fr, fps, fpo, ""
		}
	} else if (!((wmask & xavBit(30)) == 0)) {
		return nil, sp, fr, fps, fpo, alCat(fnName, "@", alStr(idx), ": corrupted link register x30")
	} else {
		return true, sp, fr, fps, fpo, ""
	}
}

// Check function exit invariants at `ret`, non-trap tail-`b`, or closure tail-`br`.
// local
func xavA64CheckExit(st []any, fnName string, idx int64, what string) string {
	if (alTruthy(alAt(st, 1)) || alTruthy(alAt(st, 2))) {
		return alCat(fnName, "@", alStr(idx), ": ", what, " with unbalanced x29/x30 frame still active")
	} else if (!(alAt(st, 0) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": ", what, " with unbalanced stack pointer sp (", alStr(alAt(st, 0)), ")")
	} else if (!(alAt(st, 4) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": ", what, " with unrestored callee-saved register(s) mask=", alStr(alAt(st, 4)))
	} else {
		return ""
	}
}

// Advance exact `tc-ptrs`, `stk-ptrs` (unified entry-SP-relative, framed or unframed), `unk-m`, and catch-record
// provenance `(ctop-m, ccand-m, crec-m)` using a strict whitelist: ANY non-whitelisted op reading a pointer value
// taints its written GPRs into `unk-m`, and non-plain TC loads taint their destination into `unk-m`.
// local
func xavA64StepPtrs(ins []any, st []any, wmask int64, framed bool, spOff int64, fpOff int64) (XaiIntIntMap, XaiIntIntMap, int64, int64, int64, int64) {
	op := alHead(ins)
	keep := (wmask ^ 2147483647)
	tcIn := alAt(st, 14)
	stkIn := alAt(st, 15)
	unkIn := alAt(st, 16)
	ctopIn := alAt(st, 17)
	ccandIn := alAt(st, 18)
	crecIn := alAt(st, 19)
	tc0 := alPut(xavA64DelMaskLoop(tcIn, wmask, 0), 28, 0)
	stk0 := xavA64DelMaskLoop(stkIn, wmask, 0)
	unk0 := (unkIn & keep)
	ctop0 := (ctopIn & keep)
	ccand0 := (ccandIn & keep)
	crec0 := (crecIn & keep)
	consts := alAt(st, 13)
	rd := func() any { if (pairp(alTail(ins)) && alTruthy(fixnump(nth(1, ins)))) { return nth(1, ins) }; return -1 }()
	rbit := func() any { if ((rd >= 0) && (rd < 31)) { return xavBit(rd) }; return 0 }()
	if (alEqual(ins, []any{alSym("ldp-post"), 9, 30, 31, 2}) &&
		(!((alAt(st, 20) & 4) == 0)) &&
		(alAt(st, 21) < 0) &&
		(alAt(st, 0) == alAt(st, 21))) {
		return tc0, stk0, (unk0 | xavBit(9)), (ctop0 | xavBit(9)), ccand0, crec0
	} else if ((alEq(op, alSym("ldr-x")) ||
			alEq(op, alSym("ldur-x")) ||
			alEq(op, alSym("ldr-w")) ||
			alEq(op, alSym("ldur-w")) ||
			alEq(op, alSym("ldrsw-x")) ||
			alEq(op, alSym("ldursw-x")) ||
			alEq(op, alSym("ldr-h")) ||
			alEq(op, alSym("ldur-h")) ||
			alEq(op, alSym("ldrsh-x")) ||
			alEq(op, alSym("ldursh-x")) ||
			alEq(op, alSym("ldr-b")) ||
			alEq(op, alSym("ldur-b")) ||
			alEq(op, alSym("ldrsb-x")) ||
			alEq(op, alSym("ldursb-x"))) &&
		(rbit > 0)) {
		isTc, toff := xavA64TcBaseOff(nth(2, ins), tcIn)
		if ((!alTruthy(isTc)) &&
			alEq(op, alSym("ldr-x")) &&
			(nth(3, ins) == 0) &&
			(nth(2, ins) < 31) &&
			(!(((ctopIn | crecIn) & xavBit(nth(2, ins))) == 0))) {
			return tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0
		} else if (!alTruthy(isTc)) {
			return tc0, stk0, unk0, ctop0, ccand0, crec0
		} else if (alEq(op, alSym("ldr-x")) && (alWrap((toff + nth(3, ins))) == 208)) {
			return tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0
		} else if alTruthy(xavA64TcPlainLoadOffP(alWrap((toff + nth(3, ins))))) {
			return tc0, stk0, unk0, ctop0, ccand0, crec0
		} else {
			return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
		}
	} else if ((alEq(op, alSym("ldp-off")) || alEq(op, alSym("ldp-post"))) &&
		((nth(3, ins) == 28) || alHas(tcIn, nth(3, ins)))) {
		return tc0, stk0, (unk0 | wmask), ctop0, ccand0, crec0
	} else if ((wmask & 2147483647) == 0) {
		return tc0, stk0, unk0, ctop0, ccand0, crec0
	} else if (alEq(op, alSym("mov-rr")) && (rbit > 0)) {
		rn := nth(2, ins)
		if (rn == 28) {
			return alPut(tc0, rd, 0), stk0, unk0, ctop0, ccand0, crec0
		} else if alHas(tcIn, rn) {
			return alPut(tc0, rd, alGet(tcIn, rn)), stk0, unk0, ctop0, ccand0, crec0
		} else if (alTruthy(framed) && (rn == 29)) {
			return tc0, alPut(stk0, rd, fpOff), unk0, ctop0, ccand0, crec0
		} else if (rn == 29) {
			return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
		} else if (rn == 31) {
			return tc0, alPut(stk0, rd, spOff), unk0, ctop0, ccand0, crec0
		} else if alHas(stkIn, rn) {
			return tc0, alPut(stk0, rd, alGet(stkIn, rn)), unk0, ctop0, ccand0, crec0
		} else if ((rn < 31) && (!((crecIn & xavBit(rn)) == 0))) {
			return tc0, stk0, unk0, ctop0, ccand0, (crec0 | rbit)
		} else if ((rn < 31) && (!((ctopIn & xavBit(rn)) == 0))) {
			return tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0
		} else if ((rn < 31) && (!((ccandIn & xavBit(rn)) == 0))) {
			return tc0, stk0, (unk0 | rbit), ctop0, (ccand0 | rbit), crec0
		} else if ((rn < 31) && (!((unkIn & xavBit(rn)) == 0))) {
			return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
		} else {
			return tc0, stk0, unk0, ctop0, ccand0, crec0
		}
	} else if ((alEq(op, alSym("add-i")) ||
			alEq(op, alSym("add-i12")) ||
			alEq(op, alSym("sub-i")) ||
			alEq(op, alSym("sub-i12"))) &&
		(rbit > 0)) {
		rn := nth(2, ins)
		mag := func() any { if (alEq(op, alSym("add-i12")) || alEq(op, alSym("sub-i12"))) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
		delta := func() any { if (alEq(op, alSym("sub-i")) || alEq(op, alSym("sub-i12"))) { return alWrap((0 - mag)) }; return mag }()
		if ((rn == 28) || alHas(tcIn, rn)) {
			return alPut(tc0, rd, alWrap((func() any { if (rn == 28) { return 0 }; return alGet(tcIn, rn) }() + delta))), stk0, unk0, ctop0, ccand0, crec0
		} else if ((alTruthy(framed) && (rn == 29)) || (rn == 31) || alHas(stkIn, rn)) {
			bo := func() any {
				if (rn == 29) {
					return fpOff
				} else if (rn == 31) {
					return spOff
				} else {
					return alGet(stkIn, rn)
				}
			}()
			return tc0, alPut(stk0, rd, alWrap((bo + delta))), unk0, ctop0, ccand0, crec0
		} else if (alEq(op, alSym("add-i")) && (delta == 32) && (rn < 31) && (!((ctopIn & xavBit(rn)) == 0))) {
			return tc0, stk0, (unk0 | rbit), ctop0, (ccand0 | rbit), crec0
		} else if ((rn == 29) || ((rn < 31) && (!(((unkIn | (ctopIn | (ccandIn | crecIn))) & xavBit(rn)) == 0)))) {
			return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
		} else {
			return tc0, stk0, unk0, ctop0, ccand0, crec0
		}
	} else if ((alEq(op, alSym("add-r")) ||
			alEq(op, alSym("sub-r")) ||
			alEq(op, alSym("add-ext")) ||
			alEq(op, alSym("sub-ext"))) &&
		(rbit > 0)) {
		rn := nth(2, ins)
		rm := nth(3, ins)
		isSub := (alEq(op, alSym("sub-r")) || alEq(op, alSym("sub-ext")))
		hasC := alHas(consts, rm)
		delta := func() any { if alTruthy(hasC) { return func() any { if alTruthy(isSub) { return alWrap((0 - alGet(consts, rm))) }; return alGet(consts, rm) }() }; return 0 }()
		pm := (xavA64AllPtrMask(st) | func() any { if (alEq(op, alSym("add-ext")) || alEq(op, alSym("sub-ext"))) { return xavBit(31) }; return 0 }())
		rmPtr := ((rm < 31) && (!((pm & xavBit(rm)) == 0)))
		if ((!alTruthy(rmPtr)) && ((rn == 28) || alHas(tcIn, rn))) {
			if alTruthy(hasC) {
				return alPut(tc0, rd, alWrap((func() any { if (rn == 28) { return 0 }; return alGet(tcIn, rn) }() + delta))), stk0, unk0, ctop0, ccand0, crec0
			} else {
				return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
			}
		} else if ((!alTruthy(rmPtr)) &&
			((alTruthy(framed) && (rn == 29)) ||
				((alEq(op, alSym("add-ext")) || alEq(op, alSym("sub-ext"))) && (rn == 31)) ||
				alHas(stkIn, rn))) {
			if alTruthy(hasC) {
				bo := func() any {
					if (rn == 29) {
						return fpOff
					} else if (rn == 31) {
						return spOff
					} else {
						return alGet(stkIn, rn)
					}
				}()
				return tc0, alPut(stk0, rd, alWrap((bo + delta))), unk0, ctop0, ccand0, crec0
			} else {
				return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
			}
		} else if (!((xavA64GprValReadMask(ins) & pm) == 0)) {
			return tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0
		} else {
			return tc0, stk0, unk0, ctop0, ccand0, crec0
		}
	} else {
		pm := (xavA64AllPtrMask(st) | xavBit(31))
		readsPtr := (!((xavA64GprValReadMask(ins) & pm) == 0))
		return tc0, stk0, func() any { if alTruthy(readsPtr) { return (unk0 | (wmask & 2147483647)) }; return unk0 }(), ctop0, ccand0, crec0
	}
}

// Advance `hp-pre` (`r -> exact positive byte delta above x27`, or `-1` for dynamic size); clears completely
// whenever `x27` or `x26` is modified so stale pre-bump sums cannot re-lift `hp-rem`.
// local
func xavA64StepHpPre(ins []any, hpPre XaiIntIntMap, consts XaiIntIntMap, wmask int64) XaiIntIntMap {
	if (!((wmask & (xavBit(27) | xavBit(26))) == 0)) {
		return map[any]any{}
	} else {
		op := alHead(ins)
		hp0 := xavA64DelMaskLoop(hpPre, wmask, 0)
		rd := func() any { if (pairp(alTail(ins)) && alTruthy(fixnump(nth(1, ins)))) { return nth(1, ins) }; return -1 }()
		if ((rd < 0) || (rd >= 31)) {
			return hp0
		} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) && (nth(2, ins) == 27)) {
			d := func() any { if alEq(op, alSym("add-i12")) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
			if (d > 0) {
				return alNarrow[XaiIntIntMap](alPut(hp0, rd, d))
			} else {
				return hp0
			}
		} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) && alHas(hpPre, nth(2, ins))) {
			b := alGet(hpPre, nth(2, ins))
			d := func() any { if alEq(op, alSym("add-i12")) { return alWrap((nth(3, ins) * 4096)) }; return nth(3, ins) }()
			if ((b > 0) && (d > 0)) {
				return alNarrow[XaiIntIntMap](alPut(hp0, rd, alWrap((b + d))))
			} else {
				return alNarrow[XaiIntIntMap](alPut(hp0, rd, -1))
			}
		} else if ((alEq(op, alSym("add-r")) || alEq(op, alSym("add-ext"))) && (nth(2, ins) == 27)) {
			rm := nth(3, ins)
			if (alHas(consts, rm) && (alGet(consts, rm) > 0)) {
				return alNarrow[XaiIntIntMap](alPut(hp0, rd, alGet(consts, rm)))
			} else {
				return alNarrow[XaiIntIntMap](alPut(hp0, rd, -1))
			}
		} else {
			return hp0
		}
	}
}

// Check per-instruction policy rules (calls, indirect calls, `adr-lbl`/`adr-str-x`, and FP/SIMD pointer escape).
// local
func xavA64CheckInstPolicy(ins []any, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64) string {
	op := alHead(ins)
	if alEq(op, alSym("bl")) {
		return xavA64TargetPolicyErr(nth(1, ins), fnEntries, strictP, fnName, idx)
	} else if alEq(op, alSym("blr")) {
		if (!((alAt(st, 12) & xavBit(nth(1, ins))) == 0)) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": unvalidated indirect call blr x", alStr(nth(1, ins)))
		}
	} else if (alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adr-lbl-add"))) {
		return xavA64AdrPolicyErr(nth(2, ins), fnEntries, localLbls, strictP, fnName, idx)
	} else if alEq(op, alSym("adr-str-x")) {
		glbl := nth(3, ins)
		if (!(stringp(glbl) &&
			(alTruthy(xavStrStartsWithP(glbl, "xglb_")) || alTruthy(xavStrStartsWithP(glbl, "xpc_"))))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden adr-str-x to non-global/counter label: ", alStr(glbl))
		} else if (!((xavA64GprValReadMask(ins) & xavA64AllPtrMask(st)) == 0)) {
			return alCat(fnName, "@", alStr(idx), ": forbidden adr-str-x escaping TC/frame/stack pointer to global: ", glbl)
		} else {
			return ""
		}
	} else if (alEq(op, alSym("fmov-dx")) ||
		alEq(op, alSym("fmov-sx")) ||
		alEq(op, alSym("scvtf-dx")) ||
		alEq(op, alSym("v-dup-gpr"))) {
		if (!((xavA64GprValReadMask(ins) & xavA64AllPtrMask(st)) == 0)) {
			return alCat(fnName, "@", alStr(idx), ": forbidden move of TC/frame/stack pointer into FP/SIMD register")
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Update saved catch-top spill tracking `(flags, x9-save-sp)` across one instruction, invalidating `x9-save-sp`
// if any stack store overlaps `[x9-save-sp, x9-save-sp + 16)` or if `sp` rises above it.
// local
func xavA64StepX9Save(ins []any, st []any, wmask int64, nsp int64, f1 int64) (int64, int64) {
	x9s := alAt(st, 21)
	if (alEqual(ins, []any{alSym("stp-pre"), 9, 30, 31, -2}) && (!((f1 & 2) == 0))) {
		return (f1 | 4), nsp
	} else if (alEqual(ins, []any{alSym("ldp-post"), 9, 30, 31, 2}) &&
		(!((f1 & 4) == 0)) &&
		(x9s < 0) &&
		(alAt(st, 0) == x9s)) {
		return ((f1 & (4 ^ 63)) | 2), 0
	} else {
		fW9 := func() any { if (!((wmask & xavBit(9)) == 0)) { return (f1 & (2 ^ 63)) }; return f1 }()
		clob := func() any {
			if (x9s >= 0) {
				return nil
			} else {
				return alOr(
					(nsp > x9s),
					func() any {
						return func() any {
							isSt, base, lo, hi := xavA64StoreSpan(ins)
							if (!alTruthy(isSt)) {
								return nil
							} else {
								isStk, boff := xavA64StkBaseOff(base, st)
								return alAnd(
									isStk,
									func() any {
										return ((alWrap((boff + lo)) < alWrap((x9s + 16))) && (alWrap((boff + hi)) > x9s))
									},
								)
							}
						}()
					},
				)
			}
		}()
		if alTruthy(clob) {
			return (fW9 & (4 ^ 63)), 0
		} else {
			return fW9, x9s
		}
	}
}

// Step one non-branch AArch64 instruction (including `bl`/`blr`), returning `(values ok next-st err)`.
// local
func xavA64StepInst(ins []any, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64, nextBrk bool) (bool, []any, string) {
	op := alHead(ins)
	wmask := xavA64GprWriteMask(ins)
	eSt := xavA64CheckStore(ins, st, strictP, fnName, idx)
	if (!(alEqual(eSt, ""))) {
		return nil, st, eSt
	} else {
		eRes, nhpRem := xavA64CheckReservedWrites(ins, st, wmask, strictP, fnName, idx)
		ePol := func() any { if alEqual(eRes, "") { return xavA64CheckInstPolicy(ins, st, fnEntries, localLbls, strictP, fnName, idx) }; return eRes }()
		if (!(alEqual(ePol, ""))) {
			return nil, st, ePol
		} else {
			okf, nsp, nfr, nfps, nfpo, ef := xavA64StepFrame(ins, st, wmask, fnName, idx, nextBrk)
			if (!alTruthy(okf)) {
				return nil, st, ef
			} else {
				ndirty, nsaves0 := xavA64StepCs(ins, st, wmask)
				nsaves := func() any { if (alTruthy(alAt(st, 2)) && (!alTruthy(nfps))) { return map[any]any{} }; return nsaves0 }()
				nub, num := xavA64StepUbnds(ins, alAt(st, 6), alAt(st, 7), wmask)
				ntc, nstk, nunk, nctop, nccand, ncrec := xavA64StepPtrs(ins, st, wmask, nfr, nsp, nfpo)
				nconsts := xavA64StepConsts(ins, alAt(st, 13), wmask)
				nhpPre := xavA64StepHpPre(ins, alAt(st, 8), alAt(st, 13), wmask)
				keep := (wmask ^ 2147483647)
				hpCand := func() any { if (!((wmask & (xavBit(27) | xavBit(26))) == 0)) { return 0 }; return (alAt(st, 9) & keep) }()
				clo0 := (alAt(st, 11) & keep)
				cloM := func() any {
					if (alEq(op, alSym("mov-rr")) &&
						(nth(1, ins) < 31) &&
						(nth(2, ins) < 31) &&
						(!((alAt(st, 11) & xavBit(nth(2, ins))) == 0))) {
						return (clo0 | xavBit(nth(1, ins)))
					} else {
						return clo0
					}
				}()
				clofn0 := (alAt(st, 12) & keep)
				clofnM := func() any {
					if (alEq(op, alSym("ldur-x")) &&
						(nth(1, ins) < 31) &&
						(nth(3, ins) == 4) &&
						(!((alAt(st, 11) & xavBit(nth(2, ins))) == 0)) &&
						((xavA64AllPtrMask(st) & xavBit(nth(2, ins))) == 0)) {
						return (clofn0 | xavBit(nth(1, ins)))
					} else {
						return clofn0
					}
				}()
				f0 := (alAt(st, 20) & (1 ^ 63))
				f1 := func() any { if (alEq(op, alSym("bl")) && alEqual(nth(1, ins), "rt_alloc")) { return (f0 | 1) }; return f0 }()
				f2, nx9s := xavA64StepX9Save(ins, st, wmask, nsp, f1)
				return true, xavA64MkSt(
					nsp,
					nfr,
					nfps,
					nfpo,
					ndirty,
					nsaves,
					nub,
					num,
					nhpPre,
					hpCand,
					nhpRem,
					cloM,
					clofnM,
					nconsts,
					ntc,
					nstk,
					nunk,
					nctop,
					nccand,
					ncrec,
					f2,
					nx9s,
				), ""
			}
		}
	}
}

// Return true when AArch64 opcode `op` terminates a basic block.
// local
func xavA64TermOpP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("b"), alSym("br"), alSym("ret"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// Build `(imap bmap l2b local-lbls)` for one AArch64 function's instruction list.
// local
func xavA64IndexLoop(insts []any, idx int64, curS int64, nb int64, prevTerm bool, blksRev []any, l2b XaiStrIntMap, llbls XaiStrSet) []any {
	if (insts == nil) {
		b2 := func() any { if (idx > curS) { return alCons(alCons(curS, idx), blksRev) }; return blksRev }()
		return []any{reverse(b2), l2b, llbls}
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		isLbl := alEq(op, alSym("lbl"))
		split := alAnd((idx > curS), func() any { return alOr(isLbl, func() any { return prevTerm }) })
		blks1 := func() any { if alTruthy(split) { return alCons(alCons(curS, idx), blksRev) }; return blksRev }()
		ns := func() any { if alTruthy(split) { return idx }; return curS }()
		nb1 := func() any { if alTruthy(split) { return alWrap((nb + 1)) }; return nb }()
		lk := func() any { if alTruthy(isLbl) { return xavLblKey(nth(1, ins)) }; return nil }()
		l2b1 := func() any { if alTruthy(isLbl) { return alPut(l2b, lk, nb1) }; return l2b }()
		ll1 := func() any { if alTruthy(isLbl) { return alPut(llbls, lk, true) }; return llbls }()
		return xavA64IndexLoop(alTail(insts), alWrap((idx + 1)), ns, nb1, xavA64TermOpP(op), blks1, l2b1, ll1)
	}
}

// Validate all instructions in `imap` linearly (opcode legality, operand bounds, `brk` placement, no dup labels).
// local
func xavA64PrecheckLoop(imap []any, i int64, n int64, prevTrapBl bool, fnName string) string {
	if (i >= n) {
		return ""
	} else {
		ins := alAt(imap, i)
		e := xavA64CheckInstOp(ins, fnName, i, prevTrapBl)
		if (!(alEqual(e, ""))) {
			return e
		} else {
			isTrapBl := alAnd(
				pairp(ins),
				func() any {
					return alAnd(alEq(alHead(ins), alSym("bl")), func() any { return xavA64TrapLblP(nth(1, ins)) })
				},
			)
			return xavA64PrecheckLoop(imap, alWrap((i + 1)), n, isTrapBl, fnName)
		}
	}
}

// Clone an AArch64 22-slot abstract state vector for an edge refinement.
// local
func xavA64StClone(st []any) []any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		alAt(st, 4),
		alAt(st, 5),
		alAt(st, 6),
		alAt(st, 7),
		alAt(st, 8),
		alAt(st, 9),
		alAt(st, 10),
		alAt(st, 11),
		alAt(st, 12),
		alAt(st, 13),
		alAt(st, 14),
		alAt(st, 15),
		alAt(st, 16),
		alAt(st, 17),
		alAt(st, 18),
		alAt(st, 19),
		alAt(st, 20),
		alAt(st, 21),
	}
}

// Apply an unsigned upper-bound refinement `(r < u)` onto an AArch64 abstract state.
// local
func xavA64StWithUbnd(st []any, r int64, u int64) []any {
	nu, nm := xavA64UbndTighten(alAt(st, 6), alAt(st, 7), r, u)
	nv := xavA64StClone(st)
	return alNarrow[[]any](alPut(alPut(nv, 6, nu), 7, nm))
}

// Set bit `bit` on slot `slot` of an AArch64 abstract state (for `hp-cand`, `clo-m`, `flags` edge refinements).
// local
func xavA64StSetBit(st []any, slot int64, bit int64) []any {
	nv := xavA64StClone(st)
	return alNarrow[[]any](alPut(nv, slot, (alAt(st, slot) | bit)))
}

// Promote `r` to verified catch-record `crec-m` (clearing `unk-m` and `ccand-m` bits) on a proven `< x28+63392` edge.
// local
func xavA64StPromoteCrec(st []any, r int64) []any {
	b := xavBit(r)
	clr := (b ^ 2147483647)
	nv := xavA64StClone(st)
	return alNarrow[[]any](alPut(alPut(alPut(nv, 16, (alAt(st, 16) & clr)), 18, (alAt(st, 18) & clr)), 19, (alAt(st, 19) | b)))
}

// Record a proven nursery limit check (`r <= x26`): set `hp-cand` bit and lift `hp-rem` if `hp-pre[r] > 0`.
// local
func xavA64StProveHp(st []any, r int64) []any {
	nv := xavA64StSetBit(st, 9, xavBit(r))
	d := alMapGetOr(alAt(st, 8), r, 0)
	if (d > alAt(st, 10)) {
		return alNarrow[[]any](alPut(nv, 10, d))
	} else {
		return nv
	}
}

// Compute taken and fallthrough refined states for a conditional branch ending block `[s, e)`.
// local
func xavA64RefineBranch(imap []any, s int64, e int64, st []any) ([]any, []any) {
	i0 := alWrap((e - 1))
	ins0 := alAt(imap, i0)
	op0 := alHead(ins0)
	if alEq(op0, alSym("cbz")) {
		r := nth(1, ins0)
		stT := xavA64StWithUbnd(st, r, 1)
		isCatch := ((r == 9) && (!((alAt(st, 17) & xavBit(9)) == 0)))
		stF := func() any { if alTruthy(isCatch) { return xavA64StSetBit(st, 20, 2) }; return st }()
		return stT, stF
	} else if alEq(op0, alSym("bcond")) {
		cc := nth(1, ins0)
		if (i0 < alWrap((s + 1))) {
			return st, st
		} else {
			ins1 := alAt(imap, alWrap((i0 - 1)))
			op1 := alHead(ins1)
			if (alEq(op1, alSym("cmp-i")) && (nth(1, ins1) < 31)) {
				r := nth(1, ins1)
				k := nth(2, ins1)
				cloSrc := func() any {
					if ((k == 4) && (i0 >= alWrap((s + 2)))) {
						ins2 := alAt(imap, alWrap((i0 - 2)))
						if (alEq(alHead(ins2), alSym("and-bm")) &&
							(nth(1, ins2) == r) &&
							(nth(2, ins2) < 31) &&
							(!(nth(2, ins2) == r)) &&
							(nth(3, ins2) == 0) &&
							(nth(4, ins2) == 2)) {
							return nth(2, ins2)
						} else {
							return -1
						}
					} else {
						return -1
					}
				}()
				if ((alEqual(cc, "cs") || alEqual(cc, "hs") || alEqual(cc, "ae")) && (k >= 1)) {
					return st, xavA64StWithUbnd(st, r, k)
				} else if (alEqual(cc, "hi") || alEqual(cc, "a")) {
					return st, xavA64StWithUbnd(st, r, alWrap((k + 1)))
				} else if ((alEqual(cc, "cc") || alEqual(cc, "lo") || alEqual(cc, "b")) && (k >= 1)) {
					return xavA64StWithUbnd(st, r, k), st
				} else if (alEqual(cc, "ls") || alEqual(cc, "be")) {
					return xavA64StWithUbnd(st, r, alWrap((k + 1))), st
				} else if (alEqual(cc, "eq") || alEqual(cc, "e")) {
					stT1 := xavA64StWithUbnd(st, r, alWrap((k + 1)))
					return func() any { if (cloSrc >= 0) { return xavA64StSetBit(stT1, 11, xavBit(cloSrc)) }; return stT1 }(), st
				} else if (alEqual(cc, "ne") && (cloSrc >= 0)) {
					return st, xavA64StSetBit(st, 11, xavBit(cloSrc))
				} else {
					return st, st
				}
			} else if (alEq(op1, alSym("cmp-r")) &&
				(nth(2, ins1) == 26) &&
				(nth(1, ins1) < 31) &&
				alHas(alAt(st, 8), nth(1, ins1))) {
				r := nth(1, ins1)
				if (alEqual(cc, "hi") || alEqual(cc, "a")) {
					return st, xavA64StProveHp(st, r)
				} else if (alEqual(cc, "ls") || alEqual(cc, "be")) {
					return xavA64StProveHp(st, r), st
				} else {
					return st, st
				}
			} else if (alEq(op1, alSym("cmp-r")) &&
				(nth(1, ins1) < 31) &&
				(!((alAt(st, 18) & xavBit(nth(1, ins1))) == 0)) &&
				alHas(alAt(st, 14), nth(2, ins1)) &&
				(alGet(alAt(st, 14), nth(2, ins1)) == 63392)) {
				r := nth(1, ins1)
				if (alEqual(cc, "cs") || alEqual(cc, "hs") || alEqual(cc, "ae")) {
					return st, xavA64StPromoteCrec(st, r)
				} else if (alEqual(cc, "cc") || alEqual(cc, "lo") || alEqual(cc, "b")) {
					return xavA64StPromoteCrec(st, r), st
				} else {
					return st, st
				}
			} else {
				return st, st
			}
		}
	} else {
		return st, st
	}
}

// Match a jump-table dispatch ending at `(br dst)` (`adr-lbl base xjtbl_*` -> `ldr-rx dst base idx 1` -> `br dst`),
// returning `(values t jtbl-lbl idx-reg)` or `(values nil nil -1)`.
// local
func xavA64MatchJtblBr(imap []any, s int64, i0 int64, dst int64) (bool, string, int64) {
	if (i0 < alWrap((s + 2))) {
		return nil, "", -1
	} else {
		ld := alAt(imap, alWrap((i0 - 1)))
		ad := alAt(imap, alWrap((i0 - 2)))
		if (alEq(alHead(ld), alSym("ldr-rx")) &&
			(nth(1, ld) == dst) &&
			(nth(4, ld) == 1) &&
			(nth(3, ld) < 31) &&
			(!(nth(2, ld) == nth(3, ld))) &&
			alEq(alHead(ad), alSym("adr-lbl")) &&
			(nth(1, ad) == nth(2, ld)) &&
			stringp(nth(2, ad)) &&
			alTruthy(xavStrStartsWithP(nth(2, ad), "xjtbl_"))) {
			return true, nth(2, ad), nth(3, ld)
		} else {
			return nil, "", -1
		}
	}
}

// Return true when the final 5 instructions `[e-5, e)` of a block form the exact atomic `h.catch-ret`
// unwind tail: `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`.
// local
func xavA64MatchCatchUnwindP(imap []any, s int64, e int64) bool {
	return ((alWrap((e - s)) >= 5) &&
		alEqual(alAt(imap, alWrap((e - 5))), []any{alSym("ldr-x"), 29, 9, 8}) &&
		alEqual(alAt(imap, alWrap((e - 4))), []any{alSym("ldr-x"), 16, 9, 16}) &&
		alEqual(alAt(imap, alWrap((e - 3))), []any{alSym("mov-rr"), 31, 16}) &&
		alEqual(alAt(imap, alWrap((e - 2))), []any{alSym("ldr-x"), 16, 9, 24}) &&
		alEqual(alAt(imap, alWrap((e - 1))), []any{alSym("br"), 16}))
}

// Resolve every slot target in a jump-table manifest to its local block index, rejecting any non-local/undefined slot.
// local
func xavA64JtblTargets(slots []any, l2b XaiStrIntMap, st []any, tlbl string, fnName string, idx int64, acc []any) (bool, []any, string) {
	if (slots == nil) {
		return true, acc, ""
	} else {
		t0 := alHead(slots)
		tk := xavLblKey(t0)
		if (!(alHas(l2b, tk))) {
			return nil, nil, alCat(fnName, "@", alStr(idx), ": jump-table ", tlbl, " target ", alStr(t0), " is not a local label")
		} else {
			return xavA64JtblTargets(
				alTail(slots),
				l2b,
				st,
				tlbl,
				fnName,
				idx,
				alCons(alCons(alGet(l2b, tk), st), acc),
			)
		}
	}
}

// Step all non-terminator instructions in block `[s, end-nonterm)`, returning `(values ok st err)`.
// local
func xavA64StepBlkBody(imap []any, i int64, lim int64, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string) (bool, []any, string) {
	if (i >= lim) {
		return true, st, ""
	} else {
		ins := alAt(imap, i)
		nextBrk := ((alWrap((i + 1)) < alLen(imap)) &&
			alEqual(alAt(imap, alWrap((i + 1))), []any{alSym("brk"), 0}))
		ok, nst, err := xavA64StepInst(ins, st, fnEntries, localLbls, strictP, fnName, i, nextBrk)
		if (!alTruthy(ok)) {
			return nil, st, err
		} else {
			return xavA64StepBlkBody(imap, alWrap((i + 1)), lim, nst, fnEntries, localLbls, strictP, fnName)
		}
	}
}

// Validate a block terminator and return its outgoing `(dst-blk . dst-st)` edge list.
// local
func xavA64StepTerm(imap []any, b int64, nb int64, s int64, e int64, st []any, l2b XaiStrIntMap, jtblM map[string][]any, fnEntries XaiStrSet, strictP bool, fnName string) (bool, []any, string) {
	i0 := alWrap((e - 1))
	ins0 := alAt(imap, i0)
	op0 := alHead(ins0)
	__xar_case_k := op0
	switch __xar_case_k {
	case alSym("ret"):
		ee := xavA64CheckExit(st, fnName, i0, "ret")
		if alEqual(ee, "") {
			return true, nil, ""
		} else {
			return nil, nil, ee
		}
	case alSym("brk"):
		return true, nil, ""
	case alSym("b"):
		tgt := nth(1, ins0)
		tk := xavLblKey(tgt)
		if alHas(l2b, tk) {
			return true, []any{alCons(alGet(l2b, tk), st)}, ""
		} else if alTruthy(xavA64LocalLblP(tgt)) {
			return nil, nil, alCat(fnName, "@", alStr(i0), ": branch to undefined local label: ", alStr(tgt))
		} else {
			pe := xavA64TargetPolicyErr(tgt, fnEntries, strictP, fnName, i0)
			if (!(alEqual(pe, ""))) {
				return nil, nil, pe
			} else if alTruthy(xavA64TrapLblP(tgt)) {
				return true, nil, ""
			} else {
				ee := xavA64CheckExit(st, fnName, i0, alCat("tail branch to ", alStr(tgt)))
				if alEqual(ee, "") {
					return true, nil, ""
				} else {
					return nil, nil, ee
				}
			}
		}
	case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
		if (alWrap((b + 1)) >= nb) {
			return nil, nil, alCat(fnName, "@", alStr(i0), ": conditional branch falls off end of function")
		} else {
			tgt := func() any { if (alEq(op0, alSym("tbz")) || alEq(op0, alSym("tbnz"))) { return nth(3, ins0) }; return nth(2, ins0) }()
			tk := xavLblKey(tgt)
			stT, stF := xavA64RefineBranch(imap, s, e, st)
			if alHas(l2b, tk) {
				return true, []any{alCons(alGet(l2b, tk), stT), alCons(alWrap((b + 1)), stF)}, ""
			} else if alTruthy(xavA64LocalLblP(tgt)) {
				return nil, nil, alCat(fnName, "@", alStr(i0), ": conditional branch to undefined local label: ", alStr(tgt))
			} else {
				pe := xavA64TargetPolicyErr(tgt, fnEntries, strictP, fnName, i0)
				if (!(alEqual(pe, ""))) {
					return nil, nil, pe
				} else if alTruthy(xavA64TrapLblP(tgt)) {
					return true, []any{alCons(alWrap((b + 1)), stF)}, ""
				} else {
					ee := xavA64CheckExit(stT, fnName, i0, alCat("conditional tail branch to ", alStr(tgt)))
					if alEqual(ee, "") {
						return true, []any{alCons(alWrap((b + 1)), stF)}, ""
					} else {
						return nil, nil, ee
					}
				}
			}
		}
	case alSym("br"):
		r := nth(1, ins0)
		isJt, tlbl, ireg := xavA64MatchJtblBr(imap, s, i0, r)
		if alTruthy(isJt) {
			slots := alMapGetOr(jtblM, tlbl, nil)
			if (!pairp(slots)) {
				return nil, nil, alCat(fnName, "@", alStr(i0), ": missing jump-table metadata for ", alStr(tlbl))
			} else {
				span := xavListLen(slots)
				ubnds := alAt(st, 6)
				um := alAt(st, 7)
				if ((um & xavBit(ireg)) == 0) {
					return nil, nil, alCat(fnName, "@", alStr(i0), ": jump-table ", alStr(tlbl), " index x", alStr(ireg), " not proven in [0, ", alStr(span), ")")
				} else if (alGet(ubnds, ireg) > span) {
					return nil, nil, alCat(fnName, "@", alStr(i0), ": jump-table ", alStr(tlbl), " index x", alStr(ireg), " bound ", alStr(alGet(ubnds, ireg)), " exceeds table span ", alStr(span))
				} else {
					return xavA64JtblTargets(slots, l2b, st, tlbl, fnName, i0, nil)
				}
			}
		} else if (!((alAt(st, 12) & xavBit(r)) == 0)) {
			ee := xavA64CheckExit(st, fnName, i0, "closure tail br")
			if alEqual(ee, "") {
				return true, nil, ""
			} else {
				return nil, nil, ee
			}
		} else {
			return nil, nil, alCat(fnName, "@", alStr(i0), ": unvalidated indirect branch br x", alStr(r))
		}
	default:
		if (alWrap((b + 1)) >= nb) {
			return nil, nil, alCat(fnName, "@", alStr(i0), ": control falls off end of function")
		} else {
			return true, []any{alCons(alWrap((b + 1)), st)}, ""
		}
	}
}

// Push outgoing CFG edges into the worklist, merging states at already-visited blocks.
// local
func xavA64PushEdges(edges []any, inMap map[int64][]any, wl []any, fnName string) (bool, map[int64][]any, []any, string) {
	if (edges == nil) {
		return true, inMap, wl, ""
	} else {
		ed := alHead(edges)
		dst := alHead(ed)
		nst := alTail(ed)
		if (!(alHas(inMap, dst))) {
			return xavA64PushEdges(alTail(edges), alPut(inMap, dst, nst), alCons(dst, wl), fnName)
		} else {
			old := inMap[dst]
			okm, mst, em := xavA64StMerge(old, nst, fnName, dst)
			if (!alTruthy(okm)) {
				return nil, inMap, nil, em
			} else if alTruthy(xavA64StEqP(old, mst)) {
				return xavA64PushEdges(alTail(edges), inMap, wl, fnName)
			} else {
				return xavA64PushEdges(alTail(edges), alPut(inMap, dst, mst), alCons(dst, wl), fnName)
			}
		}
	}
}

// Run worklist fixpoint dataflow verification over all reachable AArch64 basic blocks.
// local
func xavA64WlLoop(wl []any, inMap map[int64][]any, bmap []any, imap []any, l2b XaiStrIntMap, llbls XaiStrSet, jtblM map[string][]any, fnEntries XaiStrSet, strictP bool, fnName string, steps int64, maxSteps int64) (bool, string) {
	if (wl == nil) {
		return true, "OK"
	} else if (steps > maxSteps) {
		return nil, alCat(fnName, ": AArch64 CFG dataflow exceeded step budget")
	} else {
		b := alHead(wl)
		nb := alLen(bmap)
		rng := alAt(bmap, b)
		s := alHead(rng)
		e := alTail(rng)
		st0 := inMap[b]
		isCatchTail := xavA64MatchCatchUnwindP(imap, s, e)
		lastOp := alHead(alAt(imap, alWrap((e - 1))))
		bodyEnd := func() any {
			if alTruthy(isCatchTail) {
				return alWrap((e - 5))
			} else if alTruthy(xavA64TermOpP(lastOp)) {
				return alWrap((e - 1))
			} else {
				return e
			}
		}()
		okb, st1, eb := xavA64StepBlkBody(imap, s, bodyEnd, st0, fnEntries, llbls, strictP, fnName)
		if (!alTruthy(okb)) {
			return nil, eb
		} else if alTruthy(isCatchTail) {
			if ((!((alAt(st1, 20) & 2) == 0)) && (!((alAt(st1, 17) & xavBit(9)) == 0))) {
				return xavA64WlLoop(
					alTail(wl),
					inMap,
					bmap,
					imap,
					l2b,
					llbls,
					jtblM,
					fnEntries,
					strictP,
					fnName,
					alWrap((steps + 1)),
					maxSteps,
				)
			} else {
				return nil, alCat(fnName, "@", alStr(alWrap((e - 5))), ": catch unwind tail without verified non-null catch-top in x9")
			}
		} else {
			okt, edges, et := xavA64StepTerm(imap, b, nb, s, e, st1, l2b, jtblM, fnEntries, strictP, fnName)
			if (!alTruthy(okt)) {
				return nil, et
			} else {
				okp, nim, nwl, ep := xavA64PushEdges(edges, inMap, alTail(wl), fnName)
				if (!alTruthy(okp)) {
					return nil, ep
				} else {
					return xavA64WlLoop(
						nwl,
						nim,
						bmap,
						imap,
						l2b,
						llbls,
						jtblM,
						fnEntries,
						strictP,
						fnName,
						alWrap((steps + 1)),
						maxSteps,
					)
				}
			}
		}
	}
}

// Build a map `xjtbl-lbl -> ordered slot target list` from a function's 6th-element jump-table manifest.
// local
func xavA64BuildJtblMap(jtbls any, acc map[string][]any) map[string][]any {
	if (!pairp(jtbls)) {
		return acc
	} else {
		jt := alHead(jtbls)
		if (pairp(jt) && stringp(alHead(jt))) {
			return xavA64BuildJtblMap(alTail(jtbls), alPut(acc, alHead(jt), alTail(jt)))
		} else {
			return xavA64BuildJtblMap(alTail(jtbls), acc)
		}
	}
}

// Collect all declared function entry labels from an AArch64 MIR function list.
// local
func xavA64CollectEntries(fents any, m XaiStrSet) XaiStrSet {
	if (!pairp(fents)) {
		return m
	} else {
		fe := alHead(fents)
		if (pairp(fe) && stringp(alHead(fe))) {
			return xavA64CollectEntries(alTail(fents), alPut(m, alHead(fe), true))
		} else {
			return xavA64CollectEntries(alTail(fents), m)
		}
	}
}

// Check for duplicate function entry labels in an AArch64 MIR dump.
// local
func xavA64DupEntryErr(fents any, seen XaiStrSet) *string {
	if (!pairp(fents)) {
		return nil
	} else {
		fe := alHead(fents)
		if (!(pairp(fe) && stringp(alHead(fe)))) {
			return "malformed AArch64 MIR function entry"
		} else if alHas(seen, alHead(fe)) {
			return alCat("duplicate AArch64 MIR function label: ", alHead(fe))
		} else {
			return xavA64DupEntryErr(alTail(fents), alPut(seen, alHead(fe), true))
		}
	}
}

// Verify one AArch64 MIR function entry `(fn-lbl n-gc tot-bytes noguard insts [jtbls])`.
func xavA64VerifyFn(fent []any, fnEntries XaiStrSet, strictP bool) (bool, string, int64) {
	flen := xavListLen(fent)
	if (!(((flen == 5) || (flen == 6)) &&
		stringp(nth(0, fent)) &&
		alTruthy(fixnump(nth(1, fent))) &&
		alTruthy(fixnump(nth(2, fent))) &&
		pairp(nth(4, fent)))) {
		return nil, "malformed AArch64 MIR function entry shape", 0
	} else {
		fnName := nth(0, fent)
		insts := nth(4, fent)
		jtbls := func() any { if (flen == 6) { return nth(5, fent) }; return nil }()
		n := xavListLen(insts)
		if (n <= 0) {
			return nil, alCat(fnName, ": empty or dotted AArch64 instruction list"), 0
		} else {
			imap := alApply(vec, insts)
			i0 := alAt(imap, 0)
			hasAlign := (pairp(i0) && alEq(alHead(i0), alSym("align32")) && (n > 1))
			entryIns := func() any { if alTruthy(hasAlign) { return alAt(imap, 1) }; return i0 }()
			if (!(pairp(entryIns) && alEq(alHead(entryIns), alSym("lbl")) && alEqual(nth(1, entryIns), fnName))) {
				return nil, alCat(fnName, ": AArch64 function must start with (lbl \"", fnName, "\")"), 0
			} else {
				pe := xavA64PrecheckLoop(imap, 0, n, nil, fnName)
				if (!(alEqual(pe, ""))) {
					return nil, pe, 0
				} else {
					ix := xavA64IndexLoop(insts, 0, 0, 0, nil, nil, map[any]any{}, map[any]any{})
					bmap := alApply(vec, nth(0, ix))
					l2b := nth(1, ix)
					llbls := nth(2, ix)
					nb := alLen(bmap)
					jtblM := xavA64BuildJtblMap(jtbls, map[any]any{})
					inMap := alPut(map[any]any{}, 0, xavA64EntrySt())
					ok, msg := xavA64WlLoop(
	[]any{0},
	inMap,
	bmap,
	imap,
	l2b,
	llbls,
	jtblM,
	fnEntries,
	strictP,
	fnName,
	0,
	alWrap((256 + alWrap((nb * 32)))),
)
					return ok, msg, n
				}
			}
		}
	}
}

// Verify all AArch64 MIR functions in a dump sequentially, totaling verified instruction count.
// local
func xavA64VerifyFnsLoop(fents any, fnEntries XaiStrSet, strictP bool, nf int64, ni int64) (bool, string, int64, int64) {
	if (fents == nil) {
		return true, "OK", nf, ni
	} else {
		ok, msg, cnt := xavA64VerifyFn(alHead(fents), fnEntries, strictP)
		if (!alTruthy(ok)) {
			return nil, msg, nf, ni
		} else {
			return xavA64VerifyFnsLoop(alTail(fents), fnEntries, strictP, alWrap((nf + 1)), alWrap((ni + cnt)))
		}
	}
}

// Verify a `(xa-air-a64-mir-dump <mode> <air-h> <air-l> <mir-fns>)` S-expression form.
func xavA64VerifyFormRt(form any, rtTbls []any) (bool, string, int64, int64, int64) {
	if (!(pairp(form) &&
		(xavListLen(form) == 5) &&
		alEqual(xavAirId(alHead(form)), "xa-air-a64-mir-dump") &&
		stringp(nth(1, form)))) {
		return nil, "malformed xa-air-a64-mir-dump root form", 0, 0, 0
	} else if ((nth(2, form) == nil) && (nth(3, form) == nil) && (nth(4, form) == nil)) {
		return nil, "empty xa-air-a64-mir-dump (no AIR or AArch64 MIR input)", 0, 0, 0
	} else {
		mode := nth(1, form)
		hmod := nth(2, form)
		lmod := nth(3, form)
		mirFns := nth(4, form)
		strictP := xavRtStrictUnprivP(rtTbls)
		okH, msgH, nfH := func() any { if (hmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyModOpts(hmod, (mirFns == nil)) }()
		if (okH == nil) {
			return nil, alCat("[", mode, " AIR-H] ", msgH), 0, 0, 0
		} else {
			okL, msgL, nfL := func() any { if (lmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyModOpts(lmod, (mirFns == nil)) }()
			if (okL == nil) {
				return nil, alCat("[", mode, " AIR-L] ", msgL), nfH, 0, 0
			} else if ((!(mirFns == nil)) && (xavListLen(mirFns) < 0)) {
				return nil, alCat("[", mode, " A64-MIR] malformed mir-fns list"), alWrap((nfH + nfL)), 0, 0
			} else if (mirFns == nil) {
				return true, "OK", alWrap((nfH + nfL)), 0, 0
			} else {
				dup := xavA64DupEntryErr(mirFns, map[any]any{})
				if (!(dup == nil)) {
					return nil, alCat("[", mode, " A64-MIR] ", dup), alWrap((nfH + nfL)), 0, 0
				} else {
					entries := xavA64CollectEntries(mirFns, map[any]any{})
					okM, msgM, mf, mi := xavA64VerifyFnsLoop(mirFns, entries, strictP, 0, 0)
					if (!alTruthy(okM)) {
						return nil, alCat("[", mode, " A64-MIR] ", msgM), alWrap((nfH + nfL)), mf, mi
					} else {
						return true, "OK", alWrap((nfH + nfL)), mf, mi
					}
				}
			}
		}
	}
}

// Verify a parsed dump file containing either an AArch64 MIR dump or a standard AIR/x86-64 MIR dump.
// !caps: (!fs-ro !try)
func xavA64VerifyAirFileRt(airPath string, rtTbls []any) (bool, string, int64, int64, int64) {
	if (!alTruthy(xavFileExistsP(airPath))) {
		return nil, alCat("AIR file not found: ", airPath), 0, 0, 0
	} else {
		rf := xaTry(
			func() string {
				return readFile(airPath)
			},
		)
		if (!(vecp(rf) && alEq(alAt(rf, 0), alSym("ok")))) {
			return nil, alCat("AIR read error in ", airPath, ": ", alStr(alAt(rf, 1))), 0, 0, 0
		} else {
			pr := xaTry(
				func() any {
					return parseLisp(alAt(rf, 1))
				},
			)
			if (!(vecp(pr) && alEq(alAt(pr, 0), alSym("ok")))) {
				return nil, alCat("AIR parse error in ", airPath, ": ", alStr(alAt(pr, 1))), 0, 0, 0
			} else {
				forms := alAt(pr, 1)
				if (forms == nil) {
					return nil, alCat("empty AIR file: ", airPath), 0, 0, 0
				} else if (!(alTail(forms) == nil)) {
					return nil, alCat("unexpected top-level forms after the AIR dump in ", airPath), 0, 0, 0
				} else if (pairp(alHead(forms)) && alEqual(xavAirId(alHead(alHead(forms))), "xa-air-a64-mir-dump")) {
					return xavA64VerifyFormRt(alHead(forms), rtTbls)
				} else {
					return xavVerifyAirFormsRt(forms, rtTbls, airPath)
				}
			}
		}
	}
}

// Dump and verify a `.aln` source file through AArch64 MIR at `-O1` or `-O2`.
// !caps: (!fs-ro !exec !try)
func xavA64VerifyLispRt(comp string, lispPath string, td string, tag string, o2 bool, rtTbls []any) (bool, string, int64, int64, int64) {
	ap := xavPathJoin(td, alCat(tag, ".a64dump"))
	fnName := func() any { if alTruthy(o2) { return "xa-dump-air-a64-mir-o2-to" }; return "xa-dump-air-a64-mir-to" }()
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", ap},
	alCat("dump-a64 ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavA64VerifyAirFileRt(ap, rtTbls)
	}
}

// Dump and verify a Typed Alien-S `.aln` module file through AArch64 MIR.
// !caps: (!fs-ro !exec !try)
func xavA64VerifySLispRt(comp string, sPath string, td string, tag string, rtTbls []any) (bool, string, int64, int64, int64) {
	ap := xavPathJoin(td, alCat(tag, ".a64sdump"))
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", "xa-dump-air-a64-s-mir-to", "--aln-file-arg", sPath, "--arg", ap},
	alCat("dump-a64-s ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavA64VerifyAirFileRt(ap, rtTbls)
	}
}

// CLI `--arch aarch64 --file <aln>` mode: verify AArch64 MIR at both `-O1` and `-O2`.
// !caps: (!io !fs-ro !exec !try)
func xavA64RunFileMode(cfg XaiCfgMap, td string, t0 any) int64 {
	comp := alGet(cfg, "compiler")
	lp := alGet(cfg, "file")
	if (!alTruthy(xavFileExistsP(lp))) {
		return xavFinish(td, t0, nil, alCat("source file not found: ", lp))
	} else {
		rtTbls := xavMakeRtTablesOpts(alGet(cfg, "strict-unpriv"))
		ok1, m1, af1, mf1, mi1 := xavA64VerifyLispRt(comp, lp, td, "file_a64_o1", nil, rtTbls)
		if (ok1 == nil) {
			return xavFinish(td, t0, nil, alCat(lp, " (AArch64 -O1): ", m1))
		} else {
			ok2, m2, af2, mf2, mi2 := xavA64VerifyLispRt(comp, lp, td, "file_a64_o2", true, rtTbls)
			if (ok2 == nil) {
				return xavFinish(td, t0, nil, alCat(lp, " (AArch64 -O2): ", m2))
			} else {
				return xavFinish(
					td,
					t0,
					true,
					alCat("file=", lp, " a64-o1(air_fns=", alStr(af1), ",mir_fns=", alStr(mf1), ",mir_insts=", alStr(mi1), ")", " a64-o2(air_fns=", alStr(af2), ",mir_fns=", alStr(mf2), ",mir_insts=", alStr(mi2), ")"),
				)
			}
		}
	}
}

