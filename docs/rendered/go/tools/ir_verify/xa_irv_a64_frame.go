// [Alien pure view (go) | 48 fns, 0 structs | 0 effectful]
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

// True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
// `crec-m`).
// local
func xavA64UnkPtrRegP(r int64, st []any) bool {
	return ((r >= 0) &&
		(r < 31) &&
		(!(((alAt(st, 16) | (alAt(st, 17) | (alAt(st, 18) | alAt(st, 19)))) & xavBit(r)) == 0)))
}

// True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
// local
func xavA64TcRegP(r int64, st []any) bool {
	return ((r == 28) || alHas(alAt(st, 14), r))
}

// True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
// context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
// reads is unknown, so it may hold a saved frame link or a private TC word.
// local
func xavA64FrameAddrRegP(r int64, st []any) bool {
	return ((r == 31) ||
		(r == 29) ||
		alTruthy(xavA64TcRegP(r, st)) ||
		alHas(alAt(st, 15), r) ||
		alTruthy(xavA64UnkPtrRegP(r, st)))
}

// True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
// the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
// and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
// [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
// (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
// the stack limit 504, the catch-record and arena stacks.
// local
func xavA64TcPlainSpanP(lo int64, hi int64) bool {
	return ((lo < hi) &&
		(((lo >= 144) && (hi <= 176)) ||
			((lo >= 200) && (hi <= 208)) ||
			((lo >= 216) && (hi <= 224)) ||
			((lo >= 232) && (hi <= 264)) ||
			((lo >= 320) && (hi <= 344)) ||
			((lo >= 496) && (hi <= 504)) ||
			((lo >= 512) && (hi <= 8704)) ||
			((lo >= 65496) && (hi <= 65504))))
}

// True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
// `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
// local
func xavA64TcPlainLoadP(ins []any, toff int64) bool {
	lo := alWrap((toff + xavA64LoadOff(ins)))
	return xavA64TcPlainSpanP(lo, alWrap((lo + xavA64LoadWidth(alHead(ins)))))
}

// Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
// `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
// or 0 otherwise.
func xavT2FnInBytes(fent any, lmod any) int64 {
	rawLmod := xavA64CspRawLmod(lmod)
	if ((rawLmod == nil) || (!(pairp(fent) && (xavListLen(fent) == 7)))) {
		return 0
	} else {
		t2 := xavT2FindSection(nth(6, fent))
		if (pairp(t2) &&
			(xavListLen(t2) == 7) &&
			alTruthy(fixnump(nth(3, t2))) &&
			(nth(3, t2) > 0) &&
			(nth(3, t2) <= 4096)) {
			return alWrap((8 * nth(3, t2)))
		} else {
			return 0
		}
	}
}

// Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
func xavT2InBytesMap(fents any, lmod any, acc any) any {
	if ((lmod == nil) || (!pairp(fents))) {
		return acc
	} else {
		fe := alHead(fents)
		nb := xavT2FnInBytes(fe, lmod)
		return xavT2InBytesMap(
			alTail(fents),
			lmod,
			func() any { if ((nb > 0) && stringp(nth(0, fe))) { return alPut(acc, nth(0, fe), nb) }; return acc }(),
		)
	}
}

// Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
// follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
// caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
// a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
// spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
// caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
// with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
// xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
// register-offset load with an x28 or TC pointer base or index); 0 neither.
// local
func xavA64LinkLoadKind(ins []any, st []any, t2InB int64) int64 {
	op := alHead(ins)
	w := xavA64LoadWidth(op)
	di := xavA64DynIndex(ins)
	if (w == 0) {
		return 0
	} else if (di >= 0) {
		b := xavI2(ins)
		ix := func() any { if (di < 31) { return di }; return -1 }()
		if (alTruthy(xavA64TcRegP(b, st)) || ((ix >= 0) && alTruthy(xavA64TcRegP(ix, st)))) {
			return 2
		} else if (alTruthy(xavA64FrameAddrRegP(b, st)) || ((ix >= 0) && alTruthy(xavA64FrameAddrRegP(ix, st)))) {
			return 1
		} else {
			return 0
		}
	} else {
		b := func() any {
			if (alEq(op, alSym("ldp-off")) ||
				alEq(op, alSym("ldp-post")) ||
				alEq(op, alSym("ldp-d-off")) ||
				alEq(op, alSym("ldp-q-off"))) {
				return xavI3(ins)
			} else {
				return xavI2(ins)
			}
		}()
		off := xavA64LoadOff(ins)
		isStk, boff := xavA64StkBaseOff(b, st)
		isTc, toff := xavA64TcBaseOff(b, alAt(st, 14))
		if alTruthy(isStk) {
			lo := alWrap((boff + off))
			hi := alWrap((lo + w))
			if (((hi > 0) && ((lo < 0) || (hi > t2InB))) ||
				(lo < alAt(st, 0)) ||
				(alTruthy(alAt(st, 2)) && (lo < alWrap((alAt(st, 3) + 8))) && (hi > alAt(st, 3))) ||
				alTruthy(xavA64WordBitOverlapP(alAt(st, 23), lo, hi, 4))) {
				return 1
			} else {
				return 0
			}
		} else if alTruthy(isTc) {
			if alTruthy(xavA64TcPlainLoadP(ins, toff)) {
				return 0
			} else {
				return 2
			}
		} else if ((b == 29) || alTruthy(xavA64UnkPtrRegP(b, st))) {
			return 1
		} else {
			return 0
		}
	}
}

// True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
// frame or TC address that no register map follows.
func xavA64LinkLoadP(ins []any, st []any, t2InB int64) bool {
	return (!(xavA64LinkLoadKind(ins, st, t2InB) == 0))
}

// GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
// load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
// neither written through, stored, moved into an FP/SIMD register nor returned.
func xavA64LinkTaintMask(ins []any, st []any, wmask int64, t2InB int64) int64 {
	if ((!((wmask & 536870911) == 0)) && alTruthy(xavA64LinkLoadP(ins, st, t2InB))) {
		return (wmask & 536870911)
	} else {
		return 0
	}
}

// True when `op` loads an FP/SIMD register (single, pair or register-offset).
// local
func xavA64FpLoadOpP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("ldp-d-off"), alSym("ldp-q-off"):
		return true
	default:
		return nil
	}
}

// Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
func xavA64D4aPrivOpP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mrs-sysreg"), alSym("msr-sysreg"), alSym("hvc"), alSym("smc"), alSym("wfi"), alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"), alSym("tlbi-aside1is"), alSym("tlbi-vae1is"), alSym("msr-daifset"), alSym("msr-daifclr"):
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access.
// local
func xavA64SysregReadableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16389, 16432, 16640, 16944, 17984, 17986, 17987, 18011, 18016, 18018, 18019, 18020, 18021, 18022, 18023, 22816, 22817, 24320, 24322, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access.
// local
func xavA64SysregWritableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16640, 16944, 17985, 17987, 18009, 18013, 18014, 18015, 18017, 18019, 18020, 18021, 18022, 18023, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
// reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
func xavA64ChkD4aOp(ins []any, fnName string, idx int64, strictP bool) string {
	if alTruthy(strictP) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(alHead(ins)))
	} else {
		op := alHead(ins)
		n := xavListLen(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("mrs-sysreg"):
			if (!((n == 3) &&
				alTruthy(xavA64Gpr30P(xavI1(ins))) &&
				alTruthy(xavA64FxP(xavI2(ins))) &&
				(xavI2(ins) >= 0) &&
				(xavI2(ins) <= 65535))) {
				return alCat(fnName, "@", alStr(idx), ": invalid mrs-sysreg operands")
			} else if (!alTruthy(xavA64SysregReadableP(xavI2(ins)))) {
				return alCat(fnName, "@", alStr(idx), ": disallowed mrs-sysreg encoding: ", alStr(xavI2(ins)))
			} else {
				return ""
			}
		case alSym("msr-sysreg"):
			if (!((n == 3) &&
				alTruthy(xavA64Reg31P(xavI1(ins))) &&
				alTruthy(xavA64FxP(xavI2(ins))) &&
				(xavI2(ins) >= 0) &&
				(xavI2(ins) <= 65535))) {
				return alCat(fnName, "@", alStr(idx), ": invalid msr-sysreg operands")
			} else if (xavI1(ins) == 28) {
				return alCat(fnName, "@", alStr(idx), ": forbidden msr-sysreg from x28")
			} else if (!alTruthy(xavA64SysregWritableP(xavI2(ins)))) {
				return alCat(fnName, "@", alStr(idx), ": disallowed msr-sysreg encoding: ", alStr(xavI2(ins)))
			} else {
				return ""
			}
		case alSym("hvc"), alSym("smc"):
			if ((n == 2) && alTruthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0) && (xavI1(ins) <= 65535)) {
				return ""
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " immediate")
			}
		case alSym("wfi"):
			if (n == 1) {
				return ""
			} else {
				return alCat(fnName, "@", alStr(idx), ": unexpected operand on wfi")
			}
		case alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"):
			if ((n == 2) && alTruthy(xavA64Gpr30P(xavI1(ins)))) {
				return ""
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " register operand")
			}
		case alSym("tlbi-aside1is"), alSym("tlbi-vae1is"):
			if (!((n == 2) && alTruthy(xavA64Gpr30P(xavI1(ins))))) {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " register operand")
			} else if (xavI1(ins) == 28) {
				return alCat(fnName, "@", alStr(idx), ": forbidden ", alStr(op), " from x28")
			} else {
				return ""
			}
		case alSym("msr-daifset"), alSym("msr-daifclr"):
			if (!((n == 2) && alTruthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0) && (xavI1(ins) <= 15))) {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " immediate")
			} else if (!(xavI1(ins) == 2)) {
				return alCat(fnName, "@", alStr(idx), ": disallowed ", alStr(op), " immediate (only #2 IRQ mask allowed): ", alStr(xavI1(ins)))
			} else {
				return ""
			}
		default:
			return alCat(fnName, "@", alStr(idx), ": unknown D4a privileged opcode: ", alStr(op))
		}
	}
}

// Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump.
// local
func xavA64UnprivD4aInsts(insts any, fnName string, idx int64) *string {
	if (insts == nil) {
		return nil
	} else {
		ins := alHead(insts)
		if (pairp(ins) && alTruthy(xavA64D4aPrivOpP(alHead(ins)))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: ", alStr(alHead(ins)))
		} else {
			return xavA64UnprivD4aInsts(alTail(insts), fnName, alWrap((idx + 1)))
		}
	}
}

// Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump.
func xavA64CheckUnprivD4aFns(mirFns any) *string {
	if (mirFns == nil) {
		return nil
	} else {
		fe := alHead(mirFns)
		e := func() any { if (pairp(fe) && (xavListLen(fe) >= 5) && pairp(nth(4, fe))) { return xavA64UnprivD4aInsts(nth(4, fe), alStr(nth(0, fe)), 0) }; return nil }()
		if (!(e == nil)) {
			return e
		} else {
			return xavA64CheckUnprivD4aFns(alTail(mirFns))
		}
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
			(xavI1(ins) == 26)) {
			isTc, toff := xavA64TcBaseOff(xavI2(ins), tcPtrs)
			if (alTruthy(isTc) && (alWrap((toff + xavI3(ins))) == 70024)) {
				return "", 0
			} else {
				return alCat(fnName, "@", alStr(idx), ": forbidden modification of heap-limit register x26"), 0
			}
		} else {
			return alCat(fnName, "@", alStr(idx), ": forbidden modification of heap-limit register x26"), 0
		}
	} else if (!((wmask & xavBit(27)) == 0)) {
		if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) &&
			(xavI1(ins) == 27) &&
			(xavI2(ins) == 27)) {
			step := func() any { if alEq(op, alSym("add-i12")) { return alWrap((xavI3(ins) * 4096)) }; return xavI3(ins) }()
			if ((step <= 0) || (!((step & 7) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": unaligned or non-positive heap pointer bump on x27"), 0
			} else if (step > hpRem) {
				return alCat(fnName, "@", alStr(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0
			} else {
				return "", alWrap((hpRem - step))
			}
		} else if ((alEq(op, alSym("add-r")) || alEq(op, alSym("add-ext"))) &&
			(xavI1(ins) == 27) &&
			(xavI2(ins) == 27) &&
			alHas(consts, xavI3(ins))) {
			step := alGet(consts, xavI3(ins))
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0
			}
		} else if (alEq(op, alSym("mov-rr")) &&
			(xavI1(ins) == 27) &&
			(xavI2(ins) < 31) &&
			(!((alAt(st, 9) & xavBit(xavI2(ins))) == 0))) {
			return "", 0
		} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) &&
			(xavI1(ins) == 27) &&
			(xavI2(ins) == 0) &&
			(!((flags & 1) == 0))) {
			step := func() any { if alEq(op, alSym("add-i12")) { return alWrap((xavI3(ins) * 4096)) }; return xavI3(ins) }()
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0
			}
		} else if (alEq(op, alSym("add-r")) &&
			(xavI1(ins) == 27) &&
			(xavI2(ins) == 0) &&
			(!((flags & 1) == 0)) &&
			alHas(consts, xavI3(ins))) {
			step := alGet(consts, xavI3(ins))
			if ((step > 0) && ((step & 7) == 0) && (step <= hpRem)) {
				return "", alWrap((hpRem - step))
			} else {
				return alCat(fnName, "@", alStr(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0
			}
		} else if ((!alTruthy(strictP)) &&
			(alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) &&
			(xavI1(ins) == 27)) {
			isTc, toff := xavA64TcBaseOff(xavI2(ins), tcPtrs)
			if (alTruthy(isTc) && (alWrap((toff + xavI3(ins))) == 70016)) {
				return "", 0
			} else {
				return alCat(fnName, "@", alStr(idx), ": corrupted heap pointer x27"), 0
			}
		} else {
			return alCat(fnName, "@", alStr(idx), ": corrupted heap pointer x27"), 0
		}
	} else {
		if (alEq(op, alSym("bl")) && alEqual(xavI1(ins), "rt_alloc")) {
			k := func() any { if alHas(consts, 0) { return alGet(consts, 0) }; return 0 }()
			return "", func() any { if ((k > 0) && (k <= 32768) && ((k & 7) == 0)) { return k }; return 0 }()
		} else if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
			return "", 0
		} else {
			return "", hpRem
		}
	}
}

// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
// pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
// then run `xav-a64-check-inst-policy`. "" or why.
func xavA64InstPolicyErr(ins []any, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64, t2InB int64) string {
	k := func() any { if alTruthy(xavA64FpLoadOpP(alHead(ins))) { return xavA64LinkLoadKind(ins, st, t2InB) }; return 0 }()
	if (alTruthy(strictP) && alTruthy(xavA64D4aPrivOpP(alHead(ins)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(alHead(ins)))
	} else if ((alEq(alHead(ins), alSym("msr-sysreg")) ||
			alEq(alHead(ins), alSym("tlbi-aside1is")) ||
			alEq(alHead(ins), alSym("tlbi-vae1is"))) &&
		(alTruthy(xavA64TcRegP(xavI1(ins), st)) || alTruthy(xavA64UnkPtrRegP(xavI1(ins), st)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden ", alStr(alHead(ins)), " from TC/unknown pointer x", alStr(xavI1(ins)))
	} else if (k == 1) {
		return alCat(fnName, "@", alStr(idx), ": saved frame link escapes into an FP/SIMD register")
	} else if (k == 2) {
		return alCat(fnName, "@", alStr(idx), ": private thread-context word escapes into an FP/SIMD register")
	} else if (alEq(alHead(ins), alSym("bl")) && (!(alEqual(xavA64UnwindDeliverErr(xavI1(ins), st), "")))) {
		return alCat(fnName, "@", alStr(idx), ": ", xavA64UnwindDeliverErr(xavI1(ins), st))
	} else {
		return xavA64CheckInstPolicy(ins, st, fnEntries, localLbls, strictP, fnName, idx)
	}
}

// Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
// which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
// Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
// catch-chain and stack addresses in x1..x17 at its exits. "" or why.
func xavA64ExitPtrErr(st []any, what string) string {
	if (alEqual(what, "ret") && (!((1 & xavA64AllPtrMask(st)) == 0))) {
		return alCat(what, " returns a frame/stack/TC pointer in x0")
	} else {
		return ""
	}
}

// unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
// pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
// the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
// left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
// record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
// unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
// x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
// function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
func xavA64HdlUnkM(st []any, trapP bool) int64 {
	return (67108862 | (xavA64AllPtrMask(st) & func() any { if alTruthy(trapP) { return 268435201 }; return 268435200 }()))
}

// sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
// label address at the throw (a callee or a trap may leave it as it was).
func xavA64HdlSaM(st []any, trapP bool) int64 {
	return (65536 | (alAt(st, 25) & func() any { if alTruthy(trapP) { return 268435201 }; return 268435200 }()))
}

// hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
// x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
func xavA64HdlHdlv(st []any) int64 {
	return (510 | xavA64DeadBits((260352 & (xavA64AllPtrMask(st) ^ -1))))
}

// GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
// x11..x17).
// local
func xavA64DeadM(h int64) int64 {
	return (func() any { if ((h & xavBit(51)) == 0) { return 0 }; return 256 }() | alWrap(alShl((alShr(h, 52) & 127), 11)))
}

// hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m).
// local
func xavA64DeadBits(m int64) int64 {
	return (func() any { if ((m & 256) == 0) { return 0 }; return xavBit(51) }() | alWrap(alShl((alShr(m, 11) & 127), 52)))
}

// True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
// the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
// stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
// extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
// unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
func xavA64DeadSpillP(ins []any, st []any) bool {
	return ((alEq(alHead(ins), alSym("str-x")) || alEq(alHead(ins), alSym("stur-x"))) &&
		alTruthy(func() any {
			r := xavI1(ins)
			return alAnd(
				fixnump(r),
				func() any {
					return alAnd(
						(r >= 0),
						func() any {
							return alAnd(
								(r < 18),
								func() any {
									return alAnd(
										(!((xavA64DeadM(alAt(st, 31)) & xavBit(r)) == 0)),
										func() any {
											return alAnd(
												(!((alAt(st, 16) & xavBit(r)) == 0)),
												func() any {
													return alAnd(
														(((alAt(st, 17) | (alAt(st, 18) | alAt(st, 19))) & xavBit(r)) == 0),
														func() any {
															return alAnd(
																(!(alHas(alAt(st, 14), r))),
																func() any {
																	return alAnd(
																		(!(alHas(alAt(st, 15), r))),
																		func() any {
																			return alAnd(
																				fixnump(xavI2(ins)),
																				func() any {
																					return alAnd(
																						fixnump(xavI3(ins)),
																						func() any {
																							return func() any {
																								isStk, boff := xavA64StkBaseOff(xavI2(ins), st)
																								w := alWrap((boff + xavI3(ins)))
																								return alAnd(isStk, func() any { return (((w & 7) == 0) && (w >= alAt(st, 0))) })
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
		}()))
}

// elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
// eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
func xavA64HdlEligM(st []any, trapP bool) int64 {
	if alTruthy(trapP) {
		return (alAt(st, 22) & 1)
	} else {
		return 1
	}
}

// True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
// which keeps it clear of the far-negative code-address markers.
func xavA64K48P(c int64) bool {
	return ((c >= -281474976710656) && (c < 281474976710656))
}

// `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
// (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
// without `rd`.
func xavA64PutK48(consts XaiIntIntMap, rd int64, lo int64, hi int64) XaiIntIntMap {
	if (hi == 0) {
		return alNarrow[XaiIntIntMap](alPut(consts, rd, lo))
	} else if (hi == 65535) {
		return alNarrow[XaiIntIntMap](alPut(consts, rd, alWrap((lo - 281474976710656))))
	} else {
		return alNarrow[XaiIntIntMap](alDel(consts, rd))
	}
}

// Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
func xavA64MovwLo(op any, imm int64, hw int64) int64 {
	w := func() any { if (hw <= 2) { return alWrap(alShl(imm, alWrap((hw * 16)))) }; return 0 }()
	if alEq(op, alSym("movn")) {
		return (w ^ 281474976710655)
	} else {
		return w
	}
}

// High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
func xavA64MovwHi(op any, imm int64, hw int64) int64 {
	w := func() any { if (hw <= 2) { return 0 }; return imm }()
	if alEq(op, alSym("movn")) {
		return (w ^ 65535)
	} else {
		return w
	}
}

// True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
// tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
// local
func xavA64ForgedCloConstP(r int64, st []any) bool {
	return (alHas(alAt(st, 13), r) &&
		alTruthy(func() any {
			c := alGet(alAt(st, 13), r)
			return alAnd(xavA64K48P(c), func() any { return ((c & 7) == 4) })
		}()))
}

// Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p).
// local
func xavA64ForgedLanes(st []any, r int64, acc int64) int64 {
	if (r > 7) {
		return acc
	} else {
		return xavA64ForgedLanes(
			st,
			alWrap((r + 1)),
			func() any { if alTruthy(xavA64ForgedCloConstP(r, st)) { return (acc | xavBit(r)) }; return acc }(),
		)
	}
}

// "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
// (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
// takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
// returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
func xavA64UnwindDeliverErr(tgt any, st []any) string {
	if (!(alEqual(tgt, "rt_unwind_return"))) {
		return ""
	} else if (!((1 & xavA64AllPtrMask(st)) == 0)) {
		return "catch-return value x0 is a frame/stack/TC pointer"
	} else if alTruthy(xavA64ForgedCloConstP(0, st)) {
		return "catch-return value x0 is a forged closure (an exact tag-4 constant)"
	} else {
		return ""
	}
}

// Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
// (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
func xavA64TrapUnwindEdges(st []any, tgt any, fnName string, idx int64) (bool, []any, string) {
	de := xavA64UnwindDeliverErr(tgt, st)
	if alEqual(de, "") {
		return xavA64UnwindEdges(st, alAt(st, 26), fnName, idx, true)
	} else {
		return nil, nil, alCat(fnName, "@", alStr(idx), ": ", de)
	}
}

// Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
// `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
// loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
// multi-value catch-return path emits after publishing its values.
// local
func xavA64CatchUnwindLen(imap []any, s int64, e int64) int64 {
	if (!((alWrap((e - s)) >= 4) &&
		alEqual(alAt(imap, alWrap((e - 3))), []any{alSym("mov-rr"), 31, 16}) &&
		alEqual(alAt(imap, alWrap((e - 2))), []any{alSym("ldr-x"), 16, 9, 24}) &&
		alEqual(alAt(imap, alWrap((e - 1))), []any{alSym("br"), 16}))) {
		return 0
	} else if ((alWrap((e - s)) >= 5) &&
		alEqual(alAt(imap, alWrap((e - 5))), []any{alSym("ldr-x"), 29, 9, 8}) &&
		alEqual(alAt(imap, alWrap((e - 4))), []any{alSym("ldr-x"), 16, 9, 16})) {
		return 5
	} else if alEqual(alAt(imap, alWrap((e - 4))), []any{alSym("ldp-off"), 29, 16, 9, 1}) {
		return 4
	} else {
		return 0
	}
}

// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
// be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
// frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
// dispatch once its count check passes).
func xavA64CatchTailErr(st []any) string {
	pm := (255 & xavA64AllPtrMask(st))
	fm := xavA64ForgedLanes(st, 0, 0)
	if (!((!((alAt(st, 20) & 2) == 0)) && (!((alAt(st, 17) & xavBit(9)) == 0)))) {
		return "catch unwind tail without verified non-null catch-top in x9"
	} else if alTruthy(xavA64HstkLiveP(alAt(st, 26))) {
		return "catch unwind tail with own catch record still installed"
	} else if (!(pm == 0)) {
		return alCat("catch unwind tail delivers a frame/stack/TC pointer in x", alStr(xavFirstBitLoop(pm, 0)))
	} else if (!(fm == 0)) {
		return alCat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", alStr(xavFirstBitLoop(fm, 0)))
	} else {
		return ""
	}
}

// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
// A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
// stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
// them or saves and restores them around a large-offset frame access.
func xavA64StepPost(ins []any, st []any, nst []any) []any {
	op := alHead(ins)
	n1 := func() any {
		if alTruthy(xavA64DeadSpillP(ins, st)) {
			_, boff := xavA64StkBaseOff(xavI2(ins), st)
			w := alWrap((boff + xavI3(ins)))
			return alPut(nst, 23, alPut(alAt(nst, 23), w, (alMapGetOr(alAt(nst, 23), w, 0) | 4)))
		} else {
			return nst
		}
	}()
	n2 := xavA64HdlvPost(ins, st, n1)
	if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
		return alNarrow[[]any](alPut(alPut(n2, 16, (alAt(n2, 16) | 196608)), 31, (alAt(n2, 31) | xavA64DeadBits(196608))))
	} else {
		return n2
	}
}

// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
// afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
// [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
// 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
// x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
// holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
// delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
// the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
// the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
// prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
// and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
// frame.
func xavA64HdlvPost(ins []any, st []any, nst []any) []any {
	h := alAt(st, 31)
	if ((h == 0) && (!(alEq(alHead(ins), alSym("ldr-x")))) && (!(alEq(alHead(ins), alSym("ldur-x"))))) {
		return nst
	} else {
		hl := func() any { if (alTruthy(alAt(nst, 1)) && alTruthy(alAt(nst, 2)) && (alAt(st, 3) == alAt(nst, 3))) { return (h & 2251799813685247) }; return 0 }()
		n2 := alPut(nst, 31, (func() any { if (hl == 0) { return 0 }; return xavA64HdlvNext(ins, st, hl) }() | xavA64HdlvDead(ins, st, h)))
		if ((!(hl == 0)) && alTruthy(xavA64HdlvReviveP(ins, st, hl))) {
			d := xavI1(ins)
			return alNarrow[[]any](alPut(alPut(n2, 16, (alAt(n2, 16) & (xavBit(d) ^ 2147483647))), 22, func() any { if alTruthy(xavA64EligRegP(xavI3(ins), alAt(st, 22))) { return (alAt(n2, 22) | xavBit(d)) }; return alAt(n2, 22) }()))
		} else {
			return n2
		}
	}
}

// Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
// register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
// the destination dead (a stale word below sp keeps its mark but grants no spill permission).
// local
func xavA64HdlvDead(ins []any, st []any, h int64) int64 {
	op := alHead(ins)
	dm := xavA64DeadM(h)
	d := (dm & (xavA64GprWriteMask(ins) ^ -1))
	rd := func() any {
		if ((alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x")) || alEq(op, alSym("mov-rr"))) &&
			alTruthy(fixnump(xavI1(ins)))) {
			return xavI1(ins)
		} else {
			return -1
		}
	}()
	return xavA64DeadBits(
		func() any {
			if (!((rd >= 0) && (rd < 18) && alTruthy(fixnump(xavI2(ins))))) {
				return d
			} else if alEq(op, alSym("mov-rr")) {
				if ((xavI2(ins) < 18) && (!((dm & xavBit(xavI2(ins))) == 0))) {
					return (d | xavBit(rd))
				} else {
					return d
				}
			} else if (!alTruthy(fixnump(xavI3(ins)))) {
				return d
			} else {
				isStk, boff := xavA64StkBaseOff(xavI2(ins), st)
				w := alWrap((boff + xavI3(ins)))
				if (alTruthy(isStk) && (w >= alAt(st, 0)) && ((alMapGetOr(alAt(st, 23), w, 0) & 4) == 4)) {
					return (d | xavBit(rd))
				} else {
					return d
				}
			}
		}(),
	)
}

// Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
// only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
// edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
func xavA64HdlvMerge(a []any, b []any) int64 {
	ha := alAt(a, 31)
	hb := alAt(b, 31)
	return (((ha & hb) & 2251799813685247) | xavA64DeadBits(((alAt(a, 16) | alAt(b, 16)) & ((xavA64DeadM(ha) | (xavA64AllPtrMask(a) ^ -1)) & (xavA64DeadM(hb) | (xavA64AllPtrMask(b) ^ -1))))))
}

// True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
// satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
// a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
// local
func xavA64HdlvReviveP(ins []any, st []any, h int64) bool {
	return (alEq(alHead(ins), alSym("csel")) &&
		alEqual(xavI4(ins), "gt") &&
		(!((h & 2048) == 0)) &&
		alTruthy(func() any {
			d := xavI1(ins)
			k := xavI2(ins)
			s := xavI3(ins)
			return alAnd(
				fixnump(d),
				func() any {
					return alAnd(
						(d >= 0),
						func() any {
							return alAnd(
								(d < 31),
								func() any {
									return alAnd(
										fixnump(k),
										func() any {
											return alAnd(
												(k >= 1),
												func() any {
													return alAnd(
														(k <= (alShr(h, 12) & 7)),
														func() any {
															return alAnd(
																(!((h & xavBit(k)) == 0)),
																func() any {
																	return alAnd(
																		fixnump(s),
																		func() any {
																			return ((s >= 0) && (s < 31) && (((xavA64AllPtrMask(st) | alAt(st, 25)) & xavBit(s)) == 0))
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
		}()))
}

// Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
// retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
// the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
// local
func xavA64HdlvNext(ins []any, st []any, h int64) int64 {
	wm := xavA64GprWriteMask(ins)
	dlv := (h & (254 & (wm ^ 2147483647)))
	keep := ((wm ^ 2147483647) & 262143)
	fresh := (!((h & 256) == 0))
	if ((dlv == 0) || alEq(alHead(ins), alSym("bl")) || alEq(alHead(ins), alSym("blr"))) {
		return 0
	} else {
		mr, cr := xavA64HdlvLoads(ins, st, fresh, (alShr(h, 15) & keep), (alShr(h, 33) & keep))
		return (dlv | (func() any { if (alTruthy(fresh) && (!(alTruthy(xavA64HdlvMvStoreP(ins, st))))) { return 256 }; return 0 }() | ((h & 512) | (xavA64HdlvFlags(ins, st, h) | (alWrap(alShl(mr, 15)) | alWrap(alShl(cr, 33)))))))
	}
}

// True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
// local
func xavA64HdlvMvStoreP(ins []any, st []any) bool {
	isSt, base, lo, hi := xavA64StoreSpan(ins)
	return (alTruthy(isSt) &&
		alTruthy(func() any {
			isTc, toff := xavA64TcBaseOff(base, alAt(st, 14))
			return alAnd(isTc, func() any { return ((alWrap((toff + lo)) < 232) && (alWrap((toff + hi)) > 216)) })
		}()))
}

// Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
// a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
// distinct destinations, through x28 or an exact TC pointer) records its destination.
// local
func xavA64HdlvLoads(ins []any, st []any, fresh any, mr int64, cr int64) (int64, int64) {
	op := alHead(ins)
	if (!(alTruthy(fresh) &&
		(alEq(op, alSym("ldr-x")) ||
			alEq(op, alSym("ldur-x")) ||
			(alEq(op, alSym("ldp-off")) && (!(alEqual(xavI1(ins), xavI2(ins)))))))) {
		return mr, cr
	} else {
		isTc, toff := xavA64TcBaseOff(
	func() any { if alEq(op, alSym("ldp-off")) { return xavI3(ins) }; return xavI2(ins) }(),
	alAt(st, 14),
)
		if (!alTruthy(isTc)) {
			return mr, cr
		} else {
			t0 := alWrap((toff + func() any { if alEq(op, alSym("ldp-off")) { return alWrap((8 * xavI4(ins))) }; return xavI3(ins) }()))
			b1 := func() any { if (xavI1(ins) < 18) { return xavBit(xavI1(ins)) }; return 0 }()
			b2 := func() any { if (alEq(op, alSym("ldp-off")) && (xavI2(ins) < 18)) { return xavBit(xavI2(ins)) }; return 0 }()
			return (mr | (func() any { if (t0 == 224) { return b1 }; return 0 }() | func() any { if (t0 == 216) { return b2 }; return 0 }())), (cr | (func() any { if (t0 == 216) { return b1 }; return 0 }() | func() any { if (t0 == 208) { return b2 }; return 0 }()))
		}
	}
}

// Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
// with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
// min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
// does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
// local
func xavA64HdlvFlags(ins []any, st []any, h int64) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("mov-rr"), alSym("csel"):
		return (h & 31744)
	case alSym("cmp-r"):
		a := xavI1(ins)
		b := xavI2(ins)
		mr := alShr(h, 15)
		if (alTruthy(alAt(st, 1)) &&
			alTruthy(alAt(st, 2)) &&
			(((b == 29) && (a < 18) && (!((mr & xavBit(a)) == 0))) ||
				((a == 29) && (b < 18) && (!((mr & xavBit(b)) == 0))))) {
			return 1024
		} else {
			return 0
		}
	case alSym("ccmp-i"), alSym("cmp-i"):
		c := xavI1(ins)
		j := xavI2(ins)
		if (alTruthy(fixnump(c)) &&
			(c < 18) &&
			(!((alShr(h, 33) & xavBit(c)) == 0)) &&
			alTruthy(fixnump(j)) &&
			(j >= 0) &&
			alTruthy(func() any {
				if alEq(op, alSym("cmp-i")) {
					return (!((h & 512) == 0))
				} else {
					return (alEqual(xavI3(ins), 4) &&
						((alEqual(xavI4(ins), "eq") && (!((h & 1024) == 0))) ||
							(alEqual(xavI4(ins), "gt") && (!((h & 2048) == 0)))))
				}
			}())) {
			return (2048 | alWrap(alShl(func() any { if (j < 7) { return j }; return 7 }(), 12)))
		} else {
			return 0
		}
	default:
		return 0
	}
}

// xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
// the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
func xavA64RefineBranchMv(imap []any, s int64, e int64, st []any) ([]any, []any) {
	stT, stF := xavA64RefineBranch(imap, s, e, st)
	ins0 := alAt(imap, alWrap((e - 1)))
	if ((!(alEq(alHead(ins0), alSym("bcond")))) || ((alAt(st, 31) & 1024) == 0)) {
		return stT, stF
	} else if alEqual(xavI1(ins0), "ne") {
		return stT, xavA64StSetBit(stF, 31, 512)
	} else if alEqual(xavI1(ins0), "eq") {
		return xavA64StSetBit(stT, 31, 512), stF
	} else {
		return stT, stF
	}
}

