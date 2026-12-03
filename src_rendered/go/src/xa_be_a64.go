// [Alien pure view (go) | 657 fns, 0 structs | 6 effectful]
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
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// List of AArch64 register names, labels, or symbol strings.
type XaBeA64StrList = []string

// List of 64-bit integer register IDs, offsets, or immediates for AArch64 codegen.
type XaBeA64I64List = []int64

// Pair of 64-bit integers representing AArch64 offsets, bounds, or register pairs.
type XaBeA64I64Pair = struct{ Head int64; Tail int64 }

// Map from integer vreg or slot indices to 64-bit stack frame offsets.
type XaBeA64SlotMap = map[int64]int64

// Association list pairing physical register names with saved stack offsets.
type XaBeA64RegOffList = []struct{ Head string; Tail int64 }

// List of integer register-ID pairs used for AArch64 `stp`/`ldp` pair grouping.
type XaBeA64RegPairList = []struct{ Head int64; Tail int64 }

// Generic association list mapping keys of type `k` to values of type `v`.
type XaBeA64Alist[K any, V any] = []struct{ Head K; Tail V }

// Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
// ([-2^60, 2^60 - 1]) so immediate constants avoid heap bigint boxing.
func xaBeA64FixnumFits(n any) any {
	return ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Check whether a signed integer fits in signed 32-bit range ([-2^31, 2^31 - 1]).
func xaBeA64I32Fits(n any) any {
	return ((n >= -2147483648) && (n <= 2147483647))
}

// Round a non-negative integer up to the next multiple of `align` (used for
// 16B stack frames, 64KiB ELF segments, and static data object alignment).
func xaBeA64AlignUp(n int64, align int64) int64 {
	if ((align <= 1) || (n <= 0)) {
		if (n < 0) {
			return 0
		} else {
			return n
		}
	} else {
		rem := alMod(n, align)
		if alEqual(rem, 0) {
			return n
		} else {
			return (n + (align - rem))
		}
	}
}

// Return the larger of two fixnums; used to compute peak frame staging slots.
func xaBeA64Max2(a int64, b int64) int64 {
	if (a >= b) {
		return a
	} else {
		return b
	}
}

// Structural list membership predicate used for forbidden-register filtering and selftests.
func xaBeA64InListP[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaBeA64InListP(x, alTail(xs))
	}
}

// Tail-recursive helper concatenating diagnostic entries with "; " separators.
func xaBeA64JoinErrsLoop(errs any, acc any) any {
	if (errs == nil) {
		return acc
	} else if pairp(errs) {
		s := func() any { if stringp(alHead(errs)) { return alHead(errs) }; return formatSexp(alHead(errs)) }()
		return xaBeA64JoinErrsLoop(
			alTail(errs),
			func() any { if alEqual(acc, "") { return s }; return xaCat3(acc, "; ", s) }(),
		)
	} else {
		if stringp(errs) {
			return errs
		} else {
			return formatSexp(errs)
		}
	}
}

// Format a list of verifier or IR-checker error values into a single message string.
func xaBeA64JoinErrs(errs any) any {
	return xaBeA64JoinErrsLoop(errs, "")
}

// Decode an ASCII hex character ('0'-'9', 'a'-'f', 'A'-'F') to 0..15, or -1.
func xaBeA64HexDigit(cc int64) int64 {
	if ((cc >= 48) && (cc <= 57)) {
		return alWrap((cc - 48))
	} else if ((cc >= 97) && (cc <= 102)) {
		return alWrap((10 + alWrap((cc - 97))))
	} else if ((cc >= 65) && (cc <= 70)) {
		return alWrap((10 + alWrap((cc - 65))))
	} else {
		return -1
	}
}

// Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
func xaBeA64ParseHexLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		d := xaBeA64HexDigit(alAt(s, i))
		if (d < 0) {
			return acc
		} else {
			return xaBeA64ParseHexLoop(s, alWrap((i + 1)), n, ((acc * 16) + d))
		}
	}
}

// Reinterpret an unsigned 64-bit value above INT64_MAX as a signed two's-complement i64.
func xaBeA64U64ToI64(u any) any {
	if (u > 9223372036854775807) {
		return (u - alBigInt("18446744073709551616"))
	} else {
		return u
	}
}

// Parse a "0x..." float bit-pattern literal into a signed 64-bit integer.
func xaBeA64ParseHexI64(s any) any {
	return xaBeA64U64ToI64(xaBeA64ParseHexLoop(s, 2, alLen(s), 0))
}

// Map symbolic IEEE-754 special literals (+inf, -inf, nan) to their signed 64-bit encodings.
func xaBeA64FloatSpecialBits(s any) any {
	low := stringDowncase(s)
	if (alEqual(low, "inf") || alEqual(low, "+inf")) {
		return 9218868437227405312
	} else if alEqual(low, "-inf") {
		return -4503599627370496
	} else if alEqual(low, "nan") {
		return 9221120237041090560
	} else {
		return nil
	}
}

// Push vector elements in reverse index order onto the quote-normalizer work stack.
func xaBeA64NormQvalPushVec(v any, i any, n any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaBeA64NormQvalPushVec(v, alWrap((i - 1)), n, alCons([]any{alSym("eval"), alVecRef(v, i)}, stk))
	}
}

// Convert a compile-time map literal into an association list for quote initialization.
func xaBeA64NormQvalMapAlist[Tk any, Tv any](ks []Tk, m map[Tk]Tv, acc XaBeA64Alist[Tk, Tv]) XaBeA64Alist[Tk, Tv] {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaBeA64NormQvalMapAlist(alTail(ks), m, alCons(alCons(k, alGet(m, k)), acc))
	}
}

// Iterative stack machine rewriting nested vectors and maps in quoted AIR data
// into tagged __xa_vec_lit / __xa_map_lit lists for module quote interning.
func xaBeA64NormQvalLoop(stk any, valstk any) any {
	if (stk == nil) {
		if pairp(valstk) {
			return alHead(valstk)
		} else {
			return nil
		}
	} else {
		cmd := alHead(stk)
		rem := alTail(stk)
		tag := alHead(cmd)
		if alEq(tag, alSym("eval")) {
			x := nth(1, cmd)
			if mapp(x) {
				alist := xaBeA64NormQvalMapAlist(mapKeys(x), x, nil)
				return xaBeA64NormQvalLoop(
					alCons([]any{alSym("eval"), alist}, alCons([]any{alSym("mkmap")}, rem)),
					valstk,
				)
			} else if vecp(x) {
				n := alLen(x)
				return xaBeA64NormQvalLoop(
					xaBeA64NormQvalPushVec(x, alWrap((n - 1)), n, alCons([]any{alSym("mkvec"), n}, rem)),
					valstk,
				)
			} else if pairp(x) {
				return xaBeA64NormQvalLoop(
					alCons([]any{alSym("eval"), alHead(x)}, alCons([]any{alSym("eval"), alTail(x)}, alCons([]any{alSym("mkcons")}, rem))),
					valstk,
				)
			} else {
				return xaBeA64NormQvalLoop(rem, alCons(x, valstk))
			}
		} else if alEq(tag, alSym("mkcons")) {
			d := alHead(valstk)
			a := alHead(alTail(valstk))
			return xaBeA64NormQvalLoop(rem, alCons(alCons(a, d), alTail(alTail(valstk))))
		} else if alEq(tag, alSym("mkmap")) {
			return xaBeA64NormQvalLoop(rem, alCons(alCons(alSym("__xa_map_lit"), alHead(valstk)), alTail(valstk)))
		} else if alEq(tag, alSym("mkvec")) {
			return xaBeA64NormQvalTake(nth(1, cmd), rem, valstk, nil)
		} else {
			return xaBeA64NormQvalLoop(rem, valstk)
		}
	}
}

// Pop k normalized elements from the value stack and wrap them in a __xa_vec_lit list.
func xaBeA64NormQvalTake(k any, rem any, valstk any, acc any) any {
	if (k <= 0) {
		return xaBeA64NormQvalLoop(rem, alCons(alCons(alSym("__xa_vec_lit"), acc), valstk))
	} else {
		return xaBeA64NormQvalTake(alWrap((k - 1)), rem, alTail(valstk), alCons(alHead(valstk), acc))
	}
}

// Normalize a quoted constant datum so xa-cmod-add-quote and init-qval can serialize it.
func xaBeA64NormQval(x any) any {
	return xaBeA64NormQvalLoop([]any{[]any{alSym("eval"), x}}, nil)
}

// Resolve an AIR function name to its AArch64 code label, defaulting to "xfn_<name>".
func xaBeA64FnLbl(fname any, fnLblMap any) any {
	h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
	if (h == nil) {
		return alCat("xfn_", fname)
	} else {
		return nth(0, h)
	}
}

// Resolve a function or __xa_b_ builtin name to its static closure label, keeping
// builtin closures protected from user function-map overrides.
func xaBeA64CloLbl(fname any, fnLblMap any) any {
	if ((alLen(fname) >= 7) && alEqual(alSub(fname, 0, 7), "__xa_b_")) {
		bi := xaBuiltinInfo(alSub(fname, 7, alLen(fname)))
		if (!(bi == nil)) {
			return nth(2, bi)
		} else {
			return nil
		}
	} else {
		h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
		if (!(h == nil)) {
			return nth(1, h)
		} else {
			bi := xaBuiltinInfo(fname)
			if (!(bi == nil)) {
				return nth(2, bi)
			} else {
				return alCat("xclo_", fname)
			}
		}
	}
}

// Look up a compiled function's declared fixed arity in the label map, or -1.
func xaBeA64FnArity(fname any, fnLblMap any) any {
	h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
	if (h == nil) {
		return -1
	} else {
		return nth(2, h)
	}
}

// Tail-recursively copy elements of a vector into a list.
func xaBeA64VecToListLoop[A any](v []A, i int64, n int64, acc []A) []A {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeA64VecToListLoop(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), acc))
	}
}

// Convert a vector datum into a list (passing lists through unchanged) for data emission.
func xaBeA64VecToList(v any) any {
	if vecp(v) {
		return xaBeA64VecToListLoop(v, 0, alLen(v), nil)
	} else {
		return v
	}
}

// Map AArch64 (and x86-alias) condition code strings or 4-bit integers to ARMv8 cond nibble 0..15.
func xaBeA64CcCode(cc any) any {
	if (alEqual(cc, "eq") || alEqual(cc, "e")) {
		return 0
	} else if alEqual(cc, "ne") {
		return 1
	} else if (alEqual(cc, "cs") || alEqual(cc, "hs") || alEqual(cc, "ae")) {
		return 2
	} else if (alEqual(cc, "cc") || alEqual(cc, "lo") || alEqual(cc, "b")) {
		return 3
	} else if (alEqual(cc, "mi") || alEqual(cc, "s")) {
		return 4
	} else if (alEqual(cc, "pl") || alEqual(cc, "ns")) {
		return 5
	} else if (alEqual(cc, "vs") || alEqual(cc, "o")) {
		return 6
	} else if (alEqual(cc, "vc") || alEqual(cc, "no")) {
		return 7
	} else if (alEqual(cc, "hi") || alEqual(cc, "a")) {
		return 8
	} else if (alEqual(cc, "ls") || alEqual(cc, "be")) {
		return 9
	} else if alEqual(cc, "ge") {
		return 10
	} else if (alEqual(cc, "lt") || alEqual(cc, "l")) {
		return 11
	} else if (alEqual(cc, "gt") || alEqual(cc, "g")) {
		return 12
	} else if alEqual(cc, "le") {
		return 13
	} else if alEqual(cc, "al") {
		return 14
	} else if alEqual(cc, "nv") {
		return 15
	} else if numberp(cc) {
		return (cc & 15)
	} else {
		panic(alCat("Unknown AArch64 cond: ", alStr(cc)))
	}
}

// Return the inverted ARMv8 condition mnemonic (used for fallthrough branches and far-branch widening).
func xaBeA64InvertCc(cc any) any {
	__xar_case_k := xaBeA64CcCode(cc)
	switch __xar_case_k {
	case 0:
		return "ne"
	case 1:
		return "eq"
	case 2:
		return "cc"
	case 3:
		return "cs"
	case 4:
		return "pl"
	case 5:
		return "mi"
	case 6:
		return "vc"
	case 7:
		return "vs"
	case 8:
		return "ls"
	case 9:
		return "hi"
	case 10:
		return "lt"
	case 11:
		return "ge"
	case 12:
		return "le"
	case 13:
		return "gt"
	case 14:
		return "nv"
	case 15:
		return "al"
	default:
		return "ne"
	}
}

// Validate that a hardware register index is an integer in 0..31 before bit-packing.
func xaBeA64ChkReg31(r any, what any) any {
	if (numberp(r) && (!f64p(r)) && alTruthy(xaBeA64FixnumFits(r)) && (r >= 0) && (r <= 31)) {
		return r
	} else {
		panic(alCat("Invalid AArch64 register for ", alCat(what, alCat(": ", alStr(r)))))
	}
}

// Bounds-check an unsigned immediate field against [0, max] during instruction encoding.
func xaBeA64ChkU(v any, max_2 any, what any) any {
	if (numberp(v) && (v >= 0) && (v <= max_2)) {
		return v
	} else {
		panic(alCat("Invalid AArch64 ", alCat(what, alCat(": ", alStr(v)))))
	}
}

// Bounds-check a signed immediate field against [lo, hi] during instruction encoding.
func xaBeA64ChkS(v any, lo any, hi any, what any) any {
	if (numberp(v) && (v >= lo) && (v <= hi)) {
		return v
	} else {
		panic(alCat("Invalid AArch64 ", alCat(what, alCat(": ", alStr(v)))))
	}
}

// Mask an encoded AArch64 instruction word to 32 unsigned bits.
func xaBeA64U32(w any) any {
	return (w & 4294967295)
}

// Encode a 64-bit move-wide instruction (MOVZ/MOVK/MOVN) with imm16 and 16-bit lane shift hw (0..3).
func xaBeA64MovwWord(base any, rd any, imm16 any, hw any) any {
	return xaBeA64U32((base | (alWrap(alShl(xaBeA64ChkU(hw, 3, "movw hw"), 21)) | (alWrap(alShl(xaBeA64ChkU(imm16, 65535, "movw imm16"), 5)) | xaBeA64ChkReg31(rd, "movw rd")))))
}

// Encode a standard 3-register ARMv8 data-processing/FP instruction word (rd, rn, rm).
func xaBeA64Dproc2Word(base any, rd any, rn any, rm any) any {
	return xaBeA64U32((base | (alWrap(alShl(xaBeA64ChkReg31(rm, "rm"), 16)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rd, "rd")))))
}

// Encode a shifted 3-register ARMv8 ALU/logical instruction word (rd, rn, rm, shift 0..63).
func xaBeA64Dproc2ShWord(base any, rd any, rn any, rm any, sh any) any {
	return xaBeA64U32((xaBeA64Dproc2Word(base, rd, rn, rm) | alWrap(alShl(xaBeA64ChkU(sh, 63, "shift"), 10))))
}

// Encode a 4-register ARMv8 multiply-accumulate instruction word (MADD/MSUB/FMADD: rd, rn, rm, ra).
func xaBeA64Dproc3Word(base any, rd any, rn any, rm any, ra any) any {
	return xaBeA64U32((base | (alWrap(alShl(xaBeA64ChkReg31(rm, "rm"), 16)) | (alWrap(alShl(xaBeA64ChkReg31(ra, "ra"), 10)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rd, "rd"))))))
}

// Encode an ARMv8 12-bit unsigned immediate ALU/load-store word (rd, rn, imm12).
func xaBeA64Imm12Word(base any, rd any, rn any, imm12 any) any {
	return xaBeA64U32((base | (alWrap(alShl(xaBeA64ChkU(imm12, 4095, "imm12"), 10)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rd, "rd")))))
}

// Encode an ARMv8 logical-immediate or bitfield instruction word (N, immr, imms, rn, rd).
func xaBeA64BitmWord(base any, rd any, rn any, n any, immr any, imms any) any {
	return xaBeA64U32((base | (alWrap(alShl((n & 1), 22)) | (alWrap(alShl(xaBeA64ChkU(immr, 63, "immr"), 16)) | (alWrap(alShl(xaBeA64ChkU(imms, 63, "imms"), 10)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rd, "rd")))))))
}

// Encode an ARMv8 unscaled load/store (LDUR*/STUR*) with 9-bit signed byte offset [-256, 255].
func xaBeA64LdstUnscaledWord(base any, rt any, rn any, simm9 any) any {
	s := xaBeA64ChkS(simm9, -256, 255, "simm9")
	return xaBeA64U32((base | (alWrap(alShl((s & 511), 12)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rt, "rt")))))
}

// Encode an ARMv8 register-offset load/store `[Xn, Xm, LSL #scale]` with S-bit scaling toggle (0 or 1, else raises).
func xaBeA64LdstRegWord(base any, rt any, rn any, rm any, sbit any) any {
	return xaBeA64U32((base | (alWrap(alShl(xaBeA64ChkReg31(rm, "rm"), 16)) | (alWrap(alShl(xaBeA64ChkU(sbit, 1, "ldst-reg S bit"), 12)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rt, "rt"))))))
}

// Encode an ARMv8 unsigned scaled-offset load/store (LDR*/STR*), verifying alignment and imm12 range.
func xaBeA64LdstScaledWord(base any, rt any, rn any, off any, scale any) any {
	u := xaBeA64ChkU(off, (4095 * scale), "scaled offset")
	rem := alMod(u, scale)
	if (!(rem == 0)) {
		panic(alCat("Unaligned scaled offset: ", alStr(off)))
	} else {
		return xaBeA64Imm12Word(base, rt, rn, alDiv(u, scale))
	}
}

// Encode an ARMv8 64-bit register-pair load/store (STP/LDP pre, post, or signed offset) with simm7.
func xaBeA64PairWord(base any, rt1 any, rt2 any, rn any, simm7 any) any {
	s := xaBeA64ChkS(simm7, -64, 63, "pair simm7")
	return xaBeA64U32((base | (alWrap(alShl((s & 127), 15)) | (alWrap(alShl(xaBeA64ChkReg31(rt2, "rt2"), 10)) | (alWrap(alShl(xaBeA64ChkReg31(rn, "rn"), 5)) | xaBeA64ChkReg31(rt1, "rt1"))))))
}

// NEON (AdvSIMD) integer arrangement bits Q<<30 | size<<22 for `b8 b16 h4 h8 s2 s4 d2`; `d2-ok` is nil for the
// ops that reserve 64-bit lanes (MUL, MLA). Raises on any other arrangement.
func xaBeA64VArrBits(arr any, d2Ok any) any {
	__xar_case_k := arr
	switch __xar_case_k {
	case alSym("b8"):
		return 0
	case alSym("b16"):
		return 1073741824
	case alSym("h4"):
		return 4194304
	case alSym("h8"):
		return 1077936128
	case alSym("s2"):
		return 8388608
	case alSym("s4"):
		return 1082130432
	case alSym("d2"):
		if alTruthy(d2Ok) {
			return 1086324736
		} else {
			panic("Invalid AArch64 NEON arrangement d2 for this op")
		}
	default:
		panic(alCat("Invalid AArch64 NEON arrangement: ", alStr(arr)))
	}
}

// NEON floating-point arrangement bits Q<<30 | sz<<22 for `s2 s4 d2` (bit 23 belongs to the FP opcode).
func xaBeA64VFpArrBits(arr any) any {
	__xar_case_k := arr
	switch __xar_case_k {
	case alSym("s2"):
		return 0
	case alSym("s4"):
		return 1073741824
	case alSym("d2"):
		return 1077936128
	default:
		panic(alCat("Invalid AArch64 NEON FP arrangement: ", alStr(arr)))
	}
}

// Element width in bits of a NEON arrangement symbol.
func xaBeA64VArrEbits(arr any) any {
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
		panic(alCat("Invalid AArch64 NEON arrangement: ", alStr(arr)))
	}
}

// NEON across-lanes (ADDV/SMINV/SMAXV) arrangement bits: as xa-be-a64-v-arr-bits minus the reserved s2 and d2.
func xaBeA64VAcrossBits(arr any) any {
	if alEq(arr, alSym("s2")) {
		panic("Invalid AArch64 NEON across-lanes arrangement s2")
	} else {
		return xaBeA64VArrBits(arr, nil)
	}
}

// Encode a NEON shift-by-immediate (USHR/USRA): immh:immb = 2*esize - shift for a shift of 1..esize bits; only
// the Q bit of the arrangement is used (immh carries the element size).
func xaBeA64VShrWord(base any, arr any, rd any, rn any, sh any) any {
	eb := xaBeA64VArrEbits(arr)
	s := xaBeA64ChkS(sh, 1, eb, "NEON shift")
	qbit := (xaBeA64VArrBits(arr, true) & 1073741824)
	return xaBeA64Dproc2Word(
		((base | qbit) | alWrap(alShl(alWrap((alWrap((2 * eb)) - s)), 16))),
		rd,
		rn,
		0,
	)
}

// imm5 field of a NEON element copy (DUP/UMOV/SMOV): index << (log2(bytes) + 1) | 1 << log2(bytes), the index
// ranging over one 128-bit register.
func xaBeA64VImm5(ebits any, idx any) any {
	lg := func() any {
		__xar_case_k := ebits
		switch __xar_case_k {
		case 8:
			return 0
		case 16:
			return 1
		case 32:
			return 2
		case 64:
			return 3
		default:
			panic("Invalid AArch64 NEON element width")
		}
	}()
	return (alWrap(alShl(xaBeA64ChkU(idx, alWrap((alShr(16, lg) - 1)), "NEON lane index"), alWrap((lg + 1)))) | alWrap(alShl(1, lg)))
}

// Encode a NEON element copy word: base | imm5<<16 | Rn<<5 | Rd (imm5 occupies the 3-register Rm field).
func xaBeA64VCopyWord(base any, ebits any, rd any, rn any, idx any) any {
	return xaBeA64Dproc2Word(base, rd, rn, xaBeA64VImm5(ebits, idx))
}

// Look up a label's resolved virtual address in the assembler symbol table, enforcing code-label checks.
func xaBeA64LookupLbl(name any, lbls any, codeP any) any {
	info := func() any { if (lbls == nil) { return nil }; return alGet(lbls, name) }()
	if (info == nil) {
		panic(alCat("Unknown AArch64 label: ", alStr(name)))
	} else if pairp(info) {
		if (alTruthy(codeP) && (alTail(info) == nil)) {
			panic(alCat("AArch64 code label required: ", alStr(name)))
		} else {
			return alHead(info)
		}
	} else {
		return info
	}
}

// Encode a 2-instruction `ADRP rd, page; ADD rd, rd, #pageoff` PC-relative address sequence (±4 GiB).
func xaBeA64AdrpWordsAddr(rd any, tgtVaddr any, pcVaddr any) any {
	pcPage := alShr(pcVaddr, 12)
	tgtPage := alShr(tgtVaddr, 12)
	imm21 := (tgtPage - pcPage)
	_chk := xaBeA64ChkS(imm21, -1048576, 1048575, "adrp imm21")
	immlo := (imm21 & 3)
	immhi := (alShr(imm21, 2) & 524287)
	w0 := xaBeA64U32((2415919104 | (alWrap(alShl(immlo, 29)) | (alWrap(alShl(immhi, 5)) | xaBeA64ChkReg31(rd, "adrp rd")))))
	__th_1 := (tgtVaddr & 4095)
	__th_2 := xaBeA64Imm12Word(2432696320, rd, rd, __th_1)
	return alCons(w0, __th_2)
}

// Resolve a label address and encode its 2-word ADRP+ADD sequence relative to pc-vaddr.
func xaBeA64AdrpWords(rd any, lbl any, pcVaddr any, lbls any) any {
	return xaBeA64AdrpWordsAddr(rd, xaBeA64LookupLbl(lbl, lbls, nil), pcVaddr)
}

// Encode an unconditional PC-relative branch (`B`/`BL`) from a 4-byte-aligned ±128 MiB byte delta.
func xaBeA64BranchDeltaWord(base any, delta any, lbl any) any {
	if ((delta >= -134217728) && (delta < 134217728) && ((delta & 3) == 0)) {
		return xaBeA64U32((base | (alShr(delta, 2) & 67108863)))
	} else {
		panic(alCat("AArch64 branch target out of ±128MiB range: ", alStr(lbl)))
	}
}

// Resolve a code label and encode a PC-relative `B` or `BL` instruction word.
func xaBeA64BranchWord(base any, lbl any, pcVaddr any, lbls any) any {
	tgt := xaBeA64LookupLbl(lbl, lbls, true)
	return xaBeA64BranchDeltaWord(base, (tgt - pcVaddr), lbl)
}

// Encode `B.<cond> label` within ARMv8's ±1 MiB signed imm19 branch range.
func xaBeA64BcondWord(cc any, lbl any, pcVaddr any, lbls any) any {
	tgt := xaBeA64LookupLbl(lbl, lbls, true)
	delta := (tgt - pcVaddr)
	code := xaBeA64CcCode(cc)
	if ((delta >= -1048576) && (delta < 1048576) && ((delta & 3) == 0)) {
		return xaBeA64U32((1409286144 | (alWrap(alShl((alShr(delta, 2) & 524287), 5)) | code)))
	} else {
		panic(alCat("AArch64 b.cond target out of ±1MiB range: ", alStr(lbl)))
	}
}

// Encode a widened 8-byte conditional branch (`B.!cond +8; B label`, or `B label; NOP` for AL/NV)
// to reach targets beyond ±1 MiB up to ±128 MiB.
func xaBeA64BcondFarWords(cc any, lbl any, pcVaddr any, lbls any) any {
	c := xaBeA64CcCode(cc)
	if (c >= 14) {
		return alCons(xaBeA64BranchWord(335544320, lbl, pcVaddr, lbls), 3573751839)
	} else {
		inv := xaBeA64CcCode(xaBeA64InvertCc(cc))
		w0 := xaBeA64U32((1409286144 | (alWrap(alShl(2, 5)) | inv)))
		w1 := xaBeA64BranchWord(335544320, lbl, (pcVaddr + 4), lbls)
		return alCons(w0, w1)
	}
}

// Encode `CBZ`/`CBNZ Xt, label` within ARMv8's ±1 MiB signed imm19 range.
func xaBeA64CbzWord(isNz any, rt any, lbl any, pcVaddr any, lbls any) any {
	tgt := xaBeA64LookupLbl(lbl, lbls, true)
	delta := (tgt - pcVaddr)
	base := func() any { if alTruthy(isNz) { return 3036676096 }; return 3019898880 }()
	r := xaBeA64ChkReg31(rt, "cbz rt")
	if ((delta >= -1048576) && (delta < 1048576) && ((delta & 3) == 0)) {
		return xaBeA64U32((base | (alWrap(alShl((alShr(delta, 2) & 524287), 5)) | r)))
	} else {
		panic(alCat("AArch64 cbz/cbnz target out of ±1MiB range: ", alStr(lbl)))
	}
}

// Encode a widened 8-byte `CB(N)Z Xt, +8; B label` branch for targets beyond ±1 MiB.
func xaBeA64CbzFarWords(isNz any, rt any, lbl any, pcVaddr any, lbls any) any {
	invBase := func() any { if alTruthy(isNz) { return 3019898880 }; return 3036676096 }()
	r := xaBeA64ChkReg31(rt, "cbz rt")
	w0 := xaBeA64U32((invBase | (alWrap(alShl(2, 5)) | r)))
	w1 := xaBeA64BranchWord(335544320, lbl, (pcVaddr + 4), lbls)
	return alCons(w0, w1)
}

// Encode `TBZ`/`TBNZ Xt, #bit, label` within ARMv8's ±32 KiB signed imm14 range.
func xaBeA64TbzWord(isNz any, rt any, bit any, lbl any, pcVaddr any, lbls any) any {
	tgt := xaBeA64LookupLbl(lbl, lbls, true)
	delta := (tgt - pcVaddr)
	base := func() any { if alTruthy(isNz) { return 922746880 }; return 905969664 }()
	b := xaBeA64ChkU(bit, 63, "tbz bit")
	b5 := alShr(b, 5)
	b40 := (b & 31)
	r := xaBeA64ChkReg31(rt, "tbz rt")
	if ((delta >= -32768) && (delta < 32768) && ((delta & 3) == 0)) {
		return xaBeA64U32((base | (alWrap(alShl(b5, 31)) | (alWrap(alShl(b40, 19)) | (alWrap(alShl((alShr(delta, 2) & 16383), 5)) | r)))))
	} else {
		panic(alCat("AArch64 tbz/tbnz target out of ±32KiB range: ", alStr(lbl)))
	}
}

// Encode a widened 8-byte `TB(N)Z Xt, #bit, +8; B label` branch for targets beyond ±32 KiB.
func xaBeA64TbzFarWords(isNz any, rt any, bit any, lbl any, pcVaddr any, lbls any) any {
	invBase := func() any { if alTruthy(isNz) { return 905969664 }; return 922746880 }()
	b := xaBeA64ChkU(bit, 63, "tbz bit")
	b5 := alShr(b, 5)
	b40 := (b & 31)
	r := xaBeA64ChkReg31(rt, "tbz rt")
	w0 := xaBeA64U32((invBase | (alWrap(alShl(b5, 31)) | (alWrap(alShl(b40, 19)) | (alWrap(alShl(2, 5)) | r)))))
	w1 := xaBeA64BranchWord(335544320, lbl, (pcVaddr + 4), lbls)
	return alCons(w0, w1)
}

// Assemble one symbolic AArch64 IR instruction into its 32-bit little-endian ARMv8-A machine word.
func xaBeA64InstWord(ins any, pcVaddr any, lbls any) any {
	op := alHead(ins)
	args := alTail(ins)
	a1 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	r1 := func() any { if pairp(args) { return alTail(args) }; return nil }()
	a2 := func() any { if pairp(r1) { return alHead(r1) }; return nil }()
	r2 := func() any { if pairp(r1) { return alTail(r1) }; return nil }()
	a3 := func() any { if pairp(r2) { return alHead(r2) }; return nil }()
	r3 := func() any { if pairp(r2) { return alTail(r2) }; return nil }()
	a4 := func() any { if pairp(r3) { return alHead(r3) }; return nil }()
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"):
		return xaBeA64MovwWord(3531603968, a1, a2, a3)
	case alSym("movk"):
		return xaBeA64MovwWord(4068474880, a1, a2, a3)
	case alSym("movn"):
		return xaBeA64MovwWord(2457862144, a1, a2, a3)
	case alSym("mov-rr"):
		if ((a1 == 31) || (a2 == 31)) {
			return xaBeA64Imm12Word(2432696320, a1, a2, 0)
		} else {
			return xaBeA64Dproc2Word(2852126720, a1, 31, a2)
		}
	case alSym("add-r"):
		return xaBeA64Dproc2Word(2332033024, a1, a2, a3)
	case alSym("adds-r"):
		return xaBeA64Dproc2Word(2868903936, a1, a2, a3)
	case alSym("sub-r"):
		return xaBeA64Dproc2Word(3405774848, a1, a2, a3)
	case alSym("subs-r"):
		return xaBeA64Dproc2Word(3942645760, a1, a2, a3)
	case alSym("add-r-lsl"):
		return xaBeA64Dproc2ShWord(2332033024, a1, a2, a3, a4)
	case alSym("add-r-lsr"):
		return xaBeA64Dproc2ShWord(2336227328, a1, a2, a3, a4)
	case alSym("add-r-asr"):
		return xaBeA64Dproc2ShWord(2340421632, a1, a2, a3, a4)
	case alSym("sub-r-lsl"):
		return xaBeA64Dproc2ShWord(3405774848, a1, a2, a3, a4)
	case alSym("sub-r-lsr"):
		return xaBeA64Dproc2ShWord(3409969152, a1, a2, a3, a4)
	case alSym("sub-r-asr"):
		return xaBeA64Dproc2ShWord(3414163456, a1, a2, a3, a4)
	case alSym("and-r-lsl"):
		return xaBeA64Dproc2ShWord(2315255808, a1, a2, a3, a4)
	case alSym("and-r-lsr"):
		return xaBeA64Dproc2ShWord(2319450112, a1, a2, a3, a4)
	case alSym("and-r-asr"):
		return xaBeA64Dproc2ShWord(2323644416, a1, a2, a3, a4)
	case alSym("orr-r-lsl"):
		return xaBeA64Dproc2ShWord(2852126720, a1, a2, a3, a4)
	case alSym("orr-r-lsr"):
		return xaBeA64Dproc2ShWord(2856321024, a1, a2, a3, a4)
	case alSym("orr-r-asr"):
		return xaBeA64Dproc2ShWord(2860515328, a1, a2, a3, a4)
	case alSym("eor-r-lsl"):
		return xaBeA64Dproc2ShWord(3388997632, a1, a2, a3, a4)
	case alSym("eor-r-lsr"):
		return xaBeA64Dproc2ShWord(3393191936, a1, a2, a3, a4)
	case alSym("eor-r-asr"):
		return xaBeA64Dproc2ShWord(3397386240, a1, a2, a3, a4)
	case alSym("add-ext"):
		return xaBeA64Dproc2Word(2334154752, a1, a2, a3)
	case alSym("sub-ext"):
		return xaBeA64Dproc2Word(3407896576, a1, a2, a3)
	case alSym("cmp-sp"):
		return xaBeA64Dproc2Word(3944767488, 31, a1, a2)
	case alSym("add-i"):
		return xaBeA64Imm12Word(2432696320, a1, a2, a3)
	case alSym("add-i12"):
		return xaBeA64Imm12Word(2436890624, a1, a2, a3)
	case alSym("sub-i"):
		return xaBeA64Imm12Word(3506438144, a1, a2, a3)
	case alSym("sub-i12"):
		return xaBeA64Imm12Word(3510632448, a1, a2, a3)
	case alSym("adds-i"):
		return xaBeA64Imm12Word(2969567232, a1, a2, a3)
	case alSym("subs-i"):
		return xaBeA64Imm12Word(4043309056, a1, a2, a3)
	case alSym("cmp-r"):
		return xaBeA64Dproc2Word(3942645760, 31, a1, a2)
	case alSym("cmp-i"):
		return xaBeA64Imm12Word(4043309056, 31, a1, a2)
	case alSym("cmn-i"):
		return xaBeA64Imm12Word(2969567232, 31, a1, a2)
	case alSym("cmp-r-asr63"):
		return xaBeA64Dproc2Word(3951098880, 31, a1, a2)
	case alSym("and-r"):
		return xaBeA64Dproc2Word(2315255808, a1, a2, a3)
	case alSym("orr-r"):
		return xaBeA64Dproc2Word(2852126720, a1, a2, a3)
	case alSym("eor-r"):
		return xaBeA64Dproc2Word(3388997632, a1, a2, a3)
	case alSym("orn-r"):
		return xaBeA64Dproc2Word(2854223872, a1, a2, a3)
	case alSym("mvn-r"):
		return xaBeA64Dproc2Word(2854223872, a1, 31, a2)
	case alSym("tst-r"):
		return xaBeA64Dproc2Word(3925868544, 31, a1, a2)
	case alSym("neg-r"):
		return xaBeA64Dproc2Word(3405774848, a1, 31, a2)
	case alSym("and-bm"):
		return xaBeA64BitmWord(2449473536, a1, a2, 1, a3, a4)
	case alSym("orr-bm"):
		return xaBeA64BitmWord(2986344448, a1, a2, 1, a3, a4)
	case alSym("eor-bm"):
		return xaBeA64BitmWord(3523215360, a1, a2, 1, a3, a4)
	case alSym("tst-bm"):
		return xaBeA64BitmWord(4060086272, 31, a1, 1, a2, a3)
	case alSym("and-bm0"):
		return xaBeA64BitmWord(2449473536, a1, a2, 0, a3, a4)
	case alSym("orr-bm0"):
		return xaBeA64BitmWord(2986344448, a1, a2, 0, a3, a4)
	case alSym("eor-bm0"):
		return xaBeA64BitmWord(3523215360, a1, a2, 0, a3, a4)
	case alSym("tst-bm0"):
		return xaBeA64BitmWord(4060086272, 31, a1, 0, a2, a3)
	case alSym("mul"):
		return xaBeA64Dproc2Word(2600500224, a1, a2, a3)
	case alSym("madd"):
		return xaBeA64Dproc3Word(2600468480, a1, a2, a3, a4)
	case alSym("msub"):
		return xaBeA64Dproc3Word(2600501248, a1, a2, a3, a4)
	case alSym("smulh"):
		return xaBeA64Dproc2Word(2604694528, a1, a2, a3)
	case alSym("umulh"):
		return xaBeA64Dproc2Word(2613083136, a1, a2, a3)
	case alSym("sdiv"):
		return xaBeA64Dproc2Word(2596277248, a1, a2, a3)
	case alSym("udiv"):
		return xaBeA64Dproc2Word(2596276224, a1, a2, a3)
	case alSym("lslv"):
		return xaBeA64Dproc2Word(2596282368, a1, a2, a3)
	case alSym("lsrv"):
		return xaBeA64Dproc2Word(2596283392, a1, a2, a3)
	case alSym("asrv"):
		return xaBeA64Dproc2Word(2596284416, a1, a2, a3)
	case alSym("rorv"):
		return xaBeA64Dproc2Word(2596285440, a1, a2, a3)
	case alSym("rorv32"):
		return xaBeA64Dproc2Word(448801792, a1, a2, a3)
	case alSym("ror-i32"):
		sh := xaBeA64ChkU(a3, 31, "ror-i32")
		return xaBeA64U32((327155712 | (alWrap(alShl(xaBeA64ChkReg31(a2, "rn"), 16)) | (alWrap(alShl(sh, 10)) | (alWrap(alShl(a2, 5)) | xaBeA64ChkReg31(a1, "rd"))))))
	case alSym("ubfm"):
		return xaBeA64BitmWord(3544186880, a1, a2, 1, a3, a4)
	case alSym("sbfm"):
		return xaBeA64BitmWord(2470445056, a1, a2, 1, a3, a4)
	case alSym("clz"):
		return xaBeA64Dproc2Word(3670020096, a1, a2, 0)
	case alSym("rbit"):
		return xaBeA64Dproc2Word(3670016000, a1, a2, 0)
	case alSym("rev"):
		return xaBeA64Dproc2Word(3670019072, a1, a2, 0)
	case alSym("rev32"):
		return xaBeA64Dproc2Word(1522534400, a1, a2, 0)
	case alSym("csel"):
		return xaBeA64U32((xaBeA64Dproc2Word(2592079872, a1, a2, a3) | alWrap(alShl(xaBeA64CcCode(a4), 12))))
	case alSym("cset"):
		inv := (xaBeA64CcCode(a2) ^ 1)
		return xaBeA64U32((xaBeA64Dproc2Word(2592080896, a1, 31, 31) | alWrap(alShl(inv, 12))))
	case alSym("ldur-x"):
		return xaBeA64LdstUnscaledWord(4164943872, a1, a2, a3)
	case alSym("stur-x"):
		return xaBeA64LdstUnscaledWord(4160749568, a1, a2, a3)
	case alSym("ldur-w"):
		return xaBeA64LdstUnscaledWord(3091202048, a1, a2, a3)
	case alSym("stur-w"):
		return xaBeA64LdstUnscaledWord(3087007744, a1, a2, a3)
	case alSym("ldursw-x"):
		return xaBeA64LdstUnscaledWord(3095396352, a1, a2, a3)
	case alSym("ldur-h"):
		return xaBeA64LdstUnscaledWord(2017460224, a1, a2, a3)
	case alSym("stur-h"):
		return xaBeA64LdstUnscaledWord(2013265920, a1, a2, a3)
	case alSym("ldursh-x"):
		return xaBeA64LdstUnscaledWord(2021654528, a1, a2, a3)
	case alSym("ldur-b"):
		return xaBeA64LdstUnscaledWord(943718400, a1, a2, a3)
	case alSym("stur-b"):
		return xaBeA64LdstUnscaledWord(939524096, a1, a2, a3)
	case alSym("ldursb-x"):
		return xaBeA64LdstUnscaledWord(947912704, a1, a2, a3)
	case alSym("ldur-d"):
		return xaBeA64LdstUnscaledWord(4232052736, a1, a2, a3)
	case alSym("stur-d"):
		return xaBeA64LdstUnscaledWord(4227858432, a1, a2, a3)
	case alSym("ldur-s"):
		return xaBeA64LdstUnscaledWord(3158310912, a1, a2, a3)
	case alSym("stur-s"):
		return xaBeA64LdstUnscaledWord(3154116608, a1, a2, a3)
	case alSym("ldur-q"):
		return xaBeA64LdstUnscaledWord(1019215872, a1, a2, a3)
	case alSym("stur-q"):
		return xaBeA64LdstUnscaledWord(1015021568, a1, a2, a3)
	case alSym("ldr-x"):
		return xaBeA64LdstScaledWord(4181721088, a1, a2, a3, 8)
	case alSym("str-x"):
		return xaBeA64LdstScaledWord(4177526784, a1, a2, a3, 8)
	case alSym("ldr-w"):
		return xaBeA64LdstScaledWord(3107979264, a1, a2, a3, 4)
	case alSym("str-w"):
		return xaBeA64LdstScaledWord(3103784960, a1, a2, a3, 4)
	case alSym("ldrsw-x"):
		return xaBeA64LdstScaledWord(3112173568, a1, a2, a3, 4)
	case alSym("ldr-h"):
		return xaBeA64LdstScaledWord(2034237440, a1, a2, a3, 2)
	case alSym("str-h"):
		return xaBeA64LdstScaledWord(2030043136, a1, a2, a3, 2)
	case alSym("ldrsh-x"):
		return xaBeA64LdstScaledWord(2038431744, a1, a2, a3, 2)
	case alSym("ldr-b"):
		return xaBeA64LdstScaledWord(960495616, a1, a2, a3, 1)
	case alSym("str-b"):
		return xaBeA64LdstScaledWord(956301312, a1, a2, a3, 1)
	case alSym("ldrsb-x"):
		return xaBeA64LdstScaledWord(964689920, a1, a2, a3, 1)
	case alSym("ldr-d"):
		return xaBeA64LdstScaledWord(4248829952, a1, a2, a3, 8)
	case alSym("str-d"):
		return xaBeA64LdstScaledWord(4244635648, a1, a2, a3, 8)
	case alSym("ldr-s"):
		return xaBeA64LdstScaledWord(3175088128, a1, a2, a3, 4)
	case alSym("str-s"):
		return xaBeA64LdstScaledWord(3170893824, a1, a2, a3, 4)
	case alSym("ldr-q"):
		return xaBeA64LdstScaledWord(1035993088, a1, a2, a3, 16)
	case alSym("str-q"):
		return xaBeA64LdstScaledWord(1031798784, a1, a2, a3, 16)
	case alSym("ldr-rx"):
		return xaBeA64LdstRegWord(4167067648, a1, a2, a3, a4)
	case alSym("str-rx"):
		return xaBeA64LdstRegWord(4162873344, a1, a2, a3, a4)
	case alSym("ldr-rw"):
		return xaBeA64LdstRegWord(3093325824, a1, a2, a3, a4)
	case alSym("str-rw"):
		return xaBeA64LdstRegWord(3089131520, a1, a2, a3, a4)
	case alSym("ldrsw-rx"):
		return xaBeA64LdstRegWord(3097520128, a1, a2, a3, a4)
	case alSym("ldr-rh"):
		return xaBeA64LdstRegWord(2019584000, a1, a2, a3, a4)
	case alSym("str-rh"):
		return xaBeA64LdstRegWord(2015389696, a1, a2, a3, a4)
	case alSym("ldrsh-rx"):
		return xaBeA64LdstRegWord(2023778304, a1, a2, a3, a4)
	case alSym("ldr-rb"):
		return xaBeA64LdstRegWord(945842176, a1, a2, a3, a4)
	case alSym("str-rb"):
		return xaBeA64LdstRegWord(941647872, a1, a2, a3, a4)
	case alSym("ldrsb-rx"):
		return xaBeA64LdstRegWord(950036480, a1, a2, a3, a4)
	case alSym("ldr-rd"):
		return xaBeA64LdstRegWord(4234176512, a1, a2, a3, a4)
	case alSym("str-rd"):
		return xaBeA64LdstRegWord(4229982208, a1, a2, a3, a4)
	case alSym("ldr-rs"):
		return xaBeA64LdstRegWord(3160434688, a1, a2, a3, a4)
	case alSym("str-rs"):
		return xaBeA64LdstRegWord(3156240384, a1, a2, a3, a4)
	case alSym("stp-pre"):
		return xaBeA64PairWord(2843738112, a1, a2, a3, a4)
	case alSym("ldp-post"):
		return xaBeA64PairWord(2831155200, a1, a2, a3, a4)
	case alSym("stp-off"):
		return xaBeA64PairWord(2835349504, a1, a2, a3, a4)
	case alSym("ldp-off"):
		return xaBeA64PairWord(2839543808, a1, a2, a3, a4)
	case alSym("stp-d-off"):
		return xaBeA64PairWord(1828716544, a1, a2, a3, a4)
	case alSym("ldp-d-off"):
		return xaBeA64PairWord(1832910848, a1, a2, a3, a4)
	case alSym("stp-q-off"):
		return xaBeA64PairWord(2902458368, a1, a2, a3, a4)
	case alSym("ldp-q-off"):
		return xaBeA64PairWord(2906652672, a1, a2, a3, a4)
	case alSym("ldar-x"):
		return xaBeA64Dproc2Word(3370122240, a1, a2, 0)
	case alSym("stlr-x"):
		return xaBeA64Dproc2Word(3365927936, a1, a2, 0)
	case alSym("ldaxr-x"):
		return xaBeA64Dproc2Word(3361733632, a1, a2, 0)
	case alSym("stlxr-x"):
		return xaBeA64Dproc2Word(3355507712, a2, a3, a1)
	case alSym("ldar-w"):
		return xaBeA64Dproc2Word(2296380416, a1, a2, 0)
	case alSym("stlr-w"):
		return xaBeA64Dproc2Word(2292186112, a1, a2, 0)
	case alSym("ldaxr-w"):
		return xaBeA64Dproc2Word(2287991808, a1, a2, 0)
	case alSym("stlxr-w"):
		return xaBeA64Dproc2Word(2281765888, a2, a3, a1)
	case alSym("ldar-h"):
		return xaBeA64Dproc2Word(1222638592, a1, a2, 0)
	case alSym("stlr-h"):
		return xaBeA64Dproc2Word(1218444288, a1, a2, 0)
	case alSym("ldaxr-h"):
		return xaBeA64Dproc2Word(1214249984, a1, a2, 0)
	case alSym("stlxr-h"):
		return xaBeA64Dproc2Word(1208024064, a2, a3, a1)
	case alSym("ldar-b"):
		return xaBeA64Dproc2Word(148896768, a1, a2, 0)
	case alSym("stlr-b"):
		return xaBeA64Dproc2Word(144702464, a1, a2, 0)
	case alSym("ldaxr-b"):
		return xaBeA64Dproc2Word(140508160, a1, a2, 0)
	case alSym("stlxr-b"):
		return xaBeA64Dproc2Word(134282240, a2, a3, a1)
	case alSym("dmb-ish"):
		return 3573758911
	case alSym("dsb-ish"):
		return 3573758879
	case alSym("isb"):
		return 3573759967
	case alSym("yield"):
		return 3573751871
	case alSym("clrex"):
		return 3573759839
	case alSym("b"):
		return xaBeA64BranchWord(335544320, a1, pcVaddr, lbls)
	case alSym("bl"):
		return xaBeA64BranchWord(2483027968, a1, pcVaddr, lbls)
	case alSym("bcond"):
		return xaBeA64BcondWord(a1, a2, pcVaddr, lbls)
	case alSym("cbz"):
		return xaBeA64CbzWord(nil, a1, a2, pcVaddr, lbls)
	case alSym("cbnz"):
		return xaBeA64CbzWord(true, a1, a2, pcVaddr, lbls)
	case alSym("tbz"):
		return xaBeA64TbzWord(nil, a1, a2, a3, pcVaddr, lbls)
	case alSym("tbnz"):
		return xaBeA64TbzWord(true, a1, a2, a3, pcVaddr, lbls)
	case alSym("br"):
		return xaBeA64Dproc2Word(3592355840, 0, a1, 0)
	case alSym("blr"):
		return xaBeA64Dproc2Word(3594452992, 0, a1, 0)
	case alSym("ret"):
		return 3596551104
	case alSym("svc"):
		return xaBeA64U32((3556769793 | alWrap(alShl(xaBeA64ChkU(a1, 65535, "svc"), 5))))
	case alSym("brk"):
		return xaBeA64U32((3558866944 | alWrap(alShl(xaBeA64ChkU(a1, 65535, "brk"), 5))))
	case alSym("nop"):
		return 3573751839
	case alSym("dc-cvau"):
		return xaBeA64U32((3574299424 | xaBeA64ChkReg31(a1, "dc-cvau")))
	case alSym("ic-ivau"):
		return xaBeA64U32((3574297888 | xaBeA64ChkReg31(a1, "ic-ivau")))
	case alSym("mrs-ctr-el0"):
		return xaBeA64U32((3577413664 | xaBeA64ChkReg31(a1, "mrs-ctr-el0")))
	case alSym("msr-tpidr"):
		return xaBeA64U32((3575369792 | xaBeA64ChkReg31(a1, "msr")))
	case alSym("mrs-tpidr"):
		return xaBeA64U32((3577466944 | xaBeA64ChkReg31(a1, "mrs")))
	case alSym("mrs-cntvct"):
		return xaBeA64U32((3577471040 | xaBeA64ChkReg31(a1, "cntvct")))
	case alSym("fadd-d"):
		return xaBeA64Dproc2Word(509618176, a1, a2, a3)
	case alSym("fsub-d"):
		return xaBeA64Dproc2Word(509622272, a1, a2, a3)
	case alSym("fmul-d"):
		return xaBeA64Dproc2Word(509609984, a1, a2, a3)
	case alSym("fdiv-d"):
		return xaBeA64Dproc2Word(509614080, a1, a2, a3)
	case alSym("fsqrt-d"):
		return xaBeA64Dproc2Word(509722624, a1, a2, 0)
	case alSym("fmadd-d"):
		return xaBeA64Dproc3Word(524288000, a1, a2, a3, a4)
	case alSym("fcmp-d"):
		return xaBeA64Dproc2Word(509616128, 0, a1, a2)
	case alSym("fmov-dd"):
		return xaBeA64Dproc2Word(509624320, a1, a2, 0)
	case alSym("fmov-dx"):
		return xaBeA64Dproc2Word(2657550336, a1, a2, 0)
	case alSym("fmov-xd"):
		return xaBeA64Dproc2Word(2657484800, a1, a2, 0)
	case alSym("scvtf-dx"):
		return xaBeA64Dproc2Word(2657222656, a1, a2, 0)
	case alSym("fcvtzs-xd"):
		return xaBeA64Dproc2Word(2658664448, a1, a2, 0)
	case alSym("fadd-s"):
		return xaBeA64Dproc2Word(505423872, a1, a2, a3)
	case alSym("fsub-s"):
		return xaBeA64Dproc2Word(505427968, a1, a2, a3)
	case alSym("fmul-s"):
		return xaBeA64Dproc2Word(505415680, a1, a2, a3)
	case alSym("fdiv-s"):
		return xaBeA64Dproc2Word(505419776, a1, a2, a3)
	case alSym("fsqrt-s"):
		return xaBeA64Dproc2Word(505528320, a1, a2, 0)
	case alSym("fmadd-s"):
		return xaBeA64Dproc3Word(520093696, a1, a2, a3, a4)
	case alSym("fcmp-s"):
		return xaBeA64Dproc2Word(505421824, 0, a1, a2)
	case alSym("fmov-ss"):
		return xaBeA64Dproc2Word(505430016, a1, a2, 0)
	case alSym("fmov-sx"):
		return xaBeA64Dproc2Word(505872384, a1, a2, 0)
	case alSym("fmov-xs"):
		return xaBeA64Dproc2Word(505806848, a1, a2, 0)
	case alSym("fcvt-ds"):
		return xaBeA64Dproc2Word(505593856, a1, a2, 0)
	case alSym("fcvt-sd"):
		return xaBeA64Dproc2Word(509755392, a1, a2, 0)
	case alSym("cnt-8b"):
		return xaBeA64Dproc2Word(237000704, a1, a2, 0)
	case alSym("addv-8b"):
		return xaBeA64Dproc2Word(238139392, a1, a2, 0)
	case alSym("v-add"):
		return xaBeA64Dproc2Word((237011968 | xaBeA64VArrBits(a1, true)), a2, a3, a4)
	case alSym("v-mul"):
		return xaBeA64Dproc2Word((237018112 | xaBeA64VArrBits(a1, nil)), a2, a3, a4)
	case alSym("v-mla"):
		return xaBeA64Dproc2Word((237016064 | xaBeA64VArrBits(a1, nil)), a2, a3, a4)
	case alSym("v-cmeq"):
		return xaBeA64Dproc2Word((773884928 | xaBeA64VArrBits(a1, true)), a2, a3, a4)
	case alSym("v-fadd"):
		return xaBeA64Dproc2Word((237032448 | xaBeA64VFpArrBits(a1)), a2, a3, a4)
	case alSym("v-fmul"):
		return xaBeA64Dproc2Word((773905408 | xaBeA64VFpArrBits(a1)), a2, a3, a4)
	case alSym("v-fmla"):
		return xaBeA64Dproc2Word((237030400 | xaBeA64VFpArrBits(a1)), a2, a3, a4)
	case alSym("v-fcmeq"):
		return xaBeA64Dproc2Word((237036544 | xaBeA64VFpArrBits(a1)), a2, a3, a4)
	case alSym("v-orr"):
		return xaBeA64Dproc2Word(
			(245373952 | func() any {
				__xar_case_k_2 := a1
				switch __xar_case_k_2 {
				case alSym("b8"):
					return 0
				case alSym("b16"):
					return 1073741824
				default:
					panic("Invalid AArch64 NEON orr arrangement")
				}
			}()),
			a2,
			a3,
			a4,
		)
	case alSym("v-mov"):
		return xaBeA64Dproc2Word(1319115776, a1, a2, a2)
	case alSym("v-fcvtl"):
		return xaBeA64Dproc2Word(241268736, a1, a2, 0)
	case alSym("v-fcvtl2"):
		return xaBeA64Dproc2Word(1315010560, a1, a2, 0)
	case alSym("v-sxtl"):
		return xaBeA64Dproc2Word(253797376, a1, a2, 0)
	case alSym("v-ushr"):
		return xaBeA64VShrWord(788530176, a1, a2, a3, a4)
	case alSym("v-usra"):
		return xaBeA64VShrWord(788534272, a1, a2, a3, a4)
	case alSym("v-addv"):
		return xaBeA64Dproc2Word((238139392 | xaBeA64VAcrossBits(a1)), a2, a3, 0)
	case alSym("v-sminv"):
		return xaBeA64Dproc2Word((238135296 | xaBeA64VAcrossBits(a1)), a2, a3, 0)
	case alSym("v-smaxv"):
		return xaBeA64Dproc2Word((238069760 | xaBeA64VAcrossBits(a1)), a2, a3, 0)
	case alSym("v-addp-d"):
		return xaBeA64Dproc2Word(1592899584, a1, a2, 0)
	case alSym("v-faddp-d"):
		return xaBeA64Dproc2Word(2121324544, a1, a2, 0)
	case alSym("v-dup-gpr"):
		ab := xaBeA64VArrBits(a1, true)
		return xaBeA64VCopyWord((234884096 | (ab & 1073741824)), xaBeA64VArrEbits(a1), a2, a3, 0)
	case alSym("v-dup-elt"):
		ab := xaBeA64VArrBits(a1, true)
		return xaBeA64VCopyWord((234882048 | (ab & 1073741824)), xaBeA64VArrEbits(a1), a2, a3, a4)
	case alSym("v-dup-s"):
		return xaBeA64VCopyWord(1577059328, 32, a1, a2, a3)
	case alSym("v-dup-d"):
		return xaBeA64VCopyWord(1577059328, 64, a1, a2, a3)
	case alSym("v-umov-b"):
		return xaBeA64VCopyWord(234896384, 8, a1, a2, a3)
	case alSym("v-umov-h"):
		return xaBeA64VCopyWord(234896384, 16, a1, a2, a3)
	case alSym("v-umov-s"):
		return xaBeA64VCopyWord(234896384, 32, a1, a2, a3)
	case alSym("v-umov-d"):
		return xaBeA64VCopyWord(1308638208, 64, a1, a2, a3)
	case alSym("v-smov-b"):
		return xaBeA64VCopyWord(1308634112, 8, a1, a2, a3)
	case alSym("v-smov-h"):
		return xaBeA64VCopyWord(1308634112, 16, a1, a2, a3)
	case alSym("v-smov-s"):
		return xaBeA64VCopyWord(1308634112, 32, a1, a2, a3)
	case alSym("v-movi0"):
		return xaBeA64U32((1862329344 | xaBeA64ChkReg31(a1, "rd")))
	case alSym("ldr-rq"):
		return xaBeA64LdstRegWord(1021339648, a1, a2, a3, a4)
	case alSym("str-rq"):
		return xaBeA64LdstRegWord(1017145344, a1, a2, a3, a4)
	default:
		panic(alCat("Unknown AArch64 opcode: ", alStr(op)))
	}
}

// Split a 64-bit integer into its four 16-bit unsigned halfwords (hw0..hw3) for MOVZ/MOVN/MOVK synthesis.
func xaBeA64U64Chunks(n any) any {
	w0 := alMod(n, 65536)
	q0 := alDiv((n - w0), 65536)
	w1 := alMod(q0, 65536)
	q1 := alDiv((q0 - w1), 65536)
	w2 := alMod(q1, 65536)
	q2 := alDiv((q1 - w2), 65536)
	w3 := alMod(q2, 65536)
	return []any{w0, w1, w2, w3}
}

// Count how many 16-bit chunks equal 0 or 0xffff to choose the shorter MOVZ vs MOVN immediate sequence.
func xaBeA64CountEq(xs XaBeA64I64List, v int64, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return xaBeA64CountEq(
			alTail(xs),
			v,
			func() any { if (alHead(xs) == v) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Emit minimal MOVZ/MOVN + MOVK instructions skipping all-zero (or all-one) 16-bit halfwords.
func xaBeA64EmitImm64MovkLoop(rd any, chunks any, hw any, started any, invP any, acc any) any {
	if (chunks == nil) {
		return acc
	} else {
		w := alHead(chunks)
		skip := func() any { if alTruthy(invP) { return (w == 65535) }; return (w == 0) }()
		if alTruthy(skip) {
			return xaBeA64EmitImm64MovkLoop(rd, alTail(chunks), alWrap((hw + 1)), started, invP, acc)
		} else {
			ins := func() any {
				if alTruthy(started) {
					return []any{alSym("movk"), rd, w, hw}
				} else if alTruthy(invP) {
					return []any{alSym("movn"), rd, (w ^ 65535), hw}
				} else {
					return []any{alSym("movz"), rd, w, hw}
				}
			}()
			return xaBeA64EmitImm64MovkLoop(rd, alTail(chunks), alWrap((hw + 1)), true, invP, alCons(ins, acc))
		}
	}
}

// Materialize any 64-bit constant into `rd` using 1-word logical-immediate ORR when encodable,
// else the shortest MOVZ/MOVN + MOVK sequence.
func xaBeA64EmitImm64Onto(rd any, val any, acc any) any {
	cs := xaBeA64U64Chunks(val)
	n0 := xaBeA64CountEq(cs, 0, 0)
	nf := xaBeA64CountEq(cs, 65535, 0)
	if (n0 == 4) {
		return alCons([]any{alSym("movz"), rd, 0, 0}, acc)
	} else if (nf == 4) {
		return alCons([]any{alSym("movn"), rd, 0, 0}, acc)
	} else if ((rd < 31) && (n0 < 3) && (nf < 3)) {
		bm := xaBeA64EncodeBitmask(val)
		if (!(bm == nil)) {
			return alCons([]any{
				func() any { if (nth(0, bm) == 1) { return alSym("orr-bm") }; return alSym("orr-bm0") }(),
				rd,
				31,
				nth(1, bm),
				nth(2, bm),
			}, acc)
		} else if (nf > n0) {
			return xaBeA64EmitImm64MovkLoop(rd, cs, 0, nil, true, acc)
		} else {
			return xaBeA64EmitImm64MovkLoop(rd, cs, 0, nil, nil, acc)
		}
	} else if (nf > n0) {
		return xaBeA64EmitImm64MovkLoop(rd, cs, 0, nil, true, acc)
	} else {
		return xaBeA64EmitImm64MovkLoop(rd, cs, 0, nil, nil, acc)
	}
}

// Bitmask encoder: returns (list n immr imms) for N=1 (64b) and N=0 (32/16/8/4/2b) or nil
// Find the lowest set bit position `r` and shifted remainder of a candidate bitmask pattern.
func xaBeA64BitmaskMatchLoop(w any, r any) any {
	if (r >= 64) {
		return nil
	} else {
		lsb := alMod(w, 2)
		next := alDiv((w - lsb), 2)
		if (lsb == 1) {
			return alCons(r, w)
		} else {
			return xaBeA64BitmaskMatchLoop(next, alWrap((r + 1)))
		}
	}
}

// Verify that a shifted value consists solely of a contiguous run of 1-bits and return its length, or nil.
func xaBeA64CountOnesU64(w any, acc any) any {
	if alEqual(w, 0) {
		return acc
	} else {
		b := alMod(w, 2)
		if (b == 0) {
			return nil
		} else {
			return xaBeA64CountOnesU64(alDiv((w - 1), 2), alWrap((acc + 1)))
		}
	}
}

// Attempt ARMv8 N=0 repeating sub-element bitmask encoding (element width 2/4/8/16/32 bits).
func xaBeA64EncodeBitmaskSubOne(u any, esize any, mode any, mult any) any {
	pat := alMod(u, mode)
	if ((pat == 0) || (pat == alWrap((mode - 1))) || (!(alEqual(u, (pat * mult))))) {
		return nil
	} else {
		emask := alWrap((mode - 1))
		if ((pat & 1) == 0) {
			m := xaBeA64BitmaskMatchLoop(pat, 0)
			r := alHead(m)
			k := xaBeA64CountOnesU64(alTail(m), 0)
			if ((!(k == nil)) && (k >= 1) && (k < esize)) {
				return []any{
					0,
					(alWrap((esize - r)) & alWrap((esize - 1))),
					alWrap((alWrap((64 - alWrap((2 * esize)))) + alWrap((k - 1)))),
				}
			} else {
				return nil
			}
		} else {
			invP := alWrap((emask - pat))
			m := xaBeA64BitmaskMatchLoop(invP, 0)
			r0 := alHead(m)
			k0 := xaBeA64CountOnesU64(alTail(m), 0)
			if ((!(k0 == nil)) && (k0 >= 1) && (k0 < esize)) {
				k := alWrap((esize - k0))
				r := (alWrap((r0 + k0)) & alWrap((esize - 1)))
				return []any{
					0,
					(alWrap((esize - r)) & alWrap((esize - 1))),
					alWrap((alWrap((64 - alWrap((2 * esize)))) + alWrap((k - 1)))),
				}
			} else {
				return nil
			}
		}
	}
}

// Search ARMv8 sub-64-bit repeating element widths (32..2) for a valid N=0 logical immediate encoding.
func xaBeA64EncodeBitmaskSub(u any, esizes any) any {
	if (esizes == nil) {
		return nil
	} else {
		e := alHead(esizes)
		mode := func() any {
			__xar_case_k := e
			switch __xar_case_k {
			case 32:
				return 4294967296
			case 16:
				return 65536
			case 8:
				return 256
			case 4:
				return 16
			default:
				return 4
			}
		}()
		mult := func() any {
			__xar_case_k := e
			switch __xar_case_k {
			case 32:
				return 4294967297
			case 16:
				return 281479271743489
			case 8:
				return 72340172838076673
			case 4:
				return 1229782938247303441
			default:
				return 6148914691236517205
			}
		}()
		hit := xaBeA64EncodeBitmaskSubOne(u, e, mode, mult)
		if (!(hit == nil)) {
			return hit
		} else {
			return xaBeA64EncodeBitmaskSub(u, alTail(esizes))
		}
	}
}

// Encode a 64-bit integer as an ARMv8 logical bitmask immediate `(N immr imms)` for AND/ORR/EOR/TST, or nil.
func xaBeA64EncodeBitmask(val any) any {
	u := alMod(val, alBigInt("18446744073709551616"))
	if (alEqual(u, 0) || alEqual(u, alBigInt("18446744073709551615"))) {
		return nil
	} else {
		invU := (alBigInt("18446744073709551615") - u)
		lo1 := alMod(u, 2)
		n1 := func() any {
			if (lo1 == 0) {
				m := xaBeA64BitmaskMatchLoop(u, 0)
				r := alHead(m)
				k := xaBeA64CountOnesU64(alTail(m), 0)
				if ((!(k == nil)) && (k >= 1) && (k <= 63)) {
					return []any{1, (alWrap((64 - r)) & 63), alWrap((k - 1))}
				} else {
					return nil
				}
			} else {
				m := xaBeA64BitmaskMatchLoop(invU, 0)
				r0 := alHead(m)
				k0 := xaBeA64CountOnesU64(alTail(m), 0)
				if ((!(k0 == nil)) && (k0 >= 1) && (k0 <= 63)) {
					k := alWrap((64 - k0))
					r := alMod(alWrap((r0 + k0)), 64)
					return []any{1, (alWrap((64 - r)) & 63), alWrap((k - 1))}
				} else {
					return nil
				}
			}
		}()
		if (!(n1 == nil)) {
			return n1
		} else {
			return xaBeA64EncodeBitmaskSub(u, []any{32, 16, 8, 4, 2})
		}
	}
}

// Convert an N=1 bitmask opcode (`and-bm`/`orr-bm`/`eor-bm`/`tst-bm`) to its N=0 (`*-bm0`) variant.
func xaBeA64Bm0Op(bmOp any) any {
	__xar_case_k := bmOp
	switch __xar_case_k {
	case alSym("and-bm"):
		return alSym("and-bm0")
	case alSym("orr-bm"):
		return alSym("orr-bm0")
	case alSym("eor-bm"):
		return alSym("eor-bm0")
	case alSym("tst-bm"):
		return alSym("tst-bm0")
	default:
		return bmOp
	}
}

// Emit a single-instruction logical immediate when the mask encodes cleanly, else materialize via `tmp`.
func xaBeA64EmitBitmOpOnto(bmOp any, rrOp any, rd any, rn any, val any, tmp any, acc any) any {
	bm := xaBeA64EncodeBitmask(val)
	if (!(bm == nil)) {
		op := func() any { if (nth(0, bm) == 1) { return bmOp }; return xaBeA64Bm0Op(bmOp) }()
		return alCons([]any{op, rd, rn, nth(1, bm), nth(2, bm)}, acc)
	} else {
		__th_1 := acc
		__th_2 := xaBeA64EmitImm64Onto(tmp, val, __th_1)
		return alCons([]any{rrOp, rd, rn, tmp}, __th_2)
	}
}

// Emit `rd = rn + off` using ADD/SUB imm12, shifted imm12 (<<12), 2-step 24-bit imm, or imm64 + ADD/ADD-EXT.
func xaBeA64EmitAddOffOnto(rd any, rn any, off any, tmp any, acc any) any {
	if alEqual(off, 0) {
		if (rd == rn) {
			return acc
		} else {
			return alCons([]any{alSym("mov-rr"), rd, rn}, acc)
		}
	} else if ((off > 0) && (off <= 4095)) {
		return alCons([]any{alSym("add-i"), rd, rn, off}, acc)
	} else if ((off < 0) && (off >= -4095)) {
		return alCons([]any{alSym("sub-i"), rd, rn, (0 - off)}, acc)
	} else if ((off > 0) && (off <= 16773120) && (alMod(off, 4096) == 0)) {
		return alCons([]any{alSym("add-i12"), rd, rn, alDiv(off, 4096)}, acc)
	} else if ((off < 0) && (off >= -16773120) && (alMod((0 - off), 4096) == 0)) {
		return alCons([]any{alSym("sub-i12"), rd, rn, alDiv((0 - off), 4096)}, acc)
	} else if ((off > 0) && (off <= 16777215)) {
		hi := alDiv(off, 4096)
		lo := (off & 4095)
		__th_1 := acc
		__th_2 := alCons([]any{alSym("add-i12"), rd, rn, hi}, __th_1)
		return alCons([]any{alSym("add-i"), rd, rd, lo}, __th_2)
	} else if ((off < 0) && (off >= -16777215)) {
		a := (0 - off)
		hi := alDiv(a, 4096)
		lo := (a & 4095)
		__th_1 := acc
		__th_2 := alCons([]any{alSym("sub-i12"), rd, rn, hi}, __th_1)
		return alCons([]any{alSym("sub-i"), rd, rd, lo}, __th_2)
	} else {
		treg := func() any { if ((rd == rn) || (rd == 31)) { return tmp }; return rd }()
		__th_1 := acc
		__th_2 := xaBeA64EmitImm64Onto(treg, off, __th_1)
		return alCons([]any{
			func() any { if ((rd == 31) || (rn == 31)) { return alSym("add-ext") }; return alSym("add-r") }(),
			rd,
			rn,
			treg,
		}, __th_2)
	}
}

// Smart load/store with arbitrary offset:
// `width-kind`: 'x 'w 'sw 'h 'sh 'b 'sb 'd 's 'q
// Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its unscaled LDUR* mnemonic.
func xaBeA64LdUnscaledOp(wk any) any {
	__xar_case_k := wk
	switch __xar_case_k {
	case alSym("x"):
		return alSym("ldur-x")
	case alSym("w"):
		return alSym("ldur-w")
	case alSym("sw"):
		return alSym("ldursw-x")
	case alSym("h"):
		return alSym("ldur-h")
	case alSym("sh"):
		return alSym("ldursh-x")
	case alSym("b"):
		return alSym("ldur-b")
	case alSym("sb"):
		return alSym("ldursb-x")
	case alSym("d"):
		return alSym("ldur-d")
	case alSym("s"):
		return alSym("ldur-s")
	case alSym("q"):
		return alSym("ldur-q")
	default:
		return alSym("ldur-x")
	}
}

// Map a width-kind symbol (`x/w/h/b/d/s/q`) to its unscaled STUR* mnemonic.
func xaBeA64StUnscaledOp(wk any) any {
	__xar_case_k := wk
	switch __xar_case_k {
	case alSym("x"):
		return alSym("stur-x")
	case alSym("w"):
		return alSym("stur-w")
	case alSym("h"):
		return alSym("stur-h")
	case alSym("b"):
		return alSym("stur-b")
	case alSym("d"):
		return alSym("stur-d")
	case alSym("s"):
		return alSym("stur-s")
	case alSym("q"):
		return alSym("stur-q")
	default:
		return alSym("stur-x")
	}
}

// Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its scaled unsigned-offset LDR* mnemonic.
func xaBeA64LdScaledOp(wk any) any {
	__xar_case_k := wk
	switch __xar_case_k {
	case alSym("x"):
		return alSym("ldr-x")
	case alSym("w"):
		return alSym("ldr-w")
	case alSym("sw"):
		return alSym("ldrsw-x")
	case alSym("h"):
		return alSym("ldr-h")
	case alSym("sh"):
		return alSym("ldrsh-x")
	case alSym("b"):
		return alSym("ldr-b")
	case alSym("sb"):
		return alSym("ldrsb-x")
	case alSym("d"):
		return alSym("ldr-d")
	case alSym("s"):
		return alSym("ldr-s")
	case alSym("q"):
		return alSym("ldr-q")
	default:
		return alSym("ldr-x")
	}
}

// Map a width-kind symbol (`x/w/h/b/d/s/q`) to its scaled unsigned-offset STR* mnemonic.
func xaBeA64StScaledOp(wk any) any {
	__xar_case_k := wk
	switch __xar_case_k {
	case alSym("x"):
		return alSym("str-x")
	case alSym("w"):
		return alSym("str-w")
	case alSym("h"):
		return alSym("str-h")
	case alSym("b"):
		return alSym("str-b")
	case alSym("d"):
		return alSym("str-d")
	case alSym("s"):
		return alSym("str-s")
	case alSym("q"):
		return alSym("str-q")
	default:
		return alSym("str-x")
	}
}

// Return the natural byte alignment/scale (1, 2, 4, 8, or 16) for a load/store width-kind.
func xaBeA64WkScale(wk any) any {
	__xar_case_k := wk
	switch __xar_case_k {
	case alSym("x"), alSym("d"):
		return 8
	case alSym("w"), alSym("sw"), alSym("s"):
		return 4
	case alSym("h"), alSym("sh"):
		return 2
	case alSym("b"), alSym("sb"):
		return 1
	case alSym("q"):
		return 16
	default:
		return 8
	}
}

// Test whether an offset fits directly in either LDUR/STUR simm9 [-256, 255] or scaled imm12.
func xaBeA64OffDirectP(off any, scale any) any {
	return (((off >= -256) && (off <= 255)) ||
		((off >= 0) && (off <= (4095 * scale)) && alEqual(alMod(off, scale), 0)))
}

// Emit a load from `[rn + off]` using LDUR/LDR, 2-insn `add-i12/sub-i12 + mem` for 24-bit offsets, else addr + LDR.
func xaBeA64EmitLoadOffOnto(wk any, rt any, rn any, off any, tmpHint any, acc any) any {
	scale := xaBeA64WkScale(wk)
	if ((off >= -256) && (off <= 255)) {
		return alCons([]any{xaBeA64LdUnscaledOp(wk), rt, rn, off}, acc)
	} else if ((off >= 0) && (off <= (4095 * scale)) && alEqual(alMod(off, scale), 0)) {
		return alCons([]any{xaBeA64LdScaledOp(wk), rt, rn, off}, acc)
	} else {
		isFp := (alEq(wk, alSym("d")) || alEq(wk, alSym("s")) || alEq(wk, alSym("q")))
		areg := func() any {
			if (!alTruthy(isFp)) {
				if ((rt >= 0) && (rt <= 30) && (!(rt == rn))) {
					return rt
				} else {
					return tmpHint
				}
			} else {
				return tmpHint
			}
		}()
		if ((off > 0) && (off <= 16777215)) {
			hi := alDiv(off, 4096)
			lo := (off & 4095)
			if (alMod(lo, scale) == 0) {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("add-i12"), areg, rn, hi}, __th_1)
				return alCons([]any{xaBeA64LdScaledOp(wk), rt, areg, lo}, __th_2)
			} else if (lo <= 255) {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("add-i12"), areg, rn, hi}, __th_1)
				return alCons([]any{xaBeA64LdUnscaledOp(wk), rt, areg, lo}, __th_2)
			} else {
				acc1 := xaBeA64EmitAddOffOnto(
					areg,
					rn,
					off,
					func() any { if (areg == 17) { return 16 }; return 17 }(),
					acc,
				)
				return alCons([]any{xaBeA64LdScaledOp(wk), rt, areg, 0}, acc1)
			}
		} else if ((off < -256) &&
			(off >= -16777215) &&
			(alDiv((0 - off), 4096) > 0) &&
			(((0 - off) & 4095) <= 256)) {
			a := (0 - off)
			hi := alDiv(a, 4096)
			lo := (a & 4095)
			__th_1 := acc
			__th_2 := alCons([]any{alSym("sub-i12"), areg, rn, hi}, __th_1)
			return alCons([]any{xaBeA64LdUnscaledOp(wk), rt, areg, alWrap((0 - lo))}, __th_2)
		} else {
			acc1 := xaBeA64EmitAddOffOnto(
				areg,
				rn,
				off,
				func() any { if (areg == 17) { return 16 }; return 17 }(),
				acc,
			)
			return alCons([]any{xaBeA64LdScaledOp(wk), rt, areg, 0}, acc1)
		}
	}
}

// Emit a store to `[rn + off]` using STUR/STR, 2-insn `add-i12/sub-i12 + mem` for 24-bit offsets, else addr + STR
// (preserving live `rt`/`rn` and adjusting `off` by +16 if an emergency stack push is needed when `rn == sp`).
func xaBeA64EmitStoreOffOnto(wk any, rt any, rn any, off any, tmpHint any, acc any) any {
	scale := xaBeA64WkScale(wk)
	if ((off >= -256) && (off <= 255)) {
		return alCons([]any{xaBeA64StUnscaledOp(wk), rt, rn, off}, acc)
	} else if ((off >= 0) && (off <= (4095 * scale)) && alEqual(alMod(off, scale), 0)) {
		return alCons([]any{xaBeA64StScaledOp(wk), rt, rn, off}, acc)
	} else {
		isFp := (alEq(wk, alSym("d")) || alEq(wk, alSym("s")) || alEq(wk, alSym("q")))
		cand := func() any { if ((!alTruthy(isFp)) && (tmpHint == rt)) { return func() any { if (tmpHint == 17) { return 16 }; return 17 }() }; return tmpHint }()
		areg := func() any { if (cand == rn) { return func() any { if (cand == 17) { return 16 }; return 17 }() }; return cand }()
		if (((!alTruthy(isFp)) && (areg == rt)) || (areg == rn)) {
			sreg := func() any {
				if ((!(rt == 15)) && (!(rn == 15))) {
					return 15
				} else if ((!(rt == 14)) && (!(rn == 14))) {
					return 14
				} else {
					return 13
				}
			}()
			__th_1 := acc
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
			__th_3 := alCons([]any{alSym("str-x"), sreg, 31, 0}, __th_2)
			__th_4 := xaBeA64EmitAddOffOnto(
				sreg,
				rn,
				func() any { if (rn == 31) { return alWrap((off + 16)) }; return off }(),
				sreg,
				__th_3,
			)
			__th_5 := alCons([]any{xaBeA64StScaledOp(wk), rt, sreg, 0}, __th_4)
			__th_6 := alCons([]any{alSym("ldr-x"), sreg, 31, 0}, __th_5)
			return alCons([]any{alSym("add-i"), 31, 31, 16}, __th_6)
		} else if ((off > 0) && (off <= 16777215)) {
			hi := alDiv(off, 4096)
			lo := (off & 4095)
			if (alMod(lo, scale) == 0) {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("add-i12"), areg, rn, hi}, __th_1)
				return alCons([]any{xaBeA64StScaledOp(wk), rt, areg, lo}, __th_2)
			} else if (lo <= 255) {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("add-i12"), areg, rn, hi}, __th_1)
				return alCons([]any{xaBeA64StUnscaledOp(wk), rt, areg, lo}, __th_2)
			} else {
				acc1 := xaBeA64EmitAddOffOnto(
					areg,
					rn,
					off,
					func() any { if (areg == 17) { return 16 }; return 17 }(),
					acc,
				)
				return alCons([]any{xaBeA64StScaledOp(wk), rt, areg, 0}, acc1)
			}
		} else if ((off < -256) &&
			(off >= -16777215) &&
			(alDiv((0 - off), 4096) > 0) &&
			(((0 - off) & 4095) <= 256)) {
			a := (0 - off)
			hi := alDiv(a, 4096)
			lo := (a & 4095)
			__th_1 := acc
			__th_2 := alCons([]any{alSym("sub-i12"), areg, rn, hi}, __th_1)
			return alCons([]any{xaBeA64StUnscaledOp(wk), rt, areg, alWrap((0 - lo))}, __th_2)
		} else {
			acc1 := xaBeA64EmitAddOffOnto(
				areg,
				rn,
				off,
				func() any { if (areg == 17) { return 16 }; return 17 }(),
				acc,
			)
			return alCons([]any{xaBeA64StScaledOp(wk), rt, areg, 0}, acc1)
		}
	}
}

// Compute the byte padding needed to advance `pos` to the next multiple of `align`.
func xaBeA64AlignPad(pos any, align any) any {
	rem := alMod(pos, align)
	if alEqual(rem, 0) {
		return 0
	} else {
		return (align - rem)
	}
}

// Test whether an assembler form is a data/directive item rather than an executable instruction.
func xaBeA64DataFormP(op any) any {
	return (alEq(op, alSym("lbl")) ||
		alEq(op, alSym("align8")) ||
		alEq(op, alSym("align16")) ||
		alEq(op, alSym("u64")) ||
		alEq(op, alSym("u64-lbl")) ||
		alEq(op, alSym("addr")) ||
		alEq(op, alSym("bytes")) ||
		alEq(op, alSym("zeros")))
}

// Bind queued label names to a virtual address and code/data flag, rejecting duplicate definitions.
func xaBeA64BindPending(pending any, vaddr any, codeP any, lbls any) any {
	if (pending == nil) {
		return lbls
	} else {
		nm := alHead(pending)
		if alHas(lbls, nm) {
			panic(alCat("Duplicate AArch64 label: ", alStr(nm)))
		} else {
			return xaBeA64BindPending(alTail(pending), vaddr, codeP, alPut(lbls, nm, alCons(vaddr, codeP)))
		}
	}
}

// Return the encoded byte length of one AArch64 instruction, far-branch pair (8B), or data directive.
func xaBeA64FormSize(form any, pos any) any {
	op := alHead(form)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"):
		return 0
	case alSym("align8"):
		return xaBeA64AlignPad(pos, 8)
	case alSym("align16"):
		return xaBeA64AlignPad(pos, 16)
	case alSym("u64"), alSym("u64-lbl"), alSym("addr"):
		return 8
	case alSym("bytes"):
		return alLen(nth(1, form))
	case alSym("zeros"):
		cnt := nth(1, form)
		if (cnt > 0) {
			return cnt
		} else {
			return 0
		}
	case alSym("adr-lbl"), alSym("bcond-far"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz-far"), alSym("tbnz-far"):
		return 8
	default:
		return 4
	}
}

// Pass-1 layout walk assigning virtual addresses to all labels and checking 4-byte instruction alignment.
func xaBeA64LayoutLoop(forms any, pos any, vbase any, pending any, lbls any) any {
	if (forms == nil) {
		return alCons(pos, xaBeA64BindPending(pending, (vbase + pos), nil, lbls))
	} else {
		form := alHead(forms)
		op := alHead(form)
		if alEq(op, alSym("lbl")) {
			return xaBeA64LayoutLoop(alTail(forms), pos, vbase, alCons(nth(1, form), pending), lbls)
		} else if (alEq(op, alSym("align8")) || alEq(op, alSym("align16"))) {
			pad := xaBeA64AlignPad(pos, func() any { if alEq(op, alSym("align16")) { return 16 }; return 8 }())
			return xaBeA64LayoutLoop(alTail(forms), (pos + pad), vbase, pending, lbls)
		} else if (alEq(op, alSym("u64")) ||
			alEq(op, alSym("u64-lbl")) ||
			alEq(op, alSym("addr")) ||
			alEq(op, alSym("bytes")) ||
			alEq(op, alSym("zeros"))) {
			sz := xaBeA64FormSize(form, pos)
			return xaBeA64LayoutLoop(
				alTail(forms),
				(pos + sz),
				vbase,
				nil,
				xaBeA64BindPending(pending, (vbase + pos), nil, lbls),
			)
		} else {
			if (!((pos & 3) == 0)) {
				panic(alCat("Unaligned AArch64 instruction at ", alStr(pos)))
			} else {
				sz := func() any {
					if (alEq(op, alSym("adr-lbl")) ||
						alEq(op, alSym("bcond-far")) ||
						alEq(op, alSym("cbz-far")) ||
						alEq(op, alSym("cbnz-far")) ||
						alEq(op, alSym("tbz-far")) ||
						alEq(op, alSym("tbnz-far"))) {
						return 8
					} else {
						return 4
					}
				}()
				return xaBeA64LayoutLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					nil,
					xaBeA64BindPending(pending, (vbase + pos), true, lbls),
				)
			}
		}
	}
}

// Rewrite out-of-range conditional branches (`bcond`/`cbz`/`cbnz` > ±1 MiB, `tbz`/`tbnz` > ±32 KiB) to `*-far`.
func xaBeA64WidenBcondLoop(forms any, pos any, vbase any, lbls any, changed any, acc any) any {
	if (forms == nil) {
		return alCons(changed, reverse(acc))
	} else {
		form := alHead(forms)
		op := alHead(form)
		sz := xaBeA64FormSize(form, pos)
		if (alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) {
			tgt := xaBeA64LookupLbl(nth(2, form), lbls, true)
			delta := (tgt - (vbase + pos))
			if ((delta < -1048576) || (delta >= 1048576)) {
				farOp := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("bcond"):
						return alSym("bcond-far")
					case alSym("cbz"):
						return alSym("cbz-far")
					default:
						return alSym("cbnz-far")
					}
				}()
				return xaBeA64WidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					lbls,
					true,
					alCons([]any{farOp, nth(1, form), nth(2, form)}, acc),
				)
			} else {
				return xaBeA64WidenBcondLoop(alTail(forms), (pos + sz), vbase, lbls, changed, alCons(form, acc))
			}
		} else if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) {
			tgt := xaBeA64LookupLbl(nth(3, form), lbls, true)
			delta := (tgt - (vbase + pos))
			if ((delta < -32768) || (delta >= 32768)) {
				farOp := func() any { if alEq(op, alSym("tbz")) { return alSym("tbz-far") }; return alSym("tbnz-far") }()
				return xaBeA64WidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					lbls,
					true,
					alCons([]any{farOp, nth(1, form), nth(2, form), nth(3, form)}, acc),
				)
			} else {
				return xaBeA64WidenBcondLoop(alTail(forms), (pos + sz), vbase, lbls, changed, alCons(form, acc))
			}
		} else {
			return xaBeA64WidenBcondLoop(alTail(forms), (pos + sz), vbase, lbls, changed, alCons(form, acc))
		}
	}
}

// Fast check for any `tbz`/`tbnz` exceeding ±32 KiB when total code span is between 32 KiB and 1 MiB.
func xaBeA64HasOobTbzP(forms any, pos any, vbase any, lbls any) any {
	if (forms == nil) {
		return nil
	} else {
		form := alHead(forms)
		op := alHead(form)
		sz := xaBeA64FormSize(form, pos)
		if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) &&
			alTruthy(func() any {
				delta := (xaBeA64LookupLbl(nth(3, form), lbls, true) - (vbase + pos))
				return ((delta < -32768) || (delta >= 32768))
			}())) {
			return true
		} else {
			return xaBeA64HasOobTbzP(alTail(forms), (pos + sz), vbase, lbls)
		}
	}
}

// Iterate layout and conditional-branch widening until all branch displacements fit their instruction ranges.
func xaBeA64LayoutCodeFixpoint(forms any, startPos any, vbase any) any {
	lay := xaBeA64LayoutLoop(forms, startPos, vbase, nil, map[any]any{})
	span := (alHead(lay) - startPos)
	if (span < 32768) {
		return []any{alHead(lay), alTail(lay), forms}
	} else if ((span < 1048576) && (!(alTruthy(xaBeA64HasOobTbzP(forms, startPos, vbase, alTail(lay)))))) {
		return []any{alHead(lay), alTail(lay), forms}
	} else {
		wr := xaBeA64WidenBcondLoop(forms, startPos, vbase, alTail(lay), nil, nil)
		if alTruthy(alHead(wr)) {
			return xaBeA64LayoutCodeFixpoint(alTail(wr), startPos, vbase)
		} else {
			return []any{alHead(lay), alTail(lay), forms}
		}
	}
}

// Pass-2 encoder converting laid-out code or data forms into packed little-endian byte chunks.
func xaBeA64EncodeLoop(forms any, pos any, vbase any, lbls any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		form := alHead(forms)
		op := alHead(form)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			return xaBeA64EncodeLoop(alTail(forms), pos, vbase, lbls, acc)
		case alSym("align8"), alSym("align16"):
			pad := xaBeA64AlignPad(pos, func() any { if alEq(op, alSym("align16")) { return 16 }; return 8 }())
			return xaBeA64EncodeLoop(alTail(forms), (pos + pad), vbase, lbls, xaPushZerosRaw(pad, acc))
		case alSym("zeros"):
			cnt := nth(1, form)
			if (cnt > 0) {
				return xaBeA64EncodeLoop(alTail(forms), (pos + cnt), vbase, lbls, xaPushZerosRaw(cnt, acc))
			} else {
				return xaBeA64EncodeLoop(alTail(forms), pos, vbase, lbls, acc)
			}
		case alSym("bytes"):
			s := nth(1, form)
			return xaBeA64EncodeLoop(alTail(forms), (pos + alLen(s)), vbase, lbls, xaPushAsciiRaw(s, acc))
		case alSym("u64"):
			return xaBeA64EncodeLoop(alTail(forms), (pos + 8), vbase, lbls, xaPushU64Raw(nth(1, form), acc))
		case alSym("u64-lbl"), alSym("addr"):
			tgt := xaBeA64LookupLbl(nth(1, form), lbls, nil)
			addend := func() any { if (xaListLen(form) >= 3) { return nth(2, form) }; return 0 }()
			return xaBeA64EncodeLoop(alTail(forms), (pos + 8), vbase, lbls, xaPushU64Raw((tgt + addend), acc))
		case alSym("adr-lbl"):
			ws := xaBeA64AdrpWords(nth(1, form), nth(2, form), (vbase + pos), lbls)
			return xaBeA64EncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				lbls,
				alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), acc)),
			)
		case alSym("bcond-far"):
			ws := xaBeA64BcondFarWords(nth(1, form), nth(2, form), (vbase + pos), lbls)
			return xaBeA64EncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				lbls,
				alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), acc)),
			)
		case alSym("cbz-far"), alSym("cbnz-far"):
			ws := xaBeA64CbzFarWords(alEq(op, alSym("cbnz-far")), nth(1, form), nth(2, form), (vbase + pos), lbls)
			return xaBeA64EncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				lbls,
				alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), acc)),
			)
		case alSym("tbz-far"), alSym("tbnz-far"):
			ws := xaBeA64TbzFarWords(
				alEq(op, alSym("tbnz-far")),
				nth(1, form),
				nth(2, form),
				nth(3, form),
				(vbase + pos),
				lbls,
			)
			return xaBeA64EncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				lbls,
				alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), acc)),
			)
		default:
			w := xaBeA64InstWord(form, (vbase + pos), lbls)
			return xaBeA64EncodeLoop(alTail(forms), (pos + 4), vbase, lbls, alCons(xaPkU32(w), acc))
		}
	}
}

// Emit the 64-byte ELF64 executable header for Linux AArch64 (`e_machine = EM_AARCH64 = 183`).
func xaBeA64PushEhdr(entry any, phnum any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaPk4(127, 69, 76, 70), __th_1)
	__th_3 := alCons(xaPk4(2, 1, 1, 0), __th_2)
	__th_4 := alCons(-8, __th_3)
	__th_5 := alCons(xaPk4(2, 0, 183, 0), __th_4)
	__th_6 := alCons(xaPk4(1, 0, 0, 0), __th_5)
	__th_7 := xaPushU64Raw(entry, __th_6)
	__th_8 := xaPushU64Raw(64, __th_7)
	__th_9 := alCons(-12, __th_8)
	__th_10 := alCons(xaPk4(64, 0, 56, 0), __th_9)
	__th_11 := alCons(xaPkU32(phnum), __th_10)
	return alCons(-4, __th_11)
}

// Emit one 56-byte `PT_LOAD` ELF64 program header describing an RX code or RW data+bss segment.
func xaBeA64PushPhdr(flags any, off any, vaddr any, filesz any, memsz any, align any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaPkU32(1), __th_1)
	__th_3 := alCons(xaPkU32(flags), __th_2)
	__th_4 := xaPushU64Raw(off, __th_3)
	__th_5 := xaPushU64Raw(vaddr, __th_4)
	__th_6 := xaPushU64Raw(vaddr, __th_5)
	__th_7 := xaPushU64Raw(filesz, __th_6)
	__th_8 := xaPushU64Raw(memsz, __th_7)
	return xaPushU64Raw(align, __th_8)
}

// Two-segment static Linux AArch64 ELF64 writer:
// Segment 0 (RX): ELF header + 2 Phdrs (176B) + code-forms
// Segment 1 (RW): 64KiB-aligned data-forms + bss
func xaBeA64EmitElf(codeForms any, dataForms any, bssSize any) any {
	vbase := 4194304
	codeOff := 176
	cinfo := xaBeA64LayoutCodeFixpoint(codeForms, codeOff, vbase)
	codeEnd := nth(0, cinfo)
	tbl1 := nth(1, cinfo)
	wcode := nth(2, cinfo)
	dataOff := xaBeA64AlignUp(codeEnd, 65536)
	dataVaddr := (vbase + dataOff)
	dlay := xaBeA64LayoutLoop(dataForms, 0, dataVaddr, nil, tbl1)
	dataSz := alHead(dlay)
	tbl2 := alTail(dlay)
	bssPad := xaBeA64AlignPad(dataSz, 8)
	bssVaddr := ((dataVaddr + dataSz) + bssPad)
	tbl3 := alPut(tbl2, "xa_bss_base", alCons(bssVaddr, nil))
	entry := xaBeA64LookupLbl("_start", tbl3, true)
	dmemsz := ((dataSz + bssPad) + bssSize)
	r0 := xaBeA64PushEhdr(entry, 2, nil)
	r1 := xaBeA64PushPhdr(5, 0, vbase, codeEnd, codeEnd, 65536, r0)
	r2 := xaBeA64PushPhdr(6, dataOff, dataVaddr, dataSz, dmemsz, 65536, r1)
	r3 := xaBeA64EncodeLoop(wcode, codeOff, vbase, tbl3, r2)
	gap := (dataOff - codeEnd)
	r4 := xaPushZerosRaw(gap, r3)
	r5 := xaBeA64EncodeLoop(dataForms, 0, dataVaddr, tbl3, r4)
	totBytes := (dataOff + dataSz)
	return alCons(totBytes, reverse(r5))
}

// Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
// Prunes redundant mov-rr/add-i/sub-i/b->lbl, inverts branch-over-branch, folds cmp-i 0 + bcond -> cbz/cbnz,
// folds add-i/sub-i + load offset, tracks copies/fp-slots (never xzr=31)/and-bm CSE across fallthrough labels.
// Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
// Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
func xaBeA64PeepNopP(ins any) any {
	if (!pairp(ins)) {
		return nil
	} else {
		op := alHead(ins)
		if alEq(op, alSym("mov-rr")) {
			return alEqual(nth(1, ins), nth(2, ins))
		} else if (alEq(op, alSym("add-i")) || alEq(op, alSym("sub-i"))) {
			return (alEqual(nth(1, ins), nth(2, ins)) && alEqual(nth(3, ins), 0))
		} else {
			return nil
		}
	}
}

// Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
// (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
// Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
func xaBeA64PeepAlGet(k any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == k) {
		return alTail(alHead(al))
	} else {
		return xaBeA64PeepAlGet(k, alTail(al))
	}
}

// Remove all register-copy entries mentioning `r` as either destination or source.
func xaBeA64PeepAlDelCopy(r int64, al XaBeA64RegPairList, acc XaBeA64RegPairList) XaBeA64RegPairList {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if ((alHead(p) == r) || (alTail(p) == r)) {
			return xaBeA64PeepAlDelCopy(r, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelCopy(r, alTail(al), alCons(p, acc))
		}
	}
}

// Remove all bitmask-AND cache entries whose target or source register equals `r`.
func xaBeA64PeepAlDelAnd(r int64, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if ((alHead(p) == r) || (alHead(alTail(p)) == r)) {
			return xaBeA64PeepAlDelAnd(r, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelAnd(r, alTail(al), alCons(p, acc))
		}
	}
}

// Invalidate cached stack-slot entries holding register `r`.
func xaBeA64PeepAlDelSlotReg(r int64, al XaBeA64RegPairList, acc XaBeA64RegPairList) XaBeA64RegPairList {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alTail(p) == r) {
			return xaBeA64PeepAlDelSlotReg(r, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelSlotReg(r, alTail(al), alCons(p, acc))
		}
	}
}

// Invalidate cached stack-slot entries for frame offset `off`.
func xaBeA64PeepAlDelSlotOff[V any](off int64, al XaBeA64Alist[int64, V], acc XaBeA64Alist[int64, V]) XaBeA64Alist[int64, V] {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alHead(p) == off) {
			return xaBeA64PeepAlDelSlotOff(off, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelSlotOff(off, alTail(al), alCons(p, acc))
		}
	}
}

// Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
func xaBeA64PeepLocalLblP(lbl any) any {
	return (numberp(lbl) ||
		(stringp(lbl) && (alLen(lbl) >= 2) && (alAt(lbl, 0) == 46) && (alAt(lbl, 1) == 76)))
}

// Collect the set of all labels referenced by branches, address loads, or jump-table entries in an AArch64 IR list.
func xaBeA64PeepCountRefs(xs any, refM any) any {
	if (xs == nil) {
		return refM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("b"), alSym("b-far"), alSym("u64-lbl"), alSym("addr"):
			l := nth(1, ins)
			return xaBeA64PeepCountRefs(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
			)
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("adr-lbl"):
			l := nth(2, ins)
			return xaBeA64PeepCountRefs(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
			)
		case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			l := nth(3, ins)
			return xaBeA64PeepCountRefs(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
			)
		default:
			return xaBeA64PeepCountRefs(alTail(xs), refM)
		}
	}
}

// Return the first non-label instruction at or after the front of `xs`, or nil.
func xaBeA64PeepFirstNonlbl(xs any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(alHead(xs)), alSym("lbl")) {
		return xaBeA64PeepFirstNonlbl(alTail(xs))
	} else {
		return alHead(xs)
	}
}

// Map local labels whose first non-label instruction is an unconditional local branch `(b M)` to `M`.
func xaBeA64PeepBuildJmpMap(xs any, jmpM any) any {
	if (xs == nil) {
		return jmpM
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(1, ins)))) {
			l := nth(1, ins)
			nxt := xaBeA64PeepFirstNonlbl(alTail(xs))
			if (pairp(nxt) &&
				alEq(alHead(nxt), alSym("b")) &&
				alTruthy(xaBeA64PeepLocalLblP(nth(1, nxt))) &&
				(!(alEqual(nth(1, nxt), l)))) {
				return xaBeA64PeepBuildJmpMap(alTail(xs), alPut(jmpM, l, nth(1, nxt)))
			} else {
				return xaBeA64PeepBuildJmpMap(alTail(xs), jmpM)
			}
		} else {
			return xaBeA64PeepBuildJmpMap(alTail(xs), jmpM)
		}
	}
}

// Follow a local jump-threading chain up to `fuel` hops, stopping on cycles or non-threaded targets.
func xaBeA64PeepResolveJmp(lbl any, jmpM any, fuel any) any {
	if (fuel <= 0) {
		return lbl
	} else {
		nxt := alGet(jmpM, lbl)
		if ((nxt == nil) || alEqual(nxt, lbl)) {
			return lbl
		} else {
			return xaBeA64PeepResolveJmp(nxt, jmpM, alWrap((fuel - 1)))
		}
	}
}

// Rewrite local branch targets through `jmp-m` to eliminate jump-to-jump chains (leaving adr-lbl/bl/data untouched).
func xaBeA64PeepRewriteJmps(xs any, jmpM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		nins := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"):
				l := nth(1, ins)
				nl := func() any { if alHas(jmpM, l) { return xaBeA64PeepResolveJmp(l, jmpM, 8) }; return l }()
				if alEqual(nl, l) {
					return ins
				} else {
					return []any{alSym("b"), nl}
				}
			case alSym("bcond"), alSym("cbz"), alSym("cbnz"):
				l := nth(2, ins)
				nl := func() any { if alHas(jmpM, l) { return xaBeA64PeepResolveJmp(l, jmpM, 8) }; return l }()
				if alEqual(nl, l) {
					return ins
				} else {
					return []any{op, nth(1, ins), nl}
				}
			case alSym("tbz"), alSym("tbnz"):
				l := nth(3, ins)
				nl := func() any { if alHas(jmpM, l) { return xaBeA64PeepResolveJmp(l, jmpM, 8) }; return l }()
				if alEqual(nl, l) {
					return ins
				} else {
					return []any{op, nth(1, ins), nth(2, ins), nl}
				}
			default:
				return ins
			}
		}()
		return xaBeA64PeepRewriteJmps(alTail(xs), jmpM, alCons(nins, acc))
	}
}

// Thread local `L: b M` chains so empty jump blocks become unreferenced and conditional branches target `M` directly.
func xaBeA64PeepThreadJmps(irList any) any {
	jm := xaBeA64PeepBuildJmpMap(irList, map[any]any{})
	if (alLen(jm) == 0) {
		return irList
	} else {
		return xaBeA64PeepRewriteJmps(irList, jm, nil)
	}
}

// Skip consecutive unreferenced local `(lbl ...)` entries at the front of `xs`.
func xaBeA64PeepSkipUnrefLbls(xs any, refM any) any {
	if (xs == nil) {
		return xs
	} else if (alEq(alHead(alHead(xs)), alSym("lbl")) &&
		alTruthy(xaBeA64PeepLocalLblP(nth(1, alHead(xs)))) &&
		(!(alHas(refM, nth(1, alHead(xs)))))) {
		return xaBeA64PeepSkipUnrefLbls(alTail(xs), refM)
	} else {
		return xs
	}
}

// Identify instructions that unconditionally overwrite NZCV flags or transfer across a flag-clobbering ABI boundary.
func xaBeA64PeepFlagSinkP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("tst-bm"), alSym("tst-bm0"), alSym("tst-r"), alSym("adds-i"), alSym("subs-i"), alSym("adds-r"), alSym("subs-r"), alSym("fcmp-d"), alSym("fcmp-s"), alSym("bl"), alSym("blr"), alSym("ret"), alSym("svc"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// Identify instructions that read NZCV condition flags.
func xaBeA64PeepFlagReaderP(op any) any {
	return (alEq(op, alSym("bcond")) ||
		alEq(op, alSym("bcond-far")) ||
		alEq(op, alSym("cset")) ||
		alEq(op, alSym("csel")))
}

// Look up to `fuel` flag-transparent instructions ahead (and across known-dead `b` targets) to prove NZCV flags dead.
func xaBeA64PeepFlagsDeadNextP(rest any, flagM any, fuel any) any {
	if (rest == nil) {
		return true
	} else if (fuel <= 0) {
		return nil
	} else {
		ins := alHead(rest)
		op := alHead(ins)
		if alTruthy(xaBeA64PeepFlagSinkP(op)) {
			return true
		} else if alTruthy(xaBeA64PeepFlagReaderP(op)) {
			return nil
		} else if alEq(op, alSym("b")) {
			return ((!(flagM == nil)) && alHas(flagM, nth(1, ins)))
		} else if (alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz")) ||
			alEq(op, alSym("cbz-far")) ||
			alEq(op, alSym("cbnz-far")) ||
			alEq(op, alSym("tbz-far")) ||
			alEq(op, alSym("tbnz-far")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("br"))) {
			return nil
		} else {
			return xaBeA64PeepFlagsDeadNextP(alTail(rest), flagM, alWrap((fuel - 1)))
		}
	}
}

// Prove NZCV flags are dead on both the fallthrough path and the branch target `tgt`.
func xaBeA64PeepFlagsDeadBothP(rest any, tgt any, flagM any) any {
	return alAnd(
		xaBeA64PeepFlagsDeadNextP(rest, flagM, 16),
		func() any {
			return ((!alTruthy(xaBeA64PeepLocalLblP(tgt))) || alHas(flagM, tgt))
		},
	)
}

// Return true when a straight-line label body reaches single-GPR `ret` (`str-x 31 28 224` + epilogue + `ret`)
// without reading any caller-saved GPR `x1..x17`.
func xaBeA64PeepRet1BodyP(xs any, seenClr any, fuel any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ret"):
			return seenClr
		case alSym("lbl"):
			return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
		case alSym("str-x"):
			if (alEqual(nth(1, ins), 31) && alEqual(nth(2, ins), 28) && alEqual(nth(3, ins), 224)) {
				return xaBeA64PeepRet1BodyP(alTail(xs), true, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("movz"), alSym("movn"), alSym("adr-lbl"):
			if alEqual(nth(1, ins), 0) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("add-i"), alSym("sub-i"), alSym("ldr-x"), alSym("ldur-x"):
			if ((alEqual(nth(1, ins), 0) && alEqual(nth(2, ins), 0)) ||
				(alEqual(nth(2, ins), 29) && (nth(1, ins) >= 19) && (nth(1, ins) <= 28))) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("ldp-off"):
			if (alEqual(nth(3, ins), 29) &&
				(nth(1, ins) >= 19) &&
				(nth(1, ins) <= 28) &&
				(nth(2, ins) >= 19) &&
				(nth(2, ins) <= 28)) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("ldur-d"), alSym("ldp-d-off"):
			if alEqual(nth(func() any { if alEq(op, alSym("ldp-d-off")) { return 3 }; return 2 }(), ins), 29) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("mov-rr"):
			if ((alEqual(nth(1, ins), 31) && alEqual(nth(2, ins), 29)) ||
				(alEqual(nth(1, ins), 0) && (nth(2, ins) >= 19) && (nth(2, ins) <= 28))) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		case alSym("ldp-post"):
			if (alEqual(nth(1, ins), 29) && alEqual(nth(2, ins), 30) && alEqual(nth(3, ins), 31)) {
				return xaBeA64PeepRet1BodyP(alTail(xs), seenClr, alWrap((fuel - 1)))
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Collect referenced labels (`ref-m`), labels discarding NZCV flags (`flag-m`), and single-return labels (`ret1-m`).
func xaBeA64PeepLabelInfo(xs any, refM any, flagM any, ret1M any) any {
	if (xs == nil) {
		return []any{refM, flagM, ret1M}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			l := nth(1, ins)
			fm1 := func() any { if alTruthy(xaBeA64PeepFlagsDeadNextP(alTail(xs), nil, 16)) { return alPut(flagM, l, true) }; return flagM }()
			r1m := func() any { if alTruthy(xaBeA64PeepRet1BodyP(alTail(xs), nil, 14)) { return alPut(ret1M, l, true) }; return ret1M }()
			return xaBeA64PeepLabelInfo(alTail(xs), refM, fm1, r1m)
		case alSym("b"), alSym("b-far"), alSym("u64-lbl"), alSym("addr"):
			l := nth(1, ins)
			return xaBeA64PeepLabelInfo(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				ret1M,
			)
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("adr-lbl"):
			l := nth(2, ins)
			return xaBeA64PeepLabelInfo(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				ret1M,
			)
		case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			l := nth(3, ins)
			return xaBeA64PeepLabelInfo(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				ret1M,
			)
		default:
			return xaBeA64PeepLabelInfo(alTail(xs), refM, flagM, ret1M)
		}
	}
}

// Map an unscaled/scaled GPR load opcode to its register-offset opcode and log2 scale `(op . lsl-shift)`.
func xaBeA64PeepLoadRxInfo(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldur-x"), alSym("ldr-x"):
		return alCons(alSym("ldr-rx"), 3)
	case alSym("ldur-w"), alSym("ldr-w"):
		return alCons(alSym("ldr-rw"), 2)
	case alSym("ldursw-x"), alSym("ldrsw-x"):
		return alCons(alSym("ldrsw-rx"), 2)
	case alSym("ldur-h"), alSym("ldr-h"):
		return alCons(alSym("ldr-rh"), 1)
	case alSym("ldursh-x"), alSym("ldrsh-x"):
		return alCons(alSym("ldrsh-rx"), 1)
	case alSym("ldur-b"), alSym("ldr-b"):
		return alCons(alSym("ldr-rb"), 0)
	case alSym("ldursb-x"), alSym("ldrsb-x"):
		return alCons(alSym("ldrsb-rx"), 0)
	default:
		return nil
	}
}

// Map an unscaled/scaled GPR store opcode to its register-offset opcode and log2 scale `(op . lsl-shift)`.
func xaBeA64PeepStoreRxInfo(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stur-x"), alSym("str-x"):
		return alCons(alSym("str-rx"), 3)
	case alSym("stur-w"), alSym("str-w"):
		return alCons(alSym("str-rw"), 2)
	case alSym("stur-h"), alSym("str-h"):
		return alCons(alSym("str-rh"), 1)
	case alSym("stur-b"), alSym("str-b"):
		return alCons(alSym("str-rb"), 0)
	default:
		return nil
	}
}

// Map an AArch64 integer load opcode to its width/signedness kind symbol (`x`/`w`/`sw`/`h`/`sh`/`b`/`sb`), or nil.
func xaBeA64PeepLoadWk(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-x"), alSym("ldur-x"):
		return alSym("x")
	case alSym("ldr-w"), alSym("ldur-w"):
		return alSym("w")
	case alSym("ldrsw-x"), alSym("ldursw-x"):
		return alSym("sw")
	case alSym("ldr-h"), alSym("ldur-h"):
		return alSym("h")
	case alSym("ldrsh-x"), alSym("ldursh-x"):
		return alSym("sh")
	case alSym("ldr-b"), alSym("ldur-b"):
		return alSym("b")
	case alSym("ldrsb-x"), alSym("ldursb-x"):
		return alSym("sb")
	default:
		return nil
	}
}

// Fold `add-i`/`sub-i rd, base, imm` into an immediately following load from `[rd + off]` into `rd`, or nil.
func xaBeA64PeepFoldAddLoad(ins any, ins1 any) any {
	op := alHead(ins)
	rd := nth(1, ins)
	base := nth(2, ins)
	imm := nth(3, ins)
	wk := xaBeA64PeepLoadWk(alHead(ins1))
	if ((wk == nil) ||
		(!(rd < 31)) ||
		(!(base < 31)) ||
		(!(alEqual(nth(1, ins1), rd))) ||
		(!(alEqual(nth(2, ins1), rd)))) {
		return nil
	} else {
		delta := func() any { if alEq(op, alSym("sub-i")) { return (0 - imm) }; return imm }()
		sum := (delta + nth(3, ins1))
		sc := xaBeA64WkScale(wk)
		if ((sum >= 0) && (sum <= alWrap((4095 * sc))) && (alMod(sum, sc) == 0)) {
			return []any{xaBeA64LdScaledOp(wk), rd, base, sum}
		} else if ((sum >= -256) && (sum <= 255)) {
			return []any{xaBeA64LdUnscaledOp(wk), rd, base, sum}
		} else {
			return nil
		}
	}
}

// Invert a conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`) to jump to `tgt`, or nil for unconditional `al`/`nv`.
func xaBeA64PeepInvertBr(ins any, tgt any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("bcond"):
		cc := nth(1, ins)
		if (xaBeA64CcCode(cc) >= 14) {
			return nil
		} else {
			return []any{alSym("bcond"), xaBeA64InvertCc(cc), tgt}
		}
	case alSym("cbz"):
		return []any{alSym("cbnz"), nth(1, ins), tgt}
	case alSym("cbnz"):
		return []any{alSym("cbz"), nth(1, ins), tgt}
	case alSym("tbz"):
		return []any{alSym("tbnz"), nth(1, ins), nth(2, ins), tgt}
	case alSym("tbnz"):
		return []any{alSym("tbz"), nth(1, ins), nth(2, ins), tgt}
	default:
		return nil
	}
}

// Extract the target label of a conditional branch instruction, or nil.
func xaBeA64PeepBrTgt(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("bcond"), alSym("cbz"), alSym("cbnz"):
		return nth(2, ins)
	case alSym("tbz"), alSym("tbnz"):
		return nth(3, ins)
	default:
		return nil
	}
}

// Test whether `target-lbl` appears among consecutive leading `(lbl ...)` forms at the front of `xs`.
func xaBeA64PeepLeadingLblP(xs any, targetLbl any) any {
	if (xs == nil) {
		return nil
	} else if (!(alEq(alHead(alHead(xs)), alSym("lbl")))) {
		return nil
	} else if alEqual(nth(1, alHead(xs)), targetLbl) {
		return true
	} else {
		return xaBeA64PeepLeadingLblP(alTail(xs), targetLbl)
	}
}

// Test whether `ins` unconditionally overwrites all 64 bits of GPR `d` without reading `d`.
func xaBeA64PeepKillsGprP(ins any, d any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("movn"), alSym("adr-lbl"), alSym("cset"), alSym("mrs-cntvct"), alSym("mrs-tpidr"), alSym("mrs-ctr-el0"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"):
		return alEqual(nth(1, ins), d)
	case alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("ror-i32"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"):
		return (alEqual(nth(1, ins), d) && (!(alEqual(nth(2, ins), d))))
	case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("csel"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		return (alEqual(nth(1, ins), d) && (!(alEqual(nth(2, ins), d))) && (!(alEqual(nth(3, ins), d))))
	case alSym("madd"), alSym("msub"):
		return (alEqual(nth(1, ins), d) &&
			(!(alEqual(nth(2, ins), d))) &&
			(!(alEqual(nth(3, ins), d))) &&
			(!(alEqual(nth(4, ins), d))))
	case alSym("ldp-off"):
		return ((alEqual(nth(1, ins), d) || alEqual(nth(2, ins), d)) && (!(alEqual(nth(3, ins), d))))
	default:
		return nil
	}
}

// Fold `(mov-rr d s)` directly into a following instruction that unconditionally overwrites all 64 bits of `d`.
func xaBeA64PeepFoldMovOp(d any, s any, ins1 any) any {
	op1 := alHead(ins1)
	__xar_case_k := op1
	switch __xar_case_k {
	case alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"):
		if (alEqual(nth(1, ins1), d) && alEqual(nth(2, ins1), d)) {
			return []any{op1, d, s}
		} else {
			return nil
		}
	case alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("ror-i32"), alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"):
		if (alEqual(nth(1, ins1), d) && alEqual(nth(2, ins1), d)) {
			return []any{op1, d, s, nth(3, ins1)}
		} else {
			return nil
		}
	case alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"):
		if (alEqual(nth(1, ins1), d) && alEqual(nth(2, ins1), d)) {
			return []any{op1, d, s, nth(3, ins1), nth(4, ins1)}
		} else {
			return nil
		}
	case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"):
		if (alEqual(nth(1, ins1), d) && (alEqual(nth(2, ins1), d) || alEqual(nth(3, ins1), d))) {
			return []any{
				op1,
				d,
				func() any { if alEqual(nth(2, ins1), d) { return s }; return nth(2, ins1) }(),
				func() any { if alEqual(nth(3, ins1), d) { return s }; return nth(3, ins1) }(),
			}
		} else {
			return nil
		}
	case alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("csel"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		if (alEqual(nth(1, ins1), d) && (alEqual(nth(2, ins1), d) || alEqual(nth(3, ins1), d))) {
			return []any{
				op1,
				d,
				func() any { if alEqual(nth(2, ins1), d) { return s }; return nth(2, ins1) }(),
				func() any { if alEqual(nth(3, ins1), d) { return s }; return nth(3, ins1) }(),
				nth(4, ins1),
			}
		} else {
			return nil
		}
	case alSym("madd"), alSym("msub"):
		if (alEqual(nth(1, ins1), d) &&
			(alEqual(nth(2, ins1), d) || alEqual(nth(3, ins1), d) || alEqual(nth(4, ins1), d))) {
			return []any{
				op1,
				d,
				func() any { if alEqual(nth(2, ins1), d) { return s }; return nth(2, ins1) }(),
				func() any { if alEqual(nth(3, ins1), d) { return s }; return nth(3, ins1) }(),
				func() any { if alEqual(nth(4, ins1), d) { return s }; return nth(4, ins1) }(),
			}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Return true when straight-line instruction `ins` definitely does not read GPR `d`.
func xaBeA64PeepNotReadsGprP(ins any, d any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"), alSym("movz"), alSym("movn"), alSym("adr-lbl"), alSym("cset"):
		return true
	case alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("ror-i32"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"):
		return (!(alEqual(nth(2, ins), d)))
	case alSym("cmp-i"), alSym("cmn-i"), alSym("tst-bm"), alSym("tst-bm0"):
		return (!(alEqual(nth(1, ins), d)))
	case alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("tst-r"):
		return ((!(alEqual(nth(1, ins), d))) && (!(alEqual(nth(2, ins), d))))
	case alSym("stur-x"), alSym("str-x"), alSym("stur-w"), alSym("str-w"), alSym("stur-h"), alSym("str-h"), alSym("stur-b"), alSym("str-b"):
		return ((!(alEqual(nth(1, ins), d))) && (!(alEqual(nth(2, ins), d))))
	case alSym("ldur-d"), alSym("ldr-d"), alSym("ldur-s"), alSym("ldr-s"), alSym("ldur-q"), alSym("ldr-q"), alSym("stur-d"), alSym("str-d"), alSym("stur-s"), alSym("str-s"), alSym("stur-q"), alSym("str-q"):
		return (!(alEqual(nth(2, ins), d)))
	case alSym("stp-off"), alSym("ldp-off"):
		return ((!(alEqual(nth(1, ins), d))) && (!(alEqual(nth(2, ins), d))) && (!(alEqual(nth(3, ins), d))))
	case alSym("stp-d-off"), alSym("ldp-d-off"), alSym("stp-q-off"), alSym("ldp-q-off"):
		return (!(alEqual(nth(3, ins), d)))
	default:
		return nil
	}
}

// Prove GPR `d` is dead before being read within `fuel` steps (overwritten, or scratch x16/x17 reaching b/bl/ret).
func xaBeA64PeepGprDeadInP(xs any, d any, fuel any) any {
	if (xs == nil) {
		return ((d == 16) || (d == 17))
	} else if (fuel <= 0) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alTruthy(xaBeA64PeepKillsGprP(ins, d)) {
			return true
		} else if (((d == 16) || (d == 17)) &&
			(alEq(op, alSym("b")) || alEq(op, alSym("bl")) || alEq(op, alSym("ret")))) {
			return true
		} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, d)) {
			return xaBeA64PeepGprDeadInP(alTail(xs), d, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Fold `(mov-rr d s)` on scratch `x16`/`x17` into a following load/store mentioning `d` when `d` is proven dead.
func xaBeA64PeepFoldMovMem(d any, s any, ins1 any, rest any) any {
	if (!((d == 16) || (d == 17))) {
		return nil
	} else {
		op1 := alHead(ins1)
		__xar_case_k := op1
		switch __xar_case_k {
		case alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"), alSym("ldur-d"), alSym("ldr-d"), alSym("ldur-s"), alSym("ldr-s"), alSym("ldur-q"), alSym("ldr-q"), alSym("stur-d"), alSym("str-d"), alSym("stur-s"), alSym("str-s"), alSym("stur-q"), alSym("str-q"):
			if (alEqual(nth(2, ins1), d) && alTruthy(xaBeA64PeepGprDeadInP(rest, d, 4))) {
				return []any{op1, nth(1, ins1), s, nth(3, ins1)}
			} else {
				return nil
			}
		case alSym("stur-x"), alSym("str-x"), alSym("stur-w"), alSym("str-w"), alSym("stur-h"), alSym("str-h"), alSym("stur-b"), alSym("str-b"):
			if ((alEqual(nth(1, ins1), d) || alEqual(nth(2, ins1), d)) &&
				alTruthy(xaBeA64PeepGprDeadInP(rest, d, 4))) {
				return []any{
					op1,
					func() any { if alEqual(nth(1, ins1), d) { return s }; return nth(1, ins1) }(),
					func() any { if alEqual(nth(2, ins1), d) { return s }; return nth(2, ins1) }(),
					nth(3, ins1),
				}
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Retarget a 3-address GPR-defining instruction directly to `rd2` when followed by `mov-rr rd2 rd; <kills rd>`.
func xaBeA64PeepTryRetarget(ins any, r1 any) any {
	if (!(pairp(r1) && alEq(alHead(alHead(r1)), alSym("mov-rr")) && pairp(alTail(r1)))) {
		return nil
	} else {
		rd := nth(1, ins)
		mv := alHead(r1)
		rd2 := nth(1, mv)
		ms := nth(2, mv)
		if ((rd < 31) &&
			(!(rd == 29)) &&
			alEqual(ms, rd) &&
			(rd2 < 31) &&
			(!(rd2 == 29)) &&
			(!(rd2 == rd)) &&
			alTruthy(xaBeA64PeepKillsGprP(alHead(alTail(r1)), rd))) {
			return alCons(alHead(ins), alCons(rd2, alTail(alTail(ins))))
		} else {
			return nil
		}
	}
}

// Fold two consecutive `add-i`/`sub-i` instructions writing GPR `d < 29` when their combined delta fits in `[-4095, 4095]`.
func xaBeA64PeepFoldAddAdd(ins any, ins1 any) any {
	op2 := alHead(ins1)
	if (!(alEq(op2, alSym("add-i")) || alEq(op2, alSym("sub-i")))) {
		return nil
	} else {
		d := nth(1, ins)
		base := nth(2, ins)
		if ((!(d < 29)) ||
			(!(base < 29)) ||
			(!(alEqual(nth(1, ins1), d))) ||
			(!(alEqual(nth(2, ins1), d)))) {
			return nil
		} else {
			d1 := func() any { if alEq(alHead(ins), alSym("sub-i")) { return alWrap((0 - nth(3, ins))) }; return nth(3, ins) }()
			d2 := func() any { if alEq(op2, alSym("sub-i")) { return alWrap((0 - nth(3, ins1))) }; return nth(3, ins1) }()
			tot := alWrap((d1 + d2))
			if (tot == 0) {
				if (d == base) {
					return alSym("nop")
				} else {
					return []any{alSym("mov-rr"), d, base}
				}
			} else if ((tot > 0) && (tot <= 4095)) {
				return []any{alSym("add-i"), d, base, tot}
			} else if ((tot < 0) && (tot >= -4095)) {
				return []any{alSym("sub-i"), d, base, alWrap((0 - tot))}
			} else {
				return nil
			}
		}
	}
}

// Fold `(mul d rn rm)` + `(add-r/sub-r d ...)` overwriting `d` into single-instruction `madd`/`msub`.
func xaBeA64PeepFoldMulAdd(ins any, ins1 any) any {
	d := nth(1, ins)
	op1 := alHead(ins1)
	if ((!(d < 31)) || (d == 29) || (!(alEqual(nth(1, ins1), d)))) {
		return nil
	} else if alEq(op1, alSym("add-r")) {
		a := nth(2, ins1)
		b := nth(3, ins1)
		if (alEqual(a, d) && (!(alEqual(b, d))) && (b < 31)) {
			return []any{alSym("madd"), d, nth(2, ins), nth(3, ins), b}
		} else if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
			return []any{alSym("madd"), d, nth(2, ins), nth(3, ins), a}
		} else {
			return nil
		}
	} else if alEq(op1, alSym("sub-r")) {
		a := nth(2, ins1)
		b := nth(3, ins1)
		if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
			return []any{alSym("msub"), d, nth(2, ins), nth(3, ins), a}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Map unshifted 3-reg ALU/logical op + shift kind (`lsl`/`lsr`/`asr`) to shifted-register mnemonic.
func xaBeA64PeepShOp(op1 any, sk any) any {
	__xar_case_k := op1
	switch __xar_case_k {
	case alSym("add-r"):
		__xar_case_k_2 := sk
		switch __xar_case_k_2 {
		case alSym("lsl"):
			return alSym("add-r-lsl")
		case alSym("lsr"):
			return alSym("add-r-lsr")
		default:
			return alSym("add-r-asr")
		}
	case alSym("sub-r"):
		__xar_case_k_2 := sk
		switch __xar_case_k_2 {
		case alSym("lsl"):
			return alSym("sub-r-lsl")
		case alSym("lsr"):
			return alSym("sub-r-lsr")
		default:
			return alSym("sub-r-asr")
		}
	case alSym("and-r"):
		__xar_case_k_2 := sk
		switch __xar_case_k_2 {
		case alSym("lsl"):
			return alSym("and-r-lsl")
		case alSym("lsr"):
			return alSym("and-r-lsr")
		default:
			return alSym("and-r-asr")
		}
	case alSym("orr-r"):
		__xar_case_k_2 := sk
		switch __xar_case_k_2 {
		case alSym("lsl"):
			return alSym("orr-r-lsl")
		case alSym("lsr"):
			return alSym("orr-r-lsr")
		default:
			return alSym("orr-r-asr")
		}
	case alSym("eor-r"):
		__xar_case_k_2 := sk
		switch __xar_case_k_2 {
		case alSym("lsl"):
			return alSym("eor-r-lsl")
		case alSym("lsr"):
			return alSym("eor-r-lsr")
		default:
			return alSym("eor-r-asr")
		}
	default:
		return nil
	}
}

// Fold constant shift (`ubfm`/`sbfm`) + overwriting 3-reg ALU/logical op into one shifted-register instruction.
func xaBeA64PeepFoldShiftAlu(ins any, ins1 any) any {
	op0 := alHead(ins)
	d := nth(1, ins)
	rn := nth(2, ins)
	immr := nth(3, ins)
	imms := nth(4, ins)
	op1 := alHead(ins1)
	shInfo := func() any {
		if (alEq(op0, alSym("ubfm")) && (imms == 63)) {
			return alCons(alSym("lsr"), immr)
		} else if (alEq(op0, alSym("sbfm")) && (imms == 63)) {
			return alCons(alSym("asr"), immr)
		} else if (alEq(op0, alSym("ubfm")) && (immr >= 1) && (imms == alWrap((immr - 1)))) {
			return alCons(alSym("lsl"), alWrap((64 - immr)))
		} else {
			return nil
		}
	}()
	if ((shInfo == nil) || (!(d < 31)) || (d == 29) || (!(rn < 31)) || (!(alEqual(nth(1, ins1), d)))) {
		return nil
	} else {
		mop := xaBeA64PeepShOp(op1, alHead(shInfo))
		if (mop == nil) {
			return nil
		} else {
			a := nth(2, ins1)
			b := nth(3, ins1)
			if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
				return []any{mop, d, a, rn, alTail(shInfo)}
			} else if ((!(alEq(op1, alSym("sub-r")))) && alEqual(a, d) && (!(alEqual(b, d))) && (b < 31)) {
				return []any{mop, d, b, rn, alTail(shInfo)}
			} else {
				return nil
			}
		}
	}
}

// Remove any extension-knowledge entry for register `r` from `ext-m`.
func xaBeA64PeepAlDelExt(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alHead(p) == r) {
			return xaBeA64PeepAlDelExt(r, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelExt(r, alTail(al), alCons(p, acc))
		}
	}
}

// Return the known sign/zero-extension tag `(sext|zext . top-bit)` produced by a single-GPR-def opcode, or nil.
func xaBeA64PeepOpExt(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("v-smov-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldrsb-rx"):
		return alCons(alSym("sext"), 7)
	case alSym("v-smov-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldrsh-rx"):
		return alCons(alSym("sext"), 15)
	case alSym("v-smov-s"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldrsw-rx"):
		return alCons(alSym("sext"), 31)
	case alSym("v-umov-b"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldr-rb"):
		return alCons(alSym("zext"), 7)
	case alSym("v-umov-h"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldr-rh"):
		return alCons(alSym("zext"), 15)
	case alSym("v-umov-s"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldr-rw"):
		return alCons(alSym("zext"), 31)
	case alSym("cset"):
		return alCons(alSym("zext"), 0)
	default:
		return nil
	}
}

// Return true when `ext-entry` proves `(sbfm/ubfm _ rn 0 imms)` is a no-op (`sxt-p` selects sign- vs zero-extension).
func xaBeA64PeepExtRedundantP(extEntry any, sxtP any, imms any) any {
	if (extEntry == nil) {
		return nil
	} else {
		ek := alHead(extEntry)
		eb := alTail(extEntry)
		if alTruthy(sxtP) {
			return ((alEq(ek, alSym("sext")) && (eb <= imms)) || (alEq(ek, alSym("zext")) && (eb < imms)))
		} else {
			return (alEq(ek, alSym("zext")) && (eb <= imms))
		}
	}
}

// Extract `(kind is-ld rt rn off sz)` for a single 64-bit GPR, 64-bit FP, or 128-bit SIMD load/store, else nil.
func xaBeA64PeepMemInfo(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-x"), alSym("ldur-x"):
		return []any{alSym("x"), true, nth(1, ins), nth(2, ins), nth(3, ins), 8}
	case alSym("str-x"), alSym("stur-x"):
		return []any{alSym("x"), nil, nth(1, ins), nth(2, ins), nth(3, ins), 8}
	case alSym("ldr-d"), alSym("ldur-d"):
		return []any{alSym("d"), true, nth(1, ins), nth(2, ins), nth(3, ins), 8}
	case alSym("str-d"), alSym("stur-d"):
		return []any{alSym("d"), nil, nth(1, ins), nth(2, ins), nth(3, ins), 8}
	case alSym("ldr-q"), alSym("ldur-q"):
		return []any{alSym("q"), true, nth(1, ins), nth(2, ins), nth(3, ins), 16}
	case alSym("str-q"), alSym("stur-q"):
		return []any{alSym("q"), nil, nth(1, ins), nth(2, ins), nth(3, ins), 16}
	default:
		return nil
	}
}

// Attempt to merge two adjacent loads or two adjacent stores into one `ldp-*`/`stp-*` pair instruction, or nil.
func xaBeA64PeepTryPairLdst(ins0 any, ins1 any) any {
	m0 := xaBeA64PeepMemInfo(ins0)
	if (m0 == nil) {
		return nil
	} else {
		m1 := xaBeA64PeepMemInfo(ins1)
		if (m1 == nil) {
			return nil
		} else {
			k0 := nth(0, m0)
			ld0 := nth(1, m0)
			rt0 := nth(2, m0)
			rn0 := nth(3, m0)
			o0 := nth(4, m0)
			sz := nth(5, m0)
			k1 := nth(0, m1)
			ld1 := nth(1, m1)
			rt1 := nth(2, m1)
			rn1 := nth(3, m1)
			o1 := nth(4, m1)
			if (!(alEq(k0, k1) && alEq(ld0, ld1) && (rn0 == rn1))) {
				return nil
			} else {
				fwd := (o1 == alWrap((o0 + sz)))
				rev := ((!alTruthy(fwd)) && (o0 == alWrap((o1 + sz))))
				if (!(alTruthy(fwd) || alTruthy(rev))) {
					return nil
				} else {
					lo := func() any { if alTruthy(fwd) { return o0 }; return o1 }()
					rlo := func() any { if alTruthy(fwd) { return rt0 }; return rt1 }()
					rhi := func() any { if alTruthy(fwd) { return rt1 }; return rt0 }()
					okAlign := (alMod(lo, sz) == 0)
					q := func() any { if alTruthy(okAlign) { return alDiv(lo, sz) }; return 999 }()
					okRange := alAnd(okAlign, func() any { return ((q >= -64) && (q <= 63)) })
					okRegs := func() any {
						if alTruthy(ld0) {
							return ((!(rt0 == rt1)) &&
								((!(alEq(k0, alSym("x")))) || ((rt0 < 31) && (rt1 < 31) && (!(rt0 == rn0)))))
						} else {
							return ((!(alEq(k0, alSym("x")))) || ((rt0 < 31) && (rt1 < 31)) || ((rt0 == 31) && (rt1 == 31)))
						}
					}()
					if (alTruthy(okRange) && alTruthy(okRegs)) {
						pop := func() any {
							__xar_case_k := k0
							switch __xar_case_k {
							case alSym("x"):
								if alTruthy(ld0) {
									return alSym("ldp-off")
								} else {
									return alSym("stp-off")
								}
							case alSym("d"):
								if alTruthy(ld0) {
									return alSym("ldp-d-off")
								} else {
									return alSym("stp-d-off")
								}
							default:
								if alTruthy(ld0) {
									return alSym("ldp-q-off")
								} else {
									return alSym("stp-q-off")
								}
							}
						}()
						return []any{pop, rlo, rhi, rn0, q}
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Linear post-peephole pass pairing adjacent same-base loads/stores into `ldp`/`stp` (`X`, `D`, and `Q` forms).
func xaBeA64PeepPairLdst(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alTail(xs) == nil) {
		return reverse(alCons(alHead(xs), acc))
	} else {
		p := xaBeA64PeepTryPairLdst(alHead(xs), alHead(alTail(xs)))
		if (!(p == nil)) {
			return xaBeA64PeepPairLdst(alTail(alTail(xs)), alCons(p, acc))
		} else {
			return xaBeA64PeepPairLdst(alTail(xs), alCons(alHead(xs), acc))
		}
	}
}

func xaBeA64PeepSingleGprDefP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("madd"), alSym("msub"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ubfm"), alSym("sbfm"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("cset"), alSym("csel"), alSym("adr-lbl"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		return true
	default:
		return nil
	}
}

// Clean up fallthrough b/cond-br or cond-br-over-b at the tail of acc immediately before label lbl.
func xaBeA64PeepTrimAccLbl(acc any, lbl any) any {
	if (acc == nil) {
		return acc
	} else {
		p0 := alHead(acc)
		op0 := alHead(p0)
		if (alEq(op0, alSym("b")) && alEqual(nth(1, p0), lbl)) {
			return xaBeA64PeepTrimAccLbl(alTail(acc), lbl)
		} else if ((alEq(op0, alSym("bcond")) ||
				alEq(op0, alSym("cbz")) ||
				alEq(op0, alSym("cbnz")) ||
				alEq(op0, alSym("tbz")) ||
				alEq(op0, alSym("tbnz"))) &&
			alEqual(xaBeA64PeepBrTgt(p0), lbl)) {
			return xaBeA64PeepTrimAccLbl(alTail(acc), lbl)
		} else if (alEq(op0, alSym("b")) &&
			pairp(alTail(acc)) &&
			alTruthy(func() any {
				p1 := alHead(alTail(acc))
				op1 := alHead(p1)
				return ((alEq(op1, alSym("bcond")) ||
						alEq(op1, alSym("cbz")) ||
						alEq(op1, alSym("cbnz")) ||
						alEq(op1, alSym("tbz")) ||
						alEq(op1, alSym("tbnz"))) &&
					alEqual(xaBeA64PeepBrTgt(p1), lbl))
			}())) {
			inv := xaBeA64PeepInvertBr(alHead(alTail(acc)), nth(1, p0))
			if (!(inv == nil)) {
				return alCons(inv, alTail(alTail(acc)))
			} else {
				return acc
			}
		} else {
			return acc
		}
	}
}

// Fold `(add-r rd rn rm)` or `(add-r-lsl rd rn rm sh)` into a following `[rd, #0]` load (overwriting `rd`)
// or store (when `rd` is proven dead afterwards) using register-offset `ldr-r*` / `str-r*`.
func xaBeA64PeepFoldAddrRx(ins any, ins1 any, rest any) any {
	op := alHead(ins)
	rd := nth(1, ins)
	rn := nth(2, ins)
	rm := nth(3, ins)
	sh := func() any { if alEq(op, alSym("add-r-lsl")) { return nth(4, ins) }; return 0 }()
	if (!((rd < 31) &&
		(rn < 31) &&
		(rm < 31) &&
		(!(rd == 29)) &&
		alEqual(nth(2, ins1), rd) &&
		alEqual(nth(3, ins1), 0))) {
		return nil
	} else {
		li := xaBeA64PeepLoadRxInfo(alHead(ins1))
		if ((!(li == nil)) && alEqual(nth(1, ins1), rd)) {
			if (sh == 0) {
				return []any{alHead(li), rd, rn, rm, 0}
			} else if ((alTail(li) > 0) && (sh == alTail(li))) {
				return []any{alHead(li), rd, rn, rm, 1}
			} else {
				return nil
			}
		} else {
			si := xaBeA64PeepStoreRxInfo(alHead(ins1))
			if ((!(si == nil)) &&
				(!(alEqual(nth(1, ins1), rd))) &&
				alTruthy(xaBeA64PeepGprDeadInP(rest, rd, 4))) {
				if (sh == 0) {
					return []any{alHead(si), nth(1, ins1), rn, rm, 0}
				} else if ((alTail(si) > 0) && (sh == alTail(si))) {
					return []any{alHead(si), nth(1, ins1), rn, rm, 1}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Fold `(mov-rr d s) (cmp-i/tst-bm d ...) (bcond cc tgt) <op overwriting d>` when `1 <= d <= 17` and `tgt` is in `ret1-m`.
func xaBeA64PeepFoldMovCmpBr(d any, s any, r1 any, ret1M any) any {
	if (!((d >= 1) && (d <= 17) && pairp(r1) && pairp(alTail(r1)) && pairp(alTail(alTail(r1))))) {
		return nil
	} else {
		ins1 := alHead(r1)
		op1 := alHead(ins1)
		ins2 := alHead(alTail(r1))
		ins3 := alHead(alTail(alTail(r1)))
		if ((alEq(op1, alSym("cmp-i")) || alEq(op1, alSym("tst-bm")) || alEq(op1, alSym("tst-bm0"))) &&
			alEqual(nth(1, ins1), d) &&
			alEq(alHead(ins2), alSym("bcond")) &&
			alHas(ret1M, nth(2, ins2))) {
			f3 := xaBeA64PeepFoldMovOp(d, s, ins3)
			if (f3 == nil) {
				return nil
			} else {
				i1p := func() any { if alEq(op1, alSym("cmp-i")) { return []any{alSym("cmp-i"), s, nth(2, ins1)} }; return []any{op1, s, nth(2, ins1), nth(3, ins1)} }()
				return alCons(i1p, alCons(ins2, alCons(f3, alTail(alTail(alTail(r1))))))
			}
		} else {
			return nil
		}
	}
}

// Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, and extensions.
func xaBeA64PeepRun(xs any, info any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, qslotM any, extM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		refM := nth(0, info)
		flagM := nth(1, info)
		ret1M := nth(2, info)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			lbl := nth(1, ins)
			acc1 := xaBeA64PeepTrimAccLbl(acc, nth(1, ins))
			if (alTruthy(xaBeA64PeepLocalLblP(lbl)) && (!(alHas(refM, lbl)))) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc1)
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, alCons(ins, acc1))
			}
		case alSym("mov-rr"):
			d := nth(1, ins)
			s := nth(2, ins)
			fmo := func() any {
				if ((d < 31) && (s < 31) && (!(d == 29)) && (!(d == s)) && pairp(r1)) {
					f0 := xaBeA64PeepFoldMovOp(d, s, alHead(r1))
					if (!(f0 == nil)) {
						return f0
					} else {
						return xaBeA64PeepFoldMovMem(d, s, alHead(r1), alTail(r1))
					}
				} else {
					return nil
				}
			}()
			fmc := func() any { if ((fmo == nil) && (d < 31) && (s < 31) && (!(d == 29)) && (!(d == s))) { return xaBeA64PeepFoldMovCmpBr(d, s, r1, ret1M) }; return nil }()
			if alEqual(d, s) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if (!(fmo == nil)) {
				return xaBeA64PeepRun(
					alCons(fmo, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else if (!(fmc == nil)) {
				return xaBeA64PeepRun(fmc, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if ((d < 31) && (!(d == 29)) && pairp(r1) && alTruthy(xaBeA64PeepKillsGprP(alHead(r1), d))) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if ((d < 31) &&
				(s < 31) &&
				(!(copyM == nil)) &&
				alTruthy(func() any {
					c1 := xaBeA64PeepAlGet(d, copyM)
					c2 := xaBeA64PeepAlGet(s, copyM)
					return (((!(c1 == nil)) && (c1 == s)) || ((!(c2 == nil)) && (c2 == d)))
				}())) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if ((d < 31) && (s < 31)) {
				cm1 := alCons(alCons(d, s), func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }())
				am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }()
				sext := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlGet(s, extM) }()
				em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
				em1 := func() any { if (sext == nil) { return em0 }; return alCons(alCons(d, sext), em0) }()
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, alCons(ins, acc))
			}
		case alSym("b"):
			if alTruthy(xaBeA64PeepLeadingLblP(r1, nth(1, ins))) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if (pairp(acc) &&
				alTruthy(func() any {
					op0 := alHead(alHead(acc))
					return alAnd(
						(alEq(op0, alSym("bcond")) ||
							alEq(op0, alSym("cbz")) ||
							alEq(op0, alSym("cbnz")) ||
							alEq(op0, alSym("tbz")) ||
							alEq(op0, alSym("tbnz"))),
						func() any {
							return xaBeA64PeepLeadingLblP(r1, xaBeA64PeepBrTgt(alHead(acc)))
						},
					)
				}())) {
				inv := xaBeA64PeepInvertBr(alHead(acc), nth(1, ins))
				if (!(inv == nil)) {
					return xaBeA64PeepRun(
						r1,
						info,
						safeSlotMin,
						hasJtblP,
						nil,
						nil,
						nil,
						nil,
						nil,
						alCons(inv, alTail(acc)),
					)
				} else {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, alCons(ins, acc))
				}
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, alCons(ins, acc))
			}
		case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
			tgt := xaBeA64PeepBrTgt(ins)
			r1s := xaBeA64PeepSkipUnrefLbls(r1, refM)
			if alTruthy(xaBeA64PeepLeadingLblP(r1, tgt)) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if (pairp(r1s) &&
				alEq(alHead(alHead(r1s)), alSym("b")) &&
				alTruthy(xaBeA64PeepLeadingLblP(alTail(r1s), tgt))) {
				tgt2 := nth(1, alHead(r1s))
				inv := xaBeA64PeepInvertBr(ins, tgt2)
				if (!(inv == nil)) {
					return xaBeA64PeepRun(
						alTail(r1s),
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						func() any { if alTruthy(xaBeA64PeepLeadingLblP(alTail(r1s), tgt2)) { return acc }; return alCons(inv, acc) }(),
					)
				} else {
					return xaBeA64PeepRun(
						r1,
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						alCons(ins, acc),
					)
				}
			} else {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("cmp-i"):
			if (alEqual(nth(2, ins), 0) &&
				(nth(1, ins) < 31) &&
				pairp(r1) &&
				alEq(alHead(alHead(r1)), alSym("bcond")) &&
				(alEqual(nth(1, alHead(r1)), "eq") || alEqual(nth(1, alHead(r1)), "ne")) &&
				alTruthy(xaBeA64PeepFlagsDeadBothP(alTail(r1), nth(2, alHead(r1)), flagM))) {
				cb := []any{
					func() any { if alEqual(nth(1, alHead(r1)), "eq") { return alSym("cbz") }; return alSym("cbnz") }(),
					nth(1, ins),
					nth(2, alHead(r1)),
				}
				return xaBeA64PeepRun(
					alCons(cb, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("tst-bm"):
			if (alEqual(nth(3, ins), 0) &&
				(nth(1, ins) < 31) &&
				pairp(r1) &&
				alEq(alHead(alHead(r1)), alSym("bcond")) &&
				(alEqual(nth(1, alHead(r1)), "eq") || alEqual(nth(1, alHead(r1)), "ne")) &&
				alTruthy(xaBeA64PeepFlagsDeadBothP(alTail(r1), nth(2, alHead(r1)), flagM))) {
				tb := []any{
					func() any { if alEqual(nth(1, alHead(r1)), "eq") { return alSym("tbz") }; return alSym("tbnz") }(),
					nth(1, ins),
					(alWrap((64 - nth(2, ins))) & 63),
					nth(2, alHead(r1)),
				}
				return xaBeA64PeepRun(
					alCons(tb, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("add-i"), alSym("sub-i"):
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			if (alEqual(nth(1, ins), nth(2, ins)) && alEqual(nth(3, ins), 0)) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
			} else if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				aa := func() any { if pairp(r1) { return xaBeA64PeepFoldAddAdd(ins, alHead(r1)) }; return nil }()
				if alEq(aa, alSym("nop")) {
					return xaBeA64PeepRun(alTail(r1), info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else if (!(aa == nil)) {
					return xaBeA64PeepRun(
						alCons(aa, alTail(r1)),
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						acc,
					)
				} else {
					folded := func() any { if pairp(r1) { return xaBeA64PeepFoldAddLoad(ins, alHead(r1)) }; return nil }()
					if (!(folded == nil)) {
						return xaBeA64PeepRun(
							alCons(folded, alTail(r1)),
							info,
							safeSlotMin,
							hasJtblP,
							copyM,
							andM,
							slotM,
							qslotM,
							extM,
							acc,
						)
					} else {
						d := nth(1, ins)
						rn := nth(2, ins)
						imm := nth(3, ins)
						sig := func() any { if ((d < 31) && (rn < 31) && (!(d == rn)) && (!(rn == 29))) { return []any{rn, op, imm} }; return nil }()
						cur := func() any { if ((sig == nil) || (andM == nil)) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
						if ((!(sig == nil)) && alEqual(cur, sig)) {
							return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
						} else {
							cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
							am0 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
							am1 := func() any { if (sig == nil) { return am0 }; return alCons(alCons(d, sig), am0) }()
							em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
							fpRef := alEqual(rn, 29)
							sm1 := func() any {
								if alTruthy(fpRef) {
									return nil
								} else if ((d < 31) && (!(slotM == nil))) {
									return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
								} else {
									return slotM
								}
							}()
							qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
							return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qsm1, em1, alCons(ins, acc))
						}
					}
				}
			}
		case alSym("ubfm"), alSym("sbfm"):
			d := nth(1, ins)
			rn := nth(2, ins)
			immr := nth(3, ins)
			imms := nth(4, ins)
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			shAlu := func() any { if ((retgt == nil) && pairp(r1)) { return xaBeA64PeepFoldShiftAlu(ins, alHead(r1)) }; return nil }()
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else if ((immr == 0) &&
				(d < 31) &&
				(rn < 31) &&
				(!(extM == nil)) &&
				alTruthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), alEq(op, alSym("sbfm")), imms))) {
				if (d == rn) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					return xaBeA64PeepRun(
						alCons([]any{alSym("mov-rr"), d, rn}, r1),
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						acc,
					)
				}
			} else if (alEq(op, alSym("ubfm")) &&
				(imms == 63) &&
				(d < 31) &&
				(rn < 31) &&
				pairp(r1) &&
				alEq(alHead(alHead(r1)), alSym("and-bm")) &&
				alEqual(nth(1, alHead(r1)), d) &&
				alEqual(nth(2, alHead(r1)), d) &&
				alEqual(nth(3, alHead(r1)), 0) &&
				(alWrap((immr + nth(4, alHead(r1)))) <= 63)) {
				return xaBeA64PeepRun(
					alCons([]any{alSym("ubfm"), d, rn, immr, alWrap((immr + nth(4, alHead(r1))))}, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else if (!(shAlu == nil)) {
				return xaBeA64PeepRun(
					alCons(shAlu, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
				am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
				sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
				em0 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
				em1 := func() any { if ((immr == 0) && (d < 31)) { return alCons(alCons(d, alCons(func() any { if alEq(op, alSym("sbfm")) { return alSym("sext") }; return alSym("zext") }(), imms)), em0) }; return em0 }()
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
			}
		case alSym("and-bm"), alSym("and-bm0"):
			d := nth(1, ins)
			rn := nth(2, ins)
			immr := nth(3, ins)
			imms := nth(4, ins)
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else if (alEq(op, alSym("and-bm")) &&
				(immr == 0) &&
				(d < 31) &&
				(rn < 31) &&
				(!(extM == nil)) &&
				alTruthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), nil, imms))) {
				if (d == rn) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					return xaBeA64PeepRun(
						alCons([]any{alSym("mov-rr"), d, rn}, r1),
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						acc,
					)
				}
			} else if ((d < 31) && (rn < 31)) {
				sig := []any{rn, op, immr, imms}
				cur := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
				if alEqual(cur, sig) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }()
					am0 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
					am1 := func() any { if (d == rn) { return am0 }; return alCons(alCons(d, sig), am0) }()
					sm1 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }()
					em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
					em1 := func() any { if (alEq(op, alSym("and-bm")) && (immr == 0)) { return alCons(alCons(d, alCons(alSym("zext"), imms)), em0) }; return em0 }()
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
				}
			} else if (d < 31) {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }()
				em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
				em1 := func() any { if (alEq(op, alSym("and-bm")) && (immr == 0)) { return alCons(alCons(d, alCons(alSym("zext"), imms)), em0) }; return em0 }()
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
			} else {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("mul"):
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			ma := func() any { if ((retgt == nil) && pairp(r1)) { return xaBeA64PeepFoldMulAdd(ins, alHead(r1)) }; return nil }()
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else if (!(ma == nil)) {
				return xaBeA64PeepRun(
					alCons(ma, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				d := nth(1, ins)
				cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
				am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
				sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
				em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
			}
		case alSym("ldur-x"):
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				rt := nth(1, ins)
				rn := nth(2, ins)
				off := nth(3, ins)
				if (alEqual(rn, 29) && (rt < 31) && (off < 0) && (off >= safeSlotMin)) {
					cached := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlGet(off, slotM) }()
					if ((!(cached == nil)) && (cached == rt)) {
						return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
					} else if (!(cached == nil)) {
						return xaBeA64PeepRun(
							alCons([]any{alSym("mov-rr"), rt, cached}, r1),
							info,
							safeSlotMin,
							hasJtblP,
							copyM,
							andM,
							slotM,
							qslotM,
							extM,
							acc,
						)
					} else {
						cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(rt, copyM, nil) }()
						am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(rt, andM, nil) }()
						sm0 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, slotM, nil), nil) }()
						sm1 := func() any { if (rt == 29) { return sm0 }; return alCons(alCons(off, rt), sm0) }()
						em1 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(rt, extM, nil) }()
						return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
					}
				} else {
					cm1 := func() any { if ((rt < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(rt, copyM, nil) }; return copyM }()
					am1 := func() any { if ((rt < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(rt, andM, nil) }; return andM }()
					sm1 := func() any { if ((rt < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(rt, slotM, nil) }; return slotM }()
					em1 := func() any { if ((rt < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(rt, extM, nil) }; return extM }()
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
				}
			}
		case alSym("stur-x"):
			rt := nth(1, ins)
			rn := nth(2, ins)
			off := nth(3, ins)
			if (!(alEqual(rn, 29))) {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			} else if ((off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlGet(off, slotM) }()
				if ((rt < 31) && (!(cached == nil)) && (cached == rt)) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					sm0 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotOff(off, slotM, nil) }()
					sm1 := func() any { if ((rt < 31) && (!(rt == 29))) { return alCons(alCons(off, rt), sm0) }; return sm0 }()
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, sm1, nil, extM, alCons(ins, acc))
				}
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, nil, extM, alCons(ins, acc))
			}
		case alSym("ldur-q"):
			rt := nth(1, ins)
			rn := nth(2, ins)
			off := nth(3, ins)
			if (alEqual(rn, 29) && (off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlGet(off, qslotM) }()
				if ((!(cached == nil)) && (cached == rt)) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else if (!(cached == nil)) {
					qsm1 := xaBeA64PeepAlDelSlotReg(rt, qslotM, nil)
					return xaBeA64PeepRun(
						r1,
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qsm1,
						extM,
						alCons([]any{alSym("v-mov"), rt, cached}, acc),
					)
				} else {
					qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, qslotM, nil), nil) }()
					qsm1 := alCons(alCons(off, rt), qsm0)
					return xaBeA64PeepRun(
						r1,
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qsm1,
						extM,
						alCons(ins, acc),
					)
				}
			} else {
				qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, qslotM, nil) }()
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qsm1,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("stur-q"):
			rt := nth(1, ins)
			rn := nth(2, ins)
			off := nth(3, ins)
			if (!(alEqual(rn, 29))) {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			} else if ((off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlGet(off, qslotM) }()
				if ((!(cached == nil)) && (cached == rt)) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotOff(off, qslotM, nil) }()
					qsm1 := alCons(alCons(off, rt), qsm0)
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, qsm1, extM, alCons(ins, acc))
				}
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, nil, extM, alCons(ins, acc))
			}
		case alSym("cmn-i"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("tst-bm0"), alSym("tst-r"), alSym("fcmp-d"), alSym("fcmp-s"), alSym("bcond-far"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz-far"), alSym("tbnz-far"):
			return xaBeA64PeepRun(
				r1,
				info,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				alCons(ins, acc),
			)
		case alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("scvtf-dx"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-movi0"):
			qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(1, ins), qslotM, nil) }()
			return xaBeA64PeepRun(
				r1,
				info,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				qsm1,
				extM,
				alCons(ins, acc),
			)
		case alSym("v-add"), alSym("v-mul"), alSym("v-mla"), alSym("v-cmeq"), alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-orr"), alSym("v-ushr"), alSym("v-usra"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-gpr"), alSym("v-dup-elt"):
			qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(2, ins), qslotM, nil) }()
			return xaBeA64PeepRun(
				r1,
				info,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				qsm1,
				extM,
				alCons(ins, acc),
			)
		case alSym("ldp-d-off"), alSym("ldp-q-off"):
			qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(1, ins), qslotM, nil) }()
			qsm1 := func() any { if (qsm0 == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(2, ins), qsm0, nil) }()
			return xaBeA64PeepRun(
				r1,
				info,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				qsm1,
				extM,
				alCons(ins, acc),
			)
		case alSym("ldp-off"):
			r0 := nth(1, ins)
			r2 := nth(2, ins)
			cm0 := func() any { if ((r0 < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(r0, copyM, nil) }; return copyM }()
			cm1 := func() any { if ((r2 < 31) && (!(cm0 == nil))) { return xaBeA64PeepAlDelCopy(r2, cm0, nil) }; return cm0 }()
			am0 := func() any { if ((r0 < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(r0, andM, nil) }; return andM }()
			am1 := func() any { if ((r2 < 31) && (!(am0 == nil))) { return xaBeA64PeepAlDelAnd(r2, am0, nil) }; return am0 }()
			sm0 := func() any { if ((r0 < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(r0, slotM, nil) }; return slotM }()
			sm1 := func() any { if ((r2 < 31) && (!(sm0 == nil))) { return xaBeA64PeepAlDelSlotReg(r2, sm0, nil) }; return sm0 }()
			em0 := func() any { if ((r0 < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(r0, extM, nil) }; return extM }()
			em1 := func() any { if ((r2 < 31) && (!(em0 == nil))) { return xaBeA64PeepAlDelExt(r2, em0, nil) }; return em0 }()
			return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
		case alSym("str-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"), alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"):
			if (!(alEqual(nth(2, ins), 29))) {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, nil, extM, alCons(ins, acc))
			}
		case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
			if (alEqual(nth(2, ins), 29) || alEqual(nth(3, ins), 29)) {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, nil, extM, alCons(ins, acc))
			} else {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			}
		case alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"):
			if (!(alEqual(nth(3, ins), 29))) {
				return xaBeA64PeepRun(
					r1,
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					alCons(ins, acc),
				)
			} else {
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, nil, nil, extM, alCons(ins, acc))
			}
		case alSym("movz"), alSym("movn"):
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				d := nth(1, ins)
				sig := func() any { if ((d < 31) && (!(d == 29))) { return []any{-1, op, nth(2, ins), nth(3, ins)} }; return nil }()
				cur := func() any { if ((sig == nil) || (andM == nil)) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
				if ((!(sig == nil)) && alEqual(cur, sig)) {
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, copyM, andM, slotM, qslotM, extM, acc)
				} else {
					cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
					am0 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
					am1 := func() any { if (sig == nil) { return am0 }; return alCons(alCons(d, sig), am0) }()
					sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
					em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qslotM, em1, alCons(ins, acc))
				}
			}
		case alSym("add-r"), alSym("add-r-lsl"):
			rx := func() any { if pairp(r1) { return xaBeA64PeepFoldAddrRx(ins, alHead(r1), alTail(r1)) }; return nil }()
			if (!(rx == nil)) {
				return xaBeA64PeepRun(
					alCons(rx, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				retgt := xaBeA64PeepTryRetarget(ins, r1)
				if (!(retgt == nil)) {
					return xaBeA64PeepRun(
						alCons(retgt, alTail(r1)),
						info,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						acc,
					)
				} else {
					d := nth(1, ins)
					cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
					am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
					fpRef := (alEqual(nth(2, ins), 29) || alEqual(nth(3, ins), 29))
					sm1 := func() any {
						if alTruthy(fpRef) {
							return nil
						} else if ((d < 31) && (!(slotM == nil))) {
							return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
						} else {
							return slotM
						}
					}()
					qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
					em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
					return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qsm1, em1, alCons(ins, acc))
				}
			}
		case alSym("movk"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("madd"), alSym("msub"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("neg-r"), alSym("mvn-r"), alSym("cset"), alSym("csel"), alSym("adr-lbl"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("ldr-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
			retgt := func() any { if alEq(op, alSym("movk")) { return nil }; return xaBeA64PeepTryRetarget(ins, r1) }()
			if (!(retgt == nil)) {
				return xaBeA64PeepRun(
					alCons(retgt, alTail(r1)),
					info,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					acc,
				)
			} else {
				d := nth(1, ins)
				cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
				am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
				fpRef := (((alEq(op, alSym("add-r")) ||
							alEq(op, alSym("sub-r")) ||
							alEq(op, alSym("add-i12")) ||
							alEq(op, alSym("sub-i12"))) &&
						alEqual(nth(2, ins), 29)) ||
					(alEq(op, alSym("add-r")) && alEqual(nth(3, ins), 29)))
				sm1 := func() any {
					if alTruthy(fpRef) {
						return nil
					} else if ((d < 31) && (!(slotM == nil))) {
						return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
					} else {
						return slotM
					}
				}()
				qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
				em0 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
				oext := func() any { if (d < 31) { return xaBeA64PeepOpExt(op) }; return nil }()
				em1 := func() any { if (oext == nil) { return em0 }; return alCons(alCons(d, oext), em0) }()
				return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, cm1, am1, sm1, qsm1, em1, alCons(ins, acc))
			}
		default:
			return xaBeA64PeepRun(r1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, alCons(ins, acc))
		}
	}
}

// Run jump-threading, local peephole optimization, and adjacent LDP/STP pairing on an AArch64 IR list.
func xaBeA64PeepholeEx(irList any, safeSlotMin any, hasJtblP any) any {
	if (irList == nil) {
		return irList
	} else {
		ir1 := xaBeA64PeepThreadJmps(irList)
		info := xaBeA64PeepLabelInfo(ir1, map[any]any{}, map[any]any{}, map[any]any{})
		ir2 := xaBeA64PeepRun(ir1, info, safeSlotMin, hasJtblP, nil, nil, nil, nil, nil, nil)
		return xaBeA64PeepPairLdst(ir2, nil)
	}
}

// Run the O(n) local AArch64 IR peephole optimizer before assembly.
func xaBeA64Peephole(irList any) any {
	return xaBeA64PeepholeEx(irList, -1000000000, true)
}

// Streaming & packed AArch64 assembler (fn-local ltbl, *-far external widening, NOP=0xd503201f)
// Initialize a streaming per-function packed AArch64 assembler state `(pos gtbl acc rels widx sdefs)`.
func xaBeA64StreamNew(startPos any, seedGtbl any) any {
	return []any{
		startPos,
		func() any { if (seedGtbl == nil) { return map[any]any{} }; return seedGtbl }(),
		nil,
		nil,
		0,
		nil,
	}
}

// Append `n` AArch64 `NOP` words (`0xd503201f`) for executable alignment padding in packed chunks.
func xaBeA64PushNopWords(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBeA64PushNopWords(alWrap((n - 1)), alCons(xaPkU32(3573751839), acc))
	}
}

// Collect string labels defined inside a single function so inter-function branches can be identified.
func xaBeA64FnCollectStrLbls(forms any, tbl any) any {
	if (forms == nil) {
		return tbl
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("lbl")) && stringp(nth(1, f))) {
			return xaBeA64FnCollectStrLbls(alTail(forms), alPut(tbl, nth(1, f), true))
		} else {
			return xaBeA64FnCollectStrLbls(alTail(forms), tbl)
		}
	}
}

// Pre-widen conditional branches targeting external string labels to `*-far` so chunk linking only needs 26-bit relocs.
func xaBeA64FnWidenExtBr(forms any, fnStrLbls any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		op := alHead(f)
		nf := func() any {
			if ((alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) &&
				stringp(nth(2, f)) &&
				(!(alHas(fnStrLbls, nth(2, f))))) {
				return []any{
					func() any {
						__xar_case_k := op
						switch __xar_case_k {
						case alSym("bcond"):
							return alSym("bcond-far")
						case alSym("cbz"):
							return alSym("cbz-far")
						default:
							return alSym("cbnz-far")
						}
					}(),
					nth(1, f),
					nth(2, f),
				}
			} else if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) &&
				stringp(nth(3, f)) &&
				(!(alHas(fnStrLbls, nth(3, f))))) {
				return []any{
					func() any { if alEq(op, alSym("tbz")) { return alSym("tbz-far") }; return alSym("tbnz-far") }(),
					nth(1, f),
					nth(2, f),
					nth(3, f),
				}
			} else {
				return f
			}
		}()
		return xaBeA64FnWidenExtBr(alTail(forms), fnStrLbls, alCons(nf, acc))
	}
}

// Bind numeric labels into function-local `ltbl` and string labels into chunk `fn-gtbl` + export `sdefs`.
func xaBeA64FnBindPending(pending any, pos any, vbase any, ltbl any, fnGtbl any, sdefs any) any {
	if (pending == nil) {
		return []any{ltbl, fnGtbl, sdefs}
	} else {
		nm := alHead(pending)
		vaddr := (vbase + pos)
		if numberp(nm) {
			if alHas(ltbl, nm) {
				panic(alCat("Duplicate AArch64 local label: ", alStr(nm)))
			} else {
				return xaBeA64FnBindPending(
					alTail(pending),
					pos,
					vbase,
					alPut(ltbl, nm, alCons(vaddr, true)),
					fnGtbl,
					sdefs,
				)
			}
		} else if alHas(fnGtbl, nm) {
			panic(alCat("Duplicate AArch64 label: ", alStr(nm)))
		} else {
			return xaBeA64FnBindPending(
				alTail(pending),
				pos,
				vbase,
				ltbl,
				alPut(fnGtbl, nm, alCons(vaddr, true)),
				alCons(alCons(nm, pos), sdefs),
			)
		}
	}
}

// Compute per-function instruction offsets and bind local/string labels in streaming packed assembly.
func xaBeA64FnLayoutLoop(forms any, pos any, vbase any, pending any, ltbl any, fnGtbl any, sdefs any) any {
	if (forms == nil) {
		bs := xaBeA64FnBindPending(pending, pos, vbase, ltbl, fnGtbl, sdefs)
		return []any{pos, nth(0, bs), nth(1, bs), nth(2, bs)}
	} else {
		form := alHead(forms)
		op := alHead(form)
		if alEq(op, alSym("lbl")) {
			return xaBeA64FnLayoutLoop(
				alTail(forms),
				pos,
				vbase,
				alCons(nth(1, form), pending),
				ltbl,
				fnGtbl,
				sdefs,
			)
		} else if (alEq(op, alSym("align8")) || alEq(op, alSym("align16"))) {
			pad := xaBeA64AlignPad(pos, func() any { if alEq(op, alSym("align16")) { return 16 }; return 8 }())
			return xaBeA64FnLayoutLoop(alTail(forms), (pos + pad), vbase, pending, ltbl, fnGtbl, sdefs)
		} else if alEq(op, alSym("zeros")) {
			cnt := nth(1, form)
			sz := func() any { if (cnt > 0) { return xaBeA64AlignUp(cnt, 4) }; return 0 }()
			return xaBeA64FnLayoutLoop(alTail(forms), (pos + sz), vbase, pending, ltbl, fnGtbl, sdefs)
		} else {
			if (!((pos & 3) == 0)) {
				panic(alCat("Unaligned AArch64 instruction at ", alStr(pos)))
			} else {
				sz := func() any {
					if (alEq(op, alSym("adr-lbl")) ||
						alEq(op, alSym("bcond-far")) ||
						alEq(op, alSym("cbz-far")) ||
						alEq(op, alSym("cbnz-far")) ||
						alEq(op, alSym("tbz-far")) ||
						alEq(op, alSym("tbnz-far"))) {
						return 8
					} else {
						return 4
					}
				}()
				bs := xaBeA64FnBindPending(pending, pos, vbase, ltbl, fnGtbl, sdefs)
				return xaBeA64FnLayoutLoop(alTail(forms), (pos + sz), vbase, nil, nth(0, bs), nth(1, bs), nth(2, bs))
			}
		}
	}
}

// Check whether any function-local `tbz`/`tbnz` exceeds ±32 KiB during streaming function layout.
func xaBeA64FnHasOobTbzP(forms any, pos any, vbase any, ltbl any, fnGtbl any) any {
	if (forms == nil) {
		return nil
	} else {
		form := alHead(forms)
		op := alHead(form)
		sz := func() any {
			if alEq(op, alSym("zeros")) {
				if (nth(1, form) > 0) {
					return xaBeA64AlignUp(nth(1, form), 4)
				} else {
					return 0
				}
			} else {
				return xaBeA64FormSize(form, pos)
			}
		}()
		if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) &&
			alTruthy(func() any {
				lbl := nth(3, form)
				tbl := func() any { if numberp(lbl) { return ltbl }; return fnGtbl }()
				delta := (xaBeA64LookupLbl(lbl, tbl, true) - (vbase + pos))
				return ((delta < -32768) || (delta >= 32768))
			}())) {
			return true
		} else {
			return xaBeA64FnHasOobTbzP(alTail(forms), (pos + sz), vbase, ltbl, fnGtbl)
		}
	}
}

// Widen out-of-range function-local `bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` to `*-far` in streaming assembly.
func xaBeA64FnWidenBcondLoop(forms any, pos any, vbase any, ltbl any, fnGtbl any, changed any, acc any) any {
	if (forms == nil) {
		return alCons(changed, reverse(acc))
	} else {
		form := alHead(forms)
		op := alHead(form)
		sz := func() any {
			if alEq(op, alSym("zeros")) {
				if (nth(1, form) > 0) {
					return xaBeA64AlignUp(nth(1, form), 4)
				} else {
					return 0
				}
			} else {
				return xaBeA64FormSize(form, pos)
			}
		}()
		if (alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) {
			lbl := nth(2, form)
			tbl := func() any { if numberp(lbl) { return ltbl }; return fnGtbl }()
			tgt := xaBeA64LookupLbl(lbl, tbl, true)
			delta := (tgt - (vbase + pos))
			if ((delta < -1048576) || (delta >= 1048576)) {
				farOp := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("bcond"):
						return alSym("bcond-far")
					case alSym("cbz"):
						return alSym("cbz-far")
					default:
						return alSym("cbnz-far")
					}
				}()
				return xaBeA64FnWidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					ltbl,
					fnGtbl,
					true,
					alCons([]any{farOp, nth(1, form), lbl}, acc),
				)
			} else {
				return xaBeA64FnWidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					ltbl,
					fnGtbl,
					changed,
					alCons(form, acc),
				)
			}
		} else if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) {
			lbl := nth(3, form)
			tbl := func() any { if numberp(lbl) { return ltbl }; return fnGtbl }()
			tgt := xaBeA64LookupLbl(lbl, tbl, true)
			delta := (tgt - (vbase + pos))
			if ((delta < -32768) || (delta >= 32768)) {
				farOp := func() any { if alEq(op, alSym("tbz")) { return alSym("tbz-far") }; return alSym("tbnz-far") }()
				return xaBeA64FnWidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					ltbl,
					fnGtbl,
					true,
					alCons([]any{farOp, nth(1, form), nth(2, form), lbl}, acc),
				)
			} else {
				return xaBeA64FnWidenBcondLoop(
					alTail(forms),
					(pos + sz),
					vbase,
					ltbl,
					fnGtbl,
					changed,
					alCons(form, acc),
				)
			}
		} else {
			return xaBeA64FnWidenBcondLoop(
				alTail(forms),
				(pos + sz),
				vbase,
				ltbl,
				fnGtbl,
				changed,
				alCons(form, acc),
			)
		}
	}
}

// Run per-function layout + branch-widening fixpoint using split local/global label tables.
func xaBeA64FnLayoutFixpoint(forms any, startPos any, vbase any, gtbl any, sdefs any) any {
	lay := xaBeA64FnLayoutLoop(forms, startPos, vbase, nil, map[any]any{}, gtbl, sdefs)
	endPos := nth(0, lay)
	ltbl := nth(1, lay)
	fnGtbl := nth(2, lay)
	sdefs1 := nth(3, lay)
	span := (endPos - startPos)
	if (span < 32768) {
		return []any{endPos, ltbl, fnGtbl, sdefs1, forms}
	} else if ((span < 1048576) && (!(alTruthy(xaBeA64FnHasOobTbzP(forms, startPos, vbase, ltbl, fnGtbl))))) {
		return []any{endPos, ltbl, fnGtbl, sdefs1, forms}
	} else {
		wr := xaBeA64FnWidenBcondLoop(forms, startPos, vbase, ltbl, fnGtbl, nil, nil)
		if alTruthy(alHead(wr)) {
			return xaBeA64FnLayoutFixpoint(alTail(wr), startPos, vbase, gtbl, sdefs)
		} else {
			return []any{endPos, ltbl, fnGtbl, sdefs1, forms}
		}
	}
}

// Encode a `B`/`BL` immediately when its target is already known, else emit a placeholder + `'b26` relocation.
func xaBeA64FnEncRelBr(base any, lbl any, pcVaddr any, ltbl any, gtbl any, widx any, acc any, rels any) any {
	isNum := numberp(lbl)
	tbl := func() any { if alTruthy(isNum) { return ltbl }; return gtbl }()
	if (alTruthy(isNum) || alHas(tbl, lbl)) {
		w := xaBeA64BranchWord(base, lbl, pcVaddr, tbl)
		return alCons(alCons(xaPkU32(w), acc), rels)
	} else {
		return alCons(alCons(xaPkU32(0), acc), alCons([]any{alSym("b26"), widx, lbl, base}, rels))
	}
}

// Encode one laid-out function into packed 32-bit instruction words plus deferred `'b26`/`'adrp2` relocations.
func xaBeA64FnEncodeLoop(forms any, pos any, vbase any, ltbl any, gtbl any, acc any, rels any, widx any) any {
	if (forms == nil) {
		return []any{acc, rels, widx}
	} else {
		form := alHead(forms)
		op := alHead(form)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			return xaBeA64FnEncodeLoop(alTail(forms), pos, vbase, ltbl, gtbl, acc, rels, widx)
		case alSym("align8"), alSym("align16"):
			pad := xaBeA64AlignPad(pos, func() any { if alEq(op, alSym("align16")) { return 16 }; return 8 }())
			nw := alDiv(pad, 4)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + pad),
				vbase,
				ltbl,
				gtbl,
				xaBeA64PushNopWords(nw, acc),
				rels,
				alWrap((widx + nw)),
			)
		case alSym("zeros"):
			cnt := nth(1, form)
			nw := func() any { if (cnt > 0) { return alDiv(xaBeA64AlignUp(cnt, 4), 4) }; return 0 }()
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + alWrap((nw * 4))),
				vbase,
				ltbl,
				gtbl,
				xaBeA64PushNopWords(nw, acc),
				rels,
				alWrap((widx + nw)),
			)
		case alSym("adr-lbl"):
			albl := nth(2, form)
			arel := func() any { if numberp(albl) { return []any{alSym("adrp2-off"), widx, (xaBeA64LookupLbl(albl, ltbl, nil) - vbase), nth(1, form)} }; return []any{alSym("adrp2"), widx, albl, nth(1, form)} }()
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				ltbl,
				gtbl,
				alCons(xaPkU32(0), alCons(xaPkU32(0), acc)),
				alCons(arel, rels),
				alWrap((widx + 2)),
			)
		case alSym("bcond-far"):
			cc := nth(1, form)
			lbl := nth(2, form)
			c := xaBeA64CcCode(cc)
			if (c >= 14) {
				pr := xaBeA64FnEncRelBr(335544320, lbl, (vbase + pos), ltbl, gtbl, widx, acc, rels)
				return xaBeA64FnEncodeLoop(
					alTail(forms),
					(pos + 8),
					vbase,
					ltbl,
					gtbl,
					alCons(xaPkU32(3573751839), alHead(pr)),
					alTail(pr),
					alWrap((widx + 2)),
				)
			} else {
				inv := xaBeA64CcCode(xaBeA64InvertCc(cc))
				w0 := xaBeA64U32((1409286144 | (alWrap(alShl(2, 5)) | inv)))
				pr := xaBeA64FnEncRelBr(
					335544320,
					lbl,
					((vbase + pos) + 4),
					ltbl,
					gtbl,
					alWrap((widx + 1)),
					alCons(xaPkU32(w0), acc),
					rels,
				)
				return xaBeA64FnEncodeLoop(
					alTail(forms),
					(pos + 8),
					vbase,
					ltbl,
					gtbl,
					alHead(pr),
					alTail(pr),
					alWrap((widx + 2)),
				)
			}
		case alSym("cbz-far"), alSym("cbnz-far"):
			invBase := func() any { if alEq(op, alSym("cbnz-far")) { return 3019898880 }; return 3036676096 }()
			r := xaBeA64ChkReg31(nth(1, form), "cbz rt")
			w0 := xaBeA64U32((invBase | (alWrap(alShl(2, 5)) | r)))
			pr := xaBeA64FnEncRelBr(
				335544320,
				nth(2, form),
				((vbase + pos) + 4),
				ltbl,
				gtbl,
				alWrap((widx + 1)),
				alCons(xaPkU32(w0), acc),
				rels,
			)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				ltbl,
				gtbl,
				alHead(pr),
				alTail(pr),
				alWrap((widx + 2)),
			)
		case alSym("tbz-far"), alSym("tbnz-far"):
			invBase := func() any { if alEq(op, alSym("tbnz-far")) { return 905969664 }; return 922746880 }()
			b := xaBeA64ChkU(nth(2, form), 63, "tbz bit")
			b5 := alShr(b, 5)
			b40 := (b & 31)
			r := xaBeA64ChkReg31(nth(1, form), "tbz rt")
			w0 := xaBeA64U32((invBase | (alWrap(alShl(b5, 31)) | (alWrap(alShl(b40, 19)) | (alWrap(alShl(2, 5)) | r)))))
			pr := xaBeA64FnEncRelBr(
				335544320,
				nth(3, form),
				((vbase + pos) + 4),
				ltbl,
				gtbl,
				alWrap((widx + 1)),
				alCons(xaPkU32(w0), acc),
				rels,
			)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 8),
				vbase,
				ltbl,
				gtbl,
				alHead(pr),
				alTail(pr),
				alWrap((widx + 2)),
			)
		case alSym("b"), alSym("bl"):
			base := func() any { if alEq(op, alSym("b")) { return 335544320 }; return 2483027968 }()
			pr := xaBeA64FnEncRelBr(base, nth(1, form), (vbase + pos), ltbl, gtbl, widx, acc, rels)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 4),
				vbase,
				ltbl,
				gtbl,
				alHead(pr),
				alTail(pr),
				alWrap((widx + 1)),
			)
		case alSym("bcond"), alSym("cbz"), alSym("cbnz"):
			lbl := nth(2, form)
			tbl := func() any { if numberp(lbl) { return ltbl }; return gtbl }()
			w := xaBeA64InstWord(form, (vbase + pos), tbl)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 4),
				vbase,
				ltbl,
				gtbl,
				alCons(xaPkU32(w), acc),
				rels,
				alWrap((widx + 1)),
			)
		case alSym("tbz"), alSym("tbnz"):
			lbl := nth(3, form)
			tbl := func() any { if numberp(lbl) { return ltbl }; return gtbl }()
			w := xaBeA64InstWord(form, (vbase + pos), tbl)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 4),
				vbase,
				ltbl,
				gtbl,
				alCons(xaPkU32(w), acc),
				rels,
				alWrap((widx + 1)),
			)
		default:
			w := xaBeA64InstWord(form, (vbase + pos), nil)
			return xaBeA64FnEncodeLoop(
				alTail(forms),
				(pos + 4),
				vbase,
				ltbl,
				gtbl,
				alCons(xaPkU32(w), acc),
				rels,
				alWrap((widx + 1)),
			)
		}
	}
}

// Assemble one function's IR into a streaming chunk (external branch widening, fixpoint layout, and encoding).
func xaBeA64StreamAddFnIr(forms any, vbase any, sst any) any {
	pos := nth(0, sst)
	gtbl := nth(1, sst)
	acc := nth(2, sst)
	rels := nth(3, sst)
	widx := nth(4, sst)
	sdefs := nth(5, sst)
	fnStrLbls := xaBeA64FnCollectStrLbls(forms, map[any]any{})
	pforms := xaBeA64FnWidenExtBr(forms, fnStrLbls, nil)
	lay := xaBeA64FnLayoutFixpoint(pforms, pos, vbase, gtbl, sdefs)
	endPos := nth(0, lay)
	ltbl := nth(1, lay)
	gtbl1 := nth(2, lay)
	sdefs1 := nth(3, lay)
	wforms := nth(4, lay)
	enc := xaBeA64FnEncodeLoop(wforms, pos, vbase, ltbl, gtbl1, acc, rels, widx)
	return []any{endPos, gtbl1, nth(0, enc), nth(1, enc), nth(2, enc), sdefs1}
}

// Pad a streaming code chunk to 16-byte alignment with NOPs and pack its words into an `i64-vec`.
func xaBeA64StreamFinishChunk(sst any) any {
	cpos0 := nth(0, sst)
	acc0 := nth(2, sst)
	cpad := xaBeA64AlignPad(cpos0, 16)
	nw := alDiv(cpad, 4)
	cpos := (cpos0 + cpad)
	acc1 := xaBeA64PushNopWords(nw, acc0)
	pvec := alVecFromList(reverse(acc1))
	rels := reverse(nth(3, sst))
	sdefs := reverse(nth(5, sst))
	return []any{cpos, pvec, rels, sdefs}
}

// Shift a chunk's relative string label offsets by its final virtual base address into the global symbol table.
func xaBeA64ShiftSdefs(sdefs any, cvbase any, gtbl any) any {
	if (sdefs == nil) {
		return gtbl
	} else {
		ent := alHead(sdefs)
		nm := alHead(ent)
		vaddr := (cvbase + alTail(ent))
		if alHas(gtbl, nm) {
			panic(alCat("Duplicate AArch64 label: ", alStr(nm)))
		} else {
			return xaBeA64ShiftSdefs(alTail(sdefs), cvbase, alPut(gtbl, nm, alCons(vaddr, true)))
		}
	}
}

// Place all parallel-compiled packed code chunks contiguously starting at `code-off` and build the global symbol table.
func xaBeA64ShiftChunksLoop(chunks any, pos any, vbase any, gtbl any, revPlaced any) any {
	if (chunks == nil) {
		return []any{pos, gtbl, reverse(revPlaced)}
	} else {
		ch := alHead(chunks)
		cpos := nth(0, ch)
		pvec := nth(1, ch)
		rels := nth(2, ch)
		sdefs := nth(3, ch)
		cvbase := (vbase + pos)
		gtbl1 := xaBeA64ShiftSdefs(sdefs, cvbase, gtbl)
		return xaBeA64ShiftChunksLoop(
			alTail(chunks),
			(pos + cpos),
			vbase,
			gtbl1,
			alCons([]any{pvec, rels, cvbase}, revPlaced),
		)
	}
}

// Resolve a chunk's `'b26`, `'adrp2`, and `'adrp2-off` relocations into `(word-idx, patched-u32)` pairs.
func xaBeA64ResolveRelsLoop(rels any, cvbase any, tbl3 any, racc any) any {
	if (rels == nil) {
		return alVecFromList(reverse(racc))
	} else {
		rel := alHead(rels)
		kind := nth(0, rel)
		widx := nth(1, rel)
		lbl := nth(2, rel)
		extra := nth(3, rel)
		pc := (cvbase + alWrap((widx * 4)))
		if alEq(kind, alSym("b26")) {
			tgt := xaBeA64LookupLbl(lbl, tbl3, true)
			w := xaBeA64BranchDeltaWord(extra, (tgt - pc), lbl)
			return xaBeA64ResolveRelsLoop(alTail(rels), cvbase, tbl3, alCons(xaPkU32(w), alCons(widx, racc)))
		} else if alEq(kind, alSym("adrp2-off")) {
			ws := xaBeA64AdrpWordsAddr(extra, (cvbase + lbl), pc)
			return xaBeA64ResolveRelsLoop(
				alTail(rels),
				cvbase,
				tbl3,
				alCons(xaPkU32(alTail(ws)), alCons(alWrap((widx + 1)), alCons(xaPkU32(alHead(ws)), alCons(widx, racc)))),
			)
		} else {
			ws := xaBeA64AdrpWords(extra, lbl, pc, tbl3)
			return xaBeA64ResolveRelsLoop(
				alTail(rels),
				cvbase,
				tbl3,
				alCons(xaPkU32(alTail(ws)), alCons(alWrap((widx + 1)), alCons(xaPkU32(alHead(ws)), alCons(widx, racc)))),
			)
		}
	}
}

// Attach each placed code chunk's resolved relocation patch vector for streaming ELF emission.
func xaBeA64PushResolvedChunks(placed any, tbl3 any, acc any) any {
	if (placed == nil) {
		return acc
	} else {
		pl := alHead(placed)
		pvec := nth(0, pl)
		rels := nth(1, pl)
		cvbase := nth(2, pl)
		acc1 := func() any { if (alLen(pvec) == 0) { return acc }; return alCons([]any{pvec, xaBeA64ResolveRelsLoop(rels, cvbase, tbl3, nil)}, acc) }()
		return xaBeA64PushResolvedChunks(alTail(placed), tbl3, acc1)
	}
}

// Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a 2-segment static ELF64 image;
// `jit-note-p` adds a third PT_NOTE PHDR carrying the `A64_AIR_JIT_V01` capability note (code then starts at 272).
func xaBeA64ParMergePackedOpts(codeChunks any, dataForms any, bssSize any, jitNoteP any) any {
	vbase := 4194304
	codeOff := func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return 176 }()
	sh := xaBeA64ShiftChunksLoop(codeChunks, codeOff, vbase, map[any]any{}, nil)
	codeEnd := nth(0, sh)
	tbl1 := nth(1, sh)
	placed := nth(2, sh)
	dataOff := xaBeA64AlignUp(codeEnd, 65536)
	dataVaddr := (vbase + dataOff)
	dlay := xaBeA64LayoutLoop(dataForms, 0, dataVaddr, nil, tbl1)
	dataSz := alHead(dlay)
	tbl2 := alTail(dlay)
	bssPad := xaBeA64AlignPad(dataSz, 8)
	bssVaddr := ((dataVaddr + dataSz) + bssPad)
	tbl3 := alPut(tbl2, "xa_bss_base", alCons(bssVaddr, nil))
	entry := xaBeA64LookupLbl("_start", tbl3, true)
	dmemsz := ((dataSz + bssPad) + bssSize)
	r0 := xaBeA64PushEhdr(entry, func() any { if alTruthy(jitNoteP) { return 3 }; return 2 }(), nil)
	r1 := xaBeA64PushPhdr(5, 0, vbase, codeEnd, codeEnd, 65536, r0)
	r2 := xaBeA64PushPhdr(6, dataOff, dataVaddr, dataSz, dmemsz, 65536, r1)
	r2b := func() any { if alTruthy(jitNoteP) { return xaPushAirJitNoteRaw(vbase, alCat("A64_AIR_", "JIT_V01"), r2) }; return r2 }()
	r3 := xaBeA64PushResolvedChunks(placed, tbl3, r2b)
	gap := (dataOff - codeEnd)
	r4 := xaPushZerosRaw(gap, r3)
	r5 := xaBeA64EncodeLoop(dataForms, 0, dataVaddr, tbl3, r4)
	totBytes := (dataOff + dataSz)
	return alCons(totBytes, reverse(r5))
}

// Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a plain 2-PHDR static ELF64 image.
func xaBeA64ParMergePacked(codeChunks any, dataForms any, bssSize any) any {
	return xaBeA64ParMergePackedOpts(codeChunks, dataForms, bssSize, nil)
}

// Single-segment compatibility wrapper (for origin/arm64-style form lists)
// Translate legacy/origin-style AArch64 mnemonic aliases (`label`, `adr`, `ldr`, `add`, etc.) to internal IR forms.
func xaBeA64NormRawForm(f any) any {
	op := alHead(f)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("label"):
		return []any{alSym("lbl"), nth(1, f)}
	case alSym("adr"):
		return []any{alSym("adr-lbl"), nth(1, f), nth(2, f)}
	case alSym("adr-far"):
		return []any{alSym("adr-lbl"), nth(1, f), nth(2, f)}
	case alSym("u64-address"):
		return []any{alSym("u64-lbl"), nth(1, f), nth(2, f)}
	case alSym("cmp"):
		return []any{alSym("cmp-r"), nth(1, f), nth(2, f)}
	case alSym("add"):
		return []any{alSym("add-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("adds"):
		return []any{alSym("adds-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("sub"):
		return []any{alSym("sub-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("and"):
		return []any{alSym("and-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("orr"):
		return []any{alSym("orr-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("eor"):
		return []any{alSym("eor-r"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("ldr"):
		return []any{alSym("ldr-x"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("str"):
		return []any{alSym("str-x"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("ldrb"):
		return []any{alSym("ldr-b"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("strb"):
		return []any{alSym("str-b"), nth(1, f), nth(2, f), nth(3, f)}
	case alSym("movz"):
		return []any{alSym("movz"), nth(1, f), nth(2, f), 0}
	case alSym("movk"):
		return []any{alSym("movk"), nth(1, f), nth(2, f), alDiv(nth(3, f), 16)}
	default:
		return f
	}
}

// Normalize a list of legacy raw AArch64 assembly forms.
func xaBeA64NormRawForms(fs any, acc any) any {
	if (fs == nil) {
		return reverse(acc)
	} else {
		return xaBeA64NormRawForms(alTail(fs), alCons(xaBeA64NormRawForm(alHead(fs)), acc))
	}
}

// Emit a minimal single-segment (RX) Linux AArch64 ELF64 binary from raw assembly forms (compatibility/tests).
func xaBeA64EmitRawElf(forms any) any {
	return xaBeA64EmitRawElfNfs(xaBeA64NormRawForms(forms, nil))
}

// Emit the single-segment raw ELF of already-normalized (internal-mnemonic) forms.
func xaBeA64EmitRawElfNfs(nfs any) any {
	vbase := 4194304
	codeOff := 120
	cinfo := xaBeA64LayoutCodeFixpoint(nfs, codeOff, vbase)
	sz := nth(0, cinfo)
	lbls := nth(1, cinfo)
	wforms := nth(2, cinfo)
	entry := xaBeA64LookupLbl("_start", lbls, true)
	__th_1 := nil
	__th_2 := xaBeA64PushEhdr(entry, 1, __th_1)
	__th_3 := xaBeA64PushPhdr(5, 0, vbase, sz, sz, 65536, __th_2)
	__th_4 := xaBeA64EncodeLoop(wforms, codeOff, vbase, lbls, __th_3)
	__th_5 := reverse(__th_4)
	return alCons(sz, __th_5)
}

// Test support for tests/run_air_m5a_selftest.aln: compile the privileged `(air-module ...)` form that heads `forms`
// (full RA, or the fast RA after a leading `(fast-ra)` form) and emit a raw ELF of the remaining raw driver forms
// (which define `_start`) followed by the compiled code, which skips the legacy raw-form normalization (its
// `movz`/`movk` operands are already internal). Raises on a parse or compile error.
func xaBeA64EmitAirRawElf(forms any) any {
	fastP := alEqual(alHead(forms), []any{alSym("fast-ra")})
	fs := func() any { if alTruthy(fastP) { return alTail(forms) }; return forms }()
	pr := xaAirParseMod(alHead(fs))
	cr := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), fastP, true) }; return xaAirErr(alCat("parse: ", alStr(alTail(pr)))) }()
	if alTruthy(xaAirErrP(cr)) {
		panic(alCat("xa-be-a64-emit-air-raw-elf: ", alStr(alTail(cr))))
	} else {
		return xaBeA64EmitRawElfNfs(xaAppendFast(xaBeA64NormRawForms(alTail(fs), nil), xaBeA64NeonCatIrs(nth(0, alTail(cr)), nil)))
	}
}

// Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
func xaBeA64CClobbers() XaBeA64StrList {
	return []any{
		"x0",
		"x1",
		"x2",
		"x3",
		"x4",
		"x5",
		"x6",
		"x7",
		"x8",
		"x9",
		"x10",
		"x11",
		"x12",
		"x13",
		"x14",
		"x15",
		"d0",
		"d1",
		"d2",
		"d3",
		"d4",
		"d5",
		"d6",
		"d7",
		"d16",
		"d17",
		"d18",
		"d19",
		"d20",
		"d21",
		"d22",
		"d23",
		"d24",
		"d25",
		"d26",
		"d27",
		"d28",
		"d29",
	}
}

// Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
func xaBeA64RtVariadicP(rtName string) bool {
	return (alEqual(rtName, "rt_b_vec") ||
		alEqual(rtName, "rt_b_list") ||
		alEqual(rtName, "rt_b_append") ||
		alEqual(rtName, "rt_b_string_append") ||
		alEqual(rtName, "rt_b_print") ||
		alEqual(rtName, "rt_b_print_err") ||
		alEqual(rtName, "rt_b_funcall") ||
		alEqual(rtName, "rt_b_apply") ||
		alEqual(rtName, "rt_b_error") ||
		alEqual(rtName, "rt_b_add") ||
		alEqual(rtName, "rt_b_sub") ||
		alEqual(rtName, "rt_b_mul") ||
		alEqual(rtName, "rt_b_fx_sub_v") ||
		alEqual(rtName, "rt_b_xa_jit_sandbox") ||
		alEqual(rtName, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(rtName, "rt_b_xa_jit_sandbox_isolated"))
}

// Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
func xaBeA64RtNogcP(rtName string) bool {
	return (alEqual(rtName, "rt_b_fx_add") ||
		alEqual(rtName, "rt_b_fx_sub") ||
		alEqual(rtName, "rt_b_fx_mul") ||
		alEqual(rtName, "rt_b_fx_div") ||
		alEqual(rtName, "rt_b_fx_mod") ||
		alEqual(rtName, "rt_b_fx_lt") ||
		alEqual(rtName, "rt_b_fx_gt") ||
		alEqual(rtName, "rt_b_fx_le") ||
		alEqual(rtName, "rt_b_fx_ge") ||
		alEqual(rtName, "rt_b_fx_eq") ||
		alEqual(rtName, "rt_b_fxand") ||
		alEqual(rtName, "rt_b_fxor") ||
		alEqual(rtName, "rt_b_fxxor") ||
		alEqual(rtName, "rt_b_fxshl") ||
		alEqual(rtName, "rt_b_fxshr") ||
		alEqual(rtName, "rt_b_fx_sub_v") ||
		alEqual(rtName, "rt_b_null") ||
		alEqual(rtName, "rt_b_not") ||
		alEqual(rtName, "rt_b_pairp") ||
		alEqual(rtName, "rt_b_symbolp") ||
		alEqual(rtName, "rt_b_stringp") ||
		alEqual(rtName, "rt_b_numberp") ||
		alEqual(rtName, "rt_b_functionp") ||
		alEqual(rtName, "rt_b_vecp") ||
		alEqual(rtName, "rt_b_mapp") ||
		alEqual(rtName, "rt_b_pidp") ||
		alEqual(rtName, "rt_b_slicep") ||
		alEqual(rtName, "rt_b_futurep") ||
		alEqual(rtName, "rt_b_f64p") ||
		alEqual(rtName, "rt_b_f64_vecp") ||
		alEqual(rtName, "rt_b_i64_vecp") ||
		alEqual(rtName, "rt_b_f32_vecp") ||
		alEqual(rtName, "rt_b_i32_vecp") ||
		alEqual(rtName, "rt_b_u8_vecp") ||
		alEqual(rtName, "rt_b_eq") ||
		alEqual(rtName, "rt_b_equal") ||
		alEqual(rtName, "rt_equal_bool") ||
		alEqual(rtName, "rt_cmp") ||
		alEqual(rtName, "rt_cmp_i") ||
		alEqual(rtName, "rt_b_len") ||
		alEqual(rtName, "rt_b_length") ||
		alEqual(rtName, "rt_b_vec_len") ||
		alEqual(rtName, "rt_b_string_length") ||
		alEqual(rtName, "rt_b_slice_len") ||
		alEqual(rtName, "rt_b_map_len") ||
		alEqual(rtName, "rt_b_f64_vec_len") ||
		alEqual(rtName, "rt_b_i64_vec_len") ||
		alEqual(rtName, "rt_b_f32_vec_len") ||
		alEqual(rtName, "rt_b_i32_vec_len") ||
		alEqual(rtName, "rt_b_u8_vec_len") ||
		alEqual(rtName, "rt_b_char_code") ||
		alEqual(rtName, "rt_b_char_code_at") ||
		alEqual(rtName, "rt_b_string_eq_at") ||
		alEqual(rtName, "rt_b_string_find") ||
		alEqual(rtName, "rt_b_f64_lt") ||
		alEqual(rtName, "rt_b_f64_gt") ||
		alEqual(rtName, "rt_b_f64_eq") ||
		alEqual(rtName, "rt_b_i32_vec_ref") ||
		alEqual(rtName, "rt_b_u8_vec_ref") ||
		alEqual(rtName, "rt_b_u8_vec_find") ||
		alEqual(rtName, "rt_b_u8_vec_sum") ||
		alEqual(rtName, "rt_b_slice_ref") ||
		alEqual(rtName, "rt_b_slice_eq") ||
		alEqual(rtName, "rt_slice_chk") ||
		alEqual(rtName, "rt_map_get_str_range") ||
		alEqual(rtName, "rt_str_range_eq") ||
		alEqual(rtName, "rt_b_map_has") ||
		alEqual(rtName, "rt_b_map_get") ||
		alEqual(rtName, "rt_b_map_get_raw") ||
		alEqual(rtName, "rt_b_map_has_raw") ||
		alEqual(rtName, "rt_b_map_get_sym_raw") ||
		alEqual(rtName, "rt_b_map_has_sym_raw") ||
		alEqual(rtName, "rt_b_bytes_byte") ||
		alEqual(rtName, "rt_b_bytes_u32_at") ||
		alEqual(rtName, "rt_b_bytes_find_byte") ||
		alEqual(rtName, "rt_b_bytes_skip_ws") ||
		alEqual(rtName, "rt_b_unix_close") ||
		alEqual(rtName, "rt_rem_slot") ||
		alEqual(rtName, "rt_arena_enter") ||
		alEqual(rtName, "rt_arena_exit_mv") ||
		alEqual(rtName, "rt_arena_unwind_to") ||
		alEqual(rtName, "rt_arena_unwind_to_depth") ||
		alEqual(rtName, "rt_f64_unbox") ||
		alEqual(rtName, "rt_val_to_i64") ||
		alEqual(rtName, "rt_val_to_raw_i64") ||
		alEqual(rtName, "rt_b_recv_stash_take") ||
		alEqual(rtName, "rt_b_recv_stash_put") ||
		alEqual(rtName, "rt_b_recv_deadline") ||
		alEqual(rtName, "rt_b_lt") ||
		alEqual(rtName, "rt_b_gt") ||
		alEqual(rtName, "rt_b_le") ||
		alEqual(rtName, "rt_b_ge") ||
		alEqual(rtName, "rt_b_num_eq") ||
		alEqual(rtName, "rt_b_nth") ||
		alEqual(rtName, "rt_f64_both") ||
		alEqual(rtName, "rt_big_cmp_abs") ||
		alEqual(rtName, "rt_el_core") ||
		alEqual(rtName, "rt_ryu_ent_mv") ||
		alEqual(rtName, "rt_ryu_format") ||
		alEqual(rtName, "rt_sha256_blocks_shani"))
}

// Lookup table for 0- and 1-argument fixed-arity AArch64 runtime helpers (delegates >=2 to -2).
func xaBeA64RtFixedArity1(rtName any) any {
	if (alEqual(rtName, "rt_b_make_map") ||
		alEqual(rtName, "rt_b_read_line") ||
		alEqual(rtName, "rt_b_cli_args") ||
		alEqual(rtName, "rt_b_sys_argv") ||
		alEqual(rtName, "rt_b_sys_time_ns") ||
		alEqual(rtName, "rt_b_sys_getcwd") ||
		alEqual(rtName, "rt_b_self") ||
		alEqual(rtName, "rt_b_recv") ||
		alEqual(rtName, "rt_b_recv_stash_take") ||
		alEqual(rtName, "rt_arena_enter") ||
		alEqual(rtName, "rt_arena_exit_mv")) {
		return 0
	} else if (alEqual(rtName, "rt_b_car") ||
		alEqual(rtName, "rt_b_cdr") ||
		alEqual(rtName, "rt_b_cadr") ||
		alEqual(rtName, "rt_b_cddr") ||
		alEqual(rtName, "rt_b_caar") ||
		alEqual(rtName, "rt_b_cdar") ||
		alEqual(rtName, "rt_b_null") ||
		alEqual(rtName, "rt_b_not") ||
		alEqual(rtName, "rt_b_pairp") ||
		alEqual(rtName, "rt_b_symbolp") ||
		alEqual(rtName, "rt_b_stringp") ||
		alEqual(rtName, "rt_b_numberp") ||
		alEqual(rtName, "rt_b_functionp") ||
		alEqual(rtName, "rt_b_vecp") ||
		alEqual(rtName, "rt_b_mapp") ||
		alEqual(rtName, "rt_b_pidp") ||
		alEqual(rtName, "rt_b_slicep") ||
		alEqual(rtName, "rt_b_futurep") ||
		alEqual(rtName, "rt_b_f64p") ||
		alEqual(rtName, "rt_b_f64_vecp") ||
		alEqual(rtName, "rt_b_i64_vecp") ||
		alEqual(rtName, "rt_b_f32_vecp") ||
		alEqual(rtName, "rt_b_i32_vecp") ||
		alEqual(rtName, "rt_b_u8_vecp") ||
		alEqual(rtName, "rt_b_len") ||
		alEqual(rtName, "rt_b_length") ||
		alEqual(rtName, "rt_b_vec_len") ||
		alEqual(rtName, "rt_b_string_length") ||
		alEqual(rtName, "rt_b_slice_len") ||
		alEqual(rtName, "rt_b_map_len") ||
		alEqual(rtName, "rt_b_map_keys") ||
		alEqual(rtName, "rt_b_map_from_pairs") ||
		alEqual(rtName, "rt_b_reverse") ||
		alEqual(rtName, "rt_b_str") ||
		alEqual(rtName, "rt_b_sym") ||
		alEqual(rtName, "rt_b_int") ||
		alEqual(rtName, "rt_b_char_code") ||
		alEqual(rtName, "rt_b_string_downcase") ||
		alEqual(rtName, "rt_b_string_to_symbol") ||
		alEqual(rtName, "rt_b_symbol_to_string") ||
		alEqual(rtName, "rt_b_string_to_number") ||
		alEqual(rtName, "rt_b_number_to_string") ||
		alEqual(rtName, "rt_b_f64") ||
		alEqual(rtName, "rt_b_f64_to_int") ||
		alEqual(rtName, "rt_b_f64_to_str") ||
		alEqual(rtName, "rt_f64_to_str_raw") ||
		alEqual(rtName, "rt_b_f64_sqrt") ||
		alEqual(rtName, "rt_b_format_sexp") ||
		alEqual(rtName, "rt_b_format_program") ||
		alEqual(rtName, "rt_b_parse_lisp") ||
		alEqual(rtName, "rt_b_sha256") ||
		alEqual(rtName, "rt_b_read_file") ||
		alEqual(rtName, "rt_b_mmap_file") ||
		alEqual(rtName, "rt_b_write_stdout") ||
		alEqual(rtName, "rt_b_sys_stat") ||
		alEqual(rtName, "rt_b_sys_lstat") ||
		alEqual(rtName, "rt_b_sys_readlink") ||
		alEqual(rtName, "rt_b_sys_mkdir") ||
		alEqual(rtName, "rt_b_sys_unlink") ||
		alEqual(rtName, "rt_b_sys_readdir") ||
		alEqual(rtName, "rt_b_xa_try") ||
		alEqual(rtName, "rt_b_force") ||
		alEqual(rtName, "rt_b_future") ||
		alEqual(rtName, "rt_b_par_run") ||
		alEqual(rtName, "rt_b_monitor") ||
		alEqual(rtName, "rt_b_recv_timeout") ||
		alEqual(rtName, "rt_b_recv_deadline") ||
		alEqual(rtName, "rt_b_recv_mbox_raw") ||
		alEqual(rtName, "rt_b_recv_stash_put") ||
		alEqual(rtName, "rt_b_unix_listen") ||
		alEqual(rtName, "rt_b_unix_accept") ||
		alEqual(rtName, "rt_b_unix_connect") ||
		alEqual(rtName, "rt_b_unix_read_line") ||
		alEqual(rtName, "rt_b_unix_close") ||
		alEqual(rtName, "rt_b_proc_spawn") ||
		alEqual(rtName, "rt_b_proc_read_line") ||
		alEqual(rtName, "rt_b_proc_wait") ||
		alEqual(rtName, "rt_b_bytes_byte") ||
		alEqual(rtName, "rt_b_bytes_u32") ||
		alEqual(rtName, "rt_b_bytes_u64") ||
		alEqual(rtName, "rt_b_bytes_concat") ||
		alEqual(rtName, "rt_b_slice_to_string") ||
		alEqual(rtName, "rt_b_slice_to_symbol") ||
		alEqual(rtName, "rt_b_f64_vec_from_list") ||
		alEqual(rtName, "rt_b_f64_vec_len") ||
		alEqual(rtName, "rt_b_f64_vec_sum") ||
		alEqual(rtName, "rt_b_i64_vec_from_list") ||
		alEqual(rtName, "rt_b_i64_vec_len") ||
		alEqual(rtName, "rt_b_i64_vec_sum") ||
		alEqual(rtName, "rt_b_f32_vec_from_list") ||
		alEqual(rtName, "rt_b_f32_vec_len") ||
		alEqual(rtName, "rt_b_f32_vec_sum") ||
		alEqual(rtName, "rt_b_i32_vec_from_list") ||
		alEqual(rtName, "rt_b_i32_vec_len") ||
		alEqual(rtName, "rt_b_i32_vec_sum") ||
		alEqual(rtName, "rt_b_u8_vec_from_list") ||
		alEqual(rtName, "rt_b_u8_vec_len") ||
		alEqual(rtName, "rt_b_u8_vec_sum") ||
		alEqual(rtName, "rt_alloc") ||
		alEqual(rtName, "rt_neg") ||
		alEqual(rtName, "rt_arena_exit") ||
		alEqual(rtName, "rt_f64_unbox") ||
		alEqual(rtName, "rt_f64_box") ||
		alEqual(rtName, "rt_f64_box_slow") ||
		alEqual(rtName, "rt_val_to_i64") ||
		alEqual(rtName, "rt_val_to_raw_i64") ||
		alEqual(rtName, "rt_i64_to_val") ||
		alEqual(rtName, "rt_u64_to_val") ||
		alEqual(rtName, "rt_fbip_reverse") ||
		alEqual(rtName, "rt_sb_longjmp") ||
		alEqual(rtName, "rt_unwind_return")) {
		return 1
	} else {
		return xaBeA64RtFixedArity2(rtName)
	}
}

// Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity AArch64 runtime helpers, or -1 if unknown.
func xaBeA64RtFixedArity2(rtName any) any {
	if (alEqual(rtName, "rt_b_cons") ||
		alEqual(rtName, "rt_b_eq") ||
		alEqual(rtName, "rt_b_equal") ||
		alEqual(rtName, "rt_b_at") ||
		alEqual(rtName, "rt_b_nth") ||
		alEqual(rtName, "rt_b_elt") ||
		alEqual(rtName, "rt_b_assoc") ||
		alEqual(rtName, "rt_b_member") ||
		alEqual(rtName, "rt_b_vec_ref") ||
		alEqual(rtName, "rt_b_map_get") ||
		alEqual(rtName, "rt_b_map_has") ||
		alEqual(rtName, "rt_b_map_del") ||
		alEqual(rtName, "rt_b_map_get_raw") ||
		alEqual(rtName, "rt_b_map_has_raw") ||
		alEqual(rtName, "rt_b_map_get_sym_raw") ||
		alEqual(rtName, "rt_b_map_has_sym_raw") ||
		alEqual(rtName, "rt_b_map_merge") ||
		alEqual(rtName, "rt_b_char_code_at") ||
		alEqual(rtName, "rt_b_string_ref") ||
		alEqual(rtName, "rt_b_string_join") ||
		alEqual(rtName, "rt_b_write_file") ||
		alEqual(rtName, "rt_b_append_file") ||
		alEqual(rtName, "rt_b_write_elf_raw") ||
		alEqual(rtName, "rt_b_make_pid") ||
		alEqual(rtName, "rt_b_spawn") ||
		alEqual(rtName, "rt_b_send") ||
		alEqual(rtName, "rt_b_node_listen") ||
		alEqual(rtName, "rt_b_pmap") ||
		alEqual(rtName, "rt_b_pmap_vec") ||
		alEqual(rtName, "rt_b_sys_rename") ||
		alEqual(rtName, "rt_b_sys_exec") ||
		alEqual(rtName, "rt_b_proc_write") ||
		alEqual(rtName, "rt_b_unix_write") ||
		alEqual(rtName, "rt_b_slice_ref") ||
		alEqual(rtName, "rt_b_slice_eq") ||
		alEqual(rtName, "rt_b_hmac_sha256") ||
		alEqual(rtName, "rt_b_bytes_u32_at") ||
		alEqual(rtName, "rt_b_bytes_u64_at") ||
		alEqual(rtName, "rt_b_bytes_i64_at") ||
		alEqual(rtName, "rt_b_bytes_skip_ws") ||
		alEqual(rtName, "rt_b_bytes_scan_atom") ||
		alEqual(rtName, "rt_b_fx_add") ||
		alEqual(rtName, "rt_b_fx_sub") ||
		alEqual(rtName, "rt_b_fx_mul") ||
		alEqual(rtName, "rt_b_fx_div") ||
		alEqual(rtName, "rt_b_fx_mod") ||
		alEqual(rtName, "rt_b_fx_lt") ||
		alEqual(rtName, "rt_b_fx_gt") ||
		alEqual(rtName, "rt_b_fx_le") ||
		alEqual(rtName, "rt_b_fx_ge") ||
		alEqual(rtName, "rt_b_fx_eq") ||
		alEqual(rtName, "rt_b_fxand") ||
		alEqual(rtName, "rt_b_fxor") ||
		alEqual(rtName, "rt_b_fxxor") ||
		alEqual(rtName, "rt_b_fxshl") ||
		alEqual(rtName, "rt_b_fxshr") ||
		alEqual(rtName, "rt_b_lt") ||
		alEqual(rtName, "rt_b_gt") ||
		alEqual(rtName, "rt_b_le") ||
		alEqual(rtName, "rt_b_ge") ||
		alEqual(rtName, "rt_b_num_eq") ||
		alEqual(rtName, "rt_b_f64_add") ||
		alEqual(rtName, "rt_b_f64_sub") ||
		alEqual(rtName, "rt_b_f64_mul") ||
		alEqual(rtName, "rt_b_f64_div") ||
		alEqual(rtName, "rt_b_f64_lt") ||
		alEqual(rtName, "rt_b_f64_gt") ||
		alEqual(rtName, "rt_b_f64_eq") ||
		alEqual(rtName, "rt_b_f64_vec_ref") ||
		alEqual(rtName, "rt_b_f64_vec_dot") ||
		alEqual(rtName, "rt_b_f64_vec_add") ||
		alEqual(rtName, "rt_b_f64_vec_mul") ||
		alEqual(rtName, "rt_b_f64_vec_scale") ||
		alEqual(rtName, "rt_b_i64_vec_make") ||
		alEqual(rtName, "rt_b_i64_vec_ref") ||
		alEqual(rtName, "rt_b_f32_vec_make") ||
		alEqual(rtName, "rt_b_f32_vec_ref") ||
		alEqual(rtName, "rt_b_f32_vec_dot") ||
		alEqual(rtName, "rt_b_f32_vec_add") ||
		alEqual(rtName, "rt_b_f32_vec_scale") ||
		alEqual(rtName, "rt_b_i32_vec_make") ||
		alEqual(rtName, "rt_b_i32_vec_ref") ||
		alEqual(rtName, "rt_b_i32_vec_add") ||
		alEqual(rtName, "rt_b_i32_vec_dot") ||
		alEqual(rtName, "rt_b_u8_vec_make") ||
		alEqual(rtName, "rt_b_u8_vec_ref") ||
		alEqual(rtName, "rt_vref_f64s") ||
		alEqual(rtName, "rt_vref_i64s") ||
		alEqual(rtName, "rt_cstr_to_num") ||
		alEqual(rtName, "rt_call_clo_vec") ||
		alEqual(rtName, "rt_add2") ||
		alEqual(rtName, "rt_sub2") ||
		alEqual(rtName, "rt_mul2") ||
		alEqual(rtName, "rt_div2") ||
		alEqual(rtName, "rt_mod2") ||
		alEqual(rtName, "rt_cmp") ||
		alEqual(rtName, "rt_cmp_i") ||
		alEqual(rtName, "rt_equal_bool") ||
		alEqual(rtName, "rt_str_append2") ||
		alEqual(rtName, "rt_rem_slot") ||
		alEqual(rtName, "rt_arena_unwind_to") ||
		alEqual(rtName, "rt_arena_unwind_to_depth")) {
		return 2
	} else if (alEqual(rtName, "rt_b_vec_set") ||
		alEqual(rtName, "rt_b_map_put") ||
		alEqual(rtName, "rt_b_put") ||
		alEqual(rtName, "rt_b_substring") ||
		alEqual(rtName, "rt_b_string_eq_at") ||
		alEqual(rtName, "rt_b_string_find") ||
		alEqual(rtName, "rt_b_slice") ||
		alEqual(rtName, "rt_b_node_connect") ||
		alEqual(rtName, "rt_b_xa_jit_call") ||
		alEqual(rtName, "rt_b_bytes_patch_u32") ||
		alEqual(rtName, "rt_b_bytes_write_file") ||
		alEqual(rtName, "rt_b_bytes_find_byte") ||
		alEqual(rtName, "rt_b_unix_read_line_bounded") ||
		alEqual(rtName, "rt_b_unix_write_bounded") ||
		alEqual(rtName, "rt_b_f64_vec_axpy") ||
		alEqual(rtName, "rt_b_f64_vec_set") ||
		alEqual(rtName, "rt_b_i64_vec_set") ||
		alEqual(rtName, "rt_b_f32_vec_set") ||
		alEqual(rtName, "rt_b_i32_vec_set") ||
		alEqual(rtName, "rt_b_u8_vec_set") ||
		alEqual(rtName, "rt_b_u8_vec_find") ||
		alEqual(rtName, "rt_call_clo") ||
		alEqual(rtName, "rt_fbip_vec_set") ||
		alEqual(rtName, "rt_fbip_map_put") ||
		alEqual(rtName, "rt_slice_chk") ||
		alEqual(rtName, "rt_str_range_to_str") ||
		alEqual(rtName, "rt_str_range_to_sym") ||
		alEqual(rtName, "rt_ryu_format") ||
		alEqual(rtName, "rt_sha256_blocks_shani")) {
		return 3
	} else if (alEqual(rtName, "rt_b_pfold") ||
		alEqual(rtName, "rt_alloc_clo") ||
		alEqual(rtName, "rt_map_get_str_range") ||
		alEqual(rtName, "rt_str_range_eq") ||
		alEqual(rtName, "rt_clone_thread")) {
		return 4
	} else if alEqual(rtName, "rt_jit_invoke_tramp") {
		return 7
	} else {
		return -1
	}
}

// Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
func xaBeA64RtAbi(rtName any) any {
	varP := xaBeA64RtVariadicP(rtName)
	arity := func() any { if alTruthy(varP) { return -1 }; return xaBeA64RtFixedArity1(rtName) }()
	gcP := (!alTruthy(xaBeA64RtNogcP(rtName)))
	clobs := xaBeA64CClobbers()
	kind := func() any { if alTruthy(varP) { return alSym("variadic") }; return alSym("fixed") }()
	return []any{rtName, arity, varP, gcP, clobs, kind}
}

// Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
func xaBeA64GprId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if (n == 2) {
			c0 := alAt(rname, 0)
			c1 := alAt(rname, 1)
			if ((c0 == 120) && (c1 >= 48) && (c1 <= 57)) {
				return alWrap((c1 - 48))
			} else if ((c0 == 115) && (c1 == 112)) {
				return 31
			} else {
				return -1
			}
		} else if ((n == 3) && (alAt(rname, 0) == 120)) {
			c1 := alAt(rname, 1)
			c2 := alAt(rname, 2)
			if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((10 + alWrap((c2 - 48))))
			} else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((20 + alWrap((c2 - 48))))
			} else if ((c1 == 51) && (c2 == 48)) {
				return 30
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
func xaBeA64FprId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if ((n == 2) && (alAt(rname, 0) == 100)) {
			c1 := alAt(rname, 1)
			if ((c1 >= 48) && (c1 <= 57)) {
				return alWrap((c1 - 48))
			} else {
				return -1
			}
		} else if ((n == 3) && (alAt(rname, 0) == 100)) {
			c1 := alAt(rname, 1)
			c2 := alAt(rname, 2)
			if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((10 + alWrap((c2 - 48))))
			} else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((20 + alWrap((c2 - 48))))
			} else if ((c1 == 51) && ((c2 == 48) || (c2 == 49))) {
				return alWrap((30 + alWrap((c2 - 48))))
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Frame descriptor (26-element vector, indices 0..25):
// (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
//      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
//      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
//      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map)
// Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
func xaBeA64FrCountedP(fr any) any {
	return alAt(fr, 1)
}

// Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
func xaBeA64FrFramelessP(fr any) any {
	return alAt(fr, 2)
}

// Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
func xaBeA64FrNGcRa(fr any) any {
	return alAt(fr, 3)
}

// Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
func xaBeA64FrMaxStage(fr any) any {
	return alAt(fr, 4)
}

// Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
func xaBeA64FrNTot(fr any) any {
	return alAt(fr, 5)
}

// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
func xaBeA64FrStageStart(fr any) any {
	return alAt(fr, 6)
}

// Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
func xaBeA64FrSavedRoots(fr any) any {
	return alAt(fr, 7)
}

// Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
func xaBeA64FrSavedRawOffs(fr any) any {
	return alAt(fr, 8)
}

// Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
func xaBeA64FrSavedRawsave(fr any) any {
	return alAt(fr, 9)
}

// Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
func xaBeA64FrSavedFpsave(fr any) any {
	return alAt(fr, 10)
}

// Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
func xaBeA64FrRawMap(fr any) any {
	return alAt(fr, 11)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
func xaBeA64FrTmp0(fr any) any {
	return alAt(fr, 12)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
func xaBeA64FrTmp1(fr any) any {
	return alAt(fr, 13)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
func xaBeA64FrTmp2(fr any) any {
	return alAt(fr, 14)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
func xaBeA64FrTmp3(fr any) any {
	return alAt(fr, 15)
}

// Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
func xaBeA64FrTotBelow(fr any) any {
	return alAt(fr, 16)
}

// Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
func xaBeA64FrVrepM(fr any) any {
	return alAt(fr, 17)
}

// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
func xaBeA64FrHasSimd(fr any) any {
	return alAt(fr, 18)
}

// Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
func xaBeA64FrLiveM(fr any) any {
	return alAt(fr, 19)
}

// Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
func xaBeA64FrProfFid(fr any) any {
	return alAt(fr, 20)
}

// Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
func xaBeA64FrProfOff(fr any) any {
	return alAt(fr, 21)
}

// Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
func xaBeA64FrAllocaBase(fr any) any {
	return alAt(fr, 22)
}

// Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
func xaBeA64FrAllocaMap(fr any) any {
	return alAt(fr, 23)
}

// Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot.
func xaBeA64FrPosAfterProf(fr any) any {
	return alAt(fr, 24)
}

// Frame accessor: pre-resolved `vname -> xloc` operand map built once per function.
func xaBeA64FrXlocMap(fr any) any {
	return alAt(fr, 25)
}

// Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
func xaBeA64AttrFlagP(attrs any, key any) any {
	h := xaAirVGetAttr(attrs, key)
	if (h == nil) {
		return xaAirVHasAttrP(attrs, key)
	} else {
		return (!(alTail(h) == nil))
	}
}

// Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
func xaBeA64SwitchJtblScan(arms any, mn any, mx any, n any) any {
	if (arms == nil) {
		return []any{n, mn, mx}
	} else {
		key := xaAirVOpArg1(alHead(arms))
		if ((!numberp(key)) || f64p(key) || (!alTruthy(xaBeA64FixnumFits(key)))) {
			return nil
		} else {
			nmn := func() any { if ((mn == nil) || (key < mn)) { return key }; return mn }()
			nmx := func() any { if ((mx == nil) || (key > mx)) { return key }; return mx }()
			return xaBeA64SwitchJtblScan(alTail(arms), nmn, nmx, alWrap((n + 1)))
		}
	}
}

// Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
// and return its jump-table metadata.
func xaBeA64SwitchJtblInfo(args any, valtbl any) any {
	if (!pairp(args)) {
		return nil
	} else {
		opScrut := alHead(args)
		sty := xaAirVOpType(opScrut, valtbl)
		scrutValP := xaAirVTypeIsP(sty, "val")
		revRest := reverse(alTail(args))
		defBref := alHead(revRest)
		arms := reverse(alTail(revRest))
		sc := xaBeA64SwitchJtblScan(arms, nil, nil, 0)
		if (sc == nil) {
			return nil
		} else {
			n := nth(0, sc)
			mn := nth(1, sc)
			mx := nth(2, sc)
			span := ((mx - mn) + 1)
			if ((n >= 4) && (span > 0) && (span <= 256) && (span <= (alWrap((2 * n)) + 8))) {
				return []any{opScrut, scrutValP, mn, span, arms, defBref}
			} else {
				return nil
			}
		}
	}
}

// Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
func xaBeA64ScanRawSlots(vregs any, i any, n any, locMap any, simdM any, maxIdx any) any {
	if (i >= n) {
		return alCons(simdM, maxIdx)
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		rep := xaAirRaVregRep(vr)
		loc := alGet(locMap, vid)
		if ((!(loc == nil)) && alTruthy(xaAirRaRawSlotP(loc))) {
			sidx := nth(1, loc)
			nmax := func() any { if (sidx > maxIdx) { return sidx }; return maxIdx }()
			nsm := func() any { if alEqual(rep, "simd") { return alPut(simdM, sidx, true) }; return simdM }()
			return xaBeA64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, nsm, nmax)
		} else {
			return xaBeA64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, simdM, maxIdx)
		}
	}
}

// Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
func xaBeA64VregsHasSimdP(vregs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(xaAirRaVregRep(alVecRef(vregs, i)), "simd") {
		return true
	} else {
		return xaBeA64VregsHasSimdP(vregs, alWrap((i + 1)), n)
	}
}

// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
func xaBeA64SplitRawSlots(i int64, maxIdx int64, simdM any, s16Acc XaBeA64I64List, s8Acc XaBeA64I64List) struct{ Head XaBeA64I64List; Tail XaBeA64I64List } {
	if (i > maxIdx) {
		return alCons(reverse(s16Acc), reverse(s8Acc))
	} else if alHas(simdM, i) {
		return xaBeA64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, alCons(i, s16Acc), s8Acc)
	} else {
		return xaBeA64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, s16Acc, alCons(i, s8Acc))
	}
}

// Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
func xaBeA64Map16bSlots(slots XaBeA64I64List, basePos int64, m XaBeA64SlotMap) XaBeA64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 16))
		return xaBeA64Map16bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Assign 8-byte negative `x29` offsets to scalar raw spill slots.
func xaBeA64Map8bSlots(slots XaBeA64I64List, basePos int64, m XaBeA64SlotMap) XaBeA64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 8))
		return xaBeA64Map8bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
func xaBeA64ExtractRootRegs(savedRoots any, acc XaBeA64StrList) XaBeA64StrList {
	if (savedRoots == nil) {
		return reverse(acc)
	} else {
		it := alHead(savedRoots)
		r := func() any { if pairp(it) { return alTail(it) }; return it }()
		return xaBeA64ExtractRootRegs(alTail(savedRoots), alCons(r, acc))
	}
}

// Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
func xaBeA64MapSavedRegs(regs XaBeA64StrList, basePos int64, acc XaBeA64RegOffList) XaBeA64RegOffList {
	if (regs == nil) {
		return reverse(acc)
	} else {
		npos := alWrap((basePos + 8))
		return xaBeA64MapSavedRegs(alTail(regs), npos, alCons(alCons(alHead(regs), alWrap((0 - npos))), acc))
	}
}

// Count GPR versus FP/SIMD function parameters.
func xaBeA64CountParamsKinds(params any, gcnt int64, fcnt int64) XaBeA64I64Pair {
	if (params == nil) {
		return alCons(gcnt, fcnt)
	} else {
		pty := xaAirVParamType(alHead(params))
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (pty == nil) { return "val" }; return pty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeA64CountParamsKinds(alTail(params), gcnt, alWrap((fcnt + 1)))
		} else {
			return xaBeA64CountParamsKinds(alTail(params), alWrap((gcnt + 1)), fcnt)
		}
	}
}

// Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
func xaBeA64CountArgsKinds(args any, gcnt int64, fcnt int64, valtbl any) XaBeA64I64Pair {
	if (args == nil) {
		return alCons(gcnt, fcnt)
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeA64CountArgsKinds(alTail(args), gcnt, alWrap((fcnt + 1)), valtbl)
		} else {
			return xaBeA64CountArgsKinds(alTail(args), alWrap((gcnt + 1)), fcnt, valtbl)
		}
	}
}

// Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
func xaBeA64FnHasAnyCallP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		term := xaAirBlkTerm(blk)
		tmOp := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if (alTruthy(xaBeA64InstsHaveCallP(insts, 0, ni)) ||
			alEqual(tmOp, "tailcall.clo") ||
			alEqual(tmOp, "tailcall.rt") ||
			alEqual(tmOp, "h.catch-ret") ||
			(alEqual(tmOp, "trap") &&
				pairp(xaAirTermArgs(term)) &&
				alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(term)))), "user"))) {
			return true
		} else {
			return xaBeA64FnHasAnyCallP(blks, alWrap((i + 1)), n)
		}
	}
}

// Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
func xaBeA64InstsHaveCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		if (alEqual(op, "call") ||
			alEqual(op, "call.u") ||
			alEqual(op, "call.clo") ||
			alEqual(op, "call.rt") ||
			alEqual(op, "h.mv.call") ||
			alEqual(op, "l.alloc") ||
			alEqual(op, "l.alloc.fill") ||
			alEqual(op, "l.store.wb") ||
			alEqual(op, "h.arena.enter") ||
			alEqual(op, "h.arena.exit") ||
			alEqual(op, "h.catch.enter") ||
			alEqual(op, "l.memset") ||
			(alEqual(op, "h.clo.new") && (xaListLen(args) > 1))) {
			return true
		} else {
			return xaBeA64InstsHaveCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Compute peak GC-rooted staging slots required by one instruction across a safepoint.
func xaBeA64InstStageNeed(ins any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
	} else if alEqual(op, "call.rt") {
		rtName := xaAirVCalleeName(args)
		if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) {
			return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
		} else {
			return 0
		}
	} else if alEqual(op, "h.arena.exit") {
		if (xaListLen(dsts) > 1) {
			return xaListLen(args)
		} else {
			return 0
		}
	} else if (alEqual(op, "h.clo.new") && (xaListLen(args) > 1)) {
		return xaListLen(args)
	} else if alEqual(op, "l.alloc.fill") {
		return 1
	} else {
		return 0
	}
}

// Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
func xaBeA64TermStageNeed(term any) any {
	if (term == nil) {
		return 0
	} else {
		op := alStr(xaAirTermOp(term))
		args := xaAirTermArgs(term)
		if alEqual(op, "tailcall.clo") {
			return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
		} else if alEqual(op, "tailcall.rt") {
			rtName := xaAirVCalleeName(args)
			if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) {
				return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else if alEqual(op, "trap") {
			if (pairp(args) && alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")) {
				return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Compute the maximum staging slot requirement across a block's instructions.
func xaBeA64BlkMaxStage(insts any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		need := xaBeA64InstStageNeed(xaAirVInstAt(insts, i))
		return xaBeA64BlkMaxStage(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need))
	}
}

// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
func xaBeA64FnMaxStage(blks any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeA64BlkMaxStage(insts, 0, xaAirVNinsts(insts), mx)
		m2 := xaBeA64TermStageNeed(xaAirBlkTerm(blk))
		return xaBeA64FnMaxStage(blks, alWrap((i + 1)), n, xaBeA64Max2(m1, m2))
	}
}

// Check whether a resolved parallel-copy move list references frame-relative scratch slots.
func xaBeA64MovsNeedTmpP(movs any) any {
	if (movs == nil) {
		return nil
	} else if alTruthy(func() any {
		d := nth(1, alHead(movs))
		s := nth(2, alHead(movs))
		return ((pairp(d) &&
				(alEq(alHead(d), alSym("scratch-slot")) ||
					alEq(alHead(d), alSym("fp-tmp")) ||
					alEq(alHead(d), alSym("fp-tmp2")) ||
					alEq(alHead(d), alSym("simd-tmp")) ||
					alEq(alHead(d), alSym("simd-tmp2")))) ||
			(pairp(s) &&
				(alEq(alHead(s), alSym("scratch-slot")) ||
					alEq(alHead(s), alSym("fp-tmp")) ||
					alEq(alHead(s), alSym("fp-tmp2")) ||
					alEq(alHead(s), alSym("simd-tmp")) ||
					alEq(alHead(s), alSym("simd-tmp2")))))
	}()) {
		return true
	} else {
		return xaBeA64MovsNeedTmpP(alTail(movs))
	}
}

// Check whether any RA parallel copy in the function requires frame scratch slots.
func xaBeA64ParcopiesNeedTmpP(pcs any) any {
	if (pcs == nil) {
		return nil
	} else if alTruthy(xaBeA64MovsNeedTmpP(nth(2, alHead(pcs)))) {
		return true
	} else {
		return xaBeA64ParcopiesNeedTmpP(alTail(pcs))
	}
}

// Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
func xaBeA64TermMayUseTmpP(tm any, valtbl any) any {
	if (tm == nil) {
		return nil
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		return alOr(
			alAnd(
				(alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return func() any {
								kc := xaBeA64CountArgsKinds(alTail(args), 0, 0, valtbl)
								return ((alHead(kc) > 8) || (alTail(kc) >= 2))
							}()
						},
					)
				},
			),
			func() any {
				return ((alEqual(op, "switch") &&
						pairp(args) &&
						((!(alEq(xaAirVOpTag(alHead(args)), alSym("var")))) ||
							(!(xaBeA64SwitchJtblInfo(args, valtbl) == nil)))) ||
					(alEqual(op, "ret") && (xaListLen(args) > 1)))
			},
		)
	}
}

// Check whether any block terminator in a function may require frame scratch slots.
func xaBeA64FnUsesTmpP(blks any, i any, n any, valtbl any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		if alTruthy(xaBeA64TermMayUseTmpP(xaAirBlkTerm(blk), valtbl)) {
			return true
		} else {
			return xaBeA64FnUsesTmpP(blks, alWrap((i + 1)), n, valtbl)
		}
	}
}

// Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
func xaBeA64LiveVidsMap(ivs any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		s := xaAirRaIvStart(iv)
		return xaBeA64LiveVidsMap(
			alTail(ivs),
			func() any { if (s >= 0) { return alPut(m, xaAirRaIvVid(iv), true) }; return m }(),
		)
	}
}

// Single-pass scan for (cons max-stage has-call) over all A64 blocks/instructions
func xaBeA64ScanBlkFrame(insts any, i any, n any, mx any, hc any) any {
	if (i >= n) {
		return alCons(mx, hc)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		c0 := func() any { if (alLen(op) > 0) { return alAt(op, 0) }; return 0 }()
		if (c0 == 99) {
			need := func() any {
				if alEqual(op, "call.clo") {
					return xaBeA64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				} else if alEqual(op, "call.rt") {
					args := xaAirInstArgs(ins)
					rtName := xaAirVCalleeName(args)
					if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) {
						return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
					} else {
						return 0
					}
				} else {
					return 0
				}
			}()
			return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true)
		} else if (c0 == 104) {
			if alEqual(op, "h.mv.call") {
				need := xaBeA64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true)
			} else if alEqual(op, "h.arena.exit") {
				need := func() any { if (xaListLen(xaAirInstDsts(ins)) > 1) { return xaListLen(xaAirInstArgs(ins)) }; return 0 }()
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true)
			} else if alEqual(op, "h.clo.new") {
				na := xaListLen(xaAirInstArgs(ins))
				if (na > 1) {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, na), true)
				} else {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc)
				}
			} else if (alEqual(op, "h.arena.enter") || alEqual(op, "h.catch.enter")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true)
			} else {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc)
			}
		} else if (c0 == 108) {
			c2 := func() any { if (alLen(op) > 2) { return alAt(op, 2) }; return 0 }()
			if (c2 == 97) {
				if alEqual(op, "l.alloc.fill") {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, 1), true)
				} else if alEqual(op, "l.alloc") {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true)
				} else {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc)
				}
			} else if ((c2 == 115) && alEqual(op, "l.store.wb")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true)
			} else if ((c2 == 109) && alEqual(op, "l.memset")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true)
			} else {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc)
			}
		} else {
			return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc)
		}
	}
}

// Scan all blocks and terminators to find max call-staging need and whether the function requires a call frame.
func xaBeA64ScanFnFrame(blks any, i any, n any, mx any, hc any) any {
	if (i >= n) {
		return alCons(mx, hc)
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		r1 := xaBeA64ScanBlkFrame(insts, 0, xaAirVNinsts(insts), mx, hc)
		mx1 := alHead(r1)
		hc1 := alTail(r1)
		term := xaAirBlkTerm(blk)
		if (term == nil) {
			return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, hc1)
		} else {
			tmOp := alStr(xaAirTermOp(term))
			c0 := func() any { if (alLen(tmOp) > 0) { return alAt(tmOp, 0) }; return 0 }()
			if (c0 == 116) {
				targs := xaAirTermArgs(term)
				tneed := xaBeA64TermStageNeed(term)
				thc := alOr(
					hc1,
					func() any {
						return (alEqual(tmOp, "tailcall.clo") ||
							alEqual(tmOp, "tailcall.rt") ||
							(alEqual(tmOp, "trap") && pairp(targs) && alEqual(alStr(xaAirVOpArg1(alHead(targs))), "user")))
					},
				)
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, xaBeA64Max2(mx1, tneed), thc)
			} else if ((c0 == 104) && alEqual(tmOp, "h.catch-ret")) {
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, true)
			} else {
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, hc1)
			}
		}
	}
}

// Pre-resolve every allocated vreg's concrete AArch64 operand into a single `vname -> xloc` map once per function.
func xaBeA64BuildXlocMap(vregs any, i any, n any, locMap any, rmap1 any, tmp0 any, tmp1 any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		loc := alGet(locMap, vid)
		if (loc == nil) {
			return xaBeA64BuildXlocMap(vregs, alWrap((i + 1)), n, locMap, rmap1, tmp0, tmp1, acc)
		} else {
			vname := xaAirRaVregName(vr)
			xloc := func() any {
				if stringp(loc) {
					gid := xaBeA64GprId(loc)
					if (gid >= 0) {
						return alCons(alSym("gpr"), gid)
					} else {
						fid := xaBeA64FprId(loc)
						if (fid >= 0) {
							return alCons(alSym("fpr"), fid)
						} else {
							return nil
						}
					}
				} else if pairp(loc) {
					tag := alHead(loc)
					if alEq(tag, alSym("gc-slot")) {
						return alCons(alSym("mem"), alWrap((-16 - alWrap((8 * nth(1, loc))))))
					} else if alEq(tag, alSym("raw-slot")) {
						off := alGet(rmap1, nth(1, loc))
						if (off == nil) {
							return nil
						} else {
							return alCons(func() any { if alEqual(xaAirRaVregRep(vr), "simd") { return alSym("mem-simd") }; return alSym("mem") }(), off)
						}
					} else if alEq(tag, alSym("simd-slot")) {
						off := alGet(rmap1, nth(1, loc))
						if (off == nil) {
							return nil
						} else {
							return alCons(alSym("mem-simd"), off)
						}
					} else if alEq(tag, alSym("scratch-slot")) {
						return alCons(alSym("mem"), tmp0)
					} else if alEq(tag, alSym("fp-tmp")) {
						return alCons(alSym("mem-16tmp"), tmp0)
					} else if alEq(tag, alSym("fp-tmp2")) {
						return alCons(alSym("mem-16tmp"), tmp1)
					} else if alEq(tag, alSym("simd-tmp")) {
						return alCons(alSym("mem-simd"), tmp0)
					} else if alEq(tag, alSym("simd-tmp2")) {
						return alCons(alSym("mem-simd"), tmp1)
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			nacc := func() any { if (xloc == nil) { return acc }; return alPut(acc, vname, xloc) }()
			return xaBeA64BuildXlocMap(vregs, alWrap((i + 1)), n, locMap, rmap1, tmp0, tmp1, nacc)
		}
	}
}

// Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
// roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
func xaBeA64BuildFrameOpts(airFn any, mfn any, raRes any, vrepM any, forceFrameP any) any {
	blks := xaAirFnBlocks(airFn)
	nb := xaAirVNblks(blks)
	vregs := xaAirRaMfnVregs(mfn)
	nv := alLen(vregs)
	locMap := xaAirRaResLocMap(raRes)
	raCounted := xaAirRaResCountedP(raRes)
	raNgc := xaAirRaResNGcSlots(raRes)
	fscan := xaBeA64ScanFnFrame(blks, 0, nb, 0, nil)
	maxStage := alHead(fscan)
	hasCall := alTail(fscan)
	hasSimd := xaBeA64VregsHasSimdP(vregs, 0, nv)
	liveM := xaBeA64LiveVidsMap(xaAirRaIvinfoIvs(xaAirRaResIvinfo(raRes)), map[any]any{})
	savedRoots := xaBeA64ExtractRootRegs(xaAirRaResSavedRoots(raRes), nil)
	savedRawsave := xaAirRaResSavedRawsave(raRes)
	savedFpsave := xaAirRaResSavedFpsave(raRes)
	kRoots := xaListLen(savedRoots)
	effCounted := alOr(raCounted, func() any { return (maxStage > 0) })
	effNgcRa := func() any { if alTruthy(effCounted) { return func() any { if alTruthy(raCounted) { return raNgc }; return kRoots }() }; return 0 }()
	nTot0 := func() any { if alTruthy(effCounted) { return alWrap((effNgcRa + maxStage)) }; return 0 }()
	nTot := func() any { if (alTruthy(effCounted) && (alMod(alWrap((1 + nTot0)), 2) == 1)) { return alWrap((nTot0 + 1)) }; return nTot0 }()
	stageStart := effNgcRa
	rscan := xaBeA64ScanRawSlots(vregs, 0, nv, locMap, map[any]any{}, -1)
	simdM := alHead(rscan)
	maxRawIdx := xaBeA64PlanMaxRaw(xaAirRaResSavePlan(raRes), alTail(rscan))
	hasRaw := (maxRawIdx >= 0)
	profH := xaAirVGetAttr(xaAirFnAttrs(airFn), "prof-fid")
	profFid := func() any { if ((!(profH == nil)) && numberp(alTail(profH))) { return alTail(profH) }; return nil }()
	allocaScan := xaAirRaScanAllocas(airFn)
	totalAllocaBytes := alHead(allocaScan)
	allocaOffsMap := alTail(allocaScan)
	hasAlloca := (totalAllocaBytes > 0)
	canFramelessBase := ((!alTruthy(forceFrameP)) &&
		(!alTruthy(effCounted)) &&
		(!alTruthy(hasCall)) &&
		(!alTruthy(hasSimd)) &&
		(savedRoots == nil) &&
		(savedRawsave == nil) &&
		(savedFpsave == nil) &&
		(!alTruthy(hasRaw)) &&
		(profFid == nil) &&
		(!alTruthy(hasAlloca)))
	framelessP := alAnd(
		canFramelessBase,
		func() any {
			return ((!alTruthy(xaBeA64ParcopiesNeedTmpP(xaAirRaResParcopies(raRes)))) &&
				(!(alTruthy(xaBeA64FnUsesTmpP(blks, 0, nb, xaAirFnValtbl(airFn))))))
		},
	)
	rsplit := func() any { if alTruthy(hasRaw) { return xaBeA64SplitRawSlots(0, maxRawIdx, simdM, nil, nil) }; return alCons(nil, nil) }()
	s16 := alHead(rsplit)
	s8 := alTail(rsplit)
	n16 := xaListLen(s16)
	n8 := xaListLen(s8)
	topUsed := alWrap((8 * alWrap((1 + nTot))))
	posAfter16 := func() any {
		if (n16 > 0) {
			first16 := xaBeA64AlignUp(topUsed, 16)
			return alWrap((first16 + alWrap((16 * n16))))
		} else {
			return topUsed
		}
	}()
	rmap0 := func() any { if (n16 > 0) { return xaBeA64Map16bSlots(s16, xaBeA64AlignUp(topUsed, 16), map[any]any{}) }; return map[any]any{} }()
	savedRawRegs := func() any { if alTruthy(effCounted) { return nil }; return savedRoots }()
	savedRawOffs := xaBeA64MapSavedRegs(savedRawRegs, posAfter16, nil)
	posAfterRr := alWrap((posAfter16 + alWrap((8 * xaListLen(savedRawRegs)))))
	savedRawsaveOffs := xaBeA64MapSavedRegs(savedRawsave, posAfterRr, nil)
	posAfterRs := alWrap((posAfterRr + alWrap((8 * xaListLen(savedRawsave)))))
	savedFpsaveOffs := xaBeA64MapSavedRegs(savedFpsave, posAfterRs, nil)
	posAfterFs := alWrap((posAfterRs + alWrap((8 * xaListLen(savedFpsave)))))
	rmap1 := xaBeA64Map8bSlots(s8, posAfterFs, rmap0)
	posAfter8 := alWrap((posAfterFs + alWrap((8 * n8))))
	profOff := func() any { if (profFid == nil) { return 0 }; return alWrap((0 - alWrap((posAfter8 + 8)))) }()
	posAfterProf := func() any { if (profFid == nil) { return posAfter8 }; return alWrap((posAfter8 + 8)) }()
	tmpBase := xaBeA64AlignUp(posAfterProf, 16)
	tmp0Off := alWrap((0 - alWrap((tmpBase + 16))))
	tmp1Off := alWrap((0 - alWrap((tmpBase + 32))))
	tmp2Off := alWrap((0 - alWrap((tmpBase + 48))))
	tmp3Off := alWrap((0 - alWrap((tmpBase + 64))))
	allocaStartPos := xaBeA64AlignUp(alWrap((tmpBase + 64)), 16)
	allocaEndPos := xaBeA64AlignUp(alWrap((allocaStartPos + totalAllocaBytes)), 16)
	allocaBaseFpOff := func() any { if alTruthy(hasAlloca) { return alWrap((0 - allocaEndPos)) }; return 0 }()
	totalBelow := func() any {
		if alTruthy(framelessP) {
			return 0
		} else if alTruthy(hasAlloca) {
			return allocaEndPos
		} else {
			return xaBeA64AlignUp(alWrap((tmpBase + 64)), 16)
		}
	}()
	xlocMap := xaBeA64BuildXlocMap(vregs, 0, nv, locMap, rmap1, tmp0Off, tmp1Off, map[any]any{})
	return []any{
		alSym("a64-frame"),
		effCounted,
		framelessP,
		effNgcRa,
		maxStage,
		nTot,
		stageStart,
		savedRoots,
		savedRawOffs,
		savedRawsaveOffs,
		savedFpsaveOffs,
		rmap1,
		tmp0Off,
		tmp1Off,
		tmp2Off,
		tmp3Off,
		totalBelow,
		vrepM,
		hasSimd,
		liveM,
		profFid,
		profOff,
		allocaBaseFpOff,
		allocaOffsMap,
		posAfterProf,
		xlocMap,
	}
}

// Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
func xaBeA64BuildFrame(airFn any, mfn any, raRes any, vrepM any) any {
	return xaBeA64BuildFrameOpts(airFn, mfn, raRes, vrepM, nil)
}

// Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
func xaBeA64ResolveLocTyped(loc any, simdP any, fr any) any {
	if stringp(loc) {
		gid := xaBeA64GprId(loc)
		if (gid >= 0) {
			return alCons(alSym("gpr"), gid)
		} else {
			fid := xaBeA64FprId(loc)
			if (fid >= 0) {
				return alCons(alSym("fpr"), fid)
			} else {
				panic(alCat("Unknown A64 register: ", loc))
			}
		}
	} else if pairp(loc) {
		tag := alHead(loc)
		if alEq(tag, alSym("gc-slot")) {
			return alCons(alSym("mem"), alWrap((-16 - alWrap((8 * nth(1, loc))))))
		} else if alEq(tag, alSym("raw-slot")) {
			off := alGet(xaBeA64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing raw-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(func() any { if alTruthy(simdP) { return alSym("mem-simd") }; return alSym("mem") }(), off)
			}
		} else if alEq(tag, alSym("simd-slot")) {
			off := alGet(xaBeA64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing simd-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(alSym("mem-simd"), off)
			}
		} else if alEq(tag, alSym("scratch-slot")) {
			return alCons(alSym("mem"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp")) {
			return alCons(alSym("mem-16tmp"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp2")) {
			return alCons(alSym("mem-16tmp"), xaBeA64FrTmp1(fr))
		} else if alEq(tag, alSym("simd-tmp")) {
			return alCons(alSym("mem-simd"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("simd-tmp2")) {
			return alCons(alSym("mem-simd"), xaBeA64FrTmp1(fr))
		} else {
			panic(alCat("Unsupported A64 loc: ", formatSexp(loc)))
		}
	} else {
		panic(alCat("Invalid A64 loc: ", formatSexp(loc)))
	}
}

// Resolve an RA location to a non-SIMD concrete AArch64 operand.
func xaBeA64ResolveLoc(loc any, fr any) any {
	return xaBeA64ResolveLocTyped(loc, nil, fr)
}

// Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
func xaBeA64GcSlotOff(s any) any {
	return alWrap((-16 - alWrap((8 * s))))
}

// Compute the `x29` byte offset for reusable GC staging slot `idx`.
func xaBeA64StageSlotOff(fr any, idx any) any {
	return xaBeA64GcSlotOff(alWrap((xaBeA64FrStageStart(fr) + idx)))
}

// Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
func xaBeA64StageArgvOff(fr any, argc any) any {
	return xaBeA64GcSlotOff(alWrap((xaBeA64FrStageStart(fr) + alWrap((argc - 1)))))
}

// State threaded through codegen: (list acc cold-acc cmod)
// Prepend one AArch64 IR instruction onto the hot code accumulator.
func xaBeA64Emit(ins any, st any) any {
	return alCons(alCons(ins, alHead(st)), alTail(st))
}

// Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
func xaBeA64EmitCold(ins any, st any) any {
	t1 := alTail(st)
	return alCons(alHead(st), alCons(alCons(ins, alHead(t1)), alTail(t1)))
}

// Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
func xaBeA64NewLbl(pfx any, st any) any {
	t1 := alTail(st)
	lp := xaCmodLabel(pfx, alHead(alTail(t1)))
	return alCons(alHead(lp), alCons(alHead(st), alCons(alHead(t1), alCons(alTail(lp), nil))))
}

// Allocate a unique parallel-safe static data label carrying the module's object prefix.
func xaBeA64NewDataLbl(pfx any, st any) any {
	t1 := alTail(st)
	lp := xaCmodNextId(alHead(alTail(t1)))
	cm1 := alTail(lp)
	return alCons(xaObjSym(pfx, alHead(lp), cm1), alCons(alHead(st), alCons(alHead(t1), alCons(cm1, nil))))
}

// Emit a 64-bit immediate load into `reg` directly onto codegen state.
func xaBeA64EmitImm64(reg any, val any, st any) any {
	return alCons(xaBeA64EmitImm64Onto(reg, val, alHead(st)), alTail(st))
}

// Emit `rd = rn + off` directly onto codegen state.
func xaBeA64EmitAddOff(rd any, rn any, off any, tmp any, st any) any {
	return alCons(xaBeA64EmitAddOffOnto(rd, rn, off, tmp, alHead(st)), alTail(st))
}

// Emit a typed load from `[rn + off]` directly onto codegen state.
func xaBeA64EmitLoadOff(wk any, rt any, rn any, off any, tmpHint any, st any) any {
	return alCons(xaBeA64EmitLoadOffOnto(wk, rt, rn, off, tmpHint, alHead(st)), alTail(st))
}

// Emit a typed store to `[rn + off]` directly onto codegen state.
func xaBeA64EmitStoreOff(wk any, rt any, rn any, off any, tmpHint any, st any) any {
	return alCons(xaBeA64EmitStoreOffOnto(wk, rt, rn, off, tmpHint, alHead(st)), alTail(st))
}

// Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
func xaBeA64EmitBitm(bmOp any, rrOp any, rd any, rn any, val any, tmp any, st any) any {
	return alCons(xaBeA64EmitBitmOpOnto(bmOp, rrOp, rd, rn, val, tmp, alHead(st)), alTail(st))
}

// Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
func xaBeA64OpGprId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("gpr"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
func xaBeA64OpFprId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("fpr"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Return the first candidate register id not in the forbidden list (defaulting to x8).
func xaBeA64PickTempLoop(cands XaBeA64I64List, forbid XaBeA64I64List) int64 {
	if (cands == nil) {
		return 8
	} else if alTruthy(xaBeA64InListP(alHead(cands), forbid)) {
		return xaBeA64PickTempLoop(alTail(cands), forbid)
	} else {
		return alHead(cands)
	}
}

// Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
func xaBeA64PickGprTemp(forbid XaBeA64I64List) int64 {
	return xaBeA64PickTempLoop([]any{11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7}, forbid)
}

// Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
func xaBeA64PickFprTemp(forbid XaBeA64I64List) int64 {
	return xaBeA64PickTempLoop([]any{29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5}, forbid)
}

// Load a resolved GPR, `x29`-relative stack slot, or FPR operand into GPR `reg`.
func xaBeA64LoadGpr(xloc any, reg any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeA64Emit([]any{alSym("mov-rr"), reg, val}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeA64EmitLoadOff(
			alSym("x"),
			reg,
			29,
			val,
			func() any { if (reg == 17) { return 16 }; return 17 }(),
			st,
		)
	} else if alEq(tag, alSym("fpr")) {
		return xaBeA64Emit([]any{alSym("fmov-xd"), reg, val}, st)
	} else {
		return st
	}
}

// Store GPR `reg` into a resolved GPR, `x29`-relative stack slot, or FPR, preserving `x16`
// via a temporary stack push if storing `x17` to a deep frame offset.
func xaBeA64StoreGpr(xloc any, reg any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeA64Emit([]any{alSym("mov-rr"), val, reg}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		if ((reg == 17) && (!(alTruthy(xaBeA64OffDirectP(val, 8))))) {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
			__th_4 := xaBeA64EmitAddOff(16, 29, val, 16, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("str-x"), 17, 16, 0}, __th_4)
			__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
			return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
		} else {
			return xaBeA64EmitStoreOff(
				alSym("x"),
				reg,
				29,
				val,
				func() any { if (reg == 17) { return 16 }; return 17 }(),
				st,
			)
		}
	} else if alEq(tag, alSym("fpr")) {
		return xaBeA64Emit([]any{alSym("fmov-dx"), val, reg}, st)
	} else {
		return st
	}
}

// Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active.
func xaBeA64LoadFpr(xloc any, freg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("fpr")) {
		if (val == freg) {
			return st
		} else if alTruthy(xaBeA64FrHasSimd(fr)) {
			return xaBeA64Emit([]any{alSym("v-mov"), freg, val}, st)
		} else {
			return xaBeA64Emit([]any{alSym("fmov-dd"), freg, val}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeA64EmitLoadOff(alSym("d"), freg, 29, val, 17, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeA64EmitLoadOff(alSym("q"), freg, 29, val, 17, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeA64Emit([]any{alSym("fmov-dx"), freg, val}, st)
	} else {
		return st
	}
}

// Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
func xaBeA64FprSaveSt(fr any, base any, off any, freg any, st any) any {
	return xaBeA64EmitStoreOff(
		func() any { if alTruthy(xaBeA64FrHasSimd(fr)) { return alSym("q") }; return alSym("d") }(),
		freg,
		base,
		off,
		17,
		st,
	)
}

// Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
func xaBeA64FprRestSt(fr any, freg any, base any, off any, st any) any {
	return xaBeA64EmitLoadOff(
		func() any { if alTruthy(xaBeA64FrHasSimd(fr)) { return alSym("q") }; return alSym("d") }(),
		freg,
		base,
		off,
		17,
		st,
	)
}

// Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active.
func xaBeA64StoreFpr(xloc any, freg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("fpr")) {
		if (val == freg) {
			return st
		} else if alTruthy(xaBeA64FrHasSimd(fr)) {
			return xaBeA64Emit([]any{alSym("v-mov"), val, freg}, st)
		} else {
			return xaBeA64Emit([]any{alSym("fmov-dd"), val, freg}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeA64EmitStoreOff(alSym("d"), freg, 29, val, 17, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeA64EmitStoreOff(alSym("q"), freg, 29, val, 17, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeA64Emit([]any{alSym("fmov-xd"), val, freg}, st)
	} else {
		return st
	}
}

// Never clobbers x16 (parcopy cycle temp)!
// Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
// while strictly preserving parcopy cycle temporary `x16`.
func xaBeA64MovXloc(dstXloc any, srcXloc any, fr any, st any) any {
	if alEqual(dstXloc, srcXloc) {
		return st
	} else {
		dt := alHead(dstXloc)
		dv := alTail(dstXloc)
		sT := alHead(srcXloc)
		sv := alTail(srcXloc)
		if alEq(dt, alSym("gpr")) {
			return xaBeA64LoadGpr(srcXloc, dv, st)
		} else if alEq(sT, alSym("gpr")) {
			return xaBeA64StoreGpr(dstXloc, sv, st)
		} else if alEq(dt, alSym("fpr")) {
			return xaBeA64LoadFpr(srcXloc, dv, fr, st)
		} else if alEq(sT, alSym("fpr")) {
			return xaBeA64StoreFpr(dstXloc, sv, fr, st)
		} else if ((alEq(dt, alSym("mem-simd")) || alEq(dt, alSym("mem-16tmp"))) &&
			(alEq(sT, alSym("mem-simd")) || alEq(sT, alSym("mem-16tmp")))) {
			if (alTruthy(xaBeA64OffDirectP(sv, 16)) && alTruthy(xaBeA64OffDirectP(dv, 16))) {
				__th_1 := st
				__th_2 := xaBeA64EmitLoadOff(alSym("q"), 30, 29, sv, 17, __th_1)
				return xaBeA64EmitStoreOff(alSym("q"), 30, 29, dv, 17, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
				__th_4 := xaBeA64EmitLoadOff(alSym("q"), 30, 29, sv, 17, __th_3)
				__th_5 := xaBeA64EmitStoreOff(alSym("q"), 30, 29, dv, 17, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
				return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
			}
		} else {
			st1 := xaBeA64EmitLoadOff(alSym("x"), 17, 29, sv, 17, st)
			if alTruthy(xaBeA64OffDirectP(dv, 8)) {
				return xaBeA64EmitStoreOff(alSym("x"), 17, 29, dv, 17, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
				__th_4 := xaBeA64EmitAddOff(16, 29, dv, 16, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("str-x"), 17, 16, 0}, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
				return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
			}
		}
	}
}

// Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
func xaBeA64EmitParcopyMovs(movs any, fr any, st any) any {
	if (movs == nil) {
		return st
	} else {
		m := alHead(movs)
		dloc := xaBeA64ResolveLoc(nth(1, m), fr)
		sloc := xaBeA64ResolveLoc(nth(2, m), fr)
		return xaBeA64EmitParcopyMovs(alTail(movs), fr, xaBeA64MovXloc(dloc, sloc, fr, st))
	}
}

// Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
func xaBeA64EmitStaticF64Box(bits any, reg any, st any) any {
	lp := xaBeA64NewDataLbl("xba_df64_", st)
	lbl := alHead(lp)
	st1 := alTail(lp)
	__th_1 := func() any {
		__th_1 := nth(2, st1)
		__th_2 := xaCmodEmitData([]any{50}, __th_1)
		__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
		__th_4 := xaCmodEmitData([]any{46, 4312}, __th_3)
		return xaCmodEmitData([]any{46, bits}, __th_4)
	}()
	__th_2 := []any{nth(0, st1), nth(1, st1), __th_1}
	__th_3 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_2)
	return xaBeA64Emit([]any{alSym("add-i"), reg, reg, 5}, __th_3)
}

// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
func xaBeA64EmitRawStrData(lbl any, payload any, cm any) any {
	n := alLen(payload)
	__th_1 := cm
	__th_2 := xaCmodEmitData([]any{50}, __th_1)
	__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
	__th_4 := xaCmodEmitData([]any{48, payload}, __th_3)
	return xaCmodEmitData([]any{49, (xaBeA64AlignUp((n + 1), 8) - n)}, __th_4)
}

// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
// out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
func xaBeA64RawStrAlignOkP(n any) any {
	if (n < 0) {
		return true
	} else {
		dm := xaSbPut("rs", []any{"raw", alSub("0123456789abcdefghijklmnopqrstuvwxyz", 0, n)}, map[any]any{})
		st := xaBeA64LoadConstReg([]any{alSym("imm-data"), "rs"}, 0, nil, dm, []any{nil, nil, xaCmodNew()})
		forms := xaBeA64X86dataToA64Loop(reverse(xaCmodXcmdata(nth(2, st))), nil)
		lay := xaBeA64LayoutLoop(forms, 3, 0, nil, map[any]any{})
		li := nth(1, forms)
		if (alEq(alHead(li), alSym("lbl")) &&
			(xaBeA64LookupLbl(nth(1, li), alTail(lay), nil) == 8) &&
			(alHead(lay) == (8 + xaBeA64AlignUp((n + 1), 8)))) {
			return xaBeA64RawStrAlignOkP((n - 1))
		} else {
			return nil
		}
	}
}

// Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
// offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
func xaBeA64BcloAlignOkP() any {
	lay := xaBeA64LayoutLoop(
		xaBeA64X86dataToA64Loop(reverse(xaRtDataBclo("c", "f", 1, nil)), nil),
		3,
		0,
		nil,
		map[any]any{},
	)
	return ((xaBeA64LookupLbl("c", alTail(lay), nil) == 8) && (alHead(lay) == 48))
}

// Pack a list of bytes little-endian into 64-bit data words in the module data section.
func xaBeA64EmitByteListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		b0 := (alHead(xs) & 255)
		r1 := alTail(xs)
		b1 := func() any { if pairp(r1) { return (alHead(r1) & 255) }; return 0 }()
		r2 := func() any { if pairp(r1) { return alTail(r1) }; return nil }()
		b2 := func() any { if pairp(r2) { return (alHead(r2) & 255) }; return 0 }()
		r3 := func() any { if pairp(r2) { return alTail(r2) }; return nil }()
		b3 := func() any { if pairp(r3) { return (alHead(r3) & 255) }; return 0 }()
		r4 := func() any { if pairp(r3) { return alTail(r3) }; return nil }()
		b4 := func() any { if pairp(r4) { return (alHead(r4) & 255) }; return 0 }()
		r5 := func() any { if pairp(r4) { return alTail(r4) }; return nil }()
		b5 := func() any { if pairp(r5) { return (alHead(r5) & 255) }; return 0 }()
		r6 := func() any { if pairp(r5) { return alTail(r5) }; return nil }()
		b6 := func() any { if pairp(r6) { return (alHead(r6) & 255) }; return 0 }()
		r7 := func() any { if pairp(r6) { return alTail(r6) }; return nil }()
		b7 := func() any { if pairp(r7) { return (alHead(r7) & 255) }; return 0 }()
		rest := func() any { if pairp(r7) { return alTail(r7) }; return nil }()
		lo32 := (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))))
		hi32 := (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))))
		qw := xaBeA64U64ToI64((lo32 + (hi32 * 4294967296)))
		return xaBeA64EmitByteListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Emit a sequence of 64-bit integer words into the module data section.
func xaBeA64EmitI64ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		return xaBeA64EmitI64ListData(alTail(xs), xaCmodEmitData([]any{46, alHead(xs)}, cm))
	}
}

// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
func xaBeA64EmitI32ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		w0 := alMod((alHead(xs) + 4294967296), 4294967296)
		w1 := func() any { if pairp(alTail(xs)) { return alMod((alHead(alTail(xs)) + 4294967296), 4294967296) }; return 0 }()
		rest := func() any { if pairp(alTail(xs)) { return alTail(alTail(xs)) }; return nil }()
		qw := xaBeA64U64ToI64((w0 + (w1 * 4294967296)))
		return xaBeA64EmitI32ListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
func xaBeA64LoadConstReg(op any, reg any, boxIntP any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("imm-nil")) {
		return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
	} else if alEq(tag, alSym("imm-t")) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, "rt_val_t"}, __th_1)
		return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
	} else if alEq(tag, alSym("imm-i")) {
		if alTruthy(boxIntP) {
			if alTruthy(xaBeA64FixnumFits(a1)) {
				return xaBeA64EmitImm64(reg, (a1 * 8), st)
			} else {
				pair := xaCmodInternBig(numberToString(a1), nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
				return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
			}
		} else {
			return xaBeA64EmitImm64(reg, a1, st)
		}
	} else if alEq(tag, alSym("imm-sym")) {
		low := stringDowncase(a1)
		if alEqual(low, "t") {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, "rt_val_t"}, __th_1)
			return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
		} else {
			pair := xaCmodInternSym(low, nth(2, st))
			lbl := xaObjSym("xsym_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			__th_1 := st1
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
			return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
		}
	} else if alEq(tag, alSym("imm-str")) {
		if (alLen(a1) == 0) {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, "rt_val_empty_str"}, __th_1)
			return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
		} else {
			pair := xaCmodInternStr(a1, nth(2, st))
			lbl := xaObjSym("xstr_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			__th_1 := st1
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
			return xaBeA64Emit([]any{alSym("add-i"), reg, reg, 2}, __th_2)
		}
	} else if alEq(tag, alSym("imm-f")) {
		spbits := xaBeA64FloatSpecialBits(a1)
		if (!(spbits == nil)) {
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(spbits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, spbits, st)
			}
		} else if alTruthy(xaAirHexImmP(a1)) {
			hbits := xaBeA64ParseHexI64(a1)
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(hbits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, hbits, st)
			}
		} else {
			bits := xaBeA64F64ToBits(f64(a1))
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(bits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, bits, st)
			}
		}
	} else if alEq(tag, alSym("imm-data")) {
		entry := func() any { if (dataMap == nil) { return nil }; return alGet(dataMap, a1) }()
		if (entry == nil) {
			return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
		} else {
			kind := nth(0, entry)
			payload := nth(1, entry)
			if alEqual(kind, "string") {
				return xaBeA64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bytes") {
				if stringp(payload) {
					return xaBeA64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
				} else {
					lp := xaBeA64NewDataLbl("xba_db_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeA64VecToList(payload)
					n := xaListLen(bs)
					aligned := xaBeA64AlignUp((17 + n), 8)
					hdr := (16 + (aligned * 256))
					cm0 := func() any {
						__th_1 := nth(2, st1)
						__th_2 := xaCmodEmitData([]any{50}, __th_1)
						__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
						__th_4 := xaCmodEmitData([]any{46, hdr}, __th_3)
						__th_5 := xaCmodEmitData([]any{46, n}, __th_4)
						return xaBeA64EmitByteListData(bs, __th_5)
					}()
					cm1 := func() any { if (alMod(n, 8) == 0) { return xaCmodEmitData([]any{46, 0}, cm0) }; return cm0 }()
					__th_1 := []any{nth(0, st1), nth(1, st1), cm1}
					__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
					return xaBeA64Emit([]any{alSym("add-i"), reg, reg, 2}, __th_2)
				}
			} else if alEqual(kind, "raw") {
				if numberp(payload) {
					return xaBeA64EmitImm64(reg, payload, st)
				} else if stringp(payload) {
					lp := xaBeA64NewDataLbl("xba_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					cm1 := xaBeA64EmitRawStrData(lbl, payload, nth(2, st1))
					return xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else if (pairp(payload) || vecp(payload)) {
					lp := xaBeA64NewDataLbl("xba_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeA64VecToList(payload)
					cm1 := xaBeA64EmitByteListData(
						bs,
						xaCmodEmitData([]any{0, lbl}, xaCmodEmitData([]any{50}, nth(2, st1))),
					)
					return xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else {
					return xaBeA64Emit([]any{alSym("movz"), reg, 0, 0}, st)
				}
			} else if alEqual(kind, "symbol") {
				return xaBeA64LoadConstReg([]any{alSym("imm-sym"), alStr(payload)}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bigint") {
				dec := func() any { if stringp(payload) { return payload }; return numberToString(payload) }()
				pair := xaCmodInternBig(dec, nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
				return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
			} else if alEqual(kind, "f64") {
				s := func() any { if f64p(payload) { return f64ToStr(payload) }; return alStr(payload) }()
				return xaBeA64LoadConstReg([]any{alSym("imm-f"), s}, reg, boxIntP, dataMap, st)
			} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
				lp := xaBeA64NewDataLbl("xba_dtv_", st)
				lbl := alHead(lp)
				st1 := alTail(lp)
				xs := func() any { if (payload == nil) { return nil }; return xaBeA64VecToList(payload) }()
				n := xaListLen(xs)
				knum := func() any {
					if alEqual(kind, "u8-vec") {
						return 248
					} else if alEqual(kind, "i32-vec") {
						return 184
					} else {
						return 136
					}
				}()
				eb := func() any {
					if alEqual(kind, "u8-vec") {
						return 1
					} else if alEqual(kind, "i32-vec") {
						return 4
					} else {
						return 8
					}
				}()
				aligned := xaBeA64AlignUp((16 + (n * eb)), 8)
				hdr := (knum + (aligned * 256))
				cm1 := func() any {
					__th_1 := nth(2, st1)
					__th_2 := xaCmodEmitData([]any{50}, __th_1)
					__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
					__th_4 := xaCmodEmitData([]any{46, hdr}, __th_3)
					return xaCmodEmitData([]any{46, n}, __th_4)
				}()
				__th_1 := func() any {
					if alEqual(kind, "u8-vec") {
						return xaBeA64EmitByteListData(xs, cm1)
					} else if alEqual(kind, "i32-vec") {
						return xaBeA64EmitI32ListData(xs, cm1)
					} else {
						return xaBeA64EmitI64ListData(xs, cm1)
					}
				}()
				__th_2 := []any{nth(0, st1), nth(1, st1), __th_1}
				__th_3 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_2)
				return xaBeA64Emit([]any{alSym("add-i"), reg, reg, 5}, __th_3)
			} else if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
				qv := xaBeA64NormQval(payload)
				pair := xaCmodAddQuote(qv, nth(2, st))
				lbl := xaObjSym("xq_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, __th_1)
				return xaBeA64Emit([]any{alSym("ldr-x"), reg, reg, 0}, __th_2)
			} else {
				return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
			}
		}
	} else {
		return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
	}
}

// Look up an AIR vreg's pre-resolved concrete AArch64 operand in O(1), falling back to exact error diagnostics on miss.
func xaBeA64VregLoc(vname any, locMap any, vmap any, fr any) any {
	xloc := alGet(alAt(fr, 25), vname)
	if (!(xloc == nil)) {
		return xloc
	} else {
		vid := alGet(vmap, vname)
		if (vid == nil) {
			panic(alCat("Unknown AIR vreg: ", vname))
		} else {
			loc := alGet(locMap, vid)
			if (loc == nil) {
				panic(alCat("Unallocated AIR vreg: ", vname))
			} else if stringp(loc) {
				gid := xaBeA64GprId(loc)
				if (gid >= 0) {
					return alCons(alSym("gpr"), gid)
				} else {
					fid := xaBeA64FprId(loc)
					if (fid >= 0) {
						return alCons(alSym("fpr"), fid)
					} else {
						panic(alCat("Unknown A64 register: ", loc))
					}
				}
			} else {
				rep := alGet(xaBeA64FrVrepM(fr), vid)
				simdP := ((!(rep == nil)) && alEqual(rep, "simd"))
				return xaBeA64ResolveLocTyped(loc, simdP, fr)
			}
		}
	}
}

// Load either a vreg or a constant AIR operand into target GPR `reg`.
func xaBeA64LoadOpGpr(op any, reg any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeA64LoadGpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), reg, st)
	} else {
		return xaBeA64LoadConstReg(op, reg, boxIntP, dataMap, st)
	}
}

// Load a vreg or constant AIR operand into FPR `freg`, using `tmp-gpr` to stage constant bit patterns.
func xaBeA64LoadOpFprWithTmp(op any, freg any, tmpGpr any, locMap any, vmap any, fr any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	if alEq(tag, alSym("var")) {
		return xaBeA64LoadFpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), freg, fr, st)
	} else {
		__th_1 := st
		__th_2 := xaBeA64LoadConstReg(op, tmpGpr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("fmov-dx"), freg, tmpGpr}, __th_2)
	}
}

// Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
func xaBeA64LoadOpFpr(op any, freg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeA64LoadOpFprWithTmp(op, freg, 16, locMap, vmap, fr, dataMap, st)
}

// Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
func xaBeA64StoreConstXloc(dstXloc any, op any, boxIntP any, dataMap any, st any) any {
	if alEq(alHead(dstXloc), alSym("gpr")) {
		return xaBeA64LoadConstReg(op, alTail(dstXloc), boxIntP, dataMap, st)
	} else {
		__th_1 := st
		__th_2 := xaBeA64LoadConstReg(op, 16, boxIntP, dataMap, __th_1)
		return xaBeA64StoreGpr(dstXloc, 16, __th_2)
	}
}

// Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
func xaBeA64MoveOpToXloc(dstXloc any, op any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		sloc := xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)
		return xaBeA64MovXloc(dstXloc, sloc, fr, st)
	} else if alEq(alHead(dstXloc), alSym("fpr")) {
		return xaBeA64LoadOpFpr(op, alTail(dstXloc), locMap, vmap, fr, dataMap, st)
	} else {
		return xaBeA64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st)
	}
}

// Classify an AIR-L opcode's fixed AArch64 input register constraint family (0 none, 1 memcpy/memset, 2 l.sys).
func xaBeA64MirUseKind(opstr any) any {
	n := alLen(opstr)
	if ((n < 5) || (!(alAt(opstr, 0) == 108))) {
		return 0
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 109:
			if (alEqual(opstr, "l.memcpy") || alEqual(opstr, "l.memset")) {
				return 1
			} else {
				return 0
			}
		case 115:
			if alEqual(opstr, "l.sys") {
				return 2
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
func xaBeA64MirMkUseCfg(opstr any, target any, fixedCallP any, retP any) any {
	ukind := func() any { if alTruthy(fixedCallP) { return 0 }; return xaBeA64MirUseKind(opstr) }()
	argRegs := func() any { if alTruthy(fixedCallP) { return func() any { if alTruthy(retP) { return xaAirRaTgtRets(target) }; return xaAirRaTgtArgs(target) }() }; return nil }()
	nTargs := func() any { if (argRegs == nil) { return 0 }; return xaListLen(argRegs) }()
	tfp := func() any { if alTruthy(fixedCallP) { return xaAirRaTgtFp(target) }; return nil }()
	return []any{ukind, argRegs, tfp, fixedCallP, nTargs}
}

// Fast path translating AIR operand uses with no fixed-register constraints into `'any`/`'fp` MIR use descriptors.
func xaBeA64MirAddUsesNofixed(rawArgs any, vmap any, vrepM any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
		} else {
			vid := alGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
			} else {
				rh := alGet(vrepM, vid)
				con := func() any { if ((!(rh == nil)) && (alEqual(rh, "f64") || alEqual(rh, "f32") || alEqual(rh, "simd"))) { return alSym("fp") }; return alSym("any") }()
				return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, alCons(xaAirRaMkUse(vid, con), acc))
			}
		}
	}
}

// Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
// x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
func xaBeA64MirAddUsesRaw(rawArgs any, rawIdx any, vmap any, vrepM any, ucfg any, gidx any, fidx any, fixedSeen any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeA64MirAddUsesRaw(
				alTail(rawArgs),
				alWrap((rawIdx + 1)),
				vmap,
				vrepM,
				ucfg,
				gidx,
				fidx,
				fixedSeen,
				acc,
			)
		} else {
			vid := alGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeA64MirAddUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					ucfg,
					gidx,
					fidx,
					fixedSeen,
					acc,
				)
			} else {
				rh := alGet(vrepM, vid)
				fpOrSimd := ((!(rh == nil)) && (alEqual(rh, "f64") || alEqual(rh, "f32") || alEqual(rh, "simd")))
				ukind := nth(0, ucfg)
				targs := nth(1, ucfg)
				tfp := nth(2, ucfg)
				fixedCallP := nth(3, ucfg)
				nTargs := nth(4, ucfg)
				conRaw := func() any {
					if alTruthy(fixedCallP) {
						if alTruthy(fpOrSimd) {
							if (fidx < 8) {
								return []any{alSym("fixed"), nth(fidx, tfp)}
							} else {
								return alSym("fp")
							}
						} else {
							if (gidx < nTargs) {
								return []any{alSym("fixed"), nth(gidx, targs)}
							} else {
								return alSym("any")
							}
						}
					} else if ((ukind == 1) && (rawIdx < 3)) {
						return []any{alSym("fixed"), nth(rawIdx, []any{"x0", "x1", "x2"})}
					} else if ((ukind == 2) && (rawIdx < 7)) {
						return []any{alSym("fixed"), nth(rawIdx, []any{"x8", "x0", "x1", "x2", "x3", "x4", "x5"})}
					} else if alTruthy(fpOrSimd) {
						return alSym("fp")
					} else {
						return alSym("any")
					}
				}()
				isFixed := (pairp(conRaw) && alEq(alHead(conRaw), alSym("fixed")))
				dupFixed := alAnd(isFixed, func() any { return ((!(fixedSeen == nil)) && alHas(fixedSeen, vid)) })
				con := func() any { if alTruthy(dupFixed) { return func() any { if alTruthy(fpOrSimd) { return alSym("fp") }; return alSym("any") }() }; return conRaw }()
				fseen1 := func() any { if (alTruthy(isFixed) && (!alTruthy(dupFixed))) { return alPut(func() any { if (fixedSeen == nil) { return map[any]any{} }; return fixedSeen }(), vid, true) }; return fixedSeen }()
				gidx1 := func() any { if (alTruthy(fixedCallP) && (!alTruthy(fpOrSimd))) { return alWrap((gidx + 1)) }; return gidx }()
				fidx1 := func() any { if (alTruthy(fixedCallP) && alTruthy(fpOrSimd)) { return alWrap((fidx + 1)) }; return fidx }()
				return xaBeA64MirAddUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					ucfg,
					gidx1,
					fidx1,
					fseen1,
					alCons(xaAirRaMkUse(vid, con), acc),
				)
			}
		}
	}
}

// Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
func xaBeA64MirBuildDefsLoop(dvids any, idx any, vrepM any, sysP any, trets any, nTrets any, tfp any, callOrRet any, gidx any, fidx any, acc any) any {
	if (dvids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(dvids)
		rh := alGet(vrepM, vid)
		fpOrSimd := ((!(rh == nil)) && (alEqual(rh, "f64") || alEqual(rh, "f32") || alEqual(rh, "simd")))
		con := func() any {
			if ((idx == 0) && alTruthy(sysP)) {
				return []any{alSym("fixed"), "x0"}
			} else if alTruthy(callOrRet) {
				if alTruthy(fpOrSimd) {
					if (fidx < 8) {
						return []any{alSym("fixed"), nth(fidx, tfp)}
					} else {
						return alSym("fp")
					}
				} else {
					if (gidx < nTrets) {
						return []any{alSym("fixed"), nth(gidx, trets)}
					} else {
						return alSym("any")
					}
				}
			} else if alTruthy(fpOrSimd) {
				return alSym("fp")
			} else {
				return alSym("any")
			}
		}()
		gidx1 := func() any { if (alTruthy(callOrRet) && (!alTruthy(fpOrSimd))) { return alWrap((gidx + 1)) }; return gidx }()
		fidx1 := func() any { if (alTruthy(callOrRet) && alTruthy(fpOrSimd)) { return alWrap((fidx + 1)) }; return fidx }()
		return xaBeA64MirBuildDefsLoop(
			alTail(dvids),
			alWrap((idx + 1)),
			vrepM,
			sysP,
			trets,
			nTrets,
			tfp,
			callOrRet,
			gidx1,
			fidx1,
			alCons(xaAirRaMkDef(vid, con), acc),
		)
	}
}

// Build RA MIR definition constraints for an AArch64 instruction using its opcode and call/return ABI registers.
func xaBeA64MirBuildDefs(dvids any, idx any, vrepM any, opstr any, target any, callP any, retP any, gidx any, fidx any, acc any) any {
	callOrRet := alOr(callP, func() any { return retP })
	sysP := ((!alTruthy(callOrRet)) && alEqual(opstr, "l.sys"))
	trets := func() any { if alTruthy(callOrRet) { return xaAirRaTgtRets(target) }; return nil }()
	nTrets := func() any { if alTruthy(callOrRet) { return xaListLen(trets) }; return 0 }()
	tfp := func() any { if alTruthy(callOrRet) { return xaAirRaTgtFp(target) }; return nil }()
	return xaBeA64MirBuildDefsLoop(dvids, idx, vrepM, sysP, trets, nTrets, tfp, callOrRet, gidx, fidx, acc)
}

// Return true when plain `l.alloc` arguments qualify for the constant-size bump-pointer fast path.
func xaBeA64AllocConstFastP(args any) any {
	if ((args == nil) || (alTail(args) == nil)) {
		return nil
	} else {
		opSz := nth(0, args)
		opHdr := nth(1, args)
		szImmP := alAnd(
			alEq(xaAirVOpTag(opSz), alSym("imm-i")),
			func() any {
				return xaBeA64I32Fits(xaAirVOpArg1(opSz))
			},
		)
		immRawSz := func() any { if alTruthy(szImmP) { return xaAirVOpArg1(opSz) }; return 0 }()
		return alAnd(
			szImmP,
			func() any {
				return ((immRawSz > 0) &&
					(immRawSz <= 536870912) &&
					(alMod(immRawSz, 8) == 0) &&
					alEq(xaAirVOpTag(opHdr), alSym("imm-i")))
			},
		)
	}
}

// Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
func xaBeA64MirInst(ins any, vmap any, vrepM any, target any, allCallerClobs any) any {
	opstr := alStr(xaAirInstOp(ins))
	c0 := func() any { if (alLen(opstr) > 0) { return alAt(opstr, 0) }; return 0 }()
	rawArgs := xaAirInstArgs(ins)
	defVids := xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil)
	if (c0 == 108) {
		c2 := func() any { if (alLen(opstr) > 2) { return alAt(opstr, 2) }; return 0 }()
		allocP := ((c2 == 97) && (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")))
		coldAllocP := alAnd(allocP, func() any { return alEqual(opstr, "l.alloc") })
		coldConstP := alAnd(coldAllocP, func() any { return xaBeA64AllocConstFastP(rawArgs) })
		wbP := ((c2 == 115) && alEqual(opstr, "l.store.wb"))
		memsetP := ((c2 == 109) && alEqual(opstr, "l.memset"))
		memcpyP := ((c2 == 109) && alEqual(opstr, "l.memcpy"))
		sysP := ((c2 == 115) && alEqual(opstr, "l.sys"))
		flags := func() any {
			if alTruthy(coldAllocP) {
				return 257
			} else if alTruthy(allocP) {
				return 1
			} else {
				return 0
			}
		}()
		clobbers := func() any {
			if alTruthy(coldConstP) {
				return nil
			} else if alTruthy(coldAllocP) {
				return []any{"x0", "x1"}
			} else if (alTruthy(allocP) || alTruthy(wbP) || alTruthy(memsetP)) {
				return allCallerClobs
			} else if alTruthy(sysP) {
				return []any{"x0", "x1", "x2", "x3", "x4", "x5", "x8"}
			} else if alTruthy(memcpyP) {
				return []any{"x0", "x1", "x2", "x3"}
			} else {
				return nil
			}
		}()
		ukind := func() any {
			if (alTruthy(memcpyP) || alTruthy(memsetP)) {
				return 1
			} else if alTruthy(sysP) {
				return 2
			} else {
				return 0
			}
		}()
		uses := func() any { if (ukind == 0) { return xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil) }; return xaBeA64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, []any{ukind, nil, nil, nil, 0}, 0, 0, nil, nil) }()
		defs := func() any { if ((defVids == nil) || ((c2 == 99) && alEqual(opstr, "l.clo.self"))) { return nil }; return xaBeA64MirBuildDefsLoop(defVids, 0, vrepM, sysP, nil, 0, nil, nil, 0, 0, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
	} else if (c0 == 118) {
		uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
		defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefsLoop(defVids, 0, vrepM, nil, nil, 0, nil, nil, 0, 0, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, nil, 0)
	} else {
		attrs := xaAirInstAttrs(ins)
		callP := func() any {
			if (c0 == 99) {
				return (alEqual(opstr, "call") ||
					alEqual(opstr, "call.u") ||
					alEqual(opstr, "call.clo") ||
					alEqual(opstr, "call.rt"))
			} else {
				return alEqual(opstr, "h.mv.call")
			}
		}()
		cloCallP := (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call"))
		rtCallP := ((c0 == 99) && alEqual(opstr, "call.rt"))
		rtCallee := func() any { if (alTruthy(rtCallP) && pairp(rawArgs)) { return xaAirVCalleeName(rawArgs) }; return nil }()
		rtGcP := func() any { if (rtCallee == nil) { return true }; return (!alTruthy(xaBeA64RtNogcP(rtCallee))) }()
		nogcCallP := alAnd(
			rtCallP,
			func() any {
				return alAnd(
					alOr(
						(!alTruthy(rtGcP)),
						func() any {
							return alAnd(
								pairp(attrs),
								func() any {
									return func() any {
										ngAttr := xaAirVGetAttr(attrs, "nogc")
										return ((!(ngAttr == nil)) &&
											(!(alTail(ngAttr) == nil)) &&
											((alTail(xaAirVAttrEffMask(attrs, 0, nil)) & 28) == 0))
									}()
								},
							)
						},
					),
					func() any {
						return ((attrs == nil) || (xaAirVHasAttrP(attrs, "safepoint") == nil))
					},
				)
			},
		)
		arenaEnterP := ((c0 == 104) && alEqual(opstr, "h.arena.enter"))
		arenaExitP := ((c0 == 104) && alEqual(opstr, "h.arena.exit"))
		catchEnterP := ((c0 == 104) && alEqual(opstr, "h.catch.enter"))
		catchExitP := ((c0 == 104) && alEqual(opstr, "h.catch.exit"))
		cloNewSpP := ((c0 == 104) && alEqual(opstr, "h.clo.new") && (xaListLen(rawArgs) > 1))
		safepointP := alOr(
			alAnd(callP, func() any { return (!alTruthy(nogcCallP)) }),
			func() any {
				return alOr(
					arenaExitP,
					func() any {
						return alOr(
							catchEnterP,
							func() any {
								return alOr(
									cloNewSpP,
									func() any {
										return alAnd((c0 == 104), func() any { return xaAirRaBridgeIsHGcOpP(opstr) })
									},
								)
							},
						)
					},
				)
			},
		)
		f0 := func() any { if alTruthy(safepointP) { return 1 }; return 0 }()
		f1 := func() any { if alTruthy(callP) { return (f0 | 2) }; return f0 }()
		f4 := func() any { if alTruthy(arenaEnterP) { return (f1 | 16) }; return f1 }()
		f5 := func() any { if alTruthy(arenaExitP) { return (f4 | 32) }; return f4 }()
		f6 := func() any { if alTruthy(catchEnterP) { return (f5 | 64) }; return f5 }()
		flags := func() any { if alTruthy(catchExitP) { return (f6 | 128) }; return f6 }()
		clobbers := func() any { if (alTruthy(callP) || alTruthy(arenaExitP) || alTruthy(safepointP) || alTruthy(arenaEnterP)) { return allCallerClobs }; return nil }()
		varRtP := alAnd(
			rtCallP,
			func() any {
				return alAnd((!(rtCallee == nil)), func() any { return xaBeA64RtVariadicP(rtCallee) })
			},
		)
		fixedCallP := alAnd(callP, func() any { return ((!alTruthy(cloCallP)) && (!alTruthy(varRtP))) })
		uses := func() any {
			if alTruthy(fixedCallP) {
				ucfg := xaBeA64MirMkUseCfg(opstr, target, true, nil)
				return xaBeA64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, ucfg, 0, 0, nil, nil)
			} else {
				return xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			}
		}()
		defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefs(defVids, 0, vrepM, opstr, target, callP, nil, 0, 0, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
	}
}

// Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
func xaBeA64CollectCloSelfInsts(insts any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		if (alEq(op, alSym("l.clo.self")) || alEqual(op, "l.clo.self")) {
			dvids := xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil)
			return xaBeA64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, xaRevPrepend(dvids, acc))
		} else {
			return xaBeA64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, acc)
		}
	}
}

// Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
func xaBeA64CollectCloSelfBlks(blocks any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		blk := xaAirVBlkAt(blocks, i)
		insts := xaAirBlkInsts(blk)
		acc1 := xaBeA64CollectCloSelfInsts(insts, 0, xaAirVNinsts(insts), vmap, acc)
		return xaBeA64CollectCloSelfBlks(blocks, alWrap((i + 1)), n, vmap, acc1)
	}
}

// Lower a block's AIR instructions into a list of RA MIR instructions.
func xaBeA64MirInstsLoop(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeA64MirInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(xaBeA64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs), acc),
		)
	}
}

// Lower a block's AIR instructions into reversed RA MIR order while OR-ing their safepoint/call/catch flag bitmask.
func xaBeA64MirInstsRev(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any, fmask any) any {
	if (i >= n) {
		return alCons(acc, fmask)
	} else {
		mi := xaBeA64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs)
		return xaBeA64MirInstsRev(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(mi, acc),
			(fmask | xaAirRaMinstFlags(mi)),
		)
	}
}

// Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
// (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
func xaBeA64MirBlocksLoop(blocks any, i any, n any, bmap any, bpvids any, vmap any, vrepM any, abnEdgesM any, target any, allCallerClobs any, cloSelfVids any, blkAcc any, spP any, catchP any) any {
	if (i >= n) {
		return []any{xaAirListToVec(reverse(blkAcc)), spP, catchP}
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		coldP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "cold") })
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		params0 := alVecRef(bpvids, i)
		params := func() any { if ((i == 0) && pairp(cloSelfVids)) { return xaAppendFast(params0, cloSelfVids) }; return params0 }()
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		miRes := xaBeA64MirInstsRev(insts, 0, ni, vmap, vrepM, target, allCallerClobs, nil, 0)
		minstsRev := alHead(miRes)
		bodyFmask := alTail(miRes)
		tm := xaAirBlkTerm(blk)
		tmOp := alStr(xaAirTermOp(tm))
		tmArgs := xaAirTermArgs(tm)
		tcallP := xaAirVTailcallOpP(tmOp)
		cloTcallP := alEqual(tmOp, "tailcall.clo")
		retP := alEqual(tmOp, "ret")
		cretP := alEqual(tmOp, "h.catch-ret")
		userTrapP := (alEqual(tmOp, "trap") && pairp(tmArgs) && alEqual(alStr(xaAirVOpArg1(alHead(tmArgs))), "user"))
		varTrtP := alAnd(
			alEqual(tmOp, "tailcall.rt"),
			func() any {
				return alAnd(pairp(tmArgs), func() any { return xaBeA64RtVariadicP(xaAirVCalleeName(tmArgs)) })
			},
		)
		tmFixedCallP := alAnd(
			alOr(retP, func() any { return tcallP }),
			func() any {
				return ((!alTruthy(cloTcallP)) && (!alTruthy(varTrtP)))
			},
		)
		tmUses := func() any {
			if alTruthy(tmFixedCallP) {
				tmUcfg := xaBeA64MirMkUseCfg(tmOp, target, true, retP)
				return xaBeA64MirAddUsesRaw(tmArgs, 0, vmap, vrepM, tmUcfg, 0, 0, nil, nil)
			} else {
				return xaBeA64MirAddUsesNofixed(tmArgs, vmap, vrepM, nil)
			}
		}()
		tmFlags := (func() any { if alTruthy(tcallP) { return 2 }; return 0 }() | func() any { if (alTruthy(cloTcallP) || alTruthy(varTrtP) || alTruthy(cretP) || alTruthy(userTrapP)) { return 1 }; return 0 }())
		tmMinst := xaAirRaMkMinst(tmOp, tmUses, nil, nil, tmFlags)
		minsts := reverse(alCons(tmMinst, minstsRev))
		allFmask := (bodyFmask | tmFlags)
		hcaseRefs := xaAirRaBridgeHcaseRefsInsts(insts, 0, ni, bmap, bpvids, vmap, nil, nil)
		trefs := xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, nil, nil)
		abnSuccs := alGet(abnEdgesM, i)
		succs := xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(alHead(hcaseRefs), alHead(trefs))))
		ecs := xaAppendFast(alTail(hcaseRefs), alTail(trefs))
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr((!((allFmask & 192) == 0)), func() any { return cretP })
			},
		)
		blkSp := alOr(blkCatch, func() any { return (!((allFmask & 1) == 0)) })
		mblk := xaAirRaMkMblkH(i, bname, coldP, handlerP, params, minsts, succs, ecs)
		return xaBeA64MirBlocksLoop(
			blocks,
			alWrap((i + 1)),
			n,
			bmap,
			bpvids,
			vmap,
			vrepM,
			abnEdgesM,
			target,
			allCallerClobs,
			cloSelfVids,
			alCons(mblk, blkAcc),
			alOr(spP, func() any { return blkSp }),
			alOr(catchP, func() any { return blkCatch }),
		)
	}
}

// Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
func xaBeA64AnyHandlerBlkP(blocks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blocks, i)), "handler")) {
		return true
	} else {
		return xaBeA64AnyHandlerBlkP(blocks, alWrap((i + 1)), n)
	}
}

// Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
func xaBeA64BuildMir(airFn any, target any) any {
	blocks := xaAirFnBlocks(airFn)
	nblks := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(airFn)
	vars := xaAirVOrderedVars(airFn)
	vr := xaAirRaBridgeVregsLoop(vars, valtbl, 0, map[any]any{}, map[any]any{}, nil)
	vmap := nth(0, vr)
	vrepM := nth(1, vr)
	vregs := nth(2, vr)
	bmap := xaAirRaBridgeBlkMapLoop(blocks, 0, nblks, map[any]any{})
	bpvids := xaAirRaBridgeBlkParamVidsLoop(blocks, 0, nblks, vmap, nil)
	cloSelfVids := xaBeA64CollectCloSelfBlks(blocks, 0, nblks, vmap, nil)
	abnEdgesM := func() any {
		if ((nblks == 0) || (!(alTruthy(xaBeA64AnyHandlerBlkP(blocks, 0, nblks))))) {
			return map[any]any{}
		} else {
			return xaAirRaBridgeCatchWl(
				xaAirRaQPush(0, alCons(nil, nil)),
				alPut(map[any]any{}, 0, true),
				blocks,
				bmap,
				alPut(map[any]any{}, 0, nil),
				map[any]any{},
			)
		}
	}()
	allCallerClobs := xaAppendFast(xaAirRaTgtScratch(target), xaAirRaTgtFp(target))
	bres := xaBeA64MirBlocksLoop(
		blocks,
		0,
		nblks,
		bmap,
		bpvids,
		vmap,
		vrepM,
		abnEdgesM,
		target,
		allCallerClobs,
		cloSelfVids,
		nil,
		nil,
		nil,
	)
	return []any{
		xaAirRaMkMfn(
			xaAirFnName(airFn),
			vregs,
			nth(0, bres),
			nth(1, bres),
			nth(2, bres),
			xaAirFnAttrs(airFn),
		),
		vmap,
		vrepM,
		bmap,
		cloSelfVids,
	}
}

// Save callee-saved root GPRs into counted GC slots, pairing adjacent slots into `stp-off` when in simm7 range.
func xaBeA64SaveRegsOntoGc(regs any, idx any, st any) any {
	if (regs == nil) {
		return st
	} else {
		rid0 := xaBeA64GprId(alHead(regs))
		off0 := xaBeA64GcSlotOff(idx)
		if pairp(alTail(regs)) {
			rid1 := xaBeA64GprId(alHead(alTail(regs)))
			off1 := xaBeA64GcSlotOff(alWrap((idx + 1)))
			if ((off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
				return xaBeA64SaveRegsOntoGc(
					alTail(alTail(regs)),
					alWrap((idx + 2)),
					xaBeA64Emit([]any{alSym("stp-off"), rid1, rid0, 29, alDiv(off1, 8)}, st),
				)
			} else {
				return xaBeA64SaveRegsOntoGc(
					alTail(regs),
					alWrap((idx + 1)),
					xaBeA64EmitStoreOff(alSym("x"), rid0, 29, off0, 17, st),
				)
			}
		} else {
			return xaBeA64SaveRegsOntoGc(
				alTail(regs),
				alWrap((idx + 1)),
				xaBeA64EmitStoreOff(alSym("x"), rid0, 29, off0, 17, st),
			)
		}
	}
}

// Zero-initialize remaining counted GC slots with tagged nil (`x16 = 7`), pairing adjacent stores via `stp-off`.
func xaBeA64InitNilSlotsLoop(idx any, lim any, st any) any {
	if (idx >= lim) {
		return st
	} else if (alWrap((idx + 1)) < lim) {
		off1 := xaBeA64GcSlotOff(alWrap((idx + 1)))
		if ((off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
			return xaBeA64InitNilSlotsLoop(
				alWrap((idx + 2)),
				lim,
				xaBeA64Emit([]any{alSym("stp-off"), 16, 16, 29, alDiv(off1, 8)}, st),
			)
		} else {
			return xaBeA64InitNilSlotsLoop(
				alWrap((idx + 1)),
				lim,
				xaBeA64EmitStoreOff(alSym("x"), 16, 29, xaBeA64GcSlotOff(idx), 17, st),
			)
		}
	} else {
		return xaBeA64InitNilSlotsLoop(
			alWrap((idx + 1)),
			lim,
			xaBeA64EmitStoreOff(alSym("x"), 16, 29, xaBeA64GcSlotOff(idx), 17, st),
		)
	}
}

// Pair each callee-saved root GPR with its counted GC slot offset (`-16, -24, ...`).
func xaBeA64RootRegOffs(regs any, idx any, acc any) any {
	if (regs == nil) {
		return reverse(acc)
	} else {
		return xaBeA64RootRegOffs(
			alTail(regs),
			alWrap((idx + 1)),
			alCons(alCons(alHead(regs), xaBeA64GcSlotOff(idx)), acc),
		)
	}
}

// Save raw callee-saved GPRs or FPRs to their frame slots, pairing adjacent GPR/FP slots into `stp-off`/`stp-d-off`.
func xaBeA64SaveRawPairs(wk any, pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p0 := alHead(pairs)
		r0 := func() any { if alEq(wk, alSym("d")) { return xaBeA64FprId(alHead(p0)) }; return xaBeA64GprId(alHead(p0)) }()
		off0 := alTail(p0)
		if ((alEq(wk, alSym("x")) || alEq(wk, alSym("d"))) && pairp(alTail(pairs))) {
			p1 := alHead(alTail(pairs))
			r1 := func() any { if alEq(wk, alSym("d")) { return xaBeA64FprId(alHead(p1)) }; return xaBeA64GprId(alHead(p1)) }()
			off1 := alTail(p1)
			pop := func() any { if alEq(wk, alSym("d")) { return alSym("stp-d-off") }; return alSym("stp-off") }()
			if ((off1 == alWrap((off0 - 8))) && (off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
				return xaBeA64SaveRawPairs(
					wk,
					alTail(alTail(pairs)),
					xaBeA64Emit([]any{pop, r1, r0, 29, alDiv(off1, 8)}, st),
				)
			} else {
				return xaBeA64SaveRawPairs(wk, alTail(pairs), xaBeA64EmitStoreOff(wk, r0, 29, off0, 17, st))
			}
		} else {
			return xaBeA64SaveRawPairs(wk, alTail(pairs), xaBeA64EmitStoreOff(wk, r0, 29, off0, 17, st))
		}
	}
}

// Restore callee-saved root GPRs from counted GC slots, pairing adjacent loads into `ldp-off` when safe.
func xaBeA64RestoreRootsCounted(regs any, idx any, st any) any {
	if (regs == nil) {
		return st
	} else {
		rid0 := xaBeA64GprId(alHead(regs))
		off0 := xaBeA64GcSlotOff(idx)
		if pairp(alTail(regs)) {
			rid1 := xaBeA64GprId(alHead(alTail(regs)))
			off1 := xaBeA64GcSlotOff(alWrap((idx + 1)))
			if ((!(rid0 == rid1)) && (off1 >= -512) && (off1 <= 504) && ((off1 & 7) == 0)) {
				return xaBeA64RestoreRootsCounted(
					alTail(alTail(regs)),
					alWrap((idx + 2)),
					xaBeA64Emit([]any{alSym("ldp-off"), rid1, rid0, 29, alDiv(off1, 8)}, st),
				)
			} else {
				return xaBeA64RestoreRootsCounted(
					alTail(regs),
					alWrap((idx + 1)),
					xaBeA64EmitLoadOff(alSym("x"), rid0, 29, off0, 17, st),
				)
			}
		} else {
			return xaBeA64RestoreRootsCounted(
				alTail(regs),
				alWrap((idx + 1)),
				xaBeA64EmitLoadOff(alSym("x"), rid0, 29, off0, 17, st),
			)
		}
	}
}

// Restore raw callee-saved GPRs or FPRs from their frame slots, pairing adjacent GPR/FP loads via `ldp-off`/`ldp-d-off`.
func xaBeA64RestoreRawPairs(wk any, pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p0 := alHead(pairs)
		r0 := func() any { if alEq(wk, alSym("d")) { return xaBeA64FprId(alHead(p0)) }; return xaBeA64GprId(alHead(p0)) }()
		off0 := alTail(p0)
		if ((alEq(wk, alSym("x")) || alEq(wk, alSym("d"))) && pairp(alTail(pairs))) {
			p1 := alHead(alTail(pairs))
			r1 := func() any { if alEq(wk, alSym("d")) { return xaBeA64FprId(alHead(p1)) }; return xaBeA64GprId(alHead(p1)) }()
			off1 := alTail(p1)
			pop := func() any { if alEq(wk, alSym("d")) { return alSym("ldp-d-off") }; return alSym("ldp-off") }()
			if ((!(r0 == r1)) &&
				(off1 == alWrap((off0 - 8))) &&
				(off1 >= -512) &&
				(off1 <= 504) &&
				((off1 & 7) == 0)) {
				return xaBeA64RestoreRawPairs(
					wk,
					alTail(alTail(pairs)),
					xaBeA64Emit([]any{pop, r1, r0, 29, alDiv(off1, 8)}, st),
				)
			} else {
				return xaBeA64RestoreRawPairs(wk, alTail(pairs), xaBeA64EmitLoadOff(wk, r0, 29, off0, 17, st))
			}
		} else {
			return xaBeA64RestoreRawPairs(wk, alTail(pairs), xaBeA64EmitLoadOff(wk, r0, 29, off0, 17, st))
		}
	}
}

// When `(prof-fid N)` is set, increment `xpc_N_c` and record entry `CNTVCT_EL0` counter in the frame.
func xaBeA64EmitProfEntry(fr any, st any) any {
	fid := xaBeA64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		clbl := alCat("xpc_", alStr(fid), "_c")
		poff := xaBeA64FrProfOff(fr)
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 16, clbl}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("ldr-x"), 17, 16, 0}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("add-i"), 17, 17, 1}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("str-x"), 17, 16, 0}, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("mrs-cntvct"), 16}, __th_5)
		return xaBeA64EmitStoreOff(alSym("x"), 16, 29, poff, 17, __th_6)
	}
}

// When `(prof-fid N)` is set, add elapsed `CNTVCT_EL0` ticks since entry into `xpc_N_t`.
func xaBeA64EmitProfExit(fr any, st any) any {
	fid := xaBeA64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		tlbl := alCat("xpc_", alStr(fid), "_t")
		poff := xaBeA64FrProfOff(fr)
		t0 := xaBeA64PickGprTemp(nil)
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-x"), t0, 31, 0}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("mrs-cntvct"), 16}, __th_3)
		__th_5 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, poff, 17, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("sub-r"), 16, 16, t0}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("adr-lbl"), t0, tlbl}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("ldr-x"), 17, t0, 0}, __th_7)
		__th_9 := xaBeA64Emit([]any{alSym("add-r"), 16, 16, 17}, __th_8)
		__th_10 := xaBeA64Emit([]any{alSym("str-x"), 16, t0, 0}, __th_9)
		__th_11 := xaBeA64Emit([]any{alSym("ldr-x"), t0, 31, 0}, __th_10)
		return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_11)
	}
}

// Flatten string/symbol/list entry alias specs into assembly label names.
func xaBeA64CollectEntryNames(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		if stringp(x) {
			return xaBeA64CollectEntryNames(alTail(xs), alCons(x, acc))
		} else if symbolp(x) {
			return xaBeA64CollectEntryNames(alTail(xs), alCons(symbolToString(x), acc))
		} else if pairp(x) {
			if alTruthy(xaAirProperListP(x)) {
				return xaBeA64CollectEntryNames(xaAppendFast(x, alTail(xs)), acc)
			} else {
				return xaBeA64CollectEntryNames(alTail(xs), acc)
			}
		} else {
			return xaBeA64CollectEntryNames(alTail(xs), acc)
		}
	}
}

// Extract additional public entry labels declared via `(entry ...)` function attributes.
func xaBeA64FnEntryAliases(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry") && pairp(alTail(it))) {
			return xaBeA64FnEntryAliases(alTail(attrs), xaBeA64CollectEntryNames(alTail(it), acc))
		} else {
			return xaBeA64FnEntryAliases(alTail(attrs), acc)
		}
	}
}

// Emit label definitions for all extra function entry aliases.
func xaBeA64EmitEntryAliases(aliases any, st any) any {
	if (aliases == nil) {
		return st
	} else {
		return xaBeA64EmitEntryAliases(alTail(aliases), xaBeA64Emit([]any{alSym("lbl"), alHead(aliases)}, st))
	}
}

// Emit `sp -= nbytes` using imm12, shifted imm12 (`sub-i12`), or `imm64 + sub-ext` for large frames.
func xaBeA64SubSp(nbytes any, st any) any {
	if (nbytes <= 0) {
		return st
	} else if (nbytes <= 4095) {
		return xaBeA64Emit([]any{alSym("sub-i"), 31, 31, nbytes}, st)
	} else if ((nbytes <= 16773120) && (alMod(nbytes, 4096) == 0)) {
		return xaBeA64Emit([]any{alSym("sub-i12"), 31, 31, alDiv(nbytes, 4096)}, st)
	} else {
		__th_1 := st
		__th_2 := xaBeA64EmitImm64(16, nbytes, __th_1)
		return xaBeA64Emit([]any{alSym("sub-ext"), 31, 31, 16}, __th_2)
	}
}

// Emit a sandbox fuel decrement on `[x28 + 328]`, trapping to `rt_sandbox_fuel_err` when negative.
func xaBeA64EmitSbFuel(st any) any {
	__th_1 := st
	__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 328}, __th_1)
	__th_3 := xaBeA64Emit([]any{alSym("subs-i"), 16, 16, 1}, __th_2)
	__th_4 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 328}, __th_3)
	return xaBeA64Emit([]any{alSym("bcond"), "lt", "rt_sandbox_fuel_err"}, __th_4)
}

// Emit AArch64 function prologue: entry label(s), `[x28 + 504]` stack guard, optional sandbox fuel check,
// counted/uncounted/frameless `stp x29, x30` setup, `[x29 - 8]` GC header, callee saves, and profiler hook.
func xaBeA64EmitPrologueOpts(fnLbl any, aliases any, noguardP any, fr any, st any) any {
	countedP := xaBeA64FrCountedP(fr)
	framelessP := xaBeA64FrFramelessP(fr)
	nTot := xaBeA64FrNTot(fr)
	savedRoots := xaBeA64FrSavedRoots(fr)
	kRoots := xaListLen(savedRoots)
	totBelow := xaBeA64FrTotBelow(fr)
	sbP := alAnd((!alTruthy(noguardP)), func() any { return xaCmodSandboxP(nth(2, st)) })
	_sbFchk := func() any { if (alTruthy(sbP) && (totBelow > 32768)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	st0 := xaBeA64EmitEntryAliases(aliases, xaBeA64Emit([]any{alSym("lbl"), fnLbl}, st))
	st1a := func() any {
		if alTruthy(noguardP) {
			return st0
		} else {
			__th_1 := st0
			__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 504}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-sp"), 31, 16}, __th_2)
			return xaBeA64Emit([]any{alSym("bcond"), "ls", "rt_sb_stack_err"}, __th_3)
		}
	}()
	st1 := func() any { if alTruthy(sbP) { return xaBeA64EmitSbFuel(st1a) }; return st1a }()
	if alTruthy(framelessP) {
		return st1
	} else {
		hdrN := func() any { if alTruthy(countedP) { return nTot }; return 0 }()
		st2a := func() any {
			__th_1 := st1
			__th_2 := xaBeA64Emit([]any{alSym("stp-pre"), 29, 30, 31, -2}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("mov-rr"), 29, 31}, __th_2)
			return xaBeA64SubSp(totBelow, __th_3)
		}()
		st2 := func() any {
			if (hdrN == 0) {
				return xaBeA64Emit([]any{alSym("stur-x"), 31, 29, -8}, st2a)
			} else {
				__th_1 := st2a
				__th_2 := xaBeA64EmitImm64(16, hdrN, __th_1)
				return xaBeA64Emit([]any{alSym("stur-x"), 16, 29, -8}, __th_2)
			}
		}()
		st3 := func() any {
			if (alTruthy(countedP) && (nTot == kRoots)) {
				return xaBeA64SaveRawPairs(
					alSym("x"),
					xaAppendFast(xaBeA64RootRegOffs(savedRoots, 0, nil), xaBeA64FrSavedRawsave(fr)),
					st2,
				)
			} else if alTruthy(countedP) {
				s3a := xaBeA64SaveRegsOntoGc(savedRoots, 0, st2)
				s3b := func() any {
					__th_1 := s3a
					__th_2 := xaBeA64Emit([]any{alSym("movz"), 16, 7, 0}, __th_1)
					return xaBeA64InitNilSlotsLoop(kRoots, nTot, __th_2)
				}()
				return xaBeA64SaveRawPairs(alSym("x"), xaBeA64FrSavedRawsave(fr), s3b)
			} else {
				return xaBeA64SaveRawPairs(
					alSym("x"),
					xaAppendFast(xaBeA64FrSavedRawOffs(fr), xaBeA64FrSavedRawsave(fr)),
					st2,
				)
			}
		}()
		__th_1 := st3
		__th_2 := xaBeA64SaveRawPairs(alSym("d"), xaBeA64FrSavedFpsave(fr), __th_1)
		return xaBeA64EmitProfEntry(fr, __th_2)
	}
}

// Restore callee-saved GC/raw/FP registers and tear down the AArch64 frame (`mov sp, x29; ldp x29, x30`).
func xaBeA64EmitEpilogue(fr any, st any) any {
	if alTruthy(xaBeA64FrFramelessP(fr)) {
		return st
	} else {
		gprPairs := xaAppendFast(
			func() any { if alTruthy(xaBeA64FrCountedP(fr)) { return xaBeA64RootRegOffs(xaBeA64FrSavedRoots(fr), 0, nil) }; return xaBeA64FrSavedRawOffs(fr) }(),
			xaBeA64FrSavedRawsave(fr),
		)
		__th_1 := st
		__th_2 := xaBeA64RestoreRawPairs(alSym("x"), gprPairs, __th_1)
		__th_3 := xaBeA64RestoreRawPairs(alSym("d"), xaBeA64FrSavedFpsave(fr), __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("mov-rr"), 31, 29}, __th_3)
		return xaBeA64Emit([]any{alSym("ldp-post"), 29, 30, 31, 2}, __th_4)
	}
}

// Bounds-check an overflow parameter/argument slot against the 1024-qword `[x28 + 512..]` buffer.
func xaBeA64ExtraArgSlotOkP(eidx any, rk any) any {
	nq := func() any { if alEq(rk, alSym("simd")) { return 2 }; return 1 }()
	return (alWrap((eidx + nq)) <= 1024)
}

// Split incoming parameters into AAPCS64 register parcopy pairs (8 GPR, 8 FPR) and `[x28 + 512..]` overflow loads.
func xaBeA64EntryParamSplit(params any, gidx any, fidx any, eidx any, locMap any, vmap any, liveM any, target any, regPairs any, extras any) any {
	if (params == nil) {
		if (eidx > 1024) {
			panic(alCat("A64 entry extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
		} else {
			return []any{reverse(regPairs), reverse(extras), (eidx > 0)}
		}
	} else {
		p := alHead(params)
		pname := xaAirVParamName(p)
		pty := xaAirVParamType(p)
		rk := xaAirRaRepKind(xaAirRaNormRep(pty))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		simdP := alEq(rk, alSym("simd"))
		vh := alGet(vmap, pname)
		vid := func() any { if (vh == nil) { return -1 }; return vh }()
		liveP := ((vid >= 0) && alHas(liveM, vid))
		locRaw := func() any { if (!alTruthy(liveP)) { return nil }; return alGet(locMap, vid) }()
		loc := func() any { if ((!(locRaw == nil)) && alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(locRaw))) { return []any{alSym("simd-slot"), nth(1, locRaw)} }; return locRaw }()
		targs := xaAirRaTgtArgs(target)
		tfp := xaAirRaTgtFp(target)
		if alTruthy(fpOrSimd) {
			if (fidx < 8) {
				return xaBeA64EntryParamSplit(
					alTail(params),
					gidx,
					alWrap((fidx + 1)),
					eidx,
					locMap,
					vmap,
					liveM,
					target,
					func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, nth(fidx, tfp)), regPairs) }(),
					extras,
				)
			} else {
				nextEidx := alWrap((eidx + func() any { if alTruthy(simdP) { return 2 }; return 1 }()))
				if (!(alTruthy(xaBeA64ExtraArgSlotOkP(eidx, rk)))) {
					panic(alCat("A64 entry extra-args overflow at slot ", alStr(eidx)))
				} else {
					return xaBeA64EntryParamSplit(
						alTail(params),
						gidx,
						alWrap((fidx + 1)),
						nextEidx,
						locMap,
						vmap,
						liveM,
						target,
						regPairs,
						func() any { if (loc == nil) { return extras }; return alCons([]any{eidx, rk, loc}, extras) }(),
					)
				}
			}
		} else if (gidx < 8) {
			return xaBeA64EntryParamSplit(
				alTail(params),
				alWrap((gidx + 1)),
				fidx,
				eidx,
				locMap,
				vmap,
				liveM,
				target,
				func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, nth(gidx, targs)), regPairs) }(),
				extras,
			)
		} else {
			if (!(alTruthy(xaBeA64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("A64 entry extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeA64EntryParamSplit(
					alTail(params),
					alWrap((gidx + 1)),
					fidx,
					alWrap((eidx + 1)),
					locMap,
					vmap,
					liveM,
					target,
					regPairs,
					func() any { if (loc == nil) { return extras }; return alCons([]any{eidx, rk, loc}, extras) }(),
				)
			}
		}
	}
}

// Load each overflow parameter from `[x28 + 512 + 8*eidx]` into its allocated GPR, FPR, or stack slot.
func xaBeA64LoadExtraParamsLoop(extras any, fr any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeA64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("A64 callee extra-args overflow at slot ", alStr(eidx))) }() }()
		xloc := xaBeA64ResolveLocTyped(nth(2, it), alEq(rk, alSym("simd")), fr)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				if alEq(alHead(xloc), alSym("fpr")) {
					return xaBeA64EmitLoadOff(alSym("q"), alTail(xloc), 28, off, 17, st)
				} else {
					__th_1 := st
					__th_2 := xaBeA64EmitLoadOff(alSym("q"), 30, 28, off, 17, __th_1)
					return xaBeA64StoreFpr(xloc, 30, fr, __th_2)
				}
			} else if alEq(rk, alSym("fp")) {
				if alEq(alHead(xloc), alSym("fpr")) {
					return xaBeA64EmitLoadOff(alSym("d"), alTail(xloc), 28, off, 17, st)
				} else {
					__th_1 := st
					__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, off, 17, __th_1)
					return xaBeA64StoreGpr(xloc, 16, __th_2)
				}
			} else if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeA64EmitLoadOff(alSym("x"), alTail(xloc), 28, off, 17, st)
			} else {
				__th_1 := st
				__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, off, 17, __th_1)
				return xaBeA64StoreGpr(xloc, 16, __th_2)
			}
		}()
		return xaBeA64LoadExtraParamsLoop(alTail(extras), fr, st1)
	}
}

// Load overflow parameters (>8 GPR / >8 FPR) and clear `[x28 + 200]` (`extra-argc`) via XZR store.
func xaBeA64LoadExtraParams(hasExtraP any, extras any, fr any, st any) any {
	if (!alTruthy(hasExtraP)) {
		return st
	} else {
		__th_1 := st
		__th_2 := xaBeA64LoadExtraParamsLoop(extras, fr, __th_1)
		return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 200}, __th_2)
	}
}

// Build entry parcopy pairs capturing closure-self from `x9` for live `l.clo.self` vregs.
func xaBeA64CloSelfPairs(vids any, locMap any, liveM any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(vids)
		liveP := alHas(liveM, vid)
		lh := func() any { if alTruthy(liveP) { return alGet(locMap, vid) }; return nil }()
		return xaBeA64CloSelfPairs(
			alTail(vids),
			locMap,
			liveM,
			func() any { if (lh == nil) { return acc }; return alCons(alCons(lh, "x9"), acc) }(),
		)
	}
}

// Resolve and emit cycle-free entry parameter and `x9` closure-self copies plus overflow parameter loads.
func xaBeA64EmitEntryParams(airFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, st any) any {
	params := xaAirFnParams(airFn)
	liveM := xaBeA64FrLiveM(fr)
	sp := xaBeA64EntryParamSplit(params, 0, 0, 0, locMap, vmap, liveM, target, nil, nil)
	cloPairs := xaBeA64CloSelfPairs(cloSelfVids, locMap, liveM, nil)
	regPairs := xaAppendFast(nth(0, sp), cloPairs)
	extras := nth(1, sp)
	hasExtraP := nth(2, sp)
	movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "x16") }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("A64 entry parcopy error: ", nth(1, movs)))
	} else {
		st1 := xaBeA64EmitParcopyMovs(movs, fr, st)
		return xaBeA64LoadExtraParams(hasExtraP, extras, fr, st1)
	}
}

// Width wrapping on GPR
// Narrow and sign- or zero-extend a GPR via `sbfm`/`ubfm`/`and-bm` for i8, i16, i32, and b1 widths.
func xaBeA64WrapRegWidth(reg any, wty any, signedP any, st any) any {
	if alEqual(wty, "i8") {
		return xaBeA64Emit(
			[]any{
				func() any { if alTruthy(signedP) { return alSym("sbfm") }; return alSym("ubfm") }(),
				reg,
				reg,
				0,
				7,
			},
			st,
		)
	} else if alEqual(wty, "i16") {
		return xaBeA64Emit(
			[]any{
				func() any { if alTruthy(signedP) { return alSym("sbfm") }; return alSym("ubfm") }(),
				reg,
				reg,
				0,
				15,
			},
			st,
		)
	} else if alEqual(wty, "i32") {
		return xaBeA64Emit(
			[]any{
				func() any { if alTruthy(signedP) { return alSym("sbfm") }; return alSym("ubfm") }(),
				reg,
				reg,
				0,
				31,
			},
			st,
		)
	} else if alEqual(wty, "b1") {
		return xaBeA64Emit([]any{alSym("and-bm"), reg, reg, 0, 0}, st)
	} else {
		return st
	}
}

// Helper for 3-address GPR ALU
// Lower 3-address GPR ALU ops (`l.add/sub/mul/and/or/xor`), exploiting commuted immediates,
// 12-bit/shifted ADD/SUB immediates, and ARMv8 logical bitmask encodings before falling back to register ops.
func xaBeA64EmitAluGpr(rrOp any, kind any, dstXloc any, opA any, opB any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	swapP := (alEq(xaAirVOpTag(opA), alSym("imm-i")) &&
		(!(alEq(xaAirVOpTag(opB), alSym("imm-i")))) &&
		(alEq(kind, alSym("add")) ||
			alEq(kind, alSym("and")) ||
			alEq(kind, alSym("or")) ||
			alEq(kind, alSym("xor"))))
	lhs := func() any { if alTruthy(swapP) { return opB }; return opA }()
	rhs := func() any { if alTruthy(swapP) { return opA }; return opB }()
	lVarP := alEq(xaAirVOpTag(lhs), alSym("var"))
	rVarP := alEq(xaAirVOpTag(rhs), alSym("var"))
	lXloc := func() any { if alTruthy(lVarP) { return xaBeA64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr) }; return nil }()
	rXloc := func() any { if alTruthy(rVarP) { return xaBeA64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr) }; return nil }()
	dg := xaBeA64OpGprId(dstXloc)
	lg := func() any { if alTruthy(lVarP) { return xaBeA64OpGprId(lXloc) }; return -1 }()
	rg := func() any { if alTruthy(rVarP) { return xaBeA64OpGprId(rXloc) }; return -1 }()
	rImmP := alEq(xaAirVOpTag(rhs), alSym("imm-i"))
	rImm := func() any { if alTruthy(rImmP) { return xaAirVOpArg1(rhs) }; return 0 }()
	isAddsub := (alEq(kind, alSym("add")) || alEq(kind, alSym("sub")))
	asImm := func() any {
		if (!(alTruthy(rImmP) && alTruthy(isAddsub))) {
			return nil
		} else if ((rImm >= 0) && (rImm <= 4095)) {
			return alCons(func() any { if alEq(kind, alSym("add")) { return alSym("add-i") }; return alSym("sub-i") }(), rImm)
		} else if ((rImm < 0) && (rImm >= -4095)) {
			return alCons(func() any { if alEq(kind, alSym("add")) { return alSym("sub-i") }; return alSym("add-i") }(), (0 - rImm))
		} else if ((rImm > 0) && (rImm <= 16773120) && (alMod(rImm, 4096) == 0)) {
			return alCons(func() any { if alEq(kind, alSym("add")) { return alSym("add-i12") }; return alSym("sub-i12") }(), alDiv(rImm, 4096))
		} else if ((rImm < 0) && (rImm >= -16773120) && (alMod((0 - rImm), 4096) == 0)) {
			return alCons(func() any { if alEq(kind, alSym("add")) { return alSym("sub-i12") }; return alSym("add-i12") }(), alDiv((0 - rImm), 4096))
		} else {
			return nil
		}
	}()
	bm := func() any {
		if (alTruthy(rImmP) &&
			(alEq(kind, alSym("and")) || alEq(kind, alSym("or")) || alEq(kind, alSym("xor")))) {
			return xaBeA64EncodeBitmask(rImm)
		} else {
			return nil
		}
	}()
	rD := func() any { if (dg >= 0) { return dg }; return 16 }()
	if (alEq(kind, alSym("sub")) &&
		alEq(xaAirVOpTag(lhs), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(lhs), 0)) {
		rb := func() any { if (rg >= 0) { return rg }; return rD }()
		__th_1 := func() any { if (rg >= 0) { return st }; return xaBeA64LoadOpGpr(rhs, rD, locMap, vmap, fr, nil, dataMap, st) }()
		__th_2 := xaBeA64Emit([]any{alSym("neg-r"), rD, rb}, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, dty, true, __th_2)
		return xaBeA64StoreGpr(dstXloc, rD, __th_3)
	} else if (alTruthy(isAddsub) &&
		alTruthy(rImmP) &&
		alEqual(rImm, 0) &&
		(!(alEqual(dty, "i8") || alEqual(dty, "i16") || alEqual(dty, "i32") || alEqual(dty, "b1")))) {
		return xaBeA64MoveOpToXloc(dstXloc, lhs, locMap, vmap, fr, nil, dataMap, st)
	} else if (!(asImm == nil)) {
		ra := func() any { if (lg >= 0) { return lg }; return 16 }()
		__th_1 := func() any { if (lg >= 0) { return st }; return xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, nil, dataMap, st) }()
		__th_2 := xaBeA64Emit([]any{alHead(asImm), rD, ra, alTail(asImm)}, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, dty, true, __th_2)
		return xaBeA64StoreGpr(dstXloc, rD, __th_3)
	} else if (!(bm == nil)) {
		ra := func() any { if (lg >= 0) { return lg }; return 16 }()
		baseBm := func() any {
			__xar_case_k := kind
			switch __xar_case_k {
			case alSym("and"):
				return alSym("and-bm")
			case alSym("or"):
				return alSym("orr-bm")
			default:
				return alSym("eor-bm")
			}
		}()
		bmOp := func() any { if (nth(0, bm) == 1) { return baseBm }; return xaBeA64Bm0Op(baseBm) }()
		__th_1 := func() any { if (lg >= 0) { return st }; return xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, nil, dataMap, st) }()
		__th_2 := xaBeA64Emit([]any{bmOp, rD, ra, nth(1, bm), nth(2, bm)}, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, dty, true, __th_2)
		return xaBeA64StoreGpr(dstXloc, rD, __th_3)
	} else if ((lg >= 0) && (rg >= 0)) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{rrOp, rD, lg, rg}, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, dty, true, __th_2)
		return xaBeA64StoreGpr(dstXloc, rD, __th_3)
	} else if (lg >= 0) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(rhs, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{rrOp, rD, lg, 16}, __th_2)
		__th_4 := xaBeA64WrapRegWidth(rD, dty, true, __th_3)
		return xaBeA64StoreGpr(dstXloc, rD, __th_4)
	} else if (rg >= 0) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(lhs, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{rrOp, rD, 16, rg}, __th_2)
		__th_4 := xaBeA64WrapRegWidth(rD, dty, true, __th_3)
		return xaBeA64StoreGpr(dstXloc, rD, __th_4)
	} else {
		t0 := xaBeA64PickGprTemp(func() any { if (dg >= 0) { return []any{dg} }; return nil }())
		tmp0 := xaBeA64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, __th_1)
		__th_3 := xaBeA64LoadOpGpr(lhs, t0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeA64LoadOpGpr(rhs, 16, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeA64Emit([]any{rrOp, rD, t0, 16}, __th_4)
		__th_6 := xaBeA64WrapRegWidth(rD, dty, true, __th_5)
		__th_7 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, __th_6)
		return xaBeA64StoreGpr(dstXloc, rD, __th_7)
	}
}

// Overflow & Carry arithmetic: sets res_dst and NZCV; optionally materializes flag_dst
func xaBeA64EmitAluOvfCore(opKind any, dRes any, dFlag any, matFlagP any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeA64OpGprId(dRes)
	fg := func() any { if alTruthy(matFlagP) { return xaBeA64OpGprId(dFlag) }; return 0 }()
	isMul := alEq(opKind, alSym("mul-ovf"))
	commP := ((alEq(opKind, alSym("add-ovf")) || alEq(opKind, alSym("add-c"))) &&
		alEq(xaAirVOpTag(opA), alSym("imm-i")) &&
		(!(alEq(xaAirVOpTag(opB), alSym("imm-i")))))
	lhs := func() any { if alTruthy(commP) { return opB }; return opA }()
	rhs := func() any { if alTruthy(commP) { return opA }; return opB }()
	aVarP := alEq(xaAirVOpTag(lhs), alSym("var"))
	bVarP := alEq(xaAirVOpTag(rhs), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeA64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeA64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeA64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(bXloc) }; return -1 }()
	cc := func() any {
		__xar_case_k := opKind
		switch __xar_case_k {
		case alSym("add-ovf"), alSym("sub-ovf"):
			return "vs"
		case alSym("add-c"):
			return "cs"
		case alSym("sub-c"):
			return "cc"
		default:
			return "ne"
		}
	}()
	if (!alTruthy(isMul)) {
		isAdd := (alEq(opKind, alSym("add-ovf")) || alEq(opKind, alSym("add-c")))
		isOvf := (alEq(opKind, alSym("add-ovf")) || alEq(opKind, alSym("sub-ovf")))
		bImmP := alEq(xaAirVOpTag(rhs), alSym("imm-i"))
		bImm := func() any { if alTruthy(bImmP) { return xaAirVOpArg1(rhs) }; return 0 }()
		immPair := func() any {
			if (!alTruthy(bImmP)) {
				return nil
			} else if ((bImm >= 0) && (bImm <= 4095)) {
				return alCons(func() any { if alTruthy(isAdd) { return alSym("adds-i") }; return alSym("subs-i") }(), bImm)
			} else if (alTruthy(isOvf) && (bImm < 0) && (bImm >= -4095)) {
				return alCons(func() any { if alEq(opKind, alSym("add-ovf")) { return alSym("subs-i") }; return alSym("adds-i") }(), (0 - bImm))
			} else {
				return nil
			}
		}()
		rrOp := func() any { if alTruthy(isAdd) { return alSym("adds-r") }; return alSym("subs-r") }()
		rRes := func() any { if (dg >= 0) { return dg }; return 16 }()
		st1 := func() any {
			if (!(immPair == nil)) {
				ra := func() any { if (ag >= 0) { return ag }; return 16 }()
				__th_1 := func() any { if (ag >= 0) { return st }; return xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, nil, dataMap, st) }()
				return xaBeA64Emit([]any{alHead(immPair), rRes, ra, alTail(immPair)}, __th_1)
			} else if ((ag >= 0) && (bg >= 0)) {
				return xaBeA64Emit([]any{rrOp, rRes, ag, bg}, st)
			} else if (ag >= 0) {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(rhs, 16, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeA64Emit([]any{rrOp, rRes, ag, 16}, __th_2)
			} else if (bg >= 0) {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(lhs, 16, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeA64Emit([]any{rrOp, rRes, 16, bg}, __th_2)
			} else {
				t0 := xaBeA64PickGprTemp(func() any { if (dg >= 0) { return []any{dg} }; return nil }())
				tmp0 := xaBeA64FrTmp0(fr)
				__th_1 := st
				__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, __th_1)
				__th_3 := xaBeA64LoadOpGpr(lhs, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeA64LoadOpGpr(rhs, 16, locMap, vmap, fr, nil, dataMap, __th_3)
				__th_5 := xaBeA64Emit([]any{rrOp, rRes, t0, 16}, __th_4)
				return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, __th_5)
			}
		}()
		st2 := func() any { if (dg < 0) { return xaBeA64StoreGpr(dRes, rRes, st1) }; return st1 }()
		st3 := func() any {
			if (!alTruthy(matFlagP)) {
				return st2
			} else {
				rFlg := func() any { if (fg >= 0) { return fg }; return 16 }()
				__th_1 := st2
				__th_2 := xaBeA64Emit([]any{alSym("cset"), rFlg, cc}, __th_1)
				return xaBeA64StoreGpr(dFlag, rFlg, __th_2)
			}
		}()
		return alCons(cc, st3)
	} else {
		tmp0 := xaBeA64FrTmp0(fr)
		tmp1 := xaBeA64FrTmp1(fr)
		forb0 := func() any {
			f0 := func() any { if (bg >= 0) { return []any{bg} }; return nil }()
			if (dg >= 0) {
				return alCons(dg, f0)
			} else {
				return f0
			}
		}()
		t0 := func() any { if (ag >= 0) { return ag }; return xaBeA64PickGprTemp(forb0) }()
		forb1 := func() any { if (dg >= 0) { return []any{t0, dg} }; return []any{t0} }()
		t1 := func() any { if (bg >= 0) { return bg }; return xaBeA64PickGprTemp(forb1) }()
		saveT0 := (ag < 0)
		saveT1 := ((bg < 0) && (!(t1 == t0)))
		rRes := func() any { if (dg >= 0) { return dg }; return 17 }()
		s0 := func() any { if alTruthy(saveT0) { return xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, st) }; return st }()
		s1 := func() any { if alTruthy(saveT1) { return xaBeA64EmitStoreOff(alSym("x"), t1, 29, tmp1, 17, s0) }; return s0 }()
		s2 := func() any { if alTruthy(saveT0) { return xaBeA64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, s1) }; return s1 }()
		s3 := func() any { if (bg < 0) { return xaBeA64LoadOpGpr(opB, t1, locMap, vmap, fr, nil, dataMap, s2) }; return s2 }()
		s4 := func() any {
			__th_1 := s3
			__th_2 := xaBeA64Emit([]any{alSym("smulh"), 16, t0, t1}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("mul"), rRes, t0, t1}, __th_2)
			return xaBeA64Emit([]any{alSym("cmp-r-asr63"), 16, rRes}, __th_3)
		}()
		s5 := func() any { if alTruthy(saveT1) { return xaBeA64EmitLoadOff(alSym("x"), t1, 29, tmp1, 17, s4) }; return s4 }()
		s6 := func() any { if alTruthy(saveT0) { return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, s5) }; return s5 }()
		s7 := func() any { if (dg < 0) { return xaBeA64StoreGpr(dRes, rRes, s6) }; return s6 }()
		s8 := func() any {
			if (!alTruthy(matFlagP)) {
				return s7
			} else {
				rFlg := func() any { if (fg >= 0) { return fg }; return 16 }()
				__th_1 := s7
				__th_2 := xaBeA64Emit([]any{alSym("cset"), rFlg, "ne"}, __th_1)
				return xaBeA64StoreGpr(dFlag, rFlg, __th_2)
			}
		}()
		return alCons("ne", s8)
	}
}

// Reverse an AArch64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
func xaBeA64SwapCc(cc any) any {
	if alEqual(cc, "eq") {
		return "eq"
	} else if alEqual(cc, "ne") {
		return "ne"
	} else if alEqual(cc, "lt") {
		return "gt"
	} else if alEqual(cc, "gt") {
		return "lt"
	} else if alEqual(cc, "le") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "le"
	} else if (alEqual(cc, "lo") || alEqual(cc, "cc")) {
		return "hi"
	} else if alEqual(cc, "hi") {
		return "lo"
	} else if alEqual(cc, "ls") {
		return "hs"
	} else if (alEqual(cc, "hs") || alEqual(cc, "cs")) {
		return "ls"
	} else {
		return nil
	}
}

// Emit integer comparison into NZCV flags, swapping operands to fold a 12-bit LHS immediate, returning `(eff-cc . st)`.
func xaBeA64EmitCmpFlagsCc(cc0 any, forbid any, opA0 any, opB0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	aImm0 := func() any { if alEq(xaAirVOpTag(opA0), alSym("imm-i")) { return xaAirVOpArg1(opA0) }; return nil }()
	swapCc := func() any {
		if ((!(cc0 == nil)) &&
			(!(aImm0 == nil)) &&
			numberp(aImm0) &&
			(!f64p(aImm0)) &&
			(aImm0 >= -4095) &&
			(aImm0 <= 4095) &&
			alEq(xaAirVOpTag(opB0), alSym("var"))) {
			return xaBeA64SwapCc(cc0)
		} else {
			return nil
		}
	}()
	cc := func() any { if (swapCc == nil) { return cc0 }; return swapCc }()
	opA := func() any { if (swapCc == nil) { return opA0 }; return opB0 }()
	opB := func() any { if (swapCc == nil) { return opB0 }; return opA0 }()
	st1 := xaBeA64EmitCmpFlags(forbid, opA, opB, locMap, vmap, fr, dataMap, st)
	return alCons(cc, st1)
}

// Emit an integer comparison (`cmp-i`, `cmn-i`, or `cmp-r`) into NZCV flags without clobbering live vregs.
func xaBeA64EmitCmpFlags(forbid any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeA64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(bXloc) }; return -1 }()
	bImmP := alEq(xaAirVOpTag(opB), alSym("imm-i"))
	bImm := func() any { if alTruthy(bImmP) { return xaAirVOpArg1(opB) }; return 0 }()
	if ((ag >= 0) && alTruthy(bImmP) && (bImm >= 0) && (bImm <= 4095)) {
		return xaBeA64Emit([]any{alSym("cmp-i"), ag, bImm}, st)
	} else if ((ag >= 0) && alTruthy(bImmP) && (bImm < 0) && (bImm >= -4095)) {
		return xaBeA64Emit([]any{alSym("cmn-i"), ag, (0 - bImm)}, st)
	} else if ((ag >= 0) && (bg >= 0)) {
		return xaBeA64Emit([]any{alSym("cmp-r"), ag, bg}, st)
	} else if (ag >= 0) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opB, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("cmp-r"), ag, 16}, __th_2)
	} else if (alTruthy(bImmP) && (bImm >= 0) && (bImm <= 4095)) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("cmp-i"), 16, bImm}, __th_2)
	} else if (alTruthy(bImmP) && (bImm < 0) && (bImm >= -4095)) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("cmn-i"), 16, (0 - bImm)}, __th_2)
	} else if (bg >= 0) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("cmp-r"), 16, bg}, __th_2)
	} else {
		t0 := xaBeA64PickGprTemp(forbid)
		tmp0 := xaBeA64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, __th_1)
		__th_3 := xaBeA64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeA64LoadOpGpr(opB, 16, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("cmp-r"), t0, 16}, __th_4)
		return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, __th_5)
	}
}

// Emit an integer comparison and materialize a 0/1 boolean via `cset`.
func xaBeA64EmitCmpB1(cc any, dXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeA64OpGprId(dXloc)
	cres := xaBeA64EmitCmpFlagsCc(
		cc,
		func() any { if (dg >= 0) { return []any{dg} }; return nil }(),
		opA,
		opB,
		locMap,
		vmap,
		fr,
		dataMap,
		st,
	)
	effCc := alHead(cres)
	st1 := alTail(cres)
	rD := func() any { if (dg >= 0) { return dg }; return 16 }()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{alSym("cset"), rD, effCc}, __th_1)
	return xaBeA64StoreGpr(dXloc, rD, __th_2)
}

// Lower shifts with direct GPR sources when no input width normalization is needed.
func xaBeA64EmitShift(skind any, dty any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeA64OpGprId(dstXloc)
	rD := func() any { if (dg >= 0) { return dg }; return 16 }()
	isShr := alEqual(skind, "shr")
	isSar := alEqual(skind, "sar")
	sub64Rshift := alAnd(
		alOr(isShr, func() any { return isSar }),
		func() any {
			return (alEqual(dty, "i8") || alEqual(dty, "i16") || alEqual(dty, "i32"))
		},
	)
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	ag := func() any { if alTruthy(aVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) }; return -1 }()
	if alEq(xaAirVOpTag(opB), alSym("imm-i")) {
		cnt := alMod(xaAirVOpArg1(opB), 64)
		direct := ((ag >= 0) && (!alTruthy(sub64Rshift)) && (cnt > 0))
		ra := func() any { if alTruthy(direct) { return ag }; return rD }()
		s0 := func() any { if alTruthy(direct) { return st }; return xaBeA64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st) }()
		s1 := func() any { if alTruthy(sub64Rshift) { return xaBeA64WrapRegWidth(rD, dty, isSar, s0) }; return s0 }()
		s2 := func() any {
			if (cnt == 0) {
				return s1
			} else if alEqual(skind, "shl") {
				return xaBeA64Emit([]any{alSym("ubfm"), rD, ra, alWrap((64 - cnt)), alWrap((63 - cnt))}, s1)
			} else if alTruthy(isShr) {
				return xaBeA64Emit([]any{alSym("ubfm"), rD, ra, cnt, 63}, s1)
			} else {
				return xaBeA64Emit([]any{alSym("sbfm"), rD, ra, cnt, 63}, s1)
			}
		}()
		__th_1 := s2
		__th_2 := xaBeA64WrapRegWidth(rD, dty, true, __th_1)
		return xaBeA64StoreGpr(dstXloc, rD, __th_2)
	} else {
		vop := func() any {
			if alEqual(skind, "shl") {
				return alSym("lslv")
			} else if alTruthy(isShr) {
				return alSym("lsrv")
			} else {
				return alSym("asrv")
			}
		}()
		rb := func() any { if (bg >= 0) { return bg }; return 17 }()
		s0 := func() any { if (bg < 0) { return xaBeA64LoadOpGpr(opB, 17, locMap, vmap, fr, nil, dataMap, st) }; return st }()
		ra := func() any {
			if alTruthy(sub64Rshift) {
				return 16
			} else if (ag >= 0) {
				return ag
			} else {
				return 16
			}
		}()
		s1 := func() any {
			if alTruthy(sub64Rshift) {
				__th_1 := s0
				__th_2 := xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeA64WrapRegWidth(16, dty, isSar, __th_2)
			} else if (ag < 0) {
				return xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, s0)
			} else {
				return s0
			}
		}()
		s2 := func() any {
			__th_1 := s1
			__th_2 := xaBeA64Emit([]any{vop, rD, ra, rb}, __th_1)
			return xaBeA64WrapRegWidth(rD, dty, true, __th_2)
		}()
		return xaBeA64StoreGpr(dstXloc, rD, s2)
	}
}

// Signed/unsigned div/rem (AArch64 sdiv handles INT64_MIN/-1 -> INT64_MIN directly; must guard div0!)
func xaBeA64EmitDivrem(opstr any, d0Ty any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	signedP := (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem"))
	remP := (alEqual(opstr, "l.srem") || alEqual(opstr, "l.urem"))
	wty := alStr(d0Ty)
	dg := xaBeA64OpGprId(dstXloc)
	ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
	bg := func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) }; return -1 }()
	needT0 := alOr(remP, func() any { return ((ag < 0) || (bg < 0)) })
	forb := func() any {
		f0 := func() any { if (dg >= 0) { return []any{dg} }; return nil }()
		f1 := func() any { if (ag >= 0) { return alCons(ag, f0) }; return f0 }()
		if (bg >= 0) {
			return alCons(bg, f1)
		} else {
			return f1
		}
	}()
	t0 := xaBeA64PickGprTemp(forb)
	t1 := xaBeA64PickGprTemp(alCons(t0, forb))
	tmp0 := xaBeA64FrTmp0(fr)
	tmp1 := xaBeA64FrTmp1(fr)
	ra := func() any { if ((ag >= 0) && (!(alEqual(wty, "i8") || alEqual(wty, "i16") || alEqual(wty, "i32")))) { return ag }; return t0 }()
	rb := func() any { if ((bg >= 0) && (!(alEqual(wty, "i8") || alEqual(wty, "i16") || alEqual(wty, "i32")))) { return bg }; return t1 }()
	saveT0 := (!(ra == ag))
	saveT1 := (!(rb == bg))
	rD := func() any { if (dg >= 0) { return dg }; return 16 }()
	s0 := func() any { if alTruthy(saveT0) { return xaBeA64EmitStoreOff(alSym("x"), ra, 29, tmp0, 17, st) }; return st }()
	s1 := func() any { if alTruthy(saveT1) { return xaBeA64EmitStoreOff(alSym("x"), rb, 29, tmp1, 17, s0) }; return s0 }()
	s2 := func() any {
		if alTruthy(saveT0) {
			__th_1 := s1
			__th_2 := xaBeA64LoadOpGpr(opA, ra, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64WrapRegWidth(ra, wty, signedP, __th_2)
		} else {
			return s1
		}
	}()
	s3 := func() any {
		if alTruthy(saveT1) {
			__th_1 := s2
			__th_2 := xaBeA64LoadOpGpr(opB, rb, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64WrapRegWidth(rb, wty, signedP, __th_2)
		} else {
			return s2
		}
	}()
	divOp := func() any { if alTruthy(signedP) { return alSym("sdiv") }; return alSym("udiv") }()
	lzR := xaBeA64NewLbl(".La_divz_", s3)
	ldivz := alHead(lzR)
	s4 := func() any {
		__th_1 := alTail(lzR)
		__th_2 := xaBeA64Emit([]any{alSym("cbz"), rb, ldivz}, __th_1)
		__th_3 := xaBeA64EmitCold([]any{alSym("lbl"), ldivz}, __th_2)
		return xaBeA64EmitTrapCallCold("rt_div_zero", fr, __th_3)
	}()
	s5 := func() any {
		if alTruthy(remP) {
			__th_1 := s4
			__th_2 := xaBeA64Emit([]any{divOp, 16, ra, rb}, __th_1)
			return xaBeA64Emit([]any{alSym("msub"), rD, 16, rb, ra}, __th_2)
		} else {
			return xaBeA64Emit([]any{divOp, rD, ra, rb}, s4)
		}
	}()
	s6 := xaBeA64WrapRegWidth(rD, wty, true, s5)
	s7 := func() any { if (alTruthy(saveT1) && (!(rb == rD))) { return xaBeA64EmitLoadOff(alSym("x"), rb, 29, tmp1, 17, s6) }; return s6 }()
	s8 := func() any { if (alTruthy(saveT0) && (!(ra == rD))) { return xaBeA64EmitLoadOff(alSym("x"), ra, 29, tmp0, 17, s7) }; return s7 }()
	return xaBeA64StoreGpr(dstXloc, rD, s8)
}

// Compute effective address (base + off) into `addr-reg` (never clobbers addr-reg before reading base/off)
func xaBeA64EmitAddrAdd(addrReg any, opBase any, opOff any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(bXloc) }; return -1 }()
	offImmP := alEq(xaAirVOpTag(opOff), alSym("imm-i"))
	immOff := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
	if ((bg >= 0) && alTruthy(offImmP)) {
		return xaBeA64EmitAddOff(
			addrReg,
			bg,
			immOff,
			func() any { if (addrReg == 17) { return 16 }; return 17 }(),
			st,
		)
	} else if alTruthy(offImmP) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64EmitAddOff(
			addrReg,
			addrReg,
			immOff,
			func() any { if (addrReg == 17) { return 16 }; return 17 }(),
			__th_2,
		)
	} else {
		oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
		og := func() any { if alTruthy(oVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
		if (alTruthy(oVarP) && (og >= 0) && (!(og == addrReg))) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("add-r"), addrReg, addrReg, og}, __th_2)
		} else {
			t0 := xaBeA64PickGprTemp(func() any { if (bg >= 0) { return []any{addrReg, bg} }; return []any{addrReg} }())
			tmp2 := xaBeA64FrTmp2(fr)
			__th_1 := st
			__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp2, 17, __th_1)
			__th_3 := xaBeA64LoadOpGpr(opOff, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("add-r"), addrReg, addrReg, t0}, __th_4)
			return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp2, 17, __th_5)
		}
	}
}

// Load a typed value (f64/f32/b1/i8/i16/i32/i64/val) from `[base + disp]` with sign extension or b1 normalization.
func xaBeA64LoadFromMem(dstXloc any, ty any, baseReg any, disp any, fr any, st any) any {
	if alEqual(ty, "f64") {
		dx := xaBeA64OpFprId(dstXloc)
		if (dx >= 0) {
			return xaBeA64EmitLoadOff(alSym("d"), dx, baseReg, disp, 17, st)
		} else {
			__th_1 := st
			__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, baseReg, disp, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, 16, __th_2)
		}
	} else if alEqual(ty, "f32") {
		dx := xaBeA64OpFprId(dstXloc)
		if (dx >= 0) {
			return xaBeA64EmitLoadOff(alSym("s"), dx, baseReg, disp, 17, st)
		} else {
			__th_1 := st
			__th_2 := xaBeA64EmitLoadOff(alSym("w"), 16, baseReg, disp, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, 16, __th_2)
		}
	} else if alEqual(ty, "b1") {
		dg := xaBeA64OpGprId(dstXloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64EmitLoadOff(alSym("b"), rd, baseReg, disp, 17, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), rd, 0}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("cset"), rd, "ne"}, __th_3)
		return xaBeA64StoreGpr(dstXloc, rd, __th_4)
	} else if (alEqual(ty, "i8") || alEqual(ty, "i16") || alEqual(ty, "i32")) {
		dg := xaBeA64OpGprId(dstXloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		wk := func() any {
			if alEqual(ty, "i8") {
				return alSym("sb")
			} else if alEqual(ty, "i16") {
				return alSym("sh")
			} else {
				return alSym("sw")
			}
		}()
		__th_1 := st
		__th_2 := xaBeA64EmitLoadOff(wk, rd, baseReg, disp, 17, __th_1)
		return xaBeA64StoreGpr(dstXloc, rd, __th_2)
	} else {
		dg := xaBeA64OpGprId(dstXloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64EmitLoadOff(alSym("x"), rd, baseReg, disp, 17, __th_1)
		return xaBeA64StoreGpr(dstXloc, rd, __th_2)
	}
}

// Lower `l.load*`: emits zero-offset `ldar-*` for acquire/SC atomics, direct `[base + disp]`, or computed address.
func xaBeA64EmitLoadEx(dstXloc any, args any, dty any, atomP any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(bXloc) }; return -1 }()
	offImmP := alEq(xaAirVOpTag(opOff), alSym("imm-i"))
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	if alTruthy(atomP) {
		dg := xaBeA64OpGprId(dstXloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		ldarOp := func() any {
			if (alEqual(mty, "b1") || alEqual(mty, "i8")) {
				return alSym("ldar-b")
			} else if alEqual(mty, "i16") {
				return alSym("ldar-h")
			} else if (alEqual(mty, "i32") || alEqual(mty, "f32")) {
				return alSym("ldar-w")
			} else {
				return alSym("ldar-x")
			}
		}()
		s1 := func() any {
			__th_1 := st
			__th_2 := xaBeA64EmitAddrAdd(16, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64Emit([]any{ldarOp, rd, 16}, __th_2)
		}()
		s2 := func() any {
			if alEqual(mty, "b1") {
				__th_1 := s1
				__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), rd, 0}, __th_1)
				return xaBeA64Emit([]any{alSym("cset"), rd, "ne"}, __th_2)
			} else if ((!alTruthy(zextP)) && (alEqual(mty, "i8") || alEqual(mty, "i16") || alEqual(mty, "i32"))) {
				return xaBeA64WrapRegWidth(rd, mty, true, s1)
			} else {
				return s1
			}
		}()
		return xaBeA64StoreGpr(dstXloc, rd, s2)
	} else if ((bg >= 0) && alTruthy(offImmP)) {
		disp := xaAirVOpArg1(opOff)
		if (alTruthy(zextP) && (alEqual(mty, "i8") || alEqual(mty, "i16") || alEqual(mty, "i32"))) {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			wk := func() any {
				if alEqual(mty, "i8") {
					return alSym("b")
				} else if alEqual(mty, "i16") {
					return alSym("h")
				} else {
					return alSym("w")
				}
			}()
			__th_1 := st
			__th_2 := xaBeA64EmitLoadOff(wk, rd, bg, disp, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		} else {
			return xaBeA64LoadFromMem(dstXloc, mty, bg, disp, fr, st)
		}
	} else if alTruthy(offImmP) {
		disp := xaAirVOpArg1(opOff)
		s1 := xaBeA64LoadOpGpr(opBase, 16, locMap, vmap, fr, nil, dataMap, st)
		if (alTruthy(zextP) && (alEqual(mty, "i8") || alEqual(mty, "i16") || alEqual(mty, "i32"))) {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			wk := func() any {
				if alEqual(mty, "i8") {
					return alSym("b")
				} else if alEqual(mty, "i16") {
					return alSym("h")
				} else {
					return alSym("w")
				}
			}()
			__th_1 := s1
			__th_2 := xaBeA64EmitLoadOff(wk, rd, 16, disp, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		} else {
			return xaBeA64LoadFromMem(dstXloc, mty, 16, disp, fr, s1)
		}
	} else if alTruthy(xaBeA64RegOffRegsOkP(bg, og)) {
		if (alEqual(mty, "f64") || alEqual(mty, "f32")) {
			dx := xaBeA64OpFprId(dstXloc)
			fop := func() any { if alEqual(mty, "f64") { return alSym("ldr-rd") }; return alSym("ldr-rs") }()
			gop := func() any { if alEqual(mty, "f64") { return alSym("ldr-rx") }; return alSym("ldr-rw") }()
			if (dx >= 0) {
				return xaBeA64Emit([]any{fop, dx, bg, og, 0}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{gop, 16, bg, og, 0}, __th_1)
				return xaBeA64StoreGpr(dstXloc, 16, __th_2)
			}
		} else if alEqual(mty, "b1") {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("ldr-rb"), rd, bg, og, 0}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), rd, 0}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("cset"), rd, "ne"}, __th_3)
			return xaBeA64StoreGpr(dstXloc, rd, __th_4)
		} else {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			lop := func() any {
				if alEqual(mty, "i8") {
					if alTruthy(zextP) {
						return alSym("ldr-rb")
					} else {
						return alSym("ldrsb-rx")
					}
				} else if alEqual(mty, "i16") {
					if alTruthy(zextP) {
						return alSym("ldr-rh")
					} else {
						return alSym("ldrsh-rx")
					}
				} else if alEqual(mty, "i32") {
					if alTruthy(zextP) {
						return alSym("ldr-rw")
					} else {
						return alSym("ldrsw-rx")
					}
				} else {
					return alSym("ldr-rx")
				}
			}()
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{lop, rd, bg, og, 0}, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		}
	} else {
		s1 := xaBeA64EmitAddrAdd(16, opBase, opOff, locMap, vmap, fr, dataMap, st)
		if (alTruthy(zextP) && (alEqual(mty, "i8") || alEqual(mty, "i16") || alEqual(mty, "i32"))) {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			wk := func() any {
				if alEqual(mty, "i8") {
					return alSym("b")
				} else if alEqual(mty, "i16") {
					return alSym("h")
				} else {
					return alSym("w")
				}
			}()
			__th_1 := s1
			__th_2 := xaBeA64EmitLoadOff(wk, rd, 16, 0, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		} else {
			return xaBeA64LoadFromMem(dstXloc, mty, 16, 0, fr, s1)
		}
	}
}

// Lower `l.load*` without forced zero-extension via `xa-be-a64-emit-load-ex`.
func xaBeA64EmitLoad(dstXloc any, args any, dty any, atomP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeA64EmitLoadEx(dstXloc, args, dty, atomP, nil, locMap, vmap, fr, dataMap, st)
}

// Load an operand into an FPR using `tmp-gpr` for constants, narrowing f64 immediates via `fcvt-sd` for f32.
func xaBeA64LoadOpFprTypedWithTmp(op any, ety any, freg any, tmpGpr any, locMap any, vmap any, fr any, dataMap any, st any) any {
	st1 := xaBeA64LoadOpFprWithTmp(op, freg, tmpGpr, locMap, vmap, fr, dataMap, st)
	if (alEqual(ety, "f32") && (!(alEq(xaAirVOpTag(op), alSym("var"))))) {
		return xaBeA64Emit([]any{alSym("fcvt-sd"), freg, freg}, st1)
	} else {
		return st1
	}
}

// Load an operand into an FPR with f32 immediate narrowing, using default scratch `x16`.
func xaBeA64LoadOpFprTyped(op any, ety any, freg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeA64LoadOpFprTypedWithTmp(op, ety, freg, 16, locMap, vmap, fr, dataMap, st)
}

// Store a typed value to `[base + disp]`, emitting `stlr-*` for release/SC atomics without clobbering `base`.
func xaBeA64StoreToMem(ty any, baseReg any, disp any, opVal any, atomP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeA64OpGprId(vXloc) }; return -1 }()
	vx := func() any { if alTruthy(vVarP) { return xaBeA64OpFprId(vXloc) }; return -1 }()
	ctmp := func() any { if (baseReg == 16) { return 17 }; return 16 }()
	if alTruthy(atomP) {
		areg := func() any { if (baseReg == 17) { return 16 }; return 17 }()
		stlrOp := func() any {
			if (alEqual(ty, "b1") || alEqual(ty, "i8")) {
				return alSym("stlr-b")
			} else if alEqual(ty, "i16") {
				return alSym("stlr-h")
			} else if (alEqual(ty, "i32") || alEqual(ty, "f32")) {
				return alSym("stlr-w")
			} else {
				return alSym("stlr-x")
			}
		}()
		t0 := xaBeA64PickGprTemp([]any{baseReg})
		tmp1 := xaBeA64FrTmp1(fr)
		s0 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp1, 17, st)
		s1 := func() any {
			if alEqual(ty, "f32") {
				__th_1 := s0
				__th_2 := xaBeA64LoadOpFprTypedWithTmp(opVal, "f32", 30, ctmp, locMap, vmap, fr, dataMap, __th_1)
				return xaBeA64Emit([]any{alSym("fmov-xs"), t0, 30}, __th_2)
			} else if alEqual(ty, "f64") {
				__th_1 := s0
				__th_2 := xaBeA64LoadOpFprWithTmp(opVal, 30, ctmp, locMap, vmap, fr, dataMap, __th_1)
				return xaBeA64Emit([]any{alSym("fmov-xd"), t0, 30}, __th_2)
			} else {
				return xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, s0)
			}
		}()
		s2 := func() any {
			if alEqual(ty, "b1") {
				__th_1 := s1
				__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), t0, 0}, __th_1)
				return xaBeA64Emit([]any{alSym("cset"), t0, "ne"}, __th_2)
			} else {
				return s1
			}
		}()
		__th_1 := s2
		__th_2 := xaBeA64EmitAddOff(
			areg,
			baseReg,
			disp,
			func() any { if (areg == 17) { return 16 }; return 17 }(),
			__th_1,
		)
		__th_3 := xaBeA64Emit([]any{stlrOp, t0, areg}, __th_2)
		return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp1, 17, __th_3)
	} else if alEqual(ty, "f64") {
		if (vx >= 0) {
			return xaBeA64EmitStoreOff(
				alSym("d"),
				vx,
				baseReg,
				disp,
				func() any { if (baseReg == 17) { return 16 }; return 17 }(),
				st,
			)
		} else {
			__th_1 := st
			__th_2 := xaBeA64LoadOpFprWithTmp(opVal, 30, ctmp, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64EmitStoreOff(
				alSym("d"),
				30,
				baseReg,
				disp,
				func() any { if (baseReg == 17) { return 16 }; return 17 }(),
				__th_2,
			)
		}
	} else if alEqual(ty, "f32") {
		if (vx >= 0) {
			return xaBeA64EmitStoreOff(
				alSym("s"),
				vx,
				baseReg,
				disp,
				func() any { if (baseReg == 17) { return 16 }; return 17 }(),
				st,
			)
		} else {
			__th_1 := st
			__th_2 := xaBeA64LoadOpFprTypedWithTmp(opVal, "f32", 30, ctmp, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64EmitStoreOff(
				alSym("s"),
				30,
				baseReg,
				disp,
				func() any { if (baseReg == 17) { return 16 }; return 17 }(),
				__th_2,
			)
		}
	} else if alEqual(ty, "b1") {
		th := func() any { if (baseReg == 17) { return 16 }; return 17 }()
		if (!(baseReg == 16)) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opVal, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), 16, 0}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("cset"), 16, "ne"}, __th_3)
			return xaBeA64EmitStoreOff(alSym("b"), 16, baseReg, disp, 17, __th_4)
		} else {
			t0 := xaBeA64PickGprTemp([]any{baseReg})
			tmp1 := xaBeA64FrTmp1(fr)
			__th_1 := st
			__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp1, 17, __th_1)
			__th_3 := xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("cmp-i"), t0, 0}, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("cset"), t0, "ne"}, __th_4)
			__th_6 := xaBeA64EmitStoreOff(alSym("b"), t0, baseReg, disp, th, __th_5)
			return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp1, 17, __th_6)
		}
	} else {
		wk := func() any {
			if alEqual(ty, "i8") {
				return alSym("b")
			} else if alEqual(ty, "i16") {
				return alSym("h")
			} else if alEqual(ty, "i32") {
				return alSym("w")
			} else {
				return alSym("x")
			}
		}()
		th := func() any { if (baseReg == 17) { return 16 }; return 17 }()
		if (vg >= 0) {
			return xaBeA64EmitStoreOff(wk, vg, baseReg, disp, th, st)
		} else if (alEq(xaAirVOpTag(opVal), alSym("imm-i")) && alEqual(xaAirVOpArg1(opVal), 0)) {
			return xaBeA64EmitStoreOff(wk, 31, baseReg, disp, th, st)
		} else if (!(baseReg == 16)) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opVal, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64EmitStoreOff(wk, 16, baseReg, disp, 17, __th_2)
		} else if (alTruthy(xaBeA64OffDirectP(disp, xaBeA64WkScale(wk))) &&
			(alEq(xaAirVOpTag(opVal), alSym("imm-i")) || alEq(xaAirVOpTag(opVal), alSym("imm-nil")))) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opVal, 17, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64EmitStoreOff(wk, 17, baseReg, disp, 17, __th_2)
		} else {
			t0 := xaBeA64PickGprTemp([]any{baseReg})
			tmp1 := xaBeA64FrTmp1(fr)
			__th_1 := st
			__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp1, 17, __th_1)
			__th_3 := xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeA64EmitStoreOff(wk, t0, baseReg, disp, th, __th_3)
			return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp1, 17, __th_4)
		}
	}
}

// Lower `l.store` / `l.store.rel` / `l.store.sc` via direct `[base + disp]` or computed address in `x16`.
func xaBeA64EmitStore(args any, atomP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	mty := alStr(func() any {
		if alTruthy(hasTy) {
			return xaAirVOpArg1(alHead(args))
		} else if alEq(xaAirVOpTag(opVal), alSym("var")) {
			if alHas(vmap, xaAirVOpArg1(opVal)) {
				return "val"
			} else {
				return "i64"
			}
		} else {
			return "i64"
		}
	}())
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(bXloc) }; return -1 }()
	offImmP := alEq(xaAirVOpTag(opOff), alSym("imm-i"))
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	if ((bg >= 0) && alTruthy(offImmP) && (!alTruthy(atomP))) {
		return xaBeA64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, nil, locMap, vmap, fr, dataMap, st)
	} else if (alTruthy(offImmP) && (!alTruthy(atomP))) {
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(opBase, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64StoreToMem(mty, 16, xaAirVOpArg1(opOff), opVal, nil, locMap, vmap, fr, dataMap, __th_2)
	} else if ((!alTruthy(atomP)) &&
		alTruthy(xaBeA64RegOffRegsOkP(bg, og)) &&
		(!(alEqual(mty, "b1"))) &&
		(!(alEqual(mty, "f64"))) &&
		(!(alEqual(mty, "f32")))) {
		vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
		vg := func() any { if alTruthy(vVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) }; return -1 }()
		sop := func() any {
			if alEqual(mty, "i8") {
				return alSym("str-rb")
			} else if alEqual(mty, "i16") {
				return alSym("str-rh")
			} else if alEqual(mty, "i32") {
				return alSym("str-rw")
			} else {
				return alSym("str-rx")
			}
		}()
		if (vg >= 0) {
			return xaBeA64Emit([]any{sop, vg, bg, og, 0}, st)
		} else if (alEq(xaAirVOpTag(opVal), alSym("imm-i")) && alEqual(xaAirVOpArg1(opVal), 0)) {
			return xaBeA64Emit([]any{sop, 31, bg, og, 0}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opVal, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64Emit([]any{sop, 16, bg, og, 0}, __th_2)
		}
	} else {
		__th_1 := st
		__th_2 := xaBeA64EmitAddrAdd(16, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		return xaBeA64StoreToMem(mty, 16, 0, opVal, atomP, locMap, vmap, fr, dataMap, __th_2)
	}
}

// Compute indexed byte address `base + idx * scale + disp` into `areg` without clobbering live vregs.
func xaBeA64EmitIdxAddr(areg any, opBase any, opIdx any, opSc any, opDisp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bg := func() any { if alTruthy(bVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	scVarP := ((!(opSc == nil)) && alEq(xaAirVOpTag(opSc), alSym("var")))
	sg := func() any { if alTruthy(scVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) }; return -1 }()
	dispVarP := ((!(opDisp == nil)) && alEq(xaAirVOpTag(opDisp), alSym("var")))
	dg := func() any { if alTruthy(dispVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr)) }; return -1 }()
	scImmP := ((!(opSc == nil)) && alEq(xaAirVOpTag(opSc), alSym("imm-i")))
	scVal := func() any {
		if (opSc == nil) {
			return 8
		} else if alTruthy(scImmP) {
			return xaAirVOpArg1(opSc)
		} else {
			return -1
		}
	}()
	dispImmP := ((opDisp == nil) || alEq(xaAirVOpTag(opDisp), alSym("imm-i")))
	dispVal := func() any { if ((!(opDisp == nil)) && alTruthy(dispImmP)) { return xaAirVOpArg1(opDisp) }; return 0 }()
	forb0 := func() any { if (bg >= 0) { return []any{areg, bg} }; return []any{areg} }()
	forb1 := func() any { if (sg >= 0) { return alCons(sg, forb0) }; return forb0 }()
	forb := func() any { if (dg >= 0) { return alCons(dg, forb1) }; return forb1 }()
	t0 := xaBeA64PickGprTemp(forb)
	tmp1 := xaBeA64FrTmp1(fr)
	s0 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp1, 17, st)
	s1 := xaBeA64LoadOpGpr(opIdx, t0, locMap, vmap, fr, nil, dataMap, s0)
	s2 := func() any {
		if (scVal == 1) {
			return s1
		} else if (scVal == 2) {
			return xaBeA64Emit([]any{alSym("ubfm"), t0, t0, 63, 62}, s1)
		} else if (scVal == 4) {
			return xaBeA64Emit([]any{alSym("ubfm"), t0, t0, 62, 61}, s1)
		} else if (scVal == 8) {
			return xaBeA64Emit([]any{alSym("ubfm"), t0, t0, 61, 60}, s1)
		} else if (scVal >= 0) {
			__th_1 := s1
			__th_2 := xaBeA64EmitImm64(17, scVal, __th_1)
			return xaBeA64Emit([]any{alSym("mul"), t0, t0, 17}, __th_2)
		} else {
			__th_1 := s1
			__th_2 := xaBeA64LoadOpGpr(opSc, 17, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("mul"), t0, t0, 17}, __th_2)
		}
	}()
	s3 := func() any {
		if ((!(opDisp == nil)) && (!alTruthy(dispImmP))) {
			__th_1 := s2
			__th_2 := xaBeA64LoadOpGpr(opDisp, 17, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("add-r"), t0, t0, 17}, __th_2)
		} else {
			return s2
		}
	}()
	s4 := func() any {
		__th_1 := s3
		__th_2 := xaBeA64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("add-r"), areg, areg, t0}, __th_2)
	}()
	s5 := func() any { if (alTruthy(dispImmP) && (!(alEqual(dispVal, 0)))) { return xaBeA64EmitAddOff(areg, areg, dispVal, 17, s4) }; return s4 }()
	return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp1, 17, s5)
}

// Test whether an optional indexed-memory displacement operand is absent or immediate zero.
func xaBeA64ZeroDispP(opDisp any) any {
	return ((opDisp == nil) || (alEq(xaAirVOpTag(opDisp), alSym("imm-i")) && (xaAirVOpArg1(opDisp) == 0)))
}

// Extract an i32-bounded immediate displacement for indexed addressing, or nil if dynamic.
func xaBeA64DispImm(opDisp any) any {
	if (opDisp == nil) {
		return 0
	} else if (alEq(xaAirVOpTag(opDisp), alSym("imm-i")) && alTruthy(xaBeA64I32Fits(xaAirVOpArg1(opDisp)))) {
		return xaAirVOpArg1(opDisp)
	} else {
		return nil
	}
}

// Extract an immediate index scale factor (defaulting to 8 when omitted), or -1 if dynamic.
func xaBeA64ImmScale(opSc any) any {
	if (opSc == nil) {
		return 8
	} else if alEq(xaAirVOpTag(opSc), alSym("imm-i")) {
		return xaAirVOpArg1(opSc)
	} else {
		return -1
	}
}

// Verify base and index GPRs are valid non-scratch registers (0..30 excluding x16/x17) for register-offset loads/stores.
func xaBeA64RegOffRegsOkP(bg any, ig any) any {
	return ((bg >= 0) &&
		(bg <= 30) &&
		(!(bg == 16)) &&
		(!(bg == 17)) &&
		(ig >= 0) &&
		(ig <= 30) &&
		(!(ig == 16)) &&
		(!(ig == 17)))
}

// Return the natural byte width (1, 2, 4, or 8) of an AIR scalar memory type.
func xaBeA64MtyAccessSize(mty any) any {
	if (alEqual(mty, "f64") || alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr")) {
		return 8
	} else if (alEqual(mty, "f32") || alEqual(mty, "i32")) {
		return 4
	} else if alEqual(mty, "i16") {
		return 2
	} else if (alEqual(mty, "i8") || alEqual(mty, "b1")) {
		return 1
	} else {
		return 8
	}
}

// Lower `l.loadx` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset loads when scale is 1 or access-size.
func xaBeA64EmitLoadxEx(dstXloc any, args any, dty any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opIdx := nth(1, rem)
	nrem := xaListLen(rem)
	opSc := func() any { if (nrem >= 3) { return nth(2, rem) }; return nil }()
	opDisp := func() any { if (nrem >= 4) { return nth(3, rem) }; return nil }()
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeA64ImmScale(opSc)
	asz := xaBeA64MtyAccessSize(mty)
	dispVal := xaBeA64DispImm(opDisp)
	regoffOk := alAnd(
		xaBeA64RegOffRegsOkP(bg, ig),
		func() any {
			return ((!(dispVal == nil)) && ((scVal == 1) || (scVal == asz)))
		},
	)
	sbit := func() any { if (scVal == 1) { return 0 }; return 1 }()
	if alTruthy(regoffOk) {
		hasDisp := (!(dispVal == 0))
		base := func() any { if alTruthy(hasDisp) { return 16 }; return bg }()
		st0 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st) }; return st }()
		if (alEqual(mty, "f64") || alEqual(mty, "f32")) {
			dx := xaBeA64OpFprId(dstXloc)
			fop := func() any { if alEqual(mty, "f64") { return alSym("ldr-rd") }; return alSym("ldr-rs") }()
			gop := func() any { if alEqual(mty, "f64") { return alSym("ldr-rx") }; return alSym("ldr-rw") }()
			if (dx >= 0) {
				return xaBeA64Emit([]any{fop, dx, base, ig, sbit}, st0)
			} else {
				__th_1 := st0
				__th_2 := xaBeA64Emit([]any{gop, 16, base, ig, sbit}, __th_1)
				return xaBeA64StoreGpr(dstXloc, 16, __th_2)
			}
		} else if alEqual(mty, "b1") {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			__th_1 := st0
			__th_2 := xaBeA64Emit([]any{alSym("ldr-rb"), rd, base, ig, 0}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), rd, 0}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("cset"), rd, "ne"}, __th_3)
			return xaBeA64StoreGpr(dstXloc, rd, __th_4)
		} else {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			lop := func() any {
				if alEqual(mty, "i8") {
					if alTruthy(zextP) {
						return alSym("ldr-rb")
					} else {
						return alSym("ldrsb-rx")
					}
				} else if alEqual(mty, "i16") {
					if alTruthy(zextP) {
						return alSym("ldr-rh")
					} else {
						return alSym("ldrsh-rx")
					}
				} else if alEqual(mty, "i32") {
					if alTruthy(zextP) {
						return alSym("ldr-rw")
					} else {
						return alSym("ldrsw-rx")
					}
				} else {
					return alSym("ldr-rx")
				}
			}()
			__th_1 := st0
			__th_2 := xaBeA64Emit([]any{lop, rd, base, ig, sbit}, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		}
	} else {
		s1 := xaBeA64EmitIdxAddr(16, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st)
		if (alTruthy(zextP) && (alEqual(mty, "i8") || alEqual(mty, "i16") || alEqual(mty, "i32"))) {
			dg := xaBeA64OpGprId(dstXloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			wk := func() any {
				if alEqual(mty, "i8") {
					return alSym("b")
				} else if alEqual(mty, "i16") {
					return alSym("h")
				} else {
					return alSym("w")
				}
			}()
			__th_1 := s1
			__th_2 := xaBeA64EmitLoadOff(wk, rd, 16, 0, 17, __th_1)
			return xaBeA64StoreGpr(dstXloc, rd, __th_2)
		} else {
			return xaBeA64LoadFromMem(dstXloc, mty, 16, 0, fr, s1)
		}
	}
}

// Lower indexed `l.loadx` without forced zero-extension via `xa-be-a64-emit-loadx-ex`.
func xaBeA64EmitLoadx(dstXloc any, args any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeA64EmitLoadxEx(dstXloc, args, dty, nil, locMap, vmap, fr, dataMap, st)
}

// Lower `l.storex` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset stores when scale is 1 or access-size.
func xaBeA64EmitStorex(args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opIdx := nth(1, rem)
	nrem := xaListLen(rem)
	opVal := alHead(reverse(rem))
	vty := xaAirVOpType(opVal, valtbl)
	mty := alStr(func() any {
		if alTruthy(hasTy) {
			return xaAirVOpArg1(alHead(args))
		} else if (!(vty == nil)) {
			return vty
		} else {
			return "i64"
		}
	}())
	opSc := func() any { if (nrem >= 4) { return nth(2, rem) }; return nil }()
	opDisp := func() any { if (nrem >= 5) { return nth(3, rem) }; return nil }()
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeA64ImmScale(opSc)
	asz := xaBeA64MtyAccessSize(mty)
	dispVal := xaBeA64DispImm(opDisp)
	regoffOk := alAnd(
		xaBeA64RegOffRegsOkP(bg, ig),
		func() any {
			return ((!(dispVal == nil)) && ((scVal == 1) || (scVal == asz)))
		},
	)
	sbit := func() any { if (scVal == 1) { return 0 }; return 1 }()
	if alTruthy(regoffOk) {
		hasDisp := (!(dispVal == 0))
		base := func() any { if alTruthy(hasDisp) { return 16 }; return bg }()
		vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
		vXloc := func() any { if alTruthy(vVarP) { return xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
		vg := func() any { if alTruthy(vVarP) { return xaBeA64OpGprId(vXloc) }; return -1 }()
		vx := func() any { if alTruthy(vVarP) { return xaBeA64OpFprId(vXloc) }; return -1 }()
		vtmp := func() any { if alTruthy(hasDisp) { return 17 }; return 16 }()
		if (alEqual(mty, "f64") || alEqual(mty, "f32")) {
			fop := func() any { if alEqual(mty, "f64") { return alSym("str-rd") }; return alSym("str-rs") }()
			if (vx >= 0) {
				st0 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st) }; return st }()
				return xaBeA64Emit([]any{fop, vx, base, ig, sbit}, st0)
			} else {
				st0 := xaBeA64LoadOpFprTypedWithTmp(opVal, mty, 30, 16, locMap, vmap, fr, dataMap, st)
				__th_1 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st0) }; return st0 }()
				return xaBeA64Emit([]any{fop, 30, base, ig, sbit}, __th_1)
			}
		} else if alEqual(mty, "b1") {
			st0 := func() any {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(opVal, vtmp, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), vtmp, 0}, __th_2)
				return xaBeA64Emit([]any{alSym("cset"), vtmp, "ne"}, __th_3)
			}()
			__th_1 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st0) }; return st0 }()
			return xaBeA64Emit([]any{alSym("str-rb"), vtmp, base, ig, 0}, __th_1)
		} else {
			sop := func() any {
				if alEqual(mty, "i8") {
					return alSym("str-rb")
				} else if alEqual(mty, "i16") {
					return alSym("str-rh")
				} else if alEqual(mty, "i32") {
					return alSym("str-rw")
				} else {
					return alSym("str-rx")
				}
			}()
			if (vg >= 0) {
				st0 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st) }; return st }()
				return xaBeA64Emit([]any{sop, vg, base, ig, sbit}, st0)
			} else {
				st0 := xaBeA64LoadOpGpr(opVal, vtmp, locMap, vmap, fr, nil, dataMap, st)
				__th_1 := func() any { if alTruthy(hasDisp) { return xaBeA64EmitAddOff(16, bg, dispVal, 17, st0) }; return st0 }()
				return xaBeA64Emit([]any{sop, vtmp, base, ig, sbit}, __th_1)
			}
		}
	} else {
		__th_1 := st
		__th_2 := xaBeA64EmitIdxAddr(16, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_1)
		return xaBeA64StoreToMem(mty, 16, 0, opVal, nil, locMap, vmap, fr, dataMap, __th_2)
	}
}

// Lower `l.store.wb`: write slot, fast-skip fixnums/nil and nursery-only writes when no arena is active,
// and call `rt_rem_slot` only for old-gen or arena-active pointer writes.
func xaBeA64EmitStoreWb(args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vg := func() any { if alTruthy(vVarP) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) }; return -1 }()
	tmp0 := xaBeA64FrTmp0(fr)
	lskipR := xaBeA64NewLbl(".Lwbs_", st)
	lskip := alHead(lskipR)
	lcallR := xaBeA64NewLbl(".Lwbc_", alTail(lskipR))
	lcall := alHead(lcallR)
	st1 := func() any {
		if (vg == 0) {
			__th_1 := alTail(lcallR)
			__th_2 := xaBeA64EmitStoreOff(alSym("x"), 0, 29, tmp0, 17, __th_1)
			__th_3 := xaBeA64EmitAddrAdd(0, opBase, opOff, locMap, vmap, fr, dataMap, __th_2)
			return xaBeA64EmitLoadOff(alSym("x"), 1, 29, tmp0, 17, __th_3)
		} else {
			__th_1 := alTail(lcallR)
			__th_2 := xaBeA64EmitAddrAdd(0, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64LoadOpGpr(opVal, 1, locMap, vmap, fr, nil, dataMap, __th_2)
		}
	}()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{alSym("str-x"), 1, 0, 0}, __th_1)
	__th_3 := xaBeA64Emit([]any{alSym("tst-bm"), 1, 0, 2}, __th_2)
	__th_4 := xaBeA64Emit([]any{alSym("bcond"), "eq", lskip}, __th_3)
	__th_5 := xaBeA64Emit([]any{alSym("cmp-i"), 1, 7}, __th_4)
	__th_6 := xaBeA64Emit([]any{alSym("bcond"), "eq", lskip}, __th_5)
	__th_7 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 16}, __th_6)
	__th_8 := xaBeA64Emit([]any{alSym("sub-r"), 16, 0, 16}, __th_7)
	__th_9 := xaBeA64Emit([]any{alSym("ldr-x"), 17, 28, 32}, __th_8)
	__th_10 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 17}, __th_9)
	__th_11 := xaBeA64Emit([]any{alSym("bcond"), "cs", lcall}, __th_10)
	__th_12 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, 65496, 17, __th_11)
	__th_13 := xaBeA64Emit([]any{alSym("cbnz"), 16, lcall}, __th_12)
	__th_14 := xaBeA64Emit([]any{alSym("lbl"), lskip}, __th_13)
	__th_15 := xaBeA64EmitCold([]any{alSym("lbl"), lcall}, __th_14)
	__th_16 := xaBeA64EmitCold([]any{alSym("bl"), "rt_rem_slot"}, __th_15)
	return xaBeA64EmitCold([]any{alSym("b"), lskip}, __th_16)
}

// Index the RA cold-safepoint save plan by linear instruction position.
func xaBeA64SavePlanMap(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaBeA64SavePlanMap(alTail(plan), alPut(m, alHead(alHead(plan)), alTail(alHead(plan))))
	}
}

// Look up RA cold-safepoint save entries `((reg save-loc rk) ...)` for linear position `ipos`, or nil.
func xaBeA64CspSaves(ctx any, ipos any) any {
	if (alLen(ctx) > 10) {
		return alGet(alAt(ctx, 10), ipos)
	} else {
		return nil
	}
}

// Find the highest raw save slot index across one cold-safepoint position's save entries, at least `mx`.
func xaBeA64PairsMaxRaw(pairs any, mx any) any {
	if (pairs == nil) {
		return mx
	} else if alTruthy(xaAirRaRawSlotP(nth(1, alHead(pairs)))) {
		return xaBeA64PairsMaxRaw(alTail(pairs), xaBeA64Max2(mx, nth(1, nth(1, alHead(pairs)))))
	} else {
		return xaBeA64PairsMaxRaw(alTail(pairs), mx)
	}
}

// Find the highest raw save slot index in a cold-safepoint save plan, at least `mx`.
func xaBeA64PlanMaxRaw(plan any, mx any) any {
	if (plan == nil) {
		return mx
	} else {
		return xaBeA64PlanMaxRaw(alTail(plan), xaBeA64PairsMaxRaw(alTail(alHead(plan)), mx))
	}
}

// Emit cold-path stores saving every caller-saved register live across a cold safepoint into its save slot.
func xaBeA64EmitCspSavesColdOnto(saves any, fr any, coldAcc any) any {
	if (saves == nil) {
		return coldAcc
	} else {
		sv := alHead(saves)
		rx := xaBeA64ResolveLoc(nth(0, sv), fr)
		sx := xaBeA64ResolveLoc(nth(1, sv), fr)
		wk := func() any { if alEq(alHead(rx), alSym("fpr")) { return alSym("d") }; return alSym("x") }()
		return xaBeA64EmitCspSavesColdOnto(
			alTail(saves),
			fr,
			xaBeA64EmitStoreOffOnto(wk, alTail(rx), 29, alTail(sx), 17, coldAcc),
		)
	}
}

// Emit cold-path reloads restoring every caller-saved register after a cold-safepoint slow call.
func xaBeA64EmitCspReloadsColdOnto(saves any, fr any, coldAcc any) any {
	if (saves == nil) {
		return coldAcc
	} else {
		sv := alHead(saves)
		rx := xaBeA64ResolveLoc(nth(0, sv), fr)
		sx := xaBeA64ResolveLoc(nth(1, sv), fr)
		wk := func() any { if alEq(alHead(rx), alSym("fpr")) { return alSym("d") }; return alSym("x") }()
		return xaBeA64EmitCspReloadsColdOnto(
			alTail(saves),
			fr,
			xaBeA64EmitLoadOffOnto(wk, alTail(rx), 29, alTail(sx), 17, coldAcc),
		)
	}
}

// Reset every counted GC save slot in `saves` to tagged nil (7) on the cold path so no stale root outlives the call.
func xaBeA64EmitCspScrubGcColdOnto(saves any, fr any, nilLoaded any, coldAcc any) any {
	if (saves == nil) {
		return coldAcc
	} else {
		sv := alHead(saves)
		sl := nth(1, sv)
		if (!alTruthy(xaAirRaGcSlotP(sl))) {
			return xaBeA64EmitCspScrubGcColdOnto(alTail(saves), fr, nilLoaded, coldAcc)
		} else {
			off := alTail(xaBeA64ResolveLoc(sl, fr))
			c0 := func() any { if alTruthy(nilLoaded) { return coldAcc }; return alCons([]any{alSym("movz"), 16, 7, 0}, coldAcc) }()
			c1 := xaBeA64EmitStoreOffOnto(alSym("x"), 16, 29, off, 17, c0)
			keepNil := ((off >= -16777215) && (off <= 16777215))
			return xaBeA64EmitCspScrubGcColdOnto(alTail(saves), fr, keepNil, c1)
		}
	}
}

// Emit cold-path saves for a cold safepoint onto codegen state.
func xaBeA64EmitCspSavesCold(saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		return []any{nth(0, st), xaBeA64EmitCspSavesColdOnto(saves, fr, nth(1, st)), nth(2, st)}
	}
}

// Emit cold-path reloads followed by GC-save-slot nil scrubbing onto codegen state.
func xaBeA64EmitCspRestoresCold(saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		c1 := xaBeA64EmitCspReloadsColdOnto(saves, fr, nth(1, st))
		c2 := xaBeA64EmitCspScrubGcColdOnto(saves, fr, nil, c1)
		return []any{nth(0, st), c2, nth(2, st)}
	}
}

// Emit fast bump-pointer allocation (`x27`/`x26`) for constant 8B-aligned sizes, supporting batched
// nursery checks (`alloc-batch-total` / `alloc-batch-member`) and cold-safepoint `rt_alloc` fallback.
func xaBeA64EmitAllocConstFast(dstXloc any, n any, ntot any, hdr any, batchMemberP any, saves any, fr any, st any) any {
	dg := xaBeA64OpGprId(dstXloc)
	rDst := func() any { if (dg >= 0) { return dg }; return 17 }()
	if alTruthy(batchMemberP) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("mov-rr"), rDst, 27}, __th_1)
		__th_3 := xaBeA64EmitAddOff(27, 27, n, 16, __th_2)
		__th_4 := xaBeA64EmitImm64(16, hdr, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("str-x"), 16, rDst, 0}, __th_4)
		return xaBeA64StoreGpr(dstXloc, rDst, __th_5)
	} else {
		lslowR := xaBeA64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeA64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st1a := func() any {
			__th_1 := alTail(ldoneR)
			__th_2 := xaBeA64EmitAddOff(16, 27, ntot, 17, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 26}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("bcond"), "hi", lslow}, __th_3)
			return xaBeA64Emit([]any{alSym("mov-rr"), rDst, 27}, __th_4)
		}()
		st1 := func() any { if (ntot == n) { return xaBeA64Emit([]any{alSym("mov-rr"), 27, 16}, st1a) }; return xaBeA64EmitAddOff(27, 27, n, 16, st1a) }()
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeA64EmitCold([]any{alSym("lbl"), lslow}, __th_1)
			return xaBeA64EmitCspSavesCold(saves, fr, __th_2)
		}()
		st2b := []any{nth(0, st2), xaBeA64EmitImm64Onto(0, ntot, nth(1, st2)), nth(2, st2)}
		st2c := xaBeA64EmitCold([]any{alSym("bl"), "rt_alloc"}, st2b)
		st3 := func() any {
			if (ntot > n) {
				c3 := xaBeA64EmitAddOffOnto(27, 0, n, 17, nth(1, st2c))
				return []any{nth(0, st2c), c3, nth(2, st2c)}
			} else {
				return st2c
			}
		}()
		if (dg >= 0) {
			st4 := func() any { if (dg == 0) { return st3 }; return xaBeA64EmitCold([]any{alSym("mov-rr"), dg, 0}, st3) }()
			st5 := func() any {
				__th_1 := st4
				__th_2 := xaBeA64EmitCspRestoresCold(saves, fr, __th_1)
				__th_3 := xaBeA64EmitCold([]any{alSym("b"), ldone}, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_3)
				__th_5 := xaBeA64EmitImm64(16, hdr, __th_4)
				return xaBeA64Emit([]any{alSym("str-x"), 16, dg, 0}, __th_5)
			}()
			return st5
		} else {
			cHdr := func() any {
				__th_1 := nth(1, st3)
				__th_2 := xaBeA64EmitImm64Onto(16, hdr, __th_1)
				return alCons([]any{alSym("str-x"), 16, 0, 0}, __th_2)
			}()
			cSt := func() any { if alEq(alHead(dstXloc), alSym("mem")) { return xaBeA64EmitStoreOffOnto(alSym("x"), 0, 29, alTail(dstXloc), 17, cHdr) }; return alCons([]any{alSym("fmov-dx"), alTail(dstXloc), 0}, cHdr) }()
			st4 := func() any {
				__th_1 := []any{nth(0, st3), cSt, nth(2, st3)}
				__th_2 := xaBeA64EmitCspRestoresCold(saves, fr, __th_1)
				return xaBeA64EmitCold([]any{alSym("b"), ldone}, __th_2)
			}()
			__th_1 := st4
			__th_2 := xaBeA64EmitImm64(16, hdr, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 17, 0}, __th_2)
			__th_4 := xaBeA64StoreGpr(dstXloc, 17, __th_3)
			return xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_4)
		}
	}
}

// Lower `l.alloc` and `l.alloc.fill`: const bump fast path or dynamic bounds/alignment check,
// cold `rt_alloc` slow path (with cold-safepoint saves/restores for `l.alloc`), fill loop, and write barrier.
func xaBeA64EmitAlloc(dstXloc any, args any, attrs any, fillP any, valtbl any, locMap any, vmap any, fr any, dataMap any, saves any, st any) any {
	opSz := nth(0, args)
	opHdr := nth(1, args)
	szImmP := alAnd(
		alEq(xaAirVOpTag(opSz), alSym("imm-i")),
		func() any {
			return xaBeA64I32Fits(xaAirVOpArg1(opSz))
		},
	)
	immRawSz := func() any { if alTruthy(szImmP) { return xaAirVOpArg1(opSz) }; return 0 }()
	immOob := alAnd(szImmP, func() any { return ((immRawSz < 0) || (immRawSz > 536870912)) })
	immEffSz := func() any {
		if (alTruthy(szImmP) && (!alTruthy(immOob))) {
			a := xaBeA64AlignUp(immRawSz, 8)
			if (a < 8) {
				return 8
			} else {
				return a
			}
		} else {
			return 0
		}
	}()
	constFastP := alAnd((!alTruthy(fillP)), func() any { return xaBeA64AllocConstFastP(args) })
	if alTruthy(constFastP) {
		batchMemberP := xaBeA64AttrFlagP(attrs, "alloc-batch-member")
		btH := xaAirVGetAttr(attrs, "alloc-batch-total")
		ntot := func() any { if ((!(btH == nil)) && numberp(alTail(btH)) && (alTail(btH) >= immEffSz) && (alTail(btH) <= 32768)) { return alTail(btH) }; return immEffSz }()
		return xaBeA64EmitAllocConstFast(
			dstXloc,
			immEffSz,
			ntot,
			xaAirVOpArg1(opHdr),
			batchMemberP,
			saves,
			fr,
			st,
		)
	} else {
		opFill := func() any { if alTruthy(fillP) { return nth(2, args) }; return nil }()
		valFillP := alAnd(
			fillP,
			func() any {
				return func() any {
					ft := xaAirVOpTag(opFill)
					if alEq(ft, alSym("var")) {
						fty := xaAirVOpType(opFill, valtbl)
						return ((fty == nil) || alEqual(alStr(fty), "val"))
					} else {
						return (alEq(ft, alSym("imm-nil")) ||
							alEq(ft, alSym("imm-t")) ||
							alEq(ft, alSym("imm-sym")) ||
							alEq(ft, alSym("imm-str")) ||
							alEq(ft, alSym("imm-data")) ||
							alEq(ft, alSym("imm-quote")))
					}
				}()
			},
		)
		lslowR := xaBeA64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeA64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		tmp0 := xaBeA64FrTmp0(fr)
		tmp1 := xaBeA64FrTmp1(fr)
		tmp2 := xaBeA64FrTmp2(fr)
		tmp3 := xaBeA64FrTmp3(fr)
		fillStageOff := xaBeA64StageSlotOff(fr, 0)
		fillSlot := func() any { if alTruthy(valFillP) { return fillStageOff }; return tmp2 }()
		st1 := func() any {
			__th_1 := alTail(ldoneR)
			__th_2 := xaBeA64LoadOpGpr(opSz, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64EmitStoreOff(alSym("x"), 16, 29, tmp0, 17, __th_2)
			__th_4 := xaBeA64LoadOpGpr(opHdr, 16, locMap, vmap, fr, nil, dataMap, __th_3)
			return xaBeA64EmitStoreOff(alSym("x"), 16, 29, tmp1, 17, __th_4)
		}()
		st2a := func() any {
			if alTruthy(fillP) {
				__th_1 := st1
				__th_2 := xaBeA64LoadOpGpr(opFill, 16, locMap, vmap, fr, valFillP, dataMap, __th_1)
				return xaBeA64EmitStoreOff(alSym("x"), 16, 29, fillSlot, 17, __th_2)
			} else {
				return st1
			}
		}()
		st2 := func() any {
			__th_1 := st2a
			__th_2 := xaBeA64EmitLoadOff(alSym("x"), 0, 29, tmp0, 17, __th_1)
			return xaBeA64EmitLoadOff(alSym("x"), 1, 29, tmp1, 17, __th_2)
		}()
		st3 := func() any {
			if alTruthy(immOob) {
				return xaBeA64Emit([]any{alSym("b"), lslow}, st2)
			} else if alTruthy(szImmP) {
				__th_1 := st2
				__th_2 := xaBeA64EmitImm64(16, immEffSz, __th_1)
				__th_3 := xaBeA64EmitStoreOff(alSym("x"), 16, 29, tmp0, 17, __th_2)
				return xaBeA64EmitAddOff(16, 27, immEffSz, 17, __th_3)
			} else {
				lnzR := xaBeA64NewLbl(".Laln0_", st2)
				lnz := alHead(lnzR)
				__th_1 := alTail(lnzR)
				__th_2 := xaBeA64EmitImm64(16, 536870912, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("cmp-r"), 0, 16}, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("bcond"), "hi", lslow}, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("cmp-i"), 0, 0}, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("bcond"), "gt", lnz}, __th_5)
				__th_7 := xaBeA64Emit([]any{alSym("movz"), 0, 8, 0}, __th_6)
				__th_8 := xaBeA64Emit([]any{alSym("lbl"), lnz}, __th_7)
				__th_9 := xaBeA64Emit([]any{alSym("add-i"), 0, 0, 7}, __th_8)
				__th_10 := xaBeA64EmitBitm(alSym("and-bm"), alSym("and-r"), 0, 0, -8, 16, __th_9)
				__th_11 := xaBeA64EmitStoreOff(alSym("x"), 0, 29, tmp0, 17, __th_10)
				return xaBeA64Emit([]any{alSym("add-r"), 16, 27, 0}, __th_11)
			}
		}()
		st4 := func() any {
			if alTruthy(immOob) {
				return st3
			} else {
				__th_1 := st3
				__th_2 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 26}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("bcond"), "hi", lslow}, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("mov-rr"), 0, 27}, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("mov-rr"), 27, 16}, __th_4)
				return xaBeA64Emit([]any{alSym("str-x"), 1, 0, 0}, __th_5)
			}
		}()
		st5a := func() any {
			__th_1 := st4
			__th_2 := xaBeA64EmitCold([]any{alSym("lbl"), lslow}, __th_1)
			return xaBeA64EmitCspSavesCold(saves, fr, __th_2)
		}()
		st5b := func() any {
			__th_1 := []any{
				nth(0, st5a),
				xaBeA64EmitLoadOffOnto(alSym("x"), 0, 29, tmp0, 17, nth(1, st5a)),
				nth(2, st5a),
			}
			__th_2 := xaBeA64EmitCold([]any{alSym("bl"), "rt_alloc"}, __th_1)
			return xaBeA64EmitCspRestoresCold(saves, fr, __th_2)
		}()
		cBody2 := func() any {
			l1 := xaBeA64EmitLoadOffOnto(alSym("x"), 1, 29, tmp1, 17, nth(1, st5b))
			l2 := alCons([]any{alSym("str-x"), 1, 0, 0}, l1)
			l3 := alCons([]any{alSym("b"), ldone}, l2)
			return l3
		}()
		st5 := []any{nth(0, st5b), cBody2, nth(2, st5b)}
		st6 := xaBeA64Emit([]any{alSym("lbl"), ldone}, st5)
		if (!alTruthy(fillP)) {
			return xaBeA64StoreGpr(dstXloc, 0, st6)
		} else {
			lloopR := xaBeA64NewLbl(".Lalfill_", st6)
			lloop := alHead(lloopR)
			lfendR := xaBeA64NewLbl(".Lalfdn_", alTail(lloopR))
			lfend := alHead(lfendR)
			st7 := func() any {
				__th_1 := alTail(lfendR)
				__th_2 := xaBeA64EmitLoadOff(alSym("x"), 1, 29, tmp0, 17, __th_1)
				__th_3 := xaBeA64EmitLoadOff(alSym("x"), 2, 29, fillSlot, 17, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("add-i"), 3, 0, 8}, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("add-r"), 4, 0, 1}, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("lbl"), lloop}, __th_5)
				__th_7 := xaBeA64Emit([]any{alSym("cmp-r"), 3, 4}, __th_6)
				__th_8 := xaBeA64Emit([]any{alSym("bcond"), "cs", lfend}, __th_7)
				__th_9 := xaBeA64Emit([]any{alSym("str-x"), 2, 3, 0}, __th_8)
				__th_10 := xaBeA64Emit([]any{alSym("add-i"), 3, 3, 8}, __th_9)
				__th_11 := xaBeA64Emit([]any{alSym("b"), lloop}, __th_10)
				return xaBeA64Emit([]any{alSym("lbl"), lfend}, __th_11)
			}()
			if ((!alTruthy(valFillP)) ||
				(alEq(xaAirVOpTag(opHdr), alSym("imm-i")) &&
					(!(alTruthy(xaAirVHdrKindHasValP(alMod(xaAirVOpArg1(opHdr), 256))))))) {
				return xaBeA64StoreGpr(dstXloc, 0, st7)
			} else {
				lwbR := xaBeA64NewLbl(".Lalwb_", st7)
				lwb := alHead(lwbR)
				lwbnR := xaBeA64NewLbl(".Lalwbn_", alTail(lwbR))
				lwbn := alHead(lwbnR)
				lwbdnR := xaBeA64NewLbl(".Lalwbdn_", alTail(lwbnR))
				lwbdn := alHead(lwbdnR)
				lskipR := xaBeA64NewLbl(".Lalwbsk_", alTail(lwbdnR))
				lskip := alHead(lskipR)
				wbStart := func() any { if (alEq(xaAirVOpTag(opHdr), alSym("imm-i")) && (alMod(xaAirVOpArg1(opHdr), 256) == 104)) { return 16 }; return 8 }()
				st8 := func() any {
					__th_1 := alTail(lskipR)
					__th_2 := xaBeA64Emit([]any{alSym("tst-bm"), 2, 0, 2}, __th_1)
					__th_3 := xaBeA64Emit([]any{alSym("bcond"), "eq", lskip}, __th_2)
					__th_4 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 7}, __th_3)
					__th_5 := xaBeA64Emit([]any{alSym("bcond"), "eq", lskip}, __th_4)
					__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 5, 28, 16}, __th_5)
					__th_7 := xaBeA64Emit([]any{alSym("sub-r"), 16, 0, 5}, __th_6)
					__th_8 := xaBeA64Emit([]any{alSym("ldr-x"), 5, 28, 32}, __th_7)
					__th_9 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 5}, __th_8)
					__th_10 := xaBeA64Emit([]any{alSym("bcond"), "cs", lwb}, __th_9)
					__th_11 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, 65496, 17, __th_10)
					__th_12 := xaBeA64Emit([]any{alSym("cbnz"), 16, lwb}, __th_11)
					__th_13 := xaBeA64Emit([]any{alSym("b"), lskip}, __th_12)
					__th_14 := xaBeA64Emit([]any{alSym("lbl"), lwb}, __th_13)
					__th_15 := xaBeA64EmitStoreOff(alSym("x"), 0, 29, tmp1, 17, __th_14)
					__th_16 := xaBeA64Emit([]any{alSym("add-i"), 3, 0, wbStart}, __th_15)
					__th_17 := xaBeA64EmitStoreOff(alSym("x"), 3, 29, tmp2, 17, __th_16)
					__th_18 := xaBeA64EmitStoreOff(alSym("x"), 4, 29, tmp3, 17, __th_17)
					__th_19 := xaBeA64Emit([]any{alSym("lbl"), lwbn}, __th_18)
					__th_20 := xaBeA64EmitLoadOff(alSym("x"), 3, 29, tmp2, 17, __th_19)
					__th_21 := xaBeA64EmitLoadOff(alSym("x"), 4, 29, tmp3, 17, __th_20)
					__th_22 := xaBeA64Emit([]any{alSym("cmp-r"), 3, 4}, __th_21)
					__th_23 := xaBeA64Emit([]any{alSym("bcond"), "cs", lwbdn}, __th_22)
					__th_24 := xaBeA64Emit([]any{alSym("mov-rr"), 0, 3}, __th_23)
					__th_25 := xaBeA64EmitLoadOff(alSym("x"), 1, 29, fillStageOff, 17, __th_24)
					__th_26 := xaBeA64Emit([]any{alSym("bl"), "rt_rem_slot"}, __th_25)
					__th_27 := xaBeA64EmitLoadOff(alSym("x"), 3, 29, tmp2, 17, __th_26)
					__th_28 := xaBeA64Emit([]any{alSym("add-i"), 3, 3, 8}, __th_27)
					__th_29 := xaBeA64EmitStoreOff(alSym("x"), 3, 29, tmp2, 17, __th_28)
					__th_30 := xaBeA64Emit([]any{alSym("b"), lwbn}, __th_29)
					__th_31 := xaBeA64Emit([]any{alSym("lbl"), lwbdn}, __th_30)
					__th_32 := xaBeA64EmitLoadOff(alSym("x"), 0, 29, tmp1, 17, __th_31)
					__th_33 := xaBeA64Emit([]any{alSym("lbl"), lskip}, __th_32)
					__th_34 := xaBeA64Emit([]any{alSym("movz"), 16, 7, 0}, __th_33)
					return xaBeA64EmitStoreOff(alSym("x"), 16, 29, fillStageOff, 17, __th_34)
				}()
				return xaBeA64StoreGpr(dstXloc, 0, st8)
			}
		}
	}
}

// Initialize captured environment slots of a newly allocated closure via `rt_rem_slot` write barriers.
func xaBeA64EmitFillCloEnv(envs any, idx any, fr any, st any) any {
	if (envs == nil) {
		return st
	} else {
		cloOff := xaBeA64StageSlotOff(fr, 0)
		envOff := xaBeA64StageSlotOff(fr, alWrap((idx + 1)))
		slotOff := alWrap((36 + alWrap((8 * idx))))
		return xaBeA64EmitFillCloEnv(
			alTail(envs),
			alWrap((idx + 1)),
			fr,
			func() any {
				__th_1 := st
				__th_2 := xaBeA64EmitLoadOff(alSym("x"), 0, 29, cloOff, 17, __th_1)
				__th_3 := xaBeA64EmitAddOff(0, 0, slotOff, 17, __th_2)
				__th_4 := xaBeA64EmitLoadOff(alSym("x"), 1, 29, envOff, 17, __th_3)
				return xaBeA64Emit([]any{alSym("bl"), "rt_rem_slot"}, __th_4)
			}(),
		)
	}
}

// Store operands sequentially into GC-rooted staging slots across a safepoint.
func xaBeA64StageArgsLoop(args any, idx any, baseSlot any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeA64GcSlotOff(alWrap((baseSlot + idx)))
		return xaBeA64StageArgsLoop(
			alTail(args),
			alWrap((idx + 1)),
			baseSlot,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeA64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Stage variadic/closure arguments in reverse GC-slot order so `[argv_ptr + 8*j]` ascends with `j`.
func xaBeA64StageArgvLoop(args any, j any, argc any, fr any, locMap any, vmap any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeA64GcSlotOff(alWrap((xaBeA64FrStageStart(fr) + alWrap((alWrap((argc - 1)) - j)))))
		return xaBeA64StageArgvLoop(
			alTail(args),
			alWrap((j + 1)),
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			xaBeA64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Tail-recursively overwrite staged GC slots with tagged nil (`x16 = 7`).
func xaBeA64ScrubStageSlotsLoop(idx any, cnt any, fr any, st any) any {
	if (idx >= cnt) {
		return st
	} else {
		off := xaBeA64StageSlotOff(fr, idx)
		return xaBeA64ScrubStageSlotsLoop(
			alWrap((idx + 1)),
			cnt,
			fr,
			xaBeA64EmitStoreOff(alSym("x"), 16, 29, off, 17, st),
		)
	}
}

// Scrub used GC staging slots back to tagged nil after a call so dead pointers are not retained.
func xaBeA64ScrubStageSlots(cnt any, fr any, st any) any {
	if (cnt <= 0) {
		return st
	} else {
		st1 := xaBeA64Emit([]any{alSym("movz"), 16, 7, 0}, st)
		return xaBeA64ScrubStageSlotsLoop(0, cnt, fr, st1)
	}
}

// Lower `h.clo.new`: load static tag-4 closure pointer when 0 captures, else stage captures,
// call `rt_alloc_clo`, populate env slots with write barriers, and scrub staging slots.
func xaBeA64EmitCloNew(dstXloc any, args any, fnLblMap any, locMap any, vmap any, fr any, dataMap any, st any) any {
	fname := xaAirVCalleeName(args)
	envs := alTail(args)
	nenv := xaListLen(envs)
	if (nenv == 0) {
		clbl := xaBeA64CloLbl(fname, fnLblMap)
		if (clbl == nil) {
			panic(alCat("Unknown builtin closure: ", fname))
		} else {
			rD := func() any { if (xaBeA64OpGprId(dstXloc) >= 0) { return xaBeA64OpGprId(dstXloc) }; return 16 }()
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), rD, clbl}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("add-i"), rD, rD, 4}, __th_2)
			return xaBeA64StoreGpr(dstXloc, rD, __th_3)
		}
	} else {
		flbl := xaBeA64FnLbl(fname, fnLblMap)
		fh := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
		arity := func() any { if (fh == nil) { return 0 }; return nth(2, fh) }()
		cloOff := xaBeA64StageSlotOff(fr, 0)
		st1 := xaBeA64StageArgsLoop(envs, 1, xaBeA64FrStageStart(fr), locMap, vmap, fr, dataMap, st)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 0, flbl}, __th_1)
			__th_3 := xaBeA64EmitImm64(1, arity, __th_2)
			__th_4 := xaBeA64EmitImm64(2, nenv, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("movz"), 3, 7, 0}, __th_4)
			__th_6 := xaBeA64Emit([]any{alSym("bl"), "rt_alloc_clo"}, __th_5)
			return xaBeA64EmitStoreOff(alSym("x"), 0, 29, cloOff, 17, __th_6)
		}()
		__th_2 := xaBeA64EmitFillCloEnv(envs, 0, fr, __th_1)
		__th_3 := xaBeA64LoadGpr(alCons(alSym("mem"), cloOff), 0, __th_2)
		__th_4 := xaBeA64ScrubStageSlots(alWrap((1 + nenv)), fr, __th_3)
		return xaBeA64StoreGpr(dstXloc, 0, __th_4)
	}
}

// Direct fixed-arg call setup (a0..a7 -> x0..x7, d0..d7, overflow -> [x28 + 512..])
func xaBeA64SplitCallArgs(args any, gidx any, fidx any, eidx any, vmap any, valtbl any, locMap any, regPairs any, immRegs any, extras any) any {
	if (args == nil) {
		if (eidx > 1024) {
			panic(alCat("A64 call extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
		} else {
			return []any{reverse(regPairs), reverse(immRegs), reverse(extras), eidx}
		}
	} else {
		op := alHead(args)
		tag := xaAirVOpTag(op)
		oty := xaAirVOpType(op, valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		simdP := alEq(rk, alSym("simd"))
		targs := []any{"x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"}
		tfp := []any{"d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"}
		if alTruthy(fpOrSimd) {
			if (fidx < 8) {
				dstReg := nth(fidx, tfp)
				if alEq(tag, alSym("var")) {
					loc0 := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
					loc := func() any { if (alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
					return xaBeA64SplitCallArgs(
						alTail(args),
						gidx,
						alWrap((fidx + 1)),
						eidx,
						vmap,
						valtbl,
						locMap,
						alCons(alCons(dstReg, loc), regPairs),
						immRegs,
						extras,
					)
				} else {
					return xaBeA64SplitCallArgs(
						alTail(args),
						gidx,
						alWrap((fidx + 1)),
						eidx,
						vmap,
						valtbl,
						locMap,
						regPairs,
						alCons(alCons(dstReg, op), immRegs),
						extras,
					)
				}
			} else if (!(alTruthy(xaBeA64ExtraArgSlotOkP(eidx, rk)))) {
				panic(alCat("A64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeA64SplitCallArgs(
					alTail(args),
					gidx,
					alWrap((fidx + 1)),
					alWrap((eidx + func() any { if alTruthy(simdP) { return 2 }; return 1 }())),
					vmap,
					valtbl,
					locMap,
					regPairs,
					immRegs,
					alCons([]any{eidx, rk, op}, extras),
				)
			}
		} else if (gidx < 8) {
			dstReg := nth(gidx, targs)
			if alEq(tag, alSym("var")) {
				loc := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
				return xaBeA64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					eidx,
					vmap,
					valtbl,
					locMap,
					alCons(alCons(dstReg, loc), regPairs),
					immRegs,
					extras,
				)
			} else {
				return xaBeA64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					eidx,
					vmap,
					valtbl,
					locMap,
					regPairs,
					alCons(alCons(dstReg, op), immRegs),
					extras,
				)
			}
		} else {
			if (!(alTruthy(xaBeA64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("A64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeA64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					alWrap((eidx + 1)),
					vmap,
					valtbl,
					locMap,
					regPairs,
					immRegs,
					alCons([]any{eidx, alSym("gpr"), op}, extras),
				)
			}
		}
	}
}

// Store each overflow call argument (>8 GPR / >8 FPR) into `[x28 + 512 + 8*eidx]`, preserving saved `t0`.
func xaBeA64StoreExtraCallArgsLoop(extras any, t0 any, tmp0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeA64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("A64 call extra-args overflow at slot ", alStr(eidx))) }() }()
		op := nth(2, it)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				__th_1 := st
				__th_2 := xaBeA64LoadOpFpr(op, 30, locMap, vmap, fr, dataMap, __th_1)
				return xaBeA64EmitStoreOff(alSym("q"), 30, 28, off, 17, __th_2)
			} else if alEq(rk, alSym("fp")) {
				__th_1 := st
				__th_2 := xaBeA64LoadOpFpr(op, 30, locMap, vmap, fr, dataMap, __th_1)
				return xaBeA64EmitStoreOff(alSym("d"), 30, 28, off, 17, __th_2)
			} else {
				inT0P := (alEq(xaAirVOpTag(op), alSym("var")) &&
					alEqual(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), alCons(alSym("gpr"), t0)))
				st0 := func() any { if alTruthy(inT0P) { return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, st) }; return xaBeA64LoadOpGpr(op, t0, locMap, vmap, fr, nil, dataMap, st) }()
				return xaBeA64EmitStoreOff(alSym("x"), t0, 28, off, 17, st0)
			}
		}()
		return xaBeA64StoreExtraCallArgsLoop(alTail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1)
	}
}

// Spill overflow call arguments into `[x28 + 512..]` and store the qword count in `[x28 + 200]`.
func xaBeA64StoreExtraCallArgs(extras any, nQwords any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		t0 := xaBeA64PickGprTemp(nil)
		tmp0 := xaBeA64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, __th_1)
		__th_3 := xaBeA64StoreExtraCallArgsLoop(extras, t0, tmp0, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, __th_3)
		__th_5 := xaBeA64EmitImm64(16, nQwords, __th_4)
		return xaBeA64Emit([]any{alSym("str-x"), 16, 28, 200}, __th_5)
	}
}

// Load immediate GPR and FPR call arguments after register-to-register parcopies finish.
func xaBeA64LoadImmCallArgs(immRegs any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (immRegs == nil) {
		return st
	} else {
		it := alHead(immRegs)
		rname := alHead(it)
		op := alTail(it)
		gid := xaBeA64GprId(rname)
		if (gid >= 0) {
			return xaBeA64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeA64LoadConstReg(op, gid, nil, dataMap, st),
			)
		} else {
			fid := xaBeA64FprId(rname)
			return xaBeA64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeA64LoadOpFpr(op, fid, locMap, vmap, fr, dataMap, st),
			)
		}
	}
}

// Prepare arguments for a fixed-arity direct call: overflow args to `[x28 + 512..]`,
// cycle-free parcopy into `x0..x7` / `d0..d7`, then immediate loads.
func xaBeA64EmitFixedArgsSetup(args any, extraPairs any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sp := xaBeA64SplitCallArgs(args, 0, 0, 0, vmap, valtbl, locMap, nil, nil, nil)
	regPairs := xaAppendFast(nth(0, sp), extraPairs)
	immRegs := nth(1, sp)
	extras := nth(2, sp)
	nQwords := nth(3, sp)
	st1 := xaBeA64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st)
	movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "x16") }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("A64 call parcopy error: ", nth(1, movs)))
	} else {
		__th_1 := st1
		__th_2 := xaBeA64EmitParcopyMovs(movs, fr, __th_1)
		return xaBeA64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2)
	}
}

// MV Return / Receive (MV_REG_COUNT = 8 -> x0..x7; overflow 8+ in [x28 + 232..])
// Map multi-value return index 0..7 to its AAPCS64 return GPR (`"x0"`..`"x7"`).
func xaBeA64MvRegForIdx(i any) any {
	__xar_case_k := i
	switch __xar_case_k {
	case 0:
		return "x0"
	case 1:
		return "x1"
	case 2:
		return "x2"
	case 3:
		return "x3"
	case 4:
		return "x4"
	case 5:
		return "x5"
	case 6:
		return "x6"
	case 7:
		return "x7"
	default:
		return nil
	}
}

// Fill live secondary multi-value destinations with tagged nil when the callee returned a single value.
func xaBeA64EmitRecvFillNilXlocs(xlocs any, lives any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else {
		return xaBeA64EmitRecvFillNilXlocs(
			alTail(xlocs),
			alTail(lives),
			func() any { if alTruthy(alHead(lives)) { return xaBeA64StoreConstXloc(alHead(xlocs), []any{alSym("imm-nil")}, nil, nil, st) }; return st }(),
		)
	}
}

// Build parcopy pairs moving secondary return values (`x1..x7`) into live destination locations.
func xaBeA64MvBuildParcopy1to7(rawLocs any, lives any, idx any, acc any) any {
	if ((rawLocs == nil) || (lives == nil) || (idx >= 8)) {
		return reverse(acc)
	} else if alTruthy(alHead(lives)) {
		return xaBeA64MvBuildParcopy1to7(
			alTail(rawLocs),
			alTail(lives),
			alWrap((idx + 1)),
			alCons(alCons(alHead(rawLocs), xaBeA64MvRegForIdx(idx)), acc),
		)
	} else {
		return xaBeA64MvBuildParcopy1to7(alTail(rawLocs), alTail(lives), alWrap((idx + 1)), acc)
	}
}

// Clamp unused secondary return registers (`x1..x7`) to tagged nil (`x16 = 7`) using `csel` against `mv-count`.
func xaBeA64ClampMvRegsLoop(idx any, n any, maxN any, st any) any {
	if (idx > maxN) {
		return st
	} else {
		return xaBeA64ClampMvRegsLoop(
			alWrap((idx + 1)),
			n,
			maxN,
			func() any {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), 17, idx}, __th_1)
				return xaBeA64Emit([]any{alSym("csel"), idx, idx, 16, "gt"}, __th_2)
			}(),
		)
	}
}

// Bounds-check multi-value return index >=8 against the 4-qword thread-context mv-roots area (TC 232..263).
func xaBeA64MvOffOkP(idx any) any {
	return (alWrap((232 + alWrap((8 * alWrap((idx - 8)))))) < 264)
}

// Verify FP/SIMD return count fits within `d0..d7` (max 8 registers).
func xaBeA64FpRetCountOkP(n any) any {
	return (n <= 8)
}

// Receive multi-value return slots 8..11 from `[x28 + 232..256]`, clamping missing values to nil via `mv-count`.
func xaBeA64EmitRecvMvExtra8plus(xlocs any, lives any, idx any, fr any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else if (!alTruthy(xaBeA64MvOffOkP(idx))) {
		panic(alCat("A64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else if (!alTruthy(alHead(lives))) {
		return xaBeA64EmitRecvMvExtra8plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st)
	} else {
		xloc := alHead(xlocs)
		tmp1 := xaBeA64FrTmp1(fr)
		tcOff := alWrap((232 + alWrap((8 * alWrap((idx - 8))))))
		lnilR := xaBeA64NewLbl(".Lmv8n_", st)
		lnil := alHead(lnilR)
		ldoneR := xaBeA64NewLbl(".Lmv8d_", alTail(lnilR))
		ldone := alHead(ldoneR)
		st1 := func() any {
			__th_1 := alTail(ldoneR)
			__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 29, tmp1, 17, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), 16, idx}, __th_2)
			return xaBeA64Emit([]any{alSym("bcond"), "le", lnil}, __th_3)
		}()
		st2 := func() any {
			if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeA64EmitLoadOff(alSym("x"), alTail(xloc), 28, tcOff, 17, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, tcOff, 17, __th_1)
				return xaBeA64StoreGpr(xloc, 16, __th_2)
			}
		}()
		st3 := func() any {
			__th_1 := st2
			__th_2 := xaBeA64Emit([]any{alSym("b"), ldone}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("lbl"), lnil}, __th_2)
			__th_4 := xaBeA64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, __th_3)
			return xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_4)
		}()
		return xaBeA64EmitRecvMvExtra8plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st3)
	}
}

// Skip the first `n` elements of a list (used to slice return destinations 8+).
func xaBeA64DropFirstN(xs any, n any) any {
	if ((xs == nil) || (n <= 0)) {
		return xs
	} else {
		return xaBeA64DropFirstN(alTail(xs), alWrap((n - 1)))
	}
}

// Cycle-free multi-value GPR receiver shared by calls and catch handlers: checks `[x28+224] == x29`,
// nil-clamps `x1..x7`, runs parcopy, loads overflow slots 8..11, and clears the MV marker.
func xaBeA64EmitMvGprRecvCore(raLocs any, xlocs any, liveFlags any, fr any, skipClearMarkerP any, st any) any {
	n := xaListLen(xlocs)
	lsngR := xaBeA64NewLbl(".Lmvsng_", st)
	lsng := alHead(lsngR)
	ldoneR := xaBeA64NewLbl(".Lmvdon_", alTail(lsngR))
	ldone := alHead(ldoneR)
	xloc0 := alHead(xlocs)
	live0 := alHead(liveFlags)
	tmp0 := xaBeA64FrTmp0(fr)
	tmp1 := xaBeA64FrTmp1(fr)
	pairs17 := xaBeA64MvBuildParcopy1to7(alTail(raLocs), alTail(liveFlags), 1, nil)
	movs17 := func() any { if (pairs17 == nil) { return nil }; return xaAirRaResolveParcopy(pairs17, "x16") }()
	maxReg := func() any { if (n > 8) { return 7 }; return alWrap((n - 1)) }()
	st1 := func() any {
		__th_1 := alTail(ldoneR)
		__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 224}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 29}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("bcond"), "ne", lsng}, __th_3)
		__th_5 := xaBeA64EmitStoreOff(alSym("x"), 0, 29, tmp0, 17, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 17, 28, 216}, __th_5)
		__th_7 := xaBeA64EmitStoreOff(alSym("x"), 17, 29, tmp1, 17, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("movz"), 16, 7, 0}, __th_7)
		return xaBeA64ClampMvRegsLoop(1, maxReg, 7, __th_8)
	}()
	st2 := func() any { if (pairp(movs17) && alEq(alHead(movs17), alSym("err"))) { return func() any { panic(alCat("A64 MV recv parcopy error: ", nth(1, movs17))) }() }; return xaBeA64EmitParcopyMovs(movs17, fr, st1) }()
	rest8 := xaBeA64DropFirstN(xlocs, 8)
	rest8L := xaBeA64DropFirstN(liveFlags, 8)
	st3 := xaBeA64EmitRecvMvExtra8plus(rest8, rest8L, 8, fr, st2)
	st4 := func() any {
		if alTruthy(live0) {
			__th_1 := st3
			__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 29, tmp0, 17, __th_1)
			return xaBeA64StoreGpr(xloc0, 16, __th_2)
		} else {
			return st3
		}
	}()
	st5 := func() any {
		__th_1 := st4
		__th_2 := xaBeA64Emit([]any{alSym("b"), ldone}, __th_1)
		return xaBeA64Emit([]any{alSym("lbl"), lsng}, __th_2)
	}()
	st6 := func() any { if alTruthy(live0) { return xaBeA64StoreGpr(xloc0, 0, st5) }; return st5 }()
	st7 := func() any {
		__th_1 := st6
		__th_2 := xaBeA64EmitRecvFillNilXlocs(alTail(xlocs), alTail(liveFlags), __th_1)
		return xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_2)
	}()
	if alTruthy(skipClearMarkerP) {
		return st7
	} else {
		return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st7)
	}
}

// Check whether a named vreg is live according to RA intervals.
func xaBeA64VnameLiveP(vname any, vmap any, liveM any) any {
	vid := alGet(vmap, vname)
	return ((!(vid == nil)) && alHas(liveM, vid))
}

// Partition call return destinations into GPR return lanes and `d0..d7` FP/SIMD parcopy pairs.
func xaBeA64SplitRecvDsts(dsts any, locMap any, vmap any, fr any, fidx any, gprRa any, gprXl any, gprLive any, fpPairs any) any {
	if (dsts == nil) {
		return []any{reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)}
	} else {
		d := alHead(dsts)
		dname := xaAirVDstName(d)
		dty := xaAirVDstType(d)
		rk := xaAirRaRepKind(xaAirRaNormRep(dty))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		vid := alGet(vmap, dname)
		liveP := alHas(xaBeA64FrLiveM(fr), vid)
		loc0 := alGet(locMap, vid)
		loc := func() any { if (alEq(rk, alSym("simd")) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
		tfp := []any{"d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"}
		if alTruthy(fpOrSimd) {
			if (!(alTruthy(xaBeA64FpRetCountOkP(alWrap((fidx + 1)))))) {
				panic(alCat("A64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", alStr(fidx)))
			} else {
				np := func() any { if alTruthy(liveP) { return alCons(alCons(loc, nth(fidx, tfp)), fpPairs) }; return fpPairs }()
				return xaBeA64SplitRecvDsts(
					alTail(dsts),
					locMap,
					vmap,
					fr,
					alWrap((fidx + 1)),
					gprRa,
					gprXl,
					gprLive,
					np,
				)
			}
		} else {
			return xaBeA64SplitRecvDsts(
				alTail(dsts),
				locMap,
				vmap,
				fr,
				fidx,
				alCons(loc, gprRa),
				alCons(xaBeA64ResolveLoc(loc, fr), gprXl),
				alCons(liveP, gprLive),
				fpPairs,
			)
		}
	}
}

// Lower single- or multi-value call return reception across both FPR and GPR/TC return lanes.
func xaBeA64EmitRecvResults(dsts any, locMap any, vmap any, fr any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		sp := xaBeA64SplitRecvDsts(dsts, locMap, vmap, fr, 0, nil, nil, nil, nil)
		gprRa := nth(0, sp)
		gprXl := nth(1, sp)
		gprLive := nth(2, sp)
		fpPairs := nth(3, sp)
		fpMovs := func() any { if (fpPairs == nil) { return nil }; return xaAirRaResolveParcopy(fpPairs, "x16") }()
		st1 := func() any { if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) { return func() any { panic(alCat("A64 recv FP parcopy error: ", nth(1, fpMovs))) }() }; return xaBeA64EmitParcopyMovs(fpMovs, fr, st) }()
		ng := xaListLen(gprXl)
		if (ng == 0) {
			return st1
		} else if (ng == 1) {
			if alTruthy(alHead(gprLive)) {
				return xaBeA64StoreGpr(alHead(gprXl), 0, st1)
			} else {
				return st1
			}
		} else {
			return xaBeA64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, nil, st1)
		}
	}
}

// Compute the base pointer to GC-staged argv slots (or 0 when `argc == 0`) into `reg`.
func xaBeA64EmitArgvPtr(reg any, argc any, fr any, st any) any {
	if (argc == 0) {
		return xaBeA64Emit([]any{alSym("movz"), reg, 0, 0}, st)
	} else {
		return xaBeA64EmitAddOff(reg, 29, xaBeA64StageArgvOff(fr, argc), 17, st)
	}
}

// Check whether all closure-call arguments are GPR/val (eligible for the inline direct `blr` fast path).
func xaBeA64ArgsAllGprP(args any, valtbl any) any {
	if (args == nil) {
		return true
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return nil
		} else {
			return xaBeA64ArgsAllGprP(alTail(args), valtbl)
		}
	}
}

// Lower `call.clo` / `h.mv.call`: inline tag-4 + arity check with direct `blr` for <=8 GPR args,
// falling back to GC-staged argv + `rt_call_clo` for variadic, mismatched, or multi-value calls.
func xaBeA64EmitCallClo(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	opClo := alHead(args)
	cargs := alTail(args)
	argc := xaListLen(cargs)
	if ((argc <= 8) && (xaListLen(dsts) <= 1) && alTruthy(xaBeA64ArgsAllGprP(cargs, valtbl))) {
		lslowR := xaBeA64NewLbl(".Lccslw_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeA64NewLbl(".Lccdn_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		st1a := func() any {
			__th_1 := st0
			__th_2 := xaBeA64LoadOpGpr(opClo, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("and-bm"), 17, 16, 0, 2}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("cmp-i"), 17, 4}, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("bcond"), "ne", lslow}, __th_4)
			return xaBeA64Emit([]any{alSym("ldur-x"), 17, 16, 12}, __th_5)
		}()
		st1 := func() any {
			if (argc == 0) {
				return xaBeA64Emit([]any{alSym("cbnz"), 17, lslow}, st1a)
			} else {
				__th_1 := st1a
				__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), 17, argc}, __th_1)
				return xaBeA64Emit([]any{alSym("bcond"), "ne", lslow}, __th_2)
			}
		}()
		cloPair := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return []any{alCons("x9", alGet(locMap, alGet(vmap, xaAirVOpArg1(opClo))))} }; return nil }()
		st2 := xaBeA64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1)
		st3 := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return st2 }; return xaBeA64LoadOpGpr(opClo, 9, locMap, vmap, fr, nil, dataMap, st2) }()
		st4 := func() any {
			__th_1 := st3
			__th_2 := xaBeA64Emit([]any{alSym("ldur-x"), 16, 9, 4}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("blr"), 16}, __th_2)
			return xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_3)
		}()
		st5a := xaBeA64StageArgvLoop(
			cargs,
			0,
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			[]any{alCons([]any{alSym("lbl"), lslow}, nth(1, st4)), nth(0, st4), nth(2, st4)},
		)
		st5b := func() any {
			__th_1 := st5a
			__th_2 := xaBeA64LoadOpGpr(opClo, 0, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64EmitImm64(1, argc, __th_2)
			__th_4 := xaBeA64EmitArgvPtr(2, argc, fr, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("bl"), "rt_call_clo"}, __th_4)
			__th_6 := xaBeA64ScrubStageSlots(argc, fr, __th_5)
			return xaBeA64Emit([]any{alSym("b"), ldone}, __th_6)
		}()
		st5 := []any{nth(1, st5b), nth(0, st5b), nth(2, st5b)}
		return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st5)
	} else {
		st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st) }; return st }()
		st1 := xaBeA64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		st2 := xaBeA64LoadOpGpr(opClo, 0, locMap, vmap, fr, nil, dataMap, st1)
		__th_1 := func() any {
			__th_1 := st2
			__th_2 := xaBeA64EmitImm64(1, argc, __th_1)
			__th_3 := xaBeA64EmitArgvPtr(2, argc, fr, __th_2)
			return xaBeA64Emit([]any{alSym("bl"), "rt_call_clo"}, __th_3)
		}()
		__th_2 := xaBeA64ScrubStageSlots(argc, fr, __th_1)
		return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	}
}

// Lower `call.rt` via GC-staged `(argc, argv)` for variadic runtime entries or fixed AAPCS64 register setup.
func xaBeA64EmitCallRt(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	rtName := xaAirVCalleeName(args)
	cargs := alTail(args)
	varP := xaBeA64RtVariadicP(rtName)
	st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st) }; return st }()
	if alTruthy(varP) {
		argc := xaListLen(cargs)
		st1 := xaBeA64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeA64EmitImm64(0, argc, __th_1)
			__th_3 := xaBeA64EmitArgvPtr(1, argc, fr, __th_2)
			return xaBeA64Emit([]any{alSym("bl"), rtName}, __th_3)
		}()
		__th_2 := xaBeA64ScrubStageSlots(argc, fr, __th_1)
		return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	} else {
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeA64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("bl"), rtName}, __th_2)
		}()
		return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st1)
	}
}

// Write tagged nil into RA-scheduled dead GC slots before arena exit to avoid evacuating dead arena objects.
func xaBeA64EmitScrubList(locs any, fr any, st any) any {
	if (locs == nil) {
		return st
	} else {
		xloc := xaBeA64ResolveLoc(alHead(locs), fr)
		return xaBeA64EmitScrubList(
			alTail(locs),
			fr,
			xaBeA64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, st),
		)
	}
}

// Look up the GC locations scheduled for scrubbing at an arena-exit instruction position.
func xaBeA64FindScrubLocs(aePos any, plan any) any {
	if (plan == nil) {
		return nil
	} else if (nth(0, alHead(plan)) == aePos) {
		return nth(1, alHead(plan))
	} else {
		return xaBeA64FindScrubLocs(aePos, alTail(plan))
	}
}

// Copy evacuated multi-value results from GC staging slots into `h.arena.exit` destinations.
func xaBeA64MoveStageToDsts(dsts any, idx any, argc any, fr any, locMap any, vmap any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		d := alHead(dsts)
		xloc := xaBeA64VregLoc(xaAirVDstName(d), locMap, vmap, fr)
		st1 := func() any { if (idx < argc) { return xaBeA64MovXloc(xloc, alCons(alSym("mem"), xaBeA64StageSlotOff(fr, idx)), fr, st) }; return xaBeA64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, st) }()
		return xaBeA64MoveStageToDsts(alTail(dsts), alWrap((idx + 1)), argc, fr, locMap, vmap, st1)
	}
}

// Lower `h.arena.exit`: scrub dead arena slots and call `rt_arena_exit` (single) or stage + `rt_arena_exit_mv` (multi).
func xaBeA64EmitArenaExit(dsts any, args any, ipos any, raRes any, locMap any, vmap any, fr any, dataMap any, st any) any {
	nd := xaListLen(dsts)
	slocs := xaBeA64FindScrubLocs(ipos, xaAirRaResScrubPlan(raRes))
	if (nd <= 1) {
		st1 := func() any { if pairp(args) { return xaBeA64LoadOpGpr(alHead(args), 0, locMap, vmap, fr, nil, dataMap, st) }; return xaBeA64Emit([]any{alSym("movz"), 0, 7, 0}, st) }()
		st2 := xaBeA64EmitScrubList(slocs, fr, st1)
		st3 := xaBeA64Emit([]any{alSym("bl"), "rt_arena_exit"}, st2)
		if (nd == 1) {
			return xaBeA64StoreGpr(xaBeA64VregLoc(xaAirVDstName(alHead(dsts)), locMap, vmap, fr), 0, st3)
		} else {
			return st3
		}
	} else {
		argc := xaListLen(args)
		__th_1 := st
		__th_2 := xaBeA64StageArgsLoop(args, 0, xaBeA64FrStageStart(fr), locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64EmitScrubList(slocs, fr, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("bl"), "rt_arena_exit_mv"}, __th_3)
		__th_5 := xaBeA64MoveStageToDsts(dsts, 0, argc, fr, locMap, vmap, __th_4)
		return xaBeA64ScrubStageSlots(argc, fr, __th_5)
	}
}

// Lower `h.catch.enter`: push a 32-byte catch frame (prev, x29, sp, handler-pc) onto the
// thread-context catch stack (`[x28 + 208]`) with overflow trap to `rt_err_catch_depth`.
func xaBeA64EmitCatchEnter(args any, blkLblMap any, bmap any, st any) any {
	bref := alHead(args)
	hbid := alGet(bmap, xaAirVOpArg1(bref))
	hlbl := alGet(blkLblMap, hbid)
	lzR := xaBeA64NewLbl(".Lctz_", st)
	lzer := alHead(lzR)
	lpR := xaBeA64NewLbl(".Lctp_", alTail(lzR))
	lpush := alHead(lpR)
	leR := xaBeA64NewLbl(".Lcte_", alTail(lpR))
	lerr := alHead(leR)
	__th_1 := alTail(leR)
	__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 1, 28, 208}, __th_1)
	__th_3 := xaBeA64Emit([]any{alSym("cbz"), 1, lzer}, __th_2)
	__th_4 := xaBeA64Emit([]any{alSym("add-i"), 2, 1, 32}, __th_3)
	__th_5 := xaBeA64EmitAddOff(0, 28, 63392, 17, __th_4)
	__th_6 := xaBeA64Emit([]any{alSym("cmp-r"), 2, 0}, __th_5)
	__th_7 := xaBeA64Emit([]any{alSym("bcond"), "cs", lerr}, __th_6)
	__th_8 := xaBeA64EmitCold([]any{alSym("lbl"), lerr}, __th_7)
	__th_9 := xaBeA64EmitCold([]any{alSym("bl"), "rt_err_catch_depth"}, __th_8)
	__th_10 := xaBeA64EmitCold([]any{alSym("brk"), 0}, __th_9)
	__th_11 := xaBeA64Emit([]any{alSym("b"), lpush}, __th_10)
	__th_12 := xaBeA64Emit([]any{alSym("lbl"), lzer}, __th_11)
	__th_13 := xaBeA64EmitAddOff(2, 28, 8704, 17, __th_12)
	__th_14 := xaBeA64Emit([]any{alSym("lbl"), lpush}, __th_13)
	__th_15 := xaBeA64Emit([]any{alSym("str-x"), 1, 2, 0}, __th_14)
	__th_16 := xaBeA64Emit([]any{alSym("str-x"), 29, 2, 8}, __th_15)
	__th_17 := xaBeA64Emit([]any{alSym("mov-rr"), 0, 31}, __th_16)
	__th_18 := xaBeA64Emit([]any{alSym("str-x"), 0, 2, 16}, __th_17)
	__th_19 := xaBeA64Emit([]any{alSym("adr-lbl"), 0, hlbl}, __th_18)
	__th_20 := xaBeA64Emit([]any{alSym("str-x"), 0, 2, 24}, __th_19)
	return xaBeA64Emit([]any{alSym("str-x"), 2, 28, 208}, __th_20)
}

// Scalar FP & Conversions
// Lower 3-address scalar FP binary ops (`l.fadd/fsub/fmul/fdiv`), promoting f32 through f64 to match x64 semantics.
func xaBeA64EmitFprBinop(ffOp any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any, ety any, f32P any) any {
	dx := xaBeA64OpFprId(dstXloc)
	aXloc := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ax := func() any { if (aXloc == nil) { return -1 }; return xaBeA64OpFprId(aXloc) }()
	bx := func() any { if (bXloc == nil) { return -1 }; return xaBeA64OpFprId(bXloc) }()
	rD := func() any { if (dx >= 0) { return dx }; return 30 }()
	sameAb := ((ax >= 0) && (bx >= 0) && (ax == bx) && alEq(xaAirVOpTag(opA), alSym("var")))
	ra := func() any {
		if ((ax >= 0) && (!alTruthy(f32P))) {
			return ax
		} else if (rD == 30) {
			return 31
		} else {
			return 30
		}
	}()
	s0 := func() any { if ((ax >= 0) && (!alTruthy(f32P))) { return st }; return xaBeA64LoadOpFprTyped(opA, ety, ra, locMap, vmap, fr, dataMap, st) }()
	rb := func() any {
		if alTruthy(sameAb) {
			return ra
		} else if ((bx >= 0) && (!alTruthy(f32P))) {
			return bx
		} else {
			if (ra == 31) {
				return 30
			} else {
				return 31
			}
		}
	}()
	s1 := func() any { if (alTruthy(sameAb) || ((bx >= 0) && (!alTruthy(f32P)))) { return s0 }; return xaBeA64LoadOpFprTyped(opB, ety, rb, locMap, vmap, fr, dataMap, s0) }()
	s2 := func() any {
		if alTruthy(f32P) {
			s1a := xaBeA64Emit([]any{alSym("fcvt-ds"), ra, ra}, s1)
			s1b := func() any { if alTruthy(sameAb) { return s1a }; return xaBeA64Emit([]any{alSym("fcvt-ds"), rb, rb}, s1a) }()
			__th_1 := s1b
			__th_2 := xaBeA64Emit([]any{ffOp, rD, ra, rb}, __th_1)
			return xaBeA64Emit([]any{alSym("fcvt-sd"), rD, rD}, __th_2)
		} else {
			return xaBeA64Emit([]any{ffOp, rD, ra, rb}, s1)
		}
	}()
	return xaBeA64StoreFpr(dstXloc, rD, fr, s2)
}

// Find the allocated FPR of an AIR operand, or report that it needs materialization.
func xaBeA64OpFprReg(op any, locMap any, vmap any, fr any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr))
	} else {
		return -1
	}
}

// Feed allocated operands directly to FMADD. Use d30/d31 for missing inputs and borrow
// a third register only when all inputs and the result lack registers.
func xaBeA64EmitFma(dstXloc any, d0Ty any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	f32P := alEqual(alStr(d0Ty), "f32")
	ety := func() any { if alTruthy(f32P) { return "f32" }; return "f64" }()
	dx := xaBeA64OpFprId(dstXloc)
	ax := xaBeA64OpFprReg(opA, locMap, vmap, fr)
	bx := xaBeA64OpFprReg(opB, locMap, vmap, fr)
	cx := xaBeA64OpFprReg(opC, locMap, vmap, fr)
	rD := func() any { if (dx >= 0) { return dx }; return 30 }()
	ra := func() any { if (ax >= 0) { return ax }; return 30 }()
	rb := func() any {
		if (bx >= 0) {
			return bx
		} else if (ax < 0) {
			return 31
		} else {
			return 30
		}
	}()
	borrowP := ((cx < 0) && (ax < 0) && (bx < 0) && (dx < 0))
	rc := func() any {
		if (cx >= 0) {
			return cx
		} else if ((ax >= 0) && (bx >= 0)) {
			return 30
		} else if ((ax >= 0) || (bx >= 0)) {
			return 31
		} else if alTruthy(borrowP) {
			return xaBeA64PickFprTemp([]any{30, 31})
		} else {
			return dx
		}
	}()
	tmp1 := xaBeA64FrTmp1(fr)
	s0 := func() any { if alTruthy(borrowP) { return xaBeA64FprSaveSt(fr, 29, tmp1, rc, st) }; return st }()
	s1 := func() any { if (ax < 0) { return xaBeA64LoadOpFprTyped(opA, ety, ra, locMap, vmap, fr, dataMap, s0) }; return s0 }()
	s2 := func() any { if (bx < 0) { return xaBeA64LoadOpFprTyped(opB, ety, rb, locMap, vmap, fr, dataMap, s1) }; return s1 }()
	s3 := func() any { if (cx < 0) { return xaBeA64LoadOpFprTyped(opC, ety, rc, locMap, vmap, fr, dataMap, s2) }; return s2 }()
	s4 := xaBeA64Emit(
		[]any{
			func() any { if alTruthy(f32P) { return alSym("fmadd-s") }; return alSym("fmadd-d") }(),
			rD,
			ra,
			rb,
			rc,
		},
		s3,
	)
	s5 := func() any { if alTruthy(borrowP) { return xaBeA64FprRestSt(fr, rc, 29, tmp1, s4) }; return s4 }()
	return xaBeA64StoreFpr(dstXloc, rD, fr, s5)
}

// Convert directly from an allocated FP source, materializing only spilled or immediate operands.
func xaBeA64EmitFcvt(opc any, ety any, dst any, op any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dx := xaBeA64OpFprId(dst)
	rd := func() any { if (dx >= 0) { return dx }; return 30 }()
	sx := xaBeA64OpFprReg(op, locMap, vmap, fr)
	rs := func() any { if (sx >= 0) { return sx }; return rd }()
	s0 := func() any { if (sx >= 0) { return st }; return xaBeA64LoadOpFprTyped(op, ety, rs, locMap, vmap, fr, dataMap, st) }()
	return xaBeA64StoreFpr(dst, rd, fr, xaBeA64Emit([]any{opc, rd, rs}, s0))
}

// Emit `fcmp-d` (promoting f32 operands via `fcvt-ds`) into NZCV flags and return the normalized predicate.
func xaBeA64EmitFcmpFlags(args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasPred := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))
	pred0 := func() any { if alTruthy(hasPred) { return stringDowncase(xaAirVOpArg1(alHead(args))) }; return "eq" }()
	pred := func() any {
		if alEqual(pred0, "==") {
			return "eq"
		} else if alEqual(pred0, "!=") {
			return "une"
		} else if alEqual(pred0, "<") {
			return "olt"
		} else if alEqual(pred0, "<=") {
			return "ole"
		} else if alEqual(pred0, ">") {
			return "ogt"
		} else if alEqual(pred0, ">=") {
			return "oge"
		} else {
			return pred0
		}
	}()
	rem := func() any { if alTruthy(hasPred) { return alTail(args) }; return args }()
	opA := nth(0, rem)
	opB := nth(1, rem)
	f32P := alOr(
		xaAirVTypeIsP(xaAirVOpType(opA, valtbl), "f32"),
		func() any {
			return xaAirVTypeIsP(xaAirVOpType(opB, valtbl), "f32")
		},
	)
	ax := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
	bx := func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) }; return -1 }()
	la := func() any { if ((ax >= 0) && (!alTruthy(f32P))) { return ax }; return 30 }()
	rb := func() any { if ((bx >= 0) && (!alTruthy(f32P))) { return bx }; return 31 }()
	s0 := func() any {
		if (la == 30) {
			return xaBeA64LoadOpFprTyped(
				opA,
				func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
				30,
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
		} else {
			return st
		}
	}()
	s0b := func() any { if alTruthy(f32P) { return xaBeA64Emit([]any{alSym("fcvt-ds"), 30, 30}, s0) }; return s0 }()
	s1 := func() any {
		if (rb == 31) {
			return xaBeA64LoadOpFprTyped(
				opB,
				func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
				31,
				locMap,
				vmap,
				fr,
				dataMap,
				s0b,
			)
		} else {
			return s0b
		}
	}()
	__th_1 := func() any { if alTruthy(f32P) { return xaBeA64Emit([]any{alSym("fcvt-ds"), 31, 31}, s1) }; return s1 }()
	__th_2 := xaBeA64Emit([]any{alSym("fcmp-d"), la, rb}, __th_1)
	return alCons(pred, __th_2)
}

// Map IEEE-754 float predicates representable by a single ARMv8 condition code after `fcmp-d` (all except `ueq`/`one`).
func xaBeA64FcmpSingleCc(pred any) any {
	if (alEqual(pred, "oeq") || alEqual(pred, "eq")) {
		return "eq"
	} else if (alEqual(pred, "une") || alEqual(pred, "ne")) {
		return "ne"
	} else if (alEqual(pred, "olt") || alEqual(pred, "lt")) {
		return "mi"
	} else if (alEqual(pred, "ole") || alEqual(pred, "le")) {
		return "ls"
	} else if (alEqual(pred, "ogt") || alEqual(pred, "gt")) {
		return "gt"
	} else if (alEqual(pred, "oge") || alEqual(pred, "ge")) {
		return "ge"
	} else if alEqual(pred, "ult") {
		return "lt"
	} else if alEqual(pred, "ule") {
		return "le"
	} else if alEqual(pred, "ugt") {
		return "hi"
	} else if alEqual(pred, "uge") {
		return "pl"
	} else if alEqual(pred, "ord") {
		return "vc"
	} else if alEqual(pred, "uno") {
		return "vs"
	} else {
		return nil
	}
}

// Materialize an IEEE-754 floating-point comparison to 0/1 via `cset` (combining two `cset`s for `ueq`/`one`).
func xaBeA64EmitFcmp(dstXloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	res := xaBeA64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st)
	pred := alHead(res)
	s0 := alTail(res)
	dg := xaBeA64OpGprId(dstXloc)
	rD := func() any { if (dg >= 0) { return dg }; return 16 }()
	cc1 := xaBeA64FcmpSingleCc(pred)
	s1 := func() any {
		if (!(cc1 == nil)) {
			return xaBeA64Emit([]any{alSym("cset"), rD, cc1}, s0)
		} else if alEqual(pred, "ueq") {
			__th_1 := s0
			__th_2 := xaBeA64Emit([]any{alSym("cset"), 17, "eq"}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cset"), rD, "vs"}, __th_2)
			return xaBeA64Emit([]any{alSym("orr-r"), rD, rD, 17}, __th_3)
		} else {
			__th_1 := s0
			__th_2 := xaBeA64Emit([]any{alSym("cset"), 17, "mi"}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cset"), rD, "gt"}, __th_2)
			return xaBeA64Emit([]any{alSym("orr-r"), rD, rD, 17}, __th_3)
		}
	}()
	return xaBeA64StoreGpr(dstXloc, rD, s1)
}

// Atomic ops (<64b or 64b via ldaxr/stlxr)
func xaBeA64EmitAtomic(kind any, mty any, dsts any, args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	opBase := nth(0, args)
	opOff := nth(1, args)
	isCas := alEqual(kind, "cas")
	isXadd := alEqual(kind, "xadd")
	opOld := func() any { if alTruthy(isCas) { return nth(2, args) }; return nil }()
	opVal := func() any { if alTruthy(isCas) { return nth(3, args) }; return nth(2, args) }()
	d0Xloc := func() any { if pairp(dsts) { return xaBeA64VregLoc(xaAirVDstName(nth(0, dsts)), locMap, vmap, fr) }; return nil }()
	d1Xloc := func() any { if (alTruthy(isCas) && (xaListLen(dsts) >= 2)) { return xaBeA64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	og := func() any { if alEq(xaAirVOpTag(opOff), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	oldg := func() any { if (alTruthy(isCas) && alEq(xaAirVOpTag(opOld), alSym("var"))) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr)) }; return -1 }()
	vg := func() any { if alEq(xaAirVOpTag(opVal), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) }; return -1 }()
	f0 := func() any { if (bg >= 0) { return []any{bg} }; return nil }()
	f1 := func() any { if (og >= 0) { return alCons(og, f0) }; return f0 }()
	f2 := func() any { if (oldg >= 0) { return alCons(oldg, f1) }; return f1 }()
	forbIn := func() any { if (vg >= 0) { return alCons(vg, f2) }; return f2 }()
	t0 := xaBeA64PickGprTemp(forbIn)
	t1 := xaBeA64PickGprTemp(alCons(t0, forbIn))
	t2 := xaBeA64PickGprTemp(alCons(t1, alCons(t0, forbIn)))
	t3 := xaBeA64PickGprTemp(alCons(t2, alCons(t1, alCons(t0, forbIn))))
	tmp0 := xaBeA64FrTmp0(fr)
	tmp1 := xaBeA64FrTmp1(fr)
	tmp2 := xaBeA64FrTmp2(fr)
	tmp3 := xaBeA64FrTmp3(fr)
	ldaxrOp := func() any {
		if (alEqual(mty, "b1") || alEqual(mty, "i8")) {
			return alSym("ldaxr-b")
		} else if alEqual(mty, "i16") {
			return alSym("ldaxr-h")
		} else if (alEqual(mty, "i32") || alEqual(mty, "f32")) {
			return alSym("ldaxr-w")
		} else {
			return alSym("ldaxr-x")
		}
	}()
	stlxrOp := func() any {
		if (alEqual(mty, "b1") || alEqual(mty, "i8")) {
			return alSym("stlxr-b")
		} else if alEqual(mty, "i16") {
			return alSym("stlxr-h")
		} else if (alEqual(mty, "i32") || alEqual(mty, "f32")) {
			return alSym("stlxr-w")
		} else {
			return alSym("stlxr-x")
		}
	}()
	lloopR := xaBeA64NewLbl(".Latlp_", st)
	lloop := alHead(lloopR)
	lfailR := xaBeA64NewLbl(".Latfl_", alTail(lloopR))
	lfail := alHead(lfailR)
	ldoneR := xaBeA64NewLbl(".Latdn_", alTail(lfailR))
	ldone := alHead(ldoneR)
	s0 := func() any {
		__th_1 := alTail(ldoneR)
		__th_2 := xaBeA64Emit([]any{alSym("stp-pre"), t2, t3, 31, -2}, __th_1)
		__th_3 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp0, 17, __th_2)
		return xaBeA64EmitStoreOff(alSym("x"), t1, 29, tmp1, 17, __th_3)
	}()
	s1 := func() any {
		if alEqual(mty, "f32") {
			__th_1 := s0
			__th_2 := xaBeA64LoadOpFprTyped(opVal, "f32", 30, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("fmov-xs"), t0, 30}, __th_2)
		} else if alEqual(mty, "f64") {
			__th_1 := s0
			__th_2 := xaBeA64LoadOpFpr(opVal, 30, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("fmov-xd"), t0, 30}, __th_2)
		} else {
			return xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, s0)
		}
	}()
	s1b := func() any {
		if alEqual(mty, "b1") {
			__th_1 := s1
			__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), t0, 0}, __th_1)
			return xaBeA64Emit([]any{alSym("cset"), t0, "ne"}, __th_2)
		} else {
			return s1
		}
	}()
	s2 := func() any {
		if alTruthy(isCas) {
			stO := func() any {
				if alEqual(mty, "f32") {
					__th_1 := s1b
					__th_2 := xaBeA64LoadOpFprTyped(opOld, "f32", 30, locMap, vmap, fr, dataMap, __th_1)
					return xaBeA64Emit([]any{alSym("fmov-xs"), t1, 30}, __th_2)
				} else if alEqual(mty, "f64") {
					__th_1 := s1b
					__th_2 := xaBeA64LoadOpFpr(opOld, 30, locMap, vmap, fr, dataMap, __th_1)
					return xaBeA64Emit([]any{alSym("fmov-xd"), t1, 30}, __th_2)
				} else {
					return xaBeA64LoadOpGpr(opOld, t1, locMap, vmap, fr, nil, dataMap, s1b)
				}
			}()
			if alEqual(mty, "b1") {
				__th_1 := stO
				__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), t1, 0}, __th_1)
				return xaBeA64Emit([]any{alSym("cset"), t1, "ne"}, __th_2)
			} else if alEqual(mty, "i8") {
				return xaBeA64Emit([]any{alSym("and-bm"), t1, t1, 0, 7}, stO)
			} else if alEqual(mty, "i16") {
				return xaBeA64Emit([]any{alSym("and-bm"), t1, t1, 0, 15}, stO)
			} else if (alEqual(mty, "i32") || alEqual(mty, "f32")) {
				return xaBeA64Emit([]any{alSym("and-bm"), t1, t1, 0, 31}, stO)
			} else {
				return stO
			}
		} else {
			return s1b
		}
	}()
	s3 := func() any {
		__th_1 := s2
		__th_2 := xaBeA64EmitAddrAdd(t2, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("lbl"), lloop}, __th_2)
		return xaBeA64Emit([]any{ldaxrOp, 16, t2}, __th_3)
	}()
	s4 := func() any {
		if alTruthy(isCas) {
			__th_1 := s3
			__th_2 := xaBeA64Emit([]any{alSym("cmp-r"), 16, t1}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("bcond"), "ne", lfail}, __th_2)
			return xaBeA64Emit([]any{alSym("mov-rr"), 17, t0}, __th_3)
		} else if alTruthy(isXadd) {
			return xaBeA64Emit([]any{alSym("add-r"), 17, 16, t0}, s3)
		} else {
			return xaBeA64Emit([]any{alSym("mov-rr"), 17, t0}, s3)
		}
	}()
	s5 := func() any {
		__th_1 := s4
		__th_2 := xaBeA64Emit([]any{stlxrOp, t3, 17, t2}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("cbnz"), t3, lloop}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("movz"), 17, 1, 0}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("b"), ldone}, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("lbl"), lfail}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("clrex")}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("movz"), 17, 0, 0}, __th_7)
		__th_9 := xaBeA64Emit([]any{alSym("lbl"), ldone}, __th_8)
		__th_10 := xaBeA64Emit([]any{alSym("dmb-ish")}, __th_9)
		__th_11 := xaBeA64Emit([]any{alSym("ldp-post"), t2, t3, 31, 2}, __th_10)
		__th_12 := xaBeA64Emit([]any{alSym("mov-rr"), t0, 16}, __th_11)
		__th_13 := xaBeA64Emit([]any{alSym("mov-rr"), t1, 17}, __th_12)
		__th_14 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp3, 17, __th_13)
		__th_15 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp0, 17, __th_14)
		__th_16 := xaBeA64EmitStoreOff(alSym("x"), t1, 29, tmp0, 17, __th_15)
		return xaBeA64EmitLoadOff(alSym("x"), t1, 29, tmp1, 17, __th_16)
	}()
	s6 := func() any {
		if (d0Xloc == nil) {
			return s5
		} else {
			sr := func() any {
				__th_1 := s5
				return xaBeA64EmitLoadOff(alSym("x"), 16, 29, tmp3, 17, __th_1)
			}()
			if alEqual(mty, "f32") {
				__th_1 := sr
				__th_2 := xaBeA64Emit([]any{alSym("fmov-sx"), 30, 16}, __th_1)
				return xaBeA64StoreFpr(d0Xloc, 30, fr, __th_2)
			} else if alEqual(mty, "f64") {
				__th_1 := sr
				__th_2 := xaBeA64Emit([]any{alSym("fmov-dx"), 30, 16}, __th_1)
				return xaBeA64StoreFpr(d0Xloc, 30, fr, __th_2)
			} else {
				__th_1 := sr
				__th_2 := xaBeA64WrapRegWidth(16, mty, (!(alEqual(mty, "b1"))), __th_1)
				return xaBeA64StoreGpr(d0Xloc, 16, __th_2)
			}
		}
	}()
	if (d1Xloc == nil) {
		return s6
	} else {
		__th_1 := s6
		__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 29, tmp0, 17, __th_1)
		return xaBeA64StoreGpr(d1Xloc, 16, __th_2)
	}
}

// SIMD: AIR-L `v.*` ops lower to AArch64 AdvSIMD (NEON). Vector operands stay in their allocated V registers;
// v30/v31 (never allocated) stage spilled operands and results, x16/x17 are the GPR scratch. Every vector is at
// most 16 bytes (wider ones fail closed in xa-be-a64-v-chk-inst). 4- and 8-byte vectors use the 64-bit
// arrangement (i64/f64 lanes always 2D) and lanes past a vector's own are don't-care. Forms without a NEON
// instruction (i64 multiply, most horizontal reductions) keep the lane-by-lane emulation on [x29+tmp0..tmp2].
// Decode an AIR `(vec elem lanes)` type into `(elem-type lanes elem-bytes total-bytes)`.
func xaBeA64VecInfo(vty any) any {
	if (pairp(vty) && alEq(alHead(vty), alSym("vec"))) {
		ety := alStr(nth(1, vty))
		lanes := nth(2, vty)
		eb := xaAirScalarTypeBytes(ety)
		return []any{ety, lanes, eb, alWrap((lanes * eb))}
	} else {
		return []any{"f64", 2, 8, 16}
	}
}

// NEON arrangement of an AIR vector type: the Q form for vectors over 8 bytes, the 64-bit form otherwise (i64/f64
// lanes are always 2D, whose second lane a narrower vector ignores).
func xaBeA64VArrOf(vty any) any {
	vi := xaBeA64VecInfo(vty)
	eb := nth(2, vi)
	q := (nth(3, vi) > 8)
	if (eb == 1) {
		if alTruthy(q) {
			return alSym("b16")
		} else {
			return alSym("b8")
		}
	} else if (eb == 2) {
		if alTruthy(q) {
			return alSym("h8")
		} else {
			return alSym("h4")
		}
	} else if (eb == 4) {
		if alTruthy(q) {
			return alSym("s4")
		} else {
			return alSym("s2")
		}
	} else {
		return alSym("d2")
	}
}

// Load/store width kind for a vector's bytes (4 -> S, 8 -> D, else Q: the 4/8/16-byte forms the backends share).
func xaBeA64VMemWk(vty any) any {
	tb := nth(3, xaBeA64VecInfo(vty))
	if (tb <= 4) {
		return alSym("s")
	} else if (tb <= 8) {
		return alSym("d")
	} else {
		return alSym("q")
	}
}

// V register holding a vector operand: its allocated register, else `scratch` after loading it. Returns (reg . st).
func xaBeA64VSrc(op any, scratch any, locMap any, vmap any, fr any, dataMap any, st any) any {
	r := xaBeA64OpFprReg(op, locMap, vmap, fr)
	if (r >= 0) {
		return alCons(r, st)
	} else {
		return alCons(scratch, xaBeA64LoadOpFpr(op, scratch, locMap, vmap, fr, dataMap, st))
	}
}

// Register a vector result is computed into: its allocated V register, else `scratch` (see xa-be-a64-v-put).
func xaBeA64VDstReg(d0Xloc any, scratch any) any {
	dx := xaBeA64OpFprId(d0Xloc)
	if (dx >= 0) {
		return dx
	} else {
		return scratch
	}
}

// Move a result computed in V register `reg` to its destination unless it already is that register.
func xaBeA64VPut(d0Xloc any, reg any, fr any, st any) any {
	if (xaBeA64OpFprId(d0Xloc) == reg) {
		return st
	} else {
		return xaBeA64StoreFpr(d0Xloc, reg, fr, st)
	}
}

// GPR id of an AIR operand when it is a GPR-resident variable, else -1.
func xaBeA64OpGprReg(op any, locMap any, vmap any, fr any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr))
	} else {
		return -1
	}
}

// Resolve a `v.load`/`v.store` address: `(base disp nil)` for a GPR base plus an immediate offset, `(base nil off)`
// for a GPR base and GPR offset, else the sum computed into x16 as `(16 0 nil)`. Returns (form . st).
func xaBeA64VAddr(opBase any, opOff any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bg := xaBeA64OpGprReg(opBase, locMap, vmap, fr)
	og := xaBeA64OpGprReg(opOff, locMap, vmap, fr)
	if ((bg >= 0) && alEq(xaAirVOpTag(opOff), alSym("imm-i"))) {
		return alCons([]any{bg, xaAirVOpArg1(opOff), nil}, st)
	} else if ((bg >= 0) && (og >= 0)) {
		return alCons([]any{bg, nil, og}, st)
	} else {
		return alCons([]any{16, 0, nil}, xaBeA64EmitAddrAdd(16, opBase, opOff, locMap, vmap, fr, dataMap, st))
	}
}

// Lower `v.load` of a 4/8/16-byte vector: one LDR S/D/Q from `[base, #disp]` or `[base, off]` into the result
// register (or v30 for a spilled result).
func xaBeA64EmitVLoad(d0Xloc any, d0Ty any, rem any, locMap any, vmap any, fr any, dataMap any, st any) any {
	wk := xaBeA64VMemWk(d0Ty)
	rd := xaBeA64VDstReg(d0Xloc, 30)
	pa := xaBeA64VAddr(nth(0, rem), nth(1, rem), locMap, vmap, fr, dataMap, st)
	ad := alHead(pa)
	return xaBeA64VPut(
		d0Xloc,
		rd,
		fr,
		func() any {
			if (nth(2, ad) == nil) {
				return xaBeA64EmitLoadOff(wk, rd, nth(0, ad), nth(1, ad), 17, alTail(pa))
			} else {
				return xaBeA64Emit(
					[]any{
						func() any {
							__xar_case_k := wk
							switch __xar_case_k {
							case alSym("s"):
								return alSym("ldr-rs")
							case alSym("d"):
								return alSym("ldr-rd")
							default:
								return alSym("ldr-rq")
							}
						}(),
						rd,
						nth(0, ad),
						nth(2, ad),
						0,
					},
					alTail(pa),
				)
			}
		}(),
	)
}

// Lower `v.store` of a 4/8/16-byte vector: one STR S/D/Q of the value's V register (or v30 when spilled).
func xaBeA64EmitVStore(vty any, rem any, locMap any, vmap any, fr any, dataMap any, st any) any {
	wk := xaBeA64VMemWk(vty)
	pv := xaBeA64VSrc(nth(2, rem), 30, locMap, vmap, fr, dataMap, st)
	pa := xaBeA64VAddr(nth(0, rem), nth(1, rem), locMap, vmap, fr, dataMap, alTail(pv))
	ad := alHead(pa)
	if (nth(2, ad) == nil) {
		return xaBeA64EmitStoreOff(wk, alHead(pv), nth(0, ad), nth(1, ad), 17, alTail(pa))
	} else {
		return xaBeA64Emit(
			[]any{
				func() any {
					__xar_case_k := wk
					switch __xar_case_k {
					case alSym("s"):
						return alSym("str-rs")
					case alSym("d"):
						return alSym("str-rd")
					default:
						return alSym("str-rq")
					}
				}(),
				alHead(pv),
				nth(0, ad),
				nth(2, ad),
				0,
			},
			alTail(pa),
		)
	}
}

// Lower `v.broadcast`: MOVI for a zero literal, DUP from the scalar's V register (float lanes) or GPR (integer
// lanes, truncated to the lane width), staging other sources in v31 (f32 literals narrowed) or x16.
func xaBeA64EmitVBroadcast(d0Xloc any, d0Ty any, srcOp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	ety := nth(0, xaBeA64VecInfo(d0Ty))
	arr := xaBeA64VArrOf(d0Ty)
	tag := xaAirVOpTag(srcOp)
	zeroP := ((alEq(tag, alSym("imm-i")) && alEqual(xaAirVOpArg1(srcOp), 0)) ||
		(alEq(tag, alSym("imm-f")) && alEqual(xaAirVOpArg1(srcOp), "0.0")))
	rd := xaBeA64VDstReg(d0Xloc, 30)
	return xaBeA64VPut(
		d0Xloc,
		rd,
		fr,
		func() any {
			if alTruthy(zeroP) {
				return xaBeA64Emit([]any{alSym("v-movi0"), rd}, st)
			} else if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
				sx := xaBeA64OpFprReg(srcOp, locMap, vmap, fr)
				rs := func() any { if (sx >= 0) { return sx }; return 31 }()
				s0 := func() any { if (sx >= 0) { return st }; return xaBeA64LoadOpFprTyped(srcOp, ety, 31, locMap, vmap, fr, dataMap, st) }()
				return xaBeA64Emit([]any{alSym("v-dup-elt"), arr, rd, rs, 0}, s0)
			} else {
				sg := xaBeA64OpGprReg(srcOp, locMap, vmap, fr)
				rs := func() any { if (sg >= 0) { return sg }; return 16 }()
				s0 := func() any { if (sg >= 0) { return st }; return xaBeA64LoadOpGpr(srcOp, 16, locMap, vmap, fr, nil, dataMap, st) }()
				return xaBeA64Emit([]any{alSym("v-dup-gpr"), arr, rd, rs}, s0)
			}
		}(),
	)
}

// Emit the scalar emulation of one i64 lane of `v.mul` / `v.fma` (a*b, or a*b + c, wrapping) in `tmp0..tmp2`.
func xaBeA64SimdLaneStep(opstr any, off any, tmp0 any, tmp1 any, tmp2 any, t0 any, st any) any {
	dA := alWrap((tmp0 + off))
	s1 := func() any {
		__th_1 := st
		__th_2 := xaBeA64EmitLoadOff(alSym("x"), 16, 29, dA, 17, __th_1)
		__th_3 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, alWrap((tmp1 + off)), 17, __th_2)
		return xaBeA64Emit([]any{alSym("mul"), 16, 16, t0}, __th_3)
	}()
	s2 := func() any {
		if alEqual(opstr, "v.fma") {
			__th_1 := s1
			__th_2 := xaBeA64EmitLoadOff(alSym("x"), t0, 29, alWrap((tmp2 + off)), 17, __th_1)
			return xaBeA64Emit([]any{alSym("add-r"), 16, 16, t0}, __th_2)
		} else {
			return s1
		}
	}()
	return xaBeA64EmitStoreOff(alSym("x"), 16, 29, dA, 17, s2)
}

// Unroll the i64 lane emulation across lanes `0..lanes-1`.
func xaBeA64SimdLaneLoop(opstr any, idx any, lanes any, tmp0 any, tmp1 any, tmp2 any, t0 any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		return xaBeA64SimdLaneLoop(
			opstr,
			alWrap((idx + 1)),
			lanes,
			tmp0,
			tmp1,
			tmp2,
			t0,
			xaBeA64SimdLaneStep(opstr, alWrap((idx * 8)), tmp0, tmp1, tmp2, t0, st),
		)
	}
}

// Lower `v.mul` / `v.fma` on i64 lanes, which NEON lacks: operands staged in `tmp0..tmp2`, lanes multiplied (and
// accumulated) in x16 and a saved GPR temp, the result reloaded from `tmp0`. Raises for any other element type.
func xaBeA64EmitVLaneOp(opstr any, d0Xloc any, vty any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeA64VecInfo(vty)
	chk := func() any { if alEqual(nth(0, vi), "i64") { return true }; return func() any { panic(alCat("xa_be_a64: no lane emulation for ", opstr, " on ", nth(0, vi))) }() }()
	tmp0 := xaBeA64FrTmp0(fr)
	tmp1 := xaBeA64FrTmp1(fr)
	tmp2 := xaBeA64FrTmp2(fr)
	tmp3 := xaBeA64FrTmp3(fr)
	t0 := xaBeA64PickGprTemp(nil)
	s0 := func() any {
		__th_1 := st
		__th_2 := xaBeA64LoadOpFpr(opA, 30, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64EmitStoreOff(alSym("q"), 30, 29, tmp0, 17, __th_2)
		__th_4 := xaBeA64LoadOpFpr(opB, 30, locMap, vmap, fr, dataMap, __th_3)
		return xaBeA64EmitStoreOff(alSym("q"), 30, 29, tmp1, 17, __th_4)
	}()
	s1 := func() any {
		if (opC == nil) {
			return s0
		} else {
			__th_1 := s0
			__th_2 := xaBeA64LoadOpFpr(opC, 30, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64EmitStoreOff(alSym("q"), 30, 29, tmp2, 17, __th_2)
		}
	}()
	s2 := func() any {
		__th_1 := s1
		__th_2 := xaBeA64EmitStoreOff(alSym("x"), t0, 29, tmp3, 17, __th_1)
		__th_3 := xaBeA64SimdLaneLoop(opstr, 0, nth(1, vi), tmp0, tmp1, tmp2, t0, __th_2)
		return xaBeA64EmitLoadOff(alSym("x"), t0, 29, tmp3, 17, __th_3)
	}()
	dx := xaBeA64OpFprId(d0Xloc)
	if (dx >= 0) {
		return xaBeA64EmitLoadOff(alSym("q"), dx, 29, tmp0, 17, s2)
	} else {
		return xaBeA64MovXloc(d0Xloc, alCons(alSym("mem-simd"), tmp0), fr, s2)
	}
}

// Fails closed (raises) when a `v.*` instruction's result or any operand (variable or `imm-type`) is a vector wider
// than 128 bits: the AArch64 lowering stages vectors through 16-byte temps. Returns t otherwise.
func xaBeA64VChkInst(opstr any, args any, d0Ty any, valtbl any) any {
	if (alTruthy(xaBeA64VWideTyP(d0Ty)) || alTruthy(xaBeA64VWideOpsP(args, valtbl))) {
		panic(alCat("xa_be_a64: ", alCat(opstr, " of a vector wider than 128 bits is x86-64 AVX only")))
	} else {
		return true
	}
}

// Whether an AIR type is a vector wider than 16 bytes.
func xaBeA64VWideTyP(ty any) any {
	return (pairp(ty) && alEq(alHead(ty), alSym("vec")) && (nth(3, xaBeA64VecInfo(ty)) > 16))
}

// Whether any operand is a vector wider than 16 bytes (an `imm-type` payload or a variable's declared type).
func xaBeA64VWideOpsP(ops any, valtbl any) any {
	if (!pairp(ops)) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(ops)
		return alAnd(
			pairp(op),
			func() any {
				return alOr(
					alAnd(
						alEq(xaAirVOpTag(op), alSym("imm-type")),
						func() any {
							return xaBeA64VWideTyP(xaAirVOpArg1(op))
						},
					),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(op), alSym("var")),
							func() any {
								return xaBeA64VWideTyP(xaAirVOpType(op, valtbl))
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeA64VWideOpsP(alTail(ops), valtbl)
	}
}

// NEON mnemonic for a lane-wise `v.add`/`v.mul`/`v.cmpeq`/`v.fma`/`v.or` on element type `ety`, or nil where
// NEON has no instruction (64-bit integer multiply), which keeps the lane emulation.
func xaBeA64VNeonMn(opstr any, ety any) any {
	fl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
	if alEqual(opstr, "v.add") {
		if alTruthy(fl) {
			return alSym("v-fadd")
		} else {
			return alSym("v-add")
		}
	} else if alEqual(opstr, "v.mul") {
		if alTruthy(fl) {
			return alSym("v-fmul")
		} else if alEqual(ety, "i64") {
			return nil
		} else {
			return alSym("v-mul")
		}
	} else if alEqual(opstr, "v.cmpeq") {
		if alTruthy(fl) {
			return alSym("v-fcmeq")
		} else {
			return alSym("v-cmeq")
		}
	} else if alEqual(opstr, "v.fma") {
		if alTruthy(fl) {
			return alSym("v-fmla")
		} else if alEqual(ety, "i64") {
			return nil
		} else {
			return alSym("v-mla")
		}
	} else if alEqual(opstr, "v.or") {
		return alSym("v-orr")
	} else {
		return nil
	}
}

// Arrangement operand of a lane-wise NEON op: bytes (b8/b16) for the bitwise ORR, else the vector's lanes.
func xaBeA64VOpArr(opstr any, vty any) any {
	if alEqual(opstr, "v.or") {
		if (nth(3, xaBeA64VecInfo(vty)) > 8) {
			return alSym("b16")
		} else {
			return alSym("b8")
		}
	} else {
		return xaBeA64VArrOf(vty)
	}
}

// Lower `v.add`/`v.mul`/`v.cmpeq`/`v.or` as one NEON instruction vD = vA op vB (float lanes keep the a op b order,
// so NaN-payload selection matches the scalar FADD/FMUL path); spilled operands stage in v30/v31.
func xaBeA64EmitVNeonBin(mn any, arr any, d0Xloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	pa := xaBeA64VSrc(opA, 30, locMap, vmap, fr, dataMap, st)
	pb := xaBeA64VSrc(opB, 31, locMap, vmap, fr, dataMap, alTail(pa))
	rd := xaBeA64VDstReg(d0Xloc, 30)
	return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64Emit([]any{mn, arr, rd, alHead(pa), alHead(pb)}, alTail(pb)))
}

// Lower `v.fma` (a*b + c: FMLA single-rounding for float lanes, MLA wrapping for integer lanes) accumulating into
// c's value: in place when the result shares c's register, else in the result register when it aliases neither
// multiplicand, else in v31. A spilled multiplicand loads into v30; when both are spilled the second borrows a
// caller-saved V register saved below sp.
func xaBeA64EmitVNeonFma(mn any, arr any, d0Xloc any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dx := xaBeA64OpFprId(d0Xloc)
	ax := xaBeA64OpFprReg(opA, locMap, vmap, fr)
	bx := xaBeA64OpFprReg(opB, locMap, vmap, fr)
	cx := xaBeA64OpFprReg(opC, locMap, vmap, fr)
	acc := func() any { if ((dx >= 0) && ((dx == cx) || ((!(dx == ax)) && (!(dx == bx))))) { return dx }; return 31 }()
	s0 := func() any {
		if (cx == acc) {
			return st
		} else if (cx >= 0) {
			return xaBeA64Emit([]any{alSym("v-mov"), acc, cx}, st)
		} else {
			return xaBeA64LoadOpFpr(opC, acc, locMap, vmap, fr, dataMap, st)
		}
	}()
	ra := func() any { if (ax >= 0) { return ax }; return 30 }()
	s1 := func() any { if (ax >= 0) { return s0 }; return xaBeA64LoadOpFpr(opA, 30, locMap, vmap, fr, dataMap, s0) }()
	sameAb := ((ax < 0) && (bx < 0) && alEqual(opA, opB))
	borrow := ((ax < 0) && (bx < 0) && (!alTruthy(sameAb)))
	tf := func() any { if alTruthy(borrow) { return xaBeA64PickFprTemp([]any{cx, dx, acc, 30, 31}) }; return -1 }()
	rb := func() any {
		if (bx >= 0) {
			return bx
		} else if (ax < 0) {
			if alTruthy(sameAb) {
				return 30
			} else {
				return tf
			}
		} else {
			return 30
		}
	}()
	s2 := func() any {
		if ((bx >= 0) || alTruthy(sameAb)) {
			return s1
		} else if alTruthy(borrow) {
			__th_1 := s1
			__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("str-q"), tf, 31, 0}, __th_2)
			return xaBeA64LoadOpFpr(opB, tf, locMap, vmap, fr, dataMap, __th_3)
		} else {
			return xaBeA64LoadOpFpr(opB, 30, locMap, vmap, fr, dataMap, s1)
		}
	}()
	s3 := xaBeA64Emit([]any{mn, arr, acc, ra, rb}, s2)
	s4 := func() any {
		if alTruthy(borrow) {
			__th_1 := s3
			__th_2 := xaBeA64Emit([]any{alSym("ldr-q"), tf, 31, 0}, __th_1)
			return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_2)
		} else {
			return s3
		}
	}()
	return xaBeA64VPut(d0Xloc, acc, fr, s4)
}

// Lower `v.widen` of the low lanes: f32 -> f64 exactly with FCVTL, i32 -> i64 sign-extended with SXTL.
func xaBeA64EmitVWiden(d0Xloc any, d0Ty any, srcOp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	fl := alEqual(nth(0, xaBeA64VecInfo(d0Ty)), "f64")
	ps := xaBeA64VSrc(srcOp, 30, locMap, vmap, fr, dataMap, st)
	rd := xaBeA64VDstReg(d0Xloc, 30)
	return xaBeA64VPut(
		d0Xloc,
		rd,
		fr,
		xaBeA64Emit(
			[]any{
				func() any { if alTruthy(fl) { return alSym("v-fcvtl") }; return alSym("v-sxtl") }(),
				rd,
				alHead(ps),
			},
			alTail(ps),
		),
	)
}

// Lower `v.extract` of lane k (scalar) or of the k-th 4/8/16-byte part (vector): from a V register by SMOV/UMOV
// (integer lanes sign-extended like the scalar loads) or a scalar DUP / register copy; from a spill slot by one load.
func xaBeA64EmitVExtract(d0Xloc any, d0Ty any, srcOp any, k any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sty := xaAirVOpType(srcOp, valtbl)
	svi := xaBeA64VecInfo(sty)
	ety := nth(0, svi)
	eb := nth(2, svi)
	vecP := (pairp(d0Ty) && alEq(alHead(d0Ty), alSym("vec")))
	db := func() any { if alTruthy(vecP) { return nth(3, xaBeA64VecInfo(d0Ty)) }; return eb }()
	fpP := alOr(vecP, func() any { return (alEqual(ety, "f64") || alEqual(ety, "f32")) })
	chk := func() any { if ((!alTruthy(fpP)) || (db == 4) || (db == 8) || (db == 16)) { return true }; return func() any { panic(alCat("xa_be_a64: v.extract of a ", alCat(alStr(db), "-byte part is unsupported"))) }() }()
	sx := xaBeA64OpFprReg(srcOp, locMap, vmap, fr)
	sxl := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr) }; return nil }()
	moff := func() any {
		if ((sx < 0) &&
			pairp(sxl) &&
			(alEq(alHead(sxl), alSym("mem-simd")) || alEq(alHead(sxl), alSym("mem-16tmp")))) {
			return alTail(sxl)
		} else {
			return nil
		}
	}()
	if ((!(moff == nil)) && alTruthy(fpP)) {
		rd := xaBeA64VDstReg(d0Xloc, 30)
		return xaBeA64VPut(
			d0Xloc,
			rd,
			fr,
			xaBeA64EmitLoadOff(
				func() any {
					if (db == 16) {
						return alSym("q")
					} else if (db == 8) {
						return alSym("d")
					} else {
						return alSym("s")
					}
				}(),
				rd,
				29,
				alWrap((moff + alWrap((k * db)))),
				17,
				st,
			),
		)
	} else if (!(moff == nil)) {
		dg := xaBeA64OpGprId(d0Xloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64EmitLoadOff(
			func() any {
				if (eb == 1) {
					return alSym("sb")
				} else if (eb == 2) {
					return alSym("sh")
				} else if (eb == 4) {
					return alSym("sw")
				} else {
					return alSym("x")
				}
			}(),
			rd,
			29,
			alWrap((moff + alWrap((k * eb)))),
			17,
			__th_1,
		)
		return xaBeA64StoreGpr(d0Xloc, rd, __th_2)
	} else if alTruthy(fpP) {
		ps := xaBeA64VSrc(srcOp, 30, locMap, vmap, fr, dataMap, st)
		rs := alHead(ps)
		rd := xaBeA64VDstReg(d0Xloc, 31)
		return xaBeA64VPut(
			d0Xloc,
			rd,
			fr,
			func() any {
				if (db == 16) {
					if (rd == rs) {
						return alTail(ps)
					} else {
						return xaBeA64Emit([]any{alSym("v-mov"), rd, rs}, alTail(ps))
					}
				} else if (db == 8) {
					return xaBeA64Emit([]any{alSym("v-dup-d"), rd, rs, k}, alTail(ps))
				} else {
					return xaBeA64Emit([]any{alSym("v-dup-s"), rd, rs, k}, alTail(ps))
				}
			}(),
		)
	} else {
		ps := xaBeA64VSrc(srcOp, 30, locMap, vmap, fr, dataMap, st)
		dg := xaBeA64OpGprId(d0Xloc)
		rd := func() any { if (dg >= 0) { return dg }; return 16 }()
		mn := func() any {
			if (eb == 1) {
				return alSym("v-smov-b")
			} else if (eb == 2) {
				return alSym("v-smov-h")
			} else if (eb == 4) {
				return alSym("v-smov-s")
			} else {
				return alSym("v-umov-d")
			}
		}()
		__th_1 := alTail(ps)
		__th_2 := xaBeA64Emit([]any{mn, rd, alHead(ps), k}, __th_1)
		return xaBeA64StoreGpr(d0Xloc, rd, __th_2)
	}
}

// Fold movemask bits in v31: each step merges adjacent s-byte lanes (each holding s/eb mask bits in its low bits)
// into 2s-byte lanes with USRA by 8s - s/eb, until each 64-bit lane holds its lanes' bits in its low byte.
func xaBeA64VMaskFoldLoop(s any, eb any, q any, st any) any {
	if (s >= 8) {
		return st
	} else {
		s2 := alWrap((s * 2))
		arr := func() any {
			if (s2 == 8) {
				return alSym("d2")
			} else if (s2 == 4) {
				if alTruthy(q) {
					return alSym("s4")
				} else {
					return alSym("s2")
				}
			} else {
				if alTruthy(q) {
					return alSym("h8")
				} else {
					return alSym("h4")
				}
			}
		}()
		return xaBeA64VMaskFoldLoop(
			s2,
			eb,
			q,
			xaBeA64Emit([]any{alSym("v-usra"), arr, 31, 31, alWrap((alWrap((8 * s)) - alDiv(s, eb)))}, st),
		)
	}
}

// Lower `v.movemask` (lane sign bits packed into the low bits of a GPR): USHR isolates each sign bit, USRA folds
// lane pairs, then the low bytes of the two 64-bit halves are joined (masked to the vector's lane count).
func xaBeA64EmitVMovemask(d0Xloc any, srcOp any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vty := xaAirVOpType(srcOp, valtbl)
	vi := xaBeA64VecInfo(vty)
	lanes := nth(1, vi)
	eb := nth(2, vi)
	q := (nth(3, vi) > 8)
	half := alDiv(8, eb)
	all := func() any { if alTruthy(q) { return alWrap((2 * half)) }; return half }()
	ps := xaBeA64VSrc(srcOp, 30, locMap, vmap, fr, dataMap, st)
	dg := xaBeA64OpGprId(d0Xloc)
	rd := func() any { if (dg >= 0) { return dg }; return 16 }()
	s0 := func() any {
		__th_1 := alTail(ps)
		__th_2 := xaBeA64Emit(
			[]any{alSym("v-ushr"), xaBeA64VArrOf(vty), 31, alHead(ps), alWrap((alWrap((8 * eb)) - 1))},
			__th_1,
		)
		__th_3 := xaBeA64VMaskFoldLoop(eb, eb, q, __th_2)
		return xaBeA64Emit([]any{alSym("v-umov-b"), rd, 31, 0}, __th_3)
	}()
	s1 := func() any {
		if alTruthy(q) {
			__th_1 := s0
			__th_2 := xaBeA64Emit([]any{alSym("v-umov-b"), 17, 31, 8}, __th_1)
			return xaBeA64Emit([]any{alSym("add-r-lsl"), rd, rd, 17, half}, __th_2)
		} else {
			return s0
		}
	}()
	s2 := func() any {
		if (lanes < all) {
			return xaBeA64EmitBitm(
				alSym("and-bm"),
				alSym("and-r"),
				rd,
				rd,
				alWrap((alWrap(alShl(1, lanes)) - 1)),
				17,
				s1,
			)
		} else {
			return s1
		}
	}()
	return xaBeA64StoreGpr(d0Xloc, rd, s2)
}

// Lower `v.reduce` with an across-lanes NEON form where it computes the lane fold's exact value: integer add
// (ADDV; ADDP for i64x2) and signed min/max (SMINV/SMAXV), sign-extended by SMOV; f64x2 add (FADDP); f32x4 add in
// f64 (FCVTL halves, sequential lane order, one final rounding). Returns nil for every other form.
func xaBeA64EmitVNeonReduce(d0Xloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	a0 := alHead(args)
	hasRop := (pairp(args) && alEq(xaAirVOpTag(a0), alSym("imm-sym")))
	rop := func() any { if alTruthy(hasRop) { return stringDowncase(xaAirVOpArg1(a0)) }; return "add" }()
	rem := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
	hasTy := (pairp(rem) && alEq(xaAirVOpTag(alHead(rem)), alSym("imm-type")))
	srcOp := func() any { if alTruthy(hasTy) { return nth(1, rem) }; return alHead(rem) }()
	vty := xaAirVOpType(srcOp, valtbl)
	vi := xaBeA64VecInfo(vty)
	ety := nth(0, vi)
	eb := nth(2, vi)
	tb := nth(3, vi)
	intP := (!(alEqual(ety, "f64") || alEqual(ety, "f32")))
	across := alAnd(intP, func() any { return ((eb < 8) && ((tb == 16) || ((tb == 8) && (eb < 4)))) })
	kind := func() any {
		if (alTruthy(across) && alEqual(rop, "add")) {
			return alSym("v-addv")
		} else if (alTruthy(across) && alEqual(rop, "min")) {
			return alSym("v-sminv")
		} else if (alTruthy(across) && alEqual(rop, "max")) {
			return alSym("v-smaxv")
		} else if (alEqual(ety, "i64") && (tb == 16) && alEqual(rop, "add")) {
			return alSym("i64-add")
		} else if (alEqual(ety, "f64") && (tb == 16) && alEqual(rop, "add")) {
			return alSym("f64-add")
		} else if (alEqual(ety, "f32") && (tb == 16) && alEqual(rop, "add")) {
			return alSym("f32-add")
		} else {
			return nil
		}
	}()
	if (kind == nil) {
		return nil
	} else {
		ps := xaBeA64VSrc(srcOp, 30, locMap, vmap, fr, dataMap, st)
		rs := alHead(ps)
		s0 := alTail(ps)
		if (alEq(kind, alSym("v-addv")) ||
			alEq(kind, alSym("v-sminv")) ||
			alEq(kind, alSym("v-smaxv")) ||
			alEq(kind, alSym("i64-add"))) {
			dg := xaBeA64OpGprId(d0Xloc)
			rd := func() any { if (dg >= 0) { return dg }; return 16 }()
			s1 := func() any {
				if alEq(kind, alSym("i64-add")) {
					__th_1 := s0
					__th_2 := xaBeA64Emit([]any{alSym("v-addp-d"), 31, rs}, __th_1)
					return xaBeA64Emit([]any{alSym("v-umov-d"), rd, 31, 0}, __th_2)
				} else {
					__th_1 := s0
					__th_2 := xaBeA64Emit([]any{kind, xaBeA64VArrOf(vty), 31, rs}, __th_1)
					return xaBeA64Emit(
						[]any{
							func() any {
								if (eb == 1) {
									return alSym("v-smov-b")
								} else if (eb == 2) {
									return alSym("v-smov-h")
								} else {
									return alSym("v-smov-s")
								}
							}(),
							rd,
							31,
							0,
						},
						__th_2,
					)
				}
			}()
			return xaBeA64StoreGpr(d0Xloc, rd, s1)
		} else if alEq(kind, alSym("f64-add")) {
			rd := xaBeA64VDstReg(d0Xloc, 31)
			return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64Emit([]any{alSym("v-faddp-d"), rd, rs}, s0))
		} else {
			rd := xaBeA64VDstReg(d0Xloc, 31)
			return xaBeA64VPut(
				d0Xloc,
				rd,
				fr,
				func() any {
					__th_1 := s0
					__th_2 := xaBeA64Emit([]any{alSym("v-fcvtl"), 31, rs}, __th_1)
					__th_3 := xaBeA64Emit([]any{alSym("v-faddp-d"), 31, 31}, __th_2)
					__th_4 := xaBeA64Emit([]any{alSym("v-fcvtl2"), 30, rs}, __th_3)
					__th_5 := xaBeA64Emit([]any{alSym("fadd-d"), 31, 31, 30}, __th_4)
					__th_6 := xaBeA64Emit([]any{alSym("v-dup-d"), 30, 30, 1}, __th_5)
					__th_7 := xaBeA64Emit([]any{alSym("fadd-d"), 31, 31, 30}, __th_6)
					return xaBeA64Emit([]any{alSym("fcvt-sd"), rd, 31}, __th_7)
				}(),
			)
		}
	}
}

// Emit one horizontal float reduction step (add, mul, or NaN-propagating min/max) on FPR accumulators.
func xaBeA64SimdRedFloatStep(rop any, ety any, dX any, tf any, st any) any {
	f32P := alEqual(ety, "f32")
	s0 := func() any {
		if alTruthy(f32P) {
			__th_1 := st
			__th_2 := xaBeA64EmitLoadOff(alSym("s"), 31, 29, dX, 17, __th_1)
			return xaBeA64Emit([]any{alSym("fcvt-ds"), 31, 31}, __th_2)
		} else {
			return xaBeA64EmitLoadOff(alSym("d"), 31, 29, dX, 17, st)
		}
	}()
	if alEqual(rop, "mul") {
		return xaBeA64Emit([]any{alSym("fmul-d"), tf, tf, 31}, s0)
	} else if (alEqual(rop, "min") || alEqual(rop, "max")) {
		lskR := xaBeA64NewLbl(".Lvrfs_", s0)
		lsk := alHead(lskR)
		lcpR := xaBeA64NewLbl(".Lvrfc_", alTail(lskR))
		lcp := alHead(lcpR)
		cc := func() any { if alEqual(rop, "min") { return "le" }; return "ge" }()
		__th_1 := alTail(lcpR)
		__th_2 := xaBeA64Emit([]any{alSym("fcmp-d"), tf, tf}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("bcond"), "vs", lsk}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("fcmp-d"), 31, 31}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("bcond"), "vs", lcp}, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("fcmp-d"), tf, 31}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("bcond"), cc, lsk}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("lbl"), lcp}, __th_7)
		__th_9 := xaBeA64Emit([]any{alSym("fmov-dd"), tf, 31}, __th_8)
		return xaBeA64Emit([]any{alSym("lbl"), lsk}, __th_9)
	} else {
		return xaBeA64Emit([]any{alSym("fadd-d"), tf, tf, 31}, s0)
	}
}

// Unroll horizontal floating-point vector reduction across lanes `1..lanes-1`.
func xaBeA64SimdRedFloatLoop(rop any, ety any, idx any, lanes any, eb any, tmp0 any, tf any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		return xaBeA64SimdRedFloatLoop(
			rop,
			ety,
			alWrap((idx + 1)),
			lanes,
			eb,
			tmp0,
			tf,
			xaBeA64SimdRedFloatStep(rop, ety, alWrap((tmp0 + alWrap((idx * eb)))), tf, st),
		)
	}
}

// Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes `1..lanes-1`.
func xaBeA64SimdRedIntLoop(rop any, ety any, idx any, lanes any, eb any, tmp0 any, rAcc any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		dX := alWrap((tmp0 + alWrap((idx * eb))))
		signedP := (alEqual(rop, "min") || alEqual(rop, "max"))
		wk := func() any {
			if alEqual(ety, "i8") {
				if alTruthy(signedP) {
					return alSym("sb")
				} else {
					return alSym("b")
				}
			} else if alEqual(ety, "i16") {
				if alTruthy(signedP) {
					return alSym("sh")
				} else {
					return alSym("h")
				}
			} else if alEqual(ety, "i32") {
				if alTruthy(signedP) {
					return alSym("sw")
				} else {
					return alSym("w")
				}
			} else {
				return alSym("x")
			}
		}()
		s1 := xaBeA64EmitLoadOff(wk, 16, 29, dX, 17, st)
		s2 := func() any {
			if alEqual(rop, "mul") {
				return xaBeA64Emit([]any{alSym("mul"), rAcc, rAcc, 16}, s1)
			} else if alEqual(rop, "and") {
				return xaBeA64Emit([]any{alSym("and-r"), rAcc, rAcc, 16}, s1)
			} else if alEqual(rop, "or") {
				return xaBeA64Emit([]any{alSym("orr-r"), rAcc, rAcc, 16}, s1)
			} else if alEqual(rop, "xor") {
				return xaBeA64Emit([]any{alSym("eor-r"), rAcc, rAcc, 16}, s1)
			} else if alEqual(rop, "min") {
				__th_1 := s1
				__th_2 := xaBeA64Emit([]any{alSym("cmp-r"), 16, rAcc}, __th_1)
				return xaBeA64Emit([]any{alSym("csel"), rAcc, 16, rAcc, "lt"}, __th_2)
			} else if alEqual(rop, "max") {
				__th_1 := s1
				__th_2 := xaBeA64Emit([]any{alSym("cmp-r"), 16, rAcc}, __th_1)
				return xaBeA64Emit([]any{alSym("csel"), rAcc, 16, rAcc, "gt"}, __th_2)
			} else {
				return xaBeA64Emit([]any{alSym("add-r"), rAcc, rAcc, 16}, s1)
			}
		}()
		return xaBeA64SimdRedIntLoop(rop, ety, alWrap((idx + 1)), lanes, eb, tmp0, rAcc, s2)
	}
}

// Lower `v.reduce` by spilling the vector to `tmp0` and folding all lanes into a scalar GPR or FPR.
func xaBeA64EmitVReduce(d0Xloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	a0 := alHead(args)
	hasRop := (pairp(args) && alEq(xaAirVOpTag(a0), alSym("imm-sym")))
	rop := func() any { if alTruthy(hasRop) { return stringDowncase(xaAirVOpArg1(a0)) }; return "add" }()
	rem := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
	hasTy := (pairp(rem) && alEq(xaAirVOpTag(alHead(rem)), alSym("imm-type")))
	srcOp := func() any { if alTruthy(hasTy) { return nth(1, rem) }; return alHead(rem) }()
	vty := xaAirVOpType(srcOp, valtbl)
	vi := xaBeA64VecInfo(vty)
	ety := nth(0, vi)
	lanes := nth(1, vi)
	eb := nth(2, vi)
	isFl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
	tmp0 := xaBeA64FrTmp0(fr)
	tmp1 := xaBeA64FrTmp1(fr)
	if alTruthy(isFl) {
		dx := xaBeA64OpFprId(d0Xloc)
		tf := func() any { if (dx >= 0) { return dx }; return 30 }()
		s0 := func() any {
			__th_1 := st
			__th_2 := xaBeA64LoadOpFpr(srcOp, 30, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeA64EmitStoreOff(alSym("q"), 30, 29, tmp0, 17, __th_2)
			return xaBeA64EmitLoadOff(
				func() any { if alEqual(ety, "f32") { return alSym("s") }; return alSym("d") }(),
				tf,
				29,
				tmp0,
				17,
				__th_3,
			)
		}()
		s1 := func() any { if alEqual(ety, "f32") { return xaBeA64Emit([]any{alSym("fcvt-ds"), tf, tf}, s0) }; return s0 }()
		s2 := xaBeA64SimdRedFloatLoop(rop, ety, 1, lanes, eb, tmp0, tf, s1)
		s3 := func() any { if alEqual(ety, "f32") { return xaBeA64Emit([]any{alSym("fcvt-sd"), tf, tf}, s2) }; return s2 }()
		return xaBeA64StoreFpr(d0Xloc, tf, fr, s3)
	} else {
		dg := xaBeA64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return xaBeA64PickGprTemp(nil) }()
		signedP := (alEqual(rop, "min") || alEqual(rop, "max"))
		wk := func() any {
			if alEqual(ety, "i8") {
				if alTruthy(signedP) {
					return alSym("sb")
				} else {
					return alSym("b")
				}
			} else if alEqual(ety, "i16") {
				if alTruthy(signedP) {
					return alSym("sh")
				} else {
					return alSym("h")
				}
			} else if alEqual(ety, "i32") {
				if alTruthy(signedP) {
					return alSym("sw")
				} else {
					return alSym("w")
				}
			} else {
				return alSym("x")
			}
		}()
		s0 := func() any { if (dg < 0) { return xaBeA64EmitStoreOff(alSym("x"), rD, 29, tmp1, 17, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeA64LoadOpFpr(srcOp, 30, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeA64EmitStoreOff(alSym("q"), 30, 29, tmp0, 17, __th_2)
			return xaBeA64EmitLoadOff(wk, rD, 29, tmp0, 17, __th_3)
		}()
		s2 := xaBeA64SimdRedIntLoop(rop, ety, 1, lanes, eb, tmp0, rD, s1)
		s3 := xaBeA64WrapRegWidth(rD, ety, true, s2)
		s4 := xaBeA64StoreGpr(d0Xloc, rD, s3)
		if (dg < 0) {
			return xaBeA64EmitLoadOff(alSym("x"), rD, 29, tmp1, 17, s4)
		} else {
			return s4
		}
	}
}

// Linux AArch64 (asm-generic/unistd.h) syscall table
func xaBeA64SysNum(sname any) any {
	if alEqual(sname, "getcwd") {
		return 17
	} else if alEqual(sname, "dup") {
		return 23
	} else if alEqual(sname, "dup3") {
		return 24
	} else if alEqual(sname, "fcntl") {
		return 25
	} else if alEqual(sname, "ioctl") {
		return 29
	} else if alEqual(sname, "flock") {
		return 32
	} else if alEqual(sname, "mkdirat") {
		return 34
	} else if alEqual(sname, "unlinkat") {
		return 35
	} else if alEqual(sname, "renameat") {
		return 38
	} else if alEqual(sname, "ftruncate") {
		return 46
	} else if alEqual(sname, "chdir") {
		return 49
	} else if alEqual(sname, "fchmod") {
		return 52
	} else if alEqual(sname, "fchmodat") {
		return 53
	} else if alEqual(sname, "openat") {
		return 56
	} else if alEqual(sname, "close") {
		return 57
	} else if alEqual(sname, "pipe2") {
		return 59
	} else if alEqual(sname, "getdents64") {
		return 61
	} else if alEqual(sname, "lseek") {
		return 62
	} else if alEqual(sname, "read") {
		return 63
	} else if alEqual(sname, "write") {
		return 64
	} else if alEqual(sname, "readv") {
		return 65
	} else if alEqual(sname, "writev") {
		return 66
	} else if alEqual(sname, "pread64") {
		return 67
	} else if alEqual(sname, "pwrite64") {
		return 68
	} else if alEqual(sname, "ppoll") {
		return 73
	} else if alEqual(sname, "readlinkat") {
		return 78
	} else if alEqual(sname, "newfstatat") {
		return 79
	} else if alEqual(sname, "fstat") {
		return 80
	} else if alEqual(sname, "fsync") {
		return 82
	} else if alEqual(sname, "fdatasync") {
		return 83
	} else if alEqual(sname, "exit") {
		return 93
	} else if alEqual(sname, "exit_group") {
		return 94
	} else if alEqual(sname, "futex") {
		return 98
	} else if alEqual(sname, "nanosleep") {
		return 101
	} else if alEqual(sname, "clock_gettime") {
		return 113
	} else if alEqual(sname, "sched_yield") {
		return 124
	} else if alEqual(sname, "kill") {
		return 129
	} else if alEqual(sname, "rt_sigaction") {
		return 134
	} else if alEqual(sname, "getrlimit") {
		return 163
	} else if alEqual(sname, "umask") {
		return 166
	} else if alEqual(sname, "prctl") {
		return 167
	} else if alEqual(sname, "getpid") {
		return 172
	} else if alEqual(sname, "getppid") {
		return 173
	} else if alEqual(sname, "getuid") {
		return 174
	} else if alEqual(sname, "geteuid") {
		return 175
	} else if alEqual(sname, "getgid") {
		return 176
	} else if alEqual(sname, "getegid") {
		return 177
	} else if alEqual(sname, "gettid") {
		return 178
	} else if alEqual(sname, "socket") {
		return 198
	} else if alEqual(sname, "bind") {
		return 200
	} else if alEqual(sname, "listen") {
		return 201
	} else if alEqual(sname, "accept") {
		return 202
	} else if alEqual(sname, "connect") {
		return 203
	} else if alEqual(sname, "sendto") {
		return 206
	} else if alEqual(sname, "recvfrom") {
		return 207
	} else if alEqual(sname, "setsockopt") {
		return 208
	} else if alEqual(sname, "getsockopt") {
		return 209
	} else if alEqual(sname, "shutdown") {
		return 210
	} else if alEqual(sname, "brk") {
		return 214
	} else if alEqual(sname, "munmap") {
		return 215
	} else if alEqual(sname, "clone") {
		return 220
	} else if alEqual(sname, "execve") {
		return 221
	} else if alEqual(sname, "mmap") {
		return 222
	} else if alEqual(sname, "mprotect") {
		return 226
	} else if alEqual(sname, "accept4") {
		return 242
	} else if alEqual(sname, "wait4") {
		return 260
	} else if alEqual(sname, "prlimit64") {
		return 261
	} else if alEqual(sname, "renameat2") {
		return 276
	} else if alEqual(sname, "seccomp") {
		return 277
	} else if alEqual(sname, "getrandom") {
		return 278
	} else if alEqual(sname, "statx") {
		return 291
	} else if alEqual(sname, "close_range") {
		return 436
	} else {
		return nil
	}
}

// Test whether an AIR opcode name is one of the 10 integer comparison ops (`l.eq`..`l.uge`).
func xaBeA64CmpOpP(opstr any) any {
	n := alLen(opstr)
	if ((n < 4) || (n > 5) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 101:
			return alEqual(opstr, "l.eq")
		case 110:
			return alEqual(opstr, "l.ne")
		case 108:
			return (alEqual(opstr, "l.lt") || alEqual(opstr, "l.le"))
		case 103:
			return (alEqual(opstr, "l.gt") || alEqual(opstr, "l.ge"))
		case 117:
			return (alEqual(opstr, "l.ult") ||
				alEqual(opstr, "l.ule") ||
				alEqual(opstr, "l.ugt") ||
				alEqual(opstr, "l.uge"))
		default:
			return nil
		}
	}
}

// Map an AIR integer comparison opcode to its ARMv8 condition code (`eq/ne/lt/le/gt/ge/cc/ls/hi/cs`).
func xaBeA64CmpOpCc(opstr any) any {
	if alEqual(opstr, "l.eq") {
		return "eq"
	} else if alEqual(opstr, "l.ne") {
		return "ne"
	} else if alEqual(opstr, "l.lt") {
		return "lt"
	} else if alEqual(opstr, "l.le") {
		return "le"
	} else if alEqual(opstr, "l.gt") {
		return "gt"
	} else if alEqual(opstr, "l.ge") {
		return "ge"
	} else if alEqual(opstr, "l.ult") {
		return "cc"
	} else if alEqual(opstr, "l.ule") {
		return "ls"
	} else if alEqual(opstr, "l.ugt") {
		return "hi"
	} else {
		return "cs"
	}
}

// Main per-instruction lowering dispatcher
// Classify a `l.select` arm (`gpr`, `zero` for XZR, `dmem`, `mem`, or `imm`) to choose branchless `csel` vs branch.
func xaBeA64SelArmKind(op any, locMap any, vmap any, fr any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		xloc := xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)
		if alEq(alHead(xloc), alSym("gpr")) {
			return alCons(alSym("gpr"), alTail(xloc))
		} else if (alEq(alHead(xloc), alSym("mem")) && alTruthy(xaBeA64OffDirectP(alTail(xloc), 8))) {
			return alCons(alSym("dmem"), nil)
		} else {
			return alCons(alSym("mem"), nil)
		}
	} else if (alEq(xaAirVOpTag(op), alSym("imm-i")) && alEqual(xaAirVOpArg1(op), 0)) {
		return alCons(alSym("zero"), 31)
	} else {
		return alCons(alSym("imm"), nil)
	}
}

// Emit an unrolled 16B (`ldp`/`stp`), 8B, 4B, 2B, 1B copy sequence for constant `l.memcpy` lengths <= 64 bytes.
func xaBeA64EmitMemcpyUnroll(off any, rem any, st any) any {
	if (rem <= 0) {
		return st
	} else if (rem >= 16) {
		q := alDiv(off, 8)
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("ldp-off"), 16, 17, 1, q}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("stp-off"), 16, 17, 0, q}, __th_2)
		return xaBeA64EmitMemcpyUnroll(alWrap((off + 16)), alWrap((rem - 16)), __th_3)
	} else if (rem >= 8) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 1, off}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 0, off}, __th_2)
		return xaBeA64EmitMemcpyUnroll(alWrap((off + 8)), alWrap((rem - 8)), __th_3)
	} else if (rem >= 4) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("ldr-w"), 16, 1, off}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-w"), 16, 0, off}, __th_2)
		return xaBeA64EmitMemcpyUnroll(alWrap((off + 4)), alWrap((rem - 4)), __th_3)
	} else if (rem >= 2) {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("ldr-h"), 16, 1, off}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-h"), 16, 0, off}, __th_2)
		return xaBeA64EmitMemcpyUnroll(alWrap((off + 2)), alWrap((rem - 2)), __th_3)
	} else {
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("ldr-b"), 16, 1, off}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-b"), 16, 0, off}, __th_2)
		return xaBeA64EmitMemcpyUnroll(alWrap((off + 1)), alWrap((rem - 1)), __th_3)
	}
}

// Main per-instruction AArch64 lowering dispatcher covering all AIR-L ALU, FP, SIMD, memory,
// atomic, closure, arena, catch, syscall, icache-flush (`dc-cvau`/`ic-ivau`), and call instructions.
func xaBeA64LowerInst(ins any, ipos any, airFn any, ctx any, st any) any {
	op0 := xaAirInstOp(ins)
	opstr := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	c0 := func() any { if (alLen(opstr) > 0) { return alAt(opstr, 0) }; return 0 }()
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	fnLblMap := alAt(ctx, 0)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	raRes := alAt(ctx, 5)
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	valtbl := xaAirFnValtbl(airFn)
	hasD0 := pairp(dsts)
	d0 := func() any { if alTruthy(hasD0) { return alHead(dsts) }; return nil }()
	d0Ty := func() any { if alTruthy(hasD0) { return xaAirVDstType(d0) }; return "val" }()
	d0Xloc := func() any { if alTruthy(hasD0) { return xaBeA64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) }; return nil }()
	if (c0 == 99) {
		if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
			cname := xaAirVCalleeName(args)
			flbl := xaBeA64FnLbl(cname, fnLblMap)
			st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st) }; return st }()
			st1 := func() any {
				__th_1 := st0
				__th_2 := xaBeA64EmitFixedArgsSetup(alTail(args), nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
				return xaBeA64Emit([]any{alSym("bl"), flbl}, __th_2)
			}()
			return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st1)
		} else if alEqual(opstr, "call.rt") {
			return xaBeA64EmitCallRt(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
		} else if alEqual(opstr, "call.clo") {
			return xaBeA64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_a64: ", opstr))
		}
	} else if (c0 == 104) {
		if alEqual(opstr, "h.const") {
			return xaBeA64StoreConstXloc(d0Xloc, alHead(args), true, dataMap, st)
		} else if alEqual(opstr, "h.refine") {
			return xaBeA64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
		} else if alEqual(opstr, "h.clo.new") {
			return xaBeA64EmitCloNew(d0Xloc, args, fnLblMap, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "h.mv.call") {
			return xaBeA64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
		} else if alEqual(opstr, "h.arena.enter") {
			return xaBeA64Emit([]any{alSym("bl"), "rt_arena_enter"}, st)
		} else if alEqual(opstr, "h.arena.exit") {
			return xaBeA64EmitArenaExit(dsts, args, ipos, raRes, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "h.catch.enter") {
			return xaBeA64EmitCatchEnter(args, blkLblMap, bmap, st)
		} else if alEqual(opstr, "h.catch.exit") {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 208}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 16, 0}, __th_2)
			return xaBeA64Emit([]any{alSym("str-x"), 16, 28, 208}, __th_3)
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_a64: ", opstr))
		}
	} else if (c0 == 118) {
		if (!(alTruthy(xaBeA64VChkInst(opstr, args, d0Ty, valtbl)))) {
			return st
		} else if alEqual(opstr, "v.load") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			return xaBeA64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.store") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			vty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVOpType(nth(2, rem), valtbl) }()
			return xaBeA64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st)
		} else if (alEqual(opstr, "v.add") ||
			alEqual(opstr, "v.mul") ||
			alEqual(opstr, "v.cmpeq") ||
			alEqual(opstr, "v.or")) {
			opA := nth(0, args)
			opB := nth(1, args)
			vty := xaAirVOpType(opA, valtbl)
			mn := xaBeA64VNeonMn(opstr, nth(0, xaBeA64VecInfo(vty)))
			if (mn == nil) {
				return xaBeA64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, nil, locMap, vmap, fr, dataMap, st)
			} else {
				return xaBeA64EmitVNeonBin(
					mn,
					xaBeA64VOpArr(opstr, vty),
					d0Xloc,
					opA,
					opB,
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			}
		} else if alEqual(opstr, "v.fma") {
			opA := nth(0, args)
			opB := nth(1, args)
			opC := nth(2, args)
			vty := xaAirVOpType(opA, valtbl)
			mn := xaBeA64VNeonMn(opstr, nth(0, xaBeA64VecInfo(vty)))
			if (mn == nil) {
				return xaBeA64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st)
			} else {
				return xaBeA64EmitVNeonFma(
					mn,
					xaBeA64VArrOf(vty),
					d0Xloc,
					opA,
					opB,
					opC,
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			}
		} else if alEqual(opstr, "v.movemask") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeA64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.broadcast") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeA64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.reduce") {
			r := xaBeA64EmitVNeonReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
			if (r == nil) {
				return xaBeA64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
			} else {
				return r
			}
		} else if alEqual(opstr, "v.widen") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeA64EmitVWiden(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.extract") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			return xaBeA64EmitVExtract(
				d0Xloc,
				d0Ty,
				nth(0, rem),
				xaAirVOpArg1(nth(1, rem)),
				valtbl,
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
		} else if alEqual(opstr, "v.zeroupper") {
			return st
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_a64: ", opstr))
		}
	} else if alEqual(opstr, "l.load") {
		return xaBeA64EmitLoad(d0Xloc, args, d0Ty, nil, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.store") {
		return xaBeA64EmitStore(args, nil, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.add") {
		return xaBeA64EmitAluGpr(
			alSym("add-r"),
			alSym("add"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			d0Ty,
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.and") {
		return xaBeA64EmitAluGpr(
			alSym("and-r"),
			alSym("and"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			d0Ty,
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.sub") {
		return xaBeA64EmitAluGpr(
			alSym("sub-r"),
			alSym("sub"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			d0Ty,
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alTruthy(xaBeA64CmpOpP(opstr)) {
		return xaBeA64EmitCmpB1(
			xaBeA64CmpOpCc(opstr),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.clo.self") {
		return st
	} else if (alEqual(opstr, "l.val.bits") ||
		alEqual(opstr, "l.ptr.to.i64") ||
		alEqual(opstr, "l.i64.to.ptr") ||
		alEqual(opstr, "l.val.from.i64")) {
		return xaBeA64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
	} else if alEqual(opstr, "l.ptr.add") {
		return xaBeA64EmitAluGpr(
			alSym("add-r"),
			alSym("add"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			"i64",
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.hp.get") {
		return xaBeA64StoreGpr(d0Xloc, 27, st)
	} else if alEqual(opstr, "l.hp.set") {
		return xaBeA64LoadOpGpr(alHead(args), 27, locMap, vmap, fr, nil, dataMap, st)
	} else if alEqual(opstr, "l.hl.get") {
		return xaBeA64StoreGpr(d0Xloc, 26, st)
	} else if alEqual(opstr, "l.hl.set") {
		return xaBeA64LoadOpGpr(alHead(args), 26, locMap, vmap, fr, nil, dataMap, st)
	} else if alEqual(opstr, "l.fp.get") {
		return xaBeA64StoreGpr(d0Xloc, 29, st)
	} else if alEqual(opstr, "l.alloca") {
		dname := alStr(xaAirVDstName(d0))
		aoff := alGet(xaBeA64FrAllocaMap(fr), dname)
		if (aoff == nil) {
			panic(alCat("Missing A64 alloca frame slot for: ", dname))
		} else {
			effOff := (xaBeA64FrAllocaBase(fr) + aoff)
			dg := xaBeA64OpGprId(d0Xloc)
			rD := func() any { if (dg >= 0) { return dg }; return 16 }()
			st1 := xaBeA64EmitAddOff(rD, 29, effOff, 17, st)
			return xaBeA64StoreGpr(d0Xloc, rD, st1)
		}
	} else if alEqual(opstr, "l.icache.flush") {
		ldcR := xaBeA64NewLbl(".La_icdc_", st)
		ldc := alHead(ldcR)
		ldcdR := xaBeA64NewLbl(".La_icdcd_", alTail(ldcR))
		ldcd := alHead(ldcdR)
		licR := xaBeA64NewLbl(".La_icic_", alTail(ldcdR))
		lic := alHead(licR)
		licdR := xaBeA64NewLbl(".La_icicd_", alTail(licR))
		licd := alHead(licdR)
		ldnR := xaBeA64NewLbl(".La_icdn_", alTail(licdR))
		ldn := alHead(ldnR)
		__th_1 := alTail(ldnR)
		__th_2 := xaBeA64Emit([]any{alSym("stp-pre"), 9, 10, 31, -4}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("stp-off"), 11, 12, 31, 2}, __th_2)
		__th_4 := xaBeA64LoadOpGpr(nth(0, args), 16, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeA64LoadOpGpr(nth(1, args), 10, locMap, vmap, fr, nil, dataMap, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("mov-rr"), 9, 16}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("cmp-i"), 10, 0}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("bcond"), "le", ldn}, __th_7)
		__th_9 := xaBeA64Emit([]any{alSym("add-r"), 10, 9, 10}, __th_8)
		__th_10 := xaBeA64Emit([]any{alSym("mrs-ctr-el0"), 11}, __th_9)
		__th_11 := xaBeA64Emit([]any{alSym("ubfm"), 12, 11, 16, 19}, __th_10)
		__th_12 := xaBeA64Emit([]any{alSym("movz"), 16, 4, 0}, __th_11)
		__th_13 := xaBeA64Emit([]any{alSym("lslv"), 12, 16, 12}, __th_12)
		__th_14 := xaBeA64Emit([]any{alSym("sub-i"), 16, 12, 1}, __th_13)
		__th_15 := xaBeA64Emit([]any{alSym("mvn-r"), 16, 16}, __th_14)
		__th_16 := xaBeA64Emit([]any{alSym("and-r"), 16, 9, 16}, __th_15)
		__th_17 := xaBeA64Emit([]any{alSym("lbl"), ldc}, __th_16)
		__th_18 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 10}, __th_17)
		__th_19 := xaBeA64Emit([]any{alSym("bcond"), "cs", ldcd}, __th_18)
		__th_20 := xaBeA64Emit([]any{alSym("dc-cvau"), 16}, __th_19)
		__th_21 := xaBeA64Emit([]any{alSym("add-r"), 16, 16, 12}, __th_20)
		__th_22 := xaBeA64Emit([]any{alSym("b"), ldc}, __th_21)
		__th_23 := xaBeA64Emit([]any{alSym("lbl"), ldcd}, __th_22)
		__th_24 := xaBeA64Emit([]any{alSym("dsb-ish")}, __th_23)
		__th_25 := xaBeA64Emit([]any{alSym("and-bm"), 12, 11, 0, 3}, __th_24)
		__th_26 := xaBeA64Emit([]any{alSym("movz"), 16, 4, 0}, __th_25)
		__th_27 := xaBeA64Emit([]any{alSym("lslv"), 12, 16, 12}, __th_26)
		__th_28 := xaBeA64Emit([]any{alSym("sub-i"), 16, 12, 1}, __th_27)
		__th_29 := xaBeA64Emit([]any{alSym("mvn-r"), 16, 16}, __th_28)
		__th_30 := xaBeA64Emit([]any{alSym("and-r"), 16, 9, 16}, __th_29)
		__th_31 := xaBeA64Emit([]any{alSym("lbl"), lic}, __th_30)
		__th_32 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 10}, __th_31)
		__th_33 := xaBeA64Emit([]any{alSym("bcond"), "cs", licd}, __th_32)
		__th_34 := xaBeA64Emit([]any{alSym("ic-ivau"), 16}, __th_33)
		__th_35 := xaBeA64Emit([]any{alSym("add-r"), 16, 16, 12}, __th_34)
		__th_36 := xaBeA64Emit([]any{alSym("b"), lic}, __th_35)
		__th_37 := xaBeA64Emit([]any{alSym("lbl"), licd}, __th_36)
		__th_38 := xaBeA64Emit([]any{alSym("dsb-ish")}, __th_37)
		__th_39 := xaBeA64Emit([]any{alSym("isb")}, __th_38)
		__th_40 := xaBeA64Emit([]any{alSym("lbl"), ldn}, __th_39)
		__th_41 := xaBeA64Emit([]any{alSym("ldp-off"), 11, 12, 31, 2}, __th_40)
		return xaBeA64Emit([]any{alSym("ldp-post"), 9, 10, 31, 4}, __th_41)
	} else if alEqual(opstr, "l.sym.addr") {
		lbl := alStr(xaAirVOpArg1(nth(0, args)))
		dg := xaBeA64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), rD, lbl}, __th_1)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_2)
	} else if alEqual(opstr, "l.fix.word") {
		if alTruthy(xaBeA64AttrFlagP(xaAirInstAttrs(ins), "tag0")) {
			return xaBeA64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
		} else {
			rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64EmitBitm(alSym("and-bm"), alSym("and-r"), rD, rD, -8, 17, __th_2)
			return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else if alEqual(opstr, "l.bitcast") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		dty := alStr(d0Ty)
		if (alEqual(dty, "f32") && alEq(xaAirVOpTag(srcOp), alSym("imm-f"))) {
			dx := xaBeA64OpFprId(d0Xloc)
			tx := func() any { if (dx >= 0) { return dx }; return 30 }()
			__th_1 := st
			__th_2 := xaBeA64LoadOpFprTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64StoreFpr(d0Xloc, tx, fr, __th_2)
		} else if alEqual(dty, "i32") {
			s1 := xaBeA64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
			dg := xaBeA64OpGprId(d0Xloc)
			if (dg >= 0) {
				return xaBeA64WrapRegWidth(dg, "i32", true, s1)
			} else {
				__th_1 := s1
				__th_2 := xaBeA64LoadGpr(d0Xloc, 16, __th_1)
				__th_3 := xaBeA64WrapRegWidth(16, "i32", true, __th_2)
				return xaBeA64StoreGpr(d0Xloc, 16, __th_3)
			}
		} else {
			return xaBeA64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
		}
	} else if alEqual(opstr, "l.zext") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		sty := alStr(xaAirVOpType(srcOp, valtbl))
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		st1 := xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, st)
		__th_1 := func() any {
			if (!(alEqual(sty, "b1"))) {
				return xaBeA64WrapRegWidth(rD, sty, nil, st1)
			} else if alTruthy(xaAirOptLCmpResultP(srcOp, valtbl)) {
				return st1
			} else {
				return xaBeA64Emit([]any{alSym("and-bm"), rD, rD, 0, 0}, st1)
			}
		}()
		__th_2 := xaBeA64WrapRegWidth(rD, alStr(d0Ty), true, __th_1)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_2)
	} else if alEqual(opstr, "l.sext") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		sty := alStr(xaAirVOpType(srcOp, valtbl))
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, sty, true, __th_2)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
	} else if alEqual(opstr, "l.trunc") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64WrapRegWidth(rD, alStr(d0Ty), true, __th_2)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
	} else if alEqual(opstr, "l.mul") {
		return xaBeA64EmitAluGpr(
			alSym("mul"),
			alSym("mul"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.or") {
		return xaBeA64EmitAluGpr(
			alSym("orr-r"),
			alSym("or"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.xor") {
		return xaBeA64EmitAluGpr(
			alSym("eor-r"),
			alSym("xor"),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.not") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("mvn-r"), rD, rD}, __th_2)
		__th_4 := xaBeA64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_4)
	} else if alEqual(opstr, "l.neg") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("neg-r"), rD, rD}, __th_2)
		__th_4 := xaBeA64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_4)
	} else if (alEqual(opstr, "l.add.ovf") ||
		alEqual(opstr, "l.sub.ovf") ||
		alEqual(opstr, "l.mul.ovf") ||
		alEqual(opstr, "l.add.c") ||
		alEqual(opstr, "l.sub.c")) {
		d1Xloc := xaBeA64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
		kind := func() any {
			if alEqual(opstr, "l.add.ovf") {
				return alSym("add-ovf")
			} else if alEqual(opstr, "l.sub.ovf") {
				return alSym("sub-ovf")
			} else if alEqual(opstr, "l.add.c") {
				return alSym("add-c")
			} else if alEqual(opstr, "l.sub.c") {
				return alSym("sub-c")
			} else {
				return alSym("mul-ovf")
			}
		}()
		return alTail(xaBeA64EmitAluOvfCore(
			kind,
			d0Xloc,
			d1Xloc,
			true,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		))
	} else if alEqual(opstr, "l.shl") {
		return xaBeA64EmitShift(
			"shl",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.shr") {
		return xaBeA64EmitShift(
			"shr",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.sar") {
		return xaBeA64EmitShift(
			"sar",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if (alEqual(opstr, "l.sdiv") ||
		alEqual(opstr, "l.udiv") ||
		alEqual(opstr, "l.srem") ||
		alEqual(opstr, "l.urem")) {
		return xaBeA64EmitDivrem(
			opstr,
			d0Ty,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if (alEqual(opstr, "l.mulh") || alEqual(opstr, "l.umulh")) {
		opA := nth(0, args)
		opB := nth(1, args)
		dg := xaBeA64OpGprId(d0Xloc)
		ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		bg := func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) }; return -1 }()
		rD := func() any { if (dg >= 0) { return dg }; return 16 }()
		ra := func() any { if (ag >= 0) { return ag }; return 16 }()
		rb := func() any { if (bg >= 0) { return bg }; return 17 }()
		mulhOp := func() any { if alEqual(opstr, "l.mulh") { return alSym("smulh") }; return alSym("umulh") }()
		st1 := func() any { if (ag >= 0) { return st }; return xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, st) }()
		st2 := func() any { if (bg >= 0) { return st1 }; return xaBeA64LoadOpGpr(opB, 17, locMap, vmap, fr, nil, dataMap, st1) }()
		__th_1 := st2
		__th_2 := xaBeA64Emit([]any{mulhOp, rD, ra, rb}, __th_1)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_2)
	} else if alEqual(opstr, "l.select") {
		opC := nth(0, args)
		opT := nth(1, args)
		opF := nth(2, args)
		dg := xaBeA64OpGprId(d0Xloc)
		kt := func() any { if (dg >= 0) { return xaBeA64SelArmKind(opT, locMap, vmap, fr) }; return nil }()
		kf := func() any { if (dg >= 0) { return xaBeA64SelArmKind(opF, locMap, vmap, fr) }; return nil }()
		if ((dg >= 0) &&
			(!alTruthy(xaAirVFloatTypeP(d0Ty))) &&
			(!(alEq(alHead(kt), alSym("mem")) && alEq(alHead(kf), alSym("mem"))))) {
			cg := func() any { if alEq(xaAirVOpTag(opC), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr)) }; return -1 }()
			st1 := func() any {
				if (cg >= 0) {
					return xaBeA64Emit([]any{alSym("cmp-i"), cg, 0}, st)
				} else {
					__th_1 := st
					__th_2 := xaBeA64LoadOpGpr(opC, 16, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeA64Emit([]any{alSym("cmp-i"), 16, 0}, __th_2)
				}
			}()
			rt := func() any {
				if alEq(alHead(kt), alSym("gpr")) {
					return alTail(kt)
				} else if alEq(alHead(kt), alSym("zero")) {
					return 31
				} else {
					return 16
				}
			}()
			rf := func() any {
				if alEq(alHead(kf), alSym("gpr")) {
					return alTail(kf)
				} else if alEq(alHead(kf), alSym("zero")) {
					return 31
				} else {
					return 17
				}
			}()
			st2 := func() any {
				if alEq(alHead(kf), alSym("mem")) {
					sF := xaBeA64LoadOpGpr(opF, 17, locMap, vmap, fr, nil, dataMap, st1)
					if (rt == 16) {
						return xaBeA64LoadOpGpr(opT, 16, locMap, vmap, fr, nil, dataMap, sF)
					} else {
						return sF
					}
				} else {
					sT := func() any { if (rt == 16) { return xaBeA64LoadOpGpr(opT, 16, locMap, vmap, fr, nil, dataMap, st1) }; return st1 }()
					if (rf == 17) {
						return xaBeA64LoadOpGpr(opF, 17, locMap, vmap, fr, nil, dataMap, sT)
					} else {
						return sT
					}
				}
			}()
			return xaBeA64Emit([]any{alSym("csel"), dg, rt, rf, "ne"}, st2)
		} else {
			lfR := xaBeA64NewLbl(".Lself_", st)
			lf := alHead(lfR)
			ldnR := xaBeA64NewLbl(".Lseldn_", alTail(lfR))
			ldn := alHead(ldnR)
			__th_1 := alTail(ldnR)
			__th_2 := xaBeA64LoadOpGpr(opC, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cbz"), 16, lf}, __th_2)
			__th_4 := xaBeA64MoveOpToXloc(d0Xloc, opT, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("b"), ldn}, __th_4)
			__th_6 := xaBeA64Emit([]any{alSym("lbl"), lf}, __th_5)
			__th_7 := xaBeA64MoveOpToXloc(d0Xloc, opF, locMap, vmap, fr, nil, dataMap, __th_6)
			return xaBeA64Emit([]any{alSym("lbl"), ldn}, __th_7)
		}
	} else if alEqual(opstr, "l.alloc") {
		return xaBeA64EmitAlloc(
			d0Xloc,
			args,
			xaAirInstAttrs(ins),
			nil,
			valtbl,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeA64CspSaves(ctx, ipos),
			st,
		)
	} else if alEqual(opstr, "l.alloc.fill") {
		return xaBeA64EmitAlloc(
			d0Xloc,
			args,
			xaAirInstAttrs(ins),
			true,
			valtbl,
			locMap,
			vmap,
			fr,
			dataMap,
			nil,
			st,
		)
	} else if alEqual(opstr, "l.tag") {
		tg := xaAirVOpArg1(nth(1, args))
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(nth(0, args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64EmitAddOff(rD, rD, tg, 17, __th_2)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
	} else if alEqual(opstr, "l.addr") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(nth(0, args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64EmitBitm(alSym("and-bm"), alSym("and-r"), rD, rD, -8, 17, __th_2)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
	} else if (alEqual(opstr, "l.load.imm") ||
		alEqual(opstr, "l.load.vol") ||
		alEqual(opstr, "l.load.acq") ||
		alEqual(opstr, "l.load.sc")) {
		return xaBeA64EmitLoad(
			d0Xloc,
			args,
			d0Ty,
			(alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.loadx") {
		return xaBeA64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "l.store.rel") || alEqual(opstr, "l.store.sc")) {
		return xaBeA64EmitStore(
			args,
			(alEqual(opstr, "l.store.rel") || alEqual(opstr, "l.store.sc")),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.storex") {
		return xaBeA64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.store.wb") {
		return xaBeA64EmitStoreWb(args, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.tc.load") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		sname := xaAirVTcSlotName(alHead(rem))
		sinfo := xaAirTcSlotInfo(sname)
		off := nth(0, sinfo)
		hasIdx := (xaListLen(rem) >= 2)
		opIdx := func() any { if alTruthy(hasIdx) { return nth(1, rem) }; return nil }()
		idxImm := alAnd(hasIdx, func() any { return alEq(xaAirVOpTag(opIdx), alSym("imm-i")) })
		effOff := func() any { if alTruthy(idxImm) { return (off + (8 * xaAirVOpArg1(opIdx))) }; return off }()
		mty := func() any { if alTruthy(xaAirVFloatTypeP(d0Ty)) { return "f64" }; return "i64" }()
		if ((!alTruthy(hasIdx)) || alTruthy(idxImm)) {
			return xaBeA64LoadFromMem(d0Xloc, mty, 28, effOff, fr, st)
		} else {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(opIdx, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("add-r-lsl"), 16, 28, 16, 3}, __th_2)
			return xaBeA64LoadFromMem(d0Xloc, mty, 16, off, fr, __th_3)
		}
	} else if alEqual(opstr, "l.tc.store") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		sname := xaAirVTcSlotName(alHead(rem))
		sinfo := xaAirTcSlotInfo(sname)
		off := nth(0, sinfo)
		nrem := xaListLen(rem)
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return "i64" }()
		if (nrem == 2) {
			return xaBeA64StoreToMem(mty, 28, off, nth(1, rem), nil, locMap, vmap, fr, dataMap, st)
		} else {
			opIdx := nth(1, rem)
			opV := nth(2, rem)
			if alEq(xaAirVOpTag(opIdx), alSym("imm-i")) {
				return xaBeA64StoreToMem(
					mty,
					28,
					(off + (8 * xaAirVOpArg1(opIdx))),
					opV,
					nil,
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(opIdx, 16, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("add-r-lsl"), 16, 28, 16, 3}, __th_2)
				return xaBeA64StoreToMem(mty, 16, off, opV, nil, locMap, vmap, fr, dataMap, __th_3)
			}
		}
	} else if alEqual(opstr, "l.memcpy") {
		opLen := nth(2, args)
		immP := (alEq(xaAirVOpTag(opLen), alSym("imm-i")) &&
			numberp(xaAirVOpArg1(opLen)) &&
			(!f64p(xaAirVOpArg1(opLen))))
		immN := func() any { if alTruthy(immP) { return xaAirVOpArg1(opLen) }; return -1 }()
		if (alTruthy(immP) && (immN <= 0)) {
			return st
		} else if (alTruthy(immP) && (immN <= 64)) {
			__th_1 := st
			__th_2 := xaBeA64EmitFixedArgsSetup(
				[]any{nth(0, args), nth(1, args)},
				nil,
				valtbl,
				locMap,
				vmap,
				fr,
				dataMap,
				__th_1,
			)
			return xaBeA64EmitMemcpyUnroll(0, immN, __th_2)
		} else {
			l8R := xaBeA64NewLbl(".Lmcp8_", st)
			l8 := alHead(l8R)
			ltR := xaBeA64NewLbl(".Lmcpt_", alTail(l8R))
			lt := alHead(ltR)
			ltlR := xaBeA64NewLbl(".Lmcptl_", alTail(ltR))
			ltl := alHead(ltlR)
			ldnR := xaBeA64NewLbl(".Lmcdn_", alTail(ltlR))
			ldn := alHead(ldnR)
			__th_1 := alTail(ldnR)
			__th_2 := xaBeA64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 0}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("bcond"), "le", ldn}, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 8}, __th_4)
			__th_6 := xaBeA64Emit([]any{alSym("bcond"), "lo", lt}, __th_5)
			__th_7 := xaBeA64Emit([]any{alSym("lbl"), l8}, __th_6)
			__th_8 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 1, 0}, __th_7)
			__th_9 := xaBeA64Emit([]any{alSym("str-x"), 16, 0, 0}, __th_8)
			__th_10 := xaBeA64Emit([]any{alSym("add-i"), 1, 1, 8}, __th_9)
			__th_11 := xaBeA64Emit([]any{alSym("add-i"), 0, 0, 8}, __th_10)
			__th_12 := xaBeA64Emit([]any{alSym("sub-i"), 2, 2, 8}, __th_11)
			__th_13 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 8}, __th_12)
			__th_14 := xaBeA64Emit([]any{alSym("bcond"), "cs", l8}, __th_13)
			__th_15 := xaBeA64Emit([]any{alSym("lbl"), lt}, __th_14)
			__th_16 := xaBeA64Emit([]any{alSym("cbz"), 2, ldn}, __th_15)
			__th_17 := xaBeA64Emit([]any{alSym("lbl"), ltl}, __th_16)
			__th_18 := xaBeA64Emit([]any{alSym("ldr-b"), 16, 1, 0}, __th_17)
			__th_19 := xaBeA64Emit([]any{alSym("str-b"), 16, 0, 0}, __th_18)
			__th_20 := xaBeA64Emit([]any{alSym("add-i"), 1, 1, 1}, __th_19)
			__th_21 := xaBeA64Emit([]any{alSym("add-i"), 0, 0, 1}, __th_20)
			__th_22 := xaBeA64Emit([]any{alSym("subs-i"), 2, 2, 1}, __th_21)
			__th_23 := xaBeA64Emit([]any{alSym("bcond"), "ne", ltl}, __th_22)
			return xaBeA64Emit([]any{alSym("lbl"), ldn}, __th_23)
		}
	} else if alEqual(opstr, "l.memset") {
		l8R := xaBeA64NewLbl(".Lmset8_", st)
		l8 := alHead(l8R)
		ltR := xaBeA64NewLbl(".Lmsett_", alTail(l8R))
		lt := alHead(ltR)
		ltlR := xaBeA64NewLbl(".Lmsettl_", alTail(ltR))
		ltl := alHead(ltlR)
		ldnR := xaBeA64NewLbl(".Lmsdn_", alTail(ltlR))
		ldn := alHead(ldnR)
		__th_1 := alTail(ldnR)
		__th_2 := xaBeA64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 0}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("bcond"), "le", ldn}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 8}, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("bcond"), "lo", lt}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("and-bm"), 1, 1, 0, 7}, __th_6)
		__th_8 := xaBeA64EmitImm64(16, 72340172838076673, __th_7)
		__th_9 := xaBeA64Emit([]any{alSym("mul"), 3, 1, 16}, __th_8)
		__th_10 := xaBeA64Emit([]any{alSym("lbl"), l8}, __th_9)
		__th_11 := xaBeA64Emit([]any{alSym("str-x"), 3, 0, 0}, __th_10)
		__th_12 := xaBeA64Emit([]any{alSym("add-i"), 0, 0, 8}, __th_11)
		__th_13 := xaBeA64Emit([]any{alSym("sub-i"), 2, 2, 8}, __th_12)
		__th_14 := xaBeA64Emit([]any{alSym("cmp-i"), 2, 8}, __th_13)
		__th_15 := xaBeA64Emit([]any{alSym("bcond"), "cs", l8}, __th_14)
		__th_16 := xaBeA64Emit([]any{alSym("lbl"), lt}, __th_15)
		__th_17 := xaBeA64Emit([]any{alSym("cbz"), 2, ldn}, __th_16)
		__th_18 := xaBeA64Emit([]any{alSym("lbl"), ltl}, __th_17)
		__th_19 := xaBeA64Emit([]any{alSym("str-b"), 1, 0, 0}, __th_18)
		__th_20 := xaBeA64Emit([]any{alSym("add-i"), 0, 0, 1}, __th_19)
		__th_21 := xaBeA64Emit([]any{alSym("subs-i"), 2, 2, 1}, __th_20)
		__th_22 := xaBeA64Emit([]any{alSym("bcond"), "ne", ltl}, __th_21)
		return xaBeA64Emit([]any{alSym("lbl"), ldn}, __th_22)
	} else if (alEqual(opstr, "l.fadd") ||
		alEqual(opstr, "l.fsub") ||
		alEqual(opstr, "l.fmul") ||
		alEqual(opstr, "l.fdiv")) {
		f32P := alEqual(alStr(d0Ty), "f32")
		fop := func() any {
			if alEqual(opstr, "l.fadd") {
				return alSym("fadd-d")
			} else if alEqual(opstr, "l.fsub") {
				return alSym("fsub-d")
			} else if alEqual(opstr, "l.fmul") {
				return alSym("fmul-d")
			} else {
				return alSym("fdiv-d")
			}
		}()
		return xaBeA64EmitFprBinop(
			fop,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
			f32P,
		)
	} else if alEqual(opstr, "l.fsqrt") {
		f32P := alEqual(alStr(d0Ty), "f32")
		ety := func() any { if alTruthy(f32P) { return "f32" }; return "f64" }()
		dx := xaBeA64OpFprId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return 30 }()
		s0 := xaBeA64LoadOpFprTyped(alHead(args), ety, tx, locMap, vmap, fr, dataMap, st)
		s1 := func() any {
			if alTruthy(f32P) {
				__th_1 := s0
				__th_2 := xaBeA64Emit([]any{alSym("fcvt-ds"), tx, tx}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("fsqrt-d"), tx, tx}, __th_2)
				return xaBeA64Emit([]any{alSym("fcvt-sd"), tx, tx}, __th_3)
			} else {
				return xaBeA64Emit([]any{alSym("fsqrt-d"), tx, tx}, s0)
			}
		}()
		return xaBeA64StoreFpr(d0Xloc, tx, fr, s1)
	} else if alEqual(opstr, "l.fma") {
		return xaBeA64EmitFma(
			d0Xloc,
			d0Ty,
			nth(0, args),
			nth(1, args),
			nth(2, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.fcmp") {
		return xaBeA64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.cvt.i64.f64") {
		dg := xaBeA64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 17 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpFpr(alHead(args), 30, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("fcvtzs-xd"), rD, 30}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("movz"), 16, 32768, 3}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("adds-i"), 31, rD, 1}, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("csel"), rD, 16, rD, "vs"}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("fcmp-d"), 30, 30}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("csel"), rD, 16, rD, "vs"}, __th_7)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_8)
	} else if alEqual(opstr, "l.cvt.f64.i64") {
		dx := xaBeA64OpFprId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return 30 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(alHead(args), 16, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("scvtf-dx"), tx, 16}, __th_2)
		return xaBeA64StoreFpr(d0Xloc, tx, fr, __th_3)
	} else if alEqual(opstr, "l.cvt.f32.f64") {
		return xaBeA64EmitFcvt(alSym("fcvt-sd"), "f64", d0Xloc, alHead(args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.cvt.f64.f32") {
		return xaBeA64EmitFcvt(alSym("fcvt-ds"), "f32", d0Xloc, alHead(args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.popcnt") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		dty := alStr(d0Ty)
		s0 := xaBeA64LoadOpGpr(alHead(args), 16, locMap, vmap, fr, nil, dataMap, st)
		s1 := func() any {
			if alEqual(dty, "i8") {
				return xaBeA64Emit([]any{alSym("and-bm"), 16, 16, 0, 7}, s0)
			} else if alEqual(dty, "i16") {
				return xaBeA64Emit([]any{alSym("and-bm"), 16, 16, 0, 15}, s0)
			} else if alEqual(dty, "i32") {
				return xaBeA64Emit([]any{alSym("and-bm"), 16, 16, 0, 31}, s0)
			} else {
				return s0
			}
		}()
		__th_1 := s1
		__th_2 := xaBeA64Emit([]any{alSym("fmov-dx"), 31, 16}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("cnt-8b"), 31, 31}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("addv-8b"), 31, 31}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("fmov-xd"), rD, 31}, __th_4)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_5)
	} else if alEqual(opstr, "l.ctz") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("rbit"), rD, rD}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("clz"), rD, rD}, __th_3)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_4)
	} else if alEqual(opstr, "l.clz") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("clz"), rD, rD}, __th_2)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
	} else if alEqual(opstr, "l.bswap") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		dty := alStr(d0Ty)
		s0 := xaBeA64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, st)
		s1 := func() any {
			if alEqual(dty, "i8") {
				return xaBeA64WrapRegWidth(rD, "i8", true, s0)
			} else if alEqual(dty, "i16") {
				__th_1 := s0
				__th_2 := xaBeA64Emit([]any{alSym("rev"), rD, rD}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("ubfm"), rD, rD, 48, 63}, __th_2)
				return xaBeA64WrapRegWidth(rD, "i16", true, __th_3)
			} else if alEqual(dty, "i32") {
				__th_1 := s0
				__th_2 := xaBeA64Emit([]any{alSym("rev32"), rD, rD}, __th_1)
				return xaBeA64WrapRegWidth(rD, "i32", true, __th_2)
			} else {
				return xaBeA64Emit([]any{alSym("rev"), rD, rD}, s0)
			}
		}()
		return xaBeA64StoreGpr(d0Xloc, rD, s1)
	} else if alEqual(opstr, "l.rotr32") {
		dg := xaBeA64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 16 }()
		wrapTy := func() any { if alEqual(alStr(d0Ty), "i32") { return "i32" }; return "i64" }()
		if alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(nth(0, args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("ror-i32"), rD, rD, alMod(xaAirVOpArg1(nth(1, args)), 32)}, __th_2)
			__th_4 := xaBeA64WrapRegWidth(rD, wrapTy, true, __th_3)
			return xaBeA64StoreGpr(d0Xloc, rD, __th_4)
		} else {
			ag := func() any { if alEq(xaAirVOpTag(nth(0, args)), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(nth(0, args)), locMap, vmap, fr)) }; return -1 }()
			bg := func() any { if alEq(xaAirVOpTag(nth(1, args)), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(nth(1, args)), locMap, vmap, fr)) }; return -1 }()
			ra := func() any { if (ag >= 0) { return ag }; return 16 }()
			rb := func() any { if (bg >= 0) { return bg }; return 17 }()
			s0 := func() any { if (ag < 0) { return xaBeA64LoadOpGpr(nth(0, args), ra, locMap, vmap, fr, nil, dataMap, st) }; return st }()
			s1 := func() any { if (bg < 0) { return xaBeA64LoadOpGpr(nth(1, args), rb, locMap, vmap, fr, nil, dataMap, s0) }; return s0 }()
			__th_1 := s1
			__th_2 := xaBeA64Emit([]any{alSym("rorv32"), rD, ra, rb}, __th_1)
			__th_3 := xaBeA64WrapRegWidth(rD, wrapTy, true, __th_2)
			return xaBeA64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else if alEqual(opstr, "l.cycles") {
		rD := func() any { if (xaBeA64OpGprId(d0Xloc) >= 0) { return xaBeA64OpGprId(d0Xloc) }; return 16 }()
		__th_1 := st
		__th_2 := xaBeA64Emit([]any{alSym("mrs-cntvct"), rD}, __th_1)
		return xaBeA64StoreGpr(d0Xloc, rD, __th_2)
	} else if alEqual(opstr, "l.cpu.has") {
		a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
		raw := func() any { if ((!(a0 == nil)) && stringp(xaAirVOpArg1(a0))) { return stringDowncase(xaAirVOpArg1(a0)) }; return "" }()
		v := func() any { if (alEqual(raw, "asimd") || alEqual(raw, "neon") || alEqual(raw, "fp")) { return 1 }; return 0 }()
		return xaBeA64StoreConstXloc(d0Xloc, []any{alSym("imm-i"), v}, nil, nil, st)
	} else if alEqual(opstr, "l.sys") {
		sysRegs := []any{"x8", "x0", "x1", "x2", "x3", "x4", "x5"}
		a0 := alHead(args)
		sysArgs := func() any {
			if alEq(xaAirVOpTag(a0), alSym("imm-sym")) {
				sname := stringDowncase(xaAirVOpArg1(a0))
				snum := xaBeA64SysNum(sname)
				if (snum == nil) {
					panic(alCat("Unknown Linux AArch64 syscall name in l.sys: ", sname))
				} else {
					return alCons([]any{alSym("imm-i"), snum}, alTail(args))
				}
			} else {
				return args
			}
		}()
		sp := xaBeA64MvRegPairsTyped(sysArgs, sysRegs, nil, locMap, vmap, nil, nil)
		movs := func() any { if (alHead(sp) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(sp), "x16") }()
		__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("A64 syscall parcopy error: ", nth(1, movs))) }() }; return xaBeA64EmitParcopyMovs(movs, fr, st) }()
		__th_2 := xaBeA64LoadImmTypedArgs(alTail(sp), locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("svc"), 0}, __th_2)
		return xaBeA64StoreGpr(d0Xloc, 0, __th_3)
	} else if alEqual(opstr, "l.fence") {
		ord := func() any {
			h := xaAirVGetAttr(xaAirInstAttrs(ins), "ord")
			if (h == nil) {
				return "sc"
			} else {
				return alStr(alTail(h))
			}
		}()
		if (alEqual(ord, "sc") || alEqual(ord, "acqrel")) {
			return xaBeA64Emit([]any{alSym("dmb-ish")}, st)
		} else {
			return st
		}
	} else if alEqual(opstr, "l.spin-hint") {
		return xaBeA64Emit([]any{alSym("yield")}, st)
	} else if (alEqual(opstr, "l.xchg") || alEqual(opstr, "l.xadd") || alEqual(opstr, "l.cas")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return alStr(d0Ty) }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		kind := func() any {
			if alEqual(opstr, "l.cas") {
				return "cas"
			} else if alEqual(opstr, "l.xadd") {
				return "xadd"
			} else {
				return "xchg"
			}
		}()
		return xaBeA64EmitAtomic(kind, mty, dsts, rem, locMap, vmap, fr, dataMap, st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_a64: ", opstr))
	}
}

// Collect `(dst-param-loc . src-arg-loc)` parallel-copy pairs for variable arguments on a CFG edge.
func xaBeA64BrefVarPairs(bparams any, argOps any, vmap any, locMap any, vrepM any, acc any) any {
	if ((bparams == nil) || (argOps == nil)) {
		return reverse(acc)
	} else {
		p := alHead(bparams)
		aop := alHead(argOps)
		if (!(alEq(xaAirVOpTag(aop), alSym("var")))) {
			return xaBeA64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
		} else {
			dvid := alGet(vmap, xaAirVParamName(p))
			svid := alGet(vmap, xaAirVOpArg1(aop))
			if ((dvid == nil) || (svid == nil)) {
				return xaBeA64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
			} else {
				dl := alGet(locMap, dvid)
				sl := alGet(locMap, svid)
				if ((dl == nil) || (sl == nil)) {
					return xaBeA64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
				} else {
					return xaBeA64BrefVarPairs(
						alTail(bparams),
						alTail(argOps),
						vmap,
						locMap,
						vrepM,
						alCons(alCons(xaAirRaParcopyTagLoc(dvid, dl, vrepM), xaAirRaParcopyTagLoc(svid, sl, vrepM)), acc),
					)
				}
			}
		}
	}
}

// Resolve variable SSA block-argument transfers on a CFG edge into cycle-free moves using `x16` as cycle temp.
func xaBeA64BrefEdgeMovs(bref any, airFn any, ctx any) any {
	bname := xaAirVOpArg1(bref)
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return nil
	} else {
		dstBid := alGet(alAt(ctx, 7), bname)
		dblk := xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid)
		locMap := alAt(ctx, 2)
		vmap := alAt(ctx, 3)
		vrepM := xaBeA64FrVrepM(alAt(ctx, 4))
		pairs := xaBeA64BrefVarPairs(xaAirBlkParams(dblk), bargs, vmap, locMap, vrepM, nil)
		if (pairs == nil) {
			return nil
		} else {
			movs := xaAirRaResolveParcopy(pairs, "x16")
			if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
				panic(alCat("A64 edge parcopy error: ", nth(1, movs)))
			} else {
				return movs
			}
		}
	}
}

// Materialize constant block arguments into target block-parameter locations on an outgoing edge.
func xaBeA64ConstEdgeArgs(bparams any, argOps any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if ((bparams == nil) || (argOps == nil)) {
		return st
	} else {
		p := alHead(bparams)
		op := alHead(argOps)
		return xaBeA64ConstEdgeArgs(
			alTail(bparams),
			alTail(argOps),
			locMap,
			vmap,
			fr,
			dataMap,
			func() any {
				if alEq(xaAirVOpTag(op), alSym("var")) {
					return st
				} else {
					dXloc := xaBeA64VregLoc(xaAirVParamName(p), locMap, vmap, fr)
					boxP := alEqual(alStr(xaAirVParamType(p)), "val")
					return xaBeA64MoveOpToXloc(dXloc, op, locMap, vmap, fr, boxP, dataMap, st)
				}
			}(),
		)
	}
}

// Return true if a block reference carries any non-variable (constant) edge argument.
func xaBeA64EdgeHasConstP(argOps any) any {
	if (argOps == nil) {
		return nil
	} else if (!(alEq(xaAirVOpTag(alHead(argOps)), alSym("var")))) {
		return true
	} else {
		return xaBeA64EdgeHasConstP(alTail(argOps))
	}
}

// Emit pre-resolved variable parcopies followed by constant edge argument materializations.
func xaBeA64EmitEdgeCopiesMovs(movs any, bref any, airFn any, ctx any, st any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	bmap := alAt(ctx, 7)
	bname := xaAirVOpArg1(bref)
	dstBid := alGet(bmap, bname)
	bparams := xaAirBlkParams(xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid))
	__th_1 := st
	__th_2 := xaBeA64EmitParcopyMovs(movs, fr, __th_1)
	return xaBeA64ConstEdgeArgs(bparams, xaAirVOpArg2(bref), locMap, vmap, fr, dataMap, __th_2)
}

// Resolve and emit all SSA block-argument transfers for one outgoing CFG edge.
func xaBeA64EmitEdgeCopies(srcBid any, bref any, airFn any, ctx any, st any) any {
	return xaBeA64EmitEdgeCopiesMovs(xaBeA64BrefEdgeMovs(bref, airFn, ctx), bref, airFn, ctx, st)
}

// Emit edge copies for a block reference and branch to it unless it falls through to `next-bid`.
func xaBeA64EmitJumpToBref(srcBid any, bref0 any, nextBid any, airFn any, ctx any, st any) any {
	bjoinM := alAt(ctx, 9)
	bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeA64ResolveBref(bref0, bjoinM, 6) }()
	bmap := alAt(ctx, 7)
	blkLblMap := alAt(ctx, 6)
	dstBid := alGet(bmap, xaAirVOpArg1(bref))
	dstLbl := alGet(blkLblMap, dstBid)
	st1 := xaBeA64EmitEdgeCopies(srcBid, bref, airFn, ctx, st)
	if ((!(nextBid == nil)) && (dstBid == nextBid)) {
		return st1
	} else {
		return xaBeA64Emit([]any{alSym("b"), dstLbl}, st1)
	}
}

// Materialize typed immediate operands (GPR with optional boxing, or f32/f64 FPR) into target registers.
func xaBeA64LoadImmTypedArgs(items any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (items == nil) {
		return st
	} else {
		it := alHead(items)
		rname := nth(0, it)
		op := nth(1, it)
		boxP := nth(2, it)
		rk := nth(3, it)
		gid := xaBeA64GprId(rname)
		if (gid >= 0) {
			return xaBeA64LoadImmTypedArgs(
				alTail(items),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeA64LoadOpGpr(op, gid, locMap, vmap, fr, boxP, dataMap, st),
			)
		} else {
			fid := xaBeA64FprId(rname)
			return xaBeA64LoadImmTypedArgs(
				alTail(items),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeA64LoadOpFprTyped(op, alStr(rk), fid, locMap, vmap, fr, dataMap, st),
			)
		}
	}
}

// Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
func xaBeA64PartitionRetArgs(args any, rets any, valtbl any, gacc any, facc any) any {
	if (args == nil) {
		return alCons(reverse(gacc), reverse(facc))
	} else {
		op := alHead(args)
		rty := func() any { if pairp(rets) { return alHead(rets) }; return xaAirVOpType(op, valtbl) }()
		nrets := func() any { if pairp(rets) { return alTail(rets) }; return nil }()
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (rty == nil) { return "val" }; return rty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeA64PartitionRetArgs(alTail(args), nrets, valtbl, gacc, alCons(alCons(op, rty), facc))
		} else {
			return xaBeA64PartitionRetArgs(alTail(args), nrets, valtbl, alCons(alCons(op, rty), gacc), facc)
		}
	}
}

// Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
func xaBeA64TypedRegPairs(items any, regs any, rkSimdP any, vmap any, locMap any, regAcc any, immAcc any) any {
	if ((items == nil) || (regs == nil)) {
		return alCons(reverse(regAcc), reverse(immAcc))
	} else {
		it := alHead(items)
		op := alHead(it)
		ty := alTail(it)
		boxP := alEqual(alStr(ty), "val")
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (ty == nil) { return "val" }; return ty }()))
		itemSimdP := alAnd(rkSimdP, func() any { return alEq(rk, alSym("simd")) })
		rname := alHead(regs)
		if alEq(xaAirVOpTag(op), alSym("var")) {
			loc0 := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
			loc := func() any { if (alTruthy(itemSimdP) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
			return xaBeA64TypedRegPairs(
				alTail(items),
				alTail(regs),
				rkSimdP,
				vmap,
				locMap,
				alCons(alCons(rname, loc), regAcc),
				immAcc,
			)
		} else {
			return xaBeA64TypedRegPairs(
				alTail(items),
				alTail(regs),
				rkSimdP,
				vmap,
				locMap,
				regAcc,
				alCons([]any{rname, op, boxP, ty}, immAcc),
			)
		}
	}
}

// Store multi-value GPR return values at indices 8..11 into thread-context mv-roots (`[x28 + 232..256]`).
func xaBeA64StoreMvExtraTyped(items any, idx any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (items == nil) {
		return st
	} else if (idx < 8) {
		return xaBeA64StoreMvExtraTyped(alTail(items), alWrap((idx + 1)), locMap, vmap, fr, dataMap, st)
	} else if (!alTruthy(xaBeA64MvOffOkP(idx))) {
		panic(alCat("A64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else {
		it := alHead(items)
		op := alHead(it)
		boxP := alEqual(alStr(alTail(it)), "val")
		tcOff := alWrap((232 + alWrap((8 * alWrap((idx - 8))))))
		return xaBeA64StoreMvExtraTyped(
			alTail(items),
			alWrap((idx + 1)),
			locMap,
			vmap,
			fr,
			dataMap,
			func() any {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(op, 16, locMap, vmap, fr, boxP, dataMap, __th_1)
				return xaBeA64EmitStoreOff(alSym("x"), 16, 28, tcOff, 17, __th_2)
			}(),
		)
	}
}

// Lower `ret`: populate `d0..d7` and `x0..x7` (setting `[x28+216]`/`[x28+224]` for MV returns
// or clearing `[x28+224]` with XZR for single returns), run profiler exit + epilogue, and emit `ret`.
func xaBeA64EmitRet(args any, airFn any, ctx any, st any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	valtbl := xaAirFnValtbl(airFn)
	part := xaBeA64PartitionRetArgs(args, xaAirFnRets(airFn), valtbl, nil, nil)
	gprItems := alHead(part)
	fpItems := alTail(part)
	_fpChk := func() any { if alTruthy(xaBeA64FpRetCountOkP(xaListLen(fpItems))) { return nil }; return func() any { panic(alCat("A64 ret FP overflow: max 8 FP/SIMD return regs, got ", alStr(xaListLen(fpItems)))) }() }()
	tfp := []any{"d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"}
	fpSp := func() any { if (fpItems == nil) { return alCons(nil, nil) }; return xaBeA64TypedRegPairs(fpItems, tfp, true, vmap, locMap, nil, nil) }()
	fpMovs := func() any { if (alHead(fpSp) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(fpSp), "x16") }()
	stFp := func() any {
		if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) {
			panic(alCat("A64 ret FP parcopy error: ", nth(1, fpMovs)))
		} else {
			__th_1 := st
			__th_2 := xaBeA64EmitParcopyMovs(fpMovs, fr, __th_1)
			return xaBeA64LoadImmTypedArgs(alTail(fpSp), locMap, vmap, fr, dataMap, __th_2)
		}
	}()
	ng := xaListLen(gprItems)
	if (ng == 0) {
		__th_1 := stFp
		__th_2 := xaBeA64Emit([]any{alSym("movz"), 0, 7, 0}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_2)
		__th_4 := xaBeA64EmitProfExit(fr, __th_3)
		__th_5 := xaBeA64EmitEpilogue(fr, __th_4)
		return xaBeA64Emit([]any{alSym("ret")}, __th_5)
	} else if (ng == 1) {
		it0 := alHead(gprItems)
		a0 := alHead(it0)
		box0 := alEqual(alStr(alTail(it0)), "val")
		__th_1 := stFp
		__th_2 := xaBeA64LoadOpGpr(a0, 0, locMap, vmap, fr, box0, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_2)
		__th_4 := xaBeA64EmitProfExit(fr, __th_3)
		__th_5 := xaBeA64EmitEpilogue(fr, __th_4)
		return xaBeA64Emit([]any{alSym("ret")}, __th_5)
	} else {
		st1 := xaBeA64StoreMvExtraTyped(gprItems, 0, locMap, vmap, fr, dataMap, stFp)
		tret := []any{"x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"}
		mvPairs := xaBeA64TypedRegPairs(gprItems, tret, nil, vmap, locMap, nil, nil)
		regPairs := alHead(mvPairs)
		immItems := alTail(mvPairs)
		movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "x16") }()
		st2 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("A64 ret MV parcopy error: ", nth(1, movs))) }() }; return xaBeA64EmitParcopyMovs(movs, fr, st1) }()
		st3 := xaBeA64LoadImmTypedArgs(immItems, locMap, vmap, fr, dataMap, st2)
		framelessP := xaBeA64FrFramelessP(fr)
		st4 := func() any {
			__th_1 := st3
			__th_2 := xaBeA64EmitImm64(16, ng, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 216}, __th_2)
			__th_4 := xaBeA64Emit(
				func() any { if alTruthy(framelessP) { return []any{alSym("mov-rr"), 16, 29} }; return []any{alSym("ldr-x"), 16, 29, 0} }(),
				__th_3,
			)
			return xaBeA64Emit([]any{alSym("str-x"), 16, 28, 224}, __th_4)
		}()
		__th_1 := st4
		__th_2 := xaBeA64EmitProfExit(fr, __th_1)
		__th_3 := xaBeA64EmitEpilogue(fr, __th_2)
		return xaBeA64Emit([]any{alSym("ret")}, __th_3)
	}
}

// Store extra multi-value `h.catch-ret` operands (indices 8..11) into `[x28 + 232..256]`.
func xaBeA64StoreMvExtra(args any, idx any, boxP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else if (idx < 8) {
		return xaBeA64StoreMvExtra(alTail(args), alWrap((idx + 1)), boxP, locMap, vmap, fr, dataMap, st)
	} else if (!alTruthy(xaBeA64MvOffOkP(idx))) {
		panic(alCat("A64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else {
		tcOff := alWrap((232 + alWrap((8 * alWrap((idx - 8))))))
		return xaBeA64StoreMvExtra(
			alTail(args),
			alWrap((idx + 1)),
			boxP,
			locMap,
			vmap,
			fr,
			dataMap,
			func() any {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(alHead(args), 16, locMap, vmap, fr, boxP, dataMap, __th_1)
				return xaBeA64EmitStoreOff(alSym("x"), 16, 28, tcOff, 17, __th_2)
			}(),
		)
	}
}

// Split operands for MV `h.catch-ret` or `l.sys` into fixed-register parcopy pairs and immediate items.
func xaBeA64MvRegPairsTyped(args any, regs any, boxP any, locMap any, vmap any, regAcc any, immAcc any) any {
	if ((args == nil) || (regs == nil)) {
		return alCons(reverse(regAcc), reverse(immAcc))
	} else {
		op := alHead(args)
		rname := alHead(regs)
		if alEq(xaAirVOpTag(op), alSym("var")) {
			loc := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
			return xaBeA64MvRegPairsTyped(
				alTail(args),
				alTail(regs),
				boxP,
				locMap,
				vmap,
				alCons(alCons(rname, loc), regAcc),
				immAcc,
			)
		} else {
			return xaBeA64MvRegPairsTyped(
				alTail(args),
				alTail(regs),
				boxP,
				locMap,
				vmap,
				regAcc,
				alCons([]any{rname, op, boxP, "val"}, immAcc),
			)
		}
	}
}

// Forward an active multi-value return across a frame-retaining tailcall by updating `[x28+224]`
// from `x29` to caller's saved `fp` (`[x29]`) before running epilogue and `ret`.
func xaBeA64EmitMvFwdEpilogue(fr any, st any) any {
	lskipR := xaBeA64NewLbl(".Lmvfw_", st)
	lskip := alHead(lskipR)
	__th_1 := alTail(lskipR)
	__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 224}, __th_1)
	__th_3 := xaBeA64Emit([]any{alSym("cmp-r"), 16, 29}, __th_2)
	__th_4 := xaBeA64Emit([]any{alSym("bcond"), "ne", lskip}, __th_3)
	__th_5 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 29, 0}, __th_4)
	__th_6 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 224}, __th_5)
	__th_7 := xaBeA64Emit([]any{alSym("lbl"), lskip}, __th_6)
	__th_8 := xaBeA64EmitProfExit(fr, __th_7)
	__th_9 := xaBeA64EmitEpilogue(fr, __th_8)
	return xaBeA64Emit([]any{alSym("ret")}, __th_9)
}

// Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its AArch64 `rt_tail_guard` descriptor code (0..21), or nil.
func xaBeA64RetguardCode(attrs any) any {
	a := xaAirVGetAttr(attrs, "ret-guard")
	if (a == nil) {
		return nil
	} else {
		k := alTail(a)
		if alEqual(k, "any") {
			return 0
		} else if alEqual(k, "fix") {
			return 1
		} else if alEqual(k, "f64") {
			return 2
		} else if (alEqual(k, "string") || alEqual(k, "str")) {
			return 3
		} else if (alEqual(k, "symbol") || alEqual(k, "sym")) {
			return 4
		} else if alEqual(k, "pair") {
			return 5
		} else if alEqual(k, "list") {
			return 6
		} else if alEqual(k, "vec") {
			return 7
		} else if alEqual(k, "map") {
			return 8
		} else if (alEqual(k, "closure") || alEqual(k, "clo") || alEqual(k, "fn")) {
			return 9
		} else if alEqual(k, "slice") {
			return 10
		} else if alEqual(k, "pid") {
			return 11
		} else if alEqual(k, "i64-vec") {
			return 12
		} else if alEqual(k, "f64-vec") {
			return 13
		} else if alEqual(k, "f32-vec") {
			return 14
		} else if alEqual(k, "i32-vec") {
			return 15
		} else if alEqual(k, "u8-vec") {
			return 16
		} else if alEqual(k, "number") {
			return 17
		} else if alEqual(k, "bigint") {
			return 18
		} else if alEqual(k, "future") {
			return 19
		} else if alEqual(k, "raw-f64-struct") {
			return 20
		} else if alEqual(k, "raw-i64-struct") {
			return 21
		} else {
			return nil
		}
	}
}

// Lower `tailcall.clo`: inline tag-4/arity check + true tail `br x16` (or `rt_tail_guard`) for matching closures,
// falling back to GC-staged `rt_call_clo` + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
func xaBeA64EmitTailcallClo(args any, attrs any, airFn any, ctx any, st any) any {
	opClo := alHead(args)
	cargs := alTail(args)
	argc := xaListLen(cargs)
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	valtbl := xaAirFnValtbl(airFn)
	tg := xaBeA64RetguardCode(attrs)
	lslowR := xaBeA64NewLbl(".Ltcslw_", st)
	lslow := alHead(lslowR)
	st1a := func() any {
		__th_1 := alTail(lslowR)
		__th_2 := xaBeA64LoadOpGpr(opClo, 16, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("and-bm"), 17, 16, 0, 2}, __th_2)
		__th_4 := xaBeA64Emit([]any{alSym("cmp-i"), 17, 4}, __th_3)
		__th_5 := xaBeA64Emit([]any{alSym("bcond"), "ne", lslow}, __th_4)
		return xaBeA64Emit([]any{alSym("ldur-x"), 17, 16, 12}, __th_5)
	}()
	st1 := func() any {
		if (argc == 0) {
			return xaBeA64Emit([]any{alSym("cbnz"), 17, lslow}, st1a)
		} else if (argc <= 4095) {
			__th_1 := st1a
			__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), 17, argc}, __th_1)
			return xaBeA64Emit([]any{alSym("bcond"), "ne", lslow}, __th_2)
		} else {
			__th_1 := st1a
			__th_2 := xaBeA64EmitImm64(16, argc, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-r"), 17, 16}, __th_2)
			return xaBeA64Emit([]any{alSym("bcond"), "ne", lslow}, __th_3)
		}
	}()
	cloPair := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return []any{alCons("x9", alGet(locMap, alGet(vmap, xaAirVOpArg1(opClo))))} }; return nil }()
	st2 := xaBeA64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1)
	st3 := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return st2 }; return xaBeA64LoadOpGpr(opClo, 9, locMap, vmap, fr, nil, dataMap, st2) }()
	st4a := func() any {
		__th_1 := st3
		__th_2 := xaBeA64EmitProfExit(fr, __th_1)
		return xaBeA64EmitEpilogue(fr, __th_2)
	}()
	st4 := func() any {
		if (tg == nil) {
			__th_1 := st4a
			__th_2 := xaBeA64Emit([]any{alSym("ldur-x"), 16, 9, 4}, __th_1)
			return xaBeA64Emit([]any{alSym("br"), 16}, __th_2)
		} else {
			__th_1 := st4a
			__th_2 := xaBeA64Emit([]any{alSym("ldur-x"), 10, 9, 4}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("movz"), 11, tg, 0}, __th_2)
			return xaBeA64Emit([]any{alSym("b"), "rt_tail_guard"}, __th_3)
		}
	}()
	st5 := func() any {
		__th_1 := st4
		__th_2 := xaBeA64Emit([]any{alSym("lbl"), lslow}, __th_1)
		__th_3 := xaBeA64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, __th_2)
		__th_4 := xaBeA64LoadOpGpr(opClo, 0, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeA64EmitImm64(1, argc, __th_4)
		__th_6 := xaBeA64EmitArgvPtr(2, argc, fr, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_6)
		__th_8 := xaBeA64Emit([]any{alSym("bl"), "rt_call_clo"}, __th_7)
		return xaBeA64ScrubStageSlots(argc, fr, __th_8)
	}()
	if (tg == nil) {
		return xaBeA64EmitMvFwdEpilogue(fr, st5)
	} else {
		__th_1 := st5
		__th_2 := xaBeA64Emit([]any{alSym("movz"), 11, tg, 0}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("bl"), "rt_tail_guard_chk"}, __th_2)
		__th_4 := xaBeA64EmitProfExit(fr, __th_3)
		__th_5 := xaBeA64EmitEpilogue(fr, __th_4)
		return xaBeA64Emit([]any{alSym("ret")}, __th_5)
	}
}

// Lower a sparse `switch` terminator as a linear chain of `cmp` + `b.eq` arm checks.
func xaBeA64EmitSwitchArms(srcBid any, opScrut any, scrutValP any, arms any, defBref any, nextBid any, airFn any, ctx any, st any) any {
	if (arms == nil) {
		return xaBeA64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st)
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref := xaAirVOpArg2(arm)
		bname := xaAirVOpArg1(bref)
		dstBid := alGet(alAt(ctx, 7), bname)
		dstLbl := alGet(alAt(ctx, 6), dstBid)
		fr := alAt(ctx, 4)
		locMap := alAt(ctx, 2)
		vmap := alAt(ctx, 3)
		dataMap := alAt(ctx, 1)
		keyOp := func() any {
			if stringp(key) {
				return []any{alSym("imm-sym"), key}
			} else {
				return []any{alSym("imm-i"), key}
			}
		}()
		sg := func() any { if alEq(xaAirVOpTag(opScrut), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr)) }; return -1 }()
		movs := xaBeA64BrefEdgeMovs(bref, airFn, ctx)
		hasEc := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(bref)), func() any { return pairp(movs) })
		stCmp := func() any {
			if ((sg >= 0) &&
				numberp(key) &&
				alTruthy(func() any {
					kval := func() any { if alTruthy(scrutValP) { return func() any { if alTruthy(xaBeA64FixnumFits(key)) { return (key * 8) }; return nil }() }; return key }()
					return ((!(kval == nil)) && (kval >= 0) && (kval <= 4095))
				}())) {
				return xaBeA64Emit(
					[]any{
						alSym("cmp-i"),
						sg,
						func() any { if alTruthy(scrutValP) { return (key * 8) }; return key }(),
					},
					st,
				)
			} else if (sg >= 0) {
				__th_1 := st
				__th_2 := xaBeA64LoadConstReg(keyOp, 16, scrutValP, dataMap, __th_1)
				return xaBeA64Emit([]any{alSym("cmp-r"), sg, 16}, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(opScrut, 17, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeA64LoadConstReg(keyOp, 16, scrutValP, dataMap, __th_2)
				return xaBeA64Emit([]any{alSym("cmp-r"), 17, 16}, __th_3)
			}
		}()
		if (!alTruthy(hasEc)) {
			return xaBeA64EmitSwitchArms(
				srcBid,
				opScrut,
				scrutValP,
				alTail(arms),
				defBref,
				nextBid,
				airFn,
				ctx,
				xaBeA64Emit([]any{alSym("bcond"), "eq", dstLbl}, stCmp),
			)
		} else {
			lnxtR := xaBeA64NewLbl(".Lswn_", stCmp)
			lnxt := alHead(lnxtR)
			st2 := func() any {
				__th_1 := alTail(lnxtR)
				__th_2 := xaBeA64Emit([]any{alSym("bcond"), "ne", lnxt}, __th_1)
				__th_3 := xaBeA64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("b"), dstLbl}, __th_3)
				return xaBeA64Emit([]any{alSym("lbl"), lnxt}, __th_4)
			}()
			return xaBeA64EmitSwitchArms(
				srcBid,
				opScrut,
				scrutValP,
				alTail(arms),
				defBref,
				nextBid,
				airFn,
				ctx,
				st2,
			)
		}
	}
}

// True when switch scrutinee `nm` is defined in block `bid` by `l.and` with a constant sign-safe mask in [0, span),
// so the jump-table index is always in range and its bounds check is redundant.
func xaBeA64SwitchMaskedP(airFn any, bid any, nm any, span any) any {
	insts := xaAirBlkInsts(xaAirVBlkAt(xaAirFnBlocks(airFn), bid))
	return xaBeA64SwitchMaskedLoop(insts, alWrap((xaAirVNinsts(insts) - 1)), nm, span)
}

// Scans a block backwards for the definition of `nm` (see xa-be-a64-switch-masked-p). Narrow results stay
// sign-extended in their 64-bit register, so i8 masks must clear bit 7 (< 128); other integer types need < span.
func xaBeA64SwitchMaskedLoop(insts any, i any, nm any, span any) any {
	if (i < 0) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		dsts := xaAirInstDsts(ins)
		if (pairp(dsts) && alEqual(xaAirVDstName(alHead(dsts)), nm)) {
			args := xaAirInstArgs(ins)
			a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			m := func() any { if (pairp(a1) && alEq(xaAirVOpTag(a1), alSym("imm-i"))) { return xaAirVOpArg1(a1) }; return nil }()
			dty := alStr(xaAirVDstType(alHead(dsts)))
			lim := func() any {
				if (alEqual(dty, "i64") || alEqual(dty, "i32") || alEqual(dty, "i16")) {
					return span
				} else if alEqual(dty, "i8") {
					if (span < 128) {
						return span
					} else {
						return 128
					}
				} else {
					return 0
				}
			}()
			return (alEqual(alStr(xaAirInstOp(ins)), "l.and") && numberp(m) && (m >= 0) && (m < lim))
		} else {
			return xaBeA64SwitchMaskedLoop(insts, alWrap((i - 1)), nm, span)
		}
	}
}

// Assign direct block labels (when edge-copy-free) or trampoline labels for each distinct jump-table switch key.
func xaBeA64JtblPrepArms(srcBid any, arms any, kmap any, tramps any, airFn any, ctx any, st any) any {
	if (arms == nil) {
		return []any{kmap, reverse(tramps), st}
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref0 := xaAirVOpArg2(arm)
		bjoinM := alAt(ctx, 9)
		bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeA64ResolveBref(bref0, bjoinM, 6) }()
		if alHas(kmap, key) {
			return xaBeA64JtblPrepArms(srcBid, alTail(arms), kmap, tramps, airFn, ctx, st)
		} else {
			bname := xaAirVOpArg1(bref)
			dstBid := alGet(alAt(ctx, 7), bname)
			dstLbl := alGet(alAt(ctx, 6), dstBid)
			movs := xaBeA64BrefEdgeMovs(bref, airFn, ctx)
			hasEc := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(bref)), func() any { return pairp(movs) })
			directLbl := func() any { if ((!alTruthy(hasEc)) && (alLen(ctx) > 11)) { return alGet(alAt(ctx, 11), dstBid) }; return nil }()
			if (!(directLbl == nil)) {
				return xaBeA64JtblPrepArms(srcBid, alTail(arms), alPut(kmap, key, directLbl), tramps, airFn, ctx, st)
			} else {
				lp := xaBeA64NewDataLbl("xjta_", st)
				tlbl := alHead(lp)
				return xaBeA64JtblPrepArms(
					srcBid,
					alTail(arms),
					alPut(kmap, key, tlbl),
					alCons([]any{tlbl, bref, dstLbl}, tramps),
					airFn,
					ctx,
					alTail(lp),
				)
			}
		}
	}
}

// Emit contiguous 8-byte label address entries in `.data` for a dense switch jump table.
func xaBeA64EmitJtblData(cur any, lim any, kmap any, defTarget any, cm any) any {
	if (cur >= lim) {
		return cm
	} else {
		hit := alGet(kmap, cur)
		return xaBeA64EmitJtblData(
			(cur + 1),
			lim,
			kmap,
			defTarget,
			xaCmodEmitData([]any{47, func() any { if (hit == nil) { return defTarget }; return hit }()}, cm),
		)
	}
}

// Emit per-arm jump-table landing pads that run SSA edge copies before branching to the target block.
func xaBeA64EmitJtblTramps(srcBid any, tramps any, airFn any, ctx any, st any) any {
	if (tramps == nil) {
		return st
	} else {
		tr := alHead(tramps)
		tlbl := nth(0, tr)
		bref := nth(1, tr)
		dstLbl := nth(2, tr)
		st1 := func() any {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("lbl"), tlbl}, __th_1)
			__th_3 := xaBeA64EmitEdgeCopies(srcBid, bref, airFn, ctx, __th_2)
			return xaBeA64Emit([]any{alSym("b"), dstLbl}, __th_3)
		}()
		return xaBeA64EmitJtblTramps(srcBid, alTail(tramps), airFn, ctx, st1)
	}
}

// Lower a dense integer `switch` into an O(1) jump table (`adr-lbl`, `ldr-rx [x16, idx, lsl #3]`, `br x16`)
// using direct register indexing, masked bounds elision, and zero-trampoline direct block labels where possible.
func xaBeA64EmitSwitchJtbl(srcBid any, info any, nextBid any, airFn any, ctx any, st any) any {
	opScrut := nth(0, info)
	scrutValP := nth(1, info)
	mn := nth(2, info)
	span := nth(3, info)
	arms := nth(4, info)
	bjoinM := alAt(ctx, 9)
	defBref := func() any { if (bjoinM == nil) { return nth(5, info) }; return xaBeA64ResolveBref(nth(5, info), bjoinM, 6) }()
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	defBid := alGet(alAt(ctx, 7), xaAirVOpArg1(defBref))
	defLocalLbl := alGet(alAt(ctx, 6), defBid)
	defMovs := xaBeA64BrefEdgeMovs(defBref, airFn, ctx)
	defHasEc := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(defBref)), func() any { return pairp(defMovs) })
	directDefLbl := func() any { if ((!alTruthy(defHasEc)) && (alLen(ctx) > 11)) { return alGet(alAt(ctx, 11), defBid) }; return nil }()
	dtR := func() any { if (!(directDefLbl == nil)) { return alCons(directDefLbl, st) }; return xaBeA64NewDataLbl("xjtd_", st) }()
	defTarget := alHead(dtR)
	defBrLbl := func() any { if (!(directDefLbl == nil)) { return defLocalLbl }; return defTarget }()
	pr := xaBeA64JtblPrepArms(srcBid, arms, map[any]any{}, nil, airFn, ctx, alTail(dtR))
	kmap := nth(0, pr)
	tramps := nth(1, pr)
	st1 := nth(2, pr)
	jlp := xaBeA64NewDataLbl("xjtbl_", st1)
	jtblLbl := alHead(jlp)
	st2 := alTail(jlp)
	cm1 := func() any {
		__th_1 := nth(2, st2)
		__th_2 := xaCmodEmitData([]any{50}, __th_1)
		__th_3 := xaCmodEmitData([]any{0, jtblLbl}, __th_2)
		return xaBeA64EmitJtblData(mn, (mn + span), kmap, defTarget, __th_3)
	}()
	st3 := []any{nth(0, st2), nth(1, st2), cm1}
	sg := func() any { if alEq(xaAirVOpTag(opScrut), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr)) }; return -1 }()
	st4 := func() any {
		if ((mn == 0) &&
			(!alTruthy(scrutValP)) &&
			(sg >= 0) &&
			(sg < 31) &&
			(!(sg == 16)) &&
			(!(sg == 17))) {
			sChk := func() any {
				if alTruthy(xaBeA64SwitchMaskedP(airFn, srcBid, xaAirVOpArg1(opScrut), span)) {
					return st3
				} else {
					__th_1 := st3
					__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), sg, span}, __th_1)
					return xaBeA64Emit([]any{alSym("bcond"), "cs", defBrLbl}, __th_2)
				}
			}()
			__th_1 := sChk
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 16, jtblLbl}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("ldr-rx"), 16, 16, sg, 1}, __th_2)
			return xaBeA64Emit([]any{alSym("br"), 16}, __th_3)
		} else {
			sLd := xaBeA64LoadOpGpr(opScrut, 17, locMap, vmap, fr, nil, dataMap, st3)
			sUn := func() any {
				if alTruthy(scrutValP) {
					__th_1 := sLd
					__th_2 := xaBeA64Emit([]any{alSym("tst-bm"), 17, 0, 2}, __th_1)
					__th_3 := xaBeA64Emit([]any{alSym("bcond"), "ne", defBrLbl}, __th_2)
					return xaBeA64Emit([]any{alSym("sbfm"), 17, 17, 3, 63}, __th_3)
				} else {
					return sLd
				}
			}()
			sRb := func() any { if alEqual(mn, 0) { return sUn }; return xaBeA64EmitAddOff(17, 17, (0 - mn), 16, sUn) }()
			__th_1 := sRb
			__th_2 := xaBeA64Emit([]any{alSym("cmp-i"), 17, span}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("bcond"), "cs", defBrLbl}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("adr-lbl"), 16, jtblLbl}, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("ldr-rx"), 16, 16, 17, 1}, __th_4)
			return xaBeA64Emit([]any{alSym("br"), 16}, __th_5)
		}
	}()
	st5 := xaBeA64EmitJtblTramps(srcBid, tramps, airFn, ctx, st4)
	if (!(directDefLbl == nil)) {
		return st5
	} else {
		__th_1 := st5
		__th_2 := xaBeA64Emit([]any{alSym("lbl"), defTarget}, __th_1)
		return xaBeA64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, __th_2)
	}
}

// Construct a `bcond`, `cbz`/`cbnz`, or `tbz`/`tbnz` branch instruction depending on `zreg`.
func xaBeA64MkCondBr(cc any, zreg any, lbl any) any {
	if (zreg == nil) {
		return []any{alSym("bcond"), cc, lbl}
	} else if pairp(zreg) {
		return []any{
			func() any { if alEqual(cc, "eq") { return alSym("tbz") }; return alSym("tbnz") }(),
			alHead(zreg),
			alTail(zreg),
			lbl,
		}
	} else {
		return []any{
			func() any { if alEqual(cc, "eq") { return alSym("cbz") }; return alSym("cbnz") }(),
			zreg,
			lbl,
		}
	}
}

// Emit a conditional branch (`bcond`/`cbz`/`tbz`) with fallthrough optimization and minimal edge-copy blocks.
func xaBeA64EmitCondBrCore(cc any, zreg any, bid any, tbref0 any, fbref0 any, nextBid any, airFn any, ctx any, st any) any {
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	bjoinM := alAt(ctx, 9)
	tbref := func() any { if (bjoinM == nil) { return tbref0 }; return xaBeA64ResolveBref(tbref0, bjoinM, 6) }()
	fbref := func() any { if (bjoinM == nil) { return fbref0 }; return xaBeA64ResolveBref(fbref0, bjoinM, 6) }()
	tbid := alGet(bmap, xaAirVOpArg1(tbref))
	fbid := alGet(bmap, xaAirVOpArg1(fbref))
	tlbl := alGet(blkLblMap, tbid)
	flbl := alGet(blkLblMap, fbid)
	tmovs := xaBeA64BrefEdgeMovs(tbref, airFn, ctx)
	fmovs := xaBeA64BrefEdgeMovs(fbref, airFn, ctx)
	tecP := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(tbref)), func() any { return pairp(tmovs) })
	fecP := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(fbref)), func() any { return pairp(fmovs) })
	invCc := xaBeA64InvertCc(cc)
	if ((!alTruthy(tecP)) && (!alTruthy(fecP))) {
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), st)
		} else if ((!(nextBid == nil)) && (tbid == nextBid)) {
			return xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, flbl), st)
		} else {
			__th_1 := st
			__th_2 := xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), __th_1)
			return xaBeA64Emit([]any{alSym("b"), flbl}, __th_2)
		}
	} else if (alTruthy(tecP) && (!alTruthy(fecP))) {
		st1 := func() any {
			__th_1 := st
			__th_2 := xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, flbl), __th_1)
			return xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
		}()
		if ((!(nextBid == nil)) && (tbid == nextBid)) {
			return st1
		} else {
			return xaBeA64Emit([]any{alSym("b"), tlbl}, st1)
		}
	} else if ((!alTruthy(tecP)) && alTruthy(fecP)) {
		st1 := func() any {
			__th_1 := st
			__th_2 := xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), __th_1)
			return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2)
		}()
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return st1
		} else {
			return xaBeA64Emit([]any{alSym("b"), flbl}, st1)
		}
	} else {
		lfR := xaBeA64NewLbl(".Lbrf_", st)
		lf := alHead(lfR)
		st1 := func() any {
			__th_1 := alTail(lfR)
			__th_2 := xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, lf), __th_1)
			__th_3 := xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("b"), tlbl}, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("lbl"), lf}, __th_4)
			return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_5)
		}()
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return st1
		} else {
			return xaBeA64Emit([]any{alSym("b"), flbl}, st1)
		}
	}
}

// Emit a flag-based conditional branch (`bcond`) with edge copies and fallthrough handling.
func xaBeA64EmitCcBr(cc any, bid any, tbref any, fbref any, nextBid any, airFn any, ctx any, st any) any {
	return xaBeA64EmitCondBrCore(cc, nil, bid, tbref, fbref, nextBid, airFn, ctx, st)
}

// Emit a zero-test (`cbz`/`cbnz`) or bit-test (`tbz`/`tbnz`) conditional branch with edge copies.
func xaBeA64EmitZBr(cc any, zreg any, bid any, tbref any, fbref any, nextBid any, airFn any, ctx any, st any) any {
	return xaBeA64EmitCondBrCore(cc, zreg, bid, tbref, fbref, nextBid, airFn, ctx, st)
}

// Emit the 2-branch NZCV sequence required for compound AArch64 float predicates (`ueq`, `one`) after `fcmp-d`.
func xaBeA64EmitFcmp2Br(pred any, bid any, tbref0 any, fbref0 any, nextBid any, airFn any, ctx any, st any) any {
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	bjoinM := alAt(ctx, 9)
	tbref := func() any { if (bjoinM == nil) { return tbref0 }; return xaBeA64ResolveBref(tbref0, bjoinM, 6) }()
	fbref := func() any { if (bjoinM == nil) { return fbref0 }; return xaBeA64ResolveBref(fbref0, bjoinM, 6) }()
	tbid := alGet(bmap, xaAirVOpArg1(tbref))
	fbid := alGet(bmap, xaAirVOpArg1(fbref))
	tlbl := alGet(blkLblMap, tbid)
	flbl := alGet(blkLblMap, fbid)
	tmovs := xaBeA64BrefEdgeMovs(tbref, airFn, ctx)
	fmovs := xaBeA64BrefEdgeMovs(fbref, airFn, ctx)
	tecP := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(tbref)), func() any { return pairp(tmovs) })
	fecP := alOr(xaBeA64EdgeHasConstP(xaAirVOpArg2(fbref)), func() any { return pairp(fmovs) })
	trR := func() any { if alTruthy(tecP) { return xaBeA64NewLbl(".Lft_", st) }; return alCons(tlbl, st) }()
	tEdge := alHead(trR)
	frR := func() any { if alTruthy(fecP) { return xaBeA64NewLbl(".Lff_", alTail(trR)) }; return alCons(flbl, alTail(trR)) }()
	fEdge := alHead(frR)
	s0 := alTail(frR)
	s1 := func() any {
		if alEqual(pred, "ueq") {
			__th_1 := s0
			__th_2 := xaBeA64Emit([]any{alSym("bcond"), "eq", tEdge}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("bcond"), "vs", tEdge}, __th_2)
			return xaBeA64Emit([]any{alSym("b"), fEdge}, __th_3)
		} else {
			__th_1 := s0
			__th_2 := xaBeA64Emit([]any{alSym("bcond"), "mi", tEdge}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("bcond"), "gt", tEdge}, __th_2)
			return xaBeA64Emit([]any{alSym("b"), fEdge}, __th_3)
		}
	}()
	s2 := func() any {
		if alTruthy(tecP) {
			st1 := func() any {
				__th_1 := s1
				__th_2 := xaBeA64Emit([]any{alSym("lbl"), tEdge}, __th_1)
				return xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
			}()
			if ((!(nextBid == nil)) && (tbid == nextBid) && (!alTruthy(fecP))) {
				return st1
			} else {
				return xaBeA64Emit([]any{alSym("b"), tlbl}, st1)
			}
		} else {
			return s1
		}
	}()
	if alTruthy(fecP) {
		st2 := func() any {
			__th_1 := s2
			__th_2 := xaBeA64Emit([]any{alSym("lbl"), fEdge}, __th_1)
			return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2)
		}()
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return st2
		} else {
			return xaBeA64Emit([]any{alSym("b"), flbl}, st2)
		}
	} else {
		return s2
	}
}

// Worklist traversal counting vreg uses across operands, block refs, and switch arms.
func xaBeA64CountOpsWl(wl any, m any) any {
	if (wl == nil) {
		return m
	} else {
		op := alHead(wl)
		rest := alTail(wl)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("var")) {
			vn := xaAirVOpArg1(op)
			cnt := alGet(m, vn)
			return xaBeA64CountOpsWl(
				rest,
				alPut(m, vn, func() any { if (cnt == nil) { return 1 }; return alWrap((cnt + 1)) }()),
			)
		} else if alEq(tag, alSym("blk-ref")) {
			return xaBeA64CountOpsWl(xaRevPrepend(xaAirVOpArg2(op), rest), m)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(op)
			return xaBeA64CountOpsWl(xaRevPrepend(xaAirVOpArg2(bref), rest), m)
		} else {
			return xaBeA64CountOpsWl(rest, m)
		}
	}
}

// Accumulate vreg use counts across all instructions in a block.
func xaBeA64CountInstsUses(insts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		return xaBeA64CountInstsUses(insts, alWrap((i + 1)), n, xaBeA64CountOpsWl(xaAirInstArgs(ins), m))
	}
}

// Compute per-vreg use counts across a function to enable `tbz`/`tst`/`cbz`/compare+branch fusion.
func xaBeA64CountFnUsesBlks(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeA64CountInstsUses(insts, 0, xaAirVNinsts(insts), m)
		tm := xaAirBlkTerm(blk)
		m2 := func() any { if (tm == nil) { return m1 }; return xaBeA64CountOpsWl(xaAirTermArgs(tm), m1) }()
		return xaBeA64CountFnUsesBlks(blks, alWrap((i + 1)), n, m2)
	}
}

// Find the bit index `k` of a power-of-two unsigned integer, or nil if not a single set bit.
func xaBeA64Pow2BitLoop(u any, k any) any {
	if (k >= 64) {
		return nil
	} else if alEqual(u, 1) {
		return k
	} else if (alMod(u, 2) == 1) {
		return nil
	} else {
		return xaBeA64Pow2BitLoop(alDiv(u, 2), alWrap((k + 1)))
	}
}

// Return the bit position `0..63` if an integer constant is a single power of two (eligible for `tbz`/`tbnz`), else nil.
func xaBeA64Pow2Bit(val any) any {
	if ((!numberp(val)) || f64p(val)) {
		return nil
	} else {
		u := alMod(val, alBigInt("18446744073709551616"))
		if (u <= 0) {
			return nil
		} else {
			return xaBeA64Pow2BitLoop(u, 0)
		}
	}
}

// Map an AIR integer type (`i8`/`i16`/`i32`/`i64`) to its bit width for masking and bit-test fusion guards.
func xaBeA64TypeBitWidth(ty any) any {
	s := alStr(ty)
	if alEqual(s, "i8") {
		return 8
	} else if alEqual(s, "i16") {
		return 16
	} else if alEqual(s, "i32") {
		return 32
	} else {
		return 64
	}
}

// Pattern-match `m = l.and x, (1<<k); c = l.eq/ne m, (0|1<<k); br c` for 3-op fusion into a single `tbz`/`tbnz`.
func xaBeA64BrefVarCountLoop(cname any, ops any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		return xaBeA64BrefVarCountLoop(
			cname,
			alTail(ops),
			func() any { if (alEq(xaAirVOpTag(op), alSym("var")) && alEqual(xaAirVOpArg1(op), cname)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Check that substituting an integer constant for `cname` in edge arguments never feeds a `val`-typed block parameter.
func xaBeA64BrefSubstSafeLoop(cname any, bparams any, ops any) any {
	if ((bparams == nil) || (ops == nil)) {
		return true
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) &&
		alEqual(xaAirVOpArg1(alHead(ops)), cname) &&
		alTruthy(xaAirVTypeIsP(xaAirVParamType(alHead(bparams)), "val"))) {
		return nil
	} else {
		return xaBeA64BrefSubstSafeLoop(cname, alTail(bparams), alTail(ops))
	}
}

// Check whether replacing condition variable `cname` with a boolean immediate in `bref` is type-safe for its target block.
func xaBeA64BrefSubstSafeP(cname any, bref any, airFn any, bmap any) any {
	bname := xaAirVOpArg1(bref)
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return true
	} else {
		dstBid := alGet(bmap, bname)
		dblk := xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid)
		return xaBeA64BrefSubstSafeLoop(cname, xaAirBlkParams(dblk), bargs)
	}
}

// Replace every variable reference to `cname` in an edge argument list with `(imm-i imm-val)`.
func xaBeA64BrefSubstArgs(cname any, immVal any, ops any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		return xaBeA64BrefSubstArgs(
			cname,
			immVal,
			alTail(ops),
			alCons(func() any { if (alEq(xaAirVOpTag(op), alSym("var")) && alEqual(xaAirVOpArg1(op), cname)) { return []any{alSym("imm-i"), immVal} }; return op }(), acc),
		)
	}
}

// Substitute known branch condition value `imm-val` for `cname` inside a block reference's arguments.
func xaBeA64BrefSubst(cname any, immVal any, bref any) any {
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return bref
	} else {
		return []any{alSym("blk-ref"), xaAirVOpArg1(bref), xaBeA64BrefSubstArgs(cname, immVal, bargs, nil)}
	}
}

// Verify that condition variable `cname` is consumed only by this `br` (plus type-safe edge-arg uses that can be substituted).
func xaBeA64BrCondOnlyInTermP(cname any, targs any, useCntM any, airFn any, bmap any, fromBjoinP any) any {
	uc := alGet(useCntM, cname)
	tbref := nth(1, targs)
	fbref := nth(2, targs)
	nt := func() any { if alTruthy(fromBjoinP) { return 0 }; return xaBeA64BrefVarCountLoop(cname, xaAirVOpArg2(tbref), 0) }()
	nf := func() any { if alTruthy(fromBjoinP) { return 0 }; return xaBeA64BrefVarCountLoop(cname, xaAirVOpArg2(fbref), 0) }()
	ne := alWrap((nt + nf))
	return alAnd(
		(!(uc == nil)),
		func() any {
			return alAnd(
				(uc == alWrap((1 + ne))),
				func() any {
					return alOr(
						(ne == 0),
						func() any {
							return alAnd(
								(!(airFn == nil)),
								func() any {
									return alAnd(
										xaBeA64BrefSubstSafeP(cname, tbref, airFn, bmap),
										func() any {
											return xaBeA64BrefSubstSafeP(cname, fbref, airFn, bmap)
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

// Pattern-match `l.and x, (1 << bit)` + `l.eq`/`l.ne 0|mask` + `br` for fusion into AArch64 `tbz`/`tbnz`, or nil.
func xaBeA64MatchTbzBrEx(insts any, ni any, term any, useCntM any, airFn any, bmap any, fromBjoinP any) any {
	if ((ni < 2) || (term == nil) || (!(alEqual(alStr(xaAirTermOp(term)), "br")))) {
		return nil
	} else {
		targs := xaAirTermArgs(term)
		if ((targs == nil) || (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
			return nil
		} else {
			cname := xaAirVOpArg1(alHead(targs))
			lastIns := xaAirVInstAt(insts, alWrap((ni - 1)))
			lop := alStr(xaAirInstOp(lastIns))
			ldsts := xaAirInstDsts(lastIns)
			if ((!(alTruthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, bmap, fromBjoinP)))) ||
				(!(alEqual(lop, "l.eq") || alEqual(lop, "l.ne"))) ||
				(!pairp(ldsts)) ||
				(!(alTail(ldsts) == nil)) ||
				(!(alEqual(xaAirVDstName(alHead(ldsts)), cname)))) {
				return nil
			} else {
				prevIns := xaAirVInstAt(insts, alWrap((ni - 2)))
				pop := alStr(xaAirInstOp(prevIns))
				pdsts := xaAirInstDsts(prevIns)
				if ((!(alEqual(pop, "l.and"))) || (!pairp(pdsts)) || (!(alTail(pdsts) == nil))) {
					return nil
				} else {
					mname := xaAirVDstName(alHead(pdsts))
					muc := alGet(useCntM, mname)
					largs := xaAirInstArgs(lastIns)
					la0 := nth(0, largs)
					la1 := nth(1, largs)
					cmpVal := func() any {
						if (alEq(xaAirVOpTag(la0), alSym("var")) &&
							alEqual(xaAirVOpArg1(la0), mname) &&
							alEq(xaAirVOpTag(la1), alSym("imm-i"))) {
							return xaAirVOpArg1(la1)
						} else if (alEq(xaAirVOpTag(la1), alSym("var")) &&
							alEqual(xaAirVOpArg1(la1), mname) &&
							alEq(xaAirVOpTag(la0), alSym("imm-i"))) {
							return xaAirVOpArg1(la0)
						} else {
							return nil
						}
					}()
					if ((muc == nil) || (!(muc == 1)) || (cmpVal == nil) || (!numberp(cmpVal)) || f64p(cmpVal)) {
						return nil
					} else {
						pargs := xaAirInstArgs(prevIns)
						pa0 := nth(0, pargs)
						pa1 := nth(1, pargs)
						b0 := func() any { if alEq(xaAirVOpTag(pa1), alSym("imm-i")) { return xaBeA64Pow2Bit(xaAirVOpArg1(pa1)) }; return nil }()
						b1 := func() any { if ((b0 == nil) && alEq(xaAirVOpTag(pa0), alSym("imm-i"))) { return xaBeA64Pow2Bit(xaAirVOpArg1(pa0)) }; return nil }()
						bit := func() any { if (!(b0 == nil)) { return b0 }; return b1 }()
						maskVal := func() any {
							if (!(b0 == nil)) {
								return xaAirVOpArg1(pa1)
							} else if (!(b1 == nil)) {
								return xaAirVOpArg1(pa0)
							} else {
								return nil
							}
						}()
						srcOp := func() any { if (!(b0 == nil)) { return pa0 }; return pa1 }()
						bw := xaBeA64TypeBitWidth(xaAirVDstType(alHead(pdsts)))
						if ((bit == nil) || (bit >= bw)) {
							return nil
						} else {
							wmod := func() any {
								__xar_case_k := bw
								switch __xar_case_k {
								case 8:
									return 256
								case 16:
									return 65536
								case 32:
									return 4294967296
								default:
									return alBigInt("18446744073709551616")
								}
							}()
							ucmp := alMod(cmpVal, wmod)
							umsk := alMod(maskVal, wmod)
							if alEqual(ucmp, 0) {
								return []any{func() any { if alEqual(lop, "l.eq") { return "eq" }; return "ne" }(), srcOp, bit}
							} else if alEqual(ucmp, umsk) {
								return []any{func() any { if alEqual(lop, "l.eq") { return "ne" }; return "eq" }(), srcOp, bit}
							} else {
								return nil
							}
						}
					}
				}
			}
		}
	}
}

// Match a `tbz`/`tbnz`-fusible bit test and branch without edge-argument substitution context.
func xaBeA64MatchTbzBr(insts any, ni any, term any, useCntM any) any {
	return xaBeA64MatchTbzBrEx(insts, ni, term, useCntM, nil, nil, nil)
}

// Lower a matched single-bit mask+compare+branch directly into `tbz`/`tbnz`.
func xaBeA64LowerTbzBr(cc any, srcOp any, bit any, bid any, term any, nextBid any, airFn any, ctx any, st any) any {
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeA64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeA64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	sg := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)) }; return -1 }()
	treg := func() any { if (sg >= 0) { return sg }; return 16 }()
	st1 := func() any { if (sg >= 0) { return st }; return xaBeA64LoadOpGpr(srcOp, 16, locMap, vmap, fr, nil, dataMap, st) }()
	return xaBeA64EmitZBr(cc, alCons(treg, bit), bid, tbref, fbref, nextBid, airFn, ctx, st1)
}

// Pattern-match `m = l.and x, mask; c = l.eq/ne m, 0; br c` for fusion into `tst-bm`/`tst-r` + `bcond`.
func xaBeA64MatchTstBrEx(insts any, ni any, term any, useCntM any, ctx any, airFn any, fromBjoinP any) any {
	if ((ni < 2) || (term == nil) || (!(alEqual(alStr(xaAirTermOp(term)), "br")))) {
		return nil
	} else {
		targs := xaAirTermArgs(term)
		if ((targs == nil) || (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
			return nil
		} else {
			cname := xaAirVOpArg1(alHead(targs))
			lastIns := xaAirVInstAt(insts, alWrap((ni - 1)))
			lop := alStr(xaAirInstOp(lastIns))
			ldsts := xaAirInstDsts(lastIns)
			if ((!(alTruthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, alAt(ctx, 7), fromBjoinP)))) ||
				(!(alEqual(lop, "l.eq") || alEqual(lop, "l.ne"))) ||
				(!pairp(ldsts)) ||
				(!(alTail(ldsts) == nil)) ||
				(!(alEqual(xaAirVDstName(alHead(ldsts)), cname)))) {
				return nil
			} else {
				prevIns := xaAirVInstAt(insts, alWrap((ni - 2)))
				pop := alStr(xaAirInstOp(prevIns))
				pdsts := xaAirInstDsts(prevIns)
				if ((!(alEqual(pop, "l.and"))) || (!pairp(pdsts)) || (!(alTail(pdsts) == nil))) {
					return nil
				} else {
					mname := xaAirVDstName(alHead(pdsts))
					muc := alGet(useCntM, mname)
					largs := xaAirInstArgs(lastIns)
					la0 := nth(0, largs)
					la1 := nth(1, largs)
					zP := ((alEq(xaAirVOpTag(la0), alSym("var")) &&
							alEqual(xaAirVOpArg1(la0), mname) &&
							alEq(xaAirVOpTag(la1), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(la1), 0)) ||
						(alEq(xaAirVOpTag(la1), alSym("var")) &&
							alEqual(xaAirVOpArg1(la1), mname) &&
							alEq(xaAirVOpTag(la0), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(la0), 0)))
					if ((muc == nil) || (!(muc == 1)) || (!alTruthy(zP))) {
						return nil
					} else {
						pargs := xaAirInstArgs(prevIns)
						pa0 := nth(0, pargs)
						pa1 := nth(1, pargs)
						cc := func() any { if alEqual(lop, "l.eq") { return "eq" }; return "ne" }()
						bw := xaBeA64TypeBitWidth(xaAirVDstType(alHead(pdsts)))
						wmod := func() any {
							__xar_case_k := bw
							switch __xar_case_k {
							case 8:
								return 256
							case 16:
								return 65536
							case 32:
								return 4294967296
							default:
								return alBigInt("18446744073709551616")
							}
						}()
						i1P := (alEq(xaAirVOpTag(pa1), alSym("imm-i")) &&
							numberp(xaAirVOpArg1(pa1)) &&
							(!f64p(xaAirVOpArg1(pa1))))
						i0P := ((!alTruthy(i1P)) &&
							alEq(xaAirVOpTag(pa0), alSym("imm-i")) &&
							numberp(xaAirVOpArg1(pa0)) &&
							(!f64p(xaAirVOpArg1(pa0))))
						srcOp := func() any {
							if alTruthy(i1P) {
								return pa0
							} else if alTruthy(i0P) {
								return pa1
							} else {
								return nil
							}
						}()
						rawMask := func() any {
							if alTruthy(i1P) {
								return xaAirVOpArg1(pa1)
							} else if alTruthy(i0P) {
								return xaAirVOpArg1(pa0)
							} else {
								return nil
							}
						}()
						umsk := func() any { if (rawMask == nil) { return nil }; return alMod(rawMask, wmod) }()
						bm := func() any { if ((umsk == nil) || alEqual(umsk, 0)) { return nil }; return xaBeA64EncodeBitmask(umsk) }()
						if (!(bm == nil)) {
							return []any{alSym("bm"), cc, srcOp, bm}
						} else if (bw == 64) {
							locMap := alAt(ctx, 2)
							vmap := alAt(ctx, 3)
							fr := alAt(ctx, 4)
							g0 := func() any { if alEq(xaAirVOpTag(pa0), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(pa0), locMap, vmap, fr)) }; return -1 }()
							g1 := func() any { if alEq(xaAirVOpTag(pa1), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(pa1), locMap, vmap, fr)) }; return -1 }()
							if ((g0 >= 0) || (g1 >= 0) || alTruthy(i0P) || alTruthy(i1P)) {
								return []any{alSym("rr"), cc, pa0, pa1, g0, g1}
							} else {
								return nil
							}
						} else {
							return nil
						}
					}
				}
			}
		}
	}
}

// Match a `tst-bm`/`tst-r`-fusible mask test and branch without edge-argument substitution context.
func xaBeA64MatchTstBr(insts any, ni any, term any, useCntM any, ctx any) any {
	return xaBeA64MatchTstBrEx(insts, ni, term, useCntM, ctx, nil, nil)
}

// Lower a matched bitmask-test+branch into `tst-bm`/`tst-bm0`/`tst-r` followed by conditional branch.
func xaBeA64LowerTstBr(m any, bid any, term any, nextBid any, airFn any, ctx any, st any) any {
	kind := nth(0, m)
	cc := nth(1, m)
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeA64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeA64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	if alEq(kind, alSym("bm")) {
		srcOp := nth(2, m)
		bm := nth(3, m)
		sg := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)) }; return -1 }()
		r0 := func() any { if (sg >= 0) { return sg }; return 16 }()
		st1 := func() any { if (sg >= 0) { return st }; return xaBeA64LoadOpGpr(srcOp, 16, locMap, vmap, fr, nil, dataMap, st) }()
		top := func() any { if (nth(0, bm) == 1) { return alSym("tst-bm") }; return alSym("tst-bm0") }()
		st2 := xaBeA64Emit([]any{top, r0, nth(1, bm), nth(2, bm)}, st1)
		return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st2)
	} else {
		pa0 := nth(2, m)
		pa1 := nth(3, m)
		g0 := nth(4, m)
		g1 := nth(5, m)
		if (g0 >= 0) {
			r1 := func() any { if (g1 >= 0) { return g1 }; return 17 }()
			__th_1 := func() any { if (g1 >= 0) { return st }; return xaBeA64LoadOpGpr(pa1, 17, locMap, vmap, fr, nil, dataMap, st) }()
			__th_2 := xaBeA64Emit([]any{alSym("tst-r"), g0, r1}, __th_1)
			return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_2)
		} else if (g1 >= 0) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(pa0, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("tst-r"), 16, g1}, __th_2)
			return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_3)
		} else if alEq(xaAirVOpTag(pa1), alSym("imm-i")) {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(pa0, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64LoadOpGpr(pa1, 17, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("tst-r"), 16, 17}, __th_3)
			return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_4)
		} else {
			__th_1 := st
			__th_2 := xaBeA64LoadOpGpr(pa1, 16, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeA64LoadOpGpr(pa0, 17, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("tst-r"), 16, 17}, __th_3)
			return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_4)
		}
	}
}

// Check if a block's `br` consumes a single-use flag from the immediately preceding cmp/fcmp/ovf instruction.
func xaBeA64FusibleBrPEx(insts any, ni any, term any, useCntM any, airFn any, bmap any, fromBjoinP any) any {
	if ((ni <= 0) || (term == nil) || (!(alEqual(alStr(xaAirTermOp(term)), "br")))) {
		return nil
	} else {
		targs := xaAirTermArgs(term)
		if ((targs == nil) || (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
			return nil
		} else {
			cname := xaAirVOpArg1(alHead(targs))
			if (!(alTruthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, bmap, fromBjoinP)))) {
				return nil
			} else {
				lastIns := xaAirVInstAt(insts, alWrap((ni - 1)))
				lop := alStr(xaAirInstOp(lastIns))
				ldsts := xaAirInstDsts(lastIns)
				if (alTruthy(xaBeA64CmpOpP(lop)) || alEqual(lop, "l.fcmp")) {
					return (pairp(ldsts) && (alTail(ldsts) == nil) && alEqual(xaAirVDstName(alHead(ldsts)), cname))
				} else if (alEqual(lop, "l.add.ovf") ||
					alEqual(lop, "l.sub.ovf") ||
					alEqual(lop, "l.mul.ovf") ||
					alEqual(lop, "l.add.c") ||
					alEqual(lop, "l.sub.c")) {
					return (pairp(ldsts) && pairp(alTail(ldsts)) && alEqual(xaAirVDstName(nth(1, ldsts)), cname))
				} else {
					return nil
				}
			}
		}
	}
}

// Check whether a block's `br` is fusible with the preceding compare/ovf instruction without edge-arg substitution.
func xaBeA64FusibleBrP(insts any, ni any, term any, useCntM any) any {
	return xaBeA64FusibleBrPEx(insts, ni, term, useCntM, nil, nil, nil)
}

// Return the non-zero operand when a comparison tests against immediate 0 (eligible for `cbz`/`cbnz` fusion).
func xaBeA64CmpZeroArg(opA any, opB any) any {
	if (alEq(xaAirVOpTag(opB), alSym("imm-i")) && alEqual(xaAirVOpArg1(opB), 0)) {
		return opA
	} else if (alEq(xaAirVOpTag(opA), alSym("imm-i")) && alEqual(xaAirVOpArg1(opA), 0)) {
		return opB
	} else {
		return nil
	}
}

// Lower a fused compare/fcmp/ovf + `br` pair using `cbz`/`cbnz` or direct NZCV `bcond` without `cset`.
func xaBeA64LowerFusedBr(bid any, lastIns any, term any, nextBid any, airFn any, ctx any, st any) any {
	lop := alStr(xaAirInstOp(lastIns))
	largs := xaAirInstArgs(lastIns)
	ldsts := xaAirInstDsts(lastIns)
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeA64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeA64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	valtbl := xaAirFnValtbl(airFn)
	if alTruthy(xaBeA64CmpOpP(lop)) {
		zarg := func() any { if (alEqual(lop, "l.eq") || alEqual(lop, "l.ne")) { return xaBeA64CmpZeroArg(nth(0, largs), nth(1, largs)) }; return nil }()
		if (!(zarg == nil)) {
			zg := func() any { if alEq(xaAirVOpTag(zarg), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(zarg), locMap, vmap, fr)) }; return -1 }()
			zreg := func() any { if (zg >= 0) { return zg }; return 16 }()
			st1 := func() any { if (zg >= 0) { return st }; return xaBeA64LoadOpGpr(zarg, 16, locMap, vmap, fr, nil, dataMap, st) }()
			return xaBeA64EmitZBr(xaBeA64CmpOpCc(lop), zreg, bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else {
			cres := xaBeA64EmitCmpFlagsCc(
				xaBeA64CmpOpCc(lop),
				nil,
				nth(0, largs),
				nth(1, largs),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
			return xaBeA64EmitCcBr(alHead(cres), bid, tbref, fbref, nextBid, airFn, ctx, alTail(cres))
		}
	} else if alEqual(lop, "l.fcmp") {
		fres := xaBeA64EmitFcmpFlags(largs, valtbl, locMap, vmap, fr, dataMap, st)
		pred := alHead(fres)
		st1 := alTail(fres)
		cc1 := xaBeA64FcmpSingleCc(pred)
		if (!(cc1 == nil)) {
			return xaBeA64EmitCcBr(cc1, bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else {
			return xaBeA64EmitFcmp2Br(pred, bid, tbref, fbref, nextBid, airFn, ctx, st1)
		}
	} else {
		d0Xloc := xaBeA64VregLoc(xaAirVDstName(alHead(ldsts)), locMap, vmap, fr)
		kind := func() any {
			if alEqual(lop, "l.add.ovf") {
				return alSym("add-ovf")
			} else if alEqual(lop, "l.sub.ovf") {
				return alSym("sub-ovf")
			} else if alEqual(lop, "l.add.c") {
				return alSym("add-c")
			} else if alEqual(lop, "l.sub.c") {
				return alSym("sub-c")
			} else {
				return alSym("mul-ovf")
			}
		}()
		res := xaBeA64EmitAluOvfCore(
			kind,
			d0Xloc,
			nil,
			nil,
			nth(0, largs),
			nth(1, largs),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
		return xaBeA64EmitCcBr(alHead(res), bid, tbref, fbref, nextBid, airFn, ctx, alTail(res))
	}
}

// Emit an inline trap call on AArch64, setting up an x29/x30 frame first when the enclosing function is frameless.
func xaBeA64EmitTrapCall(lbl any, fr any, st any) any {
	st1 := func() any {
		if alTruthy(xaBeA64FrFramelessP(fr)) {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("stp-pre"), 29, 30, 31, -2}, __th_1)
			return xaBeA64Emit([]any{alSym("mov-rr"), 29, 31}, __th_2)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{alSym("bl"), lbl}, __th_1)
	return xaBeA64Emit([]any{alSym("brk"), 0}, __th_2)
}

// Emit a cold-path AArch64 trap call with a minimal frame when frameless so backtraces include the trapping leaf.
func xaBeA64EmitTrapCallCold(lbl any, fr any, st any) any {
	st1 := func() any {
		if alTruthy(xaBeA64FrFramelessP(fr)) {
			__th_1 := st
			__th_2 := xaBeA64EmitCold([]any{alSym("stp-pre"), 29, 30, 31, -2}, __th_1)
			return xaBeA64EmitCold([]any{alSym("mov-rr"), 29, 31}, __th_2)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeA64EmitCold([]any{alSym("bl"), lbl}, __th_1)
	return xaBeA64EmitCold([]any{alSym("brk"), 0}, __th_2)
}

// Map an AIR trap kind (`type`, `bounds`, `div0`, `arity`, `overflow`, `cap`, `stack`, `fuel`, `oom`, etc.) to its runtime label.
func xaBeA64TrapLabel(kind any) any {
	if alEqual(kind, "type") {
		return "rt_err_type"
	} else if alEqual(kind, "pair") {
		return "rt_err_pair"
	} else if alEqual(kind, "int") {
		return "rt_err_not_num"
	} else if alEqual(kind, "i64") {
		return "rt_err_i64_val"
	} else if alEqual(kind, "bounds") {
		return "rt_prim_oob"
	} else if alEqual(kind, "div0") {
		return "rt_div_zero"
	} else if alEqual(kind, "arity") {
		return "rt_err_arity"
	} else if alEqual(kind, "overflow") {
		return "rt_err_i64raw_ovf"
	} else if alEqual(kind, "cap") {
		return "rt_sb_cap_err"
	} else if alEqual(kind, "stack") {
		return "rt_sb_stack_err"
	} else if alEqual(kind, "fuel") {
		return "rt_sandbox_fuel_err"
	} else if alEqual(kind, "oom") {
		return "rt_gc_oom"
	} else {
		return "rt_err_type"
	}
}

// Lower all AIR block terminators (`jump`, `br` via `cbz`/`cbnz`, `switch`, `ret`, `tailcall/*`,
// `h.catch-ret` with arena unwind, `trap`, and `unreachable`).
func xaBeA64LowerTerm(bid any, term any, nextBid any, airFn any, ctx any, st any) any {
	if (term == nil) {
		return st
	} else {
		opstr := alStr(xaAirTermOp(term))
		args := xaAirTermArgs(term)
		fnLblMap := alAt(ctx, 0)
		dataMap := alAt(ctx, 1)
		locMap := alAt(ctx, 2)
		vmap := alAt(ctx, 3)
		fr := alAt(ctx, 4)
		valtbl := xaAirFnValtbl(airFn)
		if alEqual(opstr, "jump") {
			return xaBeA64EmitJumpToBref(bid, alHead(args), nextBid, airFn, ctx, st)
		} else if alEqual(opstr, "br") {
			opC := nth(0, args)
			tbref := nth(1, args)
			fbref := nth(2, args)
			cg := func() any { if alEq(xaAirVOpTag(opC), alSym("var")) { return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr)) }; return -1 }()
			zreg := func() any { if (cg >= 0) { return cg }; return 16 }()
			stTst := func() any { if (cg >= 0) { return st }; return xaBeA64LoadOpGpr(opC, 16, locMap, vmap, fr, nil, dataMap, st) }()
			return xaBeA64EmitZBr("ne", zreg, bid, tbref, fbref, nextBid, airFn, ctx, stTst)
		} else if alEqual(opstr, "switch") {
			jinfo := xaBeA64SwitchJtblInfo(args, valtbl)
			if (!(jinfo == nil)) {
				return xaBeA64EmitSwitchJtbl(bid, jinfo, nextBid, airFn, ctx, st)
			} else {
				opScrut := alHead(args)
				sty := xaAirVOpType(opScrut, valtbl)
				scrutValP := xaAirVTypeIsP(sty, "val")
				revRest := reverse(alTail(args))
				defBref := alHead(revRest)
				arms := reverse(alTail(revRest))
				return xaBeA64EmitSwitchArms(bid, opScrut, scrutValP, arms, defBref, nextBid, airFn, ctx, st)
			}
		} else if alEqual(opstr, "ret") {
			return xaBeA64EmitRet(args, airFn, ctx, st)
		} else if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
			cname := xaAirVCalleeName(args)
			flbl := xaBeA64FnLbl(cname, fnLblMap)
			tg := xaBeA64RetguardCode(xaAirTermAttrs(term))
			st1 := func() any {
				__th_1 := st
				__th_2 := xaBeA64EmitFixedArgsSetup(alTail(args), nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeA64EmitProfExit(fr, __th_2)
				return xaBeA64EmitEpilogue(fr, __th_3)
			}()
			if (tg == nil) {
				return xaBeA64Emit([]any{alSym("b"), flbl}, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 10, flbl}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("movz"), 11, tg, 0}, __th_2)
				return xaBeA64Emit([]any{alSym("b"), "rt_tail_guard"}, __th_3)
			}
		} else if alEqual(opstr, "tailcall.clo") {
			return xaBeA64EmitTailcallClo(args, xaAirTermAttrs(term), airFn, ctx, st)
		} else if alEqual(opstr, "tailcall.rt") {
			rtName := xaAirVCalleeName(args)
			cargs := alTail(args)
			varP := xaBeA64RtVariadicP(rtName)
			tg := xaBeA64RetguardCode(xaAirTermAttrs(term))
			if alTruthy(varP) {
				argc := xaListLen(cargs)
				st1 := func() any {
					__th_1 := st
					__th_2 := xaBeA64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, __th_1)
					__th_3 := xaBeA64EmitImm64(0, argc, __th_2)
					__th_4 := xaBeA64EmitArgvPtr(1, argc, fr, __th_3)
					__th_5 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_4)
					__th_6 := xaBeA64Emit([]any{alSym("bl"), rtName}, __th_5)
					return xaBeA64ScrubStageSlots(argc, fr, __th_6)
				}()
				if (tg == nil) {
					return xaBeA64EmitMvFwdEpilogue(fr, st1)
				} else {
					__th_1 := st1
					__th_2 := xaBeA64Emit([]any{alSym("movz"), 11, tg, 0}, __th_1)
					__th_3 := xaBeA64Emit([]any{alSym("bl"), "rt_tail_guard_chk"}, __th_2)
					__th_4 := xaBeA64EmitProfExit(fr, __th_3)
					__th_5 := xaBeA64EmitEpilogue(fr, __th_4)
					return xaBeA64Emit([]any{alSym("ret")}, __th_5)
				}
			} else {
				st1 := func() any {
					__th_1 := st
					__th_2 := xaBeA64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
					__th_3 := xaBeA64EmitProfExit(fr, __th_2)
					return xaBeA64EmitEpilogue(fr, __th_3)
				}()
				if (tg == nil) {
					return xaBeA64Emit([]any{alSym("b"), rtName}, st1)
				} else {
					__th_1 := st1
					__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 10, rtName}, __th_1)
					__th_3 := xaBeA64Emit([]any{alSym("movz"), 11, tg, 0}, __th_2)
					return xaBeA64Emit([]any{alSym("b"), "rt_tail_guard"}, __th_3)
				}
			}
		} else if alEqual(opstr, "h.catch-ret") {
			m := xaListLen(args)
			if (m == 0) {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("movz"), 0, 7, 0}, __th_2)
				return xaBeA64Emit([]any{alSym("b"), "rt_unwind_return"}, __th_3)
			} else if (m == 1) {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, __th_1)
				__th_3 := xaBeA64LoadOpGpr(alHead(args), 0, locMap, vmap, fr, true, dataMap, __th_2)
				return xaBeA64Emit([]any{alSym("b"), "rt_unwind_return"}, __th_3)
			} else {
				lnoaR := xaBeA64NewLbl(".Lcrna_", st)
				lnoa := alHead(lnoaR)
				st1 := xaBeA64StoreMvExtra(args, 0, true, locMap, vmap, fr, dataMap, alTail(lnoaR))
				tret := []any{"x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"}
				mvPairs := xaBeA64MvRegPairsTyped(args, tret, true, locMap, vmap, nil, nil)
				movs := func() any { if (alHead(mvPairs) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(mvPairs), "x16") }()
				__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("A64 catch-ret parcopy err: ", nth(1, movs))) }() }; return xaBeA64EmitParcopyMovs(movs, fr, st1) }()
				__th_2 := xaBeA64LoadImmTypedArgs(alTail(mvPairs), locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("ldr-x"), 9, 28, 208}, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("cbz"), 9, "rt_unwind_return"}, __th_3)
				__th_5 := xaBeA64EmitLoadOff(alSym("x"), 16, 28, 65496, 17, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("cbz"), 16, lnoa}, __th_5)
				__th_7 := xaBeA64Emit([]any{alSym("stp-pre"), 0, 1, 31, -2}, __th_6)
				__th_8 := xaBeA64Emit([]any{alSym("stp-pre"), 2, 3, 31, -2}, __th_7)
				__th_9 := xaBeA64Emit([]any{alSym("stp-pre"), 4, 5, 31, -2}, __th_8)
				__th_10 := xaBeA64Emit([]any{alSym("stp-pre"), 6, 7, 31, -2}, __th_9)
				__th_11 := xaBeA64Emit([]any{alSym("stp-pre"), 9, 30, 31, -2}, __th_10)
				__th_12 := xaBeA64Emit([]any{alSym("ldr-x"), 0, 9, 8}, __th_11)
				__th_13 := xaBeA64Emit([]any{alSym("mov-rr"), 1, 9}, __th_12)
				__th_14 := xaBeA64Emit([]any{alSym("bl"), "rt_arena_unwind_to"}, __th_13)
				__th_15 := xaBeA64Emit([]any{alSym("ldp-post"), 9, 30, 31, 2}, __th_14)
				__th_16 := xaBeA64Emit([]any{alSym("ldp-post"), 6, 7, 31, 2}, __th_15)
				__th_17 := xaBeA64Emit([]any{alSym("ldp-post"), 4, 5, 31, 2}, __th_16)
				__th_18 := xaBeA64Emit([]any{alSym("ldp-post"), 2, 3, 31, 2}, __th_17)
				__th_19 := xaBeA64Emit([]any{alSym("ldp-post"), 0, 1, 31, 2}, __th_18)
				__th_20 := xaBeA64Emit([]any{alSym("lbl"), lnoa}, __th_19)
				__th_21 := xaBeA64EmitImm64(16, m, __th_20)
				__th_22 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 216}, __th_21)
				__th_23 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 9, 8}, __th_22)
				__th_24 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 224}, __th_23)
				__th_25 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 9, 0}, __th_24)
				__th_26 := xaBeA64Emit([]any{alSym("str-x"), 16, 28, 208}, __th_25)
				__th_27 := xaBeA64Emit([]any{alSym("ldr-x"), 29, 9, 8}, __th_26)
				__th_28 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 9, 16}, __th_27)
				__th_29 := xaBeA64Emit([]any{alSym("mov-rr"), 31, 16}, __th_28)
				__th_30 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 9, 24}, __th_29)
				return xaBeA64Emit([]any{alSym("br"), 16}, __th_30)
			}
		} else if alEqual(opstr, "trap") {
			kind := alStr(xaAirVOpArg1(alHead(args)))
			if alEqual(kind, "user") {
				targs := alTail(args)
				argc := xaListLen(targs)
				__th_1 := st
				__th_2 := xaBeA64StageArgvLoop(targs, 0, argc, fr, locMap, vmap, dataMap, __th_1)
				__th_3 := xaBeA64EmitImm64(0, argc, __th_2)
				__th_4 := xaBeA64EmitArgvPtr(1, argc, fr, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("bl"), "rt_b_error"}, __th_4)
				__th_6 := xaBeA64ScrubStageSlots(argc, fr, __th_5)
				return xaBeA64EmitMvFwdEpilogue(fr, __th_6)
			} else if (alEqual(kind, "i64") && pairp(alTail(args))) {
				__th_1 := st
				__th_2 := xaBeA64LoadOpGpr(nth(1, args), 0, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeA64EmitTrapCall(xaBeA64TrapLabel(kind), fr, __th_2)
			} else {
				return xaBeA64EmitTrapCall(xaBeA64TrapLabel(kind), fr, st)
			}
		} else if alEqual(opstr, "unreachable") {
			return xaBeA64EmitTrapCall("rt_err_type", fr, st)
		} else {
			panic(alCat("Unknown AIR terminator in xa_be_a64: ", opstr))
		}
	}
}

// Gather RA locations, resolved AArch64 operands, and liveness flags for a catch handler block's parameters.
func xaBeA64CollectHandlerParams(params any, locMap any, vmap any, fr any, raAcc any, xlAcc any, liveAcc any) any {
	if (params == nil) {
		return []any{reverse(raAcc), reverse(xlAcc), reverse(liveAcc)}
	} else {
		pname := xaAirVParamName(alHead(params))
		vid := alGet(vmap, pname)
		liveP := alHas(xaBeA64FrLiveM(fr), vid)
		raloc := alGet(locMap, vid)
		xloc := xaBeA64ResolveLoc(raloc, fr)
		return xaBeA64CollectHandlerParams(
			alTail(params),
			locMap,
			vmap,
			fr,
			alCons(raloc, raAcc),
			alCons(xloc, xlAcc),
			alCons(liveP, liveAcc),
		)
	}
}

// Emit catch-handler landing-pad entry: restore all callee-saved GC/raw/FP registers and receive
// single- or multi-value caught payloads while clearing `[x28 + 224]`.
func xaBeA64EmitHandlerEntry(blk any, ctx any, st any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	params := xaAirBlkParams(blk)
	np := xaListLen(params)
	gprPairs := xaAppendFast(
		func() any { if alTruthy(xaBeA64FrCountedP(fr)) { return xaBeA64RootRegOffs(xaBeA64FrSavedRoots(fr), 0, nil) }; return xaBeA64FrSavedRawOffs(fr) }(),
		xaBeA64FrSavedRawsave(fr),
	)
	st1 := func() any {
		__th_1 := st
		__th_2 := xaBeA64RestoreRawPairs(alSym("x"), gprPairs, __th_1)
		return xaBeA64RestoreRawPairs(alSym("d"), xaBeA64FrSavedFpsave(fr), __th_2)
	}()
	if (np == 0) {
		return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st1)
	} else if (np == 1) {
		p0 := alHead(params)
		pname := xaAirVParamName(p0)
		live0 := xaBeA64VnameLiveP(pname, vmap, xaBeA64FrLiveM(fr))
		st2 := func() any { if alTruthy(live0) { return xaBeA64StoreGpr(xaBeA64VregLoc(pname, locMap, vmap, fr), 0, st1) }; return st1 }()
		return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st2)
	} else {
		hp := xaBeA64CollectHandlerParams(params, locMap, vmap, fr, nil, nil, nil)
		return xaBeA64EmitMvGprRecvCore(nth(0, hp), nth(1, hp), nth(2, hp), fr, nil, st1)
	}
}

// Detect a single-parameter boolean-join block that immediately branches on its parameter, returning `(tbref fbref)` or nil.
func xaBeA64BoolJoinInfo(blk any, bid any, useCntM any) any {
	if (bid == 0) {
		return nil
	} else {
		battrs := xaAirBlkAttrs(blk)
		if (pairp(battrs) &&
			(alTruthy(xaAirVHasAttrP(battrs, "handler")) || alTruthy(xaAirVHasAttrP(battrs, "loop-header")))) {
			return nil
		} else {
			params := xaAirBlkParams(blk)
			tm := xaAirBlkTerm(blk)
			if ((params == nil) ||
				pairp(alTail(params)) ||
				(tm == nil) ||
				(!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
				return nil
			} else {
				p0 := alHead(params)
				pname := xaAirVParamName(p0)
				pty := xaAirVParamType(p0)
				bname := xaAirBlkName(blk)
				targs := xaAirTermArgs(tm)
				tc := alHead(targs)
				tbref := nth(1, targs)
				fbref := nth(2, targs)
				insts := xaAirBlkInsts(blk)
				ni := xaAirVNinsts(insts)
				if (alTruthy(xaAirVTypeIsP(pty, "val")) ||
					(!(alEq(xaAirVOpTag(tc), alSym("var")))) ||
					(!(alEqual(alGet(useCntM, pname), 1))) ||
					alEqual(xaAirVOpArg1(tbref), bname) ||
					alEqual(xaAirVOpArg1(fbref), bname)) {
					return nil
				} else {
					cname := xaAirVOpArg1(tc)
					if ((ni == 0) && alEqual(cname, pname)) {
						return []any{tbref, fbref}
					} else if (ni == 1) {
						ins0 := xaAirVInstAt(insts, 0)
						op0 := alStr(xaAirInstOp(ins0))
						d0s := xaAirInstDsts(ins0)
						a0s := xaAirInstArgs(ins0)
						if (!(pairp(d0s) &&
							(alTail(d0s) == nil) &&
							alEqual(xaAirVDstName(alHead(d0s)), cname) &&
							alEqual(alGet(useCntM, cname), 1))) {
							return nil
						} else if ((alEqual(op0, "l.ne") || alEqual(op0, "l.eq")) &&
							alTruthy(func() any {
								x0 := nth(0, a0s)
								x1 := nth(1, a0s)
								return ((alEq(xaAirVOpTag(x0), alSym("var")) &&
										alEqual(xaAirVOpArg1(x0), pname) &&
										alEq(xaAirVOpTag(x1), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x1), 0)) ||
									(alEq(xaAirVOpTag(x1), alSym("var")) &&
										alEqual(xaAirVOpArg1(x1), pname) &&
										alEq(xaAirVOpTag(x0), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x0), 0)))
							}())) {
							if alEqual(op0, "l.eq") {
								return []any{fbref, tbref}
							} else {
								return []any{tbref, fbref}
							}
						} else if (alTruthy(xaAirVTypeIsP(pty, "b1")) &&
							alEqual(op0, "l.and") &&
							alTruthy(func() any {
								x0 := nth(0, a0s)
								x1 := nth(1, a0s)
								return ((alEq(xaAirVOpTag(x0), alSym("var")) &&
										alEqual(xaAirVOpArg1(x0), pname) &&
										alEq(xaAirVOpTag(x1), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x1), 1)) ||
									(alEq(xaAirVOpTag(x1), alSym("var")) &&
										alEqual(xaAirVOpArg1(x1), pname) &&
										alEq(xaAirVOpTag(x0), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x0), 1)))
							}())) {
							return []any{tbref, fbref}
						} else if (alTruthy(xaAirVTypeIsP(pty, "b1")) && alEqual(op0, "l.zext")) {
							hasTy := (pairp(a0s) && alEq(xaAirVOpTag(alHead(a0s)), alSym("imm-type")))
							s0 := func() any { if alTruthy(hasTy) { return nth(1, a0s) }; return alHead(a0s) }()
							if (alEq(xaAirVOpTag(s0), alSym("var")) && alEqual(xaAirVOpArg1(s0), pname)) {
								return []any{tbref, fbref}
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
			}
		}
	}
}

// Build a map of single-parameter boolean-join blocks that branch directly on their parameter for jump threading.
func xaBeA64BuildBoolJoins(blks any, i any, n any, useCntM any, m any) any {
	if (i >= n) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		info := xaBeA64BoolJoinInfo(blk, i, useCntM)
		return xaBeA64BuildBoolJoins(
			blks,
			alWrap((i + 1)),
			n,
			useCntM,
			func() any { if (info == nil) { return m }; return alPut(m, xaAirBlkName(blk), info) }(),
		)
	}
}

// Thread a block reference with a constant integer argument through boolean-join blocks up to `hops` steps.
func xaBeA64ResolveBref(bref any, bjoinM any, hops any) any {
	if ((hops <= 0) || (bjoinM == nil)) {
		return bref
	} else {
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		ent := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(bjoinM, bname) }; return nil }()
		if ((!(ent == nil)) && alEq(xaAirVOpTag(alHead(bargs)), alSym("imm-i"))) {
			nxt := func() any { if alEqual(xaAirVOpArg1(alHead(bargs)), 0) { return nth(1, ent) }; return nth(0, ent) }()
			return xaBeA64ResolveBref(nxt, bjoinM, alWrap((hops - 1)))
		} else {
			return bref
		}
	}
}

// Rewrite a `jump` into a boolean-join block into a direct `br` (for var arg) or threaded `jump` (for const arg).
func xaBeA64NormTermBjoin(term any, bjoinM any) any {
	if ((term == nil) || (bjoinM == nil) || (!(alEqual(alStr(xaAirTermOp(term)), "jump")))) {
		return term
	} else {
		bref := alHead(xaAirTermArgs(term))
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		ent := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(bjoinM, bname) }; return nil }()
		if (ent == nil) {
			return term
		} else {
			a0 := alHead(bargs)
			if alEq(xaAirVOpTag(a0), alSym("var")) {
				return xaAirMkTerm(
					alSym("br"),
					[]any{
						a0,
						xaBeA64ResolveBref(nth(0, ent), bjoinM, 5),
						xaBeA64ResolveBref(nth(1, ent), bjoinM, 5),
					},
					nil,
					nil,
				)
			} else if alEq(xaAirVOpTag(a0), alSym("imm-i")) {
				return xaAirMkTerm(alSym("jump"), []any{xaBeA64ResolveBref(bref, bjoinM, 6)}, nil, nil)
			} else {
				return term
			}
		}
	}
}

// Check whether a sub-word `l.load*`/`l.loadx` immediately followed by a single-use `l.zext` can fuse into one zero-extending load.
func xaBeA64FusibleLoadZextP(ins0 any, ins1 any, useCntM any) any {
	op1 := alStr(xaAirInstOp(ins1))
	if (!(alEqual(op1, "l.zext"))) {
		return nil
	} else {
		op0 := alStr(xaAirInstOp(ins0))
		if (!(alEqual(op0, "l.load") ||
			alEqual(op0, "l.load.imm") ||
			alEqual(op0, "l.load.vol") ||
			alEqual(op0, "l.load.acq") ||
			alEqual(op0, "l.load.sc") ||
			alEqual(op0, "l.loadx"))) {
			return nil
		} else {
			d0s := xaAirInstDsts(ins0)
			d1s := xaAirInstDsts(ins1)
			if (!(pairp(d0s) && (alTail(d0s) == nil) && pairp(d1s) && (alTail(d1s) == nil))) {
				return nil
			} else {
				ld0 := alHead(d0s)
				vname := xaAirVDstName(ld0)
				dty0 := alStr(xaAirVDstType(ld0))
				args0 := xaAirInstArgs(ins0)
				hasTy0 := (pairp(args0) && alEq(xaAirVOpTag(alHead(args0)), alSym("imm-type")))
				mty0 := func() any { if alTruthy(hasTy0) { return alStr(xaAirVOpArg1(alHead(args0))) }; return dty0 }()
				args1 := xaAirInstArgs(ins1)
				hasTy1 := (pairp(args1) && alEq(xaAirVOpTag(alHead(args1)), alSym("imm-type")))
				src1 := func() any { if alTruthy(hasTy1) { return nth(1, args1) }; return alHead(args1) }()
				dty1 := alStr(xaAirVDstType(alHead(d1s)))
				return (alEqual(alGet(useCntM, vname), 1) &&
					alEq(xaAirVOpTag(src1), alSym("var")) &&
					alEqual(xaAirVOpArg1(src1), vname) &&
					((alEqual(mty0, "i8") &&
							alEqual(dty0, "i8") &&
							(alEqual(dty1, "i64") || alEqual(dty1, "i32") || alEqual(dty1, "i16"))) ||
						(alEqual(mty0, "i16") && alEqual(dty0, "i16") && (alEqual(dty1, "i64") || alEqual(dty1, "i32"))) ||
						(alEqual(mty0, "i32") && alEqual(dty0, "i32") && alEqual(dty1, "i64"))))
			}
		}
	}
}

// Check whether an AIR type string represents a full 64-bit GPR value (`i64`, `val`, or `ptr`).
func xaBeA64Ty64P(ty any) any {
	s := alStr(ty)
	return (alEqual(s, "i64") || alEqual(s, "val") || alEqual(s, "ptr"))
}

// Map a 64-bit ALU op and shift op to the corresponding AArch64 shifted-register mnemonic, or nil.
func xaBeA64ShiftedAluOp(aluOp any, shOp any) any {
	if (alEqual(aluOp, "l.add") || alEqual(aluOp, "l.ptr.add")) {
		if alEqual(shOp, "l.shl") {
			return alSym("add-r-lsl")
		} else if alEqual(shOp, "l.shr") {
			return alSym("add-r-lsr")
		} else {
			return alSym("add-r-asr")
		}
	} else if alEqual(aluOp, "l.sub") {
		if alEqual(shOp, "l.shl") {
			return alSym("sub-r-lsl")
		} else if alEqual(shOp, "l.shr") {
			return alSym("sub-r-lsr")
		} else {
			return alSym("sub-r-asr")
		}
	} else if alEqual(aluOp, "l.and") {
		if alEqual(shOp, "l.shl") {
			return alSym("and-r-lsl")
		} else if alEqual(shOp, "l.shr") {
			return alSym("and-r-lsr")
		} else {
			return alSym("and-r-asr")
		}
	} else if alEqual(aluOp, "l.or") {
		if alEqual(shOp, "l.shl") {
			return alSym("orr-r-lsl")
		} else if alEqual(shOp, "l.shr") {
			return alSym("orr-r-lsr")
		} else {
			return alSym("orr-r-asr")
		}
	} else if alEqual(aluOp, "l.xor") {
		if alEqual(shOp, "l.shl") {
			return alSym("eor-r-lsl")
		} else if alEqual(shOp, "l.shr") {
			return alSym("eor-r-lsr")
		} else {
			return alSym("eor-r-asr")
		}
	} else {
		return nil
	}
}

// Match `c = l.<cmp>/l.fcmp ...; d = l.select c t f` (single-use c, GPR dest, branchless csel eligible).
func xaBeA64MatchCmpSelect(ins0 any, ins1 any, useCntM any, locMap any, vmap any, fr any) any {
	if (!(alEqual(alStr(xaAirInstOp(ins1)), "l.select"))) {
		return nil
	} else {
		op0 := alStr(xaAirInstOp(ins0))
		isIcmp := xaBeA64CmpOpP(op0)
		isFcmp := ((!alTruthy(isIcmp)) && alEqual(op0, "l.fcmp"))
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		if (!((alTruthy(isIcmp) || alTruthy(isFcmp)) &&
			pairp(d0s) &&
			(alTail(d0s) == nil) &&
			pairp(d1s) &&
			(alTail(d1s) == nil))) {
			return nil
		} else {
			cname := xaAirVDstName(alHead(d0s))
			a1s := xaAirInstArgs(ins1)
			opC := nth(0, a1s)
			opT := nth(1, a1s)
			opF := nth(2, a1s)
			d1 := alHead(d1s)
			d1Ty := xaAirVDstType(d1)
			d1Xloc := xaBeA64VregLoc(xaAirVDstName(d1), locMap, vmap, fr)
			dg := xaBeA64OpGprId(d1Xloc)
			if (!(alEqual(alGet(useCntM, cname), 1) &&
				alEq(xaAirVOpTag(opC), alSym("var")) &&
				alEqual(xaAirVOpArg1(opC), cname) &&
				(dg >= 0) &&
				(!alTruthy(xaAirVFloatTypeP(d1Ty))))) {
				return nil
			} else {
				kt := xaBeA64SelArmKind(opT, locMap, vmap, fr)
				kf := xaBeA64SelArmKind(opF, locMap, vmap, fr)
				if (alEq(alHead(kt), alSym("mem")) && alEq(alHead(kf), alSym("mem"))) {
					return nil
				} else if alTruthy(isIcmp) {
					return []any{alSym("icmp"), op0, dg, kt, kf, opT, opF}
				} else {
					fargs := xaAirInstArgs(ins0)
					hasPred := (pairp(fargs) && alEq(xaAirVOpTag(alHead(fargs)), alSym("imm-sym")))
					pred0 := func() any { if alTruthy(hasPred) { return stringDowncase(xaAirVOpArg1(alHead(fargs))) }; return "eq" }()
					pred := func() any {
						if alEqual(pred0, "==") {
							return "eq"
						} else if alEqual(pred0, "!=") {
							return "une"
						} else if alEqual(pred0, "<") {
							return "olt"
						} else if alEqual(pred0, "<=") {
							return "ole"
						} else if alEqual(pred0, ">") {
							return "ogt"
						} else if alEqual(pred0, ">=") {
							return "oge"
						} else {
							return pred0
						}
					}()
					cc1 := xaBeA64FcmpSingleCc(pred)
					if (cc1 == nil) {
						return nil
					} else {
						return []any{alSym("fcmp"), cc1, dg, kt, kf, opT, opF}
					}
				}
			}
		}
	}
}

// Lower a fused compare + `l.select` directly into flag-setting compare + branchless `csel` without `cset`.
func xaBeA64EmitFusedCmpSelect(m any, ins0 any, airFn any, ctx any, st any) any {
	kind := nth(0, m)
	dg := nth(2, m)
	kt := nth(3, m)
	kf := nth(4, m)
	opT := nth(5, m)
	opF := nth(6, m)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	valtbl := xaAirFnValtbl(airFn)
	a0s := xaAirInstArgs(ins0)
	cres := func() any {
		if alEq(kind, alSym("icmp")) {
			return xaBeA64EmitCmpFlagsCc(
				xaBeA64CmpOpCc(nth(1, m)),
				nil,
				nth(0, a0s),
				nth(1, a0s),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
		} else {
			fr0 := xaBeA64EmitFcmpFlags(a0s, valtbl, locMap, vmap, fr, dataMap, st)
			return alCons(nth(1, m), alTail(fr0))
		}
	}()
	effCc := alHead(cres)
	st1 := alTail(cres)
	rt := func() any {
		if alEq(alHead(kt), alSym("gpr")) {
			return alTail(kt)
		} else if alEq(alHead(kt), alSym("zero")) {
			return 31
		} else {
			return 16
		}
	}()
	rf := func() any {
		if alEq(alHead(kf), alSym("gpr")) {
			return alTail(kf)
		} else if alEq(alHead(kf), alSym("zero")) {
			return 31
		} else {
			return 17
		}
	}()
	st2 := func() any {
		if alEq(alHead(kf), alSym("mem")) {
			sF := xaBeA64LoadOpGpr(opF, 17, locMap, vmap, fr, nil, dataMap, st1)
			if (rt == 16) {
				return xaBeA64LoadOpGpr(opT, 16, locMap, vmap, fr, nil, dataMap, sF)
			} else {
				return sF
			}
		} else {
			sT := func() any { if (rt == 16) { return xaBeA64LoadOpGpr(opT, 16, locMap, vmap, fr, nil, dataMap, st1) }; return st1 }()
			if (rf == 17) {
				return xaBeA64LoadOpGpr(opF, 17, locMap, vmap, fr, nil, dataMap, sT)
			} else {
				return sT
			}
		}
	}()
	return xaBeA64Emit([]any{alSym("csel"), dg, rt, rf, effCc}, st2)
}

// Match 64-bit `l.shr` by immediate `sh` feeding `l.and` with a low contiguous mask `((1 << w) - 1)` for 1-insn `ubfx`.
func xaBeA64MatchUbfx(ins0 any, ins1 any, useCntM any, locMap any, vmap any, fr any) any {
	if (!(alEqual(alStr(xaAirInstOp(ins0)), "l.shr") && alEqual(alStr(xaAirInstOp(ins1)), "l.and"))) {
		return nil
	} else {
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		if (!(pairp(d0s) && (alTail(d0s) == nil) && pairp(d1s) && (alTail(d1s) == nil))) {
			return nil
		} else {
			d0 := alHead(d0s)
			d1 := alHead(d1s)
			vname := xaAirVDstName(d0)
			a0s := xaAirInstArgs(ins0)
			shOp := nth(1, a0s)
			if (!(alTruthy(xaBeA64Ty64P(xaAirVDstType(d0))) &&
				alTruthy(xaBeA64Ty64P(xaAirVDstType(d1))) &&
				alEqual(alGet(useCntM, vname), 1) &&
				alEq(xaAirVOpTag(shOp), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(shOp)) &&
				(!f64p(xaAirVOpArg1(shOp))))) {
				return nil
			} else {
				a1s := xaAirInstArgs(ins1)
				x0 := nth(0, a1s)
				x1 := nth(1, a1s)
				mOp := func() any {
					if (alEq(xaAirVOpTag(x0), alSym("var")) &&
						alEqual(xaAirVOpArg1(x0), vname) &&
						alEq(xaAirVOpTag(x1), alSym("imm-i"))) {
						return x1
					} else if (alEq(xaAirVOpTag(x1), alSym("var")) &&
						alEqual(xaAirVOpArg1(x1), vname) &&
						alEq(xaAirVOpTag(x0), alSym("imm-i"))) {
						return x0
					} else {
						return nil
					}
				}()
				if ((mOp == nil) || (!numberp(xaAirVOpArg1(mOp))) || f64p(xaAirVOpArg1(mOp))) {
					return nil
				} else {
					bm := xaBeA64EncodeBitmask(xaAirVOpArg1(mOp))
					sh := alMod(xaAirVOpArg1(shOp), 64)
					if ((!(bm == nil)) && (nth(0, bm) == 1) && (nth(1, bm) == 0) && (alWrap((sh + nth(2, bm))) <= 63)) {
						return []any{
							xaBeA64VregLoc(xaAirVDstName(d1), locMap, vmap, fr),
							nth(0, a0s),
							sh,
							alWrap((sh + nth(2, bm))),
						}
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Lower a fused `l.shr` + low-bitmask `l.and` directly into a single ARMv8 `ubfx` (`ubfm`) instruction.
func xaBeA64EmitFusedUbfx(m any, ctx any, st any) any {
	dstXloc := nth(0, m)
	srcOp := nth(1, m)
	immr := nth(2, m)
	imms := nth(3, m)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	dg := xaBeA64OpGprId(dstXloc)
	rd := func() any { if (dg >= 0) { return dg }; return 16 }()
	sg := xaBeA64OpGprReg(srcOp, locMap, vmap, fr)
	rs := func() any { if (sg >= 0) { return sg }; return 16 }()
	st1 := func() any { if (sg >= 0) { return st }; return xaBeA64LoadOpGpr(srcOp, 16, locMap, vmap, fr, nil, dataMap, st) }()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{alSym("ubfm"), rd, rs, immr, imms}, __th_1)
	return xaBeA64StoreGpr(dstXloc, rd, __th_2)
}

// Return true when immediate `op` already encodes directly in one instruction for 64-bit ALU op `op1`.
func xaBeA64AluImm1insnP(op1 any, op any) any {
	if (!(alEq(xaAirVOpTag(op), alSym("imm-i")) &&
		numberp(xaAirVOpArg1(op)) &&
		(!f64p(xaAirVOpArg1(op))))) {
		return nil
	} else {
		v := xaAirVOpArg1(op)
		if (alEqual(op1, "l.add") || alEqual(op1, "l.ptr.add") || alEqual(op1, "l.sub")) {
			return (((v >= -4095) && (v <= 4095)) ||
				((v >= -16773120) &&
					(v <= 16773120) &&
					(alMod(func() any { if (v < 0) { return (0 - v) }; return v }(), 4096) == 0)))
		} else if (alEqual(op1, "l.and") || alEqual(op1, "l.or") || alEqual(op1, "l.xor")) {
			return (!(xaBeA64EncodeBitmask(v) == nil))
		} else {
			return nil
		}
	}
}

// Match 64-bit constant shift (`l.shl`/`l.shr`/`l.sar`) feeding 64-bit `l.add`/`l.sub`/`l.and`/`l.or`/`l.xor`/`l.ptr.add`
// whenever at least one operand is in a GPR and `other-op` is not already a 1-instruction immediate.
func xaBeA64MatchShiftAlu(ins0 any, ins1 any, useCntM any, locMap any, vmap any, fr any) any {
	op0 := alStr(xaAirInstOp(ins0))
	if (!(alEqual(op0, "l.shl") || alEqual(op0, "l.shr") || alEqual(op0, "l.sar"))) {
		return nil
	} else {
		op1 := alStr(xaAirInstOp(ins1))
		mn := xaBeA64ShiftedAluOp(op1, op0)
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		if ((mn == nil) || (!(pairp(d0s) && (alTail(d0s) == nil) && pairp(d1s) && (alTail(d1s) == nil)))) {
			return nil
		} else {
			d0 := alHead(d0s)
			d1 := alHead(d1s)
			vname := xaAirVDstName(d0)
			a0s := xaAirInstArgs(ins0)
			shOp := nth(1, a0s)
			if (!(alTruthy(xaBeA64Ty64P(xaAirVDstType(d0))) &&
				alTruthy(xaBeA64Ty64P(xaAirVDstType(d1))) &&
				alEqual(alGet(useCntM, vname), 1) &&
				alEq(xaAirVOpTag(shOp), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(shOp)) &&
				(!f64p(xaAirVOpArg1(shOp))))) {
				return nil
			} else {
				a1s := xaAirInstArgs(ins1)
				x0 := nth(0, a1s)
				x1 := nth(1, a1s)
				rhsMatch := (alEq(xaAirVOpTag(x1), alSym("var")) && alEqual(xaAirVOpArg1(x1), vname))
				lhsMatch := ((!alTruthy(rhsMatch)) &&
					(!(alEqual(op1, "l.sub"))) &&
					alEq(xaAirVOpTag(x0), alSym("var")) &&
					alEqual(xaAirVOpArg1(x0), vname))
				if (!(alTruthy(rhsMatch) || alTruthy(lhsMatch))) {
					return nil
				} else {
					otherOp := func() any { if alTruthy(rhsMatch) { return x0 }; return x1 }()
					srcOp := nth(0, a0s)
					og := xaBeA64OpGprReg(otherOp, locMap, vmap, fr)
					sg := xaBeA64OpGprReg(srcOp, locMap, vmap, fr)
					if (((og < 0) && (sg < 0)) || alTruthy(xaBeA64AluImm1insnP(op1, otherOp))) {
						return nil
					} else {
						return []any{
							mn,
							xaBeA64VregLoc(xaAirVDstName(d1), locMap, vmap, fr),
							otherOp,
							og,
							srcOp,
							sg,
							alMod(xaAirVOpArg1(shOp), 64),
						}
					}
				}
			}
		}
	}
}

// Lower a fused shift + ALU/logical pair into one AArch64 shifted-register instruction.
func xaBeA64EmitFusedShiftAlu(m any, ctx any, st any) any {
	mn := nth(0, m)
	dstXloc := nth(1, m)
	otherOp := nth(2, m)
	og := nth(3, m)
	srcOp := nth(4, m)
	sg := nth(5, m)
	cnt := nth(6, m)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	dg := xaBeA64OpGprId(dstXloc)
	rd := func() any { if (dg >= 0) { return dg }; return 16 }()
	rn := func() any { if (og >= 0) { return og }; return 16 }()
	rm := func() any { if (sg >= 0) { return sg }; return 16 }()
	st1 := func() any {
		if (og < 0) {
			return xaBeA64LoadOpGpr(otherOp, 16, locMap, vmap, fr, nil, dataMap, st)
		} else if (sg < 0) {
			return xaBeA64LoadOpGpr(srcOp, 16, locMap, vmap, fr, nil, dataMap, st)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{mn, rd, rn, rm, cnt}, __th_1)
	return xaBeA64StoreGpr(dstXloc, rd, __th_2)
}

// Match 64-bit `l.mul` feeding 64-bit `l.add` or `l.sub` (as subtrahend) for single-instruction `madd`/`msub`.
func xaBeA64MatchMulAddsub(ins0 any, ins1 any, useCntM any, locMap any, vmap any, fr any) any {
	if (!(alEqual(alStr(xaAirInstOp(ins0)), "l.mul"))) {
		return nil
	} else {
		op1 := alStr(xaAirInstOp(ins1))
		isAdd := alEqual(op1, "l.add")
		isSub := ((!alTruthy(isAdd)) && alEqual(op1, "l.sub"))
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		if (!((alTruthy(isAdd) || alTruthy(isSub)) &&
			pairp(d0s) &&
			(alTail(d0s) == nil) &&
			pairp(d1s) &&
			(alTail(d1s) == nil))) {
			return nil
		} else {
			d0 := alHead(d0s)
			d1 := alHead(d1s)
			pname := xaAirVDstName(d0)
			if (!(alEqual(alStr(xaAirVDstType(d0)), "i64") &&
				alEqual(alStr(xaAirVDstType(d1)), "i64") &&
				alEqual(alGet(useCntM, pname), 1))) {
				return nil
			} else {
				a1s := xaAirInstArgs(ins1)
				x0 := nth(0, a1s)
				x1 := nth(1, a1s)
				rhsMatch := (alEq(xaAirVOpTag(x1), alSym("var")) && alEqual(xaAirVOpArg1(x1), pname))
				lhsMatch := alAnd(
					isAdd,
					func() any {
						return ((!alTruthy(rhsMatch)) &&
							alEq(xaAirVOpTag(x0), alSym("var")) &&
							alEqual(xaAirVOpArg1(x0), pname))
					},
				)
				if (!(alTruthy(rhsMatch) || alTruthy(lhsMatch))) {
					return nil
				} else {
					a0s := xaAirInstArgs(ins0)
					opA := nth(0, a0s)
					opB := nth(1, a0s)
					opC := func() any { if alTruthy(rhsMatch) { return x0 }; return x1 }()
					ag := xaBeA64OpGprReg(opA, locMap, vmap, fr)
					bg := xaBeA64OpGprReg(opB, locMap, vmap, fr)
					cg := xaBeA64OpGprReg(opC, locMap, vmap, fr)
					ng := alWrap((func() any { if (ag >= 0) { return 1 }; return 0 }() + alWrap((func() any { if (bg >= 0) { return 1 }; return 0 }() + func() any { if (cg >= 0) { return 1 }; return 0 }()))))
					if (ng < 2) {
						return nil
					} else {
						return []any{
							func() any { if alTruthy(isAdd) { return alSym("madd") }; return alSym("msub") }(),
							xaBeA64VregLoc(xaAirVDstName(d1), locMap, vmap, fr),
							opA,
							ag,
							opB,
							bg,
							opC,
							cg,
						}
					}
				}
			}
		}
	}
}

// Lower a fused `l.mul` + `l.add`/`l.sub` pair into one `madd` or `msub` instruction.
func xaBeA64EmitFusedMulAddsub(m any, ctx any, st any) any {
	mop := nth(0, m)
	dstXloc := nth(1, m)
	opA := nth(2, m)
	ag := nth(3, m)
	opB := nth(4, m)
	bg := nth(5, m)
	opC := nth(6, m)
	cg := nth(7, m)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	dg := xaBeA64OpGprId(dstXloc)
	rd := func() any { if (dg >= 0) { return dg }; return 16 }()
	ra := func() any { if (ag >= 0) { return ag }; return 16 }()
	rb := func() any { if (bg >= 0) { return bg }; return 16 }()
	rc := func() any { if (cg >= 0) { return cg }; return 16 }()
	st1 := func() any {
		if (ag < 0) {
			return xaBeA64LoadOpGpr(opA, 16, locMap, vmap, fr, nil, dataMap, st)
		} else if (bg < 0) {
			return xaBeA64LoadOpGpr(opB, 16, locMap, vmap, fr, nil, dataMap, st)
		} else if (cg < 0) {
			return xaBeA64LoadOpGpr(opC, 16, locMap, vmap, fr, nil, dataMap, st)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeA64Emit([]any{mop, rd, ra, rb, rc}, __th_1)
	return xaBeA64StoreGpr(dstXloc, rd, __th_2)
}

// Sequentially lower a block's non-fused instructions, threading RA instruction positions and applying 2-op isel fusions.
func xaBeA64LowerBlkInsts(insts any, i any, n any, bstart any, airFn any, ctx any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := xaAirVInstAt(insts, i)
		if (alWrap((i + 1)) < n) {
			ins1 := xaAirVInstAt(insts, alWrap((i + 1)))
			useCntM := alAt(ctx, 8)
			locMap := alAt(ctx, 2)
			vmap := alAt(ctx, 3)
			fr := alAt(ctx, 4)
			if alTruthy(xaBeA64FusibleLoadZextP(ins, ins1, useCntM)) {
				op0 := alStr(xaAirInstOp(ins))
				zd0 := alHead(xaAirInstDsts(ins1))
				zd0Xloc := xaBeA64VregLoc(xaAirVDstName(zd0), locMap, vmap, fr)
				dty0 := xaAirVDstType(alHead(xaAirInstDsts(ins)))
				st1 := func() any {
					if alEqual(op0, "l.loadx") {
						return xaBeA64EmitLoadxEx(zd0Xloc, xaAirInstArgs(ins), dty0, true, locMap, vmap, fr, alAt(ctx, 1), st)
					} else {
						return xaBeA64EmitLoadEx(
							zd0Xloc,
							xaAirInstArgs(ins),
							dty0,
							(alEqual(op0, "l.load.acq") || alEqual(op0, "l.load.sc")),
							true,
							locMap,
							vmap,
							fr,
							alAt(ctx, 1),
							st,
						)
					}
				}()
				return xaBeA64LowerBlkInsts(insts, alWrap((i + 2)), n, bstart, airFn, ctx, st1)
			} else {
				csM := xaBeA64MatchCmpSelect(ins, ins1, useCntM, locMap, vmap, fr)
				if (!(csM == nil)) {
					return xaBeA64LowerBlkInsts(
						insts,
						alWrap((i + 2)),
						n,
						bstart,
						airFn,
						ctx,
						xaBeA64EmitFusedCmpSelect(csM, ins, airFn, ctx, st),
					)
				} else {
					ubM := xaBeA64MatchUbfx(ins, ins1, useCntM, locMap, vmap, fr)
					if (!(ubM == nil)) {
						return xaBeA64LowerBlkInsts(
							insts,
							alWrap((i + 2)),
							n,
							bstart,
							airFn,
							ctx,
							xaBeA64EmitFusedUbfx(ubM, ctx, st),
						)
					} else {
						saM := xaBeA64MatchShiftAlu(ins, ins1, useCntM, locMap, vmap, fr)
						if (!(saM == nil)) {
							return xaBeA64LowerBlkInsts(
								insts,
								alWrap((i + 2)),
								n,
								bstart,
								airFn,
								ctx,
								xaBeA64EmitFusedShiftAlu(saM, ctx, st),
							)
						} else {
							maM := xaBeA64MatchMulAddsub(ins, ins1, useCntM, locMap, vmap, fr)
							if (!(maM == nil)) {
								return xaBeA64LowerBlkInsts(
									insts,
									alWrap((i + 2)),
									n,
									bstart,
									airFn,
									ctx,
									xaBeA64EmitFusedMulAddsub(maM, ctx, st),
								)
							} else {
								ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
								st1 := xaBeA64LowerInst(ins, ipos, airFn, ctx, st)
								return xaBeA64LowerBlkInsts(insts, alWrap((i + 1)), n, bstart, airFn, ctx, st1)
							}
						}
					}
				}
			}
		} else {
			ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
			st1 := xaBeA64LowerInst(ins, ipos, airFn, ctx, st)
			return xaBeA64LowerBlkInsts(insts, alWrap((i + 1)), n, bstart, airFn, ctx, st1)
		}
	}
}

// Emit all blocks in hot-before-cold order with sandbox loop-header fuel checks, handler entries, and branch fusion.
func xaBeA64LowerBlksLoop(ord any, airFn any, ctx any, st any) any {
	if (ord == nil) {
		return st
	} else {
		bid := alHead(ord)
		nextBid := func() any { if pairp(alTail(ord)) { return alHead(alTail(ord)) }; return nil }()
		blk := xaAirVBlkAt(xaAirFnBlocks(airFn), bid)
		blbl := alGet(alAt(ctx, 6), bid)
		ivinfo := xaAirRaResIvinfo(alAt(ctx, 5))
		bsh := alGet(xaAirRaIvinfoBlkSpans(ivinfo), bid)
		bstart := func() any { if (bsh == nil) { return 0 }; return alHead(bsh) }()
		st0 := xaBeA64Emit([]any{alSym("lbl"), blbl}, st)
		jlbl := func() any { if (alLen(ctx) > 11) { return alGet(alAt(ctx, 11), bid) }; return nil }()
		st0a := func() any { if (jlbl == nil) { return st0 }; return xaBeA64Emit([]any{alSym("lbl"), jlbl}, st0) }()
		battrs := xaAirBlkAttrs(blk)
		lhTickP := alAnd(
			xaCmodSandboxP(nth(2, st0a)),
			func() any {
				return alAnd(
					pairp(battrs),
					func() any {
						return alAnd(
							xaAirVHasAttrP(battrs, "loop-header"),
							func() any {
								return (!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard"))))
							},
						)
					},
				)
			},
		)
		st0b := func() any { if alTruthy(lhTickP) { return xaBeA64EmitSbFuel(st0a) }; return st0a }()
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		st1 := func() any { if alTruthy(handlerP) { return xaBeA64EmitHandlerEntry(blk, ctx, st0b) }; return st0b }()
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		origTerm := xaAirBlkTerm(blk)
		term := xaBeA64NormTermBjoin(origTerm, alAt(ctx, 9))
		fromBjoinP := (!(alEq(term, origTerm)))
		tbzM := xaBeA64MatchTbzBrEx(insts, ni, term, alAt(ctx, 8), airFn, alAt(ctx, 7), fromBjoinP)
		tstM := func() any { if (tbzM == nil) { return xaBeA64MatchTstBrEx(insts, ni, term, alAt(ctx, 8), ctx, airFn, fromBjoinP) }; return nil }()
		fuseP := func() any { if ((tbzM == nil) && (tstM == nil)) { return xaBeA64FusibleBrPEx(insts, ni, term, alAt(ctx, 8), airFn, alAt(ctx, 7), fromBjoinP) }; return nil }()
		emitN := func() any {
			if ((!(tbzM == nil)) || (!(tstM == nil))) {
				return alWrap((ni - 2))
			} else if alTruthy(fuseP) {
				return alWrap((ni - 1))
			} else {
				return ni
			}
		}()
		st2 := xaBeA64LowerBlkInsts(insts, 0, emitN, bstart, airFn, ctx, st1)
		st3 := func() any {
			if (!(tbzM == nil)) {
				return xaBeA64LowerTbzBr(nth(0, tbzM), nth(1, tbzM), nth(2, tbzM), bid, term, nextBid, airFn, ctx, st2)
			} else if (!(tstM == nil)) {
				return xaBeA64LowerTstBr(tstM, bid, term, nextBid, airFn, ctx, st2)
			} else if alTruthy(fuseP) {
				return xaBeA64LowerFusedBr(bid, xaAirVInstAt(insts, alWrap((ni - 1))), term, nextBid, airFn, ctx, st2)
			} else {
				return xaBeA64LowerTerm(bid, term, nextBid, airFn, ctx, st2)
			}
		}()
		return xaBeA64LowerBlksLoop(alTail(ord), airFn, ctx, st3)
	}
}

// Defer non-entry `cold` blocks after hot blocks to improve I-cache locality and keep branches short.
func xaBeA64PartitionColdOrderEx(ord any, blks any, bjoinM any, hotAcc any, coldAcc any) any {
	if (ord == nil) {
		return xaAppendFast(reverse(hotAcc), reverse(coldAcc))
	} else {
		bid := alHead(ord)
		blk := xaAirVBlkAt(blks, bid)
		coldP := alAnd(
			(!(bid == 0)),
			func() any {
				return alOr(
					alAnd(
						pairp(xaAirBlkAttrs(blk)),
						func() any {
							return xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")
						},
					),
					func() any {
						return ((!(bjoinM == nil)) && alHas(bjoinM, xaAirBlkName(blk)))
					},
				)
			},
		)
		if alTruthy(coldP) {
			return xaBeA64PartitionColdOrderEx(alTail(ord), blks, bjoinM, hotAcc, alCons(bid, coldAcc))
		} else {
			return xaBeA64PartitionColdOrderEx(alTail(ord), blks, bjoinM, alCons(bid, hotAcc), coldAcc)
		}
	}
}

// Partition RA block order with cold blocks deferred and no boolean-join cold overrides.
func xaBeA64PartitionColdOrder(ord any, blks any, hotAcc any, coldAcc any) any {
	return xaBeA64PartitionColdOrderEx(ord, blks, nil, hotAcc, coldAcc)
}

// Pre-allocate a unique local label for every block id in the function.
func xaBeA64AllocBlkLbls(i any, n any, lblMap any, cmod any) any {
	if (i >= n) {
		return alCons(lblMap, cmod)
	} else {
		lp := xaCmodLabel(".Lb_", cmod)
		return xaBeA64AllocBlkLbls(alWrap((i + 1)), n, alPut(lblMap, i, alHead(lp)), alTail(lp))
	}
}

// Check that an IR immediate operand is an exact fixnum (rejecting floats and out-of-range BigInts).
func xaBeA64ChkFxP(x any) any {
	return alAnd(
		numberp(x),
		func() any {
			return alAnd((!f64p(x)), func() any { return xaBeA64FixnumFits(x) })
		},
	)
}

// Validate that an IR register operand is an integer in 0..31.
func xaBeA64ChkReg31P(r any) any {
	return alAnd(xaBeA64ChkFxP(r), func() any { return ((r >= 0) && (r <= 31)) })
}

// Validate that an IR GPR operand is in 0..30 (rejecting SP/XZR=31 where disallowed, e.g. `cbz`/`tbz`).
func xaBeA64ChkGpr30P(r any) any {
	return alAnd(xaBeA64ChkFxP(r), func() any { return ((r >= 0) && (r <= 30)) })
}

// Validate that a condition code string is a legal ARMv8 condition mnemonic.
func xaBeA64ChkCcP(cc any) any {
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

// Validate one emitted AArch64 IR instruction's mnemonic, register ranges, immediate widths,
// scaled alignment, and ARMv8 constraints (such as `stlxr` status reg != value/base reg).
func xaBeA64ChkOneInst(ins any, idx any, errs any) any {
	if (!pairp(ins)) {
		return alCons(alCat("non-pair A64 IR instruction at #", alStr(idx)), errs)
	} else {
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			if (nth(1, ins) == nil) {
				return alCons(alCat("missing label name at #", alStr(idx)), errs)
			} else {
				return errs
			}
		case alSym("movz"), alSym("movk"), alSym("movn"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(2, ins))) &&
				(nth(2, ins) >= 0) &&
				(nth(2, ins) <= 65535) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 3)) {
				return errs
			} else {
				return alCons(alCat("invalid movw operand at #", alStr(idx)), errs)
			}
		case alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("fsqrt-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("fmov-xd"), alSym("scvtf-dx"), alSym("fcvtzs-xd"), alSym("fsqrt-s"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("fmov-xs"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("cnt-8b"), alSym("addv-8b"), alSym("ldar-x"), alSym("stlr-x"), alSym("ldar-w"), alSym("stlr-w"), alSym("ldar-h"), alSym("stlr-h"), alSym("ldar-b"), alSym("stlr-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("fcmp-d"), alSym("fcmp-s"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("tst-r"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) && alTruthy(xaBeA64ChkReg31P(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid 2-reg operand at #", alStr(idx)), errs)
			}
		case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				(!(nth(1, ins) == nth(2, ins))) &&
				(!(nth(1, ins) == nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid stlxr operand at #", alStr(idx)), errs)
			}
		case alSym("add-r"), alSym("adds-r"), alSym("sub-r"), alSym("subs-r"), alSym("add-ext"), alSym("sub-ext"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid 3-reg operand at #", alStr(idx)), errs)
			}
		case alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				(nth(4, ins) >= 0) &&
				(nth(4, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid shifted 3-reg operand at #", alStr(idx)), errs)
			}
		case alSym("msub"), alSym("madd"), alSym("fmadd-d"), alSym("fmadd-s"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(4, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid 4-reg operand at #", alStr(idx)), errs)
			}
		case alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 4095)) {
				return errs
			} else {
				return alCons(alCat("invalid imm12 operand at #", alStr(idx)), errs)
			}
		case alSym("cmp-i"), alSym("cmn-i"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(2, ins))) &&
				(nth(2, ins) >= 0) &&
				(nth(2, ins) <= 4095)) {
				return errs
			} else {
				return alCons(alCat("invalid cmp-i operand at #", alStr(idx)), errs)
			}
		case alSym("ror-i32"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 31)) {
				return errs
			} else {
				return alCons(alCat("invalid ror-i32 operand at #", alStr(idx)), errs)
			}
		case alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("and-bm0"), alSym("orr-bm0"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 63) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				(nth(4, ins) >= 0) &&
				(nth(4, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid bitfield operand at #", alStr(idx)), errs)
			}
		case alSym("tst-bm"), alSym("tst-bm0"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(2, ins))) &&
				(nth(2, ins) >= 0) &&
				(nth(2, ins) <= 63) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid tst-bm operand at #", alStr(idx)), errs)
			}
		case alSym("csel"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkCcP(nth(4, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid csel operand at #", alStr(idx)), errs)
			}
		case alSym("cset"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) && alTruthy(xaBeA64ChkCcP(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid cset operand at #", alStr(idx)), errs)
			}
		case alSym("ldur-x"), alSym("stur-x"), alSym("ldur-w"), alSym("stur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("stur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("stur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("stur-d"), alSym("ldur-s"), alSym("stur-s"), alSym("ldur-q"), alSym("stur-q"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= -256) &&
				(nth(3, ins) <= 255)) {
				return errs
			} else {
				return alCons(alCat("invalid unscaled mem simm9 operand at #", alStr(idx)), errs)
			}
		case alSym("ldr-x"), alSym("str-x"), alSym("ldr-w"), alSym("str-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("str-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("str-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("str-d"), alSym("ldr-s"), alSym("str-s"), alSym("ldr-q"), alSym("str-q"):
			sc := func() any {
				if (alEq(op, alSym("ldr-x")) ||
					alEq(op, alSym("str-x")) ||
					alEq(op, alSym("ldr-d")) ||
					alEq(op, alSym("str-d"))) {
					return 8
				} else if (alEq(op, alSym("ldr-w")) ||
					alEq(op, alSym("str-w")) ||
					alEq(op, alSym("ldrsw-x")) ||
					alEq(op, alSym("ldr-s")) ||
					alEq(op, alSym("str-s"))) {
					return 4
				} else if (alEq(op, alSym("ldr-h")) || alEq(op, alSym("str-h")) || alEq(op, alSym("ldrsh-x"))) {
					return 2
				} else if (alEq(op, alSym("ldr-q")) || alEq(op, alSym("str-q"))) {
					return 16
				} else {
					return 1
				}
			}()
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(3, ins))) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= alWrap((4095 * sc))) &&
				(alMod(nth(3, ins), sc) == 0)) {
				return errs
			} else {
				return alCons(alCat("invalid scaled mem operand at #", alStr(idx)), errs)
			}
		case alSym("ldr-rx"), alSym("str-rx"), alSym("ldr-rw"), alSym("str-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("str-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("str-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("str-rd"), alSym("ldr-rs"), alSym("str-rs"), alSym("ldr-rq"), alSym("str-rq"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				((nth(4, ins) == 0) || (nth(4, ins) == 1))) {
				return errs
			} else {
				return alCons(alCat("invalid reg-offset mem operand at #", alStr(idx)), errs)
			}
		case alSym("stp-pre"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				(nth(4, ins) >= -64) &&
				(nth(4, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid stp pair operand at #", alStr(idx)), errs)
			}
		case alSym("ldp-post"), alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				(!(alEqual(nth(1, ins), nth(2, ins)))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				(nth(4, ins) >= -64) &&
				(nth(4, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid ldp pair operand at #", alStr(idx)), errs)
			}
		case alSym("b"), alSym("bl"):
			if (nth(1, ins) == nil) {
				return alCons(alCat("missing branch target at #", alStr(idx)), errs)
			} else {
				return errs
			}
		case alSym("bcond"):
			if (alTruthy(xaBeA64ChkCcP(nth(1, ins))) && (!(nth(2, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid bcond operand at #", alStr(idx)), errs)
			}
		case alSym("cbz"), alSym("cbnz"):
			if (alTruthy(xaBeA64ChkGpr30P(nth(1, ins))) && (!(nth(2, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid cbz/cbnz operand at #", alStr(idx)), errs)
			}
		case alSym("tbz"), alSym("tbnz"):
			if (alTruthy(xaBeA64ChkGpr30P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(2, ins))) &&
				(nth(2, ins) >= 0) &&
				(nth(2, ins) <= 63) &&
				(!(nth(3, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid tbz/tbnz operand at #", alStr(idx)), errs)
			}
		case alSym("adr-lbl"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) && (!(nth(2, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid adr-lbl operand at #", alStr(idx)), errs)
			}
		case alSym("br"), alSym("blr"), alSym("msr-tpidr"), alSym("mrs-tpidr"), alSym("mrs-cntvct"), alSym("dc-cvau"), alSym("ic-ivau"), alSym("mrs-ctr-el0"):
			if alTruthy(xaBeA64ChkReg31P(nth(1, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid single-reg operand at #", alStr(idx)), errs)
			}
		case alSym("ret"), alSym("nop"), alSym("dmb-ish"), alSym("dsb-ish"), alSym("isb"), alSym("yield"), alSym("clrex"):
			return errs
		case alSym("svc"), alSym("brk"):
			if (alTruthy(xaBeA64ChkFxP(nth(1, ins))) && (nth(1, ins) >= 0) && (nth(1, ins) <= 65535)) {
				return errs
			} else {
				return alCons(alCat("invalid svc/brk imm at #", alStr(idx)), errs)
			}
		case alSym("v-add"), alSym("v-mul"), alSym("v-mla"), alSym("v-cmeq"), alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"), alSym("v-orr"):
			if (alTruthy(xaBeA64ChkVArrP(op, nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(4, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON 3-reg operand at #", alStr(idx)), errs)
			}
		case alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) && alTruthy(xaBeA64ChkReg31P(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON 2-reg operand at #", alStr(idx)), errs)
			}
		case alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-gpr"):
			if (alTruthy(xaBeA64ChkVArrP(op, nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON arrangement/register operand at #", alStr(idx)), errs)
			}
		case alSym("v-ushr"), alSym("v-usra"):
			if (alTruthy(xaBeA64ChkVArrP(op, nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkFxP(nth(4, ins))) &&
				(nth(4, ins) >= 1) &&
				(nth(4, ins) <= xaBeA64VArrEbits(nth(1, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON shift operand at #", alStr(idx)), errs)
			}
		case alSym("v-dup-elt"):
			if (alTruthy(xaBeA64ChkVArrP(op, nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(3, ins))) &&
				alTruthy(xaBeA64ChkVLaneP(xaBeA64VArrEbits(nth(1, ins)), nth(4, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON dup-element operand at #", alStr(idx)), errs)
			}
		case alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"):
			if (alTruthy(xaBeA64ChkReg31P(nth(1, ins))) &&
				alTruthy(xaBeA64ChkReg31P(nth(2, ins))) &&
				alTruthy(xaBeA64ChkVLaneP(
					func() any {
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
					}(),
					nth(3, ins),
				))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON lane-move operand at #", alStr(idx)), errs)
			}
		case alSym("v-movi0"):
			if alTruthy(xaBeA64ChkReg31P(nth(1, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid NEON movi operand at #", alStr(idx)), errs)
			}
		default:
			return alCons(alCat("unknown A64 mnemonic at #", alStr(idx), ": ", alStr(op)), errs)
		}
	}
}

// Whether `arr` is a NEON arrangement symbol the vector mnemonic `op` accepts (the encodable forms of
// xa-be-a64-inst-word: FP ops s2/s4/d2, MUL/MLA no d2, across-lanes no s2/d2, ORR b8/b16).
func xaBeA64ChkVArrP(op any, arr any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("v-fadd"), alSym("v-fmul"), alSym("v-fmla"), alSym("v-fcmeq"):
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

// Whether `idx` is a valid lane index of a 128-bit register for `ebits`-wide elements (compared directly against
// the last lane, so no product can wrap).
func xaBeA64ChkVLaneP(ebits any, idx any) any {
	return alAnd(
		xaBeA64ChkFxP(idx),
		func() any {
			return ((idx >= 0) &&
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
		},
	)
}

// Detect negative `[x29 - k]` frame accesses or `sub x29` instructions (illegal in frameless leaves).
func xaBeA64ChkNegFpP(ins any) any {
	if (!pairp(ins)) {
		return nil
	} else {
		op := alHead(ins)
		return alOr(
			alAnd(
				(alEq(op, alSym("ldur-x")) ||
					alEq(op, alSym("stur-x")) ||
					alEq(op, alSym("ldur-w")) ||
					alEq(op, alSym("stur-w")) ||
					alEq(op, alSym("ldursw-x")) ||
					alEq(op, alSym("ldur-h")) ||
					alEq(op, alSym("stur-h")) ||
					alEq(op, alSym("ldursh-x")) ||
					alEq(op, alSym("ldur-b")) ||
					alEq(op, alSym("stur-b")) ||
					alEq(op, alSym("ldursb-x")) ||
					alEq(op, alSym("ldur-d")) ||
					alEq(op, alSym("stur-d")) ||
					alEq(op, alSym("ldur-s")) ||
					alEq(op, alSym("stur-s")) ||
					alEq(op, alSym("ldur-q")) ||
					alEq(op, alSym("stur-q"))),
				func() any {
					return alAnd(
						alEqual(nth(2, ins), 29),
						func() any {
							return alAnd(xaBeA64ChkFxP(nth(3, ins)), func() any { return (nth(3, ins) < 0) })
						},
					)
				},
			),
			func() any {
				return alOr(
					alAnd(
						(alEq(op, alSym("stp-off")) ||
							alEq(op, alSym("ldp-off")) ||
							alEq(op, alSym("stp-d-off")) ||
							alEq(op, alSym("ldp-d-off")) ||
							alEq(op, alSym("stp-q-off")) ||
							alEq(op, alSym("ldp-q-off"))),
						func() any {
							return alAnd(
								alEqual(nth(3, ins), 29),
								func() any {
									return alAnd(xaBeA64ChkFxP(nth(4, ins)), func() any { return (nth(4, ins) < 0) })
								},
							)
						},
					),
					func() any {
						return ((alEq(op, alSym("sub-i")) || alEq(op, alSym("sub-i12"))) && alEqual(nth(2, ins), 29))
					},
				)
			},
		)
	}
}

// Scan an emitted AArch64 IR list for negative `x29` frame accesses to trigger 2-pass frameless retry.
func xaBeA64IrUsesNegFpP(ir any) any {
	if (ir == nil) {
		return nil
	} else if alTruthy(xaBeA64ChkNegFpP(alHead(ir))) {
		return true
	} else {
		return xaBeA64IrUsesNegFpP(alTail(ir))
	}
}

// Track constant `movz`/`movk` values loaded into `x16` so the checker can verify the `[x29 - 8]` GC slot count.
func xaBeA64ChkUpdateX16(ins any, curX16 any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	if (alEq(op, alSym("movz")) &&
		alEqual(nth(1, ins), 16) &&
		numberp(nth(2, ins)) &&
		(!(f64p(nth(2, ins)))) &&
		numberp(nth(3, ins)) &&
		(!(f64p(nth(3, ins))))) {
		return (nth(2, ins) * func() any {
			__xar_case_k := nth(3, ins)
			switch __xar_case_k {
			case 0:
				return 1
			case 1:
				return 65536
			case 2:
				return 4294967296
			default:
				return 281474976710656
			}
		}())
	} else if (alEq(op, alSym("movk")) &&
		alEqual(nth(1, ins), 16) &&
		numberp(curX16) &&
		(!f64p(curX16)) &&
		numberp(nth(2, ins)) &&
		(!(f64p(nth(2, ins)))) &&
		numberp(nth(3, ins)) &&
		(!(f64p(nth(3, ins))))) {
		return (curX16 + (nth(2, ins) * func() any {
			__xar_case_k := nth(3, ins)
			switch __xar_case_k {
			case 0:
				return 1
			case 1:
				return 65536
			case 2:
				return 4294967296
			default:
				return 281474976710656
			}
		}()))
	} else if (alEq(op, alSym("movn")) && alEqual(nth(1, ins), 16)) {
		return -1
	} else if ((alEq(op, alSym("mov-rr")) ||
			alEq(op, alSym("ldr-x")) ||
			alEq(op, alSym("ldur-x")) ||
			alEq(op, alSym("add-i")) ||
			alEq(op, alSym("sub-i")) ||
			alEq(op, alSym("add-r")) ||
			alEq(op, alSym("sub-r")) ||
			alEq(op, alSym("adr-lbl"))) &&
		alEqual(nth(1, ins), 16)) {
		return nil
	} else {
		return curX16
	}
}

// Single-pass IR scanner verifying instruction legality, `[x28+504]` stack guard, `stp`/`mov x29, sp` order,
// counted `[x29-8]` header value, negative-fp accesses, and local label definitions/references.
func xaBeA64ChkScanLoop(xs any, idx any, hasGuard any, hasStp any, hasMovfp any, x16Val any, nHdr any, usesNegFp any, definedLbls any, refLbls any, errs any) any {
	if (xs == nil) {
		return []any{hasGuard, hasStp, hasMovfp, nHdr, definedLbls, refLbls, errs, usesNegFp}
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		e1 := xaBeA64ChkOneInst(ins, idx, errs)
		hg1 := alOr(
			hasGuard,
			func() any {
				return (pairp(alTail(xs)) &&
					pairp(alTail(alTail(xs))) &&
					alEqual(ins, []any{alSym("ldr-x"), 16, 28, 504}) &&
					alEqual(alHead(alTail(xs)), []any{alSym("cmp-sp"), 31, 16}) &&
					alEqual(alHead(alTail(alTail(xs))), []any{alSym("bcond"), "ls", "rt_sb_stack_err"}))
			},
		)
		hstp := alOr(hasStp, func() any { return alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) })
		hmfp := alOr(
			hasMovfp,
			func() any {
				return alAnd(hasStp, func() any { return alEqual(ins, []any{alSym("mov-rr"), 29, 31}) })
			},
		)
		unfp := alOr(usesNegFp, func() any { return xaBeA64ChkNegFpP(ins) })
		nx16 := xaBeA64ChkUpdateX16(ins, x16Val)
		n1 := func() any {
			if (!(nHdr == nil)) {
				return nHdr
			} else if alEqual(ins, []any{alSym("stur-x"), 31, 29, -8}) {
				return 0
			} else if (alEqual(ins, []any{alSym("stur-x"), 16, 29, -8}) && numberp(x16Val)) {
				return x16Val
			} else if (alEq(op, alSym("stp-off")) &&
				alEqual(nth(3, ins), 29) &&
				alEqual(nth(4, ins), -2) &&
				alEqual(nth(2, ins), 31)) {
				return 0
			} else if (alEq(op, alSym("stp-off")) &&
				alEqual(nth(3, ins), 29) &&
				alEqual(nth(4, ins), -2) &&
				alEqual(nth(2, ins), 16) &&
				numberp(x16Val)) {
				return x16Val
			} else {
				return nil
			}
		}()
		dl1 := func() any { if alEq(op, alSym("lbl")) { return alPut(definedLbls, nth(1, ins), true) }; return definedLbls }()
		rl1 := func() any {
			if (alEq(op, alSym("b")) || alEq(op, alSym("bl"))) {
				return alCons(nth(1, ins), refLbls)
			} else if (alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) {
				return alCons(nth(2, ins), refLbls)
			} else if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) {
				return alCons(nth(3, ins), refLbls)
			} else {
				return refLbls
			}
		}()
		return xaBeA64ChkScanLoop(alTail(xs), alWrap((idx + 1)), hg1, hstp, hmfp, nx16, n1, unfp, dl1, rl1, e1)
	}
}

// Verify that every numeric or `.La_*` local branch target referenced in the IR is defined.
func xaBeA64ChkLocalRefs(refs any, definedLbls any, errs any) any {
	if (refs == nil) {
		return errs
	} else {
		lbl := alHead(refs)
		if ((numberp(lbl) || (stringp(lbl) && (alLen(lbl) >= 4) && alEqual(alSub(lbl, 0, 4), ".La_"))) &&
			(!(alHas(definedLbls, lbl)))) {
			return xaBeA64ChkLocalRefs(
				alTail(refs),
				definedLbls,
				alCons(alCat("undefined local A64 label: ", alStr(lbl)), errs),
			)
		} else {
			return xaBeA64ChkLocalRefs(alTail(refs), definedLbls, errs)
		}
	}
}

// Run post-emission structural verification on a compiled AArch64 IR function.
func xaBeA64CheckIrOpts(a64IrList any, countedP any, nGcSlots any, noguardP any) any {
	if ((a64IrList == nil) ||
		(!pairp(alHead(a64IrList))) ||
		(!(alEq(alHead(alHead(a64IrList)), alSym("lbl"))))) {
		return alCons(nil, []any{"a64-ir-list must start with (lbl fn-lbl)"})
	} else {
		sr := xaBeA64ChkScanLoop(a64IrList, 0, nil, nil, nil, nil, nil, nil, map[any]any{}, nil, nil)
		hasGuard := nth(0, sr)
		hasStp := nth(1, sr)
		hasMovfp := nth(2, sr)
		nHdr := nth(3, sr)
		defLbls := nth(4, sr)
		refLbls := nth(5, sr)
		e0 := nth(6, sr)
		usesNegFp := nth(7, sr)
		e1 := func() any { if (alTruthy(noguardP) || alTruthy(hasGuard)) { return e0 }; return alCons("missing entry stack guard ([x28 + 504])", e0) }()
		e1b := func() any { if (alTruthy(usesNegFp) && (!(alTruthy(hasStp) && alTruthy(hasMovfp)))) { return alCons("frameless function accesses negative [x29 - k] frame offset", e1) }; return e1 }()
		e2 := func() any {
			if alTruthy(countedP) {
				if (!(alTruthy(hasStp) && alTruthy(hasMovfp))) {
					return alCons("counted frame missing stp x29,x30,[sp,#-16]!; mov x29,sp", e1b)
				} else if ((nHdr == nil) || (nHdr < nGcSlots)) {
					return alCons("counted frame [x29-8] header missing or smaller than n-gc-slots", e1b)
				} else {
					return e1b
				}
			} else {
				return e1b
			}
		}()
		e3 := xaBeA64ChkLocalRefs(refLbls, defLbls, e2)
		finalErrs := reverse(e3)
		return alCons((finalErrs == nil), finalErrs)
	}
}

// Run post-emission AArch64 IR verification with stack-guard checking enabled.
func xaBeA64CheckIr(a64IrList any, countedP any, nGcSlots any) any {
	return xaBeA64CheckIrOpts(a64IrList, countedP, nGcSlots, nil)
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list.
func xaBeA64BlkHasFpGetP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		op := xaAirInstOp(xaAirVInstAt(insts, i))
		return (alEq(op, alSym("l.fp.get")) || alEqual(op, "l.fp.get"))
	}()) {
		return true
	} else {
		return xaBeA64BlkHasFpGetP(insts, alWrap((i + 1)), n)
	}
}

// Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
func xaBeA64FnHasJtblOrFpP(blks any, i any, n any, hasSw any, hasFp any) any {
	if (i >= n) {
		return alCons(hasSw, hasFp)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		sw1 := alOr(hasSw, func() any { return ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) })
		insts := xaAirBlkInsts(blk)
		fp1 := alOr(hasFp, func() any { return xaBeA64BlkHasFpGetP(insts, 0, xaAirVNinsts(insts)) })
		return xaBeA64FnHasJtblOrFpP(blks, alWrap((i + 1)), n, sw1, fp1)
	}
}

// Check whether an AArch64 IR instruction accesses frame-pointer (`x29`) offsets below `limit` (or computes dynamic `x29` offsets).
func xaBeA64InsFpBelowP(ins any, limit any) any {
	if (!pairp(ins)) {
		return nil
	} else {
		op := alHead(ins)
		if (alEq(op, alSym("ldur-x")) ||
			alEq(op, alSym("stur-x")) ||
			alEq(op, alSym("ldur-w")) ||
			alEq(op, alSym("stur-w")) ||
			alEq(op, alSym("ldursw-x")) ||
			alEq(op, alSym("ldur-h")) ||
			alEq(op, alSym("stur-h")) ||
			alEq(op, alSym("ldursh-x")) ||
			alEq(op, alSym("ldur-b")) ||
			alEq(op, alSym("stur-b")) ||
			alEq(op, alSym("ldursb-x")) ||
			alEq(op, alSym("ldur-d")) ||
			alEq(op, alSym("stur-d")) ||
			alEq(op, alSym("ldur-s")) ||
			alEq(op, alSym("stur-s")) ||
			alEq(op, alSym("ldur-q")) ||
			alEq(op, alSym("stur-q"))) {
			return alAnd(
				alEqual(nth(2, ins), 29),
				func() any {
					return alAnd(xaBeA64ChkFxP(nth(3, ins)), func() any { return (nth(3, ins) < limit) })
				},
			)
		} else if (alEq(op, alSym("stp-off")) ||
			alEq(op, alSym("ldp-off")) ||
			alEq(op, alSym("stp-d-off")) ||
			alEq(op, alSym("ldp-d-off"))) {
			return alAnd(
				alEqual(nth(3, ins), 29),
				func() any {
					return alAnd(xaBeA64ChkFxP(nth(4, ins)), func() any { return (alWrap((nth(4, ins) * 8)) < limit) })
				},
			)
		} else if (alEq(op, alSym("stp-q-off")) || alEq(op, alSym("ldp-q-off"))) {
			return alAnd(
				alEqual(nth(3, ins), 29),
				func() any {
					return alAnd(xaBeA64ChkFxP(nth(4, ins)), func() any { return (alWrap((nth(4, ins) * 16)) < limit) })
				},
			)
		} else if alEq(op, alSym("sub-i")) {
			return alAnd(
				alEqual(nth(2, ins), 29),
				func() any {
					return alAnd(xaBeA64ChkFxP(nth(3, ins)), func() any { return (alWrap((0 - nth(3, ins))) < limit) })
				},
			)
		} else if (alEq(op, alSym("sub-i12")) || alEq(op, alSym("sub-r")) || alEq(op, alSym("add-r"))) {
			return alEqual(nth(2, ins), 29)
		} else {
			return nil
		}
	}
}

// Return true if any instruction in an AArch64 IR list accesses frame-pointer (`x29`) offsets below `limit`.
func xaBeA64IrUsesFpBelowP(ir any, limit any) any {
	if (ir == nil) {
		return nil
	} else if alTruthy(xaBeA64InsFpBelowP(alHead(ir), limit)) {
		return true
	} else {
		return xaBeA64IrUsesFpBelowP(alTail(ir), limit)
	}
}

// Rewrite (or drop when 0) the prologue `sub sp, sp, old-tot` instruction before the first body block label.
func xaBeA64PatchPrologueSubSp(xs any, oldTot any, newTot any, seenFp any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(seenFp) &&
			alEq(op, alSym("sub-i")) &&
			alEqual(nth(1, ins), 31) &&
			alEqual(nth(2, ins), 31) &&
			alEqual(nth(3, ins), oldTot)) {
			if (newTot > 0) {
				return xaRevPrepend(acc, alCons([]any{alSym("sub-i"), 31, 31, newTot}, alTail(xs)))
			} else {
				return xaRevPrepend(acc, alTail(xs))
			}
		} else if (alTruthy(seenFp) && alEq(op, alSym("lbl"))) {
			return xaRevPrepend(acc, xs)
		} else {
			return xaBeA64PatchPrologueSubSp(
				alTail(xs),
				oldTot,
				newTot,
				alOr(
					seenFp,
					func() any {
						return (alEq(op, alSym("mov-rr")) && alEqual(nth(1, ins), 29) && alEqual(nth(2, ins), 31))
					},
				),
				alCons(ins, acc),
			)
		}
	}
}

// Shrink a framed function's prologue `sub sp` when scratch slots below `pos-after-prof` were never referenced.
func xaBeA64TrimFrame(irList any, fr any) any {
	posProf := xaBeA64FrPosAfterProf(fr)
	oldTot := xaBeA64FrTotBelow(fr)
	if (alTruthy(xaBeA64FrFramelessP(fr)) ||
		(xaBeA64FrAllocaBase(fr) < 0) ||
		(posProf == nil) ||
		(oldTot > 4095)) {
		return irList
	} else {
		newTot := xaBeA64AlignUp(posProf, 16)
		if ((newTot >= 16) &&
			(newTot < oldTot) &&
			(!(alTruthy(xaBeA64IrUsesFpBelowP(irList, alWrap((0 - posProf))))))) {
			return xaBeA64PatchPrologueSubSp(irList, oldTot, newTot, nil, nil)
		} else {
			return irList
		}
	}
}

// Allocate one direct string alias label (`xjtb_*`) for an edge-copy-free jump-table target block.
func xaBeA64JtblRegBref(bref0 any, airFn any, ctx0 any, jmap any, cmod any) any {
	bjoinM := alAt(ctx0, 9)
	bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeA64ResolveBref(bref0, bjoinM, 6) }()
	dstBid := alGet(alAt(ctx0, 7), xaAirVOpArg1(bref))
	if ((dstBid == nil) ||
		alHas(jmap, dstBid) ||
		alTruthy(xaBeA64EdgeHasConstP(xaAirVOpArg2(bref))) ||
		pairp(xaBeA64BrefEdgeMovs(bref, airFn, ctx0))) {
		return alCons(jmap, cmod)
	} else {
		lp := xaCmodNextId(cmod)
		cm1 := alTail(lp)
		lbl := xaObjSym("xjtb_", alHead(lp), cm1)
		return alCons(alPut(jmap, dstBid, lbl), cm1)
	}
}

// Register direct jump-table block labels for all arms of one dense switch.
func xaBeA64JtblRegArms(arms any, airFn any, ctx0 any, jmap any, cmod any) any {
	if (arms == nil) {
		return alCons(jmap, cmod)
	} else {
		r := xaBeA64JtblRegBref(xaAirVOpArg2(alHead(arms)), airFn, ctx0, jmap, cmod)
		return xaBeA64JtblRegArms(alTail(arms), airFn, ctx0, alHead(r), alTail(r))
	}
}

// Scan a function's blocks once to assign direct string labels to edge-copy-free jump-table target blocks.
func xaBeA64CollectJtblBlks(blks any, i any, n any, airFn any, ctx0 any, jmap any, cmod any) any {
	if (i >= n) {
		return alCons(jmap, cmod)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) {
			jinfo := xaBeA64SwitchJtblInfo(xaAirTermArgs(tm), xaAirFnValtbl(airFn))
			if (jinfo == nil) {
				return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, jmap, cmod)
			} else {
				r1 := xaBeA64JtblRegBref(nth(5, jinfo), airFn, ctx0, jmap, cmod)
				r2 := xaBeA64JtblRegArms(nth(4, jinfo), airFn, ctx0, alHead(r1), alTail(r1))
				return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, alHead(r2), alTail(r2))
			}
		} else {
			return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, jmap, cmod)
		}
	}
}

func xaBeA64EmitFnBodyEx(airLFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, fnLblMap any, dataMap any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, cmod1 any) any {
	fname := xaAirFnName(airLFn)
	fnLbl := xaBeA64FnLbl(fname, fnLblMap)
	fattrs := xaAirFnAttrs(airLFn)
	noguardP := xaAirVHasAttrP(fattrs, "noguard")
	entryAliases := xaBeA64FnEntryAliases(fattrs, nil)
	splanM := xaBeA64SavePlanMap(xaAirRaResSavePlan(raRes), map[any]any{})
	ctx0 := []any{fnLblMap, dataMap, locMap, vmap, fr, raRes, blkLblMap, bmap, useCntM, bjoinM, splanM}
	blks := xaAirFnBlocks(airLFn)
	jres := xaBeA64CollectJtblBlks(blks, 0, xaAirVNblks(blks), airLFn, ctx0, map[any]any{}, cmod1)
	ctx := []any{
		fnLblMap,
		dataMap,
		locMap,
		vmap,
		fr,
		raRes,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		splanM,
		alHead(jres),
	}
	st0 := []any{nil, nil, alTail(jres)}
	st1 := xaBeA64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0)
	st2 := xaBeA64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1)
	st3 := xaBeA64LowerBlksLoop(emitOrd, airLFn, ctx, st2)
	irList := xaAppendFast(reverse(nth(0, st3)), reverse(nth(1, st3)))
	return alCons(irList, nth(2, st3))
}

// Emit an AArch64 function body via `xa-be-a64-emit-fn-body-ex` with boolean-join jump threading disabled.
func xaBeA64EmitFnBody(airLFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, fnLblMap any, dataMap any, blkLblMap any, bmap any, useCntM any, emitOrd any, cmod1 any) any {
	return xaBeA64EmitFnBodyEx(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		target,
		cloSelfVids,
		fnLblMap,
		dataMap,
		blkLblMap,
		bmap,
		useCntM,
		nil,
		emitOrd,
		cmod1,
	)
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
// full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
func xaBeA64CompileFnWithTgt(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	mirRes := xaBeA64BuildMir(airLFn, target)
	mfn := nth(0, mirRes)
	vmap := nth(1, mirRes)
	bmap := nth(3, mirRes)
	cloSelfVids := nth(4, mirRes)
	raRes := func() any { if alTruthy(fastRaP) { return xaAirRaAllocateFastOpts(mfn, target, checkP) }; return xaAirRaAllocateOpts(mfn, target, checkP) }()
	raChk := func() any { if alTruthy(checkP) { return xaAirRaCheckResult(mfn, target, raRes) }; return []any{true, nil} }()
	if (nth(0, raChk) == nil) {
		return xaAirErr(alCat("Post-RA check failed in ", alCat(xaAirFnName(airLFn), alCat(": ", xaBeA64JoinErrs(nth(1, raChk))))))
	} else {
		fname := xaAirFnName(airLFn)
		noguardP := xaAirVHasAttrP(xaAirFnAttrs(airLFn), "noguard")
		blks := xaAirFnBlocks(airLFn)
		nblks := xaAirVNblks(blks)
		blRes := xaBeA64AllocBlkLbls(0, nblks, map[any]any{}, cmod)
		blkLblMap := alHead(blRes)
		cmod1 := alTail(blRes)
		locMap := xaAirRaResLocMap(raRes)
		useCntM := xaBeA64CountFnUsesBlks(blks, 0, nblks, map[any]any{})
		bjoinM := xaBeA64BuildBoolJoins(blks, 0, nblks, useCntM, map[any]any{})
		emitOrd0 := xaBeA64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, nil, nil)
		emitOrd := alHead(xaAirOptLoopLayout(emitOrd0, blks, bmap, nil, nil))
		fr0 := xaBeA64BuildFrameOpts(airLFn, mfn, raRes, nth(2, mirRes), nil)
		em0 := xaBeA64EmitFnBodyEx(
			airLFn,
			raRes,
			locMap,
			vmap,
			fr0,
			target,
			cloSelfVids,
			fnLblMap,
			dataMap,
			blkLblMap,
			bmap,
			useCntM,
			bjoinM,
			emitOrd,
			cmod1,
		)
		needRetry := alAnd(xaBeA64FrFramelessP(fr0), func() any { return xaBeA64IrUsesNegFpP(alHead(em0)) })
		fr := func() any { if alTruthy(needRetry) { return xaBeA64BuildFrameOpts(airLFn, mfn, raRes, nth(2, mirRes), true) }; return fr0 }()
		em := func() any {
			if alTruthy(needRetry) {
				return xaBeA64EmitFnBodyEx(
					airLFn,
					raRes,
					locMap,
					vmap,
					fr,
					target,
					cloSelfVids,
					fnLblMap,
					dataMap,
					blkLblMap,
					bmap,
					useCntM,
					bjoinM,
					emitOrd,
					cmod1,
				)
			} else {
				return em0
			}
		}()
		sf := xaBeA64FnHasJtblOrFpP(blks, 0, nblks, nil, nil)
		safeSlotMin := func() any {
			if alTruthy(alTail(sf)) {
				return 0
			} else if (xaBeA64FrAllocaBase(fr) < 0) {
				return xaBeA64FrTmp3(fr)
			} else {
				return -1000000000
			}
		}()
		irPeep := xaBeA64PeepholeEx(alHead(em), safeSlotMin, alHead(sf))
		irList := xaBeA64TrimFrame(irPeep, fr)
		newCmod := alTail(em)
		nVregs := alLen(xaAirRaMfnVregs(mfn))
		nGcSlots := xaBeA64FrNTot(fr)
		totBytes := xaBeA64FrTotBelow(fr)
		chk := func() any { if alTruthy(checkP) { return xaBeA64CheckIrOpts(irList, xaBeA64FrCountedP(fr), nGcSlots, noguardP) }; return alCons(true, nil) }()
		if (alHead(chk) == nil) {
			return xaAirErr(alCat("Post-emission A64 IR check failed in ", alCat(fname, alCat(": ", xaBeA64JoinErrs(alTail(chk))))))
		} else {
			return xaAirOk([]any{irList, newCmod, []any{nVregs, nGcSlots, totBytes, xaAirRaResMode(raRes)}})
		}
	}
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target.
func xaBeA64CompileFnOpts(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	return xaBeA64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetA64())
}

// Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
func xaBeA64CompileFn(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any) any {
	return xaBeA64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true)
}

// Build a lookup map from AIR module `(data name kind payload)` declarations.
func xaBeA64BuildDataMapLoop(entries any, dm any) any {
	if (entries == nil) {
		return dm
	} else {
		d := alHead(entries)
		return xaBeA64BuildDataMapLoop(
			alTail(entries),
			alPut(dm, alStr(nth(0, d)), []any{alStr(nth(1, d)), nth(2, d)}),
		)
	}
}

// Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`.
func xaBeA64CompileModLoopWithTgt(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, acc any) any {
	if (funcs == nil) {
		return xaAirOk([]any{reverse(acc), cmod})
	} else {
		res := xaBeA64CompileFnWithTgt(alHead(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			cmod1 := nth(1, payload)
			return xaBeA64CompileModLoopWithTgt(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				target,
				alCons(fnIr, acc),
			)
		}
	}
}

// Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once.
func xaBeA64CompileModLoopOpts(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, acc any) any {
	return xaBeA64CompileModLoopWithTgt(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		xaAirRaTargetA64(),
		acc,
	)
}

// Compile a module's functions sequentially with post-RA and post-emission checks enabled.
func xaBeA64CompileModLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc)
}

// Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
func xaBeA64CmodChunkInit(mod any, baseId any) any {
	v := alTail(alTail(alTail(mod)))
	nv := alPut(alPut(alPut(alPut(alPut(alPut(v, 5, nil), 7, nil), 9, nil), 11, nil), 12, nil), 13, nil)
	return alCons(nil, alCons(nil, alCons(baseId, nv)))
}

// Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
func xaBeA64CmodMergeFinal(mod any, newId any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	v := alTail(alTail(alTail(mod)))
	v1 := alPut(alPut(alPut(alPut(v, 6, syms), 7, symord), 8, strs), 9, strord)
	v2 := alPut(alPut(alPut(alPut(v1, 10, bigs), 11, bigord), 12, quos), 13, data)
	return alCons(nil, alCons(nil, alCons(newId, alPut(v2, 5, nil))))
}

// Split the first `k` items off a work list to partition functions across parallel compiler workers.
func xaBeA64ParTakeDrop(xs any, k any, acc any) any {
	if ((k <= 0) || (xs == nil)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaBeA64ParTakeDrop(alTail(xs), (k - 1), alCons(alHead(xs), acc))
	}
}

// Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
func xaBeA64ParMergeIntern(ord any, tbl any) any {
	if (ord == nil) {
		return tbl
	} else {
		it := alHead(ord)
		t0 := func() any { if (tbl == nil) { return map[any]any{} }; return tbl }()
		if (!(alHas(t0, alTail(it)))) {
			return xaBeA64ParMergeIntern(alTail(ord), alPut(t0, alTail(it), alHead(it)))
		} else {
			return xaBeA64ParMergeIntern(alTail(ord), t0)
		}
	}
}

// Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
func xaBeA64ParSplitTasks(funcs any, k any, nworkers any, q any, r any, id0 any, idStep any, cmod any, fnLblMap any, dataMap any, fastRaP any, checkP any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaBeA64ParTakeDrop(funcs, ck, nil)
		task := []any{(id0 + ((k + 1) * idStep)), alHead(pr), cmod, fnLblMap, dataMap, fastRaP, checkP}
		return xaBeA64ParSplitTasks(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			alCons(task, acc),
		)
	}
}

// Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
func xaBeA64ParCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	checkP := nth(6, task)
	m0 := xaBeA64CmodChunkInit(cmod, baseId)
	return xaBeA64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, checkP, nil)
}

// Merge parallel worker IR lists and intern tables back into deterministic order.
func xaBeA64ParMergeRes(resVec any, idx any, nchunks any, cmod any, newId any, irsRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(irsRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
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
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergeRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				cmod,
				newId,
				xaRevPrepend(cirs, irsRev),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Compile an AIR-L function list using 8 parallel `pmap-vec` workers when `nfuncs >= 32`, else sequentially.
func xaBeA64CompileModPar(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	nfuncs := xaListLen(funcs)
	if (nfuncs < 32) {
		return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, nil)
	} else {
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmod)
		idStep := 10000000
		tasks := xaBeA64ParSplitTasks(
			funcs,
			0,
			nworkers,
			q,
			r,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			nil,
		)
		resVec := pmapVec(xaBeA64ParCompileChunk, tasks)
		newId := (id0 + ((nworkers + 1) * idStep))
		return xaBeA64ParMergeRes(
			resVec,
			0,
			nworkers,
			cmod,
			newId,
			nil,
			xaCmodXcmsyms(cmod),
			xaCmodXcmsymord(cmod),
			xaCmodXcmstrs(cmod),
			xaCmodXcmstrord(cmod),
			xaCmodXcmbigs(cmod),
			xaCmodXcmbigord(cmod),
			xaCmodXcmquos(cmod),
			xaCmodXcmdata(cmod),
		)
	}
}

// Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
func xaBeA64CompileFnsPackedLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, sst any) any {
	if (funcs == nil) {
		return xaAirOk([]any{xaBeA64StreamFinishChunk(sst), cmod})
	} else {
		res := xaBeA64CompileFnWithTgt(alHead(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			cmod1 := nth(1, payload)
			sst1 := xaBeA64StreamAddFnIr(fnIr, 0, sst)
			return xaBeA64CompileFnsPackedLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				target,
				sst1,
			)
		}
	}
}

// Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
func xaBeA64ParCompilePackedChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	checkP := nth(6, task)
	m0 := xaBeA64CmodChunkInit(cmod, baseId)
	return xaBeA64CompileFnsPackedLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		fastRaP,
		checkP,
		xaAirRaTargetA64(),
		xaBeA64StreamNew(0, nil),
	)
}

// Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
func xaBeA64ParMergePackedRes(resVec any, idx any, nchunks any, cmod any, newId any, chunksRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(chunksRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			ch := nth(0, pl)
			cm := nth(1, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergePackedRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				cmod,
				newId,
				alCons(ch, chunksRev),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
func xaBeA64CompileModPackedPar(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	nfuncs := xaListLen(funcs)
	if (nfuncs < 32) {
		r := xaBeA64CompileFnsPackedLoop(
			funcs,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			xaAirRaTargetA64(),
			xaBeA64StreamNew(0, nil),
		)
		if alTruthy(xaAirErrP(r)) {
			return r
		} else {
			return xaAirOk([]any{[]any{nth(0, alTail(r))}, nth(1, alTail(r))})
		}
	} else {
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmod)
		idStep := 10000000
		tasks := xaBeA64ParSplitTasks(
			funcs,
			0,
			nworkers,
			q,
			r,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			nil,
		)
		resVec := pmapVec(xaBeA64ParCompilePackedChunk, tasks)
		newId := (id0 + ((nworkers + 1) * idStep))
		return xaBeA64ParMergePackedRes(
			resVec,
			0,
			nworkers,
			cmod,
			newId,
			nil,
			xaCmodXcmsyms(cmod),
			xaCmodXcmsymord(cmod),
			xaCmodXcmstrs(cmod),
			xaCmodXcmstrord(cmod),
			xaCmodXcmbigs(cmod),
			xaCmodXcmbigord(cmod),
			xaCmodXcmquos(cmod),
			xaCmodXcmdata(cmod),
		)
	}
}

// Partition top-level AST definitions into 8 parallel tasks with disjoint label-id and data-id ranges
// for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` rides along for `--profile`).
func xaBeA64SplitFusedChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, cmodp any, fnSigs any, fnLblMap0 any, topFn any, prof any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaBeA64ParTakeDrop(items, ck, nil)
		task := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			alHead(pr),
			cmodp,
			fnSigs,
			fnLblMap0,
			topFn,
			prof,
		}
		return xaBeA64SplitFusedChunksLoop(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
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

// Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
func xaBeA64DedupRefsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else {
		x := alHead(xs)
		if (stringp(x) && (!(alHas(seen, x)))) {
			return xaBeA64DedupRefsLoop(alTail(xs), alPut(seen, x, true), alCons(x, acc))
		} else {
			return xaBeA64DedupRefsLoop(alTail(xs), seen, acc)
		}
	}
}

// Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
// scanning, AArch64 codegen, and streaming assembly in one fused pass without retaining lowered AIR-L functions.
func xaBeA64ParFusedChunkLoop(hfuncs any, dataKinds any, funs any, topFn any, prof any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, target any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		afn1 := xaAirOptHFn(alHead(hfuncs))
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		afn4 := func() any { if (prof == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, funs, topFn) }()
		blks := xaAirFnBlocks(afn4)
		nb := xaAirVNblks(blks)
		fnRefs := func() any { if alTruthy(jitP) { return nil }; return xaAirRtShakeScanBlks(blks, 0, nb, nil) }()
		br := func() any { if alTruthy(jitP) { return alCons(bcloSeen, bcloAcc) }; return xaAirRtCollectBlksBclos(blks, 0, nb, bcloTbl, bcloSeen, bcloAcc) }()
		nbSeen := alHead(br)
		nbAcc := alTail(br)
		jit1 := alOr(
			jitP,
			func() any {
				return alOr(
					xaAirRtJitFnNameP(xaAirFnName(afn4)),
					func() any {
						return alOr(
							xaAirRtAnyJitRefP(fnRefs),
							func() any {
								return alAnd((!(alEq(nbAcc, bcloAcc))), func() any { return xaAirRtAnyJitRefP(nbAcc) })
							},
						)
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaBeA64DedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		res := xaBeA64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, nil, nil, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			newMod := nth(1, payload)
			nsst := xaBeA64StreamAddFnIr(fnIr, 0, sst)
			return xaBeA64ParFusedChunkLoop(
				alTail(hfuncs),
				dataKinds,
				funs,
				topFn,
				prof,
				fnLblMap,
				dataMap,
				bcloTbl,
				xaBeA64CmodResetCode(newMod),
				nsst,
				target,
				jit1,
				nbSeen,
				nbAcc,
				alHead(rr),
				alTail(rr),
			)
		}
	}
}

// Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
// and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
func xaBeA64ParFusedChunk(task any) any {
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
	st0a := xaAirLStSetOpts(st0, true, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataMap := xaAirBuildDataMapLoop(chunkData, map[any]any{})
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		objpfx := alCat("_c", alCat(alStr(k), "_"))
		fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs, fnLblMap0, objpfx, 0)
		m0a := xaBeA64CmodChunkInit(cmodp, baseId)
		m0 := xaBeA64CmodSetData(
			m0a,
			xaAirEmitLamClosLoop(hfuncs, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)),
		)
		bcloTbl := xaAirRtBcloTable()
		target := xaAirRaTargetA64()
		res := xaBeA64ParFusedChunkLoop(
			hfuncs,
			dataKinds,
			xaCmodXcmfuns(m0),
			topFn,
			prof,
			fnLblMap,
			dataMap,
			bcloTbl,
			m0,
			xaBeA64StreamNew(0, nil),
			target,
			nil,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
		)
		mf := nth(0, res)
		csst := nth(1, res)
		jit0 := nth(2, res)
		bseen0 := nth(3, res)
		bacc0 := nth(4, res)
		rtRefs := nth(5, res)
		chunk := xaBeA64StreamFinishChunk(csst)
		b1 := func() any { if alTruthy(jit0) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0) }()
		b2 := func() any { if alTruthy(jit0) { return b1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, alHead(b1), alTail(b1)) }()
		b3 := func() any { if alTruthy(jit0) { return b2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, alHead(b2), alTail(b2)) }()
		bcloRefs := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
		usesJitP := alOr(jit0, func() any { return xaAirRtAnyJitRefP(bcloRefs) })
		uRefs := func() any { if alTruthy(usesJitP) { return nil }; return rtRefs }()
		return xaAirOk([]any{chunk, mf, uRefs, bcloRefs, usesJitP})
	}
}

// Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
func xaBeA64ParMergeFusedRes(resVec any, idx any, nchunks any, cmod any, newId any, chunksRev any, urefsRev any, bcloRefs any, usesJitP any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(chunksRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
				reverse(urefsRev),
				bcloRefs,
				usesJitP,
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			ch := nth(0, pl)
			cm := nth(1, pl)
			curefs := nth(2, pl)
			cbclos := nth(3, pl)
			cjit := nth(4, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergeFusedRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				cmod,
				newId,
				alCons(ch, chunksRev),
				xaRevPrepend(curefs, urefsRev),
				xaBeA64MergeBclos(bcloRefs, cbclos),
				alOr(usesJitP, func() any { return cjit }),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
func xaBeA64CompileModParOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeA64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeA64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeA64CompileModPar(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP)
	}
}

// Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
func xaBeA64CompileModFullOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeA64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeA64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeA64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, nil)
	}
}

// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
func xaBeA64CompileModOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any) any {
	return xaBeA64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true)
}

// Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
func xaBeA64CompileMod(airLMod any, fnLblMap any, cmod any, fastRaP any) any {
	return xaBeA64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, nil)
}

// Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
func xaBeA64CmodSetData(mod any, dacc any) any {
	v := alTail(alTail(alTail(mod)))
	return xaCmodWithV(mod, alPut(v, 13, dacc))
}

// Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
func xaBeA64CmodResetCode(mod any) any {
	return alCons(nil, alCons(nil, alTail(alTail(mod))))
}

// Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
func xaBeA64X86dataToA64Loop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		f := alHead(xs)
		op := func() any { if pairp(f) { return alHead(f) }; return nil }()
		nf := func() any {
			if numberp(op) {
				__xar_case_k := op
				switch __xar_case_k {
				case 0:
					return []any{alSym("lbl"), nth(1, f)}
				case 46:
					return []any{alSym("u64"), nth(1, f)}
				case 47:
					return []any{alSym("addr"), nth(1, f)}
				case 48:
					return []any{alSym("bytes"), nth(1, f)}
				case 49:
					return []any{alSym("zeros"), nth(1, f)}
				case 50:
					return []any{alSym("align8")}
				case 51:
					return []any{alSym("align16")}
				default:
					panic(alCat("Unsupported x86 data opcode for A64: ", alStr(op)))
				}
			} else {
				return f
			}
		}()
		return xaBeA64X86dataToA64Loop(alTail(xs), alCons(nf, acc))
	}
}

// Concatenate a list of IR instruction lists in reverse accumulator order.
func xaBeA64FlattenIrs(irs any, acc any) any {
	if (irs == nil) {
		return acc
	} else {
		return xaBeA64FlattenIrs(alTail(irs), xaRevPrepend(alHead(irs), acc))
	}
}

// Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
func xaBeA64RtStrData(lbl any, s any) any {
	n := alLen(s)
	aligned := xaBeA64AlignUp((17 + n), 8)
	hdr := (16 + (aligned * 256))
	pad := (aligned - (16 + n))
	return []any{
		[]any{alSym("lbl"), lbl},
		[]any{alSym("u64"), hdr},
		[]any{alSym("u64"), n},
		[]any{alSym("bytes"), s},
		[]any{alSym("zeros"), pad},
	}
}

// Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
func xaBeA64RtCstrData(lbl any, s any) any {
	n := alLen(s)
	pad := alWrap((xaBeA64AlignUp((n + 1), 8) - n))
	return []any{[]any{alSym("lbl"), lbl}, []any{alSym("bytes"), s}, []any{alSym("zeros"), pad}}
}

// Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
func xaBeA64RtBcloDataLoop(refs any, bcloTbl any, seen any, acc any) any {
	if (refs == nil) {
		return reverse(acc)
	} else {
		clbl := alHead(refs)
		if alHas(seen, clbl) {
			return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, seen, acc)
		} else {
			info := alGet(bcloTbl, clbl)
			if (info == nil) {
				return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, alPut(seen, clbl, true), acc)
			} else {
				flbl := nth(0, info)
				arity := nth(1, info)
				acc1 := func() any {
					__th_1 := acc
					__th_2 := alCons([]any{alSym("align8")}, __th_1)
					__th_3 := alCons([]any{alSym("lbl"), clbl}, __th_2)
					__th_4 := alCons([]any{alSym("u64"), 10272}, __th_3)
					__th_5 := alCons([]any{alSym("addr"), flbl}, __th_4)
					__th_6 := alCons([]any{alSym("u64"), arity}, __th_5)
					__th_7 := alCons([]any{alSym("u64"), 0}, __th_6)
					return alCons([]any{alSym("u64"), 7}, __th_7)
				}()
				return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, alPut(seen, clbl, true), acc1)
			}
		}
	}
}

// Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
func xaBeA64RtDataStrs() any {
	return reverse(
		xaBeA64FlattenIrs(
			[]any{
				xaBeA64RtStrData("a64_d_msg_bad_try", "xa-try expects a 0-arg function\n"),
				xaBeA64RtStrData("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
				xaBeA64RtStrData("a64_d_msg_bad_ret", "return-val outside catch-return\n"),
				xaBeA64RtCstrData("a64_fl_sbworker", "--sandbox-worker"),
				xaBeA64RtCstrData("a64_fl_gcsize", "--gc-size"),
				xaBeA64RtCstrData("a64_fl_gcthresh", "--gc-thresh"),
				xaBeA64RtCstrData("a64_fl_call", "--call"),
				xaBeA64RtCstrData("a64_fl_arg", "--arg"),
				xaBeA64RtCstrData("a64_fl_intarg", "--int-arg"),
				xaBeA64RtCstrData("a64_fl_args", "--args"),
				xaBeA64RtCstrData("a64_fl_filearg", "--file-arg"),
				xaBeA64RtCstrData("a64_fl_filearg2", "--file-arg2"),
				xaBeA64RtCstrData("a64_fl_alnfilearg", "--aln-file-arg"),
				xaBeA64RtCstrData("a64_fl_alnmanifest", "--aln-manifest"),
				xaBeA64RtCstrData("a64_fl_out", "--out"),
				xaBeA64RtCstrData("a64_fl_outelf", "--out-elf"),
				xaBeA64RtCstrData("a64_fl_outelfhex", "--out-elf-hex"),
				xaBeA64RtCstrData("a64_fl_jitaln", "--jit-aln"),
				xaBeA64RtCstrData("a64_fl_bench", "--bench"),
				xaBeA64RtCstrData("a64_fl_gcstats", "--gc-stats"),
				xaBeA64RtCstrData("a64_fl_raw", "--raw"),
				xaBeA64RtCstrData("a64_fl_fmtprog", "--format-program"),
				xaBeA64RtCstrData("a64_fl_profile", "--profile"),
				xaBeA64RtCstrData("a64_fl_profjson", "--profile-json"),
				xaBeA64RtCstrData("a64_fl_compd", "--compile-daemon"),
				xaBeA64RtCstrData("a64_fl_rinit", "--repl-init"),
				xaBeA64RtCstrData("a64_fl_rstep", "--repl-step"),
				xaBeA64RtCstrData("a64_fl_rreply", "--repl-reply"),
				xaBeA64RtCstrData("a64_fl_tsep", "--turn-sep"),
				xaBeA64RtCstrData("a64_fl_sfile", "--script-file"),
				xaBeA64RtCstrData("a64_fl_dashdash", "--"),
				xaBeA64RtCstrData("a64_cstr_xa_cli_main", "xa-cli-main"),
				xaBeA64RtCstrData("a64_msg_bench_pfx", "BENCH_MS="),
				xaBeA64RtCstrData("a64_msg_gccoll_pfx", "GC_COLLECTIONS="),
				xaBeA64RtCstrData("a64_msg_gc_minor", " MINOR="),
				xaBeA64RtCstrData("a64_msg_gc_major", " MAJOR="),
				xaBeA64RtCstrData("a64_msg_gc_alloc", " ALLOC_BYTES="),
				xaBeA64RtCstrData("a64_msg_gc_live", " LIVE_BYTES="),
				xaBeA64RtCstrData("a64_msg_gc_wswept", " WEAK_SWEPT="),
				xaBeA64RtCstrData("a64_msg_dot", "."),
				xaBeA64RtCstrData("a64_msg_nl", "\n"),
				xaBeA64RtCstrData("a64_msg_bad_call", "Unknown --call function\n"),
				xaBeA64RtCstrData("a64_msg_bad_cli", "Invalid CLI option\n"),
			},
			nil,
		),
	)
}

// Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
// symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
func xaBeA64RtDataGlobalsBase() any {
	return []any{
		[]any{alSym("align8")},
		[]any{alSym("lbl"), "a64_static_roots_start"},
		[]any{alSym("lbl"), "rt_static_roots_start"},
		[]any{alSym("lbl"), "rt_val_t"},
		[]any{alSym("u64"), 7},
		[]any{alSym("lbl"), "rt_user_cli_list"},
		[]any{alSym("u64"), 7},
		[]any{alSym("lbl"), "rt_cli_call_args"},
		[]any{alSym("u64"), 7},
		[]any{alSym("lbl"), "rt_static_roots_end"},
		[]any{alSym("lbl"), "rt_cli_argc"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_cli_argv"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_cli_envp"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_main_stk_limit"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_nur_rsv_base"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_nur_rsv_end"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_const_frozen"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_perm_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_perm_ptr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_perm_end"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_sym_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_sym_buckets"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_hash_seed"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_semi_size"},
		[]any{alSym("u64"), 33554432},
		[]any{alSym("lbl"), "rt_multicore_active"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_weak_swept"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_node_id"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_next_local_id"},
		[]any{alSym("u64"), 2},
		[]any{alSym("lbl"), "rt_actor_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_actor_buckets"},
		[]any{alSym("zeros"), 8192},
		[]any{alSym("lbl"), "rt_mon_fl_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_mon_freelist"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_msg_slab_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_msg_slab_head"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_msg_slab_cnt"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_xf_blk_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_xf_blk_head"},
		[]any{alSym("zeros"), 40},
		[]any{alSym("lbl"), "rt_xf_blk_cnt"},
		[]any{alSym("zeros"), 40},
		[]any{alSym("lbl"), "rt_dead_thr_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_dead_thr_head"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_inited"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_nworkers"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_wake_seq"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_job"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_gen"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_done"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_scratch"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l0_inline_job"},
		[]any{alSym("zeros"), 2112},
		[]any{alSym("lbl"), "rt_pool_l1_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l1_job"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l1_done"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l1_helpers"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_l1_inline_job"},
		[]any{alSym("zeros"), 320},
		[]any{alSym("lbl"), "rt_pool_fut_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_fut_ring"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_fut_head"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_pool_fut_tail"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_peer_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_peer_buckets"},
		[]any{alSym("zeros"), 2048},
		[]any{alSym("lbl"), "rt_listen_fd"},
		[]any{alSym("u64"), -1},
		[]any{alSym("lbl"), "rt_listen_port"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_tcp_conn_cnt"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_remote_pend"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_cpend_next"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_conn_pend"},
		[]any{alSym("zeros"), 2048},
		[]any{alSym("lbl"), "rt_hs_next"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_hs_slots"},
		[]any{alSym("zeros"), 256},
		[]any{alSym("lbl"), "rt_ux_fd_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_ux_fd_generation"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_unix_fd_tab"},
		[]any{alSym("zeros"), 32768},
		[]any{alSym("lbl"), "rt_proc_lock"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_proc_generation"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_rl_stdin_poison"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_proc_tab"},
		[]any{alSym("zeros"), 2048},
		[]any{alSym("lbl"), "rt_opt_sbworker"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_call_cstr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_out_cstr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_outelf_cstr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_outelfhex_cstr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_jit_cstr"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_bench"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_gcstats"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_raw"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_fmtprog"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_profile"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_profjson"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_compd"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_rinit"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_rstep"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_rreply"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_tsep"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_opt_sfile"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "a64_bench_t0"},
		[]any{alSym("zeros"), 16},
		[]any{alSym("lbl"), "a64_bench_t1"},
		[]any{alSym("zeros"), 16},
		[]any{alSym("lbl"), "rt_has_avx2_fma"},
		[]any{alSym("u64"), 1},
		[]any{alSym("lbl"), "rt_has_sha_ni"},
		[]any{alSym("u64"), 0},
	}
}

// Emit core runtime globals followed by an empty `rt_jit_symtab` terminator.
func xaBeA64RtDataGlobals() any {
	return xaAppendFast(
		xaBeA64RtDataGlobalsBase(),
		[]any{[]any{alSym("lbl"), "rt_jit_symtab"}, []any{alSym("u64"), 0}, []any{alSym("u64"), 0}},
	)
}

// Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
func xaBeA64RtJsymStrsLoop(syms any, idx any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		cstr := xaBeA64RtCstrData(alCat(".La_jsym_", alStr(idx)), alHead(syms))
		return xaBeA64RtJsymStrsLoop(alTail(syms), alWrap((idx + 1)), xaRevPrepend(cstr, acc))
	}
}

// Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
func xaBeA64RtJsymEntsLoop(syms any, idx any, acc any) any {
	if (syms == nil) {
		return reverse(alCons([]any{alSym("u64"), 0}, alCons([]any{alSym("u64"), 0}, acc)))
	} else {
		clbl := alCat(".La_jsym_", alStr(idx))
		return xaBeA64RtJsymEntsLoop(
			alTail(syms),
			alWrap((idx + 1)),
			alCons([]any{alSym("addr"), alHead(syms)}, alCons([]any{alSym("addr"), clbl}, acc)),
		)
	}
}

// Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
func xaBeA64RtJitSymtabData(syms any) any {
	s0 := xaRevPrepend(xaBeA64RtCstrData(".La_jsym_arch", "__xa_arch_a64"), nil)
	s1 := reverse(xaBeA64RtJsymStrsLoop(syms, 0, s0))
	hdr := []any{
		[]any{alSym("align8")},
		[]any{alSym("lbl"), "rt_jit_symtab"},
		[]any{alSym("addr"), ".La_jsym_arch"},
		[]any{alSym("u64"), 1},
	}
	ents := xaBeA64RtJsymEntsLoop(syms, 0, nil)
	return xaAppendFast(s1, xaAppendFast(hdr, ents))
}

// Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab).
func xaBeA64RtDataForOpts(bcloRefs any, jitSyms any) any {
	bcloData := func() any { if (bcloRefs == nil) { return nil }; return xaBeA64RtBcloDataLoop(bcloRefs, xaAirRtBcloTable(), map[any]any{}, nil) }()
	symtabData := func() any { if (jitSyms == nil) { return []any{[]any{alSym("lbl"), "rt_jit_symtab"}, []any{alSym("u64"), 0}, []any{alSym("u64"), 0}} }; return xaBeA64RtJitSymtabData(jitSyms) }()
	return xaAppendFast(
		[]any{
			[]any{alSym("align8")},
			[]any{alSym("lbl"), "a64_str_t_raw"},
			[]any{alSym("bytes"), "t"},
			[]any{alSym("zeros"), 7},
			[]any{alSym("lbl"), "a64_str_ok_raw"},
			[]any{alSym("bytes"), "ok"},
			[]any{alSym("zeros"), 6},
			[]any{alSym("lbl"), "a64_str_err_raw"},
			[]any{alSym("bytes"), "err"},
			[]any{alSym("zeros"), 5},
			[]any{alSym("lbl"), "rt_str_empty"},
			[]any{alSym("u64"), 6160},
			[]any{alSym("u64"), 0},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_val_empty_str"},
			[]any{alSym("u64"), 7},
		},
		xaAppendFast(
			xaBeA64RtDataStrs(),
			xaAppendFast(xaBeA64RtDataGlobalsBase(), xaAppendFast(bcloData, symtabData)),
		),
	)
}

// Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
func xaBeA64RtDataFor(bcloRefs any) any {
	return xaBeA64RtDataForOpts(bcloRefs, nil)
}

// Assemble minimal static runtime `.data` forms with no extra builtin closures or JIT symbols.
func xaBeA64RtData() any {
	return xaBeA64RtDataFor(nil)
}

// Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
// mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
func xaBeA64TrampStartIr() any {
	return []any{
		[]any{alSym("lbl"), "a64_cstr_eq"},
		[]any{alSym("movz"), 2, 0, 0},
		[]any{alSym("lbl"), ".La_ceq_lp"},
		[]any{alSym("add-r"), 16, 0, 2},
		[]any{alSym("ldr-b"), 3, 16, 0},
		[]any{alSym("add-r"), 16, 1, 2},
		[]any{alSym("ldr-b"), 4, 16, 0},
		[]any{alSym("cmp-r"), 3, 4},
		[]any{alSym("bcond"), "ne", ".La_ceq_no"},
		[]any{alSym("cmp-i"), 3, 0},
		[]any{alSym("bcond"), "eq", ".La_ceq_yes"},
		[]any{alSym("add-i"), 2, 2, 1},
		[]any{alSym("b"), ".La_ceq_lp"},
		[]any{alSym("lbl"), ".La_ceq_yes"},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), ".La_ceq_no"},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 2, 0, 0},
		[]any{alSym("lbl"), ".La_wcr_lp"},
		[]any{alSym("add-r"), 16, 1, 2},
		[]any{alSym("ldr-b"), 3, 16, 0},
		[]any{alSym("cmp-i"), 3, 0},
		[]any{alSym("bcond"), "eq", ".La_wcr_go"},
		[]any{alSym("add-i"), 2, 2, 1},
		[]any{alSym("b"), ".La_wcr_lp"},
		[]any{alSym("lbl"), ".La_wcr_go"},
		[]any{alSym("movz"), 8, 64, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "a64_write_u64"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 48},
		[]any{alSym("str-x"), 0, 31, 0},
		[]any{alSym("mov-rr"), 3, 29},
		[]any{alSym("movz"), 4, 10, 0},
		[]any{alSym("movz"), 5, 0, 0},
		[]any{alSym("lbl"), ".La_wu_lp"},
		[]any{alSym("udiv"), 6, 1, 4},
		[]any{alSym("msub"), 7, 6, 4, 1},
		[]any{alSym("add-i"), 7, 7, 48},
		[]any{alSym("sub-i"), 3, 3, 1},
		[]any{alSym("str-b"), 7, 3, 0},
		[]any{alSym("add-i"), 5, 5, 1},
		[]any{alSym("mov-rr"), 1, 6},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "ne", ".La_wu_lp"},
		[]any{alSym("lbl"), ".La_wu_pad"},
		[]any{alSym("cmp-r"), 5, 2},
		[]any{alSym("bcond"), "ge", ".La_wu_wr"},
		[]any{alSym("movz"), 7, 48, 0},
		[]any{alSym("sub-i"), 3, 3, 1},
		[]any{alSym("str-b"), 7, 3, 0},
		[]any{alSym("add-i"), 5, 5, 1},
		[]any{alSym("b"), ".La_wu_pad"},
		[]any{alSym("lbl"), ".La_wu_wr"},
		[]any{alSym("ldr-x"), 0, 31, 0},
		[]any{alSym("mov-rr"), 1, 3},
		[]any{alSym("mov-rr"), 2, 5},
		[]any{alSym("movz"), 8, 64, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "_start"},
		[]any{alSym("ldr-x"), 19, 31, 0},
		[]any{alSym("add-i"), 20, 31, 8},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argc"},
		[]any{alSym("str-x"), 19, 16, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argv"},
		[]any{alSym("str-x"), 20, 16, 0},
		[]any{alSym("add-i"), 0, 19, 1},
		[]any{alSym("add-r-lsl"), 0, 20, 0, 3},
		[]any{alSym("adr-lbl"), 16, "rt_cli_envp"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("movz"), 21, 64, 1},
		[]any{alSym("movz"), 23, 0, 0},
		[]any{alSym("movz"), 22, 1, 0},
		[]any{alSym("lbl"), ".La_m4a_arg_lp"},
		[]any{alSym("cmp-r"), 22, 19},
		[]any{alSym("bcond"), "ge", ".La_m4a_arg_dn"},
		[]any{alSym("add-r-lsl"), 9, 20, 22, 3},
		[]any{alSym("ldr-x"), 9, 9, 0},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_dn"},
		[]any{alSym("ldr-b"), 0, 9, 0},
		[]any{alSym("cmp-i"), 0, 45},
		[]any{alSym("bcond"), "ne", ".La_m4a_arg_nx"},
		[]any{alSym("ldr-b"), 0, 9, 1},
		[]any{alSym("cmp-i"), 0, 45},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_dd"},
		[]any{alSym("cmp-i"), 0, 115},
		[]any{alSym("bcond"), "ne", ".La_m4a_arg_nx"},
		[]any{alSym("ldr-b"), 0, 9, 2},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_sz"},
		[]any{alSym("b"), ".La_m4a_arg_nx"},
		[]any{alSym("lbl"), ".La_m4a_arg_dd"},
		[]any{alSym("ldr-b"), 0, 9, 2},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_dn"},
		[]any{alSym("mov-rr"), 0, 9},
		[]any{alSym("adr-lbl"), 1, "a64_fl_sbworker"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_chk_gcsz"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "rt_opt_sbworker"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_m4a_arg_nx"},
		[]any{alSym("lbl"), ".La_m4a_chk_gcsz"},
		[]any{alSym("mov-rr"), 0, 9},
		[]any{alSym("adr-lbl"), 1, "a64_fl_gcsize"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_m4a_arg_sz"},
		[]any{alSym("mov-rr"), 0, 9},
		[]any{alSym("adr-lbl"), 1, "a64_fl_gcthresh"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_m4a_arg_sz"},
		[]any{alSym("b"), ".La_m4a_arg_nx"},
		[]any{alSym("lbl"), ".La_m4a_arg_sz"},
		[]any{alSym("add-i"), 22, 22, 1},
		[]any{alSym("cmp-r"), 22, 19},
		[]any{alSym("bcond"), "ge", ".La_m4a_arg_dn"},
		[]any{alSym("add-r-lsl"), 9, 20, 22, 3},
		[]any{alSym("ldr-x"), 9, 9, 0},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_dn"},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("movz"), 3, 10, 0},
		[]any{alSym("movz"), 4, 16384, 1},
		[]any{alSym("lbl"), ".La_m4a_num_lp"},
		[]any{alSym("add-r"), 16, 9, 1},
		[]any{alSym("ldr-b"), 2, 16, 0},
		[]any{alSym("cmp-i"), 2, 48},
		[]any{alSym("bcond"), "lt", ".La_m4a_num_dn"},
		[]any{alSym("cmp-i"), 2, 57},
		[]any{alSym("bcond"), "gt", ".La_m4a_num_dn"},
		[]any{alSym("cmp-i"), 1, 18},
		[]any{alSym("bcond"), "lt", ".La_m4a_num_dig"},
		[]any{alSym("mov-rr"), 0, 4},
		[]any{alSym("b"), ".La_m4a_num_nx"},
		[]any{alSym("lbl"), ".La_m4a_num_dig"},
		[]any{alSym("sub-i"), 2, 2, 48},
		[]any{alSym("mul"), 0, 0, 3},
		[]any{alSym("add-r"), 0, 0, 2},
		[]any{alSym("cmp-r"), 0, 4},
		[]any{alSym("bcond"), "le", ".La_m4a_num_nx"},
		[]any{alSym("mov-rr"), 0, 4},
		[]any{alSym("lbl"), ".La_m4a_num_nx"},
		[]any{alSym("add-i"), 1, 1, 1},
		[]any{alSym("b"), ".La_m4a_num_lp"},
		[]any{alSym("lbl"), ".La_m4a_num_dn"},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_arg_nx"},
		[]any{alSym("movz"), 3, 1, 1},
		[]any{alSym("cmp-r"), 0, 3},
		[]any{alSym("bcond"), "cs", ".La_m4a_num_ok"},
		[]any{alSym("mov-rr"), 0, 3},
		[]any{alSym("lbl"), ".La_m4a_num_ok"},
		[]any{alSym("add-i"), 0, 0, 4095},
		[]any{alSym("and-bm"), 21, 0, 52, 51},
		[]any{alSym("movz"), 23, 1, 0},
		[]any{alSym("lbl"), ".La_m4a_arg_nx"},
		[]any{alSym("add-i"), 22, 22, 1},
		[]any{alSym("b"), ".La_m4a_arg_lp"},
		[]any{alSym("lbl"), ".La_m4a_arg_dn"},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("movz"), 1, 2, 1},
		[]any{alSym("movz"), 2, 3, 0},
		[]any{alSym("movz"), 3, 34, 0},
		[]any{alSym("movn"), 4, 0, 0},
		[]any{alSym("movz"), 5, 0, 0},
		[]any{alSym("movz"), 8, 222, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "le", ".La_m4a_oom"},
		[]any{alSym("mov-rr"), 28, 0},
		[]any{alSym("str-x"), 28, 28, 0},
		[]any{alSym("msr-tpidr"), 28},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("movz"), 17, 7, 0},
		[]any{alSym("str-x"), 17, 16, 4040},
		[]any{alSym("mov-rr"), 0, 21},
		[]any{alSym("bl"), "rt_w1s_init_heap"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "le", ".La_m4a_oom"},
		[]any{alSym("add-r"), 1, 0, 21},
		[]any{alSym("str-x"), 0, 28, 16},
		[]any{alSym("str-x"), 1, 28, 24},
		[]any{alSym("str-x"), 21, 28, 32},
		[]any{alSym("mov-rr"), 27, 0},
		[]any{alSym("mov-rr"), 26, 1},
		[]any{alSym("cmp-i"), 23, 0},
		[]any{alSym("bcond"), "eq", ".La_m4a_semi_ok"},
		[]any{alSym("adr-lbl"), 16, "rt_semi_size"},
		[]any{alSym("str-x"), 21, 16, 0},
		[]any{alSym("lbl"), ".La_m4a_semi_ok"},
		[]any{alSym("mov-rr"), 0, 31},
		[]any{alSym("sub-i12"), 0, 0, 1536},
		[]any{alSym("str-x"), 0, 28, 504},
		[]any{alSym("adr-lbl"), 0, "rt_str_empty"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("adr-lbl"), 16, "rt_val_empty_str"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("movz"), 29, 0, 0},
		[]any{alSym("movz"), 30, 0, 0},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 48},
		[]any{alSym("movz"), 16, 4, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -16},
		[]any{alSym("stur-x"), 16, 29, -24},
		[]any{alSym("stur-x"), 16, 29, -32},
		[]any{alSym("stur-x"), 16, 29, -40},
		[]any{alSym("movz"), 19, 7, 0},
		[]any{alSym("movz"), 20, 7, 0},
		[]any{alSym("movz"), 21, 7, 0},
		[]any{alSym("movz"), 22, 7, 0},
		[]any{alSym("bl"), "rt_sigaction_ign_pipe"},
		[]any{alSym("bl"), "rt_init_main_stk"},
		[]any{alSym("bl"), "rt_cli_env_telemetry"},
		[]any{alSym("tbz"), 0, 0, ".La_env_nogc"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_gcstats"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("lbl"), ".La_env_nogc"},
		[]any{alSym("tbz"), 0, 1, ".La_env_noprof"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_profile"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_profjson"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("lbl"), ".La_env_noprof"},
		[]any{alSym("adr-lbl"), 0, "a64_str_t_raw"},
		[]any{alSym("movz"), 1, 1, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("adr-lbl"), 16, "rt_val_t"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("bl"), "xa_init_program"},
		[]any{alSym("bl"), "rt_freeze_const_globals"},
		[]any{alSym("movz"), 23, 1, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argc"},
		[]any{alSym("ldr-x"), 24, 16, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argv"},
		[]any{alSym("ldr-x"), 25, 16, 0},
		[]any{alSym("lbl"), ".La_cli_dd_find"},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_dd_done"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_dd_done"},
		[]any{alSym("adr-lbl"), 1, "a64_fl_dashdash"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_cli_dd_found"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("b"), ".La_cli_dd_find"},
		[]any{alSym("lbl"), ".La_cli_dd_found"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("sub-i"), 24, 24, 1},
		[]any{alSym("lbl"), ".La_cli_dd_build"},
		[]any{alSym("cmp-r"), 24, 23},
		[]any{alSym("bcond"), "lt", ".La_cli_dd_done"},
		[]any{alSym("add-r-lsl"), 16, 25, 24, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("adr-lbl"), 16, "rt_user_cli_list"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_user_cli_list"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("sub-i"), 24, 24, 1},
		[]any{alSym("b"), ".La_cli_dd_build"},
		[]any{alSym("lbl"), ".La_cli_dd_done"},
		[]any{alSym("adr-lbl"), 16, "rt_opt_sbworker"},
		[]any{alSym("ldr-x"), 16, 16, 0},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_sbw_done"},
		[]any{alSym("bl"), "rt_sandbox_worker_main"},
		[]any{alSym("b"), ".La_cli_exit0"},
		[]any{alSym("lbl"), ".La_cli_sbw_done"},
		[]any{alSym("adr-lbl"), 0, "xa_exports_table"},
		[]any{alSym("adr-lbl"), 1, "a64_cstr_xa_cli_main"},
		[]any{alSym("bl"), "rt_find_export"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_nocli"},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("mov-rr"), 2, 31},
		[]any{alSym("bl"), "rt_call_clo"},
		[]any{alSym("mov-rr"), 25, 0},
		[]any{alSym("b"), ".La_cli_after_call"},
		[]any{alSym("lbl"), ".La_cli_nocli"},
		[]any{alSym("bl"), "rt_cli_validate_flags"},
		[]any{alSym("movz"), 23, 1, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argc"},
		[]any{alSym("ldr-x"), 24, 16, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_argv"},
		[]any{alSym("ldr-x"), 25, 16, 0},
		[]any{alSym("lbl"), ".La_cli_fl_lp"},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_fl_dn"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_fl_dn"},
		[]any{alSym("adr-lbl"), 1, "a64_fl_dashdash"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_cli_fl_dn"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_gcstats"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_gcsz"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_gcstats"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_gcsz"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 9, 16, 0},
		[]any{alSym("ldr-b"), 0, 9, 0},
		[]any{alSym("cmp-i"), 0, 45},
		[]any{alSym("bcond"), "ne", ".La_cli_chk_raw"},
		[]any{alSym("ldr-b"), 0, 9, 1},
		[]any{alSym("cmp-i"), 0, 115},
		[]any{alSym("bcond"), "ne", ".La_cli_chk_gcsz2"},
		[]any{alSym("ldr-b"), 0, 9, 2},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_skip_val"},
		[]any{alSym("b"), ".La_cli_chk_raw"},
		[]any{alSym("lbl"), ".La_cli_chk_gcsz2"},
		[]any{alSym("mov-rr"), 0, 9},
		[]any{alSym("adr-lbl"), 1, "a64_fl_gcsize"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_cli_skip_val"},
		[]any{alSym("mov-rr"), 0, 9},
		[]any{alSym("adr-lbl"), 1, "a64_fl_gcthresh"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_raw"},
		[]any{alSym("lbl"), ".La_cli_skip_val"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_raw"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_raw"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_call"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_raw"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_call"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_call"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_arg"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_call_cstr"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_arg"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_arg"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_iarg"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_iarg"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_intarg"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_args"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("bl"), "rt_b_string_to_number"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_args"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_args"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_bench"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("bl"), "rt_b_parse_lisp"},
		[]any{alSym("bl"), "rt_cli_args_list"},
		[]any{alSym("stur-x"), 0, 29, -32},
		[]any{alSym("lbl"), ".La_cli_args_lp"},
		[]any{alSym("ldur-x"), 0, 29, -32},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 1},
		[]any{alSym("bcond"), "ne", ".La_cli_fl_nx"},
		[]any{alSym("bl"), "rt_b_car"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("ldur-x"), 0, 29, -32},
		[]any{alSym("bl"), "rt_b_cdr"},
		[]any{alSym("stur-x"), 0, 29, -32},
		[]any{alSym("b"), ".La_cli_args_lp"},
		[]any{alSym("lbl"), ".La_cli_chk_bench"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_bench"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_filearg"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 9, 16, 0},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("movz"), 3, 10, 0},
		[]any{alSym("lbl"), ".La_cli_bn_lp"},
		[]any{alSym("add-r"), 16, 9, 1},
		[]any{alSym("ldr-b"), 2, 16, 0},
		[]any{alSym("cmp-i"), 2, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_bn_dn"},
		[]any{alSym("sub-i"), 2, 2, 48},
		[]any{alSym("cmp-i"), 2, 9},
		[]any{alSym("bcond"), "hi", ".La_cli_bad"},
		[]any{alSym("mul"), 0, 0, 3},
		[]any{alSym("add-r"), 0, 0, 2},
		[]any{alSym("add-i"), 1, 1, 1},
		[]any{alSym("cmp-i"), 1, 18},
		[]any{alSym("bcond"), "hi", ".La_cli_bad"},
		[]any{alSym("b"), ".La_cli_bn_lp"},
		[]any{alSym("lbl"), ".La_cli_bn_dn"},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_bad"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_bench"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_filearg"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_filearg"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "ne", ".La_cli_do_filearg"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_filearg2"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_alnfilearg"},
		[]any{alSym("lbl"), ".La_cli_do_filearg"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_cli_file_arg"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_alnfilearg"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_alnfilearg"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_alnmanifest"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_cli_aln_file_arg"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_alnmanifest"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_alnmanifest"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_out"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_cli_aln_manifest"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_out"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_out"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_outelf"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_out_cstr"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_outelf"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_outelf"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_outelfhex"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_outelf_cstr"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_outelfhex"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_outelfhex"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_jitaln"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_jitaln"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_jitaln"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_prof"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_jit_cstr"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_prof"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_profile"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_profj"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_profile"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_profj"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_profjson"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_fmtprog"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_profile"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_profjson"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_fmtprog"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_fmtprog"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_compd"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_fmtprog"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_compd"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_compd"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_rinit"},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("adr-lbl"), 17, "a64_opt_compd"},
		[]any{alSym("str-x"), 16, 17, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_rinit"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_rinit"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_rstep"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rinit"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_rstep"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_rstep"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_rreply"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rstep"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_rreply"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_rreply"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_tsep"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rreply"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_tsep"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_tsep"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_sfile"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_tsep"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("b"), ".La_cli_fl_nx"},
		[]any{alSym("lbl"), ".La_cli_chk_sfile"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 1, "a64_fl_sfile"},
		[]any{alSym("bl"), "a64_cstr_eq"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_fl_nx"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("cmp-r"), 23, 24},
		[]any{alSym("bcond"), "ge", ".La_cli_bad"},
		[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_sfile"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("lbl"), ".La_cli_fl_nx"},
		[]any{alSym("add-i"), 23, 23, 1},
		[]any{alSym("b"), ".La_cli_fl_lp"},
		[]any{alSym("lbl"), ".La_cli_fl_dn"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("bl"), "rt_b_reverse"},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("str-x"), 0, 16, 0},
		[]any{alSym("movz"), 25, 7, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_compd"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_dorepl"},
		[]any{alSym("bl"), "rt_cli_run_comp_daemon"},
		[]any{alSym("b"), ".La_cli_after_call"},
		[]any{alSym("lbl"), ".La_cli_chk_dorepl"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rinit"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_dojit"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rstep"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_rreply"},
		[]any{alSym("ldr-x"), 2, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_tsep"},
		[]any{alSym("ldr-x"), 3, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_sfile"},
		[]any{alSym("ldr-x"), 4, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_raw"},
		[]any{alSym("ldr-x"), 5, 16, 0},
		[]any{alSym("bl"), "rt_cli_run_repl"},
		[]any{alSym("b"), ".La_cli_after_call"},
		[]any{alSym("lbl"), ".La_cli_chk_dojit"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_jit_cstr"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_docall"},
		[]any{alSym("bl"), "rt_cli_aln_file_arg"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_call_cstr"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 2, 16, 0},
		[]any{alSym("bl"), "rt_w2s_jit_cli_exec"},
		[]any{alSym("stur-x"), 0, 29, -24},
		[]any{alSym("adr-lbl"), 16, "a64_opt_call_cstr"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_after_call"},
		[]any{alSym("b"), ".La_cli_print_res"},
		[]any{alSym("lbl"), ".La_cli_chk_docall"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_call_cstr"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_after_call"},
		[]any{alSym("adr-lbl"), 0, "xa_exports_table"},
		[]any{alSym("bl"), "rt_find_export"},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_bad_call"},
		[]any{alSym("stur-x"), 0, 29, -16},
		[]any{alSym("adr-lbl"), 16, "a64_opt_bench"},
		[]any{alSym("ldr-x"), 23, 16, 0},
		[]any{alSym("cmp-i"), 23, 0},
		[]any{alSym("bcond"), "gt", ".La_cli_have_it"},
		[]any{alSym("movz"), 23, 1, 0},
		[]any{alSym("lbl"), ".La_cli_have_it"},
		[]any{alSym("mov-rr"), 24, 23},
		[]any{alSym("adr-lbl"), 16, "a64_opt_bench"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "le", ".La_cli_blp"},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("adr-lbl"), 1, "a64_bench_t0"},
		[]any{alSym("movz"), 8, 113, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("lbl"), ".La_cli_blp"},
		[]any{alSym("ldur-x"), 0, 29, -16},
		[]any{alSym("adr-lbl"), 16, "rt_cli_call_args"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("bl"), "rt_apply_list"},
		[]any{alSym("stur-x"), 0, 29, -24},
		[]any{alSym("sub-i"), 23, 23, 1},
		[]any{alSym("cmp-i"), 23, 0},
		[]any{alSym("bcond"), "gt", ".La_cli_blp"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_bench"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "le", ".La_cli_print_res"},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("adr-lbl"), 1, "a64_bench_t1"},
		[]any{alSym("movz"), 8, 113, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("adr-lbl"), 16, "a64_bench_t0"},
		[]any{alSym("adr-lbl"), 17, "a64_bench_t1"},
		[]any{alSym("ldr-x"), 0, 17, 0},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("sub-r"), 0, 0, 1},
		[]any{alSym("movz"), 2, 51712, 0},
		[]any{alSym("movk"), 2, 15258, 1},
		[]any{alSym("mul"), 0, 0, 2},
		[]any{alSym("ldr-x"), 1, 17, 8},
		[]any{alSym("ldr-x"), 2, 16, 8},
		[]any{alSym("sub-r"), 1, 1, 2},
		[]any{alSym("add-r"), 0, 0, 1},
		[]any{alSym("movz"), 2, 1000, 0},
		[]any{alSym("mul"), 1, 24, 2},
		[]any{alSym("udiv"), 0, 0, 1},
		[]any{alSym("udiv"), 23, 0, 2},
		[]any{alSym("msub"), 24, 23, 2, 0},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_bench_pfx"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("mov-rr"), 1, 23},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_dot"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("mov-rr"), 1, 24},
		[]any{alSym("movz"), 2, 3, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_nl"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("lbl"), ".La_cli_print_res"},
		[]any{alSym("ldur-x"), 0, 29, -24},
		[]any{alSym("adr-lbl"), 16, "a64_opt_fmtprog"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_use_raw"},
		[]any{alSym("movz"), 1, 2, 0},
		[]any{alSym("b"), ".La_cli_raw_ok"},
		[]any{alSym("lbl"), ".La_cli_use_raw"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_raw"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("lbl"), ".La_cli_raw_ok"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_out_cstr"},
		[]any{alSym("ldr-x"), 2, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_outelf_cstr"},
		[]any{alSym("ldr-x"), 3, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"},
		[]any{alSym("ldr-x"), 4, 16, 0},
		[]any{alSym("bl"), "rt_cli_emit_result"},
		[]any{alSym("bl"), "rt_w2s_jit_cli_cleanup"},
		[]any{alSym("lbl"), ".La_cli_after_call"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_profile"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("adr-lbl"), 16, "a64_opt_profjson"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("orr-r"), 16, 0, 1},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_chk_gcst"},
		[]any{alSym("mov-rr"), 0, 1},
		[]any{alSym("bl"), "rt_print_profile"},
		[]any{alSym("lbl"), ".La_cli_chk_gcst"},
		[]any{alSym("adr-lbl"), 16, "a64_opt_gcstats"},
		[]any{alSym("ldr-x"), 0, 16, 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_cli_exit_ret"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gccoll_pfx"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("ldr-x"), 1, 28, 144},
		[]any{alSym("ldr-x"), 2, 28, 152},
		[]any{alSym("add-r"), 1, 1, 2},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gc_minor"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("ldr-x"), 1, 28, 144},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gc_major"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("ldr-x"), 1, 28, 152},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gc_alloc"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("ldr-x"), 1, 28, 160},
		[]any{alSym("ldr-x"), 2, 28, 16},
		[]any{alSym("sub-r"), 3, 27, 2},
		[]any{alSym("add-r"), 1, 1, 3},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gc_live"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("ldr-x"), 1, 28, 168},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_gc_wswept"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("adr-lbl"), 16, "rt_weak_swept"},
		[]any{alSym("ldr-x"), 1, 16, 0},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("movz"), 2, 1, 0},
		[]any{alSym("bl"), "a64_write_u64"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_nl"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("lbl"), ".La_cli_exit_ret"},
		[]any{alSym("and-bm"), 16, 25, 0, 2},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "ne", ".La_cli_exit0"},
		[]any{alSym("movz"), 16, 3, 0},
		[]any{alSym("asrv"), 0, 25, 16},
		[]any{alSym("movz"), 8, 94, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("lbl"), ".La_cli_exit0"},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("movz"), 8, 94, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("lbl"), ".La_cli_bad_call"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_bad_call"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("movz"), 8, 94, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("lbl"), ".La_cli_bad"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("adr-lbl"), 1, "a64_msg_bad_cli"},
		[]any{alSym("bl"), "a64_write_cstr_raw"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("movz"), 8, 94, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("lbl"), ".La_m4a_oom"},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("movz"), 8, 94, 0},
		[]any{alSym("svc"), 0},
	}
}

// Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
// `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
func xaBeA64TrampCoreIr() any {
	return []any{
		[]any{alSym("lbl"), "rt_gc_entry"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 48},
		[]any{alSym("movz"), 16, 4, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("stur-x"), 20, 29, -24},
		[]any{alSym("stur-x"), 21, 29, -32},
		[]any{alSym("stur-x"), 22, 29, -40},
		[]any{alSym("bl"), "rt_gc_run"},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("ldur-x"), 20, 29, -24},
		[]any{alSym("ldur-x"), 21, 29, -32},
		[]any{alSym("ldur-x"), 22, 29, -40},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_call_clo"},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 4},
		[]any{alSym("bcond"), "ne", "rt_err_notfn"},
		[]any{alSym("ldur-x"), 10, 0, 4},
		[]any{alSym("ldur-x"), 11, 0, 12},
		[]any{alSym("cmn-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_cclo_fixed"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("mov-rr"), 0, 1},
		[]any{alSym("mov-rr"), 1, 2},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), ".La_cclo_fixed"},
		[]any{alSym("cmp-r"), 1, 11},
		[]any{alSym("bcond"), "ne", "rt_err_arity_clo"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("cmp-i"), 1, 8},
		[]any{alSym("bcond"), "le", ".La_cclo_regs"},
		[]any{alSym("sub-i"), 12, 1, 8},
		[]any{alSym("cmp-i"), 12, 1024},
		[]any{alSym("bcond"), "hi", "rt_err_arity"},
		[]any{alSym("str-x"), 12, 28, 200},
		[]any{alSym("add-i"), 13, 28, 512},
		[]any{alSym("add-i"), 14, 2, 64},
		[]any{alSym("movz"), 15, 0, 0},
		[]any{alSym("lbl"), ".La_cclo_xloop"},
		[]any{alSym("cmp-r"), 15, 12},
		[]any{alSym("bcond"), "cs", ".La_cclo_regs"},
		[]any{alSym("add-r-lsl"), 16, 14, 15, 3},
		[]any{alSym("ldr-x"), 17, 16, 0},
		[]any{alSym("add-r-lsl"), 16, 13, 15, 3},
		[]any{alSym("str-x"), 17, 16, 0},
		[]any{alSym("add-i"), 15, 15, 1},
		[]any{alSym("b"), ".La_cclo_xloop"},
		[]any{alSym("lbl"), ".La_cclo_regs"},
		[]any{alSym("mov-rr"), 12, 2},
		[]any{alSym("mov-rr"), 13, 1},
		[]any{alSym("cmp-i"), 13, 1},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 0, 12, 0},
		[]any{alSym("cmp-i"), 13, 2},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 1, 12, 8},
		[]any{alSym("cmp-i"), 13, 3},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 2, 12, 16},
		[]any{alSym("cmp-i"), 13, 4},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 3, 12, 24},
		[]any{alSym("cmp-i"), 13, 5},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 4, 12, 32},
		[]any{alSym("cmp-i"), 13, 6},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 5, 12, 40},
		[]any{alSym("cmp-i"), 13, 7},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 6, 12, 48},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 7, 12, 56},
		[]any{alSym("lbl"), ".La_cclo_go"},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), "rt_tail_guard"},
		[]any{alSym("adr-lbl"), 12, "rt_tail_guard_ret"},
		[]any{alSym("cmp-r"), 30, 12},
		[]any{alSym("bcond"), "ne", ".La_tg_push_new"},
		[]any{alSym("cbz"), 11, ".La_tg_go"},
		[]any{alSym("cmp-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_tg_upd_b"},
		[]any{alSym("ldur-x"), 14, 29, -16},
		[]any{alSym("movz"), 15, 65532, 0},
		[]any{alSym("movk"), 15, 63, 1},
		[]any{alSym("and-r"), 13, 14, 15},
		[]any{alSym("ubfm"), 13, 13, 41, 40},
		[]any{alSym("ubfm"), 14, 14, 22, 63},
		[]any{alSym("ubfm"), 14, 14, 42, 41},
		[]any{alSym("orr-r"), 14, 14, 13},
		[]any{alSym("movz"), 15, 64, 1},
		[]any{alSym("orr-r"), 14, 14, 15},
		[]any{alSym("stur-x"), 14, 29, -16},
		[]any{alSym("b"), ".La_tg_go"},
		[]any{alSym("lbl"), ".La_tg_upd_b"},
		[]any{alSym("movz"), 13, 1, 0},
		[]any{alSym("lslv"), 13, 13, 11},
		[]any{alSym("ldur-x"), 14, 29, -16},
		[]any{alSym("orr-r"), 14, 14, 13},
		[]any{alSym("stur-x"), 14, 29, -16},
		[]any{alSym("lbl"), ".La_tg_go"},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), ".La_tg_push_new"},
		[]any{alSym("cbz"), 11, ".La_tg_push"},
		[]any{alSym("cmp-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_tg_init_b"},
		[]any{alSym("movz"), 11, 64, 1},
		[]any{alSym("b"), ".La_tg_push"},
		[]any{alSym("lbl"), ".La_tg_init_b"},
		[]any{alSym("movz"), 13, 1, 0},
		[]any{alSym("lslv"), 11, 13, 11},
		[]any{alSym("lbl"), ".La_tg_push"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 16},
		[]any{alSym("movz"), 16, 0, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 11, 29, -16},
		[]any{alSym("blr"), 10},
		[]any{alSym("lbl"), "rt_tail_guard_ret"},
		[]any{alSym("ldur-x"), 14, 29, -16},
		[]any{alSym("movz"), 15, 65532, 0},
		[]any{alSym("movk"), 15, 63, 1},
		[]any{alSym("and-r"), 12, 14, 15},
		[]any{alSym("movz"), 11, 0, 0},
		[]any{alSym("lbl"), ".La_tg_p1_lp"},
		[]any{alSym("cbz"), 12, ".La_tg_p2"},
		[]any{alSym("tbz"), 12, 0, ".La_tg_p1_sk"},
		[]any{alSym("bl"), "rt_tail_guard_chk"},
		[]any{alSym("lbl"), ".La_tg_p1_sk"},
		[]any{alSym("ubfm"), 12, 12, 1, 63},
		[]any{alSym("add-i"), 11, 11, 1},
		[]any{alSym("b"), ".La_tg_p1_lp"},
		[]any{alSym("lbl"), ".La_tg_p2"},
		[]any{alSym("tbz"), 14, 22, ".La_tg_p3"},
		[]any{alSym("movz"), 11, 1, 0},
		[]any{alSym("bl"), "rt_tail_guard_chk"},
		[]any{alSym("lbl"), ".La_tg_p3"},
		[]any{alSym("ubfm"), 12, 14, 23, 63},
		[]any{alSym("movz"), 11, 0, 0},
		[]any{alSym("lbl"), ".La_tg_p3_lp"},
		[]any{alSym("cbz"), 12, ".La_tg_done"},
		[]any{alSym("tbz"), 12, 0, ".La_tg_p3_sk"},
		[]any{alSym("bl"), "rt_tail_guard_chk"},
		[]any{alSym("lbl"), ".La_tg_p3_sk"},
		[]any{alSym("ubfm"), 12, 12, 1, 63},
		[]any{alSym("add-i"), 11, 11, 1},
		[]any{alSym("b"), ".La_tg_p3_lp"},
		[]any{alSym("lbl"), ".La_tg_done"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_tail_guard_chk"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("cbz"), 11, ".La_tg_ok"},
		[]any{alSym("cmp-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_tg_c6"},
		[]any{alSym("and-bm"), 17, 0, 0, 2},
		[]any{alSym("cbz"), 17, ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_i64_val"},
		[]any{alSym("lbl"), ".La_tg_c6"},
		[]any{alSym("cmp-i"), 11, 6},
		[]any{alSym("bcond"), "ne", ".La_tg_c17"},
		[]any{alSym("cmp-i"), 0, 7},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("and-bm"), 17, 0, 0, 2},
		[]any{alSym("cmp-i"), 17, 1},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_c17"},
		[]any{alSym("cmp-i"), 11, 17},
		[]any{alSym("bcond"), "ne", ".La_tg_c7"},
		[]any{alSym("and-bm"), 17, 0, 0, 2},
		[]any{alSym("cbz"), 17, ".La_tg_ok"},
		[]any{alSym("cmp-i"), 17, 6},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("cmp-i"), 17, 5},
		[]any{alSym("bcond"), "ne", "rt_err_type"},
		[]any{alSym("ldur-x"), 17, 0, -5},
		[]any{alSym("and-bm"), 17, 17, 61, 4},
		[]any{alSym("cmp-i"), 17, 216},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_c7"},
		[]any{alSym("cmp-i"), 11, 7},
		[]any{alSym("bcond"), "ne", ".La_tg_tags"},
		[]any{alSym("and-bm"), 17, 0, 0, 2},
		[]any{alSym("cmp-i"), 17, 5},
		[]any{alSym("bcond"), "ne", "rt_err_type"},
		[]any{alSym("ldur-x"), 17, 0, -5},
		[]any{alSym("and-bm"), 17, 17, 61, 4},
		[]any{alSym("cmp-i"), 17, 104},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("cmp-i"), 17, 120},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("cmp-i"), 17, 152},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_tags"},
		[]any{alSym("and-bm"), 17, 0, 0, 2},
		[]any{alSym("cmp-i"), 11, 3},
		[]any{alSym("bcond"), "ne", ".La_tg_t4"},
		[]any{alSym("cmp-i"), 17, 2},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_t4"},
		[]any{alSym("cmp-i"), 11, 4},
		[]any{alSym("bcond"), "ne", ".La_tg_t5"},
		[]any{alSym("cmp-i"), 17, 3},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_t5"},
		[]any{alSym("cmp-i"), 11, 5},
		[]any{alSym("bcond"), "ne", ".La_tg_t9"},
		[]any{alSym("cmp-i"), 17, 1},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_t9"},
		[]any{alSym("cmp-i"), 11, 9},
		[]any{alSym("bcond"), "ne", ".La_tg_t18"},
		[]any{alSym("cmp-i"), 17, 4},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_t18"},
		[]any{alSym("cmp-i"), 11, 18},
		[]any{alSym("bcond"), "ne", ".La_tg_sub"},
		[]any{alSym("cmp-i"), 17, 6},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_sub"},
		[]any{alSym("cmp-i"), 17, 5},
		[]any{alSym("bcond"), "ne", "rt_err_type"},
		[]any{alSym("ldur-x"), 17, 0, -5},
		[]any{alSym("and-bm"), 17, 17, 61, 4},
		[]any{alSym("cmp-i"), 11, 2},
		[]any{alSym("bcond"), "ne", ".La_tg_s8"},
		[]any{alSym("cmp-i"), 17, 216},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s8"},
		[]any{alSym("cmp-i"), 11, 8},
		[]any{alSym("bcond"), "ne", ".La_tg_s10"},
		[]any{alSym("cmp-i"), 17, 168},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s10"},
		[]any{alSym("cmp-i"), 11, 10},
		[]any{alSym("bcond"), "ne", ".La_tg_s11"},
		[]any{alSym("cmp-i"), 17, 200},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s11"},
		[]any{alSym("cmp-i"), 11, 11},
		[]any{alSym("bcond"), "ne", ".La_tg_s12"},
		[]any{alSym("cmp-i"), 17, 72},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s12"},
		[]any{alSym("cmp-i"), 11, 12},
		[]any{alSym("bcond"), "ne", ".La_tg_s13"},
		[]any{alSym("cmp-i"), 17, 136},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s13"},
		[]any{alSym("cmp-i"), 11, 13},
		[]any{alSym("bcond"), "ne", ".La_tg_s14"},
		[]any{alSym("cmp-i"), 17, 56},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s14"},
		[]any{alSym("cmp-i"), 11, 14},
		[]any{alSym("bcond"), "ne", ".La_tg_s15"},
		[]any{alSym("cmp-i"), 17, 88},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s15"},
		[]any{alSym("cmp-i"), 11, 15},
		[]any{alSym("bcond"), "ne", ".La_tg_s16"},
		[]any{alSym("cmp-i"), 17, 184},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s16"},
		[]any{alSym("cmp-i"), 11, 16},
		[]any{alSym("bcond"), "ne", ".La_tg_s19"},
		[]any{alSym("cmp-i"), 17, 248},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s19"},
		[]any{alSym("cmp-i"), 11, 19},
		[]any{alSym("bcond"), "ne", ".La_tg_s20"},
		[]any{alSym("cmp-i"), 17, 176},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s20"},
		[]any{alSym("cmp-i"), 11, 20},
		[]any{alSym("bcond"), "ne", ".La_tg_s21"},
		[]any{alSym("cmp-i"), 17, 120},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_s21"},
		[]any{alSym("cmp-i"), 11, 21},
		[]any{alSym("bcond"), "ne", "rt_err_type"},
		[]any{alSym("cmp-i"), 17, 152},
		[]any{alSym("bcond"), "eq", ".La_tg_ok"},
		[]any{alSym("b"), "rt_err_type"},
		[]any{alSym("lbl"), ".La_tg_ok"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_call_clo_vec"},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 4},
		[]any{alSym("bcond"), "ne", "rt_err_notfn"},
		[]any{alSym("and-bm"), 16, 1, 0, 2},
		[]any{alSym("cmp-i"), 16, 5},
		[]any{alSym("bcond"), "ne", "rt_err_not_vec"},
		[]any{alSym("ldur-x"), 16, 1, -5},
		[]any{alSym("and-bm"), 16, 16, 61, 4},
		[]any{alSym("cmp-i"), 16, 104},
		[]any{alSym("bcond"), "ne", "rt_err_not_vec"},
		[]any{alSym("ldur-x"), 10, 0, 4},
		[]any{alSym("ldur-x"), 11, 0, 12},
		[]any{alSym("ldur-x"), 12, 1, 3},
		[]any{alSym("add-i"), 13, 1, 11},
		[]any{alSym("cmp-i"), 12, 1032},
		[]any{alSym("bcond"), "hi", "rt_err_arity"},
		[]any{alSym("cmn-i"), 11, 1},
		[]any{alSym("bcond"), "eq", ".La_ccv_var"},
		[]any{alSym("cmp-r"), 12, 11},
		[]any{alSym("bcond"), "ne", ".La_ccv_arerr"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("cmp-i"), 12, 8},
		[]any{alSym("bcond"), "le", ".La_ccv_regs"},
		[]any{alSym("sub-i"), 14, 12, 8},
		[]any{alSym("str-x"), 14, 28, 200},
		[]any{alSym("add-i"), 15, 28, 512},
		[]any{alSym("add-i"), 16, 13, 64},
		[]any{alSym("movz"), 17, 0, 0},
		[]any{alSym("lbl"), ".La_ccv_xlp"},
		[]any{alSym("cmp-r"), 17, 14},
		[]any{alSym("bcond"), "cs", ".La_ccv_regs"},
		[]any{alSym("add-r-lsl"), 0, 16, 17, 3},
		[]any{alSym("ldr-x"), 1, 0, 0},
		[]any{alSym("add-r-lsl"), 0, 15, 17, 3},
		[]any{alSym("str-x"), 1, 0, 0},
		[]any{alSym("add-i"), 17, 17, 1},
		[]any{alSym("b"), ".La_ccv_xlp"},
		[]any{alSym("lbl"), ".La_ccv_regs"},
		[]any{alSym("cmp-i"), 12, 1},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 0, 13, 0},
		[]any{alSym("cmp-i"), 12, 2},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 1, 13, 8},
		[]any{alSym("cmp-i"), 12, 3},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 2, 13, 16},
		[]any{alSym("cmp-i"), 12, 4},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 3, 13, 24},
		[]any{alSym("cmp-i"), 12, 5},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 4, 13, 32},
		[]any{alSym("cmp-i"), 12, 6},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 5, 13, 40},
		[]any{alSym("cmp-i"), 12, 7},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 6, 13, 48},
		[]any{alSym("cmp-i"), 12, 8},
		[]any{alSym("bcond"), "lt", ".La_ccv_go"},
		[]any{alSym("ldr-x"), 7, 13, 56},
		[]any{alSym("lbl"), ".La_ccv_go"},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), ".La_ccv_arerr"},
		[]any{alSym("mov-rr"), 1, 12},
		[]any{alSym("b"), "rt_err_arity_clo"},
		[]any{alSym("lbl"), ".La_ccv_var"},
		[]any{alSym("orr-bm"), 14, 12, 0, 0},
		[]any{alSym("add-i"), 15, 14, 1},
		[]any{alSym("movz"), 16, 3, 0},
		[]any{alSym("lslv"), 15, 15, 16},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_ccv_stk_ok"},
		[]any{alSym("add-i"), 16, 16, 16},
		[]any{alSym("add-r"), 16, 16, 15},
		[]any{alSym("cmp-sp"), 31, 16},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("lbl"), ".La_ccv_stk_ok"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-ext"), 31, 31, 15},
		[]any{alSym("stur-x"), 14, 29, -8},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -16},
		[]any{alSym("movz"), 15, 0, 0},
		[]any{alSym("lbl"), ".La_ccv_vlp"},
		[]any{alSym("cmp-r"), 15, 12},
		[]any{alSym("bcond"), "cs", ".La_ccv_vcall"},
		[]any{alSym("add-r-lsl"), 16, 13, 15, 3},
		[]any{alSym("ldr-x"), 17, 16, 0},
		[]any{alSym("movz"), 16, 3, 0},
		[]any{alSym("lslv"), 16, 15, 16},
		[]any{alSym("add-ext"), 16, 31, 16},
		[]any{alSym("str-x"), 17, 16, 0},
		[]any{alSym("add-i"), 15, 15, 1},
		[]any{alSym("b"), ".La_ccv_vlp"},
		[]any{alSym("lbl"), ".La_ccv_vcall"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("mov-rr"), 0, 12},
		[]any{alSym("mov-rr"), 1, 31},
		[]any{alSym("blr"), 10},
		[]any{alSym("ldr-x"), 16, 28, 224},
		[]any{alSym("cmp-r"), 16, 29},
		[]any{alSym("bcond"), "ne", ".La_ccv_nomv"},
		[]any{alSym("ldr-x"), 16, 29, 0},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("lbl"), ".La_ccv_nomv"},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_clone_thread"},
		[]any{alSym("and-bm"), 2, 2, 60, 59},
		[]any{alSym("sub-i"), 9, 2, 32},
		[]any{alSym("str-x"), 0, 9, 0},
		[]any{alSym("str-x"), 1, 9, 8},
		[]any{alSym("str-x"), 3, 9, 16},
		[]any{alSym("str-x"), 31, 9, 24},
		[]any{alSym("movz"), 0, 3840, 0},
		[]any{alSym("movk"), 0, 5, 1},
		[]any{alSym("mov-rr"), 1, 9},
		[]any{alSym("movz"), 2, 0, 0},
		[]any{alSym("movz"), 3, 0, 0},
		[]any{alSym("movz"), 4, 0, 0},
		[]any{alSym("movz"), 8, 220, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", ".La_clone_child"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), ".La_clone_child"},
		[]any{alSym("ldr-x"), 9, 31, 0},
		[]any{alSym("ldr-x"), 0, 31, 8},
		[]any{alSym("ldr-x"), 28, 31, 16},
		[]any{alSym("add-i"), 31, 31, 32},
		[]any{alSym("msr-tpidr"), 28},
		[]any{alSym("str-x"), 28, 28, 0},
		[]any{alSym("movz"), 29, 0, 0},
		[]any{alSym("movz"), 19, 7, 0},
		[]any{alSym("movz"), 20, 7, 0},
		[]any{alSym("movz"), 21, 7, 0},
		[]any{alSym("movz"), 22, 7, 0},
		[]any{alSym("ldr-x"), 27, 28, 16},
		[]any{alSym("ldr-x"), 26, 28, 24},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "ne", ".La_clone_sg_ok"},
		[]any{alSym("sub-i12"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("lbl"), ".La_clone_sg_ok"},
		[]any{alSym("blr"), 9},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("movz"), 8, 93, 0},
		[]any{alSym("svc"), 0},
	}
}

// Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
// `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
func xaBeA64TrampTryIr() any {
	return []any{
		[]any{alSym("lbl"), "rt_b_xa_try"},
		[]any{alSym("ldr-x"), 16, 28, 320},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_try_mok"},
		[]any{alSym("cmp-i"), 16, 3},
		[]any{alSym("bcond"), "ne", ".La_try_nested_err"},
		[]any{alSym("lbl"), ".La_try_mok"},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 4},
		[]any{alSym("bcond"), "ne", ".La_try_notfn"},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("cmp-sp"), 31, 16},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 320},
		[]any{alSym("movz"), 16, 6, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("stur-x"), 20, 29, -24},
		[]any{alSym("stur-x"), 21, 29, -32},
		[]any{alSym("stur-x"), 22, 29, -40},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -56},
		[]any{alSym("stur-x"), 23, 29, -64},
		[]any{alSym("stur-x"), 24, 29, -72},
		[]any{alSym("stur-x"), 25, 29, -80},
		[]any{alSym("stur-d"), 8, 29, -88},
		[]any{alSym("stur-d"), 9, 29, -96},
		[]any{alSym("stur-d"), 10, 29, -104},
		[]any{alSym("stur-d"), 11, 29, -112},
		[]any{alSym("stur-d"), 12, 29, -120},
		[]any{alSym("stur-d"), 13, 29, -128},
		[]any{alSym("stur-d"), 14, 29, -136},
		[]any{alSym("stur-d"), 15, 29, -144},
		[]any{alSym("ldr-x"), 16, 28, 320},
		[]any{alSym("stur-x"), 16, 29, -152},
		[]any{alSym("ldr-x"), 16, 28, 344},
		[]any{alSym("stur-x"), 16, 29, -160},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("stur-x"), 16, 29, -168},
		[]any{alSym("ldr-x"), 16, 28, 360},
		[]any{alSym("stur-x"), 16, 29, -176},
		[]any{alSym("ldr-x"), 16, 28, 376},
		[]any{alSym("stur-x"), 16, 29, -184},
		[]any{alSym("ldr-x"), 16, 28, 384},
		[]any{alSym("stur-x"), 16, 29, -192},
		[]any{alSym("ldr-x"), 16, 28, 392},
		[]any{alSym("stur-x"), 16, 29, -200},
		[]any{alSym("ldr-x"), 16, 28, 208},
		[]any{alSym("stur-x"), 16, 29, -208},
		[]any{alSym("ldr-x"), 16, 28, 224},
		[]any{alSym("stur-x"), 16, 29, -216},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("stur-x"), 16, 29, -224},
		[]any{alSym("ldr-x"), 16, 28, 496},
		[]any{alSym("stur-x"), 16, 29, -240},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 17, 4056},
		[]any{alSym("stur-x"), 16, 29, -232},
		[]any{alSym("ldr-x"), 16, 17, 1960},
		[]any{alSym("str-x"), 16, 31, 0},
		[]any{alSym("ldr-x"), 16, 17, 4088},
		[]any{alSym("str-x"), 16, 31, 8},
		[]any{alSym("ldr-x"), 16, 17, 1968},
		[]any{alSym("str-x"), 16, 31, 24},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("ldr-x"), 16, 17, 64},
		[]any{alSym("str-x"), 16, 31, 16},
		[]any{alSym("ldr-x"), 16, 17, 24},
		[]any{alSym("str-x"), 16, 31, 32},
		[]any{alSym("ldr-x"), 16, 17, 32},
		[]any{alSym("str-x"), 16, 31, 40},
		[]any{alSym("ldr-x"), 16, 17, 40},
		[]any{alSym("str-x"), 16, 31, 48},
		[]any{alSym("ldr-x"), 16, 17, 48},
		[]any{alSym("str-x"), 16, 31, 56},
		[]any{alSym("ldr-x"), 16, 17, 56},
		[]any{alSym("str-x"), 16, 31, 64},
		[]any{alSym("ldr-x"), 9, 28, 208},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", ".La_try_cb_zero"},
		[]any{alSym("add-i"), 10, 9, 32},
		[]any{alSym("add-i12"), 11, 28, 15},
		[]any{alSym("add-i"), 11, 11, 1952},
		[]any{alSym("cmp-r"), 10, 11},
		[]any{alSym("bcond"), "ne", ".La_try_cb_nj"},
		[]any{alSym("add-i12"), 10, 28, 16},
		[]any{alSym("add-i"), 10, 10, 1088},
		[]any{alSym("b"), ".La_try_cb_push"},
		[]any{alSym("lbl"), ".La_try_cb_nj"},
		[]any{alSym("add-i12"), 11, 28, 17},
		[]any{alSym("cmp-r"), 10, 11},
		[]any{alSym("bcond"), "cs", "rt_err_catch_depth"},
		[]any{alSym("b"), ".La_try_cb_push"},
		[]any{alSym("lbl"), ".La_try_cb_zero"},
		[]any{alSym("add-i12"), 10, 28, 2},
		[]any{alSym("add-i"), 10, 10, 512},
		[]any{alSym("lbl"), ".La_try_cb_push"},
		[]any{alSym("str-x"), 9, 10, 0},
		[]any{alSym("str-x"), 29, 10, 8},
		[]any{alSym("mov-rr"), 16, 31},
		[]any{alSym("str-x"), 16, 10, 16},
		[]any{alSym("adr-lbl"), 16, "rt_bad_ret"},
		[]any{alSym("str-x"), 16, 10, 24},
		[]any{alSym("str-x"), 10, 28, 208},
		[]any{alSym("str-x"), 29, 28, 344},
		[]any{alSym("mov-rr"), 16, 31},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("adr-lbl"), 16, "rt_try_catch"},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("str-x"), 23, 28, 376},
		[]any{alSym("str-x"), 24, 28, 384},
		[]any{alSym("str-x"), 25, 28, 392},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("str-x"), 31, 17, 24},
		[]any{alSym("str-x"), 31, 17, 32},
		[]any{alSym("str-x"), 31, 17, 40},
		[]any{alSym("str-x"), 31, 17, 48},
		[]any{alSym("str-x"), 31, 17, 56},
		[]any{alSym("str-x"), 31, 17, 64},
		[]any{alSym("ldr-x"), 16, 28, 400},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("str-x"), 16, 17, 1968},
		[]any{alSym("sub-i12"), 16, 31, 256},
		[]any{alSym("mov-rr"), 17, 31},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "cc", ".La_try_nw"},
		[]any{alSym("movz"), 16, 0, 0},
		[]any{alSym("lbl"), ".La_try_nw"},
		[]any{alSym("ldr-x"), 17, 28, 504},
		[]any{alSym("cmp-i"), 17, 0},
		[]any{alSym("bcond"), "eq", ".La_try_fok"},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "cs", ".La_try_fok"},
		[]any{alSym("mov-rr"), 16, 17},
		[]any{alSym("lbl"), ".La_try_fok"},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("movz"), 16, 3, 0},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 0, 29, -48},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("mov-rr"), 2, 31},
		[]any{alSym("bl"), "rt_call_clo"},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -240},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 31, 0},
		[]any{alSym("str-x"), 16, 17, 1960},
		[]any{alSym("ldr-x"), 16, 31, 8},
		[]any{alSym("str-x"), 16, 17, 4088},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("str-x"), 16, 17, 1968},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("ldr-x"), 16, 31, 16},
		[]any{alSym("str-x"), 16, 17, 64},
		[]any{alSym("ldr-x"), 16, 31, 32},
		[]any{alSym("str-x"), 16, 17, 24},
		[]any{alSym("ldr-x"), 16, 31, 40},
		[]any{alSym("str-x"), 16, 17, 32},
		[]any{alSym("ldr-x"), 16, 31, 48},
		[]any{alSym("str-x"), 16, 17, 40},
		[]any{alSym("ldr-x"), 16, 31, 56},
		[]any{alSym("str-x"), 16, 17, 48},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 17, 56},
		[]any{alSym("str-x"), 31, 28, 200},
		[]any{alSym("adr-lbl"), 0, "a64_str_ok_raw"},
		[]any{alSym("movz"), 1, 2, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("b"), ".La_try_mkvec"},
		[]any{alSym("lbl"), "rt_try_catch"},
		[]any{alSym("ldr-x"), 29, 28, 344},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("ldur-x"), 20, 29, -24},
		[]any{alSym("ldur-x"), 21, 29, -32},
		[]any{alSym("ldur-x"), 22, 29, -40},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -240},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 31, 0},
		[]any{alSym("str-x"), 16, 17, 1960},
		[]any{alSym("ldr-x"), 16, 31, 8},
		[]any{alSym("str-x"), 16, 17, 4088},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("str-x"), 16, 17, 1968},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("ldr-x"), 16, 31, 16},
		[]any{alSym("str-x"), 16, 17, 64},
		[]any{alSym("ldr-x"), 16, 31, 32},
		[]any{alSym("str-x"), 16, 17, 24},
		[]any{alSym("ldr-x"), 16, 31, 40},
		[]any{alSym("str-x"), 16, 17, 32},
		[]any{alSym("ldr-x"), 16, 31, 48},
		[]any{alSym("str-x"), 16, 17, 40},
		[]any{alSym("ldr-x"), 16, 31, 56},
		[]any{alSym("str-x"), 16, 17, 48},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 17, 56},
		[]any{alSym("str-x"), 31, 28, 200},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("ldur-x"), 17, 29, -232},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "ls", ".La_try_noar"},
		[]any{alSym("mov-rr"), 0, 29},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("bl"), "rt_arena_unwind_to"},
		[]any{alSym("lbl"), ".La_try_noar"},
		[]any{alSym("adr-lbl"), 0, "a64_str_err_raw"},
		[]any{alSym("movz"), 1, 3, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("lbl"), ".La_try_mkvec"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("sub-i"), 1, 29, 56},
		[]any{alSym("bl"), "rt_b_vec"},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("ldur-x"), 20, 29, -24},
		[]any{alSym("ldur-x"), 21, 29, -32},
		[]any{alSym("ldur-x"), 22, 29, -40},
		[]any{alSym("ldur-x"), 23, 29, -64},
		[]any{alSym("ldur-x"), 24, 29, -72},
		[]any{alSym("ldur-x"), 25, 29, -80},
		[]any{alSym("ldur-d"), 8, 29, -88},
		[]any{alSym("ldur-d"), 9, 29, -96},
		[]any{alSym("ldur-d"), 10, 29, -104},
		[]any{alSym("ldur-d"), 11, 29, -112},
		[]any{alSym("ldur-d"), 12, 29, -120},
		[]any{alSym("ldur-d"), 13, 29, -128},
		[]any{alSym("ldur-d"), 14, 29, -136},
		[]any{alSym("ldur-d"), 15, 29, -144},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), ".La_try_notfn"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_bad_try"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), ".La_try_nested_err"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_sb_try"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), "rt_bad_ret"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_bad_ret"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), "rt_unwind_return"},
		[]any{alSym("ldr-x"), 9, 28, 208},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", "rt_bad_ret"},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_ur_noarena"},
		[]any{alSym("stp-pre"), 0, 9, 31, -2},
		[]any{alSym("ldr-x"), 0, 9, 8},
		[]any{alSym("mov-rr"), 1, 9},
		[]any{alSym("bl"), "rt_arena_unwind_to"},
		[]any{alSym("ldp-post"), 0, 9, 31, 2},
		[]any{alSym("lbl"), ".La_ur_noarena"},
		[]any{alSym("ldr-x"), 10, 9, 0},
		[]any{alSym("str-x"), 10, 28, 208},
		[]any{alSym("ldr-x"), 29, 9, 8},
		[]any{alSym("ldr-x"), 16, 9, 16},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldr-x"), 16, 9, 24},
		[]any{alSym("br"), 16},
	}
}

// Emit AArch64 JIT/sandbox invocation and unwind trampolines: `rt_jit_invoke_tramp` (raw + sandboxed modes
// with fuel/memory/stack isolation), `rt_sb_catch_a64`, and `rt_sb_longjmp`.
func xaBeA64TrampSbIr() any {
	return []any{
		[]any{alSym("lbl"), "rt_jit_invoke_tramp"},
		[]any{alSym("cmp-i"), 3, 0},
		[]any{alSym("bcond"), "ne", ".La_jit_sb"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("mov-rr"), 13, 1},
		[]any{alSym("mov-rr"), 12, 2},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "le", ".La_jit0_regs"},
		[]any{alSym("sub-i"), 14, 13, 8},
		[]any{alSym("cmp-i"), 14, 1024},
		[]any{alSym("bcond"), "hi", "rt_err_arity"},
		[]any{alSym("str-x"), 14, 28, 200},
		[]any{alSym("add-i"), 15, 28, 512},
		[]any{alSym("add-i"), 16, 12, 64},
		[]any{alSym("movz"), 17, 0, 0},
		[]any{alSym("lbl"), ".La_jit0_xlp"},
		[]any{alSym("cmp-r"), 17, 14},
		[]any{alSym("bcond"), "cs", ".La_jit0_regs"},
		[]any{alSym("add-r-lsl"), 0, 16, 17, 3},
		[]any{alSym("ldr-x"), 1, 0, 0},
		[]any{alSym("add-r-lsl"), 0, 15, 17, 3},
		[]any{alSym("str-x"), 1, 0, 0},
		[]any{alSym("add-i"), 17, 17, 1},
		[]any{alSym("b"), ".La_jit0_xlp"},
		[]any{alSym("lbl"), ".La_jit0_regs"},
		[]any{alSym("cmp-i"), 13, 1},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 0, 12, 0},
		[]any{alSym("cmp-i"), 13, 2},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 1, 12, 8},
		[]any{alSym("cmp-i"), 13, 3},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 2, 12, 16},
		[]any{alSym("cmp-i"), 13, 4},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 3, 12, 24},
		[]any{alSym("cmp-i"), 13, 5},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 4, 12, 32},
		[]any{alSym("cmp-i"), 13, 6},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 5, 12, 40},
		[]any{alSym("cmp-i"), 13, 7},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 6, 12, 48},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "lt", ".La_jit0_go"},
		[]any{alSym("ldr-x"), 7, 12, 56},
		[]any{alSym("lbl"), ".La_jit0_go"},
		[]any{alSym("br"), 9},
		[]any{alSym("lbl"), ".La_jit_sb"},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("cmp-sp"), 31, 16},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 336},
		[]any{alSym("movz"), 16, 6, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("stur-x"), 20, 29, -24},
		[]any{alSym("stur-x"), 21, 29, -32},
		[]any{alSym("stur-x"), 22, 29, -40},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -48},
		[]any{alSym("stur-x"), 16, 29, -56},
		[]any{alSym("stur-x"), 23, 29, -64},
		[]any{alSym("stur-x"), 24, 29, -72},
		[]any{alSym("stur-x"), 25, 29, -80},
		[]any{alSym("stur-d"), 8, 29, -88},
		[]any{alSym("stur-d"), 9, 29, -96},
		[]any{alSym("stur-d"), 10, 29, -104},
		[]any{alSym("stur-d"), 11, 29, -112},
		[]any{alSym("stur-d"), 12, 29, -120},
		[]any{alSym("stur-d"), 13, 29, -128},
		[]any{alSym("stur-d"), 14, 29, -136},
		[]any{alSym("stur-d"), 15, 29, -144},
		[]any{alSym("ldr-x"), 16, 28, 320},
		[]any{alSym("stur-x"), 16, 29, -152},
		[]any{alSym("ldr-x"), 16, 28, 344},
		[]any{alSym("stur-x"), 16, 29, -160},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("stur-x"), 16, 29, -168},
		[]any{alSym("ldr-x"), 16, 28, 360},
		[]any{alSym("stur-x"), 16, 29, -176},
		[]any{alSym("ldr-x"), 16, 28, 376},
		[]any{alSym("stur-x"), 16, 29, -184},
		[]any{alSym("ldr-x"), 16, 28, 384},
		[]any{alSym("stur-x"), 16, 29, -192},
		[]any{alSym("ldr-x"), 16, 28, 392},
		[]any{alSym("stur-x"), 16, 29, -200},
		[]any{alSym("ldr-x"), 16, 28, 208},
		[]any{alSym("stur-x"), 16, 29, -208},
		[]any{alSym("ldr-x"), 16, 28, 224},
		[]any{alSym("stur-x"), 16, 29, -216},
		[]any{alSym("ldr-x"), 16, 28, 496},
		[]any{alSym("stur-x"), 16, 29, -224},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("stur-x"), 16, 29, -232},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("stur-x"), 16, 29, -240},
		[]any{alSym("ldr-x"), 16, 28, 368},
		[]any{alSym("stur-x"), 16, 29, -248},
		[]any{alSym("str-x"), 0, 31, 0},
		[]any{alSym("str-x"), 1, 31, 8},
		[]any{alSym("str-x"), 2, 31, 16},
		[]any{alSym("str-x"), 3, 31, 24},
		[]any{alSym("ldr-x"), 16, 28, 408},
		[]any{alSym("str-x"), 16, 31, 32},
		[]any{alSym("ldr-x"), 16, 28, 416},
		[]any{alSym("str-x"), 16, 31, 40},
		[]any{alSym("ldr-x"), 16, 28, 424},
		[]any{alSym("str-x"), 16, 31, 48},
		[]any{alSym("str-x"), 4, 31, 56},
		[]any{alSym("str-x"), 5, 31, 64},
		[]any{alSym("str-x"), 6, 31, 72},
		[]any{alSym("ldr-x"), 9, 28, 208},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", ".La_jit_cb_zero"},
		[]any{alSym("add-i"), 10, 9, 32},
		[]any{alSym("add-i12"), 11, 28, 15},
		[]any{alSym("add-i"), 11, 11, 1952},
		[]any{alSym("cmp-r"), 10, 11},
		[]any{alSym("bcond"), "cs", "rt_err_catch_depth"},
		[]any{alSym("b"), ".La_jit_cb_push"},
		[]any{alSym("lbl"), ".La_jit_cb_zero"},
		[]any{alSym("add-i12"), 10, 28, 2},
		[]any{alSym("add-i"), 10, 10, 512},
		[]any{alSym("lbl"), ".La_jit_cb_push"},
		[]any{alSym("str-x"), 9, 10, 0},
		[]any{alSym("str-x"), 29, 10, 8},
		[]any{alSym("mov-rr"), 16, 31},
		[]any{alSym("str-x"), 16, 10, 16},
		[]any{alSym("adr-lbl"), 16, "rt_bad_ret"},
		[]any{alSym("str-x"), 16, 10, 24},
		[]any{alSym("str-x"), 10, 28, 208},
		[]any{alSym("str-x"), 29, 28, 344},
		[]any{alSym("mov-rr"), 16, 31},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("adr-lbl"), 16, "rt_sb_catch_a64"},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("str-x"), 23, 28, 376},
		[]any{alSym("str-x"), 24, 28, 384},
		[]any{alSym("str-x"), 25, 28, 392},
		[]any{alSym("ldr-x"), 16, 31, 56},
		[]any{alSym("str-x"), 16, 28, 328},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 28, 336},
		[]any{alSym("ldr-x"), 16, 31, 72},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("cmp-i"), 16, 2},
		[]any{alSym("bcond"), "ne", ".La_jit_no_m2"},
		[]any{alSym("str-x"), 27, 28, 408},
		[]any{alSym("str-x"), 26, 28, 368},
		[]any{alSym("str-x"), 31, 28, 416},
		[]any{alSym("str-x"), 31, 28, 424},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("add-r"), 17, 27, 16},
		[]any{alSym("cmp-r"), 17, 27},
		[]any{alSym("bcond"), "cc", ".La_jit_no_m2"},
		[]any{alSym("cmp-r"), 17, 26},
		[]any{alSym("bcond"), "cs", ".La_jit_no_m2"},
		[]any{alSym("mov-rr"), 26, 17},
		[]any{alSym("lbl"), ".La_jit_no_m2"},
		[]any{alSym("ldr-x"), 9, 31, 0},
		[]any{alSym("ldr-x"), 13, 31, 8},
		[]any{alSym("ldr-x"), 12, 31, 16},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4032},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_jit_nosbstk"},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("movz"), 17, 65520, 0},
		[]any{alSym("movk"), 17, 253, 1},
		[]any{alSym("add-r"), 16, 16, 17},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("b"), ".La_jit_stk_ok"},
		[]any{alSym("lbl"), ".La_jit_nosbstk"},
		[]any{alSym("mov-rr"), 16, 31},
		[]any{alSym("sub-i12"), 16, 16, 256},
		[]any{alSym("cmp-sp"), 31, 16},
		[]any{alSym("bcond"), "hi", ".La_jit_nw"},
		[]any{alSym("movz"), 16, 0, 0},
		[]any{alSym("lbl"), ".La_jit_nw"},
		[]any{alSym("ldr-x"), 17, 28, 504},
		[]any{alSym("cmp-i"), 17, 0},
		[]any{alSym("bcond"), "eq", ".La_jit_set_sg"},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "ls", ".La_jit_stk_ok"},
		[]any{alSym("lbl"), ".La_jit_set_sg"},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("lbl"), ".La_jit_stk_ok"},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "le", ".La_jit_regs"},
		[]any{alSym("sub-i"), 14, 13, 8},
		[]any{alSym("cmp-i"), 14, 1024},
		[]any{alSym("bcond"), "hi", "rt_err_arity"},
		[]any{alSym("str-x"), 14, 28, 200},
		[]any{alSym("add-i"), 15, 28, 512},
		[]any{alSym("add-i"), 16, 12, 64},
		[]any{alSym("movz"), 17, 0, 0},
		[]any{alSym("lbl"), ".La_jit_xlp"},
		[]any{alSym("cmp-r"), 17, 14},
		[]any{alSym("bcond"), "cs", ".La_jit_regs"},
		[]any{alSym("add-r-lsl"), 0, 16, 17, 3},
		[]any{alSym("ldr-x"), 1, 0, 0},
		[]any{alSym("add-r-lsl"), 0, 15, 17, 3},
		[]any{alSym("str-x"), 1, 0, 0},
		[]any{alSym("add-i"), 17, 17, 1},
		[]any{alSym("b"), ".La_jit_xlp"},
		[]any{alSym("lbl"), ".La_jit_regs"},
		[]any{alSym("cmp-i"), 13, 1},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 0, 12, 0},
		[]any{alSym("cmp-i"), 13, 2},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 1, 12, 8},
		[]any{alSym("cmp-i"), 13, 3},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 2, 12, 16},
		[]any{alSym("cmp-i"), 13, 4},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 3, 12, 24},
		[]any{alSym("cmp-i"), 13, 5},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 4, 12, 32},
		[]any{alSym("cmp-i"), 13, 6},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 5, 12, 40},
		[]any{alSym("cmp-i"), 13, 7},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 6, 12, 48},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "lt", ".La_jit_go"},
		[]any{alSym("ldr-x"), 7, 12, 56},
		[]any{alSym("lbl"), ".La_jit_go"},
		[]any{alSym("blr"), 9},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("cmp-i"), 16, 2},
		[]any{alSym("bcond"), "ne", ".La_jit_n2"},
		[]any{alSym("ldr-x"), 16, 28, 368},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_jit_n2"},
		[]any{alSym("mov-rr"), 26, 16},
		[]any{alSym("lbl"), ".La_jit_n2"},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("ldur-x"), 16, 29, -232},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -248},
		[]any{alSym("str-x"), 16, 28, 368},
		[]any{alSym("str-x"), 31, 28, 200},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("ldur-x"), 17, 29, -240},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "ls", ".La_jit_noar1"},
		[]any{alSym("ldur-x"), 0, 29, -240},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("bl"), "rt_arena_unwind_to_depth"},
		[]any{alSym("lbl"), ".La_jit_noar1"},
		[]any{alSym("adr-lbl"), 0, "a64_str_ok_raw"},
		[]any{alSym("movz"), 1, 2, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("b"), ".La_jit_mkvec"},
		[]any{alSym("lbl"), "rt_sb_catch_a64"},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("cmp-i"), 16, 2},
		[]any{alSym("bcond"), "ne", ".La_jit_c2"},
		[]any{alSym("ldr-x"), 16, 28, 368},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_jit_c2"},
		[]any{alSym("mov-rr"), 26, 16},
		[]any{alSym("lbl"), ".La_jit_c2"},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("ldur-x"), 16, 29, -232},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -248},
		[]any{alSym("str-x"), 16, 28, 368},
		[]any{alSym("str-x"), 31, 28, 200},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("ldur-x"), 17, 29, -240},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "ls", ".La_jit_noar2"},
		[]any{alSym("ldur-x"), 0, 29, -240},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("bl"), "rt_arena_unwind_to_depth"},
		[]any{alSym("lbl"), ".La_jit_noar2"},
		[]any{alSym("adr-lbl"), 0, "a64_str_err_raw"},
		[]any{alSym("movz"), 1, 3, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("lbl"), ".La_jit_mkvec"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("sub-i"), 1, 29, 56},
		[]any{alSym("bl"), "rt_b_vec"},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("ldur-x"), 20, 29, -24},
		[]any{alSym("ldur-x"), 21, 29, -32},
		[]any{alSym("ldur-x"), 22, 29, -40},
		[]any{alSym("ldur-x"), 23, 29, -64},
		[]any{alSym("ldur-x"), 24, 29, -72},
		[]any{alSym("ldur-x"), 25, 29, -80},
		[]any{alSym("ldur-d"), 8, 29, -88},
		[]any{alSym("ldur-d"), 9, 29, -96},
		[]any{alSym("ldur-d"), 10, 29, -104},
		[]any{alSym("ldur-d"), 11, 29, -112},
		[]any{alSym("ldur-d"), 12, 29, -120},
		[]any{alSym("ldur-d"), 13, 29, -128},
		[]any{alSym("ldur-d"), 14, 29, -136},
		[]any{alSym("ldur-d"), 15, 29, -144},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_sb_longjmp"},
		[]any{alSym("ldr-x"), 29, 28, 344},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("ldr-x"), 23, 28, 376},
		[]any{alSym("ldr-x"), 24, 28, 384},
		[]any{alSym("ldr-x"), 25, 28, 392},
		[]any{alSym("ldr-x"), 16, 28, 360},
		[]any{alSym("br"), 16},
		[]any{alSym("lbl"), "rt_sha256_blocks_shani"},
		[]any{alSym("ret")},
	}
}

// Concatenate all hand-written AArch64 startup, GC, closure, thread, try/catch, and sandbox trampolines.
func xaBeA64TrampolineIr() any {
	return xaAppendFast(
		xaBeA64TrampStartIr(),
		xaAppendFast(xaBeA64TrampCoreIr(), xaAppendFast(xaBeA64TrampTryIr(), xaBeA64TrampSbIr())),
	)
}

// Pure AArch64 initializer helpers (syms, bigs, quotes) without x86 codegen
// Emit startup code interning every static symbol literal via `rt_intern_buf` into its `xsym_*` global.
func xaBeA64InitSymsLoop(symord any, cmod any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		slbl := xaObjSym("xsym_", sid, cmod)
		nlbl := xaObjSym("xsymn_", sid, cmod)
		__th_1 := acc
		__th_2 := alCons([]any{alSym("adr-lbl"), 0, nlbl}, __th_1)
		__th_3 := xaBeA64EmitImm64Onto(1, alLen(nm), __th_2)
		__th_4 := alCons([]any{alSym("bl"), "rt_intern_buf"}, __th_3)
		__th_5 := alCons([]any{alSym("adr-lbl"), 16, slbl}, __th_4)
		__th_6 := alCons([]any{alSym("str-x"), 0, 16, 0}, __th_5)
		return xaBeA64InitSymsLoop(alTail(symord), cmod, __th_6)
	}
}

// Emit startup code parsing every static bigint decimal literal via `rt_cstr_to_num` into its `xbig_*` global.
func xaBeA64InitBigsLoop(bigord any, cmod any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		blbl := xaObjSym("xbig_", bid, cmod)
		nlbl := xaObjSym("xbign_", bid, cmod)
		__th_1 := acc
		__th_2 := alCons([]any{alSym("adr-lbl"), 0, nlbl}, __th_1)
		__th_3 := xaBeA64EmitImm64Onto(1, alLen(dec), __th_2)
		__th_4 := alCons([]any{alSym("bl"), "rt_cstr_to_num"}, __th_3)
		__th_5 := alCons([]any{alSym("adr-lbl"), 16, blbl}, __th_4)
		__th_6 := alCons([]any{alSym("str-x"), 0, 16, 0}, __th_5)
		return xaBeA64InitBigsLoop(alTail(bigord), cmod, __th_6)
	}
}

// Split a quoted list into reversed head elements and tail (stopping before `__xa_vec_lit`/`__xa_map_lit` markers).
func xaBeA64QListSplit(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return alCons(acc, xs)
	} else if (symbolp(alHead(xs)) &&
		(alEqual(alStr(alHead(xs)), "__xa_vec_lit") || alEqual(alStr(alHead(xs)), "__xa_map_lit"))) {
		return alCons(acc, xs)
	} else {
		return xaBeA64QListSplit(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Return `2^64` as an f64 constant for pure-Lisp IEEE-754 exponent scaling.
func xaBeA64F64Two64() any {
	return (f64(4294967296) * f64(4294967296))
}

// Multiply an f64 by `2^k` in 64-bit and 1-bit steps without relying on C `libm` `ldexp`.
func xaBeA64F64Ldexp(x any, k any) any {
	if (k == 0) {
		return x
	} else if (k >= 64) {
		return xaBeA64F64Ldexp((x * xaBeA64F64Two64()), alWrap((k - 64)))
	} else if (k >= 1) {
		return xaBeA64F64Ldexp((x * f64(2)), alWrap((k - 1)))
	} else if (k <= -64) {
		return xaBeA64F64Ldexp((x / xaBeA64F64Two64()), alWrap((k + 64)))
	} else {
		return xaBeA64F64Ldexp((x / f64(2)), alWrap((k + 1)))
	}
}

// Normalize a positive normal f64 into `[2^52, 2^53)` while tracking its biased IEEE-754 exponent.
func xaBeA64F64ScaleStep(ax any, e any, lo any, hi any) any {
	if (ax < lo) {
		return xaBeA64F64ScaleStep((ax * f64(2)), alWrap((e - 1)), lo, hi)
	} else if (!(ax < hi)) {
		return xaBeA64F64ScaleStep((ax / f64(2)), alWrap((e + 1)), lo, hi)
	} else {
		return alCons(ax, e)
	}
}

// Pure-Lisp IEEE-754 binary64 serializer converting an f64 (including NaN, ±inf, -0.0, subnormals) to signed i64 bits.
func xaBeA64F64ToBits(x any) any {
	if (!(x == x)) {
		return 9221120237041090560
	} else if (x == f64("inf")) {
		return 9218868437227405312
	} else if (x == f64("-inf")) {
		return -4503599627370496
	} else if (x == f64(0)) {
		if ((f64(1) / x) < f64(0)) {
			return xaBeA64U64ToI64(alBigInt("9223372036854775808"))
		} else {
			return 0
		}
	} else {
		sign := func() any { if (x < f64(0)) { return 1 }; return 0 }()
		ax := func() any { if (sign == 1) { return (x * f64(-1)) }; return x }()
		p52 := 4503599627370496
		minNorm := xaBeA64F64Ldexp(f64(1), -1022)
		signBit := func() any { if (sign == 1) { return alBigInt("9223372036854775808") }; return 0 }()
		if (ax < minNorm) {
			return xaBeA64U64ToI64((signBit + f64ToInt(xaBeA64F64Ldexp(ax, 1074))))
		} else {
			lo := f64(p52)
			hi := f64((p52 * 2))
			sc := xaBeA64F64ScaleStep(ax, 1075, lo, hi)
			mant := f64ToInt(alHead(sc))
			exp := alTail(sc)
			frac := (mant - p52)
			return xaBeA64U64ToI64((signBit + ((exp * p52) + frac)))
		}
	}
}

// Emit startup code evaluating each element of a quoted vector into reverse-ordered GC slots.
func xaBeA64QInitVecLoop(elems any, slot any, subSlot any, maxSlot any, cmod any, acc any) any {
	if (elems == nil) {
		return []any{maxSlot, cmod, acc}
	} else {
		r0 := xaBeA64InitQval(alHead(elems), subSlot, maxSlot, cmod, acc)
		m1 := nth(0, r0)
		cm1 := nth(1, r0)
		a1 := nth(2, r0)
		off := xaBeA64GcSlotOff(slot)
		a2 := xaBeA64EmitStoreOffOnto(alSym("x"), 0, 29, off, 17, a1)
		return xaBeA64QInitVecLoop(alTail(elems), alWrap((slot - 1)), subSlot, m1, cm1, a2)
	}
}

// Emit startup code building a quoted cons list right-to-left via `rt_b_cons` with GC-rooted tail.
func xaBeA64QInitListLoop(revs any, stail any, slot any, maxSlot any, cmod any, acc any) any {
	if (revs == nil) {
		return []any{maxSlot, cmod, acc}
	} else {
		r0 := xaBeA64InitQval(alHead(revs), slot, maxSlot, cmod, acc)
		m1 := nth(0, r0)
		cm1 := nth(1, r0)
		a1 := nth(2, r0)
		toff := xaBeA64GcSlotOff(stail)
		a2 := xaBeA64EmitLoadOffOnto(alSym("x"), 1, 29, toff, 17, a1)
		a3 := alCons([]any{alSym("bl"), "rt_b_cons"}, a2)
		if (alTail(revs) == nil) {
			return []any{m1, cm1, a3}
		} else {
			a4 := xaBeA64EmitStoreOffOnto(alSym("x"), 0, 29, toff, 17, a3)
			return xaBeA64QInitListLoop(alTail(revs), stail, slot, m1, cm1, a4)
		}
	}
}

// Emit startup code constructing a quoted map literal from its pair alist via `rt_b_map_from_pairs`.
func xaBeA64InitQmap(qv any, nextSlot any, maxSlot any, cmod any, acc any) any {
	r0 := xaBeA64InitQval(alTail(qv), nextSlot, maxSlot, cmod, acc)
	return []any{nth(0, r0), nth(1, r0), alCons([]any{alSym("bl"), "rt_b_map_from_pairs"}, nth(2, r0))}
}

// Emit startup code constructing a quoted proper or dotted list in GC-rooted initializer slots.
func xaBeA64InitQlist(qv any, nextSlot any, maxSlot any, cmod any, acc any) any {
	sp := xaBeA64QListSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	m0 := xaBeA64Max2(maxSlot, alWrap((nextSlot + 1)))
	rt := xaBeA64InitQval(tail, alWrap((nextSlot + 1)), m0, cmod, acc)
	toff := xaBeA64GcSlotOff(nextSlot)
	a1 := xaBeA64EmitStoreOffOnto(alSym("x"), 0, 29, toff, 17, nth(2, rt))
	return xaBeA64QInitListLoop(revs, nextSlot, alWrap((nextSlot + 1)), nth(0, rt), nth(1, rt), a1)
}

// Emit pure AArch64 startup IR materializing any quoted datum (nil, f64, fixnum/bigint, string, sym, vec, map, pair).
func xaBeA64InitQval(qv any, nextSlot any, maxSlot any, cmod any, acc any) any {
	if (qv == nil) {
		return []any{maxSlot, cmod, alCons([]any{alSym("movz"), 0, 7, 0}, acc)}
	} else if f64p(qv) {
		bits := xaBeA64F64ToBits(qv)
		lp := xaCmodNextId(cmod)
		cm0 := alTail(lp)
		lbl := xaObjSym("xba_df64_", alHead(lp), cm0)
		cm1 := func() any {
			__th_1 := cm0
			__th_2 := xaCmodEmitData([]any{50}, __th_1)
			__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
			__th_4 := xaCmodEmitData([]any{46, 4312}, __th_3)
			return xaCmodEmitData([]any{46, bits}, __th_4)
		}()
		a1 := alCons([]any{alSym("add-i"), 0, 0, 5}, alCons([]any{alSym("adr-lbl"), 0, lbl}, acc))
		return []any{maxSlot, cm1, a1}
	} else if numberp(qv) {
		if alTruthy(xaBeA64FixnumFits(qv)) {
			return []any{maxSlot, cmod, xaBeA64EmitImm64Onto(0, (qv * 8), acc)}
		} else {
			pr := xaCmodInternBig(numberToString(qv), cmod)
			cm1 := alTail(pr)
			lbl := xaObjSym("xbig_", alHead(pr), cm1)
			a1 := alCons([]any{alSym("ldr-x"), 0, 0, 0}, alCons([]any{alSym("adr-lbl"), 0, lbl}, acc))
			return []any{maxSlot, cm1, a1}
		}
	} else if stringp(qv) {
		if (alLen(qv) == 0) {
			return []any{
				maxSlot,
				cmod,
				alCons([]any{alSym("ldr-x"), 0, 0, 0}, alCons([]any{alSym("adr-lbl"), 0, "rt_val_empty_str"}, acc)),
			}
		} else {
			pr := xaCmodInternStr(qv, cmod)
			cm1 := alTail(pr)
			lbl := xaObjSym("xstr_", alHead(pr), cm1)
			a1 := alCons([]any{alSym("add-i"), 0, 0, 2}, alCons([]any{alSym("adr-lbl"), 0, lbl}, acc))
			return []any{maxSlot, cm1, a1}
		}
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		if alEqual(low, "t") {
			return []any{
				maxSlot,
				cmod,
				alCons([]any{alSym("ldr-x"), 0, 0, 0}, alCons([]any{alSym("adr-lbl"), 0, "rt_val_t"}, acc)),
			}
		} else {
			pr := xaCmodInternSym(low, cmod)
			cm1 := alTail(pr)
			lbl := xaObjSym("xsym_", alHead(pr), cm1)
			a1 := alCons([]any{alSym("ldr-x"), 0, 0, 0}, alCons([]any{alSym("adr-lbl"), 0, lbl}, acc))
			return []any{maxSlot, cm1, a1}
		}
	} else if (!pairp(qv)) {
		panic(alCat("Unsupported A64 quoted literal: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		elems := alTail(qv)
		n := xaListLen(elems)
		if (n == 0) {
			return []any{
				maxSlot,
				cmod,
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_1)
					__th_3 := alCons([]any{alSym("movz"), 1, 0, 0}, __th_2)
					return alCons([]any{alSym("bl"), "rt_b_vec"}, __th_3)
				}(),
			}
		} else {
			subSlot := alWrap((nextSlot + n))
			topsl := alWrap((subSlot - 1))
			m1 := xaBeA64Max2(maxSlot, subSlot)
			rv := xaBeA64QInitVecLoop(elems, topsl, subSlot, m1, cmod, acc)
			toff := xaBeA64GcSlotOff(topsl)
			__th_1 := rv
			__th_2 := nth(2, __th_1)
			__th_3 := xaBeA64EmitImm64Onto(0, n, __th_2)
			__th_4 := xaBeA64EmitAddOffOnto(1, 29, toff, 17, __th_3)
			__th_5 := alCons([]any{alSym("bl"), "rt_b_vec"}, __th_4)
			return []any{nth(0, rv), nth(1, rv), __th_5}
		}
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		return xaBeA64InitQmap(qv, nextSlot, maxSlot, cmod, acc)
	} else {
		return xaBeA64InitQlist(qv, nextSlot, maxSlot, cmod, acc)
	}
}

// Emit startup code initializing every `xq_*` quoted constant global while tracking peak GC slot depth.
func xaBeA64InitQuotesLoop(quos any, maxSlot any, cmod any, acc any) any {
	if (quos == nil) {
		return []any{maxSlot, cmod, acc}
	} else {
		ent := alHead(quos)
		qid := alHead(ent)
		qv := alTail(ent)
		r0 := xaBeA64InitQval(qv, 0, maxSlot, cmod, acc)
		m1 := nth(0, r0)
		cm1 := nth(1, r0)
		qlbl := xaObjSym("xq_", qid, cm1)
		__th_1 := alCons([]any{alSym("adr-lbl"), 16, qlbl}, nth(2, r0))
		__th_2 := alCons([]any{alSym("str-x"), 0, 16, 0}, __th_1)
		return xaBeA64InitQuotesLoop(alTail(quos), m1, cm1, __th_2)
	}
}

// Synthesize module init IR under `initlbl` (counted GC frame, symbol/bigint/quote init, optional sandbox guard);
// for XAO units, split `top-fn` invocation into `xa_top_<objid>` so the linker freezes all units' constants first.
func xaBeA64InitProgramIrAs(initlbl any, allowskip any, cmod any, topFn any, fnLblMap any) any {
	qr := xaBeA64InitQuotesLoop(reverse(xaCmodXcmquos(cmod)), 0, cmod, nil)
	nq0 := nth(0, qr)
	cmod1 := nth(1, qr)
	quocodeRev := nth(2, qr)
	nslots := func() any { if (alMod(alWrap((1 + nq0)), 2) == 1) { return alWrap((nq0 + 1)) }; return nq0 }()
	totBelow := alWrap((8 * alWrap((1 + nslots))))
	sbP := xaCmodSandboxP(cmod1)
	_sbFchk := func() any { if (alTruthy(sbP) && (totBelow > 32768)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	symbigRev := func() any {
		__th_1 := nil
		__th_2 := xaBeA64InitSymsLoop(reverse(xaCmodXcmsymord(cmod1)), cmod1, __th_1)
		return xaBeA64InitBigsLoop(reverse(xaCmodXcmbigord(cmod1)), cmod1, __th_2)
	}()
	st0 := []any{nil, nil, cmod1}
	st0a := xaBeA64Emit([]any{alSym("lbl"), initlbl}, st0)
	st0b := func() any {
		if alTruthy(sbP) {
			__th_1 := st0a
			__th_2 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 28, 504}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("cmp-sp"), 31, 16}, __th_2)
			__th_4 := xaBeA64Emit([]any{alSym("bcond"), "ls", "rt_sb_stack_err"}, __th_3)
			return xaBeA64EmitSbFuel(__th_4)
		} else {
			return st0a
		}
	}()
	st1 := func() any {
		__th_1 := st0b
		__th_2 := xaBeA64Emit([]any{alSym("stp-pre"), 29, 30, 31, -2}, __th_1)
		__th_3 := xaBeA64Emit([]any{alSym("mov-rr"), 29, 31}, __th_2)
		__th_4 := xaBeA64SubSp(totBelow, __th_3)
		__th_5 := xaBeA64EmitImm64(16, nslots, __th_4)
		__th_6 := xaBeA64Emit([]any{alSym("stur-x"), 16, 29, -8}, __th_5)
		__th_7 := xaBeA64Emit([]any{alSym("movz"), 16, 7, 0}, __th_6)
		return xaBeA64InitNilSlotsLoop(0, nslots, __th_7)
	}()
	st2 := []any{
		xaRevPrepend(reverse(quocodeRev), xaRevPrepend(reverse(symbigRev), nth(0, st1))),
		nil,
		cmod1,
	}
	splitXao := alAnd(
		allowskip,
		func() any {
			return ((sbP == nil) && (!(alEqual(initlbl, "xa_init_program"))))
		},
	)
	hasTop := ((!(xaCmodXcmtops(cmod1) == nil)) || ((!(fnLblMap == nil)) && alHas(fnLblMap, topFn)))
	skipLbl := func() any { if alEqual(alLen(xaCmodXcmobjpfx(cmod1)), 0) { return ".La_skip_top" }; return alCat(".La_skip_top_", xaCmodXcmobjpfx(cmod1)) }()
	st4 := func() any {
		if alTruthy(splitXao) {
			stEnd := func() any {
				__th_1 := st2
				__th_2 := xaBeA64Emit([]any{alSym("mov-rr"), 31, 29}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("ldp-post"), 29, 30, 31, 2}, __th_2)
				return xaBeA64Emit([]any{alSym("ret")}, __th_3)
			}()
			if alTruthy(hasTop) {
				__th_1 := stEnd
				__th_2 := xaBeA64Emit([]any{alSym("lbl"), alCat("xa_top_", xaCmodXcmobjpfx(cmod1))}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("stp-pre"), 29, 30, 31, -2}, __th_2)
				__th_4 := xaBeA64Emit([]any{alSym("mov-rr"), 29, 31}, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("movz"), 16, 0, 0}, __th_5)
				__th_7 := xaBeA64Emit([]any{alSym("stur-x"), 16, 29, -8}, __th_6)
				__th_8 := xaBeA64Emit([]any{alSym("adr-lbl"), 16, "rt_opt_sbworker"}, __th_7)
				__th_9 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 16, 0}, __th_8)
				__th_10 := xaBeA64Emit([]any{alSym("cmp-i"), 16, 0}, __th_9)
				__th_11 := xaBeA64Emit([]any{alSym("bcond"), "ne", skipLbl}, __th_10)
				__th_12 := xaBeA64Emit([]any{alSym("bl"), xaBeA64FnLbl(topFn, fnLblMap)}, __th_11)
				__th_13 := xaBeA64Emit([]any{alSym("lbl"), skipLbl}, __th_12)
				__th_14 := xaBeA64Emit([]any{alSym("mov-rr"), 31, 29}, __th_13)
				__th_15 := xaBeA64Emit([]any{alSym("ldp-post"), 29, 30, 31, 2}, __th_14)
				return xaBeA64Emit([]any{alSym("ret")}, __th_15)
			} else {
				return stEnd
			}
		} else {
			st2b := func() any { if (alTruthy(allowskip) && (sbP == nil) && alEqual(initlbl, "xa_init_program")) { return xaBeA64Emit([]any{alSym("bl"), "rt_freeze_const_globals"}, st2) }; return st2 }()
			st3 := func() any {
				if alTruthy(hasTop) {
					if (alTruthy(allowskip) && (sbP == nil)) {
						__th_1 := st2b
						__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), 16, "rt_opt_sbworker"}, __th_1)
						__th_3 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 16, 0}, __th_2)
						__th_4 := xaBeA64Emit([]any{alSym("cmp-i"), 16, 0}, __th_3)
						__th_5 := xaBeA64Emit([]any{alSym("bcond"), "ne", skipLbl}, __th_4)
						__th_6 := xaBeA64Emit([]any{alSym("bl"), xaBeA64FnLbl(topFn, fnLblMap)}, __th_5)
						return xaBeA64Emit([]any{alSym("lbl"), skipLbl}, __th_6)
					} else {
						return xaBeA64Emit([]any{alSym("bl"), xaBeA64FnLbl(topFn, fnLblMap)}, st2b)
					}
				} else {
					return st2b
				}
			}()
			__th_1 := st3
			__th_2 := xaBeA64Emit([]any{alSym("mov-rr"), 31, 29}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("ldp-post"), 29, 30, 31, 2}, __th_2)
			return xaBeA64Emit([]any{alSym("ret")}, __th_3)
		}
	}()
	return alCons(cmod1, reverse(nth(0, st4)))
}

// Synthesize the standard `xa_init_program` initializer with sandbox-worker top-level skip enabled.
func xaBeA64InitProgramIr(cmod any, topFn any, fnLblMap any) any {
	return xaBeA64InitProgramIrAs("xa_init_program", true, cmod, topFn, fnLblMap)
}

// Demand-driven runtime call-graph shaker: keeps only rt-mod functions reachable from
// user-lmod + extra-roots + core GC/error/string/symbol runtime routines.
// Resolve a `h.clo.new` target (including `__xa_b_*` builtins) into its runtime function and closure labels for shaking.
func xaBeA64ShakeAddCloRef(cname any, acc any) any {
	subnm := func() any { if ((alLen(cname) >= 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return alSub(cname, 7, alLen(cname)) }; return cname }()
	bi := xaBuiltinInfo(subnm)
	if (bi == nil) {
		return alCons(cname, acc)
	} else {
		return alCons(nth(1, bi), alCons(nth(2, bi), acc))
	}
}

// Extract all runtime symbol references implied by one AIR instruction (calls, closures, allocs, traps, ryu).
func xaBeA64ShakeFnRefsInst(ins any, acc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
		cn := xaAirVCalleeName(args)
		if alEqual(cn, "rt_f64_to_str_raw") {
			return alCons("rt_ryu_format", alCons(cn, acc))
		} else {
			return alCons(cn, acc)
		}
	} else if alEqual(op, "l.sym.addr") {
		return alCons(alStr(xaAirVOpArg1(nth(0, args))), acc)
	} else if alEqual(op, "h.clo.new") {
		acc1 := func() any { if (xaListLen(args) > 1) { return alCons("rt_alloc_clo", acc) }; return acc }()
		return xaBeA64ShakeAddCloRef(xaAirVCalleeName(args), acc1)
	} else if alEqual(op, "h.const") {
		if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			return alCons(alStr(xaAirVOpArg1(alHead(args))), acc)
		} else {
			return acc
		}
	} else if alEqual(op, "h.arena.enter") {
		return alCons("rt_arena_enter", acc)
	} else if alEqual(op, "h.arena.exit") {
		return alCons("rt_arena_exit", alCons("rt_arena_exit_mv", acc))
	} else if alEqual(op, "h.catch.enter") {
		return alCons("rt_err_catch_depth", acc)
	} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return alCons("rt_call_clo", acc)
	} else if (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill")) {
		return alCons("rt_alloc", alCons("rt_alloc_slow", alCons("rt_rem_slot", acc)))
	} else if alEqual(op, "l.store.wb") {
		return alCons("rt_rem_slot", acc)
	} else if (alEqual(op, "l.sdiv") ||
		alEqual(op, "l.udiv") ||
		alEqual(op, "l.srem") ||
		alEqual(op, "l.urem")) {
		return alCons("rt_div_zero", acc)
	} else {
		return acc
	}
}

// Extract all runtime symbol references implied by one AIR terminator (tailcalls, catch-ret, traps, unreachable).
func xaBeA64ShakeFnRefsTerm(tm any, acc any) any {
	if (tm == nil) {
		return acc
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")) {
			cn := xaAirVCalleeName(args)
			if alEqual(cn, "rt_f64_to_str_raw") {
				return alCons("rt_ryu_format", alCons(cn, acc))
			} else {
				return alCons(cn, acc)
			}
		} else if alEqual(op, "tailcall.clo") {
			return alCons("rt_call_clo", acc)
		} else if alEqual(op, "h.catch-ret") {
			return alCons("rt_arena_unwind_to", alCons("rt_unwind_return", acc))
		} else if alEqual(op, "trap") {
			if pairp(args) {
				kind := alStr(xaAirVOpArg1(alHead(args)))
				return alCons(func() any { if alEqual(kind, "user") { return "rt_b_error" }; return xaBeA64TrapLabel(kind) }(), acc)
			} else {
				return acc
			}
		} else if alEqual(op, "unreachable") {
			return alCons("rt_err_type", acc)
		} else {
			return acc
		}
	}
}

// Scan all instructions in a block and accumulate referenced runtime symbols.
func xaBeA64ShakeScanInsts(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeA64ShakeScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaBeA64ShakeFnRefsInst(xaAirVInstAt(insts, i), acc),
		)
	}
}

// Scan all blocks and terminators of a function to gather outgoing runtime symbol references.
func xaBeA64ShakeScanBlks(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		__th_1 := acc
		__th_2 := xaBeA64ShakeScanInsts(insts, 0, xaAirVNinsts(insts), __th_1)
		__th_3 := xaBeA64ShakeFnRefsTerm(xaAirBlkTerm(blk), __th_2)
		return xaBeA64ShakeScanBlks(blks, alWrap((i + 1)), n, __th_3)
	}
}

// Collect all runtime symbol references across every function in a module.
func xaBeA64ShakeScanModFns(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaBeA64ShakeScanModFns(
			alTail(fns),
			xaBeA64ShakeScanBlks(
				xaAirFnBlocks(alHead(fns)),
				0,
				xaAirVNblks(xaAirFnBlocks(alHead(fns))),
				acc,
			),
		)
	}
}

// Map each `(entry ...)` alias of a runtime function back to its canonical function name.
func xaBeA64ShakeRegAliases(aliases any, canon any, aliasM any) any {
	if (aliases == nil) {
		return aliasM
	} else {
		return xaBeA64ShakeRegAliases(alTail(aliases), canon, alPut(aliasM, alHead(aliases), canon))
	}
}

// Index runtime functions by name and entry alias, and collect all `rt_err_*` handlers as permanent roots.
func xaBeA64ShakeBuildRtMaps(fns any, fnM any, aliasM any, alwaysAcc any) any {
	if (fns == nil) {
		return []any{fnM, aliasM, alwaysAcc}
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		aliases := xaBeA64FnEntryAliases(xaAirFnAttrs(fn), nil)
		fnM1 := alPut(fnM, nm, fn)
		aliasM1 := xaBeA64ShakeRegAliases(aliases, nm, alPut(aliasM, nm, nm))
		alw1 := func() any { if ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) { return alCons(nm, alwaysAcc) }; return alwaysAcc }()
		return xaBeA64ShakeBuildRtMaps(alTail(fns), fnM1, aliasM1, alw1)
	}
}

// BFS/worklist reachability closure over runtime functions starting from user/core/extra roots.
func xaBeA64ShakeWorklist(wl any, visited any, aliasM any, fnM any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		cname := func() any { if stringp(sym) { return alGet(aliasM, sym) }; return nil }()
		if (cname == nil) {
			return xaBeA64ShakeWorklist(rest, visited, aliasM, fnM)
		} else if alHas(visited, cname) {
			return xaBeA64ShakeWorklist(rest, visited, aliasM, fnM)
		} else {
			visited1 := alPut(visited, cname, true)
			fn := alGet(fnM, cname)
			blks := func() any { if (fn == nil) { return nil }; return xaAirFnBlocks(fn) }()
			refs := func() any { if (blks == nil) { return nil }; return xaBeA64ShakeScanBlks(blks, 0, xaAirVNblks(blks), nil) }()
			return xaBeA64ShakeWorklist(xaRevPrepend(refs, rest), visited1, aliasM, fnM)
		}
	}
}

// Filter a runtime module's function list down to those marked reachable in `visited`.
func xaBeA64ShakeFilterFns(fns any, visited any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		return xaBeA64ShakeFilterFns(
			alTail(fns),
			visited,
			func() any { if alHas(visited, xaAirFnName(fn)) { return alCons(fn, acc) }; return acc }(),
		)
	}
}

// Tree-shake the AArch64 AIR runtime module, retaining only functions reachable from user code and core roots.
func xaBeA64ShakeRtFns(userLmod any, rtMod any, extraRoots any) any {
	rtFns := xaAirModFuncs(rtMod)
	maps := xaBeA64ShakeBuildRtMaps(rtFns, map[any]any{}, map[any]any{}, nil)
	fnM := nth(0, maps)
	aliasM := nth(1, maps)
	errRoots := nth(2, maps)
	coreRoots := []any{
		"rt_alloc_slow",
		"rt_gc_run",
		"rt_gc_copy",
		"rt_gc_scan_obj",
		"rt_gc_scan_range",
		"rt_gc_sweep_syms",
		"rt_gc_grow_for",
		"rt_intern_buf",
		"rt_b_string_to_symbol",
		"rt_str_alloc",
		"rt_sb_stack_err",
		"rt_div_zero",
		"rt_prim_oob",
		"rt_b_error",
		"rt_fatal_str",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
	}
	uRefs := xaBeA64ShakeScanModFns(xaAirModFuncs(userLmod), nil)
	wl0 := xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)))
	visited := xaBeA64ShakeWorklist(wl0, map[any]any{}, aliasM, fnM)
	keptFns := xaBeA64ShakeFilterFns(rtFns, visited, nil)
	return xaAirMkMod(xaAirModName(rtMod), xaAirModData(rtMod), keptFns, xaAirModAttrs(rtMod))
}

// Map referenced builtin closure labels to their underlying runtime implementation function labels.
func xaBeA64CollectBcloFlbls(refs any, bcloTbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		ent := alGet(bcloTbl, alHead(refs))
		if (ent == nil) {
			return xaBeA64CollectBcloFlbls(alTail(refs), bcloTbl, acc)
		} else {
			return xaBeA64CollectBcloFlbls(alTail(refs), bcloTbl, alCons(nth(0, ent), acc))
		}
	}
}

// Deduplicate a list of builtin closure labels while preserving first-seen order.
func xaBeA64MergeBclosLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (!(alHas(seen, x))) {
			return xaBeA64MergeBclosLoop(alTail(xs), alPut(seen, x, true), alCons(x, acc))
		} else {
			return xaBeA64MergeBclosLoop(alTail(xs), seen, acc)
		}
	}
}

// Union and deduplicate two lists of referenced builtin closure labels.
func xaBeA64MergeBclos(a any, b any) any {
	return xaBeA64MergeBclosLoop(xaAppendFast(a, b), map[any]any{}, nil)
}

// Insert every `'lbl` definition from an AArch64 code/data form list into a symbol set.
func xaBeA64CollectLblsInto(forms any, tbl any) any {
	if (forms == nil) {
		return tbl
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("lbl")) && (!(nth(1, f) == nil))) {
			return xaBeA64CollectLblsInto(alTail(forms), alPut(tbl, nth(1, f), true))
		} else {
			return xaBeA64CollectLblsInto(alTail(forms), tbl)
		}
	}
}

// Assemble the required runtime shaker roots for `_start`/trampolines, builtin closures, quotes/bigints, and optional JIT.
func xaBeA64ExtraRoots(cmod0c any, bcloFlbls any, usesJitP any) any {
	baseRoots := []any{
		"rt_gc_run",
		"rt_intern_buf",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
		"rt_err_not_vec",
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
		"rt_b_string_to_number",
		"rt_w1s_str_from_cstr",
		"rt_b_cons",
		"rt_b_reverse",
		"rt_b_parse_lisp",
		"rt_cli_args_list",
		"rt_b_car",
		"rt_b_cdr",
		"rt_apply_list",
		"rt_sb_stack_err",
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
	jitRoots := func() any { if alTruthy(usesJitP) { return alCons("rt_sandbox_worker_main", alCons("rt_w2s_jit_cli_exec", alCons("rt_w2s_jit_cli_cleanup", baseRoots))) }; return baseRoots }()
	r0 := xaRevPrepend(bcloFlbls, jitRoots)
	r1 := func() any { if (xaCmodXcmbigord(cmod0c) == nil) { return r0 }; return alCons("rt_cstr_to_num", r0) }()
	r2 := func() any { if (xaCmodXcmquos(cmod0c) == nil) { return r1 }; return alCons("rt_b_cons", alCons("rt_b_map_from_pairs", alCons("rt_cstr_to_num", r1))) }()
	return r2
}

// Emit minimal exit/ret stubs for `rt_sandbox_worker_main` / `rt_w2s_jit_cli_*` when JIT was shaken out.
func xaBeA64UnusedJitCliStubs(rtMod any) any {
	fns := xaAirModFuncs(rtMod)
	s0 := func() any {
		if (xaAirRtFindFn(fns, "rt_sandbox_worker_main") == nil) {
			return []any{
				[]any{alSym("lbl"), "rt_sandbox_worker_main"},
				[]any{alSym("movz"), 0, 1, 0},
				[]any{alSym("movz"), 8, 94, 0},
				[]any{alSym("svc"), 0},
			}
		} else {
			return nil
		}
	}()
	s1 := func() any { if (xaAirRtFindFn(fns, "rt_w2s_jit_cli_exec") == nil) { return alCons([]any{alSym("lbl"), "rt_w2s_jit_cli_exec"}, alCons([]any{alSym("movz"), 0, 1, 0}, alCons([]any{alSym("movz"), 8, 94, 0}, alCons([]any{alSym("svc"), 0}, s0)))) }; return s0 }()
	s2 := func() any { if (xaAirRtFindFn(fns, "rt_w2s_jit_cli_cleanup") == nil) { return alCons([]any{alSym("lbl"), "rt_w2s_jit_cli_cleanup"}, alCons([]any{alSym("ret")}, s1)) }; return s1 }()
	return s2
}

// Insert a chunk's string symbol definitions into a defined-label lookup set.
func xaBeA64CollectSdefsInto(sdefs any, tbl any) any {
	if (sdefs == nil) {
		return tbl
	} else {
		return xaBeA64CollectSdefsInto(alTail(sdefs), alPut(tbl, alHead(alHead(sdefs)), true))
	}
}

// Gather all string symbol definitions across a list of packed code chunks.
func xaBeA64CollectChunksLbls(chunks any, tbl any) any {
	if (chunks == nil) {
		return tbl
	} else {
		return xaBeA64CollectChunksLbls(alTail(chunks), xaBeA64CollectSdefsInto(nth(3, alHead(chunks)), tbl))
	}
}

// Compile the shaken runtime, synthesize `xa_init_program` and JIT symtab, and link user+runtime+top chunks into ELF64.
func xaBeA64FinishElfFromUserOpts(uChunks any, topChunks any, cmod0c any, usesJitP any, bcloRefs0 any, rtPr any, topFn any, fnLblMap0 any) any {
	bcloTbl := xaAirRtBcloTable()
	rtMod := alHead(rtPr)
	rtFnLblMap := alTail(rtPr)
	bcloRefs := func() any { if alTruthy(usesJitP) { return mapKeys(bcloTbl) }; return xaBeA64MergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0c)) }()
	rtModData := xaAirModData(rtMod)
	rtDm := xaBeA64BuildDataMapLoop(rtModData, map[any]any{})
	cmod0p := xaAirPreinternDataLoop(rtModData, cmod0c)
	rtRes := xaBeA64CompileModPackedPar(xaAirModFuncs(rtMod), rtFnLblMap, rtDm, cmod0p, nil, nil)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtChunks := nth(0, rtPl)
	cmod1 := xaBeA64CmodResetCode(nth(1, rtPl))
	ipr := xaBeA64InitProgramIr(cmod1, topFn, fnLblMap0)
	modf := alHead(ipr)
	initIr := alTail(ipr)
	bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaBeA64MergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
	jitStubs := xaBeA64UnusedJitCliStubs(rtMod)
	pfxIr := xaAppendFast(xaBeA64TrampolineIr(), jitStubs)
	pfxChunk := xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(pfxIr, 0, xaBeA64StreamNew(0, nil)))
	initChunk := xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(initIr, 0, xaBeA64StreamNew(0, nil)))
	jitSyms := func() any {
		if alTruthy(usesJitP) {
			rtData0 := xaBeA64RtDataForOpts(bcloRefsF, nil)
			defLbls := func() any {
				__th_1 := alPut(map[any]any{}, "xa_bss_base", true)
				__th_2 := xaBeA64CollectSdefsInto(nth(3, pfxChunk), __th_1)
				__th_3 := xaBeA64CollectChunksLbls(rtChunks, __th_2)
				return xaBeA64CollectLblsInto(rtData0, __th_3)
			}()
			return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
		} else {
			return nil
		}
	}()
	codeChunks := alCons(pfxChunk, xaAppendFast(rtChunks, xaAppendFast(uChunks, alCons(initChunk, topChunks))))
	udata := xaBeA64X86dataToA64Loop(xaBuildUserData(modf), nil)
	dataForms := xaAppendFast(xaBeA64RtDataForOpts(bcloRefsF, jitSyms), udata)
	jitNoteP := alAnd(usesJitP, func() any { return xaStrInListP("xa-jit-compile", xaExportNamesFor(modf)) })
	return xaBeA64ParMergePackedOpts(codeChunks, dataForms, 0, jitNoteP)
}

// Link compiled user chunks into an AArch64 ELF64 binary with no separate post-init top chunks.
func xaBeA64FinishElfFromUser(uChunks any, cmod0c any, usesJitP any, bcloRefs0 any, rtPr any, topFn any, fnLblMap0 any) any {
	return xaBeA64FinishElfFromUserOpts(uChunks, nil, cmod0c, usesJitP, bcloRefs0, rtPr, topFn, fnLblMap0)
}

// Merge the top-init fused worker result into the main AArch64 fused payload while keeping its code chunks separate.
func xaBeA64MergeTopFused(topRes any, mpl any, newId any) any {
	if (topRes == nil) {
		return []any{nil, nth(1, mpl), nth(2, mpl), nth(3, mpl), nth(4, mpl)}
	} else if alTruthy(xaAirErrP(topRes)) {
		panic(alTail(topRes))
	} else {
		cmod := nth(1, mpl)
		m2 := xaBeA64ParMergeFusedRes(
			[]any{topRes},
			0,
			1,
			cmod,
			newId,
			nil,
			reverse(nth(2, mpl)),
			nth(3, mpl),
			nth(4, mpl),
			xaCmodXcmsyms(cmod),
			xaCmodXcmsymord(cmod),
			xaCmodXcmstrs(cmod),
			xaCmodXcmstrord(cmod),
			xaCmodXcmbigs(cmod),
			xaCmodXcmbigord(cmod),
			xaCmodXcmquos(cmod),
			xaCmodXcmdata(cmod),
		)
		if alTruthy(xaAirErrP(m2)) {
			panic(alTail(m2))
		} else {
			return alTail(m2)
		}
	}
}

// Select the full AArch64 runtime when JIT is used, else tree-shake it (re-including sandbox worker if isolated sandbox is live).
func xaBeA64ShakeRtFor(usesJitP any, lmod any, extraRoots any) any {
	if alTruthy(usesJitP) {
		return xaAirRtFullModAndLblMap("aarch64")
	} else {
		pr1 := xaAirRtShakenModAndLblMapOpts("aarch64", lmod, extraRoots, nil)
		if ((!(xaAirRtFindFn(xaAirModFuncs(alHead(pr1)), "rt_b_xa_jit_sandbox_isolated") == nil)) &&
			(xaAirRtFindFn(xaAirModFuncs(alHead(pr1)), "rt_sandbox_worker_main") == nil)) {
			return xaAirRtShakenModAndLblMapOpts(
				"aarch64",
				lmod,
				alCons("rt_sandbox_worker_main", extraRoots),
				nil,
			)
		} else {
			return pr1
		}
	}
}

// End-to-end Linux AArch64 static ELF64 compiler from Alien AST forms (fused parallel pipeline for >=64 defs)
// honoring `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
func xaBeA64BuildElfFromAirOpts(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	cmod0 := xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	bcloTbl := xaAirRtBcloTable()
	if ((sb == nil) && (nF0 >= 64)) {
		sr := xaAirLScanCmod(cmod0, topFn, nil)
		if alTruthy(xaAirErrP(sr)) {
			panic(alTail(sr))
		} else {
			fnSigs := nth(0, alTail(sr))
			dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
			defs := alHead(dSp)
			topDefs := alTail(dSp)
			nDefs := xaListLen(defs)
			nworkers := func() any { if (nF0 >= 160) { return 8 }; return 4 }()
			qd := alDiv(nDefs, nworkers)
			rd := alMod(nDefs, nworkers)
			cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
			cmodw := xaBeA64CmodChunkInit(cmodp, 0)
			id0 := xaCmodXcmid(cmodp)
			tasks := xaBeA64SplitFusedChunksLoop(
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
			resVec := pmapVec(xaBeA64ParFusedChunk, tasks)
			topRes := func() any {
				if (topDefs == nil) {
					return nil
				} else {
					return xaBeA64ParFusedChunk(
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
			newId := (id0 + ((nworkers + 2) * 10000000))
			mres := xaBeA64ParMergeFusedRes(
				resVec,
				0,
				nworkers,
				cmodp,
				newId,
				nil,
				nil,
				nil,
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
			mpl0 := func() any { if alTruthy(xaAirErrP(mres)) { return func() any { panic(alTail(mres)) }() }; return alTail(mres) }()
			mpl := xaBeA64MergeTopFused(topRes, mpl0, newId)
			uChunks := nth(0, mpl0)
			topChunks := nth(0, mpl)
			cmod0c := nth(1, mpl)
			uRefs := nth(2, mpl)
			bcloRefs0 := nth(3, mpl)
			usesJitP := nth(4, mpl)
			bcloFlbls := xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, nil)
			extraRoots := xaAppendFast(uRefs, xaBeA64ExtraRoots(cmod0c, bcloFlbls, usesJitP))
			rtPr := xaBeA64ShakeRtFor(usesJitP, nil, extraRoots)
			return xaBeA64FinishElfFromUserOpts(
				uChunks,
				topChunks,
				cmod0c,
				usesJitP,
				bcloRefs0,
				rtPr,
				topFn,
				fnLblMap0,
			)
		}
	} else {
		lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		hfuncs0 := xaAirModFuncs(hmod)
		modData := xaAirModData(hmod)
		fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
		lamDacc := xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0))
		cmod0b := xaBeA64CmodSetData(cmod0, lamDacc)
		cmod0p := xaAirPreinternDataLoop(modData, cmod0b)
		dataMap := xaBeA64BuildDataMapLoop(modData, map[any]any{})
		noInl := ((!(prof == nil)) || (!(xaCmodTraceFn(cmod0) == nil)))
		lmod := xaAirOptCompileHmodOpts(nil, hmod, noInl)
		lfuncs0 := xaAirModFuncs(lmod)
		lfuncs := func() any { if (prof == nil) { return lfuncs0 }; return xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0p), topFn, nil) }()
		fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0p), nil, nil)
		uRes := xaBeA64CompileModPackedPar(alHead(fSp), fnLblMap, dataMap, cmod0p, nil, nil)
		uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
		uChunks := nth(0, uPl)
		cmod0c1 := nth(1, uPl)
		tRes := func() any { if (alTail(fSp) == nil) { return xaAirOk([]any{nil, cmod0c1}) }; return xaBeA64CompileModPackedPar(alTail(fSp), fnLblMap, dataMap, cmod0c1, nil, nil) }()
		tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
		topChunks := nth(0, tPl)
		cmod0c := nth(1, tPl)
		usesJitP := xaAirRtModUsesJitP(lmod)
		bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0c)
		bcloFlbls := xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, nil)
		extraRoots := xaBeA64ExtraRoots(cmod0c, bcloFlbls, usesJitP)
		rtPr := xaBeA64ShakeRtFor(usesJitP, lmod, extraRoots)
		return xaBeA64FinishElfFromUserOpts(
			uChunks,
			topChunks,
			cmod0c,
			usesJitP,
			bcloRefs0,
			rtPr,
			topFn,
			fnLblMap,
		)
	}
}

// Default-option AArch64 AIR ELF64 build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
func xaBeA64BuildElfFromAir(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, nil, pure, o2, nil, nil)
}

// Compile Alien AST forms to a packed Linux AArch64 ELF64 image with default full-caps, shaken, pure settings.
// !caps: (!jit !io !try)
func xaBeA64CompileElfPacked(forms any) any {
	return xaBeA64BuildElfFromAir(forms, "all", true, true, nil)
}

// Read an `.aln` source file, compile it to a standalone Linux AArch64 ELF64 binary, and write it to disk.
// !caps: (!jit !fs !io !try)
func xaBeA64CompileToElfFile(alnPath any, outElfPath any) any {
	src := readFile(alnPath)
	forms := xaStdParseLisp(src)
	packed := xaBeA64BuildElfFromAir(forms, "all", true, true, nil)
	return xaWriteElfRaw(outElfPath, packed)
}

// Build a fast lookup map from host runtime symbol names to absolute 64-bit addresses for JIT linking.
func xaBeA64JitExtTbl(symalist any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeA64JitExtTbl(alTail(symalist), alPut(tbl, alHead(ent), alTail(ent)))
	}
}

// Look up an external host runtime symbol address in `ext-tbl`, erroring if unresolved.
func xaBeA64JitLookupExt(sym any, extTbl any) any {
	hit := alGet(extTbl, sym)
	if (hit == nil) {
		panic(alCat("Unknown AArch64 JIT symbol: ", alStr(sym)))
	} else {
		return hit
	}
}

// Emit a fixed `movz`/`movk` sequence materializing a 48/64-bit absolute host address into `rd`.
func xaBeA64JitEmitMov64Onto(rd any, addr any, acc any) any {
	w0 := (addr & 65535)
	w1 := (alShr(addr, 16) & 65535)
	w2 := (alShr(addr, 32) & 65535)
	w3 := (alShr(addr, 48) & 65535)
	a1 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("movz"), rd, w0, 0}, __th_1)
		__th_3 := alCons([]any{alSym("movk"), rd, w1, 1}, __th_2)
		return alCons([]any{alSym("movk"), rd, w2, 2}, __th_3)
	}()
	if (w3 == 0) {
		return a1
	} else {
		return alCons([]any{alSym("movk"), rd, w3, 3}, a1)
	}
}

// Deduplicate and append a `movz/movk x16, #addr; br x16` trampoline veneer for out-of-range JIT calls/branches.
func xaBeA64JitAddVeneer(sym any, extTbl any, nextId any, venMap any, venRev any) any {
	hit := alGet(venMap, sym)
	if (!(hit == nil)) {
		return []any{hit, nextId, venMap, venRev}
	} else {
		addr := xaBeA64JitLookupExt(sym, extTbl)
		vlbl := alCat(".Ljit_ven_", alStr(nextId))
		vforms := xaBeA64JitEmitMov64Onto(16, addr, []any{[]any{alSym("lbl"), vlbl}})
		vforms2 := alCons([]any{alSym("br"), 16}, vforms)
		return []any{vlbl, alWrap((nextId + 1)), alPut(venMap, sym, vlbl), xaAppendFast(vforms2, venRev)}
	}
}

// Rewrite external branches in JIT code to target local veneers and external `adr-lbl` to absolute 64-bit loads.
func xaBeA64JitRewriteCode(forms any, localLbls any, extTbl any, nextId any, venMap any, venRev any, acc any) any {
	if (forms == nil) {
		return xaAppendFast(reverse(acc), reverse(venRev))
	} else {
		ins := alHead(forms)
		op := alHead(ins)
		if ((alEq(op, alSym("bl")) || alEq(op, alSym("b"))) && (!(alHas(localLbls, nth(1, ins))))) {
			vr := xaBeA64JitAddVeneer(nth(1, ins), extTbl, nextId, venMap, venRev)
			return xaBeA64JitRewriteCode(
				alTail(forms),
				localLbls,
				extTbl,
				nth(1, vr),
				nth(2, vr),
				nth(3, vr),
				alCons([]any{op, nth(0, vr)}, acc),
			)
		} else if ((alEq(op, alSym("bcond")) ||
				alEq(op, alSym("bcond-far")) ||
				alEq(op, alSym("cbz")) ||
				alEq(op, alSym("cbnz")) ||
				alEq(op, alSym("cbz-far")) ||
				alEq(op, alSym("cbnz-far"))) &&
			(!(alHas(localLbls, nth(2, ins))))) {
			vr := xaBeA64JitAddVeneer(nth(2, ins), extTbl, nextId, venMap, venRev)
			return xaBeA64JitRewriteCode(
				alTail(forms),
				localLbls,
				extTbl,
				nth(1, vr),
				nth(2, vr),
				nth(3, vr),
				alCons([]any{op, nth(1, ins), nth(0, vr)}, acc),
			)
		} else if ((alEq(op, alSym("tbz")) ||
				alEq(op, alSym("tbnz")) ||
				alEq(op, alSym("tbz-far")) ||
				alEq(op, alSym("tbnz-far"))) &&
			(!(alHas(localLbls, nth(3, ins))))) {
			vr := xaBeA64JitAddVeneer(nth(3, ins), extTbl, nextId, venMap, venRev)
			return xaBeA64JitRewriteCode(
				alTail(forms),
				localLbls,
				extTbl,
				nth(1, vr),
				nth(2, vr),
				nth(3, vr),
				alCons([]any{op, nth(1, ins), nth(2, ins), nth(0, vr)}, acc),
			)
		} else if (alEq(op, alSym("adr-lbl")) && (!(alHas(localLbls, nth(2, ins))))) {
			addr := xaBeA64JitLookupExt(nth(2, ins), extTbl)
			acc1 := xaBeA64JitEmitMov64Onto(nth(1, ins), addr, acc)
			return xaBeA64JitRewriteCode(alTail(forms), localLbls, extTbl, nextId, venMap, venRev, acc1)
		} else {
			return xaBeA64JitRewriteCode(
				alTail(forms),
				localLbls,
				extTbl,
				nextId,
				venMap,
				venRev,
				alCons(ins, acc),
			)
		}
	}
}

// Resolve external `addr`/`u64-lbl` relocations in JIT data forms to absolute `u64` host addresses.
func xaBeA64JitRewriteData(forms any, localLbls any, extTbl any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		form := alHead(forms)
		op := alHead(form)
		if ((alEq(op, alSym("addr")) || alEq(op, alSym("u64-lbl"))) && (!(alHas(localLbls, nth(1, form))))) {
			addr := xaBeA64JitLookupExt(nth(1, form), extTbl)
			addend := func() any { if (xaListLen(form) >= 3) { return nth(2, form) }; return 0 }()
			return xaBeA64JitRewriteData(
				alTail(forms),
				localLbls,
				extTbl,
				alCons([]any{alSym("u64"), (addr + addend)}, acc),
			)
		} else {
			return xaBeA64JitRewriteData(alTail(forms), localLbls, extTbl, alCons(form, acc))
		}
	}
}

// Assemble and relocate AArch64 code and data into an in-process W^X JIT image at `jitvbase`
// (64KiB-aligned RX code + RW data, returning entry/export/global addresses and packed bytes).
func xaBeA64EmitJit(codeForms any, dataForms any, extTbl any, jitvbase any) any {
	localLbls := xaBeA64CollectLblsInto(dataForms, xaBeA64CollectLblsInto(codeForms, map[any]any{}))
	codeForms2 := xaBeA64JitRewriteCode(codeForms, localLbls, extTbl, 0, map[any]any{}, nil, nil)
	dataForms2 := xaBeA64JitRewriteData(dataForms, localLbls, extTbl, nil)
	cinfo := xaBeA64LayoutCodeFixpoint(codeForms2, 0, jitvbase)
	codeend := nth(0, cinfo)
	tbl1 := nth(1, cinfo)
	wcode := nth(2, cinfo)
	dataoff := xaBeA64AlignUp(codeend, 65536)
	datavaddr := (jitvbase + dataoff)
	dlay := xaBeA64LayoutLoop(dataForms2, 0, datavaddr, nil, tbl1)
	datasz := alHead(dlay)
	tbl2 := alTail(dlay)
	initaddr := xaBeA64LookupLbl("xa_init_program", tbl2, true)
	expaddr := xaBeA64LookupLbl("xa_exports_table", tbl2, nil)
	gsaddr := xaBeA64LookupLbl("xa_user_globals_start", tbl2, nil)
	geaddr := xaBeA64LookupLbl("xa_user_globals_end", tbl2, nil)
	r1 := xaBeA64EncodeLoop(wcode, 0, jitvbase, tbl2, nil)
	padlen := (dataoff - codeend)
	r2 := xaPushZerosRaw(padlen, r1)
	r3 := xaBeA64EncodeLoop(dataForms2, 0, datavaddr, tbl2, r2)
	chunks := reverse(r3)
	totbytes := (dataoff + datasz)
	return []any{totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks}
}

// Lower a prepared `cmod` through AIR to AArch64 IR and emit a relocated in-process W^X JIT image.
func xaBeA64CompileJitFromCmod(cmod0 any, symalist any, jitvbase any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"jit", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	lamDacc := xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0))
	cmod0b := xaBeA64CmodSetData(cmod0, lamDacc)
	dataMap := xaBeA64BuildDataMapLoop(modData, map[any]any{})
	sb := xaCmodSandboxP(cmod0b)
	lmod := func() any { if alTruthy(sb) { return xaAirOptVerifyHmod(true, hmod) }; return xaAirOptCompileHmod(nil, hmod) }()
	fSp := xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	uRes := func() any { if alTruthy(sb) { return xaBeA64CompileModLoopOpts(alHead(fSp), fnLblMap, dataMap, cmod0b, nil, true, nil) }; return xaBeA64CompileModPar(alHead(fSp), fnLblMap, dataMap, cmod0b, nil, nil) }()
	uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
	uIrs := nth(0, uPl)
	cmod0c1 := xaBeA64CmodResetCode(nth(1, uPl))
	tRes := func() any {
		if (alTail(fSp) == nil) {
			return xaAirOk([]any{nil, cmod0c1})
		} else if alTruthy(sb) {
			return xaBeA64CompileModLoopOpts(alTail(fSp), fnLblMap, dataMap, cmod0c1, nil, true, nil)
		} else {
			return xaBeA64CompileModPar(alTail(fSp), fnLblMap, dataMap, cmod0c1, nil, nil)
		}
	}()
	tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
	topIrs := nth(0, tPl)
	cmod0c := xaBeA64CmodResetCode(nth(1, tPl))
	ipr := xaBeA64InitProgramIrAs("xa_init_program", nil, cmod0c, topFn, fnLblMap)
	modf := alHead(ipr)
	initIr := alTail(ipr)
	codeForms := reverse(xaBeA64FlattenIrs(topIrs, xaRevPrepend(initIr, xaBeA64FlattenIrs(uIrs, nil))))
	udata := xaBeA64X86dataToA64Loop(xaBuildUserData(modf), nil)
	extTbl := xaBeA64JitExtTbl(symalist, map[any]any{})
	return xaBeA64EmitJit(codeForms, udata, extTbl, jitvbase)
}

// Compile raw Alien AST forms (with macro/std expansion and type inference) into an in-process AArch64 JIT image.
// !caps: (!jit !io !try)
func xaBeA64CompileJit(forms any, symalist any, jitvbase any) any {
	uforms := xaExpandUserMacros(forms)
	mforms := xaPrepFormsWith(uforms, xaFormsUseStdP([]any{uforms}))
	noTc := xaCliNoTypecheckP()
	mod0a := xaCmodNew()
	mod0 := func() any { if alTruthy(noTc) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithNoTc(nil, true)}) }; return mod0a }()
	mod1 := xaScanTopLoop(mforms, mod0)
	mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), nil)), nil)
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	return xaBeA64CompileJitFromCmod(mod1ty, symalist, jitvbase)
}

// Validate AST depth/purity/capabilities and compile untrusted forms into a fuel-checked AArch64 sandbox JIT image.
// !caps: !io
func xaBeA64CompileJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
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
	cf := xaCflagsWithNoTc([]any{nil, cspec, true}, xaCliNoTypecheckDirectP())
	mod0a := xaCmodNew()
	mod0 := xaCmodUpd(mod0a, _pure, true, _o2, []any{nil, nil, nil, cf})
	mod1 := xaScanTopLoop(pforms, mod0)
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true))
	mod1s := xaShakeMod(mod1u, nil)
	mod1c := xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true))
	mod1f := xaInferFixparams(mod1c)
	mod1ty := xaInferTypesMod(mod1f)
	return xaBeA64CompileJitFromCmod(mod1ty, symalist, jitvbase)
}

// Pre-widen conditional branches targeting external symbols to `*-far` so XAO1 only emits 26-bit text relocations.
func xaBeA64XaoWidenExtBcond(forms any, localLbls any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		ins := alHead(forms)
		op := alHead(ins)
		nins := func() any {
			if ((alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) &&
				(!(alHas(localLbls, nth(2, ins))))) {
				return []any{
					func() any {
						__xar_case_k := op
						switch __xar_case_k {
						case alSym("bcond"):
							return alSym("bcond-far")
						case alSym("cbz"):
							return alSym("cbz-far")
						default:
							return alSym("cbnz-far")
						}
					}(),
					nth(1, ins),
					nth(2, ins),
				}
			} else if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) && (!(alHas(localLbls, nth(3, ins))))) {
				return []any{
					func() any { if alEq(op, alSym("tbz")) { return alSym("tbz-far") }; return alSym("tbnz-far") }(),
					nth(1, ins),
					nth(2, ins),
					nth(3, ins),
				}
			} else {
				return ins
			}
		}()
		return xaBeA64XaoWidenExtBcond(alTail(forms), localLbls, alCons(nins, acc))
	}
}

// Encode `bcond-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when the target is external.
func xaBeA64EncTextXaoBcondFar(cc any, sym any, pos any, tbl any, chs any, rels any) any {
	if alHas(tbl, sym) {
		ws := xaBeA64BcondFarWords(cc, sym, pos, tbl)
		return []any{alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), chs)), rels}
	} else {
		c := xaBeA64CcCode(cc)
		if (c >= 14) {
			return []any{
				alCons(xaPkU32(3573751839), alCons(xaPkU32(335544320), chs)),
				alCons([]any{"TEXT_REL_A64_JUMP26", pos, sym}, rels),
			}
		} else {
			inv := xaBeA64CcCode(xaBeA64InvertCc(cc))
			w0 := xaBeA64U32((1409286144 | (alWrap(alShl(2, 5)) | inv)))
			return []any{
				alCons(xaPkU32(335544320), alCons(xaPkU32(w0), chs)),
				alCons([]any{"TEXT_REL_A64_JUMP26", (pos + 4), sym}, rels),
			}
		}
	}
}

// Encode `cbz-far`/`cbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
func xaBeA64EncTextXaoCbzFar(isNz any, rt any, sym any, pos any, tbl any, chs any, rels any) any {
	if alHas(tbl, sym) {
		ws := xaBeA64CbzFarWords(isNz, rt, sym, pos, tbl)
		return []any{alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), chs)), rels}
	} else {
		invBase := func() any { if alTruthy(isNz) { return 3019898880 }; return 3036676096 }()
		r := xaBeA64ChkReg31(rt, "cbz rt")
		w0 := xaBeA64U32((invBase | (alWrap(alShl(2, 5)) | r)))
		return []any{
			alCons(xaPkU32(335544320), alCons(xaPkU32(w0), chs)),
			alCons([]any{"TEXT_REL_A64_JUMP26", (pos + 4), sym}, rels),
		}
	}
}

// Encode `tbz-far`/`tbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
func xaBeA64EncTextXaoTbzFar(isNz any, rt any, bit any, sym any, pos any, tbl any, chs any, rels any) any {
	if alHas(tbl, sym) {
		ws := xaBeA64TbzFarWords(isNz, rt, bit, sym, pos, tbl)
		return []any{alCons(xaPkU32(alTail(ws)), alCons(xaPkU32(alHead(ws)), chs)), rels}
	} else {
		invBase := func() any { if alTruthy(isNz) { return 905969664 }; return 922746880 }()
		b := xaBeA64ChkU(bit, 63, "tbz bit")
		b5 := alShr(b, 5)
		b40 := (b & 31)
		r := xaBeA64ChkReg31(rt, "tbz rt")
		w0 := xaBeA64U32((invBase | (alWrap(alShl(b5, 31)) | (alWrap(alShl(b40, 19)) | (alWrap(alShl(2, 5)) | r)))))
		return []any{
			alCons(xaPkU32(335544320), alCons(xaPkU32(w0), chs)),
			alCons([]any{"TEXT_REL_A64_JUMP26", (pos + 4), sym}, rels),
		}
	}
}

// Encode AArch64 code forms into XAO1 `.text` chunks, collecting string symbol defs and CALL26/JUMP26/ADR21 relocs.
func xaBeA64EncTextXaoLoop(forms any, pos any, tbl any, chs any, defs any, rels any) any {
	if (forms == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rels)}
	} else {
		ins := alHead(forms)
		op := alHead(ins)
		rem := alTail(forms)
		if alEq(op, alSym("lbl")) {
			nm := nth(1, ins)
			return xaBeA64EncTextXaoLoop(
				rem,
				pos,
				tbl,
				chs,
				func() any { if stringp(nm) { return alCons(alCons(nm, pos), defs) }; return defs }(),
				rels,
			)
		} else if (alEq(op, alSym("bl")) && (!(alHas(tbl, nth(1, ins))))) {
			return xaBeA64EncTextXaoLoop(
				rem,
				(pos + 4),
				tbl,
				alCons(xaPkU32(2483027968), chs),
				defs,
				alCons([]any{"TEXT_REL_A64_CALL26", pos, nth(1, ins)}, rels),
			)
		} else if (alEq(op, alSym("b")) && (!(alHas(tbl, nth(1, ins))))) {
			return xaBeA64EncTextXaoLoop(
				rem,
				(pos + 4),
				tbl,
				alCons(xaPkU32(335544320), chs),
				defs,
				alCons([]any{"TEXT_REL_A64_JUMP26", pos, nth(1, ins)}, rels),
			)
		} else if alEq(op, alSym("adr-lbl")) {
			rd := nth(1, ins)
			w0 := xaBeA64U32((2415919104 | xaBeA64ChkReg31(rd, "adrp rd")))
			w1 := xaBeA64Imm12Word(2432696320, rd, rd, 0)
			return xaBeA64EncTextXaoLoop(
				rem,
				(pos + 8),
				tbl,
				alCons(xaPkU32(w1), alCons(xaPkU32(w0), chs)),
				defs,
				alCons([]any{"TEXT_REL_A64_ADR21", pos, nth(2, ins)}, rels),
			)
		} else if alEq(op, alSym("bcond-far")) {
			r := xaBeA64EncTextXaoBcondFar(nth(1, ins), nth(2, ins), pos, tbl, chs, rels)
			return xaBeA64EncTextXaoLoop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
		} else if (alEq(op, alSym("cbz-far")) || alEq(op, alSym("cbnz-far"))) {
			r := xaBeA64EncTextXaoCbzFar(
				alEq(op, alSym("cbnz-far")),
				nth(1, ins),
				nth(2, ins),
				pos,
				tbl,
				chs,
				rels,
			)
			return xaBeA64EncTextXaoLoop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
		} else if (alEq(op, alSym("tbz-far")) || alEq(op, alSym("tbnz-far"))) {
			r := xaBeA64EncTextXaoTbzFar(
				alEq(op, alSym("tbnz-far")),
				nth(1, ins),
				nth(2, ins),
				nth(3, ins),
				pos,
				tbl,
				chs,
				rels,
			)
			return xaBeA64EncTextXaoLoop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
		} else if ((alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) &&
			(!(alHas(tbl, nth(2, ins))))) {
			panic(alCat("AArch64 XAO1 conditional branch to external symbol: ", alStr(nth(2, ins))))
		} else if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) && (!(alHas(tbl, nth(3, ins))))) {
			panic(alCat("AArch64 XAO1 tbz/tbnz branch to external symbol: ", alStr(nth(3, ins))))
		} else {
			w := xaBeA64InstWord(ins, pos, tbl)
			return xaBeA64EncTextXaoLoop(rem, (pos + 4), tbl, alCons(xaPkU32(w), chs), defs, rels)
		}
	}
}

// Lay out and encode an AArch64 code stream into raw XAO1 `.text` chunks, symbol defs, and relocations.
func xaBeA64EncTextXaoChs(codeForms any) any {
	localLbls := xaBeA64CollectLblsInto(codeForms, map[any]any{})
	forms0 := xaBeA64XaoWidenExtBcond(codeForms, localLbls, nil)
	cinfo := xaBeA64LayoutCodeFixpoint(forms0, 0, 0)
	tbl := nth(1, cinfo)
	wcode := nth(2, cinfo)
	return xaBeA64EncTextXaoLoop(wcode, 0, tbl, nil, nil, nil)
}

// Encode AArch64 code forms into a hex-string XAO1 `.text` payload for text-based object files.
func xaBeA64EncTextXao(codeForms any) any {
	r := xaBeA64EncTextXaoChs(codeForms)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode AArch64 code forms into a binary-bytes XAO1 `.text` payload.
func xaBeA64EncTextXaoBin(codeForms any) any {
	r := xaBeA64EncTextXaoChs(codeForms)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// Encode AArch64 data forms into XAO1 `.data` chunks, emitting 64-bit `CDATA_REL64` relocations for symbol addresses.
func xaBeA64EncDataXaoLoop(forms any, pos any, chs any, defs any, rel64s any) any {
	if (forms == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rel64s)}
	} else {
		form := alHead(forms)
		op := alHead(form)
		rem := alTail(forms)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			nm := nth(1, form)
			return xaBeA64EncDataXaoLoop(
				rem,
				pos,
				chs,
				func() any { if stringp(nm) { return alCons(alCons(nm, pos), defs) }; return defs }(),
				rel64s,
			)
		case alSym("align8"), alSym("align16"):
			pad := xaBeA64AlignPad(pos, func() any { if alEq(op, alSym("align16")) { return 16 }; return 8 }())
			return xaBeA64EncDataXaoLoop(rem, (pos + pad), xaPushZerosRaw(pad, chs), defs, rel64s)
		case alSym("zeros"):
			cnt := nth(1, form)
			if (cnt > 0) {
				return xaBeA64EncDataXaoLoop(rem, (pos + cnt), xaPushZerosRaw(cnt, chs), defs, rel64s)
			} else {
				return xaBeA64EncDataXaoLoop(rem, pos, chs, defs, rel64s)
			}
		case alSym("bytes"):
			s := nth(1, form)
			return xaBeA64EncDataXaoLoop(rem, (pos + alLen(s)), xaPushAsciiRaw(s, chs), defs, rel64s)
		case alSym("u64"):
			return xaBeA64EncDataXaoLoop(rem, (pos + 8), xaPushU64Raw(nth(1, form), chs), defs, rel64s)
		case alSym("addr"), alSym("u64-lbl"):
			if ((xaListLen(form) >= 3) && (!(alEqual(nth(2, form), 0)))) {
				panic(alCat("AArch64 XAO1 CDATA_REL64 does not support non-zero addend for: ", nth(1, form)))
			} else {
				return xaBeA64EncDataXaoLoop(
					rem,
					(pos + 8),
					xaPushZerosRaw(8, chs),
					defs,
					alCons(alCons(pos, nth(1, form)), rel64s),
				)
			}
		default:
			panic(alCat("Unsupported AArch64 XAO1 data form: ", alStr(op)))
		}
	}
}

// Encode AArch64 data forms into a hex-string XAO1 `.data` payload.
func xaBeA64EncDataXao(dataForms any) any {
	r := xaBeA64EncDataXaoLoop(dataForms, 0, nil, nil, nil)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode AArch64 data forms into a binary-bytes XAO1 `.data` payload.
func xaBeA64EncDataXaoBin(dataForms any) any {
	r := xaBeA64EncDataXaoLoop(dataForms, 0, nil, nil, nil)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
func xaBeA64IrHasOpP(ir any, op any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && alEq(alHead(alHead(ir)), op)) {
		return true
	} else {
		return xaBeA64IrHasOpP(alTail(ir), op)
	}
}

// Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
func xaBeA64IrHasExactOpP(ir any, pat any) any {
	if (ir == nil) {
		return nil
	} else if alEqual(alHead(ir), pat) {
		return true
	} else {
		return xaBeA64IrHasExactOpP(alTail(ir), pat)
	}
}

// Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent.
func xaBeA64IrIndexExact(ir any, pat any, idx any) any {
	if (ir == nil) {
		return -1
	} else if alEqual(alHead(ir), pat) {
		return idx
	} else {
		return xaBeA64IrIndexExact(alTail(ir), pat, alWrap((idx + 1)))
	}
}

// Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent.
func xaBeA64IrIndexOp(ir any, op any, idx any) any {
	if (ir == nil) {
		return -1
	} else if (pairp(alHead(ir)) && alEq(alHead(alHead(ir)), op)) {
		return idx
	} else {
		return xaBeA64IrIndexOp(alTail(ir), op, alWrap((idx + 1)))
	}
}

// Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
func xaBeA64IrCountOpLoop(ir any, op any, acc any) any {
	if (ir == nil) {
		return acc
	} else if (pairp(alHead(ir)) && alEq(alHead(alHead(ir)), op)) {
		return xaBeA64IrCountOpLoop(alTail(ir), op, alWrap((acc + 1)))
	} else {
		return xaBeA64IrCountOpLoop(alTail(ir), op, acc)
	}
}

// Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
func xaBeA64IrHasLblDefP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if alEqual(alHead(ir), []any{alSym("lbl"), lbl}) {
		return true
	} else {
		return xaBeA64IrHasLblDefP(alTail(ir), lbl)
	}
}

// Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
func xaBeA64IrHasLblRefP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alTruthy(func() any {
			op := alHead(alHead(ir))
			return (((alEq(op, alSym("b")) || alEq(op, alSym("bl"))) && alEqual(nth(1, alHead(ir)), lbl)) ||
				((alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) &&
					alEqual(nth(2, alHead(ir)), lbl)) ||
				((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) && alEqual(nth(3, alHead(ir)), lbl)))
		}())) {
		return true
	} else {
		return xaBeA64IrHasLblRefP(alTail(ir), lbl)
	}
}

// Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
func xaBeA64SelftestSrc() any {
	return "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f 1.5))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))"
}

// Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
func xaBeA64SelftestPrivSrc() any {
	return "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))"
}

// Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
func xaBeA64FarUnconditionalSelftest() any {
	tbl := alPut(map[any]any{}, "far", alCons(1048584, true))
	expected := alCons(335806466, 3573751839)
	local := xaBeA64EncTextXaoBcondFar("nv", "far", 0, tbl, nil, nil)
	external := xaBeA64EncTextXaoBcondFar(15, "external", 0, tbl, nil, nil)
	if (alEqual(expected, xaBeA64BcondFarWords("al", "far", 0, tbl)) &&
		alEqual(expected, xaBeA64BcondFarWords(15, "far", 0, tbl)) &&
		alEqual(local, []any{[]any{xaPkU32(3573751839), xaPkU32(335806466)}, nil}) &&
		alEqual(external, []any{
			[]any{xaPkU32(3573751839), xaPkU32(335544320)},
			[]any{[]any{"TEXT_REL_A64_JUMP26", 0, "external"}},
		})) {
		return true
	} else {
		panic("AArch64 far AL/NV branch encoding failed")
	}
}

// Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
func xaBeA64PackedFarUnconditionalSelftest() any {
	ltbl := alPut(map[any]any{}, 1, alCons(1048584, true))
	local := xaBeA64FnEncodeLoop(
		[]any{[]any{alSym("bcond-far"), "nv", 1}},
		0,
		0,
		ltbl,
		map[any]any{},
		nil,
		nil,
		0,
	)
	external := xaBeA64FnEncodeLoop(
		[]any{[]any{alSym("bcond-far"), 15, "external"}},
		0,
		0,
		ltbl,
		map[any]any{},
		nil,
		nil,
		0,
	)
	if (alEqual(local, []any{[]any{xaPkU32(3573751839), xaPkU32(335806466)}, nil, 2}) &&
		alEqual(external, []any{
			[]any{xaPkU32(3573751839), xaPkU32(0)},
			[]any{[]any{alSym("b26"), 0, "external", 335544320}},
			2,
		})) {
		return true
	} else {
		panic("AArch64 packed far NV branch encoding failed")
	}
}

// LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
// every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits.
func xaBeA64NeonEncTable() any {
	return []any{
		[]any{[]any{alSym("v-add"), alSym("b8"), 0, 1, 2}, 237143072},
		[]any{[]any{alSym("v-add"), alSym("b16"), 3, 4, 5}, 1311081603},
		[]any{[]any{alSym("v-add"), alSym("h4"), 6, 7, 8}, 241730790},
		[]any{[]any{alSym("v-add"), alSym("h8"), 9, 10, 11}, 1315669321},
		[]any{[]any{alSym("v-add"), alSym("s2"), 12, 13, 14}, 246318508},
		[]any{[]any{alSym("v-add"), alSym("s4"), 15, 16, 17}, 1320257039},
		[]any{[]any{alSym("v-add"), alSym("d2"), 29, 30, 31}, 1325369309},
		[]any{[]any{alSym("v-mul"), alSym("b16"), 0, 1, 2}, 1310891040},
		[]any{[]any{alSym("v-mul"), alSym("h8"), 3, 4, 5}, 1315282051},
		[]any{[]any{alSym("v-mul"), alSym("s2"), 6, 7, 8}, 245931238},
		[]any{[]any{alSym("v-mul"), alSym("s4"), 30, 31, 0}, 1319149566},
		[]any{[]any{alSym("v-mla"), alSym("h4"), 1, 2, 3}, 241407041},
		[]any{[]any{alSym("v-mla"), alSym("s4"), 31, 30, 29}, 1321048031},
		[]any{[]any{alSym("v-cmeq"), alSym("b16"), 0, 1, 2}, 1847757856},
		[]any{[]any{alSym("v-cmeq"), alSym("s2"), 3, 4, 5}, 782601347},
		[]any{[]any{alSym("v-cmeq"), alSym("d2"), 6, 7, 8}, 1860734182},
		[]any{[]any{alSym("v-fadd"), alSym("s2"), 0, 1, 2}, 237163552},
		[]any{[]any{alSym("v-fadd"), alSym("s4"), 3, 4, 5}, 1311102083},
		[]any{[]any{alSym("v-fadd"), alSym("d2"), 30, 31, 29}, 1316870142},
		[]any{[]any{alSym("v-fmul"), alSym("s4"), 6, 7, 8}, 1848171750},
		[]any{[]any{alSym("v-fmul"), alSym("d2"), 9, 10, 11}, 1852562761},
		[]any{[]any{alSym("v-fmla"), alSym("s2"), 12, 13, 14}, 237948332},
		[]any{[]any{alSym("v-fmla"), alSym("s4"), 15, 16, 17}, 1311886863},
		[]any{[]any{alSym("v-fmla"), alSym("d2"), 31, 30, 0}, 1314967519},
		[]any{[]any{alSym("v-fcmeq"), alSym("s4"), 1, 2, 3}, 1310975041},
		[]any{[]any{alSym("v-fcmeq"), alSym("d2"), 4, 5, 6}, 1315366052},
		[]any{[]any{alSym("v-orr"), alSym("b8"), 7, 8, 9}, 245964039},
		[]any{[]any{alSym("v-orr"), alSym("b16"), 10, 11, 12}, 1319902570},
		[]any{[]any{alSym("v-mov"), 30, 7}, 1319574782},
		[]any{[]any{alSym("v-mov"), 0, 31}, 1321148384},
		[]any{[]any{alSym("v-fcvtl"), 1, 2}, 241268801},
		[]any{[]any{alSym("v-fcvtl2"), 30, 31}, 1315011582},
		[]any{[]any{alSym("v-sxtl"), 3, 4}, 253797507},
		[]any{[]any{alSym("v-ushr"), alSym("b8"), 0, 1, 1}, 789513248},
		[]any{[]any{alSym("v-ushr"), alSym("b16"), 31, 30, 7}, 1862862815},
		[]any{[]any{alSym("v-ushr"), alSym("h4"), 2, 3, 15}, 789644386},
		[]any{[]any{alSym("v-ushr"), alSym("h8"), 4, 5, 16}, 1863320740},
		[]any{[]any{alSym("v-ushr"), alSym("s2"), 6, 7, 31}, 790693094},
		[]any{[]any{alSym("v-ushr"), alSym("s4"), 8, 9, 32}, 1864369448},
		[]any{[]any{alSym("v-ushr"), alSym("d2"), 10, 11, 63}, 1866532202},
		[]any{[]any{alSym("v-ushr"), alSym("d2"), 12, 13, 64}, 1866466732},
		[]any{[]any{alSym("v-usra"), alSym("h4"), 31, 31, 7}, 790173695},
		[]any{[]any{alSym("v-usra"), alSym("h8"), 31, 31, 7}, 1863915519},
		[]any{[]any{alSym("v-usra"), alSym("s2"), 31, 31, 14}, 791812095},
		[]any{[]any{alSym("v-usra"), alSym("s4"), 31, 31, 14}, 1865553919},
		[]any{[]any{alSym("v-usra"), alSym("s4"), 31, 31, 15}, 1865488383},
		[]any{[]any{alSym("v-usra"), alSym("d2"), 31, 31, 28}, 1868830719},
		[]any{[]any{alSym("v-usra"), alSym("d2"), 31, 31, 31}, 1868634111},
		[]any{[]any{alSym("v-addv"), alSym("b8"), 0, 1}, 238139424},
		[]any{[]any{alSym("v-addv"), alSym("b16"), 2, 3}, 1311881314},
		[]any{[]any{alSym("v-addv"), alSym("h4"), 4, 5}, 242333860},
		[]any{[]any{alSym("v-addv"), alSym("h8"), 6, 7}, 1316075750},
		[]any{[]any{alSym("v-addv"), alSym("s4"), 31, 30}, 1320270815},
		[]any{[]any{alSym("v-sminv"), alSym("b16"), 0, 1}, 1311877152},
		[]any{[]any{alSym("v-sminv"), alSym("h8"), 2, 3}, 1316071522},
		[]any{[]any{alSym("v-sminv"), alSym("s4"), 4, 5}, 1320265892},
		[]any{[]any{alSym("v-sminv"), alSym("b8"), 6, 7}, 238135526},
		[]any{[]any{alSym("v-smaxv"), alSym("b16"), 31, 30}, 1311812575},
		[]any{[]any{alSym("v-smaxv"), alSym("h4"), 8, 9}, 242264360},
		[]any{[]any{alSym("v-smaxv"), alSym("s4"), 10, 11}, 1320200554},
		[]any{[]any{alSym("v-addp-d"), 31, 30}, 1592900575},
		[]any{[]any{alSym("v-faddp-d"), 1, 2}, 2121324609},
		[]any{[]any{alSym("v-dup-gpr"), alSym("b8"), 0, 16}, 234950144},
		[]any{[]any{alSym("v-dup-gpr"), alSym("b16"), 1, 17}, 1308692001},
		[]any{[]any{alSym("v-dup-gpr"), alSym("h4"), 2, 3}, 235015266},
		[]any{[]any{alSym("v-dup-gpr"), alSym("h8"), 4, 5}, 1308757156},
		[]any{[]any{alSym("v-dup-gpr"), alSym("s2"), 6, 7}, 235146470},
		[]any{[]any{alSym("v-dup-gpr"), alSym("s4"), 30, 0}, 1308888094},
		[]any{[]any{alSym("v-dup-gpr"), alSym("d2"), 31, 16}, 1309150751},
		[]any{[]any{alSym("v-dup-elt"), alSym("d2"), 0, 31, 0}, 1309149152},
		[]any{[]any{alSym("v-dup-elt"), alSym("d2"), 1, 2, 1}, 1310196801},
		[]any{[]any{alSym("v-dup-elt"), alSym("s4"), 3, 4, 3}, 1310459011},
		[]any{[]any{alSym("v-dup-elt"), alSym("s2"), 5, 6, 0}, 235144389},
		[]any{[]any{alSym("v-dup-s"), 0, 1, 3}, 1578894368},
		[]any{[]any{alSym("v-dup-s"), 30, 31, 0}, 1577322494},
		[]any{[]any{alSym("v-dup-d"), 2, 3, 1}, 1578632290},
		[]any{[]any{alSym("v-dup-d"), 31, 30, 0}, 1577584607},
		[]any{[]any{alSym("v-umov-b"), 0, 1, 15}, 236928032},
		[]any{[]any{alSym("v-umov-b"), 16, 31, 0}, 234962928},
		[]any{[]any{alSym("v-umov-b"), 17, 31, 8}, 236011505},
		[]any{[]any{alSym("v-umov-h"), 2, 3, 7}, 236862562},
		[]any{[]any{alSym("v-umov-s"), 4, 5, 3}, 236731556},
		[]any{[]any{alSym("v-umov-d"), 6, 7, 1}, 1310211302},
		[]any{[]any{alSym("v-umov-d"), 16, 31, 0}, 1309163504},
		[]any{[]any{alSym("v-smov-b"), 0, 1, 15}, 1310665760},
		[]any{[]any{alSym("v-smov-b"), 16, 31, 0}, 1308700656},
		[]any{[]any{alSym("v-smov-h"), 2, 3, 7}, 1310600290},
		[]any{[]any{alSym("v-smov-s"), 4, 5, 3}, 1310469284},
		[]any{[]any{alSym("v-movi0"), 31}, 1862329375},
		[]any{[]any{alSym("v-movi0"), 0}, 1862329344},
		[]any{[]any{alSym("ldr-rq"), 0, 1, 2, 0}, 1021470752},
		[]any{[]any{alSym("ldr-rq"), 3, 4, 5, 1}, 1021671555},
		[]any{[]any{alSym("str-rq"), 6, 7, 8, 0}, 1017669862},
		[]any{[]any{alSym("str-rq"), 30, 16, 17, 1}, 1018264094},
	}
}

// NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
// 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
// fixnum) and register-offset scales other than 0/1.
func xaBeA64NeonBadForms() any {
	return []any{
		[]any{alSym("v-mul"), alSym("d2"), 0, 1, 2},
		[]any{alSym("v-mla"), alSym("d2"), 0, 1, 2},
		[]any{alSym("v-addv"), alSym("s2"), 0, 1},
		[]any{alSym("v-addv"), alSym("d2"), 0, 1},
		[]any{alSym("v-sminv"), alSym("d2"), 0, 1},
		[]any{alSym("v-orr"), alSym("s4"), 0, 1, 2},
		[]any{alSym("v-fadd"), alSym("b16"), 0, 1, 2},
		[]any{alSym("v-fmla"), alSym("h8"), 0, 1, 2},
		[]any{alSym("v-add"), alSym("q4"), 0, 1, 2},
		[]any{alSym("v-add"), alSym("s4"), 32, 0, 0},
		[]any{alSym("v-ushr"), alSym("b16"), 0, 1, 0},
		[]any{alSym("v-ushr"), alSym("b16"), 0, 1, 9},
		[]any{alSym("v-usra"), alSym("d2"), 0, 1, 65},
		[]any{alSym("v-dup-elt"), alSym("d2"), 0, 1, 2},
		[]any{alSym("v-dup-elt"), alSym("b16"), 0, 1, 16},
		[]any{alSym("v-umov-b"), 0, 1, 16},
		[]any{alSym("v-smov-s"), 0, 1, 4},
		[]any{alSym("v-dup-d"), 0, 1, 2},
		[]any{alSym("v-movi0"), 32},
		[]any{alSym("ldr-rq"), 0, 1, 2, 2},
		[]any{alSym("v-dup-gpr"), alSym("x2"), 0, 1},
		[]any{alSym("v-mov"), 0, 32},
		[]any{alSym("v-umov-d"), 0, 1, 18014398509481984},
		[]any{alSym("v-umov-b"), 0, 1, 144115188075855872},
		[]any{alSym("v-dup-elt"), alSym("d2"), 0, 1, 1152921504606846975},
	}
}

// Collect the table entries whose encoding differs from LLVM or which the checker rejects.
func xaBeA64NeonEncLoop(tbl any, acc any) any {
	if (tbl == nil) {
		return reverse(acc)
	} else {
		ins := alHead(alHead(tbl))
		want := nth(1, alHead(tbl))
		got := xaBeA64InstWord(ins, 0, map[any]any{})
		errs := xaBeA64ChkOneInst(ins, 0, nil)
		return xaBeA64NeonEncLoop(
			alTail(tbl),
			func() any { if (alEqual(got, want) && (errs == nil)) { return acc }; return alCons([]any{ins, want, got, errs}, acc) }(),
		)
	}
}

// Collect the forms of `forms` that the checker wrongly accepts.
func xaBeA64NeonBadLoop(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		return xaBeA64NeonBadLoop(
			alTail(forms),
			func() any { if (xaBeA64ChkOneInst(alHead(forms), 0, nil) == nil) { return alCons(alHead(forms), acc) }; return acc }(),
		)
	}
}

// Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element.
func xaBeA64InsMatchP(ins any, pat any) any {
	if (pat == nil) {
		return (ins == nil)
	} else if (!pairp(ins)) {
		return nil
	} else if (alEq(alHead(pat), alSym("_")) || alEqual(alHead(pat), alHead(ins))) {
		return xaBeA64InsMatchP(alTail(ins), alTail(pat))
	} else {
		return nil
	}
}

// Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p).
func xaBeA64IrMatchP(ir any, pat any) any {
	if (ir == nil) {
		return nil
	} else if alTruthy(xaBeA64InsMatchP(alHead(ir), pat)) {
		return true
	} else {
		return xaBeA64IrMatchP(alTail(ir), pat)
	}
}

// Concatenate a module's per-function IR lists.
func xaBeA64NeonCatIrs(irs any, acc any) any {
	if (irs == nil) {
		return acc
	} else {
		return xaBeA64NeonCatIrs(alTail(irs), xaAppendFast(acc, alHead(irs)))
	}
}

// Collect the patterns no instruction of `ir` matches.
func xaBeA64NeonMissingLoop(ir any, pats any, acc any) any {
	if (pats == nil) {
		return reverse(acc)
	} else {
		return xaBeA64NeonMissingLoop(
			ir,
			alTail(pats),
			func() any { if alTruthy(xaBeA64IrMatchP(ir, alHead(pats))) { return acc }; return alCons(alHead(pats), acc) }(),
		)
	}
}

// AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
// the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
func xaBeA64NeonSelftestSrc() any {
	return "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (o (vec i8 16)) (v.or e a))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))"
}

// NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand).
func xaBeA64NeonLowerPats() any {
	return []any{
		[]any{alSym("v-fmla"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-fmul"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-fadd"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-fcmeq"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-movi0"), alSym("_")},
		[]any{alSym("v-dup-d"), alSym("_"), alSym("_"), 1},
		[]any{alSym("v-dup-elt"), alSym("d2"), alSym("_"), 31, 0},
		[]any{alSym("v-faddp-d"), alSym("_"), alSym("_")},
		[]any{alSym("v-fmla"), alSym("s4"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-fcvtl"), alSym("_"), alSym("_")},
		[]any{alSym("v-fcvtl2"), 30, alSym("_")},
		[]any{alSym("fcvt-sd"), alSym("_"), 31},
		[]any{alSym("v-mul"), alSym("s4"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-mla"), alSym("s4"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-add"), alSym("s4"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-sxtl"), alSym("_"), alSym("_")},
		[]any{alSym("v-smov-s"), alSym("_"), alSym("_"), 2},
		[]any{alSym("v-addv"), alSym("s4"), 31, alSym("_")},
		[]any{alSym("v-smov-s"), alSym("_"), 31, 0},
		[]any{alSym("v-dup-gpr"), alSym("b16"), alSym("_"), alSym("_")},
		[]any{alSym("v-cmeq"), alSym("b16"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-orr"), alSym("b16"), alSym("_"), alSym("_"), alSym("_")},
		[]any{alSym("v-ushr"), alSym("b16"), 31, alSym("_"), 7},
		[]any{alSym("v-usra"), alSym("h8"), 31, 31, 7},
		[]any{alSym("v-usra"), alSym("s4"), 31, 31, 14},
		[]any{alSym("v-usra"), alSym("d2"), 31, 31, 28},
		[]any{alSym("v-umov-b"), alSym("_"), 31, 0},
		[]any{alSym("v-umov-b"), 17, 31, 8},
		[]any{alSym("add-r-lsl"), alSym("_"), alSym("_"), 17, 8},
		[]any{alSym("v-sminv"), alSym("b16"), 31, alSym("_")},
		[]any{alSym("v-smaxv"), alSym("b16"), 31, alSym("_")},
		[]any{alSym("v-smov-b"), alSym("_"), 31, 0},
		[]any{alSym("v-addp-d"), 31, alSym("_")},
		[]any{alSym("v-umov-d"), alSym("_"), 31, 0},
		[]any{alSym("v-umov-d"), alSym("_"), alSym("_"), 1},
	}
}

// Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
// it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
func xaBeA64NeonLowerCheck(fastP any) any {
	pr := xaAirParseStr(xaBeA64NeonSelftestSrc())
	cr := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), fastP, true) }; return xaAirErr(alCat("parse: ", alStr(alTail(pr)))) }()
	ir := func() any { if alTruthy(xaAirErrP(cr)) { return nil }; return xaBeA64NeonCatIrs(nth(0, alTail(cr)), nil) }()
	if alTruthy(xaAirErrP(cr)) {
		return []any{alSym("compile"), alTail(cr)}
	} else if (alTruthy(xaBeA64IrMatchP(ir, []any{alSym("v-mul"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")})) ||
		alTruthy(xaBeA64IrMatchP(ir, []any{alSym("v-mla"), alSym("d2"), alSym("_"), alSym("_"), alSym("_")}))) {
		return []any{alSym("i64-mul-not-emulated")}
	} else {
		return xaBeA64NeonMissingLoop(
			ir,
			func() any { if alTruthy(fastP) { return xaBeA64NeonLowerPats() }; return alCons([]any{alSym("ldr-rq"), alSym("_"), alSym("_"), alSym("_"), 0}, alCons([]any{alSym("str-rq"), alSym("_"), alSym("_"), alSym("_"), 0}, xaBeA64NeonLowerPats())) }(),
			nil,
		)
	}
}

// AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
// both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
func xaBeA64NeonSelftest() any {
	encBad := xaBeA64NeonEncLoop(xaBeA64NeonEncTable(), nil)
	chkBad := xaBeA64NeonBadLoop(xaBeA64NeonBadForms(), nil)
	fullBad := xaBeA64NeonLowerCheck(nil)
	fastBad := xaBeA64NeonLowerCheck(true)
	if ((encBad == nil) && (chkBad == nil) && (fullBad == nil) && (fastBad == nil)) {
		return true
	} else {
		panic(alCat("a64 NEON selftest failed: ", formatSexp(
	[]any{
		alSym("enc"),
		encBad,
		alSym("chk"),
		chkBad,
		alSym("full"),
		fullBad,
		alSym("fast"),
		fastBad,
	},
)))
	}
}

// Selftest helper: generate dense AIR switch arm text `(k (blk))` for keys lo..hi-1.
func xaBeA64JtblArmsText(k any, hi any, blk any, acc any) any {
	if (k >= hi) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xaBeA64JtblArmsText(
			alWrap((k + 1)),
			hi,
			blk,
			alCons(alCat("(", alCat(alStr(k), alCat(" (", alCat(blk, "))")))), acc),
		)
	}
}

// Selftest helper: true when an AArch64 IR list contains `(cmp-i _ imm)`.
func xaBeA64IrHasCmpIP(ir any, imm any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alEq(alHead(alHead(ir)), alSym("cmp-i")) &&
		alEqual(nth(2, alHead(ir)), imm)) {
		return true
	} else {
		return xaBeA64IrHasCmpIP(alTail(ir), imm)
	}
}

// Self-test for AArch64 cold-safepoint l.alloc, direct jump-tables (incl. i8 mask safety),
// shifted-reg/madd/cmp-select isel fusions, new D/Q pair + shifted-ALU encodings, and peephole wins.
func xaBeA64P4CodegenSelftest() any {
	encOk := ((xaBeA64InstWord([]any{alSym("stp-d-off"), 8, 9, 29, -2}, 0, nil) == 1832855464) &&
		(xaBeA64InstWord([]any{alSym("ldp-d-off"), 8, 9, 29, -2}, 0, nil) == 1837049768) &&
		(xaBeA64InstWord([]any{alSym("stp-q-off"), 0, 1, 0, 2}, 0, nil) == 2902524928) &&
		(xaBeA64InstWord([]any{alSym("ldp-q-off"), 0, 1, 1, -2}, 0, nil) == 2910782496) &&
		(xaBeA64InstWord([]any{alSym("add-r-lsr"), 0, 1, 2, 5}, 0, nil) == 2336363552) &&
		(xaBeA64InstWord([]any{alSym("add-r-asr"), 0, 1, 2, 5}, 0, nil) == 2340557856) &&
		(xaBeA64InstWord([]any{alSym("sub-r-lsr"), 0, 1, 2, 5}, 0, nil) == 3410105376) &&
		(xaBeA64InstWord([]any{alSym("sub-r-asr"), 0, 1, 2, 5}, 0, nil) == 3414299680) &&
		(xaBeA64InstWord([]any{alSym("and-r-lsl"), 0, 1, 2, 5}, 0, nil) == 2315392032) &&
		(xaBeA64InstWord([]any{alSym("and-r-lsr"), 0, 1, 2, 5}, 0, nil) == 2319586336) &&
		(xaBeA64InstWord([]any{alSym("and-r-asr"), 0, 1, 2, 5}, 0, nil) == 2323780640) &&
		(xaBeA64InstWord([]any{alSym("orr-r-lsl"), 0, 1, 2, 5}, 0, nil) == 2852262944) &&
		(xaBeA64InstWord([]any{alSym("orr-r-lsr"), 0, 1, 2, 5}, 0, nil) == 2856457248) &&
		(xaBeA64InstWord([]any{alSym("orr-r-asr"), 0, 1, 2, 5}, 0, nil) == 2860651552) &&
		(xaBeA64InstWord([]any{alSym("eor-r-lsl"), 0, 1, 2, 5}, 0, nil) == 3389133856) &&
		(xaBeA64InstWord([]any{alSym("eor-r-lsr"), 0, 1, 2, 5}, 0, nil) == 3393328160) &&
		(xaBeA64InstWord([]any{alSym("eor-r-asr"), 0, 1, 2, 5}, 0, nil) == 3397522464))
	cspSrc := "(air-module a64_csp_test\n              (func cons5 ((a val) (b val) (c val) (d val) (e val) (f f64)) -> (val f64)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p1 (i 8) a)\n                  (l.store (type val) p1 (i 16) b)\n                  (= (v1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p2 (i 8) c)\n                  (l.store (type val) p2 (i 16) d)\n                  (= (v2 val) (l.tag p2 (i 1)))\n                  (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p3 (i 8) v1)\n                  (l.store (type val) p3 (i 16) e)\n                  (= (v3 val) (l.tag p3 (i 1)))\n                  (= (p4 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p4 (i 8) v2)\n                  (l.store (type val) p4 (i 16) v3)\n                  (= (v4 val) (l.tag p4 (i 1)))\n                  (ret v4 f))))"
	cspPr := xaAirParseStr(cspSrc)
	cspMod := func() any { if alTruthy(alHead(cspPr)) { return alTail(cspPr) }; return func() any { panic(alCat("a64 csp parse: ", alTail(cspPr))) }() }()
	cspTgt := xaAirRaTargetA64()
	cspMir := xaBeA64BuildMir(alHead(xaAirModFuncs(cspMod)), cspTgt)
	cspRa := xaAirRaAllocateOpts(nth(0, cspMir), cspTgt, true)
	cspCr := xaBeA64CompileModOpts(cspMod, map[any]any{}, xaCmodNew(), nil, true)
	cspIr := func() any { if alTruthy(xaAirErrP(cspCr)) { return nil }; return nth(0, nth(0, alTail(cspCr))) }()
	cspOk := alAnd(
		(!alTruthy(xaAirErrP(cspCr))),
		func() any {
			return alAnd(
				pairp(xaAirRaResSavePlan(cspRa)),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(cspIr, alSym("bl")),
						func() any {
							return xaBeA64IrHasOpP(cspIr, alSym("stp-off"))
						},
					)
				},
			)
		},
	)
	jtblSrc := stringJoin(
		[]any{
			"(air-module a64_jtbl_mask",
			"(func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
			"(= (x i8) (l.and a (i 128))) (switch x",
			xaBeA64JtblArmsText(0, 64, "b0", nil),
			"(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
			"(block bd () (ret (i 42))))",
			"(func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
			"(= (x i64) (l.and a (i 7))) (switch x",
			xaBeA64JtblArmsText(0, 8, "b0", nil),
			"(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))",
		},
		" ",
	)
	jtPr := xaAirParseStr(jtblSrc)
	jtCr := func() any { if alTruthy(alHead(jtPr)) { return xaBeA64CompileModOpts(alTail(jtPr), map[any]any{}, xaCmodNew(), nil, true) }; return xaAirErr("jt parse") }()
	jtIrs := func() any { if alTruthy(xaAirErrP(jtCr)) { return nil }; return nth(0, alTail(jtCr)) }()
	jtOk := alAnd(
		pairp(jtIrs),
		func() any {
			return alAnd(
				pairp(alTail(jtIrs)),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(nth(0, jtIrs), alSym("ldr-rx")),
						func() any {
							return alAnd(
								xaBeA64IrHasCmpIP(nth(0, jtIrs), 129),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(nth(1, jtIrs), alSym("ldr-rx")),
										func() any {
											return (!(alTruthy(xaBeA64IrHasCmpIP(nth(1, jtIrs), 8))))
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
	fusSrc := "(air-module a64_fus_test\n              (func fus_all ((a i64) (b i64) (c i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((a i64) (b i64) (c i64))\n                  (= (lt b1) (l.ult a (i 4)))\n                  (= (cl i64) (l.select lt a (i 4)))\n                  (= (sh i64) (l.shl b (i 5)))\n                  (= (xr i64) (l.xor cl sh))\n                  (= (sh2 i64) (l.shr xr (i 16)))\n                  (= (bf i64) (l.and sh2 (i 127)))\n                  (= (p1 i64) (l.mul a b))\n                  (= (m1 i64) (l.add p1 bf))\n                  (= (p2 i64) (l.mul b c))\n                  (= (m2 i64) (l.sub m1 p2))\n                  (= (ng i64) (l.sub (i 0) m2))\n                  (ret ng))))"
	fusPr := xaAirParseStr(fusSrc)
	fusCr := func() any { if alTruthy(alHead(fusPr)) { return xaBeA64CompileModOpts(alTail(fusPr), map[any]any{}, xaCmodNew(), nil, true) }; return xaAirErr("fus parse") }()
	fusIr := func() any { if alTruthy(xaAirErrP(fusCr)) { return nil }; return nth(0, nth(0, alTail(fusCr))) }()
	fusOk := alAnd(
		(!alTruthy(xaAirErrP(fusCr))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(fusIr, alSym("cset"))))),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(fusIr, alSym("csel")),
						func() any {
							return alAnd(
								xaBeA64IrHasOpP(fusIr, alSym("eor-r-lsl")),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(fusIr, alSym("ubfm")),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(fusIr, alSym("madd")),
												func() any {
													return alAnd(
														xaBeA64IrHasOpP(fusIr, alSym("msub")),
														func() any {
															return xaBeA64IrHasOpP(fusIr, alSym("neg-r"))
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
	pOut := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "p4_fn"},
			[]any{alSym("mov-rr"), 1, 0},
			[]any{alSym("and-bm"), 1, 1, 0, 2},
			[]any{alSym("add-i"), 2, 0, 14},
			[]any{alSym("add-i"), 2, 0, 14},
			[]any{alSym("movz"), 16, 6152, 0},
			[]any{alSym("movz"), 16, 6152, 0},
			[]any{alSym("ubfm"), 3, 0, 16, 63},
			[]any{alSym("and-bm"), 3, 3, 0, 6},
			[]any{alSym("v-smov-b"), 4, 0, 0},
			[]any{alSym("sbfm"), 4, 4, 0, 7},
			[]any{alSym("add-i"), 5, 0, 1},
			[]any{alSym("mov-rr"), 6, 5},
			[]any{alSym("mov-rr"), 5, 1},
			[]any{alSym("tst-bm"), 0, 61, 0},
			[]any{alSym("bcond"), "eq", 101},
			[]any{alSym("lbl"), 100},
			[]any{alSym("b"), 102},
			[]any{alSym("lbl"), 101},
			[]any{alSym("stur-q"), 30, 29, -32},
			[]any{alSym("ldur-q"), 30, 29, -32},
			[]any{alSym("ldur-q"), 1, 0, 0},
			[]any{alSym("ldur-q"), 2, 0, 16},
			[]any{alSym("ldur-x"), 0, 0, 0},
			[]any{alSym("ldur-x"), 1, 0, 8},
			[]any{alSym("stur-x"), 1, 2, 8},
			[]any{alSym("stur-x"), 3, 2, 16},
			[]any{alSym("add-r"), 7, 0, 1},
			[]any{alSym("ldur-x"), 7, 7, 0},
			[]any{alSym("add-r-lsl"), 8, 0, 1, 3},
			[]any{alSym("ldur-x"), 8, 8, 0},
			[]any{alSym("mov-rr"), 2, 1},
			[]any{alSym("cmp-i"), 2, 7},
			[]any{alSym("bcond"), "eq", 102},
			[]any{alSym("and-bm"), 2, 2, 0, 2},
			[]any{alSym("mov-rr"), 16, 2},
			[]any{alSym("stur-x"), 16, 29, -48},
			[]any{alSym("lbl"), 102},
			[]any{alSym("movz"), 0, 7, 0},
			[]any{alSym("str-x"), 31, 28, 224},
			[]any{alSym("ret")},
		},
	)
	ld65k := reverse(xaBeA64EmitLoadOffOnto(alSym("x"), 16, 28, 65496, 17, nil))
	peepOk := alAnd(
		xaBeA64IrHasExactOpP(pOut, []any{alSym("and-bm"), 1, 0, 0, 2}),
		func() any {
			return alAnd(
				(xaBeA64IrCountOpLoop(pOut, alSym("add-i"), 0) == 2),
				func() any {
					return alAnd(
						(xaBeA64IrCountOpLoop(pOut, alSym("movz"), 0) == 2),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(pOut, []any{alSym("ubfm"), 3, 0, 16, 22}),
								func() any {
									return alAnd(
										(!(alTruthy(xaBeA64IrHasOpP(pOut, alSym("sbfm"))))),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(pOut, []any{alSym("add-i"), 6, 0, 1}),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(pOut, []any{alSym("tbnz"), 0, 3, 102}),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeA64IrHasOpP(pOut, alSym("tst-bm"))))),
																func() any {
																	return alAnd(
																		(!(alTruthy(xaBeA64IrHasExactOpP(pOut, []any{alSym("ldur-q"), 30, 29, -32})))),
																		func() any {
																			return alAnd(
																				xaBeA64IrHasExactOpP(pOut, []any{alSym("ldp-q-off"), 1, 2, 0, 0}),
																				func() any {
																					return alAnd(
																						xaBeA64IrHasExactOpP(pOut, []any{alSym("ldur-x"), 0, 0, 0}),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasExactOpP(pOut, []any{alSym("ldur-x"), 1, 0, 8}),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasExactOpP(pOut, []any{alSym("stp-off"), 1, 3, 2, 1}),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasExactOpP(pOut, []any{alSym("stur-x"), 2, 29, -48}),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasExactOpP(pOut, []any{alSym("ldr-rx"), 7, 0, 1, 0}),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasExactOpP(pOut, []any{alSym("ldr-rx"), 8, 0, 1, 1}),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasExactOpP(pOut, []any{alSym("cmp-i"), 1, 7}),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasExactOpP(pOut, []any{alSym("and-bm"), 2, 1, 0, 2}),
																																				func() any {
																																					return alAnd(
																																						(xaListLen(ld65k) == 2),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(ld65k, []any{alSym("add-i12"), 16, 28, 15}),
																																								func() any {
																																									return xaBeA64IrHasExactOpP(ld65k, []any{alSym("ldr-x"), 16, 16, 4056})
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
	badLdp := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("ldp-off"), 1, 1, 29, -2}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	if (alTruthy(encOk) &&
		alTruthy(cspOk) &&
		alTruthy(jtOk) &&
		alTruthy(fusOk) &&
		alTruthy(peepOk) &&
		(alHead(badLdp) == nil)) {
		return true
	} else {
		panic(alCat("a64 p4 codegen selftest failed: ", formatSexp(
	[]any{
		alSym("enc"),
		encOk,
		alSym("csp"),
		cspOk,
		alSym("jt"),
		jtOk,
		alSym("fus"),
		fusOk,
		alSym("peep"),
		peepOk,
		alSym("bad-ldp"),
		alHead(badLdp),
		alSym("p-out"),
		pOut,
	},
)))
	}
}

// Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
// full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
func xaBeA64Selftest() any {
	_tailFrameCheck := xaBeX64TailFrameSelftest(true)
	wRet := xaBeA64InstWord([]any{alSym("ret")}, 4194480, nil)
	wSvc := xaBeA64InstWord([]any{alSym("svc"), 0}, 4194480, nil)
	wCmpAsr63 := xaBeA64InstWord([]any{alSym("cmp-r-asr63"), 16, 0}, 4194480, nil)
	wCmpsp := xaBeA64InstWord([]any{alSym("cmp-sp"), 31, 16}, 4194480, nil)
	wCnt := xaBeA64InstWord([]any{alSym("cnt-8b"), 31, 31}, 4194480, nil)
	wAddext := xaBeA64InstWord([]any{alSym("add-ext"), 31, 31, 16}, 4194480, nil)
	wSubext := xaBeA64InstWord([]any{alSym("sub-ext"), 31, 31, 16}, 4194480, nil)
	wBrk := xaBeA64InstWord([]any{alSym("brk"), 1}, 4194480, nil)
	wDccvau := xaBeA64InstWord([]any{alSym("dc-cvau"), 16}, 4194480, nil)
	wIcivau := xaBeA64InstWord([]any{alSym("ic-ivau"), 16}, 4194480, nil)
	wCtr := xaBeA64InstWord([]any{alSym("mrs-ctr-el0"), 11}, 4194480, nil)
	lblsT := alPut(map[any]any{}, "t", alCons(4259840, nil))
	wAdrp := xaBeA64AdrpWords(0, "t", 4194480, lblsT)
	encOk := ((wRet == 3596551104) &&
		(wSvc == 3556769793) &&
		(wCmpAsr63 == 3951099423) &&
		(wCmpsp == 3945817087) &&
		(wCnt == 237001727) &&
		(wAddext == 2335204351) &&
		(wSubext == 3408946175) &&
		(wBrk == 3558866976) &&
		(wDccvau == 3574299440) &&
		(wIcivau == 3574297904) &&
		(wCtr == 3577413675) &&
		(alHead(wAdrp) == 2415919232) &&
		(alTail(wAdrp) == 2432696320))
	_e1 := func() any { if alTruthy(encOk) { return nil }; return func() any { panic(alCat("enc-ok failed: cmp-asr63=", alStr(wCmpAsr63))) }() }()
	rawElf := xaBeA64EmitRawElf(
		[]any{
			[]any{alSym("label"), "_start"},
			[]any{alSym("movz"), 0, 42, 0},
			[]any{alSym("movz"), 8, 93, 0},
			[]any{alSym("svc"), 0},
			[]any{alSym("ret")},
		},
	)
	seg2Elf := xaBeA64EmitElf(
		[]any{
			[]any{alSym("lbl"), "_start"},
			[]any{alSym("adr-lbl"), 0, "msg"},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("movz"), 8, 94, 0},
			[]any{alSym("svc"), 0},
		},
		[]any{[]any{alSym("lbl"), "msg"}, []any{alSym("bytes"), "ok"}, []any{alSym("zeros"), 6}},
		0,
	)
	_e2 := func() any { if ((alHead(rawElf) > 120) && (alHead(seg2Elf) > 65536)) { return nil }; return func() any { panic("elf size check failed") }() }()
	pr := xaAirParseStr(xaBeA64SelftestSrc())
	hmod := func() any { if alTruthy(alHead(pr)) { return alTail(pr) }; return func() any { panic(alCat("selftest parse error: ", alTail(pr))) }() }()
	lr := xaAirH2lMod(hmod)
	lmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	cmod0 := xaCmodNew()
	fmap := alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "reg_fixes", []any{"xfn_reg_fixes", "xclo_reg_fixes", 3}), "m3_features", []any{"xfn_m3_features", "xclo_m3_features", 2}), "tail_fp_swap", []any{"xfn_tail_fp_swap", "xclo_tail_fp_swap", 2}), "tail_fp_target", []any{"xfn_tail_fp_target", "xclo_tail_fp_target", 2}), "sys_demo", []any{"xfn_sys_demo", "xclo_sys_demo", 3}), "arena_catch_mv", []any{"xfn_arena_catch_mv", "xclo_arena_catch_mv", 2}), "simd_mem", []any{"xfn_simd_mem", "xclo_simd_mem", 2}), "fp10_mix", []any{"xfn_fp10_mix", "xclo_fp10_mix", 11}), "arith_ops", []any{"xfn_arith_ops", "xclo_arith_ops", 4}), "helper", []any{"xfn_helper", "xclo_helper", 7})
	crFull := xaBeA64CompileModOpts(lmod, fmap, cmod0, nil, nil)
	crFast := xaBeA64CompileModOpts(lmod, fmap, cmod0, true, nil)
	_fullChk := func() any { if alTruthy(xaAirErrP(crFull)) { return func() any { panic(alTail(crFull)) }() }; return nil }()
	_fastChk := func() any { if alTruthy(xaAirErrP(crFast)) { return func() any { panic(alTail(crFast)) }() }; return nil }()
	prPriv := xaAirParseStr(xaBeA64SelftestPrivSrc())
	privMod := func() any { if alTruthy(alHead(prPriv)) { return alTail(prPriv) }; return func() any { panic(alCat("priv parse error: ", alTail(prPriv))) }() }()
	crPriv := xaBeA64CompileModOpts(privMod, fmap, cmod0, nil, true)
	_privChk := func() any { if alTruthy(xaAirErrP(crPriv)) { return func() any { panic(alTail(crPriv)) }() }; return nil }()
	irs := nth(0, alTail(crFull))
	pirs := nth(0, alTail(crPriv))
	irArith := nth(1, irs)
	irReg := nth(8, irs)
	irSys := nth(0, pirs)
	irOk := alAnd(
		xaBeA64IrHasOpP(irArith, alSym("smulh")),
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(irArith, alSym("cmp-r-asr63")),
				func() any {
					return alAnd(
						xaBeA64IrHasLblRefP(irArith, "rt_sb_stack_err"),
						func() any {
							return alAnd(
								xaBeA64IrHasOpP(irArith, alSym("fadd-d")),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(irArith, alSym("fcvtzs-xd")),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(irSys, alSym("svc")),
												func() any {
													return alAnd(
														xaBeA64IrHasLblDefP(irSys, "my_sys_alias"),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeA64IrHasLblRefP(irSys, "rt_sb_stack_err")))),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(irReg, []any{alSym("fmov-dx"), 30, 17}),
																		func() any {
																			return ((!(alTruthy(xaBeA64IrHasExactOpP(irReg, []any{alSym("fmov-dx"), 30, 16})))) &&
																				(xaBeA64IrCountOpLoop(irReg, alSym("fcvt-ds"), 0) == 1))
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
	_e3 := func() any { if alTruthy(irOk) { return nil }; return func() any { panic("ir-ok check failed") }() }()
	mfr := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		nil,
		nil,
		alPut(map[any]any{}, 0, -32),
		-48,
		-64,
		-80,
		-96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	}
	mfn := xaAirMkFn("m", nil, nil, nil, nil, nil, map[any]any{}, nil, map[any]any{}, nil)
	cvtVm := alPut(alPut(map[any]any{}, "fx", 1), "d", 0)
	cvtLm := alPut(alPut(map[any]any{}, 1, "d0"), 0, []any{alSym("raw-slot"), 0})
	cvtCtx := []any{
		fmap,
		map[any]any{},
		cvtLm,
		cvtVm,
		mfr,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
	}
	cvtIns := xaAirMkInst(
		[]any{[]any{"d", "i64"}},
		"l.cvt.i64.f64",
		[]any{[]any{alSym("var"), "fx"}},
		nil,
		nil,
		nil,
	)
	cvtIr := reverse(nth(0, xaBeA64LowerInst(cvtIns, 0, mfn, cvtCtx, []any{nil, nil, cmod0})))
	cvtOk := alAnd(
		xaBeA64IrHasExactOpP(cvtIr, []any{alSym("adds-i"), 31, 17, 1}),
		func() any {
			return (!(alTruthy(xaBeA64IrHasExactOpP(cvtIr, []any{alSym("adds-i"), 17, 17, 1}))))
		},
	)
	_e4a := func() any { if alTruthy(cvtOk) { return nil }; return func() any { panic("l.cvt.i64.f64 spilled dst check failed") }() }()
	casVm := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0)
	casLm := alPut(alPut(alPut(alPut(alPut(map[any]any{}, 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0")
	casIr := reverse(
		nth(
			0,
			xaBeA64EmitAtomic(
				"cas",
				"i64",
				[]any{[]any{"d", "i64"}, []any{"ok", "b1"}},
				[]any{
					[]any{alSym("var"), "p"},
					[]any{alSym("i"), 0},
					[]any{alSym("var"), "o"},
					[]any{alSym("var"), "n"},
				},
				casLm,
				casVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	casOk := ((!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -48})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -64})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -80})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("str-x"), 11, 31, 0})))))
	_e4b := func() any { if alTruthy(casOk) { return nil }; return func() any { panic("l.cas x11 preservation check failed") }() }()
	lepSt := xaBeA64LoadExtraParams(true, nil, mfr, []any{nil, nil, cmod0})
	_e4c := func() any { if alTruthy(xaBeA64IrHasExactOpP(nth(0, lepSt), []any{alSym("str-x"), 31, 28, 200})) { return nil }; return func() any { panic("load-extra-params stale [x28+200] check failed") }() }()
	qfR := xaBeA64InitQval(f64(1.5), 0, 0, cmod0, nil)
	qvR := xaBeA64InitQval(xaBeA64NormQval([]any{10, []any{20, 30}}), 0, 0, cmod0, nil)
	_e4d := func() any {
		if (alTruthy(xaBeA64IrHasExactOpP(nth(2, qfR), []any{alSym("add-i"), 0, 0, 5})) &&
			(nth(0, qvR) >= 4)) {
			return nil
		} else {
			panic("init-qval f64/nested-vec check failed")
		}
	}()
	sg17Ir := reverse(nth(0, xaBeA64StoreGpr(alCons(alSym("mem"), -300), 17, []any{nil, nil, cmod0})))
	_e4e := func() any {
		if (alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("str-x"), 16, 31, 0})) &&
			alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("ldr-x"), 16, 31, 0})) &&
			alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("str-x"), 17, 16, 0}))) {
			return nil
		} else {
			panic("store-gpr x17 deep-slot x16 save/restore check failed")
		}
	}()
	_e4f := func() any {
		if (alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stp-pre"), 14, 15, 31, -2})) &&
			alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("ldp-post"), 14, 15, 31, 2})) &&
			(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 14, 29, -80}))))) {
			return nil
		} else {
			panic("emit-atomic t2/t3 stack save check failed")
		}
	}()
	spOffIr := reverse(xaBeA64EmitStoreOffOnto(alSym("x"), 17, 31, -300, 31, nil))
	_e4g := func() any { if alTruthy(xaBeA64IrHasExactOpP(spOffIr, []any{alSym("sub-i"), 15, 31, 284})) { return nil }; return func() any { panic("emit-store-off-onto rn=31 offset adjust check failed") }() }()
	_e4h := func() any { if (alTruthy(xaBeA64RawStrAlignOkP(24)) && alTruthy(xaBeA64BcloAlignOkP())) { return nil }; return func() any { panic("raw string / static closure .data 8-byte alignment check failed") }() }()
	badChk := xaBeA64CheckIrOpts([]any{[]any{alSym("lbl"), "f"}, []any{alSym("ret")}}, nil, 0, nil)
	badBig := xaBeA64CheckIrOpts(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("movz"), 0, alBigInt("184467440737095516160"), 0},
			[]any{alSym("ret")},
		},
		nil,
		0,
		true,
	)
	badStl := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("stlxr-x"), 8, 8, 9}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	badOrd := xaBeA64CheckIrOpts(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("ret")},
		},
		true,
		0,
		true,
	)
	m4bSysOk := (alEqual(xaBeA64SysNum("fchmod"), 52) &&
		alEqual(xaBeA64SysNum("fchmodat"), 53) &&
		alEqual(xaBeA64SysNum("prctl"), 167) &&
		alEqual(xaBeA64SysNum("accept4"), 242) &&
		alEqual(xaBeA64SysNum("prlimit64"), 261) &&
		alEqual(xaBeA64SysNum("seccomp"), 277) &&
		alEqual(xaBeA64SysNum("statx"), 291) &&
		alEqual(xaBeA64SysNum("close_range"), 436))
	m4bSrc := "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
	m4bPr := xaAirParseStr(m4bSrc)
	m4bMod := func() any { if alTruthy(alHead(m4bPr)) { return alTail(m4bPr) }; return func() any { panic(alCat("m4b a64 parse: ", alTail(m4bPr))) }() }()
	m4bCr := xaBeA64CompileModOpts(m4bMod, fmap, cmod0, nil, true)
	_m4bChk := func() any { if alTruthy(xaAirErrP(m4bCr)) { return func() any { panic(alTail(m4bCr)) }() }; return nil }()
	m4bIrs := nth(0, alTail(m4bCr))
	irAl := nth(0, m4bIrs)
	irFl := nth(1, m4bIrs)
	irSy := nth(2, m4bIrs)
	trIr := xaBeA64TrampolineIr()
	trStubs := []any{
		[]any{alSym("lbl"), "rt_sigaction_ign_pipe"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_init_main_stk"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w1s_init_heap"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_intern_buf"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "xa_init_program"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_freeze_const_globals"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_cons"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_sandbox_worker_main"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_find_export"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_string_to_number"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_parse_lisp"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_args_list"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_car"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_cdr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_reverse"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_apply_list"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_format_sexp"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_write_cstr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_gc_run"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_notfn"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_arity"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_arity_clo"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_type"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_i64_val"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_not_vec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_sb_stack_err"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_catch_depth"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_arena_unwind_to"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_arena_unwind_to_depth"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_vec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_fatal_str"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_file_arg"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_aln_file_arg"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_aln_manifest"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_env_telemetry"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_validate_flags"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_run_repl"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_run_comp_daemon"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_emit_result"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_print_profile"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w2s_jit_cli_exec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w2s_jit_cli_cleanup"},
		[]any{alSym("ret")},
	}
	trElf := xaBeA64EmitElf(
		xaAppendFast(trIr, trStubs),
		xaAppendFast(
			xaBeA64RtDataFor(nil),
			[]any{
				[]any{alSym("lbl"), "xa_exports_table"},
				[]any{alSym("u64"), 0},
				[]any{alSym("u64"), 0},
				[]any{alSym("u64"), 0},
				[]any{alSym("lbl"), "xa_prof_table"},
				[]any{alSym("u64"), 0},
			},
		),
		0,
	)
	shkUPr := xaAirParseStr("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))")
	shkU := func() any { if alTruthy(alHead(shkUPr)) { return alTail(shkUPr) }; return func() any { panic("shk_u parse") }() }()
	shkRt := xaBeA64ShakeRtFns(shkU, xaAirRtCoreMod("aarch64"), nil)
	shkFns := xaAirModFuncs(shkRt)
	m4bOk := alAnd(
		m4bSysOk,
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(irAl, alSym("stp-pre")),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(irAl, alSym("sub-i")),
						func() any {
							return alAnd(
								alHead(xaBeA64CheckIrOpts(irAl, nil, 0, nil)),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(irFl, alSym("mrs-ctr-el0")),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(irFl, alSym("dc-cvau")),
												func() any {
													return alAnd(
														xaBeA64IrHasOpP(irFl, alSym("dsb-ish")),
														func() any {
															return alAnd(
																xaBeA64IrHasOpP(irFl, alSym("ic-ivau")),
																func() any {
																	return alAnd(
																		xaBeA64IrHasOpP(irFl, alSym("isb")),
																		func() any {
																			return alAnd(
																				alHead(xaBeA64CheckIrOpts(irFl, nil, 0, nil)),
																				func() any {
																					return alAnd(
																						xaBeA64IrHasOpP(irSy, alSym("svc")),
																						func() any {
																							return alAnd(
																								alHead(xaBeA64CheckIrOpts(irSy, nil, 0, nil)),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasLblDefP(trIr, "rt_call_clo"),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasLblDefP(trIr, "rt_tail_guard"),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasLblDefP(trIr, "rt_tail_guard_chk"),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasLblDefP(trIr, "rt_call_clo_vec"),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasLblDefP(trIr, "rt_clone_thread"),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasLblDefP(trIr, "rt_jit_invoke_tramp"),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasLblDefP(trIr, "rt_sb_longjmp"),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasLblDefP(trIr, "rt_b_xa_try"),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasLblDefP(trIr, "rt_try_catch"),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasLblDefP(trIr, "rt_unwind_return"),
																																												func() any {
																																													return alAnd(
																																														(alHead(trElf) > 65536),
																																														func() any {
																																															return alAnd(
																																																nth(3, xaBeA64RtAbi("rt_b_i64_vec_ref")),
																																																func() any {
																																																	return alAnd(
																																																		alEqual(nth(1, xaBeA64RtAbi("rt_call_clo_vec")), 2),
																																																		func() any {
																																																			return alAnd(
																																																				alEqual(nth(1, xaBeA64RtAbi("rt_clone_thread")), 4),
																																																				func() any {
																																																					return alAnd(
																																																						alEqual(nth(1, xaBeA64RtAbi("rt_jit_invoke_tramp")), 7),
																																																						func() any {
																																																							return alAnd(
																																																								alEqual(nth(1, xaBeA64RtAbi("rt_sb_longjmp")), 1),
																																																								func() any {
																																																									return alAnd(
																																																										(!(xaAirRtFindFn(shkFns, "rt_b_cons") == nil)),
																																																										func() any {
																																																											return alAnd(
																																																												(!(xaAirRtFindFn(shkFns, "rt_gc_run") == nil)),
																																																												func() any {
																																																													return alAnd(
																																																														(xaAirRtFindFn(shkFns, "rt_b_reverse") == nil),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasExactOpP(trIr, []any{alSym("movz"), 17, 65520, 0}),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaBeA64IrHasExactOpP(trIr, []any{alSym("movk"), 17, 253, 1}),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeA64IrHasExactOpP(trIr, []any{alSym("str-x"), 17, 16, 4040}),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaBeA64IrHasExactOpP(trIr, []any{alSym("mov-rr"), 17, 31}),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeA64IrHasExactOpP(trIr, []any{alSym("cmp-r"), 16, 17}),
																																																																								func() any {
																																																																									return alAnd(
																																																																										(!(alTruthy(xaBeA64IrHasExactOpP(trIr, []any{alSym("cmp-r"), 16, 31})))),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaBeA64IrHasLblDefP(trIr, ".La_ccv_nomv"),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaBeA64IrHasLblDefP(trIr, ".La_ccv_stk_ok"),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaBeA64IrHasLblDefP(trIr, ".La_cli_chk_raw"),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaBeA64IrHasLblDefP(xaBeA64RtDataFor(nil), "rt_opt_sbworker"),
																																																																																		func() any {
																																																																																			return xaBeA64IrHasExactOpP(
																																																																																				alTail(xaBeA64InitProgramIr(cmod0, "helper", fmap)),
																																																																																				[]any{alSym("bcond"), "ne", ".La_skip_top"},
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
				},
			)
		},
	)
	limOk := alAnd(
		xaBeA64MvOffOkP(11),
		func() any {
			return alAnd(
				(!alTruthy(xaBeA64MvOffOkP(12))),
				func() any {
					return alAnd(
						xaBeA64FpRetCountOkP(8),
						func() any {
							return alAnd(
								(!alTruthy(xaBeA64FpRetCountOkP(9))),
								func() any {
									return alAnd(
										xaBeA64ExtraArgSlotOkP(1023, alSym("gpr")),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64ExtraArgSlotOkP(1024, alSym("gpr"))))),
												func() any {
													return alAnd(
														xaBeA64ExtraArgSlotOkP(1022, alSym("simd")),
														func() any {
															return (!(alTruthy(xaBeA64ExtraArgSlotOkP(1023, alSym("simd")))))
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
	erNojit := xaBeA64ExtraRoots(cmod0, nil, nil)
	erJit := xaBeA64ExtraRoots(cmod0, nil, true)
	stubsNj := xaBeA64UnusedJitCliStubs(shkRt)
	gateOk := alAnd(
		(!(alTruthy(xaBeA64InListP("rt_sandbox_worker_main", erNojit)))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erNojit)))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erNojit)))),
						func() any {
							return alAnd(
								xaBeA64InListP("rt_cli_file_arg", erNojit),
								func() any {
									return alAnd(
										xaBeA64InListP("rt_cli_aln_file_arg", erNojit),
										func() any {
											return alAnd(
												xaBeA64InListP("rt_cli_emit_result", erNojit),
												func() any {
													return alAnd(
														xaBeA64InListP("rt_b_format_sexp", erNojit),
														func() any {
															return alAnd(
																xaBeA64InListP("rt_b_parse_lisp", erNojit),
																func() any {
																	return alAnd(
																		xaBeA64InListP("rt_cli_args_list", erNojit),
																		func() any {
																			return alAnd(
																				xaBeA64InListP("rt_sandbox_worker_main", erJit),
																				func() any {
																					return alAnd(
																						xaBeA64InListP("rt_w2s_jit_cli_exec", erJit),
																						func() any {
																							return alAnd(
																								xaBeA64InListP("rt_w2s_jit_cli_cleanup", erJit),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasLblDefP(stubsNj, "rt_sandbox_worker_main"),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_exec"),
																												func() any {
																													return xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_cleanup")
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
								},
							)
						},
					)
				},
			)
		},
	)
	rxVm := alPut(alPut(alPut(map[any]any{}, "v", 2), "i", 1), "b", 0)
	rxLm := alPut(alPut(alPut(map[any]any{}, 2, "x2"), 1, "x1"), 0, "x0")
	rxL64 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxL32 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
				},
				"i32",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxL1 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxLf64 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("fpr"), 0),
				[]any{
					[]any{alSym("imm-type"), "f64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"f64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxS64 := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxS32 := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxD16 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxSc3 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 3},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	shiftB := []any{alSym("var"), "b"}
	shiftD := alCons(alSym("gpr"), 2)
	shift5 := []any{alSym("imm-i"), 5}
	shiftSt := []any{nil, nil, cmod0}
	shiftOk := (alEqual(alHead(xaBeA64EmitShift("shl", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("ubfm"), 2, 0, 59, 58}}) &&
		alEqual(alHead(xaBeA64EmitShift("shr", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("ubfm"), 2, 0, 5, 63}}) &&
		alEqual(alHead(xaBeA64EmitShift("sar", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("sbfm"), 2, 0, 5, 63}}) &&
		alEqual(alHead(xaBeA64EmitShift("sar", "i8", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{
			[]any{alSym("sbfm"), 2, 2, 0, 7},
			[]any{alSym("sbfm"), 2, 2, 5, 63},
			[]any{alSym("sbfm"), 2, 2, 0, 7},
			[]any{alSym("mov-rr"), 2, 0},
		}) &&
		alEqual(alHead(xaBeA64EmitShift(
			"shl",
			"i64",
			shiftD,
			shiftB,
			[]any{alSym("imm-i"), 64},
			rxLm,
			rxVm,
			mfr,
			map[any]any{},
			shiftSt,
		)), []any{[]any{alSym("mov-rr"), 2, 0}}))
	rxOk := alAnd(
		alEqual(xaBeA64InstWord([]any{alSym("ldr-rx"), 0, 1, 2, 1}, 0, map[any]any{}), 4167202848),
		func() any {
			return alAnd(
				alEqual(xaBeA64InstWord([]any{alSym("ldrsw-rx"), 0, 1, 2, 1}, 0, map[any]any{}), 3097655328),
				func() any {
					return alAnd(
						alEqual(xaBeA64InstWord([]any{alSym("str-rx"), 0, 1, 2, 0}, 0, map[any]any{}), 4163004448),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(rxL64, []any{alSym("ldr-rx"), 2, 0, 1, 1}),
								func() any {
									return alAnd(
										(xaListLen(rxL64) == 1),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(rxL32, []any{alSym("ldrsw-rx"), 2, 0, 1, 1}),
												func() any {
													return alAnd(
														(xaBeA64IrCountOpLoop(rxL32, alSym("sbfm"), 0) == 0),
														func() any {
															return alAnd(
																xaBeA64IrHasExactOpP(rxL1, []any{alSym("ldr-rx"), 2, 0, 1, 0}),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(rxLf64, []any{alSym("ldr-rd"), 0, 0, 1, 1}),
																		func() any {
																			return alAnd(
																				xaBeA64IrHasExactOpP(rxS64, []any{alSym("str-rx"), 2, 0, 1, 1}),
																				func() any {
																					return alAnd(
																						(xaListLen(rxS64) == 1),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasExactOpP(rxS32, []any{alSym("str-rw"), 2, 0, 1, 1}),
																								func() any {
																									return alAnd(
																										(xaListLen(rxS32) == 1),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasExactOpP(rxD16, []any{alSym("add-i"), 16, 0, 16}),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasExactOpP(rxD16, []any{alSym("ldr-rx"), 2, 16, 1, 1}),
																														func() any {
																															return alAnd(
																																(!(alTruthy(xaBeA64IrHasOpP(rxSc3, alSym("ldr-rx"))))),
																																func() any {
																																	return alAnd(
																																		alHead(xaBeA64CheckIrOpts(
																																			alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxL64, []any{[]any{alSym("ret")}})),
																																			nil,
																																			0,
																																			true,
																																		)),
																																		func() any {
																																			return alAnd(
																																				alHead(xaBeA64CheckIrOpts(
																																					alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxL32, []any{[]any{alSym("ret")}})),
																																					nil,
																																					0,
																																					true,
																																				)),
																																				func() any {
																																					return alHead(xaBeA64CheckIrOpts(
																																						alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxS64, []any{[]any{alSym("ret")}})),
																																						nil,
																																						0,
																																						true,
																																					))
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
	cbzLbls := alPut(map[any]any{}, "t", alCons(4194488, true))
	wCbz := xaBeA64InstWord([]any{alSym("cbz"), 0, "t"}, 4194480, cbzLbls)
	wCbnz := xaBeA64InstWord([]any{alSym("cbnz"), 1, "t"}, 4194480, cbzLbls)
	wCbzFar := xaBeA64CbzFarWords(nil, 0, "t", 4194480, cbzLbls)
	badCbz := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("cbz"), 31, "f"}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	widenCbz := xaBeA64LayoutCodeFixpoint(
		[]any{
			[]any{alSym("lbl"), "s"},
			[]any{alSym("cbz"), 0, "far"},
			[]any{alSym("zeros"), 1048580},
			[]any{alSym("lbl"), "far"},
			[]any{alSym("ret")},
		},
		0,
		0,
	)
	rtFullPr := xaAirRtFullModAndLblMap("aarch64")
	rtShkPr := xaAirRtShakenModAndLblMapOpts("aarch64", shkU, nil, nil)
	r3Src := "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= ((h i64) (ov b1)) (l.mul.ovf x (i 3)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))"
	r3Pr := xaAirParseStr(r3Src)
	r3Mod := func() any { if alTruthy(alHead(r3Pr)) { return alTail(r3Pr) }; return func() any { panic(alCat("r3 parse: ", alTail(r3Pr))) }() }()
	r3Fmap := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "mem_ops", []any{"xfn_mem_ops", "xclo_mem_ops", 3}), "tbz_demo", []any{"xfn_tbz_demo", "xclo_tbz_demo", 2}), "leaf_mulh", []any{"xfn_leaf_mulh", "xclo_leaf_mulh", 2}), "leaf_need_frame", []any{"xfn_leaf_need_frame", "xclo_leaf_need_frame", 2}), "leaf_ok", []any{"xfn_leaf_ok", "xclo_leaf_ok", 3})
	r3Cr := xaBeA64CompileModOpts(r3Mod, r3Fmap, cmod0, nil, true)
	_r3Chk := func() any { if alTruthy(xaAirErrP(r3Cr)) { return func() any { panic(alTail(r3Cr)) }() }; return nil }()
	r3Irs := nth(0, alTail(r3Cr))
	irLeafOk := nth(0, r3Irs)
	irLeafFr := nth(1, r3Irs)
	irLeafMulh := nth(2, r3Irs)
	irTbz := nth(3, r3Irs)
	irMem := nth(4, r3Irs)
	lfFn := nth(1, xaAirModFuncs(r3Mod))
	lf2p := xaBeA64CompileFnOpts(lfFn, r3Fmap, map[any]any{}, cmod0, nil, true)
	lfId2p := xaCmodXcmid(nth(1, alTail(lf2p)))
	irHelper := nth(0, irs)
	skipForms := []any{
		[]any{alSym("lbl"), "s"},
		[]any{alSym("bcond"), "eq", "e"},
		[]any{alSym("zeros"), 4096},
		[]any{alSym("lbl"), "e"},
		[]any{alSym("ret")},
	}
	skipLay := xaBeA64LayoutCodeFixpoint(skipForms, 0, 0)
	wTbz := xaBeA64InstWord([]any{alSym("tbz"), 0, 3, "t"}, 4194480, cbzLbls)
	wTbnz := xaBeA64InstWord([]any{alSym("tbnz"), 1, 35, "t"}, 4194480, cbzLbls)
	wTbzFar := xaBeA64TbzFarWords(nil, 0, 3, "t", 4194480, cbzLbls)
	badTbz := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("tbz"), 0, 64, "f"}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	badNumlbl := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("b"), 999999}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	widenTbz := xaBeA64LayoutCodeFixpoint(
		[]any{
			[]any{alSym("lbl"), "s"},
			[]any{alSym("tbz"), 0, 3, "far"},
			[]any{alSym("zeros"), 32772},
			[]any{alSym("lbl"), "far"},
			[]any{alSym("ret")},
		},
		0,
		0,
	)
	lblNewR := xaBeA64NewLbl(".Ltst_", []any{nil, nil, cmod0})
	blkLblR := xaBeA64AllocBlkLbls(0, 2, map[any]any{}, cmod0)
	xaoTbzLoc := xaBeA64EncTextXao(
		[]any{
			[]any{alSym("lbl"), "fn_t"},
			[]any{alSym("lbl"), 12345},
			[]any{alSym("tbz"), 0, 3, 12345},
			[]any{alSym("ret")},
		},
	)
	xaoTbzExt := xaBeA64EncTextXao([]any{[]any{alSym("lbl"), "fn_e"}, []any{alSym("tbnz"), 1, 33, "ext_tgt"}, []any{alSym("ret")}})
	mhVm := alPut(alPut(alPut(map[any]any{}, "b", 2), "a", 1), "d", 0)
	mhLm := alPut(alPut(alPut(map[any]any{}, 2, []any{alSym("raw-slot"), 2}), 1, []any{alSym("raw-slot"), 1}), 0, []any{alSym("raw-slot"), 0})
	mhFr := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		nil,
		nil,
		alPut(alPut(alPut(map[any]any{}, 2, -32), 1, -24), 0, -16),
		-48,
		-64,
		-80,
		-96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	}
	mhCtx := []any{
		fmap,
		map[any]any{},
		mhLm,
		mhVm,
		mhFr,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
	}
	mhIns := xaAirMkInst(
		[]any{[]any{"d", "i64"}},
		"l.umulh",
		[]any{[]any{alSym("var"), "a"}, []any{alSym("var"), "b"}},
		nil,
		nil,
		nil,
	)
	mhIr := reverse(nth(0, xaBeA64LowerInst(mhIns, 0, mfn, mhCtx, []any{nil, nil, cmod0})))
	mirNoHnd := xaBeA64BuildMir(nth(0, xaAirModFuncs(r3Mod)), xaAirRaTargetA64())
	mirWHnd := xaBeA64BuildMir(nth(4, xaAirModFuncs(lmod)), xaAirRaTargetA64())
	r4Ok := alAnd(
		alEq(nth(2, skipLay), skipForms),
		func() any {
			return alAnd(
				numberp(alHead(lblNewR)),
				func() any {
					return alAnd(
						numberp(alGet(alHead(blkLblR), 0)),
						func() any {
							return alAnd(
								numberp(alGet(alHead(blkLblR), 1)),
								func() any {
									return alAnd(
										alEqual(nth(2, xaoTbzLoc), []any{alCons("fn_t", 0)}),
										func() any {
											return alAnd(
												(nth(3, xaoTbzLoc) == nil),
												func() any {
													return alAnd(
														alEqual(nth(3, xaoTbzExt), []any{[]any{"TEXT_REL_A64_JUMP26", 4, "ext_tgt"}}),
														func() any {
															return alAnd(
																(alHead(badTbz) == nil),
																func() any {
																	return alAnd(
																		(alHead(badNumlbl) == nil),
																		func() any {
																			return alAnd(
																				(wTbz == 907542592),
																				func() any {
																					return alAnd(
																						(wTbnz == 3071803457),
																						func() any {
																							return alAnd(
																								(alHead(wTbzFar) == 924319808),
																								func() any {
																									return alAnd(
																										(alTail(wTbzFar) == 335544321),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasOpP(nth(2, widenTbz), alSym("tbz-far")),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeA64IrHasOpP(irLeafMulh, alSym("stp-pre"))))),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasOpP(irLeafMulh, alSym("smulh")),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasOpP(irLeafMulh, alSym("umulh")),
																																		func() any {
																																			return alAnd(
																																				(!(alTruthy(xaBeA64IrHasOpP(irLeafMulh, alSym("stur-x"))))),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasExactOpP(mhIr, []any{alSym("ldur-x"), 16, 29, -24}),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(mhIr, []any{alSym("ldur-x"), 17, 29, -32}),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasExactOpP(mhIr, []any{alSym("umulh"), 16, 16, 17}),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasExactOpP(mhIr, []any{alSym("stur-x"), 16, 29, -16}),
																																												func() any {
																																													return alAnd(
																																														(xaListLen(mhIr) == 4),
																																														func() any {
																																															return alAnd(
																																																(!(alTruthy(xaBeA64IrHasExactOpP(mhIr, []any{alSym("stur-x"), 11, 29, -48})))),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64IrHasExactOpP(irLeafOk, []any{alSym("str-x"), 31, 28, 224}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64IrHasExactOpP(irHelper, []any{alSym("str-x"), 16, 28, 224}),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64IrHasOpP(irHelper, alSym("stp-off")),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64IrHasOpP(irHelper, alSym("ldp-off")),
																																																								func() any {
																																																									return alAnd(
																																																										(!(alTruthy(xaBeA64IrHasOpP(irTbz, alSym("and-bm"))))),
																																																										func() any {
																																																											return alAnd(
																																																												xaBeA64IrHasOpP(irTbz, alSym("tbnz")),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64IrHasOpP(irTbz, alSym("tbz")),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasExactOpP(trIr, []any{alSym("movz"), 21, 64, 1}),
																																																																func() any {
																																																																	return ((!(nth(0, mirNoHnd) == nil)) && (!(nth(0, mirWHnd) == nil)))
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
				},
			)
		},
	)
	r3Ok := alAnd(
		(wCbz == 3019898944),
		func() any {
			return alAnd(
				(wCbnz == 3036676161),
				func() any {
					return alAnd(
						(alHead(wCbzFar) == 3036676160),
						func() any {
							return alAnd(
								(alTail(wCbzFar) == 335544321),
								func() any {
									return alAnd(
										(alHead(badCbz) == nil),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(nth(2, widenCbz), alSym("cbz-far")),
												func() any {
													return alAnd(
														alHas(alTail(rtFullPr), "rt_call_clo_vec"),
														func() any {
															return alAnd(
																(!(xaAirRtFindFn(xaAirModFuncs(alHead(rtShkPr)), "rt_b_cons") == nil)),
																func() any {
																	return alAnd(
																		alHas(alTail(rtShkPr), "rt_gc_entry"),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeA64IrHasOpP(irReg, alSym("stp-pre"))))),
																				func() any {
																					return alAnd(
																						(!(alTruthy(xaBeA64IrHasOpP(irLeafOk, alSym("stp-pre"))))),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasOpP(irLeafFr, alSym("stp-pre")),
																								func() any {
																									return alAnd(
																										(lfId2p == (xaCmodXcmid(cmod0) + 3)),
																										func() any {
																											return alAnd(
																												alOr(
																													xaBeA64IrHasOpP(irLeafOk, alSym("cbz")),
																													func() any {
																														return xaBeA64IrHasOpP(irLeafOk, alSym("cbnz"))
																													},
																												),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasOpP(irArith, alSym("csel")),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasOpP(irLeafOk, alSym("csel")),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasExactOpP(irLeafOk, []any{alSym("csel"), 0, 16, 31, "ne"}),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasOpP(irMem, alSym("ldr-x")),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasOpP(irMem, alSym("str-x")),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasOpP(irMem, alSym("cbz")),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasOpP(irMem, alSym("subs-i")),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasOpP(irMem, alSym("ldr-b")),
																																												func() any {
																																													return alAnd(
																																														xaBeA64IrHasOpP(irMem, alSym("str-b")),
																																														func() any {
																																															return alAnd(
																																																xaBeA64RtNogcP("rt_b_lt"),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64RtNogcP("rt_b_gt"),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64RtNogcP("rt_b_le"),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64RtNogcP("rt_b_ge"),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64RtNogcP("rt_b_num_eq"),
																																																								func() any {
																																																									return alAnd(
																																																										xaBeA64RtNogcP("rt_b_nth"),
																																																										func() any {
																																																											return alAnd(
																																																												xaBeA64RtNogcP("rt_f64_both"),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64RtNogcP("rt_big_cmp_abs"),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64RtNogcP("rt_el_core"),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaBeA64RtNogcP("rt_ryu_ent_mv"),
																																																																		func() any {
																																																																			return ((!alTruthy(xaBeA64RtNogcP("rt_b_int"))) &&
																																																																				(!alTruthy(xaBeA64RtNogcP("rt_b_f64_to_int"))) &&
																																																																				(!alTruthy(xaBeA64RtNogcP("rt_b_string_to_number"))) &&
																																																																				(!alTruthy(xaBeA64RtNogcP("rt_b_string_ref"))) &&
																																																																				(!alTruthy(xaBeA64RtNogcP("rt_b_elt"))))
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
						},
					)
				},
			)
		},
	)
	sbTrIr := xaBeA64TrampSbIr()
	irClo := nth(4, irs)
	abiF64str := xaBeA64RtAbi("rt_f64_to_str_raw")
	bm0 := xaBeA64EncodeBitmask(6148914691236517205)
	immBm0 := reverse(xaBeA64EmitImm64Onto(0, 6148914691236517205, nil))
	peepIn := []any{
		[]any{alSym("lbl"), "fn"},
		[]any{alSym("mov-rr"), 0, 0},
		[]any{alSym("add-i"), 1, 1, 0},
		[]any{alSym("sub-i"), 2, 2, 0},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 10},
		[]any{alSym("stur-x"), 2, 29, -16},
		[]any{alSym("ldur-x"), 3, 29, -16},
		[]any{alSym("mov-rr"), 3, 2},
		[]any{alSym("mov-rr"), 2, 3},
		[]any{alSym("stur-x"), 4, 29, -24},
		[]any{alSym("ldur-x"), 4, 29, -24},
		[]any{alSym("stur-x"), 31, 29, -16},
		[]any{alSym("ldur-x"), 0, 29, -16},
		[]any{alSym("ret")},
	}
	peepOut := xaBeA64Peephole(peepIn)
	sd16Ir := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	ovfAddR := xaBeA64EmitAluOvfCore(
		alSym("add-ovf"),
		alCons(alSym("gpr"), 0),
		nil,
		nil,
		[]any{alSym("var"), "b"},
		[]any{alSym("imm-i"), 42},
		rxLm,
		rxVm,
		mfr,
		map[any]any{},
		[]any{nil, nil, cmod0},
	)
	addcNegR := xaBeA64EmitAluOvfCore(
		alSym("add-c"),
		alCons(alSym("gpr"), 0),
		nil,
		nil,
		[]any{alSym("var"), "b"},
		[]any{alSym("imm-i"), -1},
		rxLm,
		rxVm,
		mfr,
		map[any]any{},
		[]any{nil, nil, cmod0},
	)
	fmaVm := alPut(alPut(alPut(alPut(map[any]any{}, "c", 3), "b", 2), "a", 1), "d", 0)
	fmaLm := alPut(alPut(alPut(alPut(map[any]any{}, 3, []any{alSym("raw-slot"), 0}), 2, "d2"), 1, "d1"), 0, "d0")
	fmaIr := reverse(
		nth(
			0,
			xaBeA64EmitFma(
				alCons(alSym("gpr"), -1),
				"f64",
				[]any{alSym("var"), "a"},
				[]any{alSym("var"), "b"},
				[]any{alSym("var"), "c"},
				fmaLm,
				fmaVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	r5Src := "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))"
	r5Pr := xaAirParseStr(r5Src)
	r5Mod := func() any { if alTruthy(alHead(r5Pr)) { return alTail(r5Pr) }; return func() any { panic(alCat("r5 parse: ", alTail(r5Pr))) }() }()
	r5Fmap := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "r5_trap_leaf", []any{"xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1}), "r5_f64str", []any{"xfn_r5_f64str", "xclo_r5_f64str", 1}), "r5_mcp_big", []any{"xfn_r5_mcp_big", "xclo_r5_mcp_big", 2}), "r5_mcp24", []any{"xfn_r5_mcp24", "xclo_r5_mcp24", 2}), "r5_tst", []any{"xfn_r5_tst", "xclo_r5_tst", 1})
	r5Cr := xaBeA64CompileModOpts(r5Mod, r5Fmap, cmod0, nil, true)
	_r5Chk := func() any { if alTruthy(xaAirErrP(r5Cr)) { return func() any { panic(alTail(r5Cr)) }() }; return nil }()
	r5Irs := nth(0, alTail(r5Cr))
	irR5Tst := nth(0, r5Irs)
	irR5Mcp := nth(1, r5Irs)
	irR5McpBig := nth(2, r5Irs)
	irR5F64 := nth(3, r5Irs)
	irR5Trap := nth(4, r5Irs)
	shkF64 := xaBeA64ShakeRtFns(r5Mod, xaAirRtFullMod("aarch64"), nil)
	r1Src := "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))"
	r1Pr := xaAirParseStr(r1Src)
	r1Mod := func() any { if alTruthy(alHead(r1Pr)) { return alTail(r1Pr) }; return func() any { panic(alCat("r1 parse: ", alTail(r1Pr))) }() }()
	r1Fmap := alPut(alPut(alPut(alPut(map[any]any{}, "r1_udiv32", []any{"xfn_r1_udiv32", "xclo_r1_udiv32", 2}), "r1_urem16", []any{"xfn_r1_urem16", "xclo_r1_urem16", 2}), "r1_udiv8", []any{"xfn_r1_udiv8", "xclo_r1_udiv8", 2}), "r1_cret", []any{"xfn_r1_cret", "xclo_r1_cret", 2})
	r1Cr := xaBeA64CompileModOpts(r1Mod, r1Fmap, cmod0, nil, true)
	_r1Chk := func() any { if alTruthy(xaAirErrP(r1Cr)) { return func() any { panic(alTail(r1Cr)) }() }; return nil }()
	r1Irs := nth(0, alTail(r1Cr))
	irR1Cr := nth(0, r1Irs)
	irR1U8 := nth(1, r1Irs)
	irR1R16 := nth(2, r1Irs)
	irR1U32 := nth(3, r1Irs)
	r1AuwIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("bl"), "rt_arena_unwind_to"}, 0)
	r1MvcIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("str-x"), 16, 28, 216}, 0)
	r1MvmIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("str-x"), 16, 28, 224}, 0)
	wbOnlyPr := xaAirParseStr("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
	wbOnlyMod := func() any { if alTruthy(alHead(wbOnlyPr)) { return alTail(wbOnlyPr) }; return func() any { panic(alCat("wb parse: ", alTail(wbOnlyPr))) }() }()
	wbOnlyRefs := xaBeA64ShakeScanModFns(xaAirModFuncs(wbOnlyMod), nil)
	r1Ok := alAnd(
		(r1AuwIdx >= 0),
		func() any {
			return alAnd(
				(r1AuwIdx < r1MvcIdx),
				func() any {
					return alAnd(
						(r1AuwIdx < r1MvmIdx),
						func() any {
							return alAnd(
								xaBeA64InListP("rt_rem_slot", wbOnlyRefs),
								func() any {
									return ((xaBeA64IrIndexOp(irR1U8, alSym("udiv"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1U8, alSym("udiv"), 0) < xaBeA64IrIndexOp(irR1U8, alSym("sbfm"), 0)) &&
										(xaBeA64IrIndexOp(irR1R16, alSym("msub"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1R16, alSym("msub"), 0) < xaBeA64IrIndexOp(irR1R16, alSym("sbfm"), 0)) &&
										(xaBeA64IrIndexOp(irR1U32, alSym("udiv"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1U32, alSym("udiv"), 0) < xaBeA64IrIndexOp(irR1U32, alSym("sbfm"), 0)))
								},
							)
						},
					)
				},
			)
		},
	)
	btblA64 := xaBeA64X86dataToA64Loop(
		[]any{[]any{0, "xa_exports_table"}, []any{46, 0}, []any{46, 1112817986}, []any{46, 0}},
		nil,
	)
	pkSst := xaBeA64StreamAddFnIr(
		[]any{
			[]any{alSym("lbl"), "_start"},
			[]any{alSym("lbl"), 1},
			[]any{alSym("adr-lbl"), 0, "msg"},
			[]any{alSym("cbz"), 0, 1},
			[]any{alSym("bcond"), "eq", "ext_miss"},
			[]any{alSym("movz"), 8, 93, 0},
			[]any{alSym("svc"), 0},
		},
		0,
		xaBeA64StreamNew(0, nil),
	)
	pkCh0 := xaBeA64StreamFinishChunk(pkSst)
	pkCh1 := xaBeA64StreamFinishChunk(
		xaBeA64StreamAddFnIr(
			[]any{[]any{alSym("lbl"), "ext_miss"}, []any{alSym("ret")}},
			0,
			xaBeA64StreamNew(0, nil),
		),
	)
	pkElf := xaBeA64ParMergePacked(
		[]any{pkCh0, pkCh1},
		[]any{[]any{alSym("lbl"), "msg"}, []any{alSym("bytes"), "ok"}, []any{alSym("zeros"), 6}},
		0,
	)
	r5Ok := alAnd(
		xaBeA64PackedFarUnconditionalSelftest(),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("ldur-x"), 0, 29, -240}),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("bl"), "rt_arena_unwind_to_depth"}),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("bl"), "rt_arena_unwind_to"})))),
								func() any {
									return alAnd(
										xaBeA64InListP("rt_arena_unwind_to_depth", erNojit),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(irClo, []any{alSym("blr"), 16}),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(irClo, []any{alSym("bl"), "rt_call_clo"}),
														func() any {
															return alAnd(
																alEqual(nth(1, abiF64str), 1),
																func() any {
																	return alAnd(
																		(nth(2, abiF64str) == nil),
																		func() any {
																			return alAnd(
																				alEqual(nth(3, abiF64str), true),
																				func() any {
																					return alAnd(
																						(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_f64_to_str_raw") == nil)),
																						func() any {
																							return alAnd(
																								(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_ryu_format") == nil)),
																								func() any {
																									return alAnd(
																										alEqual(xaBeA64InstWord([]any{alSym("madd"), 0, 1, 2, 3}, 0, map[any]any{}), 2600602656),
																										func() any {
																											return alAnd(
																												(!(bm0 == nil)),
																												func() any {
																													return alAnd(
																														(nth(0, bm0) == 0),
																														func() any {
																															return alAnd(
																																(xaListLen(immBm0) == 1),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasOpP(immBm0, alSym("orr-bm0")),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 3, 2}),
																																				func() any {
																																					return alAnd(
																																						(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 0, 0})))),
																																						func() any {
																																							return alAnd(
																																								(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 2, 3})))),
																																								func() any {
																																									return alAnd(
																																										(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("add-i"), 1, 1, 0})))),
																																										func() any {
																																											return alAnd(
																																												(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("b"), 10})))),
																																												func() any {
																																													return alAnd(
																																														(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("ldur-x"), 4, 29, -24})))),
																																														func() any {
																																															return alAnd(
																																																xaBeA64IrHasExactOpP(peepOut, []any{alSym("stur-x"), 31, 29, -16}),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64IrHasExactOpP(peepOut, []any{alSym("ldur-x"), 0, 29, -16}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64IrHasExactOpP(sd16Ir, []any{alSym("add-i"), 16, 0, 16}),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64IrHasExactOpP(sd16Ir, []any{alSym("str-rx"), 2, 16, 1, 1}),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64IrHasOpP(reverse(nth(0, alTail(ovfAddR))), alSym("adds-i")),
																																																								func() any {
																																																									return alAnd(
																																																										(!(alTruthy(xaBeA64IrHasOpP(reverse(nth(0, alTail(addcNegR))), alSym("subs-i"))))),
																																																										func() any {
																																																											return alAnd(
																																																												(!(alTruthy(xaBeA64IrHasOpP(fmaIr, alSym("stur-d"))))),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64IrHasExactOpP(fmaIr, []any{alSym("fmadd-d"), 30, 1, 2, 30}),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasOpP(irR5Tst, alSym("tst-bm")),
																																																																func() any {
																																																																	return alAnd(
																																																																		(!(alTruthy(xaBeA64IrHasOpP(irR5Tst, alSym("and-bm"))))),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeA64IrHasOpP(irR5Mcp, alSym("ldp-off")),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaBeA64IrHasOpP(irR5Mcp, alSym("stp-off")),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeA64IrHasOpP(irR5Mcp, alSym("ldr-x")),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaBeA64IrHasOpP(irR5Mcp, alSym("str-x")),
																																																																										func() any {
																																																																											return alAnd(
																																																																												(!(alTruthy(xaBeA64IrHasOpP(irR5Mcp, alSym("cmp-i"))))),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaBeA64IrHasOpP(irR5McpBig, alSym("cmp-i")),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaBeA64IrHasExactOpP(irR5F64, []any{alSym("bl"), "rt_f64_to_str_raw"}),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("stp-pre"), 29, 30, 31, -2}),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("mov-rr"), 29, 31}),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("bl"), "rt_err_i64_val"}),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("brk"), 0}),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_print_backtrace") == nil)),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_any") == nil)),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_tbl") == nil)),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																alEqual(nth(2, btblA64), []any{alSym("u64"), 1112817986}),
																																																																																																func() any {
																																																																																																	return alAnd((alHead(pkElf) > 65536), func() any { return r1Ok })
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
	bjPr := xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
	bjMod := func() any { if alTruthy(alHead(bjPr)) { return alTail(bjPr) }; return func() any { panic(alCat("a64 bj parse: ", alTail(bjPr))) }() }()
	bjFmap := alPut(map[any]any{}, "bj_bug", []any{"xfn_bj_bug", "xclo_bj_bug", 2})
	bjCr := xaBeA64CompileModOpts(bjMod, bjFmap, cmod0, nil, true)
	bjIr := func() any { if alTruthy(xaAirErrP(bjCr)) { return nil }; return nth(0, nth(0, alTail(bjCr))) }()
	flPeep := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-i"), 0, 0},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("mov-rr"), 2, 3},
			[]any{alSym("csel"), 2, 1, 0, "eq"},
			[]any{alSym("lbl"), 10},
		},
	)
	advOk := alAnd(
		(!alTruthy(xaAirErrP(bjCr))),
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(bjIr, alSym("cset")),
				func() any {
					return xaBeA64IrHasExactOpP(flPeep, []any{alSym("cmp-i"), 0, 0})
				},
			)
		},
	)
	if (alTruthy(xaBeA64FarUnconditionalSelftest()) &&
		alTruthy(xaBeA64NeonSelftest()) &&
		alTruthy(xaBeA64P4CodegenSelftest()) &&
		(alHead(badChk) == nil) &&
		(alHead(badBig) == nil) &&
		(alHead(badStl) == nil) &&
		(alHead(badOrd) == nil) &&
		alTruthy(m4bOk) &&
		alTruthy(limOk) &&
		alTruthy(gateOk) &&
		alTruthy(rxOk) &&
		alTruthy(shiftOk) &&
		alTruthy(r3Ok) &&
		alTruthy(r4Ok) &&
		alTruthy(r5Ok) &&
		alTruthy(advOk)) {
		return true
	} else {
		panic(alCat("a64 selftest failed: ", formatSexp(
	[]any{
		alSym("m4b"),
		m4bOk,
		alSym("lim"),
		limOk,
		alSym("gate"),
		gateOk,
		alSym("rx"),
		rxOk,
		alSym("shift"),
		shiftOk,
		alSym("r3"),
		r3Ok,
		alSym("r4"),
		r4Ok,
		alSym("r5"),
		r5Ok,
		alSym("wcbz"),
		wCbz,
		alSym("wcbnz"),
		wCbnz,
		alSym("wcfar"),
		wCbzFar,
		alSym("badcbz"),
		alHead(badCbz),
		alSym("widen"),
		xaBeA64IrHasOpP(nth(2, widenCbz), alSym("cbz-far")),
		alSym("reg-stp"),
		xaBeA64IrHasOpP(irReg, alSym("stp-pre")),
		alSym("leaf-stp"),
		xaBeA64IrHasOpP(irLeafOk, alSym("stp-pre")),
		alSym("lfr-stp"),
		xaBeA64IrHasOpP(irLeafFr, alSym("stp-pre")),
		alSym("lfid"),
		lfId2p,
		alSym("c0id"),
		xaCmodXcmid(cmod0),
		alSym("arith-csel"),
		xaBeA64IrHasOpP(irArith, alSym("csel")),
		alSym("leaf-csel"),
		xaBeA64IrHasOpP(irLeafOk, alSym("csel")),
		alSym("leaf-ir"),
		irLeafOk,
		alSym("mem-ir"),
		irMem,
		alSym("w64"),
		xaBeA64InstWord([]any{alSym("ldr-rx"), 0, 1, 2, 1}, 0, map[any]any{}),
		alSym("w32"),
		xaBeA64InstWord([]any{alSym("ldrsw-rx"), 0, 1, 2, 1}, 0, map[any]any{}),
		alSym("ws64"),
		xaBeA64InstWord([]any{alSym("str-rx"), 0, 1, 2, 0}, 0, map[any]any{}),
		alSym("l64"),
		rxL64,
		alSym("l32"),
		rxL32,
		alSym("l1"),
		rxL1,
		alSym("lf64"),
		rxLf64,
		alSym("s64"),
		rxS64,
		alSym("s32"),
		rxS32,
		alSym("d16"),
		rxD16,
		alSym("sc3"),
		rxSc3,
	},
)))
	}
}

