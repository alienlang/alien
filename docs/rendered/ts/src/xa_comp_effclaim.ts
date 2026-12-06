// [Alien pure view (ts) | 12 fns, 0 structs | 0 effectful]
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
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}

/** True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks. */
export function xaGtypEffClaimNegP(t0: unknown, subst: unknown): unknown {
  return (pairp(t0) ? xaGtypEffClaimPolP([cons(t0, null)], subst, 0n) : null);
}

/** Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms. */
export function xaGtypAnyClaimPush(a: unknown, b: unknown, rem: unknown): unknown {
  if (((pairp(a) === null) || (pairp(b) === null))) {
    return rem;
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

/** Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before. */
export function xaGtypJoinAnyClaim(d1: unknown, d2: unknown, subst: unknown): unknown {
  if (((d1 === null) && al_truthy(xaGtypEffClaimNegP(d2, subst)))) {
    return d2;
  } else if (((d2 === null) && al_truthy(xaGtypEffClaimNegP(d1, subst)))) {
    return d1;
  } else {
    return null;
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

/** Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots. */
export function xaGtypChkAnyArgs(hn: unknown, args: unknown, state: unknown, dyn: unknown): unknown {
  if ((args === null)) {
    return dyn;
  } else {
    const ta = head(args);
    if ((pairp(ta) && al_truthy(xaGtypEffClaimNegP(ta, head(dyn))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected any, got " + xaGtypFmtEval(ta, head(dyn), null)))))));
    } else {
      return xaGtypChkAnyArgs(hn, tail(args), state, dyn);
    }
  }
}

