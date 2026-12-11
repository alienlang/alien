// [Alien pure view (go) | 129 fns, 0 structs | 0 effectful]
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
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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

// Emit prologue + entry parameter setup
// Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
func xaBeX64PushNilSlots(cnt any, st any) any {
	if (cnt <= 0) {
		return st
	} else {
		return xaBeX64PushNilSlots(alWrap((cnt - 1)), xaBeX64Emit([]any{20, 7}, st))
	}
}

// Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
func xaBeX64PushRoots(regs any, st any) any {
	if (regs == nil) {
		return st
	} else {
		return xaBeX64PushRoots(alTail(regs), xaBeX64Emit([]any{18, xaBeX64GprId(alHead(regs))}, st))
	}
}

// Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
func xaBeX64SaveRawRoots(pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p := alHead(pairs)
		rid := xaBeX64GprId(alHead(p))
		off := alTail(p)
		return xaBeX64SaveRawRoots(alTail(pairs), xaBeX64Emit([]any{3, 5, off, rid}, st))
	}
}

// Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
func xaBeX64RestoreRootsCounted(regs any, idx any, st any) any {
	if (regs == nil) {
		return st
	} else {
		rid := xaBeX64GprId(alHead(regs))
		off := xaBeX64GcSlotOff(idx)
		return xaBeX64RestoreRootsCounted(
			alTail(regs),
			alWrap((idx + 1)),
			xaBeX64Emit([]any{2, rid, 5, off}, st),
		)
	}
}

// Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
func xaBeX64RestoreRootsRaw(pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p := alHead(pairs)
		rid := xaBeX64GprId(alHead(p))
		off := alTail(p)
		return xaBeX64RestoreRootsRaw(alTail(pairs), xaBeX64Emit([]any{2, rid, 5, off}, st))
	}
}

// When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
func xaBeX64EmitProfEntry(fr any, st any) any {
	fid := xaBeX64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		clbl := alCat("xpc_", alStr(fid), "_c")
		poff := xaBeX64FrProfOff(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{16, 11, clbl}, __th_1)
		__th_3 := xaBeX64Emit([]any{11, 11, 1}, __th_2)
		__th_4 := xaBeX64Emit([]any{17, clbl, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{18, 2}, __th_4)
		__th_6 := xaBeX64Emit([]any{18, 0}, __th_5)
		__th_7 := xaBeX64Emit([]any{68}, __th_6)
		__th_8 := xaBeX64Emit([]any{34, 2, 32}, __th_7)
		__th_9 := xaBeX64Emit([]any{25, 0, 2}, __th_8)
		__th_10 := xaBeX64Emit([]any{3, 5, poff, 0}, __th_9)
		__th_11 := xaBeX64Emit([]any{19, 0}, __th_10)
		return xaBeX64Emit([]any{19, 2}, __th_11)
	}
}

// When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
func xaBeX64EmitProfExit(fr any, st any) any {
	fid := xaBeX64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		tlbl := alCat("xpc_", alStr(fid), "_t")
		poff := xaBeX64FrProfOff(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{18, 2}, __th_1)
		__th_3 := xaBeX64Emit([]any{18, 0}, __th_2)
		__th_4 := xaBeX64Emit([]any{68}, __th_3)
		__th_5 := xaBeX64Emit([]any{34, 2, 32}, __th_4)
		__th_6 := xaBeX64Emit([]any{25, 0, 2}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, 11, 5, poff}, __th_6)
		__th_8 := xaBeX64Emit([]any{24, 0, 11}, __th_7)
		__th_9 := xaBeX64Emit([]any{16, 11, tlbl}, __th_8)
		__th_10 := xaBeX64Emit([]any{23, 11, 0}, __th_9)
		__th_11 := xaBeX64Emit([]any{17, tlbl, 11}, __th_10)
		__th_12 := xaBeX64Emit([]any{19, 0}, __th_11)
		return xaBeX64Emit([]any{19, 2}, __th_12)
	}
}

// Flatten string/symbol/list entry alias specifications into a list of assembly label names.
func xaBeX64CollectEntryNames(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		if stringp(x) {
			return xaBeX64CollectEntryNames(alTail(xs), alCons(x, acc))
		} else if symbolp(x) {
			return xaBeX64CollectEntryNames(alTail(xs), alCons(alStr(x), acc))
		} else if pairp(x) {
			if alTruthy(xaAirProperListP(x)) {
				return xaBeX64CollectEntryNames(xaAppendFast(x, alTail(xs)), acc)
			} else {
				return xaBeX64CollectEntryNames(alTail(xs), acc)
			}
		} else {
			return xaBeX64CollectEntryNames(alTail(xs), acc)
		}
	}
}

// Extract additional public entry labels declared via (entry ...) function attributes.
func xaBeX64FnEntryAliases(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry") && pairp(alTail(it))) {
			return xaBeX64FnEntryAliases(alTail(attrs), xaBeX64CollectEntryNames(alTail(it), acc))
		} else {
			return xaBeX64FnEntryAliases(alTail(attrs), acc)
		}
	}
}

// Emit label definitions for all extra function entry aliases at the function's start address.
func xaBeX64EmitEntryAliases(aliases any, st any) any {
	if (aliases == nil) {
		return st
	} else {
		return xaBeX64EmitEntryAliases(alTail(aliases), xaBeX64Emit([]any{0, alHead(aliases)}, st))
	}
}

// Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
// negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
func xaBeX64EmitSbFuel(st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{70, 11, 328}, __th_1)
	__th_3 := xaBeX64Emit([]any{12, 11, 1}, __th_2)
	__th_4 := xaBeX64Emit([]any{71, 328, 11}, __th_3)
	return xaBeX64Emit([]any{5, "l", "rt_sandbox_fuel_err"}, __th_4)
}

// Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
// ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
func xaBeX64EmitSbFuelLoop(framelessP any, st any) any {
	if alTruthy(framelessP) {
		return xaBeX64EmitSbFuel(st)
	} else {
		lr := xaBeX64NewLbl(".Lsbf_", st)
		lsbf := alHead(lr)
		__th_1 := alTail(lr)
		__th_2 := xaBeX64Emit([]any{70, 11, 328}, __th_1)
		__th_3 := xaBeX64Emit([]any{12, 11, 1}, __th_2)
		__th_4 := xaBeX64Emit([]any{71, 328, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{5, "l", lsbf}, __th_4)
		__th_6 := xaBeX64EmitCold([]any{0, lsbf}, __th_5)
		__th_7 := xaBeX64EmitCold([]any{9, "rt_sandbox_fuel_err"}, __th_6)
		return xaBeX64EmitCold([]any{75}, __th_7)
	}
}

// Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
// with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
func xaBeX64EmitStackGuard(frameBytes any, st any) any {
	if (frameBytes <= 4096) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{70, 11, 504}, __th_1)
		__th_3 := xaBeX64Emit([]any{22, 4, 11}, __th_2)
		return xaBeX64Emit([]any{5, "be", "rt_sb_stack_err"}, __th_3)
	} else if alTruthy(xaBeX64I32Fits(frameBytes)) {
		lr := xaBeX64NewLbl(".Lsg_", st)
		lok := alHead(lr)
		__th_1 := alTail(lr)
		__th_2 := xaBeX64Emit([]any{70, 11, 504}, __th_1)
		__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "e", lok}, __th_3)
		__th_5 := xaBeX64Emit([]any{11, 11, frameBytes}, __th_4)
		__th_6 := xaBeX64Emit([]any{5, "b", "rt_sb_stack_err"}, __th_5)
		__th_7 := xaBeX64Emit([]any{22, 4, 11}, __th_6)
		__th_8 := xaBeX64Emit([]any{5, "be", "rt_sb_stack_err"}, __th_7)
		return xaBeX64Emit([]any{0, lok}, __th_8)
	} else {
		lr := xaBeX64NewLbl(".Lsg_", st)
		lok := alHead(lr)
		__th_1 := alTail(lr)
		__th_2 := xaBeX64Emit([]any{70, 11, 504}, __th_1)
		__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "e", lok}, __th_3)
		__th_5 := xaBeX64Emit([]any{7, "rt_sb_stack_err"}, __th_4)
		return xaBeX64Emit([]any{0, lok}, __th_5)
	}
}

// Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
// fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
// A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
func xaBeX64EmitPrologueOpts(fnLbl any, aliases any, noguardP any, fr any, st any) any {
	countedP := xaBeX64FrCountedP(fr)
	framelessP := xaBeX64FrFramelessP(fr)
	nTot := xaBeX64FrNTot(fr)
	savedRoots := xaBeX64FrSavedRoots(fr)
	kRoots := xaListLen(savedRoots)
	rawSub := xaBeX64FrRawSub(fr)
	totBytes := xaBeX64FrTotBytes(fr)
	sbP := alAnd((!alTruthy(noguardP)), func() any { return xaCmodSandboxP(nth(2, st)) })
	_sbFchk := func() any { if (alTruthy(sbP) && (totBytes > 32768)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	_gcFchk := func() any { if alTruthy(countedP) { return xaFrameSlotsCheck(nTot) }; return 0 }()
	st0 := xaBeX64EmitEntryAliases(aliases, xaBeX64Emit([]any{0, fnLbl}, st))
	st1a := func() any {
		if alTruthy(noguardP) {
			return st0
		} else {
			return xaBeX64EmitStackGuard(
				func() any { if alTruthy(framelessP) { return 0 }; return alWrap((totBytes + 16)) }(),
				st0,
			)
		}
	}()
	st1 := func() any { if alTruthy(sbP) { return xaBeX64EmitSbFuel(st1a) }; return st1a }()
	if alTruthy(framelessP) {
		return st1
	} else if alTruthy(countedP) {
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{18, 5}, __th_1)
			__th_3 := xaBeX64Emit([]any{1, 5, 4}, __th_2)
			return xaBeX64Emit([]any{20, nTot}, __th_3)
		}()
		st3 := xaBeX64PushRoots(savedRoots, st2)
		st4 := xaBeX64PushNilSlots(alWrap((nTot - kRoots)), st3)
		st5 := func() any { if (rawSub > 0) { return xaBeX64Emit([]any{12, 4, rawSub}, st4) }; return st4 }()
		return xaBeX64EmitProfEntry(fr, st5)
	} else {
		sraw := xaBeX64FrSavedRawOffs(fr)
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{18, 5}, __th_1)
			__th_3 := xaBeX64Emit([]any{1, 5, 4}, __th_2)
			return xaBeX64Emit([]any{20, xaBeX64NhrHdrTag(sraw)}, __th_3)
		}()
		__th_1 := func() any { if (rawSub > 0) { return xaBeX64Emit([]any{12, 4, rawSub}, st2) }; return st2 }()
		__th_2 := xaBeX64SaveRawRoots(sraw, __th_1)
		return xaBeX64EmitProfEntry(fr, __th_2)
	}
}

// Emit the standard guarded prologue with no extra entry aliases.
func xaBeX64EmitPrologue(fnLbl any, fr any, st any) any {
	return xaBeX64EmitPrologueOpts(fnLbl, nil, nil, fr, st)
}

// Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
func xaBeX64EmitEpilogue(fr any, st any) any {
	if alTruthy(xaBeX64FrFramelessP(fr)) {
		return st
	} else if alTruthy(xaBeX64FrCountedP(fr)) {
		__th_1 := st
		__th_2 := xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0, __th_1)
		__th_3 := xaBeX64Emit([]any{1, 4, 5}, __th_2)
		return xaBeX64Emit([]any{19, 5}, __th_3)
	} else {
		__th_1 := st
		__th_2 := xaBeX64RestoreRootsRaw(xaBeX64FrSavedRawOffs(fr), __th_1)
		__th_3 := xaBeX64Emit([]any{1, 4, 5}, __th_2)
		return xaBeX64Emit([]any{19, 5}, __th_3)
	}
}

// Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
func xaBeX64LiveVidsMap(ivs any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		s := xaAirRaIvStart(iv)
		return xaBeX64LiveVidsMap(
			alTail(ivs),
			func() any { if (s >= 0) { return alPut(m, xaAirRaIvVid(iv), true) }; return m }(),
		)
	}
}

// Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
// object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
func xaBeX64LiveVidsCap() int64 {
	return 4000
}

// Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
// for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
// restart path), which sends the caller back to the hash set.
// local
// !unique: v: !i64-vec
func xaBeX64LiveVidsFill(ivs any, v []int64, nv int64) any {
	if (ivs == nil) {
		return v
	} else {
		iv := alHead(ivs)
		s := xaAirRaIvStart(iv)
		vid := xaAirRaIvVid(iv)
		if (s < 0) {
			return xaBeX64LiveVidsFill(alTail(ivs), v, nv)
		} else if (numberp(vid) && (vid >= 0) && (vid < nv)) {
			return xaBeX64LiveVidsFill(alTail(ivs), i64VecSet(v, vid, 1), nv)
		} else {
			return nil
		}
	}
}

// Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
// dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
// vreg ids cost one vector slot each here instead of a hashed map insertion.
func xaBeX64LiveVids(ivs any, nv int64) any {
	if ((nv <= 0) || (nv > xaBeX64LiveVidsCap())) {
		return xaBeX64LiveVidsMap(ivs, map[any]any{})
	} else {
		v := xaBeX64LiveVidsFill(ivs, i64VecMake(nv, 0), nv)
		if (v == nil) {
			return xaBeX64LiveVidsMap(ivs, map[any]any{})
		} else {
			return v
		}
	}
}

// True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live).
func xaBeX64LiveVidP(liveM any, vid any) any {
	if i64Vecp(liveM) {
		return (numberp(vid) && (vid >= 0) && (vid < alLen(liveM)) && (alVecRef(liveM, vid) == 1))
	} else {
		return alHas(liveM, vid)
	}
}

// Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
func xaBeX64ExtraArgSlotOkP(eidx any, rk any) any {
	nq := func() any { if alEq(rk, alSym("simd")) { return 2 }; return 1 }()
	return (alWrap((eidx + nq)) <= 1024)
}

// Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
// overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
func xaBeX64EntryParamSplit(params any, gidx any, fidx any, eidx any, locMap any, vmap any, liveM any, target any, regPairs any, extras any) any {
	if (params == nil) {
		if (eidx > 1024) {
			panic(alCat("x64 entry extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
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
		vid0 := xaAirRaVmapGet(vmap, pname)
		vid := func() any { if (vid0 == nil) { return -1 }; return vid0 }()
		liveP := alAnd((vid >= 0), func() any { return xaBeX64LiveVidP(liveM, vid) })
		locRaw := func() any { if (!alTruthy(liveP)) { return nil }; return alGet(locMap, vid) }()
		loc := func() any { if ((!(locRaw == nil)) && alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(locRaw))) { return []any{alSym("simd-slot"), nth(1, locRaw)} }; return locRaw }()
		targs := xaAirRaTgtArgs(target)
		tfp := xaAirRaTgtFp(target)
		if alTruthy(fpOrSimd) {
			if alTruthy(xaAirIntFpArgRegP(nil, fidx)) {
				return xaBeX64EntryParamSplit(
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
				if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)))) {
					panic(alCat("x64 entry extra-args overflow at slot ", alStr(eidx)))
				} else {
					return xaBeX64EntryParamSplit(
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
		} else if (gidx < 6) {
			return xaBeX64EntryParamSplit(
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
			if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("x64 entry extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64EntryParamSplit(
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

// Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
// any overflow slot exists, even if all overflow parameters are dead.
func xaBeX64LoadExtraParams(hasExtraP any, extras any, fr any, st any) any {
	if (!alTruthy(hasExtraP)) {
		return st
	} else {
		__th_1 := st
		__th_2 := xaBeX64LoadExtraParamsLoop(extras, fr, __th_1)
		return xaBeX64Emit([]any{150, 200, 0}, __th_2)
	}
}

// Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
func xaBeX64LoadExtraParamsLoop(extras any, fr any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("x64 callee extra-args overflow at slot ", alStr(eidx))) }() }()
		xloc := xaBeX64ResolveLocTyped(nth(2, it), alEq(rk, alSym("simd")), fr)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				if alEq(alHead(xloc), alSym("xmm")) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, 0}, __th_1)
					return xaBeX64Emit([]any{97, alTail(xloc), 11, off}, __th_2)
				} else {
					tx := xaBeX64PickXmmTemp(nil)
					tmp0 := xaBeX64FrTmp0(fr)
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_1)
					__th_3 := xaBeX64Emit([]any{70, 11, 0}, __th_2)
					__th_4 := xaBeX64Emit([]any{97, tx, 11, off}, __th_3)
					__th_5 := xaBeX64StoreXmm(xloc, tx, fr, __th_4)
					return xaBeX64Emit([]any{97, tx, 5, tmp0}, __th_5)
				}
			} else if alEq(rk, alSym("fp")) {
				if alEq(alHead(xloc), alSym("xmm")) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
					return xaBeX64Emit([]any{79, alTail(xloc), 11}, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
					return xaBeX64StoreGpr(xloc, 11, __th_2)
				}
			} else if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), off}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		return xaBeX64LoadExtraParamsLoop(alTail(extras), fr, st1)
	}
}

// Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
func xaBeX64CloSelfPairs(vids any, locMap any, liveM any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(vids)
		liveP := xaBeX64LiveVidP(liveM, vid)
		loc := func() any { if alTruthy(liveP) { return alGet(locMap, vid) }; return nil }()
		return xaBeX64CloSelfPairs(
			alTail(vids),
			locMap,
			liveM,
			func() any { if (loc == nil) { return acc }; return alCons(alCons(loc, "r10"), acc) }(),
		)
	}
}

// Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
func xaBeX64EmitEntryParams(airFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, st any) any {
	if alTruthy(xaAirIntFnV2P(airFn)) {
		return xaBeX64EmitEntryParamsV2(airFn, raRes, locMap, vmap, fr, target, cloSelfVids, st)
	} else {
		params := xaAirFnParams(airFn)
		liveM := xaBeX64FrLiveM(fr)
		sp := xaBeX64EntryParamSplit(params, 0, 0, 0, locMap, vmap, liveM, target, nil, nil)
		cloPairs := xaBeX64CloSelfPairs(cloSelfVids, locMap, liveM, nil)
		regPairs := xaAppendFast(nth(0, sp), cloPairs)
		extras := nth(1, sp)
		hasExtraP := nth(2, sp)
		movs := func() any { if (regPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(regPairs, fr) }()
		if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
			panic(alCat("Entry parcopy error: ", nth(1, movs)))
		} else {
			st1 := xaBeX64EmitParcopyMovs(movs, fr, st)
			return xaBeX64LoadExtraParams(hasExtraP, extras, fr, st1)
		}
	}
}

// Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
func xaBeX64MulLeaSc(imm any) any {
	if (imm == 3) {
		return 1
	} else if (imm == 5) {
		return 2
	} else if (imm == 9) {
		return 3
	} else {
		return 0
	}
}

// Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
func xaBeX64Pow2ShiftLoop(n any, sh any) any {
	if (n == 1) {
		return sh
	} else if ((n & 1) == 1) {
		return -1
	} else {
		return xaBeX64Pow2ShiftLoop(alShr(n, 1), alWrap((sh + 1)))
	}
}

// Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
func xaBeX64Pow2Shift(imm any) any {
	if ((imm >= 2) && ((imm & alWrap((imm - 1))) == 0)) {
		return xaBeX64Pow2ShiftLoop(imm, 0)
	} else {
		return -1
	}
}

// Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
func xaBeX64W64P(dty any) any {
	return (alEqual(dty, "i64") || alEqual(dty, "val") || alEqual(dty, "ptr"))
}

// Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
func xaBeX64EmitAluGpr(rrOp any, riOp any, dstXloc any, opA0 any, opB0 any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	commP := ((rrOp == 23) || (rrOp == 37) || (rrOp == 26) || (rrOp == 25) || (rrOp == 27))
	swapAb := alAnd(
		commP,
		func() any {
			return (alEq(xaAirVOpTag(opA0), alSym("imm-i")) && (!(alEq(xaAirVOpTag(opB0), alSym("imm-i")))))
		},
	)
	opA := func() any { if alTruthy(swapAb) { return opB0 }; return opA0 }()
	opB := func() any { if alTruthy(swapAb) { return opA0 }; return opB0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	dg := xaBeX64OpGprId(dstXloc)
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	bImmOk := alAnd(
		(!(riOp == nil)),
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(opB), alSym("imm-i")),
				func() any {
					return xaBeX64I32Fits(xaAirVOpArg1(opB))
				},
			)
		},
	)
	if ((rrOp == 26) &&
		alTruthy(xaBeX64W64P(dty)) &&
		alEq(xaAirVOpTag(opB), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(opB), 4294967295)) {
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		if (ag >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{56, rD, ag}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rD, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{56, rD, rD}, __th_2)
			return xaBeX64StoreGpr(dstXloc, rD, __th_3)
		}
	} else if ((rrOp == 24) &&
		alEq(xaAirVOpTag(opA), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(opA), 0) &&
		alTruthy(bVarP)) {
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opB, rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{61, rD}, __th_2)
		__th_4 := xaBeX64WrapRegWidth(rD, dty, true, __th_3)
		return xaBeX64StoreGpr(dstXloc, rD, __th_4)
	} else if alTruthy(bImmOk) {
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		imm := xaAirVOpArg1(opB)
		w64P := xaBeX64W64P(dty)
		mulSc := func() any { if ((riOp == 77) && (ag >= 0) && (!((ag & 7) == 4))) { return xaBeX64MulLeaSc(imm) }; return 0 }()
		mulSh := func() any { if (riOp == 77) { return xaBeX64Pow2Shift(imm) }; return -1 }()
		st1 := func() any {
			if (alTruthy(w64P) && (imm == 0) && ((riOp == 11) || (riOp == 12) || (riOp == 32) || (riOp == 33))) {
				return xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			} else if (alTruthy(w64P) && (((riOp == 31) && (imm == -1)) || ((riOp == 77) && (imm == 1)))) {
				return xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			} else if ((imm == 0) && ((riOp == 77) || (riOp == 31))) {
				return xaBeX64Emit([]any{4, rD, 0}, st)
			} else if ((riOp == 77) && (imm == 2) && (ag >= 0) && (!(rD == ag)) && (!((ag & 7) == 4))) {
				return xaBeX64Emit([]any{148, rD, ag, ag, 0, 0}, st)
			} else if ((riOp == 77) && (mulSh > 0) && (mulSh < 64)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{34, rD, mulSh}, __th_2)
			} else if (mulSc > 0) {
				return xaBeX64Emit([]any{148, rD, ag, ag, mulSc, 0}, st)
			} else if ((riOp == 11) && (ag >= 0) && (!(rD == ag))) {
				return xaBeX64Emit([]any{14, rD, ag, imm}, st)
			} else if ((riOp == 12) && (ag >= 0) && (!(rD == ag)) && alTruthy(xaBeX64I32Fits((0 - imm)))) {
				return xaBeX64Emit([]any{14, rD, ag, (0 - imm)}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit(
					func() any { if (riOp == 77) { return []any{77, rD, rD, imm} }; return []any{riOp, rD, imm} }(),
					__th_2,
				)
			}
		}()
		__th_1 := st1
		__th_2 := xaBeX64WrapRegWidth(rD, dty, true, __th_1)
		return xaBeX64StoreGpr(dstXloc, rD, __th_2)
	} else if (dg >= 0) {
		addSwap := ((bg & 7) == 4)
		addBase := func() any { if alTruthy(addSwap) { return bg }; return ag }()
		addIdx := func() any { if alTruthy(addSwap) { return ag }; return bg }()
		canLea3 := ((rrOp == 23) && (ag >= 0) && (bg >= 0) && (!(dg == ag)) && (!((addIdx & 7) == 4)))
		if alTruthy(canLea3) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{148, dg, addBase, addIdx, 0, 0}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else if (alTruthy(commP) && (bg == dg) && (!(ag == dg))) {
			st1 := func() any { if (ag >= 0) { return st }; return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, st) }()
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{rrOp, dg, func() any { if (ag >= 0) { return ag }; return 11 }()}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else if (alTruthy(commP) && (ag >= 0) && (bg < 0) && (!(ag == dg))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opB, dg, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{rrOp, dg, ag}, __th_2)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_3)
		} else if ((bg == dg) && (!(alEqual(aXloc, bXloc)))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{1, 11, bg}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{rrOp, dg, 11}, __th_3)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_4)
		} else {
			st1 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, st)
			if (bg >= 0) {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{rrOp, dg, bg}, __th_1)
				return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{rrOp, dg, 11}, __th_2)
				return xaBeX64WrapRegWidth(dg, dty, true, __th_3)
			}
		}
	} else if (bg >= 0) {
		addSwap := ((bg & 7) == 4)
		addBase := func() any { if alTruthy(addSwap) { return bg }; return ag }()
		addIdx := func() any { if alTruthy(addSwap) { return ag }; return bg }()
		canLea3 := ((rrOp == 23) && (ag >= 0) && (!((addIdx & 7) == 4)))
		st1 := func() any {
			if alTruthy(canLea3) {
				return xaBeX64Emit([]any{148, 11, addBase, addIdx, 0, 0}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{rrOp, 11, bg}, __th_2)
			}
		}()
		__th_1 := st1
		__th_2 := xaBeX64WrapRegWidth(11, dty, true, __th_1)
		return xaBeX64StoreGpr(dstXloc, 11, __th_2)
	} else {
		t0 := xaBeX64PickGprTemp(func() any { if (ag >= 0) { return []any{ag} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64Emit([]any{rrOp, t0, 11}, __th_4)
		__th_6 := xaBeX64WrapRegWidth(t0, dty, true, __th_5)
		__th_7 := xaBeX64StoreGpr(dstXloc, t0, __th_6)
		return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_7)
	}
}

// Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
func xaBeX64EmitAluOvfCore(rrOp any, cc any, dRes any, dFlag any, matFlagP any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dRes)
	fg := func() any { if alTruthy(matFlagP) { return xaBeX64OpGprId(dFlag) }; return 0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	needT0 := alOr((dg < 0), func() any { return alAnd(matFlagP, func() any { return (fg < 0) }) })
	forb := func() any {
		f1 := func() any { if (dg >= 0) { return []any{dg} }; return nil }()
		f2 := func() any { if (alTruthy(matFlagP) && (fg >= 0)) { return alCons(fg, f1) }; return f1 }()
		f3 := func() any { if (ag >= 0) { return alCons(ag, f2) }; return f2 }()
		if (bg >= 0) {
			return alCons(bg, f3)
		} else {
			return f3
		}
	}()
	t0 := func() any { if alTruthy(needT0) { return xaBeX64PickGprTemp(forb) }; return -1 }()
	tmp0 := xaBeX64FrTmp0(fr)
	rRes := func() any { if (dg >= 0) { return dg }; return t0 }()
	rFlg := func() any { if (alTruthy(matFlagP) && (fg >= 0)) { return fg }; return t0 }()
	st0 := func() any { if alTruthy(needT0) { return xaBeX64Emit([]any{3, 5, tmp0, t0}, st) }; return st }()
	bImm := func() any {
		if ((rrOp == 37) &&
			alEq(xaAirVOpTag(opB), alSym("imm-i")) &&
			alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opB)))) {
			return xaAirVOpArg1(opB)
		} else {
			return nil
		}
	}()
	st1 := func() any {
		if (!(bImm == nil)) {
			if (ag >= 0) {
				return xaBeX64Emit([]any{77, rRes, ag, bImm}, st0)
			} else {
				__th_1 := st0
				__th_2 := xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{77, rRes, rRes, bImm}, __th_2)
			}
		} else if ((bg == rRes) && (!(alEqual(aXloc, bXloc)))) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{1, 11, bg}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, nil, dataMap, __th_2)
			return xaBeX64Emit([]any{rrOp, rRes, 11}, __th_3)
		} else {
			s1 := xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, nil, dataMap, st0)
			if (bg >= 0) {
				return xaBeX64Emit([]any{rrOp, rRes, bg}, s1)
			} else {
				__th_1 := s1
				__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{rrOp, rRes, 11}, __th_2)
			}
		}
	}()
	st2 := func() any { if (dg < 0) { return xaBeX64StoreGpr(dRes, rRes, st1) }; return st1 }()
	st4 := func() any {
		if (!alTruthy(matFlagP)) {
			return st2
		} else {
			st3 := func() any {
				__th_1 := st2
				__th_2 := xaBeX64Emit([]any{140, cc, rFlg}, __th_1)
				return xaBeX64Emit([]any{141, rFlg}, __th_2)
			}()
			if (fg < 0) {
				return xaBeX64StoreGpr(dFlag, rFlg, st3)
			} else {
				return st3
			}
		}
	}()
	if alTruthy(needT0) {
		return xaBeX64Emit([]any{2, t0, 5, tmp0}, st4)
	} else {
		return st4
	}
}

// Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
func xaBeX64EmitAluOvf(rrOp any, cc any, dRes any, dFlag any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitAluOvfCore(rrOp, cc, dRes, dFlag, true, opA, opB, locMap, vmap, fr, dataMap, st)
}

// Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
func xaBeX64Test0Cc(cc any) any {
	if (alEqual(cc, "e") || alEqual(cc, "ne") || alEqual(cc, "le") || alEqual(cc, "g")) {
		return cc
	} else if alEqual(cc, "l") {
		return "s"
	} else if alEqual(cc, "ge") {
		return "ns"
	} else if alEqual(cc, "a") {
		return "ne"
	} else if alEqual(cc, "be") {
		return "e"
	} else {
		return nil
	}
}

// Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
func xaBeX64SwapCc(cc any) any {
	if alEqual(cc, "e") {
		return "e"
	} else if alEqual(cc, "ne") {
		return "ne"
	} else if alEqual(cc, "l") {
		return "g"
	} else if alEqual(cc, "g") {
		return "l"
	} else if alEqual(cc, "le") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "le"
	} else if alEqual(cc, "b") {
		return "a"
	} else if alEqual(cc, "a") {
		return "b"
	} else if alEqual(cc, "be") {
		return "ae"
	} else if alEqual(cc, "ae") {
		return "be"
	} else {
		return nil
	}
}

// Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
func xaBeX64EmitCmpFlagsCc(cc0 any, forbid any, opA0 any, opB0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	swapCc := func() any {
		if ((!(cc0 == nil)) &&
			alEq(xaAirVOpTag(opA0), alSym("imm-i")) &&
			alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opA0))) &&
			alEq(xaAirVOpTag(opB0), alSym("var"))) {
			return xaBeX64SwapCc(cc0)
		} else {
			return nil
		}
	}()
	cc := func() any { if (swapCc == nil) { return cc0 }; return swapCc }()
	opA := func() any { if (swapCc == nil) { return opA0 }; return opB0 }()
	opB := func() any { if (swapCc == nil) { return opB0 }; return opA0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	bImmOk := alAnd(
		alEq(xaAirVOpTag(opB), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opB))
		},
	)
	t0cc := func() any { if (alTruthy(bImmOk) && (xaAirVOpArg1(opB) == 0)) { return xaBeX64Test0Cc(cc) }; return nil }()
	if ((ag >= 0) && (!(t0cc == nil))) {
		return alCons(t0cc, xaBeX64Emit([]any{28, ag, ag}, st))
	} else if ((ag >= 0) && alTruthy(bImmOk)) {
		return alCons(cc, xaBeX64Emit([]any{10, ag, xaAirVOpArg1(opB)}, st))
	} else if ((ag >= 0) && (bg >= 0)) {
		return alCons(cc, xaBeX64Emit([]any{22, ag, bg}, st))
	} else if (ag >= 0) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{22, ag, 11}, __th_2)
		}())
	} else if (!(t0cc == nil)) {
		return alCons(t0cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{28, 11, 11}, __th_2)
		}())
	} else if alTruthy(bImmOk) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{10, 11, xaAirVOpArg1(opB)}, __th_2)
		}())
	} else if (bg >= 0) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{22, 11, bg}, __th_2)
		}())
	} else {
		t0 := xaBeX64PickGprTemp(forbid)
		tmp0 := xaBeX64FrTmp0(fr)
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeX64Emit([]any{22, t0, 11}, __th_4)
			return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
		}())
	}
}

// Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
func xaBeX64EmitCmpFlags(forbid any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return alTail(xaBeX64EmitCmpFlagsCc(nil, forbid, opA, opB, locMap, vmap, fr, dataMap, st))
}

// Emit integer comparison -> 0/1 in d-xloc
func xaBeX64EmitCmpB1(cc any, dXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dXloc)
	cres := xaBeX64EmitCmpFlagsCc(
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
	if (dg >= 0) {
		__th_1 := st1
		__th_2 := xaBeX64Emit([]any{140, effCc, dg}, __th_1)
		return xaBeX64Emit([]any{141, dg}, __th_2)
	} else {
		__th_1 := st1
		__th_2 := xaBeX64Emit([]any{140, effCc, 11}, __th_1)
		__th_3 := xaBeX64Emit([]any{141, 11}, __th_2)
		return xaBeX64StoreGpr(dXloc, 11, __th_3)
	}
}

// Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
func xaBeX64EmitShift(riOp any, rclOp any, skind any, dty any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	isShr := alEqual(skind, "shr")
	isSar := alEqual(skind, "sar")
	if alEq(xaAirVOpTag(opB), alSym("imm-i")) {
		cnt := alMod(xaAirVOpArg1(opB), 64)
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		w64P := xaBeX64W64P(dty)
		ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		if (alTruthy(w64P) && (cnt == 0)) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64StoreGpr(dstXloc, rD, __th_2)
		} else if (alTruthy(w64P) &&
			(riOp == 34) &&
			(cnt == 1) &&
			(ag >= 0) &&
			(!(rD == ag)) &&
			(!((ag & 7) == 4))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{148, rD, ag, ag, 0, 0}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rD, __th_2)
		} else {
			s0 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			s1 := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(rD, dty, nil, s0)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(rD, dty, true, s0)
				} else {
					return s0
				}
			}()
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{riOp, rD, cnt}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rD, dty, true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rD, __th_3)
		}
	} else {
		aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
		aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
		bXloc := xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)
		ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
		bg := xaBeX64OpGprId(bXloc)
		if ((dg >= 0) && (!(dg == 1))) {
			st1 := func() any {
				if ((ag == 1) && (bg == dg)) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{1, 11, dg}, __th_1)
					__th_3 := xaBeX64Emit([]any{1, dg, 1}, __th_2)
					return xaBeX64Emit([]any{1, 1, 11}, __th_3)
				} else if (ag == 1) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64LoadGpr(bXloc, 1, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadGpr(bXloc, 1, __th_1)
					return xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_2)
				}
			}()
			st1b := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(dg, dty, nil, st1)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(dg, dty, true, st1)
				} else {
					return st1
				}
			}()
			__th_1 := st1b
			__th_2 := xaBeX64Emit([]any{rclOp, dg}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else {
			st1 := func() any {
				if (ag == 1) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64LoadGpr(bXloc, 1, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadGpr(bXloc, 1, __th_1)
					return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_2)
				}
			}()
			st1b := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(11, dty, nil, st1)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(11, dty, true, st1)
				} else {
					return st1
				}
			}()
			st2 := func() any {
				__th_1 := st1b
				__th_2 := xaBeX64Emit([]any{rclOp, 11}, __th_1)
				return xaBeX64WrapRegWidth(11, dty, true, __th_2)
			}()
			return xaBeX64StoreGpr(dstXloc, 11, st2)
		}
	}
}

// Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
// Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
func xaBeX64WrapRegWidth(reg any, wty any, signedP any, st any) any {
	if alEqual(wty, "i8") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 8, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{31, reg, 255}, st)
		}
	} else if alEqual(wty, "i16") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 16, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{31, reg, 65535}, st)
		}
	} else if alEqual(wty, "i32") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 32, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{56, reg, reg}, st)
		}
	} else {
		return st
	}
}

// Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
// and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
// Signed/unsigned div/rem (`l.sdiv`/`l.udiv`/`l.srem`/`l.urem`) with div-by-zero trap (skipped when `(attr nz t)`),
// 32-bit `div r32` fast path when `(attr u32 t)` proves operands in `[0, 2^32-1]`, and INT64_MIN/-1 guard
// (skipped when numerator is a known non-INT64_MIN immediate).
func xaBeX64EmitDivrem(opstr any, d0Ty any, dstXloc any, opA any, opB any, attrs any, locMap any, vmap any, fr any, dataMap any, st any) any {
	signedP := (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem"))
	remP := (alEqual(opstr, "l.srem") || alEqual(opstr, "l.urem"))
	nzP := xaBeX64AttrFlagP(attrs, "nz")
	wty := alStr(d0Ty)
	u32P := alAnd(
		(!alTruthy(signedP)),
		func() any {
			return alAnd(
				(!alTruthy(remP)),
				func() any {
					return alAnd(alEqual(wty, "i64"), func() any { return xaBeX64AttrFlagP(attrs, "u32") })
				},
			)
		},
	)
	st0 := func() any {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opA, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64WrapRegWidth(11, wty, signedP, __th_3)
		return xaBeX64WrapRegWidth(0, wty, signedP, __th_4)
	}()
	st1 := func() any {
		if alTruthy(nzP) {
			return st0
		} else {
			lzR := xaBeX64NewLbl(".Ldivz_", st0)
			ldivz := alHead(lzR)
			__th_1 := alTail(lzR)
			__th_2 := xaBeX64Emit([]any{28, 11, 11}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "e", ldivz}, __th_2)
			__th_4 := xaBeX64EmitCold([]any{0, ldivz}, __th_3)
			return xaBeX64EmitTrapCallCold("rt_div_zero", fr, __th_4)
		}
	}()
	if alTruthy(signedP) {
		return xaBeX64EmitDivremSigned(remP, wty, dstXloc, opA, st1)
	} else {
		resR := func() any { if alTruthy(remP) { return 2 }; return 0 }()
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{163, 2, 2}, __th_1)
			__th_3 := xaBeX64Emit([]any{func() any { if alTruthy(u32P) { return 238 }; return 65 }(), 11}, __th_2)
			return xaBeX64WrapRegWidth(resR, wty, true, __th_3)
		}()
		return xaBeX64StoreGpr(dstXloc, resR, st2)
	}
}

// Compute byte address (base + off) into `addr-reg`
func xaBeX64EmitAddrAdd(addrReg any, opBase any, opOff any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	if ((bg >= 0) && alTruthy(offImmP)) {
		imm := xaAirVOpArg1(opOff)
		if (imm == 0) {
			if (addrReg == bg) {
				return st
			} else {
				return xaBeX64Emit([]any{1, addrReg, bg}, st)
			}
		} else {
			return xaBeX64Emit([]any{14, addrReg, bg, imm}, st)
		}
	} else if alTruthy(offImmP) {
		imm := xaAirVOpArg1(opOff)
		if (imm == 0) {
			return xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{11, addrReg, imm}, __th_2)
		}
	} else {
		oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
		oXloc := func() any { if alTruthy(oVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr) }; return nil }()
		og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(oXloc) }; return -1 }()
		if ((bg >= 0) && (og >= 0) && ((!((og & 7) == 4)) || (!((bg & 7) == 4)))) {
			swapBo := ((og & 7) == 4)
			lb := func() any { if alTruthy(swapBo) { return og }; return bg }()
			li := func() any { if alTruthy(swapBo) { return bg }; return og }()
			return xaBeX64Emit([]any{148, addrReg, lb, li, 0, 0}, st)
		} else if (alTruthy(oVarP) && (og >= 0) && (!(og == addrReg))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{23, addrReg, og}, __th_2)
		} else if (alTruthy(bVarP) && (bg >= 0) && (!(bg == addrReg))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opOff, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{23, addrReg, bg}, __th_2)
		} else {
			t0 := xaBeX64PickGprTemp(func() any { if (bg >= 0) { return []any{addrReg, bg} }; return []any{addrReg} }())
			tmp2 := xaBeX64FrTmp2(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp2, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opOff, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeX64Emit([]any{23, addrReg, t0}, __th_4)
			return xaBeX64Emit([]any{2, t0, 5, tmp2}, __th_5)
		}
	}
}

// Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
func xaBeX64LoadFromMem(dstXloc any, ty any, baseReg any, disp any, fr any, st any) any {
	if alEqual(ty, "f64") {
		dx := xaBeX64OpXmmId(dstXloc)
		if (dx >= 0) {
			return xaBeX64Emit([]any{95, dx, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "f32") {
		dx := xaBeX64OpXmmId(dstXloc)
		if (dx >= 0) {
			return xaBeX64Emit([]any{114, dx, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "b1") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, dg, baseReg, disp}, __th_1)
			__th_3 := xaBeX64Emit([]any{28, dg, dg}, __th_2)
			__th_4 := xaBeX64Emit([]any{140, "ne", dg}, __th_3)
			return xaBeX64Emit([]any{141, dg}, __th_4)
		} else {
			t0 := xaBeX64PickGprTemp(nil)
			tmp1 := xaBeX64FrTmp1(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
			__th_3 := xaBeX64Emit([]any{38, t0, baseReg, disp}, __th_2)
			__th_4 := xaBeX64Emit([]any{28, t0, t0}, __th_3)
			__th_5 := xaBeX64Emit([]any{140, "ne", t0}, __th_4)
			__th_6 := xaBeX64Emit([]any{141, t0}, __th_5)
			__th_7 := xaBeX64StoreGpr(dstXloc, t0, __th_6)
			return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_7)
		}
	} else if alEqual(ty, "i8") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, dg, baseReg, disp}, __th_1)
			return xaBeX64WrapRegWidth(dg, "i8", true, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, 11, baseReg, disp}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(11, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, 11, __th_3)
		}
	} else if alEqual(ty, "i16") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			return xaBeX64Emit([]any{143, dg, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{143, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "i32") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, dg, baseReg, disp}, __th_1)
			return xaBeX64WrapRegWidth(dg, "i32", true, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, 11, baseReg, disp}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(11, "i32", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, 11, __th_3)
		}
	} else {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			return xaBeX64Emit([]any{2, dg, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	}
}

// Clean 16-bit load via movsx (Op 143) or movzx (Op 245, when `zext-p`) r64, word ptr [base+disp].
func xaBeX64LoadI16Safe(dstXloc any, baseReg any, disp any, zextP any, fr any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	opc := func() any { if alTruthy(zextP) { return 245 }; return 143 }()
	if (dg >= 0) {
		return xaBeX64Emit([]any{opc, dg, baseReg, disp}, st)
	} else if (!(baseReg == 11)) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{opc, 11, baseReg, disp}, __th_1)
		return xaBeX64StoreGpr(dstXloc, 11, __th_2)
	} else {
		t0 := xaBeX64PickGprTemp([]any{baseReg})
		tmp1 := xaBeX64FrTmp1(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
		__th_3 := xaBeX64Emit([]any{opc, t0, baseReg, disp}, __th_2)
		__th_4 := xaBeX64StoreGpr(dstXloc, t0, __th_3)
		return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
	}
}

// Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc)
func xaBeX64LoadI16Atomic(dstXloc any, opBase any, opOff any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	needSaveRcx := (!(dg == 1))
	t0 := func() any { if ((dg >= 0) && (!(dg == 1))) { return dg }; return xaBeX64PickGprTemp([]any{1}) }()
	needSaveT0 := (!(dg == t0))
	tmp1 := xaBeX64FrTmp1(fr)
	tmp3 := xaBeX64FrTmp3(fr)
	s0 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{3, 5, tmp1, 1}, st) }; return st }()
	s1 := func() any { if alTruthy(needSaveT0) { return xaBeX64Emit([]any{3, 5, tmp3, t0}, s0) }; return s0 }()
	s2a := func() any {
		__th_1 := s1
		__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{1, 1, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{31, 1, 7}, __th_3)
		__th_5 := xaBeX64Emit([]any{34, 1, 3}, __th_4)
		__th_6 := xaBeX64Emit([]any{31, 11, -8}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, t0, 11, 0}, __th_6)
		__th_8 := xaBeX64Emit([]any{58, t0}, __th_7)
		return xaBeX64Emit([]any{31, t0, 65535}, __th_8)
	}()
	s2 := func() any { if alTruthy(zextP) { return s2a }; return xaBeX64WrapRegWidth(t0, "i16", true, s2a) }()
	s3 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{2, 1, 5, tmp1}, s2) }; return s2 }()
	s4 := xaBeX64StoreGpr(dstXloc, t0, s3)
	if alTruthy(needSaveT0) {
		return xaBeX64Emit([]any{2, t0, 5, tmp3}, s4)
	} else {
		return s4
	}
}

// Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
// direct loads, computed addresses, and single-copy atomic 16-bit loads.
func xaBeX64EmitLoadEx(dstXloc any, args any, dty any, atomP any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	dg := xaBeX64OpGprId(dstXloc)
	if (alTruthy(atomP) && alEqual(mty, "i16")) {
		return xaBeX64LoadI16Atomic(dstXloc, opBase, opOff, zextP, locMap, vmap, fr, dataMap, st)
	} else if ((bg >= 0) && alTruthy(offImmP)) {
		disp := xaAirVOpArg1(opOff)
		if (alTruthy(zextP) && alEqual(mty, "i8")) {
			rd := func() any { if (dg >= 0) { return dg }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, rd, bg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
			rd := func() any { if (dg >= 0) { return dg }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, rd, bg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else if alEqual(mty, "i16") {
			return xaBeX64LoadI16Safe(dstXloc, bg, disp, zextP, fr, st)
		} else {
			return xaBeX64LoadFromMem(dstXloc, mty, bg, disp, fr, st)
		}
	} else if ((alEqual(mty, "i8") || alEqual(mty, "b1")) &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		sb := func() any { if alTruthy(swapBo) { return og }; return bg }()
		si := func() any { if alTruthy(swapBo) { return bg }; return og }()
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		if alEqual(mty, "b1") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			__th_3 := xaBeX64Emit([]any{28, rd, rd}, __th_2)
			__th_4 := xaBeX64Emit([]any{140, "ne", rd}, __th_3)
			__th_5 := xaBeX64Emit([]any{141, rd}, __th_4)
			return xaBeX64StoreGpr(dstXloc, rd, __th_5)
		} else if alTruthy(zextP) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rd, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rd, __th_3)
		}
	} else if ((alTruthy(xaBeX64W64P(mty)) ||
			(alTruthy(zextP) && (alEqual(mty, "i16") || alEqual(mty, "i32")))) &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		opc := func() any {
			if alEqual(mty, "i16") {
				return 246
			} else if alEqual(mty, "i32") {
				return 247
			} else {
				return 187
			}
		}()
		__th_1 := st
		__th_2 := xaBeX64Emit(
			[]any{
				opc,
				rd,
				func() any { if alTruthy(swapBo) { return og }; return bg }(),
				func() any { if alTruthy(swapBo) { return bg }; return og }(),
			},
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else {
		useT0 := ((dg < 0) && (!(alEqual(mty, "f64"))) && (!(alEqual(mty, "f32"))))
		areg := func() any { if alTruthy(useT0) { return xaBeX64PickGprTemp(nil) }; return 11 }()
		tmp0 := xaBeX64FrTmp0(fr)
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st0 := func() any { if alTruthy(useT0) { return xaBeX64Emit([]any{3, 5, tmp0, areg}, st) }; return st }()
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, st0) }; return xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0) }()
		st2 := func() any {
			if (alTruthy(zextP) && alEqual(mty, "i8")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{38, rd, areg, disp}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{135, rd, areg, disp}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if alEqual(mty, "i16") {
				return xaBeX64LoadI16Safe(dstXloc, areg, disp, zextP, fr, st1)
			} else {
				return xaBeX64LoadFromMem(dstXloc, mty, areg, disp, fr, st1)
			}
		}()
		if alTruthy(useT0) {
			return xaBeX64Emit([]any{2, areg, 5, tmp0}, st2)
		} else {
			return st2
		}
	}
}

// Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
func xaBeX64EmitLoad(dstXloc any, args any, dty any, atomP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitLoadEx(dstXloc, args, dty, atomP, nil, locMap, vmap, fr, dataMap, st)
}

// Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
func xaBeX64EmitScFence(fr any, st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
	return xaBeX64Emit([]any{73, 5, xaBeX64FrTmp2(fr), 11}, __th_2)
}

// Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
// preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
func xaBeX64EmitFence(ins any, args any, fr any, st any) any {
	ioOrd := xaAirVIoFenceOrd(args, xaAirInstAttrs(ins))
	if alEqual(ioOrd, "io-acq") {
		return xaBeX64Emit([]any{186, 0}, st)
	} else if alEqual(ioOrd, "io-rel") {
		return xaBeX64Emit([]any{186, 1}, st)
	} else if alEqual(ioOrd, "io-seq") {
		return xaBeX64Emit([]any{186, 2}, st)
	} else {
		ord := func() any {
			h := xaAirVGetAttr(xaAirInstAttrs(ins), "ord")
			if (h == nil) {
				return "sc"
			} else {
				return alStr(alTail(h))
			}
		}()
		if (alEqual(ord, "sc") || alEqual(ord, "acqrel")) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
			return xaBeX64Emit([]any{73, 5, xaBeX64FrTmp2(fr), 11}, __th_2)
		} else {
			return st
		}
	}
}

// Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
// trailing SC fence when sequential consistency is required.
func xaBeX64StoreToMem(ty any, baseReg any, disp any, opVal any, scP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	vx := func() any { if alTruthy(vVarP) { return xaBeX64OpXmmId(vXloc) }; return -1 }()
	st1 := func() any {
		if alEqual(ty, "f64") {
			if (vx >= 0) {
				return xaBeX64Emit([]any{96, baseReg, disp, vx}, st)
			} else {
				t0 := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64EmitXmmTmpSave(fr, 5, tmp1, t0, __th_1)
				__th_3 := xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{96, baseReg, disp, t0}, __th_3)
				return xaBeX64EmitXmmTmpRest(fr, t0, 5, tmp1, __th_4)
			}
		} else if alEqual(ty, "f32") {
			needCvt := ((!alTruthy(vVarP)) && (!(alEq(xaAirVOpTag(opVal), alSym("imm-i")))))
			if ((vx >= 0) && (!alTruthy(needCvt))) {
				return xaBeX64Emit([]any{115, baseReg, disp, vx}, st)
			} else {
				t0 := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				s0 := xaBeX64EmitXmmTmpSave(fr, 5, tmp1, t0, st)
				s1 := xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, s0)
				s2 := func() any { if alTruthy(needCvt) { return xaBeX64Emit([]any{117, t0, t0}, s1) }; return s1 }()
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{115, baseReg, disp, t0}, __th_1)
				return xaBeX64EmitXmmTmpRest(fr, t0, 5, tmp1, __th_2)
			}
		} else if alEqual(ty, "b1") {
			if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
				__th_4 := xaBeX64Emit([]any{140, "ne", 11}, __th_3)
				__th_5 := xaBeX64Emit([]any{141, 11}, __th_4)
				return xaBeX64Emit([]any{39, baseReg, disp, 11}, __th_5)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{28, t0, t0}, __th_3)
				__th_5 := xaBeX64Emit([]any{140, "ne", t0}, __th_4)
				__th_6 := xaBeX64Emit([]any{141, t0}, __th_5)
				__th_7 := xaBeX64Emit([]any{39, baseReg, disp, t0}, __th_6)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_7)
			}
		} else if alEqual(ty, "i8") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{39, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{39, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{39, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alEqual(ty, "i16") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{144, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{144, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{144, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alEqual(ty, "i32") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{136, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{136, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{136, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alTruthy(scP) {
			if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{73, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{73, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else {
			if (vg >= 0) {
				return xaBeX64Emit([]any{3, baseReg, disp, vg}, st)
			} else {
				imm32 := xaBeX64ConstI32IfOk(opVal, nil, dataMap)
				if (!(imm32 == nil)) {
					return xaBeX64Emit([]any{142, baseReg, disp, imm32}, st)
				} else if (!(baseReg == 11)) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{3, baseReg, disp, 11}, __th_2)
				} else {
					t0 := xaBeX64PickGprTemp([]any{baseReg})
					tmp1 := xaBeX64FrTmp1(fr)
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
					__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
					__th_4 := xaBeX64Emit([]any{3, baseReg, disp, t0}, __th_3)
					return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
				}
			}
		}
	}()
	if (alTruthy(scP) &&
		(alEqual(ty, "b1") ||
			alEqual(ty, "i8") ||
			alEqual(ty, "i16") ||
			alEqual(ty, "i32") ||
			alEqual(ty, "f32") ||
			alEqual(ty, "f64"))) {
		return xaBeX64EmitScFence(fr, st1)
	} else {
		return st1
	}
}

// Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
func xaBeX64EmitStore(args any, scP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	mty := alStr(func() any {
		if alTruthy(hasTy) {
			return xaAirVOpArg1(alHead(args))
		} else if alEq(xaAirVOpTag(opVal), alSym("var")) {
			if (xaAirRaVmapGet(vmap, xaAirVOpArg1(opVal)) == nil) {
				return "i64"
			} else {
				return "val"
			}
		} else {
			return "i64"
		}
	}())
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	if ((bg >= 0) && alTruthy(offImmP)) {
		return xaBeX64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, scP, locMap, vmap, fr, dataMap, st)
	} else if ((!alTruthy(scP)) &&
		alEqual(mty, "i8") &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		sb := func() any { if alTruthy(swapBo) { return og }; return bg }()
		si := func() any { if alTruthy(swapBo) { return bg }; return og }()
		if (vg >= 0) {
			return xaBeX64Emit([]any{41, sb, si, vg}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{41, sb, si, 11}, __th_2)
		}
	} else if ((!alTruthy(scP)) &&
		alTruthy(xaBeX64W64P(mty)) &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		sb := func() any { if alTruthy(swapBo) { return og }; return bg }()
		si := func() any { if alTruthy(swapBo) { return bg }; return og }()
		if (vg >= 0) {
			return xaBeX64Emit([]any{188, sb, si, vg}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{188, sb, si, 11}, __th_2)
		}
	} else if ((!alTruthy(scP)) &&
		(!(alEqual(mty, "b1"))) &&
		((vg >= 0) ||
			(alTruthy(xaBeX64W64P(mty)) && (!(xaBeX64ConstI32IfOk(opVal, nil, dataMap) == nil))))) {
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st) }; return xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, st) }()
		return xaBeX64StoreToMem(mty, 11, disp, opVal, nil, locMap, vmap, fr, dataMap, st1)
	} else {
		areg := xaBeX64PickGprTemp(func() any { if (vg >= 0) { return []any{vg} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st0 := xaBeX64Emit([]any{3, 5, tmp0, areg}, st)
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, st0) }; return xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0) }()
		__th_1 := st1
		__th_2 := xaBeX64StoreToMem(mty, areg, disp, opVal, scP, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_2)
	}
}

// Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
func xaBeX64EmitIdxAddrClean(areg any, opBase any, opIdx any, opSc any, opDisp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	scVarP := ((!(opSc == nil)) && alEq(xaAirVOpTag(opSc), alSym("var")))
	sg := func() any { if alTruthy(scVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) }; return -1 }()
	dispVarP := ((!(opDisp == nil)) && alEq(xaAirVOpTag(opDisp), alSym("var")))
	dg := func() any { if alTruthy(dispVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr)) }; return -1 }()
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
	dispImmOk := alOr(
		(opDisp == nil),
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(opDisp), alSym("imm-i")),
				func() any {
					return xaBeX64I32Fits(xaAirVOpArg1(opDisp))
				},
			)
		},
	)
	dispVal := func() any {
		if (opDisp == nil) {
			return 0
		} else if alTruthy(dispImmOk) {
			return xaAirVOpArg1(opDisp)
		} else {
			return 0
		}
	}()
	forb0 := func() any { if (bg >= 0) { return []any{areg, bg} }; return []any{areg} }()
	forb1 := func() any { if (sg >= 0) { return alCons(sg, forb0) }; return forb0 }()
	forb := func() any { if (dg >= 0) { return alCons(dg, forb1) }; return forb1 }()
	t0 := xaBeX64PickGprTemp(forb)
	tmp1 := xaBeX64FrTmp1(fr)
	st0 := xaBeX64Emit([]any{3, 5, tmp1, t0}, st)
	st1 := xaBeX64LoadOpGpr(opIdx, t0, locMap, vmap, fr, nil, dataMap, st0)
	st2 := func() any {
		if (scVal == 1) {
			return st1
		} else if (scVal == 2) {
			return xaBeX64Emit([]any{34, t0, 1}, st1)
		} else if (scVal == 4) {
			return xaBeX64Emit([]any{34, t0, 2}, st1)
		} else if (scVal == 8) {
			return xaBeX64Emit([]any{34, t0, 3}, st1)
		} else if ((scVal >= 0) && alTruthy(xaBeX64I32Fits(scVal))) {
			return xaBeX64Emit([]any{77, t0, t0, scVal}, st1)
		} else {
			__th_1 := st1
			__th_2 := xaBeX64LoadOpGpr(opSc, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{37, t0, 11}, __th_2)
		}
	}()
	st3 := func() any {
		if ((!(opDisp == nil)) && (!alTruthy(dispImmOk))) {
			__th_1 := st2
			__th_2 := xaBeX64LoadOpGpr(opDisp, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{23, t0, 11}, __th_2)
		} else {
			return st2
		}
	}()
	st4 := func() any {
		__th_1 := st3
		__th_2 := xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeX64Emit([]any{23, areg, t0}, __th_2)
	}()
	st5 := func() any { if (alTruthy(dispImmOk) && (!(dispVal == 0))) { return xaBeX64Emit([]any{11, areg, dispVal}, st4) }; return st4 }()
	return xaBeX64Emit([]any{2, t0, 5, tmp1}, st5)
}

// Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
func xaBeX64SibDispVal(opDisp any) any {
	if (opDisp == nil) {
		return 0
	} else if (alEq(xaAirVOpTag(opDisp), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opDisp)))) {
		return xaAirVOpArg1(opDisp)
	} else {
		return nil
	}
}

// Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
func xaBeX64ImmScale(opSc any) any {
	if (opSc == nil) {
		return 8
	} else if alEq(xaAirVOpTag(opSc), alSym("imm-i")) {
		return xaAirVOpArg1(opSc)
	} else {
		return -1
	}
}

// Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index).
func xaBeX64SibRegsOkP(bg any, ig any) any {
	return ((bg >= 0) && (!(bg == 11)) && (ig >= 0) && (!(ig == 11)) && (!(ig == 4)))
}

// Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled.
func xaBeX64LeaScaleP(sc any) any {
	return ((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8) || (sc == 16))
}

// r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
// indexed f64/f32 access needs no saved temporary.
func xaBeX64EmitLeaScaled(bg any, ig any, sc any, st any) any {
	if (sc == 16) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{148, 11, ig, ig, 0, 0}, __th_1)
		return xaBeX64Emit([]any{148, 11, bg, 11, 3, 0}, __th_2)
	} else {
		return xaBeX64Emit(
			[]any{
				148,
				11,
				bg,
				ig,
				func() any {
					if (sc == 1) {
						return 0
					} else if (sc == 2) {
						return 1
					} else if (sc == 4) {
						return 2
					} else {
						return 3
					}
				}(),
				0,
			},
			st,
		)
	}
}

// Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
func xaBeX64EmitLoadxEx(dstXloc any, args any, dty any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opIdx := nth(1, rem)
	nrem := xaListLen(rem)
	opSc := func() any { if (nrem >= 3) { return nth(2, rem) }; return nil }()
	opDisp := func() any { if (nrem >= 4) { return nth(3, rem) }; return nil }()
	dg := xaBeX64OpGprId(dstXloc)
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeX64ImmScale(opSc)
	dispVal := xaBeX64SibDispVal(opDisp)
	sibBoth := xaBeX64SibRegsOkP(bg, ig)
	sibLoadIdx := ((!alTruthy(sibBoth)) && (bg >= 0) && (!(bg == 11)) && (ig < 0))
	sibLoadBase := ((!alTruthy(sibBoth)) && (bg < 0) && (ig >= 0) && (!(ig == 11)) && (!((ig & 7) == 4)))
	sibOk := alAnd(
		(!(dispVal == nil)),
		func() any {
			return alOr(sibBoth, func() any { return alOr(sibLoadIdx, func() any { return sibLoadBase }) })
		},
	)
	sibB := func() any { if alTruthy(sibLoadBase) { return 11 }; return bg }()
	sibI := func() any { if alTruthy(sibLoadIdx) { return 11 }; return ig }()
	if (alTruthy(sibOk) &&
		(scVal == 8) &&
		(alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr"))) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{44, rd, sibB, sibI} }; return []any{44, rd, sibB, sibI, dispVal} }(),
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else if (alTruthy(sibOk) && (scVal == 1) && alTruthy(xaBeX64W64P(mty))) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{187, rd, sibB, sibI} }; return []any{187, rd, sibB, sibI, dispVal} }(),
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else if (alTruthy(sibOk) && (scVal == 4) && alEqual(mty, "i32")) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		opc := func() any { if alTruthy(zextP) { return 42 }; return 120 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{opc, rd, sibB, sibI} }; return []any{opc, rd, sibB, sibI, dispVal} }(),
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else if (alTruthy(sibOk) &&
		(scVal == 1) &&
		(alEqual(mty, "i32") || (alTruthy(zextP) && alEqual(mty, "i16")))) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		opc := func() any { if alEqual(mty, "i16") { return 246 }; return 247 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		st1 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{opc, rd, sibB, sibI} }; return []any{opc, rd, sibB, sibI, dispVal} }(),
			st0,
		)
		st2 := func() any { if alTruthy(zextP) { return st1 }; return xaBeX64WrapRegWidth(rd, "i32", true, st1) }()
		return xaBeX64StoreGpr(dstXloc, rd, st2)
	} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "i8")) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		if alTruthy(zextP) {
			__th_1 := st0
			__th_2 := xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{40, rd, sibB, sibI} }; return []any{40, rd, sibB, sibI, dispVal} }(),
				__th_1,
			)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{40, rd, sibB, sibI} }; return []any{40, rd, sibB, sibI, dispVal} }(),
				__th_1,
			)
			__th_3 := xaBeX64WrapRegWidth(rd, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rd, __th_3)
		}
	} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "b1") && (dg >= 0)) {
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{40, dg, sibB, sibI} }; return []any{40, dg, sibB, sibI, dispVal} }(),
			__th_1,
		)
		__th_3 := xaBeX64Emit([]any{28, dg, dg}, __th_2)
		__th_4 := xaBeX64Emit([]any{140, "ne", dg}, __th_3)
		return xaBeX64Emit([]any{141, dg}, __th_4)
	} else if ((alEqual(mty, "f64") || alEqual(mty, "f32")) &&
		alTruthy(sibBoth) &&
		(!(dispVal == nil)) &&
		(xaBeX64OpXmmId(dstXloc) >= 0) &&
		((scVal == 1) || (scVal == 2) || (scVal == 4) || (scVal == 8))) {
		return xaBeX64Emit(
			[]any{
				func() any { if alEqual(mty, "f64") { return 196 }; return 197 }(),
				xaBeX64OpXmmId(dstXloc),
				bg,
				ig,
				dispVal,
				func() any {
					if (scVal == 1) {
						return 0
					} else if (scVal == 2) {
						return 1
					} else if (scVal == 4) {
						return 2
					} else {
						return 3
					}
				}(),
			},
			st,
		)
	} else if ((alEqual(mty, "f64") || alEqual(mty, "f32")) &&
		alTruthy(sibBoth) &&
		(!(dispVal == nil)) &&
		alTruthy(xaBeX64LeaScaleP(scVal))) {
		return xaBeX64LoadFromMem(dstXloc, mty, 11, dispVal, fr, xaBeX64EmitLeaScaled(bg, ig, scVal, st))
	} else {
		useT0 := ((dg < 0) && (!(alEqual(mty, "f64"))) && (!(alEqual(mty, "f32"))))
		areg := func() any { if alTruthy(useT0) { return xaBeX64PickGprTemp(nil) }; return 11 }()
		tmp0 := xaBeX64FrTmp0(fr)
		st0 := func() any { if alTruthy(useT0) { return xaBeX64Emit([]any{3, 5, tmp0, areg}, st) }; return st }()
		lsh := func() any {
			if (scVal == 1) {
				return 0
			} else if (scVal == 2) {
				return 1
			} else if (scVal == 4) {
				return 2
			} else if (scVal == 8) {
				return 3
			} else {
				return -1
			}
		}()
		st1 := func() any { if ((!alTruthy(useT0)) && alTruthy(sibBoth) && (!(dispVal == nil)) && (lsh >= 0)) { return xaBeX64Emit([]any{148, 11, bg, ig, lsh, dispVal}, st0) }; return xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st0) }()
		st2 := func() any {
			if (alTruthy(zextP) && alEqual(mty, "i8")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{38, rd, areg, 0}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{135, rd, areg, 0}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if alEqual(mty, "i16") {
				return xaBeX64LoadI16Safe(dstXloc, areg, 0, zextP, fr, st1)
			} else {
				return xaBeX64LoadFromMem(dstXloc, mty, areg, 0, fr, st1)
			}
		}()
		if alTruthy(useT0) {
			return xaBeX64Emit([]any{2, areg, 5, tmp0}, st2)
		} else {
			return st2
		}
	}
}

// Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`.
func xaBeX64EmitLoadx(dstXloc any, args any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitLoadxEx(dstXloc, args, dty, nil, locMap, vmap, fr, dataMap, st)
}

// Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
func xaBeX64EmitStorex(args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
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
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeX64ImmScale(opSc)
	dispVal := xaBeX64SibDispVal(opDisp)
	sibBoth := xaBeX64SibRegsOkP(bg, ig)
	sibLoadIdx := ((!alTruthy(sibBoth)) && (bg >= 0) && (!(bg == 11)) && (ig < 0) && (vg >= 0) && (!(vg == 11)))
	sibLoadBase := ((!alTruthy(sibBoth)) &&
		(bg < 0) &&
		(ig >= 0) &&
		(!(ig == 11)) &&
		(!((ig & 7) == 4)) &&
		(vg >= 0) &&
		(!(vg == 11)))
	sibOk := alAnd(
		(!(dispVal == nil)),
		func() any {
			return alOr(sibBoth, func() any { return alOr(sibLoadIdx, func() any { return sibLoadBase }) })
		},
	)
	sibOp := func() any {
		if (alTruthy(sibOk) &&
			(scVal == 8) &&
			(alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr"))) {
			return 45
		} else if (alTruthy(sibOk) && (scVal == 1) && alTruthy(xaBeX64W64P(mty))) {
			return 188
		} else if (alTruthy(sibOk) && (scVal == 4) && alEqual(mty, "i32")) {
			return 43
		} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "i32")) {
			return 248
		} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "i8")) {
			return 41
		} else {
			return 0
		}
	}()
	if (sibOp > 0) {
		if alTruthy(sibLoadIdx) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, 11, vg} }; return []any{sibOp, bg, 11, vg, dispVal} }(),
				__th_2,
			)
		} else if alTruthy(sibLoadBase) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, 11, ig, vg} }; return []any{sibOp, 11, ig, vg, dispVal} }(),
				__th_2,
			)
		} else if (vg >= 0) {
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, ig, vg} }; return []any{sibOp, bg, ig, vg, dispVal} }(),
				st,
			)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, ig, 11} }; return []any{sibOp, bg, ig, 11, dispVal} }(),
				__th_2,
			)
		}
	} else if ((alEqual(mty, "f64") || alEqual(mty, "f32")) &&
		alTruthy(vVarP) &&
		(xaBeX64OpXmmId(vXloc) >= 0) &&
		alTruthy(sibBoth) &&
		(!(dispVal == nil)) &&
		alTruthy(xaBeX64LeaScaleP(scVal))) {
		return xaBeX64StoreToMem(
			mty,
			11,
			dispVal,
			opVal,
			nil,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeX64EmitLeaScaled(bg, ig, scVal, st),
		)
	} else if ((alEqual(mty, "f64") || alEqual(mty, "f32")) &&
		alTruthy(vVarP) &&
		(xaBeX64OpXmmId(vXloc) >= 0)) {
		__th_1 := st
		__th_2 := xaBeX64EmitIdxAddrClean(11, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64StoreToMem(mty, 11, 0, opVal, nil, locMap, vmap, fr, dataMap, __th_2)
	} else if ((vg >= 0) &&
		(!(vg == 11)) &&
		alTruthy(sibBoth) &&
		(!(dispVal == nil)) &&
		alTruthy(xaBeX64LeaScaleP(scVal)) &&
		(alEqual(mty, "i64") ||
			alEqual(mty, "val") ||
			alEqual(mty, "ptr") ||
			alEqual(mty, "i32") ||
			alEqual(mty, "i16"))) {
		return xaBeX64StoreToMem(
			mty,
			11,
			dispVal,
			opVal,
			nil,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeX64EmitLeaScaled(bg, ig, scVal, st),
		)
	} else {
		areg := xaBeX64PickGprTemp(func() any { if (vg >= 0) { return []any{vg} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, areg}, __th_1)
		__th_3 := xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64StoreToMem(mty, areg, 0, opVal, nil, locMap, vmap, fr, dataMap, __th_3)
		return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_4)
	}
}

// Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
// active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
func xaBeX64EmitStoreWb(args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) }; return -1 }()
	tmp0 := xaBeX64FrTmp0(fr)
	lskipR := xaBeX64NewLbl(".Lwbs_", st)
	lskip := alHead(lskipR)
	lcallR := xaBeX64NewLbl(".Lwbc_", alTail(lskipR))
	lcall := alHead(lcallR)
	st0 := alTail(lcallR)
	st1 := func() any {
		if (vg == 7) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, 7}, __th_1)
			__th_3 := xaBeX64EmitAddrAdd(7, opBase, opOff, locMap, vmap, fr, dataMap, __th_2)
			return xaBeX64Emit([]any{2, 6, 5, tmp0}, __th_3)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64EmitAddrAdd(7, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64LoadOpGpr(opVal, 6, locMap, vmap, fr, nil, dataMap, __th_2)
		}
	}()
	__th_1 := st1
	__th_2 := xaBeX64Emit([]any{3, 7, 0, 6}, __th_1)
	__th_3 := xaBeX64Emit([]any{1, 0, 6}, __th_2)
	__th_4 := xaBeX64Emit([]any{31, 0, 7}, __th_3)
	__th_5 := xaBeX64Emit([]any{5, "e", lskip}, __th_4)
	__th_6 := xaBeX64Emit([]any{10, 0, 7}, __th_5)
	__th_7 := xaBeX64Emit([]any{5, "e", lskip}, __th_6)
	__th_8 := xaBeX64Emit([]any{70, 10, 16}, __th_7)
	__th_9 := xaBeX64Emit([]any{1, 11, 7}, __th_8)
	__th_10 := xaBeX64Emit([]any{24, 11, 10}, __th_9)
	__th_11 := xaBeX64Emit([]any{70, 10, 32}, __th_10)
	__th_12 := xaBeX64Emit([]any{22, 11, 10}, __th_11)
	__th_13 := xaBeX64Emit([]any{5, "ae", lcall}, __th_12)
	__th_14 := xaBeX64Emit([]any{70, 10, 65496}, __th_13)
	__th_15 := xaBeX64Emit([]any{28, 10, 10}, __th_14)
	__th_16 := xaBeX64Emit([]any{5, "ne", lcall}, __th_15)
	__th_17 := xaBeX64Emit([]any{0, lskip}, __th_16)
	__th_18 := xaBeX64EmitCold([]any{0, lcall}, __th_17)
	__th_19 := xaBeX64EmitCold([]any{9, "rt_rem_slot"}, __th_18)
	return xaBeX64EmitCold([]any{7, lskip}, __th_19)
}

// Indexes the RA cold-safepoint save plan by linear instruction position.
func xaBeX64SavePlanMap(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaBeX64SavePlanMap(alTail(plan), alPut(m, alHead(alHead(plan)), alTail(alHead(plan))))
	}
}

// Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
func xaBeX64CspSaves(ctx any, ipos any) any {
	if (alLen(ctx) > 11) {
		return alGet(alAt(ctx, 11), ipos)
	} else {
		return nil
	}
}

// Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
func xaBeX64PairsMaxRaw(pairs any, mx any) any {
	if (pairs == nil) {
		return mx
	} else if alTruthy(xaAirRaRawSlotP(nth(1, alHead(pairs)))) {
		return xaBeX64PairsMaxRaw(alTail(pairs), xaBeX64Max2(mx, nth(1, nth(1, alHead(pairs)))))
	} else {
		return xaBeX64PairsMaxRaw(alTail(pairs), mx)
	}
}

// Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
func xaBeX64PlanMaxRaw(plan any, mx any) any {
	if (plan == nil) {
		return mx
	} else {
		return xaBeX64PlanMaxRaw(alTail(plan), xaBeX64PairsMaxRaw(alTail(alHead(plan)), mx))
	}
}

// Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
// preserve into its save slot (GPRs by mov, FP values by movsd).
func xaBeX64EmitCspSavesCold(saves any, fr any, st any) any {
	return xaBeX64EmitCspSavesIn(true, saves, fr, st)
}

// Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
// reset to nil so no stale root outlives the call.
func xaBeX64EmitCspRestoresCold(saves any, fr any, st any) any {
	return xaBeX64EmitCspRestoresIn(true, saves, fr, st)
}

// Emit `ins` onto the out-of-line cold stream when `cold-p`, else inline.
func xaBeX64EmitIn(coldP any, ins any, st any) any {
	if alTruthy(coldP) {
		return xaBeX64EmitCold(ins, st)
	} else {
		return xaBeX64Emit(ins, st)
	}
}

// Emit the save-slot stores of a cold safepoint's live caller-saved registers (GPRs by mov, FP values by movsd), on
// the cold stream when `cold-p` (an `l.alloc` slow path) or inline (a call that is itself in a cold block).
func xaBeX64EmitCspSavesIn(coldP any, saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		sv := alHead(saves)
		rx := xaBeX64ResolveLoc(nth(0, sv), fr)
		sx := xaBeX64ResolveLoc(nth(1, sv), fr)
		return xaBeX64EmitCspSavesIn(
			coldP,
			alTail(saves),
			fr,
			xaBeX64EmitIn(
				coldP,
				func() any { if alEq(alHead(rx), alSym("xmm")) { return []any{96, 5, alTail(sx), alTail(rx)} }; return []any{3, 5, alTail(sx), alTail(rx)} }(),
				st,
			),
		)
	}
}

// Emit the reloads of a cold safepoint's saved registers after its call, resetting each GC save slot to nil so no
// stale root outlives the call; cold stream or inline as in `xa-be-x64-emit-csp-saves-in`.
func xaBeX64EmitCspRestoresIn(coldP any, saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		sv := alHead(saves)
		rx := xaBeX64ResolveLoc(nth(0, sv), fr)
		sx := xaBeX64ResolveLoc(nth(1, sv), fr)
		st1 := xaBeX64EmitIn(
			coldP,
			func() any { if alEq(alHead(rx), alSym("xmm")) { return []any{95, alTail(rx), 5, alTail(sx)} }; return []any{2, alTail(rx), 5, alTail(sx)} }(),
			st,
		)
		return xaBeX64EmitCspRestoresIn(
			coldP,
			alTail(saves),
			fr,
			func() any { if alTruthy(xaAirRaGcSlotP(nth(1, sv))) { return xaBeX64EmitIn(coldP, []any{142, 5, alTail(sx), 7}, st1) }; return st1 }(),
		)
	}
}

// Lower a `c` op (`call*`). A call in a cold block is a cold safepoint: the caller-saved registers live across it
// (the RA save plan at `ipos`) are stored before its argument setup and reloaded after its results are received.
func xaBeX64LowerInstOpC(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	saves := xaBeX64CspSaves(ctx, ipos)
	st0 := xaBeX64EmitCspSavesIn(nil, saves, fr, st)
	return xaBeX64EmitCspRestoresIn(
		nil,
		saves,
		fr,
		func() any { if ((alEqual(opstr, "call") || alEqual(opstr, "call.u")) && (!(xaAirIntAbiAttr(ins) == nil))) { return xaBeX64LowerAbiCall(ins, ctx, st0, args, dsts, dataMap, locMap, vmap, fr, valtbl) }; return xaBeX64LowerCallOp(ins, ctx, st0, opstr, args, dsts, dataMap, locMap, vmap, fr, valtbl) }(),
	)
}

// Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32.
func xaBeX64EmitAllocHdr(rDst any, hdr any, st any) any {
	if alTruthy(xaBeX64I32Fits(hdr)) {
		return xaBeX64Emit([]any{142, rDst, 0, hdr}, st)
	} else {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{4, 11, hdr}, __th_1)
		return xaBeX64Emit([]any{3, rDst, 0, 11}, __th_2)
	}
}

// Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
// batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
func xaBeX64EmitAllocConstFast(dstXloc any, n any, ntot any, hdr any, batchMemberP any, saves any, fr any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	rDst := func() any { if (dg >= 0) { return dg }; return 0 }()
	if alTruthy(batchMemberP) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{1, rDst, 12}, __th_1)
		__th_3 := xaBeX64Emit([]any{11, 12, n}, __th_2)
		__th_4 := xaBeX64EmitAllocHdr(rDst, hdr, __th_3)
		return xaBeX64StoreGpr(dstXloc, rDst, __th_4)
	} else {
		lslowR := xaBeX64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{14, 11, 12, ntot}, __th_1)
			__th_3 := xaBeX64Emit([]any{22, 11, 13}, __th_2)
			__th_4 := xaBeX64Emit([]any{5, "a", lslow}, __th_3)
			__th_5 := xaBeX64Emit([]any{1, rDst, 12}, __th_4)
			return xaBeX64Emit(
				func() any { if (ntot == n) { return []any{1, 12, 11} }; return []any{11, 12, n} }(),
				__th_5,
			)
		}()
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64EmitCold([]any{0, lslow}, __th_1)
			__th_3 := xaBeX64EmitCspSavesCold(saves, fr, __th_2)
			__th_4 := xaBeX64EmitCold([]any{4, 7, ntot}, __th_3)
			__th_5 := xaBeX64EmitCold([]any{9, "rt_alloc"}, __th_4)
			return xaBeX64EmitCspRestoresCold(saves, fr, __th_5)
		}()
		st3 := func() any { if (ntot > n) { return xaBeX64EmitCold([]any{14, 12, 0, n}, st2) }; return st2 }()
		st4 := func() any { if (rDst == 0) { return st3 }; return xaBeX64EmitCold([]any{1, rDst, 0}, st3) }()
		st5 := func() any {
			__th_1 := st4
			__th_2 := xaBeX64EmitCold([]any{7, ldone}, __th_1)
			__th_3 := xaBeX64Emit([]any{0, ldone}, __th_2)
			return xaBeX64EmitAllocHdr(rDst, hdr, __th_3)
		}()
		return xaBeX64StoreGpr(dstXloc, rDst, st5)
	}
}

// Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
// cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
func xaBeX64EmitAlloc(dstXloc any, args any, attrs any, fillP any, valtbl any, locMap any, vmap any, fr any, dataMap any, saves any, st any) any {
	opSz := nth(0, args)
	opHdr := nth(1, args)
	szImmP := alAnd(
		alEq(xaAirVOpTag(opSz), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opSz))
		},
	)
	immRawSz := func() any { if alTruthy(szImmP) { return xaAirVOpArg1(opSz) }; return 0 }()
	immOob := alAnd(szImmP, func() any { return ((immRawSz < 0) || (immRawSz > 536870912)) })
	immEffSz := func() any {
		if (alTruthy(szImmP) && (!alTruthy(immOob))) {
			a := xaBeX64AlignUp(immRawSz, 8)
			if (a < 8) {
				return 8
			} else {
				return a
			}
		} else {
			return 0
		}
	}()
	constFastP := alAnd(
		(!alTruthy(fillP)),
		func() any {
			return alAnd(
				szImmP,
				func() any {
					return ((!alTruthy(immOob)) &&
						(immRawSz > 0) &&
						(alMod(immRawSz, 8) == 0) &&
						alEq(xaAirVOpTag(opHdr), alSym("imm-i")))
				},
			)
		},
	)
	if alTruthy(constFastP) {
		batchMemberP := xaBeX64AttrFlagP(attrs, "alloc-batch-member")
		btH := xaAirVGetAttr(attrs, "alloc-batch-total")
		ntot := func() any { if ((!(btH == nil)) && numberp(alTail(btH)) && (alTail(btH) >= immEffSz) && (alTail(btH) <= 32768)) { return alTail(btH) }; return immEffSz }()
		return xaBeX64EmitAllocConstFast(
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
		lslowR := xaBeX64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		tmp0 := xaBeX64FrTmp0(fr)
		tmp1 := xaBeX64FrTmp1(fr)
		tmp2 := xaBeX64FrTmp2(fr)
		tmp3 := xaBeX64FrTmp3(fr)
		fillStageOff := xaBeX64StageSlotOff(fr, 0)
		fillSlot := func() any { if alTruthy(valFillP) { return fillStageOff }; return tmp2 }()
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64LoadOpGpr(opSz, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{3, 5, tmp0, 11}, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opHdr, 11, locMap, vmap, fr, nil, dataMap, __th_3)
			return xaBeX64Emit([]any{3, 5, tmp1, 11}, __th_4)
		}()
		st2a := func() any {
			if alTruthy(fillP) {
				__th_1 := st1
				__th_2 := xaBeX64LoadOpGpr(opFill, 11, locMap, vmap, fr, valFillP, dataMap, __th_1)
				return xaBeX64Emit([]any{3, 5, fillSlot, 11}, __th_2)
			} else {
				return st1
			}
		}()
		st2 := func() any {
			__th_1 := st2a
			__th_2 := xaBeX64Emit([]any{2, 0, 5, tmp0}, __th_1)
			return xaBeX64Emit([]any{2, 1, 5, tmp1}, __th_2)
		}()
		st3 := func() any {
			if alTruthy(immOob) {
				return xaBeX64Emit([]any{7, lslow}, st2)
			} else if alTruthy(szImmP) {
				__th_1 := st2
				__th_2 := xaBeX64Emit([]any{4, 11, immEffSz}, __th_1)
				__th_3 := xaBeX64Emit([]any{3, 5, tmp0, 11}, __th_2)
				return xaBeX64Emit([]any{14, 11, 12, immEffSz}, __th_3)
			} else {
				lnzR := xaBeX64NewLbl(".Laln0_", st2)
				lnz := alHead(lnzR)
				__th_1 := alTail(lnzR)
				__th_2 := xaBeX64Emit([]any{10, 0, 536870912}, __th_1)
				__th_3 := xaBeX64Emit([]any{5, "a", lslow}, __th_2)
				__th_4 := xaBeX64Emit([]any{10, 0, 0}, __th_3)
				__th_5 := xaBeX64Emit([]any{5, "g", lnz}, __th_4)
				__th_6 := xaBeX64Emit([]any{4, 0, 8}, __th_5)
				__th_7 := xaBeX64Emit([]any{0, lnz}, __th_6)
				__th_8 := xaBeX64Emit([]any{11, 0, 7}, __th_7)
				__th_9 := xaBeX64Emit([]any{31, 0, -8}, __th_8)
				__th_10 := xaBeX64Emit([]any{3, 5, tmp0, 0}, __th_9)
				__th_11 := xaBeX64Emit([]any{1, 11, 12}, __th_10)
				return xaBeX64Emit([]any{23, 11, 0}, __th_11)
			}
		}()
		st4 := func() any {
			if alTruthy(immOob) {
				return st3
			} else {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{22, 11, 13}, __th_1)
				__th_3 := xaBeX64Emit([]any{5, "a", lslow}, __th_2)
				__th_4 := xaBeX64Emit([]any{1, 0, 12}, __th_3)
				__th_5 := xaBeX64Emit([]any{1, 12, 11}, __th_4)
				return xaBeX64Emit([]any{3, 0, 0, 1}, __th_5)
			}
		}()
		st5 := func() any {
			__th_1 := st4
			__th_2 := xaBeX64EmitCold([]any{0, lslow}, __th_1)
			__th_3 := xaBeX64EmitCspSavesCold(saves, fr, __th_2)
			__th_4 := xaBeX64EmitCold([]any{2, 7, 5, tmp0}, __th_3)
			__th_5 := xaBeX64EmitCold([]any{9, "rt_alloc"}, __th_4)
			__th_6 := xaBeX64EmitCspRestoresCold(saves, fr, __th_5)
			__th_7 := xaBeX64EmitCold([]any{2, 1, 5, tmp1}, __th_6)
			__th_8 := xaBeX64EmitCold([]any{3, 0, 0, 1}, __th_7)
			return xaBeX64EmitCold([]any{7, ldone}, __th_8)
		}()
		st6 := xaBeX64Emit([]any{0, ldone}, st5)
		if (!alTruthy(fillP)) {
			return xaBeX64StoreGpr(dstXloc, 0, st6)
		} else {
			return xaBeX64EmitAllocFillPost(
				dstXloc,
				opHdr,
				valFillP,
				tmp0,
				tmp1,
				tmp2,
				tmp3,
				fillSlot,
				fillStageOff,
				st6,
			)
		}
	}
}

// Fill the freshly-bumped object's body [rax+8 .. rax+size-8] from `fill-slot`, then (when fill is a heap val)
// emit an rt_rem_slot write-barrier loop so an old-gen or arena-rooted allocation remains sound.
func xaBeX64EmitAllocFillPost(dstXloc any, opHdr any, valFillP any, tmp0 any, tmp1 any, tmp2 any, tmp3 any, fillSlot any, fillStageOff any, st6 any) any {
	lloopR := xaBeX64NewLbl(".Lalfill_", st6)
	lloop := alHead(lloopR)
	lfendR := xaBeX64NewLbl(".Lalfdn_", alTail(lloopR))
	lfend := alHead(lfendR)
	st7 := func() any {
		__th_1 := alTail(lfendR)
		__th_2 := xaBeX64Emit([]any{2, 1, 5, tmp0}, __th_1)
		__th_3 := xaBeX64Emit([]any{2, 2, 5, fillSlot}, __th_2)
		__th_4 := xaBeX64Emit([]any{14, 8, 0, 8}, __th_3)
		__th_5 := xaBeX64Emit([]any{1, 9, 0}, __th_4)
		__th_6 := xaBeX64Emit([]any{23, 9, 1}, __th_5)
		__th_7 := xaBeX64Emit([]any{0, lloop}, __th_6)
		__th_8 := xaBeX64Emit([]any{22, 8, 9}, __th_7)
		__th_9 := xaBeX64Emit([]any{5, "ae", lfend}, __th_8)
		__th_10 := xaBeX64Emit([]any{3, 8, 0, 2}, __th_9)
		__th_11 := xaBeX64Emit([]any{11, 8, 8}, __th_10)
		__th_12 := xaBeX64Emit([]any{7, lloop}, __th_11)
		return xaBeX64Emit([]any{0, lfend}, __th_12)
	}()
	if ((!alTruthy(valFillP)) ||
		(alEq(xaAirVOpTag(opHdr), alSym("imm-i")) &&
			(!(alTruthy(xaAirVHdrKindHasValP(alMod(xaAirVOpArg1(opHdr), 256))))))) {
		return xaBeX64StoreGpr(dstXloc, 0, st7)
	} else {
		return xaBeX64EmitAllocFillWb(dstXloc, opHdr, tmp1, tmp2, tmp3, fillStageOff, st7)
	}
}

// When the fill value is a heap val and the allocation is old-gen (rt_alloc_large) or arena-rooted,
// walk the filled slots emitting rt_rem_slot write barriers to keep remembered sets sound.
func xaBeX64EmitAllocFillWb(dstXloc any, opHdr any, tmp1 any, tmp2 any, tmp3 any, fillStageOff any, st7 any) any {
	lwbR := xaBeX64NewLbl(".Lalwb_", st7)
	lwb := alHead(lwbR)
	lwbnR := xaBeX64NewLbl(".Lalwbn_", alTail(lwbR))
	lwbn := alHead(lwbnR)
	lwbdnR := xaBeX64NewLbl(".Lalwbdn_", alTail(lwbnR))
	lwbdn := alHead(lwbdnR)
	lskipR := xaBeX64NewLbl(".Lalwbsk_", alTail(lwbdnR))
	lskip := alHead(lskipR)
	wbStart := func() any { if (alEq(xaAirVOpTag(opHdr), alSym("imm-i")) && (alMod(xaAirVOpArg1(opHdr), 256) == 104)) { return 16 }; return 8 }()
	st8 := func() any {
		__th_1 := alTail(lskipR)
		__th_2 := xaBeX64Emit([]any{1, 11, 2}, __th_1)
		__th_3 := xaBeX64Emit([]any{31, 11, 7}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "e", lskip}, __th_3)
		__th_5 := xaBeX64Emit([]any{10, 11, 7}, __th_4)
		__th_6 := xaBeX64Emit([]any{5, "e", lskip}, __th_5)
		__th_7 := xaBeX64Emit([]any{70, 8, 16}, __th_6)
		__th_8 := xaBeX64Emit([]any{1, 11, 0}, __th_7)
		__th_9 := xaBeX64Emit([]any{24, 11, 8}, __th_8)
		__th_10 := xaBeX64Emit([]any{70, 8, 32}, __th_9)
		__th_11 := xaBeX64Emit([]any{22, 11, 8}, __th_10)
		__th_12 := xaBeX64Emit([]any{5, "ae", lwb}, __th_11)
		__th_13 := xaBeX64Emit([]any{70, 11, 65496}, __th_12)
		__th_14 := xaBeX64Emit([]any{28, 11, 11}, __th_13)
		__th_15 := xaBeX64Emit([]any{5, "ne", lwb}, __th_14)
		__th_16 := xaBeX64Emit([]any{7, lskip}, __th_15)
		__th_17 := xaBeX64Emit([]any{0, lwb}, __th_16)
		__th_18 := xaBeX64Emit([]any{3, 5, tmp1, 0}, __th_17)
		__th_19 := xaBeX64Emit([]any{14, 8, 0, wbStart}, __th_18)
		__th_20 := xaBeX64Emit([]any{3, 5, tmp2, 8}, __th_19)
		__th_21 := xaBeX64Emit([]any{3, 5, tmp3, 9}, __th_20)
		__th_22 := xaBeX64Emit([]any{0, lwbn}, __th_21)
		__th_23 := xaBeX64Emit([]any{2, 8, 5, tmp2}, __th_22)
		__th_24 := xaBeX64Emit([]any{2, 9, 5, tmp3}, __th_23)
		__th_25 := xaBeX64Emit([]any{22, 8, 9}, __th_24)
		__th_26 := xaBeX64Emit([]any{5, "ae", lwbdn}, __th_25)
		__th_27 := xaBeX64Emit([]any{1, 7, 8}, __th_26)
		__th_28 := xaBeX64Emit([]any{2, 6, 5, fillStageOff}, __th_27)
		__th_29 := xaBeX64Emit([]any{9, "rt_rem_slot"}, __th_28)
		__th_30 := xaBeX64Emit([]any{2, 8, 5, tmp2}, __th_29)
		__th_31 := xaBeX64Emit([]any{11, 8, 8}, __th_30)
		__th_32 := xaBeX64Emit([]any{3, 5, tmp2, 8}, __th_31)
		__th_33 := xaBeX64Emit([]any{7, lwbn}, __th_32)
		__th_34 := xaBeX64Emit([]any{0, lwbdn}, __th_33)
		__th_35 := xaBeX64Emit([]any{2, 0, 5, tmp1}, __th_34)
		__th_36 := xaBeX64Emit([]any{0, lskip}, __th_35)
		__th_37 := xaBeX64Emit([]any{4, 11, 7}, __th_36)
		return xaBeX64Emit([]any{3, 5, fillStageOff, 11}, __th_37)
	}()
	return xaBeX64StoreGpr(dstXloc, 0, st8)
}

// Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
func xaBeX64EmitFillCloEnv(envs any, idx any, fr any, st any) any {
	if (envs == nil) {
		return st
	} else {
		cloOff := xaBeX64StageSlotOff(fr, 0)
		envOff := xaBeX64StageSlotOff(fr, alWrap((idx + 1)))
		slotOff := alWrap((36 + alWrap((8 * idx))))
		return xaBeX64EmitFillCloEnv(
			alTail(envs),
			alWrap((idx + 1)),
			fr,
			func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{2, 7, 5, cloOff}, __th_1)
				__th_3 := xaBeX64Emit([]any{14, 7, 7, slotOff}, __th_2)
				__th_4 := xaBeX64Emit([]any{2, 6, 5, envOff}, __th_3)
				return xaBeX64Emit([]any{9, "rt_rem_slot"}, __th_4)
			}(),
		)
	}
}

// Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
func xaBeX64StageArgsLoop(args any, idx any, baseSlot any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeX64GcSlotOff(alWrap((baseSlot + idx)))
		return xaBeX64StageArgsLoop(
			alTail(args),
			alWrap((idx + 1)),
			baseSlot,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeX64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
func xaBeX64StageArgvLoop(args any, j any, argc any, fr any, locMap any, vmap any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeX64GcSlotOff(alWrap((xaBeX64FrStageStart(fr) + alWrap((alWrap((argc - 1)) - j)))))
		return xaBeX64StageArgvLoop(
			alTail(args),
			alWrap((j + 1)),
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			xaBeX64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
func xaBeX64ScrubStageSlots(cnt any, fr any, st any) any {
	if (cnt <= 0) {
		return st
	} else if (cnt == 1) {
		return xaBeX64Emit([]any{142, 5, xaBeX64StageSlotOff(fr, 0), 7}, st)
	} else {
		st1 := xaBeX64Emit([]any{4, 11, 7}, st)
		return xaBeX64ScrubStageSlotsLoop(0, cnt, fr, st1)
	}
}

// Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
func xaBeX64ScrubStageSlotsLoop(idx any, cnt any, fr any, st any) any {
	if (idx >= cnt) {
		return st
	} else {
		off := xaBeX64StageSlotOff(fr, idx)
		return xaBeX64ScrubStageSlotsLoop(alWrap((idx + 1)), cnt, fr, xaBeX64Emit([]any{3, 5, off, 11}, st))
	}
}

// Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
// allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
func xaBeX64EmitCloNew(dstXloc any, args any, fnLblMap any, locMap any, vmap any, fr any, dataMap any, st any) any {
	fname := xaAirVCalleeName(args)
	envs := alTail(args)
	nenv := xaListLen(envs)
	if (nenv == 0) {
		clbl := xaBeX64CloLbl(fname, fnLblMap)
		if (clbl == nil) {
			panic(alCat("Unknown builtin closure: ", fname))
		} else {
			rD := func() any { if (xaBeX64OpGprId(dstXloc) >= 0) { return xaBeX64OpGprId(dstXloc) }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{15, rD, clbl}, __th_1)
			__th_3 := xaBeX64Emit([]any{11, rD, 4}, __th_2)
			return xaBeX64StoreGpr(dstXloc, rD, __th_3)
		}
	} else {
		flbl := xaBeX64FnLbl(fname, fnLblMap)
		fh := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
		arity := func() any { if (fh == nil) { return 0 }; return nth(2, fh) }()
		cloOff := xaBeX64StageSlotOff(fr, 0)
		st1 := xaBeX64StageArgsLoop(envs, 1, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, st)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{15, 7, flbl}, __th_1)
			__th_3 := xaBeX64Emit([]any{4, 6, arity}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 2, nenv}, __th_3)
			__th_5 := xaBeX64Emit([]any{4, 1, 7}, __th_4)
			__th_6 := xaBeX64Emit([]any{9, "rt_alloc_clo"}, __th_5)
			return xaBeX64Emit([]any{3, 5, cloOff, 0}, __th_6)
		}()
		__th_2 := xaBeX64EmitFillCloEnv(envs, 0, fr, __th_1)
		__th_3 := xaBeX64LoadGpr(alCons(alSym("mem"), cloOff), 0, __th_2)
		__th_4 := xaBeX64ScrubStageSlots(alWrap((1 + nenv)), fr, __th_3)
		return xaBeX64StoreGpr(dstXloc, 0, __th_4)
	}
}

// Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
func xaBeX64SplitCallArgs(args any, gidx any, fidx any, eidx any, vmap any, valtbl any, locMap any, regPairs any, immRegs any, extras any) any {
	if (args == nil) {
		if (eidx > 1024) {
			panic(alCat("x64 call extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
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
		targs := []any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"}
		tfp := []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"}
		if alTruthy(fpOrSimd) {
			if alTruthy(xaAirIntFpArgRegP(nil, fidx)) {
				dstReg := nth(fidx, tfp)
				if alEq(tag, alSym("var")) {
					loc0 := alGet(locMap, xaAirRaVmapGet(vmap, xaAirVOpArg1(op)))
					loc := func() any { if (alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
					return xaBeX64SplitCallArgs(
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
					return xaBeX64SplitCallArgs(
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
			} else if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)))) {
				panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64SplitCallArgs(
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
		} else if (gidx < 6) {
			dstReg := nth(gidx, targs)
			if alEq(tag, alSym("var")) {
				loc := alGet(locMap, xaAirRaVmapGet(vmap, xaAirVOpArg1(op)))
				return xaBeX64SplitCallArgs(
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
				return xaBeX64SplitCallArgs(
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
			if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64SplitCallArgs(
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

// Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
func xaBeX64StoreExtraCallArgs(extras any, nQwords any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		__th_1 := st
		__th_2 := xaBeX64StoreExtraCallArgsLoop(extras, 0, 0, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64Emit([]any{150, 200, nQwords}, __th_2)
	}
}

// Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
func xaBeX64StoreExtraCallArgsLoop(extras any, t0 any, tmp0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx))) }() }()
		op := nth(2, it)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				tx := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{98, 5, tmp1, tx}, __th_1)
				__th_3 := xaBeX64LoadOpXmm(op, tx, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 11, 0}, __th_3)
				__th_5 := xaBeX64Emit([]any{98, 11, off, tx}, __th_4)
				return xaBeX64Emit([]any{97, tx, 5, tmp1}, __th_5)
			} else if alEq(rk, alSym("fp")) {
				vVarP := alEq(xaAirVOpTag(op), alSym("var"))
				vxloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr) }; return nil }()
				vx := func() any { if alTruthy(vVarP) { return xaBeX64OpXmmId(vxloc) }; return -1 }()
				if (vx >= 0) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{80, 11, vx}, __th_1)
					return xaBeX64Emit([]any{71, off, 11}, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{71, off, 11}, __th_2)
				}
			} else {
				vVarP := alEq(xaAirVOpTag(op), alSym("var"))
				vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)) }; return -1 }()
				if (vg >= 0) {
					return xaBeX64Emit([]any{71, off, vg}, st)
				} else {
					imm32 := xaBeX64ConstI32IfOk(op, nil, dataMap)
					if (!(imm32 == nil)) {
						return xaBeX64Emit([]any{150, off, imm32}, st)
					} else {
						__th_1 := st
						__th_2 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, __th_1)
						return xaBeX64Emit([]any{71, off, 11}, __th_2)
					}
				}
			}
		}()
		return xaBeX64StoreExtraCallArgsLoop(alTail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1)
	}
}

// Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
func xaBeX64LoadImmCallArgs(immRegs any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (immRegs == nil) {
		return st
	} else {
		it := alHead(immRegs)
		rname := alHead(it)
		op := alTail(it)
		gid := xaBeX64GprId(rname)
		if (gid >= 0) {
			return xaBeX64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadConstReg(op, gid, nil, dataMap, st),
			)
		} else {
			xid := xaBeX64XmmId(rname)
			return xaBeX64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadOpXmm(op, xid, locMap, vmap, fr, dataMap, st),
			)
		}
	}
}

// Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
// cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
func xaBeX64EmitFixedArgsSetup(args any, extraPairs any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sp := xaBeX64SplitCallArgs(args, 0, 0, 0, vmap, valtbl, locMap, nil, nil, nil)
	regPairs := xaAppendFast(nth(0, sp), extraPairs)
	immRegs := nth(1, sp)
	extras := nth(2, sp)
	nQwords := nth(3, sp)
	st1 := xaBeX64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st)
	movs := func() any { if (regPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(regPairs, fr) }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("Call parcopy error: ", nth(1, movs)))
	} else {
		__th_1 := st1
		__th_2 := xaBeX64EmitParcopyMovs(movs, fr, __th_1)
		return xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2)
	}
}

// Receive 1 or multiple return values into dsts
// Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
func xaBeX64MvRegForIdx(i any) any {
	__xar_case_k := i
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rdx"
	case 2:
		return "rcx"
	case 3:
		return "r8"
	default:
		return nil
	}
}

// Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
func xaBeX64EmitRecvFillNilXlocs(xlocs any, lives any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else {
		return xaBeX64EmitRecvFillNilXlocs(
			alTail(xlocs),
			alTail(lives),
			func() any { if alTruthy(alHead(lives)) { return xaBeX64StoreConstXloc(alHead(xlocs), []any{alSym("imm-nil")}, nil, nil, st) }; return st }(),
		)
	}
}

// Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
func xaBeX64MvBuildParcopy123(rawLocs any, lives any, idx any, acc any) any {
	if ((rawLocs == nil) || (lives == nil) || (idx >= 4)) {
		return reverse(acc)
	} else if alTruthy(alHead(lives)) {
		return xaBeX64MvBuildParcopy123(
			alTail(rawLocs),
			alTail(lives),
			alWrap((idx + 1)),
			alCons(alCons(alHead(rawLocs), xaBeX64MvRegForIdx(idx)), acc),
		)
	} else {
		return xaBeX64MvBuildParcopy123(alTail(rawLocs), alTail(lives), alWrap((idx + 1)), acc)
	}
}

// Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
func xaBeX64MvOffOkP(idx any) any {
	return (alWrap((232 + alWrap((8 * alWrap((idx - 4)))))) < 264)
}

// Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
func xaBeX64FpRetCountOkP(n any) any {
	return (n <= 8)
}

// Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
func xaBeX64EmitRecvMvExtra4plus(xlocs any, lives any, idx any, fr any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else if (!alTruthy(alHead(lives))) {
		return xaBeX64EmitRecvMvExtra4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st)
	} else {
		xloc := alHead(xlocs)
		tmp1 := xaBeX64FrTmp1(fr)
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		lnilR := xaBeX64NewLbl(".Lmv4n_", st)
		lnil := alHead(lnilR)
		ldoneR := xaBeX64NewLbl(".Lmv4d_", alTail(lnilR))
		ldone := alHead(ldoneR)
		st1 := func() any {
			__th_1 := alTail(ldoneR)
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp1}, __th_1)
			__th_3 := xaBeX64Emit([]any{10, 11, idx}, __th_2)
			return xaBeX64Emit([]any{5, "le", lnil}, __th_3)
		}()
		st2 := func() any {
			if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), gsOff}, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{70, 11, gsOff}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		st3 := func() any {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{7, ldone}, __th_1)
			__th_3 := xaBeX64Emit([]any{0, lnil}, __th_2)
			__th_4 := xaBeX64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, __th_3)
			return xaBeX64Emit([]any{0, ldone}, __th_4)
		}()
		return xaBeX64EmitRecvMvExtra4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st3)
	}
}

// Advance past the first n elements of a list (used to slice return destinations 4+).
func xaBeX64DropFirstN(xs any, n any) any {
	if ((xs == nil) || (n <= 0)) {
		return xs
	} else {
		return xaBeX64DropFirstN(alTail(xs), alWrap((n - 1)))
	}
}

// Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
// Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
func xaBeX64EmitMvGprRecvCore(raLocs any, xlocs any, liveFlags any, fr any, skipClearMarkerP any, st any) any {
	n := xaListLen(xlocs)
	lsngR := xaBeX64NewLbl(".Lmvsng_", st)
	lsng := alHead(lsngR)
	ldoneR := xaBeX64NewLbl(".Lmvdon_", alTail(lsngR))
	ldone := alHead(ldoneR)
	xloc0 := alHead(xlocs)
	live0 := alHead(liveFlags)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	pairs123 := xaBeX64MvBuildParcopy123(alTail(raLocs), alTail(liveFlags), 1, nil)
	movs123 := func() any { if (pairs123 == nil) { return nil }; return xaAirRaResolveParcopy(pairs123, "r11") }()
	st0 := alTail(ldoneR)
	st1 := func() any {
		__th_1 := st0
		__th_2 := xaBeX64Emit([]any{70, 11, 224}, __th_1)
		__th_3 := xaBeX64Emit([]any{22, 11, 4}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "ne", lsng}, __th_3)
		__th_5 := xaBeX64Emit([]any{3, 5, tmp0, 0}, __th_4)
		__th_6 := xaBeX64Emit([]any{70, 11, 216}, __th_5)
		__th_7 := xaBeX64Emit([]any{3, 5, tmp1, 11}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, 0, 7}, __th_7)
		__th_9 := xaBeX64Emit([]any{10, 11, 1}, __th_8)
		return xaBeX64Emit([]any{76, "le", 2, 0}, __th_9)
	}()
	st2 := func() any {
		if (n >= 3) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{10, 11, 2}, __th_1)
			return xaBeX64Emit([]any{76, "le", 1, 0}, __th_2)
		} else {
			return st1
		}
	}()
	st3 := func() any {
		if (n >= 4) {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{10, 11, 3}, __th_1)
			return xaBeX64Emit([]any{76, "le", 8, 0}, __th_2)
		} else {
			return st2
		}
	}()
	st4 := func() any { if (pairp(movs123) && alEq(alHead(movs123), alSym("err"))) { return func() any { panic(alCat("MV recv parcopy error: ", nth(1, movs123))) }() }; return xaBeX64EmitParcopyMovs(movs123, fr, st3) }()
	rest4 := xaBeX64DropFirstN(xlocs, 4)
	rest4L := xaBeX64DropFirstN(liveFlags, 4)
	st4b := xaBeX64EmitRecvMvExtra4plus(rest4, rest4L, 4, fr, st4)
	st4c := func() any {
		if alTruthy(live0) {
			__th_1 := st4b
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp0}, __th_1)
			return xaBeX64StoreGpr(xloc0, 11, __th_2)
		} else {
			return st4b
		}
	}()
	st4d := func() any {
		__th_1 := st4c
		__th_2 := xaBeX64Emit([]any{7, ldone}, __th_1)
		return xaBeX64Emit([]any{0, lsng}, __th_2)
	}()
	st4e := func() any { if alTruthy(live0) { return xaBeX64StoreGpr(xloc0, 0, st4d) }; return st4d }()
	st5 := func() any {
		__th_1 := st4e
		__th_2 := xaBeX64EmitRecvFillNilXlocs(alTail(xlocs), alTail(liveFlags), __th_1)
		return xaBeX64Emit([]any{0, ldone}, __th_2)
	}()
	if alTruthy(skipClearMarkerP) {
		return st5
	} else {
		__th_1 := st5
		__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
		return xaBeX64Emit([]any{71, 224, 11}, __th_2)
	}
}

// Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
func xaBeX64VnameLiveP(vname any, vmap any, liveM any) any {
	vid := xaAirRaVmapGet(vmap, vname)
	return alAnd((!(vid == nil)), func() any { return xaBeX64LiveVidP(liveM, vid) })
}

// Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
func xaBeX64SplitRecvDsts(dsts any, locMap any, vmap any, fr any, fidx any, gprRa any, gprXl any, gprLive any, fpPairs any) any {
	if (dsts == nil) {
		return []any{reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)}
	} else {
		d := alHead(dsts)
		dname := xaAirVDstName(d)
		dty := xaAirVDstType(d)
		rk := xaAirRaRepKind(xaAirRaNormRep(dty))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		vid := xaAirRaVmapGet(vmap, dname)
		liveP := xaBeX64LiveVidP(xaBeX64FrLiveM(fr), vid)
		loc0 := alGet(locMap, vid)
		loc := func() any { if (alEq(rk, alSym("simd")) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
		tfp := []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"}
		if alTruthy(fpOrSimd) {
			if (!(alTruthy(xaBeX64FpRetCountOkP(alWrap((fidx + 1)))))) {
				panic(alCat("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", alStr(fidx)))
			} else {
				np := func() any { if alTruthy(liveP) { return alCons(alCons(loc, nth(fidx, tfp)), fpPairs) }; return fpPairs }()
				return xaBeX64SplitRecvDsts(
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
			return xaBeX64SplitRecvDsts(
				alTail(dsts),
				locMap,
				vmap,
				fr,
				fidx,
				alCons(loc, gprRa),
				alCons(xaBeX64ResolveLoc(loc, fr), gprXl),
				alCons(liveP, gprLive),
				fpPairs,
			)
		}
	}
}

// Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
func xaBeX64EmitRecvResults(dsts any, locMap any, vmap any, fr any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		sp := xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0, nil, nil, nil, nil)
		gprRa := nth(0, sp)
		gprXl := nth(1, sp)
		gprLive := nth(2, sp)
		fpPairs := nth(3, sp)
		fpMovs := func() any { if (fpPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(fpPairs, fr) }()
		st1 := func() any { if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) { return func() any { panic(alCat("Recv FP parcopy error: ", nth(1, fpMovs))) }() }; return xaBeX64EmitParcopyMovs(fpMovs, fr, st) }()
		ng := xaListLen(gprXl)
		if (ng == 0) {
			return st1
		} else if (ng == 1) {
			if alTruthy(alHead(gprLive)) {
				return xaBeX64StoreGpr(alHead(gprXl), 0, st1)
			} else {
				return st1
			}
		} else {
			return xaBeX64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, nil, st1)
		}
	}
}

// True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
func xaBeX64DstsUnusedP(dsts any, useCntM any) any {
	if (dsts == nil) {
		return true
	} else if (!(xaBeX64UseCnt(useCntM, xaAirVDstName(alHead(dsts))) == nil)) {
		return nil
	} else {
		return xaBeX64DstsUnusedP(alTail(dsts), useCntM)
	}
}

// Destinations a call must receive: a multi-result call whose results after the first are never used receives only
// its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
func xaBeX64MvLiveDsts(dsts any, useCntM any) any {
	if (pairp(dsts) && pairp(alTail(dsts)) && alTruthy(xaBeX64DstsUnusedP(alTail(dsts), useCntM))) {
		return []any{alHead(dsts)}
	} else {
		return dsts
	}
}

// After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
// outlives the call site (the same final marker state as the full MV receive sequence).
func xaBeX64MvPostClear(dsts any, rdsts any, st any) any {
	if (xaListLen(dsts) > xaListLen(rdsts)) {
		return xaBeX64Emit([]any{150, 224, 0}, st)
	} else {
		return st
	}
}

// Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
// gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
func xaBeX64EmitRecvExact(dsts any, locMap any, vmap any, fr any, st any) any {
	sp := xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0, nil, nil, nil, nil)
	gprRa := nth(0, sp)
	gprXl := nth(1, sp)
	gprLive := nth(2, sp)
	fpPairs := nth(3, sp)
	fpMovs := func() any { if (fpPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(fpPairs, fr) }()
	st1 := func() any { if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) { return func() any { panic(alCat("Recv FP parcopy error: ", nth(1, fpMovs))) }() }; return xaBeX64EmitParcopyMovs(fpMovs, fr, st) }()
	pairs := xaBeX64MvBuildParcopy123(gprRa, gprLive, 0, nil)
	movs := func() any { if (pairs == nil) { return nil }; return xaAirRaResolveParcopy(pairs, "r11") }()
	__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("MV exact recv parcopy error: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st1) }()
	__th_2 := xaBeX64EmitRecvExact4plus(xaBeX64DropFirstN(gprXl, 4), xaBeX64DropFirstN(gprLive, 4), 4, __th_1)
	return xaBeX64Emit([]any{150, 224, 0}, __th_2)
}

// Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
func xaBeX64EmitRecvExact4plus(xlocs any, lives any, idx any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else if (!alTruthy(alHead(lives))) {
		return xaBeX64EmitRecvExact4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), st)
	} else {
		xloc := alHead(xlocs)
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		st1 := func() any {
			if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), gsOff}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, gsOff}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		return xaBeX64EmitRecvExact4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), st1)
	}
}

// Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
func xaBeX64ArgsAllGprP(args any, valtbl any) any {
	if (args == nil) {
		return true
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return nil
		} else {
			return xaBeX64ArgsAllGprP(alTail(args), valtbl)
		}
	}
}

// Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
// falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
func xaBeX64EmitCallClo(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	opClo := alHead(args)
	cargs := alTail(args)
	argc := xaListLen(cargs)
	if ((argc <= 6) && (xaListLen(dsts) <= 1) && alTruthy(xaBeX64ArgsAllGprP(cargs, valtbl))) {
		lslowR := xaBeX64NewLbl(".Lccslw_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Lccdn_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{31, 11, 7}, __th_2)
			__th_4 := xaBeX64Emit([]any{10, 11, 4}, __th_3)
			__th_5 := xaBeX64Emit([]any{5, "ne", lslow}, __th_4)
			__th_6 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_5)
			__th_7 := xaBeX64Emit([]any{2, 11, 11, 12}, __th_6)
			__th_8 := xaBeX64Emit([]any{10, 11, argc}, __th_7)
			return xaBeX64Emit([]any{5, "ne", lslow}, __th_8)
		}()
		cloPair := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return []any{alCons("r10", alGet(locMap, xaAirRaVmapGet(vmap, xaAirVOpArg1(opClo))))} }; return nil }()
		st2 := xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1)
		st3 := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return st2 }; return xaBeX64LoadOpGpr(opClo, 10, locMap, vmap, fr, nil, dataMap, st2) }()
		st4 := func() any {
			__th_1 := st3
			__th_2 := xaBeX64Emit([]any{2, 11, 10, 4}, __th_1)
			__th_3 := xaBeX64Emit([]any{59, 11}, __th_2)
			return xaBeX64Emit([]any{0, ldone}, __th_3)
		}()
		st5a := xaBeX64StageArgvLoop(
			cargs,
			0,
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			[]any{alCons([]any{0, lslow}, nth(1, st4)), nth(0, st4), nth(2, st4)},
		)
		st5b := func() any {
			__th_1 := st5a
			__th_2 := xaBeX64LoadOpGpr(opClo, 7, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{4, 6, argc}, __th_2)
			__th_4 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 2, 0} }; return []any{14, 2, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_3,
			)
			__th_5 := xaBeX64Emit([]any{9, "rt_call_clo"}, __th_4)
			__th_6 := xaBeX64ScrubStageSlots(argc, fr, __th_5)
			return xaBeX64Emit([]any{7, ldone}, __th_6)
		}()
		st5 := []any{nth(1, st5b), nth(0, st5b), nth(2, st5b)}
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st5)
	} else {
		st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
		st1 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		st2 := xaBeX64LoadOpGpr(opClo, 7, locMap, vmap, fr, nil, dataMap, st1)
		__th_1 := func() any {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{4, 6, argc}, __th_1)
			__th_3 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 2, 0} }; return []any{14, 2, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_2,
			)
			return xaBeX64Emit([]any{9, "rt_call_clo"}, __th_3)
		}()
		__th_2 := xaBeX64ScrubStageSlots(argc, fr, __th_1)
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	}
}

// Nursery-window half of the inline TC-window probes: `ro >=u gs:[16]` (nursery-start) and `ro >=u gs:[65488]`
// (arena-base) else jump to `lmiss`, then `cmp ro, r13` (the pinned nursery end) taking `j<last-cc> last-lbl`. Reads
// only clean TC slots and clobbers r10 and RFLAGS.
// local
func xaBeX64EmitNurseryWin(ro any, lmiss any, lastCc any, lastLbl any, st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{70, 10, 16}, __th_1)
	__th_3 := xaBeX64Emit([]any{22, ro, 10}, __th_2)
	__th_4 := xaBeX64Emit([]any{5, "b", lmiss}, __th_3)
	__th_5 := xaBeX64Emit([]any{70, 10, 65488}, __th_4)
	__th_6 := xaBeX64Emit([]any{22, ro, 10}, __th_5)
	__th_7 := xaBeX64Emit([]any{5, "b", lmiss}, __th_6)
	__th_8 := xaBeX64Emit([]any{22, ro, 13}, __th_7)
	return xaBeX64Emit([]any{5, lastCc, lastLbl}, __th_8)
}

// Thread-local old-space half of the `rt_w1d_vec_writable` probe: jumps to `lno` unless no arena is active
// (`gs:[65488] == 0`, `gs:[65496] == 0`), sandbox mode `gs:[320]` is 0 or 3 (`xa-try`), and `gs:[40] <=u ro <u gs:[56]`,
// falling through when `ro` is writable old space. Clobbers r10 and RFLAGS only.
// local
func xaBeX64EmitOldWin(ro any, lno any, st any) any {
	lr := xaBeX64NewLbl(".Lsbo_", st)
	lok := alHead(lr)
	__th_1 := alTail(lr)
	__th_2 := xaBeX64Emit([]any{70, 10, 65488}, __th_1)
	__th_3 := xaBeX64Emit([]any{28, 10, 10}, __th_2)
	__th_4 := xaBeX64Emit([]any{5, "ne", lno}, __th_3)
	__th_5 := xaBeX64Emit([]any{70, 10, 65496}, __th_4)
	__th_6 := xaBeX64Emit([]any{28, 10, 10}, __th_5)
	__th_7 := xaBeX64Emit([]any{5, "ne", lno}, __th_6)
	__th_8 := xaBeX64Emit([]any{70, 10, 320}, __th_7)
	__th_9 := xaBeX64Emit([]any{28, 10, 10}, __th_8)
	__th_10 := xaBeX64Emit([]any{5, "e", lok}, __th_9)
	__th_11 := xaBeX64Emit([]any{10, 10, 3}, __th_10)
	__th_12 := xaBeX64Emit([]any{5, "ne", lno}, __th_11)
	__th_13 := xaBeX64Emit([]any{0, lok}, __th_12)
	__th_14 := xaBeX64Emit([]any{70, 10, 40}, __th_13)
	__th_15 := xaBeX64Emit([]any{22, ro, 10}, __th_14)
	__th_16 := xaBeX64Emit([]any{5, "b", lno}, __th_15)
	__th_17 := xaBeX64Emit([]any{70, 10, 56}, __th_16)
	__th_18 := xaBeX64Emit([]any{22, ro, 10}, __th_17)
	return xaBeX64Emit([]any{5, "ae", lno}, __th_18)
}

// Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
// Inline x86-64 fast path for `call.rt rt_w1d_in_nursery(obj) -> i64`: tests
// `obj >=u gs:[16]` (nursery-start), `obj >=u gs:[65488]` (arena-base), and
// `obj <u r13` (pinned heap limit == nursery-end) using only clean TC slots
// (`xav-tc-clean-p`) and scratch regs r10/r11 (zero call, zero XMM/GPR spills).
// local
func xaBeX64EmitInNursery(d0 any, opObj any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dloc := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
	dg := xaBeX64OpGprId(dloc)
	rd := func() any { if (dg >= 0) { return dg }; return 11 }()
	lnoR := xaBeX64NewLbl(".Linn_", st)
	lno := alHead(lnoR)
	ldnR := xaBeX64NewLbl(".Lind_", alTail(lnoR))
	ldn := alHead(ldnR)
	__th_1 := alTail(ldnR)
	__th_2 := xaBeX64LoadOpGpr(opObj, 11, locMap, vmap, fr, nil, dataMap, __th_1)
	__th_3 := xaBeX64EmitNurseryWin(11, lno, "ae", lno, __th_2)
	__th_4 := xaBeX64Emit([]any{4, rd, 1}, __th_3)
	__th_5 := xaBeX64Emit([]any{7, ldn}, __th_4)
	__th_6 := xaBeX64Emit([]any{0, lno}, __th_5)
	__th_7 := xaBeX64Emit([]any{4, rd, 0}, __th_6)
	__th_8 := xaBeX64Emit([]any{0, ldn}, __th_7)
	return xaBeX64StoreGpr(dloc, rd, __th_8)
}

// Inline x86-64 fast path for `call.rt rt_w1d_vec_writable(obj) -> i64`: accepts nursery
// (`obj >=u gs:[16] && obj >=u gs:[65488] && obj <u r13`) OR thread-local old space
// (`gs:[65488] == 0 && gs:[65496] == 0 && gs:[320] == 0 && gs:[40] <=u obj <u gs:[56]`).
// local
func xaBeX64EmitVecWritable(d0 any, opObj any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dloc := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
	dg := xaBeX64OpGprId(dloc)
	rd := func() any { if (dg >= 0) { return dg }; return 11 }()
	loldR := xaBeX64NewLbl(".Lvw_o_", st)
	lold := alHead(loldR)
	lnoR := xaBeX64NewLbl(".Lvw_n_", alTail(loldR))
	lno := alHead(lnoR)
	ldnR := xaBeX64NewLbl(".Lvw_d_", alTail(lnoR))
	ldn := alHead(ldnR)
	__th_1 := alTail(ldnR)
	__th_2 := xaBeX64LoadOpGpr(opObj, 11, locMap, vmap, fr, nil, dataMap, __th_1)
	__th_3 := xaBeX64EmitNurseryWin(11, lold, "ae", lold, __th_2)
	__th_4 := xaBeX64Emit([]any{4, rd, 1}, __th_3)
	__th_5 := xaBeX64Emit([]any{7, ldn}, __th_4)
	__th_6 := xaBeX64Emit([]any{0, lold}, __th_5)
	__th_7 := xaBeX64EmitOldWin(11, lno, __th_6)
	__th_8 := xaBeX64Emit([]any{4, rd, 1}, __th_7)
	__th_9 := xaBeX64Emit([]any{7, ldn}, __th_8)
	__th_10 := xaBeX64Emit([]any{0, lno}, __th_9)
	__th_11 := xaBeX64Emit([]any{4, rd, 0}, __th_10)
	__th_12 := xaBeX64Emit([]any{0, ldn}, __th_11)
	return xaBeX64StoreGpr(dloc, rd, __th_12)
}

// Branch-fused form of the two probes above (`vw-p`: `rt_w1d_vec_writable`, else `rt_w1d_in_nursery`) for a
// `br` on `w != 0`: jumps straight to the writable edge `wlbl` and the miss edge `nlbl` with no 0/1 result, `test` or
// `jz`. A nursery hit takes one forward `jb wlbl` over the inline old-space half (which falls through to the writable
// edge when `w-fall-p`); the in-nursery probe falls through on a hit instead. Kept inline so a frameless leaf never
// needs a cold-section frame bridge. The object address is read from its own GPR when it has one (else loaded into
// r11); only r10, r11 and RFLAGS are clobbered.
func xaBeX64EmitWrProbeBr(vwP any, opObj any, wlbl any, nlbl any, wFallP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	g := func() any { if alEq(xaAirVOpTag(opObj), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opObj), locMap, vmap, fr)) }; return -1 }()
	ro := func() any { if ((g >= 0) && (!(g == 4)) && (!(g == 10))) { return g }; return 11 }()
	st0 := func() any { if (ro == 11) { return xaBeX64LoadOpGpr(opObj, 11, locMap, vmap, fr, nil, dataMap, st) }; return st }()
	loldR := func() any { if alTruthy(vwP) { return xaBeX64NewLbl(".Lvwo_", st0) }; return alCons(nlbl, st0) }()
	lold := alHead(loldR)
	st1 := func() any {
		if alTruthy(vwP) {
			__th_1 := alTail(loldR)
			__th_2 := xaBeX64EmitNurseryWin(ro, lold, "b", wlbl, __th_1)
			__th_3 := xaBeX64Emit([]any{0, lold}, __th_2)
			return xaBeX64EmitOldWin(ro, nlbl, __th_3)
		} else {
			return xaBeX64EmitNurseryWin(ro, nlbl, "ae", nlbl, alTail(loldR))
		}
	}()
	if alTruthy(wFallP) {
		return st1
	} else {
		return xaBeX64Emit([]any{7, wlbl}, st1)
	}
}

func xaBeX64EmitCallRt(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	rtName := xaAirVCalleeName(args)
	cargs := alTail(args)
	varP := xaBeX64RtVariadicP(rtName)
	st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
	if (alEqual(rtName, "rt_w1d_in_nursery") && (xaListLen(cargs) == 1) && (xaListLen(dsts) == 1)) {
		return xaBeX64EmitInNursery(alHead(dsts), alHead(cargs), locMap, vmap, fr, dataMap, st0)
	} else if (alEqual(rtName, "rt_w1d_vec_writable") && (xaListLen(cargs) == 1) && (xaListLen(dsts) == 1)) {
		return xaBeX64EmitVecWritable(alHead(dsts), alHead(cargs), locMap, vmap, fr, dataMap, st0)
	} else if (alEqual(rtName, "rt_w1d_hash_seed") && (cargs == nil) && (xaListLen(dsts) == 1)) {
		dloc := xaBeX64VregLoc(xaAirVDstName(alHead(dsts)), locMap, vmap, fr)
		dg := xaBeX64OpGprId(dloc)
		if (dg >= 0) {
			return xaBeX64Emit([]any{16, dg, "rt_hash_seed"}, st0)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{16, 11, "rt_hash_seed"}, __th_1)
			return xaBeX64StoreGpr(dloc, 11, __th_2)
		}
	} else if alTruthy(varP) {
		argc := xaListLen(cargs)
		st1 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{4, 7, argc}, __th_1)
			__th_3 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 6, 0} }; return []any{14, 6, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_2,
			)
			return xaBeX64Emit([]any{9, rtName}, __th_3)
		}()
		__th_2 := xaBeX64ScrubStageSlots(argc, fr, __th_1)
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	} else {
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64Emit([]any{9, rtName}, __th_2)
		}()
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st1)
	}
}

// Count GPR and FP arguments for C-ABI call.ext / call.ext.raw, returning (cons ngpr nfp).
func xaBeX64CountCArgs(cargs any, valtbl any, ng any, nf any) any {
	if (cargs == nil) {
		return alCons(ng, nf)
	} else {
		oty := xaAirVOpType(alHead(cargs), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "i64" }; return oty }()))
		if alEq(rk, alSym("fp")) {
			return xaBeX64CountCArgs(alTail(cargs), valtbl, ng, alWrap((nf + 1)))
		} else {
			return xaBeX64CountCArgs(alTail(cargs), valtbl, alWrap((ng + 1)), nf)
		}
	}
}

// Store the single raw C-ABI return value (rax or xmm0) into optional destination without touching gs:.
func xaBeX64EmitRecvCRet(dsts any, locMap any, vmap any, fr any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		d0 := alHead(dsts)
		dty := xaAirVDstType(d0)
		xloc := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
		if (alEqual(dty, "f64") || alEqual(dty, "f32")) {
			return xaBeX64StoreXmm(xloc, 0, fr, st)
		} else {
			return xaBeX64StoreGpr(xloc, 0, st)
		}
	}
}

// Classify outbound C-ABI arguments for x86-64 (SysV or Win64) into (idx class slot size) records.
func xaBeX64ClassifyCArgsLoop(cargs any, valtbl any, win64P any, idx any, gi any, fi any, so any, acc any) any {
	if (cargs == nil) {
		return alCons(reverse(acc), []any{gi, fi, so})
	} else {
		op := alHead(cargs)
		oty := xaAirVOpType(op, valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "i64" }; return oty }()))
		isFp := alEq(rk, alSym("fp"))
		if alTruthy(win64P) {
			if (idx < 4) {
				return xaBeX64ClassifyCArgsLoop(
					alTail(cargs),
					valtbl,
					true,
					alWrap((idx + 1)),
					func() any { if alTruthy(isFp) { return gi }; return alWrap((gi + 1)) }(),
					func() any { if alTruthy(isFp) { return alWrap((fi + 1)) }; return fi }(),
					so,
					alCons([]any{idx, func() any { if alTruthy(isFp) { return "fpr" }; return "gpr" }(), idx, 8, op, isFp}, acc),
				)
			} else {
				return xaBeX64ClassifyCArgsLoop(
					alTail(cargs),
					valtbl,
					true,
					alWrap((idx + 1)),
					gi,
					fi,
					alWrap((so + 8)),
					alCons([]any{idx, "stack", so, 8, op, isFp}, acc),
				)
			}
		} else if alTruthy(isFp) {
			if (fi < 8) {
				return xaBeX64ClassifyCArgsLoop(
					alTail(cargs),
					valtbl,
					nil,
					alWrap((idx + 1)),
					gi,
					alWrap((fi + 1)),
					so,
					alCons([]any{idx, "fpr", fi, 8, op, true}, acc),
				)
			} else {
				return xaBeX64ClassifyCArgsLoop(
					alTail(cargs),
					valtbl,
					nil,
					alWrap((idx + 1)),
					gi,
					fi,
					alWrap((so + 8)),
					alCons([]any{idx, "stack", so, 8, op, true}, acc),
				)
			}
		} else if (gi < 6) {
			return xaBeX64ClassifyCArgsLoop(
				alTail(cargs),
				valtbl,
				nil,
				alWrap((idx + 1)),
				alWrap((gi + 1)),
				fi,
				so,
				alCons([]any{idx, "gpr", gi, 8, op, nil}, acc),
			)
		} else {
			return xaBeX64ClassifyCArgsLoop(
				alTail(cargs),
				valtbl,
				nil,
				alWrap((idx + 1)),
				gi,
				fi,
				alWrap((so + 8)),
				alCons([]any{idx, "stack", so, 8, op, nil}, acc),
			)
		}
	}
}

// Map x86-64 C-ABI GPR slot index to register name for SysV (rdi..r9) or Win64 (rcx,rdx,r8,r9).
func xaBeX64CGprName(slot any, win64P any) any {
	if alTruthy(win64P) {
		__xar_case_k := slot
		switch __xar_case_k {
		case 0:
			return "rcx"
		case 1:
			return "rdx"
		case 2:
			return "r8"
		default:
			return "r9"
		}
	} else {
		__xar_case_k := slot
		switch __xar_case_k {
		case 0:
			return "rdi"
		case 1:
			return "rsi"
		case 2:
			return "rdx"
		case 3:
			return "rcx"
		case 4:
			return "r8"
		default:
			return "r9"
		}
	}
}

// Map Win64 GPR slot index 0..3 to hardware register number (rcx=1, rdx=2, r8=8, r9=9).
func xaBeX64Win64GprId(slot any) any {
	__xar_case_k := slot
	switch __xar_case_k {
	case 0:
		return 1
	case 1:
		return 2
	case 2:
		return 8
	default:
		return 9
	}
}

// Map FPR slot index 0..7 to XMM register name ("xmm0".."xmm7").
func xaBeX64CFprName(slot any) any {
	__xar_case_k := slot
	switch __xar_case_k {
	case 0:
		return "xmm0"
	case 1:
		return "xmm1"
	case 2:
		return "xmm2"
	case 3:
		return "xmm3"
	case 4:
		return "xmm4"
	case 5:
		return "xmm5"
	case 6:
		return "xmm6"
	default:
		return "xmm7"
	}
}

// Store all stack-classified C-ABI arguments into [rsp + shadow-bytes + stack-off] before reg parcopy.
func xaBeX64StoreCStackArgs(items any, shadowBytes any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (items == nil) {
		return st
	} else {
		it := alHead(items)
		cls := nth(1, it)
		slot := nth(2, it)
		op := nth(4, it)
		isFp := nth(5, it)
		if (!(alEqual(cls, "stack"))) {
			return xaBeX64StoreCStackArgs(alTail(items), shadowBytes, locMap, vmap, fr, dataMap, st)
		} else {
			dstOff := alWrap((shadowBytes + slot))
			st2 := func() any {
				if alTruthy(isFp) {
					if alEq(xaAirVOpTag(op), alSym("var")) {
						xloc := xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)
						if (pairp(xloc) && alEq(alHead(xloc), alSym("xmm"))) {
							return xaBeX64Emit([]any{96, 4, dstOff, alTail(xloc)}, st)
						} else {
							s1 := xaBeX64Emit([]any{2, 11, 5, alTail(xloc)}, st)
							return xaBeX64Emit([]any{3, 4, dstOff, 11}, s1)
						}
					} else {
						s1 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, st)
						return xaBeX64Emit([]any{3, 4, dstOff, 11}, s1)
					}
				} else {
					s1 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, st)
					return xaBeX64Emit([]any{3, 4, dstOff, 11}, s1)
				}
			}()
			return xaBeX64StoreCStackArgs(alTail(items), shadowBytes, locMap, vmap, fr, dataMap, st2)
		}
	}
}

// Split register-classified C-ABI args into parallel-copy pairs and immediate loads.
func xaBeX64SplitCRegArgs(items any, win64P any, vmap any, locMap any, regPairs any, immRegs any) any {
	if (items == nil) {
		return alCons(reverse(regPairs), reverse(immRegs))
	} else {
		it := alHead(items)
		cls := nth(1, it)
		slot := nth(2, it)
		op := nth(4, it)
		if alEqual(cls, "stack") {
			return xaBeX64SplitCRegArgs(alTail(items), win64P, vmap, locMap, regPairs, immRegs)
		} else {
			dname := func() any { if alEqual(cls, "fpr") { return xaBeX64CFprName(slot) }; return xaBeX64CGprName(slot, win64P) }()
			if alEq(xaAirVOpTag(op), alSym("var")) {
				srcLoc := alGet(locMap, xaAirRaVmapGet(vmap, xaAirVOpArg1(op)))
				return xaBeX64SplitCRegArgs(
					alTail(items),
					win64P,
					vmap,
					locMap,
					alCons(alCons(dname, srcLoc), regPairs),
					immRegs,
				)
			} else {
				return xaBeX64SplitCRegArgs(
					alTail(items),
					win64P,
					vmap,
					locMap,
					regPairs,
					alCons(alCons(dname, op), immRegs),
				)
			}
		}
	}
}

// Duplicate Win64 variadic float arguments in slots 0..3 into their matching GPR (rcx/rdx/r8/r9).
func xaBeX64Win64DupVarFloats(items any, nfixed any, st any) any {
	if (items == nil) {
		return st
	} else {
		it := alHead(items)
		idx := nth(0, it)
		cls := nth(1, it)
		slot := nth(2, it)
		if ((nfixed > 0) && (idx >= nfixed) && alEqual(cls, "fpr") && (slot < 4)) {
			return xaBeX64Win64DupVarFloats(
				alTail(items),
				nfixed,
				xaBeX64Emit([]any{80, xaBeX64Win64GprId(slot), slot}, st),
			)
		} else {
			return xaBeX64Win64DupVarFloats(alTail(items), nfixed, st)
		}
	}
}

// Emit register C-ABI argument setup (parcopy + immediates + Win64 variadic float duplication).
func xaBeX64EmitCRegArgs(items any, win64P any, nfixed any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sp := xaBeX64SplitCRegArgs(items, win64P, vmap, locMap, nil, nil)
	regPairs := alHead(sp)
	immRegs := alTail(sp)
	movs := func() any { if (regPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(regPairs, fr) }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("C-ABI call parcopy error: ", nth(1, movs)))
	} else {
		__th_1 := st
		__th_2 := xaBeX64EmitParcopyMovs(movs, fr, __th_1)
		__th_3 := xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2)
		return xaBeX64Win64DupVarFloats(items, nfixed, __th_3)
	}
}

// Lower call.ext.raw for target descriptor td (SysV 0..16 args or Win64 0..16 args with 32B shadow space).
func xaBeX64EmitCallExtRawTd(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, td any, st any) any {
	cName := xaAirVCalleeName(args)
	nfixed := xaAirVOpArg1(nth(1, args))
	cargs := alTail(alTail(args))
	win64P := alAnd((!(td == nil)), func() any { return xaTgtWin64AbiP(td) })
	clsR := xaBeX64ClassifyCArgsLoop(cargs, valtbl, win64P, 0, 0, 0, 0, nil)
	items := alHead(clsR)
	meta := alTail(clsR)
	ng := nth(0, meta)
	nf := nth(1, meta)
	spillBytes := nth(2, meta)
	if (xaListLen(cargs) > 16) {
		panic(alCat("x64 call.ext.raw exceeds 16-parameter FFI v2 limit: ", cName))
	} else if ((!alTruthy(win64P)) && (spillBytes == 0)) {
		st1 := xaBeX64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, st)
		__th_1 := func() any { if (nfixed > 0) { return xaBeX64Emit([]any{4, 0, nf}, st1) }; return st1 }()
		__th_2 := xaBeX64Emit([]any{9, cName}, __th_1)
		return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, __th_2)
	} else {
		shadowBytes := func() any { if alTruthy(win64P) { return 32 }; return 0 }()
		rawTot := alWrap((shadowBytes + spillBytes))
		tot := func() any { if ((rawTot & 15) == 0) { return rawTot }; return alWrap((rawTot + 8)) }()
		st1 := func() any { if (tot > 0) { return xaBeX64Emit([]any{12, 4, tot}, st) }; return st }()
		st2 := xaBeX64StoreCStackArgs(items, shadowBytes, locMap, vmap, fr, dataMap, st1)
		st3 := xaBeX64EmitCRegArgs(items, win64P, nfixed, locMap, vmap, fr, dataMap, st2)
		st4 := func() any { if ((!alTruthy(win64P)) && (nfixed > 0)) { return xaBeX64Emit([]any{4, 0, nf}, st3) }; return st3 }()
		st5 := xaBeX64Emit([]any{9, cName}, st4)
		st6 := func() any { if (tot > 0) { return xaBeX64Emit([]any{11, 4, tot}, st5) }; return st5 }()
		return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6)
	}
}

// Lower call.ext.raw: pure SysV C-ABI call with zero gs:, hp/hl, or TC[70056] access.
func xaBeX64EmitCallExtRaw(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	return xaBeX64EmitCallExtRawTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, nil, st)
}

// Emit pre-call host gs: swap for SysV call.ext (saving Alien TC at [rsp+fp-off+16] and skipping when host gs is 0
// under standalone --out-obj via [rsp+fp-off+24]); uses wrgsbase when available or clobber-safe arch_prctl otherwise.
// local
func xaBeX64EmitExtGsPre(fpOff any, zeroSkipP any, lpre any, lcall any, st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{70, 11, 0}, __th_1)
	__th_3 := xaBeX64Emit([]any{3, 4, alWrap((fpOff + 16)), 11}, __th_2)
	__th_4 := xaBeX64Emit([]any{70, 10, 70032}, __th_3)
	__th_5 := xaBeX64EmitIf(zeroSkipP, []any{3, 4, alWrap((fpOff + 24)), 10}, __th_4)
	__th_6 := xaBeX64EmitIf(zeroSkipP, []any{28, 10, 10}, __th_5)
	__th_7 := xaBeX64EmitIf(zeroSkipP, []any{5, "e", lcall}, __th_6)
	__th_8 := xaBeX64Emit([]any{16, 11, "rt_has_fsgsbase"}, __th_7)
	__th_9 := xaBeX64Emit([]any{10, 11, 0}, __th_8)
	__th_10 := xaBeX64Emit([]any{5, "e", lpre}, __th_9)
	__th_11 := xaBeX64Emit([]any{178, 10}, __th_10)
	__th_12 := xaBeX64Emit([]any{7, lcall}, __th_11)
	__th_13 := xaBeX64Emit([]any{0, lpre}, __th_12)
	__th_14 := xaBeX64Emit([]any{18, 7}, __th_13)
	__th_15 := xaBeX64Emit([]any{18, 6}, __th_14)
	__th_16 := xaBeX64Emit([]any{18, 1}, __th_15)
	__th_17 := xaBeX64Emit([]any{18, 2}, __th_16)
	__th_18 := xaBeX64Emit([]any{4, 0, 158}, __th_17)
	__th_19 := xaBeX64Emit([]any{4, 7, 4097}, __th_18)
	__th_20 := xaBeX64Emit([]any{1, 6, 10}, __th_19)
	__th_21 := xaBeX64Emit([]any{53}, __th_20)
	__th_22 := xaBeX64Emit([]any{19, 2}, __th_21)
	__th_23 := xaBeX64Emit([]any{19, 1}, __th_22)
	__th_24 := xaBeX64Emit([]any{19, 6}, __th_23)
	__th_25 := xaBeX64Emit([]any{19, 7}, __th_24)
	return xaBeX64Emit([]any{0, lcall}, __th_25)
}

// Emit post-call Alien gs: restore from [rsp+fp-off+16] (skipping when [rsp+fp-off+24] is 0 under standalone --out-obj),
// preserving return rax and xmm0 across wrgsbase or arch_prctl.
// local
func xaBeX64EmitExtGsPost(fpOff any, zeroSkipP any, lpost any, ldone any, st any) any {
	__th_1 := st
	__th_2 := xaBeX64EmitIf(zeroSkipP, []any{2, 10, 4, alWrap((fpOff + 24))}, __th_1)
	__th_3 := xaBeX64EmitIf(zeroSkipP, []any{28, 10, 10}, __th_2)
	__th_4 := xaBeX64EmitIf(zeroSkipP, []any{5, "e", ldone}, __th_3)
	__th_5 := xaBeX64Emit([]any{2, 10, 4, alWrap((fpOff + 16))}, __th_4)
	__th_6 := xaBeX64Emit([]any{16, 11, "rt_has_fsgsbase"}, __th_5)
	__th_7 := xaBeX64Emit([]any{10, 11, 0}, __th_6)
	__th_8 := xaBeX64Emit([]any{5, "e", lpost}, __th_7)
	__th_9 := xaBeX64Emit([]any{178, 10}, __th_8)
	__th_10 := xaBeX64Emit([]any{7, ldone}, __th_9)
	__th_11 := xaBeX64Emit([]any{0, lpost}, __th_10)
	__th_12 := xaBeX64Emit([]any{3, 4, alWrap((fpOff + 24)), 0}, __th_11)
	__th_13 := xaBeX64Emit([]any{4, 0, 158}, __th_12)
	__th_14 := xaBeX64Emit([]any{4, 7, 4097}, __th_13)
	__th_15 := xaBeX64Emit([]any{1, 6, 10}, __th_14)
	__th_16 := xaBeX64Emit([]any{53}, __th_15)
	__th_17 := xaBeX64Emit([]any{2, 0, 4, alWrap((fpOff + 24))}, __th_16)
	return xaBeX64Emit([]any{0, ldone}, __th_17)
}

// Lower call.ext for target descriptor td: combined 16B frame (shadow + stack args + FP-segment node),
// bypassing gs: save/restore under tc-r15 (Win64 and Android x86-64). Standalone --out-obj SysV skips both swaps
// while the startup host gs: (TC[70032]) is 0 and swaps whenever it is non-zero, matching xa-be-x64-emit-call-ext.
func xaBeX64EmitCallExtTd(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, td any, st any) any {
	cName := xaAirVCalleeName(args)
	nfixed := xaAirVOpArg1(nth(1, args))
	cargs := alTail(alTail(args))
	win64P := alAnd((!(td == nil)), func() any { return xaTgtWin64AbiP(td) })
	tcR15P := alAnd((!(td == nil)), func() any { return xaTgtTcR15P(td) })
	clsR := xaBeX64ClassifyCArgsLoop(cargs, valtbl, win64P, 0, 0, 0, 0, nil)
	items := alHead(clsR)
	meta := alTail(clsR)
	nf := nth(1, meta)
	spillBytes := nth(2, meta)
	cmod := nth(2, st)
	libP := alAnd((!(cmod == nil)), func() any { return xaCmodLibModeP(cmod) })
	outObjP := alAnd((!(cmod == nil)), func() any { return xaCmodOutObjP(cmod) })
	swapGsP := alAnd(alOr(libP, func() any { return outObjP }), func() any { return (!alTruthy(tcR15P)) })
	zeroSkipP := alAnd(swapGsP, func() any { return (!alTruthy(libP)) })
	if (xaListLen(cargs) > 16) {
		panic(alCat("x64 call.ext exceeds 16-parameter FFI v2 limit: ", cName))
	} else if ((!alTruthy(win64P)) && (!alTruthy(tcR15P)) && (spillBytes == 0)) {
		return xaBeX64EmitCallExt(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
	} else {
		shadowBytes := func() any { if alTruthy(win64P) { return 32 }; return 0 }()
		fpOff := alWrap((shadowBytes + spillBytes))
		fpSegBytes := func() any { if alTruthy(swapGsP) { return 32 }; return 16 }()
		rawTot := alWrap((fpOff + fpSegBytes))
		tot := func() any { if ((rawTot & 15) == 0) { return rawTot }; return alWrap((rawTot + 8)) }()
		st1 := xaBeX64Emit([]any{12, 4, tot}, st)
		st2 := xaBeX64StoreCStackArgs(items, shadowBytes, locMap, vmap, fr, dataMap, st1)
		st3 := xaBeX64EmitCRegArgs(items, win64P, nfixed, locMap, vmap, fr, dataMap, st2)
		if alTruthy(swapGsP) {
			lpreR := xaBeX64NewLbl(".Lext_prctl_pre_", st3)
			lpre := alHead(lpreR)
			lcallR := xaBeX64NewLbl(".Lext_call_", alTail(lpreR))
			lcall := alHead(lcallR)
			lpostR := xaBeX64NewLbl(".Lext_prctl_post_", alTail(lcallR))
			lpost := alHead(lpostR)
			ldoneR := xaBeX64NewLbl(".Lext_done_", alTail(lpostR))
			ldone := alHead(ldoneR)
			st4 := func() any {
				__th_1 := alTail(ldoneR)
				__th_2 := xaBeX64Emit([]any{70, 11, 70056}, __th_1)
				__th_3 := xaBeX64Emit([]any{3, 4, fpOff, 11}, __th_2)
				__th_4 := xaBeX64Emit([]any{3, 4, alWrap((fpOff + 8)), 5}, __th_3)
				__th_5 := xaBeX64Emit([]any{14, 11, 4, fpOff}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 11}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70016, 12}, __th_6)
				__th_8 := xaBeX64Emit([]any{71, 70024, 13}, __th_7)
				return xaBeX64EmitExtGsPre(fpOff, zeroSkipP, lpre, lcall, __th_8)
			}()
			st5 := func() any { if (nfixed > 0) { return xaBeX64Emit([]any{4, 0, nf}, st4) }; return st4 }()
			st6 := func() any {
				__th_1 := st5
				__th_2 := xaBeX64Emit([]any{9, cName}, __th_1)
				__th_3 := xaBeX64EmitExtGsPost(fpOff, zeroSkipP, lpost, ldone, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 12, 70016}, __th_3)
				__th_5 := xaBeX64Emit([]any{70, 13, 70024}, __th_4)
				__th_6 := xaBeX64Emit([]any{2, 11, 4, fpOff}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70056, 11}, __th_6)
				return xaBeX64Emit([]any{11, 4, tot}, __th_7)
			}()
			return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6)
		} else {
			st4 := func() any {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{70, 11, 70056}, __th_1)
				__th_3 := xaBeX64Emit([]any{3, 4, fpOff, 11}, __th_2)
				__th_4 := xaBeX64Emit([]any{3, 4, alWrap((fpOff + 8)), 5}, __th_3)
				__th_5 := xaBeX64Emit([]any{14, 11, 4, fpOff}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 11}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70016, 12}, __th_6)
				return xaBeX64Emit([]any{71, 70024, 13}, __th_7)
			}()
			st5 := func() any { if ((!alTruthy(win64P)) && (nfixed > 0)) { return xaBeX64Emit([]any{4, 0, nf}, st4) }; return st4 }()
			st6 := func() any {
				__th_1 := st5
				__th_2 := xaBeX64Emit([]any{9, cName}, __th_1)
				__th_3 := xaBeX64Emit([]any{70, 12, 70016}, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 13, 70024}, __th_3)
				__th_5 := xaBeX64Emit([]any{2, 11, 4, fpOff}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 11}, __th_5)
				return xaBeX64Emit([]any{11, 4, tot}, __th_6)
			}()
			return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6)
		}
	}
}

// Lower call.ext: flush hp/hl, chain FP-segment node on stack into TC[70056], swap host gs: in --out-obj/--lib mode,
// call external C symbol with SysV 16B alignment, then restore gs:, hp/hl, and TC[70056]. A standalone --out-obj
// skips both swaps while the host gs saved at startup (TC[70032]) is 0, the glibc default: C code that never set gs
// does not read it, and the two wrgsbase (or arch_prctl syscalls) would otherwise cost every call 35 to 500 ns.
func xaBeX64EmitCallExt(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	cName := xaAirVCalleeName(args)
	nfixed := xaAirVOpArg1(nth(1, args))
	cargs := alTail(alTail(args))
	cnts := xaBeX64CountCArgs(cargs, valtbl, 0, 0)
	ng := alHead(cnts)
	nf := alTail(cnts)
	cmod := nth(2, st)
	libP := alAnd((!(cmod == nil)), func() any { return xaCmodLibModeP(cmod) })
	swapGsP := alOr(
		libP,
		func() any {
			return alAnd((!(cmod == nil)), func() any { return xaCmodOutObjP(cmod) })
		},
	)
	zeroSkipP := alAnd(swapGsP, func() any { return (!alTruthy(libP)) })
	if ((ng > 6) || (nf > 8)) {
		panic(alCat("x64 call.ext exceeds v1 register-only C-ABI limit (max 6 GPR, 8 FPR): ", cName))
	} else {
		st1 := xaBeX64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, st)
		if alTruthy(swapGsP) {
			lpreR := xaBeX64NewLbl(".Lext_prctl_pre_", st1)
			lpre := alHead(lpreR)
			lcallR := xaBeX64NewLbl(".Lext_call_", alTail(lpreR))
			lcall := alHead(lcallR)
			lpostR := xaBeX64NewLbl(".Lext_prctl_post_", alTail(lcallR))
			lpost := alHead(lpostR)
			ldoneR := xaBeX64NewLbl(".Lext_done_", alTail(lpostR))
			ldone := alHead(ldoneR)
			st2 := func() any {
				__th_1 := alTail(ldoneR)
				__th_2 := xaBeX64Emit([]any{12, 4, 32}, __th_1)
				__th_3 := xaBeX64Emit([]any{70, 11, 70056}, __th_2)
				__th_4 := xaBeX64Emit([]any{3, 4, 0, 11}, __th_3)
				__th_5 := xaBeX64Emit([]any{3, 4, 8, 5}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 4}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70016, 12}, __th_6)
				__th_8 := xaBeX64Emit([]any{71, 70024, 13}, __th_7)
				return xaBeX64EmitExtGsPre(0, zeroSkipP, lpre, lcall, __th_8)
			}()
			st3 := func() any { if (nfixed > 0) { return xaBeX64Emit([]any{4, 0, nf}, st2) }; return st2 }()
			st4 := func() any {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{9, cName}, __th_1)
				__th_3 := xaBeX64EmitExtGsPost(0, zeroSkipP, lpost, ldone, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 12, 70016}, __th_3)
				__th_5 := xaBeX64Emit([]any{70, 13, 70024}, __th_4)
				__th_6 := xaBeX64Emit([]any{2, 11, 4, 0}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70056, 11}, __th_6)
				return xaBeX64Emit([]any{11, 4, 32}, __th_7)
			}()
			return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st4)
		} else {
			st2 := func() any {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{12, 4, 16}, __th_1)
				__th_3 := xaBeX64Emit([]any{70, 11, 70056}, __th_2)
				__th_4 := xaBeX64Emit([]any{3, 4, 0, 11}, __th_3)
				__th_5 := xaBeX64Emit([]any{3, 4, 8, 5}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 4}, __th_5)
				__th_7 := xaBeX64Emit([]any{71, 70016, 12}, __th_6)
				return xaBeX64Emit([]any{71, 70024, 13}, __th_7)
			}()
			st3 := func() any { if (nfixed > 0) { return xaBeX64Emit([]any{4, 0, nf}, st2) }; return st2 }()
			st4 := func() any {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{9, cName}, __th_1)
				__th_3 := xaBeX64Emit([]any{70, 12, 70016}, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 13, 70024}, __th_3)
				__th_5 := xaBeX64Emit([]any{2, 11, 4, 0}, __th_4)
				__th_6 := xaBeX64Emit([]any{71, 70056, 11}, __th_5)
				return xaBeX64Emit([]any{11, 4, 16}, __th_6)
			}()
			return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st4)
		}
	}
}

// `l.fmin` / `l.fmax` (exact `(a < b) ? a : b` / `(a > b) ? a : b`, the branchless f64 select the AIR-L pass
// xa-air-opt-l-fminmax-fn fuses) as scalar `minsd` / `maxsd` (MIR 184 / 185) with `a` in the destination: SSE2
// returns the second operand on NaN and on equal (signed-zero) operands, which is that select bit-for-bit. Not
// commutative, so a `b` living in the destination register goes through a temp (xa-be-x64-emit-xmm-binop-ex).
func xaBeX64EmitFminmax(opstr any, d0Xloc any, args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitXmmBinopEx(
		func() any { if alEqual(opstr, "l.fmin") { return 184 }; return 185 }(),
		d0Xloc,
		nth(0, args),
		nth(1, args),
		locMap,
		vmap,
		fr,
		dataMap,
		st,
		"f64",
		nil,
		nil,
	)
}

