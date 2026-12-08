// [Alien pure view (ts) | 83 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True when dual entries may be built: not for an `.xao` unit (other units call its names directly), the sandbox (its
 * step budget counts calls), `--profile` (counters are kept per name) or `--check-contracts`.
 */
export function xaAirLDualOnP(cmod: unknown): unknown {
  const op = xaCmodXcmobjpfx(cmod);
  return (
    (al_bool((op === null)) || al_equal(al_len(op), 0n)) &&
    (
      al_bool((xaCmodXcmprof(cmod) === null)) &&
      (al_bool((!al_truthy(xaCmodSandboxP(cmod)))) && al_bool((!al_truthy(xaCmodContractsP(cmod)))))
    )
  );
}

/** Name of the raw worker of dual-entry function `nm`. */
export function xaAirLDualWname(nm: unknown): unknown {
  return ("__air_lam_" + (nm + "_f64"));
}

/** Worker the signature `sig` of a dual-entry function sends direct calls to (slots 6..7 `'dual W`), else nil. */
export function xaAirLDualTarget(sig: unknown): unknown {
  if (al_eq(xaAirLNthOrNil(sig, 6n), sym("dual"))) {
    return xaAirLNthOrNil(sig, 7n);
  } else {
    return null;
  }
}

/**
 * Lambda-lifting root of definition `fname`: a dual-entry worker lifts its lambdas as its wrapper's own, so they get
 * the wrapper's labels and backtrace name.
 */
export function xaAirLDualRoot(fname: unknown, fnSigs: unknown): unknown {
  const o = (stringp(fname) ? xaAirLamOwner(fname) : null);
  if ((stringp(o) && al_equal(xaAirLDualTarget(xaSbGetVal(o, fnSigs)), fname))) {
    return o;
  } else {
    return fname;
  }
}

/**
 * True when definition `d` is a dual-entry candidate: visible outside its module, neither the entry, a main
 * definition nor a runtime hook, with an `f64` parameter guard or a single `f64` return guard, string parameter names,
 * a worker name free both as a definition and as a parameter (the wrapper's call of the worker would reach the
 * parameter), no local binding of an f64 builtin name (xa-air-l-dual-shadow-p), and not an -O2 inlinable struct field
 * accessor (7c inlines those instead).
 */
export function xaAirLDualCandP(d: unknown, locals: unknown, exports: unknown, fnSigs: unknown, cmod: unknown, tfn: unknown): unknown {
  const nm = nth(0n, d);
  const rg = nth(7n, d);
  return (
    stringp(nm)
      ? (
        (nth(5n, d) === null)
          ? (
            (!(al_equal(nm, tfn)))
              ? (
                al_truthy(((!(al_truthy(xaSbGetVal(nm, locals)))) ? true : xaSbHasP(nm, exports)))
                  ? (
                    (!al_truthy(xaAirLCwHookNameP(nm)))
                      ? (
                        al_truthy(al_or(
                          xaAirLDualF64P(nth(6n, d)),
                          () => (
                            al_equal(nth(2n, d), 1n) &&
                            (pairp(rg) && (al_bool((tail(rg) === null)) && al_equal(head(rg), "f64")))
                          )
                        ))
                          ? (
                            al_truthy(xaAirLDualNamesP(nth(9n, d), xaListLen(nth(1n, d))))
                              ? (
                                al_bool((!(al_truthy(xaSbHasP(xaAirLDualWname(nm), fnSigs))))) &&
                                (
                                  al_bool((!(al_truthy(xaSbHasP(
                                    xaAirLDualWname(nm),
                                    xaAirLDualBindNames(nth(9n, d), xaAirLDualBindNames(nth(1n, d), new Map()))
                                  ))))) &&
                                  (
                                    al_bool((!al_truthy(xaAirLDualShadowP(d)))) &&
                                    al_bool((!(al_truthy(xaCmodO2P(cmod)) &&
                                      (!(xaCmodTyptbl(cmod) === null)) &&
                                      (!(xaAirLSaccEntry(d, fnSigs, cmod) === null)))))
                                  )
                                )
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
      )
      : null
  );
}

/**
 * True when `d` binds the name of an f64 builtin the unboxed convention reads as an unboxed use
 * (xa-air-l-rcc-f64-op-class) as a parameter, a `let`/`let*`/`bind`/`mv-let`/`lambda` binder or a `match` pattern
 * variable: a call of that local would get a raw parameter re-boxed, a new object in place of the caller's.
 */
export function xaAirLDualShadowP(d: unknown): unknown {
  return al_or(
    xaAirLDualBindersOpP(nth(9n, d)),
    () => al_or(
      xaAirLDualBindersOpP(nth(1n, d)),
      () => xaAirLDualShadowScan((pairp(nth(4n, d)) ? nth(4n, d) : null))
    )
  );
}

/** True when a symbol or string anywhere in the worklist `stk` (a `match` pattern, deep) names an f64 builtin. */
export function xaAirLDualOpNamesP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (pairp(head(stk))) {
    return xaAirLDualOpNamesP(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))));
  } else if (al_truthy(xaAirLDualOpNameP(head(stk)))) {
    return true;
  } else {
    return xaAirLDualOpNamesP(tail(stk));
  }
}

/** True when binder `b` (a string or symbol) names an f64 builtin the unboxed convention reads as an unboxed use. */
export function xaAirLDualOpNameP(b: unknown): unknown {
  const h = (stringp(b) ? xaBiName(b) : ((symbolp(b) && (!(b === null))) ? xaBiName(symbolToString(b)) : null));
  return (
    stringp(h) &&
    (
      al_bool((xaAirLRccF64OpClass(h, null) > 0n)) ||
      (
        al_equal(h, "f64-vec-set") ||
        (al_equal(h, "f32-vec-set") || (al_equal(h, "ffi-write-f64") || al_equal(h, "ffi-write-f32")))
      )
    )
  );
}

/** True when a form of the worklist `stk` binds an f64 builtin name (xa-air-l-dual-shadow-p). */
export function xaAirLDualShadowScan(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((!pairp(head(stk)))) {
    return xaAirLDualShadowScan(tail(stk));
  } else {
    const e = head(stk);
    const h = ((symbolp(head(e)) && (!(head(e) === null))) ? symbolToString(head(e)) : "");
    if (((al_equal(h, "let") ||
        al_equal(h, "let*") ||
        al_equal(h, "bind") ||
        al_equal(h, "mv-let") ||
        al_equal(h, "lambda")) &&
      pairp(tail(e)) &&
      al_truthy(xaAirLDualBindersOpP(nth(1n, e))))) {
      return true;
    } else if ((al_equal(h, "match") &&
      al_truthy(xaAirLDualPatternsOpP((pairp(tail(e)) ? tail(tail(e)) : null))))) {
      return true;
    } else {
      return xaAirLDualShadowScan(xaAirLDualPushAll(e, tail(stk)));
    }
  }
}

/** True when a binder list `bs` (names, `(name init)` or `((name type) init)` forms) names an f64 builtin. */
export function xaAirLDualBindersOpP(bs: unknown): unknown {
  if ((!pairp(bs))) {
    return xaAirLDualOpNameP(bs);
  } else if (al_truthy(xaAirLDualOpNameP(((!pairp(head(bs))) ? head(bs) : (pairp(head(head(bs))) ? head(head(head(bs))) : head(head(bs))))))) {
    return true;
  } else {
    return xaAirLDualBindersOpP(tail(bs));
  }
}

/** True when the pattern of a `match` clause of `cls` holds an f64 builtin name (a pattern variable). */
export function xaAirLDualPatternsOpP(cls: unknown): unknown {
  if ((!pairp(cls))) {
    return null;
  } else if ((pairp(head(cls)) && al_truthy(xaAirLDualOpNamesP([head(head(cls))])))) {
    return true;
  } else {
    return xaAirLDualPatternsOpP(tail(cls));
  }
}

/** Worklist `stk` plus the elements of the (possibly improper) list `xs`. */
export function xaAirLDualPushAll(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirLDualPushAll(tail(xs), cons(head(xs), stk));
  } else {
    return stk;
  }
}

/** True when a guard list holds an `f64` scalar guard. */
export function xaAirLDualF64P(gs: unknown): unknown {
  if ((!pairp(gs))) {
    return null;
  } else if (al_equal(head(gs), "f64")) {
    return true;
  } else {
    return xaAirLDualF64P(tail(gs));
  }
}

/** True when `names` is a list of exactly `n` strings. */
export function xaAirLDualNamesP(names: unknown, n: unknown): unknown {
  if ((names === null)) {
    return al_bool((n === 0n));
  } else if (((!pairp(names)) || (!stringp(head(names))))) {
    return null;
  } else {
    return xaAirLDualNamesP(tail(names), al_wrap((n - 1n)));
  }
}

/**
 * Dual-entry candidates of `defs` (none in `cands`, the closed-world candidates), each mapped to its guard kinds as
 * xa-air-l-cw-cands maps a candidate.
 */
export function xaAirLDualCands(defs: unknown, locals: unknown, exports: unknown, fnSigs: unknown, cmod: unknown, tfn: unknown, cands: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    return xaAirLDualCands(tail(defs), locals, exports, fnSigs, cmod, tfn, cands, (
      (stringp(nth(0n, d)) &&
        (!(al_truthy(xaSbHasP(nth(0n, d), cands)))) &&
        (!(al_truthy(xaSbHasP(nth(0n, d), acc)))) &&
        al_truthy(xaAirLDualCandP(d, locals, exports, fnSigs, cmod, tfn)))
        ? xaSbPut(nth(0n, d), xaAirLCwGuards(d), acc)
        : acc
    ));
  }
}

/** Map `m` with the entries of `src` named by `ks` added. */
export function xaAirLDualMerge(ks: unknown, src: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaAirLDualMerge(tail(ks), src, xaSbPut(head(ks), xaSbGetVal(head(ks), src), m));
  }
}

/** Set `acc` plus each key of `ks` that set `b` holds (`in-p` true) or lacks (`in-p` nil). */
export function xaAirLDualFilter(ks: unknown, b: unknown, inP: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirLDualFilter(tail(ks), b, inP, (
      al_eq(al_bool((!(al_truthy(xaSbHasP(head(ks), b))))), al_bool((!al_truthy(inP))))
        ? xaSbPut(head(ks), true, acc)
        : acc
    ));
  }
}

/**
 * Closed-world context `ctx` with escaped set (slot 3) `esc`, boxed-return set (slot 13) `noraw` and set (slot 14)
 * `skip` of the functions only ever entered from outside (xa-air-l-rcc-tail-map).
 */
export function xaAirLDualCtx(ctx: unknown, esc: unknown, noraw: unknown, skip: unknown): unknown {
  return [
    al_vec_ref(ctx, 0n),
    al_vec_ref(ctx, 1n),
    al_vec_ref(ctx, 2n),
    esc,
    al_vec_ref(ctx, 4n),
    al_vec_ref(ctx, 5n),
    al_vec_ref(ctx, 6n),
    al_vec_ref(ctx, 7n),
    al_vec_ref(ctx, 8n),
    al_vec_ref(ctx, 9n),
    al_vec_ref(ctx, 10n),
    al_vec_ref(ctx, 11n),
    al_vec_ref(ctx, 12n),
    noraw,
    skip
  ];
}

/** True when context `ctx` keeps dual-entry candidate `nm` boxed-return (used as a value, or not always fresh). */
export function xaAirLDualNorawP(nm: unknown, ctx: unknown): unknown {
  return ((al_len(ctx) > 13n) ? xaSbHasP(nm, al_vec_ref(ctx, 13n)) : null);
}

/** The set of functions only ever entered from outside that context `ctx` carries (slot 14), else nil. */
export function xaAirLDualSkip(ctx: unknown): unknown {
  if ((al_len(ctx) > 14n)) {
    return al_vec_ref(ctx, 14n);
  } else {
    return null;
  }
}

/**
 * Representations and rewritten definitions for the closed-world scan result `sr` (`(ctx . body-kinds)`) with the
 * dual-entry candidates of `dset` that have a direct call live (one only ever entered from outside gains nothing and,
 * when fresh, constrains no raw return, xa-air-l-rcc-tail-map), each one given a raw position split into its wrapper
 * and worker. A possibly shared definition that a candidate reaches through tail calls (`tr`) keeps a boxed return, as
 * the boxed candidate's tail call forces without dual entries. `sqs` are the definitions' setq sets
 * (xa-cwh-apply-defs). Returns `(fn-sigs defs)`.
 */
export function xaAirLDualFinish(defs: unknown, sqs: unknown, sr: unknown, dset: unknown, fnSigs: unknown, cmod: unknown, tfn: unknown): unknown {
  const ctx = head(sr);
  const esc = al_vec_ref(ctx, 3n);
  const rel = xaAirLDualRelevant(defs, mapKeys(dset));
  const sh = xaAirLDualSharedSet(rel);
  const tr = xaAirLDualTailReach(mapKeys(dset), xaAirLDualTailCallees(rel, fnSigs, new Map()), new Map());
  const eu = xaAirLDualFilter(mapKeys(dset), esc, null, esc);
  const live = xaAirLDualFilter(mapKeys(dset), al_vec_ref(ctx, 12n), true, new Map());
  const outer = xaAirLDualFilter(mapKeys(xaAirLDualFilter(mapKeys(dset), al_vec_ref(ctx, 12n), null, new Map())), esc, null, new Map());
  const fs = xaAirLRccApply(
    defs,
    xaAirLDualCtx(ctx, xaAirLDualFilter(mapKeys(eu), live, null, new Map()), xaAirLDualFilter(mapKeys(tr), sh, true, xaAirLDualFilter(mapKeys(live), sh, true, xaAirLDualFilter(mapKeys(esc), live, true, new Map()))), xaAirLDualFilter(mapKeys(outer), sh, null, new Map())),
    xaAirLRccFpCap(cmod),
    fnSigs
  );
  const duals = xaAirLDualChosen(mapKeys(live), fs, new Map());
  const wctx = xaAirLDualCtx(ctx, xaAirLDualFilter(mapKeys(eu), duals, null, new Map()), new Map(), new Map());
  const rdefs = xaCwhApplyDefs(
    xaAirLCwRewriteDefs(defs, wctx, tail(sr), cmod, tfn, null),
    sqs,
    al_vec_ref(ctx, 10n),
    null
  );
  if ((al_len(duals) === 0n)) {
    return [fs, rdefs];
  } else {
    return [xaAirLDualSigs(mapKeys(duals), fs), xaAirLDualSplit(defs, rdefs, duals, cmod, null)];
  }
}

/** Map of each string definition name of `defs` to the set of definitions its body tail-calls (xa-air-l-rcc-tails). */
export function xaAirLDualTailCallees(defs: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const nm = nth(0n, head(defs));
    return xaAirLDualTailCallees(tail(defs), fnSigs, (
      stringp(nm)
        ? xaSbPut(nm, xaAirLRccTails(xaAirLRccPushLast(nth(4n, head(defs)), null), fnSigs, new Map()), acc)
        : acc
    ));
  }
}

/**
 * Set `seen` plus the names of worklist `ks` and, transitively, the definitions they tail-call (`tm`,
 * xa-air-l-dual-tail-callees).
 */
export function xaAirLDualTailReach(ks: unknown, tm: unknown, seen: unknown): unknown {
  if ((ks === null)) {
    return seen;
  } else if (al_truthy(xaSbHasP(head(ks), seen))) {
    return xaAirLDualTailReach(tail(ks), tm, seen);
  } else {
    const cs = xaSbGetVal(head(ks), tm);
    return xaAirLDualTailReach(((cs === null) ? tail(ks) : xaAppendFast(mapKeys(cs), tail(ks))), tm, xaSbPut(head(ks), true, seen));
  }
}

/** The names among `ks` that the representation table `fs` gives a raw parameter or return, as a set. */
export function xaAirLDualChosen(ks: unknown, fs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirLDualChosen(tail(ks), fs, ((xaAirLRccOf(head(ks), fs) === null) ? acc : xaSbPut(head(ks), true, acc)));
  }
}

/**
 * Signatures with each dual-entry function `nm` of `ks` boxed again, its slots 6..7 (`'dual W`) sending direct calls
 * to the worker `W`, which carries `nm`'s representation.
 */
export function xaAirLDualSigs(ks: unknown, fs: unknown): unknown {
  if ((ks === null)) {
    return fs;
  } else {
    const nm = head(ks);
    const sig = xaSbGetVal(nm, fs);
    const w = xaAirLDualWname(nm);
    return xaAirLDualSigs(tail(ks), xaSbPut(
      nm,
      [nth(0n, sig), nth(1n, sig), nth(2n, sig), nth(3n, sig), nth(4n, sig), null, sym("dual"), w],
      xaSbPut(w, sig, fs)
    ));
  }
}

/**
 * Definitions `rdefs` (rewritten from `defs`, in order) with each dual-entry function replaced by its wrapper and then
 * its worker, so the worker's code directly follows the wrapper's; the worker passes the shared W13-C guard-elision hook.
 */
export function xaAirLDualSplit(defs: unknown, rdefs: unknown, duals: unknown, cmod: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    const nd = head(rdefs);
    return xaAirLDualSplit(tail(defs), tail(rdefs), duals, cmod, (
      (stringp(nth(0n, d)) && al_truthy(xaSbHasP(nth(0n, d), duals)))
        ? cons(
          xaAirLWorkerDropGuards(cons(xaAirLDualWname(nth(0n, d)), tail(nd))),
          cons(xaAirLDualWrapper(d, cmod), acc)
        )
        : cons(nd, acc)
    ));
  }
}

/**
 * Boxed wrapper of dual-entry definition `d`: its parameters and scalar guards, its struct guards (field 12) around one
 * call of the worker, and no return guard (the worker's result is checked or proven; a raw one is boxed here).
 */
export function xaAirLDualWrapper(d: unknown, cmod: unknown): unknown {
  const call = [cons(stringToSymbol(xaAirLDualWname(nth(0n, d))), xaAirLDualSyms(nth(9n, d), null))];
  const sgi = ((xaListLen(d) > 12n) ? nth(12n, d) : null);
  const body = (
    (sgi === null)
      ? call
      : xaAirLCwRewrapBody([call, nth(1n, sgi), nth(2n, sgi), nth(3n, sgi), nth(4n, sgi)], null, cmod)
  );
  return xaDwsDefKeep(
    d,
    [
      nth(0n, d),
      nth(1n, d),
      nth(2n, d),
      nth(3n, d),
      body,
      null,
      nth(6n, d),
      null,
      nth(8n, d),
      nth(9n, d),
      null,
      null
    ]
  );
}

/** Symbols of parameter names, in order. */
export function xaAirLDualSyms(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaAirLDualSyms(tail(names), cons(stringToSymbol(head(names)), acc));
  }
}

/**
 * Set of the definitions of `defs` whose result may be an existing object (class not empty): the least fixpoint of the
 * classes, so a cycle of definitions with fresh leaves stays fresh. When the fuel runs out every definition counts.
 */
export function xaAirLDualSharedSet(defs: unknown): unknown {
  const dn = xaAirLDualDefSet(defs, new Map());
  const lk = xaAirLDualLeakMap(defs, dn, new Map());
  const cls = xaAirLDualClassFix(defs, dn, lk, new Map(), al_wrap((al_wrap((2n * xaListLen(defs))) + 4n)));
  return xaAirLDualFilter(mapKeys(cls), cls, true, new Map());
}

/**
 * The definitions of `defs` whose classes those of the definitions named `ks` can depend on: those and, transitively,
 * every definition whose name occurs in their bodies.
 */
export function xaAirLDualRelevant(defs: unknown, ks: unknown): unknown {
  const dm = xaAirLDualBodyMap(defs, new Map());
  return xaAirLDualKeepDefs(defs, xaAirLDualReach(ks, dm, new Map()), null);
}

/** Map of each string definition name of `defs` to the list of its bodies (a name may be defined twice). */
export function xaAirLDualBodyMap(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else if (stringp(nth(0n, head(defs)))) {
    return xaAirLDualBodyMap(tail(defs), xaSbPut(nth(0n, head(defs)), cons(nth(4n, head(defs)), xaSbGetVal(nth(0n, head(defs)), acc)), acc));
  } else {
    return xaAirLDualBodyMap(tail(defs), acc);
  }
}

/** Set `seen` plus the names of worklist `ks` and, transitively, every definition name of `dm` in their bodies. */
export function xaAirLDualReach(ks: unknown, dm: unknown, seen: unknown): unknown {
  if ((ks === null)) {
    return seen;
  } else if ((al_truthy(xaSbHasP(head(ks), seen)) || (!(al_truthy(xaSbHasP(head(ks), dm)))))) {
    return xaAirLDualReach(tail(ks), dm, seen);
  } else {
    return xaAirLDualReach(xaAirLDualNamesIn(xaSbGetVal(head(ks), dm), dm, seen, tail(ks)), dm, xaSbPut(head(ks), true, seen));
  }
}

/** Worklist `ks` plus each definition name of `dm` not yet `seen` that occurs anywhere in the forms of worklist `stk`. */
export function xaAirLDualNamesIn(stk: unknown, dm: unknown, seen: unknown, ks: unknown): unknown {
  if ((stk === null)) {
    return ks;
  } else if (pairp(head(stk))) {
    return xaAirLDualNamesIn(xaAirLDualPushAll(head(stk), tail(stk)), dm, seen, ks);
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)))) {
    const n = symbolToString(head(stk));
    return xaAirLDualNamesIn(tail(stk), dm, seen, ((al_truthy(xaSbHasP(n, dm)) && (!(al_truthy(xaSbHasP(n, seen))))) ? cons(n, ks) : ks));
  } else {
    return xaAirLDualNamesIn(tail(stk), dm, seen, ks);
  }
}

/** The definitions of `defs` named in set `keep`, in order. */
export function xaAirLDualKeepDefs(defs: unknown, keep: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else if ((stringp(nth(0n, head(defs))) && al_truthy(xaSbHasP(nth(0n, head(defs)), keep)))) {
    return xaAirLDualKeepDefs(tail(defs), keep, cons(head(defs), acc));
  } else {
    return xaAirLDualKeepDefs(tail(defs), keep, acc);
  }
}

/** Set of the string names of `defs`. */
export function xaAirLDualDefSet(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else if (stringp(nth(0n, head(defs)))) {
    return xaAirLDualDefSet(tail(defs), xaSbPut(nth(0n, head(defs)), true, acc));
  } else {
    return xaAirLDualDefSet(tail(defs), acc);
  }
}

/**
 * Iterate xa-air-l-dual-class-round over `defs` (names `dn`, leaky parameters `lk`) until no class `cls` (name ->
 * non-empty index list or `'all`) grows.
 */
export function xaAirLDualClassFix(defs: unknown, dn: unknown, lk: unknown, cls: unknown, fuel: unknown): unknown {
  const r = xaAirLDualClassRound(defs, dn, lk, cls, null);
  if ((tail(r) === null)) {
    return head(r);
  } else if ((fuel <= 0n)) {
    return xaAirLDualAllMap(mapKeys(dn), new Map());
  } else {
    return xaAirLDualClassFix(defs, dn, lk, head(r), al_wrap((fuel - 1n)));
  }
}

/** Map of every name of `ks` to `'all`. */
export function xaAirLDualAllMap(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirLDualAllMap(tail(ks), xaSbPut(head(ks), sym("all"), acc));
  }
}

/**
 * One round: reclass each definition of `defs` from the classes `cls` (`'all` for one that binds an f64 builtin name,
 * which the use counts of xa-air-l-dual-clear-p would misread). Returns `(cls . changed)`.
 */
export function xaAirLDualClassRound(defs: unknown, dn: unknown, lk: unknown, cls: unknown, changed: unknown): unknown {
  if ((defs === null)) {
    return cons(cls, changed);
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const old = (stringp(nm) ? xaSbGetVal(nm, cls) : null);
    const new_ = (((!stringp(nm)) || al_eq(old, sym("all"))) ? old : (((!(al_equal(nth(3n, d), 0n))) || al_truthy(xaAirLDualShadowP(d))) ? sym("all") : xaAirLDualUnleaked(xaAirLDualClassP(xaAirLDualTailItems(d), dn, cls, old), xaSbGetVal(nm, lk))));
    const grew = al_bool((!(al_equal(new_, old))));
    return xaAirLDualClassRound(tail(defs), dn, lk, (al_truthy(grew) ? xaSbPut(nm, new_, cls) : cls), (al_truthy(changed) ? changed : grew));
  }
}

/** Class `c`, or `'all` when it may hand back a parameter of `leaky` (indices, xa-air-l-dual-leak-map). */
export function xaAirLDualUnleaked(c: unknown, leaky: unknown): unknown {
  if ((pairp(c) && al_truthy(xaAirLDualAnyIxP(c, leaky)))) {
    return sym("all");
  } else {
    return c;
  }
}

/** True when an index of list `xs` is in list `ys`. */
export function xaAirLDualAnyIxP(xs: unknown, ys: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaAirLDualHasIxP(head(xs), ys))) {
    return true;
  } else {
    return xaAirLDualAnyIxP(tail(xs), ys);
  }
}

/**
 * Map of each string definition name of `defs` to the indices of the parameters its body may keep or pass on (a use
 * that is neither a tail result, an unboxed f64 operand nor an argument of a tail call of a definition of `dn`).
 */
export function xaAirLDualLeakMap(defs: unknown, dn: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    return xaAirLDualLeakMap(tail(defs), dn, (
      stringp(nm)
        ? xaSbPut(
          nm,
          xaAirLDualLeaky(nth(9n, d), (pairp(nth(4n, d)) ? nth(4n, d) : null), dn, 0n, xaSbGetVal(nm, acc)),
          acc
        )
        : acc
    ));
  }
}

/** Indices from `i` of the names of `names` with another use in the forms `body` (xa-air-l-dual-leak-map), onto `acc`. */
export function xaAirLDualLeaky(names: unknown, body: unknown, dn: unknown, i: unknown, acc: unknown): unknown {
  if ((!pairp(names))) {
    return acc;
  } else {
    return xaAirLDualLeaky(tail(names), body, dn, al_wrap((i + 1n)), (
      (stringp(head(names)) &&
        (!(xaAirLDualOcc(body, head(names), 0n) === al_wrap((xaAirLDualSafe(body, head(names), dn, 0n) + al_wrap((xaAirLDualTailc(xaAirLDualPushLast(body, null), head(names), 0n) + xaAirLDualTailargs(xaAirLDualPushLast(body, null), head(names), dn, 0n))))))))
        ? cons(i, acc)
        : acc
    ));
  }
}

/**
 * Arguments that are the symbol named `n` of the calls of definitions of `dn` in the tail positions of worklist `stk`
 * that end the function (not a `cond` test or an `and`/`or` operand before the last), onto `acc`: such a call hands
 * the argument back only as its callee's class says.
 */
export function xaAirLDualTailargs(stk: unknown, n: unknown, dn: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    const h = ((pairp(e) && symbolp(head(e)) && (!(head(e) === null))) ? symbolToString(head(e)) : "");
    const args = (pairp(e) ? tail(e) : null);
    if ((!pairp(e))) {
      return xaAirLDualTailargs(rem, n, dn, acc);
    } else if (al_equal(h, "if")) {
      return xaAirLDualTailargs(xaAirLDualPushAll((pairp(args) ? tail(args) : null), rem), n, dn, acc);
    } else if (al_equal(h, "cond")) {
      return xaAirLDualTailargs(xaAirLDualBodyLasts(args, rem), n, dn, acc);
    } else if (al_equal(h, "case")) {
      return xaAirLDualTailargs(xaAirLDualBodyLasts((pairp(args) ? tail(args) : null), rem), n, dn, acc);
    } else if ((al_equal(h, "progn") || al_equal(h, "and") || al_equal(h, "or"))) {
      return xaAirLDualTailargs(xaAirLDualPushLast(args, rem), n, dn, acc);
    } else if ((al_equal(h, "when") || al_equal(h, "unless") || al_equal(h, "let") || al_equal(h, "let*"))) {
      return xaAirLDualTailargs(xaAirLDualPushLast((pairp(args) ? tail(args) : null), rem), n, dn, acc);
    } else if ((al_equal(h, "mv-let") || al_equal(h, "bind"))) {
      return xaAirLDualTailargs(xaAirLDualPushLast(((pairp(args) && pairp(tail(args))) ? tail(tail(args)) : null), rem), n, dn, acc);
    } else if (al_truthy(xaSbHasP(h, dn))) {
      return xaAirLDualTailargs(rem, n, dn, xaAirLDualOccArgs(args, n, acc));
    } else {
      return xaAirLDualTailargs(rem, n, dn, acc);
    }
  }
}

/** Worklist `stk` plus the last form of each clause of `cls` that has a body (a test-only `cond` clause has none). */
export function xaAirLDualBodyLasts(cls: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else if ((pairp(head(cls)) && pairp(tail(head(cls))))) {
    return xaAirLDualBodyLasts(tail(cls), cons(head(reverse(head(cls))), stk));
  } else {
    return xaAirLDualBodyLasts(tail(cls), stk);
  }
}

/** Worklist `((form . bound))` of definition `d`: its last body form, with each parameter bound to `(index . guard)`. */
export function xaAirLDualTailItems(d: unknown): unknown {
  if (pairp(nth(4n, d))) {
    return [
      cons(
        head(reverse(nth(4n, d))),
        xaAirLDualParamGuards(nth(9n, d), nth(6n, d), 0n, xaAirLDualBindNames(nth(1n, d), new Map()))
      )
    ];
  } else {
    return null;
  }
}

/** Map `acc` plus each parameter name of `names` (from index `i`) bound to `(i . guard)` (guard `t` when it has none). */
export function xaAirLDualParamGuards(names: unknown, gs: unknown, i: unknown, acc: unknown): unknown {
  if ((!pairp(names))) {
    return acc;
  } else {
    return xaAirLDualParamGuards(tail(names), (pairp(gs) ? tail(gs) : null), al_wrap((i + 1n)), (
      stringp(head(names))
        ? xaSbPut(head(names), cons(i, ((pairp(gs) && stringp(head(gs))) ? head(gs) : true)), acc)
        : acc
    ));
  }
}

/** Map `acc` plus the binder names of `xs` (strings, symbols, `(name init)` or `((name type) init)` forms) bound to `t`. */
export function xaAirLDualBindNames(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xaAirLDualBindNames(tail(xs), xaAirLDualBindOne(head(xs), acc));
  }
}

/** Map `acc` plus the name binder `b` introduces. */
export function xaAirLDualBindOne(b: unknown, acc: unknown): unknown {
  if (stringp(b)) {
    return xaSbPut(b, true, acc);
  } else if ((symbolp(b) && (!(b === null)))) {
    return xaSbPut(symbolToString(b), true, acc);
  } else if (pairp(b)) {
    return xaAirLDualBindOne(head(b), acc);
  } else {
    return acc;
  }
}

/**
 * Class of the values the worklist `stk` of `(form . bound)` items may return, joined onto `acc` (an index list, or
 * `'all`), given the definition names `dn` and the classes `cls`; `bound` maps the names in scope (a parameter to
 * `(index . guard)`, a clear `let` local to `('let init . bound)` (xa-air-l-dual-let-binds), any other binder to `t`),
 * which also shadow call heads.
 */
export function xaAirLDualClassP(stk: unknown, dn: unknown, cls: unknown, acc: unknown): unknown {
  if (((stk === null) || al_eq(acc, sym("all")))) {
    return acc;
  } else {
    const e = head(head(stk));
    const bd = tail(head(stk));
    const hd = ((pairp(e) && symbolp(head(e)) && (!(head(e) === null))) ? symbolToString(head(e)) : null);
    const bn = ((hd === null) ? null : xaBiName(hd));
    if ((numberp(e) || f64p(e))) {
      return sym("all");
    } else if (symbolp(e)) {
      const v = ((e === null) ? null : xaSbGetVal(symbolToString(e), bd));
      if ((pairp(v) && numberp(head(v)))) {
        return xaAirLDualClassP(tail(stk), dn, cls, xaAirLDualAddIx(head(v), acc));
      } else if ((pairp(v) && al_eq(head(v), sym("let")))) {
        return xaAirLDualClassP(cons(tail(v), tail(stk)), dn, cls, acc);
      } else {
        return sym("all");
      }
    } else if (((hd === null) || al_truthy(xaSbHasP(hd, bd)))) {
      return sym("all");
    } else if (al_truthy(xaSbHasP(hd, dn))) {
      const c = xaSbGetVal(hd, cls);
      if (al_eq(c, sym("all"))) {
        return sym("all");
      } else {
        return xaAirLDualClassP(xaAirLDualArgItems(c, tail(e), bd, tail(stk)), dn, cls, acc);
      }
    } else if (al_truthy(xaAirLDualFreshOpP(bn))) {
      return xaAirLDualClassP(tail(stk), dn, cls, acc);
    } else if (al_equal(bn, "f64")) {
      return xaAirLDualClassP((
        al_truthy(xaAirLDualIntP(xaAirLNthOrNil(e, 1n), bd, dn))
          ? tail(stk)
          : cons(cons(xaAirLNthOrNil(e, 1n), bd), tail(stk))
      ), dn, cls, acc);
    } else {
      const ks = xaAirLDualTails(e, bn, bd, dn);
      if (al_eq(ks, sym("bad"))) {
        return sym("all");
      } else {
        return xaAirLDualClassP(xaAppendFast(ks, tail(stk)), dn, cls, acc);
      }
    }
  }
}

/** Index list `acc` with `i` added. */
export function xaAirLDualAddIx(i: unknown, acc: unknown): unknown {
  if (al_truthy(xaAirLDualHasIxP(i, acc))) {
    return acc;
  } else {
    return cons(i, acc);
  }
}

/** True when index `i` is in list `xs`. */
export function xaAirLDualHasIxP(i: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === i)) {
    return true;
  } else {
    return xaAirLDualHasIxP(i, tail(xs));
  }
}

/** Worklist `stk` plus an item for each argument of `args` at an index of `ix` (a callee may hand those back). */
export function xaAirLDualArgItems(ix: unknown, args: unknown, bd: unknown, stk: unknown): unknown {
  if ((ix === null)) {
    return stk;
  } else {
    return xaAirLDualArgItems(tail(ix), args, bd, cons(cons(xaAirLNthOrNil(args, head(ix)), bd), stk));
  }
}

/** True for a builtin whose every result is a newly boxed float, or that never returns (`error`). */
export function xaAirLDualFreshOpP(bn: unknown): unknown {
  return (
    stringp(bn) &&
    (
      al_equal(bn, "f64+") ||
      (
        al_equal(bn, "f64-") ||
        (
          al_equal(bn, "f64*") ||
          (
            al_equal(bn, "f64/") ||
            (
              al_equal(bn, "f64sqrt") ||
              (
                al_equal(bn, "f64-vec-ref") ||
                (
                  al_equal(bn, "f32-vec-ref") ||
                  (
                    al_equal(bn, "f64-vec-dot") ||
                    (
                      al_equal(bn, "f32-vec-dot") ||
                      (
                        al_equal(bn, "f32-vec-dot-at") ||
                        (
                          al_equal(bn, "f64-vec-sum") ||
                          (
                            al_equal(bn, "f32-vec-sum") ||
                            (
                              al_equal(bn, "__xa_raw_f64_ref") ||
                              (
                                al_equal(bn, "bits->f64") ||
                                (
                                  al_equal(bn, "bytes-f64-at") ||
                                  (
                                    al_equal(bn, "ffi-read-f64") ||
                                    (al_equal(bn, "ffi-read-f32") || (al_equal(bn, "ffi-f64-dot-ptr") || al_equal(bn, "error")))
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/**
 * True when `x` is never a float (so `(f64 x)` boxes a new one rather than returning `x`): an integer literal, a
 * parameter guarded as an integer, or a fixnum builtin call (no local or user definition `dn` of that name).
 */
export function xaAirLDualIntP(x: unknown, bd: unknown, dn: unknown): unknown {
  if (numberp(x)) {
    return true;
  } else if (symbolp(x)) {
    const v = ((x === null) ? null : xaSbGetVal(symbolToString(x), bd));
    return (
      pairp(v) &&
      (
        numberp(head(v)) &&
        (al_equal(tail(v), "i64") || (al_equal(tail(v), "fix") || al_equal(tail(v), "int")))
      )
    );
  } else if ((pairp(x) &&
    symbolp(head(x)) &&
    (!(head(x) === null)) &&
    (!(al_truthy(xaSbHasP(symbolToString(head(x)), bd)))) &&
    (al_truthy(xaBiAliasP(symbolToString(head(x)))) ||
      (!(al_truthy(xaSbHasP(symbolToString(head(x)), dn))))))) {
    const h = xaBiName(symbolToString(head(x)));
    return (
      al_equal(h, "fx+") ||
      (
        al_equal(h, "fx-") ||
        (al_equal(h, "fx*") || (al_equal(h, "fx/") || (al_equal(h, "fxmod") || al_equal(h, "len"))))
      )
    );
  } else {
    return null;
  }
}

/**
 * Worklist items for the values form `e` (builtin head name `bn`, bound names `bd`, definition names `dn`) may return,
 * or `'bad` for a form this walk does not follow.
 */
export function xaAirLDualTails(e: unknown, bn: unknown, bd: unknown, dn: unknown): unknown {
  if (al_equal(bn, "if")) {
    if ((xaListLen(e) === 4n)) {
      return [cons(nth(2n, e), bd), cons(nth(3n, e), bd)];
    } else {
      return sym("bad");
    }
  } else if (al_equal(bn, "cond")) {
    return xaAirLDualClauseTails(tail(e), bd, true, null);
  } else if (al_equal(bn, "case")) {
    return xaAirLDualClauseTails((pairp(tail(e)) ? tail(tail(e)) : null), bd, null, null);
  } else if (al_equal(bn, "progn")) {
    return xaAirLDualLast(tail(e), bd);
  } else if ((al_equal(bn, "when") || al_equal(bn, "unless"))) {
    return xaAirLDualLast((pairp(tail(e)) ? tail(tail(e)) : null), bd);
  } else if ((al_equal(bn, "let") || al_equal(bn, "let*"))) {
    const body = (pairp(tail(e)) ? tail(tail(e)) : null);
    return xaAirLDualLast(body, xaAirLDualLetBinds(nth(1n, e), body, al_equal(bn, "let*"), bd, bd, dn));
  } else if ((al_equal(bn, "mv-let") || al_equal(bn, "bind"))) {
    return xaAirLDualLast(((xaListLen(e) >= 3n) ? tail(tail(tail(e))) : null), xaAirLDualBindNames(nth(1n, e), bd));
  } else if ((al_equal(bn, "and") || al_equal(bn, "or"))) {
    return xaAirLDualItems(tail(e), bd, null);
  } else if (al_equal(bn, "->>")) {
    if ((!pairp(tail(e)))) {
      return sym("bad");
    } else if ((tail(tail(e)) === null)) {
      return [cons(nth(1n, e), bd)];
    } else {
      const s = head(reverse(e));
      return [cons((symbolp(s) ? [s] : s), bd)];
    }
  } else {
    return sym("bad");
  }
}

/** Items for the last forms of `cond` (`test-p`: a clause without a body yields its test) or `case` clauses `cls`. */
export function xaAirLDualClauseTails(cls: unknown, bd: unknown, testP: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if (((!pairp(head(cls))) || ((!al_truthy(testP)) && (!pairp(tail(head(cls))))))) {
    return sym("bad");
  } else {
    return xaAirLDualClauseTails(tail(cls), bd, testP, cons(cons(head(reverse(head(cls))), bd), acc));
  }
}

/** One item for the last form of body `forms`, or `'bad` when it is empty. */
export function xaAirLDualLast(forms: unknown, bd: unknown): unknown {
  if (pairp(forms)) {
    return [cons(head(reverse(forms)), bd)];
  } else {
    return sym("bad");
  }
}

/** Items for every form of `xs` (each operand of `and`/`or` may be its value). */
export function xaAirLDualItems(xs: unknown, bd: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xaAirLDualItems(tail(xs), bd, cons(cons(head(xs), bd), acc));
  } else {
    return acc;
  }
}

/**
 * Bound map for the body `body` of a `let` (or, with `star`, a `let*`) with binders `bs`, extending `bd` (`bd0` is the
 * map outside the form): a binder clear in its scope (xa-air-l-dual-clear-p) maps to `('let init . bound)`, so a
 * result through it is its initial form's, any other to `t`.
 */
export function xaAirLDualLetBinds(bs: unknown, body: unknown, star: unknown, bd0: unknown, bd: unknown, dn: unknown): unknown {
  if ((!pairp(bs))) {
    return bd;
  } else {
    const b = head(bs);
    const n = xaAirLDualBinderName(b);
    const v = (
      (stringp(n) &&
        pairp(b) &&
        pairp(tail(b)) &&
        (tail(tail(b)) === null) &&
        al_truthy(xaAirLDualClearP(n, xaAppendFast(tail(bs), body), body, dn)))
        ? cons(sym("let"), cons(nth(1n, b), (al_truthy(star) ? bd : bd0)))
        : true
    );
    return xaAirLDualLetBinds(tail(bs), body, star, bd0, (stringp(n) ? xaSbPut(n, v, bd) : bd), dn);
  }
}

/** Name a binder (`name`, `(name init)` or `((name type) init)`) introduces, or nil. */
export function xaAirLDualBinderName(b: unknown): unknown {
  if (stringp(b)) {
    return b;
  } else if ((symbolp(b) && (!(b === null)))) {
    return symbolToString(b);
  } else if (pairp(b)) {
    return xaAirLDualBinderName(head(b));
  } else {
    return null;
  }
}

/**
 * True when every occurrence of the variable named `n` in the forms `scope` (the later binders and the body) is a
 * tail result of `body` or a direct operand of an unboxed f64 builtin, so its object can leave only as the result. Any
 * other use, a rebinding included, counts against it.
 */
export function xaAirLDualClearP(n: unknown, scope: unknown, body: unknown, dn: unknown): unknown {
  return al_bool((xaAirLDualOcc(scope, n, 0n) === al_wrap((xaAirLDualSafe(scope, n, dn, 0n) + xaAirLDualTailc(xaAirLDualPushLast(body, null), n, 0n)))));
}

/** Occurrences of the symbol named `n` anywhere in the forms of worklist `stk`, onto `acc`. */
export function xaAirLDualOcc(stk: unknown, n: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if (pairp(head(stk))) {
    return xaAirLDualOcc(xaAirLDualPushAll(head(stk), tail(stk)), n, acc);
  } else if (al_truthy(xaAirLDualSymIsP(head(stk), n))) {
    return xaAirLDualOcc(tail(stk), n, al_wrap((acc + 1n)));
  } else {
    return xaAirLDualOcc(tail(stk), n, acc);
  }
}

/**
 * Occurrences of the symbol named `n` in the forms of worklist `stk` as a direct operand of an f64 builtin that the
 * unboxed convention consumes unboxed (xa-air-l-rcc-f64-op-class) and that neither keeps nor returns it.
 */
export function xaAirLDualSafe(stk: unknown, n: unknown, dn: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if ((!pairp(head(stk)))) {
    return xaAirLDualSafe(tail(stk), n, dn, acc);
  } else {
    const e = head(stk);
    const hd = ((symbolp(head(e)) && (!(head(e) === null))) ? symbolToString(head(e)) : null);
    const k = (
      (stringp(hd) &&
        (!(al_truthy(xaSbHasP(hd, dn)))) &&
        (xaAirLRccF64OpClass(xaBiName(hd), null) > 0n))
        ? xaAirLDualOccArgs(tail(e), n, 0n)
        : 0n
    );
    return xaAirLDualSafe(xaAirLDualPushAll(e, tail(stk)), n, dn, al_wrap((acc + k)));
  }
}

/** Elements of `xs` that are the symbol named `n`, onto `acc`. */
export function xaAirLDualOccArgs(xs: unknown, n: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xaAirLDualOccArgs(tail(xs), n, (al_truthy(xaAirLDualSymIsP(head(xs), n)) ? al_wrap((acc + 1n)) : acc));
  }
}

/** True when `x` is the symbol named `n`. */
export function xaAirLDualSymIsP(x: unknown, n: unknown): unknown {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(symbolToString(x), n)));
}

/**
 * Tail results of the forms of worklist `stk` that are the symbol named `n`, onto `acc` (the tail positions of
 * xa-air-l-dual-tails).
 */
export function xaAirLDualTailc(stk: unknown, n: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    const h = ((pairp(e) && symbolp(head(e)) && (!(head(e) === null))) ? symbolToString(head(e)) : "");
    const args = (pairp(e) ? tail(e) : null);
    if ((!pairp(e))) {
      return xaAirLDualTailc(rem, n, (al_truthy(xaAirLDualSymIsP(e, n)) ? al_wrap((acc + 1n)) : acc));
    } else if (al_equal(h, "if")) {
      return xaAirLDualTailc(xaAirLDualPushAll((pairp(args) ? tail(args) : null), rem), n, acc);
    } else if (al_equal(h, "cond")) {
      return xaAirLDualTailc(xaAirLDualClauseLasts(args, rem), n, acc);
    } else if (al_equal(h, "case")) {
      return xaAirLDualTailc(xaAirLDualClauseLasts((pairp(args) ? tail(args) : null), rem), n, acc);
    } else if (al_equal(h, "progn")) {
      return xaAirLDualTailc(xaAirLDualPushLast(args, rem), n, acc);
    } else if ((al_equal(h, "when") || al_equal(h, "unless") || al_equal(h, "let") || al_equal(h, "let*"))) {
      return xaAirLDualTailc(xaAirLDualPushLast((pairp(args) ? tail(args) : null), rem), n, acc);
    } else if ((al_equal(h, "mv-let") || al_equal(h, "bind"))) {
      return xaAirLDualTailc(xaAirLDualPushLast(((pairp(args) && pairp(tail(args))) ? tail(tail(args)) : null), rem), n, acc);
    } else if ((al_equal(h, "and") || al_equal(h, "or"))) {
      return xaAirLDualTailc(xaAirLDualPushAll(args, rem), n, acc);
    } else if ((al_equal(h, "->>") && pairp(args) && (tail(args) === null))) {
      return xaAirLDualTailc(cons(head(args), rem), n, acc);
    } else {
      return xaAirLDualTailc(rem, n, acc);
    }
  }
}

/** Worklist `stk` plus the last form of each clause of `cls` (its test when it has no body). */
export function xaAirLDualClauseLasts(cls: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else if (pairp(head(cls))) {
    return xaAirLDualClauseLasts(tail(cls), cons(head(reverse(head(cls))), stk));
  } else {
    return xaAirLDualClauseLasts(tail(cls), stk);
  }
}

/** Worklist `stk` plus the last form of `forms`. */
export function xaAirLDualPushLast(forms: unknown, stk: unknown): unknown {
  if (pairp(forms)) {
    return cons(head(reverse(forms)), stk);
  } else {
    return stk;
  }
}

/** GPR argument registers the direct conventions fill before TC `extra-args` (8 on AArch64, 6 on x86-64). */
export function xaAirIntGprArgCount(target: unknown): unknown {
  if ((vecp(target) && al_equal(xaAirRaTgtName(target), "aarch64"))) {
    return 8n;
  } else {
    return 6n;
  }
}

/**
 * FP argument registers the direct conventions fill before TC `extra-args`: the first 8 FP registers of `target`, or
 * all of them when it has fewer (6 on Win64).
 */
export function xaAirIntFpArgCount(target: unknown): unknown {
  const n = xaListLen(xaAirRaTgtFp(target));
  if ((n < 8n)) {
    return n;
  } else {
    return 8n;
  }
}

/** Argument entries `(gpr I)`, `(fp REG)` or `(extra E RK)` of the ordered reps `reps`, onto `acc` (reversed). */
export function xaAirIntArgEntries(reps: unknown, target: unknown, gidx: unknown, fidx: unknown, eidx: unknown, acc: unknown): unknown {
  if ((reps === null)) {
    return acc;
  } else {
    const rk = xaAirRaRepKind(xaAirRaNormRep(head(reps)));
    const fpP = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    if ((al_truthy(fpP) && (fidx < xaAirIntFpArgCount(target)))) {
      return xaAirIntArgEntries(tail(reps), target, gidx, al_wrap((fidx + 1n)), eidx, cons([sym("fp"), nth(fidx, xaAirRaTgtFp(target))], acc));
    } else if (al_truthy(fpP)) {
      return xaAirIntArgEntries(tail(reps), target, gidx, al_wrap((fidx + 1n)), al_wrap((eidx + (al_eq(rk, sym("simd")) ? 2n : 1n))), cons([sym("extra"), eidx, rk], acc));
    } else if ((gidx < xaAirIntGprArgCount(target))) {
      return xaAirIntArgEntries(tail(reps), target, al_wrap((gidx + 1n)), fidx, eidx, cons([sym("gpr"), gidx], acc));
    } else {
      return xaAirIntArgEntries(tail(reps), target, al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), cons([sym("extra"), eidx, sym("gpr")], acc));
    }
  }
}

/** Result entries `(gpr R)`, `(fp REG)` or `(mv-root K)` of the ordered result reps `reps`, onto `acc` (reversed). */
export function xaAirIntRetEntries(reps: unknown, target: unknown, gidx: unknown, fidx: unknown, acc: unknown): unknown {
  if ((reps === null)) {
    return acc;
  } else {
    const rk = xaAirRaRepKind(xaAirRaNormRep(head(reps)));
    const fpP = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const trets = xaAirRaTgtRets(target);
    if (al_truthy(fpP)) {
      return xaAirIntRetEntries(tail(reps), target, gidx, al_wrap((fidx + 1n)), cons(
        (
          (fidx < xaAirIntFpArgCount(target))
            ? [sym("fp"), nth(fidx, xaAirRaTgtFp(target))]
            : [sym("fp-overflow"), fidx]
        ),
        acc
      ));
    } else if ((gidx < xaListLen(trets))) {
      return xaAirIntRetEntries(tail(reps), target, al_wrap((gidx + 1n)), fidx, cons([sym("gpr"), nth(gidx, trets)], acc));
    } else {
      return xaAirIntRetEntries(tail(reps), target, al_wrap((gidx + 1n)), fidx, cons([sym("mv-root"), al_wrap((gidx - xaListLen(trets)))], acc));
    }
  }
}

/**
 * Layout `(args-vec rets-vec (n-fp-reg m-tier2 n-fp-ret))` of a signature under convention `conv` (`legacy`,
 * `raw-f64-v2`, `raw-mv`); the stub ignores `conv` and returns today's layout for every convention.
 */
export function xaAirIntArgLayout(target: unknown, conv: unknown, preps: unknown, rreps: unknown): unknown {
  return [
    xaAirListToVec(reverse(xaAirIntArgEntries(preps, target, 0n, 0n, 0n, null))),
    xaAirListToVec(reverse(xaAirIntRetEntries(rreps, target, 0n, 0n, null))),
    [8n, 0n, 8n]
  ];
}

/** Argument entry of position `pos` in layout `lay`. */
export function xaAirIntArgSlot(lay: unknown, pos: unknown): unknown {
  return al_vec_ref(nth(0n, lay), pos);
}

/** Result entry of position `pos` in layout `lay`. */
export function xaAirIntRetSlot(lay: unknown, pos: unknown): unknown {
  return al_vec_ref(nth(1n, lay), pos);
}

/** True when the `fidx`-th FP/SIMD-class argument travels in an FP register under layout `lay` (nil: today's rule). */
export function xaAirIntFpArgRegP(lay: unknown, fidx: unknown): boolean {
  return al_bool((fidx < ((lay === null) ? 8n : nth(0n, nth(2n, lay)))));
}

/** True when the `fidx`-th FP/SIMD-class result returns in an FP register under layout `lay` (nil: today's rule). */
export function xaAirIntFpRetRegP(lay: unknown, fidx: unknown): boolean {
  return al_bool((fidx < ((lay === null) ? 8n : nth(2n, nth(2n, lay)))));
}

/**
 * Layout a call-side consumer derives from the call instruction `ins` alone (its reserved `(abi ...)` clause), or nil
 * for today's convention. No instruction carries the clause until W13-B, so the stub always answers nil.
 */
export function xaAirIntCallLayout(ins: unknown, target: unknown): unknown {
  return null;
}

/** Declared types of the AIR parameters `params` (untyped ones as "val"), onto `acc` (reversed). */
export function xaAirIntParamTypes(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const pty = xaAirVParamType(head(params));
    return xaAirIntParamTypes(tail(params), cons(((pty === null) ? "val" : pty), acc));
  }
}

/** Representations of the entry-block parameter vreg ids `params` in `vregs` (unknown ones as "val"), onto `acc`. */
export function xaAirIntMfnParamReps(vregs: unknown, params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const rep = xaAirRaVidRep(vregs, head(params));
    return xaAirIntMfnParamReps(vregs, tail(params), cons(((rep === null) ? "val" : rep), acc));
  }
}

/**
 * Layout of the own signature of `fn` (an AIR function: parameters and results; an RA `ra-mfn`: its entry-block
 * parameters) under `target`, read by entry, return and RA-preference consumers; nil without a function or target.
 * The stub derives today's legacy layout, so every consumer keeps its current registers.
 */
export function xaAirIntFnLayout(fn: unknown, target: unknown): unknown {
  if ((!vecp(target))) {
    return null;
  } else if ((pairp(fn) && al_eq(head(fn), sym("air-fn")))) {
    return xaAirIntArgLayout(target, sym("legacy"), reverse(xaAirIntParamTypes(xaAirFnParams(fn), null)), xaAirFnRets(fn));
  } else if ((vecp(fn) && (al_len(fn) > 3n) && al_eq(al_vec_ref(fn, 0n), sym("ra-mfn")))) {
    const blks = al_vec_ref(fn, 3n);
    return xaAirIntArgLayout(target, sym("legacy"), (
      (al_len(blks) > 0n)
        ? reverse(xaAirIntMfnParamReps(al_vec_ref(fn, 2n), al_vec_ref(al_vec_ref(blks, 0n), 3n), null))
        : null
    ), null);
  } else {
    return null;
  }
}

/**
 * Layout a block terminator `tm` (op `tm-op`) passes its operands under: the function's own layout `fn-lay` for `ret`,
 * the call layout for `tailcall` / `tailcall.u`, else nil (today's convention).
 */
export function xaAirIntTermLayout(tm: unknown, tmOp: unknown, fnLay: unknown, target: unknown): unknown {
  if (al_equal(tmOp, "ret")) {
    return fnLay;
  } else if ((al_equal(tmOp, "tailcall") || al_equal(tmOp, "tailcall.u"))) {
    return xaAirIntCallLayout(tm, target);
  } else {
    return null;
  }
}

/**
 * XAO object `obj` (XAO1 text or XAO7 bytes per `xao7-p`) of module `cmod` extended with one `(abi-desc ...)` record per
 * finalized guard-eliding worker of the AIR-L module `lmod` (ordered params and rets with rep, class and location, and
 * the dropped guards), called through xa-xao-abi-desc-emit. No worker exists yet, so `obj` is returned unchanged.
 */
export function xaAirDualAbiDesc(cmod: unknown, lmod: unknown, xao7P: unknown, obj: unknown): unknown {
  return obj;
}

