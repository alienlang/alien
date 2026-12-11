// [Alien pure view (ts) | 248 fns, 0 structs | 16 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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

/** List of strings used across compiler-driver symbol, export, and path tables. */
export type XaCompStrList = readonly string[];

/** Pair of strings used for compiler-driver name/label mappings. */
export type XaCompStrPair = [string, string];

/** Map from string labels or symbols to 64-bit offsets or indices. */
export type XaCompU64Map = ReadonlyMap<string, bigint>;

/** Generic association list mapping keys of type `k` to values of type `v`. */
export type XaCompAlist<K, V> = readonly [K, V][];

/** String-keyed association list alias for compiler-driver tables. */
export type XaCompStrAlist<V> = readonly [string, V][];

/** Fixnum-keyed association list alias for compiler-driver tables. */
export type XaCompFxAlist<V> = readonly [bigint, V][];

/** Checked unary predicate function type used by compiler-driver filters. */
export type XaCompPred<A> = ((a0: A) => boolean);

/** Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`). */
export function xaJsonEscStr(s: unknown): unknown {
  return xaStdJxLoop(s, 0n, al_len(s), null);
}

/** Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names. */
export function xaTraceFreshParams(params: unknown, idx: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaTraceFreshParams(tail(params), (idx + 1n), cons(stringToSymbol(("__xa_tr_p" + al_str(idx))), acc));
  }
}

/** Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body. */
export function xaTraceParamBnds(params: unknown, tparams: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaTraceParamBnds(tail(params), tail(tparams), cons([head(params), head(tparams)], acc));
  }
}

/**
 * Reuse AIR's return-arity analysis on the uninstrumented functions. A
 * dynamic tail call reserves all result slots so its caller can still bind
 * any of the values, including the nils supplied for unavailable slots.
 */
export function xaTraceRetcntDefs(names: unknown, funs: unknown, declarations: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const fn = xaSbGetVal(name, funs);
    const body = nth(3n, fn);
    const externP = al_bool((body === null));
    const params = xaParamNamesList(nth(2n, fn), null);
    const scalarP = al_equal(xaSbGetVal(name, declarations), 1n);
    const arity = ((al_truthy(externP) && (!al_truthy(scalarP))) ? -1n : 1n);
    const item = [name, null, arity, 0n, body, null, null, null, (al_truthy(externP) ? externP : scalarP), params];
    return xaTraceRetcntDefs(tail(names), funs, declarations, cons(item, acc));
  }
}

/** Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns. */
export function xaTraceRetcounts(mod: unknown): unknown {
  const funs = xaCmodXcmfuns(mod);
  const declarations = xaNthSafe(5n, xaCmodCflags(mod));
  const defs = xaTraceRetcntDefs(((funs === null) ? null : mapKeys(funs)), funs, declarations, null);
  const seed = xaAirLFnsigsToRetmapDefs(defs, new Map());
  return xaAirLRetcntFpLoop(defs, seed, al_wrap((xaListLen(defs) + 2n)));
}

/** Test whether a compiler runtime flag consumes the following argv element as its value. */
export function xaCliValFlagP(a: unknown): unknown {
  return xaStrIn(
    a,
    "--call",
    "--args",
    "--arg",
    "--int-arg",
    "--file-arg",
    "--file-arg2",
    "--aln-file-arg",
    "--aln-manifest",
    "--out",
    "--out-elf",
    "--out-elf-hex",
    "--out-elf-raw",
    "--jit-aln",
    "--gc-size",
    "--gc-thresh",
    "-s",
    "--bench",
    "--repl-init",
    "--repl-step",
    "--repl-reply",
    "--turn-sep",
    "--script-file"
  );
}

/** Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags. */
export function xaCliNoTypecheckLoop(argv: unknown): unknown {
  if ((pairp(argv) === null)) {
    return null;
  } else {
    const a = head(argv);
    if (al_equal(a, "--")) {
      return null;
    } else if (al_equal(a, "--no-typecheck")) {
      return true;
    } else if (al_truthy(xaCliValFlagP(a))) {
      const rest = tail(argv);
      if (pairp(rest)) {
        return xaCliNoTypecheckLoop(tail(rest));
      } else {
        return null;
      }
    } else {
      return xaCliNoTypecheckLoop(tail(argv));
    }
  }
}

/** Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1). */
/** @caps !io */
export function xaCliNoTypecheckDirectP(): unknown {
  const av = sysArgv();
  if (pairp(av)) {
    return xaCliNoTypecheckLoop(tail(av));
  } else {
    return null;
  }
}

/** Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent. */
/** @caps (!io !try) */
export function xaCliNoTypecheckP(): unknown {
  const r = xaTry(
    (() => {
      return sysArgv();
    })
  );
  if ((al_eq(al_vec_ref(r, 0n), sym("ok")) && pairp(al_vec_ref(r, 1n)))) {
    return xaCliNoTypecheckLoop(tail(al_vec_ref(r, 1n)));
  } else {
    return null;
  }
}

/** Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags. */
export function xaCliStrictTypesLoop(argv: unknown): unknown {
  if ((pairp(argv) === null)) {
    return null;
  } else {
    const a = head(argv);
    if (al_equal(a, "--")) {
      return null;
    } else if (al_equal(a, "--strict-types")) {
      return true;
    } else if (al_truthy(xaCliValFlagP(a))) {
      const rest = tail(argv);
      if (pairp(rest)) {
        return xaCliStrictTypesLoop(tail(rest));
      } else {
        return null;
      }
    } else {
      return xaCliStrictTypesLoop(tail(argv));
    }
  }
}

/** Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1). */
/** @caps !io */
export function xaCliStrictTypesDirectP(): unknown {
  const av = sysArgv();
  if (pairp(av)) {
    return xaCliStrictTypesLoop(tail(av));
  } else {
    return null;
  }
}

/** Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent. */
/** @caps (!io !try) */
export function xaCliStrictTypesP(): unknown {
  const r = xaTry(
    (() => {
      return sysArgv();
    })
  );
  if ((al_eq(al_vec_ref(r, 0n), sym("ok")) && pairp(al_vec_ref(r, 1n)))) {
    return xaCliStrictTypesLoop(tail(al_vec_ref(r, 1n)));
  } else {
    return null;
  }
}

/** Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), slot 9 (`mt-opts`), slot 10 (`acr-preempt`), and slot 11. */
export function xaCflagsWithTc(cflags: unknown, noTc: unknown, strictTc: unknown): unknown {
  const pend = xaNthSafe(7n, cflags);
  const mt = xaNthSafe(9n, cflags);
  const acr = xaNthSafe(10n, cflags);
  if (((noTc === null) && (strictTc === null))) {
    return cflags;
  } else {
    return xaCflagsKeep11(xaCflagsTcCore(cflags, noTc, strictTc, pend, mt, acr), cflags);
  }
}

/** Slots 0..10 of `cflags` with `no-tc`/`strict-tc` applied (xa-cflags-with-tc re-attaches slot 11 afterwards). */
export function xaCflagsTcCore(cflags: unknown, noTc: unknown, strictTc: unknown, pend: unknown, mt: unknown, acr: unknown): unknown {
  if ((!(acr === null))) {
    return [
      xaNthSafe(0n, cflags),
      xaNthSafe(1n, cflags),
      xaNthSafe(2n, cflags),
      xaNthSafe(3n, cflags),
      xaNthSafe(4n, cflags),
      xaNthSafe(5n, cflags),
      al_bool((!(noTc === null))),
      pend,
      al_bool((!(strictTc === null))),
      mt,
      acr
    ];
  } else if ((!(mt === null))) {
    return [
      xaNthSafe(0n, cflags),
      xaNthSafe(1n, cflags),
      xaNthSafe(2n, cflags),
      xaNthSafe(3n, cflags),
      xaNthSafe(4n, cflags),
      xaNthSafe(5n, cflags),
      al_bool((!(noTc === null))),
      pend,
      al_bool((!(strictTc === null))),
      mt
    ];
  } else if ((strictTc === null)) {
    if ((pend === null)) {
      return [
        xaNthSafe(0n, cflags),
        xaNthSafe(1n, cflags),
        xaNthSafe(2n, cflags),
        xaNthSafe(3n, cflags),
        xaNthSafe(4n, cflags),
        xaNthSafe(5n, cflags),
        true
      ];
    } else {
      return [
        xaNthSafe(0n, cflags),
        xaNthSafe(1n, cflags),
        xaNthSafe(2n, cflags),
        xaNthSafe(3n, cflags),
        xaNthSafe(4n, cflags),
        xaNthSafe(5n, cflags),
        true,
        pend
      ];
    }
  } else {
    return [
      xaNthSafe(0n, cflags),
      xaNthSafe(1n, cflags),
      xaNthSafe(2n, cflags),
      xaNthSafe(3n, cflags),
      xaNthSafe(4n, cflags),
      xaNthSafe(5n, cflags),
      al_bool((!(noTc === null))),
      pend,
      true
    ];
  }
}

/**
 * `ncf` with slot 11 (the `fp-contract=fast` key) of the original `cf` re-attached, padding with nil; `ncf` itself when
 * `cf` has no slot 11, so every rebuilder keeps the default flag list (and every object) byte-identical.
 */
export function xaCflagsKeep11(ncf: unknown, cf: unknown): unknown {
  const k = xaNthSafe(11n, cf);
  if ((k === null)) {
    return ncf;
  } else {
    return xaXaoCflagsPut11(ncf, 0n, k, null);
  }
}

/** Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`). */
export function xaCmodNoTypecheckP(mod: unknown): unknown {
  return al_bool((!(xaNthSafe(6n, xaCmodCflags(mod)) === null)));
}

/** Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set). */
export function xaCmodStrictTypesP(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  return (al_bool((xaNthSafe(6n, cf) === null)) && al_bool((!(xaNthSafe(8n, cf) === null))));
}

/** Construct a frozen multi-target/object-mode options record stored in `cflags` slot 9. */
export function xaMtOptsMk(tgtDesc: unknown, outObjP: unknown, libModeP: unknown, libPrefix: unknown, minos: unknown, sdkVer: unknown): unknown {
  return [tgtDesc, outObjP, libModeP, libPrefix, minos, sdkVer];
}

/** Return the optional multi-target options record from `mod` (`cflags` slot 9), or nil for stock static ELF64. */
export function xaCmodMtOpts(mod: unknown): unknown {
  return xaNthSafe(9n, xaCmodCflags(mod));
}

/** Return the active target descriptor for `mod` (defaulting to x86-64-linux when unset). */
export function xaCmodTargetDesc(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  if ((pairp(mo) && (!(nth(0n, mo) === null)))) {
    return nth(0n, mo);
  } else {
    return xaTgtLookup("x86-64-linux");
  }
}

/** Return non-nil when `mod` is compiling to a relocatable object file (--out-obj). */
export function xaCmodOutObjP(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  return (pairp(mo) && al_bool((!(nth(1n, mo) === null))));
}

/** Return non-nil when `mod` is compiling in C-callable library mode (--lib). */
export function xaCmodLibModeP(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  return (pairp(mo) && al_bool((!(nth(2n, mo) === null))));
}

/** Return the --lib-prefix identifier string for `mod` (default ""). */
export function xaCmodLibPrefix(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  if ((pairp(mo) && stringp(nth(3n, mo)))) {
    return nth(3n, mo);
  } else {
    return "";
  }
}

/** Return the packed Apple LC_BUILD_VERSION minos value for `mod` (0 if unset). */
export function xaCmodMinos(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  if ((pairp(mo) && numberp(nth(4n, mo)))) {
    return nth(4n, mo);
  } else {
    return 0n;
  }
}

/** Return the packed Apple LC_BUILD_VERSION sdk value for `mod` (0 = n/a if unset). */
export function xaCmodSdkVer(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  if ((pairp(mo) && numberp(nth(5n, mo)))) {
    return nth(5n, mo);
  } else {
    return 0n;
  }
}

/** Return `mt-opts` with slot 7 (`strict-c-abi`) set when `strict-p` is non-nil, preserving slots 0..6; else `mo` unchanged. */
export function xaMtOptsWithStrictCAbi(mo: unknown, strictP: unknown): unknown {
  if ((strictP === null)) {
    return mo;
  } else {
    return [
      (pairp(mo) ? xaNthSafe(0n, mo) : null),
      (pairp(mo) ? xaNthSafe(1n, mo) : null),
      (pairp(mo) ? xaNthSafe(2n, mo) : null),
      (pairp(mo) ? xaNthSafe(3n, mo) : ""),
      (pairp(mo) ? xaNthSafe(4n, mo) : 0n),
      (pairp(mo) ? xaNthSafe(5n, mo) : 0n),
      (pairp(mo) ? xaNthSafe(6n, mo) : null),
      true
    ];
  }
}

/** Construct `mt-opts` with optional AArch64 LSE/dotprod overrides and CLI `--strict-c-abi` flag attached. */
/** @caps (!io !try) */
export function xaMtOptsMkCli(tgtDesc: unknown, outObjP: unknown, libModeP: unknown, libPrefix: unknown, minos: unknown, sdkVer: unknown, lseMode: unknown): unknown {
  return xaBeA64MtOptsWithDotprod(
    xaMtOptsWithStrictCAbi(xaBeA64MtOptsWithLse(xaMtOptsMk(tgtDesc, outObjP, libModeP, libPrefix, minos, sdkVer), lseMode), xaFfiCliStrictCAbiP()),
    xaBeA64CliDotprodP()
  );
}

/** Return non-nil when `--strict-c-abi` is active on `mod` (`mt-opts` slot 7). */
export function xaCmodStrictCAbiP(mod: unknown): unknown {
  const mo = xaCmodMtOpts(mod);
  return (pairp(mo) && al_bool((!(xaNthSafe(7n, mo) === null))));
}

/** Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8, slot 10 (`acr-preempt`) and slot 11. */
export function xaCflagsWithMt(cflags: unknown, mtOpts: unknown): unknown {
  if ((mtOpts === null)) {
    return cflags;
  } else {
    const acr = xaNthSafe(10n, cflags);
    return xaCflagsKeep11((
      (!(acr === null))
        ? [
          xaNthSafe(0n, cflags),
          xaNthSafe(1n, cflags),
          xaNthSafe(2n, cflags),
          xaNthSafe(3n, cflags),
          xaNthSafe(4n, cflags),
          xaNthSafe(5n, cflags),
          xaNthSafe(6n, cflags),
          xaNthSafe(7n, cflags),
          xaNthSafe(8n, cflags),
          mtOpts,
          acr
        ]
        : [
          xaNthSafe(0n, cflags),
          xaNthSafe(1n, cflags),
          xaNthSafe(2n, cflags),
          xaNthSafe(3n, cflags),
          xaNthSafe(4n, cflags),
          xaNthSafe(5n, cflags),
          xaNthSafe(6n, cflags),
          xaNthSafe(7n, cflags),
          xaNthSafe(8n, cflags),
          mtOpts
        ]
    ), cflags);
  }
}

/** Report whether ACR preemption is active on `mod` (`cflags` slot 10). */
export function xaCmodAcrPreemptP(mod: unknown): unknown {
  return al_bool((!(xaNthSafe(10n, xaCmodCflags(mod)) === null)));
}

/** Return `mod` with `cflags` slot 10 (`acr-preempt`) set while preserving slots 0..9 and slot 11. */
export function xaCmodWithAcrPreempt(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  return xaCmodSetCflags(
    mod,
    xaCflagsKeep11([
      xaNthSafe(0n, cf),
      xaNthSafe(1n, cf),
      xaNthSafe(2n, cf),
      xaNthSafe(3n, cf),
      xaNthSafe(4n, cf),
      xaNthSafe(5n, cf),
      xaNthSafe(6n, cf),
      xaNthSafe(7n, cf),
      xaNthSafe(8n, cf),
      xaNthSafe(9n, cf),
      true
    ], cf)
  );
}

/** Compute and cache per-function return-value counts in `cflags` once when `--trace` is active. */
export function xaTraceCacheRetcounts(mod: unknown): unknown {
  if ((xaCmodTraceFn(mod) === null)) {
    return mod;
  } else {
    const cf = xaCmodCflags(mod);
    return xaCmodSetCflags(
      mod,
      xaCflagsKeep11(xaCflagsWithTc([
        nth(0n, cf),
        nth(1n, cf),
        nth(2n, cf),
        nth(3n, cf),
        xaTraceRetcounts(mod),
        xaNthSafe(5n, cf),
        null,
        xaNthSafe(7n, cf)
      ], xaNthSafe(6n, cf), xaNthSafe(8n, cf)), cf)
    );
  }
}

/** Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity). */
export function xaTraceRetcnt(name: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  if (al_equal(xaCmodDeclaredRetcnt(name, mod), 1n)) {
    return 1n;
  } else {
    const cached = xaNthSafe(4n, xaCmodCflags(mod));
    const counts = ((cached === null) ? xaTraceRetcounts(mod) : cached);
    return xaAirLRetcntCapacity(xaAirLInferFnRetcnt(body, xaParamNamesList(params, null), counts));
  }
}

/** Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function. */
export function xaTraceResultNames(n: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    return xaTraceResultNames(n, al_wrap((idx + 1n)), cons(stringToSymbol(("__xa_tr_r" + al_str(idx))), acc));
  }
}

/** Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns. */
export function xaWrapTraceBody(fname: unknown, params: unknown, tparams: unknown, body: unknown, retcnt: unknown): unknown {
  const pbnds = xaTraceParamBnds(params, tparams, null);
  const bodyExpr = ((pbnds === null) ? ((body === null) ? null : ((tail(body) === null) ? head(body) : cons(sym("let"), cons(null, body)))) : ((body === null) ? [sym("let"), pbnds, null] : cons(sym("let"), cons(pbnds, body))));
  const efn = xaJsonEscStr(fname);
  const results = xaTraceResultNames(retcnt, 0n, null);
  const primary = head(results);
  const emit = [
    sym("print-err"),
    [
      sym("cat"),
      ("TRACE {\"fn\":\"" + (efn + "\",\"args\":")),
      [
        sym("cat"),
        sym("__xa_tr_args"),
        [
          sym("cat"),
          ",\"ret\":",
          [
            sym("cat"),
            [sym("xa-std-json-str"), [sym("format-sexp"), primary]],
            [
              sym("cat"),
              ",\"ns\":",
              [sym("cat"), [sym("str"), [sym("-"), [sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
            ]
          ]
        ]
      ]
    ]
  ];
  const resultExpr = (
    (retcnt === 1n)
      ? [sym("let"), [[primary, bodyExpr]], emit, primary]
      : [sym("mv-let"), results, bodyExpr, emit, cons(sym("values"), results)]
  );
  return [
    [
      sym("let"),
      [[sym("__xa_tr_args"), [sym("xa-std-json-str"), [sym("format-sexp"), cons(sym("list"), tparams)]]]],
      [sym("let"), [[sym("__xa_tr_t0"), [sym("sys-time-ns")]]], resultExpr]
    ]
  ];
}

/** Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter. */
export function xaMaybeTraceFn(fname: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  if (al_truthy(xaTraceMatchesP(xaCmodTraceFn(mod), fname))) {
    const tparams = xaTraceFreshParams(params, 0n, null);
    const retcnt = xaTraceRetcnt(fname, params, body, mod);
    return cons(tparams, xaWrapTraceBody(fname, params, tparams, body, retcnt));
  } else {
    return cons(params, body);
  }
}

/** Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes. */
export function xaObjSym(pfx: unknown, id: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return (pfx + al_str(id));
  } else {
    return xaCat3(op, pfx, al_str(id));
  }
}

/** Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit. */
export function xaIsLocalFnP(fname: unknown, mod: unknown): unknown {
  const hit = xaSbGet(fname, xaCmodXcmlocals(mod));
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/** Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode. */
export function xaFnLblOf(fid: unknown, fname: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return ("xfn_" + al_str(fid));
  } else if (al_truthy(xaIsLocalFnP(fname, mod))) {
    return xaCat3(op, "xfn:", fname);
  } else {
    return ("xfn:" + fname);
  }
}

/** Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode. */
export function xaCloLblOf(fid: unknown, fname: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return ("xclo_" + al_str(fid));
  } else if (al_truthy(xaIsLocalFnP(fname, mod))) {
    return xaCat3(op, "xclo:", fname);
  } else {
    return ("xclo:" + fname);
  }
}

/** Reserve one stack spill slot in the function context and advance the high-water max-slot watermark. */
export function xaCtxAllocSlot(ctx: unknown): unknown {
  const s = xaFnctxXfcslot(ctx);
  const ns = (s + 1n);
  const mx = xaMax2(xaFnctxXfcmaxslot(ctx), ns);
  const nctx = xaFnctxUpd(ctx, _slot, ns, _maxslot, mx);
  return cons(s, nctx);
}

/** Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark. */
export function xaCtxAllocSlots(cnt: unknown, ctx: unknown): unknown {
  const s = xaFnctxXfcslot(ctx);
  const ns = (s + cnt);
  const mx = xaMax2(xaFnctxXfcmaxslot(ctx), ns);
  const nctx = xaFnctxUpd(ctx, _slot, ns, _maxslot, mx);
  return cons(s, nctx);
}

/** Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark. */
export function xaCtxRestoreSlot(saved: unknown, ctx: unknown): unknown {
  return xaFnctxUpd(ctx, _slot, saved);
}

/** Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load. */
export function xaCgIntInto(n: unknown, reg: unknown, mod: unknown): unknown {
  if (al_truthy(xaFixnumFits(n))) {
    return xaCgIntFixInto(n, reg, mod);
  } else {
    const pair = xaCmodInternBig(al_str(n), mod);
    const bid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xbig_", bid, mod2);
    return xaEmit(mod2, movRrip(reg, lbl));
  }
}

/** Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register. */
export function xaCgIntFixInto(n: unknown, reg: unknown, mod: unknown): unknown {
  const n8 = (n * 8n);
  return xaEmit(mod, movRi(reg, n8));
}

/** Materialize an integer literal into the primary result register rax. */
export function xaCgInt(n: unknown, mod: unknown): unknown {
  return xaCgIntInto(n, 0n, mod);
}

/** Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer. */
export function xaCgStrInto(s: unknown, reg: unknown, mod: unknown): unknown {
  if (al_equal(al_len(s), 0n)) {
    return xaEmit(mod, movRrip(reg, "rt_val_empty_str"));
  } else {
    const pair = xaCmodInternStr(s, mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xstr_", sid, mod2);
    const mod3 = xaEmit(mod2, leaRip(reg, lbl));
    return xaEmit(mod3, addRi(reg, 2n));
  }
}

/** Materialize a string literal into rax. */
export function xaCgStr(s: unknown, mod: unknown): unknown {
  return xaCgStrInto(s, 0n, mod);
}

/** Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t. */
export function xaCgSymLitInto(sname: unknown, reg: unknown, mod: unknown): unknown {
  const low = stringDowncase(sname);
  if (al_equal(low, "t")) {
    return xaEmit(mod, movRrip(reg, "rt_val_t"));
  } else {
    const pair = xaCmodInternSym(low, mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xsym_", sid, mod2);
    return xaEmit(mod2, movRrip(reg, lbl));
  }
}

/** Materialize a symbol literal into rax. */
export function xaCgSymLit(sname: unknown, mod: unknown): unknown {
  return xaCgSymLitInto(sname, 0n, mod);
}

/** Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`. */
export function xaInitSymsBuf(symord: unknown, objpfx: unknown, buf: unknown): unknown {
  if ((symord === null)) {
    return buf;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const idstr = al_str(sid);
    const slbl = ((al_len(objpfx) === 0n) ? ("xsym_" + idstr) : xaCat3(objpfx, "xsym_", idstr));
    const nlbl = ((al_len(objpfx) === 0n) ? ("xsymn_" + idstr) : xaCat3(objpfx, "xsymn_", idstr));
    const b1 = xaAsm(buf, leaRip(7n, nlbl), movRi(6n, al_len(nm)), call("rt_intern_buf"), movRipr(slbl, 0n));
    return xaInitSymsBuf(tail(symord), objpfx, b1);
  }
}

/** Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`. */
export function xaInitBigsBuf(bigord: unknown, objpfx: unknown, buf: unknown): unknown {
  if ((bigord === null)) {
    return buf;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const idstr = al_str(bid);
    const blbl = ((al_len(objpfx) === 0n) ? ("xbig_" + idstr) : xaCat3(objpfx, "xbig_", idstr));
    const nlbl = ((al_len(objpfx) === 0n) ? ("xbign_" + idstr) : xaCat3(objpfx, "xbign_", idstr));
    const b1 = xaAsm(buf, leaRip(7n, nlbl), movRi(6n, al_len(dec)), call("rt_cstr_to_num"), movRipr(blbl, 0n));
    return xaInitBigsBuf(tail(bigord), objpfx, b1);
  }
}

/** Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix. */
export function xaInitQenvLbl(pfx: unknown, id: unknown, objpfx: unknown): unknown {
  if ((al_len(objpfx) === 0n)) {
    return (pfx + al_str(id));
  } else {
    return xaCat3(objpfx, pfx, al_str(id));
  }
}

/** Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight. */
export function xaInitPreinternQelems(xs: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((xs === null)) {
    return [maxs, w, mod];
  } else {
    const r = xaInitPreinternQval(head(xs), slot, maxs, w, mod);
    return xaInitPreinternQelems(tail(xs), slot, nth(0n, r), nth(1n, r), nth(2n, r));
  }
}

/** Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order. */
export function xaInitPreinternQmap(pairs: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  return xaInitPreinternQval(pairs, slot, maxs, al_wrap((w + 2n)), mod);
}

/**
 * Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark: a staged literal
 * (`xa-init-qvec-staged-p`) holds its `n` elements in slots `slot..slot+n-1`, an in-place one only its heap vector in
 * `slot`, and its elements build above those slots.
 */
export function xaInitPreinternQvec(elems: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((xaChkPlen(elems, 0n) < 0n)) {
    throw new Error("Malformed vector literal: improper argument list");
  } else {
    const n = xaListLen(elems);
    if ((n === 0n)) {
      return [maxs, al_wrap((w + 3n)), mod];
    } else {
      const slot1 = (al_truthy(xaInitQvecStagedP(slot, n)) ? al_wrap((slot + n)) : al_wrap((slot + 1n)));
      const max1 = ((slot1 > maxs) ? slot1 : maxs);
      return xaInitPreinternQelems(elems, slot1, max1, al_wrap((w + 3n)), mod);
    }
  }
}

/** Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly. */
export function xaInitPreinternQlist(qv: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const slot1 = al_wrap((slot + 1n));
  const max1 = ((slot1 > maxs) ? slot1 : maxs);
  const rt = xaInitPreinternQval(tail_2, slot1, max1, al_wrap((w + 1n)), mod);
  return xaInitPreinternQelems(revs, slot1, nth(0n, rt), nth(1n, rt), nth(2n, rt));
}

/** Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR. */
export function xaInitPreinternQval(qv: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((qv === null)) {
    return [maxs, al_wrap((w + 1n)), mod];
  } else if (numberp(qv)) {
    return [
      maxs,
      al_wrap((w + 1n)),
      (al_truthy(xaFixnumFits(qv)) ? mod : tail(xaCmodInternBig(al_str(qv), mod)))
    ];
  } else if (stringp(qv)) {
    return [maxs, al_wrap((w + 1n)), ((al_len(qv) === 0n) ? mod : tail(xaCmodInternStr(qv, mod)))];
  } else if (symbolp(qv)) {
    const low = stringDowncase(al_str(qv));
    return [maxs, al_wrap((w + 1n)), (al_equal(low, "t") ? mod : tail(xaCmodInternSym(low, mod)))];
  } else if (f64p(qv)) {
    return [maxs, al_wrap((w + 2n)), mod];
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_vec_lit"))) {
    return xaInitPreinternQvec(tail(qv), slot, maxs, w, mod);
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_map_lit"))) {
    return xaInitPreinternQmap(tail(qv), slot, maxs, w, mod);
  } else {
    return xaInitPreinternQlist(qv, slot, maxs, w, mod);
  }
}

/** Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`. */
export function xaInitPreinternQuotes(quos: unknown, slot: unknown, maxs: unknown, totw: unknown, wacc: unknown, mod: unknown): unknown {
  if ((quos === null)) {
    return [maxs, totw, reverse(wacc), mod];
  } else {
    const ent = head(quos);
    const r = xaInitPreinternQval(tail(ent), slot, maxs, 0n, mod);
    const nmax = nth(0n, r);
    const qw = nth(1n, r);
    const nmod = nth(2n, r);
    return xaInitPreinternQuotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod);
  }
}

/** Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitStrBuf(s: unknown, reg: unknown, qenv: unknown, acc: unknown): unknown {
  if ((al_len(s) === 0n)) {
    return cons([16n, reg, "rt_val_empty_str"], acc);
  } else {
    const lbl = xaInitQenvLbl("xstr_", ((al_at(qenv, 1n)).get(s) ?? null), al_at(qenv, 3n));
    return cons([11n, reg, 2n], cons([15n, reg, lbl], acc));
  }
}

/** Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi. */
export function xaInitQvalAtomP(qv: unknown): unknown {
  return (
    al_bool((qv === null)) ||
    ((numberp(qv) && al_bool((!f64p(qv)))) || (stringp(qv) || symbolp(qv)))
  );
}

/** Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitQmapBuf(pairs: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const a1 = xaInitEmitQvalDst(pairs, 7n, slot, qenv, acc);
  return cons([9n, "rt_b_map_from_pairs"], a1);
}

/** Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitQvecLoopBuf(elems: unknown, sl: unknown, slot1: unknown, qenv: unknown, acc: unknown): unknown {
  if ((elems === null)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaInitEmitQvalDst(head(elems), 0n, slot1, qenv, __th_1);
    const __th_3 = cons([3n, 5n, xaSlotOff(sl), 0n], __th_2);
    return xaInitEmitQvecLoopBuf(tail(elems), al_wrap((sl - 1n)), slot1, qenv, __th_3);
  }
}

/**
 * Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. A literal too
 * wide for init-frame staging (`xa-init-qvec-staged-p`) is built in place by `xa-init-emit-qvec-heap-buf`.
 */
export function xaInitEmitQvecBuf(elems: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const n = xaListLen(elems);
  if ((n === 0n)) {
    return cons([9n, "rt_b_vec"], cons([4n, 6n, 0n], cons([4n, 7n, 0n], acc)));
  } else if (al_truthy(xaInitQvecStagedP(slot, n))) {
    const slot1 = al_wrap((slot + n));
    const topsl = al_wrap((slot1 - 1n));
    const a1 = xaInitEmitQvecLoopBuf(elems, topsl, slot1, qenv, acc);
    return cons([9n, "rt_b_vec"], cons([14n, 6n, 5n, xaSlotOff(topsl)], cons([4n, 7n, n], a1)));
  } else {
    return xaInitEmitQvecHeapBuf(elems, n, slot, qenv, acc);
  }
}

/**
 * Emit an in-place quoted vector build as pre-normalized numeric IR: `rt_w2p_alloc_vec_nil` allocates the nil-filled
 * `n`-element vector (from the old generation when it outgrows the nursery) into GC slot `slot`, then every element,
 * built above that slot, is stored through the `rt_rem_slot` write barrier at the vector's current address, reloaded
 * from the slot after each build since a collection may move it. Leaves the vector in rax.
 */
export function xaInitEmitQvecHeapBuf(elems: unknown, n: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const voff = xaSlotOff(slot);
  const __th_1 = acc;
  const __th_2 = cons([4n, 7n, n], __th_1);
  const __th_3 = cons([9n, "rt_w2p_alloc_vec_nil"], __th_2);
  const __th_4 = cons([3n, 5n, voff, 0n], __th_3);
  const __th_5 = xaInitEmitQvecHeapLoopBuf(elems, 0n, voff, al_wrap((slot + 1n)), qenv, __th_4);
  return cons([2n, 0n, 5n, voff], __th_5);
}

/**
 * Store quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the element into rsi (nested
 * data uses slots from `slot1`), load the vector, point rdi at its element `i` (tagged address + 16 - 5 + 8i) and
 * call `rt_rem_slot`, which stores and records the slot when an old-generation vector receives a nursery object.
 */
export function xaInitEmitQvecHeapLoopBuf(elems: unknown, i: unknown, voff: unknown, slot1: unknown, qenv: unknown, acc: unknown): unknown {
  if ((elems === null)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaInitEmitQvalDst(head(elems), 6n, slot1, qenv, __th_1);
    const __th_3 = cons([2n, 7n, 5n, voff], __th_2);
    const __th_4 = cons([11n, 7n, al_wrap((11n + al_wrap((8n * i))))], __th_3);
    const __th_5 = cons([9n, "rt_rem_slot"], __th_4);
    return xaInitEmitQvecHeapLoopBuf(tail(elems), al_wrap((i + 1n)), voff, slot1, qenv, __th_5);
  }
}

/**
 * Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
 * steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
 */
export function xaInitEmitQlistConsBuf(revs: unknown, toff: unknown, slot1: unknown, qenv: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return acc;
  } else {
    const el = head(revs);
    if (al_truthy(xaInitQvalAtomP(el))) {
      const __th_1 = acc;
      const __th_2 = cons([1n, 6n, 0n], __th_1);
      const __th_3 = xaInitEmitQvalDst(el, 7n, slot1, qenv, __th_2);
      const __th_4 = cons([9n, "rt_b_cons"], __th_3);
      return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, __th_4);
    } else {
      const a1 = cons([3n, 5n, toff, 0n], acc);
      const a2 = xaInitEmitQvalDst(el, 7n, slot1, qenv, a1);
      const a3 = cons([9n, "rt_b_cons"], cons([2n, 6n, 5n, toff], a2));
      return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, a3);
    }
  }
}

/** Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations. */
export function xaInitEmitQlistBuf(qv: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const toff = xaSlotOff(slot);
  const slot1 = al_wrap((slot + 1n));
  const el0 = head(revs);
  if (al_truthy(xaInitQvalAtomP(el0))) {
    const __th_1 = acc;
    const __th_2 = xaInitEmitQvalDst(tail_2, 6n, slot1, qenv, __th_1);
    const __th_3 = xaInitEmitQvalDst(el0, 7n, slot1, qenv, __th_2);
    const __th_4 = cons([9n, "rt_b_cons"], __th_3);
    return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, __th_4);
  } else {
    const a1 = xaInitEmitQvalDst(tail_2, 0n, slot1, qenv, acc);
    const a2 = cons([3n, 5n, toff, 0n], a1);
    const a3 = xaInitEmitQvalDst(el0, 7n, slot1, qenv, a2);
    const a4 = cons([9n, "rt_b_cons"], cons([2n, 6n, 5n, toff], a3));
    return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, a4);
  }
}

/** Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi). */
export function xaInitEmitQvalDst(qv: unknown, dst: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  if ((qv === null)) {
    return cons([4n, dst, 7n], acc);
  } else if ((numberp(qv) && (!f64p(qv)))) {
    if (al_truthy(xaFixnumFits(qv))) {
      return cons([4n, dst, (qv * 8n)], acc);
    } else {
      const lbl = xaInitQenvLbl("xbig_", ((al_at(qenv, 2n)).get(al_str(qv)) ?? null), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (stringp(qv)) {
    return xaInitEmitStrBuf(qv, dst, qenv, acc);
  } else if (symbolp(qv)) {
    const low = stringDowncase(al_str(qv));
    if (al_equal(low, "t")) {
      return cons([16n, dst, "rt_val_t"], acc);
    } else {
      const lbl = xaInitQenvLbl("xsym_", ((al_at(qenv, 0n)).get(low) ?? null), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (f64p(qv)) {
    const a1 = cons([9n, "rt_f64_box"], cons([79n, 0n, 0n], cons([4n, 0n, xaBeA64F64ToBits(qv)], acc)));
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_vec_lit"))) {
    const a1 = xaInitEmitQvecBuf(tail(qv), slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_map_lit"))) {
    const a1 = xaInitEmitQmapBuf(tail(qv), slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else {
    const a1 = xaInitEmitQlistBuf(qv, slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  }
}

/** Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator. */
export function xaInitEmitQvalBuf(qv: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  return xaInitEmitQvalDst(qv, 0n, slot, qenv, acc);
}

/** Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`. */
export function xaInitParQuotesLoop(quos: unknown, slot: unknown, o2p: unknown, qenv: unknown, csst: unknown): unknown {
  if ((quos === null)) {
    return csst;
  } else {
    const ent = head(quos);
    const qid = head(ent);
    const qv = tail(ent);
    const qlbl = xaInitQenvLbl("xq_", qid, al_at(qenv, 3n));
    const a1 = xaInitEmitQvalDst(qv, 0n, slot, qenv, null);
    const a2 = cons([17n, qlbl, 0n], a1);
    const ir = reverse(a2);
    const nsst = xaStreamAddFnIrNorm(ir, head(csst), 0n, nth(1n, csst), nth(2n, csst));
    return xaInitParQuotesLoop(tail(quos), slot, o2p, qenv, nsst);
  }
}

/** `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes. */
export function xaInitParQuoteChunk(task: unknown): unknown {
  const quos = nth(0n, task);
  const slot = nth(1n, task);
  const o2p = nth(2n, task);
  const qenv = nth(3n, task);
  const csst = xaInitParQuotesLoop(quos, slot, o2p, qenv, xaStreamNew(0n, null));
  const cpos = head(csst);
  const packed = xaParPackCacc(nth(2n, csst), 0n, null, null);
  return [cpos, nth(0n, packed), nth(1n, packed), nth(2n, packed)];
}

/** Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight. */
export function xaInitSplitWquos(wquos: unknown, remk: unknown, target: unknown, cur: unknown, curw: unknown, acc: unknown): unknown {
  if ((wquos === null)) {
    return reverse(((cur === null) ? acc : cons(reverse(cur), acc)));
  } else if ((remk <= 1n)) {
    return xaInitSplitWquos(tail(wquos), 1n, target, cons(tail(head(wquos)), cur), curw, acc);
  } else {
    const it = head(wquos);
    const w = head(it);
    const ent = tail(it);
    const nw = al_wrap((curw + w));
    if (((!(cur === null)) && (nw >= target))) {
      return xaInitSplitWquos(tail(wquos), al_wrap((remk - 1n)), target, [ent], w, cons(reverse(cur), acc));
    } else {
      return xaInitSplitWquos(tail(wquos), remk, target, cons(ent, cur), nw, acc);
    }
  }
}

/** Build a vector of parallel quote-worker tasks from partitioned quote chunks. */
export function xaInitMkQtasks(chunks: unknown, slot: unknown, o2p: unknown, qenv: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaInitMkQtasks(tail(chunks), slot, o2p, qenv, cons([head(chunks), slot, o2p, qenv], acc));
  }
}

/** Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells. */
export function xaInitMergeQchunks(resVec: unknown, idx: unknown, n: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return [pos, gtbl, acc];
  } else {
    const ch = al_at(resVec, idx);
    const cpos = nth(0n, ch);
    const plen = nth(1n, ch);
    const pvec = nth(2n, ch);
    const rels = nth(3n, ch);
    const cvbase = al_wrap((vbase + pos));
    const nacc = ((plen === 0n) ? acc : cons([pvec, plen, rels, cvbase], acc));
    return xaInitMergeQchunks(resVec, al_wrap((idx + 1n)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc);
  }
}

/** Stream pre-interned quotes sequentially on the main thread when total quote weight is small (avoids a pmap-vec barrier). */
export function xaInitStreamSeqQuotes(quos: unknown, slot: unknown, qenv: unknown, vbase: unknown, sst: unknown): unknown {
  if ((quos === null)) {
    return sst;
  } else {
    const ent = head(quos);
    const qlbl = xaInitQenvLbl("xq_", head(ent), al_at(qenv, 3n));
    const a1 = xaInitEmitQvalDst(tail(ent), 0n, slot, qenv, null);
    const ir = reverse(cons([17n, qlbl, 0n], a1));
    const nsst = xaStreamAddFnIrNorm(ir, head(sst), vbase, nth(1n, sst), nth(2n, sst));
    return xaInitStreamSeqQuotes(tail(quos), slot, qenv, vbase, nsst);
  }
}

/** Compile pre-interned weighted quotes in parallel chunks when total weight justifies thread-pool dispatch, else sequentially. */
export function xaInitStreamParQuotes(wquos: unknown, rquos: unknown, totw: unknown, slot: unknown, o2p: unknown, mod: unknown, vbase: unknown, sst: unknown): unknown {
  const qenv = [xaCmodXcmsyms(mod), xaCmodXcmstrs(mod), xaCmodXcmbigs(mod), xaCmodXcmobjpfx(mod)];
  if ((totw < 800n)) {
    return xaInitStreamSeqQuotes(rquos, slot, qenv, vbase, sst);
  } else {
    const nw = ((totw >= 4000n) ? 8n : 4n);
    const target = (() => {
      const t0 = al_wrap(al_div(al_wrap((totw + al_wrap((nw - 1n)))), nw));
      if ((t0 < 1n)) {
        return 1n;
      } else {
        return t0;
      }
    })();
    const chunks = xaInitSplitWquos(wquos, nw, target, null, 0n, null);
    const tasks = xaInitMkQtasks(chunks, slot, o2p, qenv, null);
    const resVec = pmapVec(xaInitParQuoteChunk, tasks);
    return xaInitMergeQchunks(resVec, 0n, al_len(resVec), vbase, head(sst), nth(1n, sst), nth(2n, sst));
  }
}

/**
 * Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
 * An f64 is boxed directly from its exact IEEE-754 bits via `rt_f64_box` (avoids pulling the decimal parser/BigInt stack).
 */
export function xaInitBuildQval(qv: unknown, ctx: unknown, mod: unknown): unknown {
  if ((qv === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else if (numberp(qv)) {
    return cons(ctx, xaCgInt(qv, mod));
  } else if (stringp(qv)) {
    return cons(ctx, xaCgStr(qv, mod));
  } else if (symbolp(qv)) {
    return cons(ctx, xaCgSymLit(al_str(qv), mod));
  } else if (f64p(qv)) {
    return cons(ctx, xaEmit(mod, movRi(0n, xaBeA64F64ToBits(qv)), movqXr(0n, 0n), call("rt_f64_box")));
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_vec_lit"))) {
    return xaInitBuildQvec(tail(qv), ctx, mod);
  } else if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_map_lit"))) {
    return xaInitBuildQmap(tail(qv), ctx, mod);
  } else {
    return xaInitBuildQlistSpine(qv, ctx, mod);
  }
}

/** Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`. */
export function xaInitBuildQmap(pairs: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaInitBuildQval(pairs, ctx, mod);
  const ctx1 = xaCtxRestoreSlot(saved, head(rr));
  const m1 = xaEmit(tail(rr), movRr(7n, 0n), call("rt_b_map_from_pairs"));
  return cons(ctx1, m1);
}

/** Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`. */
export function xaInitBuildQvecLoop(elems: unknown, sl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((elems === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaInitBuildQval(head(elems), ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff(sl), 0n));
    return xaInitBuildQvecLoop(tail(elems), (sl - 1n), ctx1, m1);
  }
}

/**
 * Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`, or in place
 * (`xa-init-build-qvec-heap`) when its elements would overrun the init-frame staging budget.
 */
export function xaInitBuildQvec(elems: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaChkPlen(elems, 0n) < 0n)) {
    throw new Error("Malformed vector literal: improper argument list");
  } else {
    const n = xaListLen(elems);
    if (al_equal(n, 0n)) {
      return xaInitBuildQvec0In(ctx, mod);
    } else if ((!(al_truthy(xaInitQvecStagedP(xaFnctxXfcslot(ctx), n))))) {
      return xaInitBuildQvecHeap(elems, n, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const sp = xaCtxAllocSlots(n, ctx);
      const base = head(sp);
      const ctx1 = tail(sp);
      const topsl = ((base + n) - 1n);
      const ev = xaInitBuildQvecLoop(elems, topsl, ctx1, mod);
      const ctx2 = xaCtxRestoreSlot(saved, head(ev));
      return cons(
        ctx2,
        xaEmit(xaEmit(tail(ev), movRi(7n, n)), leaRm(6n, 5n, xaSlotOff(topsl)), call("rt_b_vec"))
      );
    }
  }
}

/**
 * Emit startup code building a quoted vector literal too wide for init-frame staging (`xa-init-qvec-staged-p`) in
 * place: `rt_w2p_alloc_vec_nil` allocates it nil-filled into one reserved GC slot, then each element, built above that
 * slot, is stored through the `rt_rem_slot` barrier at the vector's current (reloaded) address. Leaves it in rax.
 */
export function xaInitBuildQvecHeap(elems: unknown, n: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const sp = xaCtxAllocSlot(ctx);
  const voff = xaSlotOff(head(sp));
  const m1 = xaEmit(mod, movRi(7n, n), call("rt_w2p_alloc_vec_nil"), movMr(5n, voff, 0n));
  const ev = xaInitBuildQvecHeapLoop(elems, 0n, voff, tail(sp), m1);
  const ctx2 = xaCtxRestoreSlot(saved, head(ev));
  return cons(ctx2, xaEmit(tail(ev), movRm(0n, 5n, voff)));
}

/**
 * Emit startup code storing quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the
 * element into rax, move it to rsi, point rdi at element `i` of the reloaded vector (tagged address + 16 - 5 + 8i)
 * and call `rt_rem_slot`, which stores it and records the slot when an old-generation vector gets a nursery object.
 */
export function xaInitBuildQvecHeapLoop(elems: unknown, i: unknown, voff: unknown, ctx: unknown, mod: unknown): unknown {
  if ((elems === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaInitBuildQval(head(elems), ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    const m1 = xaEmit(
      tail(rr),
      movRr(6n, 0n),
      movRm(7n, 5n, voff),
      addRi(7n, al_wrap((11n + al_wrap((8n * i))))),
      call("rt_rem_slot")
    );
    return xaInitBuildQvecHeapLoop(tail(elems), al_wrap((i + 1n)), voff, ctx1, m1);
  }
}

/** Fast path emitting startup construction of an empty quoted vector `#()`. */
export function xaInitBuildQvec0In(ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, movRi(7n, 0n), movRi(6n, 0n), call("rt_b_vec")));
}

/** Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`. */
export function xaQpairSplit(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return cons(acc, xs);
  } else if ((symbolp(head(xs)) &&
    (al_equal(al_str(head(xs)), "__xa_vec_lit") || al_equal(al_str(head(xs)), "__xa_map_lit")))) {
    return cons(acc, xs);
  } else {
    return xaQpairSplit(tail(xs), cons(head(xs), acc));
  }
}

/** Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot. */
export function xaInitQlistConsLoop(revs: unknown, stail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((revs === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaInitBuildQval(head(revs), ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(r1));
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    const m2 = xaEmit(m1, movRm(6n, 5n, xaSlotOff(stail)));
    const m3 = xaEmit(m2, call("rt_b_cons"));
    if ((tail(revs) === null)) {
      return cons(ctx1, m3);
    } else {
      const m4 = xaEmit(m3, movMr(5n, xaSlotOff(stail), 0n));
      return xaInitQlistConsLoop(tail(revs), stail, ctx1, m4);
    }
  }
}

/** Emit iterative startup code constructing a quoted proper or dotted list without deep recursion. */
export function xaInitBuildQlistSpine(qv: unknown, ctx: unknown, mod: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const saved = xaFnctxXfcslot(ctx);
  const slp = xaCtxAllocSlot(ctx);
  const stail = head(slp);
  const ctx1 = tail(slp);
  const rt = xaInitBuildQval(tail_2, ctx1, mod);
  const ctx2 = xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), head(rt));
  const m1 = xaEmit(tail(rt), movMr(5n, xaSlotOff(stail), 0n));
  const rl = xaInitQlistConsLoop(revs, stail, ctx2, m1);
  return cons(xaCtxRestoreSlot(saved, head(rl)), tail(rl));
}

/** Emit startup code populating every `xq_*` quoted-aggregate global slot in the module. */
export function xaInitQuotesLoop(quos: unknown, ctx: unknown, mod: unknown): unknown {
  if ((quos === null)) {
    return cons(ctx, mod);
  } else {
    const ent = head(quos);
    const qid = head(ent);
    const qv = tail(ent);
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaInitBuildQval(qv, ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    const qlbl = xaObjSym("xq_", qid, tail(rr));
    const m1 = xaEmit(tail(rr), movRipr(qlbl, 0n));
    return xaInitQuotesLoop(tail(quos), ctx1, m1);
  }
}

/** Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`. */
export function xaEmitInitTopcode(topcode: unknown, allowskip: unknown, mod: unknown, buf: unknown): unknown {
  if ((topcode === null)) {
    return cons(buf, mod);
  } else if ((allowskip === null)) {
    return cons(xaRevPrepend(topcode, buf), mod);
  } else {
    const lp = xaCmodLabel(".Lst", mod);
    const skiplbl = head(lp);
    const mod2 = tail(lp);
    const b1 = cons([16n, 0n, "rt_opt_sbworker"], buf);
    const b2 = cons([10n, 0n, 0n], b1);
    const b3 = cons([5n, "ne", skiplbl], b2);
    const b4 = xaRevPrepend(topcode, b3);
    return cons(cons([0n, skiplbl], b4), mod2);
  }
}

/** Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee. */
export function xaEmitDataGlobs(globord: unknown, mod: unknown, acc: unknown): unknown {
  if ((globord === null)) {
    return acc;
  } else {
    throw new Error(("Pure error: mutable globals are not supported: " + tail(head(globord))));
  }
}

/** Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals. */
export function xaEmitDataBigslots(bigord: unknown, mod: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const bid = head(head(bigord));
    const lbl = xaObjSym("xbig_", bid, mod);
    return xaAsm(acc, label(lbl), quadData(0n), xaEmitDataBigslots(tail(bigord), mod));
  }
}

/** Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates. */
export function xaEmitDataQuoslots(quos: unknown, mod: unknown, acc: unknown): unknown {
  if ((quos === null)) {
    return acc;
  } else {
    const qid = head(head(quos));
    const lbl = xaObjSym("xq_", qid, mod);
    return xaAsm(acc, label(lbl), quadData(7n), xaEmitDataQuoslots(tail(quos), mod));
  }
}

/** Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols. */
export function xaEmitDataSymslots(symord: unknown, mod: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const slbl = xaObjSym("xsym_", sid, mod);
    return xaAsm(acc, label(slbl), quadData(7n), xaEmitDataSymslots(tail(symord), mod));
  }
}

/** Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup. */
export function xaEmitDataSymstrs(symord: unknown, mod: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const nlbl = xaObjSym("xsymn_", sid, mod);
    const buf = xaRtDataCstr(nlbl, nm, acc);
    return xaEmitDataSymstrs(tail(symord), mod, buf);
  }
}

/** Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup. */
export function xaEmitDataBigstrs(bigord: unknown, mod: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const nlbl = xaObjSym("xbign_", bid, mod);
    const buf = xaRtDataCstr(nlbl, dec, acc);
    return xaEmitDataBigstrs(tail(bigord), mod, buf);
  }
}

/** Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`. */
export function xaEmitDataStrs(strord: unknown, mod: unknown, acc: unknown): unknown {
  if ((strord === null)) {
    return acc;
  } else {
    const ent = head(strord);
    const sid = head(ent);
    const sval = tail(ent);
    const slen = al_len(sval);
    const rawlen = (17n + slen);
    const pad8 = xaAlign8Pad(rawlen);
    const aligned = (rawlen + pad8);
    const hshift = (aligned * 256n);
    const hdr = (hshift + 16n);
    const zpad = (1n + pad8);
    const lbl = xaObjSym("xstr_", sid, mod);
    return xaAsm(
      acc,
      label(lbl),
      quadData(hdr),
      quadData(slen),
      ascii(sval),
      zeroBytes(zpad),
      xaEmitDataStrs(tail(strord), mod)
    );
  }
}

/** Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions. */
export function xaEmitDataFnclos(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const __th_1 = acc;
    const __th_2 = xaRtDataCstr(elbl, fname, __th_1);
    const __th_3 = xaRtDataBclo(clbl, flbl, arity, __th_2);
    return xaEmitDataFnclos(tail(names), mod, __th_3);
  }
}

/** Convert a list of exported function names into an AVL string set for O(log n) filtering. */
export function xaBuildNameSet(names: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else {
    return xaBuildNameSet(tail(names), xaSbPut(head(names), true, tbl));
  }
}

/** Filter the module's function order down to names present in the explicit `(export ...)` set. */
export function xaFilterExportNames(names: unknown, eset: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if ((al_bool((xaSbGet(nm, eset) === null)) === null)) {
      return xaFilterExportNames(tail(names), eset, cons(nm, acc));
    } else {
      return xaFilterExportNames(tail(names), eset, acc);
    }
  }
}

/**
 * Determine the list of externally visible exported function names (explicit exports, or all non-private functions),
 * leaving out the Wave-T14 linked private functions (`xa-tgx-marked`): they are linkable symbols for a sibling's
 * template instances, never names a host or sandbox may resolve.
 */
export function xaExportNamesFor(mod: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  const names = (
    (al_bool((exps === null)) === null)
      ? xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, null), null)
      : xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null)
  );
  const tgx = xaTgxMarked(mod);
  if ((tgx === null)) {
    return names;
  } else {
    return xaTgxDropNames(names, xaTgxUnion(tgx, null), null);
  }
}

/** True when exported function `nm` declares a unique (`!`) parameter in the module's uniqueness table `utbl`. */
export function xaExportUniqP(nm: unknown, utbl: unknown): unknown {
  const uhit = xaUqUtblGet(nm, utbl);
  return (
    (!(uhit === null))
      ? ((!(tail(uhit) === null)) ? xaUqAnyNonnullP(head(tail(uhit))) : null)
      : null
  );
}

/**
 * Drop imported-module functions (qualified `mod/name`) that take unique parameters: they are library kit
 * internals (for example `crypto_mlkem_ntt/ntt-at`) that other modules call, never host entry points, so the
 * host-resolvable export table leaves them out instead of rejecting the whole program.
 */
export function xaHostExportFilter(names: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if (((xaModLastSlash(nm, 0n, -1n) >= 0n) && al_truthy(xaExportUniqP(nm, utbl)))) {
      return xaHostExportFilter(tail(names), utbl, acc);
    } else {
      return xaHostExportFilter(tail(names), utbl, cons(nm, acc));
    }
  }
}

/**
 * Names a host (`xa_exports_table`, JIT and sandbox calls by name) may resolve: xa-export-names-for without the
 * unique-parameter functions of imported modules.
 */
export function xaHostExportNamesFor(mod: unknown): unknown {
  return xaHostExportFilter(xaExportNamesFor(mod), xaCmodUtbl(mod), null);
}

/** Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter. */
export function xaJitExportUniqLoop(names: unknown, utbl: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const uhit = xaUqUtblGet(head(names), utbl);
    if (((!(uhit === null)) && (!(tail(uhit) === null)) && al_truthy(xaUqAnyNonnullP(head(tail(uhit)))))) {
      throw new Error(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " + (head(names) + " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
    } else {
      return xaJitExportUniqLoop(tail(names), utbl);
    }
  }
}

/**
 * JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
 * check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
 * updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
 * xa-host-export-names-for (the (export ...) set, else every non-def- function, minus imported-module functions with
 * unique params, which the host cannot resolve), so reject unique params on the remaining names.
 */
export function xaCheckJitExportUniq(mod: unknown): unknown {
  const _ok = xaJitExportUniqLoop(xaHostExportNamesFor(mod), xaCmodUtbl(mod));
  return mod;
}

/** Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator. */
export function xaEmitDataExportsBody(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    return xaAsm(
      acc,
      quadLabel(elbl),
      quadLabel(clbl),
      quadData(arity),
      xaEmitDataExportsBody(tail(names), mod)
    );
  }
}

/** Emit the three-qword zero terminator closing an exports or profiling table. */
export function xaEmitExportsTermOnto(acc: unknown): unknown {
  return xaAsm(acc, quadData(0n), quadData(0n), quadData(0n));
}

/** Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword. */
export function xaEmitExportsBtblTermOnto(acc: unknown): unknown {
  return xaAsm(acc, quadData(0n), quadData(1112817986n), quadData(0n));
}

/** Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch. */
export function xaParseUintUntil(s: unknown, i: unknown, n: unknown, endCh: unknown, acc: unknown, gotP: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (al_equal(c, endCh)) {
      if (al_truthy(gotP)) {
        return acc;
      } else {
        return null;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaParseUintUntil(s, al_wrap((i + 1n)), n, endCh, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))), true);
    } else {
      return null;
    }
  }
}

/** Advance `i` past contiguous ASCII decimal digits in `s` up to `n`. */
export function xaSkipDigits(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) &&
    al_truthy((() => {
      const c = al_at(s, i);
      return (al_bool((c >= 48n)) && al_bool((c <= 57n)));
    })()))) {
    return xaSkipDigits(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Skip an optional parallel-chunk prefix `_c<digits>_` starting at `pos` in `lbl`, returning the index after it. */
export function xaSkipChunkPfx(lbl: unknown, pos: unknown, n: unknown): unknown {
  if (((al_wrap((n - pos)) >= 4n) && al_truthy(stringEqAt(lbl, pos, "_c")))) {
    const p = xaSkipDigits(lbl, al_wrap((pos + 2n)), n);
    if (((p > al_wrap((pos + 2n))) && (p < n) && (al_at(lbl, p) === 95n))) {
      return al_wrap((p + 1n));
    } else {
      return pos;
    }
  } else {
    return pos;
  }
}

/** Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>[_c<k>_]xclo_lam_f<fid>_*`), or `nil`. */
export function xaParseLamBtblFid(lbl: unknown, objpfx: unknown): unknown {
  const pl = al_len(objpfx);
  const n = al_len(lbl);
  if (((n >= al_wrap((pl + 12n))) && ((pl === 0n) || al_truthy(stringEqAt(lbl, 0n, objpfx))))) {
    const p = xaSkipChunkPfx(lbl, pl, n);
    if (((al_wrap((n - p)) >= 12n) && al_truthy(stringEqAt(lbl, p, "xclo_lam_f")))) {
      return xaParseUintUntil(lbl, al_wrap((p + 10n)), n, 95n, 0n, null);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
 * plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
 */
export function xaEmitDataLamBtblLoop(items: unknown, mod: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      if (al_equal(clbl, "xa_bt_top_bar_mark")) {
        return xaAsm(
          acc,
          quadData(1n),
          quadData(0n),
          quadLabel("xa_bt_top_bar"),
          xaEmitDataLamBtblLoop(tail(items), mod)
        );
      } else {
        const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
        if ((fid === null)) {
          return xaEmitDataLamBtblLoop(tail(items), mod, acc);
        } else {
          const elbl = xaObjSym("xen_", fid, mod);
          return xaAsm(acc, quadLabel(elbl), quadLabel(clbl), quadData(0n), xaEmitDataLamBtblLoop(tail(items), mod));
        }
      }
    } else {
      return xaEmitDataLamBtblLoop(tail(items), mod, acc);
    }
  }
}

/** Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function. */
export function xaEmitDataProfLoop(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return xaEmitExportsTermOnto(acc);
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const elbl = xaObjSym("xen_", fid, mod);
    const clbl = xaCat3("xpc_", al_str(fid), "_c");
    const tlbl = xaCat3("xpc_", al_str(fid), "_t");
    return xaAsm(
      acc,
      quadLabel(elbl),
      label(clbl),
      quadData(0n),
      label(tlbl),
      quadData(0n),
      xaEmitDataProfLoop(tail(names), mod)
    );
  }
}

/** Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled). */
export function xaEmitDataProfTable(mod: unknown, acc: unknown): unknown {
  const b0 = xaAsm(acc, align8());
  const b1 = xaAsm(b0, label("xa_prof_table"));
  if ((xaCmodXcmprof(mod) === null)) {
    return xaAsm(b1, quadData(0n));
  } else {
    return xaEmitDataProfLoop(xaCmodXcmfunord(mod), mod, b1);
  }
}

/** Read whole literal qword records; a relocation or any other directive ends the run. */
export function xaAirPoolQwords(xs: unknown, words: unknown): unknown {
  if ((pairp(xs) && al_eq(caar(xs), 46n) && numberp(head(tail(head(xs)))))) {
    return xaAirPoolQwords(tail(xs), cons(head(tail(head(xs))), words));
  } else {
    return cons(words, xs);
  }
}

/** Compare full payloads after the first-word lookup: distinct tables can share the same first word. */
export function xaAirPoolQwordsFind(words: unknown, bucket: unknown): unknown {
  if ((bucket === null)) {
    return null;
  } else if (al_equal(words, caar(bucket))) {
    return cdar(bucket);
  } else {
    return xaAirPoolQwordsFind(words, tail(bucket));
  }
}

/** Move one already-validated literal run onto the reversed output. */
export function xaAirPoolQwordsCopy(xs: unknown, end: unknown, acc: unknown): unknown {
  if (al_eq(xs, end)) {
    return acc;
  } else {
    return xaAirPoolQwordsCopy(tail(xs), end, cons(head(xs), acc));
  }
}

/**
 * Pool large backend-generated numeric constants, leaving addresses, strings, boxed data and mutable globals alone.
 * Both native backends emit an align8/xb*_dr_ label/qword run for an address of an immutable raw data literal.
 */
export function xaAirPoolRawDataLoop(xs: unknown, table: unknown, aliases: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(aliases, acc);
  } else {
    const f = head(xs);
    const lab = head(tail(xs));
    const nm = (al_eq(head(lab), 0n) ? head(tail(lab)) : null);
    const body = tail(tail(xs));
    if ((al_eq(head(f), 50n) &&
      stringp(nm) &&
      (al_truthy(stringEqAt(nm, 0n, "xbx_dr_")) || al_truthy(stringEqAt(nm, 0n, "xba_dr_"))) &&
      al_eq(caar(body), 46n))) {
      const run = xaAirPoolQwords(body, null);
      const words = head(run);
      const rest = tail(run);
      const acc1 = cons(lab, cons(f, acc));
      if (((xaListLen(words) >= 16n) &&
        ((rest === null) || al_eq(caar(rest), 50n) || al_eq(caar(rest), 0n)))) {
        const key = head(tail(head(body)));
        const bucket = (table.get(key) ?? null);
        const canon = xaAirPoolQwordsFind(words, bucket);
        if ((canon === null)) {
          return xaAirPoolRawDataLoop(rest, mapPut(table, key, cons(cons(words, nm), bucket)), aliases, xaAirPoolQwordsCopy(body, rest, acc1));
        } else {
          return xaAirPoolRawDataLoop(rest, table, mapPut(aliases, canon, cons(lab, (aliases.get(canon) ?? null))), cons(f, acc));
        }
      } else {
        return xaAirPoolRawDataLoop(rest, table, aliases, xaAirPoolQwordsCopy(body, rest, acc1));
      }
    } else {
      return xaAirPoolRawDataLoop(tail(xs), table, aliases, cons(f, acc));
    }
  }
}

/**
 * Bind every original relocation target at its canonical payload. Put aliases before the canonical label so the
 * canonical symbol still spans the full record in object symbol tables.
 */
export function xaAirPoolRawDataAliases(xs: unknown, aliases: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const f = head(xs);
    const more = (al_eq(head(f), 0n) ? (aliases.get(head(tail(f))) ?? null) : null);
    return xaAirPoolRawDataAliases(tail(xs), aliases, xaRevPrepend(more, cons(f, acc)));
  }
}

/** Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations. */
export function xaAirPoolRawData(xs: unknown): unknown {
  const fwd = reverse(xs);
  const r = xaAirPoolRawDataLoop(fwd, new Map(), new Map(), null);
  const aliases = head(r);
  if ((al_len(aliases) === 0n)) {
    return fwd;
  } else {
    return xaAirPoolRawDataAliases(tail(r), aliases, null);
  }
}

/** Assemble user data, optionally pooling native constants and appending the native backtrace extension. */
export function xaBuildUserDataOpts(mod: unknown, poolP: unknown, btblP: unknown): unknown {
  const rbigs = reverse(xaCmodXcmbigord(mod));
  const rsyms = reverse(xaCmodXcmsymord(mod));
  const d0 = xaAsm(null, label("xa_user_globals_start"));
  const d1 = xaAsm(d0, label("xa_const_globals_start"));
  const d2 = xaEmitDataBigslots(rbigs, mod, d1);
  const d3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, d2);
  const d4 = xaEmitDataSymslots(rsyms, mod, d3);
  const d4b = xaAsm(d4, label("xa_const_globals_end"));
  const d4c = xaAsm(d4b, label("xa_mut_globals_start"));
  const d4d = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, d4c);
  const d4e = xaAsm(d4d, label("xa_mut_globals_end"));
  const d5 = xaAsm(d4e, label("xa_user_globals_end"));
  const d6 = xaEmitDataSymstrs(rsyms, mod, d5);
  const d7 = xaEmitDataBigstrs(rbigs, mod, d6);
  const d8 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod)), mod, d7);
  const d8b = xaRevPrepend(
    (al_truthy(poolP) ? xaAirPoolRawData(xaCmodXcmdata(mod)) : reverse(xaCmodXcmdata(mod))),
    d8
  );
  const d9 = xaEmitDataFnclos(xaCmodXcmfunord(mod), mod, d8b);
  const d10 = xaAsm(d9, label("xa_exports_table"));
  const d11 = xaEmitDataExportsBody(xaHostExportNamesFor(mod), mod, d10);
  const d12 = (al_truthy(btblP) ? xaEmitDataBtbl(mod, d11) : d11);
  const __th_1 = d12;
  const __th_2 = xaEmitExportsTermOnto(__th_1);
  const __th_3 = xaEmitDataProfTable(mod, __th_2);
  return reverse(__th_3);
}

/** Append the metadata used to symbolize native return addresses, after the public export entries. */
export function xaEmitDataBtbl(mod: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaEmitExportsBtblTermOnto(__th_1);
  const __th_3 = xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_2);
  return xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_3);
}

/** Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool. */
export function xaBuildUserData(mod: unknown): unknown {
  return xaBuildUserDataOpts(mod, null, true);
}

/** Emit static function name C-strings (`xen_*`) and closures (`xclo_*`) only for labels present in `live-m`. */
// local
function xaEmitDataFnclosLive(names: unknown, mod: unknown, liveM: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const a1 = (al_truthy(xaSbHasP(elbl, liveM)) ? xaRtDataCstr(elbl, fname, acc) : acc);
    const a2 = (al_truthy(xaSbHasP(clbl, liveM)) ? xaRtDataBclo(clbl, flbl, arity, a1) : a1);
    return xaEmitDataFnclosLive(tail(names), mod, liveM, a2);
  }
}

/** Select pooling only for native AOT finalization; code and labels have all been collected at this point. */
export function xaBuildUserDataPooled(mod: unknown): unknown {
  return xaBuildUserDataOpts(mod, true, true);
}

/** Pooled user data shaking dead `xa_exports_table`, `btbl`, `xen_*`, `xclo_*`, and `xa_prof_table` when unreferenced. */
export function xaBuildUserDataShaken(mod: unknown, liveM: unknown): unknown {
  if (((liveM === null) || al_truthy(xaSbHasP("xa_exports_table", liveM)))) {
    return xaBuildUserDataOpts(mod, true, true);
  } else {
    const rbigs = reverse(xaCmodXcmbigord(mod));
    const rsyms = reverse(xaCmodXcmsymord(mod));
    const d0 = xaAsm(null, label("xa_user_globals_start"));
    const d1 = xaAsm(d0, label("xa_const_globals_start"));
    const d2 = xaEmitDataBigslots(rbigs, mod, d1);
    const d3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, d2);
    const d4 = xaEmitDataSymslots(rsyms, mod, d3);
    const d4b = xaAsm(d4, label("xa_const_globals_end"));
    const d4c = xaAsm(d4b, label("xa_mut_globals_start"));
    const d4d = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, d4c);
    const d4e = xaAsm(d4d, label("xa_mut_globals_end"));
    const d5 = xaAsm(d4e, label("xa_user_globals_end"));
    const d6 = xaEmitDataSymstrs(rsyms, mod, d5);
    const d7 = xaEmitDataBigstrs(rbigs, mod, d6);
    const d8 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod)), mod, d7);
    const d8b = xaRevPrepend(xaAirPoolRawData(xaCmodXcmdata(mod)), d8);
    const d9 = xaEmitDataFnclosLive(xaCmodXcmfunord(mod), mod, liveM, d8b);
    const d10 = (al_truthy(xaSbHasP("xa_prof_table", liveM)) ? xaEmitDataProfTable(mod, d9) : d9);
    return reverse(d10);
  }
}

/** Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list. */
export function xaPeepholeForMod(insts: unknown, mod: unknown): unknown {
  if (al_truthy(xaCmodO2P(mod))) {
    return xaPeepholeO2(insts);
  } else {
    return xaPeephole(insts);
  }
}

/** Split a list into its first `k` elements and remaining tail for parallel chunk partitioning. */
export function xaTakeDrop(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((k <= 0n) || (xs === null))) {
    return cons(reverse(acc), xs);
  } else {
    return xaTakeDrop(tail(xs), (k - 1n), cons(head(xs), acc));
  }
}

/** Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation. */
export function xaParResetCode(mod: unknown): unknown {
  return cons(null, tail(mod));
}

/** Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence. */
export function xaParCollectStrDefs(insts: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    if ((head(ins) === 0n)) {
      const lbl = nth(1n, ins);
      if (stringp(lbl)) {
        const addr = xaSbGetVal(lbl, tbl);
        if ((addr === null)) {
          return xaParCollectStrDefs(tail(insts), tbl, acc);
        } else {
          return xaParCollectStrDefs(tail(insts), tbl, cons(cons(lbl, addr), acc));
        }
      } else {
        return xaParCollectStrDefs(tail(insts), tbl, acc);
      }
    } else {
      return xaParCollectStrDefs(tail(insts), tbl, acc);
    }
  }
}

/** Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk. */
export function xaParStreamFn(insts0: unknown, sst: unknown, sdefs: unknown): unknown {
  const insts = xaX64CompactTcStores(insts0);
  const pos = head(sst);
  const gtbl = nth(1n, sst);
  const acc = nth(2n, sst);
  const p1 = xaStreamPass1AlignFn(insts, pos, 0n, null, 0n);
  if ((p1 === null)) {
    const out = xaStreamAddFnIr(insts, 0n, sst);
    return cons(out, xaParCollectStrDefs(insts, nth(1n, out), sdefs));
  } else {
    const nlbls = nth(3n, p1);
    if ((nlbls === 0n)) {
      return cons([head(p1), gtbl, xaStreamFnPass2Loop(insts, pos, gtbl, null, null, acc)], sdefs);
    } else {
      const evts = reverse(nth(2n, p1));
      const usemap = al_bool((nlbls > 8n));
      const ltbl = (al_truthy(usemap) ? new Map() : null);
      const lay = (
        al_truthy(nth(4n, p1))
          ? (() => {
            const tbla = (al_truthy(usemap) ? xaBuildTblaMap(evts, new Map()) : xaBuildTblaAlist(evts, null));
            const rel = xaRelaxFnEvents(evts, pos, 0n, tbla, usemap, gtbl, ltbl, null);
            return cons(al_wrap((head(rel) + nth(1n, p1))), tail(rel));
          })()
          : (() => {
            const tp = xaApplyEvtsNobr(evts, 0n, usemap, gtbl, ltbl);
            return [head(p1), head(tp), tail(tp), null];
          })()
      );
      const g1 = nth(1n, lay);
      const a1 = xaStreamFnPass2Loop(insts, pos, g1, nth(2n, lay), nth(3n, lay), acc);
      return cons([head(lay), g1, a1], xaParAddEventDefs(evts, g1, sdefs));
    }
  }
}

/** Export only named labels, in reverse definition order matching the worker's original IR walk. */
export function xaParAddEventDefs(evts: unknown, tbl: unknown, acc: unknown): unknown {
  if ((evts === null)) {
    return acc;
  } else {
    const ev = head(evts);
    if ((pairp(ev) && ((head(ev) & 63n) === 0n))) {
      const lbl = tail(tail(ev));
      if (stringp(lbl)) {
        return xaParAddEventDefs(tail(evts), tbl, cons(cons(lbl, (tbl.get(lbl) ?? null)), acc));
      } else {
        return xaParAddEventDefs(tail(evts), tbl, acc);
      }
    } else {
      return xaParAddEventDefs(tail(evts), tbl, acc);
    }
  }
}

/** Pack bytes `[lo, hi)` (`1 <= hi - lo <= 6`) of `s` little-endian into a fixnum code chunk (`len` in bits 56..63). */
// local
function xaParPackStrWord(s: unknown, lo: unknown, hi: unknown, shift: unknown, acc: unknown): unknown {
  if ((lo >= hi)) {
    return acc;
  } else {
    return xaParPackStrWord(s, al_wrap((lo + 1n)), hi, al_wrap((shift + 8n)), (acc | al_wrap((al_at(s, lo) << (shift & 63n)))));
  }
}

/** Count total packed `i64-vec` words in reversed code accumulator `cacc` with zero allocations. */
// local
function xaParCountCacc(cacc: unknown, acc: bigint): bigint {
  if ((cacc === null)) {
    return acc;
  } else {
    const el = head(cacc);
    return xaParCountCacc(tail(cacc), al_wrap((acc + (stringp(el) ? al_wrap(al_div(al_wrap((al_len(el) + 5n)), 6n)) : 1n))));
  }
}

/** Fill `!i64-vec` `out` in reverse from `dst` downward for string bytes `[0, pos)` of `s`, then resume `xa-par-fill-cacc`. */
// local
/** @unique out: !i64-vec */
function xaParFillStr(s: unknown, pos: bigint, cacc: unknown, revIdx: bigint, dst: bigint, out: bigint[], relsFwd: unknown): unknown {
  if ((pos <= 0n)) {
    return xaParFillCacc(cacc, revIdx, dst, out, relsFwd);
  } else {
    const k = ((pos >= 6n) ? 6n : pos);
    const lo = al_wrap((pos - k));
    const w = xaParPackStrWord(s, lo, pos, 0n, al_wrap((k << 56n)));
    return xaParFillStr(s, lo, cacc, al_wrap((revIdx + 1n)), al_wrap((dst - 1n)), i64VecSet(out, dst, w), relsFwd);
  }
}

/** Fill `!i64-vec` `out` in place from `dst` downward while collecting indexed relocations in `rels-fwd`. */
// local
/** @unique out: !i64-vec */
function xaParFillCacc(cacc: unknown, revIdx: bigint, dst: bigint, out: bigint[], relsFwd: unknown): unknown {
  if ((cacc === null)) {
    return [revIdx, out, relsFwd];
  } else {
    const el = head(cacc);
    if (pairp(el)) {
      return xaParFillCacc(tail(cacc), al_wrap((revIdx + 1n)), al_wrap((dst - 1n)), out, cons(cons(revIdx, el), relsFwd));
    } else if (stringp(el)) {
      return xaParFillStr(el, al_len(el), tail(cacc), revIdx, dst, out, relsFwd);
    } else {
      return xaParFillCacc(tail(cacc), al_wrap((revIdx + 1n)), al_wrap((dst - 1n)), i64VecSet(out, dst, el), relsFwd);
    }
  }
}

/** Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`. */
// local
function xaParPackStr(s: unknown, pos: unknown, cacc: unknown, revIdx: unknown, pkFwd: unknown, relsFwd: unknown): unknown {
  if ((pos <= 0n)) {
    return xaParPackCacc(cacc, revIdx, pkFwd, relsFwd);
  } else {
    const k = ((pos >= 6n) ? 6n : pos);
    const lo = al_wrap((pos - k));
    const w = xaParPackStrWord(s, lo, pos, 0n, al_wrap((k << 56n)));
    return xaParPackStr(s, lo, cacc, al_wrap((revIdx + 1n)), cons(w, pkFwd), relsFwd);
  }
}

/** Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer. */
export function xaParPackCacc(cacc: unknown, revIdx: unknown, pkFwd: unknown, relsFwd: unknown): unknown {
  if (((revIdx === 0n) && (pkFwd === null) && (relsFwd === null))) {
    const total = xaParCountCacc(cacc, 0n);
    if ((total === 0n)) {
      return [0n, new Array(al_idx(0n)).fill(0n), null];
    } else {
      return xaParFillCacc(cacc, 0n, al_wrap((total - 1n)), new Array(al_idx(total)).fill(0n), null);
    }
  } else if ((cacc === null)) {
    return [revIdx, [...pkFwd], relsFwd];
  } else {
    const el = head(cacc);
    if (pairp(el)) {
      return xaParPackCacc(tail(cacc), al_wrap((revIdx + 1n)), cons(0n, pkFwd), cons(cons(revIdx, el), relsFwd));
    } else if (stringp(el)) {
      return xaParPackStr(el, al_len(el), tail(cacc), revIdx, pkFwd, relsFwd);
    } else {
      return xaParPackCacc(tail(cacc), al_wrap((revIdx + 1n)), cons(el, pkFwd), relsFwd);
    }
  }
}

/** Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk. */
export function xaPushNops(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaPushNops(al_wrap((n - 1n)), cons(xaPk1(144n), acc));
  }
}

/** Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table. */
export function xaParShiftDefs(sdefs: unknown, chunkVbase: unknown, gtbl: unknown): unknown {
  if ((sdefs === null)) {
    return gtbl;
  } else {
    const d = head(sdefs);
    return xaParShiftDefs(tail(sdefs), chunkVbase, xaLblPut(head(d), al_wrap((chunkVbase + tail(d))), gtbl));
  }
}

/** Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator. */
export function xaParUnpackPvec(pvec: unknown, idx: unknown, plen: unknown, last: unknown, rels: unknown, chunkVbase: unknown, acc: unknown): unknown {
  if ((idx >= plen)) {
    return acc;
  } else if (((!(rels === null)) && (idx === al_wrap((last - head(head(rels))))))) {
    const el = tail(head(rels));
    const ref = cons(head(el), al_wrap((chunkVbase + tail(el))));
    return xaParUnpackPvec(pvec, al_wrap((idx + 1n)), plen, last, tail(rels), chunkVbase, cons(ref, acc));
  } else {
    return xaParUnpackPvec(pvec, al_wrap((idx + 1n)), plen, last, rels, chunkVbase, cons(al_vec_ref(pvec, idx), acc));
  }
}

/** Merge a worker's newly interned symbol/string/bignum entries into the master module intern table. */
export function xaParMergeInternMap(ord: unknown, tbl: unknown): unknown {
  if ((ord === null)) {
    return tbl;
  } else {
    const it = head(ord);
    if ((xaSbGet(tail(it), tbl) === null)) {
      return xaParMergeInternMap(tail(ord), xaSbPut(tail(it), head(it), tbl));
    } else {
      return xaParMergeInternMap(tail(ord), tbl);
    }
  }
}

/** Push all elements of a vector onto the pre-interning traversal stack. */
export function xaParPushVec(v: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx < 0n)) {
    return acc;
  } else {
    return xaParPushVec(v, (idx - 1n), cons(al_at(v, idx), acc));
  }
}

/** Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers. */
export function xaParPreinternCaseKey(k: unknown, mod: unknown): unknown {
  if ((k === null)) {
    return mod;
  } else if (stringp(k)) {
    return tail(xaCmodInternStr(k, mod));
  } else if (numberp(k)) {
    if (al_truthy(xaFixnumFits(k))) {
      return mod;
    } else {
      return tail(xaCmodInternBig(al_str(k), mod));
    }
  } else if (symbolp(k)) {
    const low = stringDowncase(al_str(k));
    if ((al_eq(k, true) ||
      al_equal(low, "else") ||
      al_equal(low, "otherwise") ||
      al_equal(low, "default"))) {
      return mod;
    } else {
      return tail(xaCmodInternSym(low, mod));
    }
  } else {
    return mod;
  }
}

/** Pre-intern a list of `case` datums before parallel compilation. */
export function xaParPreinternCaseKeys(ks: unknown, mod: unknown): unknown {
  if ((pairp(ks) === null)) {
    return mod;
  } else {
    return xaParPreinternCaseKeys(tail(ks), xaParPreinternCaseKey(head(ks), mod));
  }
}

/** Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack. */
export function xaParPreinternCaseCls(cls: unknown, mod: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return cons(mod, stk);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const kh = head(cl);
      const m1 = (pairp(kh) ? xaParPreinternCaseKeys(kh, mod) : xaParPreinternCaseKey(kh, mod));
      return xaParPreinternCaseCls(tail(cls), m1, cons(tail(cl), stk));
    } else {
      return xaParPreinternCaseCls(tail(cls), mod, stk);
    }
  }
}

/**
 * Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
 * preserving exact left-to-right literal intern order.
 */
export function xaParPreinternNode(cur: unknown, rem: unknown, mod: unknown): unknown {
  if (pairp(cur)) {
    const hd = head(cur);
    const tl = tail(cur);
    if (al_eq(hd, sym("quote"))) {
      const m1 = (
        pairp(tl)
          ? (() => {
            const qv = head(tl);
            if (stringp(qv)) {
              return tail(xaCmodInternStr(qv, mod));
            } else if (numberp(qv)) {
              if (al_truthy(xaFixnumFits(qv))) {
                return mod;
              } else {
                return tail(xaCmodInternBig(al_str(qv), mod));
              }
            } else if ((symbolp(qv) && (!(qv === null)) && (!(al_eq(qv, true))))) {
              return tail(xaCmodInternSym(al_str(qv), mod));
            } else {
              return mod;
            }
          })()
          : mod
      );
      if ((rem === null)) {
        return m1;
      } else {
        return xaParPreinternNode(head(rem), tail(rem), m1);
      }
    } else if ((al_eq(hd, sym("case")) && pairp(tl))) {
      const pr = xaParPreinternCaseCls(tail(tl), mod, cons(head(tl), rem));
      return xaParPreinternLoop(tail(pr), head(pr));
    } else if (pairp(hd)) {
      return xaParPreinternNode(hd, ((tl === null) ? rem : cons(tl, rem)), mod);
    } else if ((symbolp(hd) || (hd === null))) {
      if ((!(tl === null))) {
        return xaParPreinternNode(tl, rem, mod);
      } else if ((rem === null)) {
        return mod;
      } else {
        return xaParPreinternNode(head(rem), tail(rem), mod);
      }
    } else if (stringp(hd)) {
      const m1 = tail(xaCmodInternStr(hd, mod));
      if ((!(tl === null))) {
        return xaParPreinternNode(tl, rem, m1);
      } else if ((rem === null)) {
        return m1;
      } else {
        return xaParPreinternNode(head(rem), tail(rem), m1);
      }
    } else if (numberp(hd)) {
      const m1 = (al_truthy(xaFixnumFits(hd)) ? mod : tail(xaCmodInternBig(al_str(hd), mod)));
      if ((!(tl === null))) {
        return xaParPreinternNode(tl, rem, m1);
      } else if ((rem === null)) {
        return m1;
      } else {
        return xaParPreinternNode(head(rem), tail(rem), m1);
      }
    } else if (vecp(hd)) {
      return xaParPreinternLoop(xaParPushVec(hd, (al_len(hd) - 1n), ((tl === null) ? rem : cons(tl, rem))), mod);
    } else if ((!(tl === null))) {
      return xaParPreinternNode(tl, rem, mod);
    } else if ((rem === null)) {
      return mod;
    } else {
      return xaParPreinternNode(head(rem), tail(rem), mod);
    }
  } else if (stringp(cur)) {
    const m1 = tail(xaCmodInternStr(cur, mod));
    if ((rem === null)) {
      return m1;
    } else {
      return xaParPreinternNode(head(rem), tail(rem), m1);
    }
  } else if (numberp(cur)) {
    const m1 = (al_truthy(xaFixnumFits(cur)) ? mod : tail(xaCmodInternBig(al_str(cur), mod)));
    if ((rem === null)) {
      return m1;
    } else {
      return xaParPreinternNode(head(rem), tail(rem), m1);
    }
  } else if (vecp(cur)) {
    return xaParPreinternLoop(xaParPushVec(cur, (al_len(cur) - 1n), rem), mod);
  } else if ((rem === null)) {
    return mod;
  } else {
    return xaParPreinternNode(head(rem), tail(rem), mod);
  }
}

/** Visit literals in source order so parallel workers share the same pre-assigned IDs. */
export function xaParPreinternLoop(stk: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return mod;
  } else {
    return xaParPreinternNode(head(stk), tail(stk), mod);
  }
}

/** Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen. */
export function xaParPreinternDefuns(names: unknown, mod: unknown): unknown {
  if ((names === null)) {
    return mod;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const tr = xaMaybeTraceFn(fname, nth(2n, frec), nth(3n, frec), mod);
    return xaParPreinternDefuns(tail(names), xaParPreinternLoop([tail(tr)], mod));
  }
}

/** Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module. */
export function xaParMergeChunksRange(resVec: unknown, idx: unknown, endIdx: unknown, mod1b: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown, cold: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown, keepVecP: unknown): unknown {
  if ((idx >= endIdx)) {
    const mod2 = xaCmodUpd(
      mod1b,
      _code,
      null,
      _cold,
      cold,
      _id,
      (xaCmodXcmid(mod1b) + ((endIdx + 1n) * 10000000n)),
      _lams,
      null,
      _syms,
      syms,
      _symord,
      symord,
      _strs,
      strs,
      _strord,
      strord,
      _bigs,
      bigs,
      _bigord,
      bigord,
      _quos,
      quos,
      _data,
      data
    );
    return cons(mod2, [pos, gtbl, acc]);
  } else {
    const cres = al_at(resVec, idx);
    const cpos = nth(0n, cres);
    const plen = nth(1n, cres);
    const pvec = nth(2n, cres);
    const rels = nth(3n, cres);
    const sdefs = nth(4n, cres);
    const cvbase = al_wrap((vbase + pos));
    const gtbl1 = xaParShiftDefs(sdefs, cvbase, gtbl);
    const acc1 = (
      al_truthy(keepVecP)
        ? ((plen === 0n) ? acc : cons([pvec, plen, rels, cvbase], acc))
        : xaParUnpackPvec(pvec, 0n, plen, al_wrap((plen - 1n)), rels, cvbase, acc)
    );
    const cold1 = xaAppendFast(nth(5n, cres), cold);
    const csyms = nth(6n, cres);
    const cstrs = nth(7n, cres);
    const cbigs = nth(8n, cres);
    const syms1 = xaParMergeInternMap(csyms, syms);
    const symord1 = xaAppendFast(csyms, symord);
    const strs1 = xaParMergeInternMap(cstrs, strs);
    const strord1 = xaAppendFast(cstrs, strord);
    const bigs1 = xaParMergeInternMap(cbigs, bigs);
    const bigord1 = xaAppendFast(cbigs, bigord);
    const quos1 = xaAppendFast(nth(9n, cres), quos);
    const data1 = xaAppendFast(nth(10n, cres), data);
    return xaParMergeChunksRange(resVec, al_wrap((idx + 1n)), endIdx, xaDwsMergeDbgCmod(mod1b, cres, 11n), vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keepVecP);
  }
}

/** Merge all parallel worker chunk outputs in `res-vec` into the master module. */
export function xaParMergeChunksOpts(resVec: unknown, idx: unknown, mod1b: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown, cold: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown, keepVecP: unknown): unknown {
  return xaParMergeChunksRange(resVec, idx, al_len(resVec), mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keepVecP);
}

/** Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then). */
export function xaO2PrecheckAppliesP(mod: unknown): unknown {
  return al_bool((!(al_truthy(xaCmodNoTypecheckP(mod)) || al_truthy(xaTypTableEmptyP(xaCmodTyptbl(mod))))));
}

/**
 * Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
 * ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
 * this returns `t`.
 */
export function xaAirRunDeferredChk(chk: unknown): unknown {
  if ((chk === null)) {
    return true;
  } else if (al_eq(head(chk), sym("o2pre"))) {
    const _m = xaO2PrecheckTypesWith(nth(1n, chk), nth(2n, chk));
    return true;
  } else {
    const _g = xaGtypCheckModLim(
      nth(1n, chk),
      nth(2n, chk),
      nth(3n, chk),
      nth(4n, chk),
      nth(5n, chk),
      nth(6n, chk),
      nth(7n, chk)
    );
    return true;
  }
}

/**
 * Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
 * reusing precomputed `mres-tbl` entries during fixparam inference.
 */
export function xaO2PrecheckTypesWith(mod: unknown, mresTbl: unknown): unknown {
  if ((al_truthy(xaCmodNoTypecheckP(mod)) || al_truthy(xaTypTableEmptyP(xaCmodTyptbl(mod))))) {
    return null;
  } else {
    return xaInferTypesModOpts(xaInferFixparamsWith(mod, mresTbl), true, null);
  }
}

/** Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaBeA64CompileJit(forms, symalist, jitvbase);
}

/** Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend. */
/** @caps !io */
export function xaCompileAirA64ToJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps);
}

/** Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend. */
/** @caps (!jit !io !try) */
export function xaCompileAirX64ToJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaBeX64CompileJit(forms, symalist, jitvbase);
}

/** Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend. */
/** @caps !io */
export function xaCompileAirX64ToJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps);
}

/**
 * Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
 * if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
 * marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
 */
export function xaJitHostKind(symalist: unknown, airX64P: unknown): unknown {
  const c = xaJitSymSkip(symalist, 139264n);
  if ((c === null)) {
    if (al_truthy(airX64P)) {
      return sym("air-x64");
    } else {
      return null;
    }
  } else if (al_equal(head(head(c)), "__xa_arch_a64")) {
    return sym("air-a64");
  } else if (al_equal(head(head(c)), "__xa_arch_x64_air")) {
    return xaJitHostKind(tail(c), true);
  } else {
    return xaJitHostKind(tail(c), airX64P);
  }
}

/**
 * Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
 * shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
 * (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
 */
export function xaJitAlnStdRoots(mod: unknown, uforms: unknown): unknown {
  const aot = xaAirStdRoots(null, xaAirNeededHookMask(uforms, null, null), xaCmodTraceFn(mod));
  return cons(
    "xa-std-proper-list-p",
    cons(
      "xa-std-parse-lisp",
      cons(
        "xa-std-format-sexp",
        cons("xa-std-format-program", cons("xa-std-sort-keys", cons("xa-std-f64-parse", aot)))
      )
    )
  );
}

/**
 * Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
 * roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
 */
export function xaJitAlnDemandShake(mod: unknown, uforms: unknown, entry: unknown): unknown {
  const r0 = xaShakeSeedNames(xaJitAlnStdRoots(mod, uforms), xaCmodXcmfuns(mod), null, null);
  return xaShakeModFinish(mod, [entry], r0);
}

/**
 * True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
 * a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
 */
export function xaJitAlnFfiP(mod: unknown): unknown {
  const ffi = xaCmodFfi(mod);
  return (pairp(ffi) && (al_bool((!(head(ffi) === null))) || al_bool((!(tail(ffi) === null)))));
}

/**
 * Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
 * else `need` extended with the name of every `call.rt` runtime target.
 */
export function xaJitAlnScanInsts(insts: unknown, i: unknown, n: unknown, need: unknown): unknown {
  if ((i >= n)) {
    return need;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_equal(op, "call.ext") || al_equal(op, "call.ext.raw"))) {
      return null;
    } else if (al_equal(op, "call.rt")) {
      const a0 = head(xaAirInstArgs(ins));
      const nm = ((pairp(a0) && al_eq(head(a0), sym("imm-sym"))) ? nth(1n, a0) : null);
      return xaJitAlnScanInsts(insts, al_wrap((i + 1n)), n, ((stringp(nm) && (!need.has(nm))) ? mapPut(need, nm, true) : need));
    } else {
      return xaJitAlnScanInsts(insts, al_wrap((i + 1n)), n, need);
    }
  }
}

/** Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil). */
export function xaJitAlnScanBlks(blks: unknown, i: unknown, n: unknown, need: unknown): unknown {
  if ((need === null)) {
    return null;
  } else if ((i >= n)) {
    return need;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, i));
    return xaJitAlnScanBlks(blks, al_wrap((i + 1n)), n, xaJitAlnScanInsts(insts, 0n, xaAirVNinsts(insts), need));
  }
}

/** Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call. */
export function xaJitAlnScanFns(fns: unknown, need: unknown): unknown {
  if ((need === null)) {
    return null;
  } else if ((fns === null)) {
    return need;
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaJitAlnScanFns(tail(fns), xaJitAlnScanBlks(blks, 0n, xaAirVNblks(blks), need));
  }
}

/**
 * `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
 * `xa-init-build-qval` decodes, else nil.
 */
export function xaJitAlnQtag(qv: unknown): unknown {
  if ((pairp(qv) && symbolp(head(qv)))) {
    const s = al_str(head(qv));
    if (al_equal(s, "__xa_vec_lit")) {
      return sym("vec");
    } else if (al_equal(s, "__xa_map_lit")) {
      return sym("map");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-qpair-split` at a cell headed
 * by a literal tag (the init builder decodes that tail as a vector or map literal).
 */
export function xaJitAlnQspine(xs: unknown, stk: unknown): unknown {
  if ((!pairp(xs))) {
    return cons(xs, stk);
  } else if ((!(xaJitAlnQtag(xs) === null))) {
    return cons(xs, stk);
  } else {
    return xaJitAlnQspine(tail(xs), cons(head(xs), stk));
  }
}

/**
 * Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
 * entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
 */
export function xaJitAlnQmapEntries(pairs: unknown, stk: unknown): unknown {
  if ((pairs === null)) {
    return stk;
  } else if ((!pairp(pairs))) {
    return sym("bad");
  } else if (((!pairp(head(pairs))) || (!(xaJitAlnQtag(head(pairs)) === null)))) {
    return sym("bad");
  } else {
    return xaJitAlnQmapEntries(tail(pairs), cons(head(pairs), stk));
  }
}

/**
 * True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
 * error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
 * whose entries are conses. Anything else is reported unsafe.
 */
export function xaJitAlnQvOkP(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const qv = head(stk);
    const rest = tail(stk);
    if (((qv === null) || numberp(qv) || stringp(qv) || symbolp(qv) || f64p(qv))) {
      return xaJitAlnQvOkP(rest);
    } else if ((!pairp(qv))) {
      return null;
    } else {
      switch (xaJitAlnQtag(qv)) {
        case sym("vec"):
        {
          if ((xaChkPlen(tail(qv), 0n) < 0n)) {
            return null;
          } else {
            return xaJitAlnQvOkP(xaAppendFast(tail(qv), rest));
          }
        }
        case sym("map"):
        {
          const s2 = xaJitAlnQmapEntries(tail(qv), rest);
          if (al_eq(s2, sym("bad"))) {
            return null;
          } else {
            return xaJitAlnQvOkP(s2);
          }
        }
        default:
        {
          return xaJitAlnQvOkP(xaJitAlnQspine(qv, rest));
        }
      }
    }
  }
}

/** True when elements `i..n-1` of a typed-vector data payload are all fixnums. */
export function xaJitAlnTvecLoop(v: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const x = al_vec_ref(v, i);
    return (numberp(x) ? xaFixnumFits(x) : null);
  })())) {
    return xaJitAlnTvecLoop(v, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/**
 * True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
 * init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
 * or vectors of fixnums, and other kinds never fail.
 */
export function xaJitAlnDataOkP(items: unknown): unknown {
  if ((items === null)) {
    return true;
  } else {
    const it = head(items);
    const kind = nth(1n, it);
    const payload = nth(2n, it);
    const ok = ((al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map")) ? xaJitAlnQvOkP([xaBeX64NormQval(payload)]) : ((al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec")) ? (
      (payload === null)
        ? true
        : (vecp(payload) ? xaJitAlnTvecLoop(payload, 0n, al_len(payload)) : null)
    ) : true));
    if (al_truthy(ok)) {
      return xaJitAlnDataOkP(tail(items));
    } else {
      return null;
    }
  }
}

/**
 * True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
 * an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
 * reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
 */
export function xaJitAlnWholeP(hmod: unknown, symalist: unknown): unknown {
  const need = xaJitAlnScanFns(xaAirModFuncs(hmod), new Map());
  if ((need === null)) {
    return true;
  } else if ((!al_truthy(xaJitAlnDataOkP(xaAirModData(hmod))))) {
    return true;
  } else if ((al_len(need) === 0n)) {
    return null;
  } else {
    return al_bool((!(al_len(xaJitExtTable(symalist, need)) === al_len(need))));
  }
}

/**
 * Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
 * codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
 * After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
 * backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
 * error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
 * fallback may expand them again.
 */
/** @caps (!jit !io !try) */
export function xaJitAlnCompileX64(forms: unknown, symalist: unknown, jitvbase: unknown, entry: unknown): unknown {
  const upm = xaExpandUserMacrosPm(forms, null, null);
  const uforms = head(upm);
  const pm = tail(upm);
  const embed = al_or(xaFormsUseStdP([uforms]), () => xaAirRestApplyPlpP(uforms));
  const r = xaTry(
    (() => {
      return xaJitAlnOverlap(uforms, embed, symalist, jitvbase, entry, pm);
    })
  );
  if (al_equal(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    const fr = xaBeX64JitFrontend(forms);
    return xaJitAlnCanon(head(fr), tail(fr), symalist, jitvbase, entry);
  }
}

/**
 * Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
 * (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
 * this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
 * checks themselves, and the diagnostics lowering, are single-threaded).
 */
export function xaJitAlnParMin(): unknown {
  return 24n;
}

/**
 * W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
 * with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
 */
/** @caps (!jit !io !try) */
export function xaJitCompile(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  switch (xaJitHostKind(symalist, null)) {
    case sym("air-a64"):
    {
      return xaBeA64CompileJit(forms, symalist, jitvbase);
    }
    case sym("air-x64"):
    {
      return xaJitX64Compile(forms, symalist, jitvbase);
    }
    default:
    {
      throw new Error("xa-jit-compile: the JIT host runtime carries no architecture marker");
    }
  }
}

/**
 * W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
 * `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
 * backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
 * whole program.
 */
/** @caps (!jit !io !try) */
export function xaJitCompileDemand(forms: unknown, symalist: unknown, jitvbase: unknown, entry: unknown): unknown {
  switch (xaJitHostKind(symalist, null)) {
    case sym("air-a64"):
    {
      return xaBeA64CompileJit(forms, symalist, jitvbase);
    }
    case sym("air-x64"):
    {
      if ((stringp(entry) && (al_len(entry) > 0n))) {
        return xaJitAlnCompileX64(forms, symalist, jitvbase, entry);
      } else {
        return xaJitX64Compile(forms, symalist, jitvbase);
      }
    }
    default:
    {
      throw new Error("xa-jit-compile: the JIT host runtime carries no architecture marker");
    }
  }
}

/**
 * Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
 * source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
 * deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
 * minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
 * nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
 * capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
 * Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
 * list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
 * total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
 * form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
 * captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
 * the captured references). Worst-case compile time at the limits is
 * ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
 */
export function xaSbxPushKids(x: unknown, d: unknown, ld: unknown, inq: unknown, wlim: unknown, n: unknown, syms: unknown, stk: unknown): unknown {
  if (pairp(x)) {
    if ((n >= wlim)) {
      return "wide";
    } else {
      const stk1 = (pairp(head(x)) ? cons([head(x), d, ld, inq], stk) : stk);
      const syms1 = (symbolp(head(x)) ? (syms + 1n) : syms);
      return xaSbxPushKids(tail(x), d, ld, inq, wlim, (n + 1n), syms1, stk1);
    }
  } else {
    return [stk, n, syms];
  }
}

/** Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards. */
export function xaSbxHeadIs(form: unknown, nm: unknown): unknown {
  if (pairp(form)) {
    const hd = head(form);
    if (symbolp(hd)) {
      return al_equal(al_str(hd), nm);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget. */
export function xaSbxArithHeadP(form: unknown): unknown {
  if (al_truthy(xaSbxHeadIs(form, "+"))) {
    return true;
  } else if (al_truthy(xaSbxHeadIs(form, "-"))) {
    return true;
  } else {
    return xaSbxHeadIs(form, "*");
  }
}

/** Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits. */
export function xaSbxMsgShape(): unknown {
  return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)";
}

/** Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits. */
export function xaSbxMsgCost(): unknown {
  return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)";
}

/** Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node. */
export function xaSbxStep(r: unknown, form: unknown, ld: unknown, tot: unknown, wtot: unknown, lw: unknown, maxd: unknown): unknown {
  const tot2 = (tot + nth(1n, r));
  if ((tot2 > 10000n)) {
    return xaSbxMsgShape();
  } else {
    const argc = (nth(1n, r) - 1n);
    const w2 = (al_truthy(xaSbxArithHeadP(form)) ? (wtot + (argc * argc)) : wtot);
    const lw2 = (lw + (ld * nth(2n, r)));
    if ((w2 > 131072n)) {
      return xaSbxMsgCost();
    } else if ((lw2 > 1500n)) {
      return xaSbxMsgCost();
    } else {
      return xaSbxDepthLoop(head(r), maxd, tot2, w2, lw2);
    }
  }
}

/** Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input. */
export function xaSbxDepthLoop(stk: unknown, maxd: unknown, tot: unknown, wtot: unknown, lw: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const form = head(top);
    const d = nth(1n, top);
    const ld = (nth(2n, top) + (al_truthy(xaSbxHeadIs(form, "lambda")) ? 1n : 0n));
    const inq = al_or(nth(3n, top), () => xaSbxHeadIs(form, "quote"));
    if ((d > maxd)) {
      return xaSbxMsgShape();
    } else if ((ld > 24n)) {
      return xaSbxMsgCost();
    } else {
      const r = xaSbxPushKids(form, (d + 1n), ld, inq, (al_truthy(inq) ? 4096n : 2048n), 0n, 0n, tail(stk));
      if (stringp(r)) {
        return xaSbxMsgShape();
      } else {
        return xaSbxStep(r, form, ld, tot, wtot, lw, maxd);
      }
    }
  }
}

/** Validate sandbox source shape and compile-cost limits before running macro expansion or codegen. */
export function xaSbxCheckDepth(forms: unknown): unknown {
  const r = xaSbxDepthLoop([[forms, 0n, 0n, null]], 256n, 0n, 0n, 0n);
  if (stringp(r)) {
    throw new Error(r);
  } else {
    return true;
  }
}

/**
 * Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
 * capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
 */
/** @caps !io */
export function xaJitCompileSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  switch (xaJitHostKind(symalist, null)) {
    case sym("air-a64"):
    {
      return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps);
    }
    case sym("air-x64"):
    {
      return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps);
    }
    default:
    {
      throw new Error("xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker");
    }
  }
}

/**
 * The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
 * and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
 * comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
 * cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
 */
// local
function xaJitSymSkip(symalist: unknown, lmask: unknown): unknown {
  if ((symalist === null)) {
    return null;
  } else {
    const nm = head(head(symalist));
    if ((stringp(nm) &&
      al_truthy((() => {
        const n = al_len(nm);
        return (al_bool((n >= 60n)) || al_bool((!((lmask & al_wrap((1n << (n & 63n)))) === 0n))));
      })()))) {
      return symalist;
    } else {
      return xaJitSymSkip(tail(symalist), lmask);
    }
  }
}

/**
 * Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
 * longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
 */
// local
function xaJitSymLenMask(names: unknown, mask: unknown): unknown {
  if ((names === null)) {
    return mask;
  } else if ((mask < 0n)) {
    return mask;
  } else {
    const n = al_len(head(names));
    return xaJitSymLenMask(tail(names), ((n < 60n) ? (mask | al_wrap((1n << (n & 63n)))) : -1n));
  }
}

/**
 * Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
 * what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
 * external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
 * is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
 * handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
 */
// local
function xaJitExtBind(symalist: unknown, need: unknown, lmask: unknown, tbl: unknown): unknown {
  const c = xaJitSymSkip(symalist, lmask);
  if ((c === null)) {
    return tbl;
  } else {
    const ent = head(c);
    const nm = head(ent);
    return xaJitExtBind(tail(c), need, lmask, (need.has(nm) ? mapPut(tbl, nm, tail(ent)) : tbl));
  }
}

/** The external table of a unit needing the host symbols in `need` (empty when it needs none). */
export function xaJitExtTable(symalist: unknown, need: unknown): unknown {
  if ((al_len(need) === 0n)) {
    return new Map();
  } else {
    return xaJitExtBind(symalist, need, xaJitSymLenMask(mapKeys(need), 0n), new Map());
  }
}

/**
 * `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
 * and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
 * code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
 * or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
 * backend entry's (`xa-compile-air-x64-to-jit`).
 */
export function xaJitX64Emit(uIrs: unknown, initIr: unknown, topIrs: unknown, udata: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const uN = xaBeX64JitNormIrs(uIrs, null);
  const initN = xaNormInsts(initIr);
  const topN = xaBeX64JitNormIrs(topIrs, null);
  const udataN = xaNormInsts(udata);
  const localLbls = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeX64JitCollectIrsLbls(uN, __th_1);
    const __th_3 = xaBeX64JitCollectLbls(initN, __th_2);
    const __th_4 = xaBeX64JitCollectIrsLbls(topN, __th_3);
    return xaBeX64JitCollectLbls(udataN, __th_4);
  })();
  const need = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeX64JitNeedIrs(uN, localLbls, __th_1);
    const __th_3 = xaBeX64JitNeedLbls(initN, localLbls, __th_2);
    const __th_4 = xaBeX64JitNeedIrs(topN, localLbls, __th_3);
    return xaBeX64JitNeedLbls(udataN, localLbls, __th_4);
  })();
  const extTbl = xaJitExtTable(symalist, need);
  const jc = [localLbls, extTbl, jitvbase];
  const sst0 = xaStreamNew(0n, extTbl);
  const r1 = xaBeX64JitStreamIrs(uN, jc, 0n, new Map(), null, sst0);
  const r2 = xaBeX64JitStreamIrs([initN], jc, nth(1n, r1), nth(2n, r1), nth(3n, r1), nth(0n, r1));
  const r3 = xaBeX64JitStreamIrs(topN, jc, nth(1n, r2), nth(2n, r2), nth(3n, r2), nth(0n, r2));
  const venRev = nth(3n, r3);
  const sst4 = ((venRev === null) ? nth(0n, r3) : xaStreamAddIr(reverse(venRev), jitvbase, nth(0n, r3)));
  return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, null), jitvbase);
}

/**
 * `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
 * AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
 * JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
 */
export function xaJitX64FromCmod(cmod0: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["jit", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const sb = al_bool((!(xaCmodSandboxP(cmod0) === null)));
  const lmod = (al_truthy(sb) ? xaAirOptVerifyHmod(true, hmod) : xaAirOptCompileHmod(null, hmod));
  const lfuncs = xaAirModFuncs(lmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0);
  const target = xaAirRaTargetX64();
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const upr = xaBeX64JitCompileIrs(
    head(fSp),
    fnLblMap,
    dataMap,
    cmod0b,
    sb,
    sb,
    al_bool((!al_truthy(sb))),
    target,
    null
  );
  const tpr = xaBeX64JitCompileIrs(tail(fSp), fnLblMap, dataMap, tail(upr), sb, sb, null, target, null);
  const ipr = xaBeX64JitInitProgramIr(tail(tpr), topFn, fnLblMap);
  return xaJitX64Emit(head(upr), tail(ipr), head(tpr), xaBuildUserData(head(ipr)), symalist, jitvbase);
}

/** x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`). */
/** @caps (!jit !io !try) */
export function xaJitX64Compile(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaJitX64FromCmod(head(xaBeX64JitFrontend(forms)), symalist, jitvbase);
}

/**
 * Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
 * `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
 * prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
 */
/** @caps (!jit !io !try) */
export function xaJitAlnFeMod(mforms: unknown): unknown {
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0 = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodSetO2(mod0a, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod1 = xaRstlLowerCmod(xaScanTopLoopPre(mforms, mod0));
  return xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), null);
}

/**
 * `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
 * the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
 * in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
 * hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
 */
export function xaJitAlnPrepFast(uforms: unknown, embed: unknown, pm: unknown): unknown {
  if (al_truthy(embed)) {
    return cons(xaModLocalizeGenPrivs(xaPrepFormsWith(uforms, true), pm), null);
  } else {
    const flags = xaFeScanFormsOpts(uforms, null);
    const forms = ((!(al_equal((flags & 1n), 0n))) ? xaNvlForms(uforms) : uforms);
    const hasmod = al_bool((!(al_equal((flags & 2n), 0n))));
    const modded = (al_truthy(hasmod) ? xaExpandModules(forms) : forms);
    const expanded0 = (al_truthy(hasmod) ? xaExpandMacros(modded) : ((!(al_equal((flags & 4n), 0n))) ? xaExpandMacrosBody(modded, 0n) : (al_truthy(xaTrNeedsP(modded)) ? xaExpandMacrosBody(modded, 0n) : (al_truthy(xaRefNeedsP(modded)) ? xaExpandMacrosBody(modded, 0n) : modded))));
    const expanded = xaModLocalizeGenPrivs(expanded0, pm);
    return cons(expanded, [uforms, expanded, pm]);
  }
}

/**
 * Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
 * check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
 * raises and sends the compile down the canonical order; returns t.
 */
export function xaJitAlnChkPrep(rchk: unknown): unknown {
  if ((rchk === null)) {
    return true;
  } else if (al_equal(xaModLocalizeGenPrivs(xaPrepFormsWith(nth(0n, rchk), null), nth(2n, rchk)), nth(1n, rchk))) {
    return true;
  } else {
    throw new Error("xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with");
  }
}

/**
 * Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
 * whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
 * runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
 * failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
 * and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
 */
export function xaJitAlnCanon(full: unknown, uforms: unknown, symalist: unknown, jitvbase: unknown, entry: unknown): unknown {
  const kept = xaJitAlnDemandShake(full, uforms, entry);
  if ((xaListLen(xaCmodXcmfunord(kept)) === xaListLen(xaCmodXcmfunord(full)))) {
    return xaJitX64FromCmod(kept, symalist, jitvbase);
  } else if (al_truthy(xaJitAlnFfiP(full))) {
    return xaJitX64FromCmod(full, symalist, jitvbase);
  } else if (al_eq(xaJitAlnDiag(full, symalist), sym("whole"))) {
    return xaJitX64FromCmod(full, symalist, jitvbase);
  } else {
    return xaJitX64FromCmod(kept, symalist, jitvbase);
  }
}

/**
 * Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
 * call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
 * init failure the shaken compile would skip, else `kept`.
 */
export function xaJitAlnDiag(full: unknown, symalist: unknown): unknown {
  const lr = xaAirLLowerModCmodOpts(full, xaAirPickTopFn(xaCmodXcmfuns(full), 0n), ["jit", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  if (al_truthy(xaJitAlnWholeP(hmod, symalist))) {
    return sym("whole");
  } else {
    return sym("kept");
  }
}

/**
 * `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
 * `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
 * and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
 * an FFI call) consed with whether every data item it produced builds at JIT init.
 */
export function xaJitAlnDiagChunk(defs: unknown, fnSigs: unknown, cbt: unknown, pureClo: unknown, topFn: unknown): unknown {
  if ((defs === null)) {
    return cons(new Map(), true);
  } else {
    const st0 = xaAirLMkSt(fnSigs, cbt, null, 0n);
    const st0a = xaAirLStSetOpts(st0, pureClo, null, null, topFn);
    const lr = xaAirLLowerDefsLoop(defs, st0a, null);
    if (al_truthy(xaAirErrP(lr))) {
      throw new Error(tail(lr));
    } else {
      return cons(xaJitAlnScanFns(head(tail(lr)), new Map()), xaJitAlnDataOkP(tail(tail(lr))));
    }
  }
}

/** Add every key of the `call.rt` target set `m` to `acc`. */
export function xaJitAlnNeedUnion(ks: unknown, m: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaJitAlnNeedUnion(tail(ks), m, mapPut(acc, head(ks), true));
  }
}

/**
 * `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
 * could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
 */
export function xaJitAlnDiagWholeP(rs: unknown, symalist: unknown, need: unknown): unknown {
  if ((rs === null)) {
    if ((al_len(need) === 0n)) {
      return null;
    } else {
      return al_bool((!(al_len(xaJitExtTable(symalist, need)) === al_len(need))));
    }
  } else if ((head(head(rs)) === null)) {
    return true;
  } else if ((!al_truthy(tail(head(rs))))) {
    return true;
  } else {
    return xaJitAlnDiagWholeP(tail(rs), symalist, xaJitAlnNeedUnion(mapKeys(head(head(rs))), head(head(rs)), need));
  }
}

/**
 * Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
 * analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
 * in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
 * threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
 * sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
 * fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
 */
export function xaJitAlnDiagPar(full: unknown, symalist: unknown): unknown {
  const op = xaAirLCmodParseOpts(["jit", true, null]);
  const pureClo = xaAirLCmodPureCloP(full, nth(1n, op));
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(full), 0n);
  const sr = xaAirLScanCmod(full, topFn, nth(2n, op));
  if (al_truthy(xaAirErrP(sr))) {
    throw new Error(tail(sr));
  } else {
    const fnSigs = nth(0n, tail(sr));
    const cbt = xaAirLCbDataTbl(xaFfiCollectCallbackMap(full));
    const ch = xaAirLptPartition(xaAirWeightDefsLoop(nth(1n, tail(sr)), null), 4n);
    const rs = (() => {
      // par-let
      const r0 = xaJitAlnDiagChunk(nth(0n, ch), fnSigs, cbt, pureClo, topFn);
      const r1 = xaJitAlnDiagChunk(nth(1n, ch), fnSigs, cbt, pureClo, topFn);
      const r2 = xaJitAlnDiagChunk(nth(2n, ch), fnSigs, cbt, pureClo, topFn);
      const r3 = xaJitAlnDiagChunk(nth(3n, ch), fnSigs, cbt, pureClo, topFn);
      return [r0, r1, r2, r3];
    })();
    if (al_truthy(xaJitAlnDiagWholeP(rs, symalist, new Map()))) {
      return sym("whole");
    } else {
      return sym("kept");
    }
  }
}

/**
 * Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
 * module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
 * to the canonical order); returns t.
 */
export function xaJitAlnChkUnique(mod: unknown): unknown {
  if (al_eq(xaCheckUniqueMod(mod), mod)) {
    return true;
  } else {
    throw new Error("xa-jit-aln: the uniqueness check changed its module");
  }
}

/**
 * `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
 * inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
 * `xa-jit-aln-par-min`).
 */
export function xaJitAlnCheckedCompile(rchk: unknown, mod1c: unknown, gchk: unknown, mod: unknown, symalist: unknown, jitvbase: unknown): unknown {
  if ((xaListLen(xaCmodXcmfunord(mod)) >= xaJitAlnParMin())) {
    const _c = (() => {
      // par-let
      const cr = xaJitAlnChkPrep(rchk);
      const cu = xaJitAlnChkUnique(mod1c);
      const cg = xaAirRunDeferredChk(gchk);
      return (al_truthy(cr) ? (al_truthy(cu) ? cg : null) : null);
    })();
    return xaJitX64FromCmod(mod, symalist, jitvbase);
  } else {
    // par-let
    const cr = xaJitAlnChkPrep(rchk);
    const cu = xaJitAlnChkUnique(mod1c);
    const cg = xaAirRunDeferredChk(gchk);
    const p = xaJitX64FromCmod(mod, symalist, jitvbase);
    return p;
  }
}

/**
 * Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
 * `acc` and capped near `lim`.
 */
export function xaJitAlnModWeight(names: unknown, funs: unknown, acc: unknown, lim: unknown): unknown {
  if (((names === null) || (acc >= lim))) {
    return acc;
  } else {
    const hit = xaSbGet(head(names), funs);
    return xaJitAlnModWeight(tail(names), funs, ((hit === null) ? acc : xaAirExprWeightLoop([nth(3n, tail(hit))], acc, lim)), lim);
  }
}

/**
 * True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
 * (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
 * when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
 * stay single-threaded.
 */
export function xaJitAlnOverlapWorthP(full: unknown, gchk: unknown): unknown {
  const w = xaJitAlnModWeight(xaCmodXcmfunord(full), xaCmodXcmfuns(full), 0n, 8192n);
  return (al_bool((w >= 8192n)) || (al_bool((!(gchk === null))) && al_bool((w >= 2048n))));
}

/**
 * Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
 * order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
 * prelude's reserved-name check, uniqueness, and the generic type checker handed back by
 * `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
 * lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
 * recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
 * package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
 */
/** @caps (!jit !io !try) */
export function xaJitAlnOverlap(uforms: unknown, embed: unknown, symalist: unknown, jitvbase: unknown, entry: unknown, pm: unknown): unknown {
  const pr = xaJitAlnPrepFast(uforms, embed, pm);
  const rchk = tail(pr);
  const mod1c = xaJitAlnFeMod(head(pr));
  const tr = xaInferTypesModCore(xaInferFixparams(xaShakeMod(mod1c, null)), true, true, true);
  const full = head(tr);
  const gchk = tail(tr);
  const kept = xaJitAlnDemandShake(full, uforms, entry);
  const nk = xaListLen(xaCmodXcmfunord(kept));
  if ((!(al_truthy(xaJitAlnOverlapWorthP(full, gchk))))) {
    const _r = xaJitAlnChkPrep(rchk);
    const _u = xaJitAlnChkUnique(mod1c);
    const _g = xaAirRunDeferredChk(gchk);
    return xaJitAlnCanon(full, uforms, symalist, jitvbase, entry);
  } else if ((nk === xaListLen(xaCmodXcmfunord(full)))) {
    return xaJitAlnCheckedCompile(rchk, mod1c, gchk, kept, symalist, jitvbase);
  } else if (al_truthy(xaJitAlnFfiP(full))) {
    return xaJitAlnCheckedCompile(rchk, mod1c, gchk, full, symalist, jitvbase);
  } else if ((nk >= xaJitAlnParMin())) {
    const d = (() => {
      // par-let
      const cr = xaJitAlnChkPrep(rchk);
      const cu = xaJitAlnChkUnique(mod1c);
      const cg = xaAirRunDeferredChk(gchk);
      const w = xaJitAlnDiagPar(full, symalist);
      return w;
    })();
    return xaJitX64FromCmod((al_eq(d, sym("whole")) ? full : kept), symalist, jitvbase);
  } else {
    const r = (() => {
      // par-let
      const cr = xaJitAlnChkPrep(rchk);
      const cu = xaJitAlnChkUnique(mod1c);
      const cg = xaAirRunDeferredChk(gchk);
      const w = xaJitAlnDiagPar(full, symalist);
      const p = xaJitX64FromCmod(kept, symalist, jitvbase);
      return cons(w, p);
    })();
    if (al_eq(head(r), sym("whole"))) {
      return xaJitX64FromCmod(full, symalist, jitvbase);
    } else {
      return tail(r);
    }
  }
}

/** Proper-list length >= 0, or -1 if improper (shared by direct host macro walker and module resolver). */
export function xaUmacFwLen(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaUmacFwLen(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`). */
export function xaUmacFwBindOne(p: unknown, lex: unknown): unknown {
  const s = (pairp(p) ? head(p) : p);
  if ((symbolp(s) && (!(s === null)))) {
    const sn = stringDowncase(al_str(s));
    if (al_equal(sn, "&rest")) {
      return lex;
    } else {
      return mapPut(lex, sn, true);
    }
  } else {
    return lex;
  }
}

/** Bind all parameter specs `ps` into lexical map `lex`. */
export function xaUmacFwBindPs(ps: unknown, lex: unknown): unknown {
  if ((ps === null)) {
    return lex;
  } else if (pairp(ps)) {
    return xaUmacFwBindPs(tail(ps), xaUmacFwBindOne(head(ps), lex));
  } else {
    return xaUmacFwBindOne(ps, lex);
  }
}

/** Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT). */
// local
function xaUmacFwPatLexL(stk: unknown, lex: unknown): unknown {
  if ((stk === null)) {
    return lex;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || al_eq(p, true) || numberp(p) || stringp(p))) {
      return xaUmacFwPatLexL(rem, lex);
    } else if (symbolp(p)) {
      const s = stringDowncase(al_str(p));
      return xaUmacFwPatLexL(rem, (al_equal(s, "_") ? lex : mapPut(lex, s, true)));
    } else if (pairp(p)) {
      const hd = head(p);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") ||
          al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit")))) {
        return xaUmacFwPatLexL(rem, lex);
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "record"))) {
        return null;
      } else if ((symbolp(hd) && al_equal(al_str(hd), ":") && (xaUmacFwLen(p, 0n) === 3n))) {
        return xaUmacFwPatLexL(cons(nth(1n, p), rem), lex);
      } else {
        return xaUmacFwPatLexL(xaModPushAny(tail(p), rem), lex);
      }
    } else {
      return xaUmacFwPatLexL(rem, lex);
    }
  }
}

/** Pattern lexical binder honoring `else` wildcard arm. */
export function xaUmacFwPatLex(pat: unknown, lex: unknown): unknown {
  if ((symbolp(pat) && al_equal(stringDowncase(al_str(pat)), "else"))) {
    return lex;
  } else {
    return xaUmacFwPatLexL([pat], lex);
  }
}

/** Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`. */
// local
function xaUmacFmrq(x: unknown, stk: unknown, mm: unknown): unknown {
  if (pairp(x)) {
    const a = head(x);
    if (pairp(a)) {
      return xaUmacFmrq(a, cons(tail(x), stk), mm);
    } else if ((symbolp(a) && (!(a === null)) && mm.has(stringDowncase(al_str(a))))) {
      return true;
    } else {
      return xaUmacFmrq(tail(x), stk, mm);
    }
  } else if ((symbolp(x) && (!(x === null)) && mm.has(stringDowncase(al_str(x))))) {
    return true;
  } else if ((stk === null)) {
    return null;
  } else {
    return xaUmacFmrq(head(stk), tail(stk), mm);
  }
}

/** Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`). */
// local
function xaUmacFmrPop(n: unknown, vs: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return cons(acc, vs);
  } else {
    return xaUmacFmrPop(al_wrap((n - 1n)), tail(vs), cons(head(vs), acc));
  }
}

/** Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`. */
// local
function xaUmacFmrXr(rxs: unknown, sc: unknown, wk: unknown): unknown {
  if ((rxs === null)) {
    return wk;
  } else {
    return xaUmacFmrXr(tail(rxs), sc, cons([0n, head(rxs), sc], wk));
  }
}

/** Queue forward expressions `xs` under scope `sc` onto `wk`. */
// local
function xaUmacFmrXs(xs: unknown, sc: unknown, wk: unknown): unknown {
  return xaUmacFmrXr(reverse(xs), sc, wk);
}

/** Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`. */
// local
function xaUmacFmrPr(rps: unknown, psc: unknown, wk: unknown): unknown {
  if ((rps === null)) {
    return wk;
  } else {
    const p = head(rps);
    return xaUmacFmrPr(tail(rps), psc, (
      (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))
        ? cons(
          [1n, head(p)],
          cons(
            [1n, nth(1n, p)],
            cons([0n, nth(2n, p), psc], cons([1n, tail(tail(tail(p)))], cons([4n], cons([4n], cons([4n], wk)))))
          )
        )
        : cons([1n, p], wk)
    ));
  }
}

/** Queue `let`/`let*`/`par-let` bindings and body for module-output resolution. */
// local
function xaUmacFmrBn(bs: unknown, osc: unknown, isstar: unknown, nsc: unknown, racc: unknown, nb: unknown, x: unknown, wk: unknown): unknown {
  if ((bs === null)) {
    return xaRevPrepend(
      racc,
      cons([2n, nb, null], xaUmacFmrXs(tail(tail(x)), nsc, cons([2n, xaUmacFwLen(x, 0n), null], wk)))
    );
  } else {
    const b = head(bs);
    if ((pairp(b) && (xaUmacFwLen(b, 0n) === 2n))) {
      return xaUmacFmrBn(tail(bs), osc, isstar, xaUmacFwBindOne(head(b), nsc), cons(
        [2n, 2n, null],
        cons([0n, nth(1n, b), (al_truthy(isstar) ? nsc : osc)], cons([1n, head(b)], racc))
      ), al_wrap((nb + 1n)), x, wk);
    } else {
      return xaUmacFmrBn(tail(bs), osc, isstar, xaUmacFwBindOne(b, nsc), cons([1n, b], racc), al_wrap((nb + 1n)), x, wk);
    }
  }
}

/** Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat. */
// local
function xaUmacFmrClr(rcls: unknown, sc: unknown, mode: unknown, wk: unknown): unknown {
  if ((rcls === null)) {
    return wk;
  } else {
    const cl = head(rcls);
    if ((xaUmacFwLen(cl, 0n) < 1n)) {
      return xaUmacFmrClr(tail(rcls), sc, mode, cons([1n, cl], wk));
    } else if ((mode === 0n)) {
      return xaUmacFmrClr(tail(rcls), sc, mode, cons([5n, cl, sc], wk));
    } else if ((mode === 1n)) {
      return xaUmacFmrClr(tail(rcls), sc, mode, cons([1n, head(cl)], xaUmacFmrXs(tail(cl), sc, cons([2n, xaUmacFwLen(cl, 0n), null], wk))));
    } else if (((mode === 3n) &&
      pairp(head(cl)) &&
      symbolp(head(head(cl))) &&
      (!(head(head(cl)) === null)) &&
      al_equal(stringDowncase(al_str(head(head(cl)))), ":after") &&
      pairp(tail(head(cl))))) {
      return xaUmacFmrClr(tail(rcls), sc, mode, cons(
        [1n, head(head(cl))],
        cons(
          [0n, nth(1n, head(cl)), sc],
          cons(
            [1n, tail(tail(head(cl)))],
            cons([4n], cons([4n], xaUmacFmrXs(tail(cl), sc, cons([2n, xaUmacFwLen(cl, 0n), null], wk))))
          )
        )
      ));
    } else {
      const nsc = xaUmacFwPatLex(head(cl), sc);
      if ((nsc === null)) {
        return null;
      } else {
        return xaUmacFmrClr(tail(rcls), sc, mode, cons([1n, head(cl)], xaUmacFmrXs(tail(cl), nsc, cons([2n, xaUmacFwLen(cl, 0n), null], wk))));
      }
    }
  }
}

/** Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct. */
// local
function xaUmacFmrForm(x: unknown, hn: unknown, sc: unknown, wk: unknown): unknown {
  if ((al_truthy(xaStrIn(
      hn,
      "quote",
      "__xa_vec_lit",
      "unquote",
      "unquote-splicing",
      "struct",
      "defstruct",
      "data",
      "type",
      "trait",
      "impl",
      "defmacro",
      "module",
      "import",
      "export",
      "export-c",
      "extern-c",
      "law",
      "bidi-law",
      "verify-theorem"
    )) ||
    ((stringFind(hn, "__xa_", 0n) === 0n) && (stringFind(hn, "meta", 0n) >= 0n)))) {
    return cons([1n, x], wk);
  } else if (al_equal(hn, "quasiquote")) {
    if ((xaUmacFwLen(x, 0n) === 2n)) {
      return cons([1n, head(x)], cons([3n, nth(1n, x), 0n, sc], cons([2n, 2n, null], wk)));
    } else {
      return cons([1n, x], wk);
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
    if (((xaUmacFwLen(x, 0n) < 2n) || (xaUmacFwLen(nth(1n, x), 0n) < 0n))) {
      return cons([1n, x], wk);
    } else {
      return xaUmacFmrBn(nth(1n, x), sc, al_equal(hn, "let*"), sc, [[1n, head(x)]], 0n, x, wk);
    }
  } else if (al_equal(hn, "lambda")) {
    if ((xaUmacFwLen(x, 0n) < 2n)) {
      return cons([1n, x], wk);
    } else {
      const ps = nth(1n, x);
      const psc = xaUmacFwBindPs(ps, sc);
      const aft = tail(tail(x));
      const hasr = (pairp(aft) && (symbolp(head(aft)) && (al_equal(al_str(head(aft)), "->") && pairp(tail(aft)))));
      const tl = xaUmacFmrXs((al_truthy(hasr) ? tail(tail(aft)) : aft), psc, cons([2n, xaUmacFwLen(x, 0n), null], wk));
      const tl2 = (al_truthy(hasr) ? cons([1n, head(aft)], cons([1n, nth(1n, aft)], tl)) : tl);
      return cons(
        [1n, head(x)],
        (
          (xaUmacFwLen(ps, 0n) < 0n)
            ? cons([1n, ps], tl2)
            : xaUmacFmrPr(reverse(ps), psc, cons([2n, xaUmacFwLen(ps, 0n), null], tl2))
        )
      );
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if ((xaUmacFwLen(x, 0n) >= 3n)) {
      return cons(
        [1n, head(x)],
        cons(
          [1n, nth(1n, x)],
          cons(
            [0n, nth(2n, x), sc],
            xaUmacFmrXs(tail(tail(tail(x))), xaUmacFwBindPs(nth(1n, x), sc), cons([2n, xaUmacFwLen(x, 0n), null], wk))
          )
        )
      );
    } else {
      return cons([1n, x], wk);
    }
  } else if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    return null;
  } else if (al_equal(hn, "cond")) {
    const w1 = xaUmacFmrClr(reverse(tail(x)), sc, 0n, cons([2n, xaUmacFwLen(x, 0n), null], wk));
    if ((w1 === null)) {
      return null;
    } else {
      return cons([1n, head(x)], w1);
    }
  } else if ((al_equal(hn, "case") || al_equal(hn, "match"))) {
    if ((xaUmacFwLen(x, 0n) >= 2n)) {
      const w1 = xaUmacFmrClr(reverse(tail(tail(x))), sc, (al_equal(hn, "case") ? 1n : 2n), cons([2n, xaUmacFwLen(x, 0n), null], wk));
      if ((w1 === null)) {
        return null;
      } else {
        return cons([1n, head(x)], cons([0n, nth(1n, x), sc], w1));
      }
    } else {
      return cons([1n, x], wk);
    }
  } else if (al_equal(hn, "recv-match")) {
    const w1 = xaUmacFmrClr(reverse(tail(x)), sc, 3n, cons([2n, xaUmacFwLen(x, 0n), null], wk));
    if ((w1 === null)) {
      return null;
    } else {
      return cons([1n, head(x)], w1);
    }
  } else if (al_truthy(xaStrIn(
    hn,
    "if",
    "and",
    "or",
    "progn",
    "values",
    "with-arena",
    "catch-return",
    "return-val",
    "future",
    "->>",
    "__xa_while",
    "__xa_setq"
  ))) {
    return cons([6n, x, sc], wk);
  } else {
    return cons([5n, x, sc], wk);
  }
}

/** Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback. */
// local
function xaUmacFmrRun(wk: unknown, vs: unknown, mm: unknown): unknown {
  if ((wk === null)) {
    return cons(true, head(vs));
  } else {
    const it = head(wk);
    const rem = tail(wk);
    const k = head(it);
    if ((k === 0n)) {
      const x = nth(1n, it);
      const sc = nth(2n, it);
      if (symbolp(x)) {
        const res = (
          (x === null)
            ? x
            : (() => {
              const nm = stringDowncase(al_str(x));
              if (sc.has(nm)) {
                return x;
              } else {
                const q = (mm.get(nm) ?? null);
                if ((q === null)) {
                  return x;
                } else {
                  return q;
                }
              }
            })()
        );
        return xaUmacFmrRun(rem, cons(res, vs), mm);
      } else if (((pairp(x) === null) || (xaUmacFwLen(x, 0n) < 0n))) {
        return xaUmacFmrRun(rem, cons(x, vs), mm);
      } else if (((head(x) === null) || (symbolp(head(x)) === null))) {
        return xaUmacFmrRun(cons([5n, x, sc], rem), vs, mm);
      } else {
        const nw = xaUmacFmrForm(x, stringDowncase(al_str(head(x))), sc, rem);
        if ((nw === null)) {
          return null;
        } else {
          return xaUmacFmrRun(nw, vs, mm);
        }
      }
    } else if ((k === 1n)) {
      return xaUmacFmrRun(rem, cons(nth(1n, it), vs), mm);
    } else if ((k === 2n)) {
      return xaUmacFmrRun(rem, xaUmacFmrPop(nth(1n, it), vs, nth(2n, it)), mm);
    } else if ((k === 3n)) {
      const q = nth(1n, it);
      const d = nth(2n, it);
      const sc = nth(3n, it);
      if ((pairp(q) === null)) {
        return xaUmacFmrRun(rem, cons(q, vs), mm);
      } else {
        const hd = head(q);
        const hn = ((symbolp(hd) && (!(hd === null))) ? stringDowncase(al_str(hd)) : "");
        const one = (pairp(tail(q)) && al_bool((tail(tail(q)) === null)));
        if ((al_truthy(one) && (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")))) {
          return xaUmacFmrRun(cons(
            [1n, hd],
            cons(
              ((d === 0n) ? [0n, nth(1n, q), sc] : [3n, nth(1n, q), al_wrap((d - 1n)), sc]),
              cons([2n, 2n, null], rem)
            )
          ), vs, mm);
        } else if ((al_truthy(one) && al_equal(hn, "quasiquote"))) {
          return xaUmacFmrRun(cons([1n, hd], cons([3n, nth(1n, q), al_wrap((d + 1n)), sc], cons([2n, 2n, null], rem))), vs, mm);
        } else {
          return xaUmacFmrRun(cons([3n, hd, d, sc], cons([3n, tail(q), d, sc], cons([4n], rem))), vs, mm);
        }
      }
    } else if ((k === 4n)) {
      return xaUmacFmrRun(rem, cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))), mm);
    } else if ((k === 5n)) {
      return xaUmacFmrRun(xaUmacFmrXs(nth(1n, it), nth(2n, it), cons([2n, xaUmacFwLen(nth(1n, it), 0n), null], rem)), vs, mm);
    } else {
      return xaUmacFmrRun(cons(
        [1n, head(nth(1n, it))],
        xaUmacFmrXs(tail(nth(1n, it)), nth(2n, it), cons([2n, xaUmacFwLen(nth(1n, it), 0n), null], rem))
      ), vs, mm);
    }
  }
}

/**
 * Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
 * returns `(t . ex2)` or `nil` on fallback.
 */
export function xaUmacFmrOut(ex: unknown, hn: unknown, lex: unknown, ctx: unknown): unknown {
  const m = (lex.get(0n) ?? null);
  if (((!(m === null)) && al_equal(m, ((al_at(ctx, 3n)).get(hn) ?? null)))) {
    const mm = ((al_at(ctx, 5n)).get(m) ?? null);
    if (((!(mm === null)) && al_truthy(xaUmacFmrq(ex, null, mm)))) {
      return xaUmacFmrRun([[0n, ex, lex]], null, mm);
    } else {
      return cons(true, ex);
    }
  } else {
    return cons(true, ex);
  }
}

/** Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`. */
export function xaFevPlenLim(xs: unknown, acc: unknown, lim: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if ((lim <= 0n)) {
    return -2n;
  } else if ((!pairp(xs))) {
    return -1n;
  } else {
    return xaFevPlenLim(tail(xs), al_wrap((acc + 1n)), al_wrap((lim - 1n)));
  }
}

/** Return proper-list length of `xs` (>= 0), or -1 if improper. */
export function xaFevPlen(xs: unknown, acc: unknown): unknown {
  return xaFevPlenLim(xs, acc, 200000n);
}

/** Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`. */
// local
function xaFevSafeNth(i: unknown, xs: unknown, fuel: unknown, mem: unknown): unknown {
  if (((fuel <= 0n) || (i < 0n) || (!pairp(xs)))) {
    return null;
  } else if ((i === 0n)) {
    return [true, head(xs), al_wrap((fuel - 1n)), mem];
  } else {
    return xaFevSafeNth(al_wrap((i - 1n)), tail(xs), al_wrap((fuel - 1n)), mem);
  }
}

/** Prepend reversed proper lists `rev-lists` onto `tail` in order. */
// local
function xaFevAppendRev(revLists: unknown, tail_2: unknown): unknown {
  if ((revLists === null)) {
    return tail_2;
  } else {
    return xaFevAppendRev(tail(revLists), xaAppendFast(head(revLists), tail_2));
  }
}

/**
 * Tail-recursive safe `append` charging fuel and allocation bytes per copied element and requiring EVERY argument
 * (including the last) to be a proper list; returns `(list t val rem-fuel rem-mem)` or `nil`.
 */
// local
function xaFevSafeAppendLoop(args: unknown, revLists: unknown, fuel: unknown, mem: unknown): unknown {
  if ((args === null)) {
    return [true, xaFevAppendRev(revLists, null), fuel, mem];
  } else {
    const pl = xaFevPlenLim(head(args), 0n, fuel);
    if ((pl < 0n)) {
      return null;
    } else {
      const f1 = al_wrap((fuel - al_wrap((pl + 1n))));
      if ((tail(args) === null)) {
        if ((f1 <= 0n)) {
          return null;
        } else {
          return [true, xaFevAppendRev(revLists, head(args)), f1, mem];
        }
      } else {
        const m1 = al_wrap((mem - al_wrap((pl * 32n))));
        if (((f1 <= 0n) || (m1 <= 0n))) {
          return null;
        } else {
          return xaFevSafeAppendLoop(tail(args), cons(head(args), revLists), f1, m1);
        }
      }
    }
  }
}

/** Safe `cat`/`string-append` over string arguments capped at 65,536 bytes and charged against both `fuel` and `mem`. */
// local
function xaFevSafeCat(args: unknown, tot: unknown, revAcc: unknown, fuel: unknown, mem: unknown): unknown {
  if ((args === null)) {
    const f1 = al_wrap((fuel - al_wrap((1n + (tot >> 4n)))));
    const m1 = al_wrap((mem - al_wrap((tot + 32n))));
    if (((f1 <= 0n) || (m1 <= 0n))) {
      return null;
    } else {
      return [true, xaJoinRev(revAcc), f1, m1];
    }
  } else if ((!stringp(head(args)))) {
    return null;
  } else {
    const nt = al_wrap((tot + al_len(head(args))));
    if ((nt > 65536n)) {
      return null;
    } else {
      return xaFevSafeCat(tail(args), nt, cons(head(args), revAcc), fuel, mem);
    }
  }
}

/** Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`. */
export function xaFevSafeEqual(stk: unknown, fuel: unknown): unknown {
  if ((fuel <= 0n)) {
    return null;
  } else if ((stk === null)) {
    return [true, true, fuel];
  } else {
    const a = head(head(stk));
    const b = tail(head(stk));
    const rem = tail(stk);
    const f1 = al_wrap((fuel - 1n));
    if (al_eq(a, b)) {
      return xaFevSafeEqual(rem, f1);
    } else if ((pairp(a) && pairp(b))) {
      return xaFevSafeEqual(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), f1);
    } else if ((pairp(a) || pairp(b) || vecp(a) || vecp(b))) {
      if ((vecp(a) && vecp(b))) {
        return null;
      } else {
        return [true, null, f1];
      }
    } else if (al_equal(a, b)) {
      return xaFevSafeEqual(rem, f1);
    } else {
      return [true, null, f1];
    }
  }
}

/** Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1. */
// local
function xaFevTreeOk(stk: unknown, lim: unknown): unknown {
  if ((lim <= 0n)) {
    return -1n;
  } else if ((stk === null)) {
    return lim;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      return xaFevTreeOk(cons(head(x), cons(tail(x), rem)), al_wrap((lim - 1n)));
    } else if (vecp(x)) {
      return -1n;
    } else {
      return xaFevTreeOk(rem, al_wrap((lim - 1n)));
    }
  }
}

/** Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`. */
export function xaFevSafeMember(x: unknown, xs: unknown, fuel: unknown): unknown {
  if ((fuel <= 0n)) {
    return null;
  } else if ((xs === null)) {
    return [true, null, fuel];
  } else if ((!pairp(xs))) {
    return null;
  } else {
    const eqr = xaFevSafeEqual([cons(x, head(xs))], fuel);
    if ((eqr === null)) {
      return null;
    } else if (al_truthy(nth(1n, eqr))) {
      return [true, xs, nth(2n, eqr)];
    } else {
      return xaFevSafeMember(x, tail(xs), nth(2n, eqr));
    }
  }
}

/** Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`. */
// local
function xaFevSafeAssoc(k: unknown, xs: unknown, fuel: unknown, mem: unknown): unknown {
  if ((fuel <= 0n)) {
    return null;
  } else if ((xs === null)) {
    return [true, null, fuel, mem];
  } else if (((!pairp(xs)) || (!pairp(head(xs))))) {
    return null;
  } else {
    const eqr = xaFevSafeEqual([cons(k, head(head(xs)))], fuel);
    if ((eqr === null)) {
      return null;
    } else if (al_truthy(nth(1n, eqr))) {
      return [true, head(xs), nth(2n, eqr), mem];
    } else {
      return xaFevSafeAssoc(k, tail(xs), nth(2n, eqr), mem);
    }
  }
}

/** Drop `n` leading pairs from `xs` for `__xam_drop`. */
// local
function xaFevDrop(n: unknown, xs: unknown): unknown {
  if (((n <= 0n) || (xs === null) || (!pairp(xs)))) {
    return xs;
  } else {
    return xaFevDrop(al_wrap((n - 1n)), tail(xs));
  }
}

/** True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range). */
// local
function xaFevFixp(x: unknown): unknown {
  return (numberp(x) ? ((!f64p(x)) ? xaFixnumFits(x) : null) : null);
}

/** Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0. */
// local
function xaFevBiNum(hn: unknown, args: unknown, fuel: unknown, mem: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const a = head(args);
    const b = nth(1n, args);
    if ((al_truthy(xaFevFixp(a)) && al_truthy(xaFevFixp(b)))) {
      if ((al_equal(hn, "fx+") || al_equal(hn, "+"))) {
        const r = (a + b);
        if (al_truthy(xaFixnumFits(r))) {
          return [true, r, fuel, mem];
        } else {
          return null;
        }
      } else if ((al_equal(hn, "fx-") || al_equal(hn, "-"))) {
        const r = (a - b);
        if (al_truthy(xaFixnumFits(r))) {
          return [true, r, fuel, mem];
        } else {
          return null;
        }
      } else if ((al_equal(hn, "fx*") || al_equal(hn, "*"))) {
        if (((a >= -100000000n) && (a <= 100000000n) && (b >= -100000000n) && (b <= 100000000n))) {
          return [true, al_wrap((a * b)), fuel, mem];
        } else {
          return null;
        }
      } else if (al_equal(hn, "fx/")) {
        if ((b === 0n)) {
          return null;
        } else {
          return [true, al_wrap(al_div(a, b)), fuel, mem];
        }
      } else if (al_equal(hn, "/")) {
        if ((b === 0n)) {
          return null;
        } else {
          const r = al_div(a, b);
          if (al_truthy(xaFixnumFits(r))) {
            return [true, r, fuel, mem];
          } else {
            return null;
          }
        }
      } else if ((al_equal(hn, "fxmod") || al_equal(hn, "mod"))) {
        if ((b === 0n)) {
          return null;
        } else {
          return [true, al_mod(a, b), fuel, mem];
        }
      } else if ((al_equal(hn, "fx=") || al_equal(hn, "="))) {
        return [true, al_bool((a === b)), fuel, mem];
      } else if ((al_equal(hn, "fx<") || al_equal(hn, "<"))) {
        return [true, al_bool((a < b)), fuel, mem];
      } else if ((al_equal(hn, "fx>") || al_equal(hn, ">"))) {
        return [true, al_bool((a > b)), fuel, mem];
      } else if ((al_equal(hn, "fx<=") || al_equal(hn, "<="))) {
        return [true, al_bool((a <= b)), fuel, mem];
      } else if ((al_equal(hn, "fx>=") || al_equal(hn, ">="))) {
        return [true, al_bool((a >= b)), fuel, mem];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly. */
// local
function xaFevBiStr(hn: unknown, args: unknown, n: unknown, fuel: unknown, mem: unknown): unknown {
  if (al_equal(hn, "str")) {
    if (((n === 1n) &&
      al_truthy((() => {
        const a = head(args);
        return (al_bool((a === null)) || (al_eq(a, true) || (symbolp(a) || (stringp(a) || numberp(a)))));
      })()))) {
      const s = al_str(head(args));
      const m1 = al_wrap((mem - al_wrap((al_len(s) + 32n))));
      if ((m1 <= 0n)) {
        return null;
      } else {
        return [true, s, fuel, m1];
      }
    } else {
      return null;
    }
  } else if ((al_equal(hn, "sym") || al_equal(hn, "string-to-symbol"))) {
    if (((n === 1n) &&
      stringp(head(args)) &&
      (al_len(head(args)) > 0n) &&
      (al_len(head(args)) <= 4096n))) {
      const m1 = al_wrap((mem - al_wrap((al_len(head(args)) + 32n))));
      if ((m1 <= 0n)) {
        return null;
      } else {
        return [true, stringToSymbol(head(args)), fuel, m1];
      }
    } else if ((al_equal(hn, "sym") && (n === 1n) && symbolp(head(args)))) {
      return [true, head(args), fuel, mem];
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-downcase")) {
    if (((n === 1n) && stringp(head(args)))) {
      const ln = al_len(head(args));
      const f1 = al_wrap((fuel - al_wrap((1n + (ln >> 4n)))));
      const m1 = al_wrap((mem - al_wrap((ln + 32n))));
      if (((f1 <= 0n) || (m1 <= 0n))) {
        return null;
      } else {
        return [true, stringDowncase(head(args)), f1, m1];
      }
    } else {
      return null;
    }
  } else if ((al_equal(hn, "cat") || al_equal(hn, "string-append"))) {
    return xaFevSafeCat(args, 0n, null, fuel, mem);
  } else if ((al_equal(hn, "len") || al_equal(hn, "length") || al_equal(hn, "string-length"))) {
    if ((n === 1n)) {
      const a = head(args);
      if (stringp(a)) {
        return [true, al_len(a), fuel, mem];
      } else if (((!(al_equal(hn, "string-length"))) && vecp(a))) {
        return [true, al_len(a), fuel, mem];
      } else if (((!(al_equal(hn, "string-length"))) && ((a === null) || pairp(a)))) {
        const pl = xaFevPlenLim(a, 0n, fuel);
        if ((pl >= 0n)) {
          return [true, pl, al_wrap((fuel - al_wrap((pl + 1n)))), mem];
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((al_equal(hn, "sub") || al_equal(hn, "substring"))) {
    if (((n === 3n) &&
      stringp(head(args)) &&
      al_truthy(xaFevFixp(nth(1n, args))) &&
      al_truthy(xaFevFixp(nth(2n, args))))) {
      const s = head(args);
      const i = nth(1n, args);
      const j = nth(2n, args);
      if (((i >= 0n) && (i <= j) && (j <= al_len(s)))) {
        const m1 = al_wrap((mem - al_wrap((al_wrap((j - i)) + 32n))));
        if ((m1 <= 0n)) {
          return null;
        } else {
          return [true, al_sub(s, i, j), fuel, m1];
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-find")) {
    if (((n === 3n) &&
      stringp(head(args)) &&
      stringp(nth(1n, args)) &&
      al_truthy(xaFevFixp(nth(2n, args))))) {
      const s = head(args);
      const i = nth(2n, args);
      if (((i >= 0n) && (i <= al_len(s)))) {
        return [true, stringFind(s, nth(1n, args), i), fuel, mem];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-eq-at")) {
    if (((n === 3n) &&
      stringp(head(args)) &&
      al_truthy(xaFevFixp(nth(1n, args))) &&
      stringp(nth(2n, args)) &&
      (nth(1n, args) >= 0n))) {
      return [true, stringEqAt(head(args), nth(1n, args), nth(2n, args)), fuel, mem];
    } else {
      return null;
    }
  } else if ((al_equal(hn, "char-code-at") || al_equal(hn, "byte") || al_equal(hn, "at"))) {
    if (((n === 2n) && al_truthy(xaFevFixp(nth(1n, args))))) {
      const a = head(args);
      const i = nth(1n, args);
      if ((stringp(a) && (i >= 0n) && (i < al_len(a)))) {
        return [true, al_at(a, i), fuel, mem];
      } else if ((al_equal(hn, "at") && vecp(a) && (i >= 0n) && (i < al_len(a)))) {
        return [true, al_vec_ref(a, i), fuel, mem];
      } else if ((al_equal(hn, "at") && pairp(a))) {
        return xaFevSafeNth(i, a, fuel, mem);
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_equal(hn, "format-sexp")) {
    if ((n === 1n)) {
      const cap = ((fuel < 8192n) ? fuel : 8192n);
      const rem = xaFevTreeOk([head(args)], cap);
      if ((rem < 0n)) {
        return null;
      } else {
        const fs = formatSexp(head(args));
        const m1 = al_wrap((mem - al_wrap((al_len(fs) + 32n))));
        if ((m1 <= 0n)) {
          return null;
        } else {
          return [true, fs, al_wrap((fuel - al_wrap((cap - rem)))), m1];
        }
      }
    } else {
      return null;
    }
  } else {
    return xaFevBiNum(hn, args, fuel, mem);
  }
}

/**
 * Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
 * `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
 */
export function xaFevApplyBi(hn: unknown, args: unknown, fuel: unknown, mem: unknown): unknown {
  const n = xaFevPlenLim(args, 0n, fuel);
  if ((n < 0n)) {
    return null;
  } else {
    const f1 = al_wrap((fuel - al_wrap((n + 1n))));
    if (((f1 <= 0n) || (mem <= 0n))) {
      return null;
    } else if (al_equal(hn, "cons")) {
      if (((n === 2n) && (mem > 32n))) {
        return [true, cons(head(args), nth(1n, args)), f1, al_wrap((mem - 32n))];
      } else {
        return null;
      }
    } else if (al_equal(hn, "car")) {
      if (((n === 1n) && pairp(head(args)))) {
        return [true, head(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "cdr")) {
      if (((n === 1n) && pairp(head(args)))) {
        return [true, tail(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "caar")) {
      if (((n === 1n) && pairp(head(args)) && pairp(head(head(args))))) {
        return [true, head(head(head(args))), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "cadr")) {
      if (((n === 1n) && pairp(head(args)) && pairp(tail(head(args))))) {
        return [true, head(tail(head(args))), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "cdar")) {
      if (((n === 1n) && pairp(head(args)) && pairp(head(head(args))))) {
        return [true, tail(head(head(args))), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "cddr")) {
      if (((n === 1n) && pairp(head(args)) && pairp(tail(head(args))))) {
        return [true, tail(tail(head(args))), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "list")) {
      const m1 = al_wrap((mem - al_wrap((n * 32n))));
      if ((m1 <= 0n)) {
        return null;
      } else {
        return [true, args, f1, m1];
      }
    } else if (al_equal(hn, "append")) {
      return xaFevSafeAppendLoop(args, null, f1, mem);
    } else if (al_equal(hn, "reverse")) {
      if ((n === 1n)) {
        const pl = xaFevPlenLim(head(args), 0n, f1);
        if ((pl < 0n)) {
          return null;
        } else {
          const m1 = al_wrap((mem - al_wrap((pl * 32n))));
          if ((m1 <= 0n)) {
            return null;
          } else {
            return [true, reverse(head(args)), al_wrap((f1 - al_wrap((pl + 1n)))), m1];
          }
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "nth")) {
      if (((n === 2n) && al_truthy(xaFevFixp(head(args))))) {
        return xaFevSafeNth(head(args), nth(1n, args), f1, mem);
      } else {
        return null;
      }
    } else if ((al_equal(hn, "null") || al_equal(hn, "not"))) {
      if ((n === 1n)) {
        return [true, al_bool((head(args) === null)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "pairp")) {
      if ((n === 1n)) {
        return [true, pairp(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "symbolp")) {
      if ((n === 1n)) {
        return [true, symbolp(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "stringp")) {
      if ((n === 1n)) {
        return [true, stringp(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "numberp")) {
      if ((n === 1n)) {
        return [true, numberp(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "f64p")) {
      if ((n === 1n)) {
        return [true, f64p(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "vecp")) {
      if ((n === 1n)) {
        return [true, vecp(head(args)), f1, mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "eq")) {
      if ((n === 2n)) {
        const a = head(args);
        const b = nth(1n, args);
        if (al_eq(a, b)) {
          return [true, true, f1, mem];
        } else if (((stringp(a) && stringp(b)) ||
          (f64p(a) && f64p(b)) ||
          (numberp(a) && numberp(b) && (!al_truthy(xaFevFixp(a))) && (!al_truthy(xaFevFixp(b)))))) {
          return null;
        } else {
          return [true, null, f1, mem];
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "equal")) {
      if ((n === 2n)) {
        const r = xaFevSafeEqual([cons(head(args), nth(1n, args))], f1);
        if ((r === null)) {
          return null;
        } else {
          return [true, nth(1n, r), nth(2n, r), mem];
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "member")) {
      if ((n === 2n)) {
        const r = xaFevSafeMember(head(args), nth(1n, args), f1);
        if ((r === null)) {
          return null;
        } else {
          return [true, nth(1n, r), nth(2n, r), mem];
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "assoc")) {
      if ((n === 2n)) {
        return xaFevSafeAssoc(head(args), nth(1n, args), f1, mem);
      } else {
        return null;
      }
    } else if (al_equal(hn, "__xam_mg")) {
      if (((n === 2n) &&
        numberp(head(args)) &&
        (!f64p(head(args))) &&
        stringp(nth(1n, args)) &&
        (al_len(nth(1n, args)) <= 1024n))) {
        const res = stringToSymbol(("__mg_" + (al_str(head(args)) + ("_" + nth(1n, args)))));
        const m1 = al_wrap((mem - 64n));
        if ((m1 <= 0n)) {
          return null;
        } else {
          return [true, res, f1, m1];
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "__xam_spl")) {
      if ((n === 1n)) {
        const pl = xaFevPlenLim(head(args), 0n, f1);
        if ((pl >= 0n)) {
          return [true, head(args), al_wrap((f1 - al_wrap((pl + 1n)))), mem];
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "xa-std-proper-list-p")) {
      if ((n === 1n)) {
        const pl = xaFevPlenLim(head(args), 0n, f1);
        if ((pl >= 0n)) {
          return [true, true, al_wrap((f1 - al_wrap((pl + 1n)))), mem];
        } else if ((pl === -1n)) {
          return [true, null, f1, mem];
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "__xam_len")) {
      if (((n === 2n) && al_truthy(xaFevFixp(nth(1n, args))))) {
        const pl = xaFevPlenLim(head(args), 0n, f1);
        if ((pl >= 0n)) {
          return [true, al_wrap((nth(1n, args) + pl)), al_wrap((f1 - al_wrap((pl + 1n)))), mem];
        } else if ((pl === -1n)) {
          return [true, -1n, f1, mem];
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "__xam_drop")) {
      if (((n === 2n) && al_truthy(xaFevFixp(head(args))) && (head(args) >= 0n) && (head(args) < f1))) {
        return [true, xaFevDrop(head(args), nth(1n, args)), al_wrap((f1 - head(args))), mem];
      } else {
        return null;
      }
    } else if (al_equal(hn, "error")) {
      return null;
    } else {
      return xaFevBiStr(hn, args, n, f1, mem);
    }
  }
}

/** Insert a list of gensym name strings into map `am`. */
export function xaUmacFwIdsPut(ids: unknown, am: unknown): unknown {
  if ((ids === null)) {
    return am;
  } else {
    return xaUmacFwIdsPut(tail(ids), mapPut(am, head(ids), true));
  }
}

/** Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely). */
// local
function xaUmacFwMgAdd(x: unknown, am: unknown): unknown {
  if (symbolp(x)) {
    const s = stringDowncase(al_str(x));
    if (((al_len(s) >= 7n) &&
      al_truthy(stringEqAt(s, 0n, "__mg_")) &&
      (xaUmacParseMgIdLoop(s, 5n, al_len(s), 0n) >= 0n))) {
      return mapPut(am, s, true);
    } else {
      return am;
    }
  } else {
    return am;
  }
}

/** Collect all `__mg_<id>_*` symbols across AST worklist into map `am`. */
export function xaUmacFwMgc(x: unknown, rem: unknown, am: unknown): unknown {
  if (pairp(x)) {
    const a = head(x);
    if ((pairp(a) || vecp(a))) {
      return xaUmacFwMgc(a, cons(tail(x), rem), am);
    } else {
      return xaUmacFwMgc(tail(x), rem, xaUmacFwMgAdd(a, am));
    }
  } else if (vecp(x)) {
    const r2 = xaUmacPushVec(x, 0n, al_len(x), rem);
    if ((r2 === null)) {
      return am;
    } else {
      return xaUmacFwMgc(head(r2), tail(r2), am);
    }
  } else if ((rem === null)) {
    return xaUmacFwMgAdd(x, am);
  } else {
    return xaUmacFwMgc(head(rem), tail(rem), xaUmacFwMgAdd(x, am));
  }
}

/**
 * Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
 * returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
 */
// local
function xaUmacFwDerivedBud(s: unknown, am: unknown, i: unknown, n: unknown, bud: unknown): unknown {
  if ((bud <= 0n)) {
    return null;
  } else if ((i >= n)) {
    return cons(null, bud);
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return al_bool((!(((c >= 48n) && (c <= 57n)) || ((c >= 97n) && (c <= 122n)) || ((c >= 65n) && (c <= 90n)))));
  })())) {
    const b1 = al_wrap((bud - al_wrap((i + 1n))));
    if ((b1 <= 0n)) {
      return null;
    } else if (am.has(al_sub(s, 0n, i))) {
      return cons(true, b1);
    } else {
      return xaUmacFwDerivedBud(s, am, al_wrap((i + 1n)), n, b1);
    }
  } else {
    return xaUmacFwDerivedBud(s, am, al_wrap((i + 1n)), n, al_wrap((bud - 1n)));
  }
}

/** True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output. */
// local
function xaUmacFwOkBiP(sh: unknown): unknown {
  return (
    (al_len(sh) > 7n)
      ? (
        al_truthy(stringEqAt(sh, 0n, "__xa_b_"))
          ? (() => {
            const bn = al_sub(sh, 7n, al_len(sh));
            return (
              al_bool((stringFind(bn, "|", 0n) < 0n)) &&
              al_bool((stringFind(
                "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
                ("|" + (bn + "|")),
                0n
              ) >= 0n))
            );
          })()
          : null
      )
      : null
  );
}

/** Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`. */
// local
function xaUmacFwSymInP(stk: unknown, target: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (al_equal(stringDowncase(al_str(x)), target)) {
        return true;
      } else {
        return xaUmacFwSymInP(rem, target);
      }
    } else if (pairp(x)) {
      return xaUmacFwSymInP(cons(head(x), cons(tail(x), rem)), target);
    } else if (vecp(x)) {
      return xaUmacFwSymInP(xaUmacPushVec(x, 0n, al_len(x), rem), target);
    } else {
      return xaUmacFwSymInP(rem, target);
    }
  }
}

/**
 * Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
 * sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
 */
export function xaUmacFwArgOkP(stk: unknown, remN: unknown, maxD: unknown): unknown {
  if ((remN <= 0n)) {
    return null;
  } else if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const x = head(it);
    const d = tail(it);
    const rem = tail(stk);
    if ((d > maxD)) {
      return null;
    } else if (pairp(x)) {
      return xaUmacFwArgOkP(cons(cons(head(x), al_wrap((d + 1n))), cons(cons(tail(x), d), rem)), al_wrap((remN - 1n)), maxD);
    } else if (vecp(x)) {
      return null;
    } else if ((symbolp(x) && (al_len(al_str(x)) > 4096n))) {
      return null;
    } else if ((stringp(x) && (al_len(x) > 4096n))) {
      return null;
    } else {
      return xaUmacFwArgOkP(rem, al_wrap((remN - 1n)), maxD);
    }
  }
}

/**
 * Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
 * serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
 */
export function xaUmacFchkOutL(stk: unknown, args: unknown, mid: unknown, am: unknown, hn: unknown, ctx: unknown, gm: unknown, bud: unknown): unknown {
  if ((bud <= 0n)) {
    return null;
  } else if ((stk === null)) {
    return cons(gm, bud);
  } else {
    const it = head(stk);
    const x = head(it);
    const d = tail(it);
    const rem = tail(stk);
    const b1 = al_wrap((bud - 1n));
    if ((d > 256n)) {
      return null;
    } else if (symbolp(x)) {
      const s = stringDowncase(al_str(x));
      const sn = al_len(s);
      if ((sn > 4096n)) {
        return null;
      } else if (((sn >= 5n) &&
        (al_truthy(stringEqAt(s, 0n, "__xa_")) ||
          ((sn >= 6n) && al_truthy(stringEqAt(s, 0n, "__xam_")))))) {
        return null;
      } else if (al_truthy((() => {
        const pm = ((al_at(ctx, 2n)).get(s) ?? null);
        return (
          al_bool((!(pm === null))) &&
          (
            al_bool((!(al_equal(pm, ((al_at(ctx, 3n)).get(hn) ?? null))))) &&
            al_bool((xaUmacFwSymInP([args], s) === null))
          )
        );
      })())) {
        return null;
      } else if (((sn >= 7n) && al_truthy(stringEqAt(s, 0n, "__mg_")))) {
        const id = xaUmacParseMgIdLoop(s, 5n, sn, 0n);
        if ((id < 0n)) {
          return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1);
        } else if (al_equal(id, mid)) {
          return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, mapPut(gm, s, mid), b1);
        } else {
          const am2 = (
            numberp(am)
              ? xaUmacFwIdsPut(((al_at(ctx, 4n)).get(hn) ?? null), xaUmacFwMgc(args, null, new Map()))
              : am
          );
          if (am2.has(s)) {
            return xaUmacFchkOutL(rem, args, mid, am2, hn, ctx, gm, b1);
          } else {
            const dr = xaUmacFwDerivedBud(s, am2, 7n, sn, al_wrap((b1 - sn)));
            if (((!(dr === null)) &&
              al_truthy(head(dr)) &&
              al_truthy((() => {
                const ow = (gm.get(s) ?? null);
                return (al_bool((ow === null)) || al_equal(ow, mid));
              })()))) {
              return xaUmacFchkOutL(rem, args, mid, am2, hn, ctx, mapPut(gm, s, mid), tail(dr));
            } else {
              return null;
            }
          }
        }
      } else {
        return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1);
      }
    } else if (pairp(x)) {
      if ((symbolp(head(x)) &&
        al_truthy((() => {
          const sh = stringDowncase(al_str(head(x)));
          return (al_equal(sh, "__xa_vec_lit") ? true : xaUmacFwOkBiP(sh));
        })()))) {
        return xaUmacFchkOutL(cons(cons(tail(x), al_wrap((d + 1n))), rem), args, mid, am, hn, ctx, gm, b1);
      } else {
        return xaUmacFchkOutL(cons(cons(head(x), al_wrap((d + 1n))), cons(cons(tail(x), d), rem)), args, mid, am, hn, ctx, gm, b1);
      }
    } else if (vecp(x)) {
      return null;
    } else if (((x === null) || numberp(x) || f64p(x) || stringp(x))) {
      return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1);
    } else {
      return null;
    }
  }
}

/** Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string). */
/** @unique acc: !map, -> !map */
export function xaUmacCmapSyms(ks: unknown, acc: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return acc;
  } else {
    return xaUmacCmapSyms(tail(ks), mapPut(acc, stringToSymbol(head(ks)), head(ks)));
  }
}

/** Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`. */
// local
/** @unique csym: !map */
function xaUmacSymsInWalk(forms: unknown, cmap: unknown, dups: unknown, x: unknown, stk: unknown, csym: ReadonlyMap<unknown, unknown>, out: unknown): unknown {
  if (pairp(x)) {
    const hd = head(x);
    const tl = tail(x);
    if (pairp(hd)) {
      return xaUmacSymsInWalk(forms, cmap, dups, hd, ((tl === null) ? stk : cons(tl, stk)), csym, out);
    } else if ((symbolp(hd) && (!(hd === null)))) {
      const r0 = (csym.get(hd) ?? null);
      if (al_eq(r0, 0n)) {
        if ((!(tl === null))) {
          return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, out);
        } else if (pairp(stk)) {
          return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, out);
        } else {
          return xaUmacSymsInNext(forms, cmap, dups, csym, out);
        }
      } else if ((!(r0 === null))) {
        const o1 = cons(r0, out);
        if ((!(tl === null))) {
          return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, o1);
        } else if (pairp(stk)) {
          return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, o1);
        } else {
          return xaUmacSymsInNext(forms, cmap, dups, csym, o1);
        }
      } else {
        const s = al_str(hd);
        const up = xaStrHasUpperP(s, 0n, al_len(s));
        const low = (al_truthy(up) ? stringDowncase(s) : s);
        const hit = (al_truthy(up) ? xaSbHasP(low, cmap) : null);
        const o1 = (al_truthy(hit) ? cons(low, out) : out);
        const c1: ReadonlyMap<unknown, unknown> = mapPut(csym, hd, (al_truthy(hit) ? low : 0n)); // !unique
        if ((!(tl === null))) {
          return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, c1, o1);
        } else if (pairp(stk)) {
          return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), c1, o1);
        } else {
          return xaUmacSymsInNext(forms, cmap, dups, c1, o1);
        }
      }
    } else if (vecp(hd)) {
      return xaUmacSymsInWalk(forms, cmap, dups, ((tl === null) ? null : tl), xaUmacPushVec(hd, 0n, al_len(hd), stk), csym, out);
    } else if ((!(tl === null))) {
      return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, out);
    } else if (pairp(stk)) {
      return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, out);
    } else {
      return xaUmacSymsInNext(forms, cmap, dups, csym, out);
    }
  } else if ((symbolp(x) && (!(x === null)))) {
    const r0 = (csym.get(x) ?? null);
    if (al_eq(r0, 0n)) {
      if (pairp(stk)) {
        return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, out);
      } else {
        return xaUmacSymsInNext(forms, cmap, dups, csym, out);
      }
    } else if ((!(r0 === null))) {
      if (pairp(stk)) {
        return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, cons(r0, out));
      } else {
        return xaUmacSymsInNext(forms, cmap, dups, csym, cons(r0, out));
      }
    } else {
      const s = al_str(x);
      const up = xaStrHasUpperP(s, 0n, al_len(s));
      const low = (al_truthy(up) ? stringDowncase(s) : s);
      const hit = (al_truthy(up) ? xaSbHasP(low, cmap) : null);
      const o1 = (al_truthy(hit) ? cons(low, out) : out);
      const c1: ReadonlyMap<unknown, unknown> = mapPut(csym, x, (al_truthy(hit) ? low : 0n)); // !unique
      if (pairp(stk)) {
        return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), c1, o1);
      } else {
        return xaUmacSymsInNext(forms, cmap, dups, c1, o1);
      }
    }
  } else if (vecp(x)) {
    const s1 = xaUmacPushVec(x, 0n, al_len(x), stk);
    if (pairp(s1)) {
      return xaUmacSymsInWalk(forms, cmap, dups, head(s1), tail(s1), csym, out);
    } else {
      return xaUmacSymsInNext(forms, cmap, dups, csym, out);
    }
  } else if (pairp(stk)) {
    return xaUmacSymsInWalk(forms, cmap, dups, head(stk), tail(stk), csym, out);
  } else {
    return xaUmacSymsInNext(forms, cmap, dups, csym, out);
  }
}

/** Advance fused non-candidate symbol scan to the next non-prunable top-level form. */
/** @unique csym: !map */
export function xaUmacSymsInNext(forms: unknown, cmap: unknown, dups: unknown, csym: ReadonlyMap<unknown, unknown>, out: unknown): unknown {
  if ((forms === null)) {
    return out;
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacIsPrunableCandP(f, cmap, dups))) {
      return xaUmacSymsInNext(tail(forms), cmap, dups, csym, out);
    } else {
      return xaUmacSymsInWalk(tail(forms), cmap, dups, f, null, csym, out);
    }
  }
}

