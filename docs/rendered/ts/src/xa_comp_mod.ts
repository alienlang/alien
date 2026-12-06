// [Alien pure view (ts) | 1114 fns, 0 structs | 123 effectful]
// effects: sys-exec=2, xa-jit-call=3, io=5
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

/** Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), and slot 9 (`mt-opts`). */
export function xaCflagsWithTc(cflags: unknown, noTc: unknown, strictTc: unknown): unknown {
  const pend = xaNthSafe(7n, cflags);
  const mt = xaNthSafe(9n, cflags);
  if (((noTc === null) && (strictTc === null))) {
    return cflags;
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

/** Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8. */
export function xaCflagsWithMt(cflags: unknown, mtOpts: unknown): unknown {
  if ((mtOpts === null)) {
    return cflags;
  } else {
    return [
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
    ];
  }
}

/** Compute and cache per-function return-value counts in `cflags` once when `--trace` is active. */
export function xaTraceCacheRetcounts(mod: unknown): unknown {
  if ((xaCmodTraceFn(mod) === null)) {
    return mod;
  } else {
    const cf = xaCmodCflags(mod);
    return xaCmodSetCflags(
      mod,
      xaCflagsWithTc([
        nth(0n, cf),
        nth(1n, cf),
        nth(2n, cf),
        nth(3n, cf),
        xaTraceRetcounts(mod),
        xaNthSafe(5n, cf),
        null,
        xaNthSafe(7n, cf)
      ], xaNthSafe(6n, cf), xaNthSafe(8n, cf))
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
    const fs = f64ToStr(qv);
    return [maxs, al_wrap((w + 2n)), ((al_len(fs) === 0n) ? mod : tail(xaCmodInternStr(fs, mod)))];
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
    const lbl = xaInitQenvLbl("xstr_", (al_at(qenv, 1n)).get(s), al_at(qenv, 3n));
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
      const lbl = xaInitQenvLbl("xbig_", (al_at(qenv, 2n)).get(al_str(qv)), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (stringp(qv)) {
    return xaInitEmitStrBuf(qv, dst, qenv, acc);
  } else if (symbolp(qv)) {
    const low = stringDowncase(al_str(qv));
    if (al_equal(low, "t")) {
      return cons([16n, dst, "rt_val_t"], acc);
    } else {
      const lbl = xaInitQenvLbl("xsym_", (al_at(qenv, 0n)).get(low), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (f64p(qv)) {
    const a1 = cons([9n, "rt_b_f64"], xaInitEmitStrBuf(f64ToStr(qv), 7n, qenv, acc));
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
 * An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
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
    return cons(ctx, xaEmit(xaCgStrInto(f64ToStr(qv), 7n, mod), call("rt_b_f64")));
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

/** Determine the list of externally visible exported function names (explicit exports, or all non-private functions). */
export function xaExportNamesFor(mod: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  if ((al_bool((exps === null)) === null)) {
    return xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, null), null);
  } else {
    return xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  }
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
 * xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
 */
export function xaCheckJitExportUniq(mod: unknown): unknown {
  const _ok = xaJitExportUniqLoop(xaExportNamesFor(mod), xaCmodUtbl(mod));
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

/** Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`. */
export function xaParseLamBtblFid(lbl: unknown, objpfx: unknown): unknown {
  const pl = al_len(objpfx);
  const n = al_len(lbl);
  if (((n >= al_wrap((pl + 12n))) &&
    ((pl === 0n) || al_truthy(stringEqAt(lbl, 0n, objpfx))) &&
    al_truthy(stringEqAt(lbl, pl, "xclo_lam_f")))) {
    return xaParseUintUntil(lbl, al_wrap((pl + 10n)), n, 95n, 0n, null);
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
        const bucket = table.get(key);
        const canon = xaAirPoolQwordsFind(words, bucket);
        if ((canon === null)) {
          return xaAirPoolRawDataLoop(rest, mapPut(table, key, cons(cons(words, nm), bucket)), aliases, xaAirPoolQwordsCopy(body, rest, acc1));
        } else {
          return xaAirPoolRawDataLoop(rest, table, mapPut(aliases, canon, cons(lab, aliases.get(canon))), cons(f, acc));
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
    const more = (al_eq(head(f), 0n) ? aliases.get(head(tail(f))) : null);
    return xaAirPoolRawDataAliases(tail(xs), aliases, xaRevPrepend(more, cons(f, acc)));
  }
}

/** Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations. */
export function xaAirPoolRawData(xs: unknown): unknown {
  const r = xaAirPoolRawDataLoop(reverse(xs), new Map(), new Map(), null);
  const aliases = head(r);
  if ((al_len(aliases) === 0n)) {
    return reverse(xs);
  } else {
    return xaAirPoolRawDataAliases(tail(r), aliases, null);
  }
}

/** Assemble user data, optionally pooling native AOT runtime constants before relocation layout. */
export function xaBuildUserDataOpts(mod: unknown, poolP: unknown): unknown {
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
  const expnames = xaExportNamesFor(mod);
  const __th_1 = d10;
  const __th_2 = xaEmitDataExportsBody(expnames, mod, __th_1);
  const __th_3 = xaEmitExportsBtblTermOnto(__th_2);
  const __th_4 = xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_3);
  const __th_5 = xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_4);
  const __th_6 = xaEmitExportsTermOnto(__th_5);
  const __th_7 = xaEmitDataProfTable(mod, __th_6);
  return reverse(__th_7);
}

/** Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool. */
export function xaBuildUserData(mod: unknown): unknown {
  return xaBuildUserDataOpts(mod, null);
}

/** Select pooling only for native AOT finalization; code and labels have all been collected at this point. */
export function xaBuildUserDataPooled(mod: unknown): unknown {
  return xaBuildUserDataOpts(mod, true);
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
        return xaParAddEventDefs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc));
      } else {
        return xaParAddEventDefs(tail(evts), tbl, acc);
      }
    } else {
      return xaParAddEventDefs(tail(evts), tbl, acc);
    }
  }
}

/** Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer. */
export function xaParPackCacc(cacc: unknown, revIdx: unknown, pkFwd: unknown, relsFwd: unknown): unknown {
  if ((cacc === null)) {
    return [revIdx, [...pkFwd], relsFwd];
  } else {
    const el = head(cacc);
    if (pairp(el)) {
      return xaParPackCacc(tail(cacc), al_wrap((revIdx + 1n)), cons(0n, pkFwd), cons(cons(revIdx, el), relsFwd));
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
 * Classify a pair head for pre-interning: 1 for `quote`, 2 for `case`, else 0 (symbols are interned lowercased,
 * so comparing the head symbol with `eq` matches the downcased-name test without building strings).
 */
export function xaParPreinternHead(hd: unknown): unknown {
  if (al_eq(hd, sym("quote"))) {
    return 1n;
  } else if (al_eq(hd, sym("case"))) {
    return 2n;
  } else {
    return 0n;
  }
}

/** Pre-intern one node; descend into its left child without consing it onto the traversal stack. */
export function xaParPreinternNode(cur: unknown, rem: unknown, mod: unknown): unknown {
  if (stringp(cur)) {
    return xaParPreinternLoop(rem, tail(xaCmodInternStr(cur, mod)));
  } else if (numberp(cur)) {
    if (al_truthy(xaFixnumFits(cur))) {
      return xaParPreinternLoop(rem, mod);
    } else {
      return xaParPreinternLoop(rem, tail(xaCmodInternBig(al_str(cur), mod)));
    }
  } else if (pairp(cur)) {
    const hd = head(cur);
    const tl = tail(cur);
    const name = xaParPreinternHead(hd);
    if ((name === 1n)) {
      return xaParPreinternLoop(rem, (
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
      ));
    } else if (((name === 2n) && pairp(tl))) {
      const pr = xaParPreinternCaseCls(tail(tl), mod, cons(head(tl), rem));
      return xaParPreinternLoop(tail(pr), head(pr));
    } else {
      return xaParPreinternNode(hd, cons(tl, rem), mod);
    }
  } else if (vecp(cur)) {
    return xaParPreinternLoop(xaParPushVec(cur, (al_len(cur) - 1n), rem), mod);
  } else {
    return xaParPreinternLoop(rem, mod);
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
    return xaParMergeChunksRange(resVec, al_wrap((idx + 1n)), endIdx, mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keepVecP);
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

/** Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external. */
export function xaXaoTextRel5(opc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextLoop(rem, (pos + 5n), tbl, cons(xaPk1U32(opc, 0n), chs), defs, cons(cons((pos + 1n), lbl), rels));
  } else {
    return xaXaoTextLoop(rem, (pos + 5n), tbl, xaEncRel5Raw(opc, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations. */
export function xaXaoTextJcc(cc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextJccExt(cc, lbl, pos, rem, tbl, chs, defs, rels);
  } else {
    return xaXaoTextLoop(rem, (pos + 6n), tbl, xaEncJccRaw(cc, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry. */
export function xaXaoTextJccExt(cc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  const ccnum = xaCcCode(cc);
  const opc2 = (128n + ccnum);
  const pk = xaPk2U32(15n, opc2, 0n);
  return xaXaoTextLoop(rem, (pos + 6n), tbl, cons(pk, chs), defs, cons(cons((pos + 2n), lbl), rels));
}

/** Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external. */
export function xaXaoTextRipop(opc: unknown, r: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextRipopExt(opc, r, lbl, pos, rem, tbl, chs, defs, rels);
  } else {
    return xaXaoTextLoop(rem, (pos + 7n), tbl, xaEncRipopRaw(opc, r, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry. */
export function xaXaoTextRipopExt(opc: unknown, r: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(r), 0n, 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 5n);
  const pk = xaPk3U32(rex, opc, mrm, 0n);
  return xaXaoTextLoop(rem, (pos + 7n), tbl, cons(pk, chs), defs, cons(cons((pos + 3n), lbl), rels));
}

/** Encode an 8/9-byte RIP-relative `movdqu` (op 180) in XAO `.text`, emitting a relocation when `lbl` is external. */
export function xaXaoTextMovdquXrip(xmm: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  const sz = ((xaRegHi(xaChkReg16(xmm, "movdqu-xrip")) === 1n) ? 9n : 8n);
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextLoop(rem, (pos + sz), tbl, xaEncMovdquXripExt(xmm, chs), defs, cons(cons((pos + (sz - 4n)), lbl), rels));
  } else {
    return xaXaoTextLoop(rem, (pos + sz), tbl, xaEncMovdquXripRaw(xmm, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations. */
export function xaXaoTextLoop(insts: unknown, pos: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((insts === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rels)];
  } else {
    const ins = head(insts);
    const rem = tail(insts);
    const op = head(ins);
    if (al_equal(op, 0n)) {
      return xaXaoTextLbl(nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 7n)) {
      return xaXaoTextRel5(233n, nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 9n)) {
      return xaXaoTextRel5(232n, nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 5n)) {
      return xaXaoTextJcc(nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 15n)) {
      return xaXaoTextRipop(141n, nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 16n)) {
      return xaXaoTextRipop(139n, nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 17n)) {
      return xaXaoTextRipop(137n, nth(2n, ins), nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 180n)) {
      return xaXaoTextMovdquXrip(nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else {
      const sz = xaInstSize(ins, pos);
      const nchs = xaEncInstRaw(ins, pos, tbl, chs);
      return xaXaoTextLoop(rem, (pos + sz), tbl, nchs, defs, rels);
    }
  }
}

/** Record a string-named label's `.text` byte offset into the XAO symbol-definition list. */
export function xaXaoTextLbl(lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if (stringp(lbl)) {
    return xaXaoTextLoop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels);
  } else {
    return xaXaoTextLoop(rem, pos, tbl, chs, defs, rels);
  }
}

/** Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations. */
export function xaXaoEncTextChs(codeinsts: unknown): unknown {
  const rel = xaRelaxCodeChunk(codeinsts, 0n, 0n, null);
  const tbl = nth(1n, rel);
  const rcode = nth(2n, rel);
  return xaXaoTextLoop(rcode, 0n, tbl, null, null, null);
}

/** Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects. */
export function xaXaoEncText(codeinsts: unknown): unknown {
  const r = xaXaoEncTextChs(codeinsts);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects. */
export function xaXaoEncTextBin(codeinsts: unknown): unknown {
  const r = xaXaoEncTextChs(codeinsts);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/** Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations. */
export function xaXaoDataLoop(insts: unknown, pos: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((insts === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rels)];
  } else {
    const ins = head(insts);
    const rem = tail(insts);
    const op = head(ins);
    if (al_equal(op, 0n)) {
      return xaXaoDataLbl(nth(1n, ins), pos, rem, chs, defs, rels);
    } else if (al_equal(op, 47n)) {
      return xaXaoDataLoop(rem, (pos + 8n), cons(-8n, chs), defs, cons(cons(pos, nth(1n, ins)), rels));
    } else {
      const sz = xaInstSize(ins, pos);
      const nchs = xaEncInstRaw(ins, pos, null, chs);
      return xaXaoDataLoop(rem, (pos + sz), nchs, defs, rels);
    }
  }
}

/** Record a string-named label's data-section byte offset into the XAO symbol-definition list. */
export function xaXaoDataLbl(lbl: unknown, pos: unknown, rem: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if (stringp(lbl)) {
    return xaXaoDataLoop(rem, pos, chs, cons(cons(lbl, pos), defs), rels);
  } else {
    return xaXaoDataLoop(rem, pos, chs, defs, rels);
  }
}

/** Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations. */
export function xaXaoEncDataChs(datainsts: unknown): unknown {
  const dnorm = xaNormInsts(datainsts);
  return xaXaoDataLoop(dnorm, 0n, null, null, null);
}

/** Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects. */
export function xaXaoEncData(datainsts: unknown): unknown {
  const r = xaXaoEncDataChs(datainsts);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects. */
export function xaXaoEncDataBin(datainsts: unknown): unknown {
  const r = xaXaoEncDataChs(datainsts);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/**
 * XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
 * (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
 */
export function xaXaoEscRep(c: unknown): unknown {
  if (al_equal(c, 92n)) {
    return "\\\\";
  } else if (al_equal(c, 32n)) {
    return "\\s";
  } else if (al_equal(c, 9n)) {
    return "\\t";
  } else if (al_equal(c, 10n)) {
    return "\\n";
  } else if (al_equal(c, 13n)) {
    return "\\r";
  } else {
    return null;
  }
}

/** Iteratively escape whitespace/backslash characters in an XAO1 symbol token. */
export function xaXaoEscLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaJoinRev(cons(al_sub(s, start, n), acc));
  } else {
    const r = xaXaoEscRep(al_at(s, i));
    if ((r === null)) {
      return xaXaoEscLoop(s, (i + 1n), n, start, acc);
    } else {
      return xaXaoEscLoop(s, (i + 1n), n, (i + 1n), cons(r, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`). */
export function xaXaoEsc(s: unknown): unknown {
  if (al_equal(al_len(s), 0n)) {
    return "\\e";
  } else {
    return xaXaoEscLoop(s, 0n, al_len(s), 0n, null);
  }
}

/** Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines. */
export function xaXaoFmtDefs(tag: unknown, defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const ln = xaCat5(tag, " ", xaXaoEsc(head(d)), " ", (al_str(tail(d)) + "\n"));
    return xaXaoFmtDefs(tag, tail(defs), cons(ln, acc));
  }
}

/** Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines. */
export function xaXaoFmtRels(tag: unknown, rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return acc;
  } else {
    const r = head(rels);
    const ln = xaCat5(tag, " ", al_str(head(r)), " ", (xaXaoEsc(tail(r)) + "\n"));
    return xaXaoFmtRels(tag, tail(rels), cons(ln, acc));
  }
}

/** Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines. */
export function xaXaoFmtExports(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const p1 = xaCat4("EXPORT ", xaXaoEsc(fname), " ", xaXaoEsc(clbl));
    const p2 = xaCat5(" ", xaXaoEsc(elbl), " ", al_str(arity), "\n");
    return xaXaoFmtExports(tail(names), mod, cons((p1 + p2), acc));
  }
}

/** Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs. */
export function xaXaoExtractUserTextEnd(defs: unknown, lbl: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return cons(null, reverse(acc));
  } else {
    const d = head(defs);
    if (al_equal(head(d), lbl)) {
      return cons(tail(d), xaRevPrepend(acc, tail(defs)));
    } else {
      return xaXaoExtractUserTextEnd(tail(defs), lbl, cons(d, acc));
    }
  }
}

/** Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`). */
export function xaXaoFmtBtblFuns(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const ln = xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n");
    return xaXaoFmtBtblFuns(tail(names), mod, cons(ln, acc));
  }
}

/** Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions. */
export function xaXaoFmtBtblLams(items: unknown, mod: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
      if ((fid === null)) {
        return xaXaoFmtBtblLams(tail(items), mod, acc);
      } else {
        const elbl = xaObjSym("xen_", fid, mod);
        const ln = xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n");
        return xaXaoFmtBtblLams(tail(items), mod, cons(ln, acc));
      }
    } else {
      return xaXaoFmtBtblLams(tail(items), mod, acc);
    }
  }
}

/** Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded. */
export function xaXaoFmtUserTextEnd(ute: unknown, acc: unknown): unknown {
  if ((ute === null)) {
    return acc;
  } else {
    return cons(xaCat3("USER_TEXT_END ", al_str(ute), "\n"), acc);
  }
}

/** Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata. */
export function xaXaoPuMask(pu: unknown, idx: unknown, acc: unknown): unknown {
  if ((pu === null)) {
    return acc;
  } else {
    const nacc = (((idx < 60n) && (!(head(pu) === null))) ? (acc | al_wrap((1n << (idx & 63n)))) : acc);
    return xaXaoPuMask(tail(pu), (idx + 1n), nacc);
  }
}

/** Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters. */
export function xaXaoFmtUniqExports(names: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const uhit = (
      (utbl === null)
        ? null
        : (() => {
          const h1 = xaSbGet(fname, utbl);
          if ((h1 === null)) {
            return xaSbGet(stringDowncase(fname), utbl);
          } else {
            return h1;
          }
        })()
    );
    if (((uhit === null) || (tail(uhit) === null))) {
      return xaXaoFmtUniqExports(tail(names), utbl, acc);
    } else {
      const umask = xaXaoPuMask(head(tail(uhit)), 0n, 0n);
      if ((umask > 0n)) {
        const ln = xaCat5("UNIQ_EXPORT ", xaXaoEsc(stringDowncase(fname)), " ", al_str(umask), "\n");
        return xaXaoFmtUniqExports(tail(names), utbl, cons(ln, acc));
      } else {
        return xaXaoFmtUniqExports(tail(names), utbl, acc);
      }
    }
  }
}

/** Insertion-sort helper placing a `(key . val)` pair in lexicographical key order. */
export function xaXaoInsPairLoop<V>(p: [string, V], xs: XaCompStrAlist<V>, revpfx: XaCompStrAlist<V>): XaCompStrAlist<V> {
  if (((xs === null) || (xaStrCmp(head(p), head(head(xs))) <= 0n))) {
    return xaRevPrepend(revpfx, cons(p, xs));
  } else {
    return xaXaoInsPairLoop(p, tail(xs), cons(head(xs), revpfx));
  }
}

/** Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible. */
export function xaXaoSortPairs<V>(xs: XaCompStrAlist<V>, acc: XaCompStrAlist<V>): XaCompStrAlist<V> {
  if ((xs === null)) {
    return acc;
  } else {
    return xaXaoSortPairs(tail(xs), xaXaoInsPairLoop(head(xs), acc, null));
  }
}

/** Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map. */
export function xaXaoCollectCheckedUniq(ks: unknown, globs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (((al_len(k) >= 6n) && al_equal(al_sub(k, 0n, 5n), " ?xu "))) {
      const vhit = xaSbGet(k, globs);
      const umask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(umask) && (umask > 0n))) {
        return xaXaoCollectCheckedUniq(tail(ks), globs, cons(cons(al_sub(k, 5n, al_len(k)), umask), acc));
      } else {
        return xaXaoCollectCheckedUniq(tail(ks), globs, acc);
      }
    } else {
      return xaXaoCollectCheckedUniq(tail(ks), globs, acc);
    }
  }
}

/** Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines. */
export function xaXaoEmitUniqChecked(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    const ln = xaCat5("UNIQ_CHECKED ", xaXaoEsc(head(p)), " ", al_str(tail(p)), "\n");
    return xaXaoEmitUniqChecked(tail(pairs), cons(ln, acc));
  }
}

/** Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs. */
export function xaXaoFmtUniqChecked(mod: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return acc;
  } else {
    const pairs = xaXaoCollectCheckedUniq(mapKeys(globs), globs, null);
    if ((pairs === null)) {
      return acc;
    } else {
      return xaXaoEmitUniqChecked(xaXaoSortPairs(pairs, null), acc);
    }
  }
}

/** Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask. */
export function xaXaoFmtCapExports(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const low = stringDowncase(fname);
    const globs = xaCmodXcmglobs(mod);
    const xhit = ((globs === null) ? null : xaSbGet((" ?xf " + low), globs));
    const xmask = ((xhit === null) ? 0n : tail(xhit));
    const fchit = xaSbGet(fname, xaCmodFncaps(mod));
    const dcaps = (((fchit === null) || (tail(fchit) === null)) ? null : head(tail(fchit)));
    const cmask = (xmask | xaCapsToMask(dcaps));
    if ((cmask > 0n)) {
      const ln = xaCat5("CAP_EXPORT ", xaXaoEsc(low), " ", al_str(cmask), "\n");
      return xaXaoFmtCapExports(tail(names), mod, cons(ln, acc));
    } else {
      return xaXaoFmtCapExports(tail(names), mod, acc);
    }
  }
}

/** Collect `?xc <name>` and `?xcok <name>` (setting bit 65536 for compiler-verified effect-poly/typed closure args) into a map. */
export function xaXaoCollectCheckedCapsMap(ks: unknown, globs: unknown, mp: unknown): unknown {
  if ((ks === null)) {
    return mp;
  } else {
    const k = head(ks);
    if (((al_len(k) >= 6n) && al_equal(al_sub(k, 0n, 5n), " ?xc "))) {
      const vhit = xaSbGet(k, globs);
      const cmask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(cmask) && (cmask > 0n))) {
        const nm = al_sub(k, 5n, al_len(k));
        const prev = mp.get(nm);
        const nv = ((prev === null) ? cmask : (prev | cmask));
        return xaXaoCollectCheckedCapsMap(tail(ks), globs, mapPut(mp, nm, nv));
      } else {
        return xaXaoCollectCheckedCapsMap(tail(ks), globs, mp);
      }
    } else if (((al_len(k) >= 8n) && al_equal(al_sub(k, 0n, 7n), " ?xcok "))) {
      const vhit = xaSbGet(k, globs);
      const cmask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(cmask) && (cmask > 0n))) {
        const nm = al_sub(k, 7n, al_len(k));
        const prev = mp.get(nm);
        const nv = (65536n | ((prev === null) ? cmask : (prev | cmask)));
        return xaXaoCollectCheckedCapsMap(tail(ks), globs, mapPut(mp, nm, nv));
      } else {
        return xaXaoCollectCheckedCapsMap(tail(ks), globs, mp);
      }
    } else {
      return xaXaoCollectCheckedCapsMap(tail(ks), globs, mp);
    }
  }
}

/** Convert a checked-cap map back into `(name . mask)` pairs for `XAO1` serialization. */
export function xaXaoMapToPairs(ks: unknown, mp: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xaXaoMapToPairs(tail(ks), mp, cons(cons(k, mp.get(k)), acc));
  }
}

/** Collect `?xc <name>` and `?xcok <name>` cross-module capability masks into `(name . mask)` pairs. */
export function xaXaoCollectCheckedCaps(ks: unknown, globs: unknown, acc: unknown): unknown {
  const mp = xaXaoCollectCheckedCapsMap(ks, globs, new Map());
  return xaXaoMapToPairs(mapKeys(mp), mp, acc);
}

/** Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines. */
export function xaXaoEmitCapChecked(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    const ln = xaCat5("CAP_CHECKED ", xaXaoEsc(head(p)), " ", al_str(tail(p)), "\n");
    return xaXaoEmitCapChecked(tail(pairs), cons(ln, acc));
  }
}

/** Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees. */
export function xaXaoFmtCapChecked(mod: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return acc;
  } else {
    const pairs = xaXaoCollectCheckedCaps(mapKeys(globs), globs, null);
    if ((pairs === null)) {
      return acc;
    } else {
      return xaXaoEmitCapChecked(xaXaoSortPairs(pairs, null), acc);
    }
  }
}

/** Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals. */
export function xaXaoFmtGlobFlag(mod: unknown, key: unknown, line: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  const hit = ((globs === null) ? null : xaSbGet(key, globs));
  if (((!(hit === null)) && al_equal(tail(hit), 1n))) {
    return cons(line, acc);
  } else {
    return acc;
  }
}

/** Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`. */
export function xaXaoFormat(objid: unknown, initsym: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, userTextEnd: unknown): unknown {
  const a0 = cons(xaCat3("XAO1 ", objid, "\n"), null);
  const a1 = cons(xaCat3("INIT ", initsym, "\n"), a0);
  const a2 = cons(xaCat3("TEXT_LEN ", al_str(head(tres)), "\n"), a1);
  const a3 = cons(xaCat3("TEXT_HEX ", nth(1n, tres), "\n"), a2);
  const a4 = xaXaoFmtDefs("TEXT_DEF", nth(2n, tres), a3);
  const a5 = xaXaoFmtRels("TEXT_REL32", nth(3n, tres), a4);
  const a6 = cons(xaCat3("GDATA_LEN ", al_str(head(gres)), "\n"), a5);
  const a7 = cons(xaCat3("GDATA_HEX ", nth(1n, gres), "\n"), a6);
  const a8 = xaXaoFmtDefs("GDATA_DEF", nth(2n, gres), a7);
  const a8b = cons(xaCat3("MDATA_LEN ", al_str(head(mres)), "\n"), a8);
  const a8c = cons(xaCat3("MDATA_HEX ", nth(1n, mres), "\n"), a8b);
  const a8d = xaXaoFmtDefs("MDATA_DEF", nth(2n, mres), a8c);
  const a9 = cons(xaCat3("CDATA_LEN ", al_str(head(cres)), "\n"), a8d);
  const a10 = cons(xaCat3("CDATA_HEX ", nth(1n, cres), "\n"), a9);
  const a11 = xaXaoFmtDefs("CDATA_DEF", nth(2n, cres), a10);
  const a12 = xaXaoFmtRels("CDATA_REL64", nth(3n, cres), a11);
  const a13 = xaXaoFmtExports(expnames, mod, a12);
  const a13b = xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13);
  const a13c = xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b);
  const a13d = xaXaoFmtUserTextEnd(userTextEnd, a13c);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const __th_1 = a13d;
  const __th_2 = xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1);
  const __th_3 = xaXaoFmtUniqChecked(mod, __th_2);
  const __th_4 = xaXaoFmtCapExports(pubs, mod, __th_3);
  const __th_5 = xaXaoFmtCapChecked(mod, __th_4);
  const __th_6 = xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
  const __th_7 = xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
  const __th_8 = cons("END\n", __th_7);
  return xaJoinRev(__th_8);
}

/** Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks. */
export function xaXaoSeedExterns(extlist: unknown, mod: unknown): unknown {
  if ((extlist === null)) {
    return mod;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const rest = (pairp(raw) ? tail(raw) : 0n);
    const umask = (pairp(rest) ? head(rest) : rest);
    const cmask0 = (pairp(rest) ? tail(rest) : 0n);
    const cmask = (numberp(cmask0) ? cmask0 : 0n);
    const nm = xaXaoExtName(sym_2);
    if (al_equal(ar, -2n)) {
      throw new Error(("Pure error: extern mutable globals are not supported: " + nm));
    } else {
      const rec = [0n, ar, null, null];
      const nfuns = xaSbPut(nm, rec, xaCmodXcmfuns(mod));
      const nglobs0 = (
        ((ar > 0n) && numberp(umask) && (umask > 0n))
          ? xaSbPut((" ?xu " + nm), umask, xaCmodXcmglobs(mod))
          : xaCmodXcmglobs(mod)
      );
      const nglobs = xaSbPut((" ?xc " + nm), cmask, nglobs0);
      const mod2 = xaCmodUpd(mod, _funs, nfuns, _globs, nglobs);
      return xaXaoSeedExterns(tail(extlist), mod2);
    }
  }
}

/** Normalize an external symbol or string name to lowercase for XAO extern table lookup. */
export function xaXaoExtName(sym_2: unknown): unknown {
  if (symbolp(sym_2)) {
    return stringDowncase(al_str(sym_2));
  } else {
    return stringDowncase(sym_2);
  }
}

/** Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads. */
export function xaZeroBytesLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else if ((n >= 8n)) {
    return xaZeroBytesLoop(al_wrap((n - 8n)), cons(bytesU64(0n), acc));
  } else if ((n >= 4n)) {
    return xaZeroBytesLoop(al_wrap((n - 4n)), cons(bytesU32(0n), acc));
  } else {
    return xaZeroBytesLoop(al_wrap((n - 1n)), cons(bytesByte(0n), acc));
  }
}

/** Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks. */
export function xaPkBytesLoop(val: unknown, cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else if ((cnt >= 4n)) {
    return xaPkBytesLoop((val >> 32n), al_wrap((cnt - 4n)), cons(bytesU32((val & 4294967295n)), acc));
  } else {
    return xaPkBytesLoop((val >> 8n), al_wrap((cnt - 1n)), cons(bytesByte((val & 255n)), acc));
  }
}

/** Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string. */
export function xaChunksToBytesLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const ch = head(xs);
    if (stringp(ch)) {
      return xaChunksToBytesLoop(tail(xs), cons(ch, acc));
    } else if ((ch < 0n)) {
      return xaChunksToBytesLoop(tail(xs), xaZeroBytesLoop((0n - ch), acc));
    } else {
      const cnt = (ch >> 56n);
      if ((cnt === 4n)) {
        return xaChunksToBytesLoop(tail(xs), cons(bytesU32((ch & 4294967295n)), acc));
      } else {
        return xaChunksToBytesLoop(tail(xs), xaPkBytesLoop(ch, cnt, acc));
      }
    }
  }
}

/** Entry point materializing an assembler chunk list into a contiguous raw binary string. */
export function xaChunksToBytes(xs: unknown): unknown {
  return xaChunksToBytesLoop(xs, null);
}

/** Lexicographically compare two strings byte-by-byte up to `lim`. */
export function xaXao6StrCmpLoop(a: unknown, b: unknown, i: unknown, lim: unknown): unknown {
  if ((i >= lim)) {
    return 0n;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca === cb)) {
      return xaXao6StrCmpLoop(a, b, al_wrap((i + 1n)), lim);
    } else if ((ca < cb)) {
      return -1n;
    } else {
      return 1n;
    }
  }
}

/** Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting. */
export function xaXao6StrLt(a: unknown, b: unknown): unknown {
  const la = al_len(a);
  const lb = al_len(b);
  const lim = ((la < lb) ? la : lb);
  const c = xaXao6StrCmpLoop(a, b, 0n, lim);
  if ((c === 0n)) {
    return al_bool((la < lb));
  } else {
    return al_bool((c < 0n));
  }
}

/** Merge two sorted lists of strings in ascending lexicographical order. */
export function xaXao6MergeStr(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if (al_truthy(xaXao6StrLt(head(b), head(a)))) {
    return xaXao6MergeStr(a, tail(b), cons(head(b), acc));
  } else {
    return xaXao6MergeStr(tail(a), b, cons(head(a), acc));
  }
}

/** Perform one bottom-up natural merge-sort pass over sorted string runs. */
export function xaXao6MergeStrPass(runs: readonly XaCompStrList[], acc: readonly XaCompStrList[]): readonly XaCompStrList[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaXao6MergeStrPass(tail(tail(runs)), cons(xaXao6MergeStr(head(runs), head(tail(runs)), null), acc));
  }
}

/** Partition a string list into ascending runs for bottom-up natural merge sort. */
export function xaXao6RunsStr(xs: XaCompStrList, curRev: XaCompStrList, runs: readonly XaCompStrList[]): readonly XaCompStrList[] {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (!(al_truthy(xaXao6StrLt(x, head(curRev))))))) {
      return xaXao6RunsStr(tail(xs), cons(x, curRev), runs);
    } else {
      return xaXao6RunsStr(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge string runs until a single sorted list remains. */
export function xaXao6MsortStrRuns(runs: readonly XaCompStrList[]): XaCompStrList {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaXao6MsortStrRuns(xaXao6MergeStrPass(runs, null));
  }
}

/** Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps. */
export function xaXao6SortStrList(xs: XaCompStrList): XaCompStrList {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaXao6MsortStrRuns(xaXao6RunsStr(xs, null, null));
  }
}

/** Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`. */
export function xaXao6MergeFx<V>(a: XaCompFxAlist<V>, b: XaCompFxAlist<V>, acc: XaCompFxAlist<V>): XaCompFxAlist<V> {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(b)) < head(head(a)))) {
    return xaXao6MergeFx(a, tail(b), cons(head(b), acc));
  } else {
    return xaXao6MergeFx(tail(a), b, cons(head(a), acc));
  }
}

/** Perform one pairwise merge pass over sorted fixnum-keyed runs. */
export function xaXao6MergeFxPass<V>(runs: readonly XaCompFxAlist<V>[], acc: readonly XaCompFxAlist<V>[]): readonly XaCompFxAlist<V>[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaXao6MergeFxPass(tail(tail(runs)), cons(xaXao6MergeFx(head(runs), head(tail(runs)), null), acc));
  }
}

/** Split a fixnum-keyed pair list into ascending runs for natural merge sort. */
export function xaXao6RunsFx<V>(xs: XaCompFxAlist<V>, curRev: XaCompFxAlist<V>, runs: readonly XaCompFxAlist<V>[]): readonly XaCompFxAlist<V>[] {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (head(x) >= head(head(curRev))))) {
      return xaXao6RunsFx(tail(xs), cons(x, curRev), runs);
    } else {
      return xaXao6RunsFx(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Iteratively merge fixnum-keyed runs until one sorted list remains. */
export function xaXao6MsortFxRuns<V>(runs: readonly XaCompFxAlist<V>[]): XaCompFxAlist<V> {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaXao6MsortFxRuns(xaXao6MergeFxPass(runs, null));
  }
}

/** Sort relocation pairs ascending by byte offset via natural merge sort. */
export function xaXao6SortByCarFx<V>(xs: XaCompFxAlist<V>): XaCompFxAlist<V> {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaXao6MsortFxRuns(xaXao6RunsFx(xs, null, null));
  }
}

/** Detect whether a `.text` symbol table defines `_start` (identifying the runtime object). */
export function xaXao6HasStartDef(defs: unknown): unknown {
  if ((defs === null)) {
    return null;
  } else if (al_equal(head(head(defs)), "_start")) {
    return true;
  } else {
    return xaXao6HasStartDef(tail(defs));
  }
}

/** Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`. */
export function xaXao6ObjHasLocalPfx(objId: unknown): unknown {
  const n = al_len(objId);
  return (
    al_bool((n >= 3n)) &&
    (
      al_bool((!(al_equal(objId, "_runtime")))) &&
      (al_bool((al_at(objId, 0n) === 111n)) && al_bool((al_at(objId, al_wrap((n - 1n))) === 95n)))
    )
  );
}

/** Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label). */
export function xaXao6IsPrivateSym(sym_2: unknown, objId: unknown, hasPfx: unknown, isText: unknown): unknown {
  return al_or(
    (al_truthy(hasPfx) ? stringEqAt(sym_2, 0n, objId) : null),
    () => (al_truthy(isText) ? stringEqAt(sym_2, 0n, "xbody:") : null)
  );
}

/** Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`. */
export function xaXao6SplitDefsLoop(defs: unknown, objId: unknown, hasPfx: unknown, sec: unknown, secLen: unknown, locMap: unknown, gacc: unknown): unknown {
  if ((defs === null)) {
    return cons(((gacc === null) ? "" : bytesConcat(reverse(gacc))), locMap);
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) ||
      (off > secLen) ||
      (off >= 536870912n) ||
      (((sec === 1n) || (sec === 2n)) && (secLen === 0n)))) {
      throw new Error(("Object " + (objId + (": def " + (sym_2 + (" offset " + (al_str(off) + " out of range")))))));
    } else if (al_truthy(xaXao6IsPrivateSym(sym_2, objId, hasPfx, al_bool((sec === 0n))))) {
      const code = (2147483648n | (al_wrap((sec << 29n)) | off));
      return xaXao6SplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, mapPut(locMap, sym_2, code), gacc);
    } else {
      return xaXao6SplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, locMap, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))));
    }
  }
}

/** Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs. */
export function xaXao6SplitCdataDefsLoop(defs: unknown, objId: unknown, hasPfx: unknown, clen: unknown, locMap: unknown, xcloMap: unknown, gacc: unknown, xacc: unknown): unknown {
  if ((defs === null)) {
    return [
      ((gacc === null) ? "" : bytesConcat(reverse(gacc))),
      ((xacc === null) ? "" : bytesConcat(reverse(xacc))),
      locMap,
      xcloMap
    ];
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) || (off > clen) || (off >= 536870912n) || (clen === 0n))) {
      throw new Error(("Object " + (objId + (": CDATA_DEF " + (sym_2 + (" offset " + (al_str(off) + " out of range")))))));
    } else if (al_truthy(xaXao6IsPrivateSym(sym_2, objId, hasPfx, null))) {
      const code = (2147483648n | (1610612736n | off));
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, mapPut(locMap, sym_2, code), xcloMap, gacc, xacc);
    } else if (((al_len(sym_2) >= 5n) && al_truthy(stringEqAt(sym_2, 0n, "xclo:")))) {
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, mapPut(xcloMap, sym_2, off), gacc, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), xacc))));
    } else {
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, xcloMap, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))), xacc);
    }
  }
}

/** Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3). */
export function xaXao6A64RelKind(tag: unknown): unknown {
  if (al_equal(tag, "TEXT_REL_A64_CALL26")) {
    return 0n;
  } else if (al_equal(tag, "TEXT_REL_A64_JUMP26")) {
    return 1n;
  } else if (al_equal(tag, "TEXT_REL_A64_ADR21")) {
    return 2n;
  } else if (al_equal(tag, "TEXT_REL_A64_ABS64")) {
    return 3n;
  } else {
    throw new Error(("Unknown AArch64 reloc tag: " + tag));
  }
}

/** Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`. */
export function xaXao6PackA64Trels(rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return reverse(acc);
  } else {
    const r = head(rels);
    const kind = xaXao6A64RelKind(nth(0n, r));
    const off = nth(1n, r);
    const sym_2 = nth(2n, r);
    if (((off >= 0n) && (off < 536870912n) && ((kind === 3n) || ((off & 3n) === 0n)))) {
      return xaXao6PackA64Trels(tail(rels), cons(cons((al_wrap((kind << 29n)) | off), sym_2), acc));
    } else {
      throw new Error(("Malformed AArch64 XAO7 text reloc offset: " + al_str(off)));
    }
  }
}

/** Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`. */
export function xaXao6InternRelsLoop(rels: unknown, locMap: unknown, smap: unknown, srev: unknown, cnt: unknown, out: unknown): unknown {
  if ((rels === null)) {
    return [reverse(out), smap, srev, cnt];
  } else {
    const r = head(rels);
    const off = head(r);
    const sym_2 = tail(r);
    const lv = locMap.get(sym_2);
    if (al_truthy(lv)) {
      return xaXao6InternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, lv), out));
    } else {
      const sv = smap.get(sym_2);
      if (al_truthy(sv)) {
        return xaXao6InternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, sv), out));
      } else {
        return xaXao6InternRelsLoop(tail(rels), locMap, mapPut(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1n)), cons(cons(off, cnt), out));
      }
    }
  }
}

/** Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records. */
export function xaXao6PackRelPairsLoop(rps: unknown, acc: unknown): unknown {
  if ((rps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = head(rps);
    return xaXao6PackRelPairsLoop(tail(rps), cons(bytesU32(tail(p)), cons(bytesU32(head(p)), acc)));
  }
}

/** Sort x86-64 relocations by offset and serialize them into `XAO7` binary format. */
export function xaXao6PackRelPairs(rps: unknown): unknown {
  if ((rps === null)) {
    return "";
  } else {
    return xaXao6PackRelPairsLoop(xaXao6SortByCarFx(rps), null);
  }
}

/** Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key. */
export function xaXao6TagOff29(rps: unknown, acc: unknown): unknown {
  if ((rps === null)) {
    return reverse(acc);
  } else {
    const p = head(rps);
    return xaXao6TagOff29(tail(rps), cons(cons((head(p) & 536870911n), p), acc));
  }
}

/** Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations. */
export function xaXao6UntagRelPairs(tagged: unknown, acc: unknown): unknown {
  if ((tagged === null)) {
    return reverse(acc);
  } else {
    return xaXao6UntagRelPairs(tail(tagged), cons(tail(head(tagged)), acc));
  }
}

/** Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format. */
export function xaXao6PackRelPairsA64(rps: unknown): unknown {
  if ((rps === null)) {
    return "";
  } else {
    return xaXao6PackRelPairsLoop(xaXao6UntagRelPairs(xaXao6SortByCarFx(xaXao6TagOff29(rps, null)), null), null);
  }
}

/** Serialize the deduplicated external relocation symbol table as length-prefixed binary strings. */
export function xaXao6PackSymsLoop(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = head(syms);
    return xaXao6PackSymsLoop(tail(syms), cons(s, cons(bytesU32(al_len(s)), acc)));
  }
}

/** Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible. */
export function xaXao6PackExportsLoop(names: unknown, mod: unknown, locMap: unknown, xcloMap: unknown, acc: unknown): unknown {
  if ((names === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const ar = nth(1n, frec);
    const clo = xaCloLblOf(fid, fn, mod);
    const cstr = xaObjSym("xen_", fid, mod);
    const a0 = cons(fn, cons(bytesU32(al_len(fn)), acc));
    const xoff = xcloMap.get(clo);
    const a1 = (
      al_truthy(xoff)
        ? cons(bytesU32(xoff), a0)
        : cons(clo, cons(bytesU32(al_len(clo)), cons(bytesU32(4294967295n), a0)))
    );
    const lv = locMap.get(cstr);
    if ((al_truthy(lv) && (((lv >> 29n) & 3n) === 3n))) {
      const coff = (lv & 536870911n);
      return xaXao6PackExportsLoop(tail(names), mod, locMap, xcloMap, cons(bytesU32(ar), cons(bytesU32(coff), a1)));
    } else {
      return xaXao6PackExportsLoop(tail(names), mod, locMap, xcloMap, cons(bytesU32(ar), cons(cstr, cons(bytesU32(al_len(cstr)), cons(bytesU32(4294967295n), a1)))));
    }
  }
}

/** Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records. */
export function xaXao6PackU64MapLoop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList): string {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    return xaXao6PackU64MapLoop(tail(keys), mp, cons(bytesU64(mp.get(k)), cons(k, cons(bytesU32(al_len(k)), acc))));
  }
}

/** Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections. */
export function xaXao6PackU64Map(mp: XaCompU64Map): string {
  const keys = mapKeys(mp);
  if ((keys === null)) {
    return "";
  } else {
    return xaXao6PackU64MapLoop(xaXao6SortStrList(keys), mp, null);
  }
}

/** Collect exported functions' unique-parameter bitmasks into a map for `XAO7`. */
export function xaXao6CollectUexp(names: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const uhit = (
      (utbl === null)
        ? null
        : (() => {
          const h1 = xaSbGet(fname, utbl);
          if ((h1 === null)) {
            return xaSbGet(stringDowncase(fname), utbl);
          } else {
            return h1;
          }
        })()
    );
    if (((uhit === null) || (tail(uhit) === null))) {
      return xaXao6CollectUexp(tail(names), utbl, acc);
    } else {
      const umask = xaXaoPuMask(head(tail(uhit)), 0n, 0n);
      return xaXao6CollectUexp(tail(names), utbl, ((umask > 0n) ? mapPut(acc, stringDowncase(fname), umask) : acc));
    }
  }
}

/** Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization. */
export function xaXao6PairsToMap<V>(pairs: XaCompStrAlist<V>, mp: ReadonlyMap<string, V>): ReadonlyMap<string, V> {
  if ((pairs === null)) {
    return mp;
  } else {
    const p = head(pairs);
    return xaXao6PairsToMap(tail(pairs), mapPut(mp, stringDowncase(head(p)), tail(p)));
  }
}

/** Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`. */
export function xaXao6CollectUchk(mod: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return new Map();
  } else {
    return xaXao6PairsToMap(xaXaoCollectCheckedUniq(mapKeys(globs), globs, null), new Map());
  }
}

/** Collect exported functions' required capability bitmasks into a map for `XAO7`. */
export function xaXao6CollectCexp(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const low = stringDowncase(fname);
    const globs = xaCmodXcmglobs(mod);
    const xhit = ((globs === null) ? null : xaSbGet((" ?xf " + low), globs));
    const xmask = ((xhit === null) ? 0n : tail(xhit));
    const fchit = xaSbGet(fname, xaCmodFncaps(mod));
    const dcaps = (((fchit === null) || (tail(fchit) === null)) ? null : head(tail(fchit)));
    const cmask = (xmask | xaCapsToMask(dcaps));
    return xaXao6CollectCexp(tail(names), mod, ((cmask > 0n) ? mapPut(acc, low, cmask) : acc));
  }
}

/** Collect caller-checked extern capability bitmasks into a map for `XAO7`. */
export function xaXao6CollectCchk(mod: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return new Map();
  } else {
    return xaXao6PairsToMap(xaXaoCollectCheckedCaps(mapKeys(globs), globs, null), new Map());
  }
}

/** Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map. */
export function xaXao6GlobFlagP(mod: unknown, key: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  const hit = ((globs === null) ? null : xaSbGet(key, globs));
  return (al_bool((!(hit === null))) && al_equal(tail(hit), 1n));
}

/** Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing. */
export function xaXao7BuildCdataMap(defs: unknown, mp: unknown): unknown {
  if ((defs === null)) {
    return mp;
  } else {
    const d = head(defs);
    return xaXao7BuildCdataMap(tail(defs), mapPut(mp, head(d), tail(d)));
  }
}

/** Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name. */
export function xaXao7PackBtblField(sym_2: unknown, cmap: unknown, clen: unknown, need: unknown, acc: unknown): unknown {
  const off = cmap.get(sym_2);
  if ((!(off === null))) {
    if (((off >= 0n) && (al_wrap((off + need)) <= clen))) {
      return cons(bytesU32(off), acc);
    } else {
      throw new Error(("Malformed XAO7 BTBL local .cdata offset: " + sym_2));
    }
  } else {
    return cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(4294967295n), acc)));
  }
}

/** Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks. */
export function xaXao7PackBtblFuns(names: unknown, mod: unknown, cmap: unknown, clen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const __th_1 = acc;
    const __th_2 = xaXao7PackBtblField(clbl, cmap, clen, 16n, __th_1);
    const __th_3 = xaXao7PackBtblField(elbl, cmap, clen, 1n, __th_2);
    return xaXao7PackBtblFuns(tail(names), mod, cmap, clen, __th_3);
  }
}

/** Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks. */
export function xaXao7PackBtblLams(items: unknown, mod: unknown, cmap: unknown, clen: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
      if ((fid === null)) {
        return xaXao7PackBtblLams(tail(items), mod, cmap, clen, acc);
      } else {
        const elbl = xaObjSym("xen_", fid, mod);
        const __th_1 = acc;
        const __th_2 = xaXao7PackBtblField(clbl, cmap, clen, 16n, __th_1);
        const __th_3 = xaXao7PackBtblField(elbl, cmap, clen, 1n, __th_2);
        return xaXao7PackBtblLams(tail(items), mod, cmap, clen, __th_3);
      }
    } else {
      return xaXao7PackBtblLams(tail(items), mod, cmap, clen, acc);
    }
  }
}

/** Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps). */
export function xaXao7Format(objid: unknown, initsym: unknown, isRt: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, isA64: unknown, userTextEnd: unknown): unknown {
  const tb = nth(1n, tres);
  const tdefs = nth(2n, tres);
  const trels0 = nth(3n, tres);
  const gb = nth(1n, gres);
  const gdefs = nth(2n, gres);
  const mb = nth(1n, mres);
  const mdefs = nth(2n, mres);
  const cb = nth(1n, cres);
  const cdefs = nth(2n, cres);
  const crels = nth(3n, cres);
  const rt = (
    al_truthy(isRt)
      ? isRt
      : (
        al_equal(objid, "_runtime")
          ? true
          : (al_equal(objid, "rt") ? true : (al_equal(objid, "runtime") ? true : xaXao6HasStartDef(tdefs)))
      )
  );
  const hasPfx = ((!al_truthy(rt)) ? xaXao6ObjHasLocalPfx(objid) : null);
  const tdPr = xaXao6SplitDefsLoop(tdefs, objid, hasPfx, 0n, al_len(tb), new Map(), null);
  const gdPr = xaXao6SplitDefsLoop(gdefs, objid, hasPfx, 1n, al_len(gb), tail(tdPr), null);
  const mdPr = xaXao6SplitDefsLoop(mdefs, objid, hasPfx, 2n, al_len(mb), tail(gdPr), null);
  const cdRes = xaXao6SplitCdataDefsLoop(cdefs, objid, hasPfx, al_len(cb), tail(mdPr), new Map(), null, null);
  const lm4 = nth(2n, cdRes);
  const xcloMap = nth(3n, cdRes);
  const trels = (al_truthy(isA64) ? xaXao6PackA64Trels(trels0, null) : trels0);
  const ir1 = xaXao6InternRelsLoop(trels, lm4, new Map(), null, 0n, null);
  const ir2 = xaXao6InternRelsLoop(crels, lm4, nth(1n, ir1), nth(2n, ir1), nth(3n, ir1), null);
  const trBin = (al_truthy(isA64) ? xaXao6PackRelPairsA64(nth(0n, ir1)) : xaXao6PackRelPairs(nth(0n, ir1)));
  const crBin = xaXao6PackRelPairs(nth(0n, ir2));
  const srev2 = nth(2n, ir2);
  const rsBin = ((srev2 === null) ? "" : xaXao6PackSymsLoop(reverse(srev2), null));
  const exBin = ((expnames === null) ? "" : xaXao6PackExportsLoop(expnames, mod, lm4, xcloMap, null));
  const cmap = xaXao7BuildCdataMap(cdefs, new Map());
  const btAcc0 = xaXao7PackBtblFuns(xaCmodXcmfunord(mod), mod, cmap, al_len(cb), null);
  const btAcc1 = xaXao7PackBtblLams(xaCmodXcmdata(mod), mod, cmap, al_len(cb), btAcc0);
  const btBin = ((btAcc1 === null) ? "" : bytesConcat(reverse(btAcc1)));
  const uteU32 = ((userTextEnd === null) ? 4294967295n : userTextEnd);
  const tdBin = head(tdPr);
  const gdBin = head(gdPr);
  const mdBin = head(mdPr);
  const cdBin = nth(0n, cdRes);
  const xcBin = nth(1n, cdRes);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const ueBin = xaXao6PackU64Map(xaXao6CollectUexp(pubs, xaCmodUtbl(mod), new Map()));
  const ucBin = xaXao6PackU64Map(xaXao6CollectUchk(mod));
  const ceBin = xaXao6PackU64Map(xaXao6CollectCexp(pubs, mod, new Map()));
  const ccBin = xaXao6PackU64Map(xaXao6CollectCchk(mod));
  const effEsc = xaXao6GlobFlagP(mod, " ?xe ");
  const pureInd = xaXao6GlobFlagP(mod, " ?xi ");
  const initS = (al_truthy(initsym) ? initsym : "");
  const flags = ((al_truthy(rt) ? 1n : 0n) | ((al_truthy(initsym) ? 2n : 0n) | ((al_truthy(effEsc) ? 4n : 0n) | ((al_truthy(pureInd) ? 8n : 0n) | (al_truthy(isA64) ? 16n : 0n)))));
  return bytesConcat(
    [
      "XAO7",
      bytesU32(flags),
      bytesU32(al_len(objid)),
      bytesU32(al_len(initS)),
      bytesU32(al_len(tb)),
      bytesU32(al_len(gb)),
      bytesU32(al_len(mb)),
      bytesU32(al_len(cb)),
      bytesU32(al_len(tdBin)),
      bytesU32(al_len(gdBin)),
      bytesU32(al_len(mdBin)),
      bytesU32(al_len(cdBin)),
      bytesU32(al_len(trBin)),
      bytesU32(al_len(crBin)),
      bytesU32(al_len(rsBin)),
      bytesU32(al_len(exBin)),
      bytesU32(al_len(xcBin)),
      bytesU32(al_len(ueBin)),
      bytesU32(al_len(ucBin)),
      bytesU32(al_len(ceBin)),
      bytesU32(al_len(ccBin)),
      bytesU32(al_len(btBin)),
      bytesU32(uteU32),
      objid,
      initS,
      tb,
      gb,
      mb,
      cb,
      tdBin,
      gdBin,
      mdBin,
      cdBin,
      trBin,
      crBin,
      rsBin,
      exBin,
      xcBin,
      ueBin,
      ucBin,
      ceBin,
      ccBin,
      btBin
    ]
  );
}

/** Extracts variable symbols from a `mv-let`/`bind` binder list (supporting bare `x` and typed `(x T)` binders). */
export function xaXaoMvBndNames(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    const b = head(bnds);
    if ((symbolp(b) && (!(b === null)))) {
      return xaXaoMvBndNames(tail(bnds), cons(b, acc));
    } else if ((pairp(b) && symbolp(head(b)) && (!(head(b) === null)))) {
      return xaXaoMvBndNames(tail(bnds), cons(head(b), acc));
    } else {
      return xaXaoMvBndNames(tail(bnds), acc);
    }
  }
}

/** Builds `(list __xa_ep0 ... __xa_ep{n-1})` parameter symbols for XAO effect-poly eta-wrapping. */
export function xaXaoMkEtaParams(idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    return xaXaoMkEtaParams((idx + 1n), n, cons(stringToSymbol(("__xa_ep" + al_str(idx))), acc));
  }
}

/** Returns a parallel boolean mask marking parameter slots typed as effectful or effect-polymorphic `(fn ... !cap/!e)`, or `nil` if none. */
export function xaXaoEffpolyParamMask(rawps: unknown, anyp: unknown, acc: unknown): unknown {
  if ((rawps === null)) {
    if (al_truthy(anyp)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ef = xaFncapRawtFnEff(head(rawps));
    const isep = (
      al_bool((!(ef === null))) &&
      (al_bool((nth(1n, ef) > 0n)) || al_bool((!(nth(2n, ef) === null))))
    );
    return xaXaoEffpolyParamMask(tail(rawps), (al_truthy(anyp) ? anyp : isep), cons(isep, acc));
  }
}

/** Looks up a function's capability mask from XAO module `globs` (` ?xf ` local or ` ?xc ` extern). */
export function xaXaoFnCapMask(nm: unknown, globs: unknown): unknown {
  const low = stringDowncase(nm);
  const lh = xaSbGet((" ?xf " + low), globs);
  if ((!(lh === null))) {
    return tail(lh);
  } else {
    const xh = xaFncapExtLookup(nm, globs);
    if ((xh === null)) {
      return 0n;
    } else {
      return tail(xh);
    }
  }
}

/** Returns the arity (`>= 0`) of an unshadowed effectful user/external function symbol, or `-1` if not eligible. */
export function xaXaoEffFnArity(arg: unknown, shad: unknown, funs: unknown, globs: unknown): unknown {
  if (((symbolp(arg) === null) || (arg === null) || al_eq(arg, true))) {
    return -1n;
  } else {
    const nm = al_str(arg);
    const low = stringDowncase(nm);
    if ((al_truthy(xaSbHasP(nm, shad)) || al_truthy(xaSbHasP(low, shad)))) {
      return -1n;
    } else {
      const frec = (() => {
        const h = xaSbGetVal(nm, funs);
        if ((h === null)) {
          return xaSbGetVal(low, funs);
        } else {
          return h;
        }
      })();
      if (((frec === null) || (numberp(nth(1n, frec)) === null) || (nth(1n, frec) < 0n))) {
        return -1n;
      } else if ((xaXaoFnCapMask(nm, globs) > 0n)) {
        return nth(1n, frec);
      } else {
        return -1n;
      }
    }
  }
}

/** Builds a local eta-lambda `(lambda (__xa_ep0 ...) (fn __xa_ep0 ...))` for an eligible effectful function symbol, else returns `arg`. */
export function xaXaoEtaWrapFn(arg: unknown, shad: unknown, funs: unknown, globs: unknown): unknown {
  const ar = xaXaoEffFnArity(arg, shad, funs, globs);
  if ((ar >= 0n)) {
    const ps = xaXaoMkEtaParams(0n, ar, null);
    return [sym("lambda"), ps, cons(arg, ps)];
  } else {
    return arg;
  }
}

/** Wraps any direct effectful function symbol in an effect-typed or effect-polymorphic argument slot with a local eta-lambda so XAO emits `xfn:` instead of `xclo:`. */
export function xaXaoEtaWrapCallArgs(args: unknown, epmask: unknown, shad: unknown, funs: unknown, globs: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const isep = (pairp(epmask) ? head(epmask) : null);
    const na = (al_truthy(isep) ? xaXaoEtaWrapFn(a, shad, funs, globs) : a);
    return xaXaoEtaWrapCallArgs(tail(args), (pairp(epmask) ? tail(epmask) : null), shad, funs, globs, cons(na, acc));
  }
}

/** Wraps only the leading `npos` positional arguments of an `apply` call (leaving the trailing list argument untouched). */
export function xaXaoEtaWrapApplyArgs(args: unknown, npos: unknown, epmask: unknown, shad: unknown, funs: unknown, globs: unknown, acc: unknown): unknown {
  if (((args === null) || (npos <= 0n))) {
    return xaRevPrepend(acc, args);
  } else {
    const a = head(args);
    const isep = (pairp(epmask) ? head(epmask) : null);
    const na = (al_truthy(isep) ? xaXaoEtaWrapFn(a, shad, funs, globs) : a);
    return xaXaoEtaWrapApplyArgs(tail(args), (npos - 1n), (pairp(epmask) ? tail(epmask) : null), shad, funs, globs, cons(na, acc));
  }
}

/** Looks up the effect-parameter boolean mask for an unshadowed callee `cname` when `nargs` matches (or is <= arity for `apply`). */
export function xaXaoCalleeEffMask(cname: unknown, nargs: unknown, isApply: unknown, shad: unknown, stypes: unknown): unknown {
  const low = stringDowncase(cname);
  if ((al_truthy(xaSbHasP(cname, shad)) || al_truthy(xaSbHasP(low, shad)) || (stypes === null))) {
    return null;
  } else {
    const gh = xaSbGetVal((" ?gfn:" + low), stypes);
    if (((!(gh === null)) &&
      al_truthy((
        al_truthy(isApply)
          ? al_bool((nargs <= xaListLen(head(gh))))
          : al_equal(nargs, xaListLen(head(gh)))
      )))) {
      return xaXaoEffpolyParamMask(head(gh), null, null);
    } else {
      return null;
    }
  }
}

/** Explicit-stack AST rewriter eta-wrapping direct effectful function args passed to effect-polymorphic callees in XAO units. */
export function xaXaoEtaEval(expr: unknown, shad: unknown, funs: unknown, globs: unknown, stypes: unknown, kstk: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaXaoEtaEval(hd, shad, funs, globs, stypes, cons([0n, shad, null, args, null], kstk));
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
      } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null) || (xaProperListP(head(args)) === null))) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          const bnds = head(args);
          const bnames = xaO2LetBndNames(bnds, null);
          const nshad = xaSymSetAddList(bnames, shad);
          if ((bnds === null)) {
            return xaXaoEtaEval(head(tail(args)), nshad, funs, globs, stypes, cons([2n, hd, null, nshad, null, tail(tail(args))], kstk));
          } else {
            const b0 = head(bnds);
            if ((pairp(b0) && pairp(tail(b0)))) {
              return xaXaoEtaEval(nth(1n, b0), shad, funs, globs, stypes, cons([1n, hd, null, head(b0), tail(bnds), shad, nshad, tail(args), null], kstk));
            } else {
              return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
            }
          }
        }
      } else if (al_equal(hn, "let*")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null) || (xaProperListP(head(args)) === null))) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          const bnds = head(args);
          if ((bnds === null)) {
            return xaXaoEtaEval(head(tail(args)), shad, funs, globs, stypes, cons([2n, hd, null, shad, null, tail(tail(args))], kstk));
          } else {
            const b0 = head(bnds);
            if ((pairp(b0) && pairp(tail(b0)))) {
              return xaXaoEtaEval(nth(1n, b0), shad, funs, globs, stypes, cons([1n, hd, null, head(b0), tail(bnds), shad, shad, tail(args), true], kstk));
            } else {
              return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
            }
          }
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          const bvars = head(args);
          const bnames = (al_truthy(xaProperListP(bvars)) ? xaXaoMvBndNames(bvars, null) : null);
          const nshad = xaSymSetAddList(bnames, shad);
          return xaXaoEtaEval(nth(1n, args), shad, funs, globs, stypes, cons([3n, hd, bvars, nshad, tail(tail(args))], kstk));
        }
      } else if (al_equal(hn, "lambda")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          const lh = xaParseLambdaHdr(args);
          const nshad = xaSymSetAddList(nth(1n, lh), shad);
          const body = nth(4n, lh);
          const pfx = (al_truthy(nth(2n, lh)) ? [hd, head(args), sym("->"), nth(3n, lh)] : [hd, head(args)]);
          if ((body === null)) {
            return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
          } else {
            return xaXaoEtaEval(head(body), nshad, funs, globs, stypes, cons([4n, pfx, nshad, null, tail(body)], kstk));
          }
        }
      } else if (al_equal(hn, "cond")) {
        if ((args === null)) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          return xaXaoEtaCondStart(args, shad, null, funs, globs, stypes, kstk);
        }
      } else if (al_equal(hn, "case")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          return xaXaoEtaEval(head(args), shad, funs, globs, stypes, cons([6n, hd, shad, tail(args)], kstk));
        }
      } else {
        const lowhn = stringDowncase(hn);
        const args1 = (((al_equal(lowhn, "funcall") || al_equal(lowhn, "__xa_b_funcall")) &&
          (xaSbHasP(hn, shad) === null) &&
          (xaSbHasP(lowhn, shad) === null) &&
          pairp(args) &&
          symbolp(head(args)) &&
          (!(head(args) === null))) ? (() => {
          const callee = head(args);
          const cargs = tail(args);
          const epmask = xaXaoCalleeEffMask(al_str(callee), xaListLen(cargs), null, shad, stypes);
          const wcallee = xaXaoEtaWrapFn(callee, shad, funs, globs);
          const wcargs = ((epmask === null) ? cargs : xaXaoEtaWrapCallArgs(cargs, epmask, shad, funs, globs, null));
          return cons(wcallee, wcargs);
        })() : (((al_equal(lowhn, "apply") || al_equal(lowhn, "__xa_b_apply")) &&
          (xaSbHasP(hn, shad) === null) &&
          (xaSbHasP(lowhn, shad) === null) &&
          pairp(args) &&
          pairp(tail(args)) &&
          symbolp(head(args)) &&
          (!(head(args) === null))) ? (() => {
          const callee = head(args);
          const cargs = tail(args);
          const npos = (xaListLen(cargs) - 1n);
          const epmask = ((npos > 0n) ? xaXaoCalleeEffMask(al_str(callee), npos, true, shad, stypes) : null);
          const wcallee = xaXaoEtaWrapFn(callee, shad, funs, globs);
          const wcargs = (
            (epmask === null)
              ? cargs
              : xaXaoEtaWrapApplyArgs(cargs, npos, epmask, shad, funs, globs, null)
          );
          return cons(wcallee, wcargs);
        })() : (() => {
          const epmask = xaXaoCalleeEffMask(hn, xaListLen(args), null, shad, stypes);
          if ((epmask === null)) {
            return args;
          } else {
            return xaXaoEtaWrapCallArgs(args, epmask, shad, funs, globs, null);
          }
        })()));
        if ((args1 === null)) {
          return xaXaoEtaCont(expr, funs, globs, stypes, kstk);
        } else {
          return xaXaoEtaEval(head(args1), shad, funs, globs, stypes, cons([0n, shad, [hd], tail(args1), true], kstk));
        }
      }
    }
  }
}

/** Starts rewriting the next `cond` clause in `xa-xao-eta-eval`. */
export function xaXaoEtaCondStart(cls: unknown, shad: unknown, done: unknown, funs: unknown, globs: unknown, stypes: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaXaoEtaCont(cons(sym("cond"), reverse(done)), funs, globs, stypes, kstk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaProperListP(cl)))) {
      return xaXaoEtaEval(head(cl), shad, funs, globs, stypes, cons([5n, shad, done, tail(cls), null, tail(cl)], kstk));
    } else {
      return xaXaoEtaCondStart(tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk);
    }
  }
}

/** Starts rewriting the next `case` clause body while leaving its datum keys untouched. */
export function xaXaoEtaCaseStart(hd: unknown, scrut: unknown, cls: unknown, shad: unknown, done: unknown, funs: unknown, globs: unknown, stypes: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaXaoEtaCont(cons(hd, cons(scrut, reverse(done))), funs, globs, stypes, kstk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) && pairp(tail(cl)))) {
      return xaXaoEtaEval(nth(1n, cl), shad, funs, globs, stypes, cons([7n, hd, scrut, shad, done, tail(cls), head(cl), null, tail(tail(cl))], kstk));
    } else {
      return xaXaoEtaCaseStart(hd, scrut, tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk);
    }
  }
}

/** Continuation step for `xa-xao-eta-eval` rebuilding transformed expressions bottom-up. */
export function xaXaoEtaCont(val: unknown, funs: unknown, globs: unknown, stypes: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if (al_equal(k, 0n)) {
      const shad = nth(1n, fr);
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaXaoEtaCont(reverse(ndone), funs, globs, stypes, rem);
      } else {
        return xaXaoEtaEval(head(todo), shad, funs, globs, stypes, cons([0n, shad, ndone, tail(todo), nth(4n, fr)], rem));
      }
    } else if (al_equal(k, 1n)) {
      const hd = nth(1n, fr);
      const bdone = cons([nth(3n, fr), val], nth(2n, fr));
      const btodo = nth(4n, fr);
      const isstar = nth(8n, fr);
      const evalshad = (
        al_truthy(isstar)
          ? xaSymSetAddList(xaO2LetBndNames([[nth(3n, fr), null]], null), nth(5n, fr))
          : nth(5n, fr)
      );
      const nshad = (al_truthy(isstar) ? evalshad : nth(6n, fr));
      const body = nth(7n, fr);
      if ((btodo === null)) {
        return xaXaoEtaEval(head(body), nshad, funs, globs, stypes, cons([2n, hd, reverse(bdone), nshad, null, tail(body)], rem));
      } else {
        const b0 = head(btodo);
        if ((pairp(b0) && pairp(tail(b0)))) {
          return xaXaoEtaEval(nth(1n, b0), evalshad, funs, globs, stypes, cons([1n, hd, bdone, head(b0), tail(btodo), evalshad, nshad, body, isstar], rem));
        } else {
          return xaXaoEtaCont(cons(hd, cons(reverse(bdone), body)), funs, globs, stypes, rem);
        }
      }
    } else if (al_equal(k, 2n)) {
      const ndone = cons(val, nth(4n, fr));
      const todo = nth(5n, fr);
      if ((todo === null)) {
        return xaXaoEtaCont(cons(nth(1n, fr), cons(nth(2n, fr), reverse(ndone))), funs, globs, stypes, rem);
      } else {
        return xaXaoEtaEval(head(todo), nth(3n, fr), funs, globs, stypes, cons([2n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(todo)], rem));
      }
    } else if (al_equal(k, 3n)) {
      const body = nth(4n, fr);
      return xaXaoEtaEval(head(body), nth(3n, fr), funs, globs, stypes, cons([4n, [nth(1n, fr), nth(2n, fr), val], nth(3n, fr), null, tail(body)], rem));
    } else if (al_equal(k, 4n)) {
      const ndone = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        return xaXaoEtaCont(xaAppendFast(nth(1n, fr), reverse(ndone)), funs, globs, stypes, rem);
      } else {
        return xaXaoEtaEval(head(todo), nth(2n, fr), funs, globs, stypes, cons([4n, nth(1n, fr), nth(2n, fr), ndone, tail(todo)], rem));
      }
    } else if (al_equal(k, 5n)) {
      const ndone = cons(val, nth(4n, fr));
      const todo = nth(5n, fr);
      if ((todo === null)) {
        return xaXaoEtaCondStart(nth(3n, fr), nth(1n, fr), cons(reverse(ndone), nth(2n, fr)), funs, globs, stypes, rem);
      } else {
        return xaXaoEtaEval(head(todo), nth(1n, fr), funs, globs, stypes, cons([5n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(todo)], rem));
      }
    } else if (al_equal(k, 6n)) {
      return xaXaoEtaCaseStart(nth(1n, fr), val, nth(3n, fr), nth(2n, fr), null, funs, globs, stypes, rem);
    } else {
      const ndone = cons(val, nth(7n, fr));
      const todo = nth(8n, fr);
      if ((todo === null)) {
        return xaXaoEtaCaseStart(nth(1n, fr), nth(2n, fr), nth(5n, fr), nth(3n, fr), cons(cons(nth(6n, fr), reverse(ndone)), nth(4n, fr)), funs, globs, stypes, rem);
      } else {
        return xaXaoEtaEval(head(todo), nth(3n, fr), funs, globs, stypes, cons(
          [
            7n,
            nth(1n, fr),
            nth(2n, fr),
            nth(3n, fr),
            nth(4n, fr),
            nth(5n, fr),
            nth(6n, fr),
            ndone,
            tail(todo)
          ],
          rem
        ));
      }
    }
  }
}

/** Rewrites a list of expressions under lexical shadow set `shad` via `xa-xao-eta-eval`. */
export function xaXaoEtaExprList(exprs: unknown, shad: unknown, funs: unknown, globs: unknown, stypes: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return reverse(acc);
  } else {
    return xaXaoEtaExprList(tail(exprs), shad, funs, globs, stypes, cons(xaXaoEtaEval(head(exprs), shad, funs, globs, stypes, null), acc));
  }
}

/** Applies `xa-xao-eta-expr-list` across every local function body in `names`. */
export function xaXaoEtaFunsLoop(names: unknown, funs: unknown, globs: unknown, stypes: unknown, nfuns: unknown): unknown {
  if ((names === null)) {
    return nfuns;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if (((frec === null) || (nth(3n, frec) === null))) {
      return xaXaoEtaFunsLoop(tail(names), funs, globs, stypes, nfuns);
    } else {
      const shad = xaSymSetAddList(nth(2n, frec), null);
      const nbody = xaXaoEtaExprList(nth(3n, frec), shad, funs, globs, stypes, null);
      const nrec = [nth(0n, frec), nth(1n, frec), nth(2n, frec), nbody];
      return xaXaoEtaFunsLoop(tail(names), funs, globs, stypes, xaSbPut(fn, nrec, nfuns));
    }
  }
}

/** Eta-wraps direct effectful function arguments passed to effect-polymorphic callees in an XAO module so cross-unit linking emits `xfn:` instead of `xclo:`. */
export function xaXaoEtaWrapEffpolyMod(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const stypes = ((tt === null) ? null : head(tail(tt)));
  if ((stypes === null)) {
    return mod;
  } else {
    const funs = xaCmodXcmfuns(mod);
    const globs = xaCmodXcmglobs(mod);
    const nfuns = xaXaoEtaFunsLoop(xaCmodXcmfunord(mod), funs, globs, stypes, funs);
    const ntops = xaXaoEtaExprList(xaCmodXcmtops(mod), null, funs, globs, stypes, null);
    return xaCmodUpd(mod, _funs, nfuns, _tops, ntops);
  }
}

/** Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix. */
export function xaXaoStdConflict(std: unknown, defs: unknown): unknown {
  if ((std === null)) {
    return null;
  } else {
    const f = head(std);
    if ((pairp(f) && pairp(tail(f)) && symbolp(nth(1n, f)))) {
      const nm = stringDowncase(al_str(nth(1n, f)));
      if ((al_truthy(xaPrepStdNameP(nm)) && al_truthy(xaSbHasP(nm, defs)))) {
        return nm;
      } else {
        return xaXaoStdConflict(tail(std), defs);
      }
    } else {
      return xaXaoStdConflict(tail(std), defs);
    }
  }
}

/**
 * Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
 * self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
 */
export function xaXaoChkReservedDefs(forms: unknown): unknown {
  if ((xaXaoHasXaDefP(forms) === null)) {
    return true;
  } else {
    const defs = xaPrepUserStdDefs(forms, null);
    const std = xaStdEmbeddedForms();
    const pdef = xaPrepFirstPrivateDef(forms, xaPrepStdPrivateNames(std, null));
    const conflict = ((defs === null) ? null : xaXaoStdConflict(std, defs));
    if (al_truthy(pdef)) {
      throw new Error(("Reserved internal name: " + pdef));
    } else if ((al_truthy(conflict) && al_truthy(xaPrepStdMissing(std, defs)))) {
      throw new Error(("Reserved internal name: " + conflict));
    } else {
      return true;
    }
  }
}

/** Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`? */
export function xaXaoHasXaDefP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    const nm = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    const ns = ((nm === null) ? "" : stringDowncase(al_str(nm)));
    if (((al_len(ns) >= 3n) && al_equal(al_sub(ns, 0n, 3n), "xa-"))) {
      return true;
    } else {
      return xaXaoHasXaDefP(tail(forms));
    }
  }
}

/** Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair. */
export function xaXaoChkExtalist(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    throw new Error("Malformed XAO externs list");
  } else {
    const e = head(xs);
    if ((!pairp(e))) {
      throw new Error("Malformed XAO externs entry");
    } else {
      const k = head(e);
      const v = tail(e);
      const kok = ((symbolp(k) && al_bool((!(k === null)))) || stringp(k));
      const vok = (numberp(v) ? true : ((pairp(v) && numberp(head(v))) ? (() => {
        const r = tail(v);
        return (numberp(r) || (pairp(r) && (numberp(head(r)) && numberp(tail(r)))));
      })() : null));
      if ((al_truthy(kok) && al_truthy(vok))) {
        return xaXaoChkExtalist(tail(xs));
      } else {
        throw new Error("Malformed XAO externs entry");
      }
    }
  }
}

/**
 * Validate a linker `(__xa_data_base "name" base)` pin: a nonempty type name and a fixnum base on the ADT tag grid
 * (1000 + 64 * h, 0 <= h < 100000) that `xa-data-alloc-base-loop` could have produced.
 */
export function xaXaoDbasePinOkP(m: unknown): unknown {
  return (
    pairp(tail(m))
      ? (
        pairp(tail(tail(m)))
          ? (
            (tail(tail(tail(m))) === null)
              ? (
                stringp(nth(1n, m))
                  ? (
                    (al_len(nth(1n, m)) > 0n)
                      ? (
                        numberp(nth(2n, m))
                          ? (
                            al_truthy(xaFixnumFits(nth(2n, m)))
                              ? (
                                al_bool((nth(2n, m) >= 1000n)) &&
                                (al_bool((nth(2n, m) < 6401000n)) && al_equal(al_mod((nth(2n, m) - 1000n), 64n), 0n))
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

/** Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple. */
export function xaXaoChkIfitems(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    throw new Error("Malformed XAO interface items");
  } else {
    const it = head(xs);
    if (al_truthy(xaXifItemKindP(it, "xif-meta"))) {
      if ((pairp(tail(it)) &&
        (tail(tail(it)) === null) &&
        al_truthy((() => {
          const m = nth(1n, it);
          return (
            pairp(m)
              ? (
                symbolp(head(m))
                  ? (() => {
                    const mh = stringDowncase(al_str(head(m)));
                    return (
                      al_equal(mh, "__xa_struct_meta")
                        ? true
                        : (
                          al_equal(mh, "__xa_data_meta")
                            ? true
                            : al_or(
                              (al_equal(mh, "__xa_data_base") ? xaXaoDbasePinOkP(m) : null),
                              () => al_or(
                                (al_equal(mh, "__xa_type_meta") ? xaTaValidMetaP(m) : null),
                                () => al_or(
                                  (al_equal(mh, "__xa_mod_meta") ? xaModValidMetaP(m) : null),
                                  () => (al_truthy(xaStrIn(mh, "__xa_trait_meta", "__xa_impl_meta")) ? xaTrValidMetaP(m) : null)
                                )
                              )
                            )
                        )
                    );
                  })()
                  : null
              )
              : null
          );
        })()))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface meta item");
      }
    } else if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      if ((pairp(tail(it)) &&
        pairp(tail(tail(it))) &&
        pairp(tail(tail(tail(it)))) &&
        (tail(tail(tail(tail(it)))) === null) &&
        stringp(nth(1n, it)) &&
        numberp(nth(2n, it)) &&
        al_truthy((() => {
          const st = nth(3n, it);
          return (
            pairp(st)
              ? (
                symbolp(head(st))
                  ? (
                    al_truthy((() => {
                      const sh = stringDowncase(al_str(head(st)));
                      return (al_equal(sh, "def") || al_equal(sh, "defun"));
                    })())
                      ? (
                        pairp(tail(st))
                          ? (
                            pairp(tail(tail(st)))
                              ? (() => {
                                const hdn = xaDefHdrName(nth(1n, st));
                                return (symbolp(hdn) && al_equal(stringDowncase(al_str(hdn)), stringDowncase(nth(1n, it))));
                              })()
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
        })()))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface sig item");
      }
    } else if (al_truthy(xaXifItemKindP(it, "xif-ustd"))) {
      if ((pairp(tail(it)) &&
        (tail(tail(it)) === null) &&
        stringp(nth(1n, it)) &&
        (al_len(nth(1n, it)) > 0n))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface ustd item");
      }
    } else {
      throw new Error("Unknown XAO interface item");
    }
  }
}

/** Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items. */
export function xaXaoUnpackExtforms(extforms: unknown): unknown {
  if ((extforms === null)) {
    return cons(null, null);
  } else if ((!pairp(extforms))) {
    throw new Error("Malformed XAO extforms");
  } else if ((tail(extforms) === null)) {
    const _ok = xaXaoChkExtalist(head(extforms));
    return cons(head(extforms), null);
  } else if ((pairp(tail(extforms)) && (tail(tail(extforms)) === null))) {
    const _ok1 = xaXaoChkExtalist(head(extforms));
    const _ok2 = xaXaoChkIfitems(head(tail(extforms)));
    return cons(head(extforms), head(tail(extforms)));
  } else {
    throw new Error("Malformed XAO extforms: unexpected trailing forms");
  }
}

/** Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines. */
export function xaXaoFmtRelsA64(rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return acc;
  } else {
    const r = head(rels);
    const ln = xaCat5(nth(0n, r), " ", al_str(nth(1n, r)), " ", (xaXaoEsc(nth(2n, r)) + "\n"));
    return xaXaoFmtRelsA64(tail(rels), cons(ln, acc));
  }
}

/** Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format. */
export function xaXaoFormatA64(objid: unknown, initsym: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, userTextEnd: unknown): unknown {
  const a0 = cons(xaCat3("XAO1 ", objid, "\n"), null);
  const a0a = cons("ARCH aarch64\n", a0);
  const a1 = cons(xaCat3("INIT ", initsym, "\n"), a0a);
  const a2 = cons(xaCat3("TEXT_LEN ", al_str(head(tres)), "\n"), a1);
  const a3 = cons(xaCat3("TEXT_HEX ", nth(1n, tres), "\n"), a2);
  const a4 = xaXaoFmtDefs("TEXT_DEF", nth(2n, tres), a3);
  const a5 = xaXaoFmtRelsA64(nth(3n, tres), a4);
  const a6 = cons(xaCat3("GDATA_LEN ", al_str(head(gres)), "\n"), a5);
  const a7 = cons(xaCat3("GDATA_HEX ", nth(1n, gres), "\n"), a6);
  const a8 = xaXaoFmtDefs("GDATA_DEF", nth(2n, gres), a7);
  const a8b = cons(xaCat3("MDATA_LEN ", al_str(head(mres)), "\n"), a8);
  const a8c = cons(xaCat3("MDATA_HEX ", nth(1n, mres), "\n"), a8b);
  const a8d = xaXaoFmtDefs("MDATA_DEF", nth(2n, mres), a8c);
  const a9 = cons(xaCat3("CDATA_LEN ", al_str(head(cres)), "\n"), a8d);
  const a10 = cons(xaCat3("CDATA_HEX ", nth(1n, cres), "\n"), a9);
  const a11 = xaXaoFmtDefs("CDATA_DEF", nth(2n, cres), a10);
  const a12 = xaXaoFmtRels("CDATA_REL64", nth(3n, cres), a11);
  const a13 = xaXaoFmtExports(expnames, mod, a12);
  const a13b = xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13);
  const a13c = xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b);
  const a13d = xaXaoFmtUserTextEnd(userTextEnd, a13c);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const __th_1 = a13d;
  const __th_2 = xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1);
  const __th_3 = xaXaoFmtUniqChecked(mod, __th_2);
  const __th_4 = xaXaoFmtCapExports(pubs, mod, __th_3);
  const __th_5 = xaXaoFmtCapChecked(mod, __th_4);
  const __th_6 = xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
  const __th_7 = xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
  const __th_8 = cons("END\n", __th_7);
  return xaJoinRev(__th_8);
}

/**
 * Extract the declared return counts (including single-value `-> T`) from sibling `xif-sig` interface stubs (expanding
 * `alias-metas` first) so AIR lowering knows extern arities; a stub without `->` records nothing (its count stays unknown).
 */
export function xaXaoA64MvRetMap(items: unknown, aliasMetas: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      const nm = stringDowncase(nth(1n, it));
      const stub0 = nth(3n, it);
      const stub = (
        (aliasMetas === null)
          ? stub0
          : (() => {
            const ex = xaExpandTypeAliasesIf([stub0], aliasMetas);
            if (pairp(ex)) {
              return head(ex);
            } else {
              return stub0;
            }
          })()
      );
      const sig = xaSplitDefunSig(tail(tail(tail(stub))));
      const rawret = (al_truthy(head(sig)) ? nth(1n, sig) : null);
      const rc = (al_truthy(head(sig)) ? xaAirLRetCountFromType(rawret) : 1n);
      const sname = ((pairp(tail(stub)) && symbolp(nth(1n, stub))) ? stringDowncase(al_str(nth(1n, stub))) : nm);
      const acc1 = (al_truthy(head(sig)) ? xaSbPut(nm, rc, acc) : acc);
      const acc2 = ((al_truthy(head(sig)) && (!(al_equal(sname, nm)))) ? xaSbPut(sname, rc, acc1) : acc1);
      return xaXaoA64MvRetMap(tail(items), aliasMetas, acc2);
    } else {
      return xaXaoA64MvRetMap(tail(items), aliasMetas, acc);
    }
  }
}

/**
 * Build the extern `(arity retcnt capmask)` signature table consumed by AIR lowering. An extern without a declared
 * return count (an untyped sibling whose inferred `values` arity is not exported) is dynamic (-1): its callers receive
 * through the MV marker exactly as for `funcall`, so a cross-unit `bind` sees every value a whole-program build does.
 */
export function xaXaoA64ExtSigsLoop(extlist: unknown, localSet: unknown, mvRetMap: unknown, acc: unknown): unknown {
  if ((extlist === null)) {
    return acc;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const rest = (pairp(raw) ? tail(raw) : 0n);
    const cmask0 = (pairp(rest) ? tail(rest) : 0n);
    const cmask = (numberp(cmask0) ? cmask0 : 0n);
    const nm = xaXaoExtName(sym_2);
    if ((!(xaSbGet(nm, localSet) === null))) {
      return xaXaoA64ExtSigsLoop(tail(extlist), localSet, mvRetMap, acc);
    } else {
      const mvh = xaSbGet(nm, mvRetMap);
      const rc = ((mvh === null) ? -1n : tail(mvh));
      return xaXaoA64ExtSigsLoop(tail(extlist), localSet, mvRetMap, xaSbPut(nm, [ar, rc, cmask], acc));
    }
  }
}

/** Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels. */
export function xaXaoA64ExtLblsLoop(extlist: unknown, localSet: unknown, acc: unknown): unknown {
  if ((extlist === null)) {
    return acc;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const nm = xaXaoExtName(sym_2);
    if ((!(xaSbGet(nm, localSet) === null))) {
      return xaXaoA64ExtLblsLoop(tail(extlist), localSet, acc);
    } else {
      return xaXaoA64ExtLblsLoop(tail(extlist), localSet, xaSbPut(nm, [("xfn:" + nm), ("xclo:" + nm), ar], acc));
    }
  }
}

/** Overlay local module function labels on top of the extern label map so local definitions shadow externs. */
export function xaXaoA64OverlayMap<Tk, Tv>(keys: readonly Tk[], src: ReadonlyMap<Tk, Tv>, dst: ReadonlyMap<Tk, Tv>): ReadonlyMap<Tk, Tv> {
  if ((keys === null)) {
    return dst;
  } else {
    const k = head(keys);
    const h = xaSbGet(k, src);
    return xaXaoA64OverlayMap(tail(keys), src, ((h === null) ? dst : xaSbPut(k, tail(h), dst)));
  }
}

/** Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object. */
export function xaXaoOptHooksA64(localSet: unknown, force_2: unknown): unknown {
  if ((!(al_truthy(force_2) || (!(xaSbGet("xa-std-parse-lisp", localSet) === null))))) {
    return null;
  } else {
    return [
      [sym("lbl"), "xfn___xa_parse_lisp"],
      [sym("b"), "xfn:xa-std-parse-lisp"],
      [sym("lbl"), "xfn___xa_format_sexp"],
      [sym("b"), "xfn:xa-std-format-sexp"],
      [sym("lbl"), "xfn___xa_format_program"],
      [sym("b"), "xfn:xa-std-format-program"],
      [sym("lbl"), "xfn___xa_sort_keys"],
      [sym("b"), "xfn:xa-std-sort-keys"],
      [sym("lbl"), "xfn___xa_f64_parse"],
      [sym("b"), "xfn:xa-std-f64-parse"]
    ];
  }
}

/** Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64CoreFmt(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown, xao7P: unknown, xmeP: unknown): unknown {
  const ifm = xaXifPickItemMetas(ifitems, null);
  const unit = (al_truthy(xmeP) ? xaModXaoPrivmeta(forms0) : cons(forms0, null));
  const mforms = xaExpandProgramIf(head(unit), ifm);
  const privmap = xaModUnitPrivmap(head(unit), ifm, tail(unit));
  const _pchk = xaCheckPureSyntax(mforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = (al_equal(objid, "std_") ? null : xaCliStrictTypesP());
  const mod0a = xaCmodNew();
  const mod0b = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod0 = xaCmodUpd(mod0b, _objpfx, objid);
  const mod0e = xaXaoSeedExterns(extalist, mod0);
  const mod1a = xaXifScanUnit(mforms, objid, ifitems, ifm, privmap, mod0e);
  const mod1 = xaRstlLowerCmod(
    (
      (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) === null))
        ? mod1a
        : xaXaoSeedExterns([cons("xa-std-proper-list-p", 1n)], mod1a)
    )
  );
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null));
  const mod1s0 = xaShakeMod(xaTrmKeepImpls(mod1u), null);
  const mod1s = (
    al_eq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u))
      ? mod1s0
      : xaCheckFnCapsMod(mod1s0, null)
  );
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaXaoEtaWrapEffpolyMod(xaInferTypesMod(mod1f));
  const localSet = xaBuildNameSet(xaCmodXcmfunord(mod1ty), null);
  const extalist1 = (
    (!(xaSbGet("xa-std-proper-list-p", localSet) === null))
      ? extalist
      : cons(cons("xa-std-proper-list-p", 1n), extalist)
  );
  const aliasMetas = xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm));
  const mvRetMap = xaXaoA64MvRetMap(ifitems, aliasMetas, new Map());
  const extSigs = xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, new Map());
  const fnLblMapExt = xaXaoA64ExtLblsLoop(extalist1, localSet, new Map());
  const topFn = xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, ("xa_top_" + objid), 0n);
  const lr = xaAirLLowerModCmodOpts(mod1ty, topFn, [("xao_" + objid), true, extSigs]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMapLoc = xaAirBuildFnLblMap(mod1ty, topFn);
  const fnLblMap0 = xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt);
  const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0n);
  const lamDacc = xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(mod1ty), xaCmodXcmdata(mod1ty));
  const cmod0b = xaBeA64CmodSetData(mod1ty, lamDacc);
  const dataMap = xaBeA64BuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const uRes = xaBeA64CompileModLoopOpts(head(fSp), fnLblMap, dataMap, cmod0b, null, null, null);
  const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
  const uIrs = nth(0n, uPl);
  const cmod0c1 = xaBeA64CmodResetCode(nth(1n, uPl));
  const tRes = (
    (tail(fSp) === null)
      ? xaAirOk([null, cmod0c1])
      : xaBeA64CompileModLoopOpts(tail(fSp), fnLblMap, dataMap, cmod0c1, null, null, null)
  );
  const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
  const tIrs = nth(0n, tPl);
  const cmod0c = xaBeA64CmodResetCode(nth(1n, tPl));
  const hookIr = xaXaoOptHooksA64(localSet, forcehooks);
  const initlbl = ("xa_init_" + objid);
  const ipr = xaBeA64InitProgramIrAs(initlbl, true, cmod0c, topFn, fnLblMap);
  const mod5 = head(ipr);
  const initIr = tail(ipr);
  const btEndLbl = (objid + "xbt_end");
  const codeForms = reverse(
    xaRevPrepend(
      initIr,
      xaRevPrepend(
        hookIr,
        xaBeA64FlattenIrs(tIrs, cons([sym("lbl"), btEndLbl], xaBeA64FlattenIrs(uIrs, null)))
      )
    )
  );
  const tres0 = (al_truthy(xao7P) ? xaBeA64EncTextXaoBin(codeForms) : xaBeA64EncTextXao(codeForms));
  const utePr = xaXaoExtractUserTextEnd(nth(2n, tres0), btEndLbl, null);
  const userTextEnd = head(utePr);
  const tres = [nth(0n, tres0), nth(1n, tres0), tail(utePr), nth(3n, tres0)];
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3);
  const ga = xaBeA64X86dataToA64Loop(reverse(g4), null);
  const gres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ga) : xaBeA64EncDataXao(ga));
  const m1 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, null);
  const ma = xaBeA64X86dataToA64Loop(reverse(m1), null);
  const mres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ma) : xaBeA64EncDataXao(ma));
  const c1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, null);
  const c2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1);
  const c3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2);
  const c4 = xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3);
  const c5 = xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4);
  const ca = xaBeA64X86dataToA64Loop(reverse(c5), null);
  const cres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ca) : xaBeA64EncDataXao(ca));
  const expnames = xaExportNamesFor(mod5);
  if (al_truthy(xao7P)) {
    return xaXao7Format(objid, initlbl, null, tres, gres, mres, cres, expnames, mod5, true, userTextEnd);
  } else {
    return xaXaoFormatA64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd);
  }
}

/** Compile one AArch64 module into `XAO1` text format. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, null, null);
}

/** Compile one AArch64 module into `XAO7` binary format. */
/** @caps (!jit !io !try) */
export function xaCompileXao7A64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true, null);
}

/** Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`. */
export function xaCompileRtXaoA64Fmt(xao7P: unknown): unknown {
  const rtPr = xaAirRtFullModAndLblMap("aarch64");
  const rtMod = head(rtPr);
  const rtFnLblMap = tail(rtPr);
  const cmod0 = xaCmodUpd(xaCmodNew(), _objpfx, "_rt_");
  const rtRes = xaBeA64CompileModParOpts(rtMod, rtFnLblMap, cmod0, null, true, null, null);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtIrs = nth(0n, rtPl);
  const cmod1 = xaBeA64CmodResetCode(nth(1n, rtPl));
  const rtCode = reverse(xaBeA64FlattenIrs(rtIrs, xaRevPrepend(xaBeA64TrampolineIr(), null)));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const extraC = xaBeA64X86dataToA64Loop(
    reverse(
      xaRevPrepend(
        reverse(xaCmodXcmdata(cmod1)),
        xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod1)), cmod1, null)
      )
    ),
    null
  );
  const rtData0 = xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, null), extraC);
  const defLbls = (() => {
    const __th_1 = xaSbPut("xa_bss_base", true, new Map());
    const __th_2 = xaBeA64CollectLblsInto(rtCode, __th_1);
    return xaBeA64CollectLblsInto(rtData0, __th_2);
  })();
  const jitSyms = xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
  const rtData = xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), extraC);
  const tres = (al_truthy(xao7P) ? xaBeA64EncTextXaoBin(rtCode) : xaBeA64EncTextXao(rtCode));
  const gres = [0n, "", null, null];
  const mres = [0n, "", null, null];
  const cres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(rtData) : xaBeA64EncDataXao(rtData));
  if (al_truthy(xao7P)) {
    return xaXao7Format("_runtime", null, true, tres, gres, mres, cres, null, xaCmodNew(), true, 0n);
  } else {
    return xaXaoFormatA64("_runtime", "NONE", tres, gres, mres, cres, null, xaCmodNew(), 0n);
  }
}

/** Compile the AArch64 runtime into `XAO1` text format. */
export function xaCompileRtXaoA64(): unknown {
  return xaCompileRtXaoA64Fmt(null);
}

/** Compile the AArch64 runtime into `XAO7` binary format. */
export function xaCompileRtXao7A64(): unknown {
  return xaCompileRtXaoA64Fmt(true);
}

/** Compile the embedded standard library for AArch64 into a `std_` `XAO1` object. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXaoA64(): unknown {
  return xaCompileXaoA64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Compile the embedded standard library for AArch64 into a `std_` `XAO7` object. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao7A64(): unknown {
  return xaCompileXao7A64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoA64Core(forms, objid, head(u), null, tail(u));
}

/** Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object. */
/** @caps (!jit !io !try) */
export function xaCompileXao7A64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXao7A64Core(forms, objid, head(u), null, tail(u));
}

/**
 * Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
 * when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
 */
export function xaXaoOptHooksAirX64(localSet: unknown, force_2: unknown): unknown {
  if ((!(al_truthy(force_2) || (!(xaSbGet("xa-std-parse-lisp", localSet) === null))))) {
    return null;
  } else {
    return reverse(
      xaAsm(
        null,
        label("xfn___xa_parse_lisp"),
        jmp("xfn:xa-std-parse-lisp"),
        label("xfn___xa_format_sexp"),
        jmp("xfn:xa-std-format-sexp"),
        label("xfn___xa_format_program"),
        jmp("xfn:xa-std-format-program"),
        label("xfn___xa_sort_keys"),
        jmp("xfn:xa-std-sort-keys"),
        label("xfn___xa_f64_parse"),
        jmp("xfn:xa-std-f64-parse")
      )
    );
  }
}

/** Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator. */
export function xaAirXaoX64FlattenIrs(irs: unknown, mod: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return acc;
  } else {
    const opt = xaPeepholeForMod(head(irs), mod);
    return xaAirXaoX64FlattenIrs(tail(irs), mod, xaRevPrepend(opt, acc));
  }
}

/**
 * Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
 * accumulator, using M4b's buffer-based quote emitter for AIR XAO7 init.
 */
export function xaAirXaoX64QuotesBuf(wquos: unknown, qenv: unknown, acc: unknown): unknown {
  if ((wquos === null)) {
    return acc;
  } else {
    const ent = tail(head(wquos));
    const qlbl = xaInitQenvLbl("xq_", head(ent), al_at(qenv, 3n));
    const a1 = xaInitEmitQvalBuf(tail(ent), 0n, qenv, acc);
    return xaAirXaoX64QuotesBuf(tail(wquos), qenv, xaAsm(a1, movRipr(qlbl, 0n)));
  }
}

/**
 * Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
 * a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
 * the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
 * any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
 * 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
 */
export function xaAirXaoX64InitIrAs(initlbl: unknown, allowskip: unknown, cmod: unknown, topFn: unknown, fnLblMap: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const pi = xaInitPreinternQuotes(reverse(xaCmodXcmquos(qmod0)), 0n, 0n, 0n, null, qmod0);
  const smod2 = nth(3n, pi);
  const objpfx = xaCmodXcmobjpfx(smod2);
  const qenv = [xaCmodXcmsyms(smod2), xaCmodXcmstrs(smod2), xaCmodXcmbigs(smod2), objpfx];
  const nslots0 = (3n + nth(0n, pi));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const buf = xaAsm(null, label(initlbl));
  const buf_2 = xaRtProWith(nslots, 0n, buf);
  const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2);
  const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
  const buf_5 = xaAirXaoX64QuotesBuf(nth(2n, pi), qenv, buf_4);
  const hasTop = ((!(xaCmodXcmtops(smod2) === null)) ? true : xaSbHasP(topFn, fnLblMap));
  const topcode = (al_truthy(hasTop) ? xaAsm(null, call(xaBeX64FnLbl(topFn, fnLblMap))) : null);
  const splitP = (al_truthy(allowskip) ? al_bool((xaCmodSandboxP(smod2) === null)) : null);
  const tpr = ((!al_truthy(splitP)) ? xaEmitInitTopcode(topcode, allowskip, smod2, buf_5) : ((topcode === null) ? cons(buf_5, smod2) : xaEmitInitTopcode(topcode, true, smod2, xaRtProWith(nslots, 0n, xaAsm(xaRtEpiOnto(buf_5), label(("xa_top_" + objpfx)))))));
  const smod2b = tail(tpr);
  const buf_6 = xaRtEpiOnto(head(tpr));
  const opt = xaPeepholeForMod(reverse(buf_6), smod2b);
  const smod3 = xaCmodUpd(smod2b, _code, null);
  return cons(smod3, opt);
}

/**
 * Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
 * the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
 */
export function xaAirXaoX64ParChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const cmod = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const m0 = xaCmodUpd(
    cmod,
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
  return xaBeX64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, null, null, null);
}

/**
 * Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
 * symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
 */
export function xaAirXaoX64ParMerge(resVec: unknown, idx: unknown, nchunks: unknown, cmod: unknown, newId: unknown, irsRev: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  if ((idx >= nchunks)) {
    return xaAirOk(
      [
        reverse(irsRev),
        xaCmodUpd(
          cmod,
          _code,
          null,
          _cold,
          null,
          _id,
          newId,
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
        )
      ]
    );
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      const pl = tail(cr);
      const cirs = nth(0n, pl);
      const cm = nth(1n, pl);
      const csymord = xaCmodXcmsymord(cm);
      const cstrord = xaCmodXcmstrord(cm);
      const cbigord = xaCmodXcmbigord(cm);
      return xaAirXaoX64ParMerge(resVec, al_wrap((idx + 1n)), nchunks, cmod, newId, xaRevPrepend(cirs, irsRev), xaParMergeInternMap(csymord, syms), xaAppendFast(csymord, symord), xaParMergeInternMap(cstrord, strs), xaAppendFast(cstrord, strord), xaParMergeInternMap(cbigord, bigs), xaAppendFast(cbigord, bigord), xaAppendFast(xaCmodXcmquos(cm), quos), xaAppendFast(xaCmodXcmdata(cm), data));
    }
  }
}

/**
 * Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
 * else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
 */
export function xaAirXaoX64CompilePar(funcs: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown): unknown {
  const nfuncs = xaListLen(funcs);
  if ((nfuncs < 32n)) {
    return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, null, null, null);
  } else {
    const cmodp = ((modData === null) ? cmod : xaAirPreinternDataLoop(modData, cmod));
    const nworkers = 8n;
    const q = al_div(nfuncs, nworkers);
    const r = al_mod(nfuncs, nworkers);
    const id0 = xaCmodXcmid(cmodp);
    const tasks = xaAirSplitChunksLoop(funcs, 0n, nworkers, q, r, id0, 10000000n, cmodp, fnLblMap, dataMap, null, null, null);
    const resVec = pmapVec(xaAirXaoX64ParChunk, tasks);
    const newId = (id0 + ((nworkers + 1n) * 10000000n));
    return xaAirXaoX64ParMerge(resVec, 0n, nworkers, cmodp, newId, null, xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp));
  }
}

/**
 * Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
 * x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
 */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64CoreFmt(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown, xao7P: unknown, xmeP: unknown): unknown {
  const ifm = xaXifPickItemMetas(ifitems, null);
  const unit = (al_truthy(xmeP) ? xaModXaoPrivmeta(forms0) : cons(forms0, null));
  const mforms = xaExpandProgramIf(head(unit), ifm);
  const privmap = xaModUnitPrivmap(head(unit), ifm, tail(unit));
  const _pchk = xaCheckPureSyntax(mforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = (al_equal(objid, "std_") ? null : xaCliStrictTypesP());
  const mod0a = xaCmodNew();
  const mod0b = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod0 = xaCmodUpd(mod0b, _objpfx, objid);
  const mod0e = xaXaoSeedExterns(extalist, mod0);
  const mod1a = xaXifScanUnit(mforms, objid, ifitems, ifm, privmap, mod0e);
  const mod1 = xaRstlLowerCmod(
    (
      (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) === null))
        ? mod1a
        : xaXaoSeedExterns([cons("xa-std-proper-list-p", 1n)], mod1a)
    )
  );
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null));
  const mod1s0 = xaShakeMod(xaTrmKeepImpls(mod1u), null);
  const mod1s = (
    al_eq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u))
      ? mod1s0
      : xaCheckFnCapsMod(mod1s0, null)
  );
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaXaoEtaWrapEffpolyMod(xaInferTypesMod(mod1f));
  const localSet = xaBuildNameSet(xaCmodXcmfunord(mod1ty), null);
  const extalist1 = (
    (!(xaSbGet("xa-std-proper-list-p", localSet) === null))
      ? extalist
      : cons(cons("xa-std-proper-list-p", 1n), extalist)
  );
  const aliasMetas = xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm));
  const mvRetMap = xaXaoA64MvRetMap(ifitems, aliasMetas, new Map());
  const extSigs = xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, new Map());
  const fnLblMapExt = xaXaoA64ExtLblsLoop(extalist1, localSet, new Map());
  const topFn = xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, ("xa_top_" + objid), 0n);
  const lr = xaAirLLowerModCmodOpts(mod1ty, topFn, [("xao_" + objid), true, extSigs]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMapLoc = xaAirBuildFnLblMap(mod1ty, topFn);
  const fnLblMap0 = xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt);
  const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, mod1ty);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const uRes = xaAirXaoX64CompilePar(head(fSp), modData, fnLblMap, dataMap, cmod0b);
  const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
  const uIrs = nth(0n, uPl);
  const cmod0c1 = xaCmodUpd(nth(1n, uPl), _code, null);
  const tRes = (
    (tail(fSp) === null)
      ? xaAirOk([null, cmod0c1])
      : xaAirXaoX64CompilePar(tail(fSp), modData, fnLblMap, dataMap, cmod0c1)
  );
  const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
  const tIrs = nth(0n, tPl);
  const cmod0c = xaCmodUpd(nth(1n, tPl), _code, null);
  const hookIr = xaXaoOptHooksAirX64(localSet, forcehooks);
  const initlbl = ("xa_init_" + objid);
  const ipr = xaAirXaoX64InitIrAs(initlbl, true, cmod0c, topFn, fnLblMap);
  const mod5 = head(ipr);
  const initIr = tail(ipr);
  const btEndLbl = (objid + "xbt_end");
  const codeForms = reverse(
    xaRevPrepend(
      initIr,
      xaRevPrepend(
        hookIr,
        xaAirXaoX64FlattenIrs(tIrs, mod5, xaAsm(xaAirXaoX64FlattenIrs(uIrs, mod5, null), label(btEndLbl)))
      )
    )
  );
  const tres0 = (al_truthy(xao7P) ? xaXaoEncTextBin(codeForms) : xaXaoEncText(codeForms));
  const utePr = xaXaoExtractUserTextEnd(nth(2n, tres0), btEndLbl, null);
  const userTextEnd = head(utePr);
  const tres = [nth(0n, tres0), nth(1n, tres0), tail(utePr), nth(3n, tres0)];
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3);
  const gres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(g4)) : xaXaoEncData(reverse(g4)));
  const m1 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, null);
  const mres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(m1)) : xaXaoEncData(reverse(m1)));
  const c1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, null);
  const c2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1);
  const c3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2);
  const c4 = xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3);
  const c5 = xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4);
  const cres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(c5)) : xaXaoEncData(reverse(c5)));
  const expnames = xaExportNamesFor(mod5);
  if (al_truthy(xao7P)) {
    return xaXao7Format(objid, initlbl, null, tres, gres, mres, cres, expnames, mod5, null, userTextEnd);
  } else {
    return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd);
  }
}

/** Compile one x86-64 AIR module into text-format `XAO1`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, null, null);
}

/** Compile one x86-64 AIR module into binary `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7AirX64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true, null);
}

/**
 * Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
 * a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
 */
export function xaCompileRtXaoAirX64Fmt(xao7P: unknown): unknown {
  const rtPr = xaAirRtFullModAndLblMap("x86-64");
  const rtMod = head(rtPr);
  const rtFnLblMap = tail(rtPr);
  const cmod0 = xaCmodUpd(xaCmodNew(), _objpfx, "_rt_");
  const rtDm = xaBeX64BuildDataMapLoop(xaAirModData(rtMod), new Map());
  const rtRes = xaAirXaoX64CompilePar(xaAirModFuncs(rtMod), xaAirModData(rtMod), rtFnLblMap, rtDm, cmod0);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtIrs = nth(0n, rtPl);
  const cmod1 = xaCmodUpd(nth(1n, rtPl), _code, null);
  const needInit = (
    al_bool((!(xaCmodXcmquos(cmod1) === null))) ||
    (al_bool((!(xaCmodXcmsymord(cmod1) === null))) || al_bool((!(xaCmodXcmbigord(cmod1) === null))))
  );
  const ipr = (
    al_truthy(needInit)
      ? xaAirXaoX64InitIrAs("xa_init__rt_", null, cmod1, "", new Map())
      : cons(cmod1, null)
  );
  const cmod2 = head(ipr);
  const initIr = tail(ipr);
  const trampCode = xaAppendFast(xaAirM4bTrampolineIr(), xaAirM4bJitCompatIr());
  const rtCode0 = xaAirXaoX64FlattenIrs(rtIrs, cmod2, xaRevPrepend(trampCode, null));
  const rtCode = reverse((al_truthy(needInit) ? xaRevPrepend(initIr, rtCode0) : rtCode0));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(cmod2)), cmod2, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(cmod2)), cmod2, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(cmod2)), cmod2, g3);
  const ec1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(cmod2)), cmod2, null);
  const ec2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(cmod2)), cmod2, ec1);
  const ec3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod2)), cmod2, ec2);
  const extraC = reverse(xaRevPrepend(reverse(xaCmodXcmdata(cmod2)), ec3));
  const rtData0 = xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, null), extraC);
  const defLbls = xaAirM4bCollectDataLbls(rtCode, xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, null)));
  const jitSyms = xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
  const rtData = xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, jitSyms), extraC);
  const tres = (al_truthy(xao7P) ? xaXaoEncTextBin(rtCode) : xaXaoEncText(rtCode));
  const gres = ((g4 === null) ? [0n, "", null, null] : (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(g4)) : xaXaoEncData(reverse(g4))));
  const mres = [0n, "", null, null];
  const cres = (al_truthy(xao7P) ? xaXaoEncDataBin(rtData) : xaXaoEncData(rtData));
  if (al_truthy(xao7P)) {
    return xaXao7Format("_runtime", (al_truthy(needInit) ? "xa_init__rt_" : null), true, tres, gres, mres, cres, null, xaCmodNew(), null, 0n);
  } else {
    return xaXaoFormat("_runtime", (al_truthy(needInit) ? "xa_init__rt_" : "NONE"), tres, gres, mres, cres, null, xaCmodNew(), 0n);
  }
}

/** Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object. */
export function xaCompileRtXaoAirX64(): unknown {
  return xaCompileRtXaoAirX64Fmt(null);
}

/** Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object. */
export function xaCompileRtXao7AirX64(): unknown {
  return xaCompileRtXaoAirX64Fmt(true);
}

/** Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXaoAirX64(): unknown {
  return xaCompileXaoAirX64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao7AirX64(): unknown {
  return xaCompileXao7AirX64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoAirX64Core(forms, objid, head(u), null, tail(u));
}

/** Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7AirX64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXao7AirX64Core(forms, objid, head(u), null, tail(u));
}

/**
 * Extract the bare type-parameter symbol of a generic header entry: the entry itself for a plain parameter or an
 * `!e` effect variable, and `a` for a constrained pair `(a Ord ...)` whose tail names the traits it implements.
 */
export function xaTrmHdrTp(p: unknown): unknown {
  if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)))) {
    return head(p);
  } else {
    return p;
  }
}

/** Drop the trait constraints from a generic header tail, keeping the bare type and effect parameters in order. */
export function xaTrmHdrBareTail(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrmHdrBareTail(tail(ps), cons(xaTrmHdrTp(head(ps)), acc));
  }
}

/**
 * Rebuild a `def` header without its trait constraints, so a walker that only needs `(name a b !e)` reads the
 * same shape whether or not the source constrained the parameters.
 */
export function xaTrmHdrBare(hdr: unknown): unknown {
  if ((pairp(hdr) && symbolp(head(hdr)) && al_truthy(xaProperListP(hdr)))) {
    return cons(head(hdr), xaTrmHdrBareTail(tail(hdr), null));
  } else {
    return hdr;
  }
}

/** Test whether a top-level form head names a function definition that can appear as an impl method. */
export function xaTrmDefHeadP(hn: unknown): unknown {
  return (
    al_equal(hn, "def") ||
    (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
  );
}

/** Test whether a top-level form is a `(trait ...)` declaration. */
export function xaTrmTraitFormP(f: unknown): unknown {
  return (pairp(f) && (symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "trait")));
}

/** Test whether a top-level form is an `(impl ...)` block. */
export function xaTrmImplFormP(f: unknown): unknown {
  return (pairp(f) && (symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "impl")));
}

/**
 * Test whether an `(impl ...)` block is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
 * whose first form is a constraint list rather than the `(Trait Type)` header: a constraint list's first entry is
 * itself a pair `(a Ord)`, while an unparameterized header `(Ord i64)` starts with the bare trait symbol.
 */
export function xaTrmImplConstrainedP(f: unknown): unknown {
  return (pairp(f) && (pairp(tail(f)) && (pairp(nth(1n, f)) && pairp(head(nth(1n, f))))));
}

/**
 * The `(Trait Type)` header form of an `(impl ...)` block, skipping a Wave-T11 leading constraint list, or nil
 * when the block carries none.
 */
export function xaTrmImplHdrForm(f: unknown): unknown {
  if (al_truthy(xaTrmImplConstrainedP(f))) {
    if (pairp(tail(tail(f)))) {
      return nth(2n, f);
    } else {
      return null;
    }
  } else if (pairp(tail(f))) {
    return nth(1n, f);
  } else {
    return null;
  }
}

/**
 * The method forms of an `(impl ...)` block, skipping its header and any Wave-T11 leading constraint list, so a
 * parameterized impl lowers exactly the same methods an unparameterized one does.
 */
export function xaTrmImplMethodForms(f: unknown): unknown {
  if (al_truthy(xaTrmImplConstrainedP(f))) {
    if (pairp(tail(tail(f)))) {
      return tail(tail(tail(f)));
    } else {
      return null;
    }
  } else if (pairp(tail(f))) {
    return tail(tail(f));
  } else {
    return null;
  }
}

/** Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification. */
export function xaTrmSuperKwP(x: unknown): unknown {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(stringDowncase(al_str(x)), ":super")));
}

/**
 * Trait body entries with every `:super <spec>` pair removed, so method collection never reads a supertrait
 * specification as a method signature.
 */
export function xaTrmTraitMembers(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return reverse(acc);
  } else if (al_truthy(xaTrmSuperKwP(head(ms)))) {
    return xaTrmTraitMembers((pairp(tail(ms)) ? tail(tail(ms)) : null), acc);
  } else {
    return xaTrmTraitMembers(tail(ms), cons(head(ms), acc));
  }
}

/**
 * Supertrait names declared by the `:super <spec>` entries of a trait body (`(Eq a)` contributes `eq`), which a
 * sibling unit using the trait needs the interface of just as much as the trait's own name.
 */
export function xaTrmTraitSuperNames(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else if (al_truthy(xaTrmSuperKwP(head(ms)))) {
    const sp = (pairp(tail(ms)) ? nth(1n, ms) : null);
    const sn = ((symbolp(sp) && (!(sp === null))) ? sp : ((pairp(sp) && symbolp(head(sp)) && (!(head(sp) === null))) ? head(sp) : null));
    return xaTrmTraitSuperNames((pairp(tail(ms)) ? tail(tail(ms)) : null), ((sn === null) ? acc : cons(stringDowncase(al_str(sn)), acc)));
  } else {
    return xaTrmTraitSuperNames(tail(ms), acc);
  }
}

/**
 * The method name one trait body entry introduces: a bare signature `(cmp ((x a)) -> i64)` or generic
 * `((cmp b) ...)` names it directly, and a Wave-T11 default method `(def lt ((x a)) -> bool ...)` names it
 * through its definition header, never through the `def` keyword itself. A trait body may not use the private
 * `def-` or `defun-local` heads (`xa-tr-trait-def-head-p`), so such an entry is not read as a default method
 * here either: the trait validator rejects the whole declaration.
 */
export function xaTrmTraitMemberName(m: unknown): unknown {
  if ((pairp(m) === null)) {
    return null;
  } else if ((symbolp(head(m)) === null)) {
    if ((pairp(head(m)) && symbolp(head(head(m))) && (!(head(head(m)) === null)))) {
      return head(head(m));
    } else {
      return null;
    }
  } else if ((head(m) === null)) {
    return null;
  } else if ((al_truthy(xaTrTraitDefHeadP(stringDowncase(al_str(head(m))))) && pairp(tail(m)))) {
    const h = nth(1n, m);
    if ((symbolp(h) && (!(h === null)))) {
      return h;
    } else if ((pairp(h) && symbolp(head(h)) && (!(head(h) === null)))) {
      return head(h);
    } else {
      return null;
    }
  } else {
    return head(m);
  }
}

/**
 * Build the lowered global name `__xat_impl_<trait>_<type>_<method>` of one impl method: exactly the name Pass A
 * gives the helper (`xa-tr-impl-name`, z-encoded components), so the interface stub a sibling unit links against
 * is the very symbol the unit defines and the `__xa_impl_meta` record names.
 */
export function xaTrmImplFnName(trait: unknown, type: unknown, method: unknown): unknown {
  return xaTrImplName(trait, type, method);
}

/**
 * Test whether a name is a lowered impl method, the form tree shaking has to keep reachable from constrained
 * generics and trait calls even when only a dispatch site names it.
 */
export function xaTrmImplFnP(nm: unknown): unknown {
  return (stringp(nm) && (al_bool((al_len(nm) >= 11n)) && al_equal(al_sub(nm, 0n, 11n), "__xat_impl_")));
}

/**
 * Lowercased `(trait . type)` names of an `(impl (Ord i64) ...)` header, or nil when the header is malformed;
 * a parameterized impl type `(list a)` contributes its head name, exactly as the lowering contract spells it,
 * and a Wave-T11 leading constraint list `((a Ord))` is skipped before the header is read.
 */
export function xaTrmImplHead(f: unknown): unknown {
  const h = xaTrmImplHdrForm(f);
  if ((pairp(h) && pairp(tail(h)))) {
    const tr = head(h);
    const ty0 = nth(1n, h);
    const ty = (pairp(ty0) ? head(ty0) : ty0);
    if ((symbolp(tr) && (!(tr === null)) && symbolp(ty) && (!(ty === null)))) {
      return cons(stringDowncase(al_str(tr)), stringDowncase(al_str(ty)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Rewrite one impl method into a top-level definition of its lowered name, keeping the original definition head
 * (so a `def-` method stays module-private), the generic header tail, parameter list, return type, effects and
 * body; a malformed method yields nil so the unit's own compile diagnoses it.
 */
export function xaTrmLowerMethod(m: unknown, trait: unknown, type: unknown): unknown {
  if ((pairp(m) &&
    symbolp(head(m)) &&
    al_truthy(xaProperListP(m)) &&
    pairp(tail(m)) &&
    pairp(tail(tail(m))) &&
    al_truthy(xaTrmDefHeadP(stringDowncase(al_str(head(m))))))) {
    const hdr = nth(1n, m);
    const nm = xaDefHdrName(hdr);
    if ((nm === null)) {
      return null;
    } else {
      const lname = stringToSymbol(xaTrmImplFnName(trait, type, stringDowncase(al_str(nm))));
      const nhdr = (pairp(hdr) ? cons(lname, tail(hdr)) : lname);
      return cons(head(m), cons(nhdr, tail(tail(m))));
    }
  } else {
    return null;
  }
}

/** Lower every method of one `(impl ...)` block. */
export function xaTrmLowerImplMethods(ms: unknown, trait: unknown, type: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return reverse(acc);
  } else {
    const lw = xaTrmLowerMethod(head(ms), trait, type);
    return xaTrmLowerImplMethods(tail(ms), trait, type, ((lw === null) ? acc : cons(lw, acc)));
  }
}

/** Lower every `(impl ...)` block of a top-level form list to its `def` methods, in source order. */
export function xaTrmLowerImpls(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xaTrmLowerImpls(tail(forms), (
      al_truthy(xaTrmImplFormP(f))
        ? (() => {
          const hd = xaTrmImplHead(f);
          if ((hd === null)) {
            return acc;
          } else {
            return xaRevPrepend(xaTrmLowerImplMethods(xaTrmImplMethodForms(f), head(hd), tail(hd), null), acc);
          }
        })()
        : acc
    ));
  }
}

/**
 * Collect the method names a `(trait ...)` declaration introduces, so they become interface triggers. Wave-T11
 * `:super <spec>` entries contribute no method, and a default `(def lt ...)` method contributes `lt`.
 */
export function xaTrmTraitMethodNames(ms: unknown, acc: unknown): unknown {
  const mems = xaTrmTraitMembers(ms, null);
  return xaTrmTraitMethodNamesLoop(mems, acc);
}

/** Fold the method names of already `:super`-filtered trait body entries onto `acc`. */
export function xaTrmTraitMethodNamesLoop(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else {
    const nm = xaTrmTraitMemberName(head(ms));
    return xaTrmTraitMethodNamesLoop(tail(ms), ((nm === null) ? acc : cons(stringDowncase(al_str(nm)), acc)));
  }
}

/**
 * Collect XIF1 trigger names from every `(trait ...)` and `(impl ...)` form of a unit: the trait name, each
 * Wave-T11 `:super` supertrait name, each trait method name (default methods included) and each impl's trait
 * and type name, so a sibling unit that mentions any of them pulls this module's interface and its lowered
 * impl signatures.
 */
export function xaTrmFormTriggers(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    if (al_truthy(xaTrmTraitFormP(f))) {
      const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
      const tn = ((symbolp(hdr) && (!(hdr === null))) ? hdr : ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null))) ? head(hdr) : null));
      const acc1 = ((tn === null) ? acc : cons(stringDowncase(al_str(tn)), acc));
      const acc2 = xaTrmTraitSuperNames(tail(tail(f)), acc1);
      return xaTrmFormTriggers(tail(forms), xaTrmTraitMethodNames(tail(tail(f)), acc2));
    } else if (al_truthy(xaTrmImplFormP(f))) {
      const hd = xaTrmImplHead(f);
      return xaTrmFormTriggers(tail(forms), ((hd === null) ? acc : cons(head(hd), cons(tail(hd), acc))));
    } else {
      return xaTrmFormTriggers(tail(forms), acc);
    }
  }
}

/**
 * Keep only the lowered impl methods of a name list, the tree-shaking roots a trait call or constrained generic
 * can reach through a dispatch site no reachability scan can name.
 */
export function xaTrmImplRoots(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaTrmImplRoots(tail(names), (al_truthy(xaTrmImplFnP(head(names))) ? cons(head(names), acc) : acc));
  }
}

/**
 * Extend a module's explicit `(export ...)` roots with its lowered impl methods, so `--shake` with an export list
 * never drops an impl a constrained generic or trait call still selects. A module without an explicit export list
 * is left alone: its roots are computed from the public (or user) functions, which already cover the impls.
 */
export function xaTrmKeepImpls(mod: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  if ((exps === null)) {
    return mod;
  } else {
    const impls = xaTrmImplRoots(xaCmodXcmfunord(mod), null);
    if ((impls === null)) {
      return mod;
    } else {
      return xaCmodWithV(mod, mapPut(tail(tail(tail(mod))), 16n, xaAppendFast(exps, impls)));
    }
  }
}

/** Public shake roots of a module plus every lowered impl method it defines, private (`def-`) impls included. */
export function xaTrmPubImplRoots(mod: unknown): unknown {
  return xaAppendFast(
    xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null),
    xaTrmImplRoots(xaCmodXcmfunord(mod), null)
  );
}

/** Check whether a form's head symbol (case-insensitively) matches one of the names in `names`. */
export function xaXifHeadInP(f: unknown, names: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = stringDowncase(al_str(head(f)));
    return xaXifNameInP(hn, names);
  } else {
    return null;
  }
}

/** Linear membership test for a lowercased string in a list of head names. */
export function xaXifNameInP(hn: unknown, names: unknown): unknown {
  if ((names === null)) {
    return null;
  } else if (al_equal(hn, head(names))) {
    return true;
  } else {
    return xaXifNameInP(hn, tail(names));
  }
}

/** Filter a list of top-level forms down to those whose head symbol appears in `names`. */
export function xaXifPick(forms: unknown, names: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaXifPick(tail(forms), names, (al_truthy(xaXifHeadInP(head(forms), names)) ? cons(head(forms), acc) : acc));
  }
}

/** Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs. */
export function xaXifStripParams(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaXifStripParams(tail(ps), cons(((pairp(p) && pairp(tail(p))) ? [head(p), nth(1n, p)] : p), acc));
  }
}

/**
 * Test whether a parameter-list entry is the `&rest` marker, which names no parameter of its own: the spec after
 * it (bare `xs` or typed `(xs (list T))`) is the one bound parameter the tail contributes.
 */
export function xaXifRestMarkerP(p: unknown): unknown {
  return (symbolp(p) && (al_bool((!(p === null))) && al_equal(stringDowncase(al_str(p)), "&rest")));
}

/**
 * Count the parameters an XIF1 `S` line declares, skipping `&rest` markers so a typed `&rest (xs (list T))` tail
 * is counted once, as the definition itself binds it.
 */
export function xaXifParamCount(ps: unknown, n: unknown): unknown {
  if ((pairp(ps) === null)) {
    return n;
  } else if (al_truthy(xaXifRestMarkerP(head(ps)))) {
    return xaXifParamCount(tail(ps), n);
  } else {
    return xaXifParamCount(tail(ps), (n + 1n));
  }
}

/** Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`. */
export function xaXifParamsTypedP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if (pairp(head(ps))) {
    return true;
  } else {
    return xaXifParamsTypedP(tail(ps));
  }
}

/**
 * True for the head of a Wave-T9B length-indexed typed vector type (`(f64-vec N)` .. `(u8-vec N)`), including
 * its `!`-unique spelling. The plain `(vec T N)` form is headed by `vec`, which every caller already treats as
 * a parameterized container.
 */
export function xaXifLenvecHeadP(hs: unknown): unknown {
  return (
    al_equal(hs, "f64-vec") ||
    (
      al_equal(hs, "i64-vec") ||
      (
        al_equal(hs, "f32-vec") ||
        (
          al_equal(hs, "i32-vec") ||
          (
            al_equal(hs, "u8-vec") ||
            (
              al_equal(hs, "!f64-vec") ||
              (
                al_equal(hs, "!i64-vec") ||
                (al_equal(hs, "!f32-vec") || (al_equal(hs, "!i32-vec") || al_equal(hs, "!u8-vec")))
              )
            )
          )
        )
      )
    )
  );
}

/**
 * True for a fixed length index inside a type application: a non-negative integer literal, never a refinement
 * predicate, so `-> (f64-vec 16)` and `-> (vec i64 4)` survive an XIF1 round trip with their length intact.
 */
export function xaXifLenIndexP(x: unknown): unknown {
  return (numberp(x) && (al_bool((f64p(x) === null)) && al_bool((x >= 0n))));
}

/**
 * Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
 * `(or ...)` joins the compound type heads that are never a refinement, so a union return type survives the
 * round trip; `(pid M)` needs no entry because its module argument is a bare symbol, and adding one would stop
 * a genuine `(pid (not (null result)))` refinement from being stripped. A nested union argument
 * (`(list (or i64 str))`, `(pid (or i64 str))`) is a type too: `or` heads both a union and a refinement
 * predicate, and only the predicate mentions `result`. A length-indexed `(f64-vec 16)` .. `(u8-vec 16)` is a
 * type as well: its argument is a fixed-length integer literal, so it is never read as a refinement, while a
 * genuine refinement on such a return (`((f64-vec 16) (pred result))`) still strips to `(f64-vec 16)`.
 */
export function xaXifStripRetRef(rawret: unknown, fntpset: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null) &&
    pairp(nth(1n, rawret)) &&
    (xaXifLenIndexP(nth(1n, rawret)) === null))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const resIsTp = (al_bool((!(fntpset === null))) && al_bool((!(xaSbHasP("result", fntpset) === null))));
    const mentRes = ((resIsTp === null) ? xaRetMentionsResultP(p0) : null);
    if ((symbolp(t0) &&
      (al_equal(stringDowncase(al_str(t0)), "values") ||
        al_equal(stringDowncase(al_str(t0)), "fn") ||
        al_equal(stringDowncase(al_str(t0)), "struct") ||
        al_equal(stringDowncase(al_str(t0)), "?") ||
        al_equal(stringDowncase(al_str(t0)), "or") ||
        al_equal(stringDowncase(al_str(t0)), "tuple") ||
        al_equal(stringDowncase(al_str(t0)), "future")))) {
      return rawret;
    } else if (al_truthy(xaXifUnionTypeArgP(p0, mentRes))) {
      return rawret;
    } else if ((al_truthy(mentRes) || al_truthy(xaRetPredHeadP(p0)))) {
      return t0;
    } else {
      return rawret;
    }
  } else {
    return rawret;
  }
}

/**
 * True when the second item of a 2-element return spec is a closed union type argument rather than a
 * refinement predicate, so `-> (list (or i64 str))` keeps its element type through an XIF1 stub.
 */
export function xaXifUnionTypeArgP(p0: unknown, mentRes: unknown): unknown {
  return (
    al_bool((mentRes === null)) &&
    (pairp(p0) && (symbolp(head(p0)) && al_equal(stringDowncase(al_str(head(p0))), "or")))
  );
}

/**
 * Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect
 * vars and reading the bare parameter out of a Wave-T9C constrained pair `(a Ord ...)`.
 */
export function xaXifHdrTpset(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    const p = xaTrmHdrTp(head(ps));
    if ((symbolp(p) && (xaSymBangP(p) === null))) {
      return xaXifHdrTpset(tail(ps), xaAvlPut(stringDowncase(al_str(p)), true, acc));
    } else {
      return xaXifHdrTpset(tail(ps), acc);
    }
  }
}

/**
 * Test whether a generic function header tail declares any `!e` effect variable (a constrained `(a Ord)` pair
 * never is one: effect parameters carry no trait constraints).
 */
export function xaXifHdrHasEffvarP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if (al_truthy(xaSymBangP(xaTrmHdrTp(head(ps))))) {
    return true;
  } else {
    return xaXifHdrHasEffvarP(tail(ps));
  }
}

/** Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form. */
export function xaXifRawHasFnEffP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) &&
      symbolp(head(x)) &&
      al_equal(stringDowncase(al_str(head(x))), "fn") &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))) &&
      pairp(tail(tail(tail(x)))) &&
      al_truthy((() => {
        const ef = nth(3n, x);
        return al_or(xaSymBangP(ef), () => (pairp(ef) ? xaSymBangP(head(ef)) : null));
      })()))) {
      return true;
    } else if (pairp(x)) {
      return xaXifRawHasFnEffP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaXifRawHasFnEffP(rem);
    }
  }
}

/** Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing. */
export function xaXifEscLineRep(c: unknown): unknown {
  if (al_equal(c, 92n)) {
    return "\\\\";
  } else if (al_equal(c, 10n)) {
    return "\\n";
  } else if (al_equal(c, 13n)) {
    return "\\r";
  } else {
    return null;
  }
}

/** Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload. */
export function xaXifEscLineLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaJoinRev(cons(al_sub(s, start, n), acc));
  } else {
    const r = xaXifEscLineRep(al_at(s, i));
    if ((r === null)) {
      return xaXifEscLineLoop(s, (i + 1n), n, start, acc);
    } else {
      return xaXifEscLineLoop(s, (i + 1n), n, (i + 1n), cons(r, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing. */
export function xaXifEscLine(s: unknown): unknown {
  return xaXifEscLineLoop(s, 0n, al_len(s), 0n, null);
}

/** Return the last element of a non-empty list, or `nil` if empty. */
export function xaXifLastForm(xs: unknown): unknown {
  if ((pairp(xs) === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaXifLastForm(tail(xs));
  }
}

/** Build a list of `n` `'any` type symbols for synthesizing an untyped `(values any ...)` XIF1 return stub. */
export function xaXifMkAnys(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaXifMkAnys((n - 1n), cons(sym("any"), acc));
  }
}

/** Explicit-stack tail-recursive walker inferring a static multi-value return count (> 1) from tail expressions, or 1. */
export function xaXifBodyMvCountStk(stk: unknown): unknown {
  if ((stk === null)) {
    return 1n;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) && symbolp(head(e)))) {
      const hn = stringDowncase(al_str(head(e)));
      const args = tail(e);
      if (al_equal(hn, "values")) {
        const n = xaListLen(args);
        if ((n > 1n)) {
          return n;
        } else {
          return xaXifBodyMvCountStk(rem);
        }
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        const laste = xaXifLastForm(args);
        return xaXifBodyMvCountStk(((laste === null) ? rem : cons(laste, rem)));
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
        const laste = (pairp(tail(args)) ? xaXifLastForm(tail(args)) : null);
        return xaXifBodyMvCountStk(((laste === null) ? rem : cons(laste, rem)));
      } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
        const laste = ((pairp(tail(args)) && pairp(tail(tail(args)))) ? xaXifLastForm(tail(tail(args))) : null);
        return xaXifBodyMvCountStk(((laste === null) ? rem : cons(laste, rem)));
      } else if (al_equal(hn, "if")) {
        const s1 = (pairp(tail(tail(args))) ? cons(nth(2n, args), rem) : rem);
        const s2 = (pairp(tail(args)) ? cons(nth(1n, args), s1) : s1);
        return xaXifBodyMvCountStk(s2);
      } else {
        return xaXifBodyMvCountStk(rem);
      }
    } else {
      return xaXifBodyMvCountStk(rem);
    }
  }
}

/** Infer a static multi-value return count (> 1) from an untyped function body's tail expression, or 1 if scalar/unknown. */
export function xaXifBodyMvCount(body: unknown): unknown {
  const e = xaXifLastForm(body);
  if ((e === null)) {
    return 1n;
  } else {
    return xaXifBodyMvCountStk([e]);
  }
}

/**
 * Format a typed, generic, unique-annotated, effect-polymorphic, untyped-MV, variadic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
 * without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
 * A `&rest` definition always gets a line, typed or not: its `&rest` marker is the only record a sibling unit
 * has that the call `(g 10 20)` has to pack its extra arguments into the one rest slot of the compiled arity.
 * A Wave-T9C constrained header `(f (a Ord) !e)` is published with its constraints stripped (`(f a !e)`): the
 * stub carries the parameter and return types a caller needs, while the trait obligations are checked where the
 * generic is defined, and the interface stays the plain symbol-tail header the linker validates.
 */
export function xaXifSigLine(f: unknown, stypes: unknown, isgen: unknown): unknown {
  const hdr = nth(1n, f);
  const isgenfn = pairp(hdr);
  const hdn = xaDefHdrName(hdr);
  const sthdr = xaTrmHdrBare(hdr);
  const fname = (symbolp(hdn) ? stringDowncase(al_str(hdn)) : stringDowncase(al_str(hdr)));
  const fntpset = (al_truthy(isgenfn) ? xaXifHdrTpset(tail(hdr), null) : null);
  const params = nth(2n, f);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const hasret = head(sig);
  const rawret = (al_truthy(hasret) ? xaXifStripRetRef(nth(1n, sig), fntpset) : null);
  const hascap = nth(2n, sig);
  const rawcap = nth(3n, sig);
  const mvCnt = (al_truthy(hasret) ? 1n : xaXifBodyMvCount(nth(4n, sig)));
  if ((al_truthy(isgen) ||
    al_truthy(isgenfn) ||
    al_truthy(hasret) ||
    al_truthy(xaXifParamsTypedP(params)) ||
    (xaRestMarkerIdx(params, 0n) >= 0n))) {
    const sp = xaXifStripParams(params, null);
    const pts = xaXifParamRawTypes(sp, null);
    const rawtypes = (al_truthy(hasret) ? cons(rawret, pts) : pts);
    const keepCap = (
      al_truthy(hascap)
        ? al_or(
          (al_truthy(isgenfn) ? xaXifHdrHasEffvarP(tail(hdr)) : null),
          () => xaXifRawHasFnEffP(rawtypes)
        )
        : null
    );
    const stub = ((al_truthy(hasret) && al_truthy(keepCap)) ? [sym("def"), sthdr, sp, sym("->"), rawret, rawcap, null] : (al_truthy(hasret) ? [sym("def"), sthdr, sp, sym("->"), rawret, null] : (((mvCnt > 1n) && al_truthy(keepCap)) ? [sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xaXifMkAnys(mvCnt, null)), rawcap, null] : ((mvCnt > 1n) ? [sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xaXifMkAnys(mvCnt, null)), null] : (al_truthy(keepCap) ? [sym("def"), sthdr, sp, rawcap, null] : [sym("def"), sthdr, sp, null])))));
    return xaCat5(
      "S ",
      xaXaoEsc(fname),
      " ",
      al_str(xaXifParamCount(params, 0n)),
      (" " + xaXifEscLine(xaStdFormatSexp(stub)) + "\n")
    );
  } else if ((mvCnt > 1n)) {
    const sp = xaXifStripParams(params, null);
    const stub = [sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xaXifMkAnys(mvCnt, null)), null];
    return xaCat5(
      "S ",
      xaXaoEsc(fname),
      " ",
      al_str(xaXifParamCount(params, 0n)),
      (" " + xaXifEscLine(xaStdFormatSexp(stub)) + "\n")
    );
  } else {
    return null;
  }
}

/**
 * Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator, recording every
 * seen name (even untyped) so later redefinitions shadow earlier typed signatures; a malformed (dotted or too-short)
 * definition is skipped here so the unit's own compile reports it with the frontend diagnostic.
 */
export function xaXifSigLines(defs: unknown, stypes: unknown, isgen: unknown, seen: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return cons(acc, seen);
  } else if ((xaXifDefShapeOkP(head(defs)) === null)) {
    return xaXifSigLines(tail(defs), stypes, isgen, seen, acc);
  } else {
    const f = head(defs);
    const nm = stringDowncase(al_str(xaDefHdrName(nth(1n, f))));
    if (al_truthy(xaSbGet(nm, seen))) {
      return xaXifSigLines(tail(defs), stypes, isgen, seen, acc);
    } else {
      const ln = xaXifSigLine(f, stypes, isgen);
      const seen1 = xaSbPut(nm, true, seen);
      if ((ln === null)) {
        return xaXifSigLines(tail(defs), stypes, isgen, seen1, acc);
      } else {
        return xaXifSigLines(tail(defs), stypes, isgen, seen1, cons(ln, acc));
      }
    }
  }
}

/**
 * Tests that a `def`/`defun` form is a proper list with a header, a proper parameter list (`()` included), and a body
 * tail, the only shape `xa-xif-sig-line` can stub without walking a dotted list or a bare-symbol parameter list.
 */
export function xaXifDefShapeOkP(f: unknown): unknown {
  return (
    al_truthy(xaProperListP(f))
      ? (pairp(tail(f)) ? (pairp(tail(tail(f))) ? xaProperListP(nth(2n, f)) : null) : null)
      : null
  );
}

/** Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list. */
export function xaXifVariantNames(vmeta: unknown, acc: unknown): unknown {
  if ((vmeta === null)) {
    return acc;
  } else {
    return xaXifVariantNames(tail(vmeta), cons(stringDowncase(al_str(head(head(vmeta)))), acc));
  }
}

/** Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines. */
export function xaXifMetaTriggers(metas: unknown, acc: unknown): unknown {
  if ((metas === null)) {
    return acc;
  } else {
    const m = head(metas);
    if ((al_equal(head(m), sym("__xa_mod_meta")) || al_equal(head(m), sym("__xa_data_base")))) {
      return xaXifMetaTriggers(tail(metas), acc);
    } else if (al_equal(head(m), sym("__xa_data_meta"))) {
      return xaXifMetaTriggers(tail(metas), xaXifVariantNames(nth(3n, m), cons(stringDowncase(al_str(nth(1n, m))), acc)));
    } else {
      return xaXifMetaTriggers(tail(metas), cons(stringDowncase(al_str(nth(1n, m))), acc));
    }
  }
}

/** Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names. */
export function xaXifDefTriggers(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    return xaXifDefTriggers(tail(defs), cons(stringDowncase(al_str(xaDefHdrName(nth(1n, head(defs))))), acc));
  }
}

/** Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas. */
export function xaXifModTriggers(forms: unknown, seen: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(seen, acc);
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)))) {
      const mp = stringDowncase(al_str(nth(1n, f)));
      if ((xaAvlGet(mp, seen) === null)) {
        return xaXifModTriggers(tail(forms), xaAvlPut(mp, true, seen), cons(("mod:" + mp), acc));
      } else {
        return xaXifModTriggers(tail(forms), seen, acc);
      }
    } else {
      return xaXifModTriggers(tail(forms), seen, acc);
    }
  }
}

/** Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened. */
export function xaXifSlashModTriggers(names: unknown, seen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    const sl = stringFind(nm, "/", 0n);
    if (((sl > 0n) && (xaAvlGet(al_sub(nm, 0n, sl), seen) === null))) {
      const mp = al_sub(nm, 0n, sl);
      return xaXifSlashModTriggers(tail(names), xaAvlPut(mp, true, seen), cons(("mod:" + mp), acc));
    } else {
      return xaXifSlashModTriggers(tail(names), seen, acc);
    }
  }
}

/** Format expanded struct/data metadata forms as `M <meta>` XIF1 lines. */
export function xaXifMetaLines(metas: unknown, acc: unknown): unknown {
  if ((metas === null)) {
    return acc;
  } else {
    return xaXifMetaLines(tail(metas), cons(("M " + xaXifEscLine(xaStdFormatSexp(head(metas))) + "\n"), acc));
  }
}

/** Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line. */
export function xaXifJoinNames(ns: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  if ((ns === null)) {
    return acc;
  } else {
    return xaXifJoinNames(tail(ns), cons((" " + xaXaoEsc(head(ns))), acc));
  }
}

/**
 * Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction;
 * a dotted form list keeps its tail so the module expander reports the malformed `module` form itself.
 */
export function xaXifStripForms(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else if ((pairp(forms) === null)) {
    return xaRevPrepend(acc, forms);
  } else {
    return xaXifStripForms(tail(forms), cons(xaXifStripDef(head(forms)), acc));
  }
}

/** Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction. */
export function xaXifStripDef(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = stringDowncase(al_str(head(f)));
    if ((al_equal(hn, "def") || al_equal(hn, "defun"))) {
      if ((pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f)))))) {
        const tail_2 = tail(tail(tail(f)));
        const sig = xaSplitDefunSig(tail_2);
        if ((al_truthy(head(sig)) && al_truthy(nth(2n, sig)))) {
          return [head(f), nth(1n, f), nth(2n, f), sym("->"), nth(1n, sig), nth(3n, sig), null];
        } else if (al_truthy(head(sig))) {
          return [head(f), nth(1n, f), nth(2n, f), sym("->"), nth(1n, sig), null];
        } else if (al_truthy(nth(2n, sig))) {
          return [head(f), nth(1n, f), nth(2n, f), nth(3n, sig), null];
        } else {
          return [head(f), nth(1n, f), nth(2n, f), null];
        }
      } else {
        return f;
      }
    } else if ((al_equal(hn, "module") && pairp(tail(f)))) {
      return cons(head(f), cons(nth(1n, f), xaXifStripForms(tail(tail(f)), null)));
    } else if ((al_equal(hn, "impl") && pairp(tail(f)))) {
      return cons(head(f), cons(nth(1n, f), xaXifStripForms(tail(tail(f)), null)));
    } else {
      return f;
    }
  } else {
    return f;
  }
}

/** Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking. */
/** @caps !jit */
export function xaXaoIface(forms0: unknown): unknown {
  return xaXaoIfaceCore(forms0, null, null, true, null);
}

/**
 * Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
 * unit's own compile will see, so its struct/data metas use cross-unit aliases, type names and the linker's ADT
 * tag-base pins exactly as compiled. Pins alone (no sibling metas) repeat the isolated, provisional derivation.
 */
/** @caps !jit */
export function xaXaoIfaceWith(forms0: unknown, extforms: unknown): unknown {
  const _shape = (
    ((extforms === null) || (pairp(extforms) && (tail(extforms) === null)))
      ? true
      : (() => { throw new Error("Malformed XAO extforms"); })()
  );
  const items = (pairp(extforms) ? head(extforms) : null);
  const _ok = xaXaoChkIfitems(items);
  const ifm = xaXifPickItemMetas(items, null);
  return xaXaoIfaceCore(forms0, ifm, xaXifPickDbasePins(items, null), al_bool((ifm === null)), null);
}

/**
 * Module-expands a module-using unit's body-stripped forms for its interface, after the whole-program frontend scan
 * (`xa-fe-scan-forms-opts`) so a malformed form such as `(def f x -> i64 1)` inside a module gets the whole-program
 * diagnostic instead of reaching (and crashing) the module rewriter, which trusts the shapes that scan enforces.
 */
export function xaXifExpandModForms(forms0: unknown, ifm: unknown, partial: unknown): unknown {
  const _fe = xaFeScanFormsOpts(forms0, null);
  return xaExpandModulesIfOpt(xaXifStripForms(forms0, null), ifm, partial);
}

/** Collects all lowercased symbol names appearing inside a raw type expression tree into an AVL set. */
export function xaXifCollectTypeSyms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      return xaXifCollectTypeSyms(rem, ((x === null) ? acc : xaAvlPut(stringDowncase(al_str(x)), true, acc)));
    } else if (pairp(x)) {
      return xaXifCollectTypeSyms(cons(head(x), cons(tail(x), rem)), acc);
    } else {
      return xaXifCollectTypeSyms(rem, acc);
    }
  }
}

/** Collects all type symbol names referenced in parameter or return annotations of exported `udefs` so opaque private structs/ADTs stay typecheckable. */
export function xaXifUdefsSigTypes(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const f = head(defs);
    if (al_truthy(xaXifDefShapeOkP(f))) {
      return xaXifUdefsSigTypes(tail(defs), xaXifCollectTypeSyms(xaXifStubRawTypes(f), acc));
    } else {
      return xaXifUdefsSigTypes(tail(defs), acc);
    }
  }
}

/**
 * Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table,
 * and `pins` (linker `__xa_data_base` forms) fix the tag bases of the unit's own `data` declarations.
 */
/** @caps !jit */
export function xaXaoIfaceCore(forms0: unknown, ifm: unknown, pins: unknown, partial: unknown, xmeP: unknown): unknown {
  const tp0 = (al_truthy(xmeP) ? xaModXaoPrivmeta(forms0) : cons(forms0, null));
  const forms0b = head(tp0);
  const _pgchk = xaUmacChkPrognDefmacroLoop(xaUmacTagForms(forms0b, null, null));
  const hasMac = xaUmacHasDefmacroP(forms0b);
  const hasMod = (al_truthy(hasMac) ? null : xaModHasFormsP(forms0b));
  const mforms0 = (al_truthy(hasMac) ? xaExpandProgramIf(forms0b, ifm) : (al_truthy(hasMod) ? xaXifExpandModForms(forms0b, ifm, partial) : forms0b));
  const uif = (al_truthy(xaModHasFormsP(forms0b)) ? xaModUnitIface(forms0b, ifm) : cons(null, null));
  const modMetas = head(uif);
  const privmap = (
    (tail(tp0) === null)
      ? tail(uif)
      : xaModPrivUnion(xaAvlKeysStk([tail(tp0)], null), tail(tp0), tail(uif))
  );
  const tares = xaTaXifExpandIf(mforms0, ifm);
  const mforms = head(tares);
  const tmetas = tail(tares);
  const sd0 = xaXifPick(mforms, ["struct", "defstruct", "data"], null);
  const sd = (al_truthy(hasMac) ? sd0 : xaNormVecLits(sd0));
  const init = (al_truthy(partial) ? xaAvlPut("__xif_partial_fields", true, null) : null);
  const seed = xaMacSeedMetas(xaAppendFast(ifm, pins), init, null);
  const alltp = tail(xaAvlGet("__all_tparams", seed));
  const stbl = xaMacCollectBodies(sd, xaMacCollectHdrs(sd, seed, alltp));
  const exp = xaMacExpandTopLoop(sd, stbl, cons(1n, null), null);
  const sdmetas = xaXifPick(exp, ["__xa_struct_meta", "__xa_data_meta"], null);
  const mod1 = xaScanPreMetas(sdmetas, xaCmodNew());
  const tt = xaCmodTyptbl(mod1);
  const stypes = ((tt === null) ? null : head(tail(tt)));
  const gdefs0 = xaXifPick(exp, ["defun"], null);
  const _rsv = xaXaoChkReservedDefs(xaAppendFast(mforms, gdefs0));
  const gpub = xaModFilterPubDefs(gdefs0, privmap, null, null);
  const gdefs = head(gpub);
  const gpubSet = tail(gpub);
  const gpubKeys = ((privmap === null) ? null : xaAvlKeysStk([gpubSet], null));
  const udefs0 = xaXifPick(mforms, ["def", "defun"], null);
  const implDefs0 = xaXifPick(xaTrmLowerImpls(mforms, null), ["def", "defun"], null);
  const implDefs = ((privmap === null) ? implDefs0 : head(xaModFilterPubDefs(implDefs0, privmap, null, null)));
  const udefs = ((implDefs === null) ? udefs0 : xaAppendFast(udefs0, implDefs));
  const sigTypes = ((privmap === null) ? null : xaXifUdefsSigTypes(udefs, null));
  const pubMetas = xaModFilterPubMetas(xaAppendFast(tmetas, sdmetas), privmap, gpubSet, gpubKeys, sigTypes, null);
  const metas = xaAppendFast(
    modMetas,
    xaAppendFast(pubMetas, xaXifPubTraitMetas(xaTrMetas(mforms), privmap, sigTypes, null))
  );
  const r1 = xaXifSigLines(reverse(udefs), stypes, null, null, null);
  const r2 = xaXifSigLines(reverse(gdefs), stypes, true, tail(r1), head(r1));
  const trigs0 = xaTrmFormTriggers(mforms, xaXifDefTriggers(gdefs, xaXifMetaTriggers(pubMetas, null)));
  const mtrig = xaXifModTriggers(forms0b, null, trigs0);
  const trigs = xaXifSlashModTriggers(trigs0, head(mtrig), tail(mtrig));
  const tline = xaJoinRev(cons("\n", xaXifJoinNames(trigs, ["T"])));
  const mlines = xaXifMetaLines(metas, null);
  return xaJoinRev(xaRevPrepend(reverse(head(r2)), xaRevPrepend(reverse(mlines), [tline, "XIF1\n"])));
}

/**
 * Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
 * Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
 */
export function xaXifItemKindP(it: unknown, kind: unknown): unknown {
  return (pairp(it) && (symbolp(head(it)) && al_equal(stringDowncase(al_str(head(it))), kind)));
}

/**
 * Extract the list of raw `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` forms from XIF interface items (the
 * linker's `__xa_data_base` tag pins are left to `xa-xif-pick-dbase-pins`).
 */
export function xaXifPickItemMetas(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    return xaXifPickItemMetas(tail(items), (
      (al_truthy(xaXifItemKindP(it, "xif-meta")) && (!al_truthy(xaXifDbasePinItemP(it))))
        ? cons(nth(1n, it), acc)
        : acc
    ));
  }
}

/** Check whether an interface item is a linker `(xif-meta (__xa_data_base ...))` ADT tag-base pin. */
export function xaXifDbasePinItemP(it: unknown): unknown {
  const m = nth(1n, it);
  return (pairp(m) && (symbolp(head(m)) && al_equal(stringDowncase(al_str(head(m))), "__xa_data_base")));
}

/**
 * Extract the `(__xa_data_base "name" base)` pins the linker computed so this unit's own `data` declarations take the
 * same tag bases as in a whole-program build of the manifest.
 */
export function xaXifPickDbasePins(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    return xaXifPickDbasePins(tail(items), (
      (al_truthy(xaXifItemKindP(it, "xif-meta")) && al_truthy(xaXifDbasePinItemP(it)))
        ? cons(nth(1n, it), acc)
        : acc
    ));
  }
}

/** Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map. */
export function xaXifRecordXu(name: unknown, pu: unknown, mod: unknown): unknown {
  const umask = xaXaoPuMask(pu, 0n, 0n);
  if ((umask > 0n)) {
    const k = (" ?xu " + stringDowncase(name));
    const nglobs = xaSbPut(k, umask, xaCmodXcmglobs(mod));
    return xaCmodUpd(mod, _globs, nglobs);
  } else {
    return mod;
  }
}

/**
 * Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
 * A Wave-T9B length-indexed vector (`(f64-vec 16)` .. `(u8-vec 16)`, and their `!`-unique spellings) counts:
 * its fixed length is part of the signature a sibling unit must see, so the raw form has to be recorded.
 * `(vec T N)` needs no entry of its own, as `vec` is already a parameterized head.
 */
export function xaXifRawHasParamP(stk: unknown, stypes: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) && symbolp(head(x)) && pairp(tail(x)))) {
      const hs = stringDowncase(al_str(head(x)));
      if ((al_equal(hs, "vec") ||
        al_equal(hs, "!vec") ||
        al_equal(hs, "list") ||
        al_equal(hs, "pvec") ||
        al_equal(hs, "map") ||
        al_equal(hs, "!map") ||
        al_equal(hs, "pair") ||
        al_equal(hs, "slice") ||
        al_equal(hs, "fn") ||
        al_equal(hs, "?") ||
        al_equal(hs, "tuple") ||
        al_equal(hs, "future") ||
        al_equal(hs, "values"))) {
        return true;
      } else if (al_truthy(xaXifLenvecHeadP(hs))) {
        return true;
      } else if (al_equal(hs, "struct")) {
        return xaXifRawHasParamP(rem, stypes);
      } else {
        const tm = ((stypes === null) ? null : xaSbGetVal((" ?typmeta:" + hs), stypes));
        if (((!(tm === null)) && (nth(0n, tm) > 0n))) {
          return true;
        } else {
          return xaXifRawHasParamP(xaRevPrepend(tail(x), rem), stypes);
        }
      }
    } else if (pairp(x)) {
      return xaXifRawHasParamP(cons(head(x), cons(tail(x), rem)), stypes);
    } else {
      return xaXifRawHasParamP(rem, stypes);
    }
  }
}

/** Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed). */
export function xaXifRecordGfn(fname: unknown, rawptypes: unknown, rawret: unknown, hasret: unknown, fntps: unknown, needGen: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st0 = ((tt === null) ? null : head(tail(tt)));
  const st1 = (
    ((al_truthy(needGen) || (!(fntps === null))) &&
      ((st0 === null) || (xaSbGet(" ?has_gen", st0) === null)))
      ? xaSbPut(" ?has_gen", true, st0)
      : st0
  );
  if (((st1 === null) || (xaSbGet(" ?has_gen", st1) === null))) {
    return mod;
  } else {
    const st2 = xaSbPut((" ?gfn:" + fname), cons(rawptypes, (al_truthy(hasret) ? rawret : null)), st1);
    const st3 = ((fntps === null) ? st2 : xaSbPut((" ?gfntp:" + fname), fntps, st2));
    return xaCmodSetTyptbl(mod, [ft, st3]);
  }
}

/**
 * Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
 * (strictly: an unknown bare name is not assumed to be a struct).
 */
export function xaXifTypeKnownP(rawt: unknown, stypes: unknown, fntpset: unknown): unknown {
  return xaIsTypeExprLoop([cons(rawt, null)], stypes, true, fntpset, true, true);
}

/**
 * Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
 * struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
 * an alias name as a struct.
 */
export function xaXifChkKnownType(rawt: unknown, stypes: unknown, fntpset: unknown, name: unknown): unknown {
  if (al_truthy(xaXifTypeKnownP(rawt, stypes, fntpset))) {
    return true;
  } else {
    throw new Error(("Link error: interface of " + (name + (" references unknown type " + xaStdFormatSexp(rawt)))));
  }
}

/**
 * Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a string-spelled type
 * (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
 */
export function xaXifSanitizeParams(ps: unknown, stypes: unknown, fntpset: unknown, name: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if (((pairp(p) && pairp(tail(p))) === null)) {
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(p, acc));
    } else if (stringp(nth(1n, p))) {
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(head(p), acc));
    } else {
      const _ok = xaXifChkKnownType(nth(1n, p), stypes, fntpset, name);
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(p, acc));
    }
  }
}

/** Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module. */
export function xaXifApplySigIf(name: unknown, stub0: unknown, ifm: unknown, mod: unknown): unknown {
  const stub = (
    (ifm === null)
      ? stub0
      : (() => {
        const ex = xaExpandTypeAliasesIf([stub0], ifm);
        if (pairp(ex)) {
          return head(ex);
        } else {
          return stub0;
        }
      })()
  );
  const tt0 = xaCmodTyptbl(mod);
  const stypes = ((tt0 === null) ? null : head(tail(tt0)));
  const hdr = (pairp(tail(stub)) ? nth(1n, stub) : null);
  const isgenfn = pairp(hdr);
  const hinfo = (al_truthy(isgenfn) ? xaParseFnHdr(hdr, "Function error") : null);
  const fntps = (al_truthy(isgenfn) ? nth(2n, hinfo) : null);
  const fneff = (al_truthy(isgenfn) ? nth(3n, hinfo) : null);
  const fntpset = ((fntps === null) ? null : xaStrListToAvl(fntps, null));
  const effset = ((fneff === null) ? null : xaStrListToAvl(fneff, null));
  const rawparams = nth(2n, stub);
  const pu = xaParseParamUniques(rawparams, null, null);
  const params = xaXifSanitizeParams(rawparams, stypes, fntpset, name, null);
  const pr = xaParseTypedParamsTp(params, stypes, fntpset, null, null, null, null, null);
  const sig = xaSplitDefunSig(tail(tail(tail(stub))));
  const rawret0 = (
    al_truthy(head(sig))
      ? head(xaSplitRetRefinementTp(nth(1n, sig), stypes, true, fntpset))
      : null
  );
  const retOk = (
    al_truthy(head(sig))
      ? ((!stringp(rawret0)) ? xaXifChkKnownType(rawret0, stypes, fntpset, name) : null)
      : null
  );
  const rawret = (al_truthy(retOk) ? rawret0 : null);
  const rtype = (al_truthy(retOk) ? xaNormTypeValIn(rawret, stypes, true, fntpset, true) : 0n);
  const runiq = (
    (al_truthy(head(sig)) && al_truthy(xaTypeIsUniqueP(rawret0)))
      ? xaTypeUniqueBase(rawret0)
      : null
  );
  const sname = (al_truthy(isgenfn) ? al_str(head(hdr)) : (symbolp(hdr) ? al_str(hdr) : name));
  const rawptypes = nth(4n, pr);
  const _effok = xaValidateFnTypeEffs((al_truthy(retOk) ? cons(rawret, rawptypes) : rawptypes), effset);
  const cres = (al_truthy(nth(2n, sig)) ? xaParseFnCapSpecIn(nth(3n, sig), effset) : null);
  const fneffdecl = ((cres === null) ? null : nth(1n, cres));
  const needGen = (
    al_truthy(isgenfn)
      ? isgenfn
      : (
        (!(fneff === null))
          ? true
          : (
            (!(fneffdecl === null))
              ? true
              : xaXifRawHasParamP((al_truthy(retOk) ? cons(rawret, rawptypes) : rawptypes), stypes)
          )
      )
  );
  const mod1 = xaXifRecordXu(name, head(pu), xaScanRecordFnmeta(sname, cons(tail(pu), head(pu)), runiq, null, mod));
  const mod2 = xaXifPutExtft(name, nth(1n, pr), rtype, nth(2n, pr), mod1);
  const mod3 = (al_equal(sname, name) ? mod2 : xaXifPutExtft(sname, nth(1n, pr), rtype, nth(2n, pr), mod2));
  const mod4 = xaXifRecordGfn(name, rawptypes, rawret, retOk, fntps, needGen, mod3);
  const mod5 = (
    al_equal(sname, name)
      ? mod4
      : xaXifRecordGfn(sname, rawptypes, rawret, retOk, fntps, needGen, mod4)
  );
  const mod6 = xaScanRecordFneff(name, fneff, fneffdecl, mod5);
  const ridx = xaRestMarkerIdx(rawparams, 0n);
  const mod7 = ((ridx < 0n) ? mod6 : xaXifRecordRest(name, ridx, mod6));
  if (al_equal(sname, name)) {
    return mod7;
  } else {
    const mod8 = xaScanRecordFneff(sname, fneff, fneffdecl, mod7);
    if ((ridx < 0n)) {
      return mod8;
    } else {
      return xaXifRecordRest(sname, ridx, mod8);
    }
  }
}

/**
 * Record an imported sibling's `&rest` arity under `" ?rest:<name>"` and queue the name in `" ?rest_ext"`,
 * the list `xa-rstl-lower-cmod` reads so a cross-unit variadic call packs exactly like a same-file one.
 */
export function xaXifRecordRest(name: unknown, ridx: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  const st1 = xaSbPut((" ?rest:" + name), ridx, st);
  return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?rest_ext", cons(name, xaSbGetVal(" ?rest_ext", st1)), st1)]);
}

/** Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table. */
export function xaXifPutExtft(name: unknown, ptypes: unknown, rtype: unknown, hastyp: unknown, mod: unknown): unknown {
  if ((al_truthy(hastyp) || (!(al_equal(rtype, 0n))))) {
    const tt = xaCmodTyptbl(mod);
    const ft = ((tt === null) ? null : head(tt));
    const st = ((tt === null) ? null : head(tail(tt)));
    const old = (() => {
      const h = xaSbGet(" ?extft", st);
      if ((h === null)) {
        return null;
      } else {
        return tail(h);
      }
    })();
    return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)]);
  } else {
    return mod;
  }
}

/**
 * Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
 * `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
 */
export function xaXifApplySigsLoop(items: unknown, ifm: unknown, mod: unknown): unknown {
  if ((items === null)) {
    return mod;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      return xaXifApplySigsLoop(tail(items), ifm, xaXifApplySigIf(nth(1n, it), nth(3n, it), ifm, mod));
    } else if (al_truthy(xaXifItemKindP(it, "xif-ustd"))) {
      return xaXifApplySigsLoop(tail(items), ifm, xaScanPreMarkUserStd(nth(1n, it), mod));
    } else {
      return xaXifApplySigsLoop(tail(items), ifm, mod);
    }
  }
}

/** Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types. */
export function xaXifStubRawTypes(stub: unknown): unknown {
  const ps = (pairp(tail(tail(stub))) ? nth(2n, stub) : null);
  const sig = xaSplitDefunSig((pairp(tail(tail(stub))) ? tail(tail(tail(stub))) : null));
  const pts = xaXifParamRawTypes(ps, null);
  if ((al_truthy(head(sig)) && (!(stringp(nth(1n, sig)))))) {
    return cons(nth(1n, sig), pts);
  } else {
    return pts;
  }
}

/** Collects the declared raw types of a stub parameter list (non-string annotations only). */
export function xaXifParamRawTypes(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && (!(stringp(nth(1n, head(ps))))))) {
    return xaXifParamRawTypes(tail(ps), cons(nth(1n, head(ps)), acc));
  } else {
    return xaXifParamRawTypes(tail(ps), acc);
  }
}

/**
 * Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
 * whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
 */
export function xaXifSigsNeedGenP(items: unknown, ifm: unknown, stypes: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      const stub0 = nth(3n, it);
      const stub = (
        (ifm === null)
          ? stub0
          : (() => {
            const ex = xaExpandTypeAliasesIf([stub0], ifm);
            if (pairp(ex)) {
              return head(ex);
            } else {
              return stub0;
            }
          })()
      );
      const hdr = (pairp(tail(stub)) ? nth(1n, stub) : null);
      if ((pairp(hdr) || al_truthy(xaXifRawHasParamP(xaXifStubRawTypes(stub), stypes)))) {
        return true;
      } else {
        return xaXifSigsNeedGenP(tail(items), ifm, stypes);
      }
    } else {
      return xaXifSigsNeedGenP(tail(items), ifm, stypes);
    }
  }
}

/**
 * Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
 * BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
 */
export function xaXifPreMarkGen(items: unknown, ifm: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((!(st === null)) && al_truthy(xaSbHasP(" ?has_gen", st)))) {
    return mod;
  } else if (al_truthy(xaXifSigsNeedGenP(items, ifm, st))) {
    return xaScanPreMarkGen(mod);
  } else {
    return mod;
  }
}

/**
 * Expand built-in macros (`struct`/`data`/type aliases) against sibling metas and the linker's ADT tag-base pins,
 * localize module-private generated struct/data helpers, enforce reserved stdlib names on expanded defs (unless
 * compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
 */
export function xaXifScanUnit(forms: unknown, objid: unknown, items: unknown, ifm: unknown, privmap: unknown, mod: unknown): unknown {
  const _pchk = xaCheckPureSyntax(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModulesIf(forms, ifm) : forms);
  const xforms0 = xaExpandMacrosSeeded(mforms, xaAppendFast(ifm, xaXifPickDbasePins(items, null)));
  const xforms = xaModLocalizePrivDefs(xforms0, privmap, null);
  const _rsv = (al_equal(objid, "std_") ? true : xaXaoChkReservedDefs(xforms));
  const aliasMetas = xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm));
  const __th_1 = mod;
  const __th_2 = xaScanPreMetas(ifm, __th_1);
  const __th_3 = xaXifPreMarkGen(items, aliasMetas, __th_2);
  const __th_4 = xaScanPreMetas(xforms, __th_3);
  const __th_5 = xaScanTopRaw(xforms, __th_4);
  return xaXifApplySigsLoop(items, aliasMetas, __th_5);
}

/** Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing. */
export function xaUxdWsP(ch: bigint): boolean {
  return (al_equal(ch, 32n) || (al_equal(ch, 9n) || al_equal(ch, 13n)));
}

/** Advance an index past leading horizontal whitespace in a daemon manifest line. */
export function xaUxdSkipWsL(s: string, i: bigint, end: bigint): bigint {
  if ((i >= end)) {
    return i;
  } else if (al_truthy(xaUxdWsP(al_at(s, i)))) {
    return xaUxdSkipWsL(s, (i + 1n), end);
  } else {
    return i;
  }
}

/** Trim trailing horizontal whitespace from a daemon manifest line. */
export function xaUxdTrimWsR(s: string, l0: bigint, i: bigint): bigint {
  if ((i <= l0)) {
    return i;
  } else if (al_truthy(xaUxdWsP(al_at(s, (i - 1n))))) {
    return xaUxdTrimWsR(s, l0, (i - 1n));
  } else {
    return i;
  }
}

/** Join a base directory and relative file path for daemon manifest resolution. */
export function xaUxdJoinPath(dir: string, rel: string): string {
  if (al_equal(dir, ".")) {
    return rel;
  } else if (al_equal(dir, "/")) {
    return ("/" + rel);
  } else {
    return (dir + ("/" + rel));
  }
}

/** Check via `sys-stat` whether a path exists and is a regular non-directory file. */
/** @caps !fs-ro */
export function xaUxdRegfileP(p: unknown): unknown {
  const st = sysStat(p);
  if ((st === null)) {
    return null;
  } else {
    return al_bool((nth(3n, st) === null));
  }
}

/** Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files. */
/** @caps !fs-ro */
export function xaUxdManLoop(text: unknown, pos: unknown, n: unknown, mdir: unknown, acc: unknown): unknown {
  if ((pos >= n)) {
    return cons(true, reverse(acc));
  } else {
    const nl = stringFind(text, "\n", pos);
    const rawEnd = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : (nl + 1n));
    const l0 = xaUxdSkipWsL(text, pos, rawEnd);
    const l1 = xaUxdTrimWsR(text, l0, rawEnd);
    if (((l0 >= l1) || al_equal(al_at(text, l0), 35n))) {
      return xaUxdManLoop(text, nxt, n, mdir, acc);
    } else {
      const entry = al_sub(text, l0, l1);
      const fpath = (al_equal(al_at(entry, 0n), 47n) ? entry : xaUxdJoinPath(mdir, entry));
      if ((xaUxdRegfileP(fpath) === null)) {
        return cons(null, ("manifest entry not found: " + entry));
      } else {
        const pforms = xaStdParseLisp(readFile(fpath));
        return xaUxdManLoop(text, nxt, n, mdir, xaRevPrepend(pforms, acc));
      }
    }
  }
}

/** Load and parse all source files listed in a compiler-daemon manifest file. */
/** @caps !fs-ro */
export function xaUxdReadManifest(mpath: unknown, cwd: unknown): unknown {
  if ((xaUxdRegfileP(mpath) === null)) {
    return cons(null, ("manifest file not found: " + mpath));
  } else {
    const text = readFile(mpath);
    return xaUxdManLoop(text, 0n, al_len(text), cwd, null);
  }
}

/** Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed. */
export function xaUxdOneLineLoop(s: string, i: bigint, n: bigint, acc: XaCompStrList): string {
  if ((i >= n)) {
    return xaJoinRev(acc);
  } else {
    const c = al_at(s, i);
    const p = ((al_equal(c, 10n) || al_equal(c, 13n)) ? " " : al_sub(s, i, (i + 1n)));
    return xaUxdOneLineLoop(s, (i + 1n), n, cons(p, acc));
  }
}

/** Sanitize an arbitrary message string into a single-line daemon response. */
export function xaUxdOneLine(s: string): string {
  return xaUxdOneLineLoop(s, 0n, al_len(s), null);
}

/** Write a bounded-timeout reply to a client Unix socket fd and close it. */
/** @caps !net */
export function xaUxdReplyClose(cfd: unknown, msg: unknown): unknown {
  const _ = unixWriteBounded(cfd, msg, 2000n);
  return unixClose(cfd);
}

/** Verify a single capability token requested for daemon eval is empty or `none`. */
export function xaUxdEvalCapSafeP(c: string): boolean {
  return (al_equal(c, "") || al_equal(c, "none"));
}

/** Verify every comma-separated capability token in a daemon eval request is safe (`none`). */
export function xaUxdEvalCapsListOkP(xs: XaCompStrList): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaUxdEvalCapSafeP(head(xs)))) {
    return xaUxdEvalCapsListOkP(tail(xs));
  } else {
    return null;
  }
}

/** Reject any daemon `(eval ...)` request asking for capabilities beyond `none`. */
export function xaUxdEvalCapsOkP(caps: unknown): unknown {
  if ((caps === null)) {
    return true;
  } else if (stringp(caps)) {
    if ((al_equal(caps, "") || al_equal(caps, "none"))) {
      return true;
    } else {
      return xaUxdEvalCapsListOkP(xaSplitComma(caps));
    }
  } else {
    return null;
  }
}

/** Check that a daemon compile request path is a non-empty absolute path starting with `/`. */
export function xaUxdAbsolutePathP(path: unknown): unknown {
  return (stringp(path) && (al_bool((al_len(path) > 0n)) && al_equal(al_at(path, 0n), 47n)));
}

/**
 * Validate a 13- or 14-element `compile-v2` daemon request (compiler binary fingerprint and absolute paths) and
 * read/parse its source or manifest.
 */
/** @caps !fs */
export function xaUxdReadCompileReq(req: unknown, fingerprint: unknown): unknown {
  const rlen = xaListLen(req);
  if ((((!(al_equal(rlen, 13n))) && (!(al_equal(rlen, 14n)))) ||
    (!(al_equal(nth(11n, req), fingerprint))))) {
    return cons(null, "bad compile request or compiler identity mismatch");
  } else {
    const srcPath = nth(1n, req);
    const outPath = nth(2n, req);
    const isMan = nth(9n, req);
    if (((xaUxdAbsolutePathP(srcPath) === null) ||
      (xaUxdAbsolutePathP(outPath) === null) ||
      (xaUxdAbsolutePathP(nth(12n, req)) === null))) {
      return cons(null, "bad compile paths");
    } else if (al_truthy(isMan)) {
      return xaUxdReadManifest(srcPath, nth(12n, req));
    } else if ((xaUxdRegfileP(srcPath) === null)) {
      return cons(null, "file not found");
    } else {
      return cons(true, xaStdParseLisp(readFile(srcPath)));
    }
  }
}

/**
 * Compile the `(forms . privmap)` of `xa-expand-user-macros-try` for a daemon `compile-v2` request through the AIR
 * x86-64 pipeline (request caps, shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold
 * `alien` build) and write the ELF.
 */
/** @caps (!jit !try !fs) */
export function xaUxdHandleCompileAir(fpm: unknown, req: unknown): unknown {
  const caps = nth(3n, req);
  const traceFn = nth(8n, req);
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const tcRaw = xaNthSafe(13n, req);
  const tcMode = (al_eq(tcRaw, sym("strict")) ? sym("strict") : ((!(tcRaw === null)) ? true : null));
  const cmod = xaAirPrepCmodTc(head(fpm), ((caps === null) ? "all" : caps), nth(4n, req), nth(10n, req), nth(5n, req), nth(6n, req), nth(7n, req), tfn, true, tcMode, ((tail(fpm) === null) ? true : tail(fpm)));
  const packed = xaCompileAirM4bCmodElf(cmod, nth(10n, req));
  const _ = xaWriteElfRaw(nth(2n, req), packed);
  return ("OK " + (al_str(head(packed)) + "\n"));
}

/** Error payload of a failed `xa-try` (or an error message) as text. */
export function xaUxdErrText(v: unknown): unknown {
  if (stringp(v)) {
    return v;
  } else {
    return formatSexp(v);
  }
}

/** Single-line `ERR <msg>` daemon reply for an error payload. */
export function xaUxdErrLine(v: unknown): unknown {
  return ("ERR " + (xaUxdOneLine(xaUxdErrText(v)) + "\n"));
}

/** Compile a prepared request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line. */
/** @caps (!jit !try !fs) */
export function xaUxdCompileAirReply(req: unknown, fpm: unknown): unknown {
  const res = xaTry(
    (() => {
      return xaUxdHandleCompileAir(fpm, req);
    })
  );
  if (al_equal(al_at(res, 0n), sym("ok"))) {
    return al_at(res, 1n);
  } else {
    return xaUxdErrLine(al_at(res, 1n));
  }
}

/** Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`). */
export function xaUxdEvalParse(req: unknown): unknown {
  const rlen = xaListLen(req);
  if (((!(al_equal(rlen, 7n))) && (!(al_equal(rlen, 8n))))) {
    return cons(null, "bad eval request");
  } else {
    const formsRaw = nth(1n, req);
    const fnName = nth(2n, req);
    const argsRaw = nth(3n, req);
    const caps = nth(4n, req);
    const mbRaw = nth(5n, req);
    const msRaw = nth(6n, req);
    const tcRaw = xaNthSafe(7n, req);
    const tcMode = (al_eq(tcRaw, sym("strict")) ? sym("strict") : ((!(tcRaw === null)) ? true : null));
    if ((stringp(fnName) === null)) {
      return cons(null, "bad eval fn name");
    } else if ((xaUxdEvalCapsOkP(caps) === null)) {
      return cons(null, "eval daemon forbids requested capability");
    } else {
      const maxBytes = ((numberp(mbRaw) && (mbRaw > 0n)) ? ((mbRaw > 67108864n) ? 67108864n : mbRaw) : 1048576n);
      const maxSteps = ((numberp(msRaw) && (msRaw > 0n)) ? ((msRaw > 10000000n) ? 10000000n : msRaw) : 1000000n);
      const forms = (stringp(formsRaw) ? xaStdParseLisp(formsRaw) : formsRaw);
      const args = (
        stringp(argsRaw)
          ? (
            (al_equal(argsRaw, "") || al_equal(argsRaw, "()"))
              ? null
              : (() => {
                const ap = xaStdParseLisp(argsRaw);
                if ((ap === null)) {
                  return null;
                } else {
                  return head(ap);
                }
              })()
          )
          : argsRaw
      );
      return cons(true, [forms, fnName, args, ((caps === null) ? "none" : caps), maxBytes, maxSteps, tcMode]);
    }
  }
}

/** Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`. */
/** @caps !jit */
export function xaUxdRunEval(line: unknown): unknown {
  const parsed = xaStdParseLisp(line);
  if (((pairp(head(parsed)) === null) ||
    al_truthy(tail(parsed)) ||
    (!(al_eq(head(head(parsed)), sym("eval")))))) {
    return "ERR bad eval request";
  } else {
    const p = xaUxdEvalParse(head(parsed));
    if ((head(p) === null)) {
      return ("ERR " + tail(p));
    } else {
      const spec = tail(p);
      const res = xaJitSandbox(
        nth(0n, spec),
        nth(1n, spec),
        nth(2n, spec),
        nth(3n, spec),
        nth(4n, spec),
        nth(5n, spec)
      );
      if (al_equal(al_at(res, 0n), sym("ok"))) {
        return ("OK " + xaUxdOneLine(formatSexp(al_at(res, 1n))));
      } else {
        const value = al_at(res, 1n);
        return ("ERR " + xaUxdOneLine((stringp(value) ? value : formatSexp(value))));
      }
    }
  }
}

/** Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin. */
/** @caps (!io !jit) */
export function xaUxdEvalWorker(): unknown {
  return xaUxdRunEval(readLine());
}

/** Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`). */
export function xaUxdEvalTcMode(line: string): unknown {
  const pres = xaStdParseLispTry(line);
  if ((!(al_eq(al_at(pres, 0n), sym("ok"))))) {
    return null;
  } else {
    const parsed = al_at(pres, 1n);
    if ((pairp(head(parsed)) && (tail(parsed) === null) && al_eq(head(head(parsed)), sym("eval")))) {
      const v = xaNthSafe(7n, head(parsed));
      if (al_eq(v, sym("strict"))) {
        return sym("strict");
      } else if ((!(v === null))) {
        return true;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely. */
/** @caps (!exec !net) */
export function xaUxdHandleEval(cfd: unknown, line: string): unknown {
  const tcm = xaUxdEvalTcMode(line);
  const cmd = (al_eq(tcm, sym("strict")) ? "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" : ((!(tcm === null)) ? "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" : "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"));
  const res = sysExec(["/bin/sh", "-c", cmd], (line + "\n"));
  const out = head(tail(res));
  if ((al_equal(head(res), 0n) && (al_len(out) > 0n) && (al_len(out) <= 262144n))) {
    return xaUxdReplyClose(cfd, (xaUxdOneLine(out) + "\n"));
  } else {
    return xaUxdReplyClose(cfd, "ERR eval worker failed or exceeded a resource limit\n");
  }
}

/**
 * Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try`, read its sources
 * and expand user macros: `(t req forms . privmap)` or `(nil . err-msg)`.
 */
/** @caps (!try !fs !jit) */
export function xaUxdPrepCompile(line: string, fingerprint: unknown): unknown {
  const pres = xaStdParseLispTry(line);
  if ((!(al_eq(al_at(pres, 0n), sym("ok"))))) {
    return cons(null, "parse error");
  } else {
    const parsed = al_at(pres, 1n);
    if ((!(pairp(head(parsed)) && (tail(parsed) === null) && al_eq(head(head(parsed)), sym("compile-v2"))))) {
      return cons(null, "bad compile request");
    } else {
      const req = head(parsed);
      const rres = xaTry(
        (() => {
          return xaUxdReadCompileReq(req, fingerprint);
        })
      );
      if ((!(al_equal(al_at(rres, 0n), sym("ok"))))) {
        return cons(null, xaUxdErrText(al_at(rres, 1n)));
      } else if ((head(al_at(rres, 1n)) === null)) {
        return cons(null, tail(al_at(rres, 1n)));
      } else {
        const ures = xaExpandUserMacrosTry(tail(al_at(rres, 1n)));
        if ((head(ures) === null)) {
          return ures;
        } else {
          return cons(true, cons(req, tail(ures)));
        }
      }
    }
  }
}

/**
 * Handle the control commands of one request line (`(ping)`, `(identity)`, `(eval ...)`, oversized and unknown
 * requests reply and return t; `(quit)` replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
 */
/** @caps (!exec !net) */
export function xaUxdDispatchControl(cfd: unknown, line: unknown, fingerprint: unknown): unknown {
  if (al_equal(line, "(ping)")) {
    const _ = xaUxdReplyClose(cfd, "PONG\n");
    return true;
  } else if (al_equal(line, "(identity)")) {
    const _ = xaUxdReplyClose(cfd, ("PONG " + (fingerprint + "\n")));
    return true;
  } else if (al_equal(line, "(quit)")) {
    const _ = xaUxdReplyClose(cfd, "BYE\n");
    return null;
  } else if ((al_len(line) > 65535n)) {
    const _ = xaUxdReplyClose(cfd, "ERR daemon request too large\n");
    return true;
  } else if (al_truthy(stringEqAt(line, 0n, "(eval "))) {
    const _ = xaUxdHandleEval(cfd, line);
    return true;
  } else if (al_truthy(stringEqAt(line, 0n, "(compile-v2 "))) {
    return sym("compile");
  } else {
    const _ = xaUxdReplyClose(cfd, "ERR unknown command\n");
    return true;
  }
}

/** Route one daemon request: control and eval commands plus compiles; returns nil after `(quit)`. */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdDispatchAir(cfd: unknown, line: unknown, fingerprint: unknown): unknown {
  const ctl = xaUxdDispatchControl(cfd, line, fingerprint);
  if ((!(al_eq(ctl, sym("compile"))))) {
    return ctl;
  } else {
    const pr = xaUxdPrepCompile(line, fingerprint);
    const _ = xaUxdReplyClose(cfd, (
      al_truthy(head(pr))
        ? xaUxdCompileAirReply(head(tail(pr)), tail(tail(pr)))
        : xaUxdErrLine(tail(pr))
    ));
    return true;
  }
}

/** Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0. */
/** @caps (!net !fs) */
export function xaUxdShutdown(lfd: unknown, sockPath: unknown): unknown {
  const _ = unixClose(lfd);
  const _2 = sysUnlink(sockPath);
  return 0n;
}

/** Accept loop of the warm compile daemon: serve one bounded request line per connection until `(quit)`. */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdLoopAir(lfd: unknown, sockPath: unknown, fingerprint: unknown): unknown {
  const cfd = unixAccept(lfd);
  if ((cfd === null)) {
    return xaUxdShutdown(lfd, sockPath);
  } else {
    const line = unixReadLineBounded(cfd, 65535n, 2000n);
    if (((line === null) || al_equal(al_len(line), 0n))) {
      const _ = unixClose(cfd);
      return xaUxdLoopAir(lfd, sockPath, fingerprint);
    } else if (al_truthy(xaUxdDispatchAir(cfd, line, fingerprint))) {
      return xaUxdLoopAir(lfd, sockPath, fingerprint);
    } else {
      return xaUxdShutdown(lfd, sockPath);
    }
  }
}

/** Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`. */
/** @caps !exec */
export function xaUxdSelfFingerprint(): unknown {
  const identity = sysExec(["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "");
  if ((!(al_equal(head(identity), 0n)))) {
    throw new Error("could not fingerprint running compiler");
  } else {
    const fp = head(tail(identity));
    return al_sub(fp, 0n, (al_len(fp) - 1n));
  }
}

/**
 * Warm compiler daemon (`alien --daemon-start`): listens on `sock-path` and serves AIR x86-64 compiles, evals and
 * control requests.
 */
/** @caps (!exec !net !try !fs !jit) */
export function xaUnixDaemonServeAir(sockPath: unknown): unknown {
  const fingerprint = xaUxdSelfFingerprint();
  const lfd = unixListen(sockPath);
  if ((lfd === null)) {
    throw new Error(("unix-listen failed: " + sockPath));
  } else {
    return xaUxdLoopAir(lfd, sockPath, fingerprint);
  }
}

/** Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed). */
export function xaLeanNat(n: unknown): unknown {
  if ((numberp(n) && (n >= 0n))) {
    return al_str(n);
  } else {
    return "999";
  }
}

/** Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel). */
export function xaLeanInt(n: unknown): unknown {
  if ((numberp(n) === null)) {
    return "18446744073709551616";
  } else if ((n < 0n)) {
    return xaCat3("(", al_str(n), ")");
  } else {
    return al_str(n);
  }
}

/** Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed. */
export function xaLeanPushInvalid(op: unknown, acc: unknown): unknown {
  return cons((".invalidOp " + xaLeanNat(op)), acc);
}

/** Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement. */
export function xaLeanPushBr(op: unknown, lbl: unknown, nextva: unknown, tbl: unknown, acc: unknown): unknown {
  const dst = xaSbGetVal(lbl, tbl);
  if ((dst === null)) {
    return xaLeanPushInvalid(op, acc);
  } else {
    const rel = (dst - nextva);
    return cons(xaCat4(".branchRel ", xaLeanNat(op), " ", xaLeanInt(rel)), acc);
  }
}

/** Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement. */
export function xaLeanPushBr8(op: unknown, lbl: unknown, nextva: unknown, tbl: unknown, acc: unknown): unknown {
  const dst = xaSbGetVal(lbl, tbl);
  if ((dst === null)) {
    return xaLeanPushInvalid(op, acc);
  } else {
    const rel = (dst - nextva);
    return cons(xaCat4(".branchRel8 ", xaLeanNat(op), " ", xaLeanInt(rel)), acc);
  }
}

/** Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices. */
export function xaLeanPushRegreg(op: unknown, dst: unknown, src: unknown, acc: unknown): unknown {
  return cons(xaCat5(".regReg ", xaLeanNat(op), " ", xaLeanNat(dst), (" " + xaLeanNat(src))), acc);
}

/** Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement. */
export function xaLeanPushRegmem(op: unknown, reg: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".regMem ", xaLeanNat(op), " ", xaLeanNat(reg), " ");
  return cons(xaCat4(p1, xaLeanNat(base), " ", xaLeanInt(disp)), acc);
}

/**
 * Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
 * `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
 */
export function xaLeanPushMemimm(op: unknown, base: unknown, disp: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".memImm32 ", xaLeanNat(op), " ", xaLeanNat(base), " ");
  return cons(xaCat4(p1, xaLeanInt(disp), " ", xaLeanInt(imm)), acc);
}

/** Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement. */
export function xaLeanPushSib(op: unknown, reg: unknown, base: unknown, idx: unknown, scale: unknown, disp: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".sibOp ", xaLeanNat(op), " ", xaLeanNat(reg), " ");
  const p2 = xaCat5(xaLeanNat(base), " ", xaLeanNat(idx), " ", xaLeanNat(scale));
  return cons(xaCat4(p1, p2, " ", xaLeanInt(disp)), acc);
}

/** Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices. */
export function xaLeanPushVex(op: unknown, dst: unknown, src1: unknown, src2: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".vexOp ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons(xaCat4(p1, xaLeanNat(src1), " ", xaLeanNat(src2)), acc);
}

/** Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate. */
export function xaLeanPushVeximm(op: unknown, dst: unknown, src: unknown, imm8: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".vexImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons(xaCat4(p1, xaLeanNat(src), " ", xaLeanNat(imm8)), acc);
}

/** Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction. */
export function xaLeanPushAluimm(op: unknown, dst: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".aluImm32 ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons((p1 + xaLeanInt(imm)), acc);
}

/** Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction. */
export function xaLeanPushShiftimm(op: unknown, dst: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".shiftImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons((p1 + xaLeanInt(imm)), acc);
}

/** Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move. */
export function xaLeanPushMovimm(dst: unknown, imm: unknown, acc: unknown): unknown {
  return cons(xaCat4(".movImm64 ", xaLeanNat(dst), " ", xaLeanInt(imm)), acc);
}

/**
 * Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations
 * (`setcc r8` / `movzx r32, r8` / `bswap r32` as one-register `.regReg`; `lea` with base+index*2^scale+disp32 as `.sibOp`;
 * `vmovapd ymm, ymm` as a two-register `.vexOp`; `mov qword gs:[disp32], imm32` as a base-0 `.memImm32`).
 */
export function xaLeanInstChecks(ins: unknown, va: unknown, tbl: unknown, acc: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 21n:
    case 46n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 52n:
    case 53n:
    case 54n:
    case 55n:
    case 68n:
    case 75n:
    case 103n:
    case 104n:
    case 105n:
    {
      return acc;
    }
    case 47n:
    {
      if ((!(al_truthy(xaSbHasP(nth(1n, ins), tbl))))) {
        return xaLeanPushInvalid(47n, acc);
      } else {
        return acc;
      }
    }
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 29n:
    case 30n:
    case 37n:
    case 56n:
    case 69n:
    case 78n:
    case 139n:
    case 79n:
    case 80n:
    case 82n:
    case 83n:
    case 84n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 92n:
    case 93n:
    case 94n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 132n:
    case 133n:
    case 152n:
    case 153n:
    case 154n:
    case 156n:
    case 158n:
    case 159n:
    case 160n:
    case 163n:
    case 168n:
    {
      return xaLeanPushRegreg(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 2n:
    case 14n:
    case 38n:
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 135n:
    case 143n:
    {
      return xaLeanPushRegmem(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 3n:
    case 39n:
    case 72n:
    case 73n:
    case 74n:
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 136n:
    case 144n:
    case 151n:
    {
      return xaLeanPushRegmem(op, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 4n:
    {
      return xaLeanPushMovimm(nth(1n, ins), nth(2n, ins), acc);
    }
    case 142n:
    {
      return xaLeanPushMemimm(142n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 5n:
    {
      return xaLeanPushBr(5n, nth(2n, ins), (va + 6n), tbl, acc);
    }
    case 6n:
    {
      return xaLeanPushBr8(6n, nth(2n, ins), (va + 2n), tbl, acc);
    }
    case 7n:
    {
      return xaLeanPushBr(7n, nth(1n, ins), (va + 5n), tbl, acc);
    }
    case 8n:
    {
      return xaLeanPushBr8(8n, nth(1n, ins), (va + 2n), tbl, acc);
    }
    case 9n:
    {
      return xaLeanPushBr(9n, nth(1n, ins), (va + 5n), tbl, acc);
    }
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 70n:
    {
      return xaLeanPushAluimm(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 15n:
    case 16n:
    {
      const a1 = xaLeanPushRegreg(op, nth(1n, ins), nth(1n, ins), acc);
      return xaLeanPushBr(op, nth(2n, ins), (va + 7n), tbl, a1);
    }
    case 17n:
    {
      const a1 = xaLeanPushRegreg(17n, nth(2n, ins), nth(2n, ins), acc);
      return xaLeanPushBr(17n, nth(1n, ins), (va + 7n), tbl, a1);
    }
    case 18n:
    case 19n:
    case 57n:
    case 58n:
    case 59n:
    case 60n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 67n:
    case 138n:
    {
      return xaLeanPushRegreg(op, nth(1n, ins), nth(1n, ins), acc);
    }
    case 20n:
    {
      return xaLeanPushAluimm(20n, 0n, nth(1n, ins), acc);
    }
    case 34n:
    case 35n:
    case 36n:
    case 137n:
    {
      return xaLeanPushShiftimm(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 40n:
    {
      return xaLeanPushSib(40n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 0n, xaIdxDisp(ins), acc);
    }
    case 41n:
    {
      return xaLeanPushSib(41n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 0n, xaIdxDisp(ins), acc);
    }
    case 42n:
    {
      return xaLeanPushSib(42n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 120n:
    {
      return xaLeanPushSib(120n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 43n:
    {
      return xaLeanPushSib(43n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 44n:
    {
      return xaLeanPushSib(44n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 45n:
    {
      return xaLeanPushSib(45n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 71n:
    {
      return xaLeanPushAluimm(71n, nth(2n, ins), nth(1n, ins), acc);
    }
    case 76n:
    case 145n:
    {
      return xaLeanPushRegreg(op, nth(2n, ins), nth(3n, ins), acc);
    }
    case 148n:
    {
      return xaLeanPushSib(148n, nth(1n, ins), nth(2n, ins), nth(3n, ins), nth(4n, ins), nth(5n, ins), acc);
    }
    case 77n:
    {
      const a1 = xaLeanPushRegreg(77n, nth(1n, ins), nth(2n, ins), acc);
      return xaLeanPushAluimm(77n, nth(1n, ins), nth(3n, ins), a1);
    }
    case 108n:
    case 109n:
    case 110n:
    case 113n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 161n:
    case 162n:
    {
      return xaLeanPushVex(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 112n:
    case 155n:
    case 157n:
    {
      return xaLeanPushVeximm(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 164n:
    {
      return xaLeanPushVex(164n, nth(1n, ins), nth(2n, ins), nth(2n, ins), acc);
    }
    case 140n:
    {
      return xaLeanPushRegreg(140n, nth(2n, ins), nth(2n, ins), acc);
    }
    case 141n:
    {
      return xaLeanPushRegreg(141n, nth(1n, ins), nth(1n, ins), acc);
    }
    case 150n:
    {
      return xaLeanPushMemimm(150n, 0n, nth(1n, ins), nth(2n, ins), acc);
    }
    default:
    {
      return xaLeanPushInvalid(op, acc);
    }
  }
}

/** Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items. */
export function xaLeanCollectIrRaw(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const va = al_wrap((vbase + pos));
    const nacc = xaLeanInstChecks(ins, va, tbl, acc);
    return xaLeanCollectIrRaw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc);
  }
}

/** Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime. */
export function xaLeanCollectRtVexLoop(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const op = head(ins);
    if ((((op >= 106n) && (op <= 135n)) ||
      (op === 142n) ||
      ((op >= 151n) && (op <= 163n)) ||
      ((op >= 40n) && (op <= 45n)))) {
      const va = al_wrap((vbase + pos));
      const nacc = xaLeanInstChecks(ins, va, tbl, acc);
      return xaLeanCollectRtVexLoop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc);
    } else {
      return xaLeanCollectRtVexLoop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc);
    }
  }
}

/** Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal. */
export function xaLeanFmtItemsLoop(items: unknown, first: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return xaJoinRev(cons("  ]\n", acc));
  } else {
    const pfx = (al_truthy(first) ? "  [ " : "  , ");
    return xaLeanFmtItemsLoop(tail(items), null, cons(xaCat3(pfx, head(items), "\n"), acc));
  }
}

/** Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty). */
export function xaLeanFmtChecks(items: unknown): unknown {
  if ((items === null)) {
    return "  []\n";
  } else {
    return xaLeanFmtItemsLoop(items, true, null);
  }
}

/** Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`. */
export function xaLeanFormatLiveIr(items: unknown): unknown {
  const hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n";
  const body = xaLeanFmtChecks(items);
  const ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n";
  return xaCat3(hdr, body, ftr);
}

/** Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions. */
export function xaIrSexpEscLoop(s: unknown, i: unknown, start: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if ((acc === null)) {
      return xaCat3("\"", s, "\"");
    } else {
      const tail_2 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return xaJoinRev(cons("\"", tail_2));
    }
  } else {
    const c = al_at(s, i);
    const esc = (() => {
      switch (c) {
        case 92n:
        {
          return "\\\\";
        }
        case 34n:
        {
          return "\\\"";
        }
        case 10n:
        {
          return "\\n";
        }
        case 13n:
        {
          return "\\r";
        }
        case 9n:
        {
          return "\\t";
        }
        default:
        {
          return null;
        }
      }
    })();
    if ((esc === null)) {
      return xaIrSexpEscLoop(s, al_wrap((i + 1n)), start, n, acc);
    } else {
      const a1 = ((acc === null) ? cons("\"", acc) : acc);
      const a2 = ((start < i) ? cons(al_sub(s, start, i), a1) : a1);
      return xaIrSexpEscLoop(s, al_wrap((i + 1n)), al_wrap((i + 1n)), n, cons(esc, a2));
    }
  }
}

/** Serialize a string as a double-quoted escaped S-expression literal. */
export function xaIrSexpEsc(s: unknown): unknown {
  return xaIrSexpEscLoop(s, 0n, 0n, al_len(s), null);
}

/** Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text. */
export function xaIrSexpArg(v: unknown): unknown {
  if (numberp(v)) {
    return al_str(v);
  } else if (stringp(v)) {
    return xaIrSexpEsc(v);
  } else if ((v === null)) {
    return "nil";
  } else if (al_eq(v, true)) {
    return "t";
  } else if (symbolp(v)) {
    return al_str(v);
  } else {
    return xaIrSexpEsc(al_str(v));
  }
}

/** Format remaining operands of an instruction with 4+ arguments into an S-expression line. */
export function xaIrSexpArgsLoop(args: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return xaJoinRev(cons(")\n", acc));
  } else {
    return xaIrSexpArgsLoop(tail(args), cons(xaIrSexpArg(head(args)), cons(" ", acc)));
  }
}

/** Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length). */
export function xaIrSexpInst(ins: unknown): unknown {
  const op = head(ins);
  if ((op === 48n)) {
    const arg = nth(1n, ins);
    const n = (stringp(arg) ? al_len(arg) : (numberp(arg) ? arg : 0n));
    return xaCat3("(48 ", al_str(n), ")\n");
  } else {
    const args = tail(ins);
    if ((args === null)) {
      return xaCat3("(", al_str(op), ")\n");
    } else {
      const a0 = xaIrSexpArg(head(args));
      const r1 = tail(args);
      if ((r1 === null)) {
        return xaCat5("(", al_str(op), " ", a0, ")\n");
      } else {
        const a1 = xaIrSexpArg(head(r1));
        const r2 = tail(r1);
        if ((r2 === null)) {
          return xaCat4(xaCat4("(", al_str(op), " ", a0), " ", a1, ")\n");
        } else {
          const a2 = xaIrSexpArg(head(r2));
          const r3 = tail(r2);
          if ((r3 === null)) {
            return xaCat4(xaCat4("(", al_str(op), " ", a0), xaCat3(" ", a1, " "), a2, ")\n");
          } else {
            return xaIrSexpArgsLoop(args, cons(al_str(op), cons("(", null)));
          }
        }
      }
    }
  }
}

/** Serialize a list of IR instructions into an S-expression list body. */
export function xaIrSexpListLoop(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    return xaIrSexpListLoop(tail(insts), cons(xaIrSexpInst(head(insts)), acc));
  }
}

/** Serialize an IR instruction sequence as a parenthesized S-expression list. */
export function xaIrSexpList(insts: unknown): unknown {
  if ((insts === null)) {
    return "()";
  } else {
    return xaIrSexpListLoop(insts, cons("(\n", null));
  }
}

/** Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests). */
export function xaAssembleRawIrElf(codeinsts: unknown): unknown {
  return xaEmitElfPacked(codeinsts, null, 0n);
}

/** Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`. */
/** @caps !fs-rw */
export function xaEmitRawIrGasTo(codeinsts: unknown, outPath: unknown): unknown {
  const txt = xaEmitGas(codeinsts, null, 0n);
  const _ = writeFile(outPath, txt);
  return "OK";
}

/** Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word). */
export function xaEncChunkLen(ch: unknown): unknown {
  if (stringp(ch)) {
    return al_len(ch);
  } else if ((ch < 0n)) {
    return (0n - ch);
  } else {
    return (ch >> 56n);
  }
}

/** Sum the encoded byte lengths of all chunks produced for a single IR instruction. */
export function xaEncChunksLen(chs: unknown, acc: unknown): unknown {
  if ((chs === null)) {
    return acc;
  } else {
    return xaEncChunksLen(tail(chs), (acc + xaEncChunkLen(head(chs))));
  }
}

/** Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`. */
export function xaCheckEncSizesLoop(insts: unknown, pos: unknown, codeend: unknown, tbl: unknown, idx: unknown): unknown {
  if ((insts === null)) {
    if ((!(al_equal(pos, codeend)))) {
      throw new Error(xaCat4("enc-size total mismatch: pos=", al_str(pos), " codeend=", al_str(codeend)));
    } else {
      return ("OK:" + al_str(idx));
    }
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const va = (4194304n + pos);
    const chs = xaEncInstRaw(ins, va, tbl, null);
    const actual = xaEncChunksLen(chs, 0n);
    if ((!(al_equal(actual, sz)))) {
      throw new Error(xaCat5(
  xaCat4("enc-size mismatch at idx=", al_str(idx), " op=", al_str(head(ins))),
  " expected=",
  al_str(sz),
  " actual=",
  al_str(actual)
));
    } else {
      return xaCheckEncSizesLoop(tail(insts), (pos + sz), codeend, tbl, (idx + 1n));
    }
  }
}

/** Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence. */
export function xaCheckEncSizes(codeinsts: unknown): unknown {
  const ninsts = xaNormInsts(codeinsts);
  const rel = xaRelaxCodeChunk(ninsts, 176n, 4194304n, null);
  const codeend = head(rel);
  const tbl1 = nth(1n, rel);
  const rcode = nth(2n, rel);
  return xaCheckEncSizesLoop(rcode, 176n, codeend, tbl1, 0n);
}

/** Check whether an S-expression form is a `(defmacro ...)` definition. */
export function xaUmacFormIsDefmacroP(f: unknown): unknown {
  return (pairp(f) && (symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "defmacro")));
}

/** Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition. */
export function xaUmacHasDefmacroLoop(stk: unknown): unknown {
  if ((pairp(stk) === null)) {
    return null;
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      return true;
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)) &&
      pairp(tail(tail(f))))) {
      return xaUmacHasDefmacroLoop(xaModPushAny(tail(tail(f)), rem));
    } else {
      return xaUmacHasDefmacroLoop(rem);
    }
  }
}

/** Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion. */
export function xaUmacHasDefmacroP(forms: unknown): unknown {
  return xaUmacHasDefmacroLoop(forms);
}

/** Push all elements of a vector literal onto a symbol-scanning worklist. */
export function xaUmacPushVec(v: unknown, i: unknown, n: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    return xaUmacPushVec(v, (i + 1n), n, cons(al_at(v, i), stk));
  }
}

/** Check whether a symbol name begins with the expander's reserved `__xam_` prefix. */
export function xaUmacXamPfxP(s: unknown): unknown {
  return (
    al_bool((al_len(s) >= 6n)) &&
    (
      al_bool((al_at(s, 0n) === 95n)) &&
      (al_bool((al_at(s, 1n) === 95n)) && al_equal(al_sub(stringDowncase(s), 0n, 6n), "__xam_"))
    )
  );
}

/** Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter. */
export function xaUmacXamPreDigitsP(low: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(low, i);
    if (al_equal(c, 95n)) {
      return (al_bool((i > 7n)) && al_bool(((i + 1n) < n)));
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaUmacXamPreDigitsP(low, (i + 1n), n);
    } else {
      return null;
    }
  }
}

/** Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol. */
export function xaUmacXamPreP(s: unknown): unknown {
  const low = stringDowncase(s);
  const n = al_len(low);
  return (
    (n >= 10n)
      ? (al_equal(al_sub(low, 0n, 7n), "__xam_p") ? xaUmacXamPreDigitsP(low, 7n, n) : null)
      : null
  );
}

/** Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders). */
export function xaUmacXamBadP(s: unknown, allowPre: unknown): unknown {
  return (
    al_truthy(xaUmacXamPfxP(s))
      ? (al_bool((allowPre === null)) || al_bool((xaUmacXamPreP(s) === null)))
      : null
  );
}

/** Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol. */
export function xaUmacChkNoXamIn(stk: unknown, allowPre: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_truthy(xaUmacXamBadP(al_str(e), allowPre))) {
        throw new Error(("Forbidden internal macro symbol in user code: " + al_str(e)));
      } else {
        return xaUmacChkNoXamIn(rem, allowPre);
      }
    } else if (pairp(e)) {
      return xaUmacChkNoXamIn(cons(head(e), cons(tail(e), rem)), allowPre);
    } else if (vecp(e)) {
      return xaUmacChkNoXamIn(xaUmacPushVec(e, 0n, al_len(e), rem), allowPre);
    } else {
      return xaUmacChkNoXamIn(rem, allowPre);
    }
  }
}

/** Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting. */
export function xaUmacChkNoXamPreOnly(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_truthy(xaUmacXamPreP(al_str(e)))) {
        throw new Error(("Forbidden internal macro symbol in user code: " + al_str(e)));
      } else {
        return xaUmacChkNoXamPreOnly(rem);
      }
    } else if (pairp(e)) {
      return xaUmacChkNoXamPreOnly(cons(head(e), cons(tail(e), rem)));
    } else if (vecp(e)) {
      return xaUmacChkNoXamPreOnly(xaUmacPushVec(e, 0n, al_len(e), rem));
    } else {
      return xaUmacChkNoXamPreOnly(rem);
    }
  }
}

/** Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`). */
export function xaUmacCapAtomP(x: unknown): unknown {
  return (symbolp(x) && (al_bool((al_len(al_str(x)) > 1n)) && al_equal(al_at(al_str(x), 0n), 33n)));
}

/** Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header. */
export function xaUmacCapSpecP(x: unknown): unknown {
  return al_or(xaUmacCapAtomP(x), () => (pairp(x) ? xaUmacCapAtomP(head(x)) : null));
}

/** Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine. */
export function xaUmacReservedP(hn: unknown): unknown {
  return (
    al_equal(hn, "nil") ||
    (
      al_equal(hn, "t") ||
      (
        al_equal(hn, "quote") ||
        (
          al_equal(hn, "quasiquote") ||
          (
            al_equal(hn, "unquote") ||
            (
              al_equal(hn, "unquote-splicing") ||
              (
                al_equal(hn, "if") ||
                (
                  al_equal(hn, "cond") ||
                  (
                    al_equal(hn, "case") ||
                    (
                      al_equal(hn, "match") ||
                      (
                        al_equal(hn, "recv-match") ||
                        (
                          al_equal(hn, "let") ||
                          (
                            al_equal(hn, "let*") ||
                            (
                              al_equal(hn, "par-let") ||
                              (
                                al_equal(hn, "mv-let") ||
                                (
                                  al_equal(hn, "bind") ||
                                  (
                                    al_equal(hn, "lambda") ||
                                    (
                                      al_equal(hn, "progn") ||
                                      (
                                        al_equal(hn, "and") ||
                                        (
                                          al_equal(hn, "or") ||
                                          (
                                            al_equal(hn, "def") ||
                                            (
                                              al_equal(hn, "defun") ||
                                              (
                                                al_equal(hn, "def-") ||
                                                (
                                                  al_equal(hn, "defun-local") ||
                                                  (
                                                    al_equal(hn, "defmacro") ||
                                                    (
                                                      al_equal(hn, "struct") ||
                                                      (
                                                        al_equal(hn, "defstruct") ||
                                                        (
                                                          al_equal(hn, "data") ||
                                                          (
                                                            al_equal(hn, "type") ||
                                                            (
                                                              al_equal(hn, "trait") ||
                                                              (
                                                                al_equal(hn, "impl") ||
                                                                (
                                                                  al_equal(hn, "module") ||
                                                                  (
                                                                    al_equal(hn, "import") ||
                                                                    (
                                                                      al_equal(hn, "export") ||
                                                                      (
                                                                        al_equal(hn, "law") ||
                                                                        (
                                                                          al_equal(hn, "bidi-law") ||
                                                                          (
                                                                            al_equal(hn, "verify-theorem") ||
                                                                            (
                                                                              al_equal(hn, "requires") ||
                                                                              (
                                                                                al_equal(hn, "ensures") ||
                                                                                (
                                                                                  al_equal(hn, "decreases") ||
                                                                                  (
                                                                                    al_equal(hn, "setq") ||
                                                                                    (
                                                                                      al_equal(hn, "defvar") ||
                                                                                      (
                                                                                        al_equal(hn, "while") ||
                                                                                        (
                                                                                          al_equal(hn, "with-arena") ||
                                                                                          (
                                                                                            al_equal(hn, "catch-return") ||
                                                                                            (
                                                                                              al_equal(hn, "return-val") ||
                                                                                              (
                                                                                                al_equal(hn, "values") ||
                                                                                                (
                                                                                                  al_equal(hn, "future") ||
                                                                                                  (
                                                                                                    al_equal(hn, "map") ||
                                                                                                    (
                                                                                                      al_equal(hn, "->>") ||
                                                                                                      (
                                                                                                        (al_bool((al_len(hn) >= 5n)) && al_equal(al_sub(hn, 0n, 5n), "__xa_")) ||
                                                                                                        (
                                                                                                          (al_bool((al_len(hn) >= 6n)) && al_equal(al_sub(hn, 0n, 6n), "__xam_")) ||
                                                                                                          (
                                                                                                            (al_bool((al_len(hn) >= 7n)) && al_equal(al_sub(hn, 0n, 7n), "xa-std-")) ||
                                                                                                            (al_bool((al_len(hn) >= 8n)) && al_equal(al_sub(hn, 0n, 8n), "xa-pvec-"))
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
          )
        )
      )
    )
  );
}

/** Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names. */
export function xaUmacParseParamsLoop(ps: unknown, seen: unknown, fixed: unknown, mname: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(fixed), null);
  } else if (symbolp(ps)) {
    const pn = stringDowncase(al_str(ps));
    if ((al_equal(pn, "nil") ||
      al_equal(pn, "t") ||
      al_equal(pn, "&rest") ||
      al_truthy(xaUmacXamPfxP(pn)) ||
      al_truthy(xaChkBadBindP(pn, null)))) {
      throw new Error(("Invalid defmacro rest parameter in " + mname));
    } else if ((!(xaAvlGet(pn, seen) === null))) {
      throw new Error(("Duplicate defmacro parameter " + (pn + (" in " + mname))));
    } else {
      return cons(reverse(fixed), ps);
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const tl = tail(ps);
    if (((symbolp(p) === null) || (p === null) || al_eq(p, true))) {
      throw new Error(("Invalid defmacro parameter in " + mname));
    } else {
      const pn = stringDowncase(al_str(p));
      if (al_equal(pn, "&rest")) {
        if (((pairp(tl) === null) ||
          (!(tail(tl) === null)) ||
          (symbolp(head(tl)) === null) ||
          (head(tl) === null) ||
          al_eq(head(tl), true))) {
          throw new Error(("Malformed &rest parameter in defmacro " + mname));
        } else {
          const rn = stringDowncase(al_str(head(tl)));
          if ((al_equal(rn, "&rest") || al_truthy(xaUmacXamPfxP(rn)) || al_truthy(xaChkBadBindP(rn, null)))) {
            throw new Error(("Invalid &rest parameter name in defmacro " + mname));
          } else if ((!(xaAvlGet(rn, seen) === null))) {
            throw new Error(("Duplicate defmacro parameter " + (rn + (" in " + mname))));
          } else {
            return cons(reverse(fixed), head(tl));
          }
        }
      } else if ((al_truthy(xaUmacXamPfxP(pn)) || al_truthy(xaChkBadBindP(pn, null)))) {
        throw new Error(("Invalid defmacro parameter " + (pn + (" in " + mname))));
      } else if ((!(xaAvlGet(pn, seen) === null))) {
        throw new Error(("Duplicate defmacro parameter " + (pn + (" in " + mname))));
      } else {
        return xaUmacParseParamsLoop(tl, xaAvlPut(pn, true, seen), cons(p, fixed), mname);
      }
    }
  } else {
    throw new Error(("Malformed parameter list in defmacro " + mname));
  }
}

/** Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem. */
export function xaUmacGsPrefix(s: unknown): unknown {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = al_str(s);
    const n = al_len(st);
    if (((n >= 2n) && al_equal(al_at(st, (n - 1n)), 35n))) {
      return al_sub(st, 0n, (n - 1n));
    } else {
      return null;
    }
  }
}

/** Element-by-element auto-gensym/unquote rewriter for `__xa_vec_lit` inside quasiquote templates. */
export function xaUmacRwGsVec(xs: unknown, depth: unknown, kstk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xaUmacRwGsCont(xs, kstk);
  } else {
    return xaUmacRwGsEval(head(xs), true, depth, cons([4n, tail(xs), depth], kstk));
  }
}

/** CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`. */
export function xaUmacRwGsEval(expr: unknown, qqmode: unknown, depth: unknown, kstk: unknown): unknown {
  if ((pairp(expr) === null)) {
    if ((al_truthy(qqmode) && al_equal(depth, 0n))) {
      const pfx = xaUmacGsPrefix(expr);
      if ((pfx === null)) {
        return xaUmacRwGsCont(expr, kstk);
      } else {
        return xaUmacRwGsCont([sym("unquote"), [sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk);
      }
    } else {
      return xaUmacRwGsCont(expr, kstk);
    }
  } else if (al_truthy(qqmode)) {
    const hd = head(expr);
    const tl = tail(expr);
    if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
      return xaUmacRwGsVec(tl, depth, cons([1n, hd], kstk));
    } else if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "unquote") ||
        al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if (al_equal(depth, 0n)) {
        return xaUmacRwGsEval(head(tl), null, 0n, cons([(al_equal(stringDowncase(al_str(hd)), "unquote-splicing") ? 3n : 2n), hd], kstk));
      } else {
        return xaUmacRwGsEval(head(tl), true, (depth - 1n), cons([2n, hd], kstk));
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaUmacRwGsEval(head(tl), true, (depth + 1n), cons([2n, hd], kstk));
    } else {
      return xaUmacRwGsEval(hd, true, depth, cons([0n, tl, true, depth], kstk));
    }
  } else {
    const hd = head(expr);
    const tl = tail(expr);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "quote") ||
        al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit")))) {
      return xaUmacRwGsCont(expr, kstk);
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaUmacRwGsEval(head(tl), true, 0n, cons([2n, hd], kstk));
    } else {
      return xaUmacRwGsEval(hd, null, 0n, cons([0n, tl, null, 0n], kstk));
    }
  }
}

/** Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter. */
export function xaUmacRwGsCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      return xaUmacRwGsEval(nth(1n, fr), nth(2n, fr), nth(3n, fr), cons([1n, val], rem));
    } else if (al_equal(kind, 1n)) {
      return xaUmacRwGsCont(cons(nth(1n, fr), val), rem);
    } else if (al_equal(kind, 3n)) {
      return xaUmacRwGsCont([nth(1n, fr), [sym("__xam_spl"), val]], rem);
    } else if (al_equal(kind, 4n)) {
      return xaUmacRwGsVec(nth(1n, fr), nth(2n, fr), cons([1n, val], rem));
    } else {
      return xaUmacRwGsCont([nth(1n, fr), val], rem);
    }
  }
}

/** Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch). */
export function xaUmacParseMgIdLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if (al_equal(c, 95n)) {
      if ((i > 5n)) {
        return acc;
      } else {
        return -1n;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaUmacParseMgIdLoop(s, (i + 1n), n, ((acc * 10n) + (c - 48n)));
    } else {
      return -1n;
    }
  }
}

/** Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide. */
export function xaUmacMaxMgLoop(stk: unknown, best: unknown): unknown {
  if ((stk === null)) {
    return best;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = al_str(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        if (al_equal(al_sub(s, 0n, 5n), "__mg_")) {
          const v = xaUmacParseMgIdLoop(s, 5n, n, 0n);
          return xaUmacMaxMgLoop(rem, ((v > best) ? v : best));
        } else {
          return xaUmacMaxMgLoop(rem, best);
        }
      } else {
        return xaUmacMaxMgLoop(rem, best);
      }
    } else if (pairp(x)) {
      return xaUmacMaxMgLoop(cons(head(x), cons(tail(x), rem)), best);
    } else if (vecp(x)) {
      return xaUmacMaxMgLoop(xaUmacPushVec(x, 0n, al_len(x), rem), best);
    } else {
      return xaUmacMaxMgLoop(rem, best);
    }
  }
}

/** Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions. */
export function xaUmacMgUniqLoop(stk: unknown, seen: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = al_str(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        const v = (al_equal(al_sub(s, 0n, 5n), "__mg_") ? xaUmacParseMgIdLoop(s, 5n, n, 0n) : -1n);
        if (((v >= 0n) && (xaSbHasP(s, seen) === null))) {
          return xaUmacMgUniqLoop(rem, xaAvlPut(s, true, seen), cons(s, acc));
        } else {
          return xaUmacMgUniqLoop(rem, seen, acc);
        }
      } else {
        return xaUmacMgUniqLoop(rem, seen, acc);
      }
    } else if (pairp(x)) {
      return xaUmacMgUniqLoop(cons(head(x), cons(tail(x), rem)), seen, acc);
    } else if (vecp(x)) {
      return xaUmacMgUniqLoop(xaUmacPushVec(x, 0n, al_len(x), rem), seen, acc);
    } else {
      return xaUmacMgUniqLoop(rem, seen, acc);
    }
  }
}

/** Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches. */
export function xaUmacListToAvl(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaUmacListToAvl(tail(xs), xaAvlPut(head(xs), true, acc));
  }
}

/** Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them. */
export function xaUmacMgIdsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = al_str(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        const v = (al_equal(al_sub(s, 0n, 5n), "__mg_") ? xaUmacParseMgIdLoop(s, 5n, n, 0n) : -1n);
        return xaUmacMgIdsLoop(rem, ((v >= 0n) ? cons(s, acc) : acc));
      } else {
        return xaUmacMgIdsLoop(rem, acc);
      }
    } else if (pairp(x)) {
      return xaUmacMgIdsLoop(cons(head(x), cons(tail(x), rem)), acc);
    } else if (vecp(x)) {
      return xaUmacMgIdsLoop(xaUmacPushVec(x, 0n, al_len(x), rem), acc);
    } else {
      return xaUmacMgIdsLoop(rem, acc);
    }
  }
}

/**
 * Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form (a
 * dotted field list stops the walk; `xa-mac-validate-fields` reports it after expansion).
 */
export function xaUmacAddStructOps(sname: unknown, fields: unknown, f: unknown, hmap: unknown): unknown {
  if ((!pairp(fields))) {
    return hmap;
  } else {
    const fl = head(fields);
    const fn = stringDowncase(al_str((pairp(fl) ? head(fl) : fl)));
    const __th_1 = hmap;
    const __th_2 = xaAvlPut((sname + ("-" + fn)), f, __th_1);
    const __th_3 = xaAvlPut((sname + ("-with-" + fn)), f, __th_2);
    return xaUmacAddStructOps(sname, tail(fields), f, __th_3);
  }
}

/** Index generated ADT constructor variant names back to their defining `data` form. */
export function xaUmacAddDataOps(vars: unknown, f: unknown, hmap: unknown): unknown {
  if ((vars === null)) {
    return hmap;
  } else {
    const v = head(vars);
    const vn = stringDowncase(al_str((pairp(v) ? head(v) : v)));
    const h1 = xaAvlPut(vn, f, hmap);
    return xaUmacAddDataOps(tail(vars), f, h1);
  }
}

/** Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers. */
export function xaUmacIndexHelpersIn(forms: unknown, vmap: unknown, tmap: unknown, allowPre: unknown): unknown {
  if ((forms === null)) {
    return cons(vmap, tmap);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (xaListLen(f) >= 4n) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(al_str(xaDefHdrName(nth(1n, f))));
        if ((al_truthy(nth(2n, sig)) || al_truthy(xaUmacXamBadP(nm, allowPre)))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          return xaUmacIndexHelpersIn(tail(forms), xaAvlPut(nm, f, vmap), tmap, allowPre);
        }
      } else if ((al_equal(hn, "type") &&
        al_equal(xaListLen(f), 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(tn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          return xaUmacIndexHelpersIn(tail(forms), vmap, xaAvlPut(tn, f, tmap), allowPre);
        }
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(sn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          const tpset = xaStrListToAvl(nth(2n, hinfo), null);
          const fields = xaMacStructFieldsInWith(f, null, tpset);
          const v1 = xaAvlPut(("make-" + sn), f, xaAvlPut((sn + "-p"), f, vmap));
          const v2 = xaUmacAddStructOps(sn, fields, f, v1);
          const t1 = xaAvlPut(sn, f, tmap);
          return xaUmacIndexHelpersIn(tail(forms), v2, t1, allowPre);
        }
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(tn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          const v1 = xaAvlPut((tn + "-p"), f, vmap);
          const v2 = xaUmacAddDataOps(tail(tail(f)), f, v1);
          const t1 = xaAvlPut(tn, f, tmap);
          return xaUmacIndexHelpersIn(tail(forms), v2, t1, allowPre);
        }
      } else {
        return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
      }
    } else {
      return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
    }
  }
}

/** Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis. */
export function xaUmacBindOneAvl(p: unknown, lex: unknown): unknown {
  const s = (pairp(p) ? head(p) : p);
  if ((symbolp(s) && (!(s === null)))) {
    const sn = stringDowncase(al_str(s));
    if (al_equal(sn, "&rest")) {
      return lex;
    } else {
      return xaAvlPut(sn, true, lex);
    }
  } else {
    return lex;
  }
}

/** Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set. */
export function xaUmacBindPsAvl(ps: unknown, lex: unknown): unknown {
  if ((ps === null)) {
    return lex;
  } else if (pairp(ps)) {
    return xaUmacBindPsAvl(tail(ps), xaUmacBindOneAvl(head(ps), lex));
  } else {
    return xaUmacBindOneAvl(ps, lex);
  }
}

/**
 * Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
 * a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
 */
export function xaUmacPatLexAvl(stk: unknown, lex: unknown): unknown {
  if ((stk === null)) {
    return lex;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || al_eq(p, true) || numberp(p) || stringp(p))) {
      return xaUmacPatLexAvl(rem, lex);
    } else if (symbolp(p)) {
      const sn = stringDowncase(al_str(p));
      if (al_equal(sn, "_")) {
        return xaUmacPatLexAvl(rem, lex);
      } else {
        return xaUmacPatLexAvl(rem, xaAvlPut(sn, true, lex));
      }
    } else if (pairp(p)) {
      if ((symbolp(head(p)) &&
        (al_equal(stringDowncase(al_str(head(p))), "quote") ||
          al_equal(stringDowncase(al_str(head(p))), "__xa_vec_lit")))) {
        return xaUmacPatLexAvl(rem, lex);
      } else {
        return xaUmacPatLexAvl(xaModPushAny(tail(p), rem), lex);
      }
    } else {
      return xaUmacPatLexAvl(rem, lex);
    }
  }
}

/**
 * Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
 * `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
 */
export function xaUmacClausePatLexAvl(pat: unknown, lex: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(al_str(pat)), "else"))) {
    return lex;
  } else {
    return xaUmacPatLexAvl([pat], lex);
  }
}

/** Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist. */
export function xaUmacPushLexList(xs: unknown, lex: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaUmacPushLexList(tail(xs), lex, cons(cons(head(xs), lex), stk));
  } else {
    return cons(cons(xs, lex), stk);
  }
}

/** Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions. */
export function xaUmacPushQqUnq(stk: unknown, lex: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaUmacPushQqUnq(rem, lex, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaUmacPushQqUnq(xaChkPushQqList(tl, d, rem), lex, out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaUmacPushQqUnq(rem, lex, cons(cons(head(tl), lex), out));
        } else {
          return xaUmacPushQqUnq(cons(cons(head(tl), (d - 1n)), rem), lex, out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaUmacPushQqUnq(cons(cons(head(tl), (d + 1n)), rem), lex, out);
      } else {
        return xaUmacPushQqUnq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out);
      }
    }
  }
}

/** Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set. */
export function xaUmacScanLetBnds(bnds: unknown, lex: unknown, blex: unknown, isSt: unknown, stk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(stk, blex);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      const s1 = cons(cons(nth(1n, b), (al_truthy(isSt) ? blex : lex)), stk);
      const nb = xaUmacBindOneAvl(head(b), blex);
      return xaUmacScanLetBnds(tail(bnds), lex, nb, isSt, s1);
    } else {
      const nb = (pairp(b) ? xaUmacBindOneAvl(head(b), blex) : xaUmacBindOneAvl(b, blex));
      return xaUmacScanLetBnds(tail(bnds), lex, nb, isSt, stk);
    }
  }
}

/** Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning. */
export function xaUmacScanCaseCls(cls: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaUmacScanCaseCls(tail(cls), lex, xaUmacPushLexList(tail(cl), lex, stk));
    } else {
      return xaUmacScanCaseCls(tail(cls), lex, stk);
    }
  }
}

/** Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in. */
export function xaUmacPushPatCtors(pstk: unknown, lex: unknown, stk: unknown): unknown {
  if ((pstk === null)) {
    return stk;
  } else {
    const p = head(pstk);
    const rem = tail(pstk);
    if ((pairp(p) === null)) {
      return xaUmacPushPatCtors(rem, lex, stk);
    } else {
      const hd = head(p);
      if ((symbolp(hd) === null)) {
        return xaUmacPushPatCtors(rem, lex, stk);
      } else {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaUmacPushPatCtors(rem, lex, stk);
        } else if ((al_equal(hn, "or") ||
          al_equal(hn, "cons") ||
          al_equal(hn, "list") ||
          al_equal(hn, "vec") ||
          al_equal(hn, "and") ||
          al_equal(hn, "as"))) {
          return xaUmacPushPatCtors(xaModPushAny(tail(p), rem), lex, stk);
        } else {
          return xaUmacPushPatCtors(xaModPushAny(tail(p), rem), lex, cons(cons(hd, lex), stk));
        }
      }
    }
  }
}

/** Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed. */
export function xaUmacScanMatchCls(cls: unknown, isrecv: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaUmacScanMatchCls(tail(cls), isrecv, lex, stk);
    } else {
      const pat = head(cl);
      const crem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(al_str(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        return xaUmacScanMatchCls(tail(cls), isrecv, lex, cons(cons(nth(1n, pat), lex), xaUmacPushLexList(crem, lex, stk)));
      } else {
        const nlex = xaUmacClausePatLexAvl(pat, lex);
        const stk1 = xaUmacPushPatCtors([pat], lex, xaUmacPushLexList(crem, nlex, stk));
        return xaUmacScanMatchCls(tail(cls), isrecv, lex, stk1);
      }
    }
  }
}

/** Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability. */
export function xaUmacScanEvalSyms(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const lex = tail(it);
    if (symbolp(e)) {
      const sn = stringDowncase(al_str(e));
      if ((!(xaAvlGet(sn, lex) === null))) {
        return xaUmacScanEvalSyms(rem, out);
      } else {
        return xaUmacScanEvalSyms(rem, cons(sn, out));
      }
    } else if ((pairp(e) === null)) {
      return xaUmacScanEvalSyms(rem, out);
    } else if ((symbolp(head(e)) === null)) {
      return xaUmacScanEvalSyms(xaUmacPushLexList(e, lex, rem), out);
    } else {
      const hd = head(e);
      const args = tail(e);
      const hn = stringDowncase(al_str(head(e)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaUmacScanEvalSyms(rem, out);
      } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
        return xaUmacScanEvalSyms(xaUmacPushQqUnq([cons(head(args), 0n)], lex, rem), out);
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(args))) {
        const pr = xaUmacScanLetBnds(head(args), lex, lex, al_equal(hn, "let*"), rem);
        return xaUmacScanEvalSyms(xaUmacPushLexList(tail(args), tail(pr), head(pr)), out);
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(args) && pairp(tail(args)))) {
        const nlex = xaUmacBindPsAvl(head(args), lex);
        return xaUmacScanEvalSyms(cons(cons(nth(1n, args), lex), xaUmacPushLexList(tail(tail(args)), nlex, rem)), out);
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const nlex = xaUmacBindPsAvl(head(args), lex);
        return xaUmacScanEvalSyms(xaUmacPushLexList(tail(args), nlex, rem), out);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return xaUmacScanEvalSyms(cons(cons(head(args), lex), xaUmacScanCaseCls(tail(args), lex, rem)), out);
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return xaUmacScanEvalSyms(cons(cons(head(args), lex), xaUmacScanMatchCls(tail(args), null, lex, rem)), out);
      } else if (al_equal(hn, "recv-match")) {
        return xaUmacScanEvalSyms(xaUmacScanMatchCls(args, true, lex, rem), out);
      } else {
        return xaUmacScanEvalSyms(cons(cons(hd, lex), xaUmacPushLexList(args, lex, rem)), out);
      }
    }
  }
}

/** Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree. */
export function xaUmacAllSymsLoop(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xaUmacAllSymsLoop(rem, cons(stringDowncase(al_str(e)), out));
    } else if (pairp(e)) {
      return xaUmacAllSymsLoop(cons(head(e), cons(tail(e), rem)), out);
    } else if (vecp(e)) {
      return xaUmacAllSymsLoop(xaUmacPushVec(e, 0n, al_len(e), rem), out);
    } else {
      return xaUmacAllSymsLoop(rem, out);
    }
  }
}

/** Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist. */
export function xaUmacTagTypeSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaUmacTagTypeSyms(tail(syms), cons(cons(true, head(syms)), acc));
  }
}

/** Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist. */
export function xaUmacTagValSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaUmacTagValSyms(tail(syms), cons(cons(null, head(syms)), acc));
  }
}

/** Collect type-namespace symbols referenced in a `struct` definition's field annotations. */
export function xaUmacStructFieldTypeSyms(fields: unknown, acc: unknown): unknown {
  if ((pairp(fields) === null)) {
    return acc;
  } else {
    const fl = head(fields);
    if ((pairp(fl) && pairp(tail(fl)))) {
      return xaUmacStructFieldTypeSyms(tail(fields), xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(1n, fl)], null), acc));
    } else {
      return xaUmacStructFieldTypeSyms(tail(fields), acc);
    }
  }
}

/** Collect type-namespace symbols referenced in a `data` ADT's variant field annotations. */
export function xaUmacDataVarTypeSyms(vars: unknown, acc: unknown): unknown {
  if ((pairp(vars) === null)) {
    return acc;
  } else {
    const v = head(vars);
    if ((pairp(v) && pairp(tail(v)))) {
      return xaUmacDataVarTypeSyms(tail(vars), xaUmacStructFieldTypeSyms(tail(v), acc));
    } else {
      return xaUmacDataVarTypeSyms(tail(vars), acc);
    }
  }
}

/** Collect type-namespace symbols referenced in a function's parameter type annotations. */
export function xaUmacParamTypeSyms(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)))) {
      return xaUmacParamTypeSyms(tail(ps), xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(1n, p)], null), acc));
    } else {
      return xaUmacParamTypeSyms(tail(ps), acc);
    }
  }
}

/** Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox. */
export function xaUmacParamRefEvals(ps: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(ps) === null)) {
    return stk;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      return xaUmacParamRefEvals(tail(ps), lex, cons(cons(nth(2n, p), lex), stk));
    } else {
      return xaUmacParamRefEvals(tail(ps), lex, stk);
    }
  }
}

/** Check whether a return type annotation carries a refinement predicate. */
export function xaUmacRetRefP(rt: unknown): unknown {
  return al_bool((!(tail(xaSplitRetRefinementIn(rt, null, null)) === null)));
}

/** Collect type-namespace symbols referenced inside a return-type annotation. */
export function xaUmacRetTypeSyms(rt: unknown, acc: unknown): unknown {
  return xaUmacTagTypeSyms(xaUmacAllSymsLoop([rt], null), acc);
}

/** Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability. */
export function xaUmacRetRefEvals(rt: unknown, lex: unknown, stk: unknown): unknown {
  if (al_truthy(xaUmacRetRefP(rt))) {
    return cons(cons(nth(1n, rt), xaAvlPut("result", true, lex)), stk);
  } else {
    return stk;
  }
}

/** Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in. */
export function xaUmacFilterDataSyms(syms: unknown, vmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    const hit = xaAvlGet(nm, vmap);
    if (((!(hit === null)) &&
      pairp(tail(hit)) &&
      symbolp(head(tail(hit))) &&
      al_equal(stringDowncase(al_str(head(tail(hit)))), "data"))) {
      return xaUmacFilterDataSyms(tail(syms), vmap, cons(cons(null, nm), acc));
    } else {
      return xaUmacFilterDataSyms(tail(syms), vmap, acc);
    }
  }
}

/** Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form. */
export function xaUmacHelperExtraSyms(hf: unknown, vmap: unknown): unknown {
  const hhd = stringDowncase(al_str(head(hf)));
  if ((al_equal(hhd, "struct") || al_equal(hhd, "defstruct"))) {
    return xaUmacStructFieldTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "data")) {
    return xaUmacDataVarTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "type")) {
    return xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(2n, hf)], null), null);
  } else if ((al_equal(hhd, "def") ||
    al_equal(hhd, "defun") ||
    al_equal(hhd, "def-") ||
    al_equal(hhd, "defun-local"))) {
    const sig = xaSplitDefunSig(tail(tail(tail(hf))));
    const hlex = xaUmacBindPsAvl(nth(2n, hf), null);
    const ts1 = xaUmacParamTypeSyms(nth(2n, hf), null);
    const ts2 = (al_truthy(head(sig)) ? xaUmacRetTypeSyms(nth(1n, sig), ts1) : ts1);
    const rstk0 = xaUmacParamRefEvals(nth(2n, hf), hlex, null);
    const rstk = (al_truthy(head(sig)) ? xaUmacRetRefEvals(nth(1n, sig), hlex, rstk0) : rstk0);
    const rsyms = xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, null), ts2);
    const hbody = nth(4n, sig);
    return xaUmacFilterDataSyms(xaUmacAllSymsLoop([hbody], null), vmap, rsyms);
  } else {
    return null;
  }
}

/** Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro). */
export function xaUmacReachLoop(todo: unknown, vmap: unknown, tmap: unknown, allMset: unknown, vseen: unknown, tseen: unknown, formsAcc: unknown): unknown {
  if ((todo === null)) {
    return cons(true, formsAcc);
  } else {
    const it = head(todo);
    const isTreq = head(it);
    const nm = tail(it);
    const rem = tail(todo);
    if (al_truthy(isTreq)) {
      if ((!(xaAvlGet(nm, tseen) === null))) {
        return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc);
      } else {
        const hit = xaAvlGet(nm, tmap);
        if ((hit === null)) {
          return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, xaAvlPut(nm, true, tseen), formsAcc);
        } else {
          const hf = tail(hit);
          const hnm0 = stringDowncase(al_str((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
          const already = al_bool((!(xaAvlGet(hnm0, tseen) === null)));
          const tseen1 = xaAvlPut(nm, true, xaAvlPut(hnm0, true, tseen));
          const facc1 = (al_truthy(already) ? formsAcc : cons(hf, formsAcc));
          const hsyms = (al_truthy(already) ? null : xaUmacHelperExtraSyms(hf, vmap));
          return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen, tseen1, facc1);
        }
      }
    } else if ((!(xaAvlGet(nm, allMset) === null))) {
      return cons(null, null);
    } else if ((!(xaAvlGet(nm, vseen) === null))) {
      return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc);
    } else {
      const hit = xaAvlGet(nm, vmap);
      if ((hit === null)) {
        return xaUmacReachLoop(rem, vmap, tmap, allMset, xaAvlPut(nm, true, vseen), tseen, formsAcc);
      } else {
        const hf = tail(hit);
        const hhd = stringDowncase(al_str(head(hf)));
        const isType = (
          al_equal(hhd, "struct") ||
          (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
        );
        const hnm0 = stringDowncase(al_str((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
        const vseen1 = (
          al_truthy(isType)
            ? xaAvlPut(nm, true, vseen)
            : xaAvlPut(nm, true, xaAvlPut(hnm0, true, vseen))
        );
        const tseen1 = (al_truthy(isType) ? xaAvlPut(hnm0, true, tseen) : tseen);
        const already = (
          al_truthy(isType)
            ? al_bool((!(xaAvlGet(hnm0, tseen) === null)))
            : al_bool((!(xaAvlGet(hnm0, vseen) === null)))
        );
        const facc1 = (al_truthy(already) ? formsAcc : cons(hf, formsAcc));
        const isDef = (
          al_equal(hhd, "def") ||
          (al_equal(hhd, "defun") || (al_equal(hhd, "def-") || al_equal(hhd, "defun-local")))
        );
        const hbody = (
          (al_truthy(isDef) && (already === null))
            ? nth(4n, xaSplitDefunSig(tail(tail(tail(hf)))))
            : null
        );
        const hlex = ((al_truthy(isDef) && (already === null)) ? xaUmacBindPsAvl(nth(2n, hf), null) : null);
        const hsyms0 = (
          al_truthy(already)
            ? null
            : xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, null), null), null)
        );
        const hsyms1 = (
          (al_truthy(isDef) && (already === null))
            ? xaUmacFilterTypeSyms(xaUmacAllSymsLoop([hbody], null), tmap, hsyms0)
            : hsyms0
        );
        const hsyms = (al_truthy(already) ? null : xaRevPrepend(xaUmacHelperExtraSyms(hf, vmap), hsyms1));
        return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen1, tseen1, facc1);
      }
    }
  }
}

/** Deduplicate reachable helper forms across multiple ready macros in the same expansion wave. */
export function xaUmacMergeHelpers(hfs: unknown, hseen: unknown, acc: unknown): unknown {
  if ((hfs === null)) {
    return cons(hseen, acc);
  } else {
    const hf = head(hfs);
    const hhd = stringDowncase(al_str(head(hf)));
    const isType = (
      al_equal(hhd, "struct") ||
      (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
    );
    const hnm0 = stringDowncase(al_str((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
    const vs = head(hseen);
    const ts = tail(hseen);
    if (al_truthy(isType)) {
      if ((!(xaAvlGet(hnm0, ts) === null))) {
        return xaUmacMergeHelpers(tail(hfs), hseen, acc);
      } else {
        return xaUmacMergeHelpers(tail(hfs), cons(vs, xaAvlPut(hnm0, true, ts)), cons(hf, acc));
      }
    } else if ((!(xaAvlGet(hnm0, vs) === null))) {
      return xaUmacMergeHelpers(tail(hfs), hseen, acc);
    } else {
      return xaUmacMergeHelpers(tail(hfs), cons(xaAvlPut(hnm0, true, vs), ts), cons(hf, acc));
    }
  }
}

/** Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params. */
export function xaUmacCollectMacros(forms: unknown, mset: unknown, macs: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, reverse(macs));
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(al_str(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          return xaUmacCollectMacros(tail(forms), xaAvlPut(mnm, true, mset), cons(f, macs));
        }
      }
    } else {
      return xaUmacCollectMacros(tail(forms), mset, macs);
    }
  }
}

/** Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox. */
export function xaUmacFilterTypeSyms(syms: unknown, tmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    if ((!(xaAvlGet(nm, tmap) === null))) {
      return xaUmacFilterTypeSyms(tail(syms), tmap, cons(cons(true, nm), acc));
    } else {
      return xaUmacFilterTypeSyms(tail(syms), tmap, acc);
    }
  }
}

/** Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves. */
export function xaUmacSplitReady(macs: unknown, allMset: unknown, vmap: unknown, tmap: unknown, ready: unknown, defer: unknown, hseen: unknown, hacc: unknown): unknown {
  if ((macs === null)) {
    return [reverse(ready), reverse(defer), reverse(hacc)];
  } else {
    const mf = head(macs);
    const body = tail(tail(tail(mf)));
    const mlex = xaUmacBindPsAvl(nth(2n, mf), null);
    const allS = xaUmacAllSymsLoop([body], null);
    const bsyms0 = xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, null), null), null);
    const bsyms1 = xaUmacFilterDataSyms(allS, vmap, bsyms0);
    const bsyms = xaUmacFilterTypeSyms(allS, tmap, bsyms1);
    const rr = xaUmacReachLoop(bsyms, vmap, tmap, allMset, null, null, null);
    if ((head(rr) === null)) {
      return xaUmacSplitReady(tail(macs), allMset, vmap, tmap, ready, cons(mf, defer), hseen, hacc);
    } else {
      const mg = xaUmacMergeHelpers(tail(rr), hseen, hacc);
      return xaUmacSplitReady(tail(macs), allMset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg));
    }
  }
}

/** Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function. */
export function xaUmacBuildBnds(fixed: unknown, restSym: unknown, idx: unknown, acc: unknown): unknown {
  if ((fixed === null)) {
    return reverse(((restSym === null) ? acc : cons([restSym, [sym("__xam_drop"), idx, sym("__xam_args")]], acc)));
  } else {
    return xaUmacBuildBnds(tail(fixed), restSym, (idx + 1n), cons([head(fixed), [sym("nth"), idx, sym("__xam_args")]], acc));
  }
}

/** Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite. */
export function xaUmacCompileOne(idx: unknown, mf: unknown): unknown {
  const mname = stringDowncase(al_str(nth(1n, mf)));
  const ps = xaUmacParseParamsLoop(nth(2n, mf), null, null, mname);
  const fixed = head(ps);
  const restSym = tail(ps);
  const nfix = xaListLen(fixed);
  const rawBody = tail(tail(tail(mf)));
  const body0 = ((tail(rawBody) === null) ? head(rawBody) : cons(sym("progn"), rawBody));
  const body1 = xaUmacRwGsEval(body0, null, 0n, null);
  const bnds = xaUmacBuildBnds(fixed, restSym, 0n, null);
  const inner = ((bnds === null) ? body1 : [sym("let"), bnds, body1]);
  const chk = (
    (restSym === null)
      ? [
        sym("if"),
        [sym("not"), [sym("fx="), [sym("__xam_len"), sym("__xam_args"), 0n], nfix]],
        [sym("error"), ("Macro " + (mname + (" expects " + (al_str(nfix) + " arg(s)"))))],
        inner
      ]
      : [
        sym("if"),
        [sym("fx<"), [sym("__xam_len"), sym("__xam_args"), 0n], nfix],
        [sym("error"), ("Macro " + (mname + (" expects at least " + (al_str(nfix) + " arg(s)"))))],
        inner
      ]
  );
  const fnSym = stringToSymbol(("__xam_m" + al_str(idx)));
  return [sym("def"), fnSym, [sym("__xam_args"), sym("__xam_mid")], chk];
}

/** Pack every private module symbol in `privmap` into one `"\n<sym>\t<mod>\n..."` lookup string (O(1) sandbox AST size). */
export function xaUmacPrivPack(ks: unknown, privmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return xaJoinRev(cons("\n", acc));
    }
  } else {
    const k = head(ks);
    const vh = xaAvlGet(k, privmap);
    return xaUmacPrivPack(tail(ks), privmap, (
      ((!(vh === null)) && stringp(tail(vh)))
        ? cons(tail(vh), cons("\t", cons(k, cons("\n", acc))))
        : acc
    ));
  }
}

/** Collect lowercase names of `defmacro` forms appearing before `__xa_xao_unit_sep__` in an XAO prelude-prefixed wave. */
export function xaXaoBeforeSepMacs(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(head(f), sym("__xa_xao_unit_sep__")))) {
      return acc;
    } else if ((al_truthy(xaUmacFormIsDefmacroP(f)) && pairp(tail(f)) && symbolp(nth(1n, f)))) {
      return xaXaoBeforeSepMacs(tail(forms), xaAvlPut(stringDowncase(al_str(nth(1n, f))), true, acc));
    } else {
      return xaXaoBeforeSepMacs(tail(forms), acc);
    }
  }
}

/** Replace the `authcounts` slot of the first `__xa_mod_priv_meta` record in `forms` after ready macros consume their slots. */
export function xaModUpdatePrivmeta(forms: unknown, authcounts: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "__xa_mod_priv_meta") &&
      pairp(tail(f)) &&
      pairp(tail(tail(f))))) {
      return xaAppendFast(reverse(cons([sym("__xa_mod_priv_meta"), nth(1n, f), authcounts], acc)), tail(forms));
    } else {
      return xaModUpdatePrivmeta(tail(forms), authcounts, cons(f, acc));
    }
  }
}

/**
 * Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, `__xam_defids`, `__xam_priv_mod`, and
 * `__xam_mac_mod` dispatchers, consuming `mac:` authcounts and returning `(compiled-fns . updated-authcounts)`.
 */
export function xaUmacCompileReady(ready: unknown, idx: unknown, fnsAcc: unknown, dispAcc: unknown, isAcc: unknown, idsAcc: unknown, privmap: unknown, hasauth: unknown, authcounts: unknown, preMset: unknown, mmodAcc: unknown): unknown {
  if ((ready === null)) {
    const isFn = [sym("def"), sym("__xam_is"), [sym("h")], cons(sym("or"), reverse(isAcc))];
    const dispFn = [
      sym("def"),
      sym("__xam_call"),
      [sym("h"), sym("a"), sym("m")],
      cons(
        sym("cond"),
        reverse(cons([true, [sym("error"), [sym("cat"), "Unknown macro: ", sym("h")]]], dispAcc))
      )
    ];
    const idsFn = [
      sym("def"),
      sym("__xam_defids"),
      [sym("h")],
      cons(sym("cond"), reverse(cons([true, null], idsAcc)))
    ];
    const pks = ((privmap === null) ? null : xaAvlKeysStk([privmap], null));
    const pstr = ((pks === null) ? "" : xaUmacPrivPack(pks, privmap, null));
    const mstr = ((mmodAcc === null) ? "" : xaJoinRev(cons("\n", mmodAcc)));
    const pmodFn = [
      sym("def"),
      sym("__xam_priv_mod"),
      [sym("s")],
      (al_equal(al_len(pstr), 0n) ? null : [sym("__xam_tbl_get"), pstr, sym("s")])
    ];
    const mmodFn = [
      sym("def"),
      sym("__xam_mac_mod"),
      [sym("h")],
      (al_equal(al_len(mstr), 0n) ? null : [sym("__xam_tbl_get"), mstr, sym("h")])
    ];
    return cons(xaAppendFast(reverse(fnsAcc), [isFn, dispFn, idsFn, pmodFn, mmodFn]), authcounts);
  } else {
    const mf = head(ready);
    const mname = stringDowncase(al_str(nth(1n, mf)));
    const fnSym = stringToSymbol(("__xam_m" + al_str(idx)));
    const fdef = xaUmacCompileOne(idx, mf);
    const dcl = [[sym("equal"), sym("h"), mname], [fnSym, sym("a"), sym("m")]];
    const icl = [sym("equal"), sym("h"), mname];
    const mids = xaUmacMgIdsLoop([tail(tail(tail(mf)))], null);
    const idcl = [[sym("equal"), sym("h"), mname], [sym("quote"), mids]];
    const isPre = (al_bool((!(preMset === null))) && al_bool((!(xaAvlGet(mname, preMset) === null))));
    const isXamp = xaModXamMangledP(mname);
    const ownm0 = ((al_truthy(isPre) || al_truthy(isXamp)) ? null : xaModPrivOfFn(mname));
    const mkey = (((!(ownm0 === null)) && al_truthy(hasauth)) ? ("mac:" + mname) : null);
    const mhit = ((mkey === null) ? null : xaAvlGet(mkey, authcounts));
    const _redef = (
      ((!(mhit === null)) && (tail(mhit) <= 0n))
        ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + al_str(nth(1n, mf)))); })()
        : true
    );
    const ownm = (((!(mhit === null)) && (tail(mhit) > 0n)) ? ownm0 : null);
    const ac2 = ((ownm === null) ? authcounts : xaAvlPut(mkey, (tail(mhit) - 1n), authcounts));
    const nmmod = ((ownm === null) ? mmodAcc : cons(ownm, cons("\t", cons(mname, cons("\n", mmodAcc)))));
    return xaUmacCompileReady(tail(ready), (idx + 1n), cons(fdef, fnsAcc), cons(dcl, dispAcc), cons(icl, isAcc), cons(idcl, idsAcc), privmap, hasauth, ac2, preMset, nmmod);
  }
}

/** Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks). */
export function xaUmacWalkerSrc(): unknown {
  return xaJoinRev(
    (() => {
      const __th_1 = null;
      const __th_2 = cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1);
      const __th_3 = cons(
        "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
        __th_2
      );
      const __th_4 = cons(
        "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
        __th_3
      );
      const __th_5 = cons(
        "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
        __th_4
      );
      const __th_6 = cons(
        "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
        __th_5
      );
      const __th_7 = cons(
        "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
        __th_6
      );
      const __th_8 = cons(
        "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
        __th_7
      );
      const __th_9 = cons(
        "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
        __th_8
      );
      const __th_10 = cons(
        "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
        __th_9
      );
      const __th_11 = cons(
        "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
        __th_10
      );
      const __th_12 = cons(
        "(def __xam_tbl_get (tbl k) (let* ((pat (cat \"\\n\" (cat k \"\\t\"))) (pos (string-find tbl pat 0))) (if (fx< pos 0) nil (let* ((vs (fx+ pos (len pat))) (ve (string-find tbl \"\\n\" vs))) (if (fx< ve 0) nil (sub tbl vs ve))))))\n",
        __th_11
      );
      const __th_13 = cons(
        "(def __xam_sym_in_l (stk target) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) target) t (__xam_sym_in_l rem target))) ((pairp x) (__xam_sym_in_l (cons (car x) (cons (cdr x) rem)) target)) ((vecp x) (__xam_sym_in_l (__xam_push_vec x 0 (len x) rem) target)) (t (__xam_sym_in_l rem target))))))\n",
        __th_12
      );
      const __th_14 = cons(
        "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((let ((pm (__xam_priv_mod s))) (and (not (null pm)) (not (equal pm (__xam_mac_mod hn))) (null (__xam_sym_in_l (list args) s)))) (let ((pm (__xam_priv_mod s))) (error (cat \"Module error: symbol \" (cat (sub s (fx+ (len pm) 1) (len s)) (cat \" is not exported by module \" pm)))))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) ((or (null x) (numberp x) (f64p x) (stringp x)) (__xam_chk_out_l rem args mid am hn gm)) (t (error (cat \"Macro output cannot contain a value with no source syntax: \" (format-sexp x))))))))\n",
        __th_13
      );
      const __th_15 = cons(
        "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
        __th_14
      );
      const __th_16 = cons(
        "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
        __th_15
      );
      const __th_17 = cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_16);
      const __th_18 = cons(
        "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
        __th_17
      );
      const __th_19 = cons(
        "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
        __th_18
      );
      const __th_20 = cons(
        "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
        __th_19
      );
      const __th_21 = cons(
        "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
        __th_20
      );
      const __th_22 = cons(
        "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
        __th_21
      );
      const __th_23 = cons(
        "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
        __th_22
      );
      const __th_24 = cons(
        "(def __xam_qq_vec (xs depth lex mid tot kstk) (if (null (pairp xs)) (__xam_co xs mid tot kstk) (__xam_qq_ev (car xs) depth lex mid tot (cons (list 17 (cdr xs) depth lex) kstk))))\n",
        __th_23
      );
      const __th_25 = cons(
        "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (equal (string-downcase (str hd)) \"__xa_vec_lit\")) (__xam_qq_vec tl depth lex mid tot (cons (list 14 hd) kstk))) ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
        __th_24
      );
      const __th_26 = cons(
        "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
        __th_25
      );
      const __th_27 = cons(
        "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
        __th_26
      );
      const __th_28 = cons(
        "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
        __th_27
      );
      const __th_29 = cons(
        "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
        __th_28
      );
      const __th_30 = cons(
        "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
        __th_29
      );
      const __th_31 = cons(
        "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
        __th_30
      );
      const __th_32 = cons(
        "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
        __th_31
      );
      const __th_33 = cons(
        "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
        __th_32
      );
      const __th_34 = cons(
        "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (let ((aft (cdr args)) (blex (__xam_bind_ps (car args) lex))) (if (and (pairp aft) (symbolp (car aft)) (equal (str (car aft)) \"->\") (pairp (cdr aft))) (__xam_ev_list (cdr (cdr aft)) blex mid tot (cons (list 1 (list hd (car args) (car aft) (nth 1 aft))) kstk)) (__xam_ev_list aft blex mid tot (cons (list 1 (list hd (car args))) kstk)))) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
        __th_33
      );
      const __th_35 = cons(
        "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) ((fx= k 17) (__xam_qq_vec (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
        __th_34
      );
      const __th_36 = cons(
        "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
        __th_35
      );
      const __th_37 = cons(
        "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
        __th_36
      );
      const __th_38 = cons(
        "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
        __th_37
      );
      const __th_39 = cons(
        "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
        __th_38
      );
      const __th_40 = cons(
        "(def __xam_pred_head_p (p0) (and (pairp p0) (symbolp (car p0)) (let ((s (string-downcase (str (car p0))))) (or (equal s \"=\") (equal s \"<\") (equal s \">\") (equal s \"<=\") (equal s \">=\") (equal s \"fx=\") (equal s \"fx<\") (equal s \"fx>\") (equal s \"fx<=\") (equal s \"fx>=\") (equal s \"f64=\") (equal s \"f64<\") (equal s \"f64>\") (equal s \"f64<=\") (equal s \"f64>=\") (equal s \"and\") (equal s \"or\") (equal s \"not\") (equal s \"eq\") (equal s \"equal\") (equal s \"null\") (equal s \"pairp\") (equal s \"vecp\") (equal s \"pvecp\") (equal s \"mapp\") (equal s \"numberp\") (equal s \"stringp\") (equal s \"symbolp\") (equal s \"futurep\")))))\n",
        __th_39
      );
      const __th_41 = cons(
        "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (and (symbolp t0) (not (null t0))) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"function\") (equal ts \"struct\") (equal ts \"?\") (equal ts \"tuple\")) nil) ((or (equal ts \"list\") (equal ts \"vec\") (equal ts \"pvec\") (equal ts \"!vec\") (equal ts \"map\") (equal ts \"!map\") (equal ts \"pair\") (equal ts \"future\")) (or (__xam_has_res_l (list p0)) (__xam_pred_head_p p0))) (t t))) t)) nil))\n",
        __th_40
      );
      const __th_42 = cons(
        "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
        __th_41
      );
      const __th_43 = cons(
        "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"import\") (error \"Macro expansion cannot emit (import ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"type\") (equal hn \"trait\") (equal hn \"export\") (equal hn \"extern-c\") (equal hn \"export-c\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (equal hn \"impl\") (fx>= (__xam_len f 0) 2)) (let* ((r (__xam_top_loop (cdr (cdr f)) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (car r))) acc)))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
        __th_42
      );
      const __th_44 = cons(
        "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
        __th_43
      );
      const __th_45 = cons(
        "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
        __th_44
      );
      const __th_46 = cons(
        "(def __xam_flat_l (stk out) (if (null stk) out (let ((x (car stk)) (rem (cdr stk))) (cond ((pairp x) (__xam_flat_l (cons (cdr x) (cons (car x) rem)) (cons 0 out))) ((vecp x) (__xam_flat_l (__xam_push_vec x 0 (len x) rem) (cons (fx+ (len x) 1) out))) (t (__xam_flat_l rem (cons (list x) out)))))))\n",
        __th_45
      );
      return cons(
        "(def __xam_expand_batch_flat (pairs start-id start-tot seed-mgs) (let ((r (__xam_expand_batch pairs start-id start-tot seed-mgs))) (list (__xam_flat_l (list (car r)) nil) (nth 1 r) (nth 2 r))))\n",
        __th_46
      );
    })()
  );
}

/** Build an AVL set of lowercase macro names ready to expand in the current wave. */
export function xaUmacReadySet(ready: unknown, acc: unknown): unknown {
  if ((ready === null)) {
    return acc;
  } else {
    const mn = stringDowncase(al_str(nth(1n, head(ready))));
    return xaUmacReadySet(tail(ready), xaAvlPut(mn, true, acc));
  }
}

/** Scan one cdr spine for macro name mentions, queuing only nested pairs. */
export function xaUmacMentionsSpine(x: unknown, rem: unknown, rset: unknown): unknown {
  if (pairp(x)) {
    const hd = head(x);
    if (pairp(hd)) {
      return xaUmacMentionsSpine(hd, cons(tail(x), rem), rset);
    } else if ((symbolp(hd) && al_truthy(xaSbHasP(stringDowncase(al_str(hd)), rset)))) {
      return true;
    } else {
      return xaUmacMentionsSpine(tail(x), rem, rset);
    }
  } else if ((symbolp(x) && al_truthy(xaSbHasP(stringDowncase(al_str(x)), rset)))) {
    return true;
  } else {
    return xaUmacMentionsAny(rem, rset);
  }
}

/** Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox. */
export function xaUmacMentionsAny(stk: unknown, rset: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    return xaUmacMentionsSpine(head(stk), tail(stk), rset);
  }
}

/** Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items. */
export function xaUmacPartition(forms: unknown, rset: unknown, idx: unknown, skel: unknown, work: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(skel), reverse(work));
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "defmacro") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(xaAvlGet(stringDowncase(al_str(nth(1n, f))), rset) === null)))) {
      return xaUmacPartition(tail(forms), rset, idx, skel, work);
    } else if (al_truthy(xaUmacMentionsAny([f], rset))) {
      return xaUmacPartition(tail(forms), rset, (idx + 1n), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work));
    } else {
      return xaUmacPartition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work);
    }
  }
}

/** Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch. */
export function xaUmacTakeN(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return cons(reverse(acc), xs);
  } else {
    return xaUmacTakeN(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map. */
export function xaUmacPutBatch(pairs: unknown, amap: unknown): unknown {
  if ((pairs === null)) {
    return amap;
  } else {
    const p = head(pairs);
    return xaUmacPutBatch(tail(pairs), xaAvlPut(al_str(head(p)), tail(p), amap));
  }
}

/** Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order. */
export function xaUmacSpliceSkel(skel: unknown, amap: unknown, acc: unknown): unknown {
  if ((skel === null)) {
    return reverse(acc);
  } else {
    const it = head(skel);
    if (al_eq(head(it), sym("keep"))) {
      return xaUmacSpliceSkel(tail(skel), amap, cons(tail(it), acc));
    } else {
      const hit = xaAvlGet(al_str(tail(it)), amap);
      return xaUmacSpliceSkel(tail(skel), amap, xaRevPrepend(((hit === null) ? null : tail(hit)), acc));
    }
  }
}

/** Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry. */
export function xaUmacIsOomErrP(msg: unknown): unknown {
  return (stringp(msg) && al_equal(msg, "Sandbox memory limit exceeded"));
}

/**
 * Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
 * xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
 * head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
 * bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
 * xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
 * call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
 */
export function xaUmacBatchFuel(): unknown {
  return 50000000n;
}

/** Return the initial per-compilation macro-expansion CPU step pool (2e8 steps). */
export function xaUmacTotalFuel(): unknown {
  return 200000000n;
}

/** Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool. */
export function xaUmacSiteFuel(): unknown {
  return 1000000n;
}

/** Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool. */
export function xaUmacFuelCap(): unknown {
  return 1000000000n;
}

/** Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size. */
export function xaUmacPairFuel(): unknown {
  return 30000n;
}

/** Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry. */
export function xaUmacFuelErrP(msg: unknown): unknown {
  return (stringp(msg) && al_equal(msg, "Sandbox fuel limit exceeded"));
}

/** Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting. */
export function xaUmacUnqForms(ents: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return acc;
  } else {
    return xaUmacUnqForms(tail(ents), cons(head(head(ents)), acc));
  }
}

/**
 * (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
 * operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
 */
export function xaUmacCountSites(stk: unknown, rset: unknown, n: unknown, p: unknown): unknown {
  if ((stk === null)) {
    return cons(n, p);
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) === null)) {
      return xaUmacCountSites(rem, rset, n, p);
    } else {
      const hd = head(x);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") ||
          al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit")))) {
        return xaUmacCountSites(rem, rset, n, (p + 1n));
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tail(x)) &&
        (tail(tail(x)) === null))) {
        return xaUmacCountSites(xaUmacUnqForms(xaUmacPushQqUnq([cons(nth(1n, x), 0n)], null, null), rem), rset, n, (p + 1n));
      } else {
        return xaUmacCountSites(xaModPushAny(x, rem), rset, ((symbolp(hd) && (!(xaAvlGet(stringDowncase(al_str(hd)), rset) === null))) ? (n + 1n) : n), (p + 1n));
      }
    }
  }
}

/** Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`. */
export function xaUmacAllow(stk: unknown, rset: unknown): unknown {
  const cp = xaUmacCountSites(stk, rset, 0n, 0n);
  const a = (xaUmacSiteFuel() * head(cp));
  const b = (xaUmacPairFuel() * tail(cp));
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/**
 * Cold-bootstrap host probe: the Stage-0 VM's `xa-jit-sandbox-stats` is plain `xa-jit-sandbox` (2-slot `#(tag val)`),
 * while every native result carries stats, even the `#(err msg 0 0 ns)` a NUL in the name returns before any compile.
 */
/** @caps !jit */
export function xaUmacStage0HostP(): unknown {
  return al_bool((al_len(xaJitSandboxStats(null, ("__xam_probe" + bytesByte(0n)), null, "none", 1n, 1n)) === 2n));
}

/**
 * Caps of the expander's scratch sandbox: the non-forgeable `xa-macro-scratch-caps` marker on native hosts, else "none"
 * on the Stage-0 VM, whose interpreted sandbox takes only caps strings and never type-checks (the marker is moot).
 */
/** @caps !jit */
export function xaUmacScratchCaps(): unknown {
  if (al_truthy(xaUmacStage0HostP())) {
    return "none";
  } else {
    return xaMacroScratchCaps();
  }
}

/** One expansion attempt of walker entry `fn` within `min(avail, blim)` steps (a step-budget error when none are left). */
/** @caps !jit */
export function xaUmacRunBatch(bundle: unknown, fn: unknown, args: unknown, avail: unknown, blim: unknown): unknown {
  const cap = ((avail < blim) ? avail : blim);
  if ((cap <= 0n)) {
    return [sym("err"), "Macro expansion step budget exceeded", 0n, 0n];
  } else {
    return xaJitSandboxStats(bundle, fn, args, xaUmacScratchCaps(), 67108864n, cap);
  }
}

/** Steps a sandbox result reports in its stats slot 2 (0 for the Stage-0 VM's plain `#(tag val)` results). */
export function xaUmacResUsed(res: unknown): unknown {
  if ((vecp(res) && (al_len(res) > 2n) && numberp(al_at(res, 2n)))) {
    return al_at(res, 2n);
  } else {
    return 0n;
  }
}

/** The sandbox result copy refuses values nested deeper than 256 levels; the batch is then rerun flat. */
export function xaUmacDepthErrP(msg: unknown): unknown {
  return (
    stringp(msg) &&
    (
      al_equal(msg, "Maximum recursion depth exceeded") ||
      al_equal(msg, "Maximum recursion depth exceeded\n")
    )
  );
}

/** Pop `n` decoder stack values: `(values-in-push-order . rest-of-stack)`. */
export function xaUmacUnflatPop(n: unknown, vs: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return cons(acc, vs);
  } else {
    return xaUmacUnflatPop((n - 1n), tail(vs), cons(head(vs), acc));
  }
}

/**
 * Decode the postfix tokens of `__xam_flat_l` (`(x)` pushes atom x, 0 conses the top two values, n >= 1 packs the
 * top n - 1 into a vector) on an explicit stack, so any nesting depth rebuilds without native recursion.
 */
export function xaUmacUnflatLoop(toks: unknown, vs: unknown): unknown {
  if ((toks === null)) {
    return head(vs);
  } else if (pairp(head(toks))) {
    return xaUmacUnflatLoop(tail(toks), cons(head(head(toks)), vs));
  } else if (al_equal(head(toks), 0n)) {
    return xaUmacUnflatLoop(tail(toks), cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))));
  } else {
    const pk = xaUmacUnflatPop((head(toks) - 1n), vs, null);
    return xaUmacUnflatLoop(tail(toks), cons(vec(...head(pk)), tail(pk)));
  }
}

/**
 * Run macro-expansion batches inside capability-free (`xa-umac-scratch-caps`) `xa-jit-sandbox-stats`, halving batch
 * size on OOM, rerunning too deeply nested results flat (`__xam_expand_batch_flat`), and accounting fuel.
 */
/** @caps !jit */
export function xaUmacExecBatches(bundle: unknown, work: unknown, curId: unknown, curTot: unknown, amap: unknown, firstP: unknown, bsize: unknown, left: unknown, rset: unknown, seedMgs: unknown): unknown {
  if (((work === null) && (firstP === null))) {
    return cons(true, [amap, curId, curTot, left]);
  } else {
    const tk = xaUmacTakeN(work, bsize, null);
    const chunk = head(tk);
    const rem = tail(tk);
    const allow = xaUmacAllow([chunk], rset);
    const avail = (() => {
      const a = (left + allow);
      if ((a < xaUmacFuelCap())) {
        return a;
      } else {
        return xaUmacFuelCap();
      }
    })();
    const blim = (xaUmacBatchFuel() + allow);
    const args = [chunk, curId, curTot, seedMgs];
    const res0 = xaUmacRunBatch(bundle, "__xam_expand_batch", args, avail, blim);
    const used0 = xaUmacResUsed(res0);
    const flatP = ((!(al_equal(al_at(res0, 0n), sym("ok")))) ? xaUmacDepthErrP(al_at(res0, 1n)) : null);
    const avail1 = (al_truthy(flatP) ? (avail - used0) : avail);
    const res1 = (
      al_truthy(flatP)
        ? xaUmacRunBatch(bundle, "__xam_expand_batch_flat", args, avail1, blim)
        : res0
    );
    const res = (
      (al_truthy(flatP) && al_equal(al_at(res1, 0n), sym("ok")))
        ? [sym("ok"), cons(xaUmacUnflatLoop(head(al_at(res1, 1n)), null), tail(al_at(res1, 1n)))]
        : res1
    );
    const used = (al_truthy(flatP) ? (used0 + xaUmacResUsed(res1)) : used0);
    const left2 = (avail - used);
    if ((!(al_equal(al_at(res, 0n), sym("ok"))))) {
      const emsg0 = (stringp(al_at(res, 1n)) ? al_at(res, 1n) : formatSexp(al_at(res, 1n)));
      const emsg = (
        (al_truthy(xaUmacFuelErrP(emsg0)) && (avail1 < blim))
          ? "Macro expansion step budget exceeded"
          : emsg0
      );
      const clen = xaListLen(chunk);
      if (((clen > 1n) && al_truthy(xaUmacIsOomErrP(emsg)))) {
        return xaUmacExecBatches(bundle, work, curId, curTot, amap, firstP, al_div(clen, 2n), left2, rset, seedMgs);
      } else {
        return cons(null, emsg);
      }
    } else {
      const out = al_at(res, 1n);
      const pairs = nth(0n, out);
      const nid = nth(1n, out);
      const ntot = nth(2n, out);
      const amap2 = xaUmacPutBatch(pairs, amap);
      const seed2 = ((rem === null) ? seedMgs : xaUmacMgUniqLoop([pairs], xaUmacListToAvl(seedMgs, null), seedMgs));
      return xaUmacExecBatches(bundle, rem, nid, ntot, amap2, null, bsize, left2, rset, seed2);
    }
  }
}

/** Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions. */
export function xaUmacChkNoXamDefsLoop(stk: unknown): unknown {
  if ((pairp(stk) === null)) {
    return true;
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "def") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun-local"))) {
        const fn = xaDefHdrName(nth(1n, f));
        if (((!(fn === null)) && al_truthy(xaUmacXamPfxP(al_str(fn))))) {
          throw new Error(("Forbidden internal macro symbol in user code: " + al_str(fn)));
        } else {
          return xaUmacChkNoXamDefsLoop(rem);
        }
      } else if ((al_equal(hn, "module") && pairp(tail(tail(f))))) {
        return xaUmacChkNoXamDefsLoop(xaModPushAny(tail(tail(f)), rem));
      } else if (al_equal(hn, "progn")) {
        return xaUmacChkNoXamDefsLoop(xaModPushAny(tail(f), rem));
      } else if ((al_equal(hn, "__xa_mod_top") && pairp(tail(tail(f))))) {
        return xaUmacChkNoXamDefsLoop(cons(nth(2n, f), rem));
      } else {
        return xaUmacChkNoXamDefsLoop(rem);
      }
    } else {
      return xaUmacChkNoXamDefsLoop(rem);
    }
  }
}

/**
 * A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the sandbox
 * walker's helpers) nor hide a `defmacro` in a (progn ...); matches alien-eval's checks and messages.
 */
export function xaUmacChkNoXamDefs(forms: unknown): unknown {
  const _pg = xaUmacChkPrognDefmacroLoop(xaUmacTagForms(forms, null, null));
  return xaUmacChkNoXamDefsLoop(forms);
}

/** Push each form of a proper or dotted list onto `stk` as `(in-progn . form)` for `xa-umac-chk-progn-defmacro-loop`. */
export function xaUmacTagForms(xs: unknown, inPg: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaUmacTagForms(tail(xs), inPg, cons(cons(inPg, head(xs)), stk));
  } else if ((xs === null)) {
    return stk;
  } else {
    return cons(cons(inPg, xs), stk);
  }
}

/**
 * `defmacro`, `trait`, and `impl` are collected only at top level (or, for `defmacro`, directly in a module body), so
 * one inside a user-written `(progn ...)` would silently be dropped or diverge from `alien-eval`: reject it up front
 * (macro-emitted progns are spliced and collected later).
 */
export function xaUmacChkPrognDefmacroLoop(stk: unknown): unknown {
  if ((pairp(stk) === null)) {
    return true;
  } else {
    const it = head(stk);
    const f = tail(it);
    const rem = tail(stk);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_truthy(head(it)) && al_equal(hn, "defmacro"))) {
        throw new Error(("defmacro must be a top-level form, not inside (progn ...): " + formatSexp(nth(1n, f))));
      } else if ((al_truthy(head(it)) && (al_equal(hn, "trait") || al_equal(hn, "impl")))) {
        throw new Error(("Trait error: " + (hn + " must be a top-level form, not inside (progn ...)")));
      } else if ((al_equal(hn, "module") && pairp(tail(tail(f))))) {
        return xaUmacChkPrognDefmacroLoop(xaUmacTagForms(tail(tail(f)), head(it), rem));
      } else if (al_equal(hn, "progn")) {
        return xaUmacChkPrognDefmacroLoop(xaUmacTagForms(tail(f), true, rem));
      } else {
        return xaUmacChkPrognDefmacroLoop(rem);
      }
    } else {
      return xaUmacChkPrognDefmacroLoop(rem);
    }
  }
}

/**
 * Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
 * check fn/macro clashes and trait-method/macro clashes), optionally allowing host stash ops in trusted evaluator
 * builds; returns `(hasm mforms start-id imp-unqual)`.
 */
export function xaUmacPrepOpts(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  const forms = xaNormVecLits(forms0);
  const _chk = xaCheckNoInternalSymsOnlyOpts(forms, allowStash);
  const _chkx = xaUmacChkNoXamDefs(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const hasm = xaModHasFormsP(forms);
  const mres = (al_truthy(hasm) ? xaExpandModulesIfExt(forms, ifm) : cons(forms, null));
  const mforms = head(mres);
  const impUnqual = tail(mres);
  const _pchk = (al_truthy(hasm) ? xaModEnforcePrivs(mforms) : null);
  const _clash = xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, null));
  const _tmc = xaTrChkMacroCollide(mforms, ifm);
  const startId = (xaUmacMaxMgLoop([mforms], 0n) + 1n);
  const scope = (al_truthy(hasm) ? xaModScopeBindMap(forms, ifm) : null);
  return [hasm, mforms, startId, impUnqual, scope];
}

/** Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes). */
export function xaUmacPrep(forms0: unknown): unknown {
  return xaUmacPrepOpts(forms0, null, null);
}

/** Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking. */
export function xaUmacTopMacroNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) && pairp(tail(f)) && symbolp(nth(1n, f)))) {
      return xaUmacTopMacroNames(tail(forms), xaAvlPut(stringDowncase(al_str(nth(1n, f))), true, acc));
    } else {
      return xaUmacTopMacroNames(tail(forms), acc);
    }
  }
}

/** Reject programs that define the same name as both a function and a macro. */
export function xaUmacChkFnMacroClash(forms: unknown, mset: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const f = head(forms);
    const fn = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    if ((!(fn === null))) {
      const hn = stringDowncase(al_str(head(f)));
      const nm = stringDowncase(al_str(fn));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (!(xaAvlGet(nm, mset) === null)))) {
        throw new Error(("Name defined as both a function and a macro: " + nm));
      } else {
        return xaUmacChkFnMacroClash(tail(forms), mset);
      }
    } else {
      return xaUmacChkFnMacroClash(tail(forms), mset);
    }
  }
}

/**
 * Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
 * pulled into a macro expansion wave and are unreferenced by surviving runtime code.
 */
export function xaUmacPrivDefName(f: unknown): unknown {
  if ((pairp(f) &&
    symbolp(head(f)) &&
    pairp(tail(f)) &&
    pairp(tail(tail(f))) &&
    pairp(tail(tail(tail(f)))))) {
    const hd = stringDowncase(al_str(head(f)));
    const fn = xaDefHdrName(nth(1n, f));
    if (((!(fn === null)) && (al_equal(hd, "def-") || al_equal(hd, "defun-local")))) {
      return stringDowncase(al_str(fn));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form. */
export function xaUmacAnyDefName(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
    const hd = stringDowncase(al_str(head(f)));
    const fn = xaDefHdrName(nth(1n, f));
    if (((!(fn === null)) &&
      (al_equal(hd, "def") ||
        al_equal(hd, "defun") ||
        al_equal(hd, "def-") ||
        al_equal(hd, "defun-local")))) {
      return stringDowncase(al_str(fn));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
 * the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
 */
export function xaUmacMhOrigName(nm: unknown): unknown {
  const i = stringFind(nm, "/__xa_mh_", 0n);
  if ((i < 0n)) {
    return null;
  } else {
    return (al_sub(nm, 0n, (i + 1n)) + al_sub(nm, (i + 9n), al_len(nm)));
  }
}

/** Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates. */
export function xaUmacRecordPrivHelpers(helpers: unknown, hset: unknown): unknown {
  if ((helpers === null)) {
    return hset;
  } else {
    const nm = xaUmacPrivDefName(head(helpers));
    if ((nm === null)) {
      return xaUmacRecordPrivHelpers(tail(helpers), hset);
    } else {
      const orig = xaUmacMhOrigName(nm);
      return xaUmacRecordPrivHelpers(tail(helpers), xaAvlPut(nm, true, ((orig === null) ? hset : xaAvlPut(orig, true, hset))));
    }
  }
}

/** Check whether any parameter in a definition carries a refinement predicate. */
export function xaUmacParamsHaveRefP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      return true;
    } else {
      return xaUmacParamsHaveRefP(tail(ps));
    }
  }
}

/** Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning). */
export function xaUmacDefHasSpecP(f: unknown): unknown {
  if (((pairp(f) === null) ||
    (pairp(tail(f)) === null) ||
    (pairp(tail(tail(f))) === null) ||
    (pairp(tail(tail(tail(f)))) === null))) {
    return null;
  } else {
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const cs = xaSplitDefunContracts(nth(4n, sig), null, null, null);
    return al_or(
      xaUmacParamsHaveRefP(nth(2n, f)),
      () => al_or(
        (al_truthy(head(sig)) ? xaUmacRetRefP(nth(1n, sig)) : null),
        () => (
          al_bool((!(nth(0n, cs) === null))) ||
          (al_bool((!(nth(1n, cs) === null))) || al_bool((!(nth(2n, cs) === null))))
        )
      )
    );
  }
}

/** Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable. */
export function xaUmacIndexPruneCands(forms: unknown, hset: unknown, cmap: unknown, dups: unknown): unknown {
  if ((forms === null)) {
    return cons(cmap, dups);
  } else {
    const f = head(forms);
    const anm = xaUmacAnyDefName(f);
    if (((anm === null) || (xaAvlGet(anm, hset) === null))) {
      return xaUmacIndexPruneCands(tail(forms), hset, cmap, dups);
    } else {
      const pnm = xaUmacPrivDefName(f);
      if (((pnm === null) ||
        al_truthy(xaUmacDefHasSpecP(f)) ||
        (!(xaAvlGet(anm, cmap) === null)) ||
        (!(xaAvlGet(anm, dups) === null)))) {
        return xaUmacIndexPruneCands(tail(forms), hset, cmap, xaAvlPut(anm, true, dups));
      } else {
        return xaUmacIndexPruneCands(tail(forms), hset, xaAvlPut(pnm, f, cmap), dups);
      }
    }
  }
}

/** Check whether a top-level form is a non-duplicate prunable private macro helper. */
export function xaUmacIsPrunableCandP(f: unknown, cmap: unknown, dups: unknown): unknown {
  const nm = xaUmacPrivDefName(f);
  return (
    al_bool((!(nm === null))) &&
    (al_bool((!(xaAvlGet(nm, cmap) === null))) && al_bool((xaAvlGet(nm, dups) === null)))
  );
}

/** Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list. */
export function xaUmacAllSymsInLoop(stk: unknown, cmap: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      const s = stringDowncase(al_str(e));
      if (al_truthy(xaSbHasP(s, cmap))) {
        return xaUmacAllSymsInLoop(rem, cmap, cons(s, out));
      } else {
        return xaUmacAllSymsInLoop(rem, cmap, out);
      }
    } else if (pairp(e)) {
      return xaUmacAllSymsInLoop(cons(head(e), cons(tail(e), rem)), cmap, out);
    } else if (vecp(e)) {
      return xaUmacAllSymsInLoop(xaUmacPushVec(e, 0n, al_len(e), rem), cmap, out);
    } else {
      return xaUmacAllSymsInLoop(rem, cmap, out);
    }
  }
}

/** Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers. */
export function xaUmacCollectNoncandSyms(forms: unknown, cmap: unknown, dups: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacIsPrunableCandP(f, cmap, dups))) {
      return xaUmacCollectNoncandSyms(tail(forms), cmap, dups, acc);
    } else {
      return xaUmacCollectNoncandSyms(tail(forms), cmap, dups, xaUmacAllSymsInLoop([f], cmap, acc));
    }
  }
}

/** Compute the transitive set of private macro helpers still referenced by surviving runtime code. */
export function xaUmacLivePrivLoop(todo: unknown, cmap: unknown, dups: unknown, live: unknown): unknown {
  if ((todo === null)) {
    return live;
  } else {
    const nm = head(todo);
    const rem = tail(todo);
    const hit = xaAvlGet(nm, cmap);
    if (((!(hit === null)) && (xaAvlGet(nm, dups) === null) && (xaAvlGet(nm, live) === null))) {
      const f = tail(hit);
      return xaUmacLivePrivLoop(xaUmacAllSymsLoop([tail(tail(f))], rem), cmap, dups, xaAvlPut(nm, true, live));
    } else {
      return xaUmacLivePrivLoop(rem, cmap, dups, live);
    }
  }
}

/** Drop unreferenced compile-time-only private macro helpers from the post-expansion form list. */
export function xaUmacFilterLivePrivs(forms: unknown, cmap: unknown, dups: unknown, live: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacIsPrunableCandP(f, cmap, dups)) &&
      (xaAvlGet(xaUmacPrivDefName(f), live) === null))) {
      return xaUmacFilterLivePrivs(tail(forms), cmap, dups, live, acc);
    } else {
      return xaUmacFilterLivePrivs(tail(forms), cmap, dups, live, cons(f, acc));
    }
  }
}

/** Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete. */
export function xaUmacPruneDeadHelpers(forms: unknown, hset: unknown): unknown {
  if ((hset === null)) {
    return forms;
  } else {
    const idx = xaUmacIndexPruneCands(forms, hset, null, null);
    const cmap = head(idx);
    const dups = tail(idx);
    if ((cmap === null)) {
      return forms;
    } else {
      const seeds = xaUmacCollectNoncandSyms(forms, cmap, dups, null);
      const live = xaUmacLivePrivLoop(seeds, cmap, dups, null);
      return xaUmacFilterLivePrivs(forms, cmap, dups, live, null);
    }
  }
}

/**
 * Plan one macro-expansion wave: reject any trait-method/macro collision (catching wave-generated macros), split ready
 * macros, compile dispatchers+walker bundle, and partition forms into work batches.
 */
export function xaUmacPlanPassIf(forms: unknown, allowPre: unknown, ifm: unknown): unknown {
  const _tmc = (al_truthy(allowPre) ? true : xaTrChkMacroCollide(forms, ifm));
  const col = xaUmacCollectMacros(forms, null, null);
  const allMset = head(col);
  const macs = tail(col);
  const hm = xaUmacIndexHelpersIn(forms, null, null, allowPre);
  const sp = xaUmacSplitReady(macs, allMset, head(hm), tail(hm), null, null, cons(null, null), null);
  const ready = nth(0n, sp);
  const helpers = nth(2n, sp);
  if ((ready === null)) {
    return cons(
      null,
      "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
    );
  } else {
    const _xchk1 = xaUmacChkNoXamIn(ready, allowPre);
    const _xchk2 = xaUmacChkNoXamIn(helpers, allowPre);
    const pmInfo = xaModFindPrivmeta(forms, null, null, null, null);
    const privmap = nth(1n, pmInfo);
    const hasauth = nth(2n, pmInfo);
    const authcounts = (al_truthy(hasauth) ? nth(3n, pmInfo) : null);
    const preMset = (al_truthy(allowPre) ? xaXaoBeforeSepMacs(forms, null) : null);
    const crMacs = xaUmacCompileReady(ready, 0n, null, null, null, null, privmap, hasauth, authcounts, preMset, null);
    const macFns = head(crMacs);
    const forms2 = (al_truthy(hasauth) ? xaModUpdatePrivmeta(forms, tail(crMacs), null) : forms);
    const walker = xaStdParseLisp(xaUmacWalkerSrc());
    const bundle = xaAppendFast(helpers, xaAppendFast(macFns, walker));
    const rset = xaUmacReadySet(ready, null);
    const part = xaUmacPartition(forms2, rset, 0n, null, null);
    return cons(true, [bundle, head(part), tail(part), rset, helpers]);
  }
}

/** Plan one macro-expansion wave with no sibling interface metadata. */
export function xaUmacPlanPassIn(forms: unknown, allowPre: unknown): unknown {
  return xaUmacPlanPassIf(forms, allowPre, null);
}

/** Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed. */
export function xaUmacPlanPass(forms: unknown): unknown {
  return xaUmacPlanPassIf(forms, null, null);
}

/**
 * Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, tracking every macro name defined
 * in the unit across all waves (`seen-unit`, scanning forms after `__xa_xao_unit_sep__` when `allow-pre`) and
 * rejecting every wave's and final post-expansion traits colliding with cumulative unit macros or unqualified imports
 * (`imp-unqual`); cross-unit prelude macro collisions are reported with exact owner paths by `alien-link`.
 * Returns `(t final-forms hset seen-unit)` or `(nil . err-msg)`.
 */
/** @caps !jit */
export function xaUmacRunPassCore(forms: unknown, startId: unknown, passNum: unknown, allowPre: unknown, hset: unknown, left: unknown, ifm: unknown, seenUnit: unknown, impUnqual: unknown): unknown {
  const uforms = (al_truthy(allowPre) ? xaXaoAfterSep(forms) : forms);
  const seenUnit2 = xaTrMacroNames(uforms, seenUnit);
  const _tmc = xaTrChkMacroSet(uforms, ifm, seenUnit2);
  const _tic = xaTrChkUnqualImports(uforms, ifm, impUnqual);
  const _tnc = xaUmacChkTraitNames(uforms, impUnqual);
  if ((xaUmacHasDefmacroP(forms) === null)) {
    return cons(true, [forms, hset, seenUnit2]);
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const _pchk = (al_equal(passNum, 0n) ? xaModChkPrivsPre(uforms) : true);
    const plan = xaUmacPlanPassIf(forms, allowPre, ifm);
    if ((head(plan) === null)) {
      return plan;
    } else {
      const pinfo = tail(plan);
      const bundle = nth(0n, pinfo);
      const skel = nth(1n, pinfo);
      const work = nth(2n, pinfo);
      const hset2 = xaUmacRecordPrivHelpers(nth(4n, pinfo), hset);
      const smgs = xaUmacMgUniqLoop([forms], null, null);
      const bres = xaUmacExecBatches(bundle, work, startId, 0n, null, true, 512n, left, nth(3n, pinfo), smgs);
      if ((head(bres) === null)) {
        return bres;
      } else {
        const bo = tail(bres);
        const nforms = xaUmacSpliceSkel(skel, nth(0n, bo), null);
        const nid = nth(1n, bo);
        return xaUmacRunPassCore(nforms, nid, (passNum + 1n), allowPre, hset2, nth(3n, bo), ifm, seenUnit2, impUnqual);
      }
    }
  }
}

/**
 * Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, checking trait/macro collisions
 * against both `forms` and sibling metadata `ifm` on every wave and accumulating private macro helper candidates.
 */
/** @caps !jit */
export function xaUmacRunPassIf(forms: unknown, startId: unknown, passNum: unknown, allowPre: unknown, hset: unknown, left: unknown, ifm: unknown): unknown {
  const res = xaUmacRunPassCore(forms, startId, passNum, allowPre, hset, left, ifm, null, null);
  if ((head(res) === null)) {
    return res;
  } else {
    return cons(true, cons(nth(0n, tail(res)), nth(1n, tail(res))));
  }
}

/** Execute iterative macro-expansion waves with no sibling interface metadata. */
/** @caps !jit */
export function xaUmacRunPassH(forms: unknown, startId: unknown, passNum: unknown, allowPre: unknown, hset: unknown, left: unknown): unknown {
  return xaUmacRunPassIf(forms, startId, passNum, allowPre, hset, left, null);
}

/**
 * Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
 * imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds. When
 * `mpm-allowed` is non-nil (Tier-1 private-module expansion), any Wave >= 1 macro input introducing a new
 * unqualified non-gensym symbol absent from the original source fails closed so dynamic multi-wave synthesis cannot
 * bypass caller ambient-shadow checks.
 */
/** @caps (!try !jit) */
export function xaUmacRunPassTryMpm(forms: unknown, startId: unknown, passNum: unknown, hset: unknown, left: unknown, seenAll: unknown, impUnqual: unknown, mpmAllowed: unknown): unknown {
  const htry = xaTry(
    (() => {
      const seen2 = xaTrMacroNames(forms, seenAll);
      const _tmc = xaTrChkMacroSet(forms, null, seen2);
      const _tic = xaTrChkUnqualImports(forms, null, impUnqual);
      const _tnc = xaUmacChkTraitNames(forms, impUnqual);
      const hasm = xaUmacHasDefmacroP(forms);
      const _symc = (
        (al_truthy(hasm) && (passNum > 0n) && (!(mpmAllowed === null)))
          ? xaMpmChkWaveSymsLoop([forms], mpmAllowed)
          : true
      );
      return cons(hasm, seen2);
    })
  );
  if ((!(al_equal(al_at(htry, 0n), sym("ok"))))) {
    return cons(null, (stringp(al_at(htry, 1n)) ? al_at(htry, 1n) : formatSexp(al_at(htry, 1n))));
  } else if ((head(al_at(htry, 1n)) === null)) {
    return cons(true, cons(forms, hset));
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const seen2 = tail(al_at(htry, 1n));
    const ptry = xaTry(
      (() => {
        const _pchk = (al_equal(passNum, 0n) ? xaModChkPrivsPre(forms) : true);
        return xaUmacPlanPass(forms);
      })
    );
    if ((!(al_equal(al_at(ptry, 0n), sym("ok"))))) {
      return cons(null, (stringp(al_at(ptry, 1n)) ? al_at(ptry, 1n) : formatSexp(al_at(ptry, 1n))));
    } else {
      const plan = al_at(ptry, 1n);
      if ((head(plan) === null)) {
        return plan;
      } else {
        const pinfo = tail(plan);
        const bundle = nth(0n, pinfo);
        const skel = nth(1n, pinfo);
        const work = nth(2n, pinfo);
        const hset2 = xaUmacRecordPrivHelpers(nth(4n, pinfo), hset);
        const smgs = xaUmacMgUniqLoop([forms], null, null);
        const bres = xaUmacExecBatches(bundle, work, startId, 0n, null, true, 512n, left, nth(3n, pinfo), smgs);
        if ((head(bres) === null)) {
          return bres;
        } else {
          const bo = tail(bres);
          const stry = xaTry(
            (() => {
              return xaUmacSpliceSkel(skel, nth(0n, bo), null);
            })
          );
          if ((!(al_equal(al_at(stry, 0n), sym("ok"))))) {
            return cons(null, (stringp(al_at(stry, 1n)) ? al_at(stry, 1n) : formatSexp(al_at(stry, 1n))));
          } else {
            const nforms = al_at(stry, 1n);
            const nid = nth(1n, bo);
            return xaUmacRunPassTryMpm(nforms, nid, (passNum + 1n), hset2, nth(3n, bo), seen2, impUnqual, mpmAllowed);
          }
        }
      }
    }
  }
}

/**
 * Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
 * imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds.
 */
/** @caps (!try !jit) */
export function xaUmacRunPassTryCore(forms: unknown, startId: unknown, passNum: unknown, hset: unknown, left: unknown, seenAll: unknown, impUnqual: unknown): unknown {
  return xaUmacRunPassTryMpm(forms, startId, passNum, hset, left, seenAll, impUnqual, null);
}

/** Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server. */
/** @caps (!try !jit) */
export function xaUmacRunPassTryH(forms: unknown, startId: unknown, passNum: unknown, hset: unknown, left: unknown): unknown {
  return xaUmacRunPassTryCore(forms, startId, passNum, hset, left, null, null);
}

/**
 * macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
 * from the expanded program so the run-time code is exactly the module's own definitions
 */
export function xaMhCopyFormP(f: unknown): unknown {
  const fn = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
  return (
    (!(fn === null))
      ? (
        al_truthy((() => {
          const hn = stringDowncase(al_str(head(f)));
          return (
            al_equal(hn, "def") ||
            (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
          );
        })())
          ? al_bool((stringFind(stringDowncase(al_str(fn)), "/__xa_mh_", 0n) >= 0n))
          : null
      )
      : null
  );
}

/** Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list. */
export function xaMhStripLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else if (al_truthy(xaMhCopyFormP(head(forms)))) {
    return xaMhStripLoop(tail(forms), acc);
  } else {
    return xaMhStripLoop(tail(forms), cons(head(forms), acc));
  }
}

/** Entry point removing module-internal macro-time helper copies after macro expansion finishes. */
export function xaMhStrip(forms: unknown): unknown {
  return xaMhStripLoop(forms, null);
}

/**
 * Privacy map of the `__xa_mod_priv_meta` record that module flattening put in macro-expanded `forms` (nil without
 * modules): enforcement strips the record before struct/data/trait expansion runs, so callers keep the map.
 */
export function xaUmacOutPrivmap(hasm: unknown, forms: unknown): unknown {
  if (al_truthy(hasm)) {
    return nth(1n, xaModFindPrivmeta(forms, null, null, null, null));
  } else {
    return null;
  }
}

/**
 * Give the helpers struct/data/trait expansion generated after a user-macro expansion stripped `__xa_mod_priv_meta`
 * (`make-*`, predicates, accessors, updaters, impl helpers, specializations of a private generic) the module privacy
 * the final enforcement of a macro-free build gives them, so `--no-macro-cache` matches a warm Tier-1 build byte for
 * byte.
 */
export function xaModLocalizeGenPrivs(forms: unknown, pm: unknown): unknown {
  return xaModLocalizePrivDefs(forms, pm, null);
}

/**
 * Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
 * dead private helpers (optionally allowing host stash ops in trusted evaluator builds); returns
 * `(t forms . privmap)` (see `xa-umac-out-privmap`) or `(nil . err-msg)`.
 */
/** @caps !jit */
export function xaExpandUserMacrosSafeOpts(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  if ((xaUmacHasDefmacroP(forms0) === null)) {
    const _chkx = xaUmacChkNoXamDefs(forms0);
    return cons(true, cons(forms0, null));
  } else {
    const pr = xaUmacPrepOpts(forms0, allowStash, ifm);
    const hasm = nth(0n, pr);
    const mforms = nth(1n, pr);
    const startId = nth(2n, pr);
    const impUnqual = nth(3n, pr);
    const scope = nth(4n, pr);
    const res = xaUmacRunPassCore(mforms, startId, 0n, null, null, xaUmacTotalFuel(), ifm, null, impUnqual);
    if ((head(res) === null)) {
      return res;
    } else {
      const out0 = nth(0n, tail(res));
      const hset = nth(1n, tail(res));
      const out1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(out0)) : out0);
      const _chk = xaCheckNoInternalOpsOpts(out1, allowStash);
      const _msc = xaUmacChkScopeTraits(out1, scope);
      const out = xaUmacPruneDeadHelpers(out1, hset);
      return cons(true, cons(out, xaUmacOutPrivmap(hasm, out0)));
    }
  }
}

/** Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t forms . privmap)` or `(nil . err-msg)`. */
/** @caps (!try !jit) */
export function xaExpandUserMacrosTry(forms0: unknown): unknown {
  const htry = xaTry(
    (() => {
      return xaUmacHasDefmacroP(forms0);
    })
  );
  if ((!(al_equal(al_at(htry, 0n), sym("ok"))))) {
    return cons(null, (stringp(al_at(htry, 1n)) ? al_at(htry, 1n) : formatSexp(al_at(htry, 1n))));
  } else if ((al_at(htry, 1n) === null)) {
    const xtry = xaTry(
      (() => {
        return xaUmacChkNoXamDefs(forms0);
      })
    );
    if (al_equal(al_at(xtry, 0n), sym("ok"))) {
      return cons(true, cons(forms0, null));
    } else {
      return cons(null, (stringp(al_at(xtry, 1n)) ? al_at(xtry, 1n) : formatSexp(al_at(xtry, 1n))));
    }
  } else {
    const ptry = xaTry(
      (() => {
        return xaUmacPrep(forms0);
      })
    );
    if ((!(al_equal(al_at(ptry, 0n), sym("ok"))))) {
      return cons(null, (stringp(al_at(ptry, 1n)) ? al_at(ptry, 1n) : formatSexp(al_at(ptry, 1n))));
    } else {
      const pr = al_at(ptry, 1n);
      const hasm = nth(0n, pr);
      const mforms = nth(1n, pr);
      const startId = nth(2n, pr);
      const impUnqual = nth(3n, pr);
      const scope = nth(4n, pr);
      const res = xaUmacRunPassTryCore(mforms, startId, 0n, null, xaUmacTotalFuel(), null, impUnqual);
      if ((head(res) === null)) {
        return res;
      } else {
        const etry = xaTry(
          (() => {
            const out0 = head(tail(res));
            const hset = tail(tail(res));
            const out1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(out0)) : out0);
            const _chk = xaCheckNoInternalOps(out1);
            const _msc = xaUmacChkScopeTraits(out1, scope);
            return cons(xaUmacPruneDeadHelpers(out1, hset), xaUmacOutPrivmap(hasm, out0));
          })
        );
        if (al_equal(al_at(etry, 0n), sym("ok"))) {
          return cons(true, al_at(etry, 1n));
        } else {
          return cons(null, (stringp(al_at(etry, 1n)) ? al_at(etry, 1n) : formatSexp(al_at(etry, 1n))));
        }
      }
    }
  }
}

/** Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops). */
/** @caps !jit */
export function xaExpandUserMacrosOpts(forms0: unknown, allowStash: unknown): unknown {
  return xaExpandUserMacrosIf(forms0, allowStash, null);
}

/**
 * Expand user macros (field type names of sibling XIF metadata `ifm` recognized), raising a compile error on failure;
 * returns `(forms . privmap)` for `xa-mod-localize-gen-privs`.
 */
/** @caps !jit */
export function xaExpandUserMacrosPm(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  const forms1 = forms0;
  const spm = null;
  if ((xaUmacHasDefmacroP(forms1) === null)) {
    const _chkx = xaUmacChkNoXamDefs(forms1);
    return cons(forms1, spm);
  } else {
    const r = xaExpandUserMacrosSafeOpts(forms1, allowStash, ifm);
    if (al_truthy(head(r))) {
      return cons(head(tail(r)), ((tail(tail(r)) === null) ? spm : tail(tail(r))));
    } else {
      throw new Error(("Macro expansion error: " + tail(r)));
    }
  }
}

/** Expand user macros after recognizing field type names supplied by sibling XIF metadata. */
/** @caps !jit */
export function xaExpandUserMacrosIf(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  return head(xaExpandUserMacrosPm(forms0, allowStash, ifm));
}

/** Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists). */
/** @caps !jit */
export function xaExpandUserMacros(forms0: unknown): unknown {
  return xaExpandUserMacrosOpts(forms0, null);
}

/** Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules. */
/** @caps !jit */
export function xaExpandProgram(forms0: unknown): unknown {
  return xaExpandProgramIf(forms0, null);
}

/** Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix. */
export function xaFmtF64HasDotExpP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const cc = al_at(s, i);
    if ((al_equal(cc, 46n) || al_equal(cc, 101n) || al_equal(cc, 69n))) {
      return true;
    } else {
      return xaFmtF64HasDotExpP(s, (i + 1n), n);
    }
  }
}

/**
 * Format an `f64` value as valid readable Alien source (`1e999`, `-1e999`, or decimal with `.0`), failing closed on
 * `NaN` because Alien's reader has no `NaN` literal (emitting `(f64 "nan")` corrupts quoted data and invites capture).
 */
export function xaFmtSrcF64(x: unknown): unknown {
  if ((!(x === x))) {
    throw new Error("Cannot serialize f64 NaN as Alien source (no NaN reader literal)");
  } else {
    const s = f64ToStr(x);
    if (al_equal(s, "inf")) {
      return "1e999";
    } else if (al_equal(s, "-inf")) {
      return "-1e999";
    } else if (al_truthy(xaFmtF64HasDotExpP(s, 0n, al_len(s)))) {
      return s;
    } else {
      return (s + ".0");
    }
  }
}

/** Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`. */
export function xaFmtSrcIsVeclitP(v: unknown): unknown {
  if ((pairp(v) === null)) {
    return null;
  } else {
    const hd = head(v);
    return (symbolp(hd) ? (al_equal(al_str(hd), "__xa_vec_lit") ? xaStdProperListP(tail(v)) : null) : null);
  }
}

/** Recognize a proper 2-element `(unquote x)`, `(unquote-splicing x)`, or `(quasiquote x)` form for quasiquote depth tracking. */
export function xaFmtSrcIsQqFormP(v: unknown): unknown {
  if ((pairp(v) && symbolp(head(v)) && pairp(tail(v)) && (tail(tail(v)) === null))) {
    const hn = stringDowncase(al_str(head(v)));
    return (al_equal(hn, "unquote") || (al_equal(hn, "unquote-splicing") || al_equal(hn, "quasiquote")));
  } else {
    return null;
  }
}

/** Return the element printer mode for vectors (`mode` inside `case` keys or quasiquote templates, else `4`). */
export function xaFmtSrcVecMode(mode: unknown): unknown {
  if ((al_equal(mode, 6n) || (mode >= 10n))) {
    return mode;
  } else {
    return 4n;
  }
}

/** Push reversed list elements onto the worklist using `(m0 m1 m2)` for indices `0`, `1`, and `>= 2`. */
export function xaFmtSrcPushRevModes(relems: unknown, idx: unknown, m0: unknown, m1: unknown, m2: unknown, stk: unknown): unknown {
  if ((relems === null)) {
    return stk;
  } else {
    const itm = head(relems);
    const nxt = tail(relems);
    const em = (al_equal(idx, 0n) ? m0 : (al_equal(idx, 1n) ? m1 : m2));
    const s1 = cons(cons(1n, cons(em, itm)), stk);
    if ((nxt === null)) {
      return s1;
    } else {
      const s2 = cons(cons(0n, " "), s1);
      return xaFmtSrcPushRevModes(nxt, (idx - 1n), m0, m1, m2, s2);
    }
  }
}

/** Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist. */
export function xaFmtSrcPushRevElems(relems: unknown, mode: unknown, stk: unknown): unknown {
  if ((relems === null)) {
    return stk;
  } else {
    const itm = head(relems);
    const nxt = tail(relems);
    const s1 = cons(cons(1n, cons(mode, itm)), stk);
    if ((nxt === null)) {
      return s1;
    } else {
      const s2 = cons(cons(0n, " "), s1);
      return xaFmtSrcPushRevElems(nxt, mode, s2);
    }
  }
}

/** Push vector elements separated by spaces onto the iterative source-printer worklist using `vmode`. */
export function xaFmtSrcPushVecElems(v: unknown, i: unknown, vmode: unknown, stk: unknown): unknown {
  if ((i < 0n)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, cons(vmode, al_vec_ref(v, i))), stk);
    const s2 = ((i > 0n) ? cons(cons(0n, " "), s1) : s1);
    return xaFmtSrcPushVecElems(v, (i - 1n), vmode, s2);
  }
}

/** Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist. */
export function xaFmtSrcPairTail(tail_2: unknown, mode: unknown, stk: unknown): unknown {
  if ((tail_2 === null)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, cons(mode, tail_2)), stk);
    return cons(cons(0n, " . "), s1);
  }
}

/**
 * Collect a list spine in reverse order with element count and terminating tail, stopping before embedded
 * `__xa_vec_lit` forms (and before dotted `unquote`/`unquote-splicing`/`quasiquote` tails inside quasiquote).
 */
export function xaFmtSrcCollectList(cur: unknown, mode: unknown, acc: unknown, cnt: unknown): unknown {
  if ((pairp(cur) === null)) {
    return [acc, cur, cnt];
  } else if (al_truthy(xaFmtSrcIsVeclitP(cur))) {
    return [acc, cur, cnt];
  } else if (((mode >= 10n) && (cnt > 0n) && al_truthy(xaFmtSrcIsQqFormP(cur)))) {
    return [acc, cur, cnt];
  } else {
    return xaFmtSrcCollectList(tail(cur), mode, cons(head(cur), acc), (cnt + 1n));
  }
}

/**
 * Compute `(m0 m1 m2)` child modes for a list pair, mirroring `xa-nvl-modes` / `xa-nvl-visit-qq-pair` so
 * code-position `(quote <f64>)` unquotes only in true code mode (never inside quotes, quasiquotes, or `case` keys).
 */
export function xaFmtSrcListModes(mode: unknown, item: unknown): unknown {
  const hd = head(item);
  const tl = tail(item);
  const hn = (symbolp(hd) ? stringDowncase(al_str(hd)) : "");
  if ((mode >= 10n)) {
    if (((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      const nk = (al_equal(mode, 10n) ? 1n : (mode - 1n));
      return [1n, nk, nk];
    } else if ((al_equal(hn, "quasiquote") && pairp(tl) && (tail(tl) === null))) {
      return [1n, (mode + 1n), (mode + 1n)];
    } else {
      return [mode, mode, mode];
    }
  } else if (al_equal(mode, 4n)) {
    return [4n, 4n, 4n];
  } else if (al_equal(mode, 6n)) {
    return [6n, 6n, 6n];
  } else if (al_equal(mode, 5n)) {
    return [6n, 1n, 1n];
  } else if (al_equal(hn, "quote")) {
    return [1n, 4n, 4n];
  } else if (al_equal(hn, "quasiquote")) {
    return [1n, 10n, 10n];
  } else if (al_equal(hn, "case")) {
    return [1n, 1n, 5n];
  } else {
    return [1n, 1n, 1n];
  }
}

/** Render a pair form as `#(...)`, `'datum` (unquoting f64 only in true code mode), or a proper/dotted list. */
export function xaFmtSrcPair(item: unknown, mode: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if (al_truthy(xaFmtSrcIsVeclitP(item))) {
    const elems = tail(item);
    if ((elems === null)) {
      return xaFmtSrcLoop(stk, cons("#()", out), lp, rp);
    } else {
      const s1 = cons(cons(0n, rp), stk);
      const s2 = xaFmtSrcPushRevElems(reverse(elems), xaFmtSrcVecMode(mode), s1);
      return xaFmtSrcLoop(s2, cons(("#" + lp), out), lp, rp);
    }
  } else if (al_truthy(xaStdIsQuoteForm(item))) {
    const qval = nth(1n, item);
    if ((al_equal(mode, 1n) && f64p(qval))) {
      return xaFmtSrcLoop(stk, cons(xaFmtSrcF64(qval), out), lp, rp);
    } else {
      return xaFmtSrcLoop(cons(cons(1n, cons(4n, qval)), stk), cons("'", out), lp, rp);
    }
  } else {
    const col = xaFmtSrcCollectList(item, mode, null, 0n);
    const relems = nth(0n, col);
    const tail_2 = nth(1n, col);
    const cnt = nth(2n, col);
    const ms = xaFmtSrcListModes(mode, item);
    const m0 = nth(0n, ms);
    const m1 = nth(1n, ms);
    const m2 = nth(2n, ms);
    const s1 = cons(cons(0n, rp), stk);
    const s2 = xaFmtSrcPairTail(tail_2, m2, s1);
    const s3 = xaFmtSrcPushRevModes(relems, (cnt - 1n), m0, m1, m2, s2);
    return xaFmtSrcLoop(s3, cons(lp, out), lp, rp);
  }
}

/** Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text. */
export function xaFmtSrcLoop(stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if ((stk === null)) {
    return xaStdJoinRev(out);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    if (al_equal(tag, 0n)) {
      return xaFmtSrcLoop(rem, cons(tail(top), out), lp, rp);
    } else {
      const payload = tail(top);
      const mode = head(payload);
      const item = tail(payload);
      if ((item === null)) {
        return xaFmtSrcLoop(rem, cons("nil", out), lp, rp);
      } else if (symbolp(item)) {
        return xaFmtSrcLoop(rem, cons(xaStdSymRepr(al_str(item)), out), lp, rp);
      } else if (f64p(item)) {
        return xaFmtSrcLoop(rem, cons(xaFmtSrcF64(item), out), lp, rp);
      } else if (numberp(item)) {
        return xaFmtSrcLoop(rem, cons(al_str(item), out), lp, rp);
      } else if (stringp(item)) {
        return xaFmtSrcLoop(rem, cons(xaStdEscapeStr(item), out), lp, rp);
      } else if (vecp(item)) {
        const n = al_len(item);
        if (al_equal(n, 0n)) {
          return xaFmtSrcLoop(rem, cons("#()", out), lp, rp);
        } else {
          const s1 = cons(cons(0n, rp), rem);
          const s2 = xaFmtSrcPushVecElems(item, (n - 1n), xaFmtSrcVecMode(mode), s1);
          return xaFmtSrcLoop(s2, cons(("#" + lp), out), lp, rp);
        }
      } else if (pairp(item)) {
        return xaFmtSrcPair(item, mode, rem, out, lp, rp);
      } else {
        return xaFmtSrcLoop(rem, cons(formatSexp(item), out), lp, rp);
      }
    }
  }
}

/** Format a sequence of top-level expanded forms separated by blank lines into a source program string. */
export function xaFmtSrcProgLoop(forms: unknown, acc: unknown, lp: unknown, rp: unknown): unknown {
  if ((forms === null)) {
    return xaStdJoinRev(cons("\n", acc));
  } else {
    const job = cons(1n, cons(1n, head(forms)));
    const fstr = xaFmtSrcLoop([job], null, lp, rp);
    const nxt = tail(forms);
    if ((nxt === null)) {
      return xaFmtSrcProgLoop(nxt, cons(fstr, acc), lp, rp);
    } else {
      return xaFmtSrcProgLoop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp);
    }
  }
}

/** Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set. */
export function xaXaoAddModExps(mname: unknown, syms: unknown, acc: unknown): unknown {
  if ((pairp(syms) === null)) {
    return acc;
  } else {
    const s = head(syms);
    if (symbolp(s)) {
      return xaXaoAddModExps(mname, tail(syms), xaAvlPut((mname + ("/" + stringDowncase(al_str(s)))), true, acc));
    } else {
      return xaXaoAddModExps(mname, tail(syms), acc);
    }
  }
}

/** Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported. */
export function xaXaoScanModExps(mname: unknown, body: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "export"))) {
      return xaXaoScanModExps(mname, tail(body), xaXaoAddModExps(mname, tail(f), acc));
    } else {
      return xaXaoScanModExps(mname, tail(body), acc);
    }
  }
}

/** Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit. */
export function xaXaoUnitModExports(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)))) {
      return xaXaoUnitModExports(tail(forms), xaXaoScanModExps(stringDowncase(al_str(nth(1n, f))), tail(tail(f)), acc));
    } else {
      return xaXaoUnitModExports(tail(forms), acc);
    }
  }
}

/** Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`). */
export function xaXaoCollectPrivRmap(forms: unknown, uid: unknown, rmap: unknown): unknown {
  if ((pairp(forms) === null)) {
    return rmap;
  } else {
    const f = head(forms);
    const fn = (
      (pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && (xaListLen(f) >= 4n))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    if ((!(fn === null))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "def-") || al_equal(hn, "defun-local"))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(al_str(fn));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
        } else {
          const mangled = stringToSymbol(("__xam_p" + (al_str(uid) + ("_" + nm))));
          return xaXaoCollectPrivRmap(tail(forms), uid, xaAvlPut(nm, mangled, rmap));
        }
      } else {
        return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
      }
    } else {
      return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
    }
  }
}

/** CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling. */
export function xaXaoArwList(xs: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaXaoArwCo(null, kstk);
  } else if (pairp(xs)) {
    return xaXaoArwEv(head(xs), rmap, lex, cons([0n, null, tail(xs), rmap, lex], kstk));
  } else {
    return xaXaoArwEv(xs, rmap, lex, kstk);
  }
}

/** Element-by-element XAO alpha-renamer for `__xa_vec_lit` inside quasiquote templates. */
export function xaXaoArwQqVec(xs: unknown, depth: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xaXaoArwCo(xs, kstk);
  } else {
    return xaXaoArwQq(head(xs), depth, rmap, lex, cons([14n, tail(xs), depth, rmap, lex], kstk));
  }
}

/** CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes. */
export function xaXaoArwQq(form: unknown, depth: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((pairp(form) === null)) {
    return xaXaoArwCo(form, kstk);
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
      return xaXaoArwQqVec(tl, depth, rmap, lex, cons([4n, hd], kstk));
    } else if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "unquote") ||
        al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if (al_equal(depth, 0n)) {
        return xaXaoArwEv(head(tl), rmap, lex, cons([5n, hd], kstk));
      } else {
        return xaXaoArwQq(head(tl), (depth - 1n), rmap, lex, cons([5n, hd], kstk));
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaXaoArwQq(head(tl), (depth + 1n), rmap, lex, cons([5n, hd], kstk));
    } else {
      return xaXaoArwQq(hd, depth, rmap, lex, cons([3n, tl, depth, rmap, lex], kstk));
    }
  }
}

/** CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing. */
export function xaXaoArwLetStep(hd: unknown, nd: unknown, td: unknown, body: unknown, blex: unknown, isSt: unknown, olex: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((td === null)) {
    return xaXaoArwList(body, rmap, blex, cons([1n, [hd, reverse(nd)]], kstk));
  } else {
    const b0 = head(td);
    const nlex = (al_truthy(isSt) ? blex : olex);
    if ((pairp(b0) && pairp(tail(b0)) && (tail(tail(b0)) === null))) {
      return xaXaoArwEv(nth(1n, b0), rmap, nlex, cons(
        [2n, hd, nd, tail(td), body, head(b0), xaUmacBindOneAvl(head(b0), blex), isSt, olex, rmap],
        kstk
      ));
    } else if ((pairp(b0) && (tail(b0) === null))) {
      return xaXaoArwLetStep(hd, cons(b0, nd), tail(td), body, xaUmacBindOneAvl(head(b0), blex), isSt, olex, rmap, kstk);
    } else if (symbolp(b0)) {
      return xaXaoArwLetStep(hd, cons(b0, nd), tail(td), body, xaUmacBindOneAvl(b0, blex), isSt, olex, rmap, kstk);
    } else {
      return xaXaoArwList(body, rmap, blex, cons([1n, [hd, xaAppendFast(reverse(nd), td)]], kstk));
    }
  }
}

/** CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched. */
export function xaXaoArwCase(cls: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return xaXaoArwCo(cls, kstk);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaXaoArwList(tail(cl), rmap, lex, cons([6n, null, tail(cls), head(cl), rmap, lex], kstk));
    } else {
      return xaXaoArwCo(cls, kstk);
    }
  }
}

/** CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables. */
export function xaXaoArwMatchCl(cl: unknown, done: unknown, rest: unknown, isrecv: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
    return xaXaoArwCo(cl, cons([8n, done, rest, isrecv, rmap, lex], kstk));
  } else {
    const pat = head(cl);
    const crem = tail(cl);
    if ((al_truthy(isrecv) &&
      pairp(pat) &&
      symbolp(head(pat)) &&
      al_equal(stringDowncase(al_str(head(pat))), ":after") &&
      pairp(tail(pat)))) {
      return xaXaoArwEv(nth(1n, pat), rmap, lex, cons([9n, done, rest, head(pat), crem, isrecv, rmap, lex], kstk));
    } else {
      const nlex = xaUmacClausePatLexAvl(pat, lex);
      return xaXaoArwList(crem, rmap, nlex, cons([7n, done, rest, pat, isrecv, rmap, lex], kstk));
    }
  }
}

/** CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies. */
export function xaXaoArwEv(expr: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if (symbolp(expr)) {
    const sn = stringDowncase(al_str(expr));
    if ((xaAvlGet(sn, lex) === null)) {
      const hit = xaAvlGet(sn, rmap);
      return xaXaoArwCo(((hit === null) ? expr : tail(hit)), kstk);
    } else {
      return xaXaoArwCo(expr, kstk);
    }
  } else if ((pairp(expr) === null)) {
    return xaXaoArwCo(expr, kstk);
  } else if ((symbolp(head(expr)) === null)) {
    return xaXaoArwList(expr, rmap, lex, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const hn = stringDowncase(al_str(head(expr)));
    if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
      return xaXaoArwCo(expr, kstk);
    } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
      return xaXaoArwQq(head(args), 0n, rmap, lex, cons([5n, hd], kstk));
    } else if (((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*")) && pairp(args))) {
      if (pairp(head(args))) {
        return xaXaoArwLetStep(hd, null, head(args), tail(args), lex, al_equal(hn, "let*"), lex, rmap, kstk);
      } else {
        return xaXaoArwList(tail(args), rmap, lex, cons([1n, [hd, head(args)]], kstk));
      }
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(args) && pairp(tail(args)))) {
      const nlex = xaUmacBindPsAvl(head(args), lex);
      return xaXaoArwEv(nth(1n, args), rmap, lex, cons([10n, hd, head(args), tail(tail(args)), rmap, nlex], kstk));
    } else if ((al_equal(hn, "lambda") && pairp(args))) {
      const nlex = xaUmacBindPsAvl(head(args), lex);
      return xaXaoArwList(tail(args), rmap, nlex, cons([1n, [hd, head(args)]], kstk));
    } else if ((al_equal(hn, "case") && pairp(args))) {
      return xaXaoArwEv(head(args), rmap, lex, cons([11n, hd, tail(args), rmap, lex], kstk));
    } else if ((al_equal(hn, "match") && pairp(args))) {
      return xaXaoArwEv(head(args), rmap, lex, cons([12n, hd, tail(args), rmap, lex], kstk));
    } else if (al_equal(hn, "recv-match")) {
      if (pairp(args)) {
        return xaXaoArwMatchCl(head(args), null, tail(args), true, rmap, lex, cons([1n, [hd]], kstk));
      } else {
        return xaXaoArwCo(expr, kstk);
      }
    } else {
      const hit = ((xaAvlGet(hn, lex) === null) ? xaAvlGet(hn, rmap) : null);
      const nhd = ((hit === null) ? hd : tail(hit));
      return xaXaoArwList(args, rmap, lex, cons([1n, [nhd]], kstk));
    }
  }
}

/** Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer. */
export function xaXaoArwCo(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if (al_equal(k, 0n)) {
      const nd = cons(val, nth(1n, fr));
      const td = nth(2n, fr);
      if ((td === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else if (pairp(td)) {
        return xaXaoArwEv(head(td), nth(3n, fr), nth(4n, fr), cons([0n, nd, tail(td), nth(3n, fr), nth(4n, fr)], rem));
      } else {
        return xaXaoArwEv(td, nth(3n, fr), nth(4n, fr), cons([13n, reverse(nd)], rem));
      }
    } else if (al_equal(k, 1n)) {
      return xaXaoArwCo(xaAppendFast(nth(1n, fr), val), rem);
    } else if (al_equal(k, 2n)) {
      return xaXaoArwLetStep(nth(1n, fr), cons([nth(5n, fr), val], nth(2n, fr)), nth(3n, fr), nth(4n, fr), nth(6n, fr), nth(7n, fr), nth(8n, fr), nth(9n, fr), rem);
    } else if (al_equal(k, 3n)) {
      return xaXaoArwQq(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([4n, val], rem));
    } else if (al_equal(k, 4n)) {
      return xaXaoArwCo(cons(nth(1n, fr), val), rem);
    } else if (al_equal(k, 5n)) {
      return xaXaoArwCo([nth(1n, fr), val], rem);
    } else if (al_equal(k, 6n)) {
      const nd = cons(cons(nth(3n, fr), val), nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        const cl = head(td);
        if (pairp(cl)) {
          return xaXaoArwList(tail(cl), nth(4n, fr), nth(5n, fr), cons([6n, nd, tail(td), head(cl), nth(4n, fr), nth(5n, fr)], rem));
        } else {
          return xaXaoArwCo(xaAppendFast(reverse(nd), td), rem);
        }
      }
    } else if (al_equal(k, 7n)) {
      const nd = cons(cons(nth(3n, fr), val), nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        return xaXaoArwMatchCl(head(td), nd, tail(td), nth(4n, fr), nth(5n, fr), nth(6n, fr), rem);
      }
    } else if (al_equal(k, 8n)) {
      const nd = cons(val, nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        return xaXaoArwMatchCl(head(td), nd, tail(td), nth(3n, fr), nth(4n, fr), nth(5n, fr), rem);
      }
    } else if (al_equal(k, 9n)) {
      return xaXaoArwList(nth(4n, fr), nth(6n, fr), nth(7n, fr), cons([7n, nth(1n, fr), nth(2n, fr), [nth(3n, fr), val], nth(5n, fr), nth(6n, fr), nth(7n, fr)], rem));
    } else if (al_equal(k, 10n)) {
      return xaXaoArwList(nth(3n, fr), nth(4n, fr), nth(5n, fr), cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem));
    } else if (al_equal(k, 11n)) {
      return xaXaoArwCase(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), val]], rem));
    } else if (al_equal(k, 12n)) {
      const cls = nth(2n, fr);
      if (pairp(cls)) {
        return xaXaoArwMatchCl(head(cls), null, tail(cls), null, nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), val]], rem));
      } else {
        return xaXaoArwCo([nth(1n, fr), val], rem);
      }
    } else if (al_equal(k, 14n)) {
      return xaXaoArwQqVec(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([4n, val], rem));
    } else {
      return xaXaoArwCo(xaXaoAppendDotted(nth(1n, fr), val), rem);
    }
  }
}

/** Prepend a proper list prefix onto an arbitrary (possibly dotted) tail. */
export function xaXaoAppendDotted(xs: unknown, tl: unknown): unknown {
  return xaXaoRevDotted(reverse(xs), tl);
}

/** Tail-recursive helper reversing a prefix onto a possibly improper tail. */
export function xaXaoRevDotted(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaXaoRevDotted(tail(rxs), cons(head(rxs), acc));
  }
}

/** Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope. */
export function xaXaoArwExprs(exprs: unknown, rmap: unknown, lex: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return reverse(acc);
  } else {
    return xaXaoArwExprs(tail(exprs), rmap, lex, cons(xaXaoArwEv(head(exprs), rmap, lex, null), acc));
  }
}

/** Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails. */
export function xaXaoArwParamsLoop(ps: unknown, rmap: unknown, lex: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    if ((ps === null)) {
      return reverse(acc);
    } else {
      return xaXaoAppendDotted(reverse(acc), ps);
    }
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      const np = [head(p), nth(1n, p), xaXaoArwEv(nth(2n, p), rmap, lex, null)];
      return xaXaoArwParamsLoop(tail(ps), rmap, lex, cons(np, acc));
    } else {
      return xaXaoArwParamsLoop(tail(ps), rmap, lex, cons(p, acc));
    }
  }
}

/** Alpha-rename a return-type refinement predicate (with `result` shadowed). */
export function xaXaoArwRet(rt: unknown, rmap: unknown, lex: unknown): unknown {
  if (al_truthy(xaUmacRetRefP(rt))) {
    return [head(rt), xaXaoArwEv(nth(1n, rt), rmap, xaAvlPut("result", true, lex), null)];
  } else {
    return rt;
  }
}

/** Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body. */
export function xaXaoArwDefForm(f: unknown, rmap: unknown): unknown {
  if ((rmap === null)) {
    return f;
  } else {
    const hdr = nth(1n, f);
    const fn = xaDefHdrName(hdr);
    const nm = stringDowncase(al_str(fn));
    const hit = xaAvlGet(nm, rmap);
    const outHd = ((hit === null) ? head(f) : sym("def"));
    const outHdr = ((hit === null) ? hdr : (pairp(hdr) ? cons(tail(hit), tail(hdr)) : tail(hit)));
    const ps = nth(2n, f);
    const lex = xaUmacBindPsAvl(ps, null);
    const nps = xaXaoArwParamsLoop(ps, rmap, lex, null);
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const nret = (al_truthy(head(sig)) ? xaXaoArwRet(nth(1n, sig), rmap, lex) : null);
    const nbody = xaXaoArwExprs(nth(4n, sig), rmap, lex, null);
    const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), nbody) : nbody);
    const nrest = (al_truthy(head(sig)) ? cons(sym("->"), cons(nret, withcap)) : withcap);
    return cons(outHd, cons(outHdr, cons(nps, nrest)));
  }
}

/** Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies. */
export function xaXaoArwMacForm(mf: unknown, rmap: unknown): unknown {
  if ((rmap === null)) {
    return mf;
  } else {
    const ps = nth(2n, mf);
    const lex = xaUmacBindPsAvl(ps, null);
    const nbody = xaXaoArwExprs(tail(tail(tail(mf))), rmap, lex, null);
    return cons(sym("defmacro"), cons(nth(1n, mf), cons(ps, nbody)));
  }
}

/** Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`). */
export function xaXaoMacExportedP(mf: unknown, modExps: unknown): unknown {
  const mnm = stringDowncase(al_str(nth(1n, mf)));
  const sl = stringFind(mnm, "/", 0n);
  if ((sl < 0n)) {
    return true;
  } else {
    return al_bool((!(xaAvlGet(mnm, modExps) === null)));
  }
}

/** Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units. */
export function xaXaoCollectPubRmap(forms: unknown, uid: unknown, rmap: unknown): unknown {
  if ((pairp(forms) === null)) {
    return rmap;
  } else {
    const f = head(forms);
    const fn = (
      (pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && (xaListLen(f) >= 4n))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    if ((!(fn === null))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "def") || al_equal(hn, "defun"))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(al_str(fn));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoCollectPubRmap(tail(forms), uid, rmap);
        } else {
          const mangled = stringToSymbol(("__xam_p" + (al_str(uid) + ("_" + nm))));
          return xaXaoCollectPubRmap(tail(forms), uid, xaAvlPut(nm, mangled, rmap));
        }
      } else {
        return xaXaoCollectPubRmap(tail(forms), uid, rmap);
      }
    } else {
      return xaXaoCollectPubRmap(tail(forms), uid, rmap);
    }
  }
}

/** Copy entries for `ks` from one AVL map into another. */
export function xaXaoMergeAvlKeys(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    const k = head(ks);
    const hit = xaAvlGet(k, src);
    return xaXaoMergeAvlKeys(tail(ks), src, ((hit === null) ? dst : xaAvlPut(k, tail(hit), dst)));
  }
}

/** Overlay a unit's private mangling map on top of the shared public mangling map. */
export function xaXaoMergeAvl(over: unknown, base: unknown): unknown {
  if ((over === null)) {
    return base;
  } else {
    return xaXaoMergeAvlKeys(xaAvlKeysStk([over], null), over, base);
  }
}

/** Partition a unit's forms into module-private macros, exported macros, and non-macro forms. */
export function xaXaoSplitUnitMacs(forms: unknown, modExps: unknown, privMacs: unknown, expMacs: unknown, otherForms: unknown): unknown {
  if ((forms === null)) {
    return [reverse(privMacs), reverse(expMacs), reverse(otherForms)];
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) &&
      al_truthy(xaProperListP(f)) &&
      (xaListLen(f) >= 4n) &&
      symbolp(nth(1n, f)))) {
      if (al_truthy(xaXaoMacExportedP(f, modExps))) {
        return xaXaoSplitUnitMacs(tail(forms), modExps, privMacs, cons(f, expMacs), otherForms);
      } else {
        return xaXaoSplitUnitMacs(tail(forms), modExps, cons(f, privMacs), expMacs, otherForms);
      }
    } else {
      return xaXaoSplitUnitMacs(tail(forms), modExps, privMacs, expMacs, cons(f, otherForms));
    }
  }
}

/** Filter a form list down to `defmacro` forms whose names appear in `mset`. */
export function xaXaoPickMsetMacs(forms: unknown, mset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(xaAvlGet(stringDowncase(al_str(nth(1n, f))), mset) === null)))) {
      return xaXaoPickMsetMacs(tail(forms), mset, cons(f, acc));
    } else {
      return xaXaoPickMsetMacs(tail(forms), mset, acc);
    }
  }
}

/** Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active. */
/** @caps !jit */
export function xaXaoRunBaseWaves(forms: unknown, baseMset: unknown, startId: unknown, passNum: unknown, allowPre: unknown, left: unknown): unknown {
  const actMacs = xaXaoPickMsetMacs(forms, baseMset, null);
  if ((actMacs === null)) {
    return cons(true, forms);
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const col = xaUmacCollectMacros(actMacs, null, null);
    const allMset = head(col);
    const macs = tail(col);
    const hm = xaUmacIndexHelpersIn(forms, null, null, allowPre);
    const sp = xaUmacSplitReady(macs, allMset, head(hm), tail(hm), null, null, cons(null, null), null);
    const ready = nth(0n, sp);
    const helpers = nth(2n, sp);
    if ((ready === null)) {
      return cons(
        null,
        "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
      );
    } else {
      const _xchk1 = xaUmacChkNoXamIn(ready, allowPre);
      const _xchk2 = xaUmacChkNoXamIn(helpers, allowPre);
      const pmInfo = xaModFindPrivmeta(forms, null, null, null, null);
      const privmap = nth(1n, pmInfo);
      const hasauth = nth(2n, pmInfo);
      const authcounts = (al_truthy(hasauth) ? nth(3n, pmInfo) : null);
      const preMset = (al_truthy(allowPre) ? xaXaoBeforeSepMacs(forms, null) : null);
      const crMacs = xaUmacCompileReady(ready, 0n, null, null, null, null, privmap, hasauth, authcounts, preMset, null);
      const macFns = head(crMacs);
      const forms2 = (al_truthy(hasauth) ? xaModUpdatePrivmeta(forms, tail(crMacs), null) : forms);
      const walker = xaStdParseLisp(xaUmacWalkerSrc());
      const bundle = xaAppendFast(helpers, xaAppendFast(macFns, walker));
      const rset = xaUmacReadySet(ready, null);
      const part = xaUmacPartition(forms2, rset, 0n, null, null);
      const smgs = xaUmacMgUniqLoop([forms], null, null);
      const bres = xaUmacExecBatches(bundle, tail(part), startId, 0n, null, true, 512n, left, rset, smgs);
      if ((head(bres) === null)) {
        return bres;
      } else {
        const bo = tail(bres);
        const nforms = xaUmacSpliceSkel(head(part), nth(0n, bo), null);
        const nid = nth(1n, bo);
        return xaXaoRunBaseWaves(nforms, baseMset, nid, (passNum + 1n), allowPre, nth(3n, bo));
      }
    }
  }
}

/** Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units. */
/** @caps !jit */
export function xaXaoExpandPrivModMacs(um: unknown, modExps: unknown): unknown {
  const sp = xaXaoSplitUnitMacs(um, modExps, null, null, null);
  const pmacs = nth(0n, sp);
  const emacs = nth(1n, sp);
  const others = nth(2n, sp);
  if ((pmacs === null)) {
    return um;
  } else {
    const pmset = head(xaUmacCollectMacros(pmacs, null, null));
    if ((al_or(xaUmacMentionsAny(emacs, pmset), () => xaUmacMentionsAny(others, pmset)) === null)) {
      return um;
    } else {
      const startId = (xaUmacMaxMgLoop([um], 0n) + 1n);
      const comb = xaAppendFast(pmacs, cons([sym("__xa_xao_unit_sep__")], xaAppendFast(others, emacs)));
      const res = xaXaoRunBaseWaves(comb, pmset, startId, 0n, null, xaUmacTotalFuel());
      if ((head(res) === null)) {
        throw new Error(("Macro expansion error: " + tail(res)));
      } else {
        const newAfter = xaXaoAfterSep(tail(res));
        return xaAppendFast(pmacs, newAfter);
      }
    }
  }
}

/** Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction. */
export function xaXaoIndexUnitHelpers(forms: unknown, uid: unknown, rmap: unknown, hmap: unknown, tmap: unknown, privRaw: unknown, pubRaw: unknown): unknown {
  if ((forms === null)) {
    return [hmap, tmap, cons(privRaw, pubRaw)];
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (xaListLen(f) >= 4n) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
        } else {
          const origNm = stringDowncase(al_str(xaDefHdrName(nth(1n, f))));
          const isPub = (al_equal(hn, "def") || al_equal(hn, "defun"));
          const isModPriv = (al_bool((isPub === null)) && al_bool((stringFind(origNm, "/", 0n) >= 0n)));
          const nf = xaXaoArwDefForm(f, rmap);
          const nfn = xaDefHdrName(nth(1n, nf));
          const nm = stringDowncase(al_str(nfn));
          const entry = [uid, origNm, nth(2n, f), nfn];
          const pr1 = (
            (al_truthy(isPub) || al_truthy(isModPriv))
              ? privRaw
              : xaAvlPut((al_str(uid) + (":" + origNm)), entry, privRaw)
          );
          const pu1 = (al_truthy(isPub) ? xaAvlPut(origNm, entry, pubRaw) : pubRaw);
          return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, xaAvlPut(nm, cons(uid, nf), hmap), tmap, pr1, pu1);
        }
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const fields = xaMacStructFieldsInWith(f, null, tpset);
        const tagf = cons(uid, f);
        const h1 = xaAvlPut(("make-" + sn), tagf, xaAvlPut((sn + "-p"), tagf, hmap));
        const h2 = xaUmacAddStructOps(sn, fields, tagf, h1);
        const t1 = xaAvlPut(sn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, h2, t1, privRaw, pubRaw);
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        const tagf = cons(uid, f);
        const h1 = xaAvlPut((tn + "-p"), tagf, hmap);
        const h2 = xaUmacAddDataOps(tail(tail(f)), tagf, h1);
        const t1 = xaAvlPut(tn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, h2, t1, privRaw, pubRaw);
      } else if ((al_equal(hn, "type") &&
        al_equal(xaListLen(f), 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tn = nth(0n, hinfo);
        const tagf = cons(uid, f);
        const t1 = xaAvlPut(tn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, t1, privRaw, pubRaw);
      } else {
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
      }
    } else {
      return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
    }
  }
}

/** Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed. */
export function xaXaoCollectUnitMacs(forms: unknown, uid: unknown, modExps: unknown, rmap: unknown, mset: unknown, macsAcc: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, macsAcc);
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(al_str(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          if (al_truthy(xaXaoMacExportedP(f, modExps))) {
            const nf = xaXaoArwMacForm(f, rmap);
            return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, xaAvlPut(mnm, true, mset), cons(cons(uid, nf), macsAcc));
          } else {
            return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, mset, macsAcc);
          }
        }
      }
    } else {
      return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, mset, macsAcc);
    }
  }
}

/** Collect global type headers before the macro pass flattens any unit's modules. */
export function xaXaoPrescanTypes(units: unknown, acc: unknown): unknown {
  if ((units === null)) {
    return acc;
  } else {
    return xaXaoPrescanTypes(tail(units), xaModPrescanTypes(head(units), acc));
  }
}

/** Convert a list of `(__xa_mod_meta mname exps typs nullaries macs)` records into prelude-safe tuples without internal symbols. */
export function xaXaoModMetasToEntries(ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const m = head(ms);
    return xaXaoModMetasToEntries(tail(ms), cons(tail(m), acc));
  }
}

/** Merge one unit's extracted module interfaces into the manifest-wide `seed-mods` AVL map, rejecting duplicate module names. */
export function xaXaoMergeUnitMods(ms: unknown, seen: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return cons(seen, acc);
  } else {
    const m = head(ms);
    const mnm = stringDowncase(nth(1n, m));
    if ((!(xaSbHasP(mnm, seen) === null))) {
      throw new Error(("Module error: duplicate module " + mnm));
    } else {
      return xaXaoMergeUnitMods(tail(ms), xaAvlPut(mnm, true, seen), cons(m, acc));
    }
  }
}

/** Prescan every unit in a macro-prelude manifest to collect all `(module ...)` interfaces for cross-unit `(import ...)`. */
export function xaXaoPrescanMods(units: unknown, seen: unknown, acc: unknown): unknown {
  if ((units === null)) {
    return reverse(acc);
  } else {
    const u = head(units);
    if (al_truthy(xaModHasFormsP(u))) {
      const uif = xaModUnitIface(u, null);
      const mr = xaXaoMergeUnitMods(head(uif), seen, acc);
      return xaXaoPrescanMods(tail(units), head(mr), tail(mr));
    } else {
      return xaXaoPrescanMods(tail(units), seen, acc);
    }
  }
}

/** Build a `seed-mods` AVL map containing every sibling module interface except those defined locally in `forms`. */
export function xaXaoOtherModsForUnit(forms: unknown, allMods: unknown, acc: unknown): unknown {
  if ((allMods === null)) {
    return xaModIfmMods(reverse(acc), null);
  } else {
    const m = head(allMods);
    const mnm = stringDowncase(nth(1n, m));
    if (al_truthy(xaXaoUnitDefinesModP(forms, mnm))) {
      return xaXaoOtherModsForUnit(forms, tail(allMods), acc);
    } else {
      return xaXaoOtherModsForUnit(forms, tail(allMods), cons(m, acc));
    }
  }
}

/** Check whether `forms` directly declares a top-level `(module <mnm> ...)`. */
export function xaXaoUnitDefinesModP(forms: unknown, mnm: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      al_equal(stringDowncase(al_str(nth(1n, f))), mnm))) {
      return true;
    } else {
      return xaXaoUnitDefinesModP(tail(forms), mnm);
    }
  }
}

/** Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps. */
/** @caps !jit */
export function xaXaoPass1Units(units: unknown, uid: unknown, pubRmap: unknown, uinfoAcc: unknown, outerTypes: unknown, outerMods: unknown): unknown {
  if ((units === null)) {
    return cons(pubRmap, reverse(uinfoAcc));
  } else {
    const u0 = xaNormVecLits(head(units));
    const _chk1 = xaCheckNoInternalSymsOnly(u0);
    const _chk2 = xaModChkNestedModimp(u0);
    const _chk3 = xaUmacChkNoXamPreOnly(u0);
    const hasm = xaModHasFormsP(u0);
    const modExps = (al_truthy(hasm) ? xaXaoUnitModExports(u0, null) : null);
    const seedMods = (
      (al_truthy(hasm) && (!(outerMods === null)))
        ? xaXaoOtherModsForUnit(u0, outerMods, null)
        : null
    );
    const um0 = (
      al_truthy(hasm)
        ? xaModEnforcePrivs(xaExpandModulesWithModsOpt(u0, outerTypes, seedMods, null))
        : u0
    );
    const um = (al_truthy(hasm) ? xaXaoExpandPrivModMacs(um0, modExps) : um0);
    const privRmap = xaXaoCollectPrivRmap(um, uid, null);
    const pubRmap1 = xaXaoCollectPubRmap(um, uid, pubRmap);
    return xaXaoPass1Units(tail(units), (uid + 1n), pubRmap1, cons([uid, modExps, um, privRmap], uinfoAcc), outerTypes, outerMods);
  }
}

/** Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros. */
export function xaXaoPass2Units(uinfos: unknown, pubRmap: unknown, mset: unknown, macsAcc: unknown, hmap: unknown, tmap: unknown, rawPair: unknown, rmapsAcc: unknown): unknown {
  if ((uinfos === null)) {
    return [reverse(macsAcc), hmap, tmap, rawPair, rmapsAcc];
  } else {
    const ui = head(uinfos);
    const uid = nth(0n, ui);
    const modExps = nth(1n, ui);
    const um = nth(2n, ui);
    const privRmap = nth(3n, ui);
    const rmap = xaXaoMergeAvl(privRmap, pubRmap);
    const hr = xaXaoIndexUnitHelpers(um, uid, rmap, hmap, tmap, head(rawPair), tail(rawPair));
    const mr = xaXaoCollectUnitMacs(um, uid, modExps, rmap, mset, macsAcc);
    return xaXaoPass2Units(tail(uinfos), pubRmap, head(mr), tail(mr), nth(0n, hr), nth(1n, hr), nth(2n, hr), xaAvlPut(al_str(uid), rmap, rmapsAcc));
  }
}

/** Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map. */
export function xaXaoIndexMacMap(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const mnm = stringDowncase(al_str(nth(1n, mf)));
    return xaXaoIndexMacMap(tail(tmacs), xaAvlPut(mnm, mf, acc));
  }
}

/** Linear membership test checking whether `target` occurs in a list of lowercase symbol strings. */
export function xaXaoSymInListP(target: string, xs: XaCompStrList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xaXaoSymInListP(target, tail(xs));
  }
}

/** Filter symbols down to ADT constructors registered in the unit-tagged helper map. */
export function xaXaoFilterTaggedDataSyms(syms: unknown, hmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    const hit = xaAvlGet(nm, hmap);
    if (((!(hit === null)) &&
      pairp(tail(hit)) &&
      pairp(tail(tail(hit))) &&
      symbolp(head(tail(tail(hit)))) &&
      al_equal(stringDowncase(al_str(head(tail(tail(hit))))), "data"))) {
      return xaXaoFilterTaggedDataSyms(tail(syms), hmap, cons(cons(null, nm), acc));
    } else {
      return xaXaoFilterTaggedDataSyms(tail(syms), hmap, acc);
    }
  }
}

/** Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`). */
export function xaXaoSeedMacSyms(tmacs: unknown, hmap: unknown, tmap: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const body = tail(tail(tail(mf)));
    const mlex = xaUmacBindPsAvl(nth(2n, mf), null);
    const bsyms = xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, null), null);
    const allS = xaUmacAllSymsLoop([body], null);
    const acc0 = xaUmacTagValSyms(bsyms, acc);
    const acc1 = xaXaoFilterTaggedDataSyms(allS, hmap, acc0);
    const acc1b = xaUmacFilterTypeSyms(allS, tmap, acc1);
    const acc2 = (al_truthy(xaXaoSymInListP("defmacro", allS)) ? xaUmacTagValSyms(allS, acc1b) : acc1b);
    return xaXaoSeedMacSyms(tail(tmacs), hmap, tmap, acc2);
  }
}

/** Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form. */
export function xaXaoTaggedExtraSyms(hf: unknown, hmap: unknown): unknown {
  const hhd = stringDowncase(al_str(head(hf)));
  if ((al_equal(hhd, "struct") || al_equal(hhd, "defstruct"))) {
    return xaUmacStructFieldTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "data")) {
    return xaUmacDataVarTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "type")) {
    return xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(2n, hf)], null), null);
  } else if ((al_equal(hhd, "def") ||
    al_equal(hhd, "defun") ||
    al_equal(hhd, "def-") ||
    al_equal(hhd, "defun-local"))) {
    const sig = xaSplitDefunSig(tail(tail(tail(hf))));
    const hlex = xaUmacBindPsAvl(nth(2n, hf), null);
    const ts1 = xaUmacParamTypeSyms(nth(2n, hf), null);
    const ts2 = (al_truthy(head(sig)) ? xaUmacRetTypeSyms(nth(1n, sig), ts1) : ts1);
    const rstk0 = xaUmacParamRefEvals(nth(2n, hf), hlex, null);
    const rstk = (al_truthy(head(sig)) ? xaUmacRetRefEvals(nth(1n, sig), hlex, rstk0) : rstk0);
    const rsyms = xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, null), ts2);
    const hbody = nth(4n, sig);
    return xaXaoFilterTaggedDataSyms(xaUmacAllSymsLoop([hbody], null), hmap, rsyms);
  } else {
    return null;
  }
}

/** Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros. */
export function xaXaoReachAll(todo: unknown, hmap: unknown, tmap: unknown, mmap: unknown, vseen: unknown, tseen: unknown, mseen: unknown, facc: unknown): unknown {
  if ((todo === null)) {
    return reverse(facc);
  } else {
    const it = head(todo);
    const isTreq = head(it);
    const nm = tail(it);
    const rem = tail(todo);
    if (al_truthy(isTreq)) {
      const tvis = head(tseen);
      const temit = tail(tseen);
      if ((!(xaAvlGet(nm, tvis) === null))) {
        return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc);
      } else {
        const hit = xaAvlGet(nm, tmap);
        if ((hit === null)) {
          return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, cons(xaAvlPut(nm, true, tvis), temit), mseen, facc);
        } else {
          const tagf = tail(hit);
          const uid = head(tagf);
          const hf = tail(tagf);
          const hnm0 = stringDowncase(al_str((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
          const tkey = (al_str(uid) + (":" + hnm0));
          const already = al_bool((!(xaAvlGet(tkey, temit) === null)));
          const tseen1 = cons(xaAvlPut(nm, true, tvis), xaAvlPut(tkey, true, temit));
          const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
          const hsyms = (al_truthy(already) ? null : xaXaoTaggedExtraSyms(hf, hmap));
          return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1);
        }
      }
    } else {
      const vvis = head(vseen);
      const vemit = tail(vseen);
      if ((!(xaAvlGet(nm, vvis) === null))) {
        return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc);
      } else {
        const mhit = xaAvlGet(nm, mmap);
        if (((!(mhit === null)) && (xaAvlGet(nm, mseen) === null))) {
          const mf = tail(mhit);
          const msyms = xaUmacTagValSyms(xaUmacAllSymsLoop([tail(tail(tail(mf)))], null), null);
          return xaXaoReachAll(xaRevPrepend(msyms, rem), hmap, tmap, mmap, cons(xaAvlPut(nm, true, vvis), vemit), tseen, xaAvlPut(nm, true, mseen), facc);
        } else {
          const hit = xaAvlGet(nm, hmap);
          if ((hit === null)) {
            return xaXaoReachAll(rem, hmap, tmap, mmap, cons(xaAvlPut(nm, true, vvis), vemit), tseen, mseen, facc);
          } else {
            const tagf = tail(hit);
            const uid = head(tagf);
            const hf = tail(tagf);
            const hhd = stringDowncase(al_str(head(hf)));
            const isType = (
              al_equal(hhd, "struct") ||
              (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
            );
            const hnm0 = stringDowncase(al_str((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
            const fkey = (al_str(uid) + (":" + hnm0));
            if (al_truthy(isType)) {
              const tvis = head(tseen);
              const temit = tail(tseen);
              const already = al_bool((!(xaAvlGet(fkey, temit) === null)));
              const vseen1 = cons(xaAvlPut(nm, true, vvis), vemit);
              const tseen1 = cons(tvis, xaAvlPut(fkey, true, temit));
              const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
              const hsyms = (al_truthy(already) ? null : xaXaoTaggedExtraSyms(hf, hmap));
              return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1);
            } else {
              const already = al_bool((!(xaAvlGet(fkey, vemit) === null)));
              const vseen1 = cons(xaAvlPut(nm, true, vvis), xaAvlPut(fkey, true, vemit));
              const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
              const isDef = (
                al_equal(hhd, "def") ||
                (al_equal(hhd, "defun") || (al_equal(hhd, "def-") || al_equal(hhd, "defun-local")))
              );
              const hbody = (
                (al_truthy(isDef) && (already === null))
                  ? nth(4n, xaSplitDefunSig(tail(tail(tail(hf)))))
                  : null
              );
              const hlex = ((al_truthy(isDef) && (already === null)) ? xaUmacBindPsAvl(nth(2n, hf), null) : null);
              const hsyms0 = (
                al_truthy(already)
                  ? null
                  : xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, null), null), null)
              );
              const hsyms = (al_truthy(already) ? null : xaRevPrepend(xaXaoTaggedExtraSyms(hf, hmap), hsyms0));
              return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1);
            }
          }
        }
      }
    }
  }
}

/** Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units. */
export function xaXaoMacgenSet(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const mnm = stringDowncase(al_str(nth(1n, mf)));
    const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
    if (al_truthy(xaXaoSymInListP("defmacro", allS))) {
      return xaXaoMacgenSet(tail(tmacs), xaAvlPut(mnm, true, acc));
    } else {
      return xaXaoMacgenSet(tail(tmacs), acc);
    }
  }
}

/** Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested. */
export function xaXaoPickTopCalls(forms: unknown, mgset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(xaAvlGet(stringDowncase(al_str(head(f))), mgset) === null)))) {
      return xaXaoPickTopCalls(tail(forms), mgset, cons(f, acc));
    } else {
      return xaXaoPickTopCalls(tail(forms), mgset, acc);
    }
  }
}

/** Strip leading unit-id tags from `(uid . form)` pairs. */
export function xaXaoStripTags(tforms: unknown, acc: unknown): unknown {
  if ((tforms === null)) {
    return reverse(acc);
  } else {
    return xaXaoStripTags(tail(tforms), cons(tail(head(tforms)), acc));
  }
}

/** Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit. */
export function xaXaoPickGenMacs(forms: unknown, uid: unknown, modExps: unknown, rmap: unknown, mset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, acc);
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(al_str(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          if (al_truthy(xaXaoMacExportedP(f, modExps))) {
            const nf = xaXaoArwMacForm(f, rmap);
            return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, xaAvlPut(mnm, true, mset), cons(cons(uid, nf), acc));
          } else {
            return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, mset, acc);
          }
        }
      }
    } else {
      return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, mset, acc);
    }
  }
}

/** Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s. */
/** @caps !jit */
export function xaXaoHarvestMacgenUnits(uinfos: unknown, mgset: unknown, baseForms: unknown, baseMset: unknown, rmaps: unknown, mset: unknown, acc: unknown): unknown {
  if ((uinfos === null)) {
    return acc;
  } else {
    const ui = head(uinfos);
    const uid = nth(0n, ui);
    const modExps = nth(1n, ui);
    const uforms = nth(2n, ui);
    const calls = xaXaoPickTopCalls(uforms, mgset, null);
    if ((calls === null)) {
      return xaXaoHarvestMacgenUnits(tail(uinfos), mgset, baseForms, baseMset, rmaps, mset, acc);
    } else {
      const startId = (xaUmacMaxMgLoop([baseForms, calls], 0n) + 1n);
      const combined = xaAppendFast(baseForms, cons([sym("__xa_xao_unit_sep__")], calls));
      const res = xaXaoRunBaseWaves(combined, baseMset, startId, 0n, true, xaUmacTotalFuel());
      if ((head(res) === null)) {
        throw new Error(("Macro expansion error: " + tail(res)));
      } else {
        const out = xaXaoAfterSep(tail(res));
        const rhit = xaAvlGet(al_str(uid), rmaps);
        const urmap = ((rhit === null) ? null : tail(rhit));
        const pk = xaXaoPickGenMacs(out, uid, modExps, urmap, mset, acc);
        return xaXaoHarvestMacgenUnits(tail(uinfos), mgset, baseForms, baseMset, rmaps, head(pk), tail(pk));
      }
    }
  }
}

/** Strip type/refinement wrappers from a parameter list to build forwarding alias definitions. */
export function xaXaoParamNamesOnly(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaXaoParamNamesOnly(tail(ps), cons((pairp(p) ? head(p) : p), acc));
  }
}

/**
 * Argument list a forwarding alias passes on: the bound parameter names only. The `&rest` marker names no
 * value, so it is dropped here while the alias keeps it in its own parameter list, and the rest parameter
 * (`&rest (xs (list T))` -> `xs`) forwards as the one positional slot that holds its list.
 */
export function xaXaoParamArgsOnly(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else if (al_truthy(xaXifRestMarkerP(head(ps)))) {
    return xaXaoParamArgsOnly(tail(ps), acc);
  } else {
    const p = head(ps);
    return xaXaoParamArgsOnly(tail(ps), cons((pairp(p) ? head(p) : p), acc));
  }
}

/**
 * Body a forwarding alias calls its target with. A variadic alias forwards through `apply` so the rest
 * list it received is spread back into the target's rest slot; a plain call would hand that list on as
 * one more extra argument and the variadic lowering would pack it a second time.
 */
export function xaXaoAliasCall(msym: unknown, ps: unknown, pargs: unknown): unknown {
  if ((xaRestMarkerIdx(ps, 0n) < 0n)) {
    return cons(msym, pargs);
  } else {
    return cons(sym("apply"), cons(msym, pargs));
  }
}

/** Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros. */
export function xaXaoCollectMgPubSyms(syms: unknown, pubRaw: unknown, seen: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((syms === null)) {
    return [seen, extraTodo, aliases];
  } else {
    const nm = head(syms);
    if ((!(xaAvlGet(nm, seen) === null))) {
      return xaXaoCollectMgPubSyms(tail(syms), pubRaw, seen, extraTodo, aliases);
    } else {
      const hit = xaAvlGet(nm, pubRaw);
      if ((hit === null)) {
        return xaXaoCollectMgPubSyms(tail(syms), pubRaw, seen, extraTodo, aliases);
      } else {
        const info = tail(hit);
        const huid = nth(0n, info);
        const onm = nth(1n, info);
        const ps = xaXaoParamNamesOnly(nth(2n, info), null);
        const pargs = xaXaoParamArgsOnly(nth(2n, info), null);
        const msym = nth(3n, info);
        const fdef = [sym("def"), stringToSymbol(onm), ps, xaXaoAliasCall(msym, ps, pargs)];
        const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
        return xaXaoCollectMgPubSyms(tail(syms), pubRaw, xaAvlPut(nm, true, seen), cons(cons(null, stringDowncase(al_str(msym))), extraTodo), cons(aitem, aliases));
      }
    }
  }
}

/** Collect public helper forwarding aliases across all macro-generating macros. */
export function xaXaoCollectMgPub(tmacs: unknown, mgset: unknown, pubRaw: unknown, seen: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((tmacs === null)) {
    return [seen, extraTodo, aliases];
  } else {
    const tm = head(tmacs);
    const mf = tail(tm);
    const mnm = stringDowncase(al_str(nth(1n, mf)));
    if ((xaAvlGet(mnm, mgset) === null)) {
      return xaXaoCollectMgPub(tail(tmacs), mgset, pubRaw, seen, extraTodo, aliases);
    } else {
      const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
      const r = xaXaoCollectMgPubSyms(allS, pubRaw, seen, extraTodo, aliases);
      return xaXaoCollectMgPub(tail(tmacs), mgset, pubRaw, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/** Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros. */
export function xaXaoCollectMgPrivSyms(syms: unknown, muid: unknown, privRaw: unknown, pubRaw: unknown, seen: unknown, privOwners: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((syms === null)) {
    return [seen, privOwners, extraTodo, aliases];
  } else {
    const nm = head(syms);
    const phit = xaAvlGet((al_str(muid) + (":" + nm)), privRaw);
    if (((phit === null) || (!(xaAvlGet(nm, pubRaw) === null)))) {
      return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
    } else {
      const info = tail(phit);
      const huid = nth(0n, info);
      const ohit = xaAvlGet(nm, privOwners);
      if (((!(ohit === null)) && (!(al_equal(tail(ohit), huid))))) {
        throw new Error(("Ambiguous cross-unit private macro-generator helper: " + nm));
      } else if ((!(xaAvlGet(nm, seen) === null))) {
        return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
      } else {
        const onm = nth(1n, info);
        const ps = xaXaoParamNamesOnly(nth(2n, info), null);
        const pargs = xaXaoParamArgsOnly(nth(2n, info), null);
        const msym = nth(3n, info);
        const fdef = [sym("def"), stringToSymbol(onm), ps, xaXaoAliasCall(msym, ps, pargs)];
        const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
        return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, xaAvlPut(nm, true, seen), xaAvlPut(nm, huid, privOwners), cons(cons(null, stringDowncase(al_str(msym))), extraTodo), cons(aitem, aliases));
      }
    }
  }
}

/** Collect private helper forwarding aliases across all macro-generating macros. */
export function xaXaoCollectMgPriv(tmacs: unknown, mgset: unknown, privRaw: unknown, pubRaw: unknown, seen: unknown, privOwners: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((tmacs === null)) {
    return cons(extraTodo, reverse(aliases));
  } else {
    const tm = head(tmacs);
    const muid = head(tm);
    const mf = tail(tm);
    const mnm = stringDowncase(al_str(nth(1n, mf)));
    if ((xaAvlGet(mnm, mgset) === null)) {
      return xaXaoCollectMgPriv(tail(tmacs), mgset, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
    } else {
      const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
      const r = xaXaoCollectMgPrivSyms(allS, muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
      return xaXaoCollectMgPriv(tail(tmacs), mgset, privRaw, pubRaw, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
    }
  }
}

/** Collect both public and private forwarding aliases needed by macro-generating macros. */
export function xaXaoCollectMgAliases(tmacs: unknown, mgset: unknown, privRaw: unknown, pubRaw: unknown): unknown {
  const pr = xaXaoCollectMgPub(tmacs, mgset, pubRaw, null, null, null);
  return xaXaoCollectMgPriv(tmacs, mgset, privRaw, pubRaw, nth(0n, pr), null, nth(1n, pr), nth(2n, pr));
}

/** Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering. */
export function xaXaoWrapPreItems(tforms: unknown, acc: unknown): unknown {
  if ((tforms === null)) {
    return reverse(acc);
  } else {
    const it = head(tforms);
    return xaXaoWrapPreItems(tail(tforms), cons([sym("xao-pre-item"), head(it), tail(it)], acc));
  }
}

/** Build an AVL set of lowercase macro names from unit-tagged macro records. */
export function xaXaoMacNamesSet(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mnm = stringDowncase(al_str(nth(1n, tail(head(tmacs)))));
    return xaXaoMacNamesSet(tail(tmacs), xaAvlPut(mnm, true, acc));
  }
}

/** Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol. */
export function xaXaoMangledOrigName(s: unknown): unknown {
  const low = stringDowncase(s);
  const n = al_len(low);
  if (al_truthy(xaUmacXamPreP(low))) {
    const us = stringFind(low, "_", 7n);
    if (((us > 7n) && ((us + 1n) < n))) {
      return al_sub(low, (us + 1n), n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units. */
export function xaXaoCollectPubAliases(helpers: unknown, pubRaw: unknown, seen: unknown, acc: unknown): unknown {
  if ((helpers === null)) {
    return cons(seen, reverse(acc));
  } else {
    const it = head(helpers);
    const hf = tail(it);
    if (al_truthy(xaXaoIsMangledHelperP(hf))) {
      const onm = xaXaoMangledOrigName(al_str(xaDefHdrName(nth(1n, hf))));
      if (((onm === null) || (!(xaAvlGet(onm, seen) === null)))) {
        return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
      } else {
        const hit = xaAvlGet(onm, pubRaw);
        if (((hit === null) || (!(al_equal(nth(0n, tail(hit)), head(it)))))) {
          return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
        } else {
          const info = tail(hit);
          const huid = nth(0n, info);
          const ps = xaXaoParamNamesOnly(nth(2n, info), null);
          const pargs = xaXaoParamArgsOnly(nth(2n, info), null);
          const msym = nth(3n, info);
          const fdef = [sym("def"), stringToSymbol(onm), ps, xaXaoAliasCall(msym, ps, pargs)];
          const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
          return xaXaoCollectPubAliases(tail(helpers), pubRaw, xaAvlPut(onm, true, seen), cons(aitem, acc));
        }
      }
    } else {
      return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
    }
  }
}

/** Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object. */
export function xaXaoPreTypeEntries(keys: unknown, types: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return reverse(acc);
  } else {
    const key = head(keys);
    return xaXaoPreTypeEntries(tail(keys), types, cons([key, tail(xaAvlGet(key, types))], acc));
  }
}

/** Include the outer type and module headers in the prelude so consumers use the same struct field syntax and cross-unit imports as prelude extraction. */
/** @caps !jit */
export function xaXaoMacroPrelude(units: unknown): unknown {
  const outerTypes = xaXaoPrescanTypes(units, null);
  const outerMods = xaXaoPrescanMods(units, null, null);
  const items0 = xaXaoMacroPreludeWithTypes(units, outerTypes, outerMods);
  const items1 = (
    (al_truthy(items0) && al_truthy(outerMods))
      ? cons([sym("xao-pre-mods"), xaXaoModMetasToEntries(outerMods, null)], items0)
      : items0
  );
  if ((al_truthy(items1) && al_truthy(outerTypes))) {
    return cons(
      [sym("xao-pre-types"), xaXaoPreTypeEntries(xaAvlKeysStk([outerTypes], null), outerTypes, null)],
      items1
    );
  } else {
    return items1;
  }
}

/** Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds. */
/** @caps !jit */
export function xaXaoMacroPreludeWithTypes(units: unknown, outerTypes: unknown, outerMods: unknown): unknown {
  const p1 = xaXaoPass1Units(units, 0n, null, null, outerTypes, outerMods);
  const pubRmap = head(p1);
  const uinfos = tail(p1);
  const p2 = xaXaoPass2Units(uinfos, pubRmap, null, null, null, null, cons(null, null), null);
  const tmacs0 = nth(0n, p2);
  const hmap = nth(1n, p2);
  const tmap = nth(2n, p2);
  const rawPair = nth(3n, p2);
  const privRaw = head(rawPair);
  const pubRaw = tail(rawPair);
  const rmaps = nth(4n, p2);
  if ((tmacs0 === null)) {
    return null;
  } else {
    const mmap0 = xaXaoIndexMacMap(tmacs0, null);
    const todo0 = xaXaoSeedMacSyms(tmacs0, hmap, tmap, null);
    const helpers0 = xaXaoReachAll(todo0, hmap, tmap, mmap0, cons(null, null), cons(null, null), null, null);
    const mgset = xaXaoMacgenSet(tmacs0, null);
    if ((mgset === null)) {
      const pal = xaXaoCollectPubAliases(helpers0, pubRaw, null, null);
      const items = xaXaoWrapPreItems(xaAppendFast(helpers0, tmacs0), null);
      return xaAppendFast(items, tail(pal));
    } else {
      const alr = xaXaoCollectMgAliases(tmacs0, mgset, privRaw, pubRaw);
      const alTodo = head(alr);
      const mgAliases = tail(alr);
      const baseForms = xaAppendFast(xaXaoStripTags(helpers0, null), xaXaoStripTags(tmacs0, null));
      const mset0 = xaXaoMacNamesSet(tmacs0, null);
      const extraTmacs = xaXaoHarvestMacgenUnits(uinfos, mgset, baseForms, mset0, rmaps, mset0, null);
      const tmacs1 = ((extraTmacs === null) ? tmacs0 : xaAppendFast(tmacs0, reverse(extraTmacs)));
      const mmap1 = xaXaoIndexMacMap(tmacs1, null);
      const todo1 = xaRevPrepend(alTodo, xaXaoSeedMacSyms(tmacs1, hmap, tmap, null));
      const helpers1 = xaXaoReachAll(todo1, hmap, tmap, mmap1, cons(null, null), cons(null, null), null, null);
      const mgSeen = xaXaoAliasNamesSet(mgAliases, null);
      const pal = xaXaoCollectPubAliases(helpers1, pubRaw, mgSeen, null);
      const items = xaXaoWrapPreItems(xaAppendFast(helpers1, tmacs1), null);
      return xaAppendFast(items, xaAppendFast(mgAliases, tail(pal)));
    }
  }
}

/** Validate that every entry in `srcs` is a string and count the list length before parallel parsing. */
export function xaXaoCheckUnitSrcs(srcs: unknown, n: unknown): unknown {
  if ((srcs === null)) {
    return n;
  } else if ((pairp(srcs) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else if ((stringp(head(srcs)) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else {
    return xaXaoCheckUnitSrcs(tail(srcs), al_wrap((n + 1n)));
  }
}

/** Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200. */
export function xaXaoParseUnitWorker(s: unknown): unknown {
  const parsed = xaStdParseLisp(s);
  if (al_truthy(xaAstExceedsDepthP(parsed, 200n))) {
    return sym("__xa_deep_unit");
  } else {
    return parsed;
  }
}

/** Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread. */
export function xaXaoVecToListRev(v: unknown, srcv: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const it = al_at(v, i);
    const val = (al_eq(it, sym("__xa_deep_unit")) ? xaStdParseLisp(al_at(srcv, i)) : it);
    return xaXaoVecToListRev(v, srcv, al_wrap((i - 1n)), cons(val, acc));
  }
}

/** Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units. */
export function xaXaoParseUnitSrcs(srcs: unknown, acc: unknown): unknown {
  if (((acc === null) && pairp(srcs))) {
    const n = xaXaoCheckUnitSrcs(srcs, 0n);
    if ((n >= 4n)) {
      const srcv = xaAirListToVec(srcs);
      const pv = pmapVec(xaXaoParseUnitWorker, srcv);
      return xaXaoVecToListRev(pv, srcv, al_wrap((al_len(pv) - 1n)), null);
    } else {
      return xaXaoParseUnitSrcsSeq(srcs, null);
    }
  } else {
    return xaXaoParseUnitSrcsSeq(srcs, acc);
  }
}

/** Sequential fallback parsing unit source strings into S-expression lists. */
export function xaXaoParseUnitSrcsSeq(srcs: unknown, acc: unknown): unknown {
  if ((srcs === null)) {
    return reverse(acc);
  } else if ((pairp(srcs) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else {
    const s = head(srcs);
    if ((stringp(s) === null)) {
      throw new Error("Malformed XAO unit source entry");
    } else {
      return xaXaoParseUnitSrcsSeq(tail(srcs), cons(xaStdParseLisp(s), acc));
    }
  }
}

/** Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings. */
/** @caps !jit */
export function xaXaoMacroPreludeSrcs(unitSrcs: unknown): unknown {
  return xaXaoMacroPrelude(xaXaoParseUnitSrcs(unitSrcs, null));
}

/** Build an AVL set of original function names covered by a list of `xao-pre-alias` items. */
export function xaXaoAliasNamesSet(aliases: unknown, acc: unknown): unknown {
  if ((aliases === null)) {
    return acc;
  } else {
    return xaXaoAliasNamesSet(tail(aliases), xaAvlPut(nth(2n, head(aliases)), true, acc));
  }
}

/** Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`. */
export function xaXaoAfterSep(forms: unknown): unknown {
  if ((forms === null)) {
    throw new Error("Internal error: XAO macro unit separator missing");
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "__xa_xao_unit_sep__"))) {
      return tail(forms);
    } else {
      return xaXaoAfterSep(tail(forms));
    }
  }
}

/** Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases. */
export function xaXaoUnitFnNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        return xaXaoUnitFnNames(tail(forms), xaAvlPut(stringDowncase(al_str(xaDefHdrName(nth(1n, f)))), true, acc));
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const fields = xaMacStructFieldsInWith(f, null, tpset);
        const __th_1 = xaAvlPut(("make-" + sn), true, xaAvlPut((sn + "-p"), true, acc));
        const __th_2 = xaUmacAddStructOps(sn, fields, true, __th_1);
        return xaXaoUnitFnNames(tail(forms), __th_2);
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        const __th_1 = acc;
        const __th_2 = xaAvlPut((tn + "-p"), true, __th_1);
        const __th_3 = xaUmacAddDataOps(tail(tail(f)), true, __th_2);
        return xaXaoUnitFnNames(tail(forms), __th_3);
      } else {
        return xaXaoUnitFnNames(tail(forms), acc);
      }
    } else {
      return xaXaoUnitFnNames(tail(forms), acc);
    }
  }
}

/** Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition. */
export function xaXaoIsMangledHelperP(f: unknown): unknown {
  const fn = (
    (pairp(f) &&
      symbolp(head(f)) &&
      pairp(tail(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "def"))
      ? xaDefHdrName(nth(1n, f))
      : null
  );
  return ((!(fn === null)) ? xaUmacXamPreP(al_str(fn)) : null);
}

/** Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases. */
export function xaXaoExtractOtherPrelude(pitems: unknown, uidStr: unknown, ufnNames: unknown, acc: unknown): unknown {
  if ((pitems === null)) {
    return reverse(acc);
  } else {
    const it = head(pitems);
    if ((pairp(it) && al_truthy(xaProperListP(it)) && symbolp(head(it)))) {
      const tag = stringDowncase(al_str(head(it)));
      if ((al_equal(tag, "xao-pre-item") && al_equal(xaListLen(it), 3n))) {
        const form = nth(2n, it);
        if ((al_equal(al_str(nth(1n, it)), uidStr) && (xaXaoIsMangledHelperP(form) === null))) {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, acc);
        } else {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, cons(form, acc));
        }
      } else if ((al_equal(tag, "xao-pre-alias") && al_equal(xaListLen(it), 4n))) {
        if ((al_equal(al_str(nth(1n, it)), uidStr) ||
          (!(xaAvlGet(stringDowncase(al_str(nth(2n, it))), ufnNames) === null)))) {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, acc);
        } else {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, cons(nth(3n, it), acc));
        }
      } else {
        throw new Error("Malformed XAO macro prelude item");
      }
    } else {
      throw new Error("Malformed XAO macro prelude item");
    }
  }
}

/** Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation. */
export function xaXaoReadPreTypes(entries: unknown, acc: unknown): unknown {
  if ((entries === null)) {
    return acc;
  } else if ((!pairp(entries))) {
    throw new Error("Malformed XAO macro prelude type headers");
  } else {
    const e = head(entries);
    if ((pairp(e) &&
      stringp(head(e)) &&
      pairp(tail(e)) &&
      (tail(tail(e)) === null) &&
      numberp(nth(1n, e)) &&
      al_truthy(xaFixnumFits(nth(1n, e))) &&
      (nth(1n, e) >= 0n))) {
      return xaXaoReadPreTypes(tail(entries), xaAvlPut(stringDowncase(head(e)), nth(1n, e), acc));
    } else {
      throw new Error("Malformed XAO macro prelude type header");
    }
  }
}

/** Decode validated `(mname exps typs nullaries macs)` entries from `xao-pre-mods` back into `__xa_mod_meta` records. */
export function xaXaoReadPreMods(entries: unknown, acc: unknown): unknown {
  if ((entries === null)) {
    return reverse(acc);
  } else if ((!pairp(entries))) {
    throw new Error("Malformed XAO macro prelude module headers");
  } else {
    const m = cons(sym("__xa_mod_meta"), head(entries));
    if (al_truthy(xaModValidMetaP(m))) {
      return xaXaoReadPreMods(tail(entries), cons(m, acc));
    } else {
      throw new Error("Malformed XAO macro prelude module header");
    }
  }
}

/**
 * Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude, checking per-wave and
 * post-wave trait collisions against all active macros and unqualified imports; returns `(forms mac-names imp-names)`.
 */
/** @caps !jit */
export function xaXaoExpandUnitCore(unitForms: unknown, preludeItems: unknown, unitIdxStr: unknown): unknown {
  const uforms = xaNormVecLits(unitForms);
  const prelude = xaNormVecLits(preludeItems);
  const _chk1 = xaCheckNoInternalSymsOnly(uforms);
  const _chk2 = xaCheckNoInternalSymsOnly(prelude);
  const hasTypes = (
    pairp(prelude) &&
    (pairp(head(prelude)) && al_equal(head(head(prelude)), sym("xao-pre-types")))
  );
  const _thdr = (
    (al_truthy(hasTypes) && (!(pairp(tail(head(prelude))) && (tail(tail(head(prelude))) === null))))
      ? (() => { throw new Error("Malformed XAO macro prelude type headers"); })()
      : true
  );
  const outerTypes = (al_truthy(hasTypes) ? xaXaoReadPreTypes(nth(1n, head(prelude)), null) : null);
  const pitems0 = (al_truthy(hasTypes) ? tail(prelude) : prelude);
  const hasMods = (pairp(pitems0) && (pairp(head(pitems0)) && al_equal(head(head(pitems0)), sym("xao-pre-mods"))));
  const _mhdr = (
    (al_truthy(hasMods) && (!(pairp(tail(head(pitems0))) && (tail(tail(head(pitems0))) === null))))
      ? (() => { throw new Error("Malformed XAO macro prelude module headers"); })()
      : true
  );
  const outerMods = (al_truthy(hasMods) ? xaXaoReadPreMods(nth(1n, head(pitems0)), null) : null);
  const pitems = (al_truthy(hasMods) ? tail(pitems0) : pitems0);
  const _chk3 = xaUmacChkNoXamPreOnly(uforms);
  const _chk3b = xaUmacChkNoXamDefs(uforms);
  const _chk3p = xaUmacChkNoXamIn(pitems, true);
  const _nchk = xaModChkNestedModimp(uforms);
  const hasm = xaModHasFormsP(uforms);
  const seedMods = (
    (al_truthy(hasm) && (!(outerMods === null)))
      ? xaXaoOtherModsForUnit(uforms, outerMods, null)
      : null
  );
  const mres = (
    al_truthy(hasm)
      ? xaExpandModulesWithModsExt(uforms, outerTypes, seedMods, null, null)
      : cons(uforms, null)
  );
  const umforms = head(mres);
  const topUnqual = tail(mres);
  const impNames = ((topUnqual === null) ? null : xaAvlKeysStk([topUnqual], null));
  const umchk = (al_truthy(hasm) ? xaModEnforcePrivs(umforms) : umforms);
  const ufnNames = xaXaoUnitFnNames(umchk, null);
  const otherP = xaXaoExtractOtherPrelude(pitems, unitIdxStr, ufnNames, null);
  const pcol = xaUmacCollectMacros(otherP, null, null);
  const pmset = head(pcol);
  if (((xaUmacHasDefmacroP(uforms) === null) &&
    (hasm === null) &&
    (xaUmacMentionsAny(uforms, pmset) === null))) {
    return [uforms, null, null, (al_truthy(hasm) ? tail(xaModUnitIface(uforms, null)) : null)];
  } else {
    const _clash0 = xaUmacChkFnMacroClash(umforms, xaUmacTopMacroNames(umforms, null));
    const startId = (xaUmacMaxMgLoop([otherP, umforms], 0n) + 1n);
    const combined = xaAppendFast(otherP, cons([sym("__xa_xao_unit_sep__")], umforms));
    const res = xaUmacRunPassCore(combined, startId, 0n, true, null, xaUmacTotalFuel(), null, null, topUnqual);
    if ((head(res) === null)) {
      throw new Error(("Macro expansion error: " + tail(res)));
    } else {
      const uout0 = xaXaoAfterSep(nth(0n, tail(res)));
      const hset = nth(1n, tail(res));
      const seenUnit = nth(2n, tail(res));
      const macNames = ((seenUnit === null) ? null : xaAvlKeysStk([seenUnit], null));
      const uout1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(uout0)) : uout0);
      const _chk4 = xaCheckNoInternalOps(uout1);
      return [xaUmacPruneDeadHelpers(uout1, hset), macNames, impNames, xaUmacOutPrivmap(hasm, uout0)];
    }
  }
}

/** Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers. */
/** @caps !jit */
export function xaXaoExpandUnit(unitForms: unknown, preludeItems: unknown, unitIdxStr: unknown): unknown {
  return nth(0n, xaXaoExpandUnitCore(unitForms, preludeItems, unitIdxStr));
}

/** Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string. */
export function xaAirDrvJoinErrs(errs: unknown, acc: unknown): unknown {
  if ((errs === null)) {
    return acc;
  } else if (pairp(errs)) {
    const hd = head(errs);
    const s = (stringp(hd) ? hd : al_str(hd));
    const nxt = (al_equal(acc, "") ? s : xaCat3(acc, "; ", s));
    return xaAirDrvJoinErrs(tail(errs), nxt);
  } else {
    const s = (stringp(errs) ? errs : al_str(errs));
    if (al_equal(acc, "")) {
      return s;
    } else {
      return xaCat3(acc, "; ", s);
    }
  }
}

/** Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`. */
export function xaAirPickTopFn(funs: unknown, idx: unknown): unknown {
  const cand = ((idx === 0n) ? "__air_top_init" : ("__air_top_init_" + al_str(idx)));
  if ((xaSbGet(cand, funs) === null)) {
    return cand;
  } else {
    return xaAirPickTopFn(funs, al_wrap((idx + 1n)));
  }
}

/**
 * Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
 * and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
 */
export function xaAirPickTopFnPfx(funs: unknown, extMap: unknown, pfx: unknown, idx: unknown): unknown {
  const cand = ((idx === 0n) ? pfx : (pfx + ("_" + al_str(idx))));
  if (((xaSbGet(cand, funs) === null) && ((extMap === null) || (xaSbGet(cand, extMap) === null)))) {
    return cand;
  } else {
    return xaAirPickTopFnPfx(funs, extMap, pfx, al_wrap((idx + 1n)));
  }
}

/** Build a map from function name to `(fn-label clo-label arity)` for AIR code generation. */
export function xaAirBuildFnLblMapLoop(names: unknown, cmod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const fhit = xaSbGet(fname, xaCmodXcmfuns(cmod));
    if ((fhit === null)) {
      return xaAirBuildFnLblMapLoop(tail(names), cmod, acc);
    } else {
      const frec = tail(fhit);
      const fid = head(frec);
      const arity = nth(1n, frec);
      const flbl = xaFnLblOf(fid, fname, cmod);
      const clbl = xaCloLblOf(fid, fname, cmod);
      return xaAirBuildFnLblMapLoop(tail(names), cmod, xaSbPut(fname, [flbl, clbl, arity, fid], acc));
    }
  }
}

/** Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist. */
export function xaAirBuildFnLblMap(cmod: unknown, topFn: unknown): unknown {
  const m0 = xaAirBuildFnLblMapLoop(xaCmodXcmfunord(cmod), cmod, new Map());
  if ((xaCmodXcmtops(cmod) === null)) {
    return m0;
  } else {
    return xaSbPut(topFn, [("xfn_" + topFn), ("xclo_" + topFn), 0n, null], m0);
  }
}

/** Index AIR module data items by label into `(kind payload)` entries for backend data lowering. */
export function xaAirBuildDataMapLoop(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    const lbl = nth(0n, it);
    const kind = nth(1n, it);
    const payload = nth(2n, it);
    return xaAirBuildDataMapLoop(tail(items), xaSbPut(lbl, [kind, payload], acc));
  }
}

/** Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds. */
export function xaAirExtraPubStdP(nm: unknown): unknown {
  return (
    al_equal(nm, "map-get-or") ||
    (
      al_equal(nm, "get-or") ||
      (
        al_equal(nm, "vec-get-or") ||
        (
          al_equal(nm, "pvec-get-or") ||
          (al_equal(nm, "list-head-or") || al_equal(nm, "try-parse-lisp"))
        )
      )
    )
  );
}

/**
 * Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
 * functions vs user-defined roots.
 */
export function xaAirEmbeddedStdFnP(nm: unknown, locals: unknown): unknown {
  const n = al_len(nm);
  return (
    ((n >= 7n) && al_equal(al_sub(nm, 0n, 7n), "xa-std-"))
      ? true
      : al_or(
        ((n >= 8n) ? (al_equal(al_sub(nm, 0n, 8n), "xa-pvec-") ? xaSbGetVal(nm, locals) : null) : null),
        () => al_or(xaStdTwinNameP(nm), () => al_or(xaPubStdNameP(nm), () => xaAirExtraPubStdP(nm)))
      )
  );
}

/** Collect non-stdlib user function names as reachability roots for AIR dead-function shaking. */
export function xaAirCollectUserRoots(names: unknown, locals: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    return xaAirCollectUserRoots(tail(names), locals, (al_truthy(xaAirEmbeddedStdFnP(nm, locals)) ? acc : cons(nm, acc)));
  }
}

/**
 * Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a
 * symbol needs; 64 marks a direct reference to an embedded stdlib function (`xa-std-*`), which needs the stdlib embedded.
 */
export function xaAirHookMaskSym(sn0: unknown, mask: unknown): unknown {
  const sn = xaBiName(sn0);
  if (al_equal(sn, "parse-lisp")) {
    return (mask | 1n);
  } else if (al_equal(sn, "format-program")) {
    return (mask | 2n);
  } else if (al_equal(sn, "map-keys")) {
    return (mask | 4n);
  } else if ((al_equal(sn, "eval") || ((al_len(sn) >= 7n) && al_equal(al_sub(sn, 0n, 7n), "xa-jit-")))) {
    return (mask | 16n);
  } else if ((al_equal(sn, "try-parse-lisp") || al_equal(sn, "xa-std-parse-lisp-try"))) {
    return (mask | 33n);
  } else if (al_truthy(xaStdTwinNameP(sn))) {
    return (mask | 32n);
  } else if ((al_truthy(xaPubStdNameP(sn)) ||
    al_truthy(xaAirExtraPubStdP(sn)) ||
    al_equal(sn, "unquote-splicing"))) {
    return (mask | 32n);
  } else if (((al_len(sn) >= 7n) && al_equal(al_sub(sn, 0n, 7n), "xa-std-"))) {
    return (mask | 64n);
  } else {
    return mask;
  }
}

/** Walk expanded forms until all requested hooks are found, caching each symbol's name-only bits in `memo`. */
export function xaAirHookMaskWalk(x: unknown, stk: unknown, mask: unknown, want: unknown, memo: unknown): unknown {
  if (((mask & want) === want)) {
    return mask;
  } else if (pairp(x)) {
    return xaAirHookMaskWalk(head(x), cons(tail(x), stk), mask, want, memo);
  } else {
    const hit = ((symbolp(x) && (!(x === null))) ? memo.get(x) : 0n);
    const bits = ((hit === null) ? xaAirHookMaskSym(al_str(x), 0n) : hit);
    if ((stk === null)) {
      return (mask | bits);
    } else {
      return xaAirHookMaskWalk(head(stk), tail(stk), (mask | bits), want, ((hit === null) ? mapPut(memo, x, bits) : memo));
    }
  }
}

/** Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary. */
export function xaAirNeededHookMask(forms: unknown, noStdHooksP: unknown, hasUserStd: unknown): unknown {
  if (al_truthy(hasUserStd)) {
    return 0n;
  } else {
    return xaAirHookMaskWalk(forms, null, 0n, (al_truthy(noStdHooksP) ? 96n : 117n), new Map());
  }
}

/**
 * Walks forms for a reference to `apply`, the only head whose variadic lowering can emit a runtime
 * proper-list guard. Raw `#(...)` vectors are searched too: forms built as data (such as `xa-jit-call`
 * input) reach this pre-check before vector literal normalization, and a quasiquoted vector template
 * evaluates its unquoted elements.
 */
export function xaAirHasApplyLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (al_eq(e, sym("apply"))) {
      return true;
    } else if (pairp(e)) {
      return xaAirHasApplyLoop(cons(head(e), cons(tail(e), rem)));
    } else if (vecp(e)) {
      return xaAirHasApplyLoop(cons(xaQqVecToList(e, (al_len(e) - 1n), null), rem));
    } else {
      return xaAirHasApplyLoop(rem);
    }
  }
}

/**
 * True when a program can make the variadic lowering emit its runtime proper-list guard, which calls the
 * embedded `xa-std-proper-list-p`: that happens only for an `apply` whose callee is a `&rest` function or
 * lambda, so a program carrying both a `&rest` marker and an `apply` has to keep the prelude alive.
 */
export function xaAirRestApplyPlpP(forms: unknown): unknown {
  return (al_truthy(xaRstlHasRestLoop([forms])) ? xaAirHasApplyLoop([forms]) : null);
}

/** Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking. */
export function xaAirStdRoots(noStdHooksP: unknown, mask: unknown, tfn: unknown): unknown {
  const r0 = (((!(tfn === null)) && (al_len(tfn) > 0n)) ? ["xa-std-json-str"] : null);
  const r1 = (
    ((noStdHooksP === null) && ((!((mask & 4n) === 0n)) || (!((mask & 16n) === 0n))))
      ? cons("xa-std-sort-keys", r0)
      : r0
  );
  const r2 = ((noStdHooksP === null) ? cons("xa-std-format-program", r1) : r1);
  const r3 = (
    ((noStdHooksP === null) && ((!((mask & 1n) === 0n)) || (!((mask & 16n) === 0n))))
      ? cons("xa-std-parse-lisp", r2)
      : r2
  );
  const r4 = ((noStdHooksP === null) ? cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3)) : r3);
  if ((!((mask & 32n) === 0n))) {
    return cons(
      "pvec-empty",
      cons(
        "pvecp",
        cons(
          "pvec-len",
          cons(
            "pvec-ref",
            cons(
              "pvec-set",
              cons(
                "pvec-push",
                cons(
                  "map-get-or",
                  cons(
                    "get-or",
                    cons("vec-get-or", cons("pvec-get-or", cons("list-head-or", cons("try-parse-lisp", r4))))
                  )
                )
              )
            )
          )
        )
      )
    );
  } else {
    return r4;
  }
}

/** Seed and visit public roots, stopping when every definition is already proven reachable. */
export function xaAirShakeAllLoop(work: unknown, funs: unknown, vis: unknown, remaining: unknown): unknown {
  if ((al_len(vis) === remaining)) {
    return null;
  } else if ((work === null)) {
    return vis;
  } else {
    const frec = xaSbGetVal(head(work), funs);
    const res = xaRefScanLoop(nth(3n, frec), funs, vis, tail(work));
    return xaAirShakeAllLoop(tail(res), funs, head(res), remaining);
  }
}

/** Use a saturated reachable set to retain the original function order without walking every public body. */
export function xaAirShakeAllStd(mod: unknown): unknown {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const pubs = xaAppendFast(xaShakeCollectPub(names, xaCmodXcmlocals(mod), null), xaTrmImplRoots(names, null));
  const stds = [
    "xa-std-parse-lisp",
    "xa-std-format-sexp",
    "xa-std-format-program",
    "xa-std-sort-keys",
    "xa-std-f64-parse"
  ];
  const tfn = xaCmodTraceFn(mod);
  const roots = (((!(tfn === null)) && (al_len(tfn) > 0n)) ? cons("xa-std-json-str", stds) : stds);
  const seeds = xaShakeSeedNames(roots, funs, new Map(), null);
  const r1 = xaShakeSeedNames(pubs, funs, head(seeds), tail(seeds));
  const r2 = xaRefScanLoop(xaCmodXcmtops(mod), funs, head(r1), tail(r1));
  const vis = xaAirShakeAllLoop(tail(r2), funs, head(r2), al_len(funs));
  if ((vis === null)) {
    return mod;
  } else {
    const kept = xaShakeFilterOrd(names, vis, null);
    const v = tail(tail(tail(mod)));
    return xaCmodWithV(mod, mapPut(v, 1n, kept));
  }
}

/**
 * Root user exports and implicit trait dispatch, but not compiler-injected stdlib helpers merely because
 * their definitions are public. A user override of a public stdlib name remains a normal export.
 */
export function xaAirShakePubRoots(names: unknown, locals: unknown, st: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    const localP = xaSbGetVal(nm, locals);
    const keep = al_or(
      xaTrmImplFnP(nm),
      () => (
        (localP === null)
          ? (
            (!(al_truthy(xaAirEmbeddedStdFnP(nm, locals))))
              ? true
              : (al_truthy(xaPubStdNameP(nm)) ? xaSbGetVal((" ?user_std:" + nm), st) : null)
          )
          : null
      )
    );
    return xaAirShakePubRoots(tail(names), locals, st, (al_truthy(keep) ? cons(nm, acc) : acc));
  }
}

/**
 * Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required
 * stdlib hook roots, and every lowered Wave-T9C impl method the unit defines.
 */
export function xaAirShakeMod(mod: unknown, force_2: unknown, stdRoots: unknown, keepAllStdP: unknown): unknown {
  const mod1 = xaTrmKeepImpls(mod);
  if (al_truthy(keepAllStdP)) {
    if ((al_truthy(force_2) && (xaCmodXcmexports(mod1) === null) && (!(xaCmodXcmfuns(mod1) === null)))) {
      return xaAirShakeAllStd(mod1);
    } else {
      return xaShakeModOpts(mod1, force_2, true);
    }
  } else {
    const exps = xaCmodXcmexports(mod1);
    const funs = xaCmodXcmfuns(mod1);
    const r0 = xaShakeSeedNames(stdRoots, funs, null, null);
    if (((exps === null) && (force_2 === null))) {
      return xaShakeModFinish(
        mod1,
        xaAirCollectUserRoots(xaCmodXcmfunord(mod1), xaCmodXcmlocals(mod1), null),
        r0
      );
    } else if ((exps === null)) {
      const tt = xaCmodTyptbl(mod1);
      const st = ((tt === null) ? null : head(tail(tt)));
      const pubs = xaAirShakePubRoots(xaCmodXcmfunord(mod1), xaCmodXcmlocals(mod1), st, null);
      return xaShakeModFinish(mod1, pubs, r0);
    } else {
      return xaShakeModFinish(mod1, exps, r0);
    }
  }
}

/**
 * Collect, in source order, user functions missing from the retained subsequence. A user override of a
 * prelude name is still user code and must go through the same dead-definition checking.
 */
export function xaAirDroppedUserFns(names: unknown, kept: unknown, locals: unknown, st: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else if ((pairp(kept) && al_equal(head(names), head(kept)))) {
    return xaAirDroppedUserFns(tail(names), tail(kept), locals, st, acc);
  } else if ((al_truthy(xaAirEmbeddedStdFnP(head(names), locals)) &&
    (!(al_truthy(xaSbGetVal((" ?user_std:" + head(names)), st)))))) {
    return xaAirDroppedUserFns(tail(names), kept, locals, st, acc);
  } else {
    return xaAirDroppedUserFns(tail(names), kept, locals, st, cons(head(names), acc));
  }
}

/**
 * Check user defs the reachability shake dropped (`-O1` name/arity checks, static types, `--strict-types`) like
 * `--no-shake` and `--jit-aln`; an explicit `(export ...)` list drops unexported defs in every mode, so it is skipped.
 */
export function xaAirCheckDroppedUserFns(mod1u: unknown, mod1s: unknown): unknown {
  const names = xaCmodXcmfunord(mod1u);
  const kept = xaCmodXcmfunord(mod1s);
  if ((al_eq(names, kept) || (!(xaCmodXcmexports(mod1u) === null)))) {
    return true;
  } else {
    const tt = xaCmodTyptbl(mod1u);
    const st = ((tt === null) ? null : head(tail(tt)));
    const dead = xaAirDroppedUserFns(names, kept, xaCmodXcmlocals(mod1u), st, null);
    if ((dead === null)) {
      return true;
    } else {
      const _pre = xaO2PreCheckDefunsWith(dead, xaCmodXcmfuns(mod1u), xaCmodXcmglobs(mod1u), null, new Map());
      const v = tail(tail(tail(mod1u)));
      const _ty = xaInferTypesModOpts(xaCmodWithV(mod1u, mapPut(mapPut(v, 1n, dead), 4n, null)), true, null);
      return true;
    }
  }
}

/** Typecheck mode from process argv: `nil`, `t` (`--no-typecheck`) or `'strict` (`--strict-types`), rejecting both. */
/** @caps (!io !try) */
export function xaAirCliTcMode(): unknown {
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  if ((al_truthy(noTc) && al_truthy(strictTc))) {
    throw new Error("CLI error: --strict-types cannot be combined with --no-typecheck");
  } else if (al_truthy(noTc)) {
    return true;
  } else if (al_truthy(strictTc)) {
    return sym("strict");
  } else {
    return null;
  }
}

/** Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR. */
/** @caps (!jit !io !try) */
export function xaAirPrepCmodOpts(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown): unknown {
  return xaAirPrepCmodTc(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, noStdHooksP, xaAirCliTcMode(), null);
}

/**
 * `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
 * instead of reading process argv (so it needs no `!io`), and a non-nil `pre-p` for pre-macro-expanded forms: `t`, or
 * the module privacy map their expansion enforced (`xa-expand-user-macros-try`).
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodTc(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown, tcMode: unknown, preP: unknown): unknown {
  return xaAirPrepCmodCore(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, noStdHooksP, tcMode, preP, null, null);
}

/**
 * AIR frontend preparation shared by every x86-64 / AArch64 build; `allow-stash` admits the host actor stash ops
 * (`__xa_recv_stash_take` / `__xa_recv_stash_put`) for the trusted `tools/xa_eval_ext.aln` evaluator build only;
 * `mt-opts` (xa-mt-opts-mk, or nil for a stock static ELF64) selects a multi-target object build.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodCore(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown, tcMode: unknown, preP: unknown, allowStash: unknown, mtOpts: unknown): unknown {
  const hd = xaAirPrepCmodHead(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, noStdHooksP, tcMode, preP, allowStash, mtOpts);
  return xaAirPrepCmodCanonTail(al_at(hd, 0n), al_at(hd, 1n), o2);
}

/**
 * Canonical frontend after `xa-air-prep-cmod-head`: the `-O2` declared-type precheck, then `-O2` precheck/transforms and
 * the final type pass with every check inline, in sequential order. Besides `xa-air-prep-cmod-core`, it is the fallback
 * that gives `xa-compile-air-m4b-elf-full-prof` its canonical errors.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodCanonTail(mod1c: unknown, mres0: unknown, o2: unknown): unknown {
  const prety = (al_truthy(o2) ? xaO2PrecheckTypesWith(mod1c, mres0) : null);
  return head(xaAirPrepCmodTail(mod1c, mres0, o2, al_bool((!(prety === null))), null));
}

/**
 * Frontend through the caps check (plus the `-O2` `mres` table), returning `#(mod1c mres0)` for `xa-air-prep-cmod-tail`;
 * the declared-type `-O2` precheck sits between the two halves so a caller may run it later. A non-nil `mt-opts` records
 * the object target (FFI validation, target capability denials) and roots export-c / ffi-callback functions like
 * `xa-air-prep-cmod-mt`.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodHead(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown, tcMode: unknown, preP: unknown, allowStash: unknown, mtOpts: unknown): unknown {
  const cspec = xaParseCapsSpec(capsStr);
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const cflags0 = (
    (al_truthy(contracts) || (!(cspec === null)) || (!(tfn === null)))
      ? [contracts, cspec, null, tfn]
      : null
  );
  const strictTc = al_eq(tcMode, sym("strict"));
  const noTc = (al_bool((!al_truthy(strictTc))) && al_bool((!(tcMode === null))));
  const cflags = xaCflagsWithMt(xaCflagsWithTc(cflags0, noTc, strictTc), mtOpts);
  const upm = (
    al_truthy(preP)
      ? cons(forms, (al_eq(preP, true) ? null : preP))
      : xaExpandUserMacrosPm(forms, allowStash, null)
  );
  const uforms = head(upm);
  const hasUserStd = al_bool((!(xaPrepUserStdDefs(uforms, null) === null)));
  const hmask = xaAirNeededHookMask(uforms, noStdHooksP, hasUserStd);
  const needsPlp = xaAirRestApplyPlpP(uforms);
  const needEmbed = (
    (noStdHooksP === null)
      ? true
      : (
        al_truthy(hasUserStd)
          ? hasUserStd
          : (
            al_truthy(needsPlp)
              ? needsPlp
              : (al_bool((!(tfn === null))) || al_bool((!((hmask & 96n) === 0n))))
          )
      )
  );
  const pforms = xaModLocalizeGenPrivs(xaPrepFormsOpts(uforms, needEmbed, allowStash), tail(upm));
  const stdRoots0 = xaAirStdRoots(noStdHooksP, ((al_truthy(shk) && al_truthy(noStdHooksP)) ? 0n : hmask), tfn);
  const stdRoots = (al_truthy(needsPlp) ? cons("xa-std-proper-list-p", stdRoots0) : stdRoots0);
  const mod0a = xaCmodNew();
  const xcmo2 = ((al_truthy(o2) || (!(cflags === null))) ? [o2, null, null, cflags] : null);
  const mod0 = xaCmodUpd(mod0a, _prof, prof, _pure, (al_truthy(pure) ? true : true), _o2, xcmo2);
  const mod1r = xaScanTopLoopPre(pforms, mod0);
  const mod1 = xaRstlLowerCmod(mod1r);
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, al_bool((shk === null))));
  const mod1s = xaAirShakeMod(mod1u, shk, xaAirMtStdRoots(mtOpts, mod1, stdRoots), hasUserStd);
  const _dead = xaAirCheckDroppedUserFns(mod1u, mod1s);
  const mod1c = xaCheckCapsMod((((shk === null) || (xaCmodCaps(mod1s) === null)) ? mod1s : xaCheckFnCapsMod(mod1s, true)));
  const mres0 = (al_truthy(o2) ? xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), null) : null);
  return [mod1c, mres0];
}

/**
 * Shake roots for a multi-target object frontend: export-c and ffi-callback functions (plus the CLI entry points for
 * non-library objects), as in `xa-air-prep-cmod-mt`; a stock build (nil mt-opts) keeps std-roots.
 */
export function xaAirMtStdRoots(mtOpts: unknown, mod: unknown, stdRoots: unknown): unknown {
  if ((mtOpts === null)) {
    return stdRoots;
  } else {
    const ffi = xaCmodFfi(mod);
    const exps = (pairp(ffi) ? tail(ffi) : null);
    const expRoots = xaObjExportFnNames(exps, null);
    const cbRoots = xaObjCbFnNames(xaFfiCollectCallbacks(mod), null);
    const entRoots = ((nth(2n, mtOpts) === null) ? ["xa-cli-main", "main"] : null);
    return xaAppendFast(entRoots, xaAppendFast(cbRoots, xaAppendFast(expRoots, stdRoots)));
  }
}

/**
 * Frontend after the `-O2` declared-type precheck (`pre-done` tells whether it ran or is deferred): `-O2` precheck and
 * transforms, then the final type pass; returns `(module . deferred-check)`, where `defer-gtyp` hands back the
 * final pass's generic checker (see `xa-infer-types-mod-core`). A deferred check has not run yet when the annotation
 * strip and later steps here raise, so only a caller that falls back to the canonical order may defer.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodTail(mod1c: unknown, mres0: unknown, o2: unknown, preDone: unknown, deferGtyp: unknown): unknown {
  const mod1pre = (al_truthy(o2) ? xaO2PrecheckModWith(mod1c, mres0) : mod1c);
  const mod1t = (al_truthy(o2) ? nth(0n, xaO2TransformModMresOpts(mod1pre, mres0, preDone)) : mod1pre);
  const tr = xaInferTypesModCore(mod1t, al_bool((!al_truthy(preDone))), true, deferGtyp);
  return cons(xaTraceCacheRetcounts(head(tr)), tail(tr));
}

/** Standard AIR frontend preparation wrapper with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaAirPrepCmod(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, null);
}

/**
 * Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
 * function's intermediate forms are live at a time (no materialized H-opt or H2L module).
 */
export function xaAirOptHlFnsLoop(fns: unknown, dataKinds: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHlFnsLoop(tail(fns), dataKinds, cons(xaAirOptLFn(xaAirH2lFnWithData(xaAirOptHFn(head(fns)), dataKinds)), acc));
  }
}

/** Parallel worker running fused AIR-H opt -> H-to-L -> AIR-L opt over one contiguous slice of functions. */
export function xaAirOptHlParChunk(task: unknown): unknown {
  return xaAirOptHlFnsLoop(head(task), tail(task), null);
}

/** Build contiguous order-preserving chunks of functions paired with shared `data-kinds` for `pmap-vec`. */
export function xaAirOptHlSplitLoop(fns: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, dataKinds: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ck = al_wrap((q + ((k < r) ? 1n : 0n)));
    const pr = xaTakeDrop(fns, ck, null);
    return xaAirOptHlSplitLoop(tail(pr), al_wrap((k + 1n)), nworkers, q, r, dataKinds, cons(cons(head(pr), dataKinds), acc));
  }
}

/** Flatten ordered chunk result lists back into module function order. */
export function xaAirOptHlMergeLoop(resVec: unknown, idx: unknown, n: unknown, accRev: unknown): unknown {
  if ((idx >= n)) {
    return reverse(accRev);
  } else {
    return xaAirOptHlMergeLoop(resVec, al_wrap((idx + 1n)), n, xaRevPrepend(al_at(resVec, idx), accRev));
  }
}

/** Run fused AIR-H opt -> H-to-L -> AIR-L opt across functions, using 8-way `pmap-vec` for >=24 functions. */
export function xaAirOptHlFns(fns: unknown, dataKinds: unknown): unknown {
  const n = xaListLen(fns);
  if ((n >= 24n)) {
    const nw = 8n;
    const tasks = xaAirOptHlSplitLoop(fns, 0n, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), dataKinds, null);
    const resVec = pmapVec(xaAirOptHlParChunk, tasks);
    return xaAirOptHlMergeLoop(resVec, 0n, al_len(resVec), null);
  } else {
    return xaAirOptHlFnsLoop(fns, dataKinds, null);
  }
}

/**
 * Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
 * The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
 * final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
 * before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
 */
export function xaAirOptCompileHmodOpts(fastP: unknown, hmod: unknown, noInlineP: unknown): unknown {
  if (al_truthy(fastP)) {
    const hlr = xaAirH2lMod(hmod);
    if (al_truthy(xaAirErrP(hlr))) {
      throw new Error(tail(hlr));
    } else {
      return tail(hlr);
    }
  } else if ((!(pairp(hmod) && al_eq(head(hmod), sym("air-mod"))))) {
    throw new Error("xa-air-opt-h-mod: expected air-mod record");
  } else {
    const hmod1 = (al_truthy(noInlineP) ? hmod : xaAirOptHInlineMod(hmod));
    const dataKinds = xaAirH2lBuildDataKinds(xaAirModData(hmod1), new Map());
    const privP = xaAirVHasAttrP(xaAirModAttrs(hmod1), "privileged");
    const lfns = xaAirLFixEffectsOpts(xaAirOptHlFns(xaAirModFuncs(hmod1), dataKinds), privP);
    return xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), lfns, xaAirModAttrs(hmod1));
  }
}

/** Optimize and lower an AIR-H module to AIR-L with inlining enabled. */
export function xaAirOptCompileHmod(fastP: unknown, hmod: unknown): unknown {
  return xaAirOptCompileHmodOpts(fastP, hmod, null);
}

/** Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds). */
export function xaAirOptVerifyHmodOpts(sb: unknown, hmod: unknown, noInlineP: unknown): unknown {
  const hor = (al_truthy(sb) ? xaAirOk(hmod) : xaAirOptHModOpts(hmod, noInlineP));
  if (al_truthy(xaAirErrP(hor))) {
    throw new Error(tail(hor));
  } else {
    const hmod1 = tail(hor);
    const vr1 = xaAirVerifyMod(hmod1);
    if ((head(vr1) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr1), ""));
    } else {
      const hlr = xaAirH2lMod(hmod1);
      if (al_truthy(xaAirErrP(hlr))) {
        throw new Error(tail(hlr));
      } else {
        const lor = (al_truthy(sb) ? hlr : xaAirOptLMod(tail(hlr)));
        if (al_truthy(xaAirErrP(lor))) {
          throw new Error(tail(lor));
        } else {
          const lmod = tail(lor);
          const vr2 = xaAirVerifyMod(lmod);
          if ((head(vr2) === null)) {
            throw new Error(xaAirDrvJoinErrs(nth(1n, vr2), ""));
          } else {
            return lmod;
          }
        }
      }
    }
  }
}

/** Optimize, lower, and verify an AIR-H module with inlining enabled. */
export function xaAirOptVerifyHmod(sb: unknown, hmod: unknown): unknown {
  return xaAirOptVerifyHmodOpts(sb, hmod, null);
}

/** Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent. */
export function xaStrLastByte(s: unknown, ch: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if (al_equal(al_at(s, i), ch)) {
    return i;
  } else {
    return xaStrLastByte(s, ch, (i - 1n));
  }
}

/** Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`. */
export function xaAirLamOwner(fname: unknown): unknown {
  const n = al_len(fname);
  if (((n > 10n) && al_equal(al_sub(fname, 0n, 10n), "__air_lam_"))) {
    const us = xaStrLastByte(fname, 95n, al_wrap((n - 1n)));
    if ((us > 10n)) {
      return al_sub(fname, 10n, us);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering. */
export function xaAirRegLiftedLamsPfxLoop(funcs: unknown, fnLblMap: unknown, objpfx: unknown, idx: unknown): unknown {
  if ((funcs === null)) {
    return fnLblMap;
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    if ((xaSbGet(fname, fnLblMap) === null)) {
      const owner = xaAirLamOwner(fname);
      const ohit = ((owner === null) ? null : xaSbGet(owner, fnLblMap));
      const ofid = (((!(ohit === null)) && pairp(tail(tail(tail(tail(ohit)))))) ? nth(3n, tail(ohit)) : null);
      const flbl = xaCat3(objpfx, "xfn_lam_", al_str(idx));
      const clbl = (
        (ofid === null)
          ? xaCat3(objpfx, "xclo_lam_t_", al_str(idx))
          : xaCat4(objpfx, "xclo_lam_f", al_str(ofid), ("_" + al_str(idx)))
      );
      const arity = xaListLen(xaAirFnParams(afn));
      return xaAirRegLiftedLamsPfxLoop(tail(funcs), xaSbPut(fname, [flbl, clbl, arity], fnLblMap), objpfx, (idx + 1n));
    } else {
      return xaAirRegLiftedLamsPfxLoop(tail(funcs), fnLblMap, objpfx, idx);
    }
  }
}

/** Register lifted AIR lambda labels with an empty object prefix. */
export function xaAirRegLiftedLamsLoop(funcs: unknown, fnLblMap: unknown, idx: unknown): unknown {
  return xaAirRegLiftedLamsPfxLoop(funcs, fnLblMap, "", idx);
}

/** Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions. */
export function xaAirEmitLamClosLoop(funcs: unknown, fnLblMap: unknown, topFn: unknown, funs: unknown, dacc: unknown): unknown {
  if ((funcs === null)) {
    return dacc;
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    if (((xaSbGet(fname, funs) === null) && (!(al_equal(fname, topFn))))) {
      const hit = xaSbGet(fname, fnLblMap);
      if ((hit === null)) {
        return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, dacc);
      } else {
        const spec = tail(hit);
        const flbl = nth(0n, spec);
        const clbl = nth(1n, spec);
        const arity = nth(2n, spec);
        return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, xaRtDataBclo(clbl, flbl, arity, dacc));
      }
    } else {
      return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, dacc);
    }
  }
}

/** Append static closure records for all lifted AIR lambdas onto `cmod`'s data section. */
export function xaAirEmitLamClos(funcs: unknown, fnLblMap: unknown, topFn: unknown, cmod: unknown): unknown {
  const dacc = xaAirEmitLamClosLoop(funcs, fnLblMap, topFn, xaCmodXcmfuns(cmod), xaCmodXcmdata(cmod));
  return xaCmodUpd(cmod, _data, dacc);
}

/** Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters. */
export function xaAirAttachProfFidOne(afn: unknown, funs: unknown, topFn: unknown): unknown {
  const fname = xaAirFnName(afn);
  const fhit = (al_equal(fname, topFn) ? null : xaSbGet(fname, funs));
  if ((fhit === null)) {
    return afn;
  } else {
    return xaAirMkFn(
      xaAirFnName(afn),
      xaAirFnParams(afn),
      xaAirFnRets(afn),
      xaAirFnEffects(afn),
      xaAirFnCaps(afn),
      xaAirFnBlocks(afn),
      xaAirFnValtbl(afn),
      xaAirFnValord(afn),
      xaAirFnBlkidx(afn),
      cons(["prof-fid", head(tail(fhit))], xaAirFnAttrs(afn))
    );
  }
}

/** Attach profiling function IDs across a list of AIR functions. */
export function xaAirAttachProfFidsLoop(funcs: unknown, funs: unknown, topFn: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return reverse(acc);
  } else {
    return xaAirAttachProfFidsLoop(tail(funcs), funs, topFn, cons(xaAirAttachProfFidOne(head(funcs), funs, topFn), acc));
  }
}

/** Pre-intern AIR module strings, symbols, bignums and quoted vectors (one quote per `vec` label) before workers fork. */
export function xaAirPreinternDataLoop(items: unknown, mod: unknown): unknown {
  if ((items === null)) {
    return mod;
  } else {
    const it = head(items);
    const kind = nth(1n, it);
    const payload = nth(2n, it);
    if ((al_equal(kind, "string") || (al_equal(kind, "bytes") && stringp(payload)))) {
      if ((al_len(payload) > 0n)) {
        return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternStr(payload, mod)));
      } else {
        return xaAirPreinternDataLoop(tail(items), mod);
      }
    } else if (al_equal(kind, "symbol")) {
      const low = stringDowncase(al_str(payload));
      if (al_equal(low, "t")) {
        return xaAirPreinternDataLoop(tail(items), mod);
      } else {
        return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternSym(low, mod)));
      }
    } else if (al_equal(kind, "bigint")) {
      const dec = (stringp(payload) ? payload : numberToString(payload));
      return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternBig(dec, mod)));
    } else {
      return xaAirPreinternDataLoop(tail(items), xaCmodPreregQuoteItem(it, mod));
    }
  }
}

/** Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`). */
/** @caps (!jit !io !try) */
export function xaEmitAirText(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown): unknown {
  const cmod = xaAirPrepCmod(forms, capsStr, shk, null, true, o2, null, null);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hmod = tail(lr);
    const vr = xaAirVerifyMod(hmod);
    if ((head(vr) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr), ""));
    } else {
      return xaAirPrintMod(hmod);
    }
  }
}

/** Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`). */
/** @caps (!jit !io !try) */
export function xaEmitAirLText(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown): unknown {
  const cmod = xaAirPrepCmod(forms, capsStr, shk, null, true, o2, null, null);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const lmod = xaAirOptVerifyHmod(xaCmodSandboxP(cmod), tail(lr));
    return xaAirPrintMod(lmod);
  }
}

/** Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text. */
export function xaAirH2lText(src: unknown): unknown {
  const pr = xaAirParseStr(src);
  if ((head(pr) === null)) {
    throw new Error(tail(pr));
  } else {
    const hmod = tail(pr);
    const vr1 = xaAirVerifyMod(hmod);
    if ((head(vr1) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr1), ""));
    } else {
      const lr = xaAirH2lMod(hmod);
      if (al_truthy(xaAirErrP(lr))) {
        throw new Error(tail(lr));
      } else {
        const lmod = tail(lr);
        const vr2 = xaAirVerifyMod(lmod);
        if ((head(vr2) === null)) {
          throw new Error(xaAirDrvJoinErrs(nth(1n, vr2), ""));
        } else {
          return xaAirPrintMod(lmod);
        }
      }
    }
  }
}

/** Convenience wrapper lowering raw Alien source text directly to textual AIR-H. */
export function xaAirLowerSrcHText(src: unknown): unknown {
  const r = xaAirLowerToText("src_mod", src);
  if (al_truthy(xaAirErrP(r))) {
    throw new Error(tail(r));
  } else {
    return tail(r);
  }
}

/** Convenience wrapper lowering raw Alien source text directly to textual AIR-L. */
export function xaAirLowerSrcLText(src: unknown): unknown {
  const r = xaAirLowerToLText("src_mod", src);
  if (al_truthy(xaAirErrP(r))) {
    throw new Error(tail(r));
  } else {
    return tail(r);
  }
}

/**
 * Walk newly prepended cmod .data entries (from cur down to stop-tail) and extract each emitted `xjtbl_*`
 * jump table as `(jtbl-lbl tgt1 tgt2 ...)` with deduplicated target labels in emission order.
 */
export function xaDumpAirMirExtractJtbls(cur: unknown, stopTail: unknown, tgts: unknown, tseen: unknown, acc: unknown): unknown {
  if (((cur === null) || al_eq(cur, stopTail))) {
    return acc;
  } else {
    const it = head(cur);
    const op = ((pairp(it) && numberp(head(it))) ? head(it) : -1n);
    if (((op === 47n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const tgt = nth(1n, it);
      if (tseen.has(tgt)) {
        return xaDumpAirMirExtractJtbls(tail(cur), stopTail, tgts, tseen, acc);
      } else {
        return xaDumpAirMirExtractJtbls(tail(cur), stopTail, cons(tgt, tgts), mapPut(tseen, tgt, true), acc);
      }
    } else if (((op === 0n) &&
      pairp(tail(it)) &&
      stringp(nth(1n, it)) &&
      al_truthy((() => {
        const s = nth(1n, it);
        return (al_bool((al_len(s) >= 6n)) && al_equal(al_sub(s, 0n, 6n), "xjtbl_"));
      })()))) {
      return xaDumpAirMirExtractJtbls(tail(cur), stopTail, null, new Map(), cons(cons(nth(1n, it), tgts), acc));
    } else {
      return xaDumpAirMirExtractJtbls(tail(cur), stopTail, null, new Map(), acc);
    }
  }
}

/** Serialize a list of escaped string labels as space-separated S-expression elements, closing with `)`. */
export function xaDumpAirMirJtblStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    return xaDumpAirMirJtblStrs(tail(xs), cons(xaIrSexpEsc(head(xs)), cons(" ", acc)));
  }
}

/** Serialize extracted jump-table entries `((jtbl-lbl tgt ...) ...)` for one MIR function entry. */
export function xaDumpAirMirJtblsSexpLoop(jtbls: unknown, acc: unknown): unknown {
  if ((jtbls === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    const jt = head(jtbls);
    const item = xaCat3("(", xaIrSexpEsc(head(jt)), xaDumpAirMirJtblStrs(tail(jt), null));
    return xaDumpAirMirJtblsSexpLoop(tail(jtbls), cons(item, ((tail(acc) === null) ? acc : cons(" ", acc))));
  }
}

/** Serialize a function's emitted jump-table target lists (`nil` when none) for `(xa-air-mir-dump ...)`. */
export function xaDumpAirMirJtblsSexp(jtbls: unknown): unknown {
  if ((jtbls === null)) {
    return "nil";
  } else {
    return xaDumpAirMirJtblsSexpLoop(jtbls, ["("]);
  }
}

/**
 * Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --file).
 * Format:
 *   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts> <jtbls>) ...))
 */
export function xaDumpAirMirFnsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    const afn = head(funcs);
    const oldData = xaCmodXcmdata(cmod);
    const res = xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, null, true);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const meta = nth(2n, payload);
      const nGcSlots = nth(1n, meta);
      const totBytes = nth(2n, meta);
      const noguardP = xaAirVHasAttrP(xaAirFnAttrs(afn), "noguard");
      const opt = xaPeepholeForMod(irList, newCmod);
      const ninsts = xaNormInsts(opt);
      const flbl = xaBeX64FnLbl(xaAirFnName(afn), fnLblMap);
      const jtbls = xaDumpAirMirExtractJtbls(xaCmodXcmdata(newCmod), oldData, null, new Map(), null);
      const entry = xaCat5(
        xaCat5("(", xaIrSexpEsc(flbl), " ", al_str(nGcSlots), " "),
        al_str(totBytes),
        (al_truthy(noguardP) ? " t\n" : " nil\n"),
        xaIrSexpList(ninsts),
        xaCat3(" ", xaDumpAirMirJtblsSexp(jtbls), ")\n")
      );
      return xaDumpAirMirFnsLoop(tail(funcs), fnLblMap, dataMap, newCmod, cons(entry, acc));
    }
  }
}

/**
 * Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
 * stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
 */
/** @caps (!jit !io !try) */
export function xaDumpAirMirSexpCore(forms: unknown, m4bP: unknown, o2: unknown): unknown {
  const cmod0 = (
    al_truthy(m4bP)
      ? xaAirPrepCmodOpts(forms, "all", true, null, true, o2, null, null, true)
      : xaAirPrepCmod(forms, "all", null, null, true, o2, null, null)
  );
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const sh = xaAirPrintMod(hmod);
  const sl = xaAirPrintMod(lmod);
  const smir = xaDumpAirMirFnsLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, cons("(\n", null));
  const modeStr = (al_truthy(m4bP) ? (al_truthy(o2) ? "\"air-m4b-o2\"" : "\"air-m4b\"") : (al_truthy(o2) ? "\"air-o2\"" : "\"air\""));
  return xaCat5(xaCat4("(xa-air-mir-dump ", modeStr, "\n", sh), "\n", sl, "\n", (smir + ")\n"));
}

/** Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`). */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirMirTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, null, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirMirO2To(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, null, true);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirM4bMirTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, true, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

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
  const hfuncs0 = xaAirModFuncs(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const code = xaAirLeanConcatRev(xaAirLeanCodeLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, null), null);
  const sets = xaAirLeanLabelSets(code, new Map(), new Map());
  const seed = xaAirLeanSeedExt(mapKeys(head(sets)), tail(sets), 71303168n, null);
  const rel = xaRelaxCodeChunk(code, 176n, 4194304n, seed);
  const tbl = nth(1n, rel);
  const __th_1 = null;
  const __th_2 = xaLeanCollectIrRaw(nth(2n, rel), 176n, 4194304n, tbl, __th_1);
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

/** Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`. */
export function xaAirCompileFnsTgtLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown, target: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, sst);
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithTgt(
      afn,
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(cmod) === null))),
      target
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const opt = xaPeepholeForMod(irList, newCmod);
      const nsst = xaStreamAddFnIr(opt, 4194304n, sst);
      return xaAirCompileFnsTgtLoop(tail(funcs), fnLblMap, dataMap, newCmod, fastRaP, nsst, target);
    }
  }
}

/** Sequentially compile AIR-L functions using the default x86-64 RA target. */
export function xaAirCompileFnsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown): unknown {
  return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64());
}

/** Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list. */
export function xaAirParCompileChunkLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, fastRaP: unknown, sst: unknown, sdefs: unknown, target: unknown): unknown {
  if ((funcs === null)) {
    return [mod, sst, sdefs];
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithTgt(
      afn,
      fnLblMap,
      dataMap,
      mod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(mod) === null))),
      target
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
      return xaAirParCompileChunkLoop(tail(funcs), fnLblMap, dataMap, xaParResetCode(newMod), fastRaP, nsst, nsdefs, target);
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
  const res = xaAirParCompileChunkLoop(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, xaStreamNew(0n, null), null, target);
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
    const tasks = xaAirSplitChunksRr(funcs, nworkers, id0, 10000000n, cmodw, fnLblMap, dataMap, fastRaP, null);
    const resVec = pmapVec(xaAirParCompileChunk, tasks);
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    return xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
  } else {
    return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0);
  }
}

/** Compile one native runtime routine on the live path, retaining any module data it emits. */
export function xaAirParRtCompileOne(form: unknown, targetS: unknown, sigs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, target: unknown): unknown {
  const afn = xaAirRtLowerRoutineSigs(form, targetS, sigs);
  const res = xaBeX64CompileFnWithTgt(
    afn,
    fnLblMap,
    dataMap,
    mod,
    null,
    al_bool((!(xaCmodSandboxP(mod) === null))),
    target
  );
  if (al_truthy(xaAirErrP(res))) {
    throw new Error(tail(res));
  } else {
    const payload = tail(res);
    const newMod = nth(1n, payload);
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
    const mpr = xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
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
    const afn1 = xaAirOptHFn(head(fns));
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
    if (al_truthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs))) {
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

/** Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElf(forms: unknown): unknown {
  const packed = xaCompileAirA64ToElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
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
  const __th_78 = xaRtDataQ("rt_nur_rsv_base", 0n, __th_77);
  return xaRtDataQ("rt_nur_rsv_end", 0n, __th_78);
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

/** Set up the native thread/heap and find xa-cli-main in the finished export table. */
export function xaAirM4bTrampStartPrefixIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("_start"),
    movRm(7n, 4n, 0n),
    leaRm(6n, 4n, 8n),
    movRipr("rt_cli_argc", 7n),
    movRipr("rt_cli_argv", 6n),
    movRr(2n, 7n),
    addRi(2n, 1n),
    shlRi(2n, 3n),
    addRr(2n, 6n),
    movRipr("rt_cli_envp", 2n),
    andRi(4n, -16n),
    movRi(15n, 1n),
    label(".Lm4b_pre_lp"),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(15n, 8n),
    jcc("ge", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_pre_dn"),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_sbworker"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_pre_gc"),
    movRi(0n, 1n),
    movRipr("rt_opt_sbworker", 0n),
    jmp(".Lm4b_pre_nx"),
    label(".Lm4b_pre_gc"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcsize"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_gcsz"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcthresh"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_gcsz"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcs"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_pre_nx"),
    label(".Lm4b_pre_gcsz"),
    addRi(15n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(15n, 8n),
    jcc("ge", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_pre_dn"),
    movRi(0n, 0n),
    movRi(1n, 0n),
    label(".Lm4b_num_lp"),
    movzxRx8(2n, 7n, 1n),
    cmpRi(2n, 0n),
    jcc("e", ".Lm4b_num_dn"),
    subRi(2n, 48n),
    cmpRi(2n, 0n),
    jcc("l", ".Lm4b_pre_nx"),
    cmpRi(2n, 9n),
    jcc("g", ".Lm4b_pre_nx"),
    imulRri(0n, 0n, 10n),
    addRr(0n, 2n),
    cmpRi(0n, 1073741824n),
    jcc("le", ".Lm4b_num_nx"),
    movRi(0n, 1073741824n),
    label(".Lm4b_num_nx"),
    addRi(1n, 1n),
    jmp(".Lm4b_num_lp"),
    label(".Lm4b_num_dn"),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_pre_nx"),
    cmpRi(0n, 65536n),
    jcc("ae", ".Lm4b_num_ok"),
    movRi(0n, 65536n),
    label(".Lm4b_num_ok"),
    addRi(0n, 4095n),
    andRi(0n, -4096n),
    movRipr("rt_semi_size", 0n),
    label(".Lm4b_pre_nx"),
    addRi(15n, 1n),
    jmp(".Lm4b_pre_lp"),
    label(".Lm4b_pre_dn"),
    movRi(7n, 0n),
    movRi(6n, 131072n),
    movRi(2n, 3n),
    movRi(10n, 34n),
    movRi(8n, -1n),
    movRi(9n, 0n),
    movRi(0n, 9n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_oom"),
    movRr(14n, 0n),
    movRi(7n, 4097n),
    movRr(6n, 14n),
    movRi(0n, 158n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("l", ".Lm4b_oom"),
    movGsr(0n, 14n),
    movRi(11n, 7n),
    movGsr(65480n, 11n),
    movRrip(3n, "rt_semi_size"),
    movRr(7n, 3n),
    call("rt_w1s_init_heap"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_oom"),
    movRr(2n, 0n),
    addRr(2n, 3n),
    movGsr(16n, 0n),
    movGsr(24n, 2n),
    movGsr(32n, 3n),
    movRr(12n, 0n),
    movRr(13n, 2n),
    movRr(0n, 4n),
    subRi(0n, 6291456n),
    movGsr(504n, 0n),
    leaRip(0n, "rt_str_empty"),
    addRi(0n, 2n),
    movRipr("rt_val_empty_str", 0n),
    movRi(5n, 0n),
    movRi(3n, 7n),
    movRi(14n, 7n),
    movRi(15n, 7n),
    call("rt_sigaction_ign_pipe"),
    call("rt_init_main_stk"),
    call("m4b_detect_cpu_features"),
    call("rt_cli_env_telemetry"),
    testRi(0n, 1n),
    jcc("e", ".Lm4b_env_nogc"),
    movRi(1n, 1n),
    movRipr("m4b_opt_gcstats", 1n),
    label(".Lm4b_env_nogc"),
    testRi(0n, 2n),
    jcc("e", ".Lm4b_env_noprof"),
    movRi(1n, 1n),
    movRipr("m4b_opt_profile", 1n),
    movRipr("m4b_opt_profjson", 1n),
    label(".Lm4b_env_noprof"),
    leaRip(7n, "m4b_str_t_raw"),
    movRi(6n, 1n),
    call("rt_intern_buf"),
    movRipr("rt_val_t", 0n),
    call("m4b_parse_cli_dashdash"),
    call("xa_init_program"),
    call("rt_freeze_const_globals"),
    movRrip(0n, "rt_opt_sbworker"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_chk_climain"),
    jmp("rt_sandbox_worker_main"),
    label(".Lm4b_chk_climain"),
    leaRip(7n, "xa_exports_table"),
    leaRip(6n, "m4b_cstr_xa_cli_main"),
    call("rt_find_export"),
    cmpRi(0n, 0n)
  );
}

/** Call the custom CLI and preserve its exit status, profiling and GC-stat epilogue. */
export function xaAirM4bTrampStartCustomIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    movRr(7n, 0n),
    movRi(6n, 0n),
    movRr(2n, 4n),
    call("rt_call_clo"),
    movRr(14n, 0n),
    movRrip(0n, "m4b_opt_profile"),
    movRrip(1n, "m4b_opt_profjson"),
    orRr(0n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_climain_gc"),
    movRr(7n, 1n),
    call("rt_print_profile"),
    label(".Lm4b_climain_gc"),
    movRrip(0n, "m4b_opt_gcstats"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_climain_exit"),
    call("m4b_print_gc_stats"),
    label(".Lm4b_climain_exit"),
    movRi(7n, 0n),
    testRi(14n, 7n),
    jcc("ne", ".Lm4b_do_exit"),
    movRr(7n, 14n),
    sarRi(7n, 3n),
    jmp(".Lm4b_do_exit")
  );
}

/** Validate generic runtime flags and dispatch --call, --jit-aln, the REPL or compile daemon. */
export function xaAirM4bTrampStartGenericIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label(".Lm4b_nocli"),
    call("rt_cli_validate_flags"),
    call("m4b_run_cli_call"),
    movRrip(0n, "m4b_opt_profile"),
    movRrip(1n, "m4b_opt_profjson"),
    orRr(0n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_nocli_gc"),
    movRr(7n, 1n),
    call("rt_print_profile"),
    label(".Lm4b_nocli_gc"),
    movRrip(0n, "m4b_opt_gcstats"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_exit0"),
    call("m4b_print_gc_stats")
  );
}

/** Terminate with the selected status, or report startup heap mapping failure. */
export function xaAirM4bTrampStartExitIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label(".Lm4b_exit0"),
    movRi(7n, 0n),
    label(".Lm4b_do_exit"),
    movRi(0n, 231n),
    syscall(),
    label(".Lm4b_oom"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_init_oom"),
    movRi(2n, 64n),
    movRi(0n, 1n),
    syscall(),
    movRi(7n, 1n),
    movRi(0n, 231n),
    syscall()
  );
}

/** Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser). */
export function xaAirM4bTrampCliHelpersIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("m4b_detect_cpu_features"),
    push(3n),
    movRi(0n, 0n),
    movRipr("rt_has_avx2_fma", 0n),
    movRipr("rt_has_sha_ni", 0n),
    cpuid(),
    movRr(8n, 0n),
    cmpRi(8n, 7n),
    jcc("b", ".Lm4b_cpu_done"),
    movRi(0n, 1n),
    cpuid(),
    movRr(9n, 1n),
    movRr(10n, 9n),
    andRi(10n, 402657280n),
    cmpRi(10n, 402657280n),
    jcc("ne", ".Lm4b_cpu_chk_shani"),
    xorRr(1n, 1n),
    xgetbv(),
    andRi(0n, 6n),
    cmpRi(0n, 6n),
    jcc("ne", ".Lm4b_cpu_chk_shani"),
    movRi(0n, 7n),
    xorRr(1n, 1n),
    cpuid(),
    testRi(3n, 32n),
    jcc("e", ".Lm4b_cpu_chk_shani"),
    movRi(0n, 1n),
    movRipr("rt_has_avx2_fma", 0n),
    label(".Lm4b_cpu_chk_shani"),
    movRr(10n, 9n),
    andRi(10n, 524800n),
    cmpRi(10n, 524800n),
    jcc("ne", ".Lm4b_cpu_done"),
    movRi(0n, 7n),
    xorRr(1n, 1n),
    cpuid(),
    testRi(3n, 536870912n),
    jcc("e", ".Lm4b_cpu_done"),
    movRrip(8n, "rt_cli_envp"),
    cmpRi(8n, 0n),
    jcc("e", ".Lm4b_cpu_set_shani"),
    label(".Lm4b_shani_env_lp"),
    movRm(9n, 8n, 0n),
    cmpRi(9n, 0n),
    jcc("e", ".Lm4b_cpu_set_shani"),
    addRi(8n, 8n),
    leaRip(10n, "m4b_env_no_shani"),
    movRi(11n, 16n),
    label(".Lm4b_shani_env_cmp"),
    cmpRi(11n, 0n),
    jcc("e", ".Lm4b_shani_env_hit"),
    movzxRm8(0n, 9n, 0n),
    movzxRm8(2n, 10n, 0n),
    cmpRr(0n, 2n),
    jcc("ne", ".Lm4b_shani_env_lp"),
    addRi(9n, 1n),
    addRi(10n, 1n),
    subRi(11n, 1n),
    jmp(".Lm4b_shani_env_cmp"),
    label(".Lm4b_shani_env_hit"),
    movzxRm8(0n, 9n, 0n),
    cmpRi(0n, 49n),
    jcc("ne", ".Lm4b_cpu_set_shani"),
    movzxRm8(0n, 9n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cpu_done"),
    label(".Lm4b_cpu_set_shani"),
    movRi(0n, 1n),
    movRipr("rt_has_sha_ni", 0n),
    label(".Lm4b_cpu_done"),
    pop(3n),
    ret(),
    label("m4b_cstr_eq"),
    movRi(2n, 0n),
    label(".Lm4b_ce_lp"),
    movzxRx8(0n, 7n, 2n),
    movzxRx8(1n, 6n, 2n),
    cmpRr(0n, 1n),
    jcc("ne", ".Lm4b_ce_no"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_ce_yes"),
    addRi(2n, 1n),
    jmp(".Lm4b_ce_lp"),
    label(".Lm4b_ce_yes"),
    movRi(0n, 1n),
    ret(),
    label(".Lm4b_ce_no"),
    movRi(0n, 0n),
    ret(),
    label("m4b_cstr_len"),
    movRi(0n, 0n),
    label(".Lm4b_cl_lp"),
    movzxRx8(1n, 7n, 0n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cl_dn"),
    addRi(0n, 1n),
    jmp(".Lm4b_cl_lp"),
    label(".Lm4b_cl_dn"),
    ret(),
    label("m4b_write_u64"),
    push(5n),
    movRr(5n, 4n),
    subRi(4n, 32n),
    movMr(5n, -32n, 7n),
    movRr(0n, 6n),
    movRr(8n, 5n),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_wu_lp"),
    subRi(8n, 1n),
    movRi(2n, 48n),
    movMr8(8n, 0n, 2n),
    jmp(".Lm4b_wu_wr"),
    label(".Lm4b_wu_lp"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_wu_wr"),
    movRi(2n, 0n),
    movRi(1n, 10n),
    divR(1n),
    addRi(2n, 48n),
    subRi(8n, 1n),
    movMr8(8n, 0n, 2n),
    jmp(".Lm4b_wu_lp"),
    label(".Lm4b_wu_wr"),
    movRm(7n, 5n, -32n),
    movRr(6n, 8n),
    movRr(2n, 5n),
    subRr(2n, 8n),
    call("rt_write_all"),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label("m4b_print_gc_stats"),
    push(5n),
    movRr(5n, 4n),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_pfx"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 144n),
    movRgs(0n, 152n),
    addRr(6n, 0n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_peak"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 168n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_alloc"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 160n),
    movRr(0n, 12n),
    movRgs(1n, 16n),
    subRr(0n, 1n),
    addRr(6n, 0n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_minor"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 144n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_major"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 152n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_wswept"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRrip(6n, "rt_weak_swept"),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_nl"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    pop(5n),
    ret(),
    label("m4b_parse_cli_dashdash"),
    push(5n),
    movRr(5n, 4n),
    pushI(1n),
    pushI(7n),
    subRi(4n, 16n),
    movRrip(8n, "rt_cli_argc"),
    movRrip(9n, "rt_cli_argv"),
    movRi(10n, 1n),
    label(".Lm4b_dd_find"),
    cmpRr(10n, 8n),
    jcc("ge", ".Lm4b_dd_dn"),
    movMr(5n, -24n, 10n),
    movRx64(7n, 9n, 10n),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    movRm(10n, 5n, -24n),
    movRrip(8n, "rt_cli_argc"),
    movRrip(9n, "rt_cli_argv"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_dd_build"),
    addRi(10n, 1n),
    jmp(".Lm4b_dd_find"),
    label(".Lm4b_dd_build"),
    addRi(10n, 1n),
    movMr(5n, -24n, 10n),
    subRi(8n, 1n),
    movMr(5n, -32n, 8n),
    movRi(0n, 7n),
    movMr(5n, -16n, 0n),
    label(".Lm4b_dd_lp"),
    movRm(1n, 5n, -32n),
    movRm(2n, 5n, -24n),
    cmpRr(1n, 2n),
    jcc("l", ".Lm4b_dd_st"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    movRm(1n, 5n, -32n),
    subRi(1n, 1n),
    movMr(5n, -32n, 1n),
    jmp(".Lm4b_dd_lp"),
    label(".Lm4b_dd_st"),
    movRm(0n, 5n, -16n),
    movRipr("rt_user_cli_list", 0n),
    label(".Lm4b_dd_dn"),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/** Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports. */
export function xaAirM4bTrampCliCallIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("m4b_run_cli_call"),
    push(5n),
    movRr(5n, 4n),
    pushI(3n),
    pushI(7n),
    pushI(7n),
    pushI(7n),
    subRi(4n, 48n),
    movRi(0n, 1n),
    movMr(5n, -40n, 0n),
    label(".Lm4b_cf_lp"),
    movRm(1n, 5n, -40n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_dn"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_call"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_arg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_call_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_arg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_arg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_intarg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_intarg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_intarg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_args"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    movMr(5n, -48n, 7n),
    call("m4b_cstr_len"),
    movRm(7n, 5n, -48n),
    movRr(6n, 0n),
    call("rt_cstr_to_num"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_args"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_args"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_bench"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    call("rt_b_parse_lisp"),
    movRr(7n, 0n),
    call("rt_cli_args_list"),
    movMr(5n, -24n, 0n),
    label(".Lm4b_cfa_lp"),
    movRm(0n, 5n, -24n),
    movRr(1n, 0n),
    andRi(1n, 7n),
    cmpRi(1n, 1n),
    jcc("ne", ".Lm4b_cf_nx"),
    movRm(7n, 0n, 7n),
    movRm(2n, 0n, 15n),
    movMr(5n, -24n, 2n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cfa_lp"),
    label(".Lm4b_cf_bench"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_bench"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_gcs"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    movRi(0n, 0n),
    movRi(1n, 0n),
    label(".Lm4b_bn_lp"),
    movzxRx8(2n, 7n, 1n),
    cmpRi(2n, 0n),
    jcc("e", ".Lm4b_bn_dn"),
    subRi(2n, 48n),
    cmpRi(2n, 0n),
    jcc("l", ".Lm4b_cf_bad"),
    cmpRi(2n, 9n),
    jcc("g", ".Lm4b_cf_bad"),
    imulRri(0n, 0n, 10n),
    addRr(0n, 2n),
    addRi(1n, 1n),
    cmpRi(1n, 18n),
    jcc("g", ".Lm4b_cf_bad"),
    jmp(".Lm4b_bn_lp"),
    label(".Lm4b_bn_dn"),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cf_bad"),
    movRipr("m4b_opt_bench", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_gcs"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcstats"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_raw"),
    movRi(0n, 1n),
    movRipr("m4b_opt_gcstats", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_raw"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_raw"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_skipgc"),
    movRi(0n, 1n),
    movRipr("m4b_opt_raw", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_skipgc"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_filearg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_do_filearg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_filearg2"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_alnfilearg"),
    label(".Lm4b_cf_do_filearg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_file_arg"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_alnfilearg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_alnfilearg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_alnmanifest"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_aln_file_arg"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_alnmanifest"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_alnmanifest"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_out"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_aln_manifest"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_out"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_out"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_outelf"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_out_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_outelf"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_outelf"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_outelfhex"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_outelf_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_outelfhex"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_outelfhex"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_jitaln"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_outelfhex_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_jitaln"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_jitaln"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_prof"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_jit_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_prof"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_profile"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_profj"),
    movRi(0n, 1n),
    movRipr("m4b_opt_profile", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_profj"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_profjson"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_fmtp"),
    movRi(0n, 1n),
    movRipr("m4b_opt_profile", 0n),
    movRipr("m4b_opt_profjson", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_fmtp"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_fmtprog"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_compd"),
    movRi(0n, 1n),
    movRipr("m4b_opt_fmtprog", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_compd"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_compd"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rinit"),
    movRi(0n, 1n),
    movRipr("m4b_opt_compd", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rinit"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rinit"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rstep"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rinit", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rstep"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rstep"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rreply"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rstep", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rreply"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rreply"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_tsep"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rreply", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_tsep"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_tsep"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_sfile"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_tsep", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_sfile"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_sfile"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_skgc2"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_sfile", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_skgc2"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcsize"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcthresh"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcs"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_nx"),
    label(".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    label(".Lm4b_cf_nx"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movMr(5n, -40n, 1n),
    jmp(".Lm4b_cf_lp"),
    label(".Lm4b_cf_dn"),
    movRm(7n, 5n, -16n),
    call("rt_b_reverse"),
    movRipr("rt_cli_call_args", 0n),
    movRrip(0n, "m4b_opt_compd"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_rc_chkrepl"),
    call("rt_cli_run_comp_daemon"),
    jmp(".Lm4b_rc_ret"),
    label(".Lm4b_rc_chkrepl"),
    movRrip(7n, "m4b_opt_rinit"),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_rc_chkjit"),
    movRrip(6n, "m4b_opt_rstep"),
    movRrip(2n, "m4b_opt_rreply"),
    movRrip(1n, "m4b_opt_tsep"),
    movRrip(8n, "m4b_opt_sfile"),
    movRrip(9n, "m4b_opt_raw"),
    call("rt_cli_run_repl"),
    jmp(".Lm4b_rc_ret"),
    label(".Lm4b_rc_chkjit"),
    movRrip(7n, "m4b_opt_jit_cstr"),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_rc_nojit"),
    call("rt_cli_aln_file_arg"),
    movRr(7n, 0n),
    movRrip(6n, "m4b_opt_call_cstr"),
    movRrip(2n, "rt_cli_call_args"),
    call("rt_w2s_jit_cli_exec"),
    movMr(5n, -32n, 0n),
    movRrip(6n, "m4b_opt_call_cstr"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_ret"),
    jmp(".Lm4b_rc_out"),
    label(".Lm4b_rc_nojit"),
    movRrip(6n, "m4b_opt_call_cstr"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_ret"),
    leaRip(7n, "xa_exports_table"),
    call("rt_find_export"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_rc_found"),
    leaRip(7n, "m4b_msg_bad_call"),
    addRi(7n, 2n),
    call("rt_fatal_str"),
    label(".Lm4b_rc_found"),
    movMr(5n, -64n, 0n),
    movRrip(1n, "m4b_opt_bench"),
    cmpRi(1n, 0n),
    jcc("g", ".Lm4b_rc_hi"),
    movRi(1n, 1n),
    label(".Lm4b_rc_hi"),
    movMr(5n, -48n, 1n),
    movMr(5n, -56n, 1n),
    movRrip(0n, "m4b_opt_bench"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_rc_blp"),
    movRi(0n, 228n),
    movRi(7n, 1n),
    leaRip(6n, "m4b_bench_ts0"),
    syscall(),
    label(".Lm4b_rc_blp"),
    movRm(7n, 5n, -64n),
    movRrip(6n, "rt_cli_call_args"),
    call("rt_apply_list"),
    movMr(5n, -32n, 0n),
    movRm(1n, 5n, -56n),
    subRi(1n, 1n),
    movMr(5n, -56n, 1n),
    cmpRi(1n, 0n),
    jcc("g", ".Lm4b_rc_blp"),
    movRrip(0n, "m4b_opt_bench"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_rc_out"),
    movRi(0n, 228n),
    movRi(7n, 1n),
    leaRip(6n, "m4b_bench_ts1"),
    syscall(),
    movRrip(0n, "m4b_bench_ts1"),
    movRrip(1n, "m4b_bench_ts0"),
    subRr(0n, 1n),
    movRi(2n, 1000000000n),
    imulRr(0n, 2n),
    leaRip(8n, "m4b_bench_ts1"),
    movRm(1n, 8n, 8n),
    addRr(0n, 1n),
    leaRip(8n, "m4b_bench_ts0"),
    movRm(1n, 8n, 8n),
    subRr(0n, 1n),
    movRm(1n, 5n, -48n),
    movRi(2n, 1000n),
    imulRr(1n, 2n),
    movRi(2n, 0n),
    divR(1n),
    movRi(1n, 1000n),
    movRi(2n, 0n),
    divR(1n),
    movMr(5n, -72n, 0n),
    movMr(5n, -80n, 2n),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_bench_pfx"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRm(6n, 5n, -72n),
    movRi(7n, 2n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_dot"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRm(6n, 5n, -80n),
    movRi(7n, 2n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_nl"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    label(".Lm4b_rc_out"),
    movRm(7n, 5n, -32n),
    movRrip(6n, "m4b_opt_fmtprog"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_raw"),
    movRi(6n, 2n),
    jmp(".Lm4b_rc_emit"),
    label(".Lm4b_rc_raw"),
    movRrip(6n, "m4b_opt_raw"),
    label(".Lm4b_rc_emit"),
    movRrip(2n, "m4b_opt_out_cstr"),
    movRrip(1n, "m4b_opt_outelf_cstr"),
    movRrip(8n, "m4b_opt_outelfhex_cstr"),
    call("rt_cli_emit_result"),
    call("rt_w2s_jit_cli_cleanup"),
    label(".Lm4b_rc_ret"),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label(".Lm4b_cf_bad"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_bad_cli"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRi(0n, 231n),
    syscall()
  );
}

/** Emit M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` with optional tc-r15 2-root GC mode. */
export function xaAirM4bTrampCloIrOpts(acc: unknown, tcR15P: unknown): unknown {
  const acc1 = (
    al_truthy(tcR15P)
      ? xaAsm(
        acc,
        label("rt_gc_entry"),
        push(5n),
        movRr(5n, 4n),
        pushI(2n),
        push(3n),
        push(14n),
        call("rt_gc_run"),
        pop(14n),
        pop(3n),
        movRr(4n, 5n),
        pop(5n),
        ret()
      )
      : xaAsm(
        acc,
        label("rt_gc_entry"),
        push(5n),
        movRr(5n, 4n),
        pushI(3n),
        push(3n),
        push(14n),
        push(15n),
        call("rt_gc_run"),
        pop(15n),
        pop(14n),
        pop(3n),
        movRr(4n, 5n),
        pop(5n),
        ret()
      )
  );
  return xaAsm(
    acc1,
    label("rt_call_clo"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", "rt_err_notfn"),
    movRr(10n, 7n),
    movRm(11n, 10n, 4n),
    movRm(0n, 10n, 12n),
    cmpRi(0n, -1n),
    jcc("ne", ".Lm4b_cclo_chk"),
    movRr(7n, 6n),
    movRr(6n, 2n),
    jmpR(11n),
    label(".Lm4b_cclo_chk"),
    cmpRr(0n, 6n),
    jcc("ne", "rt_err_arity_clo"),
    label(".Lm4b_cclo_unpack"),
    cmpRi(6n, 6n),
    jcc("le", ".Lm4b_cclo_regs"),
    movRgs(8n, 0n),
    addRi(8n, 512n),
    movRr(1n, 6n),
    subRi(1n, 6n),
    cmpRi(1n, 1024n),
    jcc("a", "rt_err_arity"),
    movGsr(200n, 1n),
    movRi(9n, 0n),
    label(".Lm4b_cclo_xlp"),
    cmpRr(9n, 1n),
    jcc("ae", ".Lm4b_cclo_regs"),
    movRr(0n, 9n),
    addRi(0n, 6n),
    movRx64(7n, 2n, 0n),
    movXr64(8n, 9n, 7n),
    addRi(9n, 1n),
    jmp(".Lm4b_cclo_xlp"),
    label(".Lm4b_cclo_regs"),
    movRr(0n, 2n),
    cmpRi(6n, 1n),
    jcc("l", ".Lm4b_cclo_go"),
    movRm(7n, 0n, 0n),
    cmpRi(6n, 2n),
    jcc("l", ".Lm4b_cclo_go"),
    movRr(1n, 6n),
    movRm(6n, 0n, 8n),
    cmpRi(1n, 3n),
    jcc("l", ".Lm4b_cclo_go"),
    movRm(2n, 0n, 16n),
    cmpRi(1n, 4n),
    jcc("l", ".Lm4b_cclo_go"),
    cmpRi(1n, 5n),
    jcc("l", ".Lm4b_cclo_4"),
    movRm(8n, 0n, 32n),
    cmpRi(1n, 6n),
    jcc("l", ".Lm4b_cclo_4"),
    movRm(9n, 0n, 40n),
    label(".Lm4b_cclo_4"),
    movRm(1n, 0n, 24n),
    label(".Lm4b_cclo_go"),
    jmpR(11n),
    xaAirRtEmitTailGuardX64Onto,
    label("rt_call_clo_vec"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", "rt_err_notfn"),
    movRr(0n, 6n),
    andRi(0n, 7n),
    cmpRi(0n, 5n),
    jcc("ne", "rt_err_type"),
    movRm(0n, 6n, -5n),
    andRi(0n, 248n),
    cmpRi(0n, 104n),
    jcc("ne", "rt_err_type"),
    movRr(10n, 7n),
    movRm(11n, 10n, 4n),
    movRm(0n, 10n, 12n),
    movRm(2n, 6n, 3n),
    leaRm(6n, 6n, 11n),
    cmpRi(0n, -1n),
    jcc("e", ".Lm4b_ccv_var"),
    cmpRr(0n, 2n),
    jcc("ne", ".Lm4b_ccv_arerr"),
    movRr(0n, 6n),
    movRr(6n, 2n),
    movRr(2n, 0n),
    jmp(".Lm4b_cclo_unpack"),
    label(".Lm4b_ccv_arerr"),
    movRr(6n, 2n),
    jmp("rt_err_arity_clo"),
    label(".Lm4b_ccv_var"),
    cmpRi(2n, 1030n),
    jcc("a", "rt_prim_oob"),
    movRr(0n, 2n),
    shlRi(0n, 3n),
    addRi(0n, 32n),
    movRgs(8n, 504n),
    cmpRi(8n, 0n),
    jcc("e", ".Lm4b_ccv_stk"),
    addRr(8n, 0n),
    cmpRr(4n, 8n),
    jcc("be", "rt_sb_stack_err"),
    label(".Lm4b_ccv_stk"),
    push(5n),
    movRr(5n, 4n),
    movRr(1n, 2n),
    orRi(1n, 1n),
    push(1n),
    movRr(0n, 1n),
    shlRi(0n, 3n),
    subRr(4n, 0n),
    movRi(0n, 7n),
    movMr(5n, -16n, 0n),
    movRi(8n, 0n),
    label(".Lm4b_ccv_cp"),
    cmpRr(8n, 2n),
    jcc("ae", ".Lm4b_ccv_call"),
    movRx64(0n, 6n, 8n),
    movXr64(4n, 8n, 0n),
    addRi(8n, 1n),
    jmp(".Lm4b_ccv_cp"),
    label(".Lm4b_ccv_call"),
    movRr(7n, 2n),
    movRr(6n, 4n),
    callR(11n),
    movRgs(11n, 224n),
    cmpRr(11n, 4n),
    jcc("ne", ".Lm4b_ccv_nomv"),
    leaRm(11n, 5n, 16n),
    movGsr(224n, 11n),
    label(".Lm4b_ccv_nomv"),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/** Emit default SysV M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` trampolines. */
export function xaAirM4bTrampCloIr(acc: unknown): unknown {
  return xaAirM4bTrampCloIrOpts(acc, null);
}

/** Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`. */
export function xaAirM4bTrampTryUnwindIr(acc: unknown): unknown {
  return xaAirM4bTrampTryUnwindIrOpts(acc, null);
}

/** Argument-order adapter of xa-air-m4b-tramp-try-unwind-ir-opts for `->>` pipelines. */
export function xaAirM4bTrampTryUnwindIrOptsAcc(ffiP: unknown, acc: unknown): unknown {
  return xaAirM4bTrampTryUnwindIrOpts(acc, ffiP);
}

/**
 * Emit the M4b unwind and try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
 * (ffi-cleanup-top) at try entry and, when the try catches a trap, unwinds the c-str buffers marshaled inside the
 * thunk back to that saved top (static builds never marshal C strings and keep the plain trampoline).
 */
export function xaAirM4bTrampTryUnwindIrOpts(acc: unknown, ffiP: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaAirM4bTrampTryIrA(__th_1);
  const __th_3 = xaAirM4bTrampTryFfiSave(ffiP, __th_2);
  const __th_4 = xaAirM4bTrampTryIrB(__th_3);
  const __th_5 = xaAirM4bTrampTryFfiUnwind(ffiP, __th_4);
  return xaAirM4bTrampTryIrC(__th_5);
}

/**
 * Try trampoline segment A: rt_catch_barrier, rt_bad_ret, rt_unwind_return, and rt_b_xa_try entry through the
 * TC state saves into its frame.
 */
export function xaAirM4bTrampTryIrA(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_catch_barrier"),
    push(0n),
    push(1n),
    push(2n),
    movRgs(1n, 208n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cb_zero"),
    leaRm(2n, 1n, 32n),
    movRgs(0n, 0n),
    addRi(0n, 63392n),
    cmpRr(2n, 0n),
    jcc("ne", ".Lm4b_cb_nj"),
    movRgs(2n, 0n),
    addRi(2n, 66624n),
    jmp(".Lm4b_cb_push"),
    label(".Lm4b_cb_nj"),
    cmpRr(2n, 0n),
    jcc("b", ".Lm4b_cb_push"),
    movRgs(0n, 0n),
    addRi(0n, 69632n),
    cmpRr(2n, 0n),
    jcc("ae", "rt_err_catch_depth"),
    jmp(".Lm4b_cb_push"),
    label(".Lm4b_cb_zero"),
    movRgs(2n, 0n),
    addRi(2n, 8704n),
    label(".Lm4b_cb_push"),
    movMr(2n, 0n, 1n),
    movMr(2n, 8n, 5n),
    leaRm(0n, 4n, 32n),
    movMr(2n, 16n, 0n),
    leaRip(0n, "rt_bad_ret"),
    movMr(2n, 24n, 0n),
    movGsr(208n, 2n),
    pop(2n),
    pop(1n),
    pop(0n),
    ret(),
    label("rt_bad_ret"),
    leaRip(7n, "m4b_msg_bad_ret"),
    addRi(7n, 2n),
    jmp("rt_fatal_str"),
    label("rt_unwind_return"),
    movRgs(9n, 208n),
    cmpRi(9n, 0n),
    jcc("e", "rt_bad_ret"),
    movRgs(0n, 65496n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_ur_noar"),
    push(7n),
    push(9n),
    movRr(10n, 4n),
    andRi(4n, -16n),
    push(10n),
    subRi(4n, 8n),
    movRm(7n, 9n, 8n),
    movRr(6n, 9n),
    call("rt_arena_unwind_to"),
    addRi(4n, 8n),
    pop(10n),
    movRr(4n, 10n),
    pop(9n),
    pop(7n),
    label(".Lm4b_ur_noar"),
    movRm(10n, 9n, 0n),
    movGsr(208n, 10n),
    movRm(5n, 9n, 8n),
    movRm(4n, 9n, 16n),
    movRi(11n, 0n),
    movGsr(224n, 11n),
    movRm(11n, 9n, 24n),
    movRr(0n, 7n),
    jmpR(11n),
    label("rt_b_xa_try"),
    movRgs(0n, 320n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_try_mok"),
    cmpRi(0n, 3n),
    jcc("ne", ".Lm4b_try_nested"),
    label(".Lm4b_try_mok"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", ".Lm4b_try_notfn"),
    movRgs(0n, 504n),
    cmpRr(4n, 0n),
    jcc("be", "rt_sb_stack_err"),
    push(5n),
    movRr(5n, 4n),
    pushI(5n),
    push(3n),
    push(14n),
    push(15n),
    push(7n),
    pushI(7n),
    subRi(4n, 176n),
    movRgs(8n, 320n),
    movMr(5n, -56n, 8n),
    movRgs(8n, 344n),
    movMr(5n, -64n, 8n),
    movRgs(8n, 352n),
    movMr(5n, -72n, 8n),
    movRgs(8n, 360n),
    movMr(5n, -80n, 8n),
    movRgs(8n, 376n),
    movMr(5n, -88n, 8n),
    movRgs(8n, 384n),
    movMr(5n, -96n, 8n),
    movRgs(8n, 392n),
    movMr(5n, -104n, 8n),
    movRgs(8n, 208n),
    movMr(5n, -112n, 8n),
    movRgs(8n, 224n),
    movMr(5n, -120n, 8n),
    movRgs(8n, 504n),
    movMr(5n, -128n, 8n),
    movRgs(8n, 65496n),
    movMr(5n, -136n, 8n),
    movRgs(8n, 496n),
    movMr(5n, -144n, 8n),
    movRgs(8n, 63400n),
    movMr(5n, -152n, 8n),
    movRgs(8n, 65528n),
    movMr(5n, -160n, 8n),
    movRgs(8n, 69696n),
    movMr(5n, -168n, 8n),
    movRgs(8n, 63408n),
    movMr(5n, -176n, 8n),
    movRgs(8n, 69656n),
    movMr(5n, -184n, 8n),
    movRgs(8n, 69664n),
    movMr(5n, -192n, 8n),
    movRgs(8n, 69672n),
    movMr(5n, -200n, 8n),
    movRgs(8n, 69680n),
    movMr(5n, -208n, 8n),
    movRgs(8n, 69688n),
    movMr(5n, -216n, 8n)
  );
}

/** Save TC[70064] (ffi-cleanup-top) into the free try-frame slot [rbp-224] when ffi-p. */
export function xaAirM4bTrampTryFfiSave(ffiP: unknown, acc: unknown): unknown {
  if (al_truthy(ffiP)) {
    return xaAsm(acc, movRgs(8n, 70064n), movMr(5n, -224n, 8n));
  } else {
    return acc;
  }
}

/**
 * Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
 * rt_try_catch TC restore.
 */
export function xaAirM4bTrampTryIrB(acc: unknown): unknown {
  return xaAsm(
    acc,
    call("rt_catch_barrier"),
    movGsr(344n, 5n),
    movGsr(352n, 4n),
    leaRip(0n, "rt_try_catch"),
    movGsr(360n, 0n),
    movGsr(376n, 3n),
    movGsr(384n, 14n),
    movGsr(392n, 15n),
    movRi(0n, 0n),
    movGsr(69656n, 0n),
    movGsr(69664n, 0n),
    movGsr(69672n, 0n),
    movGsr(69680n, 0n),
    movGsr(69688n, 0n),
    movGsr(69696n, 0n),
    movRgs(0n, 400n),
    movGsr(63408n, 0n),
    movRr(0n, 4n),
    subRi(0n, 1048576n),
    cmpRr(0n, 4n),
    jcc("b", ".Lm4b_try_nw"),
    movRi(0n, 0n),
    label(".Lm4b_try_nw"),
    movRgs(1n, 504n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_try_fok"),
    cmpRr(0n, 1n),
    jcc("ae", ".Lm4b_try_fok"),
    movRr(0n, 1n),
    label(".Lm4b_try_fok"),
    movGsr(504n, 0n),
    movRi(0n, 3n),
    movGsr(320n, 0n),
    movRm(7n, 5n, -40n),
    movRi(6n, 0n),
    movRr(2n, 4n),
    call("rt_call_clo"),
    movMr(5n, -40n, 0n),
    movRm(8n, 5n, -56n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -64n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -72n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -80n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -88n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -96n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -104n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -112n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(63400n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(65528n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(69696n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(63408n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(69656n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(69664n, 8n),
    movRm(8n, 5n, -200n),
    movGsr(69672n, 8n),
    movRm(8n, 5n, -208n),
    movGsr(69680n, 8n),
    movRm(8n, 5n, -216n),
    movGsr(69688n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    leaRip(7n, "m4b_str_ok_raw"),
    movRi(6n, 2n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    jmp(".Lm4b_try_mkvec"),
    label("rt_try_catch"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movMr(5n, -40n, 0n),
    movRm(8n, 5n, -56n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -64n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -72n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -80n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -88n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -96n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -104n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -112n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(63400n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(65528n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(69696n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(63408n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(69656n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(69664n, 8n),
    movRm(8n, 5n, -200n),
    movGsr(69672n, 8n),
    movRm(8n, 5n, -208n),
    movGsr(69680n, 8n),
    movRm(8n, 5n, -216n),
    movGsr(69688n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n)
  );
}

/** On a caught trap, unwind the c-str cleanup list back to the top saved at try entry when ffi-p. */
export function xaAirM4bTrampTryFfiUnwind(ffiP: unknown, acc: unknown): unknown {
  if (al_truthy(ffiP)) {
    return xaAsm(
      acc,
      movRgs(0n, 70064n),
      movRm(7n, 5n, -224n),
      cmpRr(0n, 7n),
      jcc("e", ".Lm4b_try_noffi"),
      call("rt_ffi_cleanup_unwind"),
      label(".Lm4b_try_noffi")
    );
  } else {
    return acc;
  }
}

/** Try trampoline segment C: arena unwind, result vector build, epilogue, and the error entry stubs. */
export function xaAirM4bTrampTryIrC(acc: unknown): unknown {
  return xaAsm(
    acc,
    movRgs(0n, 65496n),
    movRm(1n, 5n, -136n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_try_noar"),
    movRr(7n, 5n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to"),
    label(".Lm4b_try_noar"),
    leaRip(7n, "m4b_str_err_raw"),
    movRi(6n, 3n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    label(".Lm4b_try_mkvec"),
    movRi(7n, 2n),
    leaRm(6n, 5n, -48n),
    call("rt_b_vec"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label(".Lm4b_try_notfn"),
    leaRip(7n, "m4b_msg_bad_try"),
    addRi(7n, 2n),
    jmp("rt_fatal_str"),
    label(".Lm4b_try_nested"),
    leaRip(7n, "m4b_msg_sb_try"),
    addRi(7n, 2n),
    jmp("rt_fatal_str")
  );
}

/** Drop the first n elements of list xs (tail-recursive). */
export function xaAirM4bDropN(n: unknown, xs: unknown): unknown {
  if (((n <= 0n) || (xs === null))) {
    return xs;
  } else {
    return xaAirM4bDropN((n - 1n), tail(xs));
  }
}

/**
 * Patch forward numeric M4b try/unwind IR for tc-r15: push 15 (18 15) becomes push-i 7 (20 7); r15 save/reload is dropped.
 * The 14-instruction realigned arena-unwind call of rt_unwind_return (push rdi; push r9; ...; pop rdi) becomes a call
 * to rt_m4b_ur_arena_r15, an rbp-framed helper whose Win64 SEH record can describe its dynamic stack alignment.
 */
export function xaAirM4bPatchR15TryLoop(ir: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else {
    const ins = head(ir);
    if (al_equal(ins, [18n, 15n])) {
      return xaAirM4bPatchR15TryLoop(tail(ir), cons([20n, 7n], acc));
    } else if ((al_equal(ins, [18n, 7n]) &&
      pairp(tail(ir)) &&
      al_equal(head(tail(ir)), [18n, 9n]) &&
      al_equal(nth(8n, ir), [9n, "rt_arena_unwind_to"]) &&
      al_equal(nth(13n, ir), [19n, 7n]))) {
      return xaAirM4bPatchR15TryLoop(xaAirM4bDropN(14n, ir), cons([9n, "rt_m4b_ur_arena_r15"], acc));
    } else if ((al_equal(ins, [71n, 392n, 15n]) || al_equal(ins, [2n, 15n, 5n, -32n]))) {
      return xaAirM4bPatchR15TryLoop(tail(ir), acc);
    } else {
      return xaAirM4bPatchR15TryLoop(tail(ir), cons(ins, acc));
    }
  }
}

/**
 * Emit M4b try/unwind trampolines with optional tc-r15 2-root mode (preserving exact stack frame offsets); ffi-p
 * selects the try trampoline that also unwinds c-str FFI buffers (see xa-air-m4b-tramp-try-unwind-ir-opts).
 */
export function xaAirM4bTrampTryUnwindIrTd(acc: unknown, tcR15P: unknown, ffiP: unknown): unknown {
  if (al_truthy(tcR15P)) {
    return xaAsm(
      xaRevPrepend(xaAirM4bPatchR15TryLoop(reverse(xaAirM4bTrampTryUnwindIrOpts(null, ffiP)), null), acc),
      label("rt_m4b_ur_arena_r15"),
      push(5n),
      movRr(5n, 4n),
      push(7n),
      push(9n),
      andRi(4n, -16n),
      movRm(7n, 9n, 8n),
      movRr(6n, 9n),
      call("rt_arena_unwind_to"),
      leaRm(4n, 5n, -16n),
      pop(9n),
      pop(7n),
      pop(5n),
      ret()
    );
  } else {
    return xaAirM4bTrampTryUnwindIrOpts(acc, ffiP);
  }
}

/**
 * Emit M4b concurrency and sandbox trampolines for target flags: x86-64 Android (android-p, tc-r15) gets a raw-mode
 * `rt_jit_invoke_tramp` that tail-jumps to the entry with its arguments unpacked (the actor error hook runs through
 * it, so a trapping actor unwinds to its catch point instead of exiting the process) and returns nil for every
 * sandboxed (!jit) mode; Win64 and SysV keep xa-air-m4b-tramp-par-sb-ir-opts.
 */
export function xaAirM4bTrampParSbIrTd(acc: unknown, tcR15P: unknown, androidP: unknown): unknown {
  if ((al_truthy(tcR15P) && al_truthy(androidP))) {
    return xaAsm(
      acc,
      label("rt_clone_thread"),
      movRi(0n, -38n),
      ret(),
      label("rt_sb_longjmp"),
      movRr(0n, 7n),
      movRgs(5n, 344n),
      movRgs(4n, 352n),
      movRgs(3n, 376n),
      movRgs(14n, 384n),
      movRgs(11n, 360n),
      jmpR(11n),
      label("rt_jit_invoke_tramp"),
      cmpRi(1n, 0n),
      jcc("ne", ".Lm4b_jit_r15_deny"),
      movRi(0n, 0n),
      movGsr(200n, 0n),
      movRr(11n, 7n),
      jmp(".Lm4b_cclo_unpack"),
      label(".Lm4b_jit_r15_deny"),
      movRi(0n, 7n),
      ret()
    );
  } else {
    return xaAirM4bTrampParSbIrOpts(acc, tcR15P);
  }
}

/** Emit M4b concurrency and sandbox trampolines with optional tc-r15 mode (no Linux syscall/arch_prctl or r15 clobber). */
export function xaAirM4bTrampParSbIrOpts(acc: unknown, tcR15P: unknown): unknown {
  if (al_truthy(tcR15P)) {
    return xaAsm(
      acc,
      label("rt_clone_thread"),
      movRi(0n, -38n),
      ret(),
      label("rt_sb_longjmp"),
      movRr(0n, 7n),
      movRgs(5n, 344n),
      movRgs(4n, 352n),
      movRgs(3n, 376n),
      movRgs(14n, 384n),
      movRgs(11n, 360n),
      jmpR(11n),
      label("rt_jit_invoke_tramp"),
      movRi(0n, 7n),
      ret()
    );
  } else {
    return xaAirM4bTrampParSbIr(acc);
  }
}

/** Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`. */
export function xaAirM4bTrampParSbIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_clone_thread"),
    andRi(2n, -16n),
    subRi(2n, 32n),
    movMr(2n, 0n, 7n),
    movMr(2n, 8n, 6n),
    movMr(2n, 16n, 1n),
    movRi(0n, 0n),
    movMr(2n, 24n, 0n),
    movRi(7n, 331520n),
    movRr(6n, 2n),
    movRi(2n, 0n),
    movRi(10n, 0n),
    movRi(8n, 0n),
    movRi(0n, 56n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_ct_parent"),
    movRm(14n, 4n, 0n),
    movRm(15n, 4n, 8n),
    movRm(3n, 4n, 16n),
    addRi(4n, 32n),
    movRi(7n, 4097n),
    movRr(6n, 3n),
    movRi(0n, 158n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("l", ".Lm4b_ct_fail"),
    movGsr(0n, 3n),
    movRi(5n, 0n),
    movRgs(12n, 16n),
    movRgs(13n, 24n),
    movRgs(0n, 504n),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_ct_slok"),
    movRr(0n, 4n),
    subRi(0n, 262144n),
    movGsr(504n, 0n),
    label(".Lm4b_ct_slok"),
    movRr(0n, 14n),
    movRr(7n, 15n),
    movRi(3n, 7n),
    movRi(14n, 7n),
    movRi(15n, 7n),
    callR(0n),
    xorRr(7n, 7n),
    movRi(0n, 60n),
    syscall(),
    label(".Lm4b_ct_fail"),
    movRi(7n, 1n),
    movRi(0n, 60n),
    syscall(),
    label(".Lm4b_ct_parent"),
    ret(),
    label("rt_sb_longjmp"),
    movRr(0n, 7n),
    movRgs(5n, 344n),
    movRgs(4n, 352n),
    movRgs(3n, 376n),
    movRgs(14n, 384n),
    movRgs(15n, 392n),
    movRgs(11n, 360n),
    jmpR(11n),
    label("rt_jit_invoke_tramp"),
    movRgs(10n, 512n),
    movRi(0n, 0n),
    movGsr(200n, 0n),
    cmpRi(1n, 0n),
    jcc("ne", ".Lm4b_jit_sb"),
    movRr(11n, 7n),
    jmp(".Lm4b_cclo_unpack"),
    label(".Lm4b_jit_sb"),
    movRgs(0n, 504n),
    cmpRr(4n, 0n),
    jcc("be", "rt_sb_stack_err"),
    push(5n),
    movRr(5n, 4n),
    pushI(5n),
    push(3n),
    push(14n),
    push(15n),
    pushI(7n),
    pushI(7n),
    subRi(4n, 192n),
    movMr(5n, -56n, 7n),
    movMr(5n, -64n, 6n),
    movMr(5n, -72n, 2n),
    movMr(5n, -80n, 1n),
    movMr(5n, -88n, 8n),
    movMr(5n, -96n, 9n),
    movMr(5n, -104n, 10n),
    movRgs(11n, 320n),
    movMr(5n, -112n, 11n),
    movRgs(11n, 344n),
    movMr(5n, -120n, 11n),
    movRgs(11n, 352n),
    movMr(5n, -128n, 11n),
    movRgs(11n, 360n),
    movMr(5n, -136n, 11n),
    movRgs(11n, 376n),
    movMr(5n, -144n, 11n),
    movRgs(11n, 384n),
    movMr(5n, -152n, 11n),
    movRgs(11n, 392n),
    movMr(5n, -160n, 11n),
    movRgs(11n, 208n),
    movMr(5n, -168n, 11n),
    movRgs(11n, 224n),
    movMr(5n, -176n, 11n),
    movRgs(11n, 496n),
    movMr(5n, -184n, 11n),
    movRgs(11n, 504n),
    movMr(5n, -192n, 11n),
    movRgs(11n, 65496n),
    movMr(5n, -200n, 11n),
    movRgs(11n, 408n),
    movMr(5n, -208n, 11n),
    movRgs(11n, 416n),
    movMr(5n, -216n, 11n),
    movRgs(11n, 424n),
    movMr(5n, -224n, 11n),
    movRgs(11n, 368n),
    movMr(5n, -232n, 11n),
    call("rt_catch_barrier"),
    movGsr(344n, 5n),
    movGsr(352n, 4n),
    leaRip(0n, "rt_sb_catch"),
    movGsr(360n, 0n),
    movGsr(376n, 3n),
    movGsr(384n, 14n),
    movGsr(392n, 15n),
    movRm(0n, 5n, -88n),
    movGsr(328n, 0n),
    movRm(0n, 5n, -96n),
    movGsr(336n, 0n),
    movRm(0n, 5n, -104n),
    movGsr(496n, 0n),
    movRm(0n, 5n, -80n),
    movGsr(320n, 0n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jit_stk"),
    movGsr(408n, 12n),
    movGsr(368n, 13n),
    movRi(0n, 0n),
    movGsr(416n, 0n),
    movGsr(424n, 0n),
    movRr(0n, 12n),
    movRm(1n, 5n, -96n),
    addRr(0n, 1n),
    jcc("b", ".Lm4b_jit_stk"),
    cmpRr(0n, 13n),
    jcc("ae", ".Lm4b_jit_stk"),
    movRr(13n, 0n),
    label(".Lm4b_jit_stk"),
    movRgs(0n, 65472n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jit_hstk"),
    movGsr(504n, 0n),
    addRi(0n, 16646128n),
    movRr(4n, 0n),
    jmp(".Lm4b_jit_invoke"),
    label(".Lm4b_jit_hstk"),
    movRr(0n, 4n),
    movRi(1n, 1048576n),
    cmpRr(0n, 1n),
    jcc("ae", ".Lm4b_jit_sub"),
    movRi(0n, 0n),
    jmp(".Lm4b_jit_max"),
    label(".Lm4b_jit_sub"),
    subRr(0n, 1n),
    label(".Lm4b_jit_max"),
    movRgs(1n, 504n),
    cmpRr(1n, 0n),
    jcc("ae", ".Lm4b_jit_invoke"),
    movGsr(504n, 0n),
    label(".Lm4b_jit_invoke"),
    movRm(11n, 5n, -56n),
    movRm(6n, 5n, -64n),
    movRm(2n, 5n, -72n),
    call(".Lm4b_cclo_unpack"),
    movRgs(4n, 352n),
    movMr(5n, -40n, 0n),
    movRm(0n, 5n, -80n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jit_rst"),
    movRgs(0n, 368n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jit_rst"),
    movRr(13n, 0n),
    label(".Lm4b_jit_rst"),
    movRm(8n, 5n, -112n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -136n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -232n),
    movGsr(368n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    movRgs(0n, 65496n),
    movRm(1n, 5n, -200n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_jit_noar"),
    movRm(7n, 5n, -200n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to_depth"),
    label(".Lm4b_jit_noar"),
    leaRip(7n, "m4b_str_ok_raw"),
    movRi(6n, 2n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    jmp(".Lm4b_jit_mkvec"),
    label("rt_sb_catch"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movMr(5n, -40n, 0n),
    movRm(0n, 5n, -80n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jcat_rst"),
    movRgs(0n, 368n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jcat_rst"),
    movRr(13n, 0n),
    label(".Lm4b_jcat_rst"),
    movRm(8n, 5n, -112n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -136n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -232n),
    movGsr(368n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    movRgs(0n, 65496n),
    movRm(1n, 5n, -200n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_jcat_noar"),
    movRm(7n, 5n, -200n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to_depth"),
    label(".Lm4b_jcat_noar"),
    leaRip(7n, "m4b_str_err_raw"),
    movRi(6n, 3n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    label(".Lm4b_jit_mkvec"),
    movRi(7n, 2n),
    leaRm(6n, 5n, -48n),
    call("rt_b_vec"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/**
 * Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
 * Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
 */
export function xaAirM4bTrampShaniIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_sha256_blocks_shani"),
    cmpRi(2n, 0n),
    jcc("le", ".Lm4b_shani_ret"),
    movdquXm(4n, 7n, 0n),
    movdquXm(5n, 7n, 16n),
    pshufdXxi(4n, 4n, 27n),
    pshufdXxi(5n, 5n, 27n),
    movdqaXx(1n, 5n),
    punpckhqdqXx(1n, 4n),
    movdqaXx(2n, 5n),
    punpcklqdqXx(2n, 4n),
    leaRip(8n, "m4b_shani_shuf"),
    movdquXm(8n, 8n, 0n),
    leaRip(8n, "m4b_shani_k32"),
    label(".Lm4b_shani_blk_lp"),
    xaRtActEmitShani64roundsOnto,
    addRi(6n, 64n),
    subRi(2n, 1n),
    jcc("ne", ".Lm4b_shani_blk_lp"),
    movdqaXx(4n, 2n),
    punpckhqdqXx(4n, 1n),
    movdqaXx(5n, 2n),
    punpcklqdqXx(5n, 1n),
    pshufdXxi(4n, 4n, 27n),
    pshufdXxi(5n, 5n, 27n),
    movdquMx(7n, 0n, 4n),
    movdquMx(7n, 16n, 5n),
    label(".Lm4b_shani_ret"),
    ret()
  );
}

/** Assemble the startup path, leaving out the generic dispatcher only for a proven custom CLI export. */
export function xaAirM4bTrampolineIrOpts(cliMainP: unknown): unknown {
  const a0 = xaAirM4bTrampStartPrefixIr(null);
  const a1 = xaAsm(a0, jcc("e", (al_truthy(cliMainP) ? ".Lm4b_exit0" : ".Lm4b_nocli")));
  const a2 = xaAirM4bTrampStartCustomIr(a1);
  const a3 = (al_truthy(cliMainP) ? a2 : xaAirM4bTrampStartGenericIr(a2));
  const a4 = xaAirM4bTrampCliHelpersIr(xaAirM4bTrampStartExitIr(a3));
  const a5 = (al_truthy(cliMainP) ? a4 : xaAirM4bTrampCliCallIr(a4));
  return reverse(
    (() => {
      const __th_1 = a5;
      const __th_2 = xaAirM4bTrampCloIr(__th_1);
      const __th_3 = xaAirM4bTrampTryUnwindIr(__th_2);
      const __th_4 = xaAirM4bTrampParSbIr(__th_3);
      return xaAirM4bTrampShaniIr(__th_4);
    })()
  );
}

/** General-purpose trampoline layout used by JIT hosts and by template/self-test tooling. */
export function xaAirM4bTrampolineIr(): unknown {
  return xaAirM4bTrampolineIrOpts(null);
}

/** Smallest cons-cell count shipped as a static image, below the 250..1,000-cell AST parts of 150-line functions. */
export function xaQsMinCells(): unknown {
  return 128n;
}

/** Whether images `imgs` (`(qid bytes ncells)`) total 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves. */
export function xaQsPrefaultP(imgs: unknown, n: unknown): unknown {
  if ((imgs === null)) {
    return al_bool((n >= 65536n));
  } else {
    return xaQsPrefaultP(tail(imgs), al_wrap((n + nth(2n, head(imgs)))));
  }
}

/** True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal. */
export function xaQsMarkerP(hd: unknown): unknown {
  return (
    symbolp(hd)
      ? (
        (!(hd === null))
          ? (() => {
            const s = al_str(hd);
            return (al_equal(s, "__xa_vec_lit") || al_equal(s, "__xa_map_lit"));
          })()
          : null
      )
      : null
  );
}

/**
 * Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
 * numbers, strings, symbols); -1 at the first vector or map literal or other value.
 */
export function xaQsCellsLoop(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return n;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaQsCellsLoop(rem, n);
    } else if (pairp(x)) {
      if (al_truthy(xaQsMarkerP(head(x)))) {
        return -1n;
      } else {
        return xaQsCellsLoop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1n)));
      }
    } else if ((numberp(x) || f64p(x) || stringp(x) || symbolp(x))) {
      return xaQsCellsLoop(rem, n);
    } else {
      return -1n;
    }
  }
}

/**
 * True when quoted datum `qv` ships as a lazily fixed static image: an encodable pair of at least
 * `xa-qs-min-cells` cells.
 */
export function xaQsStaticP(qv: unknown): unknown {
  return (pairp(qv) && al_bool((xaQsCellsLoop([qv], 0n) >= xaQsMinCells())));
}

/**
 * `(slot-label . descriptor-label)` pairs for the static quotes one function compile added to the quote list `qs`
 * (its entries in front of the pre-compile list `old`).
 */
export function xaQsNewLbls(qs: unknown, old: unknown, mod: unknown, acc: unknown): unknown {
  if (((qs === null) || al_eq(qs, old))) {
    return acc;
  } else {
    const ent = head(qs);
    return xaQsNewLbls(tail(qs), old, mod, (
      al_truthy(xaQsStaticP(tail(ent)))
        ? cons(cons(xaObjSym("xq_", head(ent), mod), xaObjSym("xqd_", head(ent), mod)), acc)
        : acc
    ));
  }
}

/** Descriptor label paired with static quote slot label `s` in `lbls`, else nil. */
export function xaQsLblDesc(s: unknown, lbls: unknown): unknown {
  if ((lbls === null)) {
    return null;
  } else if (al_equal(s, head(head(lbls)))) {
    return tail(head(lbls));
  } else {
    return xaQsLblDesc(s, tail(lbls));
  }
}

/** Descriptor label of the first static quote slot among an instruction's operands `ops`, else nil. */
export function xaQsInsDesc(ops: unknown, lbls: unknown): unknown {
  if ((!pairp(ops))) {
    return null;
  } else if (stringp(head(ops))) {
    const d = xaQsLblDesc(head(ops), lbls);
    if ((d === null)) {
      return xaQsInsDesc(tail(ops), lbls);
    } else {
      return d;
    }
  } else {
    return xaQsInsDesc(tail(ops), lbls);
  }
}

/**
 * Rewrite one function's final IR so every instruction touching a static quote slot first runs
 * `push rdi; lea rdi, [descriptor]; call xa_qs_chk; pop rdi`, which leaves the flags and all registers intact.
 */
export function xaQsRewriteIr(ir: unknown, lbls: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else {
    const ins = head(ir);
    const d = (pairp(ins) ? xaQsInsDesc(tail(ins), lbls) : null);
    return xaQsRewriteIr(tail(ir), lbls, cons(
      ins,
      (
        (d === null)
          ? acc
          : cons([19n, 7n], cons([9n, "xa_qs_chk"], cons([15n, 7n, d], cons([18n, 7n], acc))))
      )
    ));
  }
}

/**
 * Shared source-table index for `lbl`, returning #(word nidx back st) with the field word `(index << 3) | tag`;
 * `st` is #(mod src-map src-rev nsrc header-word).
 */
export function xaQsSrcWord(lbl: unknown, tag: unknown, nidx: unknown, back: unknown, st: unknown): unknown {
  const hit = xaSbGetVal(lbl, al_at(st, 1n));
  if ((hit === null)) {
    const idx = al_at(st, 3n);
    return [
      (al_wrap((idx << 3n)) | tag),
      nidx,
      back,
      [
        al_at(st, 0n),
        xaSbPut(lbl, idx, al_at(st, 1n)),
        cons(lbl, al_at(st, 2n)),
        al_wrap((idx + 1n)),
        al_at(st, 4n)
      ]
    ];
  } else {
    return [(al_wrap((hit << 3n)) | tag), nidx, back, st];
  }
}

/**
 * Encode one image field: a pair takes the next cell index (queued on `back`), nil and fixnums are literal words,
 * and other atoms become source placeholders (interning symbols, strings and bignums exactly like
 * `xa-init-preintern-qval`, and adding one eager quote per f64 atom). Returns #(word nidx back st).
 */
export function xaQsEnc(x: unknown, nidx: unknown, back: unknown, st: unknown): unknown {
  if ((x === null)) {
    return [7n, nidx, back, st];
  } else if (pairp(x)) {
    return [al_wrap((al_wrap((nidx * 24n)) + 1n)), al_wrap((nidx + 1n)), cons(x, back), st];
  } else if (f64p(x)) {
    const pr = xaCmodAddQuote(x, al_at(st, 0n));
    return xaQsSrcWord(xaObjSym("xq_", head(pr), tail(pr)), 2n, nidx, back, mapPut(st, 0n, tail(pr)));
  } else if (numberp(x)) {
    if (al_truthy(xaFixnumFits(x))) {
      return [(x * 8n), nidx, back, st];
    } else {
      const pr = xaCmodInternBig(al_str(x), al_at(st, 0n));
      return xaQsSrcWord(xaObjSym("xbig_", head(pr), tail(pr)), 2n, nidx, back, mapPut(st, 0n, tail(pr)));
    }
  } else if (stringp(x)) {
    if ((al_len(x) === 0n)) {
      return xaQsSrcWord("rt_val_empty_str", 2n, nidx, back, st);
    } else {
      const pr = xaCmodInternStr(x, al_at(st, 0n));
      return xaQsSrcWord(xaObjSym("xstr_", head(pr), tail(pr)), 4n, nidx, back, mapPut(st, 0n, tail(pr)));
    }
  } else {
    const low = stringDowncase(al_str(x));
    if (al_equal(low, "t")) {
      return xaQsSrcWord("rt_val_t", 2n, nidx, back, st);
    } else {
      const pr = xaCmodInternSym(low, al_at(st, 0n));
      return xaQsSrcWord(xaObjSym("xsym_", head(pr), tail(pr)), 2n, nidx, back, mapPut(st, 0n, tail(pr)));
    }
  }
}

/**
 * Little-endian 8-byte image word for `w`; a tagged fixnum word may leave the fixnum range, so wide values are
 * split into two's-complement 32-bit halves exactly like `xa-push-u64-raw`.
 */
export function xaQsWordBytes(w: unknown): unknown {
  if (((w >= -1152921504606846976n) && (w <= 1152921504606846975n))) {
    return bytesU64(w);
  } else {
    const lo = al_mod(w, 4294967296n);
    const hi = al_mod(al_div((w - lo), 4294967296n), 4294967296n);
    return bytesConcat([bytesU32(lo), bytesU32(hi)]);
  }
}

/**
 * Emit image cells in index order from the FIFO `front` / `back` (back reversed) of queued pairs, returning
 * #(reversed-8-byte-words next-cell-index st); each cell is the pair header word, its car and its cdr.
 */
export function xaQsImgLoop(front: unknown, back: unknown, nidx: unknown, acc: unknown, st: unknown): unknown {
  if (pairp(front)) {
    const p = head(front);
    const rc = xaQsEnc(head(p), nidx, back, st);
    const rd = xaQsEnc(tail(p), al_at(rc, 1n), al_at(rc, 2n), al_at(rc, 3n));
    const st2 = al_at(rd, 3n);
    return xaQsImgLoop(tail(front), al_at(rd, 2n), al_at(rd, 1n), cons(xaQsWordBytes(al_at(rd, 0n)), cons(xaQsWordBytes(al_at(rc, 0n)), cons(al_at(st2, 4n), acc))), st2);
  } else if (pairp(back)) {
    return xaQsImgLoop(reverse(back), null, nidx, acc, st);
  } else {
    return [acc, nidx, st];
  }
}

/**
 * Encode every static quote of `sq` (`(qid . datum)` entries in emission order, root pair at cell 0), returning
 * #(image-records st) with forward `(qid bytes ncells)` records.
 */
export function xaQsImagesLoop(sq: unknown, acc: unknown, st: unknown): unknown {
  if ((sq === null)) {
    return [reverse(acc), st];
  } else {
    const ent = head(sq);
    const r = xaQsImgLoop([tail(ent)], null, 1n, null, st);
    return xaQsImagesLoop(tail(sq), cons([head(ent), bytesConcat(reverse(al_at(r, 0n))), al_at(r, 1n)], acc), al_at(r, 2n));
  }
}

/** Static quote entries of the emission-ordered quote list `rquos`, kept in order. */
export function xaQsStaticQuos(rquos: unknown, acc: unknown): unknown {
  if ((rquos === null)) {
    return reverse(acc);
  } else if (al_truthy(xaQsStaticP(tail(head(rquos))))) {
    return xaQsStaticQuos(tail(rquos), cons(head(rquos), acc));
  } else {
    return xaQsStaticQuos(tail(rquos), acc);
  }
}

/** True when quote id `qid` belongs to one of the static entries `sq`. */
export function xaQsQidInP(qid: unknown, sq: unknown): unknown {
  if ((sq === null)) {
    return null;
  } else if (al_equal(qid, head(head(sq)))) {
    return true;
  } else {
    return xaQsQidInP(qid, tail(sq));
  }
}

/** The emission-ordered quote list `rquos` without the static entries `sq`: the quotes `xa_init_program` builds. */
export function xaQsEagerQuos(rquos: unknown, sq: unknown, acc: unknown): unknown {
  if ((rquos === null)) {
    return reverse(acc);
  } else if (al_truthy(xaQsQidInP(head(head(rquos)), sq))) {
    return xaQsEagerQuos(tail(rquos), sq, acc);
  } else {
    return xaQsEagerQuos(tail(rquos), sq, cons(head(rquos), acc));
  }
}

/** Prepend the 8-aligned image records of `imgs` onto the reversed data accumulator `acc`. */
export function xaQsImgItems(imgs: unknown, mod: unknown, acc: unknown): unknown {
  if ((imgs === null)) {
    return acc;
  } else {
    const im = head(imgs);
    return xaQsImgItems(tail(imgs), mod, cons([48n, nth(1n, im)], cons([0n, xaObjSym("xqi_", head(im), mod)], cons([50n], acc))));
  }
}

/** Prepend one 40-byte descriptor per image (flag, spin lock, image address, cell count, quote slot address). */
export function xaQsDescItems(imgs: unknown, mod: unknown, acc: unknown): unknown {
  if ((imgs === null)) {
    return acc;
  } else {
    const qid = head(head(imgs));
    return xaQsDescItems(tail(imgs), mod, (() => {
      const __th_1 = acc;
      const __th_2 = cons([0n, xaObjSym("xqd_", qid, mod)], __th_1);
      const __th_3 = cons([46n, 0n], __th_2);
      const __th_4 = cons([46n, 0n], __th_3);
      const __th_5 = cons([47n, xaObjSym("xqi_", qid, mod)], __th_4);
      const __th_6 = cons([46n, nth(2n, head(imgs))], __th_5);
      return cons([47n, xaObjSym("xq_", qid, mod)], __th_6);
    })());
  }
}

/** Prepend the source table entries (labels in index order) onto `acc`. */
export function xaQsSrcItems(lbls: unknown, acc: unknown): unknown {
  if ((lbls === null)) {
    return acc;
  } else {
    return xaQsSrcItems(tail(lbls), cons([47n, head(lbls)], acc));
  }
}

/**
 * User-data records of the static images, appended after the ordinary user data: images, descriptors and the
 * source table, bracketed by the `xa_qs_lo` / `xa_qs_hi` range that the startup pre-COW helper write-faults.
 */
export function xaQsData(imgs: unknown, srcs: unknown, mod: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[0n, "xa_qs_lo"], [50n]];
      const __th_2 = xaQsImgItems(imgs, mod, __th_1);
      const __th_3 = cons([50n], __th_2);
      const __th_4 = xaQsDescItems(imgs, mod, __th_3);
      const __th_5 = cons([0n, "xa_qs_src"], __th_4);
      const __th_6 = xaQsSrcItems(srcs, __th_5);
      return cons([0n, "xa_qs_hi"], __th_6);
    })()
  );
}

/**
 * Append one field fix of `xa_qs_fix` for the word at `[rdx+off]` (rsi = image base, r8 = source table): tag 1
 * relocates a cell pointer, tag 2 loads the source slot, tag 4 tags the source string address; other words stay.
 */
export function xaQsFixFieldIr(off: unknown, sfx: unknown, acc: unknown): unknown {
  const la = (".Lxa_qs_fa" + sfx);
  const lb = (".Lxa_qs_fb" + sfx);
  const le = (".Lxa_qs_fe" + sfx);
  return xaAsm(
    acc,
    movRm(0n, 2n, off),
    movRr(9n, 0n),
    andRi(9n, 7n),
    cmpRi(9n, 1n),
    jcc("ne", la),
    addRr(0n, 6n),
    movMr(2n, off, 0n),
    jmp(le),
    label(la),
    cmpRi(9n, 2n),
    jcc("ne", lb),
    shrRi(0n, 3n),
    movRx64(0n, 8n, 0n),
    movRm(0n, 0n, 0n),
    movMr(2n, off, 0n),
    jmp(le),
    label(lb),
    cmpRi(9n, 4n),
    jcc("ne", le),
    shrRi(0n, 3n),
    movRx64(0n, 8n, 0n),
    addRi(0n, 2n),
    movMr(2n, off, 0n),
    label(le)
  );
}

/**
 * Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` (rdi = descriptor) returns at once when the
 * descriptor flag is set; otherwise it takes the descriptor's spin lock, runs `xa_qs_fix` unless another thread
 * already did, publishes the flag and unlocks, saving the flags and every register it touches. `xa_qs_fix` fixes
 * every car and cdr of the image, then stores the tagged root (image + 1) into the quote slot.
 */
export function xaQsRoutinesIr(): unknown {
  const pushfq = bytesByte(156n);
  const popfq = bytesByte(157n);
  const a0 = xaAsm(
    null,
    label("xa_qs_chk"),
    ascii(pushfq),
    push(0n),
    movRm(0n, 7n, 0n),
    testRr(0n, 0n),
    jcc("e", ".Lxa_qs_slow"),
    pop(0n),
    ascii(popfq),
    ret(),
    label(".Lxa_qs_slow"),
    push(1n),
    push(2n),
    push(6n),
    push(8n),
    push(9n),
    push(10n),
    push(11n),
    label(".Lxa_qs_retry"),
    movRm(0n, 7n, 0n),
    testRr(0n, 0n),
    jcc("ne", ".Lxa_qs_out"),
    movRi(0n, 0n),
    movRi(1n, 1n),
    lockCmpxchgMr(7n, 8n, 1n),
    jcc("ne", ".Lxa_qs_spin"),
    movRm(0n, 7n, 0n),
    testRr(0n, 0n),
    jcc("ne", ".Lxa_qs_unlock"),
    call("xa_qs_fix"),
    movRi(0n, 1n),
    movMr(7n, 0n, 0n),
    label(".Lxa_qs_unlock"),
    movRi(0n, 0n),
    movMr(7n, 8n, 0n),
    jmp(".Lxa_qs_out"),
    label(".Lxa_qs_spin"),
    pause(),
    jmp(".Lxa_qs_retry"),
    label(".Lxa_qs_out"),
    pop(11n),
    pop(10n),
    pop(9n),
    pop(8n),
    pop(6n),
    pop(2n),
    pop(1n),
    pop(0n),
    ascii(popfq),
    ret(),
    label("xa_qs_fix"),
    movRm(6n, 7n, 16n),
    movRm(1n, 7n, 24n),
    leaRm(2n, 6n, 8n),
    leaRip(8n, "xa_qs_src"),
    label(".Lxa_qs_cell"),
    testRr(1n, 1n),
    jcc("e", ".Lxa_qs_done")
  );
  const a1 = xaQsFixFieldIr(8n, "d", xaQsFixFieldIr(0n, "a", a0));
  return reverse(
    xaAsm(
      a1,
      addRi(2n, 24n),
      subRi(1n, 1n),
      jmp(".Lxa_qs_cell"),
      label(".Lxa_qs_done"),
      movRm(0n, 7n, 32n),
      leaRm(9n, 6n, 1n),
      movMr(0n, 0n, 9n),
      ret()
    )
  );
}

/**
 * Startup IR run first in `xa_init_program` when static images exist (skipped for sandbox workers and under
 * ALIEN_NO_PREFAULT=1): a kind-1 runtime helper write-faults the image range `[xa_qs_lo, xa_qs_hi)` with
 * value-preserving CAS, and, because the small init program no longer trips the runtime's own init-time prefault
 * (`rt_w1s_init_code_span` is 0), a second helper prefaults the fresh nursery the compile allocates into
 * (`rt_nur_rsv_base` + 512 KiB up to nursery size + 1 MiB, capped at the reservation end and 64 MiB).
 */
export function xaQsPrefaultIr(envlbl: unknown): unknown {
  return reverse(
    xaAsm(
      null,
      movRrip(0n, "rt_opt_sbworker"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lxa_qs_pf_done"),
      leaRip(7n, envlbl),
      addRi(7n, 2n),
      movRi(6n, 18n),
      call("rt_w1s_env_flag1"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lxa_qs_pf_done"),
      call("rt_w1s_init_code_span"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lxa_qs_pf_img"),
      movRrip(6n, "rt_nur_rsv_base"),
      cmpRi(6n, 0n),
      jcc("e", ".Lxa_qs_pf_img"),
      movRgs(2n, 32n),
      addRr(2n, 6n),
      addRi(2n, 1048576n),
      addRi(6n, 524288n),
      movRrip(0n, "rt_nur_rsv_end"),
      cmpRr(2n, 0n),
      jcc("be", ".Lxa_qs_pf_e1"),
      movRr(2n, 0n),
      label(".Lxa_qs_pf_e1"),
      movRr(0n, 6n),
      addRi(0n, 67108864n),
      cmpRr(2n, 0n),
      jcc("be", ".Lxa_qs_pf_e2"),
      movRr(2n, 0n),
      label(".Lxa_qs_pf_e2"),
      cmpRr(6n, 2n),
      jcc("ae", ".Lxa_qs_pf_img"),
      movRi(7n, 1n),
      call("rt_w1s_helper_spawn"),
      label(".Lxa_qs_pf_img"),
      movRi(7n, 1n),
      leaRip(6n, "xa_qs_lo"),
      leaRip(2n, "xa_qs_hi"),
      call("rt_w1s_helper_spawn"),
      label(".Lxa_qs_pf_done")
    )
  );
}

/**
 * `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
 * (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are left out of `xa_init_program` (their
 * atoms are interned and each f64 atom gets an eager quote), the startup prefault IR and the `xa_qs_*` routines are
 * added, and `qs-data` holds the image records for `xa-air-m4b-user-data-qs`. Without static quotes the result is
 * exactly the plain init program with nil data.
 */
export function xaAirM4bCompileInitProgramQs(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const sq = xaQsStaticQuos(reverse(xaCmodXcmquos(qmod0)), null);
  if ((sq === null)) {
    return cons(xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, null), null);
  } else {
    const st0 = [qmod0, new Map(), null, 0n, bytesU64(6152n)];
    const ir = xaQsImagesLoop(sq, null, st0);
    const st1 = al_at(ir, 1n);
    const epr = xaCmodInternStr("ALIEN_NO_PREFAULT=", al_at(st1, 0n));
    const qmod1 = tail(epr);
    const preIr = (
      al_truthy(xaQsPrefaultP(al_at(ir, 0n), 0n))
        ? xaQsPrefaultIr(xaObjSym("xstr_", head(epr), qmod1))
        : null
    );
    const eager = xaQsEagerQuos(reverse(xaCmodXcmquos(qmod1)), sq, null);
    const ipr = xaAirM4bInitProgramCore(qmod1, eager, topFn, sst, preIr);
    const sst2 = xaStreamAddIr(xaQsRoutinesIr(), 4194304n, tail(ipr));
    return cons(cons(head(ipr), sst2), xaQsData(al_at(ir, 0n), reverse(al_at(st1, 2n)), qmod1));
  }
}

/** Build pooled AOT data, then append the separately laid-out static quote images when present. */
export function xaAirM4bUserDataQs(mod: unknown, qsd: unknown): unknown {
  const data = xaBuildUserDataPooled(mod);
  if ((qsd === null)) {
    return data;
  } else {
    return xaAppendFast(data, qsd);
  }
}

/** Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment. */
export function xaAirM4bCompileInitProgram(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  return xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, null);
}

/**
 * Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
 * IR `pre-ir` runs right after the prologue, before symbol interning.
 */
export function xaAirM4bInitProgramCore(qmod0: unknown, rquos: unknown, topFn: unknown, sst: unknown, preIr: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  if ((xaListLen(rquos) >= 16n)) {
    const pi = xaInitPreinternQuotes(rquos, 0n, 0n, 0n, null, qmod0);
    const maxs = nth(0n, pi);
    const totw = nth(1n, pi);
    const wquos = nth(2n, pi);
    const smod2 = nth(3n, pi);
    const nslots0 = (3n + maxs);
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const pbuf0 = xaAsm(null, label("xa_init_program"));
    const pbuf1 = xaRtProWith(nslots, 0n, pbuf0);
    const pbuf2 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, pbuf1));
    const pbuf3 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2);
    const sst1 = xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304n, sst);
    const sst2 = xaInitStreamParQuotes(wquos, rquos, totw, 0n, xaCmodO2P(smod2), smod2, 4194304n, sst1);
    const fbuf = xaAsm(null, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, fbuf);
    const smod2b = tail(tpr);
    const tbuf = xaRtEpiOnto(head(tpr));
    const sst3 = xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), 4194304n, sst2);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst3);
  } else {
    const rq = xaInitQuotesLoop(rquos, ctx0, qmod0);
    const ctx2 = head(rq);
    const qmod1 = tail(rq);
    const quocode = reverse(xaCmodXcmcode(qmod1));
    const smod2 = xaCmodUpd(qmod1, _code, null);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const buf = xaAsm(null, label("xa_init_program"));
    const buf_2 = xaRtProWith(nslots, 0n, buf);
    const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, buf_2));
    const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
    const buf_5 = xaRevPrepend(quocode, buf_4);
    const buf_6 = xaAsm(buf_5, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, buf_6);
    const smod2b = tail(tpr);
    const buf_7 = xaRtEpiOnto(head(tpr));
    const opt = xaPeepholeForMod(reverse(buf_7), smod2b);
    const sst2 = xaStreamAddIr(opt, 4194304n, sst);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst2);
  }
}

/** Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots. */
export function xaAirM4bBcloTargetFns(refs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const hit = xaSbGet(head(refs), tbl);
    if ((hit === null)) {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, acc);
    } else {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, cons(nth(0n, tail(hit)), acc));
    }
  }
}

/** Deduplicate a concatenated list of builtin closure label names while preserving first-seen order. */
export function xaAirM4bMergeBclosLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((xaSbGet(x, seen) === null)) {
      return xaAirM4bMergeBclosLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bMergeBclosLoop(tail(xs), seen, acc);
    }
  }
}

/** Merge two builtin-closure reference lists without duplicates. */
export function xaAirM4bMergeBclos(a: unknown, b: unknown): unknown {
  return xaAirM4bMergeBclosLoop(xaAppendFast(a, b), new Map(), null);
}

/**
 * Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program
 * (`rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging in place).
 */
export function xaAirM4bStaticRtRoots(): unknown {
  return [
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_cstr_to_num",
    "rt_b_f64",
    "rt_prim_oob",
    "rt_sb_stack_err",
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_w2p_alloc_vec_nil",
    "rt_cli_env_telemetry",
    "rt_print_profile"
  ];
}

/** Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling. */
export function xaAirM4bGenericCliRoots(): unknown {
  return [
    "rt_b_format_sexp",
    "rt_b_string_to_number",
    "rt_b_number_to_string",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_b_car",
    "rt_apply_list",
    "rt_w2s_cstr_len",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result"
  ];
}

/** Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence. */
export function xaAirM4bMainExportP(cmod: unknown): unknown {
  const nm = "xa-cli-main";
  return (
    al_truthy(xaSbHasP(nm, xaCmodXcmfuns(cmod)))
      ? (
        al_truthy(xaStrInListP(nm, xaCmodXcmfunord(cmod)))
          ? (() => {
            const exps = xaCmodXcmexports(cmod);
            if ((exps === null)) {
              return al_bool((xaSbGetVal(nm, xaCmodXcmlocals(cmod)) === null));
            } else {
              return xaStrInListP(nm, exps);
            }
          })()
          : null
      )
      : null
  );
}

/** Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking. */
export function xaAirM4bExtraRootsOpts(cmod: unknown, bcloRefs: unknown, bcloTbl: unknown, usesJitP: unknown): unknown {
  const base = xaAirM4bStaticRtRoots();
  const r0a = (al_truthy(xaAirM4bMainExportP(cmod)) ? base : xaRevPrepend(xaAirM4bGenericCliRoots(), base));
  const r0 = (
    al_truthy(usesJitP)
      ? cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
      : r0a
  );
  const r1 = ((xaCmodXcmbigord(cmod) === null) ? r0 : cons("rt_cstr_to_num", r0));
  const r2 = (
    (xaCmodXcmquos(cmod) === null)
      ? r1
      : cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
  );
  return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, r2);
}

/**
 * Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
 * `rt-names` is the name -> t membership map of the kept runtime routines.
 */
export function xaAirM4bNonjitStubsIr(rtNames: unknown): unknown {
  const a0 = null;
  const a1 = (
    (xaSbHasP("rt_sandbox_worker_main", rtNames) === null)
      ? xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a0
  );
  const a2 = (
    (!(al_truthy(xaSbHasP("rt_w2s_jit_cli_exec", rtNames)) ||
      al_truthy(xaSbHasP("rt_aot_jit_cli_exec", rtNames))))
      ? xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a1
  );
  const a3 = (
    (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) === null)
      ? xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
      : a2
  );
  return reverse(xaAirM4bStandaloneJitStubs(xaAirRtStandaloneJitAlts(), rtNames, a3));
}

/** Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries. */
export function xaAirM4bJitErrI64Stubs(i: unknown, acc: unknown): unknown {
  if ((i > 15n)) {
    return acc;
  } else {
    return xaAirM4bJitErrI64Stubs((i + 1n), xaAsm(acc, label(("rt_err_i64_r" + al_str(i))), jmp("rt_err_not_num")));
  }
}

/** Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b. */
export function xaAirM4bJitCompatIr(): unknown {
  return reverse(
    xaAirM4bJitErrI64Stubs(0n, xaAsm(
      null,
      label("rt_bytes_notstr"),
      jmp("rt_err_not_str"),
      label("rt_f64_xmm0_to_int"),
      movqRx(1n, 0n),
      shrRi(1n, 52n),
      andRi(1n, 2047n),
      cmpRi(1n, 2047n),
      jcc("e", "rt_err_type"),
      cvttsd2siRx(7n, 0n),
      movRi(1n, 1n),
      shlRi(1n, 63n),
      cmpRr(7n, 1n),
      jcc("ne", "rt_i64_to_val"),
      movqRx(1n, 0n),
      movRi(2n, 50144n),
      shlRi(2n, 48n),
      cmpRr(1n, 2n),
      jcc("ne", "rt_err_type"),
      jmp("rt_i64_to_val")
    ))
  );
}

/** Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`. */
export function xaAirM4bDedupRefsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(seen, acc);
  } else {
    const x = head(xs);
    if ((stringp(x) && (xaSbGet(x, seen) === null))) {
      return xaAirM4bDedupRefsLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bDedupRefsLoop(tail(xs), seen, acc);
    }
  }
}

/**
 * Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
 * -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
 */
export function xaAirM4bParFusedChunkLoop(hfuncs: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, bcloTbl: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown, pctx: unknown): unknown {
  if ((hfuncs === null)) {
    return [mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc];
  } else {
    const afn1 = xaAirOptHFn(head(hfuncs));
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    const afn4 = ((pctx === null) ? afn3 : xaAirAttachProfFidOne(afn3, head(pctx), tail(pctx)));
    const blks = xaAirFnBlocks(afn3);
    const nb = xaAirVNblks(blks);
    const fnRefs = (al_truthy(jitP) ? null : xaAirRtShakeScanBlks(blks, 0n, nb, null));
    const br = (
      al_truthy(jitP)
        ? cons(bcloSeen, bcloAcc)
        : xaAirRtCollectBlksBclos(blks, 0n, nb, bcloTbl, bcloSeen, bcloAcc)
    );
    const nbSeen = head(br);
    const nbAcc = tail(br);
    const jit1 = (
      al_truthy(jitP)
        ? jitP
        : al_or(
          xaAirRtJitFnNameP(xaAirFnName(afn3)),
          () => al_or(xaAirM4bAnyFullRuntimeRefP(fnRefs), () => xaAirM4bAnyFullRuntimeRefP(nbAcc))
        )
    );
    const rr = (al_truthy(jit1) ? cons(rtSeen, rtAcc) : xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc));
    const res = xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, null, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt0 = xaPeepholeO2(irList);
      const qsl = xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, null);
      const opt = ((qsl === null) ? opt0 : xaQsRewriteIr(opt0, qsl, null));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirM4bParFusedChunkLoop(tail(hfuncs), dataKinds, fnLblMap, dataMap, bcloTbl, xaParResetCode(newMod), nsst, nsdefs, target, jit1, nbSeen, nbAcc, head(rr), tail(rr), pctx);
    }
  }
}

/** Whether source-level instrumentation requires preserving M4b calls as written. */
export function xaAirM4bNoInlineP(cmod: unknown, prof: unknown): unknown {
  return (al_truthy(prof) ? prof : al_or(xaCmodTraceFn(cmod), () => xaCmodContractsP(cmod)));
}

/** Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel. */
export function xaAirM4bInlineCandidates(names: unknown, funs: unknown, counts: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const count = xaO2CcGet(name, counts);
    const rec = xaSbGetVal(name, funs);
    const body = nth(3n, rec);
    const uniq = tail(xaUqUtblGet(name, utbl));
    const cost = (
      ((count > 0n) &&
        (count <= 3n) &&
        (nth(1n, rec) <= 6n) &&
        pairp(body) &&
        (tail(body) === null) &&
        (uniq === null))
        ? xaO2InlineAstLoop(body, name, funs, 0n, 0n, 0n)
        : null
    );
    return xaAirM4bInlineCandidates(tail(names), funs, counts, utbl, (
      (al_truthy(cost) && (nth(1n, cost) === 0n) && ((count === 1n) || (head(cost) <= 35n)))
        ? mapPut(acc, name, count)
        : acc
    ));
  }
}

/** Reuse the -O2 inliner's call-site cost estimate. Dead-definition removal separately proves there are no references. */
export function xaAirM4bInlinePlan(cmod: unknown): unknown {
  const locals = xaCmodXcmlocals(cmod);
  const names = xaCmodXcmfunord(cmod);
  const exports = xaBuildNameSet(xaCmodXcmexports(cmod), null);
  const private_ = xaAirM4bInlinePrivate(names, locals, exports, null);
  if ((private_ === null)) {
    return new Map();
  } else {
    const funs = xaCmodXcmfuns(cmod);
    const counts = xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, new Map()));
    return xaAirM4bInlineCandidates(private_, funs, counts, xaCmodUtbl(cmod), new Map());
  }
}

/** Collect only private definitions which are not named in an explicit export list. */
export function xaAirM4bInlinePrivate(names: unknown, locals: unknown, exports: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const name = head(names);
    return xaAirM4bInlinePrivate(tail(names), locals, exports, (
      (al_truthy(xaSbGetVal(name, locals)) && (!(al_truthy(xaSbHasP(name, exports)))))
        ? cons(name, acc)
        : acc
    ));
  }
}

/** Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner. */
export function xaAirM4bInlineSafeInsts(insts: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_at(insts, i);
    const op = xaAirInstOp(ins);
    return (
      (!(al_equal(op, "h.catch.enter") ||
        al_equal(op, "h.catch.exit") ||
        al_equal(op, "h.arena.enter") ||
        al_equal(op, "h.arena.exit") ||
        al_equal(op, "h.clo.new") ||
        al_equal(op, "h.case") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        (al_equal(op, "call.rt") && al_truthy(xaAirVFbipRtP(xaAirVCalleeName(xaAirInstArgs(ins)))))))
        ? (
          (!al_truthy(xaAirVIsConsumingP(ins)))
            ? (
              (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique"))))
                ? (
                  (!(al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt))))
                    ? (
                      al_truthy(xaAirOptHInlineDataOkP(xaAirInstArgs(ins), kinds))
                        ? xaAirM4bInlineSafeInsts(insts, al_wrap((i + 1n)), n, vt, kinds)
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
}

/** Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation. */
export function xaAirM4bInlineReturningBlock(blk: unknown, sigs: unknown, nrets: unknown, rets: unknown, used: unknown, next: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const args = xaAirTermArgs(term);
  const op = xaAirTermOp(term);
  const sig = (al_equal(op, "tailcall") ? xaSbGetVal(xaAirVCalleeName(args), sigs) : null);
  const tret = ((al_truthy(sig) && (xaListLen(sig) > 5n) && pairp(nth(5n, sig))) ? tail(nth(5n, sig)) : "val");
  if ((!al_truthy(xaAirVTailcallOpP(op)))) {
    return cons(blk, next);
  } else if ((al_truthy(sig) &&
    (xaAirTermAttrs(term) === null) &&
    (nth(1n, sig) === nrets) &&
    (((nrets === 1n) && al_equal(tret, head(rets))) || ((nrets > 1n) && al_truthy(nth(4n, sig)))))) {
    const fr = xaAirM4bInlineResults(rets, used, next, null);
    const dsts = head(fr);
    const c = xaAirMkInst(
      dsts,
      "call",
      args,
      null,
      xaAirTermSrc(term),
      ((nrets > 1n) ? [["mv-exact", true]] : null)
    );
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirListToVec(reverse(cons(c, xaAirOptVecToRevList(insts, 0n, al_len(insts), null))));
    const ret = xaAirMkTerm("ret", xaAirM4bInlineResultOps(dsts, null), xaAirTermSrc(term), null);
    return cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, ret, xaAirBlkAttrs(blk)),
      tail(fr)
    );
  } else {
    return null;
  }
}

/** Make collision-free AIR destinations preserving exact return types for a fixed-width tail call. */
export function xaAirM4bInlineResults(rets: unknown, used: unknown, next: unknown, acc: unknown): unknown {
  if ((rets === null)) {
    return cons(reverse(acc), next);
  } else {
    const fr = xaAirOptFreshVar("inlret", next, used);
    return xaAirM4bInlineResults(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc));
  }
}

/** Project SSA variables from a fixed-width result list. */
export function xaAirM4bInlineResultOps(dsts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineResultOps(tail(dsts), cons([sym("var"), head(head(dsts))], acc));
  }
}

/** Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner. */
export function xaAirM4bInlineCalleeBlocks(blocks: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown, sigs: unknown, nrets: unknown, rets: unknown, next: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const op = xaAirTermOp(term);
    if (((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
      al_truthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), vt)) &&
      al_truthy(xaAirM4bInlineSafeInsts(ins, 0n, al_len(ins), vt, kinds)) &&
      al_truthy((
        al_equal(op, "ret")
          ? (
            al_bool((xaAirTermAttrs(term) === null)) &&
            al_bool((xaListLen(xaAirTermArgs(term)) === nrets))
          )
          : (
            al_equal(op, "jump")
              ? true
              : (
                al_equal(op, "br")
                  ? true
                  : (al_equal(op, "switch") ? true : (al_equal(op, "trap") ? true : xaAirVTailcallOpP(op)))
              )
          )
      )))) {
      const r = xaAirM4bInlineReturningBlock(blk, sigs, nrets, rets, vt, next);
      if (al_truthy(r)) {
        return xaAirM4bInlineCalleeBlocks(blocks, al_wrap((i + 1n)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. */
export function xaAirM4bInlineAirCandidates(fns: unknown, plan: unknown, sigs: unknown, kinds: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    const sig = (plan.has(name) ? xaSbGetVal(name, sigs) : null);
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const rets = xaAirFnRets(fn);
    const nrets = (al_truthy(sig) ? nth(1n, sig) : 0n);
    const new_ = (
      (al_truthy(sig) &&
        (nrets > 0n) &&
        (xaListLen(rets) === nrets) &&
        ((nrets === 1n) || al_truthy(nth(4n, sig))) &&
        (nb <= 16n) &&
        (xaAirFnCaps(fn) === 0n) &&
        (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn))) &&
        al_truthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn))))
        ? xaAirM4bInlineCalleeBlocks(blocks, 0n, nb, xaAirFnValtbl(fn), kinds, sigs, nrets, rets, 0n, null)
        : null
    );
    return xaAirM4bInlineAirCandidates(tail(fns), plan, sigs, kinds, (al_truthy(new_) ? mapPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_))) : acc));
  }
}

/** Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee. */
export function xaAirM4bInlineCallCandidate(ins: unknown, caller: unknown, candidates: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const name = (al_equal(xaAirInstOp(ins), "call") ? xaAirVCalleeName(args) : null);
  const cand = ((al_truthy(name) && (!(al_equal(name, xaAirFnName(caller))))) ? candidates.get(name) : null);
  const attrs = xaAirInstAttrs(ins);
  const dsts = xaAirInstDsts(ins);
  const vt = xaAirFnValtbl(caller);
  if ((al_truthy(cand) &&
    ((attrs === null) || al_equal(attrs, [["mv-exact", true]])) &&
    (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
    (!(al_truthy(xaAirOptHInlineDstsUniqueP(dsts, vt)))) &&
    al_truthy(xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(cand))) &&
    al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(cand), vt)))) {
    return cand;
  } else {
    return null;
  }
}

/** Split the original block once per selected call. Never rescan a cloned body, including mutual recursion. */
export function xaAirM4bInlineBlock(ins: unknown, i: unknown, n: unknown, curName: unknown, params: unknown, attrs: unknown, term: unknown, caller: unknown, candidates: unknown, acc: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    return [
      cons(xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4n, ctx)),
      nth(0n, ctx),
      nth(1n, ctx),
      nth(2n, ctx),
      nth(3n, ctx),
      nth(5n, ctx)
    ];
  } else {
    const site = al_at(ins, i);
    const cand = ((nth(5n, ctx) < 3n) ? xaAirM4bInlineCallCandidate(site, caller, candidates) : null);
    if ((cand === null)) {
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, curName, params, attrs, term, caller, candidates, cons(site, acc), ctx);
    } else {
      const blocks = xaAirFnBlocks(cand);
      const src = xaAirInstSrc(site);
      const abn = xaAirOptHInlineAllocBnames(blocks, 0n, al_len(blocks), nth(2n, ctx), nth(3n, ctx), new Map());
      const bmap = nth(2n, abn);
      const post = xaAirOptFreshVar("inljoin", nth(1n, abn), nth(0n, abn));
      const entry = bmap.get(xaAirBlkName(al_at(blocks, 0n)));
      const args = tail(xaAirInstArgs(site));
      const bp = xaAirOptHInlineBindParams(
        xaAirFnParams(cand),
        args,
        src,
        nth(0n, ctx),
        xaAirFnValtbl(caller),
        nth(1n, ctx),
        new Map(),
        acc,
        0n
      );
      const jmp = xaAirMkTerm("jump", [[sym("blk-ref"), entry, null]], src, null);
      const pre = xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(nth(4n, bp))), jmp, attrs);
      const crpo = head(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(cand)));
      const cl = xaAirOptHInlineCloneBlksRpo(
        crpo,
        blocks,
        bmap,
        head(post),
        src,
        nth(0n, bp),
        nth(1n, bp),
        nth(2n, bp),
        nth(3n, bp),
        0n,
        new Map()
      );
      const out = xaAirM4bInlineClones(nth(5n, cl), 0n, nth(4n, cl), cons(pre, nth(4n, ctx)));
      const postParams = xaAirM4bInlinePostParams(xaAirInstDsts(site), xaAirInstFacts(site), null);
      const next = [
        nth(0n, cl),
        nth(2n, cl),
        mapPut(nth(0n, abn), head(post), true),
        tail(post),
        out,
        al_wrap((nth(5n, ctx) + 1n))
      ];
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, head(post), postParams, null, term, caller, candidates, null, next);
    }
  }
}

/** Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs. */
export function xaAirM4bInlineClones(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirM4bInlineClones(blks, al_wrap((i + 1n)), n, cons(blks.get(i), acc));
  }
}

/** Bind the original call result names, including all MV slots, on the continuation block. */
export function xaAirM4bInlinePostParams(dsts: unknown, facts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const d = head(dsts);
    return xaAirM4bInlinePostParams(tail(dsts), facts, cons([xaAirVDstName(d), xaAirVDstType(d), facts], acc));
  }
}

/** Walk only original blocks and preserve the original function when no call was changed. */
export function xaAirM4bInlineBlocks(blocks: unknown, i: unknown, n: unknown, caller: unknown, candidates: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    if ((nth(5n, ctx) === 0n)) {
      return caller;
    } else {
      return xaAirOptRebuildFn(caller, xaAirListToVec(reverse(nth(4n, ctx))));
    }
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const r = xaAirM4bInlineBlock(ins, 0n, al_len(ins), xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkAttrs(blk), xaAirBlkTerm(blk), caller, candidates, null, ctx);
    return xaAirM4bInlineBlocks(blocks, al_wrap((i + 1n)), n, caller, candidates, [nth(1n, r), nth(2n, r), nth(3n, r), nth(4n, r), nth(0n, r), nth(5n, r)]);
  }
}

/** Rewrite callers with a small per-function expansion budget, retaining original exported definitions. */
export function xaAirM4bInlineAirFns(fns: unknown, candidates: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const nf = xaAirM4bInlineBlocks(blocks, 0n, nb, fn, candidates, [xaAirFnValtbl(fn), 0n, xaAirOptHInlineSeedBnames(blocks, 0n, nb, new Map()), 0n, null, 0n]);
    return xaAirM4bInlineAirFns(tail(fns), candidates, cons(nf, acc));
  }
}

/** Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`. */
export function xaAirExprWeightLoop(stk: unknown, w: unknown, lim: unknown): unknown {
  if (((stk === null) || (w >= lim))) {
    return w;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      const hd = head(x);
      if (al_eq(hd, sym("quote"))) {
        return xaAirExprWeightLoop(rem, al_wrap((w + 2n)), lim);
      } else {
        return xaAirExprWeightLoop(cons(hd, cons(tail(x), rem)), al_wrap((w + 1n)), lim);
      }
    } else {
      return xaAirExprWeightLoop(rem, w, lim);
    }
  }
}

/** Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`. */
export function xaAirDefWeight(d: unknown): unknown {
  return xaAirExprWeightLoop([nth(4n, d)], 1n, 2500n);
}

/** Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks. */
export function xaAirHfnBlksWeight(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirHfnBlksWeight(blks, al_wrap((i + 1n)), n, al_wrap((acc + al_wrap((2n + al_len(xaAirBlkInsts(al_at(blks, i))))))));
  }
}

/** Compute total AIR instruction weight for an already-lowered AIR-H function. */
export function xaAirHfnWeight(afn: unknown): unknown {
  const blks = xaAirFnBlocks(afn);
  return xaAirHfnBlksWeight(blks, 0n, al_len(blks), 1n);
}

/** Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding. */
export function xaAirM4bCountFnsInsts(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirM4bCountFnsInsts(tail(fns), al_wrap((acc + xaAirHfnWeight(head(fns)))));
  }
}

/** Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight. */
export function xaAirWmergeDesc(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(a)) >= head(head(b)))) {
    return xaAirWmergeDesc(tail(a), b, cons(head(a), acc));
  } else {
    return xaAirWmergeDesc(a, tail(b), cons(head(b), acc));
  }
}

/** Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort. */
export function xaAirWmergePassDesc(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirWmergePassDesc(tail(tail(runs)), cons(xaAirWmergeDesc(head(runs), nth(1n, runs), null), acc));
  }
}

/** Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort. */
export function xaAirWrunsDesc(xs: unknown, curRev: unknown, runs: unknown): unknown {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else if (((curRev === null) || (head(head(curRev)) >= head(head(xs))))) {
    return xaAirWrunsDesc(tail(xs), cons(head(xs), curRev), runs);
  } else {
    return xaAirWrunsDesc(tail(xs), [head(xs)], cons(reverse(curRev), runs));
  }
}

/** Repeatedly merge descending run lists until a single globally sorted list remains. */
export function xaAirWmsortRunsDesc(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirWmsortRunsDesc(xaAirWmergePassDesc(runs, null));
  }
}

/** Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties). */
export function xaAirWsortDesc(xs: unknown): unknown {
  return xaAirWmsortRunsDesc(xaAirWrunsDesc(xs, null, null));
}

/** Attach unquoted AST weights to scanned defs in module order. */
export function xaAirWeightDefsLoop(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    return xaAirWeightDefsLoop(tail(defs), cons(cons(xaAirDefWeight(d), d), acc));
  }
}

/** Attach AIR instruction weights to lowered AIR-H functions in module order. */
export function xaAirWeightHfnsLoop(hfns: unknown, acc: unknown): unknown {
  if ((hfns === null)) {
    return reverse(acc);
  } else {
    const f = head(hfns);
    return xaAirWeightHfnsLoop(tail(hfns), cons(cons(xaAirHfnWeight(f), f), acc));
  }
}

/** Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index). */
export function xaAirLptMinIdx(loads: unknown, i: unknown, k: unknown, bestI: unknown, bestV: unknown): unknown {
  if ((i >= k)) {
    return bestI;
  } else {
    const v = al_vec_ref(loads, i);
    if ((v < bestV)) {
      return xaAirLptMinIdx(loads, al_wrap((i + 1n)), k, i, v);
    } else {
      return xaAirLptMinIdx(loads, al_wrap((i + 1n)), k, bestI, bestV);
    }
  }
}

/** Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling). */
export function xaAirLptAssign(witems: unknown, loads: unknown, bmap: unknown, k: unknown): unknown {
  if ((witems === null)) {
    return cons(loads, bmap);
  } else {
    const wi = head(witems);
    const w = head(wi);
    const it = tail(wi);
    const bi = xaAirLptMinIdx(loads, 1n, k, 0n, al_vec_ref(loads, 0n));
    const nloads = i64VecSet(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)));
    const cur = xaSbGetVal(bi, bmap);
    const nbmap = xaSbPut(bi, cons(it, cur), bmap);
    return xaAirLptAssign(tail(witems), nloads, nbmap, k);
  }
}

/** Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering. */
export function xaAirLptCollect(loads: unknown, bmap: unknown, i: unknown, k: unknown, acc: unknown): unknown {
  if ((i >= k)) {
    return reverse(acc);
  } else {
    const rev = xaSbGetVal(i, bmap);
    if ((rev === null)) {
      return xaAirLptCollect(loads, bmap, al_wrap((i + 1n)), k, acc);
    } else {
      return xaAirLptCollect(loads, bmap, al_wrap((i + 1n)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc));
    }
  }
}

/** Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first). */
export function xaAirLptStripLoads(wbuckets: unknown, acc: unknown): unknown {
  if ((wbuckets === null)) {
    return reverse(acc);
  } else {
    return xaAirLptStripLoads(tail(wbuckets), cons(tail(head(wbuckets)), acc));
  }
}

/** Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`. */
export function xaAirLptPartition(witems: unknown, nchunks: unknown): unknown {
  if ((witems === null)) {
    return null;
  } else {
    const n = xaListLen(witems);
    const k = ((n < nchunks) ? n : nchunks);
    const sorted = xaAirWsortDesc(witems);
    const res = xaAirLptAssign(sorted, new Array(al_idx(k)).fill(0n), new Map(), k);
    const rawB = xaAirLptCollect(head(res), tail(res), 0n, k, null);
    return xaAirLptStripLoads(xaAirWsortDesc(rawB), null);
  }
}

/** Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery. */
export function xaAirChooseNchunks(n: unknown, unifiedJitP: unknown): unknown {
  if ((n >= 256n)) {
    return 16n;
  } else if ((n >= 48n)) {
    if (al_truthy(unifiedJitP)) {
      return 11n;
    } else {
      return 12n;
    }
  } else if (al_truthy(unifiedJitP)) {
    return 7n;
  } else {
    return 8n;
  }
}

/** Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks only when `>= 160` defs justify CFG marshaling. */
export function xaAirM4bLowerDefsPar(defs: unknown, sigs: unknown, topFn: unknown, pureClo: unknown): unknown {
  const n = xaListLen(defs);
  if ((n >= 160n)) {
    const k = 16n;
    const chunks = xaAirLptPartition(xaAirWeightDefsLoop(defs, null), k);
    const tasks = xaAirMkLowerTasks(chunks, 0n, sigs, topFn, pureClo, null);
    return xaAirMergeLowerChunks(pmapVec(xaAirParLowerChunk, tasks), 0n, null, null);
  } else {
    const r = xaAirParLowerChunk([0n, defs, sigs, topFn, pureClo]);
    if (al_truthy(xaAirErrP(r))) {
      throw new Error(tail(r));
    } else {
      return tail(r);
    }
  }
}

/** Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs. */
export function xaAirMkLowerTasks(chunks: unknown, idx: unknown, sigs: unknown, topFn: unknown, pureClo: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirMkLowerTasks(tail(chunks), al_wrap((idx + 1n)), sigs, topFn, pureClo, cons([(al_wrap((idx + 1n)) * 1000000n), head(chunks), sigs, topFn, pureClo], acc));
  }
}

/** Prove a private definition has no remaining direct call, tail call, or closure reference. */
export function xaAirM4bInlineLiveName(op: unknown, args: unknown, candidates: unknown, live: unknown): unknown {
  if ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "h.clo.new"))) {
    const name = xaAirVCalleeName(args);
    if (candidates.has(name)) {
      return mapPut(live, name, true);
    } else {
      return live;
    }
  } else {
    return live;
  }
}

/** Accumulate candidate references in one lowered instruction vector. */
export function xaAirM4bInlineLiveInsts(ins: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const in_ = al_at(ins, i);
    return xaAirM4bInlineLiveInsts(ins, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveName(xaAirInstOp(in_), xaAirInstArgs(in_), candidates, live));
  }
}

/** Include terminators so a surviving tail call keeps its target and closure metadata. */
export function xaAirM4bInlineLiveBlocks(blocks: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const b = al_at(blocks, i);
    const ins = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const next = xaAirM4bInlineLiveName(xaAirTermOp(term), xaAirTermArgs(term), candidates, live);
    return xaAirM4bInlineLiveBlocks(blocks, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveInsts(ins, 0n, al_len(ins), candidates, next));
  }
}

/** Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions. */
export function xaAirM4bInlineLiveFns(fns: unknown, candidates: unknown, live: unknown): unknown {
  if ((fns === null)) {
    return live;
  } else {
    const blocks = xaAirFnBlocks(head(fns));
    return xaAirM4bInlineLiveFns(tail(fns), candidates, xaAirM4bInlineLiveBlocks(blocks, 0n, al_len(blocks), candidates, live));
  }
}

/** Keep emitted code in order; retain runtime hooks even when they have no source-level callers. */
export function xaAirM4bInlineShakeFns(fns: unknown, candidates: unknown, live: unknown, dead: unknown, kept: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(kept), dead);
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    if ((candidates.has(name) &&
      (!live.has(name)) &&
      (!al_truthy(xaFpStdHookP(name))) &&
      (!al_truthy(xaAirRtJitFnNameP(name))))) {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, mapPut(dead, name, true), kept);
    } else {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, dead, cons(fn, kept));
    }
  }
}

/** Drop closure and backtrace data for the private definitions removed from codegen. */
export function xaAirM4bInlineKeepOrd(names: unknown, dead: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineKeepOrd(tail(names), dead, (dead.has(head(names)) ? acc : cons(head(names), acc)));
  }
}

/** Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state. */
export function xaAirM4bWorkerCmod(mod: unknown, prof: unknown): unknown {
  return makeXaCmod(
    null,
    null,
    xaCmodXcmid(mod),
    (al_truthy(prof) ? xaCmodXcmfuns(mod) : null),
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmsyms(mod),
    null,
    xaCmodXcmstrs(mod),
    null,
    xaCmodXcmbigs(mod),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmprof(mod),
    xaCmodXcmobjpfx(mod),
    xaCmodXcmpure(mod),
    xaCmodO2P(mod),
    xaCmodXcmqlbls(mod),
    xaCmodXcmdbg(mod)
  );
}

/**
 * Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
 * registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
 */
export function xaAirM4bParFusedChunk(task: unknown): unknown {
  const k = nth(0n, task);
  const baseId = nth(1n, task);
  const baseDid = nth(2n, task);
  const chunkDefs = nth(3n, task);
  const cmodp = nth(4n, task);
  const fnSigs = nth(5n, task);
  const fnLblMap0 = nth(6n, task);
  const topFn = nth(7n, task);
  const wopts = nth(8n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
  const inlineP = nth(2n, wopts);
  const pureClo = nth(3n, wopts);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureClo, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataMap = xaAirBuildDataMapLoop(chunkData, new Map());
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const hfuncs1 = (al_truthy(inlineP) ? xaAirOptHKnownCloLocal(hfuncs) : hfuncs);
    const objpfx = xaCat3("_c", al_str(k), "_");
    const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs1, fnLblMap0, objpfx, 0n);
    const m0a = xaCmodUpd(
      cmodp,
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
    const m0 = xaCmodUpd(m0a, _data, xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)));
    const bcloTbl = (al_truthy(initJitP) ? new Map() : xaAirRtBcloTable());
    const target = xaAirRaTargetX64();
    const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
    const res = xaAirM4bParFusedChunkLoop(hfuncs1, dataKinds, fnLblMap, dataMap, bcloTbl, m0, xaStreamNew(0n, null), null, target, initJitP, new Map(), null, new Map(), null, pctx);
    const mf = nth(0n, res);
    const csst = nth(1n, res);
    const sdefs = nth(2n, res);
    const jit0 = nth(3n, res);
    const bseen0 = nth(4n, res);
    const bacc0 = nth(5n, res);
    const rtRefs = nth(6n, res);
    const b1 = (
      al_truthy(jit0)
        ? cons(bseen0, bacc0)
        : xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0)
    );
    const b2 = (al_truthy(jit0) ? b1 : xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, head(b1), tail(b1)));
    const b3 = (al_truthy(jit0) ? b2 : xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, head(b2), tail(b2)));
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
      xaCmodXcmquos(mf),
      xaCmodXcmdata(mf)
    ];
    return [pchunk, jitF, bclos, (al_truthy(jitF) ? null : rtRefs)];
  }
}

/** Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs. */
export function xaAirM4bUnpackFusedLoop(rawVec: unknown, idx: unknown, n: unknown, chunksRev: unknown, jitP: unknown, bseen: unknown, bacc: unknown, rseen: unknown, racc: unknown, hasQuosP: unknown): unknown {
  if ((idx >= n)) {
    return [xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, hasQuosP];
  } else {
    const it = al_at(rawVec, idx);
    const pch = nth(0n, it);
    const cjit = nth(1n, it);
    const cbclos = nth(2n, it);
    const crefs = nth(3n, it);
    const njit = (al_truthy(jitP) ? jitP : cjit);
    const nhq = (al_truthy(hasQuosP) ? hasQuosP : al_bool((!(nth(9n, pch) === null))));
    const br = (al_truthy(njit) ? cons(bseen, bacc) : xaAirM4bDedupRefsLoop(cbclos, bseen, bacc));
    const rr = (al_truthy(njit) ? cons(rseen, racc) : xaAirM4bDedupRefsLoop(crefs, rseen, racc));
    return xaAirM4bUnpackFusedLoop(rawVec, al_wrap((idx + 1n)), n, cons(pch, chunksRev), njit, head(br), tail(br), head(rr), tail(rr), nhq);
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
  return xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, null, al_bool((!al_truthy(xaCmodO2P(cmod0b)))));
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
    const linkMode = (al_truthy(compactP) ? sym("compact") : true);
    const er0 = xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, null);
    const extraRoots = (
      al_truthy(hasQuosP)
        ? cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
        : er0
    );
    const roots = (
      al_truthy(xaAirM4bMainExportP(cmod0b))
        ? extraRoots
        : xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, extraRoots, compactP)
    );
    const fast = (
      ((index === null) || al_truthy(xaCmodSandboxP(cmod0b)))
        ? null
        : xaAirM4bSelectRtTmpl(index, uRefs, roots, bcloTbl, prep, compactP)
    );
    if ((!(fast === null))) {
      return fast;
    } else {
      const r1 = xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index);
      const nm1 = xaAirRtRformNamesMap(nth(1n, r1), new Map());
      if ((al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", nm1)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", nm1)))))) {
        const r2 = xaAirRtShakenRawFromRefsOpts(
          "x86-64",
          uRefs,
          cons("rt_sandbox_worker_main", roots),
          linkMode,
          index
        );
        return xaAppendFast(r2, [xaAirRtRformNamesMap(nth(1n, r2), new Map())]);
      } else {
        return xaAppendFast(r1, [nm1]);
      }
    }
  }
}

/**
 * Template-only runtime selection for a static x86-64 compile: walk the dependency prefixes, order the reached routines
 * by the shards' link lines and keep only the portable data they reference, never loading the raw routine forms (their
 * lazily fixed quote images, merge and per-routine maps cost the critical path milliseconds and megabytes). Returns
 * (data routine-names nil nil visited), the shape of `xa-air-m4b-select-rt-raw-indexed` with names in place of forms
 * and the visited set (a superset that agrees on every routine name) as the kept-name set, or nil when a shard lacks
 * its link line, a reached routine lacks a record, or the template workers would not link the whole runtime. With the
 * wave's preparation `prep` the walk starts from its closed set, the data records come pre-parsed and a sixth element
 * holds (per-record-closure-lists) for the closure merge.
 */
export function xaAirM4bSelectRtTmpl(index: unknown, uRefs: unknown, roots: unknown, bcloTbl: unknown, prep: unknown, compactP: unknown): unknown {
  const li = xaAirM4bTmplStandaloneLinkInfo(index, compactP);
  if ((li === null)) {
    return null;
  } else {
    const rnames = head(li);
    const recs = nth(2n, li);
    const wl0 = xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs)));
    const v0 = xaAirM4bTmplReach(
      wl0,
      (
        ((prep === null) || (al_at(prep, 4n) === null) || (!(al_eq(compactP, al_at(prep, 7n)))))
          ? new Map()
          : al_at(prep, 4n)
      ),
      recs,
      head(tail(li)),
      bcloTbl,
      index
    );
    const v1 = (
      ((!(v0 === null)) &&
        al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", v0)))))
        ? xaAirM4bTmplReach(["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bcloTbl, index)
        : v0
    );
    const kept = ((v1 === null) ? null : xaAirM4bTmplKept(rnames, v1, recs, null));
    if ((xaListLen(kept) < 48n)) {
      return null;
    } else if ((prep === null)) {
      const pal = xaAirRtPalData();
      return [
        xaAirRtLiveDataForms(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), v1, null),
        kept,
        null,
        null,
        v1
      ];
    } else {
      const live = xaAirRtLiveDataItems(al_at(prep, 1n), v1, null, null);
      return [head(live), kept, null, null, v1, [tail(live)]];
    }
  }
}

/**
 * M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
 * stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
 * collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
 */
export function xaAirM4bStage2RtFromRefs(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, compactP: unknown): unknown {
  return xaAirM4bStage2RtPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, null, compactP);
}

/**
 * Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
 * A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
 */
export function xaAirM4bStage2RtPrep(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, prep: unknown, compactP: unknown): unknown {
  const bcloTbl = xaAirRtBcloTable();
  const index = ((prep === null) ? xaCompTmplIndex(xaAirM4bTmplTexts()) : al_at(prep, 5n));
  const raw = xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, prep, compactP);
  const rtData = nth(0n, raw);
  const rtRforms = nth(1n, raw);
  const rtFnLblMap = nth(3n, raw);
  const cliMainP = ((!al_truthy(usesJitP)) ? xaAirM4bMainExportP(cmod0b) : null);
  const sst1a = (
    ((!(prep === null)) && (!al_truthy(jitNoteP)) && al_equal(cliMainP, al_at(prep, 6n)))
      ? al_at(prep, 0n)
      : xaStreamAddIr(
        xaAirM4bTrampolineIrOpts(cliMainP),
        4194304n,
        xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : 176n), null)
      )
  );
  const sst1 = (
    al_truthy(usesJitP)
      ? xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a)
      : (() => {
        const stubs = xaAirM4bNonjitStubsIr(nth(4n, raw));
        if ((stubs === null)) {
          return sst1a;
        } else {
          return xaStreamAddIr(stubs, 4194304n, sst1a);
        }
      })()
  );
  const rpr = xaAirParLowerCompileRt(rtRforms, "x86-64", nth(2n, raw), (al_truthy(usesJitP) ? null : bcloTbl), rtData, rtFnLblMap, null, cmod0b, sst1, index);
  const cmod0d = nth(0n, rpr);
  const sst2 = nth(1n, rpr);
  const bcloRefs = (al_truthy(usesJitP) ? mapKeys(bcloTbl) : (pairp(nth(5n, raw)) ? xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2n, rpr), head(nth(5n, raw)))) : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), rtData, null, bcloTbl))));
  const jitSyms = (
    al_truthy(usesJitP)
      ? (() => {
        const rtData0 = xaAirM4bRtDataOpts(bcloRefs, null);
        const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
        return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
      })()
      : null
  );
  return [cmod0d, sst2, bcloRefs, jitSyms];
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
  const cmod0 = (
    (mtOpts === null)
      ? xaAirPrepCmodOpts(forms, capsStr, shk, null, pure, o2, null, null, true)
      : xaAirPrepCmodCore(forms, capsStr, shk, null, pure, o2, null, null, true, xaAirCliTcMode(), null, null, mtOpts)
  );
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const parP = (al_bool((sb === null)) && (al_bool((verifyP === null)) && al_bool((nF0 >= 160n))));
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
          const tasks = xaAirSplitChunksLoop(defs, 0n, nworkers, qd, rd, 0n, 1000000n, fnSigs, topFn, pureClo, null, null, null);
          const resVec = pmapVec(xaAirM4bParVhlChunk, tasks);
          const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
          const lfuncs = head(mpr);
          const modData = tail(mpr);
          const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
          const cmod0b = xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0);
          const dataMap = xaAirBuildDataMapLoop(modData, new Map());
          const lmod = xaAirMkMod("module", modData, lfuncs, ["target-independent"]);
          return [fnLblMap, cmod0b, dataMap, lmod];
        }
      })()
      : (() => {
        const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
        const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
        const hfuncs0 = xaAirModFuncs(hmod);
        const modData = xaAirModData(hmod);
        const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
        const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
        const dataMap = xaAirBuildDataMapLoop(modData, new Map());
        const lmod = xaAirOptCompileHmod(null, hmod);
        return [fnLblMap, cmod0b, dataMap, lmod];
      })()
  );
  const fnLblMap = nth(0n, resPr);
  const cmod0b = nth(1n, resPr);
  const dataMap = nth(2n, resPr);
  const lmod = nth(3n, resPr);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  return [topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0];
}

/**
 * M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
 * compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
 */
export function xaAirM4bStage2RtOpts(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown): unknown {
  const uRefs = (
    (al_truthy(usesJitP) || (lmod === null))
      ? null
      : xaAirRtShakeScanModFns(xaAirModFuncs(lmod), null)
  );
  return xaAirM4bStage2RtFromRefs(uRefs, cmod0b, usesJitP, bcloRefs0, null, jitNoteP, al_bool((!al_truthy(xaCmodO2P(cmod0b)))));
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
  const hd = xaAirPrepCmodHead(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true, xaAirCliTcMode(), null, null, null);
  const mod1c = al_at(hd, 0n);
  const mres0 = al_at(hd, 1n);
  const r = xaTry(
    (() => {
      return xaAirM4bOverlapElf(mod1c, mres0, o2, prof);
    })
  );
  if (al_equal(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod1c, mres0, o2), prof);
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
  const fnLblMap = nth(4n, task);
  const dataMap = nth(5n, task);
  const topFn = nth(6n, task);
  const wopts = nth(7n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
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
    null
  );
  const bcloTbl = (al_truthy(initJitP) ? new Map() : xaAirRtBcloTable());
  const target = xaAirRaTargetX64();
  const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
  const res = xaAirM4bParFusedChunkLoop(chunkHfuncs, dataKinds, fnLblMap, dataMap, bcloTbl, m0, xaStreamNew(0n, null), null, target, initJitP, new Map(), null, new Map(), null, pctx);
  const mf = nth(0n, res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const jit0 = nth(3n, res);
  const bseen0 = nth(4n, res);
  const bacc0 = nth(5n, res);
  const rtRefs = nth(6n, res);
  const b2 = (
    al_truthy(jit0)
      ? cons(bseen0, bacc0)
      : xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, bseen0, bacc0)
  );
  const b3 = (al_truthy(jit0) ? b2 : xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, head(b2), tail(b2)));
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
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf)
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
        return xaAirParRtLowerCompileLoop(rtRforms, "x86-64", sigs, null, fullLblMap, rtDm, m0, xaStreamNew(0n, null), null, target, null, tmpl);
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
    xaAirRtJitSymsFrom(rtFnLblMap)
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
  const compactP = al_bool((!(al_truthy(nth(3n, task)))));
  const li = xaAirM4bTmplStandaloneLinkInfo(index, compactP);
  return [
    xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304n, xaStreamNew(176n, null)),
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

/**
 * Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus the runtime preparation task `prep`
 * ((cmodp ir-data), see `xa-air-m4b-rt-prep`) queued after the chunks. A pending deferred type check `chk` runs as the
 * last task, so the heaviest (first) chunk still starts at once on the calling thread; any wave error sends
 * `xa-compile-air-m4b-elf-full-prof` to its canonical fallback, so a type error still outranks every codegen trap.
 * Returns (chunk-results . preparation).
 */
export function xaAirM4bPmapFused(tasks: unknown, tag: unknown, chk: unknown, prep: unknown): unknown {
  const n = al_len(tasks);
  const tail_2 = cons(cons(sym("rtprep"), prep), ((chk === null) ? null : [cons(sym("tychk"), chk)]));
  const rv = pmapVec(
    xaAirM4bChkWaveWorker,
    xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, al_wrap((n - 1n)), tail_2))
  );
  return cons(xaAirVecFromLoop(rv, 0n, n, null), al_at(rv, n));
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
  const sst0 = xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : 176n), null);
  const sst1a = xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304n, sst0);
  const sst1 = xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a);
  const rpos0 = head(sst1);
  const rpad0 = xaAlign16Pad(rpos0);
  const rpr = xaParMergeChunksRange(resVec, rtOff, al_wrap((rtOff + 1n)), cmodp, 4194304n, al_wrap((rpos0 + rpad0)), nth(1n, sst1), xaPushNops(rpad0, nth(2n, sst1)), xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
  const cmod0d = head(rpr);
  const sst2 = tail(rpr);
  const rtJitCands = nth(11n, al_at(resVec, rtOff));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const rtData0 = xaAirM4bRtDataOpts(bcloRefs, null);
  const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
  const jitSyms = xaAirRtFilterDefinedSyms(rtJitCands, defLbls, null);
  const upos0 = head(sst2);
  const upad0 = xaAlign16Pad(upos0);
  const fpr = xaParMergeChunksRange(resVec, 0n, kUser, cmod0d, 4194304n, al_wrap((upos0 + upad0)), nth(1n, sst2), xaPushNops(upad0, nth(2n, sst2)), xaCmodXcmcold(cmod0d), xaCmodXcmsyms(cmod0d), xaCmodXcmsymord(cmod0d), xaCmodXcmstrs(cmod0d), xaCmodXcmstrord(cmod0d), xaCmodXcmbigs(cmod0d), xaCmodXcmbigord(cmod0d), xaCmodXcmquos(cmod0d), xaCmodXcmdata(cmod0d), true);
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
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const dataKinds = xaAirH2lBuildDataKinds(modData, new Map());
  const cmodp = xaAirPreinternDataLoop(modData, cmod0b);
  const fSp = xaAirSplitTopFn(hfuncs, topFn, xaCmodXcmfuns(cmodp), null, null);
  const uHfns = head(fSp);
  const topHfns = tail(fSp);
  const hjit = xaAirM4bHfuncsJitP(hfuncs);
  const cmodBclos0 = (al_truthy(hjit) ? null : xaAirRtCollectBcloRefs(null, cmodp));
  const preJitP = (al_truthy(hjit) ? hjit : xaAirM4bAnyFullRuntimeRefP(cmodBclos0));
  const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
  const id0 = xaCmodXcmid(cmodp);
  const nU = xaListLen(uHfns);
  const nchunks = xaAirChooseNchunks(nU, preJitP);
  const uChunks = xaAirLptPartition(xaAirWeightHfnsLoop(uHfns, null), nchunks);
  const kUser = xaListLen(uChunks);
  const wopts = [preJitP, prof];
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
    const wave = xaAirM4bPmapFused(allTasks, sym("hfn"), chk, [null, modData, xaAirM4bMainExportP(cmodp), xaCmodO2P(cmodp)]);
    const rawVec = head(wave);
    const prep = tail(wave);
    const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
    const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, null);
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
    const hasQuosP = nth(4n, unp);
    const mdBclos = (al_truthy(jitChunks) ? null : al_at(prep, 3n));
    const cmodBclos = (al_truthy(jitChunks) ? null : cmodBclos0);
    const bcloRefs0 = (
      al_truthy(jitChunks)
        ? null
        : xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos))
    );
    const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
    const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
    const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
    const s2 = xaAirM4bStage2RtPrep(uRefs, cmodRt0, usesJitP, bcloRefs0, hasQuosP, jitNoteP, prep, al_bool((!al_truthy(xaCmodO2P(cmodRt0)))));
    const cmod0d = nth(0n, s2);
    const sst2 = nth(1n, s2);
    const bcloRefs = nth(2n, s2);
    const jitSyms = nth(3n, s2);
    const pos0 = head(sst2);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst2));
    const fpr = xaParMergeChunksOpts(userResVec, 0n, cmod0d, 4194304n, pos0a, nth(1n, sst2), acc0a, xaCmodXcmcold(cmod0d), xaCmodXcmsyms(cmod0d), xaCmodXcmsymord(cmod0d), xaCmodXcmstrs(cmod0d), xaCmodXcmstrord(cmod0d), xaCmodXcmbigs(cmod0d), xaCmodXcmbigord(cmod0d), xaCmodXcmquos(cmod0d), xaCmodXcmdata(cmod0d), true);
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
        : xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
    );
    const rtdata = xaAirM4bRtDataOpts(bcloRefsF, jitSyms);
    const udata = xaAirM4bUserDataQs(modf, tail(iq));
    return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
  }
}

/**
 * Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
 * (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
 */
export function xaAirM4bO2InlineSinglePass(cmod: unknown, plan: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const defs = nth(1n, tail(sr));
  const pureClo = xaAirLCmodPureCloP(cmod, true);
  const hd = xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo);
  const fns = head(hd);
  const data = tail(hd);
  const kinds = xaAirOptHInlineBuildDataKinds(data, new Map());
  const cands = xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, new Map());
  const picked = (
    (al_len(cands) === 0n)
      ? cons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
      : (() => {
        const origInsts = xaAirM4bCountFnsInsts(fns, 0n);
        const rw = xaAirM4bInlineAirFns(fns, cands, null);
        const live = xaAirM4bInlineLiveFns(rw, cands, new Map());
        const shaken = xaAirM4bInlineShakeFns(rw, cands, live, new Map(), null);
        const hfuncsInl = xaAirOptHInlineM4bFns(head(shaken), kinds);
        const inlInsts = xaAirM4bCountFnsInsts(hfuncsInl, 0n);
        const delta = al_wrap((inlInsts - origInsts));
        const rtEst = (al_truthy(xaAirM4bHfuncsJitP(fns)) ? 18000n : 6000n);
        if (((delta <= 0n) || ((delta * 100n) <= al_wrap((origInsts + rtEst))))) {
          const ord = xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), tail(shaken), null);
          return cons(xaCmodUpd(cmod, _funord, ord), hfuncsInl);
        } else {
          return cons(cmod, xaAirOptHInlineM4bFns(fns, kinds));
        }
      })()
  );
  const finalCmod = head(picked);
  const finalFns = tail(picked);
  if ((xaListLen(finalFns) >= 16n)) {
    return xaAirM4bFinishHmodPar(finalCmod, topFn, null, finalFns, data, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    return xaAirM4bFinishHmod(finalCmod, topFn, null, null, true, xaAirMkMod("module", data, finalFns, ["target-independent"]));
  }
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
 * `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
 * the parallel codegen wave, or before codegen on the sequential paths.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfChk(cmod: unknown, prof: unknown, chk: unknown): unknown {
  const verifyP = al_or(xaCmodSandboxP(cmod), () => al_bool((!(xaCmodCaps(cmod) === null))));
  const enabled = (
    al_truthy(xaCmodO2P(cmod))
      ? (al_bool((!al_truthy(verifyP))) && al_bool((!(al_truthy(xaAirM4bNoInlineP(cmod, prof))))))
      : null
  );
  const plan = (al_truthy(enabled) ? xaAirM4bInlinePlan(cmod) : new Map());
  if ((al_len(plan) > 0n)) {
    return xaAirM4bO2InlineSinglePass(cmod, plan, chk);
  } else {
    return xaCompileAirM4bCmodElfPlan(cmod, prof, chk);
  }
}

/**
 * Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
 * pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfPlan(cmod0: unknown, prof: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const noInl = xaAirM4bNoInlineP(cmod0, prof);
  const inlineP = (
    al_truthy(xaCmodO2P(cmod0))
      ? (al_bool((noInl === null)) && al_bool((verifyP === null)))
      : null
  );
  const parFusedP = (al_bool((sb === null)) && (al_bool((verifyP === null)) && al_bool((nF0 >= 64n))));
  if (al_truthy(parFusedP)) {
    const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
    const sr = xaAirLScanCmod(cmod0, topFn, null);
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
      const wopts = [preJitP, prof, inlineP, xaAirLCmodPureCloP(cmod0, true)];
      const nchunks = xaAirChooseNchunks(xaListLen(defs), preJitP);
      const uChunks = xaAirLptPartition(xaAirWeightDefsLoop(defs, null), nchunks);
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
        const uTasks = xaAirM4bMkDefTasks(uChunks, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, null, null);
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
        const wave = xaAirM4bPmapFused(allTasks, sym("def"), chk, [cmodp, null, xaAirM4bMainExportP(cmodp), xaCmodO2P(cmodp)]);
        const rawVec = head(wave);
        const prep = tail(wave);
        const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
        const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, null);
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
        const hasQuosP = nth(4n, unp);
        const cmodBclos = (al_truthy(jitChunks) ? null : al_at(prep, 2n));
        const bcloRefs0 = (al_truthy(jitChunks) ? null : xaAirM4bMergeBclos(chunkBclos, cmodBclos));
        const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
        const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
        const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
        const s2 = xaAirM4bStage2RtPrep(uRefs, cmodRt0, usesJitP, bcloRefs0, hasQuosP, jitNoteP, prep, al_bool((!al_truthy(xaCmodO2P(cmodRt0)))));
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const jitSyms = nth(3n, s2);
        const pos0 = head(sst2);
        const pad0 = xaAlign16Pad(pos0);
        const pos0a = al_wrap((pos0 + pad0));
        const acc0a = xaPushNops(pad0, nth(2n, sst2));
        const fpr = xaParMergeChunksOpts(userResVec, 0n, cmod0d, 4194304n, pos0a, nth(1n, sst2), acc0a, xaCmodXcmcold(cmod0d), xaCmodXcmsyms(cmod0d), xaCmodXcmsymord(cmod0d), xaCmodXcmstrs(cmod0d), xaCmodXcmstrord(cmod0d), xaCmodXcmbigs(cmod0d), xaCmodXcmbigord(cmod0d), xaCmodXcmquos(cmod0d), xaCmodXcmdata(cmod0d), true);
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
            : xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
        );
        const rtdata = xaAirM4bRtDataOpts(bcloRefsF, jitSyms);
        const udata = xaAirM4bUserDataQs(modf, tail(iq));
        return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
      }
    }
  } else {
    const _c = xaAirRunDeferredChk(chk);
    const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod);
  }
}

/** Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data. */
export function xaAirM4bFinishHmod(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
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
  const lmod = (
    (prof === null)
      ? lmod0
      : xaAirMkMod(
        xaAirModName(lmod0),
        xaAirModData(lmod0),
        xaAirAttachProfFidsLoop(xaAirModFuncs(lmod0), xaCmodXcmfuns(cmod0b), topFn, null),
        xaAirModAttrs(lmod0)
      )
  );
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmod0b);
  const s2 = xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP);
  const cmod0d = nth(0n, s2);
  const sst2 = nth(1n, s2);
  const bcloRefs = nth(2n, s2);
  const jitSyms = nth(3n, s2);
  const ipr = xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2);
  const modf = head(ipr);
  const sstf = tail(ipr);
  const bcloRefsF = (
    al_truthy(usesJitP)
      ? bcloRefs
      : xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
  );
  const rtdata = xaAirM4bRtDataOpts(bcloRefsF, jitSyms);
  const udata = xaBuildUserDataPooled(modf);
  return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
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

/** Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElf(forms: unknown): unknown {
  const packed = xaCompileAirM4bElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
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

/** Parse a dotted major.minor[.patch] Apple version string into packed Mach-O LC_BUILD_VERSION u32 (0 if nil/empty). */
export function xaObjParseVerParts(s: unknown, i: unknown, n: unknown, cur: unknown, parts: unknown): unknown {
  if ((i >= n)) {
    return reverse(cons(cur, parts));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      return xaObjParseVerParts(s, al_wrap((i + 1n)), n, 0n, cons(cur, parts));
    } else {
      return xaObjParseVerParts(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((cur * 10n)) + al_wrap((c - 48n)))), parts);
    }
  }
}

/** Convert an optional version string ("14.0" / "17.2.1") or integer into Mach-O packed u32 version. */
export function xaObjParseVer(v: unknown): unknown {
  if ((v === null)) {
    return 0n;
  } else if (numberp(v)) {
    return v;
  } else if (((!stringp(v)) || (al_len(v) === 0n))) {
    return 0n;
  } else {
    const ps = xaObjParseVerParts(v, 0n, al_len(v), 0n, null);
    const maj = (pairp(ps) ? head(ps) : 0n);
    const min_2 = ((pairp(ps) && pairp(tail(ps))) ? head(tail(ps)) : 0n);
    const pat = ((pairp(ps) && pairp(tail(ps)) && pairp(tail(tail(ps)))) ? head(tail(tail(ps))) : 0n);
    return xaMachoPackVer(maj, min_2, pat);
  }
}

/** Extract lowercased alien-fn names from export-c declarations so tree-shaking retains all C-exported roots. */
export function xaObjExportFnNames(exps: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return reverse(acc);
  } else {
    const afn = stringDowncase(al_str(xaFfiExpAlienFn(head(exps))));
    return xaObjExportFnNames(tail(exps), cons(afn, acc));
  }
}

/** Extract C symbol names from export-c declarations for object-file global symbol table export. */
export function xaObjExportCSyms(exps: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return reverse(acc);
  } else {
    return xaObjExportCSyms(tail(exps), cons(xaFfiExpCSym(head(exps)), acc));
  }
}

/** Extract lowercased Alien function names from static ffi-callback descriptors for tree-shaker rooting. */
export function xaObjCbFnNames(cbs: unknown, acc: unknown): unknown {
  if ((cbs === null)) {
    return reverse(acc);
  } else {
    const afn = stringDowncase(al_str(nth(1n, head(cbs))));
    return xaObjCbFnNames(tail(cbs), cons(afn, acc));
  }
}

/**
 * Prepare a cmod for multi-target --out-obj compilation with mt-opts attached and export-c, callback, and
 * standalone C-main entry (`xa-cli-main`/`main` outside --lib) roots preserved; `&rest` calls are normalized before the
 * `-O2` arity precheck and the `apply` proper-list guard prelude is kept, exactly as in `xa-air-prep-cmod-head`.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodMt(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown, contracts: unknown, tcMode: unknown, mtOpts: unknown): unknown {
  return xaAirPrepCmodMtStash(forms, capsStr, shk, o2, contracts, tcMode, mtOpts, null);
}

/**
 * `xa-air-prep-cmod-mt` with `allow-stash` admitting the host actor stash ops (`__xa_recv_stash_take` /
 * `__xa_recv_stash_put`) like `xa-compile-air-m4b-elf-eval`, for the trusted `tools/xa_eval_ext.aln` evaluator object.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodMtStash(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown, contracts: unknown, tcMode: unknown, mtOpts: unknown, allowStash: unknown): unknown {
  const cspec = xaParseCapsSpec(capsStr);
  const cflags0 = ((al_truthy(contracts) || (!(cspec === null))) ? [contracts, cspec, null, null] : null);
  const strictTc = al_eq(tcMode, sym("strict"));
  const noTc = (al_bool((!al_truthy(strictTc))) && al_bool((!(tcMode === null))));
  const cflags1 = xaCflagsWithTc(cflags0, noTc, strictTc);
  const cflags = xaCflagsWithMt(cflags1, mtOpts);
  const upm = xaExpandUserMacrosPm(forms, allowStash, null);
  const uforms = head(upm);
  const hasUserStd = al_bool((!(xaPrepUserStdDefs(uforms, null) === null)));
  const hmask = xaAirNeededHookMask(uforms, true, hasUserStd);
  const needsPlp = xaAirRestApplyPlpP(uforms);
  const needEmbed = (
    al_truthy(hasUserStd)
      ? hasUserStd
      : (al_truthy(needsPlp) ? needsPlp : al_bool((!((hmask & 96n) === 0n))))
  );
  const pforms = xaModLocalizeGenPrivs(xaPrepFormsOpts(uforms, needEmbed, allowStash), tail(upm));
  const stdRoots0a = xaAirStdRoots(true, (al_truthy(shk) ? 0n : hmask), null);
  const stdRoots0 = (al_truthy(needsPlp) ? cons("xa-std-proper-list-p", stdRoots0a) : stdRoots0a);
  const mod0a = xaCmodNew();
  const xcmo2 = [o2, null, null, cflags];
  const mod0 = xaCmodUpd(mod0a, _prof, null, _pure, true, _o2, xcmo2);
  const mod1 = xaRstlLowerCmod(xaScanTopLoopPre(pforms, mod0));
  const ffi = xaCmodFfi(mod1);
  const exps = (pairp(ffi) ? tail(ffi) : null);
  const cbs = xaFfiCollectCallbacks(mod1);
  const expRoots = xaObjExportFnNames(exps, null);
  const cbRoots = xaObjCbFnNames(cbs, null);
  const entRoots = ((pairp(mtOpts) && (nth(2n, mtOpts) === null)) ? ["xa-cli-main", "main"] : null);
  const stdRoots = xaAppendFast(entRoots, xaAppendFast(cbRoots, xaAppendFast(expRoots, stdRoots0)));
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, al_bool((shk === null))));
  const mod1s = xaAirShakeMod(mod1u, shk, stdRoots, hasUserStd);
  const _dead = xaAirCheckDroppedUserFns(mod1u, mod1s);
  const mod1c = xaCheckCapsMod((((shk === null) || (xaCmodCaps(mod1s) === null)) ? mod1s : xaCheckFnCapsMod(mod1s, true)));
  const mres0 = (al_truthy(o2) ? xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), null) : null);
  const prety = (al_truthy(o2) ? xaO2PrecheckTypesWith(mod1c, mres0) : null);
  const mod1pre = (al_truthy(o2) ? xaO2PrecheckModWith(mod1c, mres0) : mod1c);
  const mod1t = (
    al_truthy(o2)
      ? nth(0n, xaO2TransformModMresOpts(mod1pre, mres0, al_bool((!(prety === null)))))
      : mod1pre
  );
  return xaTraceCacheRetcounts(xaInferTypesModOpts(mod1t, al_bool((prety === null)), true));
}

/**
 * Build the extra runtime root list required by --out-obj (--lib lifecycle, FFI marshalers, PAL, and main init).
 * BigInt literals and quoted constants (xa_init_program decodes them with rt_cstr_to_num) add that root in
 * xa-obj-rt-roots-for; `rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging.
 */
export function xaObjRtExtraRoots(libP: unknown, hasFfiP: unknown, bcloFlbls: unknown): unknown {
  const base = [
    "rt_gc_run",
    "rt_alloc_slow",
    "rt_cons_slow",
    "rt_err_arity",
    "rt_err_notfn",
    "rt_sb_stack_err",
    "rt_err_catch_depth",
    "rt_bad_ret",
    "rt_arena_unwind_to_depth",
    "rt_freeze_const_globals",
    "rt_intern_buf",
    "rt_b_vec",
    "rt_b_f64",
    "rt_rem_slot",
    "rt_w2p_alloc_vec_nil",
    "rt_pal_init_fsgsbase",
    "rt_pal_mmap_anon_raw",
    "rt_pal_munmap_raw",
    "rt_pal_stack_limit_raw",
    "rt_pal_futex_table_init",
    "rt_pal_futex_table_destroy",
    "rt_pal_exit"
  ];
  const ffiRoots = (
    al_truthy(hasFfiP)
      ? [
        "rt_ffi_i64_to_val",
        "rt_ffi_u64_to_val",
        "rt_ffi_val_to_i64",
        "rt_ffi_val_to_u64",
        "rt_ffi_val_to_i32",
        "rt_ffi_val_to_u32",
        "rt_ffi_box_f64",
        "rt_ffi_val_to_f64",
        "rt_ffi_val_to_f32",
        "rt_ffi_val_to_bool",
        "rt_ffi_bool_to_val",
        "rt_ffi_cstr_to_val",
        "rt_ffi_val_to_cstr_buf",
        "rt_ffi_cleanup_unwind",
        "rt_ffi_cleanup_pop_one",
        "rt_ffi_set_last_err",
        "rt_ffi_clear_last_err",
        "rt_ffi_set_last_err_val"
      ]
      : null
  );
  const modeRoots = (
    al_truthy(libP)
      ? [
        "rt_lib_init",
        "rt_lib_attach_tc",
        "rt_lib_thread_detach",
        "rt_lib_shutdown",
        "rt_lib_last_error",
        "rt_lib_init_globals_on_tc",
        "rt_lib_tc_destroy",
        "rt_ffi_cleanup_unwind",
        "rt_ffi_set_last_err_val"
      ]
      : ["rt_init_main_tc"]
  );
  return xaAppendFast(bcloFlbls, xaAppendFast(modeRoots, xaAppendFast(ffiRoots, base)));
}

/**
 * Extend the --out-obj runtime roots with the xa_init_program roots of xa-obj-init-rt-roots (rt_cstr_to_num whenever
 * cmod interned BigInt literals or quoted constants).
 */
export function xaObjRtRootsFor(cmod: unknown, libP: unknown, hasFfiP: unknown, bcloFlbls: unknown): unknown {
  return xaAppendFast(xaObjInitRtRoots(cmod), xaObjRtExtraRoots(libP, hasFfiP, bcloFlbls));
}

/**
 * Build the set of legitimate external symbols of a relocatable object: every libc/libSystem symbol the runtime
 * imports (PAL call-ext targets) plus the user's extern-c C symbols.
 */
export function xaObjAllowedExts(exts: unknown): unknown {
  const m0 = xaObjStrSetLoop(xaAirRtPalImportNames(), new Map());
  return xaObjStrSetLoop(xaObjExternCSyms(exts, null), m0);
}

/**
 * Target-aware xa-obj-allowed-exts: Windows objects also import the Win32 PAL symbols (kernel32 and friends) and the
 * GetLastError/SetLastError pair the Win64 entry wrappers call to preserve the caller's last-error value.
 */
export function xaObjAllowedExtsTd(exts: unknown, td: unknown): unknown {
  const m = xaObjAllowedExts(exts);
  if (((!(td === null)) && al_truthy(xaAirRtTargetWindowsP(td)))) {
    return xaObjStrSetLoop(cons("GetLastError", cons("SetLastError", xaAirRtPalWinImportNames())), m);
  } else {
    return m;
  }
}

/** Insert every string of xs into map m as a key mapped to t. */
export function xaObjStrSetLoop(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xaObjStrSetLoop(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Collect the C symbols of extern-c declarations. */
export function xaObjExternCSyms(exts: unknown, acc: unknown): unknown {
  if ((exts === null)) {
    return reverse(acc);
  } else {
    return xaObjExternCSyms(tail(exts), cons(xaFfiExtCSym(head(exts)), acc));
  }
}

/**
 * Fail closed at compile time when an undefined reference is not a runtime import or user extern-c symbol: a
 * missing internal rt_* /xa_* routine or label must never become an undefined import resolved by the host link.
 */
export function xaObjCheckExts(extSyms: unknown, allowed: unknown): unknown {
  if ((extSyms === null)) {
    return true;
  } else if (allowed.has(head(extSyms))) {
    return xaObjCheckExts(tail(extSyms), allowed);
  } else {
    throw new Error(("xa-compile-air-obj: unresolved internal symbol " + (al_str(head(extSyms)) + " (not a runtime libc import or extern-c symbol)")));
  }
}

/**
 * Reject extern-c C symbols that name a label defined inside the object: the call would bind to the internal
 * routine with the C ABI instead of the foreign function.
 */
export function xaObjCheckExternCollisions(exts: unknown, defM: unknown): unknown {
  if ((exts === null)) {
    return true;
  } else if (defM.has(xaFfiExtCSym(head(exts)))) {
    throw new Error(("FFI error: extern-c symbol " + (xaFfiExtCSym(head(exts)) + " collides with an internal symbol of the compiled object")));
  } else {
    return xaObjCheckExternCollisions(tail(exts), defM);
  }
}

/**
 * Fail closed when an exported global name (export-c or lifecycle/main symbol, the keys of watch) is defined twice
 * in a normalized x86-64 IR stream: an export colliding with an internal label would otherwise silently resolve to
 * whichever definition the assembler saw last. Returns the updated seen map.
 */
export function xaObjX64CheckDupLabels(insts: unknown, watch: unknown, seen: unknown): unknown {
  if ((insts === null)) {
    return seen;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && (head(ins) === 0n) && watch.has(nth(1n, ins)))) {
      const lbl = nth(1n, ins);
      if (seen.has(lbl)) {
        throw new Error(("FFI error: exported symbol " + (al_str(lbl) + " collides with an internal symbol")));
      } else {
        return xaObjX64CheckDupLabels(tail(insts), watch, mapPut(seen, lbl, true));
      }
    } else {
      return xaObjX64CheckDupLabels(tail(insts), watch, seen);
    }
  }
}

/** AArch64 twin of xa-obj-x64-check-dup-labels over `(lbl NAME)` code/data forms. */
export function xaObjA64CheckDupLabels(forms: unknown, watch: unknown, seen: unknown): unknown {
  if ((forms === null)) {
    return seen;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("lbl")) && watch.has(nth(1n, f)))) {
      const lbl = nth(1n, f);
      if (seen.has(lbl)) {
        throw new Error(("FFI error: exported symbol " + (al_str(lbl) + " collides with an internal symbol")));
      } else {
        return xaObjA64CheckDupLabels(tail(forms), watch, mapPut(seen, lbl, true));
      }
    } else {
      return xaObjA64CheckDupLabels(tail(forms), watch, seen);
    }
  }
}

/** Insert the car of every (label . offset) pair (relocated .bss buffers) into map m as a key mapped to t. */
export function xaObjPairKeySet(pairs: unknown, m: unknown): unknown {
  if ((pairs === null)) {
    return m;
  } else {
    return xaObjPairKeySet(tail(pairs), mapPut(m, head(head(pairs)), true));
  }
}

/** Index every `(lbl NAME)` of an AArch64 code/data form list into map m. */
export function xaObjA64LabelSet(forms: unknown, m: unknown): unknown {
  if ((forms === null)) {
    return m;
  } else {
    const f = head(forms);
    return xaObjA64LabelSet(tail(forms), ((pairp(f) && al_eq(head(f), sym("lbl"))) ? mapPut(m, nth(1n, f), true) : m));
  }
}

/**
 * Runtime roots the generated `xa_init_program` needs beyond the user module: `rt_cstr_to_num` parses BigInt literals
 * (standalone or inside quoted constants), matching the `--out-elf` root rule.
 */
export function xaObjInitRtRoots(cmod: unknown): unknown {
  if (((xaCmodXcmbigord(cmod) === null) && (xaCmodXcmquos(cmod) === null))) {
    return null;
  } else {
    return ["rt_cstr_to_num"];
  }
}

/** Resolve an export-c alien-fn symbol to its mangled AIR function label from fn-lbl-map. */
export function xaObjResolveFnLbl(fname: unknown, fnLblMap: unknown): unknown {
  const k = stringDowncase(al_str(fname));
  const hit = xaSbGet(k, fnLblMap);
  if ((hit === null)) {
    throw new Error(("xa-compile-air-obj: export-c function label not found: " + k));
  } else {
    return head(tail(hit));
  }
}

/** Pick standalone C main entry label ("xa-cli-main" or "main") from fn-lbl-map, or nil if none defined. */
export function xaObjPickEntryLbl(fnLblMap: unknown): unknown {
  const h1 = xaSbGet("xa-cli-main", fnLblMap);
  if ((!(h1 === null))) {
    return head(tail(h1));
  } else {
    const h2 = xaSbGet("main", fnLblMap);
    if ((!(h2 === null))) {
      return head(tail(h2));
    } else {
      return null;
    }
  }
}

/** Compile a list of AIR-L functions to x86-64 peepholed IR lists for target descriptor td, threading cmod. */
// local
function xaObjX64CompileFnsTdLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, raTgt: unknown, td: unknown, nogc: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, reverse(acc));
  } else {
    const res = xaBeX64CompileFnTdNogc(head(funcs), fnLblMap, dataMap, cmod, null, null, raTgt, td, nogc);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const pl = tail(res);
      return xaObjX64CompileFnsTdLoop(tail(funcs), fnLblMap, dataMap, xaCmodUpd(nth(1n, pl), _code, null), raTgt, td, nogc, cons(xaPeepholeForMod(nth(0n, pl), nth(1n, pl)), acc));
    }
  }
}

/** Compile a list of AIR-L functions to x86-64 IR for td, threading module-wide nogc facts. */
export function xaObjX64CompileFnsTd(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, raTgt: unknown, td: unknown, acc: unknown): unknown {
  return xaObjX64CompileFnsTdLoop(funcs, fnLblMap, dataMap, cmod, raTgt, td, xaBeX64ComputeNogcFns(funcs), acc);
}

/** Compile a list of AIR-L functions to x86-64 peepholed IR lists, threading cmod. */
export function xaObjX64CompileFns(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, acc: unknown): unknown {
  return xaObjX64CompileFnsTd(funcs, fnLblMap, dataMap, cmod, xaAirRaTargetX64(), null, acc);
}

/** Flatten a list of IR instruction lists into one forward IR list tail-recursively. */
export function xaObjFlattenIrsRev(irs: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return reverse(acc);
  } else {
    return xaObjFlattenIrsRev(tail(irs), xaRevPrepend(head(irs), acc));
  }
}

/** Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map and target td. */
export function xaObjX64EmitTrampsTd(exps: unknown, libPfx: unknown, td: unknown, fnLblMap: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return xaObjFlattenIrsRev(reverse(acc), null);
  } else {
    const d = head(exps);
    const flbl = xaObjResolveFnLbl(xaFfiExpAlienFn(d), fnLblMap);
    const tir = xaBeX64EmitExportCTrampLblTd(d, libPfx, flbl, td);
    return xaObjX64EmitTrampsTd(tail(exps), libPfx, td, fnLblMap, cons(tir, acc));
  }
}

/** Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map. */
export function xaObjX64EmitTramps(exps: unknown, libPfx: unknown, fnLblMap: unknown, acc: unknown): unknown {
  return xaObjX64EmitTrampsTd(exps, libPfx, null, fnLblMap, acc);
}

/**
 * Emit a GC-scannable 2-root prologue for tc-r15 mode (pushing tagged nil in slot -32 to preserve -40-slot*8 offsets).
 * A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
 */
export function xaObjX64ProR15(nslots: unknown, acc: unknown): unknown {
  const _n = xaFrameSlotsCheck(nslots);
  const buf = xaAsm(acc, push(5n));
  const buf_2 = xaAsm(buf, movRr(5n, 4n));
  const buf_3 = xaAsm(buf_2, pushI(nslots));
  const buf_4 = xaAsm(buf_3, push(3n));
  const buf_5 = xaAsm(buf_4, push(14n));
  const buf_6 = xaAsm(buf_5, pushI(7n));
  return xaRtProSlots((nslots - 3n), buf_6);
}

/** Emit a 2-root epilogue for tc-r15 mode restoring r14/rbx/rsp/rbp without touching r15. */
export function xaObjX64EpiR15(acc: unknown): unknown {
  return xaAsm(acc, movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n), ret());
}

/** Emit x86-64 xa_init_program IR list for relocatable object builds with optional tc-r15 2-root mode. */
export function xaObjX64InitProgramIrOpts(cmod: unknown, topFn: unknown, tcR15P: unknown): unknown {
  const initregs = (al_truthy(tcR15P) ? [3n, 14n] : [3n, 14n, 15n]);
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const rquos = reverse(xaCmodXcmquos(qmod0));
  const rq = xaInitQuotesLoop(rquos, ctx0, qmod0);
  const ctx2 = head(rq);
  const qmod1 = tail(rq);
  const quocode = reverse(xaCmodXcmcode(qmod1));
  const smod2 = xaCmodUpd(qmod1, _code, null);
  const objpfx = xaCmodXcmobjpfx(smod2);
  const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const buf = xaAsm(null, label("xa_init_program"));
  const buf_2 = (al_truthy(tcR15P) ? xaObjX64ProR15(nslots, buf) : xaRtProWith(nslots, 0n, buf));
  const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2);
  const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
  const buf_5 = xaRevPrepend(quocode, buf_4);
  const buf_6 = xaAsm(buf_5, call("rt_freeze_const_globals"));
  const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
  const tpr = xaEmitInitTopcode(topcode, true, smod2, buf_6);
  const smod2b = tail(tpr);
  const buf_7 = (al_truthy(tcR15P) ? xaObjX64EpiR15(head(tpr)) : xaRtEpiOnto(head(tpr)));
  const opt = xaPeepholeForMod(reverse(buf_7), smod2b);
  return cons(xaCmodUpd(smod2b, _code, null), opt);
}

/** Emit x86-64 xa_init_program IR list for relocatable object builds, returning (cmod . ir-list). */
export function xaObjX64InitProgramIr(cmod: unknown, topFn: unknown): unknown {
  return xaObjX64InitProgramIrOpts(cmod, topFn, null);
}

/** Index all defined labels in normalized x86-64 IR into a map. */
export function xaObjX64CollectDefs(insts: unknown, m: unknown): unknown {
  if ((insts === null)) {
    return m;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && (head(ins) === 0n))) {
      return xaObjX64CollectDefs(tail(insts), mapPut(m, nth(1n, ins), true));
    } else {
      return xaObjX64CollectDefs(tail(insts), m);
    }
  }
}

/** Scan normalized x86-64 code IR for external undefined symbol references not in def-m. */
export function xaObjX64CollectExts(insts: unknown, defM: unknown, seen: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return reverse(acc);
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : -1n);
    const lbl = (((op === 7n) || (op === 9n)) ? nth(1n, ins) : (((op === 15n) || (op === 16n)) ? nth(2n, ins) : ((op === 17n) ? nth(1n, ins) : null)));
    if ((stringp(lbl) && (defM.get(lbl) === null) && (seen.get(lbl) === null))) {
      return xaObjX64CollectExts(tail(insts), defM, mapPut(seen, lbl, true), cons(lbl, acc));
    } else {
      return xaObjX64CollectExts(tail(insts), defM, seen, acc);
    }
  }
}

/** Compile a list of AIR-L functions to AArch64 IR lists for tgt-desc, threading cmod. */
export function xaObjA64CompileFns(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, raTgt: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, reverse(acc));
  } else {
    const res = xaBeA64CompileFnWithTgt(head(funcs), fnLblMap, dataMap, cmod, null, null, raTgt);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const pl = tail(res);
      const ir = nth(0n, pl);
      const ncmod = xaBeA64CmodResetCode(nth(1n, pl));
      return xaObjA64CompileFns(tail(funcs), fnLblMap, dataMap, ncmod, raTgt, cons(ir, acc));
    }
  }
}

/** Emit AArch64 export-c trampolines, optionally replacing the entry with a verified leaf. */
export function xaObjA64EmitTrampsIndexed(exps: unknown, libPfx: unknown, tgtDesc: unknown, fnLblMap: unknown, libP: unknown, idx: unknown, lseP: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return xaObjFlattenIrsRev(reverse(acc), null);
  } else {
    const d = head(exps);
    const flbl = xaObjResolveFnLbl(xaFfiExpAlienFn(d), fnLblMap);
    const tir = xaBeA64EmitExportCTrampLblOptsLse(d, libPfx, tgtDesc, flbl, libP, lseP);
    return xaObjA64EmitTrampsIndexed(tail(exps), libPfx, tgtDesc, fnLblMap, libP, idx, lseP, cons(xaBeA64LeafTramp(d, flbl, idx, tir), acc));
  }
}

/** Preserve the general entry at call sites without matched AIR and MIR bodies. */
export function xaObjA64EmitTrampsOpts(exps: unknown, libPfx: unknown, tgtDesc: unknown, fnLblMap: unknown, libP: unknown, acc: unknown): unknown {
  return xaObjA64EmitTrampsIndexed(exps, libPfx, tgtDesc, fnLblMap, libP, null, (
    al_bool((!(tgtDesc === null))) &&
    (al_equal(xaTgtOs(tgtDesc), "darwin") || al_equal(xaTgtOs(tgtDesc), "ios-sim"))
  ), acc);
}

/** Emit AArch64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map. */
export function xaObjA64EmitTramps(exps: unknown, libPfx: unknown, tgtDesc: unknown, fnLblMap: unknown, acc: unknown): unknown {
  return xaObjA64EmitTrampsOpts(exps, libPfx, tgtDesc, fnLblMap, true, acc);
}

/**
 * Report whether an AIR function list defines the routine named nm (used to detect the Apple pthread trampoline
 * placeholder that the runtime shaker kept because rt_pal_thread_spawn_tc is reachable).
 */
export function xaObjA64HasFnP(fns: unknown, nm: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else if (al_equal(xaAirFnName(head(fns)), nm)) {
    return true;
  } else {
    return xaObjA64HasFnP(tail(fns), nm);
  }
}

/**
 * Apple and Android objects (pthread-p): replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
 * machine-level trampoline (x28/x27/x26 setup, terminated frame chain, [tc+192] release store, zero TPIDR_EL0 writes).
 * Returns (rt-fns . extra-tramp-ir); objects that never start a thread keep their runtime list and get no extra IR.
 */
export function xaObjA64ApplePthreadSwap(pthreadP: unknown, fns: unknown): unknown {
  if ((al_truthy(pthreadP) && al_truthy(xaObjA64HasFnP(fns, "rt_pal_pthread_trampoline")))) {
    return cons(xaAirRtPalDropFallbackTramp(fns, null), xaAirRtPalA64PthreadTrampIr());
  } else {
    return cons(fns, null);
  }
}

/**
 * x86-64 Android (tc-r15) objects: replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
 * machine-level tc-r15 trampoline (r15/r12/r13 setup, terminated frame, [tc+192] store, zero %gs/arch_prctl).
 * Returns (rt-fns . extra-tramp-ir); other x86-64 objects keep their runtime list unchanged and get no extra IR.
 */
export function xaObjX64AndroidPthreadSwap(androidP: unknown, fns: unknown): unknown {
  if ((al_truthy(androidP) && al_truthy(xaObjA64HasFnP(fns, "rt_pal_pthread_trampoline")))) {
    return cons(xaAirRtPalDropFallbackTramp(fns, null), xaAirRtPalX64PthreadTrampIr());
  } else {
    return cons(fns, null);
  }
}

/**
 * Add the runtime routines the Darwin C main (xa-be-a64-emit-darwin-main) calls beyond the stock --out-obj roots
 * (rt_sigaction_ign_pipe) to roots for Apple executables; libraries and non-Apple objects keep roots unchanged.
 */
export function xaObjA64DarwinMainRoots(appleP: unknown, libP: unknown, roots: unknown): unknown {
  if ((al_truthy(appleP) && (!al_truthy(libP)))) {
    return cons("rt_sigaction_ign_pipe", roots);
  } else {
    return roots;
  }
}

/** Strip Linux-only rt_clone_thread (containing svc 0 and msr-tpidr) from xa-be-a64-tramp-core-ir on Apple targets. */
export function xaObjA64StripCloneLoop(ir: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else if (al_equal(head(ir), [sym("lbl"), "rt_clone_thread"])) {
    return reverse(cons([sym("ret")], cons([sym("movn"), 0n, 0n, 0n], cons([sym("lbl"), "rt_clone_thread"], acc))));
  } else {
    return xaObjA64StripCloneLoop(tail(ir), cons(head(ir), acc));
  }
}

/**
 * Return AArch64 runtime trampolines without Linux _start; strip-clone-p (Apple, Android) replaces rt_clone_thread with
 * a -1 stub (zero svc on Apple, no TPIDR_EL0 write on Android). ffi-p selects the try trampoline that also unwinds
 * c-str FFI buffers when a try catches a trap.
 */
export function xaObjA64RtTramps(stripCloneP: unknown, ffiP: unknown): unknown {
  const core = (
    al_truthy(stripCloneP)
      ? xaObjA64StripCloneLoop(xaBeA64TrampCoreIr(), null)
      : xaBeA64TrampCoreIr()
  );
  return xaAppendFast(core, xaAppendFast(xaBeA64TrampTryIrOpts(ffiP), xaBeA64TrampSbIr()));
}

/** Convert frozen callback param descriptors `(name ty)` to dotted `(name . ty)` pairs for x86-64 trampolines. */
export function xaObjNormCbParamsLoop(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const pair = ((!pairp(p)) ? cons("a", p) : ((pairp(tail(p)) && (tail(tail(p)) === null)) ? cons(head(p), head(tail(p))) : p));
    return xaObjNormCbParamsLoop(tail(ps), cons(pair, acc));
  }
}

/** Normalize frozen `xa-ffi-collect-callbacks` descriptors so `xa-be-x64-emit-callback-tramps` receives `(name . ty)` params. */
export function xaObjNormCbsForX64Loop(cbs: unknown, acc: unknown): unknown {
  if ((cbs === null)) {
    return reverse(acc);
  } else {
    const cb = head(cbs);
    return xaObjNormCbsForX64Loop(tail(cbs), cons([nth(0n, cb), nth(1n, cb), xaObjNormCbParamsLoop(nth(2n, cb), null), nth(3n, cb)], acc));
  }
}

/** Return t when a standalone (non --lib) object defines export-c or ffi-callback entries needing the main-TC anchor. */
export function xaObjSaAnchorP(libP: unknown, exps: unknown, cbs: unknown): unknown {
  return (al_bool((!al_truthy(libP))) && (pairp(exps) || pairp(cbs)));
}

/** Return ir with the instruction list ins spliced right after the first instruction equal to pat (error if absent). */
export function xaObjIrInsertAfter(ir: unknown, pat: unknown, ins: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    throw new Error("xa-obj-ir-insert-after: anchor instruction not found");
  } else if (al_equal(head(ir), pat)) {
    return xaRevPrepend(cons(head(ir), acc), xaAppendFast(ins, tail(ir)));
  } else {
    return xaObjIrInsertAfter(tail(ir), pat, ins, cons(head(ir), acc));
  }
}

/**
 * Emit minimal standalone `rt_lib_enter` stub for x86-64 non-`--lib` objects that define export-c or callback entries.
 * SysV reads the runtime-owned gs:[0]; tc-r15/Win64 return rt_sa_main_tc only when rsp lies inside the registered
 * main-thread stack [TC[504] - 64 KiB, rt_sa_main_sp_hi) and 0 otherwise (never trusts the caller's callee-saved r15).
 */
export function xaObjX64StandaloneCbEnterIr(tcR15P: unknown): unknown {
  if (al_truthy(tcR15P)) {
    return [
      [0n, "rt_lib_enter"],
      [16n, 0n, "rt_sa_main_tc"],
      [10n, 0n, 0n],
      [5n, "e", ".Lrt_sa_enter_fail"],
      [16n, 1n, "rt_sa_main_sp_hi"],
      [22n, 4n, 1n],
      [5n, "ae", ".Lrt_sa_enter_fail"],
      [2n, 1n, 0n, 504n],
      [12n, 1n, 65536n],
      [5n, "b", ".Lrt_sa_enter_ok"],
      [22n, 4n, 1n],
      [5n, "b", ".Lrt_sa_enter_fail"],
      [0n, ".Lrt_sa_enter_ok"],
      [21n],
      [0n, ".Lrt_sa_enter_fail"],
      [4n, 0n, 0n],
      [21n]
    ];
  } else {
    return [[0n, "rt_lib_enter"], [70n, 0n, 0n], [1n, 2n, 0n], [21n]];
  }
}

/** Zero-initialized 8-byte-aligned standalone main-TC anchor slots (x86-64 IR data forms). */
export function xaObjX64SaAnchorData(): unknown {
  return [[50n], [0n, "rt_sa_main_tc"], [46n, 0n], [0n, "rt_sa_main_sp_hi"], [46n, 0n]];
}

/** Zero-initialized 8-byte-aligned standalone main-TC anchor slots (AArch64 data forms). */
export function xaObjA64SaAnchorData(): unknown {
  return [
    [sym("align8")],
    [sym("lbl"), "rt_sa_main_tc"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_sa_main_sp_hi"],
    [sym("u64"), 0n]
  ];
}

/** Register the main TC (r15) and the C main frame rsp as the standalone anchor right after rt_init_main_tc (tc-r15/Win64). */
export function xaObjX64SaAnchorMain(mainIr: unknown): unknown {
  return xaObjIrInsertAfter(mainIr, [9n, "rt_init_main_tc"], [[17n, "rt_sa_main_tc", 15n], [17n, "rt_sa_main_sp_hi", 4n]], null);
}

/** Register the main TC (x28) and the C main frame sp as the standalone anchor right after rt_init_main_tc (AArch64). */
export function xaObjA64SaAnchorMain(mainIr: unknown): unknown {
  return xaObjIrInsertAfter(mainIr, [sym("bl"), "rt_init_main_tc"], [
    [sym("adr-str-x"), 28n, 16n, "rt_sa_main_tc"],
    [sym("add-i"), 17n, 31n, 0n],
    [sym("adr-str-x"), 17n, 16n, "rt_sa_main_sp_hi"]
  ], null);
}

/** Emit x86-64 relocatable ELF64 or PE/COFF .obj bytes from prepared cmod, user lmod, and target options. */
export function xaObjFinishX64(cmod0: unknown, lmod: unknown, topFn: unknown, fnLblMap: unknown, dataMap: unknown, libP: unknown, libPfx: unknown, exps: unknown, exts: unknown, tgtDesc: unknown, nurseryBytes: unknown): unknown {
  const tcR15P = ((!(tgtDesc === null)) ? xaTgtTcR15P(tgtDesc) : null);
  const win64P = ((!(tgtDesc === null)) ? xaTgtWin64AbiP(tgtDesc) : null);
  const raTgt = xaAirRaTargetForX64Td(tgtDesc);
  const bcloTbl = xaAirRtBcloTable();
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0);
  const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, null);
  const cbs = xaFfiCollectCallbacks(cmod0);
  const hasFfi = (al_bool((!(exps === null))) || (al_bool((!(exts === null))) || al_bool((!(cbs === null)))));
  const extraRoots = xaObjRtRootsFor(cmod0, libP, hasFfi, bcloFlbls);
  const rtPr = xaAirRtShakenModAndLblMapOpts(tgtDesc, lmod, extraRoots, null);
  const rtMod = head(rtPr);
  const rtLblMap = tail(rtPr);
  const bcloRefs1 = xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0));
  const rtModData = xaAirModData(rtMod);
  const rtDm = xaAirBuildDataMapLoop(rtModData, new Map());
  const cmod1 = cmod0;
  const ur = xaObjX64CompileFnsTd(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod1, raTgt, tgtDesc, null);
  const cmod2 = head(ur);
  const uIrs = tail(ur);
  const pswap = xaObjX64AndroidPthreadSwap(((!(tgtDesc === null)) ? xaTgtAndroidP(tgtDesc) : null), xaAirModFuncs(rtMod));
  const rr = xaObjX64CompileFnsTd(head(pswap), rtLblMap, rtDm, cmod2, raTgt, tgtDesc, null);
  const cmod3 = head(rr);
  const rtIrs = tail(rr);
  const ipr = xaObjX64InitProgramIrOpts(cmod3, topFn, tcR15P);
  const modf = head(ipr);
  const initIr = tail(ipr);
  const bcloRefs = xaAirM4bMergeBclos(bcloRefs1, xaAirRtCollectBcloRefs(null, modf));
  const t0 = xaAirM4bTrampCloIrOpts(null, tcR15P);
  const t1 = xaAirM4bTrampTryUnwindIrTd(t0, tcR15P, (al_truthy(libP) ? libP : hasFfi));
  const t2 = xaAirM4bTrampParSbIrTd(t1, tcR15P, ((!(tgtDesc === null)) ? xaTgtAndroidP(tgtDesc) : null));
  const trampIr = xaAppendFast(reverse(xaAirM4bTrampShaniIr(t2)), tail(pswap));
  const expIr = xaBeX64EmitExportCTrampsTd(exps, libPfx, tgtDesc, fnLblMap, libP, xaAirModFuncs(lmod), uIrs);
  const cbIr = xaBeX64EmitCallbackTramps(xaObjNormCbsForX64Loop(cbs, null), tgtDesc, fnLblMap);
  const saP = xaObjSaAnchorP(libP, exps, cbs);
  const saSlotsP = (al_truthy(saP) ? (al_truthy(tcR15P) ? tcR15P : win64P) : null);
  const cbEnterIr = (al_truthy(saP) ? xaObjX64StandaloneCbEnterIr((al_truthy(tcR15P) ? tcR15P : win64P)) : null);
  const mainIr0 = (
    al_truthy(libP)
      ? null
      : xaBeX64EmitX64CMainTd(xaObjPickEntryLbl(fnLblMap), tgtDesc, nurseryBytes)
  );
  const entryIr = (al_truthy(libP) ? xaBeX64EmitLibLifecycleWrappersTd(libPfx, tgtDesc) : (al_truthy(saSlotsP) ? xaObjX64SaAnchorMain(mainIr0) : mainIr0));
  const codeAll = xaObjFlattenIrsRev([
    entryIr,
    cbEnterIr,
    expIr,
    cbIr,
    trampIr,
    ((al_truthy(tcR15P) || al_truthy(win64P)) ? null : xaBeX64EmitPthreadStartTramp()),
    xaObjFlattenIrsRev(rtIrs, null),
    xaObjFlattenIrsRev(uIrs, null),
    initIr
  ], null);
  const rtSplit = xaRtBssSplit(
    xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, null), xaAirM4bRtDataPalFor(tgtDesc)),
    0n,
    49n
  );
  const rtBssLabels = tail(tail(rtSplit));
  const udata0 = xaBuildUserDataPooled(modf);
  const udata = (al_truthy(saSlotsP) ? xaAppendFast(udata0, xaObjX64SaAnchorData()) : udata0);
  const ncode = xaNormInsts(codeAll);
  const ndata = xaNormInsts(xaAppendFast(head(rtSplit), udata));
  const watch = xaObjStrSetLoop((al_truthy(libP) ? xaFfiLifecycleNames(libPfx) : ["main"]), xaObjStrSetLoop(xaObjExportCSyms(exps, null), new Map()));
  const _dup = xaObjX64CheckDupLabels(ndata, watch, xaObjX64CheckDupLabels(ncode, watch, new Map()));
  const defM = (() => {
    const __th_1 = mapPut(new Map(), "xa_bss_base", true);
    const __th_2 = xaRtBssBindLabels(rtBssLabels, 0n, __th_1);
    const __th_3 = xaObjX64CollectDefs(ncode, __th_2);
    return xaObjX64CollectDefs(ndata, __th_3);
  })();
  const _xcol = xaObjCheckExternCollisions(exts, defM);
  const extSyms = xaObjX64CollectExts(ncode, defM, new Map(), null);
  const _xchk = xaObjCheckExts(extSyms, xaObjAllowedExtsTd(exts, tgtDesc));
  const expCsyms = xaObjExportCSyms(exps, null);
  const gdefs = (al_truthy(libP) ? xaAppendFast(xaFfiLifecycleNames(libPfx), expCsyms) : cons("main", expCsyms));
  const bopts = [
    cons(sym("lib-p"), libP),
    cons(sym("lib-pfx"), (stringp(libPfx) ? libPfx : "")),
    cons(sym("rt-bss-labels"), rtBssLabels),
    cons(sym("tc-r15"), tcR15P),
    cons(sym("win64"), win64P),
    cons(sym("target"), tgtDesc)
  ];
  const bundle = xaEmitX64ObjBundleOpts(ncode, ndata, head(tail(rtSplit)), gdefs, extSyms, bopts);
  if (((!(tgtDesc === null)) && al_truthy(xaTgtCoffP(tgtDesc)))) {
    return xaObjCoffEmit(bundle);
  } else {
    return xaObjElfEmit(bundle);
  }
}

/**
 * Shaker roots for a JIT host object: the JIT CLI entry points, every `rt_jit_symtab` candidate and the target of
 * every builtin closure (all `rt_clo_*` are emitted), so JIT-compiled units, which link against the host runtime by
 * name, find the full runtime, matching the `--out-elf` JIT build.
 */
export function xaObjA64JitRoots(usesJitP: unknown, roots: unknown): unknown {
  if (al_truthy(usesJitP)) {
    const bcloTbl = xaAirRtBcloTable();
    return cons(
      "rt_sandbox_worker_main",
      cons(
        "rt_w2s_jit_cli_exec",
        cons(
          "rt_w2s_jit_cli_cleanup",
          xaBeA64CollectBcloFlbls(mapKeys(bcloTbl), bcloTbl, xaRevPrepend(xaAirRtJitSyms(), roots))
        )
      )
    );
  } else {
    return roots;
  }
}

/** Add the labels of every IR list in `irs` to a membership map. */
export function xaObjA64IrsLabelSet(irs: unknown, m: unknown): unknown {
  if ((irs === null)) {
    return m;
  } else {
    return xaObjA64IrsLabelSet(tail(irs), xaObjA64LabelSet(head(irs), m));
  }
}

/**
 * `rt_jit_symtab` entries for a JIT host object: every JIT candidate symbol defined by the runtime trampolines, runtime
 * code, runtime data or .bss (the `--out-elf` rule), or nil for non-JIT objects, which keep the empty `(0, 0)` table.
 */
export function xaObjA64JitSyms(usesJitP: unknown, rtLblMap: unknown, trampIr: unknown, rtIrs: unknown, rtData0: unknown): unknown {
  if (al_truthy(usesJitP)) {
    const defLbls = (() => {
      const __th_1 = mapPut(new Map(), "xa_bss_base", true);
      const __th_2 = xaObjA64LabelSet(trampIr, __th_1);
      const __th_3 = xaObjA64IrsLabelSet(rtIrs, __th_2);
      return xaObjA64LabelSet(rtData0, __th_3);
    })();
    return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtLblMap), defLbls, null);
  } else {
    return null;
  }
}

/** Emit AArch64 relocatable ELF64 or Apple Mach-O .o bytes from prepared cmod, user lmod, and target options. */
export function xaObjFinishA64(cmod0: unknown, lmod: unknown, topFn: unknown, fnLblMap: unknown, dataMap: unknown, libP: unknown, libPfx: unknown, minos: unknown, sdk: unknown, exps: unknown, exts: unknown, tgtDesc: unknown, nurseryBytes: unknown): unknown {
  const appleP = xaTgtAppleP(tgtDesc);
  const bcloTbl = xaAirRtBcloTable();
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0);
  const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, null);
  const cbs = xaFfiCollectCallbacks(cmod0);
  const hasFfi = (al_bool((!(exps === null))) || (al_bool((!(exts === null))) || al_bool((!(cbs === null)))));
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  const extraRoots = xaObjA64JitRoots(usesJitP, xaObjA64DarwinMainRoots(appleP, libP, xaObjRtRootsFor(cmod0, libP, hasFfi, bcloFlbls)));
  const rtPr = xaAirRtShakenModAndLblMapOpts(tgtDesc, lmod, extraRoots, null);
  const rtMod = head(rtPr);
  const rtLblMap = tail(rtPr);
  const bcloRefs1 = xaBeA64MergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0));
  const rtModData = xaAirModData(rtMod);
  const rtDm = xaBeA64BuildDataMapLoop(rtModData, new Map());
  const cmod1 = cmod0;
  const raTgt = xaAirRaTargetA64();
  const ur = xaObjA64CompileFns(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod1, raTgt, null);
  const cmod2 = head(ur);
  const uIrs = tail(ur);
  const pswap = xaObjA64ApplePthreadSwap((al_truthy(appleP) ? appleP : xaTgtAndroidP(tgtDesc)), xaAirModFuncs(rtMod));
  const rr = xaObjA64CompileFns(head(pswap), rtLblMap, rtDm, cmod2, raTgt, null);
  const cmod3 = head(rr);
  const rtIrs = tail(rr);
  const ipr = xaBeA64InitProgramIr(cmod3, topFn, fnLblMap);
  const modf = head(ipr);
  const initIr = tail(ipr);
  const bcloRefs = (
    al_truthy(usesJitP)
      ? mapKeys(bcloTbl)
      : xaBeA64MergeBclos(bcloRefs1, xaAirRtCollectBcloRefs(null, modf))
  );
  const trampIr = xaAppendFast(
    xaObjA64RtTramps((al_truthy(appleP) ? appleP : xaTgtAndroidP(tgtDesc)), (al_truthy(libP) ? libP : hasFfi)),
    tail(pswap)
  );
  const expIdx = (
    (al_truthy(libP) && pairp(exps))
      ? xaBeA64LeafIndex(xaAirModFuncs(lmod), uIrs, new Map())
      : null
  );
  const expIr = xaObjA64EmitTrampsIndexed(exps, libPfx, tgtDesc, fnLblMap, libP, expIdx, xaBeA64UseLseP(cmod0), null);
  const cbIr = xaBeA64EmitCallbackTrampsLse(cbs, libP, tgtDesc, fnLblMap, xaBeA64UseLseP(cmod0));
  const saP = xaObjSaAnchorP(libP, exps, cbs);
  const mainIr0 = (al_truthy(libP) ? null : (al_truthy(appleP) ? xaBeA64EmitDarwinMainSized(xaObjPickEntryLbl(fnLblMap), tgtDesc, nurseryBytes) : xaBeA64EmitLinuxCMain(xaObjPickEntryLbl(fnLblMap), nurseryBytes)));
  const entryIr = (al_truthy(libP) ? xaBeA64EmitLibLifecycleWrappers(libPfx) : (al_truthy(saP) ? xaObjA64SaAnchorMain(mainIr0) : mainIr0));
  const codeAll = xaObjFlattenIrsRev([
    entryIr,
    expIr,
    cbIr,
    trampIr,
    (al_truthy(appleP) ? null : xaBeA64EmitPthreadStartTramp()),
    xaObjFlattenIrsRev(rtIrs, null),
    xaObjFlattenIrsRev(uIrs, null),
    initIr
  ], null);
  const udata0 = xaBeA64X86dataToA64Loop(xaBuildUserDataPooled(modf), null);
  const udata = (al_truthy(saP) ? xaAppendFast(udata0, xaObjA64SaAnchorData()) : udata0);
  const rtDataPal = xaBeA64RtDataPal(appleP);
  const jitSyms = xaObjA64JitSyms(usesJitP, rtLblMap, trampIr, rtIrs, xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, null), rtDataPal));
  const rtSplit = xaRtBssSplit(
    xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), rtDataPal),
    sym("lbl"),
    sym("zeros")
  );
  const dataAll = xaAppendFast(head(rtSplit), udata);
  const expCsyms = xaObjExportCSyms(exps, null);
  const gdefs = (al_truthy(libP) ? xaAppendFast(xaFfiLifecycleNames(libPfx), expCsyms) : cons("main", expCsyms));
  const watch = xaObjStrSetLoop(gdefs, new Map());
  const _dup = xaObjA64CheckDupLabels(dataAll, watch, xaObjA64CheckDupLabels(codeAll, watch, new Map()));
  const _xcol = xaObjCheckExternCollisions(exts, xaObjA64LabelSet(dataAll, xaObjA64LabelSet(codeAll, xaObjPairKeySet(tail(tail(rtSplit)), new Map()))));
  const opts = [
    cons(sym("lib-p"), libP),
    cons(sym("lib-pfx"), (stringp(libPfx) ? libPfx : "")),
    cons(sym("minos"), xaObjParseVer(minos)),
    cons(sym("sdk"), xaObjParseVer(sdk)),
    cons(sym("bss-lbls"), tail(tail(rtSplit)))
  ];
  const bundle = xaBeA64EmitObjBundle(codeAll, dataAll, head(tail(rtSplit)), gdefs, null, tgtDesc, opts);
  const _xchk = xaObjCheckExts(xaObjBExts(bundle), xaObjAllowedExtsTd(exts, tgtDesc));
  if (al_truthy(appleP)) {
    return xaObjMachoEmit(bundle);
  } else {
    return xaObjElfEmit(bundle);
  }
}

/** Find the last '/' index in path string s, or -1 if none. */
export function xaObjLastSlashLoop(s: unknown, i: unknown, last: unknown): unknown {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xaObjLastSlashLoop(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Return the filename basename component of a POSIX path. */
export function xaObjPathBasename(p: unknown): unknown {
  const idx = xaObjLastSlashLoop(p, 0n, -1n);
  if ((idx < 0n)) {
    return p;
  } else {
    return al_sub(p, al_wrap((idx + 1n)), al_len(p));
  }
}

/** Strip trailing underscores from an identifier string for Clang module naming. */
export function xaObjStripTrailUs(s: unknown): unknown {
  const n = al_len(s);
  if (((n > 0n) && (al_at(s, al_wrap((n - 1n))) === 95n))) {
    return xaObjStripTrailUs(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return s;
  }
}

/** Sanitize a filename stem into a valid Clang/Swift module identifier. */
export function xaObjSanitizeModnameLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      return acc;
    } else if ((((c >= 65n) && (c <= 90n)) ||
      ((c >= 97n) && (c <= 122n)) ||
      ((c >= 48n) && (c <= 57n)) ||
      (c === 95n))) {
      return xaObjSanitizeModnameLoop(s, al_wrap((i + 1n)), n, (acc + al_sub(s, i, al_wrap((i + 1n)))));
    } else {
      return xaObjSanitizeModnameLoop(s, al_wrap((i + 1n)), n, (acc + "_"));
    }
  }
}

/** Split a POSIX path into its non-empty, non-"." components (acc is the reversed component list so far). */
export function xaObjPathCompsLoop(p: unknown, i: unknown, seg: unknown, acc: unknown): unknown {
  if ((i >= al_len(p))) {
    const c = al_sub(p, seg, i);
    return reverse((((al_len(c) === 0n) || al_equal(c, ".")) ? acc : cons(c, acc)));
  } else if ((al_at(p, i) === 47n)) {
    const c = al_sub(p, seg, i);
    return xaObjPathCompsLoop(p, al_wrap((i + 1n)), al_wrap((i + 1n)), (((al_len(c) === 0n) || al_equal(c, ".")) ? acc : cons(c, acc)));
  } else {
    return xaObjPathCompsLoop(p, al_wrap((i + 1n)), seg, acc);
  }
}

/** Drop the common leading components of two component lists, returning (rest-a . rest-b). */
export function xaObjDropCommon(a: unknown, b: unknown): unknown {
  if ((pairp(a) && pairp(b) && al_equal(head(a), head(b)))) {
    return xaObjDropCommon(tail(a), tail(b));
  } else {
    return cons(a, b);
  }
}

/** Prepend one "../" per remaining modulemap-directory component onto the header suffix. */
export function xaObjDotdotLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaObjDotdotLoop(al_wrap((n - 1n)), ("../" + acc));
  }
}

/** Join path components with "/". */
export function xaObjJoinComps(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else if ((al_len(acc) === 0n)) {
    return xaObjJoinComps(tail(cs), head(cs));
  } else {
    return xaObjJoinComps(tail(cs), (acc + ("/" + head(cs))));
  }
}

/** Return t when string s starts with "/". */
export function xaObjAbsPathP(s: unknown): unknown {
  return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 47n)));
}

/** Resolve "." and ".." components lexically (".." above the root stays at the root); returns the normalized list. */
export function xaObjNormDotsLoop(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return reverse(acc);
  } else if (al_equal(head(cs), "..")) {
    return xaObjNormDotsLoop(tail(cs), (pairp(acc) ? tail(acc) : acc));
  } else {
    return xaObjNormDotsLoop(tail(cs), cons(head(cs), acc));
  }
}

/** Absolute normalized component list of path p, joining a relative p onto the absolute cwd first. */
export function xaObjAbsComps(p: unknown, cwd: unknown): unknown {
  return xaObjNormDotsLoop((
    al_truthy(xaObjAbsPathP(p))
      ? xaObjPathCompsLoop(p, 0n, 0n, null)
      : xaAppendFast(xaObjPathCompsLoop(cwd, 0n, 0n, null), xaObjPathCompsLoop(p, 0n, 0n, null))
  ), null);
}

/**
 * Path of the header as written inside module.modulemap (clang resolves it against the modulemap's directory):
 * both paths are made absolute against cwd and normalized, then the header is referenced relative to the
 * modulemap directory, or by its absolute path when cwd is unknown for a relative input.
 */
export function xaObjModmapHdrRef(modmapPath: unknown, hdrPath: unknown, cwd: unknown): unknown {
  const cwdOk = (stringp(cwd) ? xaObjAbsPathP(cwd) : null);
  if (((!al_truthy(cwdOk)) &&
    (!(al_truthy(xaObjAbsPathP(modmapPath)) && al_truthy(xaObjAbsPathP(hdrPath)))))) {
    return hdrPath;
  } else {
    const mm = xaObjAbsComps(modmapPath, cwd);
    const mmDir = (pairp(mm) ? reverse(tail(reverse(mm))) : null);
    const hc = xaObjAbsComps(hdrPath, cwd);
    const pr = xaObjDropCommon(mmDir, hc);
    if (pairp(tail(pr))) {
      return xaObjDotdotLoop(xaListLen(head(pr)), xaObjJoinComps(tail(pr), ""));
    } else {
      return ("/" + xaObjJoinComps(hc, ""));
    }
  }
}

/** Current working directory for modulemap header references, or nil when getcwd fails (or under the Stage-0 VM). */
/** @caps (!fs-ro !try) */
export function xaObjSafeCwd(): unknown {
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_vec_ref(r, 0n), sym("ok")) && stringp(al_vec_ref(r, 1n)))) {
    return al_vec_ref(r, 1n);
  } else {
    return null;
  }
}

/** Return t when s is a non-empty identifier not starting with a digit (valid Clang/Swift module name). */
export function xaObjModnameOkP(s: unknown): unknown {
  return (al_bool((al_len(s) > 0n)) && al_bool((!((al_at(s, 0n) >= 48n) && (al_at(s, 0n) <= 57n)))));
}

/** Derive the modulemap module name from the header file stem (Foo.h -> Foo), else lib-pfx, else AlienModule. */
export function xaObjModmapName(libPfx: unknown, hdrPath: unknown): unknown {
  const b = xaObjPathBasename(hdrPath);
  const s0 = xaObjSanitizeModnameLoop(b, 0n, al_len(b), "");
  const p0 = (stringp(libPfx) ? xaObjStripTrailUs(libPfx) : "");
  if (al_truthy(xaObjModnameOkP(s0))) {
    return s0;
  } else if (al_truthy(xaObjModnameOkP(p0))) {
    return p0;
  } else {
    return "AlienModule";
  }
}

/** End-to-end multi-target object compiler with optional C99 header and Clang/Swift modulemap emission. */
/** @caps (!io !fs !try !jit) */
export function xaCompileAirObjOpts(forms: unknown, tgtDesc: unknown, outObjPath: unknown, libP: unknown, libPfx: unknown, hdrPath: unknown, modmapPath: unknown, minos: unknown, sdk: unknown, capsStr: unknown, shk: unknown, o2: unknown, contracts: unknown, tcMode: unknown, nurseryBytes: unknown): unknown {
  return xaCompileAirObjOptsStash(forms, tgtDesc, outObjPath, libP, libPfx, hdrPath, modmapPath, minos, sdk, capsStr, shk, o2, contracts, tcMode, nurseryBytes, null);
}

/**
 * `xa-compile-air-obj-opts` with `allow-stash` (`--eval-host`): admits the host actor stash ops for the trusted
 * evaluator, the object-build twin of `xa-compile-air-m4b-elf-eval` (native macOS `build/alien-eval`).
 */
/** @caps (!io !fs !try !jit) */
export function xaCompileAirObjOptsStash(forms: unknown, tgtDesc: unknown, outObjPath: unknown, libP: unknown, libPfx: unknown, hdrPath: unknown, modmapPath: unknown, minos: unknown, sdk: unknown, capsStr: unknown, shk: unknown, o2: unknown, contracts: unknown, tcMode: unknown, nurseryBytes: unknown, allowStash: unknown): unknown {
  const td = (stringp(tgtDesc) ? xaTgtLookup(tgtDesc) : tgtDesc);
  const _tchk = (
    (td === null)
      ? (() => { throw new Error(("Target error: unknown target: " + al_str(tgtDesc))); })()
      : true
  );
  const _ichk = (
    (al_truthy(xaTgtIosP(td)) && (!al_truthy(libP)))
      ? (() => { throw new Error(("Target error: " + (xaTgtName(td) + " requires --lib (iOS targets are library-only)"))); })()
      : true
  );
  const hasHdr = (stringp(hdrPath) && al_bool((al_len(hdrPath) > 0n)));
  const hasMm = (stringp(modmapPath) && al_bool((al_len(modmapPath) > 0n)));
  const _mchk = (
    (al_truthy(hasMm) && (!al_truthy(hasHdr)))
      ? (() => { throw new Error("Target error: --emit-modulemap requires --emit-header <path>"); })()
      : true
  );
  const pfx = (stringp(libPfx) ? libPfx : "");
  const mtOpts = xaBeA64MtOptsWithLse(xaMtOptsMk(td, true, libP, pfx, minos, sdk), xaBeA64CliLseP());
  const cmod0 = xaAirPrepCmodMtStash(forms, capsStr, shk, o2, contracts, tcMode, mtOpts, allowStash);
  const ffi = xaCmodFfi(cmod0);
  const exts = (pairp(ffi) ? head(ffi) : null);
  const exps = (pairp(ffi) ? tail(ffi) : null);
  const _hdr = (al_truthy(hasHdr) ? writeFile(hdrPath, xaFfiEmitHeaderExt(exps, exts, pfx)) : null);
  const _mm = (
    al_truthy(hasMm)
      ? writeFile(
        modmapPath,
        xaFfiEmitModulemap(
          xaObjModmapName(pfx, hdrPath),
          xaObjModmapHdrRef(modmapPath, hdrPath, xaObjSafeCwd())
        )
      )
      : null
  );
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const lamDacc = xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0));
  const cmod0b = xaCmodUpd(cmod0, _data, lamDacc);
  const cmod0p = xaAirPreinternDataLoop(modData, cmod0b);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmodOpts(null, hmod, null);
  const isa = xaTgtIsa(td);
  const objBytes = (al_equal(isa, "x86-64") ? xaObjFinishX64(cmod0p, lmod, topFn, fnLblMap, dataMap, libP, pfx, exps, exts, td, nurseryBytes) : (al_equal(isa, "aarch64") ? xaObjFinishA64(cmod0p, lmod, topFn, fnLblMap, dataMap, libP, pfx, minos, sdk, exps, exts, td, nurseryBytes) : (al_equal(isa, "wasm32") ? xaBeWasmCompileMod(cmod0p, lmod, topFn, fnLblMap, dataMap, libP, pfx, exps, exts, td, nurseryBytes) : (() => { throw new Error(("xa-compile-air-obj: unsupported target ISA: " + al_str(isa))); })())));
  xaObjWriteFile(outObjPath, objBytes);
  return outObjPath;
}

/** End-to-end multi-target object compiler: frontend -> FFI validation -> optional C99 header -> AIR-L -> live RT -> .o/.obj/.wasm. */
/** @caps (!io !fs !try !jit) */
export function xaCompileAirObj(forms: unknown, tgtDesc: unknown, outObjPath: unknown, libP: unknown, libPfx: unknown, hdrPath: unknown, minos: unknown, sdk: unknown, capsStr: unknown, shk: unknown, o2: unknown, contracts: unknown, tcMode: unknown): unknown {
  return xaCompileAirObjOpts(forms, tgtDesc, outObjPath, libP, libPfx, hdrPath, null, minos, sdk, capsStr, shk, o2, contracts, tcMode, 4194304n);
}

/** Skip argv tokens up to and including the first "--" delimiter. */
export function xaObjCliAfterDd(av: unknown): unknown {
  if ((av === null)) {
    return null;
  } else if (al_equal(head(av), "--")) {
    return tail(av);
  } else {
    return xaObjCliAfterDd(tail(av));
  }
}

/** Split a newline-delimited manifest string into trimmed non-empty file path lines. */
export function xaObjSplitLinesLoop(s: unknown, i: unknown, n: unknown, cur: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(((al_len(cur) > 0n) ? cons(cur, acc) : acc));
  } else {
    const c = al_at(s, i);
    if (((c === 10n) || (c === 13n))) {
      return xaObjSplitLinesLoop(s, al_wrap((i + 1n)), n, "", ((al_len(cur) > 0n) ? cons(cur, acc) : acc));
    } else {
      return xaObjSplitLinesLoop(s, al_wrap((i + 1n)), n, (cur + al_sub(s, i, al_wrap((i + 1n)))), acc);
    }
  }
}

/** Parse all .aln source files listed in paths and concatenate their S-expression forms in order. */
/** @caps !fs-ro */
export function xaObjReadFormsLoop(paths: unknown, acc: unknown): unknown {
  if ((paths === null)) {
    return reverse(acc);
  } else {
    const src = readFile(head(paths));
    const fs = xaStdParseLisp(src);
    return xaObjReadFormsLoop(tail(paths), xaRevPrepend(fs, acc));
  }
}

/** Parse --call xa-compile-air-obj-cli -- ... argv into an options map. */
export function xaObjCliParse(av: unknown, opts: unknown): unknown {
  if ((av === null)) {
    return opts;
  } else {
    const a = head(av);
    const rest = tail(av);
    if (al_equal(a, "--target")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "target", head(rest)));
    } else if (al_equal(a, "--out-obj")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "out-obj", head(rest)));
    } else if (al_equal(a, "--gc-size")) {
      if ((rest === null)) {
        throw new Error("xa-compile-air-obj-cli: missing --gc-size value");
      } else {
        return xaObjCliParse(tail(rest), mapPut(opts, "gc-size", head(rest)));
      }
    } else if (al_equal(a, "--lib")) {
      return xaObjCliParse(rest, mapPut(opts, "lib", true));
    } else if (al_equal(a, "--lib-prefix")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "lib-prefix", head(rest)));
    } else if (al_equal(a, "--emit-header")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "emit-header", head(rest)));
    } else if (al_equal(a, "--emit-modulemap")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "emit-modulemap", head(rest)));
    } else if (al_equal(a, "--minos")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "minos", head(rest)));
    } else if (al_equal(a, "--sdk-version")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "sdk-version", head(rest)));
    } else if (al_equal(a, "-O1")) {
      return xaObjCliParse(rest, mapPut(opts, "o2", null));
    } else if (al_equal(a, "-O2")) {
      return xaObjCliParse(rest, mapPut(opts, "o2", true));
    } else if (al_equal(a, "--caps")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "caps", head(rest)));
    } else if (al_equal(a, "--no-typecheck")) {
      return xaObjCliParse(rest, mapPut(opts, "tc", true));
    } else if (al_equal(a, "--strict-types")) {
      return xaObjCliParse(rest, mapPut(opts, "tc", sym("strict")));
    } else if (al_equal(a, "--shake")) {
      return xaObjCliParse(rest, mapPut(opts, "shake", true));
    } else if (al_equal(a, "--no-shake")) {
      return xaObjCliParse(rest, mapPut(opts, "shake", null));
    } else if (al_equal(a, "--check-contracts")) {
      return xaObjCliParse(rest, mapPut(opts, "contracts", true));
    } else if (al_equal(a, "--eval-host")) {
      return xaObjCliParse(rest, mapPut(opts, "eval-host", true));
    } else if ((al_equal(a, "--a64-lse") || al_equal(a, "--no-a64-lse"))) {
      return xaObjCliParse(rest, mapPut(opts, "a64-lse", al_equal(a, "--a64-lse")));
    } else if (al_equal(a, "--file")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "file", head(rest)));
    } else if (al_equal(a, "--aln-manifest")) {
      return xaObjCliParse(tail(rest), mapPut(opts, "manifest", head(rest)));
    } else {
      return xaDwarfObjCliOpt(a, rest, opts);
    }
  }
}

/** Validate the decimal size and apply the native startup minimum and page rounding. */
export function xaObjMainNurseryBytes(raw: unknown): unknown {
  if ((raw === null)) {
    return 4194304n;
  } else {
    const n = al_len(raw);
    const s = ((n <= 18n) ? (raw + ":") : ":");
    const v = xaParseUintUntil(s, 0n, al_len(s), 58n, 0n, null);
    if (((v === null) || (v > 4294967296n) || (!(al_equal(stringFind(raw, ":", 0n), -1n))))) {
      throw new Error("--gc-size expects a decimal integer from 0 to 4294967296");
    } else {
      const bounded = ((v < 65536n) ? 65536n : ((v > 1073741824n) ? 1073741824n : v));
      return (al_wrap((bounded + 4095n)) & -4096n);
    }
  }
}

/**
 * Target-aware --gc-size nursery for an object's process entry point: xa-obj-main-nursery-bytes, rounded up to the
 * 16 KiB page of Apple Silicon (Darwin / iOS arm64) so the nursery ends on a page boundary there (the 1 GiB cap and
 * the 4 MiB default are already 16 KiB multiples).
 */
export function xaObjMainNurseryBytesTd(raw: unknown, td: unknown): unknown {
  const nb = xaObjMainNurseryBytes(raw);
  if ((pairp(td) && al_truthy(xaTgtAppleP(td)))) {
    return (al_wrap((nb + 16383n)) & -16384n);
  } else {
    return nb;
  }
}

/** 0-arg CLI entrypoint invoked via `alien-compiler --call xa-compile-air-obj-cli -- ...`. */
/** @caps (!io !fs !try !jit) */
export function xaCompileAirObjCli(): unknown {
  const av = xaObjCliAfterDd(sysArgv());
  const defaults = mapPut(mapPut(mapPut(mapPut(new Map(), "target", "x86-64-linux"), "caps", "all"), "shake", true), "lib-prefix", "");
  const opts = xaObjCliParse(av, defaults);
  const outObj = opts.get("out-obj");
  const _ochk = (
    (stringp(outObj) && (al_len(outObj) > 0n))
      ? true
      : (() => { throw new Error("xa-compile-air-obj-cli: missing --out-obj <path.o>"); })()
  );
  const man = opts.get("manifest");
  const fpath = opts.get("file");
  const paths = ((stringp(man) && (al_len(man) > 0n)) ? xaObjSplitLinesLoop(readFile(man), 0n, al_len(readFile(man)), "", null) : ((stringp(fpath) && (al_len(fpath) > 0n)) ? [fpath] : (() => { throw new Error("xa-compile-air-obj-cli: missing --file or --aln-manifest"); })()));
  const forms = xaObjReadFormsLoop(paths, null);
  const td = xaTgtLookup(opts.get("target"));
  const libP = al_bool((!(opts.get("lib") === null)));
  const libPfx = opts.get("lib-prefix");
  const hdr = opts.get("emit-header");
  const modmap = opts.get("emit-modulemap");
  const minos = opts.get("minos");
  const sdk = opts.get("sdk-version");
  const caps = opts.get("caps");
  const shk = al_bool((!(opts.get("shake") === null)));
  const o2 = al_bool((!(opts.get("o2") === null)));
  const contracts = al_bool((!(opts.get("contracts") === null)));
  const tcMode = opts.get("tc");
  const nurseryBytes = xaObjMainNurseryBytesTd(opts.get("gc-size"), td);
  xaCompileAirObjOptsStash(forms, td, outObj, libP, libPfx, hdr, modmap, minos, sdk, caps, shk, o2, contracts, tcMode, nurseryBytes, al_bool((!(opts.get("eval-host") === null))));
  return xaDwarfObjCliPost(opts, outObj);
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
  const hfuncs0 = xaAirModFuncs(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const sb = al_bool((!(xaCmodSandboxP(cmod0b) === null)));
  const lmod = (al_truthy(sb) ? xaAirOptVerifyHmod(true, hmod) : xaAirOptCompileHmod(null, hmod));
  const target = xaAirRaTargetX64();
  const fSp = xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), null, null);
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
    const expanded0 = (al_truthy(hasmod) ? xaExpandMacros(modded) : ((!(al_equal((flags & 4n), 0n))) ? xaExpandMacrosBody(modded, 0n) : (al_truthy(xaTrNeedsP(modded)) ? xaExpandMacrosBody(modded, 0n) : modded)));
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

/**
 * Lowercase names of the functions an embedded-stdlib form list defines (the `(__xa_std_begin)` region that
 * `xa-prep-std-forms` prepends), so the macro scratch shake can tell stdlib definitions from user roots.
 */
export function xaUmacStdDefNames(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    const nm = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy((() => {
          const hn = stringDowncase(al_str(head(f)));
          return (
            al_equal(hn, "def") ||
            (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
          );
        })()))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    return xaUmacStdDefNames(tail(forms), (((!(nm === null)) && symbolp(nm)) ? xaSbPut(al_str(nm), true, acc) : acc));
  }
}

/** Reachability roots of a macro scratch module: every function not defined by the embedded stdlib, in order. */
export function xaUmacScratchRoots(names: unknown, stdset: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaUmacScratchRoots(tail(names), stdset, (al_truthy(xaSbHasP(head(names), stdset)) ? acc : cons(head(names), acc)));
  }
}

/**
 * The defmacro expander's one-shot scratch sandbox (`xa-macro-scratch-caps`) compiles only what the walker and the
 * user macros reach: every non-stdlib function stays a root, plus the variadic `apply` guard and the AIR hook-mask
 * roots. The host runtime serves the runtime-to-stdlib hooks (`format-sexp`, `parse-lisp`, ...) from its own copies,
 * so unreferenced embedded-stdlib functions skip lowering, verification and codegen.
 */
export function xaUmacScratchShake(mod: unknown, uforms: unknown, stdforms: unknown): unknown {
  const stdset = xaUmacStdDefNames(stdforms, null);
  const hooks = cons(
    "xa-std-proper-list-p",
    xaAirStdRoots(true, xaAirNeededHookMask(uforms, null, null), xaCmodTraceFn(mod))
  );
  const r0 = xaShakeSeedNames(hooks, xaCmodXcmfuns(mod), null, null);
  return xaShakeModFinish(mod, xaUmacScratchRoots(xaCmodXcmfunord(mod), stdset, null), r0);
}

/**
 * Fail-closed rejection for `xa-expand-module-private-macros-source`: callers treat any error (a non-zero exit) as
 * "fall back to whole-bundle expansion", so every unsupported or unprovable shape raises this one prefixed error.
 */
export function xaMpmReject(why: unknown): unknown {
  throw new Error(("NOT_PRIVATE_MODULE: " + why));
}

/** Lowercase head name of a list form, or "" for anything that is not a pair headed by a non-nil symbol. */
export function xaMpmHead(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
    return stringDowncase(al_str(head(f)));
  } else {
    return "";
  }
}

/**
 * Split a module body into `(headers . rest)`: `(import ...)` / `(export ...)` clauses and every other form, both in
 * source order; a nested `(module ...)` is rejected.
 */
export function xaMpmSplitBody(body: unknown, hdrs: unknown, rest: unknown): unknown {
  if ((body === null)) {
    return cons(reverse(hdrs), reverse(rest));
  } else if ((pairp(body) === null)) {
    return xaMpmReject("module body is not a proper list");
  } else {
    const f = head(body);
    const hn = xaMpmHead(f);
    if (al_equal(hn, "module")) {
      return xaMpmReject("nested (module ...) form");
    } else if ((al_equal(hn, "import") || al_equal(hn, "export"))) {
      return xaMpmSplitBody(tail(body), cons(f, hdrs), rest);
    } else {
      return xaMpmSplitBody(tail(body), hdrs, cons(f, rest));
    }
  }
}

/** AVL set of the lowercase names of the top-level `(defmacro name ...)` forms of a module body. */
export function xaMpmMacroNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((al_equal(xaMpmHead(f), "defmacro") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(nth(1n, f) === null)))) {
      return xaMpmMacroNames(tail(forms), xaAvlPut(stringDowncase(al_str(nth(1n, f))), true, acc));
    } else {
      return xaMpmMacroNames(tail(forms), acc);
    }
  }
}

/** Check the symbols of one `(export ...)` clause: `*` or a defined macro name would export a macro (rejected). */
export function xaMpmChkExportSyms(syms: unknown, mset: unknown): unknown {
  if ((syms === null)) {
    return true;
  } else if ((pairp(syms) === null)) {
    return xaMpmReject("malformed (export ...) clause");
  } else {
    const s = head(syms);
    if ((symbolp(s) && (!(s === null)) && al_equal(al_str(s), "*"))) {
      return xaMpmReject("(export *) may export a macro");
    } else if ((symbolp(s) && (!(s === null)) && (!(xaAvlGet(stringDowncase(al_str(s)), mset) === null)))) {
      return xaMpmReject(("exported defmacro " + stringDowncase(al_str(s))));
    } else {
      return xaMpmChkExportSyms(tail(syms), mset);
    }
  }
}

/**
 * Validate the header clauses: no export may name a macro and every clause is a proper list naming its target;
 * imports are resolved (non-partially) against the supplied macro-free dependency modules.
 */
export function xaMpmChkHeaders(hdrs: unknown, mset: unknown): unknown {
  if ((hdrs === null)) {
    return true;
  } else {
    const f = head(hdrs);
    const hn = xaMpmHead(f);
    if ((xaProperListP(f) === null)) {
      return xaMpmReject(("malformed (" + (hn + " ...) clause")));
    } else if (al_equal(hn, "export")) {
      const _c = xaMpmChkExportSyms(tail(f), mset);
      return xaMpmChkHeaders(tail(hdrs), mset);
    } else if ((pairp(tail(f)) === null)) {
      return xaMpmReject("malformed (import ...) clause");
    } else {
      return xaMpmChkHeaders(tail(hdrs), mset);
    }
  }
}

/** Exported names of the header `(export ...)` clauses, as an AVL set of lowercase strings. */
export function xaMpmExportSet(hdrs: unknown, acc: unknown): unknown {
  if ((hdrs === null)) {
    return acc;
  } else {
    const f = head(hdrs);
    if (al_equal(xaMpmHead(f), "export")) {
      return xaMpmExportSet(tail(hdrs), xaMpmPutSyms(tail(f), acc));
    } else {
      return xaMpmExportSet(tail(hdrs), acc);
    }
  }
}

/** Add every non-nil symbol of a proper list to an AVL set of lowercase names. */
export function xaMpmPutSyms(syms: unknown, acc: unknown): unknown {
  if ((pairp(syms) === null)) {
    return acc;
  } else {
    return xaMpmPutSyms(tail(syms), (
      (symbolp(head(syms)) && (!(head(syms) === null)))
        ? xaAvlPut(stringDowncase(al_str(head(syms))), true, acc)
        : acc
    ));
  }
}

/** AVL set of the lowercase names every top-level def form of `forms` defines. */
export function xaMpmDefNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const nm = xaUmacAnyDefName(head(forms));
    return xaMpmDefNames(tail(forms), ((nm === null) ? acc : xaAvlPut(nm, true, acc)));
  }
}

/** Exported names defined before expansion that are missing afterwards (an exported helper must never be pruned). */
export function xaMpmChkExportsKept(names: unknown, before: unknown, after: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if (((!(xaAvlGet(head(names), before) === null)) && (xaAvlGet(head(names), after) === null))) {
    return xaMpmReject(("expansion dropped exported definition " + head(names)));
  } else {
    return xaMpmChkExportsKept(tail(names), before, after);
  }
}

/** Reject any `(module ...)`, `(import ...)` or `(export ...)` form a macro expansion spliced into the module body. */
export function xaMpmChkNoDecls(forms: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const hn = xaMpmHead(head(forms));
    if ((al_equal(hn, "module") || al_equal(hn, "import") || al_equal(hn, "export"))) {
      return xaMpmReject(("macro expansion emitted (" + (hn + " ...)")));
    } else {
      return xaMpmChkNoDecls(tail(forms));
    }
  }
}

/**
 * Pre-expansion checks of an unflattened module body (the `xa-umac-prep-opts` checks minus flattening); returns
 * the first free gensym id.
 */
export function xaMpmBodyPrep(body: unknown): unknown {
  const _chk = xaCheckNoInternalSymsOnlyOpts(body, null);
  const _chkx = xaUmacChkNoXamDefs(body);
  const _clash = xaUmacChkFnMacroClash(body, xaUmacTopMacroNames(body, null));
  const _tmc = xaTrChkMacroCollide(body, null);
  return (xaUmacMaxMgLoop([body], 0n) + 1n);
}

/**
 * Post-expansion checks of the expanded module body (no spliced declarations, no internal ops), then dead private
 * macro-helper pruning.
 */
export function xaMpmBodyPost(out0: unknown, hset: unknown): unknown {
  const _dchk = xaMpmChkNoDecls(out0);
  const _ichk = xaCheckNoInternalOpsOpts(out0, null);
  return xaUmacPruneDeadHelpers(out0, hset);
}

/**
 * Reference prep: the standard frontend's checks and full (non-partial) module flattening, so every import must
 * resolve to a supplied module; returns `(start-id . flattened-forms)`.
 */
export function xaMpmFlatPrep(forms: unknown): unknown {
  const _chk = xaCheckNoInternalSymsOnlyOpts(forms, null);
  const _chkx = xaUmacChkNoXamDefs(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = xaExpandModulesIfOpt(forms, null, null);
  const _pchk = xaModEnforcePrivs(mforms);
  const _clash = xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, null));
  const _tmc = xaTrChkMacroCollide(mforms, null);
  return cons((xaUmacMaxMgLoop([mforms], 0n) + 1n), mforms);
}

/** Reference post: strip macro-time helper copies, enforce module privacy, check internal ops, prune dead helpers. */
export function xaMpmFlatPost(out0: unknown, hset: unknown): unknown {
  const out1 = xaModEnforcePrivs(xaMhStrip(out0));
  const _ichk = xaCheckNoInternalOpsOpts(out1, null);
  return xaUmacPruneDeadHelpers(out1, hset);
}

/** Collect every lowercased symbol name appearing anywhere in `stk` into an AVL set. */
export function xaMpmSymSetLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      return xaMpmSymSetLoop(rem, xaAvlPut(stringDowncase(al_str(x)), true, acc));
    } else if (pairp(x)) {
      return xaMpmSymSetLoop(cons(head(x), cons(tail(x), rem)), acc);
    } else if (vecp(x)) {
      return xaMpmSymSetLoop(xaUmacPushVec(x, 0n, al_len(x), rem), acc);
    } else {
      return xaMpmSymSetLoop(rem, acc);
    }
  }
}

/**
 * Verify every symbol in a Wave >= 1 form list already appeared in `allowed`, is a gensym, is module-qualified, or
 * names an unshadowable syntax keyword; reject dynamically synthesized unqualified symbols before Wave >= 1 runs.
 */
export function xaMpmChkWaveSymsLoop(stk: unknown, allowed: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const low = stringDowncase(al_str(x));
      if (((!(xaAvlGet(low, allowed) === null)) ||
        (!(xaMpmMgSpan(low) === null)) ||
        (stringFind(low, "/", 0n) >= 0n) ||
        al_equal(low, "__xa_vec_lit") ||
        al_equal(low, "__xa_mod_top") ||
        al_equal(low, "progn") ||
        al_equal(low, "quote") ||
        al_equal(low, "quasiquote") ||
        al_equal(low, "unquote") ||
        al_equal(low, "unquote-splicing"))) {
        return xaMpmChkWaveSymsLoop(rem, allowed);
      } else {
        throw new Error(("multi-wave macro synthesized new symbol " + low));
      }
    } else if (pairp(x)) {
      return xaMpmChkWaveSymsLoop(cons(head(x), cons(tail(x), rem)), allowed);
    } else if (vecp(x)) {
      return xaMpmChkWaveSymsLoop(xaUmacPushVec(x, 0n, al_len(x), rem), allowed);
    } else {
      return xaMpmChkWaveSymsLoop(rem, allowed);
    }
  }
}

/**
 * Run the sandboxed macro waves over `forms` (sandbox batches cannot nest in `xa-try`, so the daemon-safe
 * `xa-umac-run-pass-try-mpm` guards only the host-side steps and rejects multi-wave dynamic symbol synthesis);
 * returns `(forms . hset)` or rejects.
 */
/** @caps (!try !jit) */
export function xaMpmRunWaves(what: unknown, forms: unknown, startId: unknown): unknown {
  const allowed = xaMpmSymSetLoop([forms], null);
  const res = xaUmacRunPassTryMpm(forms, startId, 0n, null, xaUmacTotalFuel(), null, null, allowed);
  if (al_truthy(head(res))) {
    return tail(res);
  } else {
    return xaMpmReject((what + (": " + (stringp(tail(res)) ? tail(res) : formatSexp(tail(res))))));
  }
}

/** Flatten an already macro-free program exactly as a downstream build would (full non-partial flattening). */
export function xaMpmFlatten(forms: unknown): unknown {
  const _chk = xaCheckNoInternalOps(forms);
  const _nchk = xaModChkNestedModimp(forms);
  return xaModEnforcePrivs(xaExpandModulesIfOpt(forms, null, null));
}

/**
 * Gensym id span of a (lowercased) symbol name: `(start . end)` of `__mg_<digits>` (end at the `_` after the digits),
 * or nil when the name carries no gensym.
 */
export function xaMpmMgSpan(s: unknown): unknown {
  const i = stringFind(s, "__mg_", 0n);
  if ((i < 0n)) {
    return null;
  } else {
    const j = xaMpmDigitsEnd(s, (i + 5n), al_len(s));
    if (((j > (i + 5n)) && (j < al_len(s)) && al_equal(al_at(s, j), 95n))) {
      return cons(i, j);
    } else {
      return null;
    }
  }
}

/** Index of the first non-digit byte of `s` at or after `i`. */
export function xaMpmDigitsEnd(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xaMpmDigitsEnd(s, (i + 1n), n);
  } else {
    return i;
  }
}

/**
 * Flatten an S-expression into canonical tokens (reversed), renumbering gensym ids by first occurrence so two
 * expansions that differ only in gensym numbering compare equal; `nid` counts the ids seen so far. Plain symbols
 * keep their exact case (tag "s") and renumbered gensyms use their own tag "g" so they never alias a literal name.
 */
export function xaMpmCanonLoop(stk: unknown, acc: unknown, idmap: unknown, nid: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaMpmCanonLoop(rem, cons(cons("n", null), acc), idmap, nid);
    } else if (symbolp(x)) {
      const s = al_str(x);
      const sp = xaMpmMgSpan(stringDowncase(s));
      if ((sp === null)) {
        return xaMpmCanonLoop(rem, cons(cons("s", s), acc), idmap, nid);
      } else {
        const id = al_sub(s, (head(sp) + 5n), tail(sp));
        const hit = xaAvlGet(id, idmap);
        const k = ((hit === null) ? nid : tail(hit));
        const cs = (al_sub(s, 0n, head(sp)) + ("__mg_c" + (al_str(k) + al_sub(s, tail(sp), al_len(s)))));
        return xaMpmCanonLoop(rem, cons(cons("g", cs), acc), ((hit === null) ? xaAvlPut(id, k, idmap) : idmap), ((hit === null) ? (nid + 1n) : nid));
      }
    } else if (pairp(x)) {
      return xaMpmCanonLoop(cons(head(x), cons(tail(x), rem)), cons(cons("p", null), acc), idmap, nid);
    } else if (vecp(x)) {
      return xaMpmCanonLoop(xaUmacPushVec(x, 0n, al_len(x), rem), cons(cons("v", al_len(x)), acc), idmap, nid);
    } else {
      return xaMpmCanonLoop(rem, cons(cons("a", x), acc), idmap, nid);
    }
  }
}

/** Compare two canonical token lists element by element (tag and payload `equal`). */
export function xaMpmTokensEq(as: unknown, bs: unknown): unknown {
  if (((as === null) && (bs === null))) {
    return true;
  } else if (((as === null) || (bs === null))) {
    return null;
  } else if ((al_equal(head(head(as)), head(head(bs))) && al_equal(tail(head(as)), tail(head(bs))))) {
    return xaMpmTokensEq(tail(as), tail(bs));
  } else {
    return null;
  }
}

/** True when two form lists are identical up to a consistent renumbering of gensym ids. */
export function xaMpmAlphaEq(a: unknown, b: unknown): unknown {
  return xaMpmTokensEq(xaMpmCanonLoop([a], null, null, 0n), xaMpmCanonLoop([b], null, null, 0n));
}

/** Unwrap an `xa-try` result vector, turning any failure into a fail-closed `NOT_PRIVATE_MODULE:` rejection. */
export function xaMpmUnwrap(what: unknown, r: unknown): unknown {
  if (al_equal(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return xaMpmReject((what + (": " + (stringp(al_at(r, 1n)) ? al_at(r, 1n) : formatSexp(al_at(r, 1n))))));
  }
}

/** Validate one module form's shape (proper list, valid module name); `what` names it in the rejection. */
export function xaMpmChkModShape(f: unknown, what: unknown): unknown {
  if (((!(al_equal(xaMpmHead(f), "module"))) || (xaProperListP(f) === null))) {
    return xaMpmReject((what + " must be a (module ...) form"));
  } else if (((pairp(tail(f)) === null) ||
    (symbolp(nth(1n, f)) === null) ||
    (nth(1n, f) === null) ||
    (xaModValidNameP(stringDowncase(al_str(nth(1n, f)))) === null))) {
    return xaMpmReject(("invalid module name in " + what));
  } else {
    return true;
  }
}

/**
 * Validate the dependency modules preceding the target: each is a well-formed `(module ...)` with no `defmacro`
 * and no nested module, so it expands identically in the reference and the module-preserving pipelines.
 */
export function xaMpmChkDeps(deps: unknown): unknown {
  if ((tail(deps) === null)) {
    return true;
  } else {
    const d = head(deps);
    const _s = xaMpmChkModShape(d, "dependency");
    const _m = (
      al_truthy(xaUmacHasDefmacroP([d]))
        ? xaMpmReject(("dependency module " + (stringDowncase(al_str(nth(1n, d))) + " defines a defmacro")))
        : true
    );
    const _n = xaMpmSplitBody(tail(tail(d)), null, null);
    return xaMpmChkDeps(tail(deps));
  }
}

/** All but the last element of a non-empty proper list, in order. */
export function xaMpmButlast(xs: unknown, acc: unknown): unknown {
  if ((tail(xs) === null)) {
    return reverse(acc);
  } else {
    return xaMpmButlast(tail(xs), cons(head(xs), acc));
  }
}

/** Last element of a non-empty proper list. */
export function xaMpmLast(xs: unknown): unknown {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaMpmLast(tail(xs));
  }
}

/**
 * Expand only the private `defmacro`s of the last module of `(dep_1 ... dep_k target)` while keeping its
 * `(module M (import ...) (export ...) ...)` wrapper, so a library module can be pre-expanded and cached
 * independently of its importers. The `dep_i` are macro-free modules the target may import; every import must
 * resolve against them (full non-partial flattening). Fails closed with `NOT_PRIVATE_MODULE: <reason>` unless the
 * target exports no macro and the printed target, read back, prefixed with the deps and flattened, matches the
 * standard flatten-then-expand frontend over the whole program up to gensym numbering. Returns only the target text.
 */
/** @caps (!try !jit) */
export function xaExpandModulePrivateMacrosSource(forms0: unknown): unknown {
  if (((pairp(forms0) === null) || (xaProperListP(forms0) === null))) {
    return xaMpmReject("input must be a non-empty list of (module ...) forms ending in exactly one target module");
  } else {
    const _d = xaMpmChkDeps(forms0);
    const _t = xaMpmChkModShape(xaMpmLast(forms0), "target");
    const forms = xaMpmUnwrap("reader", xaTry(
      (() => {
        return xaNormVecLits(forms0);
      })
    ));
    const deps = xaMpmButlast(forms, null);
    const mf = xaMpmLast(forms);
    const mname = nth(1n, mf);
    const sp = xaMpmSplitBody(tail(tail(mf)), null, null);
    const hdrs = head(sp);
    const body = tail(sp);
    const mset = xaMpmMacroNames(body, null);
    if ((mset === null)) {
      return xaMpmReject("module defines no defmacro");
    } else {
      const _h = xaMpmChkHeaders(hdrs, mset);
      const rprep = xaMpmUnwrap("reference expansion", xaTry(
        (() => {
          return xaMpmFlatPrep(forms);
        })
      ));
      const rres = xaMpmRunWaves("reference expansion", tail(rprep), head(rprep));
      const ref = xaMpmUnwrap("reference expansion", xaTry(
        (() => {
          return xaMpmFlatPost(head(rres), tail(rres));
        })
      ));
      const bstart = xaMpmUnwrap("private expansion", xaTry(
        (() => {
          return xaMpmBodyPrep(body);
        })
      ));
      const bres = xaMpmRunWaves("private expansion", body, bstart);
      const ebody = xaMpmUnwrap("private expansion", xaTry(
        (() => {
          return xaMpmBodyPost(head(bres), tail(bres));
        })
      ));
      const exps = xaMpmExportSet(hdrs, null);
      const _k = xaMpmChkExportsKept(xaAvlKeysStk([exps], null), xaMpmDefNames(body, null), xaMpmDefNames(ebody, null));
      const _sv = (
        (al_truthy(xaEsqLoop(ebody, new Map())) || al_truthy(xaEsqLoop(ref, new Map())))
          ? xaMpmReject("macro expansion shares a vector literal")
          : true
      );
      const out = cons(sym("module"), cons(mname, xaAppendFast(hdrs, ebody)));
      const txt = xaMpmUnwrap("format", xaTry(
        (() => {
          return xaFmtSrcProgLoop([out], null, xaStdLparen(), xaStdRparen());
        })
      ));
      const back = xaMpmUnwrap("re-read", xaTry(
        (() => {
          return xaNormVecLits(xaStdParseLisp(txt));
        })
      ));
      const _one = (
        (pairp(back) && (tail(back) === null))
          ? true
          : xaMpmReject("re-read yielded more than one form")
      );
      const chk = xaMpmUnwrap("re-flatten", xaTry(
        (() => {
          return xaMpmFlatten(xaAppendFast(deps, back));
        })
      ));
      if (al_truthy(xaMpmAlphaEq(xaNormVecLits(ref), xaNormVecLits(chk)))) {
        return txt;
      } else {
        return xaMpmReject("module-preserving expansion differs from the flattened reference expansion");
      }
    }
  }
}

