// [Alien pure view (ts) | 172 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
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
 * Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
 * data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
 */
export function xaBeWasmScanRecBody(xs: unknown, oobFidx: unknown, tgs: unknown, refs: unknown, tns: unknown): unknown {
  if ((xs === null)) {
    return [tgs, refs, tns];
  } else if (pairp(head(xs))) {
    const h = head(head(xs));
    if ((al_eq(h, sym("a32")) || al_eq(h, sym("a64")))) {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, tgs, cons(nth(1n, head(xs)), refs), tns);
    } else if (al_eq(h, sym("tslot"))) {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, tgs, refs, cons(nth(1n, head(xs)), tns));
    } else if (al_eq(h, sym("tbr"))) {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, cons(oobFidx, tgs), refs, tns);
    } else {
      return xaBeWasmScanRecBody(tail(xs), oobFidx, tgs, refs, tns);
    }
  } else if (((head(xs) === 16n) || (head(xs) === 18n) || (head(xs) === 210n))) {
    const r = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    return xaBeWasmScanRecBody(tail(r), oobFidx, cons(head(r), tgs), refs, tns);
  } else {
    return xaBeWasmScanRecBody(head(xaObjWasmPpCopyImm(head(xs), tail(xs), null)), oobFidx, tgs, refs, tns);
  }
}

/** Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`. */
export function xaBeWasmScanRecs(recs: unknown, idx: unknown, oobFidx: unknown, cmap: unknown, rmap: unknown, tmap: unknown): unknown {
  if ((recs === null)) {
    return [cmap, rmap, tmap];
  } else {
    const sr = xaBeWasmScanRecBody(reverse(nth(4n, head(recs))), oobFidx, null, null, null);
    return xaBeWasmScanRecs(tail(recs), al_wrap((idx + 1n)), oobFidx, mapPut(cmap, idx, nth(0n, sr)), mapPut(rmap, idx, nth(1n, sr)), mapPut(tmap, idx, nth(2n, sr)));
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

/** Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`. */
// local
function xaBeWasmAddFidxThunks(ks: unknown, tmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaBeWasmAddFidxThunks(tail(ks), tmap, xaRevPrepend((tmap.get(head(ks)) ?? null), acc));
  }
}

/** Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`. */
// local
function xaBeWasmScanThunksList(fnms: unknown, mc3: unknown, oobFidx: unknown, seenTh: unknown, ordRev: unknown, tgs: unknown, refs: unknown): unknown {
  if ((fnms === null)) {
    return [seenTh, ordRev, tgs, refs];
  } else {
    const fnm = head(fnms);
    if (((fnm === null) || (!((seenTh.get(fnm) ?? null) === null)))) {
      return xaBeWasmScanThunksList(tail(fnms), mc3, oobFidx, seenTh, ordRev, tgs, refs);
    } else {
      const sr = xaBeWasmScanRecBody(reverse(xaBeWasmThunkBody(fnm, mc3)), oobFidx, tgs, refs, null);
      return xaBeWasmScanThunksList(xaAppendFast(nth(2n, sr), tail(fnms)), mc3, oobFidx, mapPut(seenTh, fnm, true), cons(fnm, ordRev), nth(0n, sr), nth(1n, sr));
    }
  }
}

/** Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`. */
// local
function xaBeWasmCodeLblsToFnms(ks: unknown, mc3: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const fnm = xaBeWasmCodeLblName(head(ks), mc3);
    return xaBeWasmCodeLblsToFnms(tail(ks), mc3, ((fnm === null) ? acc : cons(fnm, acc)));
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

/** Iterate joint function + data + lazy closure-thunk reachability to a fixed point. */
// local
function xaBeWasmJointLoop(roots: unknown, seen: unknown, seenTh: unknown, ordRev: unknown, ref: unknown, cmap: unknown, rmap: unknown, tmap: unknown, mod: unknown, funord: unknown, strord: unknown, rtBlks: unknown, rawBlks: unknown, mc3: unknown, oobFidx: unknown): unknown {
  const seen1 = xaObjWasmPpReach(roots, cmap, seen);
  const ks = mapKeys(seen1);
  const ref1 = xaBeWasmAddFidxRefs(ks, rmap, ref);
  const df = xaBeWasmDataFix(mod, funord, strord, rtBlks, rawBlks, ref1);
  const ref2 = nth(0n, df);
  const thCands = xaBeWasmCodeLblsToFnms(mapKeys(ref2), mc3, xaBeWasmAddFidxThunks(ks, tmap, null));
  const tr = xaBeWasmScanThunksList(thCands, mc3, oobFidx, seenTh, ordRev, null, null);
  const seenTh2 = nth(0n, tr);
  const ordRev2 = nth(1n, tr);
  const newTgs = xaBeWasmUnseenTgs(nth(2n, tr), seen1, null);
  const ref3 = xaBeWasmPutLbls(nth(3n, tr), ref2);
  if ((pairp(newTgs) || (al_len(ref3) > al_len(ref2)) || (al_len(seenTh2) > al_len(seenTh)))) {
    return xaBeWasmJointLoop(newTgs, seen1, seenTh2, ordRev2, ref3, cmap, rmap, tmap, mod, funord, strord, rtBlks, rawBlks, mc3, oobFidx);
  } else {
    return [seen1, ref3, nth(1n, df), nth(2n, df), reverse(ordRev2)];
  }
}

/** Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks. */
// local
function xaBeWasmAllocThunks(fnms: unknown, mc: unknown): unknown {
  if ((fnms === null)) {
    return mc;
  } else {
    return xaBeWasmAllocThunks(tail(fnms), tail(xaBeWasmThunkSlot(head(fnms), mc)));
  }
}

/** Filter public export names to functions whose static closure label is already live in `ref-final`. */
// local
function xaBeWasmFilterLiveExports(names: unknown, mod: unknown, refFinal: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const clbl = xaCloLblOf(head(frec), fname, mod);
    return xaBeWasmFilterLiveExports(tail(names), mod, refFinal, ((!((refFinal.get(clbl) ?? null) === null)) ? cons(fname, acc) : acc));
  }
}

/** Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run. */
// local
function xaBeWasmEmitZeroSlots(ents: unknown, pfx: unknown, mod: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return acc;
  } else {
    return xaBeWasmEmitZeroSlots(tail(ents), pfx, mod, xaAsm(acc, label(xaObjSym(pfx, head(head(ents)), mod)), quadData(0n)));
  }
}

/** Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops. */
// local
function xaBeWasmEmitPackedBlob(ents: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return acc;
  } else {
    const s = tail(head(ents));
    const n = al_len(s);
    const b0 = (n & 255n);
    const b1 = ((n >> 8n) & 255n);
    const b2 = ((n >> 16n) & 255n);
    const b3 = ((n >> 24n) & 255n);
    const hdr = bytesConcat([bytesByte(b0), bytesByte(b1), bytesByte(b2), bytesByte(b3)]);
    return xaBeWasmEmitPackedBlob(tail(ents), cons([48n, s], cons([48n, hdr], acc)));
  }
}

/** Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, and mutable globals. */
// local
function xaBeWasmBuildD7(mod: unknown, lbigs: unknown, lquos: unknown, lsyms: unknown): unknown {
  const d0 = (() => {
    const __th_1 = xaAsm(null, label("xa_user_globals_start"), label("xa_const_globals_start"));
    const __th_2 = xaAsmLbl("xa_wasm_big_slots_start", __th_1);
    const __th_3 = xaBeWasmEmitZeroSlots(lbigs, "xbig_", mod, __th_2);
    const __th_4 = xaBeWasmEmitZeroSlots(lquos, "xq_", mod, __th_3);
    const __th_5 = xaAsmLbl("xa_wasm_sym_slots_start", __th_4);
    const __th_6 = xaBeWasmEmitZeroSlots(lsyms, "xsym_", mod, __th_5);
    const __th_7 = xaAsmLbl("xa_const_globals_end", __th_6);
    const __th_8 = xaAsmLbl("xa_mut_globals_start", __th_7);
    const __th_9 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, __th_8);
    const __th_10 = xaAsmLbl("xa_mut_globals_end", __th_9);
    return xaAsmLbl("xa_user_globals_end", __th_10);
  })();
  const d1 = (
    (lsyms === null)
      ? d0
      : cons([50n], xaBeWasmEmitPackedBlob(lsyms, xaAsm(d0, label("xa_wasm_sym_blob"))))
  );
  const d2 = (
    (lbigs === null)
      ? d1
      : cons([50n], xaBeWasmEmitPackedBlob(lbigs, xaAsm(d1, label("xa_wasm_big_blob"))))
  );
  return d2;
}

/** Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`. */
// local
function xaBeWasmBuildTailRev(mod: unknown, refFinal: unknown): unknown {
  const t0 = (
    ((refFinal.get("xa_exports_table") ?? null) === null)
      ? null
      : (() => {
        const __th_1 = xaAsm(null, label("xa_exports_table"));
        const __th_2 = xaEmitDataExportsBody(
          xaBeWasmFilterLiveExports(xaExportNamesFor(mod), mod, refFinal, null),
          mod,
          __th_1
        );
        return xaEmitExportsTermOnto(__th_2);
      })()
  );
  if (((refFinal.get("xa_prof_table") ?? null) === null)) {
    return t0;
  } else {
    return xaEmitDataProfTable(mod, t0);
  }
}

/**
 * Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
 * Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
 */
export function xaBeWasmLayoutDataShaken(preRecs: unknown, nimp: unknown, exportFidxs: unknown, bcloRefs: unknown, mc3: unknown): unknown {
  const mod = (mc3.get("cmod") ?? null);
  const oobFidx = xaBeWasmFidx("rt_wasm_oob_trap", mc3);
  const sr = xaBeWasmScanRecs(preRecs, nimp, oobFidx, new Map(), new Map(), new Map());
  const rtBlks = xaBeWasmSplitDataBlocks(xaNormInsts(xaBeWasmRtData(bcloRefs)), null, null, null, null, null);
  const owndata = xaBeWasmOwnData();
  const d7 = xaBeWasmBuildD7(mod, (mc3.get("live-bigs") ?? null), (mc3.get("live-quos") ?? null), (mc3.get("live-syms") ?? null));
  const rawBlks = xaBeWasmSplitDataBlocks(xaNormInsts(xaAirPoolRawData(xaCmodXcmdata(mod))), null, null, null, null, null);
  const baseRef = (() => {
    const __th_1 = mapPut(mapPut(mapPut(new Map(), "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
    const __th_2 = xaBeWasmCollectDataRefs(owndata, __th_1);
    return xaBeWasmCollectDataRefs(xaNormInsts(reverse(d7)), __th_2);
  })();
  const jf = xaBeWasmJointLoop(exportFidxs, new Map(), new Map(), null, baseRef, nth(0n, sr), nth(1n, sr), nth(2n, sr), mod, xaCmodXcmfunord(mod), reverse(xaCmodXcmstrord(mod)), rtBlks, rawBlks, mc3, oobFidx);
  const liveSeen = nth(0n, jf);
  const refFinal = nth(1n, jf);
  const mc3b = xaBeWasmAllocThunks(nth(4n, jf), mc3);
  const tailRev = xaBeWasmBuildTailRev(mod, refFinal);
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
  const base = xaBeWasmDataBase(mc3b);
  const p1 = xaBeWasmDataPass1(dataAll, base, new Map());
  const ffiBase = xaBeWasmAlign(head(p1), 65536n);
  const ffiLimit = (ffiBase + xaBeWasmFfiSize(mc3b));
  const mmapBase = ffiLimit;
  const amap = (() => {
    const __th_1 = tail(p1);
    const __th_2 = xaBeWasmMput("rt_wasm_scratch_cells", xaBeWasmScratch(mc3b), __th_1);
    const __th_3 = xaBeWasmMput("rt_wasm_mmap_base", mmapBase, __th_2);
    const __th_4 = xaBeWasmMput("rt_wasm_ffi_base", ffiBase, __th_3);
    return xaBeWasmMput("rt_wasm_ffi_limit", ffiLimit, __th_4);
  })();
  const p2 = xaBeWasmDataPass2(dataAll, base, amap, mc3b, null);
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
      const np = xaObjWasmLen(nth(1n, r));
      const res0 = xaBeWasmResolveBody(nth(4n, r), amap, (mc.get("thunks") ?? null), null);
      const res1 = xaBeWasmPeepSetget(res0, np);
      const pp = xaObjWasmPpBody(res1, np, nth(3n, r), nth(2n, r), xaBeWasmFidx("rt_wasm_oob_trap", mc));
      return xaBeWasmFinishFuncsLive(tail(recs), al_wrap((idx + 1n)), thunkBase, liveSeen, amap, tail(tr), cons([head(tr), nth(2n, pp), nth(0n, pp), nth(1n, pp), nth(3n, pp)], acc), cons(nth(0n, r), names));
    }
  }
}

/** Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name. */
// local
function xaBeWasmUfnLblRev(flm: unknown, ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const nm = head(ks);
    const h = (flm.get(nm) ?? null);
    if ((h === null)) {
      return xaBeWasmUfnLblRev(flm, tail(ks), m);
    } else {
      const m1 = (stringp(nth(0n, h)) ? mapPut(m, nth(0n, h), nm) : m);
      const m2 = (stringp(nth(1n, h)) ? mapPut(m1, nth(1n, h), nm) : m1);
      return xaBeWasmUfnLblRev(flm, tail(ks), m2);
    }
  }
}

/** Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil. */
// local
function xaBeWasmUfnResolve(s: unknown, ufnSet: unknown, lblRev: unknown): unknown {
  if ((!stringp(s))) {
    return null;
  } else if ((!((ufnSet.get(s) ?? null) === null))) {
    return s;
  } else {
    const hit = (lblRev.get(s) ?? null);
    if ((stringp(hit) && (!((ufnSet.get(hit) ?? null) === null)))) {
      return hit;
    } else {
      return null;
    }
  }
}

/** Collect user function names referenced by instructions `i..n-1` of a block. */
// local
function xaBeWasmUfnScanInsts(insts: unknown, i: unknown, n: unknown, ufnSet: unknown, lblRev: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const cand = ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "h.clo.new")) ? xaAirVCalleeName(args) : (al_equal(op, "l.sym.addr") ? al_str(xaAirVOpArg1(head(args))) : null));
    const hit = ((cand === null) ? null : xaBeWasmUfnResolve(cand, ufnSet, lblRev));
    return xaBeWasmUfnScanInsts(insts, al_wrap((i + 1n)), n, ufnSet, lblRev, ((hit === null) ? acc : cons(hit, acc)));
  }
}

/** Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators). */
// local
function xaBeWasmUfnScanBlks(blks: unknown, bi: unknown, nb: unknown, ufnSet: unknown, lblRev: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return acc;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const a1 = xaBeWasmUfnScanInsts(insts, 0n, xaAirVNinsts(insts), ufnSet, lblRev, acc);
    const tm = xaAirBlkTerm(b);
    const op = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const hit = (
      (al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))
        ? xaBeWasmUfnResolve(xaAirVCalleeName(xaAirTermArgs(tm)), ufnSet, lblRev)
        : null
    );
    return xaBeWasmUfnScanBlks(blks, al_wrap((bi + 1n)), nb, ufnSet, lblRev, ((hit === null) ? a1 : cons(hit, a1)));
  }
}

/** Worklist DFS marking every user function transitively reachable from `wl`. */
// local
function xaBeWasmUfnReach(wl: unknown, seen: unknown, fnMap: unknown, ufnSet: unknown, lblRev: unknown): unknown {
  if ((wl === null)) {
    return seen;
  } else if ((!((seen.get(head(wl)) ?? null) === null))) {
    return xaBeWasmUfnReach(tail(wl), seen, fnMap, ufnSet, lblRev);
  } else {
    const nm = head(wl);
    const f = (fnMap.get(nm) ?? null);
    const blks = ((f === null) ? null : xaAirFnBlocks(f));
    const refs = (
      (blks === null)
        ? null
        : xaBeWasmUfnScanBlks(blks, 0n, xaAirVNblks(blks), ufnSet, lblRev, null)
    );
    return xaBeWasmUfnReach(xaRevPrepend(refs, tail(wl)), mapPut(seen, nm, true), fnMap, ufnSet, lblRev);
  }
}

/** Index AIR functions by name into `(cons name->fn name->t)`. */
// local
function xaBeWasmIndexFns(fns: unknown, fnM: unknown, setM: unknown): unknown {
  if ((fns === null)) {
    return cons(fnM, setM);
  } else {
    const f = head(fns);
    const nm = xaAirFnName(f);
    return xaBeWasmIndexFns(tail(fns), mapPut(fnM, nm, f), mapPut(setM, nm, true));
  }
}

/** Collect export-c Alien target names into root list `acc`. */
// local
function xaBeWasmExpTargets(exps: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return acc;
  } else {
    return xaBeWasmExpTargets(tail(exps), cons(xaFfiExpAlienFn(head(exps)), acc));
  }
}

/** Filter AIR functions to those marked in `seen`, preserving module order. */
// local
function xaBeWasmFilterAirFns(fns: unknown, seen: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const f = head(fns);
    return xaBeWasmFilterAirFns(tail(fns), seen, (((seen.get(xaAirFnName(f)) ?? null) === null) ? acc : cons(f, acc)));
  }
}

/**
 * Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
 * runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
 */
export function xaBeWasmShakeUserLmod(lmod: unknown, cmod: unknown, topFn: unknown, fnLblMap: unknown, libP: unknown, exps: unknown): unknown {
  const ufns = xaAirModFuncs(lmod);
  const idx = xaBeWasmIndexFns(ufns, new Map(), new Map());
  const fnM = head(idx);
  const ufnSet = tail(idx);
  const lblRev = xaBeWasmUfnLblRev(fnLblMap, mapKeys(fnLblMap), new Map());
  const r0 = xaBeWasmExpTargets(exps, null);
  const r1 = (
    ((!(xaCmodXcmtops(cmod) === null)) &&
      stringp(topFn) &&
      (!((ufnSet.get(topFn) ?? null) === null)))
      ? cons(topFn, r0)
      : r0
  );
  const r2 = (al_truthy(libP) ? r1 : ((!((ufnSet.get("xa-cli-main") ?? null) === null)) ? cons("xa-cli-main", r1) : ((!((ufnSet.get("main") ?? null) === null)) ? cons("main", r1) : r1)));
  const seen = xaBeWasmUfnReach(r2, new Map(), fnM, ufnSet, lblRev);
  const kept = xaBeWasmFilterAirFns(ufns, seen, null);
  return xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), kept, xaAirModAttrs(lmod));
}

/** True when string `s` contains substring `needle`. */
// local
function xaBeWasmStrHasP(s: unknown, needle: unknown): unknown {
  return (stringp(s) && al_bool((stringFind(s, needle, 0n) >= 0n)));
}

/** Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen). */
// local
function xaBeWasmCapsAllSubtypes(m: unknown): unknown {
  const __th_1 = m;
  const __th_2 = xaBeWasmMput("uses-heap", true, __th_1);
  const __th_3 = xaBeWasmMput("has-f64", true, __th_2);
  const __th_4 = xaBeWasmMput("has-f32v", true, __th_3);
  const __th_5 = xaBeWasmMput("has-f64v", true, __th_4);
  const __th_6 = xaBeWasmMput("has-i32v", true, __th_5);
  const __th_7 = xaBeWasmMput("has-i64v", true, __th_6);
  const __th_8 = xaBeWasmMput("has-u8v", true, __th_7);
  const __th_9 = xaBeWasmMput("has-f64s", true, __th_8);
  const __th_10 = xaBeWasmMput("has-i64s", true, __th_9);
  const __th_11 = xaBeWasmMput("has-slice", true, __th_10);
  const __th_12 = xaBeWasmMput("has-map", true, __th_11);
  const __th_13 = xaBeWasmMput("has-vec", true, __th_12);
  return xaBeWasmMput("has-big", true, __th_13);
}

/** Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word. */
// local
function xaBeWasmCapsAllocHdr(opH: unknown, m: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opH), sym("imm-i"))))) {
    return xaBeWasmCapsAllSubtypes(m);
  } else {
    const sub = (xaAirVOpArg1(opH) & 248n);
    if ((sub === 24n)) {
      return mapPut(mapPut(m, "uses-heap", true), "uses-syms", true);
    } else if ((sub === 56n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-f64v", true);
    } else if ((sub === 88n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-f32v", true);
    } else if ((sub === 104n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-vec", true);
    } else if ((sub === 120n)) {
      return mapPut(mapPut(mapPut(m, "uses-heap", true), "has-f64s", true), "has-f64", true);
    } else if ((sub === 136n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-i64v", true);
    } else if ((sub === 152n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-i64s", true);
    } else if ((sub === 168n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-map", true);
    } else if ((sub === 184n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-i32v", true);
    } else if ((sub === 200n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-slice", true);
    } else if ((sub === 216n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-f64", true);
    } else if ((sub === 248n)) {
      return mapPut(mapPut(m, "uses-heap", true), "has-u8v", true);
    } else {
      return mapPut(m, "uses-heap", true);
    }
  }
}

/** Update capability flags from a runtime callee or builtin-closure target name `nm`. */
// local
function xaBeWasmCapsRtName(nm: unknown, m: unknown): unknown {
  if (((!stringp(nm)) || (!(al_truthy(stringEqAt(nm, 0n, "rt_")))))) {
    return m;
  } else {
    const m0 = (
      (al_truthy(xaBeWasmRtNogcP(nm)) ||
        al_truthy(stringEqAt(nm, 0n, "rt_err_")) ||
        al_equal(nm, "rt_fatal_str") ||
        al_equal(nm, "rt_div_zero") ||
        al_equal(nm, "rt_prim_oob") ||
        al_equal(nm, "rt_sb_stack_err"))
        ? m
        : mapPut(m, "uses-heap", true)
    );
    const m1 = (
      (al_equal(nm, "rt_intern_buf") ||
        al_equal(nm, "rt_intern_buf_ptr") ||
        al_equal(nm, "rt_b_string_to_symbol") ||
        al_equal(nm, "rt_b_sym") ||
        al_equal(nm, "rt_str_range_to_sym") ||
        al_equal(nm, "rt_b_slice_to_symbol") ||
        al_truthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
        al_equal(nm, "rt_b_format_program") ||
        al_truthy(xaBeWasmStrHasP(nm, "wire_dec")))
        ? mapPut(m0, "uses-syms", true)
        : m0
    );
    const m2 = (
      (al_truthy(stringEqAt(nm, 0n, "rt_arena_")) ||
        al_equal(nm, "rt_b_pmap_vec") ||
        al_equal(nm, "rt_b_pfold") ||
        al_equal(nm, "rt_b_par_run") ||
        al_equal(nm, "rt_b_future") ||
        al_equal(nm, "rt_b_force"))
        ? mapPut(m1, "uses-arena", true)
        : m1
    );
    const m3 = (
      (al_truthy(xaBeWasmStrHasP(nm, "ffi_cleanup")) || al_truthy(xaBeWasmStrHasP(nm, "val_to_cstr")))
        ? mapPut(m2, "uses-ffi-cleanup", true)
        : m2
    );
    const m4 = (
      (al_truthy(xaBeWasmStrHasP(nm, "f64")) ||
        al_truthy(xaBeWasmStrHasP(nm, "f32")) ||
        al_truthy(xaBeWasmStrHasP(nm, "f16")) ||
        al_equal(nm, "rt_b_sys_wall_seconds") ||
        al_truthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
        al_truthy(xaBeWasmStrHasP(nm, "wire_dec")))
        ? mapPut(m3, "has-f64", true)
        : m3
    );
    const m5 = (al_truthy(xaBeWasmStrHasP(nm, "f32_vec")) ? mapPut(m4, "has-f32v", true) : m4);
    const m6 = (al_truthy(xaBeWasmStrHasP(nm, "f64_vec")) ? mapPut(m5, "has-f64v", true) : m5);
    const m7 = (al_truthy(xaBeWasmStrHasP(nm, "i32_vec")) ? mapPut(m6, "has-i32v", true) : m6);
    const m8 = (al_truthy(xaBeWasmStrHasP(nm, "i64_vec")) ? mapPut(m7, "has-i64v", true) : m7);
    const m9 = (
      (al_truthy(xaBeWasmStrHasP(nm, "u8_vec")) || al_equal(nm, "rt_b_bytes_from_tvec"))
        ? mapPut(m8, "has-u8v", true)
        : m8
    );
    const m10 = (al_truthy(xaBeWasmStrHasP(nm, "slice")) ? mapPut(m9, "has-slice", true) : m9);
    const m11 = (
      (al_truthy(xaBeWasmStrHasP(nm, "_map")) ||
        al_equal(nm, "rt_b_make_map") ||
        al_truthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
        al_truthy(xaBeWasmStrHasP(nm, "wire_dec")))
        ? mapPut(m10, "has-map", true)
        : m10
    );
    const m12 = (
      (al_truthy(xaBeWasmStrHasP(nm, "_vec")) ||
        al_truthy(xaBeWasmStrHasP(nm, "vecx")) ||
        al_truthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
        al_truthy(xaBeWasmStrHasP(nm, "wire_dec")))
        ? mapPut(m11, "has-vec", true)
        : m11
    );
    const m13 = (al_truthy(xaBeWasmStrHasP(nm, "wire_dec")) ? xaBeWasmCapsAllSubtypes(m12) : m12);
    if ((al_truthy(xaBeWasmStrHasP(nm, "big")) ||
      al_equal(nm, "rt_cstr_to_num") ||
      al_equal(nm, "rt_i64_to_val") ||
      al_equal(nm, "rt_u64_to_val") ||
      al_equal(nm, "rt_w1d_i64_to_val") ||
      al_equal(nm, "rt_w1d_raws_at") ||
      al_equal(nm, "rt_add2") ||
      al_equal(nm, "rt_sub2") ||
      al_equal(nm, "rt_mul2") ||
      al_equal(nm, "rt_div2") ||
      al_equal(nm, "rt_mod2") ||
      al_equal(nm, "rt_b_add") ||
      al_equal(nm, "rt_b_sub") ||
      al_equal(nm, "rt_b_mul") ||
      al_equal(nm, "rt_b_int") ||
      al_equal(nm, "rt_b_string_to_number") ||
      al_equal(nm, "rt_b_f64_to_int") ||
      al_equal(nm, "rt_b_f64_to_bits") ||
      al_equal(nm, "rt_b_sys_time_ns") ||
      al_equal(nm, "rt_b_bytes_u64_at") ||
      al_equal(nm, "rt_b_bytes_i64_at") ||
      al_truthy(xaBeWasmStrHasP(nm, "parse_lisp")) ||
      al_truthy(xaBeWasmStrHasP(nm, "wire_dec")) ||
      al_equal(nm, "rt_ffi_i64_to_val") ||
      al_equal(nm, "rt_ffi_u64_to_val") ||
      al_equal(nm, "rt_ffi_read_i64") ||
      al_truthy(xaBeWasmStrHasP(nm, "i64_vec")))) {
      return mapPut(m13, "has-big", true);
    } else {
      return m13;
    }
  }
}

/** Push vector elements `0..i` of `v` onto worklist `wl`. */
// local
function xaBeWasmCapsPushVec(v: unknown, i: unknown, wl: unknown): unknown {
  if ((i < 0n)) {
    return wl;
  } else {
    return xaBeWasmCapsPushVec(v, al_wrap((i - 1n)), cons(al_vec_ref(v, i), wl));
  }
}

/** Push map keys and values of `mp` onto worklist `wl`. */
// local
function xaBeWasmCapsPushMap(ks: unknown, mp: unknown, wl: unknown): unknown {
  if ((ks === null)) {
    return wl;
  } else {
    const k = head(ks);
    return xaBeWasmCapsPushMap(tail(ks), mp, cons(k, cons((mp.get(k) ?? null), wl)));
  }
}

/** Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps. */
// local
function xaBeWasmCapsScanQval(wl: unknown, m: unknown): unknown {
  if ((wl === null)) {
    return m;
  } else {
    const x = head(wl);
    const rem = tail(wl);
    if ((x === null)) {
      return xaBeWasmCapsScanQval(rem, m);
    } else if (f64p(x)) {
      return xaBeWasmCapsScanQval(rem, mapPut(m, "has-f64", true));
    } else if (numberp(x)) {
      return xaBeWasmCapsScanQval(rem, (al_truthy(xaBeA64FixnumFits(x)) ? m : mapPut(mapPut(m, "has-big", true), "uses-heap", true)));
    } else if (symbolp(x)) {
      return xaBeWasmCapsScanQval(rem, (
        al_equal(stringDowncase(al_str(x)), "t")
          ? m
          : mapPut(mapPut(m, "uses-syms", true), "uses-heap", true)
      ));
    } else if (pairp(x)) {
      return xaBeWasmCapsScanQval(cons(head(x), cons(tail(x), rem)), mapPut(m, "uses-heap", true));
    } else if (vecp(x)) {
      return xaBeWasmCapsScanQval(xaBeWasmCapsPushVec(x, al_wrap((al_len(x) - 1n)), rem), mapPut(mapPut(m, "has-vec", true), "uses-heap", true));
    } else if (mapp(x)) {
      return xaBeWasmCapsScanQval(xaBeWasmCapsPushMap(mapKeys(x), x, rem), mapPut(mapPut(m, "has-map", true), "uses-heap", true));
    } else {
      return xaBeWasmCapsScanQval(rem, m);
    }
  }
}

/** Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively). */
// local
function xaBeWasmCapsDataLbl(lbl: unknown, dm: unknown, m: unknown): unknown {
  const e = ((dm === null) ? null : (dm.get(lbl) ?? null));
  if ((e === null)) {
    return m;
  } else {
    const kd = nth(0n, e);
    const pl = nth(1n, e);
    if (al_equal(kd, "symbol")) {
      return mapPut(mapPut(m, "uses-syms", true), "uses-heap", true);
    } else if (al_equal(kd, "bigint")) {
      return mapPut(mapPut(m, "has-big", true), "uses-heap", true);
    } else if (al_equal(kd, "f64")) {
      return mapPut(m, "has-f64", true);
    } else if (al_equal(kd, "u8-vec")) {
      return mapPut(m, "has-u8v", true);
    } else if (al_equal(kd, "i32-vec")) {
      return mapPut(m, "has-i32v", true);
    } else if (al_equal(kd, "i64-vec")) {
      return mapPut(m, "has-i64v", true);
    } else if (al_equal(kd, "map")) {
      return xaBeWasmCapsScanQval([pl], mapPut(mapPut(m, "has-map", true), "uses-heap", true));
    } else if (al_equal(kd, "vec")) {
      return xaBeWasmCapsScanQval([pl], mapPut(mapPut(m, "has-vec", true), "uses-heap", true));
    } else if (al_equal(kd, "pair")) {
      return xaBeWasmCapsScanQval([pl], mapPut(m, "uses-heap", true));
    } else {
      return m;
    }
  }
}

/** True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists. */
// local
function xaBeWasmGenericF64HubP(nm: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    ("rt_add2"(
      "rt_sub2",
      "rt_mul2",
      "rt_div2",
      "rt_mod2",
      "rt_w1n_add_slow",
      "rt_w1n_sub_slow",
      "rt_w1n_mul_slow",
      "rt_b_f64_add",
      "rt_b_f64_sub",
      "rt_b_f64_mul",
      "rt_b_f64_div",
      "rt_w1n_f64_add_slow",
      "rt_w1n_f64_sub_slow",
      "rt_w1n_f64_mul_slow",
      "rt_w1n_f64_div_slow",
      "rt_w1d_raws_at",
      "rt_w1d_fmt_inner",
      "rt_f64_box",
      "rt_w1d_f64_box",
      "rt_ffi_box_f64",
      "rt_b_f64_vec_ref",
      "rt_b_f32_vec_ref",
      "rt_vec_ref_raw"
    ))(true),
    else_(null)
  );
}

/** True when instructions `i..n-1` of a runtime block call `rt_f64_box` or `rt_w1d_f64_box`. */
// local
function xaBeWasmInstsCallF64boxP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const hit = (
      (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))
        ? (() => {
          const cn = xaAirVCalleeName(xaAirInstArgs(ins));
          return (al_equal(cn, "rt_f64_box") || al_equal(cn, "rt_w1d_f64_box"));
        })()
        : null
    );
    if (al_truthy(hit)) {
      return true;
    } else {
      return xaBeWasmInstsCallF64boxP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when any block of runtime AIR function `fn` calls or tailcalls `rt_f64_box` / `rt_w1d_f64_box`. */
// local
function xaBeWasmFnCallsF64boxP(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const thit = (
      (al_equal(top, "tailcall") || al_equal(top, "tailcall.u") || al_equal(top, "tailcall.rt"))
        ? (() => {
          const cn = xaAirVCalleeName(xaAirTermArgs(tm));
          return (al_equal(cn, "rt_f64_box") || al_equal(cn, "rt_w1d_f64_box"));
        })()
        : null
    );
    if ((al_truthy(thit) || al_truthy(xaBeWasmInstsCallF64boxP(insts, 0n, xaAirVNinsts(insts))))) {
      return true;
    } else {
      return xaBeWasmFnCallsF64boxP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** True when any non-hub surviving function in `rt-fns` boxes an `f64`. */
// local
function xaBeWasmRtHasF64ProducerP(rtFns: unknown): unknown {
  if ((rtFns === null)) {
    return null;
  } else {
    const f = head(rtFns);
    const nm = xaAirFnName(f);
    const blks = xaAirFnBlocks(f);
    if (((!al_truthy(xaBeWasmGenericF64HubP(nm))) &&
      al_truthy(xaBeWasmFnCallsF64boxP(blks, 0n, xaAirVNblks(blks))))) {
      return true;
    } else {
      return xaBeWasmRtHasF64ProducerP(tail(rtFns));
    }
  }
}

/** True when any routine name in `names` is retained in shaken runtime set `rt-set`. */
// local
function xaBeWasmRtAnyP(names: unknown, rtSet: unknown): unknown {
  if ((names === null)) {
    return null;
  } else if ((!((rtSet.get(head(names)) ?? null) === null))) {
    return true;
  } else {
    return xaBeWasmRtAnyP(tail(names), rtSet);
  }
}

/** Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`. */
// local
function xaBeWasmCapOrRt(m: unknown, k: unknown, prods: unknown, rtSet: unknown): unknown {
  if (((!((m.get(k) ?? null) === null)) || al_truthy(xaBeWasmRtAnyP(prods, rtSet)))) {
    return mapPut(m, k, true);
  } else {
    return m;
  }
}

/**
 * Refine closed-world capability flags from the shaken runtime call graph (`rt-mod` + `rt-set`), ensuring
 * runtime-constructed BigInts (e.g. `bytes-xxh64`, `i32-vec-dot`), typed vectors (e.g. `i32-vec-mask-range`,
 * `f64-vec-mask-filter`, `f64-vec-filter-sel`, `i32-vec-hist`, `i64-vec-hash-sum`, `rt_ffi_read_bytes`),
 * slices, and floats are never missed.
 */
export function xaBeWasmRefineCapsFromRt(caps0: unknown, rtMod: unknown, rtSet: unknown): unknown {
  const c1 = xaBeWasmCapOrRt(caps0, "has-big", [
    "rt_alloc_big",
    "rt_w1n_alloc_big_raw",
    "rt_i64_to_val",
    "rt_u64_to_val",
    "rt_w1d_i64_to_val",
    "rt_big_norm",
    "rt_cstr_to_num"
  ], rtSet);
  const c2 = xaBeWasmCapOrRt(c1, "has-u8v", [
    "rt_b_u8_vec_make",
    "rt_b_u8_vec_from_list",
    "rt_w1d_u8_vec_make_slow",
    "rt_b_f64_vec_mask_filter",
    "rt_b_i32_vec_mask_range",
    "rt_b_sys_fd_read_bytes",
    "rt_ffi_read_bytes"
  ], rtSet);
  const c3 = xaBeWasmCapOrRt(c2, "has-i32v", [
    "rt_b_i32_vec_make",
    "rt_b_i32_vec_from_list",
    "rt_w1d_i32_vec_make_slow",
    "rt_b_f64_vec_filter_sel",
    "rt_b_i32_vec_filter_range",
    "rt_b_i32_vec_filter_sel",
    "rt_b_i32_vec_pack_cond",
    "rt_b_i32_vec_add"
  ], rtSet);
  const c4 = xaBeWasmCapOrRt(c3, "has-i64v", [
    "rt_b_i64_vec_make",
    "rt_b_i64_vec_from_list",
    "rt_w1d_i64_vec_make_slow",
    "rt_b_i32_vec_hist",
    "rt_b_i64_vec_radix_part8",
    "rt_ffi_read_i64_vec"
  ], rtSet);
  const c5 = xaBeWasmCapOrRt(c4, "has-f32v", [
    "rt_b_f32_vec_make",
    "rt_b_f32_vec_from_list",
    "rt_w1d_f32_vec_make_slow",
    "rt_b_f32_vec_add",
    "rt_b_f32_vec_scale"
  ], rtSet);
  const c6 = xaBeWasmCapOrRt(c5, "has-f64v", [
    "rt_b_f64_vec_make",
    "rt_b_f64_vec_from_list",
    "rt_w1d_f64_vec_make_slow",
    "rt_b_i64_vec_hash_sum",
    "rt_b_i64_vec_radix_part8",
    "rt_ffi_read_f64_vec",
    "rt_b_fd_mmap_read_f64_vec"
  ], rtSet);
  const c7 = xaBeWasmCapOrRt(c6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], rtSet);
  const hasF64 = (
    (!((c7.get("has-f64") ?? null) === null))
      ? true
      : (
        (!((c7.get("has-f64v") ?? null) === null))
          ? true
          : (
            (!((c7.get("has-f32v") ?? null) === null))
              ? true
              : (
                ((!((rtSet.get("rt_f64_box") ?? null) === null)) ||
                  (!((rtSet.get("rt_w1d_f64_box") ?? null) === null)))
                  ? xaBeWasmRtHasF64ProducerP(xaAirModFuncs(rtMod))
                  : null
              )
          )
      )
  );
  if (al_truthy(hasF64)) {
    return mapPut(c7, "has-f64", true);
  } else {
    return c7;
  }
}

/** Update capability flags from one operand list `ops`. */
// local
function xaBeWasmCapsOps(ops: unknown, dm: unknown, m: unknown): unknown {
  if ((ops === null)) {
    return m;
  } else {
    const op = head(ops);
    const tg = xaAirVOpTag(op);
    const a1 = xaAirVOpArg1(op);
    const m1 = (al_eq(tg, sym("imm-sym")) ? (
      al_equal(stringDowncase(al_str(a1)), "t")
        ? m
        : mapPut(mapPut(m, "uses-syms", true), "uses-heap", true)
    ) : (al_eq(tg, sym("imm-f")) ? mapPut(m, "has-f64", true) : ((al_eq(tg, sym("imm-i")) && numberp(a1) && (!f64p(a1)) && (!al_truthy(xaBeA64FixnumFits(a1)))) ? mapPut(mapPut(m, "has-big", true), "uses-heap", true) : (al_eq(tg, sym("imm-data")) ? xaBeWasmCapsDataLbl(a1, dm, m) : m))));
    return xaBeWasmCapsOps(tail(ops), dm, m1);
  }
}

/** Scan instructions `i..n-1` of a user AIR block updating capability flags `m`. */
// local
function xaBeWasmCapsInsts(insts: unknown, i: unknown, n: unknown, dm: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const m1 = xaBeWasmCapsOps(args, dm, m);
    const m2 = ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) ? xaBeWasmCapsRtName(xaAirVCalleeName(args), m1) : ((al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill")) ? xaBeWasmCapsAllocHdr(nth(1n, args), m1) : (al_equal(op, "h.clo.new") ? (() => {
      const m1b = ((xaListLen(args) > 1n) ? mapPut(m1, "uses-heap", true) : m1);
      const bi = xaBuiltinInfo(xaAirVCalleeName(args));
      if ((bi === null)) {
        return m1b;
      } else {
        return xaBeWasmCapsRtName(nth(1n, bi), m1b);
      }
    })() : ((al_equal(op, "h.arena.enter") || al_equal(op, "h.arena.exit")) ? mapPut(mapPut(m1, "uses-arena", true), "uses-heap", true) : ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call")) ? mapPut(m1, "uses-heap", true) : m1)))));
    return xaBeWasmCapsInsts(insts, al_wrap((i + 1n)), n, dm, m2);
  }
}

/** Scan all blocks and terminators of one user AIR function updating capability flags `m`. */
// local
function xaBeWasmCapsBlks(blks: unknown, bi: unknown, nb: unknown, dm: unknown, m: unknown): unknown {
  if ((bi >= nb)) {
    return m;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const m1 = xaBeWasmCapsInsts(insts, 0n, xaAirVNinsts(insts), dm, m);
    const tm = xaAirBlkTerm(b);
    const op = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const args = ((tm === null) ? null : xaAirTermArgs(tm));
    const m2 = xaBeWasmCapsOps(args, dm, m1);
    const m3 = (
      (al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))
        ? xaBeWasmCapsRtName(xaAirVCalleeName(args), m2)
        : m2
    );
    return xaBeWasmCapsBlks(blks, al_wrap((bi + 1n)), nb, dm, m3);
  }
}

/** Scan all user functions `fns` for capability flags. */
// local
function xaBeWasmCapsFns(fns: unknown, dm: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaBeWasmCapsFns(tail(fns), dm, xaBeWasmCapsBlks(blks, 0n, xaAirVNblks(blks), dm, m));
  }
}

/** Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry). */
// local
function xaBeWasmCapsExpParams(ps: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    const ty = al_str(tail(head(ps)));
    const m1 = ((al_equal(ty, "f64") || al_equal(ty, "f32")) ? mapPut(mapPut(m, "has-f64", true), "uses-heap", true) : ((al_equal(ty, "i64") || al_equal(ty, "u64") || al_equal(ty, "int")) ? mapPut(mapPut(m, "has-big", true), "uses-heap", true) : (al_equal(ty, "c-str") ? mapPut(m, "uses-heap", true) : m)));
    return xaBeWasmCapsExpParams(tail(ps), m1);
  }
}

/** Update capability flags across all export-c descriptors `exps`. */
// local
function xaBeWasmCapsExps(exps: unknown, m: unknown): unknown {
  if ((exps === null)) {
    return m;
  } else {
    return xaBeWasmCapsExps(tail(exps), xaBeWasmCapsExpParams(xaFfiExpParams(head(exps)), m));
  }
}

/** Update capability flags from all referenced builtin-closure target names `flbls`. */
// local
function xaBeWasmCapsFlbls(flbls: unknown, m: unknown): unknown {
  if ((flbls === null)) {
    return m;
  } else {
    return xaBeWasmCapsFlbls(tail(flbls), xaBeWasmCapsRtName(head(flbls), m));
  }
}

/** Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts). */
// local
function xaBeWasmCapsExts(exts: unknown, m: unknown): unknown {
  if ((exts === null)) {
    return m;
  } else {
    const rt = al_str(xaFfiExtRet(head(exts)));
    const m1 = ((al_equal(rt, "f64") || al_equal(rt, "f32")) ? mapPut(mapPut(m, "has-f64", true), "uses-heap", true) : ((al_equal(rt, "i64") || al_equal(rt, "u64") || al_equal(rt, "int")) ? mapPut(mapPut(m, "has-big", true), "uses-heap", true) : m));
    return xaBeWasmCapsExts(tail(exts), m1);
  }
}

/** Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module. */
export function xaBeWasmAnalyzeCaps(lmod: unknown, dm: unknown, exps: unknown, exts: unknown, bcloFlbls: unknown): unknown {
  const m0 = (pairp(exts) ? xaBeWasmCapsExts(exts, mapPut(new Map(), "uses-ffi-cleanup", true)) : new Map());
  const m1 = xaBeWasmCapsExps(exps, m0);
  const m2 = xaBeWasmCapsFlbls(bcloFlbls, m1);
  const m3 = xaBeWasmCapsFns(xaAirModFuncs(lmod), dm, m2);
  if (al_truthy((m3.get("uses-syms") ?? null))) {
    return mapPut(m3, "uses-heap", true);
  } else {
    return m3;
  }
}

/**
 * Build the Wasm32 runtime shaking root list, gating `rt_cstr_to_num` and `rt_u64_to_val` so `rt-set` cleanly
 * detects runtime-internal BigInt producers without false positives.
 */
export function xaBeWasmExtraRoots(hasFfi: unknown, bcloFlbls: unknown, caps0: unknown, cmod: unknown): unknown {
  const r0 = [
    "rt_init_main_tc",
    "rt_intern_buf",
    "rt_old_alloc",
    "rt_b_cons",
    "rt_b_map_from_pairs",
    "rt_b_vec",
    "rt_err_arity_clo",
    "rt_err_notfn",
    "rt_err_not_vec",
    "rt_fatal_str",
    "rt_alloc_clo",
    "rt_rem_slot",
    "rt_arena_enter",
    "rt_arena_exit",
    "rt_arena_exit_mv",
    "rt_arena_unwind_to_depth",
    "rt_ffi_cleanup_unwind",
    "rt_div_zero",
    "rt_err_type",
    "rt_b_error",
    "rt_sb_stack_err",
    "rt_gc_run",
    "rt_w1s_io_err",
    "rt_w1s_chk_cap"
  ];
  const r1 = (
    (al_truthy(hasFfi) || al_truthy((caps0.get("has-big") ?? null)))
      ? cons("rt_u64_to_val", r0)
      : r0
  );
  const r2 = (
    (al_truthy((caps0.get("has-big") ?? null)) ||
      pairp(xaCmodXcmbigord(cmod)) ||
      pairp(xaCmodXcmquos(cmod)))
      ? cons("rt_cstr_to_num", r1)
      : r1
  );
  return xaAppendFast(xaObjRtExtraRoots(null, hasFfi, bcloFlbls), r2);
}

/** Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`. */
// local
function xaBeWasmRecDataLbls(rev: unknown, m: unknown): unknown {
  if ((rev === null)) {
    return m;
  } else {
    const x = head(rev);
    return xaBeWasmRecDataLbls(tail(rev), (
      (pairp(x) && (al_eq(head(x), sym("a32")) || al_eq(head(x), sym("a64"))))
        ? mapPut(m, nth(1n, x), true)
        : m
    ));
  }
}

/** Collect referenced data labels across a list of compiled function records. */
// local
function xaBeWasmRecsDataLbls(recs: unknown, m: unknown): unknown {
  if ((recs === null)) {
    return m;
  } else {
    return xaBeWasmRecsDataLbls(tail(recs), xaBeWasmRecDataLbls(nth(4n, head(recs)), m));
  }
}

/** Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`. */
// local
function xaBeWasmFilterIdEnts(ents: unknown, pfx: unknown, mod: unknown, ref: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return reverse(acc);
  } else {
    const ent = head(ents);
    const lbl = xaObjSym(pfx, head(ent), mod);
    return xaBeWasmFilterIdEnts(tail(ents), pfx, mod, ref, (((ref.get(lbl) ?? null) === null) ? acc : cons(ent, acc)));
  }
}

/** Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`. */
// local
function xaBeWasmQuoteRefs(qv: unknown, mod: unknown, ref: unknown): unknown {
  if ((qv === null)) {
    return ref;
  } else if (symbolp(qv)) {
    const low = stringDowncase(al_str(qv));
    if (al_equal(low, "t")) {
      return ref;
    } else {
      const hit = xaSbGet(low, xaCmodXcmsyms(mod));
      if ((hit === null)) {
        return ref;
      } else {
        return mapPut(ref, xaObjSym("xsym_", tail(hit), mod), true);
      }
    }
  } else if ((numberp(qv) && (!f64p(qv)) && (!al_truthy(xaBeA64FixnumFits(qv))))) {
    const hit = xaSbGet(numberToString(qv), xaCmodXcmbigs(mod));
    if ((hit === null)) {
      return ref;
    } else {
      return mapPut(ref, xaObjSym("xbig_", tail(hit), mod), true);
    }
  } else if (pairp(qv)) {
    return xaBeWasmQuoteRefsList(qv, mod, ref);
  } else {
    return ref;
  }
}

/** Collect symbol and BigInt labels across a quoted list spine (including dotted tails). */
// local
function xaBeWasmQuoteRefsList(xs: unknown, mod: unknown, ref: unknown): unknown {
  if ((xs === null)) {
    return ref;
  } else if (pairp(xs)) {
    return xaBeWasmQuoteRefsList(tail(xs), mod, xaBeWasmQuoteRefs(head(xs), mod, ref));
  } else {
    return xaBeWasmQuoteRefs(xs, mod, ref);
  }
}

/** Collect symbol and BigInt labels across all live quotes `quos`. */
// local
function xaBeWasmQuotesRefs(quos: unknown, mod: unknown, ref: unknown): unknown {
  if ((quos === null)) {
    return ref;
  } else {
    return xaBeWasmQuotesRefs(tail(quos), mod, xaBeWasmQuoteRefs(tail(head(quos)), mod, ref));
  }
}

/**
 * Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
 * Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
 */
export function xaBeWasmGenInitProgramDiet(topFn: unknown, recs: unknown, mc0: unknown): unknown {
  const ref0 = xaBeWasmRecsDataLbls(recs, new Map());
  const cm0 = (mc0.get("cmod") ?? null);
  const lquos = xaBeWasmFilterIdEnts(reverse(xaCmodXcmquos(cm0)), "xq_", cm0, ref0, null);
  const mc = xaBeWasmQInternAll(lquos, mc0);
  const cm = (mc.get("cmod") ?? null);
  const ref1 = xaBeWasmQuotesRefs(lquos, cm, ref0);
  const lsyms = xaBeWasmFilterIdEnts(reverse(xaCmodXcmsymord(cm)), "xsym_", cm, ref1, null);
  const lbigs = xaBeWasmFilterIdEnts(reverse(xaCmodXcmbigord(cm)), "xbig_", cm, ref1, null);
  const hasTop = (al_bool((!(xaCmodXcmtops(cm) === null))) && al_bool((!(xaBeWasmFnInfo(topFn, mc) === null))));
  const nsyms = xaListLen(lsyms);
  const nbigs = xaListLen(lbigs);
  const emptyP = (
    al_bool((nsyms === 0n)) &&
    (al_bool((nbigs === 0n)) && (al_bool((lquos === null)) && al_bool((!al_truthy(hasTop)))))
  );
  if (al_truthy(emptyP)) {
    return cons(
      ["xa_init_program", null, null, null, null],
      (() => {
        const __th_1 = mc;
        const __th_2 = xaBeWasmMput("live-syms", null, __th_1);
        const __th_3 = xaBeWasmMput("live-bigs", null, __th_2);
        const __th_4 = xaBeWasmMput("live-quos", null, __th_3);
        return xaBeWasmMput("has-init", null, __th_4);
      })()
    );
  } else {
    const needQ = pairp(lquos);
    const fx = (al_truthy(needQ) ? xaBeWasmGenFx(0n, 256n) : null);
    const a0 = (al_truthy(needQ) ? xaBeWasmPro(fx, mc, null) : null);
    const a1 = (
      (nsyms === 0n)
        ? a0
        : (() => {
          const __th_1 = a0;
          const __th_2 = xaBeWasmAddr64("xa_wasm_sym_slots_start", 0n, __th_1);
          const __th_3 = xaObjWasmI64Const(nsyms, __th_2);
          const __th_4 = xaBeWasmAddr64("xa_wasm_sym_blob", 0n, __th_3);
          return xaObjWasmCall(xaBeWasmFidx("rt_init_syms_wasm", mc), __th_4);
        })()
    );
    const a2 = (
      (nbigs === 0n)
        ? a1
        : (() => {
          const __th_1 = a1;
          const __th_2 = xaBeWasmAddr64("xa_wasm_big_slots_start", 0n, __th_1);
          const __th_3 = xaObjWasmI64Const(nbigs, __th_2);
          const __th_4 = xaBeWasmAddr64("xa_wasm_big_blob", 0n, __th_3);
          return xaObjWasmCall(xaBeWasmFidx("rt_init_bigs_wasm", mc), __th_4);
        })()
    );
    const r3 = (al_truthy(needQ) ? xaBeWasmInitQuotes(lquos, fx, mc, a2) : cons(a2, mc));
    const mc3 = tail(r3);
    const a4 = (
      al_truthy(hasTop)
        ? (() => {
          const a = xaObjWasmCall(xaBeWasmFidx(topFn, mc3), head(r3));
          const info = xaBeWasmFnInfo(topFn, mc3);
          if ((xaBeWasmInfoRvt(info) === null)) {
            return a;
          } else {
            return xaObjWasmDrop(xaBeWasmCallLegacy(info, a));
          }
        })()
        : head(r3)
    );
    const a5 = (al_truthy(needQ) ? xaBeWasmEpi(fx, mc3, a4) : a4);
    return cons(
      ["xa_init_program", null, null, (al_truthy(needQ) ? xaBeWasmGenLocals() : null), a5],
      (() => {
        const __th_1 = mc3;
        const __th_2 = xaBeWasmMput("live-syms", lsyms, __th_1);
        const __th_3 = xaBeWasmMput("live-bigs", lbigs, __th_2);
        const __th_4 = xaBeWasmMput("live-quos", lquos, __th_3);
        return xaBeWasmMput("has-init", true, __th_4);
      })()
    );
  }
}

/**
 * Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
 * Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
 * so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
 */
// local
function xaBeWasmDietGcHooks(usesSyms: unknown, rtSet: unknown): unknown {
  const h0 = [
    (
      al_truthy(usesSyms)
        ? [
          sym("routine"),
          "rt_w1s_gc_sweep_syms_2gen",
          [
            [sym("tc"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("ne"), sym("i64")],
            [sym("os"), sym("i64")],
            [sym("oe"), sym("i64")],
            [sym("is_maj"), sym("i64")]
          ],
          sym("->"),
          null,
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
            [
              sym("if"),
              [sym("=="), sym("is_maj"), 0n],
              [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 1n], 0n], [sym("ret")]],
              [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 3n], 0n], [sym("ret")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("bkts"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ]
              ],
              [sym("if"), [sym("=="), sym("bkts"), 0n], [sym("ret")]],
              [
                sym("let*"),
                [
                  [
                    sym("nsz"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                      [sym("-"), sym("ne"), sym("ns")],
                      0n
                    ]
                  ],
                  [
                    sym("osz"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("is_maj"), 0n],
                        [sym("!="), sym("os"), 0n],
                        [sym("u>"), sym("oe"), sym("os")]
                      ],
                      [sym("-"), sym("oe"), sym("os")],
                      0n
                    ]
                  ],
                  [sym("bp"), sym("i64"), sym("bkts")],
                  [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072n]],
                  [sym("any_surv"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("bp"), sym("bend")],
                  [
                    sym("let"),
                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("cur"), 0n],
                      [
                        sym("let"),
                        [[sym("pa"), sym("i64"), sym("bp")]],
                        [
                          sym("while"),
                          [sym("!="), sym("cur"), 0n],
                          [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                                [sym("u<"), [sym("-"), sym("cur"), sym("os")], sym("osz")]
                              ],
                              [
                                sym("let"),
                                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                                  [
                                    sym("let"),
                                    [[sym("mv"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("mv")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mv")], 24n, sym("nxt")],
                                    [sym("set!"), sym("pa"), [sym("+"), sym("mv"), 24n]],
                                    [sym("set!"), sym("any_surv"), 1n]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("nxt")]
                                ]
                              ],
                              [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("is_maj"), 0n],
                  [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 2n, 0n]],
                  [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("old-start")], 0n],
                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 1n, 0n]],
                    [
                      sym("tc-store"),
                      sym("weak-sym-dirty"),
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("any_surv"), 0n], [sym("!="), [sym("and"), sym("dirty"), 2n], 0n]],
                        2n,
                        0n
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
        : [
          sym("routine"),
          "rt_w1s_gc_sweep_syms_2gen",
          [
            [sym("tc"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("ne"), sym("i64")],
            [sym("os"), sym("i64")],
            [sym("oe"), sym("i64")],
            [sym("is_maj"), sym("i64")]
          ],
          sym("->"),
          null,
          [sym("attrs"), sym("noguard")],
          [sym("ret")]
        ]
    ),
    [
      sym("routine"),
      "rt_w1s_fut_weak_sweep",
      [
        [sym("tc"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ne"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("oe"), sym("i64")],
        [sym("is_maj"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_sbin_sweep",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_ok",
      [[sym("ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_leave",
      [[sym("os"), sym("i64")], [sym("oe"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_cap",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint_heap",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_env_old_va_cap",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -1n]
    ]
  ];
  if ((!((rtSet.get("rt_w1s_gc_scan_major_loop") ?? null) === null))) {
    return cons(
      [
        sym("routine"),
        "rt_w1s_gc_scan_major_loop_sbin",
        [
          [sym("scan_s"), sym("i64")],
          [sym("to_p_in"), sym("i64")],
          [sym("ns"), sym("i64")],
          [sym("nsz"), sym("i64")],
          [sym("os"), sym("i64")],
          [sym("osz"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("tailcall"),
          "rt_w1s_gc_scan_major_loop",
          sym("scan_s"),
          sym("to_p_in"),
          sym("ns"),
          sym("nsz"),
          sym("os"),
          sym("osz")
        ]
      ],
      h0
    );
  } else {
    return h0;
  }
}

/** Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`). */
// local
function xaBeWasmDietSymCore(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_sym_hash",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("h"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [
                sym("c0"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
              ],
              [
                sym("c"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                  [sym("+"), sym("c0"), 32n],
                  sym("c0")
                ]
              ]
            ],
            [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_intern_hit",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("bkts"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
          ],
          [
            sym("cur"),
            sym("i64"),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]]],
              0n
            ]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
            [
              sym("let*"),
              [
                [
                  sym("nm"),
                  sym("i64"),
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 2n]
                ],
                [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("nlen"), sym("n")],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 0n], [sym("eqp"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("n")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("c0"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                        ],
                        [
                          sym("c"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                            [sym("+"), sym("c0"), 32n],
                            sym("c0")
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          sym("c"),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("nm"), 16n]], sym("k")]
                          ]
                        ],
                        [sym("progn"), [sym("set!"), sym("eqp"), 0n], [sym("break")]]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("eqp"), 0n],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3n]]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_str_wasm",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
        [sym("tailcall"), "rt_str_alloc", sym("n")]
      ],
      [
        sym("let*"),
        [
          [sym("sz"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("n"), 16n], 7n], -8n]],
          [sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("sz"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_link_wasm",
      [[sym("nm"), sym("val")], [sym("h"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("in_ar"),
            sym("i64"),
            [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n], 1n, 0n]
          ],
          [
            sym("p"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("in_ar"), 0n],
              [sym("call"), "rt_old_alloc", 32n],
              [sym("call"), "rt_alloc", 32n]
            ]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [
            sym("slot_a"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
              [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
            ]
          ],
          [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
        [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("h")],
        [sym("store"), sym("i64"), sym("pp"), 24n, sym("head")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("p")],
        [
          sym("tc-store"),
          sym("weak-sym-dirty"),
          [
            sym("or"),
            [sym("tc-load"), sym("weak-sym-dirty")],
            [sym("if"), [sym("!="), sym("in_ar"), 0n], 2n, 1n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_buf_ptr",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("h"), sym("i64"), [sym("call"), "rt_wasm_sym_hash", sym("buf"), sym("n")]],
          [sym("hit"), sym("val"), [sym("call"), "rt_wasm_intern_hit", sym("buf"), sym("n"), sym("h")]]
        ],
        [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7n], [sym("ret"), sym("hit")]],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [
            sym("tailcall"),
            "rt_intern_link_wasm",
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0n],
            sym("h")
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("n"), 512n],
          [
            sym("let"),
            [[sym("tmp"), sym("ptr"), [sym("alloca"), 512n]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [
                    sym("c0"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                  ],
                  [
                    sym("c"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                      [sym("+"), sym("c0"), 32n],
                      sym("c0")
                    ]
                  ]
                ],
                [sym("store"), sym("i8"), sym("tmp"), sym("i"), [sym("trunc"), sym("i8"), sym("c")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                sym("tmp"),
                sym("n")
              ],
              [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let*"),
              [
                [
                  sym("c0"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                ],
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                    [sym("+"), sym("c0"), 32n],
                    sym("c0")
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                sym("i"),
                [sym("trunc"), sym("i8"), sym("c")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_buf",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
    ]
  ];
}

/** Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers. */
// local
function xaBeWasmDietSymRoutines(hasCstrNum: unknown): unknown {
  const tail_2 = [
    [
      sym("routine"),
      "rt_b_string_to_symbol",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("<="), sym("slen"), 512n],
            [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("slen")]
          ],
          [
            sym("let*"),
            [
              [
                sym("h"),
                sym("i64"),
                [sym("call"), "rt_wasm_sym_hash", [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("slen")]
              ],
              [
                sym("hit"),
                sym("val"),
                [
                  sym("call"),
                  "rt_wasm_intern_hit",
                  [sym("+"), [sym("-"), sym("ws"), 2n], 16n],
                  sym("slen"),
                  sym("h")
                ]
              ]
            ],
            [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7n], [sym("ret"), sym("hit")]],
            [
              sym("let"),
              [
                [sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("slen")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("let"),
                [
                  [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]],
                  [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("slen")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("c0"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]]
                      ],
                      [
                        sym("c"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                          [sym("+"), sym("c0"), 32n],
                          sym("c0")
                        ]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("dst")],
                      sym("i"),
                      [sym("trunc"), sym("i8"), sym("c")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_to_sym",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("bstr"), sym("val"), sym("s")],
            [sym("off"), sym("i64"), 0n],
            [sym("slen"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]]]],
                [sym("set!"), sym("bstr"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("set!"), sym("off"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
            [
              sym("if"),
              [sym("<="), sym("rlen"), 512n],
              [
                sym("tailcall"),
                "rt_intern_buf_ptr",
                [
                  sym("+"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                  sym("si")
                ],
                sym("rlen")
              ]
            ],
            [
              sym("let"),
              [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2n], 16n]],
                [
                  sym("i64->ptr"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                    sym("si")
                  ]
                ],
                sym("rlen")
              ],
              [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_init_syms_wasm",
      [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("blob")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let*"),
            [
              [
                sym("n"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
              ],
              [sym("sv"), sym("val"), [sym("call"), "rt_intern_buf_ptr", [sym("+"), sym("p"), 4n], sym("n")]]
            ],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
              0n,
              sym("sv")
            ],
            [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4n], sym("n")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ]
  ];
  return xaAppendFast(
    xaBeWasmDietSymCore(),
    (
      al_truthy(hasCstrNum)
        ? cons(
          [
            sym("routine"),
            "rt_init_bigs_wasm",
            [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
            sym("->"),
            null,
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("blob")]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("let*"),
                  [
                    [
                      sym("n"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
                    ],
                    [sym("bv"), sym("val"), [sym("call"), "rt_cstr_to_num", [sym("+"), sym("p"), 4n], sym("n")]]
                  ],
                  [
                    sym("store"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                    0n,
                    sym("bv")
                  ],
                  [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4n], sym("n")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ]
          ],
          tail_2
        )
        : tail_2
    )
  );
}

/**
 * Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
 * and skips unused nursery mmap when `uses-heap` is nil.
 */
// local
function xaBeWasmDietInitTcRoutine(usesSyms: unknown, usesHeap: unknown): unknown {
  return [
    sym("routine"),
    "rt_init_main_tc",
    [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    (
      al_truthy(usesHeap)
        ? [
          sym("let"),
          [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
            [sym("call-void"), "rt_pal_exit", 1n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
            0n,
            sym("nursery_bytes")
          ],
          [
            sym("let"),
            [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
            [sym("tc-store"), sym("nursery-start"), sym("nur")],
            [sym("tc-store"), sym("nursery-end"), sym("end")],
            [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
            [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
            [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
            [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
            [sym("hp-set"), sym("nur")],
            [sym("hl-set"), sym("end")]
          ]
        ]
        : [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
          0n,
          sym("nursery_bytes")
        ]
    ),
    [
      sym("store"),
      sym("i64"),
      [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
      0n,
      -7046029254386353131n
    ],
    [
      sym("store"),
      sym("i64"),
      [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
      0n,
      [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
    ],
    (
      al_truthy(usesSyms)
        ? [
          sym("progn"),
          [
            sym("let"),
            [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
              [sym("call-void"), "rt_pal_exit", 1n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
          ],
          [
            sym("let"),
            [
              [
                sym("tv"),
                sym("val"),
                [sym("call"), "rt_intern_buf_ptr", [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 16n], 1n]
              ]
            ],
            [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
          ]
        ]
        : [
          sym("progn"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_static_sym_t"]],
            8n,
            [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 2n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]],
            0n,
            [sym("+"), [sym("sym-addr"), "rt_wasm_static_sym_t"], 3n]
          ]
        ]
    ),
    [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
    [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
    [sym("tc-store"), sym("ffi-tramp-prev"), 1n]
  ];
}

/**
 * Compact `rt_b_number_to_string` keeping fast portable `rt_w1n_fmt_u64` while dropping the 2.4 KiB `rt_d_w1n_i100_strs`
 * table and pruning `rt_w1n_fmt_big` when `has-big` is provably false.
 */
// local
function xaBeWasmDietFmtNumRoutines(hasBig: unknown): unknown {
  return [
    [
      sym("routine"),
      "rt_b_number_to_string",
      [[sym("n"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("w"), 7n], 0n],
          [
            sym("let"),
            [
              [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63n]],
              [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3n]]
            ],
            [
              sym("tailcall"),
              "rt_w1n_fmt_u64",
              [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
              [sym("and"), sym("mask"), 1n]
            ]
          ]
        ],
        (
          al_truthy(hasBig)
            ? [
              sym("if"),
              [sym("=="), [sym("and"), sym("w"), 7n], 6n],
              [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
            ]
            : [sym("set!"), sym("w"), sym("w")]
        ),
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ]
  ];
}

/** Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8). */
// local
function xaBeWasmDietStrbufI64Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
          [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n]],
          [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]],
          [sym("buf"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("idx"), sym("i64"), 24n]
        ],
        [
          sym("if"),
          [sym("=="), sym("u"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), 23n],
            [sym("store"), sym("i8"), sym("buf"), 23n, [sym("trunc"), sym("i8"), 48n]]
          ],
          [
            sym("while"),
            [sym("!="), sym("u"), 0n],
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [
              sym("store"),
              sym("i8"),
              sym("buf"),
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
            ],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [sym("store"), sym("i8"), sym("buf"), sym("idx"), [sym("trunc"), sym("i8"), 45n]]
          ]
        ],
        [
          sym("let"),
          [[sym("cnt"), sym("i64"), [sym("-"), 24n, sym("idx")]]],
          [
            sym("let-mv"),
            [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
              [
                sym("memcpy"),
                [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]],
                [sym("ptr+"), sym("buf"), sym("idx")],
                sym("cnt")
              ],
              [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("cnt")]],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
    ]
  ];
}

/** Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed). */
// local
function xaBeWasmDietCrc32cRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_crc32c_sw",
      [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tab"), sym("i64"), [sym("sym-addr"), "rt_wasm_crc32c_tab"]]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0n],
            0n
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 256n],
              [
                sym("let"),
                [[sym("c"), sym("i64"), sym("i")], [sym("k"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), 8n],
                  [
                    sym("set!"),
                    sym("c"),
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("c"), 1n], 0n],
                      [sym("xor"), [sym("shr"), sym("c"), 1n], 2197175160n],
                      [sym("shr"), sym("c"), 1n]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("tab")],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c")]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("set!"), sym("i"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), 256n],
              [
                sym("let*"),
                [
                  [
                    sym("c0"),
                    sym("i64"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("tab")], [sym("shl"), sym("i"), 2n]]
                    ]
                  ],
                  [
                    sym("c1"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c0"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c0"), 255n], 2n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("c2"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c1"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c1"), 255n], 2n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("c3"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c2"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c2"), 255n], 2n]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 1024n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c1")]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 2048n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c2")]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 3072n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c3")]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0n, 1n]
          ]
        ],
        [
          sym("let"),
          [
            [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295n], 4294967295n]],
            [sym("pos"), sym("i64"), 0n],
            [sym("lim4"), sym("i64"), [sym("-"), sym("len"), 3n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("lim4")],
            [
              sym("let*"),
              [
                [
                  sym("w"),
                  sym("i64"),
                  [
                    sym("xor"),
                    sym("crc"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                  ]
                ],
                [
                  sym("t3"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 3072n]],
                      [sym("shl"), [sym("and"), sym("w"), 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t2"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 2048n]],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 8n], 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t1"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 1024n]],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 16n], 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t0"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("tab")],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 24n], 255n], 2n]
                    ]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("crc"),
                [sym("xor"), [sym("xor"), sym("t3"), sym("t2")], [sym("xor"), sym("t1"), sym("t0")]]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("len")],
            [
              sym("let"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                ]
              ],
              [
                sym("set!"),
                sym("crc"),
                [
                  sym("xor"),
                  [sym("shr"), sym("crc"), 8n],
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("tab")],
                      [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255n], 2n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ]
          ],
          [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295n], 4294967295n]]
        ]
      ]
    ]
  ];
}

/** Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks. */
// local
function xaBeWasmDietErrorRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_error",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0n]],
        [sym("call-void"), "rt_restore_heap_regs"],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
        [
          sym("if"),
          [sym("<="), sym("argc"), 0n],
          [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_msg_error"]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("if"),
            [sym(">"), sym("i"), 0n],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_sp"]]
          ],
          [
            sym("let*"),
            [
              [sym("a"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]],
              [
                sym("s"),
                sym("val"),
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7n], 2n],
                  sym("a"),
                  [sym("call"), "rt_b_format_sexp", sym("a")]
                ]
              ]
            ],
            [sym("call-void"), "rt_write_cstr", 2n, sym("s")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
        [sym("sys-void"), sym("exit_group"), 1n],
        [sym("ret")]
      ]
    ]
  ];
}

/** Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise). */
// local
function xaBeWasmDietHasNanRoutines(hasFlt: unknown): unknown {
  if ((!al_truthy(hasFlt))) {
    return [
      [
        sym("routine"),
        "rt_w1d_has_nan",
        [[sym("root_w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_w1d_eq_self_fast",
        [[sym("w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("ret"), 1n]
      ]
    ];
  } else {
    return [
      [
        sym("routine"),
        "rt_wasm_nan_vis",
        [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("vp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
            [sym("vc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]],
            [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16n]]
          ],
          [
            sym("if"),
            [sym(">="), [sym("+"), sym("vl"), sym("vl")], sym("vc")],
            [
              sym("let*"),
              [
                [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("vc"), 64n], 512n, [sym("shl"), sym("vc"), 1n]]],
                [
                  sym("nv"),
                  sym("i64"),
                  [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("nc"), 3n], 3n, 34n, -1n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("nv"), 0n], [sym("u>"), sym("nv"), -4096n]],
                [sym("ret"), -1n]
              ],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 0n], [sym("nm"), sym("i64"), [sym("-"), sym("nc"), 1n]]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), sym("vc")],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("j"), 8n, 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("k"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("sl"),
                            sym("i64"),
                            [sym("and"), [sym("*"), [sym("shr"), sym("k"), 3n], -7046029254386353131n], sym("nm")]
                          ]
                        ],
                        [
                          sym("while"),
                          [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8n, 0n], 0n],
                          [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1n], sym("nm")]]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8n, 0n, sym("k")]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("vc"), 64n],
                [sym("sys-void"), sym("munmap"), sym("vp"), [sym("shl"), sym("vc"), 3n]]
              ],
              [sym("set!"), sym("vp"), sym("nv")],
              [sym("set!"), sym("vc"), sym("nc")],
              [sym("store"), sym("i64"), sym("st"), 0n, sym("vp")],
              [sym("store"), sym("i64"), sym("st"), 8n, sym("vc")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("msk"), sym("i64"), [sym("-"), sym("vc"), 1n]],
              [
                sym("sl"),
                sym("i64"),
                [sym("and"), [sym("*"), [sym("shr"), sym("w"), 3n], -7046029254386353131n], sym("msk")]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8n, 0n]]],
                [sym("if"), [sym("=="), sym("e"), sym("w")], [sym("ret"), 1n]],
                [
                  sym("if"),
                  [sym("=="), sym("e"), 0n],
                  [
                    sym("progn"),
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8n, 0n, sym("w")],
                    [sym("store"), sym("i64"), sym("st"), 16n, [sym("+"), sym("vl"), 1n]],
                    [sym("ret"), 0n]
                  ]
                ],
                [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1n], sym("msk")]]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_wasm_nan_push",
        [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
          [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1n], [sym("!="), sym("tg"), 5n]], [sym("ret"), 0n]],
          [
            sym("let"),
            [
              [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
              [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]],
              [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40n]]
            ],
            [
              sym("if"),
              [sym(">="), sym("sl"), sym("sc")],
              [
                sym("let*"),
                [
                  [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("sc"), 64n], 512n, [sym("shl"), sym("sc"), 1n]]],
                  [
                    sym("ns"),
                    sym("i64"),
                    [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("nc"), 3n], 3n, 34n, -1n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                  [sym("ret"), 1n]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("ns")],
                  [sym("i64->ptr"), sym("sp")],
                  [sym("shl"), sym("sl"), 3n]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("sc"), 64n],
                  [sym("sys-void"), sym("munmap"), sym("sp"), [sym("shl"), sym("sc"), 3n]]
                ],
                [sym("set!"), sym("sp"), sym("ns")],
                [sym("set!"), sym("sc"), sym("nc")],
                [sym("store"), sym("i64"), sym("st"), 24n, sym("sp")],
                [sym("store"), sym("i64"), sym("st"), 32n, sym("sc")]
              ]
            ],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("sl"), 8n, 0n, sym("w")],
            [sym("store"), sym("i64"), sym("st"), 40n, [sym("+"), sym("sl"), 1n]],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_has_nan",
        [[sym("root_w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg0"), sym("i64"), [sym("and"), sym("root_w"), 7n]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("tg0"), 1n], [sym("!="), sym("tg0"), 5n]],
            [sym("ret"), 0n]
          ],
          [
            sym("let*"),
            [
              [sym("vbuf"), sym("ptr"), [sym("alloca"), 512n]],
              [sym("sbuf"), sym("ptr"), [sym("alloca"), 512n]],
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("res"), sym("i64"), 0n]
            ],
            [sym("memset"), sym("vbuf"), [sym("trunc"), sym("i8"), 0n], 512n],
            [sym("store"), sym("i64"), sym("st"), 0n, [sym("ptr->i64"), sym("vbuf")]],
            [sym("store"), sym("i64"), sym("st"), 8n, 64n],
            [sym("store"), sym("i64"), sym("st"), 16n, 0n],
            [sym("store"), sym("i64"), sym("st"), 24n, [sym("ptr->i64"), sym("sbuf")]],
            [sym("store"), sym("i64"), sym("st"), 32n, 64n],
            [sym("store"), sym("i64"), sym("st"), 40n, 1n],
            [sym("store"), sym("i64"), sym("sbuf"), 0n, sym("root_w")],
            [
              sym("while"),
              [sym(">"), [sym("load"), sym("i64"), sym("st"), 40n], 0n],
              [
                sym("let*"),
                [
                  [sym("sl"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("st"), 40n], 1n]],
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("load"), sym("i64"), sym("st"), 24n]],
                      sym("sl"),
                      8n,
                      0n
                    ]
                  ],
                  [sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7n]]
                ],
                [sym("store"), sym("i64"), sym("st"), 40n, sym("sl")],
                [
                  sym("if"),
                  [sym("=="), sym("tg"), 1n],
                  [
                    sym("let"),
                    [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                    [
                      sym("if"),
                      [sym("<"), sym("vr"), 0n],
                      [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("vr"), 0n],
                      [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]]]],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [
                              sym("!="),
                              [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 16n], sym("st")],
                              0n
                            ],
                            [
                              sym("!="),
                              [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 8n], sym("st")],
                              0n
                            ]
                          ],
                          [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tg"), 5n],
                    [
                      sym("let*"),
                      [
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5n]]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 216n],
                        [
                          sym("let"),
                          [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
                          [
                            sym("if"),
                            [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                            [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("sub"), 56n],
                            [sym("=="), sym("sub"), 88n],
                            [sym("=="), sym("sub"), 120n]
                          ],
                          [
                            sym("let"),
                            [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                            [
                              sym("if"),
                              [sym("<"), sym("vr"), 0n],
                              [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("vr"), 0n],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("n"),
                                    sym("i64"),
                                    [
                                      sym("if"),
                                      [sym("=="), sym("sub"), 120n],
                                      [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n],
                                      [sym("load"), sym("i64"), sym("op"), 8n]
                                    ]
                                  ],
                                  [sym("k"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), sym("sub"), 120n],
                                    [
                                      sym("!="),
                                      [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("op"), 8n], sym("st")],
                                      0n
                                    ]
                                  ],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("k"), sym("n")],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("fv"),
                                        sym("f64"),
                                        [
                                          sym("if"),
                                          [sym("=="), sym("sub"), 88n],
                                          [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4n, 16n]],
                                          [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                      [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                                    ]
                                  ],
                                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                ],
                                [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 168n],
                            [
                              sym("let"),
                              [[sym("rh"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]]],
                              [
                                sym("if"),
                                [sym("and"), [sym(">"), [sym("load"), sym("i64"), sym("op"), 8n], 0n], [sym("!="), sym("rh"), 7n]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("call"), "rt_wasm_nan_push", sym("rh"), sym("st")], 0n],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("sub"), 104n], [sym("=="), sym("sub"), 232n]],
                              [
                                sym("let"),
                                [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                [
                                  sym("if"),
                                  [sym("<"), sym("vr"), 0n],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("vr"), 0n],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("n"),
                                        sym("i64"),
                                        [
                                          sym("if"),
                                          [sym("=="), sym("sub"), 104n],
                                          [sym("load"), sym("i64"), sym("op"), 8n],
                                          [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]
                                        ]
                                      ],
                                      [sym("k"), sym("i64"), 0n]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("<"), sym("k"), sym("n")],
                                      [
                                        sym("if"),
                                        [
                                          sym("!="),
                                          [
                                            sym("call"),
                                            "rt_wasm_nan_push",
                                            [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8n, 16n],
                                            sym("st")
                                          ],
                                          0n
                                        ],
                                        [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                      ],
                                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                    ],
                                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("st"), 8n], 64n],
              [
                sym("sys-void"),
                sym("munmap"),
                [sym("load"), sym("i64"), sym("st"), 0n],
                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 8n], 3n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("st"), 32n], 64n],
              [
                sym("sys-void"),
                sym("munmap"),
                [sym("load"), sym("i64"), sym("st"), 24n],
                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 32n], 3n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("res"), 4n],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
            ],
            [sym("ret"), sym("res")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_eq_self_fast",
        [[sym("w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
          [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1n], [sym("!="), sym("tg"), 5n]], [sym("ret"), 1n]],
          [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("w")], 0n], 1n, 0n]]
        ]
      ]
    ];
  }
}

/** Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`. */
// local
function xaBeWasmDietPutRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-u8v") ?? null)) &&
      (!((rtSet.get("rt_b_u8_vec_set") ?? null) === null)))
      ? [
        [
          sym("if"),
          [sym("=="), sym("sub"), 248n],
          [sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
        ]
      ]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-i32v") ?? null)) &&
      (!((rtSet.get("rt_b_i32_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 184n],
          [sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a0
      )
      : a0
  );
  const a2 = (
    (al_truthy((caps.get("has-f32v") ?? null)) &&
      (!((rtSet.get("rt_b_f32_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 88n],
          [sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a1
      )
      : a1
  );
  const a3 = (
    (al_truthy((caps.get("has-f64v") ?? null)) &&
      (!((rtSet.get("rt_b_f64_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 56n],
          [sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a2
      )
      : a2
  );
  const a4 = (
    (al_truthy((caps.get("has-i64v") ?? null)) &&
      (!((rtSet.get("rt_b_i64_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 136n],
          [sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a3
      )
      : a3
  );
  const a5 = (
    ((al_truthy((caps.get("has-vec") ?? null)) ||
        al_truthy((caps.get("has-f64s") ?? null)) ||
        al_truthy((caps.get("has-i64s") ?? null))) &&
      (!((rtSet.get("rt_b_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("sub"), 104n],
            [sym("=="), sym("sub"), 120n],
            [sym("=="), sym("sub"), 152n]
          ],
          [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a4
      )
      : a4
  );
  const a6 = (
    (al_truthy((caps.get("has-map") ?? null)) &&
      (!((rtSet.get("rt_w1d_map_put_unchecked") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 168n],
          [sym("tailcall"), "rt_w1d_map_put_unchecked", sym("col"), sym("k"), sym("v")]
        ],
        a5
      )
      : a5
  );
  return [
    sym("routine"),
    "rt_b_put",
    [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      (
        (a6 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a6
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_put"], sym("w")]
    ]
  ];
}

/** Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`. */
// local
function xaBeWasmDietAtRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-u8v") ?? null)) &&
      (!((rtSet.get("rt_b_u8_vec_ref") ?? null) === null)))
      ? [
        [
          sym("if"),
          [sym("=="), sym("sub"), 248n],
          [sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
        ]
      ]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-i32v") ?? null)) &&
      (!((rtSet.get("rt_b_i32_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 184n],
          [sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
        ],
        a0
      )
      : a0
  );
  const a2 = (
    (al_truthy((caps.get("has-f32v") ?? null)) &&
      (!((rtSet.get("rt_b_f32_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 88n],
          [sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
        ],
        a1
      )
      : a1
  );
  const a3 = (
    (al_truthy((caps.get("has-f64v") ?? null)) &&
      (!((rtSet.get("rt_b_f64_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 56n],
          [sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
        ],
        a2
      )
      : a2
  );
  const a4 = (
    (al_truthy((caps.get("has-i64v") ?? null)) &&
      (!((rtSet.get("rt_b_i64_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 136n],
          [sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
        ],
        a3
      )
      : a3
  );
  const a5 = (
    (al_truthy((caps.get("has-slice") ?? null)) &&
      (!((rtSet.get("rt_b_slice_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 200n],
          [sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
        ],
        a4
      )
      : a4
  );
  const a6 = (
    (al_truthy((caps.get("has-i64s") ?? null)) &&
      (!((rtSet.get("rt_w1d_raws_at") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 152n],
          [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1n]
        ],
        a5
      )
      : a5
  );
  const a7 = (
    (al_truthy((caps.get("has-f64s") ?? null)) &&
      (!((rtSet.get("rt_w1d_raws_at") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 120n],
          [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0n]
        ],
        a6
      )
      : a6
  );
  const a8 = (
    (al_truthy((caps.get("has-vec") ?? null)) && (!((rtSet.get("rt_b_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 104n],
          [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
        ],
        a7
      )
      : a7
  );
  return [
    sym("routine"),
    "rt_b_at",
    [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [
        sym("if"),
        [sym("=="), sym("tg"), 2n],
        [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 1n], [sym("=="), sym("w"), 7n]],
        [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
      ],
      (
        (a8 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a8
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_at"], sym("w")]
    ]
  ];
}

/** Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible. */
// local
function xaBeWasmDietStrRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-f64") ?? null)) &&
      (!((rtSet.get("rt_b_f64_to_str") ?? null) === null)))
      ? [[sym("if"), [sym("=="), sym("sub"), 216n], [sym("tailcall"), "rt_b_f64_to_str", sym("x")]]]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-slice") ?? null)) &&
      (!((rtSet.get("rt_b_slice_to_string") ?? null) === null)))
      ? cons(
        [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_b_slice_to_string", sym("x")]],
        a0
      )
      : a0
  );
  return [
    sym("routine"),
    "rt_b_str",
    [[sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), sym("x")]],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
        [sym("tailcall"), "rt_b_number_to_string", sym("x")]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 3n], [sym("=="), sym("w"), 7n]],
        [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
      ],
      (
        (a1 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a1
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_b_format_sexp", sym("x")]
    ]
  ];
}

/** Subtype-pruned `rt_w1d_fmt_inner` omitting `rt_b_f64_to_str` / `rt_f64_box` when `has-f64` is nil. */
// local
function xaBeWasmDietFmtInnerRoutine(caps: unknown, rtSet: unknown): unknown {
  const f64Arm = (
    (al_truthy((caps.get("has-f64") ?? null)) &&
      (!((rtSet.get("rt_b_f64_to_str") ?? null) === null)))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 216n],
        [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
      ]
      : [sym("set!"), sym("sub"), sym("sub")]
  );
  const rawsArm = (
    ((al_truthy((caps.get("has-f64s") ?? null)) || al_truthy((caps.get("has-i64s") ?? null))) &&
      (!((rtSet.get("rt_w1d_i64_to_val") ?? null) === null)))
      ? [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
            [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
            [sym("tot"), sym("i64"), 2n],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("if"),
              [sym(">"), sym("i"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("if"),
                    [sym("=="), sym("i"), 0n],
                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8n],
                    (
                      (al_truthy((caps.get("has-f64s") ?? null)) && (!((rtSet.get("rt_f64_box") ?? null) === null)))
                        ? [
                          sym("if"),
                          [sym("=="), sym("sub"), 120n],
                          [
                            sym("call"),
                            "rt_f64_box",
                            [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                          ],
                          [
                            sym("call"),
                            "rt_w1d_i64_to_val",
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                          ]
                        ]
                        : [
                          sym("call"),
                          "rt_w1d_i64_to_val",
                          [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                        ]
                    )
                  ]
                ],
                [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
              ],
              [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
              [
                sym("set!"),
                sym("tot"),
                [
                  sym("+"),
                  sym("tot"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("set!"),
            sym("rchunks"),
            [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
          ],
          [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
        ]
      ]
      : [sym("set!"), sym("sub"), sym("sub")]
  );
  return [
    sym("routine"),
    "rt_w1d_fmt_inner",
    [[sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("data"), "rt_d_nil"]]],
      [
        sym("if"),
        [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
        [sym("ret"), [sym("data"), "rt_d_t"]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
        [sym("tailcall"), "rt_b_number_to_string", sym("x")]
      ],
      [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0n]],
      [sym("if"), [sym("=="), sym("tg"), 3n], [sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]],
      [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
      [sym("if"), [sym("=="), sym("tg"), 1n], [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
      [
        sym("if"),
        [sym("=="), sym("tg"), 5n],
        [
          sym("let*"),
          [
            [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5n]],
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0n]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
          ],
          f64Arm,
          [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1n]],
          [
            sym("if"),
            [sym("=="), sym("sub"), 168n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_map_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 136n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_i64v_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 56n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_f64v_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 88n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_f32v_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 184n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_i32v_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 248n],
            [
              sym("tailcall"),
              "rt_w1d_fmt_tag_len",
              [sym("data"), "rt_d_fmt_u8v_pfx"],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
            ]
          ],
          [sym("if"), [sym("=="), sym("sub"), 176n], [sym("ret"), [sym("data"), "rt_d_fmt_fut"]]],
          [
            sym("if"),
            [sym("=="), sym("sub"), 72n],
            [
              sym("let*"),
              [
                [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
                [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("shr"), sym("pv"), 32n]]],
                [sym("ls"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("and"), sym("pv"), 4294967295n]]],
                [
                  sym("s1"),
                  sym("val"),
                  [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
                ],
                [sym("s2"), sym("val"), [sym("call"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_dotch"]]],
                [sym("s3"), sym("val"), [sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
              ],
              [sym("tailcall"), "rt_str_append2", sym("s3"), [sym("data"), "rt_d_fmt_gt"]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 104n],
            [
              sym("let"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
                [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
                [sym("tot"), sym("i64"), 2n],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("if"),
                  [sym(">"), sym("i"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                    [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                  ],
                  [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                  [
                    sym("set!"),
                    sym("tot"),
                    [
                      sym("+"),
                      sym("tot"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ],
              [
                sym("set!"),
                sym("rchunks"),
                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
              ],
              [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
            ]
          ],
          rawsArm
        ]
      ],
      [sym("ret"), [sym("data"), "rt_d_obj_str"]]
    ]
  ];
}

/** Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`. */
// local
function xaBeWasmDietNoF64One(nm: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("a"), sym("val")], [sym("b"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("call-void"), "rt_err_not_num"],
    [sym("ret"), [null]]
  ];
}

/** Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false. */
// local
function xaBeWasmDietNoF64Arith(rtSet: unknown): unknown {
  const r0 = (
    (!((rtSet.get("rt_b_f64_div") ?? null) === null))
      ? [xaBeWasmDietNoF64One("rt_b_f64_div")]
      : null
  );
  const r1 = (
    (!((rtSet.get("rt_b_f64_mul") ?? null) === null))
      ? cons(xaBeWasmDietNoF64One("rt_b_f64_mul"), r0)
      : r0
  );
  const r2 = (
    (!((rtSet.get("rt_b_f64_sub") ?? null) === null))
      ? cons(xaBeWasmDietNoF64One("rt_b_f64_sub"), r1)
      : r1
  );
  if ((!((rtSet.get("rt_b_f64_add") ?? null) === null))) {
    return cons(xaBeWasmDietNoF64One("rt_b_f64_add"), r2);
  } else {
    return r2;
  }
}

/**
 * Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
 * dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
 */
// local
function xaBeWasmDietHamtRoutines(rtSet: unknown): unknown {
  const hasErr = al_bool((!((rtSet.get("rt_w1d_err_not_map_val") ?? null) === null)));
  const p0 = (
    (al_truthy(hasErr) && (!((rtSet.get("rt_w1d_map_put_slow") ?? null) === null)))
      ? [
        [
          sym("routine"),
          "rt_w1d_map_put_unchecked",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
        ],
        [
          sym("routine"),
          "rt_b_map_put",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                  168n
                ]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
          ]
        ],
        [
          sym("routine"),
          "rt_fbip_map_put",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
        ]
      ]
      : null
  );
  const g0 = (
    (al_truthy(hasErr) && (!((rtSet.get("rt_w1d_map_find_slow") ?? null) === null)))
      ? [
        [
          sym("routine"),
          "rt_b_map_get_raw",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [
              [
                sym("r"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11n]
              ]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 1n]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_has_raw",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [
              [
                sym("r"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11n]
              ]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 2n]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_get",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 168n]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_has",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 168n]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
          ]
        ]
      ]
      : null
  );
  return xaAppendFast(p0, g0);
}

/** Keep only Alien-S override forms whose routine name was retained in shaken `rt-set`. */
export function xaBeWasmFilterPresentForms(forms: unknown, rtSet: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const nm = xaAirRtRoutineName(f);
    return xaBeWasmFilterPresentForms(tail(forms), rtSet, (((rtSet.get(nm) ?? null) === null) ? acc : cons(f, acc)));
  }
}

/** Assemble all compact Wasm32 runtime overrides gated on presence in `rt-set` and closed-world `caps`. */
export function xaBeWasmRtDietOverrides(caps: unknown, rtSet: unknown): unknown {
  const usesSyms = al_bool((!((caps.get("uses-syms") ?? null) === null)));
  const usesHeap = al_bool((!((caps.get("uses-heap") ?? null) === null)));
  const hasCstrNum = al_bool((!((rtSet.get("rt_cstr_to_num") ?? null) === null)));
  const hasBig = (
    al_bool((!((caps.get("has-big") ?? null) === null))) &&
    al_bool((!((rtSet.get("rt_w1n_fmt_big") ?? null) === null)))
  );
  const hasFlt = (
    al_bool((!((caps.get("has-f64") ?? null) === null))) ||
    (
      al_bool((!((caps.get("has-f64v") ?? null) === null))) ||
      (
        al_bool((!((caps.get("has-f32v") ?? null) === null))) ||
        al_bool((!((caps.get("has-f64s") ?? null) === null)))
      )
    )
  );
  const r0 = cons(
    [
      sym("routine"),
      "rt_restore_heap_regs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    cons(
      xaBeWasmDietInitTcRoutine(usesSyms, usesHeap),
      xaAppendFast(
        xaBeWasmDietGcHooks(usesSyms, rtSet),
        xaAppendFast(xaBeWasmDietHamtRoutines(rtSet), xaBeWasmDietSymRoutines(hasCstrNum))
      )
    )
  );
  const r0b = (al_truthy(hasFlt) ? r0 : xaAppendFast(xaBeWasmDietNoF64Arith(rtSet), r0));
  const r0c = (
    ((!((rtSet.get("rt_f64_parse_fast_raw") ?? null) === null)) &&
      (!((rtSet.get("rt_w1n_f64_parse_general") ?? null) === null)))
      ? cons(
        [
          sym("routine"),
          "rt_f64_parse_fast_raw",
          [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
        ],
        r0b
      )
      : r0b
  );
  const r1 = (
    ((!((rtSet.get("rt_b_number_to_string") ?? null) === null)) &&
      (!((rtSet.get("rt_w1n_fmt_u64") ?? null) === null)))
      ? xaAppendFast(xaBeWasmDietFmtNumRoutines(hasBig), r0c)
      : r0c
  );
  const r2 = (
    (!((rtSet.get("rt_w1d_strbuf_push_i64") ?? null) === null))
      ? xaAppendFast(xaBeWasmDietStrbufI64Routines(), r1)
      : r1
  );
  const r3 = (
    (!((rtSet.get("rt_crc32c_sw") ?? null) === null))
      ? xaAppendFast(xaBeWasmDietCrc32cRoutines(), r2)
      : r2
  );
  const r4 = (
    ((!((rtSet.get("rt_b_error") ?? null) === null)) &&
      (!((rtSet.get("rt_b_format_sexp") ?? null) === null)))
      ? xaAppendFast(xaBeWasmDietErrorRoutines(), r3)
      : r3
  );
  const r5 = (
    (!((rtSet.get("rt_w1d_has_nan") ?? null) === null))
      ? xaAppendFast(xaBeWasmDietHasNanRoutines(hasFlt), r4)
      : r4
  );
  const r6 = (
    ((!((rtSet.get("rt_b_put") ?? null) === null)) &&
      (!((rtSet.get("rt_w1d_err_expects_val") ?? null) === null)))
      ? cons(xaBeWasmDietPutRoutine(caps, rtSet), r5)
      : r5
  );
  const r7 = (
    ((!((rtSet.get("rt_b_at") ?? null) === null)) &&
      (!((rtSet.get("rt_w1d_err_expects_val") ?? null) === null)) &&
      (!((rtSet.get("rt_b_char_code_at") ?? null) === null)) &&
      (!((rtSet.get("rt_b_nth") ?? null) === null)))
      ? cons(xaBeWasmDietAtRoutine(caps, rtSet), r6)
      : r6
  );
  const r8 = (
    ((!((rtSet.get("rt_b_str") ?? null) === null)) &&
      (!((rtSet.get("rt_b_number_to_string") ?? null) === null)) &&
      (!((rtSet.get("rt_b_symbol_to_string") ?? null) === null)) &&
      (!((rtSet.get("rt_b_format_sexp") ?? null) === null)))
      ? cons(xaBeWasmDietStrRoutine(caps, rtSet), r7)
      : r7
  );
  if (((!((rtSet.get("rt_w1d_fmt_inner") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_fmt_sym") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_fmt_list") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_fmt_tag_len") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_quote_bytes") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_join_rev_chunks") ?? null) === null)) &&
    (!((rtSet.get("rt_w1d_u64_to_str") ?? null) === null)))) {
    return cons(xaBeWasmDietFmtInnerRoutine(caps, rtSet), r8);
  } else {
    return r8;
  }
}

/** Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types. */
// local
function xaBeWasmPconstWrap(v: unknown, ty: unknown): unknown {
  if (al_equal(ty, "b1")) {
    if ((al_mod(v, 2n) === 0n)) {
      return 0n;
    } else {
      return 1n;
    }
  } else if (al_equal(ty, "i8")) {
    const u = al_mod(v, 256n);
    if ((u >= 128n)) {
      return (u - 256n);
    } else {
      return u;
    }
  } else if (al_equal(ty, "i16")) {
    const u = al_mod(v, 65536n);
    if ((u >= 32768n)) {
      return (u - 65536n);
    } else {
      return u;
    }
  } else if (al_equal(ty, "i32")) {
    const u = al_mod(v, 4294967296n);
    if ((u >= 2147483648n)) {
      return (u - 4294967296n);
    } else {
      return u;
    }
  } else if ((al_equal(ty, "i64") || al_equal(ty, "ptr") || al_equal(ty, "val"))) {
    return xaObjWasmNormI64(v);
  } else {
    return null;
  }
}

/** AIR type name of operand `op` using function value table `valtbl`. */
// local
function xaBeWasmPconstOpty(op: unknown, valtbl: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeWasmVty(xaAirVOpArg1(op), valtbl);
  } else {
    return xaBeWasmTyname(xaAirVOpType(op, null));
  }
}

/** Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil. */
// local
function xaBeWasmPconstOf(op: unknown, cm: unknown): unknown {
  const tg = xaAirVOpTag(op);
  if (al_eq(tg, sym("imm-i"))) {
    const v = xaAirVOpArg1(op);
    if (numberp(v)) {
      return xaObjWasmNormI64(v);
    } else {
      return null;
    }
  } else if (al_eq(tg, sym("var"))) {
    return (cm.get(xaAirVOpArg1(op)) ?? null);
  } else {
    return null;
  }
}

/** Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics. */
// local
function xaBeWasmPconstBin(op: unknown, ins: unknown, args: unknown, cm: unknown): unknown {
  const a = xaBeWasmPconstOf(nth(0n, args), cm);
  const b = xaBeWasmPconstOf(nth(1n, args), cm);
  const dt = xaBeWasmTyname(xaAirVDstType(head(xaAirInstDsts(ins))));
  const cmpP = (
    al_equal(op, "l.eq") ||
    (
      al_equal(op, "l.ne") ||
      (
        al_equal(op, "l.lt") ||
        (al_equal(op, "l.le") || (al_equal(op, "l.gt") || al_equal(op, "l.ge")))
      )
    )
  );
  if ((al_equal(op, "l.and") && ((numberp(a) && (a === 0n)) || (numberp(b) && (b === 0n))))) {
    return 0n;
  } else if ((al_equal(op, "l.or") &&
    al_equal(dt, "b1") &&
    ((numberp(a) && (!(xaObjWasmNormI32(a) === 0n))) ||
      (numberp(b) && (!(xaObjWasmNormI32(b) === 0n)))))) {
    return 1n;
  } else if (((!numberp(a)) || (!numberp(b)))) {
    return null;
  } else if (al_truthy(cmpP)) {
    const wa = xaObjWasmNormI64(a);
    const wb = xaObjWasmNormI64(b);
    if (al_equal(op, "l.eq")) {
      if ((wa === wb)) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(op, "l.ne")) {
      if ((!(wa === wb))) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(op, "l.lt")) {
      if ((wa < wb)) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(op, "l.le")) {
      if ((wa <= wb)) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(op, "l.gt")) {
      if ((wa > wb)) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      if ((wa >= wb)) {
        return 1n;
      } else {
        return 0n;
      }
    }
  } else if (al_equal(dt, "b1")) {
    const ba = xaObjWasmNormI32(a);
    const bb = xaObjWasmNormI32(b);
    if (al_equal(op, "l.and")) {
      return xaObjWasmNormI32((ba & bb));
    } else if (al_equal(op, "l.or")) {
      return xaObjWasmNormI32((ba | bb));
    } else if (al_equal(op, "l.xor")) {
      return xaObjWasmNormI32((ba ^ bb));
    } else {
      return null;
    }
  } else {
    const wa = xaBeWasmPconstWrap(a, dt);
    const wb = xaBeWasmPconstWrap(b, dt);
    if (((wa === null) || (wb === null))) {
      return null;
    } else if (al_equal(op, "l.add")) {
      return xaBeWasmPconstWrap((wa + wb), dt);
    } else if (al_equal(op, "l.sub")) {
      return xaBeWasmPconstWrap((wa - wb), dt);
    } else if ((al_equal(op, "l.and") && al_truthy(xaBeA64FixnumFits(wa)) && al_truthy(xaBeA64FixnumFits(wb)))) {
      return xaBeWasmPconstWrap((wa & wb), dt);
    } else if ((al_equal(op, "l.or") && al_truthy(xaBeA64FixnumFits(wa)) && al_truthy(xaBeA64FixnumFits(wb)))) {
      return xaBeWasmPconstWrap((wa | wb), dt);
    } else if ((al_equal(op, "l.xor") && al_truthy(xaBeA64FixnumFits(wa)) && al_truthy(xaBeA64FixnumFits(wb)))) {
      return xaBeWasmPconstWrap((wa ^ wb), dt);
    } else {
      return null;
    }
  }
}

/** Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil. */
// local
function xaBeWasmPconstInst(ins: unknown, cm: unknown, valtbl: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if (al_equal(op, "l.tc.load")) {
    const ty = xaBeWasmImmType(args);
    const rem = ((ty === null) ? args : tail(args));
    const sn = xaAirVTcSlotName(head(rem));
    if (pairp(tail(rem))) {
      return null;
    } else if (al_equal(sn, "base")) {
      return 4096n;
    } else if (al_equal(sn, "sandbox")) {
      return 0n;
    } else {
      return null;
    }
  } else if (al_equal(op, "l.cpu.has")) {
    return 0n;
  } else if ((al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc"))) {
    const ty = xaBeWasmImmType(args);
    const rem = ((ty === null) ? args : tail(args));
    const ba = xaBeWasmPconstOf(nth(0n, rem), cm);
    const oa = (pairp(tail(rem)) ? xaBeWasmPconstOf(nth(1n, rem), cm) : 0n);
    if ((numberp(ba) && numberp(oa) && (xaObjWasmNormI64((ba + oa)) === 4416n))) {
      return 0n;
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.i64.to.ptr") || al_equal(op, "l.ptr.to.i64") || al_equal(op, "h.refine"))) {
    return xaBeWasmPconstOf(head(args), cm);
  } else if ((al_equal(op, "l.zext") || al_equal(op, "l.sext") || al_equal(op, "l.trunc"))) {
    const ty = xaBeWasmImmType(args);
    const src = ((ty === null) ? head(args) : nth(1n, args));
    const v = xaBeWasmPconstOf(src, cm);
    const dt = xaBeWasmTyname(xaAirVDstType(head(xaAirInstDsts(ins))));
    const sty = xaBeWasmPconstOpty(src, valtbl);
    if ((!numberp(v))) {
      return null;
    } else if ((v === 0n)) {
      return 0n;
    } else if ((al_equal(op, "l.sext") && al_equal(sty, "b1"))) {
      if ((v === 1n)) {
        return -1n;
      } else {
        return null;
      }
    } else if ((v === 1n)) {
      return xaBeWasmPconstWrap(1n, dt);
    } else {
      return null;
    }
  } else if (al_equal(op, "l.not")) {
    const d = head(xaAirInstDsts(ins));
    const dt = xaBeWasmTyname(xaAirVDstType(d));
    const v = xaBeWasmPconstOf(head(args), cm);
    if ((al_equal(dt, "b1") && numberp(v))) {
      if ((v === 0n)) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return null;
    }
  } else if (al_equal(op, "l.select")) {
    const c = xaBeWasmPconstOf(nth(0n, args), cm);
    if (numberp(c)) {
      const v = xaBeWasmPconstOf(((c === 0n) ? nth(2n, args) : nth(1n, args)), cm);
      if (numberp(v)) {
        return xaBeWasmPconstWrap(v, xaBeWasmTyname(xaAirVDstType(head(xaAirInstDsts(ins)))));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge"))) {
    return xaBeWasmPconstBin(op, ins, args, cm);
  } else {
    return null;
  }
}

/** Scan instructions `i..n-1` of a block, recording constant results into `cm`. */
// local
function xaBeWasmPconstInsts(insts: unknown, i: unknown, n: unknown, cm: unknown, valtbl: unknown): unknown {
  if ((i >= n)) {
    return cm;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const v = ((pairp(ds) && (tail(ds) === null)) ? xaBeWasmPconstInst(ins, cm, valtbl) : null);
    return xaBeWasmPconstInsts(insts, al_wrap((i + 1n)), n, ((v === null) ? cm : mapPut(cm, xaAirVDstName(head(ds)), v)), valtbl);
  }
}

/** Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params). */
// local
function xaBeWasmPconstBlks(blks: unknown, bi: unknown, nb: unknown, cm: unknown, valtbl: unknown): unknown {
  if ((bi >= nb)) {
    return cm;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    return xaBeWasmPconstBlks(blks, al_wrap((bi + 1n)), nb, xaBeWasmPconstInsts(insts, 0n, xaAirVNinsts(insts), cm, valtbl), valtbl);
  }
}

/** Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`. */
// local
function xaBeWasmPruneFoldBlks(blks: unknown, bi: unknown, nb: unknown, cm: unknown, acc: unknown, folded: unknown): unknown {
  if ((bi >= nb)) {
    return cons(acc, folded);
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const tm = xaAirBlkTerm(b);
    if (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br"))) {
      const args = xaAirTermArgs(tm);
      const cv = xaBeWasmPconstOf(nth(0n, args), cm);
      if (numberp(cv)) {
        const tgt = ((cv === 0n) ? nth(2n, args) : nth(1n, args));
        const ntm = xaAirMkTerm("jump", [tgt], null, xaAirTermAttrs(tm));
        const nb1 = xaAirMkBlk(
          xaAirBlkId(b),
          xaAirBlkName(b),
          xaAirBlkParams(b),
          xaAirBlkInsts(b),
          ntm,
          xaAirBlkAttrs(b)
        );
        return xaBeWasmPruneFoldBlks(blks, al_wrap((bi + 1n)), nb, cm, cons(nb1, acc), true);
      } else {
        return xaBeWasmPruneFoldBlks(blks, al_wrap((bi + 1n)), nb, cm, cons(b, acc), folded);
      }
    } else {
      return xaBeWasmPruneFoldBlks(blks, al_wrap((bi + 1n)), nb, cm, cons(b, acc), folded);
    }
  }
}

/** Index block list by block name. */
// local
function xaBeWasmPruneBlkMap(blks: unknown, m: unknown): unknown {
  if ((blks === null)) {
    return m;
  } else {
    return xaBeWasmPruneBlkMap(tail(blks), mapPut(m, xaAirBlkName(head(blks)), head(blks)));
  }
}

/** BFS marking every block name reachable from `wl`. */
// local
function xaBeWasmPruneReach(wl: unknown, seen: unknown, bmap: unknown): unknown {
  if ((wl === null)) {
    return seen;
  } else if ((!((seen.get(head(wl)) ?? null) === null))) {
    return xaBeWasmPruneReach(tail(wl), seen, bmap);
  } else {
    const b = (bmap.get(head(wl)) ?? null);
    const succs = ((b === null) ? null : xaBeWasmTermSuccs(xaAirBlkTerm(b)));
    return xaBeWasmPruneReach(xaRevPrepend(succs, tail(wl)), mapPut(seen, head(wl), true), bmap);
  }
}

/** Filter block list to those present in `seen`, preserving original order. */
// local
function xaBeWasmPruneKeepBlks(blks: unknown, seen: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else {
    const b = head(blks);
    return xaBeWasmPruneKeepBlks(tail(blks), seen, (((seen.get(xaAirBlkName(b)) ?? null) === null) ? acc : cons(b, acc)));
  }
}

/** True when an instruction is pure and safe to delete if its single result has zero uses. */
// local
function xaBeWasmPruneDceOpP(ins: unknown, cm: unknown, valtbl: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  if ((al_equal(op, "l.tc.load") ||
    al_equal(op, "l.cpu.has") ||
    al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.mul") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.ult") ||
    al_equal(op, "l.ule") ||
    al_equal(op, "l.ugt") ||
    al_equal(op, "l.uge") ||
    al_equal(op, "l.not") ||
    al_equal(op, "l.neg") ||
    al_equal(op, "l.select") ||
    al_equal(op, "l.zext") ||
    al_equal(op, "l.sext") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.i64.to.ptr") ||
    al_equal(op, "l.ptr.to.i64") ||
    al_equal(op, "l.val.bits") ||
    al_equal(op, "l.val.from.i64") ||
    al_equal(op, "h.refine") ||
    al_equal(op, "h.const"))) {
    return true;
  } else if ((al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc"))) {
    return al_bool((!(xaBeWasmPconstInst(ins, cm, valtbl) === null)));
  } else {
    return null;
  }
}

/** Drop dead pure instructions in one block whose single destination has zero uses in `uses`. */
// local
function xaBeWasmPruneDceInsts(insts: unknown, i: unknown, n: unknown, uses: unknown, cm: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dropP = (
      pairp(ds)
        ? (
          (tail(ds) === null)
            ? (
              ((uses.get(xaAirVDstName(head(ds))) ?? null) === null)
                ? xaBeWasmPruneDceOpP(ins, cm, valtbl)
                : null
            )
            : null
        )
        : null
    );
    return xaBeWasmPruneDceInsts(insts, al_wrap((i + 1n)), n, uses, cm, valtbl, (al_truthy(dropP) ? acc : cons(ins, acc)));
  }
}

/** Run one DCE sweep across block list `blks`. */
// local
function xaBeWasmPruneDcePass(blks: unknown, uses: unknown, cm: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else {
    const b = head(blks);
    const insts = xaAirBlkInsts(b);
    const ni = xaBeWasmPruneDceInsts(insts, 0n, xaAirVNinsts(insts), uses, cm, valtbl, null);
    const nb1 = xaAirMkBlk(
      xaAirBlkId(b),
      xaAirBlkName(b),
      xaAirBlkParams(b),
      xaAirListToVec(ni),
      xaAirBlkTerm(b),
      xaAirBlkAttrs(b)
    );
    return xaBeWasmPruneDcePass(tail(blks), uses, cm, valtbl, cons(nb1, acc));
  }
}

/** Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks. */
export function xaBeWasmPruneFn(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blks);
  const valtbl = xaAirFnValtbl(fn);
  if ((nb <= 0n)) {
    return fn;
  } else {
    const cm = xaBeWasmPconstBlks(blks, 0n, nb, new Map(), valtbl);
    const fr = ((al_len(cm) === 0n) ? cons(null, null) : xaBeWasmPruneFoldBlks(blks, 0n, nb, cm, null, null));
    if ((!al_truthy(tail(fr)))) {
      return fn;
    } else {
      const blks1 = reverse(head(fr));
      const bmap = xaBeWasmPruneBlkMap(blks1, new Map());
      const seen = xaBeWasmPruneReach([xaAirBlkName(head(blks1))], new Map(), bmap);
      const kept = xaBeWasmPruneKeepBlks(blks1, seen, null);
      const v1 = xaAirListToVec(kept);
      const u1 = xaBeWasmKconstUses(v1, 0n, xaAirVNblks(v1), new Map());
      const k2 = xaBeWasmPruneDcePass(kept, u1, cm, valtbl, null);
      const v2 = xaAirListToVec(k2);
      const u2 = xaBeWasmKconstUses(v2, 0n, xaAirVNblks(v2), new Map());
      const k3 = xaBeWasmPruneDcePass(k2, u2, cm, valtbl, null);
      return xaAirMkFn(
        xaAirFnName(fn),
        xaAirFnParams(fn),
        xaAirFnRets(fn),
        xaAirFnEffects(fn),
        xaAirFnCaps(fn),
        xaAirListToVec(k3),
        valtbl,
        xaAirFnValord(fn),
        xaAirFnBlkidx(fn),
        xaAirFnAttrs(fn)
      );
    }
  }
}

/** True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use. */
// local
function xaBeWasmTreeableOpP(op: unknown): unknown {
  return xaBeWasmStrCase(
    op,
    ("l.add"(
      "l.sub",
      "l.mul",
      "l.and",
      "l.or",
      "l.xor",
      "l.eq",
      "l.ne",
      "l.lt",
      "l.le",
      "l.gt",
      "l.ge",
      "l.ult",
      "l.ule",
      "l.ugt",
      "l.uge",
      "l.shl",
      "l.shr",
      "l.sar",
      "l.not",
      "l.neg",
      "l.clz",
      "l.ctz",
      "l.popcnt",
      "l.zext",
      "l.sext",
      "l.trunc",
      "l.bitcast",
      "l.fadd",
      "l.fsub",
      "l.fmul",
      "l.fdiv",
      "l.fsqrt",
      "l.cvt.f64.i64",
      "l.cvt.f32.f64",
      "l.cvt.f64.f32",
      "l.tag",
      "l.addr",
      "l.fix.word",
      "l.val.bits",
      "l.ptr.to.i64",
      "l.i64.to.ptr",
      "l.val.from.i64",
      "h.refine",
      "l.select",
      "l.rotr32",
      "l.alloca",
      "l.sym.addr",
      "v.add",
      "v.sub",
      "v.mul",
      "v.div",
      "v.sqrt",
      "v.min",
      "v.max",
      "v.and",
      "v.or",
      "v.xor",
      "v.cmpeq",
      "v.cmpgt"
    ))(true),
    else_(null)
  );
}

/** Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing. */
// local
function xaBeWasmTreeableInstP(op: unknown, dty: unknown): unknown {
  return (
    al_truthy(xaBeWasmTreeableOpP(op))
      ? (
        al_bool((!(al_equal(op, "v.mul") && pairp(dty) && al_equal(al_str(nth(1n, dty)), "i8")))) &&
        al_bool((!((al_equal(op, "v.min") || al_equal(op, "v.max")) &&
          pairp(dty) &&
          al_equal(al_str(nth(1n, dty)), "i64"))))
      )
      : null
  );
}

/** True when an instruction is a safepoint barrier for expression treeing. */
// local
function xaBeWasmTreeBarrierP(op: unknown): unknown {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.clo") ||
          (
            al_equal(op, "h.mv.call") ||
            (
              al_equal(op, "call.ext") ||
              (
                al_equal(op, "call.ext.raw") ||
                (
                  al_equal(op, "h.clo.new") ||
                  (
                    al_equal(op, "l.alloc") ||
                    (
                      al_equal(op, "l.alloc.fill") ||
                      (al_equal(op, "h.arena.enter") || al_equal(op, "h.arena.exit"))
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/** True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses). */
// local
function xaBeWasmTreePreBarrierP(op: unknown): unknown {
  return (
    al_equal(op, "l.alloc") ||
    (al_equal(op, "l.alloc.fill") || (al_equal(op, "h.clo.new") || al_equal(op, "h.arena.exit")))
  );
}

/** Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`. */
// local
function xaBeWasmTreeRecUses(vs: unknown, bi: unknown, ep: unknown, st: unknown): unknown {
  if ((vs === null)) {
    return st;
  } else {
    const v = head(vs);
    const uc = nth(0n, st);
    const c = (uc.get(v) ?? null);
    return xaBeWasmTreeRecUses(tail(vs), bi, ep, [
      mapPut(uc, v, ((c === null) ? 1n : al_wrap((c + 1n)))),
      mapPut(nth(1n, st), v, bi),
      mapPut(nth(2n, st), v, ep)
    ]);
  }
}

/** Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses. */
// local
function xaBeWasmTreeScanInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, ep: unknown, ust: unknown, dst: unknown): unknown {
  if ((i >= n)) {
    return [ep, ust, dst];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ep0 = (al_truthy(xaBeWasmTreePreBarrierP(op)) ? al_wrap((ep + 1n)) : ep);
    const ust1 = xaBeWasmTreeRecUses(xaBeWasmOpsVars(xaAirInstArgs(ins), null), bi, ep0, ust);
    const ep1 = (al_truthy(xaBeWasmTreeBarrierP(op)) ? al_wrap((ep0 + 1n)) : ep0);
    const ds = xaAirInstDsts(ins);
    const dst1 = (
      (pairp(ds) &&
        (tail(ds) === null) &&
        al_truthy(xaBeWasmTreeableInstP(op, xaAirVDstType(head(ds)))))
        ? (() => {
          const nm = xaAirVDstName(head(ds));
          return [mapPut(nth(0n, dst), nm, bi), mapPut(nth(1n, dst), nm, ep1), mapPut(nth(2n, dst), nm, ins)];
        })()
        : dst
    );
    return xaBeWasmTreeScanInsts(insts, al_wrap((i + 1n)), n, bi, ep1, ust1, dst1);
  }
}

/** Scan all blocks for single-use same-block same-epoch treeable expressions. */
// local
function xaBeWasmTreeScanBlks(blks: unknown, bi: unknown, nb: unknown, ust: unknown, dst: unknown): unknown {
  if ((bi >= nb)) {
    return cons(ust, dst);
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const r = xaBeWasmTreeScanInsts(insts, 0n, xaAirVNinsts(insts), bi, 0n, ust, dst);
    const tm = xaAirBlkTerm(b);
    const ep = nth(0n, r);
    const ust1 = (
      (tm === null)
        ? nth(1n, r)
        : (() => {
          const op = al_str(xaAirTermOp(tm));
          const args = xaAirTermArgs(tm);
          const u0 = xaBeWasmTreeRecUses(xaBeWasmOpsVars(args, null), bi, ep, nth(1n, r));
          if ((al_equal(op, "switch") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var")))) {
            return xaBeWasmTreeRecUses([xaAirVOpArg1(head(args))], bi, ep, u0);
          } else {
            return u0;
          }
        })()
    );
    return xaBeWasmTreeScanBlks(blks, al_wrap((bi + 1n)), nb, ust1, nth(2n, r));
  }
}

/** Filter candidate defs `ks` to valid treed instructions `(name -> ins)`. */
// local
function xaBeWasmTreeSelect(ks: unknown, ucnt: unknown, ublk: unknown, uep: unknown, dblk: unknown, dep: unknown, dins: unknown, kc: unknown, srm: unknown, slots: unknown, out: unknown): unknown {
  if ((ks === null)) {
    return out;
  } else {
    const k = head(ks);
    const ok = (
      al_equal((ucnt.get(k) ?? null), 1n) &&
      (
        al_equal((dblk.get(k) ?? null), (ublk.get(k) ?? null)) &&
        (
          al_equal((dep.get(k) ?? null), (uep.get(k) ?? null)) &&
          (
            al_bool(((kc.get(k) ?? null) === null)) &&
            (al_bool(((srm.get(k) ?? null) === null)) && al_bool(((slots.get(k) ?? null) === null)))
          )
        )
      )
    );
    return xaBeWasmTreeSelect(tail(ks), ucnt, ublk, uep, dblk, dep, dins, kc, srm, slots, (al_truthy(ok) ? mapPut(out, k, (dins.get(k) ?? null)) : out));
  }
}

/** Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`. */
export function xaBeWasmBuildTrees(blks: unknown, nb: unknown, kc: unknown, srm: unknown, slots: unknown): unknown {
  const sc = xaBeWasmTreeScanBlks(blks, 0n, nb, [new Map(), new Map(), new Map()], [new Map(), new Map(), new Map()]);
  const ust = head(sc);
  const dst = tail(sc);
  return xaBeWasmTreeSelect(mapKeys(nth(2n, dst)), nth(0n, ust), nth(1n, ust), nth(2n, ust), nth(0n, dst), nth(1n, dst), nth(2n, dst), kc, srm, slots, new Map());
}

/** Return the treed defining instruction of SSA name `nm`, or nil. */
export function xaBeWasmTreeOf(nm: unknown, fx: unknown): unknown {
  const tm = (fx.get("tree") ?? null);
  if ((tm === null)) {
    return null;
  } else {
    return (tm.get(nm) ?? null);
  }
}

/** Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`). */
export function xaBeWasmPushAlu(ins: unknown, op64: unknown, op32: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const b1p = al_equal(dt, "b1");
  const args = xaAirInstArgs(ins);
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  if (al_truthy(b1p)) {
    const r = xaBeWasmOp2(args, 127n, fx, mc, acc);
    return [cons(op32, head(r)), tail(r), 127n];
  } else if (((op64 === 131n) && al_eq(xaAirVOpTag(a1), sym("imm-i")) && (xaAirVOpArg1(a1) === 4294967295n))) {
    const r = xaBeWasmOp(a0, 126n, null, fx, mc, acc);
    return [xaBeWasmWrap(dt, cons(173n, cons(167n, head(r)))), tail(r), 126n];
  } else if (((op64 === 131n) && al_eq(xaAirVOpTag(a0), sym("imm-i")) && (xaAirVOpArg1(a0) === 4294967295n))) {
    const r = xaBeWasmOp(a1, 126n, null, fx, mc, acc);
    return [xaBeWasmWrap(dt, cons(173n, cons(167n, head(r)))), tail(r), 126n];
  } else if ((al_equal(dt, "i64") &&
    ((op64 === 124n) || (op64 === 125n)) &&
    al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
    (xaAirVOpArg1(a1) === 0n))) {
    const r = xaBeWasmOp(a0, 126n, null, fx, mc, acc);
    return [head(r), tail(r), 126n];
  } else if ((al_equal(dt, "i64") &&
    (op64 === 124n) &&
    al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
    (xaAirVOpArg1(a0) === 0n))) {
    const r = xaBeWasmOp(a1, 126n, null, fx, mc, acc);
    return [head(r), tail(r), 126n];
  } else {
    const r = xaBeWasmOp2(args, 126n, fx, mc, acc);
    return [xaBeWasmWrap(dt, cons(op64, head(r))), tail(r), 126n];
  }
}

/** Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`. */
// local
function xaBeWasmPushUnary(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const src = ((ty === null) ? head(args) : nth(1n, args));
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const sty = xaBeWasmOpty(src, fx);
  return xaBeWasmStrCase(
    op,
    "l.zext"(
      (
        al_equal(sty, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, acc);
            return [cons(173n, head(r)), tail(r), 126n];
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            const zm = xaBeWasmZmask(sty);
            return [
              ((zm === null) ? head(r) : ((zm === 4294967295n) ? cons(173n, cons(167n, head(r))) : cons(131n, xaObjWasmI64Const(zm, head(r))))),
              tail(r),
              126n
            ];
          })()
      )
    ),
    "l.sext"(
      (
        al_equal(sty, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, xaObjWasmI64Const(0n, acc));
            return [cons(125n, cons(173n, head(r))), tail(r), 126n];
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return [xaBeWasmWrap(dt, xaBeWasmWrap(sty, head(r))), tail(r), 126n];
          })()
      )
    ),
    "l.trunc"(
      (
        al_equal(dt, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return [cons(113n, xaObjWasmI32Const(1n, cons(167n, head(r)))), tail(r), 127n];
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return [xaBeWasmWrap(dt, head(r)), tail(r), 126n];
          })()
      )
    ),
    "l.bitcast"(
      (() => {
        const svt = xaBeWasmVt(sty);
        const dvt = xaBeWasmVt(dt);
        const r = xaBeWasmOp(src, svt, null, fx, mc, acc);
        const a1 = (((svt === 125n) && (dvt === 126n)) ? cons(172n, cons(188n, head(r))) : (((svt === 126n) && (dvt === 125n)) ? cons(190n, cons(167n, head(r))) : xaBeWasmConv(svt, dvt, head(r))));
        const a2 = (((dvt === 126n) && al_equal(dt, "i32") && (!(svt === 125n))) ? cons(196n, a1) : a1);
        return [a2, tail(r), dvt];
      })()
    ),
    "l.not"(
      (
        al_equal(dt, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, acc);
            return [cons(69n, head(r)), tail(r), 127n];
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return [xaBeWasmWrap(dt, cons(133n, xaObjWasmI64Const(-1n, head(r)))), tail(r), 126n];
          })()
      )
    ),
    "l.neg"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, xaObjWasmI64Const(0n, acc));
        return [xaBeWasmWrap(dt, cons(125n, head(r))), tail(r), 126n];
      })()
    ),
    "l.clz"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return [cons(121n, head(r)), tail(r), 126n];
      })()
    ),
    "l.ctz"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return [cons(122n, head(r)), tail(r), 126n];
      })()
    ),
    "l.popcnt"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        const zm = xaBeWasmZmask(dt);
        const a1 = ((zm === null) ? head(r) : cons(131n, xaObjWasmI64Const(zm, head(r))));
        return [cons(123n, a1), tail(r), 126n];
      })()
    ),
    "l.fsqrt"(
      (() => {
        const f32p = al_equal(dt, "f32");
        const r = xaBeWasmOp(src, (al_truthy(f32p) ? 125n : 124n), null, fx, mc, acc);
        return [cons((al_truthy(f32p) ? 145n : 159n), head(r)), tail(r), (al_truthy(f32p) ? 125n : 124n)];
      })()
    ),
    "l.cvt.f64.i64"(
      (() => {
        const f32p = al_equal(dt, "f32");
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return [cons((al_truthy(f32p) ? 180n : 185n), head(r)), tail(r), (al_truthy(f32p) ? 125n : 124n)];
      })()
    ),
    "l.cvt.f32.f64"(
      (() => {
        const r = xaBeWasmOp(src, 124n, null, fx, mc, acc);
        return [cons(182n, head(r)), tail(r), 125n];
      })()
    ),
    "l.cvt.f64.f32"(
      (() => {
        const r = xaBeWasmOp(src, 125n, null, fx, mc, acc);
        return [cons(187n, head(r)), tail(r), 124n];
      })()
    ),
    else_((() => { throw new Error(("xa-be-wasm-push-unary: unexpected op " + op)); })())
  );
}

/** Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`. */
export function xaBeWasmPushCmp(op: unknown, args: unknown, invertP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const eff = (
    (!al_truthy(invertP))
      ? op
      : xaBeWasmStrCase(
        op,
        "l.eq"("l.ne"),
        "l.ne"("l.eq"),
        "l.lt"("l.ge"),
        "l.ge"("l.lt"),
        "l.le"("l.gt"),
        "l.gt"("l.le"),
        "l.ult"("l.uge"),
        "l.uge"("l.ult"),
        "l.ule"("l.ugt"),
        "l.ugt"("l.ule"),
        else_(op)
      )
  );
  const vt = xaBeWasmCmpVt(args, fx);
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  if ((al_equal(eff, "l.eq") && al_eq(xaAirVOpTag(a1), sym("imm-i")) && (xaAirVOpArg1(a1) === 0n))) {
    const r = xaBeWasmOp(a0, vt, null, fx, mc, acc);
    return cons(cons(((vt === 127n) ? 69n : 80n), head(r)), tail(r));
  } else if ((al_equal(eff, "l.eq") && al_eq(xaAirVOpTag(a0), sym("imm-i")) && (xaAirVOpArg1(a0) === 0n))) {
    const r = xaBeWasmOp(a1, vt, null, fx, mc, acc);
    return cons(cons(((vt === 127n) ? 69n : 80n), head(r)), tail(r));
  } else {
    const r = xaBeWasmOp2(args, vt, fx, mc, acc);
    const o64 = xaBeWasmStrCase(
      eff,
      "l.eq"(81n),
      "l.ne"(82n),
      "l.lt"(83n),
      "l.le"(87n),
      "l.gt"(85n),
      "l.ge"(89n),
      "l.ult"(84n),
      "l.ule"(88n),
      "l.ugt"(86n),
      else_(90n)
    );
    const o32 = xaBeWasmStrCase(
      eff,
      "l.eq"(70n),
      "l.ne"(71n),
      "l.lt"(72n),
      "l.le"(76n),
      "l.gt"(74n),
      "l.ge"(78n),
      "l.ult"(73n),
      "l.ule"(77n),
      "l.ugt"(75n),
      else_(79n)
    );
    return cons(cons(((vt === 127n) ? o32 : o64), head(r)), tail(r));
  }
}

/** Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes. */
export function xaBeWasmPushBrCond(condOp: unknown, invertP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const tr = (al_eq(xaAirVOpTag(condOp), sym("var")) ? xaBeWasmTreeOf(xaAirVOpArg1(condOp), fx) : null);
  const top = ((tr === null) ? "" : al_str(xaAirInstOp(tr)));
  if ((al_equal(top, "l.eq") ||
    al_equal(top, "l.ne") ||
    al_equal(top, "l.lt") ||
    al_equal(top, "l.le") ||
    al_equal(top, "l.gt") ||
    al_equal(top, "l.ge") ||
    al_equal(top, "l.ult") ||
    al_equal(top, "l.ule") ||
    al_equal(top, "l.ugt") ||
    al_equal(top, "l.uge"))) {
    return xaBeWasmPushCmp(top, xaAirInstArgs(tr), invertP, fx, mc, acc);
  } else {
    const r = xaBeWasmOp(condOp, 127n, null, fx, mc, acc);
    return cons((al_truthy(invertP) ? cons(69n, head(r)) : head(r)), tail(r));
  }
}

/** Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`. */
export function xaBeWasmEmitTree(ins: unknown, want: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const res = xaBeWasmStrCase(
    op,
    "l.add"(xaBeWasmPushAlu(ins, 124n, 106n, fx, mc, acc)),
    "l.sub"(xaBeWasmPushAlu(ins, 125n, 107n, fx, mc, acc)),
    "l.mul"(xaBeWasmPushAlu(ins, 126n, 108n, fx, mc, acc)),
    "l.and"(xaBeWasmPushAlu(ins, 131n, 113n, fx, mc, acc)),
    "l.or"(xaBeWasmPushAlu(ins, 132n, 114n, fx, mc, acc)),
    "l.xor"(xaBeWasmPushAlu(ins, 133n, 115n, fx, mc, acc)),
    ("l.eq"("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))(
      (() => {
        const r = xaBeWasmPushCmp(op, args, null, fx, mc, acc);
        return [head(r), tail(r), 127n];
      })()
    ),
    ("l.shl"("l.shr", "l.sar"))(
      (() => {
        const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
        const zm = xaBeWasmZmask(dt);
        const a1 = (
          (al_equal(op, "l.shr") && (!(zm === null)))
            ? (
              (zm === 4294967295n)
                ? cons(173n, cons(167n, head(r0)))
                : cons(131n, xaObjWasmI64Const(zm, head(r0)))
            )
            : head(r0)
        );
        const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx, tail(r0), a1);
        const opc = (al_equal(op, "l.shl") ? 134n : (al_equal(op, "l.shr") ? 136n : 135n));
        return [xaBeWasmWrap(dt, cons(opc, head(r1))), tail(r1), 126n];
      })()
    ),
    ("l.fadd"("l.fsub", "l.fmul", "l.fdiv"))(
      (() => {
        const f32p = al_equal(dt, "f32");
        const vt = (al_truthy(f32p) ? 125n : 124n);
        const r = xaBeWasmOp2(args, vt, fx, mc, acc);
        const opc = xaBeWasmStrCase(
          op,
          "l.fadd"((al_truthy(f32p) ? 146n : 160n)),
          "l.fsub"((al_truthy(f32p) ? 147n : 161n)),
          "l.fmul"((al_truthy(f32p) ? 148n : 162n)),
          else_((al_truthy(f32p) ? 149n : 163n))
        );
        return [cons(opc, head(r)), tail(r), vt];
      })()
    ),
    ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(
      (() => {
        const vt = xaBeWasmVt(dt);
        const r = xaBeWasmOp(head(args), vt, null, fx, mc, acc);
        return [head(r), tail(r), vt];
      })()
    ),
    "l.fix.word"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return [
          (
            (!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") === null))
              ? head(r)
              : cons(131n, xaObjWasmI64Const(-8n, head(r)))
          ),
          tail(r),
          126n
        ];
      })()
    ),
    "l.tag"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return [cons(124n, xaObjWasmI64Const(xaAirVOpArg1(nth(1n, args)), head(r))), tail(r), 126n];
      })()
    ),
    "l.addr"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return [cons(131n, xaObjWasmI64Const(-8n, head(r))), tail(r), 126n];
      })()
    ),
    "l.select"(
      (() => {
        const vt = xaBeWasmVt(dt);
        const r0 = xaBeWasmOp(nth(1n, args), vt, null, fx, mc, acc);
        const r1 = xaBeWasmOp(nth(2n, args), vt, null, fx, tail(r0), head(r0));
        const r2 = xaBeWasmOp(nth(0n, args), 127n, null, fx, tail(r1), head(r1));
        return [xaObjWasmSelect(head(r2)), tail(r2), vt];
      })()
    ),
    "l.rotr32"(
      (() => {
        const r0 = xaBeWasmOp(nth(0n, args), 127n, null, fx, mc, acc);
        const r1 = xaBeWasmOp(nth(1n, args), 127n, null, fx, tail(r0), head(r0));
        return [cons((al_equal(dt, "i32") ? 172n : 173n), cons(120n, head(r1))), tail(r1), 126n];
      })()
    ),
    "l.alloca"(
      (() => {
        const off = ((fx.get("alloca") ?? null).get(dn) ?? null);
        return [
          (
            (off === 0n)
              ? xaBeWasmAsm(acc, lget((fx.get("tlow") ?? null)), op(173n))
              : xaBeWasmAsm(acc, lget((fx.get("tlow") ?? null)), op(173n), i64(off), op(124n))
          ),
          mc,
          126n
        ];
      })()
    ),
    "l.sym.addr"(
      (() => {
        const lbl = al_str(xaAirVOpArg1(head(args)));
        const fnm = xaBeWasmCodeLblName(lbl, mc);
        return [((fnm === null) ? xaBeWasmAddr64(lbl, 0n, acc) : cons([sym("tslot"), fnm], acc)), mc, 126n];
      })()
    ),
    ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(
      (() => {
        const r = xaBeWasmPushVbin(ins, op, fx, mc, acc);
        return [head(r), tail(r), 123n];
      })()
    ),
    "v.sqrt"(
      (() => {
        const r = xaBeWasmPushVsqrt(ins, fx, mc, acc);
        return [head(r), tail(r), 123n];
      })()
    ),
    else_(xaBeWasmPushUnary(ins, op, fx, mc, acc))
  );
  return cons(xaBeWasmConv(nth(2n, res), want, nth(0n, res)), nth(1n, res));
}

/** Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body. */
// local
function xaBeWasmPeepCount(xs: unknown, gc: unknown, sc: unknown, tc: unknown): unknown {
  if ((xs === null)) {
    return [gc, sc, tc];
  } else if (pairp(head(xs))) {
    return xaBeWasmPeepCount(tail(xs), gc, sc, tc);
  } else if ((head(xs) === 32n)) {
    const r = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r);
    const c = (gc.get(idx) ?? null);
    return xaBeWasmPeepCount(tail(r), mapPut(gc, idx, ((c === null) ? 1n : al_wrap((c + 1n)))), sc, tc);
  } else if ((head(xs) === 33n)) {
    const r = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r);
    const c = (sc.get(idx) ?? null);
    return xaBeWasmPeepCount(tail(r), gc, mapPut(sc, idx, ((c === null) ? 1n : al_wrap((c + 1n)))), tc);
  } else if ((head(xs) === 34n)) {
    const r = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r);
    const c = (tc.get(idx) ?? null);
    return xaBeWasmPeepCount(tail(r), gc, sc, mapPut(tc, idx, ((c === null) ? 1n : al_wrap((c + 1n)))));
  } else {
    return xaBeWasmPeepCount(head(xaObjWasmPpCopyImm(head(xs), tail(xs), null)), gc, sc, tc);
  }
}

/** Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees. */
// local
function xaBeWasmPeepRw(xs: unknown, np: unknown, gc: unknown, sc: unknown, tc: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(head(xs))) {
    return xaBeWasmPeepRw(tail(xs), np, gc, sc, tc, cons(head(xs), acc));
  } else if ((head(xs) === 33n)) {
    const r1 = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r1);
    const rest = tail(r1);
    if (((idx >= np) &&
      al_equal((sc.get(idx) ?? null), 1n) &&
      al_equal((gc.get(idx) ?? null), 1n) &&
      ((tc.get(idx) ?? null) === null) &&
      pairp(rest) &&
      (!pairp(head(rest))) &&
      (head(rest) === 32n))) {
      const r2 = xaObjWasmPpUleb(tail(rest), 0n, 1n);
      if ((head(r2) === idx)) {
        return xaBeWasmPeepRw(tail(r2), np, gc, sc, tc, acc);
      } else {
        const cp = xaObjWasmPpCopyImm(33n, tail(xs), cons(33n, acc));
        return xaBeWasmPeepRw(head(cp), np, gc, sc, tc, tail(cp));
      }
    } else {
      const cp = xaObjWasmPpCopyImm(33n, tail(xs), cons(33n, acc));
      return xaBeWasmPeepRw(head(cp), np, gc, sc, tc, tail(cp));
    }
  } else {
    const cp = xaObjWasmPpCopyImm(head(xs), tail(xs), cons(head(xs), acc));
    return xaBeWasmPeepRw(head(cp), np, gc, sc, tc, tail(cp));
  }
}

/** Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body. */
export function xaBeWasmPeepSetget(body: unknown, np: unknown): unknown {
  const cnt = xaBeWasmPeepCount(body, new Map(), new Map(), new Map());
  return xaBeWasmPeepRw(body, np, nth(0n, cnt), nth(1n, cnt), nth(2n, cnt), null);
}

/** Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls). */
export function xaBeWasmDietStubSpecs(): unknown {
  return [
    ["__wasm_pro_nat", ["i32"], null, [127n], null],
    ["__wasm_pro_nat_ng", ["i32"], null, [127n], null],
    ["__wasm_ld32", ["i64"], ["i64"], [126n], [126n]],
    ["__wasm_ld32_o", ["i64", "i64"], ["i64"], [126n, 126n], [126n]],
    ["__wasm_st32", ["i64", "i64"], null, [126n, 126n], null],
    ["__wasm_st32_o", ["i64", "i64", "i64"], null, [126n, 126n, 126n], null],
    ["__wasm_ld64_x8", ["i64", "i64", "i64"], ["i64"], [126n, 126n, 126n], [126n]],
    ["__wasm_st64_x8", ["i64", "i64", "i64", "i64"], null, [126n, 126n, 126n, 126n], null],
    ["__wasm_ld32_x4", ["i64", "i64", "i64"], ["i64"], [126n, 126n, 126n], [126n]],
    ["__wasm_st32_x4", ["i64", "i64", "i64", "i64"], null, [126n, 126n, 126n, 126n], null],
    ["__wasm_sdiv", ["i64", "i64"], ["i64"], [126n, 126n], [126n]],
    ["__wasm_udiv", ["i64", "i64"], ["i64"], [126n, 126n], [126n]],
    ["__wasm_srem", ["i64", "i64"], ["i64"], [126n, 126n], [126n]],
    ["__wasm_urem", ["i64", "i64"], ["i64"], [126n, 126n], [126n]],
    ["__wasm_f64_to_i64", ["f64"], ["i64"], [124n], [126n]],
    ["__wasm_memcpy", ["i64", "i64", "i64"], null, [126n, 126n, 126n], null],
    ["__wasm_memset", ["i64", "i32", "i64"], null, [126n, 127n, 126n], null],
    ["__wasm_chk32", ["i64"], ["i32"], [126n], [127n]],
    ["__wasm_chk32_off", ["i64", "i64"], ["i32"], [126n, 126n], [127n]]
  ];
}

/** Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions. */
// local
function xaBeWasmProNatBody(ng: unknown, mc: unknown): unknown {
  const lim = (al_truthy(ng) ? xaBeWasmShadowLo() : xaBeWasmShadowSoft());
  const err = (al_truthy(ng) ? "rt_wasm_stack_trap" : "rt_sb_stack_err");
  return [
    [126n, 127n],
    xaBeWasmAsm(
      null,
      gget(xaBeWasmGSsp()),
      lget(0n),
      op(173n),
      op(125n),
      ltee(1n),
      i64(lim),
      op(83n),
      trapIf(err, mc),
      gget(xaBeWasmGSsp()),
      op(167n),
      i32(16n),
      op(107n),
      ltee(2n),
      gget(xaBeWasmGFp()),
      mem(55n, 3n, 8n),
      lget(2n),
      i64(0n),
      mem(55n, 3n, 0n),
      lget(2n),
      i32(8n),
      op(106n),
      op(173n),
      gset(xaBeWasmGFp()),
      lget(1n),
      gset(xaBeWasmGSsp())
    )
  ];
}

/** Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`). */
export function xaBeWasmDietStubBody(nm: unknown, mc: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    "__wasm_pro_nat"(xaBeWasmProNatBody(null, mc)),
    "__wasm_pro_nat_ng"(xaBeWasmProNatBody(true, mc)),
    "__wasm_ld32"([null, xaBeWasmAsm(null, lget(0n), callFn("__wasm_chk4", mc), mem(52n, 2n, 0n))]),
    "__wasm_ld32_o"([null, xaBeWasmAsm(null, lget(0n), lget(1n), op(124n), callFn("__wasm_chk4", mc), mem(52n, 2n, 0n))]),
    "__wasm_st32"([null, xaBeWasmAsm(null, lget(0n), callFn("__wasm_chk4", mc), lget(1n), mem(62n, 2n, 0n))]),
    "__wasm_st32_o"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          op(124n),
          callFn("__wasm_chk4", mc),
          lget(2n),
          mem(62n, 2n, 0n)
        )
      ]
    ),
    "__wasm_ld64_x8"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          i64(3n),
          op(134n),
          op(124n),
          lget(2n),
          op(124n),
          rcall(xaBeWasmFidx("__wasm_ld64", mc), mc)
        )
      ]
    ),
    "__wasm_st64_x8"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          i64(3n),
          op(134n),
          op(124n),
          lget(2n),
          op(124n),
          lget(3n),
          rcall(xaBeWasmFidx("__wasm_st64", mc), mc)
        )
      ]
    ),
    "__wasm_ld32_x4"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          i64(2n),
          op(134n),
          op(124n),
          lget(2n),
          op(124n),
          rcall(xaBeWasmFidx("__wasm_ld32", mc), mc)
        )
      ]
    ),
    "__wasm_st32_x4"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          i64(2n),
          op(134n),
          op(124n),
          lget(2n),
          op(124n),
          lget(3n),
          rcall(xaBeWasmFidx("__wasm_st32", mc), mc)
        )
      ]
    ),
    "__wasm_udiv"(
      [
        null,
        xaBeWasmAsm(null, lget(1n), op(80n), trapIf("rt_div_zero", mc), lget(0n), lget(1n), op(128n))
      ]
    ),
    "__wasm_urem"(
      [
        null,
        xaBeWasmAsm(null, lget(1n), op(80n), trapIf("rt_div_zero", mc), lget(0n), lget(1n), op(130n))
      ]
    ),
    "__wasm_sdiv"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(1n),
          op(80n),
          trapIf("rt_div_zero", mc),
          lget(1n),
          i64(-1n),
          op(81n),
          if_(126n),
          i64(0n),
          lget(0n),
          op(125n),
          else_(),
          lget(0n),
          lget(1n),
          op(127n),
          end()
        )
      ]
    ),
    "__wasm_srem"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(1n),
          op(80n),
          trapIf("rt_div_zero", mc),
          lget(1n),
          i64(-1n),
          op(81n),
          if_(126n),
          i64(0n),
          else_(),
          lget(0n),
          lget(1n),
          op(129n),
          end()
        )
      ]
    ),
    "__wasm_f64_to_i64"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(0n),
          op(97n),
          lget(0n),
          f64b(-4332462841530417152n),
          op(102n),
          op(113n),
          lget(0n),
          f64b(4890909195324358656n),
          op(99n),
          op(113n),
          if_(126n),
          lget(0n),
          op(176n),
          else_(),
          i64(-9223372036854775808n),
          end()
        )
      ]
    ),
    "__wasm_memcpy"(
      [
        [127n, 127n],
        xaBeWasmAsm(
          null,
          lget(2n),
          i64(0n),
          op(85n),
          if_(64n),
          lget(2n),
          gget(xaBeWasmGMemlim()),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(0n),
          callFn("__wasm_chk1", mc),
          lset(3n),
          lget(0n),
          i64(4096n),
          op(125n),
          lget(2n),
          op(124n),
          gget(xaBeWasmGMemlim()),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(1n),
          callFn("__wasm_chk1", mc),
          lset(4n),
          lget(1n),
          i64(4096n),
          op(125n),
          lget(2n),
          op(124n),
          gget(xaBeWasmGMemlim()),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(3n),
          lget(4n),
          lget(2n),
          op(167n),
          mcopy(),
          end()
        )
      ]
    ),
    "__wasm_memset"(
      [
        [127n],
        xaBeWasmAsm(
          null,
          lget(2n),
          i64(0n),
          op(85n),
          if_(64n),
          lget(2n),
          gget(xaBeWasmGMemlim()),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(0n),
          callFn("__wasm_chk1", mc),
          lset(3n),
          lget(0n),
          i64(4096n),
          op(125n),
          lget(2n),
          op(124n),
          gget(xaBeWasmGMemlim()),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(3n),
          lget(1n),
          lget(2n),
          op(167n),
          mfill(),
          end()
        )
      ]
    ),
    "__wasm_chk32"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          i64(4096n),
          op(125n),
          gget(xaBeWasmGLim(16n)),
          i64(16n),
          op(125n),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(0n),
          op(167n)
        )
      ]
    ),
    "__wasm_chk32_off"(
      [
        null,
        xaBeWasmAsm(
          null,
          lget(0n),
          lget(1n),
          op(125n),
          gget(xaBeWasmGLim(16n)),
          i64(16n),
          op(125n),
          op(86n),
          trapIf("rt_wasm_oob_trap", mc),
          lget(0n),
          op(167n)
        )
      ]
    ),
    else_((() => { throw new Error(("xa-be-wasm: no stub body for " + nm)); })())
  );
}

/** Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`. */
export function xaBeWasmDivremNorm(unsigned: unknown, dt: unknown, zm: unknown, acc: unknown): unknown {
  if ((al_truthy(unsigned) && al_truthy(zm))) {
    if ((zm === 4294967295n)) {
      return cons(173n, cons(167n, acc));
    } else {
      return cons(131n, xaObjWasmI64Const(zm, acc));
    }
  } else if (((!al_truthy(unsigned)) && al_truthy(zm))) {
    return xaBeWasmWrap(dt, acc);
  } else {
    return acc;
  }
}

/** Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub. */
export function xaBeWasmDivremDiet(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const zm = xaBeWasmZmask(dt);
  const unsigned = (al_equal(kind, "udiv") || al_equal(kind, "urem"));
  const bop = nth(1n, args);
  const immK0 = (al_eq(xaAirVOpTag(bop), sym("imm-i")) ? xaAirVOpArg1(bop) : null);
  const immK = ((!numberp(immK0)) ? null : ((al_truthy(unsigned) && al_truthy(zm)) ? al_mod(immK0, (zm + 1n)) : (al_truthy(unsigned) ? al_mod(immK0, 18446744073709551616n) : xaBeWasmPconstWrap(immK0, dt))));
  const safeImm = (
    numberp(immK)
      ? ((!(immK === 0n)) ? (al_truthy(unsigned) ? unsigned : al_bool((!(immK === -1n)))) : null)
      : null
  );
  const stubNm = ("__wasm_" + kind);
  const stubInfo = xaBeWasmFnInfo(stubNm, mc);
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
  const a0 = xaBeWasmDivremNorm(unsigned, dt, zm, head(r0));
  if (al_truthy(safeImm)) {
    const opc = xaBeWasmStrCase(kind, "sdiv"(127n), "udiv"(128n), "srem"(129n), else_(130n));
    return cons(
      xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaBeWasmWrap(dt, cons(opc, xaObjWasmI64Const(immK, a0)))),
      tail(r0)
    );
  } else if ((!(stubInfo === null))) {
    const r1 = xaBeWasmOp(bop, 126n, null, fx, tail(r0), a0);
    const a1 = xaBeWasmDivremNorm(unsigned, dt, zm, head(r1));
    return cons(
      xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaBeWasmWrap(dt, xaObjWasmCall(nth(0n, stubInfo), a1))),
      tail(r1)
    );
  } else {
    return xaBeWasmDivremFallback(ins, kind, fx, mc, acc);
  }
}

/** Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4. */
export function xaBeWasmEmitLoadxDiet(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const scale = nth(2n, rest);
  const off = ((xaListLen(rest) >= 4n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const sk = (al_eq(xaAirVOpTag(scale), sym("imm-i")) ? xaAirVOpArg1(scale) : 0n);
  const x8Info = (
    ((sk === 8n) && (xaBeWasmMemVt(mty) === 126n) && (xaBeWasmMemWidth(mty) === 8n))
      ? xaBeWasmFnInfo("__wasm_ld64_x8", mc)
      : null
  );
  const x4Info = (((sk === 4n) && al_equal(mty, "i32")) ? xaBeWasmFnInfo("__wasm_ld32_x4", mc) : null);
  const stub = ((!(x8Info === null)) ? x8Info : x4Info);
  if ((!(stub === null))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    const r1 = xaBeWasmOp(nth(1n, rest), 126n, null, fx, tail(r0), head(r0));
    const r2 = xaBeWasmOp(off, 126n, null, fx, tail(r1), head(r1));
    return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(nth(0n, stub), head(r2))), tail(r2));
  } else {
    const chkP = al_bool((!(xaBeWasmFnInfo("__wasm_chk8", mc) === null)));
    if (al_truthy(chkP)) {
      const r = xaBeWasmAddrx(nth(0n, rest), nth(1n, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc);
      return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, head(r))), tail(r));
    } else {
      const r = xaBeWasmAddrxB(nth(0n, rest), nth(1n, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc);
      return cons(
        xaBeWasmSet(
          xaAirVDstName(d),
          xaBeWasmMemVt(mty),
          fx,
          xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), head(r))
        ),
        tail(r)
      );
    }
  }
}

/** Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`. */
export function xaBeWasmFcmpDiet(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasPred = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
  const p0 = (al_truthy(hasPred) ? stringDowncase(xaAirVOpArg1(head(args))) : "eq");
  const pred = xaBeWasmStrCase(
    p0,
    "=="("eq"),
    "!="("une"),
    "<"("olt"),
    "<="("ole"),
    ">"("ogt"),
    ">="("oge"),
    else_(p0)
  );
  const rem = (al_truthy(hasPred) ? tail(args) : args);
  const f32p = (
    al_equal(xaBeWasmOpty(nth(0n, rem), fx), "f32") ||
    al_equal(xaBeWasmOpty(nth(1n, rem), fx), "f32")
  );
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const o = (al_truthy(f32p) ? -6n : 0n);
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  if ((al_equal(pred, "eq") ||
    al_equal(pred, "oeq") ||
    al_equal(pred, "ne") ||
    al_equal(pred, "une") ||
    al_equal(pred, "lt") ||
    al_equal(pred, "olt") ||
    al_equal(pred, "gt") ||
    al_equal(pred, "ogt") ||
    al_equal(pred, "le") ||
    al_equal(pred, "ole") ||
    al_equal(pred, "ge") ||
    al_equal(pred, "oge") ||
    al_equal(pred, "ult") ||
    al_equal(pred, "ule") ||
    al_equal(pred, "ugt") ||
    al_equal(pred, "uge"))) {
    const r = xaBeWasmOp2(rem, vt, fx, mc, acc);
    const a2 = xaBeWasmStrCase(
      pred,
      "eq"("oeq")(cons((97n + o), head(r))),
      "ne"("une")(cons((98n + o), head(r))),
      "lt"("olt")(cons((99n + o), head(r))),
      "gt"("ogt")(cons((100n + o), head(r))),
      "le"("ole")(cons((101n + o), head(r))),
      "ge"("oge")(cons((102n + o), head(r))),
      "ult"(cons(69n, cons((102n + o), head(r)))),
      "ule"(cons(69n, cons((100n + o), head(r)))),
      "ugt"(cons(69n, cons((101n + o), head(r)))),
      else_(cons(69n, cons((99n + o), head(r))))
    );
    return cons(xaBeWasmSet(dn, 127n, fx, a2), tail(r));
  } else if (((al_equal(pred, "ord") || al_equal(pred, "uno")) && al_equal(nth(0n, rem), nth(1n, rem)))) {
    const tf = (al_truthy(f32p) ? (fx.get("tg") ?? null) : (fx.get("tf") ?? null));
    const r0 = xaBeWasmOp(nth(0n, rem), vt, null, fx, mc, acc);
    const a1 = xaBeWasmAsm(head(r0), ltee(tf), lget(tf), cons(((al_equal(pred, "ord") ? 97n : 98n) + o)));
    return cons(xaBeWasmSet(dn, 127n, fx, a1), tail(r0));
  } else {
    const tf = (al_truthy(f32p) ? (fx.get("tg") ?? null) : (fx.get("tf") ?? null));
    const tf2 = (al_truthy(f32p) ? (fx.get("tg2") ?? null) : (fx.get("tf2") ?? null));
    const r0 = xaBeWasmOp(nth(0n, rem), vt, null, fx, mc, acc);
    const a0 = xaObjWasmLocalSet(tf, head(r0));
    const r1 = xaBeWasmOp(nth(1n, rem), vt, null, fx, tail(r0), a0);
    const a1 = xaObjWasmLocalSet(tf2, head(r1));
    const ord = xaBeWasmAsm(
      null,
      lget(tf),
      lget(tf),
      cons((97n + o)),
      lget(tf2),
      lget(tf2),
      cons((97n + o)),
      cons(113n)
    );
    const one = xaBeWasmAsm(
      null,
      lget(tf),
      lget(tf2),
      cons((99n + o)),
      lget(tf),
      lget(tf2),
      cons((100n + o)),
      cons(114n)
    );
    const a2 = xaBeWasmStrCase(
      pred,
      "ord"(xaBeWasmAccAppend(ord, a1)),
      "uno"(xaBeWasmAccAppend(cons(69n, ord), a1)),
      "one"(xaBeWasmAccAppend(one, a1)),
      "ueq"(xaBeWasmAccAppend(cons(69n, one), a1)),
      else_((() => { throw new Error(("unsupported on wasm32: fcmp predicate " + pred)); })())
    );
    return cons(xaBeWasmSet(dn, 127n, fx, a2), tail(r1));
  }
}

/** Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4. */
export function xaBeWasmEmitStorexDiet(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const n = xaListLen(rest);
  const vop = nth(al_wrap((n - 1n)), rest);
  const scale = nth(2n, rest);
  const off = ((n >= 5n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx) : ty);
  const sk = (al_eq(xaAirVOpTag(scale), sym("imm-i")) ? xaAirVOpArg1(scale) : 0n);
  const x8Info = (
    ((sk === 8n) && (xaBeWasmMemVt(mty) === 126n) && (xaBeWasmMemWidth(mty) === 8n))
      ? xaBeWasmFnInfo("__wasm_st64_x8", mc)
      : null
  );
  const x4Info = (((sk === 4n) && al_equal(mty, "i32")) ? xaBeWasmFnInfo("__wasm_st32_x4", mc) : null);
  const stub = ((!(x8Info === null)) ? x8Info : x4Info);
  if ((!(stub === null))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    const r1 = xaBeWasmOp(nth(1n, rest), 126n, null, fx, tail(r0), head(r0));
    const r2 = xaBeWasmOp(off, 126n, null, fx, tail(r1), head(r1));
    const r3 = xaBeWasmOp(vop, 126n, null, fx, tail(r2), head(r2));
    return cons(xaObjWasmCall(nth(0n, stub), head(r3)), tail(r3));
  } else {
    const chkP = al_bool((!(xaBeWasmFnInfo("__wasm_chk8", mc) === null)));
    if (al_truthy(chkP)) {
      const r0 = xaBeWasmAddrx(nth(0n, rest), nth(1n, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc);
      const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx, tail(r0), head(r0));
      return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
    } else {
      const r0 = xaBeWasmAddrxB(nth(0n, rest), nth(1n, rest), scale, off, xaBeWasmMemWidth(mty), fx, mc, acc);
      const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx, tail(r0), head(r0));
      return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
    }
  }
}

/** True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting. */
// local
function xaBeWasmW256InstOkP(ins: unknown, valtbl: unknown, mc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const ds = xaAirInstDsts(ins);
  const d0 = (pairp(ds) ? head(ds) : null);
  const dty = ((d0 === null) ? null : xaAirVDstType(d0));
  const hasW = al_or(xaBeA64VWideTyP(dty), () => xaBeA64VWideOpsP(xaAirInstArgs(ins), valtbl));
  if ((!al_truthy(hasW))) {
    return true;
  } else if ((al_equal(op, "v.div") || al_equal(op, "v.sqrt"))) {
    return (pairp(dty) ? xaBeWasmVflP(al_str(nth(1n, dty))) : null);
  } else if (al_equal(op, "v.fma")) {
    if ((pairp(dty) && al_truthy(xaBeWasmVflP(al_str(nth(1n, dty)))))) {
      return al_bool((!(xaBeWasmFnInfo(xaBeWasmFmaHelper(al_equal(al_str(nth(1n, dty)), "f32"), null), mc) === null)));
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/** Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block. */
// local
function xaBeWasmW256InstsOkP(insts: unknown, i: unknown, n: unknown, valtbl: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaBeWasmW256InstOkP(xaAirVInstAt(insts, i), valtbl, mc))) {
    return xaBeWasmW256InstsOkP(insts, al_wrap((i + 1n)), n, valtbl, mc);
  } else {
    return null;
  }
}

/** Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization. */
// local
function xaBeWasmW256BlksOkP(blks: unknown, b: unknown, nb: unknown, valtbl: unknown, mc: unknown): unknown {
  if ((b >= nb)) {
    return true;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, b));
    if (al_truthy(xaBeWasmW256InstsOkP(insts, 0n, xaAirVNinsts(insts), valtbl, mc))) {
      return xaBeWasmW256BlksOkP(blks, al_wrap((b + 1n)), nb, valtbl, mc);
    } else {
      return null;
    }
  }
}

/**
 * Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
 * failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
 */
export function xaBeWasmW256Fn(fn: unknown, mc: unknown): unknown {
  if ((!al_truthy(xaAirOptLvAvx2P(fn)))) {
    return fn;
  } else {
    const blks = xaAirFnBlocks(fn);
    if (al_truthy(xaBeWasmW256BlksOkP(blks, 0n, xaAirVNblks(blks), xaAirFnValtbl(fn), mc))) {
      return xaBeA64NeonW256Fn(fn);
    } else {
      return xaAirOptLvAvx2StripFn(fn);
    }
  }
}

/** True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching. */
// local
function xaBeWasmVpairI64OpP(op: unknown, lvt: unknown): unknown {
  const tg = xaAirVOpTag(op);
  return (
    al_eq(tg, sym("imm-i"))
      ? true
      : (
        al_eq(tg, sym("var"))
          ? (() => {
            const v = (lvt.get(xaAirVOpArg1(op)) ?? null);
            return (al_bool((v === null)) || al_bool((v === 126n)));
          })()
          : null
      )
  );
}

/** Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`). */
// local
function xaBeWasmVpairBlkAdd16(insts: unknown, i: unknown, n: unknown, lvt: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const m1 = (
      (al_equal(op, "l.add") &&
        pairp(ds) &&
        (tail(ds) === null) &&
        al_equal(xaBeWasmTyname(xaAirVDstType(head(ds))), "i64") &&
        pairp(args) &&
        pairp(tail(args)))
        ? (() => {
          const a0 = nth(0n, args);
          const a1 = nth(1n, args);
          const dn = xaAirVDstName(head(ds));
          if ((al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
            (xaAirVOpArg1(a1) === 16n) &&
            al_truthy(xaBeWasmVpairI64OpP(a0, lvt)))) {
            return mapPut(m, dn, a0);
          } else if ((al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
            (xaAirVOpArg1(a0) === 16n) &&
            al_truthy(xaBeWasmVpairI64OpP(a1, lvt)))) {
            return mapPut(m, dn, a1);
          } else {
            return m;
          }
        })()
        : m
    );
    return xaBeWasmVpairBlkAdd16(insts, al_wrap((i + 1n)), n, lvt, m1);
  }
}

/** True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition. */
// local
function xaBeWasmVpairOff16P(off0: unknown, off1: unknown, add16: unknown): unknown {
  if ((al_eq(xaAirVOpTag(off0), sym("imm-i")) && al_eq(xaAirVOpTag(off1), sym("imm-i")))) {
    const k0 = xaAirVOpArg1(off0);
    const k1 = xaAirVOpArg1(off1);
    return (
      al_bool((k0 >= -9223372036854775808n)) &&
      (al_bool((k0 <= 9223372036854775791n)) && al_bool((k1 === (k0 + 16n))))
    );
  } else if (al_eq(xaAirVOpTag(off1), sym("var"))) {
    const src = (add16.get(xaAirVOpArg1(off1)) ?? null);
    return (al_bool((!(src === null))) && al_equal(src, off0));
  } else {
    return null;
  }
}

/** True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair. */
// local
function xaBeWasmVpairMatchP(ins0: unknown, ins1: unknown, add16: unknown, valtbl: unknown): unknown {
  const op0 = al_str(xaAirInstOp(ins0));
  const op1 = al_str(xaAirInstOp(ins1));
  const a0 = xaAirInstArgs(ins0);
  const a1 = xaAirInstArgs(ins1);
  if ((al_equal(op0, "v.load") && al_equal(op1, "v.load"))) {
    const d0 = head(xaAirInstDsts(ins0));
    const d1 = head(xaAirInstDsts(ins1));
    return (
      al_equal(nth(1n, a0), nth(1n, a1))
        ? (
          al_truthy(xaBeWasmVpairOff16P(nth(2n, a0), nth(2n, a1), add16))
            ? (
              al_truthy(xaBeWasmV128TyP(xaAirVDstType(d0)))
                ? (
                  al_truthy(xaBeWasmV128TyP(xaAirVDstType(d1)))
                    ? al_bool((!(al_equal(xaAirVDstName(d0), xaAirVDstName(d1)))))
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  } else if ((al_equal(op0, "v.store") && al_equal(op1, "v.store"))) {
    return (
      al_equal(nth(1n, a0), nth(1n, a1))
        ? (
          al_truthy(xaBeWasmVpairOff16P(nth(2n, a0), nth(2n, a1), add16))
            ? (
              al_truthy(xaBeWasmV128TyP(xaAirVOpType(nth(3n, a0), valtbl)))
                ? xaBeWasmV128TyP(xaAirVOpType(nth(3n, a1), valtbl))
                : null
            )
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses. */
// local
function xaBeWasmVpairScanInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, add16: unknown, valtbl: unknown, ppos: unknown, fused: unknown): unknown {
  if ((i >= n)) {
    return cons(ppos, fused);
  } else if (((al_wrap((i + 1n)) < n) &&
    al_truthy(xaBeWasmVpairMatchP(xaAirVInstAt(insts, i), xaAirVInstAt(insts, al_wrap((i + 1n))), add16, valtbl)))) {
    const off1 = nth(2n, xaAirInstArgs(xaAirVInstAt(insts, al_wrap((i + 1n)))));
    const v1 = (al_eq(xaAirVOpTag(off1), sym("var")) ? xaAirVOpArg1(off1) : null);
    const fused1 = (
      ((!(v1 === null)) && (!((add16.get(v1) ?? null) === null)))
        ? (() => {
          const c = (fused.get(v1) ?? null);
          return mapPut(fused, v1, ((c === null) ? 1n : al_wrap((c + 1n))));
        })()
        : fused
    );
    return xaBeWasmVpairScanInsts(insts, al_wrap((i + 2n)), n, bi, add16, valtbl, mapPut(ppos, al_wrap((al_wrap((bi * 4294967296n)) + i)), true), fused1);
  } else {
    return xaBeWasmVpairScanInsts(insts, al_wrap((i + 1n)), n, bi, add16, valtbl, ppos, fused);
  }
}

/** Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`. */
// local
function xaBeWasmVpairScanBlks(blks: unknown, bi: unknown, nb: unknown, lvt: unknown, valtbl: unknown, ppos: unknown, fused: unknown): unknown {
  if ((bi >= nb)) {
    return cons(ppos, fused);
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    const n = xaAirVNinsts(insts);
    const add16 = xaBeWasmVpairBlkAdd16(insts, 0n, n, lvt, new Map());
    const r = xaBeWasmVpairScanInsts(insts, 0n, n, bi, add16, valtbl, ppos, fused);
    return xaBeWasmVpairScanBlks(blks, al_wrap((bi + 1n)), nb, lvt, valtbl, head(r), tail(r));
  }
}

/** Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses. */
// local
function xaBeWasmVpairDead(ks: unknown, fused: unknown, uses: unknown, srm: unknown, slots: unknown, dead: unknown): unknown {
  if ((ks === null)) {
    return dead;
  } else {
    const k = head(ks);
    const ok = (
      al_equal((fused.get(k) ?? null), (uses.get(k) ?? null)) &&
      (al_bool(((srm.get(k) ?? null) === null)) && al_bool(((slots.get(k) ?? null) === null)))
    );
    return xaBeWasmVpairDead(tail(ks), fused, uses, srm, slots, (al_truthy(ok) ? mapPut(dead, k, true) : dead));
  }
}

/** Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`. */
export function xaBeWasmVpairPlan(blks: unknown, nb: unknown, lvt: unknown, valtbl: unknown, uses: unknown, srm: unknown, slots: unknown): unknown {
  const r = xaBeWasmVpairScanBlks(blks, 0n, nb, lvt, valtbl, new Map(), new Map());
  const fused = tail(r);
  return cons(head(r), xaBeWasmVpairDead(mapKeys(fused), fused, uses, srm, slots, new Map()));
}

/** Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets. */
// local
function xaBeWasmVmemAddr32(base: unknown, off: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const k = (al_eq(xaAirVOpTag(off), sym("imm-i")) ? xaAirVOpArg1(off) : 0n);
  const ioff = xaBeWasmFnInfo("__wasm_chk32_off", mc);
  const ichk = xaBeWasmFnInfo("__wasm_chk32", mc);
  if (((!(ioff === null)) && (1n <= k) && (k <= 4080n))) {
    const r = xaBeWasmOp(base, 126n, null, fx, mc, acc);
    return [xaObjWasmCall(nth(0n, ioff), xaObjWasmI64Const((4096n - k), head(r))), tail(r), k];
  } else {
    const r0 = xaBeWasmOp(base, 126n, null, fx, mc, acc);
    const r1 = (
      (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
        ? r0
        : (() => {
          const r = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
          return cons(cons(124n, head(r)), tail(r));
        })()
    );
    const a = (
      (!(ichk === null))
        ? xaObjWasmCall(nth(0n, ichk), head(r1))
        : xaBeWasmChkAddr(32n, fx, tail(r1), head(r1))
    );
    return [a, tail(r1), 0n];
  }
}

/** Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`. */
export function xaBeWasmEmitVpair(ins0: unknown, ins1: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins0));
  const a0 = xaAirInstArgs(ins0);
  const a1 = xaAirInstArgs(ins1);
  const ti = (fx.get("ti") ?? null);
  const r0 = xaBeWasmVmemAddr32(nth(1n, a0), nth(2n, a0), fx, mc, acc);
  const mo = nth(2n, r0);
  if (al_equal(op, "v.load")) {
    const d0 = xaAirVDstName(head(xaAirInstDsts(ins0)));
    const d1 = xaAirVDstName(head(xaAirInstDsts(ins1)));
    const a = (() => {
      const __th_1 = nth(0n, r0);
      const __th_2 = xaObjWasmLocalTee(ti, __th_1);
      const __th_3 = xaBeWasmLoadTyO("vec", mo, __th_2);
      const __th_4 = xaBeWasmSet(d0, 123n, fx, __th_3);
      const __th_5 = xaObjWasmLocalGet(ti, __th_4);
      const __th_6 = xaBeWasmLoadTyO("vec", al_wrap((mo + 16n)), __th_5);
      return xaBeWasmSet(d1, 123n, fx, __th_6);
    })();
    return cons(a, nth(1n, r0));
  } else {
    const r1 = xaBeWasmOp(nth(3n, a0), 123n, null, fx, nth(1n, r0), xaObjWasmLocalTee(ti, nth(0n, r0)));
    const aSt0 = xaObjWasmLocalGet(ti, xaBeWasmStoreTyO("vec", mo, head(r1)));
    const r2 = xaBeWasmOp(nth(3n, a1), 123n, null, fx, tail(r1), aSt0);
    return cons(xaBeWasmStoreTyO("vec", al_wrap((mo + 16n)), head(r2)), tail(r2));
  }
}

/** True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`. */
// local
function xaBeWasmNloopPredsOkP(ps: unknown, h: unknown, b: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (((head(ps) < h) || (head(ps) === b))) {
    return xaBeWasmNloopPredsOkP(tail(ps), h, b);
  } else {
    return null;
  }
}

/** Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`. */
// local
function xaBeWasmNloopsScan(blks: unknown, bidx: unknown, preds: unknown, h: unknown, nb: unknown, hdrs: unknown, bodies: unknown): unknown {
  if ((al_wrap((h + 1n)) >= nb)) {
    return cons(hdrs, bodies);
  } else {
    const b = al_wrap((h + 1n));
    const bh = xaAirVBlkAt(blks, h);
    const bb = xaAirVBlkAt(blks, b);
    const th = xaAirBlkTerm(bh);
    const tb = xaAirBlkTerm(bb);
    const okT = (
      (!(th === null))
        ? (
          al_equal(al_str(xaAirTermOp(th)), "br")
            ? (
              (xaAirBlkParams(bb) === null)
                ? (
                  (!(tb === null))
                    ? (
                      al_equal(al_str(xaAirTermOp(tb)), "jump")
                        ? (
                          ((bidx.get(xaAirVOpArg1(head(xaAirTermArgs(tb)))) ?? null) === h)
                            ? (
                              al_equal((preds.get(b) ?? null), [h])
                                ? xaBeWasmNloopPredsOkP((preds.get(h) ?? null), h, b)
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    if ((!al_truthy(okT))) {
      return xaBeWasmNloopsScan(blks, bidx, preds, al_wrap((h + 1n)), nb, hdrs, bodies);
    } else {
      const targs = xaAirTermArgs(th);
      const bt = nth(1n, targs);
      const bf = nth(2n, targs);
      const ti = (bidx.get(xaAirVOpArg1(bt)) ?? null);
      const fi = (bidx.get(xaAirVOpArg1(bf)) ?? null);
      const isT = (
        al_bool((ti === b)) &&
        (al_bool((xaAirVOpArg2(bt) === null)) && (al_bool((fi < h)) || al_bool((fi > b))))
      );
      const isF = (
        al_bool((fi === b)) &&
        (al_bool((xaAirVOpArg2(bf) === null)) && (al_bool((ti < h)) || al_bool((ti > b))))
      );
      if ((al_truthy(isT) || al_truthy(isF))) {
        return xaBeWasmNloopsScan(blks, bidx, preds, al_wrap((h + 2n)), nb, mapPut(hdrs, h, cons(b, isT)), mapPut(bodies, b, h));
      } else {
        return xaBeWasmNloopsScan(blks, bidx, preds, al_wrap((h + 1n)), nb, hdrs, bodies);
      }
    }
  }
}

/** Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`. */
export function xaBeWasmNloops(blks: unknown, infos: unknown, bidx: unknown, nb: unknown): unknown {
  return xaBeWasmNloopsScan(blks, bidx, xaBeWasmSsyncPreds(infos, 0n, nb, new Map()), 0n, nb, new Map(), new Map());
}

/** Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`. */
export function xaBeWasmEmitNloopBr(tm: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const c0 = nth(0n, args);
  const bt = nth(1n, args);
  const bf = nth(2n, args);
  const bodyIsT = tail(((fx.get("nloop-hdr") ?? null).get(bi) ?? null));
  const ex = (al_truthy(bodyIsT) ? bf : bt);
  const j = xaBeWasmEdgeIdx(ex, fx);
  if (((j > bi) && (xaAirVOpArg2(ex) === null))) {
    const r0 = xaBeWasmPushBrCond(c0, bodyIsT, fx, mc, acc);
    return cons(xaBeWasmBrif(ex, bi, 1n, fx, head(r0)), tail(r0));
  } else {
    const r0 = xaBeWasmPushBrCond(c0, bodyIsT, fx, mc, acc);
    const r1 = xaBeWasmEdge(ex, bi, 2n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  }
}

/** Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`). */
export function xaBeWasmEmitNloopBack(tm: unknown, h: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmEdgeCopy(head(xaAirTermArgs(tm)), h, fx, mc, acc);
  return cons(xaObjWasmBr(0n, head(r)), tail(r));
}

/** True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`. */
// local
function xaBeWasmBytesHas4P(bs: unknown, b0: unknown, b1: unknown, b2: unknown, b3: unknown): unknown {
  if (((bs === null) ||
    (tail(bs) === null) ||
    (tail(tail(bs)) === null) ||
    (tail(tail(tail(bs))) === null))) {
    return null;
  } else if ((al_equal(nth(0n, bs), b0) &&
    al_equal(nth(1n, bs), b1) &&
    al_equal(nth(2n, bs), b2) &&
    al_equal(nth(3n, bs), b3))) {
    return true;
  } else {
    return xaBeWasmBytesHas4P(tail(bs), b0, b1, b2, b3);
  }
}

/** True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`. */
// local
function xaBeWasmBytesHas3P(bs: unknown, b0: unknown, b1: unknown, b2: unknown): unknown {
  if (((bs === null) || (tail(bs) === null) || (tail(tail(bs)) === null))) {
    return null;
  } else if ((al_equal(nth(0n, bs), b0) && al_equal(nth(1n, bs), b1) && al_equal(nth(2n, bs), b2))) {
    return true;
  } else {
    return xaBeWasmBytesHas3P(tail(bs), b0, b1, b2);
  }
}

/** Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission. */
// local
function xaBeWasmF32DivsqrtSrc(): unknown {
  return ("(air-module wasm_f32_ds\n" + "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" + "    (attrs (effects read write) loop-opt)\n" + "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" + "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n" + "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" + "      (= (vs (vec f32 4)) (v.sqrt va))\n" + "      (= (vr (vec f32 4)) (v.div vs vb))\n" + "      (v.store (type (vec f32 4)) d (i 11) vr)\n" + "      (ret d))))\n");
}

/** Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`. */
// local
function xaBeWasmW256StSrc(): unknown {
  return ("(air-module wasm_w256\n" + "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" + "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" + "    (block vz () (v.zeroupper) (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" + "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" + "    (block done ((ix i64)) (ret d))))\n");
}

/** Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip. */
// local
function xaBeWasmW256BadSrc(): unknown {
  return ("(air-module wasm_w256_bad\n" + "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" + "    (block vz () (v.zeroupper) (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" + "    (block done ((ix i64)) (ret d))\n" + "    (block done2 ((iy i64)) (ret a))))\n");
}

/** Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt. */
export function xaBeWasmW256Selftest(): unknown {
  const infos = mapPut(mapPut(mapPut(mapPut(new Map(), "rt_wasm_oob_trap", [0n]), "__wasm_chk16", [1n]), "__wasm_chk32", [2n]), "__wasm_chk32_off", [3n]);
  const mc = mapPut(mapPut(new Map(), "nogc", new Map()), "fns", infos);
  const pr = xaAirParseStr(xaBeWasmW256StSrc());
  const fn0 = (al_truthy(head(pr)) ? head(xaAirModFuncs(tail(pr))) : null);
  const fn1 = ((fn0 === null) ? null : xaBeWasmW256Fn(fn0, mc));
  const rec = ((fn1 === null) ? null : head(xaBeWasmCompileFn(fn0, null, null, null, mc)));
  const body = ((rec === null) ? null : reverse(nth(4n, rec)));
  const hasLd16 = xaBeWasmBytesHas4P(body, 253n, 0n, 4n, 16n);
  const hasSt16 = xaBeWasmBytesHas4P(body, 253n, 11n, 4n, 16n);
  const hasNloop = xaBeWasmBytesHas3P(body, 12n, 0n, 11n);
  const bpr = xaAirParseStr(xaBeWasmW256BadSrc());
  const bfn0 = (al_truthy(head(bpr)) ? head(xaAirModFuncs(tail(bpr))) : null);
  const bfn1 = ((bfn0 === null) ? null : xaBeWasmW256Fn(bfn0, mc));
  const badOk = (
    al_bool((!(bfn1 === null))) &&
    (
      al_bool((!al_truthy(xaAirOptLvAvx2P(bfn1)))) &&
      al_bool(((xaAirFnBlkidx(bfn1).get("h4") ?? null) === null))
    )
  );
  const dpr = xaAirParseStr(xaBeWasmF32DivsqrtSrc());
  const dfn0 = (al_truthy(head(dpr)) ? head(xaAirModFuncs(tail(dpr))) : null);
  const drec = ((dfn0 === null) ? null : head(xaBeWasmCompileFn(dfn0, null, null, null, mc)));
  const dbody = ((drec === null) ? null : reverse(nth(4n, drec)));
  const hasF32Sqrt = xaBeWasmBytesHas3P(dbody, 253n, 227n, 1n);
  const hasF32Div = xaBeWasmBytesHas3P(dbody, 253n, 231n, 1n);
  const ok = (
    (!(fn1 === null))
      ? (
        (!al_truthy(xaAirOptLvAvx2P(fn1)))
          ? (
            al_truthy(hasLd16)
              ? (
                al_truthy(hasSt16)
                  ? (
                    al_truthy(hasNloop)
                      ? (al_truthy(badOk) ? (al_truthy(hasF32Sqrt) ? hasF32Div : null) : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if (al_truthy(ok)) {
    return true;
  } else {
    throw new Error(("wasm-w256 selftest: " + formatSexp(
  [
    sym("ld16"),
    hasLd16,
    sym("st16"),
    hasSt16,
    sym("nloop"),
    hasNloop,
    sym("bad"),
    badOk,
    sym("f32-sqrt"),
    hasF32Sqrt,
    sym("f32-div"),
    hasF32Div
  ]
)));
  }
}

/** CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`). */
/** @caps !io */
export function xaBeWasmW256SelftestCli(): unknown {
  xaBeWasmW256Selftest();
  print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt");
  return 0n;
}

