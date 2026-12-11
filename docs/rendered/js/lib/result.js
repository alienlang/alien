// [Alien pure view (js) | 17 fns, 2 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}

// module result

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

/** Optional value ADT representing either absence (`None`) or a present payload (`Some`). */
/** @template A @typedef {{ tag: "Result__None" } | { tag: "Result__Some", val: A }} Result__Option */
/** @template A @returns {Result__Option<A>} */
function Result__None() { return { tag: "Result__None" }; }
/** @param {A} val @template A @returns {Result__Option<A>} */
function Result__Some(val) { return { tag: "Result__Some", val }; }

/** Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`). */
/** @template Ok, Err @typedef {{ tag: "Result__Ok", val: Ok } | { tag: "Result__Err", err: Err }} Result__Result */
/** @param {Ok} val @template Ok, Err @returns {Result__Result<Ok, Err>} */
function Result__Ok(val) { return { tag: "Result__Ok", val }; }
/** @param {Err} err @template Ok, Err @returns {Result__Result<Ok, Err>} */
function Result__Err(err) { return { tag: "Result__Err", err }; }

/** Extracts the payload from Some or yields the fallback on None without raising. */
/** @template A @param {Result__Option<A>} o @param {A} default_ @returns {A} */
function result__optionUnwrapOr(o, default_) {
  const __xar_m = o;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__None")) {
    return default_;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Some")) {
    const v = __xar_m.val;
    return v;
  }
  return null;
}

/** Transforms a Some payload with a unary function (propagating its effects) while preserving None. */
/** @template A, B @param {Result__Option<A>} o @param {((a0: A) => B)} f @caps !e @returns {Result__Option<B>} */
function result__optionMap(o, f) {
  const __xar_m = o;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__None")) {
    return Result__None();
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Some")) {
    const v = __xar_m.val;
    return Result__Some(f(v));
  }
  return null;
}

/** Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None. */
/** @template A, B @param {Result__Option<A>} o @param {((a0: A) => Result__Option<B>)} f @caps !e @returns {Result__Option<B>} */
function result__optionAndThen(o, f) {
  const __xar_m = o;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__None")) {
    return Result__None();
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Some")) {
    const v = __xar_m.val;
    return f(v);
  }
  return null;
}

/** Returns the primary Option when present, falling back to an alternative Option on None. */
/** @template A @param {Result__Option<A>} o @param {Result__Option<A>} alt @returns {Result__Option<A>} */
function result__optionOr(o, alt) {
  const __xar_m = o;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__None")) {
    return alt;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Some")) {
    return o;
  }
  return null;
}

/** Extracts the payload from Ok or yields the fallback on Err without raising. */
/** @template Ok, Err @param {Result__Result<Ok, Err>} r @param {Ok} default_ @returns {Ok} */
function result__resultUnwrapOr(r, default_) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return v;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    return default_;
  }
  return null;
}

/** Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged. */
/** @template Ok, Ok2, Err @param {Result__Result<Ok, Err>} r @param {((a0: Ok) => Ok2)} f @caps !e @returns {Result__Result<Ok2, Err>} */
function result__resultMap(r, f) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return Result__Ok(f(v));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    const e = __xar_m.err;
    return Result__Err(e);
  }
  return null;
}

/** Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged. */
/** @template Ok, Err, Err2 @param {Result__Result<Ok, Err>} r @param {((a0: Err) => Err2)} f @caps !e @returns {Result__Result<Ok, Err2>} */
function result__resultMapErr(r, f) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return Result__Ok(v);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    const e = __xar_m.err;
    return Result__Err(f(e));
  }
  return null;
}

/** Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err. */
/** @template Ok, Ok2, Err @param {Result__Result<Ok, Err>} r @param {((a0: Ok) => Result__Result<Ok2, Err>)} f @caps !e @returns {Result__Result<Ok2, Err>} */
function result__resultAndThen(r, f) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return f(v);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    const e = __xar_m.err;
    return Result__Err(e);
  }
  return null;
}

/** Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged. */
/** @template Ok, Err, Err2 @param {Result__Result<Ok, Err>} r @param {((a0: Err) => Result__Result<Ok, Err2>)} f @caps !e @returns {Result__Result<Ok, Err2>} */
function result__resultOrElse(r, f) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return Result__Ok(v);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    const e = __xar_m.err;
    return f(e);
  }
  return null;
}

/** Converts Ok to Some and discards any Err payload as None. */
/** @template Ok, Err @param {Result__Result<Ok, Err>} r @returns {Result__Option<Ok>} */
function result__resultToOption(r) {
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Ok")) {
    const v = __xar_m.val;
    return Result__Some(v);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Err")) {
    const _e = __xar_m.err;
    return Result__None();
  }
  return null;
}

/** Promotes an Option into a Result, supplying the given error value when absent. */
/** @template A, Err @param {Result__Option<A>} o @param {Err} e @returns {Result__Result<A, Err>} */
function result__optionToResult(o, e) {
  const __xar_m = o;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__None")) {
    return Result__Err(e);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Result__Some")) {
    const v = __xar_m.val;
    return Result__Ok(v);
  }
  return null;
}

/**
 * Safe map lookup returning Some even when the stored value is nil, or None if absent;
 * uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
 */
/** @template K, V @param {ReadonlyMap<K, V>} m @param {K} key @returns {Result__Option<V>} */
function result__mapGetOpt(m, key) {
  const val = (m.get(key) ?? null);
  if (((!(val === null)) || m.has(key))) {
    return Result__Some(val);
  } else {
    return Result__None();
  }
}

/** Checks a generic index without narrowing exact BigInts to fixnums at the function boundary. */
/** @template A, Index @param {readonly A[]} v @param {Index} i @returns {Result__Option<A>} */
function result__vecGetOpt(v, i) {
  if ((numberp(i) === null)) {
    throw new Error("vec-get-opt: expected integer index");
  } else {
    const n = al_len(v);
    const pos = al_int(i);
    const idx = ((pos < 0n) ? (pos + n) : pos);
    if (((idx < 0n) || (idx >= n))) {
      return Result__None();
    } else {
      return Result__Some(al_vec_ref(v, idx));
    }
  }
}

/**
 * Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
 * Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
 */
/** @template A, Index @param {readonly A[]} pv @param {Index} i @returns {Result__Option<A>} */
function result__pvecGetOpt(pv, i) {
  if ((numberp(i) === null)) {
    throw new Error("pvec-get-opt: expected integer index");
  } else {
    const n = xaPvecLen(pv);
    const pos = al_int(i);
    const idx = ((pos < 0n) ? (pos + n) : pos);
    if (((idx < 0n) || (idx >= n))) {
      return Result__None();
    } else {
      return Result__Some(xaPvecRef(pv, idx));
    }
  }
}

/** Safe list head extraction returning Some on pairs (including nil car) and None on nil. */
/** @template A @param {readonly A[]} xs @returns {Result__Option<A>} */
function result__listHeadOpt(xs) {
  if (pairp(xs)) {
    return Result__Some(head(xs));
  } else {
    return Result__None();
  }
}

/**
 * Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
 * The input stays an unconstrained type parameter so any runtime value still reaches the Err path
 * instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
 */
/** @template A, B @param {A} r @returns {Result__Result<B, string>} */
function result__fromTry(r) {
  if ((vecp(r) && (al_len(r) === 2n))) {
    const tag = al_vec_ref(r, 0n);
    if (al_eq(tag, sym("ok"))) {
      const k = 1n;
      return Result__Ok(al_vec_ref([0n, al_vec_ref(r, 1n)], k));
    } else if (al_eq(tag, sym("err"))) {
      const payload = al_vec_ref(r, 1n);
      return Result__Err((stringp(payload) ? payload : formatSexp(payload)));
    } else {
      return Result__Err("from-try: invalid try result");
    }
  } else {
    return Result__Err("from-try: invalid try result");
  }
}

/**
 * Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
 * private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
 */
/** @template A @param {string} src @returns {Result__Result<A, string>} */
function result__parseLispResult(src) {
  return result__fromTry(xaStdParseLispTry(src));
}

