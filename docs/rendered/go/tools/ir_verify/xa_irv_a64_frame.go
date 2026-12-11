// [Alien pure view (go) | 134 fns, 0 structs | 0 effectful]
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
		(r == 30) ||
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

// Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`).
// local
func xavT2A64CountGprs(tys any, n int64) int64 {
	if ((!pairp(tys)) || (n >= 8)) {
		return n
	} else if (alTruthy(xavT2RepFpP(alHead(tys))) || alTruthy(xavT2RepSimdP(alHead(tys)))) {
		return xavT2A64CountGprs(alTail(tys), n)
	} else {
		return xavT2A64CountGprs(alTail(tys), alWrap((n + 1)))
	}
}

// Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
// its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
// `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
// local
func xavT2A64AirMapsLoop(fents any, posAfns any, fmap any, rmvM XaiStrIntMap, pmM XaiStrIntMap) (XaiStrIntMap, XaiStrIntMap) {
	if (!pairp(fents)) {
		return rmvM, pmM
	} else {
		fe := alHead(fents)
		pafn := func() any { if pairp(posAfns) { return alHead(posAfns) }; return nil }()
		nextP := func() any { if pairp(posAfns) { return alTail(posAfns) }; return nil }()
		fnName := func() any { if (pairp(fe) && stringp(nth(0, fe))) { return nth(0, fe) }; return nil }()
		if (!stringp(fnName)) {
			return xavT2A64AirMapsLoop(alTail(fents), nextP, fmap, rmvM, pmM)
		} else {
			ok, _, afn := xavT2BindOneAirFn(fe, fnName, fmap, pafn, true)
			if ((!alTruthy(ok)) || (afn == nil)) {
				return xavT2A64AirMapsLoop(alTail(fents), nextP, fmap, rmvM, pmM)
			} else {
				parts := xavT2AirFnParts(afn)
				ng := func() any { if (parts == nil) { return 8 }; return xavT2A64CountGprs(nth(0, parts), 0) }()
				pm := alWrap((xavBit(ng) - 1))
				conv := func() any { if (parts == nil) { return "legacy" }; return xavT2AirConv(nth(2, parts)) }()
				kr := func() any { if ((!(parts == nil)) && alTruthy(xavT2ConvHasP(conv, "raw-mv"))) { return xavT2A64CountGprs(nth(1, parts), 0) }; return 0 }()
				return xavT2A64AirMapsLoop(
					alTail(fents),
					nextP,
					fmap,
					func() any { if (kr >= 2) { return alPut(rmvM, fnName, alWrap((xavBit(kr) - 1))) }; return rmvM }(),
					alPut(pmM, fnName, pm),
				)
			}
		}
	}
}

// Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent).
func xavT2A64AirMaps(fents any, lmod any) (XaiStrIntMap, XaiStrIntMap) {
	afns := func() any { if (lmod == nil) { return nil }; return xavT2LmodFuncs(lmod) }()
	if ((afns == nil) || (!pairp(fents))) {
		return map[any]any{}, map[any]any{}
	} else {
		return xavT2A64AirMapsLoop(
			fents,
			func() any { if (xavListLen(fents) == xavListLen(afns)) { return afns }; return nil }(),
			xavT2AirFnMap(afns, map[any]any{}),
			map[any]any{},
			map[any]any{},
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
				(alTruthy(alAt(st, 2)) && (lo < alWrap((alAt(st, 3) + 16))) && (hi > alAt(st, 3))) ||
				((alAt(st, 21) < 0) && (lo < alWrap((alAt(st, 21) + 16))) && (hi > alAt(st, 21))) ||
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
		} else if ((b == 29) || (b == 30) || alTruthy(xavA64UnkPtrRegP(b, st))) {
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

// Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
// `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
// local
func xavA64UnwrittenReadErr(ins []any, st []any, fnName string, idx int64) string {
	u := alAt(st, 32)
	if (u == nil) {
		return ""
	} else {
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"), alSym("ldur-d"), alSym("ldr-d"), alSym("ldur-s"), alSym("ldr-s"), alSym("ldur-q"), alSym("ldr-q"), alSym("ldp-off"), alSym("ldp-post"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"):
			if (alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2}) ||
				alEqual(ins, []any{alSym("ldp-post"), 9, 30, 31, 2})) {
				return ""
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
				w := xavA64LoadWidth(op)
				isStk, boff := xavA64StkBaseOff(b, st)
				if (!alTruthy(isStk)) {
					return ""
				} else {
					lo := alWrap((boff + off))
					hi := alWrap((lo + w))
					if alTruthy(xavUsHitP(u, lo, hi)) {
						return alCat(fnName, "@", alStr(idx), ": read of unwritten stack bytes [", alStr(lo), "..", alStr(hi), ")")
					} else {
						return ""
					}
				}
			}
		default:
			return ""
		}
	}
}

// Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
// or `-1` when `r` has no proven bound.
// local
func xavA64StagedMaxCnt(st []any, r int64) int64 {
	hasU := (!((alAt(st, 7) & xavBit(r)) == 0))
	u1 := func() any { if alTruthy(hasU) { return alWrap((alGet(alAt(st, 6), r) - 1)) }; return -1 }()
	hasC := (alHas(alAt(st, 13), r) && (alGet(alAt(st, 13), r) >= 0) && (alGet(alAt(st, 13), r) <= 65536))
	u2 := func() any { if alTruthy(hasC) { return alGet(alAt(st, 13), r) }; return -1 }()
	if (alTruthy(hasU) && alTruthy(hasC)) {
		if (u1 < u2) {
			return u1
		} else {
			return u2
		}
	} else if alTruthy(hasU) {
		return u1
	} else if alTruthy(hasC) {
		return u2
	} else {
		return -1
	}
}

// Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
// `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
// `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
// lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
// (`eslots` bits 4 or 8). "" or why.
func xavA64StagedWindowErr(st []any, cntReg int64, baseReg int64, tgt string, fnName string, idx int64) string {
	pm := (xavA64AllPtrMask(st) | alAt(st, 33))
	maxCnt := xavA64StagedMaxCnt(st, cntReg)
	if (!((pm & xavBit(cntReg)) == 0)) {
		return alCat(fnName, "@", alStr(idx), ": frame/stack/TC pointer passed as staged-array count in x", alStr(cntReg), " to ", tgt)
	} else if (maxCnt < 0) {
		return alCat(fnName, "@", alStr(idx), ": staged-array count in x", alStr(cntReg), " has no proven upper bound for ", tgt)
	} else if (maxCnt <= 0) {
		return ""
	} else {
		isStk, boff := xavA64StkBaseOff(baseReg, st)
		if (!alTruthy(isStk)) {
			return alCat(fnName, "@", alStr(idx), ": staged-array base in x", alStr(baseReg), " is not a tracked own-stack pointer for ", tgt)
		} else {
			end := alWrap((boff + alWrap((8 * maxCnt))))
			lim := func() any { if (alTruthy(alAt(st, 1)) || alTruthy(alAt(st, 2))) { return alAt(st, 3) }; return 0 }()
			x9s := alAt(st, 21)
			if (!((boff & 7) == 0)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array base [", alStr(boff), "] is not 8-byte aligned for ", tgt)
			} else if (boff < alAt(st, 0)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array base [", alStr(boff), "] below allocated stack sp for ", tgt)
			} else if (end > lim) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [", alStr(boff), "..", alStr(end), ") overlaps saved x29/x30 or caller frame for ", tgt)
			} else if ((x9s < 0) && (boff < alWrap((x9s + 16))) && (end > x9s)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [", alStr(boff), "..", alStr(end), ") overlaps saved x9/x30 spill for ", tgt)
			} else if alTruthy(xavUsHitP(alAt(st, 32), boff, end)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [", alStr(boff), "..", alStr(end), ") contains unwritten stack bytes for ", tgt)
			} else if alTruthy(xavA64WordBitOverlapP(alAt(st, 23), boff, end, 12)) {
				return alCat(fnName, "@", alStr(idx), ": staged-array footprint [", alStr(boff), "..", alStr(end), ") contains dead scratch spill for ", tgt)
			} else {
				return ""
			}
		}
	}
}

// Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`.
// local
func xavA64ArgBadMsg(bad int64, pmPtr int64, tgt string, fnName string, idx int64) string {
	r := xavFirstBitLoop(bad, 0)
	return alCat(fnName, "@", alStr(idx), ": ", func() any { if (!((pmPtr & xavBit(r)) == 0)) { return "frame/stack/TC pointer passed in x" }; return "call-clobbered dead register passed in x" }(), alStr(r), " to ", tgt)
}

// Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
// enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
// rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
// helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
// local
func xavA64RtArgErr(tgt string, st []any, ctx []any, fnName string, idx int64) string {
	pmPtr := xavA64AllPtrMask(st)
	pm := (pmPtr | (alAt(st, 33) & 2147483647))
	pm8 := (pm & 255)
	if (!(alTruthy(xavStrStartsWithP(tgt, "rt_")))) {
		pe := func() any {
			if (pm8 == 0) {
				return ""
			} else {
				am := alAt(ctx, 0)
				rmvM := alAt(ctx, 1)
				cfgm := alAt(ctx, 2)
				t2Pm := alAt(ctx, 5)
				hasT2 := ((!(t2Pm == nil)) && alHas(t2Pm, tgt))
				pmCap := func() any { if alTruthy(hasT2) { return alGet(t2Pm, tgt) }; return 255 }()
				need := func() any {
					if (alTruthy(hasT2) && (!(rmvM == nil)) && alHas(rmvM, tgt)) {
						return pmCap
					} else if ((!(am == nil)) && alHas(am, tgt)) {
						return (alGet(am, tgt) & pmCap)
					} else if ((am == nil) && (!(cfgm == nil)) && alHas(cfgm, tgt)) {
						if ((pm8 & pmCap) == 0) {
							return 0
						} else {
							return (xavA64ArgMaskFor(tgt, cfgm) & pmCap)
						}
					} else {
						return pmCap
					}
				}()
				bad := (pm8 & need)
				if (bad == 0) {
					return ""
				} else {
					return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx)
				}
			}
		}()
		if alEqual(pe, "") {
			return xavA64SaParamStoreErr(tgt, st, ctx, fnName, idx)
		} else {
			return pe
		}
	} else if alEqual(tgt, "rt_call_clo") {
		we := xavA64StagedWindowErr(st, 1, 2, tgt, fnName, idx)
		if (!(alEqual(we, ""))) {
			return we
		} else if (!((pm8 & 1) == 0)) {
			return xavA64ArgBadMsg(1, pmPtr, tgt, fnName, idx)
		} else {
			return xavA64SaIndDispErr(tgt, st, ctx, 1, 2, 0, fnName, idx)
		}
	} else if alTruthy(xavRtVariadicNameP(tgt)) {
		we := xavA64StagedWindowErr(st, 0, 1, tgt, fnName, idx)
		if (alEqual(we, "") && (alEqual(tgt, "rt_b_funcall") || alEqual(tgt, "rt_b_apply"))) {
			return xavA64SaIndDispErr(tgt, st, ctx, 0, 1, 1, fnName, idx)
		} else {
			return we
		}
	} else if alEqual(tgt, "rt_arena_unwind_to") {
		if ((!((alAt(st, 20) & 2) == 0)) && (!((alAt(st, 17) & 2) == 0))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": rt_arena_unwind_to called without verified non-null catch top in x1")
		}
	} else if alEqual(tgt, "rt_alloc_clo") {
		bad := (pm8 & 15)
		if (bad == 0) {
			return ""
		} else {
			return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx)
		}
	} else if alEqual(tgt, "rt_tail_guard_chk") {
		bad := (pm & 2049)
		if (bad == 0) {
			return ""
		} else {
			return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx)
		}
	} else if (pm8 == 0) {
		return ""
	} else if alEqual(tgt, "rt_err_i64_val") {
		if ((pm8 & 1) == 0) {
			return ""
		} else {
			return xavA64ArgBadMsg(1, pmPtr, tgt, fnName, idx)
		}
	} else if (alEqual(tgt, "rt_tail_guard") ||
		alEqual(tgt, "rt_unwind_return") ||
		alTruthy(xavA64TrapLblP(tgt))) {
		return ""
	} else {
		ar := xavAmirRtArity(tgt)
		bad := func() any { if (ar <= 0) { return 0 }; return (pm8 & alWrap((alWrap(alShl(1, ar)) - 1))) }()
		if (bad == 0) {
			return ""
		} else {
			return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx)
		}
	}
}

// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
// (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
// local
func xavA64CloEligOkP(k int64, st []any) bool {
	if (k == 1) {
		return xavA64EligRegP(0, alAt(st, 22))
	} else {
		return ((alHas(alAt(st, 13), 0) && (alGet(alAt(st, 13), 0) == 0)) ||
			(alHas(alAt(st, 15), 1) && ((alMapGetOr(alAt(st, 23), alGet(alAt(st, 15), 1), 0) & 1) == 1)))
	}
}

// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
// staged-array window (used for `rt_tail_guard` targets).
func xavA64CloDispOkP(k int64, st []any) bool {
	return (alTruthy(xavA64CloEligOkP(k, st)) &&
		alTruthy(func() any {
			if (k == 1) {
				return ((((xavA64AllPtrMask(st) | alAt(st, 33)) & 1) == 0) &&
					alEqual(xavA64StagedWindowErr(st, 1, 2, "rt_call_clo", "", 0), ""))
			} else {
				return alEqual(xavA64StagedWindowErr(st, 0, 1, "rt_b_funcall", "", 0), "")
			}
		}()))
}

// Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
// checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
// local
func xavA64TgArgErr(st []any, ctx []any, m10 int64, fnName string, idx int64) string {
	pmPtr := xavA64AllPtrMask(st)
	pm := (pmPtr | (alAt(st, 33) & 2147483647))
	pm8 := (pm & 255)
	if (!((pm & 2048) == 0)) {
		return xavA64ArgBadMsg(2048, pmPtr, "rt_tail_guard", fnName, idx)
	} else if (m10 == xavA64DispMark(1)) {
		return xavA64SaIndDispErr("rt_call_clo", st, ctx, 1, 2, 0, fnName, idx)
	} else if (m10 == xavA64DispMark(2)) {
		return xavA64SaIndDispErr("rt_b_funcall", st, ctx, 0, 1, 1, fnName, idx)
	} else if ((!((alAt(st, 12) & xavBit(10)) == 0)) &&
		(!((alAt(st, 11) & xavBit(9)) == 0)) &&
		alTruthy(xavA64EnvWrP(st, 10))) {
		am := func() any { if ((!(pm8 == 0)) || (!(alAt(alAt(ctx, 9), 4) == 0))) { return xavEnvACloUse(alAt(ctx, 3), alWrap((idx - 1)), 32, 10, true) }; return 0 }()
		bad := (pm8 & am)
		if (!(bad == 0)) {
			return xavA64ArgBadMsg(bad, pmPtr, "rt_tail_guard", fnName, idx)
		} else {
			return xavA64SaIndStoreErr(st, ctx, am, fnName, idx, "rt_tail_guard")
		}
	} else {
		tg := func() any { if (alAt(ctx, 3) == nil) { return nil }; return xavA64BlkRegSrc(alAt(ctx, 3), alWrap((idx - 1)), 10, 256, true) }()
		if stringp(tg) {
			return xavA64RtArgErr(tg, st, ctx, fnName, idx)
		} else if (!(pm8 == 0)) {
			return xavA64ArgBadMsg(pm8, pmPtr, "rt_tail_guard", fnName, idx)
		} else {
			return xavA64SaIndStoreErr(st, ctx, 255, fnName, idx, "rt_tail_guard")
		}
	}
}

// Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args).
func xavA64SinkErr(tgt any, st []any, fnEntries XaiStrSet, ctx []any, fnName string, idx int64) string {
	consts := alAt(st, 13)
	if (!stringp(tgt)) {
		return ""
	} else if (alTruthy(xavA64EnvFnP(tgt, fnEntries)) &&
		(!(alEqual(tgt, fnName) && alTruthy(xavA64EnvEnP(st))))) {
		return alCat(fnName, "@", alStr(idx), ": function ", tgt, " reads x9 as its closure environment but is entered ", xavA64EnvEntryWhy(st, alEqual(tgt, fnName)))
	} else if (alEqual(tgt, "rt_tail_guard") &&
		(alMapGetOr(consts, 10, 0) == xavA64EnvEntryMark()) &&
		alTruthy(xavA64EnvX9OkP(st))) {
		return alCat(fnName, "@", alStr(idx), ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure", " environment, entered directly, not through the code word of its own closure")
	} else if (xavA64CloDispKind(tgt) > 0) {
		if (!(alTruthy(xavA64CloEligOkP(xavA64CloDispKind(tgt), st)))) {
			return alCat(fnName, "@", alStr(idx), ": closure dispatcher ", tgt, " called with an unverified closure value in ", func() any { if (xavA64CloDispKind(tgt) == 1) { return "x0" }; return "argv[0]" }())
		} else {
			return xavA64RtArgErr(tgt, st, ctx, fnName, idx)
		}
	} else if alEqual(tgt, "rt_alloc_clo") {
		ae := xavA64RtArgErr(tgt, st, ctx, fnName, idx)
		if (!(alEqual(ae, ""))) {
			return ae
		} else if (alHas(consts, 0) &&
			((alGet(consts, 0) == xavA64FnEntryMark()) ||
				(alGet(consts, 0) == xavA64EnvEntryMark()) ||
				(alGet(consts, 0) == xavA64SelfEntryMark()))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": rt_alloc_clo code pointer x0 is not a verified function entry")
		}
	} else if (alEqual(tgt, "rt_tail_guard") &&
		(!((alAt(st, 12) & xavBit(10)) == 0)) &&
		(!((alAt(st, 11) & xavBit(9)) == 0)) &&
		(!(alTruthy(xavA64EnvWrP(st, 10))))) {
		return alCat(fnName, "@", alStr(idx), ": rt_tail_guard through x10 with the code word of a guarded closure other than the", " closure environment x9 (mixed closure code word and environment)")
	} else if alEqual(tgt, "rt_tail_guard") {
		m10 := alMapGetOr(consts, 10, 0)
		if (((!((alAt(st, 12) & xavBit(10)) == 0)) &&
				(!((alAt(st, 11) & xavBit(9)) == 0)) &&
				alTruthy(xavA64EnvWrP(st, 10))) ||
			(m10 == xavA64FnEntryMark()) ||
			((m10 == xavA64SelfEntryMark()) && alTruthy(xavA64EnvEnP(st))) ||
			((m10 == xavA64DispMark(1)) && alTruthy(xavA64CloDispOkP(1, st))) ||
			((m10 == xavA64DispMark(2)) && alTruthy(xavA64CloDispOkP(2, st)))) {
			return xavA64TgArgErr(st, ctx, m10, fnName, idx)
		} else {
			return alCat(fnName, "@", alStr(idx), ": rt_tail_guard target x10 is not a verified closure code word or function entry")
		}
	} else {
		return xavA64RtArgErr(tgt, st, ctx, fnName, idx)
	}
}

// True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
// an own aligned stack word inside `[sp, lim)`.
func xavA64CdOwnSpillP(ins []any, st []any) bool {
	op := alHead(ins)
	return ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x")) || alEq(op, alSym("stp-off"))) &&
		alTruthy(func() any {
			cd := alAt(st, 33)
			r1 := xavI1(ins)
			return (((r1 >= 0) && (r1 < 31) && (!((cd & xavBit(r1)) == 0))) ||
				(alEq(op, alSym("stp-off")) &&
					(xavI2(ins) >= 0) &&
					(xavI2(ins) < 31) &&
					(!((cd & xavBit(xavI2(ins))) == 0))))
		}()) &&
		alTruthy(func() any {
			isSt, sb, lo, hi := xavA64StoreSpan(ins)
			return alAnd(
				isSt,
				func() any {
					return alAnd(
						fixnump(sb),
						func() any {
							return func() any {
								isStk, boff := xavA64StkBaseOff(sb, st)
								elo := alWrap((boff + lo))
								ehi := alWrap((boff + hi))
								lim := func() any { if (alTruthy(alAt(st, 1)) || alTruthy(alAt(st, 2))) { return alAt(st, 3) }; return 0 }()
								return alAnd(isStk, func() any { return (((elo & 7) == 0) && (elo >= alAt(st, 0)) && (ehi <= lim)) })
							}()
						},
					)
				},
			)
		}()))
}

// Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`.
// local
func xavA64MarkCdOwn(ins []any, st []any, nst []any) []any {
	_, sb, lo, _ := xavA64StoreSpan(ins)
	_, boff := xavA64StkBaseOff(sb, st)
	cd := alAt(st, 33)
	w0 := alWrap((boff + lo))
	es0 := alAt(nst, 23)
	r1 := xavI1(ins)
	es1 := func() any { if ((r1 < 31) && (!((cd & xavBit(r1)) == 0))) { return alPut(es0, w0, (alMapGetOr(es0, w0, 0) | 8)) }; return es0 }()
	es2 := func() any {
		if (alEq(alHead(ins), alSym("stp-off")) &&
			(xavI2(ins) < 31) &&
			(!((cd & xavBit(xavI2(ins))) == 0))) {
			return alPut(es1, alWrap((w0 + 8)), (alMapGetOr(es1, alWrap((w0 + 8)), 0) | 8))
		} else {
			return es1
		}
	}()
	if alEq(es2, es0) {
		return nst
	} else {
		return alNarrow[[]any](alPut(alPut(nst, 23, es2), 33, (alAt(nst, 33) | 2147483648)))
	}
}

// Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
// into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
func xavA64CheckPtrEscape(ins []any, st []any, base int64, lo int64, fnName string, idx int64) string {
	op := alHead(ins)
	vrm := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
			return xavA64RegBit(xavI2(ins), nil)
		default:
			return xavA64GprValReadMask(ins)
		}
	}()
	pm := xavA64AllPtrMask(st)
	esc := (vrm & pm)
	cdEsc := (vrm & alAt(st, 33))
	if ((esc == 0) && (cdEsc == 0)) {
		return ""
	} else if ((esc == 0) && (alTruthy(xavA64CdStpPreP(ins)) || alTruthy(xavA64CdOwnSpillP(ins, st)))) {
		return ""
	} else if (esc == 0) {
		return alCat(fnName, "@", alStr(idx), ": forbidden store of call-clobbered dead register to memory")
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
		if (alEq(alHead(ins), alSym("stp-pre")) && alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2})) {
			return ""
		} else if (alEq(alHead(ins), alSym("stp-pre")) &&
			alEqual(ins, []any{alSym("stp-pre"), 9, 30, 31, -2}) &&
			(!((alAt(st, 20) & 2) == 0))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isTc) &&
			(tcOff == 224) &&
			(alHas(alAt(st, 15), xavI1(ins)) ||
				(xavI1(ins) == 29) ||
				alTruthy(xavA64UnkPtrRegP(xavI1(ins), st)))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isTc) &&
			(tcOff == 208) &&
			((!(((crecM | alAt(st, 17)) & xavBit(xavI1(ins))) == 0)) ||
				(alHas(tcPtrs, xavI1(ins)) && (alGet(tcPtrs, xavI1(ins)) == 8704)))) {
			return ""
		} else if (alEq(op, alSym("str-x")) &&
			alTruthy(isCrec) &&
			(((lo == 0) && (!((alAt(st, 17) & xavBit(xavI1(ins))) == 0))) ||
				((lo == 8) && (xavI1(ins) == 29)) ||
				((lo == 16) && alHas(alAt(st, 15), xavI1(ins))))) {
			return ""
		} else if alTruthy(xavA64DeadSpillP(ins, st)) {
			return ""
		} else if (alEq(op, alSym("stp-off")) &&
			alTruthy(isCrec) &&
			(((lo == 0) && (xavI2(ins) == 29) && (!((alAt(st, 17) & xavBit(xavI1(ins))) == 0))) ||
				((lo == 16) &&
					alHas(alAt(st, 15), xavI1(ins)) &&
					alHas(alAt(st, 13), xavI2(ins)) &&
					(alGet(alAt(st, 13), xavI2(ins)) == xavA64CodeLblMark())))) {
			return ""
		} else {
			return alCat(fnName, "@", alStr(idx), ": forbidden store escaping TC/frame/stack pointer to memory")
		}
	}
}

// True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`).
func xavA64CdStpPreP(ins []any) bool {
	return (alEq(alHead(ins), alSym("stp-pre")) &&
		alEqual(xavI3(ins), 31) &&
		alEqual(xavI4(ins), -2) &&
		((alEqual(xavI1(ins), 0) && alEqual(xavI2(ins), 1)) ||
			(alEqual(xavI1(ins), 2) && alEqual(xavI2(ins), 3)) ||
			(alEqual(xavI1(ins), 4) && alEqual(xavI2(ins), 5)) ||
			(alEqual(xavI1(ins), 6) && alEqual(xavI2(ins), 7))))
}

// Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
// for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
func xavA64CheckStore(ins []any, st []any, strictP bool, fnName string, idx int64, inPat bool, rawMvP bool) string {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("cmp-i"), alSym("cmp-r"), alSym("ldur-x"), alSym("ldr-x"), alSym("ldp-off"), alSym("lbl"), alSym("bl"), alSym("blr"), alSym("tst-bm"), alSym("and-bm"), alSym("cset"), alSym("movk"), alSym("ubfm"), alSym("sbfm"):
		return ""
	default:
		tcPtrs := alAt(st, 14)
		stkPtrs := alAt(st, 15)
		unkM := alAt(st, 16)
		crecM := alAt(st, 19)
		dbase := xavA64DynStoreBase(ins)
		didx := func() any { if (dbase >= 0) { return xavA64DynIndex(ins) }; return -1 }()
		saRaw := alAt(st, 25)
		saAll := func() any { if (saRaw == 0) { return 0 }; return ((saRaw & 1073741823) | alShr(saRaw, 30)) }()
		if ((didx >= 0) && (didx < 31) && (!((saAll & xavBit(didx)) == 0))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden store through static code/data label address x", alStr(didx))
		} else if ((didx >= 0) && (didx < 31) && (!((alAt(st, 33) & xavBit(didx)) == 0))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden store through call-clobbered dead register x", alStr(didx))
		} else if ((didx >= 0) && (didx < 31) && alTruthy(xavA64FramePtrRegP(didx, st))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden indexed store with frame/stack/TC index x", alStr(didx))
		} else if (dbase >= 0) {
			if ((dbase < 31) && (!((saAll & xavBit(dbase)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": forbidden store through static code/data label address x", alStr(dbase))
			} else if ((dbase < 31) && (!((alAt(st, 33) & xavBit(dbase)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": forbidden store through call-clobbered dead register x", alStr(dbase))
			} else if ((dbase == 31) || alTruthy(xavA64FramePtrRegP(dbase, st))) {
				return alCat(fnName, "@", alStr(idx), ": forbidden indexed/atomic store through frame/stack/TC base x", alStr(dbase))
			} else {
				return xavA64CheckPtrEscape(ins, st, dbase, 0, fnName, idx)
			}
		} else {
			isSt, base, lo, hi := xavA64StoreSpan(ins)
			if (!alTruthy(isSt)) {
				return ""
			} else if ((base >= 0) && (base < 31) && (!((saAll & xavBit(base)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": forbidden store through static code/data label address x", alStr(base))
			} else {
				eEsc := xavA64CheckPtrEscape(ins, st, base, lo, fnName, idx)
				if (!(alEqual(eEsc, ""))) {
					return eEsc
				} else if (alEq(op, alSym("stp-pre")) && alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2})) {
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
					if ((!(base == 28)) && (elo < 232) && (ehi > 216)) {
						return alCat(fnName, "@", alStr(idx), ": forbidden MV count/marker store through non-x28 TC copy [x28 + ", alStr(elo), "]")
					} else if (alTruthy(rawMvP) && (!(base == 28)) && (elo < 264) && (ehi > 216)) {
						return alCat(fnName, "@", alStr(idx), ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + ", alStr(elo), "]")
					} else if ((elo < 232) && (ehi > 216) && (!(alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))))) {
						return alCat(fnName, "@", alStr(idx), ": forbidden non-qword-GPR store to MV count/marker [x28 + ", alStr(elo), "]")
					} else if (!(alTruthy(xavA64TcStoreSpanOkP(elo, ehi, strictP)))) {
						return alCat(fnName, "@", alStr(idx), ": forbidden write to private TC slot [x28 + ", alStr(elo), "]")
					} else if ((elo < 336) && (ehi > 328) && (!(alTruthy(xavA64FuelStoreOkP(ins, st, elo))))) {
						return alCat(fnName, "@", alStr(idx), ": sandbox fuel [x28 + 328] written with a value that is not the current", " fuel minus a positive immediate")
					} else if ((elo < 8736) &&
						(ehi > 8704) &&
						(!(alTruthy(xavA64CrecStoreOkP(ins, alWrap((elo - 8704)), st))))) {
						return alCat(fnName, "@", alStr(idx), ": unverified catch record field store at [x28 + ", alStr(elo), "]")
					} else if ((elo < 8736) && (ehi > 8704) && (!alTruthy(inPat))) {
						return alCat(fnName, "@", alStr(idx), ": catch record field store outside the verified catch-enter sequence")
					} else if ((elo < 216) &&
						(ehi > 208) &&
						((!(elo == 208)) || (!(ehi == 216)) || (!(alTruthy(xavA64CatchTopSrcOkP(ins, st)))))) {
						return alCat(fnName, "@", alStr(idx), ": catch top [x28 + 208] set to an unverified catch record")
					} else if ((elo == 208) && (!alTruthy(inPat)) && alTruthy(xavA64CrecInstallSrcP(xavI1(ins), st))) {
						return alCat(fnName, "@", alStr(idx), ": catch record installed outside the verified catch-enter sequence")
					} else {
						return ""
					}
				} else if ((base < 31) && (!((crecM & xavBit(base)) == 0))) {
					if (!(alTruthy(xavA64CrecStoreOkP(ins, lo, st)))) {
						return alCat(fnName, "@", alStr(idx), ": unverified catch record field store at offset ", alStr(lo))
					} else if (!alTruthy(inPat)) {
						return alCat(fnName, "@", alStr(idx), ": catch record field store outside the verified catch-enter sequence")
					} else {
						return ""
					}
				} else if ((base < 31) &&
					((base == 30) || (!(((unkM | (alAt(st, 17) | alAt(st, 18))) & xavBit(base)) == 0)))) {
					return alCat(fnName, "@", alStr(idx), ": store through unknown-offset frame/TC pointer x", alStr(base))
				} else if ((base >= 0) && (base < 31) && (!((alAt(st, 33) & xavBit(base)) == 0))) {
					return alCat(fnName, "@", alStr(idx), ": forbidden store through call-clobbered dead register x", alStr(base))
				} else {
					return ""
				}
			}
		}
	}
}

// Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
// reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
// local
func xavA64CdLoadErr(ins []any, st []any, fnName string, idx int64) string {
	cd := alAt(st, 33)
	if (cd == 0) {
		return ""
	} else {
		op := alHead(ins)
		w := xavA64LoadWidth(op)
		if (w == 0) {
			return ""
		} else {
			di := xavA64DynIndex(ins)
			b := func() any {
				if ((di < 0) &&
					(alEq(op, alSym("ldp-off")) ||
						alEq(op, alSym("ldp-post")) ||
						alEq(op, alSym("ldp-d-off")) ||
						alEq(op, alSym("ldp-q-off")))) {
					return xavI3(ins)
				} else {
					return xavI2(ins)
				}
			}()
			if ((b >= 0) && (b < 31) && (!((cd & xavBit(b)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": memory load through call-clobbered dead register x", alStr(b))
			} else if ((di >= 0) && (di < 31) && (!((cd & xavBit(di)) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": memory load through call-clobbered dead index register x", alStr(di))
			} else if ((di < 0) && (!((cd & 2147483648) == 0)) && alTruthy(xavA64FpLoadOpP(op))) {
				isStk, boff := xavA64StkBaseOff(b, st)
				lo := alWrap((boff + xavA64LoadOff(ins)))
				if (alTruthy(isStk) && alTruthy(xavA64WordBitOverlapP(alAt(st, 23), lo, alWrap((lo + w)), 8))) {
					return alCat(fnName, "@", alStr(idx), ": call-clobbered dead register escapes into an FP/SIMD register")
				} else {
					return ""
				}
			} else {
				return ""
			}
		}
	}
}

// Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
// sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
// marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
// plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
func xavA64StepCd(ins []any, st []any, wmask int64, rmvM XaiStrIntMap) int64 {
	op := alHead(ins)
	cd0 := alAt(st, 33)
	if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
		cdHi := ((cd0 & 2147483648) | (cd0 & (262143 ^ 2147483647)))
		tgt := func() any { if alEq(op, alSym("bl")) { return xavI1(ins) }; return nil }()
		retM := func() any {
			if (!stringp(tgt)) {
				return 1
			} else if (alEqual(tgt, "rt_arena_enter") || alEqual(tgt, "rt_arena_unwind_to")) {
				return 0
			} else if alHas(rmvM, tgt) {
				return alGet(rmvM, tgt)
			} else {
				return 1
			}
		}()
		cdLo := (65535 & (retM ^ 65535))
		return (cdHi | cdLo)
	} else if (cd0 == 0) {
		return 0
	} else if ((wmask & 2147483647) == 0) {
		return cd0
	} else {
		spBit := (cd0 & 2147483648)
		cdGpr := (cd0 & 2147483647)
		cdKeep := (spBit | (cdGpr & (wmask ^ 2147483647)))
		if (spBit == 0) {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("movz"), alSym("movn"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("cset"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldp-off"), alSym("ldp-post"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"):
				return cdKeep
			case alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("ubfm"), alSym("sbfm"), alSym("neg-r"), alSym("mvn-r"):
				s := xavI2(ins)
				if ((s >= 0) && (s < 31) && (!((cdGpr & xavBit(s)) == 0))) {
					return (cdKeep | (wmask & 2147483647))
				} else {
					return cdKeep
				}
			case alSym("movk"):
				s := xavI1(ins)
				if ((s >= 0) && (s < 31) && (!((cdGpr & xavBit(s)) == 0))) {
					return (cdKeep | (wmask & 2147483647))
				} else {
					return cdKeep
				}
			case alSym("add-r"), alSym("sub-r"), alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("csel"), alSym("mul"):
				s1 := xavI2(ins)
				s2 := xavI3(ins)
				if ((alEq(op, alSym("eor-r")) || alEq(op, alSym("sub-r"))) && alEqual(s1, s2)) {
					return cdKeep
				} else if (((s1 >= 0) && (s1 < 31) && (!((cdGpr & xavBit(s1)) == 0))) ||
					((s2 >= 0) && (s2 < 31) && (!((cdGpr & xavBit(s2)) == 0)))) {
					return (cdKeep | (wmask & 2147483647))
				} else {
					return cdKeep
				}
			default:
				if (!((xavA64GprValReadMask(ins) & cdGpr) == 0)) {
					return (cdKeep | (wmask & 2147483647))
				} else {
					return cdKeep
				}
			}
		} else if (alEq(op, alSym("ldp-post")) || alEq(op, alSym("ldp-off"))) {
			isStk, boff := xavA64StkBaseOff(xavI3(ins), st)
			if (!alTruthy(isStk)) {
				return cdKeep
			} else {
				es := alAt(st, 23)
				lo := alWrap((boff + func() any { if alEq(op, alSym("ldp-off")) { return alWrap((8 * xavI4(ins))) }; return 0 }()))
				r1 := xavI1(ins)
				r2 := xavI2(ins)
				b1 := func() any { if ((r1 >= 0) && (r1 < 31) && alTruthy(xavA64WordBitOverlapP(es, lo, alWrap((lo + 8)), 8))) { return xavBit(r1) }; return 0 }()
				b2 := func() any {
					if ((r2 >= 0) &&
						(r2 < 31) &&
						alTruthy(xavA64WordBitOverlapP(es, alWrap((lo + 8)), alWrap((lo + 16)), 8))) {
						return xavBit(r2)
					} else {
						return 0
					}
				}()
				return (cdKeep | (b1 | b2))
			}
		} else if ((xavA64LoadWidth(op) > 0) && (xavA64DynIndex(ins) < 0)) {
			isStk, boff := xavA64StkBaseOff(xavI2(ins), st)
			lo := alWrap((boff + xavA64LoadOff(ins)))
			if (alTruthy(isStk) &&
				alTruthy(xavA64WordBitOverlapP(alAt(st, 23), lo, alWrap((lo + xavA64LoadWidth(op))), 8))) {
				return (cdKeep | (wmask & 2147483647))
			} else {
				return cdKeep
			}
		} else if (cdGpr == 0) {
			return spBit
		} else if ((alEq(op, alSym("eor-r")) || alEq(op, alSym("sub-r"))) && alEqual(xavI2(ins), xavI3(ins))) {
			return cdKeep
		} else if (!((xavA64GprValReadMask(ins) & cdGpr) == 0)) {
			return (cdKeep | (wmask & 2147483647))
		} else {
			return cdKeep
		}
	}
}

// Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
// unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
// delivery, and `xav-a64-check-inst-policy`. "" or why.
func xavA64InstPolicyErr(ins []any, st []any, fnEntries XaiStrSet, localLbls XaiStrSet, strictP bool, fnName string, idx int64, t2InB int64, ctx []any) string {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("cmp-i"), alSym("cmp-r"), alSym("lbl"), alSym("stp-off"), alSym("stur-x"), alSym("str-x"), alSym("stp-pre"), alSym("tst-bm"), alSym("and-bm"), alSym("cset"), alSym("movk"), alSym("ubfm"), alSym("sbfm"), alSym("add-r"), alSym("sub-r"), alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("mul"), alSym("csel"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("movn"), alSym("neg-r"), alSym("mvn-r"), alSym("orr-bm"), alSym("eor-bm"), alSym("bic-r"):
		return ""
	case alSym("bl"), alSym("blr"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("adr-str-x"), alSym("fmov-dx"), alSym("fmov-sx"), alSym("scvtf-dx"), alSym("v-dup-gpr"):
		if (alEq(op, alSym("bl")) && (!(alEqual(xavA64UnwindDeliverErr(xavI1(ins), st), "")))) {
			return alCat(fnName, "@", alStr(idx), ": ", xavA64UnwindDeliverErr(xavI1(ins), st))
		} else {
			return xavA64CheckInstPolicy(ins, st, fnEntries, localLbls, strictP, fnName, idx, ctx)
		}
	case alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursb-x"), alSym("ldrsb-x"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"):
		ue := func() any { if (alAt(st, 32) == nil) { return "" }; return xavA64UnwrittenReadErr(ins, st, fnName, idx) }()
		b := xavI2(ins)
		if (!(alEqual(ue, ""))) {
			return ue
		} else if ((b >= 0) && (b < 31) && (!((alAt(st, 33) & xavBit(b)) == 0))) {
			return alCat(fnName, "@", alStr(idx), ": memory load through call-clobbered dead register x", alStr(b))
		} else {
			return ""
		}
	case alSym("ldp-off"), alSym("ldp-post"):
		ue := func() any { if (alAt(st, 32) == nil) { return "" }; return xavA64UnwrittenReadErr(ins, st, fnName, idx) }()
		b := xavI3(ins)
		if (!(alEqual(ue, ""))) {
			return ue
		} else if ((b >= 0) && (b < 31) && (!((alAt(st, 33) & xavBit(b)) == 0))) {
			return alCat(fnName, "@", alStr(idx), ": memory load through call-clobbered dead register x", alStr(b))
		} else {
			return ""
		}
	case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		if (alAt(st, 33) == 0) {
			return ""
		} else {
			return xavA64CdLoadErr(ins, st, fnName, idx)
		}
	case alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("ldp-d-off"), alSym("ldp-q-off"):
		ue := func() any { if (alAt(st, 32) == nil) { return "" }; return xavA64UnwrittenReadErr(ins, st, fnName, idx) }()
		ce := func() any { if (alAt(st, 33) == 0) { return "" }; return xavA64CdLoadErr(ins, st, fnName, idx) }()
		k := xavA64LinkLoadKind(ins, st, t2InB)
		if (!(alEqual(ue, ""))) {
			return ue
		} else if (k == 1) {
			return alCat(fnName, "@", alStr(idx), ": saved frame link escapes into an FP/SIMD register")
		} else if (k == 2) {
			return alCat(fnName, "@", alStr(idx), ": private thread-context word escapes into an FP/SIMD register")
		} else if (!(alEqual(ce, ""))) {
			return ce
		} else {
			return ""
		}
	case alSym("mrs-sysreg"), alSym("msr-sysreg"), alSym("hvc"), alSym("smc"), alSym("wfi"), alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"), alSym("tlbi-aside1is"), alSym("tlbi-vae1is"), alSym("msr-daifset"), alSym("msr-daifclr"):
		if alTruthy(strictP) {
			return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(op))
		} else if ((alEq(op, alSym("msr-sysreg")) ||
				alEq(op, alSym("tlbi-aside1is")) ||
				alEq(op, alSym("tlbi-vae1is"))) &&
			(alTruthy(xavA64TcRegP(xavI1(ins), st)) || alTruthy(xavA64UnkPtrRegP(xavI1(ins), st)))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden ", alStr(op), " from TC/unknown pointer x", alStr(xavI1(ins)))
		} else {
			return ""
		}
	default:
		return ""
	}
}

// Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
// or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
// published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
// `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
// `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
func xavA64ExitPtrErr(st []any, what string, retM int64) string {
	if (!(alEqual(what, "ret"))) {
		if ((alAt(st, 20) & 98336) == 0) {
			return ""
		} else {
			return alCat(what, " after unchecked multi-value marker [x28 + 224] publication")
		}
	} else {
		fl := alAt(st, 20)
		badPub := (((retM & 255) <= 1) && (!((fl & 32) == 0)))
		pubP := (!((fl & 32768) == 0))
		k := func() any { if alTruthy(pubP) { return (alShr(fl, 6) & 15) }; return 0 }()
		pubM := func() any {
			if (!alTruthy(pubP)) {
				return 0
			} else if ((k >= 1) && (k <= 8)) {
				return alWrap((xavBit(k) - 1))
			} else {
				return 255
			}
		}()
		fwdM := func() any { if (!((fl & 65536) == 0)) { return (alShr(fl, 17) & 255) }; return 0 }()
		mvM := (pubM | fwdM)
		chkM := ((1 | (retM & 255)) | mvM)
		pm := (chkM & xavA64AllPtrMask(st))
		cm := ((1 | mvM) & alAt(st, 33))
		if (!(pm == 0)) {
			return alCat(what, " returns a frame/stack/TC pointer in x", alStr(xavFirstBitLoop(pm, 0)))
		} else if (!(cm == 0)) {
			return alCat(what, " returns a call-clobbered dead register in x", alStr(xavFirstBitLoop(cm, 0)))
		} else if alTruthy(badPub) {
			return "ret returns after unverified multi-value marker [x28 + 224] publication"
		} else {
			return ""
		}
	}
}

// Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
// non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
// collect local tail-call targets `(values direct-pub tail-tgts)`.
// local
func xavA64ScanMvPub(imap []any, i int64, n int64, l2b XaiStrIntMap, cfgm map[any]any, pub bool, ttgts []any) (bool, []any) {
	if (alTruthy(pub) || (i >= n)) {
		return pub, ttgts
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("str-x"), alSym("stur-x"):
			if (alEqual(xavI3(ins), 224) && (!(alEqual(xavI1(ins), 31)))) {
				return true, ttgts
			} else {
				return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
			}
		case alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"), alSym("stur-q"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"):
			isSt, b, lo, hi := xavA64StoreSpan(ins)
			if (alTruthy(isSt) && alEqual(b, 28) && (lo < 232) && (hi > 224)) {
				return true, ttgts
			} else {
				return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
			}
		case alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
			tgt := func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case alSym("b"):
					return xavI1(ins)
				case alSym("tbz"), alSym("tbnz"):
					return xavI3(ins)
				default:
					return xavI2(ins)
				}
			}()
			if (stringp(tgt) && (!(alHas(l2b, xavLblKey(tgt)))) && (!alTruthy(xavA64TrapLblP(tgt)))) {
				tg := func() any { if alEqual(tgt, "rt_tail_guard") { return xavA64BlkRegSrc(imap, alWrap((i - 1)), 10, 256, true) }; return tgt }()
				if ((!stringp(tg)) ||
					alEqual(tg, "rt_call_clo") ||
					alEqual(tg, "rt_b_funcall") ||
					alEqual(tg, "rt_b_apply") ||
					alEqual(tg, "rt_tail_guard")) {
					return true, ttgts
				} else if alTruthy(xavStrStartsWithP(tg, "rt_")) {
					return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
				} else if (!(alHas(cfgm, tg))) {
					return true, ttgts
				} else {
					return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, alCons(tg, ttgts))
				}
			} else {
				return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
			}
		case alSym("br"):
			if (alTruthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
				(xavA64CatchUnwindLen(
					imap,
					func() any { if (i > 5) { return alWrap((i - 5)) }; return 0 }(),
					alWrap((i + 1)),
				) > 0)) {
				return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
			} else {
				return true, ttgts
			}
		default:
			return xavA64ScanMvPub(imap, alWrap((i + 1)), n, l2b, cfgm, pub, ttgts)
		}
	}
}

// Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup.
// local
func xavA64MvPubInit(cfgs []any, cfgm map[any]any, pubs XaiStrSet, edges []any) (XaiStrSet, []any) {
	if (cfgs == nil) {
		return pubs, edges
	} else {
		c := alHead(cfgs)
		nm := alHead(c)
		cfg := alTail(c)
		if (!pairp(cfg)) {
			return xavA64MvPubInit(alTail(cfgs), cfgm, alPut(pubs, nm, true), edges)
		} else {
			pub, tt := xavA64ScanMvPub(nth(0, cfg), 0, alLen(nth(0, cfg)), nth(3, cfg), cfgm, nil, nil)
			return xavA64MvPubInit(
				alTail(cfgs),
				cfgm,
				func() any { if alTruthy(pub) { return alPut(pubs, nm, true) }; return pubs }(),
				func() any { if (alTruthy(pub) || (tt == nil)) { return edges }; return alCons(alCons(nm, tt), edges) }(),
			)
		}
	}
}

// True when any target in `ts` is already in `pubs`.
// local
func xavA64AnyInSetP(ts []any, pubs XaiStrSet) bool {
	if (ts == nil) {
		return nil
	} else if alHas(pubs, alHead(ts)) {
		return true
	} else {
		return xavA64AnyInSetP(alTail(ts), pubs)
	}
}

// One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`.
// local
func xavA64MvPubPass(edges []any, pubs XaiStrSet, rem []any, chg bool) (XaiStrSet, []any, bool) {
	if (edges == nil) {
		return pubs, rem, chg
	} else {
		e := alHead(edges)
		if alTruthy(xavA64AnyInSetP(alTail(e), pubs)) {
			return xavA64MvPubPass(alTail(edges), alPut(pubs, alHead(e), true), rem, true)
		} else {
			return xavA64MvPubPass(alTail(edges), pubs, alCons(e, rem), chg)
		}
	}
}

// Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion).
// local
func xavA64MvPubFix(edges []any, pubs XaiStrSet, k int64) XaiStrSet {
	if (edges == nil) {
		return pubs
	} else if (k <= 0) {
		return xavListFold(
			func(acc XaiStrSet, e any) XaiStrSet {
				return alNarrow[XaiStrSet](alPut(acc, alHead(e), true))
			},
			pubs,
			edges,
		)
	} else {
		p2, r2, chg := xavA64MvPubPass(edges, pubs, nil, nil)
		if alTruthy(chg) {
			return xavA64MvPubFix(r2, p2, alWrap((k - 1)))
		} else {
			return p2
		}
	}
}

// Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
// through a chain of tail calls.
func xavA64BuildMvPubSet(cfgs []any, cfgm map[any]any) XaiStrSet {
	pubs, edges := xavA64MvPubInit(cfgs, cfgm, map[any]any{}, nil)
	return xavA64MvPubFix(edges, pubs, alWrap((2 + xavListLen(edges))))
}

// True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
// `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
func xavA64FnReadsMvP(imap []any, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (alEq(op, alSym("ldp-off")) && alEqual(xavI4(ins), 27)) {
			return true
		} else if ((alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) && alEqual(xavI3(ins), 224)) {
			return true
		} else {
			return xavA64FnReadsMvP(imap, alWrap((i + 1)), n)
		}
	}
}

// Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start).
// local
func xavA64MatchJtblBrP(imap []any, i int64, r any) bool {
	jt, _, _ := xavA64MatchJtblBr(
	imap,
	func() any { if (i > 16) { return alWrap((i - 16)) }; return 0 }(),
	i,
	r,
)
	return jt
}

// Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
// `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
// `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
func xavA64FlagsMerge(fa int64, fb int64, sameX9s bool) int64 {
	lo0 := ((fa & fb) & 31)
	lo1 := func() any { if alTruthy(sameX9s) { return lo0 }; return (lo0 & (4 ^ 31)) }()
	bad := ((fa | fb) & 32)
	pub := ((fa | fb) & 32768)
	fwd := ((fa | fb) & 33488896)
	ca := (alShr(fa, 6) & 15)
	cb := (alShr(fb, 6) & 15)
	cnt := func() any {
		if (ca == cb) {
			return ca
		} else if (!(pub == 0)) {
			if (ca > cb) {
				return ca
			} else {
				return cb
			}
		} else {
			return 0
		}
	}()
	ra := (alShr(fa, 10) & 31)
	rb := (alShr(fb, 10) & 31)
	cr := func() any { if (ra == rb) { return ra }; return 31 }()
	return (lo1 | (bad | (pub | (fwd | (alWrap(alShl(cnt, 6)) | alWrap(alShl(cr, 10)))))))
}

// True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`.
// local
func xavA64TgtMayMvP(tgt any, mvPub XaiStrSet, cfgm any) bool {
	if (!stringp(tgt)) {
		return true
	} else if (alEqual(tgt, "rt_call_clo") ||
		alEqual(tgt, "rt_b_funcall") ||
		alEqual(tgt, "rt_b_apply") ||
		alEqual(tgt, "rt_tail_guard")) {
		return true
	} else if alTruthy(xavStrStartsWithP(tgt, "rt_")) {
		return nil
	} else if alHas(mvPub, tgt) {
		return true
	} else if ((!(cfgm == nil)) && alHas(cfgm, tgt)) {
		return nil
	} else {
		return true
	}
}

// Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
// (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
// local
func xavA64RtMvClrP(lbl any) bool {
	return (stringp(lbl) &&
		(alLen(lbl) >= 6) &&
		(alAt(lbl, 0) == 114) &&
		(alAt(lbl, 1) == 116) &&
		(alAt(lbl, 2) == 95) &&
		alTruthy(func() any {
			__xar_case_k := alAt(lbl, 3)
			switch __xar_case_k {
			case 97:
				return (alEqual(lbl, "rt_add2") ||
					alEqual(lbl, "rt_add2_fold") ||
					alEqual(lbl, "rt_alloc") ||
					alEqual(lbl, "rt_alloc_slow"))
			case 98:
				return (alEqual(lbl, "rt_b_vec_ref") ||
					alEqual(lbl, "rt_b_at") ||
					alEqual(lbl, "rt_b_cons") ||
					alEqual(lbl, "rt_b_equal") ||
					alEqual(lbl, "rt_b_bytes_skip_ws") ||
					alEqual(lbl, "rt_b_bytes_find_html_special") ||
					alEqual(lbl, "rt_b_bytes_scan_atom") ||
					alEqual(lbl, "rt_b_bytes_find_byte") ||
					alEqual(lbl, "rt_b_map_get") ||
					alEqual(lbl, "rt_b_map_put") ||
					alEqual(lbl, "rt_b_map_get_raw") ||
					alEqual(lbl, "rt_b_map_get_sym_raw") ||
					alEqual(lbl, "rt_b_map_get_id_sub") ||
					alEqual(lbl, "rt_b_map_get_str_sub") ||
					alEqual(lbl, "rt_b_map_has") ||
					alEqual(lbl, "rt_b_map_del") ||
					alEqual(lbl, "rt_b_map_keys") ||
					alEqual(lbl, "rt_b_make_map") ||
					alEqual(lbl, "rt_b_reverse") ||
					alEqual(lbl, "rt_b_substring") ||
					alEqual(lbl, "rt_b_lt") ||
					alEqual(lbl, "rt_b_gt") ||
					alEqual(lbl, "rt_b_le") ||
					alEqual(lbl, "rt_b_ge") ||
					alEqual(lbl, "rt_b_num_eq") ||
					alEqual(lbl, "rt_b_char_code_at") ||
					alEqual(lbl, "rt_b_char_code") ||
					alEqual(lbl, "rt_b_int") ||
					alEqual(lbl, "rt_b_string_ref") ||
					alEqual(lbl, "rt_b_car") ||
					alEqual(lbl, "rt_b_cdr") ||
					alEqual(lbl, "rt_b_bytes_concat") ||
					alEqual(lbl, "rt_b_string_append") ||
					alEqual(lbl, "rt_b_string_downcase") ||
					alEqual(lbl, "rt_b_format_sexp") ||
					alEqual(lbl, "rt_b_str") ||
					alEqual(lbl, "rt_b_sym") ||
					alEqual(lbl, "rt_b_len") ||
					alEqual(lbl, "rt_b_length") ||
					alEqual(lbl, "rt_b_nth") ||
					alEqual(lbl, "rt_b_elt") ||
					alEqual(lbl, "rt_b_member") ||
					alEqual(lbl, "rt_b_append") ||
					alEqual(lbl, "rt_b_assoc") ||
					alEqual(lbl, "rt_b_put"))
			case 99:
				return alEqual(lbl, "rt_cmp")
			case 100:
				return alEqual(lbl, "rt_div2")
			case 101:
				return alEqual(lbl, "rt_equal_bool")
			case 102:
				return (alEqual(lbl, "rt_fbip_reverse") || alEqual(lbl, "rt_fbip_map_put"))
			case 109:
				return (alEqual(lbl, "rt_mul2") || alEqual(lbl, "rt_mod2") || alEqual(lbl, "rt_mul2_fold"))
			case 110:
				return alEqual(lbl, "rt_neg")
			case 115:
				return (alEqual(lbl, "rt_sub2") ||
					alEqual(lbl, "rt_str_append2") ||
					alEqual(lbl, "rt_sub2_fold") ||
					alEqual(lbl, "rt_str_range_to_sym") ||
					alEqual(lbl, "rt_str_range_to_str"))
			case 116:
				return (alEqual(lbl, "rt_tail_guard_chk") || alEqual(lbl, "rt_tail_guard"))
			default:
				return nil
			}
		}()))
}

// Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
// returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
// local
func xavA64MvClrBlk(imap []any, s int64, i int64, e int64, l2b XaiStrIntMap, sv XaiStrSet, clr bool) (bool, bool, bool) {
	if (i >= e) {
		return true, clr, nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ret"):
			return clr, clr, true
		case alSym("brk"):
			return true, clr, true
		case alSym("bl"):
			tgt := xavI1(ins)
			if (stringp(tgt) && alTruthy(xavA64TrapLblP(tgt))) {
				return true, clr, true
			} else if (alTruthy(xavA64RtMvClrP(tgt)) || (stringp(tgt) && alHas(sv, tgt))) {
				return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, true)
			} else {
				return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, nil)
			}
		case alSym("blr"):
			return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, nil)
		case alSym("str-x"), alSym("stur-x"):
			if alEqual(xavI3(ins), 224) {
				return xavA64MvClrBlk(
					imap,
					s,
					alWrap((i + 1)),
					e,
					l2b,
					sv,
					(alEqual(xavI1(ins), 31) && alEqual(xavI2(ins), 28)),
				)
			} else {
				return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, clr)
			}
		case alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"), alSym("stur-q"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"):
			isSt, b, lo, hi := xavA64StoreSpan(ins)
			if (alTruthy(isSt) && alEqual(b, 28) && (lo < 232) && (hi > 224)) {
				return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, nil)
			} else {
				return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, clr)
			}
		case alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
			tgt := func() any {
				__xar_case_k_2 := op
				switch __xar_case_k_2 {
				case alSym("b"):
					return xavI1(ins)
				case alSym("tbz"), alSym("tbnz"):
					return xavI3(ins)
				default:
					return xavI2(ins)
				}
			}()
			if (stringp(tgt) && (!(alHas(l2b, xavLblKey(tgt)))) && (!alTruthy(xavA64TrapLblP(tgt)))) {
				tg := func() any { if alEqual(tgt, "rt_tail_guard") { return xavA64BlkRegSrc(imap, alWrap((i - 1)), 10, 256, true) }; return tgt }()
				if (stringp(tg) && (alTruthy(xavA64RtMvClrP(tg)) || alHas(sv, tg))) {
					return true, clr, alEq(op, alSym("b"))
				} else {
					return nil, clr, true
				}
			} else {
				return true, clr, alEq(op, alSym("b"))
			}
		case alSym("br"):
			if (alTruthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
				(xavA64CatchUnwindLen(imap, s, alWrap((i + 1))) > 0)) {
				return true, clr, true
			} else {
				return nil, clr, true
			}
		default:
			return xavA64MvClrBlk(imap, s, alWrap((i + 1)), e, l2b, sv, clr)
		}
	}
}

// Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil).
// local
func xavA64MvClrPush(succs []any, out bool, addr []any, inM map[any]any, wl []any) (map[any]any, []any) {
	if (succs == nil) {
		return inM, wl
	} else {
		sb := alHead(succs)
		v := func() any { if alTruthy(xavAmirHasBlkP(addr, sb)) { return nil }; return out }()
		if (!(alHas(inM, sb))) {
			return xavA64MvClrPush(alTail(succs), out, addr, alPut(inM, sb, v), alCons(sb, wl))
		} else {
			ov := alGet(inM, sb)
			if (alTruthy(ov) && (!alTruthy(v))) {
				return xavA64MvClrPush(alTail(succs), out, addr, alPut(inM, sb, nil), alCons(sb, wl))
			} else {
				return xavA64MvClrPush(alTail(succs), out, addr, inM, wl)
			}
		}
	}
}

// Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`.
// local
func xavA64MvClrWl(wl []any, inM map[any]any, cfg []any, sv XaiStrSet, fuel int64) bool {
	if (wl == nil) {
		return true
	} else if (fuel <= 0) {
		return nil
	} else {
		b := alHead(wl)
		imap := nth(0, cfg)
		bmap := nth(1, cfg)
		br := alAt(bmap, b)
		ok, out, dead := xavA64MvClrBlk(imap, alHead(br), alHead(br), alTail(br), nth(3, cfg), sv, alGet(inM, b))
		if (!alTruthy(ok)) {
			return nil
		} else if alTruthy(dead) {
			return xavA64MvClrWl(alTail(wl), inM, cfg, sv, alWrap((fuel - 1)))
		} else {
			succs := xavA64X9Succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg))
			m1, w1 := xavA64MvClrPush(succs, out, nth(4, cfg), inM, alTail(wl))
			return xavA64MvClrWl(w1, m1, cfg, sv, alWrap((fuel - 1)))
		}
	}
}

// Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too.
// local
func xavA64MvClrSeed(addr []any, inM map[any]any, wl []any) (map[any]any, []any) {
	if (addr == nil) {
		return inM, wl
	} else {
		b := alHead(addr)
		if alHas(inM, b) {
			return xavA64MvClrSeed(alTail(addr), inM, wl)
		} else {
			return xavA64MvClrSeed(alTail(addr), alPut(inM, b, nil), alCons(b, wl))
		}
	}
}

// One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
// After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
// local
func xavA64MvClrPass(cfgs []any, sv XaiStrSet, dirty any, dropped XaiStrSet) (XaiStrSet, XaiStrSet) {
	if (cfgs == nil) {
		return sv, dropped
	} else {
		c := alHead(cfgs)
		nm := alHead(c)
		cfg := alTail(c)
		if (!(alHas(sv, nm))) {
			return xavA64MvClrPass(alTail(cfgs), sv, dirty, dropped)
		} else if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
			return xavA64MvClrPass(alTail(cfgs), alDel(sv, nm), dirty, alPut(dropped, nm, true))
		} else if ((!(dirty == nil)) && (!(alTruthy(xavA64AnyInSetP(nth(6, cfg), dirty))))) {
			return xavA64MvClrPass(alTail(cfgs), sv, dirty, dropped)
		} else {
			im0, wl0 := xavA64MvClrSeed(nth(4, cfg), alPut(map[any]any{}, 0, nil), []any{0})
			if alTruthy(xavA64MvClrWl(wl0, im0, cfg, sv, alWrap((32 + alWrap((nth(2, cfg) * 8)))))) {
				return xavA64MvClrPass(alTail(cfgs), sv, dirty, dropped)
			} else {
				return xavA64MvClrPass(alTail(cfgs), alDel(sv, nm), dirty, alPut(dropped, nm, true))
			}
		}
	}
}

// Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion).
// local
func xavA64MvClrFix(cfgs []any, sv XaiStrSet, dirty any, k int64) XaiStrSet {
	if (k <= 0) {
		return map[any]any{}
	} else {
		sv2, dropped := xavA64MvClrPass(cfgs, sv, dirty, map[any]any{})
		if (alLen(dropped) > 0) {
			return xavA64MvClrFix(cfgs, sv2, dropped, alWrap((k - 1)))
		} else {
			return sv2
		}
	}
}

// Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
// functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
// reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
func xavA64BuildMvSets(cfgs []any, cfgm map[any]any) []any {
	pubs := xavA64BuildMvPubSet(cfgs, cfgm)
	rds := xavListFold(
		func(acc XaiStrSet, c any) XaiStrSet {
			if (pairp(alTail(c)) && alTruthy(xavA64FnReadsMvP(nth(0, alTail(c)), 0, alLen(nth(0, alTail(c)))))) {
				return alNarrow[XaiStrSet](alPut(acc, alHead(c), true))
			} else {
				return acc
			}
		},
		map[any]any{},
		cfgs,
	)
	if (alLen(rds) == 0) {
		return []any{pubs, map[any]any{}, rds}
	} else {
		cand := xavListFold(
			func(acc XaiStrSet, c any) XaiStrSet {
				if (pairp(alTail(c)) && (!(alHas(pubs, alHead(c))))) {
					return alNarrow[XaiStrSet](alPut(acc, alHead(c), true))
				} else {
					return acc
				}
			},
			map[any]any{},
			cfgs,
		)
		return []any{pubs, xavA64MvClrFix(cfgs, cand, nil, 16), rds}
	}
}

// Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
// `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
// re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
// proven `mv-clr`/`rt-mv-clr` call.
func xavA64StepMvFlags(ins []any, st []any, f1 int64, wmask int64, mvSets []any, cfgm any) int64 {
	op := alHead(ins)
	cr0 := (alShr(f1, 10) & 31)
	cr1 := func() any {
		if ((alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) &&
			alTruthy(alAt(st, 1)) &&
			alTruthy(alAt(st, 2)) &&
			alEqual(xavI2(ins), 29) &&
			alEqual(xavI3(ins), 0) &&
			alTruthy(fixnump(xavI1(ins))) &&
			(xavI1(ins) < 30)) {
			return xavI1(ins)
		} else if (alEq(op, alSym("ldp-post")) && alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			return 31
		} else if ((cr0 < 30) && (!((wmask & xavBit(cr0)) == 0))) {
			return 31
		} else {
			return cr0
		}
	}()
	f2 := func() any { if (cr1 == cr0) { return f1 }; return ((f1 & 67077119) | alWrap(alShl(cr1, 10))) }()
	w8 := (wmask & 255)
	f2b := func() any { if ((!((f2 & 65536) == 0)) && (!(w8 == 0))) { return (f2 | alWrap(alShl(w8, 17))) }; return f2 }()
	if alEq(op, alSym("blr")) {
		return (f2b & (16 ^ 67108863))
	} else if alEq(op, alSym("bl")) {
		tgt := xavI1(ins)
		mvPub := alAt(mvSets, 0)
		mvClr := alAt(mvSets, 1)
		if (alTruthy(xavA64RtMvClrP(tgt)) || (stringp(tgt) && alHas(mvClr, tgt))) {
			return ((f2 & (33522656 ^ 67108863)) | 16)
		} else if ((!((f2b & 16) == 0)) && alTruthy(xavA64TgtMayMvP(tgt, mvPub, cfgm))) {
			return (f2b & (16 ^ 67108863))
		} else {
			return f2b
		}
	} else if ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) &&
		alEqual(xavI2(ins), 28) &&
		alEqual(xavI3(ins), 216)) {
		r := xavI1(ins)
		k := func() any { if (alTruthy(fixnump(r)) && alHas(alAt(st, 13), r)) { return alGet(alAt(st, 13), r) }; return 0 }()
		kc := func() any { if ((k >= 1) && (k <= 8)) { return k }; return 0 }()
		if (!((f2b & 65536) == 0)) {
			return ((f2b & (960 ^ 67108863)) | (960 | 33423360))
		} else if ((f2b & 32768) == 0) {
			return ((f2b & (33728 ^ 67108863)) | alWrap(alShl(kc, 6)))
		} else {
			ko := (alShr(f2b, 6) & 15)
			kn := func() any {
				if ((kc == 0) || (ko == 0)) {
					return 15
				} else if (kc > ko) {
					return kc
				} else {
					return ko
				}
			}()
			return ((f2b & (960 ^ 67108863)) | alWrap(alShl(kn, 6)))
		}
	} else if ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) &&
		alEqual(xavI2(ins), 28) &&
		alEqual(xavI3(ins), 224)) {
		r := xavI1(ins)
		isCfp := alOr(
			((!(alTruthy(alAt(st, 1)))) && (!(alTruthy(alAt(st, 2)))) && alEqual(r, 29)),
			func() any {
				return alAnd(
					alAt(st, 1),
					func() any {
						return alAnd(alAt(st, 2), func() any { return ((cr0 < 30) && alEqual(r, cr0)) })
					},
				)
			},
		)
		if alEqual(r, 31) {
			return ((f2 & (33522672 ^ 67108863)) | 16)
		} else if (alTruthy(isCfp) && ((alShr(f2, 6) & 15) > 0)) {
			return ((f2 & (33488944 ^ 67108863)) | 32768)
		} else if (alTruthy(isCfp) &&
			((alAt(st, 31) & 768) == 768) &&
			alTruthy(func() any {
				ovw := (255 & ((alAt(st, 31) & 254) ^ 255))
				return ((ovw & (xavA64AllPtrMask(st) | alAt(st, 33))) == 0)
			}())) {
			ovw := (255 & ((alAt(st, 31) & 254) ^ 255))
			return ((f2 & (33522672 ^ 67108863)) | (65536 | alWrap(alShl(ovw, 17))))
		} else {
			return ((f2 & (33522672 ^ 67108863)) | 32)
		}
	} else {
		return f2b
	}
}

// Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
// an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
// layout/slot mismatches are never masked while staying strictly fail-closed.
func xavA64MirFailMsg(mirFns []any, lmod any, v2P bool, mode string, msgM string) string {
	if ((!(lmod == nil)) && (stringFind(msgM, ": read of unwritten stack bytes ", 0) >= 0)) {
		okT2, msgT2 := xavA64Tier2VerifyMod(mirFns, lmod, v2P)
		if alTruthy(okT2) {
			return alCat("[", mode, " A64-MIR] ", msgM)
		} else {
			return alCat("[", mode, " A64-MIR-T2] ", msgT2)
		}
	} else {
		return alCat("[", mode, " A64-MIR] ", msgM)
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
	km := func() any { if alTruthy(trapP) { return 268435201 }; return 268435200 }()
	sa := alAt(st, 25)
	return (65536 | ((sa & km) | alWrap(alShl((alShr(sa, 30) & km), 30))))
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
	} else if (!((1 & alAt(st, 33)) == 0)) {
		return "catch-return value x0 is a call-clobbered dead register"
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

// Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown.
// local
func xavA64CatchDelivMask(imap []any, s int64, i int64, acc int64) int64 {
	if (i < s) {
		return acc
	} else {
		ins := alAt(imap, i)
		if (pairp(ins) &&
			(alEq(alHead(ins), alSym("str-x")) || alEq(alHead(ins), alSym("stur-x"))) &&
			alEqual(xavI2(ins), 28) &&
			alEqual(xavI3(ins), 216)) {
			k := func() any { if (i > s) { return xavA64BlkRegSrc(imap, alWrap((i - 1)), xavI1(ins), 64, nil) }; return nil }()
			if (alTruthy(fixnump(k)) && (k >= 1) && (k <= 8)) {
				return alWrap((xavBit(k) - 1))
			} else {
				return 255
			}
		} else {
			return xavA64CatchDelivMask(imap, s, alWrap((i - 1)), acc)
		}
	}
}

// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
// transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
// frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
// call-clobbered dead register.
func xavA64CatchTailErr(st []any, imap []any, s int64, bodyEnd int64) string {
	pm := (255 & xavA64AllPtrMask(st))
	cm := (xavA64CatchDelivMask(imap, s, alWrap((bodyEnd - 1)), 255) & alAt(st, 33))
	fm := xavA64ForgedLanes(st, 0, 0)
	if (!((!((alAt(st, 20) & 2) == 0)) && (!((alAt(st, 17) & xavBit(9)) == 0)))) {
		return "catch unwind tail without verified non-null catch-top in x9"
	} else if alTruthy(xavA64HstkLiveP(alAt(st, 26))) {
		return "catch unwind tail with own catch record still installed"
	} else if (!(pm == 0)) {
		return alCat("catch unwind tail delivers a frame/stack/TC pointer in x", alStr(xavFirstBitLoop(pm, 0)))
	} else if (!(cm == 0)) {
		return alCat("catch unwind tail delivers a call-clobbered dead register in x", alStr(xavFirstBitLoop(cm, 0)))
	} else if (!(fm == 0)) {
		return alCat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", alStr(xavFirstBitLoop(fm, 0)))
	} else {
		return ""
	}
}

// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
// `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
// local
func xavA64MarkCdStp(ins []any, st []any, nst []any) []any {
	cd := alAt(st, 33)
	es0 := alAt(nst, 23)
	nsp := alAt(nst, 0)
	r1 := xavI1(ins)
	r2 := xavI2(ins)
	es1 := func() any { if (!((cd & xavBit(r1)) == 0)) { return alPut(es0, nsp, (alMapGetOr(es0, nsp, 0) | 8)) }; return es0 }()
	es2 := func() any { if (!((cd & xavBit(r2)) == 0)) { return alPut(es1, alWrap((nsp + 8)), (alMapGetOr(es1, alWrap((nsp + 8)), 0) | 8)) }; return es1 }()
	if alEq(es2, es0) {
		return nst
	} else {
		return alNarrow[[]any](alPut(alPut(nst, 23, es2), 33, (alAt(nst, 33) | 2147483648)))
	}
}

// Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`).
func xavA64RmvTailErr(tgt any, rmvM XaiStrIntMap, retM int64, fnName string, idx int64) string {
	if ((retM <= 1) || (stringp(tgt) && alTruthy(xavA64TrapLblP(tgt)))) {
		return ""
	} else if (stringp(tgt) && alHas(rmvM, tgt) && ((alGet(rmvM, tgt) & retM) == retM)) {
		return ""
	} else {
		return alCat(fnName, "@", alStr(idx), ": raw-mv function tail-transfers to target ", alStr(tgt), " that does not return all required GPR lanes")
	}
}

// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
// its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
// as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
// `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
func xavA64StepPost(ins []any, st []any, nst []any, mvEn bool) []any {
	op := alHead(ins)
	if ((alAt(st, 31) == 0) &&
		(!(alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bl"), alSym("blr"), alSym("str-x"), alSym("stur-x"), alSym("stp-off"), alSym("stp-pre"), alSym("ldr-x"), alSym("ldur-x"):
				return true
			default:
				return nil
			}
		}())))) {
		return nst
	} else {
		n0 := func() any {
			if (alAt(st, 33) == 0) {
				return nst
			} else if alTruthy(xavA64CdStpPreP(ins)) {
				return xavA64MarkCdStp(ins, st, nst)
			} else if alTruthy(xavA64CdOwnSpillP(ins, st)) {
				return xavA64MarkCdOwn(ins, st, nst)
			} else {
				return nst
			}
		}()
		n1 := func() any {
			if alTruthy(xavA64DeadSpillP(ins, st)) {
				_, boff := xavA64StkBaseOff(xavI2(ins), st)
				w := alWrap((boff + xavI3(ins)))
				return alPut(n0, 23, alPut(alAt(n0, 23), w, (alMapGetOr(alAt(n0, 23), w, 0) | 4)))
			} else {
				return n0
			}
		}()
		n2 := xavA64HdlvPost(ins, st, n1)
		if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
			cd7 := func() any { if (alTruthy(mvEn) && (!((alAt(st, 20) & 16) == 0))) { return (alAt(n2, 33) & 254) }; return 0 }()
			h0 := (alAt(n2, 31) | xavA64DeadBits(196608))
			h1 := func() any { if (cd7 == 0) { return h0 }; return ((cd7 | 256) | (h0 & (2251799813685247 ^ -1))) }()
			return alNarrow[[]any](alPut(alPut(n2, 16, (alAt(n2, 16) | 196608)), 31, h1))
		} else {
			return n2
		}
	}
}

// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
// multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
// left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
// proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
// `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
// the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
// (xav-a64-dead-m, xav-a64-hdlv-dead).
func xavA64HdlvPost(ins []any, st []any, nst []any) []any {
	h := alAt(st, 31)
	if ((h == 0) && (!(alEq(alHead(ins), alSym("ldr-x")))) && (!(alEq(alHead(ins), alSym("ldur-x"))))) {
		return nst
	} else {
		hl := func() any { if (alTruthy(alAt(nst, 1)) && alTruthy(alAt(nst, 2)) && (alAt(st, 3) == alAt(nst, 3))) { return (h & 2251799813685247) }; return 0 }()
		n2 := alPut(nst, 31, (func() any { if (hl == 0) { return 0 }; return xavA64HdlvNext(ins, st, hl) }() | xavA64HdlvDead(ins, st, h)))
		if ((!(hl == 0)) && alTruthy(xavA64HdlvReviveP(ins, st, hl))) {
			d := xavI1(ins)
			clr := (xavBit(xavI1(ins)) ^ 2147483647)
			return alNarrow[[]any](alPut(alPut(alPut(n2, 16, (alAt(n2, 16) & clr)), 33, (alAt(n2, 33) & clr)), 22, func() any { if alTruthy(xavA64EligRegP(xavI3(ins), alAt(st, 22))) { return (alAt(n2, 22) | xavBit(d)) }; return alAt(n2, 22) }()))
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
																			return ((s >= 0) &&
																				(s < 31) &&
																				(((xavA64AllPtrMask(st) | (alAt(st, 25) | alAt(st, 33))) & xavBit(s)) == 0))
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

// Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
// local
func xavA64DiscUniqSlot(ea XaiIntIntMap, eb XaiIntIntMap) int64 {
	return alMapFold(func(acc int64, k int64, v int64) int64 {
		if ((acc == 1) || (k >= 0) || ((v & 2) == 0) || (!((alMapGetOr(eb, k, 0) & 2) == 0))) {
			return acc
		} else if (acc == 0) {
			return k
		} else {
			return 1
		}
	}, 0, ea)
}

// xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
// tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
func xavA64RefineBranchMv(imap []any, s int64, e int64, st []any, saInfo []any) ([]any, []any) {
	stT0, stF0 := xavA64RefineBranch(imap, s, e, st)
	i0 := alWrap((e - 1))
	ins0 := alAt(imap, i0)
	isBc := alEq(alHead(ins0), alSym("bcond"))
	cc := func() any { if alTruthy(isBc) { return xavI1(ins0) }; return "" }()
	dm, sw := func() any { if (alTruthy(isBc) && (alEqual(cc, "eq") || alEqual(cc, "ne"))) { return xavA64SaDiscClear(imap, s, i0, st, alAt(saInfo, 0)) }; return alValues(0, 0) }()
	stT1 := func() any { if (((!(dm == 0)) || (sw < 0)) && alEqual(cc, "eq")) { return xavA64StDropSaMask(stT0, dm, sw) }; return stT0 }()
	stF1 := func() any { if (((!(dm == 0)) || (sw < 0)) && alEqual(cc, "ne")) { return xavA64StDropSaMask(stF0, dm, sw) }; return stF0 }()
	tr, tk := func() any {
	if (alTruthy(isBc) &&
		(alEqual(cc, "eq") || alEqual(cc, "ne")) &&
		((!(alShr(alAt(st, 25), 30) == 0)) || (alLen(alAt(st, 23)) > 0))) {
		return xavA64TagTestInfo(imap, s, i0)
	} else {
		return alValues(-1, -1)
	}
}()
	pr := func() any {
		if (alTruthy(isBc) &&
			(alEqual(cc, "eq") || alEqual(cc, "ne")) &&
			(tk < 0) &&
			(i0 >= alWrap((s + 2))) &&
			(!(alShr(alAt(st, 25), 30) == 0)) &&
			alTruthy(func() any {
				p1 := alAt(imap, alWrap((i0 - 1)))
				p2 := alAt(imap, alWrap((i0 - 2)))
				return (alEq(alHead(p1), alSym("cmp-i")) &&
					alEqual(xavI1(p1), 0) &&
					alEqual(xavI2(p1), 7) &&
					alEq(alHead(p2), alSym("bl")) &&
					stringp(xavI1(p2)) &&
					alHas(alAt(saInfo, 6), xavI1(p2)))
			}())) {
			return xavA64T5PredArgReg(
				imap,
				alWrap((i0 - 3)),
				func() any { if (alWrap((i0 - 10)) > s) { return alWrap((i0 - 10)) }; return s }(),
				0,
			)
		} else {
			return -1
		}
	}()
	stT := func() any {
		if (((tk == 5) || (tk == 1)) && alEqual(cc, "eq")) {
			return xavA64StDropSlotFromLd(xavA64StDropHi(stT1, tr), imap, alWrap((i0 - 3)), tr, nil)
		} else if ((pr >= 0) && alEqual(cc, "ne")) {
			return xavA64StDropHi(stT1, pr)
		} else {
			return stT1
		}
	}()
	stF := func() any {
		if (((tk == 5) || (tk == 1)) && alEqual(cc, "ne")) {
			return xavA64StDropSlotFromLd(xavA64StDropHi(stF1, tr), imap, alWrap((i0 - 3)), tr, nil)
		} else if ((pr >= 0) && alEqual(cc, "eq")) {
			return xavA64StDropHi(stF1, pr)
		} else {
			return stF1
		}
	}()
	if ((!alTruthy(isBc)) || ((alAt(st, 31) & 1024) == 0)) {
		return stT, stF
	} else if alEqual(cc, "ne") {
		return func() any { if ((alAt(st, 31) & 256) == 0) { return stT }; return xavA64StSetBit(stT, 20, 16) }(), xavA64StSetBit(stF, 31, 512)
	} else if alEqual(cc, "eq") {
		return xavA64StSetBit(stT, 31, 512), func() any { if ((alAt(st, 31) & 256) == 0) { return stF }; return xavA64StSetBit(stF, 20, 16) }()
	} else {
		return stT, stF
	}
}

// Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
// local
func xavA64SaFnRetM(nm string, mvSets []any, rmvM XaiStrIntMap) int64 {
	if alHas(alAt(mvSets, 0), nm) {
		return 255
	} else {
		return alNarrow[int64](alMapGetOr(rmvM, nm, 1))
	}
}

// Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
// local
func xavA64RtSaPassMask(lbl any) int64 {
	if (!(stringp(lbl) &&
		(alLen(lbl) >= 6) &&
		(alAt(lbl, 0) == 114) &&
		(alAt(lbl, 1) == 116) &&
		(alAt(lbl, 2) == 95))) {
		return 0
	} else {
		__xar_case_k := alAt(lbl, 3)
		switch __xar_case_k {
		case 98:
			if (alEqual(lbl, "rt_b_car") ||
				alEqual(lbl, "rt_b_cdr") ||
				alEqual(lbl, "rt_b_caar") ||
				alEqual(lbl, "rt_b_cadr") ||
				alEqual(lbl, "rt_b_cdar") ||
				alEqual(lbl, "rt_b_cddr") ||
				alEqual(lbl, "rt_b_vec_ref") ||
				alEqual(lbl, "rt_b_at") ||
				alEqual(lbl, "rt_b_elt") ||
				alEqual(lbl, "rt_b_reverse") ||
				alEqual(lbl, "rt_b_vecx_tail") ||
				alEqual(lbl, "rt_b_vecx_take") ||
				alEqual(lbl, "rt_b_vecx_drop") ||
				alEqual(lbl, "rt_b_vecx_sub") ||
				alEqual(lbl, "rt_b_map_get") ||
				alEqual(lbl, "rt_b_map_get_raw") ||
				alEqual(lbl, "rt_b_map_get_sym_raw") ||
				alEqual(lbl, "rt_b_map_get_id_sub") ||
				alEqual(lbl, "rt_b_map_get_str_sub") ||
				alEqual(lbl, "rt_b_get") ||
				alEqual(lbl, "rt_b_str") ||
				alEqual(lbl, "rt_b_force")) {
				return 1
			} else if (alEqual(lbl, "rt_b_nth") || alEqual(lbl, "rt_b_assoc") || alEqual(lbl, "rt_b_member")) {
				return 2
			} else if (alEqual(lbl, "rt_b_append") ||
				alEqual(lbl, "rt_b_vecx_append") ||
				alEqual(lbl, "rt_b_vecx_push")) {
				return 3
			} else {
				return 0
			}
		case 102:
			if alEqual(lbl, "rt_fbip_reverse") {
				return 1
			} else {
				return 0
			}
		case 109:
			if alEqual(lbl, "rt_map_get_str_range") {
				return 1
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
// `lbl` into `(ataken, ext-clo)`.
// local
func xavA64SaAddAtaken(lbl any, ar int64, cfgm map[any]any, ataken map[any]any, extClo bool) (map[any]any, bool) {
	if (!stringp(lbl)) {
		return ataken, extClo
	} else if alHas(cfgm, lbl) {
		return xavA64SaAtakenPut(ataken, lbl, ar), extClo
	} else if alTruthy(xavScloLblP(lbl)) {
		ls := xavScloCodeLbls(lbl)
		res := xavListFold(
			func(acc any, fn string) any {
				if alHas(cfgm, fn) {
					return alCons(xavA64SaAtakenPut(alHead(acc), fn, -1), true)
				} else {
					return acc
				}
			},
			alCons(ataken, nil),
			ls,
		)
		return alHead(res), alOr(
			extClo,
			func() any {
				return ((!alTruthy(alTail(res))) && (!alTruthy(xavScloSameUnitP(lbl))))
			},
		)
	} else {
		return ataken, extClo
	}
}

// Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
// bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
// direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
// local
func xavA64SaScanFn(imap []any, i int64, n int64, m int64, nm string, cfgm map[any]any, ataken map[any]any, extClo bool) (int64, map[any]any, bool) {
	if (i >= n) {
		return m, ataken, extClo
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adr-lbl-add"))) {
			lbl := xavI2(ins)
			ar := func() any {
				if (alEq(op, alSym("adr-lbl")) && alEqual(xavI1(ins), 0)) {
					return xavA64SaAllocCloArity(
						imap,
						alWrap((i + 1)),
						func() any { if (alWrap((i + 7)) < n) { return alWrap((i + 7)) }; return n }(),
						-1,
					)
				} else {
					return -1
				}
			}()
			roAdr := func() any {
				if (stringp(lbl) &&
					((alEq(op, alSym("adr-lbl")) && alTruthy(xavAmirUserNsP(lbl, "xba_dfk_"))) ||
						(alEq(op, alSym("adr-lbl-add")) &&
							alEqual(xavI3(ins), 2) &&
							alTruthy(xavAmirUserNsP(lbl, "xstr_"))))) {
					return 64
				} else {
					return 0
				}
			}()
			at1, ex1 := xavA64SaAddAtaken(lbl, ar, cfgm, ataken, extClo)
			return xavA64SaScanFn(imap, alWrap((i + 1)), n, (m | (1 | roAdr)), nm, cfgm, at1, ex1)
		} else {
			m1 := func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("lbl"), alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("cmp-i"), alSym("cmp-r"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("ldur-x"), alSym("ldr-x"), alSym("stur-x"), alSym("str-x"), alSym("stp-off"), alSym("ldp-off"), alSym("stp-pre"), alSym("ldp-post"), alSym("ret"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("ubfm"), alSym("sbfm"), alSym("add-r"), alSym("sub-r"), alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("bic-r"), alSym("mul"), alSym("sdiv"), alSym("udiv"), alSym("cset"), alSym("csel"), alSym("tst-bm"), alSym("brk"), alSym("nop"):
					return m
				case alSym("blr"), alSym("br"):
					return (m | 2)
				case alSym("ldr-rb"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldr-rh"):
					return (m | 8)
				case alSym("ldr-rd"), alSym("ldur-d"), alSym("ldr-d"):
					return (m | 12)
				case alSym("bl"), alSym("b"):
					tgt := xavI1(ins)
					m0 := func() any {
						if (alEqual(tgt, "rt_call_clo") ||
							alEqual(tgt, "rt_b_funcall") ||
							alEqual(tgt, "rt_b_apply") ||
							alEqual(tgt, "rt_tail_guard")) {
							return (m | 2)
						} else {
							return m
						}
					}()
					m2 := func() any { if alEqual(tgt, nm) { return (m0 | 16) }; return m0 }()
					if (alEq(op, alSym("bl")) && alEqual(tgt, "rt_w1d_vec_writable")) {
						return (m2 | 32)
					} else {
						return m2
					}
				default:
					if (((m & 4) == 0) &&
						(alTruthy(xavA64FpToGprOpP(op)) ||
							alTruthy(xavA64FpStoreOpP(op)) ||
							(!(xavA64FpDestMask(ins) == 0)))) {
						return (m | 4)
					} else {
						return m
					}
				}
			}()
			return xavA64SaScanFn(imap, alWrap((i + 1)), n, m1, nm, cfgm, ataken, extClo)
		}
	}
}

// Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
// either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
// local
func xavA64SaParamStoreErr(tgt string, st []any, ctx []any, fnName string, idx int64) string {
	saRaw := alAt(st, 25)
	sa8 := (((saRaw & 1073741823) | alShr(saRaw, 30)) & 255)
	fsa := (alAt(st, 28) & 4294902015)
	tcf := alAt(st, 24)
	if ((sa8 == 0) && (fsa == 0) && (alLen(tcf) == 0)) {
		return ""
	} else {
		sv := alMapGetOr(alAt(alAt(ctx, 9), 0), tgt, nil)
		stin := func() any { if (sv == nil) { return 0 }; return (alAt(sv, 5) & 1023) }()
		if (stin == 0) {
			return ""
		} else {
			tr := func() any { if (alLen(sv) >= 8) { return alAt(sv, 7) }; return 8589934591 }()
			tsink := xavA64SaTsinkMask(tr)
			tcin := func() any { if ((!((stin & 512) == 0)) && alTruthy(xavA64TcfHitsRdP(tcf, tsink))) { return 512 }; return 0 }()
			hit := ((sa8 | (func() any { if (fsa == 0) { return 0 }; return 256 }() | tcin)) & stin)
			if (hit == 0) {
				return ""
			} else {
				return xavA64SaSinkMsg(hit, tgt, fnName, idx)
			}
		}
	}
}

// Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
// argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
// carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
func xavA64SaIndStoreErr(st []any, ctx []any, argMask int64, fnName string, idx int64, who string) string {
	saInfo := alAt(ctx, 9)
	cstin0 := alAt(saInfo, 4)
	if (cstin0 == 0) {
		return ""
	} else {
		imap := alAt(ctx, 3)
		c9 := alMapGetOr(alAt(st, 13), 9, 0)
		scOk := xavA64ScloMarkP(c9)
		ar := func() any {
			if ((!alTruthy(scOk)) && vecp(imap)) {
				return xavA64SaIndCallArity(
					imap,
					alWrap((idx - 1)),
					func() any { if (alWrap((idx - 16)) > 0) { return alWrap((idx - 16)) }; return 0 }(),
				)
			} else {
				return -1
			}
		}()
		cstin := func() any { if alTruthy(scOk) { return alWrap((-281474976711000 - c9)) }; return xavA64SaCstinFor(cstin0, alAt(saInfo, 5), ar) }()
		if (cstin == 0) {
			return ""
		} else {
			saRaw := alAt(st, 25)
			sa8 := ((((saRaw & 1073741823) | alShr(saRaw, 30)) & 255) & argMask)
			fsa := func() any { if ((alAt(st, 28) & 4294902015) == 0) { return 0 }; return 256 }()
			tcin := func() any { if alTruthy(xavA64TcfHasSaP(alAt(st, 24))) { return 512 }; return 0 }()
			hit := ((sa8 | (fsa | tcin)) & cstin)
			if (hit == 0) {
				return ""
			} else {
				return xavA64SaSinkMsg(hit, who, fnName, idx)
			}
		}
	}
}

// Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
// bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
// local
func xavA64SaStagedHitP(es XaiIntIntMap, boff int64, skip int64, j int64, narg int64, cstin int64) bool {
	if (j >= narg) {
		return nil
	} else if (alTruthy(func() any { if (j < 8) { return (!((cstin & xavBit(j)) == 0)) }; return (!((cstin & 512) == 0)) }()) &&
		alTruthy(xavA64WordBitOverlapP(
			es,
			alWrap((boff + alWrap((alWrap((skip + j)) * 8)))),
			alWrap((boff + alWrap((alWrap((alWrap((skip + j)) + 1)) * 8)))),
			18,
		))) {
		return true
	} else {
		return xavA64SaStagedHitP(es, boff, skip, alWrap((j + 1)), narg, cstin)
	}
}

// Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
// any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
// local
func xavA64SaIndDispErr(tgt string, st []any, ctx []any, creg int64, areg int64, skip int64, fnName string, idx int64) string {
	saInfo := alAt(ctx, 9)
	cstin0 := alAt(saInfo, 4)
	if (cstin0 == 0) {
		return ""
	} else {
		hasK := (alHas(alAt(st, 13), creg) && (alGet(alAt(st, 13), creg) >= 0))
		k := func() any { if alTruthy(hasK) { return alGet(alAt(st, 13), creg) }; return 8 }()
		narg := alWrap((k - skip))
		c0 := func() any {
			if alEqual(tgt, "rt_call_clo") {
				return alMapGetOr(alAt(st, 13), 0, 0)
			} else if (alHas(alAt(st, 15), areg) && alTruthy(alAt(st, 1))) {
				xo := alWrap((alGet(alAt(st, 15), areg) - alAt(st, 3)))
				if ((xo < 0) && (xo >= -1000)) {
					return alMapGetOr(alAt(st, 13), alWrap((4000 + xo)), 0)
				} else {
					return 0
				}
			} else {
				return 0
			}
		}()
		scOk := xavA64ScloMarkP(c0)
		ar := func() any { if ((!alTruthy(scOk)) && (!(alEqual(tgt, "rt_b_apply"))) && alTruthy(hasK) && (narg >= 0)) { return narg }; return -1 }()
		cstin := func() any { if alTruthy(scOk) { return alWrap((-281474976711000 - c0)) }; return xavA64SaCstinFor(cstin0, alAt(saInfo, 5), ar) }()
		if (cstin == 0) {
			return ""
		} else {
			fsa := func() any { if ((alAt(st, 28) & 4294902015) == 0) { return 0 }; return 256 }()
			tcin := func() any { if alTruthy(xavA64TcfHasSaP(alAt(st, 24))) { return 512 }; return 0 }()
			hit0 := ((fsa | tcin) & cstin)
			if (!(hit0 == 0)) {
				return xavA64SaSinkMsg(hit0, tgt, fnName, idx)
			} else if (((cstin & 767) == 0) || (!(alHas(alAt(st, 15), areg)))) {
				return ""
			} else {
				boff := alGet(alAt(st, 15), areg)
				hit := func() any {
					if ((!(alEqual(tgt, "rt_b_apply"))) && alTruthy(hasK) && (narg >= 0) && (narg <= 32)) {
						return xavA64SaStagedHitP(alAt(st, 23), boff, skip, 0, narg, cstin)
					} else {
						return alAnd(
							(narg > 0),
							func() any {
								return alAnd(
									(!((cstin & 255) == 0)),
									func() any {
										return xavA64WordBitOverlapP(
											alAt(st, 23),
											alWrap((boff + alWrap((skip * 8)))),
											alWrap((boff + alWrap((func() any { if (k < 8) { return k }; return 8 }() * 8)))),
											18,
										)
									},
								)
							},
						)
					}
				}()
				if (!alTruthy(hit)) {
					return ""
				} else {
					return alCat(fnName, "@", alStr(idx), ": forbidden static code/data label address in staged arguments to ", tgt, " (stores through parameter)")
				}
			}
		}
	}
}

// Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
func xavA64SaFindMovz(imap []any, j int64, lim int64, r int64) int64 {
	if (j < lim) {
		return -1
	} else {
		ins := alAt(imap, j)
		if (alEq(alHead(ins), alSym("movz")) && alEqual(xavI1(ins), r) && alEqual(xavI3(ins), 0)) {
			return xavI2(ins)
		} else if (!((xavA64GprWriteMask(ins) & xavBit(r)) == 0)) {
			return -1
		} else {
			return xavA64SaFindMovz(imap, alWrap((j - 1)), lim, r)
		}
	}
}

// Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
// local
func xavA64SaStagedLoop(spSa any, spUnk int64, boff int64, skip int64, j int64, narg int64, m10 int64, acc int64) int64 {
	if (j >= narg) {
		return acc
	} else {
		hit := func() any { if (j < 8) { return (!((m10 & xavBit(j)) == 0)) }; return (!((m10 & 512) == 0)) }()
		return xavA64SaStagedLoop(
			spSa,
			spUnk,
			boff,
			skip,
			alWrap((j + 1)),
			narg,
			m10,
			func() any { if alTruthy(hit) { return (acc | xavA64SaStkRead(spSa, spUnk, alWrap((boff + alWrap((alWrap((skip + j)) * 8)))), 8)) }; return acc }(),
		)
	}
}

// Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
// falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
// local
func xavA64SaStagedProv(tgt any, imap []any, s int64, i int64, m10 int64, spSa any, spUnk int64, spOff any) int64 {
	if ((m10 & 767) == 0) {
		return 0
	} else {
		isCc := alEqual(tgt, "rt_call_clo")
		isFc := alEqual(tgt, "rt_b_funcall")
		creg := func() any { if alTruthy(isCc) { return 1 }; return 0 }()
		areg := func() any { if alTruthy(isCc) { return 2 }; return 1 }()
		skip := func() any { if alTruthy(isCc) { return 0 }; return 1 }()
		lim := func() any { if (alWrap((i - 8)) > s) { return alWrap((i - 8)) }; return s }()
		k := func() any { if (alTruthy(isCc) || alTruthy(isFc)) { return xavA64SaFindMovz(imap, alWrap((i - 1)), lim, creg) }; return -1 }()
		if ((alTruthy(isCc) || alTruthy(isFc)) &&
			(k >= skip) &&
			(k <= 32) &&
			(!(spOff == nil)) &&
			alHas(spOff, areg)) {
			return xavA64SaStagedLoop(spSa, spUnk, alGet(spOff, areg), skip, 0, alWrap((k - skip)), m10, 0)
		} else if ((m10 & 255) == 0) {
			return 0
		} else {
			return xavA64SaStkAll(spSa, spUnk)
		}
	}
}

// Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
// parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
// local
func xavA64SaStepStore(ins []any, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, fp0 int64, fp1 int64, fph int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spRel int64, spOff any) (any, int64, any, int64) {
	op := alHead(ins)
	dbase := xavA64DynStoreBase(ins)
	if (dbase >= 0) {
		didx := xavA64DynIndex(ins)
		stB := func() any {
			if ((dbase == 31) ||
				(dbase == 29) ||
				(dbase == 28) ||
				(!(((spm | tcm) & xavA64RegBit(dbase, nil)) == 0))) {
				return 0
			} else {
				return xavA64PGet(dbase, p0, p1, p2, p3, p4, p5)
			}
		}()
		stI := func() any { if ((didx >= 0) && (didx < 30)) { return xavA64PGet(didx, p0, p1, p2, p3, p4, p5) }; return 0 }()
		stM := (stB | stI)
		dp := func() any { if alTruthy(xavA64FpStoreOpP(op)) { return xavA64FpGet(xavI1(ins), fp0, fp1, fph) }; return xavA64PGet(xavI1(ins), p0, p1, p2, p3, p4, p5) }()
		isSp := ((dbase == 31) || (dbase == 29) || (!((spm & xavA64RegBit(dbase, nil)) == 0)))
		isTc := ((dbase == 28) || (!((tcm & xavA64RegBit(dbase, nil)) == 0)))
		return spSa, func() any { if alTruthy(isSp) { return (spUnk | dp) }; return spUnk }(), func() any { if alTruthy(isTc) { return xavA64SaTcOrUnk(tc, dp) }; return tc }(), (stM & 3071)
	} else {
		isSt, base, lo, _ := xavA64StoreSpan(ins)
		if (!alTruthy(isSt)) {
			return spSa, spUnk, tc, 0
		} else {
			isFp := xavA64FpStoreOpP(op)
			v1 := func() any { if alTruthy(isFp) { return xavA64FpGet(xavI1(ins), fp0, fp1, fph) }; return xavA64PGet(xavI1(ins), p0, p1, p2, p3, p4, p5) }()
			isPr := (alEq(op, alSym("stp-off")) ||
				alEq(op, alSym("stp-pre")) ||
				alEq(op, alSym("stp-d-off")) ||
				alEq(op, alSym("stp-q-off")))
			v2 := func() any { if alTruthy(isPr) { return func() any { if alTruthy(isFp) { return xavA64FpGet(xavI2(ins), fp0, fp1, fph) }; return xavA64PGet(xavI2(ins), p0, p1, p2, p3, p4, p5) }() }; return 0 }()
			vall := (v1 | v2)
			isSpExact := ((base == 31) && (spRel <= 0))
			isX29 := alOr(
				(base == 29),
				func() any {
					return alOr(isSpExact, func() any { return ((!(spOff == nil)) && alHas(spOff, base)) })
				},
			)
			xlo := func() any {
				if (base == 29) {
					return lo
				} else if alTruthy(isSpExact) {
					return alWrap((spRel + lo))
				} else if alTruthy(isX29) {
					return alWrap((alGet(spOff, base) + lo))
				} else {
					return lo
				}
			}()
			if (alTruthy(isX29) &&
				(alEq(op, alSym("str-x")) ||
					alEq(op, alSym("stur-x")) ||
					alEq(op, alSym("str-d")) ||
					alEq(op, alSym("stur-d")))) {
				return xavA64SaStkPut(spSa, xlo, v1), spUnk, tc, 0
			} else if (alTruthy(isX29) &&
				(alEq(op, alSym("stp-off")) || alEq(op, alSym("stp-pre")) || alEq(op, alSym("stp-d-off")))) {
				return xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), alWrap((xlo + 8)), v2), spUnk, tc, 0
			} else if (alTruthy(isX29) && (alEq(op, alSym("str-q")) || alEq(op, alSym("stur-q")))) {
				return xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), alWrap((xlo + 8)), v1), spUnk, tc, 0
			} else if (alTruthy(isX29) && alEq(op, alSym("stp-q-off"))) {
				s1 := xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), alWrap((xlo + 8)), v1)
				s2 := xavA64SaStkPut(xavA64SaStkPut(s1, alWrap((xlo + 16)), v2), alWrap((xlo + 24)), v2)
				return s2, spUnk, tc, 0
			} else if ((base == 31) ||
				alTruthy(isX29) ||
				((base >= 0) && (base < 31) && (!((spm & xavBit(base)) == 0)))) {
				return spSa, (spUnk | vall), tc, 0
			} else if ((base == 28) &&
				(lo >= 512) &&
				(lo < 8704) &&
				(alEq(op, alSym("str-x")) ||
					alEq(op, alSym("stur-x")) ||
					alEq(op, alSym("str-d")) ||
					alEq(op, alSym("stur-d")))) {
				return spSa, spUnk, xavA64SaTcPut(tc, lo, v1), 0
			} else if ((base == 28) &&
				(lo >= 512) &&
				(lo < 8696) &&
				(alEq(op, alSym("stp-off")) || alEq(op, alSym("stp-d-off")))) {
				return spSa, spUnk, xavA64SaTcPut(xavA64SaTcPut(tc, lo, v1), alWrap((lo + 8)), v2), 0
			} else if ((base == 28) || ((base >= 0) && (base < 31) && (!((tcm & xavBit(base)) == 0)))) {
				return spSa, spUnk, xavA64SaTcOrUnk(tc, vall), 0
			} else {
				return spSa, spUnk, tc, (xavA64PGet(base, p0, p1, p2, p3, p4, p5) & 3071)
			}
		}
	}
}

// Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
// instruction `ins`, returning `(values next-st-vec stin tcrd)`.
// local
func xavA64SaStepGeneric(ins []any, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, fp0 int64, fp1 int64, fph int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spRel int64, spOff any, tcProbe int64, xstrB bool) ([]any, int64, int64) {
	op := alHead(ins)
	w30 := (xavA64GprWriteMask(ins) & 1073741823)
	dm := xavA64FpDestMask(ins)
	vrm := xavA64GprValReadMask(ins)
	spm1 := func() any {
		if (w30 == 0) {
			return spm
		} else {
			s0 := ((spm & (w30 ^ 2147483647)) | 536870912)
			s1 := func() any { if (!((vrm & (spm & 2147483647)) == 0)) { return (s0 | w30) }; return s0 }()
			z0 := func() any { if (((w30 & 1) == 0) && (!((spm & 2147483648) == 0))) { return 1 }; return 0 }()
			wr0 := (alShr(spm, 32) & 31)
			wr := func() any { if ((wr0 >= 31) || (!((w30 & (1 | xavBit(wr0))) == 0))) { return 31 }; return wr0 }()
			z11 := func() any { if (((w30 & 2048) == 0) && (!((spm & 137438953472) == 0))) { return 1 }; return 0 }()
			okw0 := (alShr(spm, 38) & 31)
			okw := func() any { if ((okw0 >= 31) || (!((w30 & xavBit(okw0)) == 0))) { return 31 }; return okw0 }()
			return (xavA64SpmPack(s1, z0, wr, z11, okw) | (func() any { if ((w30 & 1) == 0) { return (spm & 8796093022208) }; return 0 }() | func() any { if ((w30 & 2) == 0) { return (spm & 17592186044416) }; return 0 }()))
		}
	}()
	tcm1 := func() any {
		if (w30 == 0) {
			return tcm
		} else {
			tlo0 := (((tcm & 1073741823) & (w30 ^ 1073741823)) | 268435456)
			tlo := func() any { if (!(((vrm & 1073741823) & (tcm & 1073741823)) == 0)) { return (tlo0 | w30) }; return tlo0 }()
			nhi := (alShr(tcm, 30) & ((w30 & 536870911) ^ 536870911))
			return (tlo | alWrap(alShl(nhi, 30)))
		}
	}()
	sr1 := func() any { if (alEq(op, alSym("stp-pre")) && alEqual(xavI3(ins), 31)) { return func() any { if (spRel <= 0) { return alWrap((spRel + alWrap((8 * xavI4(ins))))) }; return 1 }() }; return spRel }()
	so1 := func() any { if (spOff == nil) { return nil }; return xavA64SpoffDelMask(spOff, w30) }()
	w := xavA64LoadWidth(op)
	gv, tr1 := func() any {
	if (w30 == 0) {
		return alValues(0, 0)
	} else if alTruthy(xavA64FpToGprOpP(op)) {
		return alValues(xavA64FpReadMask(xavA64FpSrcMask(ins), fp0, fp1, fph, 0), 0)
	} else if (w > 0) {
		di := xavA64DynIndex(ins)
		b := func() any { if (alEq(op, alSym("ldp-off")) || alEq(op, alSym("ldp-post"))) { return xavI3(ins) }; return xavI2(ins) }()
		if (di >= 0) {
			tcP := ((b == 28) || (!((tcm & xavA64RegBit(b, nil)) == 0)) || (!((tcm & xavA64RegBit(di, nil)) == 0)))
			return alValues((func() any { if ((b == 31) || (!((spm & xavA64RegBit(b, nil)) == 0)) || (!((spm & xavA64RegBit(di, nil)) == 0))) { return xavA64SaStkAll(spSa, spUnk) }; return 0 }() | (func() any { if alTruthy(tcP) { return (512 | xavA64SaTcOut(tc)) }; return 0 }() | (func() any { if alTruthy(xstrB) { return 0 }; return xavA64PGet(b, p0, p1, p2, p3, p4, p5) }() | xavA64PGet(di, p0, p1, p2, p3, p4, p5)))), func() any { if alTruthy(tcP) { return 4294967296 }; return 0 }())
		} else {
			return xavA64SaLoadw(
				b,
				xavA64LoadOff(ins),
				w,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				spm,
				tcm,
				tc,
				spSa,
				spUnk,
				spRel,
				spOff,
				tcProbe,
			)
		}
	} else {
		return alValues(xavA64PReadMask((vrm & 1073741823), p0, p1, p2, p3, p4, p5, 0), 0)
	}
}()
	sp1, su1, tc1, st1 := func() any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("add-r"), alSym("sub-r"), alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("csel"), alSym("movk"), alSym("mul"), alSym("sdiv"), alSym("udiv"), alSym("madd"), alSym("msub"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("orr-r-lsl"), alSym("add-ext"), alSym("sub-ext"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldr-rx"), alSym("ldr-rb"), alSym("ldr-rd"), alSym("ldur-d"), alSym("ldr-d"), alSym("fcmp-d"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fmov-dd"), alSym("fmov-di"), alSym("v-movi0"), alSym("fmov-dx"), alSym("fmov-xd"), alSym("scvtf-dx"), alSym("fcvtzs-xd"), alSym("v-dup-gpr"):
		return alValues(spSa, spUnk, tc, 0)
	default:
		return xavA64SaStepStore(
			ins,
			p0,
			p1,
			p2,
			p3,
			p4,
			p5,
			fp0,
			fp1,
			fph,
			spm,
			tcm,
			tc,
			spSa,
			spUnk,
			spRel,
			spOff,
		)
	}
}()
	q0, q1, q2, q3, q4, q5 := xavA64PSetMask(w30, gv, p0, p1, p2, p3, p4, p5)
	if (dm == 0) {
		return []any{q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc1, sp1, su1, sr1, so1}, st1, tr1
	} else if (alEq(op, alSym("ldp-d-off")) &&
		(alEqual(xavI3(ins), 29) ||
			(alEqual(xavI3(ins), 31) && (spRel <= 0)) ||
			((!(spOff == nil)) && alHas(spOff, xavI3(ins))))) {
		b := xavI3(ins)
		bo := func() any {
			if alEqual(b, 29) {
				return 0
			} else if alEqual(b, 31) {
				return spRel
			} else {
				return alGet(spOff, b)
			}
		}()
		lo := alWrap((bo + alWrap((8 * xavI4(ins)))))
		v1 := xavA64SaStkRead(spSa, spUnk, lo, 8)
		v2 := xavA64SaStkRead(spSa, spUnk, alWrap((lo + 8)), 8)
		a0, a1, ah := xavA64FpSet(xavI1(ins), v1, fp0, fp1, fph)
		n0, n1, nh := xavA64FpSet(xavI2(ins), v2, a0, a1, ah)
		return []any{q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1}, st1, tr1
	} else {
		fv, tr2 := func() any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fmov-dx"), alSym("fmov-sx"), alSym("scvtf-dx"):
		return alValues(xavA64PGet(xavI2(ins), p0, p1, p2, p3, p4, p5), 0)
	case alSym("v-dup-gpr"):
		return alValues(xavA64PGet(xavI3(ins), p0, p1, p2, p3, p4, p5), 0)
	case alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("ldp-d-off"), alSym("ldp-q-off"):
		b := nth(
			func() any { if (alEq(op, alSym("ldp-d-off")) || alEq(op, alSym("ldp-q-off"))) { return 3 }; return 2 }(),
			ins,
		)
		di := xavA64DynIndex(ins)
		roF64 := xavA64RoSaLoadOkP(ins, spOff)
		if (alTruthy(roF64) && (di < 0)) {
			return alValues(0, 0)
		} else if (di >= 0) {
			tcP := ((b == 28) || (!((tcm & xavA64RegBit(b, nil)) == 0)) || (!((tcm & xavA64RegBit(di, nil)) == 0)))
			return alValues((func() any { if ((b == 31) || (!((spm & xavA64RegBit(b, nil)) == 0)) || (!((spm & xavA64RegBit(di, nil)) == 0))) { return xavA64SaStkAll(spSa, spUnk) }; return 0 }() | (func() any { if alTruthy(tcP) { return (512 | xavA64SaTcOut(tc)) }; return 0 }() | (func() any { if alTruthy(roF64) { return 0 }; return xavA64PGet(b, p0, p1, p2, p3, p4, p5) }() | xavA64PGet(di, p0, p1, p2, p3, p4, p5)))), func() any { if alTruthy(tcP) { return 4294967296 }; return 0 }())
		} else {
			return xavA64SaLoadw(
				b,
				xavA64LoadOff(ins),
				w,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				spm,
				tcm,
				tc,
				spSa,
				spUnk,
				spRel,
				spOff,
				tcProbe,
			)
		}
	default:
		return alValues(xavA64FpReadMask(xavA64FpSrcMask(ins), fp0, fp1, fph, 0), 0)
	}
}()
		n0, n1, nh := xavA64FpSetMask(dm, fv, fp0, fp1, fph)
		return []any{q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1}, st1, (tr1 | tr2)
	}
}

// Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
// unwritten TC slot read bit into `tcrd`.
// local
func xavA64SaLoadw(b int64, off int64, w int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spRel int64, spOff any, tcProbe int64) (int64, int64) {
	if (b == 29) {
		return xavA64SaStkRead(spSa, spUnk, off, w), 0
	} else if ((b == 31) && (spRel <= 0)) {
		return xavA64SaStkRead(spSa, spUnk, alWrap((spRel + off)), w), 0
	} else if ((!(spOff == nil)) && alHas(spOff, b)) {
		return xavA64SaStkRead(spSa, spUnk, alWrap((alGet(spOff, b) + off)), w), 0
	} else if ((b == 31) || ((b >= 0) && (b < 31) && (!((spm & xavBit(b)) == 0)))) {
		return xavA64SaStkAll(spSa, spUnk), 0
	} else if (b == 28) {
		return xavA64SaTcReadInfo(tc, off, w, tcProbe)
	} else if ((b >= 0) && (b < 31) && (!((tcm & xavBit(b)) == 0))) {
		return (512 | xavA64SaTcOut(tc)), 4294967296
	} else {
		return xavA64PGet(b, p0, p1, p2, p3, p4, p5), 0
	}
}

// Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
// local
func xavA64SaStepSpAlu(op AlSym, ins []any, d int64, sr int64, spRel int64, spOff any, fnFl int64) (int64, any) {
	if ((d == 29) && alEq(op, alSym("mov-rr")) && alEqual(sr, 31)) {
		return 0, spOff
	} else if ((d == 31) && alEq(op, alSym("mov-rr")) && alEqual(sr, 29)) {
		return 0, spOff
	} else if ((d == 31) &&
		(alEq(op, alSym("add-i")) ||
			alEq(op, alSym("sub-i")) ||
			alEq(op, alSym("add-i12")) ||
			alEq(op, alSym("sub-i12"))) &&
		alEqual(sr, 31) &&
		(spRel <= 0)) {
		return alWrap((spRel + func() any {
			if alEq(op, alSym("add-i")) {
				return xavI3(ins)
			} else if alEq(op, alSym("sub-i")) {
				return alWrap((0 - xavI3(ins)))
			} else if alEq(op, alSym("add-i12")) {
				return alWrap((4096 * xavI3(ins)))
			} else {
				return alWrap((-4096 * xavI3(ins)))
			}
		}())), spOff
	} else if (d == 31) {
		return 1, spOff
	} else if ((alEq(op, alSym("mov-rr")) ||
			alEq(op, alSym("add-i")) ||
			alEq(op, alSym("sub-i")) ||
			alEq(op, alSym("add-i12")) ||
			alEq(op, alSym("sub-i12"))) &&
		(alEqual(sr, 29) ||
			(alEqual(sr, 31) && (spRel <= 0)) ||
			((!(spOff == nil)) && alHas(spOff, sr)))) {
		bo := func() any {
			if alEqual(sr, 29) {
				return 0
			} else if alEqual(sr, 31) {
				return spRel
			} else {
				return alGet(spOff, sr)
			}
		}()
		dl := func() any {
			if alEq(op, alSym("mov-rr")) {
				return 0
			} else if alEq(op, alSym("add-i")) {
				return xavI3(ins)
			} else if alEq(op, alSym("sub-i")) {
				return alWrap((0 - xavI3(ins)))
			} else if alEq(op, alSym("add-i12")) {
				return alWrap((4096 * xavI3(ins)))
			} else {
				return alWrap((-4096 * xavI3(ins)))
			}
		}()
		s0 := func() any { if (spOff == nil) { return nil }; return xavA64SpoffDel(spOff, d) }()
		return spRel, alPut(func() any { if (s0 == nil) { return map[any]any{} }; return s0 }(), d, alWrap((bo + dl)))
	} else if (alEq(op, alSym("sub-i")) &&
		(d == 0) &&
		alEqual(xavI3(ins), 5) &&
		alTruthy(fixnump(sr)) &&
		(sr >= 0) &&
		(sr < 19) &&
		(!(spOff == nil)) &&
		alHas(spOff, alWrap((100 + sr)))) {
		v := alGet(spOff, alWrap((100 + sr)))
		s0 := xavA64SpoffDel(spOff, 0)
		return spRel, alPut(func() any { if (s0 == nil) { return map[any]any{} }; return s0 }(), 201, v)
	} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("add-i12"))) &&
		alTruthy(fixnump(d)) &&
		(d >= 0) &&
		(d < 30) &&
		alTruthy(fixnump(sr)) &&
		(!(spOff == nil)) &&
		(!(xavA64XstrStepAdd(op, ins, alMapGetOr(spOff, alWrap((300 + sr)), 0)) == 0))) {
		nm := xavA64XstrStepAdd(op, ins, alMapGetOr(spOff, alWrap((300 + sr)), 0))
		s0 := xavA64SpoffDel(spOff, d)
		return spRel, alPut(func() any { if (s0 == nil) { return map[any]any{} }; return s0 }(), alWrap((300 + d)), nm)
	} else if (alEq(op, alSym("mov-rr")) &&
		alTruthy(fixnump(d)) &&
		(d >= 0) &&
		(d < 30) &&
		alTruthy(fixnump(sr)) &&
		(!(spOff == nil)) &&
		alHas(spOff, alWrap((300 + sr)))) {
		s0 := xavA64SpoffDel(spOff, d)
		return spRel, alPut(func() any { if (s0 == nil) { return map[any]any{} }; return s0 }(), alWrap((300 + d)), alGet(spOff, alWrap((300 + sr))))
	} else if ((!((fnFl & 2) == 0)) &&
		alEq(op, alSym("mov-rr")) &&
		(d >= 19) &&
		(d <= 25) &&
		alTruthy(fixnump(sr)) &&
		(sr >= 0) &&
		(sr < 19)) {
		s0 := xavA64SpoffDel(spOff, d)
		return spRel, alPut(func() any { if (s0 == nil) { return map[any]any{} }; return s0 }(), alWrap((100 + sr)), d)
	} else if (spOff == nil) {
		return spRel, nil
	} else {
		return spRel, xavA64SpoffDel(spOff, d)
	}
}

// Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
// proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
// paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
// local
func xavA64SpmPack(spm31 int64, z0 int64, wr int64, z11 int64, okw int64) int64 {
	return ((spm31 & 2147483647) | (func() any { if (z0 == 0) { return 0 }; return 2147483648 }() | (alWrap(alShl((wr & 31), 32)) | (func() any { if (z11 == 0) { return 0 }; return 137438953472 }() | alWrap(alShl((okw & 31), 38))))))
}

// Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
// with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
// `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
// local
func xavA64SpmMetaStep(op AlSym, ins []any, imap []any, s int64, i int64, spm int64, d int64) int64 {
	z0 := func() any { if ((spm & 2147483648) == 0) { return 0 }; return 1 }()
	wr := (alShr(spm, 32) & 31)
	z11 := func() any { if ((spm & 137438953472) == 0) { return 0 }; return 1 }()
	okw := (alShr(spm, 38) & 31)
	okw1 := func() any { if (d == okw) { return 31 }; return okw }()
	nt5 := (spm & 8796093022208)
	nt51 := (spm & 17592186044416)
	if (d == 0) {
		nt5b := func() any {
			if (alEq(op, alSym("movz")) &&
				alEqual(xavI3(ins), 0) &&
				alTruthy(fixnump(xavI2(ins))) &&
				(!((xavI2(ins) & 7) == 5)) &&
				(!((xavI2(ins) & 7) == 1))) {
				return 8796093022208
			} else {
				return 0
			}
		}()
		return ((nt5b | nt51) | func() any {
			if (alEq(op, alSym("movz")) && alEqual(xavI2(ins), 0) && alEqual(xavI3(ins), 0)) {
				return xavA64SpmPack(spm, 1, 31, z11, okw1)
			} else if (alEq(op, alSym("movz")) && alEqual(xavI2(ins), 1) && alEqual(xavI3(ins), 0)) {
				return xavA64SpmPack(spm, 0, okw1, z11, okw1)
			} else if (alEq(op, alSym("mov-rr")) && alEqual(xavI2(ins), 11) && (z11 == 1)) {
				return xavA64SpmPack(spm, 1, 31, z11, okw1)
			} else if (alEq(op, alSym("mov-rr")) &&
				alTruthy(fixnump(xavI2(ins))) &&
				(xavI2(ins) >= 0) &&
				(xavI2(ins) < 30) &&
				(xavA64SaFindK48(
					imap,
					alWrap((i - 1)),
					func() any { if (alWrap((i - 20)) > 0) { return alWrap((i - 20)) }; return 0 }(),
					xavI2(ins),
				) == 0)) {
				return xavA64SpmPack(spm, 1, 31, z11, okw1)
			} else if (alEq(op, alSym("cset")) &&
				alEqual(xavI2(ins), "ne") &&
				(wr < 31) &&
				(i > s) &&
				alTruthy(func() any {
					pv := alAt(imap, alWrap((i - 1)))
					return (alEq(alHead(pv), alSym("cmp-i")) && alEqual(xavI1(pv), 0) && alEqual(xavI2(pv), 0))
				}())) {
				return xavA64SpmPack(spm, 0, wr, z11, okw1)
			} else if (alEq(op, alSym("and-r")) && (wr < 31) && (alEqual(xavI2(ins), 0) || alEqual(xavI3(ins), 0))) {
				return xavA64SpmPack(spm, 0, wr, z11, okw1)
			} else {
				return xavA64SpmPack(spm, 0, 31, z11, okw1)
			}
		}())
	} else if (d == 1) {
		return (spm & 17592186044415)
	} else if (d == 11) {
		return ((nt5 | nt51) | xavA64SpmPack(
			spm,
			z0,
			func() any { if (d == wr) { return 31 }; return wr }(),
			func() any { if (alEq(op, alSym("movz")) && alEqual(xavI2(ins), 0) && alEqual(xavI3(ins), 0)) { return 1 }; return 0 }(),
			okw1,
		))
	} else if ((d == wr) || (d == okw)) {
		return ((nt5 | nt51) | xavA64SpmPack(spm, z0, func() any { if (d == wr) { return 31 }; return wr }(), z11, okw1))
	} else {
		return spm
	}
}

// Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
// returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
// spilled `x29` frame slot.
// local
func xavA64SaBlWrInfo(tgt any, imap []any, s int64, i int64, spOff any) (int64, int64) {
	if (alEqual(tgt, "rt_w1d_vec_writable") && (i > s)) {
		pv := alAt(imap, alWrap((i - 1)))
		if (alEq(alHead(pv), alSym("sub-i")) &&
			alEqual(xavI1(pv), 0) &&
			alEqual(xavI3(pv), 5) &&
			alTruthy(fixnump(xavI2(pv)))) {
			r := xavI2(pv)
			if ((r >= 19) && (r <= 25)) {
				return r, 0
			} else if ((!(spOff == nil)) && alHas(spOff, 201)) {
				v := alGet(spOff, 201)
				if (v < 0) {
					return 31, v
				} else {
					return v, 0
				}
			} else if ((r >= 0) && (r < 19) && (!(spOff == nil)) && alHas(spOff, alWrap((100 + r)))) {
				v := alGet(spOff, alWrap((100 + r)))
				if (v < 0) {
					return 31, v
				} else {
					return v, 0
				}
			} else {
				return 31, 0
			}
		} else {
			return 31, 0
		}
	} else {
		return 31, 0
	}
}

// Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
// else `31` (none).
func xavA64SaBlWrReg(tgt any, imap []any, s int64, i int64) int64 {
	wr, _ := xavA64SaBlWrInfo(tgt, imap, s, i, nil)
	return wr
}

// Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
// local
func xavA64SaStepCall(fctx []any, op AlSym, ins []any, s int64, i int64, p0 int64, p1 int64, fp0 int64, fp1 int64, fph int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spOff any, acc []any) ([]any, []any) {
	imap := alAt(fctx, 0)
	isBl := alEq(op, alSym("bl"))
	tgt := func() any { if alTruthy(isBl) { return xavI1(ins) }; return nil }()
	_, sv, rtPm := func() any {
	if alTruthy(isBl) {
		return xavA64SaResolveTgt(tgt, alAt(fctx, 2), alAt(fctx, 3), alAt(fctx, 5), alAt(fctx, 7), imap, i)
	} else {
		ar := xavA64SaIndCallArity(
			imap,
			alWrap((i - 1)),
			func() any { if (alWrap((i - 16)) > s) { return alWrap((i - 16)) }; return s }(),
		)
		cs := xavA64SaCstinFor(alAt(fctx, 5), alAt(fctx, 7), ar)
		return alValues(nil, []any{
			alAt(fctx, 3),
			0,
			0,
			0,
			0,
			cs,
			-281474976710657,
			func() any { if ((cs & 512) == 0) { return 0 }; return 8589934591 }(),
		}, 0)
	}
}()
	stP := alAnd(
		isBl,
		func() any {
			return (alEqual(tgt, "rt_call_clo") || alEqual(tgt, "rt_b_funcall") || alEqual(tgt, "rt_b_apply"))
		},
	)
	np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr := xavA64SaCallEffect(
	sv,
	rtPm,
	p0,
	p1,
	fp0,
	fp1,
	fph,
	tc,
	stP,
	func() any {
		if alTruthy(stP) {
			return xavA64SaStagedProv(
				tgt,
				imap,
				s,
				i,
				func() any { if (sv == nil) { return 0 }; return (alAt(sv, 5) & 1023) }(),
				spSa,
				spUnk,
				spOff,
			)
		} else {
			return 0
		}
	}(),
	alAt(fctx, 6),
)
	np0 := func() any {
		if (alTruthy(isBl) &&
			(alEqual(tgt, "rt_b_at") || alEqual(tgt, "rt_b_vec_ref")) &&
			((p0 & 1023) == 0) &&
			((!((spm & 8796093022208) == 0)) || alTruthy(xavA64TcmNt5P(tcm, 0)))) {
			return 0
		} else {
			return np0a
		}
	}()
	wr, wsl := func() any { if alTruthy(isBl) { return xavA64SaBlWrInfo(tgt, imap, s, i, spOff) }; return alValues(31, 0) }()
	acc0 := func() any { if (nstin == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | nstin)) }()
	acc1 := func() any { if (ptcr == 0) { return acc0 }; return alPut(acc0, 7, (alAt(acc0, 7) | ptcr)) }()
	nt5 := func() any {
		if (vecp(sv) &&
			((alAt(sv, 0) & 2199023255552) == 0) &&
			alTruthy(xavA64SaInNt5P((alAt(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm))) {
			return 8796093022208
		} else {
			return 0
		}
	}()
	nt51 := func() any {
		if (vecp(sv) &&
			((alAt(sv, 0) & 4398046511104) == 0) &&
			alTruthy(xavA64SaInNt5P((alShr(alAt(sv, 1), 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm))) {
			return 17592186044416
		} else {
			return 0
		}
	}()
	spm1 := (xavA64SpmPack(((spm & 1073217536) | 536870912), 0, wr, 0, (alShr(spm, 38) & 31)) | (nt5 | nt51))
	nhi := ((alShr(tcm, 30) & 536346624) | (func() any { if ((!(nt5 == 0)) || ((np0 & 2047) == 0)) { return 1 }; return 0 }() | func() any { if ((!(nt51 == 0)) || ((alShr(np0, 12) & 2047) == 0)) { return 2 }; return 0 }()))
	tcm1 := ((((tcm & 1073741823) & 1073217536) | 268435456) | alWrap(alShl(nhi, 30)))
	so0 := func() any { if (spOff == nil) { return nil }; return xavA64SpoffDelMask(spOff, 524287) }()
	so1 := func() any { if (wsl < 0) { return alPut(func() any { if (so0 == nil) { return map[any]any{} }; return so0 }(), 200, wsl) }; return so0 }()
	return []any{np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1}, acc1
}

// Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
// direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
// local
func xavA64SaStepBranch(fctx []any, op AlSym, ins []any, s int64, i int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, fp0 int64, fp1 int64, fph int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spRel int64, spOff any, x0k int64, acc []any) ([]any, []any, bool) {
	imap := alAt(fctx, 0)
	stOut := []any{p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k}
	if alEq(op, alSym("br")) {
		if (alTruthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
			(xavA64CatchUnwindLen(imap, s, alWrap((i + 1))) > 0)) {
			return stOut, acc, true
		} else {
			ar := xavA64SaIndCallArity(
				imap,
				alWrap((i - 1)),
				func() any { if (alWrap((i - 16)) > s) { return alWrap((i - 16)) }; return s }(),
			)
			cs := xavA64SaCstinFor(alAt(fctx, 5), alAt(fctx, 7), ar)
			np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr := xavA64SaCallEffect(
	[]any{
		alAt(fctx, 3),
		0,
		0,
		0,
		0,
		cs,
		-281474976710657,
		func() any { if ((cs & 512) == 0) { return 0 }; return 8589934591 }(),
	},
	0,
	p0,
	p1,
	fp0,
	fp1,
	fph,
	tc,
	nil,
	0,
	alAt(fctx, 6),
)
			acc0 := func() any { if (nstin == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | nstin)) }()
			acc0b := func() any { if (ptcr == 0) { return acc0 }; return alPut(acc0, 7, (alAt(acc0, 7) | ptcr)) }()
			nt5 := (((alAt(fctx, 3) & 2199023255552) == 0) && ((np0 & 1023) == 0))
			nt51 := (((alAt(fctx, 3) & 4398046511104) == 0) && ((alShr(np0, 12) & 1023) == 0))
			acc1 := xavA64SaAccRet(
				np0,
				np1,
				nfp0,
				nfp1,
				nfph,
				ntc,
				-281474976710657,
				nt5,
				nt51,
				alAt(fctx, 4),
				acc0b,
			)
			return stOut, acc1, true
		}
	} else {
		tgt := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"):
				return xavI1(ins)
			case alSym("tbz"), alSym("tbnz"):
				return xavI3(ins)
			default:
				return xavI2(ins)
			}
		}()
		if (stringp(tgt) && (!(alHas(alAt(fctx, 1), xavLblKey(tgt)))) && (!alTruthy(xavA64TrapLblP(tgt)))) {
			_, sv, rtPm := xavA64SaResolveTgt(tgt, alAt(fctx, 2), alAt(fctx, 3), alAt(fctx, 5), alAt(fctx, 7), imap, i)
			stP := (alEqual(tgt, "rt_call_clo") || alEqual(tgt, "rt_b_funcall") || alEqual(tgt, "rt_b_apply"))
			np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr := xavA64SaCallEffect(
	sv,
	rtPm,
	p0,
	p1,
	fp0,
	fp1,
	fph,
	tc,
	stP,
	func() any {
		if alTruthy(stP) {
			return xavA64SaStagedProv(
				tgt,
				imap,
				s,
				i,
				func() any { if (sv == nil) { return 0 }; return (alAt(sv, 5) & 1023) }(),
				spSa,
				spUnk,
				spOff,
			)
		} else {
			return 0
		}
	}(),
	alAt(fctx, 6),
)
			acc0 := func() any { if (nstin == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | nstin)) }()
			acc0b := func() any { if (ptcr == 0) { return acc0 }; return alPut(acc0, 7, (alAt(acc0, 7) | ptcr)) }()
			tk := func() any { if (vecp(sv) && (alLen(sv) >= 7)) { return alAt(sv, 6) }; return -281474976710657 }()
			nt5 := alAnd(
				vecp(sv),
				func() any {
					return alAnd(
						((alAt(sv, 0) & 2199023255552) == 0),
						func() any {
							return xavA64SaInNt5P((alAt(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
						},
					)
				},
			)
			nt51 := alAnd(
				vecp(sv),
				func() any {
					return alAnd(
						((alAt(sv, 0) & 4398046511104) == 0),
						func() any {
							return xavA64SaInNt5P((alShr(alAt(sv, 1), 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
						},
					)
				},
			)
			acc1 := xavA64SaAccRet(np0, np1, nfp0, nfp1, nfph, ntc, tk, nt5, nt51, alAt(fctx, 4), acc0b)
			return stOut, acc1, alEq(op, alSym("b"))
		} else {
			return stOut, acc, alAnd(
				alEq(op, alSym("b")),
				func() any {
					return alAnd(stringp(tgt), func() any { return xavA64TrapLblP(tgt) })
				},
			)
		}
	}
}

// Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
// local
func xavA64SaStepAdr(op AlSym, ins []any, imap []any, s int64, i int64, spm int64, spOff any, tcm int64, xlens XaiStrIntMap, fnFl int64) (int64, any, int64) {
	d := xavI1(ins)
	spm0 := func() any { if ((!((fnFl & 2) == 0)) || alEqual(d, 0) || alEqual(d, 1) || alEqual(d, 11)) { return xavA64SpmMetaStep(op, ins, imap, s, i, spm, d) }; return spm }()
	ntOk := (alEq(op, alSym("adr-lbl")) || ((!((xavI3(ins) & 7) == 5)) && (!((xavI3(ins) & 7) == 1))))
	spm1 := func() any {
		if alEqual(d, 0) {
			if alTruthy(ntOk) {
				return (spm0 | 8796093022208)
			} else {
				return (spm0 & 26388279066623)
			}
		} else if alEqual(d, 1) {
			if alTruthy(ntOk) {
				return (spm0 | 17592186044416)
			} else {
				return (spm0 & 17592186044415)
			}
		} else {
			return spm0
		}
	}()
	so0 := func() any { if (spOff == nil) { return nil }; return xavA64SpoffDel(spOff, d) }()
	so1 := func() any {
		if (alEq(op, alSym("adr-lbl-add")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 30) &&
			alEqual(xavI3(ins), 2) &&
			stringp(xavI2(ins)) &&
			alTruthy(xavAmirUserNsP(xavI2(ins), "xstr_"))) {
			bl := alMapGetOr(xlens, xavI2(ins), -1)
			if ((bl > 0) && (bl <= 16777215)) {
				return alPut(func() any { if (so0 == nil) { return map[any]any{} }; return so0 }(), alWrap((300 + d)), alWrap((-281474976720000 - bl)))
			} else {
				return so0
			}
		} else if (alEq(op, alSym("adr-lbl")) &&
			alTruthy(fixnump(d)) &&
			(d >= 0) &&
			(d < 30) &&
			stringp(xavI2(ins)) &&
			alTruthy(xavAmirUserNsP(xavI2(ins), "xba_dfk_"))) {
			return alPut(func() any { if (so0 == nil) { return map[any]any{} }; return so0 }(), alWrap((300 + d)), -281474976710667)
		} else {
			return so0
		}
	}()
	tcm1 := func() any { if alTruthy(fixnump(d)) { return xavA64TcmSetNt5(tcm, d, ntOk) }; return tcm }()
	return spm1, so1, tcm1
}

// Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
// local
func xavA64SaStepAlu2(op any, ins []any, imap []any, s int64, i int64, d int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, spm int64, tcm int64, spOff any, x0k int64, hasWr bool) (int64, int64, int64, any, int64) {
	s1 := xavI2(ins)
	s2 := xavI3(ins)
	db := xavBit(d)
	k := (db ^ 2147483647)
	bm := (func() any { if (alTruthy(fixnump(s1)) && (s1 >= 0) && (s1 < 31)) { return xavBit(s1) }; return 0 }() | func() any { if (alTruthy(fixnump(s2)) && (s2 >= 0) && (s2 < 31)) { return xavBit(s2) }; return 0 }())
	v := (xavA64PGet(s1, p0, p1, p2, p3, p4, p5) | xavA64PGet(s2, p0, p1, p2, p3, p4, p5))
	ns0 := ((spm & (k | 35182224605184)) | 536870912)
	ns1 := func() any { if ((!((spm & bm) == 0)) || alEqual(s1, 31) || alEqual(s2, 31)) { return (ns0 | db) }; return ns0 }()
	ns := func() any { if (alTruthy(hasWr) || (d == 0) || (d == 1) || (d == 11)) { return xavA64SpmMetaStep(op, ins, imap, s, i, ns1, d) }; return ns1 }()
	nt0 := (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
	tcm1 := xavA64SaCselTcm(
		op,
		d,
		s1,
		s2,
		p0,
		p1,
		p2,
		p3,
		p4,
		p5,
		func() any { if (!(((tcm & 1073741823) & bm) == 0)) { return (nt0 | db) }; return nt0 }(),
	)
	return v, ns, tcm1, func() any { if (spOff == nil) { return nil }; return xavA64SpoffDel(spOff, d) }(), func() any { if (d == 0) { return -281474976710657 }; return x0k }()
}

// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
// local
func xavA64SaAlu1X0k(op AlSym, d int64, sr any, imap []any, i int64, spOff any, x0k int64) int64 {
	if (!(d == 0)) {
		return x0k
	} else if (alEq(op, alSym("mov-rr")) && alEqual(sr, 1) && (!(spOff == nil)) && alHas(spOff, 390)) {
		return alNarrow[int64](alGet(spOff, 390))
	} else if (alEq(op, alSym("mov-rr")) && alTruthy(fixnump(sr)) && (sr >= 0) && (sr < 30)) {
		return xavA64SaFindK48(
			imap,
			alWrap((i - 1)),
			func() any { if (alWrap((i - 12)) > 0) { return alWrap((i - 12)) }; return 0 }(),
			sr,
		)
	} else {
		return -281474976710657
	}
}

// Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
// local
func xavA64SaRetErrk(x0k int64, spOff any) int64 {
	if alTruthy(xavA64K48P(x0k)) {
		return x0k
	} else if ((!(spOff == nil)) &&
		alHas(spOff, 391) &&
		alHas(spOff, 392) &&
		(alMapGetOr(spOff, 393, 1) == 0) &&
		(!((alGet(spOff, 392) & 2) == 0))) {
		return alNarrow[int64](alGet(spOff, 391))
	} else {
		return x0k
	}
}

// Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
// accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
// local
func xavA64SaBlkStep(fctx []any, s int64, i int64, e int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64, fp0 int64, fp1 int64, fph int64, spm int64, tcm int64, tc any, spSa any, spUnk int64, spRel int64, spOff any, x0k int64, acc []any) ([]any, []any, bool) {
	if (i >= e) {
		return []any{p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k}, acc, nil
	} else {
		imap := alAt(fctx, 0)
		ins := alAt(imap, i)
		op := alHead(ins)
		fnFl := alAt(fctx, 9)
		isRo := (!((fnFl & 1) == 0))
		hasWr := (!((fnFl & 2) == 0))
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"), alSym("cmp-i"), alSym("cmp-r"), alSym("tst-bm"), alSym("cmp-sp"), alSym("ccmp-i"), alSym("nop"), alSym("align32"), alSym("fcmp-d"), alSym("fcmp-s"), alSym("cmn-i"), alSym("cmn-r"), alSym("tst-r"), alSym("cmp-r-lsl"):
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				fp0,
				fp1,
				fph,
				spm,
				tcm,
				tc,
				spSa,
				spUnk,
				spRel,
				spOff,
				x0k,
				acc,
			)
		case alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("and-bm"), alSym("ubfm"), alSym("sbfm"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("orr-bm"), alSym("eor-bm"), alSym("neg-r"), alSym("mvn-r"):
			d := xavI1(ins)
			sr := xavI2(ins)
			sr1, so1a := xavA64SaStepSpAlu(op, ins, d, sr, spRel, spOff, fnFl)
			so1b := func() any { if (alEq(op, alSym("mov-rr")) && alEqual(d, 1)) { return xavA64SaAlu1Spoff(op, imap, i, d, sr, so1a) }; return so1a }()
			so1 := func() any { if alTruthy(isRo) { return xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1b) }; return so1b }()
			if (alTruthy(fixnump(d)) && (d >= 0) && (d < 30)) {
				db := xavBit(d)
				k := (db ^ 2147483647)
				sb := func() any { if (alTruthy(fixnump(sr)) && (sr >= 0) && (sr < 31)) { return xavBit(sr) }; return 0 }()
				v := func() any {
					if (alEq(op, alSym("and-bm")) &&
						(xavI4(ins) <= 7) &&
						(alWrap((xavI4(ins) + (alWrap((64 - xavI3(ins))) & 63))) < 12)) {
						return 0
					} else {
						return xavA64PGet(sr, p0, p1, p2, p3, p4, p5)
					}
				}()
				isBm := (alEq(op, alSym("and-bm")) || alEq(op, alSym("ubfm")) || alEq(op, alSym("sbfm")))
				ns0 := ((spm & (k | 35182224605184)) | 536870912)
				ns1 := func() any { if ((!((spm & sb) == 0)) || (alEqual(sr, 31) && (!alTruthy(isBm)))) { return (ns0 | db) }; return ns0 }()
				ns := func() any { if (alTruthy(hasWr) || (d == 0) || (d == 1) || (d == 11)) { return xavA64SpmMetaStep(op, ins, imap, s, i, ns1, d) }; return ns1 }()
				nt := func() any {
					if ((v == 0) &&
						(((tcm & 1073741823) & (db | sb)) == 0) &&
						((d >= 29) || (!((alShr(tcm, 30) & db) == 0)))) {
						return tcm
					} else {
						return xavA64SaAlu1Tcm(op, ins, d, sr, v, isBm, tcm)
					}
				}()
				xk1 := xavA64SaAlu1X0k(op, d, sr, imap, i, spOff, x0k)
				if (v == xavA64PGet(d, p0, p1, p2, p3, p4, p5)) {
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						p0,
						p1,
						p2,
						p3,
						p4,
						p5,
						fp0,
						fp1,
						fph,
						ns,
						nt,
						tc,
						spSa,
						spUnk,
						sr1,
						so1,
						xk1,
						acc,
					)
				} else {
					q0, q1, q2, q3, q4, q5 := xavA64PSet(d, v, p0, p1, p2, p3, p4, p5)
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						q0,
						q1,
						q2,
						q3,
						q4,
						q5,
						fp0,
						fp1,
						fph,
						ns,
						nt,
						tc,
						spSa,
						spUnk,
						sr1,
						so1,
						xk1,
						acc,
					)
				}
			} else {
				return xavA64SaBlkStep(
					fctx,
					s,
					alWrap((i + 1)),
					e,
					p0,
					p1,
					p2,
					p3,
					p4,
					p5,
					fp0,
					fp1,
					fph,
					spm,
					tcm,
					tc,
					spSa,
					spUnk,
					sr1,
					so1,
					x0k,
					acc,
				)
			}
		case alSym("ldur-x"), alSym("ldr-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsw-x"), alSym("ldursw-x"):
			d := xavI1(ins)
			if (alTruthy(fixnump(d)) && (d >= 0) && (d < 30)) {
				k := (xavBit(d) ^ 2147483647)
				w := func() any { if (alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) { return 8 }; return xavA64LoadWidth(op) }()
				off := func() any { if (alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) { return xavI3(ins) }; return xavA64LoadOff(ins) }()
				ns0 := ((spm & (k | 35182224605184)) | 536870912)
				spm1a := func() any { if (alTruthy(hasWr) || (d == 0) || (d == 1) || (d == 11)) { return xavA64SpmMetaStep(op, ins, imap, s, i, ns0, d) }; return ns0 }()
				tcm1a := (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
				xk1 := func() any { if (d == 0) { return -281474976710657 }; return x0k }()
				so1a, spm1, tcm1 := xavA64SaLdSpoff(op, ins, d, off, spOff, spm1a, tcm1a, hasWr)
				so1 := func() any { if alTruthy(isRo) { return xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1a) }; return so1a }()
				v, tr := xavA64SaLoadw(
	xavI2(ins),
	off,
	w,
	p0,
	p1,
	p2,
	p3,
	p4,
	p5,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spRel,
	spOff,
	alAt(fctx, 6),
)
				acc1 := func() any { if (tr == 0) { return acc }; return alPut(acc, 7, (alAt(acc, 7) | tr)) }()
				if (v == xavA64PGet(d, p0, p1, p2, p3, p4, p5)) {
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						p0,
						p1,
						p2,
						p3,
						p4,
						p5,
						fp0,
						fp1,
						fph,
						spm1,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc1,
					)
				} else {
					q0, q1, q2, q3, q4, q5 := xavA64PSet(d, v, p0, p1, p2, p3, p4, p5)
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						q0,
						q1,
						q2,
						q3,
						q4,
						q5,
						fp0,
						fp1,
						fph,
						spm1,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc1,
					)
				}
			} else {
				return xavA64SaBlkStep(
					fctx,
					s,
					alWrap((i + 1)),
					e,
					p0,
					p1,
					p2,
					p3,
					p4,
					p5,
					fp0,
					fp1,
					fph,
					spm,
					tcm,
					tc,
					spSa,
					spUnk,
					spRel,
					spOff,
					x0k,
					acc,
				)
			}
		case alSym("stur-x"), alSym("str-x"), alSym("stp-off"), alSym("str-d"), alSym("stur-d"), alSym("stp-d-off"), alSym("str-w"), alSym("stur-w"), alSym("str-b"), alSym("stur-b"), alSym("str-h"), alSym("stur-h"), alSym("str-s"), alSym("stur-s"), alSym("str-q"), alSym("stur-q"), alSym("stp-q-off"), alSym("str-rx"), alSym("str-rb"), alSym("str-rw"), alSym("str-rd"), alSym("str-rh"):
			sp1, su1, tc1, st1 := xavA64SaStepStore(
	ins,
	p0,
	p1,
	p2,
	p3,
	p4,
	p5,
	fp0,
	fp1,
	fph,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spRel,
	spOff,
)
			stM := ((st1 & 1023) | func() any { if ((st1 & 2048) == 0) { return 0 }; return 512 }())
			acc0 := func() any { if (stM == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | stM)) }()
			acc1 := func() any { if ((st1 & 2048) == 0) { return acc0 }; return alPut(acc0, 7, (alAt(acc0, 7) | 4294967296)) }()
			so1 := xavA64SaSpoffStore(op, ins, spRel, spOff, spm, tcm, p0, p1, p2, p3, p4, p5)
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				fp0,
				fp1,
				fph,
				spm,
				tcm,
				tc1,
				sp1,
				su1,
				spRel,
				so1,
				x0k,
				acc1,
			)
		case alSym("bcond"), alSym("b"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("br"):
			return xavA64SaStepBranch(
				fctx,
				op,
				ins,
				s,
				i,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				fp0,
				fp1,
				fph,
				spm,
				tcm,
				tc,
				spSa,
				spUnk,
				spRel,
				spOff,
				x0k,
				acc,
			)
		case alSym("movz"), alSym("movn"), alSym("cset"):
			d := xavI1(ins)
			if (alTruthy(fixnump(d)) && (d >= 0) && (d < 30)) {
				k := (xavBit(d) ^ 2147483647)
				so0 := func() any { if (spOff == nil) { return nil }; return xavA64SpoffDel(spOff, d) }()
				so1a := func() any { if ((d == 1) && alEq(op, alSym("movz")) && (xavI3(ins) <= 2) && (xavI2(ins) >= 256)) { return alPut(func() any { if (so0 == nil) { return map[any]any{} }; return so0 }(), 390, alWrap(alShl(xavI2(ins), alWrap((xavI3(ins) * 16))))) }; return so0 }()
				so1 := func() any { if alTruthy(isRo) { return xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1a) }; return so1a }()
				ns0 := ((spm & (k | 35182224605184)) | 536870912)
				spm1 := func() any { if (alTruthy(hasWr) || (d == 0) || (d == 1) || (d == 11)) { return xavA64SpmMetaStep(op, ins, imap, s, i, ns0, d) }; return ns0 }()
				tcm1 := func() any {
					if ((((tcm & 1073741823) & xavBit(d)) == 0) &&
						((d >= 29) || (!((alShr(tcm, 30) & xavBit(d)) == 0)))) {
						return tcm
					} else {
						return xavA64TcmSetNt5((((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664))), d, true)
					}
				}()
				xk1 := func() any { if (d == 0) { return xavA64SaStepX0k(op, ins, x0k) }; return x0k }()
				if (xavA64PGet(d, p0, p1, p2, p3, p4, p5) == 0) {
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						p0,
						p1,
						p2,
						p3,
						p4,
						p5,
						fp0,
						fp1,
						fph,
						spm1,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc,
					)
				} else {
					q0, q1, q2, q3, q4, q5 := xavA64PSet(d, 0, p0, p1, p2, p3, p4, p5)
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						q0,
						q1,
						q2,
						q3,
						q4,
						q5,
						fp0,
						fp1,
						fph,
						spm1,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc,
					)
				}
			} else {
				return xavA64SaBlkStep(
					fctx,
					s,
					alWrap((i + 1)),
					e,
					p0,
					p1,
					p2,
					p3,
					p4,
					p5,
					fp0,
					fp1,
					fph,
					spm,
					tcm,
					tc,
					spSa,
					spUnk,
					spRel,
					spOff,
					x0k,
					acc,
				)
			}
		case alSym("bl"), alSym("blr"):
			if (alEq(op, alSym("bl")) && stringp(xavI1(ins)) && alTruthy(xavA64TrapLblP(xavI1(ins)))) {
				return []any{p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k}, acc, true
			} else {
				cv, acc1 := xavA64SaStepCall(
	fctx,
	op,
	ins,
	s,
	i,
	p0,
	p1,
	fp0,
	fp1,
	fph,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spOff,
	acc,
)
				return xavA64SaBlkStep(
					fctx,
					s,
					alWrap((i + 1)),
					e,
					alAt(cv, 0),
					alAt(cv, 1),
					0,
					(p3 & 1152640029630136320),
					p4,
					p5,
					alAt(cv, 2),
					alAt(cv, 3),
					alAt(cv, 4),
					alAt(cv, 5),
					alAt(cv, 6),
					alAt(cv, 7),
					spSa,
					spUnk,
					spRel,
					alAt(cv, 8),
					-281474976710657,
					acc1,
				)
			}
		case alSym("ldp-off"), alSym("ldp-post"):
			r1 := xavI1(ins)
			r2 := xavI2(ins)
			b := xavI3(ins)
			off := func() any { if alEq(op, alSym("ldp-off")) { return alWrap((8 * xavI4(ins))) }; return 0 }()
			k := ((xavA64RegBit(r1, nil) | xavA64RegBit(r2, nil)) ^ 2147483647)
			sr1 := func() any { if (alEq(op, alSym("ldp-post")) && alEqual(b, 31) && (spRel <= 0)) { return alWrap((spRel + alWrap((8 * xavI4(ins))))) }; return spRel }()
			so1 := xavA64SaLdpSpoff(
				op,
				ins,
				func() any { if (spOff == nil) { return nil }; return xavA64SpoffDel(xavA64SpoffDel(spOff, r1), r2) }(),
				spOff,
			)
			tcm1 := xavA64SaLdpTcm(
				op,
				r1,
				r2,
				b,
				off,
				spOff,
				(((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664))),
			)
			ns0 := ((spm & (k | 35182224605184)) | 536870912)
			spm1 := func() any {
				if (alTruthy(hasWr) ||
					alEqual(r1, 0) ||
					alEqual(r2, 0) ||
					alEqual(r1, 1) ||
					alEqual(r2, 1) ||
					alEqual(r1, 11) ||
					alEqual(r2, 11)) {
					return xavA64SpmMetaStep(op, ins, imap, s, i, xavA64SpmMetaStep(op, ins, imap, s, i, ns0, r1), r2)
				} else {
					return ns0
				}
			}()
			xk1 := func() any { if (alEqual(r1, 0) || alEqual(r2, 0)) { return -281474976710657 }; return x0k }()
			v1, tr1 := xavA64SaLoadw(
	b,
	off,
	8,
	p0,
	p1,
	p2,
	p3,
	p4,
	p5,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spRel,
	spOff,
	alAt(fctx, 6),
)
			v2, tr2 := xavA64SaLoadw(
	b,
	alWrap((off + 8)),
	8,
	p0,
	p1,
	p2,
	p3,
	p4,
	p5,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spRel,
	spOff,
	alAt(fctx, 6),
)
			acc1 := func() any { if ((tr1 | tr2) == 0) { return acc }; return alPut(acc, 7, (alAt(acc, 7) | (tr1 | tr2))) }()
			a0, a1, a2, a3, a4, a5 := xavA64PSet(r1, v1, p0, p1, p2, p3, p4, p5)
			q0, q1, q2, q3, q4, q5 := xavA64PSet(r2, v2, a0, a1, a2, a3, a4, a5)
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				q0,
				q1,
				q2,
				q3,
				q4,
				q5,
				fp0,
				fp1,
				fph,
				spm1,
				tcm1,
				tc,
				spSa,
				spUnk,
				sr1,
				so1,
				xk1,
				acc1,
			)
		case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("bic-r"), alSym("mul"), alSym("sdiv"), alSym("udiv"), alSym("lsl-r"), alSym("lsr-r"), alSym("asr-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("orr-r-lsl"), alSym("add-ext"), alSym("sub-ext"), alSym("csel"):
			d := xavI1(ins)
			if (alTruthy(fixnump(d)) && (d >= 0) && (d < 30)) {
				v, ns, tcm1, so1, xk1 := xavA64SaStepAlu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, spOff, x0k, hasWr)
				if (v == xavA64PGet(d, p0, p1, p2, p3, p4, p5)) {
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						p0,
						p1,
						p2,
						p3,
						p4,
						p5,
						fp0,
						fp1,
						fph,
						ns,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc,
					)
				} else {
					q0, q1, q2, q3, q4, q5 := xavA64PSet(d, v, p0, p1, p2, p3, p4, p5)
					return xavA64SaBlkStep(
						fctx,
						s,
						alWrap((i + 1)),
						e,
						q0,
						q1,
						q2,
						q3,
						q4,
						q5,
						fp0,
						fp1,
						fph,
						ns,
						tcm1,
						tc,
						spSa,
						spUnk,
						spRel,
						so1,
						xk1,
						acc,
					)
				}
			} else {
				return xavA64SaBlkStep(
					fctx,
					s,
					alWrap((i + 1)),
					e,
					p0,
					p1,
					p2,
					p3,
					p4,
					p5,
					fp0,
					fp1,
					fph,
					spm,
					tcm,
					tc,
					spSa,
					spUnk,
					spRel,
					spOff,
					x0k,
					acc,
				)
			}
		case alSym("ret"):
			return []any{p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k}, xavA64SaAccRet(
				p0,
				p1,
				fp0,
				fp1,
				fph,
				tc,
				xavA64SaRetErrk(x0k, spOff),
				alOr((!((spm & 8796093022208) == 0)), func() any { return xavA64TcmNt5P(tcm, 0) }),
				alOr((!((spm & 17592186044416) == 0)), func() any { return xavA64TcmNt5P(tcm, 1) }),
				alAt(fctx, 4),
				acc,
			), true
		case alSym("brk"):
			return []any{p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k}, acc, true
		case alSym("adr-lbl"), alSym("adr-lbl-add"):
			d := xavI1(ins)
			spm1, so1, tcm1 := xavA64SaStepAdr(op, ins, imap, s, i, spm, spOff, tcm, alAt(fctx, 8), fnFl)
			q0, q1, q2, q3, q4, q5 := xavA64PSet(d, 1024, p0, p1, p2, p3, p4, p5)
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				q0,
				q1,
				q2,
				q3,
				q4,
				q5,
				fp0,
				fp1,
				fph,
				spm1,
				tcm1,
				tc,
				spSa,
				spUnk,
				spRel,
				so1,
				func() any { if alEqual(d, 0) { return -281474976710657 }; return x0k }(),
				acc,
			)
		case alSym("movk"):
			d := xavI1(ins)
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				p0,
				p1,
				p2,
				p3,
				p4,
				p5,
				fp0,
				fp1,
				fph,
				func() any { if (alTruthy(fixnump(d)) && (alTruthy(hasWr) || (d == 0) || (d == 1) || (d == 11))) { return xavA64SpmMetaStep(op, ins, imap, s, i, spm, d) }; return spm }(),
				func() any { if (alTruthy(fixnump(d)) && alEqual(xavI3(ins), 0)) { return xavA64TcmSetNt5(tcm, d, nil) }; return tcm }(),
				tc,
				spSa,
				spUnk,
				spRel,
				xavA64SaMovkSpoff(ins, d, spOff),
				xavA64SaStepX0k(op, ins, x0k),
				acc,
			)
		default:
			nv, st1, tr1 := xavA64SaStepGeneric(
	ins,
	p0,
	p1,
	p2,
	p3,
	p4,
	p5,
	fp0,
	fp1,
	fph,
	spm,
	tcm,
	tc,
	spSa,
	spUnk,
	spRel,
	spOff,
	alAt(fctx, 6),
	alAnd(
		(alEq(op, alSym("ldr-rb")) ||
			alEq(op, alSym("ldr-rx")) ||
			alEq(op, alSym("ldr-rw")) ||
			alEq(op, alSym("ldr-rh"))),
		func() any {
			return xavA64RoSaLoadOkP(ins, spOff)
		},
	),
)
			stM := ((st1 & 1023) | func() any { if ((st1 & 2048) == 0) { return 0 }; return 512 }())
			trM := func() any { if ((st1 & 2048) == 0) { return tr1 }; return (tr1 | 4294967296) }()
			acc0 := func() any { if (stM == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | stM)) }()
			acc1 := func() any { if (trM == 0) { return acc0 }; return alPut(acc0, 7, (alAt(acc0, 7) | trM)) }()
			so1 := func() any { if alTruthy(isRo) { return xavA64SaStepRoUbnd(op, ins, imap, i, spOff, alAt(nv, 15)) }; return alAt(nv, 15) }()
			xk1 := func() any { if ((xavA64GprWriteMask(ins) & 1) == 0) { return x0k }; return -281474976710657 }()
			return xavA64SaBlkStep(
				fctx,
				s,
				alWrap((i + 1)),
				e,
				alAt(nv, 0),
				alAt(nv, 1),
				alAt(nv, 2),
				alAt(nv, 3),
				alAt(nv, 4),
				alAt(nv, 5),
				alAt(nv, 6),
				alAt(nv, 7),
				alAt(nv, 8),
				alAt(nv, 9),
				alAt(nv, 10),
				alAt(nv, 11),
				alAt(nv, 12),
				alAt(nv, 13),
				alAt(nv, 14),
				so1,
				xk1,
				acc1,
			)
		}
	}
}

// Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
// local
func xavA64SaPushQ(succs []any, sv []any, inM map[any]any, inq []any) (map[any]any, []any) {
	if (succs == nil) {
		return inM, inq
	} else {
		sb := alHead(succs)
		if (!(alHas(inM, sb))) {
			return xavA64SaPushQ(alTail(succs), sv, alPut(inM, sb, sv), xavA64SaInsBlk(sb, inq))
		} else {
			ov := alGet(inM, sb)
			if alEq(ov, sv) {
				return xavA64SaPushQ(alTail(succs), sv, inM, inq)
			} else {
				n0 := (alAt(ov, 0) | alAt(sv, 0))
				n1 := (alAt(ov, 1) | alAt(sv, 1))
				n2 := (alAt(ov, 2) | alAt(sv, 2))
				n3 := (alAt(ov, 3) | alAt(sv, 3))
				n4 := (alAt(ov, 4) | alAt(sv, 4))
				n5 := (alAt(ov, 5) | alAt(sv, 5))
				nf0 := (alAt(ov, 6) | alAt(sv, 6))
				nf1 := (alAt(ov, 7) | alAt(sv, 7))
				nfh := (alAt(ov, 8) | alAt(sv, 8))
				nsp0 := ((alAt(ov, 9) & 2147483647) | (alAt(sv, 9) & 2147483647))
				z0A := (!((alAt(ov, 9) & 2147483648) == 0))
				z0B := (!((alAt(sv, 9) & 2147483648) == 0))
				nz0 := func() any { if (alTruthy(z0A) && alTruthy(z0B)) { return 1 }; return 0 }()
				wr1 := (alShr(alAt(ov, 9), 32) & 31)
				wr2 := (alShr(alAt(sv, 9), 32) & 31)
				nwr := func() any {
					if (wr1 == wr2) {
						return wr1
					} else if alTruthy(z0A) {
						return wr2
					} else if alTruthy(z0B) {
						return wr1
					} else {
						return 31
					}
				}()
				nz11 := func() any { if ((!((alAt(ov, 9) & 137438953472) == 0)) && (!((alAt(sv, 9) & 137438953472) == 0))) { return 1 }; return 0 }()
				okw1 := (alShr(alAt(ov, 9), 38) & 31)
				okw2 := (alShr(alAt(sv, 9), 38) & 31)
				nsp := (xavA64SpmPack(
					nsp0,
					nz0,
					nwr,
					nz11,
					func() any { if (okw1 == okw2) { return okw1 }; return 31 }(),
				) | ((alAt(ov, 9) & alAt(sv, 9)) & 26388279066624))
				ntc0 := xavA64TcmJoin(ov, sv)
				ntc := xavA64SaTcJoin(alAt(ov, 11), alAt(sv, 11))
				nsps := xavA64SaStkJoin(alAt(ov, 12), alAt(sv, 12))
				nsu := (alAt(ov, 13) | alAt(sv, 13))
				nsr := func() any { if (alAt(ov, 14) == alAt(sv, 14)) { return alAt(ov, 14) }; return 1 }()
				nso := func() any {
					if ((alAt(ov, 15) == nil) &&
						(alAt(sv, 15) == nil) &&
						(alAt(ov, 16) == -281474976710657) &&
						(alAt(sv, 16) == -281474976710657)) {
						return nil
					} else {
						return xavA64SaMergeX1d(
							xavA64SpoffJoin(alAt(ov, 15), alAt(sv, 15)),
							alAt(ov, 15),
							alAt(sv, 15),
							ov,
							sv,
						)
					}
				}()
				nxk := func() any { if (alAt(ov, 16) == alAt(sv, 16)) { return alAt(ov, 16) }; return -281474976710657 }()
				if ((n0 == alAt(ov, 0)) &&
					(n1 == alAt(ov, 1)) &&
					(n2 == alAt(ov, 2)) &&
					(n3 == alAt(ov, 3)) &&
					(n4 == alAt(ov, 4)) &&
					(n5 == alAt(ov, 5)) &&
					(nf0 == alAt(ov, 6)) &&
					(nf1 == alAt(ov, 7)) &&
					(nfh == alAt(ov, 8)) &&
					(nsp == alAt(ov, 9)) &&
					(ntc0 == alAt(ov, 10)) &&
					(nsu == alAt(ov, 13)) &&
					(nsr == alAt(ov, 14)) &&
					(nxk == alAt(ov, 16)) &&
					alTruthy(xavA64SaTcEqP(ntc, alAt(ov, 11))) &&
					alTruthy(xavA64SaStkEqP(nsps, alAt(ov, 12))) &&
					alTruthy(xavA64SaStkEqP(nso, alAt(ov, 15)))) {
					return xavA64SaPushQ(alTail(succs), sv, inM, inq)
				} else {
					return xavA64SaPushQ(
						alTail(succs),
						sv,
						alPut(inM, sb, []any{n0, n1, n2, n3, n4, n5, nf0, nf1, nfh, nsp, ntc0, ntc, nsps, nsu, nsr, nso, nxk}),
						xavA64SaInsBlk(sb, inq),
					)
				}
			}
		}
	}
}

// Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
// local
func xavA64SaStClearReg(sv []any, r int64, off int64, recOk bool) []any {
	q0, q1, q2, q3, q4, q5 := xavA64PSet(r, 0, alAt(sv, 0), alAt(sv, 1), alAt(sv, 2), alAt(sv, 3), alAt(sv, 4), alAt(sv, 5))
	s9 := alAt(sv, 9)
	s9b := func() any {
		if alTruthy(recOk) {
			return (xavA64SpmPack(
				s9,
				func() any { if ((s9 & 2147483648) == 0) { return 0 }; return 1 }(),
				(alShr(s9, 32) & 31),
				func() any { if ((s9 & 137438953472) == 0) { return 0 }; return 1 }(),
				r,
			) | (s9 & 8796093022208))
		} else {
			return s9
		}
	}()
	return []any{
		q0,
		q1,
		q2,
		q3,
		q4,
		q5,
		alAt(sv, 6),
		alAt(sv, 7),
		alAt(sv, 8),
		s9b,
		alAt(sv, 10),
		alAt(sv, 11),
		func() any { if (off < 0) { return xavA64SaStkPut(alAt(sv, 12), off, 0) }; return alAt(sv, 12) }(),
		alAt(sv, 13),
		alAt(sv, 14),
		alAt(sv, 15),
		alAt(sv, 16),
	}
}

// On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
// a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
// local
func xavA64SaFtRefine(imap []any, s int64, e int64, stOut []any) []any {
	ins := alAt(imap, alWrap((e - 1)))
	wr := (alShr(alAt(stOut, 9), 32) & 31)
	so := alAt(stOut, 15)
	wsl := func() any { if ((!(so == nil)) && alHas(so, 200)) { return alGet(so, 200) }; return 0 }()
	if (alEq(alHead(ins), alSym("cbz")) && alEqual(xavI1(ins), 0) && (wr < 29)) {
		return xavA64SaStClearReg(stOut, wr, 0, true)
	} else if (alEq(alHead(ins), alSym("cbz")) && alEqual(xavI1(ins), 0) && (wsl < 0)) {
		return xavA64SaStClearReg(stOut, 31, wsl, nil)
	} else {
		return stOut
	}
}

// Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
// 0..9) on summary state vector `sv`.
// local
func xavA64PClrGenMask(rm int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64) (int64, int64, int64, int64, int64, int64) {
	if (rm == 0) {
		return p0, p1, p2, p3, p4, p5
	} else {
		r := xavA64FirstBit(rm, 0)
		v := (xavA64PGet(r, p0, p1, p2, p3, p4, p5) & 1023)
		q0, q1, q2, q3, q4, q5 := xavA64PSet(r, v, p0, p1, p2, p3, p4, p5)
		return xavA64PClrGenMask((rm & alWrap((rm - 1))), q0, q1, q2, q3, q4, q5)
	}
}

// Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
// local
func xavA64SaStClearMask(sv []any, rm int64, soff int64) []any {
	m := (rm & 1073741823)
	sp0 := alAt(sv, 12)
	sp1 := func() any { if ((soff < 0) && (!(sp0 == nil)) && alHas(sp0, soff)) { return alPut(sp0, soff, (alGet(sp0, soff) & 1023)) }; return sp0 }()
	if ((m == 0) && alEq(sp1, sp0)) {
		return sv
	} else {
		q0, q1, q2, q3, q4, q5 := xavA64PClrGenMask(
	m,
	alAt(sv, 0),
	alAt(sv, 1),
	alAt(sv, 2),
	alAt(sv, 3),
	alAt(sv, 4),
	alAt(sv, 5),
)
		return []any{
			q0,
			q1,
			q2,
			q3,
			q4,
			q5,
			alAt(sv, 6),
			alAt(sv, 7),
			alAt(sv, 8),
			alAt(sv, 9),
			alAt(sv, 10),
			alAt(sv, 11),
			sp1,
			alAt(sv, 13),
			alAt(sv, 14),
			alAt(sv, 15),
			alAt(sv, 16),
		}
	}
}

// Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
// `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
// local
func xavA64SaDiscClearSum(imap []any, s int64, i0 int64, sums map[any]any) int64 {
	if (i0 < alWrap((s + 2))) {
		return 0
	} else {
		ins1 := alAt(imap, alWrap((i0 - 1)))
		if (!(alEq(alHead(ins1), alSym("cmp-r")))) {
			return 0
		} else {
			a := xavI1(ins1)
			b := xavI2(ins1)
			rc := func() any {
				if alEqual(a, 0) {
					return b
				} else if alEqual(b, 0) {
					return a
				} else {
					return -1
				}
			}()
			kTest := func() any { if (rc >= 0) { return xavA64SaImmBefore(imap, s, alWrap((i0 - 1)), rc) }; return -281474976710657 }()
			if (!alTruthy(xavA64K48P(kTest))) {
				return 0
			} else {
				lim := func() any { if (alWrap((i0 - 18)) > s) { return alWrap((i0 - 18)) }; return s }()
				bi := xavA64SaDiscFindBl(imap, alWrap((i0 - 2)), lim)
				if (bi < 0) {
					return 0
				} else {
					tgt := xavI1(alAt(imap, bi))
					sv := func() any { if stringp(tgt) { return alMapGetOr(sums, tgt, nil) }; return nil }()
					if (vecp(sv) && (alLen(sv) >= 7) && alTruthy(xavA64K48P(alAt(sv, 6))) && (!(alAt(sv, 6) == kTest))) {
						rm, _ := xavA64SaDiscFwd(imap, alWrap((bi + 1)), alWrap((i0 - 1)), 2, 0, 0)
						return rm
					} else {
						return 0
					}
				}
			}
		}
	}
}

// Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
// `(tr & 7) == tk != 1 && != 5` on this edge.
// local
func xavA64SaMarkNt5(sv []any, imap []any, s int64, i0 int64, eqEdge bool) []any {
	if (!alTruthy(eqEdge)) {
		return sv
	} else {
		tr, tk := xavA64TagTestInfo(imap, s, i0)
		if ((tr >= 0) && (tr < 29) && (tk >= 0) && (!((tk & 7) == 5)) && (!((tk & 7) == 1))) {
			nt := xavA64TcmSetNt5(alAt(sv, 10), tr, true)
			if (nt == alAt(sv, 10)) {
				return sv
			} else {
				return alNarrow[[]any](alPut(sv, 10, nt))
			}
		} else {
			return sv
		}
	}
}

// Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
// or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
// local
func xavA64SaEdgeNt5P(imap []any, s int64, i0 int64, eqEdge bool) bool {
	return (alTruthy(eqEdge) &&
		(i0 >= alWrap((s + 1))) &&
		alTruthy(func() any {
			p1 := alAt(imap, alWrap((i0 - 1)))
			return alOr(
				alAnd(
					alEq(alHead(p1), alSym("cmp-i")),
					func() any {
						return alAnd(
							alEqual(xavI1(p1), 0),
							func() any {
								return alAnd(
									fixnump(xavI2(p1)),
									func() any {
										return ((!((xavI2(p1) & 7) == 5)) && (!((xavI2(p1) & 7) == 1)))
									},
								)
							},
						)
					},
				),
				func() any {
					return func() any {
						tr, tk := xavA64TagTestInfo(imap, s, i0)
						return ((tr == 0) && (tk >= 0) && (!((tk & 7) == 5)) && (!((tk & 7) == 1)))
					}()
				},
			)
		}()))
}

// Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
// local
func xavA64SaTopSum(rm int64) []any {
	return []any{
		(rm | (alWrap(alShl(4294902015, 8)) | (1099511627776 | 6597069766656))),
		1099511627775,
		1099511627775,
		1099511627775,
		1099511627775,
		(1048575 | (alWrap(alShl(1023, 20)) | alWrap(alShl(65535, 30)))),
		-281474976710657,
		8589934591,
	}
}

// Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
// and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
// local
func xavA64SaSolve(inq []any, inM map[any]any, cfg []any, fctx []any, acc []any, fuel int64) []any {
	if (inq == nil) {
		return acc
	} else if (fuel <= 0) {
		return xavA64SaTopSum(alAt(fctx, 4))
	} else {
		b := alHead(inq)
		inq1 := alTail(inq)
		imap := nth(0, cfg)
		bmap := nth(1, cfg)
		br := alAt(bmap, b)
		sv := alGet(inM, b)
		stOut, acc1, dead := xavA64SaBlkStep(
	fctx,
	alHead(br),
	alHead(br),
	alTail(br),
	alAt(sv, 0),
	alAt(sv, 1),
	alAt(sv, 2),
	alAt(sv, 3),
	alAt(sv, 4),
	alAt(sv, 5),
	alAt(sv, 6),
	alAt(sv, 7),
	alAt(sv, 8),
	alAt(sv, 9),
	alAt(sv, 10),
	alAt(sv, 11),
	alAt(sv, 12),
	alAt(sv, 13),
	alAt(sv, 14),
	alAt(sv, 15),
	alAt(sv, 16),
	acc,
)
		if alTruthy(dead) {
			return xavA64SaSolve(inq1, inM, cfg, fctx, acc1, alWrap((fuel - 1)))
		} else {
			lastIns := alAt(imap, alWrap((alTail(br) - 1)))
			lop := alHead(lastIns)
			isBc := alEq(lop, alSym("bcond"))
			ft := alWrap((b + 1))
			if (!(alTruthy(isBc) || alEq(lop, alSym("cbz")) || alEq(lop, alSym("cbnz")))) {
				m1, inq2 := xavA64SaPushQ(
	xavA64X9Succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg)),
	stOut,
	inM,
	inq1,
)
				return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, alWrap((fuel - 1)))
			} else {
				z0Dead := (alEq(lop, alSym("cbnz")) &&
					alEqual(xavI1(lastIns), 0) &&
					(!((alAt(stOut, 9) & 2147483648) == 0)))
				succs := func() any { if (alTruthy(z0Dead) && (ft < nth(2, cfg))) { return []any{ft} }; return xavA64X9Succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg)) }()
				bcc := func() any { if alTruthy(isBc) { return xavI1(lastIns) }; return "" }()
				isEqNe := alAnd(isBc, func() any { return (alEqual(bcc, "eq") || alEqual(bcc, "ne")) })
				hasGen := (!(((alAt(stOut, 0) | (alAt(stOut, 1) | (alAt(stOut, 2) | (alAt(stOut, 3) | (alAt(stOut, 4) | alAt(stOut, 5)))))) & 1126174883218432) == 0))
				dm0a := func() any { if (alTruthy(isEqNe) && (!((alAt(stOut, 0) & 4194304) == 0))) { return xavA64SaDiscClearSum(imap, alHead(br), alWrap((alTail(br) - 1)), alAt(fctx, 2)) }; return 0 }()
				soOut := alAt(stOut, 15)
				dm0 := func() any {
					if (alTruthy(isEqNe) &&
						alTruthy(hasGen) &&
						(!(soOut == nil)) &&
						alHas(soOut, 391) &&
						alHas(soOut, 392) &&
						(alWrap((alTail(br) - 1)) >= alWrap((alHead(br) + 2)))) {
						p1 := alAt(imap, alWrap((alTail(br) - 2)))
						dr := alMapGetOr(soOut, 393, 1)
						if (alEq(alHead(p1), alSym("cmp-r")) && (alEqual(xavI1(p1), dr) || alEqual(xavI2(p1), dr))) {
							rc := func() any { if alEqual(xavI1(p1), dr) { return xavI2(p1) }; return xavI1(p1) }()
							kt := func() any { if alTruthy(fixnump(rc)) { return xavA64SaImmBefore(imap, alHead(br), alWrap((alTail(br) - 2)), rc) }; return -281474976710657 }()
							if (alTruthy(xavA64K48P(kt)) && (!(kt == alGet(soOut, 391)))) {
								return (dm0a | alGet(soOut, 392))
							} else {
								return dm0a
							}
						} else {
							return dm0a
						}
					} else {
						return dm0a
					}
				}()
				dOff := func() any {
					if (alTruthy(isEqNe) && (!((dm0a & 2) == 0))) {
						return xavA64SaFindX1Spill(imap, alHead(br), alWrap((alTail(br) - 2)))
					} else if (alTruthy(isEqNe) && alTruthy(hasGen) && (!(soOut == nil)) && alHas(soOut, 380)) {
						tr, tk := xavA64TagTestInfo(imap, alHead(br), alWrap((alTail(br) - 1)))
						if (((tk == 5) || (tk == 1)) &&
							(alWrap((alTail(br) - 4)) >= alHead(br)) &&
							alTruthy(func() any {
								p3 := alAt(imap, alWrap((alTail(br) - 4)))
								return ((alEq(alHead(p3), alSym("stur-x")) || alEq(alHead(p3), alSym("str-x"))) &&
									alEqual(xavI1(p3), tr) &&
									alEqual(xavI2(p3), 29) &&
									alEqual(xavI3(p3), alGet(soOut, 380)))
							}())) {
							return alGet(soOut, 380)
						} else {
							return 0
						}
					} else {
						return 0
					}
				}()
				tcmOut := alAt(stOut, 10)
				dm := func() any {
					if (alTruthy(isEqNe) && alTruthy(hasGen) && (!(alShr(tcmOut, 30) == 0))) {
						tr, tk := xavA64TagTestInfo(imap, alHead(br), alWrap((alTail(br) - 1)))
						if (((tk == 5) || (tk == 1)) && (tr >= 0) && (tr < 29)) {
							m1 := func() any { if alTruthy(xavA64TcmNt5P(tcmOut, tr)) { return (dm0 | xavBit(tr)) }; return dm0 }()
							m2 := func() any {
								if (alWrap((alTail(br) - 4)) >= alHead(br)) {
									p3 := alAt(imap, alWrap((alTail(br) - 4)))
									if (alEq(alHead(p3), alSym("mov-rr")) &&
										alEqual(xavI2(p3), tr) &&
										alTruthy(fixnump(xavI1(p3))) &&
										alTruthy(xavA64TcmNt5P(tcmOut, xavI1(p3)))) {
										return (m1 | xavBit(xavI1(p3)))
									} else {
										return m1
									}
								} else {
									return m1
								}
							}()
							return m2
						} else {
							return dm0
						}
					} else {
						return dm0
					}
				}()
				isRo := (!((alAt(fctx, 9) & 1) == 0))
				stFt0 := func() any {
					f0 := func() any { if alEq(lop, alSym("cbz")) { return xavA64SaFtRefine(imap, alHead(br), alTail(br), stOut) }; return stOut }()
					f1 := func() any { if (((!(dm == 0)) || (dOff < 0)) && alEqual(bcc, "ne")) { return xavA64SaStClearMask(f0, dm, dOff) }; return f0 }()
					f2a := func() any {
						if (alTruthy(isBc) &&
							alEqual(bcc, "ne") &&
							(!((alAt(f1, 0) & 1024) == 0)) &&
							alTruthy(xavA64SaEdgeNt5P(imap, alHead(br), alWrap((alTail(br) - 1)), true))) {
							return alPut(f1, 9, (alAt(f1, 9) | 8796093022208))
						} else {
							return f1
						}
					}()
					f2b := func() any { if (alTruthy(isBc) && alTruthy(hasGen) && alEqual(bcc, "ne")) { return xavA64SaEqSmallClear(f2a, imap, alHead(br), alWrap((alTail(br) - 1)), true) }; return f2a }()
					f2 := func() any { if (alTruthy(isBc) && alTruthy(hasGen) && alEqual(bcc, "ne")) { return xavA64SaMarkNt5(f2b, imap, alHead(br), alWrap((alTail(br) - 1)), true) }; return f2b }()
					if (alEq(lop, alSym("cbnz")) && alEqual(xavI1(lastIns), 0) && ((alAt(f2, 9) & 2147483648) == 0)) {
						return alPut(f2, 9, (alAt(f2, 9) | 2147483648))
					} else {
						return f2
					}
				}()
				stFt := func() any { if alTruthy(isRo) { return xavA64SaRefineRoUbnd(stFt0, imap, alHead(br), alWrap((alTail(br) - 1)), nil) }; return stFt0 }()
				stTk0 := func() any {
					if (((!(dm == 0)) || (dOff < 0)) && alEqual(bcc, "eq")) {
						return xavA64SaStClearMask(stOut, dm, dOff)
					} else if (alEq(lop, alSym("cbz")) && alEqual(xavI1(lastIns), 0) && ((alAt(stOut, 9) & 2147483648) == 0)) {
						return alPut(stOut, 9, (alAt(stOut, 9) | 2147483648))
					} else if (alEq(lop, alSym("cbnz")) &&
						alEqual(xavI1(lastIns), 0) &&
						((alShr(alAt(stOut, 9), 32) & 31) < 29)) {
						return xavA64SaStClearReg(stOut, (alShr(alAt(stOut, 9), 32) & 31), 0, true)
					} else if (alEq(lop, alSym("cbnz")) &&
						alEqual(xavI1(lastIns), 0) &&
						(!(soOut == nil)) &&
						alHas(soOut, 200) &&
						(alGet(soOut, 200) < 0)) {
						return xavA64SaStClearReg(stOut, 31, alGet(soOut, 200), nil)
					} else {
						return stOut
					}
				}()
				stTk1 := func() any {
					if (alTruthy(isBc) &&
						alEqual(bcc, "eq") &&
						(!((alAt(stTk0, 0) & 1024) == 0)) &&
						alTruthy(xavA64SaEdgeNt5P(imap, alHead(br), alWrap((alTail(br) - 1)), true))) {
						return alPut(stTk0, 9, (alAt(stTk0, 9) | 8796093022208))
					} else {
						return stTk0
					}
				}()
				stTk2 := func() any { if (alTruthy(isBc) && alTruthy(hasGen) && alEqual(bcc, "eq")) { return xavA64SaEqSmallClear(stTk1, imap, alHead(br), alWrap((alTail(br) - 1)), true) }; return stTk1 }()
				stTk3 := func() any { if (alTruthy(isBc) && alTruthy(hasGen) && alEqual(bcc, "eq")) { return xavA64SaMarkNt5(stTk2, imap, alHead(br), alWrap((alTail(br) - 1)), true) }; return stTk2 }()
				stTk := func() any { if alTruthy(isRo) { return xavA64SaRefineRoUbnd(stTk3, imap, alHead(br), alWrap((alTail(br) - 1)), true) }; return stTk3 }()
				if (((!(alEq(stFt, stOut))) || (!(alEq(stTk, stOut)))) && (ft < nth(2, cfg))) {
					m0, inq0 := xavA64SaPushQ([]any{ft}, stFt, inM, inq1)
					other := func() any {
						if (pairp(succs) && (alHead(succs) == ft)) {
							return alTail(succs)
						} else if (pairp(succs) && pairp(alTail(succs)) && (alHead(alTail(succs)) == ft)) {
							return []any{alHead(succs)}
						} else {
							return succs
						}
					}()
					m1, inq2 := xavA64SaPushQ(other, stTk, m0, inq0)
					return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, alWrap((fuel - 1)))
				} else {
					m1, inq2 := xavA64SaPushQ(succs, stTk, inM, inq1)
					return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, alWrap((fuel - 1)))
				}
			}
		}
	}
}

// Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
// exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
// local
func xavA64SaEvalFn(cfg []any, sums map[any]any, cloGen int64, cloStin int64, cloAstin XaiIntIntMap, retM int64, hasFp bool, xlens XaiStrIntMap, fnFl int64) []any {
	if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
		return []any{0, 0, 0, 0, 0, 0, -281474976710658, 0}
	} else {
		p0 := 4504149450301441
		p1 := 2147745824
		fp0 := func() any { if alTruthy(hasFp) { return 72075190519988480 }; return 0 }()
		fp1 := func() any { if alTruthy(hasFp) { return 17596482060544 }; return 0 }()
		fph := func() any { if alTruthy(hasFp) { return 4294901760 }; return 0 }()
		spm0 := xavA64SpmPack(536870912, 0, 31, 0, 31)
		fctx := []any{nth(0, cfg), nth(3, cfg), sums, cloGen, retM, cloStin, 0, cloAstin, xlens, fnFl}
		acc0 := []any{0, 0, 0, 0, 0, 0, -281474976710658, 0}
		tcm0 := 576460751498117120
		res := func() any {
			if (nth(2, cfg) == 1) {
				br := alAt(nth(1, cfg), 0)
				_, acc1, _ := xavA64SaBlkStep(
			fctx,
			alHead(br),
			alHead(br),
			alTail(br),
			p0,
			p1,
			0,
			0,
			0,
			0,
			fp0,
			fp1,
			fph,
			spm0,
			tcm0,
			nil,
			nil,
			0,
			1,
			nil,
			-281474976710657,
			acc0,
		)
				return acc1
			} else {
				st0 := []any{p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, nil, nil, 0, 1, nil, -281474976710657}
				return xavA64SaSolve(
					[]any{0},
					alPut(map[any]any{}, 0, st0),
					cfg,
					fctx,
					acc0,
					alWrap((256 + alWrap((nth(2, cfg) * 48)))),
				)
			}
		}()
		tr0 := alAt(res, 7)
		tr8 := (tr0 & 255)
		tr1 := func() any {
			if (((tr0 & 4294967296) == 0) && (!(tr8 == 0)) && (!((tr8 & alWrap((tr8 - 1))) == 0))) {
				if (((alAt(res, 5) & 537395712) == 0) &&
					(((alAt(res, 1) | (alAt(res, 2) | (alAt(res, 3) | alAt(res, 4)))) & 550293209600) == 0)) {
					return ((tr0 & 8589934336) | 2199023255552)
				} else {
					fctx2 := []any{nth(0, cfg), nth(3, cfg), sums, cloGen, retM, cloStin, 1, cloAstin, xlens, fnFl}
					acc2 := []any{0, 0, 0, 0, 0, 0, -281474976710658, 0}
					pr := func() any {
						if (nth(2, cfg) == 1) {
							br := alAt(nth(1, cfg), 0)
							_, a1, _ := xavA64SaBlkStep(
						fctx2,
						alHead(br),
						alHead(br),
						alTail(br),
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						spm0,
						268435456,
						nil,
						nil,
						0,
						1,
						nil,
						-281474976710657,
						acc2,
					)
							return a1
						} else {
							st2 := []any{0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, nil, nil, 0, 1, nil, -281474976710657}
							return xavA64SaSolve(
								[]any{0},
								alPut(map[any]any{}, 0, st2),
								cfg,
								fctx2,
								acc2,
								alWrap((256 + alWrap((nth(2, cfg) * 48)))),
							)
						}
					}()
					u8 := xavA64SaSumUsed8(pr)
					s8 := (alAt(pr, 5) & 255)
					return (((tr0 & 8589934336) | (tr8 & u8)) | (2199023255552 | alWrap(alShl((tr8 & s8), 33))))
				}
			} else {
				return tr0
			}
		}()
		trh := (alShr(tr0, 8) & 255)
		tr2 := func() any {
			if (((tr0 & 4294967296) == 0) && (!(trh == 0))) {
				if ((alAt(res, 5) & 512) == 0) {
					return (tr1 | 1125899906842624)
				} else {
					fctx3 := []any{nth(0, cfg), nth(3, cfg), sums, cloGen, retM, cloStin, 2, cloAstin, xlens, fnFl}
					acc3 := []any{0, 0, 0, 0, 0, 0, -281474976710658, 0}
					prh := func() any {
						if (nth(2, cfg) == 1) {
							br := alAt(nth(1, cfg), 0)
							_, a1, _ := xavA64SaBlkStep(
						fctx3,
						alHead(br),
						alHead(br),
						alTail(br),
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						0,
						spm0,
						268435456,
						nil,
						nil,
						0,
						1,
						nil,
						-281474976710657,
						acc3,
					)
							return a1
						} else {
							st3 := []any{0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, nil, nil, 0, 1, nil, -281474976710657}
							return xavA64SaSolve(
								[]any{0},
								alPut(map[any]any{}, 0, st3),
								cfg,
								fctx3,
								acc3,
								alWrap((256 + alWrap((nth(2, cfg) * 48)))),
							)
						}
					}()
					sh := (alAt(prh, 5) & 255)
					return (tr1 | (1125899906842624 | alWrap(alShl((trh & sh), 42))))
				}
			} else {
				return tr1
			}
		}()
		if (tr2 == tr0) {
			return res
		} else {
			return alNarrow[[]any](alPut(res, 7, tr2))
		}
	}
}

// Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
// local
func xavA64SaSumOr(a []any, b []any) []any {
	ta := alAt(a, 7)
	tb := alAt(b, 7)
	tlo := ((ta & 8589934591) | (tb & 8589934591))
	pa := (!((ta & 2199023255552) == 0))
	pb := (!((tb & 2199023255552) == 0))
	qa := (!((ta & 1125899906842624) == 0))
	qb := (!((tb & 1125899906842624) == 0))
	t7a := func() any { if (alTruthy(pa) && alTruthy(pb) && ((tlo & 4294967296) == 0)) { return (tlo | (2199023255552 | alWrap(alShl(((alShr(ta, 33) & 255) | (alShr(tb, 33) & 255)), 33)))) }; return tlo }()
	t7 := func() any { if (alTruthy(qa) && alTruthy(qb) && ((tlo & 4294967296) == 0)) { return (t7a | (1125899906842624 | alWrap(alShl(((alShr(ta, 42) & 255) | (alShr(tb, 42) & 255)), 42)))) }; return t7a }()
	return []any{
		(alAt(a, 0) | alAt(b, 0)),
		(alAt(a, 1) | alAt(b, 1)),
		(alAt(a, 2) | alAt(b, 2)),
		(alAt(a, 3) | alAt(b, 3)),
		(alAt(a, 4) | alAt(b, 4)),
		(alAt(a, 5) | alAt(b, 5)),
		xavA64SaErrkJoin(alAt(a, 6), alAt(b, 6)),
		t7,
	}
}

// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
// local
func xavA64SaFailClosed(order []any, sums map[any]any) (map[any]any, int64, int64, XaiIntIntMap) {
	top := xavA64SaTopSum(255)
	return xavListFold(
		func(acc map[any]any, nm any) map[any]any {
			return alNarrow[map[any]any](alPut(acc, nm, top))
		},
		sums,
		order,
	), alAt(top, 0), 1023, alPut(map[any]any{}, -1, 1023)
}

// Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
// chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
// local
func xavA64SaWl(qf []any, qb []any, inq XaiStrSet, cfgm map[any]any, callers map[any]any, sums map[any]any, cloGen int64, cloStin int64, cloAstin XaiIntIntMap, mvSets []any, rmvM XaiStrIntMap, icallLs []any, fpfns XaiStrSet, ataken map[any]any, order []any, wmeta []any, fuel int64) (map[any]any, int64, int64, XaiIntIntMap) {
	if ((qf == nil) && (qb == nil)) {
		return sums, cloGen, cloStin, cloAstin
	} else if (fuel <= 0) {
		return xavA64SaFailClosed(order, sums)
	} else if (qf == nil) {
		return xavA64SaWl(
			reverse(qb),
			nil,
			inq,
			cfgm,
			callers,
			sums,
			cloGen,
			cloStin,
			cloAstin,
			mvSets,
			rmvM,
			icallLs,
			fpfns,
			ataken,
			order,
			wmeta,
			fuel,
		)
	} else {
		nm := alHead(qf)
		qf1 := alTail(qf)
		inq1 := alDel(inq, nm)
		cfg := alMapGetOr(cfgm, nm, nil)
		if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
			return xavA64SaWl(
				qf1,
				qb,
				inq1,
				cfgm,
				callers,
				sums,
				cloGen,
				cloStin,
				cloAstin,
				mvSets,
				rmvM,
				icallLs,
				fpfns,
				ataken,
				order,
				wmeta,
				alWrap((fuel - 1)),
			)
		} else {
			old := alMapGetOr(sums, nm, nil)
			fnFl := (func() any { if alHas(alAt(wmeta, 1), nm) { return 1 }; return 0 }() | func() any { if alHas(alAt(wmeta, 2), nm) { return 2 }; return 0 }())
			raw := xavA64SaEvalFn(
				cfg,
				sums,
				cloGen,
				cloStin,
				cloAstin,
				xavA64SaFnRetM(nm, mvSets, rmvM),
				alHas(fpfns, nm),
				alAt(wmeta, 0),
				fnFl,
			)
			nv := func() any { if (old == nil) { return raw }; return xavA64SaSumOr(old, raw) }()
			if (((old == nil) && alTruthy(xavA64SaSumZeroP(nv))) ||
				((!(old == nil)) && alTruthy(xavA64SaSumEqP(nv, old)))) {
				return xavA64SaWl(
					qf1,
					qb,
					inq1,
					cfgm,
					callers,
					sums,
					cloGen,
					cloStin,
					cloAstin,
					mvSets,
					rmvM,
					icallLs,
					fpfns,
					ataken,
					order,
					wmeta,
					alWrap((fuel - 1)),
				)
			} else {
				hasAt := (alLen(ataken) > 0)
				cg1 := func() any { if ((!alTruthy(hasAt)) || alHas(ataken, nm)) { return (cloGen | alAt(nv, 0)) }; return cloGen }()
				stM := (alAt(nv, 5) & 1023)
				cs1 := func() any { if alHas(ataken, nm) { return (cloStin | stM) }; return cloStin }()
				ca1 := func() any {
					if (alHas(ataken, nm) && (!(stM == 0))) {
						ar := alGet(ataken, nm)
						ov := alMapGetOr(cloAstin, ar, 0)
						nv2 := (ov | stM)
						if (nv2 == ov) {
							return cloAstin
						} else {
							return alPut(cloAstin, ar, nv2)
						}
					} else {
						return cloAstin
					}
				}()
				csWl := func() any { if alHas(alAt(wmeta, 3), nm) { return alCons(nm, alMapGetOr(callers, nm, nil)) }; return alMapGetOr(callers, nm, nil) }()
				qb1, inq2 := xavA64SaWlEnq(csWl, alAt(wmeta, 4), qb, inq1)
				qb2, inq3 := func() any { if (((!(cg1 == cloGen)) || (!(cs1 == cloStin)) || (!(alEq(ca1, cloAstin)))) && pairp(icallLs)) { return xavA64SaWlEnq(icallLs, alAt(wmeta, 4), qb1, inq2) }; return alValues(qb1, inq2) }()
				return xavA64SaWl(
					qf1,
					qb2,
					inq3,
					cfgm,
					callers,
					alPut(sums, nm, nv),
					cg1,
					cs1,
					ca1,
					mvSets,
					rmvM,
					icallLs,
					fpfns,
					ataken,
					order,
					wmeta,
					alWrap((fuel - 1)),
				)
			}
		}
	}
}

// Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
// local
func xavA64SaCollect(cfgs []any, cfgm map[any]any, adrFns []any, icalls XaiStrSet, fpfns XaiStrSet, ataken map[any]any, extClo bool, t5p XaiStrIntMap, roSet XaiStrSet, selfrec XaiStrSet, wrSet XaiStrSet) ([]any, XaiStrSet, XaiStrSet, map[any]any, bool, XaiStrIntMap, []any) {
	if (cfgs == nil) {
		return adrFns, icalls, fpfns, ataken, extClo, t5p, []any{roSet, selfrec, wrSet}
	} else {
		c := alHead(cfgs)
		cfg := alTail(c)
		if (!pairp(cfg)) {
			return xavA64SaCollect(
				alTail(cfgs),
				cfgm,
				adrFns,
				icalls,
				fpfns,
				ataken,
				extClo,
				t5p,
				roSet,
				selfrec,
				wrSet,
			)
		} else {
			nm := alHead(c)
			tk := xavA64SaT5PredKind(cfg)
			fl, at1, ex1 := xavA64SaScanFn(nth(0, cfg), 0, alLen(nth(0, cfg)), 0, nm, cfgm, ataken, extClo)
			return xavA64SaCollect(
				alTail(cfgs),
				cfgm,
				func() any { if ((fl & 1) == 0) { return adrFns }; return alCons(nm, adrFns) }(),
				func() any { if ((fl & 2) == 0) { return icalls }; return alPut(icalls, nm, true) }(),
				func() any { if ((fl & 4) == 0) { return fpfns }; return alPut(fpfns, nm, true) }(),
				at1,
				ex1,
				func() any { if (tk == 0) { return t5p }; return alPut(t5p, nm, tk) }(),
				func() any { if ((fl & 72) == 72) { return alPut(roSet, nm, true) }; return roSet }(),
				func() any { if ((fl & 16) == 0) { return selfrec }; return alPut(selfrec, nm, true) }(),
				func() any { if ((fl & 32) == 0) { return wrSet }; return alPut(wrSet, nm, true) }(),
			)
		}
	}
}

// Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
// per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
func xavA64BuildSaRet(cfgs []any, cfgm map[any]any, mvSets []any, rmvM XaiStrIntMap, mirFns []any, lmod any) []any {
	adrFns, icalls, fpfns0, ataken, extClo, t5p, sets3 := xavA64SaCollect(
	cfgs,
	cfgm,
	nil,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	nil,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	roSet := alAt(sets3, 0)
	selfrec := alAt(sets3, 1)
	wrSet := alAt(sets3, 2)
	if ((adrFns == nil) && (!alTruthy(extClo))) {
		return []any{map[any]any{}, 0, icalls, fpfns0, 0, map[any]any{}, t5p, roSet, nil, map[any]any{}}
	} else {
		order0, callers := xavA64CgOrderCallers(cfgs, cfgm)
		xlens := xavA64BuildXstrLens(mirFns, lmod, roSet)
		icallLs := mapKeys(icalls)
		order, need := xavA64SaPruneOrder(order0, adrFns, callers, cfgm, icalls, icallLs, ataken, extClo)
		wmeta := []any{xlens, roSet, wrSet, selfrec, need}
		fpSeeds := func() any { if (alLen(fpfns0) == 0) { return nil }; return append(mapKeys(fpfns0), icallLs) }()
		fpfns1 := xavListFold(
			func(acc XaiStrSet, nm any) XaiStrSet {
				return alNarrow[XaiStrSet](alPut(acc, nm, true))
			},
			fpfns0,
			fpSeeds,
		)
		fpfns := func() any { if (fpSeeds == nil) { return fpfns1 }; return xavA64SaFpBfs(fpSeeds, nil, callers, fpfns1) }()
		inq0 := xavListFold(
			func(acc XaiStrSet, nm any) XaiStrSet {
				return alNarrow[XaiStrSet](alPut(acc, nm, true))
			},
			map[any]any{},
			order,
		)
		cg0 := func() any { if alTruthy(extClo) { return alAt(xavA64SaTopSum(255), 0) }; return 0 }()
		cs0 := func() any { if alTruthy(extClo) { return 1023 }; return 0 }()
		ca0 := func() any { if alTruthy(extClo) { return alPut(map[any]any{}, -1, 1023) }; return map[any]any{} }()
		sums, cloGen, cloStin, cloAstin := xavA64SaWl(
	order,
	nil,
	inq0,
	cfgm,
	callers,
	map[any]any{},
	cg0,
	cs0,
	ca0,
	mvSets,
	rmvM,
	icallLs,
	fpfns,
	ataken,
	order,
	wmeta,
	alWrap((256 + alWrap((32 * xavListLen(order))))),
)
		hasTco := alOr(
			(!((cloGen & 1099511627776) == 0)),
			func() any {
				return alMapFold(func(b bool, _k any, v []any) bool {
					return (alTruthy(b) || (!((alAt(v, 0) & 1099511627776) == 0)))
				}, nil, sums)
			},
		)
		return []any{sums, cloGen, icalls, fpfns, cloStin, cloAstin, t5p, roSet, hasTco, xlens}
	}
}

// Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
// the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
// to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
func xavA64CallSaPack(ins []any, st []any, ctx []any) int64 {
	op := alHead(ins)
	saInfo := alAt(ctx, 9)
	sums := alAt(saInfo, 0)
	cloGen := alAt(saInfo, 1)
	if alEq(op, alSym("blr")) {
		return cloGen
	} else {
		tgt := xavI1(ins)
		if (!stringp(tgt)) {
			return cloGen
		} else if (alEqual(tgt, "rt_call_clo") || alEqual(tgt, "rt_b_funcall") || alEqual(tgt, "rt_b_apply")) {
			return cloGen
		} else if alTruthy(xavStrStartsWithP(tgt, "rt_")) {
			pm := xavA64RtSaPassMask(tgt)
			saAll := ((alAt(st, 25) & 1073741823) | alShr(alAt(st, 25), 30))
			if ((!(pm == 0)) && (!((saAll & pm) == 0))) {
				return 1
			} else {
				return 0
			}
		} else {
			sv := alMapGetOr(sums, tgt, nil)
			fsaCs := (alAt(st, 28) & 4294902015)
			fpKeep := func() any { if ((!(fsaCs == 0)) && (!(alHas(alAt(saInfo, 3), tgt)))) { return alWrap(alShl(fsaCs, 8)) }; return 0 }()
			if (sv == nil) {
				return fpKeep
			} else {
				saRaw := alAt(st, 25)
				t5Trap := (alMapGetOr(alAt(saInfo, 6), tgt, 0) == 2)
				saHi := func() any { if alTruthy(t5Trap) { return (alShr(saRaw, 30) & 1073741822) }; return alShr(saRaw, 30) }()
				sa8 := (((saRaw & 1073741823) | saHi) & 255)
				fin := func() any { if (fsaCs == 0) { return 0 }; return 256 }()
				tcin := func() any {
					if alTruthy(xavA64TcfHitsRdP(
						alAt(st, 24),
						func() any { if (alLen(sv) >= 8) { return (alAt(sv, 7) & 8589934591) }; return 8589934591 }(),
					)) {
						return 512
					} else {
						return 0
					}
				}()
				in10 := (sa8 | (fin | tcin))
				x1GenOnly := func() any { if ((!((alAt(sv, 0) & 2) == 0)) && (((alShr(alAt(sv, 1), 10) & 1023) & in10) == 0)) { return 2199023255552 }; return 0 }()
				x0Hi := func() any {
					if ((!((alAt(sv, 0) & 1) == 0)) &&
						(((alAt(sv, 1) & 1023) & in10) == 0) &&
						((alAt(sv, 0) & 2199023255552) == 0)) {
						return 8796093022208
					} else {
						return 0
					}
				}()
				x1Hi := func() any { if ((!(x1GenOnly == 0)) && ((alAt(sv, 0) & 4398046511104) == 0)) { return 4398046511104 }; return 0 }()
				return (x0Hi | (x1Hi | (x1GenOnly | (fpKeep | (xavA64SaEvalSum(sv, in10) & 1152914907537080319)))))
			}
		}
	}
}

