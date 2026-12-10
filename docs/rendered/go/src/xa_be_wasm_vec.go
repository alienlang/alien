// [Alien pure view (go) | 172 fns, 0 structs | 3 effectful]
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
func xaBeWasmVecReadyP() any {
	return nil
}

// Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
// local
func xaBeWasmFmaHelper(f32p any, subP any) any {
	if alTruthy(subP) {
		if alTruthy(f32p) {
			return "rt_fmsub_soft_f32"
		} else {
			return "rt_fmsub_soft_f64"
		}
	} else if alTruthy(f32p) {
		return "rt_fma_soft_f32"
	} else {
		return "rt_fma_soft_f64"
	}
}

// Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
func xaBeWasmEmitFma(ins any, subP any, fx any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	f32p := alEqual(xaBeWasmTyname(xaAirVDstType(d)), "f32")
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	r := xaBeWasmOps(xaAirInstArgs(ins), []any{vt, vt, vt}, fx, mc, acc)
	a := xaObjWasmCall(xaBeWasmFidx(xaBeWasmFmaHelper(f32p, subP), alTail(r)), alHead(r))
	return alCons(xaBeWasmSet(xaAirVDstName(d), vt, fx, a), alTail(r))
}

// Map both FP16 shapes to the same exact bit-conversion ABI.
// local
func xaBeWasmF16Helper(widenP any) any {
	if alTruthy(widenP) {
		return "rt_f16_to_f32"
	} else {
		return "rt_f32_to_f16"
	}
}

// Convert a raw half word or a binary32 value without routing through binary64.
func xaBeWasmEmitF16(ins any, widenP any, fx any, mc any, acc any) any {
	d := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	r := xaBeWasmOp(
		alHead(xaAirInstArgs(ins)),
		func() any { if alTruthy(widenP) { return 126 }; return 125 }(),
		nil,
		fx,
		mc,
		acc,
	)
	a := xaObjWasmCall(xaBeWasmFidx(xaBeWasmF16Helper(widenP), alTail(r)), alHead(r))
	return alCons(xaBeWasmSet(d, func() any { if alTruthy(widenP) { return 125 }; return 126 }(), fx, a), alTail(r))
}

// Push one native-width lane without promoting f32 or altering its bit pattern.
// local
func xaBeWasmLane(op any, code any, k any, fx any, mc any, acc any) any {
	r := xaBeWasmOp(op, 123, nil, fx, mc, acc)
	return alCons(xaObjWasmSimdLane(code, k, alHead(r)), alTail(r))
}

// Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
// local
func xaBeWasmVfmaLanes(args any, f32p any, k any, n any, callIdx any, fx any, mc any, acc any) any {
	if (k >= n) {
		return alCons(acc, mc)
	} else {
		code := func() any { if alTruthy(f32p) { return 31 }; return 33 }()
		ra := xaBeWasmLane(nth(0, args), code, k, fx, mc, acc)
		rb := xaBeWasmLane(nth(1, args), code, k, fx, alTail(ra), alHead(ra))
		rc := xaBeWasmLane(nth(2, args), code, k, fx, alTail(rb), alHead(rb))
		a := xaObjWasmSimdLane(
			func() any { if alTruthy(f32p) { return 32 }; return 34 }(),
			k,
			xaObjWasmCall(callIdx, alHead(rc)),
		)
		return xaBeWasmVfmaLanes(args, f32p, alWrap((k + 1)), n, callIdx, fx, alTail(rc), a)
	}
}

// Lower integer v.fma lanes as a wrapping product and wrapping sum.
// local
func xaBeWasmVfmaInt(args any, ety any, fx any, mc any, acc any) any {
	a := nth(0, args)
	b := nth(1, args)
	r0 := func() any { if alEqual(ety, "i8") { return xaBeWasmEmitVI8mul(a, b, fx, mc, acc) }; return xaBeWasmVpush2(a, b, xaBeWasmVbinCode("v.mul", ety), fx, mc, acc) }()
	r1 := xaBeWasmOp(nth(2, args), 123, nil, fx, alTail(r0), alHead(r0))
	return alCons(xaObjWasmSimd(xaBeWasmVbinCode("v.add", ety), alHead(r1)), alTail(r1))
}

// Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
func xaBeWasmEmitVfma(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	vi := xaBeWasmVinfo(xaBeWasmVopTy(alHead(args), fx))
	ety := alHead(vi)
	r := func() any {
		if alTruthy(xaBeWasmVflP(ety)) {
			f32p := alEqual(ety, "f32")
			idx := xaBeWasmFidx(xaBeWasmFmaHelper(f32p, nil), mc)
			r0 := xaBeWasmOp(alHead(args), 123, nil, fx, mc, acc)
			return xaBeWasmVfmaLanes(args, f32p, 0, nth(1, vi), idx, fx, alTail(r0), alHead(r0))
		} else {
			return xaBeWasmVfmaInt(args, ety, fx, mc, acc)
		}
	}()
	return alCons(xaBeWasmSet(d, 123, fx, alHead(r)), alTail(r))
}

// Widen four unsigned half-word patterns from the selected half of the source vector.
// local
func xaBeWasmVf16Widen(src any, base any, k any, idx any, fx any, mc any, acc any) any {
	if (k >= 4) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmLane(src, 25, alWrap((base + k)), fx, mc, acc)
		a := xaObjWasmSimdLane(32, k, xaObjWasmCall(idx, alCons(173, alHead(r))))
		return xaBeWasmVf16Widen(src, base, alWrap((k + 1)), idx, fx, alTail(r), a)
	}
}

// Round four binary32 lanes and insert the returned half words at the given result offset.
// local
func xaBeWasmVf16Narrow(src any, base any, k any, idx any, fx any, mc any, acc any) any {
	if (k >= 4) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmLane(src, 31, k, fx, mc, acc)
		a := xaObjWasmSimdLane(26, alWrap((base + k)), alCons(167, xaObjWasmCall(idx, alHead(r))))
		return xaBeWasmVf16Narrow(src, base, alWrap((k + 1)), idx, fx, alTail(r), a)
	}
}

// Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
func xaBeWasmEmitVf16(ins any, widenP any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	idx := xaBeWasmFidx(xaBeWasmF16Helper(widenP), mc)
	a0 := xaObjWasmSimdBytes(12, xaBeWasmVconstRep(0, 8, 2, nil), acc)
	r := func() any {
		if alTruthy(widenP) {
			return xaBeWasmVf16Widen(alHead(args), alWrap((4 * xaAirVOpArg1(nth(1, args)))), 0, idx, fx, mc, a0)
		} else {
			lo := xaBeWasmVf16Narrow(alHead(args), 0, 0, idx, fx, mc, a0)
			return xaBeWasmVf16Narrow(nth(1, args), 4, 0, idx, fx, alTail(lo), alHead(lo))
		}
	}()
	return alCons(xaBeWasmSet(d, 123, fx, alHead(r)), alTail(r))
}

// Push a signed byte dot's four pair sums from the selected half of both inputs.
// local
func xaBeWasmSdotByteHalf(a any, b any, extend any, fx any, mc any, acc any) any {
	ra := xaBeWasmOp(a, 123, nil, fx, mc, acc)
	rb := xaBeWasmOp(b, 123, nil, fx, alTail(ra), xaObjWasmSimd(extend, alHead(ra)))
	return alCons(xaObjWasmSimd(186, xaObjWasmSimd(extend, alHead(rb))), alTail(rb))
}

// Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
// local
func xaBeWasmSdotByteShuffle(a any, b any, mask any, fx any, mc any, acc any) any {
	lo := xaBeWasmSdotByteHalf(a, b, 135, fx, mc, acc)
	hi := xaBeWasmSdotByteHalf(a, b, 136, fx, alTail(lo), alHead(lo))
	return alCons(xaObjWasmSimdBytes(13, mask, alHead(hi)), alTail(hi))
}

// Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
func xaBeWasmEmitVsdot(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	a := nth(1, args)
	b := nth(2, args)
	d0 := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	ety := alHead(xaBeWasmVinfo(xaBeWasmVopTy(a, fx)))
	r0 := xaBeWasmOp(alHead(args), 123, nil, fx, mc, acc)
	r := func() any {
		if alEqual(ety, "i16") {
			return xaBeWasmVpush2(a, b, 186, fx, alTail(r0), alHead(r0))
		} else {
			ev := xaBeWasmSdotByteShuffle(
				a,
				b,
				[]any{0, 1, 2, 3, 8, 9, 10, 11, 16, 17, 18, 19, 24, 25, 26, 27},
				fx,
				alTail(r0),
				alHead(r0),
			)
			od := xaBeWasmSdotByteShuffle(
				a,
				b,
				[]any{4, 5, 6, 7, 12, 13, 14, 15, 20, 21, 22, 23, 28, 29, 30, 31},
				fx,
				alTail(ev),
				alHead(ev),
			)
			return alCons(xaObjWasmSimd(174, alHead(od)), alTail(od))
		}
	}()
	return alCons(xaBeWasmSet(d0, 123, fx, xaObjWasmSimd(174, alHead(r))), alTail(r))
}

// Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
func xaBeWasmSdotFixtureBytes(src any) any {
	parsed := xaAirParseStr(src)
	m := func() any { if alTruthy(xaAirErrP(parsed)) { return func() any { panic(alTail(parsed)) }() }; return alTail(parsed) }()
	ok := xaAirVerifyModOpts(m, true)
	fns := func() any { if alTruthy(alHead(ok)) { return xaAirModFuncs(m) }; return func() any { panic(xaAirDrvJoinErrs(nth(1, ok), "")) }() }()
	infos := alPut(alPut(alPut(map[any]any{}, "rt_wasm_oob_trap", []any{0}), "rt_wasm_stack_trap", []any{0}), "__wasm_chk16_off", []any{2})
	mc := alPut(alPut(map[any]any{}, "nogc", map[any]any{}), "fns", infos)
	chk := nth(1, xaBeWasmStubBody("__wasm_chk16_off", mc))
	return xaObjWasmEmit(
		[]any{
			alCons(alSym("types"), []any{[]any{nil, []any{126}}, []any{nil, nil}, []any{[]any{126, 126}, []any{127}}}),
			alCons(alSym("imports"), []any{[]any{"host", "trap", 1}, []any{"host", "unused", 1}}),
			alCons(alSym("funcs"), []any{[]any{2, nil, reverse(chk)}, xaBeWasmSimdFn(alHead(fns), 0, 0, mc)}),
			alCons(alSym("memory"), []any{19, 19}),
			alCons(alSym("globals"), xaBeWasmGlobals(1245184, 0, 0, mc)),
			alCons(alSym("exports"), []any{[]any{"check", 0, 3}, []any{"memory", 2, 0}}),
		},
	)
}

// Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
// local
// !caps: (!io !try !jit)
func xaBeWasmFpxFixtureBytes(src any) any {
	parsed := xaAirParseStr(src)
	raw := func() any { if alTruthy(xaAirErrP(parsed)) { return func() any { panic(alTail(parsed)) }() }; return alTail(parsed) }()
	verified := xaAirM4bRequireVerified(xaAirVerifyModOpts(raw, true))
	td := xaTgtLookup("wasm32-unknown-unknown")
	p := xaObjPrepLmod(
		[]any{
			[]any{alSym("extern-c"), alSym("dummy"), "dummy", nil, alSym("->"), alSym("i64")},
			[]any{alSym("def"), alSym("noop"), nil, alSym("!ffi"), []any{alSym("dummy")}},
		},
		td,
		nil,
		"",
		nil,
		nil,
		"all",
		true,
		nil,
		nil,
		nil,
		nil,
	)
	prepared := nth(1, p)
	m := xaAirMkMod(
		"fixture",
		xaAirModData(prepared),
		xaAppendFast(xaAirModFuncs(raw), xaAirModFuncs(prepared)),
		alCons("privileged", xaAirModAttrs(prepared)),
	)
	return xaBeWasmCompileMod(
		nth(0, p),
		m,
		nth(2, p),
		nth(3, p),
		nth(4, p),
		nil,
		"",
		nil,
		nth(6, p),
		td,
		65536,
	)
}

// Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
// !caps: (!io !fs !try !jit)
func xaBeWasmSdotFixtureCli() any {
	args := xaObjCliAfterDd(sysArgv())
	src := readFile(alHead(args))
	xaObjWriteFile(
		nth(1, args),
		func() any { if alTruthy(nth(2, args)) { return xaBeWasmFpxFixtureBytes(src) }; return xaBeWasmSdotFixtureBytes(src) }(),
	)
	return 0
}

// Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
// The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
// owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
// Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
func xaBeWasmMemPlan(imagePages any, wasi any, imports any, mc any) any {
	rawMax := xaBeWasmO(mc, "max-pages")
	maxPages := func() any { if numberp(rawMax) { return rawMax }; return xaBeWasmMaxPages() }()
	_mchk := func() any { if ((maxPages < 1) || (maxPages > 65536)) { return func() any { panic(alCat("xa-be-wasm: invalid max-pages ", alStr(maxPages), " (expected 1..65536)")) }() }; return true }()
	impMem := (!(xaBeWasmO(mc, "import-memory") == nil))
	_ichk := func() any { if (alTruthy(impMem) && alTruthy(wasi)) { return func() any { panic("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)") }() }; return true }()
	_cchk := func() any { if (alTruthy(impMem) && alTruthy(xaBeWasmEnvImportP(imports, "memory"))) { return func() any { panic(alCat("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol ", "\"memory\" also imports env.memory (rename the extern-c symbol)")) }() }; return true }()
	rawMin := xaBeWasmO(mc, "min-pages")
	minPages := func() any {
		if numberp(rawMin) {
			return rawMin
		} else if (maxPages < 128) {
			return maxPages
		} else {
			return 128
		}
	}()
	_nchk := func() any { if ((minPages < 1) || (minPages > maxPages)) { return func() any { panic(alCat("xa-be-wasm: min-pages (", alStr(minPages), ") exceeds max-pages (", alStr(maxPages), ")")) }() }; return true }()
	initPages := func() any { if (imagePages > minPages) { return imagePages }; return minPages }()
	needPages := alWrap((imagePages + xaBeWasmInitHeapPages(mc)))
	if (imagePages >= maxPages) {
		panic(alCat("xa-be-wasm: static image (", alStr(imagePages), " pages) meets or exceeds wasm32 memory maximum (", alStr(maxPages), " pages)"))
	} else if (needPages > maxPages) {
		panic(alCat("xa-be-wasm: wasm32 memory maximum (", alStr(maxPages), " pages) cannot hold the static image (", alStr(imagePages), " pages) plus the runtime startup heap; it needs at least ", alStr(needPages), " pages"))
	} else {
		return []any{initPages, maxPages, impMem}
	}
}

// Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
// nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
func xaBeWasmInitHeapPages(mc any) any {
	nb := xaBeWasmMg(mc, "nursery")
	return alDiv(alWrap((alWrap((func() any { if numberp(nb) { return nb }; return 4194304 }() + 135168)) + 65535)), 65536)
}

// True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
func xaBeWasmEnvImportP(imps any, field any) any {
	if (imps == nil) {
		return nil
	} else if (alEqual(nth(0, alHead(imps)), "env") && alEqual(nth(1, alHead(imps)), field)) {
		return true
	} else {
		return xaBeWasmEnvImportP(alTail(imps), field)
	}
}

// Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
// data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
func xaBeWasmScanRecBody(xs any, oobFidx any, tgs any, refs any, tns any) any {
	if (xs == nil) {
		return []any{tgs, refs, tns}
	} else if pairp(alHead(xs)) {
		h := alHead(alHead(xs))
		if (alEq(h, alSym("a32")) || alEq(h, alSym("a64"))) {
			return xaBeWasmScanRecBody(alTail(xs), oobFidx, tgs, alCons(nth(1, alHead(xs)), refs), tns)
		} else if alEq(h, alSym("tslot")) {
			return xaBeWasmScanRecBody(alTail(xs), oobFidx, tgs, refs, alCons(nth(1, alHead(xs)), tns))
		} else if alEq(h, alSym("tbr")) {
			return xaBeWasmScanRecBody(alTail(xs), oobFidx, alCons(oobFidx, tgs), refs, tns)
		} else {
			return xaBeWasmScanRecBody(alTail(xs), oobFidx, tgs, refs, tns)
		}
	} else if ((alHead(xs) == 16) || (alHead(xs) == 18) || (alHead(xs) == 210)) {
		r := xaObjWasmPpUleb(alTail(xs), 0, 1)
		return xaBeWasmScanRecBody(alTail(r), oobFidx, alCons(alHead(r), tgs), refs, tns)
	} else {
		return xaBeWasmScanRecBody(
			alHead(xaObjWasmPpCopyImm(alHead(xs), alTail(xs), nil)),
			oobFidx,
			tgs,
			refs,
			tns,
		)
	}
}

// Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`.
func xaBeWasmScanRecs(recs any, idx any, oobFidx any, cmap any, rmap any, tmap any) any {
	if (recs == nil) {
		return []any{cmap, rmap, tmap}
	} else {
		sr := xaBeWasmScanRecBody(reverse(nth(4, alHead(recs))), oobFidx, nil, nil, nil)
		return xaBeWasmScanRecs(
			alTail(recs),
			alWrap((idx + 1)),
			oobFidx,
			alPut(cmap, idx, nth(0, sr)),
			alPut(rmap, idx, nth(1, sr)),
			alPut(tmap, idx, nth(2, sr)),
		)
	}
}

// First non-label opcode in a forward data block, or -1 if none.
// local
func xaBeWasmBlkFirstOp(ins any) any {
	if (ins == nil) {
		return -1
	} else if (alHead(alHead(ins)) == 0) {
		return xaBeWasmBlkFirstOp(alTail(ins))
	} else {
		return alHead(alHead(ins))
	}
}

// Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
// local
func xaBeWasmFinalizeBlk(alRev any, bodyRev any) any {
	body := reverse(bodyRev)
	fop := xaBeWasmBlkFirstOp(body)
	if pairp(alRev) {
		return xaAppendFast(reverse(alRev), body)
	} else if ((fop == 46) || (fop == 47) || (fop == 49)) {
		return alCons([]any{50}, body)
	} else {
		return body
	}
}

// True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
// local
func xaBeWasmBodyHasPayloadP(body any) any {
	if (body == nil) {
		return nil
	} else {
		op := alHead(alHead(body))
		if ((op == 0) || (op == 50) || (op == 51)) {
			return xaBeWasmBodyHasPayloadP(alTail(body))
		} else {
			return true
		}
	}
}

// Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
// Fails closed if any data payload appears without a preceding label.
func xaBeWasmSplitDataBlocks(ins any, al any, lbls any, body any, inRoots any, acc any) any {
	if (ins == nil) {
		if (pairp(body) && (lbls == nil)) {
			panic("xa-be-wasm-split-data-blocks: unlabeled data item")
		} else {
			return reverse(func() any { if pairp(lbls) { return alCons([]any{lbls, xaBeWasmFinalizeBlk(al, body)}, acc) }; return acc }())
		}
	} else {
		x := alHead(ins)
		op := alHead(x)
		if alTruthy(inRoots) {
			lbls1 := func() any { if (op == 0) { return alCons(nth(1, x), lbls) }; return lbls }()
			body1 := alCons(x, body)
			if ((op == 0) && alEqual(nth(1, x), "rt_static_roots_end")) {
				return xaBeWasmSplitDataBlocks(
					alTail(ins),
					nil,
					nil,
					nil,
					nil,
					alCons([]any{lbls1, xaBeWasmFinalizeBlk(al, body1)}, acc),
				)
			} else {
				return xaBeWasmSplitDataBlocks(alTail(ins), al, lbls1, body1, true, acc)
			}
		} else if ((op == 50) || (op == 51)) {
			if alTruthy(xaBeWasmBodyHasPayloadP(body)) {
				if (lbls == nil) {
					panic("xa-be-wasm-split-data-blocks: unlabeled data item")
				} else {
					return xaBeWasmSplitDataBlocks(
						alTail(ins),
						[]any{x},
						nil,
						nil,
						nil,
						alCons([]any{lbls, xaBeWasmFinalizeBlk(al, body)}, acc),
					)
				}
			} else if pairp(body) {
				return xaBeWasmSplitDataBlocks(alTail(ins), al, lbls, alCons(x, body), nil, acc)
			} else {
				return xaBeWasmSplitDataBlocks(alTail(ins), alCons(x, al), lbls, body, nil, acc)
			}
		} else if (op == 0) {
			nm := nth(1, x)
			if alEqual(nm, "rt_static_roots_start") {
				if (pairp(body) && (lbls == nil)) {
					panic("xa-be-wasm-split-data-blocks: unlabeled data item")
				} else {
					acc1 := func() any { if pairp(lbls) { return alCons([]any{lbls, xaBeWasmFinalizeBlk(al, body)}, acc) }; return acc }()
					return xaBeWasmSplitDataBlocks(
						alTail(ins),
						func() any { if pairp(body) { return nil }; return al }(),
						[]any{nm},
						[]any{x},
						true,
						acc1,
					)
				}
			} else if alTruthy(xaBeWasmBodyHasPayloadP(body)) {
				if (lbls == nil) {
					panic("xa-be-wasm-split-data-blocks: unlabeled data item")
				} else {
					return xaBeWasmSplitDataBlocks(
						alTail(ins),
						nil,
						[]any{nm},
						[]any{x},
						nil,
						alCons([]any{lbls, xaBeWasmFinalizeBlk(al, body)}, acc),
					)
				}
			} else {
				return xaBeWasmSplitDataBlocks(alTail(ins), al, alCons(nm, lbls), alCons(x, body), nil, acc)
			}
		} else if (lbls == nil) {
			panic(alCat("xa-be-wasm-split-data-blocks: unlabeled data item op ", alStr(op)))
		} else {
			return xaBeWasmSplitDataBlocks(alTail(ins), al, lbls, alCons(x, body), nil, acc)
		}
	}
}

// True when any label in `lbls` is present in `ref`.
// local
func xaBeWasmBlkLiveP(lbls any, ref any) any {
	if (lbls == nil) {
		return nil
	} else if (!(alGet(ref, alHead(lbls)) == nil)) {
		return true
	} else {
		return xaBeWasmBlkLiveP(alTail(lbls), ref)
	}
}

// Collect quad-label references from every block in `blks` that is currently live in `ref`.
// local
func xaBeWasmFilterBlksRefs(blks any, ref any) any {
	if (blks == nil) {
		return ref
	} else {
		b := alHead(blks)
		return xaBeWasmFilterBlksRefs(
			alTail(blks),
			func() any { if alTruthy(xaBeWasmBlkLiveP(alHead(b), ref)) { return xaBeWasmCollectDataRefs(nth(1, b), ref) }; return ref }(),
		)
	}
}

// Flatten instructions of all live blocks in `blks` in original emission order.
func xaBeWasmFlattenLiveBlks(blks any, ref any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else {
		b := alHead(blks)
		return xaBeWasmFlattenLiveBlks(
			alTail(blks),
			ref,
			func() any { if alTruthy(xaBeWasmBlkLiveP(alHead(b), ref)) { return xaRevPrepend(nth(1, b), acc) }; return acc }(),
		)
	}
}

// Insert every string in `xs` into label-set map `m`.
// local
func xaBeWasmPutLbls(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xaBeWasmPutLbls(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
// local
func xaBeWasmAddFidxRefs(ks any, rmap any, ref any) any {
	if (ks == nil) {
		return ref
	} else {
		return xaBeWasmAddFidxRefs(alTail(ks), rmap, xaBeWasmPutLbls(alGet(rmap, alHead(ks)), ref))
	}
}

// Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
// local
func xaBeWasmDataFix(mod any, funord any, strord any, rtBlks any, rawBlks any, ref any) any {
	ref1 := xaBeWasmFilterBlksRefs(rtBlks, ref)
	ref2 := xaBeWasmFilterBlksRefs(rawBlks, ref1)
	usedClos := xaBeWasmUsedFnclos(funord, mod, ref2, nil)
	usedStrs := xaBeWasmUsedStrs(strord, mod, ref2, nil)
	ref3 := xaBeWasmCollectDataRefs(xaNormInsts(reverse(xaEmitDataFnclos(usedClos, mod, nil))), ref2)
	ref4 := xaBeWasmCollectDataRefs(xaNormInsts(reverse(xaEmitDataStrs(usedStrs, mod, nil))), ref3)
	if (alLen(ref4) > alLen(ref)) {
		return xaBeWasmDataFix(mod, funord, strord, rtBlks, rawBlks, ref4)
	} else {
		return []any{ref4, usedStrs, usedClos}
	}
}

// Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`.
// local
func xaBeWasmAddFidxThunks(ks any, tmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaBeWasmAddFidxThunks(alTail(ks), tmap, xaRevPrepend(alGet(tmap, alHead(ks)), acc))
	}
}

// Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`.
// local
func xaBeWasmScanThunksList(fnms any, mc3 any, oobFidx any, seenTh any, ordRev any, tgs any, refs any) any {
	if (fnms == nil) {
		return []any{seenTh, ordRev, tgs, refs}
	} else {
		fnm := alHead(fnms)
		if ((fnm == nil) || (!(alGet(seenTh, fnm) == nil))) {
			return xaBeWasmScanThunksList(alTail(fnms), mc3, oobFidx, seenTh, ordRev, tgs, refs)
		} else {
			sr := xaBeWasmScanRecBody(reverse(xaBeWasmThunkBody(fnm, mc3)), oobFidx, tgs, refs, nil)
			return xaBeWasmScanThunksList(
				xaAppendFast(nth(2, sr), alTail(fnms)),
				mc3,
				oobFidx,
				alPut(seenTh, fnm, true),
				alCons(fnm, ordRev),
				nth(0, sr),
				nth(1, sr),
			)
		}
	}
}

// Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`.
// local
func xaBeWasmCodeLblsToFnms(ks any, mc3 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		fnm := xaBeWasmCodeLblName(alHead(ks), mc3)
		return xaBeWasmCodeLblsToFnms(
			alTail(ks),
			mc3,
			func() any { if (fnm == nil) { return acc }; return alCons(fnm, acc) }(),
		)
	}
}

// Filter `tgs` to function indices not yet present in `seen`.
// local
func xaBeWasmUnseenTgs(tgs any, seen any, acc any) any {
	if (tgs == nil) {
		return acc
	} else if (!(alGet(seen, alHead(tgs)) == nil)) {
		return xaBeWasmUnseenTgs(alTail(tgs), seen, acc)
	} else {
		return xaBeWasmUnseenTgs(alTail(tgs), seen, alCons(alHead(tgs), acc))
	}
}

// Iterate joint function + data + lazy closure-thunk reachability to a fixed point.
// local
func xaBeWasmJointLoop(roots any, seen any, seenTh any, ordRev any, ref any, cmap any, rmap any, tmap any, mod any, funord any, strord any, rtBlks any, rawBlks any, mc3 any, oobFidx any) any {
	seen1 := xaObjWasmPpReach(roots, cmap, seen)
	ks := mapKeys(seen1)
	ref1 := xaBeWasmAddFidxRefs(ks, rmap, ref)
	df := xaBeWasmDataFix(mod, funord, strord, rtBlks, rawBlks, ref1)
	ref2 := nth(0, df)
	thCands := xaBeWasmCodeLblsToFnms(mapKeys(ref2), mc3, xaBeWasmAddFidxThunks(ks, tmap, nil))
	tr := xaBeWasmScanThunksList(thCands, mc3, oobFidx, seenTh, ordRev, nil, nil)
	seenTh2 := nth(0, tr)
	ordRev2 := nth(1, tr)
	newTgs := xaBeWasmUnseenTgs(nth(2, tr), seen1, nil)
	ref3 := xaBeWasmPutLbls(nth(3, tr), ref2)
	if (pairp(newTgs) || (alLen(ref3) > alLen(ref2)) || (alLen(seenTh2) > alLen(seenTh))) {
		return xaBeWasmJointLoop(
			newTgs,
			seen1,
			seenTh2,
			ordRev2,
			ref3,
			cmap,
			rmap,
			tmap,
			mod,
			funord,
			strord,
			rtBlks,
			rawBlks,
			mc3,
			oobFidx,
		)
	} else {
		return []any{seen1, ref3, nth(1, df), nth(2, df), reverse(ordRev2)}
	}
}

// Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks.
// local
func xaBeWasmAllocThunks(fnms any, mc any) any {
	if (fnms == nil) {
		return mc
	} else {
		return xaBeWasmAllocThunks(alTail(fnms), alTail(xaBeWasmThunkSlot(alHead(fnms), mc)))
	}
}

// Filter public export names to functions whose static closure label is already live in `ref-final`.
// local
func xaBeWasmFilterLiveExports(names any, mod any, refFinal any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		clbl := xaCloLblOf(alHead(frec), fname, mod)
		return xaBeWasmFilterLiveExports(
			alTail(names),
			mod,
			refFinal,
			func() any { if (!(alGet(refFinal, clbl) == nil)) { return alCons(fname, acc) }; return acc }(),
		)
	}
}

// Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run.
// local
func xaBeWasmEmitZeroSlots(ents any, pfx any, mod any, acc any) any {
	if (ents == nil) {
		return acc
	} else {
		return xaBeWasmEmitZeroSlots(
			alTail(ents),
			pfx,
			mod,
			xaAsm(acc, label(xaObjSym(pfx, alHead(alHead(ents)), mod)), quadData(0)),
		)
	}
}

// Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops.
// local
func xaBeWasmEmitPackedBlob(ents any, acc any) any {
	if (ents == nil) {
		return acc
	} else {
		s := alTail(alHead(ents))
		n := alLen(s)
		b0 := (n & 255)
		b1 := (alShr(n, 8) & 255)
		b2 := (alShr(n, 16) & 255)
		b3 := (alShr(n, 24) & 255)
		hdr := bytesConcat([]any{bytesByte(b0), bytesByte(b1), bytesByte(b2), bytesByte(b3)})
		return xaBeWasmEmitPackedBlob(alTail(ents), alCons([]any{48, s}, alCons([]any{48, hdr}, acc)))
	}
}

// Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, and mutable globals.
// local
func xaBeWasmBuildD7(mod any, lbigs any, lquos any, lsyms any) any {
	d0 := func() any {
		__th_1 := xaAsm(nil, label("xa_user_globals_start"), label("xa_const_globals_start"))
		__th_2 := xaAsmLbl("xa_wasm_big_slots_start", __th_1)
		__th_3 := xaBeWasmEmitZeroSlots(lbigs, "xbig_", mod, __th_2)
		__th_4 := xaBeWasmEmitZeroSlots(lquos, "xq_", mod, __th_3)
		__th_5 := xaAsmLbl("xa_wasm_sym_slots_start", __th_4)
		__th_6 := xaBeWasmEmitZeroSlots(lsyms, "xsym_", mod, __th_5)
		__th_7 := xaAsmLbl("xa_const_globals_end", __th_6)
		__th_8 := xaAsmLbl("xa_mut_globals_start", __th_7)
		__th_9 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, __th_8)
		__th_10 := xaAsmLbl("xa_mut_globals_end", __th_9)
		return xaAsmLbl("xa_user_globals_end", __th_10)
	}()
	d1 := func() any { if (lsyms == nil) { return d0 }; return alCons([]any{50}, xaBeWasmEmitPackedBlob(lsyms, xaAsm(d0, label("xa_wasm_sym_blob")))) }()
	d2 := func() any { if (lbigs == nil) { return d1 }; return alCons([]any{50}, xaBeWasmEmitPackedBlob(lbigs, xaAsm(d1, label("xa_wasm_big_blob")))) }()
	return d2
}

// Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`.
// local
func xaBeWasmBuildTailRev(mod any, refFinal any) any {
	t0 := func() any {
		if (alGet(refFinal, "xa_exports_table") == nil) {
			return nil
		} else {
			__th_1 := xaAsm(nil, label("xa_exports_table"))
			__th_2 := xaEmitDataExportsBody(
				xaBeWasmFilterLiveExports(xaExportNamesFor(mod), mod, refFinal, nil),
				mod,
				__th_1,
			)
			return xaEmitExportsTermOnto(__th_2)
		}
	}()
	if (alGet(refFinal, "xa_prof_table") == nil) {
		return t0
	} else {
		return xaEmitDataProfTable(mod, t0)
	}
}

// Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
// Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
func xaBeWasmLayoutDataShaken(preRecs any, nimp any, exportFidxs any, bcloRefs any, mc3 any) any {
	mod := alGet(mc3, "cmod")
	oobFidx := xaBeWasmFidx("rt_wasm_oob_trap", mc3)
	sr := xaBeWasmScanRecs(preRecs, nimp, oobFidx, map[any]any{}, map[any]any{}, map[any]any{})
	rtBlks := xaBeWasmSplitDataBlocks(xaNormInsts(xaBeWasmRtData(bcloRefs)), nil, nil, nil, nil, nil)
	owndata := xaBeWasmOwnData()
	d7 := xaBeWasmBuildD7(mod, alGet(mc3, "live-bigs"), alGet(mc3, "live-quos"), alGet(mc3, "live-syms"))
	rawBlks := xaBeWasmSplitDataBlocks(
		xaNormInsts(xaAirPoolRawData(xaCmodXcmdata(mod))),
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	baseRef := func() any {
		__th_1 := alPut(alPut(alPut(map[any]any{}, "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true)
		__th_2 := xaBeWasmCollectDataRefs(owndata, __th_1)
		return xaBeWasmCollectDataRefs(xaNormInsts(reverse(d7)), __th_2)
	}()
	jf := xaBeWasmJointLoop(
		exportFidxs,
		map[any]any{},
		map[any]any{},
		nil,
		baseRef,
		nth(0, sr),
		nth(1, sr),
		nth(2, sr),
		mod,
		xaCmodXcmfunord(mod),
		reverse(xaCmodXcmstrord(mod)),
		rtBlks,
		rawBlks,
		mc3,
		oobFidx,
	)
	liveSeen := nth(0, jf)
	refFinal := nth(1, jf)
	mc3b := xaBeWasmAllocThunks(nth(4, jf), mc3)
	tailRev := xaBeWasmBuildTailRev(mod, refFinal)
	rtdata := xaBeWasmFlattenLiveBlks(rtBlks, refFinal, nil)
	rawKept := xaBeWasmFlattenLiveBlks(rawBlks, refFinal, nil)
	udata := func() any {
		__th_1 := d7
		__th_2 := xaEmitDataStrs(nth(2, jf), mod, __th_1)
		__th_3 := xaRevPrepend(rawKept, __th_2)
		__th_4 := xaEmitDataFnclos(nth(3, jf), mod, __th_3)
		__th_5 := xaRevPrepend(reverse(tailRev), __th_4)
		__th_6 := reverse(__th_5)
		return xaNormInsts(__th_6)
	}()
	dataAll := xaAppendFast(rtdata, xaAppendFast(udata, owndata))
	base := xaBeWasmDataBase(mc3b)
	p1 := xaBeWasmDataPass1(dataAll, base, map[any]any{})
	ffiBase := xaBeWasmAlign(alHead(p1), 65536)
	ffiLimit := (ffiBase + xaBeWasmFfiSize(mc3b))
	mmapBase := ffiLimit
	amap := func() any {
		__th_1 := alTail(p1)
		__th_2 := xaBeWasmMput("rt_wasm_scratch_cells", xaBeWasmScratch(mc3b), __th_1)
		__th_3 := xaBeWasmMput("rt_wasm_mmap_base", mmapBase, __th_2)
		__th_4 := xaBeWasmMput("rt_wasm_ffi_base", ffiBase, __th_3)
		return xaBeWasmMput("rt_wasm_ffi_limit", ffiLimit, __th_4)
	}()
	p2 := xaBeWasmDataPass2(dataAll, base, amap, mc3b, nil)
	segs := xaBeWasmSegments(reverse(alHead(p2)), base)
	return []any{segs, amap, ffiBase, ffiLimit, mmapBase, alTail(p2), liveSeen}
}

// Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
func xaBeWasmFinishFuncsLive(recs any, idx any, thunkBase any, liveSeen any, amap any, mc any, acc any, names any) any {
	if (recs == nil) {
		return []any{reverse(acc), mc, reverse(names)}
	} else {
		r := alHead(recs)
		if ((idx < thunkBase) && (alGet(liveSeen, idx) == nil)) {
			return xaBeWasmFinishFuncsLive(
				alTail(recs),
				alWrap((idx + 1)),
				thunkBase,
				liveSeen,
				amap,
				mc,
				alCons([]any{0, nil, nil, nil, nil}, acc),
				alCons(nth(0, r), names),
			)
		} else {
			tr := xaBeWasmTypeIdx(nth(1, r), nth(2, r), mc)
			np := xaObjWasmLen(nth(1, r))
			res0 := xaBeWasmResolveBody(nth(4, r), amap, alGet(mc, "thunks"), nil)
			res1 := xaBeWasmPeepSetget(res0, np)
			pp := xaObjWasmPpBody(res1, np, nth(3, r), nth(2, r), xaBeWasmFidx("rt_wasm_oob_trap", mc))
			return xaBeWasmFinishFuncsLive(
				alTail(recs),
				alWrap((idx + 1)),
				thunkBase,
				liveSeen,
				amap,
				alTail(tr),
				alCons([]any{alHead(tr), nth(2, pp), nth(0, pp), nth(1, pp), nth(3, pp)}, acc),
				alCons(nth(0, r), names),
			)
		}
	}
}

// Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name.
// local
func xaBeWasmUfnLblRev(flm any, ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		nm := alHead(ks)
		h := alGet(flm, nm)
		if (h == nil) {
			return xaBeWasmUfnLblRev(flm, alTail(ks), m)
		} else {
			m1 := func() any { if stringp(nth(0, h)) { return alPut(m, nth(0, h), nm) }; return m }()
			m2 := func() any { if stringp(nth(1, h)) { return alPut(m1, nth(1, h), nm) }; return m1 }()
			return xaBeWasmUfnLblRev(flm, alTail(ks), m2)
		}
	}
}

// Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil.
// local
func xaBeWasmUfnResolve(s any, ufnSet any, lblRev any) any {
	if (!stringp(s)) {
		return nil
	} else if (!(alGet(ufnSet, s) == nil)) {
		return s
	} else {
		hit := alGet(lblRev, s)
		if (stringp(hit) && (!(alGet(ufnSet, hit) == nil))) {
			return hit
		} else {
			return nil
		}
	}
}

// Collect user function names referenced by instructions `i..n-1` of a block.
// local
func xaBeWasmUfnScanInsts(insts any, i any, n any, ufnSet any, lblRev any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		cand := func() any {
			if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "h.clo.new")) {
				return xaAirVCalleeName(args)
			} else if alEqual(op, "l.sym.addr") {
				return alStr(xaAirVOpArg1(alHead(args)))
			} else {
				return nil
			}
		}()
		hit := func() any { if (cand == nil) { return nil }; return xaBeWasmUfnResolve(cand, ufnSet, lblRev) }()
		return xaBeWasmUfnScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			ufnSet,
			lblRev,
			func() any { if (hit == nil) { return acc }; return alCons(hit, acc) }(),
		)
	}
}

// Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators).
// local
func xaBeWasmUfnScanBlks(blks any, bi any, nb any, ufnSet any, lblRev any, acc any) any {
	if (bi >= nb) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		a1 := xaBeWasmUfnScanInsts(insts, 0, xaAirVNinsts(insts), ufnSet, lblRev, acc)
		tm := xaAirBlkTerm(b)
		op := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		hit := func() any { if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) { return xaBeWasmUfnResolve(xaAirVCalleeName(xaAirTermArgs(tm)), ufnSet, lblRev) }; return nil }()
		return xaBeWasmUfnScanBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			ufnSet,
			lblRev,
			func() any { if (hit == nil) { return a1 }; return alCons(hit, a1) }(),
		)
	}
}

// Worklist DFS marking every user function transitively reachable from `wl`.
// local
func xaBeWasmUfnReach(wl any, seen any, fnMap any, ufnSet any, lblRev any) any {
	if (wl == nil) {
		return seen
	} else if (!(alGet(seen, alHead(wl)) == nil)) {
		return xaBeWasmUfnReach(alTail(wl), seen, fnMap, ufnSet, lblRev)
	} else {
		nm := alHead(wl)
		f := alGet(fnMap, nm)
		blks := func() any { if (f == nil) { return nil }; return xaAirFnBlocks(f) }()
		refs := func() any { if (blks == nil) { return nil }; return xaBeWasmUfnScanBlks(blks, 0, xaAirVNblks(blks), ufnSet, lblRev, nil) }()
		return xaBeWasmUfnReach(xaRevPrepend(refs, alTail(wl)), alPut(seen, nm, true), fnMap, ufnSet, lblRev)
	}
}

// Index AIR functions by name into `(cons name->fn name->t)`.
// local
func xaBeWasmIndexFns(fns any, fnM any, setM any) any {
	if (fns == nil) {
		return alCons(fnM, setM)
	} else {
		f := alHead(fns)
		nm := xaAirFnName(f)
		return xaBeWasmIndexFns(alTail(fns), alPut(fnM, nm, f), alPut(setM, nm, true))
	}
}

// Collect export-c Alien target names into root list `acc`.
// local
func xaBeWasmExpTargets(exps any, acc any) any {
	if (exps == nil) {
		return acc
	} else {
		return xaBeWasmExpTargets(alTail(exps), alCons(xaFfiExpAlienFn(alHead(exps)), acc))
	}
}

// Filter AIR functions to those marked in `seen`, preserving module order.
// local
func xaBeWasmFilterAirFns(fns any, seen any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		f := alHead(fns)
		return xaBeWasmFilterAirFns(
			alTail(fns),
			seen,
			func() any { if (alGet(seen, xaAirFnName(f)) == nil) { return acc }; return alCons(f, acc) }(),
		)
	}
}

// Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
// runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
func xaBeWasmShakeUserLmod(lmod any, cmod any, topFn any, fnLblMap any, libP any, exps any) any {
	ufns := xaAirModFuncs(lmod)
	idx := xaBeWasmIndexFns(ufns, map[any]any{}, map[any]any{})
	fnM := alHead(idx)
	ufnSet := alTail(idx)
	lblRev := xaBeWasmUfnLblRev(fnLblMap, mapKeys(fnLblMap), map[any]any{})
	r0 := xaBeWasmExpTargets(exps, nil)
	r1 := func() any { if ((!(xaCmodXcmtops(cmod) == nil)) && stringp(topFn) && (!(alGet(ufnSet, topFn) == nil))) { return alCons(topFn, r0) }; return r0 }()
	r2 := func() any {
		if alTruthy(libP) {
			return r1
		} else if (!(alGet(ufnSet, "xa-cli-main") == nil)) {
			return alCons("xa-cli-main", r1)
		} else if (!(alGet(ufnSet, "main") == nil)) {
			return alCons("main", r1)
		} else {
			return r1
		}
	}()
	seen := xaBeWasmUfnReach(r2, map[any]any{}, fnM, ufnSet, lblRev)
	kept := xaBeWasmFilterAirFns(ufns, seen, nil)
	return xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), kept, xaAirModAttrs(lmod))
}

// True when string `s` contains substring `needle`.
// local
func xaBeWasmStrHasP(s any, needle any) any {
	return (stringp(s) && (stringFind(s, needle, 0) >= 0))
}

// Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen).
// local
func xaBeWasmCapsAllSubtypes(m any) any {
	__th_1 := m
	__th_2 := xaBeWasmMput("uses-heap", true, __th_1)
	__th_3 := xaBeWasmMput("has-f64", true, __th_2)
	__th_4 := xaBeWasmMput("has-f32v", true, __th_3)
	__th_5 := xaBeWasmMput("has-f64v", true, __th_4)
	__th_6 := xaBeWasmMput("has-i32v", true, __th_5)
	__th_7 := xaBeWasmMput("has-i64v", true, __th_6)
	__th_8 := xaBeWasmMput("has-u8v", true, __th_7)
	__th_9 := xaBeWasmMput("has-f64s", true, __th_8)
	__th_10 := xaBeWasmMput("has-i64s", true, __th_9)
	__th_11 := xaBeWasmMput("has-slice", true, __th_10)
	__th_12 := xaBeWasmMput("has-map", true, __th_11)
	__th_13 := xaBeWasmMput("has-vec", true, __th_12)
	return xaBeWasmMput("has-big", true, __th_13)
}

// Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word.
// local
func xaBeWasmCapsAllocHdr(opH any, m any) any {
	if (!(alEq(xaAirVOpTag(opH), alSym("imm-i")))) {
		return xaBeWasmCapsAllSubtypes(m)
	} else {
		sub := (xaAirVOpArg1(opH) & 248)
		if (sub == 24) {
			return alPut(alPut(m, "uses-heap", true), "uses-syms", true)
		} else if (sub == 56) {
			return alPut(alPut(m, "uses-heap", true), "has-f64v", true)
		} else if (sub == 88) {
			return alPut(alPut(m, "uses-heap", true), "has-f32v", true)
		} else if (sub == 104) {
			return alPut(alPut(m, "uses-heap", true), "has-vec", true)
		} else if (sub == 120) {
			return alPut(alPut(alPut(m, "uses-heap", true), "has-f64s", true), "has-f64", true)
		} else if (sub == 136) {
			return alPut(alPut(m, "uses-heap", true), "has-i64v", true)
		} else if (sub == 152) {
			return alPut(alPut(m, "uses-heap", true), "has-i64s", true)
		} else if (sub == 168) {
			return alPut(alPut(m, "uses-heap", true), "has-map", true)
		} else if (sub == 184) {
			return alPut(alPut(m, "uses-heap", true), "has-i32v", true)
		} else if (sub == 200) {
			return alPut(alPut(m, "uses-heap", true), "has-slice", true)
		} else if (sub == 216) {
			return alPut(alPut(m, "uses-heap", true), "has-f64", true)
		} else if (sub == 248) {
			return alPut(alPut(m, "uses-heap", true), "has-u8v", true)
		} else {
			return alPut(m, "uses-heap", true)
		}
	}
}

// Update capability flags from a runtime callee or builtin-closure target name `nm`.
// local
func xaBeWasmCapsRtName(nm any, m any) any {
	if ((!stringp(nm)) || (!(alTruthy(stringEqAt(nm, 0, "rt_"))))) {
		return m
	} else {
		m0 := func() any {
			if (alTruthy(xaBeWasmRtNogcP(nm)) ||
				alTruthy(stringEqAt(nm, 0, "rt_err_")) ||
				alEqual(nm, "rt_fatal_str") ||
				alEqual(nm, "rt_div_zero") ||
				alEqual(nm, "rt_prim_oob") ||
				alEqual(nm, "rt_sb_stack_err")) {
				return m
			} else {
				return alPut(m, "uses-heap", true)
			}
		}()
		m1 := func() any {
			if (alEqual(nm, "rt_intern_buf") ||
				alEqual(nm, "rt_intern_buf_ptr") ||
				alEqual(nm, "rt_b_string_to_symbol") ||
				alEqual(nm, "rt_b_sym") ||
				alEqual(nm, "rt_str_range_to_sym") ||
				alEqual(nm, "rt_b_slice_to_symbol") ||
				alTruthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
				alEqual(nm, "rt_b_format_program") ||
				alTruthy(xaBeWasmStrHasP(nm, "wire_dec"))) {
				return alPut(m0, "uses-syms", true)
			} else {
				return m0
			}
		}()
		m2 := func() any {
			if (alTruthy(stringEqAt(nm, 0, "rt_arena_")) ||
				alEqual(nm, "rt_b_pmap_vec") ||
				alEqual(nm, "rt_b_pfold") ||
				alEqual(nm, "rt_b_par_run") ||
				alEqual(nm, "rt_b_future") ||
				alEqual(nm, "rt_b_force")) {
				return alPut(m1, "uses-arena", true)
			} else {
				return m1
			}
		}()
		m3 := func() any { if (alTruthy(xaBeWasmStrHasP(nm, "ffi_cleanup")) || alTruthy(xaBeWasmStrHasP(nm, "val_to_cstr"))) { return alPut(m2, "uses-ffi-cleanup", true) }; return m2 }()
		m4 := func() any {
			if (alTruthy(xaBeWasmStrHasP(nm, "f64")) ||
				alTruthy(xaBeWasmStrHasP(nm, "f32")) ||
				alTruthy(xaBeWasmStrHasP(nm, "f16")) ||
				alEqual(nm, "rt_b_sys_wall_seconds") ||
				alTruthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
				alTruthy(xaBeWasmStrHasP(nm, "wire_dec"))) {
				return alPut(m3, "has-f64", true)
			} else {
				return m3
			}
		}()
		m5 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "f32_vec")) { return alPut(m4, "has-f32v", true) }; return m4 }()
		m6 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "f64_vec")) { return alPut(m5, "has-f64v", true) }; return m5 }()
		m7 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "i32_vec")) { return alPut(m6, "has-i32v", true) }; return m6 }()
		m8 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "i64_vec")) { return alPut(m7, "has-i64v", true) }; return m7 }()
		m9 := func() any { if (alTruthy(xaBeWasmStrHasP(nm, "u8_vec")) || alEqual(nm, "rt_b_bytes_from_tvec")) { return alPut(m8, "has-u8v", true) }; return m8 }()
		m10 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "slice")) { return alPut(m9, "has-slice", true) }; return m9 }()
		m11 := func() any {
			if (alTruthy(xaBeWasmStrHasP(nm, "_map")) ||
				alEqual(nm, "rt_b_make_map") ||
				alTruthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
				alTruthy(xaBeWasmStrHasP(nm, "wire_dec"))) {
				return alPut(m10, "has-map", true)
			} else {
				return m10
			}
		}()
		m12 := func() any {
			if (alTruthy(xaBeWasmStrHasP(nm, "_vec")) ||
				alTruthy(xaBeWasmStrHasP(nm, "vecx")) ||
				alTruthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
				alTruthy(xaBeWasmStrHasP(nm, "wire_dec"))) {
				return alPut(m11, "has-vec", true)
			} else {
				return m11
			}
		}()
		m13 := func() any { if alTruthy(xaBeWasmStrHasP(nm, "wire_dec")) { return xaBeWasmCapsAllSubtypes(m12) }; return m12 }()
		if (alTruthy(xaBeWasmStrHasP(nm, "big")) ||
			alEqual(nm, "rt_cstr_to_num") ||
			alEqual(nm, "rt_i64_to_val") ||
			alEqual(nm, "rt_u64_to_val") ||
			alEqual(nm, "rt_w1d_i64_to_val") ||
			alEqual(nm, "rt_w1d_raws_at") ||
			alEqual(nm, "rt_add2") ||
			alEqual(nm, "rt_sub2") ||
			alEqual(nm, "rt_mul2") ||
			alEqual(nm, "rt_div2") ||
			alEqual(nm, "rt_mod2") ||
			alEqual(nm, "rt_b_add") ||
			alEqual(nm, "rt_b_sub") ||
			alEqual(nm, "rt_b_mul") ||
			alEqual(nm, "rt_b_int") ||
			alEqual(nm, "rt_b_string_to_number") ||
			alEqual(nm, "rt_b_f64_to_int") ||
			alEqual(nm, "rt_b_f64_to_bits") ||
			alEqual(nm, "rt_b_sys_time_ns") ||
			alEqual(nm, "rt_b_bytes_u64_at") ||
			alEqual(nm, "rt_b_bytes_i64_at") ||
			alTruthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
			alTruthy(xaBeWasmStrHasP(nm, "wire_dec")) ||
			alEqual(nm, "rt_ffi_i64_to_val") ||
			alEqual(nm, "rt_ffi_u64_to_val") ||
			alEqual(nm, "rt_ffi_read_i64") ||
			alTruthy(xaBeWasmStrHasP(nm, "i64_vec"))) {
			return alPut(m13, "has-big", true)
		} else {
			return m13
		}
	}
}

// Push vector elements `0..i` of `v` onto worklist `wl`.
// local
func xaBeWasmCapsPushVec(v any, i any, wl any) any {
	if (i < 0) {
		return wl
	} else {
		return xaBeWasmCapsPushVec(v, alWrap((i - 1)), alCons(alVecRef(v, i), wl))
	}
}

// Push map keys and values of `mp` onto worklist `wl`.
// local
func xaBeWasmCapsPushMap(ks any, mp any, wl any) any {
	if (ks == nil) {
		return wl
	} else {
		k := alHead(ks)
		return xaBeWasmCapsPushMap(alTail(ks), mp, alCons(k, alCons(alGet(mp, k), wl)))
	}
}

// Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps.
// local
func xaBeWasmCapsScanQval(wl any, m any) any {
	if (wl == nil) {
		return m
	} else {
		x := alHead(wl)
		rem := alTail(wl)
		if (x == nil) {
			return xaBeWasmCapsScanQval(rem, m)
		} else if f64p(x) {
			return xaBeWasmCapsScanQval(rem, alPut(m, "has-f64", true))
		} else if numberp(x) {
			return xaBeWasmCapsScanQval(
				rem,
				func() any { if alTruthy(xaBeA64FixnumFits(x)) { return m }; return alPut(alPut(m, "has-big", true), "uses-heap", true) }(),
			)
		} else if symbolp(x) {
			return xaBeWasmCapsScanQval(
				rem,
				func() any { if alEqual(stringDowncase(alStr(x)), "t") { return m }; return alPut(alPut(m, "uses-syms", true), "uses-heap", true) }(),
			)
		} else if pairp(x) {
			return xaBeWasmCapsScanQval(alCons(alHead(x), alCons(alTail(x), rem)), alPut(m, "uses-heap", true))
		} else if vecp(x) {
			return xaBeWasmCapsScanQval(
				xaBeWasmCapsPushVec(x, alWrap((alLen(x) - 1)), rem),
				alPut(alPut(m, "has-vec", true), "uses-heap", true),
			)
		} else if mapp(x) {
			return xaBeWasmCapsScanQval(
				xaBeWasmCapsPushMap(mapKeys(x), x, rem),
				alPut(alPut(m, "has-map", true), "uses-heap", true),
			)
		} else {
			return xaBeWasmCapsScanQval(rem, m)
		}
	}
}

// Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively).
// local
func xaBeWasmCapsDataLbl(lbl any, dm any, m any) any {
	e := func() any { if (dm == nil) { return nil }; return alGet(dm, lbl) }()
	if (e == nil) {
		return m
	} else {
		kd := nth(0, e)
		pl := nth(1, e)
		if alEqual(kd, "symbol") {
			return alPut(alPut(m, "uses-syms", true), "uses-heap", true)
		} else if alEqual(kd, "bigint") {
			return alPut(alPut(m, "has-big", true), "uses-heap", true)
		} else if alEqual(kd, "f64") {
			return alPut(m, "has-f64", true)
		} else if alEqual(kd, "u8-vec") {
			return alPut(m, "has-u8v", true)
		} else if alEqual(kd, "i32-vec") {
			return alPut(m, "has-i32v", true)
		} else if alEqual(kd, "i64-vec") {
			return alPut(m, "has-i64v", true)
		} else if alEqual(kd, "map") {
			return xaBeWasmCapsScanQval([]any{pl}, alPut(alPut(m, "has-map", true), "uses-heap", true))
		} else if alEqual(kd, "vec") {
			return xaBeWasmCapsScanQval([]any{pl}, alPut(alPut(m, "has-vec", true), "uses-heap", true))
		} else if alEqual(kd, "pair") {
			return xaBeWasmCapsScanQval([]any{pl}, alPut(m, "uses-heap", true))
		} else {
			return m
		}
	}
}

// True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
// local
func xaBeWasmGenericF64HubP(nm any) any {
	return xaBeWasmStrCase(
		nm,
		"rt_add2"(
			"rt_sub2",
			"rt_mul2",
			"rt_div2",
			"rt_mod2",
			"rt_w1n_add_slow",
			"rt_w1n_sub_slow",
			"rt_w1n_mul_slow",
			"rt_b_f64_add",
			"rt_b_f64_sub",
			"rt_b_f64_mul",
			"rt_b_f64_div",
			"rt_w1n_f64_add_slow",
			"rt_w1n_f64_sub_slow",
			"rt_w1n_f64_mul_slow",
			"rt_w1n_f64_div_slow",
			"rt_w1d_raws_at",
			"rt_w1d_fmt_inner",
			"rt_f64_box",
			"rt_w1d_f64_box",
			"rt_ffi_box_f64",
			"rt_b_f64_vec_ref",
			"rt_b_f32_vec_ref",
			"rt_vec_ref_raw",
		)(true),
		else_(nil),
	)
}

// True when instructions `i..n-1` of a runtime block call `rt_f64_box` or `rt_w1d_f64_box`.
// local
func xaBeWasmInstsCallF64boxP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		hit := alAnd(
			(alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")),
			func() any {
				return func() any {
					cn := xaAirVCalleeName(xaAirInstArgs(ins))
					return (alEqual(cn, "rt_f64_box") || alEqual(cn, "rt_w1d_f64_box"))
				}()
			},
		)
		if alTruthy(hit) {
			return true
		} else {
			return xaBeWasmInstsCallF64boxP(insts, alWrap((i + 1)), n)
		}
	}
}

// True when any block of runtime AIR function `fn` calls or tailcalls `rt_f64_box` / `rt_w1d_f64_box`.
// local
func xaBeWasmFnCallsF64boxP(blks any, bi any, nb any) any {
	if (bi >= nb) {
		return nil
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		tm := xaAirBlkTerm(b)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		thit := alAnd(
			(alEqual(top, "tailcall") || alEqual(top, "tailcall.u") || alEqual(top, "tailcall.rt")),
			func() any {
				return func() any {
					cn := xaAirVCalleeName(xaAirTermArgs(tm))
					return (alEqual(cn, "rt_f64_box") || alEqual(cn, "rt_w1d_f64_box"))
				}()
			},
		)
		if (alTruthy(thit) || alTruthy(xaBeWasmInstsCallF64boxP(insts, 0, xaAirVNinsts(insts)))) {
			return true
		} else {
			return xaBeWasmFnCallsF64boxP(blks, alWrap((bi + 1)), nb)
		}
	}
}

// True when any non-hub surviving function in `rt-fns` boxes an `f64`.
// local
func xaBeWasmRtHasF64ProducerP(rtFns any) any {
	if (rtFns == nil) {
		return nil
	} else {
		f := alHead(rtFns)
		nm := xaAirFnName(f)
		blks := xaAirFnBlocks(f)
		if ((!alTruthy(xaBeWasmGenericF64HubP(nm))) &&
			alTruthy(xaBeWasmFnCallsF64boxP(blks, 0, xaAirVNblks(blks)))) {
			return true
		} else {
			return xaBeWasmRtHasF64ProducerP(alTail(rtFns))
		}
	}
}

// True when any routine name in `names` is retained in shaken runtime set `rt-set`.
// local
func xaBeWasmRtAnyP(names any, rtSet any) any {
	if (names == nil) {
		return nil
	} else if (!(alGet(rtSet, alHead(names)) == nil)) {
		return true
	} else {
		return xaBeWasmRtAnyP(alTail(names), rtSet)
	}
}

// Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
// local
func xaBeWasmCapOrRt(m any, k any, prods any, rtSet any) any {
	if ((!(alGet(m, k) == nil)) || alTruthy(xaBeWasmRtAnyP(prods, rtSet))) {
		return alPut(m, k, true)
	} else {
		return m
	}
}

// Refine closed-world capability flags from the shaken runtime call graph (`rt-mod` + `rt-set`), ensuring
// runtime-constructed BigInts (e.g. `bytes-xxh64`, `i32-vec-dot`), typed vectors (e.g. `i32-vec-mask-range`,
// `f64-vec-mask-filter`, `f64-vec-filter-sel`, `i32-vec-hist`, `i64-vec-hash-sum`, `rt_ffi_read_bytes`),
// slices, and floats are never missed.
func xaBeWasmRefineCapsFromRt(caps0 any, rtMod any, rtSet any) any {
	c1 := xaBeWasmCapOrRt(
		caps0,
		"has-big",
		[]any{
			"rt_alloc_big",
			"rt_w1n_alloc_big_raw",
			"rt_i64_to_val",
			"rt_u64_to_val",
			"rt_w1d_i64_to_val",
			"rt_big_norm",
			"rt_cstr_to_num",
		},
		rtSet,
	)
	c2 := xaBeWasmCapOrRt(
		c1,
		"has-u8v",
		[]any{
			"rt_b_u8_vec_make",
			"rt_b_u8_vec_from_list",
			"rt_w1d_u8_vec_make_slow",
			"rt_b_f64_vec_mask_filter",
			"rt_b_i32_vec_mask_range",
			"rt_b_sys_fd_read_bytes",
			"rt_ffi_read_bytes",
		},
		rtSet,
	)
	c3 := xaBeWasmCapOrRt(
		c2,
		"has-i32v",
		[]any{
			"rt_b_i32_vec_make",
			"rt_b_i32_vec_from_list",
			"rt_w1d_i32_vec_make_slow",
			"rt_b_f64_vec_filter_sel",
			"rt_b_i32_vec_filter_range",
			"rt_b_i32_vec_filter_sel",
			"rt_b_i32_vec_pack_cond",
			"rt_b_i32_vec_add",
		},
		rtSet,
	)
	c4 := xaBeWasmCapOrRt(
		c3,
		"has-i64v",
		[]any{
			"rt_b_i64_vec_make",
			"rt_b_i64_vec_from_list",
			"rt_w1d_i64_vec_make_slow",
			"rt_b_i32_vec_hist",
			"rt_b_i64_vec_radix_part8",
			"rt_ffi_read_i64_vec",
		},
		rtSet,
	)
	c5 := xaBeWasmCapOrRt(
		c4,
		"has-f32v",
		[]any{
			"rt_b_f32_vec_make",
			"rt_b_f32_vec_from_list",
			"rt_w1d_f32_vec_make_slow",
			"rt_b_f32_vec_add",
			"rt_b_f32_vec_scale",
		},
		rtSet,
	)
	c6 := xaBeWasmCapOrRt(
		c5,
		"has-f64v",
		[]any{
			"rt_b_f64_vec_make",
			"rt_b_f64_vec_from_list",
			"rt_w1d_f64_vec_make_slow",
			"rt_b_i64_vec_hash_sum",
			"rt_b_i64_vec_radix_part8",
			"rt_ffi_read_f64_vec",
			"rt_b_fd_mmap_read_f64_vec",
		},
		rtSet,
	)
	c7 := xaBeWasmCapOrRt(c6, "has-slice", []any{"rt_b_slice", "rt_w1d_slice_alloc_slow"}, rtSet)
	hasF64 := alOr(
		(!(alGet(c7, "has-f64") == nil)),
		func() any {
			return alOr(
				(!(alGet(c7, "has-f64v") == nil)),
				func() any {
					return alOr(
						(!(alGet(c7, "has-f32v") == nil)),
						func() any {
							return alAnd(
								((!(alGet(rtSet, "rt_f64_box") == nil)) || (!(alGet(rtSet, "rt_w1d_f64_box") == nil))),
								func() any {
									return xaBeWasmRtHasF64ProducerP(xaAirModFuncs(rtMod))
								},
							)
						},
					)
				},
			)
		},
	)
	if alTruthy(hasF64) {
		return alPut(c7, "has-f64", true)
	} else {
		return c7
	}
}

// Update capability flags from one operand list `ops`.
// local
func xaBeWasmCapsOps(ops any, dm any, m any) any {
	if (ops == nil) {
		return m
	} else {
		op := alHead(ops)
		tg := xaAirVOpTag(op)
		a1 := xaAirVOpArg1(op)
		m1 := func() any {
			if alEq(tg, alSym("imm-sym")) {
				if alEqual(stringDowncase(alStr(a1)), "t") {
					return m
				} else {
					return alPut(alPut(m, "uses-syms", true), "uses-heap", true)
				}
			} else if alEq(tg, alSym("imm-f")) {
				return alPut(m, "has-f64", true)
			} else if (alEq(tg, alSym("imm-i")) && numberp(a1) && (!f64p(a1)) && (!alTruthy(xaBeA64FixnumFits(a1)))) {
				return alPut(alPut(m, "has-big", true), "uses-heap", true)
			} else if alEq(tg, alSym("imm-data")) {
				return xaBeWasmCapsDataLbl(a1, dm, m)
			} else {
				return m
			}
		}()
		return xaBeWasmCapsOps(alTail(ops), dm, m1)
	}
}

// Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
// local
func xaBeWasmCapsInsts(insts any, i any, n any, dm any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		m1 := xaBeWasmCapsOps(args, dm, m)
		m2 := func() any {
			if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
				return xaBeWasmCapsRtName(xaAirVCalleeName(args), m1)
			} else if (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill")) {
				return xaBeWasmCapsAllocHdr(nth(1, args), m1)
			} else if alEqual(op, "h.clo.new") {
				m1b := func() any { if (xaListLen(args) > 1) { return alPut(m1, "uses-heap", true) }; return m1 }()
				bi := xaBuiltinInfo(xaAirVCalleeName(args))
				if (bi == nil) {
					return m1b
				} else {
					return xaBeWasmCapsRtName(nth(1, bi), m1b)
				}
			} else if (alEqual(op, "h.arena.enter") || alEqual(op, "h.arena.exit")) {
				return alPut(alPut(m1, "uses-arena", true), "uses-heap", true)
			} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
				return alPut(m1, "uses-heap", true)
			} else {
				return m1
			}
		}()
		return xaBeWasmCapsInsts(insts, alWrap((i + 1)), n, dm, m2)
	}
}

// Scan all blocks and terminators of one user AIR function updating capability flags `m`.
// local
func xaBeWasmCapsBlks(blks any, bi any, nb any, dm any, m any) any {
	if (bi >= nb) {
		return m
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		m1 := xaBeWasmCapsInsts(insts, 0, xaAirVNinsts(insts), dm, m)
		tm := xaAirBlkTerm(b)
		op := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		args := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		m2 := xaBeWasmCapsOps(args, dm, m1)
		m3 := func() any { if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")) { return xaBeWasmCapsRtName(xaAirVCalleeName(args), m2) }; return m2 }()
		return xaBeWasmCapsBlks(blks, alWrap((bi + 1)), nb, dm, m3)
	}
}

// Scan all user functions `fns` for capability flags.
// local
func xaBeWasmCapsFns(fns any, dm any, m any) any {
	if (fns == nil) {
		return m
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaBeWasmCapsFns(alTail(fns), dm, xaBeWasmCapsBlks(blks, 0, xaAirVNblks(blks), dm, m))
	}
}

// Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry).
// local
func xaBeWasmCapsExpParams(ps any, m any) any {
	if (ps == nil) {
		return m
	} else {
		ty := alStr(alTail(alHead(ps)))
		m1 := func() any {
			if (alEqual(ty, "f64") || alEqual(ty, "f32")) {
				return alPut(alPut(m, "has-f64", true), "uses-heap", true)
			} else if (alEqual(ty, "i64") || alEqual(ty, "u64") || alEqual(ty, "int")) {
				return alPut(alPut(m, "has-big", true), "uses-heap", true)
			} else if alEqual(ty, "c-str") {
				return alPut(m, "uses-heap", true)
			} else {
				return m
			}
		}()
		return xaBeWasmCapsExpParams(alTail(ps), m1)
	}
}

// Update capability flags across all export-c descriptors `exps`.
// local
func xaBeWasmCapsExps(exps any, m any) any {
	if (exps == nil) {
		return m
	} else {
		return xaBeWasmCapsExps(alTail(exps), xaBeWasmCapsExpParams(xaFfiExpParams(alHead(exps)), m))
	}
}

// Update capability flags from all referenced builtin-closure target names `flbls`.
// local
func xaBeWasmCapsFlbls(flbls any, m any) any {
	if (flbls == nil) {
		return m
	} else {
		return xaBeWasmCapsFlbls(alTail(flbls), xaBeWasmCapsRtName(alHead(flbls), m))
	}
}

// Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts).
// local
func xaBeWasmCapsExts(exts any, m any) any {
	if (exts == nil) {
		return m
	} else {
		rt := alStr(xaFfiExtRet(alHead(exts)))
		m1 := func() any {
			if (alEqual(rt, "f64") || alEqual(rt, "f32")) {
				return alPut(alPut(m, "has-f64", true), "uses-heap", true)
			} else if (alEqual(rt, "i64") || alEqual(rt, "u64") || alEqual(rt, "int")) {
				return alPut(alPut(m, "has-big", true), "uses-heap", true)
			} else {
				return m
			}
		}()
		return xaBeWasmCapsExts(alTail(exts), m1)
	}
}

// Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module.
func xaBeWasmAnalyzeCaps(lmod any, dm any, exps any, exts any, bcloFlbls any) any {
	m0 := func() any { if pairp(exts) { return xaBeWasmCapsExts(exts, alPut(map[any]any{}, "uses-ffi-cleanup", true)) }; return map[any]any{} }()
	m1 := xaBeWasmCapsExps(exps, m0)
	m2 := xaBeWasmCapsFlbls(bcloFlbls, m1)
	m3 := xaBeWasmCapsFns(xaAirModFuncs(lmod), dm, m2)
	if alTruthy(alGet(m3, "uses-syms")) {
		return alPut(m3, "uses-heap", true)
	} else {
		return m3
	}
}

// Build the Wasm32 runtime shaking root list, gating `rt_cstr_to_num` and `rt_u64_to_val` so `rt-set` cleanly
// detects runtime-internal BigInt producers without false positives.
func xaBeWasmExtraRoots(hasFfi any, bcloFlbls any, caps0 any, cmod any) any {
	r0 := []any{
		"rt_init_main_tc",
		"rt_intern_buf",
		"rt_old_alloc",
		"rt_b_cons",
		"rt_b_map_from_pairs",
		"rt_b_vec",
		"rt_err_arity_clo",
		"rt_err_notfn",
		"rt_err_not_vec",
		"rt_fatal_str",
		"rt_alloc_clo",
		"rt_rem_slot",
		"rt_arena_enter",
		"rt_arena_exit",
		"rt_arena_exit_mv",
		"rt_arena_unwind_to_depth",
		"rt_ffi_cleanup_unwind",
		"rt_div_zero",
		"rt_err_type",
		"rt_b_error",
		"rt_sb_stack_err",
		"rt_gc_run",
		"rt_w1s_io_err",
		"rt_w1s_chk_cap",
	}
	r1 := func() any { if (alTruthy(hasFfi) || alTruthy(alGet(caps0, "has-big"))) { return alCons("rt_u64_to_val", r0) }; return r0 }()
	r2 := func() any {
		if (alTruthy(alGet(caps0, "has-big")) ||
			pairp(xaCmodXcmbigord(cmod)) ||
			pairp(xaCmodXcmquos(cmod))) {
			return alCons("rt_cstr_to_num", r1)
		} else {
			return r1
		}
	}()
	return xaAppendFast(xaObjRtExtraRoots(nil, hasFfi, bcloFlbls), r2)
}

// Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`.
// local
func xaBeWasmRecDataLbls(rev any, m any) any {
	if (rev == nil) {
		return m
	} else {
		x := alHead(rev)
		return xaBeWasmRecDataLbls(
			alTail(rev),
			func() any { if (pairp(x) && (alEq(alHead(x), alSym("a32")) || alEq(alHead(x), alSym("a64")))) { return alPut(m, nth(1, x), true) }; return m }(),
		)
	}
}

// Collect referenced data labels across a list of compiled function records.
// local
func xaBeWasmRecsDataLbls(recs any, m any) any {
	if (recs == nil) {
		return m
	} else {
		return xaBeWasmRecsDataLbls(alTail(recs), xaBeWasmRecDataLbls(nth(4, alHead(recs)), m))
	}
}

// Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`.
// local
func xaBeWasmFilterIdEnts(ents any, pfx any, mod any, ref any, acc any) any {
	if (ents == nil) {
		return reverse(acc)
	} else {
		ent := alHead(ents)
		lbl := xaObjSym(pfx, alHead(ent), mod)
		return xaBeWasmFilterIdEnts(
			alTail(ents),
			pfx,
			mod,
			ref,
			func() any { if (alGet(ref, lbl) == nil) { return acc }; return alCons(ent, acc) }(),
		)
	}
}

// Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`.
// local
func xaBeWasmQuoteRefs(qv any, mod any, ref any) any {
	if (qv == nil) {
		return ref
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		if alEqual(low, "t") {
			return ref
		} else {
			hit := xaSbGet(low, xaCmodXcmsyms(mod))
			if (hit == nil) {
				return ref
			} else {
				return alPut(ref, xaObjSym("xsym_", alTail(hit), mod), true)
			}
		}
	} else if (numberp(qv) && (!f64p(qv)) && (!alTruthy(xaBeA64FixnumFits(qv)))) {
		hit := xaSbGet(alStr(qv), xaCmodXcmbigs(mod))
		if (hit == nil) {
			return ref
		} else {
			return alPut(ref, xaObjSym("xbig_", alTail(hit), mod), true)
		}
	} else if pairp(qv) {
		return xaBeWasmQuoteRefsList(qv, mod, ref)
	} else {
		return ref
	}
}

// Collect symbol and BigInt labels across a quoted list spine (including dotted tails).
// local
func xaBeWasmQuoteRefsList(xs any, mod any, ref any) any {
	if (xs == nil) {
		return ref
	} else if pairp(xs) {
		return xaBeWasmQuoteRefsList(alTail(xs), mod, xaBeWasmQuoteRefs(alHead(xs), mod, ref))
	} else {
		return xaBeWasmQuoteRefs(xs, mod, ref)
	}
}

// Collect symbol and BigInt labels across all live quotes `quos`.
// local
func xaBeWasmQuotesRefs(quos any, mod any, ref any) any {
	if (quos == nil) {
		return ref
	} else {
		return xaBeWasmQuotesRefs(alTail(quos), mod, xaBeWasmQuoteRefs(alTail(alHead(quos)), mod, ref))
	}
}

// Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
// Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
func xaBeWasmGenInitProgramDiet(topFn any, recs any, mc0 any) any {
	ref0 := xaBeWasmRecsDataLbls(recs, map[any]any{})
	cm0 := alGet(mc0, "cmod")
	lquos := xaBeWasmFilterIdEnts(reverse(xaCmodXcmquos(cm0)), "xq_", cm0, ref0, nil)
	mc := xaBeWasmQInternAll(lquos, mc0)
	cm := alGet(mc, "cmod")
	ref1 := xaBeWasmQuotesRefs(lquos, cm, ref0)
	lsyms := xaBeWasmFilterIdEnts(reverse(xaCmodXcmsymord(cm)), "xsym_", cm, ref1, nil)
	lbigs := xaBeWasmFilterIdEnts(reverse(xaCmodXcmbigord(cm)), "xbig_", cm, ref1, nil)
	hasTop := ((!(xaCmodXcmtops(cm) == nil)) && (!(xaBeWasmFnInfo(topFn, mc) == nil)))
	nsyms := xaListLen(lsyms)
	nbigs := xaListLen(lbigs)
	emptyP := ((nsyms == 0) && (nbigs == 0) && (lquos == nil) && (!alTruthy(hasTop)))
	if alTruthy(emptyP) {
		return alCons([]any{"xa_init_program", nil, nil, nil, nil}, func() any {
			__th_1 := mc
			__th_2 := xaBeWasmMput("live-syms", nil, __th_1)
			__th_3 := xaBeWasmMput("live-bigs", nil, __th_2)
			__th_4 := xaBeWasmMput("live-quos", nil, __th_3)
			return xaBeWasmMput("has-init", nil, __th_4)
		}())
	} else {
		needQ := pairp(lquos)
		fx := func() any { if alTruthy(needQ) { return xaBeWasmGenFx(0, 256) }; return nil }()
		a0 := func() any { if alTruthy(needQ) { return xaBeWasmPro(fx, mc, nil) }; return nil }()
		a1 := func() any {
			if (nsyms == 0) {
				return a0
			} else {
				__th_1 := a0
				__th_2 := xaBeWasmAddr64("xa_wasm_sym_slots_start", 0, __th_1)
				__th_3 := xaObjWasmI64Const(nsyms, __th_2)
				__th_4 := xaBeWasmAddr64("xa_wasm_sym_blob", 0, __th_3)
				return xaObjWasmCall(xaBeWasmFidx("rt_init_syms_wasm", mc), __th_4)
			}
		}()
		a2 := func() any {
			if (nbigs == 0) {
				return a1
			} else {
				__th_1 := a1
				__th_2 := xaBeWasmAddr64("xa_wasm_big_slots_start", 0, __th_1)
				__th_3 := xaObjWasmI64Const(nbigs, __th_2)
				__th_4 := xaBeWasmAddr64("xa_wasm_big_blob", 0, __th_3)
				return xaObjWasmCall(xaBeWasmFidx("rt_init_bigs_wasm", mc), __th_4)
			}
		}()
		r3 := func() any { if alTruthy(needQ) { return xaBeWasmInitQuotes(lquos, fx, mc, a2) }; return alCons(a2, mc) }()
		mc3 := alTail(r3)
		a4 := func() any {
			if alTruthy(hasTop) {
				a := xaObjWasmCall(xaBeWasmFidx(topFn, mc3), alHead(r3))
				info := xaBeWasmFnInfo(topFn, mc3)
				if (xaBeWasmInfoRvt(info) == nil) {
					return a
				} else {
					return xaObjWasmDrop(xaBeWasmCallLegacy(info, a))
				}
			} else {
				return alHead(r3)
			}
		}()
		a5 := func() any { if alTruthy(needQ) { return xaBeWasmEpi(fx, mc3, a4) }; return a4 }()
		return alCons([]any{
			"xa_init_program",
			nil,
			nil,
			func() any { if alTruthy(needQ) { return xaBeWasmGenLocals() }; return nil }(),
			a5,
		}, func() any {
			__th_1 := mc3
			__th_2 := xaBeWasmMput("live-syms", lsyms, __th_1)
			__th_3 := xaBeWasmMput("live-bigs", lbigs, __th_2)
			__th_4 := xaBeWasmMput("live-quos", lquos, __th_3)
			return xaBeWasmMput("has-init", true, __th_4)
		}())
	}
}

// Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
// Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
// so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
// local
func xaBeWasmDietGcHooks(usesSyms any, rtSet any) any {
	h0 := []any{
		func() any {
			if alTruthy(usesSyms) {
				return []any{
					alSym("routine"),
					"rt_w1s_gc_sweep_syms_2gen",
					[]any{
						[]any{alSym("tc"), alSym("i64")},
						[]any{alSym("ns"), alSym("i64")},
						[]any{alSym("ne"), alSym("i64")},
						[]any{alSym("os"), alSym("i64")},
						[]any{alSym("oe"), alSym("i64")},
						[]any{alSym("is_maj"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dirty"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-dirty")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("is_maj"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("dirty"), 1}, 0},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("dirty"), 3}, 0},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bkts"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("bkts"), 0}, []any{alSym("ret")}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nsz"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("ns"), 0},
												[]any{alSym("u>"), alSym("ne"), alSym("ns")},
											},
											[]any{alSym("-"), alSym("ne"), alSym("ns")},
											0,
										},
									},
									[]any{
										alSym("osz"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("is_maj"), 0},
												[]any{alSym("!="), alSym("os"), 0},
												[]any{alSym("u>"), alSym("oe"), alSym("os")},
											},
											[]any{alSym("-"), alSym("oe"), alSym("os")},
											0,
										},
									},
									[]any{alSym("bp"), alSym("i64"), alSym("bkts")},
									[]any{alSym("bend"), alSym("i64"), []any{alSym("+"), alSym("bkts"), 131072}},
									[]any{alSym("any_surv"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("bp"), alSym("bend")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("cur"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("cur"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pa"), alSym("i64"), alSym("bp")}},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("cur"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nxt"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("ns")}, alSym("nsz")},
																[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("os")}, alSym("osz")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("hdr"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("mv"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("mv")},
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mv")}, 24, alSym("nxt")},
																		[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("mv"), 24}},
																		[]any{alSym("set!"), alSym("any_surv"), 1},
																	},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("nxt")},
																},
															},
															[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("cur"), 24}},
														},
														[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("bp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("is_maj"), 0},
									[]any{
										alSym("tc-store"),
										alSym("weak-sym-dirty"),
										[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 2, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("old-start")}, 0},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 1, 0},
										},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("any_surv"), 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("dirty"), 2}, 0},
												},
												2,
												0,
											},
										},
									},
								},
							},
						},
					},
				}
			} else {
				return []any{
					alSym("routine"),
					"rt_w1s_gc_sweep_syms_2gen",
					[]any{
						[]any{alSym("tc"), alSym("i64")},
						[]any{alSym("ns"), alSym("i64")},
						[]any{alSym("ne"), alSym("i64")},
						[]any{alSym("os"), alSym("i64")},
						[]any{alSym("oe"), alSym("i64")},
						[]any{alSym("is_maj"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("ret")},
				}
			}
		}(),
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_sweep",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sbin_sweep",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_ok",
			[]any{[]any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_leave",
			[]any{[]any{alSym("os"), alSym("i64")}, []any{alSym("oe"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_cap",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint",
			[]any{
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("skip"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint_heap",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_env_old_va_cap",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -1},
		},
	}
	if (!(alGet(rtSet, "rt_w1s_gc_scan_major_loop") == nil)) {
		return alCons([]any{
			alSym("routine"),
			"rt_w1s_gc_scan_major_loop_sbin",
			[]any{
				[]any{alSym("scan_s"), alSym("i64")},
				[]any{alSym("to_p_in"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1s_gc_scan_major_loop",
				alSym("scan_s"),
				alSym("to_p_in"),
				alSym("ns"),
				alSym("nsz"),
				alSym("os"),
				alSym("osz"),
			},
		}, h0)
	} else {
		return h0
	}
}

// Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
// local
func xaBeWasmDietSymCore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_sym_hash",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
								},
							},
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
									[]any{alSym("+"), alSym("c0"), 32},
									alSym("c0"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h"),
							[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("c")}, 1099511628211},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), []any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 33}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_intern_hit",
			[]any{
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("h"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("bkts"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
							0,
						},
					},
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("bkts"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3}},
							},
							0,
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
							alSym("h"),
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nm"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
										2,
									},
								},
								[]any{
									alSym("nlen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nm")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nlen"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), 0}, []any{alSym("eqp"), alSym("i64"), 1}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("n")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("c0"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("k")},
													},
												},
												[]any{
													alSym("c"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
														[]any{alSym("+"), alSym("c0"), 32},
														alSym("c0"),
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													alSym("c"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nm"), 16}},
															alSym("k"),
														},
													},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("eqp"), 0}, []any{alSym("break")}},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("eqp"), 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 3}}},
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_str_wasm",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("tailcall"), "rt_str_alloc", alSym("n")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), alSym("n"), 16}, 7}, -8},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_old_alloc", alSym("sz")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("sz"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_link_wasm",
			[]any{[]any{alSym("nm"), alSym("val")}, []any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("in_ar"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0}, 1, 0},
					},
					[]any{
						alSym("p"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("in_ar"), 0},
							[]any{alSym("call"), "rt_old_alloc", 32},
							[]any{alSym("call"), "rt_alloc", 32},
						},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{
						alSym("slot_a"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
								0,
							},
							[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
						},
					},
					[]any{
						alSym("head"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8216},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("nm")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("h")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("head")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0, alSym("p")},
				[]any{
					alSym("tc-store"),
					alSym("weak-sym-dirty"),
					[]any{
						alSym("or"),
						[]any{alSym("tc-load"), alSym("weak-sym-dirty")},
						[]any{alSym("if"), []any{alSym("!="), alSym("in_ar"), 0}, 2, 1},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf_ptr",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("call"), "rt_wasm_sym_hash", alSym("buf"), alSym("n")},
					},
					[]any{
						alSym("hit"),
						alSym("val"),
						[]any{alSym("call"), "rt_wasm_intern_hit", alSym("buf"), alSym("n"), alSym("h")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("hit")}, 7},
					[]any{alSym("ret"), alSym("hit")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{
						alSym("tailcall"),
						"rt_intern_link_wasm",
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
							0,
						},
						alSym("h"),
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("n"), 512},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
										},
									},
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
											[]any{alSym("+"), alSym("c0"), 32},
											alSym("c0"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("tmp"),
									alSym("i"),
									[]any{alSym("trunc"), alSym("i8"), alSym("c")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("n")}}},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								},
								alSym("tmp"),
								alSym("n"),
							},
							[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("n")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
									},
								},
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
										[]any{alSym("+"), alSym("c0"), 32},
										alSym("c0"),
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								},
								alSym("i"),
								[]any{alSym("trunc"), alSym("i8"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("buf"), alSym("n")},
		},
	}
}

// Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
// local
func xaBeWasmDietSymRoutines(hasCstrNum any) any {
	tail := []any{
		[]any{
			alSym("routine"),
			"rt_b_string_to_symbol",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 512},
						[]any{
							alSym("tailcall"),
							"rt_intern_buf_ptr",
							[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
							alSym("slen"),
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_wasm_sym_hash",
									[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
									alSym("slen"),
								},
							},
							[]any{
								alSym("hit"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_wasm_intern_hit",
									[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
									alSym("slen"),
									alSym("h"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("hit")}, 7},
							[]any{alSym("ret"), alSym("hit")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("slen")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
									},
									[]any{
										alSym("dst"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("slen")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("c0"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("src")}, alSym("i")},
												},
											},
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
													[]any{alSym("+"), alSym("c0"), 32},
													alSym("c0"),
												},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("dst")},
											alSym("i"),
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_to_sym",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("bstr"), alSym("val"), alSym("s")},
						[]any{alSym("off"), alSym("i64"), 0},
						[]any{alSym("slen"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}}},
								[]any{alSym("set!"), alSym("bstr"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("set!"), alSym("off"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("set!"), alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("rlen"), 512},
							[]any{
								alSym("tailcall"),
								"rt_intern_buf_ptr",
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
										[]any{alSym("+"), 16, alSym("off")},
									},
									alSym("si"),
								},
								alSym("rlen"),
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tmp"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("rlen")}}},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tmp")}, 2}, 16},
								},
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
											[]any{alSym("+"), 16, alSym("off")},
										},
										alSym("si"),
									},
								},
								alSym("rlen"),
							},
							[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("tmp")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_init_syms_wasm",
			[]any{
				[]any{alSym("slots"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("blob"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("p"), alSym("i64"), alSym("blob")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("cnt")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
							[]any{
								alSym("sv"),
								alSym("val"),
								[]any{alSym("call"), "rt_intern_buf_ptr", []any{alSym("+"), alSym("p"), 4}, alSym("n")},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
							0,
							alSym("sv"),
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{alSym("+"), []any{alSym("+"), alSym("p"), 4}, alSym("n")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
	}
	return xaAppendFast(
		xaBeWasmDietSymCore(),
		func() any {
			if alTruthy(hasCstrNum) {
				return alCons([]any{
					alSym("routine"),
					"rt_init_bigs_wasm",
					[]any{
						[]any{alSym("slots"), alSym("i64")},
						[]any{alSym("cnt"), alSym("i64")},
						[]any{alSym("blob"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("p"), alSym("i64"), alSym("blob")}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("cnt")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
										},
									},
									[]any{
										alSym("bv"),
										alSym("val"),
										[]any{alSym("call"), "rt_cstr_to_num", []any{alSym("+"), alSym("p"), 4}, alSym("n")},
									},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
									0,
									alSym("bv"),
								},
								[]any{
									alSym("set!"),
									alSym("p"),
									[]any{alSym("+"), []any{alSym("+"), alSym("p"), 4}, alSym("n")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				}, tail)
			} else {
				return tail
			}
		}(),
	)
}

// Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
// and skips unused nursery mmap when `uses-heap` is nil.
// local
func xaBeWasmDietInitTcRoutine(usesSyms any, usesHeap any) any {
	return []any{
		alSym("routine"),
		"rt_init_main_tc",
		[]any{
			[]any{alSym("argc"), alSym("i64")},
			[]any{alSym("argv"), alSym("i64")},
			[]any{alSym("nursery_bytes"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		func() any {
			if alTruthy(usesHeap) {
				return []any{
					alSym("let"),
					[]any{
						[]any{
							alSym("nur"),
							alSym("i64"),
							[]any{alSym("call"), "rt_pal_mmap_anon_raw", alSym("nursery_bytes")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("nur"), 0}, []any{alSym("u>"), alSym("nur"), -4096}},
						[]any{alSym("call-void"), "rt_pal_exit", 1},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_semi_size"}},
						0,
						alSym("nursery_bytes"),
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("nur"), alSym("nursery_bytes")}}},
						[]any{alSym("tc-store"), alSym("nursery-start"), alSym("nur")},
						[]any{alSym("tc-store"), alSym("nursery-end"), alSym("end")},
						[]any{alSym("tc-store"), alSym("nursery-size"), alSym("nursery_bytes")},
						[]any{alSym("tc-store"), alSym("semi-size"), alSym("nursery_bytes")},
						[]any{alSym("tc-store"), alSym("ffi-saved-hp"), alSym("nur")},
						[]any{alSym("tc-store"), alSym("ffi-saved-hl"), alSym("end")},
						[]any{alSym("hp-set"), alSym("nur")},
						[]any{alSym("hl-set"), alSym("end")},
					},
				}
			} else {
				return []any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_semi_size"}},
					0,
					alSym("nursery_bytes"),
				}
			}
		}(),
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
			0,
			-7046029254386353131,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
			0,
			[]any{alSym("+"), []any{alSym("sym-addr"), "rt_str_empty"}, 2},
		},
		func() any {
			if alTruthy(usesSyms) {
				return []any{
					alSym("progn"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 135168}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("u>"), alSym("tab"), -4096}},
							[]any{alSym("call-void"), "rt_pal_exit", 1},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
							0,
							alSym("tab"),
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tv"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_intern_buf_ptr",
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_str_t"}, 16},
									1,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_t"}},
							0,
							alSym("tv"),
						},
					},
				}
			} else {
				return []any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_static_sym_t"}},
						8,
						[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_str_t"}, 2},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_t"}},
						0,
						[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_sym_t"}, 3},
					},
				}
			}
		}(),
		[]any{alSym("tc-store"), alSym("ffi-saved-hp"), []any{alSym("hp-get")}},
		[]any{alSym("tc-store"), alSym("ffi-saved-hl"), []any{alSym("hl-get")}},
		[]any{alSym("tc-store"), alSym("ffi-tramp-prev"), 1},
	}
}

// Compact `rt_b_number_to_string` keeping fast portable `rt_w1n_fmt_u64` while dropping the 2.4 KiB `rt_d_w1n_i100_strs`
// table and pruning `rt_w1n_fmt_big` when `has-big` is provably false.
// local
func xaBeWasmDietFmtNumRoutines(hasBig any) any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_number_to_string",
			[]any{[]any{alSym("n"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("n")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mask"), alSym("i64"), []any{alSym("sar"), alSym("w"), 63}},
							[]any{alSym("x"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1n_fmt_u64",
							[]any{alSym("-"), []any{alSym("xor"), alSym("x"), alSym("mask")}, alSym("mask")},
							[]any{alSym("and"), alSym("mask"), 1},
						},
					},
				},
				func() any {
					if alTruthy(hasBig) {
						return []any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 6},
							[]any{alSym("tailcall"), "rt_w1n_fmt_big", alSym("n")},
						}
					} else {
						return []any{alSym("set!"), alSym("w"), alSym("w")}
					}
				}(),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}
}

// Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
// local
func xaBeWasmDietStrbufI64Routines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_i64",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("value"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("value")}},
					[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0}},
					[]any{
						alSym("u"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("x"), 0},
							[]any{alSym("-"), 0, alSym("x")},
							alSym("x"),
						},
					},
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("idx"), alSym("i64"), 24},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("u"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("idx"), 23},
						[]any{alSym("store"), alSym("i8"), alSym("buf"), 23, []any{alSym("trunc"), alSym("i8"), 48}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("u"), 0},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
						},
						[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), 45},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("-"), 24, alSym("idx")}}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
						[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("cnt"), alSym("unique")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("p"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
								[]any{alSym("ptr+"), alSym("buf"), alSym("idx")},
								alSym("cnt"),
							},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), alSym("cnt")}},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_i64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
		},
	}
}

// Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
// local
func xaBeWasmDietCrc32cRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_crc32c_sw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_crc32c_tab"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_crc32c_init"}},
							0,
						},
						0,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 256},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("c"), alSym("i64"), alSym("i")}, []any{alSym("k"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), 8},
									[]any{
										alSym("set!"),
										alSym("c"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("c"), 1}, 0},
											[]any{alSym("xor"), []any{alSym("shr"), alSym("c"), 1}, 2197175160},
											[]any{alSym("shr"), alSym("c"), 1},
										},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("tab")},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 256},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("tab")},
												[]any{alSym("shl"), alSym("i"), 2},
											},
										},
									},
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c0"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c0"), 255}, 2},
												},
											},
										},
									},
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c1"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c1"), 255}, 2},
												},
											},
										},
									},
									[]any{
										alSym("c3"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c2"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c2"), 255}, 2},
												},
											},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c1")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c2")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c3")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_crc32c_init"}},
							0,
							1,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("crc"),
							alSym("i64"),
							[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
						},
						[]any{alSym("pos"), alSym("i64"), 0},
						[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("len"), 3}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("lim4")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										alSym("crc"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("base")}, alSym("pos")},
										},
									},
								},
								[]any{
									alSym("t3"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
											[]any{alSym("shl"), []any{alSym("and"), alSym("w"), 255}, 2},
										},
									},
								},
								[]any{
									alSym("t2"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 255}, 2},
										},
									},
								},
								[]any{
									alSym("t1"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 16}, 255}, 2},
										},
									},
								},
								[]any{
									alSym("t0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 24}, 255}, 2},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("xor"), alSym("t3"), alSym("t2")},
									[]any{alSym("xor"), alSym("t1"), alSym("t0")},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("len")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base")}, alSym("pos")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
					},
				},
			},
		},
	}
}

// Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks.
// local
func xaBeWasmDietErrorRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_error",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_restore_heap_regs"},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("argc"), 0},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_msg_error"}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("a"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
							[]any{
								alSym("s"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a")}, 7}, 2},
									alSym("a"),
									[]any{alSym("call"), "rt_b_format_sexp", alSym("a")},
								},
							},
						},
						[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("sys-void"), alSym("exit_group"), 1},
				[]any{alSym("ret")},
			},
		},
	}
}

// Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
// local
func xaBeWasmDietHasNanRoutines(hasFlt any) any {
	if (!alTruthy(hasFlt)) {
		return []any{
			[]any{
				alSym("routine"),
				"rt_w1d_has_nan",
				[]any{[]any{alSym("root_w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_eq_self_fast",
				[]any{[]any{alSym("w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("ret"), 1},
			},
		}
	} else {
		return []any{
			[]any{
				alSym("routine"),
				"rt_wasm_nan_vis",
				[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("st"), alSym("ptr")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
						[]any{alSym("vc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
						[]any{alSym("vl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("+"), alSym("vl"), alSym("vl")}, alSym("vc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nc"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("vc"), 64},
										512,
										[]any{alSym("shl"), alSym("vc"), 1},
									},
								},
								[]any{
									alSym("nv"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("nc"), 3}, 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("nv"), 0}, []any{alSym("u>"), alSym("nv"), -4096}},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("j"), alSym("i64"), 0},
									[]any{alSym("nm"), alSym("i64"), []any{alSym("-"), alSym("nc"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("vc")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("k"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("j"), 8, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("k"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sl"),
														alSym("i64"),
														[]any{
															alSym("and"),
															[]any{alSym("*"), []any{alSym("shr"), alSym("k"), 3}, -7046029254386353131},
															alSym("nm"),
														},
													},
												},
												[]any{
													alSym("while"),
													[]any{
														alSym("!="),
														[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nv")}, alSym("sl"), 8, 0},
														0,
													},
													[]any{
														alSym("set!"),
														alSym("sl"),
														[]any{alSym("and"), []any{alSym("+"), alSym("sl"), 1}, alSym("nm")},
													},
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("nv")},
													alSym("sl"),
													8,
													0,
													alSym("k"),
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("vc"), 64},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("vp"), []any{alSym("shl"), alSym("vc"), 3}},
							},
							[]any{alSym("set!"), alSym("vp"), alSym("nv")},
							[]any{alSym("set!"), alSym("vc"), alSym("nc")},
							[]any{alSym("store"), alSym("i64"), alSym("st"), 0, alSym("vp")},
							[]any{alSym("store"), alSym("i64"), alSym("st"), 8, alSym("vc")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("msk"), alSym("i64"), []any{alSym("-"), alSym("vc"), 1}},
							[]any{
								alSym("sl"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("*"), []any{alSym("shr"), alSym("w"), 3}, -7046029254386353131},
									alSym("msk"),
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("e"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("sl"), 8, 0},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("e"), alSym("w")}, []any{alSym("ret"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("e"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("vp")},
											alSym("sl"),
											8,
											0,
											alSym("w"),
										},
										[]any{alSym("store"), alSym("i64"), alSym("st"), 16, []any{alSym("+"), alSym("vl"), 1}},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("sl"),
									[]any{alSym("and"), []any{alSym("+"), alSym("sl"), 1}, alSym("msk")},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_wasm_nan_push",
				[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("st"), alSym("ptr")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 1}, []any{alSym("!="), alSym("tg"), 5}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
							[]any{alSym("sc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
							[]any{alSym("sl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("sl"), alSym("sc")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nc"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sc"), 64},
											512,
											[]any{alSym("shl"), alSym("sc"), 1},
										},
									},
									[]any{
										alSym("ns"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("nc"), 3}, 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("ns")},
									[]any{alSym("i64->ptr"), alSym("sp")},
									[]any{alSym("shl"), alSym("sl"), 3},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("sc"), 64},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("sp"), []any{alSym("shl"), alSym("sc"), 3}},
								},
								[]any{alSym("set!"), alSym("sp"), alSym("ns")},
								[]any{alSym("set!"), alSym("sc"), alSym("nc")},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 24, alSym("sp")},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 32, alSym("sc")},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("sp")},
							alSym("sl"),
							8,
							0,
							alSym("w"),
						},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 40, []any{alSym("+"), alSym("sl"), 1}},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_has_nan",
				[]any{[]any{alSym("root_w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg0"), alSym("i64"), []any{alSym("and"), alSym("root_w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg0"), 1}, []any{alSym("!="), alSym("tg0"), 5}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("vbuf"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{alSym("res"), alSym("i64"), 0},
						},
						[]any{alSym("memset"), alSym("vbuf"), []any{alSym("trunc"), alSym("i8"), 0}, 512},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 0, []any{alSym("ptr->i64"), alSym("vbuf")}},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 8, 64},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 16, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 24, []any{alSym("ptr->i64"), alSym("sbuf")}},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 32, 64},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 40, 1},
						[]any{alSym("store"), alSym("i64"), alSym("sbuf"), 0, alSym("root_w")},
						[]any{
							alSym("while"),
							[]any{alSym(">"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sl"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}, 1},
									},
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
											alSym("sl"),
											8,
											0,
										},
									},
									[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("cur"), 7}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 40, alSym("sl")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tg"), 1},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("vr"),
												alSym("i64"),
												[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("vr"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("vr"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}}}},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{
															alSym("!="),
															[]any{
																alSym("call"),
																"rt_wasm_nan_push",
																[]any{alSym("load"), alSym("i64"), alSym("pp"), 16},
																alSym("st"),
															},
															0,
														},
														[]any{
															alSym("!="),
															[]any{
																alSym("call"),
																"rt_wasm_nan_push",
																[]any{alSym("load"), alSym("i64"), alSym("pp"), 8},
																alSym("st"),
															},
															0,
														},
													},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tg"), 5},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 5}}},
												[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 216},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
													[]any{
														alSym("if"),
														[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 56},
														[]any{alSym("=="), alSym("sub"), 88},
														[]any{alSym("=="), alSym("sub"), 120},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("vr"),
																alSym("i64"),
																[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("vr"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("vr"), 0},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("n"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("sub"), 120},
																			[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
																			[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																		},
																	},
																	[]any{alSym("k"), alSym("i64"), 0},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("=="), alSym("sub"), 120},
																		[]any{
																			alSym("!="),
																			[]any{
																				alSym("call"),
																				"rt_wasm_nan_push",
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																				alSym("st"),
																			},
																			0,
																		},
																	},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
																[]any{
																	alSym("while"),
																	[]any{alSym("<"), alSym("k"), alSym("n")},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("fv"),
																				alSym("f64"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("sub"), 88},
																					[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("op"), alSym("k"), 4, 16}},
																					[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
																				},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
																			[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
																		},
																	},
																	[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
																},
																[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 168},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("rh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym(">"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}, 0},
																	[]any{alSym("!="), alSym("rh"), 7},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), []any{alSym("call"), "rt_wasm_nan_push", alSym("rh"), alSym("st")}, 0},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("=="), alSym("sub"), 232}},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("vr"),
																		alSym("i64"),
																		[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<"), alSym("vr"), 0},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("vr"), 0},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("n"),
																				alSym("i64"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("sub"), 104},
																					[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																					[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
																				},
																			},
																			[]any{alSym("k"), alSym("i64"), 0},
																		},
																		[]any{
																			alSym("while"),
																			[]any{alSym("<"), alSym("k"), alSym("n")},
																			[]any{
																				alSym("if"),
																				[]any{
																					alSym("!="),
																					[]any{
																						alSym("call"),
																						"rt_wasm_nan_push",
																						[]any{alSym("loadx"), alSym("i64"), alSym("op"), alSym("k"), 8, 16},
																						alSym("st"),
																					},
																					0,
																				},
																				[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																			},
																			[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
																		},
																		[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
																	},
																},
															},
														},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("st"), 8}, 64},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
								[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("st"), 32}, 64},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("load"), alSym("i64"), alSym("st"), 24},
								[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("res"), 4},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_eq_self_fast",
				[]any{[]any{alSym("w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 1}, []any{alSym("!="), alSym("tg"), 5}},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w1d_has_nan", alSym("w")}, 0},
							1,
							0,
						},
					},
				},
			},
		}
	}
}

// Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
// local
func xaBeWasmDietPutRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-u8v")) && (!(alGet(rtSet, "rt_b_u8_vec_set") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 248},
					[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("col"), alSym("k"), alSym("v")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-i32v")) && (!(alGet(rtSet, "rt_b_i32_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a0)
		} else {
			return a0
		}
	}()
	a2 := func() any {
		if (alTruthy(alGet(caps, "has-f32v")) && (!(alGet(rtSet, "rt_b_f32_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a1)
		} else {
			return a1
		}
	}()
	a3 := func() any {
		if (alTruthy(alGet(caps, "has-f64v")) && (!(alGet(rtSet, "rt_b_f64_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a2)
		} else {
			return a2
		}
	}()
	a4 := func() any {
		if (alTruthy(alGet(caps, "has-i64v")) && (!(alGet(rtSet, "rt_b_i64_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a3)
		} else {
			return a3
		}
	}()
	a5 := func() any {
		if ((alTruthy(alGet(caps, "has-vec")) ||
				alTruthy(alGet(caps, "has-f64s")) ||
				alTruthy(alGet(caps, "has-i64s"))) &&
			(!(alGet(rtSet, "rt_b_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{alSym("=="), alSym("sub"), 120},
					[]any{alSym("=="), alSym("sub"), 152},
				},
				[]any{alSym("tailcall"), "rt_b_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a4)
		} else {
			return a4
		}
	}()
	a6 := func() any {
		if (alTruthy(alGet(caps, "has-map")) && (!(alGet(rtSet, "rt_w1d_map_put_unchecked") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 168},
				[]any{alSym("tailcall"), "rt_w1d_map_put_unchecked", alSym("col"), alSym("k"), alSym("v")},
			}, a5)
		} else {
			return a5
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_put",
		[]any{
			[]any{alSym("col"), alSym("val")},
			[]any{alSym("k"), alSym("val")},
			[]any{alSym("v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			func() any {
				if (a6 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						}, a6)),
					}
				}
			}(),
			[]any{
				alSym("tailcall"),
				"rt_w1d_err_expects_val",
				[]any{alSym("data"), "rt_d_ef_put"},
				alSym("w"),
			},
		},
	}
}

// Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
// local
func xaBeWasmDietAtRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-u8v")) && (!(alGet(rtSet, "rt_b_u8_vec_ref") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 248},
					[]any{alSym("tailcall"), "rt_b_u8_vec_ref", alSym("col"), alSym("idx")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-i32v")) && (!(alGet(rtSet, "rt_b_i32_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{alSym("tailcall"), "rt_b_i32_vec_ref", alSym("col"), alSym("idx")},
			}, a0)
		} else {
			return a0
		}
	}()
	a2 := func() any {
		if (alTruthy(alGet(caps, "has-f32v")) && (!(alGet(rtSet, "rt_b_f32_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{alSym("tailcall"), "rt_b_f32_vec_ref", alSym("col"), alSym("idx")},
			}, a1)
		} else {
			return a1
		}
	}()
	a3 := func() any {
		if (alTruthy(alGet(caps, "has-f64v")) && (!(alGet(rtSet, "rt_b_f64_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{alSym("tailcall"), "rt_b_f64_vec_ref", alSym("col"), alSym("idx")},
			}, a2)
		} else {
			return a2
		}
	}()
	a4 := func() any {
		if (alTruthy(alGet(caps, "has-i64v")) && (!(alGet(rtSet, "rt_b_i64_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{alSym("tailcall"), "rt_b_i64_vec_ref", alSym("col"), alSym("idx")},
			}, a3)
		} else {
			return a3
		}
	}()
	a5 := func() any {
		if (alTruthy(alGet(caps, "has-slice")) && (!(alGet(rtSet, "rt_b_slice_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("tailcall"), "rt_b_slice_ref", alSym("col"), alSym("idx")},
			}, a4)
		} else {
			return a4
		}
	}()
	a6 := func() any {
		if (alTruthy(alGet(caps, "has-i64s")) && (!(alGet(rtSet, "rt_w1d_raws_at") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 152},
				[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 1},
			}, a5)
		} else {
			return a5
		}
	}()
	a7 := func() any {
		if (alTruthy(alGet(caps, "has-f64s")) && (!(alGet(rtSet, "rt_w1d_raws_at") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 120},
				[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 0},
			}, a6)
		} else {
			return a6
		}
	}()
	a8 := func() any {
		if (alTruthy(alGet(caps, "has-vec")) && (!(alGet(rtSet, "rt_b_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 104},
				[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
			}, a7)
		} else {
			return a7
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_at",
		[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{alSym("tailcall"), "rt_b_char_code_at", alSym("col"), alSym("idx")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("=="), alSym("w"), 7}},
				[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
			},
			func() any {
				if (a8 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						}, a8)),
					}
				}
			}(),
			[]any{
				alSym("tailcall"),
				"rt_w1d_err_expects_val",
				[]any{alSym("data"), "rt_d_ef_at"},
				alSym("w"),
			},
		},
	}
}

// Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
// local
func xaBeWasmDietStrRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-f64")) && (!(alGet(rtSet, "rt_b_f64_to_str") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 216},
					[]any{alSym("tailcall"), "rt_b_f64_to_str", alSym("x")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-slice")) && (!(alGet(rtSet, "rt_b_slice_to_string") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("tailcall"), "rt_b_slice_to_string", alSym("x")},
			}, a0)
		} else {
			return a0
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_str",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("x")}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
				[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("=="), alSym("w"), 7}},
				[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
			},
			func() any {
				if (a1 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						}, a1)),
					}
				}
			}(),
			[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
		},
	}
}

// Subtype-pruned `rt_w1d_fmt_inner` omitting `rt_b_f64_to_str` / `rt_f64_box` when `has-f64` is nil.
// local
func xaBeWasmDietFmtInnerRoutine(caps any, rtSet any) any {
	f64Arm := func() any {
		if (alTruthy(alGet(caps, "has-f64")) && (!(alGet(rtSet, "rt_b_f64_to_str") == nil))) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 216},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_b_f64_to_str", alSym("x")}},
			}
		} else {
			return []any{alSym("set!"), alSym("sub"), alSym("sub")}
		}
	}()
	rawsArm := func() any {
		if ((alTruthy(alGet(caps, "has-f64s")) || alTruthy(alGet(caps, "has-i64s"))) &&
			(!(alGet(rtSet, "rt_w1d_i64_to_val") == nil))) {
			return []any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
						},
						[]any{
							alSym("rchunks"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
						},
						[]any{alSym("tot"), alSym("i64"), 2},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("i"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("rchunks"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
								},
								[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("oc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("i"), 0},
										[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
										func() any {
											if (alTruthy(alGet(caps, "has-f64s")) && (!(alGet(rtSet, "rt_f64_box") == nil))) {
												return []any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 120},
													[]any{
														alSym("call"),
														"rt_f64_box",
														[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
													},
													[]any{
														alSym("call"),
														"rt_w1d_i64_to_val",
														[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
													},
												}
											} else {
												return []any{
													alSym("call"),
													"rt_w1d_i64_to_val",
													[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
												}
											}
										}(),
									},
								},
								[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
							},
							[]any{
								alSym("set!"),
								alSym("rchunks"),
								[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
							},
							[]any{
								alSym("set!"),
								alSym("tot"),
								[]any{
									alSym("+"),
									alSym("tot"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
										8,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rchunks"),
						[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_join_rev_chunks",
						alSym("rchunks"),
						[]any{alSym("+"), alSym("tot"), 1},
					},
				},
			}
		} else {
			return []any{alSym("set!"), alSym("sub"), alSym("sub")}
		}
	}()
	return []any{
		alSym("routine"),
		"rt_w1d_fmt_inner",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("w"), 7},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
				[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 3},
				[]any{alSym("tailcall"), "rt_w1d_fmt_sym", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 4},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_clo_str"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 1},
				[]any{alSym("tailcall"), "rt_w1d_fmt_list", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 5},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("op_i"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 0},
						},
						[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					},
					f64Arm,
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 200},
						[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 168},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_map_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 136},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_i64v_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 56},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_f64v_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 88},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_f32v_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 184},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_i32v_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 248},
						[]any{
							alSym("tailcall"),
							"rt_w1d_fmt_tag_len",
							[]any{alSym("data"), "rt_d_fmt_u8v_pfx"},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 176},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_fmt_fut"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 72},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("pv"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
								},
								[]any{
									alSym("ns"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("shr"), alSym("pv"), 32}},
								},
								[]any{
									alSym("ls"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("and"), alSym("pv"), 4294967295}},
								},
								[]any{
									alSym("s1"),
									alSym("val"),
									[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_fmt_pid_pfx"}, alSym("ns")},
								},
								[]any{
									alSym("s2"),
									alSym("val"),
									[]any{alSym("call"), "rt_str_append2", alSym("s1"), []any{alSym("data"), "rt_d_fmt_dotch"}},
								},
								[]any{
									alSym("s3"),
									alSym("val"),
									[]any{alSym("call"), "rt_str_append2", alSym("s2"), alSym("ls")},
								},
							},
							[]any{alSym("tailcall"), "rt_str_append2", alSym("s3"), []any{alSym("data"), "rt_d_fmt_gt"}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 104},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
								},
								[]any{
									alSym("rchunks"),
									alSym("val"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
								},
								[]any{alSym("tot"), alSym("i64"), 2},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("i"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("rchunks"),
											[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
										},
										[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("el"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
										[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
									},
									[]any{
										alSym("set!"),
										alSym("rchunks"),
										[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
									},
									[]any{
										alSym("set!"),
										alSym("tot"),
										[]any{
											alSym("+"),
											alSym("tot"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
												8,
											},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("rchunks"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_join_rev_chunks",
								alSym("rchunks"),
								[]any{alSym("+"), alSym("tot"), 1},
							},
						},
					},
					rawsArm,
				},
			},
			[]any{alSym("ret"), []any{alSym("data"), "rt_d_obj_str"}},
		},
	}
}

// Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
// local
func xaBeWasmDietNoF64One(nm any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("call-void"), "rt_err_not_num"},
		[]any{alSym("ret"), []any{nil}},
	}
}

// Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
// local
func xaBeWasmDietNoF64Arith(rtSet any) any {
	r0 := func() any { if (!(alGet(rtSet, "rt_b_f64_div") == nil)) { return []any{xaBeWasmDietNoF64One("rt_b_f64_div")} }; return nil }()
	r1 := func() any { if (!(alGet(rtSet, "rt_b_f64_mul") == nil)) { return alCons(xaBeWasmDietNoF64One("rt_b_f64_mul"), r0) }; return r0 }()
	r2 := func() any { if (!(alGet(rtSet, "rt_b_f64_sub") == nil)) { return alCons(xaBeWasmDietNoF64One("rt_b_f64_sub"), r1) }; return r1 }()
	if (!(alGet(rtSet, "rt_b_f64_add") == nil)) {
		return alCons(xaBeWasmDietNoF64One("rt_b_f64_add"), r2)
	} else {
		return r2
	}
}

// Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
// dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
// local
func xaBeWasmDietHamtRoutines(rtSet any) any {
	hasErr := (!(alGet(rtSet, "rt_w1d_err_not_map_val") == nil))
	p0 := func() any {
		if (alTruthy(hasErr) && (!(alGet(rtSet, "rt_w1d_map_put_slow") == nil))) {
			return []any{
				[]any{
					alSym("routine"),
					"rt_w1d_map_put_unchecked",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("tailcall"), "rt_w1d_map_put_slow", alSym("m"), alSym("k"), alSym("v")},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_put",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											0,
										},
										248,
									},
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_put_slow", alSym("m"), alSym("k"), alSym("v")},
					},
				},
				[]any{
					alSym("routine"),
					"rt_fbip_map_put",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("tailcall"), "rt_b_map_put", alSym("m"), alSym("k"), alSym("v")},
				},
			}
		} else {
			return nil
		}
	}()
	g0 := func() any {
		if (alTruthy(hasErr) && (!(alGet(rtSet, "rt_w1d_map_find_slow") == nil))) {
			return []any{
				[]any{
					alSym("routine"),
					"rt_b_map_get_raw",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("m")}},
									11,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r")}, 7},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_find_slow", alSym("r"), alSym("k"), 1},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_has_raw",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("m")}},
									11,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r")}, 7},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_find_slow", alSym("r"), alSym("k"), 2},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_get",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
										248,
									},
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_b_map_get_raw", alSym("m"), alSym("k")},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_has",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
										248,
									},
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_b_map_has_raw", alSym("m"), alSym("k")},
					},
				},
			}
		} else {
			return nil
		}
	}()
	return xaAppendFast(p0, g0)
}

// Keep only Alien-S override forms whose routine name was retained in shaken `rt-set`.
func xaBeWasmFilterPresentForms(forms any, rtSet any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		nm := xaAirRtRoutineName(f)
		return xaBeWasmFilterPresentForms(
			alTail(forms),
			rtSet,
			func() any { if (alGet(rtSet, nm) == nil) { return acc }; return alCons(f, acc) }(),
		)
	}
}

// Assemble all compact Wasm32 runtime overrides gated on presence in `rt-set` and closed-world `caps`.
func xaBeWasmRtDietOverrides(caps any, rtSet any) any {
	usesSyms := (!(alGet(caps, "uses-syms") == nil))
	usesHeap := (!(alGet(caps, "uses-heap") == nil))
	hasCstrNum := (!(alGet(rtSet, "rt_cstr_to_num") == nil))
	hasBig := ((!(alGet(caps, "has-big") == nil)) && (!(alGet(rtSet, "rt_w1n_fmt_big") == nil)))
	hasFlt := ((!(alGet(caps, "has-f64") == nil)) ||
		(!(alGet(caps, "has-f64v") == nil)) ||
		(!(alGet(caps, "has-f32v") == nil)) ||
		(!(alGet(caps, "has-f64s") == nil)))
	r0 := alCons([]any{
		alSym("routine"),
		"rt_restore_heap_regs",
		nil,
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("ret")},
	}, alCons(xaBeWasmDietInitTcRoutine(usesSyms, usesHeap), xaAppendFast(
		xaBeWasmDietGcHooks(usesSyms, rtSet),
		xaAppendFast(xaBeWasmDietHamtRoutines(rtSet), xaBeWasmDietSymRoutines(hasCstrNum)),
	)))
	r0b := func() any { if alTruthy(hasFlt) { return r0 }; return xaAppendFast(xaBeWasmDietNoF64Arith(rtSet), r0) }()
	r0c := func() any {
		if ((!(alGet(rtSet, "rt_f64_parse_fast_raw") == nil)) &&
			(!(alGet(rtSet, "rt_w1n_f64_parse_general") == nil))) {
			return alCons([]any{
				alSym("routine"),
				"rt_f64_parse_fast_raw",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
			}, r0b)
		} else {
			return r0b
		}
	}()
	r1 := func() any {
		if ((!(alGet(rtSet, "rt_b_number_to_string") == nil)) &&
			(!(alGet(rtSet, "rt_w1n_fmt_u64") == nil))) {
			return xaAppendFast(xaBeWasmDietFmtNumRoutines(hasBig), r0c)
		} else {
			return r0c
		}
	}()
	r2 := func() any { if (!(alGet(rtSet, "rt_w1d_strbuf_push_i64") == nil)) { return xaAppendFast(xaBeWasmDietStrbufI64Routines(), r1) }; return r1 }()
	r3 := func() any { if (!(alGet(rtSet, "rt_crc32c_sw") == nil)) { return xaAppendFast(xaBeWasmDietCrc32cRoutines(), r2) }; return r2 }()
	r4 := func() any { if ((!(alGet(rtSet, "rt_b_error") == nil)) && (!(alGet(rtSet, "rt_b_format_sexp") == nil))) { return xaAppendFast(xaBeWasmDietErrorRoutines(), r3) }; return r3 }()
	r5 := func() any { if (!(alGet(rtSet, "rt_w1d_has_nan") == nil)) { return xaAppendFast(xaBeWasmDietHasNanRoutines(hasFlt), r4) }; return r4 }()
	r6 := func() any { if ((!(alGet(rtSet, "rt_b_put") == nil)) && (!(alGet(rtSet, "rt_w1d_err_expects_val") == nil))) { return alCons(xaBeWasmDietPutRoutine(caps, rtSet), r5) }; return r5 }()
	r7 := func() any {
		if ((!(alGet(rtSet, "rt_b_at") == nil)) &&
			(!(alGet(rtSet, "rt_w1d_err_expects_val") == nil)) &&
			(!(alGet(rtSet, "rt_b_char_code_at") == nil)) &&
			(!(alGet(rtSet, "rt_b_nth") == nil))) {
			return alCons(xaBeWasmDietAtRoutine(caps, rtSet), r6)
		} else {
			return r6
		}
	}()
	r8 := func() any {
		if ((!(alGet(rtSet, "rt_b_str") == nil)) &&
			(!(alGet(rtSet, "rt_b_number_to_string") == nil)) &&
			(!(alGet(rtSet, "rt_b_symbol_to_string") == nil)) &&
			(!(alGet(rtSet, "rt_b_format_sexp") == nil))) {
			return alCons(xaBeWasmDietStrRoutine(caps, rtSet), r7)
		} else {
			return r7
		}
	}()
	if ((!(alGet(rtSet, "rt_w1d_fmt_inner") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_fmt_sym") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_fmt_list") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_fmt_tag_len") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_quote_bytes") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_join_rev_chunks") == nil)) &&
		(!(alGet(rtSet, "rt_w1d_u64_to_str") == nil))) {
		return alCons(xaBeWasmDietFmtInnerRoutine(caps, rtSet), r8)
	} else {
		return r8
	}
}

// Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types.
// local
func xaBeWasmPconstWrap(v any, ty any) any {
	if alEqual(ty, "b1") {
		if (alMod(v, 2) == 0) {
			return 0
		} else {
			return 1
		}
	} else if alEqual(ty, "i8") {
		u := alMod(v, 256)
		if (u >= 128) {
			return (u - 256)
		} else {
			return u
		}
	} else if alEqual(ty, "i16") {
		u := alMod(v, 65536)
		if (u >= 32768) {
			return (u - 65536)
		} else {
			return u
		}
	} else if alEqual(ty, "i32") {
		u := alMod(v, 4294967296)
		if (u >= 2147483648) {
			return (u - 4294967296)
		} else {
			return u
		}
	} else if (alEqual(ty, "i64") || alEqual(ty, "ptr") || alEqual(ty, "val")) {
		return xaObjWasmNormI64(v)
	} else {
		return nil
	}
}

// AIR type name of operand `op` using function value table `valtbl`.
// local
func xaBeWasmPconstOpty(op any, valtbl any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeWasmVty(xaAirVOpArg1(op), valtbl)
	} else {
		return xaBeWasmTyname(xaAirVOpType(op, nil))
	}
}

// Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil.
// local
func xaBeWasmPconstOf(op any, cm any) any {
	tg := xaAirVOpTag(op)
	if alEq(tg, alSym("imm-i")) {
		v := xaAirVOpArg1(op)
		if numberp(v) {
			return xaObjWasmNormI64(v)
		} else {
			return nil
		}
	} else if alEq(tg, alSym("var")) {
		return alGet(cm, xaAirVOpArg1(op))
	} else {
		return nil
	}
}

// Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics.
// local
func xaBeWasmPconstBin(op any, ins any, args any, cm any) any {
	a := xaBeWasmPconstOf(nth(0, args), cm)
	b := xaBeWasmPconstOf(nth(1, args), cm)
	dt := xaBeWasmTyname(xaAirVDstType(alHead(xaAirInstDsts(ins))))
	cmpP := (alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge"))
	if (alEqual(op, "l.and") && ((numberp(a) && (a == 0)) || (numberp(b) && (b == 0)))) {
		return 0
	} else if (alEqual(op, "l.or") &&
		alEqual(dt, "b1") &&
		((numberp(a) && (!(xaObjWasmNormI32(a) == 0))) || (numberp(b) && (!(xaObjWasmNormI32(b) == 0))))) {
		return 1
	} else if ((!numberp(a)) || (!numberp(b))) {
		return nil
	} else if alTruthy(cmpP) {
		wa := xaObjWasmNormI64(a)
		wb := xaObjWasmNormI64(b)
		if alEqual(op, "l.eq") {
			if (wa == wb) {
				return 1
			} else {
				return 0
			}
		} else if alEqual(op, "l.ne") {
			if (!(wa == wb)) {
				return 1
			} else {
				return 0
			}
		} else if alEqual(op, "l.lt") {
			if (wa < wb) {
				return 1
			} else {
				return 0
			}
		} else if alEqual(op, "l.le") {
			if (wa <= wb) {
				return 1
			} else {
				return 0
			}
		} else if alEqual(op, "l.gt") {
			if (wa > wb) {
				return 1
			} else {
				return 0
			}
		} else {
			if (wa >= wb) {
				return 1
			} else {
				return 0
			}
		}
	} else if alEqual(dt, "b1") {
		ba := xaObjWasmNormI32(a)
		bb := xaObjWasmNormI32(b)
		if alEqual(op, "l.and") {
			return xaObjWasmNormI32((ba & bb))
		} else if alEqual(op, "l.or") {
			return xaObjWasmNormI32((ba | bb))
		} else if alEqual(op, "l.xor") {
			return xaObjWasmNormI32((ba ^ bb))
		} else {
			return nil
		}
	} else {
		wa := xaBeWasmPconstWrap(a, dt)
		wb := xaBeWasmPconstWrap(b, dt)
		if ((wa == nil) || (wb == nil)) {
			return nil
		} else if alEqual(op, "l.add") {
			return xaBeWasmPconstWrap((wa + wb), dt)
		} else if alEqual(op, "l.sub") {
			return xaBeWasmPconstWrap((wa - wb), dt)
		} else if (alEqual(op, "l.and") && alTruthy(xaBeA64FixnumFits(wa)) && alTruthy(xaBeA64FixnumFits(wb))) {
			return xaBeWasmPconstWrap((wa & wb), dt)
		} else if (alEqual(op, "l.or") && alTruthy(xaBeA64FixnumFits(wa)) && alTruthy(xaBeA64FixnumFits(wb))) {
			return xaBeWasmPconstWrap((wa | wb), dt)
		} else if (alEqual(op, "l.xor") && alTruthy(xaBeA64FixnumFits(wa)) && alTruthy(xaBeA64FixnumFits(wb))) {
			return xaBeWasmPconstWrap((wa ^ wb), dt)
		} else {
			return nil
		}
	}
}

// Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil.
// local
func xaBeWasmPconstInst(ins any, cm any, valtbl any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if alEqual(op, "l.tc.load") {
		ty := xaBeWasmImmType(args)
		rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
		sn := xaAirVTcSlotName(alHead(rem))
		if pairp(alTail(rem)) {
			return nil
		} else if alEqual(sn, "base") {
			return 4096
		} else if alEqual(sn, "sandbox") {
			return 0
		} else {
			return nil
		}
	} else if alEqual(op, "l.cpu.has") {
		return 0
	} else if (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc")) {
		ty := xaBeWasmImmType(args)
		rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
		ba := xaBeWasmPconstOf(nth(0, rem), cm)
		oa := func() any { if pairp(alTail(rem)) { return xaBeWasmPconstOf(nth(1, rem), cm) }; return 0 }()
		if (numberp(ba) && numberp(oa) && (xaObjWasmNormI64((ba + oa)) == 4416)) {
			return 0
		} else {
			return nil
		}
	} else if (alEqual(op, "l.i64.to.ptr") || alEqual(op, "l.ptr.to.i64") || alEqual(op, "h.refine")) {
		return xaBeWasmPconstOf(alHead(args), cm)
	} else if (alEqual(op, "l.zext") || alEqual(op, "l.sext") || alEqual(op, "l.trunc")) {
		ty := xaBeWasmImmType(args)
		src := func() any { if (ty == nil) { return alHead(args) }; return nth(1, args) }()
		v := xaBeWasmPconstOf(src, cm)
		dt := xaBeWasmTyname(xaAirVDstType(alHead(xaAirInstDsts(ins))))
		sty := xaBeWasmPconstOpty(src, valtbl)
		if (!numberp(v)) {
			return nil
		} else if (v == 0) {
			return 0
		} else if (alEqual(op, "l.sext") && alEqual(sty, "b1")) {
			if (v == 1) {
				return -1
			} else {
				return nil
			}
		} else if (v == 1) {
			return xaBeWasmPconstWrap(1, dt)
		} else {
			return nil
		}
	} else if alEqual(op, "l.not") {
		d := alHead(xaAirInstDsts(ins))
		dt := xaBeWasmTyname(xaAirVDstType(d))
		v := xaBeWasmPconstOf(alHead(args), cm)
		if (alEqual(dt, "b1") && numberp(v)) {
			if (v == 0) {
				return 1
			} else {
				return 0
			}
		} else {
			return nil
		}
	} else if alEqual(op, "l.select") {
		c := xaBeWasmPconstOf(nth(0, args), cm)
		if numberp(c) {
			v := xaBeWasmPconstOf(func() any { if (c == 0) { return nth(2, args) }; return nth(1, args) }(), cm)
			if numberp(v) {
				return xaBeWasmPconstWrap(v, xaBeWasmTyname(xaAirVDstType(alHead(xaAirInstDsts(ins)))))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge")) {
		return xaBeWasmPconstBin(op, ins, args, cm)
	} else {
		return nil
	}
}

// Scan instructions `i..n-1` of a block, recording constant results into `cm`.
// local
func xaBeWasmPconstInsts(insts any, i any, n any, cm any, valtbl any) any {
	if (i >= n) {
		return cm
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		v := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaBeWasmPconstInst(ins, cm, valtbl) }; return nil }()
		return xaBeWasmPconstInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (v == nil) { return cm }; return alPut(cm, xaAirVDstName(alHead(ds)), v) }(),
			valtbl,
		)
	}
}

// Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params).
// local
func xaBeWasmPconstBlks(blks any, bi any, nb any, cm any, valtbl any) any {
	if (bi >= nb) {
		return cm
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		return xaBeWasmPconstBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			xaBeWasmPconstInsts(insts, 0, xaAirVNinsts(insts), cm, valtbl),
			valtbl,
		)
	}
}

// Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`.
// local
func xaBeWasmPruneFoldBlks(blks any, bi any, nb any, cm any, acc any, folded any) any {
	if (bi >= nb) {
		return alCons(acc, folded)
	} else {
		b := xaAirVBlkAt(blks, bi)
		tm := xaAirBlkTerm(b)
		if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) {
			args := xaAirTermArgs(tm)
			cv := xaBeWasmPconstOf(nth(0, args), cm)
			if numberp(cv) {
				tgt := func() any { if (cv == 0) { return nth(2, args) }; return nth(1, args) }()
				ntm := xaAirMkTerm("jump", []any{tgt}, nil, xaAirTermAttrs(tm))
				nb1 := xaAirMkBlk(
					xaAirBlkId(b),
					xaAirBlkName(b),
					xaAirBlkParams(b),
					xaAirBlkInsts(b),
					ntm,
					xaAirBlkAttrs(b),
				)
				return xaBeWasmPruneFoldBlks(blks, alWrap((bi + 1)), nb, cm, alCons(nb1, acc), true)
			} else {
				return xaBeWasmPruneFoldBlks(blks, alWrap((bi + 1)), nb, cm, alCons(b, acc), folded)
			}
		} else {
			return xaBeWasmPruneFoldBlks(blks, alWrap((bi + 1)), nb, cm, alCons(b, acc), folded)
		}
	}
}

// Index block list by block name.
// local
func xaBeWasmPruneBlkMap(blks any, m any) any {
	if (blks == nil) {
		return m
	} else {
		return xaBeWasmPruneBlkMap(alTail(blks), alPut(m, xaAirBlkName(alHead(blks)), alHead(blks)))
	}
}

// BFS marking every block name reachable from `wl`.
// local
func xaBeWasmPruneReach(wl any, seen any, bmap any) any {
	if (wl == nil) {
		return seen
	} else if (!(alGet(seen, alHead(wl)) == nil)) {
		return xaBeWasmPruneReach(alTail(wl), seen, bmap)
	} else {
		b := alGet(bmap, alHead(wl))
		succs := func() any { if (b == nil) { return nil }; return xaBeWasmTermSuccs(xaAirBlkTerm(b)) }()
		return xaBeWasmPruneReach(xaRevPrepend(succs, alTail(wl)), alPut(seen, alHead(wl), true), bmap)
	}
}

// Filter block list to those present in `seen`, preserving original order.
// local
func xaBeWasmPruneKeepBlks(blks any, seen any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else {
		b := alHead(blks)
		return xaBeWasmPruneKeepBlks(
			alTail(blks),
			seen,
			func() any { if (alGet(seen, xaAirBlkName(b)) == nil) { return acc }; return alCons(b, acc) }(),
		)
	}
}

// True when an instruction is pure and safe to delete if its single result has zero uses.
// local
func xaBeWasmPruneDceOpP(ins any, cm any, valtbl any) any {
	op := alStr(xaAirInstOp(ins))
	if (alEqual(op, "l.tc.load") ||
		alEqual(op, "l.cpu.has") ||
		alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.mul") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge") ||
		alEqual(op, "l.not") ||
		alEqual(op, "l.neg") ||
		alEqual(op, "l.select") ||
		alEqual(op, "l.zext") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.i64.to.ptr") ||
		alEqual(op, "l.ptr.to.i64") ||
		alEqual(op, "l.val.bits") ||
		alEqual(op, "l.val.from.i64") ||
		alEqual(op, "h.refine") ||
		alEqual(op, "h.const")) {
		return true
	} else if (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc")) {
		return (!(xaBeWasmPconstInst(ins, cm, valtbl) == nil))
	} else {
		return nil
	}
}

// Drop dead pure instructions in one block whose single destination has zero uses in `uses`.
// local
func xaBeWasmPruneDceInsts(insts any, i any, n any, uses any, cm any, valtbl any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		dropP := alAnd(
			pairp(ds),
			func() any {
				return alAnd(
					(alTail(ds) == nil),
					func() any {
						return alAnd(
							(alGet(uses, xaAirVDstName(alHead(ds))) == nil),
							func() any {
								return xaBeWasmPruneDceOpP(ins, cm, valtbl)
							},
						)
					},
				)
			},
		)
		return xaBeWasmPruneDceInsts(
			insts,
			alWrap((i + 1)),
			n,
			uses,
			cm,
			valtbl,
			func() any { if alTruthy(dropP) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Run one DCE sweep across block list `blks`.
// local
func xaBeWasmPruneDcePass(blks any, uses any, cm any, valtbl any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else {
		b := alHead(blks)
		insts := xaAirBlkInsts(b)
		ni := xaBeWasmPruneDceInsts(insts, 0, xaAirVNinsts(insts), uses, cm, valtbl, nil)
		nb1 := xaAirMkBlk(
			xaAirBlkId(b),
			xaAirBlkName(b),
			xaAirBlkParams(b),
			xaAirListToVec(ni),
			xaAirBlkTerm(b),
			xaAirBlkAttrs(b),
		)
		return xaBeWasmPruneDcePass(alTail(blks), uses, cm, valtbl, alCons(nb1, acc))
	}
}

// Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks.
func xaBeWasmPruneFn(fn any) any {
	blks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blks)
	valtbl := xaAirFnValtbl(fn)
	if (nb <= 0) {
		return fn
	} else {
		cm := xaBeWasmPconstBlks(blks, 0, nb, map[any]any{}, valtbl)
		fr := func() any { if (alLen(cm) == 0) { return alCons(nil, nil) }; return xaBeWasmPruneFoldBlks(blks, 0, nb, cm, nil, nil) }()
		if (!alTruthy(alTail(fr))) {
			return fn
		} else {
			blks1 := reverse(alHead(fr))
			bmap := xaBeWasmPruneBlkMap(blks1, map[any]any{})
			seen := xaBeWasmPruneReach([]any{xaAirBlkName(alHead(blks1))}, map[any]any{}, bmap)
			kept := xaBeWasmPruneKeepBlks(blks1, seen, nil)
			v1 := xaAirListToVec(kept)
			u1 := xaBeWasmKconstUses(v1, 0, xaAirVNblks(v1), map[any]any{})
			k2 := xaBeWasmPruneDcePass(kept, u1, cm, valtbl, nil)
			v2 := xaAirListToVec(k2)
			u2 := xaBeWasmKconstUses(v2, 0, xaAirVNblks(v2), map[any]any{})
			k3 := xaBeWasmPruneDcePass(k2, u2, cm, valtbl, nil)
			return xaAirMkFn(
				xaAirFnName(fn),
				xaAirFnParams(fn),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				xaAirListToVec(k3),
				valtbl,
				xaAirFnValord(fn),
				xaAirFnBlkidx(fn),
				xaAirFnAttrs(fn),
			)
		}
	}
}

// True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use.
// local
func xaBeWasmTreeableOpP(op any) any {
	return xaBeWasmStrCase(
		op,
		"l.add"(
			"l.sub",
			"l.mul",
			"l.and",
			"l.or",
			"l.xor",
			"l.eq",
			"l.ne",
			"l.lt",
			"l.le",
			"l.gt",
			"l.ge",
			"l.ult",
			"l.ule",
			"l.ugt",
			"l.uge",
			"l.shl",
			"l.shr",
			"l.sar",
			"l.not",
			"l.neg",
			"l.clz",
			"l.ctz",
			"l.popcnt",
			"l.zext",
			"l.sext",
			"l.trunc",
			"l.bitcast",
			"l.fadd",
			"l.fsub",
			"l.fmul",
			"l.fdiv",
			"l.fsqrt",
			"l.cvt.f64.i64",
			"l.cvt.f32.f64",
			"l.cvt.f64.f32",
			"l.tag",
			"l.addr",
			"l.fix.word",
			"l.val.bits",
			"l.ptr.to.i64",
			"l.i64.to.ptr",
			"l.val.from.i64",
			"h.refine",
			"l.select",
			"l.rotr32",
			"l.alloca",
			"l.sym.addr",
			"v.add",
			"v.sub",
			"v.mul",
			"v.div",
			"v.sqrt",
			"v.min",
			"v.max",
			"v.and",
			"v.or",
			"v.xor",
			"v.cmpeq",
			"v.cmpgt",
		)(true),
		else_(nil),
	)
}

// Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing.
// local
func xaBeWasmTreeableInstP(op any, dty any) any {
	return alAnd(
		xaBeWasmTreeableOpP(op),
		func() any {
			return ((!(alEqual(op, "v.mul") && pairp(dty) && alEqual(alStr(nth(1, dty)), "i8"))) &&
				(!((alEqual(op, "v.min") || alEqual(op, "v.max")) &&
					pairp(dty) &&
					alEqual(alStr(nth(1, dty)), "i64"))))
		},
	)
}

// True when an instruction is a safepoint barrier for expression treeing.
// local
func xaBeWasmTreeBarrierP(op any) any {
	return (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "h.mv.call") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "call.ext.raw") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "l.alloc") ||
		alEqual(op, "l.alloc.fill") ||
		alEqual(op, "h.arena.enter") ||
		alEqual(op, "h.arena.exit"))
}

// True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses).
// local
func xaBeWasmTreePreBarrierP(op any) any {
	return (alEqual(op, "l.alloc") ||
		alEqual(op, "l.alloc.fill") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "h.arena.exit"))
}

// Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`.
// local
func xaBeWasmTreeRecUses(vs any, bi any, ep any, st any) any {
	if (vs == nil) {
		return st
	} else {
		v := alHead(vs)
		uc := nth(0, st)
		c := alGet(uc, v)
		return xaBeWasmTreeRecUses(
			alTail(vs),
			bi,
			ep,
			[]any{
				alPut(uc, v, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				alPut(nth(1, st), v, bi),
				alPut(nth(2, st), v, ep),
			},
		)
	}
}

// Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses.
// local
func xaBeWasmTreeScanInsts(insts any, i any, n any, bi any, ep any, ust any, dst any) any {
	if (i >= n) {
		return []any{ep, ust, dst}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		ep0 := func() any { if alTruthy(xaBeWasmTreePreBarrierP(op)) { return alWrap((ep + 1)) }; return ep }()
		ust1 := xaBeWasmTreeRecUses(xaBeWasmOpsVars(xaAirInstArgs(ins), nil), bi, ep0, ust)
		ep1 := func() any { if alTruthy(xaBeWasmTreeBarrierP(op)) { return alWrap((ep0 + 1)) }; return ep0 }()
		ds := xaAirInstDsts(ins)
		dst1 := func() any {
			if (pairp(ds) &&
				(alTail(ds) == nil) &&
				alTruthy(xaBeWasmTreeableInstP(op, xaAirVDstType(alHead(ds))))) {
				nm := xaAirVDstName(alHead(ds))
				return []any{alPut(nth(0, dst), nm, bi), alPut(nth(1, dst), nm, ep1), alPut(nth(2, dst), nm, ins)}
			} else {
				return dst
			}
		}()
		return xaBeWasmTreeScanInsts(insts, alWrap((i + 1)), n, bi, ep1, ust1, dst1)
	}
}

// Scan all blocks for single-use same-block same-epoch treeable expressions.
// local
func xaBeWasmTreeScanBlks(blks any, bi any, nb any, ust any, dst any) any {
	if (bi >= nb) {
		return alCons(ust, dst)
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		r := xaBeWasmTreeScanInsts(insts, 0, xaAirVNinsts(insts), bi, 0, ust, dst)
		tm := xaAirBlkTerm(b)
		ep := nth(0, r)
		ust1 := func() any {
			if (tm == nil) {
				return nth(1, r)
			} else {
				op := alStr(xaAirTermOp(tm))
				args := xaAirTermArgs(tm)
				u0 := xaBeWasmTreeRecUses(xaBeWasmOpsVars(args, nil), bi, ep, nth(1, r))
				if (alEqual(op, "switch") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					return xaBeWasmTreeRecUses([]any{xaAirVOpArg1(alHead(args))}, bi, ep, u0)
				} else {
					return u0
				}
			}
		}()
		return xaBeWasmTreeScanBlks(blks, alWrap((bi + 1)), nb, ust1, nth(2, r))
	}
}

// Filter candidate defs `ks` to valid treed instructions `(name -> ins)`.
// local
func xaBeWasmTreeSelect(ks any, ucnt any, ublk any, uep any, dblk any, dep any, dins any, kc any, srm any, slots any, out any) any {
	if (ks == nil) {
		return out
	} else {
		k := alHead(ks)
		ok := (alEqual(alGet(ucnt, k), 1) &&
			alEqual(alGet(dblk, k), alGet(ublk, k)) &&
			alEqual(alGet(dep, k), alGet(uep, k)) &&
			(alGet(kc, k) == nil) &&
			(alGet(srm, k) == nil) &&
			(alGet(slots, k) == nil))
		return xaBeWasmTreeSelect(
			alTail(ks),
			ucnt,
			ublk,
			uep,
			dblk,
			dep,
			dins,
			kc,
			srm,
			slots,
			func() any { if alTruthy(ok) { return alPut(out, k, alGet(dins, k)) }; return out }(),
		)
	}
}

// Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`.
func xaBeWasmBuildTrees(blks any, nb any, kc any, srm any, slots any) any {
	sc := xaBeWasmTreeScanBlks(
		blks,
		0,
		nb,
		[]any{map[any]any{}, map[any]any{}, map[any]any{}},
		[]any{map[any]any{}, map[any]any{}, map[any]any{}},
	)
	ust := alHead(sc)
	dst := alTail(sc)
	return xaBeWasmTreeSelect(
		mapKeys(nth(2, dst)),
		nth(0, ust),
		nth(1, ust),
		nth(2, ust),
		nth(0, dst),
		nth(1, dst),
		nth(2, dst),
		kc,
		srm,
		slots,
		map[any]any{},
	)
}

// Return the treed defining instruction of SSA name `nm`, or nil.
func xaBeWasmTreeOf(nm any, fx any) any {
	tm := alGet(fx, "tree")
	if (tm == nil) {
		return nil
	} else {
		return alGet(tm, nm)
	}
}

// Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`).
func xaBeWasmPushAlu(ins any, op64 any, op32 any, fx any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	b1p := alEqual(dt, "b1")
	args := xaAirInstArgs(ins)
	a0 := nth(0, args)
	a1 := nth(1, args)
	if alTruthy(b1p) {
		r := xaBeWasmOp2(args, 127, fx, mc, acc)
		return []any{alCons(op32, alHead(r)), alTail(r), 127}
	} else if ((op64 == 131) && alEq(xaAirVOpTag(a1), alSym("imm-i")) && (xaAirVOpArg1(a1) == 4294967295)) {
		r := xaBeWasmOp(a0, 126, nil, fx, mc, acc)
		return []any{xaBeWasmWrap(dt, alCons(173, alCons(167, alHead(r)))), alTail(r), 126}
	} else if ((op64 == 131) && alEq(xaAirVOpTag(a0), alSym("imm-i")) && (xaAirVOpArg1(a0) == 4294967295)) {
		r := xaBeWasmOp(a1, 126, nil, fx, mc, acc)
		return []any{xaBeWasmWrap(dt, alCons(173, alCons(167, alHead(r)))), alTail(r), 126}
	} else if (alEqual(dt, "i64") &&
		((op64 == 124) || (op64 == 125)) &&
		alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
		(xaAirVOpArg1(a1) == 0)) {
		r := xaBeWasmOp(a0, 126, nil, fx, mc, acc)
		return []any{alHead(r), alTail(r), 126}
	} else if (alEqual(dt, "i64") &&
		(op64 == 124) &&
		alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
		(xaAirVOpArg1(a0) == 0)) {
		r := xaBeWasmOp(a1, 126, nil, fx, mc, acc)
		return []any{alHead(r), alTail(r), 126}
	} else {
		r := xaBeWasmOp2(args, 126, fx, mc, acc)
		return []any{xaBeWasmWrap(dt, alCons(op64, alHead(r))), alTail(r), 126}
	}
}

// Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`.
// local
func xaBeWasmPushUnary(ins any, op any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	src := func() any { if (ty == nil) { return alHead(args) }; return nth(1, args) }()
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	sty := xaBeWasmOpty(src, fx)
	return xaBeWasmStrCase(
		op,
		"l.zext"(
			func() any {
				if alEqual(sty, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, acc)
					return []any{alCons(173, alHead(r)), alTail(r), 126}
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					zm := xaBeWasmZmask(sty)
					return []any{
						func() any {
							if (zm == nil) {
								return alHead(r)
							} else if (zm == 4294967295) {
								return alCons(173, alCons(167, alHead(r)))
							} else {
								return alCons(131, xaObjWasmI64Const(zm, alHead(r)))
							}
						}(),
						alTail(r),
						126,
					}
				}
			}(),
		),
		"l.sext"(
			func() any {
				if alEqual(sty, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, xaObjWasmI64Const(0, acc))
					return []any{alCons(125, alCons(173, alHead(r))), alTail(r), 126}
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return []any{xaBeWasmWrap(dt, xaBeWasmWrap(sty, alHead(r))), alTail(r), 126}
				}
			}(),
		),
		"l.trunc"(
			func() any {
				if alEqual(dt, "b1") {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return []any{alCons(113, xaObjWasmI32Const(1, alCons(167, alHead(r)))), alTail(r), 127}
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return []any{xaBeWasmWrap(dt, alHead(r)), alTail(r), 126}
				}
			}(),
		),
		"l.bitcast"(
			func() any {
				svt := xaBeWasmVt(sty)
				dvt := xaBeWasmVt(dt)
				r := xaBeWasmOp(src, svt, nil, fx, mc, acc)
				a1 := func() any {
					if ((svt == 125) && (dvt == 126)) {
						return alCons(172, alCons(188, alHead(r)))
					} else if ((svt == 126) && (dvt == 125)) {
						return alCons(190, alCons(167, alHead(r)))
					} else {
						return xaBeWasmConv(svt, dvt, alHead(r))
					}
				}()
				a2 := func() any { if ((dvt == 126) && alEqual(dt, "i32") && (!(svt == 125))) { return alCons(196, a1) }; return a1 }()
				return []any{a2, alTail(r), dvt}
			}(),
		),
		"l.not"(
			func() any {
				if alEqual(dt, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, acc)
					return []any{alCons(69, alHead(r)), alTail(r), 127}
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return []any{xaBeWasmWrap(dt, alCons(133, xaObjWasmI64Const(-1, alHead(r)))), alTail(r), 126}
				}
			}(),
		),
		"l.neg"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, xaObjWasmI64Const(0, acc))
				return []any{xaBeWasmWrap(dt, alCons(125, alHead(r))), alTail(r), 126}
			}(),
		),
		"l.clz"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return []any{alCons(121, alHead(r)), alTail(r), 126}
			}(),
		),
		"l.ctz"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return []any{alCons(122, alHead(r)), alTail(r), 126}
			}(),
		),
		"l.popcnt"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				zm := xaBeWasmZmask(dt)
				a1 := func() any { if (zm == nil) { return alHead(r) }; return alCons(131, xaObjWasmI64Const(zm, alHead(r))) }()
				return []any{alCons(123, a1), alTail(r), 126}
			}(),
		),
		"l.fsqrt"(
			func() any {
				f32p := alEqual(dt, "f32")
				r := xaBeWasmOp(src, func() any { if alTruthy(f32p) { return 125 }; return 124 }(), nil, fx, mc, acc)
				return []any{
					alCons(func() any { if alTruthy(f32p) { return 145 }; return 159 }(), alHead(r)),
					alTail(r),
					func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
				}
			}(),
		),
		"l.cvt.f64.i64"(
			func() any {
				f32p := alEqual(dt, "f32")
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return []any{
					alCons(func() any { if alTruthy(f32p) { return 180 }; return 185 }(), alHead(r)),
					alTail(r),
					func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
				}
			}(),
		),
		"l.cvt.f32.f64"(
			func() any {
				r := xaBeWasmOp(src, 124, nil, fx, mc, acc)
				return []any{alCons(182, alHead(r)), alTail(r), 125}
			}(),
		),
		"l.cvt.f64.f32"(
			func() any {
				r := xaBeWasmOp(src, 125, nil, fx, mc, acc)
				return []any{alCons(187, alHead(r)), alTail(r), 124}
			}(),
		),
		else_(func() any { panic(alCat("xa-be-wasm-push-unary: unexpected op ", op)) }()),
	)
}

// Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`.
func xaBeWasmPushCmp(op any, args any, invertP any, fx any, mc any, acc any) any {
	eff := func() any {
		if (!alTruthy(invertP)) {
			return op
		} else {
			return xaBeWasmStrCase(
				op,
				"l.eq"("l.ne"),
				"l.ne"("l.eq"),
				"l.lt"("l.ge"),
				"l.ge"("l.lt"),
				"l.le"("l.gt"),
				"l.gt"("l.le"),
				"l.ult"("l.uge"),
				"l.uge"("l.ult"),
				"l.ule"("l.ugt"),
				"l.ugt"("l.ule"),
				else_(op),
			)
		}
	}()
	vt := xaBeWasmCmpVt(args, fx)
	a0 := nth(0, args)
	a1 := nth(1, args)
	if (alEqual(eff, "l.eq") && alEq(xaAirVOpTag(a1), alSym("imm-i")) && (xaAirVOpArg1(a1) == 0)) {
		r := xaBeWasmOp(a0, vt, nil, fx, mc, acc)
		return alCons(alCons(func() any { if (vt == 127) { return 69 }; return 80 }(), alHead(r)), alTail(r))
	} else if (alEqual(eff, "l.eq") && alEq(xaAirVOpTag(a0), alSym("imm-i")) && (xaAirVOpArg1(a0) == 0)) {
		r := xaBeWasmOp(a1, vt, nil, fx, mc, acc)
		return alCons(alCons(func() any { if (vt == 127) { return 69 }; return 80 }(), alHead(r)), alTail(r))
	} else {
		r := xaBeWasmOp2(args, vt, fx, mc, acc)
		o64 := xaBeWasmStrCase(
			eff,
			"l.eq"(81),
			"l.ne"(82),
			"l.lt"(83),
			"l.le"(87),
			"l.gt"(85),
			"l.ge"(89),
			"l.ult"(84),
			"l.ule"(88),
			"l.ugt"(86),
			else_(90),
		)
		o32 := xaBeWasmStrCase(
			eff,
			"l.eq"(70),
			"l.ne"(71),
			"l.lt"(72),
			"l.le"(76),
			"l.gt"(74),
			"l.ge"(78),
			"l.ult"(73),
			"l.ule"(77),
			"l.ugt"(75),
			else_(79),
		)
		return alCons(alCons(func() any { if (vt == 127) { return o32 }; return o64 }(), alHead(r)), alTail(r))
	}
}

// Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes.
func xaBeWasmPushBrCond(condOp any, invertP any, fx any, mc any, acc any) any {
	tr := func() any { if alEq(xaAirVOpTag(condOp), alSym("var")) { return xaBeWasmTreeOf(xaAirVOpArg1(condOp), fx) }; return nil }()
	top := func() any { if (tr == nil) { return "" }; return alStr(xaAirInstOp(tr)) }()
	if (alEqual(top, "l.eq") ||
		alEqual(top, "l.ne") ||
		alEqual(top, "l.lt") ||
		alEqual(top, "l.le") ||
		alEqual(top, "l.gt") ||
		alEqual(top, "l.ge") ||
		alEqual(top, "l.ult") ||
		alEqual(top, "l.ule") ||
		alEqual(top, "l.ugt") ||
		alEqual(top, "l.uge")) {
		return xaBeWasmPushCmp(top, xaAirInstArgs(tr), invertP, fx, mc, acc)
	} else {
		r := xaBeWasmOp(condOp, 127, nil, fx, mc, acc)
		return alCons(func() any { if alTruthy(invertP) { return alCons(69, alHead(r)) }; return alHead(r) }(), alTail(r))
	}
}

// Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`.
func xaBeWasmEmitTree(ins any, want any, fx any, mc any, acc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	dt := xaBeWasmTyname(xaAirVDstType(d))
	res := xaBeWasmStrCase(
		op,
		"l.add"(xaBeWasmPushAlu(ins, 124, 106, fx, mc, acc)),
		"l.sub"(xaBeWasmPushAlu(ins, 125, 107, fx, mc, acc)),
		"l.mul"(xaBeWasmPushAlu(ins, 126, 108, fx, mc, acc)),
		"l.and"(xaBeWasmPushAlu(ins, 131, 113, fx, mc, acc)),
		"l.or"(xaBeWasmPushAlu(ins, 132, 114, fx, mc, acc)),
		"l.xor"(xaBeWasmPushAlu(ins, 133, 115, fx, mc, acc)),
		("l.eq"("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))(
			func() any {
				r := xaBeWasmPushCmp(op, args, nil, fx, mc, acc)
				return []any{alHead(r), alTail(r), 127}
			}(),
		),
		("l.shl"("l.shr", "l.sar"))(
			func() any {
				r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
				zm := xaBeWasmZmask(dt)
				a1 := func() any { if (alEqual(op, "l.shr") && (!(zm == nil))) { return func() any { if (zm == 4294967295) { return alCons(173, alCons(167, alHead(r0))) }; return alCons(131, xaObjWasmI64Const(zm, alHead(r0))) }() }; return alHead(r0) }()
				r1 := xaBeWasmOp(nth(1, args), 126, nil, fx, alTail(r0), a1)
				opc := func() any {
					if alEqual(op, "l.shl") {
						return 134
					} else if alEqual(op, "l.shr") {
						return 136
					} else {
						return 135
					}
				}()
				return []any{xaBeWasmWrap(dt, alCons(opc, alHead(r1))), alTail(r1), 126}
			}(),
		),
		("l.fadd"("l.fsub", "l.fmul", "l.fdiv"))(
			func() any {
				f32p := alEqual(dt, "f32")
				vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
				r := xaBeWasmOp2(args, vt, fx, mc, acc)
				opc := xaBeWasmStrCase(
					op,
					"l.fadd"(func() any { if alTruthy(f32p) { return 146 }; return 160 }()),
					"l.fsub"(func() any { if alTruthy(f32p) { return 147 }; return 161 }()),
					"l.fmul"(func() any { if alTruthy(f32p) { return 148 }; return 162 }()),
					else_(func() any { if alTruthy(f32p) { return 149 }; return 163 }()),
				)
				return []any{alCons(opc, alHead(r)), alTail(r), vt}
			}(),
		),
		("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(
			func() any {
				vt := xaBeWasmVt(dt)
				r := xaBeWasmOp(alHead(args), vt, nil, fx, mc, acc)
				return []any{alHead(r), alTail(r), vt}
			}(),
		),
		"l.fix.word"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return []any{
					func() any { if (!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") == nil)) { return alHead(r) }; return alCons(131, xaObjWasmI64Const(-8, alHead(r))) }(),
					alTail(r),
					126,
				}
			}(),
		),
		"l.tag"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return []any{alCons(124, xaObjWasmI64Const(xaAirVOpArg1(nth(1, args)), alHead(r))), alTail(r), 126}
			}(),
		),
		"l.addr"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return []any{alCons(131, xaObjWasmI64Const(-8, alHead(r))), alTail(r), 126}
			}(),
		),
		"l.select"(
			func() any {
				vt := xaBeWasmVt(dt)
				r0 := xaBeWasmOp(nth(1, args), vt, nil, fx, mc, acc)
				r1 := xaBeWasmOp(nth(2, args), vt, nil, fx, alTail(r0), alHead(r0))
				r2 := xaBeWasmOp(nth(0, args), 127, nil, fx, alTail(r1), alHead(r1))
				return []any{xaObjWasmSelect(alHead(r2)), alTail(r2), vt}
			}(),
		),
		"l.rotr32"(
			func() any {
				r0 := xaBeWasmOp(nth(0, args), 127, nil, fx, mc, acc)
				r1 := xaBeWasmOp(nth(1, args), 127, nil, fx, alTail(r0), alHead(r0))
				return []any{
					alCons(func() any { if alEqual(dt, "i32") { return 172 }; return 173 }(), alCons(120, alHead(r1))),
					alTail(r1),
					126,
				}
			}(),
		),
		"l.alloca"(
			func() any {
				off := alGet(alGet(fx, "alloca"), dn)
				return []any{
					func() any { if (off == 0) { return xaBeWasmAsm(acc, lget(alGet(fx, "tlow")), op(173)) }; return xaBeWasmAsm(acc, lget(alGet(fx, "tlow")), op(173), i64(off), op(124)) }(),
					mc,
					126,
				}
			}(),
		),
		"l.sym.addr"(
			func() any {
				lbl := alStr(xaAirVOpArg1(alHead(args)))
				fnm := xaBeWasmCodeLblName(lbl, mc)
				return []any{
					func() any { if (fnm == nil) { return xaBeWasmAddr64(lbl, 0, acc) }; return alCons([]any{alSym("tslot"), fnm}, acc) }(),
					mc,
					126,
				}
			}(),
		),
		"v.add"(
			"v.sub",
			"v.mul",
			"v.div",
			"v.min",
			"v.max",
			"v.and",
			"v.or",
			"v.xor",
			"v.cmpeq",
			"v.cmpgt",
		)(
			func() any {
				r := xaBeWasmPushVbin(ins, op, fx, mc, acc)
				return []any{alHead(r), alTail(r), 123}
			}(),
		),
		"v.sqrt"(
			func() any {
				r := xaBeWasmPushVsqrt(ins, fx, mc, acc)
				return []any{alHead(r), alTail(r), 123}
			}(),
		),
		else_(xaBeWasmPushUnary(ins, op, fx, mc, acc)),
	)
	return alCons(xaBeWasmConv(nth(2, res), want, nth(0, res)), nth(1, res))
}

// Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body.
// local
func xaBeWasmPeepCount(xs any, gc any, sc any, tc any) any {
	if (xs == nil) {
		return []any{gc, sc, tc}
	} else if pairp(alHead(xs)) {
		return xaBeWasmPeepCount(alTail(xs), gc, sc, tc)
	} else if (alHead(xs) == 32) {
		r := xaObjWasmPpUleb(alTail(xs), 0, 1)
		idx := alHead(r)
		c := alGet(gc, idx)
		return xaBeWasmPeepCount(
			alTail(r),
			alPut(gc, idx, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			sc,
			tc,
		)
	} else if (alHead(xs) == 33) {
		r := xaObjWasmPpUleb(alTail(xs), 0, 1)
		idx := alHead(r)
		c := alGet(sc, idx)
		return xaBeWasmPeepCount(
			alTail(r),
			gc,
			alPut(sc, idx, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			tc,
		)
	} else if (alHead(xs) == 34) {
		r := xaObjWasmPpUleb(alTail(xs), 0, 1)
		idx := alHead(r)
		c := alGet(tc, idx)
		return xaBeWasmPeepCount(
			alTail(r),
			gc,
			sc,
			alPut(tc, idx, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	} else {
		return xaBeWasmPeepCount(alHead(xaObjWasmPpCopyImm(alHead(xs), alTail(xs), nil)), gc, sc, tc)
	}
}

// Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees.
// local
func xaBeWasmPeepRw(xs any, np any, gc any, sc any, tc any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(alHead(xs)) {
		return xaBeWasmPeepRw(alTail(xs), np, gc, sc, tc, alCons(alHead(xs), acc))
	} else if (alHead(xs) == 33) {
		r1 := xaObjWasmPpUleb(alTail(xs), 0, 1)
		idx := alHead(r1)
		rest := alTail(r1)
		if ((idx >= np) &&
			alEqual(alGet(sc, idx), 1) &&
			alEqual(alGet(gc, idx), 1) &&
			(alGet(tc, idx) == nil) &&
			pairp(rest) &&
			(!pairp(alHead(rest))) &&
			(alHead(rest) == 32)) {
			r2 := xaObjWasmPpUleb(alTail(rest), 0, 1)
			if (alHead(r2) == idx) {
				return xaBeWasmPeepRw(alTail(r2), np, gc, sc, tc, acc)
			} else {
				cp := xaObjWasmPpCopyImm(33, alTail(xs), alCons(33, acc))
				return xaBeWasmPeepRw(alHead(cp), np, gc, sc, tc, alTail(cp))
			}
		} else {
			cp := xaObjWasmPpCopyImm(33, alTail(xs), alCons(33, acc))
			return xaBeWasmPeepRw(alHead(cp), np, gc, sc, tc, alTail(cp))
		}
	} else {
		cp := xaObjWasmPpCopyImm(alHead(xs), alTail(xs), alCons(alHead(xs), acc))
		return xaBeWasmPeepRw(alHead(cp), np, gc, sc, tc, alTail(cp))
	}
}

// Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body.
func xaBeWasmPeepSetget(body any, np any) any {
	cnt := xaBeWasmPeepCount(body, map[any]any{}, map[any]any{}, map[any]any{})
	return xaBeWasmPeepRw(body, np, nth(0, cnt), nth(1, cnt), nth(2, cnt), nil)
}

// Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls).
func xaBeWasmDietStubSpecs() any {
	return []any{
		[]any{"__wasm_pro_nat", []any{"i32"}, nil, []any{127}, nil},
		[]any{"__wasm_pro_nat_ng", []any{"i32"}, nil, []any{127}, nil},
		[]any{"__wasm_ld32", []any{"i64"}, []any{"i64"}, []any{126}, []any{126}},
		[]any{"__wasm_ld32_o", []any{"i64", "i64"}, []any{"i64"}, []any{126, 126}, []any{126}},
		[]any{"__wasm_st32", []any{"i64", "i64"}, nil, []any{126, 126}, nil},
		[]any{"__wasm_st32_o", []any{"i64", "i64", "i64"}, nil, []any{126, 126, 126}, nil},
		[]any{
			"__wasm_ld64_x8",
			[]any{"i64", "i64", "i64"},
			[]any{"i64"},
			[]any{126, 126, 126},
			[]any{126},
		},
		[]any{"__wasm_st64_x8", []any{"i64", "i64", "i64", "i64"}, nil, []any{126, 126, 126, 126}, nil},
		[]any{
			"__wasm_ld32_x4",
			[]any{"i64", "i64", "i64"},
			[]any{"i64"},
			[]any{126, 126, 126},
			[]any{126},
		},
		[]any{"__wasm_st32_x4", []any{"i64", "i64", "i64", "i64"}, nil, []any{126, 126, 126, 126}, nil},
		[]any{"__wasm_sdiv", []any{"i64", "i64"}, []any{"i64"}, []any{126, 126}, []any{126}},
		[]any{"__wasm_udiv", []any{"i64", "i64"}, []any{"i64"}, []any{126, 126}, []any{126}},
		[]any{"__wasm_srem", []any{"i64", "i64"}, []any{"i64"}, []any{126, 126}, []any{126}},
		[]any{"__wasm_urem", []any{"i64", "i64"}, []any{"i64"}, []any{126, 126}, []any{126}},
		[]any{"__wasm_f64_to_i64", []any{"f64"}, []any{"i64"}, []any{124}, []any{126}},
		[]any{"__wasm_memcpy", []any{"i64", "i64", "i64"}, nil, []any{126, 126, 126}, nil},
		[]any{"__wasm_memset", []any{"i64", "i32", "i64"}, nil, []any{126, 127, 126}, nil},
		[]any{"__wasm_chk32", []any{"i64"}, []any{"i32"}, []any{126}, []any{127}},
		[]any{"__wasm_chk32_off", []any{"i64", "i64"}, []any{"i32"}, []any{126, 126}, []any{127}},
	}
}

// Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
// local
func xaBeWasmProNatBody(ng any, mc any) any {
	lim := func() any { if alTruthy(ng) { return xaBeWasmShadowLo() }; return xaBeWasmShadowSoft() }()
	err := func() any { if alTruthy(ng) { return "rt_wasm_stack_trap" }; return "rt_sb_stack_err" }()
	return []any{
		[]any{126, 127},
		xaBeWasmAsm(
			nil,
			gget(xaBeWasmGSsp()),
			lget(0),
			op(173),
			op(125),
			ltee(1),
			i64(lim),
			op(83),
			trapIf(err, mc),
			gget(xaBeWasmGSsp()),
			op(167),
			i32(16),
			op(107),
			ltee(2),
			gget(xaBeWasmGFp()),
			mem(55, 3, 8),
			lget(2),
			i64(0),
			mem(55, 3, 0),
			lget(2),
			i32(8),
			op(106),
			op(173),
			gset(xaBeWasmGFp()),
			lget(1),
			gset(xaBeWasmGSsp()),
		),
	}
}

// Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`).
func xaBeWasmDietStubBody(nm any, mc any) any {
	return xaBeWasmStrCase(
		nm,
		"__wasm_pro_nat"(xaBeWasmProNatBody(nil, mc)),
		"__wasm_pro_nat_ng"(xaBeWasmProNatBody(true, mc)),
		"__wasm_ld32"([]any{nil, xaBeWasmAsm(nil, lget(0), callFn("__wasm_chk4", mc), mem(52, 2, 0))}),
		"__wasm_ld32_o"(
			[]any{
				nil,
				xaBeWasmAsm(nil, lget(0), lget(1), op(124), callFn("__wasm_chk4", mc), mem(52, 2, 0)),
			},
		),
		"__wasm_st32"([]any{nil, xaBeWasmAsm(nil, lget(0), callFn("__wasm_chk4", mc), lget(1), mem(62, 2, 0))}),
		"__wasm_st32_o"(
			[]any{
				nil,
				xaBeWasmAsm(nil, lget(0), lget(1), op(124), callFn("__wasm_chk4", mc), lget(2), mem(62, 2, 0)),
			},
		),
		"__wasm_ld64_x8"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(1),
					i64(3),
					op(134),
					op(124),
					lget(2),
					op(124),
					rcall(xaBeWasmFidx("__wasm_ld64", mc), mc),
				),
			},
		),
		"__wasm_st64_x8"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(1),
					i64(3),
					op(134),
					op(124),
					lget(2),
					op(124),
					lget(3),
					rcall(xaBeWasmFidx("__wasm_st64", mc), mc),
				),
			},
		),
		"__wasm_ld32_x4"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(1),
					i64(2),
					op(134),
					op(124),
					lget(2),
					op(124),
					rcall(xaBeWasmFidx("__wasm_ld32", mc), mc),
				),
			},
		),
		"__wasm_st32_x4"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(1),
					i64(2),
					op(134),
					op(124),
					lget(2),
					op(124),
					lget(3),
					rcall(xaBeWasmFidx("__wasm_st32", mc), mc),
				),
			},
		),
		"__wasm_udiv"(
			[]any{
				nil,
				xaBeWasmAsm(nil, lget(1), op(80), trapIf("rt_div_zero", mc), lget(0), lget(1), op(128)),
			},
		),
		"__wasm_urem"(
			[]any{
				nil,
				xaBeWasmAsm(nil, lget(1), op(80), trapIf("rt_div_zero", mc), lget(0), lget(1), op(130)),
			},
		),
		"__wasm_sdiv"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(1),
					op(80),
					trapIf("rt_div_zero", mc),
					lget(1),
					i64(-1),
					op(81),
					if_(126),
					i64(0),
					lget(0),
					op(125),
					else_(),
					lget(0),
					lget(1),
					op(127),
					end(),
				),
			},
		),
		"__wasm_srem"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(1),
					op(80),
					trapIf("rt_div_zero", mc),
					lget(1),
					i64(-1),
					op(81),
					if_(126),
					i64(0),
					else_(),
					lget(0),
					lget(1),
					op(129),
					end(),
				),
			},
		),
		"__wasm_f64_to_i64"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(0),
					op(97),
					lget(0),
					f64b(-4332462841530417152),
					op(102),
					op(113),
					lget(0),
					f64b(4890909195324358656),
					op(99),
					op(113),
					if_(126),
					lget(0),
					op(176),
					else_(),
					i64(-9223372036854775808),
					end(),
				),
			},
		),
		"__wasm_memcpy"(
			[]any{
				[]any{127, 127},
				xaBeWasmAsm(
					nil,
					lget(2),
					i64(0),
					op(85),
					if_(64),
					lget(2),
					gget(xaBeWasmGMemlim()),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(0),
					callFn("__wasm_chk1", mc),
					lset(3),
					lget(0),
					i64(4096),
					op(125),
					lget(2),
					op(124),
					gget(xaBeWasmGMemlim()),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(1),
					callFn("__wasm_chk1", mc),
					lset(4),
					lget(1),
					i64(4096),
					op(125),
					lget(2),
					op(124),
					gget(xaBeWasmGMemlim()),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(3),
					lget(4),
					lget(2),
					op(167),
					mcopy(),
					end(),
				),
			},
		),
		"__wasm_memset"(
			[]any{
				[]any{127},
				xaBeWasmAsm(
					nil,
					lget(2),
					i64(0),
					op(85),
					if_(64),
					lget(2),
					gget(xaBeWasmGMemlim()),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(0),
					callFn("__wasm_chk1", mc),
					lset(3),
					lget(0),
					i64(4096),
					op(125),
					lget(2),
					op(124),
					gget(xaBeWasmGMemlim()),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(3),
					lget(1),
					lget(2),
					op(167),
					mfill(),
					end(),
				),
			},
		),
		"__wasm_chk32"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					i64(4096),
					op(125),
					gget(xaBeWasmGLim(16)),
					i64(16),
					op(125),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(0),
					op(167),
				),
			},
		),
		"__wasm_chk32_off"(
			[]any{
				nil,
				xaBeWasmAsm(
					nil,
					lget(0),
					lget(1),
					op(125),
					gget(xaBeWasmGLim(16)),
					i64(16),
					op(125),
					op(86),
					trapIf("rt_wasm_oob_trap", mc),
					lget(0),
					op(167),
				),
			},
		),
		else_(func() any { panic(alCat("xa-be-wasm: no stub body for ", nm)) }()),
	)
}

// Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`.
func xaBeWasmDivremNorm(unsigned any, dt any, zm any, acc any) any {
	if (alTruthy(unsigned) && alTruthy(zm)) {
		if (zm == 4294967295) {
			return alCons(173, alCons(167, acc))
		} else {
			return alCons(131, xaObjWasmI64Const(zm, acc))
		}
	} else if ((!alTruthy(unsigned)) && alTruthy(zm)) {
		return xaBeWasmWrap(dt, acc)
	} else {
		return acc
	}
}

// Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub.
func xaBeWasmDivremDiet(ins any, kind any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	zm := xaBeWasmZmask(dt)
	unsigned := (alEqual(kind, "udiv") || alEqual(kind, "urem"))
	bop := nth(1, args)
	immK0 := func() any { if alEq(xaAirVOpTag(bop), alSym("imm-i")) { return xaAirVOpArg1(bop) }; return nil }()
	immK := func() any {
		if (!numberp(immK0)) {
			return nil
		} else if (alTruthy(unsigned) && alTruthy(zm)) {
			return alMod(immK0, (zm + 1))
		} else if alTruthy(unsigned) {
			return alMod(immK0, alBigInt("18446744073709551616"))
		} else {
			return xaBeWasmPconstWrap(immK0, dt)
		}
	}()
	safeImm := alAnd(
		numberp(immK),
		func() any {
			return alAnd(
				(!(immK == 0)),
				func() any {
					return alOr(unsigned, func() any { return (!(immK == -1)) })
				},
			)
		},
	)
	stubNm := alCat("__wasm_", kind)
	stubInfo := xaBeWasmFnInfo(stubNm, mc)
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
	a0 := xaBeWasmDivremNorm(unsigned, dt, zm, alHead(r0))
	if alTruthy(safeImm) {
		opc := xaBeWasmStrCase(kind, "sdiv"(127), "udiv"(128), "srem"(129), else_(130))
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			126,
			fx,
			xaBeWasmWrap(dt, alCons(opc, xaObjWasmI64Const(immK, a0))),
		), alTail(r0))
	} else if (!(stubInfo == nil)) {
		r1 := xaBeWasmOp(bop, 126, nil, fx, alTail(r0), a0)
		a1 := xaBeWasmDivremNorm(unsigned, dt, zm, alHead(r1))
		return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaBeWasmWrap(dt, xaObjWasmCall(nth(0, stubInfo), a1))), alTail(r1))
	} else {
		return xaBeWasmDivremFallback(ins, kind, fx, mc, acc)
	}
}

// Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4.
func xaBeWasmEmitLoadxDiet(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	scale := nth(2, rest)
	off := func() any { if (xaListLen(rest) >= 4) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	sk := func() any { if alEq(xaAirVOpTag(scale), alSym("imm-i")) { return xaAirVOpArg1(scale) }; return 0 }()
	x8Info := func() any { if ((sk == 8) && (xaBeWasmMemVt(mty) == 126) && (xaBeWasmMemWidth(mty) == 8)) { return xaBeWasmFnInfo("__wasm_ld64_x8", mc) }; return nil }()
	x4Info := func() any { if ((sk == 4) && alEqual(mty, "i32")) { return xaBeWasmFnInfo("__wasm_ld32_x4", mc) }; return nil }()
	stub := func() any { if (!(x8Info == nil)) { return x8Info }; return x4Info }()
	if (!(stub == nil)) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		r1 := xaBeWasmOp(nth(1, rest), 126, nil, fx, alTail(r0), alHead(r0))
		r2 := xaBeWasmOp(off, 126, nil, fx, alTail(r1), alHead(r1))
		return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaObjWasmCall(nth(0, stub), alHead(r2))), alTail(r2))
	} else {
		chkP := (!(xaBeWasmFnInfo("__wasm_chk8", mc) == nil))
		if alTruthy(chkP) {
			r := xaBeWasmAddrx(nth(0, rest), nth(1, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc)
			return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
		} else {
			r := xaBeWasmAddrxB(nth(0, rest), nth(1, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc)
			return alCons(xaBeWasmSet(
				xaAirVDstName(d),
				xaBeWasmMemVt(mty),
				fx,
				xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), alHead(r)),
			), alTail(r))
		}
	}
}

// Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`.
func xaBeWasmFcmpDiet(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	hasPred := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))
	p0 := func() any { if alTruthy(hasPred) { return stringDowncase(xaAirVOpArg1(alHead(args))) }; return "eq" }()
	pred := xaBeWasmStrCase(
		p0,
		"=="("eq"),
		"!="("une"),
		"<"("olt"),
		"<="("ole"),
		">"("ogt"),
		">="("oge"),
		else_(p0),
	)
	rem := func() any { if alTruthy(hasPred) { return alTail(args) }; return args }()
	f32p := (alEqual(xaBeWasmOpty(nth(0, rem), fx), "f32") || alEqual(xaBeWasmOpty(nth(1, rem), fx), "f32"))
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	o := func() any { if alTruthy(f32p) { return -6 }; return 0 }()
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	if (alEqual(pred, "eq") ||
		alEqual(pred, "oeq") ||
		alEqual(pred, "ne") ||
		alEqual(pred, "une") ||
		alEqual(pred, "lt") ||
		alEqual(pred, "olt") ||
		alEqual(pred, "gt") ||
		alEqual(pred, "ogt") ||
		alEqual(pred, "le") ||
		alEqual(pred, "ole") ||
		alEqual(pred, "ge") ||
		alEqual(pred, "oge") ||
		alEqual(pred, "ult") ||
		alEqual(pred, "ule") ||
		alEqual(pred, "ugt") ||
		alEqual(pred, "uge")) {
		r := xaBeWasmOp2(rem, vt, fx, mc, acc)
		a2 := xaBeWasmStrCase(
			pred,
			"eq"("oeq")(alCons((97 + o), alHead(r))),
			"ne"("une")(alCons((98 + o), alHead(r))),
			"lt"("olt")(alCons((99 + o), alHead(r))),
			"gt"("ogt")(alCons((100 + o), alHead(r))),
			"le"("ole")(alCons((101 + o), alHead(r))),
			"ge"("oge")(alCons((102 + o), alHead(r))),
			"ult"(alCons(69, alCons((102 + o), alHead(r)))),
			"ule"(alCons(69, alCons((100 + o), alHead(r)))),
			"ugt"(alCons(69, alCons((101 + o), alHead(r)))),
			else_(alCons(69, alCons((99 + o), alHead(r)))),
		)
		return alCons(xaBeWasmSet(dn, 127, fx, a2), alTail(r))
	} else if ((alEqual(pred, "ord") || alEqual(pred, "uno")) && alEqual(nth(0, rem), nth(1, rem))) {
		tf := func() any { if alTruthy(f32p) { return alGet(fx, "tg") }; return alGet(fx, "tf") }()
		r0 := xaBeWasmOp(nth(0, rem), vt, nil, fx, mc, acc)
		a1 := xaBeWasmAsm(
			alHead(r0),
			ltee(tf),
			lget(tf),
			cons((func() any { if alEqual(pred, "ord") { return 97 }; return 98 }() + o)),
		)
		return alCons(xaBeWasmSet(dn, 127, fx, a1), alTail(r0))
	} else {
		tf := func() any { if alTruthy(f32p) { return alGet(fx, "tg") }; return alGet(fx, "tf") }()
		tf2 := func() any { if alTruthy(f32p) { return alGet(fx, "tg2") }; return alGet(fx, "tf2") }()
		r0 := xaBeWasmOp(nth(0, rem), vt, nil, fx, mc, acc)
		a0 := xaObjWasmLocalSet(tf, alHead(r0))
		r1 := xaBeWasmOp(nth(1, rem), vt, nil, fx, alTail(r0), a0)
		a1 := xaObjWasmLocalSet(tf2, alHead(r1))
		ord := xaBeWasmAsm(
			nil,
			lget(tf),
			lget(tf),
			cons((97 + o)),
			lget(tf2),
			lget(tf2),
			cons((97 + o)),
			cons(113),
		)
		one := xaBeWasmAsm(
			nil,
			lget(tf),
			lget(tf2),
			cons((99 + o)),
			lget(tf),
			lget(tf2),
			cons((100 + o)),
			cons(114),
		)
		a2 := xaBeWasmStrCase(
			pred,
			"ord"(xaBeWasmAccAppend(ord, a1)),
			"uno"(xaBeWasmAccAppend(alCons(69, ord), a1)),
			"one"(xaBeWasmAccAppend(one, a1)),
			"ueq"(xaBeWasmAccAppend(alCons(69, one), a1)),
			else_(func() any { panic(alCat("unsupported on wasm32: fcmp predicate ", pred)) }()),
		)
		return alCons(xaBeWasmSet(dn, 127, fx, a2), alTail(r1))
	}
}

// Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4.
func xaBeWasmEmitStorexDiet(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	n := xaListLen(rest)
	vop := nth(alWrap((n - 1)), rest)
	scale := nth(2, rest)
	off := func() any { if (n >= 5) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx) }; return ty }()
	sk := func() any { if alEq(xaAirVOpTag(scale), alSym("imm-i")) { return xaAirVOpArg1(scale) }; return 0 }()
	x8Info := func() any { if ((sk == 8) && (xaBeWasmMemVt(mty) == 126) && (xaBeWasmMemWidth(mty) == 8)) { return xaBeWasmFnInfo("__wasm_st64_x8", mc) }; return nil }()
	x4Info := func() any { if ((sk == 4) && alEqual(mty, "i32")) { return xaBeWasmFnInfo("__wasm_st32_x4", mc) }; return nil }()
	stub := func() any { if (!(x8Info == nil)) { return x8Info }; return x4Info }()
	if (!(stub == nil)) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		r1 := xaBeWasmOp(nth(1, rest), 126, nil, fx, alTail(r0), alHead(r0))
		r2 := xaBeWasmOp(off, 126, nil, fx, alTail(r1), alHead(r1))
		r3 := xaBeWasmOp(vop, 126, nil, fx, alTail(r2), alHead(r2))
		return alCons(xaObjWasmCall(nth(0, stub), alHead(r3)), alTail(r3))
	} else {
		chkP := (!(xaBeWasmFnInfo("__wasm_chk8", mc) == nil))
		if alTruthy(chkP) {
			r0 := xaBeWasmAddrx(nth(0, rest), nth(1, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc)
			r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx, alTail(r0), alHead(r0))
			return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
		} else {
			r0 := xaBeWasmAddrxB(nth(0, rest), nth(1, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc)
			r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx, alTail(r0), alHead(r0))
			return alCons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), alHead(r1)), alTail(r1))
		}
	}
}

// True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting.
// local
func xaBeWasmW256InstOkP(ins any, valtbl any, mc any) any {
	op := alStr(xaAirInstOp(ins))
	ds := xaAirInstDsts(ins)
	d0 := func() any { if pairp(ds) { return alHead(ds) }; return nil }()
	dty := func() any { if (d0 == nil) { return nil }; return xaAirVDstType(d0) }()
	hasW := alOr(xaBeA64VWideTyP(dty), func() any { return xaBeA64VWideOpsP(xaAirInstArgs(ins), valtbl) })
	if (!alTruthy(hasW)) {
		return true
	} else if (alEqual(op, "v.div") || alEqual(op, "v.sqrt")) {
		return alAnd(pairp(dty), func() any { return xaBeWasmVflP(alStr(nth(1, dty))) })
	} else if alEqual(op, "v.fma") {
		if (pairp(dty) && alTruthy(xaBeWasmVflP(alStr(nth(1, dty))))) {
			return (!(xaBeWasmFnInfo(xaBeWasmFmaHelper(alEqual(alStr(nth(1, dty)), "f32"), nil), mc) == nil))
		} else {
			return true
		}
	} else {
		return true
	}
}

// Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block.
// local
func xaBeWasmW256InstsOkP(insts any, i any, n any, valtbl any, mc any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xaBeWasmW256InstOkP(xaAirVInstAt(insts, i), valtbl, mc)) {
		return xaBeWasmW256InstsOkP(insts, alWrap((i + 1)), n, valtbl, mc)
	} else {
		return nil
	}
}

// Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization.
// local
func xaBeWasmW256BlksOkP(blks any, b any, nb any, valtbl any, mc any) any {
	if (b >= nb) {
		return true
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, b))
		if alTruthy(xaBeWasmW256InstsOkP(insts, 0, xaAirVNinsts(insts), valtbl, mc)) {
			return xaBeWasmW256BlksOkP(blks, alWrap((b + 1)), nb, valtbl, mc)
		} else {
			return nil
		}
	}
}

// Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
// failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
func xaBeWasmW256Fn(fn any, mc any) any {
	if (!alTruthy(xaAirOptLvAvx2P(fn))) {
		return fn
	} else {
		blks := xaAirFnBlocks(fn)
		if alTruthy(xaBeWasmW256BlksOkP(blks, 0, xaAirVNblks(blks), xaAirFnValtbl(fn), mc)) {
			return xaBeA64NeonW256Fn(fn)
		} else {
			return xaAirOptLvAvx2StripFn(fn)
		}
	}
}

// True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching.
// local
func xaBeWasmVpairI64OpP(op any, lvt any) any {
	tg := xaAirVOpTag(op)
	return alOr(
		alEq(tg, alSym("imm-i")),
		func() any {
			return alAnd(
				alEq(tg, alSym("var")),
				func() any {
					return func() any {
						v := alGet(lvt, xaAirVOpArg1(op))
						return ((v == nil) || (v == 126))
					}()
				},
			)
		},
	)
}

// Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`).
// local
func xaBeWasmVpairBlkAdd16(insts any, i any, n any, lvt any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		m1 := func() any {
			if (alEqual(op, "l.add") &&
				pairp(ds) &&
				(alTail(ds) == nil) &&
				alEqual(xaBeWasmTyname(xaAirVDstType(alHead(ds))), "i64") &&
				pairp(args) &&
				pairp(alTail(args))) {
				a0 := nth(0, args)
				a1 := nth(1, args)
				dn := xaAirVDstName(alHead(ds))
				if (alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
					(xaAirVOpArg1(a1) == 16) &&
					alTruthy(xaBeWasmVpairI64OpP(a0, lvt))) {
					return alPut(m, dn, a0)
				} else if (alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
					(xaAirVOpArg1(a0) == 16) &&
					alTruthy(xaBeWasmVpairI64OpP(a1, lvt))) {
					return alPut(m, dn, a1)
				} else {
					return m
				}
			} else {
				return m
			}
		}()
		return xaBeWasmVpairBlkAdd16(insts, alWrap((i + 1)), n, lvt, m1)
	}
}

// True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition.
// local
func xaBeWasmVpairOff16P(off0 any, off1 any, add16 any) any {
	if (alEq(xaAirVOpTag(off0), alSym("imm-i")) && alEq(xaAirVOpTag(off1), alSym("imm-i"))) {
		k0 := xaAirVOpArg1(off0)
		k1 := xaAirVOpArg1(off1)
		return ((k0 >= -9223372036854775808) && (k0 <= 9223372036854775791) && (k1 == (k0 + 16)))
	} else if alEq(xaAirVOpTag(off1), alSym("var")) {
		src := alGet(add16, xaAirVOpArg1(off1))
		return ((!(src == nil)) && alEqual(src, off0))
	} else {
		return nil
	}
}

// True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair.
// local
func xaBeWasmVpairMatchP(ins0 any, ins1 any, add16 any, valtbl any) any {
	op0 := alStr(xaAirInstOp(ins0))
	op1 := alStr(xaAirInstOp(ins1))
	a0 := xaAirInstArgs(ins0)
	a1 := xaAirInstArgs(ins1)
	if (alEqual(op0, "v.load") && alEqual(op1, "v.load")) {
		d0 := alHead(xaAirInstDsts(ins0))
		d1 := alHead(xaAirInstDsts(ins1))
		return alAnd(
			alEqual(nth(1, a0), nth(1, a1)),
			func() any {
				return alAnd(
					xaBeWasmVpairOff16P(nth(2, a0), nth(2, a1), add16),
					func() any {
						return alAnd(
							xaBeWasmV128TyP(xaAirVDstType(d0)),
							func() any {
								return alAnd(
									xaBeWasmV128TyP(xaAirVDstType(d1)),
									func() any {
										return (!(alEqual(xaAirVDstName(d0), xaAirVDstName(d1))))
									},
								)
							},
						)
					},
				)
			},
		)
	} else if (alEqual(op0, "v.store") && alEqual(op1, "v.store")) {
		return alAnd(
			alEqual(nth(1, a0), nth(1, a1)),
			func() any {
				return alAnd(
					xaBeWasmVpairOff16P(nth(2, a0), nth(2, a1), add16),
					func() any {
						return alAnd(
							xaBeWasmV128TyP(xaAirVOpType(nth(3, a0), valtbl)),
							func() any {
								return xaBeWasmV128TyP(xaAirVOpType(nth(3, a1), valtbl))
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

// Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses.
// local
func xaBeWasmVpairScanInsts(insts any, i any, n any, bi any, add16 any, valtbl any, ppos any, fused any) any {
	if (i >= n) {
		return alCons(ppos, fused)
	} else if ((alWrap((i + 1)) < n) &&
		alTruthy(xaBeWasmVpairMatchP(xaAirVInstAt(insts, i), xaAirVInstAt(insts, alWrap((i + 1))), add16, valtbl))) {
		off1 := nth(2, xaAirInstArgs(xaAirVInstAt(insts, alWrap((i + 1)))))
		v1 := func() any { if alEq(xaAirVOpTag(off1), alSym("var")) { return xaAirVOpArg1(off1) }; return nil }()
		fused1 := func() any {
			if ((!(v1 == nil)) && (!(alGet(add16, v1) == nil))) {
				c := alGet(fused, v1)
				return alPut(fused, v1, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }())
			} else {
				return fused
			}
		}()
		return xaBeWasmVpairScanInsts(
			insts,
			alWrap((i + 2)),
			n,
			bi,
			add16,
			valtbl,
			alPut(ppos, alWrap((alWrap((bi * 4294967296)) + i)), true),
			fused1,
		)
	} else {
		return xaBeWasmVpairScanInsts(insts, alWrap((i + 1)), n, bi, add16, valtbl, ppos, fused)
	}
}

// Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`.
// local
func xaBeWasmVpairScanBlks(blks any, bi any, nb any, lvt any, valtbl any, ppos any, fused any) any {
	if (bi >= nb) {
		return alCons(ppos, fused)
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		n := xaAirVNinsts(insts)
		add16 := xaBeWasmVpairBlkAdd16(insts, 0, n, lvt, map[any]any{})
		r := xaBeWasmVpairScanInsts(insts, 0, n, bi, add16, valtbl, ppos, fused)
		return xaBeWasmVpairScanBlks(blks, alWrap((bi + 1)), nb, lvt, valtbl, alHead(r), alTail(r))
	}
}

// Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses.
// local
func xaBeWasmVpairDead(ks any, fused any, uses any, srm any, slots any, dead any) any {
	if (ks == nil) {
		return dead
	} else {
		k := alHead(ks)
		ok := (alEqual(alGet(fused, k), alGet(uses, k)) && (alGet(srm, k) == nil) && (alGet(slots, k) == nil))
		return xaBeWasmVpairDead(
			alTail(ks),
			fused,
			uses,
			srm,
			slots,
			func() any { if alTruthy(ok) { return alPut(dead, k, true) }; return dead }(),
		)
	}
}

// Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`.
func xaBeWasmVpairPlan(blks any, nb any, lvt any, valtbl any, uses any, srm any, slots any) any {
	r := xaBeWasmVpairScanBlks(blks, 0, nb, lvt, valtbl, map[any]any{}, map[any]any{})
	fused := alTail(r)
	return alCons(alHead(r), xaBeWasmVpairDead(mapKeys(fused), fused, uses, srm, slots, map[any]any{}))
}

// Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets.
// local
func xaBeWasmVmemAddr32(base any, off any, fx any, mc any, acc any) any {
	k := func() any { if alEq(xaAirVOpTag(off), alSym("imm-i")) { return xaAirVOpArg1(off) }; return 0 }()
	ioff := xaBeWasmFnInfo("__wasm_chk32_off", mc)
	ichk := xaBeWasmFnInfo("__wasm_chk32", mc)
	if ((!(ioff == nil)) && (1 <= k) && (k <= 4080)) {
		r := xaBeWasmOp(base, 126, nil, fx, mc, acc)
		return []any{xaObjWasmCall(nth(0, ioff), xaObjWasmI64Const((4096 - k), alHead(r))), alTail(r), k}
	} else {
		r0 := xaBeWasmOp(base, 126, nil, fx, mc, acc)
		r1 := func() any {
			if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
				return r0
			} else {
				r := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
				return alCons(alCons(124, alHead(r)), alTail(r))
			}
		}()
		a := func() any { if (!(ichk == nil)) { return xaObjWasmCall(nth(0, ichk), alHead(r1)) }; return xaBeWasmChkAddr(32, fx, alTail(r1), alHead(r1)) }()
		return []any{a, alTail(r1), 0}
	}
}

// Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`.
func xaBeWasmEmitVpair(ins0 any, ins1 any, fx any, mc any, acc any) any {
	op := alStr(xaAirInstOp(ins0))
	a0 := xaAirInstArgs(ins0)
	a1 := xaAirInstArgs(ins1)
	ti := alGet(fx, "ti")
	r0 := xaBeWasmVmemAddr32(nth(1, a0), nth(2, a0), fx, mc, acc)
	mo := nth(2, r0)
	if alEqual(op, "v.load") {
		d0 := xaAirVDstName(alHead(xaAirInstDsts(ins0)))
		d1 := xaAirVDstName(alHead(xaAirInstDsts(ins1)))
		a := func() any {
			__th_1 := nth(0, r0)
			__th_2 := xaObjWasmLocalTee(ti, __th_1)
			__th_3 := xaBeWasmLoadTyO("vec", mo, __th_2)
			__th_4 := xaBeWasmSet(d0, 123, fx, __th_3)
			__th_5 := xaObjWasmLocalGet(ti, __th_4)
			__th_6 := xaBeWasmLoadTyO("vec", alWrap((mo + 16)), __th_5)
			return xaBeWasmSet(d1, 123, fx, __th_6)
		}()
		return alCons(a, nth(1, r0))
	} else {
		r1 := xaBeWasmOp(nth(3, a0), 123, nil, fx, nth(1, r0), xaObjWasmLocalTee(ti, nth(0, r0)))
		aSt0 := xaObjWasmLocalGet(ti, xaBeWasmStoreTyO("vec", mo, alHead(r1)))
		r2 := xaBeWasmOp(nth(3, a1), 123, nil, fx, alTail(r1), aSt0)
		return alCons(xaBeWasmStoreTyO("vec", alWrap((mo + 16)), alHead(r2)), alTail(r2))
	}
}

// True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`.
// local
func xaBeWasmNloopPredsOkP(ps any, h any, b any) any {
	if (ps == nil) {
		return true
	} else if ((alHead(ps) < h) || (alHead(ps) == b)) {
		return xaBeWasmNloopPredsOkP(alTail(ps), h, b)
	} else {
		return nil
	}
}

// Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`.
// local
func xaBeWasmNloopsScan(blks any, bidx any, preds any, h any, nb any, hdrs any, bodies any) any {
	if (alWrap((h + 1)) >= nb) {
		return alCons(hdrs, bodies)
	} else {
		b := alWrap((h + 1))
		bh := xaAirVBlkAt(blks, h)
		bb := xaAirVBlkAt(blks, b)
		th := xaAirBlkTerm(bh)
		tb := xaAirBlkTerm(bb)
		okT := alAnd(
			(!(th == nil)),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirTermOp(th)), "br"),
					func() any {
						return alAnd(
							(xaAirBlkParams(bb) == nil),
							func() any {
								return alAnd(
									(!(tb == nil)),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirTermOp(tb)), "jump"),
											func() any {
												return alAnd(
													(alGet(bidx, xaAirVOpArg1(alHead(xaAirTermArgs(tb)))) == h),
													func() any {
														return alAnd(
															alEqual(alGet(preds, b), []any{h}),
															func() any {
																return xaBeWasmNloopPredsOkP(alGet(preds, h), h, b)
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
		if (!alTruthy(okT)) {
			return xaBeWasmNloopsScan(blks, bidx, preds, alWrap((h + 1)), nb, hdrs, bodies)
		} else {
			targs := xaAirTermArgs(th)
			bt := nth(1, targs)
			bf := nth(2, targs)
			ti := alGet(bidx, xaAirVOpArg1(bt))
			fi := alGet(bidx, xaAirVOpArg1(bf))
			isT := ((ti == b) && (xaAirVOpArg2(bt) == nil) && ((fi < h) || (fi > b)))
			isF := ((fi == b) && (xaAirVOpArg2(bf) == nil) && ((ti < h) || (ti > b)))
			if (alTruthy(isT) || alTruthy(isF)) {
				return xaBeWasmNloopsScan(
					blks,
					bidx,
					preds,
					alWrap((h + 2)),
					nb,
					alPut(hdrs, h, alCons(b, isT)),
					alPut(bodies, b, h),
				)
			} else {
				return xaBeWasmNloopsScan(blks, bidx, preds, alWrap((h + 1)), nb, hdrs, bodies)
			}
		}
	}
}

// Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`.
func xaBeWasmNloops(blks any, infos any, bidx any, nb any) any {
	return xaBeWasmNloopsScan(
		blks,
		bidx,
		xaBeWasmSsyncPreds(infos, 0, nb, map[any]any{}),
		0,
		nb,
		map[any]any{},
		map[any]any{},
	)
}

// Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`.
func xaBeWasmEmitNloopBr(tm any, bi any, fx any, mc any, acc any) any {
	args := xaAirTermArgs(tm)
	c0 := nth(0, args)
	bt := nth(1, args)
	bf := nth(2, args)
	bodyIsT := alTail(alGet(alGet(fx, "nloop-hdr"), bi))
	ex := func() any { if alTruthy(bodyIsT) { return bf }; return bt }()
	j := xaBeWasmEdgeIdx(ex, fx)
	if ((j > bi) && (xaAirVOpArg2(ex) == nil)) {
		r0 := xaBeWasmPushBrCond(c0, bodyIsT, fx, mc, acc)
		return alCons(xaBeWasmBrif(ex, bi, 1, fx, alHead(r0)), alTail(r0))
	} else {
		r0 := xaBeWasmPushBrCond(c0, bodyIsT, fx, mc, acc)
		r1 := xaBeWasmEdge(ex, bi, 2, fx, alTail(r0), xaObjWasmIf(64, alHead(r0)))
		return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
	}
}

// Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`).
func xaBeWasmEmitNloopBack(tm any, h any, fx any, mc any, acc any) any {
	r := xaBeWasmEdgeCopy(alHead(xaAirTermArgs(tm)), h, fx, mc, acc)
	return alCons(xaObjWasmBr(0, alHead(r)), alTail(r))
}

// True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`.
// local
func xaBeWasmBytesHas4P(bs any, b0 any, b1 any, b2 any, b3 any) any {
	if ((bs == nil) ||
		(alTail(bs) == nil) ||
		(alTail(alTail(bs)) == nil) ||
		(alTail(alTail(alTail(bs))) == nil)) {
		return nil
	} else if (alEqual(nth(0, bs), b0) &&
		alEqual(nth(1, bs), b1) &&
		alEqual(nth(2, bs), b2) &&
		alEqual(nth(3, bs), b3)) {
		return true
	} else {
		return xaBeWasmBytesHas4P(alTail(bs), b0, b1, b2, b3)
	}
}

// True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`.
// local
func xaBeWasmBytesHas3P(bs any, b0 any, b1 any, b2 any) any {
	if ((bs == nil) || (alTail(bs) == nil) || (alTail(alTail(bs)) == nil)) {
		return nil
	} else if (alEqual(nth(0, bs), b0) && alEqual(nth(1, bs), b1) && alEqual(nth(2, bs), b2)) {
		return true
	} else {
		return xaBeWasmBytesHas3P(alTail(bs), b0, b1, b2)
	}
}

// Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission.
// local
func xaBeWasmF32DivsqrtSrc() any {
	return alCat("(air-module wasm_f32_ds\n", "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n", "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vs (vec f32 4)) (v.sqrt va))\n", "      (= (vr (vec f32 4)) (v.div vs vb))\n", "      (v.store (type (vec f32 4)) d (i 11) vr)\n", "      (ret d))))\n")
}

// Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`.
// local
func xaBeWasmW256StSrc() any {
	return alCat("(air-module wasm_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))))\n")
}

// Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip.
// local
func xaBeWasmW256BadSrc() any {
	return alCat("(air-module wasm_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))\n", "    (block done2 ((iy i64)) (ret a))))\n")
}

// Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt.
func xaBeWasmW256Selftest() any {
	infos := alPut(alPut(alPut(alPut(map[any]any{}, "rt_wasm_oob_trap", []any{0}), "__wasm_chk16", []any{1}), "__wasm_chk32", []any{2}), "__wasm_chk32_off", []any{3})
	mc := alPut(alPut(map[any]any{}, "nogc", map[any]any{}), "fns", infos)
	pr := xaAirParseStr(xaBeWasmW256StSrc())
	fn0 := func() any { if alTruthy(alHead(pr)) { return alHead(xaAirModFuncs(alTail(pr))) }; return nil }()
	fn1 := func() any { if (fn0 == nil) { return nil }; return xaBeWasmW256Fn(fn0, mc) }()
	rec := func() any { if (fn1 == nil) { return nil }; return alHead(xaBeWasmCompileFn(fn0, nil, nil, nil, mc)) }()
	body := func() any { if (rec == nil) { return nil }; return reverse(nth(4, rec)) }()
	hasLd16 := xaBeWasmBytesHas4P(body, 253, 0, 4, 16)
	hasSt16 := xaBeWasmBytesHas4P(body, 253, 11, 4, 16)
	hasNloop := xaBeWasmBytesHas3P(body, 12, 0, 11)
	bpr := xaAirParseStr(xaBeWasmW256BadSrc())
	bfn0 := func() any { if alTruthy(alHead(bpr)) { return alHead(xaAirModFuncs(alTail(bpr))) }; return nil }()
	bfn1 := func() any { if (bfn0 == nil) { return nil }; return xaBeWasmW256Fn(bfn0, mc) }()
	badOk := ((!(bfn1 == nil)) &&
		(!alTruthy(xaAirOptLvAvx2P(bfn1))) &&
		(alGet(xaAirFnBlkidx(bfn1), "h4") == nil))
	dpr := xaAirParseStr(xaBeWasmF32DivsqrtSrc())
	dfn0 := func() any { if alTruthy(alHead(dpr)) { return alHead(xaAirModFuncs(alTail(dpr))) }; return nil }()
	drec := func() any { if (dfn0 == nil) { return nil }; return alHead(xaBeWasmCompileFn(dfn0, nil, nil, nil, mc)) }()
	dbody := func() any { if (drec == nil) { return nil }; return reverse(nth(4, drec)) }()
	hasF32Sqrt := xaBeWasmBytesHas3P(dbody, 253, 227, 1)
	hasF32Div := xaBeWasmBytesHas3P(dbody, 253, 231, 1)
	ok := alAnd(
		(!(fn1 == nil)),
		func() any {
			return alAnd(
				(!alTruthy(xaAirOptLvAvx2P(fn1))),
				func() any {
					return alAnd(
						hasLd16,
						func() any {
							return alAnd(
								hasSt16,
								func() any {
									return alAnd(
										hasNloop,
										func() any {
											return alAnd(badOk, func() any { return alAnd(hasF32Sqrt, func() any { return hasF32Div }) })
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
	if alTruthy(ok) {
		return true
	} else {
		panic(alCat("wasm-w256 selftest: ", formatSexp(
	[]any{
		alSym("ld16"),
		hasLd16,
		alSym("st16"),
		hasSt16,
		alSym("nloop"),
		hasNloop,
		alSym("bad"),
		badOk,
		alSym("f32-sqrt"),
		hasF32Sqrt,
		alSym("f32-div"),
		hasF32Div,
	},
)))
	}
}

// CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`).
// !caps: !io
func xaBeWasmW256SelftestCli() any {
	xaBeWasmW256Selftest()
	print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt")
	return 0
}

