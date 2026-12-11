// [Alien pure view (ts) | 30 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when `f` is a well-formed `(newtype Hdr Base [field])` declaration. */
export function xarT21aNewtypeFormP(f: unknown): boolean {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            al_equal(al_str(head(f)), "newtype")
              ? ((xarProperListLen(f) >= 3n) ? xarCoreMTypeHdrP(head(tail(f))) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`). */
export function xarT21aFieldName(f: unknown): string {
  if (((xarProperListLen(f) >= 4n) && symbolp(nth(3n, f)) && (!(nth(3n, f) === null)))) {
    return stringDowncase(al_str(nth(3n, f)));
  } else {
    return "val";
  }
}

/** Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`. */
export function xarT21aUnwrapBase(base: unknown, stbl: unknown, modCtx: unknown): unknown {
  const b1 = (al_truthy(xarT12RefineP(base, stbl, modCtx)) ? xarT12RefineBase(base) : base);
  const isAff = ((symbolp(b1) && (!(b1 === null))) ? (() => {
    const s = al_str(b1);
    return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
  })() : ((pairp(b1) && symbolp(head(b1)) && (!(head(b1) === null))) ? (() => {
    const s = al_str(head(b1));
    return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
  })() : null));
  return [b1, isAff];
}

/** Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys. */
export function xarT21aPrescanNewtype(f: unknown, stbl: unknown, cases: unknown, modPfx: unknown): unknown {
  const [_nsym, nraw, tps] = xarSplitTypeHdr(head(tail(f)));
  const nlow = stringDowncase(nraw);
  const pbase = xarPascalBaseFor(nraw, cases);
  const field = xarT21aFieldName(f);
  const base = nth(2n, f);
  const key = ((modPfx === null) ? nlow : (modPfx + "/" + nlow));
  const mkKey = ((modPfx === null) ? ("make-" + nlow) : (modPfx + "/make-" + nlow));
  const accKey = (key + "-" + field);
  const updKey = (key + "-with-" + field);
  const predKey = (key + "-p");
  const rec = [nraw, tps, base, field];
  const st00 = mapPut(mapPut(mapPut(mapPut(stbl, "__has_newtype", true), ("__type_" + key), true), ("__is_newtype_" + key), rec), ("__pascal_" + key), pbase);
  const st0 = mapPut(mapPut(mapPut(mapPut(mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true), ("__nt_make_" + mkKey), key), ("__nt_acc_" + accKey), key), ("__nt_with_" + updKey), key), ("__nt_pred_" + predKey), key);
  const st1 = ((tps === null) ? st0 : xarAddTparamsMap(tps, mapPut(st0, ("__type_tparams_" + key), tps)));
  const st2 = xarModPutDef(
    xarModPutDef(
      xarModPutDef(
        xarModPutDef(xarModPutDef(st1, modPfx, nlow), modPfx, ("make-" + nlow)),
        modPfx,
        (nlow + "-p")
      ),
      modPfx,
      (nlow + "-" + field)
    ),
    modPfx,
    (nlow + "-with-" + field)
  );
  return st2;
}

/** Register newtype helper names in the compact-mode top-level shadow set so they are never renamed. */
export function xarT21aCompactAddTopfns(f: unknown, acc: unknown): unknown {
  const [_nsym, nraw, _tps] = xarSplitTypeHdr(head(tail(f)));
  if ((al_len(nraw) === 0n)) {
    return acc;
  } else {
    const sn = stringDowncase(nraw);
    const fn = xarT21aFieldName(f);
    return mapPut(mapPut(mapPut(mapPut(acc, ("make-" + sn), true), (sn + "-p"), true), (sn + "-" + fn), true), (sn + "-with-" + fn), true);
  }
}

/** Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`. */
// local
function xarT21aLookupHelperKey(k: string, stbl: unknown): unknown {
  if (stbl.has(("__nt_make_" + k))) {
    const nk = (stbl.get(("__nt_make_" + k)) ?? null);
    return [sym("make"), nk, (stbl.get(("__is_newtype_" + nk)) ?? null)];
  } else if (stbl.has(("__nt_acc_" + k))) {
    const nk = (stbl.get(("__nt_acc_" + k)) ?? null);
    return [sym("acc"), nk, (stbl.get(("__is_newtype_" + nk)) ?? null)];
  } else if (stbl.has(("__nt_with_" + k))) {
    const nk = (stbl.get(("__nt_with_" + k)) ?? null);
    return [sym("with"), nk, (stbl.get(("__is_newtype_" + nk)) ?? null)];
  } else if (stbl.has(("__nt_pred_" + k))) {
    const nk = (stbl.get(("__nt_pred_" + k)) ?? null);
    return [sym("pred"), nk, (stbl.get(("__is_newtype_" + nk)) ?? null)];
  } else {
    return null;
  }
}

/** Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil. */
export function xarT21aResolveCall(hn: string, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!stbl.has("__has_newtype")) || (!stringp(hn)))) {
    return null;
  } else {
    const n = al_len(hn);
    const sl = (
      (al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/"))
        ? -1n
        : xarLastSlashLoop(hn, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(hn, 0n, sl));
      const meml = stringDowncase(al_sub(hn, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      return xarT21aLookupHelperKey((tm + "/" + meml), stbl);
    } else {
      const low = stringDowncase(hn);
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      const h1 = ((cm === null) ? null : xarT21aLookupHelperKey((cm + "/" + low), stbl));
      if ((!(h1 === null))) {
        return h1;
      } else {
        const uq = ((env === null) ? null : xarEnvUnqual(env));
        const tm = ((uq === null) ? null : (uq.get(low) ?? null));
        const h2 = ((tm === null) ? null : xarT21aLookupHelperKey((tm + "/" + low), stbl));
        if ((!(h2 === null))) {
          return h2;
        } else {
          return xarT21aLookupHelperKey(low, stbl);
        }
      }
    }
  }
}

/** True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`). */
export function xarT21aCallP(hn: string, env: unknown, stbl: unknown): boolean {
  return (
    al_bool((!(stbl === null))) &&
    (
      al_bool(stbl.has("__has_newtype")) &&
      (
        al_bool(((xarEnvRmap(env).get(hn) ?? null) === null)) &&
        al_bool((!(xarT21aResolveCall(hn, env, stbl) === null)))
      )
    )
  );
}

/** True when `hn` is an unshadowed Erlang call to a declared newtype helper. */
export function xarT21aErlCallP(hn: string, env: unknown, stbl: unknown): boolean {
  return (
    al_bool((!(stbl === null))) &&
    (
      al_bool(stbl.has("__has_newtype")) &&
      (
        al_bool(((xarErlEnvRmap(env).get(hn) ?? null) === null)) &&
        al_bool((!(xarT21aResolveErlCall(hn, env, stbl) === null)))
      )
    )
  );
}

/** Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil. */
export function xarT21aResolveErlCall(hn: string, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (!stbl.has("__has_newtype")) || (!stringp(hn)))) {
    return null;
  } else {
    const n = al_len(hn);
    const sl = (
      (al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/"))
        ? -1n
        : xarLastSlashLoop(hn, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(hn, 0n, sl));
      const meml = stringDowncase(al_sub(hn, al_wrap((sl + 1n)), n));
      const al = xarErlEnvAliases(env);
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      return xarT21aLookupHelperKey((tm + "/" + meml), stbl);
    } else {
      const low = stringDowncase(hn);
      const cm = xarErlEnvCurmod(env);
      const h1 = ((cm === null) ? null : xarT21aLookupHelperKey((cm + "/" + low), stbl));
      if ((!(h1 === null))) {
        return h1;
      } else {
        const uq = xarErlEnvUnqual(env);
        const tm = ((uq === null) ? null : (uq.get(low) ?? null));
        const h2 = ((tm === null) ? null : xarT21aLookupHelperKey((tm + "/" + low), stbl));
        if ((!(h2 === null))) {
          return h2;
        } else {
          return xarT21aLookupHelperKey(low, stbl);
        }
      }
    }
  }
}

/** Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`. */
// local
function xarT21aBaseKind(base: unknown, tpset: unknown, stbl: unknown, depth: bigint): string {
  if ((depth > 16n)) {
    return sym("heap");
  } else if ((symbolp(base) && (!(base === null)))) {
    const raw = stringDowncase(al_str(base));
    const s = (((al_len(raw) > 1n) && (al_at(raw, 0n) === 33n)) ? al_sub(raw, 1n, al_len(raw)) : raw);
    if (((!(tpset === null)) && tpset.has(s))) {
      return sym("tparam");
    } else if ((al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum"))) {
      return sym("int");
    } else if ((al_equal(s, "bool") || al_equal(s, "boolean"))) {
      return sym("bool");
    } else if ((al_equal(s, "f64") ||
      al_equal(s, "float") ||
      al_equal(s, "f32") ||
      al_equal(s, "num") ||
      al_equal(s, "number"))) {
      return sym("float");
    } else if ((al_equal(s, "str") || al_equal(s, "string") || al_equal(s, "sym") || al_equal(s, "symbol"))) {
      return sym("str");
    } else if (((!(stbl === null)) && stbl.has(("__is_newtype_" + s)))) {
      const nr = (stbl.get(("__is_newtype_" + s)) ?? null);
      return xarT21aBaseKind(al_at(nr, 2n), new Map(), stbl, al_wrap((depth + 1n)));
    } else if (((!(stbl === null)) && stbl.has(("__type_target_" + s)))) {
      return xarT21aBaseKind((stbl.get(("__type_target_" + s)) ?? null), new Map(), stbl, al_wrap((depth + 1n)));
    } else {
      return sym("heap");
    }
  } else if ((pairp(base) && symbolp(head(base)) && (!(head(base) === null)))) {
    const raw = stringDowncase(al_str(head(base)));
    const s = (((al_len(raw) > 1n) && (al_at(raw, 0n) === 33n)) ? al_sub(raw, 1n, al_len(raw)) : raw);
    if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      return sym("fn");
    } else if (((!(stbl === null)) && stbl.has(("__is_newtype_" + s)))) {
      const nr = (stbl.get(("__is_newtype_" + s)) ?? null);
      return xarT21aBaseKind(al_at(nr, 2n), new Map(), stbl, al_wrap((depth + 1n)));
    } else {
      return sym("heap");
    }
  } else {
    return sym("heap");
  }
}

/** True when `tvlow` occurs as a free type symbol inside `expr`. */
// local
function xarT21aSymOccursP(tvlow: string, expr: unknown): boolean {
  if ((symbolp(expr) && (!(expr === null)))) {
    return al_equal(stringDowncase(al_str(expr)), tvlow);
  } else if (pairp(expr)) {
    return al_or(xarT21aSymOccursP(tvlow, head(expr)), () => xarT21aSymOccursP(tvlow, tail(expr)));
  } else {
    return null;
  }
}

/** Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots). */
// local
function xarT21aPhantomTvars(vtps: unknown, tvars: unknown, base: unknown, acc: unknown): unknown {
  if (((vtps === null) || (tvars === null))) {
    return reverse(acc);
  } else {
    return xarT21aPhantomTvars(tail(vtps), tail(tvars), base, (al_truthy(xarT21aSymOccursP(stringDowncase(head(vtps)), base)) ? acc : cons(head(tvars), acc)));
  }
}

/** Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`. */
// local
function xarT21aRustDeriveLine(baseClean: unknown, isAffine: boolean, tpset: unknown, stbl: unknown): string {
  const bk = xarT21aBaseKind(baseClean, tpset, stbl, 0n);
  if (al_eq(bk, sym("fn"))) {
    return "";
  } else if (al_truthy(isAffine)) {
    return "#[derive(Debug)]\n";
  } else if ((al_eq(bk, sym("int")) || al_eq(bk, sym("bool")))) {
    return "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n";
  } else if (al_eq(bk, sym("float"))) {
    return "#[derive(Clone, Copy, Debug, PartialEq)]\n";
  } else if (al_eq(bk, sym("str"))) {
    return "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n";
  } else {
    return "#[derive(Clone, Debug, PartialEq)]\n";
  }
}

/** Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none. */
// local
function xarT21aRustPhantomField(ptvs: unknown): string {
  if ((ptvs === null)) {
    return "";
  } else if ((tail(ptvs) === null)) {
    return (", pub std::marker::PhantomData<" + head(ptvs) + ">");
  } else {
    return (", pub std::marker::PhantomData<(" + stringJoin(ptvs, ", ") + ")>");
  }
}

/** True when a declared newtype has any phantom value type parameters (for Rust constructor calls). */
// local
function xarT21aHasPhantomP(ntRec: unknown, stbl: unknown, modCtx: unknown): boolean {
  const vtps = xarValueTparams(al_at(ntRec, 1n));
  if ((vtps === null)) {
    return null;
  } else {
    const [bclean, _aff] = xarT21aUnwrapBase(al_at(ntRec, 2n), stbl, modCtx);
    return al_bool((!(xarT21aPhantomTvars(vtps, vtps, bclean, null) === null)));
  }
}

/** Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust. */
export function xarT21aRenderPjtrDecl(form: unknown, env: unknown, stbl: unknown, lang: unknown): string {
  const [_nsym, nraw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const [bclean, isAff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(nraw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang);
  const rhs0 = xarRenderTypeIn(bclean, lang, kw, env, stblTp);
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  if (al_equal(lang, "py")) {
    const pyRhs = (al_eq(xarT21aBaseKind(bclean, tpset, stbl, 0n), sym("tparam")) ? "Any" : rhs0);
    return (cname + " = NewType(\"" + cname + "\", " + pyRhs + ")\n\n");
  } else if (al_equal(lang, "js")) {
    const tmpl = ((tvars === null) ? "" : ("@template " + stringJoin(tvars, ", ") + " "));
    return ("/** " + tmpl + "@typedef {" + xarSanitizeComment(rhs0, true) + "} " + xarSanitizeComment(cname, true) + " */\n\n");
  } else if (al_equal(lang, "ts")) {
    return ("export type " + cname + tgen + " = " + rhs0 + " & { readonly __brand: \"" + cname + "\" };\n\n");
  } else {
    const drv = xarT21aRustDeriveLine(bclean, isAff, tpset, stbl);
    const ptvs = xarT21aPhantomTvars(xarValueTparams(tparams), tvars, bclean, null);
    const ph = xarT21aRustPhantomField(ptvs);
    return ("#[repr(transparent)]\n" + drv + "pub struct " + cname + tgen + "(pub " + rhs0 + ph + ");\n\n");
  }
}

/** Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor). */
export function xarT21aRenderGoDecl(form: unknown, env: unknown, stbl: unknown): string {
  const [_nsym, nraw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const [bclean, _aff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarEnvKw(env);
  const cname = xarGoLookupPascal(nraw, env, stbl, kw);
  const fraw = xarT21aFieldName(form);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams);
  const rhs = xarStripBlkCmts(xarGoRenderTypeTp(bclean, kw, env, stblTp, tpset));
  if ((tvars === null)) {
    return ("type " + cname + " " + rhs + "\n\n");
  } else {
    const fnm = xarPascalIdent(fraw, kw);
    const tdecl = ("[" + stringJoin(
      xarMapList(
        tvars,
        ((tv) => {
          return (tv + " any");
        })
      ),
      ", "
    ) + "]");
    const targs = ("[" + stringJoin(tvars, ", ") + "]");
    const mkName = xarGoSanitizeIdent(("make-" + nraw), kw);
    return ("type " + cname + tdecl + " struct{ " + fnm + " " + rhs + " }\n\n" + "func " + mkName + tdecl + "(v " + rhs + ") " + cname + targs + " {\n" + "\treturn " + cname + targs + "{" + fnm + ": v}\n}\n\n");
  }
}

/** Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`). */
export function xarT21aRenderCppDecl(form: unknown, env: unknown, stbl: unknown): string {
  const [_nsym, nraw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const [bclean, _aff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const cname = xarCppDeclPascal(nraw, cm, stbl, kw);
  const fraw = xarT21aFieldName(form);
  const fnm = xarCppSanitizeIdent(fraw, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams);
  const rhs = xarStripBlkCmts(xarCppRenderTypeTp(bclean, kw, env, stblTp, tpset));
  const tdecl = (
    (tvars === null)
      ? ""
      : ("template <" + stringJoin(
        xarMapList(
          tvars,
          ((tv) => {
            return ("typename " + tv);
          })
        ),
        ", "
      ) + ">\n")
  );
  const eqOp = (
    al_eq(xarT21aBaseKind(bclean, tpset, stbl, 0n), sym("fn"))
      ? ""
      : (" bool operator==(const " + cname + "&) const = default;")
  );
  return (tdecl + "struct " + cname + " { " + rhs + " " + fnm + ";" + eqOp + " };\n\n");
}

/** Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats). */
export function xarT21aRenderSwDecl(form: unknown, lvl: bigint, env: unknown, stbl: unknown): string {
  const [_nsym, nraw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const [bclean, _aff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarEnvKw(env);
  const pad = xarSwIndent(lvl);
  const cname = xarSwLookupPascal(nraw, env, stbl, kw);
  const fraw = xarT21aFieldName(form);
  const fnm = xarSwSanitizeIdent(fraw, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams);
  const rhs = xarStripBlkCmts(xarSwRenderTypeTp(bclean, kw, env, stblTp, tpset));
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  const bk = xarT21aBaseKind(bclean, tpset, stbl, 0n);
  const proto = ((al_eq(bk, sym("fn")) || al_eq(bk, sym("tparam"))) ? "" : (al_eq(bk, sym("float")) ? ": Equatable" : ": Hashable"));
  return (pad + "struct " + cname + tgen + proto + " { var " + fnm + ": " + rhs + " }\n\n");
}

/** Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2. */
// local
function xarT21aKtFieldIdent(fraw: string, kw: unknown): string {
  if ((al_equal(fraw, "val") || kw.has(fraw))) {
    return ("`" + fraw + "`");
  } else {
    return xarKtSanitizeIdent(fraw, kw);
  }
}

/** Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`). */
export function xarT21aRenderKtDecl(form: unknown, lvl: bigint, env: unknown, stbl: unknown): string {
  const [_nsym, nraw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const [bclean, _aff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarEnvKw(env);
  const pad = xarKtIndent(lvl);
  const cname = xarKtLookupPascal(nraw, env, stbl, kw);
  const fraw = xarT21aFieldName(form);
  const fnm = xarT21aKtFieldIdent(fraw, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams);
  const rhs = xarStripBlkCmts(xarKtRenderTypeTp(bclean, kw, env, stblTp, tpset));
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  return (pad + "@JvmInline value class " + cname + tgen + "(val " + fnm + ": " + rhs + ")\n\n");
}

/** Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`). */
export function xarT21aRenderErlDecl(form: unknown, env: unknown, stbl: unknown, doc: unknown, annotate: unknown, posKey: unknown): string {
  const [_nsym, nraw, tparams0] = xarSplitTypeHdr(head(tail(form)));
  const [tparams, _evs] = xarPartitionTparams(tparams0);
  const [bclean, _aff] = xarT21aUnwrapBase(nth(2n, form), stbl, xarEnvToModCtx(env));
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tatom = xarErlFlatFnName(nraw, cm, kw, stbl);
  const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
  const stblTp = xarStblWithHdrParams(stbl, tpset, tparams0);
  const tvars = xarErlAliasTparamsVars(tparams, bclean, null);
  const rhs = xarErlRenderType(bclean, env, stblTp, tpset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const spos = ((stbl === null) ? null : (stbl.get("__erl_safe_pos") ?? null));
  const pfx = (((!(spos === null)) && spos.has(posKey)) ? "-opaque " : "%% -opaque ");
  return (ann + doc + pfx + tatom + "(" + stringJoin(tvars, ", ") + ") :: " + rhs + ".\n\n");
}

/** Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`. */
// local
function xarT21aPjtrPred(v: string, baseClean: unknown, tpset: unknown, stbl: unknown, lang: string): string {
  const bk = xarT21aBaseKind(baseClean, tpset, stbl, 0n);
  if (al_equal(lang, "py")) {
    if (al_eq(bk, sym("int"))) {
      return ("(isinstance(" + v + ", int) and not isinstance(" + v + ", bool))");
    } else if (al_eq(bk, sym("float"))) {
      return ("isinstance(" + v + ", float)");
    } else if (al_eq(bk, sym("bool"))) {
      return ("isinstance(" + v + ", bool)");
    } else if (al_eq(bk, sym("str"))) {
      return ("isinstance(" + v + ", str)");
    } else if (al_eq(bk, sym("tparam"))) {
      return "True";
    } else {
      return "True";
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    if (al_eq(bk, sym("int"))) {
      return ("(typeof " + v + " === \"bigint\")");
    } else if (al_eq(bk, sym("float"))) {
      return ("(typeof " + v + " === \"number\")");
    } else if (al_eq(bk, sym("bool"))) {
      return ("(typeof " + v + " === \"boolean\")");
    } else if (al_eq(bk, sym("str"))) {
      return ("(typeof " + v + " === \"string\")");
    } else {
      return "true";
    }
  } else {
    return "true";
  }
}

/** Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust. */
export function xarT21aPjtrCall(hn: string, args: unknown, env: unknown, stbl: unknown, lang: string): string {
  const hit = xarT21aResolveCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const nkey = al_at(hit, 1n);
  const rec = al_at(hit, 2n);
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(nkey, env, stbl, kw, lang);
  const tparams = al_at(rec, 1n);
  const tpset = xarTparamStrsToSet(xarValueTparams(tparams), new Map());
  const vals = xarRenderExprList(args, env, stbl, lang, null);
  const a0 = (pairp(vals) ? head(vals) : "");
  const a1 = ((pairp(vals) && pairp(tail(vals))) ? head(tail(vals)) : a0);
  const [bclean, _aff] = xarT21aUnwrapBase(al_at(rec, 2n), stbl, xarEnvToModCtx(env));
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("with")))) {
    const v = (al_eq(kind, sym("make")) ? a0 : a1);
    if (al_equal(lang, "py")) {
      return (cname + "(" + v + ")");
    } else if (al_equal(lang, "js")) {
      return v;
    } else if (al_equal(lang, "ts")) {
      const vtps = xarValueTparams(tparams);
      const targs = (
        (vtps === null)
          ? ""
          : ("<" + stringJoin(
            xarMapList(
              vtps,
              ((_t) => {
                return "any";
              })
            ),
            ", "
          ) + ">")
      );
      return ("(" + v + " as " + cname + targs + ")");
    } else {
      if (al_truthy(xarT21aHasPhantomP(rec, stbl, xarEnvToModCtx(env)))) {
        return (cname + "(" + v + ", std::marker::PhantomData)");
      } else {
        return (cname + "(" + v + ")");
      }
    }
  } else if (al_eq(kind, sym("acc"))) {
    if ((al_equal(lang, "py") || al_equal(lang, "js"))) {
      return a0;
    } else if (al_equal(lang, "ts")) {
      const bstr = (
        al_eq(xarT21aBaseKind(bclean, tpset, stbl, 0n), sym("tparam"))
          ? "any"
          : xarRenderTypeIn(bclean, "ts", kw, env, stbl)
      );
      return ("(" + a0 + " as " + bstr + ")");
    } else {
      return (xarWrapRecv(a0) + ".0");
    }
  } else {
    return xarT21aPjtrPred(a0, bclean, tpset, stbl, lang);
  }
}

/** Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic). */
export function xarT21aGoCall(hn: string, args: unknown, env: unknown, stbl: unknown): string {
  const hit = xarT21aResolveCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const nkey = al_at(hit, 1n);
  const rec = al_at(hit, 2n);
  const kw = xarEnvKw(env);
  const cname = xarGoLookupPascal(nkey, env, stbl, kw);
  const vtps = xarValueTparams(al_at(rec, 1n));
  const isGen = al_bool((!(vtps === null)));
  const fnm = xarPascalIdent(al_at(rec, 3n), kw);
  const vals = xarGoRenderExprList(args, env, stbl, null);
  const a0 = (pairp(vals) ? head(vals) : "");
  const a1 = ((pairp(vals) && pairp(tail(vals))) ? head(tail(vals)) : a0);
  const [bclean, _aff] = xarT21aUnwrapBase(al_at(rec, 2n), stbl, xarEnvToModCtx(env));
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("with")))) {
    const rawA = (al_eq(kind, sym("make")) ? (pairp(args) ? head(args) : null) : ((pairp(args) && pairp(tail(args))) ? head(tail(args)) : null));
    const v0 = (al_eq(kind, sym("make")) ? a0 : a1);
    const v = ((al_truthy(isGen) && numberp(rawA)) ? ("int64(" + v0 + ")") : v0);
    if (al_truthy(isGen)) {
      return (xarGoSanitizeIdent(("make-" + al_at(rec, 0n)), kw) + "(" + v + ")");
    } else {
      return (cname + "(" + v + ")");
    }
  } else if (al_eq(kind, sym("acc"))) {
    if (al_truthy(isGen)) {
      return (xarGoWrapRecv(a0) + "." + fnm);
    } else {
      const bstr = xarStripBlkCmts(xarGoRenderType(bclean, kw, env, stbl));
      return (bstr + "(" + a0 + ")");
    }
  } else {
    return "true";
  }
}

/** Render a newtype helper call in C++20 (`UserId{x}` / `u.val`). */
export function xarT21aCppCall(hn: string, args: unknown, env: unknown, stbl: unknown): string {
  const hit = xarT21aResolveCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const nkey = al_at(hit, 1n);
  const rec = al_at(hit, 2n);
  const kw = xarEnvKw(env);
  const cname = xarCppLookupPascal(nkey, env, stbl, kw);
  const fnm = xarCppSanitizeIdent(al_at(rec, 3n), kw);
  const vals = xarCppRenderExprList(args, env, stbl, null);
  const a0 = (pairp(vals) ? head(vals) : "");
  const a1 = ((pairp(vals) && pairp(tail(vals))) ? head(tail(vals)) : a0);
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("with")))) {
    const v = (al_eq(kind, sym("make")) ? a0 : a1);
    const hasPh = xarT21aHasPhantomP(rec, stbl, xarEnvToModCtx(env));
    const targs = (
      al_truthy(hasPh)
        ? ("<" + stringJoin(
          xarMapList(
            xarValueTparams(al_at(rec, 1n)),
            ((_t) => {
              return "AlVal";
            })
          ),
          ", "
        ) + ">")
        : ""
    );
    return (cname + targs + "{" + v + "}");
  } else if (al_eq(kind, sym("acc"))) {
    return (xarCppWrapRecv(a0) + "." + fnm);
  } else {
    return "true";
  }
}

/** Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`). */
export function xarT21aSwCall(hn: string, args: unknown, env: unknown, stbl: unknown): string {
  const hit = xarT21aResolveCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const nkey = al_at(hit, 1n);
  const rec = al_at(hit, 2n);
  const kw = xarEnvKw(env);
  const cname = xarSwLookupPascal(nkey, env, stbl, kw);
  const fnm = xarSwSanitizeIdent(al_at(rec, 3n), kw);
  const vals = xarSwRenderExprList(args, env, stbl, null);
  const a0 = (pairp(vals) ? head(vals) : "");
  const a1 = ((pairp(vals) && pairp(tail(vals))) ? head(tail(vals)) : a0);
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("with")))) {
    const v = (al_eq(kind, sym("make")) ? a0 : a1);
    return (cname + "(" + fnm + ": " + v + ")");
  } else if (al_eq(kind, sym("acc"))) {
    return (xarSwWrapRecv(a0) + "." + fnm);
  } else {
    return "true";
  }
}

/** Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``). */
export function xarT21aKtCall(hn: string, args: unknown, env: unknown, stbl: unknown): string {
  const hit = xarT21aResolveCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const nkey = al_at(hit, 1n);
  const rec = al_at(hit, 2n);
  const kw = xarEnvKw(env);
  const cname = xarKtLookupPascal(nkey, env, stbl, kw);
  const fnm = xarT21aKtFieldIdent(al_at(rec, 3n), kw);
  const vals = xarKtRenderExprList(args, env, stbl, null);
  const a0 = (pairp(vals) ? head(vals) : "");
  const a1 = ((pairp(vals) && pairp(tail(vals))) ? head(tail(vals)) : a0);
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("with")))) {
    const v = (al_eq(kind, sym("make")) ? a0 : a1);
    return (cname + "(" + v + ")");
  } else if (al_eq(kind, sym("acc"))) {
    return (xarKtWrapRecv(a0) + "." + fnm);
  } else {
    return "true";
  }
}

/** Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard). */
export function xarT21aErlCall(hn: string, args: unknown, env: unknown, stbl: unknown): unknown {
  const hit = xarT21aResolveErlCall(hn, env, stbl);
  const kind = al_at(hit, 0n);
  const rec = al_at(hit, 2n);
  const tpset = xarTparamStrsToSet(xarValueTparams(al_at(rec, 1n)), new Map());
  const [avals, u1] = xarErlExprList(args, env, stbl, null);
  const a0 = (pairp(avals) ? head(avals) : "nil");
  const a1 = ((pairp(avals) && pairp(tail(avals))) ? head(tail(avals)) : "nil");
  const [bclean, _aff] = xarT21aUnwrapBase(al_at(rec, 2n), stbl, xarEnvToModCtx(env));
  if ((al_eq(kind, sym("make")) || al_eq(kind, sym("acc")))) {
    return [a0, u1];
  } else if (al_eq(kind, sym("with"))) {
    return [a1, u1];
  } else {
    const bk = xarT21aBaseKind(bclean, tpset, stbl, 0n);
    return [(al_eq(bk, sym("int")) ? ("is_integer(" + a0 + ")") : (al_eq(bk, sym("float")) ? ("is_float(" + a0 + ")") : (al_eq(bk, sym("bool")) ? ("is_boolean(" + a0 + ")") : (al_eq(bk, sym("str")) ? ("is_list(" + a0 + ")") : "true")))), u1];
  }
}

