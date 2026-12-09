// [Alien pure view (ts) | 27 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks. A bare
 * nominal name claims through the negative table (`xa-gtyp-nom-negclaim-p`).
 */
export function xaGtypEffClaimNegP(t0: unknown, subst: unknown): unknown {
  if (stringp(t0)) {
    return xaGtypNomNegclaimP(t0, subst);
  } else {
    return (pairp(t0) ? xaGtypEffClaimPolP([cons(t0, null)], subst, 0n) : null);
  }
}

/** Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms. */
export function xaGtypAnyClaimPush(a: unknown, b: unknown, rem: unknown): unknown {
  if (((pairp(a) === null) || (pairp(b) === null))) {
    return rem;
  } else if ((al_truthy(xaGtrecTermP(a)) && al_truthy(xaGtrecTermP(b)))) {
    return xaGtrecClaimPairs(a, b, rem);
  } else if ((al_equal(head(a), "fn") &&
    al_equal(head(b), "fn") &&
    al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, b))))) {
    return cons(cons(nth(2n, a), nth(2n, b)), xaGtypPushPairs(nth(1n, a), nth(1n, b), rem));
  } else if (((al_equal(head(a), "g") || al_equal(head(a), "m")) &&
    (al_equal(head(b), "g") || al_equal(head(b), "m")) &&
    al_equal(nth(1n, a), nth(1n, b)) &&
    al_equal(xaListLen(nth(2n, a)), xaListLen(nth(2n, b))))) {
    return xaGtypPushPairs(nth(2n, a), nth(2n, b), rem);
  } else if ((al_equal(head(a), "?") && al_equal(head(b), "?"))) {
    return cons(cons(nth(1n, a), nth(1n, b)), rem);
  } else if ((al_equal(head(a), "vn") && al_equal(head(b), "vn"))) {
    return cons(cons(nth(2n, a), nth(2n, b)), rem);
  } else if ((al_equal(head(a), "u") && al_equal(head(b), "u"))) {
    return cons(cons(nth(1n, a), nth(1n, b)), cons(cons(nth(2n, a), nth(2n, b)), rem));
  } else {
    return rem;
  }
}

/** True when some `(actual . expected)` pair in `stk` puts a gradual `any` against a claiming type ANYWHERE inside the two terms: `(Sink !e (list any))` versus `(Sink !e (list HO))` hides it one level below the top. */
export function xaGtypAnyClaimPairBadP(stk: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const pr = head(stk);
    const a = xaGtypDeref(head(pr), subst);
    const b = xaGtypDeref(tail(pr), subst);
    const rem = tail(stk);
    const effp = ((pairp(a) && al_equal(head(a), "eff")) || (pairp(b) && al_equal(head(b), "eff")));
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if (al_truthy(effp)) {
      return xaGtypAnyClaimPairBadP(rem, subst, (n + 1n));
    } else if (((a === null) && al_truthy(xaGtypEffCastBadAtP(sym("strict"), b, subst)))) {
      return true;
    } else if (((b === null) && al_truthy(xaGtypEffCastBadAtP(sym("strict"), a, subst)))) {
      return true;
    } else if (((a === null) || (b === null))) {
      return xaGtypAnyClaimPairBadP(rem, subst, (n + 1n));
    } else {
      return xaGtypAnyClaimPairBadP(xaGtypAnyClaimPush(a, b, rem), subst, (n + 1n));
    }
  }
}

/** `xa-gtyp-eff-cast-bad-p` for a type-argument position of variance `m`: an invariant or contravariant position reads both polarities, every other keeps the positive one; the bottom-slot half is unchanged. */
export function xaGtypEffCastBadAtP(m: unknown, t2: unknown, subst: unknown): unknown {
  return (
    (!(t2 === null))
      ? (
        (!(al_equal(t2, "__err__")))
          ? al_or(
            xaGtypEffClaimP([t2], subst, 0n),
            () => al_or(
              ((al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) ? xaGtypEffClaimNegP(t2, subst) : null),
              () => xaGtypBotPosLoop(xaGtypClaimPushPol([t2], true, null), subst, 0n, null)
            )
          )
          : null
      )
      : null
  );
}

/** True when an invariant or contravariant argument position of two same-head generic applications pairs a gradual `any` with a claiming type, which let `(Sink !e any)` forge a `(Sink !e HO)`; a nominal `("eff" ...)` argument is exempt, as in `xa-gtyp-push-g-args`. */
export function xaGtypClaimAnyArgsBadP(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, idx: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return null;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    const a = xaGtypDeref(head(as), subst);
    const b = xaGtypDeref(head(bs), subst);
    const effp = ((pairp(a) && al_equal(head(a), "eff")) || (pairp(b) && al_equal(head(b), "eff")));
    if (((al_eq(m, sym("strict")) || al_eq(m, sym("contra")) || al_eq(m, sym("inv"))) &&
      (effp === null) &&
      al_truthy(xaGtypAnyClaimPairBadP([cons(a, b)], subst, 0n)))) {
      return true;
    } else {
      return xaGtypClaimAnyArgsBadP(name, mode, tail(as), tail(bs), subst, (idx + 1n));
    }
  }
}

/** Per-position variance check of two same-head generic applications plus the guard above (the direct unification and its deferred re-check both apply them). */
export function xaGtypInvArgsClaimOkP(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown): unknown {
  return (
    al_truthy(xaGtypInvArgsOkP(name, mode, as, bs, subst, 0n))
      ? al_bool((xaGtypClaimAnyArgsBadP(name, mode, as, bs, subst, 0n) === null))
      : null
  );
}

/** Pushes a `map` field's type arguments onto the variance worklist: the key is invariant for type parameters (`'invt` keeps a nested effect parameter covariant, Wave-T11 Feature 2), the value keeps the enclosing polarity. */
export function xaGtypTvarPushMap(args: unknown, pol: unknown, rem: unknown): unknown {
  const r1 = (pairp(args) ? cons(cons(head(args), sym("invt")), rem) : rem);
  if ((pairp(args) && pairp(tail(args)))) {
    return cons(cons(head(tail(args)), pol), r1);
  } else {
    return r1;
  }
}

/** True when `a` makes a definite effect claim in either polarity. */
export function xaGtypEffClaimEitherP(a: unknown, subst: unknown): unknown {
  return al_or(xaGtypEffClaimP([a], subst, 0n), () => xaGtypEffClaimNegP(a, subst));
}

/** True when one call argument needs no unification: an expected `any` takes any actual that owes no effect obligation, and an unknown actual meets any expected type that claims nothing. */
export function xaGtypArgSkipP(ta: unknown, tk: unknown, dyn: unknown): unknown {
  return (
    (al_bool((tk === null)) && al_bool((xaGtypEffClaimNegP(ta, head(dyn)) === null))) ||
    (
      al_bool((ta === null)) &&
      al_bool((xaGtypEffCastBadP(tk, xaGtypAbsorbUnkDeep(tk, head(dyn))) === null))
    )
  );
}

/**
 * True when collapsing `t1` (`("g"/"m" name args)`) to a bare container or nominal name drops a negative effect
 * obligation that its readers would then see as `any`: one owed through a covariant argument or a literal slot
 * (`(list pure-g)` as `list`), or a user nominal's own fields. Invariant and contravariant arguments are left to the
 * either-polarity erasure rule (`xa-gtyp-eff-erase-args-bad-p`), so a typed pure-protocol pid still meets a bare pid.
 */
export function xaGtypEraseNegP(t1: unknown, subst: unknown): unknown {
  return (
    pairp(t1)
      ? (
        (al_equal(head(t1), "g") || al_equal(head(t1), "m"))
          ? al_or(
            xaGtypNomNegclaimP(t1, subst),
            () => al_or(
              xaGtypEraseNegArgsP(nth(1n, t1), xaGtypInvMode(nth(1n, t1)), nth(2n, t1), 0n, subst),
              () => xaGtypAnyNegP(xaNthSafe(3n, t1), subst)
            )
          )
          : null
      )
      : null
  );
}

/** Worker of `xa-gtyp-erase-neg-p` over the type arguments `args` of `name` from position `idx`. */
export function xaGtypEraseNegArgsP(name: unknown, mode: unknown, args: unknown, idx: unknown, subst: unknown): unknown {
  if ((pairp(args) === null)) {
    return null;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    if (((!(al_eq(m, sym("strict")))) &&
      (!(al_eq(m, sym("contra")))) &&
      al_truthy(xaGtypEffClaimNegP(head(args), subst)))) {
      return true;
    } else {
      return xaGtypEraseNegArgsP(name, mode, tail(args), (idx + 1n), subst);
    }
  }
}

/** True when a type of the list `ts` (nil or not a list: none) owes a negative effect obligation. */
export function xaGtypAnyNegP(ts: unknown, subst: unknown): unknown {
  if ((pairp(ts) === null)) {
    return null;
  } else if (al_truthy(xaGtypEffClaimNegP(head(ts), subst))) {
    return true;
  } else {
    return xaGtypAnyNegP(tail(ts), subst);
  }
}

/**
 * Join result `r` of two branch types, kept as their closed union when a side owes a negative effect obligation that
 * `r` no longer owes (the gradual join widened it to `any`, a bare `fn` or a bare container): `(if c 1 pure-g)` is no
 * `any` for `funcall` to feed, and `(if c (vec 1 2) (make-Box pure-g))` no bare `vec` for `at` to read. A result
 * demanding bottom where a side owed the obligation (a function meet taking `(Opt __err__)`) accepts nothing there,
 * so it stands.
 */
export function xaGtypJoinKeepNeg(r: unknown, d1: unknown, d2: unknown, subst: unknown): unknown {
  if (((al_truthy(xaGtypEffClaimNegP(d1, subst)) || al_truthy(xaGtypEffClaimNegP(d2, subst))) &&
    (xaGtypEffClaimNegP(r, subst) === null) &&
    (xaGtypBotPosLoop([cons(r, null)], subst, 0n, null) === null))) {
    return xaGtypMkOr([d1, d2]);
  } else {
    return r;
  }
}

/**
 * `xa-gtyp-join-keep-neg` over a whole branch join of `t1` and `t2`, whose `(type . dyn)` answer is `res`, so every
 * arm of `xa-gtyp-join-eval` (`values`, fixed-length vectors, failed variable joins included) keeps the obligation.
 */
export function xaGtypJoinTopKeepNeg(t1: unknown, t2: unknown, res: unknown): unknown {
  const subst = head(tail(res));
  if ((al_truthy(xaGtypEffClaimNegP(t1, subst)) || al_truthy(xaGtypEffClaimNegP(t2, subst)))) {
    return cons(
      xaGtypJoinKeepNeg(head(res), xaGtypResolveEval(t1, subst, null), xaGtypResolveEval(t2, subst, null), subst),
      tail(res)
    );
  } else {
    return res;
  }
}

/**
 * Element type answer `res` (`(type . dyn)`) of `at`/`vec-ref` on `t0` at index form `idx`, refused when it is `any`
 * while `t0` owes a negative effect obligation: a dynamic index into a `(struct Box (f (fn ((fn (i64) i64 !pure))
 * i64)))`, or an index into a union holding one, would read `f` as `any` for `funcall` to feed an impure callback.
 * Slot 0 of a struct or ADT is its tag, which every generated predicate and accessor reads.
 */
export function xaGtypVecrefNegChk(hn: unknown, t0: unknown, idx: unknown, state: unknown, res: unknown): unknown {
  if (((head(res) === null) &&
    (!(al_equal(idx, 0n) && stringp(t0) && al_truthy(xaTypIsStructP(t0)))) &&
    al_truthy(xaGtypEffClaimNegP(t0, head(tail(res)))))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": " + (hn + (" cannot type an element of " + (xaGtypFmtEval(t0, head(tail(res)), null) + (", which holds a value owing an effect obligation (give it a precise type, or read a struct field" + " with a literal index or its accessor)"))))))));
  } else {
    return res;
  }
}

/**
 * `(type . dyn1)` of `(at x idx)`, literal `idx >= 1`, on a struct or ADT `t0` the declared-field path does not type
 * (type metadata `tm`): a slot of an ADT owing a negative effect obligation is the closed union of that slot over
 * the variants holding it, so `(at (Live pure-g) 1)` keeps its callback contract; otherwise the slot's base type.
 */
export function xaGtypNomAtType(t0: unknown, idx: unknown, tm: unknown, st0: unknown, dyn1: unknown): unknown {
  const nt = (
    ((!(tm === null)) && al_truthy(nth(3n, tm)) && al_truthy(xaGtypNomNegclaimP(t0, head(dyn1))))
      ? xaGtypAdtHeldSlots(nth(2n, tm), idx, xaGtypTmOwnTmap(tm), st0, null)
      : null
  );
  return cons(((nt === null) ? xaGtypNormBase(xaTypStField(t0, idx, st0)) : xaGtypMkOr(nt)), dyn1);
}

/**
 * Declared types of slot `idx` over the variants `vars` of an ADT that hold it (nil when none does), its own
 * parameters read through `tmap`.
 */
export function xaGtypAdtHeldSlots(vars: unknown, idx: unknown, tmap: unknown, st0: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return reverse(acc);
  } else if (((pairp(head(vars)) === null) || (xaListLen(tail(head(vars))) < idx))) {
    return xaGtypAdtHeldSlots(tail(vars), idx, tmap, st0, acc);
  } else {
    return xaGtypAdtHeldSlots(tail(vars), idx, tmap, st0, cons(xaGtypRawEval(nth((idx - 1n), tail(head(vars))), tmap, st0, null), acc));
  }
}

/**
 * At `(apply f a1 ... an xs)` or `(spawn f xs)` with `f` of unknown or bare `fn` type, or a `functionp`-refined type
 * parameter, checks every argument and spread element as one filling an `any` parameter (`xa-gtyp-chk-apply-claims`):
 * nothing checks what such a callee does with a value owing a negative effect obligation, so `(apply f (list
 * pure-g))` is refused as `(id-untyped pure-g)` is.
 */
export function xaGtypChkApplyUnkCallee(hn: unknown, arg_vals: unknown, args_orig: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((al_equal(hn, "apply") || (al_equal(hn, "spawn") && al_equal(xaListLen(arg_vals), 2n))) &&
    pairp(arg_vals) &&
    pairp(tail(arg_vals)) &&
    al_truthy((() => {
      const ft0 = xaGtypDeref(head(arg_vals), head(dyn));
      return (al_bool((ft0 === null)) || (al_equal(ft0, "fn") || al_equal(xaGtypTpRefKind(ft0), "fn")));
    })()))) {
    const lo = (pairp(args_orig) ? head(reverse(args_orig)) : null);
    const n = (xaListLen(arg_vals) + ((pairp(lo) && al_truthy(xaProperListP(lo))) ? xaListLen(lo) : 1n));
    return xaGtypChkApplyClaims(
      hn,
      tail(arg_vals),
      (pairp(args_orig) ? tail(args_orig) : null),
      xaGtypAnyParams(n, null),
      env,
      state,
      dyn
    );
  } else {
    return dyn;
  }
}

/** `n` parameters of unknown type (`any`), as a parameter type list. */
export function xaGtypAnyParams(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaGtypAnyParams((n - 1n), cons(null, acc));
  }
}

/** Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before. */
export function xaGtypJoinAnyClaim(d1: unknown, d2: unknown, subst: unknown): unknown {
  if (((d1 === null) && al_truthy(xaGtypEffClaimNegP(d2, subst)))) {
    return xaGtypJoinAnyKeep(d2, subst);
  } else if (((d2 === null) && al_truthy(xaGtypEffClaimNegP(d1, subst)))) {
    return xaGtypJoinAnyKeep(d1, subst);
  } else {
    return null;
  }
}

/**
 * The claiming side `d` a join with `any` keeps, once message 18 admits the unknown side flowing into it
 * (`xa-nt-gchk-refined-in`): the joined value may be the unknown one, so `(if c x use2)`, with `use2` taking and
 * returning a `Port`, must not read `x`'s result as a `Port`. A `d` that also makes a positive effect claim or holds
 * bottom (`xa-gtyp-eff-cast-bad-p`, a `(Router !pure)` field beside a `Port`-taking one) is refused: keeping it would
 * cast the unknown side into that claim, and widening it to `any` would drop the obligation.
 */
export function xaGtypJoinAnyKeep(d: unknown, subst: unknown): unknown {
  const _r = xaNtGchkRefinedIn(null, d, xaSbGetVal(" ?st0", subst), subst);
  if (al_truthy(xaGtypEffCastBadP(d, subst))) {
    throw new Error(("Type error: a value of type any cannot be joined with " + (xaGtypFmtEval(d, subst, null) + ", which owes an effect obligation and makes an effect claim (give the unknown side a precise type)")));
  } else {
    return d;
  }
}

/**
 * Result of a fold (`map-fold`, `pfold`) whose initial value or step result `d` meets an unknown other side: `d` when
 * it owes a negative effect obligation (the join with `any` keeps it, `xa-gtyp-join-any-claim`), `any` when it makes a
 * positive claim or holds bottom (the unknown side may be returned), else `d`.
 */
export function xaGtypFoldUnkJoin(d: unknown, subst: unknown): unknown {
  if (al_truthy(xaGtypEffClaimNegP(d, subst))) {
    return xaGtypJoinAnyClaim(null, d, subst);
  } else if (al_truthy(xaGtypClaimBotP([d], subst))) {
    return null;
  } else {
    return d;
  }
}

/**
 * Refuses calling (`funcall`, `apply`, `spawn` or a direct call, named `hn`) the `functionp`-refined type parameter
 * `ft` once a generic re-check marks it as owing a negative effect obligation: its instance takes a refined newtype or
 * trusts a pure callback, while neither the arguments nor the result are typed here. Returns t otherwise.
 */
export function xaGtypTpFnNegChk(hn: unknown, ft: unknown, state: unknown, subst: unknown): unknown {
  if (al_truthy(xaGtypEffClaimNegP(ft, subst))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": " + (hn + (" cannot call functionp-refined type parameter of type " + (xaGtypFmtEval(ft, subst, null) + ", whose instance owes an effect obligation (give the parameter a precise function type)")))))));
  } else {
    return true;
  }
}

/**
 * Refines a surviving closed-union member under a numeric predicate outcome, matching scalar narrowing: a held
 * `fixnump` makes an `int` or `num` member `i64`, a held `integerp` / `numberp` makes a `num` member `int` and a held
 * `f64p` makes it `f64`, while a failed `f64p` leaves a `num` member `int` and a failed `integerp` / `numberp` `f64`.
 */
export function xaGtypOrRefineMem(bn: unknown, m: unknown, truth: unknown): unknown {
  if ((al_truthy(truth) && al_equal(bn, "fixnump") && (al_equal(m, "int") || al_equal(m, "num")))) {
    return "i64";
  } else if ((!(al_equal(m, "num")))) {
    return m;
  } else if (al_equal(bn, "f64p")) {
    if (al_truthy(truth)) {
      return "f64";
    } else {
      return "int";
    }
  } else if ((al_equal(bn, "integerp") || al_equal(bn, "numberp"))) {
    if (al_truthy(truth)) {
      return "int";
    } else {
      return "f64";
    }
  } else {
    return m;
  }
}

/**
 * True when `hn` called with one argument is an unmodified compiler-generated struct or ADT predicate
 * (`xa-gtyp-gen-pred-p`): it only tests its argument's tag, so a value owing a negative effect obligation may
 * reach its `any` parameter without escaping, as `(Box-p u)` does when it narrows a `(or str Box)` union.
 */
export function xaGtypGenPredCallP(hn: unknown, argc: unknown, state: unknown): unknown {
  const n = (stringp(hn) ? al_len(hn) : 0n);
  return (
    (argc === 1n)
      ? (
        (n > 2n)
          ? (
            (al_at(hn, al_wrap((n - 2n))) === 45n)
              ? (
                ((al_at(hn, al_wrap((n - 1n))) === 112n) || (al_at(hn, al_wrap((n - 1n))) === 80n))
                  ? (() => {
                    const st0 = al_vec_ref(state, 3n);
                    const base = al_sub(stringDowncase(hn), 0n, al_wrap((n - 2n)));
                    return (
                      al_truthy(al_or(xaSbHasP(("struct:" + base), st0), () => xaSbHasP(("data:" + base), st0)))
                        ? xaGtypGenPredP(hn, base, al_vec_ref(state, 1n), st0)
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
  );
}

/** Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots, and no function taking a refined newtype may meet the `any` parameter (message 18, `xa-nt-gchk-refined-unk`); a generated struct or ADT predicate is exempt (`xa-gtyp-gen-pred-call-p`). */
export function xaGtypChkAnyArgs(hn: unknown, args: unknown, state: unknown, dyn: unknown): unknown {
  if (al_truthy(xaGtypGenPredCallP(hn, xaListLen(args), state))) {
    return dyn;
  } else {
    const _nt = xaNtGchkRefinedUnk(args, state, dyn);
    return xaGtypChkAnyArgsLoop(hn, args, state, dyn);
  }
}

/** Worker of `xa-gtyp-chk-any-args` raising the direct call's type error on the first obligated actual. */
export function xaGtypChkAnyArgsLoop(hn: unknown, args: unknown, state: unknown, dyn: unknown): unknown {
  if ((args === null)) {
    return dyn;
  } else {
    const ta = head(args);
    if (al_truthy(xaGtypEffClaimNegP(ta, head(dyn)))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected any, got " + xaGtypFmtEval(ta, head(dyn), null)))))));
    } else {
      return xaGtypChkAnyArgsLoop(hn, tail(args), state, dyn);
    }
  }
}

