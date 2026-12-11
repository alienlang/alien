// [Alien pure view (ts) | 92 fns, 0 structs | 21 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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

/** Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots. */
// local
function xaAirM4bQsRoots(qsCells: unknown): unknown {
  if ((qsCells <= 0n)) {
    return null;
  } else if ((qsCells >= 65536n)) {
    return ["rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"];
  } else {
    return ["rt_w2s_qs_pf_kick"];
  }
}

/**
 * Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
 * deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
 */
export function xaAirM4bUnpackFusedLoop(rawVec: unknown, idx: unknown, n: unknown, chunksRev: unknown, jitP: unknown, bseen: unknown, bacc: unknown, rseen: unknown, racc: unknown, qsCells: unknown): unknown {
  if ((idx >= n)) {
    return [xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, qsCells];
  } else {
    const it = al_at(rawVec, idx);
    const pch = nth(0n, it);
    const cjit = nth(1n, it);
    const cbclos = nth(2n, it);
    const crefs = nth(3n, it);
    const njit = (al_truthy(jitP) ? jitP : cjit);
    const cquos = nth(9n, pch);
    const nqs = (al_truthy(njit) ? qsCells : xaAirM4bQsCellsSum(cquos, qsCells));
    const qrefs0 = ((al_truthy(njit) || (nth(8n, pch) === null)) ? null : ["rt_cstr_to_num"]);
    const qrefs = (al_truthy(njit) ? null : xaAirRtScanQuosRoots(cquos, null, qrefs0));
    const crefs1 = ((qrefs === null) ? crefs : xaRevPrepend(qrefs, crefs));
    const br = (al_truthy(njit) ? cons(bseen, bacc) : xaAirM4bDedupRefsLoop(cbclos, bseen, bacc));
    const rr = (al_truthy(njit) ? cons(rseen, racc) : xaAirM4bDedupRefsLoop(crefs1, rseen, racc));
    return xaAirM4bUnpackFusedLoop(rawVec, al_wrap((idx + 1n)), n, cons(pch, chunksRev), njit, head(br), tail(br), head(rr), tail(rr), nqs);
  }
}

/**
 * Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
 * runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
 */
export function xaAirM4bSelectRtRaw(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown): unknown {
  return xaAirM4bSelectRtRawIndexed(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, null);
}

/**
 * Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
 * With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
 * selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
 */
export function xaAirM4bSelectRtRawIndexed(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown, index: unknown): unknown {
  return xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, null, true);
}

/** Select the runtime using the fused wave's preparation `prep` when available. */
export function xaAirM4bSelectRtRawPrep(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown, index: unknown, prep: unknown, compactP: unknown): unknown {
  if (al_truthy(usesJitP)) {
    if (al_truthy(xaAirM4bTmplHaveP())) {
      return xaCompRtFullFast();
    } else {
      return xaAirRtFullRawAndLblMap();
    }
  } else {
    const cliMainP = xaAirM4bMainExportP(cmod0b);
    const ddP = al_or(
      xaAirRtInListP("rt_b_cli_args", uRefs),
      () => xaAirRtInListP("rt_clo_cli_args", bcloRefs0)
    );
    const bcloFns = xaAirM4bBcloTargetFns(bcloRefs0, bcloTbl, null);
    const initQ = xaAirRtScanQuosRoots(
      xaCmodXcmquos(cmod0b),
      null,
      ((xaCmodXcmbigord(cmod0b) === null) ? null : ["rt_cstr_to_num"])
    );
    const qExtra = (pairp(hasQuosP) ? hasQuosP : ((hasQuosP === null) ? null : [
      "rt_w2s_qs_prefault",
      "rt_w2s_qs_pf_kick",
      "rt_w2p_alloc_vec_nil",
      "rt_b_cons",
      "rt_b_map_from_pairs",
      "rt_f64_box",
      "rt_cstr_to_num"
    ]));
    const uAll = xaAppendFast(bcloFns, xaAppendFast(initQ, qExtra));
    const er0 = (
      al_truthy(compactP)
        ? (() => {
          const sb = xaAirM4bStaticRtRootsCompact(ddP);
          const s1 = (al_truthy(cliMainP) ? sb : xaRevPrepend(xaAirM4bGenericCliRoots(), sb));
          return xaRevPrepend(uAll, s1);
        })()
        : xaRevPrepend(
          qExtra,
          cons(
            "rt_cstr_to_num",
            cons(
              "rt_f64_box",
              cons("rt_w2p_alloc_vec_nil", xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, null))
            )
          )
        )
    );
    const roots = (al_truthy(cliMainP) ? er0 : xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, er0, compactP));
    const daemonP = xaAirM4bDaemonExportP(cmod0b);
    const allZeroP = ((!al_truthy(cliMainP)) ? xaAirM4bExportsAllZeroP(cmod0b) : null);
    const hasReplP = ((!al_truthy(cliMainP)) ? xaAirM4bExportsHasReplStepP(cmod0b) : null);
    const alts = (
      al_truthy(compactP)
        ? xaAirRtCompactElfAltsExt(uRefs, uAll, roots, daemonP, cmod0b, cliMainP, allZeroP, hasReplP)
        : null
    );
    const parP = al_or(xaAirRtRefsUseParP(uRefs), () => xaAirRtRefsUseParP(roots));
    const linkMode = (al_truthy(compactP) ? cons(sym("compact"), alts) : true);
    const fast = (
      ((index === null) || al_truthy(xaCmodSandboxP(cmod0b)))
        ? null
        : xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, alts, parP)
    );
    if ((!(fast === null))) {
      return fast;
    } else {
      const r1 = xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index);
      const v1 = nth(4n, r1);
      if ((al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v1)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", v1)))))) {
        return xaAirRtShakenRawFromRefsOpts(
          "x86-64",
          uRefs,
          cons("rt_sandbox_worker_main", roots),
          linkMode,
          index
        );
      } else {
        return r1;
      }
    }
  }
}

/** Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`. */
// local
function xaAirM4bSelectRtTmplAlts(index: unknown, uRefs: unknown, roots: unknown, bcloTbl: unknown, prep: unknown, compactP: unknown, alts: unknown, parP: unknown): unknown {
  const li = xaAirM4bTmplStandaloneLinkInfoAlts(index, alts);
  if ((li === null)) {
    return null;
  } else {
    const rnames = head(li);
    const recs = nth(2n, li);
    const wl0 = (
      al_truthy(compactP)
        ? xaRevPrepend(xaAirRtCompactCoreRoots(), xaRevPrepend(roots, uRefs))
        : xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs)))
    );
    const seed = (
      ((!al_truthy(compactP)) &&
        (!(prep === null)) &&
        (!(al_at(prep, 4n) === null)) &&
        al_eq(compactP, al_at(prep, 7n)) &&
        (!al_truthy(parP)))
        ? al_at(prep, 4n)
        : new Map()
    );
    const v0 = xaAirM4bTmplReach(wl0, seed, recs, head(tail(li)), bcloTbl, index);
    const v1 = (
      ((!(v0 === null)) &&
        al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", v0)))))
        ? xaAirM4bTmplReach(["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bcloTbl, index)
        : v0
    );
    const kept = ((v1 === null) ? null : xaAirM4bTmplKept(rnames, v1, recs, null));
    if ((xaListLen(kept) < 2n)) {
      return null;
    } else if ((prep === null)) {
      return [xaCompRtLiveDataSelect(v1), kept, null, null, v1];
    } else {
      const live = xaAirRtLiveDataItems(al_at(prep, 1n), v1, null, null);
      return [head(live), kept, null, null, v1, [tail(live)]];
    }
  }
}

/** Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set. */
export function xaAirM4bSelectRtTmpl(index: unknown, uRefs: unknown, roots: unknown, bcloTbl: unknown, prep: unknown, compactP: unknown): unknown {
  return xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, (al_truthy(compactP) ? xaAirRtStandaloneJitAlts() : null), true);
}

/**
 * M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
 * stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
 * collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
 */
export function xaAirM4bStage2RtFromRefs(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, compactP: unknown): unknown {
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, null, compactP, null);
}

/**
 * Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
 * A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
 */
export function xaAirM4bStage2RtPrep(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, prep: unknown, compactP: unknown): unknown {
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, prep, compactP, null);
}

/** `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces. */
// local
function xaAirM4bStage2RtPrepTbl(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, prep: unknown, compactP: unknown, bcloTbl0: unknown): unknown {
  const bcloTbl = ((bcloTbl0 === null) ? xaAirRtBcloTable() : bcloTbl0);
  const index = (
    (prep === null)
      ? xaCompTmplIndexFast(xaAirM4bTmplTexts(), xaCmodO2P(cmod0b))
      : al_at(prep, 5n)
  );
  const raw = xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, prep, compactP);
  const rtData = nth(0n, raw);
  const rtRforms = nth(1n, raw);
  const rtFnLblMap = nth(3n, raw);
  const rtKept = (al_truthy(usesJitP) ? null : nth(4n, raw));
  const cliMainP = ((!al_truthy(usesJitP)) ? xaAirM4bMainExportP(cmod0b) : null);
  const trampIr = (
    (al_truthy(compactP) && (!al_truthy(usesJitP)))
      ? xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, rtKept, uRefs, bcloRefs0))
      : xaAirM4bTrampolineIrOpts(cliMainP)
  );
  const sst1a = xaStreamAddIr(
    trampIr,
    4194304n,
    xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : xaElfCodeOff()), null)
  );
  const sst1 = (
    al_truthy(usesJitP)
      ? xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a)
      : (() => {
        const stubs = xaAirM4bNonjitStubsIr(rtKept);
        if ((stubs === null)) {
          return sst1a;
        } else {
          return xaStreamAddIr(stubs, 4194304n, sst1a);
        }
      })()
  );
  const rpr = xaAirParLowerCompileRt(
    rtRforms,
    "x86-64",
    nth(2n, raw),
    (al_truthy(usesJitP) ? null : bcloTbl),
    rtData,
    rtFnLblMap,
    null,
    cmod0b,
    sst1,
    index
  );
  const cmod0d = nth(0n, rpr);
  const sst2a = nth(1n, rpr);
  const sst2 = (
    al_truthy(usesJitP)
      ? sst2a
      : [head(sst2a), xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1n, sst2a)), nth(2n, sst2a)]
  );
  const bcloRefs = (al_truthy(usesJitP) ? mapKeys(bcloTbl) : (pairp(nth(5n, raw)) ? xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2n, rpr), head(nth(5n, raw)))) : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), rtData, null, bcloTbl))));
  const jitSyms = (
    al_truthy(usesJitP)
      ? (() => {
        const rtData0 = xaAirM4bRtDataOptsTbl(bcloRefs, null, bcloTbl);
        const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
        return xaAirRtFilterDefinedSyms(xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()), defLbls, null);
      })()
      : null
  );
  return [cmod0d, sst2, bcloRefs, jitSyms, cliMainP, rtKept];
}

/** Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1. */
export function xaAirM4bParVhlChunk(task: unknown): unknown {
  const baseDid = nth(0n, task);
  const chunkDefs = nth(1n, task);
  const fnSigs = nth(2n, task);
  const topFn = nth(3n, task);
  const pureClo = nth(4n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureClo, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    return lr;
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const lfuncs = xaAirParVhlList(hfuncs, dataKinds, null, null);
    return xaAirOk(cons(lfuncs, chunkData));
  }
}

/** M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage. */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1User(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaAirM4bStage1UserMt(forms, capsStr, shk, pure, o2, null);
}

/** `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64). */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMt(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown): unknown {
  return xaAirM4bStage1UserMtOpts(forms, capsStr, shk, pure, o2, mtOpts, null);
}

/** Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant. */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMtOpts(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown, preemptP: unknown): unknown {
  return xaAirM4bStage1UserMtFpc(forms, capsStr, shk, pure, o2, mtOpts, preemptP, null);
}

/** `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback). */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMtFpc(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown, preemptP: unknown, fpContract: unknown): unknown {
  const cmod00 = (
    (mtOpts === null)
      ? xaXaoCmodFpContractMode(
        xaAirPrepCmodOpts(forms, capsStr, shk, null, pure, o2, null, null, true),
        fpContract
      )
      : xaXaoCmodFpContractMode(
        xaAirPrepCmodCore(
          forms,
          capsStr,
          shk,
          null,
          pure,
          o2,
          null,
          null,
          true,
          xaAirCliTcMode(),
          null,
          null,
          mtOpts
        ),
        fpContract
      )
  );
  const cmod0 = (al_truthy(preemptP) ? xaCmodWithAcrPreempt(cmod00) : cmod00);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const parP = (
    al_bool((sb === null)) &&
    (
      al_bool((verifyP === null)) &&
      (al_bool((nF0 >= 160n)) && al_bool((xaAirWproofModuleProposalsP(cmod0) === null)))
    )
  );
  const resPr = (
    al_truthy(parP)
      ? (() => {
        const sr = xaAirLScanCmod(cmod0, topFn, null);
        if (al_truthy(xaAirErrP(sr))) {
          throw new Error(tail(sr));
        } else {
          const fnSigs = nth(0n, tail(sr));
          const defs = nth(1n, tail(sr));
          const pureClo = xaAirLCmodPureCloP(cmod0, true);
          const nDefs = xaListLen(defs);
          const nworkers = 8n;
          const qd = al_div(nDefs, nworkers);
          const rd = al_mod(nDefs, nworkers);
          const tasks = xaAirSplitChunksLoop(
            defs,
            0n,
            nworkers,
            qd,
            rd,
            0n,
            1000000n,
            fnSigs,
            topFn,
            pureClo,
            null,
            null,
            null
          );
          const resVec = pmapVec(xaAirM4bParVhlChunk, tasks);
          const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
          const lfuncs = head(mpr);
          const modData = tail(mpr);
          const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
          const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
          const dataMap = xaAirBuildDataMapLoop(modData, new Map());
          const lmod = xaAirMkMod("module", modData, lfuncs, ["target-independent"]);
          return [fnLblMap, cmod0b, dataMap, lmod];
        }
      })()
      : (() => {
        const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
        const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
        const modData = xaAirModData(hmod);
        const dataMap = xaAirBuildDataMapLoop(modData, new Map());
        const lmod = xaAirOptCompileHmod(null, hmod);
        const lfuncs = xaAirModFuncs(lmod);
        const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
        const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
        return [fnLblMap, cmod0b, dataMap, lmod];
      })()
  );
  const fnLblMap = nth(0n, resPr);
  const cmod0b = nth(1n, resPr);
  const dataMap = nth(2n, resPr);
  const lmod = nth(3n, resPr);
  const _verify = (al_truthy(verifyP) ? xaAirM4bVerifyUser(lmod) : true);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  return [topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0];
}

/** Abort before emission if user AIR violates the module verifier's unprivileged rules. */
export function xaAirM4bVerifyUser(lmod: unknown): unknown {
  return xaAirM4bRequireVerified(xaAirVerifyModOpts(lmod, null));
}

/** Convert a verifier failure into a compiler diagnostic before any user code emission. */
export function xaAirM4bRequireVerified(res: unknown): unknown {
  if (al_truthy(head(res))) {
    return true;
  } else {
    throw new Error(xaAirDrvJoinErrs(nth(1n, res), ""));
  }
}

/** Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`. */
// local
function xaAirM4bModInitRoots(lfuncs: unknown, modData: unknown): unknown {
  return xaAirRtScanModDataRoots(
    modData,
    true,
    (al_truthy(xaAirRtScanFnsImmfP(lfuncs)) ? ["rt_b_f64"] : null)
  );
}

/** Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`. */
// local
function xaAirM4bRtDataForLiveTbl(bcloRefs: unknown, jitSyms: unknown, usesJitP: unknown, sst: unknown, udata: unknown, bcloTbl: unknown): unknown {
  const live = (
    al_truthy(usesJitP)
      ? null
      : xaAirM4bCollectUdataLbls(udata, xaAirM4bCollectCodeaccLbls(nth(2n, sst), new Map()))
  );
  return xaAirM4bRtDataShakenTbl(bcloRefs, jitSyms, live, bcloTbl);
}

/** Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts). */
// local
function xaAirM4bRtDataForLive(bcloRefs: unknown, jitSyms: unknown, usesJitP: unknown, sst: unknown, udata: unknown): unknown {
  return xaAirM4bRtDataForLiveTbl(bcloRefs, jitSyms, usesJitP, sst, udata, null);
}

/** M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`. */
// local
function xaAirM4bStage2RtOptsTbl(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown, bcloTbl: unknown): unknown {
  const lfuncs = ((al_truthy(usesJitP) || (lmod === null)) ? null : xaAirModFuncs(lmod));
  const uRefs = ((lfuncs === null) ? null : xaAirRtShakeScanModFns(lfuncs, null));
  const qRoots = (
    (al_truthy(usesJitP) || (lmod === null))
      ? null
      : xaAirM4bModInitRoots(lfuncs, xaAirModData(lmod))
  );
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, qRoots, jitNoteP, null, true, bcloTbl);
}

/**
 * M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
 * compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
 */
export function xaAirM4bStage2RtOpts(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown): unknown {
  return xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, null);
}

/**
 * True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
 * so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
 * Get the named export's membership without rebuilding the full ordered exports list.
 */
export function xaAirM4bJitNoteP(usesJitP: unknown, cmod: unknown): unknown {
  return (
    al_truthy(usesJitP)
      ? (
        al_truthy(xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)))
          ? (
            al_truthy(xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)))
              ? (() => {
                const exports = xaCmodXcmexports(cmod);
                if ((exports === null)) {
                  return al_bool((xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) === null));
                } else {
                  return xaStrInListP("xa-jit-compile", exports);
                }
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`. */
export function xaAirM4bStage3Compile(lfuncs: unknown, fnLblMap: unknown, dataMap: unknown, cmod0d: unknown, topFn: unknown, sst2: unknown): unknown {
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), null, null);
  const fpr = xaAirParCompileFns(head(fSp), null, fnLblMap, dataMap, cmod0d, null, sst2);
  const cmod1 = xaCmodUpd(head(fpr), _code, null);
  const sst3 = tail(fpr);
  const tpr = xaAirCompileTopIrs(tail(fSp), fnLblMap, dataMap, cmod1, null, null);
  const ipr = xaAirM4bCompileInitProgram(head(tpr), topFn, sst3);
  const modf = head(ipr);
  const sstf = xaAirStreamIrs(tail(tpr), tail(ipr));
  return cons(modf, sstf);
}

/**
 * Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
 * `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
 * It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
 * pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const hd = xaAirPrepCmodHead(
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
    null,
    null,
    null
  );
  return xaAirM4bElfFromPrep(al_at(hd, 0n), al_at(hd, 1n), o2, prof);
}

/** Verified builds materialize a whole user module and never retry with the unchecked fused pipeline. */
/** @caps (!jit !io !try) */
export function xaAirM4bElfFromPrep(mod1c: unknown, mres0: unknown, o2: unknown, prof: unknown): unknown {
  const mod = xaXaoCmodFpContract(mod1c);
  if (al_truthy(xaCliVerifyIrP())) {
    return xaAirM4bVerifiedCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof);
  } else {
    const r = xaTry(
      (() => {
        return xaAirM4bOverlapElf(mod, mres0, o2, prof);
      })
    );
    if (al_equal(al_at(r, 0n), sym("ok"))) {
      return al_at(r, 1n);
    } else {
      return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof);
    }
  }
}

/**
 * Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` or `-O1` plan and optimization decisions, then one
 * sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
 */
/** @caps (!jit !try) */
export function xaAirM4bVerifiedCmodElf(cmod: unknown, prof: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const o2 = xaCmodO2P(cmod);
  const noInl = xaAirM4bNoInlineP(cmod, prof);
  const canOpt = (al_bool((!al_truthy(xaCmodSandboxP(cmod)))) && al_bool((noInl === null)));
  const inlineP = (al_truthy(o2) ? canOpt : null);
  const o1OptP = (
    (!al_truthy(o2))
      ? (
        al_truthy(canOpt)
          ? (
            al_bool((al_wrap((xaListLen(xaCmodXcmfunord(cmod)) + xaListLen(xaCmodXcmtops(cmod)))) <= 4096n)) &&
            al_bool((!al_truthy(xaAirM4bPreJitP(cmod))))
          )
          : null
      )
      : null
  );
  const plan = (al_truthy(inlineP) ? xaAirM4bInlinePlan(cmod) : (al_truthy(o1OptP) ? xaAirM4bO1InlinePlan(cmod) : new Map()));
  if ((al_truthy(inlineP) && (al_len(plan) > 0n))) {
    const pk = xaAirM4bO2InlinePick(cmod, plan, topFn);
    return xaAirM4bFinishHmodIr(nth(0n, pk), topFn, null, null, true, xaAirMkMod("module", nth(2n, pk), nth(1n, pk), ["target-independent"]), true);
  } else if ((al_truthy(o1OptP) && ((al_len(plan) > 0n) || al_truthy(xaAirM4bO1HasRmvP(cmod))))) {
    const pk = xaAirM4bO1OptPick(cmod, plan, topFn);
    return xaAirM4bFinishHmodIr(nth(0n, pk), topFn, null, null, true, xaAirMkMod("module", nth(2n, pk), nth(1n, pk), ["target-independent"]), true);
  } else {
    const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmodIr(cmod, topFn, prof, inlineP, noInl, hmod, true);
  }
}

/**
 * Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
 * precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
 * more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
 * byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
 */
/** @caps (!jit !try) */
export function xaAirM4bOverlapElf(mod1c: unknown, mres0: unknown, o2: unknown, prof: unknown): unknown {
  const chk0 = (
    (al_truthy(o2) && al_truthy(xaO2PrecheckAppliesP(mod1c)))
      ? [sym("o2pre"), mod1c, mres0]
      : null
  );
  const tl = xaAirPrepCmodTail(mod1c, mres0, o2, al_bool((!(chk0 === null))), al_bool((chk0 === null)));
  const chk = ((chk0 === null) ? tail(tl) : chk0);
  return xaCompileAirM4bCmodElfChk(head(tl), prof, chk);
}

/** Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime. */
export function xaAirM4bJitBiNameP(nm: unknown): unknown {
  return (
    al_equal(nm, "xa-jit-call") ||
    (
      al_equal(nm, "xa-jit-sandbox") ||
      (al_equal(nm, "xa-jit-sandbox-stats") || al_equal(nm, "xa-jit-sandbox-isolated"))
    )
  );
}

/** Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name. */
export function xaAirM4bSexpHasJitBiP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (al_truthy(xaAirM4bJitBiNameP(al_str(x)))) {
        return true;
      } else {
        return xaAirM4bSexpHasJitBiP(rem);
      }
    } else if (pairp(x)) {
      return xaAirM4bSexpHasJitBiP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaAirM4bSexpHasJitBiP(rem);
    }
  }
}

/** Push each element of a proper or dotted expression list onto the scan worklist `stk`. */
export function xaAirM4bPushElems(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirM4bPushElems(tail(xs), cons(head(xs), stk));
  } else {
    return stk;
  }
}

/** Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`. */
export function xaAirM4bScanLetBnds(bnds: unknown, stk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(null, stk);
  } else if (pairp(head(bnds))) {
    const b = head(bnds);
    if (al_truthy(xaAirM4bSexpHasJitBiP([head(b)]))) {
      return cons(true, null);
    } else {
      return xaAirM4bScanLetBnds(tail(bnds), xaAirM4bPushElems(tail(b), stk));
    }
  } else {
    return xaAirM4bScanLetBnds(tail(bnds), stk);
  }
}

/** Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`. */
export function xaAirM4bScanMatchArms(arms: unknown, stk: unknown): unknown {
  if ((pairp(arms) === null)) {
    return cons(null, stk);
  } else if (pairp(head(arms))) {
    const arm = head(arms);
    if (al_truthy(xaAirM4bSexpHasJitBiP([head(arm)]))) {
      return cons(true, null);
    } else {
      return xaAirM4bScanMatchArms(tail(arms), xaAirM4bPushElems(tail(arm), stk));
    }
  } else {
    return xaAirM4bScanMatchArms(tail(arms), stk);
  }
}

/** Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms. */
export function xaAirM4bPushCondCls(cls: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else if (pairp(head(cls))) {
    return xaAirM4bPushCondCls(tail(cls), xaAirM4bPushElems(head(cls), stk));
  } else {
    return xaAirM4bPushCondCls(tail(cls), stk);
  }
}

/** Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads. */
export function xaAirM4bPushCaseCls(cls: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else if (pairp(head(cls))) {
    return xaAirM4bPushCaseCls(tail(cls), xaAirM4bPushElems(tail(head(cls)), stk));
  } else {
    return xaAirM4bPushCaseCls(tail(cls), stk);
  }
}

/** Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls. */
export function xaAirM4bExprJitScan(stk: unknown, found: unknown): unknown {
  if ((stk === null)) {
    return found;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((!pairp(x))) {
      return xaAirM4bExprJitScan(rem, found);
    } else {
      const hd = head(x);
      const tl = tail(x);
      if ((!symbolp(hd))) {
        return xaAirM4bExprJitScan(cons(hd, xaAirM4bPushElems(tl, rem)), found);
      } else if (al_eq(hd, sym("quote"))) {
        return xaAirM4bExprJitScan(rem, found);
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) && pairp(tl))) {
        const br = xaAirM4bScanLetBnds(head(tl), xaAirM4bPushElems(tail(tl), rem));
        if (al_truthy(head(br))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(tail(br), found);
        }
      } else if (((al_eq(hd, sym("lambda")) || al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(tl))) {
        if (al_truthy(xaAirM4bSexpHasJitBiP([head(tl)]))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tail(tl), rem), found);
        }
      } else if ((al_eq(hd, sym("match")) && pairp(tl))) {
        const mr = xaAirM4bScanMatchArms(tail(tl), cons(head(tl), rem));
        if (al_truthy(head(mr))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(tail(mr), found);
        }
      } else if (al_eq(hd, sym("cond"))) {
        return xaAirM4bExprJitScan(xaAirM4bPushCondCls(tl, rem), found);
      } else if ((al_eq(hd, sym("case")) && pairp(tl))) {
        return xaAirM4bExprJitScan(xaAirM4bPushCaseCls(tail(tl), cons(head(tl), rem)), found);
      } else {
        const hn = al_str(hd);
        if (al_equal(hn, "__xa_vec_lit")) {
          return xaAirM4bExprJitScan(rem, found);
        } else if (((!(al_equal(hn, "xa-jit-call"))) && al_truthy(xaAirM4bJitBiNameP(hn)))) {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), true);
        } else {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), found);
        }
      }
    }
  }
}

/** Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen. */
export function xaAirM4bDefunsJitCallP(names: unknown, funs: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const frec = tail(xaSbGet(head(names), funs));
    const pnames = xaParamNamesList(nth(2n, frec), null);
    if (((!al_truthy(xaAirM4bSexpHasJitBiP(pnames))) &&
      al_truthy(xaAirM4bExprJitScan(nth(3n, frec), null)))) {
      return true;
    } else {
      return xaAirM4bDefunsJitCallP(tail(names), funs);
    }
  }
}

/** Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists. */
export function xaAirM4bPreJitP(cmod0: unknown): unknown {
  const funs0 = xaCmodXcmfuns(cmod0);
  if (((!(xaSbGet("xa-jit-compile", funs0) === null)) ||
    (!(xaSbGet("xa-jit-compile-sandbox", funs0) === null)) ||
    (!(xaSbGet("xa_jit_compile", funs0) === null)) ||
    (!(xaSbGet("xa_jit_compile_sandbox", funs0) === null)))) {
    return true;
  } else if (((!(xaSbGet("xa-jit-call", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox-stats", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox-isolated", funs0) === null)))) {
    return null;
  } else if (al_truthy(xaAirM4bExprJitScan(xaCmodXcmtops(cmod0), null))) {
    return true;
  } else {
    return xaAirM4bDefunsJitCallP(xaCmodXcmfunord(cmod0), funs0);
  }
}

/** Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure. */
export function xaAirM4bOpsJitP(ops: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else {
    const o = head(ops);
    if ((pairp(o) &&
      al_eq(head(o), sym("imm-sym")) &&
      al_truthy(xaAirM4bFullRuntimeRefP(al_str(nth(1n, o)))))) {
      return true;
    } else {
      return xaAirM4bOpsJitP(tail(ops));
    }
  }
}

/** Check whether any instruction in a block instruction vector references a JIT runtime symbol. */
export function xaAirM4bInstsJitP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirM4bOpsJitP(xaAirInstArgs(al_at(insts, i))))) {
    return true;
  } else {
    return xaAirM4bInstsJitP(insts, al_wrap((i + 1n)), n);
  }
}

/** Check whether any block of a lowered AIR function references a JIT runtime symbol. */
export function xaAirM4bBlksJitP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const b = al_at(blks, i);
    const ins = xaAirBlkInsts(b);
    if ((al_truthy(xaAirM4bInstsJitP(ins, 0n, al_len(ins))) ||
      al_truthy(xaAirM4bOpsJitP(xaAirTermArgs(xaAirBlkTerm(b)))))) {
      return true;
    } else {
      return xaAirM4bBlksJitP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference). */
export function xaAirM4bHfuncsJitP(fns: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    if ((al_truthy(xaAirRtJitFnNameP(xaAirFnName(fn))) ||
      al_truthy(xaAirM4bBlksJitP(blks, 0n, al_len(blks))))) {
      return true;
    } else {
      return xaAirM4bHfuncsJitP(tail(fns));
    }
  }
}

/** Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream). */
export function xaAirM4bParFusedHfuncChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkHfuncs = nth(1n, task);
  const cmodw = nth(2n, task);
  const dataKinds = nth(3n, task);
  const flmIn = nth(4n, task);
  const fnLblMap = (
    ((!(flmIn === null)) && flmIn.has(sym("xa-fpx-preconditions")))
      ? flmIn
      : xaBeX64FpxLabelMap(flmIn)
  );
  const dataMap = nth(5n, task);
  const topFn = nth(6n, task);
  const wopts = nth(7n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
  const wt2 = tail(tail(wopts));
  const hoistBclo = (pairp(wt2) ? head(wt2) : null);
  const hoistTgt = ((pairp(wt2) && pairp(tail(wt2))) ? head(tail(wt2)) : null);
  const kdCtx = ((pairp(wt2) && pairp(tail(wt2)) && pairp(tail(tail(wt2)))) ? head(tail(tail(wt2))) : null);
  const wt5 = ((pairp(wt2) && pairp(tail(wt2)) && pairp(tail(tail(wt2)))) ? tail(tail(tail(wt2))) : null);
  const ptwFacts = (pairp(wt5) ? head(wt5) : null);
  const m0 = xaCmodUpd(
    cmodw,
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
    null,
    _dbg,
    xaDwsDbgWorker(xaCmodXcmdbg(cmodw), baseId)
  );
  const bcloTbl = (al_truthy(initJitP) ? new Map() : ((!(hoistBclo === null)) ? hoistBclo : xaAirRtBcloTable()));
  const target = ((hoistTgt === null) ? xaAirRaTargetX64() : hoistTgt);
  const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
  const res = xaAirM4bParFusedChunkLoopEx(
    chunkHfuncs,
    dataKinds,
    fnLblMap,
    dataMap,
    bcloTbl,
    m0,
    xaStreamNew(0n, null),
    null,
    target,
    initJitP,
    new Map(),
    null,
    new Map(),
    null,
    pctx,
    kdCtx,
    ptwFacts
  );
  const mf = nth(0n, res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const jit0 = nth(3n, res);
  const bseen0 = nth(4n, res);
  const bacc0 = nth(5n, res);
  const rtRefs = nth(6n, res);
  const mfd = xaCmodXcmdata(mf);
  const mfq = xaCmodXcmquos(mf);
  const b2 = (
    (al_truthy(jit0) || (mfd === null))
      ? cons(bseen0, bacc0)
      : xaAirRtScanSexpBclos(mfd, bcloTbl, bseen0, bacc0)
  );
  const b3 = (
    (al_truthy(jit0) || (mfq === null))
      ? b2
      : xaAirRtScanSexpBclos(mfq, bcloTbl, head(b2), tail(b2))
  );
  const bclos = (al_truthy(jit0) ? null : reverse(tail(b3)));
  const jitF = (al_truthy(jit0) ? jit0 : xaAirM4bAnyFullRuntimeRefP(bclos));
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  const pchunk = [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    mfq,
    mfd,
    xaCmodXcmdbg(mf)
  ];
  return [pchunk, jitF, bclos, (al_truthy(jitF) ? null : rtRefs)];
}

/**
 * Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
 * RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
 */
export function xaCompRtParFullWorker(task: unknown): unknown {
  const baseId = nth(0n, task);
  const mod1b = nth(1n, task);
  const rtFast = xaCompRtFullFast();
  const rtData = nth(0n, rtFast);
  const rtRforms = nth(1n, rtFast);
  const rtFnLblMap = nth(3n, rtFast);
  const m0a = xaCmodUpd(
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
  const m0 = xaAirPreinternDataLoop(rtData, m0a);
  const tmpl = xaCompTmplIndex(xaAirM4bTmplTexts());
  const starts = xaCompRtTmplStarts(rtRforms, tmpl, m0, null);
  const res = (
    (!(starts === null))
      ? xaCompRtTmplChunkLoop(starts, xaCmodXcmid(m0), m0, 0n, null, null, null, null, tmpl)
      : (() => {
        const fullForms = xaAirRtFullMergedForms();
        const sigs = xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs());
        const fullLblMap = xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, new Map()));
        const rtDm = xaBeX64BuildDataMapLoop(rtData, new Map());
        const target = xaAirRaTargetX64();
        return xaAirParRtLowerCompileLoop(
          rtRforms,
          "x86-64",
          sigs,
          null,
          fullLblMap,
          rtDm,
          m0,
          xaStreamNew(0n, null),
          null,
          target,
          null,
          tmpl
        );
      })()
  );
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
    xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable())
  ];
}

/**
 * Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
 * frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
 */
export function xaAirM4bUnifiedWorker(task: unknown): unknown {
  const tag = head(task);
  if (al_eq(tag, sym("tychk"))) {
    return xaAirRunDeferredChk(tail(task));
  } else if (al_eq(tag, sym("rt-full"))) {
    return xaCompRtParFullWorker(tail(task));
  } else if (al_eq(tag, sym("rt"))) {
    return xaCompRtParTmplChunk(tail(task));
  } else if (al_eq(tag, sym("hfn"))) {
    return head(xaAirM4bParFusedHfuncChunk(tail(task)));
  } else {
    return head(xaAirM4bParFusedChunk(tail(task)));
  }
}

/** Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil). */
export function xaAirM4bMkDefTasks(chunks: unknown, k: unknown, id0: unknown, cmodw: unknown, fnSigs: unknown, fnLblMap0: unknown, topFn: unknown, wopts: unknown, tag: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return reverse(acc);
  } else {
    const raw = [
      k,
      (id0 + ((k + 1n) * 10000000n)),
      ((k + 1n) * 1000000n),
      head(chunks),
      cmodw,
      fnSigs,
      fnLblMap0,
      topFn,
      wopts
    ];
    const item = ((tag === null) ? raw : cons(tag, raw));
    return xaAirM4bMkDefTasks(tail(chunks), al_wrap((k + 1n)), id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, tag, cons(item, acc));
  }
}

/** Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil). */
export function xaAirM4bMkHfnTasks(chunks: unknown, k: unknown, id0: unknown, cmodw: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, topFn: unknown, wopts: unknown, tag: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return reverse(acc);
  } else {
    const raw = [(id0 + ((k + 1n) * 10000000n)), head(chunks), cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts];
    const item = ((tag === null) ? raw : cons(tag, raw));
    return xaAirM4bMkHfnTasks(tail(chunks), al_wrap((k + 1n)), id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, tag, cons(item, acc));
  }
}

/**
 * `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
 * preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
 * results.
 */
export function xaAirM4bChkWaveWorker(task: unknown): unknown {
  const tag = head(task);
  if (al_eq(tag, sym("tychk"))) {
    return xaAirRunDeferredChk(tail(task));
  } else if (al_eq(tag, sym("rtprep"))) {
    return xaAirM4bRtPrep(tail(task));
  } else if (al_eq(tag, sym("hfn"))) {
    return xaAirM4bParFusedHfuncChunk(tail(task));
  } else {
    return xaAirM4bParFusedChunk(tail(task));
  }
}

/**
 * Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
 * wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
 * after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
 * builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
 * template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
 * them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
 * Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
 */
export function xaAirM4bRtPrep(task: unknown): unknown {
  return xaAirM4bRtPrepIndex(task, xaCompTmplIndex(xaAirM4bTmplTexts()));
}

/** `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it). */
export function xaAirM4bRtPrepIndex(task: unknown, index: unknown): unknown {
  const cmodp = nth(0n, task);
  const md = nth(1n, task);
  const cliMainP = nth(2n, task);
  const bcloTbl = xaAirRtBcloTable();
  const pal = xaAirRtPalData();
  const compactP = true;
  const prepAlts = cons(cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xaAirRtStandaloneJitAlts());
  const li = xaAirM4bTmplStandaloneLinkInfoAlts(index, prepAlts);
  return [
    xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304n, xaStreamNew(xaElfCodeOff(), null)),
    xaAirRtStaticDataItems(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), bcloTbl, null),
    ((cmodp === null) ? null : xaAirRtCollectBcloRefs(null, cmodp)),
    ((md === null) ? null : reverse(tail(xaAirRtScanSexpBclos(md, bcloTbl, new Map(), null)))),
    (
      (li === null)
        ? null
        : xaAirM4bTmplReach(
          xaAirM4bTmplErrRoots(head(li), xaRevPrepend(xaAirRtShakeCoreRoots(), xaAirM4bStaticRtRoots())),
          new Map(),
          nth(2n, li),
          head(tail(li)),
          bcloTbl,
          index
        )
    ),
    index,
    cliMainP,
    compactP
  ];
}

/** The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`). */
export function xaAirM4bStaticPalLabels(pal: unknown): unknown {
  if (al_truthy(xaAirRtStaticTargetP("x86-64"))) {
    return xaAirRtPalNonffiLabelSet(pal, new Map());
  } else {
    return new Map();
  }
}

/** Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results). */
export function xaAirVecFromLoop(v: unknown, i: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= i)) {
    return xaAirListToVec(acc);
  } else {
    return xaAirVecFromLoop(v, i, al_wrap((k - 1n)), cons(al_at(v, al_wrap((k - 1n))), acc));
  }
}

/** Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`. */
// local
function xaAirM4bCmodBclosTbl(cmod: unknown, bcloTbl: unknown): unknown {
  const d = xaCmodXcmdata(cmod);
  const q = xaCmodXcmquos(cmod);
  if (((d === null) && (q === null))) {
    return null;
  } else {
    const r0 = ((d === null) ? cons(new Map(), null) : xaAirRtScanSexpBclos(d, bcloTbl, new Map(), null));
    const r1 = ((q === null) ? r0 : xaAirRtScanSexpBclos(q, bcloTbl, head(r0), tail(r0)));
    return reverse(tail(r1));
  }
}

/**
 * Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
 * and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
 * transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
 * Returns (chunk-results . preparation).
 */
export function xaAirM4bPmapFused(tasks: unknown, tag: unknown, chk: unknown, prep: unknown): unknown {
  const n = al_len(tasks);
  if (((prep === null) && (chk === null))) {
    return cons(
      pmapVec((al_eq(tag, sym("hfn")) ? xaAirM4bParFusedHfuncChunk : xaAirM4bParFusedChunk), tasks),
      null
    );
  } else if ((prep === null)) {
    const rv = pmapVec(
      xaAirM4bChkWaveWorker,
      xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, al_wrap((n - 1n)), [cons(sym("tychk"), chk)]))
    );
    return cons(xaAirVecFromLoop(rv, 0n, n, null), null);
  } else {
    const tail_2 = cons(cons(sym("rtprep"), prep), ((chk === null) ? null : [cons(sym("tychk"), chk)]));
    const rv = pmapVec(
      xaAirM4bChkWaveWorker,
      xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, al_wrap((n - 1n)), tail_2))
    );
    return cons(xaAirVecFromLoop(rv, 0n, n, null), al_at(rv, n));
  }
}

/** Tag every task of `tasks[0..i]` with `tag`, preserving order. */
export function xaAirM4bTagTasksLoop(tasks: unknown, tag: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaAirM4bTagTasksLoop(tasks, tag, al_wrap((i - 1n)), cons(cons(tag, al_at(tasks, i)), acc));
  }
}

/**
 * Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
 * hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
 * A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
 */
export function xaAirM4bFinishUnifiedJit(cmodp: unknown, topFn: unknown, userTasks: unknown, topTask: unknown, kUser: unknown, idBase: unknown, chk: unknown): unknown {
  const hasTop = al_bool((!(topTask === null)));
  const rtOff = (al_truthy(hasTop) ? al_wrap((kUser + 1n)) : kUser);
  const cmodwRt = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
  const idRt = (idBase + ((rtOff + 3n) * 10000000n));
  const rtTask = cons(sym("rt-full"), [idRt, cmodwRt]);
  const tailTasks = (al_truthy(hasTop) ? [topTask, rtTask] : [rtTask]);
  const allList = xaAppendFast(userTasks, tailTasks);
  const resVec = (
    (chk === null)
      ? pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(allList))
      : (() => {
        const rv = pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(xaAppendFast(allList, [cons(sym("tychk"), chk)])));
        return xaAirVecFromLoop(rv, 0n, al_wrap((al_len(rv) - 1n)), null);
      })()
  );
  const jitNoteP = xaAirM4bJitNoteP(true, cmodp);
  const sst0 = xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : xaElfCodeOff()), null);
  const sst1a = xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304n, sst0);
  const sst1 = xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a);
  const rpos0 = head(sst1);
  const rpad0 = xaAlign16Pad(rpos0);
  const rpr = xaParMergeChunksRange(
    resVec,
    rtOff,
    al_wrap((rtOff + 1n)),
    cmodp,
    4194304n,
    al_wrap((rpos0 + rpad0)),
    nth(1n, sst1),
    xaPushNops(rpad0, nth(2n, sst1)),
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
  const cmod0d = head(rpr);
  const sst2 = tail(rpr);
  const rtJitCands = nth(11n, al_at(resVec, rtOff));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const rtData0 = xaAirM4bRtDataOpts(bcloRefs, null);
  const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
  const jitSyms = xaAirRtFilterDefinedSyms(rtJitCands, defLbls, null);
  const upos0 = head(sst2);
  const upad0 = xaAlign16Pad(upos0);
  const fpr = xaParMergeChunksRange(
    resVec,
    0n,
    kUser,
    cmod0d,
    4194304n,
    al_wrap((upos0 + upad0)),
    nth(1n, sst2),
    xaPushNops(upad0, nth(2n, sst2)),
    xaCmodXcmcold(cmod0d),
    xaCmodXcmsyms(cmod0d),
    xaCmodXcmsymord(cmod0d),
    xaCmodXcmstrs(cmod0d),
    xaCmodXcmstrord(cmod0d),
    xaCmodXcmbigs(cmod0d),
    xaCmodXcmbigord(cmod0d),
    xaCmodXcmquos(cmod0d),
    xaCmodXcmdata(cmod0d),
    true
  );
  const topCres = (al_truthy(hasTop) ? al_at(resVec, kUser) : null);
  const cmod1a = xaCmodUpd(head(fpr), _code, null);
  const cmod1b = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
  const cmod1 = xaCmodUpd(cmod1b, _id, (idBase + ((rtOff + 5n) * 10000000n)));
  const sst3 = tail(fpr);
  const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
  const ipr = head(iq);
  const modf = head(ipr);
  const sstf0 = tail(ipr);
  const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
  const rtdata = xaAirM4bRtDataOpts(bcloRefs, jitSyms);
  const udata = xaAirM4bUserDataQs(modf, tail(iq));
  return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
}

/**
 * Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
 * running a pending deferred type check `chk` inside the codegen wave.
 */
export function xaAirM4bFinishHmodPar(cmod0: unknown, topFn: unknown, prof: unknown, hfuncs: unknown, modData: unknown, chk: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const dk0 = xaAirH2lBuildDataKinds(modData, new Map());
  const hfuncs0 = (
    (al_truthy(xaAirM4bRmvAnyP(hfuncs)) && (!al_truthy(xaAirM4bAnyRawMvP(hfuncs))))
      ? xaAirW13bPromoteMod(hfuncs, dk0)
      : hfuncs
  );
  const wcr = xaAirWproofCertifyFnsOpt(hfuncs0, dk0);
  const dataKinds = tail(wcr);
  const kdCtx = xaAirOptKdCollectSeeds(head(wcr), modData);
  const ptw = (
    (al_truthy(xaCmodO2P(cmod0)) && (prof === null))
      ? xaAirPwfPtwParPrep(head(wcr), dataKinds, modData, fnLblMap0)
      : [head(wcr), null, null]
  );
  const regFns = ((nth(2n, ptw) === null) ? hfuncs0 : xaAppendFast(hfuncs0, nth(2n, ptw)));
  const fnLblMap1 = xaAirRegLiftedLamsLoop(regFns, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(regFns, fnLblMap1, topFn, cmod0);
  const fnLblMap = xaBeX64FpxLabelMap(fnLblMap1);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const cmodp = xaAirPreinternDataLoop(modData, cmod0b);
  const fSp = xaAirSplitTopFn(nth(0n, ptw), topFn, xaCmodXcmfuns(cmodp), null, null);
  const lSp = (
    (nth(1n, ptw) === null)
      ? cons(null, null)
      : xaAirSplitTopFn(nth(1n, ptw), topFn, xaCmodXcmfuns(cmodp), null, null)
  );
  const uHfns = ((head(lSp) === null) ? head(fSp) : xaAppendFast(head(fSp), xaAirPwfPtwTag(head(lSp), null)));
  const topHfns = ((tail(lSp) === null) ? tail(fSp) : xaAppendFast(tail(fSp), xaAirPwfPtwTag(tail(lSp), null)));
  const hjit = xaAirM4bHfuncsJitP(hfuncs0);
  const bcloTbl = (al_truthy(hjit) ? null : xaAirRtBcloTable());
  const cmodBclos0 = (al_truthy(hjit) ? null : xaAirM4bCmodBclosTbl(cmodp, bcloTbl));
  const preJitP = (al_truthy(hjit) ? hjit : xaAirM4bAnyFullRuntimeRefP(cmodBclos0));
  const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
  const id0 = xaCmodXcmid(cmodp);
  const nU = xaListLen(uHfns);
  const nchunks = xaAirChooseNchunks(nU, preJitP);
  const uWeighted = (
    al_truthy(xaSbHasP(xaAirWproofTblKey(), dataKinds))
      ? xaAirWeightHfnsLoop(uHfns, null)
      : xaAirWeightHfnsOrigLoop(uHfns, xaAirHfnWeightMap(hfuncs0, new Map()), null)
  );
  const uChunks = xaAirLptPartition(uWeighted, nchunks);
  const kUser = xaListLen(uChunks);
  const target = xaAirRaTargetX64();
  const ptwFacts = (
    (head(lSp) === null)
      ? null
      : cons(xaBeX64ComputeNogcFns(head(lSp)), xaBeX64ComputeNhrFns(head(lSp)))
  );
  const wopts = [preJitP, prof, bcloTbl, target, kdCtx, ptwFacts];
  if (al_truthy(preJitP)) {
    const uTasks = xaAirM4bMkHfnTasks(uChunks, 0n, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, sym("hfn"), null);
    const topTask = (
      (topHfns === null)
        ? null
        : cons(
          sym("hfn"),
          [(id0 + ((kUser + 1n) * 10000000n)), topHfns, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts]
        )
    );
    return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk);
  } else {
    const uTasks = xaAirM4bMkHfnTasks(uChunks, 0n, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, null, null);
    const hasTop = al_bool((!(topHfns === null)));
    const allTasks = xaAirListToVec(
      (
        al_truthy(hasTop)
          ? xaAppendFast(
            uTasks,
            [[(id0 + ((kUser + 1n) * 10000000n)), topHfns, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts]]
          )
          : uTasks
      )
    );
    const wave = xaAirM4bPmapFused(allTasks, sym("hfn"), chk, null);
    const rawVec = head(wave);
    const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
    const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, 0n);
    const unp = (
      (topRaw === null)
        ? unp0
        : (() => {
          const tUnp = xaAirM4bUnpackFusedLoop([topRaw], 0n, 1n, null, nth(1n, unp0), new Map(), null, new Map(), null, nth(4n, unp0));
          const tj = nth(1n, tUnp);
          const tb = (al_truthy(tj) ? null : xaAirM4bMergeBclos(nth(2n, tUnp), nth(2n, unp0)));
          const tr = (al_truthy(tj) ? null : xaAppendFast(nth(3n, tUnp), nth(3n, unp0)));
          return [nth(0n, unp0), tj, tb, tr, nth(4n, tUnp)];
        })()
    );
    const userResVec = nth(0n, unp);
    const topCres = ((topRaw === null) ? null : nth(0n, topRaw));
    const jitChunks = nth(1n, unp);
    const chunkBclos = nth(2n, unp);
    const uRefs = nth(3n, unp);
    const qsRoots = xaAirM4bQsRoots(nth(4n, unp));
    const mdBclos = (
      (al_truthy(jitChunks) || (modData === null))
        ? null
        : reverse(tail(xaAirRtScanSexpBclos(modData, bcloTbl, new Map(), null)))
    );
    const cmodBclos = (al_truthy(jitChunks) ? null : cmodBclos0);
    const bcloRefs0 = (
      al_truthy(jitChunks)
        ? null
        : xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos))
    );
    const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
    const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
    const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
    const s2 = xaAirM4bStage2RtPrepTbl(uRefs, cmodRt0, usesJitP, bcloRefs0, qsRoots, jitNoteP, null, true, bcloTbl);
    const cmod0d = nth(0n, s2);
    const sst2 = nth(1n, s2);
    const bcloRefs = nth(2n, s2);
    const jitSyms = nth(3n, s2);
    const pos0 = head(sst2);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst2));
    const fpr = xaParMergeChunksOpts(
      userResVec,
      0n,
      cmod0d,
      4194304n,
      pos0a,
      nth(1n, sst2),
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
      true
    );
    const cmod1a = xaCmodUpd(head(fpr), _code, null);
    const cmod1 = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
    const sst3 = tail(fpr);
    const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
    const ipr = head(iq);
    const modf = head(ipr);
    const sstf0 = tail(ipr);
    const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
    const bcloRefsF = (
      al_truthy(usesJitP)
        ? bcloRefs
        : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
    );
    const udata = xaAirM4bUserDataQs(modf, tail(iq));
    const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
    return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
  }
}

/** The candidates of `cands` the private screen picked (plan count >= 1). */
// local
function xaAirM4bInlinePrivateCands(names: unknown, cands: unknown, plan: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (((plan.get(head(names)) ?? null) > 0n)) {
    return xaAirM4bInlinePrivateCands(tail(names), cands, plan, mapPut(acc, head(names), (cands.get(head(names)) ?? null)));
  } else {
    return xaAirM4bInlinePrivateCands(tail(names), cands, plan, acc);
  }
}

/** The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them. */
// local
function xaAirM4bInlineShakeable(names: unknown, plan: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (((plan.get(head(names)) ?? null) >= 0n)) {
    return xaAirM4bInlineShakeable(tail(names), plan, mapPut(acc, head(names), true));
  } else {
    return xaAirM4bInlineShakeable(tail(names), plan, acc);
  }
}

/** True when a block of `bs` from `i` on is a loop header. */
// local
function xaAirM4bBlksLoopP(bs: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(bs, i)), "loop-header"))) {
    return true;
  } else {
    return xaAirM4bBlksLoopP(bs, al_wrap((i + 1n)), n);
  }
}

/**
 * AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
 * an inlined site leaves behind are merged or fall through after legalization).
 */
// local
function xaAirM4bFnInsts(fn: unknown): unknown {
  const bs = xaAirFnBlocks(fn);
  return xaAirOptHInlineCountInstsBlks(bs, 0n, al_len(bs), 0n);
}

/** Summed AIR-H instruction count of `fns`. */
// local
function xaAirM4bFnsInsts(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirM4bFnsInsts(tail(fns), al_wrap((acc + xaAirM4bFnInsts(head(fns)))));
  }
}

/**
 * One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
 * keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
 */
// local
function xaAirM4bThinPass(fns: unknown, tc: unknown, thin: unknown, loops: unknown, room: unknown, changed: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return [reverse(acc), room, changed];
  } else {
    const fn = head(fns);
    const bs = xaAirFnBlocks(fn);
    const take = (al_bool((room > 0n)) && al_eq(loops, xaAirM4bBlksLoopP(bs, 0n, al_len(bs))));
    const nf = (al_truthy(take) ? head(xaAirM4bInlineAirFns([fn], tc, thin, null)) : fn);
    const d = (al_eq(nf, fn) ? 0n : al_wrap((xaAirM4bFnInsts(nf) - xaAirM4bFnInsts(fn))));
    const ok = (al_bool((!(al_eq(nf, fn)))) && al_bool((d <= room)));
    return xaAirM4bThinPass(tail(fns), tc, thin, loops, (al_truthy(ok) ? al_wrap((room - d)) : room), (al_truthy(changed) ? changed : ok), cons((al_truthy(ok) ? nf : fn), acc));
  }
}

/**
 * Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
 * summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
 * mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
 * rewritten functions, or nil when nothing changed.
 */
// local
function xaAirM4bInlineThinPhase(fns: unknown, tc: unknown, thin: unknown, rtEst: unknown): unknown {
  if ((al_len(tc) === 0n)) {
    return null;
  } else {
    const room = al_wrap(al_div(al_wrap((6n * al_wrap((xaAirM4bFnsInsts(fns, 0n) + rtEst)))), 100n));
    const p1 = xaAirM4bThinPass(fns, tc, thin, true, room, null, null);
    const p2 = xaAirM4bThinPass(nth(0n, p1), tc, thin, null, nth(1n, p1), nth(2n, p1), null);
    if (al_truthy(nth(2n, p2))) {
      return nth(0n, p2);
    } else {
      return null;
    }
  }
}

/**
 * Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
 * unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
 */
// local
function xaAirM4bInlineApply(cmod: unknown, fns: unknown, pc: unknown, shk: unknown, kinds: unknown): unknown {
  const rw = ((al_len(pc) === 0n) ? fns : xaAirM4bInlineAirFns(fns, pc, new Map(), null));
  const shaken = xaAirM4bInlineShakeFns(rw, shk, xaAirM4bInlineLiveFns(rw, shk, new Map()), new Map(), null);
  return cons(
    xaCmodUpd(cmod, _funord, xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), tail(shaken), null)),
    xaAirOptHInlineM4bFns(head(shaken), kinds)
  );
}

/**
 * Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
 * their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
 * private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
 */
// local
function xaAirM4bInlinePhases(cmod: unknown, fns: unknown, ct: unknown, plan: unknown, kinds: unknown): unknown {
  const cands = head(ct);
  const thin = tail(ct);
  const rtEst = (al_truthy(xaAirM4bHfuncsJitP(fns)) ? 18000n : 6000n);
  const fnsT = xaAirM4bInlineThinPhase(fns, xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, new Map()), thin, rtEst);
  const thinOk = al_bool((!(fnsT === null)));
  const fns1 = (al_truthy(thinOk) ? fnsT : fns);
  const pc = xaAirM4bInlinePrivateCands(mapKeys(cands), cands, plan, new Map());
  const tshk = (al_truthy(thinOk) ? xaAirM4bInlineShakeable(mapKeys(thin), plan, new Map()) : new Map());
  const shk = xaAirM4bInlineShakeable(mapKeys(pc), plan, tshk);
  const base = xaAirM4bCountFnsInsts(fns1, 0n);
  const r = ((al_len(pc) === 0n) ? null : xaAirM4bInlineApply(cmod, fns1, pc, shk, kinds));
  const delta = ((r === null) ? 0n : al_wrap((xaAirM4bCountFnsInsts(tail(r), 0n) - base)));
  if (((!(r === null)) && ((delta <= 0n) || ((delta * 100n) <= al_wrap((base + rtEst)))))) {
    return r;
  } else if (al_truthy(thinOk)) {
    return xaAirM4bInlineApply(cmod, fnsT, new Map(), tshk, kinds);
  } else {
    return cons(cmod, xaAirOptHInlineM4bFns(fns, kinds));
  }
}

/**
 * Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
 * (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
 */
export function xaAirM4bO2InlineSinglePass(cmod: unknown, plan0: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const pk = xaAirM4bO2InlinePick(cmod, plan0, topFn);
  const finalCmod = nth(0n, pk);
  const finalFns = nth(1n, pk);
  const data = nth(2n, pk);
  if ((xaListLen(finalFns) >= 64n)) {
    return xaAirM4bFinishHmodPar(finalCmod, topFn, null, finalFns, data, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    return xaAirM4bFinishHmod(finalCmod, topFn, null, null, true, xaAirMkMod("module", data, finalFns, ["target-independent"]));
  }
}

/**
 * Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
 * both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
 */
export function xaAirM4bO2InlinePick(cmod: unknown, plan0: unknown, topFn: unknown): unknown {
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const plan = xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0);
  const defs = nth(1n, tail(sr));
  const pureClo = xaAirLCmodPureCloP(cmod, true);
  const hd = xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo);
  const fns = xaAirLTagModLocals(head(hd), cmod, topFn, null);
  const data = tail(hd);
  const kinds = xaAirOptHInlineBuildDataKinds(data, new Map());
  const ct = xaAirM4bInlineFinalCands(
    xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, xaAirLBuildFnMap(fns, new Map()), new Map()),
    plan
  );
  const picked = (
    (al_len(head(ct)) === 0n)
      ? cons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
      : xaAirM4bInlinePhases(cmod, fns, ct, plan, kinds)
  );
  return [head(picked), tail(picked), data];
}

/**
 * Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
 * it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
 * Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElf(cmod: unknown, prof: unknown): unknown {
  return xaCompileAirM4bCmodElfChk(cmod, prof, null);
}

/**
 * Single-pass `-O1` optimizer driver: lowers once, applies bounded tiny leaf `def-` inlining and closed-world in-place
 * `_rmv` unboxing + `raw-mv` promotion, and compiles once (parallel LPT codegen for >= 64 functions).
 */
export function xaAirM4bO1OptSinglePass(cmod: unknown, plan0: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const pk = xaAirM4bO1OptPick(cmod, plan0, topFn);
  const finalCmod = nth(0n, pk);
  const finalFns = nth(1n, pk);
  const data = nth(2n, pk);
  if ((xaListLen(finalFns) >= 64n)) {
    return xaAirM4bFinishHmodPar(finalCmod, topFn, null, finalFns, data, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    return xaAirM4bFinishHmod(finalCmod, topFn, null, null, true, xaAirMkMod("module", data, finalFns, ["target-independent"]));
  }
}

/**
 * Lower once and apply `-O1` strictly trap-free tiny leaf inlining (without shaking helpers or cloning generic local
 * wrappers) plus closed-world in-place `_rmv` `f64` slot unboxing and `raw-mv` promotion. Returns `(cmod fns data)`.
 */
export function xaAirM4bO1OptPick(cmod: unknown, plan0: unknown, topFn: unknown): unknown {
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const plan = ((al_len(plan0) === 0n) ? plan0 : xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0));
  const defs = nth(1n, tail(sr));
  const pureClo = xaAirLCmodPureCloP(cmod, true);
  const hd = xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo);
  const fns0 = xaAirLTagModLocals(head(hd), cmod, topFn, null);
  const data = tail(hd);
  const kinds = xaAirOptHInlineBuildDataKinds(data, new Map());
  const cands0 = (
    (al_len(plan) === 0n)
      ? new Map()
      : xaAirM4bInlineAirCandidates(fns0, plan, sigs, kinds, xaAirLBuildFnMap(fns0, new Map()), new Map())
  );
  const cp = (
    (al_len(cands0) === 0n)
      ? cons(new Map(), new Map())
      : xaAirM4bO1LeafCands(mapKeys(cands0), cands0, plan, new Map(), new Map())
  );
  const cands = head(cp);
  const micro = tail(cp);
  const fns1 = (
    (al_len(cands) === 0n)
      ? fns0
      : (() => {
        const thin = xaAirM4bNameSet(mapKeys(cands), new Map());
        const room = al_wrap(al_div(al_wrap((15n * al_wrap((xaAirM4bFnsInsts(fns0, 0n) + 200n)))), 1000n));
        const p1 = xaAirM4bThinPass(fns0, cands, thin, true, room, null, null);
        const p2 = (
          (al_len(micro) === 0n)
            ? p1
            : xaAirM4bThinPass(nth(0n, p1), micro, xaAirM4bNameSet(mapKeys(micro), new Map()), null, nth(1n, p1), nth(2n, p1), null)
        );
        if (al_truthy(nth(2n, p2))) {
          return xaAirM4bF64CleanChanged(fns0, nth(0n, p2), kinds, null);
        } else {
          return fns0;
        }
      })()
  );
  const fns1b = (
    (xaListLen(fns1) < 64n)
      ? xaAirOptHInlineLocalFns(fns1, mapPut(kinds, sym("keep-frames"), true))
      : fns1
  );
  const fns2 = xaAirIpaPlistMod(xaAirM4bO1UnboxRmvFns(fns1b, kinds), kinds);
  return [cmod, fns2, data];
}

/**
 * `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
 * the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
 * frontend has already checked the whole program against its grant, and every inlinee is capability-free
 * (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfChk(cmod: unknown, prof: unknown, chk: unknown): unknown {
  const o2 = xaCmodO2P(cmod);
  const canOpt = (
    al_bool((!al_truthy(xaCmodSandboxP(cmod)))) &&
    al_bool((!(al_truthy(xaAirM4bNoInlineP(cmod, prof)))))
  );
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod)) + xaListLen(xaCmodXcmtops(cmod))));
  const o1SmallP = (
    (!al_truthy(o2))
      ? (
        al_truthy(canOpt)
          ? (al_bool((nF0 < 64n)) && al_bool((!al_truthy(xaAirM4bPreJitP(cmod)))))
          : null
      )
      : null
  );
  const plan = ((al_truthy(o2) && al_truthy(canOpt)) ? xaAirM4bInlinePlan(cmod) : (al_truthy(o1SmallP) ? xaAirM4bO1InlinePlan(cmod) : new Map()));
  if ((al_truthy(o2) && (al_len(plan) > 0n))) {
    return xaAirM4bO2InlineSinglePass(cmod, plan, chk);
  } else if ((al_truthy(o1SmallP) && ((al_len(plan) > 0n) || al_truthy(xaAirM4bO1HasRmvP(cmod))))) {
    return xaAirM4bO1OptSinglePass(cmod, plan, chk);
  } else {
    return xaCompileAirM4bCmodElfPlan(cmod, prof, chk);
  }
}

/**
 * Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
 * pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
 * selects the sequential uninlined path; a `--caps` grant changes no code generation.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfPlan(cmod0: unknown, prof: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const sb = xaCmodSandboxP(cmod0);
  const noInl = xaAirM4bNoInlineP(cmod0, prof);
  const inlineP = (al_truthy(xaCmodO2P(cmod0)) ? (al_bool((noInl === null)) && al_bool((sb === null))) : null);
  const wpP = (
    (sb === null)
      ? (
        (nF0 >= 64n)
          ? al_or(
            xaAirWproofModuleProposalsP(cmod0),
            () => (
              al_truthy(xaCmodO2P(cmod0))
                ? ((prof === null) ? ((nF0 <= 2048n) ? xaAirPwfUtblPvecP(xaCmodUtbl(cmod0)) : null) : null)
                : null
            )
          )
          : null
      )
      : null
  );
  const parFusedP = (al_bool((sb === null)) && (al_bool((nF0 >= 64n)) && al_bool((wpP === null))));
  if (al_truthy(parFusedP)) {
    const sr = xaAirLScanCmod(cmod0, topFn, null);
    const fnLblMap0 = xaBeX64FpxLabelMap(xaAirAddScanDefLbls(sr, xaAirBuildFnLblMap(cmod0, topFn)));
    if (al_truthy(xaAirErrP(sr))) {
      throw new Error(tail(sr));
    } else {
      const fnSigs = nth(0n, tail(sr));
      const dSp = xaAirSplitTopDefs(nth(1n, tail(sr)), topFn, null, null);
      const defs = head(dSp);
      const topDefs = tail(dSp);
      const preJitP = xaAirM4bPreJitP(cmod0);
      const cmodp = xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0));
      const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
      const id0 = xaCmodXcmid(cmodp);
      const bcloTbl = (al_truthy(preJitP) ? null : xaAirRtBcloTable());
      const target = xaAirRaTargetX64();
      const pureClo = xaAirLCmodPureCloP(cmod0, true);
      const nchunks = xaAirChooseNchunks(xaListLen(defs), preJitP);
      const o1ParP = (
        al_bool((!al_truthy(xaCmodO2P(cmod0)))) &&
        (al_bool((sb === null)) && (al_bool((noInl === null)) && al_bool((!al_truthy(preJitP)))))
      );
      const o1Prep = (
        al_truthy(o1ParP)
          ? xaAirM4bO1ParPrep(cmod0, fnSigs, defs, topDefs, topFn, pureClo, nchunks)
          : null
      );
      const uChunks = (
        (o1Prep === null)
          ? xaAirLptPartition(xaAirWeightDefsLoop(defs, null), nchunks)
          : nth(0n, o1Prep)
      );
      const hasRc = ((!(o1Prep === null)) ? nth(1n, o1Prep) : null);
      const o1StdCtx = (
        ((!(o1Prep === null)) && (al_len(nth(2n, o1Prep)) > 0n))
          ? [nth(2n, o1Prep), nth(3n, o1Prep), nth(4n, o1Prep), null, null]
          : null
      );
      const o1RmvCtx = (
        al_truthy(hasRc)
          ? [nth(2n, o1Prep), nth(3n, o1Prep), nth(4n, o1Prep), true, nth(5n, o1Prep)]
          : null
      );
      const wopts = (
        (o1StdCtx === null)
          ? [preJitP, prof, inlineP, pureClo, bcloTbl, target]
          : [preJitP, prof, inlineP, pureClo, bcloTbl, target, o1StdCtx]
      );
      const woptsRc = ((o1RmvCtx === null) ? wopts : [preJitP, prof, inlineP, pureClo, bcloTbl, target, o1RmvCtx]);
      const kUser = xaListLen(uChunks);
      if (al_truthy(preJitP)) {
        const uTasks = xaAirM4bMkDefTasks(uChunks, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, sym("def"), null);
        const topTask = (
          (topDefs === null)
            ? null
            : cons(
              sym("def"),
              [
                kUser,
                (id0 + ((kUser + 1n) * 10000000n)),
                ((kUser + 1n) * 1000000n),
                topDefs,
                cmodw,
                fnSigs,
                fnLblMap0,
                topFn,
                wopts
              ]
            )
        );
        return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk);
      } else {
        const uTasks = (
          al_truthy(hasRc)
            ? cons(
              [0n, (id0 + 10000000n), 1000000n, head(uChunks), cmodw, fnSigs, fnLblMap0, topFn, woptsRc],
              xaAirM4bMkDefTasks(tail(uChunks), 1n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, null, null)
            )
            : xaAirM4bMkDefTasks(uChunks, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, null, null)
        );
        const hasTop = al_bool((!(topDefs === null)));
        const allTasks = xaAirListToVec(
          (
            al_truthy(hasTop)
              ? xaAppendFast(
                uTasks,
                [
                  [
                    kUser,
                    (id0 + ((kUser + 1n) * 10000000n)),
                    ((kUser + 1n) * 1000000n),
                    topDefs,
                    cmodw,
                    fnSigs,
                    fnLblMap0,
                    topFn,
                    wopts
                  ]
                ]
              )
              : uTasks
          )
        );
        const wave = xaAirM4bPmapFused(allTasks, sym("def"), chk, null);
        const rawVec = head(wave);
        const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
        const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, 0n);
        const unp = (
          (topRaw === null)
            ? unp0
            : (() => {
              const tUnp = xaAirM4bUnpackFusedLoop([topRaw], 0n, 1n, null, nth(1n, unp0), new Map(), null, new Map(), null, nth(4n, unp0));
              const tj = nth(1n, tUnp);
              const tb = (al_truthy(tj) ? null : xaAirM4bMergeBclos(nth(2n, tUnp), nth(2n, unp0)));
              const tr = (al_truthy(tj) ? null : xaAppendFast(nth(3n, tUnp), nth(3n, unp0)));
              return [nth(0n, unp0), tj, tb, tr, nth(4n, tUnp)];
            })()
        );
        const userResVec = nth(0n, unp);
        const topCres = ((topRaw === null) ? null : nth(0n, topRaw));
        const jitChunks = nth(1n, unp);
        const chunkBclos = nth(2n, unp);
        const uRefs = nth(3n, unp);
        const qsRoots = xaAirM4bQsRoots(nth(4n, unp));
        const cmodBclos = (al_truthy(jitChunks) ? null : xaAirM4bCmodBclosTbl(cmodp, bcloTbl));
        const bcloRefs0 = (al_truthy(jitChunks) ? null : xaAirM4bMergeBclos(chunkBclos, cmodBclos));
        const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
        const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
        const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
        const s2 = xaAirM4bStage2RtPrepTbl(uRefs, cmodRt0, usesJitP, bcloRefs0, qsRoots, jitNoteP, null, true, bcloTbl);
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const jitSyms = nth(3n, s2);
        const pos0 = head(sst2);
        const pad0 = xaAlign16Pad(pos0);
        const pos0a = al_wrap((pos0 + pad0));
        const acc0a = xaPushNops(pad0, nth(2n, sst2));
        const fpr = xaParMergeChunksOpts(
          userResVec,
          0n,
          cmod0d,
          4194304n,
          pos0a,
          nth(1n, sst2),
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
          true
        );
        const cmod1a = xaCmodUpd(head(fpr), _code, null);
        const cmod1 = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
        const sst3 = tail(fpr);
        const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
        const ipr = head(iq);
        const modf = head(ipr);
        const sstf0 = tail(ipr);
        const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
        const bcloRefsF = (
          al_truthy(usesJitP)
            ? bcloRefs
            : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
        );
        const udata = xaAirM4bUserDataQs(modf, tail(iq));
        const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
        return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
      }
    }
  } else if (al_truthy(wpP)) {
    return xaAirM4bWproofRoute(cmod0, topFn, prof, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod);
  }
}

/** Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data. */
export function xaAirM4bFinishHmod(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown): unknown {
  return xaAirM4bFinishHmodIr(cmod0, topFn, prof, inlineP, noInl, hmod, null);
}

/** Verify the fully optimized module before emission and request post-RA checks for every user function. */
export function xaAirM4bFinishHmodIr(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown, verifyIr: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const hfuncs1 = (
    al_truthy(inlineP)
      ? xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, new Map()))
      : hfuncs0
  );
  const hmod1 = (
    al_truthy(inlineP)
      ? xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod))
      : hmod
  );
  const lmod0 = xaAirOptCompileHmodOpts(null, hmod1, (al_truthy(inlineP) ? inlineP : noInl));
  const lfuncs0 = xaAirModFuncs(lmod0);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs0, fnLblMap, topFn, cmod0));
  const lmod = (
    (prof === null)
      ? lmod0
      : xaAirMkMod(
        xaAirModName(lmod0),
        xaAirModData(lmod0),
        xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, null),
        xaAirModAttrs(lmod0)
      )
  );
  const _verify = (al_truthy(verifyIr) ? xaAirM4bVerifyUser(lmod) : true);
  const bcloTbl = xaAirRtBcloTable();
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmod0b);
  const s2 = xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, bcloTbl);
  const cmod0d = nth(0n, s2);
  const sst2 = nth(1n, s2);
  const bcloRefs = nth(2n, s2);
  const jitSyms = nth(3n, s2);
  const ipr = (
    al_truthy(verifyIr)
      ? xaAirM4bStage3Verified(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
      : xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
  );
  const modf = head(ipr);
  const sstf = tail(ipr);
  const bcloRefsF = (
    al_truthy(usesJitP)
      ? bcloRefs
      : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
  );
  const udata = xaBuildUserDataPooled(modf);
  const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
  return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
}

/**
 * Emit checked functions and top-level initialization in the same order as the stock ELF path.
 * Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
 */
// local
function xaAirM4bStage3VerifiedIrs(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const split = xaAirSplitTopFn(funcs, topFn, xaCmodXcmfuns(cmod), null, null);
  const tgt = xaAirRaTargetX64();
  const user = xaObjX64CompileFnsTdIr(head(split), fnLblMap, dataMap, cmod, tgt, null, true, null);
  const top = xaObjX64CompileFnsTdIr(tail(split), fnLblMap, dataMap, head(user), tgt, null, true, null);
  const init = xaAirM4bCompileInitProgram(head(top), topFn, xaAirStreamIrs(tail(user), sst));
  return [head(init), xaAirStreamIrs(tail(top), tail(init)), xaAppendFast(tail(user), tail(top)), head(top)];
}

// local
function xaAirM4bStage3Verified(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const r = xaAirM4bStage3VerifiedIrs(funcs, fnLblMap, dataMap, cmod, topFn, sst);
  return cons(nth(0n, r), nth(1n, r));
}

/** A distinct native ELF entry prevents older compilers from silently accepting a verified build request. */
/** @caps (!jit !io !fs-ro !try) */
export function xaCompileAirElfVerified(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, a64: unknown, dbg: unknown): unknown {
  if ((xaCliVerifyIrP() === null)) {
    throw new Error("Missing --verify-ir for the verified ELF entry");
  } else if ((al_truthy(a64) && al_truthy(dbg))) {
    return xaCompileAirA64ElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg);
  } else if (al_truthy(a64)) {
    return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
  } else if (al_truthy(dbg)) {
    return xaCompileAirM4bElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg);
  } else {
    return xaCompileAirM4bElfFullProf(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
  }
}

/** Default-option M4b build (no profiling, contracts, or tracing). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, capsStr, shk, null, pure, o2, null, null);
}

/** Compile forms into a packed shaken M4b AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfPacked(forms: unknown): unknown {
  return xaCompileAirM4bElfFull(forms, "all", true, true, null);
}

/** Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfO2(forms: unknown): unknown {
  return xaCompileAirM4bElfFull(forms, "all", true, true, true);
}

/** Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfContracts(forms: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, "all", true, null, true, null, true, null);
}

/** `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfContractsO2(forms: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, "all", true, null, true, true, true, null);
}

/**
 * Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
 * (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfEval(forms: unknown): unknown {
  const tcMode = (al_truthy(xaCliNoTypecheckP()) ? true : (al_truthy(xaCliStrictTypesP()) ? sym("strict") : null));
  return xaCompileAirM4bCmodElf(xaAirPrepCmodCore(forms, "all", true, null, true, null, null, null, true, tcMode, null, true, null), null);
}

/** Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElf(forms: unknown): unknown {
  const packed = xaCompileAirM4bElfPacked(forms);
  return xaChunksToHexSafe(tail(packed));
}

/**
 * Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
 * no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
 */
export function xaDaemonPrefix(): unknown {
  return null;
}

/**
 * Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
 * prefix is unused).
 */
/** @caps (!jit !io !try) */
export function xaDaemonCompile(forms: unknown, _pfx: unknown): unknown {
  return xaCompileAirM4bElfPacked(forms);
}

/** Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`. */
// local
function xaM4bImgStubs(pairs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const nm = head(head(pairs));
    const va = xaLblGetVal(nm, tbl);
    return xaM4bImgStubs(tail(pairs), tbl, (numberp(va) ? cons([nm, sym("stub"), va, null], acc) : acc));
  }
}

/** Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table. */
// local
function xaM4bImgRts(rnames: unknown, fpre: unknown, tbl: unknown, codeEndVa: unknown, seen: unknown, acc: unknown): unknown {
  if ((rnames === null)) {
    return acc;
  } else {
    const nm = head(rnames);
    const va = xaLblGetVal(nm, tbl);
    if ((numberp(va) && (va >= 4194496n) && (va < codeEndVa) && (!seen.has(nm)))) {
      return xaM4bImgRts(tail(rnames), fpre, tbl, codeEndVa, mapPut(seen, nm, true), cons([nm, sym("rt"), va, al_bool((!(xaSbGetVal(nm, fpre) === null)))], acc));
    } else {
      return xaM4bImgRts(tail(rnames), fpre, tbl, codeEndVa, seen, acc);
    }
  }
}

/** Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`. */
// local
function xaM4bImgUsers(lfuncs: unknown, fnLblMap: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((lfuncs === null)) {
    return acc;
  } else {
    const nm = xaAirFnName(head(lfuncs));
    const ent = (fnLblMap.get(nm) ?? null);
    const lbl = (pairp(ent) ? head(ent) : null);
    const va = (stringp(lbl) ? xaLblGetVal(lbl, tbl) : null);
    if ((numberp(va) && (!seen.has(lbl)))) {
      return xaM4bImgUsers(tail(lfuncs), fnLblMap, tbl, mapPut(seen, lbl, true), cons([lbl, sym("user"), va, nm], acc));
    } else {
      return xaM4bImgUsers(tail(lfuncs), fnLblMap, tbl, seen, acc);
    }
  }
}

/** Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`. */
// local
function xaM4bImgCollectItems(trampIr: unknown, stubIr: unknown, rtKeptMap: unknown, lfuncs: unknown, fnLblMap: unknown, fpre: unknown, tbl: unknown, codeEndVa: unknown): unknown {
  const s0 = xaM4bIrTopLabels(trampIr, sym("stub"), new Map(), null);
  const s1 = xaM4bIrTopLabels(stubIr, sym("stub"), head(s0), tail(s0));
  const s2 = (
    numberp(xaLblGetVal("xa_init_program", tbl))
      ? cons(cons("xa_init_program", sym("stub")), tail(s1))
      : tail(s1)
  );
  const seen1 = mapPut(head(s1), "xa_init_program", true);
  const a0 = xaM4bImgStubs(s2, tbl, null);
  const rnames = ((rtKeptMap === null) ? null : mapKeys(rtKeptMap));
  const a1 = xaM4bImgRts(rnames, fpre, tbl, codeEndVa, seen1, a0);
  return xaM4bImgUsers(lfuncs, fnLblMap, tbl, seen1, a1);
}

/**
 * Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
 * AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
 */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirM4bImageTo(forms: unknown, elfPath: unknown, dumpPath: unknown, o2: unknown): unknown {
  const cmod0 = xaXaoCmodFpContract(xaAirPrepCmodOpts(forms, "all", true, null, true, o2, null, null, true));
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const modData = xaAirModData(hmod);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
  const _verify = xaAirM4bVerifyUser(lmod);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const bcloTbl = xaAirRtBcloTable();
  const index = xaCompTmplIndex(xaAirM4bTmplTexts());
  const uRefs = xaAirRtShakeScanModFns(lfuncs, null);
  const qRoots = xaAirM4bModInitRoots(lfuncs, modData);
  const raw = xaAirM4bSelectRtRawPrep(uRefs, cmod0b, null, bcloRefs0, qRoots, bcloTbl, index, null, true);
  const cliMainP = xaAirM4bMainExportP(cmod0b);
  const trampIr = xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, nth(4n, raw), uRefs, bcloRefs0));
  const stubIr = xaAirM4bNonjitStubsIr(nth(4n, raw));
  const sst1a = xaStreamAddIr(trampIr, 4194304n, xaStreamNew(xaElfCodeOff(), null));
  const sst1 = ((stubIr === null) ? sst1a : xaStreamAddIr(stubIr, 4194304n, sst1a));
  const rpr = xaAirParLowerCompileRt(
    nth(1n, raw),
    "x86-64",
    nth(2n, raw),
    bcloTbl,
    nth(0n, raw),
    nth(3n, raw),
    null,
    cmod0b,
    sst1,
    index
  );
  const sst2a = nth(1n, rpr);
  const sst2 = [head(sst2a), xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1n, sst2a)), nth(2n, sst2a)];
  const bcloRefs = (
    pairp(nth(5n, raw))
      ? xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2n, rpr), head(nth(5n, raw))))
      : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), nth(0n, raw), null, bcloTbl))
  );
  const ipr3 = xaAirM4bStage3VerifiedIrs(lfuncs, fnLblMap, dataMap, nth(0n, rpr), topFn, sst2);
  const modf = nth(0n, ipr3);
  const sstf = nth(1n, ipr3);
  const userIrs = nth(2n, ipr3);
  const preInit = nth(3n, ipr3);
  const initQuos = reverse(xaCmodXcmquos(preInit));
  const initArgs = [
    xaCmodXcmid(preInit),
    topFn,
    al_bool((!(xaCmodXcmtops(preInit) === null))),
    reverse(xaCmodXcmsymord(preInit)),
    reverse(xaCmodXcmbigord(preInit)),
    ((initQuos === null) ? null : reverse(xaCmodXcmstrord(preInit))),
    initQuos
  ];
  const jtblM = xaM4bJtblsToMap(
    xaDumpAirMirExtractJtbls(xaCmodXcmdata(modf), null, null, new Map(), null),
    new Map()
  );
  const bcloRefsF = xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf));
  const udata = xaBuildUserDataPooled(modf);
  const rtdata = xaAirM4bRtDataForLive(bcloRefsF, null, null, sstf, udata);
  const bsssize = 0n;
  const parts = xaStreamFinishElfParts(sstf, rtdata, udata, bsssize, null);
  const elfBytes = xaChunksToBytes(tail(al_at(parts, 0n)));
  const _welf = xaObjWriteFile(elfPath, elfBytes);
  const tbl3 = al_at(parts, 1n);
  const fpre = xaBeX64FpxUserTable();
  const rawItems = xaM4bImgCollectItems(trampIr, stubIr, nth(4n, raw), lfuncs, fnLblMap, fpre, tbl3, al_wrap((4194304n + al_at(parts, 2n))));
  const coreRoots = xaAirRtCompactCoreRoots();
  const errRoots = xaAirM4bTmplErrRoots(coreRoots, null);
  const ctx = [
    sym("rt-air-ctx"),
    elfBytes,
    tbl3,
    al_at(parts, 2n),
    al_at(parts, 3n),
    al_at(parts, 4n),
    al_at(parts, 5n),
    bcloRefsF,
    null,
    rtdata,
    udata,
    bsssize,
    rawItems,
    coreRoots,
    errRoots,
    null,
    nth(2n, sstf),
    userIrs,
    initArgs
  ];
  const smir = xaM4bFmtUserMirIrs(userIrs, lfuncs, fnLblMap, jtblM, xaCmodXcmdata(modf), cons("(\n", null));
  const dump = xaCat5(
    xaCat5(
      "(",
      xaBeX64MirDumpRoot(),
      (al_truthy(o2) ? " \"air-m4b-o2\"" : " \"air-m4b\""),
      "\n",
      xaAirPrintMod(hmod)
    ),
    "\n",
    xaAirPrintMod(lmod),
    "\n",
    xaCat3(smir, xaBeX64MirDumpRtAir(ctx), ")\n")
  );
  writeFile(dumpPath, dump);
  return "OK";
}

