// [Alien pure view (go) | 167 fns, 0 structs | 0 effectful]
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

// Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF).
func xavA64FsPrivOpP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mrs-sysreg"), alSym("msr-sysreg"), alSym("hvc"), alSym("smc"), alSym("wfi"), alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"):
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
func xavA64FsSysregReadableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16389, 16432, 16944, 17984, 17986, 17987, 18011, 18016, 18018, 18019, 18020, 18021, 18022, 18023, 22816, 22817, 24320, 24322, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
func xavA64FsSysregWritableP(enc int64) bool {
	__xar_case_k := enc
	switch __xar_case_k {
	case 16944, 17985, 17987, 18009, 18013, 18014, 18015, 18017, 18019, 18020, 18021, 18022, 18023, 24344, 24345, 24346:
		return true
	default:
		return nil
	}
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access.
// local
func xavA64SysregReadableP(enc int64) bool {
	return ((enc == 16640) || alTruthy(xavA64FsSysregReadableP(enc)))
}

// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access.
// local
func xavA64SysregWritableP(enc int64) bool {
	return ((enc == 16640) || alTruthy(xavA64FsSysregWritableP(enc)))
}

// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
// reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
func xavA64ChkD4aOp(ins []any, fnName string, idx int64, strictP bool, allowPriv bool) string {
	if (alTruthy(strictP) && (!alTruthy(allowPriv))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(alHead(ins)))
	} else if (alTruthy(strictP) && alTruthy(allowPriv) && (!alTruthy(xavA64FsPrivOpP(alHead(ins))))) {
		return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: ", alStr(alHead(ins)))
	} else {
		op := alHead(ins)
		n := xavListLen(ins)
		fsP := alAnd(strictP, func() any { return allowPriv })
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("mrs-sysreg"):
			if (!((n == 3) &&
				alTruthy(xavA64Gpr30P(xavI1(ins))) &&
				alTruthy(xavA64FxP(xavI2(ins))) &&
				(xavI2(ins) >= 0) &&
				(xavI2(ins) <= 65535))) {
				return alCat(fnName, "@", alStr(idx), ": invalid mrs-sysreg operands")
			} else if (!(alTruthy(func() any { if alTruthy(fsP) { return xavA64FsSysregReadableP(xavI2(ins)) }; return xavA64SysregReadableP(xavI2(ins)) }()))) {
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
			} else if (!(alTruthy(func() any { if alTruthy(fsP) { return xavA64FsSysregWritableP(xavI2(ins)) }; return xavA64SysregWritableP(xavI2(ins)) }()))) {
				return alCat(fnName, "@", alStr(idx), ": disallowed msr-sysreg encoding: ", alStr(xavI2(ins)))
			} else {
				return ""
			}
		case alSym("hvc"), alSym("smc"):
			if (!((n == 2) && alTruthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0) && (xavI1(ins) <= 65535))) {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " immediate")
			} else if (alTruthy(fsP) && (!(xavI1(ins) == 0))) {
				return alCat(fnName, "@", alStr(idx), ": disallowed ", alStr(op), " immediate under --allow-priv-isa (only #0 allowed): ", alStr(xavI1(ins)))
			} else {
				return ""
			}
		case alSym("wfi"):
			if (n == 1) {
				return ""
			} else {
				return alCat(fnName, "@", alStr(idx), ": unexpected operand on wfi")
			}
		case alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"):
			if (!((n == 2) && alTruthy(xavA64Gpr30P(xavI1(ins))))) {
				return alCat(fnName, "@", alStr(idx), ": invalid ", alStr(op), " register operand")
			} else if (xavI1(ins) == 28) {
				return alCat(fnName, "@", alStr(idx), ": forbidden ", alStr(op), " from x28")
			} else if (alEq(op, alSym("dc-ivac")) && (xavI1(ins) == 29)) {
				return alCat(fnName, "@", alStr(idx), ": forbidden dc-ivac from frame pointer x29")
			} else {
				return ""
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

// True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0).
func xavA64GcErrValBadP(tgt any, st []any) bool {
	return (stringp(tgt) &&
		(alEqual(tgt, "rt_err_val") || alEqual(tgt, "rt_err_i64_val")) &&
		(!((alAt(st, 4) & 1) == 0)))
}

// True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`).
// local
func xavA64ForgedValP(st []any) bool {
	return (alHas(alAt(st, 13), 0) &&
		alTruthy(func() any {
			v := alGet(alAt(st, 13), 0)
			tg := (v & 7)
			return alAnd(xavA64K48P(v), func() any { return ((!(tg == 0)) && (!(v == 7))) })
		}()))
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
	} else if (alEqual(tgt, "rt_err_i64_val") || alEqual(tgt, "rt_err_val")) {
		if (!((pm8 & 1) == 0)) {
			return xavA64ArgBadMsg(1, pmPtr, tgt, fnName, idx)
		} else if alTruthy(xavA64ForgedValP(st)) {
			return alCat(fnName, "@", alStr(idx), ": forged tagged constant in x0 passed to ", tgt)
		} else {
			return ""
		}
	} else if (pm8 == 0) {
		return ""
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

// True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
// save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
func xavA64CdStpPreP(ins []any) bool {
	return (alEq(alHead(ins), alSym("stp-pre")) &&
		alEqual(xavI3(ins), 31) &&
		alEqual(xavI4(ins), -2) &&
		alTruthy(fixnump(xavI1(ins))) &&
		alTruthy(fixnump(xavI2(ins))) &&
		(xavI1(ins) >= 0) &&
		(xavI1(ins) < 16) &&
		(xavI2(ins) >= 0) &&
		(xavI2(ins) < 16))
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
		allowPriv := ((alLen(ctx) > 11) && (!(alAt(ctx, 11) == nil)))
		if (alTruthy(strictP) && ((!alTruthy(allowPriv)) || (!alTruthy(xavA64FsPrivOpP(op))))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", alStr(op))
		} else if (alEq(op, alSym("dc-ivac")) && alTruthy(xavA64FrameAddrRegP(xavI1(ins), st))) {
			return alCat(fnName, "@", alStr(idx), ": forbidden dc-ivac from frame/stack/TC/unknown pointer x", alStr(xavI1(ins)))
		} else if ((alEq(op, alSym("msr-sysreg")) ||
				alEq(op, alSym("tlbi-aside1is")) ||
				alEq(op, alSym("tlbi-vae1is")) ||
				alEq(op, alSym("dc-cvac")) ||
				alEq(op, alSym("dc-civac")) ||
				alEq(op, alSym("ic-ivau"))) &&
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
// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
// `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
// `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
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
		cm := (chkM & alAt(st, 33))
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
					alEqual(lbl, "rt_b_vec2") ||
					alEqual(lbl, "rt_b_equal") ||
					alEqual(lbl, "rt_b_str_eq") ||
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

// True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound.
func xavA64OffOkP(x int64) bool {
	return ((x >= -1000000000) && (x <= 1000000000))
}

// Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil.
func xavA64OffAdd(bo int64, delta int64) *int64 {
	if (alTruthy(xavA64OffOkP(bo)) && alTruthy(xavA64OffOkP(delta))) {
		s := alWrap((bo + delta))
		if alTruthy(xavA64OffOkP(s)) {
			return s
		} else {
			panic("non-exhaustive")
		}
	} else {
		panic("non-exhaustive")
	}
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

// Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
// or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
func xavA64MovwK48(op any, imm int64, hw int64) *int64 {
	if (!((imm >= 0) && (imm <= 65535) && (hw >= 0) && (hw <= 3))) {
		return nil
	} else {
		lo := xavA64MovwLo(op, imm, hw)
		hi := xavA64MovwHi(op, imm, hw)
		if (hi == 0) {
			return lo
		} else if (hi == 65535) {
			return alWrap((lo - 281474976710656))
		} else {
			return nil
		}
	}
}

// Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
// when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
func xavA64MovkK48(old int64, imm int64, hw int64) *int64 {
	if (!(alTruthy(xavA64K48P(old)) && (imm >= 0) && (imm <= 65535) && (hw >= 0) && (hw <= 3))) {
		return nil
	} else {
		lo0 := (old & 281474976710655)
		if (hw <= 2) {
			sh := alWrap((hw * 16))
			lo := ((lo0 & (alWrap(alShl(65535, sh)) ^ 281474976710655)) | alWrap(alShl(imm, sh)))
			if (old < 0) {
				return alWrap((lo - 281474976710656))
			} else {
				return lo
			}
		} else if (imm == 0) {
			return lo0
		} else if (imm == 65535) {
			return alWrap((lo0 - 281474976710656))
		} else {
			return nil
		}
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

// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
// `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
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

// True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`).
// local
func xavA64GcLselArmFixP(a any, acc XaiStrSet) bool {
	return ((pairp(a) && alEqual(xavAirId(alHead(a)), "i") && pairp(alTail(a)) && alEqual(nth(1, a), 0)) ||
		alTruthy(func() any {
			sn := xavAirId(a)
			return (stringp(sn) && alHas(acc, sn))
		}()))
}

// True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums.
func xavA64GcLselFixP(dst any, rhs any, acc XaiStrSet) bool {
	return (pairp(dst) &&
		pairp(alTail(dst)) &&
		alEqual(xavAirId(nth(1, dst)), "val") &&
		pairp(rhs) &&
		alEqual(xavAirId(alHead(rhs)), "l.select") &&
		(xavListLen(rhs) == 4) &&
		alTruthy(xavA64GcLselArmFixP(nth(2, rhs), acc)) &&
		alTruthy(xavA64GcLselArmFixP(nth(3, rhs), acc)))
}

// True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause.
// local
func xavA64GcAnyHandlerP(blks any) bool {
	if (!pairp(blks)) {
		return nil
	} else if alTruthy(func() any {
		b := alHead(blks)
		body := func() any { if (pairp(b) && alEqual(xavAirId(alHead(b)), "block") && (xavListLen(b) >= 4)) { return alTail(alTail(alTail(b))) }; return nil }()
		return alAnd(
			pairp(body),
			func() any {
				return alAnd(
					pairp(alHead(body)),
					func() any {
						return alAnd(
							alEqual(xavAirId(alHead(alHead(body))), "attrs"),
							func() any {
								return xavA64GcAttrsHasP(alTail(alHead(body)), "handler")
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xavA64GcAnyHandlerP(alTail(blks))
	}
}

// Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block).
// local
func xavA64GcEntryCfg(blks any, entry any, bm map[any]any, pc XaiStrIntMap) (any, map[any]any, XaiStrIntMap) {
	if (!pairp(blks)) {
		return entry, bm, pc
	} else {
		b := alHead(blks)
		if (pairp(b) && alEqual(xavAirId(alHead(b)), "block") && (xavListLen(b) >= 4)) {
			bn := xavAirId(nth(1, b))
			body := alTail(alTail(alTail(b)))
			tm := xavA64GcLastElem(body)
			pc1 := xavA64GcIncRefs(xavA64GcBparamTermEdges(tm), pc)
			return xavA64GcEntryCfg(
				alTail(blks),
				func() any { if (entry == nil) { return bn }; return entry }(),
				func() any { if stringp(bn) { return alPut(bm, bn, b) }; return bm }(),
				pc1,
			)
		} else {
			return xavA64GcEntryCfg(alTail(blks), entry, bm, pc)
		}
	}
}

// Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`.
// local
func xavA64GcIncRefs(refs []any, pc XaiStrIntMap) XaiStrIntMap {
	if (refs == nil) {
		return pc
	} else {
		bn := alHead(alHead(refs))
		return xavA64GcIncRefs(
			alTail(refs),
			func() any { if stringp(bn) { return alPut(pc, bn, alWrap((alMapGetOr(pc, bn, 0) + 1))) }; return pc }(),
		)
	}
}

// True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`.
// local
func xavA64GcPureTrapP(bm map[any]any, bn string) bool {
	b := alMapGetOr(bm, bn, nil)
	if (!(pairp(b) && (xavListLen(b) >= 4))) {
		return nil
	} else {
		body0 := alTail(alTail(alTail(b)))
		body := func() any { if (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs")) { return alTail(body0) }; return body0 }()
		return (pairp(body) &&
			(alTail(body) == nil) &&
			pairp(alHead(body)) &&
			alEqual(xavAirId(alHead(alHead(body))), "trap"))
	}
}

// True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops.
// local
func xavA64GcGuardBodyPureP(insts any) bool {
	if ((!pairp(insts)) || (alTail(insts) == nil)) {
		return true
	} else {
		it := alHead(insts)
		rhs := func() any { if (pairp(it) && alEqual(xavAirId(alHead(it)), "=") && (xavListLen(it) >= 3)) { return nth(2, it) }; return it }()
		op := func() any { if pairp(rhs) { return xavAirId(alHead(rhs)) }; return "" }()
		if (alEqual(op, "call") ||
			alEqual(op, "call.u") ||
			alEqual(op, "call.clo") ||
			alEqual(op, "call.rt") ||
			alEqual(op, "h.catch.enter") ||
			alEqual(op, "l.catch.enter")) {
			return nil
		} else {
			return xavA64GcGuardBodyPureP(alTail(insts))
		}
	}
}

// Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil.
// local
func xavA64GcPlainBref(ref any) any {
	if pairp(ref) {
		if (alTail(ref) == nil) {
			return xavAirId(alHead(ref))
		} else {
			return nil
		}
	} else {
		return xavAirId(ref)
	}
}

// Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil.
// local
func xavA64GcMatchFixGuard(defs map[any]any, condNm string, wantOp string) any {
	p1 := alMapGetOr(defs, condNm, nil)
	if (!(pairp(p1) && alEqual(xavAirId(alHead(p1)), wantOp) && (xavListLen(p1) == 3))) {
		return nil
	} else {
		a1 := nth(1, p1)
		a2 := nth(2, p1)
		mnm := func() any {
			if (pairp(a2) && alEqual(xavAirId(alHead(a2)), "i") && alEqual(nth(1, a2), 0)) {
				return xavAirId(a1)
			} else if (pairp(a1) && alEqual(xavAirId(alHead(a1)), "i") && alEqual(nth(1, a1), 0)) {
				return xavAirId(a2)
			} else {
				return nil
			}
		}()
		p2 := func() any { if stringp(mnm) { return alMapGetOr(defs, mnm, nil) }; return nil }()
		if (!(pairp(p2) && alEqual(xavAirId(alHead(p2)), "l.and") && (xavListLen(p2) == 3))) {
			return nil
		} else {
			b1 := nth(1, p2)
			b2 := nth(2, p2)
			bnm := func() any {
				if (pairp(b2) && alEqual(xavAirId(alHead(b2)), "i") && alEqual(nth(1, b2), 7)) {
					return xavAirId(b1)
				} else if (pairp(b1) && alEqual(xavAirId(alHead(b1)), "i") && alEqual(nth(1, b1), 7)) {
					return xavAirId(b2)
				} else {
					return nil
				}
			}()
			p3 := func() any { if stringp(bnm) { return alMapGetOr(defs, bnm, nil) }; return nil }()
			if (pairp(p3) && alEqual(xavAirId(alHead(p3)), "l.val.bits") && (xavListLen(p3) == 2)) {
				return xavAirId(nth(1, p3))
			} else {
				return nil
			}
		}
	}
}

// Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`.
// local
func xavA64GcBlkDefs(insts any, m map[any]any) map[any]any {
	if ((!pairp(insts)) || (alTail(insts) == nil)) {
		return m
	} else {
		it := alHead(insts)
		m1 := func() any {
			if (pairp(it) &&
				alEqual(xavAirId(alHead(it)), "=") &&
				(xavListLen(it) >= 3) &&
				pairp(nth(1, it)) &&
				(!(pairp(alHead(nth(1, it)))))) {
				dnm := xavAirId(alHead(nth(1, it)))
				if stringp(dnm) {
					return alPut(m, dnm, nth(2, it))
				} else {
					return m
				}
			} else {
				return m
			}
		}()
		return xavA64GcBlkDefs(alTail(insts), m1)
	}
}

// Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`.
// local
func xavA64GcEntryGuardsLoop(bm map[any]any, pc XaiStrIntMap, bn any, vis XaiStrSet, fuel int64, acc XaiStrSet) XaiStrSet {
	if ((fuel <= 0) || (!stringp(bn)) || alHas(vis, bn) || (!(alHas(bm, bn)))) {
		return acc
	} else {
		b := alGet(bm, bn)
		body0 := alTail(alTail(alTail(b)))
		body := func() any { if (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs")) { return alTail(body0) }; return body0 }()
		tm := xavA64GcLastElem(body)
		if (!(alTruthy(xavA64GcGuardBodyPureP(body)) &&
			pairp(tm) &&
			alEqual(xavAirId(alHead(tm)), "br") &&
			(xavListLen(tm) == 4))) {
			return acc
		} else {
			cn := xavAirId(nth(1, tm))
			t0 := xavA64GcPlainBref(nth(2, tm))
			t1 := xavA64GcPlainBref(nth(3, tm))
			tr0 := alAnd(stringp(t0), func() any { return xavA64GcPureTrapP(bm, t0) })
			tr1 := alAnd(stringp(t1), func() any { return xavA64GcPureTrapP(bm, t1) })
			defs := func() any { if (stringp(cn) && (alTruthy(tr0) || alTruthy(tr1))) { return xavA64GcBlkDefs(body, map[any]any{}) }; return map[any]any{} }()
			if (alTruthy(tr1) && (!alTruthy(tr0)) && stringp(t0) && (alMapGetOr(pc, t0, 0) == 1)) {
				v := func() any { if stringp(cn) { return xavA64GcMatchFixGuard(defs, cn, "l.eq") }; return nil }()
				return xavA64GcEntryGuardsLoop(
					bm,
					pc,
					t0,
					alPut(vis, bn, true),
					alWrap((fuel - 1)),
					func() any { if stringp(v) { return alPut(acc, v, true) }; return acc }(),
				)
			} else if (alTruthy(tr0) && (!alTruthy(tr1)) && stringp(t1) && (alMapGetOr(pc, t1, 0) == 1)) {
				v := func() any { if stringp(cn) { return xavA64GcMatchFixGuard(defs, cn, "l.ne") }; return nil }()
				return xavA64GcEntryGuardsLoop(
					bm,
					pc,
					t1,
					alPut(vis, bn, true),
					alWrap((fuel - 1)),
					func() any { if stringp(v) { return alPut(acc, v, true) }; return acc }(),
				)
			} else {
				return acc
			}
		}
	}
}

// Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists).
func xavA64GcEntryFixGuards(blks any, acc XaiStrSet) XaiStrSet {
	if ((!pairp(blks)) || alTruthy(xavA64GcAnyHandlerP(blks))) {
		return acc
	} else {
		entry, bm, pc := xavA64GcEntryCfg(blks, nil, map[any]any{}, map[any]any{})
		if (stringp(entry) && (alMapGetOr(pc, entry, 0) == 0)) {
			return xavA64GcEntryGuardsLoop(bm, pc, entry, map[any]any{}, 16, acc)
		} else {
			return acc
		}
	}
}

// Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`).
func xavA64SaSpoffUbStore(op AlSym, ins []any, soIn any, soOut any) any {
	if (soIn == nil) {
		return soOut
	} else if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
		alEqual(xavI2(ins), 29) &&
		(xavI3(ins) < 0) &&
		(xavI3(ins) >= -1000) &&
		alTruthy(fixnump(xavI1(ins))) &&
		alHas(soIn, alWrap((500 + xavI1(ins))))) {
		return alPut(func() any { if (soOut == nil) { return map[any]any{} }; return soOut }(), alWrap((7000 + xavI3(ins))), alGet(soIn, alWrap((500 + xavI1(ins)))))
	} else if (alEq(op, alSym("stp-off")) &&
		alEqual(xavI3(ins), 29) &&
		alTruthy(fixnump(xavI4(ins))) &&
		(xavI4(ins) < 0) &&
		(xavI4(ins) >= -125)) {
		o1 := alWrap((8 * xavI4(ins)))
		o2 := alWrap((o1 + 8))
		r1 := xavI1(ins)
		r2 := xavI2(ins)
		s1 := func() any { if (alTruthy(fixnump(r1)) && alHas(soIn, alWrap((500 + r1)))) { return alPut(func() any { if (soOut == nil) { return map[any]any{} }; return soOut }(), alWrap((7000 + o1)), alGet(soIn, alWrap((500 + r1)))) }; return soOut }()
		if (alTruthy(fixnump(r2)) && alHas(soIn, alWrap((500 + r2)))) {
			return alPut(func() any { if (s1 == nil) { return map[any]any{} }; return s1 }(), alWrap((7000 + o2)), alGet(soIn, alWrap((500 + r2))))
		} else {
			return s1
		}
	} else {
		return soOut
	}
}

// Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op).
func xavA64SaStepU8idx(op AlSym, ins []any, soIn any, soOut any) any {
	d := xavI1(ins)
	if (!(alTruthy(fixnump(d)) && (d >= 0) && (d < 30))) {
		return soOut
	} else if (alEq(op, alSym("ldr-b")) || alEq(op, alSym("ldur-b")) || alEq(op, alSym("ldr-rb"))) {
		return alPut(func() any { if (soOut == nil) { return map[any]any{} }; return soOut }(), alWrap((550 + d)), 1)
	} else if (alEq(op, alSym("mov-rr")) &&
		(!(soIn == nil)) &&
		alTruthy(fixnump(xavI2(ins))) &&
		alHas(soIn, alWrap((550 + xavI2(ins))))) {
		return alPut(func() any { if (soOut == nil) { return map[any]any{} }; return soOut }(), alWrap((550 + d)), 1)
	} else {
		return soOut
	}
}

// Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS).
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
		561850441793536,
		126100789566636031,
	}
}

// Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
func xavA64SaSumOr(a []any, b []any) []any {
	ta := alAt(a, 7)
	tb := alAt(b, 7)
	ha := (alShr(ta, 51) & 255)
	hb := (alShr(tb, 51) & 255)
	tlo := (((ta & 8589934591) | (tb & 8589934591)) | alWrap(alShl(func() any { if (ha > hb) { return ha }; return hb }(), 51)))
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
		(alAt(a, 8) | alAt(b, 8)),
		(alAt(a, 9) | alAt(b, 9)),
	}
}

// True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`.
func xavA64SaAlu1SpP(op AlSym) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"):
		return true
	default:
		return nil
	}
}

// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
func xavA64SaFailClosed(order []any, sums map[any]any) (map[any]any, int64, int64, XaiIntIntMap, int64) {
	top := xavA64SaTopSum(255)
	return xavListFold(
		func(acc map[any]any, nm any) map[any]any {
			return alNarrow[map[any]any](alPut(acc, nm, top))
		},
		sums,
		order,
	), alAt(top, 0), 1023, alPut(map[any]any{}, -1, 1023), alAt(top, 9)
}

// Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`.
func xavA64SaLdpTcm(op AlSym, r1 int64, r2 int64, b int64, off int64, spOff any, tcm0 int64) int64 {
	t1 := xavA64TcmSetNt5(xavA64TcmSetNt5(tcm0, r1, nil), r2, nil)
	if (alEq(op, alSym("ldp-off")) && alEqual(b, 29) && (!(spOff == nil)) && alHas(spOff, 380)) {
		if (alGet(spOff, 380) == off) {
			return xavA64TcmSetNt5(t1, r1, true)
		} else if (alGet(spOff, 380) == alWrap((off + 8))) {
			return xavA64TcmSetNt5(t1, r2, true)
		} else {
			return t1
		}
	} else {
		return t1
	}
}

// Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
// matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
func xavA64SaFindX1Spill(imap []any, s int64, j int64) int64 {
	if (j < s) {
		return 0
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
			alEqual(xavI1(ins), 1) &&
			alEqual(xavI2(ins), 29) &&
			alTruthy(fixnump(xavI3(ins))) &&
			(xavI3(ins) < 0)) {
			return xavI3(ins)
		} else if (alEq(op, alSym("lbl")) ||
			alEq(op, alSym("bl")) ||
			alEq(op, alSym("blr")) ||
			alEq(op, alSym("b")) ||
			alEq(op, alSym("br")) ||
			alEq(op, alSym("ret"))) {
			return 0
		} else if (!((xavA64GprWriteMask(ins) & 2) == 0)) {
			return 0
		} else {
			return xavA64SaFindX1Spill(imap, s, alWrap((j - 1)))
		}
	}
}

// Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
// probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
func xavA64SaTsinkMask(tr int64) int64 {
	lo := func() any { if (!((tr & 2199023255552) == 0)) { return (alShr(tr, 33) & 255) }; return (tr & 255) }()
	hi := func() any { if (!((tr & 1125899906842624) == 0)) { return alWrap(alShl((alShr(tr, 42) & 255), 8)) }; return (tr & 65280) }()
	hn := alWrap(alShl((alShr(tr, 51) & 255), 51))
	return (lo | (hi | (hn | (tr & 8589869056))))
}

// Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
// the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
func xavA64SaGenericSpoff(op AlSym, ins []any, spOff any, tcm int64, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64) any {
	if (alEq(op, alSym("stp-off")) &&
		alEqual(xavI3(ins), 29) &&
		alTruthy(fixnump(xavI4(ins))) &&
		(xavI4(ins) < 0)) {
		o1 := alWrap((8 * xavI4(ins)))
		o2 := alWrap((o1 + 8))
		r1 := xavI1(ins)
		r2 := xavI2(ins)
		k2 := alAnd(
			fixnump(r2),
			func() any {
				return alAnd(
					xavA64TcmNt5P(tcm, r2),
					func() any {
						return (!((xavA64PGet(r2, p0, p1, p2, p3, p4, p5) & 1024) == 0))
					},
				)
			},
		)
		k1 := alAnd(
			fixnump(r1),
			func() any {
				return alAnd(
					xavA64TcmNt5P(tcm, r1),
					func() any {
						return (!((xavA64PGet(r1, p0, p1, p2, p3, p4, p5) & 1024) == 0))
					},
				)
			},
		)
		if alTruthy(k2) {
			return alPut(func() any { if (spOff == nil) { return map[any]any{} }; return spOff }(), 380, o2)
		} else if alTruthy(k1) {
			return alPut(func() any { if (spOff == nil) { return map[any]any{} }; return spOff }(), 380, o1)
		} else if ((!(spOff == nil)) &&
			alHas(spOff, 380) &&
			((alGet(spOff, 380) == o1) || (alGet(spOff, 380) == o2))) {
			return alDel(spOff, 380)
		} else {
			return spOff
		}
	} else {
		return spOff
	}
}

// True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`).
func xavA64SaStrBaseMarkP(c int64) bool {
	return ((c == -281474976720000) || (c == -281474976710668) || (xavA64XstrBaseLen(c) > 0))
}

// True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base).
func xavA64SaVecBaseMarkP(c int64) bool {
	return (alTruthy(xavA64SaStrBaseMarkP(c)) || alTruthy(xavA64ScloMarkP(c)) || (c == -281474976710669))
}

// True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`).
func xavA64SaRegShiftedP(spOff any, r int64) bool {
	return ((!(spOff == nil)) && (r >= 0) && (r < 30) && (!((alMapGetOr(spOff, 395, 0) & xavBit(r)) == 0)))
}

// Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`).
func xavA64SaShSet(so any, b int64, flag bool) any {
	cur := func() any { if (so == nil) { return 0 }; return alMapGetOr(so, 395, 0) }()
	if ((!alTruthy(flag)) && (cur == 0)) {
		return so
	} else if alTruthy(flag) {
		nv := (cur | xavBit(b))
		if (nv == cur) {
			return so
		} else {
			return alPut(func() any { if (so == nil) { return map[any]any{} }; return so }(), 395, nv)
		}
	} else {
		nv := (cur & (xavBit(b) ^ 8589934591))
		if (nv == cur) {
			return so
		} else if (nv == 0) {
			m := alDel(so, 395)
			if (alLen(m) == 0) {
				return nil
			} else {
				return m
			}
		} else {
			return alPut(so, 395, nv)
		}
	}
}

// Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`.
func xavA64SaShAlu1(op AlSym, d int64, sr any, v int64, soIn any, soOut any) any {
	if ((d < 0) || (d >= 30)) {
		return soOut
	} else if (v == 0) {
		return xavA64SaShSet(soOut, d, nil)
	} else if alEq(op, alSym("mov-rr")) {
		return xavA64SaShSet(soOut, d, alAnd(fixnump(sr), func() any { return xavA64SaRegShiftedP(soIn, sr) }))
	} else {
		return xavA64SaShSet(soOut, d, true)
	}
}

// Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`.
func xavA64SaShAlu2(op AlSym, d int64, s1 any, s2 any, v int64, soIn any, soOut any) any {
	if ((d < 0) || (d >= 30)) {
		return soOut
	} else if (v == 0) {
		return xavA64SaShSet(soOut, d, nil)
	} else if alEq(op, alSym("csel")) {
		return xavA64SaShSet(
			soOut,
			d,
			alOr(
				alAnd(fixnump(s1), func() any { return xavA64SaRegShiftedP(soIn, s1) }),
				func() any {
					return alAnd(fixnump(s2), func() any { return xavA64SaRegShiftedP(soIn, s2) })
				},
			),
		)
	} else {
		return xavA64SaShSet(soOut, d, true)
	}
}

// Track shifted-pointer state in `so-out[395]` across `movk d imm hw`.
func xavA64SaShMovk(d any, soOut any, p0 int64, p1 int64, p2 int64, p3 int64, p4 int64, p5 int64) any {
	if (alTruthy(fixnump(d)) &&
		(d >= 0) &&
		(d < 30) &&
		(!(xavA64PGet(d, p0, p1, p2, p3, p4, p5) == 0))) {
		return xavA64SaShSet(soOut, d, true)
	} else {
		return soOut
	}
}

// Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`).
// local
func xavA64SaShMarkSpan(so any, w int64, hi int64) any {
	if ((w >= hi) || (w >= 0) || (w < -1000)) {
		return so
	} else {
		return xavA64SaShMarkSpan(alPut(so, alWrap((8000 + w)), 1), alWrap((w + 8)), hi)
	}
}

// Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
// Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
func xavA64SaShStore(op AlSym, ins []any, spRel int64, spm int64, tcm int64, soIn any, soOut any) any {
	sh := func() any { if (soIn == nil) { return 0 }; return alMapGetOr(soIn, 395, 0) }()
	fpSt := alOr(
		xavA64FpStoreOpP(op),
		func() any {
			return (alEq(op, alSym("str-rd")) || alEq(op, alSym("str-rs")) || alEq(op, alSym("str-rq")))
		},
	)
	r1 := func() any { if alTruthy(fpSt) { return -1 }; return xavI1(ins) }()
	r2 := func() any {
		if (alEq(op, alSym("stp-off")) ||
			alEq(op, alSym("stp-pre")) ||
			alTruthy(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
					return true
				default:
					return nil
				}
			}())) {
			return xavI2(ins)
		} else {
			return -1
		}
	}()
	h1 := alOr(
		fpSt,
		func() any {
			return alAnd(
				fixnump(r1),
				func() any {
					return ((r1 >= 0) && (r1 < 30) && (!((sh & xavBit(r1)) == 0)))
				},
			)
		},
	)
	h2 := alOr(
		fpSt,
		func() any {
			return alAnd(
				fixnump(r2),
				func() any {
					return ((r2 >= 0) && (r2 < 30) && (!((sh & xavBit(r2)) == 0)))
				},
			)
		},
	)
	if (!(alTruthy(h1) || alTruthy(h2))) {
		return soOut
	} else {
		db := xavA64DynStoreBase(ins)
		if (db >= 0) {
			di := xavA64DynIndex(ins)
			spHit := ((db == 29) ||
				(db == 31) ||
				((db >= 0) && (db < 31) && (!((spm & xavBit(db)) == 0))) ||
				(di == 29) ||
				(di == 31) ||
				((di >= 0) && (di < 31) && (!((spm & xavBit(di)) == 0))))
			tcHit := ((db == 28) ||
				((db >= 0) && (db < 31) && (!((tcm & xavBit(db)) == 0))) ||
				(di == 28) ||
				((di >= 0) && (di < 31) && (!((tcm & xavBit(di)) == 0))))
			s1 := func() any { if alTruthy(spHit) { return xavA64SaShSet(soOut, 31, true) }; return soOut }()
			if alTruthy(tcHit) {
				return xavA64SaShSet(s1, 30, true)
			} else {
				return s1
			}
		} else {
			isSt, base, lo, hi := xavA64StoreSpan(ins)
			if (!alTruthy(isSt)) {
				return soOut
			} else {
				hasX := ((base == 29) || ((base == 31) && (spRel <= 0)) || ((!(soIn == nil)) && alHas(soIn, base)))
				xlo := func() any {
					if (base == 29) {
						return lo
					} else if (base == 31) {
						return alWrap((spRel + lo))
					} else if alTruthy(hasX) {
						return alWrap((alGet(soIn, base) + lo))
					} else {
						return 0
					}
				}()
				xhi := alWrap((xlo + alWrap((hi - lo))))
				w0 := (xlo & -8)
				if (alTruthy(hasX) && (xlo < 0) && (w0 >= -1000) && (xhi <= 0)) {
					s0 := xavA64SaShSet(soOut, 32, true)
					if ((!alTruthy(fpSt)) &&
						(alEq(op, alSym("stp-off")) || alEq(op, alSym("stp-pre"))) &&
						((xlo & 7) == 0)) {
						s1 := func() any { if alTruthy(h1) { return alPut(s0, alWrap((8000 + xlo)), 1) }; return s0 }()
						if (alTruthy(h2) && (alWrap((xlo + 8)) < 0)) {
							return alPut(s1, alWrap((8008 + xlo)), 1)
						} else {
							return s1
						}
					} else {
						s1 := xavA64SaShMarkSpan(s0, w0, xhi)
						if ((xlo & 7) == 0) {
							return s1
						} else {
							return alPut(s1, alWrap((8000 + xlo)), 1)
						}
					}
				} else if (alTruthy(hasX) ||
					(base == 31) ||
					((base >= 0) && (base < 31) && (!((spm & xavBit(base)) == 0)))) {
					return xavA64SaShSet(soOut, 31, true)
				} else if ((base == 28) || ((base >= 0) && (base < 31) && (!((tcm & xavBit(base)) == 0)))) {
					return xavA64SaShSet(soOut, 30, true)
				} else {
					return soOut
				}
			}
		}
	}
}

// Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero.
// local
func xavA64SaShGenLoop(w30 int64, nv []any, so any) any {
	if (w30 == 0) {
		return so
	} else {
		r := xavA64FirstBit(w30, 0)
		v := xavA64PGet(r, alAt(nv, 0), alAt(nv, 1), alAt(nv, 2), alAt(nv, 3), alAt(nv, 4), alAt(nv, 5))
		return xavA64SaShGenLoop(
			(w30 & alWrap((w30 - 1))),
			nv,
			func() any { if (v == 0) { return so }; return xavA64SaShSet(so, r, true) }(),
		)
	}
}

// Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`.
func xavA64SaBlkGenPost(op AlSym, ins []any, imap []any, i int64, isRo bool, spOff any, spRel int64, nv []any, st1 int64, tr1 int64, pk int64, vb0 int64, x0k int64, acc []any) (any, any, any) {
	stM := ((st1 & 1023) | func() any { if ((st1 & 2048) == 0) { return 0 }; return 512 }())
	trM := func() any { if ((st1 & 2048) == 0) { return tr1 }; return (tr1 | 4294967296) }()
	acc0a := func() any { if (pk == 2) { return xavA64SaOcRecord(acc, 1, vb0) }; return acc }()
	acc0 := func() any { if (stM == 0) { return acc0a }; return alPut(acc0a, 5, (alAt(acc0a, 5) | stM)) }()
	acc1 := func() any { if (trM == 0) { return acc0 }; return alPut(acc0, 7, xavA64SaTrOr(alAt(acc0, 7), trM)) }()
	so0 := xavA64SaStepU8idx(
		op,
		ins,
		spOff,
		func() any { if alTruthy(isRo) { return xavA64SaStepRoUbnd(op, ins, imap, i, spOff, alAt(nv, 15)) }; return alAt(nv, 15) }(),
	)
	so1 := xavA64SaShGeneric(op, ins, spRel, alAt(nv, 9), alAt(nv, 10), spOff, so0, nv)
	xk1 := func() any { if ((xavA64GprWriteMask(ins) & 1) == 0) { return x0k }; return -281474976710657 }()
	return so1, acc1, xk1
}

// Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.).
func xavA64SaShGeneric(op AlSym, ins []any, spRel int64, spm int64, tcm int64, soIn any, soOut any, nv []any) any {
	s1 := xavA64SaShStore(op, ins, spRel, spm, tcm, soIn, soOut)
	w30 := (xavA64GprWriteMask(ins) & 1073741823)
	if (w30 == 0) {
		return s1
	} else {
		return xavA64SaShGenLoop(w30, nv, s1)
	}
}

// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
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

// Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
// per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
// and heap loads always mark `d` shifted.
func xavA64SaShLoadMem(d any, rb any, off int64, v int64, spRel int64, spm int64, tcm int64, soIn any, soOut any) any {
	if ((!alTruthy(fixnump(d))) || (d < 0) || (d >= 30) || (v == 0)) {
		return soOut
	} else {
		sh := func() any { if (soIn == nil) { return 0 }; return alMapGetOr(soIn, 395, 0) }()
		hasX := alOr(
			alEqual(rb, 29),
			func() any {
				return alOr(
					(alEqual(rb, 31) && (spRel <= 0)),
					func() any {
						return alAnd(
							(!(soIn == nil)),
							func() any {
								return alAnd(fixnump(rb), func() any { return alHas(soIn, rb) })
							},
						)
					},
				)
			},
		)
		if alTruthy(hasX) {
			xlo := func() any {
				if alEqual(rb, 29) {
					return off
				} else if alEqual(rb, 31) {
					return alWrap((spRel + off))
				} else {
					return alWrap((alGet(soIn, rb) + off))
				}
			}()
			w0 := (xlo & -8)
			if ((!((sh & 2147483648) == 0)) ||
				((!(soIn == nil)) &&
					(((xlo < 0) && (xlo >= -1000) && alHas(soIn, alWrap((8000 + xlo)))) ||
						((w0 < 0) && (w0 >= -1000) && alHas(soIn, alWrap((8000 + w0)))) ||
						((!((xlo & 7) == 0)) &&
							(alWrap((w0 + 8)) < 0) &&
							(alWrap((w0 + 8)) >= -1000) &&
							alHas(soIn, alWrap((8008 + w0))))))) {
				return xavA64SaShSet(soOut, d, true)
			} else {
				return soOut
			}
		} else if (alEqual(rb, 31) ||
			(alTruthy(fixnump(rb)) && (rb >= 0) && (rb < 31) && (!((spm & xavBit(rb)) == 0)))) {
			if (!((sh & 6442450944) == 0)) {
				return xavA64SaShSet(soOut, d, true)
			} else {
				return soOut
			}
		} else if (alEqual(rb, 28) ||
			(alTruthy(fixnump(rb)) && (rb >= 0) && (rb < 31) && (!((tcm & xavBit(rb)) == 0)))) {
			if (!((sh & 1073741824) == 0)) {
				return xavA64SaShSet(soOut, d, true)
			} else {
				return soOut
			}
		} else {
			return xavA64SaShSet(soOut, d, true)
		}
	}
}

// Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance.
// local
func xavA64SaRetShLoop(r int64, retM int64, sh int64, p0 int64, p1 int64, acc int64) int64 {
	if (r >= 8) {
		return acc
	} else {
		rb := xavBit(r)
		hit := ((!((retM & rb) == 0)) && (!((sh & rb) == 0)) && (!(xavA64PGet(r, p0, p1, 0, 0, 0, 0) == 0)))
		return xavA64SaRetShLoop(
			alWrap((r + 1)),
			retM,
			sh,
			p0,
			p1,
			func() any { if alTruthy(hit) { return (acc | rb) }; return acc }(),
		)
	}
}

// Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction.
func xavA64SaRetShBits(p0 int64, p1 int64, tc any, spOff any, retM int64) int64 {
	sh := func() any { if (spOff == nil) { return 0 }; return alMapGetOr(spOff, 395, 0) }()
	if (sh == 0) {
		return 0
	} else {
		g := xavA64SaRetShLoop(0, retM, sh, p0, p1, 0)
		tcb := func() any { if ((!((sh & 1073741824) == 0)) && (!(xavA64SaTcOut(tc) == 0))) { return 256 }; return 0 }()
		return alWrap(alShl((g | tcb), 40))
	}
}

// OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`).
func xavA64SaAccSh(acc []any, bits int64) []any {
	if (bits == 0) {
		return acc
	} else {
		return alNarrow[[]any](alPut(acc, 8, (alAt(acc, 8) | bits)))
	}
}

// Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input.
// local
func xavA64SaCallRetShLoop(r int64, rsh int64, shIn int64, g0 int64, g1 int64, np0 int64, np1 int64, acc int64) int64 {
	if (r >= 8) {
		return acc
	} else {
		rb := xavBit(r)
		npr := xavA64PGet(r, np0, np1, 0, 0, 0, 0)
		hit := alAnd(
			(!(npr == 0)),
			func() any {
				return alOr(
					(!((rsh & rb) == 0)),
					func() any {
						return func() any {
							dep := func() any { if (r < 5) { return (alShr(g0, alWrap((r * 10))) & 1023) }; return (alShr(g1, alWrap((alWrap((r - 5)) * 10))) & 1023) }()
							return (!((dep & shIn) == 0))
						}()
					},
				)
			},
		)
		return xavA64SaCallRetShLoop(
			alWrap((r + 1)),
			rsh,
			shIn,
			g0,
			g1,
			np0,
			np1,
			func() any { if alTruthy(hit) { return (acc | rb) }; return acc }(),
		)
	}
}

// Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call.
func xavA64SaCallRetSh(sv any, rtPm int64, spOff any, np0 int64, np1 int64, ntc any) int64 {
	if (!vecp(sv)) {
		if ((!(rtPm == 0)) && (!((np0 & 4095) == 0))) {
			return 1
		} else {
			return 0
		}
	} else {
		sh0 := func() any { if (spOff == nil) { return 0 }; return alMapGetOr(spOff, 395, 0) }()
		shIn := ((sh0 & 255) | func() any { if ((sh0 & 1073741824) == 0) { return 0 }; return 768 }())
		rsh := func() any { if (alLen(sv) >= 9) { return (alShr(alAt(sv, 8), 40) & 511) }; return 0 }()
		if ((rsh == 0) && (shIn == 0)) {
			return 0
		} else {
			g := xavA64SaCallRetShLoop(0, rsh, shIn, alAt(sv, 1), alAt(sv, 2), np0, np1, 0)
			tcoDep := (alShr(alAt(sv, 5), 10) & 1023)
			tcb := func() any { if ((!(xavA64SaTcOut(ntc) == 0)) && ((!((rsh & 256) == 0)) || (!((tcoDep & shIn) == 0)))) { return 256 }; return 0 }()
			return (g | tcb)
		}
	}
}

// Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30).
func xavA64SaShApplyCall(so any, outSh int64) any {
	if (outSh == 0) {
		return so
	} else {
		m := ((outSh & 255) | func() any { if ((outSh & 256) == 0) { return 0 }; return 1073741824 }())
		cur := func() any { if (so == nil) { return 0 }; return alMapGetOr(so, 395, 0) }()
		nv := (cur | m)
		if (nv == cur) {
			return so
		} else {
			return alPut(func() any { if (so == nil) { return map[any]any{} }; return so }(), 395, nv)
		}
	}
}

// Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
// Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
func xavA64SaStrLenLdK(op AlSym, off int64, rb any, v0 int64, xlens XaiStrIntMap, spm int64, tcm int64, spOff any, imap []any, idx int64) int64 {
	if (!(alEq(op, alSym("ldur-x")) &&
		alTruthy(fixnump(rb)) &&
		(rb >= 0) &&
		(rb < 28) &&
		(((spm | tcm) & xavBit(rb)) == 0) &&
		((spOff == nil) || (!(alHas(spOff, rb)))) &&
		(!(alTruthy(xavA64SaRegShiftedP(spOff, rb)))))) {
		return 0
	} else {
		genP := (!((v0 & 1024) == 0))
		bc := func() any { if (spOff == nil) { return 0 }; return alMapGetOr(spOff, alWrap((300 + rb)), 0) }()
		if ((off == 6) && (alLen(xlens) > 0) && ((!alTruthy(genP)) || alTruthy(xavA64SaStrBaseMarkP(bc)))) {
			return 1
		} else if ((off == 3) &&
			(idx > 5) &&
			alTruthy(xavA64SaVecLenGuardP(
				imap,
				alWrap((idx - 1)),
				func() any { if (alWrap((idx - 24)) > 0) { return alWrap((idx - 24)) }; return 0 }(),
				rb,
				nil,
			)) &&
			((!alTruthy(genP)) || alTruthy(xavA64SaVecBaseMarkP(bc)))) {
			return 2
		} else {
			return 0
		}
	}
}

// Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`.
func xavA64SaOcRecord(acc []any, ocK int64, v0 int64) []any {
	p := (v0 & 1023)
	if ((ocK == 0) || (p == 0)) {
		return acc
	} else {
		bits := func() any { if (ocK == 1) { return p }; return alWrap(alShl(p, 10)) }()
		return alNarrow[[]any](alPut(acc, 8, (alAt(acc, 8) | bits)))
	}
}

// Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7).
func xavA64SaSumP10Union(w0 int64, w1 int64) int64 {
	a := ((w0 & 1023) | ((alShr(w0, 10) & 1023) | ((alShr(w0, 20) & 1023) | ((alShr(w0, 30) & 1023) | (alShr(w0, 40) & 1023)))))
	b := ((w1 & 1023) | ((alShr(w1, 10) & 1023) | (alShr(w1, 20) & 1023)))
	return (a | b)
}

// Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return.
func xavA64SaFinalizeOc(res []any, rno []any) []any {
	oc0 := alAt(res, 8)
	ocS := (oc0 & 1023)
	ocV := (alShr(oc0, 10) & 1023)
	ocAll := (ocS | ocV)
	rsh := (oc0 & 561850441793536)
	ocWr := ((alAt(rno, 5) & 1023) & ocAll)
	retG := xavA64SaSumP10Union(alAt(rno, 1), alAt(rno, 2))
	retF := (xavA64SaSumP10Union(alAt(rno, 3), alAt(rno, 4)) | (alShr(alAt(rno, 5), 20) & 1023))
	retTc := (alShr(alAt(rno, 5), 10) & 1023)
	ocRet := ((retG | (retF | retTc)) & ocAll)
	keep := (ocWr | ocRet)
	rfp := func() any { if ((retF & ocAll) == 0) { return 0 }; return 562949953421312 }()
	rtc := func() any { if ((retTc & ocAll) == 0) { return 0 }; return 1125899906842624 }()
	oc1 := ((ocS & keep) | (alWrap(alShl((ocV & keep), 10)) | (alWrap(alShl(ocWr, 20)) | (alWrap(alShl(ocRet, 30)) | (rsh | (rfp | rtc))))))
	if (oc1 == oc0) {
		return res
	} else {
		return alNarrow[[]any](alPut(res, 8, oc1))
	}
}

// Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`.
// local
func xavA64SaCallOcLoop(k int64, ocS int64, ocV int64, ocWr int64, ocRet int64, p0 int64, p1 int64, spOff any, noOc bool, bwr int64, bret int64, ns int64, nv int64) (int64, int64, int64, int64) {
	if (k >= 8) {
		return bwr, bret, ns, nv
	} else {
		kb := xavBit(k)
		inS := (!((ocS & kb) == 0))
		inV := (!((ocV & kb) == 0))
		inWr := (!((ocWr & kb) == 0))
		inRet := (!((ocRet & kb) == 0))
		if (!((alTruthy(inS) || alTruthy(inV)) && (alTruthy(inWr) || alTruthy(inRet)))) {
			return xavA64SaCallOcLoop(
				alWrap((k + 1)),
				ocS,
				ocV,
				ocWr,
				ocRet,
				p0,
				p1,
				spOff,
				noOc,
				bwr,
				bret,
				ns,
				nv,
			)
		} else {
			pk := xavA64PGet(k, p0, p1, 0, 0, 0, 0)
			p10 := (pk & 1023)
			genP := (!((pk & 1024) == 0))
			ck := func() any { if (spOff == nil) { return 0 }; return alMapGetOr(spOff, alWrap((300 + k)), 0) }()
			genBad := alAnd(
				genP,
				func() any {
					return alOr(
						alAnd(inS, func() any { return (!alTruthy(xavA64SaStrBaseMarkP(ck))) }),
						func() any {
							return alAnd(inV, func() any { return (!alTruthy(xavA64SaVecBaseMarkP(ck))) })
						},
					)
				},
			)
			shP := alAnd(
				(!(p10 == 0)),
				func() any {
					return alOr(noOc, func() any { return xavA64SaRegShiftedP(spOff, k) })
				},
			)
			bk := (func() any { if alTruthy(genBad) { return 1024 }; return 0 }() | func() any { if alTruthy(shP) { return p10 }; return 0 }())
			bwr1 := func() any { if alTruthy(inWr) { return (bwr | (bk & 1023)) }; return bwr }()
			bret1 := func() any { if alTruthy(inRet) { return (bret | bk) }; return bret }()
			ns1 := func() any { if ((!alTruthy(noOc)) && alTruthy(inS) && (!alTruthy(shP))) { return (ns | p10) }; return ns }()
			nv1 := func() any { if ((!alTruthy(noOc)) && alTruthy(inV) && (!alTruthy(shP))) { return (nv | p10) }; return nv }()
			return xavA64SaCallOcLoop(
				alWrap((k + 1)),
				ocS,
				ocV,
				ocWr,
				ocRet,
				p0,
				p1,
				spOff,
				noOc,
				bwr1,
				bret1,
				ns1,
				nv1,
			)
		}
	}
}

// Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`.
func xavA64SaCallOc(sv any, p0 int64, p1 int64, fp0 int64, fp1 int64, fph int64, tc any, spOff any, np0 int64, np1 int64, nfp0 int64, nfp1 int64, ntc any, noOc bool, acc []any) (int64, int64, int64, int64, *struct{ Head XaiIntIntMap; Tail int64 }, []any) {
	if (!(vecp(sv) && (alLen(sv) >= 9) && (!((alAt(sv, 8) & 1048575) == 0)))) {
		return np0, np1, nfp0, nfp1, ntc, acc
	} else {
		oc := alAt(sv, 8)
		ocS := (oc & 1023)
		ocV := (alShr(oc, 10) & 1023)
		ocWr := (alShr(oc, 20) & 1023)
		ocRet := (alShr(oc, 30) & 1023)
		ocEff := (ocWr | ocRet)
		if (ocEff == 0) {
			return np0, np1, nfp0, nfp1, ntc, acc
		} else {
			bwr0, bret0, ns0, nv0 := xavA64SaCallOcLoop(0, ocS, ocV, ocWr, ocRet, p0, p1, spOff, noOc, 0, 0, 0, 0)
			fpIn := func() any { if ((!((ocEff & 256) == 0)) && ((!(fp0 == 0)) || (!(fp1 == 0)) || (!(fph == 0)))) { return xavA64FpCallerUnion(fp0, fp1, fph) }; return 0 }()
			tcIn := func() any { if (!((ocEff & 512) == 0)) { return xavA64SaTcOut(tc) }; return 0 }()
			tcP10 := (tcIn & 1023)
			tcSh := alAnd(
				(!(tcP10 == 0)),
				func() any {
					return alOr(
						noOc,
						func() any {
							return ((!(spOff == nil)) && (!((alMapGetOr(spOff, 395, 0) & 1073741824) == 0)))
						},
					)
				},
			)
			tcBad := ((tcIn & 1024) | func() any { if alTruthy(tcSh) { return tcP10 }; return 0 }())
			ns := func() any { if ((!alTruthy(noOc)) && (!alTruthy(tcSh)) && (!((ocS & 512) == 0))) { return (ns0 | tcP10) }; return ns0 }()
			nv := func() any { if ((!alTruthy(noOc)) && (!alTruthy(tcSh)) && (!((ocV & 512) == 0))) { return (nv0 | tcP10) }; return nv0 }()
			bwr := (bwr0 | (func() any { if ((ocWr & 256) == 0) { return 0 }; return (fpIn & 1023) }() | func() any { if ((ocWr & 512) == 0) { return 0 }; return (tcBad & 1023) }()))
			bret := (bret0 | (func() any { if ((ocRet & 256) == 0) { return 0 }; return fpIn }() | func() any { if ((ocRet & 512) == 0) { return 0 }; return tcBad }()))
			p5 := func() any { if (bret == 0) { return 0 }; return (bret | (alWrap(alShl(bret, 12)) | (alWrap(alShl(bret, 24)) | (alWrap(alShl(bret, 36)) | alWrap(alShl(bret, 48)))))) }()
			p3 := func() any { if (bret == 0) { return 0 }; return (bret | (alWrap(alShl(bret, 12)) | alWrap(alShl(bret, 24)))) }()
			t0 := func() any { if (bret == 0) { return np0 }; return (np0 | p5) }()
			t1 := func() any { if (bret == 0) { return np1 }; return (np1 | p3) }()
			tfp0 := func() any { if ((!(bret == 0)) && (!((oc & 562949953421312) == 0))) { return (nfp0 | p5) }; return nfp0 }()
			tfp1 := func() any { if ((!(bret == 0)) && (!((oc & 562949953421312) == 0))) { return (nfp1 | p3) }; return nfp1 }()
			ttc := func() any { if ((!(bret == 0)) && (!((oc & 1125899906842624) == 0))) { return xavA64SaTcOrUnk(ntc, bret) }; return ntc }()
			acc0 := func() any { if (bwr == 0) { return acc }; return alPut(acc, 5, (alAt(acc, 5) | bwr)) }()
			noc := func() any { if alTruthy(noOc) { return 0 }; return (ns | alWrap(alShl(nv, 10))) }()
			acc1 := func() any { if (noc == 0) { return acc0 }; return alPut(acc0, 8, (alAt(acc0, 8) | noc)) }()
			return t0, t1, tfp0, tfp1, ttc, acc1
		}
	}
}

// Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass.
// local
func xavA64SaOcBadLoop(k int64, sa8 int64, ocS int64, ocV int64, consts XaiIntIntMap, bad int64) int64 {
	if (k >= 8) {
		return bad
	} else {
		kb := xavBit(k)
		if ((sa8 & kb) == 0) {
			return xavA64SaOcBadLoop(alWrap((k + 1)), sa8, ocS, ocV, consts, bad)
		} else {
			ck := alMapGetOr(consts, k, 0)
			fail := (((!((ocS & kb) == 0)) && (!alTruthy(xavA64SaStrBaseMarkP(ck)))) ||
				((!((ocV & kb) == 0)) && (!alTruthy(xavA64SaVecBaseMarkP(ck)))))
			return xavA64SaOcBadLoop(
				alWrap((k + 1)),
				sa8,
				ocS,
				ocV,
				consts,
				func() any { if alTruthy(fail) { return (bad | kb) }; return bad }(),
			)
		}
	}
}

// Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`).
func xavA64SaOcBadMask(sv any, st []any, sa8 int64, fsa int64, tcin int64) int64 {
	if (!(vecp(sv) && (alLen(sv) >= 9) && (!((alAt(sv, 8) & 1048575) == 0)))) {
		return 0
	} else {
		oc := alAt(sv, 8)
		ocS := (oc & 1023)
		ocV := (alShr(oc, 10) & 1023)
		ocAll := (ocS | ocV)
		b0 := xavA64SaOcBadLoop(0, sa8, ocS, ocV, alAt(st, 13), 0)
		b1 := func() any { if ((!(fsa == 0)) && (!((ocAll & 256) == 0))) { return (b0 | 256) }; return b0 }()
		if ((!(tcin == 0)) && (!((ocAll & 512) == 0))) {
			return (b1 | 512)
		} else {
			return b1
		}
	}
}

// Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`.
func xavA64SaOcHit(sv any, st []any, sa8 int64, fsa int64, tcinOc int64, hit0 int64) int64 {
	if (!(hit0 == 0)) {
		return hit0
	} else {
		ocW := func() any { if (vecp(sv) && (alLen(sv) >= 9)) { return (alShr(alAt(sv, 8), 20) & 1023) }; return 0 }()
		if (ocW == 0) {
			return 0
		} else {
			return (xavA64SaOcBadMask(sv, st, sa8, fsa, tcinOc) & ocW)
		}
	}
}

// Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`.
func xavA64SaOcPack(sv any, st []any, sa8 int64, fsa int64, tcin int64, pack int64) int64 {
	if (!(vecp(sv) && (alLen(sv) >= 9))) {
		return pack
	} else {
		oc := alAt(sv, 8)
		ocRet := (alShr(oc, 30) & 1023)
		if (ocRet == 0) {
			return pack
		} else {
			tcin1 := func() any { if ((!((ocRet & 512) == 0)) && alTruthy(xavA64TcfHasSaP(alAt(st, 24)))) { return 512 }; return tcin }()
			if ((xavA64SaOcBadMask(sv, st, sa8, fsa, tcin1) & ocRet) == 0) {
				return pack
			} else {
				fpB := func() any { if ((oc & 562949953421312) == 0) { return 0 }; return alWrap(alShl(4294902015, 8)) }()
				tcB := func() any { if ((oc & 1125899906842624) == 0) { return 0 }; return 1099511627776 }()
				return ((pack & 1152914907537080319) | (255 | (fpB | tcB)))
			}
		}
	}
}

// Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store.
func xavA64SaOcAtakenStin(nv []any) int64 {
	if (alLen(nv) >= 9) {
		return (alShr(alAt(nv, 8), 20) & 1023)
	} else {
		return 0
	}
}

// Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
// whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
// local
func xavA64MergeOcLoop(m int64, saa int64, sab int64, ca XaiIntIntMap, cb XaiIntIntMap, acc XaiIntIntMap) XaiIntIntMap {
	if (m == 0) {
		return acc
	} else {
		r := xavA64FirstBit(m, 0)
		m1 := (m & alWrap((m - 1)))
		if alHas(acc, r) {
			return xavA64MergeOcLoop(m1, saa, sab, ca, cb, acc)
		} else {
			rb := xavBit(r)
			ac := ((saa & rb) == 0)
			bc := ((sab & rb) == 0)
			va := alMapGetOr(ca, r, 0)
			vb := alMapGetOr(cb, r, 0)
			nv := func() any {
				if ((alTruthy(ac) || alTruthy(xavA64SaStrBaseMarkP(va))) &&
					(alTruthy(bc) || alTruthy(xavA64SaStrBaseMarkP(vb)))) {
					return -281474976720000
				} else if ((alTruthy(ac) || alTruthy(xavA64SaVecBaseMarkP(va))) &&
					(alTruthy(bc) || alTruthy(xavA64SaVecBaseMarkP(vb)))) {
					return -281474976710669
				} else {
					return 0
				}
			}()
			return xavA64MergeOcLoop(
				m1,
				saa,
				sab,
				ca,
				cb,
				func() any { if (nv == 0) { return acc }; return alPut(acc, r, nv) }(),
			)
		}
	}
}

// Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers.
func xavA64MergeOcConsts(c XaiIntIntMap, ca XaiIntIntMap, cb XaiIntIntMap, saA int64, saB int64) XaiIntIntMap {
	saa := ((saA & 1073741823) | alShr(saA, 30))
	sab := ((saB & 1073741823) | alShr(saB, 30))
	m := (saa | sab)
	if (m == 0) {
		return c
	} else {
		return xavA64MergeOcLoop(m, saa, sab, ca, cb, c)
	}
}

// Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return.
func xavA64SaOcAtakenGen(nv []any) int64 {
	oc := func() any { if (alLen(nv) >= 9) { return alAt(nv, 8) }; return 0 }()
	ocRet := (alShr(oc, 30) & 1023)
	if (ocRet == 0) {
		return 0
	} else {
		return (255 | (func() any { if ((oc & 562949953421312) == 0) { return 0 }; return alWrap(alShl(4294902015, 8)) }() | func() any { if ((oc & 1125899906842624) == 0) { return 0 }; return 1099511627776 }()))
	}
}

// Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`.
// local
func xavA64BcsBceFindLbl(imap []any, j int64, lim int64, didx int64) (any, any) {
	if (j < lim) {
		return -1, nil
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			return j, xavI1(ins)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bl"), alSym("blr"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return -1, nil
		} else if (!((xavA64GprWriteMask(ins) & xavBit(didx)) == 0)) {
			return -1, nil
		} else {
			return xavA64BcsBceFindLbl(imap, alWrap((j - 1)), lim, didx)
		}
	}
}

// True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
// (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
// local
func xavA64BcsFrameEscP(imap []any, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		vrm := xavA64GprValReadMask(ins)
		if ((vrm & 2684354560) == 0) {
			return xavA64BcsFrameEscP(imap, alWrap((i + 1)), n)
		} else {
			safe := alOr(
				(alEq(op, alSym("stp-pre")) &&
					alEqual(xavI1(ins), 29) &&
					alEqual(xavI2(ins), 30) &&
					alEqual(xavI3(ins), 31) &&
					(alWrap((i + 1)) < n) &&
					alEqual(alAt(imap, alWrap((i + 1))), []any{alSym("mov-rr"), 29, 31})),
				func() any {
					return alOr(
						alEqual(ins, []any{alSym("mov-rr"), 29, 31}),
						func() any {
							return alOr(
								alEqual(ins, []any{alSym("mov-rr"), 31, 29}),
								func() any {
									return alOr(
										alAnd(
											func() any {
												__xar_case_k := op
												switch __xar_case_k {
												case alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"):
													return true
												default:
													return nil
												}
											}(),
											func() any {
												return (alEqual(xavI1(ins), 31) && alEqual(xavI2(ins), 31))
											},
										),
										func() any {
											return alOr(
												func() any {
													__xar_case_k := op
													switch __xar_case_k {
													case alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-i"), alSym("cmp-i12"), alSym("cmn-i"), alSym("cmn-i12"), alSym("ccmp-i"), alSym("tst-r"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("tst-bm"), alSym("tst-bm0"):
														return true
													default:
														return nil
													}
												}(),
												func() any {
													return alAnd(
														alEq(op, alSym("mov-rr")),
														func() any {
															return alAnd(
																alEqual(xavI2(ins), 31),
																func() any {
																	return alAnd(
																		(alWrap((i + 1)) < n),
																		func() any {
																			return alAnd(
																				alEq(alHead(alAt(imap, alWrap((i + 1)))), alSym("bl")),
																				func() any {
																					return xavA64TrapLblP(xavI1(alAt(imap, alWrap((i + 1)))))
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
			if alTruthy(safe) {
				return xavA64BcsFrameEscP(imap, alWrap((i + 1)), n)
			} else {
				return true
			}
		}
	}
}

// True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store).
// local
func xavA64BcsSlotClobP(ins []any, off int64) bool {
	if (!((xavA64GprWriteMask(ins) & 536870912) == 0)) {
		return true
	} else {
		db := xavA64DynStoreBase(ins)
		if (db >= 0) {
			return ((db == 29) || (db == 31))
		} else {
			isSt, base, lo, hi := xavA64StoreSpan(ins)
			return (alTruthy(isSt) && ((base == 31) || ((base == 29) && (lo < alWrap((off + 8))) && (hi > off))))
		}
	}
}

// True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`).
// local
func xavA64BcsBceRstrOkP(ins []any, rstr int64, ssl int64) bool {
	op := alHead(ins)
	return ((!(alEq(op, alSym("br")))) &&
		(!(alEq(op, alSym("blr")))) &&
		alTruthy(func() any { if (ssl < 0) { return (!(alTruthy(xavA64BcsSlotClobP(ins, ssl)))) }; return ((xavA64GprWriteMask(ins) & xavBit(rstr)) == 0) }()))
}

// True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`.
// local
func xavA64BcsBceInRangesP(p int64, ranges []any) bool {
	if (ranges == nil) {
		return nil
	} else if ((p >= alHead(alHead(ranges))) && (p < alTail(alHead(ranges)))) {
		return true
	} else {
		return xavA64BcsBceInRangesP(p, alTail(ranges))
	}
}

// Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry).
// local
func xavA64BcsBceLblClosedP(imap []any, i int64, n int64, lbl any, ranges []any, l2b XaiStrIntMap, indBlks AlPair) bool {
	if ((i == 0) && alTruthy(xavA64BcsIndHitP(imap, alStr(xavLblKey(lbl)), l2b, indBlks))) {
		return nil
	} else if (i >= n) {
		return true
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		tg := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"):
				return xavI1(ins)
			case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"):
				return xavI2(ins)
			case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
				return xavI3(ins)
			default:
				return nil
			}
		}()
		if ((!(tg == nil)) && alEqual(tg, lbl) && (!(alTruthy(xavA64BcsBceInRangesP(i, ranges))))) {
			return nil
		} else {
			return xavA64BcsBceLblClosedP(imap, alWrap((i + 1)), n, lbl, ranges, l2b, indBlks)
		}
	}
}

// Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
// call, branch, or intervening write to `rstr` or `oreg`.
// local
func xavA64BcsBceMovOregP(imap []any, j int64, lim int64, rstr int64, oreg int64) bool {
	if (j < lim) {
		return nil
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if alEqual(ins, []any{alSym("mov-rr"), rstr, oreg}) {
			return true
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("bl"), alSym("blr"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if (!((xavA64GprWriteMask(ins) & (xavBit(rstr) | xavBit(oreg))) == 0)) {
			return nil
		} else {
			return xavA64BcsBceMovOregP(imap, alWrap((j - 1)), lim, rstr, oreg)
		}
	}
}

// Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
// `[x29 + off]`, returning the save index or `-1`.
// local
func xavA64BcsBceFindSave(imap []any, j int64, lim int64, ivT int64, off int64, rstr int64, ssl int64) int64 {
	if (j < lim) {
		return -1
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if (!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))) {
			return -1
		} else if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
			alEqual(xavI2(ins), 29) &&
			alEqual(xavI3(ins), off)) {
			if alEqual(xavI1(ins), ivT) {
				return j
			} else {
				return -1
			}
		} else if (alEq(op, alSym("stp-off")) && alEqual(xavI3(ins), 29) && alTruthy(fixnump(xavI4(ins)))) {
			o0 := alWrap((8 * xavI4(ins)))
			if (o0 == off) {
				if alEqual(xavI1(ins), ivT) {
					return j
				} else {
					return -1
				}
			} else if (alWrap((o0 + 8)) == off) {
				if alEqual(xavI2(ins), ivT) {
					return j
				} else {
					return -1
				}
			} else {
				return xavA64BcsBceFindSave(imap, alWrap((j - 1)), lim, ivT, off, rstr, ssl)
			}
		} else if alTruthy(xavA64BcsSlotClobP(ins, off)) {
			return -1
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return -1
		} else {
			return xavA64BcsBceFindSave(imap, alWrap((j - 1)), lim, ivT, off, rstr, ssl)
		}
	}
}

// Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
// fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
// local
func xavA64BcsBceColdPrefix(imap []any, j int64, lim int64, ivT int64, rstr int64, ssl int64, fesc bool) int64 {
	if (j < lim) {
		return -1
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			if ((j >= 1) &&
				alTruthy(func() any {
					__xar_case_k := alHead(alAt(imap, alWrap((j - 1))))
					switch __xar_case_k {
					case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
						return true
					default:
						return nil
					}
				}())) {
				return j
			} else {
				return -1
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"), alSym("blr"):
				return true
			default:
				return nil
			}
		}()) {
			return -1
		} else if (!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))) {
			return -1
		} else if ((xavA64GprWriteMask(ins) & xavBit(ivT)) == 0) {
			return xavA64BcsBceColdPrefix(imap, alWrap((j - 1)), lim, ivT, rstr, ssl, fesc)
		} else if ((!alTruthy(fesc)) &&
			alEq(op, alSym("ldur-x")) &&
			alEqual(xavI1(ins), ivT) &&
			alEqual(xavI2(ins), 29) &&
			alTruthy(fixnump(xavI3(ins))) &&
			(xavI3(ins) < 0)) {
			sv := xavA64BcsBceFindSave(imap, alWrap((j - 1)), lim, ivT, xavI3(ins), rstr, ssl)
			if (sv < 0) {
				return -1
			} else {
				return xavA64BcsBceColdPrefix(imap, alWrap((sv - 1)), lim, ivT, rstr, ssl, fesc)
			}
		} else if ((!alTruthy(fesc)) &&
			alEq(op, alSym("ldp-off")) &&
			alEqual(xavI3(ins), 29) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI4(ins) < 0) &&
			(alEqual(xavI1(ins), ivT) || alEqual(xavI2(ins), ivT)) &&
			(!(alEqual(xavI1(ins), xavI2(ins))))) {
			o0 := alWrap((8 * xavI4(ins)))
			off := func() any { if alEqual(xavI1(ins), ivT) { return o0 }; return alWrap((o0 + 8)) }()
			sv := xavA64BcsBceFindSave(imap, alWrap((j - 1)), lim, ivT, off, rstr, ssl)
			if (sv < 0) {
				return -1
			} else {
				return xavA64BcsBceColdPrefix(imap, alWrap((sv - 1)), lim, ivT, rstr, ssl, fesc)
			}
		} else {
			return -1
		}
	}
}

// Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
// with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
// local
func xavA64BcsBceSlotStep(imap []any, j int64, lim int64, ivT int64, off int64, rstr int64, ssl int64) int64 {
	if (j < lim) {
		return -1
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if (!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))) {
			return -1
		} else if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
			alEqual(xavI2(ins), 29) &&
			alEqual(xavI3(ins), off)) {
			if (alEqual(xavI1(ins), ivT) &&
				(j >= 1) &&
				alEqual(alAt(imap, alWrap((j - 1))), []any{alSym("add-i"), ivT, ivT, 8})) {
				return alWrap((j - 1))
			} else {
				return -1
			}
		} else if alTruthy(xavA64BcsSlotClobP(ins, off)) {
			return -1
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return -1
		} else {
			return xavA64BcsBceSlotStep(imap, alWrap((j - 1)), lim, ivT, off, rstr, ssl)
		}
	}
}

// Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
// (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
// local
func xavA64BcsBceGuardScan(imap []any, j int64, lim int64, k int64, rstr int64, oreg int64, ssl int64) bool {
	if (j < lim) {
		return nil
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if (!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))) {
			return nil
		} else if (alEq(op, alSym("bcond")) && alEqual(xavI1(ins), "le") && (j >= 2)) {
			c1 := alAt(imap, alWrap((j - 1)))
			c2 := alAt(imap, alWrap((j - 2)))
			return (alEq(alHead(c1), alSym("cmp-i")) &&
				alTruthy(fixnump(xavI2(c1))) &&
				(xavI2(c1) >= k) &&
				(xavI2(c1) < 4096) &&
				alEq(alHead(c2), alSym("ldur-x")) &&
				alEqual(xavI1(c2), xavI1(c1)) &&
				alEqual(xavI3(c2), 6) &&
				((ssl < 0) || (!(alEqual(xavI1(c2), rstr)))) &&
				alTruthy(func() any {
					if (ssl < 0) {
						return ((j >= 3) && alEqual(alAt(imap, alWrap((j - 3))), []any{alSym("ldur-x"), xavI2(c2), 29, ssl}))
					} else {
						return alOr(
							alEqual(xavI2(c2), rstr),
							func() any {
								return alAnd(
									(oreg >= 0),
									func() any {
										return alAnd(
											alEqual(xavI2(c2), oreg),
											func() any {
												return xavA64BcsBceMovOregP(
													imap,
													alWrap((j - 3)),
													func() any { if (alWrap((j - 12)) > 0) { return alWrap((j - 12)) }; return 0 }(),
													rstr,
													oreg,
												)
											},
										)
									},
								)
							},
						)
					}
				}()))
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("bl"), alSym("blr"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else {
			return xavA64BcsBceGuardScan(imap, alWrap((j - 1)), lim, k, rstr, oreg, ssl)
		}
	}
}

// True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`.
// local
func xavA64BcsBcePreP(imap []any, jb int64, didx int64, k int64, rstr int64, oreg int64, ssl int64) bool {
	n := alLen(imap)
	hasZ0 := alAnd(
		(jb >= 1),
		func() any {
			return alOr(
				alEqual(alAt(imap, alWrap((jb - 1))), []any{alSym("movz"), didx, 0, 0}),
				func() any {
					return alAnd(
						(jb >= 2),
						func() any {
							return alAnd(
								alEqual(alAt(imap, alWrap((jb - 2))), []any{alSym("movz"), didx, 0, 0}),
								func() any {
									return func() any {
										m1 := alAt(imap, alWrap((jb - 1)))
										return alAnd(
											((xavA64GprWriteMask(m1) & xavBit(didx)) == 0),
											func() any {
												return alAnd(
													xavA64BcsBceRstrOkP(m1, rstr, ssl),
													func() any {
														return (!(alTruthy(func() any {
															__xar_case_k := alHead(m1)
															switch __xar_case_k {
															case alSym("lbl"), alSym("bl"), alSym("blr"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
																return true
															default:
																return nil
															}
														}())))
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
	if ((!alTruthy(hasZ0)) || (jb >= n)) {
		return nil
	} else {
		return xavA64BcsBceGuardScan(
			imap,
			alWrap((jb - 1)),
			func() any { if (alWrap((jb - 8)) > 0) { return alWrap((jb - 8)) }; return 0 }(),
			k,
			rstr,
			oreg,
			ssl,
		)
	}
}

// Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
// for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
// local
func xavA64BcsBceCsStep(imap []any, j int64, lim int64, ivT int64, rstr int64, ssl int64) int64 {
	if (j < lim) {
		return -1
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if alEqual(ins, []any{alSym("add-i"), ivT, ivT, 8}) {
			return j
		} else if (!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))) {
			return -1
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return -1
		} else if (!((xavA64GprWriteMask(ins) & xavBit(ivT)) == 0)) {
			return -1
		} else {
			return xavA64BcsBceCsStep(imap, alWrap((j - 1)), lim, ivT, rstr, ssl)
		}
	}
}

// Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
// returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
// local
func xavA64BcsBceBackSpan(imap []any, k int64, didx int64, ivT int64, rstr int64, ssl int64, fesc bool) (int64, int64) {
	sp := func() any {
		if ((k >= 2) && alEqual(alAt(imap, alWrap((k - 1))), []any{alSym("sbfm"), didx, ivT, 3, 63})) {
			return alWrap((k - 2))
		} else if ((k >= 3) &&
			alEqual(alAt(imap, alWrap((k - 1))), []any{alSym("mov-rr"), didx, ivT}) &&
			alEqual(alAt(imap, alWrap((k - 2))), []any{alSym("sbfm"), ivT, ivT, 3, 63})) {
			return alWrap((k - 3))
		} else if ((k >= 4) &&
			alEqual(alAt(imap, alWrap((k - 1))), []any{alSym("mov-rr"), didx, ivT}) &&
			alEqual(alAt(imap, alWrap((k - 3))), []any{alSym("sbfm"), ivT, ivT, 3, 63}) &&
			alTruthy(func() any {
				m2 := alAt(imap, alWrap((k - 2)))
				return alAnd(
					((xavA64GprWriteMask(m2) & xavBit(ivT)) == 0),
					func() any {
						return alAnd(
							xavA64BcsBceRstrOkP(m2, rstr, ssl),
							func() any {
								return (!(alTruthy(func() any {
									__xar_case_k := alHead(m2)
									switch __xar_case_k {
									case alSym("lbl"), alSym("bl"), alSym("blr"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
										return true
									default:
										return nil
									}
								}())))
							},
						)
					},
				)
			}())) {
			return alWrap((k - 4))
		} else {
			return -1
		}
	}()
	if (sp < 0) {
		return -1, -1
	} else {
		p := alAt(imap, sp)
		stPos := func() any {
			if alEqual(p, []any{alSym("add-i"), ivT, ivT, 8}) {
				return sp
			} else if ((ivT >= 19) &&
				(ivT <= 25) &&
				alEq(alHead(p), alSym("bl")) &&
				alTruthy(xavA64BcsBceRstrOkP(p, rstr, ssl))) {
				return xavA64BcsBceCsStep(
					imap,
					alWrap((sp - 1)),
					func() any { if (alWrap((sp - 24)) > 0) { return alWrap((sp - 24)) }; return 0 }(),
					ivT,
					rstr,
					ssl,
				)
			} else if ((!alTruthy(fesc)) &&
				alEq(alHead(p), alSym("ldur-x")) &&
				alEqual(xavI1(p), ivT) &&
				alEqual(xavI2(p), 29) &&
				alTruthy(fixnump(xavI3(p))) &&
				(xavI3(p) < 0)) {
				return xavA64BcsBceSlotStep(
					imap,
					alWrap((sp - 1)),
					func() any { if (alWrap((sp - 24)) > 0) { return alWrap((sp - 24)) }; return 0 }(),
					ivT,
					xavI3(p),
					rstr,
					ssl,
				)
			} else {
				return -1
			}
		}()
		if (stPos < 0) {
			return -1, -1
		} else {
			cs := xavA64BcsBceColdPrefix(
				imap,
				alWrap((stPos - 1)),
				func() any { if (alWrap((stPos - 120)) > 0) { return alWrap((stPos - 120)) }; return 0 }(),
				ivT,
				rstr,
				ssl,
				fesc,
			)
			if (cs < 0) {
				return -1, -1
			} else {
				return cs, stPos
			}
		}
	}
}

// Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
// `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
// any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
// local
func xavA64BcsBceBodyOkP(imap []any, p int64, end int64, lbPos int64, bj int64, jb int64, lhdr any, didx int64, ivT int64, rstr int64, ssl int64, l2b XaiStrIntMap, indBlks AlPair) bool {
	if (p >= end) {
		return true
	} else {
		ins := alAt(imap, p)
		op := alHead(ins)
		if (alEq(op, alSym("br")) || alEq(op, alSym("blr"))) {
			return nil
		} else if (alEq(op, alSym("lbl")) &&
			(!(alTruthy(xavA64BcsBceLblClosedP(imap, 0, alLen(imap), xavI1(ins), []any{alCons(lbPos, bj)}, l2b, indBlks))))) {
			return nil
		} else if ((!((ssl < 0) && (p == alWrap((jb - 1))))) &&
			(!(alTruthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
			return nil
		} else if (!((xavA64GprWriteMask(ins) & xavBit(ivT)) == 0)) {
			if ((alWrap((p + 2)) < end) &&
				alEqual(ins, []any{alSym("add-i"), ivT, ivT, 8}) &&
				alEqual(alAt(imap, alWrap((p + 1))), []any{alSym("sbfm"), didx, ivT, 3, 63}) &&
				alEqual(alAt(imap, alWrap((p + 2))), []any{alSym("b"), lhdr})) {
				return xavA64BcsBceBodyOkP(
					imap,
					alWrap((p + 3)),
					end,
					lbPos,
					bj,
					jb,
					lhdr,
					didx,
					ivT,
					rstr,
					ssl,
					l2b,
					indBlks,
				)
			} else {
				panic("non-exhaustive")
			}
		} else {
			return xavA64BcsBceBodyOkP(
				imap,
				alWrap((p + 1)),
				end,
				lbPos,
				bj,
				jb,
				lhdr,
				didx,
				ivT,
				rstr,
				ssl,
				l2b,
				indBlks,
			)
		}
	}
}

// Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
// backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
// local
func xavA64BcsBceEdgesOkP(imap []any, k int64, n int64, lhdr any, lhPos int64, lbPos int64, bj int64, didx int64, limK int64, rstr int64, oreg int64, ssl int64, ivT int64, hasPre bool, cspans []any, l2b XaiStrIntMap, indBlks AlPair, fesc bool) bool {
	if (k >= n) {
		return (alTruthy(hasPre) &&
			alTruthy(func() any {
				allowed := alCons(alCons(alWrap((lbPos + 2)), alWrap((bj - 4))), cspans)
				return xavListFold(
					func(ok bool, sp any) bool {
						return (alTruthy(ok) &&
							alTruthy(xavA64BcsBceLblClosedP(imap, 0, n, xavI1(alAt(imap, alHead(sp))), allowed, l2b, indBlks)))
					},
					true,
					cspans,
				)
			}()))
	} else {
		ins := alAt(imap, k)
		op := alHead(ins)
		tg := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"):
				return xavI1(ins)
			case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"):
				return xavI2(ins)
			case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
				return xavI3(ins)
			default:
				return nil
			}
		}()
		if ((tg == nil) || (!(alEqual(tg, lhdr)))) {
			return xavA64BcsBceEdgesOkP(
				imap,
				alWrap((k + 1)),
				n,
				lhdr,
				lhPos,
				lbPos,
				bj,
				didx,
				limK,
				rstr,
				oreg,
				ssl,
				ivT,
				hasPre,
				cspans,
				l2b,
				indBlks,
				fesc,
			)
		} else if (alEq(op, alSym("b")) &&
			(k < lhPos) &&
			alTruthy(xavA64BcsBcePreP(imap, k, didx, limK, rstr, oreg, ssl))) {
			return xavA64BcsBceEdgesOkP(
				imap,
				alWrap((k + 1)),
				n,
				lhdr,
				lhPos,
				lbPos,
				bj,
				didx,
				limK,
				rstr,
				oreg,
				ssl,
				ivT,
				true,
				cspans,
				l2b,
				indBlks,
				fesc,
			)
		} else if (alEq(op, alSym("b")) &&
			(k >= alWrap((lbPos + 2))) &&
			(k < alWrap((bj - 4))) &&
			(k >= 2) &&
			alEqual(alAt(imap, alWrap((k - 1))), []any{alSym("sbfm"), didx, ivT, 3, 63}) &&
			alEqual(alAt(imap, alWrap((k - 2))), []any{alSym("add-i"), ivT, ivT, 8})) {
			return xavA64BcsBceEdgesOkP(
				imap,
				alWrap((k + 1)),
				n,
				lhdr,
				lhPos,
				lbPos,
				bj,
				didx,
				limK,
				rstr,
				oreg,
				ssl,
				ivT,
				hasPre,
				cspans,
				l2b,
				indBlks,
				fesc,
			)
		} else if alEq(op, alSym("b")) {
			cs, stp := xavA64BcsBceBackSpan(imap, k, didx, ivT, rstr, ssl, fesc)
			if (cs < 0) {
				return nil
			} else {
				return xavA64BcsBceEdgesOkP(
					imap,
					alWrap((k + 1)),
					n,
					lhdr,
					lhPos,
					lbPos,
					bj,
					didx,
					limK,
					rstr,
					oreg,
					ssl,
					ivT,
					hasPre,
					alCons(alCons(cs, stp), cspans),
					l2b,
					indBlks,
					fesc,
				)
			}
		} else {
			return nil
		}
	}
}

// True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
// entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
// `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
// local
func xavA64BcsBceLoopP(imap []any, idx int64, jb int64, didx int64, rstr int64, oreg int64, ssl int64, l2b XaiStrIntMap, indBlks AlPair) bool {
	lbPos, lbody := xavA64BcsBceFindLbl(
	imap,
	alWrap((idx - 1)),
	func() any { if (alWrap((idx - 6)) > 0) { return alWrap((idx - 6)) }; return 0 }(),
	didx,
)
	fesc := xavA64BcsFrameEscP(imap, 0, alLen(imap))
	if (((ssl < 0) && alTruthy(fesc)) ||
		(lbPos < 2) ||
		(jb <= lbPos) ||
		(jb >= idx) ||
		(alWrap((lbPos + 1)) >= alLen(imap)) ||
		(rstr == 18) ||
		(rstr == didx) ||
		(!(alTruthy(func() any {
			__xar_case_k := alHead(alAt(imap, alWrap((lbPos - 1))))
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}())))) {
		return nil
	} else {
		u := alAt(imap, alWrap((lbPos + 1)))
		ivT := func() any {
			if (alEq(alHead(u), alSym("ubfm")) &&
				alEqual(xavI2(u), didx) &&
				alEqual(xavI3(u), 61) &&
				alEqual(xavI4(u), 60) &&
				alTruthy(fixnump(xavI1(u))) &&
				(xavI1(u) >= 0) &&
				(xavI1(u) < 28) &&
				(!(alEqual(xavI1(u), 18))) &&
				(!(alEqual(xavI1(u), didx))) &&
				(!(alEqual(xavI1(u), rstr)))) {
				return xavI1(u)
			} else {
				return -1
			}
		}()
		bj := func() any { if (ivT >= 0) { return xavA64BcsSoleBr(imap, 0, alLen(imap), alStr(xavLblKey(lbody)), -1, l2b, indBlks) }; return -1 }()
		if ((bj < 4) || (bj <= idx) || (alWrap((bj - 4)) < alWrap((lbPos + 2)))) {
			return nil
		} else {
			bi := alAt(imap, bj)
			ci := alAt(imap, alWrap((bj - 1)))
			li := alAt(imap, alWrap((bj - 2)))
			fi := alAt(imap, alWrap((bj - 3)))
			return (alEq(alHead(bi), alSym("bcond")) &&
				alEqual(xavI1(bi), "le") &&
				alEq(alHead(ci), alSym("cmp-i")) &&
				alEqual(xavI1(ci), didx) &&
				alTruthy(fixnump(xavI2(ci))) &&
				(xavI2(ci) >= 0) &&
				(xavI2(ci) < 4096) &&
				alEq(alHead(li), alSym("lbl")) &&
				(!(alTruthy(xavA64BcsIndHitP(imap, alStr(xavLblKey(xavI1(li))), l2b, indBlks)))) &&
				alEqual(fi, []any{alSym("sbfm"), didx, ivT, 3, 63}) &&
				alEqual(alAt(imap, alWrap((bj - 4))), []any{alSym("add-i"), ivT, ivT, 8}) &&
				alTruthy(xavA64BcsBceBodyOkP(
					imap,
					alWrap((lbPos + 2)),
					alWrap((bj - 4)),
					lbPos,
					bj,
					jb,
					xavI1(li),
					didx,
					ivT,
					rstr,
					ssl,
					l2b,
					indBlks,
				)) &&
				alTruthy(xavA64BcsBceEdgesOkP(
					imap,
					0,
					alLen(imap),
					xavI1(li),
					alWrap((bj - 2)),
					lbPos,
					bj,
					didx,
					xavI2(ci),
					rstr,
					oreg,
					ssl,
					ivT,
					nil,
					nil,
					l2b,
					indBlks,
					fesc,
				)))
		}
	}
}

// True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`).
// local
func xavA64BcsNoBackP(imap []any, k int64, n int64, ecut int64, m int64, lmap XaiStrIntMap) bool {
	if (k >= n) {
		return true
	} else {
		ins := alAt(imap, k)
		op := alHead(ins)
		tg := xavA64BcsBrTgt(ins)
		ak := func() any {
			if alTruthy(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("adr-lbl"), alSym("adr-lbl-add"):
					return true
				default:
					return nil
				}
			}()) {
				return xavLblKey(xavI2(ins))
			} else {
				return nil
			}
		}()
		ti := func() any { if stringp(tg) { return alMapGetOr(lmap, tg, -1) }; return -1 }()
		ai := func() any { if stringp(ak) { return alMapGetOr(lmap, ak, -1) }; return -1 }()
		if (((ti > ecut) && (ti <= alWrap((m + 1)))) || ((ai > ecut) && (ai <= alWrap((m + 1))))) {
			return nil
		} else {
			return xavA64BcsNoBackP(imap, alWrap((k + 1)), n, ecut, m, lmap)
		}
	}
}

// True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
// with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
// local
func xavA64BcsFwdDagP(imap []any, k int64, m int64, lmap XaiStrIntMap, reach *XaiIntIntMap, l2b XaiStrIntMap, indBlks AlPair) bool {
	if (k >= m) {
		return true
	} else {
		ins := alAt(imap, k)
		op := alHead(ins)
		if alEq(op, alSym("br")) {
			return nil
		} else if alEq(op, alSym("lbl")) {
			lk := xavLblKey(xavI1(ins))
			if (stringp(lk) && (!(alTruthy(xavA64BcsIndHitP(imap, lk, l2b, indBlks))))) {
				return xavA64BcsFwdDagP(imap, alWrap((k + 1)), m, lmap, reach, l2b, indBlks)
			} else {
				panic("non-exhaustive")
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
				return true
			default:
				return nil
			}
		}()) {
			tg := xavA64BcsBrTgt(ins)
			if (stringp(tg) && alTruthy(xavA64TrapLblP(tg))) {
				return xavA64BcsFwdDagP(imap, alWrap((k + 1)), m, lmap, reach, l2b, indBlks)
			} else if ((reach == nil) || (tg == nil)) {
				return nil
			} else {
				ts := alMapGetOr(lmap, tg, -1)
				if ((ts >= 0) && ((!(alHas(reach, ts))) || ((ts > alWrap((k + 1))) && (ts <= alWrap((m + 1)))))) {
					return xavA64BcsFwdDagP(imap, alWrap((k + 1)), m, lmap, reach, l2b, indBlks)
				} else {
					panic("non-exhaustive")
				}
			}
		} else {
			return xavA64BcsFwdDagP(imap, alWrap((k + 1)), m, lmap, reach, l2b, indBlks)
		}
	}
}

// Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
// for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
// local
func xavA64BcsFindSsl(imap []any, j int64, lim int64, jb int64, rstr int64) (int64, int64) {
	if (j < lim) {
		return jb, 0
	} else {
		ins := alAt(imap, j)
		op := alHead(ins)
		if (alEq(op, alSym("ldur-x")) &&
			alEqual(xavI1(ins), rstr) &&
			alEqual(xavI2(ins), 29) &&
			alTruthy(fixnump(xavI3(ins))) &&
			(xavI3(ins) < 0)) {
			return j, xavI3(ins)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bl"), alSym("blr"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return jb, 0
		} else if (!((xavA64GprWriteMask(ins) & xavBit(rstr)) == 0)) {
			return jb, 0
		} else {
			return xavA64BcsFindSsl(imap, alWrap((j - 1)), lim, jb, rstr)
		}
	}
}

// Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
// `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
// local
func xavA64BcsPostDom(imap []any, k int64, lim int64, ecut int64, n int64, jb int64, bstart int64, lmap XaiStrIntMap, reach *XaiIntIntMap, l2b XaiStrIntMap, indBlks AlPair) (int64, int64) {
	if ((reach == nil) || (k > lim)) {
		return -1, -1
	} else {
		ins := alAt(imap, k)
		if (alEq(alHead(ins), alSym("lbl")) &&
			alTruthy(func() any {
				lk := xavLblKey(xavI1(ins))
				return (stringp(lk) && (!(alTruthy(xavA64BcsIndHitP(imap, lk, l2b, indBlks)))))
			}()) &&
			alTruthy(xavA64BcsFwdDagP(imap, ecut, k, lmap, reach, l2b, indBlks)) &&
			alTruthy(xavA64BcsNoBackP(imap, k, n, ecut, k, lmap))) {
			e2 := xavA64BcsEntryCut(imap, alWrap((k + 1)), n, lmap, reach)
			if ((e2 > alWrap((k + 1))) && (e2 <= jb) && (e2 <= bstart)) {
				return k, e2
			} else {
				return -1, -1
			}
		} else {
			return xavA64BcsPostDom(imap, alWrap((k + 1)), lim, ecut, n, jb, bstart, lmap, reach, l2b, indBlks)
		}
	}
}

