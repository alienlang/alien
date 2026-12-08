// [Alien pure view (go) | 17 fns, 0 structs | 0 effectful]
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
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
	if ((lmod == nil) || (!(pairp(fent) && (xavListLen(fent) == 7)))) {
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
// a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
// unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
// register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
// ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
// or a register-offset load with an x28 or TC pointer base or index); 0 neither.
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
				(alTruthy(alAt(st, 2)) && (lo < alWrap((alAt(st, 3) + 8))) && (hi > alAt(st, 3)))) {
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
	case alSym("mrs-sysreg"), alSym("msr-sysreg"), alSym("hvc"), alSym("smc"), alSym("wfi"), alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"):
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with read (`ro` or `rw`) access.
// local
func xavA64SysregReadableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16389, 16432, 16944, 17984, 17986, 17987, 18011, 18016, 18018, 18019, 18020, 18021, 18022, 18023, 22816, 22817, 24320, 24322, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with write (`wo` or `rw`) access.
// local
func xavA64SysregWritableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16944, 17985, 17987, 18009, 18013, 18014, 18015, 18017, 18019, 18020, 18021, 18022, 18023, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op.
func xavA64ChkD4aOp(ins []any, fnName string, idx int64) string {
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
	default:
		return alCat(fnName, "@", alStr(idx), ": unknown D4a privileged opcode: ", alStr(op))
	}
}

// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, refuse any FP/SIMD
// load that may read a saved frame link or a private TC word, then run `xav-a64-check-inst-policy`. "" or why.
func xavA64InstPolicyErr(ins []any, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64, t2InB int64) string {
	k := func() any { if alTruthy(xavA64FpLoadOpP(alHead(ins))) { return xavA64LinkLoadKind(ins, st, t2InB) }; return 0 }()
	if (alTruthy(strictP) && alTruthy(xavA64D4aPrivOpP(alHead(ins)))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(alHead(ins)))
	} else if (k == 1) {
		return alCat(fnName, "@", alStr(idx), ": saved frame link escapes into an FP/SIMD register")
	} else if (k == 2) {
		return alCat(fnName, "@", alStr(idx), ": private thread-context word escapes into an FP/SIMD register")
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

