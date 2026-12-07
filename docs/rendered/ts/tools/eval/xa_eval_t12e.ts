// [Alien pure view (ts) | 64 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Capability names a definite effect clause may carry (`!dyn` admits every effect, so it is never definite). */
export function xaeT12eCapNameP(s: unknown): boolean {
  return (
    stringp(s) &&
    (
      al_equal(s, "!io") ||
      (
        al_equal(s, "!fs-ro") ||
        (
          al_equal(s, "!fs-rw") ||
          (
            al_equal(s, "!fs") ||
            (
              al_equal(s, "!net") ||
              (
                al_equal(s, "!exec") ||
                (
                  al_equal(s, "!actors") ||
                  (al_equal(s, "!jit") || (al_equal(s, "!try") || al_equal(s, "!ffi")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** True when every element of a proper list is a capability name. */
export function xaeT12eAllCapsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaeT12eCapNameP(xaeT12sNm(head(xs))))) {
    return xaeT12eAllCapsP(tail(xs));
  } else {
    return null;
  }
}

/** Lowercase capability names of a capability list. */
export function xaeT12eCapNames(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return xaeT12sUniq(reverse(acc), null);
  } else {
    return xaeT12eCapNames(tail(xs), cons(xaeT12sNm(head(xs)), acc));
  }
}

/**
 * Definite effect set of an effect clause or effect type argument: `!pure` is the empty set (nil), a capability
 * or a non-empty capability list is its names; an effect variable, `!dyn`, `()` or anything else is `unk`.
 */
export function xaeT12eEffOf(x: unknown): unknown {
  const nm = xaeT12sNm(x);
  if (al_equal(nm, "!pure")) {
    return null;
  } else if (al_truthy(xaeT12eCapNameP(nm))) {
    return [nm];
  } else if ((pairp(x) && al_truthy(xaeProperListP(x)) && al_truthy(xaeT12eAllCapsP(x)))) {
    return xaeT12eCapNames(x, null);
  } else {
    return sym("unk");
  }
}

/** Union of two effect name lists. */
export function xaeT12eUnion(a: unknown, b: unknown): unknown {
  return xaeT12sUniq(append(a, b), null);
}

/** Compiler-style display of an effect set: `()` when empty, the single name, or a parenthesized list. */
export function xaeT12eEffDisp(effs: unknown): string {
  if ((effs === null)) {
    return "()";
  } else if ((tail(effs) === null)) {
    return head(effs);
  } else {
    return ("(" + xaeT12eJoin(effs, "") + ")");
  }
}

/** Space-separated join of effect names. */
export function xaeT12eJoin(xs: unknown, acc: string): string {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xaeT12eJoin(tail(xs), (al_equal(acc, "") ? head(xs) : (acc + " " + head(xs))));
  }
}

/** Key under which the audit stores its struct table in its private copy of the declaration map. */
export function xaeT12eSkey(): unknown {
  return sym("__xa_t12s_structs");
}

/** Struct table entry #(params fields) of a lowercase struct name, or nil (params are lowercase strings, `!e` kept). */
export function xaeT12eStruct(nm: unknown, smap: unknown): unknown {
  const tbl = (smap.get(xaeT12eSkey()) ?? null);
  if ((tbl === null)) {
    return null;
  } else {
    return (tbl.get(nm) ?? null);
  }
}

/** Field type expressions of a struct form's field list, or `bad` when a field is not a plain `(name T ...)` spec. */
export function xaeT12eFieldTys(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return reverse(acc);
  } else if ((pairp(fs) &&
    pairp(head(fs)) &&
    al_truthy(xaeT12sNm(head(head(fs)))) &&
    pairp(tail(head(fs))) &&
    al_truthy(xaeProperListP(head(fs))))) {
    return xaeT12eFieldTys(tail(fs), cons(head(tail(head(fs))), acc));
  } else {
    return sym("bad");
  }
}

/** Lowercase names of a struct header's parameters. */
export function xaeT12eHdrParams(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    return xaeT12eHdrParams(tail(ps), cons(xaeT12sNm(head(ps)), acc));
  }
}

/**
 * Records one `struct` / `defstruct` form in the struct table; a malformed one, or a name declared twice, is
 * recorded as `bad` so no check relies on it.
 */
export function xaeT12eAddStruct(f: unknown, acc: unknown): unknown {
  const hdr = head(tail(f));
  const nm = (pairp(hdr) ? xaeT12sNm(head(hdr)) : xaeT12sNm(hdr));
  const ps = (pairp(hdr) ? xaeT12eHdrParams(tail(hdr), null) : null);
  const fs = xaeT12eFieldTys(tail(tail(f)), null);
  if ((nm === null)) {
    return acc;
  } else if ((acc.has(nm) || al_eq(fs, sym("bad")) || (!al_truthy(xaeProperListP(f))))) {
    return mapPut(acc, nm, sym("bad"));
  } else {
    return mapPut(acc, nm, [ps, fs]);
  }
}

/** Collects every top-level struct declaration (inside `progn`, `module` and `__xa_mod_top` wrappers). */
export function xaeT12eCollectStructs(forms: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hn = xaeT12sHd(f);
    if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
      return xaeT12eCollectStructs(tail(forms), xaeT12eCollectStructs(tail(f), acc));
    } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
      return xaeT12eCollectStructs(tail(forms), xaeT12eCollectStructs([nth(2n, f)], acc));
    } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) && pairp(tail(f)))) {
      return xaeT12eCollectStructs(tail(forms), xaeT12eAddStruct(f, acc));
    } else {
      return xaeT12eCollectStructs(tail(forms), acc);
    }
  }
}

/** The one effect parameter of a struct whose header declares exactly that (`(struct (Router !e) ...)`), or nil. */
export function xaeT12eSoleEffParam(st: unknown): unknown {
  if ((vecp(st) &&
    pairp(al_at(st, 0n)) &&
    (tail(al_at(st, 0n)) === null) &&
    stringp(head(al_at(st, 0n))) &&
    (al_len(head(al_at(st, 0n))) > 1n) &&
    (al_at(head(al_at(st, 0n)), 0n) === 33n))) {
    return head(al_at(st, 0n));
  } else {
    return null;
  }
}

/**
 * Static type of an annotation the T12 table does not cover: `(S E)` on a struct whose only parameter is an effect
 * parameter, with a definite effect argument, is `#(nom s effs)`; a `fn` type with a definite effect clause is
 * `#(fnref effs)`; anything else is unknown.
 */
export function xaeT12eAppSty(et: unknown, hd: string, smap: unknown, tpset: unknown): unknown {
  const n = xaeProperListLenLoop(tail(et), 0n);
  if (tpset.has(hd)) {
    return null;
  } else if (((al_equal(hd, "fn") || al_equal(hd, "function")) && (n === 3n))) {
    const ef = xaeT12eEffOf(nth(3n, et));
    if (al_eq(ef, sym("unk"))) {
      return null;
    } else {
      return [sym("fnref"), ef];
    }
  } else if (((n === 1n) && (!(xaeT12eSoleEffParam(xaeT12eStruct(hd, smap)) === null)))) {
    const ef = xaeT12eEffOf(head(tail(et)));
    if (al_eq(ef, sym("unk"))) {
      return null;
    } else {
      return [sym("nom"), hd, ef];
    }
  } else {
    return null;
  }
}

/** Display of a nominal effect type, `(router !io)`. */
export function xaeT12eNomDisp(s: unknown): string {
  return ("(" + al_at(s, 1n) + " " + xaeT12eEffDisp(al_at(s, 2n)) + ")");
}

/** Lower bound on the effects a reference to top-level function `nm` carries (nil when none is known). */
export function xaeT12eFnEffs(nm: string, cx: unknown): unknown {
  return al_map_get_or(xaeT12sCxEffmap(cx), nm, null);
}

/** Static type of a free symbol naming a top-level function with a known non-empty effect, or nil. */
export function xaeT12eSymSty(nm: string, cx: unknown): unknown {
  const ef = xaeT12eFnEffs(nm, cx);
  if ((ef === null)) {
    return null;
  } else {
    return [sym("fnref"), ef];
  }
}

/** Static type of a `lambda` literal whose body definitely performs an effect, or nil. */
export function xaeT12eLambdaSty(args: unknown, env: unknown, cx: unknown): unknown {
  if ((!pairp(args))) {
    return null;
  } else {
    const ef = xaeT12eScan(xaeT12ePushAll(xaeT12sBody(tail(args)), xaeT12sBindParams(head(args), env, cx), null), cx, null);
    if ((ef === null)) {
      return null;
    } else {
      return [sym("fnref"), ef];
    }
  }
}

/**
 * Effects one constructor argument lends the struct's effect parameter `ep` through field type `fty`: a `fn`
 * field whose effect clause is `ep` takes the argument's function effects, a `(S2 ep)` field its nominal effects.
 */
export function xaeT12eFieldEffs(fty: unknown, ep: string, s: unknown): unknown {
  if ((!(pairp(fty) && al_truthy(xaeProperListP(fty))))) {
    return null;
  } else if (((al_equal(xaeT12sHd(fty), "fn") || al_equal(xaeT12sHd(fty), "function")) &&
    (xaeProperListLenLoop(fty, 0n) === 4n) &&
    al_equal(xaeT12sNm(nth(3n, fty)), ep) &&
    al_eq(xaeT12sTag(s), sym("fnref")))) {
    return al_at(s, 1n);
  } else if (((xaeProperListLenLoop(fty, 0n) === 2n) &&
    al_equal(xaeT12sNm(head(tail(fty))), ep) &&
    al_eq(xaeT12sTag(s), sym("nom")) &&
    al_equal(xaeT12sHd(fty), al_at(s, 1n)))) {
    return al_at(s, 2n);
  } else {
    return null;
  }
}

/** Union of the effects every constructor argument lends the effect parameter, a lower bound on the instance's. */
export function xaeT12eCtorEffs(ftys: unknown, args: unknown, ep: string, env: unknown, cx: unknown, acc: unknown): unknown {
  if (((!pairp(ftys)) || (!pairp(args)))) {
    return acc;
  } else {
    return xaeT12eCtorEffs(tail(ftys), tail(args), ep, env, cx, xaeT12eUnion(acc, xaeT12eFieldEffs(head(ftys), ep, xaeT12sSty(head(args), env, cx))));
  }
}

/**
 * Static type of `(make-S a ...)` for a struct whose only parameter is an effect parameter: `#(nom s effs)` with
 * the effects its arguments lend that parameter (a lower bound), or nil for any other call.
 */
export function xaeT12eCtorSty(hn: string, args: unknown, env: unknown, cx: unknown): unknown {
  if ((!((al_len(hn) > 5n) && al_equal(al_sub(hn, 0n, 5n), "make-")))) {
    return null;
  } else {
    const sn = al_sub(hn, 5n, al_len(hn));
    const st = xaeT12eStruct(sn, xaeT12sCxSmap(cx));
    const ep = xaeT12eSoleEffParam(st);
    if (((ep === null) ||
      (al_map_get_or(xaeT12sCxCounts(cx), hn, 0n) > 0n) ||
      (!(xaeProperListLenLoop(args, 0n) === xaeProperListLenLoop(al_at(st, 1n), 0n))))) {
      return null;
    } else {
      return [sym("nom"), sn, xaeT12eCtorEffs(al_at(st, 1n), args, ep, env, cx, null)];
    }
  }
}

/**
 * Nominal element type shared by every element of a container literal, effects unioned, or nil when an element
 * is not a nominal effect type of the same struct.
 */
export function xaeT12eNomsJoin(xs: unknown, env: unknown, cx: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return acc;
  } else {
    const s = xaeT12sSty(head(xs), env, cx);
    if ((!(al_eq(xaeT12sTag(s), sym("nom"))))) {
      return null;
    } else if ((acc === null)) {
      return xaeT12eNomsJoin(tail(xs), env, cx, s);
    } else if (al_equal(al_at(s, 1n), al_at(acc, 1n))) {
      return xaeT12eNomsJoin(tail(xs), env, cx, [sym("nom"), al_at(s, 1n), xaeT12eUnion(al_at(acc, 2n), al_at(s, 2n))]);
    } else {
      return null;
    }
  }
}

/**
 * Static type of a `(vec e ...)` / `(list e ...)` literal of nominal effect values: `#(vlit nom n)` or `#(llit nom)`
 * (flow checks only: `car` of a heterogeneous list keeps its first element's type, never this join).
 */
export function xaeT12eLitSty(hn: string, args: unknown, env: unknown, cx: unknown): unknown {
  const j = (pairp(args) ? xaeT12eNomsJoin(args, env, cx, null) : null);
  if ((j === null)) {
    return null;
  } else if (al_equal(hn, "vec")) {
    return [sym("vlit"), j, xaeProperListLenLoop(args, 0n)];
  } else {
    return [sym("llit"), j];
  }
}

/**
 * Effects every call of a builtin performs, from the capability table the runtime check uses (`xae-bi-cap-name`,
 * mirroring the compiler's `xa-op-required-cap`): `!io`, `!fs-rw`, ... or the parts of a composite such as `io+fs-ro`.
 */
export function xaeT12eBiEffs(hn: string): unknown {
  const cn = xaeBiCapName(hn);
  if ((cn === null)) {
    return null;
  } else {
    return xaeT12eCapParts(cn, 0n, 0n, null);
  }
}

/** Splits a capability name on `+` into `!`-prefixed effect names. */
export function xaeT12eCapParts(cn: string, start: bigint, i: bigint, acc: unknown): unknown {
  if ((i >= al_len(cn))) {
    return reverse(cons(("!" + al_sub(cn, start, i)), acc));
  } else if ((al_at(cn, i) === 43n)) {
    return xaeT12eCapParts(cn, al_wrap((i + 1n)), al_wrap((i + 1n)), cons(("!" + al_sub(cn, start, i)), acc));
  } else {
    return xaeT12eCapParts(cn, start, al_wrap((i + 1n)), acc);
  }
}

/** Pushes every expression of a body onto the effect-scan worklist under scope `env`. */
export function xaeT12ePushAll(xs: unknown, env: unknown, rem: unknown): unknown {
  if ((!pairp(xs))) {
    return rem;
  } else {
    return xaeT12ePushAll(tail(xs), env, cons(cons(head(xs), env), rem));
  }
}

/** Scope with every symbol of a binder list or pattern bound as an unknown local (over-shadowing only hides calls). */
export function xaeT12eShadow(x: unknown, env: unknown): unknown {
  return xaeT12sBindAllSyms([x], env);
}

/** Scope with the name of every `let` binding bound as an unknown local. */
export function xaeT12eShadowBnds(bnds: unknown, env: unknown): unknown {
  if ((!pairp(bnds))) {
    return env;
  } else {
    const nm = xaeT12sBndName(head(bnds));
    return xaeT12eShadowBnds(tail(bnds), ((nm === null) ? env : mapPut(env, nm, null)));
  }
}

/** Pushes every `let` binding initializer onto the effect-scan worklist under scope `env`. */
export function xaeT12ePushInits(bnds: unknown, env: unknown, rem: unknown): unknown {
  if ((!pairp(bnds))) {
    return rem;
  } else {
    return xaeT12ePushInits(tail(bnds), env, (
      (pairp(head(bnds)) && pairp(tail(head(bnds))))
        ? cons(cons(head(tail(head(bnds))), env), rem)
        : rem
    ));
  }
}

/** Pushes the bodies of `case` clauses (never their unevaluated keys) onto the effect-scan worklist. */
export function xaeT12ePushArms(cls: unknown, env: unknown, rem: unknown): unknown {
  if ((!pairp(cls))) {
    return rem;
  } else {
    return xaeT12ePushArms(tail(cls), env, (pairp(head(cls)) ? xaeT12ePushAll(tail(head(cls)), env, rem) : rem));
  }
}

/**
 * Effects the head call of one form performs itself: an unshadowed effectful builtin, a top-level function with a
 * known effect, or `funcall` / `apply` of a local whose declared `fn` type carries one.
 */
export function xaeT12eHeadEffs(hn: string, args: unknown, env: unknown, cx: unknown): unknown {
  if (env.has(hn)) {
    return null;
  } else if (al_truthy(xaeT12sBiP(hn, env, cx))) {
    if (((al_equal(hn, "funcall") || al_equal(hn, "apply")) && pairp(args) && symbolp(head(args)))) {
      const s = xaeT12sSty(head(args), env, cx);
      if (al_eq(xaeT12sTag(s), sym("fnref"))) {
        return al_at(s, 1n);
      } else {
        return null;
      }
    } else {
      return xaeT12eBiEffs(hn);
    }
  } else {
    return xaeT12eFnEffs(hn, cx);
  }
}

/**
 * Worklist scan collecting a lower bound on the effects evaluating the queued `(expr . scope)` items performs.
 * Bodies of `lambda`s an expression merely creates are latent and skipped, except a `lambda` applied directly by
 * `funcall`; quoted data, `case` keys, nested definitions and pattern-binding forms are skipped too.
 */
export function xaeT12eScan(stk: unknown, cx: unknown, acc: unknown): unknown {
  if ((!pairp(stk))) {
    return acc;
  } else {
    const e = head(head(stk));
    const env = tail(head(stk));
    const rem = tail(stk);
    const hn = xaeT12sHd(e);
    if ((!pairp(e))) {
      return xaeT12eScan(rem, cx, acc);
    } else if ((hn === null)) {
      return xaeT12eScan(xaeT12ePushAll(e, env, rem), cx, acc);
    } else if (env.has(hn)) {
      return xaeT12eScan(xaeT12ePushAll(tail(e), env, rem), cx, acc);
    } else if ((al_truthy(xaeT12sOpaqueP(hn)) ||
      al_truthy(xaeT12sDefHeadP(hn)) ||
      al_equal(hn, "lambda") ||
      al_equal(hn, "match") ||
      al_equal(hn, "recv-match"))) {
      return xaeT12eScan(rem, cx, acc);
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(tail(e)))) {
      const env2 = xaeT12eShadowBnds(head(tail(e)), env);
      return xaeT12eScan(xaeT12ePushInits(head(tail(e)), (al_equal(hn, "let*") ? env2 : env), xaeT12ePushAll(tail(tail(e)), env2, rem)), cx, acc);
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(tail(e)) && pairp(tail(tail(e))))) {
      return xaeT12eScan(cons(
        cons(nth(2n, e), env),
        xaeT12ePushAll(tail(tail(tail(e))), xaeT12eShadow(head(tail(e)), env), rem)
      ), cx, acc);
    } else if ((al_equal(hn, "let") ||
      al_equal(hn, "let*") ||
      al_equal(hn, "par-let") ||
      al_equal(hn, "bind") ||
      al_equal(hn, "mv-let"))) {
      return xaeT12eScan(rem, cx, acc);
    } else if (al_equal(hn, "case")) {
      return xaeT12eScan((
        pairp(tail(e))
          ? cons(cons(head(tail(e)), env), xaeT12ePushArms(tail(tail(e)), env, rem))
          : rem
      ), cx, acc);
    } else if ((al_equal(hn, "funcall") &&
      al_truthy(xaeT12sBiP(hn, env, cx)) &&
      pairp(tail(e)) &&
      al_equal(xaeT12sHd(head(tail(e))), "lambda") &&
      pairp(tail(head(tail(e)))))) {
      return xaeT12eScan(xaeT12ePushAll(xaeT12sBody(tail(tail(head(tail(e))))), xaeT12sBindParams(head(tail(head(tail(e)))), env, cx), xaeT12ePushAll(tail(tail(e)), env, rem)), cx, acc);
    } else {
      return xaeT12eScan(xaeT12ePushAll(tail(e), env, rem), cx, xaeT12eUnion(acc, xaeT12eHeadEffs(hn, tail(e), env, cx)));
    }
  }
}

/** Top-level definitions in program order (inside `progn`, `module` and `__xa_mod_top` wrappers). */
export function xaeT12eTopDefs(forms: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hn = xaeT12sHd(f);
    if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
      return xaeT12eTopDefs(tail(forms), xaeT12eTopDefs(tail(f), acc));
    } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
      return xaeT12eTopDefs(tail(forms), xaeT12eTopDefs([nth(2n, f)], acc));
    } else if ((al_truthy(xaeT12sDefHeadP(hn)) && (!(xaeT12sDefName(f) === null)))) {
      return xaeT12eTopDefs(tail(forms), cons(f, acc));
    } else {
      return xaeT12eTopDefs(tail(forms), acc);
    }
  }
}

/**
 * Effects one top-level definition's body definitely performs, under the current effect table; nil for a name
 * defined more than once or a header with effect parameters (its effect depends on the call).
 */
export function xaeT12eDefEffs(f: unknown, cx: unknown): unknown {
  const hinfo = xaeParseFnHdr(head(tail(f)));
  const nm = xaeT12sDefName(f);
  if (((al_map_get_or(xaeT12sCxCounts(cx), nm, 0n) > 1n) || (!(al_at(hinfo, 3n) === null)))) {
    return null;
  } else {
    const cx2 = [
      al_str(al_at(hinfo, 0n)),
      al_at(hinfo, 2n),
      xaeT12sCxSigs(cx),
      xaeT12sCxSmap(cx),
      xaeT12sCxCounts(cx),
      xaeT12sCxEffmap(cx)
    ];
    return xaeT12eScan(xaeT12ePushAll(xaeT12sBody(tail(tail(tail(f)))), xaeT12sBindParams(nth(2n, f), new Map(), cx2), null), cx2, null);
  }
}

/** One round over the top-level definitions: returns (values effmap changed). */
export function xaeT12eEffsRound(defs: unknown, cx: unknown, effmap: unknown, changed: boolean): unknown {
  if ((!pairp(defs))) {
    return [effmap, changed];
  } else {
    const cx1 = [null, new Map(), xaeT12sCxSigs(cx), xaeT12sCxSmap(cx), xaeT12sCxCounts(cx), effmap];
    const nm = xaeT12sDefName(head(defs));
    const old = al_map_get_or(effmap, nm, null);
    const new_ = xaeT12eUnion(old, xaeT12eDefEffs(head(defs), cx1));
    if ((xaeProperListLenLoop(new_, 0n) === xaeProperListLenLoop(old, 0n))) {
      return xaeT12eEffsRound(tail(defs), cx, effmap, changed);
    } else {
      return xaeT12eEffsRound(tail(defs), cx, mapPut(effmap, nm, new_), true);
    }
  }
}

/**
 * Least fixpoint of the per-definition effect lower bounds across the call graph (bounded rounds; stopping early
 * only leaves effects out, which never refuses a program).
 */
export function xaeT12eEffmap(defs: unknown, cx: unknown, effmap: unknown, rounds: bigint): unknown {
  if ((rounds <= 0n)) {
    return effmap;
  } else {
    const [m2, changed] = xaeT12eEffsRound(defs, cx, effmap, null);
    if (al_truthy(changed)) {
      return xaeT12eEffmap(defs, cx, m2, al_wrap((rounds - 1n)));
    } else {
      return m2;
    }
  }
}

/**
 * True when an annotation makes a definite POSITIVE effect claim that the compiler's `xa-gtyp-eff-claim-p` also
 * sees: a definite effect argument of a declared struct, a `fn` type with a definite effect clause (or a claiming
 * result), a builtin container, nullable or handle wrapping one, or a declared struct whose fields claim one.
 */
export function xaeT12eClaimP(te: unknown, tps: unknown, cx: unknown, depth: bigint): boolean {
  const et = xaeT12sResolve(te, xaeT12sCxSmap(cx), tps, 32n);
  if (((depth <= 0n) || (et === null))) {
    return null;
  } else if (symbolp(et)) {
    if (tps.has(xaeT12sNm(et))) {
      return null;
    } else {
      return xaeT12eStructClaimP(xaeT12sNm(et), cx, depth);
    }
  } else if ((!(pairp(et) && al_truthy(xaeProperListP(et)) && al_truthy(xaeT12sNm(head(et)))))) {
    return null;
  } else if (tps.has(xaeT12sHd(et))) {
    return null;
  } else {
    return xaeT12eClaimAppP(et, xaeT12sHd(et), tps, cx, depth);
  }
}

/** `xae-t12e-claim-p` for a type constructor application. */
export function xaeT12eClaimAppP(et: unknown, hd: string, tps: unknown, cx: unknown, depth: bigint): boolean {
  const n = xaeProperListLenLoop(tail(et), 0n);
  if ((al_equal(hd, "fn") || al_equal(hd, "function"))) {
    if ((n === 3n)) {
      return (
        (!(al_eq(xaeT12eEffOf(nth(3n, et)), sym("unk"))))
          ? true
          : xaeT12eClaimP(nth(2n, et), tps, cx, al_wrap((depth - 1n)))
      );
    } else if ((n === 2n)) {
      return xaeT12eClaimP(nth(2n, et), tps, cx, al_wrap((depth - 1n)));
    } else {
      return null;
    }
  } else if ((al_equal(hd, "vec") ||
    al_equal(hd, "list") ||
    al_equal(hd, "pvec") ||
    al_equal(hd, "?") ||
    al_equal(hd, "pid"))) {
    return ((n >= 1n) ? xaeT12eClaimP(head(tail(et)), tps, cx, al_wrap((depth - 1n))) : null);
  } else if (al_equal(hd, "map")) {
    return ((n === 2n) ? xaeT12eClaimP(nth(2n, et), tps, cx, al_wrap((depth - 1n))) : null);
  } else if (vecp(xaeT12eStruct(hd, xaeT12sCxSmap(cx)))) {
    return al_or(
      xaeT12ePosEffArgP(hd, tail(et), 0n, xaeT12sCxSmap(cx)),
      () => xaeT12eStructClaimP(hd, cx, depth)
    );
  } else {
    return null;
  }
}

/**
 * True when some definite effect argument (`!pure`, a capability or a capability list) of `(S a0 a1 ...)` sits at a
 * parameter of struct `S` that occurs in a positive position of its fields: an effect parameter used only where the
 * holder supplies values (a callback's parameter) makes no positive claim, as in the compiler's variance rule.
 */
export function xaeT12ePosEffArgP(sn: string, args: unknown, idx: bigint, smap: unknown): boolean {
  if ((!pairp(args))) {
    return null;
  } else if (((symbolp(head(args)) || pairp(head(args))) &&
    (!(al_eq(xaeT12eEffOf(head(args)), sym("unk")))) &&
    al_truthy(head(xaeT12eParamPol(sn, idx, smap, 6n))))) {
    return true;
  } else {
    return xaeT12ePosEffArgP(sn, tail(args), al_wrap((idx + 1n)), smap);
  }
}

/**
 * Polarity of parameter `idx` of declared struct `sn` across its field types, as `(positive-p . negative-p)`: a field
 * reads positively, a function type's parameters flip, its result and effect keep the polarity, builtin containers
 * keep it, a nested declared struct applies its own parameter's polarity, and any other type constructor is not
 * looked into (no occurrence). Depth-bounded; an unknown struct or index is `(nil . nil)`.
 */
export function xaeT12eParamPol(sn: string, idx: bigint, smap: unknown, depth: bigint): unknown {
  const st = xaeT12eStruct(sn, smap);
  if (((depth <= 0n) || (!vecp(st)) || (idx >= xaeProperListLenLoop(al_at(st, 0n), 0n)))) {
    return cons(null, null);
  } else {
    return xaeT12eOcc(xaeT12ePushPol(al_at(st, 1n), true, null), nth(idx, al_at(st, 0n)), smap, depth, cons(null, null));
  }
}

/** Pushes each type of a list onto the polarity worklist with polarity `pol`. */
export function xaeT12ePushPol(xs: unknown, pol: boolean, rem: unknown): unknown {
  if ((!pairp(xs))) {
    return rem;
  } else {
    return xaeT12ePushPol(tail(xs), pol, cons(cons(head(xs), pol), rem));
  }
}

/** Pushes the arguments of a nested declared struct application, each with the polarity its parameter has there. */
export function xaeT12ePushNested(sn: string, args: unknown, idx: bigint, pol: boolean, smap: unknown, depth: bigint, rem: unknown): unknown {
  if ((!pairp(args))) {
    return rem;
  } else {
    const pp = xaeT12eParamPol(sn, idx, smap, al_wrap((depth - 1n)));
    const r1 = (al_truthy(head(pp)) ? cons(cons(head(args), pol), rem) : rem);
    const r2 = (al_truthy(tail(pp)) ? cons(cons(head(args), al_bool((!al_truthy(pol)))), r1) : r1);
    return xaeT12ePushNested(sn, tail(args), al_wrap((idx + 1n)), pol, smap, depth, r2);
  }
}

/** Worklist of `(type . positive-p)` items accumulating whether parameter `target` occurs positively / negatively. */
export function xaeT12eOcc(stk: unknown, target: unknown, smap: unknown, depth: bigint, acc: unknown): unknown {
  if ((!pairp(stk))) {
    return acc;
  } else {
    const ty = head(head(stk));
    const pol = tail(head(stk));
    const rem = tail(stk);
    const hd = xaeT12sHd(ty);
    if (symbolp(ty)) {
      return xaeT12eOcc(rem, target, smap, depth, (
        al_equal(xaeT12sNm(ty), target)
          ? (al_truthy(pol) ? cons(true, tail(acc)) : cons(head(acc), true))
          : acc
      ));
    } else if ((!(pairp(ty) && al_truthy(xaeProperListP(ty))))) {
      return xaeT12eOcc(rem, target, smap, depth, acc);
    } else if ((hd === null)) {
      return xaeT12eOcc(xaeT12ePushPol(ty, pol, rem), target, smap, depth, acc);
    } else if ((al_equal(hd, "fn") || al_equal(hd, "function"))) {
      return xaeT12eOcc(xaeT12ePushPol((pairp(tail(ty)) ? tail(tail(ty)) : null), pol, xaeT12ePushPol((pairp(tail(ty)) ? head(tail(ty)) : null), al_bool((!al_truthy(pol))), rem)), target, smap, depth, acc);
    } else if ((al_equal(hd, "vec") ||
      al_equal(hd, "list") ||
      al_equal(hd, "pvec") ||
      al_equal(hd, "?") ||
      al_equal(hd, "map") ||
      al_equal(hd, "or"))) {
      return xaeT12eOcc(xaeT12ePushPol(tail(ty), pol, rem), target, smap, depth, acc);
    } else if (vecp(xaeT12eStruct(hd, smap))) {
      return xaeT12eOcc(xaeT12ePushNested(hd, tail(ty), 0n, pol, smap, depth, rem), target, smap, depth, acc);
    } else {
      return xaeT12eOcc(rem, target, smap, depth, acc);
    }
  }
}

/** True when a declared struct's own field types make a definite positive claim (its own parameters claim nothing). */
export function xaeT12eStructClaimP(nm: unknown, cx: unknown, depth: bigint): boolean {
  const st = ((nm === null) ? null : xaeT12eStruct(nm, xaeT12sCxSmap(cx)));
  return (
    vecp(st)
      ? xaeT12eFieldsClaimP(al_at(st, 1n), xaeT12eTpset(al_at(st, 0n), new Map()), cx, al_wrap((depth - 1n)))
      : null
  );
}

/** Set of a struct header's parameter names. */
export function xaeT12eTpset(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return acc;
  } else {
    return xaeT12eTpset(tail(ps), ((head(ps) === null) ? acc : mapPut(acc, head(ps), true)));
  }
}

/** True when some field type makes a definite positive claim. */
export function xaeT12eFieldsClaimP(ftys: unknown, tps: unknown, cx: unknown, depth: bigint): boolean {
  if ((!pairp(ftys))) {
    return null;
  } else if (al_truthy(xaeT12eClaimP(head(ftys), tps, cx, depth))) {
    return true;
  } else {
    return xaeT12eFieldsClaimP(tail(ftys), tps, cx, depth);
  }
}

/**
 * True when nominal source `s` (`#(nom n effs)`) with a non-empty effect lower bound meets a target that resolves
 * to the same struct applied to `!pure`.
 */
export function xaeT12eNomPureBadP(te: unknown, tps: unknown, s: unknown, cx: unknown): boolean {
  const et = xaeT12sResolve(te, xaeT12sCxSmap(cx), tps, 32n);
  return (
    al_eq(xaeT12sTag(s), sym("nom"))
      ? (
        (!(al_at(s, 2n) === null))
          ? (
            pairp(et)
              ? (
                al_truthy(xaeProperListP(et))
                  ? (
                    (xaeProperListLenLoop(et, 0n) === 2n)
                      ? (
                        al_equal(xaeT12sHd(et), al_at(s, 1n))
                          ? (
                            (!(tps.has(al_at(s, 1n))))
                              ? (
                                (xaeT12eEffOf(head(tail(et))) === null)
                                  ? (
                                    (!(al_eq(xaeT12eEffOf(head(tail(et))), sym("unk"))))
                                      ? head(xaeT12eParamPol(al_at(s, 1n), 0n, xaeT12sCxSmap(cx), 6n))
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

/** Element type of a resolved `(vec T ...)` / `(list T)` target with head `hd`, or nil. */
export function xaeT12eElemOf(te: unknown, tps: unknown, cx: unknown, hd: string): unknown {
  const et = xaeT12sResolve(te, xaeT12sCxSmap(cx), tps, 32n);
  if ((pairp(et) &&
    al_truthy(xaeProperListP(et)) &&
    al_equal(xaeT12sHd(et), hd) &&
    pairp(tail(et)) &&
    (al_equal(hd, "vec") || (tail(tail(et)) === null)))) {
    return head(tail(et));
  } else {
    return null;
  }
}

/** Element type of a source container type: a vector or list literal's join, or a declared container's element. */
export function xaeT12eSrcElem(s: unknown): unknown {
  const tg = xaeT12sTag(s);
  if ((al_eq(tg, sym("vlit")) || al_eq(tg, sym("llit")) || al_eq(tg, sym("lst")))) {
    return al_at(s, 1n);
  } else if ((al_eq(tg, sym("bare")) && (al_len(s) > 3n))) {
    return al_at(s, 3n);
  } else if ((al_eq(tg, sym("vn")) && (al_len(s) > 4n))) {
    return al_at(s, 4n);
  } else {
    return null;
  }
}

/** Display of a source type for an effect-flow diagnostic, `(vec (router !io))` style. */
export function xaeT12eSrcDisp(s: unknown): string {
  const tg = xaeT12sTag(s);
  if (al_eq(tg, sym("nom"))) {
    return xaeT12eNomDisp(s);
  } else if (al_eq(tg, sym("vlit"))) {
    return ("(vec " + xaeT12eNomDisp(al_at(s, 1n)) + ")");
  } else if ((al_eq(tg, sym("llit")) || al_eq(tg, sym("lst")))) {
    return ("(list " + xaeT12eSrcDisp(al_at(s, 1n)) + ")");
  } else if (al_eq(tg, sym("any"))) {
    return "any";
  } else {
    return xaeT12sDisp(s);
  }
}

/**
 * True when a source value carrying a definite effect cannot flow into the target: a nominal effect value, or a
 * vector / list whose nominal elements carry one, against the same struct applied to `!pure`.
 */
export function xaeT12eEffSrcBadP(te: unknown, tps: unknown, s: unknown, cx: unknown): boolean {
  const tg = xaeT12sTag(s);
  if (al_eq(tg, sym("nom"))) {
    return xaeT12eNomPureBadP(te, tps, s, cx);
  } else if ((al_eq(tg, sym("vlit")) || al_eq(tg, sym("bare")) || al_eq(tg, sym("vn")))) {
    const el = xaeT12eElemOf(te, tps, cx, "vec");
    return ((!(el === null)) ? xaeT12eNomPureBadP(el, tps, xaeT12eSrcElem(s), cx) : null);
  } else if ((al_eq(tg, sym("llit")) || al_eq(tg, sym("lst")))) {
    const el = xaeT12eElemOf(te, tps, cx, "list");
    return ((!(el === null)) ? xaeT12eNomPureBadP(el, tps, xaeT12eSrcElem(s), cx) : null);
  } else {
    return null;
  }
}

/**
 * Display of a target annotation: call-site length and type parameters print as `_`, and a bare declared struct
 * prints as `struct:<name>`, as in the compiler's diagnostics.
 */
export function xaeT12eTgtDisp(te: unknown, tps: unknown, cx: unknown, call: boolean): string {
  const et = xaeT12sResolve(te, xaeT12sCxSmap(cx), tps, 32n);
  if ((symbolp(et) &&
    (!tps.has(xaeT12sNm(et))) &&
    vecp(xaeT12eStruct(xaeT12sNm(et), xaeT12sCxSmap(cx))))) {
    return ("struct:" + xaeT12sNm(et));
  } else if ((et === null)) {
    return xaeT12sFmt(te);
  } else if (al_truthy(call)) {
    return xaeT12sFmt(xaeT12sSubst(et, xaeT12eUnderMap(mapKeys(tps), new Map())));
  } else {
    return xaeT12sFmt(et);
  }
}

/** Maps each type parameter name to the `_` placeholder. */
export function xaeT12eUnderMap(ks: unknown, acc: unknown): unknown {
  if ((!pairp(ks))) {
    return acc;
  } else {
    return xaeT12eUnderMap(tail(ks), mapPut(acc, head(ks), sym("_")));
  }
}

/**
 * Error text when source type `s` cannot flow into target annotation `te` for an effect reason, else nil: a value
 * with a definite effect against a `!pure` claim, or a definitely-`any` value against any definite positive claim.
 */
export function xaeT12eFlowBad(te: unknown, tps: unknown, s: unknown, cx: unknown, call: boolean): unknown {
  if (((te === null) || (s === null))) {
    return null;
  } else if (al_eq(xaeT12sTag(s), sym("any"))) {
    if (al_truthy(xaeT12eClaimP(te, tps, cx, 8n))) {
      return ("expected " + xaeT12eTgtDisp(te, tps, cx, call) + ", got any");
    } else {
      return null;
    }
  } else if (al_truthy(xaeT12eEffSrcBadP(te, tps, s, cx))) {
    return ("expected " + xaeT12eTgtDisp(te, tps, cx, call) + ", got " + xaeT12eSrcDisp(s));
  } else {
    return null;
  }
}

/**
 * Definite effect set of a target that resolves to a `fn` type with a definite effect clause (nil for `!pure`),
 * or `unk` for every other target.
 */
export function xaeT12eFnEff(te: unknown, tps: unknown, cx: unknown): unknown {
  const et = xaeT12sResolve(te, xaeT12sCxSmap(cx), tps, 32n);
  if ((pairp(et) &&
    al_truthy(xaeProperListP(et)) &&
    (al_equal(xaeT12sHd(et), "fn") || al_equal(xaeT12sHd(et), "function")) &&
    (xaeProperListLenLoop(et, 0n) === 4n))) {
    return xaeT12eEffOf(nth(3n, et));
  } else {
    return sym("unk");
  }
}

/**
 * Checks one call argument of static type `s` against parameter annotation `te`. A `fn` parameter with a definite
 * effect clause refuses a definitely-`any` value, and a pure one also a function with a definite effect, with the
 * compiler's capability diagnostics; every other target goes through `xae-t12e-flow-bad`.
 */
export function xaeT12eChkArg(callee: string, te: unknown, tps: unknown, s: unknown, cx: unknown): unknown {
  const fe = ((te === null) ? sym("unk") : xaeT12eFnEff(te, tps, cx));
  if ((te === null)) {
    return true;
  } else if (al_eq(fe, sym("unk"))) {
    const bad = xaeT12eFlowBad(te, tps, s, cx, true);
    if ((bad === null)) {
      return true;
    } else {
      return xaeT12sFail(cx, ("argument to " + callee + " " + bad));
    }
  } else if (al_eq(xaeT12sTag(s), sym("any"))) {
    return xaeRaise(("Capability error in " + xaeT12sCxFn(cx) + ": polymorphic or dynamic effect argument to " + callee + " exceeds expected " + xaeT12eEffDisp(fe)));
  } else if (((fe === null) && al_eq(xaeT12sTag(s), sym("fnref")) && (!(al_at(s, 1n) === null)))) {
    return xaeRaise(("Capability error in " + xaeT12sCxFn(cx) + ": argument to " + callee + " has effect " + xaeT12eEffDisp(al_at(s, 1n)) + " exceeding expected ()"));
  } else {
    return true;
  }
}

/**
 * Constructor signatures for structs without parameters: `make-<s>` takes the declared field types in order
 * (a generic struct's fields mention its parameters, so its constructor is not checked this way).
 */
export function xaeT12eCtorSigs(ks: unknown, smap: unknown, counts: unknown, sigs: unknown): unknown {
  if ((!pairp(ks))) {
    return sigs;
  } else {
    const st = xaeT12eStruct(head(ks), smap);
    const cn = ("make-" + head(ks));
    return xaeT12eCtorSigs(tail(ks), smap, counts, (
      (vecp(st) &&
        (al_at(st, 0n) === null) &&
        (!sigs.has(cn)) &&
        (al_map_get_or(counts, cn, 0n) === 0n))
        ? mapPut(sigs, cn, [
          new Map(),
          xaeT12sParamStys(xaeT12ePseudoParams(al_at(st, 1n), null), smap, new Map(), null),
          null,
          xaeProperListLenLoop(al_at(st, 1n), 0n),
          al_at(st, 1n)
        ])
        : sigs
    ));
  }
}

/** Field types as `(f T)` pseudo parameter specs, for `xae-t12s-param-stys`. */
export function xaeT12ePseudoParams(ftys: unknown, acc: unknown): unknown {
  if ((!pairp(ftys))) {
    return reverse(acc);
  } else {
    return xaeT12ePseudoParams(tail(ftys), cons([sym("f"), head(ftys)], acc));
  }
}

/**
 * Raw parameter annotations and type-parameter set of a callee form whose signature is certain: an unshadowed
 * top-level definition (or generated constructor) name, or a `lambda` literal with a positional parameter list.
 */
export function xaeT12eCalleePtes(f: unknown, env: unknown, cx: unknown): unknown {
  if (symbolp(f)) {
    const nm = xaeT12sNm(f);
    const sig = (((nm === null) || env.has(nm)) ? null : (xaeT12sCxSigs(cx).get(nm) ?? null));
    if (vecp(sig)) {
      return cons(al_at(sig, 4n), al_at(sig, 0n));
    } else {
      return null;
    }
  } else if ((al_equal(xaeT12sHd(f), "lambda") &&
    (!env.has("lambda")) &&
    pairp(tail(f)) &&
    (!al_truthy(xaeT12sVariadicP(head(tail(f))))))) {
    return cons(xaeT12RawParamTys(head(tail(f)), null), xaeT12sCxTps(cx));
  } else {
    return null;
  }
}

/** Checks each argument against the matching parameter annotation for the effect-claim rules only. */
export function xaeT12eChkEach(callee: string, ptes: unknown, tps: unknown, args: unknown, env: unknown, cx: unknown): unknown {
  if (((!pairp(ptes)) || (!pairp(args)))) {
    return true;
  } else {
    xaeT12eChkArg(callee, head(ptes), tps, xaeT12sSty(head(args), env, cx), cx);
    return xaeT12eChkEach(callee, tail(ptes), tps, tail(args), env, cx);
  }
}

/**
 * Checks `(funcall f a ...)` of a callee with a certain signature against its parameters' effect claims, reporting
 * the compiler's `argument to funcall` / `argument to apply` diagnostics.
 */
export function xaeT12eChkFuncall(callee: string, f: unknown, args: unknown, env: unknown, cx: unknown): unknown {
  const pr = xaeT12eCalleePtes(f, env, cx);
  if (((pr === null) || (!(xaeProperListLenLoop(head(pr), 0n) === xaeProperListLenLoop(args, 0n))))) {
    return true;
  } else {
    return xaeT12eChkEach(callee, head(pr), tail(pr), args, env, cx);
  }
}

/** Checks `(apply f a ... (list b ...))` whose spread argument is a literal list, as the call it spreads into. */
export function xaeT12eChkApply(f: unknown, rest: unknown, env: unknown, cx: unknown): unknown {
  const lst = xaeT12sLast(rest);
  if ((al_equal(xaeT12sHd(lst), "list") && (!env.has("list")) && al_truthy(xaeProperListP(lst)))) {
    return xaeT12eChkFuncall("apply", f, append(xaeT12eButlast(rest, null), tail(lst)), env, cx);
  } else {
    return true;
  }
}

/** All but the last element of a non-empty proper list. */
export function xaeT12eButlast(xs: unknown, acc: unknown): unknown {
  if ((!pairp(tail(xs)))) {
    return reverse(acc);
  } else {
    return xaeT12eButlast(tail(xs), cons(head(xs), acc));
  }
}

