// [Alien pure view (ts) | 31 fns, 0 structs | 0 effectful]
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

/** True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`. */
export function xarT21BorHeadP(s: string): boolean {
  return (
    stringp(s) &&
    (
      al_bool((al_len(s) > 1n)) &&
      (
        al_bool((al_at(s, 0n) === 38n)) &&
        (al_bool((!(al_equal(s, "&rest")))) && al_bool((!(al_equal(s, "&open")))))
      )
    )
  );
}

/** True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...). */
export function xarT21BorTypeP(ty: unknown): boolean {
  if ((symbolp(ty) && (!(ty === null)))) {
    return xarT21BorHeadP(stringDowncase(al_str(ty)));
  } else if ((pairp(ty) && symbolp(head(ty)) && (!(head(ty) === null)))) {
    return xarT21BorHeadP(stringDowncase(al_str(head(ty))));
  } else {
    return null;
  }
}

/** Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`). */
export function xarT21BorBaseHead(ty: unknown): string {
  const s = stringDowncase(al_str((pairp(ty) ? head(ty) : ty)));
  if (al_truthy(xarT21BorHeadP(s))) {
    return al_sub(s, 1n, al_len(s));
  } else {
    return s;
  }
}

/** Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`). */
export function xarT21BorErase(ty: unknown): unknown {
  if ((symbolp(ty) && (!(ty === null)) && al_truthy(xarT21BorHeadP(stringDowncase(al_str(ty)))))) {
    const s = al_str(ty);
    return stringToSymbol(al_sub(s, 1n, al_len(s)));
  } else if ((pairp(ty) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    al_truthy(xarT21BorHeadP(stringDowncase(al_str(head(ty))))))) {
    const s = al_str(head(ty));
    return cons(stringToSymbol(al_sub(s, 1n, al_len(s))), tail(ty));
  } else {
    return ty;
  }
}

/** Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present. */
// local
function xarT21PySized(base: string, vlen: bigint, slen: string): string {
  if ((al_len(slen) > 0n)) {
    return xarT12SymLenStr(base, "", "", slen, "py", true);
  } else if ((vlen >= 0n)) {
    return ("Annotated[" + base + ", " + al_str(vlen) + "]");
  } else {
    return base;
  }
}

/** Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype). */
// local
function xarT21BorViewPy(ety: unknown, head_2: string, kw: unknown, env: unknown, stbl: unknown): string {
  const stblSub = xarStblRustDyn(stbl, "py");
  if (al_equal(head_2, "vec")) {
    if (pairp(ety)) {
      const args = xarStripEffTypeArgs(tail(ety), "vec", stbl, xarEnvToModCtx(env));
      const elem = (pairp(args) ? xarRenderTypeIn(head(args), "py", kw, env, stblSub) : "Any");
      const vlen = xarVecTailLen(args);
      const slen = xarT12LenIdent(xarT12VecTailLenSym(args, stbl, xarEffTpset(null, stbl)), kw);
      return xarT21PySized(("Sequence[" + elem + "]"), vlen, slen);
    } else {
      return "Sequence[Any]";
    }
  } else if (al_equal(head_2, "map")) {
    if (pairp(ety)) {
      const args = xarStripEffTypeArgs(tail(ety), "map", stbl, xarEnvToModCtx(env));
      const kt = (pairp(args) ? xarRenderTypeIn(head(args), "py", kw, env, stblSub) : "Any");
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarRenderTypeIn(head(tail(args)), "py", kw, env, stblSub)
          : "Any"
      );
      return ("Mapping[" + kt + ", " + vt + "]");
    } else {
      return "Mapping[Any, Any]";
    }
  } else if ((al_equal(head_2, "i64-vec") ||
    al_equal(head_2, "i32-vec") ||
    al_equal(head_2, "u8-vec") ||
    al_equal(head_2, "f64-vec") ||
    al_equal(head_2, "f32-vec"))) {
    const base = (
      (al_equal(head_2, "f64-vec") || al_equal(head_2, "f32-vec"))
        ? "Sequence[float]"
        : "Sequence[int]"
    );
    const args = (pairp(ety) ? tail(ety) : null);
    const vlen = (pairp(ety) ? xarPrimVecLen(args) : -1n);
    const slen = (pairp(ety) ? xarT12LenIdent(xarT12PrimVecLenSym(args, stbl, xarEffTpset(null, stbl)), kw) : "");
    return xarT21PySized(base, vlen, slen);
  } else {
    return xarRenderTypeIn(ety, "py", kw, env, stbl);
  }
}

/** Append an optional length comment to a TypeScript borrowed packed-vector view. */
// local
function xarT21TsSized(base: string, ety: unknown, kw: unknown, stbl: unknown): string {
  if ((!pairp(ety))) {
    return base;
  } else {
    const args = tail(ety);
    const vlen = xarPrimVecLen(args);
    const slen = xarT12LenIdent(xarT12PrimVecLenSym(args, stbl, xarEffTpset(null, stbl)), kw);
    if ((al_len(slen) > 0n)) {
      return xarT12SymLenStr(base, "", "", slen, "ts", true);
    } else if ((vlen >= 0n)) {
      return (base + xarLenCmt(vlen));
    } else {
      return base;
    }
  }
}

/** Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`). */
// local
function xarT21BorViewTs(ety: unknown, head_2: string, kw: unknown, env: unknown, stbl: unknown): string {
  if ((al_equal(head_2, "vec") || al_equal(head_2, "map"))) {
    return xarRenderTypeIn(ety, "ts", kw, env, stbl);
  } else if (al_equal(head_2, "i64-vec")) {
    return xarT21TsSized("readonly bigint[]", ety, kw, stbl);
  } else if (al_equal(head_2, "u8-vec")) {
    return xarT21TsSized("Readonly<Uint8Array>", ety, kw, stbl);
  } else if (al_equal(head_2, "i32-vec")) {
    return xarT21TsSized("Readonly<Int32Array>", ety, kw, stbl);
  } else if (al_equal(head_2, "f64-vec")) {
    return xarT21TsSized("Readonly<Float64Array>", ety, kw, stbl);
  } else if (al_equal(head_2, "f32-vec")) {
    return xarT21TsSized("Readonly<Float32Array>", ety, kw, stbl);
  } else if (al_equal(head_2, "record")) {
    const r = xarRenderTypeIn(ety, "ts", kw, env, stbl);
    if (((al_len(r) >= 12n) && al_equal(al_sub(r, 0n, 12n), "ReadonlyMap<"))) {
      return r;
    } else {
      return ("Readonly<" + r + ">");
    }
  } else {
    return ("Readonly<" + xarRenderTypeIn(ety, "ts", kw, env, stbl) + ">");
  }
}

/** Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`). */
// local
function xarT21BorViewRust(ety: unknown, head_2: string, kw: unknown, env: unknown, stbl: unknown): string {
  const stblSub = xarStblRustDyn(stbl, "rust");
  if (al_equal(head_2, "vec")) {
    if (pairp(ety)) {
      const args = xarStripEffTypeArgs(tail(ety), "vec", stbl, xarEnvToModCtx(env));
      const elem = (pairp(args) ? xarRenderTypeIn(head(args), "rust", kw, env, stblSub) : "Val");
      return ("&[" + elem + "]");
    } else {
      return "&[Val]";
    }
  } else if (al_equal(head_2, "i64-vec")) {
    return "&[i64]";
  } else if (al_equal(head_2, "u8-vec")) {
    return "&[u8]";
  } else if (al_equal(head_2, "i32-vec")) {
    return "&[i32]";
  } else if (al_equal(head_2, "f64-vec")) {
    return "&[f64]";
  } else if (al_equal(head_2, "f32-vec")) {
    return "&[f32]";
  } else {
    return ("&" + xarRenderTypeIn(ety, "rust", kw, env, stbl));
  }
}

/** Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`. */
export function xarT21BorView(ty: unknown, lang: string, kw: unknown, env: unknown, stbl: unknown): string {
  if ((!al_truthy(xarT21BorTypeP(ty)))) {
    return xarRenderTypeIn(ty, lang, kw, env, stbl);
  } else {
    const ety = xarT21BorErase(ty);
    const head_2 = xarT21BorBaseHead(ty);
    if (al_equal(lang, "py")) {
      return xarT21BorViewPy(ety, head_2, kw, env, stbl);
    } else if (al_equal(lang, "ts")) {
      return xarT21BorViewTs(ety, head_2, kw, env, stbl);
    } else if (al_equal(lang, "rust")) {
      return xarT21BorViewRust(ety, head_2, kw, env, stbl);
    } else {
      return xarRenderTypeIn(ety, lang, kw, env, stbl);
    }
  }
}

/**
 * Index of the first ` / * ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
 * or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap / * record * />` stay put.
 */
// local
function xarT21CppTopCmt(b: string, i: bigint, depth: bigint): bigint {
  if ((al_wrap((i + 1n)) >= al_len(b))) {
    return -1n;
  } else if (((al_at(b, i) === 47n) && (al_at(b, al_wrap((i + 1n))) === 42n))) {
    if ((depth === 0n)) {
      if (((i > 0n) && (al_at(b, al_wrap((i - 1n))) === 32n))) {
        return al_wrap((i - 1n));
      } else {
        return i;
      }
    } else {
      const e = stringFind(b, "*/", al_wrap((i + 2n)));
      if ((e < 0n)) {
        return -1n;
      } else {
        return xarT21CppTopCmt(b, al_wrap((e + 2n)), depth);
      }
    }
  } else if (((al_at(b, i) === 60n) || (al_at(b, i) === 40n))) {
    return xarT21CppTopCmt(b, al_wrap((i + 1n)), al_wrap((depth + 1n)));
  } else if ((((al_at(b, i) === 62n) && (!((i > 0n) && (al_at(b, al_wrap((i - 1n))) === 45n)))) ||
    (al_at(b, i) === 41n))) {
    return xarT21CppTopCmt(b, al_wrap((i + 1n)), al_wrap((depth - 1n)));
  } else {
    return xarT21CppTopCmt(b, al_wrap((i + 1n)), depth);
  }
}

/** Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`. */
export function xarT21BorViewCpp(ty: unknown, kw: unknown, env: unknown, stbl: unknown): string {
  const b = xarCppRenderType(xarT21BorErase(ty), kw, env, stbl);
  const cpos = xarT21CppTopCmt(b, 0n, 0n);
  if ((cpos >= 0n)) {
    return ("const " + al_sub(b, 0n, cpos) + "&" + al_sub(b, cpos, al_len(b)));
  } else {
    return ("const " + b + "&");
  }
}

/** Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`. */
export function xarT21PyBorImports(body: string): string {
  const hasSeq = xarStrContainsP(body, "Sequence[");
  const hasMap = xarStrContainsP(body, "Mapping[");
  if ((al_truthy(hasSeq) && al_truthy(hasMap))) {
    return "from collections.abc import Mapping, Sequence\n";
  } else if (al_truthy(hasSeq)) {
    return "from collections.abc import Sequence\n";
  } else if (al_truthy(hasMap)) {
    return "from collections.abc import Mapping\n";
  } else {
    return "";
  }
}

/** Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list. */
// local
function xarT21BorParamNotes(params: unknown, pnames: unknown, acc: unknown): unknown {
  if (((!pairp(params)) || (!pairp(pnames)))) {
    return reverse(acc);
  } else if ((symbolp(head(params)) && al_equal(stringDowncase(al_str(head(params))), "&rest"))) {
    return xarT21BorParamNotes(tail(params), pnames, acc);
  } else {
    const [_sym, hasTy, ty, _hp, _pr] = xarSplitTypedParam(head(params));
    return xarT21BorParamNotes(tail(params), tail(pnames), (
      (al_truthy(hasTy) && al_truthy(xarT21BorTypeP(ty)))
        ? cons((head(pnames) + ": " + formatSexp(ty)), acc)
        : acc
    ));
  }
}

/** Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`. */
export function xarT21BorComment(params: unknown, pnames: unknown, pfx: string): string {
  const notes = xarT21BorParamNotes(params, pnames, null);
  if ((notes === null)) {
    return "";
  } else {
    return (pfx + xarSanitizeComment(stringJoin(notes, ", "), null) + "\n");
  }
}

/** Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows. */
// local
function xarT21ParamBorFlags(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return xarT21ParamBorFlags(tail(ps), acc);
  } else {
    const [_sym, hasTy, ty, _hp, _pr] = xarSplitTypedParam(head(ps));
    return xarT21ParamBorFlags(tail(ps), cons((al_truthy(hasTy) ? xarT21BorTypeP(ty) : null), acc));
  }
}

/** True when any entry in boolean list `xs` is non-nil. */
// local
function xarT21AnyTrueP(xs: unknown): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(head(xs))) {
    return true;
  } else {
    return xarT21AnyTrueP(tail(xs));
  }
}

/** Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`. */
export function xarT21PrescanBorfns(forms: unknown, stbl: unknown, modPfx: unknown): unknown {
  if ((!pairp(forms))) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarT21PrescanBorfns(rem, stbl, modPfx);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        return xarT21PrescanBorfns(rem, xarT21PrescanBorfns(tail(tail(f)), stbl, stringDowncase(al_str(head(tail(f))))), modPfx);
      } else if (((flen >= 3n) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        al_truthy(xarFnHdrP(head(tail(f)))) &&
        pairp(head(tail(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const flags = xarT21ParamBorFlags(head(tail(tail(f))), null);
        const low = stringDowncase(fraw);
        const key = ((modPfx === null) ? low : (modPfx + "/" + low));
        return xarT21PrescanBorfns(rem, (al_truthy(xarT21AnyTrueP(flags)) ? mapPut(stbl, ("__borfn_" + key), flags) : stbl), modPfx);
      } else {
        return xarT21PrescanBorfns(rem, stbl, modPfx);
      }
    }
  }
}

/** Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed. */
export function xarT21RustBorSlots(raw: string, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) ||
    (!stringp(raw)) ||
    ((!(env === null)) &&
      al_truthy((() => {
        const u = xarEnvUsed(env);
        return (al_bool((!(u === null))) && al_bool(u.has(("__xar_loc_" + raw))));
      })())))) {
    return null;
  } else {
    const low = stringDowncase(raw);
    const sl = xarLastSlashLoop(low, 0n, al_len(low), -1n);
    if ((sl > 0n)) {
      const pfx = al_sub(low, 0n, sl);
      const mem = al_sub(low, al_wrap((sl + 1n)), al_len(low));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      return al_or(
        (stbl.get(("__borfn_" + tm + "/" + mem)) ?? null),
        () => (stbl.get(("__borfn_" + low)) ?? null)
      );
    } else {
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      const hcm = ((cm === null) ? null : (stbl.get(("__borfn_" + cm + "/" + low)) ?? null));
      if ((!(hcm === null))) {
        return hcm;
      } else {
        const uq = ((env === null) ? null : xarEnvUnqual(env));
        const tm = ((uq === null) ? null : (uq.get(low) ?? null));
        const huq = ((tm === null) ? null : (stbl.get(("__borfn_" + tm + "/" + low)) ?? null));
        if ((!(huq === null))) {
          return huq;
        } else {
          return (stbl.get(("__borfn_" + low)) ?? null);
        }
      }
    }
  }
}

/** Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters. */
// local
function xarT21BorVarsLoop(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return acc;
  } else if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return xarT21BorVarsLoop(tail(ps), acc);
  } else {
    const [sym_2, hasTy, ty, _hp, _pr] = xarSplitTypedParam(head(ps));
    const nm = stringDowncase(al_str(sym_2));
    return xarT21BorVarsLoop(tail(ps), (
      (al_truthy(hasTy) && al_truthy(xarT21BorTypeP(ty)))
        ? mapPut(acc, nm, xarT21BorBaseHead(ty))
        : acc
    ));
  }
}

/** Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map). */
export function xarT21RustBorVars(params: unknown, stbl: unknown): unknown {
  const bm = xarT21BorVarsLoop(params, new Map());
  return mapPut(((stbl === null) ? new Map() : stbl), "__cur_bor_vars", bm);
}

/** Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows). */
// local
function xarT21BorLetLoop(bnds: unknown, outerBm: unknown, acc: unknown): unknown {
  if ((!pairp(bnds))) {
    return acc;
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const nm = stringDowncase(al_str(sym_2));
    const rtag = (
      (symbolp(rhs) && (!(rhs === null)))
        ? (outerBm.get(stringDowncase(al_str(rhs))) ?? null)
        : null
    );
    return xarT21BorLetLoop(tail(bnds), outerBm, (stringp(rtag) ? mapPut(acc, nm, rtag) : mapDel(acc, nm)));
  }
}

/** Update `__cur_bor_vars` sequentially across a Rust `let*` binding list. */
// local
function xarT21BorLetstarLoop(bnds: unknown, bm: unknown): unknown {
  if ((!pairp(bnds))) {
    return bm;
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const nm = stringDowncase(al_str(sym_2));
    const rtag = ((symbolp(rhs) && (!(rhs === null))) ? (bm.get(stringDowncase(al_str(rhs))) ?? null) : null);
    return xarT21BorLetstarLoop(tail(bnds), (stringp(rtag) ? mapPut(bm, nm, rtag) : mapDel(bm, nm)));
  }
}

/** Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes. */
export function xarT21RustBorLetVars(stbl: unknown, bnds: unknown, isStar: boolean): unknown {
  if (((stbl === null) || (!stbl.has("__cur_bor_vars")))) {
    return stbl;
  } else {
    const bm = (stbl.get("__cur_bor_vars") ?? null);
    if (((bm === null) || (al_len(bm) === 0n))) {
      return stbl;
    } else {
      return mapPut(stbl, "__cur_bor_vars", (al_truthy(isStar) ? xarT21BorLetstarLoop(bnds, bm) : xarT21BorLetLoop(bnds, bm, bm)));
    }
  }
}

/** Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`. */
// local
function xarT21BorDelParams(ps: unknown, bm: unknown): unknown {
  if ((!pairp(ps))) {
    return bm;
  } else if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return xarT21BorDelParams(tail(ps), bm);
  } else {
    const [sym_2, _ht, _ty] = xarSplitTypedItem(head(ps));
    return xarT21BorDelParams(tail(ps), mapDel(bm, stringDowncase(al_str(sym_2))));
  }
}

/** Remove shadowed binder names from `__cur_bor_vars` in `stbl`. */
export function xarT21RustBorShadow(stbl: unknown, ps: unknown): unknown {
  if (((stbl === null) || (!stbl.has("__cur_bor_vars")))) {
    return stbl;
  } else {
    const bm = (stbl.get("__cur_bor_vars") ?? null);
    if (((bm === null) || (al_len(bm) === 0n))) {
      return stbl;
    } else {
      return mapPut(stbl, "__cur_bor_vars", xarT21BorDelParams(ps, bm));
    }
  }
}

/** Collect binder variable symbols from a list of match sub-patterns. */
// local
function xarT21PatBindersList(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return acc;
  } else {
    return xarT21PatBindersList(tail(ps), xarT21PatBinders(head(ps), acc));
  }
}

/** Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`). */
// local
function xarT21PatRecBinders(fs: unknown, acc: unknown): unknown {
  if ((!pairp(fs))) {
    return acc;
  } else {
    const f = head(fs);
    return xarT21PatRecBinders(tail(fs), (al_eq(f, sym("&open")) ? acc : ((symbolp(f) && (al_len(al_str(f)) > 1n) && (al_at(al_str(f), 0n) === 58n)) ? cons(stringToSymbol(al_sub(al_str(f), 1n, al_len(al_str(f)))), acc) : (pairp(f) ? (() => {
      const n = xarProperListLen(f);
      const k = head(f);
      const ks = (symbolp(k) ? al_str(k) : "");
      const opt = (pairp(tail(f)) && al_eq(head(tail(f)), sym(":opt")));
      if (((n === 1n) && (al_len(ks) > 1n) && (al_at(ks, 0n) === 58n))) {
        return cons(stringToSymbol(al_sub(ks, 1n, al_len(ks))), acc);
      } else if ((al_truthy(opt) && pairp(tail(tail(f))))) {
        return xarT21PatBinders(nth(2n, f), acc);
      } else if (((!al_truthy(opt)) && pairp(tail(f)))) {
        return xarT21PatBinders(head(tail(f)), acc);
      } else {
        return acc;
      }
    })() : acc))));
  }
}

/** Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared. */
export function xarT21PatBinders(pat: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const s = al_str(pat);
    if ((al_equal(s, "_") ||
      al_equal(s, "else") ||
      al_equal(s, "nil") ||
      al_equal(s, "t") ||
      ((al_len(s) > 0n) && (al_at(s, 0n) === 58n)))) {
      return acc;
    } else {
      return cons(pat, acc);
    }
  } else if ((pairp(pat) && symbolp(head(pat)))) {
    const hn = stringDowncase(al_str(head(pat)));
    const args = tail(pat);
    if ((al_equal(hn, "quote") || al_equal(hn, "quasiquote"))) {
      return acc;
    } else if (al_equal(hn, ":")) {
      if (pairp(args)) {
        return xarT21PatBinders(head(args), acc);
      } else {
        return acc;
      }
    } else if (al_equal(hn, "record")) {
      return xarT21PatRecBinders(args, acc);
    } else {
      return xarT21PatBindersList(args, acc);
    }
  } else if (pairp(pat)) {
    return xarT21PatBindersList(pat, acc);
  } else {
    return acc;
  }
}

/** True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`). */
export function xarT21RustIsBorVarP(arg: unknown, stbl: unknown): boolean {
  return (
    symbolp(arg)
      ? (
        (!(arg === null))
          ? (
            (!(stbl === null))
              ? (() => {
                const bm = (stbl.get("__cur_bor_vars") ?? null);
                return (al_bool((!(bm === null))) && stringp((bm.get(stringDowncase(al_str(arg))) ?? null)));
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare. */
export function xarT21RustBorCallArgs(rawArgs: unknown, vals: unknown, slots: unknown, stbl: unknown, acc: unknown): unknown {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const raw = (pairp(rawArgs) ? head(rawArgs) : null);
    const v = head(vals);
    const isBor = (pairp(slots) ? head(slots) : null);
    const nv = (
      (al_truthy(isBor) && (!(al_truthy(xarT21RustIsBorVarP(raw, stbl)))))
        ? ("&" + xarWrapRecv(v))
        : v
    );
    return xarT21RustBorCallArgs((pairp(rawArgs) ? tail(rawArgs) : null), tail(vals), (pairp(slots) ? tail(slots) : null), stbl, cons(nv, acc));
  }
}

