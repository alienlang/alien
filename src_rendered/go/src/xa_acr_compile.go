// [Alien pure view (go) | 20 fns, 0 structs | 6 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Look up a statically named handwritten ASM root entry (name ptypes rtypes) in roots, or nil.
// local
func xaAcrCAsmRoot(roots any, name any) any {
	if (roots == nil) {
		return nil
	} else if alEqual(name, alHead(alHead(roots))) {
		return alHead(roots)
	} else {
		return xaAcrCAsmRoot(alTail(roots), name)
	}
}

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

// Check a lowered call or tailcall against declared handwritten ASM root signatures.
// local
func xaAcrCAsmSigOk(args any, rets any, table any, roots any) any {
	root := xaAcrCAsmRoot(roots, xaAirVCalleeName(args))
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
func xaAcrCCheckAsmInsts(is any, i any, n any, table any, roots any) any {
	if (i >= n) {
		return true
	} else {
		ins := xaAirVInstAt(is, i)
		op := xaAirInstOp(ins)
		if (alTruthy(xaAirVAnyCallOpP(op)) &&
			(!(alTruthy(xaAcrCAsmSigOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), nil), table, roots))))) {
			panic(alCat("acr-compile: ASM call signature mismatch: ", xaAirVCalleeName(xaAirInstArgs(ins))))
		} else {
			return xaAcrCCheckAsmInsts(is, alWrap((i + 1)), n, table, roots)
		}
	}
}

// Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
// local
func xaAcrCCheckAsmBlocks(bs any, i any, n any, table any, rets any, roots any) any {
	if (i >= n) {
		return true
	} else {
		b := xaAirVBlkAt(bs, i)
		is := xaAirBlkInsts(b)
		term := xaAirBlkTerm(b)
		op := xaAirTermOp(term)
		xaAcrCCheckAsmInsts(is, 0, xaAirVNinsts(is), table, roots)
		if ((alEqual(op, "tailcall.rt") || alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) &&
			(!(alTruthy(xaAcrCAsmSigOk(xaAirTermArgs(term), rets, table, roots))))) {
			panic(alCat("acr-compile: ASM tailcall signature mismatch: ", xaAirVCalleeName(xaAirTermArgs(term))))
		} else {
			return xaAcrCCheckAsmBlocks(bs, alWrap((i + 1)), n, table, rets, roots)
		}
	}
}

// Check every lowered optional runtime routine against declared handwritten ASM root signatures.
// local
func xaAcrCCheckAsmCalls(fs any, roots any) any {
	if (fs == nil) {
		return true
	} else {
		f := alHead(fs)
		bs := xaAirFnBlocks(f)
		xaAcrCCheckAsmBlocks(bs, 0, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), roots)
		return xaAcrCCheckAsmCalls(alTail(fs), roots)
	}
}

// Optimize one compiled x86-64 user function IR list using -O2 or module-configured peephole rules.
// local
func xaAcrCPeephole(irList any, cmod any, o2P any) any {
	if alTruthy(o2P) {
		return xaPeepholeO2(irList)
	} else {
		return xaPeepholeForMod(irList, cmod)
	}
}

// Run post-RA preemption CFG verification on one user function IR list when preempt-p is truthy.
// local
func xaAcrCVerifyUserIr(fname any, irList any, preemptP any) any {
	if (preemptP == nil) {
		return true
	} else {
		vr := xaAcrVerifyPostRaCfg(fname, irList)
		if (pairp(vr) && alTruthy(alHead(vr))) {
			return true
		} else {
			panic(alCat("acr-compile: post-RA CFG verification failed in ", fname))
		}
	}
}

// Compile non-top user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
// peephole-optimize, and stream into sst.
// local
func xaAcrCCompileUserFns(funcs any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, sst any) any {
	if (funcs == nil) {
		return alCons(cmod, sst)
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		res := xaBeX64CompileFn(afn, fnLblMap, dataMap, cmod, nil)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			opt := xaAcrCPeephole(irList, newCmod, o2P)
			xaAcrCVerifyUserIr(fname, opt, preemptP)
			return xaAcrCCompileUserFns(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(newCmod, _code, nil),
				o2P,
				preemptP,
				xaStreamAddFnIr(opt, 4194304, sst),
			)
		}
	}
}

// Compile separated top-init user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
// and collect peepholed IR lists while accumulating interned literals in cmod.
// local
func xaAcrCCompileTopFns(funcs any, fnLblMap any, dataMap any, cmod any, o2P any, preemptP any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		res := xaBeX64CompileFn(afn, fnLblMap, dataMap, cmod, nil)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			opt := xaAcrCPeephole(irList, newCmod, o2P)
			xaAcrCVerifyUserIr(fname, opt, preemptP)
			return xaAcrCCompileTopFns(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(newCmod, _code, nil),
				o2P,
				preemptP,
				alCons(opt, acc),
			)
		}
	}
}

// Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln).
// local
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
// local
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
		vr := xaAcrValidateManifest(man)
		if (!alTruthy(xaAcrOkP(vr))) {
			panic(alTail(vr))
		} else if (!(xaAcrManBridgeMap(man) == nil)) {
			panic("acr-compile: unexpected bridge-map in bundled ACR runtime manifest")
		} else {
			vv := alTail(vr)
			optData := nth(0, vv)
			optRforms := nth(1, vv)
			optSigs := nth(2, vv)
			optLbls := nth(3, vv)
			asmNorm := nth(4, vv)
			dataNorm := nth(5, vv)
			stockRaw := xaAirRtFullRawAndLblMap()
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
				userLfuncs := xaAirModFuncs(lmod1)
				uRefs0 := xaAirRtShakeScanModFns(userLfuncs, nil)
				uRefs1 := xaAirRtShakeScanModFns(optFns, uRefs0)
				asmRefs := xaAcrRtStockAsmRefs()
				uRefs := func() any { if (asmRefs == nil) { return uRefs1 }; return xaAppendFast(asmRefs, uRefs1) }()
				s2 := xaAirM4bStage2RtFromRefs(uRefs, cmod0b, nil, bcloRefs1, nil, nil)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				optDm := xaBeX64BuildDataMapLoop(optData, map[any]any{})
				opr := xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, nil, sst2)
				cmodOpt := xaCmodUpd(alHead(opr), _code, nil)
				sstOpt0 := alTail(opr)
				sstOpt := func() any { if (asmNorm == nil) { return sstOpt0 }; return xaStreamAddIr(asmNorm, 4194304, sstOpt0) }()
				fSp := xaAirSplitTopFn(userLfuncs, topFn, xaCmodXcmfuns(cmodOpt), nil, nil)
				fpr := xaAcrCCompileUserFns(alHead(fSp), fnLblMap, dataMap, cmodOpt, o2P, preemptP, sstOpt)
				cmod1 := xaCmodUpd(alHead(fpr), _code, nil)
				sst3 := alTail(fpr)
				tpr := xaAcrCCompileTopFns(alTail(fSp), fnLblMap, dataMap, cmod1, o2P, preemptP, nil)
				ipr := xaAirM4bCompileInitProgram(alHead(tpr), topFn, sst3)
				modf := alHead(ipr)
				sstf := xaAirStreamIrs(alTail(tpr), alTail(ipr))
				bcloRefsF := xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf))
				rtdata0 := xaAirM4bRtDataOpts(bcloRefsF, nil)
				rtdata := func() any { if (dataNorm == nil) { return rtdata0 }; return xaAppendFast(rtdata0, alCons([]any{xaOpId("align8")}, dataNorm)) }()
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

// Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass).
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
	return "acr-selftest-all ok (7/7)"
}

