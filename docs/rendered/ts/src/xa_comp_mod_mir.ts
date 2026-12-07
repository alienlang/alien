// [Alien pure view (ts) | 72 fns, 0 structs | 8 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
 * the reversed list of per-function instruction chunks.
 */
export function xaAirLeanCodeLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return acc;
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, null, true);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const newCmod = nth(1n, payload);
      const opt = xaPeepholeForMod(nth(0n, payload), newCmod);
      return xaAirLeanCodeLoop(tail(funcs), fnLblMap, dataMap, newCmod, cons(xaNormInsts(opt), acc));
    }
  }
}

/** Concatenate reversed per-function chunks into one forward instruction stream. */
export function xaAirLeanConcatRev(chunks: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return acc;
  } else {
    return xaAirLeanConcatRev(tail(chunks), xaAppendFast(head(chunks), acc));
  }
}

/**
 * Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
 * `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
 */
export function xaAirLeanLabelSets(insts: unknown, refs: unknown, defs: unknown): unknown {
  if ((insts === null)) {
    return cons(refs, defs);
  } else {
    const ins = head(insts);
    if (((head(ins) === 0n) && stringp(nth(1n, ins)))) {
      return xaAirLeanLabelSets(tail(insts), refs, xaSbPut(nth(1n, ins), true, defs));
    } else {
      return xaAirLeanLabelSets(tail(insts), xaAirLeanStrOps(tail(ins), refs), defs);
    }
  }
}

/** Add the string operands of one instruction to the reference set. */
export function xaAirLeanStrOps(ops: unknown, refs: unknown): unknown {
  if ((ops === null)) {
    return refs;
  } else if (stringp(head(ops))) {
    return xaAirLeanStrOps(tail(ops), xaSbPut(head(ops), true, refs));
  } else {
    return xaAirLeanStrOps(tail(ops), refs);
  }
}

/**
 * Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
 * stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
 */
export function xaAirLeanSeedExt(names: unknown, defs: unknown, va: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else if (al_truthy(xaSbHasP(head(names), defs))) {
    return xaAirLeanSeedExt(tail(names), defs, va, tbl);
  } else {
    return xaAirLeanSeedExt(tail(names), defs, al_wrap((va + 16n)), xaLblPut(head(names), va, tbl));
  }
}

/**
 * Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
 * ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
 * any opcode the model does not cover).
 */
/** @caps (!jit !io !try) */
export function xaDumpAirLeanCore(forms: unknown, o2: unknown): unknown {
  const cmod0 = xaAirPrepCmodOpts(forms, "all", true, null, true, o2, null, null, true);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0);
  const code = xaAirLeanConcatRev(xaAirLeanCodeLoop(lfuncs, fnLblMap, dataMap, cmod0b, null), null);
  const sets = xaAirLeanLabelSets(code, new Map(), new Map());
  const seed = xaAirLeanSeedExt(mapKeys(head(sets)), tail(sets), 71303168n, null);
  const rel = xaRelaxCodeChunk(code, xaElfCodeOff(), 4194304n, seed);
  const tbl = nth(1n, rel);
  const __th_1 = null;
  const __th_2 = xaLeanCollectIrRaw(nth(2n, rel), xaElfCodeOff(), 4194304n, tbl, __th_1);
  const __th_3 = reverse(__th_2);
  return xaLeanFormatLiveIr(__th_3);
}

/** Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirLeanTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirLeanCore(forms, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirLeanO2To(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirLeanCore(forms, true);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Sequentially compile AIR-L functions with hoisted GC and no-heap-regs facts, peephole-optimize, and stream into `sst`. */
// local
function xaAirCompileFnsTgtFactsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown, target: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, sst);
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithFactsNhr(
      afn,
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(cmod) === null))),
      target,
      null,
      nogcFns,
      nhrCtx
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const opt = xaPeepholeForMod(irList, newCmod);
      const nsst = xaStreamAddFnIr(opt, 4194304n, sst);
      return xaAirCompileFnsTgtFactsLoop(tail(funcs), fnLblMap, dataMap, newCmod, fastRaP, nsst, target, nogcFns, nhrCtx);
    }
  }
}

/** Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`. */
export function xaAirCompileFnsTgtLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown, target: unknown): unknown {
  return xaAirCompileFnsTgtFactsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, target, xaBeX64ComputeNogcFns(funcs), xaBeX64MkNhrCtx(funcs, target));
}

/** Sequentially compile AIR-L functions using the default x86-64 RA target. */
export function xaAirCompileFnsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown): unknown {
  return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64());
}

/** Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list. */
export function xaAirParCompileChunkLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, fastRaP: unknown, sst: unknown, sdefs: unknown, target: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  if ((funcs === null)) {
    return [mod, sst, sdefs];
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithFactsNhr(
      afn,
      fnLblMap,
      dataMap,
      mod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(mod) === null))),
      target,
      null,
      nogcFns,
      nhrCtx
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(irList, newMod) : xaPeepholeO2(irList));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirParCompileChunkLoop(tail(funcs), fnLblMap, dataMap, xaParResetCode(newMod), fastRaP, nsst, nsdefs, target, nogcFns, nhrCtx);
    }
  }
}

/** Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals. */
export function xaAirParCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const fastRaP = nth(5n, task);
  const facts = nth(6n, task);
  const nogcFns = (pairp(facts) ? head(facts) : null);
  const nhrCtx = (pairp(facts) ? tail(facts) : sym("local"));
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
  const res = xaAirParCompileChunkLoop(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, xaStreamNew(0n, null), null, target, nogcFns, nhrCtx);
  const mf = head(res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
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
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf)
  ];
}

/** Deterministic round-robin bucket distributor for balanced parallel compilation chunks */
export function xaAirRrDealLoop(items: unknown, k: unknown, nworkers: unknown, bmap: unknown): unknown {
  if ((items === null)) {
    return bmap;
  } else {
    const cur = xaSbGetVal(k, bmap);
    const nbmap = xaSbPut(k, cons(head(items), cur), bmap);
    const nk = al_wrap((k + 1n));
    const nk2 = ((nk >= nworkers) ? 0n : nk);
    return xaAirRrDealLoop(tail(items), nk2, nworkers, nbmap);
  }
}

/** Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges. */
export function xaAirRrBuildChunksLoop(bmap: unknown, k: unknown, nworkers: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const task = [(id0 + ((k + 1n) * idStep)), reverse(xaSbGetVal(k, bmap)), a1, a2, a3, a4, a5];
    return xaAirRrBuildChunksLoop(bmap, al_wrap((k + 1n)), nworkers, id0, idStep, a1, a2, a3, a4, a5, cons(task, acc));
  }
}

/** Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks. */
export function xaAirSplitChunksRr(items: unknown, nworkers: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown): unknown {
  const bmap = xaAirRrDealLoop(items, 0n, nworkers, new Map());
  return xaAirRrBuildChunksLoop(bmap, 0n, nworkers, id0, idStep, a1, a2, a3, a4, a5, null);
}

/** Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off). */
export function xaAirStripCmodWorker(cmodp: unknown, prof: unknown): unknown {
  if ((prof === null)) {
    const m1 = xaCmodUpd(cmodp, _funs, null, _tops, null);
    if ((xaCmodTyptbl(m1) === null)) {
      return m1;
    } else {
      return xaCmodSetTyptbl(m1, null);
    }
  } else {
    return cmodp;
  }
}

/** Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially. */
export function xaAirParCompileFns(funcs: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst0: unknown): unknown {
  const nAirFns = xaListLen(funcs);
  if (((nAirFns >= 48n) && (xaCmodSandboxP(cmod) === null))) {
    const cmodp = xaCmodPreregQuoteDm(dataMap, xaAirPreinternDataLoop(modData, cmod));
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = 8n;
    const id0 = xaCmodXcmid(cmodp);
    const tgt0 = xaAirRaTargetX64();
    const facts = cons(xaBeX64ComputeNogcFns(funcs), xaBeX64MkNhrCtx(funcs, tgt0));
    const tasks = xaAirSplitChunksRr(funcs, nworkers, id0, 10000000n, cmodw, fnLblMap, dataMap, fastRaP, facts);
    const resVec = pmapVec(xaAirParCompileChunk, tasks);
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    return xaParMergeChunksOpts(
      resVec,
      0n,
      cmodp,
      4194304n,
      pos0a,
      nth(1n, sst0),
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
    return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0);
  }
}

/**
 * Compile one native runtime routine on the live path, keeping the module data it emits. It compiles against an empty
 * data list, then stacks its items on `mod`'s, so FP pool reuse stays routine-local and matches its runtime template.
 */
export function xaAirParRtCompileOne(form: unknown, targetS: unknown, sigs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, target: unknown): unknown {
  const afn = xaAirRtLowerRoutineSigs(form, targetS, sigs);
  const oldData = xaCmodXcmdata(mod);
  const res = xaBeX64CompileFnWithTgt(
    afn,
    fnLblMap,
    dataMap,
    xaCmodUpd(mod, _data, null),
    null,
    al_bool((!(xaCmodSandboxP(mod) === null))),
    target
  );
  if (al_truthy(xaAirErrP(res))) {
    throw new Error(tail(res));
  } else {
    const payload = tail(res);
    const fnMod = nth(1n, payload);
    const newMod = xaCmodUpd(fnMod, _data, xaAppendFast(xaCmodXcmdata(fnMod), oldData));
    const ir = head(payload);
    const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(ir, newMod) : xaPeepholeO2(ir));
    return [opt, xaParResetCode(newMod), afn];
  }
}

/**
 * Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
 * has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
 * boundary, so a single template layout reproduces the live bytes at any chunk position.
 */
export function xaAirParRtLowerCompileLoop(rforms: unknown, targetS: unknown, sigs: unknown, bcloTbl: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, bacc: unknown, tmpl: unknown): unknown {
  if ((rforms === null)) {
    return [mod, sst, sdefs, reverse(bacc)];
  } else {
    const form = head(rforms);
    const start = xaAirM4bTmplFind(tmpl, xaAirRtRoutineName(form), mod);
    if ((start === null)) {
      const res = xaAirParRtCompileOne(form, targetS, sigs, fnLblMap, dataMap, mod, target);
      const opt = head(res);
      const sst1 = (al_truthy(xaAirM4bTmplAlignP(opt)) ? xaAirM4bTmplAlign(sst) : sst);
      const nsst = xaStreamAddFnIr(opt, 0n, sst1);
      const nsdefs = xaParCollectStrDefs(opt, nth(1n, nsst), sdefs);
      const nbacc = ((bcloTbl === null) ? bacc : cons(xaAirRtFnBcloList(nth(2n, res), bcloTbl), bacc));
      return xaAirParRtLowerCompileLoop(tail(rforms), targetS, sigs, bcloTbl, fnLblMap, dataMap, nth(1n, res), nsst, nsdefs, target, nbacc, tmpl);
    } else {
      const res = xaAirM4bTmplLink(tmpl, start, mod, sst, sdefs);
      return xaAirParRtLowerCompileLoop(tail(rforms), targetS, sigs, bcloTbl, fnLblMap, dataMap, head(res), nth(1n, res), nth(2n, res), target, ((bcloTbl === null) ? bacc : cons(nth(3n, res), bacc)), tmpl);
    }
  }
}

/**
 * Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
 * record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
 */
export function xaAirParRtLowerCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkRforms = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const sigs = nth(5n, task);
  const opts = nth(6n, task);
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
  const res = xaAirParRtLowerCompileLoop(chunkRforms, nth(0n, opts), sigs, nth(1n, opts), fnLblMap, dataMap, m0, xaStreamNew(0n, null), null, target, null, nth(2n, opts));
  const mf = nth(0n, res);
  const csst = nth(1n, res);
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
    nth(2n, res),
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf),
    nth(3n, res)
  ];
}

/** Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order. */
export function xaAirRrUnchunkLoop(cvecs: unknown, j: unknown, n: unknown, nworkers: unknown, acc: unknown): unknown {
  if ((j >= n)) {
    return reverse(acc);
  } else {
    return xaAirRrUnchunkLoop(cvecs, al_wrap((j + 1n)), n, nworkers, cons(al_at(al_at(cvecs, al_mod(j, nworkers)), al_div(j, nworkers)), acc));
  }
}

/** Collects element 11 of every worker result as a vector per chunk (index = round-robin position). */
export function xaAirRrChunkVecsLoop(resVec: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRrChunkVecsLoop(resVec, al_wrap((idx + 1n)), cons(xaAirListToVec(nth(11n, al_at(resVec, idx))), acc));
  }
}

/** Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`. */
export function xaCompTmplSkipToSp(s: unknown, i: unknown, end: unknown): unknown {
  if (((i >= end) || (al_at(s, i) === 32n))) {
    return i;
  } else {
    return xaCompTmplSkipToSp(s, al_wrap((i + 1n)), end);
  }
}

/** Split line 0 of the template table into a label dictionary vector using inline byte scanning. */
export function xaCompTmplWords(s: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const j = xaCompTmplSkipToSp(s, i, end);
    return xaCompTmplWords(s, al_wrap((j + 1n)), end, cons(al_sub(s, i, j), acc));
  }
}

/** Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks. */
export function xaCompTmplRunTail(lut: unknown, s: unknown, i: unknown, j: unknown, acc: unknown): unknown {
  const nc = al_wrap((j - i));
  if ((nc === 0n)) {
    return cons(0n, acc);
  } else {
    const nb = (al_wrap((nc * 3n)) >> 2n);
    const w = xaAirM4bTmplWpart(lut, s, i, j, 0n, 0n);
    if (((nb === (al_wrap((al_wrap((nc - 1n)) * 3n)) >> 2n)) ||
      (w >= al_wrap((1n << (al_wrap((nb * 8n)) & 63n)))))) {
      return xaAirM4bTmplCorrupt();
    } else {
      return cons(nb, cons((al_wrap((nb << 56n)) | w), acc));
    }
  }
}

/** Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space. */
export function xaCompTmplRunDirect(lut: unknown, s: unknown, i: unknown, end: unknown, pos: unknown, acc: unknown): unknown {
  if ((al_wrap((i + 8n)) <= end)) {
    const v0 = al_at(lut, al_at(s, i));
    const v1 = al_at(lut, al_at(s, al_wrap((i + 1n))));
    const v2 = al_at(lut, al_at(s, al_wrap((i + 2n))));
    const v3 = al_at(lut, al_at(s, al_wrap((i + 3n))));
    const v4 = al_at(lut, al_at(s, al_wrap((i + 4n))));
    const v5 = al_at(lut, al_at(s, al_wrap((i + 5n))));
    const v6 = al_at(lut, al_at(s, al_wrap((i + 6n))));
    const v7 = al_at(lut, al_at(s, al_wrap((i + 7n))));
    if (((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63n)) {
      const w = (432345564227567616n | (v0 | (al_wrap((v1 << 6n)) | (al_wrap((v2 << 12n)) | (al_wrap((v3 << 18n)) | (al_wrap((v4 << 24n)) | (al_wrap((v5 << 30n)) | (al_wrap((v6 << 36n)) | al_wrap((v7 << 42n))))))))));
      return xaCompTmplRunDirect(lut, s, al_wrap((i + 8n)), end, al_wrap((pos + 6n)), cons(w, acc));
    } else {
      const j = xaCompTmplSkipToSp(s, i, al_wrap((i + 8n)));
      const rt = xaCompTmplRunTail(lut, s, i, j, acc);
      return [al_wrap((j + 1n)), al_wrap((pos + head(rt))), tail(rt)];
    }
  } else {
    const j = xaCompTmplSkipToSp(s, i, end);
    const rt = xaCompTmplRunTail(lut, s, i, j, acc);
    return [al_wrap((j + 1n)), al_wrap((pos + head(rt))), tail(rt)];
  }
}

/** Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries. */
export function xaCompTmplPieces(lut: unknown, s: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const r = xaCompTmplRunDirect(lut, s, i, end, 0n, null);
    return xaCompTmplPieces(lut, s, nth(0n, r), end, cons(cons(nth(1n, r), reverse(nth(2n, r))), acc));
  }
}

/** Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index. */
export function xaCompTmplShard(lut: unknown, text: unknown, shard: unknown, o1: unknown, o2: unknown): unknown {
  const n = al_len(text);
  if ((n === 0n)) {
    return [[text, [], [], -1n], o1, o2];
  } else {
    const e1 = stringFind(text, "\n", 0n);
    const e2 = ((e1 < 0n) ? -1n : stringFind(text, "\n", al_wrap((e1 + 1n))));
    if (((e2 < 0n) || (!(al_at(text, al_wrap((n - 1n))) === 10n)))) {
      return xaAirM4bTmplCorrupt();
    } else {
      const lk = xaAirM4bTmplLinkAt(text, al_wrap((e2 + 1n)), n);
      const r0 = ((lk < 0n) ? al_wrap((e2 + 1n)) : al_wrap((stringFind(text, "\n", lk) + 1n)));
      const dict_2 = xaCompTmplWords(text, 0n, e1, null);
      const recs = xaAirM4bTmplRecords(lut, text, r0, n, dict_2, shard, o1, o2);
      return [
        [text, dict_2, xaCompTmplPieces(lut, text, al_wrap((e1 + 1n)), e2, null), lk],
        head(recs),
        tail(recs)
      ];
    }
  }
}

/** Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them. */
export function xaCompTmplIndexLoop(lut: unknown, texts: unknown, shard: unknown, subs: unknown, o1: unknown, o2: unknown): unknown {
  if ((texts === null)) {
    return [xaAirListToVec(reverse(subs)), null, null, o1, lut, o2];
  } else if ((shard >= xaAirM4bTmplMaxShards())) {
    return xaAirM4bTmplCorrupt();
  } else {
    const r = xaCompTmplShard(lut, head(texts), shard, o1, o2);
    return xaCompTmplIndexLoop(lut, tail(texts), al_wrap((shard + 1n)), cons(head(r), subs), nth(1n, r), nth(2n, r));
  }
}

/** Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector. */
export function xaCompTmplIndex(texts: unknown): unknown {
  return xaCompTmplIndexLoop(xaAirM4bTmplLut(255n, null), texts, 0n, null, new Map(), new Map());
}

/** Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`). */
export function xaCompTmplDefs(lut: unknown, s: unknown, i: unknown, end: unknown, dict_2: unknown, labels: unknown, pos: unknown, sdefs: unknown): unknown {
  if (((i >= end) || (!(al_at(s, i) === 33n)))) {
    return cons(i, sdefs);
  } else if ((al_wrap((i + 3n)) > end)) {
    return xaAirM4bTmplCorrupt();
  } else {
    const j = xaCompTmplSkipToSp(s, al_wrap((i + 3n)), end);
    const g = al_at(dict_2, xaAirM4bTmplIdx(lut, s, al_wrap((i + 1n))));
    const label = (
      (labels === null)
        ? g
        : (() => {
          const h = xaSbGetVal(g, labels);
          if ((h === null)) {
            return g;
          } else {
            return h;
          }
        })()
    );
    const addr = al_wrap((pos + xaAirM4bTmplNum(s, al_wrap((i + 3n)), j)));
    return xaCompTmplDefs(lut, s, al_wrap((j + 1n)), end, dict_2, labels, pos, cons(cons(label, addr), sdefs));
  }
}

/** Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls. */
export function xaCompTmplCode(lut: unknown, s: unknown, i: unknown, end: unknown, sdict: unknown, pieces: unknown, pos: unknown, labels: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return cons(pos, acc);
  } else {
    const c = al_at(s, i);
    if ((c === 64n)) {
      const j = al_wrap((i + 3n));
      if (((j <= end) && ((j === end) || (al_at(s, j) === 32n)))) {
        const g = al_at(sdict, xaAirM4bTmplIdx(lut, s, al_wrap((i + 1n))));
        const label = (
          (labels === null)
            ? g
            : (() => {
              const h = xaSbGetVal(g, labels);
              if ((h === null)) {
                return g;
              } else {
                return h;
              }
            })()
        );
        const next = al_wrap((pos + 4n));
        return xaCompTmplCode(lut, s, al_wrap((j + 1n)), end, sdict, pieces, next, labels, cons(cons(label, next), acc));
      } else {
        return xaAirM4bTmplCorrupt();
      }
    } else if ((c === 35n)) {
      const j = al_wrap((i + 3n));
      if (((j <= end) && ((j === end) || (al_at(s, j) === 32n)))) {
        const piece = al_at(pieces, xaAirM4bTmplIdx(lut, s, al_wrap((i + 1n))));
        return xaCompTmplCode(lut, s, al_wrap((j + 1n)), end, sdict, pieces, al_wrap((pos + head(piece))), labels, xaRevPrepend(tail(piece), acc));
      } else {
        return xaAirM4bTmplCorrupt();
      }
    } else {
      const r = xaCompTmplRunDirect(lut, s, i, end, pos, acc);
      return xaCompTmplCode(lut, s, nth(0n, r), end, sdict, pieces, nth(1n, r), labels, nth(2n, r));
    }
  }
}

/** Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates. */
export function xaCompTmplLinkFast(index: unknown, start: unknown, curId: unknown, mod: unknown, pos: unknown, acc: unknown, sdefs: unknown): unknown {
  const sub = al_at(al_at(index, 0n), (start & 15n));
  const s = al_at(sub, 0n);
  const dict_2 = al_at(sub, 1n);
  const pieces = al_at(sub, 2n);
  const lut = al_at(index, 4n);
  const off = (start >> 4n);
  const end = stringFind(s, "\n", off);
  const h = al_wrap((off + 3n));
  const hend = xaCompTmplSkipToSp(s, h, end);
  const kind = al_at(s, h);
  const i0 = xaAirM4bTmplSkipDeps(s, al_wrap((hend + 1n)), end);
  const c0 = ((i0 < end) ? al_at(s, i0) : 0n);
  const hasEv = (al_bool((c0 === 36n)) || (al_bool((c0 === 39n)) || al_bool((c0 === 38n))));
  const ev = (
    al_truthy(hasEv)
      ? xaAirM4bTmplEvents(lut, s, i0, end, dict_2, 1n, xaAirM4bCmodSetId(mod, curId), null)
      : null
  );
  const i1 = (al_truthy(hasEv) ? head(ev) : i0);
  const m0 = (al_truthy(hasEv) ? nth(1n, ev) : mod);
  const id1 = (al_truthy(hasEv) ? xaCmodXcmid(m0) : curId);
  const labels = (al_truthy(hasEv) ? nth(2n, ev) : null);
  const nextId = (al_truthy(hasEv) ? nth(3n, ev) : 1n);
  const hasBc = (al_bool((i1 < end)) && al_bool((al_at(s, i1) === 37n)));
  const bc = (al_truthy(hasBc) ? xaAirM4bTmplBclos(lut, s, i1, end, dict_2, null) : null);
  const i2 = (al_truthy(hasBc) ? head(bc) : i1);
  const bclos = (al_truthy(hasBc) ? tail(bc) : null);
  const pad = ((kind === 65n) ? xaAlign16Pad(pos) : ((kind === 85n) ? 0n : xaAirM4bTmplCorrupt()));
  const pos1 = al_wrap((pos + pad));
  const acc1 = ((pad === 0n) ? acc : xaPushNopsRaw(pad, acc));
  const df = xaCompTmplDefs(lut, s, i2, end, dict_2, labels, pos1, sdefs);
  const i3 = head(df);
  const hasDt = (al_bool((i3 < end)) && al_bool((al_at(s, i3) === 46n)));
  const dt = (al_truthy(hasDt) ? xaAirM4bTmplData(lut, s, i3, end, dict_2, labels, m0) : null);
  const i4 = (al_truthy(hasDt) ? head(dt) : i3);
  const m1 = (al_truthy(hasDt) ? tail(dt) : m0);
  const code = xaCompTmplCode(lut, s, i4, end, dict_2, pieces, pos1, labels, acc1);
  const gap = al_wrap((xaAirM4bTmplNum(s, al_wrap((h + 1n)), hend) - nextId));
  if ((gap < 0n)) {
    return xaAirM4bTmplCorrupt();
  } else {
    return [al_wrap((id1 + gap)), m1, head(code), tail(code), tail(df), bclos];
  }
}

/** Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`. */
export function xaCompRtRegEntryKeyNames(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaCompRtRegEntryKeyNames(tail(names), xaSbPut(al_str(head(names)), true, acc));
  }
}

/** Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples. */
export function xaCompRtRegAliasKeys(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return acc;
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(al_str(head(it)), "entry"))) {
      return xaCompRtRegAliasKeys(tail(attrs), xaCompRtRegEntryKeyNames(tail(it), acc));
    } else {
      return xaCompRtRegAliasKeys(tail(attrs), acc);
    }
  }
}

/** Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities. */
export function xaCompRtFullFastLoop(forms: unknown, dataRev: unknown, rformsRev: unknown, keyM: unknown): unknown {
  if ((forms === null)) {
    return [reverse(dataRev), reverse(rformsRev), xaAirRtAddTrampLbls(keyM)];
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "data"))) {
      const dr = xaAirParseData(f);
      if (al_truthy(xaAirErrP(dr))) {
        throw new Error(tail(dr));
      } else {
        return xaCompRtFullFastLoop(tail(forms), cons(tail(dr), dataRev), rformsRev, keyM);
      }
    } else if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const hdr = xaAirRtParseRoutineHdr(f);
      const nm = nth(0n, hdr);
      const km1 = xaCompRtRegAliasKeys(nth(3n, hdr), xaSbPut(nm, true, keyM));
      return xaCompRtFullFastLoop(tail(forms), dataRev, cons(f, rformsRev), km1);
    } else {
      throw new Error("xa-air-rt: unknown module form");
    }
  }
}

/** Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy). */
export function xaCompRtFullFast(): unknown {
  const r = xaCompRtFullFastLoop(xaAirRtFullMergedForms(), null, null, new Map());
  return [nth(0n, r), nth(1n, r), null, nth(2n, r)];
}

/**
 * Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
 * returns nil if any routine lacks a template.
 */
export function xaCompRtTmplStarts(rforms: unknown, tmpl: unknown, mod: unknown, acc: unknown): unknown {
  if ((rforms === null)) {
    return reverse(acc);
  } else {
    const f = head(rforms);
    const st = xaAirM4bTmplFind(tmpl, (stringp(f) ? f : xaAirRtRoutineName(f)), mod);
    if ((st === null)) {
      return null;
    } else {
      return xaCompRtTmplStarts(tail(rforms), tmpl, mod, cons(st, acc));
    }
  }
}

/** Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work. */
export function xaCompRtTmplChunkLoop(starts: unknown, curId: unknown, mod: unknown, pos: unknown, acc: unknown, sdefs: unknown, collectBcP: unknown, bacc: unknown, tmpl: unknown): unknown {
  if ((starts === null)) {
    return [
      xaAirM4bCmodSetId(mod, curId),
      [pos, null, acc],
      sdefs,
      (al_truthy(collectBcP) ? reverse(bacc) : null)
    ];
  } else {
    const res = xaCompTmplLinkFast(tmpl, head(starts), curId, mod, pos, acc, sdefs);
    return xaCompRtTmplChunkLoop(tail(starts), nth(0n, res), nth(1n, res), nth(2n, res), nth(3n, res), nth(4n, res), collectBcP, (al_truthy(collectBcP) ? cons(nth(5n, res), bacc) : bacc), tmpl);
  }
}

/** Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record. */
export function xaCompRtParTmplChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkStarts = nth(1n, task);
  const mod1b = nth(2n, task);
  const tmpl = nth(3n, task);
  const collectBcP = nth(4n, task);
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
  const res = xaCompRtTmplChunkLoop(chunkStarts, baseId, m0, 0n, null, null, collectBcP, null, tmpl);
  const mf = nth(0n, res);
  const csst = nth(1n, res);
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
    nth(2n, res),
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf),
    nth(3n, res)
  ];
}

/** Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets. */
export function xaCompRtBuildTmplTasks(bmap: unknown, k: unknown, nworkers: unknown, id0: unknown, idStep: unknown, cmodw: unknown, tmpl: unknown, collectBcP: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const task = [(id0 + ((k + 1n) * idStep)), reverse(xaSbGetVal(k, bmap)), cmodw, tmpl, collectBcP];
    return xaCompRtBuildTmplTasks(bmap, al_wrap((k + 1n)), nworkers, id0, idStep, cmodw, tmpl, collectBcP, cons(task, acc));
  }
}

/**
 * Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
 * preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
 * `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
 * Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
 */
export function xaAirParLowerCompileRt(rforms: unknown, targetS: unknown, sigs: unknown, bcloTbl: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, sst0: unknown, tmpl: unknown): unknown {
  const n = xaListLen(rforms);
  if (((n >= 48n) && (xaCmodSandboxP(cmod) === null))) {
    const cmodp = xaAirPreinternDataLoop(modData, cmod);
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = 8n;
    const id0 = xaCmodXcmid(cmodp);
    const starts = xaCompRtTmplStarts(rforms, tmpl, cmodp, null);
    const resVec = (
      (!(starts === null))
        ? (() => {
          const bmap = xaAirRrDealLoop(starts, 0n, nworkers, new Map());
          const tasks = xaCompRtBuildTmplTasks(bmap, 0n, nworkers, id0, 10000000n, cmodw, tmpl, al_bool((!(bcloTbl === null))), null);
          return pmapVec(xaCompRtParTmplChunk, tasks);
        })()
        : (() => {
          const fullForms = xaAirRtFullMergedForms();
          const sigs1 = ((sigs === null) ? xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) : sigs);
          const flm1 = ((sigs === null) ? xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, new Map())) : fnLblMap);
          const dm1 = ((dataMap === null) ? xaBeX64BuildDataMapLoop(modData, new Map()) : dataMap);
          const tasks = xaAirSplitChunksRr(xaAirRtNamedForms(rforms), nworkers, id0, 10000000n, cmodw, flm1, dm1, sigs1, [targetS, bcloTbl, tmpl]);
          return pmapVec(xaAirParRtLowerCompileChunk, tasks);
        })()
    );
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    const mpr = xaParMergeChunksOpts(
      resVec,
      0n,
      cmodp,
      4194304n,
      pos0a,
      nth(1n, sst0),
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
    return [
      head(mpr),
      tail(mpr),
      (
        (bcloTbl === null)
          ? null
          : xaAirRrUnchunkLoop(xaAirRrChunkVecsLoop(resVec, 0n, null), 0n, n, nworkers, null)
      )
    ];
  } else {
    const fullForms = ((sigs === null) ? xaAirRtFullMergedForms() : null);
    const sigs1 = ((sigs === null) ? xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) : sigs);
    const flm1 = ((sigs === null) ? xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, new Map())) : fnLblMap);
    const dm1 = ((dataMap === null) ? xaBeX64BuildDataMapLoop(modData, new Map()) : dataMap);
    const fns = xaAirRtLowerRoutines(xaAirRtNamedForms(rforms), targetS, sigs1);
    const cpr = xaAirCompileFnsLoop(fns, flm1, dm1, cmod, null, sst0);
    return [head(cpr), tail(cpr), ((bcloTbl === null) ? null : xaAirRtFnsBcloLists(fns, bcloTbl, null))];
  }
}

/** Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions. */
export function xaAirParVhlList(fns: unknown, dataKinds: unknown, vctx: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const afn1 = xaAirOptHFnDk(head(fns), dataKinds);
    const _vr1 = (
      (vctx === null)
        ? null
        : (() => {
          const vr = xaAirVVerifyFnOpts(afn1, nth(0n, vctx), nth(1n, vctx), nth(2n, vctx), null);
          if ((head(vr) === null)) {
            throw new Error(xaAirDrvJoinErrs(nth(1n, vr), ""));
          } else {
            return null;
          }
        })()
    );
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    return xaAirParVhlList(tail(fns), dataKinds, vctx, cons(afn3, acc));
  }
}

/** Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution. */
export function xaAirSplitChunksLoop(items: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ck = (q + ((k < r) ? 1n : 0n));
    const pr = xaTakeDrop(items, ck, null);
    const task = [(id0 + ((k + 1n) * idStep)), head(pr), a1, a2, a3, a4, a5];
    return xaAirSplitChunksLoop(tail(pr), (k + 1n), nworkers, q, r, id0, idStep, a1, a2, a3, a4, a5, cons(task, acc));
  }
}

/** Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data. */
export function xaAirParLowerChunk(task: unknown): unknown {
  const baseDid = nth(0n, task);
  const chunkDefs = nth(1n, task);
  const fnSigs = nth(2n, task);
  const topFn = nth(3n, task);
  const pureCloP = nth(4n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureCloP, null, null, topFn);
  return xaAirLLowerDefsLoop(chunkDefs, st0a, null);
}

/** Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error. */
export function xaAirMergeLowerChunks(resVec: unknown, idx: unknown, faccRev: unknown, daccRev: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    return cons(reverse(faccRev), reverse(daccRev));
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      throw new Error(tail(cr));
    } else {
      const payload = tail(cr);
      return xaAirMergeLowerChunks(resVec, al_wrap((idx + 1n)), xaRevPrepend(head(payload), faccRev), xaRevPrepend(tail(payload), daccRev));
    }
  }
}

/** Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`. */
export function xaAirTopFnP(fname: unknown, topFn: unknown, funs: unknown): unknown {
  return (
    al_equal(fname, topFn)
      ? true
      : (
        (xaSbGet(fname, funs) === null)
          ? (() => {
            const pfx = ("__air_lam_" + (topFn + "_"));
            const pl = al_len(pfx);
            return (al_bool((al_len(fname) >= pl)) && al_equal(al_sub(fname, 0n, pl), pfx));
          })()
          : null
      )
  );
}

/** Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`. */
export function xaAirSplitTopFn(funcs: unknown, topFn: unknown, funs: unknown, nonAcc: unknown, topAcc: unknown): unknown {
  if ((funcs === null)) {
    return cons(reverse(nonAcc), reverse(topAcc));
  } else {
    const afn = head(funcs);
    if ((al_truthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs)) ||
      al_equal(xaAirFnBtOwner(afn, funs), topFn))) {
      return xaAirSplitTopFn(tail(funcs), topFn, funs, nonAcc, cons(afn, topAcc));
    } else {
      return xaAirSplitTopFn(tail(funcs), topFn, funs, cons(afn, nonAcc), topAcc);
    }
  }
}

/** Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation. */
export function xaAirSplitTopDefs(defs: unknown, topFn: unknown, nonAcc: unknown, topAcc: unknown): unknown {
  if ((defs === null)) {
    return cons(reverse(nonAcc), reverse(topAcc));
  } else {
    const d = head(defs);
    if (al_equal(nth(0n, d), topFn)) {
      return xaAirSplitTopDefs(tail(defs), topFn, nonAcc, cons(d, topAcc));
    } else {
      return xaAirSplitTopDefs(tail(defs), topFn, cons(d, nonAcc), topAcc);
    }
  }
}

/** Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`. */
export function xaAirCompileTopIrs(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, reverse(acc));
  } else {
    const res = xaBeX64CompileFnOpts(
      head(funcs),
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(cmod) === null)))
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      return xaAirCompileTopIrs(tail(funcs), fnLblMap, dataMap, xaCmodUpd(newCmod, _code, null), fastRaP, cons(xaPeepholeForMod(irList, newCmod), acc));
    }
  }
}

/** Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`. */
export function xaAirStreamIrs(irs: unknown, sst: unknown): unknown {
  if ((irs === null)) {
    return sst;
  } else {
    return xaAirStreamIrs(tail(irs), xaStreamAddFnIr(head(irs), 4194304n, sst));
  }
}

/** Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`. */
export function xaAirMergeChunkCmod(cres: unknown, mod: unknown): unknown {
  const csyms = nth(6n, cres);
  const cstrs = nth(7n, cres);
  const cbigs = nth(8n, cres);
  return xaCmodUpd(
    mod,
    _code,
    null,
    _cold,
    xaAppendFast(nth(5n, cres), xaCmodXcmcold(mod)),
    _id,
    (xaCmodXcmid(mod) + 10000000n),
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
    xaAppendFast(nth(9n, cres), xaCmodXcmquos(mod)),
    _data,
    xaAppendFast(nth(10n, cres), xaCmodXcmdata(mod))
  );
}

/** Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`. */
export function xaAirAppendChunkCode(cres: unknown, vbase: unknown, sst: unknown): unknown {
  const pos0 = head(sst);
  const pad0 = xaAlign16Pad(pos0);
  const pos0a = al_wrap((pos0 + pad0));
  const acc0a = xaPushNops(pad0, nth(2n, sst));
  const cpos = nth(0n, cres);
  const plen = nth(1n, cres);
  const pvec = nth(2n, cres);
  const rels = nth(3n, cres);
  const sdefs = nth(4n, cres);
  const cvbase = al_wrap((vbase + pos0a));
  const gtbl1 = xaParShiftDefs(sdefs, cvbase, nth(1n, sst));
  const acc1 = ((plen === 0n) ? acc0a : cons([pvec, plen, rels, cvbase], acc0a));
  return [al_wrap((pos0a + cpos)), gtbl1, acc1];
}

/** Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
}

/** Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaBeA64BuildElfFromAir(forms, capsStr, shk, pure, o2);
}

/** Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfPacked(forms: unknown): unknown {
  return xaBeA64CompileElfPacked(forms);
}

/** Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfO2(forms: unknown): unknown {
  return xaCompileAirA64ToElfFull(forms, "all", true, true, true);
}

/** Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex (string or chunk list). */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElf(forms: unknown): unknown {
  const packed = xaCompileAirA64ToElfPacked(forms);
  return xaChunksToHexSafe(tail(packed));
}

/** Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages. */
export function xaAirM4bDataTstr(lbl: unknown, sval: unknown, acc: unknown): unknown {
  const slen = al_len(sval);
  const rawlen = (17n + slen);
  const pad8 = xaAlign8Pad(rawlen);
  const aligned = (rawlen + pad8);
  const hdr = ((aligned * 256n) + 16n);
  const zpad = (1n + pad8);
  return xaAsm(acc, align8(), label(lbl), quadData(hdr), quadData(slen), ascii(sval), zeroBytes(zpad));
}

/** Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`. */
export function xaAirM4bDataBclos(refs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const clbl = head(refs);
    const hit = xaSbGet(clbl, tbl);
    if ((hit === null)) {
      return xaAirM4bDataBclos(tail(refs), tbl, acc);
    } else {
      const spec = tail(hit);
      const flbl = nth(0n, spec);
      const arity = nth(1n, spec);
      return xaAirM4bDataBclos(tail(refs), tbl, xaRtDataBclo(clbl, flbl, arity, acc));
    }
  }
}

/** Emit a labeled zero-initialized byte block of size `n` in M4b `.data`. */
export function xaAirM4bDataZ(lbl: unknown, n: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), zeroBytes(n));
}

/** Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b. */
export function xaAirM4bRtDataScalars(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataQ("rt_cli_argc", 0n, __th_1);
  const __th_3 = xaRtDataQ("rt_cli_argv", 0n, __th_2);
  const __th_4 = xaRtDataQ("rt_cli_envp", 0n, __th_3);
  const __th_5 = xaRtDataQ("rt_main_stk_limit", 0n, __th_4);
  const __th_6 = xaRtDataQ("rt_const_frozen", 0n, __th_5);
  const __th_7 = xaRtDataQ("rt_perm_lock", 0n, __th_6);
  const __th_8 = xaRtDataQ("rt_perm_ptr", 0n, __th_7);
  const __th_9 = xaRtDataQ("rt_perm_end", 0n, __th_8);
  const __th_10 = xaRtDataQ("rt_sym_lock", 0n, __th_9);
  const __th_11 = xaRtDataQ("rt_hash_seed", 0n, __th_10);
  const __th_12 = xaRtDataQ("rt_semi_size", 33554432n, __th_11);
  const __th_13 = xaRtDataQ("rt_multicore_active", 0n, __th_12);
  const __th_14 = xaRtDataQ("rt_weak_swept", 0n, __th_13);
  const __th_15 = xaRtDataQ("rt_node_id", 0n, __th_14);
  const __th_16 = xaRtDataQ("rt_next_local_id", 2n, __th_15);
  const __th_17 = xaRtDataQ("rt_actor_lock", 0n, __th_16);
  const __th_18 = xaRtDataQ("rt_mon_fl_lock", 0n, __th_17);
  const __th_19 = xaRtDataQ("rt_mon_freelist", 0n, __th_18);
  const __th_20 = xaRtDataQ("rt_msg_slab_lock", 0n, __th_19);
  const __th_21 = xaRtDataQ("rt_msg_slab_head", 0n, __th_20);
  const __th_22 = xaRtDataQ("rt_msg_slab_cnt", 0n, __th_21);
  const __th_23 = xaRtDataQ("rt_xf_blk_lock", 0n, __th_22);
  const __th_24 = xaAirM4bDataZ("rt_xf_blk_head", 40n, __th_23);
  const __th_25 = xaAirM4bDataZ("rt_xf_blk_cnt", 40n, __th_24);
  const __th_26 = xaRtDataQ("rt_dead_thr_lock", 0n, __th_25);
  const __th_27 = xaRtDataQ("rt_dead_thr_head", 0n, __th_26);
  const __th_28 = xaRtDataQ("rt_pool_lock", 0n, __th_27);
  const __th_29 = xaRtDataQ("rt_pool_inited", 0n, __th_28);
  const __th_30 = xaRtDataQ("rt_pool_nworkers", 0n, __th_29);
  const __th_31 = xaRtDataQ("rt_pool_wake_seq", 0n, __th_30);
  const __th_32 = xaRtDataQ("rt_pool_l0_lock", 0n, __th_31);
  const __th_33 = xaRtDataQ("rt_pool_l0_job", 0n, __th_32);
  const __th_34 = xaRtDataQ("rt_pool_l0_gen", 0n, __th_33);
  const __th_35 = xaRtDataQ("rt_pool_l0_done", 0n, __th_34);
  const __th_36 = xaRtDataQ("rt_pool_l0_scratch", 0n, __th_35);
  const __th_37 = xaRtDataQ("rt_pool_l1_lock", 0n, __th_36);
  const __th_38 = xaRtDataQ("rt_pool_l1_job", 0n, __th_37);
  const __th_39 = xaRtDataQ("rt_pool_l1_done", 0n, __th_38);
  const __th_40 = xaRtDataQ("rt_pool_l1_helpers", 0n, __th_39);
  const __th_41 = xaRtDataQ("rt_pool_fut_lock", 0n, __th_40);
  const __th_42 = xaRtDataQ("rt_pool_fut_ring", 0n, __th_41);
  const __th_43 = xaRtDataQ("rt_pool_fut_head", 0n, __th_42);
  const __th_44 = xaRtDataQ("rt_pool_fut_tail", 0n, __th_43);
  const __th_45 = xaRtDataQ("rt_peer_lock", 0n, __th_44);
  const __th_46 = xaRtDataQ("rt_listen_fd", -1n, __th_45);
  const __th_47 = xaRtDataQ("rt_listen_port", 0n, __th_46);
  const __th_48 = xaRtDataQ("rt_tcp_conn_cnt", 0n, __th_47);
  const __th_49 = xaRtDataQ("rt_remote_pend", 0n, __th_48);
  const __th_50 = xaRtDataQ("rt_cpend_next", 0n, __th_49);
  const __th_51 = xaRtDataQ("rt_hs_next", 0n, __th_50);
  const __th_52 = xaRtDataQ("rt_ux_fd_lock", 0n, __th_51);
  const __th_53 = xaRtDataQ("rt_ux_fd_generation", 0n, __th_52);
  const __th_54 = xaRtDataQ("rt_shm_generation", 0n, __th_53);
  const __th_55 = xaRtDataQ("rt_proc_lock", 0n, __th_54);
  const __th_56 = xaRtDataQ("rt_proc_generation", 0n, __th_55);
  const __th_57 = xaRtDataQ("rt_rl_stdin_poison", 0n, __th_56);
  const __th_58 = xaRtDataQ("rt_opt_sbworker", 0n, __th_57);
  const __th_59 = xaRtDataQ("m4b_opt_call_cstr", 0n, __th_58);
  const __th_60 = xaRtDataQ("m4b_opt_out_cstr", 0n, __th_59);
  const __th_61 = xaRtDataQ("m4b_opt_outelf_cstr", 0n, __th_60);
  const __th_62 = xaRtDataQ("m4b_opt_outelfhex_cstr", 0n, __th_61);
  const __th_63 = xaRtDataQ("m4b_opt_jit_cstr", 0n, __th_62);
  const __th_64 = xaRtDataQ("m4b_opt_bench", 0n, __th_63);
  const __th_65 = xaRtDataQ("m4b_opt_gcstats", 0n, __th_64);
  const __th_66 = xaRtDataQ("m4b_opt_raw", 0n, __th_65);
  const __th_67 = xaRtDataQ("m4b_opt_fmtprog", 0n, __th_66);
  const __th_68 = xaRtDataQ("m4b_opt_profile", 0n, __th_67);
  const __th_69 = xaRtDataQ("m4b_opt_profjson", 0n, __th_68);
  const __th_70 = xaRtDataQ("m4b_opt_compd", 0n, __th_69);
  const __th_71 = xaRtDataQ("m4b_opt_rinit", 0n, __th_70);
  const __th_72 = xaRtDataQ("m4b_opt_rstep", 0n, __th_71);
  const __th_73 = xaRtDataQ("m4b_opt_rreply", 0n, __th_72);
  const __th_74 = xaRtDataQ("m4b_opt_tsep", 0n, __th_73);
  const __th_75 = xaRtDataQ("m4b_opt_sfile", 0n, __th_74);
  const __th_76 = xaRtDataQ("rt_has_avx2_fma", 0n, __th_75);
  const __th_77 = xaRtDataQ("rt_has_sha_ni", 0n, __th_76);
  const __th_78 = xaRtDataQ("rt_has_sse42", 0n, __th_77);
  const __th_79 = xaRtDataQ("rt_nur_rsv_base", 0n, __th_78);
  return xaRtDataQ("rt_nur_rsv_end", 0n, __th_79);
}

/** Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align. */
export function xaAirM4bRtDataCstrs(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataPackedCstr("m4b_str_t_raw", "t", __th_1);
  const __th_3 = xaRtDataPackedCstr("m4b_str_ok_raw", "ok", __th_2);
  const __th_4 = xaRtDataPackedCstr("m4b_str_err_raw", "err", __th_3);
  const __th_5 = xaRtDataPackedCstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4);
  const __th_6 = xaRtDataPackedCstr(
    "m4b_msg_init_oom",
    "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
    __th_5
  );
  const __th_7 = xaRtDataPackedCstr("m4b_fl_dashdash", "--", __th_6);
  const __th_8 = xaRtDataPackedCstr("m4b_fl_gcsize", "--gc-size", __th_7);
  const __th_9 = xaRtDataPackedCstr("m4b_fl_gcthresh", "--gc-thresh", __th_8);
  const __th_10 = xaRtDataPackedCstr("m4b_fl_gcs", "-s", __th_9);
  const __th_11 = xaRtDataPackedCstr("m4b_fl_sbworker", "--sandbox-worker", __th_10);
  const __th_12 = xaRtDataPackedCstr("m4b_fl_call", "--call", __th_11);
  const __th_13 = xaRtDataPackedCstr("m4b_fl_arg", "--arg", __th_12);
  const __th_14 = xaRtDataPackedCstr("m4b_fl_intarg", "--int-arg", __th_13);
  const __th_15 = xaRtDataPackedCstr("m4b_fl_args", "--args", __th_14);
  const __th_16 = xaRtDataPackedCstr("m4b_fl_filearg", "--file-arg", __th_15);
  const __th_17 = xaRtDataPackedCstr("m4b_fl_filearg2", "--file-arg2", __th_16);
  const __th_18 = xaRtDataPackedCstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17);
  const __th_19 = xaRtDataPackedCstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18);
  const __th_20 = xaRtDataPackedCstr("m4b_fl_out", "--out", __th_19);
  const __th_21 = xaRtDataPackedCstr("m4b_fl_outelf", "--out-elf", __th_20);
  const __th_22 = xaRtDataPackedCstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21);
  const __th_23 = xaRtDataPackedCstr("m4b_fl_jitaln", "--jit-aln", __th_22);
  const __th_24 = xaRtDataPackedCstr("m4b_fl_bench", "--bench", __th_23);
  const __th_25 = xaRtDataPackedCstr("m4b_fl_gcstats", "--gc-stats", __th_24);
  const __th_26 = xaRtDataPackedCstr("m4b_fl_raw", "--raw", __th_25);
  const __th_27 = xaRtDataPackedCstr("m4b_fl_fmtprog", "--format-program", __th_26);
  const __th_28 = xaRtDataPackedCstr("m4b_fl_profile", "--profile", __th_27);
  const __th_29 = xaRtDataPackedCstr("m4b_fl_profjson", "--profile-json", __th_28);
  const __th_30 = xaRtDataPackedCstr("m4b_fl_compd", "--compile-daemon", __th_29);
  const __th_31 = xaRtDataPackedCstr("m4b_fl_rinit", "--repl-init", __th_30);
  const __th_32 = xaRtDataPackedCstr("m4b_fl_rstep", "--repl-step", __th_31);
  const __th_33 = xaRtDataPackedCstr("m4b_fl_rreply", "--repl-reply", __th_32);
  const __th_34 = xaRtDataPackedCstr("m4b_fl_tsep", "--turn-sep", __th_33);
  const __th_35 = xaRtDataPackedCstr("m4b_fl_sfile", "--script-file", __th_34);
  const __th_36 = xaRtDataPackedCstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35);
  const __th_37 = xaAirM4bDataTstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36);
  const __th_38 = xaAirM4bDataTstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37);
  const __th_39 = xaAirM4bDataTstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38);
  const __th_40 = xaAirM4bDataTstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39);
  const __th_41 = xaAirM4bDataTstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40);
  const __th_42 = xaAirM4bDataTstr("m4b_msg_nl", "\n", __th_41);
  const __th_43 = xaAirM4bDataTstr("m4b_msg_dot", ".", __th_42);
  const __th_44 = xaAirM4bDataTstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43);
  const __th_45 = xaAirM4bDataTstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44);
  const __th_46 = xaAirM4bDataTstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45);
  const __th_47 = xaAirM4bDataTstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46);
  const __th_48 = xaAirM4bDataTstr("m4b_msg_gc_minor", " MINOR=", __th_47);
  const __th_49 = xaAirM4bDataTstr("m4b_msg_gc_major", " MAJOR=", __th_48);
  return xaAirM4bDataTstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49);
}

/** Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table. */
export function xaAirM4bRtJsymStrs(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaAirM4bRtJsymStrs(tail(syms), (idx + 1n), xaRtDataCstr(("rt_js_" + al_str(idx)), head(syms), acc));
  }
}

/** Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`. */
export function xaAirM4bRtJsymEnts(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return xaAsm(acc, quadData(0n), quadData(0n));
  } else {
    const lbl = ("rt_js_" + al_str(idx));
    return xaAsm(acc, quadLabel(lbl), quadLabel(head(syms)), xaAirM4bRtJsymEnts(tail(syms), (idx + 1n)));
  }
}

/**
 * Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
 * AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
 */
export function xaAirM4bRtSymtabOnto(jitSyms: unknown, acc: unknown): unknown {
  if ((jitSyms === null)) {
    return xaAsm(acc, label("rt_jit_symtab"), quadData(0n), quadData(0n));
  } else {
    const acc1 = xaAsm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zeroBytes(1n), align8());
    const __th_1 = acc1;
    const __th_2 = xaAirM4bRtJsymStrs(jitSyms, 0n, __th_1);
    const __th_3 = xaAsmLbl("rt_jit_symtab", __th_2);
    const __th_4 = xaOp1("quad-label", "rt_js_arch", __th_3);
    const __th_5 = xaOp1("quad-data", 1n, __th_4);
    return xaAirM4bRtJsymEnts(jitSyms, 0n, __th_5);
  }
}

/** Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper). */
export function xaAsmLbl(nm: unknown, acc: unknown): unknown {
  return cons([0n, nm], acc);
}

/** Record all string-named label definitions from an IR data list into an assembler label table. */
export function xaAirM4bCollectDataLbls(xs: unknown, tbl: unknown): unknown {
  if ((xs === null)) {
    return tbl;
  } else {
    const f = head(xs);
    if ((pairp(f) && al_equal(head(f), 0n) && stringp(nth(1n, f)))) {
      return xaAirM4bCollectDataLbls(tail(xs), xaLblPut(nth(1n, f), true, tbl));
    } else {
      return xaAirM4bCollectDataLbls(tail(xs), tbl);
    }
  }
}

/** Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab. */
export function xaAirM4bRtDataOpts(bcloRefs: unknown, jitSyms: unknown): unknown {
  const __th_1 = xaAsm(
    null,
    align8(),
    label("rt_static_roots_start"),
    label("rt_val_t"),
    quadData(7n),
    label("rt_val_empty_str"),
    quadData(7n),
    label("rt_user_cli_list"),
    quadData(7n),
    label("rt_cli_call_args"),
    quadData(7n),
    label("rt_ffi_state_root"),
    quadData(7n),
    label("rt_static_roots_end"),
    label("rt_str_empty"),
    quadData(6160n),
    quadData(0n),
    quadData(0n),
    label("m4b_bench_ts0"),
    zeroBytes(16n),
    label("m4b_bench_ts1"),
    zeroBytes(16n),
    label("rt_sym_buckets"),
    zeroBytes(8n),
    label("rt_actor_buckets"),
    zeroBytes(8192n),
    label("rt_pool_l0_inline_job"),
    zeroBytes(2112n),
    label("rt_pool_l1_inline_job"),
    zeroBytes(320n),
    label("rt_peer_buckets"),
    zeroBytes(2048n),
    label("rt_conn_pend"),
    zeroBytes(2048n),
    label("rt_hs_slots"),
    zeroBytes(256n),
    label("rt_unix_fd_tab"),
    zeroBytes(32768n),
    label("rt_shm_tab"),
    zeroBytes(2048n),
    label("rt_proc_tab"),
    zeroBytes(2048n),
    label("rt_mmap_tab"),
    zeroBytes(8208n),
    label("rt_uring_tab"),
    zeroBytes(8208n),
    align8(),
    label("m4b_shani_shuf"),
    xaRtActEmitU32sOnto([66051n, 67438087n, 134810123n, 202182159n]),
    label("m4b_shani_k32"),
    xaRtActEmitU32sOnto(xaRtActShaKList()),
    align8()
  );
  const __th_2 = xaAirM4bRtDataScalars(__th_1);
  const __th_3 = xaAirM4bRtDataCstrs(__th_2);
  const __th_4 = xaAirM4bDataBclos(bcloRefs, xaAirRtBcloTable(), __th_3);
  const __th_5 = xaAirM4bRtSymtabOnto(jitSyms, __th_4);
  return reverse(__th_5);
}

/**
 * Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
 * handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
 * never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
 */
export function xaAirM4bRtDataPal(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(null, align8());
      const __th_2 = xaRtDataQ("rt_perm_chunk_head", 0n, __th_1);
      const __th_3 = xaRtDataQ("rt_lib_lifecycle_lock", 0n, __th_2);
      const __th_4 = xaRtDataQ("rt_lib_init_state", 0n, __th_3);
      const __th_5 = xaRtDataQ("rt_lib_err_active", 0n, __th_4);
      const __th_6 = xaRtDataQ("rt_lib_init_owner", 0n, __th_5);
      const __th_7 = xaRtDataQ("rt_lib_tc_count", 0n, __th_6);
      const __th_8 = xaRtDataQ("rt_lib_tc_key", 0n, __th_7);
      const __th_9 = xaRtDataQ("rt_lib_thr_live", 0n, __th_8);
      const __th_10 = xaRtDataQ("rt_lib_stopping", 0n, __th_9);
      const __th_11 = xaRtDataQ("rt_pool_stop", 0n, __th_10);
      const __th_12 = xaRtDataQ("rt_lib_orphan_msgs", 0n, __th_11);
      const __th_13 = xaRtDataQ("rt_has_fsgsbase", 0n, __th_12);
      const __th_14 = xaAirM4bDataZ("rt_lib_pool_thr", 128n, __th_13);
      return xaAirM4bDataZ("rt_lib_init_errbuf", 256n, __th_14);
    })()
  );
}

/**
 * PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
 * Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
 */
export function xaAirM4bRtDataPalFor(td: unknown): unknown {
  if (((!(td === null)) && al_truthy(xaAirRtTargetWindowsP(td)))) {
    return xaAppendFast(
      xaAirM4bRtDataPal(),
      reverse(xaAirM4bDataZ("rt_pal_futex_table", 8192n, xaAsm(null, align8())))
    );
  } else {
    return xaAirM4bRtDataPal();
  }
}

