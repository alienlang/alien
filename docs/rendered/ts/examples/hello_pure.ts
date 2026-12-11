// [Alien pure view (ts) | 23 fns, 3 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

export namespace adt.core {
  // export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

  /** Optional value ADT representing either absence (`None`) or a present payload (`Some`). */
  export type Option<A> = { tag: "None" } | { tag: "Some"; val: A };
  export function None<A>(): Option<A> { return { tag: "None" }; }
  export function Some<A>(val: A): Option<A> { return { tag: "Some", val }; }

  /** Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`). */
  export type Result<Ok, Err> = { tag: "Ok"; val: Ok } | { tag: "Err"; msg: Err };
  export function Ok<Ok, Err>(val: Ok): Result<Ok, Err> { return { tag: "Ok", val }; }
  export function Err<Ok, Err>(msg: Err): Result<Ok, Err> { return { tag: "Err", msg }; }

  /** Generic single-field immutable wrapper struct. */
  export interface Box<A> {
    readonly val: A;
  }

  /** Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition. */
  /** @requires (fallback >= 0n) @ensures (result >= 0n) */
  export function unwrapOr(opt: Option<bigint>, fallback: bigint): bigint {
    const __xar_m = opt;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return fallback;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const v = __xar_m.val;
      if ((v > 0n)) {
        return v;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      return fallback;
    }
    return null;
  }

  /** Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement. */
  /** @ensures (result >= 0n) */
  export function scoreResult(opt: Option<Result<bigint, string>>): bigint {
    const __xar_m = opt;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
      return 0n;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
      const res = __xar_m.val;
      const __xar_m_2 = res;
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "Ok")) {
        const n = __xar_m_2.val;
        if (((n > 10n) && (n <= 1000000n))) {
          return (n * 2n);
        }
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "Ok")) {
        const n = __xar_m_2.val;
        if ((n > 0n)) {
          return n;
        }
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "Ok")) {
        return 0n;
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "Err")) {
        const _msg = __xar_m_2.msg;
        return 0n;
      }
      return null;
    }
    return null;
  }

}

// local namespace alias adt -> adt.core

/** Non-negative 61-bit integer refinement alias. */
export type NonNegI64 = bigint /* refine n: (>= n 0) */;

/** Strictly positive 61-bit integer refinement alias. */
export type PosI64 = bigint /* refine n: (> n 0) */;

/** Closed singleton symbol union tagging the outcome of demo. */
export type PureStatus = "pure-ok" | "pure-degraded";

/** Optional integer score returning nil outside the supported tier range. */
export type OptScore = bigint | null;

/** Fixed 2-tuple pairing quotient and remainder scores. */
export type ScorePair = [bigint, bigint];

/** Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass. */
export type ArenaReport = [bigint, bigint, bigint, bigint, bigint, bigint];

/** Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id. */
export type ArenaStats = [bigint, bigint, bigint, bigint];

/** Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes. */
export type AdtStats = [bigint, bigint];

/** Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results. */
export type SimdStats = [bigint, bigint, bigint, bigint];

/** Fixed 3-tuple packing magic tag, version number, and payload value. */
export type HeaderInfo = [string, bigint, bigint];

/** Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries. */
export type DemoResult = [string, ArenaStats, AdtStats, SimdStats, HeaderInfo];

/** Generic polymorphic tuple swap demonstrating explicit function-level type parameters. */
export function swap<A, B>(p: [A, B]): [B, A] {
  return [al_vec_ref(p, 1n), al_vec_ref(p, 0n)];
}

/** Computes an optional tier bonus returning nil outside the supported 1..100 range. */
// local
function lookupBonus(tier: bigint): OptScore {
  if (((tier > 0n) && (tier <= 100n))) {
    return (tier * 7n);
  } else {
    return null;
  }
}

/** Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64. */
export function scoreOr(opt: OptScore, fallback: bigint): bigint {
  if ((!(opt === null))) {
    return opt;
  } else {
    return fallback;
  }
}

/** Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e. */
/** @caps !e */
export function keepSeed<A>(_f: ((a0: A) => A), x: A): A {
  return x;
}

/** Caps a refined positive integer at 100 while preserving the >= 0 postcondition. */
// local
function clampPos(x: PosI64): NonNegI64 {
  if ((x > 100n)) {
    return 100n;
  } else {
    return x;
  }
}

/** Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm). */
// local
function statusCode(st: PureStatus): bigint {
  switch (st) {
    case sym("pure-ok"):
    {
      return 1n;
    }
    case sym("pure-degraded"):
    {
      return 0n;
    }
    default: {
      return null;
    }
  }
}

/** Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements. */
// local
function computeAdtScore(seed: bigint): bigint {
  const clamped = ((seed > 0n) ? clampPos(seed) : 0n);
  const boxed = adt.core.makeBox(clamped);
  return adt.core.scoreResult(adt.core.Some(adt.core.Ok(adt.core.boxVal(boxed))));
}

/** Unwraps an empty Option against a non-negative fallback with verified refinements. */
// local
function computeAdtNone(fallback: bigint): bigint {
  return adt.core.unwrapOr(adt.core.None(), ((fallback >= 0n) ? fallback : 0n));
}

/** Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination. */
// local
function bumpI32(iv: Int32Array /* len=4 */, rem: NonNegI64): Int32Array /* len=4 */ {
  // decreases: rem
  if ((rem <= 0n)) {
    return iv;
  } else {
    const idx = (rem - 1n);
    if (((idx >= 0n) && (idx < al_len(iv)))) {
      const cur = al_vec_ref(iv, idx);
      return bumpI32(i32VecSet(iv, idx, (((cur >= -1000000n) && (cur <= 1000000n)) ? (cur + 1n) : cur)), idx);
    } else {
      return iv;
    }
  }
}

/** Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N. */
// local
function dotI32(a: Int32Array /* len=N */, b: Int32Array /* len=N */): NonNegI64 {
  const raw = i32VecDot(a, b);
  if (((raw >= 0n) && (raw <= 1000000n))) {
    return raw;
  } else {
    return 0n;
  }
}

/** Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place. */
// local
function makeBumpedI32(): Int32Array /* len=4 */ {
  return bumpI32(new Int32Array(al_idx(4n)).fill(Number(10n)), 4n);
}

/** Allocates the 4-lane packed i32 weight vector consumed by the dot product. */
// local
function makeWeightsI32(): Int32Array /* len=4 */ {
  return new Int32Array(al_idx(4n)).fill(Number(2n));
}

/** Builds the 5-byte u8 tag buffer carrying a marker byte at index 2. */
// local
function makeTagsU8(): Uint8Array /* len=5 */ {
  return u8VecSet(new Uint8Array(al_idx(5n)).fill(Number(65n)), 2n, 73n);
}

/** Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple. */
// local
function simdSummary(): SimdStats {
  const w0 = makeWeightsI32();
  const iv1 = makeBumpedI32();
  const idot = dotI32(w0, iv1);
  const isumRaw = iv1.reduce((a, b) => a + BigInt(b), 0n);
  const isum = (((isumRaw >= 0n) && (isumRaw <= 1000000n)) ? isumRaw : 0n);
  const uv1 = makeTagsU8();
  const uidxRaw = u8VecFind(uv1, 73n, 0n);
  const uidx = (((uidxRaw >= -1n) && (uidxRaw <= 1000000n)) ? uidxRaw : -1n);
  const usumRaw = uv1.reduce((a, b) => a + BigInt(b), 0n);
  const usum = (((usumRaw >= 0n) && (usumRaw <= 1000000n)) ? usumRaw : 0n);
  return [idot, isum, uidx, usum];
}

/** Packs a fixed-arity heterogeneous header record as (tuple str i64 i64). */
// local
function makeHeader(magic: string, ver: bigint, val: bigint): HeaderInfo {
  return [magic, ver, val];
}

/** Returns a pure typed closure incrementing bounded integers by 2. */
// local
function makeStepper(): ((a0: bigint) => bigint) {
  return ((n: bigint): bigint => {
    if (((n >= -1000n) && (n <= 1000n))) {
      return (n + 2n);
    } else {
      return 0n;
    }
  });
}

/** Splits a bounded total into quotient and remainder via typed bind over (values ...). */
// local
function splitBudget(total: bigint): ScorePair {
  if (((total >= 0n) && (total <= 10000n))) {
    const [q, r]: [bigint, bigint] = [al_div(total, 4n), al_mod(total, 4n)];
    return [q, r];
  } else {
    return [0n, 0n];
  }
}

/** Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values. */
// local
function makeEntry(id: bigint): readonly bigint[] /* len=2 */ {
  if (((id >= 0n) && (id <= 100000n))) {
    return [id, (id * id)];
  } else {
    return [0n, 0n];
  }
}

/** Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple. */
// local
function packArenaReport(q: bigint, r: bigint, id: bigint, sq: bigint, sScore: bigint, sNone: bigint): ArenaReport {
  return [q, r, id, sq, sScore, sNone];
}

/** Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple. */
// local
function runArenaPass(seedVal: bigint, fallback: bigint): ArenaReport {
  {
    // with-arena
    const budget = splitBudget(170n);
    const sScore = computeAdtScore(seedVal);
    const sNone = computeAdtNone(fallback);
    const entry = makeEntry(42n);
    const [q, r, id, sq]: [bigint, bigint, bigint, bigint] = [al_vec_ref(budget, 0n), al_vec_ref(budget, 1n), al_vec_get_or(entry, 0n, 0n), al_vec_get_or(entry, 1n, 0n)];
    return packArenaReport(q, r, id, sq, sScore, sNone);
  }
}

/**
 * End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
 * heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
 */
export function demo(): DemoResult {
  const seedPair = swap([0n, 19n]);
  const _stepper = makeStepper();
  const s0 = al_vec_ref(seedPair, 0n);
  const seedVal = (((s0 > 0n) && (s0 <= 1000n)) ? (s0 + 2n) : 1n);
  const fallback = scoreOr(lookupBonus(1n), 0n);
  const arenaRes = runArenaPass(seedVal, fallback);
  const simd = simdSummary();
  const hdr = makeHeader("ALIEN", 2n, al_vec_ref(arenaRes, 2n));
  const st = ((statusCode(sym("pure-ok")) === 1n) ? sym("pure-ok") : sym("pure-degraded"));
  return [
    st,
    [
      al_vec_ref(arenaRes, 0n),
      al_vec_ref(arenaRes, 1n),
      al_vec_ref(arenaRes, 2n),
      al_vec_ref(arenaRes, 3n)
    ],
    [al_vec_ref(arenaRes, 4n), al_vec_ref(arenaRes, 5n)],
    simd,
    hdr
  ];
}

