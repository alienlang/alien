// [Alien pure view (ts) | 39 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard. */
export function xaBeWasmVecReadyP(): unknown {
  return null;
}

/** Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation. */
// local
function xaBeWasmFmaHelper(f32p: unknown, subP: unknown): unknown {
  if (al_truthy(subP)) {
    if (al_truthy(f32p)) {
      return "rt_fmsub_soft_f32";
    } else {
      return "rt_fmsub_soft_f64";
    }
  } else if (al_truthy(f32p)) {
    return "rt_fma_soft_f32";
  } else {
    return "rt_fma_soft_f64";
  }
}

/** Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change. */
export function xaBeWasmEmitFma(ins: unknown, subP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const f32p = al_equal(xaBeWasmTyname(xaAirVDstType(d)), "f32");
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const r = xaBeWasmOps(xaAirInstArgs(ins), [vt, vt, vt], fx, mc, acc);
  const a = xaObjWasmCall(xaBeWasmFidx(xaBeWasmFmaHelper(f32p, subP), tail(r)), head(r));
  return cons(xaBeWasmSet(xaAirVDstName(d), vt, fx, a), tail(r));
}

/** Map both FP16 shapes to the same exact bit-conversion ABI. */
// local
function xaBeWasmF16Helper(widenP: unknown): unknown {
  if (al_truthy(widenP)) {
    return "rt_f16_to_f32";
  } else {
    return "rt_f32_to_f16";
  }
}

/** Convert a raw half word or a binary32 value without routing through binary64. */
export function xaBeWasmEmitF16(ins: unknown, widenP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmOp(head(xaAirInstArgs(ins)), (al_truthy(widenP) ? 126n : 125n), null, fx, mc, acc);
  const a = xaObjWasmCall(xaBeWasmFidx(xaBeWasmF16Helper(widenP), tail(r)), head(r));
  return cons(xaBeWasmSet(d, (al_truthy(widenP) ? 125n : 126n), fx, a), tail(r));
}

/** Push one native-width lane without promoting f32 or altering its bit pattern. */
// local
function xaBeWasmLane(op: unknown, code: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(op, 123n, null, fx, mc, acc);
  return cons(xaObjWasmSimdLane(code, k, head(r)), tail(r));
}

/** Rebuild a fused float vector by applying the exact scalar helper independently to each lane. */
// local
function xaBeWasmVfmaLanes(args: unknown, f32p: unknown, k: unknown, n: unknown, callIdx: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const code = (al_truthy(f32p) ? 31n : 33n);
    const ra = xaBeWasmLane(nth(0n, args), code, k, fx, mc, acc);
    const rb = xaBeWasmLane(nth(1n, args), code, k, fx, tail(ra), head(ra));
    const rc = xaBeWasmLane(nth(2n, args), code, k, fx, tail(rb), head(rb));
    const a = xaObjWasmSimdLane((al_truthy(f32p) ? 32n : 34n), k, xaObjWasmCall(callIdx, head(rc)));
    return xaBeWasmVfmaLanes(args, f32p, al_wrap((k + 1n)), n, callIdx, fx, tail(rc), a);
  }
}

/** Lower integer v.fma lanes as a wrapping product and wrapping sum. */
// local
function xaBeWasmVfmaInt(args: unknown, ety: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const a = nth(0n, args);
  const b = nth(1n, args);
  const r0 = (
    al_equal(ety, "i8")
      ? xaBeWasmEmitVI8mul(a, b, fx, mc, acc)
      : xaBeWasmVpush2(a, b, xaBeWasmVbinCode("v.mul", ety), fx, mc, acc)
  );
  const r1 = xaBeWasmOp(nth(2n, args), 123n, null, fx, tail(r0), head(r0));
  return cons(xaObjWasmSimd(xaBeWasmVbinCode("v.add", ety), head(r1)), tail(r1));
}

/** Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma. */
export function xaBeWasmEmitVfma(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = xaAirVDstName(head(xaAirInstDsts(ins)));
  const vi = xaBeWasmVinfo(xaBeWasmVopTy(head(args), fx));
  const ety = head(vi);
  const r = (
    al_truthy(xaBeWasmVflP(ety))
      ? (() => {
        const f32p = al_equal(ety, "f32");
        const idx = xaBeWasmFidx(xaBeWasmFmaHelper(f32p, null), mc);
        const r0 = xaBeWasmOp(head(args), 123n, null, fx, mc, acc);
        return xaBeWasmVfmaLanes(args, f32p, 0n, nth(1n, vi), idx, fx, tail(r0), head(r0));
      })()
      : xaBeWasmVfmaInt(args, ety, fx, mc, acc)
  );
  return cons(xaBeWasmSet(d, 123n, fx, head(r)), tail(r));
}

/** Widen four unsigned half-word patterns from the selected half of the source vector. */
// local
function xaBeWasmVf16Widen(src: unknown, base: unknown, k: unknown, idx: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= 4n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmLane(src, 25n, al_wrap((base + k)), fx, mc, acc);
    const a = xaObjWasmSimdLane(32n, k, xaObjWasmCall(idx, cons(173n, head(r))));
    return xaBeWasmVf16Widen(src, base, al_wrap((k + 1n)), idx, fx, tail(r), a);
  }
}

/** Round four binary32 lanes and insert the returned half words at the given result offset. */
// local
function xaBeWasmVf16Narrow(src: unknown, base: unknown, k: unknown, idx: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= 4n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmLane(src, 31n, k, fx, mc, acc);
    const a = xaObjWasmSimdLane(26n, al_wrap((base + k)), cons(167n, xaObjWasmCall(idx, head(r))));
    return xaBeWasmVf16Narrow(src, base, al_wrap((k + 1n)), idx, fx, tail(r), a);
  }
}

/** Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch. */
export function xaBeWasmEmitVf16(ins: unknown, widenP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = xaAirVDstName(head(xaAirInstDsts(ins)));
  const idx = xaBeWasmFidx(xaBeWasmF16Helper(widenP), mc);
  const a0 = xaObjWasmSimdBytes(12n, xaBeWasmVconstRep(0n, 8n, 2n, null), acc);
  const r = (
    al_truthy(widenP)
      ? xaBeWasmVf16Widen(head(args), al_wrap((4n * xaAirVOpArg1(nth(1n, args)))), 0n, idx, fx, mc, a0)
      : (() => {
        const lo = xaBeWasmVf16Narrow(head(args), 0n, 0n, idx, fx, mc, a0);
        return xaBeWasmVf16Narrow(nth(1n, args), 4n, 0n, idx, fx, tail(lo), head(lo));
      })()
  );
  return cons(xaBeWasmSet(d, 123n, fx, head(r)), tail(r));
}

/** Push a signed byte dot's four pair sums from the selected half of both inputs. */
// local
function xaBeWasmSdotByteHalf(a: unknown, b: unknown, extend: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const ra = xaBeWasmOp(a, 123n, null, fx, mc, acc);
  const rb = xaBeWasmOp(b, 123n, null, fx, tail(ra), xaObjWasmSimd(extend, head(ra)));
  return cons(xaObjWasmSimd(186n, xaObjWasmSimd(extend, head(rb))), tail(rb));
}

/** Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals. */
// local
function xaBeWasmSdotByteShuffle(a: unknown, b: unknown, mask: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const lo = xaBeWasmSdotByteHalf(a, b, 135n, fx, mc, acc);
  const hi = xaBeWasmSdotByteHalf(a, b, 136n, fx, tail(lo), head(lo));
  return cons(xaObjWasmSimdBytes(13n, mask, head(hi)), tail(hi));
}

/** Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition. */
export function xaBeWasmEmitVsdot(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const a = nth(1n, args);
  const b = nth(2n, args);
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const ety = head(xaBeWasmVinfo(xaBeWasmVopTy(a, fx)));
  const r0 = xaBeWasmOp(head(args), 123n, null, fx, mc, acc);
  const r = (
    al_equal(ety, "i16")
      ? xaBeWasmVpush2(a, b, 186n, fx, tail(r0), head(r0))
      : (() => {
        const ev = xaBeWasmSdotByteShuffle(a, b, [0n, 1n, 2n, 3n, 8n, 9n, 10n, 11n, 16n, 17n, 18n, 19n, 24n, 25n, 26n, 27n], fx, tail(r0), head(r0));
        const od = xaBeWasmSdotByteShuffle(a, b, [4n, 5n, 6n, 7n, 12n, 13n, 14n, 15n, 20n, 21n, 22n, 23n, 28n, 29n, 30n, 31n], fx, tail(ev), head(ev));
        return cons(xaObjWasmSimd(174n, head(od)), tail(od));
      })()
  );
  return cons(xaBeWasmSet(d0, 123n, fx, xaObjWasmSimd(174n, head(r))), tail(r));
}

/** Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub. */
export function xaBeWasmSdotFixtureBytes(src: unknown): unknown {
  const parsed = xaAirParseStr(src);
  const m = (al_truthy(xaAirErrP(parsed)) ? (() => { throw new Error(tail(parsed)); })() : tail(parsed));
  const ok = xaAirVerifyModOpts(m, true);
  const fns = (
    al_truthy(head(ok))
      ? xaAirModFuncs(m)
      : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, ok), "")); })()
  );
  const infos = mapPut(mapPut(mapPut(new Map(), "rt_wasm_oob_trap", [0n]), "rt_wasm_stack_trap", [0n]), "__wasm_chk16_off", [2n]);
  const mc = mapPut(mapPut(new Map(), "nogc", new Map()), "fns", infos);
  const chk = nth(1n, xaBeWasmStubBody("__wasm_chk16_off", mc));
  return xaObjWasmEmit(
    [
      cons(sym("types"), [[null, [126n]], [null, null], [[126n, 126n], [127n]]]),
      cons(sym("imports"), [["host", "trap", 1n], ["host", "unused", 1n]]),
      cons(sym("funcs"), [[2n, null, reverse(chk)], xaBeWasmSimdFn(head(fns), 0n, 0n, mc)]),
      cons(sym("memory"), [19n, 19n]),
      cons(sym("globals"), xaBeWasmGlobals(1245184n, 0n, 0n, mc)),
      cons(sym("exports"), [["check", 0n, 3n], ["memory", 2n, 0n]])
    ]
  );
}

/** Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks. */
// local
/** @caps (!io !try !jit) */
function xaBeWasmFpxFixtureBytes(src: unknown): unknown {
  const parsed = xaAirParseStr(src);
  const raw = (al_truthy(xaAirErrP(parsed)) ? (() => { throw new Error(tail(parsed)); })() : tail(parsed));
  const verified = xaAirM4bRequireVerified(xaAirVerifyModOpts(raw, true));
  const td = xaTgtLookup("wasm32-unknown-unknown");
  const p = xaObjPrepLmod(
    [
      [sym("extern-c"), sym("dummy"), "dummy", null, sym("->"), sym("i64")],
      [sym("def"), sym("noop"), null, sym("!ffi"), [sym("dummy")]]
    ],
    td,
    null,
    "",
    null,
    null,
    "all",
    true,
    null,
    null,
    null,
    null
  );
  const prepared = nth(1n, p);
  const m = xaAirMkMod(
    "fixture",
    xaAirModData(prepared),
    xaAppendFast(xaAirModFuncs(raw), xaAirModFuncs(prepared)),
    cons("privileged", xaAirModAttrs(prepared))
  );
  return xaBeWasmCompileMod(
    nth(0n, p),
    m,
    nth(2n, p),
    nth(3n, p),
    nth(4n, p),
    null,
    "",
    null,
    nth(6n, p),
    td,
    65536n
  );
}

/** Write the signed-dot encoding fixture or a full-runtime FP regression fixture. */
/** @caps (!io !fs !try !jit) */
export function xaBeWasmSdotFixtureCli(): unknown {
  const args = xaObjCliAfterDd(sysArgv());
  const src = readFile(head(args));
  xaObjWriteFile(
    nth(1n, args),
    (al_truthy(nth(2n, args)) ? xaBeWasmFpxFixtureBytes(src) : xaBeWasmSdotFixtureBytes(src))
  );
  return 0n;
}

/**
 * Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
 * The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
 * owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
 * Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
 */
export function xaBeWasmMemPlan(imagePages: unknown, wasi: unknown, imports: unknown, mc: unknown): unknown {
  const rawMax = xaBeWasmO(mc, "max-pages");
  const maxPages = (numberp(rawMax) ? rawMax : xaBeWasmMaxPages());
  const _mchk = (
    ((maxPages < 1n) || (maxPages > 65536n))
      ? (() => { throw new Error(("xa-be-wasm: invalid max-pages " + al_str(maxPages) + " (expected 1..65536)")); })()
      : true
  );
  const impMem = al_bool((!(xaBeWasmO(mc, "import-memory") === null)));
  const _ichk = (
    (al_truthy(impMem) && al_truthy(wasi))
      ? (() => { throw new Error("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)"); })()
      : true
  );
  const _cchk = (
    (al_truthy(impMem) && al_truthy(xaBeWasmEnvImportP(imports, "memory")))
      ? (() => { throw new Error(("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol " + "\"memory\" also imports env.memory (rename the extern-c symbol)")); })()
      : true
  );
  const rawMin = xaBeWasmO(mc, "min-pages");
  const minPages = (numberp(rawMin) ? rawMin : ((maxPages < 128n) ? maxPages : 128n));
  const _nchk = (
    ((minPages < 1n) || (minPages > maxPages))
      ? (() => { throw new Error(("xa-be-wasm: min-pages (" + al_str(minPages) + ") exceeds max-pages (" + al_str(maxPages) + ")")); })()
      : true
  );
  const initPages = ((imagePages > minPages) ? imagePages : minPages);
  const needPages = al_wrap((imagePages + xaBeWasmInitHeapPages(mc)));
  if ((imagePages >= maxPages)) {
    throw new Error(("xa-be-wasm: static image (" + al_str(imagePages) + " pages) meets or exceeds wasm32 memory maximum (" + al_str(maxPages) + " pages)"));
  } else if ((needPages > maxPages)) {
    throw new Error(("xa-be-wasm: wasm32 memory maximum (" + al_str(maxPages) + " pages) cannot hold the static image (" + al_str(imagePages) + " pages) plus the runtime startup heap; it needs at least " + al_str(needPages) + " pages"));
  } else {
    return [initPages, maxPages, impMem];
  }
}

/**
 * Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
 * nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
 */
export function xaBeWasmInitHeapPages(mc: unknown): unknown {
  const nb = xaBeWasmMg(mc, "nursery");
  return al_div(al_wrap((al_wrap(((numberp(nb) ? nb : 4194304n) + 135168n)) + 65535n)), 65536n);
}

/** True when an import entry of `imps` (`(module field ...)`) is `env.<field>`. */
export function xaBeWasmEnvImportP(imps: unknown, field: unknown): unknown {
  if ((imps === null)) {
    return null;
  } else if ((al_equal(nth(0n, head(imps)), "env") && al_equal(nth(1n, head(imps)), field))) {
    return true;
  } else {
    return xaBeWasmEnvImportP(tail(imps), field);
  }
}

/**
 * Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`) and
 * data-label placeholders (`a32`/`a64`), returning `(cons targets refs)`.
 */
export function xaBeWasmScanRecBody(xs: unknown, oobFidx: unknown, tgs: unknown, refs: unknown): unknown {
  if ((xs === null)) {
    return cons(tgs, refs);
  } else if (pairp(head(xs))) {
    const h = head(head(xs));
    if ((al_eq(h, sym("a32")) || al_eq(h, sym("a64")))) {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, tgs, cons(nth(1n, head(xs)), refs));
    } else if (al_eq(h, sym("tbr"))) {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, cons(oobFidx, tgs), refs);
    } else {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, tgs, refs);
    }
  } else if (((head(xs) === 16n) || (head(xs) === 18n) || (head(xs) === 210n))) {
    const r = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    return xaBeWasmScanRecBody(tail(r), oobFidx, cons(head(r), tgs), refs);
  } else {
    return xaBeWasmScanRecBody(head(xaObjWasmPpCopyImm(head(xs), tail(xs), null)), oobFidx, tgs, refs);
  }
}

/** Scan all pre-finished records starting at index `idx`, building `(cons callmap refmap)`. */
export function xaBeWasmScanRecs(recs: unknown, idx: unknown, oobFidx: unknown, cmap: unknown, rmap: unknown): unknown {
  if ((recs === null)) {
    return cons(cmap, rmap);
  } else {
    const sr = xaBeWasmScanRecBody(reverse(nth(4n, head(recs))), oobFidx, null, null);
    return xaBeWasmScanRecs(tail(recs), al_wrap((idx + 1n)), oobFidx, mapPut(cmap, idx, head(sr)), mapPut(rmap, idx, tail(sr)));
  }
}

/** First non-label opcode in a forward data block, or -1 if none. */
// local
function xaBeWasmBlkFirstOp(ins: unknown): unknown {
  if ((ins === null)) {
    return -1n;
  } else if ((head(head(ins)) === 0n)) {
    return xaBeWasmBlkFirstOp(tail(ins));
  } else {
    return head(head(ins));
  }
}

/** Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads. */
// local
function xaBeWasmFinalizeBlk(alRev: unknown, bodyRev: unknown): unknown {
  const body = reverse(bodyRev);
  const fop = xaBeWasmBlkFirstOp(body);
  if (pairp(alRev)) {
    return xaAppendFast(reverse(alRev), body);
  } else if (((fop === 46n) || (fop === 47n) || (fop === 49n))) {
    return cons([50n], body);
  } else {
    return body;
  }
}

/** True when reversed block body `body` contains any data payload op (anything other than label/align8/align16). */
// local
function xaBeWasmBodyHasPayloadP(body: unknown): unknown {
  if ((body === null)) {
    return null;
  } else {
    const op = head(head(body));
    if (((op === 0n) || (op === 50n) || (op === 51n))) {
      return xaBeWasmBodyHasPayloadP(tail(body));
    } else {
      return true;
    }
  }
}

/**
 * Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
 * Fails closed if any data payload appears without a preceding label.
 */
export function xaBeWasmSplitDataBlocks(ins: unknown, al: unknown, lbls: unknown, body: unknown, inRoots: unknown, acc: unknown): unknown {
  if ((ins === null)) {
    if ((pairp(body) && (lbls === null))) {
      throw new Error("xa-be-wasm-split-data-blocks: unlabeled data item");
    } else {
      return reverse((pairp(lbls) ? cons([lbls, xaBeWasmFinalizeBlk(al, body)], acc) : acc));
    }
  } else {
    const x = head(ins);
    const op = head(x);
    if (al_truthy(inRoots)) {
      const lbls1 = ((op === 0n) ? cons(nth(1n, x), lbls) : lbls);
      const body1 = cons(x, body);
      if (((op === 0n) && al_equal(nth(1n, x), "rt_static_roots_end"))) {
        return xaBeWasmSplitDataBlocks(tail(ins), null, null, null, null, cons([lbls1, xaBeWasmFinalizeBlk(al, body1)], acc));
      } else {
        return xaBeWasmSplitDataBlocks(tail(ins), al, lbls1, body1, true, acc);
      }
    } else if (((op === 50n) || (op === 51n))) {
      if (al_truthy(xaBeWasmBodyHasPayloadP(body))) {
        if ((lbls === null)) {
          throw new Error("xa-be-wasm-split-data-blocks: unlabeled data item");
        } else {
          return xaBeWasmSplitDataBlocks(tail(ins), [x], null, null, null, cons([lbls, xaBeWasmFinalizeBlk(al, body)], acc));
        }
      } else if (pairp(body)) {
        return xaBeWasmSplitDataBlocks(tail(ins), al, lbls, cons(x, body), null, acc);
      } else {
        return xaBeWasmSplitDataBlocks(tail(ins), cons(x, al), lbls, body, null, acc);
      }
    } else if ((op === 0n)) {
      const nm = nth(1n, x);
      if (al_equal(nm, "rt_static_roots_start")) {
        if ((pairp(body) && (lbls === null))) {
          throw new Error("xa-be-wasm-split-data-blocks: unlabeled data item");
        } else {
          const acc1 = (pairp(lbls) ? cons([lbls, xaBeWasmFinalizeBlk(al, body)], acc) : acc);
          return xaBeWasmSplitDataBlocks(tail(ins), (pairp(body) ? null : al), [nm], [x], true, acc1);
        }
      } else if (al_truthy(xaBeWasmBodyHasPayloadP(body))) {
        if ((lbls === null)) {
          throw new Error("xa-be-wasm-split-data-blocks: unlabeled data item");
        } else {
          return xaBeWasmSplitDataBlocks(tail(ins), null, [nm], [x], null, cons([lbls, xaBeWasmFinalizeBlk(al, body)], acc));
        }
      } else {
        return xaBeWasmSplitDataBlocks(tail(ins), al, cons(nm, lbls), cons(x, body), null, acc);
      }
    } else if ((lbls === null)) {
      throw new Error(("xa-be-wasm-split-data-blocks: unlabeled data item op " + al_str(op)));
    } else {
      return xaBeWasmSplitDataBlocks(tail(ins), al, lbls, cons(x, body), null, acc);
    }
  }
}

/** True when any label in `lbls` is present in `ref`. */
// local
function xaBeWasmBlkLiveP(lbls: unknown, ref: unknown): unknown {
  if ((lbls === null)) {
    return null;
  } else if ((!((ref.get(head(lbls)) ?? null) === null))) {
    return true;
  } else {
    return xaBeWasmBlkLiveP(tail(lbls), ref);
  }
}

/** Collect quad-label references from every block in `blks` that is currently live in `ref`. */
// local
function xaBeWasmFilterBlksRefs(blks: unknown, ref: unknown): unknown {
  if ((blks === null)) {
    return ref;
  } else {
    const b = head(blks);
    return xaBeWasmFilterBlksRefs(tail(blks), (al_truthy(xaBeWasmBlkLiveP(head(b), ref)) ? xaBeWasmCollectDataRefs(nth(1n, b), ref) : ref));
  }
}

/** Flatten instructions of all live blocks in `blks` in original emission order. */
export function xaBeWasmFlattenLiveBlks(blks: unknown, ref: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else {
    const b = head(blks);
    return xaBeWasmFlattenLiveBlks(tail(blks), ref, (al_truthy(xaBeWasmBlkLiveP(head(b), ref)) ? xaRevPrepend(nth(1n, b), acc) : acc));
  }
}

/** Insert every string in `xs` into label-set map `m`. */
// local
function xaBeWasmPutLbls(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xaBeWasmPutLbls(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Add all data-label references of reachable function indices `ks` from `rmap` into `ref`. */
// local
function xaBeWasmAddFidxRefs(ks: unknown, rmap: unknown, ref: unknown): unknown {
  if ((ks === null)) {
    return ref;
  } else {
    return xaBeWasmAddFidxRefs(tail(ks), rmap, xaBeWasmPutLbls((rmap.get(head(ks)) ?? null), ref));
  }
}

/** Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`. */
// local
function xaBeWasmDataFix(mod: unknown, funord: unknown, strord: unknown, rtBlks: unknown, rawBlks: unknown, ref: unknown): unknown {
  const ref1 = xaBeWasmFilterBlksRefs(rtBlks, ref);
  const ref2 = xaBeWasmFilterBlksRefs(rawBlks, ref1);
  const usedClos = xaBeWasmUsedFnclos(funord, mod, ref2, null);
  const usedStrs = xaBeWasmUsedStrs(strord, mod, ref2, null);
  const ref3 = xaBeWasmCollectDataRefs(xaNormInsts(reverse(xaEmitDataFnclos(usedClos, mod, null))), ref2);
  const ref4 = xaBeWasmCollectDataRefs(xaNormInsts(reverse(xaEmitDataStrs(usedStrs, mod, null))), ref3);
  if ((al_len(ref4) > al_len(ref))) {
    return xaBeWasmDataFix(mod, funord, strord, rtBlks, rawBlks, ref4);
  } else {
    return [ref4, usedStrs, usedClos];
  }
}

/** Scan closure-thunk bodies for any newly reached code labels in `ks`, collecting new call targets and data refs. */
// local
function xaBeWasmScanCodeThunks(ks: unknown, mc3: unknown, oobFidx: unknown, seenTh: unknown, tgs: unknown, refs: unknown): unknown {
  if ((ks === null)) {
    return [seenTh, tgs, refs];
  } else {
    const fnm = xaBeWasmCodeLblName(head(ks), mc3);
    if (((fnm === null) || (!((seenTh.get(fnm) ?? null) === null)))) {
      return xaBeWasmScanCodeThunks(tail(ks), mc3, oobFidx, seenTh, tgs, refs);
    } else {
      const sr = xaBeWasmScanRecBody(reverse(xaBeWasmThunkBody(fnm, mc3)), oobFidx, tgs, refs);
      return xaBeWasmScanCodeThunks(tail(ks), mc3, oobFidx, mapPut(seenTh, fnm, true), head(sr), tail(sr));
    }
  }
}

/** Scan pre-allocated dynamic-closure thunks in `ord` for initial call targets and data refs. */
// local
function xaBeWasmScanDynThunks(ord: unknown, mc3: unknown, oobFidx: unknown, seenTh: unknown, tgs: unknown, refs: unknown): unknown {
  if ((ord === null)) {
    return [seenTh, tgs, refs];
  } else {
    const fnm = head(ord);
    if ((!((seenTh.get(fnm) ?? null) === null))) {
      return xaBeWasmScanDynThunks(tail(ord), mc3, oobFidx, seenTh, tgs, refs);
    } else {
      const sr = xaBeWasmScanRecBody(reverse(xaBeWasmThunkBody(fnm, mc3)), oobFidx, tgs, refs);
      return xaBeWasmScanDynThunks(tail(ord), mc3, oobFidx, mapPut(seenTh, fnm, true), head(sr), tail(sr));
    }
  }
}

/** Filter `tgs` to function indices not yet present in `seen`. */
// local
function xaBeWasmUnseenTgs(tgs: unknown, seen: unknown, acc: unknown): unknown {
  if ((tgs === null)) {
    return acc;
  } else if ((!((seen.get(head(tgs)) ?? null) === null))) {
    return xaBeWasmUnseenTgs(tail(tgs), seen, acc);
  } else {
    return xaBeWasmUnseenTgs(tail(tgs), seen, cons(head(tgs), acc));
  }
}

/** Iterate joint function + data + closure-thunk reachability to a fixed point. */
// local
function xaBeWasmJointLoop(roots: unknown, seen: unknown, seenTh: unknown, ref: unknown, cmap: unknown, rmap: unknown, mod: unknown, funord: unknown, strord: unknown, rtBlks: unknown, rawBlks: unknown, mc3: unknown, oobFidx: unknown): unknown {
  const seen1 = xaObjWasmPpReach(roots, cmap, seen);
  const ref1 = xaBeWasmAddFidxRefs(mapKeys(seen1), rmap, ref);
  const df = xaBeWasmDataFix(mod, funord, strord, rtBlks, rawBlks, ref1);
  const ref2 = nth(0n, df);
  const tr = xaBeWasmScanCodeThunks(mapKeys(ref2), mc3, oobFidx, seenTh, null, null);
  const seenTh2 = nth(0n, tr);
  const newTgs = xaBeWasmUnseenTgs(nth(1n, tr), seen1, null);
  const ref3 = xaBeWasmPutLbls(nth(2n, tr), ref2);
  if ((pairp(newTgs) || (al_len(ref3) > al_len(ref2)))) {
    return xaBeWasmJointLoop(newTgs, seen1, seenTh2, ref3, cmap, rmap, mod, funord, strord, rtBlks, rawBlks, mc3, oobFidx);
  } else {
    return [seen1, ref3, nth(1n, df), nth(2n, df)];
  }
}

/**
 * Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
 * Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
 */
export function xaBeWasmLayoutDataShaken(preRecs: unknown, nimp: unknown, exportFidxs: unknown, bcloRefs: unknown, mc3: unknown): unknown {
  const mod = (mc3.get("cmod") ?? null);
  const oobFidx = xaBeWasmFidx("rt_wasm_oob_trap", mc3);
  const sr = xaBeWasmScanRecs(preRecs, nimp, oobFidx, new Map(), new Map());
  const dt = xaBeWasmScanDynThunks((mc3.get("thunk-ord") ?? null), mc3, oobFidx, new Map(), exportFidxs, null);
  const rtBlks = xaBeWasmSplitDataBlocks(xaNormInsts(xaBeWasmRtData(bcloRefs)), null, null, null, null, null);
  const owndata = xaBeWasmOwnData();
  const rbigs = reverse(xaCmodXcmbigord(mod));
  const rsyms = reverse(xaCmodXcmsymord(mod));
  const d7 = (() => {
    const __th_1 = xaAsm(null, label("xa_user_globals_start"), label("xa_const_globals_start"));
    const __th_2 = xaEmitDataBigslots(rbigs, mod, __th_1);
    const __th_3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, __th_2);
    const __th_4 = xaEmitDataSymslots(rsyms, mod, __th_3);
    const __th_5 = xaAsmLbl("xa_const_globals_end", __th_4);
    const __th_6 = xaAsmLbl("xa_mut_globals_start", __th_5);
    const __th_7 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, __th_6);
    const __th_8 = xaAsmLbl("xa_mut_globals_end", __th_7);
    const __th_9 = xaAsmLbl("xa_user_globals_end", __th_8);
    const __th_10 = xaEmitDataSymstrs(rsyms, mod, __th_9);
    return xaEmitDataBigstrs(rbigs, mod, __th_10);
  })();
  const tailRev = (() => {
    const __th_1 = xaAsm(null, label("xa_exports_table"));
    const __th_2 = xaEmitDataExportsBody(xaExportNamesFor(mod), mod, __th_1);
    const __th_3 = xaEmitExportsTermOnto(__th_2);
    return xaEmitDataProfTable(mod, __th_3);
  })();
  const rawBlks = xaBeWasmSplitDataBlocks(xaNormInsts(xaAirPoolRawData(xaCmodXcmdata(mod))), null, null, null, null, null);
  const baseRef = (() => {
    const __th_1 = mapPut(mapPut(mapPut(new Map(), "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
    const __th_2 = xaBeWasmPutLbls(nth(2n, dt), __th_1);
    const __th_3 = xaBeWasmCollectDataRefs(owndata, __th_2);
    const __th_4 = xaBeWasmCollectDataRefs(xaNormInsts(reverse(d7)), __th_3);
    return xaBeWasmCollectDataRefs(xaNormInsts(reverse(tailRev)), __th_4);
  })();
  const jf = xaBeWasmJointLoop(nth(1n, dt), new Map(), nth(0n, dt), baseRef, head(sr), tail(sr), mod, xaCmodXcmfunord(mod), reverse(xaCmodXcmstrord(mod)), rtBlks, rawBlks, mc3, oobFidx);
  const liveSeen = nth(0n, jf);
  const refFinal = nth(1n, jf);
  const rtdata = xaBeWasmFlattenLiveBlks(rtBlks, refFinal, null);
  const rawKept = xaBeWasmFlattenLiveBlks(rawBlks, refFinal, null);
  const udata = (() => {
    const __th_1 = d7;
    const __th_2 = xaEmitDataStrs(nth(2n, jf), mod, __th_1);
    const __th_3 = xaRevPrepend(rawKept, __th_2);
    const __th_4 = xaEmitDataFnclos(nth(3n, jf), mod, __th_3);
    const __th_5 = xaRevPrepend(reverse(tailRev), __th_4);
    const __th_6 = reverse(__th_5);
    return xaNormInsts(__th_6);
  })();
  const dataAll = xaAppendFast(rtdata, xaAppendFast(udata, owndata));
  const base = xaBeWasmDataBase(mc3);
  const p1 = xaBeWasmDataPass1(dataAll, base, new Map());
  const ffiBase = xaBeWasmAlign(head(p1), 65536n);
  const ffiLimit = (ffiBase + xaBeWasmFfiSize(mc3));
  const mmapBase = ffiLimit;
  const amap = (() => {
    const __th_1 = tail(p1);
    const __th_2 = xaBeWasmMput("rt_wasm_scratch_cells", xaBeWasmScratch(mc3), __th_1);
    const __th_3 = xaBeWasmMput("rt_wasm_mmap_base", mmapBase, __th_2);
    const __th_4 = xaBeWasmMput("rt_wasm_ffi_base", ffiBase, __th_3);
    return xaBeWasmMput("rt_wasm_ffi_limit", ffiLimit, __th_4);
  })();
  const p2 = xaBeWasmDataPass2(dataAll, base, amap, mc3, null);
  const segs = xaBeWasmSegments(reverse(head(p2)), base);
  return [segs, amap, ffiBase, ffiLimit, mmapBase, tail(p2), liveSeen];
}

/** Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs. */
export function xaBeWasmFinishFuncsLive(recs: unknown, idx: unknown, thunkBase: unknown, liveSeen: unknown, amap: unknown, mc: unknown, acc: unknown, names: unknown): unknown {
  if ((recs === null)) {
    return [reverse(acc), mc, reverse(names)];
  } else {
    const r = head(recs);
    if (((idx < thunkBase) && ((liveSeen.get(idx) ?? null) === null))) {
      return xaBeWasmFinishFuncsLive(tail(recs), al_wrap((idx + 1n)), thunkBase, liveSeen, amap, mc, cons([0n, null, null, null, null], acc), cons(nth(0n, r), names));
    } else {
      const tr = xaBeWasmTypeIdx(nth(1n, r), nth(2n, r), mc);
      const pp = xaObjWasmPpBody(
        xaBeWasmResolveBody(nth(4n, r), amap, null),
        xaObjWasmLen(nth(1n, r)),
        nth(3n, r),
        nth(2n, r),
        xaBeWasmFidx("rt_wasm_oob_trap", mc)
      );
      return xaBeWasmFinishFuncsLive(tail(recs), al_wrap((idx + 1n)), thunkBase, liveSeen, amap, tail(tr), cons([head(tr), nth(2n, pp), nth(0n, pp), nth(1n, pp), nth(3n, pp)], acc), cons(nth(0n, r), names));
    }
  }
}

