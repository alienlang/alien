// [Alien pure view (go) | 546 fns, 0 structs | 0 effectful]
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
func alApply(fn any, args any) any { _ = args; return fn }

// List of string chunks, label names, or mnemonics used across IR and assembler passes.
type XaIrStrList = []string

// List of fixnum integers used for register indices, opcodes, and packed byte chunks.
type XaIrIntList = []int64

// Pair of strings for two-part assembler and label records.
type XaIrStrPair = struct{ Head string; Tail string }

// Pair of fixnum integers for offset/size and code/data records.
type XaIrIntPair = struct{ Head int64; Tail int64 }

// String-to-integer map alias for assembler label and symbol tables.
type XaIrIdMap = map[string]int64

// String membership set alias for assembler label and routine tables.
type XaIrStrSet = map[string]bool

// Construct an ELF emission result bundling hex text, byte size, code/data sizes, and resolved label map.
func makeXaElfres(xaerhex string, xaerbytes int64, xaercode int64, xaerdata int64, xaerlabels any) []any {
	return []any{xaerhex, xaerbytes, xaercode, xaerdata, xaerlabels}
}

// Extract the hex-encoded ELF image string from an ELF emission result.
func xaElfresXaerhex(item []any) string {
	return nth(0, item)
}

// Extract the total ELF file byte length from an ELF emission result.
func xaElfresXaerbytes(item []any) int64 {
	return nth(1, item)
}

// Extract the .text machine-code byte length from an ELF emission result.
func xaElfresXaercode(item []any) int64 {
	return nth(2, item)
}

// Extract the .data section byte length from an ELF emission result.
func xaElfresXaerdata(item []any) int64 {
	return nth(3, item)
}

// Extract the final label-to-vaddr map from an ELF emission result.
func xaElfresXaerlabels(item []any) any {
	return nth(4, item)
}

// Concatenate two strings using Stage-0-safe fixed-arity cat.
func xaCat2(s1 string, s2 string) string {
	return alCat(s1, s2)
}

// Concatenate three strings using Stage-0-safe fixed-arity cat.
func xaCat3(s1 string, s2 string, s3 string) string {
	return alCat(s1, s2, s3)
}

// Concatenate four strings without variadic cat overhead in Stage-0.
func xaCat4(s1 string, s2 string, s3 string, s4 string) string {
	return alCat(s1, alCat(s2, s3, s4))
}

// Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility.
func xaCat5(s1 string, s2 string, s3 string, s4 string, s5 string) string {
	return alCat(s1, xaCat4(s2, s3, s4, s5))
}

// Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying.
func xaJoinPass(xs XaIrStrList, acc XaIrStrList) XaIrStrList {
	if (xs == nil) {
		return reverse(acc)
	} else if (alTail(xs) == nil) {
		return reverse(alCons(alHead(xs), acc))
	} else {
		merged := alCat(alHead(xs), nth(1, xs))
		return xaJoinPass(alTail(alTail(xs)), alCons(merged, acc))
	}
}

// Concatenate a list of string chunks in O(n log n) via repeated pairwise merges.
func xaJoinChunks(xs XaIrStrList) string {
	if (xs == nil) {
		return ""
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaJoinChunks(xaJoinPass(xs, nil))
	}
}

// Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation.
func xaJoinRev(revxs XaIrStrList) string {
	return xaJoinChunks(reverse(revxs))
}

// Prepend elements in reverse order, processing pairs of elements per tail-loop iteration.
func xaRevPrepend(xs []any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		rest := alTail(xs)
		out := alCons(alHead(xs), acc)
		if (rest == nil) {
			return out
		} else {
			return xaRevPrepend(alTail(rest), alCons(alHead(rest), out))
		}
	}
}

// Append two lists, copying only the first rather than building and then copying its reversal.
func xaAppendFast(xs []any, ys []any) []any {
	return append(xs, ys)
}

// Tail-recursive list-length counter used by IR and Alien-S validation.
func xaListLenLoop(xs []any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return xaListLenLoop(alTail(xs), alWrap((acc + 1)))
	}
}

// Compute the length of a proper list in O(n) without risking Stage-0 stack overflow.
func xaListLen(xs []any) int64 {
	return xaListLenLoop(xs, 0)
}

// Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered.
func xaOpIdBad(op string) int64 {
	panic(alCat("Unknown IR opcode: ", op))
}

// Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs.
func xaOpIdA(op string) int64 {
	if alEqual(op, "add-ri") {
		return 11
	} else if alEqual(op, "add-rr") {
		return 23
	} else if alEqual(op, "and-ri") {
		return 31
	} else if alEqual(op, "and-rr") {
		return 26
	} else if alEqual(op, "adc-rr") {
		return 29
	} else if alEqual(op, "ascii") {
		return 48
	} else if alEqual(op, "align8") {
		return 50
	} else if alEqual(op, "align16") {
		return 51
	} else if alEqual(op, "addsd-xx") {
		return 86
	} else if alEqual(op, "addpd-xx") {
		return 99
	} else if alEqual(op, "addss-xx") {
		return 118
	} else if alEqual(op, "addps-xx") {
		return 169
	} else {
		return xaOpIdBad(op)
	}
}

// Map 'c'-prefixed x86-64 IR mnemonics (cmp/call/cpuid/cqo/cmovcc/FP conversions) to opcode IDs.
func xaOpIdC(op string) int64 {
	if alEqual(op, "cmp-ri") {
		return 10
	} else if alEqual(op, "cmp-rr") {
		return 22
	} else if alEqual(op, "call") {
		return 9
	} else if alEqual(op, "call-r") {
		return 59
	} else if alEqual(op, "cpuid") {
		return 103
	} else if alEqual(op, "cqo") {
		return 52
	} else if alEqual(op, "cmovcc") {
		return 76
	} else if alEqual(op, "cvtsi2sd-xr") {
		return 92
	} else if alEqual(op, "cvttsd2si-rx") {
		return 93
	} else if alEqual(op, "cvtss2sd-xx") {
		return 116
	} else if alEqual(op, "cvtsd2ss-xx") {
		return 117
	} else {
		return xaOpIdBad(op)
	}
}

// Map the primary 'm'-prefixed x86-64 IR mov/movzx mnemonics to dense integer opcode IDs.
func xaOpIdM(op string) int64 {
	if alEqual(op, "mov-rr") {
		return 1
	} else if alEqual(op, "mov-rm") {
		return 2
	} else if alEqual(op, "mov-mr") {
		return 3
	} else if alEqual(op, "mov-ri") {
		return 4
	} else if alEqual(op, "mov-rrip") {
		return 16
	} else if alEqual(op, "mov-ripr") {
		return 17
	} else if alEqual(op, "mov-mr8") {
		return 39
	} else if alEqual(op, "movzx-rm8") {
		return 38
	} else if alEqual(op, "movzx-rx8") {
		return 40
	} else if alEqual(op, "mov-xr8") {
		return 41
	} else if alEqual(op, "mov-rx32") {
		return 42
	} else {
		return xaOpIdM2(op)
	}
}

// Map extended 'm'-prefixed IR mnemonics (indexed/32-bit/16-bit/TLS/SSE/mul) to opcode IDs.
func xaOpIdM2(op string) int64 {
	if alEqual(op, "mov-xr32") {
		return 43
	} else if alEqual(op, "mov-rx64") {
		return 44
	} else if alEqual(op, "mov-xr64") {
		return 45
	} else if alEqual(op, "mov-rr32") {
		return 56
	} else if alEqual(op, "mov-rgs") {
		return 70
	} else if alEqual(op, "mov-gsr") {
		return 71
	} else if alEqual(op, "mul-r") {
		return 63
	} else if alEqual(op, "movq-xr") {
		return 79
	} else if alEqual(op, "movq-rx") {
		return 80
	} else if alEqual(op, "movdqu-xm") {
		return 81
	} else if alEqual(op, "mulsd-xx") {
		return 88
	} else if alEqual(op, "mulpd-xx") {
		return 100
	} else if alEqual(op, "movsd-xx") {
		return 94
	} else if alEqual(op, "movsd-xm") {
		return 95
	} else if alEqual(op, "movsd-mx") {
		return 96
	} else if alEqual(op, "movupd-xm") {
		return 97
	} else if alEqual(op, "movupd-mx") {
		return 98
	} else if alEqual(op, "movss-xm") {
		return 114
	} else if alEqual(op, "movss-mx") {
		return 115
	} else if alEqual(op, "mulss-xx") {
		return 119
	} else if alEqual(op, "mulps-xx") {
		return 170
	} else if alEqual(op, "movsxd-rx32") {
		return 120
	} else if alEqual(op, "mov-rm32") {
		return 135
	} else if alEqual(op, "mov-mr32") {
		return 136
	} else if alEqual(op, "movzx-rb") {
		return 141
	} else if alEqual(op, "mov-mi64") {
		return 142
	} else if alEqual(op, "movsx-rm16") {
		return 143
	} else if alEqual(op, "mov-mr16") {
		return 144
	} else if alEqual(op, "movsx-rr") {
		return 145
	} else if alEqual(op, "mov-gsi64") {
		return 150
	} else if alEqual(op, "movdqu-mx") {
		return 151
	} else if alEqual(op, "movdqa-xx") {
		return 152
	} else {
		return xaOpIdBad(op)
	}
}

// Map 'p'-prefixed IR mnemonics (push/pop/popcnt/pause/SSE/SSSE3 packed ops) to dense opcode IDs.
func xaOpIdP(op string) int64 {
	if alEqual(op, "push") {
		return 18
	} else if alEqual(op, "pop") {
		return 19
	} else if alEqual(op, "push-i") {
		return 20
	} else if alEqual(op, "popcnt-rr") {
		return 69
	} else if alEqual(op, "pause") {
		return 75
	} else if alEqual(op, "pcmpeqb-xx") {
		return 82
	} else if alEqual(op, "por-xx") {
		return 83
	} else if alEqual(op, "pmovmskb-rx") {
		return 84
	} else if alEqual(op, "punpcklqdq-xx") {
		return 85
	} else if alEqual(op, "punpckhqdq-xx") {
		return 153
	} else if alEqual(op, "paddd-xx") {
		return 154
	} else if alEqual(op, "pshufd-xxi") {
		return 155
	} else if alEqual(op, "pshufb-xx") {
		return 156
	} else if alEqual(op, "palignr-xxi") {
		return 157
	} else if alEqual(op, "pxor-xx") {
		return 168
	} else {
		return xaOpIdBad(op)
	}
}

// Map 's'-prefixed IR mnemonics (sub/sbb/shifts/syscall/SSE scalar/setcc/SHA-NI) to opcode IDs.
func xaOpIdS(op string) int64 {
	if alEqual(op, "sub-ri") {
		return 12
	} else if alEqual(op, "sub-rr") {
		return 24
	} else if alEqual(op, "sbb-rr") {
		return 30
	} else if alEqual(op, "shl-ri") {
		return 34
	} else if alEqual(op, "shr-ri") {
		return 35
	} else if alEqual(op, "sar-ri") {
		return 36
	} else if alEqual(op, "syscall") {
		return 53
	} else if alEqual(op, "shl-rcl") {
		return 57
	} else if alEqual(op, "shr-rcl") {
		return 58
	} else if alEqual(op, "sar-rcl") {
		return 67
	} else if alEqual(op, "subsd-xx") {
		return 87
	} else if alEqual(op, "sqrtsd-xx") {
		return 90
	} else if alEqual(op, "setcc") {
		return 140
	} else if alEqual(op, "sha256rnds2-xx") {
		return 158
	} else if alEqual(op, "sha256msg1-xx") {
		return 159
	} else if alEqual(op, "sha256msg2-xx") {
		return 160
	} else {
		return xaOpIdBad(op)
	}
}

// Map primary AVX/AVX2/FMA 'v'-prefixed f64 and vzeroupper IR mnemonics to opcode IDs.
func xaOpIdV(op string) int64 {
	if alEqual(op, "vzeroupper") {
		return 105
	} else if alEqual(op, "vmovupd-ym") {
		return 106
	} else if alEqual(op, "vmovupd-my") {
		return 107
	} else if alEqual(op, "vaddpd-yyy") {
		return 108
	} else if alEqual(op, "vmulpd-yyy") {
		return 109
	} else if alEqual(op, "vfmadd231pd-yyy") {
		return 110
	} else if alEqual(op, "vfmadd231sd-xxx") {
		return 161
	} else if alEqual(op, "vbroadcastsd-ym") {
		return 111
	} else if alEqual(op, "vextractf128-xyi") {
		return 112
	} else if alEqual(op, "vpxor-yyy") {
		return 113
	} else {
		return xaOpIdV2(op)
	}
}

// Map secondary AVX/AVX2/FMA 'v'-prefixed f32 and packed-integer IR mnemonics to opcode IDs.
func xaOpIdV2(op string) int64 {
	if alEqual(op, "vmovups-ym") {
		return 121
	} else if alEqual(op, "vmovups-my") {
		return 122
	} else if alEqual(op, "vaddps-yyy") {
		return 123
	} else if alEqual(op, "vmulps-yyy") {
		return 124
	} else if alEqual(op, "vfmadd231ps-yyy") {
		return 125
	} else if alEqual(op, "vfmadd231ss-xxx") {
		return 162
	} else if alEqual(op, "vbroadcastss-ym") {
		return 126
	} else if alEqual(op, "vmovdqu-ym") {
		return 127
	} else if alEqual(op, "vmovdqu-my") {
		return 128
	} else if alEqual(op, "vpaddd-yyy") {
		return 129
	} else if alEqual(op, "vpmulld-yyy") {
		return 130
	} else if alEqual(op, "vpcmpeqb-yyy") {
		return 131
	} else if alEqual(op, "vpmovmskb-ry") {
		return 132
	} else if alEqual(op, "vpbroadcastb-yx") {
		return 133
	} else if alEqual(op, "vcvtps2pd-ym") {
		return 134
	} else if alEqual(op, "vmovapd-yy") {
		return 164
	} else if alEqual(op, "vbroadcastsd-yx") {
		return 165
	} else if alEqual(op, "vbroadcastss-yx") {
		return 166
	} else if alEqual(op, "vcvtps2pd-yx") {
		return 167
	} else if alEqual(op, "vpmovsxdq-ym") {
		return 171
	} else if alEqual(op, "vpaddq-yyy") {
		return 172
	} else if alEqual(op, "vpmovsxdq-yx") {
		return 173
	} else if alEqual(op, "vpor-yyy") {
		return 174
	} else if alEqual(op, "vfmadd213pd-yyy") {
		return 175
	} else if alEqual(op, "vfmadd213ps-yyy") {
		return 176
	} else {
		return xaOpIdBad(op)
	}
}

// Dispatch an IR mnemonic string (or passthrough integer ID) by first byte to its numeric opcode.
func xaOpId(op any) int64 {
	if numberp(op) {
		return op
	} else if (alLen(op) == 0) {
		panic("Empty IR opcode")
	} else {
		__xar_case_k := alAt(op, 0)
		switch __xar_case_k {
		case 97:
			return xaOpIdA(op)
		case 98:
			if alEqual(op, "bsf-rr") {
				return 78
			} else if alEqual(op, "bsr-rr") {
				return 139
			} else if alEqual(op, "bswap32") {
				return 138
			} else {
				return xaOpIdBad(op)
			}
		case 99:
			return xaOpIdC(op)
		case 100:
			if alEqual(op, "div-r") {
				return 65
			} else if alEqual(op, "divsd-xx") {
				return 89
			} else {
				return xaOpIdBad(op)
			}
		case 105:
			if alEqual(op, "imul-rr") {
				return 37
			} else if alEqual(op, "imul-r") {
				return 64
			} else if alEqual(op, "idiv-r") {
				return 66
			} else if alEqual(op, "imul-rri") {
				return 77
			} else {
				return xaOpIdBad(op)
			}
		case 106:
			if alEqual(op, "jcc") {
				return 5
			} else if alEqual(op, "jcc-s") {
				return 6
			} else if alEqual(op, "jmp") {
				return 7
			} else if alEqual(op, "jmp-s") {
				return 8
			} else if alEqual(op, "jmp-r") {
				return 60
			} else {
				return xaOpIdBad(op)
			}
		case 108:
			if alEqual(op, "label") {
				return 0
			} else if alEqual(op, "lea-rm") {
				return 14
			} else if alEqual(op, "lea-rip") {
				return 15
			} else if alEqual(op, "lea-sib") {
				return 148
			} else if alEqual(op, "lock-xadd-mr") {
				return 72
			} else if alEqual(op, "lock-xchg-mr") {
				return 73
			} else if alEqual(op, "lock-cmpxchg-mr") {
				return 74
			} else {
				return xaOpIdBad(op)
			}
		case 109:
			return xaOpIdM(op)
		case 110:
			if alEqual(op, "neg-r") {
				return 61
			} else if alEqual(op, "not-r") {
				return 62
			} else {
				return xaOpIdBad(op)
			}
		case 111:
			if alEqual(op, "or-rr") {
				return 25
			} else if alEqual(op, "or-ri") {
				return 32
			} else {
				return xaOpIdBad(op)
			}
		case 112:
			return xaOpIdP(op)
		case 113:
			if alEqual(op, "quad-data") {
				return 46
			} else if alEqual(op, "quad-label") {
				return 47
			} else {
				return xaOpIdBad(op)
			}
		case 114:
			if alEqual(op, "ret") {
				return 21
			} else if alEqual(op, "rep-movsb") {
				return 54
			} else if alEqual(op, "rep-movsq") {
				return 55
			} else if alEqual(op, "rdtsc") {
				return 68
			} else if alEqual(op, "ror-ri32") {
				return 137
			} else {
				return xaOpIdBad(op)
			}
		case 115:
			return xaOpIdS(op)
		case 116:
			if alEqual(op, "test-ri") {
				return 13
			} else if alEqual(op, "test-rr") {
				return 28
			} else {
				return xaOpIdBad(op)
			}
		case 117:
			if alEqual(op, "ucomisd-xx") {
				return 91
			} else if alEqual(op, "unpcklpd-xx") {
				return 101
			} else if alEqual(op, "unpckhpd-xx") {
				return 102
			} else {
				return xaOpIdBad(op)
			}
		case 118:
			return xaOpIdV(op)
		case 120:
			if alEqual(op, "xor-rr") {
				return 27
			} else if alEqual(op, "xor-rr32") {
				return 163
			} else if alEqual(op, "xor-ri") {
				return 33
			} else if alEqual(op, "xgetbv") {
				return 104
			} else {
				return xaOpIdBad(op)
			}
		case 122:
			if alEqual(op, "zero-bytes") {
				return 49
			} else {
				return xaOpIdBad(op)
			}
		default:
			return xaOpIdBad(op)
		}
	}
}

// Tail-recursively convert any string-head IR instructions into dense numeric-opcode form.
func xaNormInstsLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if numberp(op) {
			return xaNormInstsLoop(alTail(xs), alCons(ins, acc))
		} else {
			nins := alCons(xaOpId(op), alTail(ins))
			return xaNormInstsLoop(alTail(xs), alCons(nins, acc))
		}
	}
}

// Fast-path scan checking whether an instruction list still contains string mnemonics needing normalization.
func xaHasStrOpP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (numberp(alHead(alHead(xs))) == nil) {
		return true
	} else {
		return xaHasStrOpP(alTail(xs))
	}
}

// Normalize an IR stream to numeric opcodes only if any string mnemonics are present.
func xaNormInsts(xs any) any {
	if (xaHasStrOpP(xs) == nil) {
		return xs
	} else {
		return xaNormInstsLoop(xs, nil)
	}
}

// Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator.
func xaOp0(op any, acc any) any {
	return alCons([]any{xaOpId(op)}, acc)
}

// Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator.
func xaOp1(op any, x any, acc any) any {
	return alCons([]any{xaOpId(op), x}, acc)
}

// Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator.
func xaOp2(op any, x any, y any, acc any) any {
	return alCons([]any{xaOpId(op), x, y}, acc)
}

// Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator.
func xaOp3(op any, x any, y any, z any, acc any) any {
	return alCons([]any{xaOpId(op), x, y, z}, acc)
}

// Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged.
func xaAsmIsXaSymP(s any) any {
	if (symbolp(s) == nil) {
		return nil
	} else {
		st := stringDowncase(alStr(s))
		return ((alLen(st) >= 3) && alEqual(alSub(st, 0, 3), "xa-"))
	}
}

// Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines.
func xaAsmForbidNestedP(s any) any {
	if (symbolp(s) == nil) {
		return nil
	} else {
		st := stringDowncase(alStr(s))
		return (alEqual(st, "xa-asm") ||
			alEqual(st, "xa-emit") ||
			alEqual(st, "xa-cmod-upd") ||
			alEqual(st, "xa-fnctx-upd"))
	}
}

// Verify an S-expression operand list is nil-terminated before macro-expanding IR steps.
func xaAsmProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaAsmProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper.
func xaAsmStep(op any) any {
	if (symbolp(op) && (!(op == nil)) && (!(alEq(op, true)))) {
		if alTruthy(xaAsmForbidNestedP(op)) {
			panic(alCat("xa-asm: nested macro step not allowed: ", alStr(op)))
		} else {
			return op
		}
	} else if (pairp(op) && alTruthy(xaAsmIsXaSymP(alHead(op)))) {
		if alTruthy(xaAsmForbidNestedP(alHead(op))) {
			panic(alCat("xa-asm: nested macro step not allowed: ", alStr(alHead(op))))
		} else {
			return op
		}
	} else if (pairp(op) && symbolp(alHead(op)) && alTruthy(xaAsmProperListP(alTail(op)))) {
		mn := stringDowncase(alStr(alHead(op)))
		id := xaOpId(mn)
		args := alTail(op)
		n := xaListLen(args)
		if alEqual(n, 0) {
			return []any{alSym("xa-op0"), id}
		} else if alEqual(n, 1) {
			return []any{alSym("xa-op1"), id, nth(0, args)}
		} else if alEqual(n, 2) {
			return []any{alSym("xa-op2"), id, nth(0, args), nth(1, args)}
		} else if alEqual(n, 3) {
			return []any{alSym("xa-op3"), id, nth(0, args), nth(1, args), nth(2, args)}
		} else {
			panic(alCat("xa-asm: invalid operand count for ", mn))
		}
	} else {
		panic("xa-asm: invalid instruction form")
	}
}

// Tail-recursively expand every step in an xa-asm body into a list of ->> pipeline forms.
func xaAsmStepsLoop(ops any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAsmStepsLoop(alTail(ops), alCons(xaAsmStep(alHead(ops)), acc))
	}
}

// Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>.
// macro
func xaAsm(acc any, ops ...any) any {
	return alCons(alSym("->>"), alCons(acc, xaAsmStepsLoop(ops, nil)))
}

// Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper.
func xaEmitStep(op any) any {
	if (symbolp(op) && (!(op == nil)) && (!(alEq(op, true)))) {
		if alTruthy(xaAsmForbidNestedP(op)) {
			panic(alCat("xa-emit: nested macro step not allowed: ", alStr(op)))
		} else {
			return op
		}
	} else if (pairp(op) && alTruthy(xaAsmIsXaSymP(alHead(op)))) {
		if alTruthy(xaAsmForbidNestedP(alHead(op))) {
			panic(alCat("xa-emit: nested macro step not allowed: ", alStr(alHead(op))))
		} else {
			return op
		}
	} else if (pairp(op) && symbolp(alHead(op)) && alTruthy(xaAsmProperListP(alTail(op)))) {
		mn := stringDowncase(alStr(alHead(op)))
		id := xaOpId(mn)
		args := alTail(op)
		n := xaListLen(args)
		if (n > 4) {
			panic(alCat("xa-emit: invalid operand count for ", mn))
		} else {
			return []any{alSym("xa-cmod-emit"), alCons(alSym("list"), alCons(id, args))}
		}
	} else {
		panic("xa-emit: invalid instruction form")
	}
}

// Tail-recursively expand every step in an xa-emit body into a list of ->> pipeline forms.
func xaEmitStepsLoop(ops any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaEmitStepsLoop(alTail(ops), alCons(xaEmitStep(alHead(ops)), acc))
	}
}

// Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>.
// macro
func xaEmit(mod any, ops ...any) any {
	return alCons(alSym("->>"), alCons(mod, xaEmitStepsLoop(ops, nil)))
}

// (xa-sys-fn-onto NAME PARAMS BODY ACC) lowers a routine body (the registry-gated public entry point; the ungated
// emitter xa-sys-emit-routine is for the registry path and the frontend selftest only) to the SAME instruction list `xa-asm` builds (same
// opcodes, same labels), so it can replace hand-written (xa-asm acc (mov-rr ..) ...) lists byte for byte. ACC is the
// LAST argument, so it also works as a step inside (xa-asm acc ...) / (->> acc ...). PARAMS and BODY are quoted data
// (quasiquote for computed label names); BODY = ATTR... STMT...
//   NAME    "label" (no '.')               PARAMS  ((local reg) ...)  locals are bound to EXPLICIT registers
//   ATTR    (result reg) (clobbers reg...) (may-gc)   -- no register allocator: the programmer names registers
// Statements: (set D E) E = reg|int|(load64 p off)|(load8 p off)|(lea p off)|(tls off)|(sym "l")|(sym-val "l");
//   (store64 p off v) (store8 p off v) (tls-store off v); (add|sub|and|or|xor|shl|shr|sar|mul D X); (cmp A B) (test A B);
//   32-bit: (set D (load32 P OFF)) = zero-extending mov r32,[m]; (store32 P OFF V); (ror32 D N<32); (bswap32 D)
//   atomics: (lock-xadd P OFF V) (lock-xchg P OFF V) (lock-cmpxchg P OFF V)  [lock xadd/xchg/cmpxchg qword [P+OFF], V; xadd/xchg write V, cmpxchg compares with and writes rax, flags are usable by jump-if]
//   (neg r) (not r) (shl-cl r) (shr-cl r) (sar-cl r) (mul-wide r) (imul-wide r) (div r) (idiv r) (cqo) (cmov CC D S)
//   (mul3 D S IMM32) (adc D S) (sbb D S) (rep-movsb) (jump-if sign|nosign T) (sign flag after test/arith)
//   (mov32 D S) (syscall) (push r) (pop r) (call-r r [nogc]) (jump-r r [nogc]);
//   indexed memory: (set D (load64x B I)) (set D (load8x B I)) (set D (load32x B I)) (store64x B I V) (store8x B I V) (store32x B I V)  [B + I*8 / B + I / B + I*4];
//   leaf frame: (frame-enter N) ... (frame-leave)  (push rbp; mov rbp,rsp; sub rsp,N ; rbp-relative -N..-8);
//   (alloca N D) scratch below the frame, address in D; (falls-into "next") continue into the next registered routine;
//   (jump T) (jump-if CC T) (call T) (tail-call T) (label L) (entry "global-alias") (ret) (prologue N RAW) (epilogue)
//   (epilogue-tail T) (reg local rN) (extern "name" gc|nogc|fatal) (raw (ir-op operand...));  T = "name" strings
//   (if (CC A B) (then S...) [(else S...)]) (while (CC A B) S...) (loop S...) (break) (continue) (break-if (CC A B))
// CC = eq ne ult uge ule ugt lt ge le gt ovf (jcc o).  (jump-r r fatal): unchecked noreturn indirect jump, allowed in a frame.  Registers: rax rcx rdx rbx rsp rbp rsi rdi r8..r15, heap-ptr=r12, heap-limit=r13.
// WHAT THIS IS: an authoring discipline for TRUSTED compiler source, i.e. a lint that catches the classes of mistakes
// found in review. It is NOT a security boundary and makes no claim against hostile input (its input is the
// compiler's own runtime source), and it is not a verifier of the emitted machine code.
// ENFORCED (each item has regression tests in xa-sys-selftest; nothing else is claimed):
//  * shapes and operand ranges for every op, raw included: register operands 0..15, shift counts 0..63,
//    displacements / compare / arithmetic immediates 32-bit, mov-ri constants in [-2^63, 2^64), no floats;
//  * targets: every call/jump target is a known runtime ABI (xa-sys-abi-*, or an (extern ...) declared at the top
//    level BEFORE its first use) or a label of this routine (labels must start with NAME. ; generated labels cannot
//    be jumped to); unknown targets are rejected;
//  * may-gc: a call/jump to a GC-capable routine (table, any rt_alloc*/rt_gc*/*_alloc* global name, extern gc, and
//    every indirect call-r/jump-r unless written (... nogc), which is an ASSERTION nobody checks) is rejected unless
//    the routine is marked (may-gc). The nogc/fatal ABI entries (tables, and the externs of every routine in
//    xa-sys-ported-routines; xa-sys-fn-onto refuses unregistered routines) are machine-checked by xa-sys-selftest
//    against the emitted runtime call graph, where call-r/jmp-r count as reaching the allocator. rt_fatal and
//    rt_sb_unwind_cstr are axiomatic noreturn roots. NOT checked: that a (may-gc) routine spills and reloads its
//    live pointers, and that caller-saved registers are not live across a call;
//  * clobbers: a written callee-saved register (rbx rsp rbp r12-r15) must be listed in (clobbers ...) (caller-saved
//    ones are rejected in the list). Implicit effects (mul/div/cqo write rax/rdx, syscall rax/rcx/r11, shifts read
//    cl, div reads rdx:rax) are recorded but have NO effect on any check: implicit reads and writes are unchecked;
//  * structured stack discipline: push/pop depth is tracked per path (unreachable paths do not contribute), pop
//    needs a push, depth must be 0 at ret/external jumps/tail-calls/epilogues (local jumps and labels carry a recorded depth, all paths must agree), if arms and loop exits must agree and
//    loop bodies must balance. rsp (and rbp in a prologued routine) may appear only as a destination, a memory base
//    or a compare operand: copying or combining it into another register is rejected for EVERY op, stores with base
//    rsp and lea of rsp are rejected. A routine that writes rsp directly needs (clobbers rsp) and is then on its own;
//  * reachability: a statement after a terminator (ret/jump/tail-call/epilogue/epilogue-tail/jump-r/break/continue/
//    call to a fatal routine) is rejected until the next label, and a routine whose end is reachable is rejected;
//  * frames: (prologue N RAW) appears once at the top level (never inside if/while/loop, never after an (entry) or
//    (frame-enter)); only straight-line FRAMELESS code may precede it (no label/entry, empty push stack, no jump/call/
//    address-of a label of this routine, no write to a callee-saved register without (clobbers ...), no memory access
//    through rbp, which would be the caller's frame); a jump to a machine-checked fatal ABI routine is allowed from
//    inside a frame; (jump-r r fatal) is an UNCHECKED author assertion that every target never returns; N in 3..4096, RAW a multiple of 8
//    (existing hand asm does not 16-byte align frames); rbp is never written; DIRECT rbp-relative accesses (sys and
//    raw) must hit the local slots -40 .. -(8*(N+1)+RAW); ret and any jump/tail-call to a non-local target are
//    rejected in a prologued routine (use (epilogue) / (epilogue-tail T), T outside the routine); the epilogue must
//    be present, and code after it is unreachable. (frame-enter N) is the same discipline for the plain leaf frame
//    (window -N .. -8, left by frame-leave); indexed accesses with an rbp base inside a frame are rejected, and the
//    address (alloca N D) returns is NOT tracked. NOT checked: pointers derived with (lea rbp ..) and then moved or
//    offset through another register;
//  * labels: local labels start with NAME. , no duplicates, no NAME.L<digits>; entry aliases are global, unique and
//    never after a prologue; a routine may not redefine a label already in ACC; routine names may not contain '.'.
//    A collision with a label of a hand-written routine emitted LATER is detected only by the selftest (duplicate
//    labels in the emitted runtime).
// NOT checked: the PARAMS registers and (result r) are documentation plus local-name aliases (distinct registers
// required); `raw` accepts only the same whitelist of straight-line ops as the statements; stack depth, memory
// safety and machine-code correctness are otherwise the author's responsibility.
// Generated labels are NAME.L<n> with a per-routine counter (deterministic).
// Map Alien-S register names (rax..r15 plus heap-ptr=r12, heap-limit=r13) to hardware numbers 0..15.
func xaSysRegNum(nm any) any {
	if alEqual(nm, "rax") {
		return 0
	} else if alEqual(nm, "rcx") {
		return 1
	} else if alEqual(nm, "rdx") {
		return 2
	} else if alEqual(nm, "rbx") {
		return 3
	} else if alEqual(nm, "rsp") {
		return 4
	} else if alEqual(nm, "rbp") {
		return 5
	} else if alEqual(nm, "rsi") {
		return 6
	} else if alEqual(nm, "rdi") {
		return 7
	} else if alEqual(nm, "r8") {
		return 8
	} else if alEqual(nm, "r9") {
		return 9
	} else if alEqual(nm, "r10") {
		return 10
	} else if alEqual(nm, "r11") {
		return 11
	} else if alEqual(nm, "r12") {
		return 12
	} else if alEqual(nm, "r13") {
		return 13
	} else if alEqual(nm, "r14") {
		return 14
	} else if alEqual(nm, "r15") {
		return 15
	} else if alEqual(nm, "heap-ptr") {
		return 12
	} else if alEqual(nm, "heap-limit") {
		return 13
	} else {
		return nil
	}
}

// Convert a non-boolean symbol into its lowercased Alien-S identifier string, or nil otherwise.
func xaSysSymName(x any) any {
	if (symbolp(x) && (!(x == nil)) && (!(alEq(x, true)))) {
		return stringDowncase(alStr(x))
	} else {
		return nil
	}
}

// Check that an Alien-S numeric literal is a non-float fixnum within the 63-bit signed range.
func xaSysIntP(v any) any {
	return (numberp(v) && (!f64p(v)) && (v >= -4611686018427387904) && (v <= 4611686018427387903))
}

// Validate that an Alien-S immediate or displacement fits in a signed 32-bit x86-64 encoding.
func xaSysI32P(v any) any {
	return alAnd(xaSysIntP(v), func() any { return ((v >= -2147483648) && (v <= 2147483647)) })
}

// Validate that an Alien-S 64-bit shift count is an integer in 0..63.
func xaSysShiftP(v any) any {
	return alAnd(xaSysIntP(v), func() any { return ((v >= 0) && (v <= 63)) })
}

// Validate that an integer register operand is a valid x86-64 GPR index 0..15.
func xaSysRegP(v any) any {
	return alAnd(xaSysIntP(v), func() any { return ((v >= 0) && (v <= 15)) })
}

// Validate that an Alien-S 64-bit immediate fits in [-2^63, 2^64) and is not an f64.
func xaSysI64P(v any) any {
	return (numberp(v) &&
		(!f64p(v)) &&
		(v >= (0 - (2147483648 * 4294967296))) &&
		(v < (4294967296 * 4294967296)))
}

// Test whether a string begins with a given prefix without allocating slices when too short.
func xaSysPrefixP(str1 string, pfx string) bool {
	return ((alLen(str1) >= alLen(pfx)) && alEqual(alSub(str1, 0, alLen(pfx)), pfx))
}

// Linear substring search used to classify Alien-S label names and allocator patterns.
func xaSysContainsLoop(str1 string, pat string, i int64) bool {
	if ((i + alLen(pat)) > alLen(str1)) {
		return nil
	} else if alEqual(alSub(str1, i, (i + alLen(pat))), pat) {
		return true
	} else {
		return xaSysContainsLoop(str1, pat, (i + 1))
	}
}

// Verify that a label suffix consists solely of ASCII decimal digits (for NAME.L<n> reservation).
func xaSysDigitsP(str1 string, i int64) bool {
	if (i >= alLen(str1)) {
		return true
	} else if ((alAt(str1, i) >= 48) && (alAt(str1, i) <= 57)) {
		return xaSysDigitsP(str1, (i + 1))
	} else {
		return nil
	}
}

// Detect labels matching the compiler-reserved NAME.L<digits> pattern so user labels cannot collide.
func xaSysGenNameP(nm string, pfx string) bool {
	return alAnd(
		xaSysPrefixP(nm, alCat(pfx, ".L")),
		func() any {
			return alAnd((alLen(nm) > (alLen(pfx) + 2)), func() any { return xaSysDigitsP(nm, (alLen(pfx) + 2)) })
		},
	)
}

// Look up a local register alias in the Alien-S parameter/reg association list.
func xaSysEnvFind(env []any, nm string) any {
	if (env == nil) {
		return nil
	} else if alEqual(alHead(alHead(env)), nm) {
		return nth(1, alHead(env))
	} else {
		return xaSysEnvFind(alTail(env), nm)
	}
}

// Resolve an Alien-S register symbol through local aliases first, then hardware register names.
func xaSysRegOf(x any, env []any) any {
	nm := xaSysSymName(x)
	if (nm == nil) {
		return nil
	} else {
		b := xaSysEnvFind(env, nm)
		if (b == nil) {
			return xaSysRegNum(nm)
		} else {
			return b
		}
	}
}

// Linear membership test over Alien-S keyword, ABI, register, and label lists.
func xaSysMemq[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), x) {
		return true
	} else {
		return xaSysMemq(x, alTail(xs))
	}
}

// Tail-recursively reverse-append a prefix list onto a tail list for Alien-S state updates.
func xaSysRevapp[A any](acc []A, tail []A) []A {
	if (acc == nil) {
		return tail
	} else {
		return xaSysRevapp(alTail(acc), alCons(alHead(acc), tail))
	}
}

// compile state: (steps ctr err env written may-gc loops used defined pro prefix clobbers externs epilogue
//                 frame-bytes depth reachable nest window-top falls-into label-depth-table rbp-unframed-use)   [slots 0..21]
// Slots added after the original layout are NAMED (never a bare literal, so two features cannot silently share one):
// xa-sys-slot-falls = 19, xa-sys-slot-ldepth = 20, xa-sys-slot-rbpuse = 21 (set when memory is addressed through rbp with no frame yet); xa-sys-state-size is the length of the initial state in xa-sys-compile.
// tests/alien_s_selftest.aln asserts the names are distinct, in range, and that no bare 19/20 slot index appears here.
// Named index (19) of the falls-into target slot in the 22-element Alien-S compile state.
func xaSysSlotFalls() any {
	return 19
}

// Named index (20) of the local-label push-depth table in the Alien-S compile state.
func xaSysSlotLdepth() any {
	return 20
}

// Named index (21) recording unframed rbp memory reads so a later prologue rejects them.
func xaSysSlotRbpuse() any {
	return 21
}

// Named index (22) recording an explicit (caller-frame lo hi) window for frameless rbp stores.
func xaSysSlotCframe() any {
	return 22
}

// Expected tuple length (23) of the Alien-S compile state vector, verified by selftest.
func xaSysStateSize() any {
	return 23
}

// Tail-recursively rebuild the Alien-S compile state list with one slot replaced.
func xaSysStSetLoop(xs any, i any, v any, k any, acc any) any {
	if alEqual(k, i) {
		return xaSysRevapp(acc, alCons(v, alTail(xs)))
	} else {
		return xaSysStSetLoop(alTail(xs), i, v, (k + 1), alCons(alHead(xs), acc))
	}
}

// Functionally update a single numbered slot in the immutable Alien-S compile state.
func xaSysStSet(st any, i any, v any) any {
	return xaSysStSetLoop(st, i, v, 0, nil)
}

// Record the first Alien-S lint/compile error in state slot 2 while preserving earlier errors.
func xaSysErr(st any, msg any) any {
	if (nth(2, st) == nil) {
		return xaSysStSet(st, 2, msg)
	} else {
		return st
	}
}

// Prepend one lowered IR step or frame marker onto the Alien-S state's step list.
func xaSysEmit(st any, step any) any {
	return xaSysStSet(st, 0, alCons(step, nth(0, st)))
}

// Build a zero-operand numeric-opcode IR instruction list for Alien-S emission.
func xaSysOp0(mn any) any {
	return []any{xaOpId(mn)}
}

// Build a one-operand numeric-opcode IR instruction list for Alien-S emission.
func xaSysOp1(mn any, a any) any {
	return []any{xaOpId(mn), a}
}

// Build a two-operand numeric-opcode IR instruction list for Alien-S emission.
func xaSysOp2(mn any, a any, b any) any {
	return []any{xaOpId(mn), a, b}
}

// Build a three-operand numeric-opcode IR instruction list for Alien-S emission.
func xaSysOp3(mn any, a any, b any, c any) any {
	return []any{xaOpId(mn), a, b, c}
}

// Verify an Alien-S form is a proper nil-terminated list before inspecting its head or length.
func xaSysProperP(f any) any {
	return xaAsmProperListP(f)
}

// Extract the lowercased operator name of a well-formed Alien-S S-expression statement.
func xaSysHead(f any) any {
	if (pairp(f) && alTruthy(xaSysProperP(f))) {
		return xaSysSymName(alHead(f))
	} else {
		return nil
	}
}

// label operand: a string (build computed names with quasiquote/cat in the calling emitter), else nil
func xaSysLblOp(x any) any {
	if stringp(x) {
		return x
	} else {
		return nil
	}
}

// Format a deterministic per-routine generated control-flow label NAME.L<n>.
func xaSysGenLabel(st any, n any) any {
	return alCat(nth(10, st), ".L", alStr(n))
}

// ---- known routine ABIs ----
// "gc" = may allocate / collect; "nogc" = never reaches rt_alloc/rt_gc; "fatal" = never returns to its caller
// (error exit). Every nogc and fatal entry is machine-checked against the emitted runtime by xa-sys-selftest;
// the two roots are axioms (rt_fatal prints and exit_group(1)s or unwinds to a catch frame; rt_sb_unwind_cstr
// restores the sandbox host context). A routine may also declare (extern "x" nogc|fatal|gc) in its own body: the
// selftest verifies the registered routines' nogc/fatal externs the same way.
// Return the built-in table of runtime routines known to allocate or trigger GC.
func xaSysAbiGcNames() any {
	return []any{
		"rt_alloc",
		"rt_alloc_big",
		"rt_alloc_cell",
		"rt_alloc_clo",
		"rt_alloc_large",
		"rt_alloc_retry",
		"rt_alloc_slow",
		"rt_gc",
		"rt_gc_copy",
		"rt_gc_chkmin",
		"rt_gc_major",
		"rt_gc_msz",
		"rt_b_cons",
		"rt_cons_slow",
	}
}

// Return the built-in table of runtime helpers machine-checked to never reach GC.
func xaSysAbiNogcNames() any {
	return []any{
		"rt_b_car",
		"rt_b_cdr",
		"rt_b_cadr",
		"rt_b_cddr",
		"rt_b_caar",
		"rt_b_cdar",
		"rt_ret_nil",
		"rt_ret_t",
	}
}

// Return the axiomatic noreturn fatal error roots (rt_fatal and rt_sb_unwind_cstr).
func xaSysAbiFatalRoots() any {
	return []any{"rt_fatal", "rt_sb_unwind_cstr"}
}

// Return built-in error helper routines machine-checked to never return to callers.
func xaSysAbiFatalHelpers() any {
	return []any{
		"rt_err_pair",
		"rt_sandbox_fuel_err",
		"rt_bytes_notstr",
		"rt_prim_oob",
		"rt_io_err",
		"rt_os_notstr",
		"rt_sandbox_mem_err",
		"rt_ux_notnum",
	}
}

// Heuristically classify any rt_alloc*, rt_gc*, or *_alloc* runtime label as GC-capable.
func xaSysGcByNameP(nm any) any {
	return alOr(
		xaSysPrefixP(nm, "rt_alloc"),
		func() any {
			return alOr(xaSysPrefixP(nm, "rt_gc"), func() any { return xaSysContainsLoop(nm, "_alloc", 0) })
		},
	)
}

// Look up a routine's static GC/nogc/fatal ABI classification from the built-in tables.
func xaSysAbiStatic(nm any) any {
	if alTruthy(xaSysMemq(nm, xaSysAbiGcNames())) {
		return "gc"
	} else if alTruthy(xaSysMemq(nm, xaSysAbiFatalRoots())) {
		return "fatal"
	} else if alTruthy(xaSysGcByNameP(nm)) {
		return "gc"
	} else if alTruthy(xaSysMemq(nm, xaSysAbiNogcNames())) {
		return "nogc"
	} else if alTruthy(xaSysMemq(nm, xaSysAbiFatalHelpers())) {
		return "fatal"
	} else {
		return nil
	}
}

// Look up a routine's ABI classification from per-routine (extern ...) declarations.
func xaSysAbiExtern(nm any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(alHead(xs)), nm) {
		return nth(1, alHead(xs))
	} else {
		return xaSysAbiExtern(nm, alTail(xs))
	}
}

// Resolve a target label's effective ABI class (static tables first, then local externs).
func xaSysAbiOf(nm any, st any) any {
	g := xaSysAbiStatic(nm)
	if (g == nil) {
		return xaSysAbiExtern(nm, nth(12, st))
	} else {
		return g
	}
}

// Reject calls or jumps to GC-capable routines unless the enclosing Alien-S routine declares (may-gc).
func xaSysCheckGc(st any, g any, what any) any {
	if (alEqual(g, "gc") && (nth(5, st) == nil)) {
		return xaSysErr(st, alCat("call to GC-capable routine ", what, " from a routine not marked (may-gc)"))
	} else {
		return st
	}
}

// Test whether a label string belongs to the current Alien-S routine (prefixed with NAME.).
func xaSysLocalP(x any, st any) any {
	return xaSysPrefixP(x, alCat(nth(10, st), "."))
}

// register a call/jump target (local labels are never classified by name)
func xaSysTargetSt(x any, st any) any {
	if (!stringp(x)) {
		return xaSysErr(st, "bad call/jump target")
	} else if alTruthy(xaSysLocalP(x, st)) {
		return xaSysStSet(st, 7, alCons(x, nth(7, st)))
	} else {
		g := xaSysAbiOf(x, st)
		if (g == nil) {
			return xaSysStSet(st, 7, alCons(x, nth(7, st)))
		} else {
			return xaSysCheckGc(st, g, x)
		}
	}
}

// Validate and return a call/jump target operand string for Alien-S emission.
func xaSysTargetOp(x any) any {
	return xaSysLblOp(x)
}

// ---- condition codes ----
// Translate an Alien-S condition keyword (eq/ult/lt/ovf/...) to the x86-64 IR condition code.
func xaSysCc(nm any) any {
	if alEqual(nm, "eq") {
		return "e"
	} else if alEqual(nm, "ne") {
		return "ne"
	} else if alEqual(nm, "ult") {
		return "b"
	} else if alEqual(nm, "uge") {
		return "ae"
	} else if alEqual(nm, "ule") {
		return "be"
	} else if alEqual(nm, "ugt") {
		return "a"
	} else if alEqual(nm, "lt") {
		return "l"
	} else if alEqual(nm, "ge") {
		return "ge"
	} else if alEqual(nm, "le") {
		return "le"
	} else if alEqual(nm, "gt") {
		return "g"
	} else if alEqual(nm, "ovf") {
		return "o"
	} else {
		return nil
	}
}

// Translate an Alien-S condition keyword to its negated x86-64 IR condition code for branch inversion.
func xaSysCcInv(nm any) any {
	if alEqual(nm, "eq") {
		return "ne"
	} else if alEqual(nm, "ne") {
		return "e"
	} else if alEqual(nm, "ult") {
		return "ae"
	} else if alEqual(nm, "uge") {
		return "b"
	} else if alEqual(nm, "ule") {
		return "a"
	} else if alEqual(nm, "ugt") {
		return "be"
	} else if alEqual(nm, "lt") {
		return "ge"
	} else if alEqual(nm, "ge") {
		return "l"
	} else if alEqual(nm, "le") {
		return "g"
	} else if alEqual(nm, "gt") {
		return "le"
	} else if alEqual(nm, "ovf") {
		return "no"
	} else {
		return nil
	}
}

// Validate that a raw condition-code string is one of the 14 supported x86-64 Jcc/CMOVcc codes.
func xaSysCcRawP(c any) any {
	return xaSysMemq(c, []any{"o", "no", "b", "ae", "e", "ne", "be", "a", "s", "ns", "l", "ge", "le", "g"})
}

// ---- the single checked instruction emitter (statements and raw both go through it) ----
// operand roles: r register, i 32-bit imm, I 64-bit imm, d 32-bit displacement, s shift 0..63, t 32-bit tls offset,
// l label string, c condition-code string
func xaSysSpec(mn any) any {
	if alEqual(mn, "mov-rr") {
		return "rr"
	} else if alEqual(mn, "mov-ri") {
		return "rI"
	} else if alEqual(mn, "mov-rm") {
		return "rrd"
	} else if alEqual(mn, "mov-mr") {
		return "rdr"
	} else if alEqual(mn, "mov-mr8") {
		return "rdr"
	} else if alEqual(mn, "movzx-rm8") {
		return "rrd"
	} else if alEqual(mn, "lea-rm") {
		return "rrd"
	} else if alEqual(mn, "lea-rip") {
		return "rl"
	} else if alEqual(mn, "mov-rrip") {
		return "rl"
	} else if alEqual(mn, "mov-rgs") {
		return "rt"
	} else if alEqual(mn, "mov-gsr") {
		return "tr"
	} else if alEqual(mn, "mov-rm32") {
		return "rrd"
	} else if alEqual(mn, "mov-mr32") {
		return "rdr"
	} else if alTruthy(xaSysMemq(mn, []any{"lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"})) {
		return "rdr"
	} else if alEqual(mn, "ror-ri32") {
		return "rk"
	} else if alEqual(mn, "bswap32") {
		return "r"
	} else if alTruthy(xaSysMemq(mn, []any{"mov-rx64", "mov-xr64", "movzx-rx8", "mov-xr8", "mov-rx32", "mov-xr32"})) {
		return "rrr"
	} else {
		return xaSysSpec2(mn)
	}
}

// Return the operand-role format string for ALU, shift, unary, and zero-operand Alien-S ops.
func xaSysSpec2(mn any) any {
	if alTruthy(xaSysMemq(mn, []any{"add-ri", "sub-ri", "and-ri", "or-ri", "xor-ri", "cmp-ri", "test-ri"})) {
		return "ri"
	} else if alTruthy(xaSysMemq(
		mn,
		[]any{
			"add-rr",
			"sub-rr",
			"and-rr",
			"or-rr",
			"xor-rr",
			"cmp-rr",
			"test-rr",
			"imul-rr",
			"mov-rr32",
			"popcnt-rr",
			"bsf-rr",
			"bsr-rr",
			"adc-rr",
			"sbb-rr",
		},
	)) {
		return "rr"
	} else if alTruthy(xaSysMemq(mn, []any{"shl-ri", "shr-ri", "sar-ri"})) {
		return "rs"
	} else if alEqual(mn, "imul-rri") {
		return "rri"
	} else if alEqual(mn, "cmovcc") {
		return "crr"
	} else if alTruthy(xaSysMemq(
		mn,
		[]any{
			"neg-r",
			"not-r",
			"push",
			"pop",
			"shl-rcl",
			"shr-rcl",
			"sar-rcl",
			"mul-r",
			"imul-r",
			"div-r",
			"idiv-r",
			"call-r",
			"jmp-r",
		},
	)) {
		return "r"
	} else if alTruthy(xaSysMemq(mn, []any{"cqo", "syscall", "rep-movsb"})) {
		return ""
	} else {
		return nil
	}
}

// Validate one lowered operand against its single-character role code (r/i/I/d/s/k/t/l/c).
func xaSysArgBad(c any, a any) any {
	if alEqual(c, "r") {
		return (!alTruthy(xaSysRegP(a)))
	} else if alEqual(c, "i") {
		return (!alTruthy(xaSysI32P(a)))
	} else if alEqual(c, "I") {
		return (!alTruthy(xaSysI64P(a)))
	} else if alEqual(c, "d") {
		return (!alTruthy(xaSysI32P(a)))
	} else if alEqual(c, "s") {
		return (!alTruthy(xaSysShiftP(a)))
	} else if alEqual(c, "k") {
		return (!(alTruthy(xaSysShiftP(a)) && (a <= 31)))
	} else if alEqual(c, "t") {
		return (!alTruthy(xaSysI32P(a)))
	} else if alEqual(c, "l") {
		return (!stringp(a))
	} else if alEqual(c, "c") {
		return (!(stringp(a) && alTruthy(xaSysCcRawP(a))))
	} else {
		return true
	}
}

// Scan lowered operands against an op's spec string, returning the first failing index or nil.
func xaSysArgsBadAt(spec any, args any, i any) any {
	if (args == nil) {
		if alEqual(i, alLen(spec)) {
			return nil
		} else {
			return i
		}
	} else if (i >= alLen(spec)) {
		return i
	} else if alTruthy(xaSysArgBad(alSub(spec, i, (i + 1)), alHead(args))) {
		return i
	} else {
		return xaSysArgsBadAt(spec, alTail(args), (i + 1))
	}
}

// write class: which registers an op writes
func xaSysFirstWriteOps() any {
	return []any{
		"mov-rr",
		"mov-ri",
		"mov-rm",
		"movzx-rm8",
		"lea-rm",
		"lea-rip",
		"mov-rrip",
		"mov-rgs",
		"add-ri",
		"add-rr",
		"sub-ri",
		"sub-rr",
		"and-ri",
		"and-rr",
		"or-ri",
		"or-rr",
		"xor-ri",
		"xor-rr",
		"shl-ri",
		"shr-ri",
		"sar-ri",
		"imul-rr",
		"imul-rri",
		"neg-r",
		"not-r",
		"pop",
		"shl-rcl",
		"shr-rcl",
		"sar-rcl",
		"mov-rr32",
		"popcnt-rr",
		"bsf-rr",
		"bsr-rr",
		"mov-rx64",
		"movzx-rx8",
		"mov-rx32",
		"mov-rm32",
		"ror-ri32",
		"bswap32",
		"adc-rr",
		"sbb-rr",
	}
}

// Return the list of hardware register indices (explicit and implicit) modified by an IR instruction.
func xaSysWrites(mn any, args any) any {
	if alTruthy(xaSysMemq(mn, xaSysFirstWriteOps())) {
		return []any{alHead(args)}
	} else if alEqual(mn, "cmovcc") {
		return []any{nth(1, args)}
	} else if alTruthy(xaSysMemq(mn, []any{"lock-xadd-mr", "lock-xchg-mr"})) {
		return []any{nth(2, args)}
	} else if alEqual(mn, "lock-cmpxchg-mr") {
		return []any{0}
	} else if alTruthy(xaSysMemq(mn, []any{"mul-r", "imul-r", "div-r", "idiv-r"})) {
		return []any{0, 2}
	} else if alEqual(mn, "cqo") {
		return []any{2}
	} else if alEqual(mn, "rep-movsb") {
		return []any{1, 6, 7}
	} else if alEqual(mn, "syscall") {
		return []any{0, 1, 11}
	} else {
		return nil
	}
}

// Mark every register in a write list as modified in the Alien-S compile state.
func xaSysWrittenAll(st any, rs any) any {
	if (rs == nil) {
		return st
	} else {
		return xaSysWrittenAll(xaSysWritten(st, alHead(rs)), alTail(rs))
	}
}

// Record a modified register and reject writes to rbp once a prologue/frame is active.
func xaSysWritten(st any, r any) any {
	if (alEqual(r, 5) && alTruthy(nth(9, st))) {
		return xaSysErr(st, "writes rbp inside a routine with a prologue (the frame pointer is fixed)")
	} else if alTruthy(xaSysMemq(r, nth(4, st))) {
		return st
	} else {
		return xaSysStSet(st, 4, alCons(r, nth(4, st)))
	}
}

// memory roles: (base-index off-index kind)
func xaSysMemrole(mn any) any {
	if alEqual(mn, "mov-rm") {
		return []any{1, 2, "load"}
	} else if alEqual(mn, "movzx-rm8") {
		return []any{1, 2, "load"}
	} else if alEqual(mn, "mov-mr") {
		return []any{0, 1, "store"}
	} else if alEqual(mn, "mov-mr8") {
		return []any{0, 1, "store"}
	} else if alEqual(mn, "lea-rm") {
		return []any{1, 2, "lea"}
	} else if alEqual(mn, "mov-rm32") {
		return []any{1, 2, "load"}
	} else if alEqual(mn, "mov-mr32") {
		return []any{0, 1, "store"}
	} else if alTruthy(xaSysMemq(mn, []any{"lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"})) {
		return []any{0, 1, "store"}
	} else if alEqual(mn, "mov-rx64") {
		return []any{1, nil, "load"}
	} else if alEqual(mn, "movzx-rx8") {
		return []any{1, nil, "load"}
	} else if alEqual(mn, "mov-xr64") {
		return []any{0, nil, "store"}
	} else if alEqual(mn, "mov-xr8") {
		return []any{0, nil, "store"}
	} else if alEqual(mn, "mov-rx32") {
		return []any{1, nil, "load"}
	} else if alEqual(mn, "mov-xr32") {
		return []any{0, nil, "store"}
	} else {
		return nil
	}
}

// index of a register operand whose VALUE is copied into another register / pushed
// Enforce Alien-S memory safety rules: forbid rsp stores/lea, frameless rbp stores/lea (unless caller-frame bounded), and out-of-window or indexed rbp accesses.
func xaSysMemErr(what any, mn any, args any, st any) any {
	r := xaSysMemrole(mn)
	if (r == nil) {
		return nil
	} else {
		b := nth(nth(0, r), args)
		off := func() any { if (nth(1, r) == nil) { return nil }; return nth(nth(1, r), args) }()
		k := nth(2, r)
		if (alEqual(b, 4) && alEqual(k, "store")) {
			return alCat(what, ": stores through rsp are rejected (the return address lives there)")
		} else if (alEqual(b, 4) && alEqual(k, "lea")) {
			return alCat(what, ": lea of rsp is rejected (stack aliasing)")
		} else if (alEqual(b, 5) && (nth(9, st) == nil) && (alEqual(k, "store") || alEqual(k, "lea"))) {
			cf := nth(xaSysSlotCframe(), st)
			if (cf == nil) {
				return alCat(what, func() any { if alEqual(k, "lea") { return ": lea through rbp in a frameless routine is rejected (use prologue, frame-enter, or caller-frame)" }; return ": stores through rbp in a frameless routine are rejected (use prologue, frame-enter, or caller-frame)" }())
			} else if (off == nil) {
				return alCat(what, ": an indexed store with an rbp base in a frameless routine cannot be window-checked (rejected)")
			} else if (!((off >= alHead(cf)) && (off <= alTail(cf)))) {
				return alCat(what, func() any { if alEqual(k, "lea") { return ": rbp lea offset outside the declared caller-frame window" }; return ": rbp store offset outside the declared caller-frame window" }())
			} else {
				return nil
			}
		} else if (alEqual(b, 5) && alTruthy(nth(9, st)) && (off == nil)) {
			return alCat(what, ": an indexed access with an rbp base inside a frame cannot be window-checked (rejected)")
		} else if (alEqual(b, 5) &&
			alTruthy(nth(9, st)) &&
			(!((off <= nth(18, st)) && (off >= (0 - nth(14, st)))))) {
			return alCat(what, ": rbp offset outside the prologue's local slots (-40 .. -frame)")
		} else {
			return nil
		}
	}
}

// a memory operand based on rbp while no frame exists addresses the CALLER's frame: remember it (a later prologue rejects it)
func xaSysNoteRbp(mn any, args any, st any) any {
	r := xaSysMemrole(mn)
	if ((!(r == nil)) && alEqual(nth(nth(0, r), args), 5) && (nth(9, st) == nil)) {
		return xaSysStSet(st, xaSysSlotRbpuse(), true)
	} else {
		return st
	}
}

// operand index that is the destination register of OP (nil: none; implicit destinations are not operands)
func xaSysDestIdx(mn any) any {
	if alTruthy(xaSysMemq(mn, xaSysFirstWriteOps())) {
		return 0
	} else if alEqual(mn, "cmovcc") {
		return 1
	} else {
		return nil
	}
}

// Recognize flag-only compare/test ops whose register reads do not copy rsp/rbp values.
func xaSysCompareOpP(mn any) any {
	return xaSysMemq(mn, []any{"cmp-ri", "cmp-rr", "test-ri", "test-rr"})
}

// STRUCTURAL rule: rsp and rbp may appear as a register operand only as the destination,
// as a memory base (the memory checks above then apply), in a compare, or (for frameless rbp) in push;
// every other read is rejected so no op can copy or combine it into another register.
func xaSysCopyScan(spec any, args any, i any, mn any, st any) any {
	if (args == nil) {
		return nil
	} else if (alEqual(alSub(spec, i, (i + 1)), "r") &&
		(alEqual(alHead(args), 4) ||
			(alEqual(alHead(args), 5) && (alTruthy(nth(9, st)) || (!(alEqual(mn, "push")))))) &&
		(!(alEqual(i, xaSysDestIdx(mn)))) &&
		(!(alTruthy(xaSysMemrole(mn)) && alEqual(i, nth(0, xaSysMemrole(mn))))) &&
		(!alTruthy(xaSysCompareOpP(mn)))) {
		return true
	} else {
		return xaSysCopyScan(spec, alTail(args), (i + 1), mn, st)
	}
}

// Return an error message if an instruction leaks rsp (or framed rbp) into another register.
func xaSysCopyErr(what any, mn any, args any, st any) any {
	if alTruthy(xaSysCopyScan(xaSysSpec(mn), args, 0, mn, st)) {
		return alCat(what, ": copying rsp (or rbp in a prologued routine) into another register is rejected")
	} else {
		return nil
	}
}

// Update the tracked push/pop stack depth for push/pop ops and reject stack underflow.
func xaSysDepthSt(mn any, st any) any {
	if alEqual(mn, "push") {
		return xaSysStSet(st, 15, (nth(15, st) + 1))
	} else if alEqual(mn, "pop") {
		if (nth(15, st) <= 0) {
			return xaSysErr(st, "pop without a matching push")
		} else {
			return xaSysStSet(st, 15, (nth(15, st) - 1))
		}
	} else {
		return st
	}
}

// Single checked Alien-S instruction gateway enforcing spec, ranges, memory, copy, write, and push rules.
func xaSysEmitOp(what any, mn any, args any, st any) any {
	spec := xaSysSpec(mn)
	bad := func() any { if (spec == nil) { return nil }; return xaSysArgsBadAt(spec, args, 0) }()
	if (spec == nil) {
		return xaSysErr(st, alCat(what, ": op ", mn, " is not supported"))
	} else if (!(bad == nil)) {
		return xaSysErr(
			st,
			alCat(what, ": operand ", alStr(bad), " of ", mn, " is missing, out of range or has the wrong type"),
		)
	} else if (!(xaSysMemErr(what, mn, args, st) == nil)) {
		return xaSysErr(st, xaSysMemErr(what, mn, args, st))
	} else if (!(xaSysCopyErr(what, mn, args, st) == nil)) {
		return xaSysErr(st, xaSysCopyErr(what, mn, args, st))
	} else {
		return xaSysEmit(
			xaSysDepthSt(mn, xaSysWrittenAll(xaSysNoteRbp(mn, args, st), xaSysWrites(mn, args))),
			alCons(xaOpId(mn), args),
		)
	}
}

// ---- statements ----
// Verify that the tracked push/pop stack depth is zero before a frame exit or external transfer.
func xaSysNeedDepth0(st any, what any) any {
	if alEqual(nth(15, st), 0) {
		return nil
	} else {
		return xaSysErr(
			st,
			alCat(what, ": needs an empty push stack (control flow must not depend on stack contents)"),
		)
	}
}

// Resolve a register or local-alias token against the current Alien-S state environment.
func xaSysR(x any, st any) any {
	return xaSysRegOf(x, nth(3, st))
}

// Lower (set D (load64|load32|load8|lea P OFF)) with 32-bit displacement validation.
func xaSysHSetMem(d any, mn any, e any, st any) any {
	p := xaSysR(nth(1, e), st)
	off := nth(2, e)
	if (alEqual(xaListLen(e), 3) && (!(p == nil)) && numberp(off)) {
		if alTruthy(xaSysI32P(off)) {
			return xaSysEmitOp(xaSysHead(e), mn, []any{d, p, off}, st)
		} else {
			return xaSysErr(st, alCat(xaSysHead(e), ": displacement is not a 32-bit integer"))
		}
	} else {
		return xaSysErr(st, alCat(xaSysHead(e), ": expected (", xaSysHead(e), " <reg> <int offset>)"))
	}
}

// Lower indexed memory loads (load64x/load32x/load8x) into scaled SIB IR instructions.
func xaSysHSetIdx(d any, mn any, e any, st any) any {
	b := xaSysR(nth(1, e), st)
	i := xaSysR(nth(2, e), st)
	if (alEqual(xaListLen(e), 3) && (!(b == nil)) && (!(i == nil))) {
		return xaSysEmitOp(xaSysHead(e), mn, []any{d, b, i}, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(e), ": expected (", xaSysHead(e), " <base reg> <index reg>)"))
	}
}

// Lower RIP-relative symbol address/value loads (sym/sym-val) into lea-rip or mov-rrip.
func xaSysHSetLbl(d any, mn any, e any, st any) any {
	l := xaSysLblOp(nth(1, e))
	if (alEqual(xaListLen(e), 2) && (!(l == nil))) {
		return xaSysEmitOp(xaSysHead(e), mn, []any{d, l}, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(e), ": expected a label"))
	}
}

// Dispatch compound RHS expressions of (set D ...) covering loads, lea, RIP symbols, and TLS.
func xaSysHSetPair(d any, e any, st any) any {
	h := xaSysHead(e)
	if alEqual(h, "load64") {
		return xaSysHSetMem(d, "mov-rm", e, st)
	} else if alEqual(h, "load8") {
		return xaSysHSetMem(d, "movzx-rm8", e, st)
	} else if alEqual(h, "lea") {
		return xaSysHSetMem(d, "lea-rm", e, st)
	} else if alEqual(h, "load64x") {
		return xaSysHSetIdx(d, "mov-rx64", e, st)
	} else if alEqual(h, "load8x") {
		return xaSysHSetIdx(d, "movzx-rx8", e, st)
	} else if alEqual(h, "load32x") {
		return xaSysHSetIdx(d, "mov-rx32", e, st)
	} else if alEqual(h, "sym") {
		return xaSysHSetLbl(d, "lea-rip", e, st)
	} else if alEqual(h, "sym-val") {
		return xaSysHSetLbl(d, "mov-rrip", e, st)
	} else if (alEqual(h, "tls") && alEqual(xaListLen(e), 2) && alTruthy(xaSysI32P(nth(1, e)))) {
		return xaSysEmitOp("tls", "mov-rgs", []any{d, nth(1, e)}, st)
	} else if alEqual(h, "tls") {
		return xaSysErr(st, "tls: expected (tls <32-bit integer offset>)")
	} else if alEqual(h, "load32") {
		return xaSysHSetMem(d, "mov-rm32", e, st)
	} else {
		return xaSysErr(st, "set: unknown expression op")
	}
}

// Lower the RHS of (set D E) across 64-bit immediates, compound memory/TLS ops, and registers.
func xaSysHSetExpr(d any, e any, st any) any {
	if (numberp(e) || f64p(e)) {
		if alTruthy(xaSysI64P(e)) {
			return xaSysEmitOp("set", "mov-ri", []any{d, e}, st)
		} else {
			return xaSysErr(st, "set: immediate must be an integer in [-2^63, 2^64)")
		}
	} else if pairp(e) {
		return xaSysHSetPair(d, e, st)
	} else {
		s := xaSysR(e, st)
		if (s == nil) {
			return xaSysErr(st, "set: bad register name")
		} else {
			return xaSysEmitOp("set", "mov-rr", []any{d, s}, st)
		}
	}
}

// Validate and lower an Alien-S (set <reg> <expr>) assignment statement.
func xaSysHSet(f any, st any) any {
	d := xaSysR(nth(1, f), st)
	if (!(alEqual(xaListLen(f), 3))) {
		return xaSysErr(st, "set: expected (set <reg> <expr>)")
	} else if (d == nil) {
		return xaSysErr(st, "set: bad register name")
	} else {
		return xaSysHSetExpr(d, nth(2, f), st)
	}
}

// Validate and lower base+disp32 stores and LOCK atomic memory updates (store64/32/8, lock-*).
func xaSysHStore(mn any, f any, st any) any {
	p := xaSysR(nth(1, f), st)
	v := xaSysR(nth(3, f), st)
	if (!(alEqual(xaListLen(f), 4) && (!(p == nil)) && numberp(nth(2, f)) && (!(v == nil)))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg> <int offset> <reg>)"))
	} else if (!(alTruthy(xaSysI32P(nth(2, f))))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": displacement is not a 32-bit integer"))
	} else {
		return xaSysEmitOp(xaSysHead(f), mn, []any{p, nth(2, f), v}, st)
	}
}

// Validate and lower indexed stores (store64x/store32x/store8x) using base and index registers.
func xaSysHStoreIdx(mn any, f any, st any) any {
	b := xaSysR(nth(1, f), st)
	i := xaSysR(nth(2, f), st)
	v := xaSysR(nth(3, f), st)
	if (alEqual(xaListLen(f), 4) && (!(b == nil)) && (!(i == nil)) && (!(v == nil))) {
		return xaSysEmitOp(xaSysHead(f), mn, []any{b, i, v}, st)
	} else {
		return xaSysErr(
			st,
			alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <base reg> <index reg> <reg>)"),
		)
	}
}

// Validate and lower a GS-segment TLS store (tls-store <disp32> <reg>).
func xaSysHTlsStore(f any, st any) any {
	v := xaSysR(nth(2, f), st)
	if (alEqual(xaListLen(f), 3) && alTruthy(xaSysI32P(nth(1, f))) && (!(v == nil))) {
		return xaSysEmitOp("tls-store", "mov-gsr", []any{nth(1, f), v}, st)
	} else {
		return xaSysErr(st, "tls-store: expected (tls-store <32-bit integer offset> <reg>)")
	}
}

// two-operand arithmetic / compare (A op= X) with a register or immediate X
func xaSysHArith(mnRr any, mnRi any, write any, f any, st any) any {
	d := xaSysR(nth(1, f), st)
	x := nth(2, f)
	rx := xaSysR(x, st)
	what := mnRr
	if ((!(alEqual(xaListLen(f), 3))) || (d == nil)) {
		return xaSysErr(
			st,
			alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg> <reg|int>) with a valid register"),
		)
	} else if numberp(x) {
		if alTruthy(xaSysI32P(x)) {
			return xaSysEmitOp(what, mnRi, []any{d, x}, st)
		} else {
			return xaSysErr(st, alCat(what, ": immediate is not a 32-bit integer"))
		}
	} else if (rx == nil) {
		return xaSysErr(st, alCat(what, ": bad register name"))
	} else {
		return xaSysEmitOp(what, mnRr, []any{d, rx}, st)
	}
}

// Validate and lower constant-count 64-bit shift statements (shl/shr/sar) with shift in 0..63.
func xaSysHShift(mn any, f any, st any) any {
	d := xaSysR(nth(1, f), st)
	if (!(alEqual(xaListLen(f), 3) && (!(d == nil)))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg> <int 0..63>)"))
	} else if (!(alTruthy(xaSysShiftP(nth(2, f))))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": shift count must be an integer in 0..63"))
	} else {
		return xaSysEmitOp(xaSysHead(f), mn, []any{d, nth(2, f)}, st)
	}
}

// Validate and lower 32-bit immediate rotate-right (ror32) with count in 0..31.
func xaSysHRor32(f any, st any) any {
	d := xaSysR(nth(1, f), st)
	if (!(alEqual(xaListLen(f), 3) && (!(d == nil)))) {
		return xaSysErr(st, "ror32: expected (ror32 <reg> <int 0..31>)")
	} else if (!(alTruthy(xaSysShiftP(nth(2, f))) && (nth(2, f) <= 31))) {
		return xaSysErr(st, "ror32: rotate count must be an integer in 0..31")
	} else {
		return xaSysEmitOp("ror32", "ror-ri32", []any{d, nth(2, f)}, st)
	}
}

// Validate and lower two-operand signed multiply into imul-rr or imul-rri (D = D * imm32).
func xaSysHMul(f any, st any) any {
	d := xaSysR(nth(1, f), st)
	x := nth(2, f)
	rx := xaSysR(x, st)
	if ((!(alEqual(xaListLen(f), 3))) || (d == nil)) {
		return xaSysErr(st, "mul: expected (mul <reg> <reg|int>)")
	} else if (numberp(x) && (!alTruthy(xaSysI32P(x)))) {
		return xaSysErr(st, "mul: immediate is not a 32-bit integer")
	} else if numberp(x) {
		return xaSysEmitOp("mul", "imul-rri", []any{d, d, x}, st)
	} else if (rx == nil) {
		return xaSysErr(st, "mul: bad register name")
	} else {
		return xaSysEmitOp("mul", "imul-rr", []any{d, rx}, st)
	}
}

// (mul3 D S IMM): D = S * IMM (imul r64, r/m64, imm32)
func xaSysHMul3(f any, st any) any {
	d := xaSysR(nth(1, f), st)
	sr := xaSysR(nth(2, f), st)
	x := nth(3, f)
	if (alEqual(xaListLen(f), 4) && (!(d == nil)) && (!(sr == nil)) && alTruthy(xaSysI32P(x))) {
		return xaSysEmitOp("mul3", "imul-rri", []any{d, sr, x}, st)
	} else {
		return xaSysErr(st, "mul3: expected (mul3 <reg> <reg> <32-bit integer>)")
	}
}

// one-register statements: (neg r) (not r) (shl-cl r) ... (mul-wide r) (div r)
func xaSysHReg1(mn any, f any, st any) any {
	r := xaSysR(nth(1, f), st)
	if (alEqual(xaListLen(f), 2) && (!(r == nil))) {
		return xaSysEmitOp(xaSysHead(f), mn, []any{r}, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg>)"))
	}
}

// Validate and lower zero-operand Alien-S statements (cqo, syscall, rep-movsb).
func xaSysHReg0(mn any, f any, st any) any {
	if alEqual(xaListLen(f), 1) {
		return xaSysEmitOp(xaSysHead(f), mn, nil, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(f), ": takes no operands"))
	}
}

// Validate and lower two-register Alien-S statements (adc, sbb, mov32).
func xaSysHReg2(mn any, f any, st any) any {
	d := xaSysR(nth(1, f), st)
	s := xaSysR(nth(2, f), st)
	if (alEqual(xaListLen(f), 3) && (!(d == nil)) && (!(s == nil))) {
		return xaSysEmitOp(xaSysHead(f), mn, []any{d, s}, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg> <reg>)"))
	}
}

// Validate and lower conditional register move (cmov <cc> D S), rejecting ovf.
func xaSysHCmov(f any, st any) any {
	cc := xaSysCc(xaSysSymName(nth(1, f)))
	d := xaSysR(nth(2, f), st)
	s := xaSysR(nth(3, f), st)
	if (alEqual(xaListLen(f), 4) &&
		(!(cc == nil)) &&
		(!(alEqual(xaSysSymName(nth(1, f)), "ovf"))) &&
		(!(d == nil)) &&
		(!(s == nil))) {
		return xaSysEmitOp("cmov", "cmovcc", []any{cc, d, s}, st)
	} else {
		return xaSysErr(st, "cmov: expected (cmov <cc> <reg> <reg>)")
	}
}

// Validate and lower (push r) and (pop r) through the depth-tracked checked emitter.
func xaSysHPushpop(mn any, f any, st any) any {
	r := xaSysR(nth(1, f), st)
	if (alEqual(xaListLen(f), 2) && (!(r == nil))) {
		return xaSysEmitOp(xaSysHead(f), mn, []any{r}, st)
	} else {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected a register"))
	}
}

// Check whether an indirect call/jump form carries the trailing nogc assertion flag.
func xaSysFlagNogcP(f any, n any) any {
	return (alEqual(xaListLen(f), n) && alEqual(xaSysSymName(nth((n - 1), f)), "nogc"))
}

// indirect (call-r r [nogc]) / (jump-r r [nogc|fatal]): the target is unknown, so it counts as GC-capable unless nogc
// Check whether an indirect jump form carries the trailing unchecked fatal assertion flag.
func xaSysFlagFatalP(f any) any {
	return (alEqual(xaListLen(f), 3) && alEqual(xaSysSymName(nth(2, f)), "fatal"))
}

// (jump-r r fatal): an indirect jump the author ASSERTS never returns (every target is a fatal routine); unlike the
// machine-checked fatal ABI entries this claim is NOT verified. It is the only indirect jump allowed in a frame.
func xaSysHIndirect(mn any, f any, st any) any {
	r := xaSysR(nth(1, f), st)
	if (!((!(r == nil)) &&
		(alEqual(xaListLen(f), 2) ||
			alTruthy(xaSysFlagNogcP(f, 3)) ||
			(alEqual(mn, "jmp-r") && alTruthy(xaSysFlagFatalP(f)))))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <reg> [nogc])"))
	} else if (alEqual(mn, "jmp-r") && alTruthy(nth(9, st)) && (!alTruthy(xaSysFlagFatalP(f)))) {
		return xaSysErr(st, "jump-r in a routine with a prologue (use (epilogue) first, or (jump-r r fatal))")
	} else if (alEqual(mn, "jmp-r") && (!(xaSysNeedDepth0(st, "jump-r") == nil))) {
		return xaSysNeedDepth0(st, "jump-r")
	} else {
		st2 := xaSysEmitOp(
			xaSysHead(f),
			mn,
			[]any{r},
			func() any { if (alTruthy(xaSysFlagNogcP(f, 3)) || alTruthy(xaSysFlagFatalP(f))) { return st }; return xaSysCheckGc(st, "gc", alCat("(", xaSysHead(f), " ...) indirect target")) }(),
		)
		if alEqual(mn, "jmp-r") {
			return xaSysDead(st2)
		} else {
			return st2
		}
	}
}

// a jump to an external (known-ABI) routine from a prologued routine would leave the frame without the epilogue
// a jump to ANY non-local target (an external routine, the routine's own name, an entry alias) from a prologued
// routine would leave or restart the frame without the epilogue
func xaSysLeavesFrameP(x any, st any) any {
	return alAnd(
		nth(9, st),
		func() any {
			return (stringp(x) && (!(alTruthy(xaSysLocalP(x, st)))) && (!(alEqual(xaSysAbiOf(x, st), "fatal"))))
		},
	)
}

// Mark subsequent straight-line Alien-S statements unreachable until the next label or entry.
func xaSysDead(st any) any {
	return xaSysStSet(st, 16, nil)
}

// Validate and lower direct (call T) and (jump T), checking GC ABI, frame exit, depth, and reachability.
func xaSysHCall(mn any, f any, st any) any {
	st0 := xaSysTargetSt(nth(1, f), st)
	o := xaSysTargetOp(nth(1, f))
	st1 := func() any { if (alEqual(mn, "jmp") && (!(o == nil)) && alEqual(xaListLen(f), 2)) { return xaSysJumpDepth(st0, o, xaSysHead(f)) }; return st0 }()
	if ((!(alEqual(xaListLen(f), 2))) || (o == nil)) {
		return xaSysErr(st1, alCat(xaSysHead(f), ": expected (", xaSysHead(f), " <target>)"))
	} else if (!(nth(2, st1) == nil)) {
		return st1
	} else if (alEqual(mn, "jmp") && alTruthy(xaSysLeavesFrameP(o, st))) {
		return xaSysErr(
			st1,
			"jump to an external routine from a routine with a prologue (use (epilogue) first)",
		)
	} else if alEqual(mn, "jmp") {
		return xaSysDead(xaSysEmit(st1, xaSysOp1(mn, o)))
	} else if alEqual(xaSysAbiOf(o, st1), "fatal") {
		return xaSysDead(xaSysEmit(st1, xaSysOp1(mn, o)))
	} else {
		return xaSysEmit(st1, xaSysOp1(mn, o))
	}
}

// Lower (tail-call T) as a direct jump while rejecting it inside framed routines.
func xaSysHTailCall(f any, st any) any {
	if alTruthy(nth(9, st)) {
		return xaSysErr(st, "tail-call in a routine with a prologue (use (epilogue) first)")
	} else {
		return xaSysHCall("jmp", f, st)
	}
}

// Extend Alien-S condition codes with sign/nosign flag tests for (jump-if ...) statements.
func xaSysJcc(nm any) any {
	if alEqual(nm, "sign") {
		return "s"
	} else if alEqual(nm, "nosign") {
		return "ns"
	} else {
		return xaSysCc(nm)
	}
}

// Validate and lower conditional (jump-if <cc> T) with target ABI, depth-merge, and frame-exit checks.
func xaSysHJumpIf(f any, st any) any {
	cc := xaSysJcc(xaSysSymName(nth(1, f)))
	st0 := xaSysTargetSt(nth(2, f), st)
	o := xaSysTargetOp(nth(2, f))
	st1 := func() any { if ((!(o == nil)) && alEqual(xaListLen(f), 3)) { return xaSysJumpDepth(st0, o, "jump-if") }; return st0 }()
	if (!(alEqual(xaListLen(f), 3))) {
		return xaSysErr(st, "jump-if: expected (jump-if <cc> <target>)")
	} else if (cc == nil) {
		return xaSysErr(st, "jump-if: bad condition code")
	} else if (o == nil) {
		return xaSysErr(st1, "jump-if: bad target")
	} else if (!(nth(2, st1) == nil)) {
		return st1
	} else if alTruthy(xaSysLeavesFrameP(o, st)) {
		return xaSysErr(
			st1,
			"jump to an external routine from a routine with a prologue (use (epilogue) first)",
		)
	} else {
		return xaSysEmit(st1, xaSysOp2("jcc", cc, o))
	}
}

// Validate and lower frameless (ret), requiring empty push stack and marking subsequent code dead.
func xaSysHRet(f any, st any) any {
	if (!(alEqual(xaListLen(f), 1))) {
		return xaSysErr(st, "ret: takes no operands")
	} else if alTruthy(nth(9, st)) {
		return xaSysErr(st, "ret in a routine with a prologue (use (epilogue))")
	} else if (!(xaSysNeedDepth0(st, "ret") == nil)) {
		return xaSysNeedDepth0(st, "ret")
	} else {
		return xaSysDead(xaSysEmit(st, xaSysOp0("ret")))
	}
}

// Validate and lower (epilogue) for prologued GC frames, recording epilogue presence and ending reachability.
func xaSysHEpilogue(f any, st any) any {
	if (!(alEqual(xaListLen(f), 1))) {
		return xaSysErr(st, "epilogue: takes no operands")
	} else if (nth(9, st) == nil) {
		return xaSysErr(st, "epilogue without a prologue")
	} else if (!(alEqual(nth(18, st), -40))) {
		return xaSysErr(st, "epilogue after frame-enter (use frame-leave)")
	} else if (!(xaSysNeedDepth0(st, "epilogue") == nil)) {
		return xaSysNeedDepth0(st, "epilogue")
	} else {
		return xaSysDead(xaSysEmit(xaSysStSet(st, 13, true), []any{alSym("epi")}))
	}
}

// (epilogue-tail T): pop the frame and jump to T (the frame-pop-then-tail-jump idiom)
func xaSysHEpilogueTail(f any, st any) any {
	st1 := xaSysTargetSt(nth(1, f), st)
	o := xaSysTargetOp(nth(1, f))
	if (!(alEqual(xaListLen(f), 2) && (!(o == nil)))) {
		return xaSysErr(st1, "epilogue-tail: expected (epilogue-tail <target>)")
	} else if (nth(9, st) == nil) {
		return xaSysErr(st1, "epilogue-tail without a prologue")
	} else if (!(alEqual(nth(18, st), -40))) {
		return xaSysErr(st1, "epilogue-tail after frame-enter (use frame-leave)")
	} else if alTruthy(xaSysLocalP(o, st)) {
		return xaSysErr(
			st1,
			"epilogue-tail: the target must be outside the routine (frame code after the pop would run without a frame)",
		)
	} else if (!(xaSysNeedDepth0(st1, "epilogue-tail") == nil)) {
		return xaSysNeedDepth0(st1, "epilogue-tail")
	} else {
		return xaSysDead(xaSysEmit(xaSysEmit(xaSysStSet(st1, 13, true), []any{alSym("epinr")}), xaSysOp1("jmp", o)))
	}
}

// Reset Alien-S control-flow state to reachable at push depth 0 for a new global entry point.
func xaSysLabelLive(st any) any {
	return xaSysStSet(xaSysStSet(st, 16, true), 15, 0)
}

// Stack depth across LOCAL jumps (slot (xa-sys-slot-ldepth) = ((label depth) ...)): a jump or jump-if to a local label records the push
// depth it arrives with (or must equal the depth another path recorded); the label then continues at that depth, so a
// value pushed on one path may be popped after the merge. Every path into a label must agree; any other transfer
// (external jump, tail-call, ret, epilogue, ...) still needs an empty push stack.
// Look up a local label's recorded incoming push-stack depth in the label-depth table.
func xaSysLdFind(tbl any, l any) any {
	if (tbl == nil) {
		return nil
	} else if alEqual(nth(0, alHead(tbl)), l) {
		return alHead(tbl)
	} else {
		return xaSysLdFind(alTail(tbl), l)
	}
}

// Record or verify the incoming push-stack depth for local jumps, or require depth 0 externally.
func xaSysJumpDepth(st any, o any, what any) any {
	if (!(stringp(o) && alTruthy(xaSysLocalP(o, st)))) {
		d0 := xaSysNeedDepth0(st, what)
		if (d0 == nil) {
			return st
		} else {
			return d0
		}
	} else {
		e := xaSysLdFind(nth(xaSysSlotLdepth(), st), o)
		if (e == nil) {
			return xaSysStSet(st, xaSysSlotLdepth(), alCons([]any{o, nth(15, st)}, nth(xaSysSlotLdepth(), st)))
		} else if alEqual(nth(1, e), nth(15, st)) {
			return st
		} else {
			return xaSysErr(st, alCat(what, ": push depth differs from another path into ", o))
		}
	}
}

// Reconcile fallthrough and branch-target push-stack depths when defining a local label.
func xaSysLabelDepth(st any, l any) any {
	e := xaSysLdFind(nth(xaSysSlotLdepth(), st), l)
	if (e == nil) {
		if alTruthy(nth(16, st)) {
			return xaSysStSet(st, xaSysSlotLdepth(), alCons([]any{l, nth(15, st)}, nth(xaSysSlotLdepth(), st)))
		} else {
			return xaSysStSet(
				xaSysStSet(st, 15, 0),
				xaSysSlotLdepth(),
				alCons([]any{l, 0}, nth(xaSysSlotLdepth(), st)),
			)
		}
	} else if (!(alTruthy(nth(16, st)))) {
		return xaSysStSet(st, 15, nth(1, e))
	} else if alEqual(nth(1, e), nth(15, st)) {
		return st
	} else {
		return xaSysErr(st, alCat("label ", l, ": push depth differs from another path into it"))
	}
}

// Validate and define a routine-local NAME.* label, enforcing uniqueness, naming, and depth agreement.
func xaSysHLabel(f any, st any) any {
	l := xaSysLblOp(nth(1, f))
	pfx := alCat(nth(10, st), ".")
	if (!(alEqual(xaListLen(f), 2) && (!(l == nil)))) {
		return xaSysErr(st, "label: expected (label \"name\")")
	} else if (!(alTruthy(xaSysPrefixP(l, pfx)))) {
		return xaSysErr(st, alCat("label: local labels must start with ", pfx))
	} else if alTruthy(xaSysGenNameP(l, nth(10, st))) {
		return xaSysErr(st, alCat("label: ", l, " is reserved for generated labels (NAME.L<digits>)"))
	} else if alTruthy(xaSysMemq(l, nth(8, st))) {
		return xaSysErr(st, alCat("label: duplicate label ", l))
	} else {
		st2 := xaSysLabelDepth(st, l)
		if (nth(2, st2) == nil) {
			return xaSysEmit(
				xaSysStSet(xaSysStSet(st2, 8, alCons(l, nth(8, st2))), 16, true),
				xaSysOp1("label", l),
			)
		} else {
			return st2
		}
	}
}

// (entry "name"): a second GLOBAL label at the current address (e.g. rt_b_null / rt_b_not share one body)
func xaSysHEntry(f any, st any) any {
	l := xaSysLblOp(nth(1, f))
	if (!(alEqual(xaListLen(f), 2) && (!(l == nil)))) {
		return xaSysErr(st, "entry: expected (entry \"name\")")
	} else if alEqual(alLen(l), 0) {
		return xaSysErr(st, "entry: the name may not be empty")
	} else if alTruthy(nth(9, st)) {
		return xaSysErr(
			st,
			"entry after a prologue is rejected (an alias would enter the frame code without a frame)",
		)
	} else if alTruthy(xaSysContainsLoop(l, ".", 0)) {
		return xaSysErr(st, "entry: a global entry name may not contain '.'")
	} else if alTruthy(xaSysMemq(l, nth(8, st))) {
		return xaSysErr(st, alCat("entry: duplicate label ", l))
	} else if (alTruthy(nth(16, st)) && (!(xaSysNeedDepth0(st, "entry") == nil))) {
		return xaSysNeedDepth0(st, "entry")
	} else {
		return xaSysEmit(xaSysLabelLive(xaSysStSet(st, 8, alCons(l, nth(8, st)))), xaSysOp1("label", l))
	}
}

// steps (newest first) that name a label of this routine in ANY operand (jmp, jcc, call, lea-rip, mov-rrip, ...); used to keep
// frameless code before a prologue free of references into the framed region
func xaSysStepNamesLocalP(args any, nm any) any {
	if (args == nil) {
		return nil
	} else if (stringp(alHead(args)) && alTruthy(xaSysPrefixP(alHead(args), alCat(nm, ".")))) {
		return true
	} else {
		return xaSysStepNamesLocalP(alTail(args), nm)
	}
}

// Detect any pre-prologue step referencing a local label so frameless prefixes stay straight-line.
func xaSysLocalJumpBeforeP(steps any, nm any) any {
	if (steps == nil) {
		return nil
	} else if (pairp(alHead(steps)) && alTruthy(xaSysStepNamesLocalP(alTail(alHead(steps)), nm))) {
		return true
	} else {
		return xaSysLocalJumpBeforeP(alTail(steps), nm)
	}
}

// Validate and emit a GC-safe (prologue N RAW) frame setup, rejecting unsafe pre-prologue prefixes.
func xaSysHPrologue(f any, st any) any {
	n := nth(1, f)
	raw := nth(2, f)
	if (!(alEqual(xaListLen(f), 3) && alTruthy(xaSysIntP(n)) && alTruthy(xaSysIntP(raw)))) {
		return xaSysErr(st, "prologue: expected (prologue <nslots> <rawbytes>)")
	} else if (!(alEqual(nth(17, st), 0))) {
		return xaSysErr(st, "prologue: only valid at the top level of a routine (not inside if/while/loop)")
	} else if (!(nth(9, st) == nil)) {
		return xaSysErr(st, "prologue must appear once (and not after frame-enter)")
	} else if (!(alTail(nth(8, st)) == nil)) {
		return xaSysErr(
			st,
			"prologue: no label or entry may precede it (frameless code before the prologue must be straight-line)",
		)
	} else if (!(alEqual(nth(15, st), 0))) {
		return xaSysErr(st, "prologue: needs an empty push stack")
	} else if alTruthy(xaSysLocalJumpBeforeP(nth(0, st), nth(10, st))) {
		return xaSysErr(
			st,
			"prologue: a jump, call or address-of a local label before the prologue could skip it",
		)
	} else if (!(xaSysClobberBad(nth(4, st), st) == nil)) {
		return xaSysErr(
			st,
			"prologue: the frameless prefix writes a callee-saved register without (clobbers ...) (the prologue would save the modified value)",
		)
	} else if (!(nth(xaSysSlotCframe(), st) == nil)) {
		return xaSysErr(st, "prologue: incompatible with (caller-frame ...)")
	} else if alTruthy(nth(xaSysSlotRbpuse(), st)) {
		return xaSysErr(
			st,
			"prologue: the frameless prefix addresses memory through rbp (the caller's frame; unchecked)",
		)
	} else if ((n < 3) || (n > 4096)) {
		return xaSysErr(st, "prologue: nslots must be in 3..4096")
	} else if ((raw < 0) || (raw > 1048576) || (!(alEqual(alMod(raw, 8), 0)))) {
		return xaSysErr(st, "prologue: rawbytes must be a multiple of 8 in 0..1048576")
	} else {
		return xaSysEmit(
			xaSysStSet(xaSysStSet(xaSysStSet(st, 9, true), 14, ((8 * (n + 1)) + raw)), 18, -40),
			[]any{alSym("pro"), n, raw},
		)
	}
}

// (frame-enter N): the leaf frame  push rbp; mov rbp,rsp; sub rsp,N  (no saved registers, no GC marker);
// rbp-relative accesses must hit -N .. -8. Left with (frame-leave).
func xaSysHFrameEnter(f any, st any) any {
	n := nth(1, f)
	if (!(alEqual(xaListLen(f), 2) && alTruthy(xaSysIntP(n)))) {
		return xaSysErr(st, "frame-enter: expected (frame-enter <bytes>)")
	} else if (!(alEqual(xaListLen(nth(0, st)), 1))) {
		return xaSysErr(st, "frame-enter must be the first statement (and appear once)")
	} else if (!(nth(xaSysSlotCframe(), st) == nil)) {
		return xaSysErr(st, "frame-enter: incompatible with (caller-frame ...)")
	} else if ((n < 8) || (n > 1048576) || (!(alEqual(alMod(n, 8), 0)))) {
		return xaSysErr(st, "frame-enter: bytes must be a multiple of 8 in 8..1048576")
	} else {
		return xaSysEmit(
			xaSysEmit(
				xaSysEmit(xaSysStSet(xaSysStSet(xaSysStSet(st, 9, true), 14, n), 18, -8), xaSysOp1("push", 5)),
				xaSysOp2("mov-rr", 5, 4),
			),
			xaSysOp2("sub-ri", 4, n),
		)
	}
}

// Validate and emit the leaf-frame teardown (mov rsp,rbp; pop rbp; ret) matching frame-enter.
func xaSysHFrameLeave(f any, st any) any {
	if (!(alEqual(xaListLen(f), 1))) {
		return xaSysErr(st, "frame-leave: takes no operands")
	} else if (!(alEqual(nth(18, st), -8))) {
		return xaSysErr(st, "frame-leave without a frame-enter")
	} else if (!(xaSysNeedDepth0(st, "frame-leave") == nil)) {
		return xaSysNeedDepth0(st, "frame-leave")
	} else {
		return xaSysDead(
			xaSysEmit(
				xaSysEmit(xaSysEmit(xaSysStSet(st, 13, true), xaSysOp2("mov-rr", 4, 5)), xaSysOp1("pop", 5)),
				xaSysOp0("ret"),
			),
		)
	}
}

// (alloca N dst): reserve N bytes of scratch below the frame and put its address in dst (the only way to take a
// stack address; the pointer's later use is NOT checked)
func xaSysHAlloca(f any, st any) any {
	n := nth(1, f)
	d := xaSysR(nth(2, f), st)
	if (!(alEqual(xaListLen(f), 3) && alTruthy(xaSysIntP(n)) && (!(d == nil)))) {
		return xaSysErr(st, "alloca: expected (alloca <bytes> <reg>)")
	} else if (nth(9, st) == nil) {
		return xaSysErr(st, "alloca: only inside a frame (prologue / frame-enter)")
	} else if (alEqual(d, 4) || alEqual(d, 5)) {
		return xaSysErr(st, "alloca: the destination may not be rsp/rbp")
	} else if ((n < 8) || (n > 1048576) || (!(alEqual(alMod(n, 8), 0)))) {
		return xaSysErr(st, "alloca: bytes must be a multiple of 8 in 8..1048576")
	} else {
		return xaSysEmit(xaSysEmit(xaSysWritten(st, d), xaSysOp2("sub-ri", 4, n)), xaSysOp2("mov-rr", d, 4))
	}
}

// (falls-into "name"): the routine intentionally continues into the next registered routine (no code emitted)
func xaSysHFallsInto(f any, st any) any {
	if (!(alEqual(xaListLen(f), 2) && stringp(nth(1, f)))) {
		return xaSysErr(st, "falls-into: expected (falls-into \"name\")")
	} else if alTruthy(nth(9, st)) {
		return xaSysErr(st, "falls-into in a routine with a frame")
	} else if (!(xaSysNeedDepth0(st, "falls-into") == nil)) {
		return xaSysNeedDepth0(st, "falls-into")
	} else {
		return xaSysDead(xaSysStSet(xaSysEmit(st, []any{alSym("falls"), nth(1, f)}), xaSysSlotFalls(), nth(1, f)))
	}
}

// Bind a fresh local alias name to an existing hardware register in the Alien-S environment.
func xaSysHReg(f any, st any) any {
	nm := xaSysSymName(nth(1, f))
	r := xaSysR(nth(2, f), st)
	if (alEqual(xaListLen(f), 3) &&
		(!(nm == nil)) &&
		(xaSysRegNum(nm) == nil) &&
		(!(r == nil)) &&
		(xaSysEnvFind(nth(3, st), nm) == nil)) {
		return xaSysStSet(st, 3, alCons([]any{nm, r}, nth(3, st)))
	} else {
		return xaSysErr(st, "reg: expected (reg <new-name> <register>)")
	}
}

// (extern "name" gc|nogc|fatal): declare an external routine's ABI BEFORE its first use. gc is conservative;
// nogc/fatal are claims that xa-sys-selftest verifies against the emitted runtime for every registered routine.
func xaSysHExtern(f any, st any) any {
	g := xaSysSymName(nth(2, f))
	if (!(alEqual(nth(17, st), 0))) {
		return xaSysErr(st, "extern: only valid at the top level of a routine (not inside if/while/loop)")
	} else if (!(alEqual(xaListLen(f), 3) &&
		stringp(nth(1, f)) &&
		alTruthy(xaSysMemq(g, []any{"gc", "nogc", "fatal"})))) {
		return xaSysErr(st, "extern: expected (extern \"name\" gc|nogc|fatal)")
	} else if (!(xaSysAbiStatic(nth(1, f)) == nil)) {
		return xaSysErr(st, alCat("extern: ", nth(1, f), " already has a known ABI"))
	} else if alTruthy(xaSysLocalP(nth(1, f), st)) {
		return xaSysErr(st, "extern: a local label cannot be declared extern")
	} else if (!(xaSysAbiExtern(nth(1, f), nth(12, st)) == nil)) {
		return xaSysErr(st, alCat("extern: ", nth(1, f), " is already declared"))
	} else if alTruthy(xaSysMemq(nth(1, f), nth(7, st))) {
		return xaSysErr(st, alCat("extern: ", nth(1, f), " must be declared before its first use"))
	} else {
		return xaSysStSet(st, 12, alCons([]any{nth(1, f), g}, nth(12, st)))
	}
}

// Escape hatch emitting a whitelisted straight-line IR op through the full Alien-S safety checker.
func xaSysHRaw(f any, st any) any {
	r := nth(1, f)
	mn := func() any { if alEqual(xaListLen(f), 2) { return xaSysHead(r) }; return nil }()
	if (mn == nil) {
		return xaSysErr(st, "raw: expected (raw (<ir-op> operand...))")
	} else if ((xaSysSpec(mn) == nil) || alEqual(mn, "call-r") || alEqual(mn, "jmp-r")) {
		return xaSysErr(
			st,
			alCat("raw: op ", mn, " is not allowed (control flow, labels and ops the checker cannot analyse are rejected)"),
		)
	} else {
		return xaSysEmitOp("raw", mn, alTail(r), st)
	}
}

// ---- structured control flow (mutually recursive with xa-sys-forms) ----
// Emit an unconditional internal jump used when lowering structured Alien-S control flow.
func xaSysJmpTo(l any, st any) any {
	return xaSysEmit(st, xaSysOp1("jmp", l))
}

// Emit a compiler-generated label used when lowering structured Alien-S if/while/loop constructs.
func xaSysLblAt(l any, st any) any {
	return xaSysEmit(st, xaSysOp1("label", l))
}

// Emit an inverted conditional branch to skip an Alien-S if-arm or exit a while-loop.
func xaSysJccInv(c any, l any, st any) any {
	return xaSysEmit(st, xaSysOp2("jcc", xaSysCcInv(xaSysHead(c)), l))
}

// Validate structured control-flow comparison shapes (cc A B), rejecting flag-only ovf.
func xaSysCondOkP(c any) any {
	return (alEqual(xaListLen(c), 3) &&
		(!(xaSysCc(xaSysHead(c)) == nil)) &&
		(!(alEqual(xaSysHead(c), "ovf"))))
}

// Lower a structured (cc A B) comparison condition into cmp-rr or cmp-ri.
func xaSysEmitCond(c any, st any) any {
	if alTruthy(xaSysCondOkP(c)) {
		return xaSysHArith("cmp-rr", "cmp-ri", nil, alCons(alSym("cmp"), alTail(c)), st)
	} else {
		return xaSysErr(st, "bad condition: expected (eq|ne|ult|uge|ule|ugt|lt|ge|le|gt A B)")
	}
}

// Validate that an Alien-S (if cond (then ...) [(else ...)]) form has well-formed arm wrappers.
func xaSysIfShapeOkP(f any) any {
	th := nth(2, f)
	el := nth(3, f)
	n := xaListLen(f)
	return ((n >= 3) &&
		(n <= 4) &&
		alEqual(xaSysHead(th), "then") &&
		(alEqual(n, 3) || alEqual(xaSysHead(el), "else")))
}

// merge the two arms of an if: unreachable arms do not contribute a depth
func xaSysIfMerge(st any, r1 any, d1 any, r2 any, d2 any, d0 any) any {
	if (alTruthy(r1) && alTruthy(r2)) {
		if alEqual(d1, d2) {
			return xaSysStSet(xaSysStSet(st, 16, true), 15, d1)
		} else {
			return xaSysErr(st, "if: the arms leave different push depths")
		}
	} else if alTruthy(r1) {
		return xaSysStSet(xaSysStSet(st, 16, true), 15, d1)
	} else if alTruthy(r2) {
		return xaSysStSet(xaSysStSet(st, 16, true), 15, d2)
	} else {
		return xaSysStSet(xaSysStSet(st, 16, nil), 15, d0)
	}
}

// Lower a nested statement block while incrementing/restoring nesting depth to guard top-level-only ops.
func xaSysArm(forms any, st any) any {
	n0 := nth(17, st)
	return xaSysStSet(xaSysForms(forms, xaSysStSet(st, 17, (n0 + 1))), 17, n0)
}

// Lower structured Alien-S (if ...) with generated labels and merged push-depth/reachability tracking.
func xaSysHIf(f any, st0 any) any {
	if ((xaSysIfShapeOkP(f) == nil) || (xaSysCondOkP(nth(1, f)) == nil)) {
		return xaSysErr(st0, "if: expected (if (cc a b) (then stmt...) [(else stmt...)])")
	} else {
		c := nth(1, f)
		n := nth(1, st0)
		d0 := nth(15, st0)
		lend := xaSysGenLabel(st0, n)
		lelse := xaSysGenLabel(st0, (n + 1))
		hasElse := alEqual(xaListLen(f), 4)
		st1 := xaSysStSet(st0, 1, (n + 2))
		st2 := xaSysEmitCond(c, st1)
		st3 := xaSysJccInv(c, func() any { if alTruthy(hasElse) { return lelse }; return lend }(), st2)
		st4 := xaSysArm(alTail(nth(2, f)), st3)
		if alTruthy(hasElse) {
			r1 := nth(16, st4)
			d1 := nth(15, st4)
			st5 := xaSysStSet(
				xaSysStSet(
					func() any { if alTruthy(r1) { return xaSysJmpTo(lend, st4) }; return st4 }(),
					15,
					d0,
				),
				16,
				true,
			)
			st6 := xaSysLblAt(lelse, st5)
			st7 := xaSysArm(alTail(nth(3, f)), st6)
			return xaSysIfMerge(xaSysLblAt(lend, st7), r1, d1, nth(16, st7), nth(15, st7), d0)
		} else {
			return xaSysIfMerge(xaSysLblAt(lend, st4), nth(16, st4), nth(15, st4), true, d0, d0)
		}
	}
}

// loop stack entry: (break-label continue-label entry-depth exit-depth broke)
func xaSysPushLoop(st any, brk any, cont any, exit0 any) any {
	return xaSysStSet(st, 6, alCons([]any{brk, cont, nth(15, st), exit0, nil}, nth(6, st)))
}

// Tail-recursively replace one field in the active loop descriptor tuple.
func xaSysLoopUpdLoop(xs any, i any, v any, k any, acc any) any {
	if alEqual(k, i) {
		return xaSysRevapp(acc, alCons(v, alTail(xs)))
	} else {
		return xaSysLoopUpdLoop(alTail(xs), i, v, (k + 1), alCons(alHead(xs), acc))
	}
}

// Update one field of the innermost active loop descriptor on the Alien-S loop stack.
func xaSysLoopUpd(st any, i any, v any) any {
	return xaSysStSet(
		st,
		6,
		alCons(xaSysLoopUpdLoop(alHead(nth(6, st)), i, v, 0, nil), alTail(nth(6, st))),
	)
}

// leave a loop: the body end (if reachable) must be balanced; the state after the loop is its exit state
func xaSysPopLoop(st any, kind any) any {
	top := alHead(nth(6, st))
	entry := nth(2, top)
	st1 := func() any { if (alTruthy(nth(16, st)) && (!(alEqual(nth(15, st), entry)))) { return xaSysErr(st, "loop body leaves a net push/pop") }; return st }()
	st2 := xaSysStSet(st1, 6, alTail(nth(6, st1)))
	if alEqual(kind, "while") {
		return xaSysStSet(xaSysStSet(st2, 16, true), 15, entry)
	} else {
		return xaSysStSet(
			xaSysStSet(st2, 16, nth(4, top)),
			15,
			func() any { if alTruthy(nth(4, top)) { return nth(3, top) }; return entry }(),
		)
	}
}

// Lower structured Alien-S (while (cc A B) ...) with balanced push-depth checking.
func xaSysHWhile(f any, st0 any) any {
	if ((xaListLen(f) < 2) || (xaSysCondOkP(nth(1, f)) == nil)) {
		return xaSysErr(st0, "while: expected (while (cc a b) stmt...)")
	} else {
		c := nth(1, f)
		n := nth(1, st0)
		ltop := xaSysGenLabel(st0, n)
		lend := xaSysGenLabel(st0, (n + 1))
		st1 := xaSysLblAt(ltop, xaSysStSet(st0, 1, (n + 2)))
		st2 := xaSysJccInv(c, lend, xaSysEmitCond(c, st1))
		st3 := xaSysArm(alTail(alTail(f)), xaSysPushLoop(st2, lend, ltop, nth(15, st2)))
		st4 := xaSysLblAt(lend, xaSysJmpTo(ltop, st3))
		return xaSysPopLoop(st4, "while")
	}
}

// Lower infinite Alien-S (loop ...) whose post-loop reachability depends on break/break-if exits.
func xaSysHLoop(f any, st0 any) any {
	n := nth(1, st0)
	ltop := xaSysGenLabel(st0, n)
	lend := xaSysGenLabel(st0, (n + 1))
	st1 := xaSysLblAt(ltop, xaSysStSet(st0, 1, (n + 2)))
	st2 := xaSysArm(alTail(f), xaSysPushLoop(st1, lend, ltop, nil))
	st3 := xaSysLblAt(lend, xaSysJmpTo(ltop, st2))
	return xaSysPopLoop(st3, "loop")
}

// record a loop exit at the current depth; all exits of one loop must agree
func xaSysNoteExit(st any, what any) any {
	top := alHead(nth(6, st))
	ex := nth(3, top)
	if (alTruthy(ex) && (!(alEqual(ex, nth(15, st))))) {
		return xaSysErr(st, alCat(what, ": push depth differs from the other exits of the loop"))
	} else {
		return xaSysLoopUpd(xaSysLoopUpd(st, 3, nth(15, st)), 4, true)
	}
}

// Lower (break) and (continue) against the innermost loop while enforcing consistent exit/entry push depths.
func xaSysHBreak(idx any, f any, st any) any {
	if (!(alEqual(xaListLen(f), 1))) {
		return xaSysErr(st, alCat(xaSysHead(f), ": takes no operands"))
	} else if (nth(6, st) == nil) {
		return xaSysErr(st, alCat(xaSysHead(f), ": outside of a loop"))
	} else if (alEqual(idx, 1) && (!(alEqual(nth(15, st), nth(2, alHead(nth(6, st))))))) {
		return xaSysErr(st, "continue: push depth differs from the loop entry")
	} else if alEqual(idx, 1) {
		return xaSysDead(xaSysJmpTo(nth(1, alHead(nth(6, st))), st))
	} else {
		st1 := xaSysNoteExit(st, "break")
		return xaSysDead(xaSysJmpTo(nth(0, alHead(nth(6, st))), st1))
	}
}

// Lower conditional loop exit (break-if (cc A B)) and record its push depth on the loop descriptor.
func xaSysHBreakIf(f any, st any) any {
	if ((!(alEqual(xaListLen(f), 2))) || (xaSysCondOkP(nth(1, f)) == nil)) {
		return xaSysErr(st, "break-if: expected (break-if (cc a b))")
	} else if (nth(6, st) == nil) {
		return xaSysErr(st, "break-if: outside of a loop")
	} else {
		st1 := xaSysNoteExit(st, "break-if")
		return xaSysEmit(
			xaSysEmitCond(nth(1, f), st1),
			xaSysOp2("jcc", xaSysCc(xaSysHead(nth(1, f))), nth(0, alHead(nth(6, st)))),
		)
	}
}

// Primary Alien-S statement dispatcher covering assignments, stores, atomics, ALU, shifts, and multiplies.
func xaSysFormA(h any, f any, st any) any {
	if alEqual(h, "set") {
		return xaSysHSet(f, st)
	} else if alEqual(h, "store64") {
		return xaSysHStore("mov-mr", f, st)
	} else if alEqual(h, "store8") {
		return xaSysHStore("mov-mr8", f, st)
	} else if alEqual(h, "store32") {
		return xaSysHStore("mov-mr32", f, st)
	} else if alEqual(h, "lock-xadd") {
		return xaSysHStore("lock-xadd-mr", f, st)
	} else if alEqual(h, "lock-xchg") {
		return xaSysHStore("lock-xchg-mr", f, st)
	} else if alEqual(h, "lock-cmpxchg") {
		return xaSysHStore("lock-cmpxchg-mr", f, st)
	} else if alEqual(h, "tls-store") {
		return xaSysHTlsStore(f, st)
	} else if alEqual(h, "store64x") {
		return xaSysHStoreIdx("mov-xr64", f, st)
	} else if alEqual(h, "store8x") {
		return xaSysHStoreIdx("mov-xr8", f, st)
	} else if alEqual(h, "store32x") {
		return xaSysHStoreIdx("mov-xr32", f, st)
	} else if alEqual(h, "add") {
		return xaSysHArith("add-rr", "add-ri", true, f, st)
	} else if alEqual(h, "sub") {
		return xaSysHArith("sub-rr", "sub-ri", true, f, st)
	} else if alEqual(h, "and") {
		return xaSysHArith("and-rr", "and-ri", true, f, st)
	} else if alEqual(h, "or") {
		return xaSysHArith("or-rr", "or-ri", true, f, st)
	} else if alEqual(h, "xor") {
		return xaSysHArith("xor-rr", "xor-ri", true, f, st)
	} else if alEqual(h, "cmp") {
		return xaSysHArith("cmp-rr", "cmp-ri", nil, f, st)
	} else if alEqual(h, "test") {
		return xaSysHArith("test-rr", "test-ri", nil, f, st)
	} else if alEqual(h, "shl") {
		return xaSysHShift("shl-ri", f, st)
	} else if alEqual(h, "shr") {
		return xaSysHShift("shr-ri", f, st)
	} else if alEqual(h, "sar") {
		return xaSysHShift("sar-ri", f, st)
	} else if alEqual(h, "mul") {
		return xaSysHMul(f, st)
	} else if alEqual(h, "mul3") {
		return xaSysHMul3(f, st)
	} else {
		return xaSysFormB(h, f, st)
	}
}

// Secondary Alien-S statement dispatcher covering unary ops, wide mul/div, syscall, cmov, stack, and indirect calls.
func xaSysFormB(h any, f any, st any) any {
	if alEqual(h, "bswap32") {
		return xaSysHReg1("bswap32", f, st)
	} else if alEqual(h, "ror32") {
		return xaSysHRor32(f, st)
	} else if alEqual(h, "neg") {
		return xaSysHReg1("neg-r", f, st)
	} else if alEqual(h, "not") {
		return xaSysHReg1("not-r", f, st)
	} else if alEqual(h, "shl-cl") {
		return xaSysHReg1("shl-rcl", f, st)
	} else if alEqual(h, "shr-cl") {
		return xaSysHReg1("shr-rcl", f, st)
	} else if alEqual(h, "sar-cl") {
		return xaSysHReg1("sar-rcl", f, st)
	} else if alEqual(h, "mul-wide") {
		return xaSysHReg1("mul-r", f, st)
	} else if alEqual(h, "imul-wide") {
		return xaSysHReg1("imul-r", f, st)
	} else if alEqual(h, "div") {
		return xaSysHReg1("div-r", f, st)
	} else if alEqual(h, "idiv") {
		return xaSysHReg1("idiv-r", f, st)
	} else if alEqual(h, "cqo") {
		return xaSysHReg0("cqo", f, st)
	} else if alEqual(h, "rep-movsb") {
		return xaSysHReg0("rep-movsb", f, st)
	} else if alEqual(h, "adc") {
		return xaSysHReg2("adc-rr", f, st)
	} else if alEqual(h, "sbb") {
		return xaSysHReg2("sbb-rr", f, st)
	} else if alEqual(h, "syscall") {
		return xaSysHReg0("syscall", f, st)
	} else if alEqual(h, "mov32") {
		return xaSysHReg2("mov-rr32", f, st)
	} else if alEqual(h, "cmov") {
		return xaSysHCmov(f, st)
	} else if alEqual(h, "push") {
		return xaSysHPushpop("push", f, st)
	} else if alEqual(h, "pop") {
		return xaSysHPushpop("pop", f, st)
	} else if alEqual(h, "call-r") {
		return xaSysHIndirect("call-r", f, st)
	} else if alEqual(h, "jump-r") {
		return xaSysHIndirect("jmp-r", f, st)
	} else {
		return xaSysFormC(h, f, st)
	}
}

// Tertiary Alien-S statement dispatcher covering direct calls/jumps, labels, frames, externs, and raw ops.
func xaSysFormC(h any, f any, st any) any {
	if alEqual(h, "jump") {
		return xaSysHCall("jmp", f, st)
	} else if alEqual(h, "tail-call") {
		return xaSysHTailCall(f, st)
	} else if alEqual(h, "call") {
		return xaSysHCall("call", f, st)
	} else if alEqual(h, "jump-if") {
		return xaSysHJumpIf(f, st)
	} else if alEqual(h, "label") {
		return xaSysHLabel(f, st)
	} else if alEqual(h, "entry") {
		return xaSysHEntry(f, st)
	} else if alEqual(h, "ret") {
		return xaSysHRet(f, st)
	} else if alEqual(h, "prologue") {
		return xaSysHPrologue(f, st)
	} else if alEqual(h, "epilogue") {
		return xaSysHEpilogue(f, st)
	} else if alEqual(h, "frame-enter") {
		return xaSysHFrameEnter(f, st)
	} else if alEqual(h, "frame-leave") {
		return xaSysHFrameLeave(f, st)
	} else if alEqual(h, "alloca") {
		return xaSysHAlloca(f, st)
	} else if alEqual(h, "falls-into") {
		return xaSysHFallsInto(f, st)
	} else if alEqual(h, "epilogue-tail") {
		return xaSysHEpilogueTail(f, st)
	} else if alEqual(h, "reg") {
		return xaSysHReg(f, st)
	} else if alEqual(h, "extern") {
		return xaSysHExtern(f, st)
	} else if alEqual(h, "raw") {
		return xaSysHRaw(f, st)
	} else {
		return xaSysFormD(h, f, st)
	}
}

// Structured control-flow dispatcher for Alien-S if, while, loop, break, continue, and break-if.
func xaSysFormD(h any, f any, st any) any {
	if alEqual(h, "if") {
		return xaSysHIf(f, st)
	} else if alEqual(h, "while") {
		return xaSysHWhile(f, st)
	} else if alEqual(h, "loop") {
		return xaSysHLoop(f, st)
	} else if alEqual(h, "break") {
		return xaSysHBreak(0, f, st)
	} else if alEqual(h, "continue") {
		return xaSysHBreak(1, f, st)
	} else if alEqual(h, "break-if") {
		return xaSysHBreakIf(f, st)
	} else {
		return xaSysErr(
			st,
			alCat("unknown Alien-S op: ", func() any { if (h == nil) { return "?" }; return h }()),
		)
	}
}

// Validate statement shape and reachability before dispatching an Alien-S form.
func xaSysForm(f any, st any) any {
	h := xaSysHead(f)
	if (h == nil) {
		return xaSysErr(st, "bad statement: expected (op args...)")
	} else if ((nth(16, st) == nil) && (!(alEqual(h, "label"))) && (!(alEqual(h, "entry")))) {
		return xaSysErr(
			st,
			"unreachable statement after a terminator (ret/jump/tail-call/epilogue/break/continue/fatal call)",
		)
	} else {
		return xaSysFormA(h, f, st)
	}
}

// Sequentially lower a list of Alien-S statements, short-circuiting on the first recorded error.
func xaSysForms(fs any, st any) any {
	if ((fs == nil) || (!(nth(2, st) == nil))) {
		return st
	} else {
		return xaSysForms(alTail(fs), xaSysForm(alHead(fs), st))
	}
}

// ---- routine header + finalisation ----
// Check whether a hardware register is already bound to an earlier Alien-S parameter alias.
func xaSysParamsRegUsed(env any, r any) any {
	if (env == nil) {
		return nil
	} else if alEqual(nth(1, alHead(env)), r) {
		return true
	} else {
		return xaSysParamsRegUsed(alTail(env), r)
	}
}

// Validate and build the initial parameter-to-register alias map with distinct registers and names.
func xaSysParams(ps any, env any) any {
	if (ps == nil) {
		return env
	} else if stringp(env) {
		return env
	} else {
		p := alHead(ps)
		nm := func() any { if (pairp(p) && alEqual(xaListLen(p), 2)) { return xaSysSymName(nth(0, p)) }; return nil }()
		r := func() any { if (nm == nil) { return nil }; return xaSysRegNum(xaSysSymName(nth(1, p))) }()
		if ((nm == nil) || (r == nil)) {
			return "params: expected ((name reg) ...) with a valid register name"
		} else if (!(xaSysRegNum(nm) == nil)) {
			return alCat("params: local name shadows a machine register: ", nm)
		} else if (!(xaSysEnvFind(env, nm) == nil)) {
			return alCat("params: duplicate local ", nm)
		} else if alTruthy(xaSysParamsRegUsed(env, r)) {
			return alCat("params: two locals are bound to the same register (", nm, ")")
		} else {
			return xaSysParams(alTail(ps), alCons([]any{nm, r}, env))
		}
	}
}

// Convert a list of register symbols in (clobbers ...) into validated hardware register numbers.
func xaSysRegList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (xaSysRegNum(xaSysSymName(alHead(xs))) == nil) {
		return nil
	} else {
		return xaSysRegList(alTail(xs), alCons(xaSysRegNum(xaSysSymName(alHead(xs))), acc))
	}
}

// Identify x86-64 callee-saved / runtime-pinned registers (rbx, rsp, rbp, r12-r15).
func xaSysCalleeSavedP(r any) any {
	return (alEqual(r, 3) || alEqual(r, 4) || alEqual(r, 5) || ((r >= 12) && (r <= 15)))
}

// Detect whether a (clobbers ...) register list mistakenly names caller-saved registers.
func xaSysCallerSavedAny(rs any) any {
	if (rs == nil) {
		return nil
	} else if alTruthy(xaSysCalleeSavedP(alHead(rs))) {
		return xaSysCallerSavedAny(alTail(rs))
	} else {
		return true
	}
}

// leading attribute forms (result r) (clobbers r...) (may-gc); returns (state body), or (message) on error
func xaSysAttrs(fs any, st any) any {
	h := func() any { if (fs == nil) { return nil }; return xaSysHead(alHead(fs)) }()
	if alEqual(h, "may-gc") {
		return xaSysAttrs(alTail(fs), xaSysStSet(st, 5, true))
	} else if alEqual(h, "result") {
		if (alEqual(xaListLen(alHead(fs)), 2) && (!(xaSysRegNum(xaSysSymName(nth(1, alHead(fs)))) == nil))) {
			return xaSysAttrs(alTail(fs), st)
		} else {
			return alCons("result: bad register name", nil)
		}
	} else if alEqual(h, "clobbers") {
		rs := xaSysRegList(alTail(alHead(fs)), nil)
		if ((rs == nil) && pairp(alTail(alHead(fs)))) {
			return alCons("clobbers: bad register name", nil)
		} else if alTruthy(xaSysCallerSavedAny(rs)) {
			return alCons("clobbers: caller-saved registers are always writable; list only rbx rsp rbp r12-r15", nil)
		} else {
			return xaSysAttrs(alTail(fs), xaSysStSet(st, 11, xaSysRevapp(rs, nth(11, st))))
		}
	} else if alEqual(h, "caller-frame") {
		if (!(alEqual(xaListLen(alHead(fs)), 3))) {
			return alCons("caller-frame: expected (caller-frame <lo> <hi>)", nil)
		} else {
			lo := nth(1, alHead(fs))
			hi := nth(2, alHead(fs))
			if (!(alTruthy(xaSysIntP(lo)) && alTruthy(xaSysIntP(hi)))) {
				return alCons("caller-frame: expected (caller-frame <lo> <hi>)", nil)
			} else if ((lo < -1048576) || (hi > -40) || (lo > hi)) {
				return alCons("caller-frame: window must satisfy -1048576 <= lo <= hi <= -40", nil)
			} else if (!(nth(xaSysSlotCframe(), st) == nil)) {
				return alCons("caller-frame: duplicate declaration", nil)
			} else {
				return xaSysAttrs(alTail(fs), xaSysStSet(st, xaSysSlotCframe(), alCons(lo, hi)))
			}
		}
	} else {
		return []any{st, fs}
	}
}

// Find the first modified callee-saved register not permitted by (clobbers ...) or a GC prologue.
func xaSysClobberBad(ws any, st any) any {
	if (ws == nil) {
		return nil
	} else if (alTruthy(xaSysCalleeSavedP(alHead(ws))) &&
		(!(alTruthy(xaSysMemq(alHead(ws), nth(11, st))))) &&
		(!(alTruthy(nth(9, st)) &&
			(alEqual(alHead(ws), 3) || alEqual(alHead(ws), 14) || alEqual(alHead(ws), 15))))) {
		return alHead(ws)
	} else {
		return xaSysClobberBad(alTail(ws), st)
	}
}

// Find the first referenced target label neither defined locally nor declared via ABI/extern.
func xaSysUndefTarget(us any, defs any) any {
	if (us == nil) {
		return nil
	} else if alTruthy(xaSysMemq(alHead(us), defs)) {
		return xaSysUndefTarget(alTail(us), defs)
	} else {
		return alHead(us)
	}
}

// Run end-of-routine Alien-S checks (clobbers, targets, epilogue, push depth, non-falloff) and return steps.
func xaSysFinish(st any) any {
	bad := xaSysClobberBad(nth(4, st), st)
	und := xaSysUndefTarget(nth(7, st), nth(8, st))
	if (!(nth(2, st) == nil)) {
		return []any{"err", nth(2, st)}
	} else if (!(bad == nil)) {
		return []any{"err", alCat("writes callee-saved register ", alStr(bad), " without (clobbers ...)")}
	} else if (!(und == nil)) {
		return []any{"err", alCat("unknown call/jump target (declare it with (extern ...)): ", und)}
	} else if (alTruthy(nth(9, st)) && (nth(13, st) == nil)) {
		return []any{"err", "prologue without a matching (epilogue)"}
	} else if (!(alEqual(nth(15, st), 0))) {
		return []any{"err", "unbalanced push/pop at the end of the routine"}
	} else if alTruthy(nth(16, st)) {
		return []any{
			"err",
			"the routine can fall off its end (finish with ret/jump/tail-call/epilogue/epilogue-tail/jump-r or a fatal call)",
		}
	} else {
		return []any{"ok", reverse(nth(0, st))}
	}
}

// Emit the routine entry label, lower the body statements, and finalize Alien-S validation.
func xaSysRun(nameOp any, attrsRes any) any {
	if stringp(alHead(attrsRes)) {
		return []any{"err", alHead(attrsRes)}
	} else {
		st := alHead(attrsRes)
		st1 := xaSysEmit(xaSysStSet(st, 8, []any{nameOp}), xaSysOp1("label", nameOp))
		return xaSysFinish(xaSysForms(nth(1, attrsRes), st1))
	}
}

// Reject empty routine names or names containing '.' which would confuse local-label prefixing.
func xaSysNameBadP(nm any) any {
	return alOr(xaSysContainsLoop(nm, ".", 0), func() any { return alEqual(alLen(nm), 0) })
}

// (xa-sys-compile name params forms) -> ("ok" steps) | ("err" message)
// the initial compile state; its length must equal xa-sys-state-size (asserted by the selftest)
func xaSysSt0(nameOp any, env any) any {
	return []any{
		nil,
		0,
		nil,
		func() any { if stringp(env) { return nil }; return env }(),
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nameOp,
		nil,
		nil,
		nil,
		nil,
		0,
		true,
		0,
		nil,
		nil,
		nil,
		nil,
		nil,
	}
}

// Compile and lint one Alien-S routine into ("ok" steps) or ("err" message) without touching accumulators.
func xaSysCompile(name any, params any, forms any) any {
	nameOp := xaSysLblOp(name)
	env := xaSysParams(params, nil)
	st0 := xaSysSt0(nameOp, env)
	if (nameOp == nil) {
		return []any{"err", "sys-fn: name must be a string"}
	} else if alTruthy(xaSysNameBadP(nameOp)) {
		return []any{"err", "sys-fn: a routine name may not be empty or contain '.'"}
	} else if stringp(env) {
		return []any{"err", env}
	} else if (!alTruthy(xaSysProperP(forms))) {
		return []any{"err", "sys-fn: malformed body"}
	} else {
		return xaSysRun(nameOp, xaSysAttrs(forms, st0))
	}
}

// Expand one Alien-S marker (pro/epi/epinr/falls) or raw IR step onto an xa-asm accumulator.
func xaSysApplyOne(s any, acc any) any {
	if alEqual(alHead(s), alSym("pro")) {
		return xaRtProWith(nth(1, s), nth(2, s), acc)
	} else if alEqual(alHead(s), alSym("epi")) {
		return xaRtEpiOnto(acc)
	} else if alEqual(alHead(s), alSym("falls")) {
		return acc
	} else if alEqual(alHead(s), alSym("epinr")) {
		return xaAsm(acc, movRm(15, 5, -32), movRm(14, 5, -24), movRm(3, 5, -16), movRr(4, 5), pop(5))
	} else {
		return alCons(s, acc)
	}
}

// Apply a validated list of lowered Alien-S steps onto an xa-asm instruction accumulator.
func xaSysApply(steps any, acc any) any {
	if (steps == nil) {
		return acc
	} else {
		return xaSysApply(alTail(steps), xaSysApplyOne(alHead(steps), acc))
	}
}

// labels this routine defines must not already exist in ACC (second definition of the same routine name etc.)
func xaSysAccDup(acc any, defs any) any {
	if (acc == nil) {
		return nil
	} else if (alEqual(alHead(alHead(acc)), 0) && alTruthy(xaSysMemq(nth(1, alHead(acc)), defs))) {
		return nth(1, alHead(acc))
	} else {
		return xaSysAccDup(alTail(acc), defs)
	}
}

// Collect every label string defined in a lowered Alien-S step list for duplicate detection.
func xaSysStepLabels(steps any, acc any) any {
	if (steps == nil) {
		return acc
	} else if alEqual(alHead(alHead(steps)), 0) {
		return xaSysStepLabels(alTail(steps), alCons(nth(1, alHead(steps)), acc))
	} else {
		return xaSysStepLabels(alTail(steps), acc)
	}
}

// (xa-sys-fn-onto NAME PARAMS BODY ACC): emit one Alien-S routine onto ACC (an `xa-asm` accumulator), so it is usable
// as a step inside (xa-asm acc ...). PARAMS/BODY are DATA ('(...) or quasiquote for computed names); a malformed
// routine raises a compile error naming the routine. (A function, not a macro: macro helper sets are capped at 10000
// source elements by the compiler's sandbox guard.)
func xaSysEmitRoutine(name any, params any, body any, acc any) any {
	r := xaSysCompile(name, params, body)
	if alEqual(alHead(r), "ok") {
		dup := xaSysAccDup(acc, xaSysStepLabels(nth(1, r), nil))
		if (dup == nil) {
			return xaSysApply(nth(1, r), acc)
		} else {
			panic(alCat("xa-sys-fn ", alStr(name), ": label already defined earlier: ", dup))
		}
	} else {
		panic(alCat("xa-sys-fn ", alStr(name), ": ", nth(1, r)))
	}
}

// Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames.
func xaRtProLoop(cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else {
		buf := xaAsm(acc, push(0))
		return xaRtProLoop((cnt - 1), buf)
	}
}

// Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil.
func xaRtProPush7Loop(cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else {
		buf := xaAsm(acc, pushI(7))
		return xaRtProPush7Loop((cnt - 1), buf)
	}
}

// Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax.
func xaRtProSlots(extra any, acc any) any {
	if (extra <= 0) {
		return acc
	} else if (extra <= 4) {
		return xaRtProPush7Loop(extra, acc)
	} else {
		buf := xaAsm(acc, movRi(0, 7))
		return xaRtProLoop(extra, buf)
	}
}

// Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch.
func xaRtProWith(nslots any, rawb any, acc any) any {
	buf := xaAsm(acc, push(5))
	buf_2 := xaAsm(buf, movRr(5, 4))
	buf_3 := xaAsm(buf_2, pushI(nslots))
	buf_4 := xaAsm(buf_3, push(3))
	buf_5 := xaAsm(buf_4, push(14))
	buf_6 := xaAsm(buf_5, push(15))
	extra := (nslots - 3)
	buf_7 := xaRtProSlots(extra, buf_6)
	if (rawb > 0) {
		return xaAsm(buf_7, subRi(4, rawb))
	} else {
		return buf_7
	}
}

// Emit the standard Alien runtime frame epilogue restoring r15/r14/rbx/rsp/rbp and returning.
func xaRtEpiOnto(acc any) any {
	return xaAsm(acc, movRm(15, 5, -32), movRm(14, 5, -24), movRm(3, 5, -16), movRr(4, 5), pop(5), ret())
}

// Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the legacy,
// portable-runtime, and AIR XAO data emitters).
func xaRtDataCstr(lbl any, text any, acc any) any {
	return xaAsm(acc, label(lbl), ascii(text), zeroBytes(1), align8())
}

// Emit a labeled 64-bit integer scalar word into .data.
func xaRtDataQ(lbl any, val any, acc any) any {
	buf := xaAsm(acc, label(lbl))
	return xaAsm(buf, quadData(val))
}

// Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
// (shared by the legacy code generator and the buffer-based init/quote emitters).
func xaSlotOff(slot int64) int64 {
	s8 := (slot * 8)
	return (-40 - s8)
}

// Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
// self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
func xaRtDataBclo(clbl any, flbl any, arity any, acc any) any {
	return xaAsm(
		acc,
		align8(),
		label(clbl),
		quadData(10272),
		quadLabel(flbl),
		quadData(arity),
		quadData(0),
		quadData(7),
	)
}

// Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
func xaRtActEmitU32sOnto(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w0 := alHead(xs)
		w1 := nth(1, xs)
		q := ((w1 * 4294967296) + w0)
		return xaRtActEmitU32sOnto(alTail(alTail(xs)), xaAsm(acc, quadData(q)))
	}
}

// Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
func xaRtActShaKList() any {
	return []any{
		1116352408,
		1899447441,
		3049323471,
		3921009573,
		961987163,
		1508970993,
		2453635748,
		2870763221,
		3624381080,
		310598401,
		607225278,
		1426881987,
		1925078388,
		2162078206,
		2614888103,
		3248222580,
		3835390401,
		4022224774,
		264347078,
		604807628,
		770255983,
		1249150122,
		1555081692,
		1996064986,
		2554220882,
		2821834349,
		2952996808,
		3210313671,
		3336571891,
		3584528711,
		113926993,
		338241895,
		666307205,
		773529912,
		1294757372,
		1396182291,
		1695183700,
		1986661051,
		2177026350,
		2456956037,
		2730485921,
		2820302411,
		3259730800,
		3345764771,
		3516065817,
		3600352804,
		4094571909,
		275423344,
		430227734,
		506948616,
		659060556,
		883997877,
		958139571,
		1322822218,
		1537002063,
		1747873779,
		1955562222,
		2024104815,
		2227730452,
		2361852424,
		2428436474,
		2756734187,
		3204031479,
		3329325298,
	}
}

// Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
// Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
func xaRtActEmitShaniGroupOnto(g any, acc any) any {
	m0 := (3 + (g & 3))
	m1 := (3 + ((g + 1) & 3))
	m3 := (3 + ((g + 3) & 3))
	koff := (g * 16)
	a1 := func() any { if (g < 4) { return xaAsm(acc, movdquXm(m0, 6, koff), pshufbXx(m0, 8)) }; return acc }()
	a2 := xaAsm(a1, movdquXm(0, 8, koff), padddXx(0, m0), sha256rnds2Xx(2, 1))
	a3 := func() any { if ((g >= 3) && (g <= 14)) { return xaAsm(a2, movdqaXx(7, m0), palignrXxi(7, m3, 4), padddXx(m1, 7), sha256msg2Xx(m1, m0)) }; return a2 }()
	a4 := xaAsm(a3, pshufdXxi(0, 0, 14), sha256rnds2Xx(1, 2))
	if ((g >= 1) && (g <= 12)) {
		return xaAsm(a4, sha256msg1Xx(m3, m0))
	} else {
		return a4
	}
}

// Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
func xaRtActEmitShaniGroupsLoop(g any, acc any) any {
	if (g >= 16) {
		return acc
	} else {
		return xaRtActEmitShaniGroupsLoop((g + 1), xaRtActEmitShaniGroupOnto(g, acc))
	}
}

// Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
// Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
func xaRtActEmitShani64roundsOnto(acc any) any {
	__th_1 := xaAsm(acc, movdqaXx(9, 1), movdqaXx(10, 2))
	__th_2 := xaRtActEmitShaniGroupsLoop(0, __th_1)
	__th_3 := xaOp2("paddd-xx", 1, 9, __th_2)
	return xaOp2("paddd-xx", 2, 10, __th_3)
}

// Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately.
func xaStrCmpRev(s1 string, s2 string, idx int64) int64 {
	if (idx < 0) {
		return 0
	} else {
		c1 := alAt(s1, idx)
		c2 := alAt(s2, idx)
		if (c1 < c2) {
			return -1
		} else if (c1 > c2) {
			return 1
		} else {
			return xaStrCmpRev(s1, s2, alWrap((idx - 1)))
		}
	}
}

// Fast length-first, reverse-byte string comparator providing a total order for AVL symbol trees.
func xaStrCmp(s1 string, s2 string) int64 {
	if alEqual(s1, s2) {
		return 0
	} else {
		l1 := alLen(s1)
		l2 := alLen(s2)
		if (l1 < l2) {
			return -1
		} else if (l1 > l2) {
			return 1
		} else {
			return xaStrCmpRev(s1, s2, alWrap((l1 - 1)))
		}
	}
}

// Return the greater of two numbers (used for AVL subtree height maintenance).
func xaMax2(x any, y any) any {
	if (x > y) {
		return x
	} else {
		return y
	}
}

// Insert or update a key-value entry in an immutable Stage-0 AVL map.
func xaAvlPut(k any, v any, tr any) any {
	return alPut(func() any { if (tr == nil) { return map[any]any{} }; return tr }(), k, v)
}

// Look up a string key in an AVL tree, returning (t . val) if present or nil if absent.
func xaAvlGet(k any, tr any) any {
	if (tr == nil) {
		return nil
	} else {
		v := alGet(tr, k)
		if (v == nil) {
			if alHas(tr, k) {
				return alCons(true, nil)
			} else {
				return nil
			}
		} else {
			return alCons(true, v)
		}
	}
}

// Look up a key in a hash-map symbol table, returning (t . val) to disambiguate stored nil from absent.
func xaSbGet(s any, sb any) any {
	if (sb == nil) {
		return nil
	} else {
		v := alGet(sb, s)
		if (v == nil) {
			if alHas(sb, s) {
				return alCons(true, nil)
			} else {
				return nil
			}
		} else {
			return alCons(true, v)
		}
	}
}

// Insert or update a key in a hash-map symbol table, lazily allocating the map when nil.
func xaSbPut(s any, v any, sb any) any {
	return alPut(func() any { if (sb == nil) { return map[any]any{} }; return sb }(), s, v)
}

// Non-consing lookup: returns the stored value directly (nil if absent).
// ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
func xaSbGetVal(s any, sb any) any {
	if (sb == nil) {
		return nil
	} else {
		return alGet(sb, s)
	}
}

// Non-consing membership test.
func xaSbHasP(s any, sb any) any {
	if (sb == nil) {
		return nil
	} else {
		return alHas(sb, s)
	}
}

// Look up a label's address/entry in the assembler label map, returning (t . val) or nil.
func xaLblGet(lbl any, ltbl any) any {
	if (ltbl == nil) {
		return nil
	} else {
		v := alGet(ltbl, lbl)
		if (v == nil) {
			if alHas(ltbl, lbl) {
				return alCons(true, nil)
			} else {
				return nil
			}
		} else {
			return alCons(true, v)
		}
	}
}

// Record a label's address/entry in the assembler label map, lazily creating the map if nil.
func xaLblPut(lbl any, v any, ltbl any) any {
	return alPut(func() any { if (ltbl == nil) { return map[any]any{} }; return ltbl }(), lbl, v)
}

// Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15).
func xaRegName(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rcx"
	case 2:
		return "rdx"
	case 3:
		return "rbx"
	case 4:
		return "rsp"
	case 5:
		return "rbp"
	case 6:
		return "rsi"
	case 7:
		return "rdi"
	case 8:
		return "r8"
	case 9:
		return "r9"
	case 10:
		return "r10"
	case 11:
		return "r11"
	case 12:
		return "r12"
	case 13:
		return "r13"
	case 14:
		return "r14"
	default:
		return "r15"
	}
}

// Map x86-64 GPR number 0..15 to its low 8-bit register name (al..r15b).
func xaReg8Name(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "al"
	case 1:
		return "cl"
	case 2:
		return "dl"
	case 3:
		return "bl"
	case 4:
		return "spl"
	case 5:
		return "bpl"
	case 6:
		return "sil"
	case 7:
		return "dil"
	case 8:
		return "r8b"
	case 9:
		return "r9b"
	case 10:
		return "r10b"
	case 11:
		return "r11b"
	case 12:
		return "r12b"
	case 13:
		return "r13b"
	case 14:
		return "r14b"
	default:
		return "r15b"
	}
}

// Map x86-64 GPR number 0..15 to its 32-bit register name (eax..r15d).
func xaReg32Name(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "eax"
	case 1:
		return "ecx"
	case 2:
		return "edx"
	case 3:
		return "ebx"
	case 4:
		return "esp"
	case 5:
		return "ebp"
	case 6:
		return "esi"
	case 7:
		return "edi"
	case 8:
		return "r8d"
	case 9:
		return "r9d"
	case 10:
		return "r10d"
	case 11:
		return "r11d"
	case 12:
		return "r12d"
	case 13:
		return "r13d"
	case 14:
		return "r14d"
	default:
		return "r15d"
	}
}

// Map x86-64 GPR number 0..15 to its 16-bit register name (ax..r15w).
func xaReg16Name(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "ax"
	case 1:
		return "cx"
	case 2:
		return "dx"
	case 3:
		return "bx"
	case 4:
		return "sp"
	case 5:
		return "bp"
	case 6:
		return "si"
	case 7:
		return "di"
	case 8:
		return "r8w"
	case 9:
		return "r9w"
	case 10:
		return "r10w"
	case 11:
		return "r11w"
	case 12:
		return "r12w"
	case 13:
		return "r13w"
	case 14:
		return "r14w"
	default:
		return "r15w"
	}
}

// Format an XMM vector register index as its Intel/GAS name (xmm0..xmm15).
func xaXmmName(r int64) string {
	return alCat("xmm", alStr(r))
}

// Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15).
func xaYmmName(r int64) string {
	return alCat("ymm", alStr(r))
}

// Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15.
func xaCcCode(cc string) int64 {
	if (alLen(cc) == 0) {
		return 15
	} else {
		__xar_case_k := alAt(cc, 0)
		switch __xar_case_k {
		case 110:
			if alEqual(cc, "ne") {
				return 5
			} else if alEqual(cc, "no") {
				return 1
			} else if alEqual(cc, "ns") {
				return 9
			} else {
				return 15
			}
		case 101:
			if alEqual(cc, "e") {
				return 4
			} else {
				return 15
			}
		case 108:
			if alEqual(cc, "l") {
				return 12
			} else if alEqual(cc, "le") {
				return 14
			} else {
				return 15
			}
		case 103:
			if alEqual(cc, "ge") {
				return 13
			} else {
				return 15
			}
		case 97:
			if alEqual(cc, "a") {
				return 7
			} else if alEqual(cc, "ae") {
				return 3
			} else {
				return 15
			}
		case 98:
			if alEqual(cc, "b") {
				return 2
			} else if alEqual(cc, "be") {
				return 6
			} else {
				return 15
			}
		case 111:
			if alEqual(cc, "o") {
				return 0
			} else {
				return 15
			}
		case 115:
			if alEqual(cc, "s") {
				return 8
			} else {
				return 15
			}
		default:
			return 15
		}
	}
}

// Format the low 8 bits of an integer as a two-character lowercase hex string via table slice.
func xaHexByte(b int64) string {
	u := (b & 255)
	off := alWrap(alShl(u, 1))
	return alSub("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", off, alWrap((off + 2)))
}

// Format a 16-bit integer as four little-endian lowercase hex characters.
func xaHexU16(n int64) string {
	u := (n & 65535)
	b0 := (u & 255)
	b1 := alShr(u, 8)
	return alCat(xaHexByte(b0), xaHexByte(b1))
}

// Format a 32-bit integer as eight little-endian lowercase hex characters.
func xaHexU32(n int64) string {
	u := (n & 4294967295)
	lo := (u & 65535)
	hi := alShr(u, 16)
	return alCat(xaHexU16(lo), xaHexU16(hi))
}

// Format a 64-bit integer as sixteen little-endian lowercase hex characters.
func xaHexU64(n any) string {
	lo := alMod(n, 4294967296)
	diff := (n - lo)
	q := alDiv(diff, 4294967296)
	hi := alMod(q, 4294967296)
	return alCat(xaHexU32(lo), xaHexU32(hi))
}

// Build a hex string of cnt zero bytes using 8-byte chunks for fast padding.
func xaHexZerosLoop(cnt int64, acc XaIrStrList) string {
	if (cnt <= 0) {
		return xaJoinRev(acc)
	} else if (cnt >= 8) {
		return xaHexZerosLoop(alWrap((cnt - 8)), alCons("0000000000000000", acc))
	} else {
		return xaHexZerosLoop(alWrap((cnt - 1)), alCons("00", acc))
	}
}

// Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator.
func xaHexStrLoop(s string, idx int64, lim int64, acc XaIrStrList) string {
	if (idx >= lim) {
		return xaJoinRev(acc)
	} else {
		cc := alAt(s, idx)
		return xaHexStrLoop(s, alWrap((idx + 1)), lim, alCons(xaHexByte(cc), acc))
	}
}

// Encode a raw byte string into lowercase hex for ELF hex output.
func xaHexAscii(s string) string {
	return xaHexStrLoop(s, 0, alLen(s), nil)
}

// Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63).
func xaPk1(b0 int64) int64 {
	return (72057594037927936 | (b0 & 255))
}

// Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte).
func xaPk2(b0 int64, b1 int64) int64 {
	return (144115188075855872 | ((b0 & 255) | alWrap(alShl((b1 & 255), 8))))
}

// Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte).
func xaPk3(b0 int64, b1 int64, b2 int64) int64 {
	return (216172782113783808 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | alWrap(alShl((b2 & 255), 16)))))
}

// Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte).
func xaPk4(b0 int64, b1 int64, b2 int64, b3 int64) int64 {
	return (288230376151711744 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | (alWrap(alShl((b2 & 255), 16)) | alWrap(alShl((b3 & 255), 24))))))
}

// Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte).
func xaPk5(b0 int64, b1 int64, b2 int64, b3 int64, b4 int64) int64 {
	return (360287970189639680 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | (alWrap(alShl((b2 & 255), 16)) | (alWrap(alShl((b3 & 255), 24)) | alWrap(alShl((b4 & 255), 32)))))))
}

// Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte).
func xaPk6(b0 int64, b1 int64, b2 int64, b3 int64, b4 int64, b5 int64) int64 {
	return (432345564227567616 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | (alWrap(alShl((b2 & 255), 16)) | (alWrap(alShl((b3 & 255), 24)) | (alWrap(alShl((b4 & 255), 32)) | alWrap(alShl((b5 & 255), 40))))))))
}

// Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63).
func xaPkU32(n int64) int64 {
	return (288230376151711744 | (n & 4294967295))
}

// Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk.
func xaPk1U32(b0 int64, n int64) int64 {
	return (360287970189639680 | ((b0 & 255) | alWrap(alShl((n & 4294967295), 8))))
}

// Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk.
func xaPk2U32(b0 int64, b1 int64, n int64) int64 {
	return (432345564227567616 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | alWrap(alShl((n & 4294967295), 16)))))
}

// Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk.
func xaPk3U32(b0 int64, b1 int64, b2 int64, n int64) int64 {
	return (504403158265495552 | ((b0 & 255) | (alWrap(alShl((b1 & 255), 8)) | (alWrap(alShl((b2 & 255), 16)) | alWrap(alShl((n & 4294967295), 24))))))
}

// Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream.
func xaPushU64Raw(n any, acc any) any {
	if ((n >= 0) && (n <= 1152921504606846975)) {
		lo := (n & 4294967295)
		hi := alShr(n, 32)
		return alCons(xaPkU32(hi), alCons(xaPkU32(lo), acc))
	} else {
		lo := alMod(n, 4294967296)
		diff := (n - lo)
		q := alDiv(diff, 4294967296)
		hi := alMod(q, 4294967296)
		a1 := alCons(xaPkU32(lo), acc)
		return alCons(xaPkU32(hi), a1)
	}
}

// Emit cnt bytes of NOP alignment padding as few instructions using pre-packed 1..7-byte fixnum chunks: the
// recommended multi-byte forms 0F 1F /0 (3..7 bytes) and 90 / 90 90 for 1..2, so fall-through paths decode fast.
func xaPushNopsRaw(cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else if (cnt >= 7) {
		return xaPushNopsRaw(alWrap((cnt - 7)), alCons(504403158273892111, acc))
	} else {
		__xar_case_k := cnt
		switch __xar_case_k {
		case 6:
			return alCons(432345565370453862, acc)
		case 5:
			return alCons(360287970194104079, acc)
		case 4:
			return alCons(288230376155913999, acc)
		case 3:
			return alCons(216172782113791759, acc)
		case 2:
			return alCons(144115188075892880, acc)
		default:
			return alCons(72057594037928080, acc)
		}
	}
}

// Test whether an integer fits in unsigned 32-bit range [0, 2^32 - 1] (enables shorter mov r32, imm32).
func xaU32Fits(n any) any {
	return ((n >= 0) && (n <= 4294967295))
}

// Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1].
func xaI32Fits(n any) any {
	return ((n >= -2147483648) && (n <= 2147483647))
}

// Assert that a displacement, immediate, or branch offset fits in signed 32-bit range.
func xaChkI32(n any, ctx any) any {
	if alTruthy(xaI32Fits(n)) {
		return n
	} else {
		panic(alCat("32-bit immediate/disp/rel out of range: ", ctx))
	}
}

// Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free.
func xaChkI32Lbl(n any, lbl any) any {
	if ((n >= -2147483648) && (n <= 2147483647)) {
		return n
	} else {
		panic(alCat("32-bit immediate/disp/rel out of range: ", xaGasLbl(lbl)))
	}
}

// Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127].
func xaI8Fits(n int64) bool {
	return ((n >= -128) && (n <= 127))
}

// Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding.
func xaRegHi(r int64) int64 {
	if (r >= 8) {
		return 1
	} else {
		return 0
	}
}

// Extract the low 3-bit hardware register encoding field (0..7).
func xaRegLo(r int64) int64 {
	return (r & 7)
}

// Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B).
func xaRex(w int64, r int64, x int64, b int64) int64 {
	return (64 | (alWrap(alShl(w, 3)) | (alWrap(alShl(r, 2)) | (alWrap(alShl(x, 1)) | b))))
}

// Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`.
func xaRexW1(rhi int64, bhi int64) int64 {
	return (72 | (alWrap(alShl(rhi, 2)) | bhi))
}

// Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`.
func xaRexRb(w int64, rhi int64, bhi int64) int64 {
	return ((64 | alWrap(alShl(w, 3))) | (alWrap(alShl(rhi, 2)) | bhi))
}

// Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set.
func xaRexB(bhi int64) int64 {
	return (72 | bhi)
}

// Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm).
func xaModrm(m int64, reg int64, rm int64) int64 {
	return (alWrap(alShl(m, 6)) | (alWrap(alShl(reg, 3)) | rm))
}

// O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
// It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
func xaPeepEmit(ins any, acc any) any {
	op2 := alHead(ins)
	if (acc == nil) {
		__xar_case_k := op2
		switch __xar_case_k {
		case 1, 94:
			if (nth(1, ins) == nth(2, ins)) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 34, 35, 36:
			if alEqual(nth(2, ins), 0) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		default:
			return alCons(ins, acc)
		}
	} else {
		prev := alHead(acc)
		op1 := alHead(prev)
		__xar_case_k := op2
		switch __xar_case_k {
		case 0:
			if (((op1 == 7) || (op1 == 8)) && alEqual(nth(1, prev), nth(1, ins))) {
				return alCons(ins, alTail(acc))
			} else {
				return alCons(ins, acc)
			}
		case 1:
			if (nth(1, ins) == nth(2, ins)) {
				return acc
			} else if (op1 == 1) {
				return xaPeepFoldMovmov(prev, ins, acc)
			} else if ((op1 == 4) && (nth(1, prev) == nth(1, ins))) {
				return xaPeepEmit(ins, alTail(acc))
			} else {
				return alCons(ins, acc)
			}
		case 2:
			if ((op1 == 3) && (nth(1, prev) == 5) && (nth(2, ins) == 5) && (nth(2, prev) == nth(3, ins))) {
				return xaPeepFoldStoreload(nth(3, prev), nth(1, ins), acc)
			} else if ((op1 == 2) &&
				(nth(1, prev) == nth(1, ins)) &&
				(nth(2, prev) == nth(2, ins)) &&
				(nth(3, prev) == nth(3, ins)) &&
				(!(nth(1, prev) == nth(2, prev)))) {
				return acc
			} else {
				if (nth(2, ins) == 5) {
					fw := xaPeepFwdStoreload2(ins, acc)
					if (fw == nil) {
						return alCons(ins, acc)
					} else {
						return fw
					}
				} else {
					return alCons(ins, acc)
				}
			}
		case 4:
			if (((op1 == 4) || (op1 == 1)) && (nth(1, prev) == nth(1, ins))) {
				return xaPeepEmit(ins, alTail(acc))
			} else {
				return alCons(ins, acc)
			}
		case 34, 35, 36:
			if alEqual(nth(2, ins), 0) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 19:
			if (op1 == 18) {
				return xaPeepFoldPp(nth(1, prev), nth(1, ins), alTail(acc))
			} else {
				return alCons(ins, acc)
			}
		case 79:
			if ((op1 == 79) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 80:
			if (((op1 == 79) && (nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
				((op1 == 80) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins)))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 94:
			if (nth(1, ins) == nth(2, ins)) {
				return acc
			} else if ((op1 == 94) &&
				(((nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
					((nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		default:
			return alCons(ins, acc)
		}
	}
}

// O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs.
func xaPeepFoldMovmov(prev any, ins any, acc any) any {
	p1 := nth(1, prev)
	p2 := nth(2, prev)
	i1 := nth(1, ins)
	i2 := nth(2, ins)
	if ((p1 == i2) && (p2 == i1)) {
		return acc
	} else if (p1 == i1) {
		if (p2 == i2) {
			return acc
		} else if (!(i2 == i1)) {
			return xaPeepEmit(ins, alTail(acc))
		} else {
			return alCons(ins, acc)
		}
	} else {
		return alCons(ins, acc)
	}
}

// Fold push src; pop dst into nothing (same reg) or mov-rr dst, src during O1 peephole.
func xaPeepFoldPp(src any, dst any, acc any) any {
	if (src == dst) {
		return acc
	} else {
		return xaPeepEmit([]any{1, dst, src}, acc)
	}
}

// Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot.
func xaPeepFoldStoreload(sreg any, dreg any, acc any) any {
	if (sreg == dreg) {
		return acc
	} else {
		return xaPeepEmit([]any{1, dreg, sreg}, acc)
	}
}

// Detect flag-preserving no-op IR instructions (self-moves, shifts by 0) to drop anywhere. `add/sub/or/xor r, 0`
// are NOT listed: they rewrite ZF/SF/PF/CF/OF, so they may only be elided when the next real instruction kills EFLAGS.
func xaPeepNopP(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 94:
		return (nth(1, ins) == nth(2, ins))
	case 34, 35, 36:
		return alEqual(nth(2, ins), 0)
	default:
		return nil
	}
}

// Tail-recursively drive the O1 peephole pass over an IR stream; returns `'xa-need-norm` if symbolic opcodes appear.
func xaPeepLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		i1 := alHead(xs)
		r1 := alTail(xs)
		op := alHead(i1)
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 1, 2, 4, 19, 79, 80, 94:
			return xaPeepLoop(r1, xaPeepEmit(i1, acc))
		case 34, 35, 36:
			if alEqual(nth(2, i1), 0) {
				return xaPeepLoop(r1, acc)
			} else {
				return xaPeepLoop(r1, alCons(i1, acc))
			}
		case 11, 12, 32, 33:
			if (alEqual(nth(2, i1), 0) && alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(r1)))) {
				return xaPeepLoop(r1, acc)
			} else {
				return xaPeepLoop(r1, alCons(i1, acc))
			}
		default:
			if numberp(op) {
				return xaPeepLoop(r1, alCons(i1, acc))
			} else {
				return alSym("xa-need-norm")
			}
		}
	}
}

// Run the O1 peephole optimizer over an instruction list, normalizing symbolic opcodes lazily on demand.
func xaPeephole(insts any) any {
	res := xaPeepLoop(insts, nil)
	if alEq(res, alSym("xa-need-norm")) {
		return xaPeepLoop(xaNormInstsLoop(insts, nil), nil)
	} else {
		return res
	}
}

// Identify data/alignment pseudo-ops (opcodes 46..51) that must survive dead-code stripping at O2.
func xaO2PseudoP(op any) any {
	return ((op >= 46) && (op <= 51))
}

// Identify unconditional control-flow terminators (jmp, jmp-s, ret, jmp-r) that start dead-code regions at O2.
func xaO2TermP(op any) any {
	return ((op == 7) || (op == 8) || (op == 21) || (op == 60))
}

// Test whether an instruction is a direct jmp or jcc targeting a specific label.
func xaO2BranchToP(ins any, lbl any) any {
	op := alHead(ins)
	if ((op == 7) || (op == 8)) {
		return alEqual(nth(1, ins), lbl)
	} else if ((op == 5) || (op == 6)) {
		return alEqual(nth(2, ins), lbl)
	} else {
		return nil
	}
}

// Test whether an instruction unconditionally overwrites a register without reading it first.
func xaO2OverwritesRegP(ins any, reg any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 4, 16:
		return (nth(1, ins) == reg)
	case 1, 2, 14:
		return ((nth(1, ins) == reg) && (!(nth(2, ins) == reg)))
	default:
		return nil
	}
}

// Advance past consecutive numeric label definitions to inspect the first real instruction at that address.
func xaO2SkipLabels(xs any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(alHead(xs)), 0) {
		return xaO2SkipLabels(alTail(xs))
	} else {
		return xs
	}
}

// Promote a small jump-threading alist to a hash map when more than 8 labels are recorded.
func xaO2FwdAlistToMap(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		e := alHead(xs)
		return xaO2FwdAlistToMap(alTail(xs), alPut(m, alHead(e), alTail(e)))
	}
}

// Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above).
func xaO2FwdPut(lbl any, val any, tbl any, cnt any) any {
	if (cnt < 8) {
		return alCons(alCons(lbl, val), tbl)
	} else if (cnt == 8) {
		return alPut(xaO2FwdAlistToMap(reverse(tbl), map[any]any{}), lbl, val)
	} else {
		return alPut(tbl, lbl, val)
	}
}

// Build the O2 jump-threading table mapping labels that land directly on jmp or ret to their targets;
// returns `'xa-need-norm` if any symbolic (non-numeric) opcode is encountered.
func xaO2BuildFwdLoop(xs any, tbl any, cnt any) any {
	if (xs == nil) {
		return tbl
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, 0) {
			nxt := xaO2SkipLabels(alTail(xs))
			if (nxt == nil) {
				return xaO2BuildFwdLoop(alTail(xs), tbl, cnt)
			} else {
				lbl := nth(1, ins)
				ni := alHead(nxt)
				nop := alHead(ni)
				if (!numberp(nop)) {
					return alSym("xa-need-norm")
				} else if ((nop == 7) || (nop == 8)) {
					dst := nth(1, ni)
					if (!(alEqual(lbl, dst))) {
						return xaO2BuildFwdLoop(alTail(xs), xaO2FwdPut(lbl, alCons(1, dst), tbl, cnt), alWrap((cnt + 1)))
					} else {
						return xaO2BuildFwdLoop(alTail(xs), tbl, cnt)
					}
				} else if (nop == 21) {
					return xaO2BuildFwdLoop(alTail(xs), xaO2FwdPut(lbl, alCons(2, true), tbl, cnt), alWrap((cnt + 1)))
				} else {
					return xaO2BuildFwdLoop(alTail(xs), tbl, cnt)
				}
			}
		} else if numberp(op) {
			return xaO2BuildFwdLoop(alTail(xs), tbl, cnt)
		} else {
			return alSym("xa-need-norm")
		}
	}
}

// Chase up to hops entries in the O2 jump-threading table, collapsing jump chains and jmp-to-ret.
func xaO2ResolveLbl(lbl any, ftbl any, hops any, isjmp any) any {
	if (hops <= 0) {
		return alCons(1, lbl)
	} else {
		ent := xaLblGetVal(lbl, ftbl)
		if (ent == nil) {
			return alCons(1, lbl)
		} else if (alHead(ent) == 2) {
			if alTruthy(isjmp) {
				return alCons(2, true)
			} else {
				return alCons(1, lbl)
			}
		} else {
			dst := alTail(ent)
			if alEqual(dst, lbl) {
				return alCons(1, lbl)
			} else {
				return xaO2ResolveLbl(dst, ftbl, alWrap((hops - 1)), isjmp)
			}
		}
	}
}

// Rewrite jmp/jcc targets through the O2 jump-threading table (converting jmp-to-ret into ret).
func xaO2ThreadInst(ins any, ftbl any) any {
	if (ftbl == nil) {
		return ins
	} else {
		op := alHead(ins)
		if ((op == 7) || (op == 8)) {
			lbl := nth(1, ins)
			res := xaO2ResolveLbl(lbl, ftbl, 4, true)
			if (alHead(res) == 2) {
				return []any{21}
			} else if (!(alEqual(alTail(res), lbl))) {
				return []any{7, alTail(res)}
			} else {
				return ins
			}
		} else if ((op == 5) || (op == 6)) {
			lbl := nth(2, ins)
			res := xaO2ResolveLbl(lbl, ftbl, 4, nil)
			if (!(alEqual(alTail(res), lbl))) {
				return []any{5, nth(1, ins), alTail(res)}
			} else {
				return ins
			}
		} else {
			return ins
		}
	}
}

// Register-only instruction (no store, call, branch, label or implicit register) that a stack-slot reload may be
// forwarded across: returns its destination register, -1 if it writes only flags, or nil if it is not such an op.
func xaPeepFwdDst(x any) any {
	__xar_case_k := alHead(x)
	switch __xar_case_k {
	case 1, 2, 4, 14, 15, 16, 11, 12, 23, 24, 25, 26, 27, 31, 32, 33, 34, 35, 36, 37, 77, 61, 62, 38, 40, 42, 44, 163:
		return nth(1, x)
	case 10, 13, 22, 28:
		return -1
	default:
		return nil
	}
}

// Walk back over at most `k` already-emitted instructions looking for a store `mov [rbp+off], S` or prior load
// `mov R, [rbp+off]` that a reload of [rbp+off] can be forwarded from; `wmask` accumulates registers written on the
// way. Only register-only ops, conditional branches (fall-through path), and 8-byte stores (`mov-mr`/`mov-mi64`) to
// OTHER, non-overlapping rbp slots may intervene; anything writing rbp is a blocker. Returns source reg, or nil.
func xaPeepFwdFind(xs any, off any, k any, wmask any) any {
	if ((xs == nil) || (k <= 0)) {
		return nil
	} else {
		x := alHead(xs)
		op := alHead(x)
		if (op == 3) {
			if (!(nth(1, x) == 5)) {
				return nil
			} else if (nth(2, x) == off) {
				sr := nth(3, x)
				if ((sr == 5) || (sr == 4) || (!((wmask & alWrap(alShl(1, sr))) == 0))) {
					return nil
				} else {
					return sr
				}
			} else if ((alWrap((nth(2, x) - off)) >= 8) || (alWrap((off - nth(2, x))) >= 8)) {
				return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), wmask)
			} else {
				return nil
			}
		} else if (op == 142) {
			if ((nth(1, x) == 5) && ((alWrap((nth(2, x) - off)) >= 8) || (alWrap((off - nth(2, x))) >= 8))) {
				return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), wmask)
			} else {
				return nil
			}
		} else if (op == 2) {
			xd := nth(1, x)
			if (xd == 5) {
				return nil
			} else if ((nth(2, x) == 5) &&
				(nth(3, x) == off) &&
				(!(xd == 4)) &&
				((wmask & alWrap(alShl(1, xd))) == 0)) {
				return xd
			} else {
				return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), (wmask | alWrap(alShl(1, xd))))
			}
		} else if ((op == 5) || (op == 6)) {
			return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), wmask)
		} else {
			xd := xaPeepFwdDst(x)
			if (xd == nil) {
				return nil
			} else if (xd == -1) {
				return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), wmask)
			} else if (xd == 5) {
				return nil
			} else {
				return xaPeepFwdFind(alTail(xs), off, alWrap((k - 1)), (wmask | alWrap(alShl(1, xd))))
			}
		}
	}
}

// Store/load-to-load forwarding: `mov [rbp+off], S` or `mov S, [rbp+off]` followed by `mov D, [rbp+off]` becomes
// `mov D, S` (or drops the reload when D = S) when intervening instructions leave S and the slot intact (no GC).
// Returns the new accumulator, or nil when the pattern does not apply.
func xaPeepFwdStoreload2(ins any, acc any) any {
	if ((acc == nil) || (!(nth(2, ins) == 5))) {
		return nil
	} else {
		sr := xaPeepFwdFind(acc, nth(3, ins), 8, 0)
		if (sr == nil) {
			return nil
		} else if (sr == nth(1, ins)) {
			return acc
		} else {
			return alCons([]any{1, nth(1, ins), sr}, acc)
		}
	}
}

// O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32.
func xaPeepO2FoldLea(prev any, ins any, op2 any, acc any, rem any) any {
	if (nth(1, prev) == nth(1, ins)) {
		if (op2 == 4) {
			return xaPeepO2Emit(ins, alTail(acc), rem)
		} else if ((op2 == 1) && (!(nth(2, ins) == nth(1, ins)))) {
			return xaPeepO2Emit(ins, alTail(acc), rem)
		} else if (((op2 == 2) || (op2 == 14)) && (nth(1, prev) == nth(2, ins))) {
			sum := (nth(3, prev) + nth(3, ins))
			if alTruthy(xaI32Fits(sum)) {
				return xaPeepO2Emit([]any{op2, nth(1, ins), nth(2, prev), sum}, alTail(acc), rem)
			} else {
				return alCons(ins, acc)
			}
		} else {
			return alCons(ins, acc)
		}
	} else {
		return alCons(ins, acc)
	}
}

// Test whether an instruction writes a register or imposes a barrier to cross-instruction peephole copy tracking.
func xaPeepOpModifiesRegP(ins any, reg any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 3, 10, 13, 17, 22, 28, 39, 41, 43, 45, 71, 75, 136, 142, 144, 150, 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176:
		return nil
	case 1, 2, 4, 11, 12, 14, 15, 16, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 137, 138, 139, 141, 143, 148, 163:
		return (nth(1, ins) == reg)
	case 76, 140, 145:
		return (nth(2, ins) == reg)
	default:
		return true
	}
}

// Test whether a single lookahead instruction is guaranteed to clobber EFLAGS without reading them.
func xaPeepEflagsSafeNextP(ins any) any {
	if (pairp(ins) == nil) {
		return nil
	} else {
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 9, 10, 11, 12, 13, 21, 22, 23, 24, 25, 26, 27, 28, 31, 32, 33, 59, 163:
			return true
		default:
			return nil
		}
	}
}

// Test whether EFLAGS is provably dead across at most `depth` straight-line non-flag-reading instructions before
// reaching an instruction that unconditionally kills EFLAGS without reading them.
func xaPeepEflagsDeadP(xs any, depth any) any {
	if ((xs == nil) || (depth <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alTruthy(xaPeepNopP(ins)) {
			return xaPeepEflagsDeadP(alTail(xs), depth)
		} else if ((op == 50) || (op == 51)) {
			return xaPeepEflagsDeadP(alTail(xs), depth)
		} else if alTruthy(xaPeepEflagsSafeNextP(ins)) {
			return true
		} else {
			__xar_case_k := op
			switch __xar_case_k {
			case 1, 2, 3, 4, 14, 15, 16, 17, 18, 19, 34, 35, 36, 38, 39, 40, 41, 42, 43, 44, 45, 56, 70, 71, 135, 136, 142, 150:
				return xaPeepEflagsDeadP(alTail(xs), alWrap((depth - 1)))
			default:
				return nil
			}
		}
	}
}

// Detect `add/sub/or/xor r, 0`: its only effect is on EFLAGS, so it is droppable only when the next real
// instruction overwrites EFLAGS without reading them (else `je`/`jo`/`setcc` would observe stale flags).
func xaPeepDeadZeroAluP(ins any, nextIns any) any {
	op := alHead(ins)
	return alAnd(
		((op == 11) || (op == 12) || (op == 32) || (op == 33)),
		func() any {
			return alAnd(alEqual(nth(2, ins), 0), func() any { return xaPeepEflagsSafeNextP(nextIns) })
		},
	)
}

// Scan lookahead instruction stream skipping nops and align directives to find the next real instruction.
func xaPeepNextRealIns(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaPeepNopP(alHead(xs))) {
		return xaPeepNextRealIns(alTail(xs))
	} else if alTruthy(func() any {
		op := alHead(alHead(xs))
		return (alEq(op, 50) || alEq(op, 51))
	}()) {
		return xaPeepNextRealIns(alTail(xs))
	} else {
		return alHead(xs)
	}
}

// Drop a dead pure register producer `prev2` sitting immediately behind a non-reading `mov-mr`/`mov-mi64` store
// `prev` when `ins` unconditionally overwrites `prev2`'s destination register without reading it.
func xaPeepO2DeadBeforeStore(prev any, ins any, acc any, rem any) any {
	if (alTail(acc) == nil) {
		return nil
	} else {
		prev2 := alHead(alTail(acc))
		op2a := alHead(prev2)
		if ((op2a == 1) || (op2a == 4) || (op2a == 14) || ((op2a == 2) && (nth(2, prev2) == 5))) {
			ra := nth(1, prev2)
			op1 := alHead(prev)
			if (alTruthy(xaO2OverwritesRegP(ins, ra)) &&
				(!(nth(1, prev) == ra)) &&
				((op1 == 142) || (!(nth(3, prev) == ra)))) {
				return xaPeepO2Emit(ins, alCons(prev, alTail(alTail(acc))), rem)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Process mov-rr against immediate previous instruction in O2 peephole pass.
func xaPeepO2EmitMov(prev any, ins any, acc any, rem any) any {
	op1 := alHead(prev)
	if (op1 == 1) {
		return xaPeepO2FoldMovmov(prev, ins, acc, rem)
	} else if (op1 == 14) {
		return xaPeepO2FoldLea(prev, ins, 1, acc, rem)
	} else if ((op1 == 4) && (nth(1, prev) == nth(1, ins)) && (!(nth(2, ins) == nth(1, ins)))) {
		return xaPeepO2Emit(ins, alTail(acc), rem)
	} else if ((op1 == 2) &&
		(nth(2, prev) == 5) &&
		(nth(1, prev) == nth(1, ins)) &&
		(!(nth(2, ins) == nth(1, ins)))) {
		return xaPeepO2Emit(ins, alTail(acc), rem)
	} else if ((op1 == 3) || (op1 == 142)) {
		ds := xaPeepO2DeadBeforeStore(prev, ins, acc, rem)
		if (ds == nil) {
			return alCons(ins, acc)
		} else {
			return ds
		}
	} else {
		return alCons(ins, acc)
	}
}

// Fold `mov r, 0` into the shorter zero-latency `xor r64, r64` (`27`) when EFLAGS is provably dead and
// the next instruction does not immediately overwrite or copy-fold `r`.
func xaPeepO2ZeroRi(ins any, acc any, rem any) any {
	if (alEqual(nth(2, ins), 0) &&
		(!(pairp(rem) &&
			(alTruthy(xaO2OverwritesRegP(alHead(rem), nth(1, ins))) ||
				((alHead(alHead(rem)) == 1) && (nth(2, alHead(rem)) == nth(1, ins)))))) &&
		alTruthy(xaPeepEflagsDeadP(rem, 3))) {
		return alCons([]any{27, nth(1, ins), nth(1, ins)}, acc)
	} else {
		return alCons(ins, acc)
	}
}

// Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
// EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
func xaPeepO2Emit(ins any, acc any, rem any) any {
	op2 := alHead(ins)
	if (acc == nil) {
		if (op2 == 4) {
			return xaPeepO2ZeroRi(ins, acc, rem)
		} else if (((op2 == 11) || (op2 == 12) || (op2 == 32) || (op2 == 33)) &&
			alEqual(nth(2, ins), 0) &&
			alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
			return acc
		} else {
			return alCons(ins, acc)
		}
	} else {
		prev := alHead(acc)
		op1 := alHead(prev)
		__xar_case_k := op2
		switch __xar_case_k {
		case 0:
			return xaPeepO2EmitLbl(ins, acc, rem)
		case 1:
			if (nth(1, ins) == nth(2, ins)) {
				return acc
			} else if ((!(alTail(acc) == nil)) && (alHead(alHead(alTail(acc))) == 1)) {
				prev2 := alHead(alTail(acc))
				ra := nth(1, prev2)
				rb := nth(2, prev2)
				i1 := nth(1, ins)
				i2 := nth(2, ins)
				if ((((i1 == rb) && (i2 == ra)) || ((i1 == ra) && (i2 == rb))) &&
					(xaPeepOpModifiesRegP(prev, ra) == nil) &&
					(xaPeepOpModifiesRegP(prev, rb) == nil)) {
					return acc
				} else {
					return xaPeepO2EmitMov(prev, ins, acc, rem)
				}
			} else {
				return xaPeepO2EmitMov(prev, ins, acc, rem)
			}
		case 2:
			if (op1 == 1) {
				if ((nth(1, prev) == nth(1, ins)) && (nth(1, prev) == nth(2, ins))) {
					return xaPeepO2Emit([]any{2, nth(1, ins), nth(2, prev), nth(3, ins)}, alTail(acc), rem)
				} else {
					return xaPeepO2EmitCopy3(prev, ins, acc, rem)
				}
			} else if (op1 == 14) {
				return xaPeepO2FoldLea(prev, ins, 2, acc, rem)
			} else if ((op1 == 3) && (nth(1, prev) == 5) && (nth(2, ins) == 5) && (nth(2, prev) == nth(3, ins))) {
				return xaPeepO2FoldStoreload(nth(3, prev), nth(1, ins), acc, rem)
			} else if ((op1 == 2) &&
				(nth(1, prev) == nth(1, ins)) &&
				(nth(2, prev) == nth(2, ins)) &&
				(nth(3, prev) == nth(3, ins)) &&
				(!(nth(1, prev) == nth(2, prev)))) {
				return acc
			} else {
				ds := func() any { if ((op1 == 3) || (op1 == 142)) { return xaPeepO2DeadBeforeStore(prev, ins, acc, rem) }; return nil }()
				if (!(ds == nil)) {
					return ds
				} else if (nth(2, ins) == 5) {
					fw := xaPeepFwdStoreload2(ins, acc)
					if (fw == nil) {
						return alCons(ins, acc)
					} else {
						return fw
					}
				} else {
					return alCons(ins, acc)
				}
			}
		case 3:
			if ((op1 == 1) && (nth(3, ins) == nth(1, prev)) && (!(nth(1, prev) == nth(2, prev)))) {
				return alCons([]any{3, nth(1, ins), nth(2, ins), nth(2, prev)}, acc)
			} else if ((op1 == 2) &&
				(nth(2, prev) == 5) &&
				(nth(1, ins) == 5) &&
				(nth(1, prev) == nth(3, ins)) &&
				(nth(3, prev) == nth(2, ins)) &&
				(!(nth(1, prev) == 5))) {
				return acc
			} else if ((op1 == 3) && (nth(1, prev) == 5) && (nth(1, ins) == 5) && (nth(2, prev) == nth(2, ins))) {
				return xaPeepO2Emit(ins, alTail(acc), rem)
			} else {
				return alCons(ins, acc)
			}
		case 4:
			if (op1 == 14) {
				return xaPeepO2FoldLea(prev, ins, 4, acc, rem)
			} else if ((op1 == 4) && (nth(1, prev) == nth(1, ins))) {
				return xaPeepO2Emit(ins, alTail(acc), rem)
			} else if (op1 == 1) {
				if (nth(1, prev) == nth(1, ins)) {
					return xaPeepO2Emit(ins, alTail(acc), rem)
				} else {
					return xaPeepO2EmitCopy3(prev, ins, acc, rem)
				}
			} else if ((op1 == 2) && (nth(2, prev) == 5) && (nth(1, prev) == nth(1, ins))) {
				return xaPeepO2Emit(ins, alTail(acc), rem)
			} else if ((op1 == 3) || (op1 == 142)) {
				ds := xaPeepO2DeadBeforeStore(prev, ins, acc, rem)
				if (!(ds == nil)) {
					return ds
				} else {
					return xaPeepO2ZeroRi(ins, acc, rem)
				}
			} else {
				return xaPeepO2ZeroRi(ins, acc, rem)
			}
		case 11:
			if (alEqual(nth(2, ins), 0) && alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				return acc
			} else if ((op1 == 11) &&
				(nth(1, prev) == nth(1, ins)) &&
				alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				sum := (nth(2, prev) + nth(2, ins))
				if alEqual(sum, 0) {
					return alTail(acc)
				} else if alTruthy(xaI32Fits(sum)) {
					return xaPeepO2Emit([]any{11, nth(1, ins), sum}, alTail(acc), rem)
				} else {
					return alCons(ins, acc)
				}
			} else {
				return alCons(ins, acc)
			}
		case 12:
			if (alEqual(nth(2, ins), 0) && alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				return acc
			} else if ((op1 == 12) &&
				(nth(1, prev) == nth(1, ins)) &&
				alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				sum := (nth(2, prev) + nth(2, ins))
				if alEqual(sum, 0) {
					return alTail(acc)
				} else if alTruthy(xaI32Fits(sum)) {
					return xaPeepO2Emit([]any{12, nth(1, ins), sum}, alTail(acc), rem)
				} else {
					return alCons(ins, acc)
				}
			} else {
				return alCons(ins, acc)
			}
		case 14:
			if (op1 == 1) {
				if ((nth(1, prev) == nth(1, ins)) && (nth(1, prev) == nth(2, ins))) {
					return xaPeepO2Emit([]any{14, nth(1, ins), nth(2, prev), nth(3, ins)}, alTail(acc), rem)
				} else {
					return xaPeepO2EmitCopy3(prev, ins, acc, rem)
				}
			} else if (op1 == 14) {
				return xaPeepO2FoldLea(prev, ins, 14, acc, rem)
			} else if ((op1 == 3) || (op1 == 142)) {
				ds := xaPeepO2DeadBeforeStore(prev, ins, acc, rem)
				if (ds == nil) {
					return alCons(ins, acc)
				} else {
					return ds
				}
			} else {
				return alCons(ins, acc)
			}
		case 16:
			if (op1 == 1) {
				return xaPeepO2EmitCopy3(prev, ins, acc, rem)
			} else if ((op1 == 3) || (op1 == 142)) {
				ds := xaPeepO2DeadBeforeStore(prev, ins, acc, rem)
				if (ds == nil) {
					return alCons(ins, acc)
				} else {
					return ds
				}
			} else {
				return alCons(ins, acc)
			}
		case 19:
			if (op1 == 18) {
				return xaPeepO2FoldPp(nth(1, prev), nth(1, ins), alTail(acc), rem)
			} else {
				return alCons(ins, acc)
			}
		case 31:
			if ((op1 == 31) && (nth(1, prev) == nth(1, ins))) {
				k := (nth(2, prev) & nth(2, ins))
				return xaPeepO2Emit([]any{31, nth(1, ins), k}, alTail(acc), rem)
			} else {
				return alCons(ins, acc)
			}
		case 34:
			if alEqual(nth(2, ins), 0) {
				return acc
			} else if ((op1 == 34) &&
				(nth(1, prev) == nth(1, ins)) &&
				alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				k1 := nth(2, prev)
				k2 := nth(2, ins)
				sum := (k1 + k2)
				if ((k1 > 0) && (k1 < 64) && (k2 > 0) && (k2 < 64) && (sum < 64)) {
					return xaPeepO2Emit([]any{34, nth(1, ins), sum}, alTail(acc), rem)
				} else {
					return alCons(ins, acc)
				}
			} else {
				return alCons(ins, acc)
			}
		case 36:
			if alEqual(nth(2, ins), 0) {
				return acc
			} else if ((op1 == 36) &&
				(nth(1, prev) == nth(1, ins)) &&
				alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				k1 := nth(2, prev)
				k2 := nth(2, ins)
				sum := (k1 + k2)
				if ((k1 > 0) && (k1 < 64) && (k2 > 0) && (k2 < 64) && (sum < 64)) {
					return xaPeepO2Emit([]any{36, nth(1, ins), sum}, alTail(acc), rem)
				} else {
					return alCons(ins, acc)
				}
			} else {
				return alCons(ins, acc)
			}
		case 35:
			if alEqual(nth(2, ins), 0) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 32, 33:
			if (alEqual(nth(2, ins), 0) && alTruthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem)))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 79:
			if ((op1 == 79) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 80:
			if (((op1 == 79) && (nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
				((op1 == 80) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins)))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		case 94:
			if ((op1 == 94) &&
				(((nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
					((nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))))) {
				return acc
			} else {
				return alCons(ins, acc)
			}
		default:
			return alCons(ins, acc)
		}
	}
}

// Drop redundant jumps/conditional branches immediately preceding their target label (even across align16).
func xaPeepO2EmitLbl(ins any, acc any, rem any) any {
	lbl := nth(1, ins)
	prev := alHead(acc)
	if alTruthy(xaO2BranchToP(prev, lbl)) {
		return xaPeepO2Emit(ins, alTail(acc), rem)
	} else if ((alHead(prev) == 51) &&
		(!(alTail(acc) == nil)) &&
		alTruthy(xaO2BranchToP(alHead(alTail(acc)), lbl))) {
		return xaPeepO2Emit(ins, alCons(prev, alTail(alTail(acc))), rem)
	} else {
		return alCons(ins, acc)
	}
}

// Identify single-destination producer ops (mov/lea/mov-rrip) eligible for O2 3-instruction copy retargeting.
func xaPeepO2Copy3SrcP(op any) any {
	return ((op == 1) || (op == 2) || (op == 14) || (op == 4) || (op == 16))
}

// Retarget a producer instruction directly to the final destination register in O2 copy3 folding.
func xaPeepO2Copy3Rewrite(prev2 any, rc any) any {
	op2a := alHead(prev2)
	if ((op2a == 2) || (op2a == 14)) {
		return []any{op2a, rc, nth(2, prev2), nth(3, prev2)}
	} else {
		return []any{op2a, rc, nth(2, prev2)}
	}
}

// Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding.
func xaPeepO2AluRiP(op any) any {
	return ((op == 11) ||
		(op == 12) ||
		(op == 31) ||
		(op == 32) ||
		(op == 33) ||
		(op == 34) ||
		(op == 35) ||
		(op == 36))
}

// O2 3/4-instruction window collapsing `prod rB; mov rC, rB; kill rB` into `prod rC`, and collapsing
// `mov rA, rB; alu-ri rA, imm; mov rB, rA; kill rA` directly into `alu-ri rB, imm` (exact same EFLAGS).
func xaPeepO2EmitCopy3(prev any, ins any, acc any, rem any) any {
	if ((!(alTail(acc) == nil)) && (alHead(prev) == 1)) {
		prev2 := alHead(alTail(acc))
		op2a := alHead(prev2)
		if (alTruthy(xaPeepO2Copy3SrcP(op2a)) &&
			(nth(2, prev) == nth(1, prev2)) &&
			(!(nth(1, prev) == nth(2, prev))) &&
			alTruthy(xaO2OverwritesRegP(ins, nth(1, prev2)))) {
			rc := nth(1, prev)
			if ((op2a == 1) && (rc == nth(2, prev2))) {
				return xaPeepO2Emit(ins, alTail(alTail(acc)), rem)
			} else {
				return xaPeepO2Emit(ins, alCons(xaPeepO2Copy3Rewrite(prev2, rc), alTail(alTail(acc))), rem)
			}
		} else if (alTruthy(xaPeepO2AluRiP(op2a)) &&
			(nth(2, prev) == nth(1, prev2)) &&
			(!(nth(1, prev) == nth(2, prev))) &&
			(!(alTail(alTail(acc)) == nil)) &&
			alTruthy(xaO2OverwritesRegP(ins, nth(1, prev2)))) {
			prev3 := alHead(alTail(alTail(acc)))
			if ((alHead(prev3) == 1) && (nth(1, prev3) == nth(1, prev2)) && (nth(2, prev3) == nth(1, prev))) {
				return xaPeepO2Emit(
					ins,
					alCons([]any{op2a, nth(1, prev), nth(2, prev2)}, alTail(alTail(alTail(acc)))),
					rem,
				)
			} else {
				return alCons(ins, acc)
			}
		} else {
			return alCons(ins, acc)
		}
	} else {
		return alCons(ins, acc)
	}
}

// O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding.
func xaPeepO2FoldMovmov(prev any, ins any, acc any, rem any) any {
	p1 := nth(1, prev)
	p2 := nth(2, prev)
	i1 := nth(1, ins)
	i2 := nth(2, ins)
	if ((p1 == i2) && (p2 == i1)) {
		return acc
	} else if (p1 == i1) {
		if (p2 == i2) {
			return acc
		} else if (!(i2 == i1)) {
			return xaPeepO2Emit(ins, alTail(acc), rem)
		} else {
			return alCons(ins, acc)
		}
	} else {
		return xaPeepO2EmitCopy3(prev, ins, acc, rem)
	}
}

// Fold push src; pop dst into nothing or mov-rr dst, src during O2 peephole.
func xaPeepO2FoldPp(src any, dst any, acc any, rem any) any {
	if (src == dst) {
		return acc
	} else {
		return xaPeepO2Emit([]any{1, dst, src}, acc, rem)
	}
}

// Forward a stored rbp stack value directly into a subsequent reload during O2 peephole.
func xaPeepO2FoldStoreload(sreg any, dreg any, acc any, rem any) any {
	if (sreg == dreg) {
		return acc
	} else {
		return xaPeepO2Emit([]any{1, dreg, sreg}, acc, rem)
	}
}

// Canonicalize zero-offset (lea-rm dst src 0) into (mov-rr dst src) so O2 copy folds apply.
func xaPeepO2NormLea(ins any) any {
	if ((alHead(ins) == 14) && (nth(3, ins) == 0)) {
		return []any{1, nth(1, ins), nth(2, ins)}
	} else {
		return ins
	}
}

// Tail-recursively run one O2 pass combining dead-code elimination, jump threading, and peephole folding.
func xaPeepO2Loop(xs any, acc any, ftbl any, dead any, chg any) any {
	if (xs == nil) {
		return alCons(reverse(acc), chg)
	} else {
		orig := alHead(xs)
		r1 := alTail(xs)
		op0 := alHead(orig)
		if alTruthy(dead) {
			if (op0 == 0) {
				a1 := xaPeepO2Emit(orig, acc, r1)
				return xaPeepO2Loop(
					r1,
					a1,
					ftbl,
					nil,
					alOr(
						chg,
						func() any {
							return (!(pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
						},
					),
				)
			} else if ((op0 >= 46) && (op0 <= 51)) {
				return xaPeepO2Loop(r1, alCons(orig, acc), ftbl, true, chg)
			} else {
				return xaPeepO2Loop(r1, acc, ftbl, true, true)
			}
		} else {
			__xar_case_k := op0
			switch __xar_case_k {
			case 0, 2, 3, 4, 11, 12, 16, 19, 31, 32, 33, 79, 80:
				a1 := xaPeepO2Emit(orig, acc, r1)
				return xaPeepO2Loop(
					r1,
					a1,
					ftbl,
					nil,
					alOr(
						chg,
						func() any {
							return (!(pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
						},
					),
				)
			case 1:
				if (nth(1, orig) == nth(2, orig)) {
					return xaPeepO2Loop(r1, acc, ftbl, nil, true)
				} else {
					a1 := xaPeepO2Emit(orig, acc, r1)
					return xaPeepO2Loop(
						r1,
						a1,
						ftbl,
						nil,
						alOr(
							chg,
							func() any {
								return (!(pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
							},
						),
					)
				}
			case 14:
				i0 := func() any { if (nth(3, orig) == 0) { return []any{1, nth(1, orig), nth(2, orig)} }; return orig }()
				if ((alHead(i0) == 1) && (nth(1, i0) == nth(2, i0))) {
					return xaPeepO2Loop(r1, acc, ftbl, nil, true)
				} else {
					a1 := xaPeepO2Emit(i0, acc, r1)
					return xaPeepO2Loop(
						r1,
						a1,
						ftbl,
						nil,
						alOr(
							chg,
							func() any {
								return (!(alEq(i0, orig) && pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
							},
						),
					)
				}
			case 34, 36:
				if alEqual(nth(2, orig), 0) {
					return xaPeepO2Loop(r1, acc, ftbl, nil, true)
				} else {
					a1 := xaPeepO2Emit(orig, acc, r1)
					return xaPeepO2Loop(
						r1,
						a1,
						ftbl,
						nil,
						alOr(
							chg,
							func() any {
								return (!(pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
							},
						),
					)
				}
			case 35:
				if alEqual(nth(2, orig), 0) {
					return xaPeepO2Loop(r1, acc, ftbl, nil, true)
				} else {
					return xaPeepO2Loop(r1, alCons(orig, acc), ftbl, nil, chg)
				}
			case 94:
				if (nth(1, orig) == nth(2, orig)) {
					return xaPeepO2Loop(r1, acc, ftbl, nil, true)
				} else {
					a1 := xaPeepO2Emit(orig, acc, r1)
					return xaPeepO2Loop(
						r1,
						a1,
						ftbl,
						nil,
						alOr(
							chg,
							func() any {
								return (!(pairp(a1) && alEq(alHead(a1), orig) && alEq(alTail(a1), acc)))
							},
						),
					)
				}
			case 7, 8:
				ti := func() any { if (ftbl == nil) { return orig }; return xaO2ThreadInst(orig, ftbl) }()
				nchg := alOr(chg, func() any { return (!(alEq(ti, orig))) })
				return xaPeepO2Loop(r1, alCons(ti, acc), ftbl, true, nchg)
			case 5, 6:
				ti := func() any { if (ftbl == nil) { return orig }; return xaO2ThreadInst(orig, ftbl) }()
				nchg := alOr(chg, func() any { return (!(alEq(ti, orig))) })
				return xaPeepO2Loop(r1, alCons(ti, acc), ftbl, nil, nchg)
			case 21, 60:
				return xaPeepO2Loop(r1, alCons(orig, acc), ftbl, true, chg)
			default:
				return xaPeepO2Loop(r1, alCons(orig, acc), ftbl, nil, chg)
			}
		}
	}
}

// Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes.
func xaPeepO2PassChg(insts any) any {
	ftbl := xaO2BuildFwdLoop(insts, nil, 0)
	if alEq(ftbl, alSym("xa-need-norm")) {
		n := xaNormInstsLoop(insts, nil)
		ftbl2 := xaO2BuildFwdLoop(n, nil, 0)
		return xaPeepO2Loop(n, nil, ftbl2, nil, nil)
	} else {
		return xaPeepO2Loop(insts, nil, ftbl, nil, nil)
	}
}

// Build the jump-threading table and execute one full O2 optimization pass over an IR stream.
func xaPeepO2Pass(insts any) any {
	return alHead(xaPeepO2PassChg(insts))
}

// Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge.
func xaPeepholeO2(insts any) any {
	p1 := xaPeepO2PassChg(insts)
	if alTruthy(alTail(p1)) {
		return xaPeepO2Pass(alHead(p1))
	} else {
		return alHead(p1)
	}
}

// Bitmask with bits 0..k-1 set: the GC slots a running count of k scans.
func xaGcdLowmask(k any) any {
	if (k <= 0) {
		return 0
	} else {
		return alWrap((alWrap(alShl(1, k)) - 1))
	}
}

// Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty).
func xaGcdHibit(m any, i any) any {
	if (m == 0) {
		return i
	} else {
		return xaGcdHibit(alShr(m, 1), alWrap((i + 1)))
	}
}

// Memory operand of an IR instruction as (base disp width kind): kind 0 load, 1 validating 8-byte store,
// 2 other store, 3 read-modify-write, 4 lea, 5 indexed (disp/width unknown); nil when it has none.
func xaGcdMemop(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 2, 135, 143, 38:
		return []any{
			nth(2, ins),
			nth(3, ins),
			func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case 2:
					return 8
				case 135:
					return 4
				case 143:
					return 2
				default:
					return 1
				}
			}(),
			0,
		}
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
		return []any{
			nth(2, ins),
			nth(3, ins),
			func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case 106, 121, 127:
					return 32
				case 81, 97, 134, 171:
					return 16
				case 114, 126:
					return 4
				default:
					return 8
				}
			}(),
			0,
		}
	case 3:
		return []any{nth(1, ins), nth(2, ins), 8, 1}
	case 142:
		return []any{
			nth(1, ins),
			nth(2, ins),
			8,
			func() any { if (alEqual(nth(3, ins), 7) || ((nth(3, ins) & 7) == 0)) { return 1 }; return 2 }(),
		}
	case 39, 136, 144, 96, 98, 107, 115, 122, 128, 151:
		return []any{
			nth(1, ins),
			nth(2, ins),
			func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case 39:
					return 1
				case 144:
					return 2
				case 136, 115:
					return 4
				case 96:
					return 8
				case 98, 151:
					return 16
				default:
					return 32
				}
			}(),
			2,
		}
	case 72, 73, 74:
		return []any{nth(1, ins), nth(2, ins), 8, 3}
	case 14:
		return []any{nth(2, ins), nth(3, ins), 0, 4}
	case 40, 42, 44, 120, 148:
		return []any{nth(2, ins), nil, nil, 5}
	case 41, 43, 45:
		return []any{nth(1, ins), nil, nil, 5}
	default:
		return nil
	}
}

// Register operand positions (excluding memory bases) of a known IR opcode, or 'unk for an opcode the pass does not model.
func xaGcdRegpos(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 9, 20, 21, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 68, 75, 103, 104, 105, 142, 150:
		return nil
	case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 139, 163:
		return []any{1, 2}
	case 4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 15, 16, 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 70, 80, 84, 93, 132, 137, 138, 141:
		return []any{1}
	case 2, 14, 38, 135, 143:
		return []any{1}
	case 3, 39, 136, 144, 72, 73, 74:
		return []any{3}
	case 17, 71, 79, 92, 140:
		return []any{2}
	case 40, 42, 44, 120, 148:
		return []any{1, 3}
	case 41, 43, 45:
		return []any{2, 3}
	case 76, 145:
		return []any{2, 3}
	case 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 95, 96, 97, 98, 99, 100, 101, 102, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176:
		return nil
	default:
		return alSym("unk")
	}
}

// True when register r occupies one of the given operand positions of ins.
func xaGcdRegAtP(ins any, poss any, r any) any {
	if (poss == nil) {
		return nil
	} else if alEqual(nth(alHead(poss), ins), r) {
		return true
	} else {
		return xaGcdRegAtP(ins, alTail(poss), r)
	}
}

// Slot mask of the rbp-relative byte range [lo, lo+w) inside the GC area of an n-slot frame, or -1 when the range
// touches the count header or straddles the GC area boundary (0 when it lies wholly outside the area).
func xaGcdRangeMask(lo any, w any, n any) any {
	hi := alWrap((lo + alWrap((func() any { if (w < 1) { return 1 }; return w }() - 1))))
	gclo := alWrap((-8 - alWrap((8 * n))))
	if (lo >= 0) {
		return 0
	} else if (hi < gclo) {
		return 0
	} else if (hi >= -8) {
		return -1
	} else if (lo < gclo) {
		return -1
	} else {
		ihi := alShr(alWrap((-9 - lo)), 3)
		ilo := alShr(alWrap((-9 - hi)), 3)
		return (xaGcdLowmask(alWrap((ihi + 1))) & (xaGcdLowmask(ilo) ^ -1))
	}
}

// True when ins may sit between a slot-address lea and the call that consumes it: a simple move/lea/store that
// neither reads nor overwrites any pending staged-pointer register.
func xaGcdWindowOkP(ins any, regs any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 4, 15, 16, 70:
		return (!(alTruthy(xaSysMemq(nth(1, ins), regs))))
	case 1:
		return ((!(alTruthy(xaSysMemq(nth(1, ins), regs)))) && (!(alTruthy(xaSysMemq(nth(2, ins), regs)))))
	case 2, 14:
		return ((!(alTruthy(xaSysMemq(nth(1, ins), regs)))) && (!(alTruthy(xaSysMemq(nth(2, ins), regs)))))
	case 3:
		return ((!(alTruthy(xaSysMemq(nth(1, ins), regs)))) && (!(alTruthy(xaSysMemq(nth(3, ins), regs)))))
	case 142:
		return (!(alTruthy(xaSysMemq(nth(1, ins), regs))))
	default:
		return nil
	}
}

// Caller-saved registers that may carry a staged-argument slot pointer into the call that consumes it.
func xaGcdScratchRegP(r any) any {
	return xaSysMemq(r, []any{0, 1, 2, 6, 7, 8, 9, 10, 11})
}

// Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order).
func xaGcdJtables(ds any, cur any, acc any) any {
	if (ds == nil) {
		return acc
	} else if (alHead(alHead(ds)) == 0) {
		return xaGcdJtables(alTail(ds), nth(1, alHead(ds)), acc)
	} else if ((alHead(alHead(ds)) == 47) && (!(cur == nil))) {
		return xaGcdJtables(
			alTail(ds),
			cur,
			alPut(acc, cur, alCons(nth(1, alHead(ds)), func() any { if alHas(acc, cur) { return alGet(acc, cur) }; return nil }())),
		)
	} else {
		return xaGcdJtables(alTail(ds), nil, acc)
	}
}

// Data entries a function added to the module data accumulator: the prefix of CUR before OLD, in forward order.
func xaGcdNewData(cur any, old any, acc any) any {
	if ((cur == nil) || alEq(cur, old)) {
		return acc
	} else {
		return xaGcdNewData(alTail(cur), old, alCons(alHead(cur), acc))
	}
}

// Label pre-pass over the instruction chunks: (ids leas jmpr-p count), IDS numbering the function's labels 0, 1,
// ... in order (map label -> id), LEAS the labels materialized by lea-rip, JMPR-P whether it has an indirect jump,
// COUNT the number of label definitions (more than the size of IDS only if a label is defined twice).
func xaGcdLabelIds(xs any, chunks any, k any, ids any, leas any, jr any) any {
	if (xs == nil) {
		if (chunks == nil) {
			return []any{ids, leas, jr, k}
		} else {
			return xaGcdLabelIds(alHead(chunks), alTail(chunks), k, ids, leas, jr)
		}
	} else if alEq(alHead(alHead(xs)), 0) {
		return xaGcdLabelIds(
			alTail(xs),
			chunks,
			alWrap((k + 1)),
			alPut(ids, alHead(alTail(alHead(xs))), k),
			leas,
			jr,
		)
	} else if alEq(alHead(alHead(xs)), 15) {
		return xaGcdLabelIds(alTail(xs), chunks, k, ids, alCons(alHead(alTail(alTail(alHead(xs)))), leas), jr)
	} else if alEq(alHead(alHead(xs)), 60) {
		return xaGcdLabelIds(alTail(xs), chunks, k, ids, leas, true)
	} else {
		return xaGcdLabelIds(alTail(xs), chunks, k, ids, leas, jr)
	}
}

// Ids of the labels of a list that the function defines (address-taken code labels = possible landing pads).
func xaGcdLocalIds(ls any, ids any, acc any) any {
	if (ls == nil) {
		return acc
	} else if (alHas(ids, alHead(ls)) && (!(alTruthy(xaSysMemq(alGet(ids, alHead(ls)), acc))))) {
		return xaGcdLocalIds(alTail(ls), ids, alCons(alGet(ids, alHead(ls)), acc))
	} else {
		return xaGcdLocalIds(alTail(ls), ids, acc)
	}
}

// True when ins may disturb a jump-table dispatch register rb between its table load and the jmp-r: control flow,
// an opcode the pass does not model, or any use of rb as a register operand or memory base.
func xaGcdJtTouchP(ins any, rb any) any {
	op := alHead(ins)
	rp := xaGcdRegpos(op)
	mo := xaGcdMemop(ins)
	return alOr(
		xaSysMemq(op, []any{0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 59, 60}),
		func() any {
			return alOr(
				alEq(rp, alSym("unk")),
				func() any {
					return alOr(
						xaGcdRegAtP(ins, rp, rb),
						func() any {
							return ((!(mo == nil)) && alEqual(alHead(mo), rb))
						},
					)
				},
			)
		},
	)
}

// True when the instructions after a table load, up to K of them, reach the jmp-r JINS itself without disturbing rb.
func xaGcdJtGapOkP(xs any, jins any, rb any, k any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(xs), jins) {
		return true
	} else if ((k <= 0) || alTruthy(xaGcdJtTouchP(alHead(xs), rb))) {
		return nil
	} else {
		return xaGcdJtGapOkP(alTail(xs), jins, rb, alWrap((k - 1)))
	}
}

// True when TAIL (the instruction list from a lea-rip of a jump table) is exactly a dispatch through it ending at the
// jmp-r JINS: lea-rip rA, table; mov rB, [rA + idx*8]; up to two instructions that leave rB alone; jmp-r rB.
func xaGcdJtMatchP(tail any, jins any) any {
	lea := alHead(tail)
	ld := func() any { if pairp(alTail(tail)) { return alHead(alTail(tail)) }; return nil }()
	return alAnd(
		pairp(ld),
		func() any {
			return alAnd(
				alEq(alHead(lea), 15),
				func() any {
					return alAnd(
						alEq(alHead(ld), 44),
						func() any {
							return alAnd(
								alEqual(nth(2, ld), nth(1, lea)),
								func() any {
									return alAnd(
										alEqual(nth(1, ld), nth(1, jins)),
										func() any {
											return xaGcdJtGapOkP(alTail(alTail(tail)), jins, nth(1, jins), 2)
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

// Ids of a jump table's targets, or 'all when a target is not a label of this function.
func xaGcdTableIds(ls any, ids any, acc any) any {
	if (ls == nil) {
		return acc
	} else if alHas(ids, alHead(ls)) {
		return xaGcdTableIds(alTail(ls), ids, alCons(alGet(ids, alHead(ls)), acc))
	} else {
		return alSym("all")
	}
}

// Copy the forward state with field k replaced.
func xaGcdSt(st any, k any, v any) any {
	return alPut(st, k, v)
}

// Flush the pending GC slot effects as an event.
func xaGcdFlush(gen any, kill any, evs any) any {
	if ((gen == 0) && (kill == 0)) {
		return evs
	} else {
		return alCons([]any{0, gen, kill}, evs)
	}
}

// Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st).
func xaGcdFwdRbp(ins any, i any, mo any, gen any, kill any, st any) any {
	m := xaGcdRangeMask(nth(1, mo), nth(2, mo), alVecRef(st, 2))
	knd := nth(3, mo)
	pregs := alVecRef(st, 5)
	if alTruthy(alVecRef(st, 4)) {
		return alSym("bail")
	} else if (knd == 5) {
		return alSym("bail")
	} else if (m < 0) {
		return alSym("bail")
	} else if (m == 0) {
		return []any{gen, kill, st}
	} else if ((!(pregs == nil)) && (!(knd == 4))) {
		return alSym("bail")
	} else if (knd == 0) {
		return []any{(gen | (m & (kill ^ -1))), kill, st}
	} else if ((knd == 1) && ((nth(1, mo) & 7) == 0) && (m == (m & alWrap((0 - m))))) {
		return []any{gen, (kill | m), st}
	} else if ((knd == 4) &&
		alTruthy(xaGcdScratchRegP(nth(1, ins))) &&
		(!(alTruthy(xaSysMemq(nth(1, ins), pregs))))) {
		return []any{
			gen,
			kill,
			alPut(alPut(func() any { if (pregs == nil) { return alPut(st, 11, i) }; return st }(), 5, alCons(nth(1, ins), pregs)), 6, (alVecRef(st, 6) | xaGcdLowmask(xaGcdHibit(m, 0)))),
		}
	} else {
		return alSym("bail")
	}
}

// Effect of any other instruction (register operands, memory operands, lea-rip) or 'bail: (gen kill st).
func xaGcdFwdMem(ins any, i any, gen any, kill any, st any) any {
	rp := xaGcdRegpos(alHead(ins))
	pregs := alVecRef(st, 5)
	if alEq(rp, alSym("unk")) {
		return alSym("bail")
	} else if alTruthy(xaGcdRegAtP(ins, rp, 5)) {
		return alSym("bail")
	} else if ((!(pregs == nil)) && (!(alTruthy(xaGcdWindowOkP(ins, pregs))))) {
		return alSym("bail")
	} else if alEq(alHead(ins), 15) {
		return []any{gen, kill, alPut(st, 7, nth(2, ins))}
	} else {
		mo := xaGcdMemop(ins)
		if (mo == nil) {
			return []any{gen, kill, st}
		} else if alEq(alHead(mo), 4) {
			if ((nth(3, mo) == 4) && alTruthy(alVecRef(st, 4))) {
				return []any{gen, kill, st}
			} else {
				return alSym("bail")
			}
		} else if alEq(alHead(mo), 5) {
			return xaGcdFwdRbp(ins, i, mo, gen, kill, st)
		} else {
			return []any{gen, kill, st}
		}
	}
}

// Generic forward step through xa-gcd-fwd-mem.
func xaGcdFwdGen(xs any, i any, gen any, kill any, evs any, st any) any {
	r := xaGcdFwdMem(alHead(xs), i, gen, kill, st)
	if alEq(r, alSym("bail")) {
		return alSym("bail")
	} else if alEq(alHead(alHead(xs)), 15) {
		return xaGcdFwd(alTail(xs), alWrap((i + 1)), nth(0, r), nth(1, r), evs, alPut(nth(2, r), 8, xs))
	} else {
		return xaGcdFwd(alTail(xs), alWrap((i + 1)), nth(0, r), nth(1, r), evs, nth(2, r))
	}
}

// Close a block at an exit: flush, emit the exit event and leave frame-dead mode (no staged pointer may be pending).
func xaGcdFwdExit(xs any, i any, gen any, kill any, evs any, st any) any {
	if (!(alVecRef(st, 5) == nil)) {
		return alSym("bail")
	} else {
		return xaGcdFwd(
			alTail(xs),
			alWrap((i + 1)),
			0,
			0,
			alCons([]any{4}, xaGcdFlush(gen, kill, evs)),
			func() any { if alTruthy(alVecRef(st, 4)) { return alPut(st, 4, nil) }; return st }(),
		)
	}
}

// Forward validation pass over the instruction chunks: checks every rbp use, records GC slot effects, labels,
// branches, calls and exits as reversed events. Returns (events . instruction-count) or 'bail. Code after the
// epilogue's mov rsp, rbp may only pop rbp, use non-rbp operands and leave the function.
func xaGcdFwd(xs any, i any, gen any, kill any, evs any, st any) any {
	if (xs == nil) {
		more := alVecRef(st, 9)
		if (!(more == nil)) {
			return xaGcdFwd(alHead(more), i, gen, kill, evs, alPut(st, 9, alTail(more)))
		} else if ((!(alVecRef(st, 5) == nil)) || alTruthy(alVecRef(st, 4))) {
			return alSym("bail")
		} else {
			return alCons(xaGcdFlush(gen, kill, evs), i)
		}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 4, 61, 62, 63, 64, 65, 66, 57, 58, 67, 18, 20, 70, 137, 138:
			if (alEq(alHead(alTail(ins)), 5) || (!(alVecRef(st, 5) == nil))) {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 139, 163:
			if (alEq(alHead(alTail(ins)), 5) ||
				alEq(alHead(alTail(alTail(ins))), 5) ||
				(!(alVecRef(st, 5) == nil))) {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 2:
			b := alHead(alTail(alTail(ins)))
			if (alEq(b, 5) &&
				(alVecRef(st, 5) == nil) &&
				(!(alTruthy(alVecRef(st, 4)))) &&
				(!(alEq(alHead(alTail(ins)), 5)))) {
				m := xaGcdRangeMask(nth(3, ins), 8, alVecRef(st, 2))
				if (m == 0) {
					return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
				} else if (m > 0) {
					return xaGcdFwd(alTail(xs), alWrap((i + 1)), (gen | (m & (kill ^ -1))), kill, evs, st)
				} else {
					return alSym("bail")
				}
			} else if (alEq(b, 5) || alEq(b, 4) || alEq(alHead(alTail(ins)), 5) || (!(alVecRef(st, 5) == nil))) {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 3:
			b := alHead(alTail(ins))
			if (alEq(b, 5) &&
				(alVecRef(st, 5) == nil) &&
				(!(alTruthy(alVecRef(st, 4)))) &&
				(!(alEq(nth(3, ins), 5)))) {
				m := xaGcdRangeMask(nth(2, ins), 8, alVecRef(st, 2))
				if (m == 0) {
					return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
				} else if ((m > 0) && ((nth(2, ins) & 7) == 0)) {
					return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, (kill | m), evs, st)
				} else {
					return alSym("bail")
				}
			} else if (alEq(b, 5) || alEq(b, 4) || alEq(nth(3, ins), 5) || (!(alVecRef(st, 5) == nil))) {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 0:
			if (alTruthy(alVecRef(st, 4)) || (!(alVecRef(st, 5) == nil))) {
				return alSym("bail")
			} else {
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{1, alGet(alVecRef(st, 0), alHead(alTail(ins))), i}, xaGcdFlush(gen, kill, evs)),
					st,
				)
			}
		case 5, 6:
			id := alGet(alVecRef(st, 0), nth(2, ins))
			if (alTruthy(alVecRef(st, 4)) || (!(alVecRef(st, 5) == nil))) {
				return alSym("bail")
			} else if (!(id == nil)) {
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{2, id, i}, xaGcdFlush(gen, kill, evs)),
					st,
				)
			} else if alTruthy(alVecRef(st, 1)) {
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{7, i, 0}, xaGcdFlush(gen, kill, evs)),
					st,
				)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 7, 8:
			id := alGet(alVecRef(st, 0), alHead(alTail(ins)))
			if (!(alVecRef(st, 5) == nil)) {
				return alSym("bail")
			} else if (!(id == nil)) {
				if alTruthy(alVecRef(st, 4)) {
					return alSym("bail")
				} else {
					return xaGcdFwd(
						alTail(xs),
						alWrap((i + 1)),
						0,
						0,
						alCons([]any{3, id, i}, xaGcdFlush(gen, kill, evs)),
						st,
					)
				}
			} else if (alTruthy(alVecRef(st, 1)) && (!(alTruthy(alVecRef(st, 4))))) {
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{4}, alCons([]any{7, i, 1}, xaGcdFlush(gen, kill, evs))),
					st,
				)
			} else {
				return xaGcdFwdExit(xs, i, gen, kill, evs, st)
			}
		case 60:
			if ((!(alVecRef(st, 5) == nil)) || alEq(alHead(alTail(ins)), 5)) {
				return alSym("bail")
			} else if alTruthy(alVecRef(st, 4)) {
				return xaGcdFwdExit(xs, i, gen, kill, evs, st)
			} else {
				tl := alVecRef(st, 7)
				jt := alVecRef(st, 10)
				tids := func() any {
					if ((!(tl == nil)) &&
						pairp(alVecRef(st, 8)) &&
						alHas(jt, tl) &&
						alTruthy(xaGcdJtMatchP(alVecRef(st, 8), ins))) {
						return xaGcdTableIds(alGet(jt, tl), alVecRef(st, 0), nil)
					} else {
						return alSym("all")
					}
				}()
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{5, tids, i}, xaGcdFlush(gen, kill, evs)),
					st,
				)
			}
		case 9, 59:
			if alTruthy(alVecRef(st, 4)) {
				return alSym("bail")
			} else if (alEq(op, 59) && alEq(alHead(alTail(ins)), 5)) {
				return alSym("bail")
			} else {
				sp := func() any { if (alEq(op, 9) && alHas(alVecRef(st, 3), alHead(alTail(ins)))) { return 2 }; return 1 }()
				return xaGcdFwd(
					alTail(xs),
					alWrap((i + 1)),
					0,
					0,
					alCons([]any{
						6,
						i,
						alVecRef(st, 6),
						sp,
						func() any { if (alVecRef(st, 5) == nil) { return i }; return alVecRef(st, 11) }(),
					}, xaGcdFlush(gen, kill, evs)),
					func() any { if (alVecRef(st, 5) == nil) { return st }; return alPut(alPut(st, 5, nil), 6, 0) }(),
				)
			}
		case 21:
			if alTruthy(alVecRef(st, 4)) {
				return xaGcdFwdExit(xs, i, gen, kill, evs, st)
			} else {
				return alSym("bail")
			}
		case 46, 47, 48, 49:
			if alTruthy(alVecRef(st, 4)) {
				return alSym("bail")
			} else {
				return xaGcdFwdExit(xs, i, gen, kill, evs, st)
			}
		case 1:
			if (alEq(alHead(alTail(ins)), 4) && alEq(alHead(alTail(alTail(ins))), 5)) {
				if (alTruthy(alVecRef(st, 4)) || (!(alVecRef(st, 5) == nil))) {
					return alSym("bail")
				} else {
					return xaGcdFwd(
						alTail(xs),
						alWrap((i + 1)),
						0,
						0,
						alCons([]any{4}, xaGcdFlush(gen, kill, evs)),
						alPut(st, 4, true),
					)
				}
			} else if (alEq(alHead(alTail(ins)), 5) ||
				alEq(alHead(alTail(alTail(ins))), 5) ||
				(!(alVecRef(st, 5) == nil))) {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			} else {
				return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
			}
		case 19:
			if alEq(alHead(alTail(ins)), 5) {
				if alTruthy(alVecRef(st, 4)) {
					return xaGcdFwd(alTail(xs), alWrap((i + 1)), gen, kill, evs, st)
				} else {
					return alSym("bail")
				}
			} else {
				return xaGcdFwdGen(xs, i, gen, kill, evs, st)
			}
		default:
			return xaGcdFwdGen(xs, i, gen, kill, evs, st)
		}
	}
}

// Live-in of label id t while walking backward: this pass's value when the label was already visited and is
// near (CUR lists the visited labels k, k+1, ... in order), else -1 - (the previous pass's value), flagging staleness.
func xaGcdLv(t1 any, k any, cur any, old any) any {
	d := alWrap((t1 - k))
	if ((d >= 0) && (d < 48)) {
		return nth(d, cur)
	} else {
		return alWrap((-1 - alVecRef(old, t1)))
	}
}

// Union of the live-ins of a list of label ids as (mask . stale-p).
func xaGcdLvUnion(ts any, k any, cur any, old any, acc any, stale any) any {
	if (ts == nil) {
		return alCons(acc, stale)
	} else {
		v := xaGcdLv(alHead(ts), k, cur, old)
		if (v < 0) {
			return xaGcdLvUnion(alTail(ts), k, cur, old, (acc | alWrap((-1 - v))), true)
		} else {
			return xaGcdLvUnion(alTail(ts), k, cur, old, (acc | v), stale)
		}
	}
}

// List of label ids 0..n-1.
func xaGcdIota(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaGcdIota(alWrap((n - 1)), alCons(alWrap((n - 1)), acc))
	}
}

// Backward state vector: 0 old (previous pass values), 1 handler ids, 2 n labels, 3 changed-p, 4 stale-p.
// One backward liveness pass over the reversed events. LIVE is the GC slot set live at the current point, K the id
// of the nearest following label (its block region), CUR this pass's label values. Records every GC safepoint as
// (vec idx live-after region ins) in program order, INS the index its count store goes before. Returns (vec cur entry-live records changed-p stale-p).
func xaGcdBwd(evs any, live any, k any, cur any, recs any, bs any) any {
	if (evs == nil) {
		return []any{cur, live, recs, alVecRef(bs, 3), alVecRef(bs, 4)}
	} else {
		e := alHead(evs)
		tag := alVecRef(e, 0)
		__xar_case_k := tag
		switch __xar_case_k {
		case 0:
			return xaGcdBwd(alTail(evs), (alVecRef(e, 1) | (live & (alVecRef(e, 2) ^ -1))), k, cur, recs, bs)
		case 1:
			id := alVecRef(e, 1)
			return xaGcdBwd(
				alTail(evs),
				live,
				id,
				alCons(live, cur),
				recs,
				func() any { if (alTruthy(alVecRef(bs, 3)) || (live == alVecRef(alVecRef(bs, 0), id))) { return bs }; return alPut(bs, 3, true) }(),
			)
		case 2, 3:
			v := xaGcdLv(alVecRef(e, 1), k, cur, alVecRef(bs, 0))
			return xaGcdBwd(
				alTail(evs),
				(func() any { if (tag == 2) { return live }; return 0 }() | func() any { if (v < 0) { return alWrap((-1 - v)) }; return v }()),
				k,
				cur,
				recs,
				func() any { if ((v < 0) && (!(alTruthy(alVecRef(bs, 4))))) { return alPut(bs, 4, true) }; return bs }(),
			)
		case 4:
			return xaGcdBwd(alTail(evs), 0, k, cur, recs, bs)
		case 5:
			u := xaGcdLvUnion(
				func() any { if alEq(alVecRef(e, 1), alSym("all")) { return xaGcdIota(alVecRef(bs, 2), nil) }; return alVecRef(e, 1) }(),
				k,
				cur,
				alVecRef(bs, 0),
				0,
				nil,
			)
			return xaGcdBwd(
				alTail(evs),
				alHead(u),
				k,
				cur,
				recs,
				func() any { if (alTruthy(alTail(u)) && (!(alTruthy(alVecRef(bs, 4))))) { return alPut(bs, 4, true) }; return bs }(),
			)
		case 6:
			hu := func() any { if (alVecRef(bs, 1) == nil) { return alCons(0, nil) }; return xaGcdLvUnion(alVecRef(bs, 1), k, cur, alVecRef(bs, 0), 0, nil) }()
			la := ((live | alVecRef(e, 2)) | alHead(hu))
			bs1 := func() any { if (alTruthy(alTail(hu)) && (!(alTruthy(alVecRef(bs, 4))))) { return alPut(bs, 4, true) }; return bs }()
			return xaGcdBwd(
				alTail(evs),
				la,
				k,
				cur,
				func() any { if alEq(alVecRef(e, 3), 1) { return alCons([]any{alVecRef(e, 1), la, k, alVecRef(e, 4)}, recs) }; return recs }(),
				bs1,
			)
		case 7:
			hu := xaGcdLvUnion(alVecRef(bs, 1), k, cur, alVecRef(bs, 0), 0, nil)
			la := (func() any { if alEq(alVecRef(e, 2), 0) { return live }; return 0 }() | alHead(hu))
			bs1 := func() any { if (alTruthy(alTail(hu)) && (!(alTruthy(alVecRef(bs, 4))))) { return alPut(bs, 4, true) }; return bs }()
			return xaGcdBwd(
				alTail(evs),
				la,
				k,
				cur,
				alCons([]any{alVecRef(e, 1), la, k, alVecRef(e, 1)}, recs),
				bs1,
			)
		default:
			return xaGcdBwd(alTail(evs), live, k, cur, recs, bs)
		}
	}
}

// Iterate backward passes to a fixed point; returns (entry-live . records) or nil after 40 passes.
func xaGcdSolve(evs any, nl any, hids any, old any, n any) any {
	if (n > 40) {
		return nil
	} else {
		r := xaGcdBwd(evs, 0, nl, nil, nil, []any{old, hids, nl, nil, nil})
		if (alTruthy(alVecRef(r, 3)) && alTruthy(alVecRef(r, 4))) {
			return xaGcdSolve(evs, nl, hids, alApply(vec, alVecRef(r, 0)), alWrap((n + 1)))
		} else {
			return alCons(alVecRef(r, 1), alVecRef(r, 2))
		}
	}
}

// List of k zeros.
func xaGcdZeros(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaGcdZeros(alWrap((k - 1)), alCons(0, acc))
	}
}

// Decide the count stores over the GC safepoint records in program order. BASE here is the count floor F: the
// count in [rbp-8] never drops below it and slots below it stay valid (filled by the prologue, always scanned). The
// count known to be in [rbp-8] is F at every block region start (label) and the stored need after each store; a
// safepoint whose live slots reach past it stores its need (F or one past its highest live slot) after nil-filling
// every dead slot between F and the need. Returns the plan ((idx fills count) ...) in ascending instruction order.
func xaGcdDecide(recs any, l any, rg any, base any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		rc := alHead(recs)
		l1 := func() any { if alEq(alVecRef(rc, 2), rg) { return l }; return base }()
		le := alVecRef(rc, 1)
		h := xaGcdHibit(le, 0)
		nd := func() any { if (h > base) { return h }; return base }()
		if (l1 >= nd) {
			return xaGcdDecide(alTail(recs), l1, alVecRef(rc, 2), base, acc)
		} else {
			return xaGcdDecide(
				alTail(recs),
				nd,
				alVecRef(rc, 2),
				base,
				alCons([]any{alVecRef(rc, 3), (xaGcdLowmask(nd) & ((le | xaGcdLowmask(base)) ^ -1)), nd}, acc),
			)
		}
	}
}

// Prepend nil stores for every slot in mask m (slot i lives at [rbp-16-8i]) onto a reversed accumulator.
func xaGcdEmitFills(m any, i any, acc any) any {
	if (m == 0) {
		return acc
	} else if ((m & 1) == 1) {
		return xaGcdEmitFills(
			alShr(m, 1),
			alWrap((i + 1)),
			alCons([]any{142, 5, alWrap((-16 - alWrap((8 * i)))), 7}, acc),
		)
	} else {
		return xaGcdEmitFills(alShr(m, 1), alWrap((i + 1)), acc)
	}
}

// Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first).
func xaGcdLabelPos(evs any, acc any) any {
	if (evs == nil) {
		return acc
	} else if alEq(alVecRef(alHead(evs), 0), 1) {
		return xaGcdLabelPos(alTail(evs), alCons(alVecRef(alHead(evs), 2), acc))
	} else {
		return xaGcdLabelPos(alTail(evs), acc)
	}
}

// Smallest index among label ids TS whose position is at or before instruction i, or -1.
func xaGcdMinBack(ts any, pos any, i any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		q := alVecRef(pos, alHead(ts))
		return xaGcdMinBack(
			alTail(ts),
			pos,
			i,
			func() any { if ((q <= i) && ((acc < 0) || (q < acc))) { return q }; return acc }(),
		)
	}
}

// Back-edge intervals (start . end) of the event CFG: a local jump, jump-table jump (any label for 'all) or, with
// landing pads HIDS, a safepoint that may reach a label at or before it closes a possible cycle [start, end].
func xaGcdBackEdges(evs any, pos any, hids any, all any, acc any) any {
	if (evs == nil) {
		return acc
	} else {
		e := alHead(evs)
		tag := alVecRef(e, 0)
		b := func() any {
			__xar_case_k := tag
			switch __xar_case_k {
			case 2, 3:
				if (alVecRef(pos, alVecRef(e, 1)) <= alVecRef(e, 2)) {
					return alVecRef(pos, alVecRef(e, 1))
				} else {
					return -1
				}
			case 5:
				return xaGcdMinBack(
					func() any { if alEq(alVecRef(e, 1), alSym("all")) { return all }; return alVecRef(e, 1) }(),
					pos,
					alVecRef(e, 2),
					-1,
				)
			case 6, 7:
				if (hids == nil) {
					return -1
				} else {
					return xaGcdMinBack(hids, pos, alVecRef(e, 1), -1)
				}
			default:
				return -1
			}
		}()
		return xaGcdBackEdges(
			alTail(evs),
			pos,
			hids,
			all,
			func() any { if (b < 0) { return acc }; return alCons(alCons(b, func() any { if (tag >= 6) { return alVecRef(e, 1) }; return alVecRef(e, 2) }()), acc) }(),
		)
	}
}

// True when position q starts a back-edge interval closed from hot code (before COLD): a loop head label. Jumps
// from the out-of-line slow paths back into the body are returns from rare paths, not loops.
func xaGcdLoopHeadP(q any, ivs any, cold any) any {
	if (ivs == nil) {
		return nil
	} else if ((alHead(alHead(ivs)) == q) && (alTail(alHead(ivs)) < cold)) {
		return true
	} else {
		return xaGcdLoopHeadP(q, alTail(ivs), cold)
	}
}

// Largest count needed by a hot GC safepoint record (before instruction COLD) in a loop head's block region (the
// label opening its region is a back-edge target, so it runs on every iteration that passes the head), at least M.
// Those needs become the count floor set once by the prologue instead of count stores repeated per iteration;
// safepoints elsewhere in a loop (one arm of a dispatch, slow paths) keep count stores on their own paths.
func xaGcdLoopFloor(recs any, cold any, ivs any, pos any, m any) any {
	if (recs == nil) {
		return m
	} else {
		rc := alHead(recs)
		h := xaGcdHibit(alVecRef(rc, 1), 0)
		k := alVecRef(rc, 2)
		return xaGcdLoopFloor(
			alTail(recs),
			cold,
			ivs,
			pos,
			func() any {
				if ((h > m) &&
					(alVecRef(rc, 0) < cold) &&
					(k > 0) &&
					alTruthy(xaGcdLoopHeadP(alVecRef(pos, alWrap((k - 1))), ivs, cold))) {
					return h
				} else {
					return m
				}
			}(),
		)
	}
}

// True when some GC safepoint record needs more than M slots.
func xaGcdNeedsAboveP(recs any, m any) any {
	if (recs == nil) {
		return nil
	} else if (xaGcdHibit(alVecRef(alHead(recs), 1), 0) > m) {
		return true
	} else {
		return xaGcdNeedsAboveP(alTail(recs), m)
	}
}

// Push the instruction chunks onto the reversed accumulator ACC (the caller's code buffer), each planned
// safepoint preceded by its nil fills and its count store.
func xaGcdRewrite(xs any, chunks any, i any, plan any, acc any) any {
	if (xs == nil) {
		if (chunks == nil) {
			return acc
		} else {
			return xaGcdRewrite(alHead(chunks), alTail(chunks), i, plan, acc)
		}
	} else if (plan == nil) {
		return xaGcdRewrite(nil, chunks, i, plan, xaRevPrepend(xs, acc))
	} else if (i == alHead(alHead(plan))) {
		p := alHead(plan)
		return xaGcdRewrite(
			alTail(xs),
			chunks,
			alWrap((i + 1)),
			alTail(plan),
			alCons(alHead(xs), alCons([]any{142, 5, -8, nth(2, p)}, xaGcdEmitFills(nth(1, p), 0, acc))),
		)
	} else {
		return xaGcdRewrite(alTail(xs), chunks, alWrap((i + 1)), plan, alCons(alHead(xs), acc))
	}
}

// Push instruction chunks unchanged onto a reversed accumulator.
func xaGcdPushChunks(chunks any, acc any) any {
	if (chunks == nil) {
		return acc
	} else {
		return xaGcdPushChunks(alTail(chunks), xaRevPrepend(alHead(chunks), acc))
	}
}

// Entry point. CHUNKS: a counted function's instructions after its prologue, as a list of forward instruction lists
// (numeric opcodes; anything else makes the pass decline); NS: its GC slot count (slot i at [rbp-16-8i]); BASE:
// slots 0..BASE-1 the prologue always fills (saved callee roots); DNEW/DOLD: the module data accumulator after and
// before the function was compiled (its jump tables are the data entries in between, read only when it has an
// indirect jump); NOGC: call targets that can neither collect nor unwind (map label -> t, nil = none); COLD: index of the first
// instruction of the out-of-line cold code (slow paths), or a huge number. Returns (initmask plan count) for
// xa-gcd-rewrite, or nil when the pass does not apply (keep the full nil-filling prologue). COUNT, the count the
// prologue pushes, is the floor F: the largest need of the hot-code safepoints that may repeat inside a loop (BASE
// when none). INITMASK = every non-base slot below F plus the slots read before written; PLAN = the count stores
// raising the count above F where needed. nil when F = NS (that is the full prologue). In a function that
// materializes the address of one of its own labels (a catch landing pad), every call and external jump may also
// enter every such label.
func xaGcdRun(chunks any, ns any, base any, dnew any, dold any, nogc any, cold any) any {
	if ((ns <= base) || (ns > 50) || (chunks == nil)) {
		return nil
	} else {
		lp := xaGcdLabelIds(alHead(chunks), alTail(chunks), 0, map[any]any{}, nil, nil)
		ids := alHead(lp)
		hids := xaGcdLocalIds(nth(1, lp), ids, nil)
		jt := func() any { if alTruthy(nth(2, lp)) { return xaGcdJtables(xaGcdNewData(dnew, dold, nil), nil, map[any]any{}) }; return map[any]any{} }()
		st0 := []any{
			ids,
			(!(hids == nil)),
			ns,
			func() any { if (nogc == nil) { return map[any]any{} }; return nogc }(),
			nil,
			nil,
			0,
			nil,
			nil,
			alTail(chunks),
			jt,
			0,
		}
		fw := xaGcdFwd(alHead(chunks), 0, 0, 0, nil, st0)
		if (alEq(fw, alSym("bail")) || (!(nth(3, lp) == alLen(ids)))) {
			return nil
		} else {
			nl := alLen(ids)
			sol := xaGcdSolve(alHead(fw), nl, hids, alApply(vec, xaGcdZeros(nl, nil)), 0)
			fl := func() any {
				if (sol == nil) {
					return ns
				} else if (!(alTruthy(xaGcdNeedsAboveP(alTail(sol), base)))) {
					return base
				} else {
					pos := alApply(vec, xaGcdLabelPos(alHead(fw), nil))
					return xaGcdLoopFloor(
						alTail(sol),
						cold,
						xaGcdBackEdges(alHead(fw), pos, hids, xaGcdIota(nl, nil), nil),
						pos,
						base,
					)
				}
			}()
			if (fl >= ns) {
				return nil
			} else {
				return []any{
					((xaGcdLowmask(fl) | alHead(sol)) & (xaGcdLowmask(base) ^ -1)),
					xaGcdDecide(alTail(sol), fl, -1, fl, nil),
					fl,
				}
			}
		}
	}
}

// Format a [base +/- disp] memory operand in Intel-syntax GAS assembly.
func xaGasMem(base int64, disp int64) string {
	bn := xaRegName(base)
	if alEqual(disp, 0) {
		return xaCat3("[", bn, "]")
	} else if (disp > 0) {
		return xaCat5("[", bn, " + ", alStr(disp), "]")
	} else {
		negd := (0 - disp)
		return xaCat5("[", bn, " - ", alStr(negd), "]")
	}
}

// Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly.
func xaGasIdxmemDisp(base int64, idx int64, scale int64, disp int64) string {
	bn := xaRegName(base)
	iname := xaRegName(idx)
	idxpart := func() any { if alEqual(scale, 1) { return iname }; return alCat(iname, alCat("*", alStr(scale))) }()
	dpart := func() any {
		if alEqual(disp, 0) {
			return ""
		} else if (disp > 0) {
			return alCat(" + ", alStr(disp))
		} else {
			return alCat(" - ", alStr((0 - disp)))
		}
	}()
	return alCat("[", alCat(bn, alCat(" + ", alCat(idxpart, alCat(dpart, "]")))))
}

// Format a zero-displacement scaled SIB [base + idx*scale] operand in Intel-syntax GAS assembly.
func xaGasIdxmem(base int64, idx int64, scale int64) string {
	return xaGasIdxmemDisp(base, idx, scale, 0)
}

// Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives.
func xaGasBytesLoop(s string, idx int64, lim int64, acc XaIrStrList) string {
	if (idx >= lim) {
		return xaJoinRev(acc)
	} else {
		cc := alAt(s, idx)
		piece := alStr(cc)
		if (acc == nil) {
			return xaGasBytesLoop(s, alWrap((idx + 1)), lim, []any{piece})
		} else {
			return xaGasBytesLoop(s, alWrap((idx + 1)), lim, alCons(piece, alCons(", ", acc)))
		}
	}
}

// Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings.
func xaGasAluOp(op int64) string {
	__xar_case_k := op
	switch __xar_case_k {
	case 23, 11:
		return "add"
	case 24, 12:
		return "sub"
	case 26, 31:
		return "and"
	case 25, 32:
		return "or"
	case 27, 33:
		return "xor"
	case 29:
		return "adc"
	case 30:
		return "sbb"
	case 22, 10:
		return "cmp"
	case 28, 13:
		return "test"
	case 34:
		return "shl"
	case 35:
		return "shr"
	case 36:
		return "sar"
	default:
		return "imul"
	}
}

// Render a raw byte string as a GAS .byte directive line (or empty string if length 0).
func xaGasAscii(s string) string {
	if (alLen(s) == 0) {
		return ""
	} else {
		body := xaGasBytesLoop(s, 0, alLen(s), nil)
		return xaCat3("  .byte ", body, "\n")
	}
}

// Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'.
func xaGasLbl(lbl any) any {
	if numberp(lbl) {
		return alCat(".L", alStr(lbl))
	} else {
		return lbl
	}
}

// Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line.
func xaGasInst(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0:
		return alCat(xaGasLbl(nth(1, ins)), ":\n")
	case 1:
		return xaCat5("  mov ", xaRegName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 2:
		return xaGasRm("  mov ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 3:
		return xaGasMr("  mov qword ptr ", nth(1, ins), nth(2, ins), xaRegName(nth(3, ins)))
	case 4:
		return xaCat5("  mov ", xaRegName(nth(1, ins)), ", ", alStr(nth(2, ins)), "\n")
	case 5, 6:
		return xaCat5("  j", nth(1, ins), " ", xaGasLbl(nth(2, ins)), "\n")
	case 7, 8:
		return xaCat3("  jmp ", xaGasLbl(nth(1, ins)), "\n")
	case 9:
		return xaCat3("  call ", xaGasLbl(nth(1, ins)), "\n")
	case 10, 11, 12, 13, 31, 32, 33, 34, 35, 36:
		return xaGasAluLine(alCat("  ", xaGasAluOp(op)), xaRegName(nth(1, ins)), alStr(nth(2, ins)))
	case 14:
		return xaGasLearm(nth(1, ins), nth(2, ins), nth(3, ins))
	case 15:
		return xaCat5("  lea ", xaRegName(nth(1, ins)), ", [rip + ", xaGasLbl(nth(2, ins)), "]\n")
	case 16:
		return xaCat5("  mov ", xaRegName(nth(1, ins)), ", qword ptr [rip + ", xaGasLbl(nth(2, ins)), "]\n")
	case 17:
		return xaCat5("  mov qword ptr [rip + ", xaGasLbl(nth(1, ins)), "], ", xaRegName(nth(2, ins)), "\n")
	case 18:
		return xaCat3("  push ", xaRegName(nth(1, ins)), "\n")
	case 19:
		return xaCat3("  pop ", xaRegName(nth(1, ins)), "\n")
	case 20:
		return xaCat3("  push ", alStr(nth(1, ins)), "\n")
	case 21:
		return "  ret\n"
	case 38:
		return xaGasMovzxrm(nth(1, ins), nth(2, ins), nth(3, ins))
	case 39:
		return xaGasMr("  mov byte ptr ", nth(1, ins), nth(2, ins), xaReg8Name(nth(3, ins)))
	case 40:
		return xaGasRxDisp(
			"  movzx ",
			xaRegName(nth(1, ins)),
			", byte ptr ",
			nth(2, ins),
			nth(3, ins),
			1,
			xaIdxDisp(ins),
		)
	case 41:
		return xaGasXrDisp(
			"  mov byte ptr ",
			nth(1, ins),
			nth(2, ins),
			1,
			xaIdxDisp(ins),
			xaReg8Name(nth(3, ins)),
		)
	case 42:
		return xaGasRxDisp(
			"  mov ",
			xaReg32Name(nth(1, ins)),
			", dword ptr ",
			nth(2, ins),
			nth(3, ins),
			4,
			xaIdxDisp(ins),
		)
	case 43:
		return xaGasXrDisp(
			"  mov dword ptr ",
			nth(1, ins),
			nth(2, ins),
			4,
			xaIdxDisp(ins),
			xaReg32Name(nth(3, ins)),
		)
	case 44:
		return xaGasRxDisp(
			"  mov ",
			xaRegName(nth(1, ins)),
			", qword ptr ",
			nth(2, ins),
			nth(3, ins),
			8,
			xaIdxDisp(ins),
		)
	case 45:
		return xaGasXrDisp(
			"  mov qword ptr ",
			nth(1, ins),
			nth(2, ins),
			8,
			xaIdxDisp(ins),
			xaRegName(nth(3, ins)),
		)
	case 46:
		return xaCat3("  .quad ", alStr(nth(1, ins)), "\n")
	case 47:
		return xaCat3("  .quad ", xaGasLbl(nth(1, ins)), "\n")
	case 48:
		return xaGasAscii(nth(1, ins))
	case 49:
		return xaCat3("  .zero ", alStr(nth(1, ins)), "\n")
	case 50:
		return "  .p2align 3\n"
	case 51:
		return "  .p2align 4\n"
	case 52:
		return "  cqo\n"
	case 53:
		return "  syscall\n"
	case 54:
		return "  rep movsb\n"
	case 55:
		return "  rep movsq\n"
	case 56:
		return xaCat5("  mov ", xaReg32Name(nth(1, ins)), ", ", xaReg32Name(nth(2, ins)), "\n")
	case 135:
		return xaCat5(
			"  mov ",
			xaReg32Name(nth(1, ins)),
			", dword ptr ",
			xaGasMem(nth(2, ins), nth(3, ins)),
			"\n",
		)
	case 136:
		return xaCat5(
			"  mov dword ptr ",
			xaGasMem(nth(1, ins), nth(2, ins)),
			", ",
			xaReg32Name(nth(3, ins)),
			"\n",
		)
	case 137:
		return xaCat5("  ror ", xaReg32Name(nth(1, ins)), ", ", alStr(nth(2, ins)), "\n")
	case 138:
		return xaCat3("  bswap ", xaReg32Name(nth(1, ins)), "\n")
	case 57:
		return xaCat3("  shl ", xaRegName(nth(1, ins)), ", cl\n")
	case 58:
		return xaCat3("  shr ", xaRegName(nth(1, ins)), ", cl\n")
	case 59:
		return xaCat3("  call ", xaRegName(nth(1, ins)), "\n")
	case 60:
		return xaCat3("  jmp ", xaRegName(nth(1, ins)), "\n")
	case 61:
		return xaCat3("  neg ", xaRegName(nth(1, ins)), "\n")
	case 62:
		return xaCat3("  not ", xaRegName(nth(1, ins)), "\n")
	case 63:
		return xaCat3("  mul ", xaRegName(nth(1, ins)), "\n")
	case 64:
		return xaCat3("  imul ", xaRegName(nth(1, ins)), "\n")
	case 65:
		return xaCat3("  div ", xaRegName(nth(1, ins)), "\n")
	case 66:
		return xaCat3("  idiv ", xaRegName(nth(1, ins)), "\n")
	case 67:
		return xaCat3("  sar ", xaRegName(nth(1, ins)), ", cl\n")
	case 68:
		return "  rdtsc\n"
	case 69:
		return xaCat5("  popcnt ", xaRegName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 70:
		return xaCat5("  mov ", xaRegName(nth(1, ins)), ", qword ptr gs:[", alStr(nth(2, ins)), "]\n")
	case 71:
		return xaCat5("  mov qword ptr gs:[", alStr(nth(1, ins)), "], ", xaRegName(nth(2, ins)), "\n")
	case 72:
		return xaGasMr("  lock xadd qword ptr ", nth(1, ins), nth(2, ins), xaRegName(nth(3, ins)))
	case 73:
		return xaGasMr("  lock xchg qword ptr ", nth(1, ins), nth(2, ins), xaRegName(nth(3, ins)))
	case 74:
		return xaGasMr("  lock cmpxchg qword ptr ", nth(1, ins), nth(2, ins), xaRegName(nth(3, ins)))
	case 75:
		return "  pause\n"
	case 76:
		return xaCat5(
			"  cmov",
			nth(1, ins),
			" ",
			xaRegName(nth(2, ins)),
			xaCat3(", ", xaRegName(nth(3, ins)), "\n"),
		)
	case 77:
		return xaCat5(
			"  imul ",
			xaRegName(nth(1, ins)),
			", ",
			xaRegName(nth(2, ins)),
			xaCat3(", ", alStr(nth(3, ins)), "\n"),
		)
	case 78:
		return xaCat5("  bsf ", xaRegName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 139:
		return xaCat5("  bsr ", xaRegName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 79:
		return xaCat5("  movq ", xaXmmName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 80:
		return xaCat5("  movq ", xaRegName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 81:
		return xaGasMovdquxm(nth(1, ins), nth(2, ins), nth(3, ins))
	case 82:
		return xaGasXx("  pcmpeqb ", nth(1, ins), nth(2, ins))
	case 83:
		return xaGasXx("  por ", nth(1, ins), nth(2, ins))
	case 84:
		return xaCat5("  pmovmskb ", xaReg32Name(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 85:
		return xaGasXx("  punpcklqdq ", nth(1, ins), nth(2, ins))
	case 86:
		return xaGasXx("  addsd ", nth(1, ins), nth(2, ins))
	case 87:
		return xaGasXx("  subsd ", nth(1, ins), nth(2, ins))
	case 88:
		return xaGasXx("  mulsd ", nth(1, ins), nth(2, ins))
	case 89:
		return xaGasXx("  divsd ", nth(1, ins), nth(2, ins))
	case 90:
		return xaGasXx("  sqrtsd ", nth(1, ins), nth(2, ins))
	case 91:
		return xaGasXx("  ucomisd ", nth(1, ins), nth(2, ins))
	case 92:
		return xaCat5("  cvtsi2sd ", xaXmmName(nth(1, ins)), ", ", xaRegName(nth(2, ins)), "\n")
	case 93:
		return xaCat5("  cvttsd2si ", xaRegName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 94:
		return xaGasXx("  movsd ", nth(1, ins), nth(2, ins))
	case 95:
		return xaGasMovsdxm(nth(1, ins), nth(2, ins), nth(3, ins))
	case 96:
		return xaGasMr("  movsd qword ptr ", nth(1, ins), nth(2, ins), xaXmmName(nth(3, ins)))
	case 97:
		return xaGasXm("  movupd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 98:
		return xaGasMr("  movupd xmmword ptr ", nth(1, ins), nth(2, ins), xaXmmName(nth(3, ins)))
	case 99:
		return xaGasXx("  addpd ", nth(1, ins), nth(2, ins))
	case 100:
		return xaGasXx("  mulpd ", nth(1, ins), nth(2, ins))
	case 101:
		return xaGasXx("  unpcklpd ", nth(1, ins), nth(2, ins))
	case 102:
		return xaGasXx("  unpckhpd ", nth(1, ins), nth(2, ins))
	case 103:
		return "  cpuid\n"
	case 104:
		return "  xgetbv\n"
	case 105:
		return "  vzeroupper\n"
	case 106:
		return xaGasYm("  vmovupd ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 107:
		return xaGasMr("  vmovupd ymmword ptr ", nth(1, ins), nth(2, ins), xaYmmName(nth(3, ins)))
	case 108:
		return xaGasYyy("  vaddpd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 109:
		return xaGasYyy("  vmulpd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 110:
		return xaGasYyy("  vfmadd231pd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 111:
		return xaGasYm("  vbroadcastsd ", "qword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 112:
		return xaCat5(
			"  vextractf128 ",
			xaXmmName(nth(1, ins)),
			", ",
			xaYmmName(nth(2, ins)),
			xaCat3(", ", alStr(nth(3, ins)), "\n"),
		)
	case 113:
		return xaGasYyy("  vpxor ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 114:
		return xaGasXm("  movss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 115:
		return xaGasMr("  movss dword ptr ", nth(1, ins), nth(2, ins), xaXmmName(nth(3, ins)))
	case 116:
		return xaGasXx("  cvtss2sd ", nth(1, ins), nth(2, ins))
	case 117:
		return xaGasXx("  cvtsd2ss ", nth(1, ins), nth(2, ins))
	case 118:
		return xaGasXx("  addss ", nth(1, ins), nth(2, ins))
	case 119:
		return xaGasXx("  mulss ", nth(1, ins), nth(2, ins))
	case 120:
		return xaGasRxDisp(
			"  movsxd ",
			xaRegName(nth(1, ins)),
			", dword ptr ",
			nth(2, ins),
			nth(3, ins),
			4,
			xaIdxDisp(ins),
		)
	case 121:
		return xaGasYm("  vmovups ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 134:
		return xaGasYm("  vcvtps2pd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 122:
		return xaGasMr("  vmovups ymmword ptr ", nth(1, ins), nth(2, ins), xaYmmName(nth(3, ins)))
	case 123:
		return xaGasYyy("  vaddps ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 124:
		return xaGasYyy("  vmulps ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 125:
		return xaGasYyy("  vfmadd231ps ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 126:
		return xaGasYm("  vbroadcastss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 127:
		return xaGasYm("  vmovdqu ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 128:
		return xaGasMr("  vmovdqu ymmword ptr ", nth(1, ins), nth(2, ins), xaYmmName(nth(3, ins)))
	case 129:
		return xaGasYyy("  vpaddd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 130:
		return xaGasYyy("  vpmulld ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 131:
		return xaGasYyy("  vpcmpeqb ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 132:
		return xaCat5("  vpmovmskb ", xaReg32Name(nth(1, ins)), ", ", xaYmmName(nth(2, ins)), "\n")
	case 133:
		return xaCat5("  vpbroadcastb ", xaYmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 140:
		return xaCat5("  set", nth(1, ins), " ", xaReg8Name(nth(2, ins)), "\n")
	case 141:
		return xaCat5("  movzx ", xaReg32Name(nth(1, ins)), ", ", xaReg8Name(nth(1, ins)), "\n")
	case 142:
		return xaGasMr("  mov qword ptr ", nth(1, ins), nth(2, ins), alStr(nth(3, ins)))
	case 143:
		return xaCat5(
			"  movsx ",
			xaRegName(nth(1, ins)),
			", word ptr ",
			xaGasMem(nth(2, ins), nth(3, ins)),
			"\n",
		)
	case 144:
		return xaGasMr("  mov word ptr ", nth(1, ins), nth(2, ins), xaReg16Name(nth(3, ins)))
	case 145:
		return xaGasMovsxRr(nth(1, ins), nth(2, ins), nth(3, ins))
	case 148:
		return xaCat5(
			"  lea ",
			xaRegName(nth(1, ins)),
			", ",
			xaGasIdxmemDisp(nth(2, ins), nth(3, ins), alWrap(alShl(1, nth(4, ins))), nth(5, ins)),
			"\n",
		)
	case 150:
		return xaCat5("  mov qword ptr gs:[", alStr(nth(1, ins)), "], ", alStr(nth(2, ins)), "\n")
	case 151:
		return xaGasMr("  movdqu xmmword ptr ", nth(1, ins), nth(2, ins), xaXmmName(nth(3, ins)))
	case 152:
		return xaGasXx("  movdqa ", nth(1, ins), nth(2, ins))
	case 153:
		return xaGasXx("  punpckhqdq ", nth(1, ins), nth(2, ins))
	case 154:
		return xaGasXx("  paddd ", nth(1, ins), nth(2, ins))
	case 155:
		return xaCat5(
			"  pshufd ",
			xaXmmName(nth(1, ins)),
			", ",
			xaXmmName(nth(2, ins)),
			xaCat3(", ", alStr(nth(3, ins)), "\n"),
		)
	case 156:
		return xaGasXx("  pshufb ", nth(1, ins), nth(2, ins))
	case 157:
		return xaCat5(
			"  palignr ",
			xaXmmName(nth(1, ins)),
			", ",
			xaXmmName(nth(2, ins)),
			xaCat3(", ", alStr(nth(3, ins)), "\n"),
		)
	case 158:
		return xaCat5("  sha256rnds2 ", xaXmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), ", xmm0\n")
	case 159:
		return xaGasXx("  sha256msg1 ", nth(1, ins), nth(2, ins))
	case 160:
		return xaGasXx("  sha256msg2 ", nth(1, ins), nth(2, ins))
	case 161:
		return xaGasXxx("  vfmadd231sd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 162:
		return xaGasXxx("  vfmadd231ss ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 163:
		return xaCat5("  xor ", xaReg32Name(nth(1, ins)), ", ", xaReg32Name(nth(2, ins)), "\n")
	case 164:
		return xaCat5("  vmovapd ", xaYmmName(nth(1, ins)), ", ", xaYmmName(nth(2, ins)), "\n")
	case 165:
		return xaCat5("  vbroadcastsd ", xaYmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 166:
		return xaCat5("  vbroadcastss ", xaYmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 167:
		return xaCat5("  vcvtps2pd ", xaYmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 168:
		return xaGasXx("  pxor ", nth(1, ins), nth(2, ins))
	case 169:
		return xaGasXx("  addps ", nth(1, ins), nth(2, ins))
	case 170:
		return xaGasXx("  mulps ", nth(1, ins), nth(2, ins))
	case 171:
		return xaGasYm("  vpmovsxdq ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 172:
		return xaGasYyy("  vpaddq ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 173:
		return xaCat5("  vpmovsxdq ", xaYmmName(nth(1, ins)), ", ", xaXmmName(nth(2, ins)), "\n")
	case 174:
		return xaGasYyy("  vpor ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 175:
		return xaGasYyy("  vfmadd213pd ", nth(1, ins), nth(2, ins), nth(3, ins))
	case 176:
		return xaGasYyy("  vfmadd213ps ", nth(1, ins), nth(2, ins), nth(3, ins))
	default:
		return xaGasAluLine(alCat("  ", xaGasAluOp(op)), xaRegName(nth(1, ins)), xaRegName(nth(2, ins)))
	}
}

// Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS.
func xaGasMovsxRr(wty any, rd any, rs any) any {
	dn := xaRegName(rd)
	__xar_case_k := wty
	switch __xar_case_k {
	case 32:
		return xaCat5("  movsxd ", dn, ", ", xaReg32Name(rs), "\n")
	case 16:
		return xaCat5("  movsx ", dn, ", ", xaReg16Name(rs), "\n")
	default:
		return xaCat5("  movsx ", dn, ", ", xaReg8Name(rs), "\n")
	}
}

// Render a 64-bit memory-to-register load instruction line in Intel-syntax GAS.
func xaGasRm(pfx any, dst any, base any, disp any) any {
	m := xaGasMem(base, disp)
	return xaCat5(pfx, xaRegName(dst), ", qword ptr ", m, "\n")
}

// Render a base+disp lea instruction line in Intel-syntax GAS.
func xaGasLearm(dst any, base any, disp any) any {
	m := xaGasMem(base, disp)
	return xaCat5("  lea ", xaRegName(dst), ", ", m, "\n")
}

// Render a register/immediate-to-memory store instruction line in Intel-syntax GAS.
func xaGasMr(pfx any, base any, disp any, rname any) any {
	m := xaGasMem(base, disp)
	return xaCat5(pfx, m, ", ", rname, "\n")
}

// Render an indexed SIB memory-to-register load with optional displacement in GAS.
func xaGasRxDisp(pfx any, rname any, mid any, base any, idx any, sc any, disp any) any {
	m := xaGasIdxmemDisp(base, idx, sc, disp)
	return xaCat5(pfx, rname, mid, m, "\n")
}

// Render an indexed SIB register-to-memory store with optional displacement in GAS.
func xaGasXrDisp(pfx any, base any, idx any, sc any, disp any, rname any) any {
	m := xaGasIdxmemDisp(base, idx, sc, disp)
	return xaCat5(pfx, m, ", ", rname, "\n")
}

// Render a zero-displacement indexed SIB memory load in Intel-syntax GAS.
func xaGasRx(pfx any, rname any, mid any, base any, idx any, sc any) any {
	return xaGasRxDisp(pfx, rname, mid, base, idx, sc, 0)
}

// Render a zero-displacement indexed SIB memory store in Intel-syntax GAS.
func xaGasXr(pfx any, base any, idx any, sc any, rname any) any {
	return xaGasXrDisp(pfx, base, idx, sc, 0, rname)
}

// Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS.
func xaGasMovzxrm(dst any, base any, disp any) any {
	m := xaGasMem(base, disp)
	return xaCat5("  movzx ", xaRegName(dst), ", byte ptr ", m, "\n")
}

// Render an XMM memory-load instruction line with explicit pointer width in GAS.
func xaGasXm(pfx any, ptr any, xmm any, base any, disp any) any {
	m := xaGasMem(base, disp)
	return xaCat5(pfx, xaXmmName(xmm), alCat(", ", ptr), m, "\n")
}

// Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS.
func xaGasMovdquxm(xmm any, base any, disp any) any {
	return xaGasXm("  movdqu ", "xmmword ptr ", xmm, base, disp)
}

// Render a scalar 64-bit movsd XMM load in Intel-syntax GAS.
func xaGasMovsdxm(xmm any, base any, disp any) any {
	return xaGasXm("  movsd ", "qword ptr ", xmm, base, disp)
}

// Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS.
func xaGasXx(pfx any, xdst any, xsrc any) any {
	return xaCat5(pfx, xaXmmName(xdst), ", ", xaXmmName(xsrc), "\n")
}

// Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS.
func xaGasYm(pfx any, ptr any, ymm any, base any, disp any) any {
	m := xaGasMem(base, disp)
	return xaCat5(pfx, xaYmmName(ymm), alCat(", ", ptr), m, "\n")
}

// Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS.
func xaGasYyy(pfx any, ydst any, ysrc1 any, ysrc2 any) any {
	return xaCat5(pfx, xaYmmName(ydst), ", ", xaYmmName(ysrc1), xaCat3(", ", xaYmmName(ysrc2), "\n"))
}

// Render a scalar three-operand VEX instruction with XMM operands in Intel syntax.
func xaGasXxx(pfx any, dst any, src1 any, src2 any) any {
	return xaCat5(pfx, xaXmmName(dst), ", ", xaXmmName(src1), xaCat3(", ", xaXmmName(src2), "\n"))
}

// Format a generic two-operand Intel-syntax GAS ALU instruction line.
func xaGasAluLine(pfx string, lhs string, rhs string) string {
	head := alCat(pfx, " ")
	tail := alCat(", ", rhs)
	return xaCat4(head, lhs, tail, "\n")
}

// Tail-recursively render an entire normalized IR list into Intel-syntax GAS text.
func xaEmitGasLoop(insts []any, acc XaIrStrList) string {
	if (insts == nil) {
		return xaJoinRev(acc)
	} else {
		return xaEmitGasLoop(alTail(insts), alCons(xaGasInst(alHead(insts)), acc))
	}
}

// Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks.
func xaEmitGas(codeinsts []any, datainsts []any, bsssize int64) string {
	hdr := ".intel_syntax noprefix\n.text\n.global _start\n"
	ctxt := xaEmitGasLoop(xaNormInsts(codeinsts), nil)
	dhdr := "\n.data\n.p2align 3\n"
	dtxt := xaEmitGasLoop(xaNormInsts(datainsts), nil)
	btxt := xaCat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", alStr(bsssize), "\n")
	return xaCat5(hdr, ctxt, dhdr, dtxt, btxt)
}

// Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail.
func xaMemTailLen(base int64, disp int64) int64 {
	bl := (base & 7)
	sib := func() any { if (bl == 4) { return 1 }; return 0 }()
	if ((disp == 0) && (!(bl == 5))) {
		return alWrap((1 + sib))
	} else if ((disp >= -128) && (disp <= 127)) {
		return alWrap((2 + sib))
	} else {
		return alWrap((5 + sib))
	}
}

// Extract the optional 5th-element displacement from an indexed SIB IR instruction (default 0).
func xaIdxDisp(ins []any) int64 {
	t4 := alTail(alTail(alTail(alTail(ins))))
	if pairp(t4) {
		return alHead(t4)
	} else {
		return 0
	}
}

// Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0).
func xaIdxDispTailLen(base int64, disp int64) int64 {
	bl := (base & 7)
	if ((disp == 0) && (!(bl == 5))) {
		return 2
	} else if ((disp >= -128) && (disp <= 127)) {
		return 3
	} else {
		return 6
	}
}

// Compute the zero-displacement indexed SIB ModR/M+SIB(+disp8 for rbp/r13) byte length.
func xaIdxTailLen(base int64) int64 {
	return xaIdxDispTailLen(base, 0)
}

// Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary.
func xaAlign8Pad(n int64) int64 {
	return (alWrap((0 - n)) & 7)
}

// Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary.
func xaAlign16Pad(n int64) int64 {
	return (alWrap((0 - n)) & 15)
}

// Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw).
func xaInstSize(ins any, pos any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 0:
		return 0
	case 2, 14:
		return alWrap((2 + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 3, 39:
		return alWrap((2 + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 135:
		return alWrap((func() any { if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) { return 2 }; return 1 }() + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 136:
		return alWrap((func() any { if ((nth(3, ins) >= 8) || (nth(1, ins) >= 8)) { return 2 }; return 1 }() + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 137:
		if (nth(1, ins) >= 8) {
			return 4
		} else {
			return 3
		}
	case 138:
		if (nth(1, ins) >= 8) {
			return 3
		} else {
			return 2
		}
	case 4:
		return xaMovriSize(nth(1, ins), nth(2, ins))
	case 5:
		return 6
	case 6, 8, 52, 53, 54, 68, 75:
		return 2
	case 7, 9, 69, 79, 80, 92, 93:
		return 5
	case 10, 11, 12, 31, 32, 33:
		return xaAluriSize(nth(2, ins))
	case 13:
		return xaTestriSize(nth(1, ins), nth(2, ins))
	case 15, 16, 17:
		return 7
	case 18, 19:
		return alWrap((1 + xaRegHi(nth(1, ins))))
	case 20:
		return xaPushiSize(nth(1, ins))
	case 21:
		return 1
	case 34, 35, 36, 37, 76, 78, 139:
		return 4
	case 38:
		return alWrap((3 + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 40:
		return alWrap((3 + xaIdxDispTailLen(nth(2, ins), xaIdxDisp(ins))))
	case 41, 43, 45:
		return alWrap((2 + xaIdxDispTailLen(nth(1, ins), xaIdxDisp(ins))))
	case 42, 44:
		return alWrap((2 + xaIdxDispTailLen(nth(2, ins), xaIdxDisp(ins))))
	case 46, 47:
		return 8
	case 48:
		return alLen(nth(1, ins))
	case 49:
		return nth(1, ins)
	case 50:
		return xaAlign8Pad(pos)
	case 51:
		return xaAlign16Pad(pos)
	case 59, 60:
		return alWrap((2 + xaRegHi(nth(1, ins))))
	case 70, 71:
		return 9
	case 72, 74:
		return alWrap((4 + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 73:
		return alWrap((3 + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 77:
		return xaAluriSize(nth(3, ins))
	case 81:
		tl := xaMemTailLen(nth(2, ins), nth(3, ins))
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return alWrap((4 + tl))
		} else {
			return alWrap((3 + tl))
		}
	case 82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102, 116, 117, 118, 119:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 5
		} else {
			return 4
		}
	case 84:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 5
		} else {
			return 4
		}
	case 95, 97, 114:
		tl := xaMemTailLen(nth(2, ins), nth(3, ins))
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return alWrap((4 + tl))
		} else {
			return alWrap((3 + tl))
		}
	case 96, 98, 115:
		tl := xaMemTailLen(nth(1, ins), nth(2, ins))
		if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) {
			return alWrap((4 + tl))
		} else {
			return alWrap((3 + tl))
		}
	case 103:
		return 2
	case 104, 105:
		return 3
	case 106, 111, 121, 126, 127, 134:
		return alWrap((4 + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 107, 122, 128:
		return alWrap((4 + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 108, 109, 110, 113, 123, 124, 125, 129, 130, 131, 132, 133, 161, 162:
		return 5
	case 112:
		return 6
	case 120:
		return alWrap((2 + xaIdxDispTailLen(nth(2, ins), xaIdxDisp(ins))))
	case 140:
		if (nth(2, ins) >= 4) {
			return 4
		} else {
			return 3
		}
	case 141:
		if (nth(1, ins) >= 4) {
			return 4
		} else {
			return 3
		}
	case 142:
		return alWrap((6 + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 143:
		return alWrap((3 + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 144:
		return alWrap((func() any { if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) { return 3 }; return 2 }() + xaMemTailLen(nth(1, ins), nth(2, ins))))
	case 145:
		if (nth(1, ins) == 32) {
			return 3
		} else {
			return 4
		}
	case 148:
		return alWrap((2 + xaIdxDispTailLen(nth(2, ins), nth(5, ins))))
	case 150:
		return 13
	case 151:
		tl := xaMemTailLen(nth(1, ins), nth(2, ins))
		if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) {
			return alWrap((4 + tl))
		} else {
			return alWrap((3 + tl))
		}
	case 152, 153, 154, 158, 159, 160:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 5
		} else {
			return 4
		}
	case 164, 165, 166, 167, 172, 173, 174, 175, 176:
		return 5
	case 168:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 5
		} else {
			return 4
		}
	case 169, 170:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 4
		} else {
			return 3
		}
	case 171:
		return alWrap((4 + xaMemTailLen(nth(2, ins), nth(3, ins))))
	case 155, 156:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 6
		} else {
			return 5
		}
	case 157:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 7
		} else {
			return 6
		}
	case 163:
		if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
			return 3
		} else {
			return 2
		}
	default:
		return 3
	}
}

// Add 1 to an instruction tail size (Stage-0 sizing helper).
func xaSzPlus1(n any) any {
	return alWrap((1 + n))
}

// Add 2 to an instruction tail size (Stage-0 sizing helper).
func xaSzPlus2(n any) any {
	return alWrap((2 + n))
}

// Add 3 to an instruction tail size (Stage-0 sizing helper).
func xaSzPlus3(n any) any {
	return alWrap((3 + n))
}

// Add 4 to an instruction tail size (Stage-0 sizing helper).
func xaSzPlus4(n any) any {
	return alWrap((4 + n))
}

// Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32).
func xaPushiSize(imm any) any {
	if alTruthy(xaI8Fits(imm)) {
		return 2
	} else {
		return 5
	}
}

// Test whether an indexed IR opcode is a store (41/43/45) rather than a load.
func xaOpIsXr(op any) any {
	return ((op == 41) || (op == 43) || (op == 45))
}

// Compute zero-displacement indexed load/store byte size by selecting the base register operand.
func xaIdxSizePick(ins any, op any) any {
	if alTruthy(xaOpIsXr(op)) {
		return alWrap((2 + xaIdxTailLen(nth(1, ins))))
	} else {
		return alWrap((2 + xaIdxTailLen(nth(2, ins))))
	}
}

// Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64).
func xaMovriSize(dst any, imm any) any {
	if alTruthy(xaU32Fits(imm)) {
		return alWrap((5 + xaRegHi(dst)))
	} else if alTruthy(xaI32Fits(imm)) {
		return 7
	} else {
		return 10
	}
}

// Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32.
func xaTestriSize(dst any, imm any) any {
	if ((imm >= 0) && (imm <= 127)) {
		return xaTestri8Size(dst)
	} else {
		return 7
	}
}

// Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX).
func xaTestri8Size(dst any) any {
	if (dst == 0) {
		return 2
	} else if (dst <= 3) {
		return 3
	} else {
		return 4
	}
}

// Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32).
func xaAluriSize(imm any) any {
	if alTruthy(xaI8Fits(imm)) {
		return 4
	} else {
		return 7
	}
}

// Alias delegating to xa-inst-size for exact instruction sizing.
func xaInstSizeClean(ins any, pos any) any {
	return xaInstSize(ins, pos)
}

// Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte.
func xaAluRrOpcode(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 23:
		return 1
	case 25:
		return 9
	case 29:
		return 17
	case 30:
		return 25
	case 26:
		return 33
	case 24:
		return 41
	case 27:
		return 49
	case 22:
		return 57
	case 28:
		return 133
	default:
		return 137
	}
}

// Map register-immediate ALU IR opcodes to their ModR/M /reg opcode extension (0..7).
func xaAluRiExt(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 11:
		return 0
	case 32:
		return 1
	case 31:
		return 4
	case 12:
		return 5
	case 33:
		return 6
	default:
		return 7
	}
}

// Map unary/wide-mul/div IR opcodes (61..66) to their 0xF7 ModR/M /reg extension (2..7).
func xaUnaryExt(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 62:
		return 2
	case 61:
		return 3
	case 63:
		return 4
	case 64:
		return 5
	case 65:
		return 6
	default:
		return 7
	}
}

// Map shift IR opcodes (shl/shr/sar) to their 0xC1/0xD3 ModR/M /reg extension (4/5/7).
func xaShiftExt(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 34:
		return 4
	case 35:
		return 5
	default:
		return 7
	}
}

// Linearly looks up a key in a small `(key . val)` alist (returning `nil` if absent) so small functions avoid hash-map allocation.
func xaAlistGetVal(k any, xs any) any {
	if (xs == nil) {
		return nil
	} else {
		e := alHead(xs)
		if alEqual(alHead(e), k) {
			return alTail(e)
		} else {
			return xaAlistGetVal(k, alTail(xs))
		}
	}
}

// Looks up a label in a polymorphic table (`nil`, small alist, or hash map), returning its bound value or `nil`.
func xaLblGetVal(lbl any, tbl any) any {
	if (tbl == nil) {
		return nil
	} else if pairp(tbl) {
		return xaAlistGetVal(lbl, tbl)
	} else {
		return alGet(tbl, lbl)
	}
}

// Resolve a label's virtual address from the symbol table or abort on an undefined label.
func xaLookupLabel(lbl any, tbl any) any {
	dst := xaLblGetVal(lbl, tbl)
	if (dst == nil) {
		panic(alCat("Unknown x86 label: ", xaGasLbl(lbl)))
	} else {
		return dst
	}
}

// Represent cnt zero-padding bytes compactly as a negative integer run-length chunk.
func xaPushZerosRaw(cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else {
		return alCons(alWrap((0 - cnt)), acc)
	}
}

// Push a non-empty raw byte string directly onto the packed machine-code chunk list.
func xaPushAsciiRaw(s any, acc any) any {
	if (alLen(s) == 0) {
		return acc
	} else {
		return alCons(s, acc)
	}
}

// Pack a REX.W register-register encoding directly; its prefix and ModR/M fields already fit in one byte.
func xaEncRrWord(opc int64, dst int64, src int64) int64 {
	rex := xaRexW1(xaRegHi(src), xaRegHi(dst))
	mrm := xaModrm(3, xaRegLo(src), xaRegLo(dst))
	return (216172782113783808 | (rex | (alWrap(alShl(opc, 8)) | alWrap(alShl(mrm, 16)))))
}

// Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk.
func xaEncMovrrRaw(dst any, src any, acc any) any {
	return alCons(xaEncRrWord(137, dst, src), acc)
}

// Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks.
func xaEncInstRaw(ins any, vaddr any, lbls any, acc any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0:
		return acc
	case 1:
		return xaEncMovrrRaw(nth(1, ins), nth(2, ins), acc)
	case 2:
		return xaEncMemopRaw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 135:
		return xaEncMemop32Raw(139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 136:
		return xaEncMemop32Raw(137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 137:
		return xaEncRor32Raw(nth(1, ins), nth(2, ins), acc)
	case 138:
		return xaEncBswap32Raw(nth(1, ins), acc)
	case 3:
		return xaEncMemopRaw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 4:
		return xaEncMovriRaw(nth(1, ins), nth(2, ins), acc)
	case 5:
		return xaEncJccRaw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 6:
		return xaEncJccsRaw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 7:
		return xaEncRel5Raw(233, nth(1, ins), vaddr, lbls, acc)
	case 8:
		return xaEncJmpsRawTo(nth(1, ins), vaddr, lbls, acc)
	case 9:
		return xaEncRel5Raw(232, nth(1, ins), vaddr, lbls, acc)
	case 10, 11, 12, 31, 32, 33:
		return xaEncAluriRaw(op, nth(1, ins), nth(2, ins), acc)
	case 13:
		return xaEncTestriRaw(nth(1, ins), nth(2, ins), acc)
	case 14:
		return xaEncMemopRaw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 15:
		return xaEncRipopRaw(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 16:
		return xaEncRipopRaw(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 17:
		return xaEncRipopRaw(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
	case 18:
		return xaEncPushpopRaw(80, nth(1, ins), acc)
	case 19:
		return xaEncPushpopRaw(88, nth(1, ins), acc)
	case 20:
		return xaEncPushiRaw(nth(1, ins), acc)
	case 21:
		return alCons(xaPk1(195), acc)
	case 22, 23, 24, 25, 26, 27, 28, 29, 30:
		return xaEncAlurrRaw(ins, op, acc)
	case 34, 35, 36:
		return xaEncShiftrRaw(op, nth(1, ins), nth(2, ins), acc)
	case 37:
		return xaEncImulrrRaw(nth(1, ins), nth(2, ins), acc)
	case 38:
		return xaEncMovzxMemRaw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 39:
		return xaEncMemopRaw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 40:
		return xaEncMovzxIdxDispRaw(nth(1, ins), nth(2, ins), nth(3, ins), xaIdxDisp(ins), acc)
	case 41:
		return xaEncIdxopDispRaw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), 0, xaIdxDisp(ins), acc)
	case 42:
		return xaEncIdxopDispRaw(0, 139, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 43:
		return xaEncIdxopDispRaw(0, 137, nth(3, ins), nth(1, ins), nth(2, ins), 2, xaIdxDisp(ins), acc)
	case 44:
		return xaEncIdxopDispRaw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), 3, xaIdxDisp(ins), acc)
	case 45:
		return xaEncIdxopDispRaw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), 3, xaIdxDisp(ins), acc)
	case 46:
		return xaPushU64Raw(nth(1, ins), acc)
	case 47:
		return xaPushU64Raw(xaLookupLabel(nth(1, ins), lbls), acc)
	case 48:
		return xaPushAsciiRaw(nth(1, ins), acc)
	case 49:
		return xaPushZerosRaw(nth(1, ins), acc)
	case 50:
		return xaPushZerosRaw(xaAlign8Pad(vaddr), acc)
	case 51:
		return xaPushNopsRaw(xaAlign16Pad(vaddr), acc)
	case 52:
		return alCons(xaPk2(72, 153), acc)
	case 53:
		return alCons(xaPk2(15, 5), acc)
	case 54:
		return alCons(xaPk2(243, 164), acc)
	case 55:
		return alCons(xaPk3(243, 72, 165), acc)
	case 56:
		return xaEncMovrr32Raw(nth(1, ins), nth(2, ins), acc)
	case 57:
		return xaEncShiftclRaw(4, nth(1, ins), acc)
	case 58:
		return xaEncShiftclRaw(5, nth(1, ins), acc)
	case 59:
		return xaEncRegffRaw(2, nth(1, ins), acc)
	case 60:
		return xaEncRegffRaw(4, nth(1, ins), acc)
	case 67:
		return xaEncShiftclRaw(7, nth(1, ins), acc)
	case 68:
		return alCons(xaPk2(15, 49), acc)
	case 69:
		return xaEncPopcntRaw(nth(1, ins), nth(2, ins), acc)
	case 70:
		return xaEncGsopRaw(139, nth(1, ins), nth(2, ins), acc)
	case 71:
		return xaEncGsopRaw(137, nth(2, ins), nth(1, ins), acc)
	case 72:
		return xaEncLock0fRaw(193, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 73:
		return xaEncLockxchgRaw(nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 74:
		return xaEncLock0fRaw(177, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 75:
		return alCons(xaPk2(243, 144), acc)
	case 76:
		return xaEncCmovccRaw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 77:
		return xaEncImulrriRaw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 78:
		return xaEncBsfRaw(nth(1, ins), nth(2, ins), acc)
	case 139:
		return xaEncBsrRaw(nth(1, ins), nth(2, ins), acc)
	case 79:
		return xaEncPfxRexwXrRaw(102, 110, nth(1, ins), nth(2, ins), acc)
	case 80:
		return xaEncPfxRexwXrRaw(102, 126, nth(2, ins), nth(1, ins), acc)
	case 81:
		return xaEncMovdquxmRaw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 82:
		return xaEncXxRaw(102, 116, nth(1, ins), nth(2, ins), acc)
	case 83:
		return xaEncXxRaw(102, 235, nth(1, ins), nth(2, ins), acc)
	case 84:
		return xaEncPmovmskbRaw(nth(1, ins), nth(2, ins), acc)
	case 85:
		return xaEncXxRaw(102, 108, nth(1, ins), nth(2, ins), acc)
	case 86:
		return xaEncXxRaw(242, 88, nth(1, ins), nth(2, ins), acc)
	case 87:
		return xaEncXxRaw(242, 92, nth(1, ins), nth(2, ins), acc)
	case 88:
		return xaEncXxRaw(242, 89, nth(1, ins), nth(2, ins), acc)
	case 89:
		return xaEncXxRaw(242, 94, nth(1, ins), nth(2, ins), acc)
	case 90:
		return xaEncXxRaw(242, 81, nth(1, ins), nth(2, ins), acc)
	case 91:
		return xaEncXxRaw(102, 46, nth(1, ins), nth(2, ins), acc)
	case 92:
		return xaEncPfxRexwXrRaw(242, 42, nth(1, ins), nth(2, ins), acc)
	case 93:
		return xaEncCvttsd2siRaw(nth(1, ins), nth(2, ins), acc)
	case 94:
		return xaEncXxRaw(242, 16, nth(1, ins), nth(2, ins), acc)
	case 95:
		return xaEncPfxXmemRaw(242, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 96:
		return xaEncPfxXmemRaw(242, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 97:
		return xaEncPfxXmemRaw(102, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 98:
		return xaEncPfxXmemRaw(102, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 99:
		return xaEncXxRaw(102, 88, nth(1, ins), nth(2, ins), acc)
	case 100:
		return xaEncXxRaw(102, 89, nth(1, ins), nth(2, ins), acc)
	case 101:
		return xaEncXxRaw(102, 20, nth(1, ins), nth(2, ins), acc)
	case 102:
		return xaEncXxRaw(102, 21, nth(1, ins), nth(2, ins), acc)
	case 103:
		return alCons(xaPk2(15, 162), acc)
	case 104:
		return alCons(xaPk3(15, 1, 208), acc)
	case 105:
		return alCons(xaPk3(197, 248, 119), acc)
	case 106:
		return xaEncVexYmemRaw(1, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 107:
		return xaEncVexYmemRaw(1, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 108:
		return xaEncVexYyyRaw(1, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 109:
		return xaEncVexYyyRaw(1, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 110:
		return xaEncVexYyyRaw(2, 1, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 111:
		return xaEncVexYmemRaw(2, 25, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 112:
		return xaEncVextractf128Raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 113:
		return xaEncVexYyyRaw(1, 0, 239, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 114:
		return xaEncPfxXmemRaw(243, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 115:
		return xaEncPfxXmemRaw(243, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 116:
		return xaEncXxRaw(243, 90, nth(1, ins), nth(2, ins), acc)
	case 117:
		return xaEncXxRaw(242, 90, nth(1, ins), nth(2, ins), acc)
	case 118:
		return xaEncXxRaw(243, 88, nth(1, ins), nth(2, ins), acc)
	case 119:
		return xaEncXxRaw(243, 89, nth(1, ins), nth(2, ins), acc)
	case 120:
		return xaEncIdxopDispRaw(1, 99, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 121:
		return xaEncVexYmemPpRaw(1, 0, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 134:
		return xaEncVexYmemPpRaw(1, 0, 90, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 122:
		return xaEncVexYmemPpRaw(1, 0, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 123:
		return xaEncVexYyyPpRaw(1, 0, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 124:
		return xaEncVexYyyPpRaw(1, 0, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 125:
		return xaEncVexYyyPpRaw(2, 1, 0, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 126:
		return xaEncVexYmemPpRaw(2, 1, 24, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 127:
		return xaEncVexYmemPpRaw(1, 2, 111, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 128:
		return xaEncVexYmemPpRaw(1, 2, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 129:
		return xaEncVexYyyPpRaw(1, 1, 0, 254, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 130:
		return xaEncVexYyyPpRaw(2, 1, 0, 64, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 131:
		return xaEncVexYyyPpRaw(1, 1, 0, 116, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 132:
		return xaEncVexYyPpRaw(1, 1, 215, nth(1, ins), nth(2, ins), acc)
	case 133:
		return xaEncVexYyPpRaw(2, 1, 120, nth(1, ins), nth(2, ins), acc)
	case 140:
		return xaEncSetccRaw(nth(1, ins), nth(2, ins), acc)
	case 141:
		return xaEncMovzxRbRaw(nth(1, ins), acc)
	case 142:
		return xaEncMovMi64Raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 143:
		return xaEncMovsxRm16Raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 144:
		return xaEncMovMr16Raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 145:
		return xaEncMovsxRrRaw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 148:
		return xaEncIdxopDispRaw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
	case 150:
		return xaEncMovGsi64Raw(nth(1, ins), nth(2, ins), acc)
	case 151:
		return xaEncPfxXmemRaw(243, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 152:
		return xaEncXxRaw(102, 111, nth(1, ins), nth(2, ins), acc)
	case 153:
		return xaEncXxRaw(102, 109, nth(1, ins), nth(2, ins), acc)
	case 154:
		return xaEncXxRaw(102, 254, nth(1, ins), nth(2, ins), acc)
	case 155:
		return xaEncXxiRaw(102, 112, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 156:
		return xaEncPfx0f38XxRaw(102, 0, nth(1, ins), nth(2, ins), acc)
	case 157:
		return xaEncPfx0f3aXxiRaw(102, 15, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 158:
		return xaEnc0f38XxRaw(203, nth(1, ins), nth(2, ins), acc)
	case 159:
		return xaEnc0f38XxRaw(204, nth(1, ins), nth(2, ins), acc)
	case 160:
		return xaEnc0f38XxRaw(205, nth(1, ins), nth(2, ins), acc)
	case 161:
		return xaEncVexRrrPpRaw(2, 1, 1, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 162:
		return xaEncVexRrrPpRaw(2, 1, 0, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 163:
		return xaEncXorrr32Raw(nth(1, ins), nth(2, ins), acc)
	case 164:
		return xaEncVexYyPpRaw(1, 1, 40, nth(1, ins), nth(2, ins), acc)
	case 165:
		return xaEncVexYyPpRaw(2, 1, 25, nth(1, ins), nth(2, ins), acc)
	case 166:
		return xaEncVexYyPpRaw(2, 1, 24, nth(1, ins), nth(2, ins), acc)
	case 167:
		return xaEncVexYyPpRaw(1, 0, 90, nth(1, ins), nth(2, ins), acc)
	case 168:
		return xaEncXxRaw(102, 239, nth(1, ins), nth(2, ins), acc)
	case 169:
		return xaEnc0fXxRaw(88, nth(1, ins), nth(2, ins), acc)
	case 170:
		return xaEnc0fXxRaw(89, nth(1, ins), nth(2, ins), acc)
	case 171:
		return xaEncVexYmemPpRaw(2, 1, 37, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 172:
		return xaEncVexYyyPpRaw(1, 1, 0, 212, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 173:
		return xaEncVexYyPpRaw(2, 1, 37, nth(1, ins), nth(2, ins), acc)
	case 174:
		return xaEncVexYyyPpRaw(1, 1, 0, 235, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 175:
		return xaEncVexYyyRaw(2, 1, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 176:
		return xaEncVexYyyPpRaw(2, 1, 0, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	default:
		return xaEncUnaryRaw(op, nth(1, ins), acc)
	}
}

// Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8.
func xaEncJmpsRawTo(lbl any, vaddr any, lbls any, acc any) any {
	dst := xaLookupLabel(lbl, lbls)
	nxt := alWrap((vaddr + 2))
	rel := alWrap((dst - nxt))
	if (xaI8Fits(rel) == nil) {
		panic(alCat("Short jmp out of range: ", xaGasLbl(lbl)))
	} else {
		return alCons(xaPk2(235, rel), acc)
	}
}

// Encode a 2-byte short conditional jump (0x70+cc rel8), failing closed if target exceeds i8.
func xaEncJccsRaw(cc any, lbl any, vaddr any, lbls any, acc any) any {
	ccnum := xaCcCode(cc)
	dst := xaLookupLabel(lbl, lbls)
	nxt := alWrap((vaddr + 2))
	rel := alWrap((dst - nxt))
	if (xaI8Fits(rel) == nil) {
		panic(alCat("Short jcc out of range: ", xaGasLbl(lbl)))
	} else {
		opc := alWrap((112 + ccnum))
		return alCons(xaPk2(opc, rel), acc)
	}
}

// Encodes a 5-byte PC-relative `jmp`/`call` (`opc` + checked `rel32` from `vaddr+5`) using a pre-resolved target address.
func xaEncRel5Dst(opc any, lbl any, dst any, vaddr any, acc any) any {
	nxt := alWrap((vaddr + 5))
	rel := xaChkI32Lbl(alWrap((dst - nxt)), lbl)
	return alCons((360287970189639680 | (opc | alWrap(alShl((rel & 4294967295), 8)))), acc)
}

// Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr.
func xaEncRel5Raw(opc any, lbl any, vaddr any, lbls any, acc any) any {
	return xaEncRel5Dst(opc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc)
}

// Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address.
func xaEncJccDst(cc any, lbl any, dst any, vaddr any, acc any) any {
	ccnum := xaCcCode(cc)
	nxt := alWrap((vaddr + 6))
	rel := xaChkI32Lbl(alWrap((dst - nxt)), lbl)
	return alCons((432345564227567631 | (alWrap(alShl(alWrap((128 + ccnum)), 8)) | alWrap(alShl((rel & 4294967295), 16)))), acc)
}

// Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr.
func xaEncJccRaw(cc any, lbl any, vaddr any, lbls any, acc any) any {
	return xaEncJccDst(cc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc)
}

// Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM).
func xaEncMovrr32Raw(dst any, src any, acc any) any {
	rex := xaRex(0, xaRegHi(src), 0, xaRegHi(dst))
	mrm := xaModrm(3, xaRegLo(src), xaRegLo(dst))
	return alCons(xaPk3(rex, 137, mrm), acc)
}

// Emit a 32-bit XOR with only the REX bits needed to address extended registers.
func xaEncXorrr32Raw(dst any, src any, acc any) any {
	r := xaRegHi(src)
	b := xaRegHi(dst)
	mrm := xaModrm(3, xaRegLo(src), xaRegLo(dst))
	if ((r | b) == 0) {
		return alCons(xaPk2(49, mrm), acc)
	} else {
		return alCons(xaPk3(xaRex(0, r, 0, b), 49, mrm), acc)
	}
}

// Assert that a register number lies in 0..15 before emitting REX/ModRM bits.
func xaChkReg16(r any, what any) any {
	if ((r >= 0) && (r <= 15)) {
		return r
	} else {
		panic(alCat(what, ": register out of range 0..15: ", alStr(r)))
	}
}

// 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
// Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
func xaEncRor32Raw(dst any, cnt any, acc any) any {
	d := xaChkReg16(dst, "ror-ri32")
	mrm := xaModrm(3, 1, xaRegLo(d))
	c := xaChkShift(cnt)
	if (xaRegHi(d) == 1) {
		return alCons(xaPk4(65, 193, mrm, c), acc)
	} else {
		return alCons(xaPk3(193, mrm, c), acc)
	}
}

// Encode 32-bit byte-swap (optional REX.B 0x0F 0xC8+rd) for big-endian/hash conversions.
func xaEncBswap32Raw(dst any, acc any) any {
	d := xaChkReg16(dst, "bswap32")
	if (xaRegHi(d) == 1) {
		return alCons(xaPk3(65, 15, alWrap((200 + xaRegLo(d)))), acc)
	} else {
		return alCons(xaPk2(15, alWrap((200 + xaRegLo(d)))), acc)
	}
}

// mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15
func xaEncMemop32Raw(opc any, r any, base any, disp any, acc any) any {
	rr := xaChkReg16(r, "mov r32,[m]")
	bb := xaChkReg16(base, "mov r32,[m]")
	if ((xaRegHi(rr) == 0) && (xaRegHi(bb) == 0)) {
		return xaEncMemop32Nr(opc, rr, bb, disp, acc)
	} else {
		return xaEncMemopRaw(0, opc, rr, bb, disp, acc)
	}
}

// Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi.
func xaEncMemop32Nr(opc any, r any, base any, disp any, acc any) any {
	rl := xaRegLo(r)
	bl := xaRegLo(base)
	hassib := alEqual(bl, 4)
	if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
		if alTruthy(hassib) {
			return alCons(xaPk3(opc, xaModrm(0, rl, bl), 36), acc)
		} else {
			return alCons(xaPk2(opc, xaModrm(0, rl, bl)), acc)
		}
	} else if alTruthy(xaI8Fits(disp)) {
		if alTruthy(hassib) {
			return alCons(xaPk4(opc, xaModrm(1, rl, bl), 36, disp), acc)
		} else {
			return alCons(xaPk3(opc, xaModrm(1, rl, bl), disp), acc)
		}
	} else {
		d32 := xaChkI32(disp, "mem32")
		if alTruthy(hassib) {
			return alCons(xaPk1U32(36, d32), alCons(xaPk2(opc, xaModrm(2, rl, bl)), acc))
		} else {
			return alCons(xaPk2U32(opc, xaModrm(2, rl, bl), d32), acc)
		}
	}
}

// Validate that a 32-bit rotate immediate lies in 0..31 before encoding.
func xaChkShift(n any) any {
	if ((n >= 0) && (n <= 31)) {
		return n
	} else {
		panic(alCat("ror-ri32: rotate count out of range 0..31: ", alStr(n)))
	}
}

// Encode 64-bit variable shift by cl (REX.W 0xD3 /ext).
func xaEncShiftclRaw(ext any, dst any, acc any) any {
	rex := xaRex(1, 0, 0, xaRegHi(dst))
	mrm := xaModrm(3, ext, xaRegLo(dst))
	return alCons(xaPk3(rex, 211, mrm), acc)
}

// Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15.
func xaEncPushpopRaw(baseop any, r any, acc any) any {
	opb := alWrap((baseop + xaRegLo(r)))
	if (xaRegHi(r) == 1) {
		return alCons(xaPk2(65, opb), acc)
	} else {
		return alCons(xaPk1(opb), acc)
	}
}

// Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32.
func xaEncPushiRaw(imm any, acc any) any {
	if alTruthy(xaI8Fits(imm)) {
		return alCons(xaPk2(106, imm), acc)
	} else {
		return alCons(xaPk1U32(104, xaChkI32(imm, "push-i")), acc)
	}
}

// Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15.
func xaEncRegffRaw(ext any, r any, acc any) any {
	mrm := xaModrm(3, ext, xaRegLo(r))
	if (xaRegHi(r) == 1) {
		return alCons(xaPk3(65, 255, mrm), acc)
	} else {
		return alCons(xaPk2(255, mrm), acc)
	}
}

// Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM).
func xaEncCmovccRaw(cc any, dst any, src any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	opc2 := (64 + xaCcCode(cc))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk4(rex, 15, opc2, mrm), acc)
}

// Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32).
func xaEncImulrriRaw(dst any, src any, imm any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	if alTruthy(xaI8Fits(imm)) {
		return alCons(xaPk4(rex, 107, mrm, imm), acc)
	} else {
		return alCons(xaPk3U32(rex, 105, mrm, xaChkI32(imm, "imul-rri")), acc)
	}
}

// Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts.
func xaEncBsfRaw(dst any, src any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk4(rex, 15, 188, mrm), acc)
}

// Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ.
func xaEncBsrRaw(dst any, src any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk4(rex, 15, 189, mrm), acc)
}

// Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd).
func xaEncPfxRexwXrRaw(pfx any, opc2 any, xmm any, gpr any, acc any) any {
	rex := xaRex(1, xaRegHi(xmm), 0, xaRegHi(gpr))
	mrm := xaModrm(3, xaRegLo(xmm), xaRegLo(gpr))
	return alCons(xaPk5(pfx, rex, 15, opc2, mrm), acc)
}

// Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX.
func xaEncPfxXmemRaw(pfx any, opc2 any, xmm any, base any, disp any, acc any) any {
	x := xaChkReg16(xmm, "pfx-xmem")
	b := xaChkReg16(base, "pfx-xmem")
	xhi := xaRegHi(x)
	bhi := xaRegHi(b)
	xlo := xaRegLo(x)
	blo := xaRegLo(b)
	a1 := func() any { if ((xhi == 1) || (bhi == 1)) { return alCons(xaPk4(pfx, xaRex(0, xhi, 0, bhi), 15, opc2), acc) }; return alCons(xaPk3(pfx, 15, opc2), acc) }()
	return xaEncMemTailRaw(xlo, blo, disp, a1)
}

// Encode unaligned 128-bit XMM load (0xF3 [REX] 0x0F 0x6F [base+disp]).
func xaEncMovdquxmRaw(xmm any, base any, disp any, acc any) any {
	return xaEncPfxXmemRaw(243, 111, xmm, base, disp, acc)
}

// Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX.
func xaEncXxRaw(pfx any, opc2 any, xdst any, xsrc any, acc any) any {
	d := xaChkReg16(xdst, "xx")
	s := xaChkReg16(xsrc, "xx")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk5(pfx, xaRex(0, dhi, 0, shi), 15, opc2, mrm), acc)
	} else {
		return alCons(xaPk4(pfx, 15, opc2, mrm), acc)
	}
}

// Validate an unsigned 8-bit immediate (0..255) for SSE/SSSE3 immediate instructions.
func xaChkU8(n any, what any) any {
	if (numberp(n) && (n >= 0) && (n <= 255)) {
		return n
	} else {
		panic(alCat("Invalid u8 immediate in ", what, ": ", alStr(n)))
	}
}

// Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8).
func xaEncXxiRaw(pfx any, opc2 any, xdst any, xsrc any, imm8 any, acc any) any {
	d := xaChkReg16(xdst, "xxi")
	s := xaChkReg16(xsrc, "xxi")
	ib := xaChkU8(imm8, "xxi")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk6(pfx, xaRex(0, dhi, 0, shi), 15, opc2, mrm, ib), acc)
	} else {
		return alCons(xaPk5(pfx, 15, opc2, mrm, ib), acc)
	}
}

// Encode prefixed 3-byte 0x0F 0x38 XMM-to-XMM ops (e.g. pshufb: 0x66 [REX] 0x0F 0x38 opc3 ModRM).
func xaEncPfx0f38XxRaw(pfx any, opc3 any, xdst any, xsrc any, acc any) any {
	d := xaChkReg16(xdst, "pfx-0f38")
	s := xaChkReg16(xsrc, "pfx-0f38")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk6(pfx, xaRex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
	} else {
		return alCons(xaPk5(pfx, 15, 56, opc3, mrm), acc)
	}
}

// Encode prefixed 3-byte 0x0F 0x3A XMM-to-XMM immediate ops (e.g. palignr: 0x66 [REX] 0x0F 0x3A opc3 ModRM imm8).
func xaEncPfx0f3aXxiRaw(pfx any, opc3 any, xdst any, xsrc any, imm8 any, acc any) any {
	d := xaChkReg16(xdst, "pfx-0f3a")
	s := xaChkReg16(xsrc, "pfx-0f3a")
	ib := xaChkU8(imm8, "pfx-0f3a")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk1(ib), alCons(xaPk6(pfx, xaRex(0, dhi, 0, shi), 15, 58, opc3, mrm), acc))
	} else {
		return alCons(xaPk6(pfx, 15, 58, opc3, mrm, ib), acc)
	}
}

// Encode unprefixed 3-byte 0x0F 0x38 XMM-to-XMM SHA-NI ops ([REX] 0x0F 0x38 opc3 ModRM: sha256rnds2/msg1/msg2).
func xaEnc0f38XxRaw(opc3 any, xdst any, xsrc any, acc any) any {
	d := xaChkReg16(xdst, "0f38-xx")
	s := xaChkReg16(xsrc, "0f38-xx")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk5(xaRex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
	} else {
		return alCons(xaPk4(15, 56, opc3, mrm), acc)
	}
}

// Encode unprefixed 2-byte 0x0F XMM-to-XMM packed-single SSE ops ([REX] 0x0F opc2 ModRM: addps/mulps).
func xaEnc0fXxRaw(opc2 any, xdst any, xsrc any, acc any) any {
	d := xaChkReg16(xdst, "0f-xx")
	s := xaChkReg16(xsrc, "0f-xx")
	dhi := xaRegHi(d)
	shi := xaRegHi(s)
	mrm := xaModrm(3, xaRegLo(d), xaRegLo(s))
	if ((dhi == 1) || (shi == 1)) {
		return alCons(xaPk4(xaRex(0, dhi, 0, shi), 15, opc2, mrm), acc)
	} else {
		return alCons(xaPk3(15, opc2, mrm), acc)
	}
}

// Encode scalar f64 movsd memory load or store with 0xF2 prefix.
func xaEncMovsdmemRaw(opc2 any, xmm any, base any, disp any, acc any) any {
	return xaEncPfxXmemRaw(242, opc2, xmm, base, disp, acc)
}

// Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits.
func xaEncPmovmskbRaw(gpr any, xsrc any, acc any) any {
	ghi := xaRegHi(gpr)
	xhi := xaRegHi(xsrc)
	mrm := xaModrm(3, xaRegLo(gpr), xaRegLo(xsrc))
	if ((ghi == 1) || (xhi == 1)) {
		return alCons(xaPk5(102, xaRex(0, ghi, 0, xhi), 15, 215, mrm), acc)
	} else {
		return alCons(xaPk4(102, 15, 215, mrm), acc)
	}
}

// Encode truncating f64-to-i64 conversion (0xF2 REX.W 0x0F 0x2C ModRM).
func xaEncCvttsd2siRaw(gpr any, xmm any, acc any) any {
	rex := xaRex(1, xaRegHi(gpr), 0, xaRegHi(xmm))
	mrm := xaModrm(3, xaRegLo(gpr), xaRegLo(xmm))
	return alCons(xaPk5(242, rex, 15, 44, mrm), acc)
}

// Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension.
func xaVexB1(r any, b any, m5 any) any {
	return ((alWrap(alShl(alWrap((1 - r)), 7)) | 64) | (alWrap(alShl(alWrap((1 - b)), 5)) | m5))
}

// Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA.
func xaVexB2Pp(w any, vreg any, l any, pp any) any {
	return (alWrap(alShl(w, 7)) | (alWrap(alShl(alWrap((15 - (vreg & 15))), 3)) | (alWrap(alShl(l, 2)) | pp)))
}

// Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops.
func xaVexB2(w any, vreg any) any {
	return xaVexB2Pp(w, vreg, 1, 1)
}

// Encode a 3-operand VEX register instruction with the selected vector length.
func xaEncVexRrrPpRaw(m5 any, pp any, w any, l any, opc any, dst any, src1 any, src2 any, acc any) any {
	b1 := xaVexB1(xaRegHi(dst), xaRegHi(src2), m5)
	b2 := xaVexB2Pp(w, src1, l, pp)
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src2))
	return alCons(xaPk5(196, b1, b2, opc, mrm), acc)
}

// Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM).
func xaEncVexYyyPpRaw(m5 any, pp any, w any, opc any, ydst any, ysrc1 any, ysrc2 any, acc any) any {
	return xaEncVexRrrPpRaw(m5, pp, w, 1, opc, ydst, ysrc1, ysrc2, acc)
}

// Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1).
func xaEncVexYyyRaw(m5 any, w any, opc any, ydst any, ysrc1 any, ysrc2 any, acc any) any {
	return xaEncVexYyyPpRaw(m5, 1, w, opc, ydst, ysrc1, ysrc2, acc)
}

// Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail.
func xaEncVexYmemPpRaw(m5 any, pp any, opc any, yreg any, base any, disp any, acc any) any {
	b1 := xaVexB1(xaRegHi(yreg), xaRegHi(base), m5)
	b2 := xaVexB2Pp(0, 0, 1, pp)
	a1 := alCons(xaPk4(196, b1, b2, opc), acc)
	return xaEncMemTailRaw(xaRegLo(yreg), xaRegLo(base), disp, a1)
}

// Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1).
func xaEncVexYmemRaw(m5 any, opc any, yreg any, base any, disp any, acc any) any {
	return xaEncVexYmemPpRaw(m5, 1, opc, yreg, base, disp, acc)
}

// Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0.
func xaEncVexYyPpRaw(m5 any, pp any, opc any, dst any, src any, acc any) any {
	b1 := xaVexB1(xaRegHi(dst), xaRegHi(src), m5)
	b2 := xaVexB2Pp(0, 0, 1, pp)
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk5(196, b1, b2, opc, mrm), acc)
}

// Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19).
func xaEncVextractf128Raw(xdst any, ysrc any, imm8 any, acc any) any {
	b1 := xaVexB1(xaRegHi(ysrc), xaRegHi(xdst), 3)
	b2 := xaVexB2(0, 0)
	mrm := xaModrm(3, xaRegLo(ysrc), xaRegLo(xdst))
	return alCons(xaPk6(196, b1, b2, 25, mrm, (imm8 & 255)), acc)
}

// Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields.
func xaEncAlurrRaw(ins any, op any, acc any) any {
	operands := alTail(ins)
	return alCons(xaEncRrWord(xaAluRrOpcode(op), alHead(operands), alHead(alTail(operands))), acc)
}

// Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address.
func xaEncRipopDst(opc any, r any, lbl any, dst any, vaddr any, acc any) any {
	rex := xaRexW1(xaRegHi(r), 0)
	mrm := xaModrm(0, xaRegLo(r), 5)
	nxt := alWrap((vaddr + 7))
	rel := xaChkI32Lbl(alWrap((dst - nxt)), lbl)
	return alCons((504403158265495552 | (rex | (alWrap(alShl(opc, 8)) | (alWrap(alShl(mrm, 16)) | alWrap(alShl((rel & 4294967295), 24)))))), acc)
}

// Encode a 7-byte RIP-relative 64-bit lea/load/store (REX.W opc ModRM(0,r,5) rel32).
func xaEncRipopRaw(opc any, r any, lbl any, vaddr any, lbls any, acc any) any {
	return xaEncRipopDst(opc, r, lbl, xaLookupLabel(lbl, lbls), vaddr, acc)
}

// Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs.
func xaEncMovriRaw(dst any, imm any, acc any) any {
	hi := xaRegHi(dst)
	dlo := xaRegLo(dst)
	if alTruthy(xaU32Fits(imm)) {
		return xaEncMovriU32(hi, dlo, imm, acc)
	} else {
		rex := xaRex(1, 0, 0, hi)
		if alTruthy(xaI32Fits(imm)) {
			return alCons(xaPk3U32(rex, 199, xaModrm(3, 0, dlo), imm), acc)
		} else {
			opb := (184 + dlo)
			a1 := alCons(xaPk2(rex, opb), acc)
			return xaPushU64Raw(imm, a1)
		}
	}
}

// Encode 32-bit xor r32, r32 zero-idiom helper (currently unused by movri-raw to keep sizing simple).
func xaEncMovriZero(hi any, dlo any, acc any) any {
	mrm := xaModrm(3, dlo, dlo)
	if alEqual(hi, 1) {
		return alCons(xaPk3(69, 49, mrm), acc)
	} else {
		return alCons(xaPk2(49, mrm), acc)
	}
}

// Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR.
func xaEncMovriU32(hi any, dlo any, imm any, acc any) any {
	opb := (184 + dlo)
	if alEqual(hi, 1) {
		return alCons(xaPk2U32(65, opb, imm), acc)
	} else {
		return alCons(xaPk1U32(opb, imm), acc)
	}
}

// Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling.
func xaEncMemopRaw(w any, opc any, r any, base any, disp any, acc any) any {
	rex := xaRex(w, xaRegHi(r), 0, xaRegHi(base))
	rl := xaRegLo(r)
	bl := xaRegLo(base)
	hassib := alEqual(bl, 4)
	if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
		return xaEncMem0Raw(rex, opc, xaModrm(0, rl, bl), hassib, acc)
	} else if alTruthy(xaI8Fits(disp)) {
		return xaEncMem8Raw(rex, opc, xaModrm(1, rl, bl), hassib, disp, acc)
	} else {
		return xaEncMem32Raw(rex, opc, xaModrm(2, rl, bl), hassib, disp, acc)
	}
}

// Emit mod=00 memory encoding bytes with optional 0x24 SIB byte when base is rsp/r12.
func xaEncMem0Raw(rex any, opc any, mrm any, hassib any, acc any) any {
	if alTruthy(hassib) {
		return alCons(xaPk4(rex, opc, mrm, 36), acc)
	} else {
		return alCons(xaPk3(rex, opc, mrm), acc)
	}
}

// Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte.
func xaEncMem8Raw(rex any, opc any, mrm any, hassib any, disp any, acc any) any {
	if alTruthy(hassib) {
		return alCons(xaPk5(rex, opc, mrm, 36, disp), acc)
	} else {
		return alCons(xaPk4(rex, opc, mrm, disp), acc)
	}
}

// Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte.
func xaEncMem32Raw(rex any, opc any, mrm any, hassib any, disp any, acc any) any {
	d32 := xaChkI32(disp, "mem32")
	if alTruthy(hassib) {
		return alCons(xaPk1U32(36, d32), alCons(xaPk3(rex, opc, mrm), acc))
	} else {
		return alCons(xaPk3U32(rex, opc, mrm, d32), acc)
	}
}

// Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM).
func xaEncPopcntRaw(dst any, src any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk5(243, rex, 15, 184, mrm), acc)
}

// Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32).
func xaEncGsopRaw(opc any, r any, off any, acc any) any {
	rex := xaRex(1, xaRegHi(r), 0, 0)
	mrm := xaModrm(0, xaRegLo(r), 4)
	a1 := alCons(xaPk5(101, rex, opc, mrm, 37), acc)
	return alCons(xaPkU32(xaChkI32(off, "gs-offset")), a1)
}

// Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode.
func xaEncMemTail0Raw(rl any, bl any, hassib any, acc any) any {
	mrm := xaModrm(0, rl, bl)
	if alTruthy(hassib) {
		return alCons(xaPk2(mrm, 36), acc)
	} else {
		return alCons(xaPk1(mrm), acc)
	}
}

// Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode.
func xaEncMemTail8Raw(rl any, bl any, hassib any, disp any, acc any) any {
	mrm := xaModrm(1, rl, bl)
	if alTruthy(hassib) {
		return alCons(xaPk3(mrm, 36, disp), acc)
	} else {
		return alCons(xaPk2(mrm, disp), acc)
	}
}

// Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode.
func xaEncMemTail32Raw(rl any, bl any, hassib any, disp any, acc any) any {
	d32 := xaChkI32(disp, "mem-tail32")
	mrm := xaModrm(2, rl, bl)
	if alTruthy(hassib) {
		return alCons(xaPk2U32(mrm, 36, d32), acc)
	} else {
		return alCons(xaPk1U32(mrm, d32), acc)
	}
}

// Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops.
func xaEncMemTailRaw(rl any, bl any, disp any, acc any) any {
	hassib := alEqual(bl, 4)
	if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
		return xaEncMemTail0Raw(rl, bl, hassib, acc)
	} else if alTruthy(xaI8Fits(disp)) {
		return xaEncMemTail8Raw(rl, bl, hassib, disp, acc)
	} else {
		return xaEncMemTail32Raw(rl, bl, hassib, disp, acc)
	}
}

// Encode 64-bit LOCK 0x0F atomic memory ops (lock xadd 0xC1, lock cmpxchg 0xB1).
func xaEncLock0fRaw(opc2 any, r any, base any, disp any, acc any) any {
	rex := xaRex(1, xaRegHi(r), 0, xaRegHi(base))
	rl := xaRegLo(r)
	bl := xaRegLo(base)
	a1 := alCons(xaPk4(240, rex, 15, opc2), acc)
	return xaEncMemTailRaw(rl, bl, disp, a1)
}

// Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail).
func xaEncLockxchgRaw(r any, base any, disp any, acc any) any {
	rex := xaRex(1, xaRegHi(r), 0, xaRegHi(base))
	rl := xaRegLo(r)
	bl := xaRegLo(base)
	a1 := alCons(xaPk3(240, rex, 135), acc)
	return xaEncMemTailRaw(rl, bl, disp, a1)
}

// Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]).
func xaEncMovzxMemRaw(r any, base any, disp any, acc any) any {
	rex := xaRex(1, xaRegHi(r), 0, xaRegHi(base))
	rl := xaRegLo(r)
	bl := xaRegLo(base)
	hassib := alEqual(bl, 4)
	if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
		return xaEncMz0Raw(rex, xaModrm(0, rl, bl), hassib, acc)
	} else if alTruthy(xaI8Fits(disp)) {
		return xaEncMz8Raw(rex, xaModrm(1, rl, bl), hassib, disp, acc)
	} else {
		return xaEncMz32Raw(rex, xaModrm(2, rl, bl), hassib, disp, acc)
	}
}

// Emit mod=00 encoding for movzx r64, byte ptr [base] with optional rsp/r12 SIB.
func xaEncMz0Raw(rex any, mrm any, hassib any, acc any) any {
	if alTruthy(hassib) {
		return alCons(xaPk5(rex, 15, 182, mrm, 36), acc)
	} else {
		return alCons(xaPk4(rex, 15, 182, mrm), acc)
	}
}

// Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB.
func xaEncMz8Raw(rex any, mrm any, hassib any, disp any, acc any) any {
	if alTruthy(hassib) {
		return alCons(xaPk3(mrm, 36, disp), alCons(xaPk3(rex, 15, 182), acc))
	} else {
		return alCons(xaPk5(rex, 15, 182, mrm, disp), acc)
	}
}

// Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB.
func xaEncMz32Raw(rex any, mrm any, hassib any, disp any, acc any) any {
	d32 := xaChkI32(disp, "mz32")
	a1 := alCons(xaPk3(rex, 15, 182), acc)
	if alTruthy(hassib) {
		return alCons(xaPk2U32(mrm, 36, d32), a1)
	} else {
		return alCons(xaPk1U32(mrm, d32), a1)
	}
}

// Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index.
func xaEncMovzxIdxDispRaw(r any, base any, idx any, disp any, acc any) any {
	if alEqual(idx, 4) {
		panic("x86-64 SIB index cannot be rsp (reg 4)")
	} else {
		rex := xaRex(1, xaRegHi(r), xaRegHi(idx), xaRegHi(base))
		rl := xaRegLo(r)
		bl := xaRegLo(base)
		il := xaRegLo(idx)
		sib := ((il * 8) + bl)
		if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
			return alCons(xaPk5(rex, 15, 182, xaModrm(0, rl, 4), sib), acc)
		} else if alTruthy(xaI8Fits(disp)) {
			return alCons(xaPk3(xaModrm(1, rl, 4), sib, disp), alCons(xaPk3(rex, 15, 182), acc))
		} else {
			d32 := xaChkI32(disp, "mz-idx32")
			return alCons(xaPkU32(d32), alCons(xaPk5(rex, 15, 182, xaModrm(2, rl, 4), sib), acc))
		}
	}
}

// Encode zero-displacement indexed byte load movzx r64, byte ptr [base + idx].
func xaEncMovzxIdxRaw(r any, base any, idx any, acc any) any {
	return xaEncMovzxIdxDispRaw(r, base, idx, 0, acc)
}

// Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3.
func xaEncIdxopDispRaw(w any, opc any, r any, base any, idx any, sc any, disp any, acc any) any {
	if alEqual(idx, 4) {
		panic("x86-64 SIB index cannot be rsp (reg 4)")
	} else {
		_sc := func() any { if ((sc >= 0) && (sc <= 3)) { return sc }; return func() any { panic(alCat("Invalid SIB scale log2: ", alStr(sc))) }() }()
		rex := xaRex(w, xaRegHi(r), xaRegHi(idx), xaRegHi(base))
		rl := xaRegLo(r)
		bl := xaRegLo(base)
		il := xaRegLo(idx)
		sib := (((_sc * 64) + (il * 8)) + bl)
		if (alEqual(disp, 0) && (!(alEqual(bl, 5)))) {
			return alCons(xaPk4(rex, opc, xaModrm(0, rl, 4), sib), acc)
		} else if alTruthy(xaI8Fits(disp)) {
			return alCons(xaPk5(rex, opc, xaModrm(1, rl, 4), sib, disp), acc)
		} else {
			d32 := xaChkI32(disp, "idxop-disp32")
			return alCons(xaPkU32(d32), alCons(xaPk4(rex, opc, xaModrm(2, rl, 4), sib), acc))
		}
	}
}

// Encode zero-displacement scaled SIB indexed load/store/lea.
func xaEncIdxopRaw(w any, opc any, r any, base any, idx any, sc any, acc any) any {
	return xaEncIdxopDispRaw(w, opc, r, base, idx, sc, 0, acc)
}

// Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b.
func xaEncSetccRaw(cc any, dst any, acc any) any {
	d := xaChkReg16(dst, "setcc")
	opc2 := alWrap((144 + xaCcCode(cc)))
	mrm := xaModrm(3, 0, xaRegLo(d))
	if (d <= 3) {
		return alCons(xaPk3(15, opc2, mrm), acc)
	} else if (d <= 7) {
		return alCons(xaPk4(64, 15, opc2, mrm), acc)
	} else {
		return alCons(xaPk4(65, 15, opc2, mrm), acc)
	}
}

// Encode in-place byte-to-64-bit zero-extension movzx r32, r8 with proper REX for regs 4..15.
func xaEncMovzxRbRaw(dst any, acc any) any {
	d := xaChkReg16(dst, "movzx-rb")
	dl := xaRegLo(d)
	mrm := xaModrm(3, dl, dl)
	if (d <= 3) {
		return alCons(xaPk3(15, 182, mrm), acc)
	} else if (d <= 7) {
		return alCons(xaPk4(64, 15, 182, mrm), acc)
	} else {
		return alCons(xaPk4(69, 15, 182, mrm), acc)
	}
}

// Encode sign-extended 32-bit immediate store to 64-bit memory (REX.W 0xC7 /0 [base+disp], imm32).
func xaEncMovMi64Raw(base any, disp any, imm any, acc any) any {
	b := xaChkReg16(base, "mov-mi64")
	i32 := xaChkI32(imm, "mov-mi64")
	rex := xaRex(1, 0, 0, xaRegHi(b))
	__th_1 := acc
	__th_2 := alCons(xaPk2(rex, 199), __th_1)
	__th_3 := xaEncMemTailRaw(0, xaRegLo(b), disp, __th_2)
	return alCons(xaPkU32(i32), __th_3)
}

// Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]).
func xaEncMovsxRm16Raw(rd any, base any, disp any, acc any) any {
	r := xaChkReg16(rd, "movsx-rm16")
	b := xaChkReg16(base, "movsx-rm16")
	rex := xaRex(1, xaRegHi(r), 0, xaRegHi(b))
	a1 := alCons(xaPk3(rex, 15, 191), acc)
	return xaEncMemTailRaw(xaRegLo(r), xaRegLo(b), disp, a1)
}

// Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16).
func xaEncMovMr16Raw(base any, disp any, rs any, acc any) any {
	b := xaChkReg16(base, "mov-mr16")
	r := xaChkReg16(rs, "mov-mr16")
	rhi := xaRegHi(r)
	bhi := xaRegHi(b)
	a1 := func() any { if ((rhi == 1) || (bhi == 1)) { return alCons(xaPk3(102, xaRex(0, rhi, 0, bhi), 137), acc) }; return alCons(xaPk2(102, 137), acc) }()
	return xaEncMemTailRaw(xaRegLo(r), xaRegLo(b), disp, a1)
}

// Encode 8/16/32-to-64-bit sign-extending register move (0x0F 0xBE / 0x0F 0xBF / 0x63).
func xaEncMovsxRrRaw(wty any, rd any, rs any, acc any) any {
	r := xaChkReg16(rd, "movsx-rr")
	s := xaChkReg16(rs, "movsx-rr")
	rex := xaRex(1, xaRegHi(r), 0, xaRegHi(s))
	mrm := xaModrm(3, xaRegLo(r), xaRegLo(s))
	__xar_case_k := wty
	switch __xar_case_k {
	case 32:
		return alCons(xaPk3(rex, 99, mrm), acc)
	case 16:
		return alCons(xaPk4(rex, 15, 191, mrm), acc)
	case 8:
		return alCons(xaPk4(rex, 15, 190, mrm), acc)
	default:
		panic(alCat("movsx-rr: invalid width: ", alStr(wty)))
	}
}

// Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32).
func xaEncMovGsi64Raw(off any, imm any, acc any) any {
	o32 := xaChkI32(off, "mov-gsi64-off")
	i32 := xaChkI32(imm, "mov-gsi64-imm")
	__th_1 := acc
	__th_2 := alCons(xaPk5(101, 72, 199, 4, 37), __th_1)
	__th_3 := alCons(xaPkU32(o32), __th_2)
	return alCons(xaPkU32(i32), __th_3)
}

// Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM).
func xaEncImulrrRaw(dst any, src any, acc any) any {
	rex := xaRex(1, xaRegHi(dst), 0, xaRegHi(src))
	mrm := xaModrm(3, xaRegLo(dst), xaRegLo(src))
	return alCons(xaPk4(rex, 15, 175, mrm), acc)
}

// Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8).
func xaEncShiftrRaw(op any, dst any, cnt any, acc any) any {
	rex := xaRex(1, 0, 0, xaRegHi(dst))
	mrm := xaModrm(3, xaShiftExt(op), xaRegLo(dst))
	return alCons(xaPk4(rex, 193, mrm, cnt), acc)
}

// Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv).
func xaEncUnaryRaw(op any, dst any, acc any) any {
	rex := xaRex(1, 0, 0, xaRegHi(dst))
	mrm := xaModrm(3, xaUnaryExt(op), xaRegLo(dst))
	return alCons(xaPk3(rex, 247, mrm), acc)
}

// Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise.
func xaEncTestriRaw(dst any, imm any, acc any) any {
	if ((imm >= 0) && (imm <= 127)) {
		return xaEncTestri8Raw(dst, imm, acc)
	} else {
		rex := xaRex(1, 0, 0, xaRegHi(dst))
		mrm := xaModrm(3, 0, xaRegLo(dst))
		return alCons(xaPk3U32(rex, 247, mrm, xaChkI32(imm, "test-ri")), acc)
	}
}

// Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b).
func xaEncTestri8Raw(dst any, imm any, acc any) any {
	if (dst == 0) {
		return alCons(xaPk2(168, imm), acc)
	} else if (dst <= 3) {
		return alCons(xaPk3(246, xaModrm(3, 0, dst), imm), acc)
	} else if (dst <= 7) {
		return alCons(xaPk4(64, 246, xaModrm(3, 0, dst), imm), acc)
	} else {
		return alCons(xaPk4(65, 246, xaModrm(3, 0, xaRegLo(dst)), imm), acc)
	}
}

// Encode 64-bit ALU/cmp r64, imm using 0x83 (sign-extended i8) or 0x81 (i32).
func xaEncAluriRaw(op any, dst any, imm any, acc any) any {
	rex := xaRex(1, 0, 0, xaRegHi(dst))
	mrm := xaModrm(3, xaAluRiExt(op), xaRegLo(dst))
	if alTruthy(xaI8Fits(imm)) {
		return alCons(xaPk4(rex, 131, mrm, imm), acc)
	} else {
		return alCons(xaPk3U32(rex, 129, mrm, xaChkI32(imm, "alu-ri")), acc)
	}
}

// Assembler pass 1: walk an IR stream computing exact section size and recording label virtual addresses.
func xaPass1Loop(insts any, pos any, vbase any, tbl any) any {
	if (insts == nil) {
		return alCons(pos, tbl)
	} else {
		ins := alHead(insts)
		rest := alTail(insts)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			return xaPass1Loop(rest, pos, vbase, xaLblPut(alHead(alTail(ins)), alWrap((vbase + pos)), tbl))
		case 46, 47:
			return xaPass1Loop(rest, alWrap((pos + 8)), vbase, tbl)
		case 48:
			return xaPass1Loop(rest, alWrap((pos + alLen(alHead(alTail(ins))))), vbase, tbl)
		case 49:
			return xaPass1Loop(rest, alWrap((pos + alHead(alTail(ins)))), vbase, tbl)
		case 50:
			return xaPass1Loop(rest, alWrap((pos + xaAlign8Pad(pos))), vbase, tbl)
		default:
			return xaPass1Loop(rest, alWrap((pos + xaInstSize(ins, pos))), vbase, tbl)
		}
	}
}

// Use one chunk for common data words. The generic encoder handles arbitrary-precision integers.
func xaPushDataU64Raw(n any, acc any) any {
	if alEq(n, 0) {
		return alCons(-8, acc)
	} else if ((n >= -1152921504606846976) && (n <= 1152921504606846975)) {
		return alCons(bytesU64(n), acc)
	} else {
		return xaPushU64Raw(n, acc)
	}
}

// Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word.
func xaPass2RawLoop(insts any, pos any, vbase any, lbls any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		rest := alTail(insts)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			return xaPass2RawLoop(rest, pos, vbase, lbls, acc)
		case 46:
			return xaPass2RawLoop(rest, alWrap((pos + 8)), vbase, lbls, xaPushDataU64Raw(alHead(alTail(ins)), acc))
		case 47:
			return xaPass2RawLoop(
				rest,
				alWrap((pos + 8)),
				vbase,
				lbls,
				xaPushDataU64Raw(xaLookupLabel(alHead(alTail(ins)), lbls), acc),
			)
		case 48:
			s := alHead(alTail(ins))
			n := alLen(s)
			return xaPass2RawLoop(
				rest,
				alWrap((pos + n)),
				vbase,
				lbls,
				func() any { if (n == 0) { return acc }; return alCons(s, acc) }(),
			)
		case 49:
			n := alHead(alTail(ins))
			return xaPass2RawLoop(rest, alWrap((pos + n)), vbase, lbls, xaPushZerosRaw(n, acc))
		case 50:
			pad := xaAlign8Pad(pos)
			return xaPass2RawLoop(
				rest,
				alWrap((pos + pad)),
				vbase,
				lbls,
				xaPushZerosRaw(xaAlign8Pad(alWrap((vbase + pos))), acc),
			)
		default:
			sz := xaInstSize(ins, pos)
			va := alWrap((vbase + pos))
			nacc := xaEncInstRaw(ins, va, lbls, acc)
			return xaPass2RawLoop(rest, alWrap((pos + sz)), vbase, lbls, nacc)
		}
	}
}

// Round a byte offset up to the next 4096-byte Linux ELF page boundary.
func xaPageAlign(n any) any {
	rem := alMod(n, 4096)
	if alEqual(rem, 0) {
		return n
	} else {
		diff := (4096 - rem)
		return (n + diff)
	}
}

// Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64.
func xaPushElfEhdrPhnumRaw(entry any, phnum any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaPk4(127, 69, 76, 70), __th_1)
	__th_3 := alCons(xaPk4(2, 1, 1, 0), __th_2)
	__th_4 := alCons(-8, __th_3)
	__th_5 := alCons(xaPk4(2, 0, 62, 0), __th_4)
	__th_6 := alCons(xaPk4(1, 0, 0, 0), __th_5)
	__th_7 := xaPushU64Raw(entry, __th_6)
	__th_8 := xaPushU64Raw(64, __th_7)
	__th_9 := alCons(-12, __th_8)
	__th_10 := alCons(xaPk4(64, 0, 56, 0), __th_9)
	__th_11 := alCons(xaPkU32(phnum), __th_10)
	return alCons(-4, __th_11)
}

// Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64, 2 PHDRs).
func xaPushElfEhdrRaw(entry any, acc any) any {
	return xaPushElfEhdrPhnumRaw(entry, 2, acc)
}

// First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note.
func xaElfAirJitCodeOff() any {
	return 272
}

// Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
// (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
// AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
func xaPushAirJitNoteRaw(vbase any, desc any, acc any) any {
	if (!(stringp(desc) && (alLen(desc) == 15))) {
		panic("AIR JIT ELF note descriptor must be a 15-byte string")
	} else {
		nva := (vbase + 232)
		__th_1 := acc
		__th_2 := alCons(xaPkU32(4), __th_1)
		__th_3 := alCons(xaPkU32(4), __th_2)
		__th_4 := xaPushU64Raw(232, __th_3)
		__th_5 := xaPushU64Raw(nva, __th_4)
		__th_6 := xaPushU64Raw(nva, __th_5)
		__th_7 := xaPushU64Raw(40, __th_6)
		__th_8 := xaPushU64Raw(40, __th_7)
		__th_9 := xaPushU64Raw(4, __th_8)
		__th_10 := alCons(xaPkU32(12), __th_9)
		__th_11 := alCons(xaPkU32(16), __th_10)
		__th_12 := alCons(xaPkU32(1095324161), __th_11)
		__th_13 := alCons(alCat("ALIEN_", "AIR_1"), __th_12)
		__th_14 := alCons(-1, __th_13)
		__th_15 := alCons(desc, __th_14)
		return alCons(-1, __th_15)
	}
}

// Emit one 56-byte PT_LOAD ELF64 program header with 4096-byte page alignment.
func xaPushElfPhdrRaw(flags any, off any, vaddr any, filesz any, memsz any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaPkU32(1), __th_1)
	__th_3 := alCons(xaPkU32(flags), __th_2)
	__th_4 := xaPushU64Raw(off, __th_3)
	__th_5 := xaPushU64Raw(vaddr, __th_4)
	__th_6 := xaPushU64Raw(vaddr, __th_5)
	__th_7 := xaPushU64Raw(filesz, __th_6)
	__th_8 := xaPushU64Raw(memsz, __th_7)
	return xaPushU64Raw(4096, __th_8)
}

// Return the non-negative magnitude of an integer for branch-relaxation distance bounds.
func xaAbsVal(n any) any {
	if (n < 0) {
		return (0 - n)
	} else {
		return n
	}
}

// Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count.
func xaPass1AlignLoop(insts any, pos any, vbase any, acnt any, tbl any) any {
	if (insts == nil) {
		return alCons(pos, tbl)
	} else {
		ins := alHead(insts)
		op := alHead(ins)
		if (op == 0) {
			return xaPass1AlignLoop(
				alTail(insts),
				pos,
				vbase,
				acnt,
				xaLblPut(nth(1, ins), alCons(alWrap((vbase + pos)), acnt), tbl),
			)
		} else {
			sz := xaInstSize(ins, pos)
			if ((op == 51) || (op == 50)) {
				return xaPass1AlignLoop(alTail(insts), alWrap((pos + sz)), vbase, alWrap((acnt + 1)), tbl)
			} else {
				return xaPass1AlignLoop(alTail(insts), alWrap((pos + sz)), vbase, acnt, tbl)
			}
		}
	}
}

// Conservatively prove a branch fits in rel8 even if intervening align directives add up to 15 bytes each.
func xaCanShortBrP(lbl any, va any, acnt any, tbl any) any {
	info := xaSbGetVal(lbl, tbl)
	if (info == nil) {
		return nil
	} else {
		dstva := alHead(info)
		dstac := alTail(info)
		delta := alWrap((alWrap((dstva - va)) - 2))
		dist := xaAbsVal(delta)
		ddelta := alWrap((dstac - acnt))
		dac := xaAbsVal(ddelta)
		pad := alWrap((dac * 15))
		return (alWrap((dist + pad)) <= 120)
	}
}

// Single-pass branch relaxation: shrink qualifying jmp/jcc to 2-byte short forms while recording final label vaddrs.
func xaRelaxPass1Loop(insts any, oldp any, newp any, vbase any, acnt any, tbla any, tbl1 any, acc any) any {
	if (insts == nil) {
		return []any{newp, tbl1, reverse(acc)}
	} else {
		ins := alHead(insts)
		op := alHead(ins)
		if (op == 0) {
			return xaRelaxPass1Loop(
				alTail(insts),
				oldp,
				newp,
				vbase,
				acnt,
				tbla,
				xaLblPut(nth(1, ins), alWrap((vbase + newp)), tbl1),
				alCons(ins, acc),
			)
		} else if (op == 51) {
			return xaRelaxP1Align16(ins, alTail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
		} else if (op == 50) {
			return xaRelaxP1Align8(ins, alTail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
		} else {
			va := alWrap((vbase + oldp))
			if ((op == 5) && alTruthy(xaCanShortBrP(nth(2, ins), va, acnt, tbla))) {
				return xaRelaxPass1Loop(
					alTail(insts),
					alWrap((oldp + 6)),
					alWrap((newp + 2)),
					vbase,
					acnt,
					tbla,
					tbl1,
					alCons([]any{6, nth(1, ins), nth(2, ins)}, acc),
				)
			} else if ((op == 7) && alTruthy(xaCanShortBrP(nth(1, ins), va, acnt, tbla))) {
				return xaRelaxPass1Loop(
					alTail(insts),
					alWrap((oldp + 5)),
					alWrap((newp + 2)),
					vbase,
					acnt,
					tbla,
					tbl1,
					alCons([]any{8, nth(1, ins)}, acc),
				)
			} else {
				sz := xaInstSize(ins, oldp)
				return xaRelaxPass1Loop(
					alTail(insts),
					alWrap((oldp + sz)),
					alWrap((newp + sz)),
					vbase,
					acnt,
					tbla,
					tbl1,
					alCons(ins, acc),
				)
			}
		}
	}
}

// Track old vs relaxed 16-byte alignment padding deltas during branch relaxation.
func xaRelaxP1Align16(ins any, rem any, oldp any, newp any, vbase any, acnt any, tbla any, tbl1 any, acc any) any {
	osz := xaAlign16Pad(oldp)
	nsz := xaAlign16Pad(newp)
	return xaRelaxPass1Loop(
		rem,
		alWrap((oldp + osz)),
		alWrap((newp + nsz)),
		vbase,
		alWrap((acnt + 1)),
		tbla,
		tbl1,
		alCons(ins, acc),
	)
}

// Track old vs relaxed 8-byte alignment padding deltas during branch relaxation.
func xaRelaxP1Align8(ins any, rem any, oldp any, newp any, vbase any, acnt any, tbla any, tbl1 any, acc any) any {
	osz := xaAlign8Pad(oldp)
	nsz := xaAlign8Pad(newp)
	return xaRelaxPass1Loop(
		rem,
		alWrap((oldp + osz)),
		alWrap((newp + nsz)),
		vbase,
		alWrap((acnt + 1)),
		tbla,
		tbl1,
		alCons(ins, acc),
	)
}

// Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR.
func xaRelaxCodeChunk(insts any, startpos any, vbase any, seedtbl any) any {
	ninsts := xaNormInsts(insts)
	p1a := xaPass1AlignLoop(ninsts, startpos, vbase, 0, nil)
	return xaRelaxPass1Loop(ninsts, startpos, startpos, vbase, 0, alTail(p1a), seedtbl, nil)
}

// Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000.
func xaEmitElfCore(codeinsts any, datainsts any, bsssize any) any {
	vbase := 4194304
	codeoff := 176
	rel := xaRelaxCodeChunk(codeinsts, codeoff, vbase, nil)
	codeend := alHead(rel)
	tbl1 := nth(1, rel)
	rcode := nth(2, rel)
	dnorm := xaNormInsts(datainsts)
	dataoff := xaPageAlign(codeend)
	datavaddr := (vbase + dataoff)
	p1d := xaPass1Loop(dnorm, 0, datavaddr, tbl1)
	datasz := alHead(p1d)
	tbl2 := alTail(p1d)
	bsspad := xaAlign8Pad(datasz)
	bssvaddr := ((datavaddr + datasz) + bsspad)
	tbl3 := xaLblPut("xa_bss_base", bssvaddr, tbl2)
	entry := xaLookupLabel("_start", tbl3)
	dmemsz := ((datasz + bsspad) + bsssize)
	r0 := xaPushElfEhdrRaw(entry, nil)
	r1 := xaPushElfPhdrRaw(5, 0, vbase, codeend, codeend, r0)
	r2 := xaPushElfPhdrRaw(6, dataoff, datavaddr, datasz, dmemsz, r1)
	r3 := xaPass2RawLoop(rcode, codeoff, vbase, tbl3, r2)
	padlen := (dataoff - codeend)
	r4 := xaPushZerosRaw(padlen, r3)
	r5 := xaPass2RawLoop(dnorm, 0, datavaddr, tbl3, r4)
	chunks := reverse(r5)
	totbytes := (dataoff + datasz)
	codesz := (codeend - codeoff)
	return []any{chunks, totbytes, codesz, datasz, tbl3}
}

// Assemble a static ELF64 binary by reusing a pre-relaxed runtime prefix chunk for fast incremental builds.
func xaEmitElfPfx(pfx any, ucode any, udata any, bsssize any) any {
	vbase := 4194304
	codeoff := 176
	rtrcode := alHead(pfx)
	rtend := nth(1, pfx)
	rttbl := nth(2, pfx)
	rtdata := nth(3, pfx)
	urel := xaRelaxCodeChunk(ucode, rtend, vbase, rttbl)
	codeend := alHead(urel)
	tbl1 := nth(1, urel)
	urcode := nth(2, urel)
	dataoff := xaPageAlign(codeend)
	datavaddr := (vbase + dataoff)
	p1rd := xaPass1Loop(rtdata, 0, datavaddr, tbl1)
	rtdsz := alHead(p1rd)
	p1ud := xaPass1Loop(udata, rtdsz, datavaddr, alTail(p1rd))
	datasz := alHead(p1ud)
	tbl2 := alTail(p1ud)
	bsspad := xaAlign8Pad(datasz)
	bssvaddr := ((datavaddr + datasz) + bsspad)
	tbl3 := xaLblPut("xa_bss_base", bssvaddr, tbl2)
	entry := xaLookupLabel("_start", tbl3)
	dmemsz := ((datasz + bsspad) + bsssize)
	r0 := xaPushElfEhdrRaw(entry, nil)
	r1 := xaPushElfPhdrRaw(5, 0, vbase, codeend, codeend, r0)
	r2 := xaPushElfPhdrRaw(6, dataoff, datavaddr, datasz, dmemsz, r1)
	r3a := xaPass2RawLoop(rtrcode, codeoff, vbase, tbl3, r2)
	r3 := xaPass2RawLoop(urcode, rtend, vbase, tbl3, r3a)
	padlen := (dataoff - codeend)
	r4 := xaPushZerosRaw(padlen, r3)
	r5a := xaPass2RawLoop(rtdata, 0, datavaddr, tbl3, r4)
	r5 := xaPass2RawLoop(udata, rtdsz, datavaddr, tbl3, r5a)
	chunks := reverse(r5)
	totbytes := (dataoff + datasz)
	return alCons(totbytes, chunks)
}

// Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output.
func xaEmitElfPacked(codeinsts any, datainsts any, bsssize any) any {
	core := xaEmitElfCore(codeinsts, datainsts, bsssize)
	return alCons(nth(1, core), alHead(core))
}

// Seed an assembler label map from an association list of host runtime symbol addresses for JIT linking.
func xaBuildSymTblLoop(alist any, tbl any) any {
	if (alist == nil) {
		return tbl
	} else {
		ent := alHead(alist)
		return xaBuildSymTblLoop(alTail(alist), xaLblPut(alHead(ent), alTail(ent), tbl))
	}
}

// Assemble W^X JIT code+page-aligned data at jitvbase against host symbols, returning entry/globals addresses.
func xaEmitJitPacked(ucode any, udata any, symalist any, jitvbase any) any {
	seedtbl := xaBuildSymTblLoop(symalist, nil)
	urel := xaRelaxCodeChunk(ucode, 0, jitvbase, seedtbl)
	codeend := alHead(urel)
	tbl1 := nth(1, urel)
	urcode := nth(2, urel)
	dnorm := xaNormInsts(udata)
	dataoff := xaPageAlign(codeend)
	datavaddr := (jitvbase + dataoff)
	p1d := xaPass1Loop(dnorm, 0, datavaddr, tbl1)
	datasz := alHead(p1d)
	tbl2 := alTail(p1d)
	initaddr := xaLookupLabel("xa_init_program", tbl2)
	expaddr := xaLookupLabel("xa_exports_table", tbl2)
	gsaddr := xaLookupLabel("xa_user_globals_start", tbl2)
	geaddr := xaLookupLabel("xa_user_globals_end", tbl2)
	r1 := xaPass2RawLoop(urcode, 0, jitvbase, tbl2, nil)
	padlen := (dataoff - codeend)
	r2 := xaPushZerosRaw(padlen, r1)
	r3 := xaPass2RawLoop(dnorm, 0, datavaddr, tbl2, r2)
	chunks := reverse(r3)
	totbytes := (dataoff + datasz)
	return []any{totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks}
}

// Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc).
func xaStreamNew(startpos any, seedtbl any) any {
	return []any{startpos, seedtbl, nil}
}

// Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder.
func xaStreamPushRel5(opc any, lbl any, vaddr any, acc any) any {
	pfx := xaPk1(opc)
	a1 := alCons(pfx, acc)
	nxt := alWrap((vaddr + 5))
	ref := alCons(lbl, nxt)
	return alCons(ref, a1)
}

// Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref.
func xaStreamEncRel5(opc any, lbl any, vaddr any, lbls any, acc any) any {
	dst := xaLblGetVal(lbl, lbls)
	if (dst == nil) {
		return xaStreamPushRel5(opc, lbl, vaddr, acc)
	} else {
		return xaEncRel5Dst(opc, lbl, dst, vaddr, acc)
	}
}

// Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder.
func xaStreamPushJcc(cc any, lbl any, vaddr any, acc any) any {
	ccnum := xaCcCode(cc)
	opc2 := alWrap((128 + ccnum))
	pfx := xaPk2(15, opc2)
	a1 := alCons(pfx, acc)
	nxt := alWrap((vaddr + 6))
	ref := alCons(lbl, nxt)
	return alCons(ref, a1)
}

// Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref.
func xaStreamEncJcc(cc any, lbl any, vaddr any, lbls any, acc any) any {
	dst := xaLblGetVal(lbl, lbls)
	if (dst == nil) {
		return xaStreamPushJcc(cc, lbl, vaddr, acc)
	} else {
		return xaEncJccDst(cc, lbl, dst, vaddr, acc)
	}
}

// Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder.
func xaStreamPushRipop(opc any, r any, lbl any, vaddr any, acc any) any {
	rex := xaRexW1(xaRegHi(r), 0)
	mrm := xaModrm(0, xaRegLo(r), 5)
	pfx := (216172782113783808 | (rex | (alWrap(alShl(opc, 8)) | alWrap(alShl(mrm, 16)))))
	a1 := alCons(pfx, acc)
	nxt := alWrap((vaddr + 7))
	ref := alCons(lbl, nxt)
	return alCons(ref, a1)
}

// Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref.
func xaStreamEncRipop(opc any, r any, lbl any, vaddr any, lbls any, acc any) any {
	dst := xaLblGetVal(lbl, lbls)
	if (dst == nil) {
		return xaStreamPushRipop(opc, r, lbl, vaddr, acc)
	} else {
		return xaEncRipopDst(opc, r, lbl, dst, vaddr, acc)
	}
}

// Streaming pass-2 instruction encoder deferring forward rel32/RIP references as patch pairs.
func xaStreamEncInst(ins any, vaddr any, lbls any, acc any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 7:
		return xaStreamEncRel5(233, nth(1, ins), vaddr, lbls, acc)
	case 9:
		return xaStreamEncRel5(232, nth(1, ins), vaddr, lbls, acc)
	case 5:
		return xaStreamEncJcc(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 15:
		return xaStreamEncRipop(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 16:
		return xaStreamEncRipop(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
	case 17:
		return xaStreamEncRipop(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
	default:
		return xaEncInstRaw(ins, vaddr, lbls, acc)
	}
}

// Tail-recursively encode one relaxed IR chunk in streaming mode onto the shared chunk accumulator.
func xaStreamPass2Loop(insts any, pos any, vbase any, lbls any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		va := alWrap((vbase + pos))
		nacc := xaStreamEncInst(ins, va, lbls, acc)
		return xaStreamPass2Loop(alTail(insts), alWrap((pos + sz)), vbase, lbls, nacc)
	}
}

// Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
// cons pair) for allocation-free short-branch checks.
func xaPackPosAcnt(pos any, acnt any) any {
	if ((pos >= 0) && (pos < 1099511627776) && (acnt >= 0) && (acnt < 1048576)) {
		return (alWrap(alShl(pos, 20)) | acnt)
	} else {
		return alCons(pos, acnt)
	}
}

// Conservatively tests whether a branch can relax to a 2-byte `rel8` encoding, adding 15 bytes per
// intervening align directive and requiring total distance <= 120.
func xaCanShortBrPosP(lbl any, pos any, acnt any, tbl any) any {
	info := xaLblGetVal(lbl, tbl)
	if (info == nil) {
		return nil
	} else {
		dstp := func() any { if pairp(info) { return alHead(info) }; return alShr(info, 20) }()
		dstac := func() any { if pairp(info) { return alTail(info) }; return (info & 1048575) }()
		delta := alWrap((alWrap((dstp - pos)) - 2))
		dist := func() any { if (delta < 0) { return alWrap((0 - delta)) }; return delta }()
		ddelta := alWrap((dstac - acnt))
		dac := func() any { if (ddelta < 0) { return alWrap((0 - ddelta)) }; return ddelta }()
		pad := alWrap((dac * 15))
		return (alWrap((dist + pad)) <= 120)
	}
}

// Fused pass-1 scan over one function's numeric IR that sizes instructions and records compact label,
// relaxable-branch, and align events in 5 registers (`meta` packs hasbr|acnt<<1|nlbls<<21); returns `nil`
// if symbolic opcodes require normalization.
func xaStreamPass1AlignFn(insts any, pos any, run any, evts any, meta any) any {
	if (insts == nil) {
		return []any{pos, run, evts, alShr(meta, 21), (!((meta & 1) == 0))}
	} else {
		ins := alHead(insts)
		rest := alTail(insts)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			lbl := alHead(alTail(ins))
			pa := xaPackPosAcnt(pos, (alShr(meta, 1) & 1048575))
			return xaStreamPass1AlignFn(
				rest,
				pos,
				0,
				alCons(alCons(alWrap(alShl(run, 6)), alCons(pa, lbl)), evts),
				alWrap((meta + 2097152)),
			)
		case 1:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 3)), alWrap((run + 3)), evts, meta)
		case 2, 14:
			t1 := alTail(ins)
			t2 := alTail(t1)
			bl := (alHead(t2) & 7)
			disp := alHead(alTail(t2))
			sib := func() any { if (bl == 4) { return 1 }; return 0 }()
			sz := func() any {
				if ((disp == 0) && (!(bl == 5))) {
					return alWrap((3 + sib))
				} else if ((disp >= -128) && (disp <= 127)) {
					return alWrap((4 + sib))
				} else {
					return alWrap((7 + sib))
				}
			}()
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 3, 39:
			t1 := alTail(ins)
			bl := (alHead(t1) & 7)
			disp := alHead(alTail(t1))
			sib := func() any { if (bl == 4) { return 1 }; return 0 }()
			sz := func() any {
				if ((disp == 0) && (!(bl == 5))) {
					return alWrap((3 + sib))
				} else if ((disp >= -128) && (disp <= 127)) {
					return alWrap((4 + sib))
				} else {
					return alWrap((7 + sib))
				}
			}()
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 4:
			t1 := alTail(ins)
			sz := xaMovriSize(alHead(t1), alHead(alTail(t1)))
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 5:
			lbl := alHead(alTail(alTail(ins)))
			pa := xaPackPosAcnt(pos, (alShr(meta, 1) & 1048575))
			return xaStreamPass1AlignFn(
				rest,
				alWrap((pos + 6)),
				0,
				alCons(alCons((alWrap(alShl(run, 6)) | 5), alCons(pa, lbl)), evts),
				(meta | 1),
			)
		case 6, 8, 52, 53, 54, 68, 75:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 2)), alWrap((run + 2)), evts, meta)
		case 7:
			lbl := alHead(alTail(ins))
			pa := xaPackPosAcnt(pos, (alShr(meta, 1) & 1048575))
			return xaStreamPass1AlignFn(
				rest,
				alWrap((pos + 5)),
				0,
				alCons(alCons((alWrap(alShl(run, 6)) | 7), alCons(pa, lbl)), evts),
				(meta | 1),
			)
		case 9, 69, 79, 80, 92, 93:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 5)), alWrap((run + 5)), evts, meta)
		case 10, 11, 12, 31, 32, 33:
			imm := alHead(alTail(alTail(ins)))
			sz := func() any { if ((imm >= -128) && (imm <= 127)) { return 4 }; return 7 }()
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 13:
			t1 := alTail(ins)
			sz := xaTestriSize(alHead(t1), alHead(alTail(t1)))
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 15, 16, 17:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 7)), alWrap((run + 7)), evts, meta)
		case 18, 19:
			sz := func() any { if (alHead(alTail(ins)) >= 8) { return 2 }; return 1 }()
			return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
		case 21:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 1)), alWrap((run + 1)), evts, meta)
		case 22, 23, 24, 25, 26, 27, 28, 29, 30:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 3)), alWrap((run + 3)), evts, meta)
		case 34, 35, 36, 37, 76, 78, 139:
			return xaStreamPass1AlignFn(rest, alWrap((pos + 4)), alWrap((run + 4)), evts, meta)
		case 51:
			return xaStreamPass1AlignFn(
				rest,
				alWrap((pos + xaAlign16Pad(pos))),
				0,
				alCons((alWrap(alShl(run, 6)) | 51), evts),
				alWrap((meta + 2)),
			)
		case 50:
			return xaStreamPass1AlignFn(
				rest,
				alWrap((pos + xaAlign8Pad(pos))),
				0,
				alCons((alWrap(alShl(run, 6)) | 50), evts),
				alWrap((meta + 2)),
			)
		default:
			if numberp(op) {
				sz := xaInstSize(ins, pos)
				return xaStreamPass1AlignFn(rest, alWrap((pos + sz)), alWrap((run + sz)), evts, meta)
			} else {
				return nil
			}
		}
	}
}

// Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels).
func xaBuildTblaMap(fevts any, tbl any) any {
	if (fevts == nil) {
		return tbl
	} else {
		ev := alHead(fevts)
		if (pairp(ev) && ((alHead(ev) & 63) == 0)) {
			pl := alTail(ev)
			return xaBuildTblaMap(alTail(fevts), alPut(tbl, alTail(pl), alHead(pl)))
		} else {
			return xaBuildTblaMap(alTail(fevts), tbl)
		}
	}
}

// Builds an alist of `(lbl . packed (pos, acnt))` from compact pass-1 events for branch relaxation (<=8 labels).
func xaBuildTblaAlist(fevts any, tbl any) any {
	if (fevts == nil) {
		return tbl
	} else {
		ev := alHead(fevts)
		if (pairp(ev) && ((alHead(ev) & 63) == 0)) {
			pl := alTail(ev)
			return xaBuildTblaAlist(alTail(fevts), alCons(alCons(alTail(pl), alHead(pl)), tbl))
		} else {
			return xaBuildTblaAlist(alTail(fevts), tbl)
		}
	}
}

// Commits final global and local label virtual addresses directly from compact pass-1 events when a function has no relaxable branches.
func xaApplyEvtsNobr(fevts any, vbase any, usemap any, gtbl any, ltbl any) any {
	if (fevts == nil) {
		return alCons(gtbl, ltbl)
	} else {
		ev := alHead(fevts)
		if (pairp(ev) && ((alHead(ev) & 63) == 0)) {
			pl := alTail(ev)
			pa := alHead(pl)
			lbl := alTail(pl)
			pos := func() any { if pairp(pa) { return alHead(pa) }; return alShr(pa, 20) }()
			addr := alWrap((vbase + pos))
			if numberp(lbl) {
				return xaApplyEvtsNobr(
					alTail(fevts),
					vbase,
					usemap,
					gtbl,
					func() any { if alTruthy(usemap) { return alPut(ltbl, lbl, addr) }; return alCons(alCons(lbl, addr), ltbl) }(),
				)
			} else {
				return xaApplyEvtsNobr(
					alTail(fevts),
					vbase,
					usemap,
					alPut(func() any { if (gtbl == nil) { return map[any]any{} }; return gtbl }(), lbl, addr),
					ltbl,
				)
			}
		} else {
			return xaApplyEvtsNobr(alTail(fevts), vbase, usemap, gtbl, ltbl)
		}
	}
}

// Relax and stream-encode a top-level IR chunk, updating position, global labels, and chunk accumulator.
func xaStreamAddIr(insts any, vbase any, sst any) any {
	return xaStreamAddFnIr(insts, vbase, sst)
}

// Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
// align padding and label addresses, and record per-branch short flags.
func xaRelaxFnEvents(evts any, newp any, vbase any, tbla any, usemap any, gtbl any, ltbl any, brflags any) any {
	if (evts == nil) {
		return []any{newp, gtbl, ltbl, reverse(brflags)}
	} else {
		ev := alHead(evts)
		rest := alTail(evts)
		if pairp(ev) {
			hdr := alHead(ev)
			op := (hdr & 63)
			p0 := alWrap((newp + alShr(hdr, 6)))
			pl := alTail(ev)
			pa := alHead(pl)
			lbl := alTail(pl)
			__xar_case_k := op
			switch __xar_case_k {
			case 0:
				addr := alWrap((vbase + p0))
				if numberp(lbl) {
					return xaRelaxFnEvents(
						rest,
						p0,
						vbase,
						tbla,
						usemap,
						gtbl,
						func() any { if alTruthy(usemap) { return alPut(ltbl, lbl, addr) }; return alCons(alCons(lbl, addr), ltbl) }(),
						brflags,
					)
				} else {
					return xaRelaxFnEvents(
						rest,
						p0,
						vbase,
						tbla,
						usemap,
						alPut(func() any { if (gtbl == nil) { return map[any]any{} }; return gtbl }(), lbl, addr),
						ltbl,
						brflags,
					)
				}
			case 5:
				oldp := func() any { if pairp(pa) { return alHead(pa) }; return alShr(pa, 20) }()
				acnt := func() any { if pairp(pa) { return alTail(pa) }; return (pa & 1048575) }()
				if alTruthy(xaCanShortBrPosP(lbl, oldp, acnt, tbla)) {
					return xaRelaxFnEvents(rest, alWrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, alCons(true, brflags))
				} else {
					return xaRelaxFnEvents(rest, alWrap((p0 + 6)), vbase, tbla, usemap, gtbl, ltbl, alCons(nil, brflags))
				}
			default:
				oldp := func() any { if pairp(pa) { return alHead(pa) }; return alShr(pa, 20) }()
				acnt := func() any { if pairp(pa) { return alTail(pa) }; return (pa & 1048575) }()
				if alTruthy(xaCanShortBrPosP(lbl, oldp, acnt, tbla)) {
					return xaRelaxFnEvents(rest, alWrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, alCons(true, brflags))
				} else {
					return xaRelaxFnEvents(rest, alWrap((p0 + 5)), vbase, tbla, usemap, gtbl, ltbl, alCons(nil, brflags))
				}
			}
		} else {
			op := (ev & 63)
			p0 := alWrap((newp + alShr(ev, 6)))
			if (op == 51) {
				return xaRelaxFnEvents(rest, alWrap((p0 + xaAlign16Pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)
			} else {
				return xaRelaxFnEvents(rest, alWrap((p0 + xaAlign8Pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)
			}
		}
	}
}

// Per-function streaming encoder routing numeric local labels to ltbl and named labels to gtbl.
func xaStreamFnEncInst(ins any, vaddr any, gtbl any, ltbl any, acc any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 7:
		lbl := nth(1, ins)
		return xaStreamEncRel5(
			233,
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 9:
		lbl := nth(1, ins)
		return xaStreamEncRel5(
			232,
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 5:
		lbl := nth(2, ins)
		return xaStreamEncJcc(
			nth(1, ins),
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 15:
		lbl := nth(2, ins)
		return xaStreamEncRipop(
			141,
			nth(1, ins),
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 16:
		lbl := nth(2, ins)
		return xaStreamEncRipop(
			139,
			nth(1, ins),
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 17:
		lbl := nth(1, ins)
		return xaStreamEncRipop(
			137,
			nth(2, ins),
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 6:
		lbl := nth(2, ins)
		return xaEncJccsRaw(
			nth(1, ins),
			lbl,
			vaddr,
			func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
			acc,
		)
	case 8:
		lbl := nth(1, ins)
		return xaEncJmpsRawTo(lbl, vaddr, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc)
	case 47:
		lbl := nth(1, ins)
		return xaEncInstRaw(ins, vaddr, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc)
	default:
		return xaEncInstRaw(ins, vaddr, gtbl, acc)
	}
}

// 6-register direct self-TCO pass-2 encoder for one function's relaxed IR (valid whenever `vbase` is 16-byte aligned).
// Inlines the hot `memop`/`movri`/`aluri`/`testri` encoders to eliminate mutual tail-call frame churn.
func xaStreamFnPass2Loop(insts any, va any, gtbl any, ltbl any, brflags any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		rest := alTail(insts)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			return xaStreamFnPass2Loop(rest, va, gtbl, ltbl, brflags, acc)
		case 1:
			t1 := alTail(ins)
			dst := alHead(t1)
			src := alHead(alTail(t1))
			rex := xaRexW1(xaRegHi(src), xaRegHi(dst))
			mrm := xaModrm(3, xaRegLo(src), xaRegLo(dst))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 3)),
				gtbl,
				ltbl,
				brflags,
				alCons((216172782113818880 | (rex | alWrap(alShl(mrm, 16)))), acc),
			)
		case 2, 14:
			t1 := alTail(ins)
			t2 := alTail(t1)
			r := alHead(t1)
			base := alHead(t2)
			disp := alHead(alTail(t2))
			opc8 := func() any { if (op == 2) { return 35584 }; return 36096 }()
			hdr := (xaRexW1(xaRegHi(r), xaRegHi(base)) | opc8)
			rl := xaRegLo(r)
			bl := xaRegLo(base)
			hassib := (bl == 4)
			if ((disp == 0) && (!(bl == 5))) {
				h3 := (hdr | alWrap(alShl(xaModrm(0, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376755691520 | h3), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 3)),
						gtbl,
						ltbl,
						brflags,
						alCons((216172782113783808 | h3), acc),
					)
				}
			} else if ((disp >= -128) && (disp <= 127)) {
				h3 := (hdr | alWrap(alShl(xaModrm(1, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 5)),
						gtbl,
						ltbl,
						brflags,
						alCons((360287970793619456 | (h3 | alWrap(alShl((disp & 255), 32)))), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376151711744 | (h3 | alWrap(alShl((disp & 255), 24)))), acc),
					)
				}
			} else {
				d32 := (xaChkI32(disp, "mem32") & 4294967295)
				h3 := (hdr | alWrap(alShl(xaModrm(2, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 8)),
						gtbl,
						ltbl,
						brflags,
						alCons((360287970189639716 | alWrap(alShl(d32, 8))), alCons((216172782113783808 | h3), acc)),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 7)),
						gtbl,
						ltbl,
						brflags,
						alCons((504403158265495552 | (h3 | alWrap(alShl(d32, 24)))), acc),
					)
				}
			}
		case 3, 39:
			t1 := alTail(ins)
			t2 := alTail(t1)
			base := alHead(t1)
			disp := alHead(t2)
			r := alHead(alTail(t2))
			is3 := (op == 3)
			opc8 := func() any { if alTruthy(is3) { return 35072 }; return 34816 }()
			hdr := (xaRexRb(func() any { if alTruthy(is3) { return 1 }; return 0 }(), xaRegHi(r), xaRegHi(base)) | opc8)
			rl := xaRegLo(r)
			bl := xaRegLo(base)
			hassib := (bl == 4)
			if ((disp == 0) && (!(bl == 5))) {
				h3 := (hdr | alWrap(alShl(xaModrm(0, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376755691520 | h3), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 3)),
						gtbl,
						ltbl,
						brflags,
						alCons((216172782113783808 | h3), acc),
					)
				}
			} else if ((disp >= -128) && (disp <= 127)) {
				h3 := (hdr | alWrap(alShl(xaModrm(1, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 5)),
						gtbl,
						ltbl,
						brflags,
						alCons((360287970793619456 | (h3 | alWrap(alShl((disp & 255), 32)))), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376151711744 | (h3 | alWrap(alShl((disp & 255), 24)))), acc),
					)
				}
			} else {
				d32 := (xaChkI32(disp, "mem32") & 4294967295)
				h3 := (hdr | alWrap(alShl(xaModrm(2, rl, bl), 16)))
				if alTruthy(hassib) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 8)),
						gtbl,
						ltbl,
						brflags,
						alCons((360287970189639716 | alWrap(alShl(d32, 8))), alCons((216172782113783808 | h3), acc)),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 7)),
						gtbl,
						ltbl,
						brflags,
						alCons((504403158265495552 | (h3 | alWrap(alShl(d32, 24)))), acc),
					)
				}
			}
		case 4:
			t1 := alTail(ins)
			dst := alHead(t1)
			imm := alHead(alTail(t1))
			hi := xaRegHi(dst)
			dlo := xaRegLo(dst)
			if alTruthy(xaU32Fits(imm)) {
				opb := alWrap((184 + dlo))
				if (hi == 1) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 6)),
						gtbl,
						ltbl,
						brflags,
						alCons((432345564227567681 | (alWrap(alShl(opb, 8)) | alWrap(alShl(imm, 16)))), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 5)),
						gtbl,
						ltbl,
						brflags,
						alCons((360287970189639680 | (opb | alWrap(alShl(imm, 8)))), acc),
					)
				}
			} else {
				rex := xaRexB(hi)
				if alTruthy(xaI32Fits(imm)) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 7)),
						gtbl,
						ltbl,
						brflags,
						alCons((504403158265546496 | (rex | (alWrap(alShl(xaModrm(3, 0, dlo), 16)) | alWrap(alShl((imm & 4294967295), 24))))), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 10)),
						gtbl,
						ltbl,
						brflags,
						xaPushU64Raw(imm, alCons(xaPk2(rex, alWrap((184 + dlo))), acc)),
					)
				}
			}
		case 5:
			t1 := alTail(ins)
			cc := alHead(t1)
			lbl := alHead(alTail(t1))
			issh := alAnd(pairp(brflags), func() any { return alHead(brflags) })
			nbr := func() any { if pairp(brflags) { return alTail(brflags) }; return nil }()
			if alTruthy(issh) {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 2)),
					gtbl,
					ltbl,
					nbr,
					xaEncJccsRaw(cc, lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			} else {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 6)),
					gtbl,
					ltbl,
					nbr,
					xaStreamEncJcc(cc, lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			}
		case 6:
			t1 := alTail(ins)
			cc := alHead(t1)
			lbl := alHead(alTail(t1))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 2)),
				gtbl,
				ltbl,
				brflags,
				xaEncJccsRaw(cc, lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
			)
		case 7:
			lbl := alHead(alTail(ins))
			issh := alAnd(pairp(brflags), func() any { return alHead(brflags) })
			nbr := func() any { if pairp(brflags) { return alTail(brflags) }; return nil }()
			if alTruthy(issh) {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 2)),
					gtbl,
					ltbl,
					nbr,
					xaEncJmpsRawTo(lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			} else {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 5)),
					gtbl,
					ltbl,
					nbr,
					xaStreamEncRel5(
						233,
						lbl,
						va,
						func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
						acc,
					),
				)
			}
		case 8:
			lbl := alHead(alTail(ins))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 2)),
				gtbl,
				ltbl,
				brflags,
				xaEncJmpsRawTo(lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
			)
		case 9:
			lbl := alHead(alTail(ins))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 5)),
				gtbl,
				ltbl,
				brflags,
				xaStreamEncRel5(
					232,
					lbl,
					va,
					func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
					acc,
				),
			)
		case 10, 11, 12, 31, 32, 33:
			t1 := alTail(ins)
			dst := alHead(t1)
			imm := alHead(alTail(t1))
			rex := xaRexB(xaRegHi(dst))
			mrm := xaModrm(3, xaAluRiExt(op), xaRegLo(dst))
			if ((imm >= -128) && (imm <= 127)) {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 4)),
					gtbl,
					ltbl,
					brflags,
					alCons((288230376151745280 | (rex | (alWrap(alShl(mrm, 16)) | alWrap(alShl((imm & 255), 24))))), acc),
				)
			} else {
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 7)),
					gtbl,
					ltbl,
					brflags,
					alCons((504403158265528576 | (rex | (alWrap(alShl(mrm, 16)) | alWrap(alShl((xaChkI32(imm, "alu-ri") & 4294967295), 24))))), acc),
				)
			}
		case 13:
			t1 := alTail(ins)
			dst := alHead(t1)
			imm := alHead(alTail(t1))
			if ((imm >= 0) && (imm <= 127)) {
				if (dst == 0) {
					return xaStreamFnPass2Loop(rest, alWrap((va + 2)), gtbl, ltbl, brflags, alCons(xaPk2(168, imm), acc))
				} else if (dst <= 3) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 3)),
						gtbl,
						ltbl,
						brflags,
						alCons((216172782113784054 | (alWrap(alShl(xaModrm(3, 0, dst), 8)) | alWrap(alShl(imm, 16)))), acc),
					)
				} else if (dst <= 7) {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376151774784 | (alWrap(alShl(xaModrm(3, 0, dst), 16)) | alWrap(alShl(imm, 24)))), acc),
					)
				} else {
					return xaStreamFnPass2Loop(
						rest,
						alWrap((va + 4)),
						gtbl,
						ltbl,
						brflags,
						alCons((288230376151774785 | (alWrap(alShl(xaModrm(3, 0, xaRegLo(dst)), 16)) | alWrap(alShl(imm, 24)))), acc),
					)
				}
			} else {
				rex := xaRexB(xaRegHi(dst))
				mrm := xaModrm(3, 0, xaRegLo(dst))
				return xaStreamFnPass2Loop(
					rest,
					alWrap((va + 7)),
					gtbl,
					ltbl,
					brflags,
					alCons((504403158265558784 | (rex | (alWrap(alShl(mrm, 16)) | alWrap(alShl((xaChkI32(imm, "test-ri") & 4294967295), 24))))), acc),
				)
			}
		case 15:
			t1 := alTail(ins)
			r := alHead(t1)
			lbl := alHead(alTail(t1))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 7)),
				gtbl,
				ltbl,
				brflags,
				xaStreamEncRipop(
					141,
					r,
					lbl,
					va,
					func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
					acc,
				),
			)
		case 16:
			t1 := alTail(ins)
			r := alHead(t1)
			lbl := alHead(alTail(t1))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 7)),
				gtbl,
				ltbl,
				brflags,
				xaStreamEncRipop(
					139,
					r,
					lbl,
					va,
					func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
					acc,
				),
			)
		case 17:
			t1 := alTail(ins)
			lbl := alHead(t1)
			r := alHead(alTail(t1))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 7)),
				gtbl,
				ltbl,
				brflags,
				xaStreamEncRipop(
					137,
					r,
					lbl,
					va,
					func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
					acc,
				),
			)
		case 18:
			r := alHead(alTail(ins))
			hi := xaRegHi(r)
			opb := alWrap((80 + xaRegLo(r)))
			if (hi == 1) {
				return xaStreamFnPass2Loop(rest, alWrap((va + 2)), gtbl, ltbl, brflags, alCons(xaPk2(65, opb), acc))
			} else {
				return xaStreamFnPass2Loop(rest, alWrap((va + 1)), gtbl, ltbl, brflags, alCons(xaPk1(opb), acc))
			}
		case 19:
			r := alHead(alTail(ins))
			hi := xaRegHi(r)
			opb := alWrap((88 + xaRegLo(r)))
			if (hi == 1) {
				return xaStreamFnPass2Loop(rest, alWrap((va + 2)), gtbl, ltbl, brflags, alCons(xaPk2(65, opb), acc))
			} else {
				return xaStreamFnPass2Loop(rest, alWrap((va + 1)), gtbl, ltbl, brflags, alCons(xaPk1(opb), acc))
			}
		case 21:
			return xaStreamFnPass2Loop(rest, alWrap((va + 1)), gtbl, ltbl, brflags, alCons(xaPk1(195), acc))
		case 22, 23, 24, 25, 26, 27, 28, 29, 30:
			t1 := alTail(ins)
			dst := alHead(t1)
			src := alHead(alTail(t1))
			opc := xaAluRrOpcode(op)
			rex := xaRexW1(xaRegHi(src), xaRegHi(dst))
			mrm := xaModrm(3, xaRegLo(src), xaRegLo(dst))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 3)),
				gtbl,
				ltbl,
				brflags,
				alCons((216172782113783808 | (rex | (alWrap(alShl(opc, 8)) | alWrap(alShl(mrm, 16))))), acc),
			)
		case 34, 35, 36:
			t1 := alTail(ins)
			dst := alHead(t1)
			cnt := alHead(alTail(t1))
			ext := func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case 34:
					return 4
				case 35:
					return 5
				default:
					return 7
				}
			}()
			rex := xaRexB(xaRegHi(dst))
			mrm := xaModrm(3, ext, xaRegLo(dst))
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 4)),
				gtbl,
				ltbl,
				brflags,
				alCons((288230376151761152 | (rex | (alWrap(alShl(mrm, 16)) | alWrap(alShl((cnt & 255), 24))))), acc),
			)
		case 37:
			t1 := alTail(ins)
			return xaStreamFnPass2Loop(
				rest,
				alWrap((va + 4)),
				gtbl,
				ltbl,
				brflags,
				xaEncImulrrRaw(alHead(t1), alHead(alTail(t1)), acc),
			)
		default:
			sz := xaInstSize(ins, va)
			nacc := xaStreamFnEncInst(ins, va, gtbl, ltbl, acc)
			return xaStreamFnPass2Loop(rest, alWrap((va + sz)), gtbl, ltbl, brflags, nacc)
		}
	}
}

// Fallback pass-2 loop for rare unaligned `vbase` values where `align8`/`align16` padding depends on `pos` rather than `vbase + pos`.
func xaStreamFnPass2Unaligned(insts any, pos any, vbase any, gtbl any, ltbl any, brflags any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		rest := alTail(insts)
		op := alHead(ins)
		va := alWrap((vbase + pos))
		__xar_case_k := op
		switch __xar_case_k {
		case 5:
			t1 := alTail(ins)
			cc := alHead(t1)
			lbl := alHead(alTail(t1))
			issh := alAnd(pairp(brflags), func() any { return alHead(brflags) })
			nbr := func() any { if pairp(brflags) { return alTail(brflags) }; return nil }()
			if alTruthy(issh) {
				return xaStreamFnPass2Unaligned(
					rest,
					alWrap((pos + 2)),
					vbase,
					gtbl,
					ltbl,
					nbr,
					xaEncJccsRaw(cc, lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			} else {
				return xaStreamFnPass2Unaligned(
					rest,
					alWrap((pos + 6)),
					vbase,
					gtbl,
					ltbl,
					nbr,
					xaStreamEncJcc(cc, lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			}
		case 7:
			lbl := alHead(alTail(ins))
			issh := alAnd(pairp(brflags), func() any { return alHead(brflags) })
			nbr := func() any { if pairp(brflags) { return alTail(brflags) }; return nil }()
			if alTruthy(issh) {
				return xaStreamFnPass2Unaligned(
					rest,
					alWrap((pos + 2)),
					vbase,
					gtbl,
					ltbl,
					nbr,
					xaEncJmpsRawTo(lbl, va, func() any { if numberp(lbl) { return ltbl }; return gtbl }(), acc),
				)
			} else {
				return xaStreamFnPass2Unaligned(
					rest,
					alWrap((pos + 5)),
					vbase,
					gtbl,
					ltbl,
					nbr,
					xaStreamEncRel5(
						233,
						lbl,
						va,
						func() any { if numberp(lbl) { return ltbl }; return gtbl }(),
						acc,
					),
				)
			}
		default:
			sz := xaInstSize(ins, pos)
			nacc := xaStreamFnEncInst(ins, va, gtbl, ltbl, acc)
			return xaStreamFnPass2Unaligned(rest, alWrap((pos + sz)), vbase, gtbl, ltbl, brflags, nacc)
		}
	}
}

// Dispatch pass-2 encoding for one function to the 6-register aligned fast path or the unaligned fallback.
func xaStreamFnPass2(insts any, pos any, vbase any, gtbl any, ltbl any, brflags any, acc any) any {
	if ((vbase & 15) == 0) {
		return xaStreamFnPass2Loop(insts, alWrap((vbase + pos)), gtbl, ltbl, brflags, acc)
	} else {
		return xaStreamFnPass2Unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc)
	}
}

// Per-function streaming assembler: runs pass-1 sizing (normalizing symbolic IR on demand), applies fast-path
// or relaxed label layout, and encodes pass-2 bytes.
func xaStreamAddFnIrNorm(ninsts any, pos any, vbase any, gtbl any, acc any) any {
	p1 := xaStreamPass1AlignFn(ninsts, pos, 0, nil, 0)
	if (p1 == nil) {
		return xaStreamAddFnIrNorm(xaNormInstsLoop(ninsts, nil), pos, vbase, gtbl, acc)
	} else {
		endpos := nth(0, p1)
		tailrun := nth(1, p1)
		evts := nth(2, p1)
		nlbls := nth(3, p1)
		hasbr := nth(4, p1)
		if (nlbls == 0) {
			return []any{endpos, gtbl, xaStreamFnPass2(ninsts, pos, vbase, gtbl, nil, nil, acc)}
		} else if (hasbr == nil) {
			fevts := reverse(evts)
			usemap := (nlbls > 8)
			tp := xaApplyEvtsNobr(
				fevts,
				vbase,
				usemap,
				gtbl,
				func() any { if alTruthy(usemap) { return map[any]any{} }; return nil }(),
			)
			gtbl1 := alHead(tp)
			ltbl1 := alTail(tp)
			nacc := xaStreamFnPass2(ninsts, pos, vbase, gtbl1, ltbl1, nil, acc)
			return []any{endpos, gtbl1, nacc}
		} else {
			fevts := reverse(evts)
			usemap := (nlbls > 8)
			tbla := func() any { if alTruthy(usemap) { return xaBuildTblaMap(fevts, map[any]any{}) }; return xaBuildTblaAlist(fevts, nil) }()
			rel := xaRelaxFnEvents(
				fevts,
				pos,
				vbase,
				tbla,
				usemap,
				gtbl,
				func() any { if alTruthy(usemap) { return map[any]any{} }; return nil }(),
				nil,
			)
			newpos := alWrap((alHead(rel) + tailrun))
			gtbl1 := nth(1, rel)
			ltbl1 := nth(2, rel)
			brflags := nth(3, rel)
			nacc := xaStreamFnPass2(ninsts, pos, vbase, gtbl1, ltbl1, brflags, acc)
			return []any{newpos, gtbl1, nacc}
		}
	}
}

// Relax and stream-encode one function's IR without polluting the global label table with numeric local labels.
func xaStreamAddFnIr(insts any, vbase any, sst any) any {
	return xaStreamAddFnIrNorm(insts, alHead(sst), vbase, nth(1, sst), nth(2, sst))
}

// Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
// `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
func xaStreamResolveRelsRev(rrels any, last any, cvbase any, tbl any, acc any) any {
	if (rrels == nil) {
		return alVecFromList(acc)
	} else {
		rent := alHead(rrels)
		fwdIdx := alWrap((last - alHead(rent)))
		el := alTail(rent)
		lbl := alHead(el)
		dst := alGet(tbl, lbl)
		if (dst == nil) {
			panic(alCat("Unknown x86 label: ", xaGasLbl(lbl)))
		} else {
			nxt := alWrap((cvbase + alTail(el)))
			rel := alWrap((dst - nxt))
			if ((rel >= -2147483648) && (rel <= 2147483647)) {
				pk := (288230376151711744 | (rel & 4294967295))
				return xaStreamResolveRelsRev(alTail(rrels), last, cvbase, tbl, alCons(fwdIdx, alCons(pk, acc)))
			} else {
				panic(alCat("32-bit immediate/disp/rel out of range: ", xaGasLbl(lbl)))
			}
		}
	}
}

// Resolve deferred relocations for a pre-assembled XAO cache chunk into an i64-vec of (idx, packed-rel32) patches.
func xaStreamResolveRels(rels any, last any, cvbase any, tbl any, acc any) any {
	if (rels == nil) {
		return alVecFromList(nil)
	} else if (tbl == nil) {
		panic(alCat("Unknown x86 label: ", xaGasLbl(alHead(alTail(alHead(rels))))))
	} else {
		return xaStreamResolveRelsRev(reverse(rels), last, cvbase, tbl, nil)
	}
}

// Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map.
func xaStreamResolveChunk(el any, tbl any) any {
	pvec := alAt(el, 0)
	plen := alAt(el, 1)
	rels := alAt(el, 2)
	cvbase := alAt(el, 3)
	rvec := xaStreamResolveRels(rels, alWrap((plen - 1)), cvbase, tbl, nil)
	return []any{pvec, rvec}
}

// Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk.
func xaStreamResolveRef(el any, rem any, tbl any, out any) any {
	lbl := alHead(el)
	dst := xaLookupLabel(lbl, tbl)
	nxt := alTail(el)
	rel := xaChkI32Lbl(alWrap((dst - nxt)), lbl)
	pk := xaPkU32(rel)
	return xaStreamResolveLoop(rem, tbl, alCons(pk, out))
}

// Worker resolving one `(el . tbl)` chunk-relocation task in parallel.
func xaStreamResolveChunkTask(task any) any {
	return xaStreamResolveChunk(alHead(task), alTail(task))
}

// Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution.
func xaStreamCollectVecTasks(revacc any, tbl any, cnt any, acc any) any {
	if (revacc == nil) {
		return alCons(cnt, acc)
	} else {
		el := alHead(revacc)
		if vecp(el) {
			return xaStreamCollectVecTasks(alTail(revacc), tbl, alWrap((cnt + 1)), alCons(alCons(el, tbl), acc))
		} else {
			return xaStreamCollectVecTasks(alTail(revacc), tbl, cnt, acc)
		}
	}
}

// Convert a list of tasks into a vector for `pmap-vec`.
func xaStreamTasksToVec(xs any) any {
	if (xs == nil) {
		return []any{}
	} else {
		return alApply(vec, xs)
	}
}

// Reverse the streaming chunk accumulator while substituting pre-resolved chunk vectors and patching scalar rel32 refs.
func xaStreamResolveParLoop(revacc any, tbl any, resVec any, vidx any, out any) any {
	if (revacc == nil) {
		return out
	} else {
		el := alHead(revacc)
		if pairp(el) {
			lbl := alHead(el)
			dst := xaLookupLabel(lbl, tbl)
			nxt := alTail(el)
			rel := xaChkI32Lbl(alWrap((dst - nxt)), lbl)
			pk := xaPkU32(rel)
			return xaStreamResolveParLoop(alTail(revacc), tbl, resVec, vidx, alCons(pk, out))
		} else if vecp(el) {
			return xaStreamResolveParLoop(
				alTail(revacc),
				tbl,
				resVec,
				alWrap((vidx + 1)),
				alCons(alAt(resVec, vidx), out),
			)
		} else {
			return xaStreamResolveParLoop(alTail(revacc), tbl, resVec, vidx, alCons(el, out))
		}
	}
}

// Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist.
func xaStreamResolveAll(revacc any, tbl any, out any) any {
	vc := xaStreamCollectVecTasks(revacc, tbl, 0, nil)
	cnt := alHead(vc)
	if (cnt >= 4) {
		tasks := xaStreamTasksToVec(reverse(alTail(vc)))
		resVec := pmapVec(xaStreamResolveChunkTask, tasks)
		return xaStreamResolveParLoop(revacc, tbl, resVec, 0, out)
	} else {
		return xaStreamResolveLoop(revacc, tbl, out)
	}
}

// Reverse the streaming chunk accumulator while patching every deferred relocation and XAO chunk vector.
func xaStreamResolveLoop(revacc any, tbl any, out any) any {
	if (revacc == nil) {
		return out
	} else {
		el := alHead(revacc)
		if pairp(el) {
			return xaStreamResolveRef(el, alTail(revacc), tbl, out)
		} else if vecp(el) {
			return xaStreamResolveLoop(alTail(revacc), tbl, alCons(xaStreamResolveChunk(el, tbl), out))
		} else {
			return xaStreamResolveLoop(alTail(revacc), tbl, alCons(el, out))
		}
	}
}

// Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
// `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
func xaStreamFinishElfOpts(sst any, rtdata any, udata any, bsssize any, noteDesc any) any {
	vbase := 4194304
	codeend := alHead(sst)
	tbl1 := nth(1, sst)
	codeacc := nth(2, sst)
	rtnorm := xaNormInsts(rtdata)
	unorm := xaNormInsts(udata)
	dataoff := xaPageAlign(codeend)
	datavaddr := (vbase + dataoff)
	p1rd := xaPass1Loop(rtnorm, 0, datavaddr, tbl1)
	rtdsz := alHead(p1rd)
	p1ud := xaPass1Loop(unorm, rtdsz, datavaddr, alTail(p1rd))
	datasz := alHead(p1ud)
	tbl2 := alTail(p1ud)
	bsspad := xaAlign8Pad(datasz)
	bssvaddr := ((datavaddr + datasz) + bsspad)
	tbl3 := xaLblPut("xa_bss_base", bssvaddr, tbl2)
	entry := xaLookupLabel("_start", tbl3)
	dmemsz := ((datasz + bsspad) + bsssize)
	padlen := (dataoff - codeend)
	r5a := xaPass2RawLoop(rtnorm, 0, datavaddr, tbl3, nil)
	r5 := xaPass2RawLoop(unorm, rtdsz, datavaddr, tbl3, r5a)
	datachunks := reverse(r5)
	bodychunks := xaStreamResolveAll(codeacc, tbl3, xaPushZerosRaw(padlen, datachunks))
	noteP := (!(noteDesc == nil))
	h0 := xaPushElfEhdrPhnumRaw(entry, func() any { if alTruthy(noteP) { return 3 }; return 2 }(), nil)
	h1 := xaPushElfPhdrRaw(5, 0, vbase, codeend, codeend, h0)
	h2 := xaPushElfPhdrRaw(6, dataoff, datavaddr, datasz, dmemsz, h1)
	h3 := func() any { if alTruthy(noteP) { return xaPushAirJitNoteRaw(vbase, noteDesc, h2) }; return h2 }()
	chunks := xaRevPrepend(h3, bodychunks)
	totbytes := (dataoff + datasz)
	return alCons(totbytes, chunks)
}

// Finalize a streaming assembler session into a plain 2-PHDR static ELF64 image.
func xaStreamFinishElf(sst any, rtdata any, udata any, bsssize any) any {
	return xaStreamFinishElfOpts(sst, rtdata, udata, bsssize, nil)
}

// Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses.
func xaStreamFinishJit(sst any, udata any, jitvbase any) any {
	codeend := alHead(sst)
	tbl1 := nth(1, sst)
	codeacc := nth(2, sst)
	dnorm := xaNormInsts(udata)
	dataoff := xaPageAlign(codeend)
	datavaddr := (jitvbase + dataoff)
	p1d := xaPass1Loop(dnorm, 0, datavaddr, tbl1)
	datasz := alHead(p1d)
	tbl2 := alTail(p1d)
	initaddr := xaLookupLabel("xa_init_program", tbl2)
	expaddr := xaLookupLabel("xa_exports_table", tbl2)
	gsaddr := xaLookupLabel("xa_user_globals_start", tbl2)
	geaddr := xaLookupLabel("xa_user_globals_end", tbl2)
	padlen := (dataoff - codeend)
	r2 := xaPushZerosRaw(padlen, codeacc)
	r3 := xaPass2RawLoop(dnorm, 0, datavaddr, tbl2, r2)
	chunks := xaStreamResolveLoop(r3, tbl2, nil)
	totbytes := (dataoff + datasz)
	return []any{totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks}
}

// Decode cnt packed little-endian bytes from a fixnum chunk into lowercase hex text.
func xaPkHexLoop(val int64, cnt int64, acc XaIrStrList) string {
	if (cnt <= 0) {
		return xaJoinRev(acc)
	} else {
		b := (val & 255)
		nxt := alShr(val, 8)
		return xaPkHexLoop(nxt, alWrap((cnt - 1)), alCons(xaHexByte(b), acc))
	}
}

// Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order.
func xaPvecChunkHexLoop(pvec []int64, plen int64, rvec []int64, rlen int64, pi int64, ri int64, acc XaIrStrList) string {
	if (pi >= plen) {
		return xaJoinRev(acc)
	} else {
		hasRel := ((ri < rlen) && (pi == alVecRef(rvec, ri)))
		v := func() any { if alTruthy(hasRel) { return alVecRef(rvec, alWrap((ri + 1))) }; return alVecRef(pvec, pi) }()
		nri := func() any { if alTruthy(hasRel) { return alWrap((ri + 2)) }; return ri }()
		h := func() any { if (v < 0) { return xaHexZerosLoop((0 - v), nil) }; return xaPkHexLoop(v, alShr(v, 56), nil) }()
		return xaPvecChunkHexLoop(pvec, plen, rvec, rlen, alWrap((pi + 1)), nri, alCons(h, acc))
	}
}

// Convert any emitted chunk form (string, XAO patch vector, negative zero-run, or packed fixnum) to hex.
func xaChunkToHex(ch any) string {
	if stringp(ch) {
		return xaHexAscii(ch)
	} else if vecp(ch) {
		pvec := alAt(ch, 0)
		rvec := alAt(ch, 1)
		return xaPvecChunkHexLoop(pvec, alLen(pvec), rvec, alLen(rvec), 0, 0, nil)
	} else if (ch < 0) {
		return xaHexZerosLoop((0 - ch), nil)
	} else {
		cnt := alShr(ch, 56)
		return xaPkHexLoop(ch, cnt, nil)
	}
}

// Tail-recursively convert an entire packed ELF chunk list into one hex string.
func xaChunksToHexLoop(xs []any, acc XaIrStrList) string {
	if (xs == nil) {
		return xaJoinRev(acc)
	} else {
		return xaChunksToHexLoop(alTail(xs), alCons(xaChunkToHex(alHead(xs)), acc))
	}
}

// Assemble code/data/bss into an xa-elfres record containing the full hex-encoded ELF64 image.
func xaEmitElfHex(codeinsts any, datainsts any, bsssize any) any {
	core := xaEmitElfCore(codeinsts, datainsts, bsssize)
	fullhex := xaChunksToHexLoop(alHead(core), nil)
	return makeXaElfres(fullhex, nth(1, core), nth(2, core), nth(3, core), nth(4, core))
}

