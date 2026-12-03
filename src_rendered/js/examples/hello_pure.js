// [Alien pure view (js) | 11 fns, 3 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}

// module adt.core

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

/** Optional value ADT representing either absence (`None`) or a present payload (`Some`). */
/** @template A @typedef {{ tag: "AdtCore__None" } | { tag: "AdtCore__Some", val: A }} AdtCore__Option */
/** @template A @returns {AdtCore__Option<A>} */
function AdtCore__None() { return { tag: "AdtCore__None" }; }
/** @param {A} val @template A @returns {AdtCore__Option<A>} */
function AdtCore__Some(val) { return { tag: "AdtCore__Some", val }; }

/** Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`). */
/** @template Ok, Err @typedef {{ tag: "AdtCore__Ok", val: Ok } | { tag: "AdtCore__Err", msg: Err }} AdtCore__Result */
/** @param {Ok} val @template Ok, Err @returns {AdtCore__Result<Ok, Err>} */
function AdtCore__Ok(val) { return { tag: "AdtCore__Ok", val }; }
/** @param {Err} msg @template Ok, Err @returns {AdtCore__Result<Ok, Err>} */
function AdtCore__Err(msg) { return { tag: "AdtCore__Err", msg }; }

/** Generic single-field immutable wrapper struct. */
/** @template A */
class AdtCore__Box {
  constructor(val) {
    this.val = val;
    Object.freeze(this);
  }
}

/** Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition. */
/** @param {AdtCore__Option<bigint>} opt @param {bigint} fallback @requires (fallback >= 0n) @ensures (result >= 0n) @returns {bigint} */
function adt_core__unwrapOr(opt, fallback) {
  const __xar_m = opt;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__None")) {
    return fallback;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some")) {
    const v = __xar_m.val;
    if ((v > 0n)) {
      return v;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some")) {
    return fallback;
  }
  return null;
}

/** Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement. */
/** @param {AdtCore__Option<AdtCore__Result<bigint, string>>} opt @ensures (result >= 0n) @returns {bigint} */
function adt_core__scoreResult(opt) {
  const __xar_m = opt;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__None")) {
    return 0n;
  }
  if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some") && (__xar_m.val !== null && typeof __xar_m.val === "object" && __xar_m.val.tag === "AdtCore__Ok"))) {
    const n = __xar_m.val.val;
    if ((n > 10n)) {
      return (n * 2n);
    }
  }
  if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some") && (__xar_m.val !== null && typeof __xar_m.val === "object" && __xar_m.val.tag === "AdtCore__Ok"))) {
    const n = __xar_m.val.val;
    if ((n > 0n)) {
      return n;
    }
  }
  if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some") && (__xar_m.val !== null && typeof __xar_m.val === "object" && __xar_m.val.tag === "AdtCore__Ok"))) {
    return 0n;
  }
  if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AdtCore__Some") && (__xar_m.val !== null && typeof __xar_m.val === "object" && __xar_m.val.tag === "AdtCore__Err"))) {
    const _msg = __xar_m.val.msg;
    return 0n;
  }
  return null;
}

/** Fixed-element integer vector representing one agent's `(index, index^2)` entry. */
/** @typedef {readonly bigint[]} EntryVec */

/** Map associating string keys with 64-bit integer scores. */
/** @typedef {ReadonlyMap<string, bigint>} ScoreMap */

/** Map indexing agent name strings to their `EntryVec` pairs. */
/** @typedef {ReadonlyMap<string, EntryVec>} EntryIndex */

/** Generic polymorphic pair swap demonstrating explicit function-level type parameters. */
/** @template A, B @param {[A, B]} p @returns {[B, A]} */
function swap(p) {
  return cons(tail(p), head(p));
}

/** Applies a statically checked unary endomorphism twice to a polymorphic value. */
/** @template A @param {((a0: A) => A)} f @param {A} x @returns {A} */
function applyTwice(f, x) {
  return f(f(x));
}

/** Caps a refined positive integer at 100 while preserving the >= 0 postcondition. */
// local
/** @param {bigint} x @requires (x > 0n) @ensures (result >= 0n) @returns {bigint} */
function clampPos(x) {
  if ((x > 100n)) {
    return 100n;
  } else {
    return x;
  }
}

/** Populates a linear (!map str EntryVec) with "agent-<i>" -> #(i, i^2) entries using in-place (!vec i64) updates. */
// local
/** @param {bigint} i @param {bigint} n @param {ReadonlyMap<string, EntryVec>} m @unique m: (!map str entryvec), -> (!map str entryvec) @returns {ReadonlyMap<string, EntryVec>} */
function buildUniqueIndex(i, n, m) {
  if ((i >= n)) {
    return m;
  } else {
    const k = ("agent-" + String(i));
    const v0 = [0n, 0n]; // !unique
    const v1 = mapPut(v0, 0n, i); // !unique
    const v2 = mapPut(v1, 1n, (i * i)); // !unique
    return buildUniqueIndex((i + 1n), n, mapPut(m, k, v2));
  }
}

/** Increments every element in [i, n) of a linear !i32-vec in place via tail recursion. */
// local
/** @param {Int32Array} iv @param {bigint} i @param {bigint} n @unique iv: !i32-vec, -> !i32-vec @returns {Int32Array} */
function bumpI32(iv, i, n) {
  if ((i >= n)) {
    return iv;
  } else {
    return bumpI32(mapPut(iv, i, (al_at(iv, i) + 1n)), (i + 1n), n);
  }
}

/** Exercises packed f32-vec, !i32-vec, and u8-vec SIMD primitives and collects their scalar results. */
// local
/** @returns {readonly bigint[]} */
function simdSummary() {
  const fv = new Float32Array([f64(1n), f64(2n), f64(3n), f64(4n)]);
  const fv2 = f32VecScale(fv, f64(2n));
  const fdot = f64ToInt(f32VecDot(fv, fv2));
  const iv0 = new Int32Array(al_idx(4n)).fill(Number(10n)); // !unique
  const iv1 = bumpI32(iv0, 0n, 4n); // !unique
  const isum = iv1.reduce((a, b) => a + BigInt(b), 0n);
  const uv = Uint8Array.from([65n, 76n, 73n, 69n, 78n], Number);
  const uidx = u8VecFind(uv, 73n, 0n);
  const usum = uv.reduce((a, b) => a + BigInt(b), 0n);
  return [fdot, isum, uidx, usum];
}

/** Returns map length along with the indexed id and square for key as multiple return values. */
// local
/** @param {EntryIndex} m @param {string} key */
function stats(m, key) {
  const v = al_map_get_or(m, key, [0n, 0n]);
  return [al_len(m), al_vec_get_or(v, 0n, 0n), al_vec_get_or(v, 1n, 0n)];
}

/** Looks up a default score from a typed ScoreMap with a non-negative fallback. */
// local
/** @param {ScoreMap} m @param {string} key @returns {bigint} */
function defaultScore(m, key) {
  return al_map_get_or(m, key, 0n);
}

/**
 * End-to-end pure v2 showcase combining qualified ADTs, parameterized containers, generics,
 * checked fn types, with-arena linear maps, SIMD vecs, and bytes-*.
 */
function demo() {
  const seedPair = swap(cons(0n, 19n));
  const seedVal = applyTwice(((n) => {
    return (n + 1n);
  }), head(seedPair));
  const boxed = adt_core__makeBox(clampPos(seedVal));
  const optHit = AdtCore__Some(AdtCore__Ok(adt_core__boxVal(boxed)));
  const optMiss = AdtCore__None();
  const defaults = new Map([["fallback", 7n]]);
  const fallback = defaultScore(defaults, "fallback");
  const arenaRes = (() => {
    const m0 = new Map(); // !unique
    const m1 = buildUniqueIndex(0n, 100n, m0); // !unique
    const origCnt = al_len(m1);
    const m2 = mapDel(m1, "agent-0"); // !unique
    const sScore = adt_core__scoreResult(optHit);
    const sNone = adt_core__unwrapOr(optMiss, fallback);
    const [cnt, id, sq] = stats(m2, "agent-42");
    return [origCnt, cnt, id, sq, sScore, sNone];
  })();
  const hdr = bytesConcat(["ALIN", bytesU32(1n), bytesU64(42n)]);
  const simd = simdSummary();
  return [
    sym("pure-ok"),
    [
      sym("orig-len"),
      nth(0n, arenaRes),
      sym("after-del"),
      nth(1n, arenaRes),
      sym("id"),
      nth(2n, arenaRes),
      sym("sq"),
      nth(3n, arenaRes)
    ],
    [sym("adt-score"), nth(4n, arenaRes), sym("adt-none"), nth(5n, arenaRes)],
    [
      sym("simd-f32-dot"),
      nth(0n, simd),
      sym("i32-sum"),
      nth(1n, simd),
      sym("u8-find"),
      nth(2n, simd),
      sym("u8-sum"),
      nth(3n, simd)
    ],
    [
      sym("bytes-len"),
      al_len(hdr),
      sym("magic"),
      al_sub(hdr, 0n, 4n),
      sym("ver"),
      bytesU32At(hdr, 4n),
      sym("val"),
      bytesU64At(hdr, 8n)
    ]
  ];
}

