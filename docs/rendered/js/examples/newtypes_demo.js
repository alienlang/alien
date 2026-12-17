// [Alien pure view (js) | 18 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}

/** @typedef {bigint} UserId */

/** @typedef {bigint} Port */

/** @typedef {readonly bigint[]} Buf */

/** Pure numeric weight trait implemented separately for UserId, its base i64, and Port. */
/**
 * Alien trait Weight: statically monomorphized, zero runtime dispatch.
 * @template A
 * @typedef {Object} Weight
 * @property {(x: A) => bigint} weightOf
 */

/** @param {UserId} x @returns {bigint} */
function weightUseridWeightOf(x) {
  const v = x;
  if (((v >= 0n) && (v < 1000000n))) {
    return (v + 10n);
  } else {
    return 10n;
  }
}

/** Alien impl (Weight userid) @type {Weight<UserId>} */
const Weight_userid = Object.freeze({ weightOf: weightUseridWeightOf });

/** @param {bigint} x @returns {bigint} */
function weightI64WeightOf(x) {
  if (((x >= 0n) && (x < 1000000n))) {
    return (x + 100n);
  } else {
    return 100n;
  }
}

/** Alien impl (Weight i64) @type {Weight<bigint>} */
const Weight_i64 = Object.freeze({ weightOf: weightI64WeightOf });

/** @param {Port} x @returns {bigint} */
function weightPortWeightOf(x) {
  return x;
}

/** Alien impl (Weight port) @type {Weight<Port>} */
const Weight_port = Object.freeze({ weightOf: weightPortWeightOf });

// Alien resolves this trait method statically; this view forwards to the impls.
function weightOf(x) {
  if (x instanceof UserId) {
    return weightUseridWeightOf(x);
  }
  if (typeof x === "bigint") {
    return weightI64WeightOf(x);
  }
  return weightPortWeightOf(x);
}

/** Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535. */
/** @param {Port} p @ensures ((result >= 1n) && (result <= 65535n)) @returns {bigint} */
function portNumber(p) {
  return p;
}

/** Increments a port below 65535 while preserving the Port refinement contract. */
/** @param {Port} p @requires (p < 65535n) @returns {Port} */
function bumpPort(p) {
  return (p + 1n);
}

/** Sums two closed-world (dyn Weight) values, verified against every packed Weight instance. */
/** @param {Weight} a @param {Weight} b @ensures ((result >= 2n) && (result <= 2100000n)) @returns {bigint} */
function sumDynWeights(a, b) {
  return (a.weightOf() + b.weightOf());
}

/** Reads the length of a borrowed &Buf through borrow projection without consuming ownership. */
// local
/** @param {Buf} b @returns {bigint} */
function bufLen(b) {
  return al_len(b);
}

/** Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle. */
// local
/** @param {Buf} b @returns {bigint} */
function bufHead(b) {
  return al_vec_get_or(b, 0n, 0n);
}

/** Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle. */
// local
/** @param {Buf} b @param {bigint} v @returns {Buf} */
function bufSetHead(b, v) {
  if ((al_len(b) > 0n)) {
    return vecSet(b, 0n, v);
  } else {
    return b;
  }
}

/** Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads. */
/** @param {Buf} b @param {bigint} v @returns {bigint} */
function bufRoundtrip(b, v) {
  const n = bufLen(b);
  const before = bufHead(b);
  const b2 = bufSetHead(b, v);
  const after = bufHead(b2);
  if (((n >= 0n) &&
    (n <= 1000000n) &&
    (before >= -1000000n) &&
    (before <= 1000000n) &&
    (after >= -1000000n) &&
    (after <= 1000000n))) {
    return (n + (before + after));
  } else {
    return 0n;
  }
}

/** Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights. */
/** @param {UserId} u @param {Port} p @returns {bigint} */
function packAndSumDyn(u, p) {
  return sumDynWeights(((__d) => ({ weightOf: () => Weight_userid.weightOf(__d) }))(u), ((__d) => ({ weightOf: () => Weight_port.weightOf(__d) }))(p));
}

/** Verifiable refined Port entry proving bump-port produces a valid port in 1..65535. */
/** @ensures ((result >= 1n) && (result <= 65535n)) @returns {bigint} */
function verifyPortDemo() {
  return portNumber(bumpPort(8080n));
}

/** Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified). */
/** @returns {bigint} */
function verifyBufDemo() {
  return bufRoundtrip([10n, 20n, 30n], 50n);
}

/** @typedef {number} Meters */

/** Adds two distances using unboxed f64 parameters and return without allocating any wrapper. */
// local
/** @param {Meters} a @param {Meters} b @returns {Meters} */
function addMeters(a, b) {
  return (a + b);
}

/** Scales a distance by a constant factor while preserving the nominal Meters type. */
// local
/** @param {Meters} m @param {number} k @returns {Meters} */
function scaleMeters(m, k) {
  return (m * k);
}

/** Computes the scaled distance in meters as an integer, shared by eval-demo and main. */
// local
/** @returns {bigint} */
function demoMeters() {
  return f64ToInt(scaleMeters(addMeters(1.5, 2.5), 3.0));
}

/** Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically). */
/** @returns {readonly bigint[]} */
function evalDemo() {
  const uid = 7n;
  const uid2 = 12n;
  return [uid2, demoMeters(), verifyPortDemo(), verifyBufDemo()];
}

/** Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos. */
/** @returns {readonly bigint[]} */
function main() {
  const uid = 7n;
  const uid2 = 12n;
  return [
    uid2,
    demoMeters(),
    verifyPortDemo(),
    weightOf(uid),
    weightOf(7n),
    packAndSumDyn(uid, 8081n),
    verifyBufDemo()
  ];
}

