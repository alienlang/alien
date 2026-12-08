// [Alien pure view (ts) | 21 fns, 0 structs | 2 effectful]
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

