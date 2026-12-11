// [Alien pure view (go) | 92 fns, 0 structs | 21 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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

// Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
// local
func xaAirM4bQsRoots(qsCells any) any {
	if (qsCells <= 0) {
		return nil
	} else if (qsCells >= 65536) {
		return []any{"rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"}
	} else {
		return []any{"rt_w2s_qs_pf_kick"}
	}
}

// Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
// deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
func xaAirM4bUnpackFusedLoop(rawVec any, idx any, n any, chunksRev any, jitP any, bseen any, bacc any, rseen any, racc any, qsCells any) any {
	if (idx >= n) {
		return []any{xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, qsCells}
	} else {
		it := alAt(rawVec, idx)
		pch := nth(0, it)
		cjit := nth(1, it)
		cbclos := nth(2, it)
		crefs := nth(3, it)
		njit := alOr(jitP, func() any { return cjit })
		cquos := nth(9, pch)
		nqs := func() any { if alTruthy(njit) { return qsCells }; return xaAirM4bQsCellsSum(cquos, qsCells) }()
		qrefs0 := func() any { if (alTruthy(njit) || (nth(8, pch) == nil)) { return nil }; return []any{"rt_cstr_to_num"} }()
		qrefs := func() any { if alTruthy(njit) { return nil }; return xaAirRtScanQuosRoots(cquos, nil, qrefs0) }()
		crefs1 := func() any { if (qrefs == nil) { return crefs }; return xaRevPrepend(qrefs, crefs) }()
		br := func() any { if alTruthy(njit) { return alCons(bseen, bacc) }; return xaAirM4bDedupRefsLoop(cbclos, bseen, bacc) }()
		rr := func() any { if alTruthy(njit) { return alCons(rseen, racc) }; return xaAirM4bDedupRefsLoop(crefs1, rseen, racc) }()
		return xaAirM4bUnpackFusedLoop(
			rawVec,
			alWrap((idx + 1)),
			n,
			alCons(pch, chunksRev),
			njit,
			alHead(br),
			alTail(br),
			alHead(rr),
			alTail(rr),
			nqs,
		)
	}
}

// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
func xaAirM4bSelectRtRaw(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any) any {
	return xaAirM4bSelectRtRawIndexed(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, nil)
}

// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
func xaAirM4bSelectRtRawIndexed(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any) any {
	return xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, nil, true)
}

// Select the runtime using the fused wave's preparation `prep` when available.
func xaAirM4bSelectRtRawPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any, prep any, compactP any) any {
	if alTruthy(usesJitP) {
		if alTruthy(xaAirM4bTmplHaveP()) {
			return xaCompRtFullFast()
		} else {
			return xaAirRtFullRawAndLblMap()
		}
	} else {
		cliMainP := xaAirM4bMainExportP(cmod0b)
		ddP := alOr(
			xaAirRtInListP("rt_b_cli_args", uRefs),
			func() any {
				return xaAirRtInListP("rt_clo_cli_args", bcloRefs0)
			},
		)
		bcloFns := xaAirM4bBcloTargetFns(bcloRefs0, bcloTbl, nil)
		initQ := xaAirRtScanQuosRoots(
			xaCmodXcmquos(cmod0b),
			nil,
			func() any { if (xaCmodXcmbigord(cmod0b) == nil) { return nil }; return []any{"rt_cstr_to_num"} }(),
		)
		qExtra := func() any {
			if pairp(hasQuosP) {
				return hasQuosP
			} else if (hasQuosP == nil) {
				return nil
			} else {
				return []any{
					"rt_w2s_qs_prefault",
					"rt_w2s_qs_pf_kick",
					"rt_w2p_alloc_vec_nil",
					"rt_b_cons",
					"rt_b_map_from_pairs",
					"rt_f64_box",
					"rt_cstr_to_num",
				}
			}
		}()
		uAll := xaAppendFast(bcloFns, xaAppendFast(initQ, qExtra))
		er0 := func() any {
			if alTruthy(compactP) {
				sb := xaAirM4bStaticRtRootsCompact(ddP)
				s1 := func() any { if alTruthy(cliMainP) { return sb }; return xaRevPrepend(xaAirM4bGenericCliRoots(), sb) }()
				return xaRevPrepend(uAll, s1)
			} else {
				return xaRevPrepend(
					qExtra,
					alCons("rt_cstr_to_num", alCons("rt_f64_box", alCons("rt_w2p_alloc_vec_nil", xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, nil)))),
				)
			}
		}()
		roots := func() any { if alTruthy(cliMainP) { return er0 }; return xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, er0, compactP) }()
		daemonP := xaAirM4bDaemonExportP(cmod0b)
		allZeroP := alAnd((!alTruthy(cliMainP)), func() any { return xaAirM4bExportsAllZeroP(cmod0b) })
		hasReplP := alAnd((!alTruthy(cliMainP)), func() any { return xaAirM4bExportsHasReplStepP(cmod0b) })
		alts := func() any { if alTruthy(compactP) { return xaAirRtCompactElfAltsExt(uRefs, uAll, roots, daemonP, cmod0b, cliMainP, allZeroP, hasReplP) }; return nil }()
		parP := alOr(xaAirRtRefsUseParP(uRefs), func() any { return xaAirRtRefsUseParP(roots) })
		linkMode := func() any { if alTruthy(compactP) { return alCons(alSym("compact"), alts) }; return true }()
		fast := func() any { if ((index == nil) || alTruthy(xaCmodSandboxP(cmod0b))) { return nil }; return xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, alts, parP) }()
		if (!(fast == nil)) {
			return fast
		} else {
			r1 := xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index)
			v1 := nth(4, r1)
			if (alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v1)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", v1))))) {
				return xaAirRtShakenRawFromRefsOpts(
					"x86-64",
					uRefs,
					alCons("rt_sandbox_worker_main", roots),
					linkMode,
					index,
				)
			} else {
				return r1
			}
		}
	}
}

// Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
// local
func xaAirM4bSelectRtTmplAlts(index any, uRefs any, roots any, bcloTbl any, prep any, compactP any, alts any, parP any) any {
	li := xaAirM4bTmplStandaloneLinkInfoAlts(index, alts)
	if (li == nil) {
		return nil
	} else {
		rnames := alHead(li)
		recs := nth(2, li)
		wl0 := func() any { if alTruthy(compactP) { return xaRevPrepend(xaAirRtCompactCoreRoots(), xaRevPrepend(roots, uRefs)) }; return xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs))) }()
		seed := func() any {
			if ((!alTruthy(compactP)) &&
				(!(prep == nil)) &&
				(!(alAt(prep, 4) == nil)) &&
				alEq(compactP, alAt(prep, 7)) &&
				(!alTruthy(parP))) {
				return alAt(prep, 4)
			} else {
				return map[any]any{}
			}
		}()
		v0 := xaAirM4bTmplReach(wl0, seed, recs, alHead(alTail(li)), bcloTbl, index)
		v1 := func() any {
			if ((!(v0 == nil)) &&
				alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", v0))))) {
				return xaAirM4bTmplReach([]any{"rt_sandbox_worker_main"}, v0, recs, alHead(alTail(li)), bcloTbl, index)
			} else {
				return v0
			}
		}()
		kept := func() any { if (v1 == nil) { return nil }; return xaAirM4bTmplKept(rnames, v1, recs, nil) }()
		if (xaListLen(kept) < 2) {
			return nil
		} else if (prep == nil) {
			return []any{xaCompRtLiveDataSelect(v1), kept, nil, nil, v1}
		} else {
			live := xaAirRtLiveDataItems(alAt(prep, 1), v1, nil, nil)
			return []any{alHead(live), kept, nil, nil, v1, []any{alTail(live)}}
		}
	}
}

// Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
func xaAirM4bSelectRtTmpl(index any, uRefs any, roots any, bcloTbl any, prep any, compactP any) any {
	return xaAirM4bSelectRtTmplAlts(
		index,
		uRefs,
		roots,
		bcloTbl,
		prep,
		compactP,
		func() any { if alTruthy(compactP) { return xaAirRtStandaloneJitAlts() }; return nil }(),
		true,
	)
}

// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
func xaAirM4bStage2RtFromRefs(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, compactP any) any {
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		jitNoteP,
		nil,
		compactP,
		nil,
	)
}

// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
func xaAirM4bStage2RtPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, prep any, compactP any) any {
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		jitNoteP,
		prep,
		compactP,
		nil,
	)
}

// `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
// local
func xaAirM4bStage2RtPrepTbl(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, prep any, compactP any, bcloTbl0 any) any {
	bcloTbl := func() any { if (bcloTbl0 == nil) { return xaAirRtBcloTable() }; return bcloTbl0 }()
	index := func() any { if (prep == nil) { return xaCompTmplIndexFast(xaAirM4bTmplTexts(), xaCmodO2P(cmod0b)) }; return alAt(prep, 5) }()
	raw := xaAirM4bSelectRtRawPrep(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		bcloTbl,
		index,
		prep,
		compactP,
	)
	rtData := nth(0, raw)
	rtRforms := nth(1, raw)
	rtFnLblMap := nth(3, raw)
	rtKept := func() any { if alTruthy(usesJitP) { return nil }; return nth(4, raw) }()
	cliMainP := alAnd((!alTruthy(usesJitP)), func() any { return xaAirM4bMainExportP(cmod0b) })
	trampIr := func() any { if (alTruthy(compactP) && (!alTruthy(usesJitP))) { return xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, rtKept, uRefs, bcloRefs0)) }; return xaAirM4bTrampolineIrOpts(cliMainP) }()
	sst1a := xaStreamAddIr(
		trampIr,
		4194304,
		xaStreamNew(
			func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return xaElfCodeOff() }(),
			nil,
		),
	)
	sst1 := func() any {
		if alTruthy(usesJitP) {
			return xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
		} else {
			stubs := xaAirM4bNonjitStubsIr(rtKept)
			if (stubs == nil) {
				return sst1a
			} else {
				return xaStreamAddIr(stubs, 4194304, sst1a)
			}
		}
	}()
	rpr := xaAirParLowerCompileRt(
		rtRforms,
		"x86-64",
		nth(2, raw),
		func() any { if alTruthy(usesJitP) { return nil }; return bcloTbl }(),
		rtData,
		rtFnLblMap,
		nil,
		cmod0b,
		sst1,
		index,
	)
	cmod0d := nth(0, rpr)
	sst2a := nth(1, rpr)
	sst2 := func() any {
		if alTruthy(usesJitP) {
			return sst2a
		} else {
			return []any{
				alHead(sst2a),
				xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1, sst2a)),
				nth(2, sst2a),
			}
		}
	}()
	bcloRefs := func() any {
		if alTruthy(usesJitP) {
			return mapKeys(bcloTbl)
		} else if pairp(nth(5, raw)) {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2, rpr), alHead(nth(5, raw))))
		} else {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2, rpr), rtData, nil, bcloTbl))
		}
	}()
	jitSyms := func() any {
		if alTruthy(usesJitP) {
			rtData0 := xaAirM4bRtDataOptsTbl(bcloRefs, nil, bcloTbl)
			defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
			return xaAirRtFilterDefinedSyms(xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()), defLbls, nil)
		} else {
			return nil
		}
	}()
	return []any{cmod0d, sst2, bcloRefs, jitSyms, cliMainP, rtKept}
}

// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
func xaAirM4bParVhlChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureClo := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		return lr
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		lfuncs := xaAirParVhlList(hfuncs, dataKinds, nil, nil)
		return xaAirOk(alCons(lfuncs, chunkData))
	}
}

// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
func xaAirM4bStage1User(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaAirM4bStage1UserMt(forms, capsStr, shk, pure, o2, nil)
}

// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMt(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any) any {
	return xaAirM4bStage1UserMtOpts(forms, capsStr, shk, pure, o2, mtOpts, nil)
}

// Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMtOpts(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any, preemptP any) any {
	return xaAirM4bStage1UserMtFpc(forms, capsStr, shk, pure, o2, mtOpts, preemptP, nil)
}

// `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMtFpc(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any, preemptP any, fpContract any) any {
	cmod00 := func() any {
		if (mtOpts == nil) {
			return xaXaoCmodFpContractMode(
				xaAirPrepCmodOpts(forms, capsStr, shk, nil, pure, o2, nil, nil, true),
				fpContract,
			)
		} else {
			return xaXaoCmodFpContractMode(
				xaAirPrepCmodCore(
					forms,
					capsStr,
					shk,
					nil,
					pure,
					o2,
					nil,
					nil,
					true,
					xaAirCliTcMode(),
					nil,
					nil,
					mtOpts,
				),
				fpContract,
			)
		}
	}()
	cmod0 := func() any { if alTruthy(preemptP) { return xaCmodWithAcrPreempt(cmod00) }; return cmod00 }()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	parP := ((sb == nil) && (verifyP == nil) && (nF0 >= 160) && (xaAirWproofModuleProposalsP(cmod0) == nil))
	resPr := func() any {
		if alTruthy(parP) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				defs := nth(1, alTail(sr))
				pureClo := xaAirLCmodPureCloP(cmod0, true)
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				tasks := xaAirSplitChunksLoop(
					defs,
					0,
					nworkers,
					qd,
					rd,
					0,
					1000000,
					fnSigs,
					topFn,
					pureClo,
					nil,
					nil,
					nil,
				)
				resVec := pmapVec(xaAirM4bParVhlChunk, tasks)
				mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
				lfuncs := alHead(mpr)
				modData := alTail(mpr)
				fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
				cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
				dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
				lmod := xaAirMkMod("module", modData, lfuncs, []any{"target-independent"})
				return []any{fnLblMap, cmod0b, dataMap, lmod}
			}
		} else {
			lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
			hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
			modData := xaAirModData(hmod)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			lmod := xaAirOptCompileHmod(nil, hmod)
			lfuncs := xaAirModFuncs(lmod)
			fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
			cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
			return []any{fnLblMap, cmod0b, dataMap, lmod}
		}
	}()
	fnLblMap := nth(0, resPr)
	cmod0b := nth(1, resPr)
	dataMap := nth(2, resPr)
	lmod := nth(3, resPr)
	_verify := func() any { if alTruthy(verifyP) { return xaAirM4bVerifyUser(lmod) }; return true }()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	return []any{topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0}
}

// Abort before emission if user AIR violates the module verifier's unprivileged rules.
func xaAirM4bVerifyUser(lmod any) any {
	return xaAirM4bRequireVerified(xaAirVerifyModOpts(lmod, nil))
}

// Convert a verifier failure into a compiler diagnostic before any user code emission.
func xaAirM4bRequireVerified(res any) any {
	if alTruthy(alHead(res)) {
		return true
	} else {
		panic(xaAirDrvJoinErrs(nth(1, res), ""))
	}
}

// Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
// local
func xaAirM4bModInitRoots(lfuncs any, modData any) any {
	return xaAirRtScanModDataRoots(
		modData,
		true,
		func() any { if alTruthy(xaAirRtScanFnsImmfP(lfuncs)) { return []any{"rt_b_f64"} }; return nil }(),
	)
}

// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
// local
func xaAirM4bRtDataForLiveTbl(bcloRefs any, jitSyms any, usesJitP any, sst any, udata any, bcloTbl any) any {
	live := func() any { if alTruthy(usesJitP) { return nil }; return xaAirM4bCollectUdataLbls(udata, xaAirM4bCollectCodeaccLbls(nth(2, sst), map[any]any{})) }()
	return xaAirM4bRtDataShakenTbl(bcloRefs, jitSyms, live, bcloTbl)
}

// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
// local
func xaAirM4bRtDataForLive(bcloRefs any, jitSyms any, usesJitP any, sst any, udata any) any {
	return xaAirM4bRtDataForLiveTbl(bcloRefs, jitSyms, usesJitP, sst, udata, nil)
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
// local
func xaAirM4bStage2RtOptsTbl(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any, bcloTbl any) any {
	lfuncs := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirModFuncs(lmod) }()
	uRefs := func() any { if (lfuncs == nil) { return nil }; return xaAirRtShakeScanModFns(lfuncs, nil) }()
	qRoots := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirM4bModInitRoots(lfuncs, xaAirModData(lmod)) }()
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		qRoots,
		jitNoteP,
		nil,
		true,
		bcloTbl,
	)
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
func xaAirM4bStage2RtOpts(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any) any {
	return xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, nil)
}

// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
// Get the named export's membership without rebuilding the full ordered exports list.
func xaAirM4bJitNoteP(usesJitP any, cmod any) any {
	return alAnd(
		usesJitP,
		func() any {
			return alAnd(
				xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)),
				func() any {
					return alAnd(
						xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)),
						func() any {
							return func() any {
								exports := xaCmodXcmexports(cmod)
								if (exports == nil) {
									return (xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) == nil)
								} else {
									return xaStrInListP("xa-jit-compile", exports)
								}
							}()
						},
					)
				},
			)
		},
	)
}

// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
func xaAirM4bStage3Compile(lfuncs any, fnLblMap any, dataMap any, cmod0d any, topFn any, sst2 any) any {
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), nil, nil)
	fpr := xaAirParCompileFns(alHead(fSp), nil, fnLblMap, dataMap, cmod0d, nil, sst2)
	cmod1 := xaCmodUpd(alHead(fpr), _code, nil)
	sst3 := alTail(fpr)
	tpr := xaAirCompileTopIrs(alTail(fSp), fnLblMap, dataMap, cmod1, nil, nil)
	ipr := xaAirM4bCompileInitProgram(alHead(tpr), topFn, sst3)
	modf := alHead(ipr)
	sstf := xaAirStreamIrs(alTail(tpr), alTail(ipr))
	return alCons(modf, sstf)
}

// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	hd := xaAirPrepCmodHead(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		true,
		xaAirCliTcMode(),
		nil,
		nil,
		nil,
	)
	return xaAirM4bElfFromPrep(alAt(hd, 0), alAt(hd, 1), o2, prof)
}

// Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
// !caps: (!jit !io !try)
func xaAirM4bElfFromPrep(mod1c any, mres0 any, o2 any, prof any) any {
	mod := xaXaoCmodFpContract(mod1c)
	if alTruthy(xaCliVerifyIrP()) {
		return xaAirM4bVerifiedCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof)
	} else {
		r := xaTry(
			func() any {
				return xaAirM4bOverlapElf(mod, mres0, o2, prof)
			},
		)
		if alEqual(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof)
		}
	}
}

// Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` or `-O1` plan and optimization decisions, then one
// sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
// !caps: (!jit !try)
func xaAirM4bVerifiedCmodElf(cmod any, prof any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	o2 := xaCmodO2P(cmod)
	noInl := xaAirM4bNoInlineP(cmod, prof)
	canOpt := ((!alTruthy(xaCmodSandboxP(cmod))) && (noInl == nil))
	inlineP := alAnd(o2, func() any { return canOpt })
	o1OptP := alAnd(
		(!alTruthy(o2)),
		func() any {
			return alAnd(
				canOpt,
				func() any {
					return ((alWrap((xaListLen(xaCmodXcmfunord(cmod)) + xaListLen(xaCmodXcmtops(cmod)))) <= 4096) &&
						(!alTruthy(xaAirM4bPreJitP(cmod))))
				},
			)
		},
	)
	plan := func() any {
		if alTruthy(inlineP) {
			return xaAirM4bInlinePlan(cmod)
		} else if alTruthy(o1OptP) {
			return xaAirM4bO1InlinePlan(cmod)
		} else {
			return map[any]any{}
		}
	}()
	if (alTruthy(inlineP) && (alLen(plan) > 0)) {
		pk := xaAirM4bO2InlinePick(cmod, plan, topFn)
		return xaAirM4bFinishHmodIr(
			nth(0, pk),
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", nth(2, pk), nth(1, pk), []any{"target-independent"}),
			true,
		)
	} else if (alTruthy(o1OptP) && ((alLen(plan) > 0) || alTruthy(xaAirM4bO1HasRmvP(cmod)))) {
		pk := xaAirM4bO1OptPick(cmod, plan, topFn)
		return xaAirM4bFinishHmodIr(
			nth(0, pk),
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", nth(2, pk), nth(1, pk), []any{"target-independent"}),
			true,
		)
	} else {
		lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmodIr(cmod, topFn, prof, inlineP, noInl, hmod, true)
	}
}

// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// !caps: (!jit !try)
func xaAirM4bOverlapElf(mod1c any, mres0 any, o2 any, prof any) any {
	chk0 := func() any { if (alTruthy(o2) && alTruthy(xaO2PrecheckAppliesP(mod1c))) { return []any{alSym("o2pre"), mod1c, mres0} }; return nil }()
	tl := xaAirPrepCmodTail(mod1c, mres0, o2, (!(chk0 == nil)), (chk0 == nil))
	chk := func() any { if (chk0 == nil) { return alTail(tl) }; return chk0 }()
	return xaCompileAirM4bCmodElfChk(alHead(tl), prof, chk)
}

// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
func xaAirM4bJitBiNameP(nm any) any {
	return (alEqual(nm, "xa-jit-call") ||
		alEqual(nm, "xa-jit-sandbox") ||
		alEqual(nm, "xa-jit-sandbox-stats") ||
		alEqual(nm, "xa-jit-sandbox-isolated"))
}

// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
func xaAirM4bSexpHasJitBiP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alTruthy(xaAirM4bJitBiNameP(alStr(x))) {
				return true
			} else {
				return xaAirM4bSexpHasJitBiP(rem)
			}
		} else if pairp(x) {
			return xaAirM4bSexpHasJitBiP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaAirM4bSexpHasJitBiP(rem)
		}
	}
}

// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
func xaAirM4bPushElems(xs any, stk any) any {
	if pairp(xs) {
		return xaAirM4bPushElems(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return stk
	}
}

// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
func xaAirM4bScanLetBnds(bnds any, stk any) any {
	if (pairp(bnds) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(bnds)) {
		b := alHead(bnds)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(b)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanLetBnds(alTail(bnds), xaAirM4bPushElems(alTail(b), stk))
		}
	} else {
		return xaAirM4bScanLetBnds(alTail(bnds), stk)
	}
}

// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
func xaAirM4bScanMatchArms(arms any, stk any) any {
	if (pairp(arms) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(arms)) {
		arm := alHead(arms)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(arm)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanMatchArms(alTail(arms), xaAirM4bPushElems(alTail(arm), stk))
		}
	} else {
		return xaAirM4bScanMatchArms(alTail(arms), stk)
	}
}

// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
func xaAirM4bPushCondCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCondCls(alTail(cls), xaAirM4bPushElems(alHead(cls), stk))
	} else {
		return xaAirM4bPushCondCls(alTail(cls), stk)
	}
}

// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
func xaAirM4bPushCaseCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCaseCls(alTail(cls), xaAirM4bPushElems(alTail(alHead(cls)), stk))
	} else {
		return xaAirM4bPushCaseCls(alTail(cls), stk)
	}
}

// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
func xaAirM4bExprJitScan(stk any, found any) any {
	if (stk == nil) {
		return found
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xaAirM4bExprJitScan(rem, found)
		} else {
			hd := alHead(x)
			tl := alTail(x)
			if (!symbolp(hd)) {
				return xaAirM4bExprJitScan(alCons(hd, xaAirM4bPushElems(tl, rem)), found)
			} else if alEq(hd, alSym("quote")) {
				return xaAirM4bExprJitScan(rem, found)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*")) || alEq(hd, alSym("par-let"))) && pairp(tl)) {
				br := xaAirM4bScanLetBnds(alHead(tl), xaAirM4bPushElems(alTail(tl), rem))
				if alTruthy(alHead(br)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(br), found)
				}
			} else if ((alEq(hd, alSym("lambda")) || alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(tl)) {
				if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(tl)})) {
					return nil
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(alTail(tl), rem), found)
				}
			} else if (alEq(hd, alSym("match")) && pairp(tl)) {
				mr := xaAirM4bScanMatchArms(alTail(tl), alCons(alHead(tl), rem))
				if alTruthy(alHead(mr)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(mr), found)
				}
			} else if alEq(hd, alSym("cond")) {
				return xaAirM4bExprJitScan(xaAirM4bPushCondCls(tl, rem), found)
			} else if (alEq(hd, alSym("case")) && pairp(tl)) {
				return xaAirM4bExprJitScan(xaAirM4bPushCaseCls(alTail(tl), alCons(alHead(tl), rem)), found)
			} else {
				hn := alStr(hd)
				if alEqual(hn, "__xa_vec_lit") {
					return xaAirM4bExprJitScan(rem, found)
				} else if ((!(alEqual(hn, "xa-jit-call"))) && alTruthy(xaAirM4bJitBiNameP(hn))) {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), true)
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), found)
				}
			}
		}
	}
}

// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
func xaAirM4bDefunsJitCallP(names any, funs any) any {
	if (names == nil) {
		return nil
	} else {
		frec := alTail(xaSbGet(alHead(names), funs))
		pnames := xaParamNamesList(nth(2, frec), nil)
		if ((!alTruthy(xaAirM4bSexpHasJitBiP(pnames))) && alTruthy(xaAirM4bExprJitScan(nth(3, frec), nil))) {
			return true
		} else {
			return xaAirM4bDefunsJitCallP(alTail(names), funs)
		}
	}
}

// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
func xaAirM4bPreJitP(cmod0 any) any {
	funs0 := xaCmodXcmfuns(cmod0)
	if ((!(xaSbGet("xa-jit-compile", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-compile-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile_sandbox", funs0) == nil))) {
		return true
	} else if ((!(xaSbGet("xa-jit-call", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-stats", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-isolated", funs0) == nil))) {
		return nil
	} else if alTruthy(xaAirM4bExprJitScan(xaCmodXcmtops(cmod0), nil)) {
		return true
	} else {
		return xaAirM4bDefunsJitCallP(xaCmodXcmfunord(cmod0), funs0)
	}
}

// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
func xaAirM4bOpsJitP(ops any) any {
	if (ops == nil) {
		return nil
	} else {
		o := alHead(ops)
		if (pairp(o) &&
			alEq(alHead(o), alSym("imm-sym")) &&
			alTruthy(xaAirM4bFullRuntimeRefP(alStr(nth(1, o))))) {
			return true
		} else {
			return xaAirM4bOpsJitP(alTail(ops))
		}
	}
}

// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
func xaAirM4bInstsJitP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirM4bOpsJitP(xaAirInstArgs(alAt(insts, i)))) {
		return true
	} else {
		return xaAirM4bInstsJitP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block of a lowered AIR function references a JIT runtime symbol.
func xaAirM4bBlksJitP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		b := alAt(blks, i)
		ins := xaAirBlkInsts(b)
		if (alTruthy(xaAirM4bInstsJitP(ins, 0, alLen(ins))) ||
			alTruthy(xaAirM4bOpsJitP(xaAirTermArgs(xaAirBlkTerm(b))))) {
			return true
		} else {
			return xaAirM4bBlksJitP(blks, alWrap((i + 1)), n)
		}
	}
}

// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
func xaAirM4bHfuncsJitP(fns any) any {
	if (fns == nil) {
		return nil
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		if (alTruthy(xaAirRtJitFnNameP(xaAirFnName(fn))) ||
			alTruthy(xaAirM4bBlksJitP(blks, 0, alLen(blks)))) {
			return true
		} else {
			return xaAirM4bHfuncsJitP(alTail(fns))
		}
	}
}

// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
func xaAirM4bParFusedHfuncChunk(task any) any {
	baseId := nth(0, task)
	chunkHfuncs := nth(1, task)
	cmodw := nth(2, task)
	dataKinds := nth(3, task)
	flmIn := nth(4, task)
	fnLblMap := func() any { if ((!(flmIn == nil)) && alHas(flmIn, alSym("xa-fpx-preconditions"))) { return flmIn }; return xaBeX64FpxLabelMap(flmIn) }()
	dataMap := nth(5, task)
	topFn := nth(6, task)
	wopts := nth(7, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	wt2 := alTail(alTail(wopts))
	hoistBclo := func() any { if pairp(wt2) { return alHead(wt2) }; return nil }()
	hoistTgt := func() any { if (pairp(wt2) && pairp(alTail(wt2))) { return alHead(alTail(wt2)) }; return nil }()
	kdCtx := func() any { if (pairp(wt2) && pairp(alTail(wt2)) && pairp(alTail(alTail(wt2)))) { return alHead(alTail(alTail(wt2))) }; return nil }()
	wt5 := func() any { if (pairp(wt2) && pairp(alTail(wt2)) && pairp(alTail(alTail(wt2)))) { return alTail(alTail(alTail(wt2))) }; return nil }()
	ptwFacts := func() any { if pairp(wt5) { return alHead(wt5) }; return nil }()
	m0 := xaCmodUpd(
		cmodw,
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
		_dbg,
		xaDwsDbgWorker(xaCmodXcmdbg(cmodw), baseId),
	)
	bcloTbl := func() any {
		if alTruthy(initJitP) {
			return map[any]any{}
		} else if (!(hoistBclo == nil)) {
			return hoistBclo
		} else {
			return xaAirRtBcloTable()
		}
	}()
	target := func() any { if (hoistTgt == nil) { return xaAirRaTargetX64() }; return hoistTgt }()
	pctx := func() any { if (prof == nil) { return nil }; return alCons(xaCmodXcmfuns(m0), topFn) }()
	res := xaAirM4bParFusedChunkLoopEx(
		chunkHfuncs,
		dataKinds,
		fnLblMap,
		dataMap,
		bcloTbl,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		initJitP,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		pctx,
		kdCtx,
		ptwFacts,
	)
	mf := nth(0, res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	jit0 := nth(3, res)
	bseen0 := nth(4, res)
	bacc0 := nth(5, res)
	rtRefs := nth(6, res)
	mfd := xaCmodXcmdata(mf)
	mfq := xaCmodXcmquos(mf)
	b2 := func() any { if (alTruthy(jit0) || (mfd == nil)) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(mfd, bcloTbl, bseen0, bacc0) }()
	b3 := func() any { if (alTruthy(jit0) || (mfq == nil)) { return b2 }; return xaAirRtScanSexpBclos(mfq, bcloTbl, alHead(b2), alTail(b2)) }()
	bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
	jitF := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bclos) })
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	pchunk := []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		mfq,
		mfd,
		xaCmodXcmdbg(mf),
	}
	return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
}

// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
func xaCompRtParFullWorker(task any) any {
	baseId := nth(0, task)
	mod1b := nth(1, task)
	rtFast := xaCompRtFullFast()
	rtData := nth(0, rtFast)
	rtRforms := nth(1, rtFast)
	rtFnLblMap := nth(3, rtFast)
	m0a := xaCmodUpd(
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
	m0 := xaAirPreinternDataLoop(rtData, m0a)
	tmpl := xaCompTmplIndex(xaAirM4bTmplTexts())
	starts := xaCompRtTmplStarts(rtRforms, tmpl, m0, nil)
	res := func() any {
		if (!(starts == nil)) {
			return xaCompRtTmplChunkLoop(starts, xaCmodXcmid(m0), m0, 0, nil, nil, nil, nil, tmpl)
		} else {
			fullForms := xaAirRtFullMergedForms()
			sigs := xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs())
			fullLblMap := xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{}))
			rtDm := xaBeX64BuildDataMapLoop(rtData, map[any]any{})
			target := xaAirRaTargetX64()
			return xaAirParRtLowerCompileLoop(
				rtRforms,
				"x86-64",
				sigs,
				nil,
				fullLblMap,
				rtDm,
				m0,
				xaStreamNew(0, nil),
				nil,
				target,
				nil,
				tmpl,
			)
		}
	}()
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
		xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()),
	}
}

// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
func xaAirM4bUnifiedWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rt-full")) {
		return xaCompRtParFullWorker(alTail(task))
	} else if alEq(tag, alSym("rt")) {
		return xaCompRtParTmplChunk(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return alHead(xaAirM4bParFusedHfuncChunk(alTail(task)))
	} else {
		return alHead(xaAirM4bParFusedChunk(alTail(task)))
	}
}

// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkDefTasks(chunks any, k any, id0 any, cmodw any, fnSigs any, fnLblMap0 any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			alHead(chunks),
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkDefTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkHfnTasks(chunks any, k any, id0 any, cmodw any, dataKinds any, fnLblMap any, dataMap any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			(id0 + ((k + 1) * 10000000)),
			alHead(chunks),
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkHfnTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
// results.
func xaAirM4bChkWaveWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rtprep")) {
		return xaAirM4bRtPrep(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return xaAirM4bParFusedHfuncChunk(alTail(task))
	} else {
		return xaAirM4bParFusedChunk(alTail(task))
	}
}

// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
func xaAirM4bRtPrep(task any) any {
	return xaAirM4bRtPrepIndex(task, xaCompTmplIndex(xaAirM4bTmplTexts()))
}

// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
func xaAirM4bRtPrepIndex(task any, index any) any {
	cmodp := nth(0, task)
	md := nth(1, task)
	cliMainP := nth(2, task)
	bcloTbl := xaAirRtBcloTable()
	pal := xaAirRtPalData()
	compactP := true
	prepAlts := alCons(alCons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xaAirRtStandaloneJitAlts())
	li := xaAirM4bTmplStandaloneLinkInfoAlts(index, prepAlts)
	return []any{
		xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304, xaStreamNew(xaElfCodeOff(), nil)),
		xaAirRtStaticDataItems(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), bcloTbl, nil),
		func() any { if (cmodp == nil) { return nil }; return xaAirRtCollectBcloRefs(nil, cmodp) }(),
		func() any { if (md == nil) { return nil }; return reverse(alTail(xaAirRtScanSexpBclos(md, bcloTbl, map[any]any{}, nil))) }(),
		func() any {
			if (li == nil) {
				return nil
			} else {
				return xaAirM4bTmplReach(
					xaAirM4bTmplErrRoots(alHead(li), xaRevPrepend(xaAirRtShakeCoreRoots(), xaAirM4bStaticRtRoots())),
					map[any]any{},
					nth(2, li),
					alHead(alTail(li)),
					bcloTbl,
					index,
				)
			}
		}(),
		index,
		cliMainP,
		compactP,
	}
}

// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
func xaAirM4bStaticPalLabels(pal any) any {
	if alTruthy(xaAirRtStaticTargetP("x86-64")) {
		return xaAirRtPalNonffiLabelSet(pal, map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
func xaAirVecFromLoop(v any, i any, k any, acc any) any {
	if (k <= i) {
		return xaAirListToVec(acc)
	} else {
		return xaAirVecFromLoop(v, i, alWrap((k - 1)), alCons(alAt(v, alWrap((k - 1))), acc))
	}
}

// Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
// local
func xaAirM4bCmodBclosTbl(cmod any, bcloTbl any) any {
	d := xaCmodXcmdata(cmod)
	q := xaCmodXcmquos(cmod)
	if ((d == nil) && (q == nil)) {
		return nil
	} else {
		r0 := func() any { if (d == nil) { return alCons(map[any]any{}, nil) }; return xaAirRtScanSexpBclos(d, bcloTbl, map[any]any{}, nil) }()
		r1 := func() any { if (q == nil) { return r0 }; return xaAirRtScanSexpBclos(q, bcloTbl, alHead(r0), alTail(r0)) }()
		return reverse(alTail(r1))
	}
}

// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
// and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
// transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
// Returns (chunk-results . preparation).
func xaAirM4bPmapFused(tasks any, tag any, chk any, prep any) any {
	n := alLen(tasks)
	if ((prep == nil) && (chk == nil)) {
		return alCons(pmapVec(
			func() any { if alEq(tag, alSym("hfn")) { return xaAirM4bParFusedHfuncChunk }; return xaAirM4bParFusedChunk }(),
			tasks,
		), nil)
	} else if (prep == nil) {
		rv := pmapVec(
			xaAirM4bChkWaveWorker,
			xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, alWrap((n - 1)), []any{alCons(alSym("tychk"), chk)})),
		)
		return alCons(xaAirVecFromLoop(rv, 0, n, nil), nil)
	} else {
		tail := alCons(alCons(alSym("rtprep"), prep), func() any { if (chk == nil) { return nil }; return []any{alCons(alSym("tychk"), chk)} }())
		rv := pmapVec(
			xaAirM4bChkWaveWorker,
			xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, alWrap((n - 1)), tail)),
		)
		return alCons(xaAirVecFromLoop(rv, 0, n, nil), alAt(rv, n))
	}
}

// Tag every task of `tasks[0..i]` with `tag`, preserving order.
func xaAirM4bTagTasksLoop(tasks any, tag any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaAirM4bTagTasksLoop(tasks, tag, alWrap((i - 1)), alCons(alCons(tag, alAt(tasks, i)), acc))
	}
}

// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
func xaAirM4bFinishUnifiedJit(cmodp any, topFn any, userTasks any, topTask any, kUser any, idBase any, chk any) any {
	hasTop := (!(topTask == nil))
	rtOff := func() any { if alTruthy(hasTop) { return alWrap((kUser + 1)) }; return kUser }()
	cmodwRt := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
	idRt := (idBase + ((rtOff + 3) * 10000000))
	rtTask := alCons(alSym("rt-full"), []any{idRt, cmodwRt})
	tailTasks := func() any { if alTruthy(hasTop) { return []any{topTask, rtTask} }; return []any{rtTask} }()
	allList := xaAppendFast(userTasks, tailTasks)
	resVec := func() any {
		if (chk == nil) {
			return pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(allList))
		} else {
			rv := pmapVec(
				xaAirM4bUnifiedWorker,
				xaAirListToVec(xaAppendFast(allList, []any{alCons(alSym("tychk"), chk)})),
			)
			return xaAirVecFromLoop(rv, 0, alWrap((alLen(rv) - 1)), nil)
		}
	}()
	jitNoteP := xaAirM4bJitNoteP(true, cmodp)
	sst0 := xaStreamNew(
		func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return xaElfCodeOff() }(),
		nil,
	)
	sst1a := xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304, sst0)
	sst1 := xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
	rpos0 := alHead(sst1)
	rpad0 := xaAlign16Pad(rpos0)
	rpr := xaParMergeChunksRange(
		resVec,
		rtOff,
		alWrap((rtOff + 1)),
		cmodp,
		4194304,
		alWrap((rpos0 + rpad0)),
		nth(1, sst1),
		xaPushNops(rpad0, nth(2, sst1)),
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
	cmod0d := alHead(rpr)
	sst2 := alTail(rpr)
	rtJitCands := nth(11, alAt(resVec, rtOff))
	bcloRefs := mapKeys(xaAirRtBcloTable())
	rtData0 := xaAirM4bRtDataOpts(bcloRefs, nil)
	defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
	jitSyms := xaAirRtFilterDefinedSyms(rtJitCands, defLbls, nil)
	upos0 := alHead(sst2)
	upad0 := xaAlign16Pad(upos0)
	fpr := xaParMergeChunksRange(
		resVec,
		0,
		kUser,
		cmod0d,
		4194304,
		alWrap((upos0 + upad0)),
		nth(1, sst2),
		xaPushNops(upad0, nth(2, sst2)),
		xaCmodXcmcold(cmod0d),
		xaCmodXcmsyms(cmod0d),
		xaCmodXcmsymord(cmod0d),
		xaCmodXcmstrs(cmod0d),
		xaCmodXcmstrord(cmod0d),
		xaCmodXcmbigs(cmod0d),
		xaCmodXcmbigord(cmod0d),
		xaCmodXcmquos(cmod0d),
		xaCmodXcmdata(cmod0d),
		true,
	)
	topCres := func() any { if alTruthy(hasTop) { return alAt(resVec, kUser) }; return nil }()
	cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
	cmod1b := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
	cmod1 := xaCmodUpd(cmod1b, _id, (idBase + ((rtOff + 5) * 10000000)))
	sst3 := alTail(fpr)
	iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
	ipr := alHead(iq)
	modf := alHead(ipr)
	sstf0 := alTail(ipr)
	sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
	rtdata := xaAirM4bRtDataOpts(bcloRefs, jitSyms)
	udata := xaAirM4bUserDataQs(modf, alTail(iq))
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
// running a pending deferred type check `chk` inside the codegen wave.
func xaAirM4bFinishHmodPar(cmod0 any, topFn any, prof any, hfuncs any, modData any, chk any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	dk0 := xaAirH2lBuildDataKinds(modData, map[any]any{})
	hfuncs0 := func() any { if (alTruthy(xaAirM4bRmvAnyP(hfuncs)) && (!alTruthy(xaAirM4bAnyRawMvP(hfuncs)))) { return xaAirW13bPromoteMod(hfuncs, dk0) }; return hfuncs }()
	wcr := xaAirWproofCertifyFnsOpt(hfuncs0, dk0)
	dataKinds := alTail(wcr)
	kdCtx := xaAirOptKdCollectSeeds(alHead(wcr), modData)
	ptw := func() any { if (alTruthy(xaCmodO2P(cmod0)) && (prof == nil)) { return xaAirPwfPtwParPrep(alHead(wcr), dataKinds, modData, fnLblMap0) }; return []any{alHead(wcr), nil, nil} }()
	regFns := func() any { if (nth(2, ptw) == nil) { return hfuncs0 }; return xaAppendFast(hfuncs0, nth(2, ptw)) }()
	fnLblMap1 := xaAirRegLiftedLamsLoop(regFns, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(regFns, fnLblMap1, topFn, cmod0)
	fnLblMap := xaBeX64FpxLabelMap(fnLblMap1)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	cmodp := xaAirPreinternDataLoop(modData, cmod0b)
	fSp := xaAirSplitTopFn(nth(0, ptw), topFn, xaCmodXcmfuns(cmodp), nil, nil)
	lSp := func() any { if (nth(1, ptw) == nil) { return alCons(nil, nil) }; return xaAirSplitTopFn(nth(1, ptw), topFn, xaCmodXcmfuns(cmodp), nil, nil) }()
	uHfns := func() any { if (alHead(lSp) == nil) { return alHead(fSp) }; return xaAppendFast(alHead(fSp), xaAirPwfPtwTag(alHead(lSp), nil)) }()
	topHfns := func() any { if (alTail(lSp) == nil) { return alTail(fSp) }; return xaAppendFast(alTail(fSp), xaAirPwfPtwTag(alTail(lSp), nil)) }()
	hjit := xaAirM4bHfuncsJitP(hfuncs0)
	bcloTbl := func() any { if alTruthy(hjit) { return nil }; return xaAirRtBcloTable() }()
	cmodBclos0 := func() any { if alTruthy(hjit) { return nil }; return xaAirM4bCmodBclosTbl(cmodp, bcloTbl) }()
	preJitP := alOr(hjit, func() any { return xaAirM4bAnyFullRuntimeRefP(cmodBclos0) })
	cmodw := xaAirM4bWorkerCmod(cmodp, prof)
	id0 := xaCmodXcmid(cmodp)
	nU := xaListLen(uHfns)
	nchunks := xaAirChooseNchunks(nU, preJitP)
	uWeighted := func() any { if alTruthy(xaSbHasP(xaAirWproofTblKey(), dataKinds)) { return xaAirWeightHfnsLoop(uHfns, nil) }; return xaAirWeightHfnsOrigLoop(uHfns, xaAirHfnWeightMap(hfuncs0, map[any]any{}), nil) }()
	uChunks := xaAirLptPartition(uWeighted, nchunks)
	kUser := xaListLen(uChunks)
	target := xaAirRaTargetX64()
	ptwFacts := func() any { if (alHead(lSp) == nil) { return nil }; return alCons(xaBeX64ComputeNogcFns(alHead(lSp)), xaBeX64ComputeNhrFns(alHead(lSp))) }()
	wopts := []any{preJitP, prof, bcloTbl, target, kdCtx, ptwFacts}
	if alTruthy(preJitP) {
		uTasks := xaAirM4bMkHfnTasks(
			uChunks,
			0,
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			alSym("hfn"),
			nil,
		)
		topTask := func() any {
			if (topHfns == nil) {
				return nil
			} else {
				return alCons(alSym("hfn"), []any{
					(id0 + ((kUser + 1) * 10000000)),
					topHfns,
					cmodw,
					dataKinds,
					fnLblMap,
					dataMap,
					topFn,
					wopts,
				})
			}
		}()
		return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
	} else {
		uTasks := xaAirM4bMkHfnTasks(uChunks, 0, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, nil, nil)
		hasTop := (!(topHfns == nil))
		allTasks := xaAirListToVec(
			func() any {
				if alTruthy(hasTop) {
					return xaAppendFast(
						uTasks,
						[]any{
							[]any{
								(id0 + ((kUser + 1) * 10000000)),
								topHfns,
								cmodw,
								dataKinds,
								fnLblMap,
								dataMap,
								topFn,
								wopts,
							},
						},
					)
				} else {
					return uTasks
				}
			}(),
		)
		wave := xaAirM4bPmapFused(allTasks, alSym("hfn"), chk, nil)
		rawVec := alHead(wave)
		topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
		unp0 := xaAirM4bUnpackFusedLoop(
			rawVec,
			0,
			kUser,
			nil,
			preJitP,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
			0,
		)
		unp := func() any {
			if (topRaw == nil) {
				return unp0
			} else {
				tUnp := xaAirM4bUnpackFusedLoop(
					[]any{topRaw},
					0,
					1,
					nil,
					nth(1, unp0),
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					nth(4, unp0),
				)
				tj := nth(1, tUnp)
				tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
				tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
				return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
			}
		}()
		userResVec := nth(0, unp)
		topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
		jitChunks := nth(1, unp)
		chunkBclos := nth(2, unp)
		uRefs := nth(3, unp)
		qsRoots := xaAirM4bQsRoots(nth(4, unp))
		mdBclos := func() any { if (alTruthy(jitChunks) || (modData == nil)) { return nil }; return reverse(alTail(xaAirRtScanSexpBclos(modData, bcloTbl, map[any]any{}, nil))) }()
		cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return cmodBclos0 }()
		bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos)) }()
		usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
		jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
		cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
		s2 := xaAirM4bStage2RtPrepTbl(
			uRefs,
			cmodRt0,
			usesJitP,
			bcloRefs0,
			qsRoots,
			jitNoteP,
			nil,
			true,
			bcloTbl,
		)
		cmod0d := nth(0, s2)
		sst2 := nth(1, s2)
		bcloRefs := nth(2, s2)
		jitSyms := nth(3, s2)
		pos0 := alHead(sst2)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst2))
		fpr := xaParMergeChunksOpts(
			userResVec,
			0,
			cmod0d,
			4194304,
			pos0a,
			nth(1, sst2),
			acc0a,
			xaCmodXcmcold(cmod0d),
			xaCmodXcmsyms(cmod0d),
			xaCmodXcmsymord(cmod0d),
			xaCmodXcmstrs(cmod0d),
			xaCmodXcmstrord(cmod0d),
			xaCmodXcmbigs(cmod0d),
			xaCmodXcmbigord(cmod0d),
			xaCmodXcmquos(cmod0d),
			xaCmodXcmdata(cmod0d),
			true,
		)
		cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
		cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
		sst3 := alTail(fpr)
		iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
		ipr := alHead(iq)
		modf := alHead(ipr)
		sstf0 := alTail(ipr)
		sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
		bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
		udata := xaAirM4bUserDataQs(modf, alTail(iq))
		rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
		return xaDwarfFinishElf(
			modf,
			sstf,
			rtdata,
			udata,
			func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
		)
	}
}

// The candidates of `cands` the private screen picked (plan count >= 1).
// local
func xaAirM4bInlinePrivateCands(names any, cands any, plan any, acc any) any {
	if (names == nil) {
		return acc
	} else if (alGet(plan, alHead(names)) > 0) {
		return xaAirM4bInlinePrivateCands(
			alTail(names),
			cands,
			plan,
			alPut(acc, alHead(names), alGet(cands, alHead(names))),
		)
	} else {
		return xaAirM4bInlinePrivateCands(alTail(names), cands, plan, acc)
	}
}

// The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
// local
func xaAirM4bInlineShakeable(names any, plan any, acc any) any {
	if (names == nil) {
		return acc
	} else if (alGet(plan, alHead(names)) >= 0) {
		return xaAirM4bInlineShakeable(alTail(names), plan, alPut(acc, alHead(names), true))
	} else {
		return xaAirM4bInlineShakeable(alTail(names), plan, acc)
	}
}

// True when a block of `bs` from `i` on is a loop header.
// local
func xaAirM4bBlksLoopP(bs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(bs, i)), "loop-header")) {
		return true
	} else {
		return xaAirM4bBlksLoopP(bs, alWrap((i + 1)), n)
	}
}

// AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
// an inlined site leaves behind are merged or fall through after legalization).
// local
func xaAirM4bFnInsts(fn any) any {
	bs := xaAirFnBlocks(fn)
	return xaAirOptHInlineCountInstsBlks(bs, 0, alLen(bs), 0)
}

// Summed AIR-H instruction count of `fns`.
// local
func xaAirM4bFnsInsts(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirM4bFnsInsts(alTail(fns), alWrap((acc + xaAirM4bFnInsts(alHead(fns)))))
	}
}

// One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
// keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
// local
func xaAirM4bThinPass(fns any, tc any, thin any, loops any, room any, changed any, acc any) any {
	if (fns == nil) {
		return []any{reverse(acc), room, changed}
	} else {
		fn := alHead(fns)
		bs := xaAirFnBlocks(fn)
		take := ((room > 0) && alEq(loops, xaAirM4bBlksLoopP(bs, 0, alLen(bs))))
		nf := func() any { if alTruthy(take) { return alHead(xaAirM4bInlineAirFns([]any{fn}, tc, thin, nil)) }; return fn }()
		d := func() any { if alEq(nf, fn) { return 0 }; return alWrap((xaAirM4bFnInsts(nf) - xaAirM4bFnInsts(fn))) }()
		ok := ((!(alEq(nf, fn))) && (d <= room))
		return xaAirM4bThinPass(
			alTail(fns),
			tc,
			thin,
			loops,
			func() any { if alTruthy(ok) { return alWrap((room - d)) }; return room }(),
			alOr(changed, func() any { return ok }),
			alCons(func() any { if alTruthy(ok) { return nf }; return fn }(), acc),
		)
	}
}

// Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
// summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
// mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
// rewritten functions, or nil when nothing changed.
// local
func xaAirM4bInlineThinPhase(fns any, tc any, thin any, rtEst any) any {
	if (alLen(tc) == 0) {
		return nil
	} else {
		room := alWrap(alDiv(alWrap((6 * alWrap((xaAirM4bFnsInsts(fns, 0) + rtEst)))), 100))
		p1 := xaAirM4bThinPass(fns, tc, thin, true, room, nil, nil)
		p2 := xaAirM4bThinPass(nth(0, p1), tc, thin, nil, nth(1, p1), nth(2, p1), nil)
		if alTruthy(nth(2, p2)) {
			return nth(0, p2)
		} else {
			return nil
		}
	}
}

// Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
// unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
// local
func xaAirM4bInlineApply(cmod any, fns any, pc any, shk any, kinds any) any {
	rw := func() any { if (alLen(pc) == 0) { return fns }; return xaAirM4bInlineAirFns(fns, pc, map[any]any{}, nil) }()
	shaken := xaAirM4bInlineShakeFns(
		rw,
		shk,
		xaAirM4bInlineLiveFns(rw, shk, map[any]any{}),
		map[any]any{},
		nil,
	)
	return alCons(xaCmodUpd(cmod, _funord, xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), alTail(shaken), nil)), xaAirOptHInlineM4bFns(alHead(shaken), kinds))
}

// Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
// their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
// private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
// local
func xaAirM4bInlinePhases(cmod any, fns any, ct any, plan any, kinds any) any {
	cands := alHead(ct)
	thin := alTail(ct)
	rtEst := func() any { if alTruthy(xaAirM4bHfuncsJitP(fns)) { return 18000 }; return 6000 }()
	fnsT := xaAirM4bInlineThinPhase(
		fns,
		xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, map[any]any{}),
		thin,
		rtEst,
	)
	thinOk := (!(fnsT == nil))
	fns1 := func() any { if alTruthy(thinOk) { return fnsT }; return fns }()
	pc := xaAirM4bInlinePrivateCands(mapKeys(cands), cands, plan, map[any]any{})
	tshk := func() any { if alTruthy(thinOk) { return xaAirM4bInlineShakeable(mapKeys(thin), plan, map[any]any{}) }; return map[any]any{} }()
	shk := xaAirM4bInlineShakeable(mapKeys(pc), plan, tshk)
	base := xaAirM4bCountFnsInsts(fns1, 0)
	r := func() any { if (alLen(pc) == 0) { return nil }; return xaAirM4bInlineApply(cmod, fns1, pc, shk, kinds) }()
	delta := func() any { if (r == nil) { return 0 }; return alWrap((xaAirM4bCountFnsInsts(alTail(r), 0) - base)) }()
	if ((!(r == nil)) && ((delta <= 0) || ((delta * 100) <= alWrap((base + rtEst))))) {
		return r
	} else if alTruthy(thinOk) {
		return xaAirM4bInlineApply(cmod, fnsT, map[any]any{}, tshk, kinds)
	} else {
		return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
	}
}

// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
func xaAirM4bO2InlineSinglePass(cmod any, plan0 any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	pk := xaAirM4bO2InlinePick(cmod, plan0, topFn)
	finalCmod := nth(0, pk)
	finalFns := nth(1, pk)
	data := nth(2, pk)
	if (xaListLen(finalFns) >= 64) {
		return xaAirM4bFinishHmodPar(finalCmod, topFn, nil, finalFns, data, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		return xaAirM4bFinishHmod(
			finalCmod,
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", data, finalFns, []any{"target-independent"}),
		)
	}
}

// Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
// both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
func xaAirM4bO2InlinePick(cmod any, plan0 any, topFn any) any {
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	plan := xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0)
	defs := nth(1, alTail(sr))
	pureClo := xaAirLCmodPureCloP(cmod, true)
	hd := xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo)
	fns := xaAirLTagModLocals(alHead(hd), cmod, topFn, nil)
	data := alTail(hd)
	kinds := xaAirOptHInlineBuildDataKinds(data, map[any]any{})
	ct := xaAirM4bInlineFinalCands(
		xaAirM4bInlineAirCandidates(
			fns,
			plan,
			sigs,
			kinds,
			xaAirLBuildFnMap(fns, map[any]any{}),
			map[any]any{},
		),
		plan,
	)
	picked := func() any { if (alLen(alHead(ct)) == 0) { return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds)) }; return xaAirM4bInlinePhases(cmod, fns, ct, plan, kinds) }()
	return []any{alHead(picked), alTail(picked), data}
}

// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElf(cmod any, prof any) any {
	return xaCompileAirM4bCmodElfChk(cmod, prof, nil)
}

// Single-pass `-O1` optimizer driver: lowers once, applies bounded tiny leaf `def-` inlining and closed-world in-place
// `_rmv` unboxing + `raw-mv` promotion, and compiles once (parallel LPT codegen for >= 64 functions).
func xaAirM4bO1OptSinglePass(cmod any, plan0 any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	pk := xaAirM4bO1OptPick(cmod, plan0, topFn)
	finalCmod := nth(0, pk)
	finalFns := nth(1, pk)
	data := nth(2, pk)
	if (xaListLen(finalFns) >= 64) {
		return xaAirM4bFinishHmodPar(finalCmod, topFn, nil, finalFns, data, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		return xaAirM4bFinishHmod(
			finalCmod,
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", data, finalFns, []any{"target-independent"}),
		)
	}
}

// Lower once and apply `-O1` strictly trap-free tiny leaf inlining (without shaking helpers or cloning generic local
// wrappers) plus closed-world in-place `_rmv` `f64` slot unboxing and `raw-mv` promotion. Returns `(cmod fns data)`.
func xaAirM4bO1OptPick(cmod any, plan0 any, topFn any) any {
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	plan := func() any { if (alLen(plan0) == 0) { return plan0 }; return xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0) }()
	defs := nth(1, alTail(sr))
	pureClo := xaAirLCmodPureCloP(cmod, true)
	hd := xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo)
	fns0 := xaAirLTagModLocals(alHead(hd), cmod, topFn, nil)
	data := alTail(hd)
	kinds := xaAirOptHInlineBuildDataKinds(data, map[any]any{})
	cands0 := func() any {
		if (alLen(plan) == 0) {
			return map[any]any{}
		} else {
			return xaAirM4bInlineAirCandidates(
				fns0,
				plan,
				sigs,
				kinds,
				xaAirLBuildFnMap(fns0, map[any]any{}),
				map[any]any{},
			)
		}
	}()
	cp := func() any { if (alLen(cands0) == 0) { return alCons(map[any]any{}, map[any]any{}) }; return xaAirM4bO1LeafCands(mapKeys(cands0), cands0, plan, map[any]any{}, map[any]any{}) }()
	cands := alHead(cp)
	micro := alTail(cp)
	fns1 := func() any {
		if (alLen(cands) == 0) {
			return fns0
		} else {
			thin := xaAirM4bNameSet(mapKeys(cands), map[any]any{})
			room := alWrap(alDiv(alWrap((15 * alWrap((xaAirM4bFnsInsts(fns0, 0) + 200)))), 1000))
			p1 := xaAirM4bThinPass(fns0, cands, thin, true, room, nil, nil)
			p2 := func() any {
				if (alLen(micro) == 0) {
					return p1
				} else {
					return xaAirM4bThinPass(
						nth(0, p1),
						micro,
						xaAirM4bNameSet(mapKeys(micro), map[any]any{}),
						nil,
						nth(1, p1),
						nth(2, p1),
						nil,
					)
				}
			}()
			if alTruthy(nth(2, p2)) {
				return xaAirM4bF64CleanChanged(fns0, nth(0, p2), kinds, nil)
			} else {
				return fns0
			}
		}
	}()
	fns1b := func() any { if (xaListLen(fns1) < 64) { return xaAirOptHInlineLocalFns(fns1, alPut(kinds, alSym("keep-frames"), true)) }; return fns1 }()
	fns2 := xaAirIpaPlistMod(xaAirM4bO1UnboxRmvFns(fns1b, kinds), kinds)
	return []any{cmod, fns2, data}
}

// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
// the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
// frontend has already checked the whole program against its grant, and every inlinee is capability-free
// (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfChk(cmod any, prof any, chk any) any {
	o2 := xaCmodO2P(cmod)
	canOpt := ((!alTruthy(xaCmodSandboxP(cmod))) && (!(alTruthy(xaAirM4bNoInlineP(cmod, prof)))))
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod)) + xaListLen(xaCmodXcmtops(cmod))))
	o1SmallP := alAnd(
		(!alTruthy(o2)),
		func() any {
			return alAnd(canOpt, func() any { return ((nF0 < 64) && (!alTruthy(xaAirM4bPreJitP(cmod)))) })
		},
	)
	plan := func() any {
		if (alTruthy(o2) && alTruthy(canOpt)) {
			return xaAirM4bInlinePlan(cmod)
		} else if alTruthy(o1SmallP) {
			return xaAirM4bO1InlinePlan(cmod)
		} else {
			return map[any]any{}
		}
	}()
	if (alTruthy(o2) && (alLen(plan) > 0)) {
		return xaAirM4bO2InlineSinglePass(cmod, plan, chk)
	} else if (alTruthy(o1SmallP) && ((alLen(plan) > 0) || alTruthy(xaAirM4bO1HasRmvP(cmod)))) {
		return xaAirM4bO1OptSinglePass(cmod, plan, chk)
	} else {
		return xaCompileAirM4bCmodElfPlan(cmod, prof, chk)
	}
}

// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
// selects the sequential uninlined path; a `--caps` grant changes no code generation.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfPlan(cmod0 any, prof any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	sb := xaCmodSandboxP(cmod0)
	noInl := xaAirM4bNoInlineP(cmod0, prof)
	inlineP := alAnd(xaCmodO2P(cmod0), func() any { return ((noInl == nil) && (sb == nil)) })
	wpP := alAnd(
		(sb == nil),
		func() any {
			return alAnd(
				(nF0 >= 64),
				func() any {
					return alOr(
						xaAirWproofModuleProposalsP(cmod0),
						func() any {
							return alAnd(
								xaCmodO2P(cmod0),
								func() any {
									return alAnd(
										(prof == nil),
										func() any {
											return alAnd((nF0 <= 2048), func() any { return xaAirPwfUtblPvecP(xaCmodUtbl(cmod0)) })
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
	parFusedP := ((sb == nil) && (nF0 >= 64) && (wpP == nil))
	if alTruthy(parFusedP) {
		sr := xaAirLScanCmod(cmod0, topFn, nil)
		fnLblMap0 := xaBeX64FpxLabelMap(xaAirAddScanDefLbls(sr, xaAirBuildFnLblMap(cmod0, topFn)))
		if alTruthy(xaAirErrP(sr)) {
			panic(alTail(sr))
		} else {
			fnSigs := nth(0, alTail(sr))
			dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
			defs := alHead(dSp)
			topDefs := alTail(dSp)
			preJitP := xaAirM4bPreJitP(cmod0)
			cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
			cmodw := xaAirM4bWorkerCmod(cmodp, prof)
			id0 := xaCmodXcmid(cmodp)
			bcloTbl := func() any { if alTruthy(preJitP) { return nil }; return xaAirRtBcloTable() }()
			target := xaAirRaTargetX64()
			pureClo := xaAirLCmodPureCloP(cmod0, true)
			nchunks := xaAirChooseNchunks(xaListLen(defs), preJitP)
			o1ParP := ((!alTruthy(xaCmodO2P(cmod0))) && (sb == nil) && (noInl == nil) && (!alTruthy(preJitP)))
			o1Prep := func() any { if alTruthy(o1ParP) { return xaAirM4bO1ParPrep(cmod0, fnSigs, defs, topDefs, topFn, pureClo, nchunks) }; return nil }()
			uChunks := func() any { if (o1Prep == nil) { return xaAirLptPartition(xaAirWeightDefsLoop(defs, nil), nchunks) }; return nth(0, o1Prep) }()
			hasRc := alAnd((!(o1Prep == nil)), func() any { return nth(1, o1Prep) })
			o1StdCtx := func() any { if ((!(o1Prep == nil)) && (alLen(nth(2, o1Prep)) > 0)) { return []any{nth(2, o1Prep), nth(3, o1Prep), nth(4, o1Prep), nil, nil} }; return nil }()
			o1RmvCtx := func() any { if alTruthy(hasRc) { return []any{nth(2, o1Prep), nth(3, o1Prep), nth(4, o1Prep), true, nth(5, o1Prep)} }; return nil }()
			wopts := func() any { if (o1StdCtx == nil) { return []any{preJitP, prof, inlineP, pureClo, bcloTbl, target} }; return []any{preJitP, prof, inlineP, pureClo, bcloTbl, target, o1StdCtx} }()
			woptsRc := func() any { if (o1RmvCtx == nil) { return wopts }; return []any{preJitP, prof, inlineP, pureClo, bcloTbl, target, o1RmvCtx} }()
			kUser := xaListLen(uChunks)
			if alTruthy(preJitP) {
				uTasks := xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, alSym("def"), nil)
				topTask := func() any {
					if (topDefs == nil) {
						return nil
					} else {
						return alCons(alSym("def"), []any{
							kUser,
							(id0 + ((kUser + 1) * 10000000)),
							((kUser + 1) * 1000000),
							topDefs,
							cmodw,
							fnSigs,
							fnLblMap0,
							topFn,
							wopts,
						})
					}
				}()
				return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
			} else {
				uTasks := func() any { if alTruthy(hasRc) { return alCons([]any{0, (id0 + 10000000), 1000000, alHead(uChunks), cmodw, fnSigs, fnLblMap0, topFn, woptsRc}, xaAirM4bMkDefTasks(alTail(uChunks), 1, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, nil, nil)) }; return xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, nil, nil) }()
				hasTop := (!(topDefs == nil))
				allTasks := xaAirListToVec(
					func() any {
						if alTruthy(hasTop) {
							return xaAppendFast(
								uTasks,
								[]any{
									[]any{
										kUser,
										(id0 + ((kUser + 1) * 10000000)),
										((kUser + 1) * 1000000),
										topDefs,
										cmodw,
										fnSigs,
										fnLblMap0,
										topFn,
										wopts,
									},
								},
							)
						} else {
							return uTasks
						}
					}(),
				)
				wave := xaAirM4bPmapFused(allTasks, alSym("def"), chk, nil)
				rawVec := alHead(wave)
				topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
				unp0 := xaAirM4bUnpackFusedLoop(
					rawVec,
					0,
					kUser,
					nil,
					preJitP,
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					0,
				)
				unp := func() any {
					if (topRaw == nil) {
						return unp0
					} else {
						tUnp := xaAirM4bUnpackFusedLoop(
							[]any{topRaw},
							0,
							1,
							nil,
							nth(1, unp0),
							map[any]any{},
							nil,
							map[any]any{},
							nil,
							nth(4, unp0),
						)
						tj := nth(1, tUnp)
						tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
						tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
						return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
					}
				}()
				userResVec := nth(0, unp)
				topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
				jitChunks := nth(1, unp)
				chunkBclos := nth(2, unp)
				uRefs := nth(3, unp)
				qsRoots := xaAirM4bQsRoots(nth(4, unp))
				cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bCmodBclosTbl(cmodp, bcloTbl) }()
				bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, cmodBclos) }()
				usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
				jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
				cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
				s2 := xaAirM4bStage2RtPrepTbl(
					uRefs,
					cmodRt0,
					usesJitP,
					bcloRefs0,
					qsRoots,
					jitNoteP,
					nil,
					true,
					bcloTbl,
				)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				jitSyms := nth(3, s2)
				pos0 := alHead(sst2)
				pad0 := xaAlign16Pad(pos0)
				pos0a := alWrap((pos0 + pad0))
				acc0a := xaPushNops(pad0, nth(2, sst2))
				fpr := xaParMergeChunksOpts(
					userResVec,
					0,
					cmod0d,
					4194304,
					pos0a,
					nth(1, sst2),
					acc0a,
					xaCmodXcmcold(cmod0d),
					xaCmodXcmsyms(cmod0d),
					xaCmodXcmsymord(cmod0d),
					xaCmodXcmstrs(cmod0d),
					xaCmodXcmstrord(cmod0d),
					xaCmodXcmbigs(cmod0d),
					xaCmodXcmbigord(cmod0d),
					xaCmodXcmquos(cmod0d),
					xaCmodXcmdata(cmod0d),
					true,
				)
				cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
				cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
				sst3 := alTail(fpr)
				iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
				ipr := alHead(iq)
				modf := alHead(ipr)
				sstf0 := alTail(ipr)
				sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
				bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
				udata := xaAirM4bUserDataQs(modf, alTail(iq))
				rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
				return xaDwarfFinishElf(
					modf,
					sstf,
					rtdata,
					udata,
					func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
				)
			}
		}
	} else if alTruthy(wpP) {
		return xaAirM4bWproofRoute(cmod0, topFn, prof, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod)
	}
}

// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
func xaAirM4bFinishHmod(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any) any {
	return xaAirM4bFinishHmodIr(cmod0, topFn, prof, inlineP, noInl, hmod, nil)
}

// Verify the fully optimized module before emission and request post-RA checks for every user function.
func xaAirM4bFinishHmodIr(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any, verifyIr any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, map[any]any{})) }; return hfuncs0 }()
	hmod1 := func() any { if alTruthy(inlineP) { return xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod)) }; return hmod }()
	lmod0 := xaAirOptCompileHmodOpts(nil, hmod1, alOr(inlineP, func() any { return noInl }))
	lfuncs0 := xaAirModFuncs(lmod0)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs0, fnLblMap0, 0)
	cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs0, fnLblMap, topFn, cmod0))
	lmod := func() any {
		if (prof == nil) {
			return lmod0
		} else {
			return xaAirMkMod(
				xaAirModName(lmod0),
				xaAirModData(lmod0),
				xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, nil),
				xaAirModAttrs(lmod0),
			)
		}
	}()
	_verify := func() any { if alTruthy(verifyIr) { return xaAirM4bVerifyUser(lmod) }; return true }()
	bcloTbl := xaAirRtBcloTable()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	jitNoteP := xaAirM4bJitNoteP(usesJitP, cmod0b)
	s2 := xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, bcloTbl)
	cmod0d := nth(0, s2)
	sst2 := nth(1, s2)
	bcloRefs := nth(2, s2)
	jitSyms := nth(3, s2)
	ipr := func() any { if alTruthy(verifyIr) { return xaAirM4bStage3Verified(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2) }; return xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2) }()
	modf := alHead(ipr)
	sstf := alTail(ipr)
	bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
	udata := xaBuildUserDataPooled(modf)
	rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Emit checked functions and top-level initialization in the same order as the stock ELF path.
// Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
// local
func xaAirM4bStage3VerifiedIrs(funcs any, fnLblMap any, dataMap any, cmod any, topFn any, sst any) any {
	split := xaAirSplitTopFn(funcs, topFn, xaCmodXcmfuns(cmod), nil, nil)
	tgt := xaAirRaTargetX64()
	user := xaObjX64CompileFnsTdIr(alHead(split), fnLblMap, dataMap, cmod, tgt, nil, true, nil)
	top := xaObjX64CompileFnsTdIr(alTail(split), fnLblMap, dataMap, alHead(user), tgt, nil, true, nil)
	init := xaAirM4bCompileInitProgram(alHead(top), topFn, xaAirStreamIrs(alTail(user), sst))
	return []any{
		alHead(init),
		xaAirStreamIrs(alTail(top), alTail(init)),
		xaAppendFast(alTail(user), alTail(top)),
		alHead(top),
	}
}

// local
func xaAirM4bStage3Verified(funcs any, fnLblMap any, dataMap any, cmod any, topFn any, sst any) any {
	r := xaAirM4bStage3VerifiedIrs(funcs, fnLblMap, dataMap, cmod, topFn, sst)
	return alCons(nth(0, r), nth(1, r))
}

// A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
// !caps: (!jit !io !fs-ro !try)
func xaCompileAirElfVerified(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, a64 any, dbg any) any {
	if (xaCliVerifyIrP() == nil) {
		panic("Missing --verify-ir for the verified ELF entry")
	} else if (alTruthy(a64) && alTruthy(dbg)) {
		return xaCompileAirA64ElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg)
	} else if alTruthy(a64) {
		return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
	} else if alTruthy(dbg) {
		return xaCompileAirM4bElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg)
	} else {
		return xaCompileAirM4bElfFullProf(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
	}
}

// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaCompileAirM4bElfFullProf(forms, capsStr, shk, nil, pure, o2, nil, nil)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfPacked(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, nil)
}

// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfO2(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, true)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContracts(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, nil, true, nil)
}

// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContractsO2(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, true, true, nil)
}

// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfEval(forms any) any {
	tcMode := func() any {
		if alTruthy(xaCliNoTypecheckP()) {
			return true
		} else if alTruthy(xaCliStrictTypesP()) {
			return alSym("strict")
		} else {
			return nil
		}
	}()
	return xaCompileAirM4bCmodElf(
		xaAirPrepCmodCore(forms, "all", true, nil, true, nil, nil, nil, true, tcMode, nil, true, nil),
		nil,
	)
}

// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
// !caps: (!jit !io !try)
func xaCompileAirM4bElf(forms any) any {
	packed := xaCompileAirM4bElfPacked(forms)
	return xaChunksToHexSafe(alTail(packed))
}

// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
func xaDaemonPrefix() any {
	return nil
}

// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
// prefix is unused).
// !caps: (!jit !io !try)
func xaDaemonCompile(forms any, _pfx any) any {
	return xaCompileAirM4bElfPacked(forms)
}

// Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
// local
func xaM4bImgStubs(pairs any, tbl any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		nm := alHead(alHead(pairs))
		va := xaLblGetVal(nm, tbl)
		return xaM4bImgStubs(
			alTail(pairs),
			tbl,
			func() any { if numberp(va) { return alCons([]any{nm, alSym("stub"), va, nil}, acc) }; return acc }(),
		)
	}
}

// Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
// local
func xaM4bImgRts(rnames any, fpre any, tbl any, codeEndVa any, seen any, acc any) any {
	if (rnames == nil) {
		return acc
	} else {
		nm := alHead(rnames)
		va := xaLblGetVal(nm, tbl)
		if (numberp(va) && (va >= 4194496) && (va < codeEndVa) && (!(alHas(seen, nm)))) {
			return xaM4bImgRts(
				alTail(rnames),
				fpre,
				tbl,
				codeEndVa,
				alPut(seen, nm, true),
				alCons([]any{nm, alSym("rt"), va, (!(xaSbGetVal(nm, fpre) == nil))}, acc),
			)
		} else {
			return xaM4bImgRts(alTail(rnames), fpre, tbl, codeEndVa, seen, acc)
		}
	}
}

// Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
// local
func xaM4bImgUsers(lfuncs any, fnLblMap any, tbl any, seen any, acc any) any {
	if (lfuncs == nil) {
		return acc
	} else {
		nm := xaAirFnName(alHead(lfuncs))
		ent := alGet(fnLblMap, nm)
		lbl := func() any { if pairp(ent) { return alHead(ent) }; return nil }()
		va := func() any { if stringp(lbl) { return xaLblGetVal(lbl, tbl) }; return nil }()
		if (numberp(va) && (!(alHas(seen, lbl)))) {
			return xaM4bImgUsers(
				alTail(lfuncs),
				fnLblMap,
				tbl,
				alPut(seen, lbl, true),
				alCons([]any{lbl, alSym("user"), va, nm}, acc),
			)
		} else {
			return xaM4bImgUsers(alTail(lfuncs), fnLblMap, tbl, seen, acc)
		}
	}
}

// Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
// local
func xaM4bImgCollectItems(trampIr any, stubIr any, rtKeptMap any, lfuncs any, fnLblMap any, fpre any, tbl any, codeEndVa any) any {
	s0 := xaM4bIrTopLabels(trampIr, alSym("stub"), map[any]any{}, nil)
	s1 := xaM4bIrTopLabels(stubIr, alSym("stub"), alHead(s0), alTail(s0))
	s2 := func() any { if numberp(xaLblGetVal("xa_init_program", tbl)) { return alCons(alCons("xa_init_program", alSym("stub")), alTail(s1)) }; return alTail(s1) }()
	seen1 := alPut(alHead(s1), "xa_init_program", true)
	a0 := xaM4bImgStubs(s2, tbl, nil)
	rnames := func() any { if (rtKeptMap == nil) { return nil }; return mapKeys(rtKeptMap) }()
	a1 := xaM4bImgRts(rnames, fpre, tbl, codeEndVa, seen1, a0)
	return xaM4bImgUsers(lfuncs, fnLblMap, tbl, seen1, a1)
}

// Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
// AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirM4bImageTo(forms any, elfPath any, dumpPath any, o2 any) any {
	cmod0 := xaXaoCmodFpContract(xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true))
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	modData := xaAirModData(hmod)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
	cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
	_verify := xaAirM4bVerifyUser(lmod)
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	bcloTbl := xaAirRtBcloTable()
	index := xaCompTmplIndex(xaAirM4bTmplTexts())
	uRefs := xaAirRtShakeScanModFns(lfuncs, nil)
	qRoots := xaAirM4bModInitRoots(lfuncs, modData)
	raw := xaAirM4bSelectRtRawPrep(uRefs, cmod0b, nil, bcloRefs0, qRoots, bcloTbl, index, nil, true)
	cliMainP := xaAirM4bMainExportP(cmod0b)
	trampIr := xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, nth(4, raw), uRefs, bcloRefs0))
	stubIr := xaAirM4bNonjitStubsIr(nth(4, raw))
	sst1a := xaStreamAddIr(trampIr, 4194304, xaStreamNew(xaElfCodeOff(), nil))
	sst1 := func() any { if (stubIr == nil) { return sst1a }; return xaStreamAddIr(stubIr, 4194304, sst1a) }()
	rpr := xaAirParLowerCompileRt(
		nth(1, raw),
		"x86-64",
		nth(2, raw),
		bcloTbl,
		nth(0, raw),
		nth(3, raw),
		nil,
		cmod0b,
		sst1,
		index,
	)
	sst2a := nth(1, rpr)
	sst2 := []any{
		alHead(sst2a),
		xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1, sst2a)),
		nth(2, sst2a),
	}
	bcloRefs := func() any {
		if pairp(nth(5, raw)) {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2, rpr), alHead(nth(5, raw))))
		} else {
			return xaAirM4bMergeBclos(
				bcloRefs0,
				xaAirRtBcloRefsFromFnLists(nth(2, rpr), nth(0, raw), nil, bcloTbl),
			)
		}
	}()
	ipr3 := xaAirM4bStage3VerifiedIrs(lfuncs, fnLblMap, dataMap, nth(0, rpr), topFn, sst2)
	modf := nth(0, ipr3)
	sstf := nth(1, ipr3)
	userIrs := nth(2, ipr3)
	preInit := nth(3, ipr3)
	initQuos := reverse(xaCmodXcmquos(preInit))
	initArgs := []any{
		xaCmodXcmid(preInit),
		topFn,
		(!(xaCmodXcmtops(preInit) == nil)),
		reverse(xaCmodXcmsymord(preInit)),
		reverse(xaCmodXcmbigord(preInit)),
		func() any { if (initQuos == nil) { return nil }; return reverse(xaCmodXcmstrord(preInit)) }(),
		initQuos,
	}
	jtblM := xaM4bJtblsToMap(
		xaDumpAirMirExtractJtbls(xaCmodXcmdata(modf), nil, nil, map[any]any{}, nil),
		map[any]any{},
	)
	bcloRefsF := xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf))
	udata := xaBuildUserDataPooled(modf)
	rtdata := xaAirM4bRtDataForLive(bcloRefsF, nil, nil, sstf, udata)
	bsssize := 0
	parts := xaStreamFinishElfParts(sstf, rtdata, udata, bsssize, nil)
	elfBytes := xaChunksToBytes(alTail(alAt(parts, 0)))
	_welf := xaObjWriteFile(elfPath, elfBytes)
	tbl3 := alAt(parts, 1)
	fpre := xaBeX64FpxUserTable()
	rawItems := xaM4bImgCollectItems(
		trampIr,
		stubIr,
		nth(4, raw),
		lfuncs,
		fnLblMap,
		fpre,
		tbl3,
		alWrap((4194304 + alAt(parts, 2))),
	)
	coreRoots := xaAirRtCompactCoreRoots()
	errRoots := xaAirM4bTmplErrRoots(coreRoots, nil)
	ctx := []any{
		alSym("rt-air-ctx"),
		elfBytes,
		tbl3,
		alAt(parts, 2),
		alAt(parts, 3),
		alAt(parts, 4),
		alAt(parts, 5),
		bcloRefsF,
		nil,
		rtdata,
		udata,
		bsssize,
		rawItems,
		coreRoots,
		errRoots,
		nil,
		nth(2, sstf),
		userIrs,
		initArgs,
	}
	smir := xaM4bFmtUserMirIrs(userIrs, lfuncs, fnLblMap, jtblM, xaCmodXcmdata(modf), alCons("(\n", nil))
	dump := xaCat5(
		xaCat5(
			"(",
			xaBeX64MirDumpRoot(),
			func() any { if alTruthy(o2) { return " \"air-m4b-o2\"" }; return " \"air-m4b\"" }(),
			"\n",
			xaAirPrintMod(hmod),
		),
		"\n",
		xaAirPrintMod(lmod),
		"\n",
		xaCat3(smir, xaBeX64MirDumpRtAir(ctx), ")\n"),
	)
	writeFile(dumpPath, dump)
	return "OK"
}

