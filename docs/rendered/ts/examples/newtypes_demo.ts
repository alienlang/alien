// [Alien pure view (ts) | 18 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}

export type UserId = bigint & { readonly __brand: "UserId" };

export type Port = bigint & { readonly __brand: "Port" };

export type Buf = readonly bigint[] & { readonly __brand: "Buf" };

/** Pure numeric weight trait implemented separately for UserId, its base i64, and Port. */
/** Alien trait Weight: statically monomorphized, zero runtime dispatch. */
export interface Weight<A = unknown> {
  weightOf(x: A): bigint;
}

export interface WeightDyn {
  weightOf(): bigint;
}

export function weightUseridWeightOf(x: UserId): bigint {
  const v = (x as bigint);
  if (((v >= 0n) && (v < 1000000n))) {
    return (v + 10n);
  } else {
    return 10n;
  }
}

/** Alien impl (Weight userid) */
const Weight_userid: Weight<UserId> = { weightOf: weightUseridWeightOf };

export function weightI64WeightOf(x: bigint): bigint {
  if (((x >= 0n) && (x < 1000000n))) {
    return (x + 100n);
  } else {
    return 100n;
  }
}

/** Alien impl (Weight i64) */
const Weight_i64: Weight<bigint> = { weightOf: weightI64WeightOf };

export function weightPortWeightOf(x: Port): bigint {
  return (x as bigint);
}

/** Alien impl (Weight port) */
const Weight_port: Weight<Port> = { weightOf: weightPortWeightOf };

// Alien resolves this trait method statically; this view forwards to the impls.
export function weightOf(x: any): any {
  if (typeof x === "bigint") {
    return weightI64WeightOf(x);
  }
  return weightUseridWeightOf(x);
}

/** Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535. */
/** @ensures ((result >= 1n) && (result <= 65535n)) */
export function portNumber(p: Port): bigint {
  return (p as bigint);
}

/** Increments a port below 65535 while preserving the Port refinement contract. */
/** @requires ((p as bigint) < 65535n) */
export function bumpPort(p: Port): Port {
  return (((p as bigint) + 1n) as Port);
}

/** Sums two closed-world (dyn Weight) values, verified against every packed Weight instance. */
/** @ensures ((result >= 2n) && (result <= 2100000n)) */
export function sumDynWeights(a: WeightDyn, b: WeightDyn): bigint {
  return (a.weightOf() + b.weightOf());
}

/** Reads the length of a borrowed &Buf through borrow projection without consuming ownership. */
// local
function bufLen(b: Readonly<Buf>): bigint {
  return al_len((b as readonly bigint[]));
}

/** Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle. */
// local
function bufHead(b: Readonly<Buf>): bigint {
  return al_vec_get_or((b as readonly bigint[]), 0n, 0n);
}

/** Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle. */
// local
function bufSetHead(b: Buf, v: bigint): Buf {
  if ((al_len((b as readonly bigint[])) > 0n)) {
    return (vecSet((b as readonly bigint[]), 0n, v) as Buf);
  } else {
    return b;
  }
}

/** Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads. */
export function bufRoundtrip(b: Buf, v: bigint): bigint {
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
export function packAndSumDyn(u: UserId, p: Port): bigint {
  return sumDynWeights(((__d: UserId): WeightDyn => ({ weightOf: () => Weight_userid.weightOf(__d) }))(u), ((__d: Port): WeightDyn => ({ weightOf: () => Weight_port.weightOf(__d) }))(p));
}

/** Verifiable refined Port entry proving bump-port produces a valid port in 1..65535. */
/** @ensures ((result >= 1n) && (result <= 65535n)) */
export function verifyPortDemo(): bigint {
  return portNumber(bumpPort((8080n as Port)));
}

/** Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified). */
export function verifyBufDemo(): bigint {
  return bufRoundtrip(([10n, 20n, 30n] as Buf), 50n);
}

export type Meters = number & { readonly __brand: "Meters" };

/** Adds two distances using unboxed f64 parameters and return without allocating any wrapper. */
// local
function addMeters(a: Meters, b: Meters): Meters {
  return (((a as number) + (b as number)) as Meters);
}

/** Scales a distance by a constant factor while preserving the nominal Meters type. */
// local
function scaleMeters(m: Meters, k: number): Meters {
  return (((m as number) * k) as Meters);
}

/** Computes the scaled distance in meters as an integer, shared by eval-demo and main. */
// local
function demoMeters(): bigint {
  return f64ToInt((scaleMeters(addMeters((1.5 as Meters), (2.5 as Meters)), 3.0) as number));
}

/** Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically). */
export function evalDemo(): readonly bigint[] {
  const uid = (7n as UserId);
  const uid2 = (12n as UserId);
  return [(uid2 as bigint), demoMeters(), verifyPortDemo(), verifyBufDemo()];
}

/** Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos. */
export function main(): readonly bigint[] {
  const uid = (7n as UserId);
  const uid2 = (12n as UserId);
  return [
    (uid2 as bigint),
    demoMeters(),
    verifyPortDemo(),
    weightOf(uid),
    weightOf(7n),
    packAndSumDyn(uid, (8081n as Port)),
    verifyBufDemo()
  ];
}

