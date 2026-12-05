// [Alien pure view (go) | 31 fns, 0 structs | 7 effectful]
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Verify lowered SSA argument types match the exact expected native ABI parameter types.
// local
func xaAcrCAsmArgsMatch(args any, types any, table any) any {
	if (args == nil) {
		return (types == nil)
	} else if (types == nil) {
		return nil
	} else if alEqual(xaAirVOpType(alHead(args), table), alHead(types)) {
		return xaAcrCAsmArgsMatch(alTail(args), alTail(types), table)
	} else {
		return nil
	}
}

// Check a lowered call or tailcall against the indexed handwritten ASM root signature map.
// local
func xaAcrCAsmSigOk(args any, rets any, table any, rootsM any) any {
	root := xaSbGetVal(xaAirVCalleeName(args), rootsM)
	return alOr(
		(root == nil),
		func() any {
			return alAnd(
				alEqual(nth(2, root), rets),
				func() any {
					return xaAcrCAsmArgsMatch(alTail(args), nth(1, root), table)
				},
			)
		},
	)
}

// Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
// local
func xaAcrCCheckAsmInsts(is any, i any, n any, table any, rootsM any) any {
	if (i >= n) {
		return true
	} else {
		ins := xaAirVInstAt(is, i)
		op := xaAirInstOp(ins)
		if (alTruthy(xaAirVAnyCallOpP(op)) &&
			(!(alTruthy(xaAcrCAsmSigOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), nil), table, rootsM))))) {
			panic(alCat("acr-compile: ASM call signature mismatch: ", xaAirVCalleeName(xaAirInstArgs(ins))))
		} else {
			return xaAcrCCheckAsmInsts(is, alWrap((i + 1)), n, table, rootsM)
		}
	}
}

// Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
// local
func xaAcrCCheckAsmBlocks(bs any, i any, n any, table any, rets any, rootsM any) any {
	if (i >= n) {
		return true
	} else {
		b := xaAirVBlkAt(bs, i)
		is := xaAirBlkInsts(b)
		term := xaAirBlkTerm(b)
		op := xaAirTermOp(term)
		xaAcrCCheckAsmInsts(is, 0, xaAirVNinsts(is), table, rootsM)
		if ((alEqual(op, "tailcall.rt") || alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) &&
			(!(alTruthy(xaAcrCAsmSigOk(xaAirTermArgs(term), rets, table, rootsM))))) {
			panic(alCat("acr-compile: ASM tailcall signature mismatch: ", xaAirVCalleeName(xaAirTermArgs(term))))
		} else {
			return xaAcrCCheckAsmBlocks(bs, alWrap((i + 1)), n, table, rets, rootsM)
		}
	}
}

// Walk every lowered optional runtime routine against the indexed handwritten ASM root map.
// local
func xaAcrCCheckAsmCallsM(fs any, rootsM any) any {
	if (fs == nil) {
		return true
	} else {
		f := alHead(fs)
		bs := xaAirFnBlocks(f)
		xaAcrCCheckAsmBlocks(bs, 0, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), rootsM)
		return xaAcrCCheckAsmCallsM(alTail(fs), rootsM)
	}
}

// Check every lowered optional runtime routine against declared handwritten ASM root signatures.
// local
func xaAcrCCheckAsmCalls(fs any, roots any) any {
	return xaAcrCCheckAsmCallsM(fs, xaAcrIndexAsmRoots(roots, map[any]any{}))
}

// Optimize one compiled x86-64 user function IR list, matching stock non-sandbox -O2 peephole quality.
// local
func xaAcrCPeephole(irList any, cmod any, o2P any) any {
	if (alTruthy(o2P) || (xaCmodSandboxP(cmod) == nil)) {
		return xaPeepholeO2(irList)
	} else {
		return xaPeepholeForMod(irList, cmod)
	}
}

// Verify post-RA CFG directly on the numeric peephole output; the public entry still normalizes symbolic fixtures.
// local
func xaAcrCVerifyUserIr(fname any, irList any, jtblMap any, preemptP any) any {
	if (preemptP == nil) {
		return true
	} else {
		vr := xaAcrVerifyPostRaCfgNorm(fname, irList, jtblMap)
		if (pairp(vr) && alTruthy(alHead(vr))) {
			return true
		} else {
			panic(alCat("acr-compile: post-RA CFG verification failed in ", fname))
		}
	}
}

// Conservative upper bound on the stack bytes one compiled x86-64 function claims below its entry rsp: the return
// address plus every push / push-i, `sub rsp, +k`, `add rsp, -k`, `lea rsp, [rsp - k]`, and 16 bytes for `and rsp`.
// Sizes the green-stack guard margin so no guarded entry can step a frame over the guard page (rt_acr_ensure_sched).
// local
func xaAcrCFrameBytes(irList any, acc any) any {
	if (irList == nil) {
		return acc
	} else {
		ins := alHead(irList)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		add := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 18, 20:
				return 8
			case 12:
				k := nth(2, ins)
				if (alEqual(nth(1, ins), 4) && numberp(k) && (k > 0)) {
					return k
				} else {
					return 0
				}
			case 11:
				k := nth(2, ins)
				if (alEqual(nth(1, ins), 4) && numberp(k) && (k < 0)) {
					return (0 - k)
				} else {
					return 0
				}
			case 14:
				k := nth(3, ins)
				if (alEqual(nth(1, ins), 4) && alEqual(nth(2, ins), 4) && numberp(k) && (k < 0)) {
					return (0 - k)
				} else {
					return 0
				}
			case 31:
				if alEqual(nth(1, ins), 4) {
					return 16
				} else {
					return 0
				}
			default:
				return 0
			}
		}()
		return xaAcrCFrameBytes(alTail(irList), (acc + add))
	}
}

// Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list.
// local
func xaAcrCMaxFrame(mf any, irList any) any {
	fb := xaAcrCFrameBytes(irList, 8)
	if (fb > mf) {
		return fb
	} else {
		return mf
	}
}

// Compile and check one function with a pre-allocated RA target before handing IR to either assembler path.
// local
func xaAcrCCompileOne(afn any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, target any) any {
	oldData := xaCmodXcmdata(cmod)
	res := xaBeX64CompileFnWithTgt(
		afn,
		fnLblMap,
		dataMap,
		cmod,
		nil,
		(!(xaCmodSandboxP(cmod) == nil)),
		target,
	)
	if alTruthy(xaAirErrP(res)) {
		panic(alTail(res))
	} else {
		payload := alTail(res)
		newCmod := nth(1, payload)
		opt := xaAcrCPeephole(alHead(payload), newCmod, o2P)
		jtblMap := func() any { if alTruthy(preemptP) { return xaAcrExtractJtbls(xaCmodXcmdata(newCmod), oldData, nil, map[any]any{}) }; return nil }()
		xaAcrCVerifyUserIr(xaAirFnName(afn), opt, jtblMap, preemptP)
		return alCons(opt, xaParResetCode(newCmod))
	}
}

// Stream checked non-top user definitions sequentially, retaining their maximum frame claim.
// local
func xaAcrCCompileUserFnsSeq(funcs any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, target any, sst any, mf any) any {
	if (funcs == nil) {
		return []any{cmod, sst, mf}
	} else {
		r := xaAcrCCompileOne(alHead(funcs), fnLblMap, dataMap, cmod, o2P, preemptP, target)
		ir := alHead(r)
		return xaAcrCCompileUserFnsSeq(
			alTail(funcs),
			fnLblMap,
			dataMap,
			alTail(r),
			o2P,
			preemptP,
			target,
			xaStreamAddFnIr(ir, 4194304, sst),
			xaAcrCMaxFrame(mf, ir),
		)
	}
}

// Compile, verify post-RA CFG, and stream one parallel worker's chunk of ACR user functions.
// local
func xaAcrCParCompileUserLoop(funcs any, fnLblMap any, dataMap any, mod any, o2P any, preemptP any, target any, sst any, sdefs any, mf any) any {
	if (funcs == nil) {
		return []any{mod, sst, sdefs, mf}
	} else {
		r := xaAcrCCompileOne(alHead(funcs), fnLblMap, dataMap, mod, o2P, preemptP, target)
		opt := alHead(r)
		nmod := alTail(r)
		streamed := xaParStreamFn(opt, sst, sdefs)
		return xaAcrCParCompileUserLoop(
			alTail(funcs),
			fnLblMap,
			dataMap,
			nmod,
			o2P,
			preemptP,
			target,
			alHead(streamed),
			alTail(streamed),
			xaAcrCMaxFrame(mf, opt),
		)
	}
}

// Parallel x86-64 ACR user codegen worker returning a 16-byte-aligned packed chunk plus its max frame claim.
func xaAcrCParCompileUserChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	o2P := nth(5, task)
	preemptP := nth(6, task)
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
	res := xaAcrCParCompileUserLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		o2P,
		preemptP,
		target,
		xaStreamNew(0, nil),
		nil,
		0,
	)
	mfMod := nth(0, res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	chunkMf := nth(3, res)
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
		xaCmodXcmcold(mfMod),
		xaCmodXcmsymord(mfMod),
		xaCmodXcmstrord(mfMod),
		xaCmodXcmbigord(mfMod),
		xaCmodXcmquos(mfMod),
		xaCmodXcmdata(mfMod),
		chunkMf,
	}
}

// Fold the maximum frame byte claim across all parallel x86-64 worker chunk results.
// local
func xaAcrCFoldChunkMf(resVec any, i any, n any, mf any) any {
	if (i >= n) {
		return mf
	} else {
		cmf := nth(11, alAt(resVec, i))
		return xaAcrCFoldChunkMf(
			resVec,
			alWrap((i + 1)),
			n,
			func() any { if (cmf > mf) { return cmf }; return mf }(),
		)
	}
}

// Compile and post-RA verify non-top user functions using parallel pmap-vec workers when >= 16 functions exist.
// local
func xaAcrCCompileUserFns(funcs any, modData any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, sst any, mf any) any {
	nFns := xaListLen(funcs)
	if ((nFns >= 16) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaAirPreinternDataLoop(modData, cmod)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := func() any { if (nFns >= 32) { return 8 }; return 4 }()
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksRr(funcs, nworkers, id0, 10000000, cmodw, fnLblMap, dataMap, o2P, preemptP)
		resVec := pmapVec(xaAcrCParCompileUserChunk, tasks)
		mf1 := xaAcrCFoldChunkMf(resVec, 0, alLen(resVec), mf)
		pos0 := alHead(sst)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst))
		merged := xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst),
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
		return []any{alHead(merged), alTail(merged), mf1}
	} else {
		return xaAcrCCompileUserFnsSeq(
			funcs,
			fnLblMap,
			dataMap,
			cmod,
			o2P,
			preemptP,
			xaAirRaTargetX64(),
			sst,
			mf,
		)
	}
}

// Compile shaken optional ACR runtime routines in parallel via pmap-vec when >= 16 routines survive.
// local
func xaAcrCCompileOptFns(optFns any, optData any, mergedLbls any, optDm any, cmod0d any, sst2 any) any {
	nOpt := xaListLen(optFns)
	if ((nOpt >= 16) && (xaCmodSandboxP(cmod0d) == nil)) {
		cmodp := xaAirPreinternDataLoop(optData, cmod0d)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := func() any { if (nOpt >= 32) { return 8 }; return 4 }()
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksRr(optFns, nworkers, id0, 10000000, cmodw, mergedLbls, optDm, nil, nil)
		resVec := pmapVec(xaAirParCompileChunk, tasks)
		pos0 := alHead(sst2)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst2))
		return xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst2),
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
		return xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, nil, sst2)
	}
}

// Collect sequential top-init IR while retaining its contribution to the frame guard.
// local
func xaAcrCCompileTopFns(funcs any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, target any, acc any, mf any) any {
	if (funcs == nil) {
		return []any{cmod, reverse(acc), mf}
	} else {
		r := xaAcrCCompileOne(alHead(funcs), fnLblMap, dataMap, cmod, o2P, preemptP, target)
		ir := alHead(r)
		return xaAcrCCompileTopFns(
			alTail(funcs),
			fnLblMap,
			dataMap,
			alTail(r),
			o2P,
			preemptP,
			target,
			alCons(ir, acc),
			xaAcrCMaxFrame(mf, ir),
		)
	}
}

// Rewrite the normalized ACR .data so the quad after (label "acr_max_frame") holds `mf`; fails closed when the
// label or its quad is missing (the runtime would otherwise size the guard margin for a zero-byte frame).
// local
func xaAcrCPatchMaxFrame(xs any, mf any, acc any) any {
	if (xs == nil) {
		panic("acr-compile: acr_max_frame missing from the ACR runtime .data")
	} else if (pairp(alHead(xs)) &&
		alEqual(alHead(alHead(xs)), 0) &&
		alEqual(nth(1, alHead(xs)), "acr_max_frame")) {
		if (pairp(alTail(xs)) && pairp(alHead(alTail(xs))) && alEqual(alHead(alHead(alTail(xs))), 46)) {
			return xaAppendFast(reverse(acc), alCons(alHead(xs), alCons([]any{46, mf}, alTail(alTail(xs)))))
		} else {
			panic("acr-compile: acr_max_frame is not followed by a quad")
		}
	} else {
		return xaAcrCPatchMaxFrame(alTail(xs), mf, alCons(alHead(xs), acc))
	}
}

// Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln).
func xaAcrCDropDioEpollForms(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		isEp := (pairp(f) &&
			alEqual(xaAirRtKwStr(alHead(f)), "routine") &&
			pairp(alTail(f)) &&
			alEqual(nth(1, f), "rt_acr_epoll_wait_fd"))
		return xaAcrCDropDioEpollForms(
			alTail(forms),
			func() any { if alTruthy(isEp) { return acc }; return alCons(f, acc) }(),
		)
	}
}

// Filter out legacy rt_acr_epoll_wait_fd from dirty-io expected-sigs (replaced by acr-reactor.aln).
func xaAcrCDropDioEpollSigs(sigs any, acc any) any {
	if (sigs == nil) {
		return reverse(acc)
	} else {
		s := alHead(sigs)
		return xaAcrCDropDioEpollSigs(
			alTail(sigs),
			func() any { if alEqual(alHead(s), "rt_acr_epoll_wait_fd") { return acc }; return alCons(s, acc) }(),
		)
	}
}

// Emit legacy x86-64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in untouched acr-dirty-io.aln.
// local
func xaAcrCLegacyEpollWaitAsm() any {
	return reverse(xaAsm(nil, label("rt_acr_sys_epoll_wait"), movRr(10, 1), movRi(0, 232), syscall(), ret()))
}

// Construct the combined ACR runtime + dirty I/O + epoll reactor + par manifest for x86-64 compilation.
// local
func xaAcrCFullManifest() any {
	dioForms := xaAcrCDropDioEpollForms(xaAcrDioForms(), nil)
	dioSigs := xaAcrCDropDioEpollSigs(xaAcrDioExpectedSigs(), nil)
	allForms := xaAppendFast(
		xaAcrRtForms(),
		xaAppendFast(dioForms, xaAppendFast(xaAcrReactorForms(), xaAcrParForms())),
	)
	allSigs := xaAppendFast(
		xaAcrRtExpectedSigs(),
		xaAppendFast(dioSigs, xaAppendFast(xaAcrReactorExpectedSigs(), xaAcrParExpectedSigs())),
	)
	allAsm := xaAppendFast(xaAcrRtAsmIr(), xaAppendFast(xaAcrReactorX64AsmIr(), xaAcrCLegacyEpollWaitAsm()))
	allRoots := xaAppendFast(
		xaAcrRtAsmRoots(),
		xaAppendFast(
			xaAcrReactorAsmRoots(),
			[]any{[]any{"rt_acr_sys_epoll_wait", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}}},
		),
	)
	allData := xaAppendFast(
		xaAcrRtDataIr(),
		xaAppendFast(xaAcrDioDataIr(), xaAppendFast(xaAcrReactorDataIr(), xaAcrParDataIr())),
	)
	allDlbls := xaAppendFast(
		xaAcrRtDataLabels(),
		xaAppendFast(xaAcrDioDataLabels(), xaAppendFast(xaAcrReactorDataLabels(), xaAcrParDataLabels())),
	)
	allRelocs := xaAppendFast(
		xaAcrRtRelocTargets(),
		xaAppendFast(
			xaAcrDioRelocTargets(),
			xaAppendFast(xaAcrReactorRelocTargets(), xaAcrParRelocTargets()),
		),
	)
	return xaAcrMkManifest(
		"xa_acr_runtime_dio_reactor_par",
		allForms,
		allSigs,
		nil,
		allAsm,
		allRoots,
		allData,
		allDlbls,
		allRelocs,
	)
}

// Compile user forms with the bundled ACR green-actor runtime into a packed static ELF64 binary.
// Rejects JIT-host programs fail-closed, runs audit/rewrite + preemption poll pass, live-lowers the
// validated ACR runtime manifest, tree-shakes stock runtime via merged refs, verifies every user
// function post-RA CFG when preempt-p is truthy, and emits extended static .data.
// local
// !caps: (!jit !io !try)
func xaAcrCompileUserForms(forms any, o2P any, preemptP any) any {
	s1 := xaAirM4bStage1User(forms, "all", true, true, o2P)
	topFn := nth(0, s1)
	fnLblMap0 := nth(1, s1)
	cmod0b := nth(2, s1)
	dataMap := nth(3, s1)
	lmod0 := nth(4, s1)
	usesJitP := nth(5, s1)
	bcloRefs0 := nth(6, s1)
	if alTruthy(usesJitP) {
		panic("acr-compile: JIT-host compilation is not supported by the ACR runtime")
	} else {
		passRes := xaAcrAuditAndRewriteMod(lmod0, cmod0b, bcloRefs0, preemptP)
		lmod1 := nth(0, passRes)
		bcloRefs1 := nth(1, passRes)
		fnLblMap := xaAcrParBcloFnLbls(xaAcrReactorBcloFnLbls(xaAcrDioBcloFnLbls(xaAcrRtBcloFnLbls(fnLblMap0))))
		man := xaAcrCFullManifest()
		manifest := xaAcrPrepareManifest(man)
		stockRaw := alTail(manifest)
		vr := alHead(manifest)
		if (!alTruthy(xaAcrOkP(vr))) {
			panic(alTail(vr))
		} else if (!(xaAcrManBridgeMap(man) == nil)) {
			panic("acr-compile: unexpected bridge-map in bundled ACR runtime manifest")
		} else {
			vv := alTail(vr)
			optData := nth(0, vv)
			optRforms0 := nth(1, vv)
			optSigs := nth(2, vv)
			optLbls := nth(3, vv)
			asmNorm := nth(4, vv)
			dataNorm0 := nth(5, vv)
			userLfuncs := xaAirModFuncs(lmod1)
			uRefs0 := xaAirRtShakeScanModFns(userLfuncs, nil)
			optUserRefs := func() any { if (bcloRefs1 == nil) { return uRefs0 }; return xaRevPrepend(bcloRefs1, uRefs0) }()
			asmOptRefs := xaAcrScanX64AsmRefs(asmNorm, nil)
			shaken := xaAcrShakeOptBundle(optRforms0, dataNorm0, asmOptRefs, optUserRefs, fnLblMap, "x86-64")
			optRforms := nth(0, shaken)
			dataNorm := nth(1, shaken)
			mergedSigs := xaAcrMergeMap(optSigs, nth(2, stockRaw))
			mergedLbls := xaAcrMergeMap(optLbls, nth(3, stockRaw))
			optFns0 := xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs)
			optFns := xaAirLFixEffectsOpts(optFns0, true)
			_asmOk := xaAcrCCheckAsmCalls(optFns, xaAcrManAsmRoots(man))
			optLmod := xaAirMkMod(xaAcrManName(man), optData, optFns, []any{"privileged"})
			ver := xaAirVerifyModOpts(optLmod, true)
			if (nth(0, ver) == nil) {
				panic(alCat("acr-compile: optional AIR verification failed: ", xaBeX64JoinErrs(nth(1, ver))))
			} else {
				uRefs1 := xaAirRtShakeScanModFns(optFns, uRefs0)
				asmRefs := xaAcrRtStockAsmRefs()
				uRefs := func() any { if (asmRefs == nil) { return uRefs1 }; return xaAppendFast(asmRefs, uRefs1) }()
				s2 := xaAirM4bStage2RtFromRefs(uRefs, cmod0b, nil, bcloRefs1, nil, nil)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				optDm := xaBeX64BuildDataMapLoop(optData, map[any]any{})
				opr := xaAcrCCompileOptFns(optFns, optData, mergedLbls, optDm, cmod0d, sst2)
				cmodOpt := xaCmodUpd(alHead(opr), _code, nil)
				sstOpt0 := alTail(opr)
				sstOpt := func() any { if (asmNorm == nil) { return sstOpt0 }; return xaStreamAddIr(asmNorm, 4194304, sstOpt0) }()
				fSp := xaAirSplitTopFn(userLfuncs, topFn, xaCmodXcmfuns(cmodOpt), nil, nil)
				fpr := xaAcrCCompileUserFns(
					alHead(fSp),
					xaAirModData(lmod1),
					fnLblMap,
					dataMap,
					cmodOpt,
					o2P,
					preemptP,
					sstOpt,
					0,
				)
				cmod1 := xaCmodUpd(nth(0, fpr), _code, nil)
				sst3 := nth(1, fpr)
				tpr := xaAcrCCompileTopFns(
					alTail(fSp),
					fnLblMap,
					dataMap,
					cmod1,
					o2P,
					preemptP,
					xaAirRaTargetX64(),
					nil,
					nth(2, fpr),
				)
				ipr := xaAirM4bCompileInitProgram(nth(0, tpr), topFn, sst3)
				modf := alHead(ipr)
				sstf := xaAirStreamIrs(nth(1, tpr), alTail(ipr))
				bcloRefsF := xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf))
				rtdata0 := xaAirM4bRtDataOpts(bcloRefsF, nil)
				mf := nth(2, tpr)
				rtdata := func() any { if (dataNorm == nil) { return rtdata0 }; return xaAppendFast(rtdata0, alCons([]any{xaOpId("align8")}, xaAcrCPatchMaxFrame(dataNorm, mf, nil))) }()
				udata := xaBuildUserData(modf)
				return xaStreamFinishElfOpts(sstf, rtdata, udata, 0, nil)
			}
		}
	}
}

// Compile user Alien forms with the preemptive ACR green-actor runtime at -O1 into a packed ELF64.
// !caps: (!jit !io !try)
func xaAcrCompileElfPacked(forms any) any {
	return xaAcrCompileUserForms(forms, nil, true)
}

// Compile user Alien forms with the preemptive ACR green-actor runtime at -O2 into a packed ELF64.
// !caps: (!jit !io !try)
func xaAcrCompileElfO2Packed(forms any) any {
	return xaAcrCompileUserForms(forms, true, true)
}

// Compile user Alien forms with the cooperative (no-preempt ablation) ACR runtime at -O1 into a packed ELF64.
// !caps: (!jit !io !try)
func xaAcrCompileElfCoopPacked(forms any) any {
	return xaAcrCompileUserForms(forms, nil, nil)
}

// Print one self-test result line cleanly regardless of whether the check returned a string or value.
// local
// !caps: !io
func xaAcrCShowSelftest(res any) any {
	return print(func() any { if stringp(res) { return res }; return alStr(res) }())
}

// True when the quad right after (label lbl) in normalized .data xs holds exactly v.
func xaAcrCQuadAfterP(xs any, lbl any, v any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return nil
	} else if (alEqual(alHead(alHead(xs)), 0) && alEqual(nth(1, alHead(xs)), lbl)) {
		return (alEqual(alHead(alHead(alTail(xs))), 46) && alEqual(nth(1, alHead(alTail(xs))), v))
	} else {
		return xaAcrCQuadAfterP(alTail(xs), lbl, v)
	}
}

// Self-test the green-stack frame accounting behind the guard margin: pushes, `sub rsp, +k`, `add rsp, -k`,
// `lea rsp, [rsp - k]`, `and rsp`, ignoring positive stack restores, running max, and fail-closed .data patching.
// !caps: (!try)
func xaAcrSelftestFrameGuard() any {
	ir := []any{
		[]any{0, "xfn_fg"},
		[]any{70, 11, 504},
		[]any{22, 4, 11},
		[]any{5, "be", "rt_sb_stack_err"},
		[]any{18, 5},
		[]any{1, 5, 4},
		[]any{20, 3},
		[]any{18, 3},
		[]any{20, 7},
		[]any{12, 4, 4096},
		[]any{11, 4, -64},
		[]any{11, 4, 64},
		[]any{14, 4, 4, -128},
		[]any{14, 4, 4, 128},
		[]any{31, 4, -16},
		[]any{9, "rt_acr_poll"},
		[]any{1, 4, 5},
		[]any{19, 5},
		[]any{21},
	}
	fb := xaAcrCFrameBytes(ir, 8)
	mf := xaAcrCMaxFrame(xaAcrCMaxFrame(0, ir), []any{[]any{21}})
	dn := xaNormInsts(xaAcrRtDataIr())
	pd := xaAcrCPatchMaxFrame(dn, 12345, nil)
	miss := xaTry(
		func() any {
			return xaAcrCPatchMaxFrame([]any{[]any{0, "acr_other"}, []any{46, 0}}, 1, nil)
		},
	)
	if (!(alEqual(fb, 4344))) {
		panic(alCat("acr-frame-guard-selftest: frame bytes ", alStr(fb), " != 4344"))
	} else if (!(alEqual(mf, 4344))) {
		panic(alCat("acr-frame-guard-selftest: max frame ", alStr(mf), " != 4344"))
	} else if (!(alTruthy(xaAcrCQuadAfterP(pd, "acr_max_frame", 12345)))) {
		panic("acr-frame-guard-selftest: acr_max_frame was not patched")
	} else if (!(alEqual(xaListLen(pd), xaListLen(dn)))) {
		panic("acr-frame-guard-selftest: patch changed the .data length")
	} else if (vecp(miss) && alEq(alAt(miss, 0), alSym("ok"))) {
		panic("acr-frame-guard-selftest: missing acr_max_frame label accepted")
	} else {
		return "acr-frame-guard-selftest ok (frame=4344, patch + fail-closed)"
	}
}

// Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
// par, green-stack frame-guard accounting, and opt-in soft-real-time QoS).
// !caps: (!jit !io !try)
func xaAcrSelftestAll() any {
	r1 := xaAcrSelftestManifest()
	_1 := xaAcrCShowSelftest(r1)
	r2 := xaAcrSelftestAsmSignature()
	_2 := xaAcrCShowSelftest(r2)
	r3 := xaAcrSelftestRuntime()
	_3 := xaAcrCShowSelftest(r3)
	r4 := xaAcrSelftestDirtyIo()
	_4 := xaAcrCShowSelftest(r4)
	r5 := xaAcrSelftestReactor()
	_5 := xaAcrCShowSelftest(r5)
	r6 := xaAcrSelftestPass()
	_6 := xaAcrCShowSelftest(r6)
	r7 := xaAcrSelftestPar()
	_7 := xaAcrCShowSelftest(r7)
	r8 := xaAcrSelftestFrameGuard()
	_8 := xaAcrCShowSelftest(r8)
	r9 := xaAcrSelftestRtQos()
	_9 := xaAcrCShowSelftest(r9)
	return "acr-selftest-all ok (9/9)"
}

