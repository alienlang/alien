// [Alien pure view (ts) | 31 fns, 0 structs | 7 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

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

/** Check a lowered call or tailcall against the indexed handwritten ASM root signature map. */
// local
function xaAcrCAsmSigOk(args: unknown, rets: unknown, table: unknown, rootsM: unknown): unknown {
  const root = xaSbGetVal(xaAirVCalleeName(args), rootsM);
  return (
    (root === null)
      ? true
      : (al_equal(nth(2n, root), rets) ? xaAcrCAsmArgsMatch(tail(args), nth(1n, root), table) : null)
  );
}

/** Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch. */
// local
function xaAcrCCheckAsmInsts(is: unknown, i: unknown, n: unknown, table: unknown, rootsM: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(is, i);
    const op = xaAirInstOp(ins);
    if ((al_truthy(xaAirVAnyCallOpP(op)) &&
      (!(al_truthy(xaAcrCAsmSigOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), null), table, rootsM)))))) {
      throw new Error(("acr-compile: ASM call signature mismatch: " + xaAirVCalleeName(xaAirInstArgs(ins))));
    } else {
      return xaAcrCCheckAsmInsts(is, al_wrap((i + 1n)), n, table, rootsM);
    }
  }
}

/** Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures. */
// local
function xaAcrCCheckAsmBlocks(bs: unknown, i: unknown, n: unknown, table: unknown, rets: unknown, rootsM: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(bs, i);
    const is = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const op = xaAirTermOp(term);
    xaAcrCCheckAsmInsts(is, 0n, xaAirVNinsts(is), table, rootsM);
    if (((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) &&
      (!(al_truthy(xaAcrCAsmSigOk(xaAirTermArgs(term), rets, table, rootsM)))))) {
      throw new Error(("acr-compile: ASM tailcall signature mismatch: " + xaAirVCalleeName(xaAirTermArgs(term))));
    } else {
      return xaAcrCCheckAsmBlocks(bs, al_wrap((i + 1n)), n, table, rets, rootsM);
    }
  }
}

/** Walk every lowered optional runtime routine against the indexed handwritten ASM root map. */
// local
function xaAcrCCheckAsmCallsM(fs: unknown, rootsM: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const f = head(fs);
    const bs = xaAirFnBlocks(f);
    xaAcrCCheckAsmBlocks(bs, 0n, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), rootsM);
    return xaAcrCCheckAsmCallsM(tail(fs), rootsM);
  }
}

/** Check every lowered optional runtime routine against declared handwritten ASM root signatures. */
// local
function xaAcrCCheckAsmCalls(fs: unknown, roots: unknown): unknown {
  return xaAcrCCheckAsmCallsM(fs, xaAcrIndexAsmRoots(roots, new Map()));
}

/** Optimize one compiled x86-64 user function IR list, matching stock non-sandbox -O2 peephole quality. */
// local
function xaAcrCPeephole(irList: unknown, cmod: unknown, o2P: unknown): unknown {
  if ((al_truthy(o2P) || (xaCmodSandboxP(cmod) === null))) {
    return xaPeepholeO2(irList);
  } else {
    return xaPeepholeForMod(irList, cmod);
  }
}

/** Verify post-RA CFG directly on the numeric peephole output; the public entry still normalizes symbolic fixtures. */
// local
function xaAcrCVerifyUserIr(fname: unknown, irList: unknown, jtblMap: unknown, preemptP: unknown): unknown {
  if ((preemptP === null)) {
    return true;
  } else {
    const vr = xaAcrVerifyPostRaCfgNorm(fname, irList, jtblMap);
    if ((pairp(vr) && al_truthy(head(vr)))) {
      return true;
    } else {
      throw new Error(("acr-compile: post-RA CFG verification failed in " + fname));
    }
  }
}

/**
 * Conservative upper bound on the stack bytes one compiled x86-64 function claims below its entry rsp: the return
 * address plus every push / push-i, `sub rsp, +k`, `add rsp, -k`, `lea rsp, [rsp - k]`, and 16 bytes for `and rsp`.
 * Sizes the green-stack guard margin so no guarded entry can step a frame over the guard page (rt_acr_ensure_sched).
 */
// local
function xaAcrCFrameBytes(irList: unknown, acc: unknown): unknown {
  if ((irList === null)) {
    return acc;
  } else {
    const ins = head(irList);
    const op = (pairp(ins) ? head(ins) : -1n);
    const add = (() => {
      switch (op) {
        case 18n:
        case 20n:
        {
          return 8n;
        }
        case 12n:
        {
          const k = nth(2n, ins);
          if ((al_equal(nth(1n, ins), 4n) && numberp(k) && (k > 0n))) {
            return k;
          } else {
            return 0n;
          }
        }
        case 11n:
        {
          const k = nth(2n, ins);
          if ((al_equal(nth(1n, ins), 4n) && numberp(k) && (k < 0n))) {
            return (0n - k);
          } else {
            return 0n;
          }
        }
        case 14n:
        {
          const k = nth(3n, ins);
          if ((al_equal(nth(1n, ins), 4n) && al_equal(nth(2n, ins), 4n) && numberp(k) && (k < 0n))) {
            return (0n - k);
          } else {
            return 0n;
          }
        }
        case 31n:
        {
          if (al_equal(nth(1n, ins), 4n)) {
            return 16n;
          } else {
            return 0n;
          }
        }
        default:
        {
          return 0n;
        }
      }
    })();
    return xaAcrCFrameBytes(tail(irList), (acc + add));
  }
}

/** Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list. */
// local
function xaAcrCMaxFrame(mf: unknown, irList: unknown): unknown {
  const fb = xaAcrCFrameBytes(irList, 8n);
  if ((fb > mf)) {
    return fb;
  } else {
    return mf;
  }
}

/** Compile and check one function with a pre-allocated RA target before handing IR to either assembler path. */
// local
function xaAcrCCompileOne(afn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, target: unknown): unknown {
  const oldData = xaCmodXcmdata(cmod);
  const res = xaBeX64CompileFnWithTgt(
    afn,
    fnLblMap,
    dataMap,
    cmod,
    null,
    al_bool((!(xaCmodSandboxP(cmod) === null))),
    target
  );
  if (al_truthy(xaAirErrP(res))) {
    throw new Error(tail(res));
  } else {
    const payload = tail(res);
    const newCmod = nth(1n, payload);
    const opt = xaAcrCPeephole(head(payload), newCmod, o2P);
    const jtblMap = (
      al_truthy(preemptP)
        ? xaAcrExtractJtbls(xaCmodXcmdata(newCmod), oldData, null, new Map())
        : null
    );
    xaAcrCVerifyUserIr(xaAirFnName(afn), opt, jtblMap, preemptP);
    return cons(opt, xaParResetCode(newCmod));
  }
}

/** Stream checked non-top user definitions sequentially, retaining their maximum frame claim. */
// local
function xaAcrCCompileUserFnsSeq(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, target: unknown, sst: unknown, mf: unknown): unknown {
  if ((funcs === null)) {
    return [cmod, sst, mf];
  } else {
    const r = xaAcrCCompileOne(head(funcs), fnLblMap, dataMap, cmod, o2P, preemptP, target);
    const ir = head(r);
    return xaAcrCCompileUserFnsSeq(tail(funcs), fnLblMap, dataMap, tail(r), o2P, preemptP, target, xaStreamAddFnIr(ir, 4194304n, sst), xaAcrCMaxFrame(mf, ir));
  }
}

/** Compile, verify post-RA CFG, and stream one parallel worker's chunk of ACR user functions. */
// local
function xaAcrCParCompileUserLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, o2P: unknown, preemptP: unknown, target: unknown, sst: unknown, sdefs: unknown, mf: unknown): unknown {
  if ((funcs === null)) {
    return [mod, sst, sdefs, mf];
  } else {
    const r = xaAcrCCompileOne(head(funcs), fnLblMap, dataMap, mod, o2P, preemptP, target);
    const opt = head(r);
    const nmod = tail(r);
    const streamed = xaParStreamFn(opt, sst, sdefs);
    return xaAcrCParCompileUserLoop(tail(funcs), fnLblMap, dataMap, nmod, o2P, preemptP, target, head(streamed), tail(streamed), xaAcrCMaxFrame(mf, opt));
  }
}

/** Parallel x86-64 ACR user codegen worker returning a 16-byte-aligned packed chunk plus its max frame claim. */
export function xaAcrCParCompileUserChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const o2P = nth(5n, task);
  const preemptP = nth(6n, task);
  const m0 = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const target = xaAirRaTargetX64();
  const res = xaAcrCParCompileUserLoop(chunkFuncs, fnLblMap, dataMap, m0, o2P, preemptP, target, xaStreamNew(0n, null), null, 0n);
  const mfMod = nth(0n, res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const chunkMf = nth(3n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mfMod),
    xaCmodXcmsymord(mfMod),
    xaCmodXcmstrord(mfMod),
    xaCmodXcmbigord(mfMod),
    xaCmodXcmquos(mfMod),
    xaCmodXcmdata(mfMod),
    chunkMf
  ];
}

/** Fold the maximum frame byte claim across all parallel x86-64 worker chunk results. */
// local
function xaAcrCFoldChunkMf(resVec: unknown, i: unknown, n: unknown, mf: unknown): unknown {
  if ((i >= n)) {
    return mf;
  } else {
    const cmf = nth(11n, al_at(resVec, i));
    return xaAcrCFoldChunkMf(resVec, al_wrap((i + 1n)), n, ((cmf > mf) ? cmf : mf));
  }
}

/** Compile and post-RA verify non-top user functions using parallel pmap-vec workers when >= 16 functions exist. */
// local
function xaAcrCCompileUserFns(funcs: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, sst: unknown, mf: unknown): unknown {
  const nFns = xaListLen(funcs);
  if (((nFns >= 16n) && (xaCmodSandboxP(cmod) === null))) {
    const cmodp = xaAirPreinternDataLoop(modData, cmod);
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = ((nFns >= 32n) ? 8n : 4n);
    const id0 = xaCmodXcmid(cmodp);
    const tasks = xaAirSplitChunksRr(funcs, nworkers, id0, 10000000n, cmodw, fnLblMap, dataMap, o2P, preemptP);
    const resVec = pmapVec(xaAcrCParCompileUserChunk, tasks);
    const mf1 = xaAcrCFoldChunkMf(resVec, 0n, al_len(resVec), mf);
    const pos0 = head(sst);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst));
    const merged = xaParMergeChunksOpts(
      resVec,
      0n,
      cmodp,
      4194304n,
      pos0a,
      nth(1n, sst),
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
      true
    );
    return [head(merged), tail(merged), mf1];
  } else {
    return xaAcrCCompileUserFnsSeq(funcs, fnLblMap, dataMap, cmod, o2P, preemptP, xaAirRaTargetX64(), sst, mf);
  }
}

/** Compile shaken optional ACR runtime routines in parallel via pmap-vec when >= 16 routines survive. */
// local
function xaAcrCCompileOptFns(optFns: unknown, optData: unknown, mergedLbls: unknown, optDm: unknown, cmod0d: unknown, sst2: unknown): unknown {
  const nOpt = xaListLen(optFns);
  if (((nOpt >= 16n) && (xaCmodSandboxP(cmod0d) === null))) {
    const cmodp = xaAirPreinternDataLoop(optData, cmod0d);
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = ((nOpt >= 32n) ? 8n : 4n);
    const id0 = xaCmodXcmid(cmodp);
    const tasks = xaAirSplitChunksRr(optFns, nworkers, id0, 10000000n, cmodw, mergedLbls, optDm, null, null);
    const resVec = pmapVec(xaAirParCompileChunk, tasks);
    const pos0 = head(sst2);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst2));
    return xaParMergeChunksOpts(
      resVec,
      0n,
      cmodp,
      4194304n,
      pos0a,
      nth(1n, sst2),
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
      true
    );
  } else {
    return xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, null, sst2);
  }
}

/** Collect sequential top-init IR while retaining its contribution to the frame guard. */
// local
function xaAcrCCompileTopFns(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, preemptP: unknown, target: unknown, acc: unknown, mf: unknown): unknown {
  if ((funcs === null)) {
    return [cmod, reverse(acc), mf];
  } else {
    const r = xaAcrCCompileOne(head(funcs), fnLblMap, dataMap, cmod, o2P, preemptP, target);
    const ir = head(r);
    return xaAcrCCompileTopFns(tail(funcs), fnLblMap, dataMap, tail(r), o2P, preemptP, target, cons(ir, acc), xaAcrCMaxFrame(mf, ir));
  }
}

/**
 * Rewrite the normalized ACR .data so the quad after (label "acr_max_frame") holds `mf`; fails closed when the
 * label or its quad is missing (the runtime would otherwise size the guard margin for a zero-byte frame).
 */
// local
function xaAcrCPatchMaxFrame(xs: unknown, mf: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    throw new Error("acr-compile: acr_max_frame missing from the ACR runtime .data");
  } else if ((pairp(head(xs)) &&
    al_equal(head(head(xs)), 0n) &&
    al_equal(nth(1n, head(xs)), "acr_max_frame"))) {
    if ((pairp(tail(xs)) && pairp(head(tail(xs))) && al_equal(head(head(tail(xs))), 46n))) {
      return xaAppendFast(reverse(acc), cons(head(xs), cons([46n, mf], tail(tail(xs)))));
    } else {
      throw new Error("acr-compile: acr_max_frame is not followed by a quad");
    }
  } else {
    return xaAcrCPatchMaxFrame(tail(xs), mf, cons(head(xs), acc));
  }
}

/** Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln). */
export function xaAcrCDropDioEpollForms(forms: unknown, acc: unknown): unknown {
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
export function xaAcrCDropDioEpollSigs(sigs: unknown, acc: unknown): unknown {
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
    const manifest = xaAcrPrepareManifest(man);
    const stockRaw = tail(manifest);
    const vr = head(manifest);
    if ((!al_truthy(xaAcrOkP(vr)))) {
      throw new Error(tail(vr));
    } else if ((!(xaAcrManBridgeMap(man) === null))) {
      throw new Error("acr-compile: unexpected bridge-map in bundled ACR runtime manifest");
    } else {
      const vv = tail(vr);
      const optData = nth(0n, vv);
      const optRforms0 = nth(1n, vv);
      const optSigs = nth(2n, vv);
      const optLbls = nth(3n, vv);
      const asmNorm = nth(4n, vv);
      const dataNorm0 = nth(5n, vv);
      const userLfuncs = xaAirModFuncs(lmod1);
      const uRefs0 = xaAirRtShakeScanModFns(userLfuncs, null);
      const optUserRefs = ((bcloRefs1 === null) ? uRefs0 : xaRevPrepend(bcloRefs1, uRefs0));
      const asmOptRefs = xaAcrScanX64AsmRefs(asmNorm, null);
      const shaken = xaAcrShakeOptBundle(optRforms0, dataNorm0, asmOptRefs, optUserRefs, fnLblMap, "x86-64");
      const optRforms = nth(0n, shaken);
      const dataNorm = nth(1n, shaken);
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
        const uRefs1 = xaAirRtShakeScanModFns(optFns, uRefs0);
        const asmRefs = xaAcrRtStockAsmRefs();
        const uRefs = ((asmRefs === null) ? uRefs1 : xaAppendFast(asmRefs, uRefs1));
        const s2 = xaAirM4bStage2RtFromRefs(uRefs, cmod0b, null, bcloRefs1, null, null);
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const optDm = xaBeX64BuildDataMapLoop(optData, new Map());
        const opr = xaAcrCCompileOptFns(optFns, optData, mergedLbls, optDm, cmod0d, sst2);
        const cmodOpt = xaCmodUpd(head(opr), _code, null);
        const sstOpt0 = tail(opr);
        const sstOpt = ((asmNorm === null) ? sstOpt0 : xaStreamAddIr(asmNorm, 4194304n, sstOpt0));
        const fSp = xaAirSplitTopFn(userLfuncs, topFn, xaCmodXcmfuns(cmodOpt), null, null);
        const fpr = xaAcrCCompileUserFns(head(fSp), xaAirModData(lmod1), fnLblMap, dataMap, cmodOpt, o2P, preemptP, sstOpt, 0n);
        const cmod1 = xaCmodUpd(nth(0n, fpr), _code, null);
        const sst3 = nth(1n, fpr);
        const tpr = xaAcrCCompileTopFns(tail(fSp), fnLblMap, dataMap, cmod1, o2P, preemptP, xaAirRaTargetX64(), null, nth(2n, fpr));
        const ipr = xaAirM4bCompileInitProgram(nth(0n, tpr), topFn, sst3);
        const modf = head(ipr);
        const sstf = xaAirStreamIrs(nth(1n, tpr), tail(ipr));
        const bcloRefsF = xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf));
        const rtdata0 = xaAirM4bRtDataOpts(bcloRefsF, null);
        const mf = nth(2n, tpr);
        const rtdata = (
          (dataNorm === null)
            ? rtdata0
            : xaAppendFast(rtdata0, cons([xaOpId("align8")], xaAcrCPatchMaxFrame(dataNorm, mf, null)))
        );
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

/** True when the quad right after (label lbl) in normalized .data xs holds exactly v. */
export function xaAcrCQuadAfterP(xs: unknown, lbl: unknown, v: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return null;
  } else if ((al_equal(head(head(xs)), 0n) && al_equal(nth(1n, head(xs)), lbl))) {
    return (al_equal(head(head(tail(xs))), 46n) && al_equal(nth(1n, head(tail(xs))), v));
  } else {
    return xaAcrCQuadAfterP(tail(xs), lbl, v);
  }
}

/**
 * Self-test the green-stack frame accounting behind the guard margin: pushes, `sub rsp, +k`, `add rsp, -k`,
 * `lea rsp, [rsp - k]`, `and rsp`, ignoring positive stack restores, running max, and fail-closed .data patching.
 */
/** @caps (!try) */
export function xaAcrSelftestFrameGuard(): unknown {
  const ir = [
    [0n, "xfn_fg"],
    [70n, 11n, 504n],
    [22n, 4n, 11n],
    [5n, "be", "rt_sb_stack_err"],
    [18n, 5n],
    [1n, 5n, 4n],
    [20n, 3n],
    [18n, 3n],
    [20n, 7n],
    [12n, 4n, 4096n],
    [11n, 4n, -64n],
    [11n, 4n, 64n],
    [14n, 4n, 4n, -128n],
    [14n, 4n, 4n, 128n],
    [31n, 4n, -16n],
    [9n, "rt_acr_poll"],
    [1n, 4n, 5n],
    [19n, 5n],
    [21n]
  ];
  const fb = xaAcrCFrameBytes(ir, 8n);
  const mf = xaAcrCMaxFrame(xaAcrCMaxFrame(0n, ir), [[21n]]);
  const dn = xaNormInsts(xaAcrRtDataIr());
  const pd = xaAcrCPatchMaxFrame(dn, 12345n, null);
  const miss = xaTry(
    (() => {
      return xaAcrCPatchMaxFrame([[0n, "acr_other"], [46n, 0n]], 1n, null);
    })
  );
  if ((!(al_equal(fb, 4344n)))) {
    throw new Error(("acr-frame-guard-selftest: frame bytes " + String(fb) + " != 4344"));
  } else if ((!(al_equal(mf, 4344n)))) {
    throw new Error(("acr-frame-guard-selftest: max frame " + String(mf) + " != 4344"));
  } else if ((!(al_truthy(xaAcrCQuadAfterP(pd, "acr_max_frame", 12345n))))) {
    throw new Error("acr-frame-guard-selftest: acr_max_frame was not patched");
  } else if ((!(al_equal(xaListLen(pd), xaListLen(dn))))) {
    throw new Error("acr-frame-guard-selftest: patch changed the .data length");
  } else if ((vecp(miss) && al_eq(al_at(miss, 0n), sym("ok")))) {
    throw new Error("acr-frame-guard-selftest: missing acr_max_frame label accepted");
  } else {
    return "acr-frame-guard-selftest ok (frame=4344, patch + fail-closed)";
  }
}

/**
 * Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
 * par, green-stack frame-guard accounting, and opt-in soft-real-time QoS).
 */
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
  const r8 = xaAcrSelftestFrameGuard();
  const _8 = xaAcrCShowSelftest(r8);
  const r9 = xaAcrSelftestRtQos();
  const _9 = xaAcrCShowSelftest(r9);
  return "acr-selftest-all ok (9/9)";
}

