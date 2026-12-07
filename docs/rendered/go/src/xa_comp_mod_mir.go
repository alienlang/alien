// [Alien pure view (go) | 72 fns, 0 structs | 8 effectful]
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

// Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
// the reversed list of per-function instruction chunks.
func xaAirLeanCodeLoop(funcs any, fnLblMap any, dataMap any, cmod any, acc any) any {
	if (funcs == nil) {
		return acc
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, nil, true)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			newCmod := nth(1, payload)
			opt := xaPeepholeForMod(nth(0, payload), newCmod)
			return xaAirLeanCodeLoop(alTail(funcs), fnLblMap, dataMap, newCmod, alCons(xaNormInsts(opt), acc))
		}
	}
}

// Concatenate reversed per-function chunks into one forward instruction stream.
func xaAirLeanConcatRev(chunks any, acc any) any {
	if (chunks == nil) {
		return acc
	} else {
		return xaAirLeanConcatRev(alTail(chunks), xaAppendFast(alHead(chunks), acc))
	}
}

// Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
// `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
func xaAirLeanLabelSets(insts any, refs any, defs any) any {
	if (insts == nil) {
		return alCons(refs, defs)
	} else {
		ins := alHead(insts)
		if ((alHead(ins) == 0) && stringp(nth(1, ins))) {
			return xaAirLeanLabelSets(alTail(insts), refs, xaSbPut(nth(1, ins), true, defs))
		} else {
			return xaAirLeanLabelSets(alTail(insts), xaAirLeanStrOps(alTail(ins), refs), defs)
		}
	}
}

// Add the string operands of one instruction to the reference set.
func xaAirLeanStrOps(ops any, refs any) any {
	if (ops == nil) {
		return refs
	} else if stringp(alHead(ops)) {
		return xaAirLeanStrOps(alTail(ops), xaSbPut(alHead(ops), true, refs))
	} else {
		return xaAirLeanStrOps(alTail(ops), refs)
	}
}

// Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
// stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
func xaAirLeanSeedExt(names any, defs any, va any, tbl any) any {
	if (names == nil) {
		return tbl
	} else if alTruthy(xaSbHasP(alHead(names), defs)) {
		return xaAirLeanSeedExt(alTail(names), defs, va, tbl)
	} else {
		return xaAirLeanSeedExt(alTail(names), defs, alWrap((va + 16)), xaLblPut(alHead(names), va, tbl))
	}
}

// Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
// ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
// any opcode the model does not cover).
// !caps: (!jit !io !try)
func xaDumpAirLeanCore(forms any, o2 any) any {
	cmod0 := xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
	code := xaAirLeanConcatRev(xaAirLeanCodeLoop(lfuncs, fnLblMap, dataMap, cmod0b, nil), nil)
	sets := xaAirLeanLabelSets(code, map[any]any{}, map[any]any{})
	seed := xaAirLeanSeedExt(mapKeys(alHead(sets)), alTail(sets), 71303168, nil)
	rel := xaRelaxCodeChunk(code, xaElfCodeOff(), 4194304, seed)
	tbl := nth(1, rel)
	__th_1 := nil
	__th_2 := xaLeanCollectIrRaw(nth(2, rel), xaElfCodeOff(), 4194304, tbl, __th_1)
	__th_3 := reverse(__th_2)
	return xaLeanFormatLiveIr(__th_3)
}

// Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirLeanTo(forms any, outPath any) any {
	src := xaDumpAirLeanCore(forms, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirLeanO2To(forms any, outPath any) any {
	src := xaDumpAirLeanCore(forms, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Sequentially compile AIR-L functions with hoisted GC and no-heap-regs facts, peephole-optimize, and stream into `sst`.
// local
func xaAirCompileFnsTgtFactsLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any, target any, nogcFns any, nhrCtx any) any {
	if (funcs == nil) {
		return alCons(cmod, sst)
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithFactsNhr(
			afn,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
			target,
			nil,
			nogcFns,
			nhrCtx,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			opt := xaPeepholeForMod(irList, newCmod)
			nsst := xaStreamAddFnIr(opt, 4194304, sst)
			return xaAirCompileFnsTgtFactsLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				newCmod,
				fastRaP,
				nsst,
				target,
				nogcFns,
				nhrCtx,
			)
		}
	}
}

// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
func xaAirCompileFnsTgtLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any, target any) any {
	return xaAirCompileFnsTgtFactsLoop(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		sst,
		target,
		xaBeX64ComputeNogcFns(funcs),
		xaBeX64MkNhrCtx(funcs, target),
	)
}

// Sequentially compile AIR-L functions using the default x86-64 RA target.
func xaAirCompileFnsLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any) any {
	return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64())
}

// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
func xaAirParCompileChunkLoop(funcs any, fnLblMap any, dataMap any, mod any, fastRaP any, sst any, sdefs any, target any, nogcFns any, nhrCtx any) any {
	if (funcs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithFactsNhr(
			afn,
			fnLblMap,
			dataMap,
			mod,
			fastRaP,
			(!(xaCmodSandboxP(mod) == nil)),
			target,
			nil,
			nogcFns,
			nhrCtx,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(irList, newMod) }; return xaPeepholeO2(irList) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirParCompileChunkLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaParResetCode(newMod),
				fastRaP,
				nsst,
				nsdefs,
				target,
				nogcFns,
				nhrCtx,
			)
		}
	}
}

// Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
func xaAirParCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	facts := nth(6, task)
	nogcFns := func() any { if pairp(facts) { return alHead(facts) }; return nil }()
	nhrCtx := func() any { if pairp(facts) { return alTail(facts) }; return alSym("local") }()
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	target := xaAirRaTargetX64()
	res := xaAirParCompileChunkLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		fastRaP,
		xaStreamNew(0, nil),
		nil,
		target,
		nogcFns,
		nhrCtx,
	)
	mf := alHead(res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
}

// Deterministic round-robin bucket distributor for balanced parallel compilation chunks
func xaAirRrDealLoop(items any, k any, nworkers any, bmap any) any {
	if (items == nil) {
		return bmap
	} else {
		cur := xaSbGetVal(k, bmap)
		nbmap := xaSbPut(k, alCons(alHead(items), cur), bmap)
		nk := alWrap((k + 1))
		nk2 := func() any { if (nk >= nworkers) { return 0 }; return nk }()
		return xaAirRrDealLoop(alTail(items), nk2, nworkers, nbmap)
	}
}

// Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
func xaAirRrBuildChunksLoop(bmap any, k any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{(id0 + ((k + 1) * idStep)), reverse(xaSbGetVal(k, bmap)), a1, a2, a3, a4, a5}
		return xaAirRrBuildChunksLoop(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
func xaAirSplitChunksRr(items any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any) any {
	bmap := xaAirRrDealLoop(items, 0, nworkers, map[any]any{})
	return xaAirRrBuildChunksLoop(bmap, 0, nworkers, id0, idStep, a1, a2, a3, a4, a5, nil)
}

// Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
func xaAirStripCmodWorker(cmodp any, prof any) any {
	if (prof == nil) {
		m1 := xaCmodUpd(cmodp, _funs, nil, _tops, nil)
		if (xaCmodTyptbl(m1) == nil) {
			return m1
		} else {
			return xaCmodSetTyptbl(m1, nil)
		}
	} else {
		return cmodp
	}
}

// Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
func xaAirParCompileFns(funcs any, modData any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst0 any) any {
	nAirFns := xaListLen(funcs)
	if ((nAirFns >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaCmodPreregQuoteDm(dataMap, xaAirPreinternDataLoop(modData, cmod))
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		tgt0 := xaAirRaTargetX64()
		facts := alCons(xaBeX64ComputeNogcFns(funcs), xaBeX64MkNhrCtx(funcs, tgt0))
		tasks := xaAirSplitChunksRr(funcs, nworkers, id0, 10000000, cmodw, fnLblMap, dataMap, fastRaP, facts)
		resVec := pmapVec(xaAirParCompileChunk, tasks)
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		return xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
			xaCmodXcmcold(cmodp),
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
			true,
		)
	} else {
		return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0)
	}
}

// Compile one native runtime routine on the live path, keeping the module data it emits. It compiles against an empty
// data list, then stacks its items on `mod`'s, so FP pool reuse stays routine-local and matches its runtime template.
func xaAirParRtCompileOne(form any, targetS any, sigs any, fnLblMap any, dataMap any, mod any, target any) any {
	afn := xaAirRtLowerRoutineSigs(form, targetS, sigs)
	oldData := xaCmodXcmdata(mod)
	res := xaBeX64CompileFnWithTgt(
		afn,
		fnLblMap,
		dataMap,
		xaCmodUpd(mod, _data, nil),
		nil,
		(!(xaCmodSandboxP(mod) == nil)),
		target,
	)
	if alTruthy(xaAirErrP(res)) {
		panic(alTail(res))
	} else {
		payload := alTail(res)
		fnMod := nth(1, payload)
		newMod := xaCmodUpd(fnMod, _data, xaAppendFast(xaCmodXcmdata(fnMod), oldData))
		ir := alHead(payload)
		opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(ir, newMod) }; return xaPeepholeO2(ir) }()
		return []any{opt, xaParResetCode(newMod), afn}
	}
}

// Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
// has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
// boundary, so a single template layout reproduces the live bytes at any chunk position.
func xaAirParRtLowerCompileLoop(rforms any, targetS any, sigs any, bcloTbl any, fnLblMap any, dataMap any, mod any, sst any, sdefs any, target any, bacc any, tmpl any) any {
	if (rforms == nil) {
		return []any{mod, sst, sdefs, reverse(bacc)}
	} else {
		form := alHead(rforms)
		start := xaAirM4bTmplFind(tmpl, xaAirRtRoutineName(form), mod)
		if (start == nil) {
			res := xaAirParRtCompileOne(form, targetS, sigs, fnLblMap, dataMap, mod, target)
			opt := alHead(res)
			sst1 := func() any { if alTruthy(xaAirM4bTmplAlignP(opt)) { return xaAirM4bTmplAlign(sst) }; return sst }()
			nsst := xaStreamAddFnIr(opt, 0, sst1)
			nsdefs := xaParCollectStrDefs(opt, nth(1, nsst), sdefs)
			nbacc := func() any { if (bcloTbl == nil) { return bacc }; return alCons(xaAirRtFnBcloList(nth(2, res), bcloTbl), bacc) }()
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				nth(1, res),
				nsst,
				nsdefs,
				target,
				nbacc,
				tmpl,
			)
		} else {
			res := xaAirM4bTmplLink(tmpl, start, mod, sst, sdefs)
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				alHead(res),
				nth(1, res),
				nth(2, res),
				target,
				func() any { if (bcloTbl == nil) { return bacc }; return alCons(nth(3, res), bacc) }(),
				tmpl,
			)
		}
	}
}

// Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
// record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
func xaAirParRtLowerCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkRforms := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	sigs := nth(5, task)
	opts := nth(6, task)
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	target := xaAirRaTargetX64()
	res := xaAirParRtLowerCompileLoop(
		chunkRforms,
		nth(0, opts),
		sigs,
		nth(1, opts),
		fnLblMap,
		dataMap,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		nil,
		nth(2, opts),
	)
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		nth(3, res),
	}
}

// Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
func xaAirRrUnchunkLoop(cvecs any, j any, n any, nworkers any, acc any) any {
	if (j >= n) {
		return reverse(acc)
	} else {
		return xaAirRrUnchunkLoop(
			cvecs,
			alWrap((j + 1)),
			n,
			nworkers,
			alCons(alAt(alAt(cvecs, alMod(j, nworkers)), alDiv(j, nworkers)), acc),
		)
	}
}

// Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
func xaAirRrChunkVecsLoop(resVec any, idx any, acc any) any {
	if (idx >= alLen(resVec)) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRrChunkVecsLoop(
			resVec,
			alWrap((idx + 1)),
			alCons(xaAirListToVec(nth(11, alAt(resVec, idx))), acc),
		)
	}
}

// Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
func xaCompTmplSkipToSp(s any, i any, end any) any {
	if ((i >= end) || (alAt(s, i) == 32)) {
		return i
	} else {
		return xaCompTmplSkipToSp(s, alWrap((i + 1)), end)
	}
}

// Split line 0 of the template table into a label dictionary vector using inline byte scanning.
func xaCompTmplWords(s any, i any, end any, acc any) any {
	if (i >= end) {
		return xaAirListToVec(reverse(acc))
	} else {
		j := xaCompTmplSkipToSp(s, i, end)
		return xaCompTmplWords(s, alWrap((j + 1)), end, alCons(alSub(s, i, j), acc))
	}
}

// Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
func xaCompTmplRunTail(lut any, s any, i any, j any, acc any) any {
	nc := alWrap((j - i))
	if (nc == 0) {
		return alCons(0, acc)
	} else {
		nb := alShr(alWrap((nc * 3)), 2)
		w := xaAirM4bTmplWpart(lut, s, i, j, 0, 0)
		if ((nb == alShr(alWrap((alWrap((nc - 1)) * 3)), 2)) || (w >= alWrap(alShl(1, alWrap((nb * 8)))))) {
			return xaAirM4bTmplCorrupt()
		} else {
			return alCons(nb, alCons((alWrap(alShl(nb, 56)) | w), acc))
		}
	}
}

// Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
func xaCompTmplRunDirect(lut any, s any, i any, end any, pos any, acc any) any {
	if (alWrap((i + 8)) <= end) {
		v0 := alAt(lut, alAt(s, i))
		v1 := alAt(lut, alAt(s, alWrap((i + 1))))
		v2 := alAt(lut, alAt(s, alWrap((i + 2))))
		v3 := alAt(lut, alAt(s, alWrap((i + 3))))
		v4 := alAt(lut, alAt(s, alWrap((i + 4))))
		v5 := alAt(lut, alAt(s, alWrap((i + 5))))
		v6 := alAt(lut, alAt(s, alWrap((i + 6))))
		v7 := alAt(lut, alAt(s, alWrap((i + 7))))
		if ((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63) {
			w := (432345564227567616 | (v0 | (alWrap(alShl(v1, 6)) | (alWrap(alShl(v2, 12)) | (alWrap(alShl(v3, 18)) | (alWrap(alShl(v4, 24)) | (alWrap(alShl(v5, 30)) | (alWrap(alShl(v6, 36)) | alWrap(alShl(v7, 42))))))))))
			return xaCompTmplRunDirect(lut, s, alWrap((i + 8)), end, alWrap((pos + 6)), alCons(w, acc))
		} else {
			j := xaCompTmplSkipToSp(s, i, alWrap((i + 8)))
			rt := xaCompTmplRunTail(lut, s, i, j, acc)
			return []any{alWrap((j + 1)), alWrap((pos + alHead(rt))), alTail(rt)}
		}
	} else {
		j := xaCompTmplSkipToSp(s, i, end)
		rt := xaCompTmplRunTail(lut, s, i, j, acc)
		return []any{alWrap((j + 1)), alWrap((pos + alHead(rt))), alTail(rt)}
	}
}

// Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
func xaCompTmplPieces(lut any, s any, i any, end any, acc any) any {
	if (i >= end) {
		return xaAirListToVec(reverse(acc))
	} else {
		r := xaCompTmplRunDirect(lut, s, i, end, 0, nil)
		return xaCompTmplPieces(lut, s, nth(0, r), end, alCons(alCons(nth(1, r), reverse(nth(2, r))), acc))
	}
}

// Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
func xaCompTmplShard(lut any, text any, shard any, o1 any, o2 any) any {
	n := alLen(text)
	if (n == 0) {
		return []any{[]any{text, []any{}, []any{}, -1}, o1, o2}
	} else {
		e1 := stringFind(text, "\n", 0)
		e2 := func() any { if (e1 < 0) { return -1 }; return stringFind(text, "\n", alWrap((e1 + 1))) }()
		if ((e2 < 0) || (!(alAt(text, alWrap((n - 1))) == 10))) {
			return xaAirM4bTmplCorrupt()
		} else {
			lk := xaAirM4bTmplLinkAt(text, alWrap((e2 + 1)), n)
			r0 := func() any { if (lk < 0) { return alWrap((e2 + 1)) }; return alWrap((stringFind(text, "\n", lk) + 1)) }()
			dict := xaCompTmplWords(text, 0, e1, nil)
			recs := xaAirM4bTmplRecords(lut, text, r0, n, dict, shard, o1, o2)
			return []any{
				[]any{text, dict, xaCompTmplPieces(lut, text, alWrap((e1 + 1)), e2, nil), lk},
				alHead(recs),
				alTail(recs),
			}
		}
	}
}

// Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
func xaCompTmplIndexLoop(lut any, texts any, shard any, subs any, o1 any, o2 any) any {
	if (texts == nil) {
		return []any{xaAirListToVec(reverse(subs)), nil, nil, o1, lut, o2}
	} else if (shard >= xaAirM4bTmplMaxShards()) {
		return xaAirM4bTmplCorrupt()
	} else {
		r := xaCompTmplShard(lut, alHead(texts), shard, o1, o2)
		return xaCompTmplIndexLoop(
			lut,
			alTail(texts),
			alWrap((shard + 1)),
			alCons(alHead(r), subs),
			nth(1, r),
			nth(2, r),
		)
	}
}

// Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
func xaCompTmplIndex(texts any) any {
	return xaCompTmplIndexLoop(xaAirM4bTmplLut(255, nil), texts, 0, nil, map[any]any{}, map[any]any{})
}

// Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
func xaCompTmplDefs(lut any, s any, i any, end any, dict any, labels any, pos any, sdefs any) any {
	if ((i >= end) || (!(alAt(s, i) == 33))) {
		return alCons(i, sdefs)
	} else if (alWrap((i + 3)) > end) {
		return xaAirM4bTmplCorrupt()
	} else {
		j := xaCompTmplSkipToSp(s, alWrap((i + 3)), end)
		g := alAt(dict, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
		label := func() any {
			if (labels == nil) {
				return g
			} else {
				h := xaSbGetVal(g, labels)
				if (h == nil) {
					return g
				} else {
					return h
				}
			}
		}()
		addr := alWrap((pos + xaAirM4bTmplNum(s, alWrap((i + 3)), j)))
		return xaCompTmplDefs(
			lut,
			s,
			alWrap((j + 1)),
			end,
			dict,
			labels,
			pos,
			alCons(alCons(label, addr), sdefs),
		)
	}
}

// Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
func xaCompTmplCode(lut any, s any, i any, end any, sdict any, pieces any, pos any, labels any, acc any) any {
	if (i >= end) {
		return alCons(pos, acc)
	} else {
		c := alAt(s, i)
		if (c == 64) {
			j := alWrap((i + 3))
			if ((j <= end) && ((j == end) || (alAt(s, j) == 32))) {
				g := alAt(sdict, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
				label := func() any {
					if (labels == nil) {
						return g
					} else {
						h := xaSbGetVal(g, labels)
						if (h == nil) {
							return g
						} else {
							return h
						}
					}
				}()
				next := alWrap((pos + 4))
				return xaCompTmplCode(
					lut,
					s,
					alWrap((j + 1)),
					end,
					sdict,
					pieces,
					next,
					labels,
					alCons(alCons(label, next), acc),
				)
			} else {
				return xaAirM4bTmplCorrupt()
			}
		} else if (c == 35) {
			j := alWrap((i + 3))
			if ((j <= end) && ((j == end) || (alAt(s, j) == 32))) {
				piece := alAt(pieces, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
				return xaCompTmplCode(
					lut,
					s,
					alWrap((j + 1)),
					end,
					sdict,
					pieces,
					alWrap((pos + alHead(piece))),
					labels,
					xaRevPrepend(alTail(piece), acc),
				)
			} else {
				return xaAirM4bTmplCorrupt()
			}
		} else {
			r := xaCompTmplRunDirect(lut, s, i, end, pos, acc)
			return xaCompTmplCode(lut, s, nth(0, r), end, sdict, pieces, nth(1, r), labels, nth(2, r))
		}
	}
}

// Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
func xaCompTmplLinkFast(index any, start any, curId any, mod any, pos any, acc any, sdefs any) any {
	sub := alAt(alAt(index, 0), (start & 15))
	s := alAt(sub, 0)
	dict := alAt(sub, 1)
	pieces := alAt(sub, 2)
	lut := alAt(index, 4)
	off := alShr(start, 4)
	end := stringFind(s, "\n", off)
	h := alWrap((off + 3))
	hend := xaCompTmplSkipToSp(s, h, end)
	kind := alAt(s, h)
	i0 := xaAirM4bTmplSkipDeps(s, alWrap((hend + 1)), end)
	c0 := func() any { if (i0 < end) { return alAt(s, i0) }; return 0 }()
	hasEv := ((c0 == 36) || (c0 == 39) || (c0 == 38))
	ev := func() any { if alTruthy(hasEv) { return xaAirM4bTmplEvents(lut, s, i0, end, dict, 1, xaAirM4bCmodSetId(mod, curId), nil) }; return nil }()
	i1 := func() any { if alTruthy(hasEv) { return alHead(ev) }; return i0 }()
	m0 := func() any { if alTruthy(hasEv) { return nth(1, ev) }; return mod }()
	id1 := func() any { if alTruthy(hasEv) { return xaCmodXcmid(m0) }; return curId }()
	labels := func() any { if alTruthy(hasEv) { return nth(2, ev) }; return nil }()
	nextId := func() any { if alTruthy(hasEv) { return nth(3, ev) }; return 1 }()
	hasBc := ((i1 < end) && (alAt(s, i1) == 37))
	bc := func() any { if alTruthy(hasBc) { return xaAirM4bTmplBclos(lut, s, i1, end, dict, nil) }; return nil }()
	i2 := func() any { if alTruthy(hasBc) { return alHead(bc) }; return i1 }()
	bclos := func() any { if alTruthy(hasBc) { return alTail(bc) }; return nil }()
	pad := func() any {
		if (kind == 65) {
			return xaAlign16Pad(pos)
		} else if (kind == 85) {
			return 0
		} else {
			return xaAirM4bTmplCorrupt()
		}
	}()
	pos1 := alWrap((pos + pad))
	acc1 := func() any { if (pad == 0) { return acc }; return xaPushNopsRaw(pad, acc) }()
	df := xaCompTmplDefs(lut, s, i2, end, dict, labels, pos1, sdefs)
	i3 := alHead(df)
	hasDt := ((i3 < end) && (alAt(s, i3) == 46))
	dt := func() any { if alTruthy(hasDt) { return xaAirM4bTmplData(lut, s, i3, end, dict, labels, m0) }; return nil }()
	i4 := func() any { if alTruthy(hasDt) { return alHead(dt) }; return i3 }()
	m1 := func() any { if alTruthy(hasDt) { return alTail(dt) }; return m0 }()
	code := xaCompTmplCode(lut, s, i4, end, dict, pieces, pos1, labels, acc1)
	gap := alWrap((xaAirM4bTmplNum(s, alWrap((h + 1)), hend) - nextId))
	if (gap < 0) {
		return xaAirM4bTmplCorrupt()
	} else {
		return []any{alWrap((id1 + gap)), m1, alHead(code), alTail(code), alTail(df), bclos}
	}
}

// Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
func xaCompRtRegEntryKeyNames(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaCompRtRegEntryKeyNames(alTail(names), xaSbPut(alStr(alHead(names)), true, acc))
	}
}

// Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
func xaCompRtRegAliasKeys(attrs any, acc any) any {
	if (attrs == nil) {
		return acc
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaCompRtRegAliasKeys(alTail(attrs), xaCompRtRegEntryKeyNames(alTail(it), acc))
		} else {
			return xaCompRtRegAliasKeys(alTail(attrs), acc)
		}
	}
}

// Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
func xaCompRtFullFastLoop(forms any, dataRev any, rformsRev any, keyM any) any {
	if (forms == nil) {
		return []any{reverse(dataRev), reverse(rformsRev), xaAirRtAddTrampLbls(keyM)}
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "data")) {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else {
				return xaCompRtFullFastLoop(alTail(forms), alCons(alTail(dr), dataRev), rformsRev, keyM)
			}
		} else if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			km1 := xaCompRtRegAliasKeys(nth(3, hdr), xaSbPut(nm, true, keyM))
			return xaCompRtFullFastLoop(alTail(forms), dataRev, alCons(f, rformsRev), km1)
		} else {
			panic("xa-air-rt: unknown module form")
		}
	}
}

// Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
func xaCompRtFullFast() any {
	r := xaCompRtFullFastLoop(xaAirRtFullMergedForms(), nil, nil, map[any]any{})
	return []any{nth(0, r), nth(1, r), nil, nth(2, r)}
}

// Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
// returns nil if any routine lacks a template.
func xaCompRtTmplStarts(rforms any, tmpl any, mod any, acc any) any {
	if (rforms == nil) {
		return reverse(acc)
	} else {
		f := alHead(rforms)
		st := xaAirM4bTmplFind(
			tmpl,
			func() any { if stringp(f) { return f }; return xaAirRtRoutineName(f) }(),
			mod,
		)
		if (st == nil) {
			return nil
		} else {
			return xaCompRtTmplStarts(alTail(rforms), tmpl, mod, alCons(st, acc))
		}
	}
}

// Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
func xaCompRtTmplChunkLoop(starts any, curId any, mod any, pos any, acc any, sdefs any, collectBcP any, bacc any, tmpl any) any {
	if (starts == nil) {
		return []any{
			xaAirM4bCmodSetId(mod, curId),
			[]any{pos, nil, acc},
			sdefs,
			func() any { if alTruthy(collectBcP) { return reverse(bacc) }; return nil }(),
		}
	} else {
		res := xaCompTmplLinkFast(tmpl, alHead(starts), curId, mod, pos, acc, sdefs)
		return xaCompRtTmplChunkLoop(
			alTail(starts),
			nth(0, res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			nth(4, res),
			collectBcP,
			func() any { if alTruthy(collectBcP) { return alCons(nth(5, res), bacc) }; return bacc }(),
			tmpl,
		)
	}
}

// Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
func xaCompRtParTmplChunk(task any) any {
	baseId := nth(0, task)
	chunkStarts := nth(1, task)
	mod1b := nth(2, task)
	tmpl := nth(3, task)
	collectBcP := nth(4, task)
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	res := xaCompRtTmplChunkLoop(chunkStarts, baseId, m0, 0, nil, nil, collectBcP, nil, tmpl)
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		nth(3, res),
	}
}

// Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
func xaCompRtBuildTmplTasks(bmap any, k any, nworkers any, id0 any, idStep any, cmodw any, tmpl any, collectBcP any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{(id0 + ((k + 1) * idStep)), reverse(xaSbGetVal(k, bmap)), cmodw, tmpl, collectBcP}
		return xaCompRtBuildTmplTasks(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			cmodw,
			tmpl,
			collectBcP,
			alCons(task, acc),
		)
	}
}

// Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
// preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
// `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
// Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
func xaAirParLowerCompileRt(rforms any, targetS any, sigs any, bcloTbl any, modData any, fnLblMap any, dataMap any, cmod any, sst0 any, tmpl any) any {
	n := xaListLen(rforms)
	if ((n >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaAirPreinternDataLoop(modData, cmod)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		starts := xaCompRtTmplStarts(rforms, tmpl, cmodp, nil)
		resVec := func() any {
			if (!(starts == nil)) {
				bmap := xaAirRrDealLoop(starts, 0, nworkers, map[any]any{})
				tasks := xaCompRtBuildTmplTasks(bmap, 0, nworkers, id0, 10000000, cmodw, tmpl, (!(bcloTbl == nil)), nil)
				return pmapVec(xaCompRtParTmplChunk, tasks)
			} else {
				fullForms := xaAirRtFullMergedForms()
				sigs1 := func() any { if (sigs == nil) { return xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) }; return sigs }()
				flm1 := func() any { if (sigs == nil) { return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{})) }; return fnLblMap }()
				dm1 := func() any { if (dataMap == nil) { return xaBeX64BuildDataMapLoop(modData, map[any]any{}) }; return dataMap }()
				tasks := xaAirSplitChunksRr(
					xaAirRtNamedForms(rforms),
					nworkers,
					id0,
					10000000,
					cmodw,
					flm1,
					dm1,
					sigs1,
					[]any{targetS, bcloTbl, tmpl},
				)
				return pmapVec(xaAirParRtLowerCompileChunk, tasks)
			}
		}()
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		mpr := xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
			xaCmodXcmcold(cmodp),
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
			true,
		)
		return []any{
			alHead(mpr),
			alTail(mpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRrUnchunkLoop(xaAirRrChunkVecsLoop(resVec, 0, nil), 0, n, nworkers, nil) }(),
		}
	} else {
		fullForms := func() any { if (sigs == nil) { return xaAirRtFullMergedForms() }; return nil }()
		sigs1 := func() any { if (sigs == nil) { return xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) }; return sigs }()
		flm1 := func() any { if (sigs == nil) { return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{})) }; return fnLblMap }()
		dm1 := func() any { if (dataMap == nil) { return xaBeX64BuildDataMapLoop(modData, map[any]any{}) }; return dataMap }()
		fns := xaAirRtLowerRoutines(xaAirRtNamedForms(rforms), targetS, sigs1)
		cpr := xaAirCompileFnsLoop(fns, flm1, dm1, cmod, nil, sst0)
		return []any{
			alHead(cpr),
			alTail(cpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRtFnsBcloLists(fns, bcloTbl, nil) }(),
		}
	}
}

// Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
func xaAirParVhlList(fns any, dataKinds any, vctx any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		afn1 := xaAirOptHFnDk(alHead(fns), dataKinds)
		_vr1 := func() any {
			if (vctx == nil) {
				return nil
			} else {
				vr := xaAirVVerifyFnOpts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), nil)
				if (alHead(vr) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr), ""))
				} else {
					return nil
				}
			}
		}()
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		return xaAirParVhlList(alTail(fns), dataKinds, vctx, alCons(afn3, acc))
	}
}

// Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
func xaAirSplitChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaTakeDrop(items, ck, nil)
		task := []any{(id0 + ((k + 1) * idStep)), alHead(pr), a1, a2, a3, a4, a5}
		return xaAirSplitChunksLoop(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
func xaAirParLowerChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureCloP := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureCloP, nil, nil, topFn)
	return xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
}

// Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
func xaAirMergeLowerChunks(resVec any, idx any, faccRev any, daccRev any) any {
	if (idx >= alLen(resVec)) {
		return alCons(reverse(faccRev), reverse(daccRev))
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			panic(alTail(cr))
		} else {
			payload := alTail(cr)
			return xaAirMergeLowerChunks(
				resVec,
				alWrap((idx + 1)),
				xaRevPrepend(alHead(payload), faccRev),
				xaRevPrepend(alTail(payload), daccRev),
			)
		}
	}
}

// Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
func xaAirTopFnP(fname any, topFn any, funs any) any {
	return alOr(
		alEqual(fname, topFn),
		func() any {
			return alAnd(
				(xaSbGet(fname, funs) == nil),
				func() any {
					return func() any {
						pfx := alCat("__air_lam_", alCat(topFn, "_"))
						pl := alLen(pfx)
						return ((alLen(fname) >= pl) && alEqual(alSub(fname, 0, pl), pfx))
					}()
				},
			)
		},
	)
}

// Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
func xaAirSplitTopFn(funcs any, topFn any, funs any, nonAcc any, topAcc any) any {
	if (funcs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		afn := alHead(funcs)
		if (alTruthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs)) ||
			alEqual(xaAirFnBtOwner(afn, funs), topFn)) {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, nonAcc, alCons(afn, topAcc))
		} else {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, alCons(afn, nonAcc), topAcc)
		}
	}
}

// Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
func xaAirSplitTopDefs(defs any, topFn any, nonAcc any, topAcc any) any {
	if (defs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		d := alHead(defs)
		if alEqual(nth(0, d), topFn) {
			return xaAirSplitTopDefs(alTail(defs), topFn, nonAcc, alCons(d, topAcc))
		} else {
			return xaAirSplitTopDefs(alTail(defs), topFn, alCons(d, nonAcc), topAcc)
		}
	}
}

// Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
func xaAirCompileTopIrs(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		res := xaBeX64CompileFnOpts(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			return xaAirCompileTopIrs(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(newCmod, _code, nil),
				fastRaP,
				alCons(xaPeepholeForMod(irList, newCmod), acc),
			)
		}
	}
}

// Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
func xaAirStreamIrs(irs any, sst any) any {
	if (irs == nil) {
		return sst
	} else {
		return xaAirStreamIrs(alTail(irs), xaStreamAddFnIr(alHead(irs), 4194304, sst))
	}
}

// Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
func xaAirMergeChunkCmod(cres any, mod any) any {
	csyms := nth(6, cres)
	cstrs := nth(7, cres)
	cbigs := nth(8, cres)
	return xaCmodUpd(
		mod,
		_code,
		nil,
		_cold,
		xaAppendFast(nth(5, cres), xaCmodXcmcold(mod)),
		_id,
		(xaCmodXcmid(mod) + 10000000),
		_syms,
		xaParMergeInternMap(csyms, xaCmodXcmsyms(mod)),
		_symord,
		xaAppendFast(csyms, xaCmodXcmsymord(mod)),
		_strs,
		xaParMergeInternMap(cstrs, xaCmodXcmstrs(mod)),
		_strord,
		xaAppendFast(cstrs, xaCmodXcmstrord(mod)),
		_bigs,
		xaParMergeInternMap(cbigs, xaCmodXcmbigs(mod)),
		_bigord,
		xaAppendFast(cbigs, xaCmodXcmbigord(mod)),
		_quos,
		xaAppendFast(nth(9, cres), xaCmodXcmquos(mod)),
		_data,
		xaAppendFast(nth(10, cres), xaCmodXcmdata(mod)),
	)
}

// Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
func xaAirAppendChunkCode(cres any, vbase any, sst any) any {
	pos0 := alHead(sst)
	pad0 := xaAlign16Pad(pos0)
	pos0a := alWrap((pos0 + pad0))
	acc0a := xaPushNops(pad0, nth(2, sst))
	cpos := nth(0, cres)
	plen := nth(1, cres)
	pvec := nth(2, cres)
	rels := nth(3, cres)
	sdefs := nth(4, cres)
	cvbase := alWrap((vbase + pos0a))
	gtbl1 := xaParShiftDefs(sdefs, cvbase, nth(1, sst))
	acc1 := func() any { if (plen == 0) { return acc0a }; return alCons([]any{pvec, plen, rels, cvbase}, acc0a) }()
	return []any{alWrap((pos0a + cpos)), gtbl1, acc1}
}

// Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
}

// Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaBeA64BuildElfFromAir(forms, capsStr, shk, pure, o2)
}

// Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfPacked(forms any) any {
	return xaBeA64CompileElfPacked(forms)
}

// Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfO2(forms any) any {
	return xaCompileAirA64ToElfFull(forms, "all", true, true, true)
}

// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex (string or chunk list).
// !caps: (!jit !io !try)
func xaCompileAirA64ToElf(forms any) any {
	packed := xaCompileAirA64ToElfPacked(forms)
	return xaChunksToHexSafe(alTail(packed))
}

// Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
func xaAirM4bDataTstr(lbl any, sval any, acc any) any {
	slen := alLen(sval)
	rawlen := (17 + slen)
	pad8 := xaAlign8Pad(rawlen)
	aligned := (rawlen + pad8)
	hdr := ((aligned * 256) + 16)
	zpad := (1 + pad8)
	return xaAsm(acc, align8(), label(lbl), quadData(hdr), quadData(slen), ascii(sval), zeroBytes(zpad))
}

// Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
func xaAirM4bDataBclos(refs any, tbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		clbl := alHead(refs)
		hit := xaSbGet(clbl, tbl)
		if (hit == nil) {
			return xaAirM4bDataBclos(alTail(refs), tbl, acc)
		} else {
			spec := alTail(hit)
			flbl := nth(0, spec)
			arity := nth(1, spec)
			return xaAirM4bDataBclos(alTail(refs), tbl, xaRtDataBclo(clbl, flbl, arity, acc))
		}
	}
}

// Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
func xaAirM4bDataZ(lbl any, n any, acc any) any {
	return xaAsm(acc, label(lbl), zeroBytes(n))
}

// Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
func xaAirM4bRtDataScalars(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataQ("rt_cli_argc", 0, __th_1)
	__th_3 := xaRtDataQ("rt_cli_argv", 0, __th_2)
	__th_4 := xaRtDataQ("rt_cli_envp", 0, __th_3)
	__th_5 := xaRtDataQ("rt_main_stk_limit", 0, __th_4)
	__th_6 := xaRtDataQ("rt_const_frozen", 0, __th_5)
	__th_7 := xaRtDataQ("rt_perm_lock", 0, __th_6)
	__th_8 := xaRtDataQ("rt_perm_ptr", 0, __th_7)
	__th_9 := xaRtDataQ("rt_perm_end", 0, __th_8)
	__th_10 := xaRtDataQ("rt_sym_lock", 0, __th_9)
	__th_11 := xaRtDataQ("rt_hash_seed", 0, __th_10)
	__th_12 := xaRtDataQ("rt_semi_size", 33554432, __th_11)
	__th_13 := xaRtDataQ("rt_multicore_active", 0, __th_12)
	__th_14 := xaRtDataQ("rt_weak_swept", 0, __th_13)
	__th_15 := xaRtDataQ("rt_node_id", 0, __th_14)
	__th_16 := xaRtDataQ("rt_next_local_id", 2, __th_15)
	__th_17 := xaRtDataQ("rt_actor_lock", 0, __th_16)
	__th_18 := xaRtDataQ("rt_mon_fl_lock", 0, __th_17)
	__th_19 := xaRtDataQ("rt_mon_freelist", 0, __th_18)
	__th_20 := xaRtDataQ("rt_msg_slab_lock", 0, __th_19)
	__th_21 := xaRtDataQ("rt_msg_slab_head", 0, __th_20)
	__th_22 := xaRtDataQ("rt_msg_slab_cnt", 0, __th_21)
	__th_23 := xaRtDataQ("rt_xf_blk_lock", 0, __th_22)
	__th_24 := xaAirM4bDataZ("rt_xf_blk_head", 40, __th_23)
	__th_25 := xaAirM4bDataZ("rt_xf_blk_cnt", 40, __th_24)
	__th_26 := xaRtDataQ("rt_dead_thr_lock", 0, __th_25)
	__th_27 := xaRtDataQ("rt_dead_thr_head", 0, __th_26)
	__th_28 := xaRtDataQ("rt_pool_lock", 0, __th_27)
	__th_29 := xaRtDataQ("rt_pool_inited", 0, __th_28)
	__th_30 := xaRtDataQ("rt_pool_nworkers", 0, __th_29)
	__th_31 := xaRtDataQ("rt_pool_wake_seq", 0, __th_30)
	__th_32 := xaRtDataQ("rt_pool_l0_lock", 0, __th_31)
	__th_33 := xaRtDataQ("rt_pool_l0_job", 0, __th_32)
	__th_34 := xaRtDataQ("rt_pool_l0_gen", 0, __th_33)
	__th_35 := xaRtDataQ("rt_pool_l0_done", 0, __th_34)
	__th_36 := xaRtDataQ("rt_pool_l0_scratch", 0, __th_35)
	__th_37 := xaRtDataQ("rt_pool_l1_lock", 0, __th_36)
	__th_38 := xaRtDataQ("rt_pool_l1_job", 0, __th_37)
	__th_39 := xaRtDataQ("rt_pool_l1_done", 0, __th_38)
	__th_40 := xaRtDataQ("rt_pool_l1_helpers", 0, __th_39)
	__th_41 := xaRtDataQ("rt_pool_fut_lock", 0, __th_40)
	__th_42 := xaRtDataQ("rt_pool_fut_ring", 0, __th_41)
	__th_43 := xaRtDataQ("rt_pool_fut_head", 0, __th_42)
	__th_44 := xaRtDataQ("rt_pool_fut_tail", 0, __th_43)
	__th_45 := xaRtDataQ("rt_peer_lock", 0, __th_44)
	__th_46 := xaRtDataQ("rt_listen_fd", -1, __th_45)
	__th_47 := xaRtDataQ("rt_listen_port", 0, __th_46)
	__th_48 := xaRtDataQ("rt_tcp_conn_cnt", 0, __th_47)
	__th_49 := xaRtDataQ("rt_remote_pend", 0, __th_48)
	__th_50 := xaRtDataQ("rt_cpend_next", 0, __th_49)
	__th_51 := xaRtDataQ("rt_hs_next", 0, __th_50)
	__th_52 := xaRtDataQ("rt_ux_fd_lock", 0, __th_51)
	__th_53 := xaRtDataQ("rt_ux_fd_generation", 0, __th_52)
	__th_54 := xaRtDataQ("rt_shm_generation", 0, __th_53)
	__th_55 := xaRtDataQ("rt_proc_lock", 0, __th_54)
	__th_56 := xaRtDataQ("rt_proc_generation", 0, __th_55)
	__th_57 := xaRtDataQ("rt_rl_stdin_poison", 0, __th_56)
	__th_58 := xaRtDataQ("rt_opt_sbworker", 0, __th_57)
	__th_59 := xaRtDataQ("m4b_opt_call_cstr", 0, __th_58)
	__th_60 := xaRtDataQ("m4b_opt_out_cstr", 0, __th_59)
	__th_61 := xaRtDataQ("m4b_opt_outelf_cstr", 0, __th_60)
	__th_62 := xaRtDataQ("m4b_opt_outelfhex_cstr", 0, __th_61)
	__th_63 := xaRtDataQ("m4b_opt_jit_cstr", 0, __th_62)
	__th_64 := xaRtDataQ("m4b_opt_bench", 0, __th_63)
	__th_65 := xaRtDataQ("m4b_opt_gcstats", 0, __th_64)
	__th_66 := xaRtDataQ("m4b_opt_raw", 0, __th_65)
	__th_67 := xaRtDataQ("m4b_opt_fmtprog", 0, __th_66)
	__th_68 := xaRtDataQ("m4b_opt_profile", 0, __th_67)
	__th_69 := xaRtDataQ("m4b_opt_profjson", 0, __th_68)
	__th_70 := xaRtDataQ("m4b_opt_compd", 0, __th_69)
	__th_71 := xaRtDataQ("m4b_opt_rinit", 0, __th_70)
	__th_72 := xaRtDataQ("m4b_opt_rstep", 0, __th_71)
	__th_73 := xaRtDataQ("m4b_opt_rreply", 0, __th_72)
	__th_74 := xaRtDataQ("m4b_opt_tsep", 0, __th_73)
	__th_75 := xaRtDataQ("m4b_opt_sfile", 0, __th_74)
	__th_76 := xaRtDataQ("rt_has_avx2_fma", 0, __th_75)
	__th_77 := xaRtDataQ("rt_has_sha_ni", 0, __th_76)
	__th_78 := xaRtDataQ("rt_has_sse42", 0, __th_77)
	__th_79 := xaRtDataQ("rt_nur_rsv_base", 0, __th_78)
	return xaRtDataQ("rt_nur_rsv_end", 0, __th_79)
}

// Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
func xaAirM4bRtDataCstrs(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataPackedCstr("m4b_str_t_raw", "t", __th_1)
	__th_3 := xaRtDataPackedCstr("m4b_str_ok_raw", "ok", __th_2)
	__th_4 := xaRtDataPackedCstr("m4b_str_err_raw", "err", __th_3)
	__th_5 := xaRtDataPackedCstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
	__th_6 := xaRtDataPackedCstr(
		"m4b_msg_init_oom",
		"Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
		__th_5,
	)
	__th_7 := xaRtDataPackedCstr("m4b_fl_dashdash", "--", __th_6)
	__th_8 := xaRtDataPackedCstr("m4b_fl_gcsize", "--gc-size", __th_7)
	__th_9 := xaRtDataPackedCstr("m4b_fl_gcthresh", "--gc-thresh", __th_8)
	__th_10 := xaRtDataPackedCstr("m4b_fl_gcs", "-s", __th_9)
	__th_11 := xaRtDataPackedCstr("m4b_fl_sbworker", "--sandbox-worker", __th_10)
	__th_12 := xaRtDataPackedCstr("m4b_fl_call", "--call", __th_11)
	__th_13 := xaRtDataPackedCstr("m4b_fl_arg", "--arg", __th_12)
	__th_14 := xaRtDataPackedCstr("m4b_fl_intarg", "--int-arg", __th_13)
	__th_15 := xaRtDataPackedCstr("m4b_fl_args", "--args", __th_14)
	__th_16 := xaRtDataPackedCstr("m4b_fl_filearg", "--file-arg", __th_15)
	__th_17 := xaRtDataPackedCstr("m4b_fl_filearg2", "--file-arg2", __th_16)
	__th_18 := xaRtDataPackedCstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17)
	__th_19 := xaRtDataPackedCstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18)
	__th_20 := xaRtDataPackedCstr("m4b_fl_out", "--out", __th_19)
	__th_21 := xaRtDataPackedCstr("m4b_fl_outelf", "--out-elf", __th_20)
	__th_22 := xaRtDataPackedCstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21)
	__th_23 := xaRtDataPackedCstr("m4b_fl_jitaln", "--jit-aln", __th_22)
	__th_24 := xaRtDataPackedCstr("m4b_fl_bench", "--bench", __th_23)
	__th_25 := xaRtDataPackedCstr("m4b_fl_gcstats", "--gc-stats", __th_24)
	__th_26 := xaRtDataPackedCstr("m4b_fl_raw", "--raw", __th_25)
	__th_27 := xaRtDataPackedCstr("m4b_fl_fmtprog", "--format-program", __th_26)
	__th_28 := xaRtDataPackedCstr("m4b_fl_profile", "--profile", __th_27)
	__th_29 := xaRtDataPackedCstr("m4b_fl_profjson", "--profile-json", __th_28)
	__th_30 := xaRtDataPackedCstr("m4b_fl_compd", "--compile-daemon", __th_29)
	__th_31 := xaRtDataPackedCstr("m4b_fl_rinit", "--repl-init", __th_30)
	__th_32 := xaRtDataPackedCstr("m4b_fl_rstep", "--repl-step", __th_31)
	__th_33 := xaRtDataPackedCstr("m4b_fl_rreply", "--repl-reply", __th_32)
	__th_34 := xaRtDataPackedCstr("m4b_fl_tsep", "--turn-sep", __th_33)
	__th_35 := xaRtDataPackedCstr("m4b_fl_sfile", "--script-file", __th_34)
	__th_36 := xaRtDataPackedCstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35)
	__th_37 := xaAirM4bDataTstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36)
	__th_38 := xaAirM4bDataTstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37)
	__th_39 := xaAirM4bDataTstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38)
	__th_40 := xaAirM4bDataTstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39)
	__th_41 := xaAirM4bDataTstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40)
	__th_42 := xaAirM4bDataTstr("m4b_msg_nl", "\n", __th_41)
	__th_43 := xaAirM4bDataTstr("m4b_msg_dot", ".", __th_42)
	__th_44 := xaAirM4bDataTstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43)
	__th_45 := xaAirM4bDataTstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44)
	__th_46 := xaAirM4bDataTstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45)
	__th_47 := xaAirM4bDataTstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46)
	__th_48 := xaAirM4bDataTstr("m4b_msg_gc_minor", " MINOR=", __th_47)
	__th_49 := xaAirM4bDataTstr("m4b_msg_gc_major", " MAJOR=", __th_48)
	return xaAirM4bDataTstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49)
}

// Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
func xaAirM4bRtJsymStrs(syms any, idx any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaAirM4bRtJsymStrs(
			alTail(syms),
			(idx + 1),
			xaRtDataCstr(alCat("rt_js_", alStr(idx)), alHead(syms), acc),
		)
	}
}

// Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
func xaAirM4bRtJsymEnts(syms any, idx any, acc any) any {
	if (syms == nil) {
		return xaAsm(acc, quadData(0), quadData(0))
	} else {
		lbl := alCat("rt_js_", alStr(idx))
		return xaAsm(acc, quadLabel(lbl), quadLabel(alHead(syms)), xaAirM4bRtJsymEnts(alTail(syms), (idx + 1)))
	}
}

// Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
// AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
func xaAirM4bRtSymtabOnto(jitSyms any, acc any) any {
	if (jitSyms == nil) {
		return xaAsm(acc, label("rt_jit_symtab"), quadData(0), quadData(0))
	} else {
		acc1 := xaAsm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zeroBytes(1), align8())
		__th_1 := acc1
		__th_2 := xaAirM4bRtJsymStrs(jitSyms, 0, __th_1)
		__th_3 := xaAsmLbl("rt_jit_symtab", __th_2)
		__th_4 := xaOp1("quad-label", "rt_js_arch", __th_3)
		__th_5 := xaOp1("quad-data", 1, __th_4)
		return xaAirM4bRtJsymEnts(jitSyms, 0, __th_5)
	}
}

// Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
func xaAsmLbl(nm any, acc any) any {
	return alCons([]any{0, nm}, acc)
}

// Record all string-named label definitions from an IR data list into an assembler label table.
func xaAirM4bCollectDataLbls(xs any, tbl any) any {
	if (xs == nil) {
		return tbl
	} else {
		f := alHead(xs)
		if (pairp(f) && alEqual(alHead(f), 0) && stringp(nth(1, f))) {
			return xaAirM4bCollectDataLbls(alTail(xs), xaLblPut(nth(1, f), true, tbl))
		} else {
			return xaAirM4bCollectDataLbls(alTail(xs), tbl)
		}
	}
}

// Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
func xaAirM4bRtDataOpts(bcloRefs any, jitSyms any) any {
	__th_1 := xaAsm(
		nil,
		align8(),
		label("rt_static_roots_start"),
		label("rt_val_t"),
		quadData(7),
		label("rt_val_empty_str"),
		quadData(7),
		label("rt_user_cli_list"),
		quadData(7),
		label("rt_cli_call_args"),
		quadData(7),
		label("rt_ffi_state_root"),
		quadData(7),
		label("rt_static_roots_end"),
		label("rt_str_empty"),
		quadData(6160),
		quadData(0),
		quadData(0),
		label("m4b_bench_ts0"),
		zeroBytes(16),
		label("m4b_bench_ts1"),
		zeroBytes(16),
		label("rt_sym_buckets"),
		zeroBytes(8),
		label("rt_actor_buckets"),
		zeroBytes(8192),
		label("rt_pool_l0_inline_job"),
		zeroBytes(2112),
		label("rt_pool_l1_inline_job"),
		zeroBytes(320),
		label("rt_peer_buckets"),
		zeroBytes(2048),
		label("rt_conn_pend"),
		zeroBytes(2048),
		label("rt_hs_slots"),
		zeroBytes(256),
		label("rt_unix_fd_tab"),
		zeroBytes(32768),
		label("rt_shm_tab"),
		zeroBytes(2048),
		label("rt_proc_tab"),
		zeroBytes(2048),
		label("rt_mmap_tab"),
		zeroBytes(8208),
		label("rt_uring_tab"),
		zeroBytes(8208),
		align8(),
		label("m4b_shani_shuf"),
		xaRtActEmitU32sOnto([]any{66051, 67438087, 134810123, 202182159}),
		label("m4b_shani_k32"),
		xaRtActEmitU32sOnto(xaRtActShaKList()),
		align8(),
	)
	__th_2 := xaAirM4bRtDataScalars(__th_1)
	__th_3 := xaAirM4bRtDataCstrs(__th_2)
	__th_4 := xaAirM4bDataBclos(bcloRefs, xaAirRtBcloTable(), __th_3)
	__th_5 := xaAirM4bRtSymtabOnto(jitSyms, __th_4)
	return reverse(__th_5)
}

// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
// handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
// never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
func xaAirM4bRtDataPal() any {
	return reverse(
		func() any {
			__th_1 := xaAsm(nil, align8())
			__th_2 := xaRtDataQ("rt_perm_chunk_head", 0, __th_1)
			__th_3 := xaRtDataQ("rt_lib_lifecycle_lock", 0, __th_2)
			__th_4 := xaRtDataQ("rt_lib_init_state", 0, __th_3)
			__th_5 := xaRtDataQ("rt_lib_err_active", 0, __th_4)
			__th_6 := xaRtDataQ("rt_lib_init_owner", 0, __th_5)
			__th_7 := xaRtDataQ("rt_lib_tc_count", 0, __th_6)
			__th_8 := xaRtDataQ("rt_lib_tc_key", 0, __th_7)
			__th_9 := xaRtDataQ("rt_lib_thr_live", 0, __th_8)
			__th_10 := xaRtDataQ("rt_lib_stopping", 0, __th_9)
			__th_11 := xaRtDataQ("rt_pool_stop", 0, __th_10)
			__th_12 := xaRtDataQ("rt_lib_orphan_msgs", 0, __th_11)
			__th_13 := xaRtDataQ("rt_has_fsgsbase", 0, __th_12)
			__th_14 := xaAirM4bDataZ("rt_lib_pool_thr", 128, __th_13)
			return xaAirM4bDataZ("rt_lib_init_errbuf", 256, __th_14)
		}(),
	)
}

// PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
// Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
func xaAirM4bRtDataPalFor(td any) any {
	if ((!(td == nil)) && alTruthy(xaAirRtTargetWindowsP(td))) {
		return xaAppendFast(
			xaAirM4bRtDataPal(),
			reverse(xaAirM4bDataZ("rt_pal_futex_table", 8192, xaAsm(nil, align8()))),
		)
	} else {
		return xaAirM4bRtDataPal()
	}
}

