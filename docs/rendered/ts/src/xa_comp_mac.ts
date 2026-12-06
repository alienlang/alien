// [Alien pure view (ts) | 889 fns, 0 structs | 0 effectful]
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** List of strings used in compiler-analysis symbol and binding passes. */
export type XaCompAnaStrList = readonly string[];

/** Pair of strings used in compiler-analysis rename and alias maps. */
export type XaCompAnaStrPair = [string, string];

/** Generic list of `(a . b)` pairs for compiler-analysis association tables. */
export type XaCompAnaPairList<A, B> = readonly [A, B][];

/** Constructs the 26-field compiler module state (hot/cold code streams, label counter, and 23-slot metadata vector). */
export function makeXaCmod(xcmcode: unknown, xcmcold: unknown, xcmid: unknown, xcmfuns: unknown, xcmfunord: unknown, xcmglobs: unknown, xcmglobord: unknown, xcmtops: unknown, xcmlams: unknown, xcmsyms: unknown, xcmsymord: unknown, xcmstrs: unknown, xcmstrord: unknown, xcmbigs: unknown, xcmbigord: unknown, xcmquos: unknown, xcmdata: unknown, xcminline: unknown, xcmlocals: unknown, xcmexports: unknown, xcmfixparams: unknown, xcmprof: unknown, xcmobjpfx: unknown, xcmpure: unknown, xcmo2: unknown, xcmqlbls: unknown): unknown {
  return cons(
    xcmcode,
    cons(
      xcmcold,
      cons(
        xcmid,
        [
          xcmfuns,
          xcmfunord,
          xcmglobs,
          xcmglobord,
          xcmtops,
          xcmlams,
          xcmsyms,
          xcmsymord,
          xcmstrs,
          xcmstrord,
          xcmbigs,
          xcmbigord,
          xcmquos,
          xcmdata,
          xcminline,
          xcmlocals,
          xcmexports,
          xcmfixparams,
          xcmprof,
          xcmobjpfx,
          xcmpure,
          xcmo2,
          xcmqlbls
        ]
      )
    )
  );
}

/** Functionally replaces the 23-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter. */
export function xaCmodWithV(mod: unknown, nv: unknown): unknown {
  const r1 = tail(mod);
  const r2 = tail(r1);
  return cons(head(mod), cons(head(r1), cons(head(r2), nv)));
}

/** Returns the module's hot IR instruction stream (stored in reverse emission order). */
export function xaCmodXcmcode(item: unknown): unknown {
  return head(item);
}

/** Returns the module's cold IR instruction stream for slow paths and runtime error traps. */
export function xaCmodXcmcold(item: unknown): unknown {
  return head(tail(item));
}

/** Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data. */
export function xaCmodXcmid(item: unknown): unknown {
  return head(tail(tail(item)));
}

/** Returns the module's compiled function table mapping function names to metadata. */
export function xaCmodXcmfuns(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 0n);
}

/** Returns the deterministic emission order list of compiled functions in the module. */
export function xaCmodXcmfunord(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 1n);
}

/** Returns the module's global variable table. */
export function xaCmodXcmglobs(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 2n);
}

/** Returns the deterministic declaration order list of module globals. */
export function xaCmodXcmglobord(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 3n);
}

/** Returns the list of top-level initialization expressions to emit into the module entry point. */
export function xaCmodXcmtops(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 4n);
}

/** Returns the table of closure-lifted anonymous lambda definitions in the module. */
export function xaCmodXcmlams(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 5n);
}

/** Returns the interned symbol lookup map (lowercased name -> numeric symbol id). */
export function xaCmodXcmsyms(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 6n);
}

/** Returns the deterministic registration order of interned symbols for static data emission. */
export function xaCmodXcmsymord(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 7n);
}

/** Returns the interned string literal map (string -> numeric string id). */
export function xaCmodXcmstrs(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 8n);
}

/** Returns the deterministic registration order of interned string literals. */
export function xaCmodXcmstrord(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 9n);
}

/** Returns the interned bigint literal map (decimal string -> numeric bigint id). */
export function xaCmodXcmbigs(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 10n);
}

/** Returns the deterministic registration order of interned bigint literals. */
export function xaCmodXcmbigord(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 11n);
}

/** Returns the list of registered quoted-datum constants awaiting static/init construction. */
export function xaCmodXcmquos(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 12n);
}

/** Returns the module's static data segment entries. */
export function xaCmodXcmdata(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 13n);
}

/** Returns the inline-candidate table populated for direct function inlining. */
export function xaCmodXcminline(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 14n);
}

/** Returns the set of module-local (`defun-local`/`def-`) function names. */
export function xaCmodXcmlocals(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 15n);
}

/** Returns the module's explicit export list for cross-module visibility and tree shaking. */
export function xaCmodXcmexports(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 16n);
}

/** Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums. */
export function xaCmodXcmfixparams(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 17n);
}

/** Returns whether compiler profiling instrumentation is enabled for the module. */
export function xaCmodXcmprof(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 18n);
}

/** Returns the symbol/label prefix used when compiling separate `.xao` object files. */
export function xaCmodXcmobjpfx(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 19n);
}

/** Returns whether `--pure` immutability semantics are enforced on the module. */
export function xaCmodXcmpure(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 20n);
}

/** Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`. */
export function xaCmodXcmo2(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 21n);
}

/** Reports whether `-O2` optimization mode is enabled, handling both bare boolean and tuple `xcmo2` forms. */
export function xaCmodO2P(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if (pairp(o2)) {
    return head(o2);
  } else {
    return al_bool((!(o2 === null)));
  }
}

/** Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple. */
export function xaCmodLintbl(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if (pairp(o2)) {
    const r1 = tail(o2);
    if (pairp(r1)) {
      return head(r1);
    } else {
      return r1;
    }
  } else {
    return null;
  }
}

/** Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`. */
export function xaCmodTyptbl(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if ((pairp(o2) && pairp(tail(o2)) && pairp(tail(tail(o2))))) {
    return nth(2n, o2);
  } else {
    return null;
  }
}

/** Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`. */
export function xaCmodCflags(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if ((pairp(o2) && pairp(tail(o2)) && pairp(tail(tail(o2))) && pairp(tail(tail(tail(o2)))))) {
    return nth(3n, o2);
  } else {
    return null;
  }
}

/** Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active. */
export function xaCmodContractsP(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  if (pairp(cf)) {
    return al_bool((!(head(cf) === null)));
  } else {
    return null;
  }
}

/** Extracts the static `--caps` capability allowlist from the module's compiler flags. */
export function xaCmodCaps(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  if ((pairp(cf) && pairp(tail(cf)))) {
    return nth(1n, cf);
  } else {
    return null;
  }
}

/** Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes). */
export function xaCmodSandboxP(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  if ((pairp(cf) && pairp(tail(cf)) && pairp(tail(tail(cf))))) {
    return al_bool((!(nth(2n, cf) === null)));
  } else {
    return null;
  }
}

/** Extracts the optional `--trace` target function pattern from the module's compiler flags. */
export function xaCmodTraceFn(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  if ((pairp(cf) && pairp(tail(cf)) && pairp(tail(tail(cf))) && pairp(tail(tail(tail(cf)))))) {
    return nth(3n, cf);
  } else {
    return null;
  }
}

/**
 * Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
 * tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
 */
export function xaTraceStdHelperP(fname: string): boolean {
  const n = al_len(fname);
  return (
    (al_bool((n >= 7n)) && al_equal(al_sub(fname, 0n, 7n), "xa-std-")) ||
    (
      (al_bool((n >= 8n)) && al_equal(al_sub(fname, 0n, 8n), "xa-json-")) ||
      (
        (al_bool((n >= 7n)) && al_equal(al_sub(fname, 0n, 7n), "xa-u32-")) ||
        (
          (al_bool((n >= 8n)) && al_equal(al_sub(fname, 0n, 8n), "xa-kcmp-")) ||
          (al_bool((n >= 8n)) && al_equal(al_sub(fname, 0n, 8n), "xa-pvec-"))
        )
      )
    )
  );
}

/** Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers. */
export function xaTraceMatchesP(tfn: unknown, fname: string): boolean {
  if (((tfn === null) || al_equal(al_len(tfn), 0n) || al_equal(al_len(fname), 0n))) {
    return null;
  } else if (al_equal(tfn, "*")) {
    return al_bool((!al_truthy(xaTraceStdHelperP(fname))));
  } else {
    return al_equal(tfn, fname);
  }
}

/** Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples. */
export function xaNthSafe(n: unknown, xs: unknown): unknown {
  if ((pairp(xs) === null)) {
    return null;
  } else if (al_equal(n, 0n)) {
    return head(xs);
  } else {
    return xaNthSafe((n - 1n), tail(xs));
  }
}

/** Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set. */
export function xaCheckStrictNotcConflict(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  if (((!(xaNthSafe(6n, cf) === null)) && (!(xaNthSafe(8n, cf) === null)))) {
    throw new Error("CLI error: --strict-types cannot be combined with --no-typecheck");
  } else {
    return true;
  }
}

/** Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple. */
export function xaCmodRetguard(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if (pairp(o2)) {
    return xaNthSafe(4n, o2);
  } else {
    return null;
  }
}

/** Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`. */
export function xaCmodExtra(mod: unknown): unknown {
  const o2 = xaCmodXcmo2(mod);
  if (pairp(o2)) {
    return xaNthSafe(5n, o2);
  } else {
    return null;
  }
}

/** Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector. */
export function xaCmodSetO2(mod: unknown, o2val: unknown): unknown {
  return xaCmodWithV(mod, mapPut(tail(tail(tail(mod))), 21n, o2val));
}

/** Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots. */
export function xaCmodSetLintbl(mod: unknown, lintbl: unknown): unknown {
  return xaCmodSetO2(mod, [
    xaCmodO2P(mod),
    lintbl,
    xaCmodTyptbl(mod),
    xaCmodCflags(mod),
    xaCmodRetguard(mod),
    xaCmodExtra(mod)
  ]);
}

/** Updates the gradual type table inside `xcmo2` while preserving all sibling slots. */
export function xaCmodSetTyptbl(mod: unknown, typtbl: unknown): unknown {
  return xaCmodSetO2(mod, [
    xaCmodO2P(mod),
    xaCmodLintbl(mod),
    typtbl,
    xaCmodCflags(mod),
    xaCmodRetguard(mod),
    xaCmodExtra(mod)
  ]);
}

/** Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots. */
export function xaCmodSetCflags(mod: unknown, cflags: unknown): unknown {
  return xaCmodSetO2(mod, [
    xaCmodO2P(mod),
    xaCmodLintbl(mod),
    xaCmodTyptbl(mod),
    cflags,
    xaCmodRetguard(mod),
    xaCmodExtra(mod)
  ]);
}

/** Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`. */
export function xaCmodSetExtra(mod: unknown, extra: unknown): unknown {
  return xaCmodSetO2(mod, [
    xaCmodO2P(mod),
    xaCmodLintbl(mod),
    xaCmodTyptbl(mod),
    xaCmodCflags(mod),
    xaCmodRetguard(mod),
    extra
  ]);
}

/** Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload. */
export function xaCmodUtbl(mod: unknown): unknown {
  const ex = xaCmodExtra(mod);
  if (pairp(ex)) {
    return head(ex);
  } else {
    return null;
  }
}

/** Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`. */
export function xaCmodSetUtbl(mod: unknown, utbl: unknown): unknown {
  return xaCmodSetExtra(mod, [utbl, xaCmodFncaps(mod), xaCmodFfi(mod)]);
}

/** Extracts the per-function capability table from slot 1 of the module's extra payload. */
export function xaCmodFncaps(mod: unknown): unknown {
  const ex = xaCmodExtra(mod);
  if ((pairp(ex) && pairp(tail(ex)))) {
    return head(tail(ex));
  } else {
    return null;
  }
}

/** Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`. */
export function xaCmodSetFncaps(mod: unknown, fncaps: unknown): unknown {
  return xaCmodSetExtra(mod, [xaCmodUtbl(mod), fncaps, xaCmodFfi(mod)]);
}

/** Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload. */
export function xaCmodFfi(mod: unknown): unknown {
  const ex = xaCmodExtra(mod);
  if ((pairp(ex) && pairp(tail(ex)) && pairp(tail(tail(ex))))) {
    return head(tail(tail(ex)));
  } else {
    return null;
  }
}

/** Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`. */
export function xaCmodSetFfi(mod: unknown, ffi: unknown): unknown {
  return xaCmodSetExtra(mod, [xaCmodUtbl(mod), xaCmodFncaps(mod), ffi]);
}

/** Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs. */
export function makeXaFnctx(xfcfn: unknown, xfcbodylbl: unknown, xfcenv: unknown, xfcparlocs: unknown, xfcslot: unknown, xfcmaxslot: unknown, xfcboxed: unknown, xfccapt: unknown, xfcparams: unknown, xfcmut: unknown, xfcleaf: unknown, xfcfreeregs: unknown, xfcinlinedepth: unknown, xfcfix: unknown): unknown {
  return [
    xfcfn,
    xfcbodylbl,
    xfcenv,
    xfcparlocs,
    xfcslot,
    xfcmaxslot,
    xfcboxed,
    xfccapt,
    xfcparams,
    xfcmut,
    xfcleaf,
    xfcfreeregs,
    xfcinlinedepth,
    xfcfix
  ];
}

/** Returns the name of the function currently being compiled. */
export function xaFnctxXfcfn(item: unknown): unknown {
  return al_at(item, 0n);
}

/** Returns the loop-entry label used by self-tail-call optimization (self-TCO). */
export function xaFnctxXfcbodylbl(item: unknown): unknown {
  return al_at(item, 1n);
}

/** Returns the lexical variable-to-location environment for the current function. */
export function xaFnctxXfcenv(item: unknown): unknown {
  return al_at(item, 2n);
}

/** Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps. */
export function xaFnctxXfcparlocs(item: unknown): unknown {
  return al_at(item, 3n);
}

/** Returns the next available stack-frame spill slot index. */
export function xaFnctxXfcslot(item: unknown): unknown {
  return al_at(item, 4n);
}

/** Returns the high-water mark of stack slots allocated in the current function frame. */
export function xaFnctxXfcmaxslot(item: unknown): unknown {
  return al_at(item, 5n);
}

/** Returns the set of mutable captured variables allocated in heap boxes. */
export function xaFnctxXfcboxed(item: unknown): unknown {
  return al_at(item, 6n);
}

/** Returns the closure capture list for the current lambda or function. */
export function xaFnctxXfccapt(item: unknown): unknown {
  return al_at(item, 7n);
}

/** Returns the current function's formal parameter list. */
export function xaFnctxXfcparams(item: unknown): unknown {
  return al_at(item, 8n);
}

/** Returns the set of variables mutated via assignment inside the current function. */
export function xaFnctxXfcmut(item: unknown): unknown {
  return al_at(item, 9n);
}

/** Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen. */
export function xaFnctxXfcleaf(item: unknown): unknown {
  return al_at(item, 10n);
}

/** Returns the list of currently unallocated callee-saved registers available for local bindings. */
export function xaFnctxXfcfreeregs(item: unknown): unknown {
  return al_at(item, 11n);
}

/** Returns the current direct-inlining recursion depth to bound code growth. */
export function xaFnctxXfcinlinedepth(item: unknown): unknown {
  return al_at(item, 12n);
}

/** Returns the set of variables statically known to hold tagged fixnums in the current function. */
export function xaFnctxXfcfix(item: unknown): unknown {
  return al_at(item, 13n);
}

/** Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros. */
export function xaUpdAssocGet(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (al_equal(k, head(head(al)))) {
    return head(al);
  } else {
    return xaUpdAssocGet(k, tail(al));
  }
}

/** Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates. */
export function xaUpdParseKvs(kvs: unknown, fields: unknown, seen: unknown): unknown {
  if ((kvs === null)) {
    return seen;
  } else if ((pairp(tail(kvs)) === null)) {
    throw new Error("xa-upd: odd number of keyword/value arguments");
  } else if ((symbolp(head(kvs)) === null)) {
    throw new Error("xa-upd: expected keyword symbol");
  } else {
    const kn = stringDowncase(al_str(head(kvs)));
    if ((xaUpdAssocGet(kn, fields) === null)) {
      throw new Error(("xa-upd: unknown field " + kn));
    } else if ((!(xaUpdAssocGet(kn, seen) === null))) {
      throw new Error(("xa-upd: duplicate field " + kn));
    } else {
      return xaUpdParseKvs(tail(tail(kvs)), fields, cons(cons(kn, head(tail(kvs))), seen));
    }
  }
}

/** Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters. */
export function xaUpdBuildArgs(fields: unknown, mvar: unknown, kvmap: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const f = head(fields);
    const hit = xaUpdAssocGet(head(f), kvmap);
    const expr = ((hit === null) ? [tail(f), mvar] : tail(hit));
    return xaUpdBuildArgs(tail(fields), mvar, kvmap, cons(expr, acc));
  }
}

/** Canonical ordered keyword-to-accessor table for all 26 `xa-cmod` fields, driving `xa-cmod-upd`. */
export function xaCmodFieldsAlist(): unknown {
  return [
    cons(":code", sym("xa-cmod-xcmcode")),
    cons(":cold", sym("xa-cmod-xcmcold")),
    cons(":id", sym("xa-cmod-xcmid")),
    cons(":funs", sym("xa-cmod-xcmfuns")),
    cons(":funord", sym("xa-cmod-xcmfunord")),
    cons(":globs", sym("xa-cmod-xcmglobs")),
    cons(":globord", sym("xa-cmod-xcmglobord")),
    cons(":tops", sym("xa-cmod-xcmtops")),
    cons(":lams", sym("xa-cmod-xcmlams")),
    cons(":syms", sym("xa-cmod-xcmsyms")),
    cons(":symord", sym("xa-cmod-xcmsymord")),
    cons(":strs", sym("xa-cmod-xcmstrs")),
    cons(":strord", sym("xa-cmod-xcmstrord")),
    cons(":bigs", sym("xa-cmod-xcmbigs")),
    cons(":bigord", sym("xa-cmod-xcmbigord")),
    cons(":quos", sym("xa-cmod-xcmquos")),
    cons(":data", sym("xa-cmod-xcmdata")),
    cons(":inline", sym("xa-cmod-xcminline")),
    cons(":locals", sym("xa-cmod-xcmlocals")),
    cons(":exports", sym("xa-cmod-xcmexports")),
    cons(":fixparams", sym("xa-cmod-xcmfixparams")),
    cons(":prof", sym("xa-cmod-xcmprof")),
    cons(":objpfx", sym("xa-cmod-xcmobjpfx")),
    cons(":pure", sym("xa-cmod-xcmpure")),
    cons(":o2", sym("xa-cmod-xcmo2")),
    cons(":qlbls", sym("xa-cmod-xcmqlbls"))
  ];
}

/** Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`. */
export function xaFnctxFieldsAlist(): unknown {
  return [
    cons(":fn", sym("xa-fnctx-xfcfn")),
    cons(":bodylbl", sym("xa-fnctx-xfcbodylbl")),
    cons(":env", sym("xa-fnctx-xfcenv")),
    cons(":parlocs", sym("xa-fnctx-xfcparlocs")),
    cons(":slot", sym("xa-fnctx-xfcslot")),
    cons(":maxslot", sym("xa-fnctx-xfcmaxslot")),
    cons(":boxed", sym("xa-fnctx-xfcboxed")),
    cons(":capt", sym("xa-fnctx-xfccapt")),
    cons(":params", sym("xa-fnctx-xfcparams")),
    cons(":mut", sym("xa-fnctx-xfcmut")),
    cons(":leaf", sym("xa-fnctx-xfcleaf")),
    cons(":freeregs", sym("xa-fnctx-xfcfreeregs")),
    cons(":inlinedepth", sym("xa-fnctx-xfcinlinedepth")),
    cons(":fix", sym("xa-fnctx-xfcfix"))
  ];
}

/** Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation. */
// macro
export function xaCmodUpd(mod: unknown, ...kvs: readonly unknown[]): unknown {
  const fields = xaCmodFieldsAlist();
  const kvmap = xaUpdParseKvs(kvs, fields, null);
  if (symbolp(mod)) {
    return cons(sym("make-xa-cmod"), xaUpdBuildArgs(fields, mod, kvmap, null));
  } else {
    const mv = sym("m#");
    return [sym("let"), [[mv, mod]], cons(sym("make-xa-cmod"), xaUpdBuildArgs(fields, mv, kvmap, null))];
  }
}

/** Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation. */
// macro
export function xaFnctxUpd(ctx: unknown, ...kvs: readonly unknown[]): unknown {
  const fields = xaFnctxFieldsAlist();
  const kvmap = xaUpdParseKvs(kvs, fields, null);
  if (symbolp(ctx)) {
    return cons(sym("make-xa-fnctx"), xaUpdBuildArgs(fields, ctx, kvmap, null));
  } else {
    const cv = sym("c#");
    return [sym("let"), [[cv, ctx]], cons(sym("make-xa-fnctx"), xaUpdBuildArgs(fields, cv, kvmap, null))];
  }
}

/** Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`. */
// local
function xaStrEqList(v: unknown, ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else if ((pairp(ks) && stringp(head(ks)))) {
    return xaStrEqList(v, tail(ks), cons([sym("equal"), v, head(ks)], acc));
  } else {
    throw new Error("xa-str-case: invalid key pattern");
  }
}

/** Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last. */
// local
function xaStrCaseClauses(v: unknown, cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (tail(cl) === null))) {
      throw new Error("xa-str-case: malformed clause");
    } else {
      const pat = head(cl);
      const body = tail(cl);
      if ((symbolp(pat) && (al_eq(pat, true) || al_equal(stringDowncase(al_str(pat)), "else")))) {
        if ((!(tail(cls) === null))) {
          throw new Error("xa-str-case: else/t clause must be last");
        } else {
          return xaStrCaseClauses(v, tail(cls), cons(cons(true, body), acc));
        }
      } else if (stringp(pat)) {
        return xaStrCaseClauses(v, tail(cls), cons(cons([sym("equal"), v, pat], body), acc));
      } else if ((pairp(pat) && (tail(pat) === null) && stringp(head(pat)))) {
        return xaStrCaseClauses(v, tail(cls), cons(cons([sym("equal"), v, head(pat)], body), acc));
      } else if (pairp(pat)) {
        return xaStrCaseClauses(v, tail(cls), cons(cons(cons(sym("or"), xaStrEqList(v, pat, null)), body), acc));
      } else {
        throw new Error("xa-str-case: invalid key pattern");
      }
    }
  }
}

/** Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once. */
// macro
export function xaStrIn(v: unknown, ...ks: readonly unknown[]): unknown {
  if ((ks === null)) {
    if ((symbolp(v) || stringp(v) || numberp(v))) {
      return null;
    } else {
      return [sym("progn"), v, null];
    }
  } else if ((tail(ks) === null)) {
    return [sym("equal"), v, head(ks)];
  } else if ((symbolp(v) && (!(v === null)) && (!(al_eq(v, true))))) {
    return cons(sym("or"), xaStrEqList(v, ks, null));
  } else {
    const sv = sym("v#");
    return [sym("let"), [[sv, v]], cons(sym("or"), xaStrEqList(sv, ks, null))];
  }
}

/** Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation. */
// macro
export function xaStrCase(v: unknown, ...clauses: readonly unknown[]): unknown {
  if ((clauses === null)) {
    if ((symbolp(v) || stringp(v) || numberp(v))) {
      return null;
    } else {
      return [sym("progn"), v, null];
    }
  } else if ((symbolp(v) && (!(v === null)) && (!(al_eq(v, true))))) {
    return cons(sym("cond"), xaStrCaseClauses(v, clauses, null));
  } else {
    const sv = sym("v#");
    return [sym("let"), [[sv, v]], cons(sym("cond"), xaStrCaseClauses(sv, clauses, null))];
  }
}

/** Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables. */
export function xaCmodNew(): unknown {
  return makeXaCmod(null, null, 1n, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, null, "", true, null, null);
}

/** Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector. */
export function xaCmodNextId(mod: unknown): unknown {
  const r1 = tail(mod);
  const r2 = tail(r1);
  const nid = head(r2);
  const __th_1 = cons(al_wrap((nid + 1n)), tail(r2));
  const __th_2 = cons(head(r1), __th_1);
  const __th_3 = cons(head(mod), __th_2);
  return cons(nid, __th_3);
}

/** Allocates a fresh numeric code label id on the module. */
export function xaCmodLabel(pfx: unknown, mod: unknown): unknown {
  return xaCmodNextId(mod);
}

/** Prepends one IR instruction to the module's hot code stream in O(1). */
export function xaCmodEmit(ins: unknown, mod: unknown): unknown {
  return cons(cons(ins, head(mod)), tail(mod));
}

/** Prepends one static data item to the module's data segment (metadata slot 13). */
export function xaCmodEmitData(ins: unknown, mod: unknown): unknown {
  const v = tail(tail(tail(mod)));
  return xaCmodWithV(mod, mapPut(v, 13n, cons(ins, al_at(v, 13n))));
}

/** Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order. */
export function xaCmodInternSym(sname: unknown, mod: unknown): unknown {
  const low = stringDowncase(sname);
  const hit = xaSbGetVal(low, xaCmodXcmsyms(mod));
  if ((!(hit === null))) {
    return cons(hit, mod);
  } else {
    const pair = xaCmodNextId(mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const v = tail(tail(tail(mod2)));
    const ntbl = xaSbPut(low, sid, al_at(v, 6n));
    const __th_1 = cons(cons(sid, low), al_at(v, 7n));
    const __th_2 = mapPut(mapPut(v, 6n, ntbl), 7n, __th_1);
    const __th_3 = xaCmodWithV(mod2, __th_2);
    return cons(sid, __th_3);
  }
}

/** Interns a string literal in the module pool, deduplicating static data while preserving emission order. */
export function xaCmodInternStr(sval: unknown, mod: unknown): unknown {
  const hit = xaSbGetVal(sval, xaCmodXcmstrs(mod));
  if ((!(hit === null))) {
    return cons(hit, mod);
  } else {
    const pair = xaCmodNextId(mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const v = tail(tail(tail(mod2)));
    const ntbl = xaSbPut(sval, sid, al_at(v, 8n));
    const __th_1 = cons(cons(sid, sval), al_at(v, 9n));
    const __th_2 = mapPut(mapPut(v, 8n, ntbl), 9n, __th_1);
    const __th_3 = xaCmodWithV(mod2, __th_2);
    return cons(sid, __th_3);
  }
}

/** Interns a decimal bigint literal string in the module pool for static initialization. */
export function xaCmodInternBig(decstr: unknown, mod: unknown): unknown {
  const hit = xaSbGetVal(decstr, xaCmodXcmbigs(mod));
  if ((!(hit === null))) {
    return cons(hit, mod);
  } else {
    const pair = xaCmodNextId(mod);
    const bid = head(pair);
    const mod2 = tail(pair);
    const v = tail(tail(tail(mod2)));
    const ntbl = xaSbPut(decstr, bid, al_at(v, 10n));
    const __th_1 = cons(cons(bid, decstr), al_at(v, 11n));
    const __th_2 = mapPut(mapPut(v, 10n, ntbl), 11n, __th_1);
    const __th_3 = xaCmodWithV(mod2, __th_2);
    return cons(bid, __th_3);
  }
}

/** Registers a quoted datum in the module's quote table under a fresh id. */
export function xaCmodAddQuote(qval: unknown, mod: unknown): unknown {
  const pair = xaCmodNextId(mod);
  const qid = head(pair);
  const mod2 = tail(pair);
  const v = tail(tail(tail(mod2)));
  const nq = cons(cons(qid, qval), al_at(v, 12n));
  return cons(qid, xaCmodWithV(mod2, mapPut(v, 12n, nq)));
}

/** Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`. */
export function xaFixnumFits(n: unknown): unknown {
  return (
    al_bool((!f64p(n))) &&
    (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n)))
  );
}

/** Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`. */
export function xaBuiltinInfoA(name: unknown): unknown {
  if (al_equal(name, "at")) {
    return [2n, "rt_b_at", "rt_clo_at"];
  } else if (al_equal(name, "append")) {
    return [-1n, "rt_b_append", "rt_clo_append"];
  } else if (al_equal(name, "append-file")) {
    return [2n, "rt_b_append_file", "rt_clo_append_file"];
  } else if (al_equal(name, "assoc")) {
    return [2n, "rt_b_assoc", "rt_clo_assoc"];
  } else if (al_equal(name, "apply")) {
    return [-1n, "rt_b_apply", "rt_clo_apply"];
  } else {
    return null;
  }
}

/** Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`. */
export function xaBuiltinInfoB(name: unknown): unknown {
  if (al_equal(name, "byte")) {
    return [2n, "rt_b_char_code_at", "rt_clo_char_code_at"];
  } else if (al_equal(name, "bytes-byte")) {
    return [1n, "rt_b_bytes_byte", "rt_clo_bytes_byte"];
  } else if (al_equal(name, "bytes-u32")) {
    return [1n, "rt_b_bytes_u32", "rt_clo_bytes_u32"];
  } else if (al_equal(name, "bytes-u64")) {
    return [1n, "rt_b_bytes_u64", "rt_clo_bytes_u64"];
  } else if (al_equal(name, "bytes-concat")) {
    return [1n, "rt_b_bytes_concat", "rt_clo_bytes_concat"];
  } else if (al_equal(name, "bytes-patch-u32")) {
    return [3n, "rt_b_bytes_patch_u32", "rt_clo_bytes_patch_u32"];
  } else if (al_equal(name, "bytes-write-file")) {
    return [3n, "rt_b_bytes_write_file", "rt_clo_bytes_write_file"];
  } else if (al_equal(name, "bytes-u32-at")) {
    return [2n, "rt_b_bytes_u32_at", "rt_clo_bytes_u32_at"];
  } else if (al_equal(name, "bytes-u64-at")) {
    return [2n, "rt_b_bytes_u64_at", "rt_clo_bytes_u64_at"];
  } else if (al_equal(name, "bytes-skip-ws")) {
    return [2n, "rt_b_bytes_skip_ws", "rt_clo_bytes_skip_ws"];
  } else if (al_equal(name, "bytes-scan-atom")) {
    return [2n, "rt_b_bytes_scan_atom", "rt_clo_bytes_scan_atom"];
  } else if (al_equal(name, "bytes-find-byte")) {
    return [3n, "rt_b_bytes_find_byte", "rt_clo_bytes_find_byte"];
  } else if (al_equal(name, "bytes-find-non-ascii")) {
    return [2n, "rt_b_bytes_find_non_ascii", "rt_clo_bytes_find_non_ascii"];
  } else if (al_equal(name, "bytes-find-byte-in")) {
    return [4n, "rt_b_bytes_find_byte_in", "rt_clo_bytes_find_byte_in"];
  } else if (al_equal(name, "bytes-find-json-special")) {
    return [3n, "rt_b_bytes_find_json_special", "rt_clo_bytes_find_json_special"];
  } else if (al_equal(name, "bytes-skip-json-ws")) {
    return [3n, "rt_b_bytes_skip_json_ws", "rt_clo_bytes_skip_json_ws"];
  } else if (al_equal(name, "bytes-span-eq")) {
    return [3n, "rt_b_string_eq_at", "rt_clo_string_eq_at"];
  } else if (al_equal(name, "bytes-i64-at")) {
    return [2n, "rt_b_bytes_i64_at", "rt_clo_bytes_i64_at"];
  } else {
    return null;
  }
}

/** Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`. */
export function xaBuiltinInfoC(name: unknown): unknown {
  if (al_equal(name, "cat")) {
    return [-1n, "rt_b_string_append", "rt_clo_string_append"];
  } else if (al_equal(name, "cons")) {
    return [2n, "rt_b_cons", "rt_clo_cons"];
  } else if (al_equal(name, "car")) {
    return [1n, "rt_b_car", "rt_clo_car"];
  } else if (al_equal(name, "cdr")) {
    return [1n, "rt_b_cdr", "rt_clo_cdr"];
  } else if (al_equal(name, "cadr")) {
    return [1n, "rt_b_cadr", "rt_clo_cadr"];
  } else if (al_equal(name, "cddr")) {
    return [1n, "rt_b_cddr", "rt_clo_cddr"];
  } else if (al_equal(name, "caar")) {
    return [1n, "rt_b_caar", "rt_clo_caar"];
  } else if (al_equal(name, "cdar")) {
    return [1n, "rt_b_cdar", "rt_clo_cdar"];
  } else if (al_equal(name, "char-code")) {
    return [1n, "rt_b_char_code", "rt_clo_char_code"];
  } else if (al_equal(name, "char-code-at")) {
    return [2n, "rt_b_char_code_at", "rt_clo_char_code_at"];
  } else if (al_equal(name, "cli-args")) {
    return [0n, "rt_b_cli_args", "rt_clo_cli_args"];
  } else {
    return null;
  }
}

/** Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels. */
export function xaBuiltinInfoE(name: unknown): unknown {
  if (al_equal(name, "eq")) {
    return [2n, "rt_b_eq", "rt_clo_eq"];
  } else if (al_equal(name, "equal")) {
    return [2n, "rt_b_equal", "rt_clo_equal"];
  } else if (al_equal(name, "elt")) {
    return [2n, "rt_b_elt", "rt_clo_elt"];
  } else if (al_equal(name, "error")) {
    return [-1n, "rt_b_error", "rt_clo_error"];
  } else {
    return null;
  }
}

/** Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops. */
export function xaBuiltinInfoFx(name: unknown): unknown {
  if (al_equal(name, "fx+")) {
    return [2n, "rt_b_fx_add", "rt_clo_fx_add"];
  } else if (al_equal(name, "fx-")) {
    return [-1n, "rt_b_fx_sub_v", "rt_clo_fx_sub"];
  } else if (al_equal(name, "fx*")) {
    return [2n, "rt_b_fx_mul", "rt_clo_fx_mul"];
  } else if (al_equal(name, "fx/")) {
    return [2n, "rt_b_fx_div", "rt_clo_fx_div"];
  } else if (al_equal(name, "fxmod")) {
    return [2n, "rt_b_fx_mod", "rt_clo_fx_mod"];
  } else if (al_equal(name, "fx<")) {
    return [2n, "rt_b_fx_lt", "rt_clo_fx_lt"];
  } else if (al_equal(name, "fx>")) {
    return [2n, "rt_b_fx_gt", "rt_clo_fx_gt"];
  } else if (al_equal(name, "fx<=")) {
    return [2n, "rt_b_fx_le", "rt_clo_fx_le"];
  } else if (al_equal(name, "fx>=")) {
    return [2n, "rt_b_fx_ge", "rt_clo_fx_ge"];
  } else if (al_equal(name, "fx=")) {
    return [2n, "rt_b_fx_eq", "rt_clo_fx_eq"];
  } else if (al_equal(name, "fxand")) {
    return [2n, "rt_b_fxand", "rt_clo_fxand"];
  } else if (al_equal(name, "fxor")) {
    return [2n, "rt_b_fxor", "rt_clo_fxor"];
  } else if (al_equal(name, "fxxor")) {
    return [2n, "rt_b_fxxor", "rt_clo_fxxor"];
  } else if (al_equal(name, "fxshl")) {
    return [2n, "rt_b_fxshl", "rt_clo_fxshl"];
  } else if (al_equal(name, "fxshr")) {
    return [2n, "rt_b_fxshr", "rt_clo_fxshr"];
  } else {
    return null;
  }
}

/** Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops. */
export function xaBuiltinInfoF64(name: unknown): unknown {
  if (al_equal(name, "f64-vec-from-list")) {
    return [1n, "rt_b_f64_vec_from_list", "rt_clo_f64_vec_from_list"];
  } else if (al_equal(name, "f64-vec-len")) {
    return [1n, "rt_b_f64_vec_len", "rt_clo_f64_vec_len"];
  } else if (al_equal(name, "f64-vec-ref")) {
    return [2n, "rt_b_f64_vec_ref", "rt_clo_f64_vec_ref"];
  } else if (al_equal(name, "f64-vec-dot")) {
    return [2n, "rt_b_f64_vec_dot", "rt_clo_f64_vec_dot"];
  } else if (al_equal(name, "f64-vec-add")) {
    return [2n, "rt_b_f64_vec_add", "rt_clo_f64_vec_add"];
  } else if (al_equal(name, "f64-vec-mul")) {
    return [2n, "rt_b_f64_vec_mul", "rt_clo_f64_vec_mul"];
  } else if (al_equal(name, "f64-vec-scale")) {
    return [2n, "rt_b_f64_vec_scale", "rt_clo_f64_vec_scale"];
  } else if (al_equal(name, "f64-vec-sum")) {
    return [1n, "rt_b_f64_vec_sum", "rt_clo_f64_vec_sum"];
  } else if (al_equal(name, "f64")) {
    return [1n, "rt_b_f64", "rt_clo_f64"];
  } else if (al_equal(name, "f64->int")) {
    return [1n, "rt_b_f64_to_int", "rt_clo_f64_to_int"];
  } else if (al_equal(name, "f64->str")) {
    return [1n, "rt_b_f64_to_str", "rt_clo_f64_to_str"];
  } else if (al_equal(name, "f64p")) {
    return [1n, "rt_b_f64p", "rt_clo_f64p"];
  } else if (al_equal(name, "f64+")) {
    return [2n, "rt_b_f64_add", "rt_clo_f64_add"];
  } else if (al_equal(name, "f64-")) {
    return [2n, "rt_b_f64_sub", "rt_clo_f64_sub"];
  } else if (al_equal(name, "f64*")) {
    return [2n, "rt_b_f64_mul", "rt_clo_f64_mul"];
  } else if (al_equal(name, "f64/")) {
    return [2n, "rt_b_f64_div", "rt_clo_f64_div"];
  } else if (al_equal(name, "f64sqrt")) {
    return [1n, "rt_b_f64_sqrt", "rt_clo_f64_sqrt"];
  } else if (al_equal(name, "f64<")) {
    return [2n, "rt_b_f64_lt", "rt_clo_f64_lt"];
  } else if (al_equal(name, "f64>")) {
    return [2n, "rt_b_f64_gt", "rt_clo_f64_gt"];
  } else if (al_equal(name, "f64=")) {
    return [2n, "rt_b_f64_eq", "rt_clo_f64_eq"];
  } else if (al_equal(name, "f64-vec-axpy")) {
    return [3n, "rt_b_f64_vec_axpy", "rt_clo_f64_vec_axpy"];
  } else if (al_equal(name, "f64-vec-set")) {
    return [3n, "rt_b_f64_vec_set", "rt_clo_f64_vec_set"];
  } else if (al_equal(name, "f64-vecp")) {
    return [1n, "rt_b_f64_vecp", "rt_clo_f64_vecp"];
  } else {
    return null;
  }
}

/** Builtin table partition (`f32*`): unboxed f32-vec constructors, element ops, and reductions. */
export function xaBuiltinInfoF32(name: unknown): unknown {
  if (al_equal(name, "f32-vec-make")) {
    return [2n, "rt_b_f32_vec_make", "rt_clo_f32_vec_make"];
  } else if (al_equal(name, "f32-vec-from-list")) {
    return [1n, "rt_b_f32_vec_from_list", "rt_clo_f32_vec_from_list"];
  } else if (al_equal(name, "f32-vecp")) {
    return [1n, "rt_b_f32_vecp", "rt_clo_f32_vecp"];
  } else if (al_equal(name, "f32-vec-len")) {
    return [1n, "rt_b_f32_vec_len", "rt_clo_f32_vec_len"];
  } else if (al_equal(name, "f32-vec-ref")) {
    return [2n, "rt_b_f32_vec_ref", "rt_clo_f32_vec_ref"];
  } else if (al_equal(name, "f32-vec-set")) {
    return [3n, "rt_b_f32_vec_set", "rt_clo_f32_vec_set"];
  } else if (al_equal(name, "f32-vec-dot")) {
    return [2n, "rt_b_f32_vec_dot", "rt_clo_f32_vec_dot"];
  } else if (al_equal(name, "f32-vec-add")) {
    return [2n, "rt_b_f32_vec_add", "rt_clo_f32_vec_add"];
  } else if (al_equal(name, "f32-vec-scale")) {
    return [2n, "rt_b_f32_vec_scale", "rt_clo_f32_vec_scale"];
  } else if (al_equal(name, "f32-vec-sum")) {
    return [1n, "rt_b_f32_vec_sum", "rt_clo_f32_vec_sum"];
  } else {
    return null;
  }
}

/** Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives. */
export function xaBuiltinInfoFfi(name: unknown): unknown {
  if (al_equal(name, "ffi-null-ptr")) {
    return [0n, "rt_ffi_null_ptr", "rt_clo_ffi_null_ptr"];
  } else if (al_equal(name, "ffi-ptr-null?")) {
    return [1n, "rt_ffi_ptr_null_p", "rt_clo_ffi_ptr_null_p"];
  } else if (al_equal(name, "ffi-ptr-add")) {
    return [2n, "rt_ffi_ptr_add", "rt_clo_ffi_ptr_add"];
  } else if (al_equal(name, "ffi-read-bytes")) {
    return [2n, "rt_ffi_read_bytes", "rt_clo_ffi_read_bytes"];
  } else if (al_equal(name, "ffi-write-bytes")) {
    return [3n, "rt_ffi_write_bytes", "rt_clo_ffi_write_bytes"];
  } else if (al_equal(name, "ffi-read-str")) {
    return [2n, "rt_ffi_read_str", "rt_clo_ffi_read_str"];
  } else if (al_equal(name, "ffi-read-cstr")) {
    return [2n, "rt_ffi_read_cstr", "rt_clo_ffi_read_cstr"];
  } else if (al_equal(name, "ffi-read-i64")) {
    return [2n, "rt_ffi_read_i64", "rt_clo_ffi_read_i64"];
  } else if (al_equal(name, "ffi-write-i64")) {
    return [3n, "rt_ffi_write_i64", "rt_clo_ffi_write_i64"];
  } else if (al_equal(name, "ffi-read-f64")) {
    return [2n, "rt_ffi_read_f64", "rt_clo_ffi_read_f64"];
  } else if (al_equal(name, "ffi-write-f64")) {
    return [3n, "rt_ffi_write_f64", "rt_clo_ffi_write_f64"];
  } else if (al_equal(name, "ffi-alloc-buf")) {
    return [1n, "rt_ffi_alloc_buf", "rt_clo_ffi_alloc_buf"];
  } else if (al_equal(name, "ffi-free-buf")) {
    return [2n, "rt_ffi_free_buf", "rt_clo_ffi_free_buf"];
  } else if (al_equal(name, "ffi-read-u8")) {
    return [2n, "rt_ffi_read_u8", "rt_clo_ffi_read_u8"];
  } else if (al_equal(name, "ffi-write-u8")) {
    return [3n, "rt_ffi_write_u8", "rt_clo_ffi_write_u8"];
  } else if (al_equal(name, "ffi-memcpy")) {
    return [3n, "rt_ffi_memcpy", "rt_clo_ffi_memcpy"];
  } else if (al_equal(name, "ffi-find-json-special")) {
    return [3n, "rt_ffi_find_json_special", "rt_clo_ffi_find_json_special"];
  } else if (al_equal(name, "ffi-skip-json-ws")) {
    return [3n, "rt_ffi_skip_json_ws", "rt_clo_ffi_skip_json_ws"];
  } else if (al_equal(name, "ffi-memset")) {
    return [3n, "rt_ffi_memset", "rt_clo_ffi_memset"];
  } else if (al_equal(name, "ffi-span-eq")) {
    return [3n, "rt_ffi_span_eq", "rt_clo_ffi_span_eq"];
  } else if (al_equal(name, "ffi-copy-at")) {
    return [5n, "rt_ffi_copy_at", "rt_clo_ffi_copy_at"];
  } else if (al_equal(name, "ffi-scan-copy-json-str")) {
    return [6n, "rt_ffi_scan_copy_json_str", "rt_clo_ffi_scan_copy_json_str"];
  } else if (al_equal(name, "ffi-parse-i64-to")) {
    return [5n, "rt_ffi_parse_i64_to", "rt_clo_ffi_parse_i64_to"];
  } else if (al_equal(name, "ffi-parse-f64-to")) {
    return [5n, "rt_ffi_parse_f64_to", "rt_clo_ffi_parse_f64_to"];
  } else if (al_equal(name, "ffi-read-f64-vec")) {
    return [2n, "rt_ffi_read_f64_vec", "rt_clo_ffi_read_f64_vec"];
  } else if (al_equal(name, "ffi-read-f64-vec-into!")) {
    return [3n, "rt_ffi_read_f64_vec_into", "rt_clo_ffi_read_f64_vec_into"];
  } else if (al_equal(name, "ffi-write-f64-vec")) {
    return [3n, "rt_ffi_write_f64_vec", "rt_clo_ffi_write_f64_vec"];
  } else if (al_equal(name, "ffi-read-i64-vec")) {
    return [2n, "rt_ffi_read_i64_vec", "rt_clo_ffi_read_i64_vec"];
  } else if (al_equal(name, "ffi-write-i64-vec")) {
    return [3n, "rt_ffi_write_i64_vec", "rt_clo_ffi_write_i64_vec"];
  } else if (al_equal(name, "ffi-f64-dot-ptr")) {
    return [3n, "rt_ffi_f64_dot_ptr", "rt_clo_ffi_f64_dot_ptr"];
  } else if (al_equal(name, "ffi-f64-dot-norm-ptr")) {
    return [3n, "rt_ffi_f64_dot_norm_ptr", "rt_clo_ffi_f64_dot_norm_ptr"];
  } else {
    return null;
  }
}

/** Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force). */
export function xaBuiltinInfoF(name: unknown): unknown {
  if ((al_len(name) < 2n)) {
    return null;
  } else {
    switch (al_at(name, 1n)) {
      case 102n:
      {
        return xaBuiltinInfoFfi(name);
      }
      case 120n:
      {
        return xaBuiltinInfoFx(name);
      }
      case 54n:
      {
        return xaBuiltinInfoF64(name);
      }
      case 51n:
      {
        return xaBuiltinInfoF32(name);
      }
      case 117n:
      {
        if (al_equal(name, "functionp")) {
          return [1n, "rt_b_functionp", "rt_clo_functionp"];
        } else if (al_equal(name, "funcall")) {
          return [-1n, "rt_b_funcall", "rt_clo_funcall"];
        } else if (al_equal(name, "futurep")) {
          return [1n, "rt_b_futurep", "rt_clo_futurep"];
        } else {
          return null;
        }
      }
      case 100n:
      {
        return xaBuiltinInfoFd(name);
      }
      case 105n:
      {
        if (al_equal(name, "fixnump")) {
          return [1n, "rt_b_fixnump", "rt_clo_fixnump"];
        } else {
          return null;
        }
      }
      case 111n:
      {
        if (al_equal(name, "format-sexp")) {
          return [1n, "rt_b_format_sexp", "rt_clo_format_sexp"];
        } else if (al_equal(name, "format-program")) {
          return [1n, "rt_b_format_program", "rt_clo_format_program"];
        } else if (al_equal(name, "force")) {
          return [1n, "rt_b_force", "rt_clo_force"];
        } else {
          return null;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Builtin table partition for `fd-*` file descriptor I/O builtins. */
export function xaBuiltinInfoFd(name: unknown): unknown {
  if (al_equal(name, "fd-open")) {
    return [3n, "rt_b_fd_open", "rt_clo_fd_open"];
  } else if (al_equal(name, "fd-close")) {
    return [1n, "rt_b_fd_close", "rt_clo_fd_close"];
  } else if (al_equal(name, "fd-size")) {
    return [1n, "rt_b_fd_size", "rt_clo_fd_size"];
  } else if (al_equal(name, "fd-pread")) {
    return [3n, "rt_b_fd_pread", "rt_clo_fd_pread"];
  } else if (al_equal(name, "fd-pwrite")) {
    return [3n, "rt_b_fd_pwrite", "rt_clo_fd_pwrite"];
  } else if (al_equal(name, "fd-write-append")) {
    return [2n, "rt_b_fd_write_append", "rt_clo_fd_write_append"];
  } else if (al_equal(name, "fd-pread-u8")) {
    return [3n, "rt_b_fd_pread_u8", "rt_clo_fd_pread_u8"];
  } else if (al_equal(name, "fd-pwrite-u8")) {
    return [5n, "rt_b_fd_pwrite_u8", "rt_clo_fd_pwrite_u8"];
  } else if (al_equal(name, "fd-fdatasync")) {
    return [1n, "rt_b_fd_fdatasync", "rt_clo_fd_fdatasync"];
  } else if (al_equal(name, "fd-ftruncate")) {
    return [2n, "rt_b_fd_ftruncate", "rt_clo_fd_ftruncate"];
  } else if (al_equal(name, "fd-fsync-dir")) {
    return [1n, "rt_b_fd_fsync_dir", "rt_clo_fd_fsync_dir"];
  } else if (al_equal(name, "fd-flock")) {
    return [2n, "rt_b_fd_flock", "rt_clo_fd_flock"];
  } else if (al_equal(name, "fd-mmap-ro")) {
    return [3n, "rt_b_fd_mmap_ro", "rt_clo_fd_mmap_ro"];
  } else if (al_equal(name, "fd-munmap")) {
    return [1n, "rt_b_fd_munmap", "rt_clo_fd_munmap"];
  } else if (al_equal(name, "fd-mmap-len")) {
    return [1n, "rt_b_fd_mmap_len", "rt_clo_fd_mmap_len"];
  } else if (al_equal(name, "fd-mmap-read-u8")) {
    return [3n, "rt_b_fd_mmap_read_u8", "rt_clo_fd_mmap_read_u8"];
  } else if (al_equal(name, "fd-mmap-read-i64")) {
    return [2n, "rt_b_fd_mmap_read_i64", "rt_clo_fd_mmap_read_i64"];
  } else if (al_equal(name, "fd-mmap-read-i64-vec")) {
    return [3n, "rt_b_fd_mmap_read_i64_vec", "rt_clo_fd_mmap_read_i64_vec"];
  } else if (al_equal(name, "fd-mmap-read-f64-vec")) {
    return [3n, "rt_b_fd_mmap_read_f64_vec", "rt_clo_fd_mmap_read_f64_vec"];
  } else {
    return null;
  }
}

/** Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops. */
export function xaBuiltinInfoM(name: unknown): unknown {
  if (al_equal(name, "mod")) {
    return [2n, "rt_mod2", "rt_clo_mod"];
  } else if (al_equal(name, "member")) {
    return [2n, "rt_b_member", "rt_clo_member"];
  } else if (al_equal(name, "make-map")) {
    return [0n, "rt_b_make_map", "rt_clo_make_map"];
  } else if (al_equal(name, "map")) {
    return [-1n, "rt_b_map_new", "rt_clo_map"];
  } else if (al_equal(name, "make-pid")) {
    return [2n, "rt_b_make_pid", "rt_clo_make_pid"];
  } else if (al_equal(name, "map-get")) {
    return [2n, "rt_b_map_get", "rt_clo_map_get"];
  } else if (al_equal(name, "map-put")) {
    return [3n, "rt_b_map_put", "rt_clo_map_put"];
  } else if (al_equal(name, "map-has")) {
    return [2n, "rt_b_map_has", "rt_clo_map_has"];
  } else if (al_equal(name, "map-del")) {
    return [2n, "rt_b_map_del", "rt_clo_map_del"];
  } else if (al_equal(name, "map-len")) {
    return [1n, "rt_b_map_len", "rt_clo_map_len"];
  } else if (al_equal(name, "map-keys")) {
    return [1n, "rt_b_map_keys", "rt_clo_map_keys"];
  } else if (al_equal(name, "mapp")) {
    return [1n, "rt_b_mapp", "rt_clo_mapp"];
  } else if (al_equal(name, "map-from-pairs")) {
    return [1n, "rt_b_map_from_pairs", "rt_clo_map_from_pairs"];
  } else if (al_equal(name, "map-merge")) {
    return [2n, "rt_b_map_merge", "rt_clo_map_merge"];
  } else if (al_equal(name, "monitor")) {
    return [1n, "rt_b_monitor", "rt_clo_monitor"];
  } else if (al_equal(name, "mmap-file")) {
    return [1n, "rt_b_mmap_file", "rt_clo_mmap_file"];
  } else {
    return null;
  }
}

/** Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops. */
export function xaBuiltinInfoN(name: unknown): unknown {
  if (al_equal(name, "null")) {
    return [1n, "rt_b_null", "rt_clo_null"];
  } else if (al_equal(name, "not")) {
    return [1n, "rt_b_not", "rt_clo_not"];
  } else if (al_equal(name, "numberp")) {
    return [1n, "rt_b_numberp", "rt_clo_numberp"];
  } else if (al_equal(name, "nth")) {
    return [2n, "rt_b_nth", "rt_clo_nth"];
  } else if (al_equal(name, "number-to-string")) {
    return [1n, "rt_b_number_to_string", "rt_clo_number_to_string"];
  } else if (al_equal(name, "node-listen")) {
    return [2n, "rt_b_node_listen", "rt_clo_node_listen"];
  } else if (al_equal(name, "node-connect")) {
    return [3n, "rt_b_node_connect", "rt_clo_node_connect"];
  } else {
    return null;
  }
}

/** Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser. */
export function xaBuiltinInfoP(name: unknown): unknown {
  if (al_equal(name, "put")) {
    return [3n, "rt_b_put", "rt_clo_put"];
  } else if (al_equal(name, "pairp")) {
    return [1n, "rt_b_pairp", "rt_clo_pairp"];
  } else if (al_equal(name, "print")) {
    return [-1n, "rt_b_print", "rt_clo_print"];
  } else if (al_equal(name, "print-err")) {
    return [-1n, "rt_b_print_err", "rt_clo_print_err"];
  } else if (al_equal(name, "pidp")) {
    return [1n, "rt_b_pidp", "rt_clo_pidp"];
  } else if (al_equal(name, "pmap")) {
    return [2n, "rt_b_pmap", "rt_clo_pmap"];
  } else if (al_equal(name, "pmap-vec")) {
    return [2n, "rt_b_pmap_vec", "rt_clo_pmap_vec"];
  } else if (al_equal(name, "pfold")) {
    return [4n, "rt_b_pfold", "rt_clo_pfold"];
  } else if (al_equal(name, "parse-lisp")) {
    return [1n, "rt_b_parse_lisp", "rt_clo_parse_lisp"];
  } else if (al_equal(name, "proc-spawn")) {
    return [1n, "rt_b_proc_spawn", "rt_clo_proc_spawn"];
  } else if (al_equal(name, "proc-write")) {
    return [2n, "rt_b_proc_write", "rt_clo_proc_write"];
  } else if (al_equal(name, "proc-read-line")) {
    return [1n, "rt_b_proc_read_line", "rt_clo_proc_read_line"];
  } else if (al_equal(name, "proc-wait")) {
    return [1n, "rt_b_proc_wait", "rt_clo_proc_wait"];
  } else {
    return null;
  }
}

/** Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv. */
export function xaBuiltinInfoR(name: unknown): unknown {
  if (al_equal(name, "reverse")) {
    return [1n, "rt_b_reverse", "rt_clo_reverse"];
  } else if (al_equal(name, "read-file")) {
    return [1n, "rt_b_read_file", "rt_clo_read_file"];
  } else if (al_equal(name, "read-line")) {
    return [0n, "rt_b_read_line", "rt_clo_read_line"];
  } else if (al_equal(name, "recv")) {
    return [0n, "rt_b_recv", "rt_clo_recv"];
  } else if (al_equal(name, "recv-timeout")) {
    return [1n, "rt_b_recv_timeout", "rt_clo_recv_timeout"];
  } else {
    return null;
  }
}

/** Builtin table partition (`st*`): string inspection, search, join, and conversion primitives. */
export function xaBuiltinInfoSt(name: unknown): unknown {
  if (al_equal(name, "strbuf-new")) {
    return [1n, "rt_b_strbuf_new", "rt_clo_strbuf_new"];
  } else if (al_equal(name, "strbufp")) {
    return [1n, "rt_b_strbufp", "rt_clo_strbufp"];
  } else if (al_equal(name, "strbuf-len")) {
    return [1n, "rt_b_strbuf_len", "rt_clo_strbuf_len"];
  } else if (al_equal(name, "strbuf-push-byte!")) {
    return [2n, "rt_b_strbuf_push_byte", "rt_clo_strbuf_push_byte"];
  } else if (al_equal(name, "strbuf-push-str!")) {
    return [2n, "rt_b_strbuf_push_str", "rt_clo_strbuf_push_str"];
  } else if (al_equal(name, "strbuf-push-slice!")) {
    return [4n, "rt_b_strbuf_push_slice", "rt_clo_strbuf_push_slice"];
  } else if (al_equal(name, "strbuf-push-backref!")) {
    return [3n, "rt_b_strbuf_push_backref", "rt_clo_strbuf_push_backref"];
  } else if (al_equal(name, "strbuf-push-i64!")) {
    return [2n, "rt_b_strbuf_push_i64", "rt_clo_strbuf_push_i64"];
  } else if (al_equal(name, "strbuf-to-str")) {
    return [1n, "rt_b_strbuf_to_str", "rt_clo_strbuf_to_str"];
  } else if (al_equal(name, "strbuf-clear!")) {
    return [1n, "rt_b_strbuf_clear", "rt_clo_strbuf_clear"];
  } else if (al_equal(name, "str")) {
    return [1n, "rt_b_str", "rt_clo_str"];
  } else if (al_equal(name, "stringp")) {
    return [1n, "rt_b_stringp", "rt_clo_stringp"];
  } else if (al_equal(name, "string-length")) {
    return [1n, "rt_b_string_length", "rt_clo_string_length"];
  } else if (al_equal(name, "string-ref")) {
    return [2n, "rt_b_string_ref", "rt_clo_string_ref"];
  } else if (al_equal(name, "string-append")) {
    return [-1n, "rt_b_string_append", "rt_clo_string_append"];
  } else if (al_equal(name, "string-downcase")) {
    return [1n, "rt_b_string_downcase", "rt_clo_string_downcase"];
  } else if (al_equal(name, "string-to-symbol")) {
    return [1n, "rt_b_string_to_symbol", "rt_clo_string_to_symbol"];
  } else if (al_equal(name, "string-to-number")) {
    return [1n, "rt_b_string_to_number", "rt_clo_string_to_number"];
  } else if (al_equal(name, "string-eq-at")) {
    return [3n, "rt_b_string_eq_at", "rt_clo_string_eq_at"];
  } else if (al_equal(name, "string-find")) {
    return [3n, "rt_b_string_find", "rt_clo_string_find"];
  } else if (al_equal(name, "string-join")) {
    return [2n, "rt_b_string_join", "rt_clo_string_join"];
  } else {
    return null;
  }
}

/** Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls. */
export function xaBuiltinInfoSy(name: unknown): unknown {
  if (al_equal(name, "sym")) {
    return [1n, "rt_b_sym", "rt_clo_sym"];
  } else if (al_equal(name, "symbolp")) {
    return [1n, "rt_b_symbolp", "rt_clo_symbolp"];
  } else if (al_equal(name, "symbol-to-string")) {
    return [1n, "rt_b_symbol_to_string", "rt_clo_symbol_to_string"];
  } else if (al_equal(name, "sys-argv")) {
    return [0n, "rt_b_sys_argv", "rt_clo_sys_argv"];
  } else if (al_equal(name, "sys-stat")) {
    return [1n, "rt_b_sys_stat", "rt_clo_sys_stat"];
  } else if (al_equal(name, "sys-random-bytes")) {
    return [1n, "rt_b_sys_random_bytes", "rt_clo_sys_random_bytes"];
  } else if (al_equal(name, "sys-lstat")) {
    return [1n, "rt_b_sys_lstat", "rt_clo_sys_lstat"];
  } else if (al_equal(name, "sys-readlink")) {
    return [1n, "rt_b_sys_readlink", "rt_clo_sys_readlink"];
  } else if (al_equal(name, "sys-getcwd")) {
    return [0n, "rt_b_sys_getcwd", "rt_clo_sys_getcwd"];
  } else if (al_equal(name, "sys-mkdir")) {
    return [1n, "rt_b_sys_mkdir", "rt_clo_sys_mkdir"];
  } else if (al_equal(name, "sys-rename")) {
    return [2n, "rt_b_sys_rename", "rt_clo_sys_rename"];
  } else if (al_equal(name, "sys-unlink")) {
    return [1n, "rt_b_sys_unlink", "rt_clo_sys_unlink"];
  } else if (al_equal(name, "sys-time-ns")) {
    return [0n, "rt_b_sys_time_ns", "rt_clo_sys_time_ns"];
  } else if (al_equal(name, "sys-readdir")) {
    return [1n, "rt_b_sys_readdir", "rt_clo_sys_readdir"];
  } else if (al_equal(name, "sys-exec")) {
    return [2n, "rt_b_sys_exec", "rt_clo_sys_exec"];
  } else if (al_equal(name, "sys-fd-read-ptr")) {
    return [3n, "rt_b_sys_fd_read_ptr", "rt_clo_sys_fd_read_ptr"];
  } else if (al_equal(name, "sys-fd-read-exact-ptr")) {
    return [3n, "rt_b_sys_fd_read_exact_ptr", "rt_clo_sys_fd_read_exact_ptr"];
  } else if (al_equal(name, "sys-fd-write-ptr")) {
    return [3n, "rt_b_sys_fd_write_ptr", "rt_clo_sys_fd_write_ptr"];
  } else if (al_equal(name, "sys-fd-read-bytes")) {
    return [2n, "rt_b_sys_fd_read_bytes", "rt_clo_sys_fd_read_bytes"];
  } else if (al_equal(name, "sys-fd-write-bytes")) {
    return [4n, "rt_b_sys_fd_write_bytes", "rt_clo_sys_fd_write_bytes"];
  } else {
    return null;
  }
}

/** Builtin table partition (`sl*`): zero-copy string slice primitives. */
export function xaBuiltinInfoSl(name: unknown): unknown {
  if (al_equal(name, "slice")) {
    return [3n, "rt_b_slice", "rt_clo_slice"];
  } else if (al_equal(name, "slicep")) {
    return [1n, "rt_b_slicep", "rt_clo_slicep"];
  } else if (al_equal(name, "slice-len")) {
    return [1n, "rt_b_slice_len", "rt_clo_slice_len"];
  } else if (al_equal(name, "slice-ref")) {
    return [2n, "rt_b_slice_ref", "rt_clo_slice_ref"];
  } else if (al_equal(name, "slice-to-string")) {
    return [1n, "rt_b_slice_to_string", "rt_clo_slice_to_string"];
  } else if (al_equal(name, "slice-to-symbol")) {
    return [1n, "rt_b_slice_to_symbol", "rt_clo_slice_to_symbol"];
  } else if (al_equal(name, "slice-eq")) {
    return [2n, "rt_b_slice_eq", "rt_clo_slice_eq"];
  } else {
    return null;
  }
}

/** Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`). */
export function xaBuiltinInfoS(name: unknown): unknown {
  if ((al_len(name) < 2n)) {
    return null;
  } else {
    switch (al_at(name, 1n)) {
      case 116n:
      {
        return xaBuiltinInfoSt(name);
      }
      case 104n:
      {
        if (al_equal(name, "sha256")) {
          return [1n, "rt_b_sha256", "rt_clo_sha256"];
        } else if (al_equal(name, "shm-ring-attach")) {
          return [1n, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach"];
        } else if (al_equal(name, "shm-ring-call")) {
          return [3n, "rt_b_shm_ring_call", "rt_clo_shm_ring_call"];
        } else if (al_equal(name, "shm-ring-close")) {
          return [1n, "rt_b_shm_ring_close", "rt_clo_shm_ring_close"];
        } else {
          return null;
        }
      }
      case 121n:
      {
        return xaBuiltinInfoSy(name);
      }
      case 108n:
      {
        return xaBuiltinInfoSl(name);
      }
      case 117n:
      {
        if ((al_equal(name, "substring") || al_equal(name, "sub"))) {
          return [3n, "rt_b_substring", "rt_clo_substring"];
        } else {
          return null;
        }
      }
      case 112n:
      {
        if (al_equal(name, "spawn")) {
          return [2n, "rt_b_spawn", "rt_clo_spawn"];
        } else {
          return null;
        }
      }
      case 101n:
      {
        if (al_equal(name, "self")) {
          return [0n, "rt_b_self", "rt_clo_self"];
        } else if (al_equal(name, "send")) {
          return [2n, "rt_b_send", "rt_clo_send"];
        } else {
          return null;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Builtin table partition (`v*`): boxed polymorphic vector primitives. */
export function xaBuiltinInfoV(name: unknown): unknown {
  if (al_equal(name, "vec")) {
    return [-1n, "rt_b_vec", "rt_clo_vec"];
  } else if (al_equal(name, "vec-ref")) {
    return [2n, "rt_b_vec_ref", "rt_clo_vec_ref"];
  } else if (al_equal(name, "vec-set")) {
    return [3n, "rt_b_vec_set", "rt_clo_vec_set"];
  } else if (al_equal(name, "vec-len")) {
    return [1n, "rt_b_vec_len", "rt_clo_vec_len"];
  } else if (al_equal(name, "vecp")) {
    return [1n, "rt_b_vecp", "rt_clo_vecp"];
  } else {
    return null;
  }
}

/** Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions. */
export function xaBuiltinInfoI32(name: unknown): unknown {
  if (al_equal(name, "i32-vec-make")) {
    return [2n, "rt_b_i32_vec_make", "rt_clo_i32_vec_make"];
  } else if (al_equal(name, "i32-vec-from-list")) {
    return [1n, "rt_b_i32_vec_from_list", "rt_clo_i32_vec_from_list"];
  } else if (al_equal(name, "i32-vecp")) {
    return [1n, "rt_b_i32_vecp", "rt_clo_i32_vecp"];
  } else if (al_equal(name, "i32-vec-len")) {
    return [1n, "rt_b_i32_vec_len", "rt_clo_i32_vec_len"];
  } else if (al_equal(name, "i32-vec-ref")) {
    return [2n, "rt_b_i32_vec_ref", "rt_clo_i32_vec_ref"];
  } else if (al_equal(name, "i32-vec-set")) {
    return [3n, "rt_b_i32_vec_set", "rt_clo_i32_vec_set"];
  } else if (al_equal(name, "i32-vec-add")) {
    return [2n, "rt_b_i32_vec_add", "rt_clo_i32_vec_add"];
  } else if (al_equal(name, "i32-vec-dot")) {
    return [2n, "rt_b_i32_vec_dot", "rt_clo_i32_vec_dot"];
  } else if (al_equal(name, "i32-vec-sum")) {
    return [1n, "rt_b_i32_vec_sum", "rt_clo_i32_vec_sum"];
  } else {
    return null;
  }
}

/** Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`. */
export function xaBuiltinInfoI(name: unknown): unknown {
  if (al_equal(name, "int")) {
    return [1n, "rt_b_int", "rt_clo_int"];
  } else if (al_equal(name, "integerp")) {
    return [1n, "rt_b_numberp", "rt_clo_numberp"];
  } else if (al_equal(name, "i64-vec-make")) {
    return [2n, "rt_b_i64_vec_make", "rt_clo_i64_vec_make"];
  } else if (al_equal(name, "i64-vec-from-list")) {
    return [1n, "rt_b_i64_vec_from_list", "rt_clo_i64_vec_from_list"];
  } else if (al_equal(name, "i64-vec-len")) {
    return [1n, "rt_b_i64_vec_len", "rt_clo_i64_vec_len"];
  } else if (al_equal(name, "i64-vec-ref")) {
    return [2n, "rt_b_i64_vec_ref", "rt_clo_i64_vec_ref"];
  } else if (al_equal(name, "i64-vec-set")) {
    return [3n, "rt_b_i64_vec_set", "rt_clo_i64_vec_set"];
  } else if (al_equal(name, "i64-vec-sum")) {
    return [1n, "rt_b_i64_vec_sum", "rt_clo_i64_vec_sum"];
  } else if (al_equal(name, "i64-vecp")) {
    return [1n, "rt_b_i64_vecp", "rt_clo_i64_vecp"];
  } else {
    return xaBuiltinInfoI32(name);
  }
}

/** Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, find, and sum. */
export function xaBuiltinInfoU8(name: unknown): unknown {
  if (al_equal(name, "u8-vec-make")) {
    return [2n, "rt_b_u8_vec_make", "rt_clo_u8_vec_make"];
  } else if (al_equal(name, "u8-vec-from-list")) {
    return [1n, "rt_b_u8_vec_from_list", "rt_clo_u8_vec_from_list"];
  } else if (al_equal(name, "u8-vecp")) {
    return [1n, "rt_b_u8_vecp", "rt_clo_u8_vecp"];
  } else if (al_equal(name, "u8-vec-len")) {
    return [1n, "rt_b_u8_vec_len", "rt_clo_u8_vec_len"];
  } else if (al_equal(name, "u8-vec-ref")) {
    return [2n, "rt_b_u8_vec_ref", "rt_clo_u8_vec_ref"];
  } else if (al_equal(name, "u8-vec-set")) {
    return [3n, "rt_b_u8_vec_set", "rt_clo_u8_vec_set"];
  } else if (al_equal(name, "u8-vec-copy-str")) {
    return [3n, "rt_b_u8_vec_copy_str", "rt_clo_u8_vec_copy_str"];
  } else if (al_equal(name, "u8-vec-find")) {
    return [3n, "rt_b_u8_vec_find", "rt_clo_u8_vec_find"];
  } else if (al_equal(name, "u8-vec-sum")) {
    return [1n, "rt_b_u8_vec_sum", "rt_clo_u8_vec_sum"];
  } else {
    return null;
  }
}

/** Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`. */
export function xaBuiltinInfoU(name: unknown): unknown {
  if (al_equal(name, "unix-listen")) {
    return [1n, "rt_b_unix_listen", "rt_clo_unix_listen"];
  } else if (al_equal(name, "unix-accept")) {
    return [1n, "rt_b_unix_accept", "rt_clo_unix_accept"];
  } else if (al_equal(name, "unix-connect")) {
    return [1n, "rt_b_unix_connect", "rt_clo_unix_connect"];
  } else if (al_equal(name, "unix-read-line")) {
    return [1n, "rt_b_unix_read_line", "rt_clo_unix_read_line"];
  } else if (al_equal(name, "unix-read-line-bounded")) {
    return [3n, "rt_b_unix_read_line_bounded", "rt_clo_unix_read_line_bounded"];
  } else if (al_equal(name, "unix-write")) {
    return [2n, "rt_b_unix_write", "rt_clo_unix_write"];
  } else if (al_equal(name, "unix-write-bounded")) {
    return [3n, "rt_b_unix_write_bounded", "rt_clo_unix_write_bounded"];
  } else if (al_equal(name, "unix-close")) {
    return [1n, "rt_b_unix_close", "rt_clo_unix_close"];
  } else if (al_equal(name, "uring-probe")) {
    return [0n, "rt_b_uring_probe", "rt_clo_uring_probe"];
  } else if (al_equal(name, "uring-batch-pwrite-sync")) {
    return [4n, "rt_b_uring_batch_pwrite_sync", "rt_clo_uring_batch_pwrite_sync"];
  } else if (al_equal(name, "uring-batch-pread-u8")) {
    return [3n, "rt_b_uring_batch_pread_u8", "rt_clo_uring_batch_pread_u8"];
  } else {
    return xaBuiltinInfoU8(name);
  }
}

/** Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`. */
export function xaBuiltinInfoUnder(name: unknown): unknown {
  if (al_equal(name, "__xa_recv_stash_take")) {
    return [0n, "rt_b_recv_stash_take", "rt_clo_recv_stash_take"];
  } else if (al_equal(name, "__xa_recv_stash_put")) {
    return [1n, "rt_b_recv_stash_put", "rt_clo_recv_stash_put"];
  } else if (al_equal(name, "__xa_recv_deadline")) {
    return [1n, "rt_b_recv_deadline", "rt_clo_recv_deadline"];
  } else if (al_equal(name, "__xa_recv_mbox_raw")) {
    return [1n, "rt_b_recv_mbox_raw", "rt_clo_recv_mbox_raw"];
  } else if (al_equal(name, "__xa_par_run")) {
    return [1n, "rt_b_par_run", "rt_clo_par_run"];
  } else if (al_equal(name, "__xa_par_vec")) {
    return [-1n, "rt_b_vec", "rt_clo_vec"];
  } else if (al_equal(name, "__xa_par_ref")) {
    return [2n, "rt_b_vec_ref", "rt_clo_vec_ref"];
  } else if (al_equal(name, "__xa_future")) {
    return [1n, "rt_b_future", "rt_clo_future"];
  } else {
    return null;
  }
}

/** First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil. */
export function xaBuiltinInfo(name: unknown): unknown {
  if ((al_len(name) === 0n)) {
    return null;
  } else {
    switch (al_at(name, 0n)) {
      case 42n:
      {
        if (al_equal(name, "*")) {
          return [-1n, "rt_b_mul", "rt_clo_mul"];
        } else {
          return null;
        }
      }
      case 43n:
      {
        if (al_equal(name, "+")) {
          return [-1n, "rt_b_add", "rt_clo_add"];
        } else {
          return null;
        }
      }
      case 45n:
      {
        if (al_equal(name, "-")) {
          return [-1n, "rt_b_sub", "rt_clo_sub"];
        } else {
          return null;
        }
      }
      case 47n:
      {
        if (al_equal(name, "/")) {
          return [2n, "rt_div2", "rt_clo_div"];
        } else {
          return null;
        }
      }
      case 60n:
      {
        if (al_equal(name, "<")) {
          return [2n, "rt_b_lt", "rt_clo_lt"];
        } else if (al_equal(name, "<=")) {
          return [2n, "rt_b_le", "rt_clo_le"];
        } else {
          return null;
        }
      }
      case 61n:
      {
        if (al_equal(name, "=")) {
          return [2n, "rt_b_num_eq", "rt_clo_num_eq"];
        } else {
          return null;
        }
      }
      case 62n:
      {
        if (al_equal(name, ">")) {
          return [2n, "rt_b_gt", "rt_clo_gt"];
        } else if (al_equal(name, ">=")) {
          return [2n, "rt_b_ge", "rt_clo_ge"];
        } else {
          return null;
        }
      }
      case 95n:
      {
        return xaBuiltinInfoUnder(name);
      }
      case 97n:
      {
        return xaBuiltinInfoA(name);
      }
      case 98n:
      {
        return xaBuiltinInfoB(name);
      }
      case 99n:
      {
        return xaBuiltinInfoC(name);
      }
      case 100n:
      {
        if (al_equal(name, "del")) {
          return [2n, "rt_b_map_del", "rt_clo_map_del"];
        } else {
          return null;
        }
      }
      case 101n:
      {
        return xaBuiltinInfoE(name);
      }
      case 102n:
      {
        return xaBuiltinInfoF(name);
      }
      case 103n:
      {
        if (al_equal(name, "get")) {
          return [2n, "rt_b_map_get", "rt_clo_map_get"];
        } else {
          return null;
        }
      }
      case 105n:
      {
        return xaBuiltinInfoI(name);
      }
      case 104n:
      {
        if (al_equal(name, "has")) {
          return [2n, "rt_b_map_has", "rt_clo_map_has"];
        } else if (al_equal(name, "hmac-sha256")) {
          return [2n, "rt_b_hmac_sha256", "rt_clo_hmac_sha256"];
        } else {
          return null;
        }
      }
      case 108n:
      {
        if (al_equal(name, "len")) {
          return [1n, "rt_b_len", "rt_clo_len"];
        } else if (al_equal(name, "list")) {
          return [-1n, "rt_b_list", "rt_clo_list"];
        } else if (al_equal(name, "length")) {
          return [1n, "rt_b_length", "rt_clo_length"];
        } else {
          return null;
        }
      }
      case 109n:
      {
        return xaBuiltinInfoM(name);
      }
      case 110n:
      {
        return xaBuiltinInfoN(name);
      }
      case 112n:
      {
        return xaBuiltinInfoP(name);
      }
      case 114n:
      {
        return xaBuiltinInfoR(name);
      }
      case 115n:
      {
        return xaBuiltinInfoS(name);
      }
      case 117n:
      {
        return xaBuiltinInfoU(name);
      }
      case 118n:
      {
        return xaBuiltinInfoV(name);
      }
      case 119n:
      {
        if (al_equal(name, "write-file")) {
          return [2n, "rt_b_write_file", "rt_clo_write_file"];
        } else if (al_equal(name, "write-stdout")) {
          return [1n, "rt_b_write_stdout", "rt_clo_write_stdout"];
        } else {
          return null;
        }
      }
      case 120n:
      {
        if (al_equal(name, "xa-jit-call")) {
          return [3n, "rt_b_xa_jit_call", "rt_clo_xa_jit_call"];
        } else if (al_equal(name, "xa-jit-sandbox")) {
          return [-1n, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox"];
        } else if (al_equal(name, "xa-jit-sandbox-stats")) {
          return [-1n, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats"];
        } else if (al_equal(name, "xa-jit-sandbox-isolated")) {
          return [-1n, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated"];
        } else if (al_equal(name, "xa-write-elf-raw")) {
          return [2n, "rt_b_write_elf_raw", "rt_clo_write_elf_raw"];
        } else if (al_equal(name, "xa-try")) {
          return [1n, "rt_b_xa_try", "rt_clo_xa_try"];
        } else {
          return null;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
 * their table arity; the variadic (-1) entries are listed here from their runtime implementations.
 */
export function xaBuiltinArityRange(name: unknown, arity: unknown): unknown {
  if ((arity >= 0n)) {
    return cons(arity, arity);
  } else if (al_equal(name, "-")) {
    return cons(1n, -1n);
  } else if (al_equal(name, "apply")) {
    return cons(2n, -1n);
  } else if (al_equal(name, "funcall")) {
    return cons(1n, -1n);
  } else if (al_equal(name, "fx-")) {
    return cons(1n, 2n);
  } else if ((al_equal(name, "xa-jit-sandbox") || al_equal(name, "xa-jit-sandbox-stats"))) {
    return cons(6n, 6n);
  } else if (al_equal(name, "xa-jit-sandbox-isolated")) {
    return cons(6n, 7n);
  } else {
    return cons(0n, -1n);
  }
}

/** Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count. */
export function xaArityError(name: unknown, rng: unknown, argc: unknown): unknown {
  throw new Error(("Arity mismatch: " + (name + (" expects " + ((al_equal(head(rng), tail(rng)) ? (al_str(head(rng)) + (al_equal(head(rng), 1n) ? " argument" : " arguments")) : ((tail(rng) < 0n) ? ("at least " + (al_str(head(rng)) + (al_equal(head(rng), 1n) ? " argument" : " arguments"))) : (al_str(head(rng)) + (" to " + (al_str(tail(rng)) + " arguments"))))) + (", got " + al_str(argc)))))));
}

/** Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch. */
export function xaArityCheck(name: unknown, rng: unknown, argc: unknown): unknown {
  if (((argc >= head(rng)) && ((tail(rng) < 0n) || (argc <= tail(rng))))) {
    return true;
  } else {
    return xaArityError(name, rng, argc);
  }
}

/** Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates. */
export function xaTypeFbipBaseP(s: unknown): unknown {
  return (
    al_equal(s, "strbuf") ||
    (
      al_equal(s, "vec") ||
      (
        al_equal(s, "map") ||
        (
          al_equal(s, "i64-vec") ||
          (
            al_equal(s, "f64-vec") ||
            (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
          )
        )
      )
    )
  );
}

/**
 * Recognizes the five packed length-indexed vector constructors, whose element type is fixed by the kind
 * itself so `(f64-vec N)` takes only the compile-time length.
 */
export function xaVecnPackedKindP(s: unknown): unknown {
  return (
    al_equal(s, "f64-vec") ||
    (
      al_equal(s, "i64-vec") ||
      (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
    )
  );
}

/**
 * Upper bound on a compile-time vector length index; it keeps `(vec T N)` lengths inside the fixnum range
 * every static length computation (index bounds, descriptor strings) assumes.
 */
export function xaVecnMaxLen(): unknown {
  return 1048576n;
}

/** Tests whether `n` is a usable compile-time vector length literal (a non-negative fixnum within the budget). */
export function xaVecnLenOkP(n: unknown): unknown {
  return (
    numberp(n) &&
    (al_bool((f64p(n) === null)) && (al_bool((n >= 0n)) && al_bool((n <= xaVecnMaxLen()))))
  );
}

/** Element type term of a packed length-indexed vector kind (`f64`-valued vs `i64`-valued lanes). */
export function xaVecnPackedElem(kind: unknown): unknown {
  if ((al_equal(kind, "f64-vec") || al_equal(kind, "f32-vec"))) {
    return "f64";
  } else {
    return "i64";
  }
}

/**
 * Runtime descriptor prefix of a length-indexed vector kind, the locked `xa-norm-type` contract shared with
 * the AIR lowering and evaluator guards (`(f64-vec 16)` -> `"f64vn:16"`).
 */
export function xaVecnDescPfx(kind: unknown): unknown {
  if (al_equal(kind, "vec")) {
    return "vecn:";
  } else if (al_equal(kind, "f64-vec")) {
    return "f64vn:";
  } else if (al_equal(kind, "i64-vec")) {
    return "i64vn:";
  } else if (al_equal(kind, "f32-vec")) {
    return "f32vn:";
  } else if (al_equal(kind, "i32-vec")) {
    return "i32vn:";
  } else {
    return "u8vn:";
  }
}

/** Builds the runtime descriptor string of a length-indexed vector type. */
export function xaVecnDesc(kind: unknown, n: unknown): unknown {
  return (xaVecnDescPfx(kind) + al_str(n));
}

/** Recovers the vector kind of a length-indexed runtime descriptor string, or `nil` for any other type code. */
export function xaTypVecnKind(tp: unknown): unknown {
  if (((stringp(tp) === null) || (al_len(tp) < 6n))) {
    return null;
  } else if (al_equal(al_sub(tp, 0n, 5n), "vecn:")) {
    return "vec";
  } else if (al_equal(al_sub(tp, 0n, 6n), "f64vn:")) {
    return "f64-vec";
  } else if (al_equal(al_sub(tp, 0n, 6n), "i64vn:")) {
    return "i64-vec";
  } else if (al_equal(al_sub(tp, 0n, 6n), "f32vn:")) {
    return "f32-vec";
  } else if (al_equal(al_sub(tp, 0n, 6n), "i32vn:")) {
    return "i32-vec";
  } else if (al_equal(al_sub(tp, 0n, 5n), "u8vn:")) {
    return "u8-vec";
  } else {
    return null;
  }
}

/** Tests whether a runtime descriptor string is length-indexed. */
export function xaTypIsVecnP(tp: unknown): unknown {
  return al_bool((!(xaTypVecnKind(tp) === null)));
}

/** Parses the declared length out of a length-indexed runtime descriptor string. */
export function xaTypVecnLen(tp: unknown): unknown {
  const k = xaTypVecnKind(tp);
  if ((k === null)) {
    return null;
  } else {
    return xaParseUintStr(al_sub(tp, al_len(xaVecnDescPfx(k)), al_len(tp)), 0n, 0n);
  }
}

/** Recognizes the generic-unifier term of a length-indexed vector, `("vn" kind elem N)`. */
export function xaGtypVnP(tp: unknown): unknown {
  return (pairp(tp) && al_equal(head(tp), "vn"));
}

/** Constructs the generic-unifier term of a length-indexed vector type. */
export function xaGtypMkVn(kind: unknown, elem: unknown, n: unknown): unknown {
  return ["vn", kind, elem, n];
}

/**
 * Constructs a length-indexed vector term keeping the `'inf` marker of an INFERRED length (a `*-make`
 * call), which constant-index bounds rejection must not treat as a programmer-declared length.
 */
export function xaGtypMkVnK(kind: unknown, elem: unknown, n: unknown, inf: unknown): unknown {
  if ((inf === null)) {
    return ["vn", kind, elem, n];
  } else {
    return ["vn", kind, elem, n, inf];
  }
}

/** Tests whether a length-indexed vector term's length was inferred from a constructor rather than declared. */
export function xaGtypVnInferredP(tp: unknown): unknown {
  return al_bool((!(xaNthSafe(4n, tp) === null)));
}

/** Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix. */
export function xaTypeIsUniqueP(typ: unknown): unknown {
  if ((symbolp(typ) || stringp(typ))) {
    const s = (stringp(typ) ? typ : al_str(typ));
    return (al_bool((al_len(s) > 0n)) && al_equal(al_at(s, 0n), 33n));
  } else if ((pairp(typ) && symbolp(head(typ)))) {
    const s = al_str(head(typ));
    return (al_bool((al_len(s) > 0n)) && al_equal(al_at(s, 0n), 33n));
  } else {
    return null;
  }
}

/**
 * Recognizes a length-indexed vector type expression (`(vec T N)`, `(!vec T N)`, `(f64-vec N)`, `(!u8-vec N)`),
 * returning `(kind elem-raw raw-N)` with the length argument still unvalidated, else `nil`.
 */
export function xaVecnParse(typ: unknown): unknown {
  if (((pairp(typ) === null) || (symbolp(head(typ)) === null) || (xaProperListP(typ) === null))) {
    return null;
  } else {
    const raw = stringDowncase(al_str(head(typ)));
    const kind = (((al_len(raw) > 1n) && al_equal(al_at(raw, 0n), 33n)) ? al_sub(raw, 1n, al_len(raw)) : raw);
    const args = tail(typ);
    const argc = xaListLen(args);
    if ((al_equal(kind, "vec") && al_equal(argc, 2n) && al_truthy(xaVecnIntLitP(nth(1n, args))))) {
      return [kind, nth(0n, args), nth(1n, args)];
    } else if ((al_truthy(xaVecnPackedKindP(kind)) &&
      al_equal(argc, 1n) &&
      al_truthy(xaVecnIntLitP(nth(0n, args))))) {
      return [kind, null, nth(0n, args)];
    } else {
      return null;
    }
  }
}

/**
 * Tests whether a type argument is an integer literal, the only shape that turns `(vec T x)` into a
 * length-indexed vector instead of the historical wrong-arity diagnostic.
 */
export function xaVecnIntLitP(n: unknown): unknown {
  return (numberp(n) && al_bool((f64p(n) === null)));
}

/**
 * Validates the length argument of a parsed length-indexed vector type, raising a compile-time error for a
 * negative or over-budget `N`.
 */
export function xaVecnCheckLen(pr: unknown, typ: unknown): unknown {
  const n = nth(2n, pr);
  if (al_truthy(xaVecnLenOkP(n))) {
    return n;
  } else {
    throw new Error(("Type error: " + (nth(0n, pr) + (" length must be a non-negative integer literal <= 1048576, got " + al_str(nth(2n, pr))))));
  }
}

/** Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations. */
export function xaTypeUniqueBase(typ: unknown): unknown {
  if ((symbolp(typ) || stringp(typ))) {
    const s = (stringp(typ) ? typ : al_str(typ));
    const base = ((al_len(s) > 1n) ? stringDowncase(al_sub(s, 1n, al_len(s))) : "");
    if (al_truthy(xaTypeFbipBaseP(base))) {
      return base;
    } else {
      throw new Error("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec");
    }
  } else if ((pairp(typ) && symbolp(head(typ)))) {
    if ((xaProperListP(typ) === null)) {
      throw new Error(("Type error: invalid unique parameterized type " + al_str(typ)));
    } else {
      const s = al_str(head(typ));
      const base = ((al_len(s) > 1n) ? stringDowncase(al_sub(s, 1n, al_len(s))) : "");
      const argc = xaListLen(tail(typ));
      if (al_equal(base, "vec")) {
        if (al_equal(argc, 1n)) {
          return "vec";
        } else if ((al_equal(argc, 2n) && (!(xaVecnParse(typ) === null)))) {
          return "vec";
        } else {
          throw new Error(("Type error: Type !vec expects 1 type argument, got " + al_str(argc)));
        }
      } else if (al_equal(base, "map")) {
        if (al_equal(argc, 2n)) {
          return "map";
        } else {
          throw new Error(("Type error: Type !map expects 2 type arguments, got " + al_str(argc)));
        }
      } else if ((al_truthy(xaVecnPackedKindP(base)) && al_equal(argc, 1n) && (!(xaVecnParse(typ) === null)))) {
        return base;
      } else {
        throw new Error(("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got " + s));
      }
    }
  } else {
    throw new Error("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec");
  }
}

/** Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`). */
export function xaBuiltinTypeCtorP(s: unknown): unknown {
  return (
    al_equal(s, "vec") ||
    (
      al_equal(s, "list") ||
      (
        al_equal(s, "pvec") ||
        (
          al_equal(s, "map") ||
          (
            al_equal(s, "pair") ||
            (
              al_equal(s, "values") ||
              (
                al_equal(s, "fn") ||
                (
                  al_equal(s, "struct") ||
                  (
                    al_equal(s, "?") ||
                    (al_equal(s, "tuple") || (al_equal(s, "future") || (al_equal(s, "pid") || al_equal(s, "or"))))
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
 * Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
 * declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
 * they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
 */
export function xaNumericTypeNameP(s: unknown): unknown {
  return (al_equal(s, "num") || al_equal(s, "number"));
}

/** Recognizes reserved built-in type names so generic declarations reject them as type parameter names. */
export function xaBuiltinTypeNameP(s: unknown): unknown {
  return xaStrIn(s, "any", "t", "nil", "_", "i64", "int", "fixnum", "f64", "float", "bool", "boolean", "str", "string", "sym", "symbol", "slice", "strbuf", "f64-vec", "i64-vec", "f32-vec", "i32-vec", "u8-vec", "vec", "vector", "pvec", "map", "pid", "pair", "list", "fn", "function", "values", "struct", "data", "type", "module", "import", "?", "tuple", "future", "or");
}

/**
 * True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
 * user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
 * of `xa-builtin-type-name-p`, which is what guards declaration names.
 */
export function xaNumPrimNameP(s: unknown): unknown {
  return (al_equal(s, "num") || al_equal(s, "number"));
}

/**
 * True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
 * `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
 * `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
 * `alien-verify` refuse them.
 */
export function xaPrimTypeNameP(s: unknown): unknown {
  return al_or(xaBuiltinTypeNameP(s), () => xaNumPrimNameP(s));
}

/**
 * True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
 * of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
 * ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
 * question asked, so both shapes are consulted rather than threading a flag through every caller.
 */
export function xaTdeclAnyP(s: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(stbl === null))) &&
    (
      al_bool((!(xaAvlGet(("__typ_decl:" + s), stbl) === null))) ||
      (
        al_bool((!(xaSbGetVal((" ?typmeta:" + s), stbl) === null))) ||
        (
          al_bool((!(xaSbHasP(("data:" + s), stbl) === null))) ||
          al_bool((!(xaSbHasP(("struct:" + s), stbl) === null)))
        )
      )
    )
  );
}

/**
 * True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
 * program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
 * this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
 */
export function xaPrimTypeNameInP(s: unknown, stbl: unknown, isstypes: unknown): unknown {
  return al_or(
    xaBuiltinTypeNameP(s),
    () => (
      al_truthy(xaNumPrimNameP(s))
        ? (
          al_bool((xaLookupTdeclInfo(s, stbl, isstypes) === null)) &&
          al_bool((xaTdeclAnyP(s, stbl) === null))
        )
        : null
    )
  );
}

/** Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name. */
export function xaSplitModPrefixLoop(s: string, i: bigint, last: bigint): XaCompAnaStrPair {
  if ((i >= al_len(s))) {
    if ((last < 0n)) {
      return cons("", s);
    } else {
      return cons(al_sub(s, 0n, (last + 1n)), al_sub(s, (last + 1n), al_len(s)));
    }
  } else {
    return xaSplitModPrefixLoop(s, (i + 1n), (al_equal(al_at(s, i), 47n) ? i : last));
  }
}

/** Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope. */
export function xaSplitModPrefix(s: string): XaCompAnaStrPair {
  return xaSplitModPrefixLoop(s, 0n, -1n);
}

/** Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups. */
export function xaStrListToAvl(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaStrListToAvl(tail(xs), xaAvlPut(head(xs), true, acc));
  }
}

/** Tail-recursively checks that a list is nil-terminated (rejecting improper dotted lists). */
export function xaProperListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Validates generic type parameters on `struct`/`data` headers, rejecting non-symbols, `!`, `/`, builtins, and dups. */
export function xaParseTparamsLoop(ps: unknown, nstr: unknown, seen: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if ((symbolp(p) === null)) {
      throw new Error(("Type error: invalid type parameter " + (al_str(p) + (" in " + nstr))));
    } else {
      const raw = al_str(p);
      const low = stringDowncase(raw);
      if ((al_equal(al_len(raw), 0n) ||
        al_equal(al_at(raw, 0n), 33n) ||
        (stringFind(raw, "/", 0n) >= 0n) ||
        al_truthy(xaPrimTypeNameP(low)))) {
        throw new Error(("Type error: invalid type parameter " + (raw + (" in " + nstr))));
      } else if ((!(xaSbHasP(low, seen) === null))) {
        throw new Error(("Type error: duplicate type parameter " + (low + (" in " + nstr))));
      } else {
        return xaParseTparamsLoop(tail(ps), nstr, xaAvlPut(low, true, seen), cons(low, acc));
      }
    }
  }
}

/**
 * Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
 * parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
 * builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
 */
export function xaParseTparamsOrdLoop(ps: unknown, nstr: unknown, seen_tp: unknown, seen_eff: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if ((symbolp(p) === null)) {
      throw new Error(("Type error: invalid type parameter " + (al_str(p) + (" in " + nstr))));
    } else {
      const raw = al_str(p);
      const low = stringDowncase(raw);
      if ((al_equal(al_len(raw), 0n) || (stringFind(raw, "/", 0n) >= 0n))) {
        throw new Error(("Type error: invalid type parameter " + (raw + (" in " + nstr))));
      } else if (al_equal(al_at(raw, 0n), 33n)) {
        const ename = ((al_len(low) > 1n) ? al_sub(low, 1n, al_len(low)) : "");
        if ((al_equal(al_len(ename), 0n) ||
          al_equal(ename, "pure") ||
          al_equal(ename, "unique") ||
          al_truthy(xaCapNameValidP(ename)) ||
          al_truthy(xaTypeFbipBaseP(ename)))) {
          throw new Error(("Type error: invalid effect parameter " + (raw + (" in " + nstr))));
        } else if ((!(xaSbHasP(ename, seen_eff) === null))) {
          throw new Error(("Type error: duplicate effect parameter " + (raw + (" in " + nstr))));
        } else {
          return xaParseTparamsOrdLoop(tail(ps), nstr, seen_tp, xaAvlPut(ename, true, seen_eff), cons(low, acc));
        }
      } else if (al_truthy(xaPrimTypeNameP(low))) {
        throw new Error(("Type error: invalid type parameter " + (raw + (" in " + nstr))));
      } else if ((!(xaSbHasP(low, seen_tp) === null))) {
        throw new Error(("Type error: duplicate type parameter " + (low + (" in " + nstr))));
      } else {
        return xaParseTparamsOrdLoop(tail(ps), nstr, xaAvlPut(low, true, seen_tp), seen_eff, cons(low, acc));
      }
    }
  }
}

/** Keeps only the generic type parameters of an ordered header parameter list. */
export function xaHdrTparamsOnly(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_equal(al_at(head(ps), 0n), 33n)) {
    return xaHdrTparamsOnly(tail(ps), acc);
  } else {
    return xaHdrTparamsOnly(tail(ps), cons(head(ps), acc));
  }
}

/** Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix. */
export function xaHdrEffparamsOnly(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_equal(al_at(head(ps), 0n), 33n)) {
    return xaHdrEffparamsOnly(tail(ps), cons(al_sub(head(ps), 1n, al_len(head(ps))), acc));
  } else {
    return xaHdrEffparamsOnly(tail(ps), acc);
  }
}

/**
 * Parses a plain or generic `(Name T1 ... !e ...)` type header into
 * `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
 * marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
 */
export function xaParseTypeHdr(hdr: unknown, errpfx: unknown): unknown {
  if (symbolp(hdr)) {
    return [stringDowncase(al_str(hdr)), 0n, null, null];
  } else if ((pairp(hdr) && al_truthy(xaProperListP(hdr)) && symbolp(head(hdr)))) {
    const nstr = stringDowncase(al_str(head(hdr)));
    if ((pairp(tail(hdr)) === null)) {
      throw new Error(("Type error: generic " + (nstr + " expects at least 1 type parameter")));
    } else {
      const tps = xaParseTparamsOrdLoop(tail(hdr), nstr, null, null, null);
      return [nstr, xaListLen(tps), tps, xaHdrEffparamsOnly(tps, null)];
    }
  } else {
    throw new Error((errpfx + ": expected type name"));
  }
}

/** Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols. */
export function xaTrCnamesOkP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else if ((symbolp(head(xs)) &&
    (al_bool((head(xs) === null)) === null) &&
    (xaSymBangP(head(xs)) === null))) {
    return xaTrCnamesOkP(tail(xs));
  } else {
    return null;
  }
}

/**
 * Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
 * existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
 */
export function xaTrHdrParamSym(p: unknown, nstr: unknown): unknown {
  if ((pairp(p) === null)) {
    return p;
  } else if ((al_truthy(xaProperListP(p)) &&
    symbolp(head(p)) &&
    (al_bool((head(p) === null)) === null) &&
    (xaSymBangP(head(p)) === null) &&
    pairp(tail(p)) &&
    al_truthy(xaTrCnamesOkP(tail(p))))) {
    return head(p);
  } else {
    throw new Error(("Type error: invalid type parameter " + (formatSexp(p) + (" in " + nstr))));
  }
}

/** Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`. */
export function xaParseFnTparamsLoop(ps: unknown, nstr: unknown, seen_tp: unknown, seen_eff: unknown, tp_acc: unknown, eff_acc: unknown): unknown {
  if ((ps === null)) {
    return [reverse(tp_acc), reverse(eff_acc)];
  } else {
    const p = xaTrHdrParamSym(head(ps), nstr);
    if ((symbolp(p) === null)) {
      throw new Error(("Type error: invalid type parameter " + (al_str(p) + (" in " + nstr))));
    } else {
      const raw = al_str(p);
      const low = stringDowncase(raw);
      if ((al_equal(al_len(raw), 0n) || (stringFind(raw, "/", 0n) >= 0n))) {
        throw new Error(("Type error: invalid type parameter " + (raw + (" in " + nstr))));
      } else if (al_equal(al_at(raw, 0n), 33n)) {
        const ename = ((al_len(low) > 1n) ? al_sub(low, 1n, al_len(low)) : "");
        if ((al_equal(al_len(ename), 0n) ||
          al_equal(ename, "pure") ||
          al_equal(ename, "unique") ||
          al_truthy(xaCapNameValidP(ename)) ||
          al_truthy(xaTypeFbipBaseP(ename)))) {
          throw new Error(("Type error: invalid effect parameter " + (raw + (" in " + nstr))));
        } else if ((!(xaSbHasP(ename, seen_eff) === null))) {
          throw new Error(("Type error: duplicate effect parameter " + (raw + (" in " + nstr))));
        } else {
          return xaParseFnTparamsLoop(tail(ps), nstr, seen_tp, xaAvlPut(ename, true, seen_eff), tp_acc, cons(ename, eff_acc));
        }
      } else if (al_truthy(xaPrimTypeNameP(low))) {
        throw new Error(("Type error: invalid type parameter " + (raw + (" in " + nstr))));
      } else if ((!(xaSbHasP(low, seen_tp) === null))) {
        throw new Error(("Type error: duplicate type parameter " + (low + (" in " + nstr))));
      } else {
        return xaParseFnTparamsLoop(tail(ps), nstr, xaAvlPut(low, true, seen_tp), seen_eff, cons(low, tp_acc), eff_acc);
      }
    }
  }
}

/** Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`. */
export function xaParseFnHdr(hdr: unknown, errpfx: unknown): unknown {
  if (symbolp(hdr)) {
    return [stringDowncase(al_str(hdr)), 0n, null, null];
  } else if ((pairp(hdr) && al_truthy(xaProperListP(hdr)) && symbolp(head(hdr)))) {
    const nstr = stringDowncase(al_str(head(hdr)));
    if ((pairp(tail(hdr)) === null)) {
      throw new Error(("Type error: generic " + (nstr + " expects at least 1 type parameter")));
    } else {
      const res = xaParseFnTparamsLoop(tail(hdr), nstr, null, null, null, null);
      const tps = nth(0n, res);
      const eps = nth(1n, res);
      return [nstr, xaListLen(tps), tps, eps];
    }
  } else {
    throw new Error((errpfx + ": expected function name"));
  }
}

/** Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var. */
export function xaFnEffListSyntaxP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else if (symbolp(head(xs))) {
    const raw = al_str(head(xs));
    const low = ((al_len(raw) > 1n) ? stringDowncase(al_sub(raw, 1n, al_len(raw))) : "");
    if (((al_len(raw) > 1n) &&
      al_equal(al_at(raw, 0n), 33n) &&
      (stringFind(raw, "/", 0n) < 0n) &&
      (!(al_equal(low, "pure"))) &&
      (al_truthy(xaCapNameValidP(low)) || (xaTypeFbipBaseP(low) === null)))) {
      return xaFnEffListSyntaxP(tail(xs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
 * the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
 * `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
 */
export function xaEffTokenName(x: unknown): unknown {
  if ((symbolp(x) === null)) {
    return null;
  } else {
    const raw = al_str(x);
    if (((al_len(raw) < 2n) ||
      (al_equal(al_at(raw, 0n), 33n) === null) ||
      (stringFind(raw, "/", 0n) >= 0n))) {
      return null;
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        return sym("cap");
      } else if (al_truthy(xaCapNameValidP(low))) {
        return sym("cap");
      } else if (al_truthy(xaTypeFbipBaseP(low))) {
        return null;
      } else {
        return low;
      }
    }
  }
}

/** Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`). */
export function xaFnEffSyntaxP(eff: unknown): unknown {
  if ((eff === null)) {
    return true;
  } else if (symbolp(eff)) {
    const raw = al_str(eff);
    const low = ((al_len(raw) > 1n) ? stringDowncase(al_sub(raw, 1n, al_len(raw))) : "");
    return (
      (al_len(raw) > 1n)
        ? (
          al_equal(al_at(raw, 0n), 33n)
            ? (
              (stringFind(raw, "/", 0n) < 0n)
                ? (
                  al_equal(low, "pure")
                    ? true
                    : al_or(xaCapNameValidP(low), () => al_bool((xaTypeFbipBaseP(low) === null)))
                )
                : null
            )
            : null
        )
        : null
    );
  } else if ((pairp(eff) && al_truthy(xaProperListP(eff)))) {
    return xaFnEffListSyntaxP(eff);
  } else {
    return null;
  }
}

/** Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`. */
export function xaParseFnTypeEffList(xs: unknown, effset: unknown, checkScope: unknown, mask: unknown, seen: unknown, evs: unknown): unknown {
  if ((xs === null)) {
    return ["eff", mask, reverse(evs)];
  } else {
    const it = head(xs);
    if ((symbolp(it) === null)) {
      throw new Error(("Type error: invalid fn effect specifier " + al_str(it)));
    } else {
      const raw = al_str(it);
      if (((al_len(raw) < 2n) || (!(al_equal(al_at(raw, 0n), 33n))) || (stringFind(raw, "/", 0n) >= 0n))) {
        throw new Error(("Type error: invalid fn effect specifier " + raw));
      } else {
        const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
        if (al_equal(low, "pure")) {
          throw new Error("Type error: !pure cannot be combined inside an effect list");
        } else if (al_truthy(xaCapNameValidP(low))) {
          return xaParseFnTypeEffList(tail(xs), effset, checkScope, (mask | xaCapOneMask(low)), seen, evs);
        } else if (al_truthy(xaTypeFbipBaseP(low))) {
          throw new Error(("Type error: invalid fn effect specifier " + raw));
        } else if ((al_truthy(checkScope) && ((effset === null) || (xaSbHasP(low, effset) === null)))) {
          throw new Error(("Capability error: undeclared effect variable " + raw));
        } else if (al_truthy(xaSbHasP(low, seen))) {
          return xaParseFnTypeEffList(tail(xs), effset, checkScope, mask, seen, evs);
        } else {
          return xaParseFnTypeEffList(tail(xs), effset, checkScope, mask, xaAvlPut(low, true, seen), cons(low, evs));
        }
      }
    }
  }
}

/** Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`. */
export function xaParseFnTypeEff(eff: unknown, effset: unknown, checkScope: unknown): unknown {
  if ((eff === null)) {
    return ["eff", 0n, null];
  } else if (symbolp(eff)) {
    const raw = al_str(eff);
    if (((al_len(raw) < 2n) || (!(al_equal(al_at(raw, 0n), 33n))) || (stringFind(raw, "/", 0n) >= 0n))) {
      throw new Error(("Type error: invalid fn effect specifier " + raw));
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        return ["eff", 0n, null];
      } else if (al_truthy(xaCapNameValidP(low))) {
        return ["eff", xaCapOneMask(low), null];
      } else if (al_truthy(xaTypeFbipBaseP(low))) {
        throw new Error(("Type error: invalid fn effect specifier " + raw));
      } else if ((al_truthy(checkScope) && ((effset === null) || (xaSbHasP(low, effset) === null)))) {
        throw new Error(("Capability error: undeclared effect variable " + raw));
      } else {
        return ["eff", 0n, [low]];
      }
    }
  } else if ((pairp(eff) && al_truthy(xaProperListP(eff)))) {
    return xaParseFnTypeEffList(eff, effset, checkScope, 0n, null, null);
  } else {
    throw new Error(("Type error: invalid fn effect specifier " + al_str(eff)));
  }
}

/** Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table. */
export function xaLookupTdeclInfo(nm: unknown, stbl: unknown, isstypes: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else if (al_truthy(isstypes)) {
    const tm = xaSbGetVal((" ?typmeta:" + nm), stbl);
    if ((!(tm === null))) {
      return [true, head(tm)];
    } else if (al_truthy(xaSbHasP(("data:" + nm), stbl))) {
      return [true, 0n];
    } else if (al_truthy(xaSbHasP(("struct:" + nm), stbl))) {
      return [true, 0n];
    } else {
      return null;
    }
  } else {
    const th = xaAvlGet(("__typ_decl:" + nm), stbl);
    if ((al_bool((th === null)) === null)) {
      return [true, nth(1n, tail(th))];
    } else {
      return null;
    }
  }
}

/**
 * Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
 * `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
 */
export function xaOrNonnilArgs(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else if ((head(xs) === null)) {
    return xaOrNonnilArgs(tail(xs), acc);
  } else {
    return xaOrNonnilArgs(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
 * the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
 */
export function xaOrNilMembersAsType(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else if ((head(xs) === null)) {
    return xaOrNilMembersAsType(tail(xs), cons("nil", acc));
  } else {
    return xaOrNilMembersAsType(tail(xs), cons(head(xs), acc));
  }
}

/** Checks whether a name appears in the module-wide set of declared generic type parameter names. */
export function xaAllTparamsHasP(low: unknown, stbl: unknown, isstypes: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else if (al_truthy(isstypes)) {
    const hit = xaSbGet(" ?all_tparams", stbl);
    if ((hit === null)) {
      return null;
    } else {
      return al_bool((!(xaSbHasP(low, tail(hit)) === null)));
    }
  } else {
    const hit = xaAvlGet("__all_tparams", stbl);
    if ((hit === null)) {
      return null;
    } else {
      return al_bool((!(xaSbHasP(low, tail(hit)) === null)));
    }
  }
}

/** Pushes type arguments onto an explicit validation worklist tagged with `intarg` context. */
export function xaPushTargsTag(xs: unknown, tag: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaPushTargsTag(tail(xs), tag, cons(cons(head(xs), tag), stk));
  }
}

/** Explicit-stack walk checking whether an expression contains an unquoted reference to `result`. */
export function xaRetMentionsResultLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      if (al_equal(stringDowncase(al_str(expr)), "result")) {
        return true;
      } else {
        return xaRetMentionsResultLoop(rem);
      }
    } else if (pairp(expr)) {
      const hd = head(expr);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
        return xaRetMentionsResultLoop(rem);
      } else {
        return xaRetMentionsResultLoop(cons(head(expr), cons(tail(expr), rem)));
      }
    } else {
      return xaRetMentionsResultLoop(rem);
    }
  }
}

/** Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args. */
export function xaRetMentionsResultP(expr: unknown): unknown {
  return xaRetMentionsResultLoop([expr]);
}

/**
 * Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
 * ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
 * annotation because its head is an FBIP base, not a capability or effect variable.
 */
export function xaEffListTargP(expr: unknown): unknown {
  return (
    pairp(expr)
      ? (
        al_truthy(xaProperListP(expr))
          ? (symbolp(head(expr)) ? xaFnEffListSyntaxP(expr) : null)
          : null
      )
      : null
  );
}

/** Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression. */
export function xaIsTypeExprLoop(stk: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown, strict: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const expr = head(head(stk));
    const intarg = tail(head(stk));
    const rem = tail(stk);
    if (symbolp(expr)) {
      const s = stringDowncase(al_str(expr));
      if (((al_len(s) > 1n) && al_equal(al_at(s, 0n), 33n))) {
        if ((!(xaEffTokenName(expr) === null))) {
          return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        } else if (((intarg === null) && al_truthy(xaTypeFbipBaseP(al_sub(s, 1n, al_len(s)))))) {
          return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return null;
        }
      } else if (al_truthy(xaPrimTypeNameInP(s, stbl, isstypes))) {
        if ((al_equal(s, "values") ||
          al_equal(s, "struct") ||
          al_equal(s, "data") ||
          al_equal(s, "type") ||
          al_equal(s, "module") ||
          al_equal(s, "import") ||
          al_equal(s, "t") ||
          al_equal(s, "nil") ||
          al_equal(s, "_") ||
          al_equal(s, "?") ||
          al_equal(s, "or") ||
          al_equal(s, "tuple"))) {
          return null;
        } else {
          return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      } else if (((!(tpset === null)) && (!(xaSbHasP(s, tpset) === null)))) {
        return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else if ((al_truthy(allow_alltp) && al_truthy(xaAllTparamsHasP(s, stbl, isstypes)))) {
        return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else {
        const td = xaLookupTdeclInfo(s, stbl, isstypes);
        if ((td === null)) {
          if ((al_truthy(strict) || al_truthy(intarg))) {
            return null;
          } else {
            return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
          }
        } else if ((nth(1n, td) > 0n)) {
          return null;
        } else {
          return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      }
    } else if ((pairp(expr) && al_truthy(xaProperListP(expr)) && symbolp(head(expr)))) {
      const s = stringDowncase(al_str(head(expr)));
      const args = tail(expr);
      const argc = xaListLen(args);
      const td = xaLookupTdeclInfo(s, stbl, isstypes);
      if (((!(intarg === null)) && al_truthy(xaEffListTargP(expr)))) {
        return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else if (((!(td === null)) && (nth(1n, td) > 0n))) {
        if (al_equal(nth(1n, td), argc)) {
          return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return null;
        }
      } else if ((!(xaVecnParse(expr) === null))) {
        const pr = xaVecnParse(expr);
        if ((xaVecnLenOkP(nth(2n, pr)) === null)) {
          return null;
        } else if ((al_equal(al_at(s, 0n), 33n) && (!(intarg === null)))) {
          return null;
        } else if (al_equal(nth(0n, pr), "vec")) {
          return xaIsTypeExprLoop(cons(cons(nth(1n, pr), true), rem), stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      } else if (al_equal(s, "!vec")) {
        if (((intarg === null) && al_equal(argc, 1n))) {
          return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return null;
        }
      } else if (al_equal(s, "!map")) {
        if (((intarg === null) && al_equal(argc, 2n))) {
          return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return null;
        }
      } else if (al_truthy(xaBuiltinTypeCtorP(s))) {
        if (al_equal(s, "struct")) {
          if ((al_equal(argc, 1n) && symbolp(head(args)))) {
            return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return null;
          }
        } else if ((al_equal(s, "vec") ||
          al_equal(s, "list") ||
          al_equal(s, "pvec") ||
          al_equal(s, "?") ||
          al_equal(s, "future") ||
          al_equal(s, "pid"))) {
          if (al_equal(argc, 1n)) {
            return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return null;
          }
        } else if (al_equal(s, "or")) {
          const nn = xaOrNonnilArgs(args, null);
          if (((argc >= 2n) && pairp(nn))) {
            return xaIsTypeExprLoop(xaPushTargsTag(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return null;
          }
        } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
          if (al_equal(argc, 2n)) {
            return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return null;
          }
        } else if ((al_equal(s, "values") || al_equal(s, "tuple"))) {
          if ((argc >= 1n)) {
            return xaIsTypeExprLoop(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return null;
          }
        } else if (((al_equal(argc, 2n) || (al_equal(argc, 3n) && al_truthy(xaFnEffSyntaxP(nth(2n, args))))) &&
          al_truthy(xaProperListP(head(args))))) {
          return xaIsTypeExprLoop(xaPushTargsTag(reverse(head(args)), true, cons(cons(nth(1n, args), true), rem)), stbl, isstypes, tpset, allow_alltp, strict);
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
}

/** Validates a type expression, leaving a field provisional only in isolated XIF discovery. */
export function xaNormTypeValidateLoop(stk: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  return xaNormTypeValidateCore(stk, stbl, isstypes, tpset, allow_alltp, (al_bool((isstypes === null)) && al_bool((!(xaAvlGet("__xif_partial_fields", stbl) === null)))), null);
}

/**
 * Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
 * `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
 */
export function xaNormTypeValidateCore(stk: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown, partial: unknown, pending: unknown): unknown {
  if ((stk === null)) {
    return al_bool((pending === null));
  } else {
    const expr = head(head(stk));
    const intarg = tail(head(stk));
    const rem = tail(stk);
    if (((expr === null) || al_equal(expr, 0n) || al_equal(expr, 1n))) {
      if (al_truthy(intarg)) {
        throw new Error(("Type error: invalid type argument " + al_str(expr)));
      } else {
        return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      }
    } else if (stringp(expr)) {
      if (al_truthy(intarg)) {
        throw new Error(("Type error: invalid type argument " + expr));
      } else {
        return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      }
    } else if (symbolp(expr)) {
      const s = stringDowncase(al_str(expr));
      if (((al_len(s) > 0n) && al_equal(al_at(s, 0n), 33n))) {
        if ((!(xaEffTokenName(expr) === null))) {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else if (al_truthy(intarg)) {
          throw new Error("Type error: uniqueness annotation ! is only allowed at top level");
        } else {
          const _ub = xaTypeUniqueBase(s);
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (al_truthy(xaPrimTypeNameInP(s, stbl, isstypes))) {
        if (al_equal(s, "?")) {
          throw new Error("Type error: Type ? expects 1 type argument, got 0");
        } else if (al_equal(s, "or")) {
          throw new Error("Type error: Type or expects at least 2 type arguments, got 0");
        } else if (al_equal(s, "tuple")) {
          throw new Error("Type error: tuple expects at least 1 type argument");
        } else if (((intarg === null) && al_equal(s, "values"))) {
          throw new Error("Type error: invalid type expression values");
        } else if ((al_equal(s, "values") ||
          al_equal(s, "struct") ||
          al_equal(s, "data") ||
          al_equal(s, "type") ||
          al_equal(s, "module") ||
          al_equal(s, "import") ||
          al_equal(s, "_"))) {
          throw new Error(((al_truthy(intarg) ? "Type error: invalid type argument " : "Type error: invalid type ") + s));
        } else if ((al_truthy(intarg) && (al_equal(s, "t") || al_equal(s, "nil")))) {
          throw new Error(("Type error: invalid type argument " + s));
        } else {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if ((((!(tpset === null)) && (!(xaSbHasP(s, tpset) === null))) ||
        (al_truthy(allow_alltp) && al_truthy(xaAllTparamsHasP(s, stbl, isstypes))))) {
        return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      } else {
        const td = xaLookupTdeclInfo(s, stbl, isstypes);
        if (((!(td === null)) && (nth(1n, td) > 0n))) {
          throw new Error(("Type error: Type " + (s + (" expects " + (al_str(nth(1n, td)) + ((al_equal(nth(1n, td), 1n) ? " type argument" : " type arguments") + ", got 0"))))));
        } else if (((td === null) && al_truthy(intarg) && al_truthy(xaNumericTypeNameP(s)))) {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else if (((td === null) && al_truthy(intarg))) {
          if (al_truthy(partial)) {
            return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, true);
          } else {
            throw new Error(("Type error: unknown type argument " + s));
          }
        } else {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      }
    } else if ((pairp(expr) && al_truthy(xaProperListP(expr)) && symbolp(head(expr)))) {
      const hs = stringDowncase(al_str(head(expr)));
      const args = tail(expr);
      const td = xaLookupTdeclInfo(hs, stbl, isstypes);
      const got = xaListLen(args);
      if ((!(xaVecnParse(expr) === null))) {
        const pr = xaVecnParse(expr);
        const _n = xaVecnCheckLen(pr, expr);
        if ((al_equal(al_at(hs, 0n), 33n) && (!(intarg === null)))) {
          throw new Error("Type error: uniqueness annotation ! is only allowed at top level");
        } else if (al_equal(nth(0n, pr), "vec")) {
          return xaNormTypeValidateCore(cons(cons(nth(1n, pr), true), rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (((al_len(hs) > 0n) && al_equal(al_at(hs, 0n), 33n))) {
        if (((!(intarg === null)) && al_truthy(xaEffListTargP(expr)))) {
          return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else if (al_truthy(intarg)) {
          throw new Error("Type error: uniqueness annotation ! is only allowed at top level");
        } else {
          const _ub = xaTypeUniqueBase(expr);
          return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (((!(td === null)) && (nth(1n, td) > 0n))) {
        const want = nth(1n, td);
        if ((!(al_equal(want, got)))) {
          throw new Error(("Type error: Type " + (hs + (" expects " + (al_str(want) + ((al_equal(want, 1n) ? " type argument, got " : " type arguments, got ") + al_str(got)))))));
        } else {
          return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (al_truthy(xaBuiltinTypeCtorP(hs))) {
        if (al_equal(hs, "struct")) {
          if (((!(al_equal(got, 1n))) || (symbolp(head(args)) === null))) {
            throw new Error("Type error: invalid struct type specifier");
          } else {
            return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if ((al_equal(hs, "vec") ||
          al_equal(hs, "list") ||
          al_equal(hs, "pvec") ||
          al_equal(hs, "?") ||
          al_equal(hs, "future") ||
          al_equal(hs, "pid"))) {
          if ((!(al_equal(got, 1n)))) {
            throw new Error(("Type error: Type " + (hs + (" expects 1 type argument, got " + al_str(got)))));
          } else {
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if (al_equal(hs, "or")) {
          const nn = xaOrNonnilArgs(args, null);
          if ((got < 2n)) {
            throw new Error(("Type error: Type or expects at least 2 type arguments, got " + al_str(got)));
          } else if ((nn === null)) {
            throw new Error("Type error: union type or cannot contain only nil");
          } else {
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(nn), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if ((al_equal(hs, "map") || al_equal(hs, "pair"))) {
          if ((!(al_equal(got, 2n)))) {
            throw new Error(("Type error: Type " + (hs + (" expects 2 type arguments, got " + al_str(got)))));
          } else {
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if (al_equal(hs, "values")) {
          if ((got < 1n)) {
            throw new Error("Type error: Type values expects at least 1 type argument, got 0");
          } else if ((al_truthy(intarg) && (!(al_eq(intarg, sym("fnret")))))) {
            throw new Error(("Type error: (values ...) is only allowed as a return type, got " + formatSexp(expr)));
          } else {
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if (al_equal(hs, "tuple")) {
          if ((got < 1n)) {
            throw new Error("Type error: tuple expects at least 1 type argument");
          } else {
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else if (al_equal(hs, "fn")) {
          if ((((!(al_equal(got, 2n))) && (!(al_equal(got, 3n)))) || (xaProperListP(head(args)) === null))) {
            throw new Error("Type error: invalid fn type specifier");
          } else {
            const _eff = (al_equal(got, 3n) ? xaParseFnTypeEff(nth(2n, args), null, null) : null);
            return xaNormTypeValidateCore(xaPushTargsTag(reverse(head(args)), true, cons(cons(nth(1n, args), sym("fnret")), rem)), stbl, isstypes, tpset, allow_alltp, partial, pending);
          }
        } else {
          throw new Error(("Type error: invalid type expression " + al_str(expr)));
        }
      } else if ((td === null)) {
        if (al_truthy(xaPrimTypeNameP(hs))) {
          throw new Error(("Type error: Type " + (hs + (" expects 0 type arguments, got " + al_str(got)))));
        } else if (al_truthy(partial)) {
          return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, true);
        } else {
          throw new Error(("Type error: unknown parameterized type " + hs));
        }
      } else {
        const want = nth(1n, td);
        if ((!(al_equal(want, got)))) {
          throw new Error(("Type error: Type " + (hs + (" expects " + (al_str(want) + ((al_equal(want, 1n) ? " type argument, got " : " type arguments, got ") + al_str(got)))))));
        } else {
          return xaNormTypeValidateCore(xaPushTargsTag(reverse(args), true, rem), stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      }
    } else {
      throw new Error(("Type error: invalid type expression " + al_str(expr)));
    }
  }
}

/** Validates a surface type expression against declared types and normalizes it to internal gradual-type form. */
export function xaNormTypeValIn(typ: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  const _v = xaNormTypeValidateLoop([cons(typ, null)], stbl, isstypes, tpset, allow_alltp);
  return xaNormTypeIn(typ, stbl, isstypes, tpset, allow_alltp);
}

/** Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code. */
export function xaNormOptTypeIn(inner: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  if ((pairp(inner) &&
    symbolp(head(inner)) &&
    al_equal(stringDowncase(al_str(head(inner))), "?") &&
    pairp(tail(inner)))) {
    return xaNormOptTypeIn(nth(1n, inner), stbl, isstypes, tpset, allow_alltp);
  } else {
    const c = xaNormTypeIn(inner, stbl, isstypes, tpset, allow_alltp);
    if ((al_equal(c, 0n) || al_equal(c, "bool") || al_equal(c, "list"))) {
      return c;
    } else if (al_equal(c, 1n)) {
      return "opt:i64";
    } else if ((stringp(c) && (al_len(c) >= 4n) && al_equal(al_sub(c, 0n, 4n), "opt:"))) {
      return c;
    } else if (stringp(c)) {
      return ("opt:" + c);
    } else if ((pairp(c) && al_eq(head(c), sym("opt")))) {
      return c;
    } else if (al_truthy(xaNormOrDescP(c))) {
      return cons(sym("opt"), c);
    } else {
      return 0n;
    }
  }
}

/** Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`. */
export function xaNormOrDescP(c: unknown): unknown {
  return (pairp(c) && al_eq(head(c), sym("or")));
}

/**
 * Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
 * union containing it degrades to the unguarded `0` descriptor.
 */
export function xaNormOrTrivialP(c: unknown): unknown {
  return (al_equal(c, 0n) || (al_equal(c, "any") || al_equal(c, "bool")));
}

/** Tail-recursive membership test deduplicating normalized union members by structural equality. */
export function xaNormDescMemberP(c: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), c)) {
    return true;
  } else {
    return xaNormDescMemberP(c, tail(xs));
  }
}

/**
 * Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
 * nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
 */
export function xaNormOrAdd(c: unknown, acc: unknown): unknown {
  if (al_truthy(xaNormOrDescP(c))) {
    return xaNormOrAddList(tail(c), acc);
  } else if ((pairp(c) && al_eq(head(c), sym("opt")))) {
    return xaNormOrAdd(tail(c), cons(head(acc), true));
  } else if ((stringp(c) && al_truthy(xaTypIsOptP(c)))) {
    return xaNormOrAdd(xaTypOptInner(c), cons(head(acc), true));
  } else if (al_truthy(xaNormDescMemberP(c, head(acc)))) {
    return acc;
  } else {
    return cons(cons(c, head(acc)), tail(acc));
  }
}

/** Folds a member list into a deduplicated union accumulator. */
export function xaNormOrAddList(ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return acc;
  } else {
    return xaNormOrAddList(tail(ms), xaNormOrAdd(head(ms), acc));
  }
}

/**
 * Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
 * form for a single nullable member so existing guard emitters stay unchanged.
 */
export function xaNormOrFin(rs: unknown, optp: unknown): unknown {
  if ((rs === null)) {
    return 0n;
  } else if (((tail(rs) === null) && (optp === null))) {
    return head(rs);
  } else if ((tail(rs) === null)) {
    const m = head(rs);
    if (al_equal(m, 1n)) {
      return "opt:i64";
    } else if (stringp(m)) {
      return ("opt:" + m);
    } else {
      return cons(sym("opt"), m);
    }
  } else if (al_truthy(optp)) {
    return cons(sym("opt"), cons(sym("or"), rs));
  } else {
    return cons(sym("or"), rs);
  }
}

/**
 * Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
 * otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
 * only marks the union nullable).
 */
export function xaNormOrMembers(ms: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return xaNormOrFin(reverse(head(acc)), tail(acc));
  } else if ((head(ms) === null)) {
    return xaNormOrMembers(tail(ms), stbl, isstypes, tpset, allow_alltp, cons(head(acc), true));
  } else {
    const c = xaNormTypeIn(head(ms), stbl, isstypes, tpset, allow_alltp);
    if (al_truthy(xaNormOrTrivialP(c))) {
      return 0n;
    } else {
      return xaNormOrMembers(tail(ms), stbl, isstypes, tpset, allow_alltp, xaNormOrAdd(c, acc));
    }
  }
}

/** Normalizes a closed union type expression's member list to one runtime descriptor. */
export function xaNormOrTypeIn(ms: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  return xaNormOrMembers(ms, stbl, isstypes, tpset, allow_alltp, cons(null, null));
}

/** Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars. */
export function xaNormTypeIn(typ: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  const resolved = (
    (stbl === null)
      ? true
      : xaNormTypeValidateLoop([cons(typ, null)], stbl, isstypes, tpset, allow_alltp)
  );
  if (((resolved === null) || (typ === null))) {
    return 0n;
  } else if ((al_equal(typ, 0n) || al_equal(typ, 1n))) {
    return typ;
  } else if ((!(xaVecnParse(typ) === null))) {
    const pr = xaVecnParse(typ);
    return xaVecnDesc(nth(0n, pr), xaVecnCheckLen(pr, typ));
  } else if (al_truthy(xaTypeIsUniqueP(typ))) {
    return xaTypeUniqueBase(typ);
  } else if (stringp(typ)) {
    if (al_equal(typ, "any")) {
      return 0n;
    } else if ((al_equal(typ, "i64") || al_equal(typ, "fixnum"))) {
      return 1n;
    } else if (al_equal(typ, "int")) {
      return "int";
    } else if ((al_equal(typ, "num") || al_equal(typ, "number"))) {
      return "num";
    } else {
      return typ;
    }
  } else if (symbolp(typ)) {
    const s = stringDowncase(al_str(typ));
    if ((((!(tpset === null)) && (!(xaSbHasP(s, tpset) === null))) ||
      (al_truthy(allow_alltp) && al_truthy(xaAllTparamsHasP(s, stbl, isstypes))))) {
      return 0n;
    } else if ((al_truthy(xaNumPrimNameP(s)) &&
      ((!(xaLookupTdeclInfo(s, stbl, isstypes) === null)) || al_truthy(xaTdeclAnyP(s, stbl))))) {
      return ("struct:" + s);
    } else {
      return xaNormSymType(s);
    }
  } else if ((pairp(typ) && symbolp(head(typ)))) {
    const hs = stringDowncase(al_str(head(typ)));
    const td = xaLookupTdeclInfo(hs, stbl, isstypes);
    if (((!(td === null)) && (nth(1n, td) > 0n))) {
      return ("struct:" + hs);
    } else if (al_equal(hs, "vec")) {
      return "vec";
    } else if (al_equal(hs, "list")) {
      return "list";
    } else if (al_equal(hs, "pvec")) {
      return "pvec";
    } else if (al_equal(hs, "map")) {
      return "map";
    } else if (al_equal(hs, "pair")) {
      return "pair";
    } else if (al_equal(hs, "values")) {
      return 0n;
    } else if (al_equal(hs, "fn")) {
      return "fn";
    } else if (al_equal(hs, "future")) {
      return "future";
    } else if (al_equal(hs, "pid")) {
      return "pid";
    } else if (al_equal(hs, "or")) {
      return xaNormOrTypeIn(tail(typ), stbl, isstypes, tpset, allow_alltp);
    } else if (al_equal(hs, "tuple")) {
      return ("tup:" + al_str(xaListLen(tail(typ))));
    } else if (al_equal(hs, "?")) {
      return xaNormOptTypeIn(nth(1n, typ), stbl, isstypes, tpset, allow_alltp);
    } else if ((al_equal(hs, "struct") && pairp(tail(typ)) && symbolp(nth(1n, typ)))) {
      return ("struct:" + stringDowncase(al_str(nth(1n, typ))));
    } else {
      return ("struct:" + hs);
    }
  } else {
    return 0n;
  }
}

/** Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`. */
export function xaNormSymType(s: unknown): unknown {
  if ((al_equal(s, "any") || al_equal(s, "t") || al_equal(s, "nil"))) {
    return 0n;
  } else if ((al_equal(s, "i64") || al_equal(s, "fixnum"))) {
    return 1n;
  } else if (al_equal(s, "int")) {
    return "int";
  } else if ((al_equal(s, "num") || al_equal(s, "number"))) {
    return "num";
  } else if ((al_equal(s, "f64") || al_equal(s, "float"))) {
    return "f64";
  } else if ((al_equal(s, "bool") || al_equal(s, "boolean"))) {
    return "bool";
  } else if ((al_equal(s, "str") || al_equal(s, "string"))) {
    return "str";
  } else if ((al_equal(s, "sym") || al_equal(s, "symbol"))) {
    return "sym";
  } else if (al_equal(s, "slice")) {
    return "slice";
  } else if (al_equal(s, "strbuf")) {
    return "strbuf";
  } else if ((al_equal(s, "f64-vec") ||
    al_equal(s, "i64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec"))) {
    return s;
  } else if ((al_equal(s, "vec") || al_equal(s, "vector"))) {
    return "vec";
  } else if (al_equal(s, "pvec")) {
    return "pvec";
  } else if (al_equal(s, "map")) {
    return "map";
  } else if (al_equal(s, "pid")) {
    return "pid";
  } else if (al_equal(s, "pair")) {
    return "pair";
  } else if (al_equal(s, "list")) {
    return "list";
  } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
    return "fn";
  } else if (al_equal(s, "future")) {
    return "future";
  } else {
    return ("struct:" + s);
  }
}

/** Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages. */
export function xaTypName(typ: unknown): unknown {
  if (al_equal(typ, 0n)) {
    return "any";
  } else if (al_equal(typ, 1n)) {
    return "i64";
  } else if (stringp(typ)) {
    return typ;
  } else if (pairp(typ)) {
    return xaTypDescName(typ);
  } else {
    return "any";
  }
}

/** Formats a compound runtime type descriptor (`(or m ...)`, `(opt . inner)`) for diagnostics. */
export function xaTypDescName(typ: unknown): unknown {
  if (al_eq(head(typ), sym("or"))) {
    return ("(or" + (xaTypNameJoin(tail(typ), "") + ")"));
  } else if (al_eq(head(typ), sym("opt"))) {
    return ("(? " + (xaTypName(tail(typ)) + ")"));
  } else {
    return "any";
  }
}

/** Appends space-separated displayable names of every union member onto `acc`. */
export function xaTypNameJoin(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaTypNameJoin(tail(xs), (acc + (" " + xaTypName(head(xs)))));
  }
}

/** Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`). */
export function xaTypIsStructP(tp: unknown): unknown {
  return (stringp(tp) && (al_bool((al_len(tp) >= 7n)) && al_equal(al_sub(tp, 0n, 7n), "struct:")));
}

/** Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`). */
export function xaTypIsOptP(tp: unknown): unknown {
  return (stringp(tp) && (al_bool((al_len(tp) >= 4n)) && al_equal(al_sub(tp, 0n, 4n), "opt:")));
}

/** Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`). */
export function xaTypOptInner(tp: unknown): unknown {
  const s = al_sub(tp, 4n, al_len(tp));
  if (al_equal(s, "i64")) {
    return 1n;
  } else {
    return s;
  }
}

/** Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`). */
export function xaTypIsTupP(tp: unknown): unknown {
  return (stringp(tp) && (al_bool((al_len(tp) >= 4n)) && al_equal(al_sub(tp, 0n, 4n), "tup:")));
}

/**
 * Coarse mono-pass compatibility between a length-indexed vector descriptor and another type code: a
 * length-indexed vector interoperates with its own unindexed kind (and `vec` with tuples/structs), while
 * precise length agreement is enforced by the generic checker.
 */
export function xaTypVecnCompatP(t1: unknown, t2: unknown): unknown {
  const k1 = xaTypVecnKind(t1);
  const k2 = xaTypVecnKind(t2);
  if (((!(k1 === null)) && (!(k2 === null)))) {
    return al_equal(k1, k2);
  } else if ((!(k1 === null))) {
    return (
      al_equal(t2, k1)
        ? true
        : (al_equal(k1, "vec") ? al_or(xaTypIsTupP(t2), () => xaTypIsStructP(t2)) : null)
    );
  } else {
    return (
      al_equal(t1, k2)
        ? true
        : (al_equal(k2, "vec") ? al_or(xaTypIsTupP(t1), () => xaTypIsStructP(t1)) : null)
    );
  }
}

/**
 * Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
 * hold one way only, so a `num` or `int` actual never satisfies a narrower `i64`/`f64` slot and only a
 * predicate refinement (`fixnump`, `integerp`, `f64p`) can recover the narrower type.
 */
export function xaTypNumWidenOkP(t1: unknown, t2: unknown): unknown {
  if (al_equal(t2, "num")) {
    return (al_equal(t1, 1n) || (al_equal(t1, "int") || (al_equal(t1, "f64") || al_equal(t1, "num"))));
  } else if (al_equal(t2, "int")) {
    return (al_equal(t1, 1n) || al_equal(t1, "int"));
  } else {
    return null;
  }
}

/** Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate. */
export function xaTypCompatCoreP(t1: unknown, t2: unknown): unknown {
  if ((al_equal(t1, 0n) || al_equal(t2, 0n))) {
    return true;
  } else if (al_equal(t1, t2)) {
    return true;
  } else if (al_truthy(xaTypNumWidenOkP(t1, t2))) {
    return true;
  } else if ((al_truthy(xaTypIsVecnP(t1)) || al_truthy(xaTypIsVecnP(t2)))) {
    return xaTypVecnCompatP(t1, t2);
  } else if ((al_truthy(xaTypIsStructP(t1)) && al_equal(t2, "vec"))) {
    return true;
  } else if ((al_truthy(xaTypIsTupP(t1)) && al_equal(t2, "vec"))) {
    return true;
  } else if ((al_equal(t1, "vec") && al_truthy(xaTypIsTupP(t2)))) {
    return true;
  } else {
    return (
      (al_equal(t1, "list") && al_equal(t2, "pair")) ||
      (al_equal(t1, "pair") && al_equal(t2, "list"))
    );
  }
}

/**
 * Tests whether `nil` inhabits some member of a mono union descriptor (`nil`, `bool`, `list`, or a
 * nullable `opt:` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
 */
export function xaTypNilOkSomeP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if ((al_equal(head(ms), "nil") ||
    al_equal(head(ms), "bool") ||
    al_equal(head(ms), "list") ||
    al_truthy(xaTypIsOptP(head(ms))) ||
    (pairp(head(ms)) && al_eq(head(head(ms)), sym("opt"))))) {
    return true;
  } else {
    return xaTypNilOkSomeP(tail(ms));
  }
}

/**
 * Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
 * types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
 * descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
 */
export function xaTypCompatP(t1: unknown, t2: unknown): unknown {
  if ((al_equal(t1, 0n) || al_equal(t2, 0n))) {
    return true;
  } else if ((al_equal(t1, "nil") && al_truthy(xaNormOrDescP(t2)))) {
    return xaTypNilOkSomeP(tail(t2));
  } else if (al_truthy(xaNormOrDescP(t2))) {
    return xaTypCompatIntoSomeP(tail(t2), t1);
  } else if (al_truthy(xaNormOrDescP(t1))) {
    return xaTypCompatSomeP(tail(t1), t2);
  } else if ((pairp(t2) && al_eq(head(t2), sym("opt")))) {
    return (al_equal(t1, "nil") ? true : xaTypCompatP(t1, tail(t2)));
  } else if ((pairp(t1) && al_eq(head(t1), sym("opt")))) {
    return xaTypCompatP(tail(t1), t2);
  } else if (al_equal(t1, "nil")) {
    return (
      al_equal(t2, "nil")
        ? true
        : (al_equal(t2, "bool") ? true : (al_equal(t2, "list") ? true : xaTypIsOptP(t2)))
    );
  } else if (al_equal(t2, "nil")) {
    return null;
  } else if (al_equal(t1, t2)) {
    return true;
  } else if ((al_truthy(xaTypIsOptP(t1)) || al_truthy(xaTypIsOptP(t2)))) {
    return xaTypCompatCoreP((al_truthy(xaTypIsOptP(t1)) ? xaTypOptInner(t1) : t1), (al_truthy(xaTypIsOptP(t2)) ? xaTypOptInner(t2) : t2));
  } else {
    return xaTypCompatCoreP(t1, t2);
  }
}

/**
 * Tests whether actual type `ta` is mono-compatible with some member of an expected union descriptor,
 * keeping the widening direction (`i64` flows into `(or int str)`, `int` does not flow into `(or i64 str)`).
 */
export function xaTypCompatIntoSomeP(ms: unknown, ta: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xaTypCompatP(ta, head(ms)))) {
    return true;
  } else {
    return xaTypCompatIntoSomeP(tail(ms), ta);
  }
}

/** Tests whether any member of a union descriptor is mono-compatible with `tk`. */
export function xaTypCompatSomeP(ms: unknown, tk: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xaTypCompatP(head(ms), tk))) {
    return true;
  } else {
    return xaTypCompatSomeP(tail(ms), tk);
  }
}

/** Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare. */
export function xaTypStructRec(sname: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  if ((tt === null)) {
    return null;
  } else {
    const st = head(tail(tt));
    if ((st === null)) {
      return null;
    } else {
      const hit = xaSbGetVal(sname, st);
      if ((!(hit === null))) {
        return hit;
      } else if (((al_len(sname) >= 7n) && al_equal(al_sub(sname, 0n, 7n), "struct:"))) {
        return null;
      } else {
        return xaSbGetVal(("struct:" + stringDowncase(sname)), st);
      }
    }
  }
}

/** Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`. */
export function xaTypDataRec(dname: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  if ((tt === null)) {
    return null;
  } else {
    const st = head(tail(tt));
    if ((st === null)) {
      return null;
    } else {
      const low = stringDowncase(dname);
      const key = (((al_len(low) >= 5n) && al_equal(al_sub(low, 0n, 5n), "data:")) ? low : (((al_len(low) >= 7n) && al_equal(al_sub(low, 0n, 7n), "struct:")) ? ("data:" + al_sub(low, 7n, al_len(low))) : ("data:" + low)));
      return xaSbGetVal(key, st);
    }
  }
}

/** Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records. */
export function xaTypStructNf(sname: unknown, mod: unknown): unknown {
  const rec = xaTypStructRec(sname, mod);
  if ((rec === null)) {
    return null;
  } else if ((head(rec) < 0n)) {
    return null;
  } else {
    return head(rec);
  }
}

/** Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout. */
export function xaTypAllF64FieldsLoop(ftypes: unknown, cnt: unknown): unknown {
  if ((ftypes === null)) {
    return (al_bool((cnt > 0n)) && al_bool((cnt <= 6n)));
  } else if (al_equal(head(ftypes), "f64")) {
    if ((cnt >= 6n)) {
      return null;
    } else {
      return xaTypAllF64FieldsLoop(tail(ftypes), (cnt + 1n));
    }
  } else {
    return null;
  }
}

/** Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields). */
export function xaTypAllF64FieldsP(ftypes: unknown): unknown {
  return xaTypAllF64FieldsLoop(ftypes, 0n);
}

/** Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed). */
export function xaTypStypesGenericP(sname: unknown, stypes: unknown): unknown {
  if (((stringp(sname) === null) || (stypes === null))) {
    return null;
  } else {
    const base = (
      ((al_len(sname) >= 7n) && al_equal(al_sub(sname, 0n, 7n), "struct:"))
        ? al_sub(sname, 7n, al_len(sname))
        : stringDowncase(sname)
    );
    const hit = xaSbGetVal((" ?typmeta:" + base), stypes);
    return (al_bool((!(hit === null))) && al_bool((head(hit) > 0n)));
  }
}

/** Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering. */
export function xaTypStructGenericP(sname: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  if ((tt === null)) {
    return null;
  } else {
    return xaTypStypesGenericP(sname, head(tail(tt)));
  }
}

/** Reports whether a non-generic struct uses the unboxed raw-f64 struct representation. */
export function xaTypStructAllF64P(st: unknown, mod: unknown): unknown {
  if (((stringp(st) === null) || al_truthy(xaTypStructGenericP(st, mod)))) {
    return null;
  } else {
    const rec = xaTypStructRec(st, mod);
    if ((rec === null)) {
      return null;
    } else if ((head(rec) < 0n)) {
      return null;
    } else {
      return xaTypAllF64FieldsP(tail(rec));
    }
  }
}

/** Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout. */
export function xaTypAllI64FieldsLoop(ftypes: unknown, cnt: unknown): unknown {
  if ((ftypes === null)) {
    return (al_bool((cnt > 0n)) && al_bool((cnt <= 6n)));
  } else if ((al_equal(head(ftypes), 1n) || al_equal(head(ftypes), "i64"))) {
    if ((cnt >= 6n)) {
      return null;
    } else {
      return xaTypAllI64FieldsLoop(tail(ftypes), (cnt + 1n));
    }
  } else {
    return null;
  }
}

/** Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields). */
export function xaTypAllI64FieldsP(ftypes: unknown): unknown {
  return xaTypAllI64FieldsLoop(ftypes, 0n);
}

/** Reports whether a non-generic struct uses the unboxed raw-i64 struct representation. */
export function xaTypStructAllI64P(st: unknown, mod: unknown): unknown {
  if (((stringp(st) === null) || al_truthy(xaTypStructGenericP(st, mod)))) {
    return null;
  } else {
    const rec = xaTypStructRec(st, mod);
    if ((rec === null)) {
      return null;
    } else if ((head(rec) < 0n)) {
      return null;
    } else {
      return xaTypAllI64FieldsP(tail(rec));
    }
  }
}

/** Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity. */
export function xaTypBuiltinRetFix(hname: unknown, argc: unknown): unknown {
  if (al_equal(argc, 0n)) {
    if (al_equal(hname, "ffi-null-ptr")) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 1n)) {
    if (al_truthy(xaStrIn(hname, "fx-", "string-length", "char-code", "length", "vec-len", "len", "map-len", "pvec-len", "slice-len", "f64-vec-len", "i64-vec-len", "f32-vec-len", "i32-vec-len", "u8-vec-len", "u8-vec-sum", "strbuf-len", "ffi-alloc-buf"))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 2n)) {
    if (al_truthy(xaStrIn(hname, "fx-", "fx+", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "byte", "bytes-skip-ws", "bytes-scan-atom", "slice-ref", "i32-vec-ref", "u8-vec-ref", "ffi-ptr-add", "ffi-read-i64", "ffi-read-u8"))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 3n)) {
    if (al_truthy(xaStrIn(hname, "string-find", "bytes-find-byte", "u8-vec-find", "ffi-write-bytes", "bytes-find-json-special", "bytes-skip-json-ws", "ffi-find-json-special", "ffi-skip-json-ws", "sys-fd-read-ptr", "sys-fd-read-exact-ptr", "sys-fd-write-ptr", "ffi-memcpy", "ffi-memset", "ffi-write-f64-vec", "ffi-write-i64-vec"))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 4n)) {
    if (al_truthy(xaStrIn(hname, "bytes-find-byte-in", "sys-fd-write-bytes"))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if ((al_equal(argc, 5n) &&
    al_truthy(xaStrIn(hname, "ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to")))) {
    return 1n;
  } else if ((al_equal(argc, 6n) && al_equal(hname, "ffi-scan-copy-json-str"))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity. */
export function xaTypBuiltinRetBool(hname: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 3n) && al_truthy(xaStrIn(hname, "bytes-span-eq", "ffi-span-eq")))) {
    return "bool";
  } else if (al_equal(argc, 1n)) {
    if (al_truthy(xaStrIn(hname, "null", "not", "pairp", "numberp", "integerp", "fixnump", "stringp", "symbolp", "vecp", "pvecp", "mapp", "pidp", "slicep", "f64p", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "strbufp", "functionp", "futurep", "unix-close", "ffi-ptr-null?", "shm-ring-close"))) {
      return "bool";
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 2n)) {
    if (al_truthy(xaStrIn(hname, "eq", "equal", "map-has", "has", "slice-eq", "unix-write", "fx<", "fx>", "fx<=", "fx>=", "fx=", "f64<", "f64>", "f64=", "<", ">", "<=", ">=", "="))) {
      return "bool";
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Builtin gradual-type return table partition for string (`"str"`) primitives by arity. */
export function xaTypBuiltinRetStr(hname: unknown, argc: unknown): unknown {
  if (al_truthy(xaStrIn(hname, "string-append", "cat"))) {
    return "str";
  } else if (al_equal(argc, 1n)) {
    if (al_truthy(xaStrIn(hname, "string-downcase", "number-to-string", "sha256", "symbol-to-string", "slice-to-string", "f64->str", "bytes-concat", "str", "mmap-file", "strbuf-to-str"))) {
      return "str";
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 2n)) {
    if (al_truthy(xaStrIn(hname, "hmac-sha256", "string-ref", "ffi-read-str"))) {
      return "str";
    } else {
      return 0n;
    }
  } else if (al_equal(argc, 3n)) {
    if (al_truthy(xaStrIn(hname, "substring", "sub"))) {
      return "str";
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops. */
export function xaTypBuiltinRet(hname: unknown, argc: unknown): unknown {
  const fx = xaTypBuiltinRetFix(hname, argc);
  if ((!(al_equal(fx, 0n)))) {
    return fx;
  } else {
    const bl = xaTypBuiltinRetBool(hname, argc);
    if ((!(al_equal(bl, 0n)))) {
      return bl;
    } else {
      const sr = xaTypBuiltinRetStr(hname, argc);
      if ((!(al_equal(sr, 0n)))) {
        return sr;
      } else if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hname, "strbuf-new", "strbuf-clear!"))) ||
        al_truthy(xaStrbufUpdateP(hname, argc)))) {
        return "strbuf";
      } else if (((al_equal(argc, 1n) &&
          al_truthy(xaStrIn(hname, "f64", "f64sqrt", "f64-vec-sum", "f32-vec-sum"))) ||
        (al_equal(argc, 2n) &&
          al_truthy(xaStrIn(hname, "f64+", "f64-", "f64*", "f64/", "f64-vec-ref", "f64-vec-dot", "f32-vec-ref", "f32-vec-dot", "ffi-read-f64"))) ||
        (al_equal(argc, 3n) && al_equal(hname, "ffi-f64-dot-ptr")))) {
        return "f64";
      } else if (((al_equal(argc, 1n) && al_equal(hname, "f64-vec-from-list")) ||
        (al_equal(argc, 2n) && al_truthy(xaStrIn(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) ||
        (al_equal(argc, 2n) && al_equal(hname, "ffi-read-f64-vec")) ||
        (al_equal(argc, 3n) &&
          al_truthy(xaStrIn(hname, "f64-vec-axpy", "f64-vec-set", "ffi-read-f64-vec-into!"))))) {
        return "f64-vec";
      } else if (((al_equal(argc, 1n) && al_equal(hname, "f32-vec-from-list")) ||
        (al_equal(argc, 2n) &&
          al_truthy(xaStrIn(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale"))) ||
        (al_equal(argc, 3n) && al_equal(hname, "f32-vec-set")))) {
        return "f32-vec";
      } else if (((al_equal(argc, 2n) && al_equal(hname, "i64-vec-make")) ||
        (al_equal(argc, 1n) && al_equal(hname, "i64-vec-from-list")) ||
        (al_equal(argc, 2n) && al_equal(hname, "ffi-read-i64-vec")) ||
        (al_equal(argc, 3n) && al_equal(hname, "i64-vec-set")))) {
        return "i64-vec";
      } else if (((al_equal(argc, 1n) && al_equal(hname, "i32-vec-from-list")) ||
        (al_equal(argc, 2n) && al_truthy(xaStrIn(hname, "i32-vec-make", "i32-vec-add"))) ||
        (al_equal(argc, 3n) && al_equal(hname, "i32-vec-set")))) {
        return "i32-vec";
      } else if (((al_equal(argc, 1n) && al_equal(hname, "u8-vec-from-list")) ||
        (al_equal(argc, 2n) &&
          al_truthy(xaStrIn(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"))) ||
        (al_equal(argc, 3n) && al_equal(hname, "u8-vec-set")))) {
        return "u8-vec";
      } else if ((al_equal(argc, 2n) && al_equal(hname, "ffi-read-cstr"))) {
        return "opt:str";
      } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hname, "string-to-symbol", "slice-to-symbol", "sym")))) {
        return "sym";
      } else if ((al_equal(argc, 3n) && al_equal(hname, "slice"))) {
        return "slice";
      } else if (((al_equal(argc, 0n) && al_equal(hname, "make-map")) ||
        (al_equal(argc, 1n) && al_equal(hname, "map-from-pairs")) ||
        (al_equal(argc, 2n) && al_truthy(xaStrIn(hname, "map-del", "del", "map-merge"))) ||
        (al_equal(argc, 3n) && al_equal(hname, "map-put")))) {
        return "map";
      } else if (((al_equal(argc, 0n) && al_equal(hname, "pvec-empty")) ||
        (al_equal(argc, 2n) && al_equal(hname, "pvec-push")) ||
        (al_equal(argc, 3n) && al_equal(hname, "pvec-set")))) {
        return "pvec";
      } else if ((al_truthy(xaStrIn(hname, "vec", "__xa_par_vec", "xa-jit-sandbox", "xa-jit-sandbox-stats", "xa-jit-sandbox-isolated")) ||
        (al_equal(argc, 1n) && al_equal(hname, "try-parse-lisp")) ||
        (al_equal(argc, 2n) && al_equal(hname, "pmap-vec")) ||
        (al_equal(argc, 1n) && al_equal(hname, "__xa_par_run")) ||
        (al_equal(argc, 3n) && al_equal(hname, "vec-set")))) {
        return "vec";
      } else if (((al_equal(argc, 0n) && al_equal(hname, "self")) ||
        (al_equal(argc, 2n) && al_truthy(xaStrIn(hname, "spawn", "make-pid"))))) {
        return "pid";
      } else {
        return 0n;
      }
    }
  }
}

/**
 * Scans a string slice for any ASCII uppercase byte (`A`–`Z`) so frontend and macro scanners can skip
 * `string-downcase` on already-lowercase identifiers.
 */
export function xaStrHasUpperP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (((c >= 65n) && (c <= 90n))) {
      return true;
    } else {
      return xaStrHasUpperP(s, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Records any `__xm_`, `__pl_`, or `__th_` symbol (case-insensitively) into the used-name AVL set so
 * macro gensyms never collide with user identifiers.
 */
export function xaMacUsedSym(item: unknown, names: unknown): unknown {
  const raw = al_str(item);
  const n = al_len(raw);
  if (((n >= 5n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n) && (al_at(raw, 4n) === 95n))) {
    const name = stringDowncase(raw);
    const pfx = al_sub(name, 0n, 5n);
    if ((al_equal(pfx, "__xm_") || al_equal(pfx, "__pl_") || al_equal(pfx, "__th_"))) {
      return xaAvlPut(name, true, names);
    } else {
      return names;
    }
  } else {
    return names;
  }
}

/** Inner list-walking step of `xa-mac-used-names` that checks the 5-char `__*_` prefix inline before calling `xa-mac-used-sym`. */
export function xaMacUsedList(xs: unknown, rest: unknown, names: unknown): unknown {
  if (pairp(xs)) {
    const hd = head(xs);
    const tl = tail(xs);
    if (symbolp(hd)) {
      const raw = al_str(hd);
      if (((al_len(raw) >= 5n) &&
        (al_at(raw, 0n) === 95n) &&
        (al_at(raw, 1n) === 95n) &&
        (al_at(raw, 4n) === 95n))) {
        return xaMacUsedList(tl, rest, xaMacUsedSym(hd, names));
      } else {
        return xaMacUsedList(tl, rest, names);
      }
    } else if (pairp(hd)) {
      return xaMacUsedList(tl, cons(hd, rest), names);
    } else {
      return xaMacUsedList(tl, rest, names);
    }
  } else if (symbolp(xs)) {
    const raw = al_str(xs);
    if (((al_len(raw) >= 5n) &&
      (al_at(raw, 0n) === 95n) &&
      (al_at(raw, 1n) === 95n) &&
      (al_at(raw, 4n) === 95n))) {
      return xaMacUsedNames(rest, xaMacUsedSym(xs, names));
    } else {
      return xaMacUsedNames(rest, names);
    }
  } else {
    return xaMacUsedNames(rest, names);
  }
}

/** Explicit-stack scan recording existing `__xm_`/`__pl_`/`__th_` user symbols so macro gensyms never collide. */
export function xaMacUsedNames(stk: unknown, names: unknown): unknown {
  if ((stk === null)) {
    return names;
  } else {
    const item = head(stk);
    const rest = tail(stk);
    if (pairp(item)) {
      return xaMacUsedList(item, rest, names);
    } else if (symbolp(item)) {
      const raw = al_str(item);
      if (((al_len(raw) >= 5n) &&
        (al_at(raw, 0n) === 95n) &&
        (al_at(raw, 1n) === 95n) &&
        (al_at(raw, 4n) === 95n))) {
        return xaMacUsedNames(rest, xaMacUsedSym(item, names));
      } else {
        return xaMacUsedNames(rest, names);
      }
    } else {
      return xaMacUsedNames(rest, names);
    }
  }
}

/** Generates a hygienic macro symbol with the requested prefix, realizing a lazy used-name set on first gensym. */
export function xaMacGensymPfx(pfx: unknown, gid: unknown): unknown {
  const u0 = tail(gid);
  const used = ((pairp(u0) && al_eq(head(u0), sym("lazy"))) ? xaMacUsedNames(tail(u0), null) : u0);
  const name = (pfx + al_str(head(gid)));
  const next = cons((head(gid) + 1n), used);
  if (al_truthy(xaAvlGet(name, used))) {
    return xaMacGensymPfx(pfx, next);
  } else {
    return cons(stringToSymbol(name), next);
  }
}

/** Generates a fresh `__xm_<n>` hygienic macro temporary symbol. */
export function xaMacGensym(gid: unknown): unknown {
  return xaMacGensymPfx("__xm_", gid);
}

/** Checks whether a `let`/`let*` binding list contains any typed `((x T) init)` binder needing desugaring. */
export function xaMacBndsTypedP(bnds: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return null;
  } else if ((pairp(head(bnds)) && pairp(head(head(bnds))))) {
    return true;
  } else {
    return xaMacBndsTypedP(tail(bnds));
  }
}

/** Extracts the variable symbol from a plain `(x init)` or typed `((x T) init)` binding entry. */
export function xaMacBndVar(b: unknown): unknown {
  const v = head(b);
  if (pairp(v)) {
    return head(v);
  } else {
    return v;
  }
}

/** Tests even list length to recognize `(map k1 v1 ...)` map-literal sugar. */
export function xaMacEvenLenP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else if ((pairp(tail(xs)) === null)) {
    return null;
  } else {
    return xaMacEvenLenP(tail(tail(xs)));
  }
}

/** Reverses elements of `xs` onto `acc`, tolerating improper dotted tails without crashing. */
export function xaRevPrependSafe(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaRevPrependSafe(tail(xs), cons(head(xs), acc));
  } else {
    return cons(xs, acc);
  }
}

/** Desugars alternating key/value pairs from `(map ...)` into nested `(map-put ...)` calls. */
export function xaMacBuildMapPut(kvs: unknown, acc: unknown): unknown {
  if (((kvs === null) || (tail(kvs) === null))) {
    return acc;
  } else {
    return xaMacBuildMapPut(tail(tail(kvs)), [sym("map-put"), acc, head(kvs), head(tail(kvs))]);
  }
}

/**
 * Case-normalized fallback for `xa-mac-has-match-loop` that detects macro-expandable forms on mixed-case
 * or `_`-prefixed heads and resumes the worklist scan.
 */
export function xaMacHasMatchStr(hn: unknown, args: unknown, rem: unknown): unknown {
  if ((al_equal(hn, "match") ||
    al_equal(hn, "bind") ||
    al_equal(hn, "recv-match") ||
    al_equal(hn, "par-let") ||
    al_equal(hn, "future") ||
    al_equal(hn, "->>") ||
    al_equal(hn, "quasiquote") ||
    al_equal(hn, "unquote") ||
    al_equal(hn, "unquote-splicing"))) {
    return true;
  } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return xaMacHasMatchLoop(rem);
  } else if ((al_equal(hn, "map") && al_truthy(xaMacEvenLenP(args)))) {
    return true;
  } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
    if ((pairp(args) === null)) {
      return xaMacHasMatchLoop(rem);
    } else if (al_truthy(xaMacBndsTypedP(head(args)))) {
      return true;
    } else {
      return xaMacHasMatchLoop(xaRevPrependSafe(tail(args), xaPushMcRhssSafe(head(args), rem)));
    }
  } else if (al_equal(hn, "mv-let")) {
    if ((pairp(args) === null)) {
      return xaMacHasMatchLoop(rem);
    } else {
      return xaMacHasMatchLoop(xaRevPrependSafe(tail(args), rem));
    }
  } else if (al_equal(hn, "lambda")) {
    if ((pairp(args) === null)) {
      return xaMacHasMatchLoop(rem);
    } else {
      return xaMacHasMatchLoop(xaRevPrependSafe(nth(4n, xaParseLambdaHdr(args)), rem));
    }
  } else if (al_equal(hn, "case")) {
    if ((pairp(args) === null)) {
      return xaMacHasMatchLoop(rem);
    } else {
      return xaMacHasMatchLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)));
    }
  } else if (al_equal(hn, "cond")) {
    return xaMacHasMatchLoop(xaLeafCondPush(args, rem));
  } else if (al_equal(hn, "__xa_setq")) {
    if ((pairp(args) && pairp(tail(args)))) {
      return xaMacHasMatchLoop(cons(nth(1n, args), rem));
    } else {
      return xaMacHasMatchLoop(rem);
    }
  } else {
    return xaMacHasMatchLoop(xaRevPrependSafe(args, rem));
  }
}

/** Fast-path scan detecting whether an AST contains sugar forms (`match`, `bind`, `->>`, quasiquote, typed `let`, etc.). */
export function xaMacHasMatchLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaMacHasMatchLoop(rem);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaMacHasMatchLoop(xaRevPrependSafe(expr, rem));
      } else {
        switch (hd) {
          case sym("match"):
          case sym("bind"):
          case sym("recv-match"):
          case sym("par-let"):
          case sym("future"):
          case sym("->>"):
          case sym("quasiquote"):
          case sym("unquote"):
          case sym("unquote-splicing"):
          {
            return true;
          }
          case sym("quote"):
          {
            return xaMacHasMatchLoop(rem);
          }
          case sym("map"):
          {
            if (al_truthy(xaMacEvenLenP(args))) {
              return true;
            } else {
              return xaMacHasMatchLoop(xaRevPrependSafe(args, rem));
            }
          }
          case sym("let"):
          case sym("let*"):
          {
            if ((pairp(args) === null)) {
              return xaMacHasMatchLoop(rem);
            } else if (al_truthy(xaMacBndsTypedP(head(args)))) {
              return true;
            } else {
              return xaMacHasMatchLoop(xaRevPrependSafe(tail(args), xaPushMcRhssSafe(head(args), rem)));
            }
          }
          case sym("mv-let"):
          {
            if ((pairp(args) === null)) {
              return xaMacHasMatchLoop(rem);
            } else {
              return xaMacHasMatchLoop(xaRevPrependSafe(tail(args), rem));
            }
          }
          case sym("lambda"):
          {
            if ((pairp(args) === null)) {
              return xaMacHasMatchLoop(rem);
            } else {
              return xaMacHasMatchLoop(xaRevPrependSafe(nth(4n, xaParseLambdaHdr(args)), rem));
            }
          }
          case sym("case"):
          {
            if ((pairp(args) === null)) {
              return xaMacHasMatchLoop(rem);
            } else {
              return xaMacHasMatchLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)));
            }
          }
          case sym("cond"):
          {
            return xaMacHasMatchLoop(xaLeafCondPush(args, rem));
          }
          default:
          {
            const raw = al_str(hd);
            const n = al_len(raw);
            if (((n < 3n) || (n > 16n))) {
              return xaMacHasMatchLoop(xaRevPrependSafe(args, rem));
            } else {
              switch (al_at(raw, 0n)) {
                case 95n:
                case 66n:
                case 67n:
                case 70n:
                case 76n:
                case 77n:
                case 80n:
                case 81n:
                case 82n:
                case 85n:
                {
                  return xaMacHasMatchStr(stringDowncase(raw), args, rem);
                }
                case 98n:
                case 99n:
                case 102n:
                case 108n:
                case 109n:
                case 112n:
                case 113n:
                case 114n:
                case 117n:
                {
                  if (al_truthy(xaStrHasUpperP(raw, 1n, n))) {
                    return xaMacHasMatchStr(stringDowncase(raw), args, rem);
                  } else {
                    return xaMacHasMatchLoop(xaRevPrependSafe(args, rem));
                  }
                }
                default:
                {
                  return xaMacHasMatchLoop(xaRevPrependSafe(args, rem));
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Checks whether a `defun` signature tail begins with `-> <ret-type>` followed by body forms. */
export function xaDefunHasRetP(rest: unknown): unknown {
  return (
    pairp(rest) &&
    (
      symbolp(head(rest)) &&
      (al_equal(al_str(head(rest)), "->") && (pairp(tail(rest)) && pairp(tail(tail(rest)))))
    )
  );
}

/** Parses a `lambda` argument tail `(params [-> RetType] body...)` into `(rawps pnames hasret rawret body)`. */
export function xaParseLambdaHdr(args: unknown): unknown {
  if ((pairp(args) === null)) {
    return [null, null, null, null, null];
  } else {
    const rawps = head(args);
    const pnames = xaPureParamNames(rawps, null);
    const rest = tail(args);
    const hasret = xaDefunHasRetP(rest);
    const rawret = (al_truthy(hasret) ? nth(1n, rest) : null);
    const body = (al_truthy(hasret) ? tail(tail(rest)) : rest);
    return [rawps, pnames, hasret, rawret, body];
  }
}

/** Tests whether a datum is a `!`-prefixed annotation symbol (capability or uniqueness). */
export function xaSymBangP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = al_str(x);
        return (al_bool((al_len(s) > 0n)) && al_equal(al_at(s, 0n), 33n));
      })()
      : null
  );
}

/** Separates an optional `!cap` or `(!c1 !c2)` capability annotation from a `defun` body. */
export function xaDefunSplitCap(rest: unknown): unknown {
  if ((pairp(rest) && pairp(tail(rest)))) {
    const c0 = head(rest);
    if (al_truthy(xaSymBangP(c0))) {
      return [true, c0, tail(rest)];
    } else if ((pairp(c0) && al_truthy(xaSymBangP(head(c0))))) {
      return [true, c0, tail(rest)];
    } else {
      return [null, null, rest];
    }
  } else {
    return [null, null, rest];
  }
}

/** Parses a `defun` tail after its parameter list into `(has-ret raw-ret has-cap raw-cap body)`. */
export function xaSplitDefunSig(rest: unknown): unknown {
  const hasret = xaDefunHasRetP(rest);
  const rawret = (al_truthy(hasret) ? nth(1n, rest) : null);
  const afterret = (al_truthy(hasret) ? tail(tail(rest)) : rest);
  const cr = xaDefunSplitCap(afterret);
  return [hasret, rawret, head(cr), nth(1n, cr), nth(2n, cr)];
}

/**
 * Names a refinement predicate head (`(= result 1)`, `(and ...)`): the vocabulary that tells a refinement
 * apart from a nested type argument in a 2-element return spec.
 */
export function xaRetPredHeadSymP(hd: unknown): unknown {
  return (
    symbolp(hd)
      ? (
        (!(hd === null))
          ? xaStrIn(stringDowncase(al_str(hd)), "=", "<", ">", "<=", ">=", "fx=", "fx<", "fx>", "fx<=", "fx>=", "f64=", "f64<", "f64>", "and", "or", "not", "eq", "equal", "null", "pairp", "vecp", "pvecp", "mapp", "numberp", "stringp", "symbolp", "futurep")
          : null
      )
      : null
  );
}

/**
 * Tests whether `hd` names a declared parameterized user type (a generic struct, ADT, or type alias) in the
 * caller's declaration context `ctx`: `(tbl stbl isstypes)` for the scanner's type table, `(env env)` for
 * module and template rewriting, `(ta sdmap tamap)` for the alias pass, or `nil` (no user types known).
 * The reader folds symbol case, so only the declarations can tell `(Box i64)` from a predicate call.
 */
export function xaRetUserTypeHeadP(hd: unknown, ctx: unknown): unknown {
  if (((ctx === null) || (hd === null) || (symbolp(hd) === null))) {
    return null;
  } else {
    const nm = stringDowncase(al_str(hd));
    const k = head(ctx);
    if (al_eq(k, sym("tbl"))) {
      const td = xaLookupTdeclInfo(nm, nth(1n, ctx), nth(2n, ctx));
      return (al_bool((!(td === null))) && (numberp(nth(1n, td)) && al_bool((nth(1n, td) > 0n))));
    } else if (al_eq(k, sym("env"))) {
      const ar = xaModTypeArity(hd, nth(1n, ctx));
      return (numberp(ar) && al_bool((ar > 0n)));
    } else if (al_eq(k, sym("ta"))) {
      const sh = xaAvlGet(nm, nth(1n, ctx));
      const ah = xaAvlGet(nm, nth(2n, ctx));
      return (
        (al_bool((!(sh === null))) && (numberp(tail(sh)) && al_bool((tail(sh) > 0n)))) ||
        (
          al_bool((!(ah === null))) &&
          (pairp(tail(ah)) && (numberp(nth(0n, tail(ah))) && al_bool((nth(0n, tail(ah)) > 0n))))
        )
      );
    } else {
      return null;
    }
  }
}

/** Recognizes the shape of a closed union form `(or T1 T2 ...)`: a proper list with at least two arguments. */
export function xaRetOrUnionShapeP(p0: unknown): unknown {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
          ? (
            (!(head(p0) === null))
              ? (
                al_equal(stringDowncase(al_str(head(p0))), "or")
                  ? (al_truthy(xaProperListP(p0)) ? al_bool((xaListLen(tail(p0)) >= 2n)) : null)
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
 * Explicit-stack check that every pending `(or ...)` argument reads as a type rather than as a predicate call: a bare
 * symbol (`i64`), the nullable `nil` member, a builtin container application, an application of a user type declared
 * in `ctx` (see `xa-ret-user-type-head-p`), or a nested closed union, whose own arguments are pushed in turn.
 */
export function xaRetOrTypeArgsLoop(stk: unknown, ctx: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const a = head(stk);
    const rem = tail(stk);
    if (((a === null) || symbolp(a))) {
      return xaRetOrTypeArgsLoop(rem, ctx);
    } else if ((pairp(a) === null)) {
      return null;
    } else if ((symbolp(head(a)) === null)) {
      return null;
    } else if (al_truthy(xaRetOrUnionShapeP(a))) {
      return xaRetOrTypeArgsLoop(xaRevPrependSafe(tail(a), rem), ctx);
    } else if (al_truthy(xaRetPredHeadSymP(head(a)))) {
      return null;
    } else if ((al_truthy(xaRetUserTypeHeadP(head(a), ctx)) ||
      al_truthy(xaStrIn(stringDowncase(al_str(head(a))), "list", "vec", "pvec", "!vec", "map", "!map", "pair", "tuple", "fn", "?", "pid", "future", "slice", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "!i64-vec", "!f64-vec", "!f32-vec", "!i32-vec", "!u8-vec")))) {
      return xaRetOrTypeArgsLoop(rem, ctx);
    } else {
      return null;
    }
  }
}

/**
 * Recognizes a closed union TYPE argument `(or T1 T2 ...)` (nested unions and `nil` members included), so the `or`
 * refinement head never swallows the element type of `-> (<container> (or ...))`.
 */
export function xaRetOrTypeUnionP(p0: unknown, ctx: unknown): unknown {
  return (al_truthy(xaRetOrUnionShapeP(p0)) ? xaRetOrTypeArgsLoop(tail(p0), ctx) : null);
}

/**
 * Tests whether a 2-element return spec's second item starts with a known refinement predicate head,
 * distinguishing `(list (= x 999))` refinements from nested type arguments like `(list (or i64 str))` and
 * `(list (or (Box i64) str))` (whose user type `ctx` declares; see `xa-ret-user-type-head-p`).
 */
export function xaRetPredHeadCtxP(p0: unknown, ctx: unknown): unknown {
  return (
    pairp(p0)
      ? (al_truthy(xaRetPredHeadSymP(head(p0))) ? al_bool((xaRetOrTypeUnionP(p0, ctx) === null)) : null)
      : null
  );
}

/** Context-free `xa-ret-pred-head-ctx-p`, for callers that know no user type declarations. */
export function xaRetPredHeadP(p0: unknown): unknown {
  return xaRetPredHeadCtxP(p0, null);
}

/** Splits a return refinement `(T (pred result ...))` under optional local `tpset` while leaving generic return types intact. */
export function xaSplitRetRefinementTp(rawret: unknown, stbl: unknown, isstypes: unknown, tpset: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const resIsTp = (al_bool((!(tpset === null))) && al_bool((!(xaSbHasP("result", tpset) === null))));
    const mentRes = ((resIsTp === null) ? xaRetMentionsResultP(p0) : null);
    if ((pairp(p0) === null)) {
      return cons(rawret, null);
    } else if (symbolp(t0)) {
      const ts = stringDowncase(al_str(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "struct") ||
        al_equal(ts, "?") ||
        al_equal(ts, "tuple"))) {
        return cons(rawret, null);
      } else {
        const td = xaLookupTdeclInfo(ts, stbl, isstypes);
        if (((!(td === null)) && (nth(1n, td) > 0n))) {
          if ((al_equal(nth(1n, td), 1n) &&
            (mentRes === null) &&
            al_truthy(xaIsTypeExprLoop([cons(p0, true)], stbl, isstypes, tpset, true, true)))) {
            return cons(rawret, null);
          } else if (al_truthy(mentRes)) {
            return cons(t0, p0);
          } else {
            return cons(rawret, null);
          }
        } else if ((al_equal(ts, "list") ||
          al_equal(ts, "vec") ||
          al_equal(ts, "pvec") ||
          al_equal(ts, "!vec") ||
          al_equal(ts, "future") ||
          al_equal(ts, "pid"))) {
          if ((al_truthy(mentRes) || al_truthy(xaRetPredHeadCtxP(p0, [sym("tbl"), stbl, isstypes])))) {
            return cons(t0, p0);
          } else {
            return cons(rawret, null);
          }
        } else {
          return cons(t0, p0);
        }
      }
    } else {
      return cons(t0, p0);
    }
  } else {
    return cons(rawret, null);
  }
}

/** Splits a return refinement `(T (pred result ...))` while leaving generic return types like `(list T)` intact. */
export function xaSplitRetRefinementIn(rawret: unknown, stbl: unknown, isstypes: unknown): unknown {
  return xaSplitRetRefinementTp(rawret, stbl, isstypes, null);
}

/**
 * Whitelist of valid capability annotation names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
 * `jit`, `try`, `dyn`, `ffi`).
 */
export function xaCapNameValidP(low: unknown): unknown {
  return (
    al_equal(low, "io") ||
    (
      al_equal(low, "fs-ro") ||
      (
        al_equal(low, "fs-rw") ||
        (
          al_equal(low, "fs") ||
          (
            al_equal(low, "net") ||
            (
              al_equal(low, "exec") ||
              (
                al_equal(low, "actors") ||
                (
                  al_equal(low, "jit") ||
                  (al_equal(low, "try") || (al_equal(low, "dyn") || al_equal(low, "ffi")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Formats a list of capability symbols into `(!c1 !c2)` syntax for diagnostics and metadata. */
export function xaFmtCapListLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return (acc + ")");
  } else {
    const sep = (al_equal(al_len(acc), 1n) ? "" : " ");
    return xaFmtCapListLoop(tail(xs), (acc + (sep + al_str(head(xs)))));
  }
}

/** Validates one `!cap` or declared `!e` effect variable annotation against `effset`, returning `('cap . low)` or `('evar . low)`. */
export function xaParseOneCapIn(sym_2: unknown, effset: unknown): unknown {
  if ((symbolp(sym_2) === null)) {
    throw new Error(("Unknown capability annotation: " + al_str(sym_2)));
  } else {
    const raw = al_str(sym_2);
    if (((al_len(raw) < 2n) || (!(al_equal(al_at(raw, 0n), 33n))))) {
      throw new Error(("Unknown capability annotation: " + raw));
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        throw new Error("Capability error: functions are pure by default; !pure is removed");
      } else if (al_truthy(xaCapNameValidP(low))) {
        return cons(sym("cap"), low);
      } else if (((!(effset === null)) && al_truthy(xaSbHasP(low, effset)))) {
        return cons(sym("evar"), low);
      } else {
        throw new Error(("Unknown capability annotation: " + raw));
      }
    }
  }
}

/** Validates a list of `!cap`/`!e` capability annotations against `effset`, partitioning them into `(caps evars)`. */
export function xaParseCapListIn(xs: unknown, effset: unknown, caps: unknown, evs: unknown): unknown {
  if ((xs === null)) {
    return [reverse(caps), reverse(evs)];
  } else if ((pairp(xs) === null)) {
    throw new Error("Unknown capability annotation: invalid capability list");
  } else {
    const pr = xaParseOneCapIn(head(xs), effset);
    if (al_eq(head(pr), sym("evar"))) {
      return xaParseCapListIn(tail(xs), effset, caps, cons(tail(pr), evs));
    } else {
      return xaParseCapListIn(tail(xs), effset, cons(tail(pr), caps), evs);
    }
  }
}

/** Parses a `defun` capability annotation allowing declared effect variables in `effset`, returning `(list (cons caps rawstr) evars)`. */
export function xaParseFnCapSpecIn(c0: unknown, effset: unknown): unknown {
  if (symbolp(c0)) {
    const pr = xaParseOneCapIn(c0, effset);
    if (al_eq(head(pr), sym("evar"))) {
      return [cons(null, al_str(c0)), [tail(pr)]];
    } else {
      return [cons([tail(pr)], al_str(c0)), null];
    }
  } else if (pairp(c0)) {
    const res = xaParseCapListIn(c0, effset, null, null);
    const caps = nth(0n, res);
    const evs = nth(1n, res);
    if (((caps === null) && (evs === null))) {
      throw new Error("Unknown capability annotation: empty capability list");
    } else {
      return [cons(caps, xaFmtCapListLoop(c0, "(")), evs];
    }
  } else {
    throw new Error("Unknown capability annotation: invalid capability spec");
  }
}

/** Peels leading `requires`, `ensures`, and `decreases` contract clauses off a function body. */
export function xaSplitDefunContracts(body: unknown, reqs: unknown, enss: unknown, decs: unknown): unknown {
  if ((pairp(body) && pairp(tail(body)))) {
    const form = head(body);
    if ((pairp(form) && symbolp(head(form)))) {
      const hn = stringDowncase(al_str(head(form)));
      if (al_equal(hn, "requires")) {
        return xaSplitDefunContracts(tail(body), xaAppendFast(reqs, tail(form)), enss, decs);
      } else if (al_equal(hn, "ensures")) {
        return xaSplitDefunContracts(tail(body), reqs, xaAppendFast(enss, tail(form)), decs);
      } else if (al_equal(hn, "decreases")) {
        return xaSplitDefunContracts(tail(body), reqs, enss, xaAppendFast(decs, tail(form)));
      } else {
        return [reqs, enss, decs, body];
      }
    } else {
      return [reqs, enss, decs, body];
    }
  } else {
    return [reqs, enss, decs, body];
  }
}

/** Wraps a return expression in runtime `ensures` checks triggering `__xa_contract_fail` on failure. */
export function xaWrapEnsuresLoop(revs: unknown, fname: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return acc;
  } else {
    const msg = ("Contract violation: ensures in " + fname);
    const nacc = [sym("if"), head(revs), acc, [sym("__xa_contract_fail"), msg]];
    return xaWrapEnsuresLoop(tail(revs), fname, nacc);
  }
}

/** Wraps a function body in runtime `requires` precondition checks triggering `__xa_contract_fail`. */
export function xaWrapRequiresLoop(revs: unknown, fname: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return acc;
  } else {
    const msg = ("Contract violation: requires in " + fname);
    const nacc = [sym("if"), head(revs), acc, [sym("__xa_contract_fail"), msg]];
    return xaWrapRequiresLoop(tail(revs), fname, nacc);
  }
}

/** Wraps a function body in runtime non-negativity checks for `decreases` termination measures. */
export function xaWrapDecreasesLoop(revs: unknown, fname: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return acc;
  } else {
    const msg = ("Contract violation: decreases < 0 in " + fname);
    const nacc = [
      sym("if"),
      [sym("__xa_contract_nonnegative"), head(revs), 0n],
      acc,
      [sym("__xa_contract_fail"), msg]
    ];
    return xaWrapDecreasesLoop(tail(revs), fname, nacc);
  }
}

/** Generates `(result __xa_cr1 ... __xa_cr<N-1>)` binder names for multi-value `ensures` contract checks. */
export function xaContractResultNames(n: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    return xaContractResultNames(n, al_wrap((idx + 1n)), cons(((idx === 0n) ? sym("result") : stringToSymbol(("__xa_cr" + al_str(idx)))), acc));
  }
}

/**
 * Emits a persistent vector update through the builtin closure, never the FBIP updater.
 * The predicate and nonempty guard make the same-element update total on valid input.
 */
export function xaCcCopyVec(v: unknown, base: unknown): unknown {
  const pred = stringToSymbol(("__xa_b_" + (base + "p")));
  const lenop = stringToSymbol(("__xa_b_" + (base + "-len")));
  const refop = stringToSymbol(("__xa_b_" + (base + "-ref")));
  const setop = stringToSymbol(("__xa_b_" + (base + "-set")));
  const idx = (al_equal(base, "vec") ? [sym("if"), [sym("__xa_b_fx>"), [lenop, v], 1n], 1n, 0n] : 0n);
  return [
    sym("if"),
    [sym("and"), [pred, v], [sym("__xa_b_fx>"), [lenop, v], 0n]],
    [sym("__xa_b_funcall"), setop, v, idx, [refop, v, idx]],
    v
  ];
}

/**
 * Copy the body input, leaving the original handle in scope for `ensures`. Persistent insertion and
 * deletion of a fresh identity key give the body a new HAMT header; its older shared nodes are not FBIP-owned.
 */
export function xaCcCopyMap(v: unknown): unknown {
  const key = sym("__xa_cc_key");
  return [
    sym("if"),
    [sym("__xa_b_mapp"), v],
    [
      sym("let"),
      [[key, [sym("lambda"), null, null]]],
      [sym("__xa_b_map-del"), [sym("__xa_b_funcall"), sym("__xa_b_map-put"), v, key, null], key]
    ],
    v
  ];
}

/** Recognizes a contract snapshot wrapper tag `(cc-copy <param-sym>)` carrying the original parameter symbol. */
export function xaCcCopyTagP(tag: unknown): unknown {
  return (
    pairp(tag) &&
    (al_eq(head(tag), sym("cc-copy")) && (pairp(tail(tag)) && symbolp(nth(1n, tag))))
  );
}

/** Tests whether parameter name `s` is already in a small provenance list `xs`. */
export function xaCcStrMemP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaCcStrMemP(s, tail(xs));
  }
}

/** Unions two parameter-provenance string lists without duplicates. */
export function xaCcPsetUnion(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else if (al_truthy(xaCcStrMemP(head(a), b))) {
    return xaCcPsetUnion(tail(a), b);
  } else {
    return xaCcPsetUnion(tail(a), cons(head(a), b));
  }
}

/** Marks every parameter name in provenance list `ps` as potentially mutated in AVL set `mut`. */
export function xaCcMutMark(ps: unknown, mut: unknown): unknown {
  if ((ps === null)) {
    return mut;
  } else {
    return xaCcMutMark(tail(ps), xaAvlPut(head(ps), true, mut));
  }
}

/** Initializes provenance env mapping each `!T` parameter name to `(name)` and non-unique params to `nil`. */
export function xaCcMutInitEnv(params: unknown, pu: unknown, env: unknown): unknown {
  if ((params === null)) {
    return env;
  } else {
    const nm = al_str(head(params));
    const u = (pairp(pu) ? head(pu) : null);
    const rpu = (pairp(pu) ? tail(pu) : null);
    return xaCcMutInitEnv(tail(params), rpu, xaAvlPut(nm, (al_truthy(u) ? [nm] : null), env));
  }
}

/** Shadows a list of local binder symbols in provenance `env` by mapping each to `nil`. */
export function xaCcMutShadowSyms(syms: unknown, env: unknown): unknown {
  if ((syms === null)) {
    return env;
  } else {
    return xaCcMutShadowSyms(tail(syms), xaAvlPut(al_str(head(syms)), null, env));
  }
}

/** Marks parameter provenances for every argument passed to a callee's `!T` parameter slot. */
export function xaCcMutMarkCall(pvals: unknown, pu: unknown, mut: unknown): unknown {
  if (((pvals === null) || (pu === null))) {
    return mut;
  } else {
    const mut1 = (al_truthy(head(pu)) ? xaCcMutMark(head(pvals), mut) : mut);
    return xaCcMutMarkCall(tail(pvals), tail(pu), mut1);
  }
}

/** Evaluates a sequence of forms in the contract mutation-provenance scan, forwarding only the final provenance. */
export function xaCcMutSeq(forms: unknown, env: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((forms === null)) {
    return xaCcMutCont(null, mut, kstk, state);
  } else if ((tail(forms) === null)) {
    return xaCcMutEval(head(forms), env, mut, kstk, state);
  } else {
    return xaCcMutEval(head(forms), env, mut, cons([sym("seq"), tail(forms), env], kstk), state);
  }
}

/** Starts parallel `let` provenance evaluation, binding all evaluated RHS provenances before scanning `body`. */
export function xaCcMutEvalLet(bnds: unknown, body: unknown, oenv: unknown, cenv: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((bnds === null)) {
    return xaCcMutSeq(body, cenv, mut, kstk, state);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null))) {
      return xaCcMutEvalLet(tail(bnds), body, oenv, cenv, mut, kstk, state);
    } else {
      return xaCcMutEval(nth(1n, b0), oenv, mut, cons([sym("let-bnd"), al_str(xaMacBndVar(b0)), tail(bnds), body, oenv, cenv], kstk), state);
    }
  }
}

/** Starts sequential `let*` provenance evaluation, extending `cenv` after each binding RHS. */
export function xaCcMutEvalLetstar(bnds: unknown, body: unknown, cenv: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((bnds === null)) {
    return xaCcMutSeq(body, cenv, mut, kstk, state);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null))) {
      return xaCcMutEvalLetstar(tail(bnds), body, cenv, mut, kstk, state);
    } else {
      return xaCcMutEval(nth(1n, b0), cenv, mut, cons([sym("letstar-bnd"), al_str(xaMacBndVar(b0)), tail(bnds), body, cenv], kstk), state);
    }
  }
}

/** Evaluates `cond` clauses in the mutation-provenance scan, unioning all arm provenances. */
export function xaCcMutEvalCond(cls: unknown, env: unknown, acc: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((cls === null)) {
    return xaCcMutCont(acc, mut, kstk, state);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaCcMutEvalCond(tail(cls), env, acc, mut, kstk, state);
    } else {
      return xaCcMutEval(head(cl), env, mut, cons([sym("cond-tst"), cl, tail(cls), env, acc], kstk), state);
    }
  }
}

/** Evaluates `case` clauses in the mutation-provenance scan, unioning all arm provenances. */
export function xaCcMutEvalCase(cls: unknown, env: unknown, acc: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((cls === null)) {
    return xaCcMutCont(acc, mut, kstk, state);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return xaCcMutEvalCase(tail(cls), env, acc, mut, kstk, state);
    } else {
      return xaCcMutSeq(tail(cl), env, mut, cons([sym("case-cl"), tail(cls), env, acc], kstk), state);
    }
  }
}

/** Evaluates `or` operands left-to-right in the mutation-provenance scan, unioning their provenances. */
export function xaCcMutEvalOr(args: unknown, env: unknown, acc: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((args === null)) {
    return xaCcMutCont(acc, mut, kstk, state);
  } else {
    return xaCcMutEval(head(args), env, mut, cons([sym("or-arg"), tail(args), env, acc], kstk), state);
  }
}

/** Applies callee `!T` parameter and FBIP updater mutation effects once all call arguments are evaluated. */
export function xaCcMutFinishCall(hn: unknown, pvals: unknown, env: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  const isBi = xaBiAliasP(hn);
  const bhn = (al_truthy(isBi) ? xaBiName(hn) : hn);
  const funs = nth(0n, state);
  if (((isBi === null) && (!(xaSbHasP(hn, env) === null)))) {
    return xaCcMutCont(null, mut, kstk, state);
  } else {
    const frec = (
      al_truthy(isBi)
        ? null
        : (() => {
          const fh0 = xaSbGetVal(hn, funs);
          if ((fh0 === null)) {
            return xaSbGetVal(stringDowncase(hn), funs);
          } else {
            return fh0;
          }
        })()
    );
    if ((!(frec === null))) {
      const utbl = nth(1n, state);
      const uhit = xaUqUtblGet(hn, utbl);
      const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
      const mut1 = xaCcMutMarkCall(pvals, pu, mut);
      return xaCcMutCont(null, mut1, kstk, state);
    } else {
      const tidx = xaUqUpdTargetIdx(bhn, xaListLen(pvals));
      if ((tidx >= 0n)) {
        const tp = nth(tidx, pvals);
        return xaCcMutCont(tp, xaCcMutMark(tp, mut), kstk, state);
      } else if ((al_equal(bhn, "send") && al_equal(xaListLen(pvals), 2n))) {
        return xaCcMutCont(null, xaCcMutMark(nth(1n, pvals), mut), kstk, state);
      } else {
        return xaCcMutCont(null, mut, kstk, state);
      }
    }
  }
}

/** Explicit-stack provenance evaluator tracking which `!T` parameters reach an FBIP updater or `!T` callee slot. */
export function xaCcMutEval(expr: unknown, env: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if (((expr === null) || numberp(expr) || stringp(expr) || al_eq(expr, true))) {
    return xaCcMutCont(null, mut, kstk, state);
  } else if (symbolp(expr)) {
    return xaCcMutCont(xaSbGetVal(al_str(expr), env), mut, kstk, state);
  } else if ((pairp(expr) === null)) {
    return xaCcMutCont(null, mut, kstk, state);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaCcMutSeq(expr, env, mut, cons([sym("discard-nil")], kstk), state);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "function"))) {
        return xaCcMutCont(null, mut, kstk, state);
      } else if (al_equal(hn, "__xa_uniq")) {
        if (pairp(tail(args))) {
          return xaCcMutEval(nth(1n, args), env, mut, kstk, state);
        } else {
          return xaCcMutCont(null, mut, kstk, state);
        }
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena") || al_equal(hn, "and"))) {
        return xaCcMutSeq(args, env, mut, kstk, state);
      } else if (al_equal(hn, "or")) {
        return xaCcMutEvalOr(args, env, null, mut, kstk, state);
      } else if (al_equal(hn, "let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaCcMutCont(null, mut, kstk, state);
        } else {
          return xaCcMutEvalLet(head(args), tail(args), env, env, mut, kstk, state);
        }
      } else if (al_equal(hn, "let*")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaCcMutCont(null, mut, kstk, state);
        } else {
          return xaCcMutEvalLetstar(head(args), tail(args), env, mut, kstk, state);
        }
      } else if (al_equal(hn, "mv-let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
          return xaCcMutCont(null, mut, kstk, state);
        } else {
          return xaCcMutEval(nth(1n, args), env, mut, cons([sym("mvlet"), head(args), tail(tail(args)), env], kstk), state);
        }
      } else if (al_equal(hn, "lambda")) {
        if ((pairp(args) === null)) {
          return xaCcMutCont(null, mut, kstk, state);
        } else {
          const lh = xaParseLambdaHdr(args);
          const lenv = xaCcMutShadowSyms(nth(1n, lh), env);
          return xaCcMutSeq(nth(4n, lh), lenv, mut, cons([sym("discard-nil")], kstk), state);
        }
      } else if (al_equal(hn, "__xa_while")) {
        return xaCcMutSeq(args, env, mut, cons([sym("discard-nil")], kstk), state);
      } else if (al_equal(hn, "__xa_setq")) {
        if (pairp(tail(args))) {
          return xaCcMutEval(nth(1n, args), env, mut, kstk, state);
        } else {
          return xaCcMutCont(null, mut, kstk, state);
        }
      } else if (al_equal(hn, "if")) {
        const argc = xaListLen(args);
        if (((argc < 2n) || (argc > 3n))) {
          return xaCcMutSeq(args, env, mut, cons([sym("discard-nil")], kstk), state);
        } else {
          return xaCcMutEval(head(args), env, mut, cons(
            [sym("if-thn"), nth(1n, args), (al_equal(argc, 3n) ? nth(2n, args) : null), al_equal(argc, 3n), env],
            kstk
          ), state);
        }
      } else if (al_equal(hn, "cond")) {
        return xaCcMutEvalCond(args, env, null, mut, kstk, state);
      } else if (al_equal(hn, "case")) {
        if ((pairp(args) === null)) {
          return xaCcMutCont(null, mut, kstk, state);
        } else {
          return xaCcMutEval(head(args), env, mut, cons([sym("case-key"), tail(args), env], kstk), state);
        }
      } else if ((al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "values") ||
        al_equal(hn, "__xa_par_run") ||
        al_equal(hn, "__xa_future") ||
        al_equal(hn, "__xa_par_vec") ||
        al_equal(hn, "__xa_par_ref"))) {
        return xaCcMutSeq(args, env, mut, cons([sym("discard-nil")], kstk), state);
      } else if ((args === null)) {
        return xaCcMutFinishCall(hn, null, env, mut, kstk, state);
      } else {
        return xaCcMutEval(head(args), env, mut, cons([sym("call-arg"), hn, null, tail(args), env], kstk), state);
      }
    }
  }
}

/** Continuation machine for `xa-cc-mut-eval`, returning `(provenance . mutated-param-set)` when `kstk` empties. */
export function xaCcMutCont(pval: unknown, mut: unknown, kstk: unknown, state: unknown): unknown {
  if ((kstk === null)) {
    return cons(pval, mut);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_eq(kind, sym("seq"))) {
      return xaCcMutSeq(nth(1n, fr), nth(2n, fr), mut, rem, state);
    } else if (al_eq(kind, sym("discard-nil"))) {
      return xaCcMutCont(null, mut, rem, state);
    } else if (al_eq(kind, sym("let-bnd"))) {
      const nenv = xaAvlPut(nth(1n, fr), pval, nth(5n, fr));
      return xaCcMutEvalLet(nth(2n, fr), nth(3n, fr), nth(4n, fr), nenv, mut, rem, state);
    } else if (al_eq(kind, sym("letstar-bnd"))) {
      const nenv = xaAvlPut(nth(1n, fr), pval, nth(4n, fr));
      return xaCcMutEvalLetstar(nth(2n, fr), nth(3n, fr), nenv, mut, rem, state);
    } else if (al_eq(kind, sym("mvlet"))) {
      const nenv = xaCcMutShadowSyms(nth(1n, fr), nth(3n, fr));
      return xaCcMutSeq(nth(2n, fr), nenv, mut, rem, state);
    } else if (al_eq(kind, sym("if-thn"))) {
      return xaCcMutEval(nth(1n, fr), nth(4n, fr), mut, cons([sym("if-els"), nth(2n, fr), nth(3n, fr), nth(4n, fr)], rem), state);
    } else if (al_eq(kind, sym("if-els"))) {
      if (al_truthy(nth(2n, fr))) {
        return xaCcMutEval(nth(1n, fr), nth(3n, fr), mut, cons([sym("if-done"), pval], rem), state);
      } else {
        return xaCcMutCont(pval, mut, rem, state);
      }
    } else if (al_eq(kind, sym("if-done"))) {
      return xaCcMutCont(xaCcPsetUnion(nth(1n, fr), pval), mut, rem, state);
    } else if (al_eq(kind, sym("cond-tst"))) {
      const cl = nth(1n, fr);
      if (pairp(tail(cl))) {
        return xaCcMutSeq(tail(cl), nth(3n, fr), mut, cons([sym("cond-arm"), nth(2n, fr), nth(3n, fr), nth(4n, fr)], rem), state);
      } else {
        return xaCcMutEvalCond(nth(2n, fr), nth(3n, fr), xaCcPsetUnion(nth(4n, fr), pval), mut, rem, state);
      }
    } else if (al_eq(kind, sym("cond-arm"))) {
      return xaCcMutEvalCond(nth(1n, fr), nth(2n, fr), xaCcPsetUnion(nth(3n, fr), pval), mut, rem, state);
    } else if (al_eq(kind, sym("case-key"))) {
      return xaCcMutEvalCase(nth(1n, fr), nth(2n, fr), null, mut, rem, state);
    } else if (al_eq(kind, sym("case-cl"))) {
      return xaCcMutEvalCase(nth(1n, fr), nth(2n, fr), xaCcPsetUnion(nth(3n, fr), pval), mut, rem, state);
    } else if (al_eq(kind, sym("or-arg"))) {
      return xaCcMutEvalOr(nth(1n, fr), nth(2n, fr), xaCcPsetUnion(nth(3n, fr), pval), mut, rem, state);
    } else {
      const ndone = cons(pval, nth(2n, fr));
      const todo = nth(3n, fr);
      const env = nth(4n, fr);
      if ((todo === null)) {
        return xaCcMutFinishCall(nth(1n, fr), reverse(ndone), env, mut, rem, state);
      } else {
        return xaCcMutEval(head(todo), env, mut, cons([sym("call-arg"), nth(1n, fr), ndone, tail(todo), env], rem), state);
      }
    }
  }
}

/** Checks whether any unique parameter appearing free in `ensures` was consumed in the body. */
export function xaCcAnyConsumedFreeP(params: unknown, pu: unknown, dead: unknown, free: unknown, uid: unknown): unknown {
  if (((params === null) || (pu === null))) {
    return null;
  } else if ((al_truthy(head(pu)) &&
    al_truthy(xaUqDeadHasP(uid, dead)) &&
    al_truthy(xaSbHasP(al_str(head(params)), free)))) {
    return true;
  } else {
    return xaCcAnyConsumedFreeP(tail(params), tail(pu), dead, free, al_wrap((uid + 1n)));
  }
}

/**
 * Give the body a private input when it may mutate a handle, keeping the original alive for `ensures`.
 * Non-mutating moves only rebind ownership so pointer identity `(eq result p)` is preserved.
 */
export function xaCcCopyBind(p: unknown, base: unknown, copyP: unknown): unknown {
  const v = sym("__xa_cc_input");
  const borrow = [sym("__xa_uniq"), null, p, sym("cc-borrow")];
  const input = (
    al_truthy(copyP)
      ? [sym("let"), [[v, borrow]], (al_equal(base, "map") ? xaCcCopyMap(v) : xaCcCopyVec(v, base))]
      : borrow
  );
  return [p, [sym("__xa_uniq"), base, input, [sym("cc-copy"), p]]];
}

/**
 * Rebind postcondition inputs as shared. Even an update in a predicate must not mutate the original
 * handle or any HAMT nodes the body retained from it.
 */
export function xaCcSharedBinds(copies: unknown, acc: unknown): unknown {
  if ((copies === null)) {
    return reverse(acc);
  } else {
    const p = head(head(copies));
    return xaCcSharedBinds(tail(copies), cons([p, [sym("__xa_uniq"), null, p, sym("cc-borrow")]], acc));
  }
}

/**
 * Copies only array/map values that may be mutated in place; non-mutating moves and direct returns only rebind ownership.
 * Postconditions still see the entry value and run after the body, in their original order.
 */
export function xaCcCopyBindsLoop(params: unknown, pu: unknown, dead: unknown, val: unknown, free: unknown, mut: unknown, uid: unknown, acc: unknown): unknown {
  if (((params === null) || (pu === null))) {
    return reverse(acc);
  } else {
    const p = head(params);
    const base = head(pu);
    const ps = al_str(p);
    const consumed = xaUqDeadHasP(uid, dead);
    const returned = (pairp(val) && (al_eq(head(val), sym("uvar")) && al_equal(uid, nth(2n, val))));
    const copyP = al_bool((!(xaSbHasP(ps, mut) === null)));
    const next = (
      (al_truthy(base) &&
        (al_truthy(consumed) || al_truthy(returned)) &&
        al_truthy(xaSbHasP(ps, free)))
        ? cons(xaCcCopyBind(p, base, copyP), acc)
        : acc
    );
    return xaCcCopyBindsLoop(tail(params), tail(pu), dead, val, free, mut, al_wrap((uid + 1n)), next);
  }
}

/**
 * Reuse the affine checker (including lexical shadowing and callee ownership) to detect moves and
 * potential in-place mutations in the body.
 */
export function xaCcCopyBinds(fname: unknown, params: unknown, pu: unknown, enss: unknown, body: unknown, results: unknown, state: unknown): unknown {
  if ((pu === null)) {
    return null;
  } else {
    const pset = xaO2UniqParamNames(params, pu, null);
    const bnd = xaSymSetAddList(results, null);
    const free = head(xaFreeVarsLoop(xaPushExprsWith(bnd, null, enss), pset, null, null));
    if ((xaCcAnyFreeP(params, pu, free) === null)) {
      return null;
    } else {
      const bp = xaUqBindParams(params, pu, null, 1n);
      const env = [head(bp), 0n, 0n, 0n];
      const r = xaUqEvalSeq(
        body,
        env,
        cons(null, null),
        tail(bp),
        null,
        [nth(0n, state), nth(1n, state), nth(2n, state), fname, nth(3n, state)]
      );
      const dead = nth(1n, r);
      const mut = (
        al_truthy(xaCcAnyConsumedFreeP(params, pu, dead, free, 1n))
          ? tail(xaCcMutSeq(body, xaCcMutInitEnv(params, pu, null), null, null, state))
          : null
      );
      return xaCcCopyBindsLoop(params, pu, dead, head(r), free, mut, 1n, null);
    }
  }
}

/** Skip the ownership walk when no unique parameter appears free in a postcondition. */
export function xaCcAnyFreeP(params: unknown, pu: unknown, free: unknown): unknown {
  if (((params === null) || (pu === null))) {
    return null;
  } else if ((al_truthy(head(pu)) && al_truthy(xaSbHasP(al_str(head(params)), free)))) {
    return true;
  } else {
    return xaCcAnyFreeP(tail(params), tail(pu), free);
  }
}

/** Lower runtime checks without moving postcondition evaluation across the body, guards, or earlier clauses. */
export function xaWrapContractsMvUq(fname: unknown, reqs: unknown, enss: unknown, decs: unknown, body: unknown, retcnt: unknown, copies: unknown, runiq: unknown): unknown {
  const body1 = (
    (enss === null)
      ? body
      : (() => {
        const bexpr0 = ((tail(body) === null) ? head(body) : cons(sym("let"), cons(null, body)));
        const ncap = ((retcnt > 8n) ? 8n : retcnt);
        const results = ((ncap <= 1n) ? null : xaContractResultNames(ncap, 0n, null));
        const input = ((copies === null) ? bexpr0 : [sym("let"), copies, bexpr0]);
        const bexpr = (((ncap <= 1n) && (!(runiq === null))) ? [sym("__xa_uniq"), runiq, input] : input);
        const retExpr = ((ncap <= 1n) ? sym("result") : cons(sym("values"), results));
        const checks0 = xaWrapEnsuresLoop(reverse(enss), fname, retExpr);
        const checks = ((copies === null) ? checks0 : [sym("let"), xaCcSharedBinds(copies, null), checks0]);
        if ((ncap <= 1n)) {
          return [[sym("let"), [[sym("result"), bexpr]], checks]];
        } else {
          return [[sym("mv-let"), results, bexpr, checks]];
        }
      })()
  );
  const body2 = (
    (decs === null)
      ? body1
      : (() => {
        const inner1 = ((tail(body1) === null) ? head(body1) : cons(sym("let"), cons(null, body1)));
        return [xaWrapDecreasesLoop(reverse(decs), fname, inner1)];
      })()
  );
  if ((reqs === null)) {
    return body2;
  } else {
    const inner2 = ((tail(body2) === null) ? head(body2) : cons(sym("let"), cons(null, body2)));
    return [xaWrapRequiresLoop(reverse(reqs), fname, inner2)];
  }
}

/** Checks whether any typed parameter default expression contains macro/sugar forms needing expansion. */
export function xaMacParamsNeedP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      if (al_truthy(xaMacHasMatchLoop([nth(2n, p)]))) {
        return true;
      } else {
        return xaMacParamsNeedP(tail(ps));
      }
    } else {
      return xaMacParamsNeedP(tail(ps));
    }
  }
}

/** Checks whether a compound return-type or refinement expression contains sugar forms needing expansion. */
export function xaMacRetNeedsP(hasret: unknown, rawret: unknown): unknown {
  if ((hasret === null)) {
    return null;
  } else if (pairp(rawret)) {
    return xaMacHasMatchLoop([rawret]);
  } else {
    return null;
  }
}

/** Whole-program fast path deciding whether the struct/data/match/sugar expansion pass can be skipped. */
export function xaMacTopNeedsP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "defstruct") ||
        al_equal(hn, "struct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type") ||
        al_equal(hn, "trait") ||
        al_equal(hn, "impl") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "__xa_mod_priv_meta") ||
        al_equal(hn, "__xa_mod_top"))) {
        return true;
      } else if ((al_equal(hn, "export") ||
        al_equal(hn, "extern-c") ||
        al_equal(hn, "export-c") ||
        al_equal(hn, "__xa_type_meta") ||
        al_equal(hn, "__xa_struct_meta") ||
        al_equal(hn, "__xa_data_meta"))) {
        return xaMacTopNeedsP(tail(forms));
      } else if ((al_equal(hn, "defun") || al_equal(hn, "defun-local"))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        if ((pairp(nth(1n, f)) ||
          al_truthy(xaMacHasMatchLoop(nth(4n, sig))) ||
          al_truthy(nth(2n, sig)) ||
          al_truthy(xaMacParamsNeedP(nth(2n, f))) ||
          al_truthy(xaMacRetNeedsP(head(sig), nth(1n, sig))))) {
          return true;
        } else {
          return xaMacTopNeedsP(tail(forms));
        }
      } else if (al_truthy(xaMacHasMatchLoop([f]))) {
        return true;
      } else {
        return xaMacTopNeedsP(tail(forms));
      }
    } else if (al_truthy(xaMacHasMatchLoop([f]))) {
      return true;
    } else {
      return xaMacTopNeedsP(tail(forms));
    }
  }
}

/** Extracts the field name symbol from a bare `f` or typed `(f T)` struct/variant field specification. */
export function xaMacFieldName(spec: unknown): unknown {
  if (pairp(spec)) {
    return head(spec);
  } else {
    return spec;
  }
}

/** Extracts and normalizes a field's optional type annotation within the active type and generic scope. */
export function xaMacFieldTypeIn(spec: unknown, stbl: unknown, tpset: unknown): unknown {
  if ((pairp(spec) && pairp(tail(spec)))) {
    const _vchk = xaChkNotValuesType(nth(1n, spec));
    return xaNormTypeIn(nth(1n, spec), stbl, null, tpset, null);
  } else {
    return 0n;
  }
}

/** Rejects a `(values ...)` annotation on a parameter, binder or field: it is only valid as a function return type. */
export function xaChkNotValuesType(rawt: unknown): unknown {
  if ((pairp(rawt) && symbolp(head(rawt)) && al_equal(stringDowncase(al_str(head(rawt))), "values"))) {
    throw new Error(("Type error: (values ...) is only allowed as a return type, got " + formatSexp(rawt)));
  } else {
    return true;
  }
}

/**
 * Heuristic identifying type expressions in 2-element lists to disambiguate `(defstruct S (x T))` vs
 * `(defstruct S (x y))`.
 */
export function xaMacFieldTexprPIn(texpr: unknown, stbl: unknown, tpset: unknown): unknown {
  if (al_truthy(xaIsTypeExprLoop([cons(texpr, null)], stbl, null, tpset, null, true))) {
    return true;
  } else if ((pairp(texpr) && al_truthy(xaProperListP(texpr)) && symbolp(head(texpr)))) {
    return true;
  } else if (symbolp(texpr)) {
    const nm = stringDowncase(al_str(texpr));
    if ((stringFind(nm, "/", 0n) >= 0n)) {
      return true;
    } else if ((!(stbl === null))) {
      return (
        al_bool((!(xaSbHasP(nm, stbl) === null))) ||
        (
          al_bool((!(xaSbHasP(("__data_type:" + nm), stbl) === null))) ||
          al_bool((!(xaSbHasP(("__typ_decl:" + nm), stbl) === null)))
        )
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extracts field specs from either `(defstruct S (f1 f2))` or `(defstruct S (f1 T1) (f2 T2))` syntax. */
export function xaMacStructFieldsInWith(form: unknown, stbl: unknown, tpset: unknown): unknown {
  const r2 = tail(tail(form));
  if ((r2 === null)) {
    return null;
  } else {
    const f0 = head(r2);
    if ((tail(r2) === null)) {
      if ((f0 === null)) {
        return null;
      } else if (pairp(f0)) {
        if ((symbolp(head(f0)) &&
          pairp(tail(f0)) &&
          (tail(tail(f0)) === null) &&
          al_truthy(xaMacFieldTexprPIn(nth(1n, f0), stbl, tpset)))) {
          return r2;
        } else {
          return f0;
        }
      } else {
        return r2;
      }
    } else {
      return r2;
    }
  }
}

/** Deterministic polynomial hash (mod 100000) seeding an ADT's variant discriminant base tag. */
export function xaDataStrHash(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaDataStrHash(s, (i + 1n), n, al_mod(((acc * 31n) + al_at(s, i)), 100000n));
  }
}

/** Linear-probing allocator assigning each ADT a collision-free 64-tag discriminant range starting at 1000. */
export function xaDataAllocBaseLoop(h: unknown, cnt: unknown, stbl: unknown): unknown {
  if ((cnt >= 100000n)) {
    throw new Error("Data error: exhausted ADT tag space");
  } else {
    const base = (1000n + (h * 64n));
    if ((xaSbHasP(("__data_base:" + al_str(base)), stbl) === null)) {
      return base;
    } else {
      return xaDataAllocBaseLoop(al_mod((h + 1n), 100000n), (cnt + 1n), stbl);
    }
  }
}

/**
 * Allocates a unique base integer tag for an ADT from its lowercased name. Under separate compilation the linker pins
 * the base (`__data_base_pin:<name>`, seeded from `__xa_data_base`) to the whole-program allocation, failing closed if
 * another type already holds that base in this unit.
 */
export function xaDataAllocBaseTag(tname: unknown, stbl: unknown): unknown {
  const low = stringDowncase(tname);
  const pin = xaAvlGet(("__data_base_pin:" + low), stbl);
  if ((pin === null)) {
    return xaDataAllocBaseLoop(xaDataStrHash(low, 0n, al_len(low), 7n), 0n, stbl);
  } else {
    const owner = xaAvlGet(("__data_base:" + al_str(tail(pin))), stbl);
    if ((owner === null)) {
      return tail(pin);
    } else {
      throw new Error(("Data error: pinned ADT tag base " + (al_str(tail(pin)) + (" of " + (low + (" is taken by " + tail(owner)))))));
    }
  }
}

/** Collects and validates normalized field types for a struct or ADT variant. */
export function xaMacStructFtypesIn(fields: unknown, stbl: unknown, tpset: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaMacStructFtypesIn(tail(fields), stbl, tpset, cons(xaMacFieldTypeIn(head(fields), stbl, tpset), acc));
  }
}

/** Collects raw surface field type expressions for generic instantiation and static typechecking. */
export function xaMacStructRawftypes(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const sp = head(fields);
    const rt = ((pairp(sp) && pairp(tail(sp))) ? nth(1n, sp) : 0n);
    return xaMacStructRawftypes(tail(fields), cons(rt, acc));
  }
}

/**
 * Validates that every struct/variant field spec is either a bare symbol or a 2-element
 * proper list `(field type)` with a symbol name, rejecting malformed or duplicate fields.
 */
export function xaMacValidateFields(fields: unknown, pfx: unknown, ctx: unknown, seen: unknown): unknown {
  if ((fields === null)) {
    return true;
  } else if ((!pairp(fields))) {
    throw new Error((pfx + (": malformed field list in " + ctx)));
  } else {
    const sp = head(fields);
    if ((!(symbolp(sp) ||
      (pairp(sp) && symbolp(head(sp)) && pairp(tail(sp)) && (tail(tail(sp)) === null))))) {
      throw new Error((pfx + (": invalid field specification in " + ctx)));
    } else {
      const fnm = stringDowncase(al_str((pairp(sp) ? head(sp) : sp)));
      if ((!(xaSbHasP(fnm, seen) === null))) {
        throw new Error((pfx + (": duplicate field name " + (fnm + (" in " + ctx)))));
      } else {
        return xaMacValidateFields(tail(fields), pfx, ctx, xaSbPut(fnm, true, seen));
      }
    }
  }
}

/** Validates up to 64 ADT variants (forbidding `nil`/`t`/`_`) and constructs variant tag and field metadata. */
export function xaMacDataBuildVmetaIn(tname: unknown, vars: unknown, base: unknown, idx: unknown, acc: unknown, racc: unknown, stbl: unknown, tpset: unknown): unknown {
  if ((vars === null)) {
    return cons(reverse(acc), reverse(racc));
  } else if ((!pairp(vars))) {
    throw new Error(("Data error: malformed data declaration in " + tname));
  } else if ((idx >= 64n)) {
    throw new Error(("Data error: too many variants (max 64) in " + tname));
  } else {
    const v = head(vars);
    if ((!(symbolp(v) || (pairp(v) && al_truthy(xaProperListP(v)) && symbolp(head(v)))))) {
      throw new Error(("Data error: invalid variant spec in " + tname));
    } else {
      const vname = (symbolp(v) ? stringDowncase(al_str(v)) : stringDowncase(al_str(head(v))));
      if ((al_equal(vname, "nil") || al_equal(vname, "t") || al_equal(vname, "_"))) {
        throw new Error(("Data error: reserved variant name " + vname));
      } else {
        const fspecs = (pairp(v) ? tail(v) : null);
        const _fchk = xaMacValidateFields(fspecs, "Data error", (tname + ("/" + vname)), null);
        const fnames = xaMacStructFnames(fspecs, null);
        const ftypes = xaMacStructFtypesIn(fspecs, stbl, tpset, null);
        const rawftypes = xaMacStructRawftypes(fspecs, null);
        const entry = [vname, (base + idx), fnames, ftypes];
        return xaMacDataBuildVmetaIn(tname, tail(vars), base, (idx + 1n), cons(entry, acc), cons(cons(vname, rawftypes), racc), stbl, tpset);
      }
    }
  }
}

/** Registers every ADT variant in the macro table under `"__data_var:<vname>"`, rejecting duplicate variant names. */
export function xaMacDataPutVars(vmeta: unknown, tname: unknown, base: unknown, allv: unknown, stbl: unknown): unknown {
  if ((vmeta === null)) {
    return stbl;
  } else {
    const ent = head(vmeta);
    const vname = head(ent);
    const vkey = ("__data_var:" + vname);
    if ((!(xaSbHasP(vkey, stbl) === null))) {
      throw new Error(("Data error: duplicate variant name " + vname));
    } else {
      const tagk = nth(1n, ent);
      const fnames = nth(2n, ent);
      const ftypes = nth(3n, ent);
      const vrec = [tname, base, tagk, fnames, ftypes, allv];
      return xaMacDataPutVars(tail(vmeta), tname, base, allv, xaAvlPut(vkey, vrec, stbl));
    }
  }
}

/**
 * Rejects a user `struct`/`data` name that is empty, starts with `!`, or is a builtin type name, which annotations
 * would never resolve to (`i64` stays the builtin) yet generated constructors and guards would silently use.
 */
export function xaChkUserTypeName(nm: unknown, pfx: unknown): unknown {
  if ((al_equal(al_len(nm), 0n) || al_equal(al_at(nm, 0n), 33n) || al_truthy(xaBuiltinTypeNameP(nm)))) {
    throw new Error((pfx + (": cannot redefine builtin type " + nm)));
  } else {
    return true;
  }
}

/** Recognizes builtin names used in compiler-generated struct/ADT helpers that must switch to `__xa_b_*` if shadowed. */
export function xaMacShadBiP(nm: unknown): unknown {
  return xaStrIn(nm, "vec", "vecp", "vec-len", "vec-ref", "vec-set", "eq", "fx=", "numberp", ">=", "<", "error");
}

/** Marks a shadowed builtin name inside `stbl` so generated struct/ADT helpers emit its unshadowable `__xa_b_` alias. */
export function xaMacMarkShadBi(nm: unknown, stbl: unknown): unknown {
  if (((!(nm === null)) && al_truthy(xaMacShadBiP(nm)))) {
    return xaAvlPut(("__shad_bi:" + nm), true, stbl);
  } else {
    return stbl;
  }
}

/** Records accessor and updater names that can shadow builtins in generated helpers. */
export function xaMacMarkFieldShad(owner: unknown, fields: unknown, isstruct: unknown, stbl: unknown): unknown {
  if ((pairp(fields) === null)) {
    return stbl;
  } else {
    const field = xaMacFieldName(head(fields));
    const name = (symbolp(field) ? stringDowncase(al_str(field)) : null);
    const s1 = ((name === null) ? stbl : xaMacMarkShadBi((owner + ("-" + name)), stbl));
    const s2 = (
      (al_truthy(isstruct) && al_truthy(name))
        ? xaMacMarkShadBi((owner + ("-with-" + name)), s1)
        : s1
    );
    return xaMacMarkFieldShad(owner, tail(fields), isstruct, s2);
  }
}

/** Records variant constructor, predicate and accessor names that shadow generated helper builtins. */
export function xaMacMarkDataShad(vars: unknown, stbl: unknown): unknown {
  if ((pairp(vars) === null)) {
    return stbl;
  } else {
    const v = head(vars);
    const vs = (symbolp(v) ? stringDowncase(al_str(v)) : ((pairp(v) && symbolp(head(v))) ? stringDowncase(al_str(head(v))) : null));
    const s1 = xaMacMarkShadBi(vs, stbl);
    const s2 = ((vs === null) ? s1 : xaMacMarkShadBi((vs + "-p"), s1));
    const s3 = ((al_truthy(vs) && pairp(v)) ? xaMacMarkFieldShad(vs, tail(v), null, s2) : s2);
    return xaMacMarkDataShad(tail(vars), s3);
  }
}

/** Returns the builtin symbol `nm`, or its unshadowable `__xa_b_<nm>` alias whenever user code shadows `nm`. */
export function xaMacBiSym(nm: unknown, stbl: unknown): unknown {
  if ((!(xaSbHasP(("__shad_bi:" + nm), stbl) === null))) {
    return stringToSymbol(("__xa_b_" + nm));
  } else {
    return stringToSymbol(nm);
  }
}

/**
 * Pass 1 of type collection: registers struct/data headers, cross-module metas, and generic type params for
 * mutual recursion.
 */
export function xaMacCollectHdrs(forms: unknown, stbl: unknown, alltp: unknown): unknown {
  if ((forms === null)) {
    return xaAvlPut("__all_tparams", alltp, stbl);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = al_str(head(f));
      if ((al_equal(hn, "defstruct") || al_equal(hn, "struct"))) {
        if ((pairp(tail(f)) === null)) {
          throw new Error("Struct error: expected struct name");
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
          const nstr = nth(0n, hinfo);
          const _bchk = xaChkUserTypeName(nstr, "Struct error");
          const _dupchk = ((!(xaSbHasP(("__data_type:" + nstr), stbl) === null)) ? (() => { throw new Error(("Struct error: type " + (nstr + " conflicts with existing data type"))); })() : ((!(xaSbHasP(("__typ_decl:" + nstr), stbl) === null)) ? (() => { throw new Error(("Struct error: duplicate struct type " + nstr)); })() : true));
          const ntparams = nth(1n, hinfo);
          const tparams = nth(2n, hinfo);
          const st1 = xaAvlPut(("__typ_decl:" + nstr), [null, ntparams, tparams], stbl);
          return xaMacCollectHdrs(tail(forms), st1, xaStrListToAvl(tparams, alltp));
        }
      } else if (al_equal(hn, "data")) {
        if ((pairp(tail(f)) === null)) {
          throw new Error("Data error: expected type name");
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
          const tname = nth(0n, hinfo);
          const _bchk = xaChkUserTypeName(tname, "Data error");
          const ntparams = nth(1n, hinfo);
          const tparams = nth(2n, hinfo);
          if ((!(xaSbHasP(("__data_type:" + tname), stbl) === null))) {
            throw new Error(("Data error: duplicate data type " + tname));
          } else if ((!(xaSbHasP(("__typ_decl:" + tname), stbl) === null))) {
            throw new Error(("Data error: type " + (tname + " conflicts with existing struct type")));
          } else {
            const base = xaDataAllocBaseTag(tname, stbl);
            const st0 = xaAvlPut(("__data_base:" + al_str(base)), tname, stbl);
            const st1 = xaAvlPut(("__data_type:" + tname), [tname, base, null, ntparams, tparams, null], st0);
            const st2 = xaAvlPut(("__typ_decl:" + tname), [true, ntparams, tparams], st1);
            const st3 = xaMacMarkDataShad(tail(tail(f)), st2);
            return xaMacCollectHdrs(tail(forms), st3, xaStrListToAvl(tparams, alltp));
          }
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun-local"))) {
        const fnm = (pairp(tail(f)) ? xaDefHdrName(nth(1n, f)) : null);
        const st1 = ((fnm === null) ? stbl : xaMacMarkShadBi(stringDowncase(al_str(fnm)), stbl));
        return xaMacCollectHdrs(tail(forms), st1, alltp);
      } else if (al_equal(hn, "__xa_struct_meta")) {
        const nstr = nth(1n, f);
        const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
        const tparams = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
        const st1 = xaAvlPut(("__typ_decl:" + nstr), [null, ntparams, tparams], stbl);
        return xaMacCollectHdrs(tail(forms), st1, xaStrListToAvl(tparams, alltp));
      } else if (al_equal(hn, "__xa_data_meta")) {
        const tname = nth(1n, f);
        const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
        const tparams = (pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null);
        const st1 = xaAvlPut(("__typ_decl:" + tname), [true, ntparams, tparams], stbl);
        return xaMacCollectHdrs(tail(forms), st1, xaStrListToAvl(tparams, alltp));
      } else {
        return xaMacCollectHdrs(tail(forms), stbl, alltp);
      }
    } else {
      return xaMacCollectHdrs(tail(forms), stbl, alltp);
    }
  }
}

/** Pass 2 of type collection: validates struct fields and ADT variants against all headers and fills the macro table. */
export function xaMacCollectBodies(forms: unknown, stbl: unknown): unknown {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = al_str(head(f));
      if ((al_equal(hn, "defstruct") || al_equal(hn, "struct"))) {
        const _pchk = (
          (al_truthy(xaProperListP(f)) && pairp(tail(f)))
            ? true
            : (() => { throw new Error("Struct error: malformed struct form"); })()
        );
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const nstr = nth(0n, hinfo);
        const ntparams = nth(1n, hinfo);
        const tparams = nth(2n, hinfo);
        const tpset = xaStrListToAvl(tparams, null);
        const fields = xaMacStructFieldsInWith(f, stbl, tpset);
        const _fchk = xaMacValidateFields(fields, "Struct error", nstr, null);
        const ftypes = xaMacStructFtypesIn(fields, stbl, tpset, null);
        const isf64raw = (al_equal(ntparams, 0n) ? xaTypAllF64FieldsP(ftypes) : null);
        const isi64raw = (al_truthy(isf64raw) ? null : (al_equal(ntparams, 0n) ? xaTypAllI64FieldsP(ftypes) : null));
        const rk = (al_truthy(isf64raw) ? sym("f64") : (al_truthy(isi64raw) ? sym("i64") : null));
        const tag = stringToSymbol(("__struct_" + nstr));
        const nf = xaListLen(fields);
        const st1 = xaMacMarkFieldShad(nstr, fields, true, stbl);
        const st2 = ((rk === null) ? st1 : xaAvlPut(("__struct_raw:" + nstr), rk, st1));
        return xaMacCollectBodies(tail(forms), xaAvlPut(nstr, cons(tag, nf), st2));
      } else if (al_equal(hn, "data")) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tname = nth(0n, hinfo);
        const ntparams = nth(1n, hinfo);
        const tparams = nth(2n, hinfo);
        const tpset = xaStrListToAvl(tparams, null);
        const drec = tail(xaAvlGet(("__data_type:" + tname), stbl));
        const base = nth(1n, drec);
        const vres = xaMacDataBuildVmetaIn(tname, tail(tail(f)), base, 0n, null, null, stbl, tpset);
        const vmeta = head(vres);
        const rawvars = tail(vres);
        const __th_1 = stbl;
        const __th_2 = xaAvlPut(("__data_type:" + tname), [tname, base, vmeta, ntparams, tparams, rawvars], __th_1);
        const __th_3 = xaMacDataPutVars(vmeta, tname, base, vmeta, __th_2);
        return xaMacCollectBodies(tail(forms), __th_3);
      } else {
        return xaMacCollectBodies(tail(forms), stbl);
      }
    } else {
      return xaMacCollectBodies(tail(forms), stbl);
    }
  }
}

/** Two-pass entry point collecting all `defstruct`/`struct`/`data` declarations before macro expansion. */
export function xaMacCollectStructs(forms: unknown, stbl: unknown): unknown {
  const st1 = xaMacCollectHdrs(forms, stbl, null);
  return xaMacCollectBodies(forms, st1);
}

/** Extracts the ordered list of field name symbols from a struct or variant field-spec list. */
export function xaMacStructFnames(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaMacStructFnames(tail(fields), cons(xaMacFieldName(head(fields)), acc));
  }
}

/** Converts struct/variant field specs into typed formal parameters for the generated constructor. */
export function xaMacStructMkParams(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const sp = head(fields);
    const item = ((pairp(sp) && pairp(tail(sp))) ? [head(sp), nth(1n, sp)] : xaMacFieldName(sp));
    return xaMacStructMkParams(tail(fields), cons(item, acc));
  }
}

/** Rebuilds a raw-i64 struct around one replacement so updaters use the constructor's signed-range checks. */
export function xaMacRawI64UpdateFields(i: unknown, count: unknown, updated: unknown, acc: unknown): unknown {
  if ((i > count)) {
    return reverse(acc);
  } else {
    return xaMacRawI64UpdateFields((i + 1n), count, updated, cons((al_equal(i, updated) ? sym("nv") : [sym("__xa_raw_i64_ref"), sym("v"), i]), acc));
  }
}

/** Wraps a generated struct/ADT function name with generic type parameters when `tpsyms` is non-empty. */
export function xaMacGenHdr(sym0: unknown, tpsyms: unknown): unknown {
  if ((tpsyms === null)) {
    return sym0;
  } else {
    return cons(sym0, tpsyms);
  }
}

/** Collects the `!e` effect-parameter symbols of a generated type header, in declaration order. */
export function xaMacGenEffSyms(tpsyms: unknown, acc: unknown): unknown {
  if ((tpsyms === null)) {
    return reverse(acc);
  } else {
    return xaMacGenEffSyms(tail(tpsyms), (stringp(xaEffTokenName(head(tpsyms))) ? cons(head(tpsyms), acc) : acc));
  }
}

/**
 * Capability annotation a generated struct/ADT helper carries: the type's own effect parameters, so an
 * effect-carrying field may be constructed, read, or updated without `!dyn`; `nil` when there are none.
 */
export function xaMacGenCaps(tpsyms: unknown): unknown {
  const es = xaMacGenEffSyms(tpsyms, null);
  if ((es === null)) {
    return null;
  } else if ((tail(es) === null)) {
    return head(es);
  } else {
    return es;
  }
}

/**
 * Builds one generated struct/ADT helper `defun` with a return type, inserting the effect-parameter
 * capability annotation only when the type declares effect parameters. Used for the helpers that BIND an
 * effect-carrying field value (constructors and updaters), whose parameter would otherwise escape into the
 * built value without a declared effect variable.
 */
export function xaMacGenDefun(sym0: unknown, tpsyms: unknown, params: unknown, rett: unknown, body: unknown): unknown {
  const caps = xaMacGenCaps(tpsyms);
  if ((caps === null)) {
    return [sym("defun"), xaMacGenHdr(sym0, tpsyms), params, sym("->"), rett, body];
  } else {
    return [sym("defun"), xaMacGenHdr(sym0, tpsyms), params, sym("->"), rett, caps, body];
  }
}

/**
 * Builds one generated struct/ADT READER `defun` (a field accessor) with a return type and no capability
 * annotation: reading a field is pure even when the type carries effect parameters, so
 * `(def get-name ((r (Router !io))) -> str (Router-name r))` stays a pure function. The `!e` parameters stay
 * in the header so the field type may still name them, which keeps CALLING the extracted callback checked.
 */
export function xaMacGenDefunPure(sym0: unknown, tpsyms: unknown, params: unknown, rett: unknown, body: unknown): unknown {
  return [sym("defun"), xaMacGenHdr(sym0, tpsyms), params, sym("->"), rett, body];
}

/** Generates typed `<struct>-<field>` accessor and `<struct>-with-<field>` updater `defun`s using raw or boxed ops. */
export function xaMacStructFieldFns(nstr: unknown, ptsym: unknown, tpsyms: unknown, fields: unknown, idx: unknown, accop: unknown, setop: unknown, tag: unknown, nf: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return acc;
  } else {
    const sp = head(fields);
    const fstr = stringDowncase(al_str(xaMacFieldName(sp)));
    const accsym = stringToSymbol((nstr + ("-" + fstr)));
    const updsym = stringToSymbol((nstr + ("-with-" + fstr)));
    const hastyp = (pairp(sp) && pairp(tail(sp)));
    const accfn = (
      al_truthy(hastyp)
        ? xaMacGenDefunPure(accsym, tpsyms, [[sym("v"), ptsym]], nth(1n, sp), [accop, sym("v"), idx])
        : [sym("defun"), xaMacGenHdr(accsym, tpsyms), [[sym("v"), ptsym]], [accop, sym("v"), idx]]
    );
    const updBody = (
      al_eq(accop, sym("__xa_raw_i64_ref"))
        ? cons(
          sym("__xa_raw_i64_struct"),
          cons([sym("quote"), tag], xaMacRawI64UpdateFields(1n, nf, idx, null))
        )
        : [setop, sym("v"), idx, sym("nv")]
    );
    const updfn = (
      al_truthy(hastyp)
        ? xaMacGenDefun(updsym, tpsyms, [[sym("v"), ptsym], [sym("nv"), nth(1n, sp)]], ptsym, updBody)
        : [
          sym("defun"),
          xaMacGenHdr(updsym, tpsyms),
          [[sym("v"), ptsym], sym("nv")],
          sym("->"),
          ptsym,
          updBody
        ]
    );
    return xaMacStructFieldFns(nstr, ptsym, tpsyms, tail(fields), (idx + 1n), accop, setop, tag, nf, cons(updfn, cons(accfn, acc)));
  }
}

/**
 * Expands `defstruct`/`struct` into `__xa_struct_meta`, constructor (raw-f64/raw-i64 when eligible),
 * predicate, and accessors.
 */
export function xaMacExpandDefstruct(form: unknown, stbl: unknown, acc: unknown): unknown {
  const hdr = nth(1n, form);
  const hinfo = xaParseTypeHdr(hdr, "Struct error");
  const nstr = nth(0n, hinfo);
  const ntparams = nth(1n, hinfo);
  const tparams = nth(2n, hinfo);
  const tpsyms = (pairp(hdr) ? tail(hdr) : null);
  const tpset = xaStrListToAvl(tparams, null);
  const fields = xaMacStructFieldsInWith(form, stbl, tpset);
  const tag = stringToSymbol(("__struct_" + nstr));
  const nf = xaListLen(fields);
  const fnames = xaMacStructFnames(fields, null);
  const ftypes = xaMacStructFtypesIn(fields, stbl, tpset, null);
  const rawftypes = xaMacStructRawftypes(fields, null);
  const ptsym = hdr;
  const isf64raw = (al_equal(ntparams, 0n) ? xaTypAllF64FieldsP(ftypes) : null);
  const isi64raw = (al_truthy(isf64raw) ? null : (al_equal(ntparams, 0n) ? xaTypAllI64FieldsP(ftypes) : null));
  const vrefop = xaMacBiSym("vec-ref", stbl);
  const vsetop = xaMacBiSym("vec-set", stbl);
  const accop = (al_truthy(isf64raw) ? sym("__xa_raw_f64_ref") : (al_truthy(isi64raw) ? sym("__xa_raw_i64_ref") : vrefop));
  const mkop = (al_truthy(isf64raw) ? sym("__xa_raw_f64_struct") : (al_truthy(isi64raw) ? sym("__xa_raw_i64_struct") : xaMacBiSym("vec", stbl)));
  const metafn = [sym("__xa_struct_meta"), nstr, nf, ftypes, ntparams, rawftypes, tparams];
  const mp = xaSplitModPrefix(nstr);
  const mksym = stringToSymbol((head(mp) + ("make-" + tail(mp))));
  const predsym = stringToSymbol((nstr + "-p"));
  const mkparams = xaMacStructMkParams(fields, null);
  const mkbody = cons(mkop, cons([sym("quote"), tag], fnames));
  const mkfn = xaMacGenDefun(mksym, tpsyms, mkparams, ptsym, mkbody);
  const predbody = (al_truthy(isf64raw) ? [sym("__xa_raw_f64_struct_p"), sym("v"), nf, [sym("quote"), tag]] : (al_truthy(isi64raw) ? [sym("__xa_raw_i64_struct_p"), sym("v"), nf, [sym("quote"), tag]] : [
    sym("and"),
    [sym("__xa_plain_vec_p"), sym("v")],
    [
      sym("and"),
      [xaMacBiSym("fx=", stbl), [xaMacBiSym("vec-len", stbl), sym("v")], (nf + 1n)],
      [xaMacBiSym("eq", stbl), [vrefop, sym("v"), 0n], [sym("quote"), tag]]
    ]
  ]));
  const predfn = [sym("defun"), predsym, [sym("v")], sym("->"), sym("bool"), predbody];
  return xaMacStructFieldFns(nstr, ptsym, tpsyms, fields, 1n, accop, vsetop, tag, nf, cons(predfn, cons(mkfn, cons(metafn, acc))));
}

/** Generates tag-and-length-checked `<variant>-<field>` accessor `defun`s for each field of an ADT variant. */
export function xaMacDataFieldFns(vname: unknown, tsym: unknown, tpsyms: unknown, tagk: unknown, nf: unknown, fspecs: unknown, idx: unknown, tpset: unknown, stbl: unknown, acc: unknown): unknown {
  if ((fspecs === null)) {
    return acc;
  } else {
    const sp = head(fspecs);
    const fstr = stringDowncase(al_str(xaMacFieldName(sp)));
    const accsym = stringToSymbol((vname + ("-" + fstr)));
    const ftyp = xaMacFieldTypeIn(sp, null, tpset);
    const rawt = ((pairp(sp) && pairp(tail(sp))) ? nth(1n, sp) : null);
    const istv = (
      al_bool((!(tpset === null))) &&
      (symbolp(rawt) && al_bool((!(xaSbHasP(stringDowncase(al_str(rawt)), tpset) === null))))
    );
    const hastyp = (
      pairp(sp)
        ? (
          pairp(tail(sp))
            ? ((!(al_equal(ftyp, 0n))) ? true : (al_truthy(istv) ? istv : pairp(rawt)))
            : null
        )
        : null
    );
    const vrefop = xaMacBiSym("vec-ref", stbl);
    const chk = [
      sym("if"),
      [
        sym("and"),
        [xaMacBiSym("vecp", stbl), sym("x")],
        [
          sym("and"),
          [xaMacBiSym("fx=", stbl), [xaMacBiSym("vec-len", stbl), sym("x")], (nf + 1n)],
          [xaMacBiSym("eq", stbl), [vrefop, sym("x"), 0n], tagk]
        ]
      ],
      [vrefop, sym("x"), idx],
      [sym("__xa_b_error"), ("ADT accessor tag mismatch: " + (vname + ("-" + fstr)))]
    ];
    const accfn = (
      al_truthy(hastyp)
        ? xaMacGenDefunPure(accsym, tpsyms, [[sym("x"), tsym]], rawt, chk)
        : [sym("defun"), xaMacGenHdr(accsym, tpsyms), [[sym("x"), tsym]], chk]
    );
    return xaMacDataFieldFns(vname, tsym, tpsyms, tagk, nf, tail(fspecs), (idx + 1n), tpset, stbl, cons(accfn, acc));
  }
}

/** Generates variant constructors, `<variant>-p` predicates, and field accessors for all variants of an ADT. */
export function xaMacDataExpandVars(vars: unknown, tsym: unknown, tpsyms: unknown, base: unknown, idx: unknown, tpset: unknown, stbl: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return acc;
  } else {
    const v = head(vars);
    const vname = (symbolp(v) ? stringDowncase(al_str(v)) : stringDowncase(al_str(head(v))));
    const fspecs = (symbolp(v) ? null : tail(v));
    const tagk = (base + idx);
    const m = xaListLen(fspecs);
    const fnames = xaMacStructFnames(fspecs, null);
    const mkparams = xaMacStructMkParams(fspecs, null);
    const vsym = stringToSymbol(vname);
    const vpredsym = stringToSymbol((vname + "-p"));
    const mkbody = ((m === 0n) ? [sym("__xa_vec_lit"), tagk] : cons(xaMacBiSym("vec", stbl), cons(tagk, fnames)));
    const mkfn = xaMacGenDefun(vsym, tpsyms, mkparams, tsym, mkbody);
    const vpredfn = [
      sym("defun"),
      vpredsym,
      [sym("x")],
      sym("->"),
      sym("bool"),
      [
        sym("if"),
        [xaMacBiSym("vecp", stbl), sym("x")],
        [
          sym("if"),
          [xaMacBiSym("fx=", stbl), [xaMacBiSym("vec-len", stbl), sym("x")], (m + 1n)],
          [xaMacBiSym("eq", stbl), [xaMacBiSym("vec-ref", stbl), sym("x"), 0n], tagk],
          null
        ],
        null
      ]
    ];
    const acc1 = xaMacDataFieldFns(vname, tsym, tpsyms, tagk, m, fspecs, 1n, tpset, stbl, cons(vpredfn, cons(mkfn, acc)));
    return xaMacDataExpandVars(tail(vars), tsym, tpsyms, base, (idx + 1n), tpset, stbl, acc1);
  }
}

/** Expands a `data` ADT declaration into `__xa_data_meta`, tag-range predicate `<type>-p`, and all variant helpers. */
export function xaMacExpandData(form: unknown, stbl: unknown, acc: unknown): unknown {
  const hdr = nth(1n, form);
  const hinfo = xaParseTypeHdr(hdr, "Data error");
  const tname = nth(0n, hinfo);
  const dhit = xaAvlGet(("__data_type:" + tname), stbl);
  const drec = tail(dhit);
  const base = nth(1n, drec);
  const vmeta = nth(2n, drec);
  const ntparams = nth(3n, drec);
  const tparams = nth(4n, drec);
  const tpsyms = (pairp(hdr) ? tail(hdr) : null);
  const rawvars = nth(5n, drec);
  const tpset = xaStrListToAvl(tparams, null);
  const nvars = xaListLen(vmeta);
  const tsym = hdr;
  const predsym = stringToSymbol((tname + "-p"));
  const metafn = [sym("__xa_data_meta"), tname, base, vmeta, ntparams, tparams, rawvars];
  const geop = xaMacBiSym(">=", stbl);
  const predfn = [
    sym("defun"),
    predsym,
    [sym("x")],
    sym("->"),
    sym("bool"),
    [
      sym("if"),
      [xaMacBiSym("vecp", stbl), sym("x")],
      [
        sym("if"),
        [geop, [xaMacBiSym("vec-len", stbl), sym("x")], 1n],
        [
          sym("let"),
          [[sym("__dt"), [xaMacBiSym("vec-ref", stbl), sym("x"), 0n]]],
          [
            sym("if"),
            [xaMacBiSym("numberp", stbl), sym("__dt")],
            [sym("if"), [geop, sym("__dt"), base], [xaMacBiSym("<", stbl), sym("__dt"), (base + nvars)], null],
            null
          ]
        ],
        null
      ],
      null
    ]
  ];
  return xaMacDataExpandVars(tail(tail(form)), tsym, tpsyms, base, 0n, tpset, stbl, cons(predfn, cons(metafn, acc)));
}

/** Wraps multiple forms in `progn`, returning `nil` or the single form directly when no wrapper is needed. */
export function xaMacMkProgn(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return cons(sym("progn"), xs);
  }
}

/** Right-folds a reversed list of test expressions into nested binary `(and ...)` forms. */
export function xaMacMkAndLoop(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaMacMkAndLoop(tail(rxs), [sym("and"), head(rxs), acc]);
  }
}

/** Conjoins pattern test expressions into nested `and` forms (`t` when empty). */
export function xaMacMkAnd(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    const rxs = reverse(xs);
    return xaMacMkAndLoop(tail(rxs), head(rxs));
  }
}

/** Checks whether any disjunct is constant `t` so `xa-mac-mk-or` can collapse the whole disjunction to `t`. */
export function xaMacHasTrueP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_eq(head(xs), true)) {
    return true;
  } else {
    return xaMacHasTrueP(tail(xs));
  }
}

/** Right-folds a reversed list of test expressions into nested binary `(or ...)` forms. */
export function xaMacMkOrLoop(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaMacMkOrLoop(tail(rxs), [sym("or"), head(rxs), acc]);
  }
}

/** Disjoins pattern test expressions into nested `or` forms, collapsing to `t` if any branch is trivially true. */
export function xaMacMkOr(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaMacHasTrueP(xs))) {
    return true;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    const rxs = reverse(xs);
    return xaMacMkOrLoop(tail(rxs), head(rxs));
  }
}

/** Right-folds reversed `(list ...)` pattern elements into nested `(cons ... nil)` patterns. */
export function xaMacDesugarListLoop(rpats: unknown, acc: unknown): unknown {
  if ((rpats === null)) {
    return acc;
  } else {
    return xaMacDesugarListLoop(tail(rpats), [sym("cons"), head(rpats), acc]);
  }
}

/** Lowers a `(list p1 ... pn)` match pattern into nested `cons` patterns. */
export function xaMacDesugarList(pats: unknown): unknown {
  return xaMacDesugarListLoop(reverse(pats), null);
}

/**
 * Tests whether a pattern atom is a binding variable (excluding wildcard `_` and literals `nil`, `t`); `else`
 * binds like any name, only a bare top-level `else` clause head is a catch-all (`xa-mac-norm-top-else`).
 */
export function xaMacPatIsVarP(pat: unknown): unknown {
  if ((symbolp(pat) === null)) {
    return null;
  } else {
    const nm = stringDowncase(al_str(pat));
    return (
      al_bool((!(al_equal(nm, "_")))) &&
      (al_bool((!(al_equal(nm, "nil")))) && al_bool((!(al_equal(nm, "t")))))
    );
  }
}

/** Explicit-stack walk testing whether a pattern contains any binding variables outside quoted literals. */
export function xaMacPatHasVarsLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaMacPatIsVarP(p))) {
      return true;
    } else if ((pairp(p) === null)) {
      return xaMacPatHasVarsLoop(rem);
    } else {
      const hd = head(p);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
        return xaMacPatHasVarsLoop(rem);
      } else {
        return xaMacPatHasVarsLoop(xaRevPrepend(tail(p), rem));
      }
    }
  }
}

/** Predicate reporting whether a match pattern binds at least one variable. */
export function xaMacPatHasVarsP(pat: unknown): unknown {
  return xaMacPatHasVarsLoop([pat]);
}

/**
 * The user-form preflight reserves __xa_ binders before match expansion.
 * Generated tests and projections can therefore call __xa_b_ aliases directly.
 * Pairs each vector, struct, or ADT subpattern with its `__xa_b_vec-ref` projection expression.
 */
export function xaMacPtVecItems(args: unknown, vs: unknown, idx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    return xaMacPtVecItems(tail(args), vs, (idx + 1n), cons(cons(head(args), [sym("__xa_b_vec-ref"), vs, idx]), acc));
  }
}

/** Pairs every alternative of an `or`-pattern with the same scrutinee symbol for test compilation. */
export function xaMacPtOrItems(args: unknown, vs: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    return xaMacPtOrItems(tail(args), vs, cons(cons(head(args), vs), acc));
  }
}

/**
 * Emits the tightest equality test (`__xa_b_null`, `__xa_b_eq` for symbols/fixnums, else `__xa_b_equal`)
 * for a quote pattern.
 */
export function xaMacPtQuote(pat: unknown, qv: unknown, vexpr: unknown): unknown {
  if ((qv === null)) {
    return [sym("__xa_b_null"), vexpr];
  } else if ((symbolp(qv) || (numberp(qv) && al_truthy(xaFixnumFits(qv))))) {
    return [sym("__xa_b_eq"), vexpr, pat];
  } else {
    return [sym("__xa_b_equal"), vexpr, pat];
  }
}

/** Explicit-stack continuation compiler lowering a `match` pattern to a boolean predicate over a scrutinee. */
export function xaMacPtEval(pat: unknown, vexpr: unknown, allowAdt: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((pat === null)) {
    return xaMacPtCont([sym("__xa_b_null"), vexpr], allowAdt, kstk, stbl, gid);
  } else if (al_eq(pat, true)) {
    return xaMacPtCont([sym("__xa_b_eq"), vexpr, [sym("quote"), true]], allowAdt, kstk, stbl, gid);
  } else if (numberp(pat)) {
    if (al_truthy(xaFixnumFits(pat))) {
      return xaMacPtCont([sym("__xa_b_eq"), vexpr, pat], allowAdt, kstk, stbl, gid);
    } else {
      return xaMacPtCont([sym("__xa_b_equal"), vexpr, pat], allowAdt, kstk, stbl, gid);
    }
  } else if (stringp(pat)) {
    return xaMacPtCont([sym("__xa_b_equal"), vexpr, pat], allowAdt, kstk, stbl, gid);
  } else if (symbolp(pat)) {
    const nm = stringDowncase(al_str(pat));
    if (al_equal(nm, "nil")) {
      return xaMacPtCont([sym("__xa_b_null"), vexpr], allowAdt, kstk, stbl, gid);
    } else if (al_equal(nm, "t")) {
      return xaMacPtCont([sym("__xa_b_eq"), vexpr, [sym("quote"), true]], allowAdt, kstk, stbl, gid);
    } else {
      const vhit = (al_truthy(allowAdt) ? xaAvlGet(("__data_var:" + nm), stbl) : null);
      if ((vhit === null)) {
        return xaMacPtCont(true, allowAdt, kstk, stbl, gid);
      } else {
        const vrec = tail(vhit);
        const nf = xaListLen(nth(3n, vrec));
        if ((!(al_equal(nf, 0n)))) {
          throw new Error(("Match error: variant " + (nm + (" expects " + (al_str(nf) + " fields, got 0")))));
        } else {
          const tagk = nth(2n, vrec);
          if (symbolp(vexpr)) {
            return xaMacPtCont([
              sym("and"),
              [sym("__xa_b_vecp"), vexpr],
              [
                sym("and"),
                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vexpr], 1n],
                [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vexpr, 0n], tagk]
              ]
            ], allowAdt, kstk, stbl, gid);
          } else {
            const gp = xaMacGensym(gid);
            const vs = head(gp);
            const gid1 = tail(gp);
            const hdr = [
              sym("and"),
              [sym("__xa_b_vecp"), vs],
              [
                sym("and"),
                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], 1n],
                [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0n], tagk]
              ]
            ];
            return xaMacPtCont(hdr, allowAdt, cons([2n, vs, vexpr], kstk), stbl, gid1);
          }
        }
      }
    }
  } else if ((pairp(pat) === null)) {
    return xaMacPtCont([sym("__xa_b_equal"), vexpr, pat], allowAdt, kstk, stbl, gid);
  } else {
    const hd = head(pat);
    const args = tail(pat);
    if ((symbolp(hd) === null)) {
      throw new Error("match: invalid pattern");
    } else {
      const hn = stringDowncase(al_str(hd));
      if (al_equal(hn, "quote")) {
        return xaMacPtCont(xaMacPtQuote(pat, head(args), vexpr), allowAdt, kstk, stbl, gid);
      } else if (al_equal(hn, "__xa_vec_lit")) {
        return xaMacPtCont([sym("__xa_b_equal"), vexpr, pat], allowAdt, kstk, stbl, gid);
      } else if (al_equal(hn, "list")) {
        return xaMacPtEval(xaMacDesugarList(args), vexpr, allowAdt, kstk, stbl, gid);
      } else {
        return xaMacPtCompound(hn, args, vexpr, allowAdt, kstk, stbl, gid);
      }
    }
  }
}

/** Hoists a non-symbol scrutinee into a fresh gensym before compiling compound pattern tests so it evaluates once. */
export function xaMacPtCompound(hn: unknown, args: unknown, vexpr: unknown, allowAdt: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if (symbolp(vexpr)) {
    return xaMacPtCompoundSym(hn, args, vexpr, allowAdt, kstk, stbl, gid);
  } else {
    const gp = xaMacGensym(gid);
    const vs = head(gp);
    const gid1 = tail(gp);
    return xaMacPtCompoundSym(hn, args, vs, allowAdt, cons([2n, vs, vexpr], kstk), stbl, gid1);
  }
}

/** Compiles structural predicates for `cons`, `vec`, `or`, struct, and ADT variant patterns with arity checking. */
export function xaMacPtCompoundSym(hn: unknown, args: unknown, vs: unknown, allowAdt: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if (al_equal(hn, "cons")) {
    if ((!(al_equal(xaListLen(args), 2n)))) {
      throw new Error("match: cons pattern expects 2 args");
    } else {
      const p1 = head(args);
      const p2 = nth(1n, args);
      const fr = [0n, [[sym("__xa_b_pairp"), vs]], [cons(p2, [sym("__xa_b_cdr"), vs])]];
      return xaMacPtEval(p1, [sym("__xa_b_car"), vs], allowAdt, cons(fr, kstk), stbl, gid);
    }
  } else if (al_equal(hn, "vec")) {
    const k = xaListLen(args);
    const hdr = [sym("and"), [sym("__xa_b_vecp"), vs], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], k]];
    if ((args === null)) {
      return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid);
    } else {
      const items = xaMacPtVecItems(args, vs, 0n, null);
      const fr = [0n, [hdr], tail(items)];
      return xaMacPtEval(head(head(items)), tail(head(items)), allowAdt, cons(fr, kstk), stbl, gid);
    }
  } else if (al_equal(hn, "or")) {
    if ((args === null)) {
      return xaMacPtCont(null, allowAdt, kstk, stbl, gid);
    } else {
      const items = xaMacPtOrItems(args, vs, null);
      const fr = [1n, null, tail(items)];
      return xaMacPtEval(head(head(items)), tail(head(items)), allowAdt, cons(fr, kstk), stbl, gid);
    }
  } else {
    const shit = xaAvlGet(stringDowncase(hn), stbl);
    if ((shit === null)) {
      const vhit = xaAvlGet(("__data_var:" + stringDowncase(hn)), stbl);
      if ((vhit === null)) {
        throw new Error(("match: unknown pattern head: " + hn));
      } else {
        const vrec = tail(vhit);
        const tagk = nth(2n, vrec);
        const nf = xaListLen(nth(3n, vrec));
        if ((!(al_equal(xaListLen(args), nf)))) {
          throw new Error(("Match error: variant " + (stringDowncase(hn) + (" expects " + (al_str(nf) + (" fields, got " + al_str(xaListLen(args))))))));
        } else {
          const hdr = [
            sym("and"),
            [sym("__xa_plain_vec_p"), vs],
            [
              sym("and"),
              [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], (nf + 1n)],
              [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0n], tagk]
            ]
          ];
          if ((args === null)) {
            return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid);
          } else {
            const items = xaMacPtVecItems(args, vs, 1n, null);
            const fr = [0n, [hdr], tail(items)];
            return xaMacPtEval(head(head(items)), tail(head(items)), allowAdt, cons(fr, kstk), stbl, gid);
          }
        }
      }
    } else {
      const tag = head(tail(shit));
      const nf = tail(tail(shit));
      const rhit = xaAvlGet(("__struct_raw:" + stringDowncase(hn)), stbl);
      const rk = ((rhit === null) ? null : tail(rhit));
      if ((!(al_equal(xaListLen(args), nf)))) {
        throw new Error(("match: wrong arity for struct " + hn));
      } else {
        const hdr = (al_eq(rk, sym("f64")) ? [sym("__xa_raw_f64_struct_p"), vs, nf, [sym("quote"), tag]] : (al_eq(rk, sym("i64")) ? [sym("__xa_raw_i64_struct_p"), vs, nf, [sym("quote"), tag]] : [
          sym("and"),
          [sym("__xa_plain_vec_p"), vs],
          [
            sym("and"),
            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], (nf + 1n)],
            [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0n], [sym("quote"), tag]]
          ]
        ]));
        if ((args === null)) {
          return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid);
        } else {
          const items = xaMacPtVecItems(args, vs, 1n, null);
          const fr = [0n, [hdr], tail(items)];
          return xaMacPtEval(head(head(items)), tail(head(items)), allowAdt, cons(fr, kstk), stbl, gid);
        }
      }
    }
  }
}

/** Continuation handler for `xa-mac-pt-eval` combining tests with `and`, `or`, or hoisted scrutinee `let` bindings. */
export function xaMacPtCont(val: unknown, allowAdt: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, gid);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const done = nth(1n, fr);
      const todo = nth(2n, fr);
      const ndone = (al_eq(val, true) ? done : cons(val, done));
      if ((todo === null)) {
        return xaMacPtCont(xaMacMkAnd(reverse(ndone)), allowAdt, rem, stbl, gid);
      } else {
        const nxt = head(todo);
        return xaMacPtEval(head(nxt), tail(nxt), allowAdt, cons([0n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 1n)) {
      const done = nth(1n, fr);
      const todo = nth(2n, fr);
      const ndone = cons(val, done);
      if ((todo === null)) {
        return xaMacPtCont(xaMacMkOr(reverse(ndone)), allowAdt, rem, stbl, gid);
      } else {
        const nxt = head(todo);
        return xaMacPtEval(head(nxt), tail(nxt), allowAdt, cons([1n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else {
      const vs = nth(1n, fr);
      const vexpr = nth(2n, fr);
      const wrapped = (al_eq(val, true) ? true : [sym("let"), [[vs, vexpr]], val]);
      return xaMacPtCont(wrapped, allowAdt, rem, stbl, gid);
    }
  }
}

/**
 * Pushes variable-bearing vector/struct/variant subpatterns onto the binding worklist with `__xa_b_vec-ref`
 * projections.
 */
export function xaMacPbPushVec(pats: unknown, vs: unknown, idx: unknown, stk: unknown): unknown {
  if ((pats === null)) {
    return stk;
  } else {
    const p = head(pats);
    const nstk = (al_truthy(xaMacPatHasVarsP(p)) ? cons(cons(p, [sym("__xa_b_vec-ref"), vs, idx]), stk) : stk);
    return xaMacPbPushVec(tail(pats), vs, (idx - 1n), nstk);
  }
}

/** Explicit-stack extractor producing `let*` variable bindings from a matched pattern without re-testing structure. */
export function xaMacPbLoop(stk: unknown, allowAdt: unknown, bnds: unknown, stbl: unknown, gid: unknown): unknown {
  if ((stk === null)) {
    return cons(reverse(bnds), gid);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const p = head(top);
    const ve = tail(top);
    if (al_truthy((
      al_truthy(xaMacPatIsVarP(p))
        ? (
          al_bool((allowAdt === null)) ||
          al_bool((xaSbHasP(("__data_var:" + stringDowncase(al_str(p))), stbl) === null))
        )
        : null
    ))) {
      return xaMacPbLoop(rem, allowAdt, cons([p, ve], bnds), stbl, gid);
    } else if ((pairp(p) === null)) {
      return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid);
    } else {
      const hd = head(p);
      const args = tail(p);
      if ((symbolp(hd) === null)) {
        return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid);
      } else {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "or"))) {
          return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid);
        } else if (al_equal(hn, "list")) {
          return xaMacPbLoop(cons(cons(xaMacDesugarList(args), ve), rem), allowAdt, bnds, stbl, gid);
        } else if ((xaMacPatHasVarsP(p) === null)) {
          return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid);
        } else {
          return xaMacPbCompound(hn, args, ve, rem, allowAdt, bnds, stbl, gid);
        }
      }
    }
  }
}

/** Binds a non-symbol projection expression to a gensym before destructuring its subpatterns. */
export function xaMacPbCompound(hn: unknown, args: unknown, ve: unknown, rem: unknown, allowAdt: unknown, bnds: unknown, stbl: unknown, gid: unknown): unknown {
  if (symbolp(ve)) {
    return xaMacPbCompoundSym(hn, args, ve, rem, allowAdt, bnds, stbl, gid);
  } else {
    const gp = xaMacGensym(gid);
    const vs = head(gp);
    const gid1 = tail(gp);
    return xaMacPbCompoundSym(hn, args, vs, rem, allowAdt, cons([vs, ve], bnds), stbl, gid1);
  }
}

/** Dispatches subpattern binding extraction for `cons`, `vec`, struct, and ADT variant patterns. */
export function xaMacPbCompoundSym(hn: unknown, args: unknown, vs: unknown, rem: unknown, allowAdt: unknown, bnds: unknown, stbl: unknown, gid: unknown): unknown {
  if (al_equal(hn, "cons")) {
    const p1 = head(args);
    const p2 = nth(1n, args);
    const s1 = (al_truthy(xaMacPatHasVarsP(p2)) ? cons(cons(p2, [sym("__xa_b_cdr"), vs]), rem) : rem);
    const s2 = (al_truthy(xaMacPatHasVarsP(p1)) ? cons(cons(p1, [sym("__xa_b_car"), vs]), s1) : s1);
    return xaMacPbLoop(s2, allowAdt, bnds, stbl, gid);
  } else if (al_equal(hn, "vec")) {
    const k = xaListLen(args);
    const s1 = xaMacPbPushVec(reverse(args), vs, (k - 1n), rem);
    return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid);
  } else {
    const shit = xaAvlGet(stringDowncase(hn), stbl);
    if ((shit === null)) {
      const vhit = xaAvlGet(("__data_var:" + stringDowncase(hn)), stbl);
      if ((vhit === null)) {
        return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid);
      } else {
        const nf = xaListLen(nth(3n, tail(vhit)));
        const s1 = xaMacPbPushVec(reverse(args), vs, nf, rem);
        return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid);
      }
    } else {
      const nf = tail(tail(shit));
      const s1 = xaMacPbPushVec(reverse(args), vs, nf, rem);
      return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid);
    }
  }
}

/** Wraps a match arm body in a `let*` for all bindings of an `or`-free pattern (no-op when no variables are bound). */
export function xaMacBindSimple(pat: unknown, vsym: unknown, allowAdt: unknown, body: unknown, stbl: unknown, gid: unknown): unknown {
  if ((xaMacPatHasVarsP(pat) === null)) {
    return cons(body, gid);
  } else {
    const res = xaMacPbLoop([cons(pat, vsym)], allowAdt, null, stbl, gid);
    const bnds = head(res);
    const gid1 = tail(res);
    if ((bnds === null)) {
      return cons(body, gid1);
    } else {
      return cons([sym("let*"), bnds, body], gid1);
    }
  }
}

/**
 * Rewrites a bare top-level `else` clause head to the non-binding wildcard `_` (in every `match` and
 * `recv-match`); an `else` nested inside a pattern stays an ordinary binding variable.
 */
export function xaMacNormTopElse(pat: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(al_str(pat)), "else"))) {
    return sym("_");
  } else {
    return pat;
  }
}

/** Splits a `match` clause `(pat [:when guard] body...)` into `(pat has-guard guard body)` and validates its shape. */
export function xaMacSplitMatchClause(cl: unknown): unknown {
  if (((pairp(cl) === null) || (xaMacProperListP(cl) === null))) {
    throw new Error("Match error: invalid match clause");
  } else {
    const pat = xaMacNormTopElse(head(cl));
    const crest = tail(cl);
    if ((pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(al_str(head(crest))), ":when"))) {
      if ((pairp(tail(crest)) === null)) {
        throw new Error("Match error: :when expects guard expression");
      } else if ((pairp(tail(tail(crest))) === null)) {
        throw new Error("Match error: missing body after :when guard");
      } else {
        return [pat, true, nth(1n, crest), tail(tail(crest))];
      }
    } else {
      return [pat, null, true, crest];
    }
  }
}

/** Checks whether every key in a list is present in an AVL set for `or`-pattern binder equality verification. */
export function xaMacAvlSubsetP(ks: unknown, b: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((xaSbHasP(head(ks), b) === null)) {
    return null;
  } else {
    return xaMacAvlSubsetP(tail(ks), b);
  }
}

/** Tests whether two AVL variable sets contain identical keys. */
export function xaMacAvlSetEqP(a: unknown, b: unknown): unknown {
  const la = ((a === null) ? 0n : al_len(a));
  const lb = ((b === null) ? 0n : al_len(b));
  if ((!(la === lb))) {
    return null;
  } else if ((la === 0n)) {
    return true;
  } else {
    return xaMacAvlSubsetP(mapKeys(a), b);
  }
}

/** Distinguishes a pattern binding variable from a nullary ADT variant constructor name. */
export function xaMacPatVarSymP(p: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if (al_truthy(xaMacPatIsVarP(p))) {
    if (al_truthy(allowAdt)) {
      return al_bool((xaSbHasP(("__data_var:" + stringDowncase(al_str(p))), stbl) === null));
    } else {
      return true;
    }
  } else {
    return null;
  }
}

/** Collects the AVL set of variables bound by a pattern (sampling the first alternative of each `or`-pattern). */
export function xaMacPatFlatVarsLoop(stk: unknown, allowAdt: unknown, stbl: unknown, vset: unknown): unknown {
  if ((stk === null)) {
    return vset;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaMacPatVarSymP(p, allowAdt, stbl))) {
      return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, xaAvlPut(stringDowncase(al_str(p)), al_str(p), vset));
    } else if ((pairp(p) === null)) {
      return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset);
    } else {
      const hd = head(p);
      if ((symbolp(hd) === null)) {
        return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset);
      } else {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset);
        } else if (al_equal(hn, "or")) {
          if (pairp(tail(p))) {
            return xaMacPatFlatVarsLoop(cons(head(tail(p)), rem), allowAdt, stbl, vset);
          } else {
            return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset);
          }
        } else {
          return xaMacPatFlatVarsLoop(xaRevPrepend(tail(p), rem), allowAdt, stbl, vset);
        }
      }
    }
  }
}

/** Prepends all values for the given key list from a map/tree onto the accumulator for `xa-mac-avl-vals-stk`. */
export function xaMacAvlValsCollect(ks: unknown, tr: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaMacAvlValsCollect(tail(ks), tr, cons(tr.get(head(ks)), acc));
  }
}

/** Explicit-stack traversal returning all values stored in an AVL tree. */
export function xaMacAvlValsStk(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const tr = head(stk);
    const rem = tail(stk);
    if ((tr === null)) {
      return xaMacAvlValsStk(rem, acc);
    } else {
      return xaMacAvlValsStk(rem, xaMacAvlValsCollect(mapKeys(tr), tr, acc));
    }
  }
}

/** Explicit-stack scan collecting the alternative lists of every `or`-subpattern for binder consistency checks. */
export function xaMacCollectOrsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((pairp(p) === null) || (symbolp(head(p)) === null))) {
      return xaMacCollectOrsLoop(rem, acc);
    } else {
      const hn = stringDowncase(al_str(head(p)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacCollectOrsLoop(rem, acc);
      } else {
        const nacc = (al_equal(hn, "or") ? cons(tail(p), acc) : acc);
        return xaMacCollectOrsLoop(xaRevPrepend(tail(p), rem), nacc);
      }
    }
  }
}

/** Verifies every remaining alternative of an `or`-pattern binds the exact same variable set as the first. */
export function xaMacCheckOrAltsLoop(alts: unknown, ref: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if ((alts === null)) {
    return true;
  } else {
    const vi = xaMacPatFlatVarsLoop([head(alts)], allowAdt, stbl, null);
    if (al_truthy(xaMacAvlSetEqP(ref, vi))) {
      return xaMacCheckOrAltsLoop(tail(alts), ref, allowAdt, stbl);
    } else {
      throw new Error("Match error: or-pattern alternatives must bind identical variables");
    }
  }
}

/** Validates one `or`-pattern is a non-empty proper list whose alternatives all bind identical variables. */
export function xaMacCheckOneOr(args: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if (((xaMacProperListP(args) === null) || (args === null))) {
    throw new Error("Match error: invalid or-pattern");
  } else {
    const ref = xaMacPatFlatVarsLoop([head(args)], allowAdt, stbl, null);
    return xaMacCheckOrAltsLoop(tail(args), ref, allowAdt, stbl);
  }
}

/** Iteratively validates all `or`-subpatterns collected from a match arm. */
export function xaMacCheckOrListLoop(ors: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if ((ors === null)) {
    return true;
  } else {
    const _ok = xaMacCheckOneOr(head(ors), allowAdt, stbl);
    return xaMacCheckOrListLoop(tail(ors), allowAdt, stbl);
  }
}

/** Enforces the invariant that all alternatives of every `or`-pattern in a clause bind the same variables. */
export function xaMacCheckOrVarsPat(pat: unknown, allowAdt: unknown, stbl: unknown): unknown {
  return xaMacCheckOrListLoop(xaMacCollectOrsLoop([pat], null), allowAdt, stbl);
}

/** Explicit-stack scan detecting whether any `or`-subpattern binds variables. */
export function xaMacPatHasOrVarsLoop(stk: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((pairp(p) === null) || (symbolp(head(p)) === null))) {
      return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl);
    } else {
      const hn = stringDowncase(al_str(head(p)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl);
      } else if (al_equal(hn, "or")) {
        if ((!(xaMacPatFlatVarsLoop([p], allowAdt, stbl, null) === null))) {
          return true;
        } else {
          return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl);
        }
      } else {
        return xaMacPatHasOrVarsLoop(xaRevPrepend(tail(p), rem), allowAdt, stbl);
      }
    }
  }
}

/** Predicate deciding whether a pattern needs `or`-pattern binding distribution. */
export function xaMacPatHasOrVarsP(pat: unknown, allowAdt: unknown, stbl: unknown): unknown {
  return xaMacPatHasOrVarsLoop([pat], allowAdt, stbl);
}

/** Substitutes each alternative of a located `or`-subpattern back into its surrounding zipper context. */
export function xaMacPatPlugOrAlts(alts: unknown, ctx: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return reverse(acc);
  } else {
    return xaMacPatPlugOrAlts(tail(alts), ctx, cons(xaMacPatPlugCtx(head(alts), ctx), acc));
  }
}

/** Rebuilds a pattern by zipping a replacement subpattern back through its enclosing list frames. */
export function xaMacPatPlugCtx(val: unknown, ctx: unknown): unknown {
  if ((ctx === null)) {
    return val;
  } else {
    const fr = head(ctx);
    const done = nth(0n, fr);
    const todo = nth(1n, fr);
    return xaMacPatPlugCtx(xaRevPrepend(done, cons(val, todo)), tail(ctx));
  }
}

/** Explicit-zipper search finding the leftmost `or`-subpattern and returning its one-step distributed expansion. */
export function xaMacPatFindOr(cur: unknown, ctx: unknown, stk: unknown): unknown {
  if (pairp(cur)) {
    const hd = head(cur);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
      return xaMacPatFindOrCont(cur, ctx, stk);
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "or"))) {
      return xaMacPatPlugOrAlts(tail(cur), ctx, null);
    } else {
      return xaMacPatFindOr(head(cur), cons([null, tail(cur)], ctx), stk);
    }
  } else {
    return xaMacPatFindOrCont(cur, ctx, stk);
  }
}

/** Continuation step of `xa-mac-pat-find-or` moving across sibling pattern elements and ascending zipper frames. */
export function xaMacPatFindOrCont(val: unknown, ctx: unknown, stk: unknown): unknown {
  if ((ctx === null)) {
    return null;
  } else {
    const fr = head(ctx);
    const ndone = cons(val, nth(0n, fr));
    const todo = nth(1n, fr);
    if (pairp(todo)) {
      return xaMacPatFindOr(head(todo), cons([ndone, tail(todo)], tail(ctx)), stk);
    } else {
      return xaMacPatFindOrCont(reverse(ndone), tail(ctx), stk);
    }
  }
}

/** Distributes nested `or`-patterns into a flat disjunct list, rejecting expansions exceeding 128 branches. */
export function xaMacPatDistOrs(todo: unknown, done: unknown, cnt: unknown): unknown {
  if ((todo === null)) {
    return reverse(done);
  } else {
    const p = head(todo);
    const expanded = xaMacPatFindOr(p, null, null);
    if ((expanded === null)) {
      return xaMacPatDistOrs(tail(todo), cons(p, done), cnt);
    } else {
      const nc = (cnt + xaListLen(expanded));
      if ((nc > 128n)) {
        throw new Error("Match error: or-pattern expansion exceeds 128 branches");
      } else {
        return xaMacPatDistOrs(xaAppendFast(expanded, tail(todo)), done, nc);
      }
    }
  }
}

/** Converts a list of variable-name strings into symbols for multi-value `or`-pattern bindings. */
export function xaMacStrsToSyms(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaMacStrsToSyms(tail(xs), cons(stringToSymbol(head(xs)), acc));
  }
}

/** Constructs a list of `n` `nil` values used as failure defaults in `mv-let` `or`-pattern matching. */
export function xaMacMkNils(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaMacMkNils((n - 1n), cons(null, acc));
  }
}

/** Builds `let` bindings unpacking matched `or`-pattern variables from a boxed vector when > 7 variables are bound. */
export function xaMacVecPackBnds(vsyms: unknown, pkgsym: unknown, idx: unknown, acc: unknown): unknown {
  if ((vsyms === null)) {
    return reverse(acc);
  } else {
    return xaMacVecPackBnds(tail(vsyms), pkgsym, (idx + 1n), cons([head(vsyms), [sym("__xa_b_vec-ref"), pkgsym, idx]], acc));
  }
}

/** Generates an `if` cascade testing each `or` disjunct and returning bound variables on the first match. */
export function xaMacOrValsLoop(rdisjs: unknown, vsym: unknown, allowAdt: unknown, succVals: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((rdisjs === null)) {
    return cons(acc, gid);
  } else {
    const dj = head(rdisjs);
    const tr = xaMacPtEval(dj, vsym, allowAdt, null, stbl, gid);
    const tst = head(tr);
    const gid1 = tail(tr);
    const br = xaMacBindSimple(dj, vsym, allowAdt, succVals, stbl, gid1);
    const bexpr = head(br);
    const gid2 = tail(br);
    const nacc = (al_eq(tst, true) ? bexpr : [sym("if"), tst, bexpr, acc]);
    return xaMacOrValsLoop(tail(rdisjs), vsym, allowAdt, succVals, stbl, gid2, nacc);
  }
}

/** Compiles a disjunction of variable-free ADT variant field tests into a single boolean predicate. */
export function xaMacAdtOrTests(disjs: unknown, vsym: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((disjs === null)) {
    return cons(xaMacMkOr(reverse(acc)), gid);
  } else {
    const fr = xaMacAdtFieldsEval(head(disjs), vsym, 1n, stbl, gid, null);
    return xaMacAdtOrTests(tail(disjs), vsym, stbl, tail(fr), cons(head(fr), acc));
  }
}

/** Gives each selected pattern value a hidden slot so fallthrough retains the enclosing lexical scope. */
export function xaMacOrMvSlots(vars: unknown, gid: unknown, slots: unknown, bnds: unknown): unknown {
  if ((vars === null)) {
    return [reverse(slots), reverse(bnds), gid];
  } else {
    const gp = xaMacGensym(gid);
    return xaMacOrMvSlots(tail(vars), tail(gp), cons(head(gp), slots), cons([head(vars), head(gp)], bnds));
  }
}

/** Projects the immutable bindings for the guard and accepted body while keeping both continuations in tail position. */
export function xaMacOrSelectedArm(ok: unknown, bnds: unknown, hasg: unknown, guard: unknown, body: unknown, fallback: unknown): unknown {
  const test = (al_truthy(hasg) ? [sym("if"), ok, [sym("let"), bnds, guard], null] : ok);
  return [sym("if"), test, [sym("let"), bnds, body], fallback];
}

/** Compiles a variable-bearing `or`-pattern without duplicating the arm body (`mv-let` for <= 7 vars, packed vec above). */
export function xaMacOrBindOnce(disjs: unknown, vsym: unknown, allowAdt: unknown, vnames: unknown, hasg: unknown, guard: unknown, body: unknown, nextAcc: unknown, stbl: unknown, gid: unknown, isadt: unknown): unknown {
  const vsyms = xaMacStrsToSyms(vnames, null);
  if ((vsyms === null)) {
    const tr = (
      al_truthy(isadt)
        ? xaMacAdtOrTests(disjs, vsym, stbl, gid, null)
        : xaMacPtEval(((tail(disjs) === null) ? head(disjs) : cons(sym("or"), disjs)), vsym, allowAdt, null, stbl, gid)
    );
    const tst = head(tr);
    const gid1 = tail(tr);
    const ft = (al_truthy(hasg) ? (al_eq(tst, true) ? guard : [sym("and"), tst, guard]) : tst);
    return cons((al_eq(ft, true) ? body : [sym("if"), ft, body, nextAcc]), gid1);
  } else if ((xaListLen(vsyms) <= 7n)) {
    const gp = xaMacGensym(gid);
    const oksym = head(gp);
    const gid1 = tail(gp);
    const defvals = cons(sym("values"), xaMacMkNils((xaListLen(vsyms) + 1n), null));
    const succvals = cons(sym("values"), cons([sym("quote"), true], vsyms));
    const mr = (
      al_truthy(isadt)
        ? xaMacAdtSubOrVals(reverse(disjs), vsym, succvals, stbl, gid1, defvals)
        : xaMacOrValsLoop(reverse(disjs), vsym, allowAdt, succvals, stbl, gid1, defvals)
    );
    const slots = xaMacOrMvSlots(vsyms, tail(mr), null, null);
    const arm = xaMacOrSelectedArm(oksym, nth(1n, slots), hasg, guard, body, nextAcc);
    return cons([sym("mv-let"), cons(oksym, head(slots)), head(mr), arm], nth(2n, slots));
  } else {
    const gp = xaMacGensym(gid);
    const pkgsym = head(gp);
    const gid1 = tail(gp);
    const succpkg = cons(sym("__xa_b_vec"), cons([sym("quote"), true], vsyms));
    const mr = (
      al_truthy(isadt)
        ? xaMacAdtSubOrVals(reverse(disjs), vsym, succpkg, stbl, gid1, null)
        : xaMacOrValsLoop(reverse(disjs), vsym, allowAdt, succpkg, stbl, gid1, null)
    );
    const bnds = xaMacVecPackBnds(vsyms, pkgsym, 1n, null);
    return cons(
      [sym("let"), [[pkgsym, head(mr)]], xaMacOrSelectedArm(pkgsym, bnds, hasg, guard, body, nextAcc)],
      tail(mr)
    );
  }
}

/**
 * Top-level pattern binder for `bind` and match arms, routing variable-bearing `or`-patterns through
 * `xa-mac-or-bind-once`.
 */
export function xaMacPatBind(pat: unknown, vsym: unknown, allowAdt: unknown, body: unknown, stbl: unknown, gid: unknown): unknown {
  if ((xaMacPatHasVarsP(pat) === null)) {
    return cons(body, gid);
  } else if (al_truthy(xaMacPatHasOrVarsP(pat, allowAdt, stbl))) {
    const disjs = xaMacPatDistOrs([pat], null, 0n);
    const vnames = reverse(xaMacAvlValsStk([xaMacPatFlatVarsLoop([pat], allowAdt, stbl, null)], null));
    return xaMacOrBindOnce(disjs, vsym, allowAdt, vnames, null, true, body, null, stbl, gid, null);
  } else {
    return xaMacBindSimple(pat, vsym, allowAdt, body, stbl, gid);
  }
}

/** Compiles one `match` arm (plain, `:when`-guarded, or variable-bearing `or`-pattern) into an `if`/`let*` branch. */
export function xaMacMatchClauseOne(pat: unknown, hasg: unknown, guard: unknown, body: unknown, vsym: unknown, allowAdt: unknown, stbl: unknown, gid: unknown, nextAcc: unknown): unknown {
  if ((xaMacPatHasOrVarsP(pat, allowAdt, stbl) === null)) {
    const tr = xaMacPtEval(pat, vsym, allowAdt, null, stbl, gid);
    const tst = head(tr);
    const gid1 = tail(tr);
    if ((hasg === null)) {
      const br = xaMacPatBind(pat, vsym, allowAdt, body, stbl, gid1);
      const bexpr = head(br);
      const gid2 = tail(br);
      return cons((al_eq(tst, true) ? bexpr : [sym("if"), tst, bexpr, nextAcc]), gid2);
    } else {
      const res = xaMacPbLoop([cons(pat, vsym)], allowAdt, null, stbl, gid1);
      const bnds = head(res);
      const gid2 = tail(res);
      if ((bnds === null)) {
        const ft = (al_eq(tst, true) ? guard : [sym("and"), tst, guard]);
        return cons([sym("if"), ft, body, nextAcc], gid2);
      } else {
        const gc = [sym("let*"), bnds, [sym("if"), guard, true, null]];
        const ft = (al_eq(tst, true) ? gc : [sym("if"), tst, gc, null]);
        const tb = [sym("let*"), bnds, body];
        return cons([sym("if"), ft, tb, nextAcc], gid2);
      }
    }
  } else {
    const disjs = xaMacPatDistOrs([pat], null, 0n);
    const vnames = reverse(xaMacAvlValsStk([xaMacPatFlatVarsLoop([pat], allowAdt, stbl, null)], null));
    return xaMacOrBindOnce(disjs, vsym, allowAdt, vnames, hasg, guard, body, nextAcc, stbl, gid, null);
  }
}

/** Right-folds reversed split `match` clauses into an `if` chain while enforcing sandbox AST size caps per arm. */
export function xaMacMatchSclsLoop(rscls: unknown, vsym: unknown, allowAdt: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((rscls === null)) {
    return cons(acc, gid);
  } else {
    const scl = head(rscls);
    const pat = nth(0n, scl);
    const hasg = nth(1n, scl);
    const guard = nth(2n, scl);
    const body = xaMacMkProgn(nth(3n, scl));
    const mr = xaMacMatchClauseOne(pat, hasg, guard, body, vsym, allowAdt, stbl, gid, acc);
    const _chk = xaMacSbxChk(head(mr), stbl);
    return xaMacMatchSclsLoop(tail(rscls), vsym, allowAdt, stbl, tail(mr), head(mr));
  }
}

/** Pre-parses all raw `match` clauses into `(pat has-guard guard body)` tuples. */
export function xaMacSplitAllClauses(clauses: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    return xaMacSplitAllClauses(tail(clauses), cons(xaMacSplitMatchClause(head(clauses)), acc));
  }
}

/** Tail-recursive proper-list predicate used across `match` and ADT pattern validation. */
export function xaMacProperListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaMacProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Explicit-stack scan finding whether a top-level pattern (including `or` branches) names an ADT variant. */
export function xaMacAdtDetectPat(stk: unknown, stbl: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const pat = head(stk);
    const rem = tail(stk);
    if ((pairp(pat) && symbolp(head(pat)))) {
      const hn = stringDowncase(al_str(head(pat)));
      if (al_equal(hn, "or")) {
        return xaMacAdtDetectPat(xaAppendFast((al_truthy(xaMacProperListP(tail(pat))) ? tail(pat) : null), rem), stbl);
      } else {
        const vhit = xaAvlGet(("__data_var:" + hn), stbl);
        if ((vhit === null)) {
          return xaMacAdtDetectPat(rem, stbl);
        } else {
          const vrec = tail(vhit);
          return [head(vrec), nth(5n, vrec)];
        }
      }
    } else if (symbolp(pat)) {
      const sn = stringDowncase(al_str(pat));
      if ((al_equal(sn, "_") || al_equal(sn, "else") || al_equal(sn, "t") || al_equal(sn, "nil"))) {
        return xaMacAdtDetectPat(rem, stbl);
      } else {
        const vhit = xaAvlGet(("__data_var:" + sn), stbl);
        if ((vhit === null)) {
          return xaMacAdtDetectPat(rem, stbl);
        } else {
          const vrec = tail(vhit);
          return [head(vrec), nth(5n, vrec)];
        }
      }
    } else {
      return xaMacAdtDetectPat(rem, stbl);
    }
  }
}

/** Detects whether a `match` targets an ADT so exhaustiveness checking and `case` jump-table lowering can run. */
export function xaMacAdtDetect(clauses: unknown, stbl: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const cl = head(clauses);
    const hit = (pairp(cl) ? xaMacAdtDetectPat([head(cl)], stbl) : null);
    if ((hit === null)) {
      return xaMacAdtDetect(tail(clauses), stbl);
    } else {
      return hit;
    }
  }
}

/** Explicit-stack scan checking whether an ADT variant appears at any depth inside a pattern. */
export function xaMacHasAnyAdtPat(stk: unknown, stbl: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const pat = head(stk);
    const rem = tail(stk);
    if ((pairp(pat) && symbolp(head(pat)))) {
      const hn = stringDowncase(al_str(head(pat)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacHasAnyAdtPat(rem, stbl);
      } else if ((!(xaSbHasP(("__data_var:" + hn), stbl) === null))) {
        return true;
      } else {
        return xaMacHasAnyAdtPat(xaAppendFast((al_truthy(xaMacProperListP(tail(pat))) ? tail(pat) : null), rem), stbl);
      }
    } else if (symbolp(pat)) {
      const sn = stringDowncase(al_str(pat));
      if ((al_equal(sn, "_") || al_equal(sn, "else") || al_equal(sn, "t") || al_equal(sn, "nil"))) {
        return xaMacHasAnyAdtPat(rem, stbl);
      } else if ((!(xaSbHasP(("__data_var:" + sn), stbl) === null))) {
        return true;
      } else {
        return xaMacHasAnyAdtPat(rem, stbl);
      }
    } else {
      return xaMacHasAnyAdtPat(rem, stbl);
    }
  }
}

/** Reports whether any clause in a `match` mentions an ADT variant anywhere inside its pattern. */
export function xaMacHasAnyAdtP(clauses: unknown, stbl: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaMacHasAnyAdtPat([head(cl)], stbl)))) {
      return true;
    } else {
      return xaMacHasAnyAdtP(tail(clauses), stbl);
    }
  }
}

/** Reports whether any parsed `recv-match` clause mentions an ADT variant anywhere inside its pattern. */
export function xaMacHasAnyAdtRecv(pcls: unknown, stbl: unknown): unknown {
  if ((pcls === null)) {
    return null;
  } else {
    const cl = head(pcls);
    if ((pairp(cl) && pairp(head(cl)) && al_truthy(xaMacHasAnyAdtPat([head(head(cl))], stbl)))) {
      return true;
    } else {
      return xaMacHasAnyAdtRecv(tail(pcls), stbl);
    }
  }
}

/** Structural equality check detecting duplicate unguarded ADT variant patterns in earlier match arms. */
export function xaMacAdtPatInListP(p: unknown, ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (al_equal(p, head(ps))) {
    return true;
  } else {
    return xaMacAdtPatInListP(p, tail(ps));
  }
}

/**
 * Checks whether an ADT variant pattern's fields are all plain variables/wildcards (no literals or nested
 * constructors).
 */
export function xaMacAdtSimpleFieldsP(pats: unknown, stbl: unknown): unknown {
  if ((pats === null)) {
    return true;
  } else {
    const p = head(pats);
    if (symbolp(p)) {
      const nm = stringDowncase(al_str(p));
      if ((al_equal(nm, "nil") || al_equal(nm, "t"))) {
        return null;
      } else if ((!(xaSbHasP(("__data_var:" + nm), stbl) === null))) {
        return null;
      } else {
        return xaMacAdtSimpleFieldsP(tail(pats), stbl);
      }
    } else {
      return null;
    }
  }
}

/**
 * Normalizes top-level `t`/`else` catch-all patterns in an ADT `match` to `_` before validation and
 * exhaustiveness checks.
 */
export function xaMacAdtNormScls(scls: unknown, acc: unknown): unknown {
  if ((scls === null)) {
    return reverse(acc);
  } else {
    const scl = head(scls);
    const pat = nth(0n, scl);
    const npat = (
      (symbolp(pat) &&
        (al_equal(stringDowncase(al_str(pat)), "t") || al_equal(stringDowncase(al_str(pat)), "else")))
        ? sym("_")
        : pat
    );
    return xaMacAdtNormScls(tail(scls), cons([npat, nth(1n, scl), nth(2n, scl), nth(3n, scl)], acc));
  }
}

/** Generates `let` bindings projecting each non-wildcard field of a simple ADT variant pattern via `__xa_b_vec-ref`. */
export function xaMacAdtBuildBnds(pats: unknown, vsym: unknown, idx: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return reverse(acc);
  } else {
    const p = head(pats);
    const nacc = (al_equal(al_str(p), "_") ? acc : cons([p, [sym("__xa_b_vec-ref"), vsym, idx]], acc));
    return xaMacAdtBuildBnds(tail(pats), vsym, (idx + 1n), nacc);
  }
}

/** Tests whether a Maranget pattern-matrix cell is a wildcard/binding variable rather than a literal or nullary variant. */
export function xaMacMatIsWildP(p: unknown, stbl: unknown): unknown {
  if (symbolp(p)) {
    const sn = stringDowncase(al_str(p));
    if (al_equal(sn, "_")) {
      return true;
    } else if ((al_equal(sn, "nil") || al_equal(sn, "t"))) {
      return null;
    } else {
      return al_bool((xaSbHasP(("__data_var:" + sn), stbl) === null));
    }
  } else {
    return null;
  }
}

/** Checks whether every cell in a pattern-matrix row is a wildcard, making that row unconditionally matching. */
export function xaMacMatRowWildP(row: unknown, stbl: unknown): unknown {
  if ((row === null)) {
    return true;
  } else if (al_truthy(xaMacMatIsWildP(head(row), stbl))) {
    return xaMacMatRowWildP(tail(row), stbl);
  } else {
    return null;
  }
}

/** Reports whether a pattern matrix contains an all-wildcard row that satisfies exhaustiveness. */
export function xaMacMatAnyWildRowP(rows: unknown, stbl: unknown): unknown {
  if ((rows === null)) {
    return null;
  } else if (al_truthy(xaMacMatRowWildP(head(rows), stbl))) {
    return true;
  } else {
    return xaMacMatAnyWildRowP(tail(rows), stbl);
  }
}

/** Builds `n` `_` wildcards used when specializing a wildcard cell for an `n`-ary ADT constructor. */
export function xaMacMatMkWilds(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaMacMatMkWilds((n - 1n), cons(sym("_"), acc));
  }
}

/** Replaces column `c` in a pattern-matrix row with a subpattern list during specialization or `or` expansion. */
export function xaMacMatReplaceCol(row: unknown, c: unknown, sub: unknown, acc: unknown): unknown {
  if ((row === null)) {
    return reverse(acc);
  } else if (al_equal(c, 0n)) {
    return xaMacMatReplaceCol(tail(row), (c - 1n), sub, xaRevPrepend(sub, acc));
  } else {
    return xaMacMatReplaceCol(tail(row), (c - 1n), sub, cons(head(row), acc));
  }
}

/** Flattens nested `(or ...)` patterns in a matrix cell into a flat list of alternatives. */
export function xaMacMatFlatOrs(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return reverse(acc);
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if ((pairp(p) && symbolp(head(p)) && al_equal(stringDowncase(al_str(head(p))), "or"))) {
      return xaMacMatFlatOrs(xaAppendFast(tail(p), rem), acc);
    } else {
      return xaMacMatFlatOrs(rem, cons(p, acc));
    }
  }
}

/** Duplicates a pattern-matrix row once per flattened `or`-alternative at column `c`. */
export function xaMacMatExpandColAlts(row: unknown, c: unknown, alts: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return acc;
  } else {
    return xaMacMatExpandColAlts(row, c, tail(alts), cons(xaMacMatReplaceCol(row, c, [head(alts)], null), acc));
  }
}

/** Expands all `or`-patterns in column `c` across a pattern matrix prior to constructor specialization. */
export function xaMacMatExpandColRows(rows: unknown, c: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    const pc = nth(c, row);
    if ((pairp(pc) && symbolp(head(pc)) && al_equal(stringDowncase(al_str(head(pc))), "or"))) {
      const alts = xaMacMatFlatOrs(tail(pc), null);
      return xaMacMatExpandColRows(tail(rows), c, xaMacMatExpandColAlts(row, c, reverse(alts), acc));
    } else {
      return xaMacMatExpandColRows(tail(rows), c, cons(row, acc));
    }
  }
}

/** Checks whether column `c` of a pattern matrix contains at least one non-wildcard constructor. */
export function xaMacMatColHasNonwildP(rows: unknown, c: unknown, stbl: unknown): unknown {
  if ((rows === null)) {
    return null;
  } else if (al_truthy(xaMacMatIsWildP(nth(c, head(rows)), stbl))) {
    return xaMacMatColHasNonwildP(tail(rows), c, stbl);
  } else {
    return true;
  }
}

/** Picks the leftmost column with a non-wildcard pattern for Maranget matrix splitting (or `-1` if all wild). */
export function xaMacMatFindCol(rows: unknown, c: unknown, ncols: unknown, stbl: unknown): unknown {
  if ((c >= ncols)) {
    return -1n;
  } else if (al_truthy(xaMacMatColHasNonwildP(rows, c, stbl))) {
    return c;
  } else {
    return xaMacMatFindCol(rows, (c + 1n), ncols, stbl);
  }
}

/**
 * Tests whether a name is an explicit type parameter of the enclosing function (`(def (name tp ...) ...)`), recorded
 * under "__fn_tparams" in the definition-scoped macro table.
 */
export function xaMacFnTparamP(s: unknown, stbl: unknown): unknown {
  const h = ((stbl === null) ? null : xaAvlGet("__fn_tparams", stbl));
  if ((h === null)) {
    return null;
  } else {
    return al_bool((!(xaSbHasP(s, tail(h)) === null)));
  }
}

/**
 * Resolves an instantiated raw (or normalized "struct:") column type to `(data-record . type-args)` for a declared
 * ADT; type variables, builtins, structs and unknown instantiations (0) yield nil, an open domain.
 */
export function xaMacMatResolve(rt: unknown, stbl: unknown): unknown {
  if ((rt === null)) {
    return null;
  } else if (symbolp(rt)) {
    const s = stringDowncase(al_str(rt));
    if ((al_truthy(xaAllTparamsHasP(s, stbl, null)) || al_truthy(xaMacFnTparamP(s, stbl)))) {
      return null;
    } else {
      const d = xaSbGetVal(("__data_type:" + s), stbl);
      if ((d === null)) {
        return null;
      } else {
        return cons(d, null);
      }
    }
  } else if ((pairp(rt) && symbolp(head(rt)) && (!(head(rt) === null)) && al_truthy(xaProperListP(rt)))) {
    const d = xaSbGetVal(("__data_type:" + stringDowncase(al_str(head(rt)))), stbl);
    if ((d === null)) {
      return null;
    } else {
      return cons(d, tail(rt));
    }
  } else if (al_truthy(xaTypIsStructP(rt))) {
    const d = xaSbGetVal(("__data_type:" + al_sub(rt, 7n, al_len(rt))), stbl);
    if ((d === null)) {
      return null;
    } else {
      return cons(d, null);
    }
  } else {
    return null;
  }
}

/**
 * Returns the type argument bound to the ADT type parameter `s` (0 when the instantiation is unknown), or
 * `rt` unchanged when `s` is not one of the ADT's parameters.
 */
export function xaMacMatTargFor(s: unknown, rt: unknown, tps: unknown, targs: unknown): unknown {
  if ((tps === null)) {
    return rt;
  } else if (al_equal(s, head(tps))) {
    if (pairp(targs)) {
      return head(targs);
    } else {
      return 0n;
    }
  } else {
    return xaMacMatTargFor(s, rt, tail(tps), (pairp(targs) ? tail(targs) : null));
  }
}

/**
 * Explicit-stack substitution of an ADT's type parameters inside a raw field type, so nested generic fields
 * carry the scrutinee's instantiation (an unknown parameter becomes 0, an open domain).
 */
export function xaMacMatSubstEval(rt: unknown, tps: unknown, targs: unknown, kstk: unknown): unknown {
  if ((symbolp(rt) && (!(rt === null)))) {
    return xaMacMatSubstCont(xaMacMatTargFor(stringDowncase(al_str(rt)), rt, tps, targs), tps, targs, kstk);
  } else if ((pairp(rt) && pairp(tail(rt)) && al_truthy(xaProperListP(rt)))) {
    return xaMacMatSubstEval(head(tail(rt)), tps, targs, cons([head(rt), null, tail(tail(rt))], kstk));
  } else {
    return xaMacMatSubstCont(rt, tps, targs, kstk);
  }
}

/** Continuation step of `xa-mac-mat-subst-eval` rebuilding substituted `(Head arg...)` type applications. */
export function xaMacMatSubstCont(val: unknown, tps: unknown, targs: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const ndone = cons(val, nth(1n, fr));
    const todo = nth(2n, fr);
    if ((todo === null)) {
      return xaMacMatSubstCont(cons(nth(0n, fr), reverse(ndone)), tps, targs, tail(kstk));
    } else {
      return xaMacMatSubstEval(head(todo), tps, targs, cons([nth(0n, fr), ndone, tail(todo)], tail(kstk)));
    }
  }
}

/**
 * Instantiates a variant's field domains for the exhaustiveness matrix from its raw field types under the
 * column's type arguments, falling back to the normalized field type when no raw type was recorded.
 */
export function xaMacMatFieldDomains(types: unknown, raw: unknown, tps: unknown, targs: unknown, acc: unknown): unknown {
  if ((types === null)) {
    return reverse(acc);
  } else {
    return xaMacMatFieldDomains(tail(types), (pairp(raw) ? tail(raw) : null), tps, targs, cons((pairp(raw) ? xaMacMatSubstEval(head(raw), tps, targs, null) : head(types)), acc));
  }
}

/** Specializes a pattern matrix on column `c` for one ADT variant, keeping matching rows and expanding wildcards. */
export function xaMacMatSpecRows(rows: unknown, c: unknown, vname: unknown, varity: unknown, stbl: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    const pc = nth(c, row);
    if (al_truthy(xaMacMatIsWildP(pc, stbl))) {
      const nr = xaMacMatReplaceCol(row, c, xaMacMatMkWilds(varity, null), null);
      return xaMacMatSpecRows(tail(rows), c, vname, varity, stbl, cons(nr, acc));
    } else if ((al_truthy(vname) &&
      pairp(pc) &&
      symbolp(head(pc)) &&
      al_equal(stringDowncase(al_str(head(pc))), vname) &&
      al_equal(xaListLen(tail(pc)), varity))) {
      const nr = xaMacMatReplaceCol(row, c, tail(pc), null);
      return xaMacMatSpecRows(tail(rows), c, vname, varity, stbl, cons(nr, acc));
    } else if ((al_truthy(vname) &&
      symbolp(pc) &&
      al_equal(stringDowncase(al_str(pc)), vname) &&
      al_equal(varity, 0n))) {
      const nr = xaMacMatReplaceCol(row, c, null, null);
      return xaMacMatSpecRows(tail(rows), c, vname, varity, stbl, cons(nr, acc));
    } else {
      return xaMacMatSpecRows(tail(rows), c, vname, varity, stbl, acc);
    }
  }
}

/** Pushes each constructor's specialized rows with the corresponding field types. */
export function xaMacMatPushVmeta(vmeta: unknown, drec: unknown, targs: unknown, rows: unknown, types: unknown, c: unknown, stbl: unknown, work: unknown): unknown {
  if ((vmeta === null)) {
    return work;
  } else {
    const vent = head(vmeta);
    const raw = tail(assoc(head(vent), nth(5n, drec)));
    const fields = xaMacMatFieldDomains(nth(3n, vent), raw, nth(4n, drec), targs, null);
    const srows = xaMacMatSpecRows(rows, c, head(vent), xaListLen(fields), stbl, null);
    const stypes = xaMacMatReplaceCol(types, c, fields, null);
    return xaMacMatPushVmeta(tail(vmeta), drec, targs, rows, types, c, stbl, cons(cons(srows, stypes), work));
  }
}

/** Proves nested ADT coverage over declared field domains using a pattern-matrix worklist. */
export function xaMacMatExhaustLoop(work: unknown, stbl: unknown): unknown {
  if ((work === null)) {
    return true;
  } else {
    const rows = head(head(work));
    const types = tail(head(work));
    const rem = tail(work);
    if ((rows === null)) {
      return null;
    } else if (al_truthy(xaMacMatAnyWildRowP(rows, stbl))) {
      return xaMacMatExhaustLoop(rem, stbl);
    } else {
      const c = xaMacMatFindCol(rows, 0n, xaListLen(types), stbl);
      const erows = xaMacMatExpandColRows(rows, c, null);
      const dr = xaMacMatResolve(nth(c, types), stbl);
      if (al_truthy(dr)) {
        return xaMacMatExhaustLoop(xaMacMatPushVmeta(nth(2n, head(dr)), head(dr), tail(dr), erows, types, c, stbl, rem), stbl);
      } else {
        const defaults = xaMacMatSpecRows(erows, c, null, 0n, stbl, null);
        const stypes = xaMacMatReplaceCol(types, c, null, null);
        return xaMacMatExhaustLoop(cons(cons(defaults, stypes), rem), stbl);
      }
    }
  }
}

/** Gathers unguarded field-pattern rows for one ADT variant to prove exhaustiveness of nested subpatterns. */
export function xaMacAdtUngVrows(scls: unknown, vn: unknown, acc: unknown): unknown {
  if ((scls === null)) {
    return reverse(acc);
  } else {
    const scl = head(scls);
    if (al_truthy(nth(1n, scl))) {
      return xaMacAdtUngVrows(tail(scls), vn, acc);
    } else {
      const subs = xaMacAdtCollectSubs([scl], vn, null);
      return xaMacAdtUngVrows(tail(scls), vn, xaMacAdtUngSubsRows(subs, acc));
    }
  }
}

/** Extracts field-pattern lists from collected unguarded variant sub-clauses into pattern-matrix rows. */
export function xaMacAdtUngSubsRows(subs: unknown, acc: unknown): unknown {
  if ((subs === null)) {
    return acc;
  } else {
    return xaMacAdtUngSubsRows(tail(subs), cons(nth(0n, head(subs)), acc));
  }
}

/**
 * Finds the declared type arguments of a scrutinee naming a typed, never-rebound parameter of the enclosing
 * definition (see `xa-mac-def-scope-stbl`) whose type is the matched ADT; nil leaves type parameters open.
 */
export function xaMacScrutTargs(scrut: unknown, tname: unknown, stbl: unknown): unknown {
  const pm = ((symbolp(scrut) && (!(scrut === null))) ? xaSbGetVal(" ?mtparams", stbl) : null);
  if ((pm === null)) {
    return null;
  } else {
    const rt = xaSbGetVal(stringDowncase(al_str(scrut)), pm);
    if ((pairp(rt) &&
      symbolp(head(rt)) &&
      (!(head(rt) === null)) &&
      al_equal(stringDowncase(al_str(head(rt))), tname))) {
      return tail(rt);
    } else {
      return null;
    }
  }
}

/**
 * Enforces ADT match exhaustiveness across all declared variants via direct hits or Maranget matrix solving.
 * `targs` are the scrutinee's declared type arguments (nil when unknown, leaving type-parameter fields open).
 */
export function xaMacAdtCheckExhaust(vmeta: unknown, seen: unknown, tname: unknown, scls: unknown, targs: unknown, stbl: unknown): unknown {
  if ((vmeta === null)) {
    return true;
  } else {
    const vn = head(head(vmeta));
    if ((!(xaSbHasP(vn, seen) === null))) {
      return xaMacAdtCheckExhaust(tail(vmeta), seen, tname, scls, targs, stbl);
    } else {
      const rows = xaMacAdtUngVrows(scls, vn, null);
      const drec = xaSbGetVal(("__data_type:" + tname), stbl);
      const raw = tail(assoc(vn, nth(5n, drec)));
      const types = xaMacMatFieldDomains(nth(3n, head(vmeta)), raw, nth(4n, drec), targs, null);
      if (((!(rows === null)) && al_truthy(xaMacMatExhaustLoop([cons(rows, types)], stbl)))) {
        return xaMacAdtCheckExhaust(tail(vmeta), seen, tname, scls, targs, stbl);
      } else {
        throw new Error(("Non-exhaustive match on " + (tname + (": missing variant " + vn))));
      }
    }
  }
}

/** Validates ADT `or`-pattern branches for variant membership, field arity, duplicates, and wildcard mixing. */
export function xaMacAdtOrCheck2(stk: unknown, tname: unknown, stbl: unknown, hasg: unknown, preseen: unknown, seen: unknown, seenpats: unknown, owild: unknown, ohasvar: unknown): unknown {
  if ((stk === null)) {
    return [seen, seenpats, owild, ohasvar];
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || (symbolp(p) && al_equal(stringDowncase(al_str(p)), "nil")))) {
      throw new Error("Match error: invalid nil pattern in data match");
    } else if ((pairp(p) && symbolp(head(p)))) {
      const hn = stringDowncase(al_str(head(p)));
      const fargs = tail(p);
      if ((xaMacProperListP(fargs) === null)) {
        throw new Error("Match error: invalid pattern list in data match");
      } else if (al_equal(hn, "or")) {
        if ((fargs === null)) {
          throw new Error("Match error: empty or-pattern in data match");
        } else {
          return xaMacAdtOrCheck2(xaAppendFast(fargs, rem), tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar);
        }
      } else {
        const vhit = xaAvlGet(("__data_var:" + hn), stbl);
        if ((vhit === null)) {
          throw new Error(("Match error: unknown variant " + hn));
        } else {
          const vrec = tail(vhit);
          const vtname = head(vrec);
          if ((!(al_equal(vtname, tname)))) {
            throw new Error(("Match error: variant " + (hn + (" does not belong to data type " + tname))));
          } else {
            const exp = xaListLen(nth(3n, vrec));
            const got = xaListLen(fargs);
            if ((!(al_equal(got, exp)))) {
              throw new Error(("Match error: variant " + (hn + (" expects " + (al_str(exp) + (" fields, got " + al_str(got)))))));
            } else if ((!(xaSbHasP(hn, preseen) === null))) {
              throw new Error(("Match error: duplicate pattern for variant " + hn));
            } else if (((hasg === null) && al_truthy(xaMacAdtPatInListP(p, seenpats)))) {
              throw new Error(("Match error: duplicate pattern for variant " + hn));
            } else {
              const nseen = (
                ((hasg === null) && al_truthy(xaMacAdtSimpleFieldsP(fargs, stbl)))
                  ? xaAvlPut(hn, true, seen)
                  : seen
              );
              const nspats = (al_truthy(hasg) ? seenpats : cons(p, seenpats));
              return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true);
            }
          }
        }
      }
    } else if (symbolp(p)) {
      const sn = stringDowncase(al_str(p));
      if (al_equal(sn, "t")) {
        return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar);
      } else {
        const vhit = xaAvlGet(("__data_var:" + sn), stbl);
        if ((vhit === null)) {
          return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, seen, seenpats, true, ohasvar);
        } else {
          const vrec = tail(vhit);
          const vtname = head(vrec);
          if ((!(al_equal(vtname, tname)))) {
            throw new Error(("Match error: variant " + (sn + (" does not belong to data type " + tname))));
          } else {
            const exp = xaListLen(nth(3n, vrec));
            if ((!(al_equal(exp, 0n)))) {
              throw new Error(("Match error: variant " + (sn + (" expects " + (al_str(exp) + " fields, got 0")))));
            } else if ((!(xaSbHasP(sn, preseen) === null))) {
              throw new Error(("Match error: duplicate pattern for variant " + sn));
            } else if (((hasg === null) && al_truthy(xaMacAdtPatInListP(p, seenpats)))) {
              throw new Error(("Match error: duplicate pattern for variant " + sn));
            } else {
              const nseen = (al_truthy(hasg) ? seen : xaAvlPut(sn, true, seen));
              const nspats = (al_truthy(hasg) ? seenpats : cons(p, seenpats));
              return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true);
            }
          }
        }
      }
    } else {
      throw new Error("Match error: invalid pattern in data match");
    }
  }
}

/**
 * Validates ADT `match` clauses (forbidding `nil`, foreign variants, duplicates, unreachable arms) and
 * jump-table eligibility.
 */
export function xaMacAdtValidateScls(scls: unknown, tname: unknown, stbl: unknown, seen: unknown, seenpats: unknown, haswild: unknown, sawgwild: unknown, canjtbl: unknown): unknown {
  if ((scls === null)) {
    return [seen, haswild, canjtbl];
  } else if (al_truthy(haswild)) {
    throw new Error("Match error: unreachable arm after wildcard");
  } else {
    const scl = head(scls);
    const pat = nth(0n, scl);
    const hasg = nth(1n, scl);
    if (((pat === null) || (symbolp(pat) && al_equal(stringDowncase(al_str(pat)), "nil")))) {
      throw new Error("Match error: invalid nil pattern in data match");
    } else if ((pairp(pat) && symbolp(head(pat)))) {
      const hn = stringDowncase(al_str(head(pat)));
      const fargs = tail(pat);
      if ((xaMacProperListP(fargs) === null)) {
        throw new Error("Match error: invalid pattern list in data match");
      } else if (al_equal(hn, "or")) {
        if ((fargs === null)) {
          throw new Error("Match error: empty or-pattern in data match");
        } else {
          const ores = xaMacAdtOrCheck2(fargs, tname, stbl, hasg, seen, seen, seenpats, null, null);
          const nseen = nth(0n, ores);
          const nseenpats = nth(1n, ores);
          const owild = nth(2n, ores);
          const ohasvar = nth(3n, ores);
          const nj = ((al_truthy(sawgwild) || (al_truthy(owild) && al_truthy(ohasvar))) ? null : canjtbl);
          const nsgw = (al_truthy(sawgwild) ? sawgwild : (al_truthy(hasg) ? owild : null));
          const nhw = (((hasg === null) && al_truthy(owild)) ? true : haswild);
          return xaMacAdtValidateScls(tail(scls), tname, stbl, nseen, nseenpats, nhw, nsgw, nj);
        }
      } else {
        const vhit = xaAvlGet(("__data_var:" + hn), stbl);
        if ((vhit === null)) {
          throw new Error(("Match error: unknown variant " + hn));
        } else {
          const vrec = tail(vhit);
          const vtname = head(vrec);
          if ((!(al_equal(vtname, tname)))) {
            throw new Error(("Match error: variant " + (hn + (" does not belong to data type " + tname))));
          } else {
            const exp = xaListLen(nth(3n, vrec));
            const got = xaListLen(fargs);
            if ((!(al_equal(got, exp)))) {
              throw new Error(("Match error: variant " + (hn + (" expects " + (al_str(exp) + (" fields, got " + al_str(got)))))));
            } else if ((!(xaSbHasP(hn, seen) === null))) {
              throw new Error(("Match error: duplicate pattern for variant " + hn));
            } else if (((hasg === null) && al_truthy(xaMacAdtPatInListP(pat, seenpats)))) {
              throw new Error(("Match error: duplicate pattern for variant " + hn));
            } else {
              const nj = (al_truthy(sawgwild) ? null : canjtbl);
              const nseen = (
                ((hasg === null) && al_truthy(xaMacAdtSimpleFieldsP(fargs, stbl)))
                  ? xaAvlPut(hn, true, seen)
                  : seen
              );
              const nspats = (al_truthy(hasg) ? seenpats : cons(pat, seenpats));
              return xaMacAdtValidateScls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj);
            }
          }
        }
      }
    } else if (symbolp(pat)) {
      const sn = stringDowncase(al_str(pat));
      if ((al_equal(sn, "_") || al_equal(sn, "else") || al_equal(sn, "t"))) {
        if (al_truthy(hasg)) {
          return xaMacAdtValidateScls(tail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl);
        } else {
          return xaMacAdtValidateScls(tail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl);
        }
      } else {
        const vhit = xaAvlGet(("__data_var:" + sn), stbl);
        if ((vhit === null)) {
          if (al_truthy(hasg)) {
            return xaMacAdtValidateScls(tail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl);
          } else {
            return xaMacAdtValidateScls(tail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl);
          }
        } else {
          const vrec = tail(vhit);
          const vtname = head(vrec);
          if ((!(al_equal(vtname, tname)))) {
            throw new Error(("Match error: variant " + (sn + (" does not belong to data type " + tname))));
          } else {
            const exp = xaListLen(nth(3n, vrec));
            if ((!(al_equal(exp, 0n)))) {
              throw new Error(("Match error: variant " + (sn + (" expects " + (al_str(exp) + " fields, got 0")))));
            } else if ((!(xaSbHasP(sn, seen) === null))) {
              throw new Error(("Match error: duplicate pattern for variant " + sn));
            } else if (((hasg === null) && al_truthy(xaMacAdtPatInListP(pat, seenpats)))) {
              throw new Error(("Match error: duplicate pattern for variant " + sn));
            } else {
              const nj = (al_truthy(sawgwild) ? null : canjtbl);
              const nseen = (al_truthy(hasg) ? seen : xaAvlPut(sn, true, seen));
              const nspats = (al_truthy(hasg) ? seenpats : cons(pat, seenpats));
              return xaMacAdtValidateScls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj);
            }
          }
        }
      }
    } else {
      throw new Error("Match error: invalid pattern in data match");
    }
  }
}

/** Checks whether a top-level ADT pattern (or any `or` branch inside it) acts as a wildcard catch-all. */
export function xaMacAdtPatHasWildLoop(stk: unknown, stbl: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (symbolp(p)) {
      const sn = stringDowncase(al_str(p));
      if ((al_equal(sn, "_") ||
        al_equal(sn, "else") ||
        al_equal(sn, "t") ||
        (xaSbHasP(("__data_var:" + sn), stbl) === null))) {
        return true;
      } else {
        return xaMacAdtPatHasWildLoop(rem, stbl);
      }
    } else if ((pairp(p) && symbolp(head(p)) && al_equal(stringDowncase(al_str(head(p))), "or"))) {
      return xaMacAdtPatHasWildLoop(xaAppendFast(tail(p), rem), stbl);
    } else {
      return xaMacAdtPatHasWildLoop(rem, stbl);
    }
  }
}

/** Splits ADT `match` clauses at the first wildcard into leading variant arms (for `case`) and trailing fallbacks. */
export function xaMacAdtSplitWilds(scls: unknown, stbl: unknown, vacc: unknown): unknown {
  if ((scls === null)) {
    return cons(reverse(vacc), null);
  } else {
    const scl = head(scls);
    if (al_truthy(xaMacAdtPatHasWildLoop([nth(0n, scl)], stbl))) {
      return cons(reverse(vacc), scls);
    } else {
      return xaMacAdtSplitWilds(tail(scls), stbl, cons(scl, vacc));
    }
  }
}

/** Flattens an `or`-pattern in an ADT arm and extracts field sub-clauses belonging to one variant. */
export function xaMacAdtCollectSubOr(alts: unknown, vname: unknown, hasg: unknown, guard: unknown, body: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return acc;
  } else {
    const p = head(alts);
    if ((pairp(p) && symbolp(head(p)) && al_equal(stringDowncase(al_str(head(p))), "or"))) {
      return xaMacAdtCollectSubOr(xaAppendFast(tail(p), tail(alts)), vname, hasg, guard, body, acc);
    } else if ((pairp(p) && symbolp(head(p)) && al_equal(stringDowncase(al_str(head(p))), vname))) {
      return xaMacAdtCollectSubOr(tail(alts), vname, hasg, guard, body, cons([tail(p), hasg, guard, body], acc));
    } else if ((symbolp(p) && al_equal(stringDowncase(al_str(p)), vname))) {
      return xaMacAdtCollectSubOr(tail(alts), vname, hasg, guard, body, cons([null, hasg, guard, body], acc));
    } else {
      return xaMacAdtCollectSubOr(tail(alts), vname, hasg, guard, body, acc);
    }
  }
}

/** Collects all variant-prefix sub-clauses matching a specific ADT variant name. */
export function xaMacAdtCollectSubs(vcls: unknown, vname: unknown, acc: unknown): unknown {
  if ((vcls === null)) {
    return reverse(acc);
  } else {
    const scl = head(vcls);
    const pat = nth(0n, scl);
    const hasg = nth(1n, scl);
    const guard = nth(2n, scl);
    const body = nth(3n, scl);
    if ((pairp(pat) && symbolp(head(pat)))) {
      const hn = stringDowncase(al_str(head(pat)));
      if (al_equal(hn, "or")) {
        return xaMacAdtCollectSubs(tail(vcls), vname, xaMacAdtCollectSubOr(tail(pat), vname, hasg, guard, body, acc));
      } else if (al_equal(hn, vname)) {
        return xaMacAdtCollectSubs(tail(vcls), vname, cons([tail(pat), hasg, guard, body], acc));
      } else {
        return xaMacAdtCollectSubs(tail(vcls), vname, acc);
      }
    } else if ((symbolp(pat) && al_equal(stringDowncase(al_str(pat)), vname))) {
      return xaMacAdtCollectSubs(tail(vcls), vname, cons([null, hasg, guard, body], acc));
    } else {
      return xaMacAdtCollectSubs(tail(vcls), vname, acc);
    }
  }
}

/** Compiles conjunctive field-pattern predicates for an ADT variant arm over `__xa_b_vec-ref` slots starting at 1. */
export function xaMacAdtFieldsEval(fargs: unknown, vsym: unknown, idx: unknown, stbl: unknown, gid: unknown, tests: unknown): unknown {
  if ((fargs === null)) {
    return cons(xaMacMkAnd(reverse(tests)), gid);
  } else {
    const tr = xaMacPtEval(head(fargs), [sym("__xa_b_vec-ref"), vsym, idx], true, null, stbl, gid);
    const ntests = (al_eq(head(tr), true) ? tests : cons(head(tr), tests));
    return xaMacAdtFieldsEval(tail(fargs), vsym, (idx + 1n), stbl, tail(tr), ntests);
  }
}

/** Pushes variable-bearing ADT field subpatterns onto the binding worklist paired with `__xa_b_vec-ref` projections. */
export function xaMacAdtFieldsPush(fargs: unknown, vsym: unknown, idx: unknown, stk: unknown): unknown {
  if ((fargs === null)) {
    return stk;
  } else {
    const fa = head(fargs);
    const nstk = (
      al_truthy(xaMacPatHasVarsP(fa))
        ? cons(cons(fa, [sym("__xa_b_vec-ref"), vsym, idx]), stk)
        : stk
    );
    return xaMacAdtFieldsPush(tail(fargs), vsym, (idx + 1n), nstk);
  }
}

/** Extracts `let*` variable bindings for all fields of a matched ADT variant. */
export function xaMacAdtFieldsBnds(fargs: unknown, vsym: unknown, stbl: unknown, gid: unknown): unknown {
  const stk = reverse(xaMacAdtFieldsPush(fargs, vsym, 1n, null));
  if ((stk === null)) {
    return cons(null, gid);
  } else {
    return xaMacPbLoop(stk, true, null, stbl, gid);
  }
}

/** Checks whether any field pattern of an ADT variant arm contains a variable-bearing `or`-pattern. */
export function xaMacAdtFieldsHasOrVarsP(fargs: unknown, stbl: unknown): unknown {
  if ((fargs === null)) {
    return null;
  } else if (al_truthy(xaMacPatHasOrVarsP(head(fargs), true, stbl))) {
    return true;
  } else {
    return xaMacAdtFieldsHasOrVarsP(tail(fargs), stbl);
  }
}

/** Compiles one `or`-free ADT variant sub-clause (with optional `:when` guard) into a conditional branch. */
export function xaMacAdtSubOneFlat(fargs: unknown, hasg: unknown, guard: unknown, body: unknown, vsym: unknown, stbl: unknown, gid: unknown, nextAcc: unknown): unknown {
  const fr = xaMacAdtFieldsEval(fargs, vsym, 1n, stbl, gid, null);
  const tst = head(fr);
  const gid1 = tail(fr);
  const br = xaMacAdtFieldsBnds(fargs, vsym, stbl, gid1);
  const bnds = head(br);
  const gid2 = tail(br);
  if ((hasg === null)) {
    const bexpr = ((bnds === null) ? body : [sym("let*"), bnds, body]);
    return cons((al_eq(tst, true) ? bexpr : [sym("if"), tst, bexpr, nextAcc]), gid2);
  } else if ((bnds === null)) {
    const ft = (al_eq(tst, true) ? guard : [sym("and"), tst, guard]);
    return cons([sym("if"), ft, body, nextAcc], gid2);
  } else {
    const gc = [sym("let*"), bnds, [sym("if"), guard, true, null]];
    const ft = (al_eq(tst, true) ? gc : [sym("if"), tst, gc, null]);
    const tb = [sym("let*"), bnds, body];
    return cons([sym("if"), ft, tb, nextAcc], gid2);
  }
}

/** Builds an `if` cascade over distributed ADT field-pattern disjuncts returning matched bindings on first hit. */
export function xaMacAdtSubOrVals(rfpats: unknown, vsym: unknown, succVals: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((rfpats === null)) {
    return cons(acc, gid);
  } else {
    const fa = head(rfpats);
    const fr = xaMacAdtFieldsEval(fa, vsym, 1n, stbl, gid, null);
    const tst = head(fr);
    const gid1 = tail(fr);
    const br = xaMacAdtFieldsBnds(fa, vsym, stbl, gid1);
    const bnds = head(br);
    const gid2 = tail(br);
    const bexpr = ((bnds === null) ? succVals : [sym("let*"), bnds, succVals]);
    const nacc = (al_eq(tst, true) ? bexpr : [sym("if"), tst, bexpr, acc]);
    return xaMacAdtSubOrVals(tail(rfpats), vsym, succVals, stbl, gid2, nacc);
  }
}

/** Strips the temporary `__xa_flds` wrapper symbol from distributed ADT field-list disjuncts. */
export function xaMacAdtSubDisjArgs(fdisjs: unknown, acc: unknown): unknown {
  if ((fdisjs === null)) {
    return reverse(acc);
  } else {
    return xaMacAdtSubDisjArgs(tail(fdisjs), cons(tail(head(fdisjs)), acc));
  }
}

/** Lowers one ADT variant sub-clause, routing variable-bearing field `or`-patterns through `xa-mac-or-bind-once`. */
export function xaMacAdtSubOne(fargs: unknown, hasg: unknown, guard: unknown, body: unknown, vsym: unknown, stbl: unknown, gid: unknown, nextAcc: unknown): unknown {
  if ((xaMacAdtFieldsHasOrVarsP(fargs, stbl) === null)) {
    return xaMacAdtSubOneFlat(fargs, hasg, guard, body, vsym, stbl, gid, nextAcc);
  } else {
    const fpat = cons(sym("__xa_flds"), fargs);
    const fdisjs = xaMacAdtSubDisjArgs(xaMacPatDistOrs([fpat], null, 0n), null);
    const vnames = reverse(xaMacAvlValsStk([xaMacPatFlatVarsLoop(fargs, true, stbl, null)], null));
    return xaMacOrBindOnce(fdisjs, vsym, true, vnames, hasg, guard, body, nextAcc, stbl, gid, true);
  }
}

/** Bounded AST node counter. Walk each cdr spine directly and queue only nested pair heads. */
export function xaMacCountNodesSpine(e: unknown, stk: unknown, cnt: unknown, maxcnt: unknown): unknown {
  if ((cnt > maxcnt)) {
    return cnt;
  } else if ((!pairp(e))) {
    return xaMacCountNodesLim(stk, (cnt + 1n), maxcnt);
  } else if (pairp(head(e))) {
    return xaMacCountNodesSpine(tail(e), cons(head(e), stk), (cnt + 1n), maxcnt);
  } else {
    return xaMacCountNodesSpine(tail(e), stk, (cnt + 2n), maxcnt);
  }
}

/** Bounded explicit-stack AST node counter used to short-circuit sandbox size checks. */
export function xaMacCountNodesLim(stk: unknown, cnt: unknown, maxcnt: unknown): unknown {
  if ((stk === null)) {
    return cnt;
  } else if ((cnt > maxcnt)) {
    return cnt;
  } else {
    return xaMacCountNodesSpine(head(stk), tail(stk), cnt, maxcnt);
  }
}

/** Enforces the sandbox expansion size limit (`__sbx_nodelim`) to block exponential macro-expansion bombs. */
export function xaMacSbxChk(expr: unknown, stbl: unknown): unknown {
  const hit = xaAvlGet("__sbx_nodelim", stbl);
  if ((hit === null)) {
    return true;
  } else {
    const lim = tail(hit);
    if ((xaMacCountNodesLim([expr], 0n, lim) > lim)) {
      throw new Error("Sandbox error: expanded expression too large");
    } else {
      return true;
    }
  }
}

/** Right-folds multiple sub-clauses for the same ADT variant into a fallback chain ending at `elsebody`. */
export function xaMacAdtSubchainLoop(rsubs: unknown, vsym: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((rsubs === null)) {
    return cons(acc, gid);
  } else {
    const sc = head(rsubs);
    const fargs = nth(0n, sc);
    const hasg = nth(1n, sc);
    const guard = nth(2n, sc);
    const body = xaMacMkProgn(nth(3n, sc));
    const sr = xaMacAdtSubOne(fargs, hasg, guard, body, vsym, stbl, gid, acc);
    const _chk = xaMacSbxChk(head(sr), stbl);
    return xaMacAdtSubchainLoop(tail(rsubs), vsym, stbl, tail(sr), head(sr));
  }
}

/** Emits `case` jump-table arms per ADT variant with runtime arity-corruption guards and fast direct `let` bindings. */
export function xaMacAdtBuildArms(vmeta: unknown, vcls: unknown, vsym: unknown, stbl: unknown, elsebody: unknown, gid: unknown, arms: unknown): unknown {
  if ((vmeta === null)) {
    return cons(reverse(arms), gid);
  } else {
    const vent = head(vmeta);
    const vname = nth(0n, vent);
    const tagk = nth(1n, vent);
    const exp = xaListLen(nth(2n, vent));
    const subs = xaMacAdtCollectSubs(vcls, vname, null);
    if ((subs === null)) {
      return xaMacAdtBuildArms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, arms);
    } else {
      const s0 = head(subs);
      if (((tail(subs) === null) &&
        (nth(1n, s0) === null) &&
        al_truthy(xaMacAdtSimpleFieldsP(nth(0n, s0), stbl)))) {
        const bnds = xaMacAdtBuildBnds(nth(0n, s0), vsym, 1n, null);
        const bexpr = xaMacMkProgn(nth(3n, s0));
        const armbody0 = ((bnds === null) ? bexpr : [sym("let"), bnds, bexpr]);
        const armbody = [
          sym("if"),
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (exp + 1n)],
          armbody0,
          [sym("__xa_b_error"), "Match error: corrupted ADT arity"]
        ];
        const arm = [[tagk], armbody];
        return xaMacAdtBuildArms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, cons(arm, arms));
      } else {
        const cr = xaMacAdtSubchainLoop(reverse(subs), vsym, stbl, gid, elsebody);
        const armbody = [
          sym("if"),
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (exp + 1n)],
          head(cr),
          [sym("__xa_b_error"), "Match error: corrupted ADT arity"]
        ];
        const arm = [[tagk], armbody];
        return xaMacAdtBuildArms(tail(vmeta), vcls, vsym, stbl, elsebody, tail(cr), cons(arm, arms));
      }
    }
  }
}

/** Pushes `or`-pattern alternatives onto the duplicate-variable checker worklist, capping expansion at 64 branches. */
export function xaMacPatDupPushOr(args: unknown, rem: unknown, seen: unknown, alts: unknown, brcnt: unknown): unknown {
  if ((args === null)) {
    return cons(alts, brcnt);
  } else {
    const nb = (brcnt + 1n);
    if ((nb > 64n)) {
      throw new Error("Match error: pattern or-expansion limit exceeded");
    } else {
      return xaMacPatDupPushOr(tail(args), rem, seen, cons(cons(cons(head(args), rem), seen), alts), nb);
    }
  }
}

/** Explicit-stack checker verifying no match pattern binds the same variable twice along any `or` path. */
export function xaMacPatDupLoop(stk: unknown, seen: unknown, alts: unknown, allowAdt: unknown, stbl: unknown, brcnt: unknown, orsteps: unknown, steps: unknown): unknown {
  if ((steps > 65536n)) {
    throw new Error("Match pattern complexity limit exceeded");
  } else {
    const nsteps = (steps + 1n);
    if ((stk === null)) {
      if ((alts === null)) {
        return true;
      } else {
        const nx = head(alts);
        return xaMacPatDupLoop(head(nx), tail(nx), tail(alts), allowAdt, stbl, brcnt, orsteps, nsteps);
      }
    } else {
      const p = head(stk);
      const rem = tail(stk);
      if (al_truthy((
        al_truthy(xaMacPatIsVarP(p))
          ? (
            al_truthy(allowAdt)
              ? al_bool((xaSbHasP(("__data_var:" + stringDowncase(al_str(p))), stbl) === null))
              : true
          )
          : null
      ))) {
        const nm = al_str(p);
        const low = stringDowncase(nm);
        if ((!(xaSbHasP(low, seen) === null))) {
          throw new Error(("Match error: duplicate pattern variable " + nm));
        } else {
          return xaMacPatDupLoop(rem, xaAvlPut(low, true, seen), alts, allowAdt, stbl, brcnt, orsteps, nsteps);
        }
      } else if ((pairp(p) === null)) {
        return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps);
      } else {
        const hd = head(p);
        if ((symbolp(hd) === null)) {
          return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps);
        } else {
          const hn = stringDowncase(al_str(hd));
          if ((xaProperListP(tail(p)) === null)) {
            throw new Error((al_equal(hn, "or") ? "match: invalid or pattern" : "match: invalid pattern list"));
          } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
            return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps);
          } else if (al_equal(hn, "or")) {
            const nos = (orsteps + 1n);
            if ((nos > 512n)) {
              throw new Error("Match error: pattern or-expansion limit exceeded");
            } else if ((tail(p) === null)) {
              return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, nos, nsteps);
            } else {
              const pr = xaMacPatDupPushOr(tail(tail(p)), rem, seen, alts, brcnt);
              return xaMacPatDupLoop(cons(head(tail(p)), rem), seen, head(pr), allowAdt, stbl, tail(pr), nos, nsteps);
            }
          } else {
            return xaMacPatDupLoop(xaRevPrepend(tail(p), rem), seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps);
          }
        }
      }
    }
  }
}

/** Enforces duplicate-variable and `or`-variable-consistency invariants across every clause of a `match`. */
export function xaMacCheckClauseDups(scls: unknown, allowAdt: unknown, stbl: unknown): unknown {
  if ((scls === null)) {
    return true;
  } else {
    const cl = head(scls);
    const _ok = (pairp(cl) ? xaMacPatDupLoop([head(cl)], null, null, allowAdt, stbl, 1n, 0n, 0n) : true);
    const _orok = (pairp(cl) ? xaMacCheckOrVarsPat(head(cl), allowAdt, stbl) : true);
    return xaMacCheckClauseDups(tail(scls), allowAdt, stbl);
  }
}

/** Tests whether an ADT `or`-pattern spans more than one variant, disabling single-variant `case` grouping. */
export function xaMacAdtOrMultiP(alts: unknown, seen: unknown): unknown {
  if ((alts === null)) {
    return null;
  } else {
    const p = head(alts);
    if ((pairp(p) && symbolp(head(p)))) {
      const hn = stringDowncase(al_str(head(p)));
      if (al_equal(hn, "or")) {
        return xaMacAdtOrMultiP(xaAppendFast(tail(p), tail(alts)), seen);
      } else if ((seen === null)) {
        return xaMacAdtOrMultiP(tail(alts), hn);
      } else if (al_equal(hn, seen)) {
        return xaMacAdtOrMultiP(tail(alts), seen);
      } else {
        return true;
      }
    } else if (symbolp(p)) {
      const sn = stringDowncase(al_str(p));
      if ((seen === null)) {
        return xaMacAdtOrMultiP(tail(alts), sn);
      } else if (al_equal(sn, seen)) {
        return xaMacAdtOrMultiP(tail(alts), seen);
      } else {
        return true;
      }
    } else {
      return true;
    }
  }
}

/** Forces sequential lowering when grouping an OR arm by tag could change its guard or alternative order. */
export function xaMacAdtNeedsSequentialOrP(vcls: unknown, stbl: unknown): unknown {
  if ((vcls === null)) {
    return null;
  } else {
    const pat = nth(0n, head(vcls));
    if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(al_str(head(pat))), "or"))) {
      if ((al_truthy(nth(1n, head(vcls))) || al_truthy(xaMacAdtOrMultiP(tail(pat), null)))) {
        return true;
      } else {
        return xaMacAdtNeedsSequentialOrP(tail(vcls), stbl);
      }
    } else {
      return xaMacAdtNeedsSequentialOrP(tail(vcls), stbl);
    }
  }
}

/** Counts unquoted occurrences of a placeholder symbol to check whether `case` arms fall back to the `else` expression. */
export function xaMacCountSymLoop(stk: unknown, target: unknown, cnt: unknown): unknown {
  if ((stk === null)) {
    return cnt;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (al_eq(e, target)) {
      return xaMacCountSymLoop(rem, target, (cnt + 1n));
    } else if (pairp(e)) {
      const hd = head(e);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
        return xaMacCountSymLoop(rem, target, cnt);
      } else {
        return xaMacCountSymLoop(cons(head(e), cons(tail(e), rem)), target, cnt);
      }
    } else {
      return xaMacCountSymLoop(rem, target, cnt);
    }
  }
}

/** Explicit-stack rewriter substituting the `else` placeholder symbol inside generated ADT `case` arms. */
export function xaMacSubstSymEval(expr: unknown, target: unknown, rep: unknown, kstk: unknown): unknown {
  if (al_eq(expr, target)) {
    return xaMacSubstSymCont(rep, target, rep, kstk);
  } else if (pairp(expr)) {
    const hd = head(expr);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
      return xaMacSubstSymCont(expr, target, rep, kstk);
    } else {
      return xaMacSubstSymEval(hd, target, rep, cons([0n, tail(expr)], kstk));
    }
  } else {
    return xaMacSubstSymCont(expr, target, rep, kstk);
  }
}

/** Continuation step of `xa-mac-subst-sym-eval` rebuilding cons cells bottom-up. */
export function xaMacSubstSymCont(val: unknown, target: unknown, rep: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    if (al_equal(head(fr), 0n)) {
      return xaMacSubstSymEval(nth(1n, fr), target, rep, cons([1n, val], rem));
    } else {
      return xaMacSubstSymCont(cons(nth(1n, fr), val), target, rep, rem);
    }
  }
}

/**
 * Main `match` macro expander: validates patterns, checks ADT exhaustiveness, and emits a tag `case` table
 * or `if` chain.
 */
export function xaMacExpandMatch(scrut: unknown, clauses: unknown, stbl: unknown, gid: unknown): unknown {
  const scls0 = xaMacSplitAllClauses(clauses, null);
  const adt = xaMacAdtDetect(clauses, stbl);
  const allowAdt = ((!(adt === null)) ? true : xaMacHasAnyAdtP(clauses, stbl));
  const _dup = xaMacCheckClauseDups(scls0, allowAdt, stbl);
  const gp = xaMacGensym(gid);
  const vsym = head(gp);
  const gid1 = tail(gp);
  const res = (
    (adt === null)
      ? (() => {
        const cr = xaMacMatchSclsLoop(reverse(scls0), vsym, allowAdt, stbl, gid1, null);
        return cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr));
      })()
      : (() => {
        const tname = head(adt);
        const vmeta = nth(1n, adt);
        const scls = xaMacAdtNormScls(scls0, null);
        const vres = xaMacAdtValidateScls(scls, tname, stbl, null, null, null, null, true);
        const seen = nth(0n, vres);
        const haswild = nth(1n, vres);
        const canjtbl = nth(2n, vres);
        const targs = xaMacScrutTargs(scrut, tname, stbl);
        const _ok = ((haswild === null) ? xaMacAdtCheckExhaust(vmeta, seen, tname, scls, targs, stbl) : true);
        const sp = (al_truthy(canjtbl) ? xaMacAdtSplitWilds(scls, stbl, null) : null);
        if (((canjtbl === null) || al_truthy(xaMacAdtNeedsSequentialOrP(head(sp), stbl)))) {
          const cr = xaMacMatchSclsLoop(reverse(scls), vsym, true, stbl, gid1, (al_truthy(haswild) ? null : [sym("__xa_b_error"), "Match failure"]));
          return cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr));
        } else {
          const vcls = head(sp);
          const wcls = tail(sp);
          const egp = xaMacGensym(gid1);
          const esym = head(egp);
          const ar = xaMacAdtBuildArms(vmeta, vcls, vsym, stbl, esym, tail(egp), null);
          const scnt = xaMacCountSymLoop([head(ar)], esym, 0n);
          if (((scnt > 0n) && (!(wcls === null)))) {
            const cr = xaMacMatchSclsLoop(reverse(scls), vsym, true, stbl, tail(egp), (al_truthy(haswild) ? null : [sym("__xa_b_error"), "Match failure"]));
            return cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr));
          } else {
            const er = (
              (wcls === null)
                ? cons([sym("__xa_b_error"), "Match failure"], tail(ar))
                : xaMacMatchSclsLoop(reverse(wcls), vsym, true, stbl, tail(ar), (al_truthy(haswild) ? null : [sym("__xa_b_error"), "Match failure"]))
            );
            const elsebody = head(er);
            const arms2 = (al_equal(scnt, 0n) ? head(ar) : xaMacSubstSymEval(head(ar), esym, elsebody, null));
            const tagexpr = [
              sym("if"),
              [sym("and"), [sym("__xa_b_vecp"), vsym], [sym("__xa_b_fx>="), [sym("__xa_b_vec-len"), vsym], 1n]],
              [sym("__xa_b_vec-ref"), vsym, 0n],
              -1n
            ];
            const caseexpr = cons(sym("case"), cons(tagexpr, xaAppendFast(arms2, [[sym("else"), elsebody]])));
            return cons([sym("let"), [[vsym, scrut]], caseexpr], tail(er));
          }
        }
      })()
  );
  const _chk = xaMacSbxChk(head(res), stbl);
  return res;
}

/** Explicit-stack continuation helper recursively macro-expanding every element of a list. */
export function xaMacRwList(xs: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((xs === null)) {
    return xaMacRwCont(null, kstk, stbl, gid);
  } else {
    return xaMacRwEval(head(xs), cons([0n, null, tail(xs)], kstk), stbl, gid);
  }
}

/** Explicit-stack continuation helper macro-expanding `case` clause bodies while leaving key datums intact. */
export function xaMacRwClauses(cls: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((cls === null)) {
    return xaMacRwCont(null, kstk, stbl, gid);
  } else {
    const cl0 = head(cls);
    return xaMacRwList(tail(cl0), cons([4n, null, tail(cls), head(cl0)], kstk), stbl, gid);
  }
}

/**
 * Validates a typed `let`/`let*` binder `((x T) init)` and returns `(unique-base . raw-type)` so macro
 * expansion preserves the declared type for `xa-gtyp-*` checking.
 */
export function xaMacRwBndTypeIn(b: unknown, stbl: unknown): unknown {
  if ((pairp(b) && pairp(head(b)))) {
    const lhs = head(b);
    if (((symbolp(head(lhs)) === null) || (pairp(tail(lhs)) === null) || (!(tail(tail(lhs)) === null)))) {
      throw new Error("Invalid typed binding in let/let*");
    } else {
      const rawt = nth(1n, lhs);
      const _vchk = xaChkNotValuesType(rawt);
      const fntp = (
        (stbl === null)
          ? null
          : (() => {
            const h = xaAvlGet("__fn_tparams", stbl);
            if ((h === null)) {
              return null;
            } else {
              return tail(h);
            }
          })()
      );
      const _chk = xaNormTypeValIn(rawt, stbl, null, fntp, true);
      const utyp = (al_truthy(xaTypeIsUniqueP(rawt)) ? xaTypeUniqueBase(rawt) : null);
      return cons(utyp, rawt);
    }
  } else {
    return null;
  }
}

/** Validates a typed `let`/`let*` binder `((x T) init)` and returns the base container name when `T` is `!T`. */
export function xaMacRwBndUniqueIn(b: unknown, stbl: unknown): unknown {
  const ti = xaMacRwBndTypeIn(b, stbl);
  if ((ti === null)) {
    return null;
  } else {
    return head(ti);
  }
}

/**
 * Explicit-stack macro rewriter for `let`/`let*` that strips/checks binder types and tags `!T` bindings
 * with `__xa_uniq`.
 */
export function xaMacRwLet(hd: unknown, args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  if ((bnds === null)) {
    return xaMacRwList(body, cons([1n, [hd, null]], kstk), stbl, gid);
  } else {
    const b0 = head(bnds);
    return xaMacRwEval(nth(1n, b0), cons([2n, hd, null, tail(bnds), body, xaMacBndVar(b0), xaMacRwBndTypeIn(b0, stbl)], kstk), stbl, gid);
  }
}

/** Explicit-stack macro rewriter expanding all test and body expressions of a `cond` form. */
export function xaMacRwCond(hd: unknown, args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((args === null)) {
    return xaMacRwCont([hd], kstk, stbl, gid);
  } else {
    const k1 = cons([1n, [hd]], kstk);
    return xaMacRwList(head(args), cons([3n, null, tail(args)], k1), stbl, gid);
  }
}

/** Parses `recv-match` clauses (patterns, `:when` guards, and final `((:after ms) ...)` timeout) with syntax checks. */
export function xaMacParseRecvRaw(clauses: unknown, seenAfter: unknown, pcls: unknown, afterSpec: unknown): unknown {
  if ((clauses === null)) {
    if (((pcls === null) && (seenAfter === null))) {
      throw new Error("recv-match: expected at least one clause");
    } else {
      return [reverse(pcls), seenAfter, afterSpec];
    }
  } else if ((pairp(clauses) === null)) {
    throw new Error("Malformed recv-match: improper argument list");
  } else {
    const cl = head(clauses);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null))) {
      throw new Error("recv-match: invalid clause");
    } else if (al_truthy(seenAfter)) {
      throw new Error("recv-match: :after clause must be last");
    } else {
      const c0 = head(cl);
      if ((symbolp(c0) && al_equal(stringDowncase(al_str(c0)), ":after"))) {
        throw new Error("recv-match: :after clause must be ((:after timeout-ms) body...)");
      } else if ((pairp(c0) && symbolp(head(c0)) && al_equal(stringDowncase(al_str(head(c0))), ":after"))) {
        if (((pairp(tail(c0)) === null) || (!(tail(tail(c0)) === null)))) {
          throw new Error("recv-match: :after expects 1 timeout expression");
        } else {
          return xaMacParseRecvRaw(tail(clauses), true, pcls, cons(nth(1n, c0), tail(cl)));
        }
      } else {
        const crest = tail(cl);
        if ((pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(al_str(head(crest))), ":when"))) {
          if ((pairp(tail(crest)) === null)) {
            throw new Error("recv-match: :when expects guard expression");
          } else {
            const item = [xaMacNormTopElse(c0), true, nth(1n, crest), tail(tail(crest))];
            return xaMacParseRecvRaw(tail(clauses), null, cons(item, pcls), afterSpec);
          }
        } else {
          const item = [xaMacNormTopElse(c0), null, true, crest];
          return xaMacParseRecvRaw(tail(clauses), null, cons(item, pcls), afterSpec);
        }
      }
    }
  }
}

/** Encodes parsed `recv-match` clauses as pseudo-clauses so `xa-mac-rw-clauses` expands guards and bodies uniformly. */
export function xaMacRecvToClausesLoop(pcls: unknown, acc: unknown): unknown {
  if ((pcls === null)) {
    return reverse(acc);
  } else {
    const cl = head(pcls);
    const enc = cons([head(cl), nth(1n, cl)], cons(nth(2n, cl), nth(3n, cl)));
    return xaMacRecvToClausesLoop(tail(pcls), cons(enc, acc));
  }
}

/** Appends any `:after` timeout arm under `__xa_after_tag` onto the encoded `recv-match` clause list. */
export function xaMacRecvToClauses(parsed: unknown): unknown {
  const base = xaMacRecvToClausesLoop(head(parsed), null);
  if (al_truthy(nth(1n, parsed))) {
    return xaAppendFast(base, [cons([sym("__xa_after_tag")], nth(2n, parsed))]);
  } else {
    return base;
  }
}

/** Scans `recv-match` pattern heads for ADT variants to enable ADT pattern matching on mailbox messages. */
export function xaMacAdtDetectRecv(pcls: unknown, stbl: unknown): unknown {
  if ((pcls === null)) {
    return null;
  } else {
    const cl = head(pcls);
    const hit = xaMacAdtDetectPat([head(head(cl))], stbl);
    if ((hit === null)) {
      return xaMacAdtDetectRecv(tail(pcls), stbl);
    } else {
      return hit;
    }
  }
}

/** Separates expanded `recv-match` pattern clauses from the optional `__xa_after_tag` timeout arm. */
export function xaMacRecvSplitAfter(rws: unknown, pacc: unknown): unknown {
  if ((rws === null)) {
    return [reverse(pacc), null, null];
  } else {
    const cl = head(rws);
    if (al_equal(head(head(cl)), sym("__xa_after_tag"))) {
      return [reverse(pacc), true, tail(cl)];
    } else {
      return xaMacRecvSplitAfter(tail(rws), cons(cl, pacc));
    }
  }
}

/** Emits the AST loop restoring skipped message envelopes to the actor stash in original arrival order. */
export function xaMacRecvStashExpr(qsym: unknown, sksym: unknown): unknown {
  return [
    sym("progn"),
    [
      sym("__xa_while"),
      [sym("__xa_b_pairp"), sksym],
      [
        sym("progn"),
        [sym("__xa_setq"), qsym, [sym("__xa_b_cons"), [sym("__xa_b_car"), sksym], qsym]],
        [sym("__xa_setq"), sksym, [sym("__xa_b_cdr"), sksym]]
      ]
    ],
    [sym("__xa_recv_stash_put"), qsym]
  ];
}

/**
 * Wraps a `recv-match` `:when` guard: installs the skipped, peeked and remaining stash envelopes in `TLS[65480]` FIFO
 * order (enveloping an MPSC message once), then reconciles the post-guard stash purely by envelope identity. The
 * installed view is cached in the view symbol (rsyms 10) and reused while it stays exact (skipping a message keeps
 * its content), so a scan of N messages whose guards all run builds the view once instead of N times.
 */
export function xaMacRecvGuardWrap(rguard: unknown, rsyms: unknown, gid: unknown): unknown {
  const mgsym = nth(0n, rsyms);
  const qsym = nth(1n, rsyms);
  const sksym = nth(2n, rsyms);
  const stlsym = nth(5n, rsyms);
  const q0oksym = nth(7n, rsyms);
  const mesym = nth(9n, rsyms);
  const vwsym = nth(10n, rsyms);
  const g0 = xaMacGensym(gid);
  const accsym = head(g0);
  const g1 = xaMacGensym(tail(g0));
  const tmpsym = head(g1);
  const g2 = xaMacGensym(tail(g1));
  const savedsym = head(g2);
  const g3 = xaMacGensym(tail(g2));
  const gvsym = head(g3);
  const g4 = xaMacGensym(tail(g3));
  const postsym = head(g4);
  const g5 = xaMacGensym(tail(g4));
  const sfsym = head(g5);
  const g6 = xaMacGensym(tail(g5));
  const cursym = head(g6);
  const g7 = xaMacGensym(tail(g6));
  const nsksym = head(g7);
  const buildSaved = [
    sym("let"),
    [[accsym, [sym("__xa_b_cons"), mesym, qsym]], [tmpsym, sksym]],
    [
      sym("__xa_while"),
      [sym("__xa_b_pairp"), tmpsym],
      [
        sym("progn"),
        [sym("__xa_setq"), accsym, [sym("__xa_b_cons"), [sym("__xa_b_car"), tmpsym], accsym]],
        [sym("__xa_setq"), tmpsym, [sym("__xa_b_cdr"), tmpsym]]
      ]
    ],
    accsym
  ];
  const reconcile = [
    sym("let"),
    [[sfsym, savedsym], [cursym, postsym], [nsksym, null]],
    [sym("__xa_setq"), q0oksym, null],
    [sym("__xa_setq"), vwsym, null],
    [
      sym("__xa_while"),
      [
        sym("and"),
        [sym("__xa_b_pairp"), cursym],
        [sym("__xa_b_not"), [sym("__xa_b_eq"), [sym("__xa_b_car"), sfsym], mesym]]
      ],
      [
        sym("if"),
        [sym("__xa_b_eq"), [sym("__xa_b_car"), cursym], [sym("__xa_b_car"), sfsym]],
        [
          sym("progn"),
          [sym("__xa_setq"), nsksym, [sym("__xa_b_cons"), [sym("__xa_b_car"), cursym], nsksym]],
          [sym("__xa_setq"), cursym, [sym("__xa_b_cdr"), cursym]],
          [sym("__xa_setq"), sfsym, [sym("__xa_b_cdr"), sfsym]]
        ],
        [sym("__xa_setq"), sfsym, [sym("__xa_b_cdr"), sfsym]]
      ]
    ],
    [sym("__xa_setq"), sksym, nsksym],
    [
      sym("if"),
      [sym("and"), [sym("__xa_b_pairp"), cursym], [sym("__xa_b_eq"), [sym("__xa_b_car"), cursym], mesym]],
      [sym("__xa_setq"), qsym, [sym("__xa_b_cdr"), cursym]],
      [sym("progn"), [sym("__xa_setq"), stlsym, true], [sym("__xa_setq"), qsym, cursym]]
    ]
  ];
  const wrapped = [
    sym("progn"),
    [sym("if"), mesym, null, [sym("__xa_setq"), mesym, [sym("__xa_b_cons"), mgsym, null]]],
    [
      sym("let"),
      [[savedsym, [sym("progn"), [sym("if"), vwsym, null, [sym("__xa_setq"), vwsym, buildSaved]], vwsym]]],
      [sym("__xa_recv_stash_put"), savedsym],
      [
        sym("let"),
        [[gvsym, rguard]],
        [
          sym("let"),
          [[postsym, [sym("__xa_recv_stash_take")]]],
          [sym("if"), [sym("__xa_b_eq"), postsym, savedsym], null, reconcile]
        ],
        gvsym
      ]
    ]
  ];
  return cons(wrapped, tail(g7));
}

/** Checks whether any parsed `recv-match` pattern clause carries a `:when` guard. */
export function xaMacRecvHasGuardP(pcls: unknown): unknown {
  if ((pcls === null)) {
    return null;
  } else if (al_truthy(nth(1n, head(head(pcls))))) {
    return true;
  } else {
    return xaMacRecvHasGuardP(tail(pcls));
  }
}

/** Returns list of pattern variable symbols for a `recv-match` pattern. */
export function xaMacRecvPvars(pat: unknown, allowAdt: unknown, stbl: unknown): unknown {
  return xaMacStrsToSyms(reverse(xaMacAvlValsStk([xaMacPatFlatVarsLoop([pat], allowAdt, stbl, null)], null)), null);
}

/** Generates gensym capture temporaries for each pattern variable. */
export function xaMacRecvGenCaps(pvars: unknown, gid: unknown, acc: unknown): unknown {
  if ((pvars === null)) {
    return cons(reverse(acc), gid);
  } else {
    const g = xaMacGensym(gid);
    return xaMacRecvGenCaps(tail(pvars), tail(g), cons(head(g), acc));
  }
}

/** Builds `__xa_setq` capture chain copying pattern variables into their capture temps. */
export function xaMacRecvCapSetqs(pvars: unknown, caps: unknown, acc: unknown): unknown {
  if ((pvars === null)) {
    return reverse(acc);
  } else {
    return xaMacRecvCapSetqs(tail(pvars), tail(caps), cons([sym("__xa_setq"), head(caps), head(pvars)], acc));
  }
}

/** Accumulates `(cap nil)` let-bindings for capture temporaries. */
export function xaMacRecvAccCapbnds(caps: unknown, acc: unknown): unknown {
  if ((caps === null)) {
    return acc;
  } else {
    return xaMacRecvAccCapbnds(tail(caps), cons([head(caps), null], acc));
  }
}

/** Zips pattern variable symbols and capture temps into `((v1 cap1) ...)` let-bindings. */
export function xaMacRecvZipBnds(pvars: unknown, caps: unknown, acc: unknown): unknown {
  if ((pvars === null)) {
    return reverse(acc);
  } else {
    return xaMacRecvZipBnds(tail(pvars), tail(caps), cons([head(pvars), head(caps)], acc));
  }
}

/** Wraps a clause body in a `let` rebinding pattern variables from their capture temporaries. */
export function xaMacRecvRebindBody(pvars: unknown, caps: unknown, bexpr: unknown): unknown {
  if ((pvars === null)) {
    return bexpr;
  } else {
    return [sym("let"), xaMacRecvZipBnds(pvars, caps, null), bexpr];
  }
}

/** Tail-recursively folds reversed dispatch entries into an `if`-chain dispatching on `armsym`. */
export function xaMacRecvBuildDispatchLoop(rdinfo: unknown, armsym: unknown, acc: unknown): unknown {
  if ((rdinfo === null)) {
    return acc;
  } else {
    const entry = head(rdinfo);
    const aidx = head(entry);
    const pvars = nth(1n, entry);
    const caps = nth(2n, entry);
    const bexpr = nth(3n, entry);
    const rbody = xaMacRecvRebindBody(pvars, caps, bexpr);
    return xaMacRecvBuildDispatchLoop(tail(rdinfo), armsym, [sym("if"), [sym("__xa_b_eq"), armsym, aidx], rbody, acc]);
  }
}

/**
 * Builds an `if`-chain dispatching on `armsym` to evaluate each clause body in tail position.
 * When `has-fb` is nil, the last arm becomes the unconditional else branch (no dead-nil residual).
 */
export function xaMacRecvBuildDispatch(dinfo: unknown, armsym: unknown, hasFb: unknown, fallback: unknown): unknown {
  if ((dinfo === null)) {
    return fallback;
  } else {
    const rd = reverse(dinfo);
    if (al_truthy(hasFb)) {
      return xaMacRecvBuildDispatchLoop(rd, armsym, fallback);
    } else {
      const lastE = head(rd);
      const lastBody = xaMacRecvRebindBody(nth(1n, lastE), nth(2n, lastE), nth(3n, lastE));
      return xaMacRecvBuildDispatchLoop(tail(rd), armsym, lastBody);
    }
  }
}

/**
 * Compiles `recv-match` arms with TCO: pattern tests capture variables and set an arm index inside the loop,
 * then clause bodies execute in tail position after the loop via dispatch on the arm index.
 */
export function xaMacRecvClausesLoop(rcls: unknown, rsyms: unknown, anyG: unknown, allowAdt: unknown, stbl: unknown, gid: unknown, acc: unknown, aidx: unknown, dacc: unknown, capbnds: unknown): unknown {
  if ((rcls === null)) {
    const mexpr = ((acc === null) ? null : ((tail(acc) === null) ? head(acc) : cons(sym("or"), acc)));
    return [mexpr, gid, reverse(dacc), reverse(capbnds)];
  } else {
    const mgsym = nth(0n, rsyms);
    const qsym = nth(1n, rsyms);
    const sksym = nth(2n, rsyms);
    const rssym = nth(3n, rsyms);
    const dnsym = nth(4n, rsyms);
    const stlsym = nth(5n, rsyms);
    const q0sym = nth(6n, rsyms);
    const q0oksym = nth(7n, rsyms);
    const fromqsym = nth(8n, rsyms);
    const cl = head(rcls);
    const hdr = head(cl);
    const pat = head(hdr);
    const hasg = nth(1n, hdr);
    const rguard0 = head(tail(cl));
    const rbody = tail(tail(cl));
    const _dup = xaMacPatDupLoop([pat], null, null, allowAdt, stbl, 1n, 0n, 0n);
    const _orok = xaMacCheckOrVarsPat(pat, allowAdt, stbl);
    const bexpr0 = xaMacMkProgn(rbody);
    const pvars = xaMacRecvPvars(pat, allowAdt, stbl);
    const gc = xaMacRecvGenCaps(pvars, gid, null);
    const caps = head(gc);
    const gid1 = tail(gc);
    const capSetqs = xaMacRecvCapSetqs(pvars, caps, null);
    const act = cons(
      sym("progn"),
      cons(
        [
          sym("if"),
          [sym("and"), [sym("__xa_b_not"), fromqsym], q0oksym],
          [sym("__xa_recv_stash_put"), q0sym],
          xaMacRecvStashExpr(qsym, sksym)
        ],
        xaAppendFast(capSetqs, [[sym("__xa_setq"), rssym, aidx], [sym("__xa_setq"), dnsym, true], true])
      )
    );
    const gw = (al_truthy(hasg) ? xaMacRecvGuardWrap(rguard0, rsyms, gid1) : cons(rguard0, gid1));
    const mr = xaMacMatchClauseOne(pat, hasg, head(gw), act, mgsym, allowAdt, stbl, tail(gw), null);
    const clExpr = (al_truthy(anyG) ? [sym("if"), stlsym, null, head(mr)] : head(mr));
    const dentry = [aidx, pvars, caps, bexpr0];
    const newCapbnds = xaMacRecvAccCapbnds(caps, capbnds);
    return xaMacRecvClausesLoop(tail(rcls), rsyms, anyG, allowAdt, stbl, tail(mr), cons(clExpr, acc), (aidx + 1n), cons(dentry, dacc), newCapbnds);
  }
}

/**
 * Emits the guarded `recv-match` mailbox drain run after each blocking pull: it invalidates the cached guard view and
 * moves up to 64 + (messages drained so far) further already-queued messages into the scan queue as envelopes, so the
 * view is rebuilt once per batch rather than once per message. Draining stops at an empty mailbox (never blocks).
 */
export function xaMacRecvDrainExprs(qsym: unknown, q0oksym: unknown, vwsym: unknown, dtsym: unknown, dasym: unknown, dcsym: unknown, dmsym: unknown, dgsym: unknown): unknown {
  return [
    [sym("__xa_setq"), vwsym, null],
    [
      sym("let"),
      [[dasym, null], [dcsym, 0n], [dmsym, true]],
      [
        sym("__xa_while"),
        dmsym,
        [
          sym("if"),
          [sym("__xa_b_fx<"), dcsym, [sym("__xa_b_fx+"), dtsym, 64n]],
          [
            sym("let"),
            [[dgsym, [sym("__xa_recv_mbox_raw"), 0n]]],
            [
              sym("if"),
              [sym("__xa_b_null"), dgsym],
              [sym("__xa_setq"), dmsym, null],
              [
                sym("progn"),
                [
                  sym("__xa_setq"),
                  dasym,
                  [sym("__xa_b_cons"), [sym("__xa_b_cons"), [sym("__xa_b_cdr"), dgsym], null], dasym]
                ],
                [sym("__xa_setq"), dcsym, [sym("__xa_b_fx+"), dcsym, 1n]]
              ]
            ]
          ],
          [sym("__xa_setq"), dmsym, null]
        ]
      ],
      [
        sym("if"),
        [sym("__xa_b_null"), dasym],
        null,
        [
          sym("progn"),
          [sym("__xa_setq"), qsym, [sym("__xa_b_reverse"), dasym]],
          [sym("__xa_setq"), q0oksym, null],
          [sym("__xa_setq"), dtsym, [sym("__xa_b_fx+"), dtsym, dcsym]]
        ]
      ]
    ]
  ];
}

/**
 * Lowers `recv-match` into an actor mailbox-scanning `__xa_while` loop with TCO: clause bodies execute in tail
 * position after the loop via arm-index dispatch, enabling self-recursive actor loops without stack overflow.
 */
export function xaMacExpandRecvMatch(rws: unknown, stbl: unknown, gid: unknown): unknown {
  const sp = xaMacRecvSplitAfter(rws, null);
  const pcls = head(sp);
  const hasafter = nth(1n, sp);
  const aspec = nth(2n, sp);
  const anyG = xaMacRecvHasGuardP(pcls);
  const allowAdt = ((!(xaMacAdtDetectRecv(pcls, stbl) === null)) ? true : xaMacHasAnyAdtRecv(pcls, stbl));
  const g0 = xaMacGensym(gid);
  const dlsym = head(g0);
  const g1 = xaMacGensym(tail(g0));
  const q0sym = head(g1);
  const g2 = xaMacGensym(tail(g1));
  const qsym = head(g2);
  const g3 = xaMacGensym(tail(g2));
  const q0oksym = head(g3);
  const g4 = xaMacGensym(tail(g3));
  const fromqsym = head(g4);
  const g5 = xaMacGensym(tail(g4));
  const sksym = head(g5);
  const g6 = xaMacGensym(tail(g5));
  const rssym = head(g6);
  const g7 = xaMacGensym(tail(g6));
  const dnsym = head(g7);
  const g8 = xaMacGensym(tail(g7));
  const hvsym = head(g8);
  const g9 = xaMacGensym(tail(g8));
  const mgsym = head(g9);
  const g10 = xaMacGensym(tail(g9));
  const gotsym = head(g10);
  const g11 = xaMacGensym(tail(g10));
  const stlsym = head(g11);
  const g12 = xaMacGensym(tail(g11));
  const mesym = head(g12);
  const g13 = (al_truthy(anyG) ? xaMacGensym(tail(g12)) : g12);
  const vwsym = (al_truthy(anyG) ? head(g13) : null);
  const rsyms = [mgsym, qsym, sksym, rssym, dnsym, stlsym, q0sym, q0oksym, fromqsym, mesym, vwsym];
  const cr = xaMacRecvClausesLoop(reverse(pcls), rsyms, anyG, allowAdt, stbl, tail(g13), null, 1n, null, null);
  const matchExpr = head(cr);
  const gd0 = (al_truthy(anyG) ? xaMacGensym(nth(1n, cr)) : null);
  const dtsym = (al_truthy(anyG) ? head(gd0) : null);
  const gd1 = (al_truthy(anyG) ? xaMacGensym(tail(gd0)) : null);
  const dasym = (al_truthy(anyG) ? head(gd1) : null);
  const gd2 = (al_truthy(anyG) ? xaMacGensym(tail(gd1)) : null);
  const dcsym = (al_truthy(anyG) ? head(gd2) : null);
  const gd3 = (al_truthy(anyG) ? xaMacGensym(tail(gd2)) : null);
  const dmsym = (al_truthy(anyG) ? head(gd3) : null);
  const gd4 = (al_truthy(anyG) ? xaMacGensym(tail(gd3)) : null);
  const dgsym = (al_truthy(anyG) ? head(gd4) : null);
  const gidF = (al_truthy(anyG) ? tail(gd4) : nth(1n, cr));
  const dispatchInfo = nth(2n, cr);
  const captureBnds = nth(3n, cr);
  const ams = (al_truthy(hasafter) ? head(aspec) : null);
  const abody = (al_truthy(hasafter) ? xaMacMkProgn(tail(aspec)) : null);
  const afterFallback = (al_truthy(hasafter) ? abody : null);
  const dispatch = xaMacRecvBuildDispatch(dispatchInfo, rssym, hasafter, afterFallback);
  const toAct = [
    sym("progn"),
    [
      sym("__xa_recv_stash_put"),
      [
        sym("if"),
        q0oksym,
        q0sym,
        [sym("if"), [sym("__xa_b_null"), sksym], null, [sym("__xa_b_reverse"), sksym]]
      ]
    ],
    [sym("__xa_setq"), rssym, 0n],
    [sym("__xa_setq"), hvsym, null],
    [sym("__xa_setq"), dnsym, true]
  ];
  const popOrWait = [
    sym("if"),
    [sym("__xa_b_pairp"), qsym],
    [
      sym("progn"),
      [sym("__xa_setq"), mesym, [sym("__xa_b_car"), qsym]],
      [sym("__xa_setq"), mgsym, [sym("__xa_b_car"), mesym]],
      [sym("__xa_setq"), qsym, [sym("__xa_b_cdr"), qsym]],
      [sym("__xa_setq"), fromqsym, true],
      [sym("__xa_setq"), stlsym, null],
      [sym("__xa_setq"), hvsym, true]
    ],
    [
      sym("let"),
      [[gotsym, [sym("__xa_recv_mbox_raw"), dlsym]]],
      [
        sym("if"),
        [sym("__xa_b_null"), gotsym],
        toAct,
        xaAppendFast(
          [
            sym("progn"),
            [sym("__xa_setq"), mgsym, [sym("__xa_b_cdr"), gotsym]],
            [sym("__xa_setq"), mesym, null],
            [sym("__xa_setq"), fromqsym, null],
            [sym("__xa_setq"), stlsym, null],
            [sym("__xa_setq"), hvsym, true]
          ],
          (
            al_truthy(anyG)
              ? xaMacRecvDrainExprs(qsym, q0oksym, vwsym, dtsym, dasym, dcsym, dmsym, dgsym)
              : null
          )
        )
      ]
    ]
  ];
  const skipAct = [
    sym("progn"),
    [sym("if"), fromqsym, null, [sym("__xa_setq"), q0oksym, null]],
    [
      sym("__xa_setq"),
      sksym,
      [sym("__xa_b_cons"), [sym("if"), mesym, mesym, [sym("__xa_b_cons"), mgsym, null]], sksym]
    ]
  ];
  const disp = (
    (matchExpr === null)
      ? skipAct
      : [sym("if"), matchExpr, null, (al_truthy(anyG) ? [sym("if"), stlsym, null, skipAct] : skipAct)]
  );
  const wloop = [
    sym("__xa_while"),
    [sym("__xa_b_not"), dnsym],
    [sym("progn"), popOrWait, [sym("if"), hvsym, disp, null]]
  ];
  const form = [
    sym("let"),
    [[dlsym, [sym("__xa_recv_deadline"), ams]], [q0sym, [sym("__xa_recv_stash_take")]]],
    [
      sym("let"),
      xaAppendFast(
        [
          [qsym, q0sym],
          [q0oksym, true],
          [fromqsym, null],
          [sksym, null],
          [dnsym, null],
          [rssym, null],
          [hvsym, null],
          [mgsym, null],
          [mesym, null],
          [stlsym, null]
        ],
        xaAppendFast((al_truthy(anyG) ? [[vwsym, q0sym], [dtsym, 0n]] : null), captureBnds)
      ),
      wloop,
      dispatch
    ]
  ];
  const _chk = xaMacSbxChk(form, stbl);
  return cons(form, gidF);
}

/** Validates `par-let` binding list shapes and any typed/`!T` binder annotations before thunk generation. */
export function xaMacParValidateBnds(bnds: unknown, stbl: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) ||
      (xaProperListP(b) === null) ||
      (pairp(tail(b)) === null) ||
      (!(tail(tail(b)) === null)))) {
      throw new Error("par-let: expected bindings and body");
    } else {
      const lhs = head(b);
      if (symbolp(lhs)) {
        return xaMacParValidateBnds(tail(bnds), stbl);
      } else if (pairp(lhs)) {
        const _chk = xaMacRwBndUniqueIn(b, stbl);
        return xaMacParValidateBnds(tail(bnds), stbl);
      } else {
        throw new Error("par-let: expected bindings and body");
      }
    }
  }
}

/** Wraps each `par-let` initializer in a zero-arg lambda thunk (preserving `__xa_uniq` wrappers) for `__xa_par_run`. */
export function xaMacParBuildThunks(lhss: unknown, vals: unknown, stbl: unknown, acc: unknown): unknown {
  if ((lhss === null)) {
    return reverse(acc);
  } else {
    const lhs = head(lhss);
    const val0 = head(vals);
    const tinfo = xaMacRwBndTypeIn([lhs, null], stbl);
    const tbody = ((tinfo === null) ? val0 : [sym("__xa_uniq"), head(tinfo), val0, [sym("quote"), tail(tinfo)]]);
    return xaMacParBuildThunks(tail(lhss), tail(vals), stbl, cons([sym("lambda"), null, tbody], acc));
  }
}

/** Builds `let` bindings extracting each `par-let` result via `__xa_par_ref` and re-applying `__xa_uniq` tags. */
export function xaMacParBuildExtracts(lhss: unknown, gsym: unknown, idx: unknown, stbl: unknown, acc: unknown): unknown {
  if ((lhss === null)) {
    return reverse(acc);
  } else {
    const lhs = head(lhss);
    const rawrhs = [sym("__xa_par_ref"), gsym, idx];
    const tinfo = xaMacRwBndTypeIn([lhs, null], stbl);
    const bvar = xaMacBndVar([lhs, null]);
    const vrhs = (
      (tinfo === null)
        ? rawrhs
        : [sym("__xa_uniq"), head(tinfo), rawrhs, [sym("quote"), tail(tinfo)]]
    );
    return xaMacParBuildExtracts(tail(lhss), gsym, (idx + 1n), stbl, cons([bvar, vrhs], acc));
  }
}

/** Explicit-stack macro rewriter lowering `par-let` into parallel thunk execution via `__xa_par_run`. */
export function xaMacRwParLet(args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if (((pairp(args) === null) ||
    (xaProperListP(args) === null) ||
    (pairp(tail(args)) === null) ||
    (xaProperListP(head(args)) === null))) {
    throw new Error("par-let: expected bindings and body");
  } else {
    const bnds = head(args);
    const body = tail(args);
    const _ok = xaMacParValidateBnds(bnds, stbl);
    if ((bnds === null)) {
      return xaMacRwList(body, cons([12n, null, null], kstk), stbl, gid);
    } else {
      const b0 = head(bnds);
      return xaMacRwEval(nth(1n, b0), cons([11n, null, tail(bnds), [head(b0)], body], kstk), stbl, gid);
    }
  }
}

/** Explicit-stack macro rewriter validating 1-arg `(future e)` and lowering it to `(__xa_future (lambda () e))`. */
export function xaMacRwFuture(args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if (((pairp(args) === null) || (xaProperListP(args) === null) || (!(tail(args) === null)))) {
    throw new Error("future expects 1 argument");
  } else {
    return xaMacRwEval(head(args), cons([10n], kstk), stbl, gid);
  }
}

/** Rejects special forms and macro/definition heads as `->>` pipeline steps (preserving One Reader parity). */
export function xaMacThreadBadHeadP(hn: unknown): unknown {
  return xaStrIn(hn, "quote", "__xa_vec_lit", "if", "cond", "case", "match", "recv-match", "let", "let*", "par-let", "mv-let", "bind", "lambda", "progn", "and", "or", "def", "defun", "def-", "defun-local", "struct", "defstruct", "data", "module", "import", "export", "setq", "defvar", "while", "with-arena", "catch-return", "return-val", "values", "future", "map", "->>", "quasiquote", "unquote", "unquote-splicing", "defmacro");
}

/** Validates every `->>` pipeline step is a callable symbol or proper list with a non-special-form head. */
export function xaChkShapeThreadSteps(steps: unknown): unknown {
  if ((steps === null)) {
    return true;
  } else {
    const st = head(steps);
    if (symbolp(st)) {
      if (((st === null) || al_truthy(xaMacThreadBadHeadP(stringDowncase(al_str(st)))))) {
        throw new Error(("Invalid ->> step: " + formatSexp(st)));
      } else {
        return xaChkShapeThreadSteps(tail(steps));
      }
    } else if ((pairp(st) && (xaChkPlen(st, 0n) > 0n))) {
      const shd = head(st);
      if ((pairp(shd) || (symbolp(shd) && (xaMacThreadBadHeadP(stringDowncase(al_str(shd))) === null)))) {
        return xaChkShapeThreadSteps(tail(steps));
      } else {
        throw new Error(("Invalid ->> step: " + formatSexp(st)));
      }
    } else {
      throw new Error(("Invalid ->> step: " + formatSexp(st)));
    }
  }
}

/** Appends the threaded temp after the shape pass has validated every pipeline step. */
export function xaMacThreadApply(step: unknown, tsym: unknown): unknown {
  if (symbolp(step)) {
    return [step, tsym];
  } else {
    return xaAppendFast(step, [tsym]);
  }
}

/** Builds the `let*` chain threading a single hygienic `__th_` variable left-to-right through `->>` steps. */
export function xaMacThreadBuild(steps: unknown, tsym: unknown, acc: unknown): unknown {
  if ((tail(steps) === null)) {
    return [sym("let*"), reverse(acc), xaMacThreadApply(head(steps), tsym)];
  } else {
    return xaMacThreadBuild(tail(steps), tsym, cons([tsym, xaMacThreadApply(head(steps), tsym)], acc));
  }
}

/** Expands `->>` thread-last pipelines with sandbox size checks and recursively expands the result. */
export function xaMacRwThread(args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if (((pairp(args) === null) || (xaProperListP(args) === null))) {
    throw new Error("Syntax error: ->> requires at least 1 argument");
  } else {
    const _chk = xaChkShapeThreadSteps(tail(args));
    if ((tail(args) === null)) {
      return xaMacRwEval(head(args), kstk, stbl, gid);
    } else {
      const gs = xaMacGensymPfx("__th_", gid);
      const tsym = head(gs);
      const gid1 = tail(gs);
      const form = xaMacThreadBuild(tail(args), tsym, [[tsym, head(args)]]);
      const _sbx = xaMacSbxChk(form, stbl);
      return xaMacRwEval(form, kstk, stbl, gid1);
    }
  }
}

/** Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding. */
export function xaQqConstP(e: unknown): unknown {
  return (
    al_bool((e === null)) ||
    (
      al_eq(e, true) ||
      (
        numberp(e) ||
        (
          stringp(e) ||
          (
            pairp(e) &&
            (al_eq(head(e), sym("quote")) && (pairp(tail(e)) && al_bool((tail(tail(e)) === null))))
          )
        )
      )
    )
  );
}

/** Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding. */
export function xaQqConstVal(e: unknown): unknown {
  if ((pairp(e) && al_eq(head(e), sym("quote")))) {
    return nth(1n, e);
  } else {
    return e;
  }
}

/**
 * Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
 * args) or `append`.
 */
export function xaQqMkCons(a: unknown, b: unknown): unknown {
  if ((al_truthy(xaQqConstP(a)) && al_truthy(xaQqConstP(b)))) {
    return [sym("quote"), cons(xaQqConstVal(a), xaQqConstVal(b))];
  } else if ((b === null)) {
    return [sym("list"), a];
  } else if ((pairp(b) && al_eq(head(b), sym("list")) && (xaListLen(tail(b)) < 64n))) {
    return cons(sym("list"), cons(a, tail(b)));
  } else if ((pairp(b) && al_eq(head(b), sym("list")))) {
    return [sym("append"), [sym("list"), a], b];
  } else if ((pairp(b) &&
    al_eq(head(b), sym("append")) &&
    pairp(tail(b)) &&
    pairp(tail(tail(b))) &&
    (tail(tail(tail(b))) === null) &&
    pairp(nth(1n, b)) &&
    al_eq(head(nth(1n, b)), sym("list")))) {
    if ((xaListLen(tail(nth(1n, b))) < 64n)) {
      return [sym("append"), cons(sym("list"), cons(a, tail(nth(1n, b)))), nth(2n, b)];
    } else {
      return [sym("append"), [sym("list"), a], b];
    }
  } else if ((pairp(b) && al_eq(head(b), sym("append")))) {
    return [sym("append"), [sym("list"), a], b];
  } else if ((pairp(b) &&
    al_eq(head(b), sym("quote")) &&
    pairp(tail(b)) &&
    (tail(tail(b)) === null) &&
    al_truthy(xaProperListP(nth(1n, b))))) {
    return [sym("append"), [sym("list"), a], b];
  } else {
    return [sym("cons"), a, b];
  }
}

/** Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand. */
export function xaQqOneArgP(tl: unknown): unknown {
  return (pairp(tl) && al_bool((tail(tl) === null)));
}

/** Converts a raw vector into a list of its elements for quasiquote lowering. */
export function xaQqVecToList(v: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaQqVecToList(v, (i - 1n), cons(al_vec_ref(v, i), acc));
  }
}

/**
 * Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
 * element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
 */
export function xaQqVecEval(elems: unknown, depth: unknown, kstk: unknown): unknown {
  if ((elems === null)) {
    return xaQqCont(null, kstk);
  } else {
    const el = head(elems);
    const rest = tail(elems);
    if ((al_equal(depth, 0n) &&
      pairp(el) &&
      symbolp(head(el)) &&
      al_equal(stringDowncase(al_str(head(el))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(el)) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else {
        return xaQqVecEval(rest, 0n, cons([2n, nth(1n, el)], kstk));
      }
    } else {
      return xaQqEval(el, depth, cons([5n, rest, depth], kstk));
    }
  }
}

/** Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates. */
export function xaQqEval(form: unknown, depth: unknown, kstk: unknown): unknown {
  if (vecp(form)) {
    return xaQqVecEval(xaQqVecToList(form, (al_len(form) - 1n), null), depth, cons([4n, null], kstk));
  } else if ((pairp(form) === null)) {
    const lit = (
      ((form === null) || al_eq(form, true) || numberp(form) || stringp(form))
        ? form
        : [sym("quote"), form]
    );
    return xaQqCont(lit, kstk);
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
      if ((xaProperListP(tl) === null)) {
        throw new Error("Malformed vector literal");
      } else {
        return xaQqVecEval(tl, depth, cons([4n, null], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed unquote: expects 1 argument");
      } else if (al_equal(depth, 0n)) {
        return xaQqCont(head(tl), kstk);
      } else {
        return xaQqEval(head(tl), (depth - 1n), cons([3n, sym("unquote")], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote-splicing"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else if (al_equal(depth, 0n)) {
        throw new Error("unquote-splicing (,@) only valid inside list quasiquote");
      } else {
        return xaQqEval(head(tl), (depth - 1n), cons([3n, sym("unquote-splicing")], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "quasiquote"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed quasiquote: expects 1 argument");
      } else {
        return xaQqEval(head(tl), (depth + 1n), cons([3n, sym("quasiquote")], kstk));
      }
    } else if ((al_equal(depth, 0n) &&
      pairp(hd) &&
      symbolp(head(hd)) &&
      al_equal(stringDowncase(al_str(head(hd))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(hd)) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else {
        return xaQqEval(tl, 0n, cons([2n, nth(1n, hd)], kstk));
      }
    } else {
      return xaQqEval(hd, depth, cons([0n, tl, depth], kstk));
    }
  }
}

/** Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds. */
export function xaQqCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      return xaQqEval(nth(1n, fr), nth(2n, fr), cons([1n, val], rem));
    } else if (al_equal(kind, 1n)) {
      return xaQqCont(xaQqMkCons(nth(1n, fr), val), rem);
    } else if (al_equal(kind, 2n)) {
      const spl = xaQqSpliceChk(nth(1n, fr));
      return xaQqCont(((val === null) ? spl : [sym("append"), spl, val]), rem);
    } else if (al_equal(kind, 4n)) {
      const vres = (
        al_truthy(xaQqConstP(val))
          ? cons(sym("__xa_vec_lit"), xaQqConstVal(val))
          : [sym("apply"), sym("vec"), val]
      );
      return xaQqCont(vres, rem);
    } else if (al_equal(kind, 5n)) {
      return xaQqVecEval(nth(1n, fr), nth(2n, fr), cons([1n, val], rem));
    } else {
      return xaQqCont(xaQqMkCons([sym("quote"), nth(1n, fr)], xaQqMkCons(val, null)), rem);
    }
  }
}

/** run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval */
export function xaQqSpliceChk(x: unknown): unknown {
  return [
    sym("let"),
    [[sym("__xa_qs"), x]],
    [
      sym("if"),
      [sym("xa-std-proper-list-p"), sym("__xa_qs")],
      sym("__xa_qs"),
      [
        sym("error"),
        [sym("cat"), "unquote-splicing: expected proper list, got ", [sym("format-sexp"), sym("__xa_qs")]]
      ]
    ]
  ];
}

/** Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`. */
export function xaQqExpandArgs(args: unknown): unknown {
  if ((xaQqOneArgP(args) === null)) {
    throw new Error("Malformed quasiquote: expects 1 argument");
  } else {
    return xaQqEval(head(args), 0n, null);
  }
}

/** Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST. */
export function xaMacRwQq(args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  const form = xaQqExpandArgs(args);
  const _sbx = xaMacSbxChk(form, stbl);
  return xaMacRwEval(form, kstk, stbl, gid);
}

/**
 * Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
 * `par-let`, `->>`, and `map`.
 */
export function xaMacRwEval(expr: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaMacRwCont(expr, kstk, stbl, gid);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaMacRwList(expr, kstk, stbl, gid);
    } else {
      const hn = stringDowncase(al_str(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacRwCont(expr, kstk, stbl, gid);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        return xaMacRwLet(hd, args, kstk, stbl, gid);
      } else if (al_equal(hn, "par-let")) {
        return xaMacRwParLet(args, kstk, stbl, gid);
      } else if (al_equal(hn, "future")) {
        return xaMacRwFuture(args, kstk, stbl, gid);
      } else if (al_equal(hn, "->>")) {
        return xaMacRwThread(args, kstk, stbl, gid);
      } else if (al_equal(hn, "quasiquote")) {
        return xaMacRwQq(args, kstk, stbl, gid);
      } else if (al_equal(hn, "unquote")) {
        throw new Error("Syntax error: unquote outside quasiquote");
      } else if (al_equal(hn, "unquote-splicing")) {
        throw new Error("Syntax error: unquote-splicing outside quasiquote");
      } else if (al_equal(hn, "cond")) {
        return xaMacRwCond(hd, args, kstk, stbl, gid);
      } else if (al_equal(hn, "lambda")) {
        const lh = xaParseLambdaHdr(args);
        const pfx = (al_truthy(nth(2n, lh)) ? [hd, nth(0n, lh), sym("->"), nth(3n, lh)] : [hd, nth(0n, lh)]);
        return xaMacRwList(nth(4n, lh), cons([1n, pfx], kstk), stbl, gid);
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        const nhd = (al_equal(hn, "bind") ? sym("mv-let") : hd);
        return xaMacRwList(tail(args), cons([1n, [nhd, head(args)]], kstk), stbl, gid);
      } else if (al_equal(hn, "__xa_setq")) {
        return xaMacRwList(tail(args), cons([1n, [hd, head(args)]], kstk), stbl, gid);
      } else if (al_equal(hn, "case")) {
        return xaMacRwEval(head(args), cons([5n, hd, tail(args)], kstk), stbl, gid);
      } else if (al_equal(hn, "match")) {
        return xaMacRwEval(head(args), cons([6n, tail(args)], kstk), stbl, gid);
      } else if (al_equal(hn, "recv-match")) {
        const parsed = xaMacParseRecvRaw(args, null, null, null);
        return xaMacRwClauses(xaMacRecvToClauses(parsed), cons([9n], kstk), stbl, gid);
      } else if ((al_equal(hn, "map") && al_truthy(xaMacEvenLenP(args)))) {
        if ((args === null)) {
          return xaMacRwCont([sym("make-map")], kstk, stbl, gid);
        } else {
          return xaMacRwList(args, cons([8n], kstk), stbl, gid);
        }
      } else {
        return xaMacRwList(args, cons([1n, [hd]], kstk), stbl, gid);
      }
    }
  }
}

/**
 * Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
 * parallel thunks.
 */
export function xaMacRwCont(val: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, gid);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        return xaMacRwEval(head(todo), cons([0n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 1n)) {
      return xaMacRwCont(xaAppendFast(nth(1n, fr), val), rem, stbl, gid);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const tinfo = nth(6n, fr);
      const bval = ((tinfo === null) ? val : [sym("__xa_uniq"), head(tinfo), val, [sym("quote"), tail(tinfo)]]);
      const ndone = cons([nth(5n, fr), bval], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaMacRwList(body, cons([1n, [hd, reverse(ndone)]], rem), stbl, gid);
      } else {
        const bn = head(btodo);
        return xaMacRwEval(nth(1n, bn), cons([2n, hd, ndone, tail(btodo), body, xaMacBndVar(bn), xaMacRwBndTypeIn(bn, stbl)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        return xaMacRwList(head(todo), cons([3n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        const nxt = head(todo);
        return xaMacRwList(tail(nxt), cons([4n, ndone, tail(todo), head(nxt)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 5n)) {
      return xaMacRwClauses(nth(2n, fr), cons([1n, [nth(1n, fr), val]], rem), stbl, gid);
    } else if (al_equal(kind, 6n)) {
      return xaMacRwClauses(nth(1n, fr), cons([7n, val], rem), stbl, gid);
    } else if (al_equal(kind, 7n)) {
      const mr = xaMacExpandMatch(nth(1n, fr), val, stbl, gid);
      return xaMacRwCont(head(mr), rem, stbl, tail(mr));
    } else if (al_equal(kind, 8n)) {
      return xaMacRwCont(xaMacBuildMapPut(val, [sym("make-map")]), rem, stbl, gid);
    } else if (al_equal(kind, 9n)) {
      const mr = xaMacExpandRecvMatch(val, stbl, gid);
      return xaMacRwCont(head(mr), rem, stbl, tail(mr));
    } else if (al_equal(kind, 10n)) {
      const form = [sym("__xa_future"), [sym("lambda"), null, val]];
      const _chk = xaMacSbxChk(form, stbl);
      return xaMacRwCont(form, rem, stbl, gid);
    } else if (al_equal(kind, 11n)) {
      const ndone = cons(val, nth(1n, fr));
      const btodo = nth(2n, fr);
      const lhss = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaMacRwList(body, cons([12n, reverse(lhss), reverse(ndone)], rem), stbl, gid);
      } else {
        const bn = head(btodo);
        return xaMacRwEval(nth(1n, bn), cons([11n, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid);
      }
    } else {
      const lhss = nth(1n, fr);
      const vals = nth(2n, fr);
      if ((lhss === null)) {
        const form = cons(sym("let"), cons(null, val));
        const _chk = xaMacSbxChk(form, stbl);
        return xaMacRwCont(form, rem, stbl, gid);
      } else {
        const gs = xaMacGensymPfx("__pl_", gid);
        const gsym = head(gs);
        const gid1 = tail(gs);
        const thunks = xaMacParBuildThunks(lhss, vals, stbl, null);
        const extbnds = xaMacParBuildExtracts(lhss, gsym, 0n, stbl, null);
        const inner = cons(sym("let"), cons(extbnds, val));
        const form = [sym("let"), [[gsym, [sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]], inner];
        const _chk = xaMacSbxChk(form, stbl);
        return xaMacRwCont(form, rem, stbl, gid1);
      }
    }
  }
}

/** Macro-expands any refinement predicate expressions attached to typed `defun` parameters. */
export function xaMacRwParamPreds(ps: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(acc), gid);
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      const pred = nth(2n, p);
      if (al_truthy(xaMacHasMatchLoop([pred]))) {
        const rw = xaMacRwEval(pred, null, stbl, gid);
        return xaMacRwParamPreds(tail(ps), stbl, tail(rw), cons([nth(0n, p), nth(1n, p), head(rw)], acc));
      } else {
        return xaMacRwParamPreds(tail(ps), stbl, gid, cons(p, acc));
      }
    } else {
      return xaMacRwParamPreds(tail(ps), stbl, gid, cons(p, acc));
    }
  }
}

/** Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched. */
export function xaMacRwRetPred(hasret: unknown, rawret: unknown, stbl: unknown, gid: unknown): unknown {
  if ((hasret === null)) {
    return cons(rawret, gid);
  } else {
    const fntp = (
      (stbl === null)
        ? null
        : (() => {
          const h = xaAvlGet("__fn_tparams", stbl);
          if ((h === null)) {
            return null;
          } else {
            return tail(h);
          }
        })()
    );
    const sp = xaSplitRetRefinementTp(rawret, stbl, null, fntp);
    if ((tail(sp) === null)) {
      return cons(rawret, gid);
    } else if (al_truthy(xaMacHasMatchLoop([tail(sp)]))) {
      const rw = xaMacRwEval(tail(sp), null, stbl, gid);
      return cons([head(sp), head(rw)], tail(rw));
    } else {
      return cons(rawret, gid);
    }
  }
}

/** Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set. */
export function xaMacParamNamesAvl(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    if ((symbolp(ps) && (!(ps === null)))) {
      return xaAvlPut(stringDowncase(al_str(ps)), true, acc);
    } else {
      return acc;
    }
  } else {
    const p = head(ps);
    return xaMacParamNamesAvl(tail(ps), ((symbolp(p) && (!(p === null))) ? xaAvlPut(stringDowncase(al_str(p)), true, acc) : ((pairp(p) && symbolp(head(p)) && (!(head(p) === null))) ? xaAvlPut(stringDowncase(al_str(head(p))), true, acc) : acc)));
  }
}

/** Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set. */
export function xaMacBndNamesAvl(bnds: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    const v = (symbolp(b) ? b : (pairp(b) ? xaMacBndVar(b) : null));
    return xaMacBndNamesAvl(tail(bnds), ((symbolp(v) && (!(v === null))) ? xaAvlPut(stringDowncase(al_str(v)), true, acc) : acc));
  }
}

/** Adds every symbol of a pattern (any of them may be a pattern variable) to an AVL set. */
export function xaMacPatSymsAvl(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const p = head(stk);
    if (pairp(p)) {
      return xaMacPatSymsAvl(cons(head(p), cons(tail(p), tail(stk))), acc);
    } else if ((symbolp(p) && (!(p === null)))) {
      return xaMacPatSymsAvl(tail(stk), xaAvlPut(stringDowncase(al_str(p)), true, acc));
    } else {
      return xaMacPatSymsAvl(tail(stk), acc);
    }
  }
}

/** Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set. */
export function xaMacClsPatSymsAvl(cls: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else if (pairp(head(cls))) {
    return xaMacClsPatSymsAvl(tail(cls), xaMacPatSymsAvl([head(head(cls))], acc));
  } else {
    return xaMacClsPatSymsAvl(tail(cls), acc);
  }
}

/**
 * Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
 * nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
 */
export function xaMacBodyBinders(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaMacBodyBinders(rem, acc);
    } else {
      const hd = head(e);
      const args = tail(e);
      const hn = ((symbolp(hd) && (!(hd === null))) ? stringDowncase(al_str(hd)) : "");
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacBodyBinders(rem, acc);
      } else {
        const nacc = ((pairp(args) === null) ? acc : ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) ? xaMacBndNamesAvl(head(args), acc) : ((al_equal(hn, "lambda") || al_equal(hn, "mv-let") || al_equal(hn, "bind")) ? xaMacParamNamesAvl(head(args), acc) : ((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")) ? xaMacParamNamesAvl((pairp(tail(args)) ? nth(1n, args) : null), xaMacParamNamesAvl([head(args)], acc)) : ((al_equal(hn, "setq") || al_equal(hn, "defvar")) ? xaMacParamNamesAvl([head(args)], acc) : (al_equal(hn, "match") ? xaMacClsPatSymsAvl(tail(args), acc) : (al_equal(hn, "recv-match") ? xaMacClsPatSymsAvl(args, acc) : acc)))))));
        return xaMacBodyBinders(xaModPushAny(e, rem), nacc);
      }
    }
  }
}

/** Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds. */
export function xaMacTypedParams(params: unknown, rebound: unknown, acc: unknown): unknown {
  if ((pairp(params) === null)) {
    return acc;
  } else {
    const p = head(params);
    const nacc = (
      (pairp(p) &&
        symbolp(head(p)) &&
        (!(head(p) === null)) &&
        pairp(tail(p)) &&
        (xaSbHasP(stringDowncase(al_str(head(p))), rebound) === null))
        ? xaAvlPut(stringDowncase(al_str(head(p))), nth(1n, p), acc)
        : acc
    );
    return xaMacTypedParams(tail(params), rebound, nacc);
  }
}

/**
 * Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
 * cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
 */
export function xaMacDefScopeStbl(params: unknown, body: unknown, stbl: unknown): unknown {
  const typed = xaMacTypedParams(params, null, null);
  const scoped = (
    (typed === null)
      ? null
      : (() => {
        const rebound = xaMacBodyBinders(body, null);
        if ((rebound === null)) {
          return typed;
        } else {
          return xaMacTypedParams(params, rebound, null);
        }
      })()
  );
  return xaAvlPut(" ?mtparams", scoped, stbl);
}

/** Count only the new output spine cells and their forms. Its unchanged suffix is already counted. */
export function xaMacTopCountNew(acc: unknown, prev: unknown, cnt: unknown, lim: unknown): unknown {
  if ((cnt > lim)) {
    throw new Error("Sandbox error: expanded expression too large");
  } else if (al_eq(acc, prev)) {
    return cnt;
  } else {
    return xaMacTopCountNew(tail(acc), prev, xaMacCountNodesSpine(head(acc), null, (cnt + 1n), lim), lim);
  }
}

/** Check the size of newly emitted forms before expanding the next top-level form. */
export function xaMacTopNext(forms: unknown, stbl: unknown, gid: unknown, acc: unknown, prev: unknown, lim: unknown, cnt: unknown): unknown {
  const n = ((lim === null) ? cnt : xaMacTopCountNew(acc, prev, cnt, lim));
  return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, n);
}

/** Iterate the top-level expansion, retaining the sandbox node count across steps. */
export function xaMacExpandTopCounted(forms: unknown, stbl: unknown, gid: unknown, acc: unknown, lim: unknown, cnt: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = al_str(head(f));
      if ((al_equal(hn, "defstruct") || al_equal(hn, "struct"))) {
        return xaMacTopNext(rem, stbl, gid, xaMacExpandDefstruct(f, stbl, acc), acc, lim, cnt);
      } else if (al_equal(hn, "data")) {
        return xaMacTopNext(rem, stbl, gid, xaMacExpandData(f, stbl, acc), acc, lim, cnt);
      } else if ((al_equal(hn, "export") ||
        al_equal(hn, "extern-c") ||
        al_equal(hn, "export-c") ||
        al_equal(hn, "__xa_mod_priv_meta") ||
        al_equal(hn, "__xa_struct_meta") ||
        al_equal(hn, "__xa_data_meta") ||
        al_equal(hn, "__xa_type_meta"))) {
        return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
      } else if (al_equal(hn, "__xa_mod_top")) {
        const inner = nth(2n, f);
        if ((xaMacHasMatchLoop([inner]) === null)) {
          return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
        } else {
          const rw = xaMacRwEval(inner, null, stbl, gid);
          return xaMacTopNext(rem, stbl, tail(rw), cons([sym("__xa_mod_top"), nth(1n, f), head(rw)], acc), acc, lim, cnt);
        }
      } else if ((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-"))) {
        const normhd = ((al_equal(hn, "def") || al_equal(hn, "defun")) ? sym("defun") : sym("defun-local"));
        const hdr = nth(1n, f);
        const fnstbl = (
          pairp(hdr)
            ? (() => {
              const hi = xaParseFnHdr(hdr, "Function error");
              return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2n, hi), null), stbl);
            })()
            : stbl
        );
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const hasret = nth(0n, sig);
        const rawret = nth(1n, sig);
        const hascap = nth(2n, sig);
        const rawcap = nth(3n, sig);
        const body = nth(4n, sig);
        const bodyNeeds = xaMacHasMatchLoop(body);
        if (((bodyNeeds === null) &&
          (xaMacParamsNeedP(nth(2n, f)) === null) &&
          (xaMacRetNeedsP(hasret, rawret) === null))) {
          const nf = ((al_equal(hn, "def") || al_equal(hn, "def-")) ? cons(normhd, tail(f)) : f);
          return xaMacTopNext(rem, stbl, gid, cons(nf, acc), acc, lim, cnt);
        } else {
          const rwp = xaMacRwParamPreds(nth(2n, f), fnstbl, gid, null);
          const rwr = xaMacRwRetPred(hasret, rawret, fnstbl, tail(rwp));
          const rw = (
            al_truthy(bodyNeeds)
              ? xaMacRwList(body, null, xaMacDefScopeStbl(nth(2n, f), body, fnstbl), tail(rwr))
              : cons(body, tail(rwr))
          );
          const withcap = (al_truthy(hascap) ? cons(rawcap, head(rw)) : head(rw));
          const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(head(rwr), withcap)) : withcap);
          const nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)));
          return xaMacTopNext(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt);
        }
      } else if ((xaMacHasMatchLoop([f]) === null)) {
        return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
      } else {
        const rw = xaMacRwEval(f, null, stbl, gid);
        return xaMacTopNext(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt);
      }
    } else if ((xaMacHasMatchLoop([f]) === null)) {
      return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
    } else {
      const rw = xaMacRwEval(f, null, stbl, gid);
      return xaMacTopNext(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt);
    }
  }
}

/** Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output. */
export function xaMacExpandTopLoop(forms: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  const hit = xaAvlGet("__sbx_nodelim", stbl);
  const lim = tail(hit);
  const cnt = ((hit === null) ? 0n : xaMacCountNodesSpine(acc, null, 0n, lim));
  if ((al_truthy(hit) && (cnt > lim))) {
    throw new Error("Sandbox error: expanded expression too large");
  } else {
    return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, cnt);
  }
}

/** Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code. */
export function xaInternalOpNameP(hn: unknown): unknown {
  return xaStrIn(hn, "__xa_raw_f64_struct", "__xa_raw_f64_ref", "__xa_raw_i64_struct", "__xa_raw_i64_ref", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p", "__xa_plain_vec_p", "__xa_lam_ret", "__xa_recv_stash_take", "__xa_recv_stash_put", "__xa_recv_deadline", "__xa_recv_mbox_raw", "__xa_uniq", "__xa_while", "__xa_setq", "__xa_str_range_to_sym", "__xa_map_get_str_range", "__xa_mod_priv_meta", "__xa_mod_meta", "__xa_mod_top", "__xa_contract_fail", "__xa_contract_nonnegative", "__xa_str_range_eq", "__xa_str_range_to_str", "__xa_slice_chk", "__xa_struct_meta", "__xa_data_meta", "__xa_type_meta", "__xa_par_run", "__xa_future", "__xa_par_vec", "__xa_par_ref", "__xa_ffi_cb");
}

/** Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings. */
export function xaChkLicmPfxP(s: unknown): unknown {
  return (
    al_bool((al_len(s) >= 10n)) &&
    (
      al_bool((al_at(s, 0n) === 95n)) &&
      (al_bool((al_at(s, 1n) === 95n)) && al_equal(al_sub(stringDowncase(s), 0n, 10n), "__xa_licm_"))
    )
  );
}

/**
 * Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
 * allowing `__xa_licm_`).
 */
export function xaChkBadBindP(s: unknown, allowLicm: unknown): unknown {
  const n = al_len(s);
  if ((n < 5n)) {
    return null;
  } else {
    const c0 = al_at(s, 0n);
    if ((c0 === 95n)) {
      if ((al_at(s, 1n) === 95n)) {
        const low = stringDowncase(s);
        if (al_equal(low, "__xa_vec_lit")) {
          return true;
        } else if (al_truthy(xaInternalOpNameP(low))) {
          return true;
        } else if (al_equal(al_sub(low, 0n, 5n), "__xa_")) {
          if (al_truthy(allowLicm)) {
            return al_bool((xaChkLicmPfxP(low) === null));
          } else {
            return true;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (((n === 5n) && ((c0 === 113n) || (c0 === 81n)))) {
      return al_equal(stringDowncase(s), "quote");
    } else {
      return null;
    }
  }
}

/** Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps. */
export function xaChkBadValSymP(s: unknown): unknown {
  if (((al_len(s) >= 5n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) === 95n))) {
    const low = stringDowncase(s);
    if ((al_equal(low, "__xa_vec_lit") || al_truthy(xaInternalOpNameP(low)))) {
      return true;
    } else {
      return (al_equal(al_sub(low, 0n, 5n), "__xa_") && al_bool((xaChkLicmPfxP(low) === null)));
    }
  } else {
    return null;
  }
}

/**
 * Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
 * aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
 */
export function xaMtpShieldedBiP(nm: unknown): unknown {
  return (
    al_equal(nm, "error") ||
    (
      al_bool((!((al_len(nm) >= 5n) && al_equal(al_sub(nm, 0n, 5n), "__xa_")))) &&
      al_bool((!(xaOpRequiredCap(nm) === null)))
    )
  );
}

/**
 * Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
 * `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
 */
export function xaChkBadOpHeadOpts(s: unknown, allowStash: unknown): unknown {
  if (((al_len(s) >= 5n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) === 95n))) {
    const low = stringDowncase(s);
    if ((al_truthy(allowStash) &&
      (al_equal(low, "__xa_recv_stash_take") || al_equal(low, "__xa_recv_stash_put")))) {
      return null;
    } else if (al_truthy(xaInternalOpNameP(low))) {
      return true;
    } else if (al_equal(low, "__xa_vec_lit")) {
      return null;
    } else if (((al_len(low) > 7n) &&
      al_equal(al_sub(low, 0n, 7n), "__xa_b_") &&
      al_truthy(xaMtpShieldedBiP(al_sub(low, 7n, al_len(low)))))) {
      return null;
    } else {
      return al_equal(al_sub(low, 0n, 5n), "__xa_");
    }
  } else {
    return null;
  }
}

/** Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist. */
export function xaChkPushList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushList(tail(xs), cons(head(xs), acc));
  } else {
    return cons(xs, acc);
  }
}

/** Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack. */
export function xaChkPushExprs(xs: unknown, istop: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushExprs(tail(xs), istop, cons(cons(head(xs), istop), acc));
  } else {
    return cons(cons(xs, istop), acc);
  }
}

/** Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails. */
export function xaChkPushProperList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushProperList(tail(xs), cons(head(xs), acc));
  } else {
    throw new Error("Malformed expression: improper argument list");
  }
}

/** Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails. */
export function xaChkPushProperExprs(xs: unknown, istop: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushProperExprs(tail(xs), istop, cons(cons(head(xs), istop), acc));
  } else {
    throw new Error("Malformed expression: improper argument list");
  }
}

/** Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. */
export function xaChkDeclLoop(dstk: unknown): unknown {
  if ((dstk === null)) {
    return true;
  } else {
    const d = head(dstk);
    const rem = tail(dstk);
    if (symbolp(d)) {
      const dn = al_str(d);
      if (al_truthy(xaChkBadBindP(dn, null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + dn));
      } else {
        return xaChkDeclLoop(rem);
      }
    } else if (pairp(d)) {
      return xaChkDeclLoop(xaChkPushList(d, rem));
    } else {
      return xaChkDeclLoop(rem);
    }
  }
}

/**
 * Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
 * queueing RHS expressions.
 */
export function xaChkLetBnds(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return acc;
  } else if ((pairp(bnds) === null)) {
    return cons(cons(bnds, null), acc);
  } else {
    const b = head(bnds);
    if (pairp(b)) {
      const v = head(b);
      const _ok = (symbolp(v) ? (
        al_truthy(xaChkBadBindP(al_str(v), true))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(v))); })()
          : true
      ) : (pairp(v) ? (() => {
        const vn = head(v);
        if (symbolp(vn)) {
          const _vok = (
            al_truthy(xaChkBadBindP(al_str(vn), true))
              ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(vn))); })()
              : true
          );
          return xaChkDeclLoop(xaChkPushList(tail(v), null));
        } else {
          return xaChkDeclLoop([v]);
        }
      })() : true));
      return xaChkLetBnds(tail(bnds), xaChkPushExprs(tail(b), null, acc));
    } else {
      const _ok = (
        (symbolp(b) && al_truthy(xaChkBadBindP(al_str(b), true)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(b))); })()
          : true
      );
      return xaChkLetBnds(tail(bnds), acc);
    }
  }
}

/** Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation. */
export function xaChkCondCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCondCls(tail(cls), xaChkPushExprs(cl, null, acc));
    } else {
      return xaChkCondCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Queues `case` clause bodies for validation while skipping literal datum key lists. */
export function xaChkCaseCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCaseCls(tail(cls), xaChkPushExprs(tail(cl), null, acc));
    } else {
      return xaChkCaseCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns. */
export function xaChkPatLoop(pstk: unknown): unknown {
  if ((pstk === null)) {
    return true;
  } else {
    const p = head(pstk);
    const rem = tail(pstk);
    if (symbolp(p)) {
      const pn = al_str(p);
      if (al_truthy(xaChkBadBindP(pn, null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + pn));
      } else {
        return xaChkPatLoop(rem);
      }
    } else if ((pairp(p) === null)) {
      return xaChkPatLoop(rem);
    } else {
      const hd = head(p);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaChkPatLoop(rem);
        } else if (al_truthy(xaChkBadBindP(hn, null))) {
          throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
        } else {
          return xaChkPatLoop(xaChkPushList(tail(p), rem));
        }
      } else {
        return xaChkPatLoop(xaChkPushList(p, rem));
      }
    }
  }
}

/** Validates patterns and queues guard/body expressions for every clause of a `match` form. */
export function xaChkMatchCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const _pok = xaChkPatLoop([head(cl)]);
      return xaChkMatchCls(tail(cls), xaChkPushExprs(tail(cl), null, acc));
    } else {
      return xaChkMatchCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops. */
export function xaChkRecvCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaChkRecvCls(tail(cls), cons(cons(cl, null), acc));
    } else {
      const pat = head(cl);
      if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        return xaChkRecvCls(tail(cls), xaChkPushExprs(tail(cl), null, xaChkPushExprs(tail(pat), null, acc)));
      } else {
        const _pok = xaChkPatLoop([pat]);
        const rest = tail(cl);
        const exprs = (
          (pairp(rest) && symbolp(head(rest)) && al_equal(stringDowncase(al_str(head(rest))), ":when"))
            ? tail(rest)
            : rest
        );
        return xaChkRecvCls(tail(cls), xaChkPushExprs(exprs, null, acc));
      }
    }
  }
}

/** Validates symbol elements as non-internal binders and queues any compound elements for expression checking. */
export function xaChkSymsOrExprs(xs: unknown, allowLicm: unknown, rem: unknown): unknown {
  if ((xs === null)) {
    return rem;
  } else if ((pairp(xs) === null)) {
    if (symbolp(xs)) {
      if (al_truthy(xaChkBadBindP(al_str(xs), allowLicm))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(xs)));
      } else {
        return rem;
      }
    } else {
      return cons(cons(xs, null), rem);
    }
  } else {
    const x = head(xs);
    if (symbolp(x)) {
      if (al_truthy(xaChkBadBindP(al_str(x), allowLicm))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(x)));
      } else {
        return xaChkSymsOrExprs(tail(xs), allowLicm, rem);
      }
    } else {
      return xaChkSymsOrExprs(tail(xs), allowLicm, cons(cons(x, null), rem));
    }
  }
}

/**
 * Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
 * (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
 * on a signature whose earlier parameters carry refinements.
 */
export function xaChkParamListP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaChkParamListP(tail(ps));
    } else if ((pairp(p) && symbolp(head(p)) && al_truthy(xaProperListP(p)) && pairp(tail(p)))) {
      return xaChkParamListP(tail(ps));
    } else {
      return null;
    }
  }
}

/**
 * Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
 * `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
 * identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
 */
export function xaRestMarkerP(p: unknown): unknown {
  return al_eq(p, sym("&rest"));
}

/** Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`. */
export function xaRestMarkerIdx(ps: unknown, i: unknown): unknown {
  if ((pairp(ps) === null)) {
    return -1n;
  } else if (al_truthy(xaRestMarkerP(head(ps)))) {
    return i;
  } else {
    return xaRestMarkerIdx(tail(ps), (i + 1n));
  }
}

/**
 * Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
 * stays gradual and is accepted.
 */
export function xaRestListTypeP(rawt: unknown): unknown {
  if ((rawt === null)) {
    return true;
  } else if (symbolp(rawt)) {
    return al_equal(stringDowncase(al_str(rawt)), "list");
  } else if ((pairp(rawt) && symbolp(head(rawt)))) {
    return al_equal(stringDowncase(al_str(head(rawt))), "list");
  } else {
    return null;
  }
}

/**
 * Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
 * required and `!unique` is rejected.
 */
export function xaChkRestType(rawt: unknown): unknown {
  if (al_truthy(xaTypeIsUniqueP(rawt))) {
    throw new Error("Type error: &rest parameter cannot be unique");
  } else if (al_truthy(xaRestListTypeP(rawt))) {
    return true;
  } else {
    throw new Error("Type error: &rest parameter annotation must be a list type");
  }
}

/** Validates the raw annotation of the rest parameter following a `&rest` marker, if any. */
export function xaChkRestTailType(rest: unknown): unknown {
  if ((pairp(rest) && pairp(head(rest)) && pairp(tail(head(rest))))) {
    return xaChkRestType(nth(1n, head(rest)));
  } else {
    return true;
  }
}

/**
 * Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
 * and never `!unique` (the list-type requirement is enforced after type-alias expansion).
 */
export function xaChkRestTail(rest: unknown): unknown {
  if ((pairp(rest) === null)) {
    throw new Error("Type error: &rest must be followed by a rest parameter");
  } else if ((!(tail(rest) === null))) {
    throw new Error("Type error: no parameters may follow &rest");
  } else if (symbolp(head(rest))) {
    if (al_truthy(xaChkBadBindP(al_str(head(rest)), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(rest))));
    } else {
      return true;
    }
  } else if ((pairp(head(rest)) &&
    al_truthy(xaProperListP(head(rest))) &&
    symbolp(head(head(rest))) &&
    pairp(tail(head(rest))) &&
    (tail(tail(head(rest))) === null))) {
    if (al_truthy(xaChkBadBindP(al_str(head(head(rest))), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(head(rest)))));
    } else if (al_truthy(xaTypeIsUniqueP(nth(1n, head(rest))))) {
      throw new Error("Type error: &rest parameter cannot be unique");
    } else {
      return xaChkDeclLoop([head(rest)]);
    }
  } else {
    throw new Error("Type error: invalid &rest parameter specification");
  }
}

/** Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails. */
export function xaChkTypedParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    if ((symbolp(ps) && al_truthy(xaChkBadBindP(al_str(ps), null)))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(ps)));
    } else {
      return true;
    }
  } else {
    const p = head(ps);
    if (al_truthy(xaRestMarkerP(p))) {
      return xaChkRestTail(tail(ps));
    } else if (symbolp(p)) {
      if (al_truthy(xaChkBadBindP(al_str(p), null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(p)));
      } else {
        return xaChkTypedParams(tail(ps));
      }
    } else if (pairp(p)) {
      const _ok = xaChkDeclLoop([p]);
      return xaChkTypedParams(tail(ps));
    } else {
      return xaChkTypedParams(tail(ps));
    }
  }
}

/**
 * Duplicate binder / case-key checks (run on the raw user forms before expansion).
 * Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
 */
export function xaChkBinderName(b: unknown): unknown {
  if (symbolp(b)) {
    return b;
  } else if ((pairp(b) && symbolp(head(b)))) {
    return head(b);
  } else {
    return null;
  }
}

/** Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`. */
export function xaChkDupBinders(xs: unknown, seen: unknown, what: unknown, ctx: unknown): unknown {
  if ((pairp(xs) === null)) {
    return true;
  } else {
    const nm = xaChkBinderName(head(xs));
    if ((nm === null)) {
      return xaChkDupBinders(tail(xs), seen, what, ctx);
    } else {
      const key = stringDowncase(al_str(nm));
      if ((al_bool((xaSbHasP(key, seen) === null)) === null)) {
        throw new Error(("Duplicate " + (what + (" " + (al_str(nm) + (" in " + ctx))))));
      } else {
        return xaChkDupBinders(tail(xs), xaAvlPut(key, true, seen), what, ctx);
      }
    }
  }
}

/** Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists. */
export function xaChkDupLetBnds(bnds: unknown, seen: unknown, hn: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return true;
  } else {
    const b = head(bnds);
    const nm = (pairp(b) ? xaChkBinderName(head(b)) : xaChkBinderName(b));
    if ((nm === null)) {
      return xaChkDupLetBnds(tail(bnds), seen, hn);
    } else {
      const key = stringDowncase(al_str(nm));
      if ((al_bool((xaSbHasP(key, seen) === null)) === null)) {
        throw new Error(("Duplicate binding " + (al_str(nm) + (" in " + hn))));
      } else {
        return xaChkDupLetBnds(tail(bnds), xaAvlPut(key, true, seen), hn);
      }
    }
  }
}

/** Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide. */
export function xaChkCaseKeyTag(k: unknown): unknown {
  if ((k === null)) {
    return "o:nil";
  } else if (symbolp(k)) {
    return ("y:" + stringDowncase(al_str(k)));
  } else if (numberp(k)) {
    return ("n:" + al_str(k));
  } else if (stringp(k)) {
    return ("s:" + k);
  } else {
    return ("o:" + al_str(k));
  }
}

/** Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms. */
export function xaChkCaseKeys(ks: unknown, seen: unknown): unknown {
  if ((pairp(ks) === null)) {
    return seen;
  } else {
    const tag = xaChkCaseKeyTag(head(ks));
    if ((al_bool((xaSbHasP(tag, seen) === null)) === null)) {
      throw new Error(("Duplicate case key " + ((head(ks) === null) ? "nil" : al_str(head(ks)))));
    } else {
      return xaChkCaseKeys(tail(ks), xaAvlPut(tag, true, seen));
    }
  }
}

/** Walks all non-default `case` arms to enforce uniqueness of every match key before lowering. */
export function xaChkCaseDups(cls: unknown, seen: unknown): unknown {
  if ((pairp(cls) === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && (xaCaseIsDefHeadP(head(cl)) === null))) {
      const hd = head(cl);
      return xaChkCaseDups(tail(cls), xaChkCaseKeys((pairp(hd) ? hd : ((hd === null) ? null : [hd])), seen));
    } else {
      return xaChkCaseDups(tail(cls), seen);
    }
  }
}

/** Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head. */
export function xaChkDupForm(hn: unknown, args: unknown): unknown {
  if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    const fn0 = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((!(fn0 === null)) && pairp(tail(args)))) {
      return xaChkDupBinders(nth(1n, args), null, "parameter", al_str(fn0));
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xaChkDupBinders(head(args), null, "parameter", "lambda");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if (pairp(args)) {
      return xaChkDupBinders(head(args), null, "variable", hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
    if (pairp(args)) {
      return xaChkDupLetBnds(head(args), null, hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "case") && pairp(args))) {
    return xaChkCaseDups(tail(args), null);
  } else {
    return true;
  }
}

/**
 * Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
 * malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
 * The messages mirror the reference evaluator's.
 * Computes the length of a proper list or returns `-1` if the list is improper (dotted).
 */
export function xaChkPlen(xs: unknown, n: unknown): unknown {
  if (pairp(xs)) {
    return xaChkPlen(tail(xs), (n + 1n));
  } else if ((xs === null)) {
    return n;
  } else {
    return -1n;
  }
}

/** Identifies special forms whose argument list shape and arity are strictly checked before expansion. */
export function xaChkShapeSpecialP(hn: unknown): unknown {
  return xaStrIn(hn, "if", "let", "par-let", "let*", "quote", "setq", "while", "lambda", "bind", "mv-let", "case", "cond", "defvar", "match", "recv-match", "def", "defun", "def-", "defun-local", "return-val", "progn", "and", "or", "with-arena", "catch-return", "values", "future", "->>", "quasiquote", "unquote", "unquote-splicing");
}

/** Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs. */
export function xaChkShapeLetBnds(bnds: unknown, hn: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    throw new Error(("Malformed " + (hn + " bindings list")));
  } else {
    const b = head(bnds);
    const n = (pairp(b) ? xaChkPlen(b, 0n) : -1n);
    if ((al_equal(n, 2n) &&
      (al_bool((head(b) === null)) === null) &&
      (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b))))))) {
      return xaChkShapeLetBnds(tail(bnds), hn);
    } else {
      throw new Error(("Invalid " + (hn + (" binding: " + formatSexp(b)))));
    }
  }
}

/** Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs. */
export function xaChkShapeParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed argument list");
  } else {
    const p = head(ps);
    if (((symbolp(p) && (al_bool((p === null)) === null)) || (pairp(p) && symbolp(head(p))))) {
      return xaChkShapeParams(tail(ps));
    } else {
      throw new Error("Malformed argument list");
    }
  }
}

/** Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types. */
export function xaChkShapeLamBindParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed argument list");
  } else {
    const p = head(ps);
    if ((symbolp(p) && (al_bool((p === null)) === null))) {
      return xaChkShapeLamBindParams(tail(ps));
    } else if ((pairp(p) &&
      al_equal(xaChkPlen(p, 0n), 2n) &&
      symbolp(head(p)) &&
      (al_bool((head(p) === null)) === null))) {
      if (al_truthy(xaTypeIsUniqueP(nth(1n, p)))) {
        throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
      } else {
        return xaChkShapeLamBindParams(tail(ps));
      }
    } else {
      throw new Error("Malformed argument list");
    }
  }
}

/** Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms. */
export function xaChkShapeCaseCls(cls: unknown, seen: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Malformed case clauses");
    } else if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed case clauses");
    } else if ((pairp(head(cl)) && (xaChkPlen(head(cl), 0n) < 0n))) {
      throw new Error("Malformed case datum list");
    } else if (al_truthy(xaCaseIsDefHeadP(head(cl)))) {
      if (al_truthy(seen)) {
        throw new Error("Duplicate else clause in case");
      } else {
        return xaChkShapeCaseCls(tail(cls), true);
      }
    } else {
      return xaChkShapeCaseCls(tail(cls), seen);
    }
  }
}

/** Validates that every `cond` clause is a non-empty proper list. */
export function xaChkShapeCondCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((cl === null)) {
      throw new Error("Empty cond clause");
    } else if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed cond clauses");
    } else {
      return xaChkShapeCondCls(tail(cls));
    }
  }
}

/** Validates that every `match` clause is a non-empty proper list. */
export function xaChkShapeMatchCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed match clauses");
    } else {
      return xaChkShapeMatchCls(tail(cls));
    }
  }
}

/**
 * Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
 * `return-val`, `future`, and `->>`.
 */
export function xaChkShapeFormB(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "case")) {
    if ((n < 1n)) {
      throw new Error("case requires a key expression");
    } else {
      return xaChkShapeCaseCls(tail(args), null);
    }
  } else if (al_equal(hn, "cond")) {
    return xaChkShapeCondCls(args);
  } else if (al_equal(hn, "defvar")) {
    if ((al_equal(n, 2n) && symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      throw new Error("defvar requires name and value");
    }
  } else if (al_equal(hn, "match")) {
    if ((n < 1n)) {
      throw new Error("match requires a scrutinee expression");
    } else {
      return xaChkShapeMatchCls(tail(args));
    }
  } else if (al_equal(hn, "recv-match")) {
    if ((n < 1n)) {
      throw new Error("recv-match: expected at least one clause");
    } else {
      return xaChkShapeMatchCls(args);
    }
  } else if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    if (((n >= 3n) && symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return xaChkShapeParams(nth(1n, args));
    } else if (((n >= 3n) &&
      pairp(head(args)) &&
      al_truthy(xaProperListP(head(args))) &&
      symbolp(head(head(args))) &&
      (al_bool((head(head(args)) === null)) === null))) {
      const _hi = xaParseFnHdr(head(args), "Function error");
      return xaChkShapeParams(nth(1n, args));
    } else {
      throw new Error("defun requires name, params, and body");
    }
  } else if (al_equal(hn, "return-val")) {
    if ((n > 1n)) {
      throw new Error("return-val expects at most 1 arg");
    } else {
      return true;
    }
  } else if (al_equal(hn, "future")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("future expects 1 arg");
    }
  } else if (al_equal(hn, "->>")) {
    if ((n < 1n)) {
      throw new Error("Syntax error: ->> requires at least 1 argument");
    } else {
      return xaChkShapeThreadSteps(tail(args));
    }
  } else {
    return true;
  }
}

/**
 * Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
 * a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
 */
export function xaLamRetHasUniqListP(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaTypeIsUniqueP(head(xs)))) {
    return true;
  } else {
    return xaLamRetHasUniqListP(tail(xs));
  }
}

/** Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`). */
export function xaLamRetHasUniqP(rt: unknown): unknown {
  if (al_truthy(xaTypeIsUniqueP(rt))) {
    return true;
  } else if ((pairp(rt) &&
    symbolp(head(rt)) &&
    al_equal(stringDowncase(al_str(head(rt))), "values") &&
    pairp(tail(rt)))) {
    return xaLamRetHasUniqListP(tail(rt));
  } else {
    return null;
  }
}

/**
 * First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
 * `while`, `lambda`, and `mv-let`.
 */
export function xaChkShapeFormA(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "if")) {
    if (((n < 2n) || (n > 3n))) {
      throw new Error("Malformed if");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if ((n < 2n)) {
      throw new Error(("Malformed " + hn));
    } else {
      return xaChkShapeLetBnds(head(args), hn);
    }
  } else if (al_equal(hn, "quote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("quote expects 1 arg");
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("quasiquote expects 1 arg");
    }
  } else if (al_equal(hn, "unquote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("unquote expects 1 arg");
    }
  } else if (al_equal(hn, "unquote-splicing")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("unquote-splicing expects 1 arg");
    }
  } else if (al_equal(hn, "setq")) {
    if ((al_equal(n, 2n) === null)) {
      throw new Error("Malformed setq");
    } else if ((symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      throw new Error(("setq target must be symbol: " + formatSexp(head(args))));
    }
  } else if (al_equal(hn, "while")) {
    if ((n < 1n)) {
      throw new Error("Malformed while");
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if ((n < 2n)) {
      throw new Error("lambda requires params and body");
    } else if ((pairp(tail(args)) &&
      symbolp(nth(1n, args)) &&
      al_equal(al_str(nth(1n, args)), "->") &&
      (n < 4n))) {
      throw new Error("Malformed lambda: -> return type requires a body");
    } else if ((pairp(tail(args)) &&
      symbolp(nth(1n, args)) &&
      al_equal(al_str(nth(1n, args)), "->") &&
      al_truthy(xaLamRetHasUniqP(nth(2n, args))))) {
      throw new Error("Type error: uniqueness annotation ! is not supported in lambda return type");
    } else {
      return xaChkShapeLamBindParams(head(args));
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if ((n < 3n)) {
      throw new Error("mv-let requires vars, producer, and body");
    } else {
      return xaChkShapeLamBindParams(head(args));
    }
  } else {
    return xaChkShapeFormB(hn, args, n);
  }
}

/** Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion. */
export function xaChkShapeForm(hn: unknown, args: unknown): unknown {
  if (al_truthy(xaChkShapeSpecialP(hn))) {
    const n = xaChkPlen(args, 0n);
    if ((n < 0n)) {
      throw new Error(("Malformed " + (hn + ": improper argument list")));
    } else {
      return xaChkShapeFormA(hn, args, n);
    }
  } else {
    return true;
  }
}

/** Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion. */
export function xaChkInternalForm(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, allowStash: unknown): unknown {
  const _shape = xaChkShapeForm(hn, args);
  if (al_equal(hn, "quote")) {
    return xaCheckInternalLoop(rem, allowStash);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    if ((xaChkPlen(args, 0n) < 0n)) {
      throw new Error("Malformed vector literal: improper argument list");
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else {
    const _dup = xaChkDupForm(hn, args);
    return xaChkInternalFormB(hd, hn, args, istop, rem, allowStash);
  }
}

/** Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist. */
export function xaChkPushQqList(xs: unknown, d: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaChkPushQqList(tail(xs), d, cons(cons(head(xs), d), stk));
  } else {
    return cons(cons(xs, d), stk);
  }
}

/**
 * Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
 * check stack.
 */
export function xaChkPushQqUnq(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaChkPushQqUnq(rem, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaChkPushQqUnq(xaChkPushQqList(tl, d, rem), out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaChkPushQqUnq(rem, cons(cons(head(tl), null), out));
        } else {
          return xaChkPushQqUnq(cons(cons(head(tl), (d - 1n)), rem), out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaChkPushQqUnq(cons(cons(head(tl), (d + 1n)), rem), out);
      } else {
        return xaChkPushQqUnq(cons(cons(hd, d), cons(cons(tl, d), rem)), out);
      }
    }
  }
}

/** Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack. */
export function xaChkPushQqUnqRaw(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaChkPushQqUnqRaw(rem, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaChkPushQqUnqRaw(xaChkPushQqList(tl, d, rem), out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaChkPushQqUnqRaw(rem, cons(head(tl), out));
        } else {
          return xaChkPushQqUnqRaw(cons(cons(head(tl), (d - 1n)), rem), out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaChkPushQqUnqRaw(cons(cons(head(tl), (d + 1n)), rem), out);
      } else {
        return xaChkPushQqUnqRaw(cons(cons(hd, d), cons(cons(tl, d), rem)), out);
      }
    }
  }
}

/** Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names. */
export function xaChkDefmacroParamsBad(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (symbolp(ps)) {
    if (al_truthy(xaChkBadBindP(al_str(ps), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(ps)));
    } else {
      return true;
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const _ok = (
      (symbolp(p) && al_truthy(xaChkBadBindP(al_str(p), null)))
        ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(p))); })()
        : true
    );
    return xaChkDefmacroParamsBad(tail(ps));
  } else {
    return true;
  }
}

/**
 * Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
 * `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
 */
export function xaChkInternalFormB(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, allowStash: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return xaCheckInternalLoop(rem, allowStash);
  } else if (al_equal(hn, "quasiquote")) {
    if ((pairp(args) && (tail(args) === null))) {
      return xaCheckInternalLoop(xaChkPushQqUnq([cons(head(args), 0n)], rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if ((al_truthy(istop) && al_equal(hn, "defmacro"))) {
    if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
      const _mok = (
        (symbolp(head(args)) && al_truthy(xaChkBadBindP(al_str(head(args)), null)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(args)))); })()
          : true
      );
      const _pok = xaChkDefmacroParamsBad(nth(1n, args));
      return xaCheckInternalLoop(xaChkPushExprs(tail(tail(args)), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if (al_truthy(xaChkBadOpHeadOpts(hn, allowStash))) {
    throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
  } else if ((al_truthy(istop) && al_equal(hn, "trait"))) {
    return xaCheckInternalLoop(xaChkTraitArgs(args, rem), allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "impl"))) {
    if (pairp(args)) {
      const _dok = xaChkDeclLoop([head(args)]);
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), true, rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if (pairp(args)) {
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, xaChkLetBnds(head(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "cond")) {
    return xaCheckInternalLoop(xaChkCondCls(args, rem), allowStash);
  } else if (al_equal(hn, "case")) {
    if (pairp(args)) {
      return xaCheckInternalLoop(cons(cons(head(args), null), xaChkCaseCls(tail(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "match")) {
    if (pairp(args)) {
      return xaCheckInternalLoop(cons(cons(head(args), null), xaChkMatchCls(tail(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "recv-match")) {
    return xaCheckInternalLoop(xaChkRecvCls(args, rem), allowStash);
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      const _pok = xaChkTypedParams(head(args));
      const lh = xaParseLambdaHdr(args);
      const _rok = (al_truthy(nth(2n, lh)) ? xaChkDeclLoop([nth(3n, lh)]) : true);
      return xaCheckInternalLoop(xaChkPushExprs(nth(4n, lh), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if (pairp(args)) {
      const _pok = xaChkTypedParams(head(args));
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_equal(hn, "setq") || al_equal(hn, "defvar"))) {
    if (pairp(args)) {
      const vn = head(args);
      if (symbolp(vn)) {
        if (al_truthy(xaChkBadBindP(al_str(vn), al_equal(hn, "setq")))) {
          throw new Error(("Forbidden internal compiler op in user code: " + al_str(vn)));
        } else {
          return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, rem), allowStash);
        }
      } else {
        return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
      }
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defun") ||
      al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local")))) {
    const fn = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((!(fn === null)) && pairp(tail(args)) && al_truthy(xaChkParamListP(nth(1n, args))))) {
      const _fnok = (
        al_truthy(xaChkBadBindP(al_str(fn), null))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(fn))); })()
          : true
      );
      const _hdok = (pairp(head(args)) ? xaChkDeclLoop([head(args)]) : true);
      const _pok = xaChkTypedParams(nth(1n, args));
      const rest = tail(tail(args));
      if (al_truthy(xaDefunHasRetP(rest))) {
        const _rok = xaChkDeclLoop([nth(1n, rest)]);
        return xaCheckInternalLoop(xaChkPushExprs(tail(tail(rest)), null, rem), allowStash);
      } else {
        return xaCheckInternalLoop(xaChkPushExprs(rest, null, rem), allowStash);
      }
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defstruct") ||
      al_equal(hn, "struct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(args, null));
    return xaCheckInternalLoop(rem, allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "export"))) {
    return xaCheckInternalLoop(xaChkSymsOrExprs(args, null, rem), allowStash);
  } else if ((al_truthy(istop) && (al_equal(hn, "extern-c") || al_equal(hn, "export-c")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(args, null));
    return xaCheckInternalLoop(rem, allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "module") && pairp(args) && al_truthy(xaProperListP(args)))) {
    return xaCheckInternalLoop(cons(cons(head(args), null), xaChkPushExprs(tail(args), true, rem)), allowStash);
  } else {
    return xaCheckInternalLoop(xaChkPushProperExprs(args, null, rem), allowStash);
  }
}

/**
 * Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
 * forbidden `__xa_*` ops.
 */
export function xaCheckInternalLoop(stk: unknown, allowStash: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const istop = tail(top);
    if (symbolp(expr)) {
      const sn = al_str(expr);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaCheckInternalLoop(rem, allowStash);
      }
    } else if ((pairp(expr) === null)) {
      return xaCheckInternalLoop(rem, allowStash);
    } else {
      const hd = head(expr);
      if (symbolp(hd)) {
        return xaChkInternalForm(hd, stringDowncase(al_str(hd)), tail(expr), istop, rem, allowStash);
      } else {
        return xaCheckInternalLoop(xaChkPushProperExprs(expr, null, rem), allowStash);
      }
    }
  }
}

/**
 * Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
 * (optionally allowing host stash ops in trusted evaluator builds).
 */
export function xaCheckNoInternalOpsOpts(forms: unknown, allowStash: unknown): unknown {
  return xaCheckInternalLoop(xaChkPushExprs(forms, true, null), allowStash);
}

/**
 * Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
 * `__xa_*` ops.
 */
export function xaCheckNoInternalOps(forms: unknown): unknown {
  return xaCheckNoInternalOpsOpts(forms, null);
}

/**
 * Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
 * shape checks.
 */
export function xaChkIntSymsLoop(stk: unknown, allowStash: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      const sn = al_str(e);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaChkIntSymsLoop(rem, allowStash);
      }
    } else if ((pairp(e) === null)) {
      return xaChkIntSymsLoop(rem, allowStash);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaChkIntSymsLoop(rem, allowStash);
        } else if (al_equal(hn, "quasiquote")) {
          if ((pairp(tl) && (tail(tl) === null))) {
            return xaChkIntSymsLoop(xaChkPushQqUnqRaw([cons(head(tl), 0n)], rem), allowStash);
          } else {
            return xaChkIntSymsLoop(rem, allowStash);
          }
        } else if (al_truthy(xaChkBadOpHeadOpts(hn, allowStash))) {
          throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
        } else {
          return xaChkIntSymsLoop(xaChkPushList(tl, rem), allowStash);
        }
      } else {
        return xaChkIntSymsLoop(xaChkPushList(e, rem), allowStash);
      }
    }
  }
}

/**
 * Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
 * (optionally allowing host stash ops in trusted evaluator builds).
 */
export function xaCheckNoInternalSymsOnlyOpts(forms: unknown, allowStash: unknown): unknown {
  return xaChkIntSymsLoop(xaChkPushList(forms, null), allowStash);
}

/** Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references. */
export function xaCheckNoInternalSymsOnly(forms: unknown): unknown {
  return xaCheckNoInternalSymsOnlyOpts(forms, null);
}

/** Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine. */
export function xaSbStdOrIntNameP(s: unknown): unknown {
  const low = stringDowncase(s);
  return (
    (al_bool((al_len(low) >= 7n)) && al_equal(al_sub(low, 0n, 7n), "xa-std-")) ||
    (
      (al_bool((al_len(low) >= 8n)) && al_equal(al_sub(low, 0n, 8n), "xa-pvec-")) ||
      (al_bool((al_len(low) >= 5n)) && al_equal(al_sub(low, 0n, 5n), "__xa_"))
    )
  );
}

/** Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names. */
export function xaSbCheckNoStdRedef(forms: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defvar"))) {
        const nm = (pairp(tail(f)) ? xaDefHdrName(nth(1n, f)) : null);
        if (((!(nm === null)) && al_truthy(xaSbStdOrIntNameP(al_str(nm))))) {
          throw new Error("Sandbox forbids redefining stdlib/internal functions");
        } else {
          return xaSbCheckNoStdRedef(tail(forms));
        }
      } else {
        return xaSbCheckNoStdRedef(tail(forms));
      }
    } else {
      return xaSbCheckNoStdRedef(tail(forms));
    }
  }
}

/** Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits. */
export function xaSbCheckProperList(xs: unknown, lim: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((lim <= 0n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if (pairp(xs)) {
    return xaSbCheckProperList(tail(xs), (lim - 1n));
  } else {
    throw new Error("Sandbox improper list in code position");
  }
}

/** Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode. */
export function xaSbCheckQuotedLoop(qstk: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((qstk === null)) {
    return qcnt;
  } else {
    const top = head(qstk);
    const rem = tail(qstk);
    const val = head(top);
    const d = tail(top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if (pairp(val)) {
      const s1 = cons(cons(tail(val), d), rem);
      return xaSbCheckQuotedLoop(cons(cons(head(val), (d + 1n)), s1), (qcnt + 1n));
    } else {
      return xaSbCheckQuotedLoop(rem, qcnt);
    }
  }
}

/** Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget. */
export function xaSbCheckQuoted(datum: unknown, depth: unknown, nodes: unknown): unknown {
  const qcnt = xaSbCheckQuotedLoop([cons(datum, depth)], 0n);
  const nn = (nodes + (qcnt + 1n));
  if ((nn > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else {
    return nn;
  }
}

/**
 * Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
 * and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
 */
export function xaSbCheckQqVec(xs: unknown, d: unknown, qqd: unknown, qstk: unknown, astk: unknown, nodes: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return xaSbCheckQqLoop(qstk, astk, nodes, qcnt);
  } else if ((pairp(xs) === null)) {
    throw new Error("Malformed vector literal");
  } else {
    const el = head(xs);
    const rest = tail(xs);
    if ((al_equal(qqd, 0n) &&
      pairp(el) &&
      symbolp(head(el)) &&
      al_equal(stringDowncase(al_str(head(el))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(el)) === null)) {
        throw new Error("Sandbox improper list in code position");
      } else {
        return xaSbCheckQqVec(rest, d, qqd, qstk, cons(cons(nth(1n, el), (d + 1n)), astk), (nodes + 2n), (qcnt + 1n));
      }
    } else {
      return xaSbCheckQqVec(rest, d, qqd, cons([el, (d + 1n), qqd], qstk), astk, (nodes + 1n), (qcnt + 1n));
    }
  }
}

/** Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes. */
export function xaSbCheckQqLoop(qstk: unknown, astk: unknown, nodes: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((qstk === null)) {
    return cons(astk, nodes);
  } else {
    const top = head(qstk);
    const rem = tail(qstk);
    const val = nth(0n, top);
    const d = nth(1n, top);
    const qqd = nth(2n, top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(val) === null)) {
      return xaSbCheckQqLoop(rem, astk, (nodes + 1n), qcnt);
    } else {
      const hd = head(val);
      const tl = tail(val);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaSbCheckQqVec(tl, d, qqd, rem, astk, (nodes + 1n), (qcnt + 1n));
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else if (al_equal(qqd, 0n)) {
          return xaSbCheckQqLoop(rem, cons(cons(head(tl), (d + 1n)), astk), (nodes + 2n), qcnt);
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd - 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote-splicing"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else if (al_equal(qqd, 0n)) {
          throw new Error("unquote-splicing (,@) only valid inside list quasiquote");
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd - 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "quasiquote"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd + 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((al_equal(qqd, 0n) &&
        pairp(hd) &&
        symbolp(head(hd)) &&
        al_equal(stringDowncase(al_str(head(hd))), "unquote-splicing"))) {
        if ((xaQqOneArgP(tail(hd)) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else {
          return xaSbCheckQqLoop(cons([tl, d, 0n], rem), cons(cons(nth(1n, hd), (d + 1n)), astk), (nodes + 2n), (qcnt + 1n));
        }
      } else {
        const s1 = cons([tl, d, qqd], rem);
        return xaSbCheckQqLoop(cons([hd, (d + 1n), qqd], s1), astk, (nodes + 1n), (qcnt + 1n));
      }
    }
  }
}

/** Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget. */
export function xaSbPushListChecked(xs: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return cons(stk, nodes);
  } else if ((pairp(xs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    return xaSbPushListChecked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1n));
  }
}

/** Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits. */
export function xaSbCheckDeclLoop(dstk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((dstk === null)) {
    return nodes;
  } else {
    const top = head(dstk);
    const rem = tail(dstk);
    const node = head(top);
    const d = tail(top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(node) === null)) {
      return xaSbCheckDeclLoop(rem, (nodes + 1n));
    } else {
      const pr = xaSbPushListChecked(node, (d + 1n), rem, (nodes + 1n));
      return xaSbCheckDeclLoop(head(pr), tail(pr));
    }
  }
}

/** Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps. */
export function xaSbCheckLetBnds(bnds: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((bnds === null)) {
    return cons(stk, nodes);
  } else if ((pairp(bnds) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null) || (!(tail(tail(b)) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const lhs = head(b);
      const rhs = nth(1n, b);
      if (symbolp(lhs)) {
        return xaSbCheckLetBnds(tail(bnds), depth, cons(cons(rhs, (depth + 2n)), stk), (nodes + 2n));
      } else if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, lhs), (depth + 2n))], (nodes + 2n));
        return xaSbCheckLetBnds(tail(bnds), depth, cons(cons(rhs, (depth + 2n)), stk), nn);
      } else {
        throw new Error("Sandbox improper list in code position");
      }
    }
  }
}

/** Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget. */
export function xaSbCheckCondCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return cons(stk, nodes);
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const pr = xaSbPushListChecked(cl, (depth + 2n), stk, (nodes + 1n));
      return xaSbCheckCondCls(tail(cls), depth, head(pr), tail(pr));
    }
  }
}

/** Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps. */
export function xaSbCheckCaseCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return cons(stk, nodes);
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckQuoted(head(cl), (depth + 2n), (nodes + 1n));
      const pr = xaSbPushListChecked(tail(cl), (depth + 2n), stk, nn);
      return xaSbCheckCaseCls(tail(cls), depth, head(pr), tail(pr));
    }
  }
}

/** Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity. */
export function xaSbPushPatArgs(xs: unknown, depth: unknown, ordepth: unknown, pstk: unknown, nodes: unknown, arms: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return [pstk, nodes, arms];
  } else if ((pairp(xs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    return xaSbPushPatArgs(tail(xs), depth, ordepth, cons([head(xs), depth, ordepth], pstk), (nodes + 1n), (arms + 1n));
  }
}

/**
 * Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
 * product <=64.
 */
export function xaSbCheckPatLoop(pstk: unknown, nodes: unknown, orprod: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((pstk === null)) {
    return cons(nodes, orprod);
  } else {
    const top = head(pstk);
    const rem = tail(pstk);
    const pat = nth(0n, top);
    const d = nth(1n, top);
    const od = nth(2n, top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(pat) === null)) {
      return xaSbCheckPatLoop(rem, (nodes + 1n), orprod);
    } else {
      const hd = head(pat);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if (al_equal(hn, "quote")) {
          if (((pairp(tail(pat)) === null) || (!(tail(tail(pat)) === null)))) {
            throw new Error("Sandbox improper list in code position");
          } else {
            const nn = xaSbCheckQuoted(nth(1n, pat), (d + 1n), (nodes + 1n));
            return xaSbCheckPatLoop(rem, nn, orprod);
          }
        } else if (al_equal(hn, "__xa_vec_lit")) {
          const _ok = xaSbCheckProperList(tail(pat), 4096n);
          const nn = xaSbCheckQuoted(tail(pat), (d + 1n), (nodes + 1n));
          return xaSbCheckPatLoop(rem, nn, orprod);
        } else if (al_equal(hn, "or")) {
          const nod = (od + 1n);
          const pr = xaSbPushPatArgs(tail(pat), (d + 1n), nod, rem, (nodes + 1n), 0n);
          const arms = nth(2n, pr);
          const mult = ((arms > 1n) ? arms : 1n);
          const nprod = (orprod * mult);
          if (((arms > 16n) || (nod > 4n) || (nprod > 64n))) {
            throw new Error("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded");
          } else {
            return xaSbCheckPatLoop(head(pr), nth(1n, pr), nprod);
          }
        } else {
          const pr = xaSbPushPatArgs(tail(pat), (d + 1n), od, rem, (nodes + 1n), 0n);
          return xaSbCheckPatLoop(head(pr), nth(1n, pr), orprod);
        }
      } else {
        const pr = xaSbPushPatArgs(pat, (d + 1n), od, rem, (nodes + 1n), 0n);
        return xaSbCheckPatLoop(head(pr), nth(1n, pr), orprod);
      }
    }
  }
}

/** Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps. */
export function xaSbCheckMatchCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return [stk, nodes, ormult];
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const ppr = xaSbCheckPatLoop([[head(cl), (depth + 2n), 0n]], (nodes + 1n), 1n);
      const nn = head(ppr);
      const nm = ((tail(ppr) > 1n) ? (ormult + tail(ppr)) : ormult);
      if ((nm > 256n)) {
        throw new Error("Sandbox match complexity limit exceeded");
      } else {
        const pr = xaSbPushListChecked(tail(cl), (depth + 2n), stk, nn);
        return xaSbCheckMatchCls(tail(cls), depth, head(pr), tail(pr), nm);
      }
    }
  }
}

/** Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits. */
export function xaSbCheckRecvCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return [stk, nodes, ormult];
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const pat = head(cl);
      if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        const pr1 = xaSbPushListChecked(tail(pat), (depth + 2n), stk, (nodes + 1n));
        const pr2 = xaSbPushListChecked(tail(cl), (depth + 2n), head(pr1), tail(pr1));
        return xaSbCheckRecvCls(tail(cls), depth, head(pr2), tail(pr2), ormult);
      } else {
        const ppr = xaSbCheckPatLoop([[pat, (depth + 2n), 0n]], (nodes + 1n), 1n);
        const nn = head(ppr);
        const nm = ((tail(ppr) > 1n) ? (ormult + tail(ppr)) : ormult);
        if ((nm > 256n)) {
          throw new Error("Sandbox match complexity limit exceeded");
        } else {
          const rest = tail(cl);
          const exprs = (
            (pairp(rest) && symbolp(head(rest)) && al_equal(stringDowncase(al_str(head(rest))), ":when"))
              ? tail(rest)
              : rest
          );
          const pr = xaSbPushListChecked(exprs, (depth + 2n), stk, nn);
          return xaSbCheckRecvCls(tail(cls), depth, head(pr), tail(pr), nm);
        }
      }
    }
  }
}

/** Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits. */
export function xaSbCheckLamParams(ps: unknown, depth: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((ps === null)) {
    return nodes;
  } else if ((pairp(ps) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaSbCheckLamParams(tail(ps), depth, (nodes + 1n));
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)) === null))) {
      const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
      return xaSbCheckLamParams(tail(ps), depth, nn);
    } else {
      throw new Error("Sandbox improper list in code position");
    }
  }
}

/**
 * Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
 * sandbox caps.
 */
export function xaSbCheckTypedParams(ps: unknown, depth: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((ps === null)) {
    return nodes;
  } else if ((pairp(ps) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaSbCheckTypedParams(tail(ps), depth, (nodes + 1n));
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)))) {
      if ((tail(tail(p)) === null)) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
        return xaSbCheckTypedParams(tail(ps), depth, nn);
      } else if ((tail(tail(tail(p))) === null)) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
        const nn2 = xaSbAstLoop([cons(nth(2n, p), (depth + 2n))], nn, 0n);
        return xaSbCheckTypedParams(tail(ps), depth, nn2);
      } else {
        throw new Error("Sandbox improper list in code position");
      }
    } else {
      throw new Error("Sandbox improper list in code position");
    }
  }
}

/** Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names. */
export function xaSbCheckDataVars(vs: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if ((pairp(vs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const v = head(vs);
    const vn = (symbolp(v) ? al_str(v) : ((pairp(v) && symbolp(head(v))) ? al_str(head(v)) : ""));
    if (((al_len(vn) > 0n) && al_truthy(xaSbStdOrIntNameP(vn)))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      return xaSbCheckDataVars(tail(vs));
    }
  }
}

/** Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps. */
export function xaSbAstForm(hd: unknown, hn: unknown, args: unknown, depth: unknown, rem: unknown, nodes: unknown, ormult: unknown): unknown {
  if (al_equal(hn, "quote")) {
    if (((pairp(args) === null) || (!(tail(args) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckQuoted(head(args), (depth + 1n), nodes);
      return xaSbAstLoop(rem, nn, ormult);
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (((pairp(args) === null) || (!(tail(args) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const qpr = xaSbCheckQqLoop([[head(args), (depth + 1n), 0n]], rem, (nodes + 1n), 0n);
      return xaSbAstLoop(head(qpr), tail(qpr), ormult);
    }
  } else if (al_equal(hn, "__xa_vec_lit")) {
    const _ok = xaSbCheckProperList(args, 4096n);
    const nn = xaSbCheckQuoted(args, (depth + 1n), nodes);
    return xaSbAstLoop(rem, nn, ormult);
  } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const bpr = xaSbCheckLetBnds(head(args), depth, rem, nodes);
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), head(bpr), tail(bpr));
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if (al_equal(hn, "cond")) {
    const pr = xaSbCheckCondCls(args, depth, rem, nodes);
    return xaSbAstLoop(head(pr), tail(pr), ormult);
  } else if (al_equal(hn, "case")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const cpr = xaSbCheckCaseCls(tail(args), depth, cons(cons(head(args), (depth + 1n)), rem), (nodes + 1n));
      return xaSbAstLoop(head(cpr), tail(cpr), ormult);
    }
  } else if (al_equal(hn, "match")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const mpr = xaSbCheckMatchCls(tail(args), depth, cons(cons(head(args), (depth + 1n)), rem), (nodes + 1n), ormult);
      return xaSbAstLoop(nth(0n, mpr), nth(1n, mpr), nth(2n, mpr));
    }
  } else if (al_equal(hn, "recv-match")) {
    const rpr = xaSbCheckRecvCls(args, depth, rem, (nodes + 1n), ormult);
    return xaSbAstLoop(nth(0n, rpr), nth(1n, rpr), nth(2n, rpr));
  } else if (al_equal(hn, "lambda")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckLamParams(head(args), depth, nodes);
      const lh = xaParseLambdaHdr(args);
      const rn = (al_truthy(nth(2n, lh)) ? xaSbCheckDeclLoop([cons(nth(3n, lh), (depth + 1n))], nn) : nn);
      const pr = xaSbPushListChecked(nth(4n, lh), (depth + 1n), rem, rn);
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckLamParams(head(args), depth, nodes);
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), rem, nn);
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "defun") ||
    al_equal(hn, "def") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    const fn0 = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((pairp(args) === null) || (fn0 === null) || (pairp(tail(args)) === null))) {
      throw new Error("Sandbox improper list in code position");
    } else if (al_truthy(xaSbStdOrIntNameP(al_str(fn0)))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      const hn0 = (
        pairp(head(args))
          ? xaSbCheckDeclLoop([cons(head(args), (depth + 1n))], (nodes + 1n))
          : (nodes + 1n)
      );
      const pn = xaSbCheckTypedParams(nth(1n, args), depth, hn0);
      const rest = tail(tail(args));
      if (al_truthy(xaDefunHasRetP(rest))) {
        const rn = xaSbCheckDeclLoop([cons(nth(1n, rest), (depth + 1n))], pn);
        const pr = xaSbPushListChecked(tail(tail(rest)), (depth + 1n), rem, rn);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      } else {
        const pr = xaSbPushListChecked(rest, (depth + 1n), rem, pn);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      }
    }
  } else if (al_equal(hn, "defvar")) {
    if (((pairp(args) === null) || (symbolp(head(args)) === null))) {
      throw new Error("Sandbox improper list in code position");
    } else if (al_truthy(xaSbStdOrIntNameP(al_str(head(args))))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), rem, (nodes + 1n));
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "defstruct") ||
    al_equal(hn, "struct") ||
    al_equal(hn, "data") ||
    al_equal(hn, "type"))) {
    if (((pairp(args) === null) ||
      ((symbolp(head(args)) === null) && (!(pairp(head(args)) && symbolp(head(head(args)))))))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const tn0 = (symbolp(head(args)) ? head(args) : head(head(args)));
      if (al_truthy(xaSbStdOrIntNameP(al_str(tn0)))) {
        throw new Error("Sandbox forbids redefining stdlib/internal functions");
      } else {
        const _dok = (al_equal(hn, "data") ? xaSbCheckDataVars(tail(args)) : true);
        const dpr = xaSbPushListChecked((pairp(head(args)) ? args : tail(args)), (depth + 1n), null, (nodes + 1n));
        const nn = xaSbCheckDeclLoop(head(dpr), tail(dpr));
        return xaSbAstLoop(rem, nn, ormult);
      }
    }
  } else {
    const pr = xaSbPushListChecked(args, (depth + 1n), rem, nodes);
    return xaSbAstLoop(head(pr), tail(pr), ormult);
  }
}

/** Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps. */
export function xaSbAstLoop(stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((stk === null)) {
    return nodes;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const node = head(top);
    const depth = tail(top);
    if ((depth > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(node) === null)) {
      return xaSbAstLoop(rem, nodes, ormult);
    } else {
      const hd = head(node);
      if (symbolp(hd)) {
        return xaSbAstForm(hd, stringDowncase(al_str(hd)), tail(node), depth, rem, nodes, ormult);
      } else {
        const pr = xaSbPushListChecked(node, (depth + 1n), rem, nodes);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      }
    }
  }
}

/** Entry point validating raw user forms against all sandbox AST resource and redefinition invariants. */
export function xaSbValidateAst(forms: unknown): unknown {
  const init = xaSbPushListChecked(forms, 0n, null, 0n);
  return xaSbAstLoop(head(init), tail(init), 0n);
}

/** Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack. */
export function xaPurePushItems(xs: unknown, bnd: unknown, istop: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaPurePushItems(tail(xs), bnd, istop, cons([head(xs), bnd, istop], stk));
  }
}

/** Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking. */
export function xaPureParamNames(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const sym0 = (pairp(p) ? head(p) : p);
    const nacc = (symbolp(sym0) ? cons(sym0, acc) : acc);
    return xaPureParamNames(tail(ps), nacc);
  }
}

/** Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope. */
export function xaPurePushParamPreds(ps: unknown, bnd: unknown, stk: unknown): unknown {
  if ((ps === null)) {
    return stk;
  } else {
    const p = head(ps);
    const ns = (
      (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))
        ? cons([nth(2n, p), bnd, null], stk)
        : stk
    );
    return xaPurePushParamPreds(tail(ps), bnd, ns);
  }
}

/** Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope. */
export function xaPurePushLet(bnds: unknown, bnd: unknown, body: unknown, stk: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return xaPurePushItems(body, xaSymSetAddList(acc, bnd), null, stk);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const bv = xaMacBndVar(b);
      const nacc = (symbolp(bv) ? cons(bv, acc) : acc);
      return xaPurePushLet(tail(bnds), bnd, body, cons([nth(1n, b), bnd, null], stk), nacc);
    } else {
      return xaPurePushLet(tail(bnds), bnd, body, stk, acc);
    }
  }
}

/** Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body. */
export function xaPurePushLetstar(bnds: unknown, bnd: unknown, body: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return xaPurePushItems(body, bnd, null, stk);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const bv = xaMacBndVar(b);
      const nbnd = (symbolp(bv) ? xaAvlPut(al_str(bv), true, bnd) : bnd);
      return xaPurePushLetstar(tail(bnds), nbnd, body, cons([nth(1n, b), bnd, null], stk));
    } else {
      return xaPurePushLetstar(tail(bnds), bnd, body, stk);
    }
  }
}

/** Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack. */
export function xaPurePushCond(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const ns = (pairp(cl) ? xaPurePushItems(cl, bnd, null, stk) : stk);
    return xaPurePushCond(tail(cls), bnd, ns);
  }
}

/** Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys. */
export function xaPurePushCase(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const ns = (pairp(cl) ? xaPurePushItems(tail(cl), bnd, null, stk) : stk);
    return xaPurePushCase(tail(cls), bnd, ns);
  }
}

/** Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope. */
export function xaPurePushMatch(cls: unknown, bnd: unknown, isrecv: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaPurePushMatch(tail(cls), bnd, isrecv, stk);
    } else {
      const pat = head(cl);
      const crest = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        const s1 = (pairp(tail(pat)) ? cons([nth(1n, pat), bnd, null], stk) : stk);
        return xaPurePushMatch(tail(cls), bnd, isrecv, xaPurePushItems(crest, bnd, null, s1));
      } else {
        const pvs = xaMacAvlValsStk([xaMacPatFlatVarsLoop([pat], null, null, null)], null);
        const pbnd = xaSymSetAddList(pvs, bnd);
        const exprs = (
          (pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(al_str(head(crest))), ":when"))
            ? tail(crest)
            : crest
        );
        return xaPurePushMatch(tail(cls), bnd, isrecv, xaPurePushItems(exprs, pbnd, null, stk));
      }
    }
  }
}

/**
 * Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
 * `--pure` checking.
 */
export function xaPureTopSkipP(hn: unknown): unknown {
  return (
    al_equal(hn, "import") ||
    (
      al_equal(hn, "export") ||
      (
        al_equal(hn, "extern-c") ||
        (
          al_equal(hn, "export-c") ||
          (
            al_equal(hn, "defstruct") ||
            (
              al_equal(hn, "struct") ||
              (
                al_equal(hn, "data") ||
                (
                  al_equal(hn, "type") ||
                  (
                    al_equal(hn, "__xa_struct_meta") ||
                    (
                      al_equal(hn, "__xa_data_meta") ||
                      (al_equal(hn, "__xa_type_meta") || al_equal(hn, "__xa_mod_priv_meta"))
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
 * Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
 * `lambda`/`bind` params.
 */
export function xaPureSyntaxLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const bnd = nth(1n, it);
    const istop = nth(2n, it);
    if ((pairp(expr) === null)) {
      return xaPureSyntaxLoop(rem);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaPureSyntaxLoop(xaPurePushItems(expr, bnd, null, rem));
      } else {
        const raw = al_str(hd);
        const hn = stringDowncase(raw);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaPureSyntaxLoop(rem);
        } else if (al_equal(hn, "quasiquote")) {
          if ((pairp(args) && (tail(args) === null))) {
            return xaPureSyntaxLoop(cons([xaQqExpandArgs(args), bnd, null], rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_equal(hn, "defmacro"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(xaPurePushItems(tail(tail(args)), bnd, null, rem));
          }
        } else if ((al_truthy(istop) && al_equal(hn, "module"))) {
          if ((pairp(args) && pairp(tail(args)))) {
            return xaPureSyntaxLoop(xaPurePushItems(tail(args), bnd, true, rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_equal(hn, "__xa_mod_top"))) {
          if ((pairp(args) && pairp(tail(args)))) {
            return xaPureSyntaxLoop(cons([nth(1n, args), bnd, true], rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_truthy(xaPureTopSkipP(hn)))) {
          return xaPureSyntaxLoop(rem);
        } else if (al_equal(hn, "defvar")) {
          throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
        } else if (al_equal(hn, "setq")) {
          throw new Error("Pure error: Alien is strictly pure; setq is not supported");
        } else if (al_equal(hn, "while")) {
          throw new Error("Pure error: Alien is strictly pure; while is not supported");
        } else if ((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            const ps = nth(1n, args);
            const fntps = (
              pairp(head(args))
                ? xaStrListToAvl(nth(2n, xaParseFnHdr(head(args), "Function error")), null)
                : null
            );
            const nbnd = xaSymSetAddList(xaPureParamNames(ps, null), bnd);
            const sig = xaSplitDefunSig(tail(tail(args)));
            const s1 = xaPurePushItems(nth(4n, sig), nbnd, null, xaPurePushParamPreds(ps, nbnd, rem));
            const sp = (
              (al_truthy(head(sig)) && pairp(nth(1n, sig)))
                ? xaSplitRetRefinementTp(nth(1n, sig), null, null, fntps)
                : cons(null, null)
            );
            const s2 = ((tail(sp) === null) ? s1 : cons([tail(sp), xaAvlPut("result", true, nbnd), null], s1));
            return xaPureSyntaxLoop(s2);
          }
        } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else if (al_truthy(xaProperListP(head(args)))) {
            return xaPureSyntaxLoop(xaPurePushLet(head(args), bnd, tail(args), rem, null));
          } else {
            return xaPureSyntaxLoop(xaPurePushItems(args, bnd, null, rem));
          }
        } else if (al_equal(hn, "let*")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(xaPurePushLetstar(head(args), bnd, tail(args), rem));
          }
        } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            const nbnd = xaSymSetAddList(xaPureParamNames(xaPureIdChk(head(args)), null), bnd);
            return xaPureSyntaxLoop(cons([nth(1n, args), bnd, null], xaPurePushItems(tail(tail(args)), nbnd, null, rem)));
          }
        } else if (al_equal(hn, "lambda")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            const _idok = xaPureIdChk(head(args));
            const lh = xaParseLambdaHdr(args);
            const _retok = (
              (al_truthy(nth(2n, lh)) && al_truthy(xaLamRetHasUniqP(nth(3n, lh))))
                ? (() => { throw new Error("Type error: uniqueness annotation ! is not supported in lambda return type"); })()
                : true
            );
            const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
            return xaPureSyntaxLoop(xaPurePushItems(nth(4n, lh), nbnd, null, rem));
          }
        } else if (al_equal(hn, "cond")) {
          return xaPureSyntaxLoop(xaPurePushCond(args, bnd, rem));
        } else if (al_equal(hn, "case")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(cons([head(args), bnd, null], xaPurePushCase(tail(args), bnd, rem)));
          }
        } else if (al_equal(hn, "match")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(cons([head(args), bnd, null], xaPurePushMatch(tail(args), bnd, null, rem)));
          }
        } else if (al_equal(hn, "recv-match")) {
          return xaPureSyntaxLoop(xaPurePushMatch(args, bnd, true, rem));
        } else {
          return xaPureSyntaxLoop(xaPurePushItems(args, bnd, null, rem));
        }
      }
    }
  }
}

/** Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation. */
export function xaPureTypedBinderP(ps: unknown): unknown {
  if (pairp(ps)) {
    if (pairp(head(ps))) {
      return true;
    } else {
      return xaPureTypedBinderP(tail(ps));
    }
  } else {
    return null;
  }
}

/** Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types. */
export function xaPureIdChkLoop(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed lambda/bind parameter specification");
  } else {
    const p = head(ps);
    if ((symbolp(p) && (al_bool((p === null)) === null))) {
      return xaPureIdChkLoop(tail(ps));
    } else if ((pairp(p) &&
      al_truthy(xaProperListP(p)) &&
      symbolp(head(p)) &&
      (al_bool((head(p) === null)) === null) &&
      pairp(tail(p)) &&
      (tail(tail(p)) === null))) {
      if (al_truthy(xaTypeIsUniqueP(nth(1n, p)))) {
        throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
      } else {
        return xaPureIdChkLoop(tail(ps));
      }
    } else {
      throw new Error("Malformed lambda/bind parameter specification");
    }
  }
}

/** Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders. */
export function xaPureIdChk(ps: unknown): unknown {
  const _ok = xaPureIdChkLoop(ps);
  return ps;
}

/**
 * Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
 * typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
 */
export function xaChkBinderUniqLoop(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return true;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && al_truthy(xaTypeIsUniqueP(nth(1n, head(ps)))))) {
    throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
  } else {
    return xaChkBinderUniqLoop(tail(ps));
  }
}

/**
 * Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
 * `--no-typecheck`.
 */
export function xaChkBinderNotValuesLoop(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return true;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))))) {
    const _ok = xaChkNotValuesType(nth(1n, head(ps)));
    return xaChkBinderNotValuesLoop(tail(ps));
  } else {
    return xaChkBinderNotValuesLoop(tail(ps));
  }
}

/**
 * Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
 * `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
 */
export function xaChkLamHdrTypes(lh: unknown): unknown {
  const ps = nth(0n, lh);
  const _uq = xaChkBinderUniqLoop(ps);
  const _nv = xaChkBinderNotValuesLoop(ps);
  if ((al_truthy(nth(2n, lh)) && al_truthy(xaLamRetHasUniqP(nth(3n, lh))))) {
    throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind");
  } else {
    return true;
  }
}

/** Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`). */
export function xaCheckPureSyntax(forms: unknown): unknown {
  return xaPureSyntaxLoop(xaPurePushItems(forms, null, true, null));
}

/** Tests whether an ASCII byte is a valid leading character for a module name segment (`A-Z`, `a-z`, `_`). */
export function xaModAlphaP(c: unknown): unknown {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_equal(c, 95n))
  );
}

/** Tests whether an ASCII byte is valid after the first character of a module name segment (alphanumeric, `_`, `-`). */
export function xaModRestP(c: unknown): unknown {
  return al_or(xaModAlphaP(c), () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_equal(c, 45n)));
}

/** Tail-recursive character check over positions `1..n-1` of a single module name or alias segment. */
export function xaModValidSegLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaModRestP(al_at(s, i)))) {
    return xaModValidSegLoop(s, (i + 1n), n);
  } else {
    return null;
  }
}

/** Validates a single module alias segment (1–64 chars, leading alpha/underscore, rest alphanumeric/`_`/`-`). */
export function xaModValidSegP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? (
            (al_len(s) <= 64n)
              ? (al_truthy(xaModAlphaP(al_at(s, 0n))) ? xaModValidSegLoop(s, 1n, al_len(s)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Tail-recursive validator for dotted module names ensuring 1–8 non-empty valid segments separated by `.`. */
export function xaModValidNameLoop(s: unknown, i: unknown, n: unknown, dotstart: unknown, segCnt: unknown): unknown {
  if ((i >= n)) {
    return (al_bool((i > dotstart)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if (al_equal(c, 46n)) {
      if ((al_equal(i, dotstart) || (segCnt >= 8n))) {
        return null;
      } else {
        return xaModValidNameLoop(s, (i + 1n), n, (i + 1n), (segCnt + 1n));
      }
    } else if (al_equal(i, dotstart)) {
      if (al_truthy(xaModAlphaP(c))) {
        return xaModValidNameLoop(s, (i + 1n), n, dotstart, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xaModRestP(c))) {
      return xaModValidNameLoop(s, (i + 1n), n, dotstart, segCnt);
    } else {
      return null;
    }
  }
}

/** Validates a module name string (1–64 chars, 1–8 dot-separated identifier segments). */
export function xaModValidNameP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? ((al_len(s) <= 64n) ? xaModValidNameLoop(s, 0n, al_len(s), 0n, 1n) : null)
          : null
      )
      : null
  );
}

/** Tail-recursively locates the last `/` byte index in a symbol name (or `-1` if unqualified). */
export function xaModLastSlash(s: unknown, i: unknown, last: unknown): unknown {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xaModLastSlash(s, (i + 1n), (al_equal(al_at(s, i), 47n) ? i : last));
  }
}

/** Fast-path scan checking whether top-level forms contain any `module` or `import` declarations. */
export function xaModHasFormsP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "module") || al_equal(hn, "import"))) {
        return true;
      } else {
        return xaModHasFormsP(tail(forms));
      }
    } else {
      return xaModHasFormsP(tail(forms));
    }
  }
}

/** Validates that a declared or exported identifier is a symbol without `/` and returns its lowercased name. */
export function xaModCheckNoSlashSym(sym_2: unknown, what: unknown): unknown {
  if ((symbolp(sym_2) === null)) {
    throw new Error(("Module error: expected identifier for " + what));
  } else {
    const s = al_str(sym_2);
    if ((stringFind(s, "/", 0n) >= 0n)) {
      throw new Error(("Module error: identifier cannot contain '/': " + s));
    } else {
      return stringDowncase(s);
    }
  }
}

/** Lowercase name of a `(trait (Name a) ...)` declaration inside a module, rejecting a hand-written `/`. */
export function xaModTraitDeclName(f: unknown, mname: unknown): unknown {
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return xaModCheckNoSlashSym(head(hdr), ("trait in module " + mname));
  } else {
    throw new Error(("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...) in module " + mname));
  }
}

/**
 * Recognizes a Wave-T11 default method entry of a trait body, `(def le ((x a) (y a)) -> bool ...)` (also
 * spelled `defun`), whose member name is its second element and not its head. A trait method is always a
 * member of the trait, so the private `def-` and `defun-local` heads are not default method entries and
 * `xa-tr-chk-trait-entry` rejects a trait that uses one.
 */
export function xaModTraitDefEntryP(m: unknown): unknown {
  return (
    pairp(m)
      ? (
        symbolp(head(m))
          ? (
            (!(head(m) === null))
              ? (
                al_truthy(xaTrTraitDefHeadP(stringDowncase(al_str(head(m)))))
                  ? (pairp(tail(m)) && (symbolp(nth(1n, m)) && al_bool((!(nth(1n, m) === null)))))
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
 * Lowercase method names a module trait declares, each a member of the module callable as `m/<method>`; a
 * default method contributes its own name (`le`), never the `def` head that introduces it, so a defaulted
 * method is exported, kept private and imported exactly as a declared one is. The `:super` clause and its
 * operand name no method and are skipped; a malformed method is left for the trait validator to report.
 */
export function xaModTraitMethodNames(ms: unknown, mname: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return reverse(acc);
  } else if (al_truthy(xaTrSuperKwP(head(ms)))) {
    return xaModTraitMethodNames((pairp(tail(ms)) ? tail(tail(ms)) : null), mname, acc);
  } else {
    const m = head(ms);
    const _pv = xaTrChkTraitEntry(m, ("in module " + mname));
    const mh = (al_truthy(xaModTraitDefEntryP(m)) ? nth(1n, m) : (pairp(m) ? head(m) : null));
    return xaModTraitMethodNames(tail(ms), mname, (
      (symbolp(mh) && (!(mh === null)))
        ? cons(xaModCheckNoSlashSym(mh, ("trait method in module " + mname)), acc)
        : acc
    ));
  }
}

/**
 * Registers a module trait and its methods in the module definition table, so they are qualified, exported,
 * kept private and imported exactly as the module's functions and types are.
 */
export function xaModAddTraitDefs(names: unknown, defmap: unknown): unknown {
  if ((names === null)) {
    return defmap;
  } else {
    return xaModAddTraitDefs(tail(names), xaAvlPut(head(names), true, defmap));
  }
}

/** Maps each trait a module declares to its method names, so `(export Ord)` exports the trait's methods with it. */
export function xaModTraitExpMap(body: unknown, mname: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "trait") &&
      pairp(tail(f)))) {
      return xaModTraitExpMap(tail(body), mname, xaAvlPut(xaModTraitDeclName(f, mname), xaModTraitMethodNames(tail(tail(f)), mname, null), acc));
    } else {
      return xaModTraitExpMap(tail(body), mname, acc);
    }
  }
}

/**
 * Extends an export list with the methods of every exported trait: exporting a trait exports the interface it
 * declares, while an unexported trait and its methods stay private to the module.
 */
export function xaModAddTraitExports(exps: unknown, tmap: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return reverse(acc);
  } else {
    const e = head(exps);
    const hit = xaAvlGet(e, tmap);
    const nacc = ((hit === null) ? cons(e, acc) : xaRevPrepend(tail(hit), cons(e, acc)));
    return xaModAddTraitExports(tail(exps), tmap, nacc);
  }
}

/**
 * Registers generated `<struct>-<field>` and `<struct>-with-<field>` names in a module's definition table, stopping
 * at an improper tail so the field validator (not a car of a non-pair) reports a malformed field list.
 */
export function xaModAddStructDefs(nstr: unknown, fields: unknown, defmap: unknown): unknown {
  if ((!pairp(fields))) {
    return defmap;
  } else {
    const fnm = stringDowncase(al_str(xaMacFieldName(head(fields))));
    const __th_1 = defmap;
    const __th_2 = xaAvlPut((nstr + ("-" + fnm)), true, __th_1);
    const __th_3 = xaAvlPut((nstr + ("-with-" + fnm)), true, __th_2);
    return xaModAddStructDefs(nstr, tail(fields), __th_3);
  }
}

/**
 * Registers generated `<variant>-<field>` accessor names in a module's definition table, stopping at an improper
 * tail so the post-expansion variant validator reports the malformed spec.
 */
export function xaModAddDataVarDefs(vname: unknown, fspecs: unknown, defmap: unknown): unknown {
  if ((!pairp(fspecs))) {
    return defmap;
  } else {
    const fnm = stringDowncase(al_str(xaMacFieldName(head(fspecs))));
    return xaModAddDataVarDefs(vname, tail(fspecs), xaAvlPut((vname + ("-" + fnm)), true, defmap));
  }
}

/**
 * Registers ADT variant constructors, `<variant>-p` predicates, field accessors, and nullary/ctor tags for a module
 * (an improper variant list is left to the post-expansion `data` validator).
 */
export function xaModAddDataVars(tname: unknown, vars: unknown, defmap: unknown, adtset: unknown, mname: unknown): unknown {
  if ((!pairp(vars))) {
    return cons(defmap, adtset);
  } else {
    const v = head(vars);
    const vsym = (symbolp(v) ? v : (pairp(v) ? head(v) : null));
    const vn = xaModCheckNoSlashSym(vsym, ("variant of " + tname));
    const fspecs = (symbolp(v) ? null : tail(v));
    const d1 = xaAvlPut(vn, true, xaAvlPut((vn + "-p"), true, defmap));
    const d2 = xaModAddDataVarDefs(vn, fspecs, d1);
    const a1 = xaAvlPut(vn, ((fspecs === null) ? sym("nullary") : sym("ctor")), adtset);
    return xaModAddDataVars(tname, tail(vars), d2, a1, mname);
  }
}

/** Collects and validates bare symbol names from an `(export ...)` declaration inside a module. */
export function xaModAddExportsLoop(syms: unknown, mname: unknown, exps: unknown): unknown {
  if ((syms === null)) {
    return exps;
  } else {
    const nm = xaModCheckNoSlashSym(head(syms), ("export in module " + mname));
    return xaModAddExportsLoop(tail(syms), mname, cons(nm, exps));
  }
}

/** Prescans a module body to seed `typmap` with all declared struct, data, and type alias arities so single-field structs resolve forward type references. */
export function xaModPrescanTypes(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tn = nth(0n, hinfo);
        return xaModPrescanTypes(tail(body), xaAvlPut(tn, nth(1n, hinfo), acc));
      } else {
        return xaModPrescanTypes(tail(body), acc);
      }
    } else {
      return xaModPrescanTypes(tail(body), acc);
    }
  }
}

/**
 * Rejects a module-level `type`/`struct`/`data` name that is empty, starts with `!`, or is a builtin type name
 * (`i64`, `str`, `t`, `any`, ...): flattening would rebind it to `<mod>/<name>` in every importer's annotations.
 */
export function xaModChkTypeName(tname: unknown, mname: unknown): unknown {
  if ((al_equal(al_len(tname), 0n) ||
    al_equal(al_at(tname, 0n), 33n) ||
    al_truthy(xaBuiltinTypeNameP(tname)))) {
    throw new Error(("Module error: cannot define builtin type name " + (tname + (" in module " + mname))));
  } else {
    return true;
  }
}

/** Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise. */
export function xaModSymListLen(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if ((pairp(xs) && symbolp(head(xs)) && (!(head(xs) === null)) && (!(al_eq(head(xs), true))))) {
    return xaModSymListLen(tail(xs), (acc + 1n));
  } else {
    return -1n;
  }
}

/** Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil. */
export function xaModTryTypeHdr(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))))) {
    return cons(stringDowncase(al_str(hdr)), 0n);
  } else if ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null)) && (!(al_eq(head(hdr), true))))) {
    const n = xaModSymListLen(tail(hdr), 0n);
    if ((n >= 0n)) {
      return cons(stringDowncase(al_str(head(hdr))), n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints. */
export function xaModPrescanTypesSafe(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        const hi = xaModTryTypeHdr(nth(1n, f));
        if ((hi === null)) {
          return xaModPrescanTypesSafe(tail(body), acc);
        } else {
          return xaModPrescanTypesSafe(tail(body), xaAvlPut(head(hi), tail(hi), acc));
        }
      } else {
        return xaModPrescanTypesSafe(tail(body), acc);
      }
    } else {
      return xaModPrescanTypesSafe(tail(body), acc);
    }
  }
}

/** Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items. */
export function xaModPrescanExpSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else if ((pairp(syms) && symbolp(head(syms)))) {
    return xaModPrescanExpSyms(tail(syms), xaAvlPut(stringDowncase(al_str(head(syms))), true, acc));
  } else if (pairp(syms)) {
    return xaModPrescanExpSyms(tail(syms), acc);
  } else {
    return acc;
  }
}

/** Walks a module body collecting all declared export names into an AVL set. */
export function xaModPrescanModExports(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "export"))) {
      return xaModPrescanModExports(tail(body), xaModPrescanExpSyms(tail(f), acc));
    } else {
      return xaModPrescanModExports(tail(body), acc);
    }
  }
}

/** Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses. */
export function xaModFilterExpTypes(ks: unknown, typmap: unknown, expset: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if ((!(xaSbHasP(k, expset) === null))) {
      return xaModFilterExpTypes(tail(ks), typmap, expset, xaAvlPut(k, tail(xaAvlGet(k, typmap)), acc));
    } else {
      return xaModFilterExpTypes(tail(ks), typmap, expset, acc);
    }
  }
}

/** Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs. */
export function xaModPrescanModExptyps(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      al_truthy(xaProperListP(f)))) {
      const mname = stringDowncase(al_str(nth(1n, f)));
      if ((al_truthy(xaModValidNameP(mname)) && (xaAvlGet(mname, acc) === null))) {
        const body = tail(tail(f));
        const typs = xaModPrescanTypesSafe(body, null);
        const exps = xaModPrescanModExports(body, null);
        const exptyps = xaModFilterExpTypes(xaAvlKeysStk([typs], null), typs, exps, null);
        return xaModPrescanModExptyps(tail(forms), xaAvlPut(mname, exptyps, acc));
      } else {
        return xaModPrescanModExptyps(tail(forms), acc);
      }
    } else {
      return xaModPrescanModExptyps(tail(forms), acc);
    }
  }
}

/** Non-throwing option scan for `(import mod ...)` returning `(has-as has-only onlyset)` for field-type hints. */
export function xaModScanImpOpts(opts: unknown, hasas: unknown, hasonly: unknown, onlyset: unknown): unknown {
  if ((pairp(opts) === null)) {
    return [hasas, hasonly, onlyset];
  } else {
    const kw = head(opts);
    if ((!symbolp(kw))) {
      return [true, null, null];
    } else {
      const ks = stringDowncase(al_str(kw));
      if (al_equal(ks, ":as")) {
        if (pairp(tail(opts))) {
          return xaModScanImpOpts(tail(tail(opts)), true, hasonly, onlyset);
        } else {
          return [true, null, null];
        }
      } else if (al_equal(ks, ":only")) {
        if ((pairp(tail(opts)) && al_truthy(xaProperListP(nth(1n, opts))))) {
          return xaModScanImpOpts(tail(tail(opts)), hasas, true, xaModPrescanExpSyms(nth(1n, opts), onlyset));
        } else {
          return [true, null, null];
        }
      } else {
        return [true, null, null];
      }
    }
  }
}

/** Copies exported type declarations from an unqualified imported module (optionally filtered by `:only`) into `stbl`. */
export function xaModPutImpTdecls(ks: unknown, typmap: unknown, hasonly: unknown, onlyset: unknown, stbl: unknown): unknown {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    if ((al_truthy(hasonly) && (xaSbHasP(k, onlyset) === null))) {
      return xaModPutImpTdecls(tail(ks), typmap, hasonly, onlyset, stbl);
    } else {
      const ar = tail(xaAvlGet(k, typmap));
      return xaModPutImpTdecls(tail(ks), typmap, hasonly, onlyset, xaAvlPut(("__typ_decl:" + k), [true, ar, null], stbl));
    }
  }
}

/** Updates a module body's field-type declaration table when an unqualified `(import mod ...)` brings types in scope. */
export function xaModScanImpDecls(impform: unknown, modExptyps: unknown, decls: unknown): unknown {
  if ((al_truthy(xaProperListP(impform)) && pairp(tail(impform)) && symbolp(nth(1n, impform)))) {
    const tname = stringDowncase(al_str(nth(1n, impform)));
    const mhit = xaAvlGet(tname, modExptyps);
    if ((mhit === null)) {
      return decls;
    } else {
      const opts = xaModScanImpOpts(tail(tail(impform)), null, null, null);
      const hasas = nth(0n, opts);
      const hasonly = nth(1n, opts);
      const onlyset = nth(2n, opts);
      const exptyps = tail(mhit);
      if (al_truthy(hasas)) {
        return decls;
      } else {
        return xaModPutImpTdecls(xaAvlKeysStk([exptyps], null), exptyps, hasonly, onlyset, decls);
      }
    }
  } else {
    return decls;
  }
}

/**
 * Scans a `module` body to collect exports, local defs, type arities, and ADT constructors while forbidding
 * nested modules.
 */
export function xaModScanBody(body: unknown, mname: unknown, exps: unknown, defmap: unknown, typmap: unknown, adtset: unknown, fieldDecls: unknown, modExptyps: unknown): unknown {
  if ((body === null)) {
    return [reverse(exps), defmap, typmap, adtset];
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "module")) {
        throw new Error("Module error: nested modules are not allowed");
      } else if (al_equal(hn, "import")) {
        return xaModScanBody(tail(body), mname, exps, defmap, typmap, adtset, xaModScanImpDecls(f, modExptyps, fieldDecls), modExptyps);
      } else if (al_equal(hn, "export")) {
        if ((xaProperListP(f) === null)) {
          throw new Error(("Module error: invalid export form in module " + mname));
        } else {
          return xaModScanBody(tail(body), mname, xaModAddExportsLoop(tail(f), mname, exps), defmap, typmap, adtset, fieldDecls, modExptyps);
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const hdr = nth(1n, f);
        const nm = (
          pairp(hdr)
            ? (() => {
              const hi = xaParseFnHdr(hdr, "Function error");
              return xaModCheckNoSlashSym(head(hdr), (hn + " in module " + mname));
            })()
            : xaModCheckNoSlashSym(hdr, (hn + " in module " + mname))
        );
        return xaModScanBody(tail(body), mname, exps, xaAvlPut(nm, true, defmap), typmap, adtset, fieldDecls, modExptyps);
      } else if (al_equal(hn, "defmacro")) {
        const nm = xaModCheckNoSlashSym(nth(1n, f), (hn + " in module " + mname));
        return xaModScanBody(tail(body), mname, exps, xaAvlPut(nm, true, defmap), typmap, adtset, fieldDecls, modExptyps);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        if ((pairp(tail(f)) === null)) {
          throw new Error(("Module error: invalid struct in module " + mname));
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
          const sname = nth(0n, hinfo);
          const _chk = (
            (stringFind(sname, "/", 0n) >= 0n)
              ? (() => { throw new Error(("Module error: struct name cannot contain '/': " + sname)); })()
              : true
          );
          const _bchk = xaModChkTypeName(sname, mname);
          const _pchk = (
            al_truthy(xaProperListP(f))
              ? true
              : (() => { throw new Error("Struct error: malformed struct form"); })()
          );
          const mp = xaSplitModPrefix(sname);
          const tpset = xaStrListToAvl(nth(2n, hinfo), null);
          const stbl = xaModPutTdecls(xaAvlKeysStk([typmap], null), typmap, fieldDecls);
          const fields = xaMacStructFieldsInWith(f, stbl, tpset);
          const d0 = xaAvlPut(sname, true, xaAvlPut(("make-" + sname), true, xaAvlPut((sname + "-p"), true, defmap)));
          const d1 = xaModAddStructDefs(sname, fields, d0);
          return xaModScanBody(tail(body), mname, exps, d1, xaAvlPut(sname, nth(1n, hinfo), typmap), adtset, fieldDecls, modExptyps);
        }
      } else if (al_equal(hn, "data")) {
        if ((pairp(tail(f)) === null)) {
          throw new Error(("Module error: invalid data type in module " + mname));
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
          const tname = nth(0n, hinfo);
          const _chk = (
            (stringFind(tname, "/", 0n) >= 0n)
              ? (() => { throw new Error(("Module error: data name cannot contain '/': " + tname)); })()
              : true
          );
          const _bchk = xaModChkTypeName(tname, mname);
          const d0 = xaAvlPut(tname, true, xaAvlPut((tname + "-p"), true, defmap));
          const res = xaModAddDataVars(tname, tail(tail(f)), d0, adtset, mname);
          return xaModScanBody(tail(body), mname, exps, head(res), xaAvlPut(tname, nth(1n, hinfo), typmap), tail(res), fieldDecls, modExptyps);
        }
      } else if (al_equal(hn, "type")) {
        if (((xaProperListP(f) === null) || (!(al_equal(xaListLen(f), 3n))))) {
          throw new Error("Type error: expected (type Name Target)");
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
          const tname = nth(0n, hinfo);
          const _chk = (
            (stringFind(tname, "/", 0n) >= 0n)
              ? (() => { throw new Error(("Module error: type alias name cannot contain '/': " + tname)); })()
              : true
          );
          const _bchk = xaModChkTypeName(tname, mname);
          return xaModScanBody(tail(body), mname, exps, xaAvlPut(tname, true, defmap), xaAvlPut(tname, nth(1n, hinfo), typmap), adtset, fieldDecls, modExptyps);
        }
      } else if (al_equal(hn, "trait")) {
        return xaModScanBody(tail(body), mname, exps, xaModAddTraitDefs(cons(xaModTraitDeclName(f, mname), xaModTraitMethodNames(tail(tail(f)), mname, null)), defmap), typmap, adtset, fieldDecls, modExptyps);
      } else {
        return xaModScanBody(tail(body), mname, exps, defmap, typmap, adtset, fieldDecls, modExptyps);
      }
    } else {
      return xaModScanBody(tail(body), mname, exps, defmap, typmap, adtset, fieldDecls, modExptyps);
    }
  }
}

/** Verifies every symbol listed in `(export ...)` is actually defined in the module and builds its export AVL set. */
export function xaModVerifyExports(exps: unknown, defmap: unknown, mname: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return acc;
  } else {
    const e = head(exps);
    if ((xaSbHasP(e, defmap) === null)) {
      throw new Error(("Module error: exported symbol " + (e + (" is not defined in module " + mname))));
    } else {
      return xaModVerifyExports(tail(exps), defmap, mname, xaAvlPut(e, true, acc));
    }
  }
}

/** Collects the set of `defmacro` names defined inside a module body for import-clash and hygiene checks. */
export function xaModMacroNames(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "defmacro") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)))) {
      return xaModMacroNames(tail(body), xaAvlPut(stringDowncase(al_str(nth(1n, f))), true, acc));
    } else {
      return xaModMacroNames(tail(body), acc);
    }
  }
}

/** Pass 1 of module expansion: registers all module interfaces (exports/defs/types/ADTs/macros) and top-level symbols. */
export function xaModCollectLoop(forms: unknown, modmap: unknown, topdefs: unknown, toptypes: unknown, topadt: unknown, globalDecls: unknown, modExptyps: unknown): unknown {
  if ((forms === null)) {
    return [modmap, topdefs, toptypes, topadt];
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "module")) {
        if (((xaProperListP(f) === null) || (pairp(tail(f)) === null) || (symbolp(nth(1n, f)) === null))) {
          throw new Error("Module error: expected (module name ...)");
        } else {
          const mname = stringDowncase(al_str(nth(1n, f)));
          if ((xaModValidNameP(mname) === null)) {
            throw new Error(("Module error: invalid module name " + al_str(nth(1n, f))));
          } else if ((!(xaSbHasP(mname, modmap) === null))) {
            throw new Error(("Module error: duplicate module " + mname));
          } else {
            const pretyps = xaModPrescanTypes(tail(tail(f)), null);
            const sc = xaModScanBody(tail(tail(f)), mname, null, null, pretyps, null, globalDecls, modExptyps);
            const exps = xaModAddTraitExports(nth(0n, sc), xaModTraitExpMap(tail(tail(f)), mname, null), null);
            const defmap = nth(1n, sc);
            const typmap = nth(2n, sc);
            const adtset = nth(3n, sc);
            const expmap = xaModVerifyExports(exps, defmap, mname, null);
            const mrec = [expmap, defmap, typmap, adtset, xaModMacroNames(tail(tail(f)), null)];
            return xaModCollectLoop(tail(forms), xaAvlPut(mname, mrec, modmap), topdefs, toptypes, topadt, globalDecls, modExptyps);
          }
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const hdr = nth(1n, f);
        const nm = (
          pairp(hdr)
            ? (() => {
              const hi = xaParseFnHdr(hdr, "Function error");
              return xaModCheckNoSlashSym(head(hdr), hn);
            })()
            : xaModCheckNoSlashSym(hdr, hn)
        );
        return xaModCollectLoop(tail(forms), modmap, xaAvlPut(nm, true, topdefs), toptypes, topadt, globalDecls, modExptyps);
      } else if (al_equal(hn, "defmacro")) {
        const nm = xaModCheckNoSlashSym(nth(1n, f), hn);
        return xaModCollectLoop(tail(forms), modmap, xaAvlPut(nm, true, topdefs), toptypes, topadt, globalDecls, modExptyps);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sname = nth(0n, hinfo);
        const _chk = (
          (stringFind(sname, "/", 0n) >= 0n)
            ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + sname)); })()
            : true
        );
        return xaModCollectLoop(tail(forms), modmap, topdefs, xaAvlPut(sname, nth(1n, hinfo), toptypes), topadt, globalDecls, modExptyps);
      } else if (al_equal(hn, "data")) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tname = nth(0n, hinfo);
        const _chk = (
          (stringFind(tname, "/", 0n) >= 0n)
            ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + tname)); })()
            : true
        );
        const res = xaModAddDataVars(tname, tail(tail(f)), topdefs, topadt, "");
        return xaModCollectLoop(tail(forms), modmap, head(res), xaAvlPut(tname, nth(1n, hinfo), toptypes), tail(res), globalDecls, modExptyps);
      } else if (al_equal(hn, "type")) {
        if (((xaProperListP(f) === null) || (!(al_equal(xaListLen(f), 3n))))) {
          throw new Error("Type error: expected (type Name Target)");
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
          const tname = nth(0n, hinfo);
          const _chk = (
            (stringFind(tname, "/", 0n) >= 0n)
              ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + tname)); })()
              : true
          );
          return xaModCollectLoop(tail(forms), modmap, topdefs, xaAvlPut(tname, nth(1n, hinfo), toptypes), topadt, globalDecls, modExptyps);
        }
      } else {
        return xaModCollectLoop(tail(forms), modmap, topdefs, toptypes, topadt, globalDecls, modExptyps);
      }
    } else {
      return xaModCollectLoop(tail(forms), modmap, topdefs, toptypes, topadt, globalDecls, modExptyps);
    }
  }
}

/** Validates an `:only (...)` import list against the target module's export table. */
export function xaModParseOnlyList(syms: unknown, tname: unknown, expmap: unknown, onlyset: unknown): unknown {
  if ((syms === null)) {
    return onlyset;
  } else {
    const s = xaModCheckNoSlashSym(head(syms), (":only import of " + tname));
    if ((xaSbHasP(s, expmap) === null)) {
      throw new Error(("Module error: symbol " + (s + (" is not exported by module " + tname))));
    } else {
      return xaModParseOnlyList(tail(syms), tname, expmap, xaAvlPut(s, true, onlyset));
    }
  }
}

/**
 * Parses `:as <alias>` and `:only (...)` clauses on an `(import ...)` declaration, rejecting duplicates or
 * unknown options.
 */
export function xaModParseImpOpts(opts: unknown, tname: unknown, expmap: unknown, alias: unknown, onlyset: unknown, hasonly: unknown): unknown {
  if ((opts === null)) {
    return [alias, onlyset, hasonly];
  } else {
    const kw = head(opts);
    if ((symbolp(kw) === null)) {
      throw new Error(("Module error: invalid import option in import of " + tname));
    } else {
      const ks = stringDowncase(al_str(kw));
      if (al_equal(ks, ":as")) {
        if ((!(alias === null))) {
          throw new Error(("Module error: duplicate :as option in import of " + tname));
        } else if (((pairp(tail(opts)) === null) || (symbolp(nth(1n, opts)) === null))) {
          throw new Error(("Module error: invalid :as option in import of " + tname));
        } else {
          const al = stringDowncase(al_str(nth(1n, opts)));
          if ((xaModValidSegP(al) === null)) {
            throw new Error(("Module error: invalid import alias " + al_str(nth(1n, opts))));
          } else {
            return xaModParseImpOpts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly);
          }
        }
      } else if (al_equal(ks, ":only")) {
        if ((al_truthy(hasonly) || (pairp(tail(opts)) === null) || (xaProperListP(nth(1n, opts)) === null))) {
          throw new Error(("Module error: invalid :only option in import of " + tname));
        } else {
          const os = xaModParseOnlyList(nth(1n, opts), tname, expmap, null);
          return xaModParseImpOpts(tail(tail(opts)), tname, expmap, alias, os, true);
        }
      } else {
        throw new Error(("Module error: unknown import option " + ks));
      }
    }
  }
}

/**
 * Binds unqualified imported names, rejecting conflicts with module-local or top-level definitions (deferred in
 * isolated Phase-1 XIF discovery where an unknown sibling type may still be provisional), imported macros, or
 * other imports.
 */
export function xaModBindUnqualKeys(keys: unknown, tname: unknown, curmod: unknown, localdefs: unknown, unqual: unknown, macset: unknown, partial: unknown): unknown {
  if ((keys === null)) {
    return unqual;
  } else {
    const k = head(keys);
    if (((partial === null) && (!(curmod === null)) && (!(xaSbHasP(k, localdefs) === null)))) {
      throw new Error(("Module error: ambiguous import of " + (k + (" conflicts with local definition in " + curmod))));
    } else {
      const _mclash = (((!(partial === null)) || (!(curmod === null)) || (xaSbHasP(k, localdefs) === null)) ? true : ((!(xaSbHasP(k, macset) === null)) ? (() => { throw new Error(("Module error: local definition of " + (k + (" conflicts with imported macro " + (tname + ("/" + k)))))); })() : (() => { throw new Error(("Module error: top-level definition of " + (k + (" conflicts with imported " + (tname + ("/" + k)))))); })()));
      const prev = xaAvlGet(k, unqual);
      const nq = (tname + ("/" + k));
      if (((!(prev === null)) && (!(al_equal(tail(tail(prev)), nq))))) {
        throw new Error(("Module error: ambiguous unqualified import of " + (k + (" from " + (head(tail(prev)) + (" and " + tname))))));
      } else {
        return xaModBindUnqualKeys(tail(keys), tname, curmod, localdefs, xaAvlPut(k, cons(tname, nq), unqual), macset, partial);
      }
    }
  }
}

/** Copies all keys from an AVL set `ks` into `dst` (used to union repeated `:as` `:only` import sets). */
export function xaModAvlUnion(ks: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    return xaModAvlUnion(tail(ks), xaAvlPut(head(ks), true, dst));
  }
}

/** Parses `:as <alias>` and `:only (...)` options on a deferred Phase-1 sibling `(import ...)` without validating export membership yet. */
export function xaModParseDeferredImpOpts(opts: unknown, tname: unknown, alias: unknown, hasonly: unknown): unknown {
  if ((opts === null)) {
    return alias;
  } else {
    const kw = head(opts);
    if ((symbolp(kw) === null)) {
      throw new Error(("Module error: invalid import option in import of " + tname));
    } else {
      const ks = stringDowncase(al_str(kw));
      if (al_equal(ks, ":as")) {
        if ((!(alias === null))) {
          throw new Error(("Module error: duplicate :as option in import of " + tname));
        } else if (((pairp(tail(opts)) === null) || (symbolp(nth(1n, opts)) === null))) {
          throw new Error(("Module error: invalid :as option in import of " + tname));
        } else {
          const al = stringDowncase(al_str(nth(1n, opts)));
          if ((xaModValidSegP(al) === null)) {
            throw new Error(("Module error: invalid import alias " + al_str(nth(1n, opts))));
          } else {
            return xaModParseDeferredImpOpts(tail(tail(opts)), tname, al, hasonly);
          }
        }
      } else if (al_equal(ks, ":only")) {
        if ((al_truthy(hasonly) || (pairp(tail(opts)) === null) || (xaProperListP(nth(1n, opts)) === null))) {
          throw new Error(("Module error: invalid :only option in import of " + tname));
        } else {
          return xaModParseDeferredImpOpts(tail(tail(opts)), tname, alias, true);
        }
      } else {
        throw new Error(("Module error: unknown import option " + ks));
      }
    }
  }
}

/**
 * Processes one `(import mod [:as alias] [:only ...])` form, validating module existence and updating
 * alias/unqualified maps.
 */
export function xaModProcessImport(impform: unknown, curmod: unknown, localdefs: unknown, unqual: unknown, aliases: unknown, modmap: unknown, partial: unknown): unknown {
  if (((xaProperListP(impform) === null) ||
    (pairp(tail(impform)) === null) ||
    (symbolp(nth(1n, impform)) === null))) {
    throw new Error("Module error: invalid import declaration");
  } else {
    const tname = stringDowncase(al_str(nth(1n, impform)));
    if ((xaModValidNameP(tname) === null)) {
      throw new Error(("Module error: invalid module name " + al_str(nth(1n, impform))));
    } else if (((!(curmod === null)) && al_equal(tname, curmod))) {
      throw new Error(("Module error: module cannot import itself: " + curmod));
    } else {
      const mhit = xaAvlGet(tname, modmap);
      if ((mhit === null)) {
        if ((partial === null)) {
          throw new Error(("Module error: unknown module " + tname));
        } else {
          const alias = xaModParseDeferredImpOpts(tail(tail(impform)), tname, null, null);
          const apfx = ((alias === null) ? tname : alias);
          const aprev = xaAvlGet(apfx, aliases);
          if (((!(aprev === null)) && (!(al_equal(head(tail(aprev)), tname))))) {
            throw new Error(("Module error: duplicate import alias " + apfx));
          } else {
            return cons(unqual, xaAvlPut(apfx, [tname, null, null, true], aliases));
          }
        }
      } else {
        const mrec = tail(mhit);
        const expmap = nth(0n, mrec);
        const opts = xaModParseImpOpts(tail(tail(impform)), tname, expmap, null, null, null);
        const alias = nth(0n, opts);
        const onlyset = nth(1n, opts);
        const hasonly = nth(2n, opts);
        const allowed = (al_truthy(hasonly) ? onlyset : expmap);
        const qallowed = ((alias === null) ? expmap : allowed);
        const apfx = ((alias === null) ? tname : alias);
        const aprev = xaAvlGet(apfx, aliases);
        if (((!(aprev === null)) && (!(al_equal(head(tail(aprev)), tname))))) {
          throw new Error(("Module error: duplicate import alias " + apfx));
        } else {
          const mqallowed = (
            (aprev === null)
              ? qallowed
              : xaModAvlUnion(xaAvlKeysStk([nth(1n, tail(aprev))], null), qallowed)
          );
          const naliases = xaAvlPut(apfx, [tname, mqallowed, expmap], aliases);
          if ((alias === null)) {
            const keys = xaAvlKeysStk([allowed], null);
            const nunqual = xaModBindUnqualKeys(keys, tname, curmod, localdefs, unqual, nth(4n, mrec), partial);
            return cons(nunqual, naliases);
          } else {
            return cons(unqual, naliases);
          }
        }
      }
    }
  }
}

/** Tests whether a module exports a declared `struct` or `data` type of the given name. */
export function xaModIsExportedTypeP(tmod: unknown, nm: unknown, modmap: unknown): unknown {
  const mhit = xaAvlGet(tmod, modmap);
  if ((mhit === null)) {
    return null;
  } else {
    const mrec = tail(mhit);
    return (
      al_bool((!(xaSbHasP(nm, nth(0n, mrec)) === null))) &&
      al_bool((!(xaSbHasP(nm, nth(2n, mrec)) === null)))
    );
  }
}

/** Looks up the generic type-parameter arity of an exported type in another module, or nil if not exported. */
export function xaModExportedTypeArity(tmod: unknown, nm: unknown, modmap: unknown): unknown {
  const mhit = xaAvlGet(tmod, modmap);
  if ((mhit === null)) {
    return null;
  } else {
    const mrec = tail(mhit);
    if ((xaSbHasP(nm, nth(0n, mrec)) === null)) {
      return null;
    } else {
      const thit = xaAvlGet(nm, nth(2n, mrec));
      if ((thit === null)) {
        return null;
      } else {
        return tail(thit);
      }
    }
  }
}

/** Tests whether a name is recorded as a nullary ADT variant constructor in an `adtset` table. */
export function xaModIsNullaryAdtP(nm: unknown, adtset: unknown): unknown {
  const hit = xaAvlGet(nm, adtset);
  return (al_bool((!(hit === null))) && al_eq(tail(hit), sym("nullary")));
}

/**
 * Checks whether an unqualified name resolves to a local or imported nullary ADT variant (rather than a
 * pattern variable).
 */
export function xaModIsAdtCtorP(nm: unknown, unqual: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const adtset = nth(3n, env);
  const modmap = nth(6n, env);
  if (((!(curmod === null)) && al_truthy(xaModIsNullaryAdtP(nm, adtset)))) {
    return true;
  } else {
    const uhit = xaAvlGet(nm, unqual);
    if ((uhit === null)) {
      return null;
    } else {
      const tmod = head(tail(uhit));
      const mhit = xaAvlGet(tmod, modmap);
      if ((mhit === null)) {
        return null;
      } else {
        const mrec = tail(mhit);
        return ((!(xaSbHasP(nm, nth(0n, mrec)) === null)) ? xaModIsNullaryAdtP(nm, nth(3n, mrec)) : null);
      }
    }
  }
}

/** Resolves and qualifies a symbol reference (value or type) against lexical scope, aliases, local defs, and imports. */
export function xaModRwSym(s: unknown, lex: unknown, istype: unknown, env: unknown): unknown {
  if ((symbolp(s) === null)) {
    return s;
  } else {
    const nm = stringDowncase(al_str(s));
    if ((al_equal(nm, "/") || al_equal(nm, "fx/") || al_equal(nm, "f64/"))) {
      return s;
    } else if (((istype === null) && (!(xaSbHasP(nm, lex) === null)))) {
      return s;
    } else if ((al_truthy(istype) && (!(xaSbHasP(nm, lex) === null)))) {
      return s;
    } else {
      const curmod = nth(0n, env);
      const defmap = nth(1n, env);
      const typmap = nth(2n, env);
      const unqual = nth(4n, env);
      const aliases = nth(5n, env);
      const modmap = nth(6n, env);
      const sl = xaModLastSlash(nm, 0n, -1n);
      if ((sl >= 0n)) {
        const pfx = al_sub(nm, 0n, sl);
        const mem = al_sub(nm, (sl + 1n), al_len(nm));
        if ((al_equal(al_len(pfx), 0n) || al_equal(al_len(mem), 0n))) {
          throw new Error(("Module error: invalid qualified symbol " + nm));
        } else {
          const ahit = xaAvlGet(pfx, aliases);
          if ((ahit === null)) {
            const mhit = xaAvlGet(pfx, modmap);
            if ((mhit === null)) {
              throw new Error(("Module error: undefined alias " + (pfx + (" in " + nm))));
            } else if ((xaSbHasP(mem, nth(0n, tail(mhit))) === null)) {
              throw new Error(("Module error: symbol " + (mem + (" is not exported by module " + pfx))));
            } else {
              throw new Error(("Module error: module " + (pfx + (" is not imported for " + nm))));
            }
          } else {
            const rec = tail(ahit);
            const tm = nth(0n, rec);
            if ((pairp(tail(tail(tail(rec)))) && al_truthy(nth(3n, rec)))) {
              return stringToSymbol((tm + ("/" + mem)));
            } else if ((xaSbHasP(mem, nth(2n, rec)) === null)) {
              throw new Error(("Module error: symbol " + (mem + (" is not exported by module " + tm))));
            } else if ((xaSbHasP(mem, nth(1n, rec)) === null)) {
              throw new Error(("Module error: symbol " + (mem + (" is not imported from module " + tm))));
            } else {
              return stringToSymbol((tm + ("/" + mem)));
            }
          }
        }
      } else if (al_truthy(istype)) {
        if (((!(curmod === null)) && (!(xaSbHasP(nm, typmap) === null)))) {
          return stringToSymbol((curmod + ("/" + nm)));
        } else {
          const uhit = xaAvlGet(nm, unqual);
          if (((!(uhit === null)) && al_truthy(xaModIsExportedTypeP(head(tail(uhit)), nm, modmap)))) {
            return stringToSymbol(tail(tail(uhit)));
          } else {
            return s;
          }
        }
      } else if (((!(curmod === null)) && (!(xaSbHasP(nm, defmap) === null)))) {
        return stringToSymbol((curmod + ("/" + nm)));
      } else {
        const uhit = xaAvlGet(nm, unqual);
        if ((!(uhit === null))) {
          return stringToSymbol(tail(tail(uhit)));
        } else {
          return s;
        }
      }
    }
  }
}

/** Explicit-stack helper qualifying all sub-expressions inside a compound type annotation during module rewriting. */
export function xaModRwTypeList(xs: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaModRwTypeCont(null, tpset, env, kstk);
  } else {
    return xaModRwTypeEval(head(xs), tpset, env, cons([0n, null, tail(xs)], kstk));
  }
}

/**
 * Qualifies user-defined type names inside a type expression while preserving `!T` unique annotations and
 * type parameters.
 */
export function xaModRwTypeEval(texpr: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if (symbolp(texpr)) {
    const s = al_str(texpr);
    if (((al_len(s) > 0n) && al_equal(al_at(s, 0n), 33n))) {
      return xaModRwTypeCont(texpr, tpset, env, kstk);
    } else {
      return xaModRwTypeCont(xaModRwSym(texpr, tpset, true, env), tpset, env, kstk);
    }
  } else if ((pairp(texpr) && al_truthy(xaProperListP(texpr)))) {
    return xaModRwTypeList(texpr, tpset, env, kstk);
  } else {
    return xaModRwTypeCont(texpr, tpset, env, kstk);
  }
}

/** Continuation step of `xa-mod-rw-type-eval` rebuilding rewritten compound type lists. */
export function xaModRwTypeCont(val: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const ndone = cons(val, nth(1n, fr));
    const todo = nth(2n, fr);
    if ((todo === null)) {
      return xaModRwTypeCont(reverse(ndone), tpset, env, rem);
    } else {
      return xaModRwTypeEval(head(todo), tpset, env, cons([0n, ndone, tail(todo)], rem));
    }
  }
}

/** Entry point qualifying module-scoped type references in a surface type annotation. */
export function xaModRwType(texpr: unknown, tpset: unknown, env: unknown): unknown {
  return xaModRwTypeEval(texpr, tpset, env, null);
}

/**
 * Explicit-stack pattern rewriter qualifying struct/ADT heads and nullary variants while collecting bound
 * pattern variables (a bare top-level `else` head binds nothing; a nested `else` is a variable).
 */
export function xaModPatEval(pat: unknown, headp: unknown, env: unknown, pvars: unknown, kstk: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return xaModPatCont(pat, pvars, env, kstk);
  } else if (symbolp(pat)) {
    const sn = stringDowncase(al_str(pat));
    if ((al_equal(sn, "_") ||
      al_equal(sn, "nil") ||
      al_equal(sn, "t") ||
      (al_equal(sn, "else") && (kstk === null)))) {
      return xaModPatCont(pat, pvars, env, kstk);
    } else if (al_truthy(headp)) {
      return xaModPatCont(xaModRwSym(pat, null, null, env), pvars, env, kstk);
    } else if (((xaModLastSlash(sn, 0n, -1n) >= 0n) || al_truthy(xaModIsAdtCtorP(sn, nth(4n, env), env)))) {
      return xaModPatCont(xaModRwSym(pat, null, null, env), pvars, env, kstk);
    } else if (((xaModIsNullaryAdtP(sn, nth(3n, env)) === null) &&
      (xaAvlGet(sn, nth(4n, env)) === null) &&
      al_truthy(xaModIsNullaryAdtP(sn, xaNthSafe(13n, env))))) {
      return xaModPatCont(pat, pvars, env, kstk);
    } else {
      return xaModPatCont(pat, xaAvlPut(sn, true, pvars), env, kstk);
    }
  } else if ((pairp(pat) === null)) {
    return xaModPatCont(pat, pvars, env, kstk);
  } else {
    const hd = head(pat);
    if ((symbolp(hd) === null)) {
      return xaModPatCont(pat, pvars, env, kstk);
    } else {
      const hn = stringDowncase(al_str(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaModPatCont(pat, pvars, env, kstk);
      } else if ((xaProperListP(tail(pat)) === null)) {
        throw new Error((al_equal(hn, "or") ? "match: invalid or pattern" : "match: invalid pattern list"));
      } else {
        const nhd = (
          (al_equal(hn, "cons") || al_equal(hn, "vec") || al_equal(hn, "list") || al_equal(hn, "or"))
            ? hd
            : xaModRwSym(hd, null, null, env)
        );
        return xaModPatList(tail(pat), env, pvars, cons([0n, [nhd]], kstk));
      }
    }
  }
}

/** Explicit-stack helper rewriting subpattern lists inside compound `match` patterns during module expansion. */
export function xaModPatList(xs: unknown, env: unknown, pvars: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaModPatCont(null, pvars, env, kstk);
  } else {
    return xaModPatEval(head(xs), null, env, pvars, cons([1n, null, tail(xs)], kstk));
  }
}

/** Continuation step of `xa-mod-pat-eval` reconstructing rewritten patterns and threading collected pattern variables. */
export function xaModPatCont(val: unknown, pvars: unknown, env: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, pvars);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    if (al_equal(head(fr), 0n)) {
      return xaModPatCont(xaAppendFast(nth(1n, fr), val), pvars, env, rem);
    } else {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModPatCont(reverse(ndone), pvars, env, rem);
      } else {
        return xaModPatEval(head(todo), null, env, pvars, cons([1n, ndone, tail(todo)], rem));
      }
    }
  }
}

/**
 * Qualifies the type annotation on a typed `let` binder `((x T) init)` while leaving the bound variable name bare; a
 * malformed binder (no type, extra elements, or a dotted tail) keeps its shape so `xa-mac-rw-bnd-type-in` rejects it.
 */
export function xaModRwBndPair(b: unknown, lex: unknown, tpset: unknown, env: unknown): unknown {
  if (pairp(b)) {
    const lhs = head(b);
    if ((pairp(lhs) && pairp(tail(lhs)))) {
      const tps = ((tpset === null) ? xaNthSafe(11n, env) : tpset);
      return cons(head(lhs), cons(xaModRwType(nth(1n, lhs), tps, env), tail(tail(lhs))));
    } else {
      return lhs;
    }
  } else {
    return b;
  }
}

/** Explicit-stack helper rewriting a list of module expressions under the same lexical scope. */
export function xaModRwExprList(xs: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaModRwExprCont(null, lex, env, kstk);
  } else {
    return xaModRwExprEval(head(xs), lex, env, cons([0n, null, tail(xs), lex], kstk));
  }
}

/** Extends a module-rewriting lexical scope AVL set with all variables bound by a `let`/`let*` binding list. */
export function xaModLexAddBnds(bnds: unknown, set_2: unknown): unknown {
  if ((bnds === null)) {
    return set_2;
  } else {
    const b = head(bnds);
    const nm = (pairp(b) ? stringDowncase(al_str(xaMacBndVar(b))) : stringDowncase(al_str(b)));
    return xaModLexAddBnds(tail(bnds), xaAvlPut(nm, true, set_2));
  }
}

/** Tests whether a `let` binding list consists strictly of 2-element `(lhs rhs)` pairs before module rewriting. */
export function xaModBndsPairListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else {
    const b = head(xs);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      return xaModBndsPairListP(tail(xs));
    } else {
      return null;
    }
  }
}

/** Tests whether `xs` is a proper (nil-terminated) list before module rewriting. */
export function xaModProperListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else {
    return xaModProperListP(tail(xs));
  }
}

/** Tests whether `xs` is a proper list whose every element is a non-empty proper list (for cond/case/match clauses). */
export function xaModAllProperPairsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else if ((pairp(head(xs)) && al_truthy(xaModProperListP(tail(head(xs)))))) {
    return xaModAllProperPairsP(tail(xs));
  } else {
    return null;
  }
}

/**
 * ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
 * whose result reaches a macro result) can become part of an expansion ----
 * fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
 * not positively know to be consumed as data). The only constructs that stop the flow are listed in
 * xa-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
 * the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
 * templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
 * set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
 * Builtins that consume arguments as data (predicates, comparisons, arithmetic, string builders), stopping
 * macro-template flow.
 */
export function xaMflConsumeP(hn: unknown): unknown {
  return (
    al_equal(hn, "equal") ||
    (
      al_equal(hn, "eq") ||
      (
        al_equal(hn, "null") ||
        (
          al_equal(hn, "not") ||
          (
            al_equal(hn, "pairp") ||
            (
              al_equal(hn, "symbolp") ||
              (
                al_equal(hn, "numberp") ||
                (
                  al_equal(hn, "stringp") ||
                  (
                    al_equal(hn, "atom") ||
                    (
                      al_equal(hn, "length") ||
                      (
                        al_equal(hn, "len") ||
                        (
                          al_equal(hn, "has") ||
                          (
                            al_equal(hn, "map-has") ||
                            (
                              al_equal(hn, "str") ||
                              (
                                al_equal(hn, "cat") ||
                                (
                                  al_equal(hn, "format-sexp") ||
                                  (
                                    al_equal(hn, "error") ||
                                    (
                                      al_equal(hn, "=") ||
                                      (
                                        al_equal(hn, "<") ||
                                        (
                                          al_equal(hn, ">") ||
                                          (
                                            al_equal(hn, "<=") ||
                                            (
                                              al_equal(hn, ">=") ||
                                              (
                                                al_equal(hn, "+") ||
                                                (
                                                  al_equal(hn, "-") ||
                                                  (
                                                    al_equal(hn, "*") ||
                                                    (
                                                      al_equal(hn, "/") ||
                                                      (
                                                        al_equal(hn, "mod") ||
                                                        (
                                                          al_equal(hn, "fx=") ||
                                                          (
                                                            al_equal(hn, "fx<") ||
                                                            (
                                                              al_equal(hn, "fx>") ||
                                                              (al_equal(hn, "fx<=") || (al_equal(hn, "fx>=") || (al_equal(hn, "fx+") || al_equal(hn, "fx-"))))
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

/** results are (parts of) their arguments: the arguments flow when the call's value does */
export function xaMflDeriveP(hn: unknown): unknown {
  return (
    al_equal(hn, "car") ||
    (
      al_equal(hn, "cdr") ||
      (
        al_equal(hn, "cadr") ||
        (
          al_equal(hn, "cddr") ||
          (
            al_equal(hn, "caar") ||
            (
              al_equal(hn, "nth") ||
              (
                al_equal(hn, "first") ||
                (
                  al_equal(hn, "second") ||
                  (al_equal(hn, "third") || (al_equal(hn, "rest") || al_equal(hn, "last")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Table-lookup primitives (`assoc`, `member`, `map-get`, `get`) whose quoted key probes do not flow into macro output. */
export function xaMflLookupP(hn: unknown): unknown {
  return (
    al_equal(hn, "assoc") ||
    (al_equal(hn, "member") || (al_equal(hn, "map-get") || al_equal(hn, "get")))
  );
}

/** Pointer-identity (`eq`) list membership check matching AST cons nodes collected by macro-hygiene flow analysis. */
export function xaMflMemq(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_eq(x, head(xs))) {
    return true;
  } else {
    return xaMflMemq(x, tail(xs));
  }
}

/** Checks whether a symbol appears in the current flowing-names AVL set `fv` during macro-hygiene fixpoint iteration. */
export function xaMflNameInP(v: unknown, fv: unknown): unknown {
  return (
    symbolp(v) &&
    (al_bool((!(v === null))) && al_bool((!(xaSbHasP(stringDowncase(al_str(v)), fv) === null))))
  );
}

/** Tests whether any variable in a `bind`/`mv-let` binder list is in the flowing-names set `fv`. */
export function xaMflNamesInP(vs: unknown, fv: unknown): unknown {
  if ((pairp(vs) === null)) {
    return null;
  } else if (al_truthy(xaMflNameInP(head(vs), fv))) {
    return true;
  } else {
    return xaMflNamesInP(tail(vs), fv);
  }
}

/** Recognizes `(quote ...)` forms during macro-hygiene flow analysis. */
export function xaMflQuoteFormP(x: unknown): unknown {
  return (
    pairp(x) &&
    (symbolp(head(x)) && (al_equal(stringDowncase(al_str(head(x))), "quote") && pairp(tail(x))))
  );
}

/** Recognizes quoted definition heads (`'def`, `'defun`, `'def-`, `'defun-local`, `'defmacro`) in `(list ...)` builders. */
export function xaMflDefinerQuoteP(x: unknown): unknown {
  return (
    al_truthy(xaMflQuoteFormP(x))
      ? (
        symbolp(nth(1n, x))
          ? (() => {
            const s = stringDowncase(al_str(nth(1n, x)));
            return (
              al_equal(s, "def") ||
              (
                al_equal(s, "defun") ||
                (al_equal(s, "def-") || (al_equal(s, "defun-local") || al_equal(s, "defmacro")))
              )
            );
          })()
          : null
      )
      : null
  );
}

/** Thin recursive dispatch helper invoking `xa-mfl-expr` on a subexpression during macro-hygiene flow analysis. */
export function xaMflSub(e: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  return xaMflExpr(e, fl, fv, acc);
}

/** Folds `xa-mfl-sub` across an expression list under a uniform flow flag `fl`. */
export function xaMflList(xs: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xaMflList(tail(xs), fl, fv, xaMflSub(head(xs), fl, fv, acc));
  } else {
    return acc;
  }
}

/**
 * lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
 * a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
 * plain probe, so it is not a template and the helpers building it keep their run-time values
 * Recognizes non-quote call expressions so computed lookup tables probed by quoted keys stay unrewritten data.
 */
export function xaMflCallFormP(x: unknown): unknown {
  return (pairp(x) && (symbolp(head(x)) && al_bool((!al_truthy(xaMflQuoteFormP(x))))));
}

/** Checks whether any argument to a lookup call is a quoted probe literal. */
export function xaMflAnyQuoteP(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaMflQuoteFormP(head(xs)))) {
    return true;
  } else {
    return xaMflAnyQuoteP(tail(xs));
  }
}

/**
 * Propagates macro-hygiene flow to lookup table arguments while excluding quoted probes and computed tables
 * probed by quotes.
 */
export function xaMflLookupArgsIn(xs: unknown, fl: unknown, qp: unknown, fv: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xaMflLookupArgsIn(tail(xs), fl, qp, fv, xaMflSub(head(xs), (
      al_truthy(fl)
        ? (
          al_bool((!al_truthy(xaMflQuoteFormP(head(xs))))) &&
          al_bool((!(al_truthy(qp) && al_truthy(xaMflCallFormP(head(xs))))))
        )
        : null
    ), fv, acc));
  } else {
    return acc;
  }
}

/** Entry point propagating macro-hygiene flow across `assoc`/`member`/`map-get`/`get` call arguments. */
export function xaMflLookupArgs(xs: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  return xaMflLookupArgsIn(xs, fl, xaMflAnyQuoteP(xs), fv, acc);
}

/** (list 'def 'name ...) builds a definition: the quoted name belongs to the use site */
export function xaMflListArgs(xs: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(xs) && al_truthy(xaMflDefinerQuoteP(head(xs))) && pairp(tail(xs)))) {
    return xaMflList(tail(tail(xs)), true, fv, xaMflSub(nth(1n, xs), al_bool((!(al_truthy(xaMflQuoteFormP(nth(1n, xs)))))), fv, acc));
  } else {
    return xaMflList(xs, true, fv, acc);
  }
}

/**
 * Explicit-stack walk over a `quasiquote` body propagating macro-hygiene flow to depth-0 unquotes (except
 * quoted `',x` data).
 */
export function xaMflQqLoop(stk: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const top = head(stk);
    const q = head(top);
    const depth = tail(top);
    const rem = tail(stk);
    if ((pairp(q) === null)) {
      return xaMflQqLoop(rem, fl, fv, acc);
    } else {
      const hd = head(q);
      const tl = tail(q);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaMflQqLoop(xaChkPushQqList(tl, depth, rem), fl, fv, acc);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(depth, 0n)) {
          return xaMflQqLoop(rem, fl, fv, xaMflSub(head(tl), fl, fv, acc));
        } else {
          return xaMflQqLoop(cons(cons(head(tl), (depth - 1n)), rem), fl, fv, acc);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaMflQqLoop(cons(cons(head(tl), (depth + 1n)), rem), fl, fv, acc);
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quote") &&
        al_equal(depth, 0n) &&
        pairp(tl) &&
        (tail(tl) === null) &&
        al_truthy(xaMtpHoleP(head(tl))))) {
        return xaMflQqLoop(rem, fl, fv, xaMflSub(nth(1n, head(tl)), null, fv, acc));
      } else {
        return xaMflQqLoop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc);
      }
    }
  }
}

/** Propagates macro-hygiene flow across `cond` clauses, treating tests as non-flowing data and bodies as flowing. */
export function xaMflClauses(cls: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else {
    const cl = head(cls);
    return xaMflClauses(tail(cls), fl, fv, ((pairp(cl) === null) ? acc : ((pairp(tail(cl)) === null) ? xaMflSub(head(cl), fl, fv, acc) : xaMflList(tail(cl), fl, fv, xaMflSub(head(cl), null, fv, acc)))));
  }
}

/** Propagates macro-hygiene flow across `case`/`match`/`recv-match` clause bodies while skipping keys/patterns. */
export function xaMflBodyClauses(cls: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else {
    const cl = head(cls);
    return xaMflBodyClauses(tail(cls), fl, fv, (pairp(cl) ? xaMflList(tail(cl), fl, fv, acc) : acc));
  }
}

/** Propagates macro-hygiene flow into `let`/`let*` initializers only when their bound variable name is in `fv`. */
export function xaMflLetBnds(bnds: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    return xaMflLetBnds(tail(bnds), fv, (
      (pairp(b) && pairp(tail(b)))
        ? xaMflSub(nth(1n, b), xaMflNameInP((pairp(head(b)) ? head(head(b)) : head(b)), fv), fv, acc)
        : acc
    ));
  }
}

/**
 * Records flowing call nodes/callees and dispatches argument flow rules for consumer, derive, lookup,
 * `list`, and general calls.
 */
export function xaMflCall(e: unknown, hd: unknown, hn: unknown, tl: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  const acc1 = ((al_truthy(fl) && (!(hd === null))) ? cons(e, cons(hn, acc)) : acc);
  if (al_truthy(xaMflConsumeP(hn))) {
    return xaMflList(tl, null, fv, acc1);
  } else if (al_truthy(xaMflDeriveP(hn))) {
    return xaMflList(tl, fl, fv, acc1);
  } else if (al_truthy(xaMflLookupP(hn))) {
    return xaMflLookupArgs(tl, fl, fv, acc1);
  } else if ((al_equal(hn, "map-get-or") || al_equal(hn, "get-or"))) {
    if ((pairp(tl) && pairp(tail(tl)))) {
      const acc2 = xaMflLookupArgs([head(tl), nth(1n, tl)], fl, fv, acc1);
      return xaMflList(tail(tail(tl)), fl, fv, acc2);
    } else {
      return xaMflList(tl, fl, fv, acc1);
    }
  } else if (al_equal(hn, "list")) {
    return xaMflListArgs(tl, fv, acc1);
  } else {
    return xaMflList(tl, true, fv, acc1);
  }
}

/**
 * Core macro-hygiene flow walker collecting template quasiquotes, flowing quoted symbols, and flowing
 * variable/helper names.
 */
export function xaMflExpr(e: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if (symbolp(e)) {
    if ((al_truthy(fl) && (!(e === null)))) {
      return cons(stringDowncase(al_str(e)), acc);
    } else {
      return acc;
    }
  } else if ((pairp(e) === null)) {
    return acc;
  } else {
    const hd = head(e);
    const tl = tail(e);
    if ((symbolp(hd) === null)) {
      return xaMflList(e, true, fv, acc);
    } else {
      const hn = stringDowncase(al_str(hd));
      if (al_equal(hn, "__xa_vec_lit")) {
        return acc;
      } else if (al_equal(hn, "quote")) {
        if ((al_truthy(fl) && pairp(tl) && symbolp(head(tl)) && (!(head(tl) === null)))) {
          return cons(e, acc);
        } else {
          return acc;
        }
      } else if (al_equal(hn, "quasiquote")) {
        if ((pairp(tl) && (tail(tl) === null))) {
          return xaMflQqLoop([cons(head(tl), 0n)], fl, fv, (al_truthy(fl) ? cons(e, acc) : acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "if")) {
        if (pairp(tl)) {
          return xaMflList(tail(tl), fl, fv, xaMflSub(head(tl), null, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "cond")) {
        return xaMflClauses(tl, fl, fv, acc);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
        if (pairp(tl)) {
          return xaMflList(tail(tl), fl, fv, xaMflLetBnds(head(tl), fv, acc));
        } else {
          return acc;
        }
      } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
        if ((pairp(tl) && pairp(tail(tl)))) {
          return xaMflList(tail(tail(tl)), fl, fv, xaMflSub(nth(1n, tl), xaMflNamesInP(head(tl), fv), fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(tl)) {
          return xaMflList(tail(tl), fl, fv, acc);
        } else {
          return acc;
        }
      } else if (al_equal(hn, "case")) {
        if (pairp(tl)) {
          return xaMflBodyClauses(tail(tl), fl, fv, xaMflSub(head(tl), null, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "match")) {
        if (pairp(tl)) {
          return xaMflBodyClauses(tail(tl), fl, fv, xaMflSub(head(tl), true, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "recv-match")) {
        return xaMflBodyClauses(tl, fl, fv, acc);
      } else if ((al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "progn") ||
        al_equal(hn, "values") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "future") ||
        al_equal(hn, "->>"))) {
        return xaMflList(tl, fl, fv, acc);
      } else {
        return xaMflCall(e, hd, hn, tl, fl, fv, acc);
      }
    }
  }
}

/** Walks a function/macro body sequence so only the final tail expression inherits return flow `t`. */
export function xaMflBodyLoop(xs: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return acc;
  } else if ((pairp(tail(xs)) === null)) {
    return xaMflSub(head(xs), true, fv, acc);
  } else {
    return xaMflBodyLoop(tail(xs), fv, xaMflSub(head(xs), null, fv, acc));
  }
}

/**
 * the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
 * helper functions only when some flowing position names them (name in fv)
 */
export function xaMflSpecs(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xaMflSpecs(tail(forms), (
      (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && pairp(tail(tail(f))))
        ? (() => {
          const hn = stringDowncase(al_str(head(f)));
          if ((al_equal(hn, "defmacro") && symbolp(nth(1n, f)))) {
            return cons([true, "", tail(tail(tail(f)))], acc);
          } else if (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            (!(xaDefHdrName(nth(1n, f)) === null)))) {
            return cons(
              [
                null,
                stringDowncase(al_str(xaDefHdrName(nth(1n, f)))),
                nth(4n, xaSplitDefunSig(tail(tail(tail(f)))))
              ],
              acc
            );
          } else {
            return acc;
          }
        })()
        : acc
    ));
  }
}

/** Fast-path check reporting whether a module defines at least one `defmacro` needing hygiene flow analysis. */
export function xaMflHasMacroP(specs: unknown): unknown {
  if ((specs === null)) {
    return null;
  } else if (al_truthy(head(head(specs)))) {
    return true;
  } else {
    return xaMflHasMacroP(tail(specs));
  }
}

/** Runs one flow-analysis sweep over all module macros plus any helper functions currently in `fv`. */
export function xaMflPass(specs: unknown, fv: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return acc;
  } else {
    const sp = head(specs);
    return xaMflPass(tail(specs), fv, (
      (al_truthy(nth(0n, sp)) || (!(xaSbHasP(nth(1n, sp), fv) === null)))
        ? xaMflBodyLoop(nth(2n, sp), fv, acc)
        : acc
    ));
  }
}

/** Adds newly discovered flowing variable and helper names from a pass accumulator into the `fv` AVL set. */
export function xaMflGrow(acc: unknown, fv: unknown): unknown {
  if ((acc === null)) {
    return fv;
  } else if ((stringp(head(acc)) && (xaSbHasP(head(acc), fv) === null))) {
    return xaMflGrow(tail(acc), xaAvlPut(head(acc), true, fv));
  } else {
    return xaMflGrow(tail(acc), fv);
  }
}

/** Filters the pass accumulator down to AST pair nodes proven to flow into macro expansions. */
export function xaMflNodes(acc: unknown, out: unknown): unknown {
  if ((acc === null)) {
    return out;
  } else if (pairp(head(acc))) {
    return xaMflNodes(tail(acc), cons(head(acc), out));
  } else {
    return xaMflNodes(tail(acc), out);
  }
}

/** Iterates `xa-mfl-pass` to a fixpoint over `fv`, returning `(flowing-names . template-nodes)` for the module. */
export function xaMflFix(specs: unknown, fv: unknown): unknown {
  const acc = xaMflPass(specs, fv, null);
  const nf = xaMflGrow(acc, fv);
  if (al_eq(nf, fv)) {
    return cons(fv, xaMflNodes(acc, null));
  } else {
    return xaMflFix(specs, nf);
  }
}

/** (flowing-names . template-nodes) of a module body (list of forms) */
export function xaMflModule(forms: unknown): unknown {
  const specs = xaMflSpecs(forms, null);
  if (al_truthy(xaMflHasMacroP(specs))) {
    return xaMflFix(specs, null);
  } else {
    return cons(null, null);
  }
}

/**
 * ---- scope-aware template walker ----
 * Recognizes 1-argument `unquote` or `unquote-splicing` template holes inside a quasiquote.
 */
export function xaMtpHoleP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        symbolp(head(x))
          ? (
            pairp(tail(x))
              ? (
                (tail(tail(x)) === null)
                  ? (() => {
                    const hn = stringDowncase(al_str(head(x)));
                    return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
                  })()
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Rewrites the expression inside a macro-template `,x` or `,@x` hole in the defining macro's lexical environment. */
export function xaMtpHole(x: unknown, mlex: unknown, env: unknown): unknown {
  return [head(x), xaModRwExpr(nth(1n, x), mlex, env)];
}

/** template data / unsupported shapes: nothing is renamed, only unquote holes are processed */
export function xaMtpOpaque(f: unknown, mlex: unknown, env: unknown): unknown {
  return xaModRwQqEval(f, 0n, mlex, env, null);
}

/**
 * Qualifies a free symbol inside a macro template while leaving unrecognized pre-qualified `other/name`
 * symbols untouched.
 */
export function xaMtpSym(s: unknown, sc: unknown, env: unknown): unknown {
  const nm = stringDowncase(al_str(s));
  const sl = xaModLastSlash(nm, 0n, -1n);
  if (((sl >= 0n) && ((sl <= 0n) || (xaSbHasP(al_sub(nm, 0n, sl), nth(5n, env)) === null)))) {
    return s;
  } else {
    return xaModRwSym(s, sc, null, env);
  }
}

/** Adds a parameter or binder symbol (ignoring `&rest` and holes) to the template walker's local scope set. */
export function xaMtpBind(x: unknown, sc: unknown): unknown {
  const s = ((pairp(x) && (xaMtpHoleP(x) === null)) ? head(x) : x);
  if ((symbolp(s) && (!(s === null)) && (!(al_equal(stringDowncase(al_str(s)), "&rest"))))) {
    return xaAvlPut(stringDowncase(al_str(s)), true, sc);
  } else {
    return sc;
  }
}

/** Reverses accumulated prefix elements onto a dotted or unquoted tail during template list rewriting. */
export function xaMtpRevOnto(acc: unknown, tail_2: unknown): unknown {
  if ((acc === null)) {
    return tail_2;
  } else {
    return xaMtpRevOnto(tail(acc), cons(head(acc), tail_2));
  }
}

/** Thin dispatch helper invoking `xa-mtp-expr-tp` on a template subform with the active type-parameter set. */
export function xaMtpSub(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  return xaMtpExprTp(f, sc, mlex, env, tpset);
}

/** Rewrites a template list element-by-element while preserving improper tails and unquote-tail holes. */
export function xaMtpListLoop(xs: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaMtpRevOnto(acc, xs);
  } else if (al_truthy(xaMtpHoleP(xs))) {
    return xaMtpRevOnto(acc, xaMtpHole(xs, mlex, env));
  } else {
    return xaMtpListLoop(tail(xs), sc, mlex, env, tpset, cons(xaMtpSub(head(xs), sc, mlex, env, tpset), acc));
  }
}

/** Entry point rewriting all elements of a code list inside a macro quasiquote template. */
export function xaMtpList(xs: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  return xaMtpListLoop(xs, sc, mlex, env, tpset, null);
}

/**
 * names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
 * typed pairs (name type [default]) and unquote holes
 */
export function xaMtpParamsOk(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if (al_truthy(xaMtpHoleP(ps))) {
    return true;
  } else {
    const p = head(ps);
    if ((symbolp(p) ||
      al_truthy(xaMtpHoleP(p)) ||
      (pairp(p) &&
        (symbolp(head(p)) || al_truthy(xaMtpHoleP(head(p)))) &&
        pairp(tail(p)) &&
        al_truthy(xaProperListP(p)) &&
        (xaListLen(p) <= 3n)))) {
      return xaMtpParamsOk(tail(ps));
    } else {
      return null;
    }
  }
}

/**
 * Qualifies a non-hole type symbol inside a macro template while keeping `!T` unique annotations, `tpset` type
 * parameters, and unrecognized pre-qualified `other/T` symbols unprefixed.
 */
export function xaMtpTypeSym(s: unknown, tpset: unknown, env: unknown): unknown {
  const raw = al_str(s);
  if (((al_len(raw) > 0n) && al_equal(al_at(raw, 0n), 33n))) {
    return s;
  } else {
    const nm = stringDowncase(raw);
    const sl = xaModLastSlash(nm, 0n, -1n);
    if (((sl >= 0n) && ((sl <= 0n) || (xaSbHasP(al_sub(nm, 0n, sl), nth(5n, env)) === null)))) {
      return s;
    } else {
      return xaModRwSym(s, tpset, true, env);
    }
  }
}

/**
 * Explicit-stack evaluator qualifying compound template type annotations while routing unquote holes at any depth
 * through `xa-mtp-hole` in the macro's lexical environment.
 */
export function xaMtpTypeEval(texpr: unknown, tpset: unknown, mlex: unknown, env: unknown, kstk: unknown): unknown {
  if (al_truthy(xaMtpHoleP(texpr))) {
    return xaMtpTypeCont(xaMtpHole(texpr, mlex, env), tpset, mlex, env, kstk);
  } else if ((symbolp(texpr) && (!(texpr === null)))) {
    return xaMtpTypeCont(xaMtpTypeSym(texpr, tpset, env), tpset, mlex, env, kstk);
  } else if (pairp(texpr)) {
    return xaMtpTypeEval(head(texpr), tpset, mlex, env, cons([0n, null, tail(texpr)], kstk));
  } else {
    return xaMtpTypeCont(texpr, tpset, mlex, env, kstk);
  }
}

/** Continuation step of `xa-mtp-type-eval` rebuilding rewritten compound template type lists and unquote tails. */
export function xaMtpTypeCont(val: unknown, tpset: unknown, mlex: unknown, env: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const ndone = cons(val, nth(1n, fr));
    const todo = nth(2n, fr);
    if ((todo === null)) {
      return xaMtpTypeCont(reverse(ndone), tpset, mlex, env, rem);
    } else if (al_truthy(xaMtpHoleP(todo))) {
      return xaMtpTypeCont(xaMtpRevOnto(ndone, xaMtpHole(todo, mlex, env)), tpset, mlex, env, rem);
    } else if ((pairp(todo) === null)) {
      return xaMtpTypeCont(xaMtpRevOnto(ndone, todo), tpset, mlex, env, rem);
    } else {
      return xaMtpTypeEval(head(todo), tpset, mlex, env, cons([0n, ndone, tail(todo)], rem));
    }
  }
}

/**
 * Rewrites a template type annotation recursively so unquote holes at any depth run in the macro's lexical
 * environment while non-hole type names are module-qualified with `tpset` left unprefixed.
 */
export function xaMtpType(texpr: unknown, tpset: unknown, mlex: unknown, env: unknown): unknown {
  return xaMtpTypeEval(texpr, tpset, mlex, env, null);
}

/** Collects literal parameter binders before any refinement is rewritten, leaving unquote holes opaque. */
export function xaMtpParamsScope(ps: unknown, sc: unknown): unknown {
  if (((pairp(ps) === null) || al_truthy(xaMtpHoleP(ps)))) {
    return sc;
  } else {
    return xaMtpParamsScope(tail(ps), xaMtpBind(head(ps), sc));
  }
}

/** Rewrites parameter type annotations and refinements using the full parameter scope for predicates. */
export function xaMtpParamsLoop(ps: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaMtpRevOnto(acc, ps);
  } else if (al_truthy(xaMtpHoleP(ps))) {
    return xaMtpRevOnto(acc, xaMtpHole(ps, mlex, env));
  } else {
    const p = head(ps);
    return xaMtpParamsLoop(tail(ps), sc, mlex, env, tpset, cons(
      (al_truthy(xaMtpHoleP(p)) ? xaMtpHole(p, mlex, env) : (pairp(p) ? (() => {
        const pn = (al_truthy(xaMtpHoleP(head(p))) ? xaMtpHole(head(p), mlex, env) : head(p));
        if (pairp(tail(tail(p)))) {
          return [pn, xaMtpType(nth(1n, p), tpset, mlex, env), xaMtpSub(nth(2n, p), sc, mlex, env, tpset)];
        } else {
          return [pn, xaMtpType(nth(1n, p), tpset, mlex, env)];
        }
      })() : p)),
      acc
    ));
  }
}

/** Returns the rewritten binder list and its full lexical scope for the template's body and contracts. */
export function xaMtpParams(ps: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  const psc = xaMtpParamsScope(ps, sc);
  return cons(xaMtpParamsLoop(ps, psc, mlex, env, tpset, null), psc);
}

/**
 * Rewrites a `(lambda params [-> ret] body...)` form inside a macro template with parameter scoping, falling back to
 * opaque on exotic shapes.
 */
export function xaMtpLambda(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  if ((pairp(tail(f)) && al_truthy(xaMtpParamsOk(nth(1n, f))))) {
    const pr = xaMtpParams(nth(1n, f), sc, mlex, env, tpset);
    const rest = tail(tail(f));
    if (al_truthy(xaDefunHasRetP(rest))) {
      return cons(
        head(f),
        cons(
          head(pr),
          cons(
            sym("->"),
            cons(
              xaMtpType(nth(1n, rest), tpset, mlex, env),
              xaMtpList(tail(tail(rest)), tail(pr), mlex, env, tpset)
            )
          )
        )
      );
    } else {
      return cons(head(f), cons(head(pr), xaMtpList(rest, tail(pr), mlex, env, tpset)));
    }
  } else {
    return xaMtpOpaque(f, mlex, env);
  }
}

/**
 * Validates a template def header: a symbol, a hole, or a generic `(name tp...)` whose head is a symbol or hole
 * and whose type parameters are plain symbols.
 */
export function xaMtpDefHdrOk(hdr: unknown): unknown {
  if (symbolp(hdr)) {
    return al_bool((!(hdr === null)));
  } else if (al_truthy(xaMtpHoleP(hdr))) {
    return true;
  } else if ((pairp(hdr) &&
    al_truthy(xaProperListP(hdr)) &&
    pairp(tail(hdr)) &&
    ((symbolp(head(hdr)) && (!(head(hdr) === null))) || al_truthy(xaMtpHoleP(head(hdr)))))) {
    return xaMtpSymsP(tail(hdr));
  } else {
    return null;
  }
}

/** Tests that every element of a proper list is a non-nil symbol (template generic type parameters). */
export function xaMtpSymsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xaMtpSymsP(tail(xs));
  } else {
    return null;
  }
}

/**
 * Explicit-stack predicate detecting whether a template return-annotation subform mentions `result` outside
 * quoted data and unquote holes.
 */
export function xaMtpMentionsResultP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaMtpHoleP(expr))) {
      return xaMtpMentionsResultP(rem);
    } else if (symbolp(expr)) {
      if (al_equal(stringDowncase(al_str(expr)), "result")) {
        return true;
      } else {
        return xaMtpMentionsResultP(rem);
      }
    } else if (pairp(expr)) {
      const hd = head(expr);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
        return xaMtpMentionsResultP(rem);
      } else {
        return xaMtpMentionsResultP(cons(head(expr), cons(tail(expr), rem)));
      }
    } else {
      return xaMtpMentionsResultP(rem);
    }
  }
}

/**
 * Mirrors `xa-mod-rw-ret-sig`: decides whether a 2-element `(T P)` template return spec is a refinement
 * `(Type (pred result ...))` rather than a generic type application, handling unquote holes cleanly.
 */
export function xaMtpRetRefinedP(rawret: unknown, env: unknown, tpset: unknown): unknown {
  const t0 = head(rawret);
  const p0 = nth(1n, rawret);
  const resIsTp = (al_bool((!(tpset === null))) && al_bool((!(xaSbHasP("result", tpset) === null))));
  const mentRes = ((resIsTp === null) ? xaMtpMentionsResultP([p0]) : null);
  if (((pairp(p0) === null) || al_truthy(xaMtpHoleP(p0)))) {
    return null;
  } else if (al_truthy(xaMtpHoleP(t0))) {
    return (al_truthy(mentRes) ? mentRes : xaRetPredHeadCtxP(p0, [sym("env"), env]));
  } else if (symbolp(t0)) {
    const ts = stringDowncase(al_str(t0));
    if ((al_equal(ts, "values") ||
      al_equal(ts, "fn") ||
      al_equal(ts, "struct") ||
      al_equal(ts, "?") ||
      al_equal(ts, "tuple"))) {
      return null;
    } else if ((al_equal(xaModTypeArity(t0, env), 1n) && (mentRes === null))) {
      return null;
    } else if (((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "future") ||
        al_equal(ts, "pid")) &&
      (mentRes === null) &&
      (xaRetPredHeadCtxP(p0, [sym("env"), env]) === null))) {
      return null;
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/**
 * Rewrites a template def's `->` return spec: a hole in the macro's lexical environment, a refinement as a
 * rewritten type plus a predicate scoped over params and `result`, otherwise a rewritten compound type.
 */
export function xaMtpRet(rawret: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  if (al_truthy(xaMtpHoleP(rawret))) {
    return xaMtpHole(rawret, mlex, env);
  } else if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null) &&
    al_truthy(xaMtpRetRefinedP(rawret, env, tpset)))) {
    return [
      xaMtpType(head(rawret), tpset, mlex, env),
      xaMtpExprTp(nth(1n, rawret), xaAvlPut("result", true, sc), mlex, env, tpset)
    ];
  } else {
    return xaMtpType(rawret, tpset, mlex, env);
  }
}

/**
 * Rewrites leading `requires`/`ensures`/`decreases` clauses of a template `def` body (putting `result` in scope
 * only inside `ensures`), then rewrites the remaining body forms without `result` in scope.
 */
export function xaMtpContractsBody(xs: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaMtpRevOnto(acc, xs);
  } else if (al_truthy(xaMtpHoleP(xs))) {
    return xaMtpRevOnto(acc, xaMtpHole(xs, mlex, env));
  } else {
    const f = head(xs);
    if (al_truthy(xaMtpHoleP(f))) {
      return xaMtpContractsBody(tail(xs), sc, mlex, env, tpset, cons(xaMtpHole(f, mlex, env), acc));
    } else if (((!(tail(xs) === null)) && pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "ensures")) {
        return xaMtpContractsBody(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xaMtpList(tail(f), xaAvlPut("result", true, sc), mlex, env, tpset)), acc));
      } else if ((al_equal(hn, "requires") || al_equal(hn, "decreases"))) {
        return xaMtpContractsBody(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xaMtpList(tail(f), sc, mlex, env, tpset)), acc));
      } else {
        return xaMtpListLoop(xs, sc, mlex, env, tpset, acc);
      }
    } else {
      return xaMtpListLoop(xs, sc, mlex, env, tpset, acc);
    }
  }
}

/**
 * (def name params [-> ret] [caps] body...) emitted by a template, with a plain, hole, or generic `(name tp...)`
 * header (a nested `defmacro` keeps its plain body): the name belongs to the use site, params scope contracts and
 * body (`result` only in return refinements and `ensures`), and parameter/return/body types thread `tpset`.
 */
export function xaMtpDef(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const shapeOk = (
    pairp(tail(f))
      ? (
        pairp(tail(tail(f)))
          ? (
            al_truthy(xaMtpDefHdrOk(hdr))
              ? (
                al_truthy((
                  symbolp(hdr)
                    ? true
                    : al_or(
                      xaMtpHoleP(hdr),
                      () => al_bool((al_equal(stringDowncase(al_str(head(f))), "defmacro") === null))
                    )
                ))
                  ? xaMtpParamsOk(nth(2n, f))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const isdm = al_equal(stringDowncase(al_str(head(f))), "defmacro");
  const sig = ((shapeOk === null) ? null : (al_truthy(isdm) ? [null, null, null, null, tail(tail(tail(f)))] : xaSplitDefunSig(tail(tail(tail(f))))));
  if (al_truthy(shapeOk)) {
    const genp = (pairp(hdr) && al_bool((xaMtpHoleP(hdr) === null)));
    const tpset1 = (al_truthy(genp) ? xaStrListToAvl(xaMtpTparamNames(tail(hdr), null), tpset) : tpset);
    const pr = xaMtpParams(nth(2n, f), sc, mlex, env, tpset1);
    const bsc = tail(pr);
    const nhdr = (al_truthy(xaMtpHoleP(hdr)) ? xaMtpHole(hdr, mlex, env) : ((al_truthy(genp) && al_truthy(xaMtpHoleP(head(hdr)))) ? cons(xaMtpHole(head(hdr), mlex, env), tail(hdr)) : hdr));
    const nret = (al_truthy(nth(0n, sig)) ? xaMtpRet(nth(1n, sig), bsc, mlex, env, tpset1) : null);
    const nbody = (
      al_truthy(isdm)
        ? xaMtpList(nth(4n, sig), bsc, mlex, env, tpset1)
        : xaMtpContractsBody(nth(4n, sig), bsc, mlex, env, tpset1, null)
    );
    const withcap = (al_truthy(nth(2n, sig)) ? cons(xaMtpOpaque(nth(3n, sig), mlex, env), nbody) : nbody);
    return cons(
      head(f),
      cons(
        nhdr,
        cons(head(pr), (al_truthy(nth(0n, sig)) ? cons(sym("->"), cons(nret, withcap)) : withcap))
      )
    );
  } else {
    return xaMtpOpaque(f, mlex, env);
  }
}

/** Lowercase names of a template def's generic type parameter symbols. */
export function xaMtpTparamNames(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    return xaMtpTparamNames(tail(tps), cons(stringDowncase(al_str(head(tps))), acc));
  }
}

/**
 * Validates that a template `let`/`let*`/`par-let` binding list has recognizable binder shapes before
 * scope-aware rewriting.
 */
export function xaMtpBndsOk(bnds: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    return null;
  } else {
    const b = head(bnds);
    if (((symbolp(b) && (!(b === null))) ||
      al_truthy(xaMtpHoleP(b)) ||
      (pairp(b) &&
        al_truthy(xaProperListP(b)) &&
        pairp(tail(b)) &&
        (tail(tail(b)) === null) &&
        (symbolp(head(b)) ||
          al_truthy(xaMtpHoleP(head(b))) ||
          (pairp(head(b)) &&
            (symbolp(head(head(b))) || al_truthy(xaMtpHoleP(head(head(b))))) &&
            pairp(tail(head(b))) &&
            (tail(tail(head(b))) === null)))))) {
      return xaMtpBndsOk(tail(bnds));
    } else {
      return null;
    }
  }
}

/** rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body) */
export function xaMtpBndsLoop(bnds: unknown, sc: unknown, isstar: unknown, nsc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(reverse(acc), nsc);
  } else {
    const b = head(bnds);
    if (al_truthy(xaMtpHoleP(b))) {
      return xaMtpBndsLoop(tail(bnds), sc, isstar, nsc, mlex, env, tpset, cons(xaMtpHole(b, mlex, env), acc));
    } else if (pairp(b)) {
      const lhs = head(b);
      const init = xaMtpSub(nth(1n, b), (al_truthy(isstar) ? nsc : sc), mlex, env, tpset);
      const nlhs = (al_truthy(xaMtpHoleP(lhs)) ? xaMtpHole(lhs, mlex, env) : (pairp(lhs) ? [
        (al_truthy(xaMtpHoleP(head(lhs))) ? xaMtpHole(head(lhs), mlex, env) : head(lhs)),
        xaMtpType(nth(1n, lhs), tpset, mlex, env)
      ] : lhs));
      return xaMtpBndsLoop(tail(bnds), sc, isstar, xaMtpBind(lhs, nsc), mlex, env, tpset, cons([nlhs, init], acc));
    } else {
      return xaMtpBndsLoop(tail(bnds), sc, isstar, xaMtpBind(b, nsc), mlex, env, tpset, cons(b, acc));
    }
  }
}

/**
 * Rewrites a template `let`/`let*`/`par-let` with proper parallel/sequential scoping, falling back to
 * opaque on exotic shapes.
 */
export function xaMtpLet(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  const bnds = nth(1n, f);
  if ((pairp(tail(f)) === null)) {
    return xaMtpOpaque(f, mlex, env);
  } else if (al_truthy(xaMtpHoleP(bnds))) {
    return cons(head(f), cons(xaMtpHole(bnds, mlex, env), xaMtpList(tail(tail(f)), sc, mlex, env, tpset)));
  } else if (al_truthy(xaMtpBndsOk(bnds))) {
    const isstar = al_equal(stringDowncase(al_str(head(f))), "let*");
    const br = xaMtpBndsLoop(bnds, sc, isstar, sc, mlex, env, tpset, null);
    return cons(head(f), cons(head(br), xaMtpList(tail(tail(f)), tail(br), mlex, env, tpset)));
  } else {
    return xaMtpOpaque(f, mlex, env);
  }
}

/** Rewrites a template `bind`/`mv-let` form, qualifying the producer in outer scope and body in extended binder scope. */
export function xaMtpBindForm(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  if ((pairp(tail(f)) && pairp(tail(tail(f))) && al_truthy(xaMtpParamsOk(nth(1n, f))))) {
    const pr = xaMtpParams(nth(1n, f), sc, mlex, env, tpset);
    return cons(
      head(f),
      cons(
        head(pr),
        cons(
          xaMtpSub(nth(2n, f), sc, mlex, env, tpset),
          xaMtpList(tail(tail(tail(f))), tail(pr), mlex, env, tpset)
        )
      )
    );
  } else {
    return xaMtpOpaque(f, mlex, env);
  }
}

/** Rewrites all `cond` clauses inside a macro template while preserving unquote-hole clauses and dotted tails. */
export function xaMtpCondCls(cls: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaMtpRevOnto(acc, cls);
  } else if (al_truthy(xaMtpHoleP(cls))) {
    return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaMtpCondCls(tail(cls), sc, mlex, env, tpset, cons(
      (al_truthy(xaMtpHoleP(cl)) ? xaMtpHole(cl, mlex, env) : xaMtpList(cl, sc, mlex, env, tpset)),
      acc
    ));
  }
}

/** Rewrites `case` clause bodies inside a macro template while keeping key datums opaque (only expanding unquote holes). */
export function xaMtpCaseCls(cls: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaMtpRevOnto(acc, cls);
  } else if (al_truthy(xaMtpHoleP(cls))) {
    return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaMtpCaseCls(tail(cls), sc, mlex, env, tpset, cons(
      (al_truthy(xaMtpHoleP(cl)) ? xaMtpHole(cl, mlex, env) : (pairp(cl) ? cons(xaMtpOpaque(head(cl), mlex, env), xaMtpList(tail(cl), sc, mlex, env, tpset)) : cl)),
      acc
    ));
  }
}

/** Explicit-stack check detecting whether a template match pattern contains any `,` or `,@` unquote holes. */
export function xaMtpPatHasHole(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (al_truthy(xaMtpHoleP(head(stk)))) {
    return true;
  } else if (pairp(head(stk))) {
    return xaMtpPatHasHole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))));
  } else {
    return xaMtpPatHasHole(tail(stk));
  }
}

/** variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t */
export function xaMtpPatSyms(stk: unknown, sc: unknown): unknown {
  if ((stk === null)) {
    return sc;
  } else if (symbolp(head(stk))) {
    const s = stringDowncase(al_str(head(stk)));
    if (((head(stk) === null) || al_equal(s, "_") || al_equal(s, "t"))) {
      return xaMtpPatSyms(tail(stk), sc);
    } else {
      return xaMtpPatSyms(tail(stk), xaAvlPut(s, true, sc));
    }
  } else if (pairp(head(stk))) {
    const p = head(stk);
    if ((symbolp(head(p)) &&
      (al_equal(stringDowncase(al_str(head(p))), "quote") ||
        al_equal(stringDowncase(al_str(head(p))), "__xa_vec_lit")))) {
      return xaMtpPatSyms(tail(stk), sc);
    } else {
      return xaMtpPatSyms(cons((symbolp(head(p)) ? tail(p) : head(p)), cons((symbolp(head(p)) ? null : tail(p)), tail(stk))), sc);
    }
  } else {
    return xaMtpPatSyms(tail(stk), sc);
  }
}

/** Rewrites `match`/`recv-match` clauses in a macro template with pattern-bound variables shadowing module bindings. */
export function xaMtpMatchCls(cls: unknown, isrecv: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaMtpRevOnto(acc, cls);
  } else if (al_truthy(xaMtpHoleP(cls))) {
    return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaMtpMatchCls(tail(cls), isrecv, sc, mlex, env, tpset, cons(
      (al_truthy(xaMtpHoleP(cl)) ? xaMtpHole(cl, mlex, env) : ((pairp(cl) === null) ? cl : ((al_truthy(isrecv) &&
        pairp(head(cl)) &&
        symbolp(head(head(cl))) &&
        al_equal(stringDowncase(al_str(head(head(cl)))), ":after") &&
        pairp(tail(head(cl)))) ? cons(
        [head(head(cl)), xaMtpSub(nth(1n, head(cl)), sc, mlex, env, tpset)],
        xaMtpList(tail(cl), sc, mlex, env, tpset)
      ) : (al_truthy(xaMtpPatHasHole([head(cl)])) ? cons(
        xaMtpOpaque(head(cl), mlex, env),
        xaMtpList(tail(cl), xaMtpPatSyms([head(cl)], sc), mlex, env, tpset)
      ) : (() => {
        const pr = xaModPatEval(head(cl), null, env, sc, null);
        return cons(head(pr), xaMtpList(tail(cl), tail(pr), mlex, env, tpset));
      })())))),
      acc
    ));
  }
}

/** Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable `__xa_b_*` aliases. */
export function xaMtpCallHead(s: unknown, sc: unknown, env: unknown): unknown {
  const r = xaMtpSym(s, sc, env);
  if ((symbolp(r) && al_eq(r, s) && (!(s === null)))) {
    const nm = stringDowncase(al_str(s));
    if (((xaSbHasP(nm, sc) === null) && al_truthy(xaMtpShieldedBiP(nm)))) {
      return stringToSymbol(("__xa_b_" + nm));
    } else {
      return r;
    }
  } else {
    return r;
  }
}

/**
 * Core scope-aware macro-template walker qualifying free module symbols while threading `tpset` into nested
 * type annotations and leaving binders, quotes, and decls intact.
 */
export function xaMtpExprTp(f: unknown, sc: unknown, mlex: unknown, env: unknown, tpset: unknown): unknown {
  if ((pairp(f) === null)) {
    if ((symbolp(f) && (!(f === null)))) {
      return xaMtpSym(f, sc, env);
    } else {
      return f;
    }
  } else if (al_truthy(xaMtpHoleP(f))) {
    return xaMtpHole(f, mlex, env);
  } else if ((xaProperListP(f) === null)) {
    return xaMtpOpaque(f, mlex, env);
  } else if ((symbolp(head(f)) === null)) {
    return xaMtpList(f, sc, mlex, env, tpset);
  } else {
    const hn = stringDowncase(al_str(head(f)));
    if ((al_equal(hn, "quote") ||
      al_equal(hn, "__xa_vec_lit") ||
      al_equal(hn, "quasiquote") ||
      al_equal(hn, "unquote") ||
      al_equal(hn, "unquote-splicing") ||
      al_equal(hn, "struct") ||
      al_equal(hn, "defstruct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type") ||
      al_equal(hn, "module") ||
      al_equal(hn, "import") ||
      al_equal(hn, "export"))) {
      return xaMtpOpaque(f, mlex, env);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
      return xaMtpLet(f, sc, mlex, env, tpset);
    } else if (al_equal(hn, "lambda")) {
      return xaMtpLambda(f, sc, mlex, env, tpset);
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
      return xaMtpBindForm(f, sc, mlex, env, tpset);
    } else if ((al_equal(hn, "def") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local") ||
      al_equal(hn, "defmacro"))) {
      return xaMtpDef(f, sc, mlex, env, tpset);
    } else if (al_equal(hn, "cond")) {
      return cons(head(f), xaMtpCondCls(tail(f), sc, mlex, env, tpset, null));
    } else if (al_equal(hn, "case")) {
      if (pairp(tail(f))) {
        return cons(
          head(f),
          cons(
            xaMtpSub(nth(1n, f), sc, mlex, env, tpset),
            xaMtpCaseCls(tail(tail(f)), sc, mlex, env, tpset, null)
          )
        );
      } else {
        return f;
      }
    } else if (al_equal(hn, "match")) {
      if (pairp(tail(f))) {
        return cons(
          head(f),
          cons(
            xaMtpSub(nth(1n, f), sc, mlex, env, tpset),
            xaMtpMatchCls(tail(tail(f)), null, sc, mlex, env, tpset, null)
          )
        );
      } else {
        return f;
      }
    } else if (al_equal(hn, "recv-match")) {
      return cons(head(f), xaMtpMatchCls(tail(f), true, sc, mlex, env, tpset, null));
    } else if ((al_equal(hn, "if") ||
      al_equal(hn, "and") ||
      al_equal(hn, "or") ||
      al_equal(hn, "progn") ||
      al_equal(hn, "__xa_while") ||
      al_equal(hn, "catch-return") ||
      al_equal(hn, "return-val") ||
      al_equal(hn, "values") ||
      al_equal(hn, "with-arena") ||
      al_equal(hn, "future") ||
      al_equal(hn, "->>"))) {
      return cons(head(f), xaMtpList(tail(f), sc, mlex, env, tpset));
    } else {
      return cons(xaMtpCallHead(head(f), sc, env), xaMtpList(tail(f), sc, mlex, env, tpset));
    }
  }
}

/** Entry point for scope-aware macro-template expression walking with an initially empty type-parameter set. */
export function xaMtpExpr(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  return xaMtpExprTp(f, sc, mlex, env, null);
}

/** names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site */
export function xaMtpDefNames(stk: unknown, sc: unknown): unknown {
  if ((stk === null)) {
    return sc;
  } else if ((pairp(head(stk)) === null)) {
    return xaMtpDefNames(tail(stk), sc);
  } else {
    const x = head(stk);
    const hd = head(x);
    const hn = (symbolp(hd) ? stringDowncase(al_str(hd)) : "");
    const sc2 = (
      ((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")) &&
        pairp(tail(x)) &&
        (!(xaDefHdrName(nth(1n, x)) === null)))
        ? xaAvlPut(stringDowncase(al_str(xaDefHdrName(nth(1n, x)))), true, sc)
        : sc
    );
    return xaMtpDefNames(cons(head(x), cons(tail(x), tail(stk))), sc2);
  }
}

/**
 * Entry point for template hygiene rewriting; pre-seeds scope with names defined by the template so they
 * stay use-site local.
 */
export function xaModTplRoot(form: unknown, mlex: unknown, env: unknown): unknown {
  return xaMtpExpr(form, xaMtpDefNames([form], null), mlex, env);
}

/**
 * Element-by-element quasiquote rewriter for `__xa_vec_lit` bodies so literal `unquote`/`quasiquote` symbols
 * inside vectors never hijack the tail spine.
 */
export function xaModRwQqVec(xs: unknown, depth: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xaModRwQqCont(xs, lex, env, kstk);
  } else {
    return xaModRwQqEval(head(xs), depth, lex, env, cons([3n, tail(xs), depth], kstk));
  }
}

/**
 * Explicit-stack quasiquote rewriter for non-template data: leaves template structure untouched and
 * qualifies depth-0 unquotes.
 */
export function xaModRwQqEval(form: unknown, depth: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((pairp(form) === null)) {
    return xaModRwQqCont(form, lex, env, kstk);
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
      return xaModRwQqVec(tl, depth, lex, env, cons([1n, hd], kstk));
    } else if ((symbolp(hd) &&
      (al_equal(stringDowncase(al_str(hd)), "unquote") ||
        al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if (al_equal(depth, 0n)) {
        return xaModRwQqCont([hd, xaModRwExpr(head(tl), lex, env)], lex, env, kstk);
      } else {
        return xaModRwQqEval(head(tl), (depth - 1n), lex, env, cons([2n, hd], kstk));
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaModRwQqEval(head(tl), (depth + 1n), lex, env, cons([2n, hd], kstk));
    } else {
      return xaModRwQqEval(hd, depth, lex, env, cons([0n, tl, depth], kstk));
    }
  }
}

/** Continuation step of `xa-mod-rw-qq-eval` rebuilding rewritten quasiquote cons trees and nested unquote wrappers. */
export function xaModRwQqCont(val: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      return xaModRwQqEval(nth(1n, fr), nth(2n, fr), lex, env, cons([1n, val], rem));
    } else if (al_equal(kind, 1n)) {
      return xaModRwQqCont(cons(nth(1n, fr), val), lex, env, rem);
    } else if (al_equal(kind, 3n)) {
      return xaModRwQqVec(nth(1n, fr), nth(2n, fr), lex, env, cons([1n, val], rem));
    } else {
      return xaModRwQqCont([nth(1n, fr), val], lex, env, rem);
    }
  }
}

/**
 * macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
 * macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
 */
export function xaModRwCsym(s: unknown, lex: unknown, env: unknown, callp: unknown): unknown {
  const r = xaModRwSym(s, lex, null, env);
  if ((al_truthy(callp) &&
    (!(nth(7n, env) === null)) &&
    (!(nth(0n, env) === null)) &&
    symbolp(s) &&
    (!(s === null)) &&
    (!(nth(10n, env) === null)))) {
    const nm = stringDowncase(al_str(s));
    if (((xaSbHasP(nm, lex) === null) &&
      (!(xaSbHasP(nm, nth(10n, env)) === null)) &&
      al_equal(stringDowncase(al_str(r)), (nth(0n, env) + ("/" + nm))))) {
      return stringToSymbol((nth(0n, env) + ("/__xa_mh_" + nm)));
    } else {
      return r;
    }
  } else {
    return r;
  }
}

/**
 * Main explicit-stack module-expression rewriter resolving imports, aliases, local defs, and hygienic
 * macro-time templates.
 */
export function xaModRwExprEval(expr: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((pairp(expr) === null)) {
    if (symbolp(expr)) {
      return xaModRwExprCont(xaModRwCsym(expr, lex, env, true), lex, env, kstk);
    } else {
      return xaModRwExprCont(expr, lex, env, kstk);
    }
  } else if ((xaModProperListP(tail(expr)) === null)) {
    return xaModRwExprCont(expr, lex, env, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaModRwExprList(expr, lex, env, kstk);
    } else {
      const hn = stringDowncase(al_str(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaModRwExprCont((
          (al_equal(hn, "quote") &&
            (!(nth(7n, env) === null)) &&
            pairp(args) &&
            al_truthy(xaMflMemq(expr, nth(8n, env))))
            ? [hd, xaMtpSym(head(args), null, env)]
            : expr
        ), lex, env, kstk);
      } else if (al_equal(hn, "quasiquote")) {
        if ((pairp(args) && (tail(args) === null))) {
          return xaModRwExprCont([
            hd,
            (
              ((!(nth(7n, env) === null)) && al_truthy(xaMflMemq(expr, nth(8n, env))))
                ? xaModTplRoot(head(args), lex, env)
                : xaModRwQqEval(head(args), 0n, lex, env, null)
            )
          ], lex, env, kstk);
        } else {
          throw new Error("Malformed quasiquote: expects 1 argument");
        }
      } else if (al_equal(hn, "module")) {
        throw new Error("Module error: module must be at top level");
      } else if (al_equal(hn, "import")) {
        throw new Error("Module error: (import ...) is only allowed at top level or inside (module ...)");
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        pairp(args) &&
        al_truthy(xaModBndsPairListP(head(args))))) {
        const bnds = head(args);
        const body = tail(args);
        if ((bnds === null)) {
          return xaModRwExprList(body, lex, env, cons([1n, [hd, null]], kstk));
        } else {
          const b0 = head(bnds);
          const nlhs = xaModRwBndPair(b0, lex, null, env);
          return xaModRwExprEval(nth(1n, b0), lex, env, cons([2n, hd, null, tail(bnds), body, nlhs, lex, al_equal(hn, "let*"), lex], kstk));
        }
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xaModProperListP(head(args))))) {
        const pr = xaModRwParams(head(args), lex, env);
        return xaModRwExprEval(nth(1n, args), lex, env, cons([3n, hd, nth(0n, pr), tail(tail(args)), nth(1n, pr)], kstk));
      } else if ((al_equal(hn, "lambda") && pairp(args) && al_truthy(xaModProperListP(head(args))))) {
        const lh = xaParseLambdaHdr(args);
        const pr = xaModRwParams(nth(0n, lh), lex, env);
        const pfx = (
          al_truthy(nth(2n, lh))
            ? [hd, nth(0n, pr), sym("->"), xaModRwType(nth(3n, lh), xaNthSafe(11n, env), env)]
            : [hd, nth(0n, pr)]
        );
        return xaModRwExprList(nth(4n, lh), nth(1n, pr), env, cons([1n, pfx], kstk));
      } else if ((al_equal(hn, "case") && pairp(args) && al_truthy(xaModAllProperPairsP(tail(args))))) {
        return xaModRwExprEval(head(args), lex, env, cons([4n, hd, tail(args), lex], kstk));
      } else if ((al_equal(hn, "cond") && al_truthy(xaModAllProperPairsP(args)))) {
        return xaModRwExprCond(args, lex, env, kstk);
      } else if ((al_equal(hn, "match") && pairp(args) && al_truthy(xaModAllProperPairsP(tail(args))))) {
        return xaModRwExprEval(head(args), lex, env, cons([6n, hd, tail(args), lex], kstk));
      } else if ((al_equal(hn, "recv-match") && al_truthy(xaModAllProperPairsP(args)))) {
        return xaModRwExprMatchcls(args, true, lex, env, cons([1n, [hd]], kstk));
      } else if ((al_equal(hn, "if") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "progn") ||
        al_equal(hn, "__xa_while") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "values") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "let") ||
        al_equal(hn, "let*") ||
        al_equal(hn, "par-let") ||
        al_equal(hn, "mv-let") ||
        al_equal(hn, "bind") ||
        al_equal(hn, "lambda") ||
        al_equal(hn, "case") ||
        al_equal(hn, "cond") ||
        al_equal(hn, "match") ||
        al_equal(hn, "recv-match") ||
        al_equal(hn, "future") ||
        al_equal(hn, "->>"))) {
        return xaModRwExprList(args, lex, env, cons([1n, [hd]], kstk));
      } else if (al_equal(hn, "__xa_setq")) {
        const v = xaModRwSym(head(args), lex, null, env);
        return xaModRwExprList(tail(args), lex, env, cons([1n, [hd, v]], kstk));
      } else {
        const nhd = xaModRwCsym(hd, lex, env, xaMflMemq(expr, nth(8n, env)));
        return xaModRwExprList(args, lex, env, cons([1n, [nhd]], kstk));
      }
    }
  }
}

/** Explicit-stack helper rewriting every test and body expression of a `cond` form during module qualification. */
export function xaModRwExprCond(cls: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaModRwExprCont([sym("cond")], lex, env, kstk);
  } else {
    return xaModRwExprList(head(cls), lex, env, cons([5n, null, tail(cls), lex], cons([1n, [sym("cond")]], kstk)));
  }
}

/** Explicit-stack helper rewriting `case` clause bodies during module qualification while keeping key datums literal. */
export function xaModRwExprCasecls(cls: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaModRwExprCont(null, lex, env, kstk);
  } else {
    const cl0 = head(cls);
    return xaModRwExprList(tail(cl0), lex, env, cons([7n, null, tail(cls), head(cl0), lex], kstk));
  }
}

/** Explicit-stack helper qualifying `match`/`recv-match` patterns, `:after` timeouts, and arm bodies with pattern scope. */
export function xaModRwExprMatchcls(cls: unknown, isrecv: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaModRwExprCont(null, lex, env, kstk);
  } else {
    const cl0 = head(cls);
    if ((al_truthy(isrecv) &&
      pairp(head(cl0)) &&
      symbolp(head(head(cl0))) &&
      al_equal(stringDowncase(al_str(head(head(cl0)))), ":after"))) {
      const a0 = head(cl0);
      return xaModRwExprEval(nth(1n, a0), lex, env, cons([9n, null, tail(cls), tail(cl0), isrecv, lex], kstk));
    } else {
      const pr = xaModPatEval(head(cl0), null, env, lex, null);
      const npat = head(pr);
      const clex = tail(pr);
      return xaModRwExprList(tail(cl0), clex, env, cons([8n, null, tail(cls), npat, isrecv, lex], kstk));
    }
  }
}

/**
 * Continuation machine for `xa-mod-rw-expr-eval` reconstructing qualified `let*`, `mv-let`, `case`, `cond`,
 * and `match` forms.
 */
export function xaModRwExprCont(val: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModRwExprCont(reverse(ndone), lex, env, rem);
      } else {
        return xaModRwExprEval(head(todo), nth(3n, fr), env, cons([0n, ndone, tail(todo), nth(3n, fr)], rem));
      }
    } else if (al_equal(kind, 1n)) {
      return xaModRwExprCont(xaAppendFast(nth(1n, fr), val), lex, env, rem);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const ndone = cons([nth(5n, fr), val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const curlex = nth(6n, fr);
      const isstar = nth(7n, fr);
      const baselex = nth(8n, fr);
      const vn = stringDowncase(al_str(xaMacBndVar([nth(5n, fr), null])));
      const nextlex = (al_truthy(isstar) ? xaAvlPut(vn, true, curlex) : curlex);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const f_lex = (al_truthy(isstar) ? nextlex : xaModLexAddBnds(rbnds, baselex));
        return xaModRwExprList(body, f_lex, env, cons([1n, [hd, rbnds]], rem));
      } else {
        const bn = head(btodo);
        const nlhs = xaModRwBndPair(bn, nextlex, null, env);
        return xaModRwExprEval(nth(1n, bn), nextlex, env, cons([2n, hd, ndone, tail(btodo), body, nlhs, nextlex, isstar, baselex], rem));
      }
    } else if (al_equal(kind, 3n)) {
      return xaModRwExprList(nth(3n, fr), nth(4n, fr), env, cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem));
    } else if (al_equal(kind, 4n)) {
      return xaModRwExprCasecls(nth(2n, fr), nth(3n, fr), env, cons([1n, [nth(1n, fr), val]], rem));
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModRwExprCont(reverse(ndone), lex, env, rem);
      } else {
        return xaModRwExprList(head(todo), nth(3n, fr), env, cons([5n, ndone, tail(todo), nth(3n, fr)], rem));
      }
    } else if (al_equal(kind, 6n)) {
      return xaModRwExprMatchcls(nth(2n, fr), null, nth(3n, fr), env, cons([1n, [nth(1n, fr), val]], rem));
    } else if (al_equal(kind, 7n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModRwExprCont(reverse(ndone), lex, env, rem);
      } else {
        const nxt = head(todo);
        return xaModRwExprList(tail(nxt), nth(4n, fr), env, cons([7n, ndone, tail(todo), head(nxt), nth(4n, fr)], rem));
      }
    } else if (al_equal(kind, 8n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModRwExprCont(reverse(ndone), lex, env, rem);
      } else {
        const nxt = head(todo);
        if ((al_truthy(nth(4n, fr)) &&
          pairp(head(nxt)) &&
          symbolp(head(head(nxt))) &&
          al_equal(stringDowncase(al_str(head(head(nxt)))), ":after"))) {
          return xaModRwExprEval(nth(1n, head(nxt)), nth(5n, fr), env, cons([9n, ndone, tail(todo), tail(nxt), true, nth(5n, fr)], rem));
        } else {
          const pr = xaModPatEval(head(nxt), null, env, nth(5n, fr), null);
          return xaModRwExprList(tail(nxt), tail(pr), env, cons([8n, ndone, tail(todo), head(pr), nth(4n, fr), nth(5n, fr)], rem));
        }
      }
    } else {
      const abody = xaModRwExprs(nth(3n, fr), nth(5n, fr), env);
      const ncl = cons([sym(":after"), val], abody);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaModRwExprCont(reverse(ndone), lex, env, rem);
      } else {
        const nxt = head(todo);
        const pr = xaModPatEval(head(nxt), null, env, nth(5n, fr), null);
        return xaModRwExprList(tail(nxt), tail(pr), env, cons([8n, ndone, tail(todo), head(pr), true, nth(5n, fr)], rem));
      }
    }
  }
}

/** Entry point qualifying all module-scoped references in an expression under a given lexical scope. */
export function xaModRwExpr(expr: unknown, lex: unknown, env: unknown): unknown {
  return xaModRwExprEval(expr, lex, env, null);
}

/** Qualifies a list of expressions under a shared lexical scope during module expansion. */
export function xaModRwExprs(xs: unknown, lex: unknown, env: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    return xaModRwExprsLoop(xs, lex, env, null);
  }
}

/** Tail-recursive driver applying `xa-mod-rw-expr` across a list of expressions. */
export function xaModRwExprsLoop(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaModRwExprsLoop(tail(xs), lex, env, cons(xaModRwExpr(head(xs), lex, env), acc));
  }
}

/**
 * Adds all parameter names of a `defun`/`lambda` to the lexical scope AVL set before rewriting predicates and bodies
 * (stopping at a bare-symbol or dotted parameter tail, which the post-expansion shape check rejects).
 */
export function xaModParamLexLoop(ps: unknown, lex: unknown): unknown {
  if ((!pairp(ps))) {
    return lex;
  } else {
    const p = head(ps);
    const nm = stringDowncase((pairp(p) ? al_str(head(p)) : al_str(p)));
    return xaModParamLexLoop(tail(ps), xaAvlPut(nm, true, lex));
  }
}

/**
 * Qualifies parameter type annotations and optional refinement predicates while building the rewritten parameter list;
 * a bare-symbol or dotted parameter tail is kept verbatim so the post-expansion shape check still reports it.
 */
export function xaModRwParamsLoop(ps: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return [reverse(acc), lex];
  } else if ((!pairp(ps))) {
    return [xaRevPrepend(acc, ps), lex];
  } else {
    return xaModRwParamsLoop(tail(ps), lex, env, cons(xaModRwParamSpec(head(ps), lex, env), acc));
  }
}

/**
 * Qualifies one `(x T [pred])` parameter's type and refinement predicate, keeping any other shape verbatim (`(x)`,
 * `(x . T)`, extra elements, a dotted tail) so the post-expansion checks reject it exactly as in a module-free program.
 */
export function xaModRwParamSpec(p: unknown, lex: unknown, env: unknown): unknown {
  if ((pairp(p) && pairp(tail(p)))) {
    const nt = xaModRwType(nth(1n, p), xaNthSafe(11n, env), env);
    const tl = tail(tail(p));
    if (pairp(tl)) {
      return cons(head(p), cons(nt, cons(xaModRwExpr(head(tl), lex, env), tail(tl))));
    } else {
      return cons(head(p), cons(nt, tl));
    }
  } else {
    return p;
  }
}

/**
 * Qualifies a parameter list and returns `(rewritten-params extended-lex-scope)` with parameters in scope
 * for predicates.
 */
export function xaModRwParams(ps: unknown, lex: unknown, env: unknown): unknown {
  const nlex = xaModParamLexLoop(ps, lex);
  return xaModRwParamsLoop(ps, nlex, env, null);
}

/**
 * Qualifies leading `requires`/`ensures`/`decreases` clauses (adding `result` to scope for `ensures`) and
 * the function body.
 */
export function xaModRwContractsBody(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const f = head(xs);
    if (((!(tail(xs) === null)) && pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "ensures")) {
        const elex = xaAvlPut("result", true, lex);
        return xaModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), xaModRwExprs(tail(f), elex, env)), acc));
      } else if ((al_equal(hn, "requires") || al_equal(hn, "decreases"))) {
        return xaModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), xaModRwExprs(tail(f), lex, env)), acc));
      } else {
        return xaModRwExprsRev(xs, lex, env, acc);
      }
    } else {
      return xaModRwExprsRev(xs, lex, env, acc);
    }
  }
}

/** Tail-recursively qualifies remaining body forms onto an existing reversed accumulator. */
export function xaModRwExprsRev(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaModRwExprsRev(tail(xs), lex, env, cons(xaModRwExpr(head(xs), lex, env), acc));
  }
}

/** Merges local module type arities with unqualified imported exported types into one lookup map. */
export function xaModAllTypesEnv(env: unknown): unknown {
  const typmap = nth(2n, env);
  const unqual = nth(4n, env);
  const modmap = nth(6n, env);
  return xaModCollectTypsUnqual(xaAvlKeysStk([unqual], null), unqual, modmap, typmap);
}

/** Populates an AVL map with generic arities of all unqualified imported exported types. */
export function xaModCollectTypsUnqual(ks: unknown, unqual: unknown, modmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const tmod = head(tail(xaAvlGet(k, unqual)));
    const ar = xaModExportedTypeArity(tmod, k, modmap);
    if ((!(ar === null))) {
      return xaModCollectTypsUnqual(tail(ks), unqual, modmap, xaAvlPut(k, ar, acc));
    } else {
      return xaModCollectTypsUnqual(tail(ks), unqual, modmap, acc);
    }
  }
}

/**
 * Resolves the declared generic type-parameter arity of a bare or alias-qualified type symbol in the
 * current module env.
 */
export function xaModTypeArity(t0: unknown, env: unknown): unknown {
  if ((symbolp(t0) === null)) {
    return null;
  } else {
    const nm = stringDowncase(al_str(t0));
    const sl = xaModLastSlash(nm, 0n, -1n);
    if ((sl < 0n)) {
      const typmap = xaModAllTypesEnv(env);
      const thit = xaAvlGet(nm, typmap);
      if ((!(thit === null))) {
        return tail(thit);
      } else {
        const tophit = xaAvlGet(nm, xaNthSafe(12n, env));
        if ((tophit === null)) {
          return null;
        } else {
          return tail(tophit);
        }
      }
    } else {
      const pfx = al_sub(nm, 0n, sl);
      const mem = al_sub(nm, (sl + 1n), al_len(nm));
      const ahit = xaAvlGet(pfx, nth(5n, env));
      if ((ahit === null)) {
        return null;
      } else {
        const rec = tail(ahit);
        const tm = nth(0n, rec);
        if (((xaSbHasP(mem, nth(2n, rec)) === null) || (xaSbHasP(mem, nth(1n, rec)) === null))) {
          return null;
        } else {
          return xaModExportedTypeArity(tm, mem, nth(6n, env));
        }
      }
    }
  }
}

/** Qualifies a `->` return annotation, distinguishing generic type args from `(Type (pred result ...))` refinements. */
export function xaModRwRetSig(rawret: unknown, lex: unknown, env: unknown): unknown {
  const typmap = xaModAllTypesEnv(env);
  const fntps = xaNthSafe(11n, env);
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const resIsTp = (al_bool((!(fntps === null))) && al_bool((!(xaSbHasP("result", fntps) === null))));
    const mentRes = ((resIsTp === null) ? xaRetMentionsResultP(p0) : null);
    if ((pairp(p0) === null)) {
      return xaModRwType(rawret, fntps, env);
    } else if (symbolp(t0)) {
      const ts = stringDowncase(al_str(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "struct") ||
        al_equal(ts, "?") ||
        al_equal(ts, "tuple"))) {
        return xaModRwType(rawret, fntps, env);
      } else {
        const ar = xaModTypeArity(t0, env);
        if ((((!(ar === null)) && al_equal(ar, 1n) && (mentRes === null)) ||
          ((al_equal(ts, "list") ||
              al_equal(ts, "vec") ||
              al_equal(ts, "pvec") ||
              al_equal(ts, "!vec") ||
              al_equal(ts, "future") ||
              al_equal(ts, "pid")) &&
            (mentRes === null) &&
            (xaRetPredHeadCtxP(p0, [sym("env"), env]) === null)))) {
          return xaModRwType(rawret, fntps, env);
        } else {
          return [xaModRwType(t0, fntps, env), xaModRwExpr(p0, xaAvlPut("result", true, lex), env)];
        }
      }
    } else {
      return [xaModRwType(t0, fntps, env), xaModRwExpr(p0, xaAvlPut("result", true, lex), env)];
    }
  } else {
    return xaModRwType(rawret, fntps, env);
  }
}

/**
 * Qualifies field type annotations on a `struct`/`defstruct` or ADT variant while preserving generic type parameters.
 * Extra spec elements and an improper tail are kept verbatim, so the field validator still rejects them after expansion.
 */
export function xaModRwStructFields(fields: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else if ((!pairp(fields))) {
    return xaRevPrepend(acc, fields);
  } else {
    const sp = head(fields);
    if ((pairp(sp) && pairp(tail(sp)))) {
      return xaModRwStructFields(tail(fields), tpset, env, cons(cons(head(sp), cons(xaModRwType(nth(1n, sp), tpset, env), tail(tail(sp)))), acc));
    } else {
      return xaModRwStructFields(tail(fields), tpset, env, cons(sp, acc));
    }
  }
}

/**
 * Qualifies ADT variant constructor names with the current module prefix and qualifies each variant's field types,
 * keeping malformed variants and an improper variant tail verbatim for the post-expansion `data` validator.
 */
export function xaModRwDataVars(vars: unknown, curmod: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return reverse(acc);
  } else if ((!pairp(vars))) {
    return xaRevPrepend(acc, vars);
  } else {
    const v = head(vars);
    if (symbolp(v)) {
      const vn = stringDowncase(al_str(v));
      const nv = ((curmod === null) ? v : stringToSymbol((curmod + ("/" + vn))));
      return xaModRwDataVars(tail(vars), curmod, tpset, env, cons(nv, acc));
    } else if (pairp(v)) {
      const vn = stringDowncase(al_str(head(v)));
      const nv = ((curmod === null) ? head(v) : stringToSymbol((curmod + ("/" + vn))));
      const rfs = xaModRwStructFields(tail(v), tpset, env, null);
      return xaModRwDataVars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc));
    } else {
      return xaModRwDataVars(tail(vars), curmod, tpset, env, cons(v, acc));
    }
  }
}

/** Qualifies a top-level `struct`/`data` header symbol (or generic `(Name T...)` head) with the current module prefix. */
export function xaModRwTopHdr(hdr: unknown, curmod: unknown): unknown {
  if ((curmod === null)) {
    return hdr;
  } else if (symbolp(hdr)) {
    return stringToSymbol((curmod + ("/" + stringDowncase(al_str(hdr)))));
  } else {
    return cons(stringToSymbol((curmod + ("/" + stringDowncase(al_str(head(hdr)))))), tail(hdr));
  }
}

/** Attaches a function-scoped type-parameter set to slot 11 of a module rewrite environment so `tparams` stay unprefixed. */
export function xaModEnvWithTpset(env: unknown, tpset: unknown): unknown {
  return [
    xaNthSafe(0n, env),
    xaNthSafe(1n, env),
    xaNthSafe(2n, env),
    xaNthSafe(3n, env),
    xaNthSafe(4n, env),
    xaNthSafe(5n, env),
    xaNthSafe(6n, env),
    xaNthSafe(7n, env),
    xaNthSafe(8n, env),
    xaNthSafe(9n, env),
    xaNthSafe(10n, env),
    tpset,
    xaNthSafe(12n, env),
    xaNthSafe(13n, env)
  ];
}

/**
 * Resolves the trait names of one `(a Ord ...)` constrained type parameter of a `def` header in the module's
 * scope, so a generic constrained by a module trait names the one canonical trait `m/Ord`.
 */
export function xaModRwHdrTnames(ts: unknown, env: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else if ((!pairp(ts))) {
    return xaRevPrepend(acc, ts);
  } else {
    return xaModRwHdrTnames(tail(ts), env, cons((symbolp(head(ts)) ? xaModRwSym(head(ts), null, null, env) : head(ts)), acc));
  }
}

/** Resolves the trait constraints of one header type parameter, leaving a plain or malformed one untouched. */
export function xaModRwHdrTcon(p: unknown, env: unknown): unknown {
  if ((pairp(p) && al_truthy(xaProperListP(p)) && symbolp(head(p)) && pairp(tail(p)))) {
    return cons(head(p), xaModRwHdrTnames(tail(p), env, null));
  } else {
    return p;
  }
}

/** Resolves every trait constraint of a `(f (a Ord) !e)` generic header; a plain `f` header has none. */
export function xaModRwHdrTcons(ps: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((!pairp(ps))) {
    return xaRevPrepend(acc, ps);
  } else {
    return xaModRwHdrTcons(tail(ps), env, cons(xaModRwHdrTcon(head(ps), env), acc));
  }
}

/** Resolves the trait constraints of a definition header before it is qualified. */
export function xaModRwDefHdrCons(hdr: unknown, env: unknown): unknown {
  if ((pairp(hdr) && al_truthy(xaProperListP(hdr)) && symbolp(head(hdr)))) {
    return cons(head(hdr), xaModRwHdrTcons(tail(hdr), env, null));
  } else {
    return hdr;
  }
}

/**
 * Rewrites a `def`/`defun` form: qualifies its name, marks non-exported module defs `defun-local`, and
 * qualifies signature/body.
 */
export function xaModRwDefForm(f: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const hn = stringDowncase(al_str(head(f)));
  const hdr = nth(1n, f);
  const isgen = pairp(hdr);
  const hinfo = (al_truthy(isgen) ? xaParseFnHdr(hdr, "Function error") : null);
  const lowfn = (al_truthy(isgen) ? nth(0n, hinfo) : stringDowncase(al_str(hdr)));
  const nhdr = xaModRwTopHdr(xaModRwDefHdrCons(hdr, env), curmod);
  const env1 = (al_truthy(isgen) ? xaModEnvWithTpset(env, xaStrListToAvl(nth(2n, hinfo), null)) : env);
  const expmap = ((curmod === null) ? null : nth(0n, tail(xaAvlGet(curmod, nth(6n, env)))));
  const isloc = (
    al_equal(hn, "def-") ||
    (
      al_equal(hn, "defun-local") ||
      (al_bool((!(curmod === null))) && al_bool((xaSbHasP(lowfn, expmap) === null)))
    )
  );
  const outhd = (al_truthy(isloc) ? sym("defun-local") : sym("defun"));
  const pr = xaModRwParams(nth(2n, f), null, env1);
  const nparams = nth(0n, pr);
  const lex0 = nth(1n, pr);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const hasret = nth(0n, sig);
  const nret = (al_truthy(hasret) ? xaModRwRetSig(nth(1n, sig), lex0, env1) : null);
  const hascap = nth(2n, sig);
  const rawcap = nth(3n, sig);
  const nbody = xaModRwContractsBody(nth(4n, sig), lex0, env1, null);
  const withcap = (al_truthy(hascap) ? cons(rawcap, nbody) : nbody);
  const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
  return cons(outhd, cons(nhdr, cons(nparams, nrest)));
}

/** Copies module type-arity entries into a temporary `__typ_decl:` AVL table for `xa-mac-struct-fields-in-with`. */
export function xaModPutTdecls(ks: unknown, typmap: unknown, stbl: unknown): unknown {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    const thit = xaAvlGet(k, typmap);
    const ar = ((thit === null) ? 0n : tail(thit));
    return xaModPutTdecls(tail(ks), typmap, xaAvlPut(("__typ_decl:" + k), [true, ar, null], stbl));
  }
}

/** Collects `defmacro` parameter names (including dotted rest args, ignoring `&rest`) into the macro's lexical scope. */
export function xaModMacParamLex(ps: unknown, lex: unknown): unknown {
  if ((ps === null)) {
    return lex;
  } else if (symbolp(ps)) {
    return xaAvlPut(stringDowncase(al_str(ps)), true, lex);
  } else if (pairp(ps)) {
    const p = head(ps);
    if ((symbolp(p) && (al_equal(stringDowncase(al_str(p)), "&rest") === null))) {
      return xaModMacParamLex(tail(ps), xaAvlPut(stringDowncase(al_str(p)), true, lex));
    } else {
      return xaModMacParamLex(tail(ps), lex);
    }
  } else {
    return lex;
  }
}

/** the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies */
export function xaModEnvMt(env: unknown): unknown {
  return [
    nth(0n, env),
    nth(1n, env),
    nth(2n, env),
    nth(3n, env),
    nth(4n, env),
    nth(5n, env),
    nth(6n, env),
    true,
    nth(8n, env),
    nth(9n, env),
    nth(10n, env),
    xaNthSafe(11n, env),
    xaNthSafe(12n, env),
    xaNthSafe(13n, env)
  ];
}

/** names of the module's function definitions that some flowing position names (they get a macro-time copy) */
export function xaMflCopyset(forms: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    const fn0 = ((pairp(f) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    return xaMflCopyset(tail(forms), fv, (
      (pairp(f) &&
        symbolp(head(f)) &&
        (!(fn0 === null)) &&
        pairp(tail(tail(f))) &&
        al_truthy((() => {
          const hn = stringDowncase(al_str(head(f)));
          return (
            al_equal(hn, "def") ||
            (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
          );
        })()) &&
        (!(xaSbHasP(stringDowncase(al_str(fn0)), fv) === null)))
        ? xaAvlPut(stringDowncase(al_str(fn0)), true, acc)
        : acc
    ));
  }
}

/** the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name */
export function xaModRwDefCopy(f: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const hdr = nth(1n, f);
  const fn0 = xaDefHdrName(hdr);
  const lowfn = ((fn0 === null) ? "" : stringDowncase(al_str(fn0)));
  if (((!(curmod === null)) && (!(fn0 === null)) && (!(xaSbHasP(lowfn, nth(10n, env)) === null)))) {
    const mhsym = stringToSymbol(("__xa_mh_" + lowfn));
    const mhhdr = (pairp(hdr) ? cons(mhsym, tail(hdr)) : mhsym);
    const cf = xaModRwDefForm(cons(head(f), cons(mhhdr, tail(tail(f)))), xaModEnvMt(env));
    return cons(sym("defun-local"), tail(cf));
  } else {
    return null;
  }
}

/** Qualifies a `defmacro` name and rewrites its body in macro-time hygiene mode (`xa-mod-env-mt`). */
export function xaModRwDefmacroForm(f: unknown, env: unknown): unknown {
  if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
    throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
  } else {
    const curmod = nth(0n, env);
    const fnm = nth(1n, f);
    const lowfn = stringDowncase(al_str(fnm));
    const nfnm = ((curmod === null) ? fnm : stringToSymbol((curmod + ("/" + lowfn))));
    const ps = nth(2n, f);
    const lex0 = xaModMacParamLex(ps, null);
    const env2 = (
      ((curmod === null) && (nth(4n, env) === null) && (nth(5n, env) === null))
        ? env
        : xaModEnvMt(env)
    );
    const nbody = xaModRwExprsRev(tail(tail(tail(f))), lex0, env2, null);
    return cons(sym("defmacro"), cons(nfnm, cons(ps, nbody)));
  }
}

/**
 * Qualifies the name a `trait` declaration binds inside a module (`Ord` -> `m/Ord`). A declared name is a
 * binder, never a reference, so a `/` written by hand is rejected with the trait pass's own diagnostic: a
 * qualified binder would otherwise claim a name another module owns.
 */
export function xaModRwTraitName(s: unknown, curmod: unknown): unknown {
  const nm = stringDowncase(al_str(s));
  if ((stringFind(nm, "/", 0n) >= 0n)) {
    throw new Error(("Trait error: invalid trait name " + nm));
  } else if ((curmod === null)) {
    return stringToSymbol(nm);
  } else {
    return stringToSymbol((curmod + ("/" + nm)));
  }
}

/**
 * Qualifies a method name a `trait` or `impl` block declares inside a module (`cmp` -> `m/cmp`). An impl of
 * another module's trait defines its methods under the module writing it, which is what keeps each impl body
 * with the privacy of its own module; a `/` written by hand is rejected as in a trait declaration.
 */
export function xaModRwMethodName(s: unknown, curmod: unknown, tdisp: unknown): unknown {
  const nm = stringDowncase(al_str(s));
  if ((stringFind(nm, "/", 0n) >= 0n)) {
    throw new Error(("Trait error: invalid method name " + (nm + (" in trait " + tdisp))));
  } else if ((curmod === null)) {
    return stringToSymbol(nm);
  } else {
    return stringToSymbol((curmod + ("/" + nm)));
  }
}

/**
 * Collects the type-parameter names of a `(Name a)` trait header into a lexical set, so the trait's own type
 * parameter stays unqualified in every method signature.
 */
export function xaModTpSet(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    return xaModTpSet(tail(ps), (symbolp(head(ps)) ? xaAvlPut(stringDowncase(al_str(head(ps))), true, acc) : acc));
  }
}

/**
 * Qualifies the `requires` / `ensures` / `decreases` clauses that may follow a trait method's signature (no body
 * follows them, so unlike a function's contracts every remaining clause is one).
 */
export function xaModRwTraitCtrs(cs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((pairp(cs) === null)) {
    return reverse(acc);
  } else {
    const c = head(cs);
    if ((pairp(c) && symbolp(head(c)) && al_truthy(xaProperListP(c)))) {
      const elex = (al_equal(stringDowncase(al_str(head(c))), "ensures") ? xaAvlPut("result", true, lex) : lex);
      return xaModRwTraitCtrs(tail(cs), lex, env, cons(cons(head(c), xaModRwExprs(tail(c), elex, env)), acc));
    } else {
      return xaModRwTraitCtrs(tail(cs), lex, env, cons(c, acc));
    }
  }
}

/**
 * Qualifies the `-> R [!eff] [contracts ...]` tail of one trait method signature, leaving a malformed tail for
 * the trait validator to report.
 */
export function xaModRwTraitMsig(rest: unknown, lex: unknown, env: unknown): unknown {
  if (((
    pairp(rest) &&
    (symbolp(head(rest)) && (al_equal(al_str(head(rest)), "->") && pairp(tail(rest))))
  ) === null)) {
    return rest;
  } else {
    const nret = xaModRwType(nth(1n, rest), xaNthSafe(11n, env), env);
    const tail_2 = tail(tail(rest));
    const has = (pairp(tail_2) ? xaTrCapSpecP(head(tail_2)) : null);
    const ctrs = xaModRwTraitCtrs((al_truthy(has) ? tail(tail_2) : tail_2), lex, env, null);
    const wcap = (al_truthy(has) ? cons(head(tail_2), ctrs) : ctrs);
    return cons(head(rest), cons(nret, wcap));
  }
}

/**
 * Qualifies one `(m ((x a) ...) -> R ...)` trait method declaration: its name becomes a member of the enclosing
 * module and every type and contract expression is resolved in the module's scope. A Wave-T11 default method
 * `(def le ((x a) (y a)) -> bool ...)` is qualified like an impl method, so the module prefix lands on the
 * method name (`m/le`, a real exported member) and never on the `def` keyword that heads the entry.
 */
export function xaModRwTraitMethod(m: unknown, curmod: unknown, tpset: unknown, env: unknown, tdisp: unknown): unknown {
  if ((xaTrChkTraitEntry(m, tdisp) === null)) {
    return m;
  } else if (al_truthy(xaModTraitDefEntryP(m))) {
    return xaModRwImplMethod(m, curmod, xaModEnvWithTpset(env, tpset), tdisp);
  } else if (((
    pairp(m)
      ? (
        symbolp(head(m))
          ? ((!(head(m) === null)) ? (al_truthy(xaProperListP(m)) ? pairp(tail(m)) : null) : null)
          : null
      )
      : null
  ) === null)) {
    return m;
  } else {
    const nm = xaModRwMethodName(head(m), curmod, tdisp);
    const env1 = xaModEnvWithTpset(env, tpset);
    const pr = xaModRwParams(nth(1n, m), null, env1);
    const nsig = xaModRwTraitMsig(tail(tail(m)), nth(1n, pr), env1);
    return cons(nm, cons(nth(0n, pr), nsig));
  }
}

/**
 * Qualifies every method declaration of one trait, parsing an optional `:super <spec>` clause rather than
 * mistaking the keyword's spec for a method declaration. The spec's trait names resolve in the module's own
 * scope, so `:super (Eq a)` written inside `(module m ...)` becomes `:super (m/Eq a)` and `:super (m1/Eq a)`
 * keeps the one canonical identity of the imported trait; `((Eq a) (Show a))` resolves each entry. Neither the
 * `:super` keyword nor any entry of its spec is ever qualified as a trait method.
 */
export function xaModRwTraitMethods(ms: unknown, curmod: unknown, tpset: unknown, env: unknown, tdisp: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return reverse(acc);
  } else if ((al_truthy(xaTrSuperKwP(head(ms))) && pairp(tail(ms)))) {
    return xaModRwTraitMethods(tail(tail(ms)), curmod, tpset, env, tdisp, cons(xaModRwSuperSpec(nth(1n, ms), env), cons(head(ms), acc)));
  } else {
    return xaModRwTraitMethods(tail(ms), curmod, tpset, env, tdisp, cons(xaModRwTraitMethod(head(ms), curmod, tpset, env, tdisp), acc));
  }
}

/**
 * Resolves the trait names of a `:super` clause spec in the module's scope. A single `(Eq a)` entry and the
 * `((Eq a) (Show a))` list of several are told apart exactly as `xa-tr-split-super` tells them apart, by
 * whether the spec's first element is the trait name or a nested entry; a malformed spec is left for the
 * trait validator to report.
 */
export function xaModRwSuperSpec(spec: unknown, env: unknown): unknown {
  if (((pairp(spec) ? xaProperListP(spec) : null) === null)) {
    return spec;
  } else if (symbolp(head(spec))) {
    return xaModRwSuperEntry(spec, env);
  } else {
    return xaModRwSuperList(spec, env, null);
  }
}

/** Resolves each entry of a multi-supertrait `:super` spec. */
export function xaModRwSuperList(es: unknown, env: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else if ((!pairp(es))) {
    return xaRevPrepend(acc, es);
  } else {
    return xaModRwSuperList(tail(es), env, cons(xaModRwSuperEntry(head(es), env), acc));
  }
}

/**
 * Resolves one `(Super a)` entry of a `:super` clause: only the trait name is qualified, the declaring trait's
 * own type parameter stays exactly as written.
 */
export function xaModRwSuperEntry(e: unknown, env: unknown): unknown {
  if ((pairp(e) && al_truthy(xaProperListP(e)) && symbolp(head(e)) && (!(head(e) === null)))) {
    return cons(xaModRwSym(head(e), null, null, env), tail(e));
  } else {
    return e;
  }
}

/**
 * Qualifies a `(trait (Name a) ...)` declaration written inside `(module m ...)`: the trait becomes `m/Name` and
 * each method `m/<method>`, the names an importer of `m` reaches them by, so a trait is exported, kept private
 * and aliased exactly as a struct or a function of the same module is.
 */
export function xaModRwTraitForm(f: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      pairp(hdr) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)))
      ? true
      : (() => { throw new Error("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)"); })()
  );
  const tdisp = stringDowncase(al_str(head(hdr)));
  const nname = xaModRwTraitName(head(hdr), curmod);
  const tpset = xaModTpSet(tail(hdr), null);
  const nms = xaModRwTraitMethods(tail(tail(f)), curmod, tpset, env, tdisp, null);
  return cons(head(f), cons(cons(nname, tail(hdr)), nms));
}

/**
 * Qualifies one `(def method ((x T) ...) -> R body)` of an impl block: the method name is qualified by the
 * module writing the impl, and its signature, contracts and body are resolved in that module's scope.
 */
export function xaModRwImplMethod(d: unknown, curmod: unknown, env: unknown, tdisp: unknown): unknown {
  if (((
    pairp(d)
      ? (
        symbolp(head(d))
          ? (
            al_truthy(xaProperListP(d))
              ? (
                al_truthy(xaStrIn(stringDowncase(al_str(head(d))), "def", "defun"))
                  ? (
                    pairp(tail(d)) &&
                    (symbolp(nth(1n, d)) && (al_bool((!(nth(1n, d) === null))) && pairp(tail(tail(d)))))
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  ) === null)) {
    return d;
  } else {
    const nm = xaModRwMethodName(nth(1n, d), curmod, tdisp);
    const pr = xaModRwParams(nth(2n, d), null, env);
    const lex = nth(1n, pr);
    const sig = xaSplitDefunSig(tail(tail(tail(d))));
    const hasret = nth(0n, sig);
    const nret = (al_truthy(hasret) ? xaModRwRetSig(nth(1n, sig), lex, env) : null);
    const hascap = nth(2n, sig);
    const nbody = xaModRwContractsBody(nth(4n, sig), lex, env, null);
    const withcap = (al_truthy(hascap) ? cons(nth(3n, sig), nbody) : nbody);
    const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
    return cons(head(d), cons(nm, cons(nth(0n, pr), nrest)));
  }
}

/** Qualifies every method of one impl block. */
export function xaModRwImplMethods(ds: unknown, curmod: unknown, env: unknown, tdisp: unknown, acc: unknown): unknown {
  if ((pairp(ds) === null)) {
    return reverse(acc);
  } else {
    return xaModRwImplMethods(tail(ds), curmod, env, tdisp, cons(xaModRwImplMethod(head(ds), curmod, env, tdisp), acc));
  }
}

/**
 * Qualifies an `(impl ...)` declaration, concrete or parameterized. The two spellings are told apart by the
 * one shared predicate Pass A uses (`xa-tr-pimpl-form-p`), so module flattening and trait lowering can never
 * disagree about which shape a form has.
 */
export function xaModRwImplForm(f: unknown, env: unknown): unknown {
  if (al_truthy(xaTrPimplFormP(f))) {
    return xaModRwPimplForm(f, env);
  } else {
    return xaModRwCimplForm(f, env);
  }
}

/**
 * Qualifies a concrete `(impl (Trait Type) ...)` declaration: the trait name resolves through the module's own
 * declarations and imports to the one canonical identity `m/Trait` (rejecting a trait module `m` keeps private),
 * and the target type through the same type scope every signature uses, so one `(trait, type)` pair names one
 * impl across the whole program wherever either side was declared.
 */
export function xaModRwCimplForm(f: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      pairp(hdr) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)) &&
      pairp(tail(hdr)) &&
      (tail(tail(hdr)) === null))
      ? true
      : (() => { throw new Error("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)"); })()
  );
  const tdisp = stringDowncase(al_str(head(hdr)));
  const ntr = xaModRwSym(head(hdr), null, null, env);
  const nty = xaModRwType(nth(1n, hdr), null, env);
  const nds = xaModRwImplMethods(tail(tail(f)), curmod, env, tdisp, null);
  return cons(head(f), cons([ntr, nty], nds));
}

/**
 * Qualifies a parameterized `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` declaration, the
 * bare `(impl (a) ...)` spelling of an unconstrained parameter included. The impl's own type parameters are
 * put in scope first, so they stay unqualified in the target type and in every method signature, while each
 * constraint trait, the header trait and the target constructor resolve exactly as in a concrete impl. Before
 * Wave-T11 this form fell into the concrete shape check and failed any program that declared a module.
 */
export function xaModRwPimplForm(f: unknown, env: unknown): unknown {
  const curmod = nth(0n, env);
  const tpsraw = nth(1n, f);
  const hdr = nth(2n, f);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      al_truthy(xaProperListP(tpsraw)) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)) &&
      pairp(tail(hdr)) &&
      (tail(tail(hdr)) === null))
      ? true
      : (() => { throw new Error("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)"); })()
  );
  const tpset = xaModPimplTpSet(tpsraw, xaNthSafe(11n, env));
  const env1 = xaModEnvWithTpset(env, tpset);
  const tdisp = stringDowncase(al_str(head(hdr)));
  const ntps = xaModRwPimplTps(tpsraw, env, null);
  const ntr = xaModRwSym(head(hdr), null, null, env);
  const nty = xaModRwType(nth(1n, hdr), tpset, env1);
  const nds = xaModRwImplMethods(tail(tail(tail(f))), curmod, env1, tdisp, null);
  return cons(head(f), cons(ntps, cons([ntr, nty], nds)));
}

/**
 * Collects the type-parameter names a parameterized impl declares, the bare `a` and the constrained
 * `(a Trait ...)` spellings alike, onto the enclosing type-parameter scope.
 */
export function xaModPimplTpSet(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    return xaModPimplTpSet(tail(ps), (() => {
      const p = head(ps);
      if ((symbolp(p) && (!(p === null)))) {
        return xaAvlPut(stringDowncase(al_str(p)), true, acc);
      } else if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)))) {
        return xaAvlPut(stringDowncase(al_str(head(p))), true, acc);
      } else {
        return acc;
      }
    })());
  }
}

/**
 * Resolves the trait names constraining each type parameter of a parameterized impl through the module's
 * scope, leaving a bare or malformed parameter for the trait validator to report.
 */
export function xaModRwPimplTps(ps: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((!pairp(ps))) {
    return xaRevPrepend(acc, ps);
  } else {
    return xaModRwPimplTps(tail(ps), env, cons(xaModRwHdrTcon(head(ps), env), acc));
  }
}

/**
 * Explicit-stack Pass 2 of module expansion returning `(rewritten-forms . top-unqual)`: flattens `module` bodies,
 * processes `import`s, emits helper copies, and qualifies forms while preserving top-level unqualified imports.
 */
export function xaModRwTopListU(globalDecls: unknown, partial: unknown, forms: unknown, env: unknown, stk: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if ((stk === null)) {
      return cons(reverse(acc), nth(4n, env));
    } else {
      const top = head(stk);
      return xaModRwTopListU(globalDecls, partial, tail(top), head(top), tail(stk), acc);
    }
  } else {
    const f = head(forms);
    const curmod = nth(0n, env);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "module")) {
        const mname = stringDowncase(al_str(nth(1n, f)));
        const mrec = tail(xaAvlGet(mname, nth(6n, env)));
        const mfl = xaMflModule(tail(tail(f)));
        const menv = [
          mname,
          nth(1n, mrec),
          nth(2n, mrec),
          nth(3n, mrec),
          null,
          null,
          nth(6n, env),
          null,
          tail(mfl),
          head(mfl),
          ((head(mfl) === null) ? null : xaMflCopyset(tail(tail(f)), head(mfl), null)),
          null,
          xaNthSafe(12n, env),
          xaNthSafe(13n, env)
        ];
        return xaModRwTopListU(globalDecls, partial, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc);
      } else if (al_equal(hn, "import")) {
        const res = xaModProcessImport(f, curmod, nth(1n, env), nth(4n, env), nth(5n, env), nth(6n, env), partial);
        const nenv = [
          curmod,
          nth(1n, env),
          nth(2n, env),
          nth(3n, env),
          head(res),
          tail(res),
          nth(6n, env),
          null,
          nth(8n, env),
          nth(9n, env),
          nth(10n, env),
          xaNthSafe(11n, env),
          xaNthSafe(12n, env),
          xaNthSafe(13n, env)
        ];
        return xaModRwTopListU(globalDecls, partial, tail(forms), nenv, stk, acc);
      } else if (al_equal(hn, "export")) {
        if ((curmod === null)) {
          return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(f, acc));
        } else {
          return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, acc);
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const cp = xaModRwDefCopy(f, env);
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, (
          (cp === null)
            ? cons(xaModRwDefForm(f, env), acc)
            : cons(cp, cons(xaModRwDefForm(f, env), acc))
        ));
      } else if (al_equal(hn, "trait")) {
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(xaModRwTraitForm(f, env), acc));
      } else if (al_equal(hn, "impl")) {
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(xaModRwImplForm(f, env), acc));
      } else if (al_equal(hn, "defmacro")) {
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(xaModRwDefmacroForm(f, env), acc));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const _pchk = (
          al_truthy(xaProperListP(f))
            ? true
            : (() => { throw new Error("Struct error: malformed struct form"); })()
        );
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const alltypmap = xaModAllTypesEnv(env);
        const alltyps = xaModPutTdecls(xaAvlKeysStk([alltypmap], null), alltypmap, xaAvlPut("__all_tparams", tpset, globalDecls));
        const fields = xaMacStructFieldsInWith(f, alltyps, tpset);
        const qname = ((curmod === null) ? nth(0n, hinfo) : (curmod + ("/" + nth(0n, hinfo))));
        const _fchk = xaMacValidateFields(fields, "Struct error", qname, null);
        const nhdr = xaModRwTopHdr(nth(1n, f), curmod);
        const nfs = xaModRwStructFields(fields, tpset, env, null);
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc));
      } else if (al_equal(hn, "data")) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const nhdr = xaModRwTopHdr(nth(1n, f), curmod);
        const nvs = xaModRwDataVars(tail(tail(f)), curmod, tpset, env, null);
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc));
      } else if (al_equal(hn, "type")) {
        if (((xaProperListP(f) === null) || (!(al_equal(xaListLen(f), 3n))))) {
          throw new Error("Type error: expected (type Name Target)");
        } else {
          const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
          const tpset = xaStrListToAvl(nth(2n, hinfo), null);
          const nhdr = xaModRwTopHdr(nth(1n, f), curmod);
          const ntgt = xaModRwType(nth(2n, f), tpset, env);
          return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons([sym("type"), nhdr, ntgt], acc));
        }
      } else {
        const nf = xaModRwExpr(f, null, env);
        const outf = ((curmod === null) ? nf : [sym("__xa_mod_top"), curmod, nf]);
        return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(outf, acc));
      }
    } else {
      const nf = xaModRwExpr(f, null, env);
      const outf = ((curmod === null) ? nf : [sym("__xa_mod_top"), curmod, nf]);
      return xaModRwTopListU(globalDecls, partial, tail(forms), env, stk, cons(outf, acc));
    }
  }
}

/** Explicit-stack Pass 2 of module expansion returning only the rewritten forms. */
export function xaModRwTopList(globalDecls: unknown, partial: unknown, forms: unknown, env: unknown, stk: unknown, acc: unknown): unknown {
  return head(xaModRwTopListU(globalDecls, partial, forms, env, stk, acc));
}

/** Records every non-exported `mod/name` symbol of one module into the module-privacy map. */
export function xaModPrivKeysLoop(ks: unknown, mname: unknown, expmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const d = head(ks);
    const nacc = ((xaSbHasP(d, expmap) === null) ? xaAvlPut((mname + ("/" + d)), mname, acc) : acc);
    return xaModPrivKeysLoop(tail(ks), mname, expmap, nacc);
  }
}

/** Builds the whole-program privacy map (`mod/name -> owning-mod`) across all declared modules. */
export function xaModBuildPrivmapLoop(mnames: unknown, modmap: unknown, acc: unknown): unknown {
  if ((mnames === null)) {
    return acc;
  } else {
    const mname = head(mnames);
    const mrec = tail(xaAvlGet(mname, modmap));
    const expmap = nth(0n, mrec);
    const defmap = nth(1n, mrec);
    const nacc = xaModPrivKeysLoop(xaAvlKeysStk([defmap], null), mname, expmap, acc);
    return xaModBuildPrivmapLoop(tail(mnames), modmap, nacc);
  }
}

/** Increments the authorized definition count for a module-qualified `fn:`/`mac:`/`typ:` key. */
export function xaModAcInc(key: unknown, acc: unknown): unknown {
  const hit = xaAvlGet(key, acc);
  return xaAvlPut(key, ((hit === null) ? 1n : (tail(hit) + 1n)), acc);
}

/** Increments authorized definition counts for a list of generated symbol keys. */
export function xaModAcIncList(keys: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    return xaModAcIncList(tail(keys), xaModAcInc(head(keys), acc));
  }
}

/**
 * Consumes one authorized slot for a module-qualified definition, failing if user/macro code forged an
 * unauthorized `mod/name` def.
 */
export function xaModAcConsume(key: unknown, acc: unknown): unknown {
  const hit = xaAvlGet(key, acc);
  if (((hit === null) || (tail(hit) <= 0n))) {
    return cons(null, acc);
  } else {
    return cons(true, xaAvlPut(key, (tail(hit) - 1n), acc));
  }
}

/**
 * Generates authorized `fn:` keys for a module-qualified struct's `<name>-<field>` and `<name>-with-<field>` functions
 * (an improper tail is skipped: the expanded declaration is rejected later by the field validator).
 */
export function xaModStructFieldKeys(sname: unknown, fields: unknown, acc: unknown): unknown {
  if ((!pairp(fields))) {
    return acc;
  } else {
    const fnm = stringDowncase(al_str(xaMacFieldName(head(fields))));
    return xaModStructFieldKeys(sname, tail(fields), cons(("fn:" + (sname + ("-" + fnm))), cons(("fn:" + (sname + ("-with-" + fnm))), acc)));
  }
}

/** Generates the complete list of authorized `fn:` keys (`make-*`, `*-p`, accessors/updaters) for a module struct. */
export function xaModStructGenKeys(sname: unknown, fields: unknown): unknown {
  const mp = xaSplitModPrefix(sname);
  const mk = ("fn:" + (head(mp) + ("make-" + tail(mp))));
  const pr = ("fn:" + (sname + "-p"));
  return xaModStructFieldKeys(sname, fields, [mk, pr]);
}

/**
 * Generates authorized `fn:` keys for an ADT variant's `<variant>-<field>` accessors, skipping an improper tail that the
 * expanded `data` validator rejects.
 */
export function xaModDataFieldKeys(vname: unknown, fspecs: unknown, acc: unknown): unknown {
  if ((!pairp(fspecs))) {
    return acc;
  } else {
    const fnm = stringDowncase(al_str(xaMacFieldName(head(fspecs))));
    return xaModDataFieldKeys(vname, tail(fspecs), cons(("fn:" + (vname + ("-" + fnm))), acc));
  }
}

/**
 * Generates authorized `fn:` keys for every ADT variant's constructor, `-p` predicate, and field accessors, tolerating
 * malformed variants (rejected later by the expanded `data` validator).
 */
export function xaModDataVarKeys(vars: unknown, acc: unknown): unknown {
  if ((!pairp(vars))) {
    return acc;
  } else {
    const v = head(vars);
    const vname = stringDowncase(al_str((pairp(v) ? head(v) : v)));
    const fspecs = (symbolp(v) ? null : tail(v));
    const a1 = cons(("fn:" + vname), cons(("fn:" + (vname + "-p")), acc));
    return xaModDataVarKeys(tail(vars), xaModDataFieldKeys(vname, fspecs, a1));
  }
}

/** Generates the complete list of authorized `fn:` keys for a module-qualified `data` declaration. */
export function xaModDataGenKeys(tname: unknown, vars: unknown): unknown {
  return xaModDataVarKeys(vars, [("fn:" + (tname + "-p"))]);
}

/** Associates a module-qualified struct/data type with its expansion-authorized `fn:` keys under `"exp:<tname>"`. */
export function xaModPutExpKeys(tname: unknown, gkeys: unknown, acc: unknown): unknown {
  const ehit = xaAvlGet(("exp:" + tname), acc);
  const prev = ((ehit === null) ? null : tail(ehit));
  return xaAvlPut(("exp:" + tname), xaAppendFast(gkeys, prev), acc);
}

/**
 * Tallies every legitimate module-qualified function, macro, struct, and ADT emitted by `xa-expand-modules`
 * to block forged `/` defs.
 */
export function xaModBuildAuthcounts(stbl: unknown, forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-")) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        const low = stringDowncase(al_str(xaDefHdrName(nth(1n, f))));
        if ((stringFind(low, "/", 0n) >= 0n)) {
          return xaModBuildAuthcounts(stbl, tail(forms), xaModAcInc(("fn:" + low), acc));
        } else {
          return xaModBuildAuthcounts(stbl, tail(forms), acc);
        }
      } else if ((al_equal(hn, "defmacro") && symbolp(nth(1n, f)))) {
        const low = stringDowncase(al_str(nth(1n, f)));
        if ((stringFind(low, "/", 0n) >= 0n)) {
          return xaModBuildAuthcounts(stbl, tail(forms), xaModAcInc(("mac:" + low), acc));
        } else {
          return xaModBuildAuthcounts(stbl, tail(forms), acc);
        }
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sname = nth(0n, hinfo);
        if ((stringFind(sname, "/", 0n) >= 0n)) {
          const tpset = xaStrListToAvl(nth(2n, hinfo), null);
          const fields = xaMacStructFieldsInWith(f, stbl, tpset);
          const gkeys = xaModStructGenKeys(sname, fields);
          const __th_1 = acc;
          const __th_2 = xaModAcInc(("typ:" + sname), __th_1);
          const __th_3 = xaModPutExpKeys(sname, gkeys, __th_2);
          return xaModBuildAuthcounts(stbl, tail(forms), __th_3);
        } else {
          return xaModBuildAuthcounts(stbl, tail(forms), acc);
        }
      } else if (al_equal(hn, "data")) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tname = nth(0n, hinfo);
        if ((stringFind(tname, "/", 0n) >= 0n)) {
          const gkeys = xaModDataGenKeys(tname, tail(tail(f)));
          const __th_1 = acc;
          const __th_2 = xaModAcInc(("typ:" + tname), __th_1);
          const __th_3 = xaModPutExpKeys(tname, gkeys, __th_2);
          return xaModBuildAuthcounts(stbl, tail(forms), __th_3);
        } else {
          return xaModBuildAuthcounts(stbl, tail(forms), acc);
        }
      } else if (al_equal(hn, "type")) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tname = nth(0n, hinfo);
        if ((stringFind(tname, "/", 0n) >= 0n)) {
          return xaModBuildAuthcounts(stbl, tail(forms), xaModAcInc(("typ:" + tname), acc));
        } else {
          return xaModBuildAuthcounts(stbl, tail(forms), acc);
        }
      } else {
        return xaModBuildAuthcounts(stbl, tail(forms), acc);
      }
    } else {
      return xaModBuildAuthcounts(stbl, tail(forms), acc);
    }
  }
}

/** Collects lowercase symbol names from a top-level import's `:only` list without throwing on malformed input. */
export function xaModImpOnlySet(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return cons(true, acc);
  } else if ((pairp(syms) && symbolp(head(syms)) && (!(head(syms) === null)))) {
    return xaModImpOnlySet(tail(syms), xaAvlPut(stringDowncase(al_str(head(syms))), true, acc));
  } else {
    return null;
  }
}

/** Parses top-level import options to detect unqualified imports (`:as` absent) and any `:only` filter without throwing. */
export function xaModImpUnqualOpts(opts: unknown, hasonly: unknown, onlyset: unknown): unknown {
  if ((opts === null)) {
    return [true, hasonly, onlyset];
  } else if ((symbolp(head(opts)) === null)) {
    return null;
  } else {
    const ks = stringDowncase(al_str(head(opts)));
    if (al_equal(ks, ":as")) {
      return null;
    } else if (al_equal(ks, ":only")) {
      if ((al_truthy(hasonly) || (pairp(tail(opts)) === null) || (xaProperListP(nth(1n, opts)) === null))) {
        return null;
      } else {
        const os = xaModImpOnlySet(nth(1n, opts), null);
        if ((os === null)) {
          return null;
        } else {
          return xaModImpUnqualOpts(tail(tail(opts)), true, tail(os));
        }
      }
    } else {
      return null;
    }
  }
}

/** Adds unqualified-imported exported type declarations from one module into `stbl` for top-level struct parsing. */
export function xaModImpAddTypes(ks: unknown, expmap: unknown, typmap: unknown, hasonly: unknown, onlyset: unknown, stbl: unknown): unknown {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    if (((!(xaSbHasP(k, expmap) === null)) &&
      ((hasonly === null) || (!(xaSbHasP(k, onlyset) === null))))) {
      const thit = xaAvlGet(k, typmap);
      const ar = ((thit === null) ? 0n : tail(thit));
      return xaModImpAddTypes(tail(ks), expmap, typmap, hasonly, onlyset, xaAvlPut(("__typ_decl:" + k), [true, ar, null], stbl));
    } else {
      return xaModImpAddTypes(tail(ks), expmap, typmap, hasonly, onlyset, stbl);
    }
  }
}

/** Extends `stbl` with exported type declarations brought into scope by an unqualified top-level `(import ...)`. */
export function xaModImpTypesStep(impform: unknown, modmap: unknown, stbl: unknown): unknown {
  if (((xaProperListP(impform) === null) ||
    (pairp(tail(impform)) === null) ||
    (symbolp(nth(1n, impform)) === null))) {
    return stbl;
  } else {
    const mhit = xaAvlGet(stringDowncase(al_str(nth(1n, impform))), modmap);
    if ((mhit === null)) {
      return stbl;
    } else {
      const opts = xaModImpUnqualOpts(tail(tail(impform)), null, null);
      if ((opts === null)) {
        return stbl;
      } else {
        const mrec = tail(mhit);
        const typmap = nth(2n, mrec);
        return xaModImpAddTypes(xaAvlKeysStk([typmap], null), nth(0n, mrec), typmap, nth(1n, opts), nth(2n, opts), stbl);
      }
    }
  }
}

/**
 * Adds the names a top-level `struct`/`data`/`type`/`trait` declaration defines (type or trait name, constructor,
 * predicate, field accessors and updaters) to the top-level definition set, tracking unqualified imported types in
 * source order so single-field structs referencing imported types parse accurately before collision checks.
 */
export function xaModTopDeclDefs(forms: unknown, modmap: unknown, stbl: unknown, defs: unknown): unknown {
  if ((forms === null)) {
    return defs;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "import")) {
        return xaModTopDeclDefs(tail(forms), modmap, xaModImpTypesStep(f, modmap, stbl), defs);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sname = nth(0n, hinfo);
        const d0 = xaAvlPut(sname, true, xaAvlPut(("make-" + sname), true, xaAvlPut((sname + "-p"), true, defs)));
        const d1 = (
          al_truthy(xaProperListP(f))
            ? (() => {
              const fields = xaMacStructFieldsInWith(f, stbl, xaStrListToAvl(nth(2n, hinfo), null));
              if (al_truthy(xaProperListP(fields))) {
                return xaModAddStructDefs(sname, fields, d0);
              } else {
                return d0;
              }
            })()
            : d0
        );
        return xaModTopDeclDefs(tail(forms), modmap, stbl, d1);
      } else if (al_equal(hn, "data")) {
        const tname = nth(0n, xaParseTypeHdr(nth(1n, f), "Data error"));
        return xaModTopDeclDefs(tail(forms), modmap, stbl, xaAvlPut(tname, true, xaAvlPut((tname + "-p"), true, defs)));
      } else if (al_equal(hn, "type")) {
        const tname = nth(0n, xaParseTypeHdr(nth(1n, f), "Type error"));
        return xaModTopDeclDefs(tail(forms), modmap, stbl, xaAvlPut(tname, true, defs));
      } else if ((al_equal(hn, "trait") &&
        pairp(nth(1n, f)) &&
        symbolp(head(nth(1n, f))) &&
        (!(head(nth(1n, f)) === null)))) {
        return xaModTopDeclDefs(tail(forms), modmap, stbl, xaAvlPut(stringDowncase(al_str(head(nth(1n, f)))), true, defs));
      } else {
        return xaModTopDeclDefs(tail(forms), modmap, stbl, defs);
      }
    } else {
      return xaModTopDeclDefs(tail(forms), modmap, stbl, defs);
    }
  }
}

/** Checks whether `xs` is a proper list of non-empty strings (for validating `__xa_mod_meta` lists). */
export function xaModValidStrListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else if ((stringp(head(xs)) && (al_len(head(xs)) > 0n))) {
    return xaModValidStrListP(tail(xs));
  } else {
    return null;
  }
}

/** Checks whether `xs` is a proper list of `(name . arity)` pairs with non-empty string names and non-negative fixnum arities. */
export function xaModValidTypListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    return null;
  } else {
    const e = head(xs);
    if ((pairp(e) &&
      stringp(head(e)) &&
      (al_len(head(e)) > 0n) &&
      numberp(tail(e)) &&
      al_truthy(xaFixnumFits(tail(e))) &&
      (tail(e) >= 0n))) {
      return xaModValidTypListP(tail(xs));
    } else {
      return null;
    }
  }
}

/** Validates the shape and invariants of an `(__xa_mod_meta name exps typs nullaries macs)` XIF record. */
export function xaModValidMetaP(m: unknown): unknown {
  return (
    pairp(m)
      ? (
        al_truthy(xaProperListP(m))
          ? (
            al_equal(xaListLen(m), 6n)
              ? (
                symbolp(head(m))
                  ? (
                    al_equal(stringDowncase(al_str(head(m))), "__xa_mod_meta")
                      ? (
                        stringp(nth(1n, m))
                          ? (
                            al_truthy(xaModValidNameP(stringDowncase(nth(1n, m))))
                              ? (
                                al_truthy(xaModValidStrListP(nth(2n, m)))
                                  ? (
                                    al_truthy(xaModValidTypListP(nth(3n, m)))
                                      ? (al_truthy(xaModValidStrListP(nth(4n, m))) ? xaModValidStrListP(nth(5n, m)) : null)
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
          )
          : null
      )
      : null
  );
}

/** Inserts every lowercased string in `xs` into an AVL map bound to `val`. */
export function xaModAvlFromStrs(xs: unknown, val: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaModAvlFromStrs(tail(xs), val, xaAvlPut(stringDowncase(head(xs)), val, acc));
  }
}

/** Inserts every `(name . arity)` entry in `xs` into a type-arity AVL map. */
export function xaModAvlFromTyps(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const e = head(xs);
    return xaModAvlFromTyps(tail(xs), xaAvlPut(stringDowncase(head(e)), tail(e), acc));
  }
}

/** Extracts sibling `(__xa_mod_meta ...)` records from XIF metadata into an initial `modmap` for cross-unit imports. */
export function xaModIfmMods(ifm: unknown, acc: unknown): unknown {
  if ((ifm === null)) {
    return acc;
  } else {
    const m = head(ifm);
    if ((pairp(m) && symbolp(head(m)) && al_equal(stringDowncase(al_str(head(m))), "__xa_mod_meta"))) {
      if ((xaModValidMetaP(m) === null)) {
        throw new Error("Module error: malformed __xa_mod_meta record");
      } else {
        const mnm = stringDowncase(nth(1n, m));
        const expmap = xaModAvlFromStrs(nth(2n, m), true, null);
        const typmap = xaModAvlFromTyps(nth(3n, m), null);
        const adtset = xaModAvlFromStrs(nth(4n, m), sym("nullary"), null);
        const macset = xaModAvlFromStrs(nth(5n, m), true, null);
        const mrec = [expmap, expmap, typmap, adtset, macset];
        return xaModIfmMods(tail(ifm), xaAvlPut(mnm, mrec, acc));
      }
    } else {
      return xaModIfmMods(tail(ifm), acc);
    }
  }
}

/** Seeds `mod-exptyps` (module -> exported type-arity AVL map) from pre-seeded sibling module interfaces. */
export function xaModSeedExptyps(ks: unknown, modmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const mrec = tail(xaAvlGet(k, modmap));
    const expmap = nth(0n, mrec);
    const typmap = nth(2n, mrec);
    const exptyps = xaModFilterExpTypes(xaAvlKeysStk([typmap], null), typmap, expmap, null);
    return xaModSeedExptyps(tail(ks), modmap, xaAvlPut(k, exptyps, acc));
  }
}

/** Collects exported `(name . arity)` pairs from a module's `typmap` and `expmap`. */
export function xaModExportedTypPairs(ks: unknown, typmap: unknown, expmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    if ((!(xaSbHasP(k, expmap) === null))) {
      return xaModExportedTypPairs(tail(ks), typmap, expmap, cons(cons(k, tail(xaAvlGet(k, typmap))), acc));
    } else {
      return xaModExportedTypPairs(tail(ks), typmap, expmap, acc);
    }
  }
}

/** Collects exported nullary ADT variant names from a module's `adtset` and `expmap`. */
export function xaModExportedNullaries(ks: unknown, adtset: unknown, expmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    if (((!(xaSbHasP(k, expmap) === null)) && al_truthy(xaModIsNullaryAdtP(k, adtset)))) {
      return xaModExportedNullaries(tail(ks), adtset, expmap, cons(k, acc));
    } else {
      return xaModExportedNullaries(tail(ks), adtset, expmap, acc);
    }
  }
}

/** Collects exported `defmacro` names from a module's `macset` and `expmap`. */
export function xaModExportedMacs(ks: unknown, expmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    if ((!(xaSbHasP(k, expmap) === null))) {
      return xaModExportedMacs(tail(ks), expmap, cons(k, acc));
    } else {
      return xaModExportedMacs(tail(ks), expmap, acc);
    }
  }
}

/** Serializes one module's collected interface `mrec` into an XIF `(__xa_mod_meta ...)` form. */
export function xaModMrecToMeta(mname: unknown, mrec: unknown): unknown {
  const expmap = nth(0n, mrec);
  const typmap = nth(2n, mrec);
  const adtset = nth(3n, mrec);
  const macset = nth(4n, mrec);
  const exps = xaAvlKeysStk([expmap], null);
  const typs = xaModExportedTypPairs(xaAvlKeysStk([typmap], null), typmap, expmap, null);
  const nullaries = xaModExportedNullaries(xaAvlKeysStk([adtset], null), adtset, expmap, null);
  const macs = xaModExportedMacs(xaAvlKeysStk([macset], null), expmap, null);
  return [sym("__xa_mod_meta"), mname, exps, typs, nullaries, macs];
}

/** Extracts `(__xa_mod_meta ...)` forms and local module names for all `(module ...)` blocks declared in `forms`. */
export function xaModExtractMetasLoop(forms: unknown, modmap: unknown, macc: unknown, nacc: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(macc), reverse(nacc));
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(al_str(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)))) {
      const mname = stringDowncase(al_str(nth(1n, f)));
      const mhit = xaAvlGet(mname, modmap);
      if ((mhit === null)) {
        return xaModExtractMetasLoop(tail(forms), modmap, macc, nacc);
      } else {
        return xaModExtractMetasLoop(tail(forms), modmap, cons(xaModMrecToMeta(mname, tail(mhit)), macc), cons(mname, nacc));
      }
    } else {
      return xaModExtractMetasLoop(tail(forms), modmap, macc, nacc);
    }
  }
}

/** Computes `(mod-metas . privmap)` for all `(module ...)` blocks declared in a compilation unit, seeded by sibling `ifm`. */
export function xaModUnitIface(forms: unknown, ifm: unknown): unknown {
  const outerTypes = xaModIfmTypes(ifm, null);
  const seedMods = xaModIfmMods(ifm, null);
  const globalTypes = xaModPrescanTypes(forms, outerTypes);
  const globalDecls = xaModPutTdecls(xaAvlKeysStk([globalTypes], null), globalTypes, null);
  const modExptyps = xaModPrescanModExptyps(forms, xaModSeedExptyps(xaAvlKeysStk([seedMods], null), seedMods, null));
  const col = xaModCollectLoop(forms, seedMods, null, null, null, globalDecls, modExptyps);
  const modmap = nth(0n, col);
  const ex = xaModExtractMetasLoop(forms, modmap, null, null);
  const privmap = xaModBuildPrivmapLoop(tail(ex), modmap, null);
  return cons(head(ex), privmap);
}

/**
 * Rewrites generated `defun`/`def` forms that `xa-mod-priv-hit` finds private in `privmap` to `defun-local` so private
 * module struct/data helpers, impl helpers of private traits and specializations of private generics stay unexported.
 */
export function xaModLocalizePrivDefs(forms: unknown, privmap: unknown, acc: unknown): unknown {
  if ((privmap === null)) {
    return forms;
  } else if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const nf = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy((() => {
          const hn = stringDowncase(al_str(head(f)));
          return (al_equal(hn, "defun") || al_equal(hn, "def"));
        })()))
        ? (() => {
          const fn0 = xaDefHdrName(nth(1n, f));
          if (((!(fn0 === null)) && (!(xaModPrivHit(stringDowncase(al_str(fn0)), privmap) === null)))) {
            return cons(sym("defun-local"), tail(f));
          } else {
            return f;
          }
        })()
        : f
    );
    return xaModLocalizePrivDefs(tail(forms), privmap, cons(nf, acc));
  }
}

/**
 * Filters a list of generated `defun` forms to only those `xa-mod-priv-hit` does not find module-private in
 * `privmap` (impl helpers of private traits and specializations of private generics included), returning
 * `(pub-defs . pub-name-set)`.
 */
export function xaModFilterPubDefs(defs: unknown, privmap: unknown, dacc: unknown, nset: unknown): unknown {
  if ((defs === null)) {
    return cons(reverse(dacc), nset);
  } else {
    const f = head(defs);
    const fn0 = ((pairp(f) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    const low = ((fn0 === null) ? "" : stringDowncase(al_str(fn0)));
    if (((!(privmap === null)) && (!(fn0 === null)) && (!(xaModPrivHit(low, privmap) === null)))) {
      return xaModFilterPubDefs(tail(defs), privmap, dacc, nset);
    } else {
      return xaModFilterPubDefs(tail(defs), privmap, cons(f, dacc), ((fn0 === null) ? nset : xaAvlPut(low, true, nset)));
    }
  }
}

/** Checks whether any public generated function name in `ks` has prefix `pfx` (`"<struct>-"`). */
export function xaModAnyKeyPrefixP(ks: unknown, pfx: unknown, plen: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (((al_len(head(ks)) >= plen) && al_equal(al_sub(head(ks), 0n, plen), pfx))) {
    return true;
  } else {
    return xaModAnyKeyPrefixP(tail(ks), pfx, plen);
  }
}

/** Checks whether any variant constructor, predicate, or field accessor of a `data` meta is publicly exported in `pub-set`. */
export function xaModAnyVmetaPubP(vmeta: unknown, pubSet: unknown, pubKeys: unknown): unknown {
  if ((vmeta === null)) {
    return null;
  } else {
    const vname = stringDowncase(head(head(vmeta)));
    const vpfx = (vname + "-");
    if (((!(xaSbHasP(vname, pubSet) === null)) ||
      (!(xaSbHasP((vname + "-p"), pubSet) === null)) ||
      al_truthy(xaModAnyKeyPrefixP(pubKeys, vpfx, al_len(vpfx))))) {
      return true;
    } else {
      return xaModAnyVmetaPubP(tail(vmeta), pubSet, pubKeys);
    }
  }
}

/**
 * Filters XIF1 metas to omit completely private module types unless referenced in an exported function's signature (`sig-types`),
 * keeping `(__xa_data_base name base)` reservations for private `data` ADTs so whole-program tag-base allocation never collides.
 */
export function xaModFilterPubMetas(metas: unknown, privmap: unknown, pubSet: unknown, pubKeys: unknown, sigTypes: unknown, acc: unknown): unknown {
  if ((privmap === null)) {
    return metas;
  } else if ((metas === null)) {
    return reverse(acc);
  } else {
    const m = head(metas);
    const mh = ((pairp(m) && symbolp(head(m))) ? stringDowncase(al_str(head(m))) : "");
    const nm = ((pairp(m) && pairp(tail(m)) && stringp(nth(1n, m))) ? stringDowncase(nth(1n, m)) : "");
    const inSig = (al_bool((!(sigTypes === null))) && al_bool((!(xaSbHasP(nm, sigTypes) === null))));
    const keep = (al_equal(mh, "__xa_type_meta") ? ((xaSbHasP(nm, privmap) === null) ? true : inSig) : (al_equal(mh, "__xa_struct_meta") ? (
      ((xaSbHasP(nm, privmap) === null) || al_truthy(inSig))
        ? true
        : (() => {
          const mp = xaSplitModPrefix(nm);
          const mk = (head(mp) + ("make-" + tail(mp)));
          const spfx = (nm + "-");
          return (
            (!(xaSbHasP(mk, pubSet) === null))
              ? true
              : (
                (!(xaSbHasP((nm + "-p"), pubSet) === null))
                  ? true
                  : xaModAnyKeyPrefixP(pubKeys, spfx, al_len(spfx))
              )
          );
        })()
    ) : (al_equal(mh, "__xa_data_meta") ? (
      ((xaSbHasP(nm, privmap) === null) || al_truthy(inSig))
        ? true
        : (
          (!(xaSbHasP((nm + "-p"), pubSet) === null))
            ? true
            : (pairp(tail(tail(tail(m)))) ? xaModAnyVmetaPubP(nth(3n, m), pubSet, pubKeys) : null)
        )
    ) : true)));
    const acc1 = (al_truthy(keep) ? cons(m, acc) : ((al_equal(mh, "__xa_data_meta") && pairp(tail(tail(m)))) ? cons([sym("__xa_data_base"), nm, nth(2n, m)], acc) : acc));
    return xaModFilterPubMetas(tail(metas), privmap, pubSet, pubKeys, sigTypes, acc1);
  }
}

/** Collects XIF type names for field parsing without treating them as local module members. */
export function xaModIfmTypes(ifm: unknown, acc: unknown): unknown {
  if ((ifm === null)) {
    return acc;
  } else {
    const m = head(ifm);
    const hn = ((pairp(m) && symbolp(head(m))) ? head(m) : null);
    if (((hn === null) || al_equal(hn, sym("__xa_mod_meta")) || al_equal(hn, sym("__xa_data_base")))) {
      return xaModIfmTypes(tail(ifm), acc);
    } else {
      const nm = stringDowncase(nth(1n, m));
      const arity = (al_equal(hn, sym("__xa_type_meta")) ? nth(2n, m) : ((pairp(tail(tail(tail(tail(m))))) && numberp(nth(4n, m))) ? nth(4n, m) : 0n));
      return xaModIfmTypes(tail(ifm), xaAvlPut(nm, arity, acc));
    }
  }
}

/** Module-system expander returning `(expanded-forms . top-unqual)` with optional sibling metadata and trait checks. */
export function xaExpandModulesIfExt(forms: unknown, ifm: unknown): unknown {
  return xaExpandModulesWithModsExt(forms, xaModIfmTypes(ifm, null), xaModIfmMods(ifm, null), ifm, null);
}

/** Module-system expander with optional sibling type and module metadata and Phase-1 XIF partial-discovery flag. */
export function xaExpandModulesIfOpt(forms: unknown, ifm: unknown, partial: unknown): unknown {
  return head(xaExpandModulesWithModsExt(forms, xaModIfmTypes(ifm, null), xaModIfmMods(ifm, null), ifm, partial));
}

/** Module-system expander with optional sibling type and module metadata for XAO builds. */
export function xaExpandModulesIf(forms: unknown, ifm: unknown): unknown {
  return xaExpandModulesIfOpt(forms, ifm, null);
}

/**
 * Flatten modules with outer types and pre-seeded sibling interfaces, rejecting unqualified imports (and module-body
 * bindings, `xa-mod-chk-scope-traits`) that collide with trait methods in `forms` or `tr-ifm`; returns
 * `(expanded-forms . top-unqual)` for macro-wave and XAO checks.
 */
export function xaExpandModulesWithModsExt(forms: unknown, outerTypes: unknown, seedMods: unknown, trIfm: unknown, partial: unknown): unknown {
  const globalTypes = xaModPrescanTypes(forms, outerTypes);
  const globalDecls = xaModPutTdecls(xaAvlKeysStk([globalTypes], null), globalTypes, null);
  const seedExptyps = ((seedMods === null) ? null : xaModSeedExptyps(xaAvlKeysStk([seedMods], null), seedMods, null));
  const modExptyps = xaModPrescanModExptyps(forms, seedExptyps);
  const col = xaModCollectLoop(forms, seedMods, null, null, null, globalDecls, modExptyps);
  const modmap = nth(0n, col);
  const toptypes = nth(2n, col);
  const topadt = nth(3n, col);
  const topdefs = xaModTopDeclDefs(forms, modmap, globalDecls, nth(1n, col));
  const topmfl = ((modmap === null) ? cons(null, null) : xaMflModule(forms));
  const env0 = [
    null,
    topdefs,
    toptypes,
    topadt,
    null,
    null,
    modmap,
    null,
    tail(topmfl),
    head(topmfl),
    null,
    null,
    toptypes,
    topadt
  ];
  const rwp = xaModRwTopListU(globalDecls, partial, forms, env0, null, null);
  const rws = head(rwp);
  const topUnqual = tail(rwp);
  const _tic = xaTrChkUnqualImports(forms, trIfm, topUnqual);
  const _msc = xaModChkScopeTraits(forms, trIfm, modmap);
  const out = (
    (modmap === null)
      ? rws
      : (() => {
        const privmap = xaModBuildPrivmapLoop(xaAvlKeysStk([modmap], null), modmap, null);
        const authcounts = xaModBuildAuthcounts(globalDecls, rws, null);
        return cons([sym("__xa_mod_priv_meta"), privmap, authcounts], rws);
      })()
  );
  return cons(out, topUnqual);
}

/**
 * Flatten modules with outer types and pre-seeded sibling module interfaces available; `partial` defers unknown
 * sibling imports and local/import collisions only during isolated Phase-1 XIF discovery before sibling metas arrive.
 */
export function xaExpandModulesWithModsOpt(forms: unknown, outerTypes: unknown, seedMods: unknown, partial: unknown): unknown {
  return head(xaExpandModulesWithModsExt(forms, outerTypes, seedMods, null, partial));
}

/**
 * Flatten modules with outer and imported types available for field syntax; `partial` defers local/import
 * collisions only during isolated Phase-1 XIF discovery before sibling types arrive.
 */
export function xaExpandModulesWithTypesOpt(forms: unknown, outerTypes: unknown, partial: unknown): unknown {
  return xaExpandModulesWithModsOpt(forms, outerTypes, null, partial);
}

/** Flatten modules with the outer type namespace available for field syntax, not member qualification. */
export function xaExpandModulesWithTypes(forms: unknown, outerTypes: unknown): unknown {
  return xaExpandModulesWithTypesOpt(forms, outerTypes, null);
}

/** Standalone module expansion has no sibling XIF metadata. */
export function xaExpandModules(forms: unknown): unknown {
  return xaExpandModulesIf(forms, null);
}

/**
 * Pushes parameter refinement predicates onto a worklist for nested-module or privacy validation (a non-list or dotted
 * parameter list stops the walk, leaving its diagnostic to the frontend shape check).
 */
export function xaModPushParamPreds(ps: unknown, stk: unknown): unknown {
  if ((!pairp(ps))) {
    return stk;
  } else {
    const p = head(ps);
    const ns = ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) ? cons(nth(2n, p), stk) : stk);
    return xaModPushParamPreds(tail(ps), ns);
  }
}

/** Pushes `case`/`match`/`recv-match` clause bodies onto a validation stack while skipping keys/patterns. */
export function xaModPushClauseBodies(cls: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const ns = (pairp(cl) ? xaRevPrepend(tail(cl), stk) : stk);
    return xaModPushClauseBodies(tail(cls), ns);
  }
}

/** Pushes all elements (including improper tails) of a list onto a module-validation stack. */
export function xaModPushAny(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaModPushAny(tail(xs), cons(head(xs), stk));
  } else {
    return cons(xs, stk);
  }
}

/** Pushes only compound `pairp` elements of a list onto a module-validation stack, skipping atoms inline. */
export function xaModPushPairs(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    const el = head(xs);
    return xaModPushPairs(tail(xs), (pairp(el) ? cons(el, stk) : stk));
  } else {
    return stk;
  }
}

/** Case-folded fallback step of `xa-mod-chk-expr-loop` for heads containing uppercase letters or internal `__xa_` prefixes. */
export function xaModChkExprSlow(hn: unknown, args: unknown, rem: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return xaModChkExprLoop(rem);
  } else if (al_equal(hn, "quasiquote")) {
    return xaModChkExprLoop(xaChkPushQqUnqRaw((pairp(args) ? [cons(head(args), 0n)] : null), rem));
  } else if (al_equal(hn, "defmacro")) {
    const mbody = ((pairp(args) && pairp(tail(args))) ? tail(tail(args)) : null);
    return xaModChkExprLoop(xaModPushPairs(mbody, rem));
  } else if (al_equal(hn, "module")) {
    throw new Error("Module error: module must be at top level");
  } else if (al_equal(hn, "import")) {
    throw new Error("Module error: (import ...) is only allowed at top level or inside (module ...)");
  } else if ((al_equal(hn, "defun") ||
    al_equal(hn, "defun-local") ||
    al_equal(hn, "def") ||
    al_equal(hn, "def-"))) {
    if ((pairp(args) && pairp(tail(args)))) {
      return xaModChkExprLoop(xaModPushParamPreds(nth(1n, args), xaModPushPairs(tail(tail(args)), rem)));
    } else {
      return xaModChkExprLoop(xaModPushPairs(args, rem));
    }
  } else if ((al_equal(hn, "struct") ||
    al_equal(hn, "defstruct") ||
    al_equal(hn, "data") ||
    al_equal(hn, "type"))) {
    return xaModChkExprLoop(rem);
  } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
    if (pairp(args)) {
      return xaModChkExprLoop(xaModPushPairs(tail(args), xaPushMcRhssSafe(head(args), rem)));
    } else {
      return xaModChkExprLoop(rem);
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xaModChkExprLoop(xaModPushPairs(nth(4n, xaParseLambdaHdr(args)), rem));
    } else {
      return xaModChkExprLoop(rem);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if ((pairp(args) && pairp(tail(args)))) {
      return xaModChkExprLoop(cons(nth(1n, args), xaModPushPairs(tail(tail(args)), rem)));
    } else {
      return xaModChkExprLoop(xaModPushPairs(args, rem));
    }
  } else if (al_equal(hn, "__xa_setq")) {
    if ((pairp(args) && pairp(tail(args)))) {
      return xaModChkExprLoop(cons(nth(1n, args), rem));
    } else {
      return xaModChkExprLoop(rem);
    }
  } else if ((al_equal(hn, "match") || al_equal(hn, "case"))) {
    if (pairp(args)) {
      return xaModChkExprLoop(cons(head(args), xaModPushClauseBodies(tail(args), rem)));
    } else {
      return xaModChkExprLoop(rem);
    }
  } else if (al_equal(hn, "recv-match")) {
    return xaModChkExprLoop(xaModPushClauseBodies(args, rem));
  } else {
    return xaModChkExprLoop(xaModPushPairs(args, rem));
  }
}

/**
 * Explicit-stack check ensuring `(module ...)` and `(import ...)` never appear nested inside expressions or
 * definitions.
 */
export function xaModChkExprLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaModChkExprLoop(rem);
    } else {
      const hd = head(e);
      const args = tail(e);
      if ((symbolp(hd) === null)) {
        return xaModChkExprLoop(xaModPushPairs(e, rem));
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaModChkExprLoop(rem);
          }
          case sym("quasiquote"):
          {
            return xaModChkExprLoop(xaChkPushQqUnqRaw((pairp(args) ? [cons(head(args), 0n)] : null), rem));
          }
          case sym("defmacro"):
          {
            const mbody = ((pairp(args) && pairp(tail(args))) ? tail(tail(args)) : null);
            return xaModChkExprLoop(xaModPushPairs(mbody, rem));
          }
          case sym("module"):
          {
            throw new Error("Module error: module must be at top level");
          }
          case sym("import"):
          {
            throw new Error("Module error: (import ...) is only allowed at top level or inside (module ...)");
          }
          case sym("defun"):
          case sym("defun-local"):
          case sym("def"):
          case sym("def-"):
          {
            if ((pairp(args) && pairp(tail(args)))) {
              return xaModChkExprLoop(xaModPushParamPreds(nth(1n, args), xaModPushPairs(tail(tail(args)), rem)));
            } else {
              return xaModChkExprLoop(xaModPushPairs(args, rem));
            }
          }
          case sym("struct"):
          case sym("defstruct"):
          case sym("data"):
          case sym("type"):
          {
            return xaModChkExprLoop(rem);
          }
          case sym("let"):
          case sym("let*"):
          case sym("par-let"):
          {
            if (pairp(args)) {
              return xaModChkExprLoop(xaModPushPairs(tail(args), xaPushMcRhssSafe(head(args), rem)));
            } else {
              return xaModChkExprLoop(rem);
            }
          }
          case sym("lambda"):
          {
            if (pairp(args)) {
              return xaModChkExprLoop(xaModPushPairs(nth(4n, xaParseLambdaHdr(args)), rem));
            } else {
              return xaModChkExprLoop(rem);
            }
          }
          case sym("mv-let"):
          case sym("bind"):
          {
            if ((pairp(args) && pairp(tail(args)))) {
              return xaModChkExprLoop(cons(nth(1n, args), xaModPushPairs(tail(tail(args)), rem)));
            } else {
              return xaModChkExprLoop(xaModPushPairs(args, rem));
            }
          }
          case sym("match"):
          case sym("case"):
          {
            if (pairp(args)) {
              return xaModChkExprLoop(cons(head(args), xaModPushClauseBodies(tail(args), rem)));
            } else {
              return xaModChkExprLoop(rem);
            }
          }
          case sym("recv-match"):
          {
            return xaModChkExprLoop(xaModPushClauseBodies(args, rem));
          }
          default:
          {
            const raw = al_str(hd);
            const n = al_len(raw);
            if (((n > 0n) && (!(al_at(raw, 0n) === 95n)) && (xaStrHasUpperP(raw, 0n, n) === null))) {
              return xaModChkExprLoop(xaModPushPairs(args, rem));
            } else {
              return xaModChkExprSlow(stringDowncase(raw), args, rem);
            }
          }
        }
      }
    }
  }
}

/** Pushes non-`import` forms of a top-level `module` body onto the nested-module/import check stack. */
export function xaModChkModbody(body: unknown, stk: unknown): unknown {
  if ((body === null)) {
    return stk;
  } else {
    const f = head(body);
    const ns = (
      (pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "import"))
        ? stk
        : cons(f, stk)
    );
    return xaModChkModbody(tail(body), ns);
  }
}

/** Pushes top-level forms (unwrapping top-level `module` bodies and allowing top-level `import`) for nesting validation. */
export function xaModChkTopPush(forms: unknown, stk: unknown): unknown {
  if ((forms === null)) {
    return stk;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "module")) {
        return xaModChkTopPush(tail(forms), xaModChkModbody(tail(tail(f)), stk));
      } else if (al_equal(hn, "import")) {
        return xaModChkTopPush(tail(forms), stk);
      } else {
        return xaModChkTopPush(tail(forms), cons(f, stk));
      }
    } else {
      return xaModChkTopPush(tail(forms), cons(f, stk));
    }
  }
}

/** Preflight gate rejecting misplaced `(module ...)` or `(import ...)` forms anywhere outside top level. */
export function xaModChkNestedModimp(forms: unknown): unknown {
  return xaModChkExprLoop(xaModChkTopPush(forms, null));
}

/** Extracts the owning module name before the final `/` of a qualified function name (or nil if top-level). */
export function xaModPrivOfFn(fnm: unknown): unknown {
  const low = stringDowncase(fnm);
  const sl = xaModLastSlash(low, 0n, -1n);
  if ((sl < 0n)) {
    return null;
  } else {
    return al_sub(low, 0n, sl);
  }
}

/** Walks quoted/quasiquoted data to ensure macro expansions cannot smuggle private `mod/sym` references across modules. */
export function xaModChkPrivQuote(stk: unknown, privmap: unknown, ownmod: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const stk0 = (pairp(stk) ? stk : [stk]);
    const q = head(stk0);
    const rem = tail(stk0);
    if (symbolp(q)) {
      const _ok = xaModPrivFail(stringDowncase(al_str(q)), privmap, ownmod);
      return xaModChkPrivQuote(rem, privmap, ownmod);
    } else if (pairp(q)) {
      return xaModChkPrivQuote(cons(head(q), cons(tail(q), rem)), privmap, ownmod);
    } else {
      return xaModChkPrivQuote(rem, privmap, ownmod);
    }
  }
}

/** Collects type expressions from typed `(var Type ...)` parameter or `bind`/`mv-let` binder entries. */
export function xaModPushParamTypes(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    const p = head(ps);
    return xaModPushParamTypes(tail(ps), ((pairp(p) && pairp(tail(p))) ? cons(nth(1n, p), acc) : acc));
  }
}

/** Collects type expressions from typed `((var Type) init)` bindings in `let`/`let*`/`par-let`. */
export function xaModPushLetLhsTypes(bnds: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    return xaModPushLetLhsTypes(tail(bnds), ((pairp(b) && pairp(head(b)) && pairp(tail(head(b)))) ? cons(nth(1n, head(b)), acc) : acc));
  }
}

/**
 * Explicit-stack post-expansion privacy enforcer ensuring no code outside a module references its non-exported symbols
 * (checking inline `let`/`lambda`/`bind` type annotations too when `chk-types-p` is non-nil; a dotted tail such as an
 * improper field spec is walked as one more element, leaving its diagnostic to the validators).
 */
export function xaModChkPrivLoopEx(stk: unknown, privmap: unknown, ownmod: unknown, chkTypesP: unknown): unknown {
  if (((privmap === null) || (stk === null))) {
    return true;
  } else {
    const stk0 = (pairp(stk) ? stk : [stk]);
    const e = head(stk0);
    const rem = tail(stk0);
    if (symbolp(e)) {
      const _ok = xaModPrivFail(stringDowncase(al_str(e)), privmap, ownmod);
      return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP);
    } else if ((pairp(e) === null)) {
      return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP);
    } else {
      const hd = head(e);
      const args = tail(e);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "__xa_vec_lit") || al_equal(hn, "quote") || al_equal(hn, "quasiquote"))) {
          const _qok = xaModChkPrivQuote(args, privmap, ownmod);
          return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
          const _tok = (
            (al_truthy(chkTypesP) && pairp(args))
              ? xaModChkPrivQuote(xaModPushLetLhsTypes(head(args), null), privmap, ownmod)
              : true
          );
          return xaModChkPrivLoopEx(xaRevPrependSafe(tail(args), xaPushMcRhssSafe(head(args), rem)), privmap, ownmod, chkTypesP);
        } else if (al_equal(hn, "lambda")) {
          const lh = xaParseLambdaHdr(args);
          const _tok = (
            al_truthy(chkTypesP)
              ? (() => {
                const ts0 = xaModPushParamTypes(nth(0n, lh), null);
                const ts1 = (al_truthy(nth(2n, lh)) ? cons(nth(3n, lh), ts0) : ts0);
                return xaModChkPrivQuote(ts1, privmap, ownmod);
              })()
              : true
          );
          return xaModChkPrivLoopEx(xaRevPrependSafe(nth(4n, lh), rem), privmap, ownmod, chkTypesP);
        } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
          const _tok = (
            (al_truthy(chkTypesP) && pairp(args))
              ? xaModChkPrivQuote(xaModPushParamTypes(head(args), null), privmap, ownmod)
              : true
          );
          return xaModChkPrivLoopEx(cons(nth(1n, args), xaRevPrependSafe(tail(tail(args)), rem)), privmap, ownmod, chkTypesP);
        } else if (al_equal(hn, "case")) {
          return xaModChkPrivLoopEx(cons(head(args), xaModPushClauseBodies(tail(args), rem)), privmap, ownmod, chkTypesP);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaModChkPrivLoopEx(cons(head(args), cons(nth(1n, args), rem)), privmap, ownmod, chkTypesP);
        } else {
          return xaModChkPrivLoopEx(cons(hd, xaRevPrependSafe(args, rem)), privmap, ownmod, chkTypesP);
        }
      } else {
        return xaModChkPrivLoopEx(cons(hd, xaRevPrependSafe(args, rem)), privmap, ownmod, chkTypesP);
      }
    }
  }
}

/** Wrapper for `xa-mod-chk-priv-loop-ex` with type-annotation privacy enforcement enabled. */
export function xaModChkPrivLoop(stk: unknown, privmap: unknown, ownmod: unknown): unknown {
  return xaModChkPrivLoopEx(stk, privmap, ownmod, true);
}

/**
 * Rejects top-level `(export ...)` declarations that try to re-export a private module-qualified symbol (impl helpers
 * and specializations included, through `xa-mod-priv-hit`).
 */
export function xaModChkExportPriv(syms: unknown, privmap: unknown): unknown {
  if ((syms === null)) {
    return true;
  } else {
    const s = head(syms);
    const _ok = (
      symbolp(s)
        ? (() => {
          const low = stringDowncase(al_str(s));
          if ((!(xaModPrivHit(low, privmap) === null))) {
            throw new Error(("Module error: cannot export private module symbol " + al_str(s)));
          } else {
            return true;
          }
        })()
        : true
    );
    return xaModChkExportPriv(tail(syms), privmap);
  }
}

/** Enforces module privacy across a `defun`'s parameter types/predicates, return type/refinement, and body under `ownmod`. */
export function xaModChkDefunPrivInEx(f: unknown, privmap: unknown, ownmod: unknown, chkTypesP: unknown): unknown {
  const fntps = (
    pairp(nth(1n, f))
      ? xaStrListToAvl(nth(2n, xaParseFnHdr(nth(1n, f), "Function error")), null)
      : null
  );
  const s0 = xaModPushParamPreds(nth(2n, f), null);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const sp = (
    al_truthy(head(sig))
      ? xaSplitRetRefinementTp(nth(1n, sig), null, null, fntps)
      : cons(null, null)
  );
  const _tok = (
    al_truthy(chkTypesP)
      ? (() => {
        const ts0 = xaModPushParamTypes(nth(2n, f), null);
        const ts1 = ((al_truthy(head(sig)) && (!(head(sp) === null))) ? cons(head(sp), ts0) : ts0);
        return xaModChkPrivQuote(ts1, privmap, ownmod);
      })()
      : true
  );
  const s1 = ((!(tail(sp) === null)) ? cons(tail(sp), s0) : s0);
  const s2 = xaRevPrependSafe(nth(4n, sig), s1);
  return xaModChkPrivLoopEx(s2, privmap, ownmod, chkTypesP);
}

/** Wrapper for `xa-mod-chk-defun-priv-in-ex` with type-annotation privacy enforcement enabled. */
export function xaModChkDefunPrivIn(f: unknown, privmap: unknown, ownmod: unknown): unknown {
  return xaModChkDefunPrivInEx(f, privmap, ownmod, true);
}

/** Scans expanded forms for `__xa_mod_priv_meta` and `__xa_mod_top` markers to recover `privmap` and `authcounts`. */
export function xaModFindPrivmeta(forms: unknown, hasmeta: unknown, privmap: unknown, hasauth: unknown, authcounts: unknown): unknown {
  if ((forms === null)) {
    return [hasmeta, privmap, hasauth, authcounts];
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "__xa_mod_priv_meta")) {
        const npm = ((privmap === null) ? nth(1n, f) : privmap);
        const nha = (al_truthy(hasauth) ? hasauth : pairp(tail(tail(f))));
        const nac = (((authcounts === null) && pairp(tail(tail(f)))) ? nth(2n, f) : authcounts);
        return xaModFindPrivmeta(tail(forms), true, npm, nha, nac);
      } else if (al_equal(hn, "__xa_mod_top")) {
        return xaModFindPrivmeta(tail(forms), true, privmap, hasauth, authcounts);
      } else {
        return xaModFindPrivmeta(tail(forms), hasmeta, privmap, hasauth, authcounts);
      }
    } else {
      return xaModFindPrivmeta(tail(forms), hasmeta, privmap, hasauth, authcounts);
    }
  }
}

/** Rejects definitions emitted inside `__xa_mod_top` whose names contain `/` (forged cross-module definitions). */
export function xaModChkMtopInnerDef(inner: unknown): unknown {
  if ((pairp(inner) && symbolp(head(inner)) && pairp(tail(inner)))) {
    const hn = stringDowncase(al_str(head(inner)));
    if ((al_equal(hn, "defun") ||
      al_equal(hn, "defun-local") ||
      al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defmacro"))) {
      const fn0 = xaDefHdrName(nth(1n, inner));
      if ((!(fn0 === null))) {
        return xaModCheckNoSlashSym(fn0, hn);
      } else {
        return true;
      }
    } else if ((al_equal(hn, "struct") ||
      al_equal(hn, "defstruct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type"))) {
      const hinfo = xaParseTypeHdr(nth(1n, inner), (al_equal(hn, "data") ? "Data error" : (al_equal(hn, "type") ? "Type error" : "Struct error")));
      const tname = nth(0n, hinfo);
      if ((stringFind(tname, "/", 0n) >= 0n)) {
        throw new Error(("Module error: identifier cannot contain '/': " + tname));
      } else {
        return true;
      }
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/**
 * Reports whether `nm` is a generated XAO prelude-mangled name `__xam_p<digits>_...`, whose embedded `/` is
 * internal mangling rather than a module qualifier.
 */
export function xaModXamMangledP(nm: unknown): unknown {
  return (
    (al_len(nm) >= 8n)
      ? (
        al_equal(al_sub(nm, 0n, 7n), "__xam_p")
          ? (() => {
            const c = al_at(nm, 7n);
            return (al_bool((c >= 48n)) && al_bool((c <= 57n)));
          })()
          : null
      )
      : null
  );
}

/**
 * Owning module of a definition the enforcement pass walks: the module prefix of a `mod/name` definition, or,
 * for an impl helper the trait lowering generated under the shared global naming contract, the module whose
 * `(impl ...)` wrote it, recorded by Pass B under `__xat_own:<helper>`.
 */
export function xaModOwnOfDef(lowfn: unknown, hassl: unknown, privmap: unknown): unknown {
  if (al_truthy(hassl)) {
    return xaModPrivOfFn(lowfn);
  } else {
    const hit = (al_truthy(xaTrImplHelperP(lowfn)) ? xaAvlGet(("__xat_own:" + lowfn), privmap) : null);
    if ((hit === null)) {
      return null;
    } else {
      return tail(hit);
    }
  }
}

/** Tests whether a name is one of the `__xat_impl_` helpers the trait lowering owns. */
export function xaTrImplHelperP(nm: unknown): unknown {
  return (stringp(nm) && (al_bool((al_len(nm) >= 11n)) && al_equal(al_sub(nm, 0n, 11n), "__xat_impl_")));
}

/**
 * Module that wrote one surface `(trait ...)` or `(impl ...)` block, read from the names module flattening
 * qualified: a trait declares itself under its module, and an impl defines its methods under the module that
 * wrote it, whichever module declared the trait. A top-level declaration is owned by no module.
 */
export function xaModDeclOwn(f: unknown): unknown {
  const hn = stringDowncase(al_str(head(f)));
  if (al_equal(hn, "trait")) {
    const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
    if ((pairp(hdr) && symbolp(head(hdr)))) {
      return xaTrNameMod(stringDowncase(al_str(head(hdr))));
    } else {
      return null;
    }
  } else {
    return xaTrImplOwner(f);
  }
}

/**
 * Post-expansion module security pass stripping `__xa_mod_*` wrappers, enforcing privacy, and verifying
 * authorized `/` defs (`chk-types-p` enables type-annotation privacy checks before type-alias expansion).
 */
export function xaModEnforceLoop(forms: unknown, privmap: unknown, hasauth: unknown, authcounts: unknown, chkTypesP: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "__xa_mod_priv_meta")) {
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, acc);
      } else if (al_equal(hn, "__xa_type_meta")) {
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
      } else if (al_equal(hn, "__xa_mod_top")) {
        const ownmod = nth(1n, f);
        const inner = nth(2n, f);
        const _ns = xaModChkMtopInnerDef(inner);
        const _ok = xaModChkPrivLoopEx([inner], privmap, ownmod, chkTypesP);
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(inner, acc));
      } else if ((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-"))) {
        const fn0 = (pairp(tail(f)) ? xaDefHdrName(nth(1n, f)) : null);
        if (((!(fn0 === null)) && pairp(tail(tail(f))))) {
          const lowfn = stringDowncase(al_str(fn0));
          const isXamp = xaModXamMangledP(lowfn);
          const hassl = (al_bool((!al_truthy(isXamp))) && al_bool((stringFind(lowfn, "/", 0n) >= 0n)));
          const cr = (
            (al_truthy(hassl) && al_truthy(hasauth))
              ? xaModAcConsume(("fn:" + lowfn), authcounts)
              : cons(true, authcounts)
          );
          const _auth = (
            (head(cr) === null)
              ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + al_str(fn0))); })()
              : true
          );
          const ownmod = xaModOwnOfDef(lowfn, hassl, privmap);
          const _ok = xaModChkDefunPrivInEx(f, privmap, ownmod, chkTypesP);
          const nf = (
            ((al_equal(hn, "defun") || al_equal(hn, "def")) && (!(xaModPrivHit(lowfn, privmap) === null)))
              ? cons(sym("defun-local"), tail(f))
              : f
          );
          return xaModEnforceLoop(tail(forms), privmap, hasauth, tail(cr), chkTypesP, cons(nf, acc));
        } else {
          const _ok = xaModChkPrivLoopEx([f], privmap, null, chkTypesP);
          return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
        }
      } else if (al_equal(hn, "defmacro")) {
        if ((pairp(tail(f)) && symbolp(nth(1n, f)))) {
          const lowfn = stringDowncase(al_str(nth(1n, f)));
          const isXamp = xaModXamMangledP(lowfn);
          const hassl = (al_bool((!al_truthy(isXamp))) && al_bool((stringFind(lowfn, "/", 0n) >= 0n)));
          const cr = (
            (al_truthy(hassl) && al_truthy(hasauth))
              ? xaModAcConsume(("mac:" + lowfn), authcounts)
              : cons(true, authcounts)
          );
          const _auth = (
            (head(cr) === null)
              ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + al_str(nth(1n, f)))); })()
              : true
          );
          const ownmod = (al_truthy(hassl) ? xaModPrivOfFn(lowfn) : null);
          const _ok = xaModChkPrivLoopEx(tail(tail(tail(f))), privmap, ownmod, chkTypesP);
          return xaModEnforceLoop(tail(forms), privmap, hasauth, tail(cr), chkTypesP, cons(f, acc));
        } else {
          const _ok = xaModChkPrivLoopEx([f], privmap, null, chkTypesP);
          return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
        }
      } else if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        if (pairp(tail(f))) {
          const hinfo = xaParseTypeHdr(nth(1n, f), (al_equal(hn, "data") ? "Data error" : (al_equal(hn, "type") ? "Type error" : "Struct error")));
          const tname = nth(0n, hinfo);
          const hassl = al_bool((stringFind(tname, "/", 0n) >= 0n));
          const cr = (
            (al_truthy(hassl) && al_truthy(hasauth))
              ? xaModAcConsume(("typ:" + tname), authcounts)
              : cons(true, authcounts)
          );
          const _auth = (
            (head(cr) === null)
              ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + tname)); })()
              : true
          );
          const ownmod = (al_truthy(hassl) ? xaModPrivOfFn(tname) : null);
          const _ok = xaModChkPrivLoopEx(tail(tail(f)), privmap, ownmod, chkTypesP);
          return xaModEnforceLoop(tail(forms), privmap, hasauth, tail(cr), chkTypesP, cons(f, acc));
        } else {
          const _ok = xaModChkPrivLoopEx([f], privmap, null, chkTypesP);
          return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
        }
      } else if (al_equal(hn, "export")) {
        const _ok = xaModChkExportPriv(tail(f), privmap);
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
      } else if ((al_equal(hn, "trait") || al_equal(hn, "impl"))) {
        const _ok = xaModChkPrivLoopEx([f], privmap, xaModDeclOwn(f), chkTypesP);
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
      } else if ((al_equal(hn, "__xa_struct_meta") || al_equal(hn, "__xa_data_meta"))) {
        if ((al_truthy(hasauth) && pairp(tail(f)) && stringp(nth(1n, f)))) {
          const tname = nth(1n, f);
          if ((stringFind(tname, "/", 0n) >= 0n)) {
            const cr = xaModAcConsume(("typ:" + tname), authcounts);
            const _auth = (
              (head(cr) === null)
                ? (() => { throw new Error(("Module error: identifier cannot contain '/': " + tname)); })()
                : true
            );
            const ehit = xaAvlGet(("exp:" + tname), tail(cr));
            const ac2 = ((ehit === null) ? tail(cr) : xaModAcIncList(tail(ehit), tail(cr)));
            return xaModEnforceLoop(tail(forms), privmap, hasauth, ac2, chkTypesP, cons(f, acc));
          } else {
            return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
          }
        } else {
          return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
        }
      } else {
        const _ok = xaModChkPrivLoopEx([f], privmap, null, chkTypesP);
        return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
      }
    } else {
      const _ok = xaModChkPrivLoopEx([f], privmap, null, chkTypesP);
      return xaModEnforceLoop(tail(forms), privmap, hasauth, authcounts, chkTypesP, cons(f, acc));
    }
  }
}

/** Entry point running post-expansion module privacy and authorization enforcement with explicit `chk-types-p`. */
export function xaModEnforcePrivsOpts(forms: unknown, chkTypesP: unknown): unknown {
  const mr = xaModFindPrivmeta(forms, null, null, null, null);
  if ((nth(0n, mr) === null)) {
    return forms;
  } else {
    return xaModEnforceLoop(forms, nth(1n, mr), nth(2n, mr), nth(3n, mr), chkTypesP, null);
  }
}

/** Non-stripping pre-pass checking module privacy and `authcounts` before alias expansion or between macro waves. */
export function xaModChkPrivsPre(forms: unknown): unknown {
  const mr = xaModFindPrivmeta(forms, null, null, null, null);
  if ((nth(0n, mr) === null)) {
    return true;
  } else {
    const _ok = xaModEnforceLoop(forms, nth(1n, mr), nth(2n, mr), nth(3n, mr), true, null);
    return true;
  }
}

/** Entry point running post-expansion module privacy and authorization enforcement whenever module metadata is present. */
export function xaModEnforcePrivs(forms: unknown): unknown {
  return xaModEnforcePrivsOpts(forms, true);
}

/** Extracts the function name symbol from either a plain symbol or a generic `(name tp1 ...)` header. */
export function xaDefHdrName(hdr: unknown): unknown {
  if (symbolp(hdr)) {
    return hdr;
  } else if ((pairp(hdr) && symbolp(head(hdr)))) {
    return head(hdr);
  } else {
    return null;
  }
}

/** Fast-path scan checking whether top-level forms or XIF metas contain any `(type ...)` alias definitions. */
export function xaTaHasAliasP(forms: unknown, ifm: unknown): unknown {
  if (pairp(forms)) {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "type"))) {
      return true;
    } else {
      return xaTaHasAliasP(tail(forms), ifm);
    }
  } else if (pairp(ifm)) {
    const m = head(ifm);
    if ((pairp(m) && symbolp(head(m)) && al_equal(stringDowncase(al_str(head(m))), "__xa_type_meta"))) {
      return true;
    } else {
      return xaTaHasAliasP(null, tail(ifm));
    }
  } else {
    return null;
  }
}

/** Collects lowercased `struct`/`defstruct`/`data` and XIF meta type names with arities to detect alias collisions. */
export function xaTaCollectSdLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), (al_equal(hn, "data") ? "Data error" : "Struct error"));
        return xaTaCollectSdLoop(tail(forms), xaAvlPut(nth(0n, hinfo), nth(1n, hinfo), acc));
      } else if ((al_equal(hn, "__xa_struct_meta") || al_equal(hn, "__xa_data_meta"))) {
        const nt = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
        return xaTaCollectSdLoop(tail(forms), xaAvlPut(nth(1n, f), nt, acc));
      } else {
        return xaTaCollectSdLoop(tail(forms), acc);
      }
    } else {
      return xaTaCollectSdLoop(tail(forms), acc);
    }
  }
}

/**
 * Validates that a `__xa_type_meta` type-parameter list is a proper list of distinct non-reserved strings.
 * An `!e` entry is an EFFECT parameter and is accepted under the same rules a `(type (Handler !e) ...)`
 * header parses, so a cross-unit effect-parameterized alias survives XIF/XAO interface validation.
 */
export function xaTaValidTparamsP(tps: unknown, seen: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else if ((pairp(tps) === null)) {
    return null;
  } else {
    const p = head(tps);
    if ((stringp(p) === null)) {
      return null;
    } else {
      const low = stringDowncase(p);
      if ((al_equal(al_len(p), 0n) || (stringFind(p, "/", 0n) >= 0n))) {
        return null;
      } else if (al_equal(al_at(p, 0n), 33n)) {
        const en = ((al_len(low) > 1n) ? al_sub(low, 1n, al_len(low)) : "");
        if ((al_equal(al_len(en), 0n) ||
          al_equal(en, "pure") ||
          al_truthy(xaCapNameValidP(en)) ||
          al_truthy(xaTypeFbipBaseP(en)) ||
          (!(xaSbHasP(low, seen) === null)))) {
          return null;
        } else {
          return xaTaValidTparamsP(tail(tps), xaAvlPut(low, true, seen));
        }
      } else if (al_truthy(xaPrimTypeNameP(low))) {
        return null;
      } else if ((!(xaSbHasP(low, seen) === null))) {
        return null;
      } else {
        return xaTaValidTparamsP(tail(tps), xaAvlPut(low, true, seen));
      }
    }
  }
}

/** Validates the shape and invariants of an `(__xa_type_meta name arity tparams target)` XIF record. */
export function xaTaValidMetaP(m: unknown): unknown {
  return (
    pairp(m)
      ? (
        al_truthy(xaProperListP(m))
          ? (
            al_equal(xaListLen(m), 5n)
              ? (
                symbolp(head(m))
                  ? (
                    al_equal(stringDowncase(al_str(head(m))), "__xa_type_meta")
                      ? (() => {
                        const nm = nth(1n, m);
                        const ar = nth(2n, m);
                        const tps = nth(3n, m);
                        return (
                          stringp(nm)
                            ? (
                              (al_len(nm) > 0n)
                                ? (
                                  (!(al_equal(al_at(nm, 0n), 33n)))
                                    ? (
                                      (xaBuiltinTypeNameP(stringDowncase(nm)) === null)
                                        ? (
                                          numberp(ar)
                                            ? (
                                              al_truthy(xaFixnumFits(ar))
                                                ? (
                                                  (ar >= 0n)
                                                    ? (al_truthy(xaTaValidTparamsP(tps, null)) ? al_equal(xaListLen(tps), ar) : null)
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
}

/**
 * Seeds the type-alias table from sibling-module `(__xa_type_meta name arity tparams target)` XIF records,
 * rejecting malformed records, builtin hijacks, and struct/data collisions.
 */
export function xaTaSeedMetas(ifm: unknown, sdmap: unknown, tamap: unknown): unknown {
  if ((ifm === null)) {
    return tamap;
  } else {
    const m = head(ifm);
    if ((pairp(m) && symbolp(head(m)) && al_equal(stringDowncase(al_str(head(m))), "__xa_type_meta"))) {
      if ((xaTaValidMetaP(m) === null)) {
        throw new Error("Type error: malformed __xa_type_meta record");
      } else {
        const nm = stringDowncase(nth(1n, m));
        const ent = [nth(2n, m), nth(3n, m), nth(4n, m)];
        const prev = xaAvlGet(nm, tamap);
        if ((!(xaSbHasP(nm, sdmap) === null))) {
          throw new Error(("Type error: type alias " + (nm + " conflicts with struct/data definition")));
        } else if (((!(prev === null)) && (!(al_equal(tail(prev), ent))))) {
          throw new Error(("Type error: duplicate type alias " + nm));
        } else {
          return xaTaSeedMetas(tail(ifm), sdmap, xaAvlPut(nm, ent, tamap));
        }
      }
    } else {
      return xaTaSeedMetas(tail(ifm), sdmap, tamap);
    }
  }
}

/** Collects and validates top-level `(type hdr target)` definitions, rejecting builtins, duplicates, and struct/data collisions. */
export function xaTaCollectAliases(forms: unknown, sdmap: unknown, tamap: unknown, order: unknown): unknown {
  if ((forms === null)) {
    return cons(tamap, reverse(order));
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "type"))) {
      if (((xaProperListP(f) === null) || (!(al_equal(xaListLen(f), 3n))))) {
        throw new Error("Type error: expected (type Name Target)");
      } else {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tname = nth(0n, hinfo);
        const ar = nth(1n, hinfo);
        const tps = nth(2n, hinfo);
        const tgt = nth(2n, f);
        const _effok = xaValidateTdeclEffs([tgt], xaHdrEffparamsOnly(tps, null));
        if ((al_equal(al_len(tname), 0n) || al_equal(al_at(tname, 0n), 33n))) {
          throw new Error(("Type error: invalid type alias name " + tname));
        } else if (al_truthy(xaBuiltinTypeNameP(tname))) {
          throw new Error(("Type error: cannot redefine builtin type " + tname));
        } else if ((!(xaSbHasP(tname, tamap) === null))) {
          throw new Error(("Type error: duplicate type alias " + tname));
        } else if ((!(xaSbHasP(tname, sdmap) === null))) {
          throw new Error(("Type error: type alias " + (tname + " conflicts with struct/data definition")));
        } else {
          return xaTaCollectAliases(tail(forms), sdmap, xaAvlPut(tname, [ar, tps, tgt], tamap), cons(tname, order));
        }
      }
    } else {
      return xaTaCollectAliases(tail(forms), sdmap, tamap, order);
    }
  }
}

/** Builds an identity substitution map for enclosing generic type parameters so they shadow top-level type aliases. */
export function xaTaTpsetSubmap(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    return xaTaTpsetSubmap(tail(tps), xaAvlPut(head(tps), stringToSymbol(head(tps)), acc));
  }
}

/** Zips formal type-alias parameters with already-expanded argument types into a fresh capture-avoiding substitution map. */
export function xaTaBindSubmap(tps: unknown, vals: unknown, acc: unknown): unknown {
  if (((tps === null) || (vals === null))) {
    return acc;
  } else {
    return xaTaBindSubmap(tail(tps), tail(vals), xaAvlPut(head(tps), head(vals), acc));
  }
}

/**
 * Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
 * instantiation bound to it, or the token unchanged when the alias does not parameterize it.
 */
export function xaTaSubEffTok(x: unknown, submap: unknown): unknown {
  if ((symbolp(x) === null)) {
    return x;
  } else {
    const hit = xaAvlGet(stringDowncase(al_str(x)), submap);
    if ((hit === null)) {
      return x;
    } else {
      return tail(hit);
    }
  }
}

/**
 * Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
 * argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
 */
export function xaTaSubEffList(xs: unknown, submap: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    const v = xaTaSubEffTok(head(xs), submap);
    if ((v === null)) {
      return xaTaSubEffList(tail(xs), submap, acc);
    } else if ((symbolp(v) && al_equal(stringDowncase(al_str(v)), "!pure"))) {
      return xaTaSubEffList(tail(xs), submap, acc);
    } else if ((pairp(v) && al_truthy(xaProperListP(v)))) {
      return xaTaSubEffList(tail(xs), submap, xaRevPrepend(v, acc));
    } else {
      return xaTaSubEffList(tail(xs), submap, cons(v, acc));
    }
  }
}

/**
 * Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
 * alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
 * and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
 * which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
 */
export function xaTaSubEff(eff: unknown, submap: unknown): unknown {
  if ((submap === null)) {
    return eff;
  } else {
    const r = (symbolp(eff) ? xaTaSubEffTok(eff, submap) : ((pairp(eff) && al_truthy(xaProperListP(eff))) ? (() => {
      const l = xaTaSubEffList(eff, submap, null);
      if ((l === null)) {
        return sym("!pure");
      } else {
        return l;
      }
    })() : eff));
    if (al_truthy(xaFnEffSyntaxP(r))) {
      return r;
    } else {
      throw new Error("Type error: a type alias effect parameter needs an effect argument");
    }
  }
}

/**
 * Explicit-stack type-alias expander enforcing arity, capture-avoiding substitution (wrapping bare 0-arity
 * struct/data names inside alias bodies as `(struct Name)`), cycle detection, and a work bound: `steps0` starts at
 * minus the budget and every visited node (plus every alias application) counts one step until it passes 0.
 */
export function xaTaExpEval(texpr: unknown, submap: unknown, vis: unknown, sdmap: unknown, tamap: unknown, kstk: unknown, steps0: unknown): unknown {
  const steps = (steps0 + 1n);
  return xaTaExpEvalAt(texpr, submap, vis, sdmap, tamap, kstk, steps);
}

/** Dispatch body of `xa-ta-exp-eval` for one node once its visit has been charged to `steps`. */
export function xaTaExpEvalAt(texpr: unknown, submap: unknown, vis: unknown, sdmap: unknown, tamap: unknown, kstk: unknown, steps: unknown): unknown {
  if ((steps > 0n)) {
    throw new Error("Type error: type alias expansion limit exceeded");
  } else if (symbolp(texpr)) {
    const low = stringDowncase(al_str(texpr));
    const shit = xaAvlGet(low, submap);
    if ((!(shit === null))) {
      return xaTaExpCont(tail(shit), sdmap, tamap, kstk, steps);
    } else {
      const ent = xaSbGetVal(low, tamap);
      if ((ent === null)) {
        const arity = (al_truthy(vis) ? xaSbGetVal(low, sdmap) : null);
        if (al_equal(arity, 0n)) {
          return xaTaExpCont([sym("struct"), texpr], sdmap, tamap, kstk, steps);
        } else {
          return xaTaExpCont(texpr, sdmap, tamap, kstk, steps);
        }
      } else {
        const ar = head(ent);
        const tgt = nth(2n, ent);
        if ((ar > 0n)) {
          throw new Error(("Type error: Type alias " + (low + (" expects " + (al_str(ar) + (al_equal(ar, 1n) ? " type argument, got 0" : " type arguments, got 0"))))));
        } else if ((!(xaSbHasP(low, vis) === null))) {
          throw new Error(("Type error: cyclic type alias " + low));
        } else {
          return xaTaExpEval(tgt, null, xaAvlPut(low, true, vis), sdmap, tamap, kstk, (steps + 1n));
        }
      }
    }
  } else if ((pairp(texpr) && al_truthy(xaProperListP(texpr)) && symbolp(head(texpr)))) {
    const hd = head(texpr);
    const hs = stringDowncase(al_str(hd));
    const args = tail(texpr);
    if (al_equal(hs, "struct")) {
      return xaTaExpCont(texpr, sdmap, tamap, kstk, steps);
    } else if (al_equal(hs, "fn")) {
      const alen = xaListLen(args);
      if (((al_equal(alen, 2n) || al_equal(alen, 3n)) && al_truthy(xaProperListP(head(args))))) {
        const fps = head(args);
        const fret = nth(1n, args);
        const haseff = al_equal(alen, 3n);
        const feff = (al_equal(alen, 3n) ? xaTaSubEff(nth(2n, args), submap) : null);
        if ((fps === null)) {
          return xaTaExpEval(fret, submap, vis, sdmap, tamap, cons([2n, hd, null, haseff, feff], kstk), steps);
        } else {
          return xaTaExpEval(head(fps), submap, vis, sdmap, tamap, cons([1n, hd, null, tail(fps), fret, submap, vis, haseff, feff], kstk), steps);
        }
      } else {
        return xaTaExpCont(texpr, sdmap, tamap, kstk, steps);
      }
    } else {
      const ent = xaSbGetVal(hs, tamap);
      if (al_truthy(ent)) {
        const ar = head(ent);
        const tps = nth(1n, ent);
        const tgt = nth(2n, ent);
        const got = xaListLen(args);
        if ((!(al_equal(ar, got)))) {
          throw new Error(("Type error: Type alias " + (hs + (" expects " + (al_str(ar) + ((al_equal(ar, 1n) ? " type argument, got " : " type arguments, got ") + al_str(got)))))));
        } else if ((!(xaSbHasP(hs, vis) === null))) {
          throw new Error(("Type error: cyclic type alias " + hs));
        } else if ((args === null)) {
          return xaTaExpEval(tgt, null, xaAvlPut(hs, true, vis), sdmap, tamap, kstk, (steps + 1n));
        } else {
          return xaTaExpEval(head(args), submap, vis, sdmap, tamap, cons([3n, hs, tps, tgt, null, tail(args), submap, vis], kstk), (steps + 1n));
        }
      } else if ((args === null)) {
        return xaTaExpCont(texpr, sdmap, tamap, kstk, steps);
      } else {
        return xaTaExpEval(head(args), submap, vis, sdmap, tamap, cons([0n, hd, null, tail(args), submap, vis], kstk), steps);
      }
    }
  } else {
    return xaTaExpCont(texpr, sdmap, tamap, kstk, steps);
  }
}

/**
 * Continuation machine for `xa-ta-exp-eval` rebuilding expanded type constructors, `fn` signatures, and alias instantiations
 * (a bottom `(4)` frame returns `(value . steps)` so callers can charge the work to a shared budget).
 */
export function xaTaExpCont(val: unknown, sdmap: unknown, tamap: unknown, kstk: unknown, steps: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaTaExpCont(cons(nth(1n, fr), reverse(ndone)), sdmap, tamap, rem, steps);
      } else {
        return xaTaExpEval(head(todo), nth(4n, fr), nth(5n, fr), sdmap, tamap, cons([0n, nth(1n, fr), ndone, tail(todo), nth(4n, fr), nth(5n, fr)], rem), steps);
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaTaExpEval(nth(4n, fr), nth(5n, fr), nth(6n, fr), sdmap, tamap, cons([2n, nth(1n, fr), reverse(ndone), nth(7n, fr), nth(8n, fr)], rem), steps);
      } else {
        return xaTaExpEval(head(todo), nth(5n, fr), nth(6n, fr), sdmap, tamap, cons(
          [
            1n,
            nth(1n, fr),
            ndone,
            tail(todo),
            nth(4n, fr),
            nth(5n, fr),
            nth(6n, fr),
            nth(7n, fr),
            nth(8n, fr)
          ],
          rem
        ), steps);
      }
    } else if (al_equal(kind, 2n)) {
      if (al_truthy(nth(3n, fr))) {
        return xaTaExpCont([nth(1n, fr), nth(2n, fr), val, nth(4n, fr)], sdmap, tamap, rem, steps);
      } else {
        return xaTaExpCont([nth(1n, fr), nth(2n, fr), val], sdmap, tamap, rem, steps);
      }
    } else if (al_equal(kind, 4n)) {
      return cons(val, steps);
    } else {
      const ndone = cons(val, nth(4n, fr));
      const todo = nth(5n, fr);
      if ((todo === null)) {
        const sub1 = xaTaBindSubmap(nth(2n, fr), reverse(ndone), null);
        return xaTaExpEval(nth(3n, fr), sub1, xaAvlPut(nth(1n, fr), true, nth(7n, fr)), sdmap, tamap, rem, (steps + 1n));
      } else {
        return xaTaExpEval(head(todo), nth(6n, fr), nth(7n, fr), sdmap, tamap, cons([3n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(todo), nth(6n, fr), nth(7n, fr)], rem), steps);
      }
    }
  }
}

/** Per-expansion type size/work cap (`tlim`): 2048 nodes in the Tier-1 sandbox (`nodelim` > 0), 100000 otherwise. */
export function xaTaTypeLim(nodelim: unknown): unknown {
  if ((nodelim > 0n)) {
    return 2048n;
  } else {
    return 100000n;
  }
}

/** Total budget for eagerly expanding every declared alias (used or not): the sandbox node limit, else 1000000. */
export function xaTaTotalLim(nodelim: unknown): unknown {
  if ((nodelim > 0n)) {
    return nodelim;
  } else {
    return 1000000n;
  }
}

/**
 * Rejects an expanded type whose tree size (shared alias arguments counted once per occurrence) exceeds `lim`
 * nodes, so every later tree walk over it stays bounded; returns the node count otherwise.
 */
export function xaTaChkSize(etgt: unknown, lim: unknown): unknown {
  const n = (pairp(etgt) ? xaMacCountNodesLim([etgt], 0n, lim) : 1n);
  if ((n > lim)) {
    throw new Error("Type error: type alias expansion exceeds the type size budget");
  } else {
    return n;
  }
}

/**
 * Expands all type aliases inside a single surface type expression under active type-parameter shadowing `submap`,
 * bounding both the expansion work and the expanded tree size by `tlim`.
 */
export function xaTaRwType(texpr: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown): unknown {
  const et = xaTaExpEval(texpr, submap, null, sdmap, tamap, null, (0n - tlim));
  const _n = xaTaChkSize(et, tlim);
  return et;
}

/** Validates a fully expanded type-alias target expression against declared types and the alias's own `tpset`. */
export function xaTaCheckTarget(etgt: unknown, declstbl: unknown, tpset: unknown): unknown {
  const _v = xaNormTypeValidateLoop([cons(etgt, null)], declstbl, null, tpset, null);
  if (symbolp(etgt)) {
    const s = stringDowncase(al_str(etgt));
    if (((al_len(s) > 0n) && al_equal(al_at(s, 0n), 33n))) {
      return true;
    } else if (al_truthy(xaPrimTypeNameInP(s, declstbl, null))) {
      if ((al_equal(s, "values") ||
        al_equal(s, "struct") ||
        al_equal(s, "data") ||
        al_equal(s, "type") ||
        al_equal(s, "module") ||
        al_equal(s, "import") ||
        al_equal(s, "t") ||
        al_equal(s, "nil") ||
        al_equal(s, "_") ||
        al_equal(s, "?") ||
        al_equal(s, "tuple"))) {
        throw new Error(("Type error: invalid type alias target " + s));
      } else {
        return true;
      }
    } else if (((!(tpset === null)) && (!(xaSbHasP(s, tpset) === null)))) {
      return true;
    } else if ((!(xaLookupTdeclInfo(s, declstbl, null) === null))) {
      return true;
    } else {
      throw new Error(("Type error: unknown type " + s));
    }
  } else if (pairp(etgt)) {
    return true;
  } else {
    throw new Error(("Type error: invalid type alias target " + al_str(etgt)));
  }
}

/**
 * Eagerly expands every declared alias body to catch unused cycles/arity/unknown-type errors and builds `__xa_type_meta`
 * records. Expansion work plus expanded size of all aliases share one `budget` (each also capped by `tlim`), so even
 * unused declarations (`(type (D1 a) (D0 (D0 a)))` chains) fail fast before any tree walk over their targets.
 */
export function xaTaValidateAll(order: unknown, sdmap: unknown, declstbl: unknown, tamap: unknown, strict: unknown, tlim: unknown, budget: unknown, acc: unknown): unknown {
  if ((order === null)) {
    return reverse(acc);
  } else {
    const nm = head(order);
    const ent = xaSbGetVal(nm, tamap);
    const ar = nth(0n, ent);
    const tps = nth(1n, ent);
    const tgt = nth(2n, ent);
    const tpset = xaStrListToAvl(tps, null);
    const sub0 = xaTaTpsetSubmap(tps, null);
    const vis0 = xaAvlPut(nm, true, null);
    const cap = ((budget < tlim) ? budget : tlim);
    const r = xaTaExpEval(tgt, sub0, vis0, sdmap, tamap, [[4n]], (0n - cap));
    const etgt = head(r);
    const used = (cap + tail(r));
    const rest = (budget - used);
    const n = xaTaChkSize(etgt, ((rest < tlim) ? rest : tlim));
    const _chk = (al_truthy(strict) ? xaTaCheckTarget(etgt, declstbl, tpset) : true);
    return xaTaValidateAll(tail(order), sdmap, declstbl, tamap, strict, tlim, (rest - n), cons([sym("__xa_type_meta"), nm, ar, tps, etgt], acc));
  }
}

/** Explicit-stack helper expanding alias types inside a list of expressions. */
export function xaTaRwExprList(xs: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaTaRwExprCont(null, submap, sdmap, tamap, tlim, kstk);
  } else {
    return xaTaRwExprEval(head(xs), submap, sdmap, tamap, tlim, cons([0n, null, tail(xs)], kstk));
  }
}

/** Explicit-stack helper expanding alias types inside `case`/`match`/`recv-match` clause bodies while keeping keys/patterns intact. */
export function xaTaRwExprClauses(cls: unknown, isrecv: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaTaRwExprCont(null, submap, sdmap, tamap, tlim, kstk);
  } else {
    const cl0 = head(cls);
    if ((pairp(cl0) === null)) {
      return xaTaRwExprClauses(tail(cls), isrecv, submap, sdmap, tamap, tlim, kstk);
    } else if ((al_truthy(isrecv) &&
      pairp(head(cl0)) &&
      symbolp(head(head(cl0))) &&
      al_equal(stringDowncase(al_str(head(head(cl0)))), ":after") &&
      pairp(tail(head(cl0))))) {
      return xaTaRwExprEval(nth(1n, head(cl0)), submap, sdmap, tamap, tlim, cons([5n, null, tail(cls), tail(cl0), isrecv], kstk));
    } else {
      return xaTaRwExprList(tail(cl0), submap, sdmap, tamap, tlim, cons([4n, null, tail(cls), head(cl0), isrecv], kstk));
    }
  }
}

/**
 * Rewrites a single `let`/`let*`/`par-let` binding LHS to expand any type alias in `((x T) init)`; a malformed typed
 * binder keeps its extra elements or dotted tail so `xa-mac-rw-bnd-type-in` still rejects it.
 */
export function xaTaRwBndLhs(b: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown): unknown {
  if ((pairp(b) && pairp(head(b)) && pairp(tail(head(b))))) {
    return cons(
      head(head(b)),
      cons(xaTaRwType(nth(1n, head(b)), submap, sdmap, tamap, tlim), tail(tail(head(b))))
    );
  } else if (pairp(b)) {
    return head(b);
  } else {
    return b;
  }
}

/**
 * Tests whether a binding list holds only proper untyped `(name init)` pairs, which `xa-ta-rw-expr-eval` rebuilds
 * unchanged (a typed `((x T) init)` binder or any other shape may be rewritten or rejected).
 */
export function xaTaRwBndsPlainP(bnds: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    return null;
  } else {
    const b = head(bnds);
    if ((pairp(b) &&
      pairp(tail(b)) &&
      (tail(tail(b)) === null) &&
      (!(pairp(head(b)) && pairp(tail(head(b))))))) {
      return xaTaRwBndsPlainP(tail(bnds));
    } else {
      return null;
    }
  }
}

/**
 * Compound-expression step of `xa-rw-need-loop` mode 1, dispatching on the head exactly as `xa-ta-rw-expr-eval` does
 * (symbols are interned case-folded); every form that can carry a type (typed binders, `lambda`, `mv-let`, `bind`,
 * `recv-match`) counts as needing the rewrite.
 */
export function xaTaRwNeedExpr(x: unknown, kind: unknown, rest: unknown, stk: unknown): unknown {
  const hd = head(x);
  const args = tail(x);
  if ((symbolp(hd) === null)) {
    return xaRwNeedLoop(0n, x, xaRwNeedPush(kind, rest, stk), 1n);
  } else {
    switch (hd) {
      case sym("quote"):
      case sym("quasiquote"):
      {
        return xaRwNeedLoop(kind, rest, stk, 1n);
      }
      case sym("let"):
      case sym("let*"):
      {
        return xaTaRwNeedLet(args, kind, rest, stk);
      }
      case sym("par-let"):
      {
        if ((pairp(args) && al_truthy(xaModBndsPairListP(head(args))))) {
          return xaTaRwNeedLet(args, kind, rest, stk);
        } else {
          return xaRwNeedLoop(0n, args, xaRwNeedPush(kind, rest, stk), 1n);
        }
      }
      case sym("lambda"):
      case sym("mv-let"):
      case sym("bind"):
      {
        if (pairp(args)) {
          return true;
        } else {
          return xaRwNeedLoop(kind, rest, stk, 1n);
        }
      }
      case sym("cond"):
      {
        if ((args === null)) {
          return xaRwNeedLoop(kind, rest, stk, 1n);
        } else {
          return xaRwNeedLoop(2n, args, xaRwNeedPush(kind, rest, stk), 1n);
        }
      }
      case sym("case"):
      case sym("match"):
      {
        if (pairp(args)) {
          return xaRwNeedLoop(4n, args, xaRwNeedPush(kind, rest, stk), 1n);
        } else {
          return xaRwNeedLoop(kind, rest, stk, 1n);
        }
      }
      case sym("recv-match"):
      {
        return true;
      }
      default:
      {
        const hn = al_str(hd);
        if (al_equal(hn, "__xa_vec_lit")) {
          return xaRwNeedLoop(kind, rest, stk, 1n);
        } else if (al_equal(hn, "__xa_setq")) {
          if (pairp(args)) {
            return xaRwNeedLoop(0n, tail(args), xaRwNeedPush(kind, rest, stk), 1n);
          } else {
            return xaRwNeedLoop(kind, rest, stk, 1n);
          }
        } else {
          return xaRwNeedLoop(0n, args, xaRwNeedPush(kind, rest, stk), 1n);
        }
      }
    }
  }
}

/**
 * `let`/`let*`/`par-let` step of `xa-ta-rw-need-expr`: plain bindings are scanned (initializers, then the body),
 * anything else needs the rewrite.
 */
export function xaTaRwNeedLet(args: unknown, kind: unknown, rest: unknown, stk: unknown): unknown {
  if ((pairp(args) && al_truthy(xaTaRwBndsPlainP(head(args))))) {
    return xaRwNeedLoop(1n, head(args), xaRwNeedPush(0n, tail(args), xaRwNeedPush(kind, rest, stk)), 1n);
  } else {
    return true;
  }
}

/** Explicit-stack expression walker expanding type aliases in typed `let`/`let*`/`par-let` bindings across function bodies. */
export function xaTaRwExprEval(expr: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, kstk: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaTaRwExprList(expr, submap, sdmap, tamap, tlim, kstk);
    } else {
      const hn = stringDowncase(al_str(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "quasiquote"))) {
        return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
      } else if ((al_equal(hn, "let") ||
        al_equal(hn, "let*") ||
        (al_equal(hn, "par-let") && pairp(args) && al_truthy(xaModBndsPairListP(head(args)))))) {
        const bnds = head(args);
        const body = tail(args);
        if ((bnds === null)) {
          return xaTaRwExprList(body, submap, sdmap, tamap, tlim, cons([1n, [hd, null]], kstk));
        } else {
          const b0 = head(bnds);
          const nlhs = xaTaRwBndLhs(b0, submap, sdmap, tamap, tlim);
          return xaTaRwExprEval(nth(1n, b0), submap, sdmap, tamap, tlim, cons([2n, hd, null, tail(bnds), body, nlhs], kstk));
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(args)) {
          const lh = xaParseLambdaHdr(args);
          const nps = xaTaRwParams(nth(0n, lh), submap, sdmap, tamap, tlim, null);
          const pfx = (
            al_truthy(nth(2n, lh))
              ? [hd, nps, sym("->"), xaTaRwType(nth(3n, lh), submap, sdmap, tamap, tlim)]
              : [hd, nps]
          );
          return xaTaRwExprList(nth(4n, lh), submap, sdmap, tamap, tlim, cons([1n, pfx], kstk));
        } else {
          return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (pairp(args)) {
          const nps = xaTaRwParams(head(args), submap, sdmap, tamap, tlim, null);
          return xaTaRwExprList(tail(args), submap, sdmap, tamap, tlim, cons([1n, [hd, nps]], kstk));
        } else {
          return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
        }
      } else if (al_equal(hn, "__xa_setq")) {
        if (pairp(args)) {
          return xaTaRwExprList(tail(args), submap, sdmap, tamap, tlim, cons([1n, [hd, head(args)]], kstk));
        } else {
          return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
        }
      } else if (al_equal(hn, "cond")) {
        if ((args === null)) {
          return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
        } else {
          return xaTaRwExprList(head(args), submap, sdmap, tamap, tlim, cons([3n, null, tail(args)], cons([1n, [hd]], kstk)));
        }
      } else if ((al_equal(hn, "case") || al_equal(hn, "match"))) {
        if (pairp(args)) {
          return xaTaRwExprEval(head(args), submap, sdmap, tamap, tlim, cons([6n, hd, tail(args)], kstk));
        } else {
          return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk);
        }
      } else if (al_equal(hn, "recv-match")) {
        return xaTaRwExprClauses(args, true, submap, sdmap, tamap, tlim, cons([1n, [hd]], kstk));
      } else {
        return xaTaRwExprList(args, submap, sdmap, tamap, tlim, cons([1n, [hd]], kstk));
      }
    }
  }
}

/** Continuation machine for `xa-ta-rw-expr-eval` reconstructing rewritten expression trees. */
export function xaTaRwExprCont(val: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem);
      } else {
        return xaTaRwExprEval(head(todo), submap, sdmap, tamap, tlim, cons([0n, ndone, tail(todo)], rem));
      }
    } else if (al_equal(kind, 1n)) {
      return xaTaRwExprCont(xaAppendFast(nth(1n, fr), val), submap, sdmap, tamap, tlim, rem);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const ndone = cons([nth(5n, fr), val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaTaRwExprList(body, submap, sdmap, tamap, tlim, cons([1n, [hd, reverse(ndone)]], rem));
      } else {
        const bn = head(btodo);
        const nlhs = xaTaRwBndLhs(bn, submap, sdmap, tamap, tlim);
        return xaTaRwExprEval(nth(1n, bn), submap, sdmap, tamap, tlim, cons([2n, hd, ndone, tail(btodo), body, nlhs], rem));
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem);
      } else {
        return xaTaRwExprList(head(todo), submap, sdmap, tamap, tlim, cons([3n, ndone, tail(todo)], rem));
      }
    } else if (al_equal(kind, 4n)) {
      const ndone = cons(cons(nth(3n, fr), val), nth(1n, fr));
      const todo = nth(2n, fr);
      const isrecv = nth(4n, fr);
      if ((todo === null)) {
        return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem);
      } else {
        const nxt = head(todo);
        if ((al_truthy(isrecv) &&
          pairp(head(nxt)) &&
          symbolp(head(head(nxt))) &&
          al_equal(stringDowncase(al_str(head(head(nxt)))), ":after") &&
          pairp(tail(head(nxt))))) {
          return xaTaRwExprEval(nth(1n, head(nxt)), submap, sdmap, tamap, tlim, cons([5n, ndone, tail(todo), tail(nxt), isrecv], rem));
        } else {
          return xaTaRwExprList(tail(nxt), submap, sdmap, tamap, tlim, cons([4n, ndone, tail(todo), head(nxt), isrecv], rem));
        }
      }
    } else if (al_equal(kind, 5n)) {
      return xaTaRwExprList(nth(3n, fr), submap, sdmap, tamap, tlim, cons([4n, nth(1n, fr), nth(2n, fr), [sym(":after"), val], nth(4n, fr)], rem));
    } else {
      return xaTaRwExprClauses(nth(2n, fr), null, submap, sdmap, tamap, tlim, cons([1n, [nth(1n, fr), val]], rem));
    }
  }
}

/**
 * Expands type aliases across a function's formal parameter types and any inline refinement predicates; any other
 * shape (extra elements, a dotted entry, a bare-symbol or dotted list tail) is kept verbatim for the later checks.
 */
export function xaTaRwParams(ps: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((!pairp(ps))) {
    return xaRevPrepend(acc, ps);
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)))) {
      const nt = xaTaRwType(nth(1n, p), submap, sdmap, tamap, tlim);
      const tl = tail(tail(p));
      return xaTaRwParams(tail(ps), submap, sdmap, tamap, tlim, cons(
        (
          pairp(tl)
            ? cons(head(p), cons(nt, cons(xaTaRwExprEval(head(tl), submap, sdmap, tamap, tlim, null), tail(tl))))
            : cons(head(p), cons(nt, tl))
        ),
        acc
      ));
    } else {
      return xaTaRwParams(tail(ps), submap, sdmap, tamap, tlim, cons(p, acc));
    }
  }
}

/** Expands type aliases in a `->` return annotation, separating `(Type (pred result ...))` refinements from parameterized types. */
export function xaTaRwRet(rawret: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null) &&
    pairp(nth(1n, rawret)))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const resIsTp = (al_bool((!(submap === null))) && al_bool((!(xaSbHasP("result", submap) === null))));
    const mentRes = ((resIsTp === null) ? xaRetMentionsResultP(p0) : null);
    if (symbolp(t0)) {
      const ts = stringDowncase(al_str(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "struct") ||
        al_equal(ts, "?") ||
        al_equal(ts, "tuple"))) {
        return xaTaRwType(rawret, submap, sdmap, tamap, tlim);
      } else if ((!(xaAvlGet(ts, tamap) === null))) {
        const ar = nth(0n, tail(xaAvlGet(ts, tamap)));
        if ((al_equal(ar, 1n) && (mentRes === null))) {
          return xaTaRwType(rawret, submap, sdmap, tamap, tlim);
        } else {
          return [xaTaRwType(t0, submap, sdmap, tamap, tlim), xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, null)];
        }
      } else if ((!(xaAvlGet(ts, sdmap) === null))) {
        const ar = tail(xaAvlGet(ts, sdmap));
        if ((al_equal(ar, 1n) && (mentRes === null))) {
          return xaTaRwType(rawret, submap, sdmap, tamap, tlim);
        } else {
          return [xaTaRwType(t0, submap, sdmap, tamap, tlim), xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, null)];
        }
      } else if ((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "future") ||
        al_equal(ts, "pid"))) {
        if ((al_truthy(mentRes) || al_truthy(xaRetPredHeadCtxP(p0, [sym("ta"), sdmap, tamap])))) {
          return [xaTaRwType(t0, submap, sdmap, tamap, tlim), xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, null)];
        } else {
          return xaTaRwType(rawret, submap, sdmap, tamap, tlim);
        }
      } else {
        return [xaTaRwType(t0, submap, sdmap, tamap, tlim), xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, null)];
      }
    } else {
      return [xaTaRwType(t0, submap, sdmap, tamap, tlim), xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, null)];
    }
  } else {
    return xaTaRwType(rawret, submap, sdmap, tamap, tlim);
  }
}

/**
 * Expands type aliases across `struct`/`defstruct` or ADT variant field type annotations, keeping extra spec elements and
 * an improper tail verbatim so `xa-mac-validate-fields` still rejects them after this pass.
 */
export function xaTaRwStructFields(fields: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else if ((!pairp(fields))) {
    return xaRevPrepend(acc, fields);
  } else {
    const sp = head(fields);
    if ((pairp(sp) && pairp(tail(sp)))) {
      return xaTaRwStructFields(tail(fields), submap, sdmap, tamap, tlim, cons(cons(head(sp), cons(xaTaRwType(nth(1n, sp), submap, sdmap, tamap, tlim), tail(tail(sp)))), acc));
    } else {
      return xaTaRwStructFields(tail(fields), submap, sdmap, tamap, tlim, cons(sp, acc));
    }
  }
}

/** Expands type aliases across all variant field lists of a `data` declaration (an improper variant tail is kept). */
export function xaTaRwDataVars(vars: unknown, submap: unknown, sdmap: unknown, tamap: unknown, tlim: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return reverse(acc);
  } else if ((!pairp(vars))) {
    return xaRevPrepend(acc, vars);
  } else {
    const v = head(vars);
    if (pairp(v)) {
      return xaTaRwDataVars(tail(vars), submap, sdmap, tamap, tlim, cons(cons(head(v), xaTaRwStructFields(tail(v), submap, sdmap, tamap, tlim, null)), acc));
    } else {
      return xaTaRwDataVars(tail(vars), submap, sdmap, tamap, tlim, cons(v, acc));
    }
  }
}

/** Populates a temporary `__typ_decl:` lookup table from struct/data/alias maps for single-field struct parsing. */
export function xaTaPutDecls(ks: unknown, src: unknown, ista: unknown, stbl: unknown): unknown {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    const v = tail(xaAvlGet(k, src));
    const ar = (al_truthy(ista) ? nth(0n, v) : v);
    return xaTaPutDecls(tail(ks), src, ista, xaAvlPut(("__typ_decl:" + k), [true, ar, null], stbl));
  }
}

/** Top-level type-alias expansion driver: strips `(type ...)` forms and expands aliases in all type positions. */
export function xaTaRwTopLoop(forms: unknown, sdmap: unknown, declstbl: unknown, tamap: unknown, tlim: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "type")) {
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, acc);
      } else if ((al_equal(hn, "export") ||
        al_equal(hn, "extern-c") ||
        al_equal(hn, "export-c") ||
        al_equal(hn, "__xa_mod_priv_meta") ||
        al_equal(hn, "__xa_struct_meta") ||
        al_equal(hn, "__xa_data_meta") ||
        al_equal(hn, "__xa_type_meta"))) {
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc));
      } else if (al_equal(hn, "__xa_mod_top")) {
        const ni = xaTaRwExprEval(nth(2n, f), null, sdmap, tamap, tlim, null);
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons([sym("__xa_mod_top"), nth(1n, f), ni], acc));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hdr = nth(1n, f);
        const hinfo = xaParseTypeHdr(hdr, "Struct error");
        const tps = nth(2n, hinfo);
        const tpset = xaStrListToAvl(tps, null);
        const sub0 = xaTaTpsetSubmap(tps, null);
        const fields = xaMacStructFieldsInWith(f, declstbl, tpset);
        const nfields = xaTaRwStructFields(fields, sub0, sdmap, tamap, tlim, null);
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nfields)), acc));
      } else if (al_equal(hn, "data")) {
        const hdr = nth(1n, f);
        const hinfo = xaParseTypeHdr(hdr, "Data error");
        const sub0 = xaTaTpsetSubmap(nth(2n, hinfo), null);
        const nvs = xaTaRwDataVars(tail(tail(f)), sub0, sdmap, tamap, tlim, null);
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nvs)), acc));
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const hdr = nth(1n, f);
        const tps = (pairp(hdr) ? nth(2n, xaParseFnHdr(hdr, "Function error")) : null);
        const sub0 = xaTaTpsetSubmap(tps, null);
        const nps = xaTaRwParams(nth(2n, f), sub0, sdmap, tamap, tlim, null);
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const hasret = nth(0n, sig);
        const nret = (al_truthy(hasret) ? xaTaRwRet(nth(1n, sig), sub0, sdmap, tamap, tlim) : null);
        const hascap = nth(2n, sig);
        const rawcap = nth(3n, sig);
        const body = nth(4n, sig);
        const nbody = (
          al_truthy(xaRwNeedLoop(0n, body, null, 1n))
            ? xaTaRwExprList(body, sub0, sdmap, tamap, tlim, null)
            : body
        );
        const withcap = (al_truthy(hascap) ? cons(rawcap, nbody) : nbody);
        const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, cons(nps, nrest))), acc));
      } else {
        return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(xaTaRwExprEval(f, null, sdmap, tamap, tlim, null), acc));
      }
    } else {
      return xaTaRwTopLoop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc));
    }
  }
}

/** Expands all local and XIF-seeded type aliases across `forms` before struct/data collection and macro expansion. */
export function xaExpandTypeAliasesIf(forms: unknown, ifm: unknown): unknown {
  return xaExpandTypeAliasesLim(forms, ifm, 0n);
}

/** Alias expansion under the size/work budgets selected by `nodelim` (> 0 in the Tier-1 sandbox, 0 for trusted builds). */
export function xaExpandTypeAliasesLim(forms: unknown, ifm: unknown, nodelim: unknown): unknown {
  if ((xaTaHasAliasP(forms, ifm) === null)) {
    return forms;
  } else {
    const sdmap = xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, null));
    const ta0 = xaTaSeedMetas(ifm, sdmap, null);
    const col = xaTaCollectAliases(forms, sdmap, ta0, null);
    const tamap = head(col);
    const order = tail(col);
    const tlim = xaTaTypeLim(nodelim);
    const dst0 = xaTaPutDecls(xaAvlKeysStk([sdmap], null), sdmap, null, null);
    const dst1 = xaTaPutDecls(xaAvlKeysStk([tamap], null), tamap, true, dst0);
    const tmetas = xaTaValidateAll(order, sdmap, dst0, tamap, true, tlim, xaTaTotalLim(nodelim), null);
    return xaAppendFast(tmetas, xaTaRwTopLoop(forms, sdmap, dst1, tamap, tlim, null));
  }
}

/**
 * The unit's own `(type ...)` aliases as validated `__xa_type_meta` records (expanded through sibling metas `ifm`),
 * or nil, without rewriting the forms: sibling signature stubs that name a caller-defined alias expand with them.
 */
export function xaTaOwnMetas(forms: unknown, ifm: unknown): unknown {
  if ((xaTaHasAliasP(forms, null) === null)) {
    return null;
  } else {
    const sdmap = xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, null));
    const col = xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, null), null);
    const tamap = head(col);
    const dst0 = xaTaPutDecls(xaAvlKeysStk([sdmap], null), sdmap, null, null);
    return xaTaValidateAll(tail(col), sdmap, dst0, tamap, null, xaTaTypeLim(0n), xaTaTotalLim(0n), null);
  }
}

/**
 * `xa-ta-xif-expand-if` seeded with sibling XIF metas `ifm` (interface phase 2): foreign aliases and struct/data names
 * take part in expansion and single-field struct parsing, while only the unit's own aliases are returned as metas.
 */
export function xaTaXifExpandIf(forms: unknown, ifm: unknown): unknown {
  if ((xaTaHasAliasP(forms, ifm) === null)) {
    return cons(forms, null);
  } else {
    const sdmap = xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, null));
    const col = xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, null), null);
    const tamap = head(col);
    const order = tail(col);
    const tlim = xaTaTypeLim(0n);
    const dst0 = xaTaPutDecls(xaAvlKeysStk([sdmap], null), sdmap, null, null);
    const dst1 = xaTaPutDecls(xaAvlKeysStk([tamap], null), tamap, true, dst0);
    const tmetas = xaTaValidateAll(order, sdmap, dst0, tamap, null, tlim, xaTaTotalLim(0n), null);
    return cons(xaTaRwTopLoop(forms, sdmap, dst1, tamap, tlim, null), tmetas);
  }
}

/**
 * Collects structs/ADTs, expands all top-level sugar/match/struct forms under an optional node budget, and
 * enforces privacy.
 */
export function xaExpandMacrosBody(forms0: unknown, nodelim: unknown): unknown {
  const _pre = xaModChkPrivsPre(forms0);
  const need = xaTrNeedsP(forms0);
  const pa = (al_truthy(need) ? xaTrPassA(forms0, null) : null);
  const forms = xaExpandTypeAliasesLim((al_truthy(need) ? head(pa) : forms0), null, nodelim);
  const stbl0 = xaMacCollectStructs(forms, null);
  const stbl = ((nodelim > 0n) ? xaAvlPut("__sbx_nodelim", nodelim, stbl0) : stbl0);
  const res0 = xaMacExpandTopLoop(forms, stbl, cons(1n, cons(sym("lazy"), forms)), null);
  const res = (al_truthy(need) ? xaTrPassB(res0, tail(pa)) : res0);
  const _chk = ((nodelim > 0n) ? xaMacSbxChk(res, stbl) : true);
  return xaModEnforcePrivsOpts(res, null);
}

/**
 * Bounded macro-expansion entry point that skips the pass only when `xa-mac-top-needs-p` finds no expandable forms
 * and `xa-tr-needs-p` finds neither trait syntax nor a binder taking the reserved `__xat_` namespace: a unit of
 * plain `defun` / `defun-local` / `extern-c` forms still reaches Pass A's reserved-name check, so it can never
 * define an impl helper or specialization name another unit links against.
 */
export function xaExpandMacrosLim(forms: unknown, nodelim: unknown): unknown {
  if (((xaMacTopNeedsP(forms) === null) && (xaTrNeedsP(forms) === null))) {
    return forms;
  } else {
    return xaExpandMacrosBody(forms, nodelim);
  }
}

/** Unbounded macro-expansion entry point used by whole-program AOT and JIT compilation. */
export function xaExpandMacros(forms: unknown): unknown {
  return xaExpandMacrosLim(forms, 0n);
}

/** Returns the module's AIR quote-label table (metadata slot 22): `vec` data label -> list of `(payload . quote-id)`. */
export function xaCmodXcmqlbls(item: unknown): unknown {
  return al_at(tail(tail(tail(item))), 22n);
}

/** Finds the quote id recorded for the data entry whose payload object is `payload` (identity, not contents). */
export function xaCmodQlblFind(ents: unknown, payload: unknown): unknown {
  if ((ents === null)) {
    return null;
  } else if (al_eq(head(head(ents)), payload)) {
    return tail(head(ents));
  } else {
    return xaCmodQlblFind(tail(ents), payload);
  }
}

/**
 * Quote id already registered for `vec` data label `lbl` with this payload, or nil; matching the payload object too
 * keeps two data namespaces that reuse one label name inside a module apart.
 */
export function xaCmodQuoteLblGet(lbl: unknown, payload: unknown, mod: unknown): unknown {
  const tbl = xaCmodXcmqlbls(mod);
  if ((tbl === null)) {
    return null;
  } else {
    return xaCmodQlblFind(xaSbGetVal(al_str(lbl), tbl), payload);
  }
}

/**
 * Registers normalized datum `qval` of `vec` data label `lbl` once per module, returning `(quote-id . mod)`: inlined
 * copies, the out-of-line copy and other functions' references to the label share one `xq_` object, so `eq` holds.
 */
export function xaCmodAddQuoteLbl(lbl: unknown, payload: unknown, qval: unknown, mod: unknown): unknown {
  const hit = xaCmodQuoteLblGet(lbl, payload, mod);
  if ((!(hit === null))) {
    return cons(hit, mod);
  } else {
    const key = al_str(lbl);
    const pr = xaCmodAddQuote(qval, mod);
    const mod2 = tail(pr);
    const v = tail(tail(tail(mod2)));
    const tbl = al_at(v, 22n);
    return cons(
      head(pr),
      xaCmodWithV(mod2, mapPut(v, 22n, xaSbPut(key, cons(cons(payload, head(pr)), xaSbGetVal(key, tbl)), tbl)))
    );
  }
}

/**
 * Pre-registers the quote of one `vec` data entry (both backends normalize data identically); other kinds and labels
 * already registered leave `mod` unchanged.
 */
export function xaCmodPreregQuote(lbl: unknown, kind: unknown, payload: unknown, mod: unknown): unknown {
  if ((al_equal(kind, "vec") && (xaCmodQuoteLblGet(lbl, payload, mod) === null))) {
    return tail(xaCmodAddQuoteLbl(lbl, payload, xaBeX64NormQval(payload), mod));
  } else {
    return mod;
  }
}

/**
 * `xa-cmod-prereg-quote` for one AIR module data item `(label kind payload)`, run on the parent module before
 * parallel codegen workers fork so every worker resolves the label to the parent's single quote.
 */
export function xaCmodPreregQuoteItem(it: unknown, mod: unknown): unknown {
  return xaCmodPreregQuote(nth(0n, it), al_str(nth(1n, it)), nth(2n, it), mod);
}

/** Pre-registers the `vec` entries among labels `ks` of `data-map` (label -> `(kind payload)`) in list order. */
export function xaCmodPreregQuoteKeys(ks: unknown, dataMap: unknown, mod: unknown): unknown {
  if ((ks === null)) {
    return mod;
  } else {
    const e = dataMap.get(head(ks));
    return xaCmodPreregQuoteKeys(tail(ks), dataMap, (pairp(e) ? xaCmodPreregQuote(head(ks), al_str(nth(0n, e)), nth(1n, e), mod) : mod));
  }
}

/**
 * Data-map form of `xa-cmod-prereg-quote-item` (canonical `map-keys` order) for parallel codegen paths whose caller
 * holds no module data list.
 */
export function xaCmodPreregQuoteDm(dataMap: unknown, mod: unknown): unknown {
  if ((dataMap === null)) {
    return mod;
  } else {
    return xaCmodPreregQuoteKeys(mapKeys(dataMap), dataMap, mod);
  }
}

