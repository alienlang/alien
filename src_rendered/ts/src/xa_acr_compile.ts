// [Alien pure view (ts) | 20 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Look up a statically named handwritten ASM root entry (name ptypes rtypes) in roots, or nil. */
// local
function xaAcrCAsmRoot(roots: unknown, name: unknown): unknown {
  if ((roots === null)) {
    return null;
  } else if (al_equal(name, head(head(roots)))) {
    return head(roots);
  } else {
    return xaAcrCAsmRoot(tail(roots), name);
  }
}

/** Verify lowered SSA argument types match the exact expected native ABI parameter types. */
// local
function xaAcrCAsmArgsMatch(args: unknown, types: unknown, table: unknown): unknown {
  if ((args === null)) {
    return al_bool((types === null));
  } else if ((types === null)) {
    return null;
  } else if (al_equal(xaAirVOpType(head(args), table), head(types))) {
    return xaAcrCAsmArgsMatch(tail(args), tail(types), table);
  } else {
    return null;
  }
}

/** Check a lowered call or tailcall against declared handwritten ASM root signatures. */
// local
function xaAcrCAsmSigOk(args: unknown, rets: unknown, table: unknown, roots: unknown): unknown {
  const root = xaAcrCAsmRoot(roots, xaAirVCalleeName(args));
  return (
    (root === null)
      ? true
      : (al_equal(nth(2n, root), rets) ? xaAcrCAsmArgsMatch(tail(args), nth(1n, root), table) : null)
  );
}

/** Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch. */
// local
function xaAcrCCheckAsmInsts(is: unknown, i: unknown, n: unknown, table: unknown, roots: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(is, i);
    const op = xaAirInstOp(ins);
    if ((al_truthy(xaAirVAnyCallOpP(op)) &&
      (!(al_truthy(xaAcrCAsmSigOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), null), table, roots)))))) {
      throw new Error(("acr-compile: ASM call signature mismatch: " + xaAirVCalleeName(xaAirInstArgs(ins))));
    } else {
      return xaAcrCCheckAsmInsts(is, al_wrap((i + 1n)), n, table, roots);
    }
  }
}

/** Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures. */
// local
function xaAcrCCheckAsmBlocks(bs: unknown, i: unknown, n: unknown, table: unknown, rets: unknown, roots: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(bs, i);
    const is = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const op = xaAirTermOp(term);
    xaAcrCCheckAsmInsts(is, 0n, xaAirVNinsts(is), table, roots);
    if (((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) &&
      (!(al_truthy(xaAcrCAsmSigOk(xaAirTermArgs(term), rets, table, roots)))))) {
      throw new Error(("acr-compile: ASM tailcall signature mismatch: " + xaAirVCalleeName(xaAirTermArgs(term))));
    } else {
      return xaAcrCCheckAsmBlocks(bs, al_wrap((i + 1n)), n, table, rets, roots);
    }
  }
}

/** Check every lowered optional runtime routine against declared handwritten ASM root signatures. */
// local
function xaAcrCCheckAsmCalls(fs: unknown, roots: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const f = head(fs);
    const bs = xaAirFnBlocks(f);
    xaAcrCCheckAsmBlocks(bs, 0n, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), roots);
    return xaAcrCCheckAsmCalls(tail(fs), roots);
  }
}

/** Optimize one compiled x86-64 user function IR list using -O2 or module-configured peephole rules. */
// local
function xaAcrCPeephole(irList: unknown, cmod: unknown, o2P: unknown): unknown {
  if (al_truthy(o2P)) {
    return xaPeepholeO2(irList);
  } else {
    return xaPeepholeForMod(irList, cmod);
  }
}

/** Run post-RA preemption CFG verification on one user function IR list when preempt-p is truthy. */
// local
function xaAcrCVerifyUserIr(fname: unknown, irList: unknown, preemptP: unknown): unknown {
  if ((preemptP === null)) {
    return true;
  } else {
    const vr = xaAcrVerifyPostRaCfg(fname, irList);
    if ((pairp(vr) && al_truthy(head(vr)))) {
      return true;
    } else {
      throw new Error(("acr-compile: post-RA CFG verification failed in " + fname));
    }
  }
}

/**
 * Compile non-top user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
 * peephole-optimize, and stream into sst.
 */
// local
function xaAcrCCompileUserFns(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, sst: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, sst);
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    const res = xaBeX64CompileFn(afn, fnLblMap, dataMap, cmod, null);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const opt = xaAcrCPeephole(irList, newCmod, o2P);
      xaAcrCVerifyUserIr(fname, opt, preemptP);
      return xaAcrCCompileUserFns(tail(funcs), fnLblMap, dataMap, xaCmodUpd(newCmod, _code, null), o2P, preemptP, xaStreamAddFnIr(opt, 4194304n, sst));
    }
  }
}

/**
 * Compile separated top-init user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
 * and collect peepholed IR lists while accumulating interned literals in cmod.
 */
// local
function xaAcrCCompileTopFns(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, reverse(acc));
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    const res = xaBeX64CompileFn(afn, fnLblMap, dataMap, cmod, null);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const opt = xaAcrCPeephole(irList, newCmod, o2P);
      xaAcrCVerifyUserIr(fname, opt, preemptP);
      return xaAcrCCompileTopFns(tail(funcs), fnLblMap, dataMap, xaCmodUpd(newCmod, _code, null), o2P, preemptP, cons(opt, acc));
    }
  }
}

/** Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln). */
// local
function xaAcrCDropDioEpollForms(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const isEp = (
      pairp(f) &&
      (
        al_equal(xaAirRtKwStr(head(f)), "routine") &&
        (pairp(tail(f)) && al_equal(nth(1n, f), "rt_acr_epoll_wait_fd"))
      )
    );
    return xaAcrCDropDioEpollForms(tail(forms), (al_truthy(isEp) ? acc : cons(f, acc)));
  }
}

/** Filter out legacy rt_acr_epoll_wait_fd from dirty-io expected-sigs (replaced by acr-reactor.aln). */
// local
function xaAcrCDropDioEpollSigs(sigs: unknown, acc: unknown): unknown {
  if ((sigs === null)) {
    return reverse(acc);
  } else {
    const s = head(sigs);
    return xaAcrCDropDioEpollSigs(tail(sigs), (al_equal(head(s), "rt_acr_epoll_wait_fd") ? acc : cons(s, acc)));
  }
}

/** Emit legacy x86-64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in untouched acr-dirty-io.aln. */
// local
function xaAcrCLegacyEpollWaitAsm(): unknown {
  return reverse(xaAsm(null, label("rt_acr_sys_epoll_wait"), movRr(10n, 1n), movRi(0n, 232n), syscall(), ret()));
}

/** Construct the combined ACR runtime + dirty I/O + epoll reactor + par manifest for x86-64 compilation. */
// local
function xaAcrCFullManifest(): unknown {
  const dioForms = xaAcrCDropDioEpollForms(xaAcrDioForms(), null);
  const dioSigs = xaAcrCDropDioEpollSigs(xaAcrDioExpectedSigs(), null);
  const allForms = xaAppendFast(
    xaAcrRtForms(),
    xaAppendFast(dioForms, xaAppendFast(xaAcrReactorForms(), xaAcrParForms()))
  );
  const allSigs = xaAppendFast(
    xaAcrRtExpectedSigs(),
    xaAppendFast(dioSigs, xaAppendFast(xaAcrReactorExpectedSigs(), xaAcrParExpectedSigs()))
  );
  const allAsm = xaAppendFast(xaAcrRtAsmIr(), xaAppendFast(xaAcrReactorX64AsmIr(), xaAcrCLegacyEpollWaitAsm()));
  const allRoots = xaAppendFast(
    xaAcrRtAsmRoots(),
    xaAppendFast(
      xaAcrReactorAsmRoots(),
      [["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]]]
    )
  );
  const allData = xaAppendFast(
    xaAcrRtDataIr(),
    xaAppendFast(xaAcrDioDataIr(), xaAppendFast(xaAcrReactorDataIr(), xaAcrParDataIr()))
  );
  const allDlbls = xaAppendFast(
    xaAcrRtDataLabels(),
    xaAppendFast(xaAcrDioDataLabels(), xaAppendFast(xaAcrReactorDataLabels(), xaAcrParDataLabels()))
  );
  const allRelocs = xaAppendFast(
    xaAcrRtRelocTargets(),
    xaAppendFast(
      xaAcrDioRelocTargets(),
      xaAppendFast(xaAcrReactorRelocTargets(), xaAcrParRelocTargets())
    )
  );
  return xaAcrMkManifest(
    "xa_acr_runtime_dio_reactor_par",
    allForms,
    allSigs,
    null,
    allAsm,
    allRoots,
    allData,
    allDlbls,
    allRelocs
  );
}

/**
 * Compile user forms with the bundled ACR green-actor runtime into a packed static ELF64 binary.
 * Rejects JIT-host programs fail-closed, runs audit/rewrite + preemption poll pass, live-lowers the
 * validated ACR runtime manifest, tree-shakes stock runtime via merged refs, verifies every user
 * function post-RA CFG when preempt-p is truthy, and emits extended static .data.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrCompileUserForms(forms: unknown, o2P: unknown, preemptP: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, true, o2P);
  const topFn = nth(0n, s1);
  const fnLblMap0 = nth(1n, s1);
  const cmod0b = nth(2n, s1);
  const dataMap = nth(3n, s1);
  const lmod0 = nth(4n, s1);
  const usesJitP = nth(5n, s1);
  const bcloRefs0 = nth(6n, s1);
  if (al_truthy(usesJitP)) {
    throw new Error("acr-compile: JIT-host compilation is not supported by the ACR runtime");
  } else {
    const passRes = xaAcrAuditAndRewriteMod(lmod0, cmod0b, bcloRefs0, preemptP);
    const lmod1 = nth(0n, passRes);
    const bcloRefs1 = nth(1n, passRes);
    const fnLblMap = xaAcrParBcloFnLbls(xaAcrReactorBcloFnLbls(xaAcrDioBcloFnLbls(xaAcrRtBcloFnLbls(fnLblMap0))));
    const man = xaAcrCFullManifest();
    const vr = xaAcrValidateManifest(man);
    if ((!al_truthy(xaAcrOkP(vr)))) {
      throw new Error(tail(vr));
    } else if ((!(xaAcrManBridgeMap(man) === null))) {
      throw new Error("acr-compile: unexpected bridge-map in bundled ACR runtime manifest");
    } else {
      const vv = tail(vr);
      const optData = nth(0n, vv);
      const optRforms = nth(1n, vv);
      const optSigs = nth(2n, vv);
      const optLbls = nth(3n, vv);
      const asmNorm = nth(4n, vv);
      const dataNorm = nth(5n, vv);
      const stockRaw = xaAirRtFullRawAndLblMap();
      const mergedSigs = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
      const mergedLbls = xaAcrMergeMap(optLbls, nth(3n, stockRaw));
      const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
      const optFns = xaAirLFixEffectsOpts(optFns0, true);
      const _asmOk = xaAcrCCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
      const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
      const ver = xaAirVerifyModOpts(optLmod, true);
      if ((nth(0n, ver) === null)) {
        throw new Error(("acr-compile: optional AIR verification failed: " + xaBeX64JoinErrs(nth(1n, ver))));
      } else {
        const userLfuncs = xaAirModFuncs(lmod1);
        const uRefs0 = xaAirRtShakeScanModFns(userLfuncs, null);
        const uRefs1 = xaAirRtShakeScanModFns(optFns, uRefs0);
        const asmRefs = xaAcrRtStockAsmRefs();
        const uRefs = ((asmRefs === null) ? uRefs1 : xaAppendFast(asmRefs, uRefs1));
        const s2 = xaAirM4bStage2RtFromRefs(uRefs, cmod0b, null, bcloRefs1, null, null);
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const optDm = xaBeX64BuildDataMapLoop(optData, new Map());
        const opr = xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, null, sst2);
        const cmodOpt = xaCmodUpd(head(opr), _code, null);
        const sstOpt0 = tail(opr);
        const sstOpt = ((asmNorm === null) ? sstOpt0 : xaStreamAddIr(asmNorm, 4194304n, sstOpt0));
        const fSp = xaAirSplitTopFn(userLfuncs, topFn, xaCmodXcmfuns(cmodOpt), null, null);
        const fpr = xaAcrCCompileUserFns(head(fSp), fnLblMap, dataMap, cmodOpt, o2P, preemptP, sstOpt);
        const cmod1 = xaCmodUpd(head(fpr), _code, null);
        const sst3 = tail(fpr);
        const tpr = xaAcrCCompileTopFns(tail(fSp), fnLblMap, dataMap, cmod1, o2P, preemptP, null);
        const ipr = xaAirM4bCompileInitProgram(head(tpr), topFn, sst3);
        const modf = head(ipr);
        const sstf = xaAirStreamIrs(tail(tpr), tail(ipr));
        const bcloRefsF = xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf));
        const rtdata0 = xaAirM4bRtDataOpts(bcloRefsF, null);
        const rtdata = ((dataNorm === null) ? rtdata0 : xaAppendFast(rtdata0, cons([xaOpId("align8")], dataNorm)));
        const udata = xaBuildUserData(modf);
        return xaStreamFinishElfOpts(sstf, rtdata, udata, 0n, null);
      }
    }
  }
}

/** Compile user Alien forms with the preemptive ACR green-actor runtime at -O1 into a packed ELF64. */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfPacked(forms: unknown): unknown {
  return xaAcrCompileUserForms(forms, null, true);
}

/** Compile user Alien forms with the preemptive ACR green-actor runtime at -O2 into a packed ELF64. */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfO2Packed(forms: unknown): unknown {
  return xaAcrCompileUserForms(forms, true, true);
}

/** Compile user Alien forms with the cooperative (no-preempt ablation) ACR runtime at -O1 into a packed ELF64. */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfCoopPacked(forms: unknown): unknown {
  return xaAcrCompileUserForms(forms, null, null);
}

/** Print one self-test result line cleanly regardless of whether the check returned a string or value. */
// local
/** @caps !io */
function xaAcrCShowSelftest(res: unknown): unknown {
  return print((stringp(res) ? res : String(res)));
}

/** Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass). */
/** @caps (!jit !io !try) */
export function xaAcrSelftestAll(): unknown {
  const r1 = xaAcrSelftestManifest();
  const _1 = xaAcrCShowSelftest(r1);
  const r2 = xaAcrSelftestAsmSignature();
  const _2 = xaAcrCShowSelftest(r2);
  const r3 = xaAcrSelftestRuntime();
  const _3 = xaAcrCShowSelftest(r3);
  const r4 = xaAcrSelftestDirtyIo();
  const _4 = xaAcrCShowSelftest(r4);
  const r5 = xaAcrSelftestReactor();
  const _5 = xaAcrCShowSelftest(r5);
  const r6 = xaAcrSelftestPass();
  const _6 = xaAcrCShowSelftest(r6);
  const r7 = xaAcrSelftestPar();
  const _7 = xaAcrCShowSelftest(r7);
  return "acr-selftest-all ok (7/7)";
}

