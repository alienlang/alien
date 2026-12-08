// [Alien pure view (go) | 21 fns, 0 structs | 2 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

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

