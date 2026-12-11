// [Alien pure view (ts) | 17 fns, 2 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}

export namespace result {
  // export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

  /** Optional value ADT representing either absence (`None`) or a present payload (`Some`). */
  export type Option<A> = { tag: "None" } | { tag: "Some"; val: A };
  export function None<A>(): Option<A> { return { tag: "None" }; }
  export function Some<A>(val: A): Option<A> { return { tag: "Some", val }; }

  /** Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`). */
  export type Result<Ok, Err> = { tag: "Ok"; val: Ok } | { tag: "Err"; err: Err };
  export function Ok<Ok, Err>(val: Ok): Result<Ok, Err> { return { tag: "Ok", val }; }
  export function Err<Ok, Err>(err: Err): Result<Ok, Err> { return { tag: "Err", err }; }

  /** Extracts the payload from Some or yields the fallback on None without raising. */
  export function optionUnwrapOr<A>(o: Option<A>, default_: A): A {
    const __xar_m = o;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return default_;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const v = __xar_m.val;
      return v;
    }
    return null;
  }

  /** Transforms a Some payload with a unary function (propagating its effects) while preserving None. */
  /** @caps !e */
  export function optionMap<A, B>(o: Option<A>, f: ((a0: A) => B)): Option<B> {
    const __xar_m = o;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return None();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const v = __xar_m.val;
      return Some(f(v));
    }
    return null;
  }

  /** Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None. */
  /** @caps !e */
  export function optionAndThen<A, B>(o: Option<A>, f: ((a0: A) => Option<B>)): Option<B> {
    const __xar_m = o;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return None();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const v = __xar_m.val;
      return f(v);
    }
    return null;
  }

  /** Returns the primary Option when present, falling back to an alternative Option on None. */
  export function optionOr<A>(o: Option<A>, alt: Option<A>): Option<A> {
    const __xar_m = o;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return alt;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      return o;
    }
    return null;
  }

  /** Extracts the payload from Ok or yields the fallback on Err without raising. */
  export function resultUnwrapOr<Ok, Err>(r: Result<Ok, Err>, default_: Ok): Ok {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return v;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      return default_;
    }
    return null;
  }

  /** Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged. */
  /** @caps !e */
  export function resultMap<Ok, Ok2, Err>(r: Result<Ok, Err>, f: ((a0: Ok) => Ok2)): Result<Ok2, Err> {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return Ok(f(v));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      const e = __xar_m.err;
      return Err(e);
    }
    return null;
  }

  /** Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged. */
  /** @caps !e */
  export function resultMapErr<Ok, Err, Err2>(r: Result<Ok, Err>, f: ((a0: Err) => Err2)): Result<Ok, Err2> {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return Ok(v);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      const e = __xar_m.err;
      return Err(f(e));
    }
    return null;
  }

  /** Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err. */
  /** @caps !e */
  export function resultAndThen<Ok, Ok2, Err>(r: Result<Ok, Err>, f: ((a0: Ok) => Result<Ok2, Err>)): Result<Ok2, Err> {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return f(v);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      const e = __xar_m.err;
      return Err(e);
    }
    return null;
  }

  /** Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged. */
  /** @caps !e */
  export function resultOrElse<Ok, Err, Err2>(r: Result<Ok, Err>, f: ((a0: Err) => Result<Ok, Err2>)): Result<Ok, Err2> {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return Ok(v);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      const e = __xar_m.err;
      return f(e);
    }
    return null;
  }

  /** Converts Ok to Some and discards any Err payload as None. */
  export function resultToOption<Ok, Err>(r: Result<Ok, Err>): Option<Ok> {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Ok")) {
      const v = __xar_m.val;
      return Some(v);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Err")) {
      const _e = __xar_m.err;
      return None();
    }
    return null;
  }

  /** Promotes an Option into a Result, supplying the given error value when absent. */
  export function optionToResult<A, Err>(o: Option<A>, e: Err): Result<A, Err> {
    const __xar_m = o;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return Err(e);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const v = __xar_m.val;
      return Ok(v);
    }
    return null;
  }

  /**
   * Safe map lookup returning Some even when the stored value is nil, or None if absent;
   * uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
   */
  export function mapGetOpt<K, V>(m: ReadonlyMap<K, V>, key: K): Option<V> {
    const val = (m.get(key) ?? null);
    if (((!(val === null)) || m.has(key))) {
      return Some(val);
    } else {
      return None();
    }
  }

  /** Checks a generic index without narrowing exact BigInts to fixnums at the function boundary. */
  export function vecGetOpt<A, Index>(v: readonly A[], i: Index): Option<A> {
    if ((numberp(i) === null)) {
      throw new Error("vec-get-opt: expected integer index");
    } else {
      const n = al_len(v);
      const pos = al_int(i);
      const idx = ((pos < 0n) ? (pos + n) : pos);
      if (((idx < 0n) || (idx >= n))) {
        return None();
      } else {
        return Some(al_vec_ref(v, idx));
      }
    }
  }

  /**
   * Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
   * Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
   */
  export function pvecGetOpt<A, Index>(pv: readonly A[], i: Index): Option<A> {
    if ((numberp(i) === null)) {
      throw new Error("pvec-get-opt: expected integer index");
    } else {
      const n = xaPvecLen(pv);
      const pos = al_int(i);
      const idx = ((pos < 0n) ? (pos + n) : pos);
      if (((idx < 0n) || (idx >= n))) {
        return None();
      } else {
        return Some(xaPvecRef(pv, idx));
      }
    }
  }

  /** Safe list head extraction returning Some on pairs (including nil car) and None on nil. */
  export function listHeadOpt<A>(xs: readonly A[]): Option<A> {
    if (pairp(xs)) {
      return Some(head(xs));
    } else {
      return None();
    }
  }

  /**
   * Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
   * The input stays an unconstrained type parameter so any runtime value still reaches the Err path
   * instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
   */
  export function fromTry<A, B>(r: A): Result<B, string> {
    if ((vecp(r) && (al_len(r) === 2n))) {
      const tag = al_vec_ref(r, 0n);
      if (al_eq(tag, sym("ok"))) {
        const k = 1n;
        return Ok(al_vec_ref([0n, al_vec_ref(r, 1n)], k));
      } else if (al_eq(tag, sym("err"))) {
        const payload = al_vec_ref(r, 1n);
        return Err((stringp(payload) ? payload : formatSexp(payload)));
      } else {
        return Err("from-try: invalid try result");
      }
    } else {
      return Err("from-try: invalid try result");
    }
  }

  /**
   * Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
   * private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
   */
  export function parseLispResult<A>(src: string): Result<A, string> {
    return fromTry(xaStdParseLispTry(src));
  }

}

