// [Alien pure view (ts) | 219 fns, 0 structs | 0 effectful]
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs: any, d: any): any { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Format paired `(name, optional-type)` lists as `<pfx><name>: <ty|dflt><sfx>` joined by `jsep`. */
// local
function xarPjtrMFmtFields(fs: unknown, ts: unknown, dflt: string, pfx: string, sfx: string, jsep: string, acc: XarStrlist): string {
  if ((fs === null)) {
    if ((al_len(jsep) === 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      return stringJoin(reverse(acc), jsep);
    }
  } else {
    const ty = ((head(ts) === null) ? dflt : head(ts));
    return xarPjtrMFmtFields(tail(fs), tail(ts), dflt, pfx, sfx, jsep, cons((pfx + head(fs) + ": " + ty + sfx), acc));
  }
}

/** Emit rendered trait method signatures for Python, JS, TS, or Rust. */
// local
function xarPjtrMTraitMethods(ms: unknown, tyvar: string, env: unknown, stblTp: unknown, lang: string, kw: unknown, acc: XarStrlist): string {
  if ((ms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const d = head(ms);
    const [nm, ps, rt] = xarTraitMethodSig(d, env, stblTp, lang, kw);
    const line = ((al_truthy(xarStrEq2(lang, "py", "rust")) && al_truthy(xarTraitDfltOf(d, stblTp))) ? xarTraitDefaultMethodCode(d, xarTraitDfltOf(d, stblTp), nm, ps, rt, env, stblTp, lang, kw) : (al_equal(lang, "py") ? ("    def " + nm + "(self" + ((al_len(ps) === 0n) ? "" : (", " + ps)) + ")" + ((rt === null) ? "" : (" -> " + rt)) + ": ...\n") : (al_equal(lang, "js") ? (" * @property {(" + ps + ") => " + ((rt === null) ? "any" : rt) + "} " + nm + "\n") : (al_equal(lang, "ts") ? ("  " + nm + "(" + ps + "): " + ((rt === null) ? "unknown" : rt) + ";\n") : (() => {
      const sized = (al_truthy(xarTraitMethodNeedsSizedP(d, tyvar)) ? " where Self: Sized" : "");
      return ("    fn " + nm + "(" + ps + ") -> " + ((rt === null) ? "Val" : rt) + sized + ";\n");
    })()))));
    return xarPjtrMTraitMethods(tail(ms), tyvar, env, stblTp, lang, kw, cons(line, acc));
  }
}

/**
 * Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
 * return expression.
 */
export function xarEmitRetStr(s: unknown, mode: unknown, lvl: unknown, lang: unknown): unknown {
  const pad = xarLangIndent(lang, lvl);
  const s2 = xarIndentCont(s, pad);
  if (al_equal(mode, "void")) {
    if (al_equal(lang, "py")) {
      return (pad + s2 + "\n");
    } else {
      return (pad + s2 + ";\n");
    }
  } else if (al_equal(mode, "result")) {
    if (al_equal(lang, "py")) {
      return (pad + "result = " + s2 + "\n");
    } else {
      return (pad + "let result = " + s2 + ";\n");
    }
  } else if (al_equal(lang, "py")) {
    return (pad + "return " + s2 + "\n");
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (pad + "return " + s2 + ";\n");
  } else {
    return (pad + s2 + "\n");
  }
}

/**
 * Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
 * string in brace languages).
 */
export function xarEmitPass(mode: unknown, lvl: unknown, lang: unknown): unknown {
  const pad = xarLangIndent(lang, lvl);
  if ((!(al_equal(mode, "void")))) {
    return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang);
  } else if (al_equal(lang, "py")) {
    return (pad + "pass\n");
  } else {
    return "";
  }
}

/**
 * Unwrap an Alien function type `(fn (P...) R [eff])` (ignoring `!` or `(struct ...)` wrappers) into
 * `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
 */
export function xarUnwrapFnType(ty: unknown): unknown {
  if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = tail(ty);
    if ((al_equal(hn, "struct") && pairp(args) && (tail(args) === null))) {
      return xarUnwrapFnType(head(args));
    } else if ((al_truthy(xarStrEq2(hn, "fn", "function")) &&
      pairp(args) &&
      al_truthy(xarProperListP(head(args))) &&
      pairp(tail(args)) &&
      ((tail(tail(args)) === null) ||
        ((tail(tail(tail(args))) === null) && al_truthy(xarEffSpecValidP(head(tail(tail(args))))))))) {
      return [true, head(args), head(tail(args))];
    } else {
      return [null, null, null];
    }
  } else {
    return [null, null, null];
  }
}

/** Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`). */
export function xarFmtRustClosureParams(ps: unknown, ptys: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarFmtRustClosureParams(tail(ps), tail(ptys), cons((head(ps) + ": " + head(ptys)), acc));
  }
}

/**
 * Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
 * and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
 */
export function xarRenderRustTypedLambda(params: unknown, rest: unknown, fnPtys: unknown, fnRty: unknown, env: unknown, stbl: unknown): unknown {
  const [_hasRet, _rawRet, body] = xarSplitDefunBody(rest);
  const [ps, hasRest, env2] = xarBindParams(params, env, stbl, "rust");
  const kw = xarEnvKw(env);
  const stblDyn = xarStblRustDyn(stbl, "rust");
  const rptys = xarRenderTypeListIn(fnPtys, "rust", kw, env, stblDyn, null);
  if (((!al_truthy(hasRest)) && (xarProperListLen(ps) === xarProperListLen(rptys)))) {
    const [rIsFn, _rp, _rr] = xarUnwrapFnType(fnRty);
    const pstr = xarFmtRustClosureParams(ps, rptys, null);
    const rstr = (al_truthy(rIsFn) ? "" : (" -> " + xarRenderTypeIn(fnRty, "rust", kw, env, stblDyn)));
    const b1 = ((body === null) ? [null] : body);
    const stblB = xarStblLambdaTys(stbl, params, "rust");
    const bstr = xarRenderStmts(b1, "ret", 1n, env2, stblB, "rust", null);
    return ("(|" + pstr + "|" + rstr + " {\n" + bstr + "})");
  } else {
    return xarRenderLambdaExpr(params, rest, env, stbl, "rust");
  }
}

/** True when rendered type-parameter name `tv` appears in any trait's bounded-parameter list in `bm`. */
export function xarBoundsHasTvLoop(ks: readonly string[], bm: unknown, tv: string): boolean {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xarStrInListP(tv, bm.get(head(ks))))) {
    return true;
  } else {
    return xarBoundsHasTvLoop(tail(ks), bm, tv);
  }
}

/**
 * True when `rhs` is a bare symbol bound to an enclosing Rust type parameter carrying a trait
 * bound (and therefore `+ Clone`), so aliasing it in `let` clones instead of moving.
 */
export function xarRustRhsBoundedVarP(rhs: unknown, stbl: unknown): boolean {
  if (((!(stbl === null)) &&
    stbl.has("__cur_bounds") &&
    symbolp(rhs) &&
    (!(rhs === null)) &&
    (!(al_eq(rhs, true))))) {
    const aty = xarInferArgTy(rhs, stbl);
    const tpset = xarEffTpset(null, stbl);
    const bm = stbl.get("__cur_bounds");
    return (
      symbolp(aty)
        ? (
          (!(tpset === null))
            ? (
              (!(bm === null))
                ? (() => {
                  const [_isb, nm] = xarStripBang(stringDowncase(al_str(aty)));
                  const tv = tpset.get(nm);
                  return ((!(tv === null)) ? xarBoundsHasTvLoop(mapKeys(bm), bm, tv) : null);
                })()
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

/**
 * Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
 * direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided, and
 * cloning bare bounded-type-parameter aliases in Rust so the source variable stays usable.
 */
export function xarRenderLetRhs(rhs: unknown, hasTy: unknown, ty: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  if ((al_truthy(hasTy) &&
    al_equal(lang, "rust") &&
    pairp(rhs) &&
    symbolp(head(rhs)) &&
    al_equal(al_str(head(rhs)), "lambda") &&
    pairp(tail(rhs)))) {
    const [isFn, ptys, rty] = xarUnwrapFnType(ty);
    if (al_truthy(isFn)) {
      return xarRenderRustTypedLambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl);
    } else {
      return xarRenderExpr(rhs, env, stbl, lang);
    }
  } else if ((al_equal(lang, "rust") && al_truthy(xarRustRhsBoundedVarP(rhs, stbl)))) {
    return (xarRenderExpr(rhs, env, stbl, lang) + ".clone()");
  } else {
    return xarRenderExpr(rhs, env, stbl, lang);
  }
}

/**
 * Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
 * types that `rustc` rejects with E0562 while preserving concrete and container types.
 */
export function xarRenderLetType(ty: unknown, lang: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  const ts = xarRenderTypeIn(ty, lang, kw, env, stbl);
  if ((al_equal(lang, "rust") && (al_len(ts) >= 5n) && al_equal(al_sub(ts, 0n, 5n), "impl "))) {
    return null;
  } else {
    return ts;
  }
}

/** Flatten `let` bindings into statements (parallel evaluation on outer-env!) */
export function xarLetPrepLoop(bnds: unknown, outerEnv: unknown, env: unknown, stbl: unknown, lang: unknown, dedup: unknown, accBnds: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(accBnds), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const rstr = xarRenderLetRhs(rhs, hasTy, ty, outerEnv, stbl, lang);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, dedup);
    const tyS = (al_truthy(hasTy) ? xarRenderLetType(ty, lang, xarEnvKw(env), outerEnv, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    return xarLetPrepLoop(tail(bnds), outerEnv, env2, stbl, lang, dedup, cons([nm, rstr, tyS, isU], accBnds));
  }
}

/**
 * Format a single local binding line with optional gradual type annotation and `!unique` trailing
 * comment.
 */
export function xarEmitLetLine(nm: unknown, rstr: unknown, tyS: unknown, isU: unknown, pad: unknown, lang: unknown): unknown {
  const r2 = xarIndentCont(rstr, pad);
  const tann = ((tyS === null) ? "" : (": " + tyS));
  const ucmt = (al_truthy(isU) ? (al_equal(lang, "py") ? "  # !unique" : " // !unique") : "");
  if (al_equal(lang, "py")) {
    return (pad + nm + tann + " = " + r2 + ucmt + "\n");
  } else if (al_equal(lang, "js")) {
    return (pad + "const " + nm + " = " + r2 + ";" + ucmt + "\n");
  } else if (al_equal(lang, "ts")) {
    return (pad + "const " + nm + tann + " = " + r2 + ";" + ucmt + "\n");
  } else {
    return (pad + "let " + nm + tann + " = " + r2 + ";" + ucmt + "\n");
  }
}

/**
 * Render a prepared list of parallel `let` bindings into indented target-language declaration
 * statements.
 */
export function xarEmitLetBnds(pbnds: unknown, lvl: unknown, lang: unknown, acc: unknown): unknown {
  if ((pbnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = head(pbnds);
    const nm = al_at(b, 0n);
    const rstr = al_at(b, 1n);
    const tyS = al_at(b, 2n);
    const isU = al_vec_get_or(b, 3n, null);
    const pad = xarLangIndent(lang, lvl);
    const line = xarEmitLetLine(nm, rstr, tyS, isU, pad, lang);
    return xarEmitLetBnds(tail(pbnds), lvl, lang, cons(line, acc));
  }
}

/** Flatten `let*` bindings sequentially (tail-recursive!) */
export function xarLetstarEmitLoop(bnds: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const rstr = xarRenderLetRhs(rhs, hasTy, ty, env, stbl, lang);
    const tyS = (al_truthy(hasTy) ? xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    const pad = xarLangIndent(lang, lvl);
    const line = xarEmitLetLine(nm, rstr, tyS, isU, pad, lang);
    const stbl2 = xarStblLetTys(stbl, [b], null, lang);
    return xarLetstarEmitLoop(tail(bnds), lvl, env2, stbl2, lang, cons(line, acc));
  }
}

/** Replace nil entries in a list of optional type strings with a target fallback (e.g. `unknown` in TS, `_` in Rust). */
export function xarFillDefaultTys(tys: unknown, dflt: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarFillDefaultTys(tail(tys), dflt, cons(((head(tys) === null) ? dflt : head(tys)), acc));
  }
}

/** Allocate fresh lexical binder names and optional rendered types for each target variable of an `mv-let`/`bind` destructuring. */
export function xarMvletBindLoop(vars: unknown, env: unknown, stbl: unknown, lang: unknown, accN: unknown, accT: unknown): unknown {
  if ((vars === null)) {
    return [reverse(accN), reverse(accT), env];
  } else {
    const [sym_2, hasTy, ty] = xarSplitLetLhs(head(vars));
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    const tyS = (al_truthy(hasTy) ? xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) : null);
    return xarMvletBindLoop(tail(vars), env2, stbl, lang, cons(nm, accN), cons(tyS, accT));
  }
}

/**
 * Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
 * destructuring, or Rust tuple destructuring, preserving optional gradual types where supported.
 */
export function xarEmitMvlet(vars: unknown, prod: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const pstr = xarRenderExpr(prod, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    return [env, xarEmitRetStr(pstr, "void", lvl, lang)];
  } else {
    const [nms, tys, env2] = xarMvletBindLoop(vars, env, stbl, lang, null, null);
    const hasTy = xarAnyNonnullP(tys);
    const line = (al_equal(lang, "py") ? (
      (tail(nms) === null)
        ? (
          (!(head(tys) === null))
            ? (pad + head(nms) + ": " + head(tys) + " = " + pstr + "\n")
            : (pad + head(nms) + " = " + pstr + "\n")
        )
        : (pad + stringJoin(nms, ", ") + " = " + pstr + "\n")
    ) : (al_equal(lang, "js") ? (
      (tail(nms) === null)
        ? (pad + "const " + head(nms) + " = " + pstr + ";\n")
        : (pad + "const [" + stringJoin(nms, ", ") + "] = " + pstr + ";\n")
    ) : (al_equal(lang, "ts") ? ((tail(nms) === null) ? (
      (!(head(tys) === null))
        ? (pad + "const " + head(nms) + ": " + head(tys) + " = " + pstr + ";\n")
        : (pad + "const " + head(nms) + " = " + pstr + ";\n")
    ) : (al_truthy(hasTy) ? (pad + "const [" + stringJoin(nms, ", ") + "]: [" + stringJoin(xarFillDefaultTys(tys, "unknown", null), ", ") + "] = " + pstr + ";\n") : (pad + "const [" + stringJoin(nms, ", ") + "] = " + pstr + ";\n"))) : (
      al_truthy(hasTy)
        ? (
          (tail(nms) === null)
            ? (pad + "let " + head(nms) + ": " + head(tys) + " = " + pstr + ";\n")
            : (pad + "let (" + stringJoin(nms, ", ") + "): (" + stringJoin(xarFillDefaultTys(tys, "_", null), ", ") + ") = " + pstr + ";\n")
        )
        : (pad + "let (" + stringJoin(nms, ", ") + ") = " + pstr + ";\n")
    ))));
    return [env2, line];
  }
}

/**
 * If / Cond statement renderer (with elif / else if flattening!)
 * Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
 * if`/`else`) chains.
 */
export function xarRenderIfChain(tst: unknown, thn: unknown, els: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, isFirst: unknown, acc: unknown): unknown {
  const pad = xarLangIndent(lang, lvl);
  const cstr = xarRenderCond(tst, env, stbl, lang);
  const hdr = xarFmtIfHdr(
    pad,
    (al_truthy(isFirst) ? "if" : (al_equal(lang, "py") ? "elif" : "} else if")),
    cstr,
    lang
  );
  const thnS = xarRenderStmts([thn], mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
  const acc1 = cons(thnS, cons(hdr, acc));
  if ((pairp(els) &&
    symbolp(head(els)) &&
    al_eq(head(els), sym("if")) &&
    (xarProperListLen(tail(els)) >= 2n))) {
    const ea = tail(els);
    const et = head(ea);
    const eth = head(tail(ea));
    const eel = (pairp(tail(tail(ea))) ? head(tail(tail(ea))) : null);
    return xarRenderIfChain(et, eth, eel, mode, lvl, env, stbl, lang, null, acc1);
  } else if (((els === null) && al_equal(mode, "void"))) {
    if (al_equal(lang, "py")) {
      return bytesConcat(reverse(acc1));
    } else {
      return bytesConcat(reverse(cons((pad + "}\n"), acc1)));
    }
  } else {
    const ehdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
    const elsS = xarRenderStmts([els], mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
    const acc2 = cons(elsS, cons(ehdr, acc1));
    if (al_equal(lang, "py")) {
      return bytesConcat(reverse(acc2));
    } else {
      return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
    }
  }
}

/**
 * Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
 * the final `else` branch.
 */
export function xarRenderCondChain(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, isFirst: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarLangIndent(lang, lvl);
      const retS = xarEmitRetStr(xarLitNil(lang), mode, al_wrap((lvl + 1n)), lang);
      const tail_2 = (al_equal(lang, "py") ? (
        al_truthy(isFirst)
          ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
          : (pad + "else:\n" + retS)
      ) : (
        al_truthy(isFirst)
          ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
          : (pad + "} else {\n" + retS + pad + "}\n")
      ));
      return bytesConcat(reverse(cons(tail_2, acc)));
    } else if ((al_truthy(isFirst) || al_equal(lang, "py"))) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarLangIndent(lang, lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, isFirst, acc);
    } else {
      const tst = head(cl);
      const body = ((tail(cl) === null) ? [tst] : tail(cl));
      const isElse = (
        (al_eq(tst, true) && al_bool((xarEnvRmap(env).get("t") === null))) ||
        (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
      );
      const pad = xarLangIndent(lang, lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(isFirst)) {
          const b0 = xarRenderStmts(body, mode, lvl, env, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, acc)));
        } else {
          const hdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
          const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          const acc2 = cons(bstr, cons(hdr, acc));
          if (al_equal(lang, "py")) {
            return bytesConcat(reverse(acc2));
          } else {
            return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
          }
        }
      } else {
        const cstr = xarRenderCond(tst, env, stbl, lang);
        const hdr = xarFmtIfHdr(
          pad,
          (al_truthy(isFirst) ? "if" : (al_equal(lang, "py") ? "elif" : "} else if")),
          cstr,
          lang
        );
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, null, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/**
 * `case` statement helpers
 * Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
 * expressible in Python/Rust native `match`.
 */
export function xarPyLitKeyP(k: unknown): unknown {
  return (
    (k === null)
      ? true
      : (al_eq(k, true) ? true : (numberp(k) ? true : al_or(xarFiniteF64P(k), () => stringp(k))))
  );
}

/** Check whether every key in a multi-key `case` clause is a native-matchable literal. */
export function xarPyLitKeysP(ks: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((pairp(ks) && al_truthy(xarPyLitKeyP(head(ks))))) {
    return xarPyLitKeysP(tail(ks));
  } else {
    return null;
  }
}

/**
 * Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
 * lists, default only in last position).
 */
export function xarPyCaseMatchOkP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const kpat = head(cl);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return al_bool((tail(clauses) === null));
      } else if ((kpat === null)) {
        return null;
      } else if (pairp(kpat)) {
        return (
          (!(kpat === null))
            ? (al_truthy(xarPyLitKeysP(kpat)) ? xarPyCaseMatchOkP(tail(clauses)) : null)
            : null
        );
      } else {
        return (al_truthy(xarPyLitKeyP(kpat)) ? xarPyCaseMatchOkP(tail(clauses)) : null);
      }
    }
  }
}

/** Render a single literal `case` key into a Python `match` pattern token. */
export function xarPyLitPatStr(k: unknown): unknown {
  if ((k === null)) {
    return "None";
  } else if (al_eq(k, true)) {
    return "True";
  } else if ((numberp(k) || f64p(k))) {
    return xarNumLit(k, "py");
  } else if (stringp(k)) {
    return xarEscapeStr(k);
  } else {
    return "_";
  }
}

/** Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern. */
export function xarPyLitPatList(ks: unknown, acc: unknown): unknown {
  if ((!pairp(ks))) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarPyLitPatList(tail(ks), cons(xarPyLitPatStr(head(ks)), acc));
  }
}

/**
 * Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
 * default in value modes.
 */
export function xarRenderPyCaseMatch(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, hasElse: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasElse)) && (!(al_equal(mode, "void"))))
        ? cons((xarIndent(lvl) + "case _:\n" + xarEmitRetStr("None", mode, al_wrap((lvl + 1n)), "py")), acc)
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pstr = (al_truthy(isElse) ? "_" : xarPyLitPatList(xarCaseKeys(kpat), null));
      const hdr = (xarIndent(lvl) + "case " + pstr + ":\n");
      const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, "py", null);
      return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, (al_truthy(hasElse) ? hasElse : isElse), cons(bstr, cons(hdr, acc)));
    }
  }
}

/**
 * Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
 * a non-final default clause.
 */
export function xarRenderCaseIf(kvar: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, first: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarLangIndent(lang, lvl);
      if (al_equal(lang, "py")) {
        const tail_2 = (
          al_truthy(first)
            ? xarEmitRetStr("None", mode, lvl, lang)
            : (pad + "else:\n" + xarEmitRetStr("None", mode, al_wrap((lvl + 1n)), lang))
        );
        return bytesConcat(reverse(cons(tail_2, acc)));
      } else {
        const tail_2 = (
          al_truthy(first)
            ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
            : (pad + "} else {\n" + xarEmitRetStr(xarLitNil(lang), mode, al_wrap((lvl + 1n)), lang) + pad + "}\n")
        );
        return bytesConcat(reverse(cons(tail_2, acc)));
      }
    } else if ((al_truthy(first) || al_equal(lang, "py"))) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarLangIndent(lang, lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, first, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarLangIndent(lang, lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(first)) {
          const b0 = xarRenderStmts(body, mode, lvl, env, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, acc)));
        } else {
          const hdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
          const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          const acc2 = cons(bstr, cons(hdr, acc));
          if (al_equal(lang, "py")) {
            return bytesConcat(reverse(acc2));
          } else {
            return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
          }
        }
      } else {
        const keys = xarCaseKeys(kpat);
        const eqOp = (al_truthy(xarStrEq2(lang, "js", "ts")) ? " === " : " == ");
        const orOp = (al_equal(lang, "py") ? " or " : " || ");
        const condS = ((keys === null) ? xarLitFalse(lang) : xarCaseIfCond(kvar, keys, eqOp, orOp, lang, null));
        const hdr = (al_equal(lang, "py") ? (pad + (al_truthy(first) ? "if " : "elif ") + condS + ":\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + (al_truthy(first) ? "if (" : "} else if (") + condS + ") {\n") : (pad + (al_truthy(first) ? "if " : "} else if ") + condS + " {\n")));
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, null, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/** Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause. */
export function xarCaseIfCond(kvar: unknown, keys: unknown, eqOp: unknown, orOp: unknown, lang: unknown, acc: unknown): unknown {
  if ((!pairp(keys))) {
    return stringJoin(reverse(acc), orOp);
  } else {
    const chk = (
      al_equal(lang, "py")
        ? ("al_equal(" + kvar + ", " + xarRenderQuote(head(keys), lang) + ")")
        : (kvar + eqOp + xarRenderQuote(head(keys), lang))
    );
    return xarCaseIfCond(kvar, tail(keys), eqOp, orOp, lang, cons(chk, acc));
  }
}

/** Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch. */
export function xarJsSwitchLabels(keys: unknown, pad: unknown, lang: unknown, acc: unknown): unknown {
  if ((!pairp(keys))) {
    return bytesConcat(reverse(acc));
  } else {
    return xarJsSwitchLabels(tail(keys), pad, lang, cons((pad + "case " + xarRenderQuote(head(keys), lang) + ":\n"), acc));
  }
}

/**
 * Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
 * match Alien's ordered dispatch.
 */
export function xarRenderJsSwitch(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, hasDef: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasDef)) && al_equal(mode, "ret"))
        ? cons(
          (xarLangIndent(lang, lvl) + "default: {\n" + xarLangIndent(lang, al_wrap((lvl + 1n))) + "return null;\n" + xarLangIndent(lang, lvl) + "}\n"),
          acc
        )
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarLangIndent(lang, lvl);
      const keys = (al_truthy(isElse) ? null : xarCaseKeys(kpat));
      if (((!al_truthy(isElse)) && (keys === null))) {
        return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc);
      } else if ((al_truthy(isElse) && al_truthy(hasDef))) {
        return xarRenderJsSwitch(null, mode, lvl, env, stbl, lang, hasDef, acc);
      } else {
        const lbls = (al_truthy(isElse) ? (pad + "default:\n") : xarJsSwitchLabels(keys, pad, lang, null));
        const open = (pad + "{\n");
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        const brk = (
          (al_equal(mode, "void") && (!al_truthy(isElse)))
            ? (xarLangIndent(lang, al_wrap((lvl + 1n))) + "break;\n")
            : ""
        );
        const cls = (pad + "}\n");
        return xarRenderJsSwitch((al_truthy(isElse) ? null : rem), mode, lvl, env, stbl, lang, (al_truthy(hasDef) ? hasDef : isElse), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))));
      }
    }
  }
}

/**
 * Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
 * so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
 */
export function xarPyCaseNoNumKeyP(k: unknown): unknown {
  return (al_bool((k === null)) || (al_eq(k, true) || stringp(k)));
}

export function xarPyCaseNoNumKeysP(ks: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((pairp(ks) && al_truthy(xarPyCaseNoNumKeyP(head(ks))))) {
    return xarPyCaseNoNumKeysP(tail(ks));
  } else {
    return null;
  }
}

export function xarPyCaseMatchSafeP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const kpat = head(cl);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return al_bool((tail(clauses) === null));
      } else if ((kpat === null)) {
        return null;
      } else if (pairp(kpat)) {
        return (al_truthy(xarPyCaseNoNumKeysP(kpat)) ? xarPyCaseMatchSafeP(tail(clauses)) : null);
      } else {
        return (al_truthy(xarPyCaseNoNumKeyP(kpat)) ? xarPyCaseMatchSafeP(tail(clauses)) : null);
      }
    }
  }
}

/**
 * Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
 * `if`/`elif` fallback.
 */
export function xarRenderCaseStmt(key: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const kstr = xarRenderExpr(key, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyCaseMatchSafeP(clauses))) {
      return (pad + "match " + kstr + ":\n" + xarRenderPyCaseMatch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, null, null));
    } else {
      const [kv, env2] = xarEnvAlloc(sym("__xar_case_k"), env, "py", true);
      return (pad + kv + " = " + kstr + "\n" + xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "py", true, null));
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (pad + "switch (" + kstr + ") {\n" + xarRenderJsSwitch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, lang, null, null) + pad + "}\n");
  } else {
    if (al_truthy(xarPyCaseMatchOkP(clauses))) {
      return (pad + "match " + kstr + " {\n" + xarRenderRustCaseMatch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, null, null) + pad + "}\n");
    } else {
      const [kv, env2] = xarEnvAlloc(sym("__xar_case_k"), env, "rust", true);
      return (pad + "let " + kv + " = " + kstr + ";\n" + xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "rust", true, null));
    }
  }
}

/** Render a single literal `case` key into a Rust `match` pattern token. */
export function xarRustLitPatStr(k: unknown): unknown {
  if ((k === null)) {
    return "None";
  } else if (al_eq(k, true)) {
    return "true";
  } else if ((numberp(k) || f64p(k))) {
    return xarNumLit(k, "rust");
  } else if (stringp(k)) {
    return xarEscapeStr(k);
  } else {
    return "_";
  }
}

/** Join multiple literal `case` keys into a Rust `k1 | k2` pattern. */
export function xarRustLitPatList(ks: unknown, acc: unknown): unknown {
  if ((!pairp(ks))) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarRustLitPatList(tail(ks), cons(xarRustLitPatStr(head(ks)), acc));
  }
}

/**
 * Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
 * default clause exists.
 */
export function xarRenderRustCaseMatch(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, hasElse: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    const acc2 = (
      (!al_truthy(hasElse))
        ? cons((xarIndent(lvl) + "_ => " + (al_equal(mode, "ret") ? "None,\n" : "{},\n")), acc)
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pstr = (al_truthy(isElse) ? "_" : xarRustLitPatList(xarCaseKeys(kpat), null));
      const pad = xarIndent(lvl);
      const hdr = (pad + pstr + " => {\n");
      const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, "rust", null);
      const cls = (pad + "}\n");
      return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, (al_truthy(hasElse) ? hasElse : isElse), cons(cls, cons(bstr, cons(hdr, acc))));
    }
  }
}

/**
 * Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
 * `if`-chain per target.
 */
export function xarRenderMatchClausesOnVar(mv: unknown, clauses: unknown, mode: unknown, lvl: unknown, env2: unknown, stbl: unknown, lang: unknown, isAdt: unknown): unknown {
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyMatchAllOkInP(clauses, env2, stbl))) {
      return (xarLangIndent(lang, lvl) + "match " + mv + ":\n" + xarRenderPyMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env2, stbl, isAdt, null));
    } else {
      return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, null);
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, null);
  } else if (al_truthy(xarRustMatchAllOkInP(clauses, env2, stbl))) {
    return (xarLangIndent(lang, lvl) + "match " + mv + " {\n" + xarRenderRustMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env2, stbl, isAdt, null, null) + xarLangIndent(lang, lvl) + "}\n");
  } else {
    return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, null);
  }
}

/**
 * Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
 * JS/TS/fallback `if`-chain.
 */
export function xarRenderMatchStmt(scrut: unknown, clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const sstr = xarRenderExpr(scrut, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  const isAdt = xarMatchAdtInP(clauses, env, stbl);
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyMatchAllOkInP(clauses, env, stbl))) {
      return (pad + "match " + sstr + ":\n" + xarRenderPyMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env, stbl, isAdt, null));
    } else {
      const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "py", true);
      return (pad + mv + " = " + sstr + "\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, null));
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, lang, true);
    return (pad + "const " + mv + " = " + sstr + ";\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, null));
  } else if (al_truthy(xarRustMatchAllOkInP(clauses, env, stbl))) {
    const stblM = (
      ((!(stbl === null)) && (stbl.has("__cur_bounds") || stbl.has("__has_traits")))
        ? mapPut(stbl, "__cur_match_scrut_ty", xarInferArgTy(scrut, stbl))
        : stbl
    );
    return (pad + "match " + sstr + " {\n" + xarRenderRustMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env, stblM, isAdt, null, null) + pad + "}\n");
  } else {
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "rust", true);
    const stblM = (
      ((!(stbl === null)) && (stbl.has("__cur_bounds") || stbl.has("__has_traits")))
        ? mapPut(stbl, "__cur_match_scrut_ty", xarInferArgTy(scrut, stbl))
        : stbl
    );
    return (pad + "let " + mv + " = " + sstr + ";\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stblM, "rust", true, isAdt, null));
  }
}

/**
 * Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
 * `:after` timeout handling.
 */
export function xarRenderRecvMatchStmt(clauses: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(clauses, null);
  const pad = xarLangIndent(lang, lvl);
  const isAdt = xarMatchAdtInP(pcls, env, stbl);
  const stblR = (al_equal(lang, "rust") ? xarStblClearMatchScrut(stbl) : stbl);
  if ((!al_truthy(hasAfter))) {
    const [mv, env2] = xarEnvAlloc(sym("__xar_msg"), env, lang, true);
    if (al_equal(lang, "py")) {
      return (pad + mv + " = recv()  # recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt)
      ));
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (pad + "const " + mv + " = recv(); // recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt)
      ));
    } else {
      return (pad + "let " + mv + " = recv(); // recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stblR, lang, isAdt)
      ));
    }
  } else {
    const [msgv, env1] = xarEnvAlloc(sym("__xar_msg"), env, lang, true);
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env1, lang, true);
    const tstr = xarRenderExpr(toE, env, stbl, lang);
    const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
    const astr = xarRenderStmts(abody, mode, al_wrap((lvl + 1n)), env1, stbl, lang, null);
    const mstr = (
      (pcls === null)
        ? xarEmitPass(mode, al_wrap((lvl + 1n)), lang)
        : xarRenderMatchClausesOnVar(mv, pcls, mode, al_wrap((lvl + 1n)), env2, stblR, lang, isAdt)
    );
    if (al_equal(lang, "py")) {
      return (pad + msgv + " = recv_timeout(" + tstr + ")  # recv-match\n" + pad + "if " + msgv + " is None:\n" + astr + pad + "else:\n" + ((pcls === null) ? "" : (pad1 + mv + " = " + msgv + "[1]\n")) + mstr);
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (pad + "const " + msgv + " = recvTimeout(" + tstr + "); // recv-match\n" + pad + "if (" + msgv + " === null) {\n" + astr + pad + "} else {\n" + ((pcls === null) ? "" : (pad1 + "const " + mv + " = " + msgv + "[1];\n")) + mstr + pad + "}\n");
    } else {
      const astr2 = xarRenderStmts(abody, mode, al_wrap((lvl + 2n)), env1, stbl, "rust", null);
      const mstr2 = (
        (pcls === null)
          ? xarEmitPass(mode, al_wrap((lvl + 2n)), lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, al_wrap((lvl + 2n)), env2, stblR, "rust", isAdt)
      );
      const pad2 = xarLangIndent(lang, al_wrap((lvl + 2n)));
      return (pad + "let " + msgv + " = recv_timeout(" + tstr + "); // recv-match\n" + pad + "match " + msgv + " {\n" + pad1 + "None => {\n" + astr2 + pad1 + "}\n" + pad1 + "Some(" + mv + ") => {\n" + ((pcls === null) ? pad2 : "") + mstr2 + pad1 + "}\n" + pad + "}\n");
    }
  }
}

/** Return true if any statement in a sequence emits block-level local declarations. */
export function xarStmtsAnyNeedBlockP(xs: unknown, wrapArena: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xarStmtNeedsBlockP(head(xs), wrapArena))) {
    return true;
  } else {
    return xarStmtsAnyNeedBlockP(tail(xs), wrapArena);
  }
}

/**
 * Return true when a non-tail statement emits block-level local declarations that need `{ ... }`
 * scoping in brace-delimited targets (JS/TS/Rust/Go) to avoid duplicate bindings across siblings.
 */
export function xarStmtNeedsBlockP(expr: unknown, wrapArena: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = al_str(head(expr));
    if ((al_equal(hn, "let") ||
      al_equal(hn, "par-let") ||
      al_equal(hn, "let*") ||
      al_equal(hn, "mv-let") ||
      al_equal(hn, "bind") ||
      al_equal(hn, "->>") ||
      al_equal(hn, "match") ||
      al_equal(hn, "case") ||
      al_equal(hn, "recv-match"))) {
      return true;
    } else if (al_equal(hn, "progn")) {
      return xarStmtsAnyNeedBlockP(tail(expr), wrapArena);
    } else if ((al_truthy(wrapArena) && al_equal(hn, "with-arena"))) {
      return xarStmtsAnyNeedBlockP(tail(expr), wrapArena);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Tail-recursive statement sequence renderer!
 * Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
 */
export function xarRenderStmts(stmts: unknown, mode: unknown, lvl: unknown, env: unknown, stbl: unknown, lang: unknown, acc: unknown): unknown {
  if ((stmts === null)) {
    return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
  } else {
    const cur = head(stmts);
    const rem = tail(stmts);
    if (pairp(rem)) {
      const s1 = (
        ((!(al_equal(lang, "py"))) && al_truthy(xarStmtNeedsBlockP(cur, null)))
          ? (() => {
            const pad = xarLangIndent(lang, lvl);
            return (pad + "{\n" + xarRenderStmts([cur], "void", al_wrap((lvl + 1n)), env, stbl, lang, null) + pad + "}\n");
          })()
          : xarRenderStmts([cur], "void", lvl, env, stbl, lang, null)
      );
      return xarRenderStmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc));
    } else if ((pairp(cur) && symbolp(head(cur)))) {
      const hn = al_str(head(cur));
      const args = tail(cur);
      if (al_equal(hn, "progn")) {
        if ((args === null)) {
          return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
        } else {
          return xarRenderStmts(args, mode, lvl, env, stbl, lang, acc);
        }
      } else if (al_equal(hn, "with-arena")) {
        const pad = xarLangIndent(lang, lvl);
        const cbody = ((args === null) ? [null] : args);
        if (al_equal(lang, "py")) {
          return bytesConcat(reverse(cons((pad + "# with-arena\n" + xarRenderStmts(cbody, mode, lvl, env, stbl, "py", null)), acc)));
        } else if ((al_truthy(xarStrEq2(lang, "js", "ts")) && (!(al_equal(mode, "result"))))) {
          const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
          const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          return bytesConcat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)));
        } else if (al_equal(lang, "rust")) {
          const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
          const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, "rust", null);
          return bytesConcat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)));
        } else {
          return bytesConcat(reverse(cons((pad + "// with-arena\n" + xarRenderStmts(cbody, mode, lvl, env, stbl, lang, null)), acc)));
        }
      } else if ((al_truthy(xarStrEq2(hn, "let", "par-let")) && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        const isPar = al_equal(hn, "par-let");
        const pad = xarLangIndent(lang, lvl);
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc);
        } else {
          const dedup = true;
          const [pbnds, env2] = xarLetPrepLoop(bnds, env, env, stbl, lang, dedup, null);
          const cmt = (al_truthy(isPar) ? (pad + (al_equal(lang, "py") ? "# par-let\n" : "// par-let\n")) : "");
          const bstr = (cmt + xarEmitLetBnds(pbnds, lvl, lang, null));
          const stbl2 = xarStblLetTys(stbl, bnds, null, lang);
          return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc));
        }
      } else if ((al_equal(hn, "let*") && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc);
        } else {
          const [env2, bstr] = xarLetstarEmitLoop(bnds, lvl, env, stbl, lang, null);
          const stbl2 = xarStblLetTys(stbl, bnds, true, lang);
          return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc));
        }
      } else if ((al_truthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args)))) {
        const vars = head(args);
        const prod = head(tail(args));
        const body = ((tail(tail(args)) === null) ? [null] : tail(tail(args)));
        const [env2, bstr] = xarEmitMvlet(vars, prod, lvl, env, stbl, lang);
        const stbl2 = xarStblMvletTys(stbl, vars, prod, lang);
        return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc));
      } else if (al_equal(hn, "if")) {
        const n = xarProperListLen(args);
        if ((n < 2n)) {
          return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
        } else {
          const tst = head(args);
          const thn = head(tail(args));
          const els = ((n >= 3n) ? head(tail(tail(args))) : null);
          const s = xarRenderIfChain(tst, thn, els, mode, lvl, env, stbl, lang, true, null);
          return bytesConcat(reverse(cons(s, acc)));
        }
      } else if (al_equal(hn, "cond")) {
        const s = xarRenderCondChain(args, mode, lvl, env, stbl, lang, true, null);
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "->>")) {
        return xarRenderStmts([xarDesugarThread(args, env)], mode, lvl, env, stbl, lang, acc);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        const s = xarRenderCaseStmt(head(args), tail(args), mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if ((al_equal(hn, "match") && pairp(args))) {
        const s = xarRenderMatchStmt(head(args), tail(args), mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if ((al_equal(hn, "recv-match") && pairp(args))) {
        const s = xarRenderRecvMatchStmt(args, mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "error")) {
        const pad = xarLangIndent(lang, lvl);
        const vals = xarRenderExprList(args, env, stbl, lang, null);
        const argS = ((vals === null) ? "\"error\"" : stringJoin(vals, ", "));
        const line = (al_equal(lang, "py") ? (pad + "raise RuntimeError(" + argS + ")\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "throw new Error(" + argS + ");\n") : (pad + "panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ");\n")));
        return bytesConcat(reverse(cons(line, acc)));
      } else if (al_equal(hn, "catch-return")) {
        const pad = xarLangIndent(lang, lvl);
        const cbody = ((args === null) ? [null] : args);
        const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        const s = (al_equal(lang, "py") ? (pad + "try:\n" + bstr + pad + "except ReturnVal as _rv:\n" + xarIndent(al_wrap((lvl + 1n))) + (al_equal(mode, "ret") ? "return _rv.value\n" : (al_equal(mode, "result") ? "result = _rv.value\n" : "_rv.value\n"))) : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "try {\n" + bstr + pad + "} catch (_rv) {\n" + xarIndent2(al_wrap((lvl + 1n))) + (al_equal(mode, "ret") ? "return _rv;\n" : "void _rv;\n") + pad + "}\n") : (pad + "catch_return(|| {\n" + bstr + pad + "})\n")));
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "return-val")) {
        const pad = xarLangIndent(lang, lvl);
        const vstr = ((args === null) ? xarLitNil(lang) : xarRenderExpr(head(args), env, stbl, lang));
        const line = (al_equal(lang, "py") ? (pad + "raise ReturnVal(" + vstr + ")\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "throw " + vstr + ";\n") : (pad + "return " + vstr + ";\n")));
        return bytesConcat(reverse(cons(line, acc)));
      } else if (al_equal(hn, "values")) {
        const vals = xarRenderExprList(args, env, stbl, lang, null);
        const vstr = ((xarProperListLen(vals) === 1n) ? head(vals) : (al_truthy(xarStrEq2(lang, "js", "ts")) ? ("[" + stringJoin(vals, ", ") + "]") : ((xarProperListLen(vals) === 0n) ? "()" : ("(" + stringJoin(vals, ", ") + ")"))));
        return bytesConcat(reverse(cons(xarEmitRetStr(vstr, mode, lvl, lang), acc)));
      } else {
        const estr = xarRenderExpr(cur, env, stbl, lang);
        return bytesConcat(reverse(cons(xarEmitRetStr(estr, mode, lvl, lang), acc)));
      }
    } else {
      const estr = xarRenderExpr(cur, env, stbl, lang);
      return bytesConcat(reverse(cons(xarEmitRetStr(estr, mode, lvl, lang), acc)));
    }
  }
}

/**
 * Unwrap a typed `&rest` annotation to the per-element type every target's variadic syntax expects:
 * a bare type alias is expanded first (so `(type Ids (list i64))` yields `i64`, never `Vec<Ids>`),
 * `(list T)`, `(vec T)`, and `(pvec T)` yield `T`, and a bare or empty sequence annotation yields
 * `any` so the element type is never wrapped in a sequence twice.
 */
export function xarRestElemTy(ty: unknown, env: unknown, stbl: unknown): unknown {
  const ety = xarExpandTyAlias(ty, env, stbl, 8n);
  if ((symbolp(ety) &&
    al_truthy((() => {
      const nm = stringDowncase(al_str(ety));
      return (
        al_equal(nm, "list") ||
        (al_equal(nm, "vec") || (al_equal(nm, "vector") || al_equal(nm, "pvec")))
      );
    })()))) {
    return sym("any");
  } else if ((pairp(ety) &&
    symbolp(head(ety)) &&
    al_truthy(xarProperListP(ety)) &&
    al_truthy((() => {
      const hn = stringDowncase(al_str(head(ety)));
      return (al_equal(hn, "list") || (al_equal(hn, "vec") || al_equal(hn, "pvec")));
    })()))) {
    if (pairp(tail(ety))) {
      return head(tail(ety));
    } else {
      return sym("any");
    }
  } else {
    return ty;
  }
}

/**
 * Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted
 * variadic flags, parameter refinement predicates, and `!unique` notes.
 */
export function xarBindTypedParamsRest(ps: unknown, isMacro: unknown, env: unknown, stbl: unknown, lang: unknown, accN: unknown, accT: unknown, accP: unknown, accU: unknown): unknown {
  const kw = xarEnvKw(env);
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(tail(ps)));
      const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
      const stblR = (al_equal(lang, "rust") ? xarStblRustDyn(stbl, lang) : stbl);
      const tys = (al_truthy(hasTy) ? xarRenderTypeIn(xarRestElemTy(ty, env, stbl), lang, kw, env, stblR) : null);
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      const naccU = (
        (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
          ? cons((nm + ": " + al_str(ty)), accU)
          : accU
      );
      return [reverse(cons(nm, accN)), reverse(cons(tys, accT)), true, reverse(naccP), reverse(naccU), env2];
    } else {
      return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
    }
  } else if (pairp(ps)) {
    const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    const tys = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
    const naccU = (
      (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
        ? cons((nm + ": " + al_str(ty)), accU)
        : accU
    );
    return xarBindTypedParamsRest(tail(ps), isMacro, env2, stbl, lang, cons(nm, accN), cons(tys, accT), naccP, naccU);
  } else if (symbolp(ps)) {
    const [nm, env2] = xarEnvAllocWild(ps, env, lang, true);
    return [reverse(cons(nm, accN)), reverse(cons(null, accT)), isMacro, reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  }
}

/**
 * Bind function parameters and return `(values param-names param-types has-rest new-env)` without
 * refinement or uniqueness lists (non-macro).
 */
export function xarBindTypedParamsLoop(ps: unknown, env: unknown, stbl: unknown, lang: unknown, accN: unknown, accT: unknown): unknown {
  const [nms, tys, hasRest, _ps, _us, env2] = xarBindTypedParamsRest(ps, null, env, stbl, lang, accN, accT, null, null);
  return [nms, tys, hasRest, env2];
}

/**
 * Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
 * untyped lambdas).
 */
export function xarBindParams(ps: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [nms, _tys, hasRest, env2] = xarBindTypedParamsLoop(ps, env, stbl, lang, null, null);
  return [nms, hasRest, env2];
}

/**
 * Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
 * annotated.
 */
export function xarFmtPyParamsEx(pnames: unknown, ptypes: unknown, hasRest: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const pfx = ((al_truthy(hasRest) && (tail(pnames) === null)) ? "*" : "");
    const entry = ((ty === null) ? (pfx + nm) : (pfx + nm + ": " + ty));
    return xarFmtPyParamsEx(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter. */
export function xarFmtJsParams(pnames: unknown, hasRest: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const entry = ((al_truthy(hasRest) && (tail(pnames) === null)) ? ("..." + nm) : nm);
    return xarFmtJsParams(tail(pnames), hasRest, cons(entry, acc));
  }
}

/**
 * Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
 * and defaulting untyped params to `unknown`.
 */
export function xarFmtTsParamsEx(pnames: unknown, ptypes: unknown, hasRest: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const et = ((ty === null) ? "unknown" : ty);
    const isRest = (al_truthy(hasRest) ? al_bool((tail(pnames) === null)) : null);
    const entry = (
      al_truthy(isRest)
        ? (() => {
          const arr = (
            (al_truthy(xarStrContainsP(et, "=>")) ||
              al_truthy(xarStrContainsP(et, " | ")) ||
              ((al_len(et) >= 9n) && al_equal(al_sub(et, 0n, 9n), "readonly ")))
              ? ("readonly (" + et + ")[]")
              : ("readonly " + et + "[]")
          );
          return ("..." + nm + ": " + arr);
        })()
        : (nm + ": " + et)
    );
    return xarFmtTsParamsEx(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Format TypeScript function parameters, defaulting untyped parameters to `unknown`. */
export function xarFmtTsParams(pnames: unknown, ptypes: unknown, acc: unknown): unknown {
  return xarFmtTsParamsEx(pnames, ptypes, null, acc);
}

/**
 * Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
 * parameters to `Val`.
 */
export function xarFmtRustParamsEx(pnames: unknown, ptypes: unknown, hasRest: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const isRest = (al_truthy(hasRest) ? al_bool((tail(pnames) === null)) : null);
    const rt = ((ty === null) ? "Val" : (al_truthy(isRest) ? ("Vec<" + ty + ">") : ty));
    return xarFmtRustParamsEx(tail(pnames), tail(ptypes), hasRest, cons((nm + ": " + rt), acc));
  }
}

/**
 * Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
 * reference the captured return value.
 */
export function xarMakeEnsEnv(env: unknown, lang: unknown): unknown {
  const rmap = xarEnvRmap(env);
  const used = xarEnvUsed(env);
  const kw = xarEnvKw(env);
  return [
    mapPut(rmap, "result", "result"),
    mapPut(used, "result", true),
    kw,
    xarEnvCurmod(env),
    xarEnvAliases(env),
    xarEnvUnqual(env)
  ];
}

/**
 * Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
 * `__uq_`).
 */
export function xarCtxAddKvLoop(m: unknown, pfx: unknown, ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xarCtxAddKvLoop(m, pfx, tail(ks), mapPut(acc, (pfx + head(ks)), m.get(head(ks))));
  }
}

/**
 * Project the module, alias, and unqualified-import fields of a render environment into the flat map
 * format expected by type-context lookups.
 */
export function xarEnvToModCtx(env: unknown): unknown {
  if ((env === null)) {
    return new Map();
  } else {
    const cm = xarEnvCurmod(env);
    const al = xarEnvAliases(env);
    const uq = xarEnvUnqual(env);
    const c0 = ((cm === null) ? new Map() : mapPut(new Map(), "__curmod", cm));
    const c1 = ((al === null) ? c0 : xarCtxAddKvLoop(al, "__al_", mapKeys(al), c0));
    if ((uq === null)) {
      return c1;
    } else {
      return xarCtxAddKvLoop(uq, "__uq_", mapKeys(uq), c1);
    }
  }
}

/**
 * Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
 * map.
 */
export function xarEnvAddOnly(uq: unknown, tm: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return uq;
  } else if (pairp(xs)) {
    return xarEnvAddOnly((symbolp(head(xs)) ? mapPut(uq, stringDowncase(al_str(head(xs))), tm) : uq), tm, tail(xs));
  } else {
    return uq;
  }
}

/** Tail-recursively map a list of lowercased member names to their defining inline module. */
export function xarEnvAddKeys(uq: unknown, tm: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return uq;
  } else {
    return xarEnvAddKeys(mapPut(uq, head(ks), tm), tm, tail(ks));
  }
}

/**
 * Reserve sanitized imported identifier names in the `used` set so local variables do not collide
 * with imported symbols.
 */
export function xarAddUsedIdents(ks: unknown, lang: unknown, kw: unknown, used: unknown): unknown {
  if ((ks === null)) {
    return used;
  } else {
    return xarAddUsedIdents(tail(ks), lang, kw, mapPut(used, xarSanitizeIdent(head(ks), lang, kw), true));
  }
}

/**
 * Bind disambiguated TypeScript external `:only` imported symbols in `rmap` when hoisted aliases
 * needed a `_2` suffix to avoid colliding with another external import or inline module root.
 */
export function xarTsBindOnlyRmap(onlys: unknown, tm: unknown, kw: unknown, stbl: unknown, rmap: unknown): unknown {
  if ((!pairp(onlys))) {
    return rmap;
  } else {
    const s = head(onlys);
    if (symbolp(s)) {
      const raw = al_str(s);
      const san = xarSanitizeIdent(raw, "ts", kw);
      const chosen = ((stbl === null) ? san : al_map_get_or(stbl, ("__ts_ext_only_" + tm + ":" + san), san));
      const rm1 = (al_equal(chosen, san) ? rmap : mapPut(rmap, raw, chosen));
      return xarTsBindOnlyRmap(tail(onlys), tm, kw, stbl, rm1);
    } else {
      return xarTsBindOnlyRmap(tail(onlys), tm, kw, stbl, rmap);
    }
  }
}

/**
 * Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
 * imports, disambiguated TypeScript external import bindings, and reserved `used` names.
 */
export function xarEnvApplyImport(env: unknown, f: unknown, stbl: unknown, lang: unknown): unknown {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(al_str(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(al_str(alias)) : tm);
    const kw = xarEnvKw(env);
    const al0 = xarEnvAliases(env);
    const al1a = mapPut(((al0 === null) ? new Map() : al0), apfx, tm);
    const isTsExt = (al_equal(lang, "ts") && al_bool((!(al_truthy(xarInlineModP(tm, stbl))))));
    const hasOnlyL = (
      al_truthy(hasOn)
        ? (al_truthy(xarProperListP(onlys)) ? al_bool((!(onlys === null))) : null)
        : null
    );
    const al1 = (
      (al_truthy(isTsExt) && (!al_truthy(hasOnlyL)))
        ? (() => {
          const wantId = (
            al_truthy(hasAl)
              ? xarSanitizeIdent(al_str(alias), "ts", kw)
              : xarSanitizeIdent(al_str(head(tail(f))), "ts", kw)
          );
          const chosen = ((stbl === null) ? wantId : al_map_get_or(stbl, ("__ts_ext_id_" + tm + ":" + wantId), wantId));
          return mapPut(al1a, ("__ts_alias_" + apfx), chosen);
        })()
        : al1a
    );
    const rm1 = (
      (al_truthy(isTsExt) && al_truthy(hasOnlyL))
        ? xarTsBindOnlyRmap(onlys, tm, kw, stbl, xarEnvRmap(env))
        : xarEnvRmap(env)
    );
    const uq0 = (() => {
      const m = xarEnvUnqual(env);
      if ((m === null)) {
        return new Map();
      } else {
        return m;
      }
    })();
    const uq1 = ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys))) ? xarEnvAddOnly(uq0, tm, onlys) : (al_truthy(hasAl) ? uq0 : (() => {
      const expAll = ((stbl === null) ? null : stbl.get(("__mod_exp_all_" + tm)));
      const exps = ((stbl === null) ? null : stbl.get(("__mod_exps_" + tm)));
      if (((!al_truthy(expAll)) && (!(exps === null)))) {
        return xarEnvAddKeys(uq0, tm, mapKeys(exps));
      } else {
        const defs = ((stbl === null) ? null : stbl.get(("__mod_defs_" + tm)));
        if ((defs === null)) {
          return uq0;
        } else {
          return xarEnvAddKeys(uq0, tm, mapKeys(defs));
        }
      }
    })()));
    const u1 = xarAddUsedIdents(mapKeys(uq1), lang, kw, xarEnvUsed(env));
    const u2 = mapPut(u1, xarSanitizeIdent(apfx, lang, kw), true);
    return [rm1, u2, kw, xarEnvCurmod(env), al1, uq1];
  }
}

/**
 * Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
 * `debug_assert!` statements.
 */
export function xarRenderContractAsserts(exprs: unknown, kind: unknown, env: unknown, stbl: unknown, lang: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarRenderCond(head(exprs), env, stbl, lang);
    const line = (
      al_equal(lang, "py")
        ? ("    assert " + es + ", \"" + kind + "\"\n")
        : ("    debug_assert!(" + es + ");\n")
    );
    return xarRenderContractAsserts(tail(exprs), kind, env, stbl, lang, cons(line, acc));
  }
}

/** Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS. */
export function xarJsdocContractTags(exprs: unknown, tag: unknown, env: unknown, stbl: unknown, lang: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return reverse(acc);
  } else {
    const es = xarSanitizeComment(xarRenderCond(head(exprs), env, stbl, lang), true);
    return xarJsdocContractTags(tail(exprs), tag, env, stbl, lang, cons(("@" + tag + " " + es), acc));
  }
}

/**
 * Assemble a single-line JSDoc `/** ... * /` block combining `@param` (with a `...` rest marker on a
 * variadic tail), `@returns`, `@caps`, `@unique`, and contract tags.
 */
export function xarJsJsdocTags(pnames: unknown, ptypes: unknown, hasRet: unknown, retTy: unknown, hasRest: unknown, extraTags: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    const acc1 = xarRevAppend(extraTags, acc);
    const acc2 = (al_truthy(hasRet) ? cons(("@returns {" + retTy + "}"), acc1) : acc1);
    if ((acc2 === null)) {
      return "";
    } else {
      return ("/** " + xarSanitizeComment(stringJoin(reverse(acc2), " "), true) + " */\n");
    }
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const dots = ((al_truthy(hasRest) && (tail(pnames) === null)) ? "..." : "");
    return xarJsJsdocTags(tail(pnames), tail(ptypes), hasRet, retTy, hasRest, extraTags, ((ty === null) ? acc : cons(("@param {" + dots + ty + "} " + nm), acc)));
  }
}

/** Render `(decreases ...)` termination measures as indented comments at the top of a function body. */
export function xarRenderDecreasesComments(decs: unknown, env: unknown, stbl: unknown, lang: unknown, acc: unknown): unknown {
  if ((decs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarSanitizeComment(xarRenderExpr(head(decs), env, stbl, lang), null);
    const pad = xarLangIndent(lang, 1n);
    const cmt = (al_equal(lang, "py") ? "# decreases: " : "// decreases: ");
    const line = (pad + cmt + es + "\n");
    return xarRenderDecreasesComments(tail(decs), env, stbl, lang, cons(line, acc));
  }
}

/**
 * Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
 * Python and Rust.
 */
export function xarRenderCapComment(capS: unknown, lang: unknown): unknown {
  if (((capS === null) || (al_len(capS) === 0n))) {
    return "";
  } else {
    const cmt = (al_equal(lang, "py") ? "# " : "// ");
    const clean = xarSanitizeComment(capS, null);
    return (cmt + "!caps: " + clean + "\n");
  }
}

/**
 * Render `!unique` ownership annotations on parameters and return types as a preceding header comment
 * for Python and Rust.
 */
export function xarRenderUniqComment(uniqNotes: unknown, lang: unknown): unknown {
  if ((uniqNotes === null)) {
    return "";
  } else {
    const cmt = (al_equal(lang, "py") ? "# " : "// ");
    return (cmt + "!unique: " + xarSanitizeComment(stringJoin(uniqNotes, ", "), null) + "\n");
  }
}

/**
 * Allocate function parameters cleanly without colliding with top-level `used` names, then merge
 * top-level `used` back for the body, keeping the parameter env's own entries (including the
 * `__xar_loc_*` shadow markers) so a parameter always masks a same-named global.
 */
export function xarBindDefunParamsKeepUsed(params: unknown, isMacro: unknown, env0: unknown, stbl: unknown, lang: unknown): unknown {
  const topUsed = xarEnvUsed(env0);
  const paramEnv0 = xarEnvWithUsed(env0, new Map());
  const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1Raw] = xarBindTypedParamsRest(params, isMacro, paramEnv0, stbl, lang, null, null, null, null);
  const env1 = xarEnvWithUsed(
    env1Raw,
    xarMergeUsedLoop(pnames, xarMergeUsedLoop(xarEnvLocMarks(xarEnvUsed(env1Raw)), topUsed))
  );
  return [pnames, ptypes, hasRest, paramReqs, uniqPs, env1];
}

/**
 * Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
 * effect parameters, gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
 * Extend a declaration's own type-parameter map with the enclosing scope's parameters (a
 * parameterized impl's `A`, or a trait's type variable spelled `Self`), own parameters winning.
 */
export function xarOuterTpset(otps: unknown, onames: unknown, kw: unknown, tpset: unknown): unknown {
  if ((otps === null)) {
    return tpset;
  } else {
    const nm = head(otps);
    const base = ((tpset === null) ? new Map() : tpset);
    return xarOuterTpset(tail(otps), onames, kw, (
      base.has(nm)
        ? base
        : mapPut(base, nm, al_map_get_or(((onames === null) ? new Map() : onames), nm, xarPascalIdent(nm, kw)))
    ));
  }
}

/**
 * Render one definition. A symbol table carrying `__outer_tparams` (and optional `__outer_tp_names`)
 * scopes and bounds those enclosing type parameters without declaring them on this definition.
 */
export function xarRenderDefunEnvEx(form: unknown, isLocal: unknown, isMacro: unknown, env0: unknown, stbl: unknown, lang: unknown): unknown {
  const [_fnSym, fnRaw, tparams0] = xarSplitFnHdr(head(tail(form)));
  const [tparams, evars] = xarPartitionTparams(tparams0);
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarEnvKw(env0);
  const cm = xarEnvCurmod(env0);
  const cmap = xarHdrConstraints(head(tail(form)));
  const inTraitImpl = (al_bool((!(stbl === null))) && al_bool(stbl.has("__in_trait_impl")));
  const baseFn0 = xarSanitizeIdent(fnRaw, lang, kw);
  const baseFn = ((al_equal(lang, "rust") && al_equal(baseFn0, "_")) ? "_wild" : baseFn0);
  const fnName = (
    ((!(cm === null)) && al_truthy(xarStrEq2(lang, "py", "js")))
      ? xarFixIdentHead((xarModFlatPfx(cm, lang, kw) + "__" + baseFn), kw)
      : baseFn
  );
  const modCtx = xarEnvToModCtx(env0);
  const [tvars, tpset0] = xarDisambigTparams(tparams, kw, null);
  const outer = ((stbl === null) ? null : stbl.get("__outer_tparams"));
  const otps = xarTparamStrs(outer, null);
  const onames = ((stbl === null) ? null : stbl.get("__outer_tp_names"));
  const tpset = xarOuterTpset(otps, onames, kw, tpset0);
  const stblIn = ((outer === null) ? stbl : mapDel(mapDel(stbl, "__outer_tparams"), "__outer_tp_names"));
  const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
  const bounds = xarTparamBounds(tparams, cmap, null);
  const hasBounds = xarAnyBoundsP(bounds);
  const allTps = xarAppendFast(otps, tparams);
  const allBounds = xarTparamBounds(allTps, xarHdrConstraintsLoop(outer, cmap), null);
  const hasAllBounds = xarAnyBoundsP(allBounds);
  const bnote = (al_truthy(hasBounds) ? xarBoundsNoteIn(tvars, bounds, env0, stbl, kw, lang, null) : "");
  const stblTp0 = xarStblWithEvset(xarStblWithTpset(stblIn, tpset), evset);
  const stblTp1 = (
    al_truthy(hasAllBounds)
      ? xarStblWithBoundsIn(stblTp0, env0, allTps, allBounds, tpset)
      : stblTp0
  );
  const stblTp = (
    (al_equal(lang, "rust") && al_truthy(hasAllBounds))
      ? xarStblWithParamTys(stblTp1, params)
      : stblTp1
  );
  const tgenPy = xarPyTgen(tvars, bounds, env0, stbl, kw, null);
  const tgenTs = xarBrTgen(tvars, bounds, env0, stbl, kw, "ts", null);
  const tgenRs = xarBrTgen(tvars, bounds, env0, stbl, kw, "rust", null);
  const tgenBr = (al_equal(lang, "rust") ? tgenRs : tgenTs);
  const reqCmt = (
    (al_truthy(hasBounds) && al_equal(lang, "py") && al_truthy(xarMultiBoundP(bounds)))
      ? ("# requires: " + xarSanitizeComment(bnote, true) + "\n")
      : ""
  );
  const tmplAcc = (
    (tvars === null)
      ? null
      : (() => {
        const base = [("@template " + stringJoin(tvars, ", "))];
        if ((al_len(bnote) > 0n)) {
          return xarAppendFast(base, [("@requires " + xarSanitizeComment(bnote, true))]);
        } else {
          return base;
        }
      })()
  );
  const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEv(rest, evset);
  const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
  const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1] = xarBindDefunParamsKeepUsed(params, isMacro, env0, stblTp, lang);
  const reqs = xarAppendFast(paramReqs, reqs0);
  const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
  const retTy = (al_truthy(hasRet) ? xarRenderTypeIn(retTyExpr, lang, kw, env1, stblTp) : null);
  const uniqAll = (
    (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
      ? xarAppendFast(uniqPs, [("-> " + al_str(retTyExpr))])
      : uniqPs
  );
  const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : ((!(evars === null)) ? stringJoin(evars, " ") : null));
  const capTag = ((capS === null) ? null : [("@caps " + xarSanitizeComment(capS, true))]);
  const uniqTag = (
    (uniqAll === null)
      ? null
      : [("@unique " + xarSanitizeComment(stringJoin(uniqAll, ", "), true))]
  );
  const ensEnv = xarMakeEnsEnv(env1, lang);
  const decS = xarRenderDecreasesComments(decs, env1, stblTp, lang, null);
  const pstr = (al_equal(lang, "py") ? xarFmtPyParamsEx(pnames, ptypes, hasRest, null) : (al_equal(lang, "ts") ? xarFmtTsParamsEx(pnames, ptypes, hasRest, null) : (al_equal(lang, "rust") ? xarFmtRustParamsEx(pnames, ptypes, hasRest, null) : xarFmtJsParams(pnames, hasRest, null))));
  const locCmt = (al_truthy(inTraitImpl) ? "" : (al_truthy(isMacro) ? (al_equal(lang, "py") ? "# macro\n" : "// macro\n") : (al_truthy(isLocal) ? (al_equal(lang, "py") ? "# local\n" : "// local\n") : "")));
  if (al_equal(lang, "py")) {
    const capCmt = xarRenderCapComment(capS, "py");
    const uniqCmt = xarRenderUniqComment(uniqAll, "py");
    const retAnn = (al_truthy(hasRet) ? (" -> " + retTy) : "");
    const reqS = xarRenderContractAsserts(reqs, "requires", env1, stblTp, "py", null);
    const bstr = (
      (ens === null)
        ? xarRenderStmts(body, "ret", 1n, env1, stblTp, "py", null)
        : (xarRenderStmts(body, "result", 1n, env1, stblTp, "py", null) + xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "py", null) + "    return result\n")
    );
    return (locCmt + reqCmt + capCmt + uniqCmt + "def " + fnName + tgenPy + "(" + pstr + ")" + retAnn + ":\n" + decS + reqS + bstr + "\n");
  } else if (al_equal(lang, "js")) {
    const ctags = xarAppendFast(
      capTag,
      xarAppendFast(
        uniqTag,
        xarAppendFast(
          xarJsdocContractTags(reqs, "requires", env1, stblTp, "js", null),
          xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "js", null)
        )
      )
    );
    const jsdoc = xarJsJsdocTags(pnames, ptypes, hasRet, retTy, hasRest, ctags, tmplAcc);
    const bstr = xarRenderStmts(body, "ret", 1n, env1, stblTp, lang, null);
    return (locCmt + jsdoc + "function " + fnName + "(" + pstr + ") {\n" + decS + bstr + "}\n\n");
  } else if (al_equal(lang, "ts")) {
    const exp2 = ((al_truthy(isLocal) || al_truthy(inTraitImpl)) ? "" : "export ");
    const retAnn = (al_truthy(hasRet) ? retTy : "unknown");
    const ctags = xarAppendFast(
      capTag,
      xarAppendFast(
        uniqTag,
        xarAppendFast(
          xarJsdocContractTags(reqs, "requires", env1, stblTp, "ts", null),
          xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "ts", null)
        )
      )
    );
    const jsdoc = ((ctags === null) ? "" : ("/** " + xarSanitizeComment(stringJoin(ctags, " "), true) + " */\n"));
    const bstr = xarRenderStmts(body, "ret", 1n, env1, stblTp, lang, null);
    return (locCmt + jsdoc + exp2 + "function " + fnName + tgenBr + "(" + pstr + "): " + retAnn + " {\n" + decS + bstr + "}\n\n");
  } else {
    const capCmt = xarRenderCapComment(capS, "rust");
    const uniqCmt = xarRenderUniqComment(uniqAll, "rust");
    const pub = ((al_truthy(isLocal) || al_truthy(inTraitImpl)) ? "" : "pub ");
    const retAnn = (al_truthy(hasRet) ? retTy : "Val");
    const reqS = xarRenderContractAsserts(reqs, "requires", env1, stblTp, "rust", null);
    const bstr = (
      (ens === null)
        ? xarRenderStmts(body, "ret", 1n, env1, stblTp, "rust", null)
        : (() => {
          const resBind = (
            (tail(body) === null)
              ? ("    let result = " + xarIndentCont(xarRenderExpr(head(body), env1, stblTp, "rust"), "    ") + ";\n")
              : ("    let result = {\n" + xarRenderStmts(body, "ret", 2n, env1, stblTp, "rust", null) + "    };\n")
          );
          return (resBind + xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "rust", null) + "    result\n");
        })()
    );
    return (locCmt + reqCmt + capCmt + uniqCmt + pub + "fn " + fnName + tgenBr + "(" + pstr + ") -> " + retAnn + " {\n" + decS + reqS + bstr + "}\n\n");
  }
}

/**
 * Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
 * types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
 */
export function xarRenderDefunEnv(form: unknown, isLocal: unknown, env0: unknown, stbl: unknown, lang: unknown): unknown {
  return xarRenderDefunEnvEx(form, isLocal, null, env0, stbl, lang);
}

/**
 * Sanitize struct/variant field names and render their optional gradual types within the active
 * scope.
 */
export function xarPrepStructFieldsIn(fields: unknown, env: unknown, stbl: unknown, lang: unknown, kw: unknown, accN: unknown, accT: unknown): unknown {
  if ((fields === null)) {
    return [reverse(accN), reverse(accT)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(al_str(fsym), lang, kw);
    const fty = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    return xarPrepStructFieldsIn(tail(fields), env, stbl, lang, kw, cons(fnm, accN), cons(fty, accT));
  }
}

/** Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`). */
export function xarPascalTparams(tparams: unknown, kw: unknown, acc: unknown): unknown {
  if ((tparams === null)) {
    return reverse(acc);
  } else {
    return xarPascalTparams(tail(tparams), kw, cons(xarPascalIdent(head(tparams), kw), acc));
  }
}

/**
 * Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
 * interface, or Rust struct plus its `make_*` constructor.
 */
export function xarRenderDefstructEnv(form: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(snameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang);
  const tgenPy = ((tvars === null) ? "" : ("(Generic[" + stringJoin(tvars, ", ") + "])"));
  const tgenBr = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  const fields = xarStructFieldsCtx(form, stblTp, ((tpset === null) ? new Map() : tpset), xarEnvToModCtx(env));
  const [fnames, ftypes] = xarPrepStructFieldsIn(fields, env, stblTp, lang, kw, null, null);
  if (al_equal(lang, "py")) {
    const flines = (
      (fnames === null)
        ? "    pass\n"
        : xarPjtrMFmtFields(fnames, ftypes, "object", "    ", "\n", "", null)
    );
    return ("@dataclass(frozen=True)\nclass " + cname + tgenPy + ":\n" + flines + "\n");
  } else if (al_equal(lang, "js")) {
    const tmpl = ((tvars === null) ? "" : ("/** @template " + stringJoin(tvars, ", ") + " */\n"));
    const args = stringJoin(fnames, ", ");
    const assigns = xarJsStructAssigns(fnames, null);
    return (tmpl + "class " + cname + " {\n  constructor(" + args + ") {\n" + assigns + "    Object.freeze(this);\n  }\n}\n\n");
  } else if (al_equal(lang, "ts")) {
    const flines = xarPjtrMFmtFields(fnames, ftypes, "unknown", "  readonly ", ";\n", "", null);
    return ("export interface " + cname + tgenBr + " {\n" + flines + "}\n\n");
  } else {
    const flines = xarPjtrMFmtFields(fnames, ftypes, "Val", "    pub ", ",\n", "", null);
    return ("pub struct " + cname + tgenBr + " {\n" + flines + "}\n\n" + xarRustStructCtor(snameRaw, cname, tgenBr, fnames, ftypes, env, kw));
  }
}

/**
 * Emit the Rust `make_*` struct constructor (the counterpart of the Go and Erlang ones) so rendered
 * `(make-X ...)` calls resolve, skipping it when the program defines that function itself.
 */
export function xarRustStructCtor(snameRaw: unknown, cname: unknown, tgen: unknown, fnames: unknown, ftypes: unknown, env: unknown, kw: unknown): unknown {
  const makeRaw = ("make-" + snameRaw);
  if ((!(xarEnvRmap(env).get(makeRaw) === null))) {
    return "";
  } else {
    return ("pub fn " + xarSanitizeIdent(makeRaw, "rust", kw) + tgen + "(" + xarPjtrMFmtFields(fnames, ftypes, "Val", "", "", ", ", null) + ") -> " + cname + tgen + " {\n" + "    " + cname + " {" + ((fnames === null) ? "" : (" " + stringJoin(fnames, ", ") + " ")) + "}\n}\n\n");
  }
}

/**
 * Scoped symbol table and rendered spelling of a trait's type variable: inside a Rust trait it is
 * `Self`, every other target binds it to a PascalCase type parameter. Keep top-level `(fn ...)`
 * parameters as `impl Fn(...)` in Rust so trait declarations match their `impl` blocks.
 */
export function xarTraitTpStbl(tyvar: unknown, lang: unknown, kw: unknown, stbl: unknown): unknown {
  if (al_equal(tyvar, "")) {
    return [stbl, ""];
  } else {
    const tv = (al_equal(lang, "rust") ? "Self" : xarPascalIdent(tyvar, kw));
    return [xarStblWithTpset(stbl, mapPut(new Map(), tyvar, tv)), tv];
  }
}

/** Parameter type each target falls back to when a trait method header leaves a parameter untyped. */
export function xarTraitDfltTy(lang: string): string {
  if (al_equal(lang, "py")) {
    return "object";
  } else if (al_equal(lang, "rust")) {
    return "Val";
  } else if (al_equal(lang, "ts")) {
    return "unknown";
  } else {
    return "any";
  }
}

/**
 * Render one trait method header into `(values name params-str ret-str)` under the trait's scoped
 * type variable, so every target formats the same resolved signature.
 */
export function xarTraitMethodSig(d: unknown, env: unknown, stblTp: unknown, lang: unknown, kw: unknown): unknown {
  const [mraw, params, hasRet, ret] = xarTraitMethodParts(d);
  const [pn, pt] = xarPrepStructFieldsIn(params, env, stblTp, lang, kw, null, null);
  return [xarSanitizeIdent(mraw, lang, kw), xarPjtrMFmtFields(pn, pt, xarTraitDfltTy(lang), "", "", ", ", null), (al_truthy(hasRet) ? xarRenderTypeIn(ret, lang, kw, env, stblTp) : null)];
}

/** Check whether any expression in a proper list mentions `tyvar` inside a compound type. */
export function xarTyListMentionsSymP(xs: unknown, tyvar: string): boolean {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xarTyMentionsSymNestedP(head(xs), tyvar, null))) {
    return true;
  } else {
    return xarTyListMentionsSymP(tail(xs), tyvar);
  }
}

/**
 * Check whether a raw type expression mentions `tyvar` inside a compound type (not bare at top
 * level), the case where Rust requires `where Self: Sized` on a trait method item.
 */
export function xarTyMentionsSymNestedP(ty: unknown, tyvar: string, top: boolean): boolean {
  if (al_equal(tyvar, "")) {
    return null;
  } else if (symbolp(ty)) {
    if (al_truthy(top)) {
      return null;
    } else {
      const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
      return al_equal(nm, tyvar);
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const args = tail(ty);
      return al_or(
        (pairp(args) ? xarTyListMentionsSymP(head(args), tyvar) : null),
        () => (
          pairp(args)
            ? (pairp(tail(args)) ? xarTyMentionsSymNestedP(head(tail(args)), tyvar, null) : null)
            : null
        )
      );
    } else {
      return xarTyListMentionsSymP(tail(ty), tyvar);
    }
  } else if (pairp(ty)) {
    return xarTyListMentionsSymP(ty, tyvar);
  } else {
    return null;
  }
}

/** Check whether any parameter of a trait method header mentions `tyvar` inside a compound type. */
export function xarParamsMentionSymNestedP(params: unknown, tyvar: string): boolean {
  if ((!pairp(params))) {
    return null;
  } else {
    const [_ps, hasTy, ty] = xarSplitTypedItem(head(params));
    if ((al_truthy(hasTy) && al_truthy(xarTyMentionsSymNestedP(ty, tyvar, true)))) {
      return true;
    } else {
      return xarParamsMentionSymNestedP(tail(params), tyvar);
    }
  }
}

/**
 * True when a Rust trait method needs `where Self: Sized` because `Self` appears inside a compound
 * type such as `[Self; N]` or `impl Fn(Self, ...) -> R`.
 */
export function xarTraitMethodNeedsSizedP(d: unknown, tyvar: string): boolean {
  if (al_equal(tyvar, "")) {
    return null;
  } else {
    const [_m, params, hasRet, ret] = xarTraitMethodParts(d);
    return al_or(
      xarParamsMentionSymNestedP(params, tyvar),
      () => (al_truthy(hasRet) ? xarTyMentionsSymNestedP(ret, tyvar, true) : null)
    );
  }
}

/**
 * One-line note repeated on every rendered trait so a reviewer sees that dispatch is resolved at
 * compile time and costs nothing at run time.
 */
export function xarTraitNote(tname: string): string {
  return ("Alien trait " + tname + ": statically monomorphized, zero runtime dispatch.");
}

/**
 * Join one parameter's Wave-T9C constraints with a target separator, rendering each trait name in `env`
 * the way that target spells the trait itself.
 */
export function xarBoundsJoin(cs: unknown, env: unknown, stbl: unknown, kw: unknown, lang: string, sep: string, acc: XarStrlist): string {
  if ((cs === null)) {
    return stringJoin(reverse(acc), sep);
  } else {
    return xarBoundsJoin(tail(cs), env, stbl, kw, lang, sep, cons(xarTraitPascalIn(head(cs), env, stbl, kw, lang), acc));
  }
}

/**
 * Render a Python PEP 695 type-parameter list, carrying a single constraint as the parameter's bound
 * (Python has no intersection bound, so several constraints stay in the `requires` comment).
 */
export function xarPyTgen(tvars: unknown, bounds: unknown, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((tvars === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return ("[" + stringJoin(reverse(acc), ", ") + "]");
    }
  } else {
    const cs = ((bounds === null) ? null : head(bounds));
    return xarPyTgen(tail(tvars), ((bounds === null) ? null : tail(bounds)), env, stbl, kw, cons(
      (
        ((!(cs === null)) && (tail(cs) === null))
          ? (head(tvars) + ": " + xarTraitPascalIn(head(cs), env, stbl, kw, "py"))
          : head(tvars)
      ),
      acc
    ));
  }
}

/**
 * Render a TypeScript (`A extends Ord & Eq`) or Rust (`A: Ord + Eq`) angle-bracket type-parameter
 * list from the declaration's constraints.
 */
export function xarBrTgen(tvars: unknown, bounds: unknown, env: unknown, stbl: unknown, kw: unknown, lang: string, acc: XarStrlist): string {
  if ((tvars === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return ("<" + stringJoin(reverse(acc), ", ") + ">");
    }
  } else {
    const cs = ((bounds === null) ? null : head(bounds));
    const isTs = al_equal(lang, "ts");
    const txt = (
      (cs === null)
        ? head(tvars)
        : (head(tvars) + (al_truthy(isTs) ? " extends " : ": ") + xarBoundsJoin(cs, env, stbl, kw, lang, (al_truthy(isTs) ? " & " : " + "), null) + (al_truthy(isTs) ? "" : " + Clone"))
    );
    return xarBrTgen(tail(tvars), ((bounds === null) ? null : tail(bounds)), env, stbl, kw, lang, cons(txt, acc));
  }
}

/** Spell a declaration's constraints as `A: Ord, B: Show` in `env` for comment and JSDoc tags. */
export function xarBoundsNoteIn(tvars: unknown, bounds: unknown, env: unknown, stbl: unknown, kw: unknown, lang: string, acc: XarStrlist): string {
  if ((tvars === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const cs = ((bounds === null) ? null : head(bounds));
    return xarBoundsNoteIn(tail(tvars), ((bounds === null) ? null : tail(bounds)), env, stbl, kw, lang, (
      (cs === null)
        ? acc
        : cons((head(tvars) + ": " + xarBoundsJoin(cs, env, stbl, kw, lang, " + ", null)), acc)
    ));
  }
}

/** Spell a declaration's constraints as `A: Ord, B: Show` without module scope. */
export function xarBoundsNote(tvars: unknown, bounds: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  return xarBoundsNoteIn(tvars, bounds, null, stbl, kw, "py", acc);
}

/**
 * True when some parameter carries more than one constraint, the case Python and TypeScript explain
 * in a comment instead of a single bound.
 */
export function xarMultiBoundP(bounds: unknown): boolean {
  if ((bounds === null)) {
    return null;
  } else if (((!(head(bounds) === null)) && (!(tail(head(bounds)) === null)))) {
    return true;
  } else {
    return xarMultiBoundP(tail(bounds));
  }
}

/**
 * Emit `export let <m>: any;` stubs inside a TS trait's namespace when its forwarder will be
 * assigned from another module's namespace (`(a as any).show = ...`), ensuring the namespace is
 * instantiated at runtime and `<m>` is a declared member.
 */
export function xarTsExtFwdDecls(mlows: unknown, tkey: string, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((mlows === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const mlow = head(mlows);
    return xarTsExtFwdDecls(tail(mlows), tkey, stbl, kw, (
      al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl))
        ? cons(("export let " + xarSanitizeIdent(mlow, "ts", kw) + ": any;\n"), acc)
        : acc
    ));
  }
}

/**
 * Render a Wave-T9C `(trait (Ord a) ...)` declaration as a Python `Protocol`, a JSDoc typedef, a
 * TypeScript interface or a Rust trait, carrying Wave-T11 `:super` supertraits and default methods.
 */
export function xarRenderTraitEnv(f: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [traw, tyvar] = xarTraitHdr(f);
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const tkey = xarResolveTraitKeyEnv(traw, env, stbl);
  const tname = xarTraitPascalIn(traw, env, stbl, kw, lang);
  const ms = xarTraitMethods(f);
  const note = xarSanitizeComment(xarTraitNote(tname), true);
  const sups = xarMapList(
    xarTraitSuperRaws(f),
    ((r) => {
      return xarTraitPascalIn(r, env, stbl, kw, lang);
    })
  );
  const [stblTp0, tv] = xarTraitTpStbl(tyvar, lang, kw, stbl);
  const stblTp = mapPut(((stblTp0 === null) ? new Map() : stblTp0), "__cur_trait_form", f);
  const body = xarPjtrMTraitMethods(ms, tyvar, env, stblTp, lang, kw, null);
  const supApp = ((s) => {
    if (al_equal(tv, "")) {
      return s;
    } else {
      return (s + (al_equal(lang, "py") ? "[" : "<") + tv + (al_equal(lang, "py") ? "]" : ">"));
    }
  });
  const dcomp = xarTraitDefaultsCompanion(f, tname, env, stbl, lang, kw);
  if (al_equal(lang, "py")) {
    return ("# " + note + "\n" + "class " + tname + (al_equal(tv, "") ? "" : ("[" + tv + "]")) + "(" + ((sups === null) ? "" : (stringJoin(xarMapList(sups, supApp), ", ") + ", ")) + "Protocol):\n" + ((al_len(body) === 0n) ? "    pass\n" : body) + "\n");
  } else if (al_equal(lang, "js")) {
    return ("/**\n * " + note + "\n" + (al_equal(tv, "") ? "" : (" * @template " + tv + "\n")) + " * @typedef {Object} " + tname + "\n" + bytesConcat(
      xarMapList(
        sups,
        ((s) => {
          return (" * @see " + s + " supertrait: every " + tname + " impl also implements " + supApp(s) + "\n");
        })
      )
    ) + body + " */\n\n" + dcomp);
  } else if (al_equal(lang, "ts")) {
    const recs = xarTraitImplRecs(tkey, stbl);
    const lmod = ((recs === null) ? null : xarImplRecMod(xarListLast(recs)));
    const extDecls = (
      ((!(cm === null)) && (!(lmod === null)) && (!(al_equal(lmod, cm))))
        ? xarTsExtFwdDecls(xarTraitMethodLows(f, xarTraitImpls(tkey, stbl)), tkey, stbl, kw, null)
        : ""
    );
    return ("/** " + note + " */\n" + "export interface " + tname + (al_equal(tv, "") ? "" : ("<" + tv + " = unknown>")) + ((sups === null) ? "" : (" extends " + stringJoin(xarMapList(sups, supApp), ", "))) + " {\n" + body + "}\n\n" + dcomp + ((al_len(extDecls) === 0n) ? "" : (extDecls + "\n")));
  } else {
    const recs = xarTraitImplRecs(tkey, stbl);
    const fwd = (
      ((!(recs === null)) && (!(al_truthy(xarTraitHasImplInModP(cm, recs)))))
        ? xarRustTraitForwarders(tkey, env, stbl)
        : ""
    );
    return ("// " + note + "\n" + "pub trait " + tname + ((sups === null) ? "" : (": " + stringJoin(sups, " + "))) + " {\n" + body + "}\n\n" + fwd);
  }
}

/**
 * Identifier-safe label of an impl's concrete type resolved in `env`/`stbl` (`i64`, `m_pt`, `n_pt`),
 * keeping impl-record labels distinct across modules that implement one trait for same-named types.
 */
export function xarImplTyLabelIn(ty: unknown, env: unknown, stbl: unknown): string {
  return xarLabelIdent(xarTyExprLabelIn(ty, env, stbl));
}

/** Default method definition of trait method header `d` in the trait being rendered, or `nil`. */
export function xarTraitDfltOf(d: unknown, stbl: unknown): unknown {
  const tf = ((stbl === null) ? null : stbl.get("__cur_trait_form"));
  if ((tf === null)) {
    return null;
  } else {
    const mlow = stringDowncase(al_str(head(d)));
    return head(xarFilter(
      xarTraitDefaults(tf),
      ((x) => {
        return al_equal(stringDowncase(al_str(head(tail(x)))), mlow);
      })
    ));
  }
}

/**
 * Render a default method inside its trait: a Rust default trait method carrying the real body, or a
 * concrete Python `Protocol` method delegating to the shared default function.
 */
export function xarTraitDefaultMethodCode(d: unknown, dd: unknown, nm: string, ps: string, rt: unknown, env: unknown, stbl: unknown, lang: string, kw: unknown): string {
  const tf = stbl.get("__cur_trait_form");
  const params = head(tail(d));
  const args = stringJoin(
    xarMapList(
      xarParamSyms(xarStripRestMarker(params, null), null),
      ((p) => {
        return xarSanitizeIdent(al_str(p), lang, kw);
      })
    ),
    ", "
  );
  const [traw, _tv] = xarTraitHdr(tf);
  if (al_equal(lang, "py")) {
    return ("    def " + nm + "(self" + ((al_len(ps) === 0n) ? "" : (", " + ps)) + ")" + ((rt === null) ? "" : (" -> " + rt)) + ":\n" + "        return " + xarRenderExpr(xarTraitDefaultRef(tf, stringDowncase(al_str(head(tail(dd))))), env, stbl, lang) + "(" + args + ")\n");
  } else {
    return ("    fn " + nm + "(" + ps + ") -> " + ((rt === null) ? "Val" : rt) + " where Self: Sized + Clone {\n" + xarRustDefaultBody(tf, dd, env, stbl) + "    }\n");
  }
}

/**
 * Real body of a Rust default trait method: render the default itself with the trait's type
 * variable scoped as `Self`, bounded by the trait and its transitive supertraits, so every trait call
 * resolves through `Self::`; only the generated header line is dropped, the body is kept verbatim.
 */
export function xarRustDefaultBody(tf: unknown, dd: unknown, env: unknown, stbl: unknown): string {
  const [_traw, tyvar] = xarTraitHdr(tf);
  const lookup = ((tl) => {
    return xarTraitFormOf(tl, stbl);
  });
  const st0 = mapDel(mapDel(stbl, "__cur_trait_form"), "__cur_tpset");
  const st1 = (
    al_equal(tyvar, "")
      ? mapPut(st0, "__in_trait_impl", true)
      : mapPut(mapPut(mapPut(st0, "__outer_tparams", [xarTraitSelfBound(tf, head(tail(head(tail(tf)))), lookup)]), "__outer_tp_names", mapPut(new Map(), tyvar, "Self")), "__in_trait_impl", true)
  );
  const code = xarRenderDefunEnv(cons(sym("def"), tail(dd)), null, env, st1, "rust");
  const open = stringFind(code, " {\n", 0n);
  const inner = ((open < 0n) ? "" : xarTrimTrailingBlank(al_sub(code, al_wrap((open + 3n)), al_len(code))));
  const n = al_len(inner);
  const inner2 = (
    ((n >= 2n) && al_equal(al_sub(inner, al_wrap((n - 2n)), n), "}\n"))
      ? al_sub(inner, 0n, al_wrap((n - 2n)))
      : inner
  );
  return xarIndentBlock(inner2, "    ");
}

/**
 * Companion object listing a trait's default methods in JavaScript and TypeScript, the base an impl
 * that omits a method reaches through its stub (TypeScript lists only defaults homed in the trait's own
 * namespace, since a module-private function in another namespace is not visible there).
 */
export function xarTraitDefaultsCompanion(f: unknown, tname: string, env: unknown, stbl: unknown, lang: string, kw: unknown): string {
  const ds = xarFilter(
    xarTraitDefaults(f),
    ((d) => {
      return al_bool((!(al_equal(lang, "ts") &&
        (stringFind(al_str(xarTraitDefaultRef(f, stringDowncase(al_str(head(tail(d)))))), "/", 0n) >= 0n))));
    })
  );
  if ((ds === null)) {
    return "";
  } else {
    const [traw, _tv] = xarTraitHdr(f);
    const tlow = stringDowncase(traw);
    const ents = stringJoin(
      xarMapList(
        ds,
        ((d) => {
          const ml = stringDowncase(al_str(head(tail(d))));
          return (xarSanitizeIdent(ml, lang, kw) + ": " + xarRenderExpr(xarTraitDefaultRef(f, ml), env, stbl, lang));
        })
      ),
      ", "
    );
    if (al_equal(lang, "ts")) {
      return ("/** Default methods of " + tname + ": an impl omitting one forwards here. */\n" + "export const " + xarT11Fresh((tname + "Defaults"), stbl) + " = { " + ents + " } as const;\n\n");
    } else {
      return ("/** Default methods of " + tname + ": an impl omitting one forwards here. */\n" + "const " + xarT11Fresh((tname + "Defaults"), stbl) + " = Object.freeze({ " + ents + " });\n\n");
    }
  }
}

/**
 * Identifier-safe label of an impl's concrete type (`i64`, `point`, `list_i64`), the stem that keeps
 * several impls of one trait distinct in every target namespace.
 */
export function xarImplTyLabel(ty: unknown): string {
  return xarLabelIdent(xarTyExprLabel(ty));
}

/** Name of the object, class or dictionary one impl renders to (`Ord_i64`, `M__Ord_i64`, `A__Show_m_pt`). */
export function xarImplLabelIn(tkey: string, tname: string, ty: unknown, env: unknown, stbl: unknown, kw: unknown, lang: string): string {
  const tmod = xarKeyMod(tkey);
  const tbase = xarKeyBase(tkey);
  const stem = (
    (al_equal(lang, "ts") && (!(tmod === null)) && (!(al_equal(xarEnvCurmod(env), tmod))))
      ? (() => {
        const hit = ((stbl === null) ? null : stbl.get(("__trait_pascal_" + tkey)));
        const pbase = xarFixIdentHead(((hit === null) ? xarPascalLoop(tbase, 0n, al_len(tbase), true, null) : hit), kw);
        return xarFixIdentHead((xarModPascalPfx(tmod, kw) + "__" + pbase), kw);
      })()
      : tname
  );
  return xarT11Fresh((stem + "_" + xarImplTyLabelIn(ty, env, stbl)), stbl);
}

/**
 * TypeScript getters exposing the supertrait methods an impl object owes its declared `extends`
 * interface: each reads the same type's supertrait impl object (or factory call) lazily, so the object
 * type-checks against `Sub<T>` regardless of declaration order.
 */
export function xarTsSuperGetters(f: unknown, tf: unknown, ty: unknown, tpset: unknown, env: unknown, stbl: unknown, kw: unknown): XarStrlist {
  const lab = xarTyExprLabel(ty);
  const lookup = ((tl) => {
    return xarTraitFormOf(tl, stbl);
  });
  return xarTsSuperGettersLoop(xarTraitSuperClosure(tf, lookup), lab, tpset, env, stbl, kw, null);
}

/**
 * Accumulate getters per supertrait of `xar-ts-super-getters`, resolving each supertrait and its
 * impl through `env` so a module-scoped supertrait is found under its canonical key.
 */
// local
function xarTsSuperGettersLoop(raws: unknown, lab: string, tpset: unknown, env: unknown, stbl: unknown, kw: unknown, acc: unknown): unknown {
  if ((raws === null)) {
    return reverse(acc);
  } else {
    const r = head(raws);
    const skey = xarResolveTraitKeyEnv(r, env, stbl);
    const sf = xarTraitFormOf(skey, stbl);
    const hit = head(xarFilter(
      xarTraitImpls(skey, stbl),
      ((i) => {
        const [_t, ity] = xarImplHdr(i);
        return al_equal(xarTyExprLabel(ity), lab);
      })
    ));
    if (((sf === null) || (hit === null))) {
      return xarTsSuperGettersLoop(tail(raws), lab, tpset, env, stbl, kw, acc);
    } else {
      const [_t, ity] = xarImplHdr(hit);
      const cs = xarImplCons(hit);
      const obj0 = xarImplLabelIn(skey, xarTraitPascalIn(r, env, stbl, kw, "ts"), ity, env, stbl, kw, "ts");
      const obj = (
        (cs === null)
          ? obj0
          : (obj0 + "<" + stringJoin(
            xarMapList(
              cs,
              ((c) => {
                const v = stringDowncase(al_str(head(c)));
                return al_map_get_or(tpset, v, xarPascalIdent(v, kw));
              })
            ),
            ", "
          ) + ">()")
      );
      const gets = xarMapList(
        xarTraitMethods(sf),
        ((d) => {
          const m = xarSanitizeIdent(stringDowncase(al_str(head(d))), "ts", kw);
          return ("get " + m + "() { return " + obj + "." + m + "; }");
        })
      );
      return xarTsSuperGettersLoop(tail(raws), lab, tpset, env, stbl, kw, xarRevAppend(gets, acc));
    }
  }
}

/**
 * Render the member definitions of an impl as ordinary top-level functions under their per-impl
 * names, which every target without overloading calls through.
 */
export function xarRenderImplBodies(ds: unknown, env: unknown, stbl: unknown, lang: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarRenderImplBodies(tail(ds), env, stbl, lang, cons(xarRenderDefunEnv(head(ds), null, env, stbl, lang), acc));
  }
}

/**
 * Render the Rust `impl Trait for Type` items by emitting each member inside the block with its
 * source name, so calls through the trait bound resolve to these associated functions.
 */
export function xarRenderImplRustItems(ds: unknown, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((ds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const code = xarRenderDefunEnv(head(ds), null, env, mapPut(stbl, "__in_trait_impl", true), "rust");
    return xarRenderImplRustItems(tail(ds), env, stbl, cons(xarIndentBlock(code, "    "), acc));
  }
}

/** Rendered name of one per-impl function defined in `imod`, as referenced from `emit-mod`. */
export function xarImplFnNameFor(raw: string, imod: unknown, emitMod: unknown, lang: string, kw: unknown): string {
  const base = xarSanitizeIdent(raw, lang, kw);
  if ((al_truthy(xarStrEq2(lang, "py", "js")) && (!(imod === null)))) {
    return xarFixIdentHead((xarModFlatPfx(imod, lang, kw) + "__" + base), kw);
  } else if ((al_equal(lang, "ts") && (!(imod === null)) && (!(al_equal(imod, emitMod))))) {
    return (xarFmtModPath(imod, "ts", kw) + "." + base);
  } else {
    return base;
  }
}

/**
 * Rust items of one impl: user members only (an inherited default is reached through the trait's
 * own default method); a parameterized impl's type parameters are scoped and bounded around each
 * member without being redeclared on it, since the `impl<...>` line declares them.
 */
export function xarRenderImplRustItemsOf(f: unknown, env: unknown, stbl: unknown): string {
  const cs = xarImplCons(f);
  const ds = xarFilter(
    xarImplMembers(f),
    ((d) => {
      return al_bool((!(al_truthy(xarImplMemberStubP(f, d)))));
    })
  );
  const st = ((cs === null) ? stbl : mapPut(((stbl === null) ? new Map() : stbl), "__outer_tparams", cs));
  return xarRenderImplRustItems(ds, env, st, null);
}

/** Entries of a TypeScript impl object: lazy supertrait getters, then the impl's own members. */
export function xarTsImplEntries(f: unknown, ty: unknown, tbl: unknown, tpset: unknown, env: unknown, stbl: unknown, kw: unknown): string {
  const [traw, _ty] = xarImplHdr(f);
  const tf = xarTraitFormOf(xarResolveTraitKeyEnv(traw, env, stbl), stbl);
  const gets = ((tf === null) ? null : xarTsSuperGetters(f, tf, ty, tpset, env, stbl, kw));
  const own = ((tbl === null) ? null : [xarImplObjEntries(tbl, null)]);
  return stringJoin(xarAppendFast(gets, own), ", ");
}

/** Lowercased type-parameter names of a parameterized impl mapped to their rendered names. */
export function xarImplTpsetOf(tvars: unknown, f: unknown): unknown {
  return xarImplTpsetLoop(xarImplCons(f), tvars, new Map());
}

/**
 * Rendered type-parameter names and constraint lists of a parameterized impl, plus the symbol table
 * that resolves those parameters while its type and members render.
 */
export function xarImplTparams(f: unknown, stbl: unknown, lang: string, kw: unknown): unknown {
  const cs = xarImplCons(f);
  const tvars = xarMapList(
    cs,
    ((c) => {
      return xarPascalIdent(stringDowncase(al_str(head(c))), kw);
    })
  );
  const bounds = xarMapList(
    cs,
    ((c) => {
      return xarMapList(
        tail(c),
        ((b) => {
          return stringDowncase(al_str(b));
        })
      );
    })
  );
  const tpset = xarImplTpsetLoop(cs, tvars, new Map());
  return [tvars, bounds, ((cs === null) ? stbl : xarStblWithTpset(stbl, tpset))];
}

/** Map each lowercased impl type parameter to its rendered name. */
// local
function xarImplTpsetLoop(cs: unknown, tvars: unknown, m: unknown): unknown {
  if (((cs === null) || (tvars === null))) {
    return m;
  } else {
    return xarImplTpsetLoop(tail(cs), tail(tvars), mapPut(m, stringDowncase(al_str(head(head(cs)))), head(tvars)));
  }
}

/**
 * Rendered name of one per-impl function in a target, resolved through the active scope so a trait
 * inside an inline module gets the same flattened module prefix its definitions carry.
 */
export function xarImplFnName(raw: string, env: unknown, stbl: unknown, lang: unknown, kw: unknown): string {
  const cm = ((env === null) ? null : xarEnvCurmod(env));
  return xarImplFnNameFor(raw, cm, cm, lang, kw);
}

/** Pair every impl member with its canonical per-impl function name in `env` for the impl dictionary. */
export function xarImplMemberNamesIn(f: unknown, tkey: string, env: unknown, lang: unknown, kw: unknown): XarStrlist {
  const [_traw, ty] = xarImplHdr(f);
  const cm = ((env === null) ? null : xarEnvCurmod(env));
  const base = xarImplBaseRawIn(tkey, cm, ty);
  return xarMapList(
    xarImplMembers(f),
    ((d) => {
      return xarImplFnNameFor((base + "-" + stringDowncase(xarImplMemberName(d))), cm, cm, lang, kw);
    })
  );
}

/**
 * Format the `cmp: ord_i64_cmp` style member table one impl exposes, the shared body of the Python
 * class, the frozen JavaScript object and the TypeScript dictionary.
 */
export function xarImplMemberTable(ds: unknown, nms: unknown, lang: unknown, kw: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return reverse(acc);
  } else {
    const mn = xarSanitizeIdent(stringDowncase(xarImplMemberName(head(ds))), lang, kw);
    return xarImplMemberTable(tail(ds), tail(nms), lang, kw, cons(cons(mn, head(nms)), acc));
  }
}

/** Emit Python `name = staticmethod(fn)` bindings for one impl. */
export function xarImplPyBinds(tbl: unknown, acc: XarStrlist): string {
  if ((tbl === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarImplPyBinds(tail(tbl), cons(("    " + head(head(tbl)) + " = staticmethod(" + tail(head(tbl)) + ")\n"), acc));
  }
}

/** Emit `name: fn` object entries for one impl (JavaScript and TypeScript). */
export function xarImplObjEntries(tbl: unknown, acc: XarStrlist): string {
  if ((tbl === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarImplObjEntries(tail(tbl), cons((head(head(tbl)) + ": " + tail(head(tbl))), acc));
  }
}

/**
 * True when `f` is the last registered impl of its trait, the point at which the monomorphic
 * forwarders covering every impl can be emitted.
 */
export function xarImplIsLastP(f: unknown, impls: unknown): boolean {
  if ((impls === null)) {
    return true;
  } else if ((tail(impls) === null)) {
    return al_equal(f, head(impls));
  } else {
    return xarImplIsLastP(f, tail(impls));
  }
}

/**
 * True when every byte of a rendered type name is identifier-safe, the condition for using it in a
 * generated `isinstance` or `instanceof` test.
 */
export function xarIdentLikeP(s: string): boolean {
  return (
    al_bool((al_len(s) > 0n)) &&
    (al_equal(s, xarLabelIdent(s)) && al_bool((!((al_at(s, 0n) >= 48n) && (al_at(s, 0n) <= 57n)))))
  );
}

/**
 * Clone the identifier arguments of a Rust call that goes through a trait bound: an Alien value
 * stays usable after it is passed, while Rust would move it out of the caller.
 */
export function xarRustCloneBoundArgs(vals: unknown, acc: XarStrlist): XarStrlist {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    return xarRustCloneBoundArgs(tail(vals), cons((al_truthy(xarIdentLikeP(head(vals))) ? (head(vals) + ".clone()") : head(vals)), acc));
  }
}

/** Head label of a concrete impl type (`i64`, `list`, `point`), the part a runtime test keys on. */
export function xarTyHeadLabel(ty: unknown): string {
  if (symbolp(ty)) {
    return stringDowncase(al_str(ty));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    return stringDowncase(al_str(head(ty)));
  } else {
    return "";
  }
}

/**
 * Extract the lowercased element type head of a parameterized container (`(vec i64 3)` -> `"i64"`),
 * or `""` when untyped or not a sequence container.
 */
export function xarTyElemHead(ty: unknown): string {
  if ((pairp(ty) && symbolp(head(ty)) && pairp(tail(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    if ((al_equal(hn, "vec") || al_equal(hn, "pvec") || al_equal(hn, "list"))) {
      return xarTyHeadLabel(head(tail(ty)));
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/**
 * Append a Python first-element type check for typed sequence containers so `(vec i64 4)` and
 * `(f64-vec 4)` stay disjoint regardless of impl declaration order.
 */
export function xarPyElemGuard(base: string, vn: string, elem: string): string {
  if (al_equal(elem, "f64")) {
    return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], float))");
  } else if (al_equal(elem, "i64")) {
    return (base + " and (len(" + vn + ") == 0 or (isinstance(" + vn + "[0], int) and not isinstance(" + vn + "[0], bool)))");
  } else if (al_equal(elem, "str")) {
    return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], str))");
  } else if (al_equal(elem, "bool")) {
    return (base + " and (len(" + vn + ") == 0 or " + vn + "[0] is None or isinstance(" + vn + "[0], bool))");
  } else if (al_equal(elem, "sym")) {
    return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], _AlSym))");
  } else {
    return base;
  }
}

/** Append an optional length guard for sized vector types in Python, JS, and TS dispatchers. */
export function xarImplLenGuard(base: string, vn: string, vlen: bigint, lang: string): string {
  if ((vlen < 0n)) {
    return base;
  } else if (al_equal(lang, "py")) {
    return (base + " and len(" + vn + ") == " + al_str(vlen));
  } else {
    return (base + " && " + vn + ".length === " + al_str(vlen));
  }
}

/**
 * Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
 * ADT key in `stbl` (handling current module, import aliases, and unqualified imports), or `nil`.
 */
export function xarImplResolveTkey(tlab: string, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (al_len(tlab) === 0n))) {
    return null;
  } else {
    const n = al_len(tlab);
    const sl = xarLastSlashLoop(tlab, 0n, n, -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(tlab, 0n, sl));
      const meml = stringDowncase(al_sub(tlab, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      const qk = (tm + "/" + meml);
      if ((stbl.has(("__is_struct_" + qk)) || stbl.has(("__adt_vraws_" + qk)))) {
        return qk;
      } else {
        return null;
      }
    } else {
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      const uq = ((env === null) ? null : xarEnvUnqual(env));
      const tm = ((uq === null) ? null : uq.get(tlab));
      const ck = ((cm === null) ? null : (cm + "/" + tlab));
      const uk = ((tm === null) ? null : (tm + "/" + tlab));
      if (((!(ck === null)) && (stbl.has(("__is_struct_" + ck)) || stbl.has(("__adt_vraws_" + ck))))) {
        return ck;
      } else if (((!(uk === null)) && (stbl.has(("__is_struct_" + uk)) || stbl.has(("__adt_vraws_" + uk))))) {
        return uk;
      } else if ((stbl.has(("__is_struct_" + tlab)) || stbl.has(("__adt_vraws_" + tlab)))) {
        return tlab;
      } else {
        return null;
      }
    }
  }
}

/** Recognize primitive JS/TS type keywords that are never valid right-hand operands of `instanceof`. */
export function xarJsPrimTynameP(s: string): boolean {
  return (
    al_equal(s, "string") ||
    (
      al_equal(s, "number") ||
      (
        al_equal(s, "boolean") ||
        (
          al_equal(s, "bigint") ||
          (
            al_equal(s, "symbol") ||
            (
              al_equal(s, "object") ||
              (
                al_equal(s, "unknown") ||
                (
                  al_equal(s, "any") ||
                  (
                    al_equal(s, "void") ||
                    (al_equal(s, "never") || (al_equal(s, "null") || al_equal(s, "undefined")))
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
 * Extract the declaring module prefix of a resolved struct/ADT key (`geo/color` -> `"geo"`),
 * returning `nil` for top-level types (including bar-escaped slash names like `|V/a|`).
 */
export function xarTkeyMod(tkey: string, stbl: unknown): unknown {
  const sl = xarLastSlashLoop(tkey, 0n, al_len(tkey), -1n);
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < al_len(tkey)) &&
    al_truthy(xarModHasTypeP(al_sub(tkey, 0n, sl), al_sub(tkey, al_wrap((sl + 1n)), al_len(tkey)), stbl)))) {
    return al_sub(tkey, 0n, sl);
  } else {
    return null;
  }
}

/** Render the Python class names of one ADT's variants for an `isinstance(x, (...))` guard. */
export function xarPyAdtVariantNames(vraws: unknown, tmod: unknown, env: unknown, stbl: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(vraws))) {
    return reverse(acc);
  } else {
    const vraw = head(vraws);
    const qname = ((tmod === null) ? vraw : (tmod + "/" + vraw));
    const nm = xarLookupPascalIn(qname, env, stbl, kw, "py");
    return xarPyAdtVariantNames(tail(vraws), tmod, env, stbl, kw, cons(nm, acc));
  }
}

/**
 * Build a JS/TS tag-discriminant test checking `vn.<dtag> === "<Variant>"` across every variant
 * of a declared ADT, honoring flattened module tags in JS and namespace-local tags in TS.
 */
export function xarJsAdtTagChecks(vraws: unknown, tmod: unknown, vn: string, dtag: string, lang: string, env: unknown, stbl: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(vraws))) {
    return reverse(acc);
  } else {
    const vraw = head(vraws);
    const cname = (
      al_equal(lang, "ts")
        ? (() => {
          const qlow = ((tmod === null) ? stringDowncase(vraw) : (tmod + "/" + stringDowncase(vraw)));
          const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + qlow)));
          const base = ((hit === null) ? xarPascalLoop(vraw, 0n, al_len(vraw), true, null) : hit);
          return xarFixIdentHead(base, kw);
        })()
        : xarLookupPascalIn(((tmod === null) ? vraw : (tmod + "/" + vraw)), env, stbl, kw, lang)
    );
    return xarJsAdtTagChecks(tail(vraws), tmod, vn, dtag, lang, env, stbl, kw, cons((vn + "." + dtag + " === \"" + cname + "\""), acc));
  }
}

/** Lexicographical byte-order less-than comparison on strings, used to canonicalize TS struct field sets. */
export function xarStrLtLoop(a: string, b: string, i: bigint): boolean {
  if ((i >= al_len(b))) {
    return null;
  } else if ((i >= al_len(a))) {
    return true;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xarStrLtLoop(a, b, al_wrap((i + 1n)));
  }
}

/** Insert a string into an ascending-sorted list without duplicates. */
export function xarStrInsertSorted(s: string, xs: unknown): unknown {
  if ((xs === null)) {
    return [s];
  } else if (al_equal(s, head(xs))) {
    return xs;
  } else if (al_truthy(xarStrLtLoop(s, head(xs), 0n))) {
    return cons(s, xs);
  } else {
    return cons(head(xs), xarStrInsertSorted(s, tail(xs)));
  }
}

/** Sort and deduplicate the sanitized TypeScript field names of a declared struct. */
export function xarTsSortFieldNames(fnames: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(fnames))) {
    return acc;
  } else {
    const raw = (symbolp(head(fnames)) ? al_str(head(fnames)) : head(fnames));
    const fnm = xarSanitizeIdent(raw, "ts", kw);
    return xarTsSortFieldNames(tail(fnames), kw, xarStrInsertSorted(fnm, acc));
  }
}

/**
 * Canonical sorted field-name set signature for a TypeScript struct entry (or `nil` for non-structs),
 * used to detect indistinguishable structural interfaces across multi-impl trait dispatchers.
 */
export function xarTsEntryStructSig(e: unknown, env: unknown, stbl: unknown): unknown {
  const eenv = al_vec_get_or(e, 5n, env);
  const tlab = al_at(e, 1n);
  const tkey = xarImplResolveTkey(tlab, eenv, stbl);
  if (((!(tkey === null)) && stbl.has(("__is_struct_" + tkey)))) {
    const kw = ((eenv === null) ? null : xarEnvKw(eenv));
    const fnames = stbl.get(tkey);
    const sorted = xarTsSortFieldNames(fnames, kw, null);
    return ("S:" + stringJoin(sorted, ","));
  } else {
    return null;
  }
}

/**
 * Map each TypeScript struct field-set signature across `entries` to the list of struct type names
 * sharing that exact structural shape.
 */
export function xarTsCollectStructSigs(entries: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((!pairp(entries))) {
    return acc;
  } else {
    const e = head(entries);
    const sig = xarTsEntryStructSig(e, env, stbl);
    return xarTsCollectStructSigs(tail(entries), env, stbl, ((sig === null) ? acc : mapPut(acc, sig, cons(al_at(e, 2n), al_map_get_or(acc, sig, null)))));
  }
}

/**
 * Partition TypeScript forwarder entries into unambiguous entries and deduplicated ambiguous struct
 * field-set groups `(vec representative-entry type-names)` so colliding structs never dispatch silently.
 */
export function xarTsSplitAmbigStructs(entries: unknown, sigmap: unknown, env: unknown, stbl: unknown, seen: unknown, accOk: unknown, accAmb: unknown): unknown {
  if ((!pairp(entries))) {
    return [reverse(accOk), reverse(accAmb)];
  } else {
    const e = head(entries);
    const sig = xarTsEntryStructSig(e, env, stbl);
    const hit = ((sig === null) ? null : sigmap.get(sig));
    const isAmb = (pairp(hit) && pairp(tail(hit)));
    if ((!al_truthy(isAmb))) {
      return xarTsSplitAmbigStructs(tail(entries), sigmap, env, stbl, seen, cons(e, accOk), accAmb);
    } else if (seen.has(sig)) {
      return xarTsSplitAmbigStructs(tail(entries), sigmap, env, stbl, seen, accOk, accAmb);
    } else {
      return xarTsSplitAmbigStructs(tail(entries), sigmap, env, stbl, mapPut(seen, sig, true), accOk, cons([e, reverse(hit)], accAmb));
    }
  }
}

/** Emit fail-closed TypeScript guards for struct impls sharing identical erased field-name sets. */
export function xarTsAmbigClauses(nm: string, ambigs: unknown, vn: string, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((!pairp(ambigs))) {
    return bytesConcat(reverse(acc));
  } else {
    const g = head(ambigs);
    const e = al_at(g, 0n);
    const eenv = al_vec_get_or(e, 5n, env);
    const names = stringJoin(al_at(g, 1n), ", ");
    const test = xarImplTypeTestEx(al_at(e, 1n), al_at(e, 3n), al_at(e, 4n), vn, "ts", al_at(e, 2n), eenv, stbl);
    const msg = xarEscapeStr(("ambiguous TypeScript struct dispatch for " + nm + ": " + names + " share identical fields (Alien resolves this statically)"));
    return xarTsAmbigClauses(nm, tail(ambigs), vn, env, stbl, cons(("  if (" + test + ") {\n    throw new Error(" + msg + ");\n  }\n"), acc));
  }
}

/** Build TypeScript `"field" in x` property checks for every field of a declared struct interface. */
export function xarTsStructInChecks(fnames: unknown, vn: string, kw: unknown, acc: unknown): unknown {
  if ((!pairp(fnames))) {
    return reverse(acc);
  } else {
    const raw = (symbolp(head(fnames)) ? al_str(head(fnames)) : head(fnames));
    const fnm = xarSanitizeIdent(raw, "ts", kw);
    return xarTsStructInChecks(tail(fnames), vn, kw, cons(("\"" + fnm + "\" in " + vn), acc));
  }
}

/**
 * Runtime test a dispatching forwarder uses for one impl's concrete type (including primitives,
 * symbols, nil-inclusive booleans, structs, ADTs, primitive vectors, maps, and length-indexed
 * vectors), or `""` when the type has no cheap test and becomes the fallback clause.
 */
export function xarImplTypeTestEx(tlab: string, vlen: bigint, elem: string, vn: string, lang: string, tystr: string, env: unknown, stbl: unknown): string {
  const kw = ((env === null) ? null : xarEnvKw(env));
  const tkey = xarImplResolveTkey(tlab, env, stbl);
  const vraws = ((tkey === null) ? null : stbl.get(("__adt_vraws_" + tkey)));
  const isStruct_2 = (al_bool((!(tkey === null))) && al_bool(stbl.has(("__is_struct_" + tkey))));
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPjtrMStrIn(tlab, "int", "num", "number"))) {
      if (al_truthy(xarStrEq2(tlab, "num", "number"))) {
        return ("isinstance(" + vn + ", (int, float)) and not isinstance(" + vn + ", bool)");
      } else {
        return ("isinstance(" + vn + ", int) and not isinstance(" + vn + ", bool)");
      }
    } else if (al_truthy(xarPjtrMStrIn(tlab, "bool", "i64", "f64", "str", "sym", "map"))) {
      return xarPjtrMStrCase(
        tlab,
        "bool"(("(" + vn + " is None or isinstance(" + vn + ", bool))")),
        "i64"(("isinstance(" + vn + ", int) and not isinstance(" + vn + ", bool)")),
        "f64"(("isinstance(" + vn + ", float)")),
        "str"(("isinstance(" + vn + ", str)")),
        "sym"(("isinstance(" + vn + ", _AlSym)")),
        else_(("isinstance(" + vn + ", dict)"))
      );
    } else if (al_truthy(xarPjtrMStrIn(tlab, "f64-vec", "f32-vec"))) {
      return xarPyElemGuard(xarImplLenGuard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, "f64");
    } else if (al_truthy(xarPjtrMStrIn(tlab, "i64-vec", "i32-vec", "u8-vec"))) {
      return xarPyElemGuard(xarImplLenGuard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, "i64");
    } else if (al_truthy(xarPjtrMStrIn(tlab, "list", "vec", "pvec"))) {
      return xarPyElemGuard(xarImplLenGuard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, elem);
    } else if ((!(vraws === null))) {
      const tmod = xarTkeyMod(tkey, stbl);
      const cls = xarPyAdtVariantNames(vraws, tmod, env, stbl, kw, null);
      if ((cls === null)) {
        return "";
      } else if ((tail(cls) === null)) {
        return ("isinstance(" + vn + ", " + head(cls) + ")");
      } else {
        return ("isinstance(" + vn + ", (" + stringJoin(cls, ", ") + "))");
      }
    } else if (al_truthy(xarIdentLikeP(tystr))) {
      return ("isinstance(" + vn + ", " + tystr + ")");
    } else {
      return "";
    }
  } else if (al_truthy(xarPjtrMStrIn(tlab, "int", "num", "number"))) {
    if (al_truthy(xarStrEq2(tlab, "num", "number"))) {
      return ("(typeof " + vn + " === \"bigint\" || typeof " + vn + " === \"number\")");
    } else {
      return ("typeof " + vn + " === \"bigint\"");
    }
  } else if (al_truthy(xarPjtrMStrIn(tlab, "bool", "i64", "f64", "str", "sym", "map"))) {
    return xarPjtrMStrCase(
      tlab,
      "bool"(("(" + vn + " === null || typeof " + vn + " === \"boolean\")")),
      "i64"(("typeof " + vn + " === \"bigint\"")),
      "f64"(("typeof " + vn + " === \"number\"")),
      "str"(("typeof " + vn + " === \"string\"")),
      "sym"(("typeof " + vn + " === \"symbol\"")),
      else_((vn + " instanceof Map"))
    );
  } else if (al_truthy(xarPjtrMStrIn(tlab, "f64-vec", "f32-vec", "i32-vec", "u8-vec"))) {
    const ct = xarPjtrMStrCase(
      tlab,
      "f64-vec"("Float64Array"),
      "f32-vec"("Float32Array"),
      "i32-vec"("Int32Array"),
      else_("Uint8Array")
    );
    return xarImplLenGuard((vn + " instanceof " + ct), vn, vlen, lang);
  } else if (al_truthy(xarPjtrMStrIn(tlab, "i64-vec", "list", "vec", "pvec"))) {
    return xarImplLenGuard(("Array.isArray(" + vn + ")"), vn, vlen, lang);
  } else if ((!(vraws === null))) {
    const tmod = xarTkeyMod(tkey, stbl);
    const dtag = al_map_get_or(stbl, ("__adt_dtag_" + tkey), "tag");
    const chks = xarJsAdtTagChecks(vraws, tmod, vn, dtag, lang, env, stbl, kw, null);
    if ((chks === null)) {
      return "";
    } else if ((tail(chks) === null)) {
      return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && " + head(chks) + ")");
    } else {
      return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && (" + stringJoin(chks, " || ") + "))");
    }
  } else if ((al_equal(lang, "ts") && al_truthy(isStruct_2))) {
    const fnames = stbl.get(tkey);
    const inchks = xarTsStructInChecks(fnames, vn, kw, null);
    const nf = xarProperListLen(fnames);
    if ((inchks === null)) {
      return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && !Array.isArray(" + vn + ") && !(" + vn + " instanceof Map) && Object.keys(" + vn + ").length === 0)");
    } else {
      return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && !Array.isArray(" + vn + ") && " + stringJoin(inchks, " && ") + " && Object.keys(" + vn + ").length === " + al_str(nf) + ")");
    }
  } else if ((al_equal(lang, "js") &&
    al_truthy(xarIdentLikeP(tystr)) &&
    (!al_truthy(xarJsPrimTynameP(tystr))))) {
    return (vn + " instanceof " + tystr);
  } else {
    return "";
  }
}

/** Split dispatcher entries into those carrying a cheap runtime test and those without one. */
export function xarSplitTestable(entries: unknown, lang: string, vn: string, env: unknown, stbl: unknown, accT: unknown, accU: unknown): unknown {
  if ((entries === null)) {
    return [reverse(accT), reverse(accU)];
  } else {
    const e = head(entries);
    const eenv = al_vec_get_or(e, 5n, env);
    const tst = xarImplTypeTestEx(al_at(e, 1n), al_at(e, 3n), al_at(e, 4n), vn, lang, al_at(e, 2n), eenv, stbl);
    if ((al_len(tst) === 0n)) {
      return xarSplitTestable(tail(entries), lang, vn, env, stbl, accT, cons(e, accU));
    } else {
      return xarSplitTestable(tail(entries), lang, vn, env, stbl, cons(e, accT), accU);
    }
  }
}

/**
 * Order dispatcher entries so every testable impl is checked before the single untestable impl that
 * becomes the catch-all clause (a catch-all must never shadow a guarded one), with a `num` impl tested
 * after the `int`/`i64`/`f64` impls whose values it also accepts.
 */
export function xarOrderEntries(entries: unknown, lang: string, vn: string, env: unknown, stbl: unknown): unknown {
  const [tst0, unt] = xarSplitTestable(entries, lang, vn, env, stbl, null, null);
  const tst = xarNumImplsLast(
    tst0,
    ((e) => {
      return al_at(e, 1n);
    })
  );
  if ((unt === null)) {
    return tst;
  } else {
    return xarAppendFast(tst, [head(unt)]);
  }
}

/** Check whether an impl defines a given trait method. */
export function xarImplHasMemberP(f: unknown, mlow: string): boolean {
  return al_bool((!(xarFilter(
    xarImplMembers(f),
    ((d) => {
      return al_equal(stringDowncase(xarImplMemberName(d)), mlow);
    })
  ) === null)));
}

/**
 * Collect `(function-name head-label rendered-type sized-len elem-head impl-env)` for every impl record
 * defining one trait method, using each impl's own module scope for function names and type guards.
 */
export function xarImplEntriesFor(mlow: string, tkey: string, recs: unknown, lang: unknown, kw: unknown, env: unknown, emitMod: unknown, stbl: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    const rec = head(recs);
    const f = xarImplRecForm(rec);
    const imod = xarImplRecMod(rec);
    const ienv = xarImplRecEnv(rec, env);
    const [_traw, ty] = xarImplHdr(f);
    return xarImplEntriesFor(mlow, tkey, tail(recs), lang, kw, env, emitMod, stbl, (
      al_truthy(xarImplHasMemberP(f, mlow))
        ? cons(
          [
            xarImplFnNameFor((xarImplBaseRawIn(tkey, imod, ty) + "-" + mlow), imod, emitMod, lang, kw),
            xarTyHeadLabel(ty),
            xarRenderTypeIn(ty, lang, kw, ienv, xarStblRustDyn(stbl, lang)),
            xarTySizedLen(ty),
            xarTyElemHead(ty),
            ienv
          ],
          acc
        )
        : acc
    ));
  }
}

/**
 * Index of the parameter a trait method dispatches on: the first one declared with the trait's own
 * type variable, or -1 when the header names none (such a method cannot be dispatched on).
 */
export function xarTraitDispatchIdxLoop(params: unknown, tyvar: string, i: bigint): bigint {
  if ((!pairp(params))) {
    return -1n;
  } else {
    const [_ps, hasTy, ty] = xarSplitTypedItem(head(params));
    if ((al_truthy(hasTy) && symbolp(ty) && al_equal(stringDowncase(al_str(ty)), tyvar))) {
      return i;
    } else {
      return xarTraitDispatchIdxLoop(tail(params), tyvar, al_wrap((i + 1n)));
    }
  }
}

/** Dispatch parameter index of one trait method, read from the trait declaration when it is in scope. */
export function xarTraitDispatchIdx(mlow: string, tf: unknown): bigint {
  if ((tf === null)) {
    return 0n;
  } else {
    const [_tr, tyvar] = xarTraitHdr(tf);
    const decls = xarFilter(
      xarTraitMethods(tf),
      ((d) => {
        return al_equal(stringDowncase(al_str(head(d))), mlow);
      })
    );
    if (((decls === null) || al_equal(tyvar, ""))) {
      return -1n;
    } else {
      return xarTraitDispatchIdxLoop(head(tail(head(decls))), tyvar, 0n);
    }
  }
}

/**
 * Parameter names a forwarder declares, read from the trait method header when it is in scope and
 * from the defining impl member otherwise.
 */
export function xarForwarderParams(mlow: string, tf: unknown, impls: unknown, env: unknown, stbl: unknown, lang: unknown, kw: unknown): unknown {
  const decls = (
    (tf === null)
      ? null
      : xarFilter(
        xarTraitMethods(tf),
        ((d) => {
          return al_equal(stringDowncase(al_str(head(d))), mlow);
        })
      )
  );
  const params = (
    (!(decls === null))
      ? head(tail(head(decls)))
      : (() => {
        const ds = (
          (impls === null)
            ? null
            : xarFilter(
              xarImplMembers(head(impls)),
              ((d) => {
                return al_equal(stringDowncase(xarImplMemberName(d)), mlow);
              })
            )
        );
        if ((ds === null)) {
          return null;
        } else {
          return head(tail(tail(head(ds))));
        }
      })()
  );
  const [pn, _pt] = xarPrepStructFieldsIn(params, env, stbl, lang, kw, null, null);
  return pn;
}

/**
 * Emit the dispatch clauses of a multi-impl forwarder; unless `force-guard` is set, the last entry
 * stays unguarded so the forwarder always resolves to some impl.
 */
export function xarForwarderClauses(entries: unknown, pstr: string, vn: string, lang: string, forceGuard: boolean, env: unknown, stbl: unknown, acc: XarStrlist): string {
  if ((entries === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const e = head(entries);
    const eenv = al_vec_get_or(e, 5n, env);
    const last = (al_bool((!al_truthy(forceGuard))) && al_bool((tail(entries) === null)));
    const test = (
      al_truthy(last)
        ? ""
        : xarImplTypeTestEx(al_at(e, 1n), al_at(e, 3n), al_at(e, 4n), vn, lang, al_at(e, 2n), eenv, stbl)
    );
    const call = (al_at(e, 0n) + "(" + pstr + ")");
    return xarForwarderClauses(tail(entries), pstr, vn, lang, forceGuard, env, stbl, cons(
      (al_equal(lang, "py") ? (
        (al_len(test) === 0n)
          ? ("    return " + call + "\n")
          : ("    if " + test + ":\n        return " + call + "\n")
      ) : (
        (al_len(test) === 0n)
          ? ("  return " + call + ";\n")
          : ("  if (" + test + ") {\n    return " + call + ";\n  }\n")
      )),
      acc
    ));
  }
}

/**
 * Render the monomorphic forwarder for one trait method: a direct alias when a single impl provides
 * it, a first-argument type dispatch when several do, and fail-closed errors in TypeScript whenever
 * multiple struct impls share identical erased field-name sets; `ts-lhs` when non-empty emits an
 * assignment `(mod as any).nm = ...` for cross-namespace TypeScript impls.
 */
export function xarRenderForwarderEx(nm: string, entries0: unknown, pns: XarStrlist, lang: string, didx: bigint, tsLhs: string, env: unknown, stbl: unknown): string {
  const note = "Alien resolves this trait method statically; this view forwards to the impls.";
  const vn = (((didx < 0n) || (didx >= xarProperListLen(pns))) ? "" : nth(didx, pns));
  const useAssign = (al_equal(lang, "ts") && al_bool((al_len(tsLhs) > 0n)));
  if ((al_equal(lang, "ts") && (!(al_equal(vn, ""))) && pairp(tail(entries0)))) {
    const sigmap = xarTsCollectStructSigs(entries0, env, stbl, new Map());
    const [okEntries, ambigs] = xarTsSplitAmbigStructs(entries0, sigmap, env, stbl, new Map(), null, null);
    if ((!(ambigs === null))) {
      const [tst, unt] = xarSplitTestable(okEntries, "ts", vn, env, stbl, null, null);
      const pstr = stringJoin(pns, ", ");
      const okCode = xarForwarderClauses(tst, pstr, vn, "ts", true, env, stbl, null);
      const ambCode = xarTsAmbigClauses(nm, ambigs, vn, env, stbl, null);
      const tailCode = (
        (unt === null)
          ? ("  throw new Error(" + xarEscapeStr(("no matching impl for " + nm)) + ");\n")
          : ("  return " + al_at(head(unt), 0n) + "(" + pstr + ");\n")
      );
      if (al_truthy(useAssign)) {
        return ("// " + note + "\n" + tsLhs + " = function(" + xarTsAnyParams(pns, null) + "): any {\n" + okCode + ambCode + tailCode + "};\n\n");
      } else {
        return ("// " + note + "\nexport function " + nm + "(" + xarTsAnyParams(pns, null) + "): any {\n" + okCode + ambCode + tailCode + "}\n\n");
      }
    } else {
      const entries = xarOrderEntries(entries0, lang, vn, env, stbl);
      if ((tail(entries) === null)) {
        if (al_truthy(useAssign)) {
          return ("// " + note + "\n" + tsLhs + " = " + al_at(head(entries), 0n) + ";\n\n");
        } else {
          return ("// " + note + "\nexport const " + nm + " = " + al_at(head(entries), 0n) + ";\n\n");
        }
      } else {
        const pstr = stringJoin(pns, ", ");
        const body = xarForwarderClauses(entries, pstr, vn, lang, null, env, stbl, null);
        if (al_truthy(useAssign)) {
          return ("// " + note + "\n" + tsLhs + " = function(" + xarTsAnyParams(pns, null) + "): any {\n" + body + "};\n\n");
        } else {
          return ("// " + note + "\nexport function " + nm + "(" + xarTsAnyParams(pns, null) + "): any {\n" + body + "}\n\n");
        }
      }
    }
  } else {
    const entries = (al_equal(vn, "") ? [head(entries0)] : xarOrderEntries(entries0, lang, vn, env, stbl));
    if ((tail(entries) === null)) {
      if (al_equal(lang, "py")) {
        return ("# " + note + "\n" + nm + " = " + al_at(head(entries), 0n) + "\n\n");
      } else if (al_truthy(useAssign)) {
        return ("// " + note + "\n" + tsLhs + " = " + al_at(head(entries), 0n) + ";\n\n");
      } else if (al_equal(lang, "ts")) {
        return ("// " + note + "\nexport const " + nm + " = " + al_at(head(entries), 0n) + ";\n\n");
      } else {
        return ("// " + note + "\nconst " + nm + " = " + al_at(head(entries), 0n) + ";\n\n");
      }
    } else {
      const pstr = stringJoin(pns, ", ");
      const body = xarForwarderClauses(entries, pstr, vn, lang, null, env, stbl, null);
      if (al_equal(lang, "py")) {
        return ("# " + note + "\ndef " + nm + "(" + pstr + "):\n" + body + "\n");
      } else if (al_truthy(useAssign)) {
        return ("// " + note + "\n" + tsLhs + " = function(" + xarTsAnyParams(pns, null) + "): any {\n" + body + "};\n\n");
      } else if (al_equal(lang, "ts")) {
        return ("// " + note + "\nexport function " + nm + "(" + xarTsAnyParams(pns, null) + "): any {\n" + body + "}\n\n");
      } else {
        return ("// " + note + "\nfunction " + nm + "(" + pstr + ") {\n" + body + "}\n\n");
      }
    }
  }
}

/** Type every forwarder parameter `any` in TypeScript, since one forwarder spans several impls. */
export function xarTsAnyParams(pns: XarStrlist, acc: XarStrlist): string {
  if ((pns === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarTsAnyParams(tail(pns), cons((head(pns) + ": any"), acc));
  }
}

/**
 * Method names a trait exposes, read from the declaration when it is in scope and from the first
 * impl otherwise.
 */
export function xarTraitMethodLows(tf: unknown, impls: unknown): unknown {
  if ((tf === null)) {
    if ((impls === null)) {
      return null;
    } else {
      return xarMapList(
        xarImplMembers(head(impls)),
        ((d) => {
          return stringDowncase(xarImplMemberName(d));
        })
      );
    }
  } else {
    return xarMapList(
      xarTraitMethods(tf),
      ((d) => {
        return stringDowncase(al_str(head(d)));
      })
    );
  }
}

/**
 * Qualified forwarder identifier for a trait method in Py/JS (`m__cmp` when declared in module `m`),
 * or bare identifier in TS/Rust where the enclosing namespace qualifies it.
 */
export function xarTraitFwdIdent(mlow: string, tmod: unknown, lang: string, kw: unknown): string {
  const base = xarSanitizeIdent(mlow, lang, kw);
  if (((!(tmod === null)) && al_truthy(xarStrEq2(lang, "py", "js")))) {
    return xarFixIdentHead((xarModFlatPfx(tmod, lang, kw) + "__" + base), kw);
  } else {
    return base;
  }
}

/**
 * Emit every monomorphic forwarder of a trait once all its impls are known, skipping any method
 * name the trait's module already defines as an ordinary function.
 */
export function xarRenderTraitForwardersLoop(mlows: unknown, tkey: string, tf: unknown, recs: unknown, impls: unknown, env: unknown, emitMod: unknown, tsAssign: boolean, stbl: unknown, lang: unknown, kw: unknown, acc: XarStrlist): string {
  if ((mlows === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const mlow = head(mlows);
    const tmod = xarKeyMod(tkey);
    const entries = xarImplEntriesFor(mlow, tkey, recs, lang, kw, env, emitMod, stbl, null);
    const skip = (al_bool((entries === null)) || al_bool((!(al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl))))));
    const nm = xarTraitFwdIdent(mlow, tmod, lang, kw);
    const tsLhs = (
      (al_truthy(tsAssign) && (!(tmod === null)))
        ? ("(" + xarFmtModPath(tmod, "ts", kw) + " as any)." + nm)
        : ""
    );
    const code = (
      al_truthy(skip)
        ? ""
        : xarRenderForwarderEx(nm, entries, xarForwarderParams(mlow, tf, impls, env, stbl, lang, kw), lang, xarTraitDispatchIdx(mlow, tf), tsLhs, env, stbl)
    );
    return xarRenderTraitForwardersLoop(tail(mlows), tkey, tf, recs, impls, env, emitMod, tsAssign, stbl, lang, kw, ((al_len(code) === 0n) ? acc : cons(code, acc)));
  }
}

/**
 * Monomorphic forwarders for one trait, emitted beside its last impl so bare and qualified
 * trait-method calls resolve in Py/JS/TS across both same-module and cross-module impls.
 */
export function xarRenderTraitForwarders(tkey: string, env: unknown, stbl: unknown, lang: unknown): string {
  const tf = xarTraitFormOf(tkey, stbl);
  const recs = xarTraitImplRecs(tkey, stbl);
  const impls = xarTraitImpls(tkey, stbl);
  const kw = xarEnvKw(env);
  const tmod = xarKeyMod(tkey);
  const cm = xarEnvCurmod(env);
  const tsWrapNs = (al_equal(lang, "ts") && (al_bool((cm === null)) && al_bool((!(tmod === null)))));
  const tsAssign = (
    al_equal(lang, "ts") &&
    (al_bool((!(cm === null))) && (al_bool((!(tmod === null))) && al_bool((!(al_equal(cm, tmod))))))
  );
  const emitMod = cm;
  const body = xarRenderTraitForwardersLoop(xarTraitMethodLows(tf, impls), tkey, tf, recs, impls, env, emitMod, tsAssign, stbl, lang, kw, null);
  if ((al_truthy(tsWrapNs) && (al_len(body) > 0n))) {
    return ("export namespace " + xarFmtModPath(tmod, "ts", kw) + " {\n" + xarIndentBlock(body, "  ") + "}\n\n");
  } else {
    return body;
  }
}

/**
 * Render the Rust forwarders of a trait: a generic free function per declared method, bounded by the
 * trait so a bare trait-method call resolves for every impl, and a concrete forwarder when only an
 * impl is in scope or a single impl provides a method no argument dispatches on (nothing could infer
 * the generic's type parameter at a call).
 */
export function xarRustTraitFwdLoop(mlows: unknown, tkey: string, tf: unknown, recs: unknown, env: unknown, stbl: unknown, kw: unknown, acc: XarStrlist): string {
  if ((mlows === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const mlow = head(mlows);
    const defs = xarFilter(
      recs,
      ((r) => {
        return xarImplHasMemberP(xarImplRecForm(r), mlow);
      })
    );
    const decls = (
      (tf === null)
        ? null
        : xarFilter(
          xarTraitMethods(tf),
          ((d) => {
            return al_equal(stringDowncase(al_str(head(d))), mlow);
          })
        )
    );
    return xarRustTraitFwdLoop(tail(mlows), tkey, tf, recs, env, stbl, kw, (((defs === null) || (!(al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl))))) ? acc : (((!(decls === null)) && (tail(defs) === null) && (xarTraitDispatchIdxs(mlow, tf) === null)) ? cons(xarRustConcreteForwarder(mlow, tkey, head(defs), env, stbl, kw), acc) : ((!(decls === null)) ? cons(xarRustGenericForwarder(mlow, head(decls), tf, tkey, env, stbl, kw), acc) : ((!(tail(defs) === null)) ? acc : cons(xarRustConcreteForwarder(mlow, tkey, head(defs), env, stbl, kw), acc))))));
  }
}

/**
 * Emit the generic Rust forwarder of one declared trait method, taking its implementing arguments as
 * a bounded type parameter and calling the method through that bound.
 */
export function xarRustGenericForwarder(mlow: string, decl: unknown, tf: unknown, tkey: string, env: unknown, stbl: unknown, kw: unknown): string {
  const [_tr, tyvar] = xarTraitHdr(tf);
  const tv = (al_equal(tyvar, "") ? "A" : xarPascalIdent(tyvar, kw));
  const tvlow = (al_equal(tyvar, "") ? "a" : tyvar);
  const stblTp = xarStblWithTpset(stbl, mapPut(new Map(), tvlow, tv));
  const tname = xarTraitPascalIn(tkey, env, stbl, kw, "rust");
  const nm = xarSanitizeIdent(mlow, "rust", kw);
  const [_m, params, hasRet, ret] = xarTraitMethodParts(decl);
  const [pn, pt] = xarPrepStructFieldsIn(params, env, stblTp, "rust", kw, null, null);
  return ("// " + xarSanitizeComment(
    ("Alien resolves trait method " + mlow + " statically; this view forwards through the trait bound."),
    true
  ) + "\n" + "pub fn " + nm + "<" + tv + ": " + tname + (al_truthy(xarStrInListP(mlow, xarTraitDefaultLows(tf))) ? " + Clone" : "") + ">(" + xarPjtrMFmtFields(pn, pt, "Val", "", "", ", ", null) + ") -> " + (al_truthy(hasRet) ? xarRenderTypeIn(ret, "rust", kw, env, stblTp) : "Val") + " {\n    " + tv + "::" + nm + "(" + stringJoin(pn, ", ") + ")\n}\n\n");
}

/**
 * Emit a concrete Rust forwarder for a method whose trait declaration is not in scope: call the
 * per-impl free function when the trait was never declared, or `<T as Trait>::m` when it was.
 */
export function xarRustConcreteForwarder(mlow: string, tkey: string, rec: unknown, env: unknown, stbl: unknown, kw: unknown): string {
  const impl = xarImplRecForm(rec);
  const imod = xarImplRecMod(rec);
  const [_traw, ty] = xarImplHdr(impl);
  const hasTrait = al_bool((!(xarTraitFormOf(tkey, stbl) === null)));
  const d = head(xarFilter(
    xarImplMembers(impl),
    ((m) => {
      return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
    })
  ));
  const tystr = xarRenderTypeIn(ty, "rust", kw, env, xarStblRustDyn(stbl, "rust"));
  const tname = xarTraitPascalIn(tkey, env, stbl, kw, "rust");
  const nm = xarSanitizeIdent(mlow, "rust", kw);
  const target = (
    al_truthy(hasTrait)
      ? ("<" + tystr + " as " + tname + ">::" + nm)
      : xarImplFnNameFor((xarImplBaseRawIn(tkey, imod, ty) + "-" + mlow), imod, imod, "rust", kw)
  );
  const [params, hasRet, ret] = xarDefSigParts(d);
  const [pn, pt] = xarPrepStructFieldsIn(params, env, stbl, "rust", kw, null, null);
  return ("// " + xarSanitizeComment(
    ("Alien resolves trait method " + mlow + " statically; this view forwards to the single impl."),
    true
  ) + "\n" + "pub fn " + nm + "(" + xarPjtrMFmtFields(pn, pt, "Val", "", "", ", ", null) + ") -> " + (al_truthy(hasRet) ? xarRenderTypeIn(ret, "rust", kw, env, stbl) : "Val") + " {\n    " + target + "(" + stringJoin(pn, ", ") + ")\n}\n\n");
}

/** Monomorphic Rust forwarders for one trait, emitted in the trait's declaring module. */
export function xarRustTraitForwarders(tkey: string, env: unknown, stbl: unknown): string {
  const tf = xarTraitFormOf(tkey, stbl);
  const recs = xarTraitImplRecs(tkey, stbl);
  const impls = xarTraitImpls(tkey, stbl);
  return xarRustTraitFwdLoop(xarTraitMethodLows(tf, impls), tkey, tf, recs, env, stbl, xarEnvKw(env), null);
}

/**
 * Drop the trailing blank lines a nested rendered block carries, so an enclosing `impl` or class
 * closes right after its last item.
 */
export function xarTrimTrailingBlank(s: string): string {
  const n = al_len(s);
  if (((n >= 2n) && (al_at(s, al_wrap((n - 1n))) === 10n) && (al_at(s, al_wrap((n - 2n))) === 10n))) {
    return xarTrimTrailingBlank(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return s;
  }
}

/**
 * Render a Wave-T9C `(impl (Ord i64) ...)` declaration: the member bodies plus the idiomatic impl
 * bundle each target uses (Python class, frozen JS object, typed TS dictionary, Rust impl block).
 * When a trait was never declared in this unit, Rust emits plain functions instead of inventing an
 * `impl` block and TypeScript omits the undeclared interface annotation. Parameterized impls become
 * constrained generic classes, factories or `impl<...>` blocks.
 */
export function xarRenderImplEnv(f: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const tkey = xarResolveTraitKeyEnv(traw, env, stbl);
  const tmod = xarKeyMod(tkey);
  const hasTrait = al_bool((!(xarTraitFormOf(tkey, stbl) === null)));
  const tname = xarTraitPascalIn(traw, env, stbl, kw, lang);
  const label = xarImplLabelIn(tkey, tname, ty, env, stbl, kw, lang);
  const ds = xarImplMembers(f);
  const renamed = xarImplRenamedMembersIn(f, tkey, cm);
  const nms = xarImplMemberNamesIn(f, tkey, env, lang, kw);
  const tbl = xarImplMemberTable(ds, nms, lang, kw, null);
  const note = xarSanitizeComment(("Alien impl (" + tname + " " + xarTyExprLabel(ty) + ")"), true);
  const recs = xarTraitImplRecs(tkey, stbl);
  const isLast = xarImplIsLastRecP(f, cm, recs);
  const rsEmitFwd = (
    al_truthy(hasTrait)
      ? (al_equal(cm, tmod) ? xarImplIsLastInModP(f, cm, tmod, recs) : null)
      : isLast
  );
  const fwd = (al_equal(lang, "rust") ? (al_truthy(rsEmitFwd) ? xarRustTraitForwarders(tkey, env, stbl) : "") : ((!al_truthy(isLast)) ? "" : xarRenderTraitForwarders(tkey, env, stbl, lang)));
  const [tvars, bounds, stblIp] = xarImplTparams(f, stbl, lang, kw);
  const tystr = xarRenderTypeIn(ty, lang, kw, env, xarStblRustDyn(stblIp, lang));
  const cnote = (
    (tvars === null)
      ? ""
      : (" requires " + xarBoundsNoteIn(tvars, bounds, env, stbl, kw, lang, null))
  );
  if (al_equal(lang, "py")) {
    const bodies = xarRenderImplBodies(renamed, env, stbl, lang, null);
    return (bodies + "# " + note + cnote + "\nclass " + label + xarPyTgen(tvars, bounds, env, stbl, kw, null) + ":\n" + ((tbl === null) ? "    pass\n" : xarImplPyBinds(tbl, null)) + "\n" + fwd);
  } else if (al_equal(lang, "js")) {
    const bodies = xarRenderImplBodies(renamed, env, stbl, lang, null);
    return (bodies + "/** " + note + cnote + ((tvars === null) ? "" : (" @template " + stringJoin(tvars, ", "))) + " @type {" + tname + "<" + tystr + ">} */\n" + "const " + label + " = Object.freeze({" + ((tbl === null) ? "" : (" " + xarImplObjEntries(tbl, null) + " ")) + "});\n\n" + fwd);
  } else if ((al_equal(lang, "ts") && (!(tvars === null)))) {
    const bodies = xarRenderImplBodies(renamed, env, stbl, lang, null);
    const ents = xarTsImplEntries(f, ty, tbl, xarImplTpsetOf(tvars, f), env, stbl, kw);
    return (bodies + "/** " + note + " */\n" + "const " + label + " = " + xarBrTgen(tvars, bounds, env, stbl, kw, "ts", null) + "()" + (al_truthy(hasTrait) ? (": " + tname + "<" + tystr + ">") : "") + " => ({" + ((al_len(ents) === 0n) ? "" : (" " + ents + " ")) + "});\n\n" + fwd);
  } else if (al_equal(lang, "ts")) {
    const bodies = xarRenderImplBodies(renamed, env, stbl, lang, null);
    const tann = (al_truthy(hasTrait) ? (": " + tname + "<" + tystr + ">") : "");
    const ents = xarTsImplEntries(f, ty, tbl, new Map(), env, stbl, kw);
    return (bodies + "/** " + note + " */\n" + "const " + label + tann + " = {" + ((al_len(ents) === 0n) ? "" : (" " + ents + " ")) + "};\n\n" + fwd);
  } else if (al_truthy(hasTrait)) {
    return ("// " + note + "\nimpl" + xarBrTgen(tvars, bounds, env, stbl, kw, "rust", null) + " " + tname + " for " + tystr + " {\n" + xarTrimTrailingBlank(xarRenderImplRustItemsOf(f, env, stbl)) + "}\n\n" + fwd);
  } else {
    return ("// " + note + " (trait " + tname + " not declared in this unit)\n" + xarRenderImplBodies(renamed, env, stbl, "rust", null) + fwd);
  }
}

/** Emit `this.field = field;` constructor assignments for a frozen JS struct class. */
export function xarJsStructAssigns(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarJsStructAssigns(tail(fs), cons(("    this." + head(fs) + " = " + head(fs) + ";\n"), acc));
  }
}

/** Render an `(export ...)` form as a sanitized target-language comment listing exported symbols. */
export function xarRenderExport(args: unknown, lang: unknown): unknown {
  const cmt = (al_equal(lang, "py") ? "# export: " : "// export: ");
  const names = xarExportNames(args, null);
  return (cmt + xarSanitizeComment(stringJoin(names, ", "), null) + "\n\n");
}

/** Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails. */
export function xarExportNames(args: unknown, acc: XarStrlist): XarStrlist {
  if (pairp(args)) {
    const a = head(args);
    const s = (symbolp(a) ? al_str(a) : formatSexp(a));
    return xarExportNames(tail(args), cons(s, acc));
  } else if ((args === null)) {
    return reverse(acc);
  } else {
    const s = (symbolp(args) ? al_str(args) : formatSexp(args));
    return reverse(cons(s, acc));
  }
}

/**
 * Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
 * `Box<...>`.
 */
export function xarPrepDataFieldsIn(fields: unknown, env: unknown, stbl: unknown, lang: unknown, kw: unknown, tlow: unknown, accN: unknown, accT: unknown, accRt: unknown): unknown {
  if ((fields === null)) {
    return [reverse(accN), reverse(accT), reverse(accRt)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(al_str(fsym), lang, kw);
    const fty = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    const isSelf = (
      al_truthy(hasTy)
        ? (
          (symbolp(ty) && al_equal(stringDowncase(al_str(ty)), tlow)) ||
          (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(al_str(head(ty))), tlow)))
        )
        : null
    );
    const baseR = ((fty === null) ? "Val" : fty);
    const rty = (al_truthy(isSelf) ? ("Box<" + baseR + ">") : baseR);
    return xarPrepDataFieldsIn(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, accN), cons(fty, accT), cons(rty, accRt));
  }
}

/** Emit a JSDoc `/** ... * /` signature comment for a JS ADT variant constructor function. */
export function xarJsDataJsdoc(fs: unknown, ts: unknown, retTy: unknown, tvars: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    const acc1 = ((tvars === null) ? acc : cons(("@template " + stringJoin(tvars, ", ")), acc));
    const acc2 = cons(("@returns {" + retTy + "}"), acc1);
    return ("/** " + xarSanitizeComment(stringJoin(reverse(acc2), " "), true) + " */\n");
  } else {
    const ty = ((head(ts) === null) ? "*" : head(ts));
    return xarJsDataJsdoc(tail(fs), tail(ts), retTy, tvars, cons(("@param {" + ty + "} " + head(fs)), acc));
  }
}

/** Check whether any variant alias entry in a Python ADT shares the ADT's own class name `tname`. */
export function xarPyDataHasSelfP(nms: unknown, tname: unknown, aliasGen: unknown): unknown {
  if ((nms === null)) {
    return null;
  } else if ((al_equal(head(nms), tname) || al_equal(head(nms), (tname + aliasGen)))) {
    return true;
  } else {
    return xarPyDataHasSelfP(tail(nms), tname, aliasGen);
  }
}

/**
 * Render an ADT as frozen Python dataclasses for each variant followed by a union type alias,
 * avoiding runtime clobbering of `class T` whenever any variant shares the ADT's exact class name.
 */
export function xarRenderDataPyIn(variants: unknown, env: unknown, tname: unknown, tlow: unknown, tvars: unknown, stbl: unknown, kw: unknown, accCls: unknown, accNm: unknown): unknown {
  const clsGen = ((tvars === null) ? "" : ("(Generic[" + stringJoin(tvars, ", ") + "])"));
  const aliasGen = ((tvars === null) ? "" : ("[" + stringJoin(tvars, ", ") + "]"));
  if ((variants === null)) {
    const hasSelf = xarPyDataHasSelfP(accNm, tname, aliasGen);
    const alias = ((accNm === null) ? (tname + " = object\n\n") : (((tail(accNm) === null) && al_truthy(hasSelf)) ? "" : (al_truthy(hasSelf) ? ("# union " + tname + " = " + stringJoin(reverse(accNm), " | ") + "\n\n") : (tname + " = " + stringJoin(reverse(accNm), " | ") + "\n\n"))));
    return (bytesConcat(reverse(accCls)) + alias);
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "py");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rtypes] = xarPrepDataFieldsIn(fields, env, stbl, "py", kw, tlow, null, null, null);
    const flines = (
      (fnames === null)
        ? "    pass\n"
        : xarPjtrMFmtFields(fnames, ftypes, "object", "    ", "\n", "", null)
    );
    const cls = ("@dataclass(frozen=True)\nclass " + cname + clsGen + ":\n" + flines + "\n");
    return xarRenderDataPyIn(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, accCls), cons((cname + aliasGen), accNm));
  }
}

/** Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields. */
export function xarRenderDataRustIn(variants: unknown, env: unknown, tname: unknown, tlow: unknown, tvars: unknown, stbl: unknown, kw: unknown, acc: unknown): unknown {
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    return ("#[derive(Debug, Clone, PartialEq)]\npub enum " + tname + tgen + " {\n" + bytesConcat(reverse(acc)) + "}\n\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "rust");
    const fields = (pairp(v) ? tail(v) : null);
    const [_fn, _ft, rtypes] = xarPrepDataFieldsIn(fields, env, stbl, "rust", kw, tlow, null, null, null);
    const line = (
      (rtypes === null)
        ? ("    " + cname + ",\n")
        : ("    " + cname + "(" + stringJoin(rtypes, ", ") + "),\n")
    );
    return xarRenderDataRustIn(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc));
  }
}

/**
 * Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
 * the collision-free tag.
 */
export function xarRenderDataTsIn(variants: unknown, env: unknown, tname: unknown, tlow: unknown, tvars: unknown, stbl: unknown, kw: unknown, dtag: unknown, accTy: unknown, accFn: unknown): unknown {
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    const tline = ("export type " + tname + tgen + " = " + ((accTy === null) ? "never" : stringJoin(reverse(accTy), " | ")) + ";\n");
    return (tline + bytesConcat(reverse(accFn)) + "\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "ts");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rt] = xarPrepDataFieldsIn(fields, env, stbl, "ts", kw, tlow, null, null, null);
    const vty = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\"; " + xarPjtrMFmtFields(fnames, ftypes, "unknown", "", "", "; ", null) + " }")
    );
    const fparams = xarFmtTsParams(fnames, ftypes, null);
    const retObj = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + stringJoin(fnames, ", ") + " }")
    );
    const fn = ("export function " + cname + tgen + "(" + fparams + "): " + tname + tgen + " { return " + retObj + "; }\n");
    return xarRenderDataTsIn(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, accTy), cons(fn, accFn));
  }
}

/**
 * Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
 * collision-free discriminant tag.
 */
export function xarRenderDataJsIn(variants: unknown, env: unknown, tname: unknown, tlow: unknown, tvars: unknown, stbl: unknown, kw: unknown, dtag: unknown, accTy: unknown, accFn: unknown): unknown {
  const tmpl = ((tvars === null) ? "" : ("@template " + stringJoin(tvars, ", ") + " "));
  const retT = ((tvars === null) ? tname : (tname + "<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    const tdef = ("/** " + tmpl + "@typedef {" + xarSanitizeComment(((accTy === null) ? "Object" : stringJoin(reverse(accTy), " | ")), true) + "} " + xarSanitizeComment(tname, true) + " */\n");
    return (tdef + bytesConcat(reverse(accFn)) + "\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? al_str(head(v)) : al_str(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "js");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rt] = xarPrepDataFieldsIn(fields, env, stbl, "js", kw, tlow, null, null, null);
    const vty = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + xarPjtrMFmtFields(fnames, ftypes, "*", "", "", ", ", null) + " }")
    );
    const jsdoc = xarJsDataJsdoc(fnames, ftypes, retT, tvars, null);
    const fparams = stringJoin(fnames, ", ");
    const retObj = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + stringJoin(fnames, ", ") + " }")
    );
    const fn = (jsdoc + "function " + cname + "(" + fparams + ") { return " + retObj + "; }\n");
    return xarRenderDataJsIn(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, accTy), cons(fn, accFn));
  }
}

/**
 * Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
 * discriminant tag and type params.
 */
export function xarRenderDataEnv(form: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const tlow = stringDowncase(tnameRaw);
  const kw = xarEnvKw(env);
  const tname = xarLookupPascalIn(tnameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang);
  const variants = tail(tail(form));
  const cm = xarEnvCurmod(env);
  const dkey = ((cm === null) ? tlow : (cm + "/" + tlow));
  const dt = ((stbl === null) ? null : stbl.get(("__adt_dtag_" + dkey)));
  const dtag = ((dt === null) ? "tag" : dt);
  if (al_equal(lang, "py")) {
    return xarRenderDataPyIn(variants, env, tname, tlow, tvars, stblTp, kw, null, null);
  } else if (al_equal(lang, "js")) {
    return xarRenderDataJsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, null, null);
  } else if (al_equal(lang, "ts")) {
    return xarRenderDataTsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, null, null);
  } else {
    return xarRenderDataRustIn(variants, env, tname, tlow, tvars, stblTp, kw, null);
  }
}

/**
 * Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
 * Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
 */
export function xarRenderTypeAliasEnv(form: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const targetTy = head(tail(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(tnameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang);
  const rhs = xarRenderTypeIn(targetTy, lang, kw, env, stblTp);
  if (al_equal(lang, "py")) {
    const tgen = ((tvars === null) ? "" : ("[" + stringJoin(tvars, ", ") + "]"));
    return ("type " + cname + tgen + " = " + rhs + "\n\n");
  } else if (al_equal(lang, "js")) {
    const tmpl = ((tvars === null) ? "" : ("@template " + stringJoin(tvars, ", ") + " "));
    return ("/** " + tmpl + "@typedef {" + xarSanitizeComment(rhs, true) + "} " + xarSanitizeComment(cname, true) + " */\n\n");
  } else if (al_equal(lang, "ts")) {
    const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
    return ("export type " + cname + tgen + " = " + rhs + ";\n\n");
  } else {
    const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
    return ("pub type " + cname + tgen + " = " + rhs + ";\n\n");
  }
}

/**
 * Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
 * block.
 */
export function xarIndentLinesLoop(s: unknown, i: unknown, n: unknown, pad: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if ((start < n)) {
      return bytesConcat(reverse(cons(al_sub(s, start, n), cons(pad, acc))));
    } else {
      return bytesConcat(reverse(acc));
    }
  } else if ((al_at(s, i) === 10n)) {
    const line = al_sub(s, start, al_wrap((i + 1n)));
    if ((i === start)) {
      return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, al_wrap((i + 1n)), cons("\n", acc));
    } else {
      return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, al_wrap((i + 1n)), cons(line, cons(pad, acc)));
    }
  } else {
    return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, start, acc);
  }
}

/**
 * Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
 * mod` blocks).
 */
export function xarIndentBlock(s: unknown, pad: unknown): unknown {
  return xarIndentLinesLoop(s, 0n, al_len(s), pad, 0n, null);
}

/** Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form. */
export function xarParseImportOpts(opts: unknown, hasAl: unknown, alias: unknown, hasOn: unknown, onlys: unknown): unknown {
  if ((opts === null)) {
    return [hasAl, alias, hasOn, onlys];
  } else {
    const kw = head(opts);
    if ((symbolp(kw) && pairp(tail(opts)))) {
      const ks = stringDowncase(al_str(kw));
      if (al_equal(ks, ":as")) {
        return xarParseImportOpts(tail(tail(opts)), true, head(tail(opts)), hasOn, onlys);
      } else if (al_equal(ks, ":only")) {
        return xarParseImportOpts(tail(tail(opts)), hasAl, alias, true, head(tail(opts)));
      } else {
        return [hasAl, alias, hasOn, onlys];
      }
    } else {
      return [hasAl, alias, hasOn, onlys];
    }
  }
}

/** Sanitize a list of imported symbol names into target-language identifiers. */
export function xarSanSymList(xs: unknown, lang: unknown, kw: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarSanSymList(tail(xs), lang, kw, cons(xarSanitizeIdent(al_str(head(xs)), lang, kw), acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Format TypeScript `:only` ES import specifiers while filtering out `(module, chosen-id)` pairs
 * already emitted in `seen`, adding `as <alias>` when prescan disambiguated a colliding name.
 */
export function xarTsFmtOnlySpecsSeen(onlyL: unknown, mlow: unknown, stbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((onlyL === null)) {
    return [reverse(acc), seen];
  } else {
    const symId = head(onlyL);
    const chosen = ((stbl === null) ? symId : al_map_get_or(stbl, ("__ts_ext_only_" + mlow + ":" + symId), symId));
    const skey = ("only:" + mlow + ":" + chosen);
    if (seen.has(skey)) {
      return xarTsFmtOnlySpecsSeen(tail(onlyL), mlow, stbl, seen, acc);
    } else {
      const spec = (al_equal(chosen, symId) ? symId : (symId + " as " + chosen));
      return xarTsFmtOnlySpecsSeen(tail(onlyL), mlow, stbl, mapPut(seen, skey, true), cons(spec, acc));
    }
  }
}

/** Format TypeScript `:only` ES import specifiers without prior-emission filtering. */
export function xarTsFmtOnlySpecs(onlyL: unknown, mlow: unknown, stbl: unknown, acc: unknown): unknown {
  const [specs, _seen] = xarTsFmtOnlySpecsSeen(onlyL, mlow, stbl, new Map(), acc);
  return stringJoin(specs, ", ");
}

/**
 * Render an external TypeScript ES `import` while deduplicating individual `:only` bindings and
 * namespace aliases against `seen` so overlapping hoisted/top-level imports never redeclare bindings.
 */
export function xarTsRenderExtImportSeen(args: unknown, stbl: unknown, seen: unknown): unknown {
  if (((args === null) || (!symbolp(head(args))))) {
    return ["", seen];
  } else {
    const mraw = al_str(head(args));
    const mlow = stringDowncase(mraw);
    const kw = xarStblKw(stbl, "ts");
    const mpath = ("./" + stringJoin(xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null), "/"));
    const msan = xarSanitizeIdent(mraw, "ts", kw);
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
    const onlyL = (
      (al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))
        ? xarSanSymList(onlys, "ts", kw, null)
        : null
    );
    if ((!(onlyL === null))) {
      const [specs, seen2] = xarTsFmtOnlySpecsSeen(onlyL, mlow, stbl, seen, null);
      if ((specs === null)) {
        return ["", seen2];
      } else {
        const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(al_str(alias), null)) : "");
        return [("import { " + stringJoin(specs, ", ") + " } from " + xarEscapeStr(mpath) + ";" + acmt + "\n\n"), seen2];
      }
    } else {
      const wantId = (al_truthy(hasAl) ? xarSanitizeIdent(al_str(alias), "ts", kw) : msan);
      const chosen = ((stbl === null) ? wantId : al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + wantId), wantId));
      const skey = ("mod:" + mlow + ":" + chosen);
      if (seen.has(skey)) {
        return ["", seen];
      } else {
        return [("import * as " + chosen + " from " + xarEscapeStr(mpath) + ";\n\n"), mapPut(seen, skey, true)];
      }
    }
  }
}

/** Format `:only` import symbols for Rust, preserving PascalCase for traits declared in inline module `mlow`. */
export function xarRustOnlySyms(xs: unknown, mlow: string, stbl: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else {
    const raw = al_str(head(xs));
    const low = stringDowncase(raw);
    const tkey = (mlow + "/" + low);
    const nm = (
      ((!(stbl === null)) && stbl.has(("__trait_" + tkey)))
        ? (() => {
          const hit = stbl.get(("__trait_pascal_" + tkey));
          return xarFixIdentHead(((hit === null) ? xarPascalLoop(raw, 0n, al_len(raw), true, null) : hit), kw);
        })()
        : xarSanitizeIdent(raw, "rust", kw)
    );
    return xarRustOnlySyms(tail(xs), mlow, stbl, kw, cons(nm, acc));
  }
}

/**
 * Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
 * emitting `use crate::...` in Rust, and honoring disambiguated TS external import aliases).
 */
export function xarRenderImportIn(args: unknown, lang: unknown, stbl: unknown): unknown {
  if (((args === null) || (!symbolp(head(args))))) {
    return "";
  } else {
    const mraw = al_str(head(args));
    const mlow = stringDowncase(mraw);
    if ((al_truthy(xarStrEq2(lang, "py", "js")) && al_truthy(xarInlineModP(mlow, stbl)))) {
      return "";
    } else {
      const kw = xarStblKw(stbl, lang);
      const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
      const onlyL = (
        (al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))
          ? xarSanSymList(onlys, lang, kw, null)
          : null
      );
      if (al_equal(lang, "py")) {
        const mp = xarFmtModPath(mraw, "py", kw);
        if ((!(onlyL === null))) {
          const acmt = (al_truthy(hasAl) ? ("  # as " + xarSanitizeComment(al_str(alias), null)) : "");
          return ("from " + mp + " import " + stringJoin(onlyL, ", ") + acmt + "\n\n");
        } else if (al_truthy(hasAl)) {
          return ("import " + mp + " as " + xarSanitizeIdent(al_str(alias), "py", kw) + "\n\n");
        } else {
          return ("import " + mp + "\n\n");
        }
      } else if (al_equal(lang, "js")) {
        const ap = (al_truthy(hasAl) ? (" as " + al_str(alias)) : "");
        const op = ((!(onlyL === null)) ? (" (" + stringJoin(onlyL, ", ") + ")") : "");
        return ("// import " + xarSanitizeComment((mraw + ap + op), null) + "\n\n");
      } else if (al_equal(lang, "ts")) {
        if (al_truthy(xarInlineModP(mlow, stbl))) {
          const mp = xarFmtModPath(mraw, "ts", kw);
          if ((!(onlyL === null))) {
            const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(al_str(alias), null)) : "");
            return ("const { " + stringJoin(onlyL, ", ") + " } = " + mp + ";" + acmt + "\n\n");
          } else if (al_truthy(hasAl)) {
            const alLow = stringDowncase(al_str(alias));
            const alId = xarSanitizeIdent(al_str(alias), "ts", kw);
            if (al_truthy(xarInlineModRootP(alLow, stbl))) {
              return ("// local namespace alias " + xarSanitizeComment(al_str(alias), null) + " -> " + mp + "\n\n");
            } else {
              return ("import " + alId + " = " + mp + ";\n\n");
            }
          } else {
            return ("// local namespace " + mp + "\n\n");
          }
        } else {
          const mpath = ("./" + stringJoin(xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null), "/"));
          const msan = xarSanitizeIdent(mraw, "ts", kw);
          if ((!(onlyL === null))) {
            const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(al_str(alias), null)) : "");
            return ("import { " + xarTsFmtOnlySpecs(onlyL, mlow, stbl, null) + " } from " + xarEscapeStr(mpath) + ";" + acmt + "\n\n");
          } else if (al_truthy(hasAl)) {
            const wantId = xarSanitizeIdent(al_str(alias), "ts", kw);
            const chosen = ((stbl === null) ? wantId : al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + wantId), wantId));
            return ("import * as " + chosen + " from " + xarEscapeStr(mpath) + ";\n\n");
          } else {
            const chosen = ((stbl === null) ? msan : al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + msan), msan));
            return ("import * as " + chosen + " from " + xarEscapeStr(mpath) + ";\n\n");
          }
        }
      } else {
        const mp0 = xarFmtModPath(mraw, "rust", kw);
        const mp = (al_truthy(xarInlineModP(mlow, stbl)) ? ("crate::" + mp0) : mp0);
        if ((!(onlyL === null))) {
          const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(al_str(alias), null)) : "");
          const rsOnly = (
            (al_truthy(xarInlineModP(mlow, stbl)) && (!(stbl === null)) && stbl.has("__has_traits"))
              ? xarRustOnlySyms(onlys, mlow, stbl, kw, null)
              : onlyL
          );
          return ("use " + mp + "::{" + stringJoin(rsOnly, ", ") + "};" + acmt + "\n\n");
        } else if (al_truthy(hasAl)) {
          return ("use " + mp + " as " + xarSanitizeIdent(al_str(alias), "rust", kw) + ";\n\n");
        } else {
          return ("use " + mp + "::*;\n\n");
        }
      }
    }
  }
}

/** Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust. */
export function xarWrapRustMods(segs: unknown, body: unknown, kw: unknown): unknown {
  if ((segs === null)) {
    return body;
  } else {
    const inner = xarWrapRustMods(tail(segs), body, kw);
    const nm = xarSanitizeIdent(head(segs), "rust", kw);
    return ("pub mod " + nm + " {\n" + xarIndentBlock(inner, "    ") + "}\n");
  }
}

/**
 * Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
 * Py/JS.
 */
export function xarCollectModFlatDefs(forms: unknown, lang: unknown, kw: unknown, mlow: unknown, used: unknown): unknown {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_equal(al_str(head(f)), "defun") ||
            al_equal(al_str(head(f)), "defun-local") ||
            al_equal(al_str(head(f)), "def") ||
            al_equal(al_str(head(f)), "def-")) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_equal(al_str(head(f)), "defmacro") && symbolp(head(tail(f))))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      const baseFn = xarSanitizeIdent(fraw, lang, kw);
      const flatFn = xarFixIdentHead((xarModFlatPfx(mlow, lang, kw) + "__" + baseFn), kw);
      return xarCollectModFlatDefs(rem, lang, kw, mlow, mapPut(used, flatFn, true));
    } else {
      return xarCollectModFlatDefs(rem, lang, kw, mlow, used);
    }
  }
}

/**
 * Seed the `used` set with all top-level and flattened inline-module function names to prevent local
 * binder shadowing.
 */
export function xarCollectTopDefsLoop(forms: unknown, lang: unknown, kw: unknown, curmod: unknown, used: unknown): unknown {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarCollectTopDefsLoop(rem, lang, kw, curmod, used);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if (((flen >= 3n) &&
        (((al_equal(hn, "defun") ||
              al_equal(hn, "defun-local") ||
              al_equal(hn, "def") ||
              al_equal(hn, "def-")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const baseFn = xarSanitizeIdent(fraw, lang, kw);
        const u1 = mapPut(used, baseFn, true);
        const u2 = (
          ((!(curmod === null)) && al_truthy(xarStrEq2(lang, "py", "js")))
            ? mapPut(u1, xarFixIdentHead((xarModFlatPfx(curmod, lang, kw) + "__" + baseFn), kw), true)
            : u1
        );
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, u2);
      } else if ((al_equal(hn, "module") &&
        (flen >= 2n) &&
        symbolp(head(tail(f))) &&
        al_truthy(xarStrEq2(lang, "py", "js")))) {
        const mlow = stringDowncase(al_str(head(tail(f))));
        const u1 = xarCollectModFlatDefs(tail(tail(f)), lang, kw, mlow, used);
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, u1);
      } else {
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, used);
      }
    }
  }
}

/**
 * Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
 * environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
 */
export function xarSeedDefNamesLoop(forms: unknown, rmap: unknown, lang: unknown, kw: unknown, curmod: unknown): unknown {
  if ((forms === null)) {
    return rmap;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("def-")) ||
            al_eq(head(f), sym("defun-local"))) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))))) {
      const [_fsym, raw, _tps] = xarSplitFnHdr(head(tail(f)));
      const base = xarSanitizeIdent(raw, lang, kw);
      const nm = (
        ((!(curmod === null)) && (al_equal(lang, "py") || al_equal(lang, "js")))
          ? xarFixIdentHead((xarModFlatPfx(curmod, lang, kw) + "__" + base), kw)
          : base
      );
      return xarSeedDefNamesLoop(tail(forms), mapPut(rmap, raw, nm), lang, kw, curmod);
    } else {
      return xarSeedDefNamesLoop(tail(forms), rmap, lang, kw, curmod);
    }
  }
}

/**
 * Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
 * form list, using canonical module-aware impl member names when `stbl` is supplied.
 */
export function xarEnvSeedTopDefsIn(forms0: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  const forms = xarExpandImplFormsIn(forms0, env, stbl, null);
  const kw = xarEnvKw(env);
  const u1 = xarCollectTopDefsLoop(forms, lang, kw, xarEnvCurmod(env), xarEnvUsed(env));
  const rm = xarSeedDefNamesLoop(forms, xarEnvRmap(env), lang, kw, xarEnvCurmod(env));
  return [rm, u1, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Populate a scope environment's `used` set and builtin-shadowing `rmap` without a symbol table. */
export function xarEnvSeedTopDefs(forms0: unknown, env: unknown, lang: unknown): unknown {
  return xarEnvSeedTopDefsIn(forms0, env, null, lang);
}

/** Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`). */
export function xarDocblockFormP(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = al_str(head(f));
    return (
      al_equal(hn, "def") ||
      (
        al_equal(hn, "def-") ||
        (
          al_equal(hn, "defun") ||
          (
            al_equal(hn, "defun-local") ||
            (
              al_equal(hn, "struct") ||
              (
                al_equal(hn, "defstruct") ||
                (
                  al_equal(hn, "data") ||
                  (
                    al_equal(hn, "type") ||
                    (
                      al_equal(hn, "module") ||
                      (
                        al_equal(hn, "defmacro") ||
                        (
                          al_equal(hn, "extern-c") ||
                          (al_equal(hn, "export-c") || (al_equal(hn, "trait") || al_equal(hn, "impl")))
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
  } else {
    return null;
  }
}

/** Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines. */
export function xarRenderDocPrefixLoop(lines: unknown, pfx: unknown, emptyLine: unknown, acc: unknown): unknown {
  if ((lines === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const clean = xarSanitizeComment(head(lines), null);
    const ln = (al_truthy(xarDocBlankLineP(clean)) ? emptyLine : (pfx + clean + "\n"));
    return xarRenderDocPrefixLoop(tail(lines), pfx, emptyLine, cons(ln, acc));
  }
}

/** Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `* /` sequences. */
export function xarRenderDocJsdocBody(lines: unknown, acc: unknown): unknown {
  if ((lines === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const clean = xarSanitizeComment(head(lines), true);
    const ln = (al_truthy(xarDocBlankLineP(clean)) ? " *\n" : (" * " + clean + "\n"));
    return xarRenderDocJsdocBody(tail(lines), cons(ln, acc));
  }
}

/** Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... * /`), Rust/C++20 (`///`), Go (`//`), or Erlang (`%%`). */
export function xarRenderDocblockLines(lines: unknown, lang: unknown): unknown {
  if ((lines === null)) {
    return "";
  } else if (al_equal(lang, "py")) {
    return xarRenderDocPrefixLoop(lines, "# ", "#\n", null);
  } else if ((al_equal(lang, "js") || al_equal(lang, "ts"))) {
    if ((tail(lines) === null)) {
      return ("/** " + xarSanitizeComment(head(lines), true) + " */\n");
    } else {
      return ("/**\n" + xarRenderDocJsdocBody(lines, null) + " */\n");
    }
  } else if (al_truthy(xarStrEq2(lang, "rust", "cpp"))) {
    return xarRenderDocPrefixLoop(lines, "/// ", "///\n", null);
  } else if (al_equal(lang, "go")) {
    return xarRenderDocPrefixLoop(lines, "// ", "//\n", null);
  } else if (al_equal(lang, "erl")) {
    return xarRenderDocPrefixLoop(lines, "%% ", "%%\n", null);
  } else {
    return "";
  }
}

/** Look up and render the scanned docblock for an indexed top-level or module-level declaration when present. */
export function xarRenderDocblockFor(f: unknown, docmap: unknown, docPfx: unknown, idx: unknown, lang: unknown): unknown {
  if (((docmap === null) || (al_len(docPfx) === 0n) || (!al_truthy(xarDocblockFormP(f))))) {
    return "";
  } else {
    const lines = docmap.get((docPfx + al_str(idx)));
    if ((lines === null)) {
      return "";
    } else {
      return xarRenderDocblockLines(lines, lang);
    }
  }
}

/**
 * Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
 * inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
 */
export function xarTsExtImportP(f: unknown, stbl: unknown): unknown {
  return (
    pairp(f) &&
    (
      symbolp(head(f)) &&
      (
        al_equal(al_str(head(f)), "import") &&
        (
          pairp(tail(f)) &&
          (
            symbolp(head(tail(f))) &&
            al_bool((!(al_truthy(xarInlineModP(stringDowncase(al_str(head(tail(f)))), stbl)))))
          )
        )
      )
    )
  );
}

/**
 * Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
 * nested modules), deduplicating individual `:only` bindings and aliases against `seen`.
 */
export function xarTsHoistModImports(forms: unknown, stbl: unknown, annotate: unknown, seen: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return [bytesConcat(reverse(acc)), seen];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (al_truthy(xarTsExtImportP(f, stbl))) {
      const [code, seen2] = xarTsRenderExtImportSeen(tail(f), stbl, seen);
      if ((al_len(code) === 0n)) {
        return xarTsHoistModImports(rem, stbl, annotate, seen2, acc);
      } else {
        const ann = (al_truthy(annotate) ? xarAnnotateLine(f, "ts") : "");
        return xarTsHoistModImports(rem, stbl, annotate, seen2, cons(code, cons(ann, acc)));
      }
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(al_str(head(f)), "module") &&
      (xarProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const [nested, seen2] = xarTsHoistModImports(tail(tail(f)), stbl, annotate, seen, null);
      return xarTsHoistModImports(rem, stbl, annotate, seen2, ((al_len(nested) === 0n) ? acc : cons(nested, acc)));
    } else {
      return xarTsHoistModImports(rem, stbl, annotate, seen, acc);
    }
  }
}

/**
 * Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
 * nested `pub mod` in Rust.
 */
export function xarRenderModuleEnv(form: unknown, env: unknown, stbl: unknown, lang: unknown, annotate: unknown, docmap: unknown, docPfx: unknown): unknown {
  const mname = al_str(head(tail(form)));
  const mlow = stringDowncase(mname);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarEnvEmptyS(lang, stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarEnvSeedTopDefsIn(body, menv0, stbl, lang);
  const bstr = xarRenderTopLoopEnv(body, stbl, lang, annotate, menv, docmap, docPfx, 0n, null);
  if (al_equal(lang, "py")) {
    return ("# module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
  } else if (al_equal(lang, "js")) {
    return ("// module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
  } else if (al_equal(lang, "ts")) {
    return ("export namespace " + xarFmtModPath(mname, "ts", xarStblKw(stbl, "ts")) + " {\n" + xarIndentBlock(bstr, "  ") + "}\n\n");
  } else {
    return (xarWrapRustMods(xarSplitDotLoop(mname, 0n, al_len(mname), 0n, null), bstr, xarStblKw(stbl, "rust")) + "\n");
  }
}

/** Pick the lowest unused `<base>_<k>` identifier for a disambiguated TypeScript external ES import. */
export function xarTsFreshImpId(base: unknown, k: unknown, taken: unknown): unknown {
  const cand = (base + "_" + al_str(k));
  if (taken.has(cand)) {
    return xarTsFreshImpId(base, al_wrap((k + 1n)), taken);
  } else {
    return cand;
  }
}

/** Seed a list of already-sanitized identifier strings into the TypeScript `taken` set. */
export function xarTsSeedIdList(ids: unknown, taken: unknown): unknown {
  if ((ids === null)) {
    return taken;
  } else {
    return xarTsSeedIdList(tail(ids), mapPut(taken, head(ids), true));
  }
}

/** Seed all variant constructor names of a top-level `(data ...)` declaration into TypeScript `taken`. */
export function xarTsSeedDataVariants(vs: unknown, kw: unknown, stbl: unknown, taken: unknown): unknown {
  if ((!pairp(vs))) {
    return taken;
  } else {
    const v = head(vs);
    const vraw = ((symbolp(v) && (!(v === null))) ? al_str(v) : ((pairp(v) && symbolp(head(v)) && (!(head(v) === null))) ? al_str(head(v)) : null));
    const t2 = ((vraw === null) ? taken : mapPut(taken, xarLookupPascal(vraw, stbl, kw), true));
    return xarTsSeedDataVariants(tail(vs), kw, stbl, t2);
  }
}

/**
 * Seed file-level TypeScript names already claimed by inline module roots, top-level declarations,
 * `data` variant constructors, and inline `(import ...)` aliases/bindings so external ES imports
 * never redeclare an existing file-scope binding.
 */
export function xarTsSeedTopTaken(forms: unknown, kw: unknown, stbl: unknown, taken: unknown): unknown {
  if ((forms === null)) {
    return taken;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarTsSeedTopTaken(rem, kw, stbl, taken);
    } else {
      const hn = al_str(head(f));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mraw = al_str(head(tail(f)));
        const r0 = head(xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null));
        const rid = xarSanitizeIdent(r0, "ts", kw);
        return xarTsSeedTopTaken(rem, kw, stbl, mapPut(taken, rid, true));
      } else if ((al_equal(hn, "import") &&
        (flen >= 2n) &&
        symbolp(head(tail(f))) &&
        al_truthy(xarInlineModP(stringDowncase(al_str(head(tail(f)))), stbl)))) {
        const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
        const t2 = ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys))) ? xarTsSeedIdList(xarSanSymList(onlys, "ts", kw, null), taken) : (al_truthy(hasAl) ? mapPut(taken, xarSanitizeIdent(al_str(alias), "ts", kw), true) : taken));
        return xarTsSeedTopTaken(rem, kw, stbl, t2);
      } else if (((flen >= 3n) &&
        (((al_equal(hn, "defun") ||
              al_equal(hn, "defun-local") ||
              al_equal(hn, "def") ||
              al_equal(hn, "def-")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        return xarTsSeedTopTaken(rem, kw, stbl, mapPut(taken, xarSanitizeIdent(fraw, "ts", kw), true));
      } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_ssym, sraw, _tps] = xarSplitTypeHdr(head(tail(f)));
        return xarTsSeedTopTaken(rem, kw, stbl, mapPut(taken, xarLookupPascal(sraw, stbl, kw), true));
      } else if ((al_equal(hn, "data") &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_dsym, draw, _tps] = xarSplitTypeHdr(head(tail(f)));
        const t1 = mapPut(taken, xarLookupPascal(draw, stbl, kw), true);
        return xarTsSeedTopTaken(rem, kw, stbl, xarTsSeedDataVariants(tail(tail(f)), kw, stbl, t1));
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, _tps] = xarSplitTypeHdr(head(tail(f)));
        return xarTsSeedTopTaken(rem, kw, stbl, mapPut(taken, xarLookupPascal(traw, stbl, kw), true));
      } else {
        return xarTsSeedTopTaken(rem, kw, stbl, taken);
      }
    }
  }
}

/**
 * Assign unique file-level TypeScript names for each `:only` symbol of an external import, reusing
 * the same name for identical `(module, symbol)` pairs.
 */
export function xarTsPrescanOnlyIds(onlyL: unknown, mlow: unknown, stbl: unknown, taken: unknown): unknown {
  if ((onlyL === null)) {
    return [stbl, taken];
  } else {
    const symId = head(onlyL);
    const okey = ("__ts_ext_only_" + mlow + ":" + symId);
    if (stbl.has(okey)) {
      return xarTsPrescanOnlyIds(tail(onlyL), mlow, stbl, taken);
    } else {
      const chosen = (taken.has(symId) ? xarTsFreshImpId(symId, 2n, taken) : symId);
      return xarTsPrescanOnlyIds(tail(onlyL), mlow, mapPut(stbl, okey, chosen), mapPut(taken, chosen, true));
    }
  }
}

/**
 * Walk all top-level and nested module forms to pre-assign collision-free file-scope identifiers for
 * external TypeScript ES imports, preserving deduplication for identical imports.
 */
export function xarTsPrescanImportsLoop(forms: unknown, kw: unknown, stbl: unknown, taken: unknown): unknown {
  if ((forms === null)) {
    return [stbl, taken];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (al_truthy(xarTsExtImportP(f, stbl))) {
      const mraw = al_str(head(tail(f)));
      const mlow = stringDowncase(mraw);
      const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
      const onlyL = (
        (al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))
          ? xarSanSymList(onlys, "ts", kw, null)
          : null
      );
      if ((!(onlyL === null))) {
        const [s1, t1] = xarTsPrescanOnlyIds(onlyL, mlow, stbl, taken);
        return xarTsPrescanImportsLoop(rem, kw, s1, t1);
      } else {
        const wantId = (
          al_truthy(hasAl)
            ? xarSanitizeIdent(al_str(alias), "ts", kw)
            : xarSanitizeIdent(mraw, "ts", kw)
        );
        const ikey = ("__ts_ext_id_" + mlow + ":" + wantId);
        if (stbl.has(ikey)) {
          return xarTsPrescanImportsLoop(rem, kw, stbl, taken);
        } else {
          const chosen = (taken.has(wantId) ? xarTsFreshImpId(wantId, 2n, taken) : wantId);
          return xarTsPrescanImportsLoop(rem, kw, mapPut(stbl, ikey, chosen), mapPut(taken, chosen, true));
        }
      }
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(al_str(head(f)), "module") &&
      (xarProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const [s1, t1] = xarTsPrescanImportsLoop(tail(tail(f)), kw, stbl, taken);
      return xarTsPrescanImportsLoop(rem, kw, s1, t1);
    } else {
      return xarTsPrescanImportsLoop(rem, kw, stbl, taken);
    }
  }
}

/** Precompute file-level disambiguated identifiers for all external TypeScript ES imports into `stbl`. */
export function xarTsPrescanImports(forms: unknown, stbl: unknown): unknown {
  const kw = xarStblKw(stbl, "ts");
  const taken0 = xarTsSeedTopTaken(forms, kw, stbl, new Map());
  const [stbl2, _t] = xarTsPrescanImportsLoop(forms, kw, stbl, taken0);
  return stbl2;
}

/**
 * Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
 * external TypeScript ES imports above `export namespace`).
 */
export function xarRenderModule(form: unknown, stbl: unknown, lang: unknown, annotate: unknown): unknown {
  const stbl1 = (al_equal(lang, "ts") ? xarTsPrescanImports([form], stbl) : stbl);
  const body = xarRenderModuleEnv(form, xarEnvEmptyS(lang, stbl1), stbl1, lang, annotate, new Map(), "");
  if (al_equal(lang, "ts")) {
    const [hoisted, _seen] = xarTsHoistModImports(tail(tail(form)), stbl1, annotate, new Map(), null);
    return (hoisted + body);
  } else {
    return body;
  }
}

/** Map an Alien FFI boundary type name to its Rust C-ABI type string. */
export function xarFfiRustTy(tname: string): string {
  if ((al_equal(tname, "i64") || al_equal(tname, "int"))) {
    return "i64";
  } else if (al_equal(tname, "u64")) {
    return "u64";
  } else if (al_equal(tname, "i32")) {
    return "i32";
  } else if (al_equal(tname, "u32")) {
    return "u32";
  } else if (al_equal(tname, "f64")) {
    return "f64";
  } else if (al_equal(tname, "f32")) {
    return "f32";
  } else if (al_equal(tname, "bool")) {
    return "bool";
  } else if (al_equal(tname, "c-ptr")) {
    return "*mut core::ffi::c_void";
  } else if (al_equal(tname, "c-str")) {
    return "*const core::ffi::c_char";
  } else if (al_equal(tname, "void")) {
    return "()";
  } else {
    return tname;
  }
}

/** Format typed FFI parameter list `((p1 t1) ...)` for Rust signatures or comment declarations. */
export function xarFfiFmtParamsLoop(ps: unknown, lang: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const p = head(ps);
    const pn = (
      (pairp(p) && symbolp(head(p)))
        ? xarSanitizeIdent(al_str(head(p)), lang, kw)
        : xarSanitizeIdent(al_str(p), lang, kw)
    );
    const pty = ((pairp(p) && pairp(tail(p))) ? head(tail(p)) : null);
    const ts = (al_truthy(xarFfiCfnTyP(pty)) ? xarFfiCfnText(pty, lang) : ((pty === null) ? "i64" : (al_equal(lang, "rust") ? xarFfiRustTy(stringDowncase(al_str(pty))) : stringDowncase(al_str(pty)))));
    return xarFfiFmtParamsLoop(tail(ps), lang, kw, cons((pn + ": " + ts), acc));
  }
}

/** Recognize a structured FFI v2 callback type `(c-fn ((p t) ...) -> ret)` in an extern-c parameter position. */
export function xarFfiCfnTyP(ty: unknown): boolean {
  return (
    pairp(ty) &&
    (
      symbolp(head(ty)) &&
      (
        al_equal(stringDowncase(al_str(head(ty))), "c-fn") &&
        (pairp(tail(ty)) && (pairp(tail(tail(ty))) && pairp(tail(tail(tail(ty))))))
      )
    )
  );
}

/** Collect the member type spellings of a `c-fn` parameter list (Rust C-ABI types for `rust`, Alien names otherwise). */
export function xarFfiCfnMemberTys(ps: unknown, lang: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const t0 = ((pairp(p) && pairp(tail(p))) ? stringDowncase(al_str(head(tail(p)))) : "i64");
    return xarFfiCfnMemberTys(tail(ps), lang, cons((al_equal(lang, "rust") ? xarFfiRustTy(t0) : t0), acc));
  }
}

/** Render a `c-fn` callback type: a Rust `extern "C" fn(..) -> R` pointer type, or `c-fn(..) -> R` text in comments. */
export function xarFfiCfnText(ty: unknown, lang: string): string {
  const ps = head(tail(ty));
  const rty = stringDowncase(al_str(nth(3n, ty)));
  const mts = stringJoin(xarFfiCfnMemberTys(ps, lang, null), ", ");
  if (al_equal(lang, "rust")) {
    return ("extern \"C\" fn(" + mts + ")" + (al_equal(rty, "void") ? "" : (" -> " + xarFfiRustTy(rty))));
  } else {
    return ("c-fn(" + mts + ") -> " + rty);
  }
}

/** Render-side canonical callback signature text `t1,t2->ret` for an `ffi-callback` parameter list and return type. */
export function xarFfiCbSigText(ps: unknown, rty: unknown): string {
  return (stringJoin(xarFfiCfnMemberTys(ps, "alien", null), ",") + "->" + stringDowncase(al_str(rty)));
}

/** Rewrite executable callbacks for target-language emitters, keeping syntax and data positions intact. */
export function xarFfiCbNormExpr(e: unknown): unknown {
  if ((!pairp(e))) {
    return e;
  } else {
    const hd = head(e);
    const args = tail(e);
    const hn = (symbolp(hd) ? stringDowncase(al_str(hd)) : "");
    if ((al_equal(hn, "quote") ||
      al_equal(hn, "__xa_vec_lit") ||
      al_equal(hn, "extern-c") ||
      al_equal(hn, "export-c"))) {
      return e;
    } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
      return [hd, xarFfiCbNormQq(head(args), 1n)];
    } else if ((al_equal(hn, "ffi-callback") &&
      (xarProperListLen(e) === 5n) &&
      symbolp(head(tail(e))) &&
      symbolp(nth(3n, e)) &&
      al_equal(al_str(nth(3n, e)), "->"))) {
      return [hd, head(tail(e)), xarFfiCbSigText(nth(2n, e), nth(4n, e))];
    } else if (((al_equal(hn, "case") || al_equal(hn, "match")) && pairp(args))) {
      return cons(hd, cons(xarFfiCbNormExpr(head(args)), xarFfiCbNormItems(tail(args), null)));
    } else if (al_equal(hn, "recv-match")) {
      return cons(hd, xarFfiCbNormItems(args, null));
    } else if (al_equal(hn, "cond")) {
      return cons(hd, xarFfiCbNormClauses(args, null));
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(args))) {
      return cons(hd, cons(xarFfiCbNormItems(head(args), null), xarFfiCbNormList(tail(args), null)));
    } else if (((al_equal(hn, "lambda") || al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(args))) {
      return cons(hd, cons(head(args), xarFfiCbNormList(tail(args), null)));
    } else if (((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "defmacro")) &&
      pairp(args) &&
      pairp(tail(args)))) {
      return cons(hd, cons(head(args), cons(head(tail(args)), xarFfiCbNormList(tail(tail(args)), null))));
    } else {
      return xarFfiCbNormList(e, null);
    }
  }
}

/** Walk quasiquoted data without rewriting it; only depth-one unquotes return to executable code. */
// local
function xarFfiCbNormQq(e: unknown, depth: bigint): unknown {
  if ((!pairp(e))) {
    return e;
  } else {
    const hd = head(e);
    const args = tail(e);
    const hn = ((symbolp(hd) && pairp(args) && (tail(args) === null)) ? stringDowncase(al_str(hd)) : "");
    if (al_equal(hn, "quasiquote")) {
      return [hd, xarFfiCbNormQq(head(args), al_wrap((depth + 1n)))];
    } else if ((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"))) {
      return [
        hd,
        (
          (depth === 1n)
            ? xarFfiCbNormExpr(head(args))
            : xarFfiCbNormQq(head(args), al_wrap((depth - 1n)))
        )
      ];
    } else {
      return cons(xarFfiCbNormQq(hd, depth), xarFfiCbNormQq(args, depth));
    }
  }
}

/** Keep case keys, match patterns, and let binders opaque while normalizing each executable tail. */
// local
function xarFfiCbNormItems(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return xarFfiCbRevOnto(acc, xs);
  } else {
    const it = head(xs);
    const item = (pairp(it) ? cons(head(it), xarFfiCbNormList(tail(it), null)) : it);
    return xarFfiCbNormItems(tail(xs), cons(item, acc));
  }
}

/** Normalize each executable test and body in a cond clause, not the clause spine itself. */
// local
function xarFfiCbNormClauses(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return xarFfiCbRevOnto(acc, xs);
  } else {
    return xarFfiCbNormClauses(tail(xs), cons(xarFfiCbNormList(head(xs), null), acc));
  }
}

/** Rewrite each element of (possibly improper) list `xs` with `xar-ffi-cb-norm-expr`, preserving any dotted tail. */
export function xarFfiCbNormList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarFfiCbNormList(tail(xs), cons(xarFfiCbNormExpr(head(xs)), acc));
  } else {
    return xarFfiCbRevOnto(acc, xarFfiCbNormExpr(xs));
  }
}

/** Cons reversed accumulator `racc` back onto tail `tl`, rebuilding a dotted list in original order. */
export function xarFfiCbRevOnto(racc: unknown, tl: unknown): unknown {
  if ((racc === null)) {
    return tl;
  } else {
    return xarFfiCbRevOnto(tail(racc), cons(head(racc), tl));
  }
}

/** Test whether any `ffi-callback` head occurs in `stk` (iterative), so callback-free programs skip normalization. */
export function xarFfiCbAnyP(stk: unknown): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if ((!pairp(e))) {
      return xarFfiCbAnyP(tail(stk));
    } else if ((symbolp(head(e)) && al_equal(stringDowncase(al_str(head(e))), "ffi-callback"))) {
      return true;
    } else {
      return xarFfiCbAnyP(cons(head(e), cons(tail(e), tail(stk))));
    }
  }
}

/** Normalize `ffi-callback` forms in a whole program before rendering (identity when the program has none). */
export function xarFfiCbNormForms(forms: unknown): unknown {
  if (al_truthy(xarFfiCbAnyP([forms]))) {
    return xarFfiCbNormList(forms, null);
  } else {
    return forms;
  }
}

/** Extract sanitized argument names from an FFI parameter list for Rust `export-c` forwarding calls. */
export function xarFfiArgNamesLoop(ps: unknown, lang: unknown, kw: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const p = head(ps);
    const pn = (
      (pairp(p) && symbolp(head(p)))
        ? xarSanitizeIdent(al_str(head(p)), lang, kw)
        : xarSanitizeIdent(al_str(p), lang, kw)
    );
    return xarFfiArgNamesLoop(tail(ps), lang, kw, cons(pn, acc));
  }
}

/** Extract the lowercased return type name following optional `->` in an FFI declaration tail. */
export function xarFfiRetName(tail_2: unknown): string {
  if ((pairp(tail_2) &&
    symbolp(head(tail_2)) &&
    al_equal(al_str(head(tail_2)), "->") &&
    pairp(tail(tail_2)))) {
    return stringDowncase(al_str(head(tail(tail_2))));
  } else if (pairp(tail_2)) {
    return stringDowncase(al_str(head(tail_2)));
  } else {
    return "void";
  }
}

/** Render `(extern-c alien-name "c_sym" ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang. */
export function xarRenderExternC(f: unknown, env: unknown, lang: unknown): string {
  const kw = xarEnvKw(env);
  const aname = (pairp(tail(f)) ? al_str(head(tail(f))) : "extern_fn");
  const csym = ((pairp(tail(f)) && pairp(tail(tail(f)))) ? al_str(nth(2n, f)) : aname);
  const ps = ((xarProperListLen(f) >= 4n) ? nth(3n, f) : null);
  const rtail = ((xarProperListLen(f) >= 5n) ? tail(tail(tail(tail(f)))) : null);
  const rname = xarFfiRetName(rtail);
  const san = xarSanitizeIdent(aname, lang, kw);
  const pstr = xarFfiFmtParamsLoop(ps, lang, kw, null);
  const csan = xarSanitizeComment(csym, null);
  if (al_equal(lang, "rust")) {
    const retS = (al_equal(rname, "void") ? "" : (" -> " + xarFfiRustTy(rname)));
    const lnk = (al_equal(san, csym) ? "" : ("    #[link_name = " + xarEscapeStr(csym) + "]\n"));
    return ("// !caps: !ffi\nextern \"C\" {\n" + lnk + "    pub fn " + san + "(" + pstr + ")" + retS + ";\n}\n\n");
  } else if (al_equal(lang, "py")) {
    return ("# !caps: !ffi\n# extern-c: " + xarSanitizeComment(aname, null) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n");
  } else if (al_equal(lang, "erl")) {
    return ("% !caps: !ffi\n% extern-c: " + xarSanitizeComment(aname, null) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n");
  } else {
    return ("// !caps: !ffi\n// extern-c: " + xarSanitizeComment(aname, null) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n");
  }
}

/** Render `(export-c "c_sym" alien-fn ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang. */
export function xarRenderExportC(f: unknown, env: unknown, lang: unknown): string {
  const kw = xarEnvKw(env);
  const csym = (pairp(tail(f)) ? al_str(head(tail(f))) : "export_fn");
  const afn = ((pairp(tail(f)) && pairp(tail(tail(f)))) ? al_str(nth(2n, f)) : csym);
  const ps = ((xarProperListLen(f) >= 4n) ? nth(3n, f) : null);
  const rtail = ((xarProperListLen(f) >= 5n) ? tail(tail(tail(tail(f)))) : null);
  const rname = xarFfiRetName(rtail);
  const pstr = xarFfiFmtParamsLoop(ps, lang, kw, null);
  const csan = xarSanitizeComment(csym, null);
  const asan = xarSanitizeComment(afn, null);
  if (al_equal(lang, "rust")) {
    const fnSan = xarSanitizeIdent(afn, "rust", kw);
    const argsS = xarFfiArgNamesLoop(ps, "rust", kw, null);
    const isVoid = al_equal(rname, "void");
    const retS = (al_truthy(isVoid) ? "" : (" -> " + xarFfiRustTy(rname)));
    const callS = (fnSan + "(" + argsS + ")" + (al_truthy(isVoid) ? ";" : ""));
    return ("#[no_mangle]\npub extern \"C\" fn " + csym + "(" + pstr + ")" + retS + " {\n    " + callS + "\n}\n\n");
  } else if (al_equal(lang, "py")) {
    return ("# export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n");
  } else if (al_equal(lang, "erl")) {
    return ("% export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n");
  } else {
    return ("// export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n");
  }
}

/** Return true when a top-level or module form renders as a declaration item rather than a bare statement. */
export function xarTopDeclFormP(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = al_str(head(f));
    const flen = xarProperListLen(f);
    return al_or(
      (
        (al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-"))
          ? ((flen >= 3n) ? xarFnHdrP(head(tail(f))) : null)
          : null
      ),
      () => (
        (al_equal(hn, "defmacro") && (flen >= 3n) && symbolp(head(tail(f))))
          ? true
          : al_or(
            (
              al_truthy(xarStrEq2(hn, "defstruct", "struct"))
                ? (
                  al_bool((flen >= 2n)) &&
                  (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                )
                : null
            ),
            () => (
              (al_equal(hn, "data") &&
                (flen >= 2n) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))
                ? true
                : (
                  (al_equal(hn, "type") &&
                    (flen >= 3n) &&
                    (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))
                    ? true
                    : (
                      al_equal(hn, "export")
                        ? true
                        : (
                          al_equal(hn, "import")
                            ? true
                            : (
                              al_equal(hn, "extern-c")
                                ? true
                                : (
                                  al_equal(hn, "export-c")
                                    ? true
                                    : (
                                      (al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))
                                        ? true
                                        : al_or(xarTraitFormP(f), () => xarImplFormP(f))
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
  } else {
    return null;
  }
}

/**
 * Dispatch a single top-level or module-level form
 * (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
 */
export function xarRenderTopFormEnv(f: unknown, env: unknown, stbl: unknown, lang: unknown, annotate: unknown, docmap: unknown, docPfx: unknown, idx: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = al_str(head(f));
    const flen = xarProperListLen(f);
    if (((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-")) &&
      (flen >= 3n) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      return xarRenderDefunEnv(f, xarStrEq2(hn, "defun-local", "def-"), env, stbl, lang);
    } else if ((al_equal(hn, "defmacro") && (flen >= 3n) && symbolp(head(tail(f))))) {
      return xarRenderDefunEnvEx(f, null, true, env, stbl, lang);
    } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderDefstructEnv(f, env, stbl, lang);
    } else if ((al_equal(hn, "data") &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderDataEnv(f, env, stbl, lang);
    } else if ((al_equal(hn, "type") &&
      (flen >= 3n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderTypeAliasEnv(f, env, stbl, lang);
    } else if (al_equal(hn, "export")) {
      return xarRenderExport(tail(f), lang);
    } else if (al_equal(hn, "extern-c")) {
      return xarRenderExternC(f, env, lang);
    } else if (al_equal(hn, "export-c")) {
      return xarRenderExportC(f, env, lang);
    } else if (al_equal(hn, "import")) {
      if ((al_equal(lang, "ts") && (!(xarEnvCurmod(env) === null)) && al_truthy(xarTsExtImportP(f, stbl)))) {
        return "";
      } else {
        return xarRenderImportIn(tail(f), lang, stbl);
      }
    } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const cpfx = (al_equal(docPfx, "t:") ? ("m:" + al_str(idx) + ":") : "");
      return xarRenderModuleEnv(f, env, stbl, lang, annotate, docmap, cpfx);
    } else if (al_truthy(xarTraitFormP(f))) {
      return xarRenderTraitEnv(f, env, stbl, lang);
    } else if (al_truthy(xarImplFormP(f))) {
      return xarRenderImplEnv(f, env, stbl, lang);
    } else if (al_equal(lang, "rust")) {
      return ("pub fn al_toplevel() {\n" + xarRenderStmts([f], "void", 1n, env, stbl, "rust", null) + "}\n\n");
    } else if ((al_truthy(xarStrEq2(lang, "js", "ts")) && al_truthy(xarStmtNeedsBlockP(f, null)))) {
      return ("{\n" + xarRenderStmts([f], "void", 1n, env, stbl, lang, null) + "}\n\n");
    } else {
      return (xarRenderStmts([f], "void", 0n, env, stbl, lang, null) + "\n");
    }
  } else if (al_equal(lang, "rust")) {
    return ("pub fn al_toplevel() {\n" + xarRenderStmts([f], "void", 1n, env, stbl, "rust", null) + "}\n\n");
  } else {
    return (xarRenderStmts([f], "void", 0n, env, stbl, lang, null) + "\n");
  }
}

/**
 * Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
 * TypeScript ES import hoisting/deduplication, Rust top-level statement wrapping, and `--annotate`.
 */
export function xarRenderTopLoopEnvFull(forms: unknown, stbl: unknown, lang: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, idx: unknown, seen: unknown, rustTops: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if ((rustTops === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const [tlNm, _e] = xarEnvAlloc(sym("al_toplevel"), env, "rust", true);
      const tlFn = ("pub fn " + tlNm + "() {\n" + bytesConcat(reverse(rustTops)) + "}\n\n");
      return bytesConcat(reverse(cons(tlFn, acc)));
    }
  } else {
    const f = head(forms);
    const isImp = (pairp(f) && (symbolp(head(f)) && al_equal(al_str(head(f)), "import")));
    const isTopTs = (al_equal(lang, "ts") && al_bool((xarEnvCurmod(env) === null)));
    const isTopTsMod = (
      al_truthy(isTopTs)
        ? (
          pairp(f) &&
          (
            symbolp(head(f)) &&
            (
              al_equal(al_str(head(f)), "module") &&
              (al_bool((xarProperListLen(f) >= 2n)) && symbolp(head(tail(f))))
            )
          )
        )
        : null
    );
    const env2 = (al_truthy(isImp) ? xarEnvApplyImport(env, f, stbl, lang) : env);
    if ((al_equal(lang, "rust") && (!al_truthy(xarTopDeclFormP(f))))) {
      const ann = (al_truthy(annotate) ? ("    " + xarAnnotateLine(f, "rust")) : "");
      const st0 = (
        al_truthy(xarStmtNeedsBlockP(f, null))
          ? ("    {\n" + xarRenderStmts([f], "void", 2n, env, stbl, "rust", null) + "    }\n")
          : xarRenderStmts([f], "void", 1n, env, stbl, "rust", null)
      );
      return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen, cons((ann + st0), rustTops), acc);
    } else if ((al_truthy(isTopTs) && al_truthy(isImp) && al_truthy(xarTsExtImportP(f, stbl)))) {
      const [code, seen2] = xarTsRenderExtImportSeen(tail(f), stbl, seen);
      if ((al_len(code) === 0n)) {
        return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen2, rustTops, acc);
      } else {
        const ann = (al_truthy(annotate) ? xarAnnotateLine(f, lang) : "");
        const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, lang);
        return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen2, rustTops, cons(code, cons(doc, cons(ann, acc))));
      }
    } else {
      const code = xarRenderTopFormEnv(f, env, stbl, lang, annotate, docmap, docPfx, idx);
      if ((al_truthy(isImp) && (al_len(code) === 0n))) {
        return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen, rustTops, acc);
      } else if (al_truthy(isTopTsMod)) {
        const [hoisted, seen2] = xarTsHoistModImports(tail(tail(f)), stbl, annotate, seen, null);
        const ann = (al_truthy(annotate) ? xarAnnotateLine(f, lang) : "");
        const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, lang);
        return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen2, rustTops, cons(code, cons(doc, cons(ann, ((al_len(hoisted) === 0n) ? acc : cons(hoisted, acc))))));
      } else {
        const ann = (al_truthy(annotate) ? xarAnnotateLine(f, lang) : "");
        const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, lang);
        return xarRenderTopLoopEnvFull(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen, rustTops, cons(code, cons(doc, cons(ann, acc))));
      }
    }
  }
}

/**
 * Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
 * TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
 */
export function xarRenderTopLoopEnvSeen(forms: unknown, stbl: unknown, lang: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, idx: unknown, seen: unknown, acc: unknown): unknown {
  return xarRenderTopLoopEnvFull(forms, stbl, lang, annotate, env, docmap, docPfx, idx, seen, null, acc);
}

/**
 * Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
 * `--annotate` comments.
 */
export function xarRenderTopLoopEnv(forms: unknown, stbl: unknown, lang: unknown, annotate: unknown, env: unknown, docmap: unknown, docPfx: unknown, idx: unknown, acc: unknown): unknown {
  return xarRenderTopLoopEnvSeen(forms, stbl, lang, annotate, env, docmap, docPfx, idx, new Map(), acc);
}

