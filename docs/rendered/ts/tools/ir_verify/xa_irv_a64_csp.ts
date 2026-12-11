// [Alien pure view (ts) | 265 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function mapDel(m: any, k: any): any { const out = new Map(m); out.delete(k); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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
function al_map_fold(fn: any, init: any, m: any): any { // unordered fold calling fn(acc, k, v) for each entry
  if (typeof fn !== "function") throw new TypeError("map-fold: expected function");
  if (!(m instanceof Map)) throw new TypeError("map-fold: expected map");
  let acc = init;
  for (const [k, v] of m.entries()) acc = fn(acc, k, v);
  return acc;
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Symbol or string name of evidence head `x` ("" for anything else). */
// local
function xavA64CspHead(x: unknown): string {
  if (pairp(x)) {
    const h = head(x);
    if ((symbolp(h) || stringp(h))) {
      return al_str(h);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Name of an atom (symbol or string), else "". */
// local
function xavA64CspAtom(x: unknown): string {
  if ((symbolp(x) || stringp(x))) {
    return al_str(x);
  } else {
    return "";
  }
}

/** The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section). */
// local
function xavA64CspFindSec(secs: unknown, found: unknown): unknown {
  if ((secs === null)) {
    if ((found === null)) {
      return "evidence lacks its (csp-v1 ...) section";
    } else {
      return found;
    }
  } else if ((!pairp(secs))) {
    return "malformed evidence section list";
  } else if (al_equal(xavA64CspHead(head(secs)), "csp-v1")) {
    if ((found === null)) {
      return xavA64CspFindSec(tail(secs), head(secs));
    } else {
      return "duplicate (csp-v1 ...) evidence section";
    }
  } else if (al_truthy((() => {
    const h = xavA64CspHead(head(secs));
    return (al_equal(h, "tier2-v1") || (al_equal(h, "air-fn") || al_equal(h, "rodata")));
  })())) {
    return xavA64CspFindSec(tail(secs), found);
  } else {
    return ("unknown evidence section: " + xavA64CspHead(head(secs)));
  }
}

/**
 * Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
 * K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
 * between a prefix and the body), else "".
 */
// local
function xavA64CspPath(p: unknown): string {
  const s = (pairp(p) ? xavA64CspHead(p) : xavA64CspAtom(p));
  if ((pairp(p) && al_equal(s, "rt-cold") && (xavListLen(p) === 2n) && al_truthy(fixnump(nth(1n, p))))) {
    return "rt-cold";
  } else if ((pairp(p) &&
    al_equal(s, "dup") &&
    (xavListLen(p) === 2n) &&
    al_truthy(fixnump(nth(1n, p))) &&
    (nth(1n, p) >= 1n))) {
    return "dup";
  } else if ((pairp(p) && al_equal(s, "pro") && (tail(p) === null))) {
    return "pro";
  } else if (pairp(p)) {
    return "";
  } else if ((al_equal(s, "main") || al_equal(s, "fast") || al_equal(s, "slow"))) {
    return s;
  } else {
    return "";
  }
}

/** True for a fixnum list of length `k`. */
// local
function xavA64CspFxListP(xs: unknown, k: bigint): boolean {
  if ((k === 0n)) {
    return al_bool((xs === null));
  } else if ((!pairp(xs))) {
    return null;
  } else if ((!al_truthy(fixnump(head(xs))))) {
    return null;
  } else {
    return xavA64CspFxListP(tail(xs), al_wrap((k - 1n)));
  }
}

/** Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil. */
// local
function xavA64CspImapShapeErr(es: unknown): string | null {
  if ((es === null)) {
    return null;
  } else if ((!pairp(es))) {
    return "malformed (imap ...) section";
  } else if (al_truthy((() => {
    const e = head(es);
    return al_bool((!(pairp(e) &&
      (xavListLen(e) === 5n) &&
      al_truthy(fixnump(nth(0n, e))) &&
      al_truthy(fixnump(nth(1n, e))) &&
      (!(al_equal(xavA64CspPath(nth(2n, e)), ""))) &&
      al_truthy(fixnump(nth(3n, e))) &&
      al_truthy(fixnump(nth(4n, e))))));
  })())) {
    return ("malformed imap range: " + al_str(head(es)));
  } else {
    return xavA64CspImapShapeErr(tail(es));
  }
}

/** True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors. */
// local
function xavA64CspAnchorsP(as: unknown): boolean {
  return (
    pairp(as)
      ? xavListFold(
        ((ok: boolean, a: any): boolean => {
          return (
            al_truthy(ok)
              ? (
                pairp(a)
                  ? (
                    al_truthy((
                      ((xavListLen(a) === 3n) && (!(al_equal(xavA64CspPath(nth(0n, a)), ""))))
                        ? true
                        : (
                          (xavListLen(a) === 4n)
                            ? (al_truthy(xavA64CspDupAnchorP(a)) ? stringp(nth(3n, a)) : null)
                            : null
                        )
                    ))
                      ? (al_truthy(fixnump(nth(1n, a))) ? fixnump(nth(2n, a)) : null)
                      : null
                  )
                  : null
              )
              : null
          );
        }),
        true,
        as
      )
      : null
  );
}

/**
 * True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
 * register LOC of its own).
 */
// local
function xavA64CspDupAnchorP(a: unknown): boolean {
  return (pairp(a) && (al_bool((xavListLen(a) === 4n)) && al_equal(xavA64CspAtom(nth(0n, a)), "dup")));
}

/** Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor. */
// local
function xavA64CspAnchorLoc(a: readonly unknown[], loc: string): string {
  if (al_truthy(xavA64CspDupAnchorP(a))) {
    return nth(3n, a);
  } else {
    return loc;
  }
}

/** Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil. */
// local
function xavA64CspDefShapeErr(ds: unknown): string | null {
  if ((ds === null)) {
    return null;
  } else if ((!pairp(ds))) {
    return "malformed (def ...) section";
  } else if (al_truthy((() => {
    const d = head(ds);
    return al_bool((!(pairp(d) &&
      (xavListLen(d) === 3n) &&
      stringp(nth(0n, d)) &&
      al_truthy(xavA64CspAnchorsP(nth(1n, d))) &&
      stringp(nth(2n, d)))));
  })())) {
    return ("malformed def record: " + al_str(head(ds)));
  } else {
    return xavA64CspDefShapeErr(tail(ds));
  }
}

/** Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil. */
// local
function xavA64CspCallsShapeErr(recs: unknown): string | null {
  if ((recs === null)) {
    return null;
  } else if ((!pairp(recs))) {
    return "malformed (calls ...) section";
  } else if (al_truthy((() => {
    const r = head(recs);
    return al_bool((!(pairp(r) &&
      (xavListLen(r) === 3n) &&
      al_truthy(fixnump(nth(0n, r))) &&
      pairp(nth(1n, r)) &&
      al_truthy(fixnump(nth(2n, r))))));
  })())) {
    return ("malformed call record: " + al_str(head(recs)));
  } else {
    return xavA64CspCallsShapeErr(tail(recs));
  }
}

/**
 * Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
 * converted call with nothing live in caller-saved registers).
 */
// local
function xavA64CspSitesShapeErr(sites: unknown): string | null {
  if ((sites === null)) {
    return null;
  } else if ((!pairp(sites))) {
    return "malformed site list";
  } else if (al_truthy((() => {
    const s = head(sites);
    return al_bool((!(al_equal(xavA64CspHead(s), "site") &&
      (xavListLen(s) === 3n) &&
      al_truthy(fixnump(nth(1n, s))) &&
      al_equal(xavA64CspHead(nth(2n, s)), "plan") &&
      al_truthy(xavA64CspPlanShapeP(tail(nth(2n, s)))))));
  })())) {
    return ("malformed site record: " + al_str(head(sites)));
  } else {
    return xavA64CspSitesShapeErr(tail(sites));
  }
}

/** True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`. */
// local
function xavA64CspPlanShapeP(ents: unknown): boolean {
  if ((ents === null)) {
    return true;
  } else if ((!pairp(ents))) {
    return null;
  } else if (al_truthy((() => {
    const e = head(ents);
    return (
      pairp(e)
        ? (
          (xavListLen(e) === 3n)
            ? (
              stringp(nth(0n, e))
                ? (
                  al_truthy(fixnump(nth(2n, e)))
                    ? (() => {
                      const c = xavA64CspAtom(nth(1n, e));
                      return (al_equal(c, "val") || (al_equal(c, "raw") || al_equal(c, "fp")));
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  })())) {
    return xavA64CspPlanShapeP(tail(ents));
  } else {
    return null;
  }
}

/** `xs` without its first `k` elements. */
// local
function xavA64CspDrop(xs: unknown, k: bigint): unknown {
  if (((k <= 0n) || (!pairp(xs)))) {
    return xs;
  } else {
    return xavA64CspDrop(tail(xs), al_wrap((k - 1n)));
  }
}

/** True for an instruction that ends a straight-line run: a label, branch, call, return or trap. */
// local
function xavA64CspCutP(ins: readonly unknown[]): boolean {
  switch (head(ins)) {
    case sym("lbl"):
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("cbz"):
    case sym("cbz-far"):
    case sym("cbnz"):
    case sym("cbnz-far"):
    case sym("tbz"):
    case sym("tbz-far"):
    case sym("tbnz"):
    case sym("tbnz-far"):
    case sym("ret"):
    case sym("br"):
    case sym("bl"):
    case sym("blr"):
    case sym("brk"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True for a branch or return that ends a machine basic block (calls do not). */
// local
function xavA64CspBrP(ins: readonly unknown[]): boolean {
  switch (head(ins)) {
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("cbz"):
    case sym("cbz-far"):
    case sym("cbnz"):
    case sym("cbnz-far"):
    case sym("tbz"):
    case sym("tbz-far"):
    case sym("tbnz"):
    case sym("tbnz-far"):
    case sym("ret"):
    case sym("br"):
    case sym("brk"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True for an unconditional transfer (no fallthrough successor). */
// local
function xavA64CspUncondP(ins: readonly unknown[]): boolean {
  switch (head(ins)) {
    case sym("b"):
    case sym("b-far"):
    case sym("ret"):
    case sym("br"):
    case sym("brk"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Branch target label of `ins` (the last label-like operand of a branch), or nil. */
// local
function xavA64CspBrTgt(ins: readonly unknown[]): unknown {
  switch (head(ins)) {
    case sym("b"):
    case sym("b-far"):
    {
      return xavI1(ins);
    }
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("cbz"):
    case sym("cbz-far"):
    case sym("cbnz"):
    case sym("cbnz-far"):
    {
      return xavI2(ins);
    }
    case sym("tbz"):
    case sym("tbz-far"):
    case sym("tbnz"):
    case sym("tbnz-far"):
    {
      return xavI3(ins);
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
 * fuel, capability and out-of-memory traps.
 */
export function xavA64CspNoreturnP(lbl: unknown): boolean {
  return (
    stringp(lbl)
      ? al_or(
        xavStrStartsWithP(lbl, "rt_err_"),
        () => (
          al_equal(lbl, "rt_prim_oob") ||
          (
            al_equal(lbl, "rt_prim_oob_val") ||
            (
              al_equal(lbl, "rt_div_zero") ||
              (
                al_equal(lbl, "rt_sb_stack_err") ||
                (
                  al_equal(lbl, "rt_sandbox_fuel_err") ||
                  (
                    al_equal(lbl, "rt_sb_cap_err") ||
                    (al_equal(lbl, "rt_gc_oom") || al_equal(lbl, "rt_fatal_str"))
                  )
                )
              )
            )
          )
        )
      )
      : null
  );
}

/** GPR read mask of `ins`: value sources plus the base (and index) register of every memory access. */
// local
function xavA64CspGprReads(ins: readonly unknown[]): bigint {
  const base = (() => {
    switch (head(ins)) {
      case sym("ldur-x"):
      case sym("ldr-x"):
      case sym("ldur-w"):
      case sym("ldr-w"):
      case sym("ldur-h"):
      case sym("ldr-h"):
      case sym("ldur-b"):
      case sym("ldr-b"):
      case sym("ldursw-x"):
      case sym("ldrsw-x"):
      case sym("ldursh-x"):
      case sym("ldrsh-x"):
      case sym("ldursb-x"):
      case sym("ldrsb-x"):
      case sym("ldur-d"):
      case sym("ldr-d"):
      case sym("ldur-s"):
      case sym("ldr-s"):
      case sym("ldur-q"):
      case sym("ldr-q"):
      case sym("stur-x"):
      case sym("str-x"):
      case sym("stur-w"):
      case sym("str-w"):
      case sym("stur-h"):
      case sym("str-h"):
      case sym("stur-b"):
      case sym("str-b"):
      case sym("stur-d"):
      case sym("str-d"):
      case sym("stur-s"):
      case sym("str-s"):
      case sym("stur-q"):
      case sym("str-q"):
      case sym("ldr-rx"):
      case sym("ldr-rd"):
      case sym("str-rx"):
      case sym("str-rd"):
      case sym("ldar-x"):
      case sym("ldar-w"):
      case sym("ldaxr-x"):
      case sym("ldaxr-w"):
      {
        return xavI2(ins);
      }
      case sym("ldp-off"):
      case sym("ldp-d-off"):
      case sym("ldp-q-off"):
      case sym("stp-off"):
      case sym("stp-d-off"):
      case sym("stp-q-off"):
      case sym("ldp-post"):
      case sym("stp-pre"):
      {
        return xavI3(ins);
      }
      default:
      {
        return -1n;
      }
    }
  })();
  const dyn = xavA64DynIndex(ins);
  return ((xavA64GprValReadMask(ins) | ((al_truthy(fixnump(base)) && (base >= 0n) && (base < 31n)) ? xavBit(base) : 0n)) | (
    (al_truthy(fixnump(dyn)) && (dyn >= 0n) && (dyn < 31n) && (!(al_equal(dyn, base))))
      ? xavBit(dyn)
      : 0n
  ));
}

/** FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores. */
// local
function xavA64CspFpReads(ins: readonly unknown[]): bigint {
  switch (head(ins)) {
    case sym("stur-d"):
    case sym("str-d"):
    case sym("stur-s"):
    case sym("str-s"):
    case sym("stur-q"):
    case sym("str-q"):
    case sym("str-rd"):
    {
      return xavA64Vbit(xavI1(ins));
    }
    case sym("stp-d-off"):
    case sym("stp-q-off"):
    {
      return (xavA64Vbit(xavI1(ins)) | xavA64Vbit(xavI2(ins)));
    }
    default:
    {
      return xavA64FpSrcMask(ins);
    }
  }
}

/** `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil. */
// local
function xavA64CspStoreSpan(ins: readonly unknown[]): unknown {
  const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
  if ((al_truthy(isSt) && (!(al_eq(head(ins), sym("stp-pre")))))) {
    return cons(base, cons(lo, hi));
  } else {
    return null;
  }
}

/** `(base . (lo . width))` of an immediate-offset load (single or pair), or nil. */
// local
function xavA64CspLoadSpan(ins: readonly unknown[]): unknown {
  const op = head(ins);
  const w = xavA64LoadWidth(op);
  const pairP = member(op, [sym("ldp-off"), sym("ldp-d-off"), sym("ldp-q-off")]);
  if (((w === 0n) || al_eq(op, sym("ldp-post")) || (xavA64DynIndex(ins) >= 0n))) {
    return null;
  } else {
    return cons((al_truthy(pairP) ? xavI3(ins) : xavI2(ins)), cons(xavA64LoadOff(ins), w));
  }
}

/** True when op stores a full 8-byte X register word (single or pair). */
// local
function xavA64CspXstoreP(op: unknown): boolean {
  switch (op) {
    case sym("stur-x"):
    case sym("str-x"):
    case sym("stp-off"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0). */
// local
function xavA64CspConst(v: readonly unknown[], i: bigint, k: bigint, r: bigint, acc: bigint): bigint {
  if ((r === 31n)) {
    return 0n;
  } else if ((i >= k)) {
    return acc;
  } else {
    const ins = al_at(v, i);
    return xavA64CspConst(v, al_wrap((i + 1n)), k, r, ((al_eq(head(ins), sym("movz")) && al_equal(xavI1(ins), r)) ? al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n))) : ((al_eq(head(ins), sym("movk")) && al_equal(xavI1(ins), r) && (acc >= 0n)) ? (al_wrap((acc - (acc & al_wrap((65535n << (al_wrap((16n * xavI3(ins))) & 63n)))))) | al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n)))) : ((!((xavA64GprWriteMask(ins) & xavBit(r)) === 0n)) ? -1n : acc))));
  }
}

/** First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1. */
// local
function xavA64CspPush(v: readonly unknown[], i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return -1n;
  } else if (al_equal(al_at(v, i), [sym("stp-pre"), 29n, 30n, 31n, -2n])) {
    return i;
  } else {
    return xavA64CspPush(v, al_wrap((i + 1n)), n);
  }
}

/** Association lookup of `k` in alist `xs`, or nil. */
// local
function xavA64CspAlist(k: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(head(xs)), k)) {
    return head(xs);
  } else {
    return xavA64CspAlist(k, tail(xs));
  }
}

/** `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it. */
// local
function xavA64CspXbDrop(r: bigint, xb: unknown, wm: bigint): unknown {
  if (((wm & xavBit(r)) === 0n)) {
    return xb;
  } else {
    return xavListFold(
      ((acc: unknown, e: any): unknown => {
        if (al_equal(head(e), r)) {
          return acc;
        } else {
          return append(acc, [e]);
        }
      }),
      null,
      xb
    );
  }
}

/**
 * Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
 * offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
 * a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
 * the destination unknown; other writes drop the register.
 */
// local
function xavA64CspXbStep(ins: readonly unknown[], xb: unknown, kb: unknown): unknown {
  const op = head(ins);
  const wm = xavA64GprWriteMask(ins);
  const d = xavI1(ins);
  const src = xavA64GprValReadMask(ins);
  const b2 = xavA64CspFb(xavI2(ins), xb);
  const b3 = xavA64CspFb(xavI3(ins), xb);
  const subP = member(op, [sym("sub-i"), sym("sub-i12"), sym("sub-r")]);
  const off = (() => {
    switch (op) {
      case sym("mov-rr"):
      {
        return b2;
      }
      case sym("add-i"):
      case sym("sub-i"):
      case sym("add-i12"):
      case sym("sub-i12"):
      {
        if (al_truthy(fixnump(b2))) {
          const k = (
            al_truthy(member(op, [sym("add-i12"), sym("sub-i12")]))
              ? al_wrap((xavI3(ins) * 4096n))
              : xavI3(ins)
          );
          if (al_truthy(subP)) {
            return al_wrap((b2 - k));
          } else {
            return al_wrap((b2 + k));
          }
        } else {
          return b2;
        }
      }
      case sym("add-r"):
      case sym("sub-r"):
      {
        const c3 = xavA64CspAlist(xavI3(ins), kb);
        if ((al_truthy(fixnump(b2)) && pairp(c3))) {
          if (al_truthy(subP)) {
            return al_wrap((b2 - tail(c3)));
          } else {
            return al_wrap((b2 + tail(c3)));
          }
        } else if (((!(b2 === null)) || (!(b3 === null)))) {
          return sym("unk");
        } else {
          return null;
        }
      }
      default:
      {
        if (al_truthy(xavA64CspAnyFbP(src, xb))) {
          return sym("unk");
        } else {
          return null;
        }
      }
    }
  })();
  if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")))) {
    return xavA64CspXbDropMask(xb, wm);
  } else if (((wm === 0n) || (!al_truthy(fixnump(d))) || (d >= 31n))) {
    return xb;
  } else if ((off === null)) {
    return xavA64CspXbDrop(d, xb, -1n);
  } else {
    return cons(cons(d, (al_eq(off, sym("unk")) ? null : off)), xavA64CspXbDrop(d, xb, -1n));
  }
}

/**
 * x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
 * register of unknown offset, else nil.
 */
// local
function xavA64CspFb(r: unknown, xb: unknown): unknown {
  if (al_equal(r, 29n)) {
    return 0n;
  } else if ((!al_truthy(fixnump(r)))) {
    return null;
  } else if (pairp(xavA64CspAlist(r, xb))) {
    const o = tail(xavA64CspAlist(r, xb));
    if ((o === null)) {
      return sym("unk");
    } else {
      return o;
    }
  } else {
    return null;
  }
}

/** True when a register of read mask `m` is x29 or x29-derived under `xb`. */
// local
function xavA64CspAnyFbP(m: bigint, xb: unknown): boolean {
  return (
    (!((m & xavBit(29n)) === 0n))
      ? true
      : xavListFold(
        ((acc: boolean, e: any): boolean => {
          return (al_truthy(acc) ? acc : al_bool((!((m & xavBit(head(e))) === 0n))));
        }),
        null,
        xb
      )
  );
}

/** `xb` without the registers of write mask `wm`. */
// local
function xavA64CspXbDropMask(xb: unknown, wm: bigint): unknown {
  return xavListFold(
    ((acc: unknown, e: any): unknown => {
      if (((wm & xavBit(head(e))) === 0n)) {
        return append(acc, [e]);
      } else {
        return acc;
      }
    }),
    null,
    xb
  );
}

/** Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops. */
// local
function xavA64CspKbStep(ins: readonly unknown[], kb: unknown): unknown {
  const op = head(ins);
  const d = xavI1(ins);
  const wm = xavA64GprWriteMask(ins);
  const old = (al_truthy(fixnump(d)) ? xavA64CspAlist(d, kb) : null);
  const kb1 = xavA64CspXbDropMask(kb, wm);
  if (al_eq(op, sym("movz"))) {
    return cons(cons(d, al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n)))), kb1);
  } else if ((al_eq(op, sym("movk")) && pairp(old))) {
    const acc = tail(old);
    return cons(
      cons(
        d,
        (al_wrap((acc - (acc & al_wrap((65535n << (al_wrap((16n * xavI3(ins))) & 63n)))))) | al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n))))
      ),
      kb1
    );
  } else {
    return kb1;
  }
}

/**
 * `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
 * x29-derived register of unknown offset, or nil for a non-frame store.
 */
// local
function xavA64CspFspan(ins: readonly unknown[], xb: unknown): unknown {
  const sp = xavA64CspStoreSpan(ins);
  const adj = (pairp(sp) ? xavA64CspFb(head(sp), xb) : null);
  if ((adj === null)) {
    return null;
  } else if (al_eq(adj, sym("unk"))) {
    return sym("unk");
  } else {
    return cons(al_wrap((adj + head(tail(sp)))), al_wrap((adj + tail(tail(sp)))));
  }
}

/** True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7. */
// local
function xavA64CspVnilP(v: readonly unknown[], p: bigint, j: bigint, r: unknown): boolean {
  if ((j <= p)) {
    return null;
  } else if ((!((xavA64FpDestMask(al_at(v, j)) & xavA64Vbit(r)) === 0n))) {
    const ins = al_at(v, j);
    return (
      al_eq(head(ins), sym("v-dup-gpr")) &&
      al_bool((xavA64CspConst(v, al_wrap((p + 1n)), j, xavI3(ins), -1n) === 7n))
    );
  } else {
    return xavA64CspVnilP(v, p, al_wrap((j - 1n)), r);
  }
}

/**
 * True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
 * `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
 * The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
 */
// local
function xavA64CspProSrcOk(v: readonly unknown[], p: bigint, i: bigint, r: unknown, woff: unknown): boolean {
  if ((!al_truthy(fixnump(r)))) {
    return null;
  } else if (((r === 31n) || ((r >= 19n) && (r <= 25n)))) {
    return true;
  } else if (((r === 16n) || (r === 17n))) {
    const c = xavA64CspConst(v, al_wrap((p + 1n)), i, r, -1n);
    if (al_equal(woff, -8n)) {
      return al_bool((c >= 0n));
    } else {
      return al_bool((c === 7n));
    }
  } else {
    return null;
  }
}

/**
 * True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
 * registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
 * prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
 * save with its zero count. The first other instruction ends it.
 */
export function xavA64CspProP(v: readonly unknown[], p: bigint, i: bigint, xb: unknown): boolean {
  const ins = al_at(v, i);
  const op = head(ins);
  const fs = xavA64CspFspan(ins, xb);
  const w0 = (pairp(fs) ? head(fs) : null);
  const w1 = (pairp(fs) ? al_wrap((head(fs) + 8n)) : null);
  switch (op) {
    case sym("mov-rr"):
    {
      return al_equal(ins, [sym("mov-rr"), 29n, 31n]);
    }
    case sym("sub-i"):
    case sym("sub-i12"):
    {
      return (
        (al_equal(xavI1(ins), 31n) && al_equal(xavI2(ins), 31n)) ||
        ((al_equal(xavI1(ins), 16n) || al_equal(xavI1(ins), 17n)) && al_equal(xavI2(ins), 29n))
      );
    }
    case sym("add-i"):
    {
      return ((al_equal(xavI1(ins), 16n) || al_equal(xavI1(ins), 17n)) && al_equal(xavI2(ins), 29n));
    }
    case sym("sub-ext"):
    {
      return (al_equal(xavI1(ins), 31n) && al_equal(xavI2(ins), 31n));
    }
    case sym("movz"):
    case sym("movk"):
    {
      return (al_equal(xavI1(ins), 16n) || al_equal(xavI1(ins), 17n));
    }
    case sym("v-dup-gpr"):
    {
      return (al_equal(xavI3(ins), 16n) || al_equal(xavI3(ins), 17n));
    }
    case sym("stur-x"):
    case sym("str-x"):
    {
      return (pairp(fs) ? xavA64CspProSrcOk(v, p, i, xavI1(ins), w0) : null);
    }
    case sym("stp-off"):
    {
      return (
        pairp(fs)
          ? (
            (al_equal(xavI2(ins), 31n) && al_equal(xavI3(ins), 29n) && al_equal(xavI4(ins), -2n))
              ? true
              : (
                al_truthy(xavA64CspProSrcOk(v, p, i, xavI1(ins), w0))
                  ? xavA64CspProSrcOk(v, p, i, xavI2(ins), w1)
                  : null
              )
          )
          : null
      );
    }
    case sym("stur-d"):
    case sym("str-d"):
    {
      return (
        pairp(fs)
          ? (
            al_truthy(fixnump(xavI1(ins)))
              ? (al_bool((xavI1(ins) >= 8n)) && al_bool((xavI1(ins) <= 15n)))
              : null
          )
          : null
      );
    }
    case sym("stp-d-off"):
    {
      return (
        pairp(fs)
          ? (
            al_truthy(fixnump(xavI1(ins)))
              ? (
                (xavI1(ins) >= 8n)
                  ? (
                    (xavI1(ins) <= 15n)
                      ? (
                        al_truthy(fixnump(xavI2(ins)))
                          ? (al_bool((xavI2(ins) >= 8n)) && al_bool((xavI2(ins) <= 15n)))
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
    case sym("stur-q"):
    case sym("str-q"):
    {
      return (pairp(fs) ? xavA64CspVnilP(v, p, al_wrap((i - 1n)), xavI1(ins)) : null);
    }
    case sym("stp-q-off"):
    {
      return (
        pairp(fs)
          ? (
            al_truthy(xavA64CspVnilP(v, p, al_wrap((i - 1n)), xavI1(ins)))
              ? xavA64CspVnilP(v, p, al_wrap((i - 1n)), xavI2(ins))
              : null
          )
          : null
      );
    }
    default:
    {
      return null;
    }
  }
}

/** First index at or after `i` outside the prologue region of the push at `p`, or n. */
export function xavA64CspProEnd(v: readonly unknown[], p: bigint, i: bigint, n: bigint, xb: unknown): bigint {
  if ((i >= n)) {
    return n;
  } else if (al_truthy(xavA64CspProP(v, p, i, xb))) {
    return xavA64CspProEnd(v, p, al_wrap((i + 1n)), n, xavA64CspXbStep(al_at(v, i), xb, null));
  } else {
    return i;
  }
}

/** Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1. */
// local
function xavA64CspHdr(v: readonly unknown[], i: bigint, e: bigint, xb: unknown): bigint {
  if ((i >= e)) {
    return -1n;
  } else {
    const fs = xavA64CspFspan(al_at(v, i), xb);
    if ((pairp(fs) && (head(fs) < 0n) && (tail(fs) > -8n))) {
      return i;
    } else {
      return xavA64CspHdr(v, al_wrap((i + 1n)), e, xavA64CspXbStep(al_at(v, i), xb, null));
    }
  }
}

/** Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`. */
// local
function xavA64CspLastFpStore(v: readonly unknown[], i: bigint, e: bigint, nn: bigint, last: bigint, xb: unknown): bigint {
  if ((i >= e)) {
    return last;
  } else {
    const fs = xavA64CspFspan(al_at(v, i), xb);
    return xavA64CspLastFpStore(v, al_wrap((i + 1n)), e, nn, ((pairp(fs) && (head(fs) < 0n) && (tail(fs) > al_wrap((-8n * al_wrap((nn + 1n)))))) ? i : last), xavA64CspXbStep(al_at(v, i), xb, null));
  }
}

/**
 * Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
 * `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
 */
// local
function xavA64CspHdrCount(v: readonly unknown[], p: bigint, h: bigint): bigint {
  const ins = al_at(v, h);
  if ((al_eq(head(ins), sym("stp-off")) && al_equal(xavI3(ins), 29n) && al_equal(xavI4(ins), -2n))) {
    return xavA64CspConst(v, al_wrap((p + 1n)), h, xavI2(ins), -1n);
  } else if ((al_eq(head(ins), sym("stur-x")) && al_equal(xavI2(ins), 29n) && al_equal(xavI3(ins), -8n))) {
    return xavA64CspConst(v, al_wrap((p + 1n)), h, xavI1(ins), -1n);
  } else {
    return 0n;
  }
}

/**
 * `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
 * footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
 */
// local
function xavA64CspFrameFrom(v: readonly unknown[], i: bigint, n: bigint): unknown {
  const p = xavA64CspPush(v, i, n);
  const e = ((p < 0n) ? -1n : xavA64CspProEnd(v, p, al_wrap((p + 1n)), n, null));
  const h = ((p < 0n) ? -1n : xavA64CspHdr(v, al_wrap((p + 1n)), e, null));
  const nn = ((h < 0n) ? 0n : xavA64CspHdrCount(v, p, h));
  if ((p < 0n)) {
    return cons(0n, -1n);
  } else if ((nn > 0n)) {
    return cons(nn, xavA64CspLastFpStore(v, al_wrap((p + 1n)), e, nn, h, null));
  } else {
    return xavA64CspFrameFrom(v, al_wrap((p + 1n)), n);
  }
}

/** `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from). */
export function xavA64CspFrame(v: readonly unknown[]): unknown {
  return xavA64CspFrameFrom(v, 0n, al_len(v));
}

/**
 * Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
 * (-1 elsewhere).
 */
// local
function xavA64CspProMap(v: readonly unknown[], i: bigint, n: bigint, acc: readonly unknown[], p: bigint, pe: bigint): readonly unknown[] {
  if ((i >= n)) {
    return vec(...reverse(acc));
  } else {
    const pushP = al_equal(al_at(v, i), [sym("stp-pre"), 29n, 30n, 31n, -2n]);
    const p1 = (al_truthy(pushP) ? i : p);
    const pe1 = (al_truthy(pushP) ? xavA64CspProEnd(v, i, al_wrap((i + 1n)), n, null) : ((i >= pe) ? -1n : pe));
    return xavA64CspProMap(v, al_wrap((i + 1n)), n, cons((((!al_truthy(pushP)) && (pe1 >= 0n) && (i < pe1)) ? p1 : -1n), acc), p1, pe1);
  }
}

/** True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`. */
// local
function xavA64CspRootOrNilP(v: readonly unknown[], p: bigint, i: bigint, r: unknown): boolean {
  return (
    al_truthy(fixnump(r))
      ? (
        (al_bool((r >= 19n)) && al_bool((r <= 22n))) ||
        al_bool((xavA64CspConst(v, al_wrap((p + 1n)), i, r, -1n) === 7n))
      )
      : null
  );
}

/**
 * Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
 * `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
 * count, or a zero count in an uncounted frame.
 */
// local
function xavA64CspProHdrErr(v: readonly unknown[], p: bigint, i: bigint, nn: bigint, ins: readonly unknown[]): string | null {
  const stpP = (al_eq(head(ins), sym("stp-off")) && (al_equal(xavI3(ins), 29n) && al_equal(xavI4(ins), -2n)));
  const sturP = (al_eq(head(ins), sym("stur-x")) && (al_equal(xavI2(ins), 29n) && al_equal(xavI3(ins), -8n)));
  if ((!(al_truthy(stpP) || al_truthy(sturP)))) {
    return ("@" + al_str(i) + ": count header written by a store that is no counted header shape");
  } else if ((!(xavA64CspHdrCount(v, p, i) === nn))) {
    return ("@" + al_str(i) + ": prologue count header does not store the slot count " + al_str(nn));
  } else if ((al_truthy(stpP) && (nn > 0n) && (!(al_truthy(xavA64CspRootOrNilP(v, p, i, xavI1(ins))))))) {
    return ("@" + al_str(i) + ": counted prologue stp slot 0 holds neither nil nor a root register");
  } else {
    return null;
  }
}

/** True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`. */
// local
function xavA64CspInFpP(w: bigint, nn: bigint): boolean {
  return (
    al_bool((nn > 0n)) &&
    (al_bool((w < -8n)) && al_bool((w >= al_wrap((-8n * al_wrap((nn + 1n)))))))
  );
}

/**
 * Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
 * must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
 * store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
 * nil Q vector.
 */
// local
function xavA64CspProStoreErr(v: readonly unknown[], p: bigint, i: bigint, nn: bigint, fs: unknown): string | null {
  const ins = al_at(v, i);
  const op = head(ins);
  const w0 = (pairp(fs) ? head(fs) : 0n);
  if ((!(pairp(fs) && (head(fs) < 0n) && (tail(fs) > al_wrap((-8n * al_wrap((nn + 1n)))))))) {
    return null;
  } else if ((tail(fs) > -8n)) {
    return xavA64CspProHdrErr(v, p, i, nn, ins);
  } else if ((!((al_wrap((0n - w0)) & 7n) === 0n))) {
    return ("@" + al_str(i) + ": prologue stores a misaligned word into a GC slot");
  } else if (al_truthy((() => {
    switch (op) {
      case sym("stur-x"):
      case sym("str-x"):
      {
        return xavA64CspProWordOkP(v, p, i, nn, xavI1(ins), w0);
      }
      case sym("stp-off"):
      {
        return (
          al_truthy(xavA64CspProWordOkP(v, p, i, nn, xavI1(ins), w0))
            ? xavA64CspProWordOkP(v, p, i, nn, xavI2(ins), al_wrap((w0 + 8n)))
            : null
        );
      }
      case sym("stur-q"):
      case sym("str-q"):
      {
        return true;
      }
      case sym("stp-q-off"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return null;
  } else {
    return ("@" + al_str(i) + ": prologue " + al_str(op) + " writes a raw, FP or non-root word into the GC slot footprint");
  }
}

/**
 * True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
 * a root register `x19..x22` inside it.
 */
// local
function xavA64CspProWordOkP(v: readonly unknown[], p: bigint, i: bigint, nn: bigint, r: unknown, w: bigint): boolean {
  return ((!(al_truthy(xavA64CspInFpP(w, nn)))) ? true : xavA64CspRootOrNilP(v, p, i, r));
}

/**
 * Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
 * builtins and the portable FFI helpers).
 */
// local
function xavA64CspRtNogcNames(): readonly unknown[] {
  return [
    "rt_cmp",
    "rt_b_eq",
    "rt_b_lt",
    "rt_b_gt",
    "rt_b_le",
    "rt_b_ge",
    "rt_b_not",
    "rt_cmp_i",
    "rt_b_len",
    "rt_b_nth",
    "rt_b_fxor",
    "rt_b_null",
    "rt_b_vecp",
    "rt_b_mapp",
    "rt_b_pidp",
    "rt_b_f64p",
    "rt_b_fx_lt",
    "rt_b_fx_gt",
    "rt_b_fx_le",
    "rt_b_fx_ge",
    "rt_b_fx_eq",
    "rt_b_fxand",
    "rt_b_fxxor",
    "rt_b_fxshl",
    "rt_b_fxshr",
    "rt_b_pairp",
    "rt_b_equal",
    "rt_el_core",
    "rt_b_fx_add",
    "rt_b_fx_sub",
    "rt_b_fx_mul",
    "rt_b_fx_div",
    "rt_b_fx_mod",
    "rt_b_slicep",
    "rt_b_length",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
    "rt_b_f64_eq",
    "rt_rem_slot",
    "rt_b_num_eq",
    "rt_f64_both",
    "rt_b_symbolp",
    "rt_b_stringp",
    "rt_b_numberp",
    "rt_b_futurep",
    "rt_b_u8_vecp",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_slice_chk",
    "rt_b_map_has",
    "rt_b_map_get",
    "rt_f64_unbox",
    "rt_crc32c_hw",
    "rt_b_fx_sub_v",
    "rt_b_f64_vecp",
    "rt_b_i64_vecp",
    "rt_b_f32_vecp",
    "rt_b_i32_vecp",
    "rt_equal_bool",
    "rt_b_slice_eq",
    "rt_val_to_i64",
    "rt_ryu_ent_mv",
    "rt_ryu_format",
    "rt_err_u8_rng",
    "rt_err_i32_rng",
    "rt_b_functionp",
    "rt_b_slice_len",
    "rt_b_char_code",
    "rt_b_slice_ref",
    "rt_arena_enter",
    "rt_big_cmp_abs",
    "rt_b_u8_vec_len",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_sum",
    "rt_str_range_eq",
    "rt_b_bytes_byte",
    "rt_b_unix_close",
    "rt_b_f64_vec_len",
    "rt_b_i64_vec_len",
    "rt_b_f32_vec_len",
    "rt_b_i32_vec_len",
    "rt_b_string_find",
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_find",
    "rt_b_map_get_raw",
    "rt_b_map_has_raw",
    "rt_arena_exit_mv",
    "rt_b_char_code_at",
    "rt_b_string_eq_at",
    "rt_b_bytes_u32_at",
    "rt_val_to_raw_i64",
    "rt_w1d_in_nursery",
    "rt_b_string_length",
    "rt_b_bytes_skip_ws",
    "rt_arena_unwind_to",
    "rt_b_recv_deadline",
    "rt_b_f64_vec_sum_u",
    "rt_b_f64_vec_dot_u",
    "rt_b_recv_stash_put",
    "rt_b_shm_ring_close",
    "rt_w1d_vec_writable",
    "rt_w1d_hash_seed",
    "rt_map_get_str_range",
    "rt_b_map_get_sym_raw",
    "rt_b_map_has_sym_raw",
    "rt_b_map_get_id_sub",
    "rt_b_map_get_str_sub",
    "rt_b_bytes_find_byte",
    "rt_b_recv_stash_take",
    "rt_b_shm_ring_attach",
    "rt_sha1_blocks_shani",
    "rt_sha256_blocks_shani",
    "rt_arena_unwind_to_depth",
    "rt_b_bytes_find_non_ascii",
    "rt_b_bytes_find_html_special",
    "rt_b_i64_popcnt",
    "rt_b_i64_ctz",
    "rt_b_i64_clz",
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at",
    "rt_b_fxmulhi",
    "rt_b_i64_bit_raw",
    "rt_w1d_strbuf_writable",
    "rt_aead_hw_probe",
    "rt_w1d_val_to_low_u64",
    "rt_b_u64_add_carry",
    "rt_b_u64_sub_borrow",
    "rt_b_u64_eq",
    "rt_b_u64_lt",
    "rt_b_u64_le",
    "rt_b_u64_gt",
    "rt_b_u64_ge",
    "rt_aead_aes128_ecb_hw",
    "rt_aead_aes128_gcm_hw",
    "rt_aead_aes256_gcm_hw",
    "rt_aead_chacha20_avx2",
    "rt_aead_chacha20_avx512",
    "rt_aead_aes256_gcm_siv_hw",
    "rt_argon2_fill_block_avx512",
    "rt_argon2_fill_block_avx2",
    "rt_media_hw_probe",
    "rt_crc32_ieee_hw",
    "rt_adler32_hw",
    "rt_r4_byte_op_hw",
    "rt_r4_swizzle4_hw",
    "rt_r4_deinterleave_hw",
    "rt_r4_interleave_hw",
    "rt_r4_macc_u8_hw",
    "rt_r4_resample_h_hw",
    "rt_r4_resample_v16_hw",
    "rt_b_crc32_ieee_str",
    "rt_b_crc32_ieee_u8_vec",
    "rt_b_adler32_update",
    "rt_b_adler32_combine",
    "rt_ext_bytes_len",
    "rt_ext_bytes_u8_at",
    "rt_ext_bytes_u16_at",
    "rt_ext_bytes_u32_at",
    "rt_ext_bytes_eq",
    "rt_ext_bytes_eq_str_at",
    "rt_ext_bytes_cmp_str_range",
    "rt_ext_bytes_crc32c",
    "rt_ffi_find_json_special",
    "rt_ffi_skip_json_ws",
    "rt_ffi_span_eq",
    "rt_ffi_memeq",
    "rt_ffi_copy_at",
    "rt_ffi_memcpy",
    "rt_ffi_memset",
    "rt_ffi_read_u8",
    "rt_ffi_write_u8",
    "rt_ffi_read_i64_fx",
    "rt_ffi_read_i32",
    "rt_ffi_read_u32",
    "rt_ffi_write_i32",
    "rt_ffi_write_i64",
    "rt_ffi_write_f64",
    "rt_ffi_write_f32",
    "rt_ffi_read_u32_be",
    "rt_ffi_write_u32_be",
    "rt_ffi_write_u64_be",
    "rt_ffi_f64_dot_ptr_u",
    "rt_ffi_scan_copy_json_str",
    "rt_ffi_parse_i64_to",
    "rt_ffi_parse_f64_to",
    "rt_ffi_read_leb128_to",
    "rt_ffi_read_zigzag_to",
    "rt_ffi_read_zigzag_array",
    "rt_ffi_write_leb128",
    "rt_ffi_write_zigzag",
    "rt_ffi_write_zigzag_from",
    "rt_ffi_write_zigzag_array",
    "rt_ffi_write_bytes",
    "rt_ffi_write_i64_dec"
  ];
}

/**
 * nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
 * helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
 */
// local
function xavA64CspRtNhrExclP(c: string): boolean {
  return al_or(
    xavStrStartsWithP(c, "rt_arena_"),
    () => member(
      c,
      [
        "rt_b_vec",
        "rt_b_add",
        "rt_b_sub",
        "rt_b_mul",
        "rt_b_list",
        "rt_b_print",
        "rt_b_apply",
        "rt_b_error",
        "rt_b_append",
        "rt_b_funcall",
        "rt_b_map_new",
        "rt_b_fx_sub_v",
        "rt_b_print_err",
        "rt_b_string_append",
        "rt_b_xa_jit_sandbox",
        "rt_b_xa_jit_sandbox_stats",
        "rt_b_xa_jit_sandbox_isolated",
        "rt_rem_slot",
        "rt_b_recv_stash_put",
        "rt_ffi_memset",
        "rt_fatal_str",
        "rt_w1d_in_nursery",
        "rt_w1d_vec_writable",
        "rt_w1d_hash_seed",
        "rt_w1d_strbuf_writable",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod"
      ]
    )
  );
}

/**
 * AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
 * thread-context registers, arenas).
 */
// local
function xavA64CspNhrLBadP(op: string): boolean {
  return al_or(
    member(
      op,
      [
        "l.alloc",
        "l.alloc.fill",
        "l.gc.poll",
        "l.sys",
        "l.store.wb",
        "l.fp.get",
        "l.hp.get",
        "l.hp.set",
        "l.hl.get",
        "l.hl.set",
        "l.tc.load",
        "l.tc.store"
      ]
    ),
    () => xavStrStartsWithP(op, "l.arena")
  );
}

/** Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "". */
// local
function xavA64CspCallee(args: unknown): string {
  if ((!pairp(args))) {
    return "";
  } else {
    const a0 = head(args);
    if ((pairp(a0) && al_truthy(member(xavA64CspHead(a0), ["sym", "str"])) && pairp(tail(a0)))) {
      return xavA64CspAtom(nth(1n, a0));
    } else {
      return xavA64CspAtom(a0);
    }
  }
}

/**
 * No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
 * a list: module callees) or nil when the call is not provably heap-register free.
 */
// local
function xavA64CspNhrCall(op: string, args: unknown, cls: unknown, deps: unknown, nogc: ReadonlyMap<unknown, unknown>): unknown {
  const c = xavA64CspCallee(args);
  if ((al_equal(c, "") || al_truthy(xavAirClausesHasAttrP(cls, "safepoint")))) {
    return null;
  } else if (al_truthy(member(op, ["call", "call.u", "tailcall", "tailcall.u"]))) {
    return cons(c, (al_eq(deps, true) ? null : deps));
  } else if ((nogc.has(c) && (!al_truthy(xavA64CspRtNhrExclP(c))))) {
    return deps;
  } else {
    return null;
  }
}

/** Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`. */
// local
function xavA64CspNhrInst(pi: readonly unknown[], deps: unknown, nogc: ReadonlyMap<unknown, unknown>): unknown {
  const op = nth(1n, pi);
  if ((deps === null)) {
    return null;
  } else if ((al_truthy(member(op, ["call", "call.u", "tailcall", "tailcall.u"])) ||
    al_equal(op, "call.rt") ||
    al_equal(op, "tailcall.rt"))) {
    return xavA64CspNhrCall(op, nth(2n, pi), nth(3n, pi), deps, nogc);
  } else if ((al_equal(op, "h.const") || al_equal(op, "h.refine") || al_truthy(xavStrStartsWithP(op, "v.")))) {
    return deps;
  } else if ((al_truthy(xavStrStartsWithP(op, "l.")) && (!al_truthy(xavA64CspNhrLBadP(op))))) {
    return deps;
  } else if (al_truthy(member(op, ["ret", "jump", "br", "switch", "unreachable"]))) {
    return deps;
  } else if ((al_equal(op, "trap") && (!(al_equal(xavA64CspCallee(nth(2n, pi)), "user"))))) {
    return deps;
  } else {
    return null;
  }
}

/** No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn). */
// local
function xavA64CspNhrFnDeps(af: readonly unknown[], nogc: ReadonlyMap<unknown, unknown>): unknown {
  if (al_truthy(al_at(af, 9n))) {
    return null;
  } else {
    return xavListFold(
      ((deps: unknown, b: any): unknown => {
        return xavA64CspNhrInst(al_at(b, 4n), xavListFold(
          ((d: unknown, pi: any): unknown => {
            return xavA64CspNhrInst(pi, d, nogc);
          }),
          deps,
          al_at(b, 3n)
        ), nogc);
      }),
      true,
      al_at(af, 1n)
    );
  }
}

/** Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set. */
// local
function xavA64CspNhrFix(cands: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  const next = al_map_fold(((acc: ReadonlyMap<unknown, unknown>, k: string, deps: any): ReadonlyMap<unknown, unknown> => {
    if ((pairp(deps) &&
      (!(al_truthy(xavListFold(
        ((ok: boolean, c: any): boolean => {
          return (al_truthy(ok) ? al_bool(cands.has(c)) : null);
        }),
        true,
        deps
      )))))) {
      return acc;
    } else {
      return mapPut(acc, k, deps);
    }
  }), new Map(), cands);
  if ((al_len(next) === al_len(cands))) {
    return cands;
  } else {
    return xavA64CspNhrFix(next);
  }
}

/**
 * Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
 * AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
 * `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
 */
export function xavA64CspPrep(lmod: unknown, mirFns: unknown, rtTbls: readonly unknown[]): readonly unknown[] {
  const nogc = xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, s: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, s, true);
    }),
    new Map(),
    xavA64CspRtNogcNames()
  );
  const items = ((pairp(lmod) && pairp(tail(lmod))) ? tail(tail(lmod)) : null);
  const fns = xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, it: any): ReadonlyMap<unknown, unknown> => {
      if ((pairp(it) && al_equal(xavA64CspHead(it), "func") && (xavListLen(it) >= 6n))) {
        const af = xavA64CspAirFn(it);
        if (vecp(af)) {
          return mapPut(m, al_at(af, 0n), af);
        } else {
          return m;
        }
      } else {
        return m;
      }
    }),
    new Map(),
    ((xavListLen(items) >= 0n) ? items : null)
  );
  const cands = al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: string, af: any): ReadonlyMap<unknown, unknown> => {
    const d = xavA64CspNhrFnDeps(af, nogc);
    if ((d === null)) {
      return m;
    } else {
      return mapPut(m, k, d);
    }
  }), new Map(), fns);
  return [
    sym("csp-prep"),
    lmod,
    fns,
    xavA64CspNhrFix(cands),
    xavA64CspLegacyP(rtTbls),
    xavA64CspLabels(mirFns, new Map()),
    nogc
  ];
}

/** Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`. */
export function xavA64CspPrepForm(form: unknown, lmod: unknown, mirFns: unknown, rtTbls: readonly unknown[]): readonly unknown[] {
  const p = xavA64CspPrep(lmod, mirFns, rtTbls);
  return mapPut(p, 4n, (al_truthy(al_at(p, 4n)) ? al_equal(nth(1n, xavMirDumpRootOf(form, "a64")), 1n) : null));
}

/** `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default. */
export function xavA64CspStrictTbls(rtTbls: readonly unknown[]): readonly unknown[] {
  return rtTbls;
}

/** AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims). */
// local
function xavA64CspLabels(fents: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((!pairp(fents))) {
    return m;
  } else {
    const fe = head(fents);
    const sec = (
      (pairp(fe) && (xavListLen(fe) === 7n) && pairp(nth(6n, fe)))
        ? xavA64CspFindSec(tail(tail(nth(6n, fe))), null)
        : null
    );
    const im = ((pairp(sec) && (xavListLen(sec) >= 4n)) ? nth(3n, sec) : null);
    const fnf = ((pairp(im) && pairp(tail(im))) ? nth(1n, im) : null);
    return xavA64CspLabels(tail(fents), (
      (pairp(fnf) && al_equal(xavA64CspHead(fnf), "fn") && pairp(tail(fnf)) && stringp(nth(0n, fe)))
        ? mapPut(m, xavA64CspAtom(nth(1n, fnf)), nth(0n, fe))
        : m
    ));
  }
}

/** The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L. */
export function xavA64CspRawLmod(x: unknown): unknown {
  if ((vecp(x) && (al_len(x) > 1n) && al_eq(al_at(x, 0n), sym("csp-prep")))) {
    return al_at(x, 1n);
  } else {
    return x;
  }
}

/** `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`). */
export function xavA64CspLegacyTbls(rtTbls: readonly unknown[]): readonly unknown[] {
  return append(rtTbls, [sym("legacy-dump")]);
}

/** True when `rt-tbls` carries the `--legacy-dump` mark. */
export function xavA64CspLegacyP(rtTbls: readonly unknown[]): boolean {
  return xavListFold(
    ((acc: boolean, x: any): boolean => {
      return (al_truthy(acc) ? acc : al_eq(x, sym("legacy-dump")));
    }),
    null,
    rtTbls
  );
}

/** Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil. */
// local
function xavA64CspBattrs(bf: unknown): unknown {
  const b0 = xavA64CspDrop(bf, 3n);
  if ((pairp(b0) && pairp(head(b0)) && al_equal(xavA64CspHead(head(b0)), "attrs"))) {
    return tail(head(b0));
  } else {
    return null;
  }
}

/**
 * Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
 * `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
 * `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
 */
export function xavA64CspAirFn(form: unknown): unknown {
  const name = xavA64CspAtom(nth(1n, form));
  const body0 = xavA64CspDrop(form, 5n);
  const hasA = (pairp(body0) && (pairp(head(body0)) && al_equal(xavA64CspHead(head(body0)), "attrs")));
  const bforms = (al_truthy(hasA) ? tail(body0) : body0);
  const [okP, fparams, errP] = ((nth(2n, form) === null) ? [true, null, null] : xavAirParseParamsLoop(nth(2n, form), null));
  const [okB, blks, b2i, b2a, b2h, errB] = (
  al_truthy(okP)
    ? xavAirParseBlocksLoop(bforms, 0n, null, new Map(), new Map(), new Map(), name)
    : [null, null, null, null, null, errP]
);
  if ((!al_truthy(okB))) {
    return ("unparsable AIR-L function " + name + ": " + al_str(errB));
  } else {
    return xavA64CspAirFnMk(name, blks, bforms, b2i, fparams, (al_truthy(hasA) ? tail(head(body0)) : null), xavA64CspFixNames(form, new Map()));
  }
}

/**
 * Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
 * single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
 * out of the roots by: a fixnum is no heap pointer).
 */
// local
function xavA64CspFixNames(x: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((!pairp(x))) {
    return m;
  } else if (((xavListLen(x) === 3n) &&
    (symbolp(nth(0n, x)) || stringp(nth(0n, x))) &&
    al_equal(xavA64CspAtom(nth(1n, x)), "val") &&
    pairp(nth(2n, x)) &&
    al_truthy(xavListFold(
      ((a: boolean, f: any): boolean => {
        return (al_truthy(a) ? a : al_equal(xavA64CspAtom(f), "fix"));
      }),
      null,
      nth(2n, x)
    )))) {
    return mapPut(m, xavA64CspAtom(nth(0n, x)), true);
  } else if ((al_equal(xavA64CspHead(x), "=") &&
    pairp(tail(x)) &&
    pairp(nth(1n, x)) &&
    (xavListLen(nth(1n, x)) === 2n) &&
    al_truthy(xavListFold(
      ((acc: boolean, c: any): boolean => {
        return (
          al_truthy(acc)
            ? acc
            : (
              pairp(c)
                ? (
                  al_equal(xavA64CspHead(c), "facts")
                    ? xavListFold(
                      ((a: boolean, f: any): boolean => {
                        return (al_truthy(a) ? a : al_equal(xavA64CspAtom(f), "fix"));
                      }),
                      null,
                      tail(c)
                    )
                    : null
                )
                : null
            )
        );
      }),
      null,
      xavA64CspDrop(x, 3n)
    )))) {
    return mapPut(m, xavA64CspAtom(nth(0n, nth(1n, x))), true);
  } else {
    return xavListFold(
      ((acc: ReadonlyMap<unknown, unknown>, y: any): ReadonlyMap<unknown, unknown> => {
        return xavA64CspFixNames(y, acc);
      }),
      m,
      x
    );
  }
}

/** Assemble the model of xav-a64-csp-air-fn from its parsed blocks. */
// local
function xavA64CspAirFnMk(name: string, blks: readonly unknown[], bforms: readonly unknown[], b2i: ReadonlyMap<unknown, unknown>, fparams: readonly unknown[], fattrs: unknown, fixm: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  const bl = xavA64CspBlkModels(blks, bforms, null);
  const vt = xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
      return xavA64CspBlkTypes(b, m);
    }),
    xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, p: any): ReadonlyMap<unknown, unknown> => {
        return mapPut(m, head(p), tail(p));
      }),
      new Map(),
      fparams
    ),
    bl
  );
  const hp = xavListFold(
    ((acc: boolean, b: any): boolean => {
      return (al_truthy(acc) ? acc : xavAirListHasIdP(al_at(b, 5n), "handler"));
    }),
    null,
    bl
  );
  const bad = xavListFold(
    ((acc: boolean, b: any): boolean => {
      return (
        al_truthy(acc)
          ? acc
          : xavListFold(
            ((a: boolean, pi: any): boolean => {
              return (al_truthy(a) ? a : member(nth(1n, pi), ["h.catch.enter", "h.arena.enter", "h.arena.exit"]));
            }),
            null,
            al_at(b, 3n)
          )
      );
    }),
    null,
    bl
  );
  const ok = (
    al_bool((!al_truthy(hp))) &&
    (
      al_bool((!al_truthy(bad))) &&
      (
        al_bool((!(al_truthy(xavAirListHasIdP(fattrs, "isr"))))) &&
        al_bool((!(al_truthy(xavAirListHasIdP(fattrs, "acr-preempt")))))
      )
    )
  );
  return [
    name,
    bl,
    b2i,
    vt,
    fparams,
    fattrs,
    xavListLen(bl),
    xavA64CspSuccs(bl, b2i),
    ok,
    hp,
    vec(...bl),
    fixm
  ];
}

/** Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`. */
// local
function xavA64CspBlkModels(blks: readonly unknown[], bfs: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if (((blks === null) || (!pairp(bfs)))) {
    return reverse(acc);
  } else {
    const b = head(blks);
    const ba = xavA64CspBattrs(head(bfs));
    return xavA64CspBlkModels(tail(blks), tail(bfs), cons(
      [
        nth(0n, b),
        nth(1n, b),
        nth(2n, b),
        nth(3n, b),
        nth(4n, b),
        ba,
        vec(...(nth(3n, b))),
        xavAirListHasIdP(ba, "cold")
      ],
      acc
    ));
  }
}

/** `val-ty` extended with the types of block model `b`'s parameters and destinations. */
// local
function xavA64CspBlkTypes(b: readonly unknown[], m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((acc: ReadonlyMap<unknown, unknown>, pi: any): ReadonlyMap<unknown, unknown> => {
      return xavListFold(
        ((a: ReadonlyMap<unknown, unknown>, d: any): ReadonlyMap<unknown, unknown> => {
          return mapPut(a, head(d), tail(d));
        }),
        acc,
        nth(0n, pi)
      );
    }),
    xavListFold(
      ((acc: ReadonlyMap<unknown, unknown>, p: any): ReadonlyMap<unknown, unknown> => {
        return mapPut(acc, head(p), tail(p));
      }),
      m,
      al_at(b, 2n)
    ),
    al_at(b, 3n)
  );
}

/**
 * Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
 * `(blk ...)` operands of its instructions.
 */
// local
function xavA64CspSuccs(bl: readonly unknown[], b2i: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return vec(...(xavA64CspRevFold(((acc: readonly unknown[], b: any): readonly unknown[] => {
    const [ok, tg, vs, er] = xavAirTermInfo(al_at(b, 4n));
    const edges = append(
      (al_truthy(ok) ? tg : null),
      xavListFold(
        ((a: readonly unknown[], pi: any): readonly unknown[] => {
          return append(a, xavAirCollectBlkOpndsLoop(nth(2n, pi), null));
        }),
        null,
        al_at(b, 3n)
      )
    );
    return cons(
      reverse(
        xavListFold(
          ((a: readonly unknown[], e: any): readonly unknown[] => {
            if (b2i.has(head(e))) {
              return cons(cons((b2i.get(head(e)) ?? null), tail(e)), a);
            } else {
              return a;
            }
          }),
          null,
          edges
        )
      ),
      acc
    );
  }), null, bl)));
}

/** Value names an instruction or terminator `pi` reads (its operands, edge arguments included). */
// local
function xavA64CspUses(pi: readonly unknown[], termP: boolean): readonly unknown[] {
  if (al_truthy(termP)) {
    const [ok, tg, vs, er] = xavAirTermInfo(pi);
    if (al_truthy(ok)) {
      return vs;
    } else {
      return xavAirOpndsVarsLoop(nth(2n, pi), null);
    }
  } else {
    return xavAirOpndsVarsLoop(nth(2n, pi), null);
  }
}

/** `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`). */
// local
function xavA64CspRevFold(f: unknown, acc: readonly unknown[], xs: readonly unknown[]): readonly unknown[] {
  return reverse(xavListFold(f, acc, xs));
}

/**
 * Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
 * liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
 * block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
 * linear in the function size.
 */
// local
function xavA64CspLiveIn(af: readonly unknown[]): readonly unknown[] {
  const m = xavA64CspLiveIter(af, new Map(), 0n);
  return vec(...(xavA64CspMapList(m, al_wrap((al_at(af, 6n) - 1n)), new Map(), null)));
}

/** Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`. */
// local
function xavA64CspMapList(m: ReadonlyMap<unknown, unknown>, i: bigint, dflt: unknown, acc: readonly unknown[]): readonly unknown[] {
  if ((i < 0n)) {
    return acc;
  } else {
    return xavA64CspMapList(m, al_wrap((i - 1n)), dflt, cons(al_map_get_or(m, i, dflt), acc));
  }
}

/** One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2). */
// local
function xavA64CspLiveIter(af: readonly unknown[], li: ReadonlyMap<unknown, unknown>, it: bigint): ReadonlyMap<unknown, unknown> {
  const nl = xavA64CspLiveSweep(af, li, al_wrap((al_at(af, 6n) - 1n)));
  if (((it > al_wrap((al_at(af, 6n) + 2n))) ||
    al_truthy(xavA64CspLiveSameP(nl, li, al_wrap((al_at(af, 6n) - 1n)))))) {
    return nl;
  } else {
    return xavA64CspLiveIter(af, nl, al_wrap((it + 1n)));
  }
}

/** True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow). */
// local
function xavA64CspLiveSameP(a: ReadonlyMap<unknown, unknown>, b: ReadonlyMap<unknown, unknown>, i: bigint): boolean {
  if ((i < 0n)) {
    return true;
  } else if ((!(al_len(al_map_get_or(a, i, new Map())) === al_len(al_map_get_or(b, i, new Map()))))) {
    return null;
  } else {
    return xavA64CspLiveSameP(a, b, al_wrap((i - 1n)));
  }
}

/** Backward sweep over blocks `i` down to 0 updating their live-in sets. */
// local
function xavA64CspLiveSweep(af: readonly unknown[], li: ReadonlyMap<unknown, unknown>, i: bigint): ReadonlyMap<unknown, unknown> {
  if ((i < 0n)) {
    return li;
  } else {
    return xavA64CspLiveSweep(af, mapPut(li, i, xavA64CspLiveEntry(af, li, i)), al_wrap((i - 1n)));
  }
}

/** Values live at the entry of block `bid`, its live parameters included. */
// local
function xavA64CspLiveEntry(af: readonly unknown[], li: unknown, bid: bigint): ReadonlyMap<unknown, unknown> {
  const iv = al_at(al_at(al_at(af, 10n), bid), 6n);
  return xavA64CspLiveBack(iv, al_wrap((al_len(iv) - 1n)), -1n, xavA64CspLiveTerm(af, li, bid));
}

/** Values live just before the terminator of block `bid`: its live-out set and the terminator's reads. */
// local
function xavA64CspLiveTerm(af: readonly unknown[], li: unknown, bid: bigint): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, u: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, u, true);
    }),
    xavA64CspLiveOut(af, li, bid),
    xavA64CspTermUses(af, li, al_at(al_at(al_at(af, 10n), bid), 4n))
  );
}

/**
 * Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
 * argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
 */
// local
function xavA64CspTermUses(af: readonly unknown[], li: unknown, term: readonly unknown[]): readonly unknown[] {
  const [ok, tg, vs, er] = xavAirTermInfo(term);
  if ((!al_truthy(ok))) {
    return xavAirOpndsVarsLoop(nth(2n, term), null);
  } else {
    return xavListFold(
      ((acc: readonly unknown[], e: any): readonly unknown[] => {
        const sb = al_map_get_or(al_at(af, 2n), head(e), -1n);
        const ps = ((sb >= 0n) ? al_at(al_at(al_at(af, 10n), sb), 2n) : null);
        const lv = ((sb >= 0n) ? xavA64CspLiAt(li, sb) : new Map());
        return xavA64CspEdgeUses(tail(e), ps, lv, al_bool((sb < 0n)), acc);
      }),
      xavListFold(
        ((acc: readonly unknown[], e: any): readonly unknown[] => {
          return xavA64CspMsub(acc, xavAirOpndsVarsLoop(tail(e), null));
        }),
        vs,
        tg
      ),
      tg
    );
  }
}

/** `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`). */
// local
function xavA64CspEdgeUses(as: unknown, ps: readonly unknown[], lv: ReadonlyMap<unknown, unknown>, allP: boolean, acc: readonly unknown[]): readonly unknown[] {
  if ((!pairp(as))) {
    return acc;
  } else {
    return xavA64CspEdgeUses(tail(as), (pairp(ps) ? tail(ps) : null), lv, allP, (
      (al_truthy(allP) || (!pairp(ps)) || lv.has(head(head(ps))))
        ? append(xavAirOpndVars(head(as), null), acc)
        : acc
    ));
  }
}

/** `xs` without one occurrence of each element of `ys`. */
// local
function xavA64CspMsub(xs: readonly unknown[], ys: readonly unknown[]): readonly unknown[] {
  if ((ys === null)) {
    return xs;
  } else {
    return xavA64CspMsub(xavA64CspDel1(xs, head(ys)), tail(ys));
  }
}

/** `xs` without its first occurrence of `y`. */
// local
function xavA64CspDel1(xs: readonly unknown[], y: unknown): readonly unknown[] {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), y)) {
    return tail(xs);
  } else {
    return cons(head(xs), xavA64CspDel1(tail(xs), y));
  }
}

/** Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map). */
// local
function xavA64CspLiAt(li: unknown, i: bigint): ReadonlyMap<unknown, unknown> {
  if (vecp(li)) {
    return al_at(li, i);
  } else {
    return al_map_get_or(li, i, new Map());
  }
}

/** Live-out set of block `bid`: the union of its successors' live-in sets without their parameters. */
// local
function xavA64CspLiveOut(af: readonly unknown[], li: unknown, bid: bigint): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, e: any): ReadonlyMap<unknown, unknown> => {
      const ps = al_at(al_at(al_at(af, 10n), head(e)), 2n);
      return al_map_fold(((a: ReadonlyMap<unknown, unknown>, k: string, v: any): ReadonlyMap<unknown, unknown> => {
        if (al_truthy(xavA64CspAlist(k, ps))) {
          return a;
        } else {
          return mapPut(a, k, true);
        }
      }), m, xavA64CspLiAt(li, head(e)));
    }),
    new Map(),
    al_at(al_at(af, 7n), bid)
  );
}

/** Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed). */
// local
function xavA64CspLiveBefore(af: readonly unknown[], li: unknown, bid: bigint, idx: bigint): ReadonlyMap<unknown, unknown> {
  const b = al_at(al_at(af, 10n), bid);
  const iv = al_at(b, 6n);
  const l0 = xavA64CspLiveTerm(af, li, bid);
  const l1 = xavA64CspLiveBack(iv, al_wrap((al_len(iv) - 1n)), idx, l0);
  if ((idx < 0n)) {
    return xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, p: any): ReadonlyMap<unknown, unknown> => {
        return mapDel(m, head(p));
      }),
      l1,
      al_at(b, 2n)
    );
  } else {
    return l1;
  }
}

/** Backward liveness over instructions iv[k] down to (excluding) `stop`. */
// local
function xavA64CspLiveBack(iv: readonly unknown[], k: bigint, stop: bigint, live: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((k <= stop)) {
    return live;
  } else {
    const pi = al_at(iv, k);
    const l1 = xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, d: any): ReadonlyMap<unknown, unknown> => {
        return mapDel(m, head(d));
      }),
      live,
      nth(0n, pi)
    );
    return xavA64CspLiveBack(iv, al_wrap((k - 1n)), stop, xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, u: any): ReadonlyMap<unknown, unknown> => {
        return mapPut(m, u, true);
      }),
      l1,
      xavA64CspUses(pi, null)
    ));
  }
}

/** `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed). */
export function xavA64CspLiveAcross(af: readonly unknown[], li: readonly unknown[], bid: bigint, idx: bigint): readonly unknown[] {
  if (((bid < 0n) || (idx < 0n) || (idx >= al_len(al_at(al_at(al_at(af, 10n), bid), 6n))))) {
    return null;
  } else {
    return xavA64CspLiveAcrossIns(af, li, bid, idx);
  }
}

/** xav-a64-csp-live-across of an instruction (not a terminator) position. */
// local
function xavA64CspLiveAcrossIns(af: readonly unknown[], li: readonly unknown[], bid: bigint, idx: bigint): readonly unknown[] {
  const b = al_at(al_at(af, 10n), bid);
  const pi = al_at(al_at(b, 6n), idx);
  const l = xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, d: any): ReadonlyMap<unknown, unknown> => {
      return mapDel(m, head(d));
    }),
    xavA64CspLiveBefore(af, li, bid, idx),
    nth(0n, pi)
  );
  return mapKeys(l);
}

/** Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil. */
// local
function xavA64CspAirIns(af: readonly unknown[], bid: bigint, idx: bigint): unknown {
  if (((bid < 0n) || (bid >= al_at(af, 6n)))) {
    return null;
  } else {
    const b = al_at(al_at(af, 10n), bid);
    if ((idx < 0n)) {
      return null;
    } else if ((idx < al_len(al_at(b, 6n)))) {
      return al_at(al_at(b, 6n), idx);
    } else if ((idx === al_len(al_at(b, 6n)))) {
      return al_at(b, 4n);
    } else {
      return null;
    }
  }
}

/** True for the AIR call opcodes with a machine call per lowering path. */
// local
function xavA64CspCallOpP(op: unknown): boolean {
  return member(op, ["call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw"]);
}

/**
 * Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
 * for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
 * callee without `safepoint`; every other call one.
 */
export function xavA64CspAirSp(prep: readonly unknown[], pi: readonly unknown[]): bigint {
  const op = nth(1n, pi);
  const c = xavA64CspCallee(nth(2n, pi));
  const spAttr = xavAirClausesHasAttrP(nth(3n, pi), "safepoint");
  if (al_truthy(member(op, ["call.ext", "call.ext.raw"]))) {
    return 0n;
  } else if (al_equal(op, "call.rt")) {
    if (((!al_truthy(spAttr)) &&
      ((al_at(prep, 6n)).has(c) || al_truthy(xavA64CspPureNogcP(nth(3n, pi)))))) {
      return 0n;
    } else {
      return 1n;
    }
  } else if (al_truthy(member(op, ["call", "call.u"]))) {
    if (((!al_truthy(spAttr)) && (al_at(prep, 3n)).has(c))) {
      return 0n;
    } else {
      return 1n;
    }
  } else {
    return 1n;
  }
}

/**
 * True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
 * and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
 */
// local
function xavA64CspPureNogcP(cls: unknown): boolean {
  const ng = xavListFold(
    ((acc: unknown, c: any): unknown => {
      if (((acc === null) &&
        pairp(c) &&
        al_equal(xavA64CspHead(c), "attr") &&
        pairp(tail(c)) &&
        al_equal(xavA64CspAtom(nth(1n, c)), "nogc") &&
        pairp(tail(tail(c))))) {
        return tail(tail(c));
      } else {
        return acc;
      }
    }),
    null,
    (pairp(cls) ? cls : null)
  );
  return (
    pairp(ng) &&
    (al_bool((!(head(ng) === null))) && al_bool(((xavA64CspEffMask(cls, 0n) & 28n) === 0n)))
  );
}

/** Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses. */
// local
function xavA64CspEffMask(xs: unknown, acc: bigint): bigint {
  if ((!pairp(xs))) {
    return acc;
  } else if (al_truthy((() => {
    const c = head(xs);
    return (
      pairp(c)
        ? (
          al_truthy(member(xavA64CspHead(c), ["eff", "effects"]))
            ? (pairp(tail(c)) ? fixnump(nth(1n, c)) : null)
            : null
        )
        : null
    );
  })())) {
    return xavA64CspEffMask(tail(xs), (acc | nth(1n, head(xs))));
  } else if (al_truthy((() => {
    const c = head(xs);
    return (
      pairp(c)
        ? (
          al_equal(xavA64CspHead(c), "attr")
            ? (
              (xavListLen(c) === 3n)
                ? (al_truthy(member(xavA64CspAtom(nth(1n, c)), ["eff", "effects"])) ? fixnump(nth(2n, c)) : null)
                : null
            )
            : null
        )
        : null
    );
  })())) {
    return xavA64CspEffMask(tail(xs), (acc | nth(2n, head(xs))));
  } else {
    return xavA64CspEffMask(tail(xs), acc);
  }
}

/**
 * True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
 * with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
 * `acr-preempt` attribute).
 */
export function xavA64CspEligibleP(prep: readonly unknown[], af: readonly unknown[], bid: bigint, idx: bigint): boolean {
  const pi = xavA64CspAirIns(af, bid, idx);
  return (
    al_truthy(al_at(af, 8n))
      ? (
        pairp(pi)
          ? (
            (idx < al_len(al_at(al_at(al_at(af, 10n), bid), 6n)))
              ? (
                al_truthy(member(nth(1n, pi), ["call", "call.u", "call.rt"]))
                  ? (
                    al_truthy(al_at(al_at(al_at(af, 10n), bid), 7n))
                      ? al_bool((xavA64CspAirSp(prep, pi) === 1n))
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

/** True for a frame address token `(f . OFF)` or `fpu`. */
// local
function xavA64CspFrameTokP(x: unknown): boolean {
  return (al_eq(x, sym("fpu")) || (pairp(x) && al_eq(head(x), sym("f"))));
}

/**
 * Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
 * `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
 * different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
 * (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
 * collector may scan, of no known value), any other mix `unk`.
 */
// local
function xavA64CspTjoin(a: unknown, b: unknown, gcs: ReadonlyMap<unknown, unknown>): unknown {
  if (al_equal(a, b)) {
    return a;
  } else if ((pairp(xavA64CspTnames(a)) &&
    pairp(xavA64CspTnames(b)) &&
    pairp(xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b))))) {
    return xavA64CspTmk(((al_eq(head(a), sym("f0")) && al_eq(head(b), sym("f0"))) ? sym("f0") : ((al_eq(head(a), sym("v")) && al_eq(head(b), sym("v"))) ? sym("v") : sym("w"))), xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b)));
  } else if ((al_eq(a, sym("clob")) || al_eq(b, sym("clob")))) {
    return sym("clob");
  } else if ((al_eq(a, sym("stale")) || al_eq(b, sym("stale")))) {
    return sym("stale");
  } else if ((al_eq(a, sym("undef")) || al_eq(b, sym("undef")))) {
    return sym("undef");
  } else if ((al_truthy(xavA64CspFrameTokP(a)) || al_truthy(xavA64CspFrameTokP(b)))) {
    return sym("fpu");
  } else if ((al_truthy(xavA64CspTcTokP(a)) || al_truthy(xavA64CspTcTokP(b)))) {
    return sym("tcu");
  } else if ((al_truthy(xavA64CspTag0P(a, gcs)) && al_truthy(xavA64CspTag0P(b, gcs)))) {
    return sym("tag0");
  } else if ((al_truthy(xavA64CspFxkP(a, gcs)) && al_truthy(xavA64CspFxkP(b, gcs)))) {
    return sym("fxk");
  } else if ((al_truthy(xavA64CspGcSafeP(a, gcs)) && al_truthy(xavA64CspGcSafeP(b, gcs)))) {
    return sym("gcok");
  } else if (((al_truthy(xavA64CspGcSafeP(a, gcs)) ||
      al_eq(a, sym("eroot")) ||
      (pairp(a) && al_eq(head(a), sym("e")) && (tail(a) >= 19n) && (tail(a) <= 22n))) &&
    (al_truthy(xavA64CspGcSafeP(b, gcs)) ||
      al_eq(b, sym("eroot")) ||
      (pairp(b) && al_eq(head(b), sym("e")) && (tail(b) >= 19n) && (tail(b) <= 22n))))) {
    return sym("eroot");
  } else if ((al_truthy(xavA64CspDpJoinP(a, gcs)) || al_truthy(xavA64CspDpJoinP(b, gcs)))) {
    return sym("dp");
  } else {
    return sym("unk");
  }
}

/**
 * True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
 * their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
 */
// local
function xavA64CspFxkP(x: unknown, gcs: ReadonlyMap<unknown, unknown>): boolean {
  if ((al_eq(x, sym("fxk")) || al_eq(x, sym("tag0")))) {
    return true;
  } else if ((!pairp(x))) {
    return null;
  } else if (al_eq(head(x), sym("f0"))) {
    return true;
  } else if (al_eq(head(x), sym("csel"))) {
    return (al_truthy(xavA64CspFxkP(nth(1n, x), gcs)) ? xavA64CspFxkP(nth(2n, x), gcs) : null);
  } else if (al_eq(head(x), sym("k"))) {
    return (al_bool((tail(x) === 7n)) || (al_bool((tail(x) === 15n)) || al_bool(((tail(x) & 7n) === 0n))));
  } else if (al_truthy(member(head(x), [sym("v"), sym("w")]))) {
    return (
      pairp(xavA64CspTnames(x))
        ? xavListFold(
          ((acc: boolean, nm: any): boolean => {
            return (
              al_truthy(acc)
                ? al_bool((!(member(al_map_get_or(gcs, nm, null), [sym("b1"), sym("tag0")]) === null)))
                : null
            );
          }),
          true,
          xavA64CspTnames(x)
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
 * (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
 */
// local
function xavA64CspGcSafeP(x: unknown, gcs: ReadonlyMap<unknown, unknown>): boolean {
  if ((al_eq(x, sym("gcok")) || al_eq(x, sym("fxk")) || al_eq(x, sym("tag0")))) {
    return true;
  } else if ((!pairp(x))) {
    return null;
  } else if (al_eq(head(x), sym("f0"))) {
    return true;
  } else if (al_eq(head(x), sym("csel"))) {
    return (al_truthy(xavA64CspGcSafeP(nth(1n, x), gcs)) ? xavA64CspGcSafeP(nth(2n, x), gcs) : null);
  } else if (al_eq(head(x), sym("k"))) {
    return (al_bool((tail(x) === 7n)) || (al_bool((tail(x) === 15n)) || al_bool(((tail(x) & 7n) === 0n))));
  } else if (al_truthy(member(head(x), [sym("v"), sym("w")]))) {
    return xavListFold(
      ((acc: boolean, nm: any): boolean => {
        return (al_truthy(acc) ? acc : al_bool(gcs.has(nm)));
      }),
      null,
      xavA64CspTnames(x)
    );
  } else {
    return null;
  }
}

/**
 * Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
 * `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
 */
// local
function xavA64CspTnames(x: unknown): readonly unknown[] {
  if ((!(pairp(x) &&
    (al_eq(head(x), sym("v")) || al_eq(head(x), sym("w")) || al_eq(head(x), sym("f0")))))) {
    return null;
  } else if (stringp(tail(x))) {
    return [tail(x)];
  } else {
    return tail(x);
  }
}

/**
 * Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
 * empty.
 */
// local
function xavA64CspTmk(kind: unknown, ns: readonly unknown[]): unknown {
  const ss = xavListFold(
    ((acc: readonly unknown[], nm: any): readonly unknown[] => {
      return xavA64CspSins(acc, nm);
    }),
    null,
    ns
  );
  if ((ss === null)) {
    return sym("unk");
  } else if ((tail(ss) === null)) {
    return cons(kind, head(ss));
  } else {
    return cons(kind, ss);
  }
}

/** Sorted string list `xs` with `nm` inserted once. */
// local
function xavA64CspSins(xs: readonly unknown[], nm: unknown): readonly unknown[] {
  if ((xs === null)) {
    return [nm];
  } else if (al_equal(head(xs), nm)) {
    return xs;
  } else if (al_truthy(xavA64CspStrLt(nm, head(xs), 0n))) {
    return cons(nm, xs);
  } else {
    return cons(head(xs), xavA64CspSins(tail(xs), nm));
  }
}

/** True when string `a` sorts before `b` (bytewise from `i`, a prefix first). */
// local
function xavA64CspStrLt(a: string, b: string, i: bigint): boolean {
  if ((i >= al_len(b))) {
    return null;
  } else if ((i >= al_len(a))) {
    return true;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xavA64CspStrLt(a, b, al_wrap((i + 1n)));
  }
}

/** Names of `a` also in `b`. */
// local
function xavA64CspTinter(a: readonly unknown[], b: readonly unknown[]): readonly unknown[] {
  return xavListFold(
    ((acc: readonly unknown[], nm: any): readonly unknown[] => {
      if (al_truthy(member(nm, b))) {
        return cons(nm, acc);
      } else {
        return acc;
      }
    }),
    null,
    a
  );
}

/** True when value token `x` names `nm`. */
// local
function xavA64CspTokHasP(x: unknown, nm: unknown): boolean {
  return al_bool((!(member(nm, xavA64CspTnames(x)) === null)));
}

/** Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten. */
// local
function xavA64CspStEntry(): readonly unknown[] {
  return xavA64CspStFill(0n, [new Map(), sym("undef")], ((r: bigint): unknown => {
    if ((r === 29n)) {
      return cons(sym("f"), 0n);
    } else if ((r === 28n)) {
      return cons(sym("tc"), 0n);
    } else if ((r === 31n)) {
      return sym("unk");
    } else {
      return cons(sym("e"), r);
    }
  }));
}

/** State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown. */
// local
function xavA64CspStUnknown(): readonly unknown[] {
  return xavA64CspStFill(0n, [new Map(), sym("unk")], ((r: bigint): unknown => {
    if ((r === 29n)) {
      return cons(sym("f"), 0n);
    } else if ((r === 28n)) {
      return cons(sym("tc"), 0n);
    } else {
      return sym("unk");
    }
  }));
}

/** 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`. */
// local
function xavA64CspStFill(r: bigint, tail_2: readonly unknown[], f: ((a0: bigint) => unknown)): readonly unknown[] {
  return vec(...(append(xavA64CspStRegs(63n, f, null), tail_2)));
}

/** Register tokens `f(0) .. f(r)` as a list. */
// local
function xavA64CspStRegs(r: bigint, f: ((a0: bigint) => unknown), acc: readonly unknown[]): readonly unknown[] {
  if ((r < 0n)) {
    return acc;
  } else {
    return xavA64CspStRegs(al_wrap((r - 1n)), f, cons(f(r), acc));
  }
}

/** Join of two states (slot by slot; frame words absent on one side read as its absent-word token). */
// local
function xavA64CspStJoin(a: readonly unknown[], b: readonly unknown[], gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  const da = al_at(a, 65n);
  const db = al_at(b, 65n);
  const fa = al_at(a, 64n);
  const fb = al_at(b, 64n);
  const tda = al_map_get_or(fa, 1000000n, sym("unk"));
  const tdb = al_map_get_or(fb, 1000000n, sym("unk"));
  const fm = ((al_eq(fa, fb) && al_equal(da, db)) ? fa : al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    if (fb.has(k)) {
      return m;
    } else {
      const j1 = xavA64CspTjoin(t1, ((k >= 1000000n) ? tdb : db), gcs);
      if (al_equal(j1, t1)) {
        return m;
      } else {
        return mapPut(m, k, j1);
      }
    }
  }), al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t2: any): ReadonlyMap<unknown, unknown> => {
    const t1 = al_map_get_or(fa, k, ((k >= 1000000n) ? tda : da));
    const j1 = xavA64CspTjoin(t1, t2, gcs);
    if ((fa.has(k) && al_equal(j1, t1))) {
      return m;
    } else {
      return mapPut(m, k, j1);
    }
  }), fa, fb), fa));
  return mapPut(mapPut(xavA64CspRegJoin(a, b, 0n, a, gcs), 64n, fm), 65n, xavA64CspTjoin(da, db, gcs));
}

/** `acc` with registers [r, 64) joined from `a` and `b`. */
// local
function xavA64CspRegJoin(a: readonly unknown[], b: readonly unknown[], r: bigint, acc: readonly unknown[], gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if ((r >= 64n)) {
    return acc;
  } else if (al_equal(al_at(a, r), al_at(b, r))) {
    return xavA64CspRegJoin(a, b, al_wrap((r + 1n)), acc, gcs);
  } else {
    return xavA64CspRegJoin(a, b, al_wrap((r + 1n)), mapPut(acc, r, xavA64CspTjoin(al_at(a, r), al_at(b, r), gcs)), gcs);
  }
}

/** True when states `a` and `b` are equal. */
// local
function xavA64CspStEqP(a: readonly unknown[], b: readonly unknown[]): boolean {
  return (
    al_truthy(xavA64CspRegEqP(a, b, 0n))
      ? (
        al_equal(al_at(a, 65n), al_at(b, 65n))
          ? (
            (al_len(al_at(a, 64n)) === al_len(al_at(b, 64n)))
              ? al_map_fold(((ok: boolean, k: bigint, t1: any): boolean => {
                return (al_truthy(ok) ? al_equal(t1, al_map_get_or(al_at(b, 64n), k, sym("none"))) : null);
              }), true, al_at(a, 64n))
              : null
          )
          : null
      )
      : null
  );
}

/** True when the register slots [r, 64) of `a` and `b` are equal. */
// local
function xavA64CspRegEqP(a: readonly unknown[], b: readonly unknown[], r: bigint): boolean {
  if ((r >= 64n)) {
    return true;
  } else if ((!(al_equal(al_at(a, r), al_at(b, r))))) {
    return null;
  } else {
    return xavA64CspRegEqP(a, b, al_wrap((r + 1n)));
  }
}

/**
 * State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
 * every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
 * the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
 * `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
 * register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
 * else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
 * every word (it is redefined on this edge).
 */
// local
function xavA64CspRename(st: readonly unknown[], pairs: readonly unknown[], gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if ((pairs === null)) {
    return st;
  } else {
    const tn = ((pr: any): unknown => {
      if (al_truthy(fixnump(head(pr)))) {
        return tail(tail(tail(pr)));
      } else {
        return tail(tail(pr));
      }
    });
    const hits = xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, pr: any): ReadonlyMap<unknown, unknown> => {
        const x = ((!al_truthy(fixnump(head(pr)))) ? null : ((head(pr) >= 0n) ? al_at(st, head(pr)) : al_map_get_or(al_at(st, 64n), head(pr), al_at(st, 65n))));
        const fr = (al_truthy(fixnump(head(pr))) ? head(tail(pr)) : null);
        if ((!al_truthy(fixnump(head(pr))))) {
          return m;
        } else if ((pairp(xavA64CspTnames(fr)) && al_truthy(xavA64CspTokHasP(x, head(xavA64CspTnames(fr)))))) {
          return mapPut(m, head(pr), tn(pr));
        } else if ((pairp(fr) && al_eq(head(fr), sym("c")) && al_truthy(xavA64CspGcSafeP(x, tail(fr))))) {
          return mapPut(m, head(pr), tn(pr));
        } else if ((pairp(fr) && al_eq(head(fr), sym("sel")) && al_truthy(xavA64CspSelMatchP(x, tail(fr), gcs)))) {
          return mapPut(m, head(pr), tn(pr));
        } else {
          return m;
        }
      }),
      new Map(),
      pairs
    );
    const ph = al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, x: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, x, true);
    }), new Map(), hits);
    const ent = xavListFold(
      ((acc: unknown, pr: any): unknown => {
        const fr = (al_truthy(fixnump(head(pr))) ? head(tail(pr)) : head(pr));
        const to_2 = (al_truthy(fixnump(head(pr))) ? tail(tail(pr)) : tail(pr));
        const fn = xavA64CspTnames(fr);
        if (((!al_truthy(fixnump(head(pr)))) &&
          pairp(fr) &&
          al_truthy(member(head(fr), [sym("e"), sym("k")])))) {
          return [al_at(acc, 0n), mapPut(al_at(acc, 1n), fr, to_2), al_at(acc, 2n)];
        } else if ((fn === null)) {
          return [
            al_at(acc, 0n),
            al_at(acc, 1n),
            (pairp(to_2) ? mapPut(al_at(acc, 2n), tail(to_2), true) : al_at(acc, 2n))
          ];
        } else if ((al_truthy(fixnump(head(pr))) && ph.has(tail(to_2)))) {
          return [al_at(acc, 0n), al_at(acc, 1n), mapPut(al_at(acc, 2n), tail(to_2), true)];
        } else {
          return [
            mapPut(al_at(acc, 0n), head(fn), xavA64CspSins(al_map_get_or(al_at(acc, 0n), head(fn), null), tail(to_2))),
            al_at(acc, 1n),
            mapPut(al_at(acc, 2n), tail(to_2), true)
          ];
        }
      }),
      [new Map(), new Map(), new Map()],
      pairs
    );
    const rn = ((x: any): unknown => {
      return xavA64CspRenTok(x, al_at(ent, 0n), al_at(ent, 1n), al_at(ent, 2n), gcs);
    });
    const s1 = mapPut(xavA64CspStMapRegs(st, 0n, rn), 64n, al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, k, rn(t1));
    }), new Map(), al_at(st, 64n)));
    return al_map_fold(((s2: readonly unknown[], k: bigint, nm: any): readonly unknown[] => {
      if ((k >= 0n)) {
        return mapPut(s2, k, xavA64CspTokAdd(al_at(s2, k), nm));
      } else {
        return mapPut(s2, 64n, mapPut(al_at(s2, 64n), k, xavA64CspTokAdd(al_map_get_or(al_at(s2, 64n), k, sym("unk")), nm)));
      }
    }), s1, hits);
  }
}

/**
 * Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
 * and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
 * dropped); any other token unchanged.
 */
// local
function xavA64CspRenTok(x: unknown, gm: ReadonlyMap<unknown, unknown>, tm: ReadonlyMap<unknown, unknown>, tos: ReadonlyMap<unknown, unknown>, gcs: ReadonlyMap<unknown, unknown>): unknown {
  const ns = xavA64CspTnames(x);
  if ((pairp(x) && tm.has(x))) {
    return (tm.get(x) ?? null);
  } else if ((ns === null)) {
    return x;
  } else {
    const r = xavA64CspTmk(head(x), xavListFold(
      ((acc: readonly unknown[], nm: any): readonly unknown[] => {
        return append(al_map_get_or(gm, nm, null), (tos.has(nm) ? acc : cons(nm, acc)));
      }),
      null,
      ns
    ));
    if ((!(al_eq(r, sym("unk"))))) {
      return r;
    } else if (al_truthy(xavA64CspGcSafeP(x, gcs))) {
      return sym("gcok");
    } else {
      return sym("unk");
    }
  }
}

/** Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value). */
// local
function xavA64CspTokAdd(x: unknown, nm: unknown): unknown {
  if (pairp(xavA64CspTnames(x))) {
    return xavA64CspTmk(head(x), cons(nm, xavA64CspTnames(x)));
  } else {
    return cons(sym("w"), nm);
  }
}

/** True when tokens `a` and `b` share a value name. */
// local
function xavA64CspSameValP(a: unknown, b: unknown): boolean {
  return pairp(xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b)));
}

/** `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged. */
// local
function xavA64CspStMapRegs(st: readonly unknown[], r: bigint, f: ((a0: unknown) => unknown)): readonly unknown[] {
  if ((r >= 64n)) {
    return st;
  } else {
    const v = al_at(st, r);
    const nv = f(v);
    return xavA64CspStMapRegs((al_eq(nv, v) ? st : mapPut(st, r, nv)), al_wrap((r + 1n)), f);
  }
}

/** Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register). */
// local
function xavA64CspGtok(st: readonly unknown[], r: unknown, spP: boolean): unknown {
  if ((!al_truthy(fixnump(r)))) {
    return sym("unk");
  } else if ((r === 31n)) {
    if (al_truthy(spP)) {
      return al_at(st, 31n);
    } else {
      return cons(sym("k"), 0n);
    }
  } else if ((r < 0n)) {
    return sym("unk");
  } else {
    return al_at(st, r);
  }
}

/** `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped). */
// local
function xavA64CspGset(st: readonly unknown[], r: unknown, x: unknown): readonly unknown[] {
  if ((al_truthy(fixnump(r)) && (r >= 0n) && (r < 31n))) {
    return mapPut(st, r, x);
  } else {
    return st;
  }
}

/**
 * Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
 * multiple of 8 stay `tag0`, others become fresh.
 */
// local
function xavA64CspTadd(a: unknown, k: bigint, fresh: unknown): unknown {
  if ((pairp(a) && al_eq(head(a), sym("f")))) {
    return cons(sym("f"), al_wrap((tail(a) + k)));
  } else if (al_eq(a, sym("fpu"))) {
    return sym("fpu");
  } else if ((pairp(a) && al_eq(head(a), sym("tc")))) {
    return cons(sym("tc"), al_wrap((tail(a) + k)));
  } else if (al_eq(a, sym("tcu"))) {
    return sym("tcu");
  } else if ((pairp(a) && al_eq(head(a), sym("k")))) {
    return cons(sym("k"), al_wrap((tail(a) + k)));
  } else if ((al_eq(a, sym("tag0")) && ((k & 7n) === 0n))) {
    return sym("tag0");
  } else {
    return fresh;
  }
}

/**
 * Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
 * frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
 */
// local
function xavA64CspTaddR(a: unknown, b: unknown, subP: boolean, fresh: unknown, gcs: ReadonlyMap<unknown, unknown>): unknown {
  const kc = ((x: any): boolean => {
    return (pairp(x) && al_eq(head(x), sym("k")));
  });
  if ((al_truthy(kc(b)) && (!al_truthy(kc(a))))) {
    return xavA64CspTadd(a, (al_truthy(subP) ? al_wrap((0n - tail(b))) : tail(b)), (al_truthy(xavA64CspFrameTokP(a)) ? sym("fpu") : (al_truthy(xavA64CspTcTokP(a)) ? sym("tcu") : fresh)));
  } else if ((al_truthy(kc(a)) &&
    (!al_truthy(subP)) &&
    (al_truthy(xavA64CspFrameTokP(b)) || al_truthy(xavA64CspTcTokP(b))))) {
    return xavA64CspTadd(b, tail(a), (al_truthy(xavA64CspFrameTokP(b)) ? sym("fpu") : sym("tcu")));
  } else if ((al_truthy(kc(a)) && al_truthy(kc(b)))) {
    return cons(sym("k"), (al_truthy(subP) ? al_wrap((tail(a) - tail(b))) : al_wrap((tail(a) + tail(b)))));
  } else if ((al_truthy(xavA64CspFrameTokP(a)) || al_truthy(xavA64CspFrameTokP(b)))) {
    return sym("fpu");
  } else if ((al_truthy(xavA64CspTcTokP(a)) || al_truthy(xavA64CspTcTokP(b)))) {
    return sym("tcu");
  } else if ((al_truthy(xavA64CspTag0P(a, gcs)) && al_truthy(xavA64CspTag0P(b, gcs)))) {
    return sym("tag0");
  } else {
    return fresh;
  }
}

/**
 * State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
 * becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
 */
// local
function xavA64CspWriteFresh(st: readonly unknown[], wm: bigint, fm: bigint, j: bigint, src: bigint, dpP: boolean): readonly unknown[] {
  const x = (al_truthy(xavA64CspMaskFrameP(st, src, 0n)) ? sym("fpu") : (al_truthy(xavA64CspMaskTcP(st, src, 0n)) ? sym("tcu") : (al_truthy(dpP) ? cons(sym("dp"), j) : cons(sym("i"), j))));
  return xavA64CspFreshLoop(xavA64CspFreshLoop(st, wm, 0n, 31n, 0n, x), fm, 0n, 32n, 32n, (al_truthy(dpP) ? cons(sym("dp"), j) : cons(sym("i"), j)));
}

/** True when a GPR of mask `m` (from `r`) holds a frame address token. */
// local
function xavA64CspMaskFrameP(st: readonly unknown[], m: bigint, r: bigint): boolean {
  if ((r >= 31n)) {
    return null;
  } else if (((!((m & xavBit(r)) === 0n)) && al_truthy(xavA64CspFrameTokP(al_at(st, r))))) {
    return true;
  } else {
    return xavA64CspMaskFrameP(st, m, al_wrap((r + 1n)));
  }
}

/**
 * `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
 * distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
 */
// local
function xavA64CspFreshLoop(st: readonly unknown[], m: bigint, r: bigint, lim: bigint, base: bigint, x: unknown): readonly unknown[] {
  if (((r >= lim) || (m === 0n))) {
    return st;
  } else if (((m & xavBit(r)) === 0n)) {
    return xavA64CspFreshLoop(st, m, al_wrap((r + 1n)), lim, base, x);
  } else {
    return xavA64CspFreshLoop(mapPut(st, al_wrap((base + r)), (
      (pairp(x) && (al_eq(head(x), sym("i")) || al_eq(head(x), sym("dp"))))
        ? cons(head(x), al_wrap((al_wrap((tail(x) * 64n)) + al_wrap((base + r)))))
        : x
    )), al_wrap((m - xavBit(r))), al_wrap((r + 1n)), lim, base, x);
  }
}

/**
 * Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
 * of `ws` (`(off . token)`) written.
 */
// local
function xavA64CspFmStore(fm: ReadonlyMap<unknown, unknown>, lo: bigint, hi: bigint, ws: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  const m1 = (
    (al_len(fm) < al_wrap((hi - lo)))
      ? al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
        if (((k < hi) && (al_wrap((k + 8n)) > lo))) {
          return m;
        } else {
          return mapPut(m, k, t1);
        }
      }), new Map(), fm)
      : xavA64CspFmDel(fm, al_wrap((lo - 7n)), hi)
  );
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, w: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, head(w), tail(w));
    }),
    m1,
    ws
  );
}

/** `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps). */
// local
function xavA64CspFmDel(m: ReadonlyMap<unknown, unknown>, k: bigint, hi: bigint): ReadonlyMap<unknown, unknown> {
  if ((k >= hi)) {
    return m;
  } else {
    return xavA64CspFmDel((m.has(k) ? mapDel(m, k) : m), al_wrap((k + 1n)), hi);
  }
}

/**
 * State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
 * and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
 */
// local
function xavA64CspStepStore(st: readonly unknown[], ins: readonly unknown[], j: bigint, o: bigint, cx: readonly unknown[]): readonly unknown[] {
  const sp = xavA64CspStoreSpan(ins);
  const lo = al_wrap((o + head(tail(sp))));
  const hi = al_wrap((o + tail(tail(sp))));
  const op = head(ins);
  const fr = cons(sym("i"), al_wrap((al_wrap((j * 64n)) + 62n)));
  const ws = (() => {
    switch (op) {
      case sym("stur-x"):
      case sym("str-x"):
      {
        return [cons(lo, xavA64CspGtok(st, xavI1(ins), null))];
      }
      case sym("stur-d"):
      case sym("str-d"):
      {
        return [cons(lo, al_at(st, al_wrap((32n + xavI1(ins)))))];
      }
      case sym("stp-off"):
      {
        return [
          cons(lo, xavA64CspGtok(st, xavI1(ins), null)),
          cons(al_wrap((lo + 8n)), xavA64CspGtok(st, xavI2(ins), null))
        ];
      }
      case sym("stp-d-off"):
      {
        return [
          cons(lo, al_at(st, al_wrap((32n + xavI1(ins))))),
          cons(al_wrap((lo + 8n)), al_at(st, al_wrap((32n + xavI2(ins)))))
        ];
      }
      case sym("stur-q"):
      case sym("str-q"):
      {
        const q = xavA64CspQtok(al_at(st, al_wrap((32n + xavI1(ins)))), fr, al_at(cx, 2n), al_at(cx, 6n));
        return [cons(lo, q), cons(al_wrap((lo + 8n)), q)];
      }
      case sym("stp-q-off"):
      {
        const q1 = xavA64CspQtok(al_at(st, al_wrap((32n + xavI1(ins)))), fr, al_at(cx, 2n), al_at(cx, 6n));
        const q2 = xavA64CspQtok(al_at(st, al_wrap((32n + xavI2(ins)))), fr, al_at(cx, 2n), al_at(cx, 6n));
        return [
          cons(lo, q1),
          cons(al_wrap((lo + 8n)), q1),
          cons(al_wrap((lo + 16n)), q2),
          cons(al_wrap((lo + 24n)), q2)
        ];
      }
      default:
      {
        return xavA64CspFreshWords(lo, hi, fr);
      }
    }
  })();
  return mapPut(st, 64n, xavA64CspFmStore(al_at(st, 64n), lo, hi, ws));
}

/** Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word). */
// local
function xavA64CspFreshWords(lo: bigint, hi: bigint, fr: unknown): readonly unknown[] {
  if ((((al_wrap((0n - lo)) & 7n) === 0n) && (al_wrap((hi - lo)) >= 8n))) {
    return [cons(lo, fr)];
  } else {
    return null;
  }
}

/**
 * State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
 * register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
 * root registers and the GC footprint (`nn` slots) turns stale.
 */
// local
function xavA64CspStepCall(st: readonly unknown[], j: bigint, g: bigint, f: bigint, spP: boolean, vt: unknown, nn: bigint, raw: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  const s1 = xavA64CspClobRange(st, 0n, 19n, g, j);
  const s2a = mapPut(xavA64CspClobRange(xavA64CspClobRange(s1, 32n, 40n, al_wrap((32n + f)), j), 48n, 64n, 0n, j), 30n, sym("clob"));
  const td = ((al_truthy(spP) && mapp(vt)) ? sym("stale") : sym("clob"));
  const s2 = mapPut(s2a, 64n, mapPut(al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    return mapPut(m, k, ((k >= 1000000n) ? td : t1));
  }), new Map(), al_at(s2a, 64n)), 1000000n, td));
  if ((al_truthy(spP) && mapp(vt))) {
    return xavA64CspStale(s2, vt, nn, raw);
  } else {
    return s2;
  }
}

/**
 * `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
 * token per result register).
 */
// local
function xavA64CspClobRange(st: readonly unknown[], r: bigint, e: bigint, keep: bigint, j: bigint): readonly unknown[] {
  if ((r >= e)) {
    return st;
  } else {
    return xavA64CspClobRange(mapPut(st, r, ((r < keep) ? cons(sym("i"), al_wrap((al_wrap((j * 64n)) + r))) : sym("clob"))), al_wrap((r + 1n)), e, keep, j);
  }
}

/**
 * True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
 * class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
 * which all its names share, stay a raw word).
 */
// local
function xavA64CspValTokP(x: unknown, vt: ReadonlyMap<unknown, unknown>, raw: ReadonlyMap<unknown, unknown>): boolean {
  return (
    (!(pairp(x) && al_eq(head(x), sym("f0"))))
      ? (
        al_truthy(xavListFold(
          ((acc: boolean, nm: any): boolean => {
            return (al_truthy(acc) ? acc : al_equal(al_map_get_or(vt, nm, "val"), "val"));
          }),
          null,
          xavA64CspTnames(x)
        ))
          ? al_bool((!(al_truthy(xavListFold(
            ((acc: boolean, nm: any): boolean => {
              return (al_truthy(acc) ? acc : al_bool(raw.has(nm)));
            }),
            null,
            xavA64CspTnames(x)
          )))))
          : null
      )
      : null
  );
}

/**
 * Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
 * `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
 * updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
 */
// local
function xavA64CspStale(st: readonly unknown[], vt: ReadonlyMap<unknown, unknown>, nn: bigint, raw: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  const s1 = xavA64CspStaleRegs(st, vt, 23n, 26n, raw);
  const s2 = xavA64CspStaleDpRegs(xavA64CspStaleRegs(s1, vt, 32n, 64n, raw), 19n, 23n);
  return mapPut(s2, 64n, al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    return mapPut(m, k, (
      (al_truthy(xavA64CspStaleTokP(t1, vt, raw)) &&
        (!(al_truthy(xavA64CspInFpP(k, nn)))) &&
        (k < 1000000n))
        ? sym("stale")
        : t1
    ));
  }), new Map(), al_at(s2, 64n)));
}

/** `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale. */
// local
function xavA64CspStaleRegs(st: readonly unknown[], vt: ReadonlyMap<unknown, unknown>, r: bigint, e: bigint, raw: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if ((r >= e)) {
    return st;
  } else if (al_truthy(xavA64CspStaleTokP(al_at(st, r), vt, raw))) {
    return xavA64CspStaleRegs(mapPut(st, r, sym("stale")), vt, al_wrap((r + 1n)), e, raw);
  } else {
    return xavA64CspStaleRegs(st, vt, al_wrap((r + 1n)), e, raw);
  }
}

/**
 * State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
 * ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
 * xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
 */
// local
function xavA64CspStepRaw(st: readonly unknown[], ins: readonly unknown[], j: bigint, cx: readonly unknown[]): readonly unknown[] {
  const op = head(ins);
  const d = xavI1(ins);
  const fr = cons(sym("i"), al_wrap((al_wrap((j * 64n)) + 63n)));
  switch (op) {
    case sym("lbl"):
    {
      if ((al_at(cx, 2n) === null)) {
        return st;
      } else {
        return mapPut(mapPut(st, 16n, sym("clob")), 17n, sym("clob"));
      }
    }
    case sym("mov-rr"):
    {
      if ((al_equal(d, 29n) && al_equal(xavI2(ins), 31n))) {
        return mapPut(mapPut(st, 29n, cons(sym("f"), 0n)), 31n, cons(sym("f"), 0n));
      } else if (al_equal(d, 31n)) {
        return mapPut(st, 31n, xavA64CspGtok(st, xavI2(ins), true));
      } else {
        return xavA64CspGset(st, d, xavA64CspGtok(st, xavI2(ins), true));
      }
    }
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    {
      const k = (
        al_truthy(member(op, [sym("add-i12"), sym("sub-i12")]))
          ? al_wrap((xavI3(ins) * 4096n))
          : xavI3(ins)
      );
      const src = xavA64CspGtok(st, xavI2(ins), true);
      const x0 = xavA64CspTadd(src, (al_truthy(member(op, [sym("sub-i"), sym("sub-i12"), sym("subs-i")])) ? al_wrap((0n - k)) : k), fr);
      const x = ((al_equal(x0, fr) && ((k & 7n) === 0n) && al_truthy(xavA64CspTag0P(src, al_at(cx, 6n)))) ? sym("tag0") : ((al_equal(x0, fr) && al_truthy(xavA64CspPtrSrcP(src, al_at(cx, 2n), al_at(cx, 6n)))) ? cons(sym("dp"), tail(fr)) : x0));
      if (al_equal(d, 31n)) {
        return mapPut(st, 31n, x);
      } else {
        return xavA64CspGset(st, d, x);
      }
    }
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    {
      const a = xavA64CspGtok(st, xavI2(ins), null);
      const b = xavA64CspGtok(st, xavI3(ins), null);
      const x0 = xavA64CspTaddR(a, b, member(op, [sym("sub-r"), sym("subs-r")]), fr, al_at(cx, 6n));
      const x = (
        (al_equal(x0, fr) &&
          (al_truthy(xavA64CspPtrSrcP(a, al_at(cx, 2n), al_at(cx, 6n))) ||
            al_truthy(xavA64CspPtrSrcP(b, al_at(cx, 2n), al_at(cx, 6n)))))
          ? cons(sym("dp"), tail(fr))
          : x0
      );
      return xavA64CspGset(st, d, x);
    }
    case sym("mul"):
    {
      const a = xavA64CspGtok(st, xavI2(ins), null);
      const b = xavA64CspGtok(st, xavI3(ins), null);
      if (((!al_truthy(xavA64CspFrameTokP(a))) &&
        (!al_truthy(xavA64CspFrameTokP(b))) &&
        (!al_truthy(xavA64CspTcTokP(a))) &&
        (!al_truthy(xavA64CspTcTokP(b))) &&
        (!(al_truthy(xavA64CspPtrSrcP(a, al_at(cx, 2n), al_at(cx, 6n))))) &&
        (!(al_truthy(xavA64CspPtrSrcP(b, al_at(cx, 2n), al_at(cx, 6n))))) &&
        (al_truthy(xavA64CspTag0P(a, al_at(cx, 6n))) || al_truthy(xavA64CspTag0P(b, al_at(cx, 6n)))))) {
        return xavA64CspGset(st, d, sym("tag0"));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("adr-ldr-x"):
    {
      const sym_2 = xavI2(ins);
      if (al_equal(sym_2, "rt_val_t")) {
        return xavA64CspGset(st, d, cons(sym("k"), 15n));
      } else if ((stringp(sym_2) &&
        (al_equal(sym_2, "rt_val_empty_str") ||
          al_truthy(xavStrStartsWithP(sym_2, "xsym_")) ||
          al_truthy(xavStrStartsWithP(sym_2, "xq_")) ||
          al_truthy(xavStrStartsWithP(sym_2, "xbig_"))))) {
        return xavA64CspGset(st, d, sym("gcok"));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("adr-lbl-add"):
    {
      const sym_2 = xavI2(ins);
      if ((stringp(sym_2) && al_truthy(xavStrStartsWithP(sym_2, "xstr_")) && al_equal(xavI3(ins), 2n))) {
        return xavA64CspGset(st, d, sym("gcok"));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("movz"):
    {
      return xavA64CspGset(st, d, cons(sym("k"), al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n)))));
    }
    case sym("movn"):
    {
      return xavA64CspGset(st, d, cons(sym("k"), al_wrap((-1n - al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n)))))));
    }
    case sym("ubfm"):
    {
      const c = xavA64CspGtok(st, xavI2(ins), null);
      if (((!al_truthy(xavA64CspFrameTokP(c))) &&
        (!al_truthy(xavA64CspTcTokP(c))) &&
        (!(al_truthy(xavA64CspPtrSrcP(c, al_at(cx, 2n), al_at(cx, 6n))))) &&
        al_truthy(fixnump(xavI3(ins))) &&
        al_truthy(fixnump(xavI4(ins))) &&
        (xavI3(ins) === al_wrap((xavI4(ins) + 1n))) &&
        (xavI4(ins) <= 60n))) {
        return xavA64CspGset(st, d, sym("tag0"));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("csel"):
    {
      return xavA64CspGset(st, d, xavA64CspCselTok(
        xavA64CspGtok(st, xavI2(ins), null),
        xavA64CspGtok(st, xavI3(ins), null),
        al_at(cx, 6n)
      ));
    }
    case sym("csneg"):
    {
      const a = xavA64CspGtok(st, xavI2(ins), null);
      const b = xavA64CspGtok(st, xavI3(ins), null);
      if (((!al_truthy(xavA64CspFrameTokP(b))) &&
        (!al_truthy(xavA64CspTcTokP(b))) &&
        (!(al_truthy(xavA64CspPtrSrcP(b, al_at(cx, 2n), al_at(cx, 6n))))) &&
        al_truthy(xavA64CspTag0P(b, al_at(cx, 6n))))) {
        return xavA64CspGset(st, d, xavA64CspCselTok(a, sym("tag0"), al_at(cx, 6n)));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("orr-r-lsl"):
    case sym("add-r-lsl"):
    case sym("sub-r-lsl"):
    case sym("eor-r-lsl"):
    case sym("and-r-lsl"):
    {
      const a = xavA64CspGtok(st, xavI2(ins), null);
      const b = xavA64CspGtok(st, xavI3(ins), null);
      const sh = xavI4(ins);
      if (((!al_truthy(xavA64CspFrameTokP(a))) &&
        (!al_truthy(xavA64CspFrameTokP(b))) &&
        (!al_truthy(xavA64CspTcTokP(a))) &&
        (!al_truthy(xavA64CspTcTokP(b))) &&
        (!(al_truthy(xavA64CspPtrSrcP(a, al_at(cx, 2n), al_at(cx, 6n))))) &&
        (!(al_truthy(xavA64CspPtrSrcP(b, al_at(cx, 2n), al_at(cx, 6n))))) &&
        al_truthy(fixnump(sh)) &&
        (sh >= 0n) &&
        (sh < 64n))) {
        if (((al_eq(op, sym("add-r-lsl")) || al_eq(op, sym("sub-r-lsl"))) &&
          pairp(a) &&
          al_eq(head(a), sym("k")) &&
          pairp(b) &&
          al_eq(head(b), sym("k")) &&
          (sh < 60n))) {
          return xavA64CspGset(st, d, cons(
            sym("k"),
            (
              al_eq(op, sym("add-r-lsl"))
                ? al_wrap((tail(a) + al_wrap((tail(b) << (sh & 63n)))))
                : al_wrap((tail(a) - al_wrap((tail(b) << (sh & 63n)))))
            )
          ));
        } else if ((((sh >= 3n) || al_truthy(xavA64CspTag0P(b, al_at(cx, 6n)))) &&
          (al_eq(op, sym("and-r-lsl")) || al_truthy(xavA64CspTag0P(a, al_at(cx, 6n)))))) {
          return xavA64CspGset(st, d, sym("tag0"));
        } else {
          return xavA64CspStepMem(st, ins, j, cx);
        }
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("and-bm"):
    case sym("orr-bm"):
    case sym("eor-bm"):
    {
      const c = xavA64CspGtok(st, xavI2(ins), null);
      if ((al_eq(op, sym("and-bm")) &&
        (!al_truthy(xavA64CspFrameTokP(c))) &&
        (!al_truthy(xavA64CspTcTokP(c))) &&
        (!(al_truthy(xavA64CspPtrSrcP(c, al_at(cx, 2n), al_at(cx, 6n))))) &&
        al_truthy(fixnump(xavI3(ins))) &&
        al_truthy(fixnump(xavI4(ins))) &&
        (xavI3(ins) > 0n) &&
        (xavI3(ins) <= 61n) &&
        (xavI4(ins) < xavI3(ins)))) {
        return xavA64CspGset(st, d, sym("tag0"));
      } else if ((pairp(c) &&
        al_eq(head(c), sym("k")) &&
        al_equal(xavI3(ins), 0n) &&
        al_truthy(fixnump(xavI4(ins))) &&
        (xavI4(ins) >= 0n) &&
        (xavI4(ins) < 60n))) {
        const m = al_wrap((al_wrap((1n << (al_wrap((xavI4(ins) + 1n)) & 63n))) - 1n));
        return xavA64CspGset(st, d, cons(
          sym("k"),
          (() => {
            switch (op) {
              case sym("and-bm"):
              {
                return (tail(c) & m);
              }
              case sym("orr-bm"):
              {
                return ((tail(c) & al_wrap((-1n - m))) | m);
              }
              default:
              {
                return (tail(c) ^ m);
              }
            }
          })()
        ));
      } else {
        return xavA64CspStepMem(st, ins, j, cx);
      }
    }
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("and-r"):
    case sym("madd"):
    case sym("msub"):
    case sym("neg-r"):
    case sym("lslv"):
    {
      const s1 = xavA64CspStepTag0(st, ins, d, al_at(cx, 2n), al_at(cx, 6n));
      if ((s1 === null)) {
        return xavA64CspStepMem(st, ins, j, cx);
      } else {
        return s1;
      }
    }
    case sym("movk"):
    {
      const c = xavA64CspGtok(st, d, null);
      return xavA64CspGset(st, d, ((pairp(c) && al_eq(head(c), sym("k"))) ? cons(
        sym("k"),
        (al_wrap((tail(c) - (tail(c) & al_wrap((65535n << (al_wrap((16n * xavI3(ins))) & 63n)))))) | al_wrap((xavI2(ins) << (al_wrap((16n * xavI3(ins))) & 63n))))
      ) : (al_truthy(xavA64CspFrameTokP(c)) ? sym("fpu") : (al_truthy(xavA64CspTcTokP(c)) ? sym("tcu") : (al_truthy(xavA64CspPtrSrcP(c, al_at(cx, 2n), al_at(cx, 6n))) ? cons(sym("dp"), tail(fr)) : fr)))));
    }
    case sym("fmov-dd"):
    {
      return mapPut(st, al_wrap((32n + d)), al_at(st, al_wrap((32n + xavI2(ins)))));
    }
    case sym("fmov-xd"):
    {
      return xavA64CspGset(st, d, al_at(st, al_wrap((32n + xavI2(ins)))));
    }
    case sym("fmov-dx"):
    {
      return mapPut(st, al_wrap((32n + d)), xavA64CspGtok(st, xavI2(ins), null));
    }
    case sym("v-dup-gpr"):
    {
      return mapPut(st, al_wrap((32n + xavI2(ins))), (() => {
        const c = xavA64CspGtok(st, xavI3(ins), null);
        if ((pairp(c) && al_eq(head(c), sym("k")))) {
          return c;
        } else if (al_truthy(xavA64CspFrameTokP(c))) {
          return sym("fpu");
        } else if (al_truthy(xavA64CspTcTokP(c))) {
          return sym("tcu");
        } else if (al_truthy(xavA64CspPtrSrcP(c, al_at(cx, 2n), al_at(cx, 6n)))) {
          return cons(sym("dp"), tail(fr));
        } else {
          return fr;
        }
      })());
    }
    case sym("bl"):
    case sym("blr"):
    {
      const ci = al_map_get_or(al_at(cx, 1n), j, [8n, 8n, true]);
      const s3 = xavA64CspStepCall(st, j, nth(0n, ci), nth(1n, ci), nth(2n, ci), al_at(cx, 2n), al_at(cx, 3n), al_map_get_or(al_at(cx, 5n), j, new Map()));
      if ((al_eq(op, sym("bl")) && al_truthy(xavA64CspRtValRetP(xavI1(ins))))) {
        return mapPut(s3, 0n, sym("gcok"));
      } else {
        return s3;
      }
    }
    case sym("stp-pre"):
    {
      return xavA64CspStepStpPre(st, ins);
    }
    case sym("ldp-post"):
    {
      return xavA64CspStepLdpPost(st, ins, j, cx);
    }
    case sym("add-ext"):
    case sym("sub-ext"):
    {
      if (al_equal(d, 31n)) {
        return mapPut(st, 31n, xavA64CspTaddR(xavA64CspGtok(st, xavI2(ins), true), xavA64CspGtok(st, xavI3(ins), null), al_eq(op, sym("sub-ext")), sym("unk"), al_at(cx, 6n)));
      } else {
        const src = xavA64GprValReadMask(ins);
        return xavA64CspWriteFresh(st, xavA64GprWriteMask(ins), 0n, j, src, xavA64CspMaskPtrP(st, src, 0n, al_at(cx, 2n), al_at(cx, 6n)));
      }
    }
    default:
    {
      return xavA64CspStepMem(st, ins, j, cx);
    }
  }
}

/**
 * State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
 * into the slot (the anchor of an identity-class root first drops the name from every older copy).
 * An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
 * that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
 * register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
 * claim is dropped (conservative: the claimed value is then just not held there).
 */
// local
function xavA64CspStep(st: readonly unknown[], ins: readonly unknown[], j: bigint, cx: readonly unknown[]): readonly unknown[] {
  const s0 = xavA64CspStepRaw(st, ins, j, cx);
  const nm = al_map_get_or(al_at(cx, 4n), j, null);
  const s1 = (
    (nm === null)
      ? s0
      : xavListFold(
        ((s: readonly unknown[], pr: any): readonly unknown[] => {
          return xavA64CspSubstTok(xavA64CspKill(s, tail(tail(pr)), al_at(cx, 6n)), head(pr), tail(pr));
        }),
        s0,
        nm
      )
  );
  return xavListFold(
    ((s: readonly unknown[], d: any): readonly unknown[] => {
      const sl = head(tail(d));
      const src = xavA64CspCopySrc(st, ins, sl);
      const tk = (
        (al_truthy(xavA64CspTag0P(al_at(s0, sl), al_at(cx, 6n))) &&
          pairp(head(d)) &&
          al_truthy(member(head(head(d)), [sym("v"), sym("w")])))
          ? cons(sym("f0"), tail(head(d)))
          : head(d)
      );
      if ((al_truthy(xavA64CspFrameTokP(al_at(s0, sl))) || al_truthy(xavA64CspTcTokP(al_at(s0, sl))))) {
        return s;
      } else if (pairp(xavA64CspTnames(src))) {
        return s;
      } else if ((pairp(src) && al_eq(head(src), sym("i")))) {
        return xavA64CspSubstTok(mapPut(xavA64CspKillIf(s, tail(head(d)), tail(tail(d)), al_at(cx, 6n)), sl, tk), src, tk);
      } else {
        return mapPut(xavA64CspKillIf(s, tail(head(d)), tail(tail(d)), al_at(cx, 6n)), sl, tk);
      }
    }),
    s1,
    al_map_get_or(al_at(cx, 0n), j, null)
  );
}

/**
 * `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
 * instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
 */
// local
function xavA64CspKill(st: readonly unknown[], nm: unknown, gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  const rn = ((x: any): unknown => {
    if (al_truthy(xavA64CspTokHasP(x, nm))) {
      const r = xavA64CspTmk(head(x), xavListFold(
        ((a: readonly unknown[], n: any): readonly unknown[] => {
          if (al_equal(n, nm)) {
            return a;
          } else {
            return cons(n, a);
          }
        }),
        null,
        xavA64CspTnames(x)
      ));
      if ((!(al_eq(r, sym("unk"))))) {
        return r;
      } else if (al_truthy(xavA64CspGcSafeP(x, gcs))) {
        return sym("gcok");
      } else {
        return sym("unk");
      }
    } else {
      return x;
    }
  });
  const s1 = xavA64CspStMapRegs(st, 0n, rn);
  const m0 = al_at(s1, 64n);
  const m1 = al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    const t2 = rn(t1);
    if (al_eq(t2, t1)) {
      return m;
    } else {
      return mapPut(m, k, t2);
    }
  }), m0, m0);
  if (al_eq(m1, m0)) {
    return s1;
  } else {
    return mapPut(s1, 64n, m1);
  }
}

/**
 * `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
 * anchor names the same bits).
 */
// local
function xavA64CspKillIf(st: readonly unknown[], nm: unknown, killP: unknown, gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if (al_truthy(killP)) {
    return xavA64CspKill(st, nm, gcs);
  } else {
    return st;
  }
}

/** `st` with every word holding token `from` set to `to`. */
// local
function xavA64CspSubstTok(st: readonly unknown[], from: unknown, to_2: unknown): readonly unknown[] {
  const rn = ((x: any): unknown => {
    if (al_equal(x, from)) {
      return to_2;
    } else {
      return x;
    }
  });
  const s1 = xavA64CspStMapRegs(st, 0n, rn);
  const m0 = al_at(s1, 64n);
  const m1 = al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    const t2 = rn(t1);
    if (al_eq(t2, t1)) {
      return m;
    } else {
      return mapPut(m, k, t2);
    }
  }), m0, m0);
  if (al_eq(m1, m0)) {
    return s1;
  } else {
    return mapPut(s1, 64n, m1);
  }
}

/**
 * Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
 * load through a frame address (a reload); nil for any other instruction.
 */
// local
function xavA64CspCopySrc(st: readonly unknown[], ins: readonly unknown[], sl: bigint): unknown {
  switch (head(ins)) {
    case sym("mov-rr"):
    {
      return xavA64CspGtok(st, xavI2(ins), true);
    }
    case sym("fmov-xd"):
    case sym("fmov-dd"):
    {
      return al_at(st, al_wrap((32n + xavI2(ins))));
    }
    case sym("fmov-dx"):
    {
      return xavA64CspGtok(st, xavI2(ins), null);
    }
    case sym("ldur-x"):
    case sym("ldr-x"):
    case sym("ldur-d"):
    case sym("ldr-d"):
    {
      const b = xavA64CspGtok(st, xavI2(ins), true);
      if ((pairp(b) && al_eq(head(b), sym("f")) && al_truthy(fixnump(xavI3(ins))))) {
        return al_map_get_or(al_at(st, 64n), al_wrap((tail(b) + head(tail(xavA64CspLoadSpan(ins))))), al_at(st, 65n));
      } else {
        return null;
      }
    }
    case sym("ldp-off"):
    {
      const b = xavA64CspGtok(st, xavI3(ins), true);
      if ((pairp(b) && al_eq(head(b), sym("f")) && al_truthy(fixnump(xavI4(ins))))) {
        const lo = al_wrap((tail(b) + head(tail(xavA64CspLoadSpan(ins)))));
        if (al_equal(sl, xavI1(ins))) {
          return al_map_get_or(al_at(st, 64n), lo, al_at(st, 65n));
        } else if (al_equal(sl, xavI2(ins))) {
          return al_map_get_or(al_at(st, 64n), al_wrap((lo + 8n)), al_at(st, 65n));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
    default:
    {
      return null;
    }
  }
}

/** Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap. */
// local
function xavA64CspLeaders(v: readonly unknown[], i: bigint, n: bigint, prevBr: boolean, acc: readonly unknown[]): readonly unknown[] {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ld = ((i === 0n) ? true : (al_truthy(prevBr) ? prevBr : al_eq(head(al_at(v, i)), sym("lbl"))));
    return xavA64CspLeaders(v, al_wrap((i + 1n)), n, xavA64CspBrP(al_at(v, i)), (al_truthy(ld) ? cons(i, acc) : acc));
  }
}

/**
 * Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
 * (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
 * manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
 * (the labels a block without predecessors may still be entered through).
 */
// local
function xavA64CspCfg(v: readonly unknown[], jl: unknown): readonly unknown[] {
  const n = al_len(v);
  const sv = vec(...(xavA64CspLeaders(v, 0n, n, null, null)));
  const nb = al_len(sv);
  const ev = vec(...(xavA64CspEnds(sv, 1n, nb, n, null)));
  const bo = xavA64CspRangeVec(xavA64CspBlkRanges(sv, ev, al_wrap((nb - 1n)), null), n);
  const lm = xavA64CspLblMap(v, 0n, n, new Map());
  const su = vec(...(xavA64CspSuccList(v, sv, ev, bo, lm, jl, 0n, nb, null)));
  return [
    sv,
    ev,
    bo,
    su,
    vec(...(xavA64CspMapList(xavA64CspPreds(su, 0n, nb, new Map()), al_wrap((nb - 1n)), null, null))),
    xavA64CspAtoms(jl, xavA64CspOpAtoms(v, 0n, n, new Map()))
  ];
}

/** `m` with every atom of the operands of the non-label instructions of v[i, n). */
// local
function xavA64CspOpAtoms(v: readonly unknown[], i: bigint, n: bigint, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((i >= n)) {
    return m;
  } else if (al_eq(head(al_at(v, i)), sym("lbl"))) {
    return xavA64CspOpAtoms(v, al_wrap((i + 1n)), n, m);
  } else {
    return xavA64CspOpAtoms(v, al_wrap((i + 1n)), n, xavA64CspAtoms(tail(al_at(v, i)), m));
  }
}

/** `m` with every string and fixnum atom of the tree `x`. */
// local
function xavA64CspAtoms(x: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((stringp(x) || al_truthy(fixnump(x)))) {
    return mapPut(m, x, true);
  } else if (pairp(x)) {
    return xavA64CspAtoms(tail(x), xavA64CspAtoms(head(x), m));
  } else {
    return m;
  }
}

/** Block end indices (exclusive): the next leader, `n` for the last block. */
// local
function xavA64CspEnds(sv: readonly unknown[], i: bigint, nb: bigint, n: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((i > nb)) {
    return reverse(acc);
  } else {
    return xavA64CspEnds(sv, al_wrap((i + 1n)), nb, n, cons(((i < nb) ? al_at(sv, i) : n), acc));
  }
}

/** Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector). */
// local
function xavA64CspBlkRanges(sv: readonly unknown[], ev: readonly unknown[], b: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((b < 0n)) {
    return acc;
  } else {
    return xavA64CspBlkRanges(sv, ev, al_wrap((b - 1n)), cons([al_at(sv, b), al_at(ev, b), b], acc));
  }
}

/** Successor lists of blocks [b, nb). */
// local
function xavA64CspSuccList(v: readonly unknown[], sv: readonly unknown[], ev: readonly unknown[], bo: readonly unknown[], lm: ReadonlyMap<unknown, unknown>, jl: unknown, b: bigint, nb: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const li = al_at(v, al_wrap((al_at(ev, b) - 1n)));
    const tgt = xavA64CspBrTgt(li);
    const ti = ((tgt === null) ? -1n : al_map_get_or(lm, tgt, -1n));
    const s1 = ((al_truthy(xavA64CspUncondP(li)) || (al_wrap((b + 1n)) >= nb)) ? null : [al_wrap((b + 1n))]);
    const s2 = ((ti >= 0n) ? cons(al_at(bo, ti), s1) : s1);
    const s3 = (
      al_eq(head(li), sym("br"))
        ? xavListFold(
          ((a: readonly unknown[], l: any): readonly unknown[] => {
            if (lm.has(l)) {
              return cons(al_at(bo, (lm.get(l) ?? null)), a);
            } else {
              return a;
            }
          }),
          s2,
          xavA64CspBrTable(v, al_wrap((al_at(ev, b) - 2n)), al_at(sv, b), jl)
        )
        : s2
    );
    return xavA64CspSuccList(v, sv, ev, bo, lm, jl, al_wrap((b + 1n)), nb, cons(s3, acc));
  }
}

/**
 * Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
 * label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
 */
// local
function xavA64CspBrTable(v: readonly unknown[], j: bigint, s: bigint, jl: unknown): readonly unknown[] {
  if ((j < s)) {
    return xavA64CspJtLbls(jl, null);
  } else if ((al_truthy(member(head(al_at(v, j)), [sym("adr-lbl"), sym("adr-lbl-add")])) &&
    stringp(xavI2(al_at(v, j))))) {
    const t1 = xavListFold(
      ((acc: any, tb: any): unknown => {
        if (((acc === null) && pairp(tb) && al_equal(head(tb), xavI2(al_at(v, j))))) {
          return tb;
        } else {
          return acc;
        }
      }),
      null,
      (pairp(jl) ? jl : null)
    );
    if (pairp(t1)) {
      return xavA64CspJtLbls(tail(t1), null);
    } else {
      return xavA64CspJtLbls(jl, null);
    }
  } else {
    return xavA64CspBrTable(v, al_wrap((j - 1n)), s, jl);
  }
}

/** Predecessor lists (a `bid -> list` map) from the successor lists. */
// local
function xavA64CspPreds(su: readonly unknown[], b: bigint, nb: bigint, pm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((b >= nb)) {
    return pm;
  } else {
    return xavA64CspPreds(su, al_wrap((b + 1n)), nb, xavListFold(
      ((p: ReadonlyMap<unknown, unknown>, s: any): ReadonlyMap<unknown, unknown> => {
        return mapPut(p, s, cons(b, al_map_get_or(p, s, null)));
      }),
      pm,
      al_at(su, b)
    ));
  }
}

/** Local labels named by the entry's jump-table manifests (any string inside them). */
// local
function xavA64CspJtLbls(x: unknown, acc: readonly unknown[]): readonly unknown[] {
  if (stringp(x)) {
    return cons(x, acc);
  } else if (pairp(x)) {
    return xavA64CspJtLbls(tail(x), xavA64CspJtLbls(head(x), acc));
  } else {
    return acc;
  }
}

/**
 * Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
 * `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
 * arguments of the owner block's edge to `bid`
 * become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
 * chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
 * edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
 * owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
 * such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
 * registers become the parameters.
 */
// local
function xavA64CspEdgeRen(ax: readonly unknown[], o: unknown, bid: bigint, tw: unknown): readonly unknown[] {
  const af = al_at(ax, 0n);
  if (((o === null) && (bid === 0n))) {
    return [al_at(ax, 1n)];
  } else if ((o === null)) {
    const ch = xavA64CspEdgePath(ax, 0n, bid, 4n);
    if (al_eq(ch, sym("none"))) {
      return null;
    } else {
      return ch;
    }
  } else if ((!(vecp(o) &&
    (!(al_truthy(al_at(o, 3n)))) &&
    al_truthy((() => {
      const ni = al_len(al_at(al_at(al_at(af, 10n), al_at(o, 0n)), 6n));
      return (
        (!(al_at(o, 0n) === bid))
          ? true
          : (
            (al_at(o, 1n) === ni)
              ? true
              : xavA64CspEmptyBetweenP(al_at(ax, 4n), al_at(o, 0n), al_wrap((al_at(o, 1n) + 1n)), al_wrap((ni + 1n)))
          )
      );
    })())))) {
    return null;
  } else {
    const ch = xavA64CspEdgePath(ax, al_at(o, 0n), bid, 4n);
    const es = al_at(al_at(af, 7n), al_at(o, 0n));
    const one = (
      al_eq(ch, sym("none")) &&
      (pairp(es) && (al_bool((tail(es) === null)) && al_bool((!(al_equal(tw, o))))))
    );
    if ((!(al_eq(ch, sym("none"))))) {
      return ch;
    } else if (al_truthy(one)) {
      const c2 = xavA64CspEdgePath(ax, al_at(o, 0n), head(head(es)), 4n);
      if (al_eq(c2, sym("none"))) {
        return null;
      } else {
        return c2;
      }
    } else {
      return xavA64CspPredEdgeRen(ax, al_at(o, 0n), bid);
    }
  }
}

/**
 * Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
 * blocks (breadth first, each block once), or `none`.
 */
// local
function xavA64CspEdgePath(ax: readonly unknown[], x: bigint, bid: bigint, fuel: bigint): unknown {
  return xavA64CspEdgePaths(ax, x, bid);
}

/**
 * Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
 * block to `(parent . edge-args)`, `k` blocks visited).
 */
// local
function xavA64CspEdgeBfs(ax: readonly unknown[], bid: bigint, cur: readonly unknown[], nxt: readonly unknown[], par: ReadonlyMap<unknown, unknown>, k: bigint): unknown {
  if (((cur === null) && (nxt === null))) {
    return sym("none");
  } else if ((cur === null)) {
    return xavA64CspEdgeBfs(ax, bid, reverse(nxt), null, par, k);
  } else if ((k > 256n)) {
    return sym("none");
  } else {
    const af = al_at(ax, 0n);
    const u = head(cur);
    const es = al_at(al_at(af, 7n), u);
    const hit = xavA64CspAlist(bid, es);
    if (pairp(hit)) {
      return xavA64CspEdgeChain(ax, par, u, [xavA64CspEdgesRen(ax, es, bid)]);
    } else {
      const r = xavListFold(
        ((acc: any, e2: any): unknown => {
          if ((head(acc).has(head(e2)) || (!(al_truthy(xavA64CspCodelessP(ax, head(e2), 0n)))))) {
            return acc;
          } else {
            return cons(mapPut(head(acc), head(e2), cons(u, tail(e2))), cons(head(e2), tail(acc)));
          }
        }),
        cons(par, nxt),
        es
      );
      return xavA64CspEdgeBfs(ax, bid, tail(cur), tail(r), head(r), al_wrap((k + 1n)));
    }
  }
}

/**
 * True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
 * branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
 * is the jump a threaded branch skips (no data effect lies on the skipped path).
 */
// local
function xavA64CspCodelessP(ax: readonly unknown[], bid: bigint, i: bigint): boolean {
  const ni = al_len(al_at(al_at(al_at(al_at(ax, 0n), 10n), bid), 6n));
  const h = al_map_get_or(al_at(ax, 4n), xavA64CspPk(bid, i), null);
  if ((i > ni)) {
    return true;
  } else if ((pairp(h) && (!(al_truthy(xavA64CspLblsOnlyP(al_at(ax, 5n), nth(0n, h), nth(1n, h))))))) {
    return null;
  } else {
    return xavA64CspCodelessP(ax, bid, al_wrap((i + 1n)));
  }
}

/** True when v[s, e) holds labels and unconditional `b` branches only. */
// local
function xavA64CspLblsOnlyP(v: readonly unknown[], s: bigint, e: bigint): boolean {
  if ((s >= e)) {
    return true;
  } else if ((!(al_truthy(member(head(al_at(v, s)), [sym("lbl"), sym("b")]))))) {
    return null;
  } else {
    return xavA64CspLblsOnlyP(v, al_wrap((s + 1n)), e);
  }
}

/**
 * Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
 * edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
 * a fresh word there, the branchless select of the two, `(sel . 0)`).
 */
// local
function xavA64CspEdgesRen(ax: readonly unknown[], es: readonly unknown[], bid: bigint): readonly unknown[] {
  const ps = al_at(al_at(al_at(al_at(ax, 0n), 10n), bid), 2n);
  const n = xavA64CspEdgesTo(es, bid, 0n);
  const al = head(xavListFold(
    ((acc: any, e: any): unknown => {
      if ((!(head(e) === bid))) {
        return acc;
      } else if ((!al_truthy(tail(acc)))) {
        return cons(xavA64CspArgRen(tail(e), ps, head(acc), ax, al_bool((n === 1n))), true);
      } else {
        return cons(xavA64CspArgRen(tail(e), ps, head(acc), ax, null), true);
      }
    }),
    cons(null, null),
    es
  ));
  if ((n > 1n)) {
    return xavA64CspAddSelPairs(al);
  } else {
    return al;
  }
}

/** Number of the edges of `es` into block `bid`, plus `k`. */
// local
function xavA64CspEdgesTo(es: readonly unknown[], bid: bigint, k: bigint): bigint {
  if ((es === null)) {
    return k;
  } else if ((head(head(es)) === bid)) {
    return xavA64CspEdgesTo(tail(es), bid, al_wrap((k + 1n)));
  } else {
    return xavA64CspEdgesTo(tail(es), bid, k);
  }
}

/** Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`. */
// local
function xavA64CspEdgeChain(ax: readonly unknown[], par: ReadonlyMap<unknown, unknown>, u: bigint, tail_2: readonly unknown[]): readonly unknown[] {
  const p = al_map_get_or(par, u, cons(-1n, null));
  if ((head(p) < 0n)) {
    return tail_2;
  } else {
    return xavA64CspEdgeChain(ax, par, head(p), cons(xavA64CspEdgesRen(ax, al_at(al_at(al_at(ax, 0n), 7n), head(p)), u), tail_2));
  }
}

/** `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename). */
// local
function xavA64CspRenameChain(st: readonly unknown[], chain: readonly unknown[], gcs: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return xavListFold(
    ((s1: readonly unknown[], pairs: any): readonly unknown[] => {
      return xavA64CspRename(s1, pairs, gcs);
    }),
    st,
    chain
  );
}

/**
 * `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
 * argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
 * records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
 * argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
 * block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
 * GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
 */
// local
function xavA64CspArgRen(as: unknown, ps: readonly unknown[], acc: readonly unknown[], ax: readonly unknown[], uniq: boolean): readonly unknown[] {
  if (((!pairp(as)) || (ps === null))) {
    return acc;
  } else {
    return xavA64CspArgRen(tail(as), tail(ps), (
      symbolp(head(as))
        ? (() => {
          const al = al_at(ax, 3n);
          const fa = xavA64CspRoot(al, al_str(head(as)), 16n);
          const tp = xavA64CspRoot(al, head(head(ps)), 16n);
          const sl = al_map_get_or(al_at(ax, 6n), head(head(ps)), -1n);
          const kw = al_map_get_or(al_at(ax, 9n), fa, null);
          const acc0 = (al_truthy(fixnump(kw)) ? cons(cons(cons(sym("k"), kw), cons(sym("w"), tp)), acc) : acc);
          if (((!(sl === -1n)) && (al_at(ax, 8n)).has(tp))) {
            const a1 = cons(
              cons(sl, cons(cons(sym("c"), al_at(ax, 8n)), cons(sym("w"), tp))),
              cons(
                cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
                cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
              )
            );
            if (al_truthy(uniq)) {
              return cons(
                cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
              );
            } else {
              return a1;
            }
          } else if ((!(sl === -1n))) {
            const a1 = cons(
              cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
              cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
            );
            if (al_truthy(uniq)) {
              return cons(
                cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
              );
            } else {
              return a1;
            }
          } else {
            return cons(
              cons(cons(sym("v"), fa), cons(sym("v"), tp)),
              cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), acc0)
            );
          }
        })()
        : acc
    ), ax, uniq);
  }
}

/**
 * Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
 * `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
 */
// local
function xavA64CspParamRen(ps: readonly unknown[], g: bigint, f: bigint, acc: readonly unknown[], eqv: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if ((ps === null)) {
    return acc;
  } else {
    const ty = tail(head(ps));
    const fpP = member(ty, ["f64", "f32"]);
    const vecP = al_equal(ty, "vec");
    const slot = (al_truthy(vecP) ? -1n : (al_truthy(fpP) ? ((f < 8n) ? al_wrap((32n + f)) : ((f < 16n) ? al_wrap((40n + f)) : -1n)) : ((g < 8n) ? g : -1n)));
    return xavA64CspParamRen(tail(ps), ((al_truthy(fpP) || al_truthy(vecP)) ? g : al_wrap((g + 1n))), ((al_truthy(fpP) || al_truthy(vecP)) ? al_wrap((f + 1n)) : f), (
      (slot >= 0n)
        ? cons(cons(cons(sym("e"), slot), cons(sym("v"), xavA64CspRoot(eqv, head(head(ps)), 16n))), acc)
        : acc
    ), eqv);
  }
}

/**
 * Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
 * travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
 * stack at `[x29 + 16 + 8*(f - 16)]`.
 */
// local
function xavA64CspParamTc(ps: readonly unknown[], g: bigint, f: bigint, e: bigint, acc: readonly unknown[], eqv: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  if ((ps === null)) {
    return acc;
  } else {
    const ty = tail(head(ps));
    const fpP = member(ty, ["f64", "f32"]);
    const vecP = al_equal(ty, "vec");
    const fpv = (al_truthy(fpP) ? fpP : vecP);
    const overTc = (al_truthy(fpP) ? null : (al_truthy(vecP) ? al_bool((f >= 8n)) : al_bool((g >= 8n))));
    const tk = cons(sym("v"), xavA64CspRoot(eqv, head(head(ps)), 16n));
    const acc1 = ((al_truthy(fpP) && (f >= 16n)) ? cons(cons(al_wrap((16n + al_wrap((8n * al_wrap((f - 16n)))))), tk), acc) : ((al_truthy(overTc) && (!al_truthy(vecP))) ? cons(cons(xavA64CspTcKey(al_wrap((512n + al_wrap((8n * e))))), tk), acc) : acc));
    return xavA64CspParamTc(tail(ps), (al_truthy(fpv) ? g : al_wrap((g + 1n))), (al_truthy(fpv) ? al_wrap((f + 1n)) : f), (al_truthy(overTc) ? al_wrap((e + (al_truthy(vecP) ? 2n : 1n))) : e), acc1, eqv);
  }
}

/**
 * The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
 * while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
 */
// local
function xavA64CspTcWords(fm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, t1: any): ReadonlyMap<unknown, unknown> => {
    if (((k >= 1000000n) || (k >= 16n))) {
      return mapPut(m, k, t1);
    } else {
      return m;
    }
  }), new Map(), fm);
}

/**
 * Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
 * clobbers them), or -1.
 */
// local
function xavA64CspTcKey(off: bigint): bigint {
  if (((off >= 512n) && (off < 8704n) && ((off & 7n) === 0n))) {
    return al_wrap((1000000n + off));
  } else {
    return -1n;
  }
}

/**
 * In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
 * that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
 * loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
 * so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
 */
// local
function xavA64CspInState(b: bigint, cfg: readonly unknown[], outs: ReadonlyMap<unknown, unknown>, ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, v: readonly unknown[]): unknown {
  const s = al_at(al_at(cfg, 0n), b);
  const e = al_at(al_at(cfg, 1n), b);
  const ov = al_at(ax, 2n);
  const tw = al_at(ov, s);
  const bid = (bstart.has(s) ? (bstart.get(s) ?? null) : (((e === al_wrap((s + 1n))) && al_eq(head(al_at(v, s)), sym("lbl")) && bstart.has(e)) ? (bstart.get(e) ?? null) : (vecp(tw) ? al_at(tw, 0n) : -1n)));
  return xavListFold(
    ((acc: any, p: any): unknown => {
      const o = al_map_get_or(outs, p, null);
      if ((o === null)) {
        return acc;
      } else {
        const o1 = xavA64CspEdgeRefine(o, v, cfg, p, b, ax, bid);
        const ps = al_at(al_at(cfg, 0n), p);
        const pe = al_at(al_at(cfg, 1n), p);
        const dupLbl = (
          al_bool(bstart.has(s)) &&
          (
            al_bool((!bstart.has(ps))) &&
            (
              al_bool((pe === s)) &&
              (al_bool((pe === al_wrap((ps + 1n)))) && al_eq(head(al_at(v, ps)), sym("lbl")))
            )
          )
        );
        const ch = (
          ((bid >= 0n) && (!al_truthy(dupLbl)))
            ? xavA64CspEdgeRen(ax, xavA64CspEdgeOwner(cfg, ov, p, 4n), bid, tw)
            : null
        );
        const r0 = (
          pairp(ch)
            ? xavA64CspBadSelClob(o1, xavA64CspRenameChain(o1, ch, al_at(ax, 8n)), v, cfg, p, ch, al_at(ax, 8n))
            : o1
        );
        const r = ((bid >= 0n) ? xavA64CspEdgeMovSync(r0, v, cfg, p) : r0);
        if ((acc === null)) {
          return r;
        } else {
          return xavA64CspStJoin(acc, r, al_at(ax, 8n));
        }
      }
    }),
    (
      (b === 0n)
        ? (() => {
          const s0 = xavA64CspRename(xavA64CspStEntry(), al_at(ax, 1n), al_at(ax, 8n));
          return mapPut(s0, 64n, xavListFold(
            ((m: ReadonlyMap<unknown, unknown>, kt: any): ReadonlyMap<unknown, unknown> => {
              return mapPut(m, head(kt), tail(kt));
            }),
            al_at(s0, 64n),
            al_at(ax, 7n)
          ));
        })()
        : null
    ),
    al_at(al_at(cfg, 4n), b)
  );
}

/**
 * AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
 * code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
 * most), else nil (the prologue).
 */
// local
function xavA64CspEdgeOwner(cfg: readonly unknown[], ov: readonly unknown[], p: bigint, k: bigint): unknown {
  const o = xavA64CspLastOwner(ov, al_wrap((al_at(al_at(cfg, 1n), p) - 1n)), al_at(al_at(cfg, 0n), p));
  const ps = al_at(al_at(cfg, 4n), p);
  if (vecp(o)) {
    return o;
  } else if (((k > 0n) && pairp(ps) && (tail(ps) === null))) {
    return xavA64CspEdgeOwner(cfg, ov, head(ps), al_wrap((k - 1n)));
  } else {
    return null;
  }
}

/** The owner of the last instruction of ov[s, j] with an AIR owner, or nil. */
// local
function xavA64CspLastOwner(ov: readonly unknown[], j: bigint, s: bigint): unknown {
  if ((j < s)) {
    return null;
  } else if (vecp(al_at(ov, j))) {
    return al_at(ov, j);
  } else {
    return xavA64CspLastOwner(ov, al_wrap((j - 1n)), s);
  }
}

/** Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`. */
// local
function xavA64CspMidRen(st: readonly unknown[], v: readonly unknown[], j: bigint, bid: bigint, ax: readonly unknown[]): readonly unknown[] {
  const ch = xavA64CspEdgeRen(ax, al_at(al_at(ax, 2n), al_wrap((j - 1n))), bid, al_at(al_at(ax, 2n), j));
  if (pairp(ch)) {
    return xavA64CspBadSelClobIns(
      st,
      xavA64CspRenameChain(st, ch, al_at(ax, 8n)),
      al_at(v, al_wrap((j - 1n))),
      ch,
      al_at(ax, 8n)
    );
  } else {
    return st;
  }
}

/**
 * Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
 * `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
 */
// local
function xavA64CspRunBlk(v: readonly unknown[], j: bigint, e: bigint, st: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, s: bigint): readonly unknown[] {
  if ((j >= e)) {
    return st;
  } else {
    const bid = ((j > s) ? al_map_get_or(bstart, j, -1n) : -1n);
    const ins = al_at(v, j);
    if (((bid >= 0n) && al_eq(head(ins), sym("csneg")))) {
      const st1 = xavA64CspStep(st, ins, j, cx);
      const ch = xavA64CspEdgeRen(ax, al_at(al_at(ax, 2n), al_wrap((j - 1n))), bid, al_at(al_at(ax, 2n), j));
      const st2 = xavA64CspRenameChain(st1, ch, al_at(ax, 8n));
      const st3 = (
        pairp(ch)
          ? xavA64CspBadSelClobIns(st1, st2, al_at(v, al_wrap((j - 1n))), ch, al_at(ax, 8n))
          : st2
      );
      return xavA64CspRunBlk(v, al_wrap((j + 1n)), e, st3, cx, ax, bstart, s);
    } else {
      const st1 = ((bid >= 0n) ? xavA64CspMidRen(st, v, j, bid, ax) : st);
      return xavA64CspRunBlk(v, al_wrap((j + 1n)), e, xavA64CspStep(st1, ins, j, cx), cx, ax, bstart, s);
    }
  }
}

/**
 * Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
 * of a monotone run.
 */
// local
function xavA64CspFixSweeps(): bigint {
  return 4096n;
}

/**
 * Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
 * `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
 * the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
 * (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
 */
// local
function xavA64CspFix(v: readonly unknown[], cfg: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, wl: readonly unknown[], ins: ReadonlyMap<unknown, unknown>, outs: ReadonlyMap<unknown, unknown>, fuel: bigint): unknown {
  const nb = al_len(al_at(cfg, 0n));
  return xavA64CspFixRun(v, cfg, cx, ax, bstart, xavA64CspSetOf(wl), 0n, ins, outs, fuel, nb, 0n);
}

/** Set of the elements of `xs`. */
// local
function xavA64CspSetOf(xs: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, x: any): ReadonlyMap<unknown, unknown> => {
      return mapPut(m, x, true);
    }),
    new Map(),
    xs
  );
}

/** First pending block of `pend` in [b, nb), or -1. */
// local
function xavA64CspNextPend(pend: ReadonlyMap<unknown, unknown>, b: bigint, nb: bigint): bigint {
  if ((b >= nb)) {
    return -1n;
  } else if (pend.has(b)) {
    return b;
  } else {
    return xavA64CspNextPend(pend, al_wrap((b + 1n)), nb);
  }
}

/**
 * Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
 * lack an in-state, `fuel` the sweeps left.
 */
// local
function xavA64CspFixRun(v: readonly unknown[], cfg: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, pend: ReadonlyMap<unknown, unknown>, c: bigint, ins: ReadonlyMap<unknown, unknown>, outs: ReadonlyMap<unknown, unknown>, fuel: bigint, nb: bigint, u0: bigint): unknown {
  const b = ((al_len(pend) === 0n) ? -1n : xavA64CspNextPend(pend, c, nb));
  if ((fuel <= 0n)) {
    return null;
  } else if (((b < 0n) && (al_len(pend) > 0n))) {
    return xavA64CspFixRun(v, cfg, cx, ax, bstart, pend, 0n, ins, outs, al_wrap((fuel - 1n)), nb, u0);
  } else if ((b < 0n)) {
    const u = xavA64CspFirstNull(ins, u0, nb, v, cfg);
    if ((u < 0n)) {
      return [
        vec(...(xavA64CspMapList(ins, al_wrap((nb - 1n)), null, null))),
        vec(...(xavA64CspMapList(outs, al_wrap((nb - 1n)), null, null)))
      ];
    } else {
      return xavA64CspFixRun(v, cfg, cx, ax, bstart, mapPut(new Map(), u, true), u, mapPut(ins, u, xavA64CspStUnknown()), outs, fuel, nb, al_wrap((u + 1n)));
    }
  } else {
    const rest = mapDel(pend, b);
    const in0 = (
      ((b > 0n) && (al_at(al_at(cfg, 4n), b) === null))
        ? al_map_get_or(ins, b, null)
        : xavA64CspInState(b, cfg, outs, ax, bstart, v)
    );
    if ((in0 === null)) {
      return xavA64CspFixRun(v, cfg, cx, ax, bstart, rest, b, ins, outs, fuel, nb, u0);
    } else {
      const o1 = xavA64CspRunBlk(v, al_at(al_at(cfg, 0n), b), al_at(al_at(cfg, 1n), b), in0, cx, ax, bstart, al_at(al_at(cfg, 0n), b));
      const o0 = al_map_get_or(outs, b, null);
      const o = ((o0 === null) ? o1 : xavA64CspStJoin(o0, o1, al_at(ax, 8n)));
      if (((!(o0 === null)) && al_truthy(xavA64CspStEqP(o, o0)))) {
        return xavA64CspFixRun(v, cfg, cx, ax, bstart, rest, b, mapPut(ins, b, in0), outs, fuel, nb, u0);
      } else {
        return xavA64CspFixRun(v, cfg, cx, ax, bstart, xavListFold(
          ((m: ReadonlyMap<unknown, unknown>, s: any): ReadonlyMap<unknown, unknown> => {
            return mapPut(m, s, true);
          }),
          rest,
          al_at(al_at(cfg, 3n), b)
        ), b, mapPut(ins, b, in0), mapPut(outs, b, o), fuel, nb, u0);
      }
    }
  }
}

/**
 * First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
 * jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
 * and is never checked, since it never runs.
 */
// local
function xavA64CspFirstNull(ins: ReadonlyMap<unknown, unknown>, i: bigint, nb: bigint, v: readonly unknown[], cfg: readonly unknown[]): bigint {
  if ((i >= nb)) {
    return -1n;
  } else if (((!ins.has(i)) &&
    (al_at(al_at(cfg, 4n), i) === null) &&
    al_truthy((() => {
      const l0 = al_at(v, al_at(al_at(cfg, 0n), i));
      return (
        al_eq(head(l0), sym("lbl")) &&
        (stringp(xavI1(l0)) && al_bool((al_at(cfg, 5n)).has(xavI1(l0))))
      );
    })()))) {
    return i;
  } else {
    return xavA64CspFirstNull(ins, al_wrap((i + 1n)), nb, v, cfg);
  }
}

/** Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1. */
// local
function xavA64CspLocSlot(s: string): bigint {
  const rg = xavA64CspReg(s);
  if ((rg === null)) {
    return -1n;
  } else if (al_equal(head(rg), "x")) {
    if ((tail(rg) < 31n)) {
      return tail(rg);
    } else {
      return -1n;
    }
  } else {
    return al_wrap((32n + tail(rg)));
  }
}

/** `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil. */
// local
function xavA64CspReg(s: string): unknown {
  if ((al_len(s) < 2n)) {
    return null;
  } else {
    const k = al_sub(s, 0n, 1n);
    const ds = al_sub(s, 1n, al_len(s));
    if (((al_equal(k, "x") || al_equal(k, "d")) &&
      (al_len(ds) <= 2n) &&
      al_truthy(xavA64CspDigitsP(ds, 0n)))) {
      return cons(k, al_int(ds));
    } else {
      return null;
    }
  }
}

/** True when `s` from `i` holds only decimal digits. */
// local
function xavA64CspDigitsP(s: string, i: bigint): boolean {
  if ((i >= al_len(s))) {
    return true;
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xavA64CspDigitsP(s, al_wrap((i + 1n)));
  } else {
    return null;
  }
}

/**
 * Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
 * header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
 * every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
 * address or a clobbered register.
 */
// local
function xavA64CspBodyStoreErr(st: readonly unknown[], ins: readonly unknown[], i: bigint, nn: bigint, fs: unknown, vt: unknown, vr: ReadonlyMap<unknown, unknown>): string | null {
  const op = head(ins);
  if (((head(fs) < 0n) && (tail(fs) > -8n))) {
    return ("@" + al_str(i) + ": store to the count header [x29 - 8] outside the prologue");
  } else if ((!((nn > 0n) && (head(fs) < -8n) && (tail(fs) > al_wrap((-8n * al_wrap((nn + 1n)))))))) {
    return null;
  } else if ((!(al_truthy(xavA64CspXstoreP(op)) && ((al_wrap((0n - head(fs))) & 7n) === 0n)))) {
    return ("@" + al_str(i) + ": " + al_str(op) + " writes a raw, partial or misaligned word into the GC slot footprint");
  } else {
    const bad = xavListFold(
      ((acc: unknown, w: any): unknown => {
        if (((!(acc === null)) || (!(al_truthy(xavA64CspInFpP(head(w), nn)))))) {
          return acc;
        } else {
          return xavA64CspGcWordBad(tail(w), vt, vr);
        }
      }),
      null,
      xavA64CspXstoreWords(st, ins, head(fs))
    );
    if ((bad === null)) {
      return null;
    } else {
      return ("@" + al_str(i) + ": " + al_str(op) + " stores " + bad + " into a GC slot");
    }
  }
}

/** `(off . token)` words an aligned X store `ins` of span start `lo` writes. */
// local
function xavA64CspXstoreWords(st: readonly unknown[], ins: readonly unknown[], lo: bigint): readonly unknown[] {
  if (al_eq(head(ins), sym("stp-off"))) {
    return [
      cons(lo, xavA64CspGtok(st, xavI1(ins), null)),
      cons(al_wrap((lo + 8n)), xavA64CspGtok(st, xavI2(ins), null))
    ];
  } else {
    return [cons(lo, xavA64CspGtok(st, xavI1(ins), null))];
  }
}

/**
 * Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
 * the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
 * whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
 * `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
 * constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
 * clobbered registers are judged.
 */
// local
function xavA64CspGcWordBad(x: unknown, vt: unknown, vr: ReadonlyMap<unknown, unknown>): string | null {
  const ty = (
    (pairp(xavA64CspTnames(x)) && mapp(vt))
      ? al_map_get_or(vt, head(xavA64CspTnames(x)), "?")
      : ""
  );
  if (al_truthy(xavA64CspFrameTokP(x))) {
    return "a frame address";
  } else if (al_eq(x, sym("clob"))) {
    return "a clobbered register";
  } else if ((al_eq(x, sym("gcok")) ||
    al_eq(x, sym("fxk")) ||
    al_eq(x, sym("tag0")) ||
    al_eq(x, sym("eroot")))) {
    return null;
  } else if ((pairp(x) && al_eq(head(x), sym("f0")))) {
    return null;
  } else if ((pairp(x) && al_eq(head(x), sym("e")) && (tail(x) >= 19n) && (tail(x) <= 22n))) {
    return null;
  } else if ((pairp(x) && al_eq(head(x), sym("csel")))) {
    return al_or(xavA64CspGcWordBad(nth(1n, x), vt, vr), () => xavA64CspGcWordBad(nth(2n, x), vt, vr));
  } else if ((pairp(x) && al_eq(head(x), sym("k")))) {
    if (((tail(x) === 7n) || (tail(x) === 15n) || ((tail(x) & 7n) === 0n))) {
      return null;
    } else {
      return ("the raw constant " + al_str(tail(x)));
    }
  } else if ((!mapp(vt))) {
    return null;
  } else if (pairp(xavA64CspTnames(x))) {
    if (al_truthy(xavListFold(
      ((acc: boolean, nm: any): boolean => {
        return (
          al_truthy(acc)
            ? acc
            : al_or(member(al_map_get_or(vt, nm, "?"), ["val", "b1"]), () => al_bool(vr.has(nm)))
        );
      }),
      null,
      xavA64CspTnames(x)
    ))) {
      return null;
    } else {
      return ("the raw " + ty + " value " + head(xavA64CspTnames(x)));
    }
  } else {
    return ("a word of unproven type " + al_str(x));
  }
}

/** True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`. */
// local
function xavA64CspHeldP(st: readonly unknown[], name: string, regs: readonly unknown[], okW: ((a0: bigint) => boolean)): boolean {
  return al_or(
    xavListFold(
      ((acc: boolean, r: any): boolean => {
        return (al_truthy(acc) ? acc : xavA64CspTokHasP(al_at(st, r), name));
      }),
      null,
      regs
    ),
    () => al_map_fold(((acc: boolean, k: bigint, t1: any): boolean => {
      return (al_truthy(acc) ? acc : (al_truthy(xavA64CspTokHasP(t1, name)) ? okW(k) : null));
    }), null, al_at(st, 64n))
  );
}

/** Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones. */
// local
function xavA64CspAllSlots(r: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((r < 0n)) {
    return acc;
  } else {
    return xavA64CspAllSlots(al_wrap((r - 1n)), ((r === 31n) ? acc : cons(r, acc)));
  }
}

/**
 * A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
 * `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
 * register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
 * register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
 * the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
 */
// local
function xavA64CspR1Err(st: readonly unknown[], j: bigint, lc: readonly unknown[], nn: bigint, pl: ReadonlyMap<unknown, unknown>, gcs: ReadonlyMap<unknown, unknown>, fp: ReadonlyMap<unknown, unknown>): string | null {
  return al_or(
    xavListFold(
      ((acc: unknown, nt: any): unknown => {
        const sl = al_map_get_or(pl, head(nt), -1n);
        if ((!(acc === null))) {
          return acc;
        } else if (al_truthy(member(tail(nt), ["ptr", "vec"]))) {
          return ("@" + al_str(j) + ": " + tail(nt) + " value " + head(nt) + " is live across a cold safepoint");
        } else if ((al_equal(tail(nt), "val") &&
          (al_truthy(xavA64CspHeldP(st, head(nt), xavA64CspAllSlots(63n, null), ((k: bigint): boolean => {
              return true;
            }))) ||
            (fp.has(head(nt)) &&
              (sl >= 19n) &&
              (sl <= 22n) &&
              (!(al_truthy(xavA64CspGcSafeP(al_at(st, sl), gcs)))))) &&
          (!(al_truthy(xavA64CspHeldP(st, head(nt), [19n, 20n, 21n, 22n], ((k: bigint): boolean => {
            return xavA64CspInFpP(k, nn);
          }))))))) {
          return ("@" + al_str(j) + ": val " + head(nt) + " live across a cold safepoint is in no root register or GC slot");
        } else {
          return null;
        }
      }),
      null,
      lc
    ),
    () => null
  );
}

/** A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil. */
// local
function xavA64CspAvailErr(st: readonly unknown[], j: bigint, names: readonly unknown[]): string | null {
  return xavListFold(
    ((acc: unknown, nm: any): unknown => {
      if ((!(acc === null))) {
        return acc;
      } else if (al_truthy(xavA64CspHeldP(st, nm, xavA64CspAllSlots(63n, null), ((k: bigint): boolean => {
        return true;
      })))) {
        return null;
      } else {
        return ("@" + al_str(j) + ": AIR value " + nm + " used after a cold safepoint is no longer held anywhere (missing or wrong" + " reload)");
      }
    }),
    null,
    names
  );
}

/**
 * Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
 * register into the frame is caught where its word is used, the GC footprint rejecting it outright).
 */
// local
function xavA64CspStoreSrcMask(ins: readonly unknown[]): bigint {
  const d = xavA64DynIndex(ins);
  if ((al_truthy(fixnump(d)) && (d >= 0n) && (d < 31n))) {
    return xavBit(d);
  } else {
    return 0n;
  }
}

/**
 * Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
 * computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
 * (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
 * register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
 */
// local
function xavA64CspClobReadErr(st: readonly unknown[], ins: readonly unknown[], j: bigint, airP: boolean, v: readonly unknown[]): string | null {
  const ss = xavA64CspStoreSpan(ins);
  const frameP = (
    pairp(ss) &&
    (
      pairp(xavA64CspGtok(st, head(ss), true)) &&
      al_eq(head(xavA64CspGtok(st, head(ss), true)), sym("f"))
    )
  );
  const gm0 = (xavA64CspGprReads(ins) | (al_eq(head(ins), sym("ret")) ? (xavBit(30n) | al_wrap((127n << 19n))) : 0n));
  const gm = (al_truthy(frameP) ? (xavA64CspStoreSrcMask(ins) | ((head(ss) < 31n) ? xavBit(head(ss)) : 0n)) : (((!al_truthy(airP)) && al_truthy(xavA64CspSpPushP(ins))) ? 0n : (al_truthy(xavA64CspFarX16SaveP(v, j)) ? 0n : gm0)));
  const fm = (al_truthy(frameP) ? 0n : xavA64CspFpReads(ins));
  const g = xavA64CspFirstClob(st, gm, 0n, 31n, 0n);
  const f = xavA64CspFirstClob(st, fm, 0n, 32n, 32n);
  if ((g >= 0n)) {
    return ("@" + al_str(j) + ": x" + al_str(g) + " read after a call clobbered it (live across the call or a label)");
  } else if ((f >= 0n)) {
    return ("@" + al_str(j) + ": d" + al_str(f) + " read after a call clobbered it");
  } else if ((xavA64CspFirstStale(st, gm, 0n, 31n, 0n) >= 0n)) {
    return ("@" + al_str(j) + ": x" + al_str(xavA64CspFirstStale(st, gm, 0n, 31n, 0n)) + " read after a safepoint left it stale (a GC word outside the roots)");
  } else if ((xavA64CspFirstStale(st, fm, 0n, 32n, 32n) >= 0n)) {
    return ("@" + al_str(j) + ": d" + al_str(xavA64CspFirstStale(st, fm, 0n, 32n, 32n)) + " read after a safepoint left it stale (a GC word outside the roots)");
  } else {
    return null;
  }
}

/**
 * True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
 * lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
 */
// local
function xavA64CspSpPushP(ins: readonly unknown[]): boolean {
  switch (head(ins)) {
    case sym("stp-pre"):
    case sym("stp-off"):
    {
      return al_equal(xavI3(ins), 31n);
    }
    case sym("str-x"):
    case sym("stur-x"):
    case sym("str-pre"):
    {
      return al_equal(xavI2(ins), 31n);
    }
    default:
    {
      return null;
    }
  }
}

/**
 * First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
 * or -1.
 */
// local
function xavA64CspFirstStale(st: readonly unknown[], m: bigint, r: bigint, lim: bigint, base: bigint): bigint {
  if (((r >= lim) || (m === 0n))) {
    return -1n;
  } else if (((!((m & xavBit(r)) === 0n)) && al_eq(al_at(st, al_wrap((base + r))), sym("stale")))) {
    return r;
  } else {
    return xavA64CspFirstStale(st, m, al_wrap((r + 1n)), lim, base);
  }
}

/** First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1. */
// local
function xavA64CspFirstClob(st: readonly unknown[], m: bigint, r: bigint, lim: bigint, base: bigint): bigint {
  if (((r >= lim) || (m === 0n))) {
    return -1n;
  } else if (((!((m & xavBit(r)) === 0n)) && al_eq(al_at(st, al_wrap((base + r))), sym("clob")))) {
    return r;
  } else {
    return xavA64CspFirstClob(st, m, al_wrap((r + 1n)), lim, base);
  }
}

/**
 * Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
 * nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
 * footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
 * availability watches of the safepoint calls.
 */
// local
function xavA64CspInsErr(st: readonly unknown[], ins: readonly unknown[], j: bigint, k: readonly unknown[]): string | null {
  const nn = al_at(k, 0n);
  const ss = xavA64CspStoreSpan(ins);
  const bt = (pairp(ss) ? xavA64CspGtok(st, head(ss), true) : null);
  const fs = (
    (pairp(bt) && al_eq(head(bt), sym("f")))
      ? cons(al_wrap((tail(bt) + head(tail(ss)))), al_wrap((tail(bt) + tail(tail(ss)))))
      : null
  );
  const ls = (pairp(ss) ? null : xavA64CspLoadSpan(ins));
  const lt = (pairp(ls) ? xavA64CspGtok(st, head(ls), true) : null);
  const lw = ((pairp(lt) && al_eq(head(lt), sym("f"))) ? al_wrap((tail(lt) + head(tail(ls)))) : null);
  const pro = al_at(al_at(k, 1n), j);
  return al_or(
    xavA64CspClobReadErr(st, ins, j, al_bool((!(al_at(k, 3n) === null))), al_at(k, 2n)),
    () => al_or(
      xavA64CspDynAddrErr(st, ins, j),
      () => al_or(
        xavA64CspPpErr(st, ins, j, nn),
        () => al_or(
          ((al_eq(bt, sym("fpu")) && (!(al_truthy(xavA64CspFarX16SaveP(al_at(k, 2n), j))))) ? ("@" + al_str(j) + ": store through an x29-derived register of unknown offset") : ((al_eq(lt, sym("fpu")) && (!(al_truthy(xavA64CspFarX16ReloadP(al_at(k, 2n), j))))) ? ("@" + al_str(j) + ": load through an x29-derived register of unknown offset") : (al_eq(lt, sym("tcu")) ? ("@" + al_str(j) + ": load through a thread-context register of unknown offset") : ((pairp(fs) && (pro >= 0n)) ? xavA64CspProStoreErr(al_at(k, 2n), pro, j, nn, fs) : (pairp(fs) ? xavA64CspBodyStoreErr(st, ins, j, nn, fs, al_at(k, 3n), al_at(k, 5n)) : ((al_truthy(fixnump(lw)) &&
            (lw < 0n) &&
            al_eq(al_map_get_or(al_at(st, 64n), lw, al_at(st, 65n)), sym("undef"))) ? ("@" + al_str(j) + ": load of " + (al_truthy(xavA64CspInFpP(lw, nn)) ? "a GC" : "a raw") + " frame slot [x29 - " + al_str(al_wrap((0n - lw))) + "] that no store on some path to it writes") : null)))))),
          () => xavListFold(
            ((acc: unknown, w: any): unknown => {
              if ((!(acc === null))) {
                return acc;
              } else if (al_eq(head(w), sym("r1"))) {
                return xavA64CspR1Err(st, j, tail(w), nn, al_at(k, 6n), al_at(k, 5n), al_at(k, 7n));
              } else {
                return xavA64CspAvailErr(st, j, tail(w));
              }
            }),
            null,
            al_map_get_or(al_at(k, 4n), j, null)
          )
        )
      )
    )
  );
}

/**
 * Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
 * span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
 */
// local
function xavA64CspCheckBlks(v: readonly unknown[], cfg: readonly unknown[], insV: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, k: readonly unknown[], b: bigint, nb: bigint): string | null {
  if ((b >= nb)) {
    return null;
  } else {
    const st = al_at(insV, b);
    if ((st === null)) {
      return xavA64CspCheckBlks(v, cfg, insV, cx, ax, bstart, k, al_wrap((b + 1n)), nb);
    } else {
      const e = xavA64CspCheckRun(v, al_at(al_at(cfg, 0n), b), al_at(al_at(cfg, 1n), b), st, cx, ax, bstart, k, al_at(al_at(cfg, 0n), b));
      if ((!(e === null))) {
        return e;
      } else {
        return xavA64CspCheckBlks(v, cfg, insV, cx, ax, bstart, k, al_wrap((b + 1n)), nb);
      }
    }
  }
}

/**
 * xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
 * then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
 */
// local
function xavA64CspCheckRun(v: readonly unknown[], j: bigint, e: bigint, st: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, k: readonly unknown[], s: bigint): string | null {
  if ((j >= e)) {
    return null;
  } else {
    const bid = ((j > s) ? al_map_get_or(bstart, j, -1n) : -1n);
    const st1 = ((bid >= 0n) ? xavA64CspMidRen(st, v, j, bid, ax) : st);
    const err = xavA64CspInsErr(st1, al_at(v, j), j, k);
    const st2 = ((err === null) ? xavA64CspStep(st1, al_at(v, j), j, cx) : st1);
    const pw = ((err === null) ? al_map_get_or(al_at(k, 4n), al_wrap((-2n - j)), null) : null);
    const err2 = (
      (pw === null)
        ? null
        : xavListFold(
          ((acc: unknown, w: any): unknown => {
            if ((acc === null)) {
              return xavA64CspAvailErr(st2, j, tail(w));
            } else {
              return acc;
            }
          }),
          null,
          pw
        )
    );
    if ((!(err === null))) {
      return err;
    } else if ((!(err2 === null))) {
      return err2;
    } else {
      return xavA64CspCheckRun(v, al_wrap((j + 1n)), e, st2, cx, ax, bstart, k, s);
    }
  }
}

/**
 * Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
 * for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
 */
// local
function xavA64CspSpans(v: readonly unknown[], j: bigint, n: bigint, xb: unknown, kb: unknown, sa: readonly unknown[], la: readonly unknown[]): readonly unknown[] {
  if ((j >= n)) {
    return [vec(...reverse(sa)), vec(...reverse(la))];
  } else {
    const ins = al_at(v, j);
    const fs = xavA64CspFspan(ins, xb);
    const ls = xavA64CspLoadSpan(ins);
    const lb = (pairp(ls) ? xavA64CspFb(head(ls), xb) : null);
    const lsp = (al_truthy(fixnump(lb)) ? cons(al_wrap((lb + head(tail(ls)))), tail(tail(ls))) : null);
    const lblP = al_eq(head(ins), sym("lbl"));
    return xavA64CspSpans(v, al_wrap((j + 1n)), n, (al_truthy(lblP) ? null : xavA64CspXbStep(ins, xb, kb)), (al_truthy(lblP) ? null : xavA64CspKbStep(ins, kb)), cons((pairp(fs) ? fs : null), sa), cons(lsp, la));
  }
}

/** True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across. */
// local
function xavA64CspMvCutP(ins: readonly unknown[]): boolean {
  const l = (al_eq(head(ins), sym("lbl")) ? xavI1(ins) : xavA64CspBrTgt(ins));
  return (
    stringp(l)
      ? al_or(
        xavStrStartsWithP(l, ".Lmvsng_"),
        () => al_or(xavStrStartsWithP(l, ".Lmvdon_"), () => xavStrStartsWithP(l, ".Lmv8n_"))
      )
      : null
  );
}

/**
 * True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
 * epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
 */
// local
function xavA64CspSiteCutP(ins: readonly unknown[]): boolean {
  return al_or(
    (al_truthy(xavA64CspCutP(ins)) ? al_bool((!al_truthy(xavA64CspMvCutP(ins)))) : null),
    () => al_equal(ins, [sym("ldp-off"), 20n, 19n, 29n, -3n])
  );
}

/** True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`). */
// local
function xavA64CspCsRegP(rg: unknown): boolean {
  return (
    pairp(rg)
      ? (
        al_truthy(fixnump(tail(rg)))
          ? (
            (tail(rg) >= 0n)
              ? (
                al_equal(head(rg), "x")
                  ? al_bool((tail(rg) <= 15n))
                  : (al_bool((tail(rg) <= 31n)) && (al_bool((tail(rg) <= 7n)) || al_bool((tail(rg) >= 16n))))
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
 * span vectors `sp`.
 */
// local
function xavA64CspAccEnts(v: readonly unknown[], sp: readonly unknown[], j: bigint, ldP: boolean): readonly unknown[] {
  const ins = al_at(v, j);
  const op = head(ins);
  const s = (al_truthy(ldP) ? al_at(al_at(sp, 1n), j) : al_at(al_at(sp, 0n), j));
  const lo = (pairp(s) ? head(s) : 0n);
  const raw = ((!pairp(s)) ? null : (al_truthy(member(op, (al_truthy(ldP) ? [sym("ldur-x"), sym("ldr-x")] : [sym("stur-x"), sym("str-x")]))) ? [[cons("x", xavI1(ins)), lo]] : (al_truthy(member(op, (al_truthy(ldP) ? [sym("ldur-d"), sym("ldr-d")] : [sym("stur-d"), sym("str-d")]))) ? [[cons("d", xavI1(ins)), lo]] : (al_eq(op, (al_truthy(ldP) ? sym("ldp-off") : sym("stp-off"))) ? [[cons("x", xavI1(ins)), lo], [cons("x", xavI2(ins)), al_wrap((lo + 8n))]] : (al_eq(op, (al_truthy(ldP) ? sym("ldp-d-off") : sym("stp-d-off"))) ? [[cons("d", xavI1(ins)), lo], [cons("d", xavI2(ins)), al_wrap((lo + 8n))]] : null)))));
  return xavListFold(
    ((acc: readonly unknown[], e: any): readonly unknown[] => {
      if (al_truthy(xavA64CspCsRegP(nth(0n, e)))) {
        return cons(e, acc);
      } else {
        return acc;
      }
    }),
    null,
    raw
  );
}

/** First index of the run containing `k` (just after the previous site cut). */
// local
function xavA64CspRunStart(v: readonly unknown[], k: bigint): bigint {
  if (((k < 0n) || al_truthy(xavA64CspSiteCutP(al_at(v, k))))) {
    return al_wrap((k + 1n));
  } else {
    return xavA64CspRunStart(v, al_wrap((k - 1n)));
  }
}

/** First index at or after `i` ending the site scan (a site cut), or `n`. */
// local
function xavA64CspRunEnd(v: readonly unknown[], i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else if (al_truthy(xavA64CspSiteCutP(al_at(v, i)))) {
    return i;
  } else {
    return xavA64CspRunEnd(v, al_wrap((i + 1n)), n);
  }
}

/** True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`. */
// local
function xavA64CspSpanHitsP(s: unknown, off: bigint, wP: boolean): boolean {
  return (
    pairp(s) &&
    (
      al_bool((head(s) < al_wrap((off + 8n)))) &&
      al_bool(((al_truthy(wP) ? al_wrap((head(s) + tail(s))) : tail(s)) > off))
    )
  );
}

/** Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`). */
// local
function xavA64CspLastStore(sp: readonly unknown[], j: bigint, s: bigint, off: bigint): bigint {
  if ((j < s)) {
    return -1n;
  } else if (al_truthy(xavA64CspSpanHitsP(al_at(al_at(sp, 0n), j), off, null))) {
    return j;
  } else {
    return xavA64CspLastStore(sp, al_wrap((j - 1n)), s, off);
  }
}

/** True when no load in v(i, k) reads the word `off`. */
// local
function xavA64CspNoLoadP(sp: readonly unknown[], i: bigint, k: bigint, off: bigint): boolean {
  if ((i >= k)) {
    return true;
  } else if (al_truthy(xavA64CspSpanHitsP(al_at(al_at(sp, 1n), i), off, true))) {
    return null;
  } else {
    return xavA64CspNoLoadP(sp, al_wrap((i + 1n)), k, off);
  }
}

/** Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1. */
// local
function xavA64CspFirstTouch(v: readonly unknown[], sp: readonly unknown[], j: bigint, n: bigint, off: bigint, anyP: boolean): bigint {
  if (((j >= n) || al_truthy(xavA64CspSiteCutP(al_at(v, j))))) {
    return -1n;
  } else if (((al_truthy(anyP) && al_truthy(xavA64CspSpanHitsP(al_at(al_at(sp, 1n), j), off, true))) ||
    al_truthy(xavA64CspSpanHitsP(al_at(al_at(sp, 0n), j), off, null)))) {
    return j;
  } else {
    return xavA64CspFirstTouch(v, sp, al_wrap((j + 1n)), n, off, anyP);
  }
}

/** Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1. */
// local
function xavA64CspWordSrc(v: readonly unknown[], sp: readonly unknown[], j: bigint, off: bigint): bigint {
  const ins = al_at(v, j);
  const s = al_at(al_at(sp, 0n), j);
  if ((!pairp(s))) {
    return -1n;
  } else if ((al_truthy(member(head(ins), [sym("stur-x"), sym("str-x")])) && (head(s) === off))) {
    return xavI1(ins);
  } else if ((al_eq(head(ins), sym("stp-off")) && (head(s) === off))) {
    return xavI1(ins);
  } else if ((al_eq(head(ins), sym("stp-off")) && (al_wrap((head(s) + 8n)) === off))) {
    return xavI2(ins);
  } else {
    return -1n;
  }
}

/**
 * True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
 * instruction other than a store or a frame address computation that names `r`.
 */
// local
function xavA64CspNilSrcP(v: readonly unknown[], j: bigint, lo: bigint, r: bigint): boolean {
  if ((j <= lo)) {
    return null;
  } else if (al_equal(al_at(v, j), [sym("movz"), r, 7n, 0n])) {
    return true;
  } else if (pairp(xavA64CspStoreSpan(al_at(v, j)))) {
    return xavA64CspNilSrcP(v, al_wrap((j - 1n)), lo, r);
  } else if ((!((xavA64GprWriteMask(al_at(v, j)) & xavBit(r)) === 0n))) {
    return null;
  } else {
    return xavA64CspNilSrcP(v, al_wrap((j - 1n)), lo, r);
  }
}

/**
 * Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
 * the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
 * after the call is the reload of `rg`.
 */
// local
function xavA64CspSaveReload(v: readonly unknown[], sp: readonly unknown[], k: bigint, s: bigint, e: readonly unknown[]): bigint {
  const off = nth(1n, e);
  const si = xavA64CspLastStore(sp, al_wrap((k - 1n)), s, off);
  const ri = (
    ((si >= 0n) &&
      (!(member(e, xavA64CspAccEnts(v, sp, si, null)) === null)) &&
      al_truthy(xavA64CspNoLoadP(sp, al_wrap((si + 1n)), k, off)))
      ? xavA64CspFirstTouch(v, sp, al_wrap((k + 1n)), al_len(v), off, true)
      : -1n
  );
  if (((ri >= 0n) && (!(member(e, xavA64CspAccEnts(v, sp, ri, true)) === null)))) {
    return ri;
  } else {
    return -1n;
  }
}

/**
 * True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
 * call at `k`).
 */
// local
function xavA64CspScrubbedP(v: readonly unknown[], sp: readonly unknown[], ri: bigint, off: bigint, k: bigint): boolean {
  const sc = xavA64CspFirstTouch(v, sp, al_wrap((ri + 1n)), al_len(v), off, null);
  return (
    (sc >= 0n)
      ? (() => {
        const r = xavA64CspWordSrc(v, sp, sc, off);
        return (((r === 16n) || (r === 17n)) ? xavA64CspNilSrcP(v, al_wrap((sc - 1n)), k, r) : null);
      })()
      : null
  );
}

/** Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise. */
// local
function xavA64CspClass(rg: unknown, off: bigint, nn: bigint): string {
  if (al_equal(head(rg), "d")) {
    return "fp";
  } else if (al_truthy(xavA64CspInFpP(off, nn))) {
    return "val";
  } else {
    return "raw";
  }
}

/**
 * `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
 * only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
 */
export function xavA64CspRecognize(v: readonly unknown[], sp: readonly unknown[], k: bigint, nn: bigint): unknown {
  const s = xavA64CspRunStart(v, al_wrap((k - 1n)));
  const ss = xavListFold(
    ((acc: readonly unknown[], j: any): readonly unknown[] => {
      return append(xavA64CspAccEnts(v, sp, j, null), acc);
    }),
    null,
    xavA64CspRange(s, k, null)
  );
  return xavListFold(
    ((acc: unknown, e: any): unknown => {
      const cls = xavA64CspClass(nth(0n, e), nth(1n, e), nn);
      const ent = [nth(0n, e), cls, nth(1n, e)];
      const ri = (al_truthy(member(ent, head(acc))) ? -1n : xavA64CspSaveReload(v, sp, k, s, e));
      if ((ri < 0n)) {
        return acc;
      } else if (((!(al_equal(cls, "val"))) || al_truthy(xavA64CspScrubbedP(v, sp, ri, nth(1n, e), k)))) {
        return cons(cons(ent, head(acc)), tail(acc));
      } else {
        return cons(head(acc), cons(ent, tail(acc)));
      }
    }),
    cons(null, null),
    ss
  );
}

/** Indices [s, e) as a list. */
// local
function xavA64CspRange(s: bigint, e: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((s >= e)) {
    return reverse(acc);
  } else {
    return xavA64CspRange(al_wrap((s + 1n)), e, cons(s, acc));
  }
}

/** True when the entry lists `a` and `b` hold the same members. */
// local
function xavA64CspSetEqP(a: readonly unknown[], b: readonly unknown[]): boolean {
  return (
    (xavListLen(a) === xavListLen(b))
      ? xavListFold(
        ((ok: boolean, x: any): boolean => {
          return (al_truthy(ok) ? al_bool((!(member(x, b) === null))) : null);
        }),
        true,
        a
      )
      : null
  );
}

/** True when `ins` writes plan register `rg`. */
// local
function xavA64CspWritesP(ins: readonly unknown[], rg: unknown): boolean {
  if (al_equal(head(rg), "x")) {
    return al_bool((!((xavA64GprWriteMask(ins) & xavBit(tail(rg))) === 0n)));
  } else {
    return al_or(
      member(head(ins), [sym("bl"), sym("blr")]),
      () => al_bool((!((xavA64FpDestMask(ins) & xavBit(tail(rg))) === 0n)))
    );
  }
}

/**
 * A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
 * included: a result is captured by reading it, never by writing the saved register) is never written, except by the
 * far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
 */
// local
function xavA64CspReloadErr(v: readonly unknown[], j: bigint, ri: bigint, rg: unknown): string | null {
  if ((j >= ri)) {
    return null;
  } else if ((al_equal(head(rg), "x") &&
    al_equal(xavI2(al_at(v, ri)), tail(rg)) &&
    al_truthy(xavA64CspAddrChainP(v, j, ri, tail(rg))))) {
    return null;
  } else if ((al_equal(head(rg), "x") &&
    (tail(rg) >= 1n) &&
    (tail(rg) <= 7n) &&
    al_equal(al_at(v, j), [sym("csel"), tail(rg), tail(rg), 16n, "gt"]) &&
    (j > 0n) &&
    al_eq(head(al_at(v, al_wrap((j - 1n)))), sym("ccmp-i")))) {
    return xavA64CspReloadErr(v, al_wrap((j + 1n)), ri, rg);
  } else if (al_truthy(xavA64CspWritesP(al_at(v, j), rg))) {
    return ("@" + al_str(j) + ": saved " + head(rg) + al_str(tail(rg)) + " written between the call and its reload");
  } else {
    return xavA64CspReloadErr(v, al_wrap((j + 1n)), ri, rg);
  }
}

/**
 * True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
 * subtracts into `r`, the first from x29, the others from `r`.
 */
// local
function xavA64CspAddrChainP(v: readonly unknown[], j: bigint, ri: bigint, r: bigint): boolean {
  if ((j >= ri)) {
    return true;
  } else if (al_truthy((() => {
    const ins = al_at(v, j);
    return (
      al_truthy(member(head(ins), [sym("sub-i"), sym("sub-i12"), sym("add-i"), sym("add-i12")]))
        ? (al_equal(xavI1(ins), r) && (al_equal(xavI2(ins), 29n) || al_equal(xavI2(ins), r)))
        : null
    );
  })())) {
    return xavA64CspAddrChainP(v, al_wrap((j + 1n)), ri, r);
  } else {
    return null;
  }
}

/**
 * All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
 * the class and no saved register is overwritten before its reload.
 */
// local
function xavA64CspSiteEntsErr(v: readonly unknown[], sp: readonly unknown[], k: bigint, ents: readonly unknown[], nn: bigint): string | null {
  if ((ents === null)) {
    return null;
  } else {
    const e = head(ents);
    const off = nth(2n, e);
    const valP = al_equal(nth(1n, e), "val");
    const s = xavA64CspRunStart(v, al_wrap((k - 1n)));
    const ri = xavA64CspSaveReload(v, sp, k, s, [nth(0n, e), off]);
    const areaOk = (
      al_truthy(valP)
        ? xavA64CspInFpP(off, nn)
        : al_bool((al_wrap((off + 8n)) <= al_wrap((-8n * al_wrap((nn + 1n))))))
    );
    const re = (
      (al_truthy(areaOk) && (ri >= 0n))
        ? xavA64CspReloadErr(v, al_wrap((k + 1n)), ri, nth(0n, e))
        : null
    );
    if ((!al_truthy(areaOk))) {
      return ("plan entry " + al_str(e) + " save slot does not match its class");
    } else if ((ri < 0n)) {
      return ("plan entry " + al_str(e) + " is not saved and reloaded around its call");
    } else if ((!(re === null))) {
      return re;
    } else {
      return xavA64CspSiteEntsErr(v, sp, k, tail(ents), nn);
    }
  }
}

/** Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid. */
// local
function xavA64CspNormEnt(e: readonly unknown[]): unknown {
  const rg = xavA64CspReg(nth(0n, e));
  if ((rg === null)) {
    return null;
  } else {
    return [rg, xavA64CspAtom(nth(1n, e)), nth(2n, e)];
  }
}

/** Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name). */
// local
function xavA64CspSitesMap(sites: unknown, m: ReadonlyMap<unknown, unknown>): unknown {
  if ((sites === null)) {
    return m;
  } else {
    const s = head(sites);
    const pl = xavListFold(
      ((acc: unknown, e: any): unknown => {
        if ((stringp(acc) || (xavA64CspNormEnt(e) === null))) {
          return "bad";
        } else {
          return cons(xavA64CspNormEnt(e), acc);
        }
      }),
      null,
      tail(nth(2n, s))
    );
    if (m.has(nth(1n, s))) {
      return ("duplicate site record at " + al_str(nth(1n, s)));
    } else if (stringp(pl)) {
      return ("site " + al_str(nth(1n, s)) + " names an invalid plan register");
    } else {
      return xavA64CspSitesMap(tail(sites), mapPut(m, nth(1n, s), ((pl === null) ? sym("empty") : pl)));
    }
  }
}

/**
 * True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
 * an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
 * which are roots, and needs no scrub).
 */
// local
function xavA64CspColdCapableP(o: unknown): boolean {
  const h = xavA64CspHead(o);
  return (
    al_equal(h, "none") ||
    (al_equal(h, "rt") && (pairp(tail(o)) && al_equal(xavA64CspAtom(nth(1n, o)), "alloc")))
  );
}

// local
function xavA64CspSitesLoop(v: readonly unknown[], sp: readonly unknown[], i: bigint, n: bigint, nn: bigint, sm: ReadonlyMap<unknown, unknown>, k: bigint, cm: ReadonlyMap<unknown, unknown>, skip: ReadonlyMap<unknown, unknown>): string | null {
  if ((i >= n)) {
    if ((k === al_len(sm))) {
      return null;
    } else {
      return "site record names an instruction that is no bl";
    }
  } else if (((!(al_eq(head(al_at(v, i)), sym("bl")))) || (skip.has(i) && (!sm.has(i))))) {
    return xavA64CspSitesLoop(v, sp, al_wrap((i + 1n)), n, nn, sm, k, cm, skip);
  } else {
    const rr = xavA64CspRecognize(v, sp, i, nn);
    const rec = head(rr);
    const cl0 = al_map_get_or(sm, i, null);
    const cl = (al_eq(cl0, sym("empty")) ? null : cl0);
    if ((pairp(tail(rr)) &&
      (nth(2n, al_map_get_or(cm, i, [i, [sym("none")], 1n])) === 1n) &&
      ((!(cl0 === null)) ||
        al_truthy(xavA64CspColdCapableP(nth(1n, al_map_get_or(cm, i, [i, [sym("none")], 1n]))))))) {
      return ("@" + al_str(i) + ": GC slot saved and reloaded around the call without a nil scrub: " + al_str(tail(rr)));
    } else if (((rec === null) && (cl0 === null))) {
      return xavA64CspSitesLoop(v, sp, al_wrap((i + 1n)), n, nn, sm, k, cm, skip);
    } else if ((cl0 === null)) {
      return ("@" + al_str(i) + ": bl saves and reloads caller-saved registers but has no site record");
    } else if ((tail(xavA64CspOrigin(v, i, n)) === 0n)) {
      return ("@" + al_str(i) + ": site record on a noreturn trap call");
    } else if ((!(al_truthy(xavA64CspSetEqP(cl, rec))))) {
      return ("@" + al_str(i) + ": site plan " + al_str(cl) + " differs from the machine saves and reloads " + al_str(rec));
    } else {
      const ee = xavA64CspSiteEntsErr(v, sp, i, cl, nn);
      if (stringp(ee)) {
        return ("@" + al_str(i) + ": " + ee);
      } else {
        return xavA64CspSitesLoop(v, sp, al_wrap((i + 1n)), n, nn, sm, al_wrap((k + 1n)), cm, skip);
      }
    }
  }
}

/**
 * Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
 * ordinary call, whose frame stores and loads around it are spills, not a save plan.
 */
// local
function xavA64CspOrdinary(prep: readonly unknown[], af: unknown, cm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((!vecp(af))) {
    return new Map();
  } else {
    return al_map_fold(((m: ReadonlyMap<unknown, unknown>, j: bigint, r: any): ReadonlyMap<unknown, unknown> => {
      const o = nth(1n, r);
      if ((al_equal(xavA64CspHead(o), "air") &&
        (xavListLen(o) === 4n) &&
        al_truthy(fixnump(nth(1n, o))) &&
        al_truthy(fixnump(nth(2n, o))) &&
        (!(al_truthy(xavA64CspEligibleP(prep, af, nth(1n, o), nth(2n, o))))))) {
        return mapPut(m, j, true);
      } else {
        return m;
      }
    }), new Map(), cm);
  }
}

/**
 * A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
 * backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
 * plan), and every eligible AIR call's machine call has a site record.
 */
// local
function xavA64CspEligErr(prep: readonly unknown[], af: readonly unknown[], cm: ReadonlyMap<unknown, unknown>, sm: ReadonlyMap<unknown, unknown>, bound: ReadonlyMap<unknown, unknown>, ov: readonly unknown[]): string | null {
  return al_or(
    al_map_fold(((acc: unknown, j: bigint, pl: any): unknown => {
      if ((!(acc === null))) {
        return acc;
      } else {
        const rec = al_map_get_or(cm, j, null);
        const o = (pairp(rec) ? nth(1n, rec) : null);
        const ow = ((j < al_len(ov)) ? al_at(ov, j) : null);
        if ((al_equal(xavA64CspHead(o), "air") &&
          al_equal(xavA64CspPath(nth(3n, o)), "main") &&
          al_truthy(xavA64CspEligibleP(prep, af, nth(1n, o), nth(2n, o))))) {
          return null;
        } else if (al_equal(xavA64CspHead(o), "air")) {
          return ("@" + al_str(j) + ": site record on a call that is no eligible cold safepoint");
        } else if ((vecp(ow) || al_eq(ow, sym("any")))) {
          return null;
        } else {
          return ("@" + al_str(j) + ": site record on a call outside every AIR instruction");
        }
      }
    }), null, sm),
    () => al_map_fold(((acc: unknown, key: bigint, cs: any): unknown => {
      if ((!(acc === null))) {
        return acc;
      } else {
        const bid = al_wrap(((key >> 16n) - 1n));
        const idx = al_wrap(((key & 65535n) - 1n));
        const m = xavA64CspAlistV("main", cs);
        if ((pairp(m) && al_truthy(xavA64CspEligibleP(prep, af, bid, idx)) && (!sm.has(head(m))))) {
          return ("@" + al_str(head(m)) + ": eligible cold safepoint call (" + al_str(bid) + " " + al_str(idx) + ") has no site record");
        } else {
          return null;
        }
      }
    }), null, bound)
  );
}

/** Map `value name -> (bid idx pos)` of every instruction destination of `af`. */
// local
function xavA64CspDefSites(af: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
      return head(xavListFold(
        ((acc: unknown, pi: any): unknown => {
          return cons(
            head(xavListFold(
              ((a: unknown, d: any): unknown => {
                return cons(mapPut(head(a), head(d), [al_at(b, 0n), tail(acc), tail(a)]), al_wrap((tail(a) + 1n)));
              }),
              cons(head(acc), 0n),
              nth(0n, pi)
            )),
            al_wrap((tail(acc) + 1n))
          );
        }),
        cons(m, 0n),
        al_at(b, 3n)
      ));
    }),
    new Map(),
    al_at(af, 1n)
  );
}

/**
 * Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
 * anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
 * in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
 * any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
 * never by the machine call of another AIR call.
 */
// local
function xavA64CspAnchorErr(af: readonly unknown[], v: readonly unknown[], ov: readonly unknown[], bound: ReadonlyMap<unknown, unknown>, sp: readonly unknown[], nm: string, ds: readonly unknown[], a: readonly unknown[], loc: string, hm: ReadonlyMap<unknown, unknown>, cm: ReadonlyMap<unknown, unknown>): string | null {
  if (al_truthy(xavA64CspDupAnchorP(a))) {
    return xavA64CspDupAnchorErr(af, v, ov, nm, ds, a);
  } else {
    return xavA64CspMainAnchorErr(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm);
  }
}

/**
 * Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
 * a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
 * register LOC.
 */
// local
function xavA64CspDupAnchorErr(af: readonly unknown[], v: readonly unknown[], ov: readonly unknown[], nm: string, ds: readonly unknown[], a: readonly unknown[]): string | null {
  const j = nth(1n, a);
  const ow = (((j >= 0n) && (j < al_len(v))) ? al_at(ov, j) : null);
  const pi = xavA64CspAirIns(af, nth(0n, ds), nth(1n, ds));
  const slot = xavA64CspLocSlot(nth(3n, a));
  if ((!(vecp(ow) &&
    al_equal(al_at(ow, 2n), "dup") &&
    (al_at(ow, 0n) === nth(0n, ds)) &&
    (al_at(ow, 1n) === nth(1n, ds))))) {
    return ("duplicate def anchor of " + nm + " lies outside the duplicates of its AIR instruction");
  } else if (((pi === null) ||
    al_truthy(xavA64CspCallOpP(nth(1n, pi))) ||
    al_truthy(xavA64CspCopyOpP(nth(1n, pi))) ||
    (!(nth(2n, a) === 0n)) ||
    (!(nth(2n, ds) === 0n)))) {
    return ("duplicate def anchor of " + nm + " on no computed result");
  } else if ((slot < 0n)) {
    return ("def location " + nth(3n, a) + " of " + nm + " is no register");
  } else if (al_truthy((
    (slot < 32n)
      ? al_bool(((xavA64GprWriteMask(al_at(v, j)) & xavBit(slot)) === 0n))
      : al_bool(((xavA64FpDestMask(al_at(v, j)) & xavBit(al_wrap((slot - 32n)))) === 0n))
  ))) {
    return ("duplicate def anchor of " + nm + " does not write " + nth(3n, a));
  } else {
    return null;
  }
}

/** xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor. */
// local
function xavA64CspMainAnchorErr(af: readonly unknown[], v: readonly unknown[], ov: readonly unknown[], bound: ReadonlyMap<unknown, unknown>, sp: readonly unknown[], nm: string, ds: readonly unknown[], a: readonly unknown[], loc: string, hm: ReadonlyMap<unknown, unknown>, cm: ReadonlyMap<unknown, unknown>): string | null {
  const path = xavA64CspPath(nth(0n, a));
  const j = nth(1n, a);
  const pi = xavA64CspAirIns(af, nth(0n, ds), nth(1n, ds));
  const op = nth(1n, pi);
  const slot = xavA64CspLocSlot(loc);
  const ow = (((j >= 0n) && (j < al_len(v))) ? al_at(ov, j) : null);
  const ins = (vecp(ow) ? al_at(v, j) : null);
  const fpP = member(al_map_get_or(al_at(af, 3n), nm, "val"), ["f64", "f32"]);
  if (al_truthy(xavStrStartsWithP(loc, "="))) {
    return xavA64CspAliasErr(af, v, hm, nm, ds, a, al_sub(loc, 1n, al_len(loc)));
  } else if ((!(vecp(ow) &&
    (al_at(ow, 0n) === nth(0n, ds)) &&
    al_equal(al_at(ow, 2n), path) &&
    ((al_at(ow, 1n) === nth(1n, ds)) ||
      al_truthy(xavA64CspFusedIntoP(hm, v, nth(0n, ds), nth(1n, ds), al_at(ow, 1n))))))) {
    return ("def anchor of " + nm + " lies outside the " + path + " range of its AIR instruction");
  } else if ((!(nth(2n, a) === nth(2n, ds)))) {
    return ("def anchor of " + nm + " names result position " + al_str(nth(2n, a)));
  } else if ((slot < 0n)) {
    return ("def location " + loc + " of " + nm + " is no register");
  } else if ((al_truthy(xavA64CspCallOpP(op)) && (nth(2n, ds) === 0n))) {
    if ((al_equal(xavA64CspAlistV(path, al_map_get_or(bound, xavA64CspPk(nth(0n, ds), nth(1n, ds)), null)), cons(j, path)) &&
      al_equal(loc, (al_truthy(fpP) ? "d0" : "x0")))) {
      return null;
    } else {
      return ("def of call result " + nm + " is not its machine call writing " + (al_truthy(fpP) ? "d0" : "x0"));
    }
  } else if ((al_truthy(xavA64CspCallOpP(op)) &&
    al_equal(xavA64CspAlistV(path, al_map_get_or(bound, xavA64CspPk(nth(0n, ds), nth(1n, ds)), null)), cons(j, path)))) {
    if (al_equal(loc, xavA64CspAbiRes(nth(0n, pi), nth(2n, ds), 0n, 0n, 0n))) {
      return null;
    } else {
      return ("def of call result " + nm + " at its call is not its ABI result register");
    }
  } else if ((al_truthy(member(head(ins), [sym("bl"), sym("blr")])) &&
    al_equal(xavA64CspHead(nth(1n, al_map_get_or(cm, j, [j, [sym("air")], 0n]))), "air"))) {
    return ("def of " + nm + " is bound to the call of another AIR instruction");
  } else if ((al_truthy(member(head(ins), [sym("bl"), sym("blr")])) && (!(al_equal(loc, "x0"))))) {
    return ("def of " + nm + " at a backend call is not its result x0");
  } else if (al_truthy((
    (slot < 32n)
      ? al_bool(((xavA64GprWriteMask(ins) & xavBit(slot)) === 0n))
      : al_bool(((xavA64FpDestMask(ins) & xavBit(al_wrap((slot - 32n)))) === 0n))
  ))) {
    return ("def anchor of " + nm + " does not write " + loc);
  } else {
    return null;
  }
}

/**
 * ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
 * `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
 */
// local
function xavA64CspAbiRes(ds: readonly unknown[], pos: bigint, i: bigint, g: bigint, f: bigint): string {
  const fpP = (pairp(ds) ? member(tail(head(ds)), ["f64", "f32"]) : null);
  if ((ds === null)) {
    return "";
  } else if ((i === pos)) {
    if (((al_truthy(fpP) ? f : g) >= 8n)) {
      return "";
    } else if (al_truthy(fpP)) {
      return ("d" + al_str(f));
    } else {
      return ("x" + al_str(g));
    }
  } else {
    return xavA64CspAbiRes(tail(ds), pos, al_wrap((i + 1n)), (al_truthy(fpP) ? g : al_wrap((g + 1n))), (al_truthy(fpP) ? al_wrap((f + 1n)) : f));
  }
}

/**
 * True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
 * holds its operand's bits (a load is no identity: it reads memory at its operand).
 */
// local
function xavA64CspCopyOpP(op: string): boolean {
  return member(op, ["l.val.bits", "l.bits.val", "l.bitcast", "l.mov", "h.refine", "l.ptr.val", "l.val.ptr"]);
}

/**
 * True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
 * only: RA glue of a copy).
 */
// local
function xavA64CspNoRegWriteP(v: readonly unknown[], s: bigint, e: bigint): boolean {
  if ((s >= e)) {
    return true;
  } else if (al_equal(al_at(v, s), [sym("mov-rr"), 29n, 31n])) {
    return xavA64CspNoRegWriteP(v, al_wrap((s + 1n)), e);
  } else if ((!((xavA64GprWriteMask(al_at(v, s)) & al_wrap((al_wrap((2147483647n - 65536n)) - 131072n))) === 0n))) {
    return null;
  } else if ((!(xavA64FpDestMask(al_at(v, s)) === 0n))) {
    return null;
  } else {
    return xavA64CspNoRegWriteP(v, al_wrap((s + 1n)), e);
  }
}

/**
 * Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
 * instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
 * operand is `src` (the result shares its operand's token).
 */
// local
function xavA64CspAliasErr(af: readonly unknown[], v: readonly unknown[], hm: ReadonlyMap<unknown, unknown>, nm: string, ds: readonly unknown[], a: readonly unknown[], src: string): string | null {
  const pi = xavA64CspAirIns(af, nth(0n, ds), nth(1n, ds));
  const h = al_map_get_or(hm, xavA64CspPk(nth(0n, ds), nth(1n, ds)), null);
  const op = nth(1n, pi);
  if (((nth(1n, a) === -1n) &&
    (nth(2n, a) === 0n) &&
    pairp(h) &&
    al_truthy(xavA64CspNoRegWriteP(v, nth(0n, h), nth(1n, h))) &&
    al_equal(xavA64CspUses(pi, null), [src]) &&
    (al_truthy(xavA64CspCopyOpP(op)) ||
      (al_equal(op, "l.fix.word") && al_truthy(xavAirClausesHasAttrP(nth(3n, pi), "tag0")))))) {
    return null;
  } else {
    return ("copy binding of " + nm + " to " + src + " is no codeless identity instruction");
  }
}

/**
 * True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
 * nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
 */
// local
function xavA64CspFusedIntoP(hm: ReadonlyMap<unknown, unknown>, v: readonly unknown[], bid: bigint, idx: bigint, i2: bigint): boolean {
  const h = al_map_get_or(hm, xavA64CspPk(bid, idx), null);
  return (
    pairp(h)
      ? (
        al_truthy(xavA64CspNocodeP(v, nth(0n, h), nth(1n, h)))
          ? al_or(
            ((i2 > idx) ? xavA64CspNocodeBetweenP(hm, v, bid, al_wrap((idx + 1n)), i2) : null),
            () => ((i2 < idx) ? xavA64CspNocodeBetweenP(hm, v, bid, al_wrap((i2 + 1n)), idx) : null)
          )
          : null
      )
      : null
  );
}

/** True when v[s, e) holds no instruction but labels. */
// local
function xavA64CspNocodeP(v: readonly unknown[], s: bigint, e: bigint): boolean {
  if ((s >= e)) {
    return true;
  } else if ((!(al_eq(head(al_at(v, s)), sym("lbl"))))) {
    return null;
  } else {
    return xavA64CspNocodeP(v, al_wrap((s + 1n)), e);
  }
}

/** True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p). */
// local
function xavA64CspNocodeBetweenP(hm: ReadonlyMap<unknown, unknown>, v: readonly unknown[], bid: bigint, i: bigint, k: bigint): boolean {
  if ((i >= k)) {
    return true;
  } else if (al_truthy((() => {
    const h = al_map_get_or(hm, xavA64CspPk(bid, i), null);
    return (pairp(h) && al_bool((!(al_truthy(xavA64CspNocodeP(v, nth(0n, h), nth(1n, h)))))));
  })())) {
    return null;
  } else {
    return xavA64CspNocodeBetweenP(hm, v, bid, al_wrap((i + 1n)), k);
  }
}

/** True when the hot ranges of instructions [i, k) of block `bid` are all empty. */
// local
function xavA64CspEmptyBetweenP(hm: ReadonlyMap<unknown, unknown>, bid: bigint, i: bigint, k: bigint): boolean {
  if ((i >= k)) {
    return true;
  } else if (al_truthy((() => {
    const h = al_map_get_or(hm, xavA64CspPk(bid, i), null);
    return (pairp(h) && al_bool((nth(0n, h) < nth(1n, h))));
  })())) {
    return null;
  } else {
    return xavA64CspEmptyBetweenP(hm, bid, al_wrap((i + 1n)), k);
  }
}

/**
 * A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
 * (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
 * checks (xav-a64-csp-anchor-err) and no two values share an anchor.
 */
// local
function xavA64CspDefsCheck(af: readonly unknown[], v: readonly unknown[], ov: readonly unknown[], bound: ReadonlyMap<unknown, unknown>, sp: readonly unknown[], ds0: readonly unknown[], hm: ReadonlyMap<unknown, unknown>, cm: ReadonlyMap<unknown, unknown>): [string | null, ReadonlyMap<unknown, unknown>, ReadonlyMap<unknown, unknown>] {
  const dsites = xavA64CspDefSites(af);
  const prmP = ((d: any): boolean => {
    return al_equal(nth(1n, d), [[sym("main"), -2n, 0n]]);
  });
  const ds = xavListFold(
    ((a: readonly unknown[], d: any): readonly unknown[] => {
      if (al_truthy(prmP(d))) {
        return a;
      } else {
        return append(a, [d]);
      }
    }),
    null,
    ds0
  );
  const pl = xavA64CspParamLocs(af, xavListFold(
    ((a: readonly unknown[], d: any): readonly unknown[] => {
      if (al_truthy(prmP(d))) {
        return cons(d, a);
      } else {
        return a;
      }
    }),
    null,
    ds0
  ));
  const r = (stringp(pl) ? [pl, new Map()] : xavA64CspDefsFold(af, v, ov, bound, sp, ds, dsites, hm, cm));
  return [nth(0n, r), (stringp(pl) ? nth(1n, r) : mapPut(nth(1n, r), -2n, pl)), xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, d: any): ReadonlyMap<unknown, unknown> => {
      if (al_truthy(xavStrStartsWithP(nth(2n, d), "="))) {
        return mapPut(m, nth(0n, d), al_sub((nth(2n, d)), 1n, al_len(nth(2n, d))));
      } else {
        return m;
      }
    }),
    new Map(),
    ds
  )];
}

/**
 * Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
 * parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
 */
// local
function xavA64CspParamLocs(af: readonly unknown[], ps: readonly unknown[]): unknown {
  const all = xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
      return xavListFold(
        ((m2: ReadonlyMap<unknown, unknown>, p: any): ReadonlyMap<unknown, unknown> => {
          return mapPut(m2, head(p), true);
        }),
        m,
        al_at(b, 2n)
      );
    }),
    new Map(),
    al_at(af, 1n)
  );
  return xavListFold(
    ((acc: any, d: any): unknown => {
      if (stringp(acc)) {
        return acc;
      } else if ((!(all.has(nth(0n, d))))) {
        return ("parameter record names no block parameter: " + nth(0n, d));
      } else if (acc.has(nth(0n, d))) {
        return ("duplicate parameter record of " + nth(0n, d));
      } else if ((xavA64CspParamLocSlot(nth(2n, d)) === -1n)) {
        return ("parameter location " + nth(2n, d) + " of " + nth(0n, d) + " is no register");
      } else {
        return mapPut(acc, nth(0n, d), xavA64CspParamLocSlot(nth(2n, d)));
      }
    }),
    new Map(),
    ps
  );
}

/** Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`. */
// local
function xavA64CspDefsFold(af: readonly unknown[], v: readonly unknown[], ov: readonly unknown[], bound: ReadonlyMap<unknown, unknown>, sp: readonly unknown[], ds: readonly unknown[], dsites: ReadonlyMap<unknown, unknown>, hm: ReadonlyMap<unknown, unknown>, cm: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return xavListFold(
    ((acc: unknown, d: unknown): unknown => {
      const err = nth(0n, acc);
      const dm = nth(1n, acc);
      const seen = nth(2n, acc);
      if ((!(err === null))) {
        return acc;
      } else if (seen.has(nth(0n, d))) {
        return [("duplicate def record of " + nth(0n, d)), dm, seen];
      } else if ((!(dsites.has(nth(0n, d))))) {
        return [("def record names no AIR-L value: " + nth(0n, d)), dm, seen];
      } else {
        const ae = xavListFold(
          ((e: unknown, a: any): unknown => {
            if ((e === null)) {
              return xavA64CspAnchorErr(af, v, ov, bound, sp, nth(0n, d), (dsites.get(nth(0n, d)) ?? null), a, nth(2n, d), hm, cm);
            } else {
              return e;
            }
          }),
          null,
          nth(1n, d)
        );
        if ((!(ae === null))) {
          return [ae, dm, seen];
        } else if (((!(al_truthy(xavStrStartsWithP(nth(2n, d), "=")))) &&
          al_truthy(xavListFold(
            ((acc2: boolean, a: any): boolean => {
              return (
                al_truthy(acc2)
                  ? acc2
                  : xavListFold(
                    ((x: boolean, w: any): boolean => {
                      return (al_truthy(x) ? x : al_equal(nth(1n, w), xavA64CspLocSlot(xavA64CspAnchorLoc(a, nth(2n, d)))));
                    }),
                    null,
                    al_map_get_or(dm, nth(1n, a), null)
                  )
              );
            }),
            null,
            nth(1n, d)
          )))) {
          return [("two values share the def anchor of " + nth(0n, d)), dm, seen];
        } else {
          return [
            null,
            (
              al_truthy(xavStrStartsWithP(nth(2n, d), "="))
                ? dm
                : xavListFold(
                  ((m: ReadonlyMap<unknown, unknown>, a: any): ReadonlyMap<unknown, unknown> => {
                    return mapPut(m, nth(1n, a), cons(
                      [
                        nth(0n, d),
                        xavA64CspLocSlot(xavA64CspAnchorLoc(a, nth(2n, d))),
                        al_or(
                          xavA64CspDupAnchorP(a),
                          () => xavA64CspInOwnP(hm, (dsites.get(nth(0n, d)) ?? null), nth(1n, a))
                        )
                      ],
                      al_map_get_or(m, nth(1n, a), null)
                    ));
                  }),
                  dm,
                  nth(1n, d)
                )
            ),
            mapPut(seen, nth(0n, d), true)
          ];
        }
      }
    }),
    [null, new Map(), new Map()],
    ds
  );
}

/** AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`). */
// local
function xavA64CspUsePos(af: readonly unknown[], li: unknown, nm: string): readonly unknown[] {
  return xavListFold(
    ((acc: readonly unknown[], b: any): readonly unknown[] => {
      const iv = al_at(b, 6n);
      const a1 = xavListFold(
        ((a: readonly unknown[], i: any): readonly unknown[] => {
          if (al_truthy(member(nm, xavA64CspUses(al_at(iv, i), null)))) {
            return cons(cons(al_at(b, 0n), i), a);
          } else {
            return a;
          }
        }),
        acc,
        xavA64CspRange(0n, al_len(iv), null)
      );
      if (al_truthy(member(nm, xavA64CspTermUses(af, li, al_at(b, 4n))))) {
        return cons(cons(al_at(b, 0n), al_len(iv)), a1);
      } else {
        return a1;
      }
    }),
    null,
    al_at(af, 1n)
  );
}

/**
 * Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
 * some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
 * `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
 * available after the call, at every later instruction of the call's block that reads it and,
 * when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
 * instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
 * missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
 */
// local
function xavA64CspWatches(af: readonly unknown[], li: readonly unknown[], hm: ReadonlyMap<unknown, unknown>, cmCold: ReadonlyMap<unknown, unknown>, sites: readonly unknown[], w: ReadonlyMap<unknown, unknown>, al: ReadonlyMap<unknown, unknown>, v: readonly unknown[], cs: ReadonlyMap<unknown, unknown>, gcs: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((sites === null)) {
    return w;
  } else {
    const s = head(sites);
    const j = nth(0n, s);
    const bid = nth(1n, s);
    const idx = nth(2n, s);
    const la = xavA64CspLiveAcross(af, li, bid, idx);
    const lc0 = xavListFold(
      ((a: readonly unknown[], nm: any): readonly unknown[] => {
        if (cs.has(nm)) {
          return a;
        } else {
          return cons(xavA64CspRoot(al, nm, 16n), a);
        }
      }),
      null,
      la
    );
    const lty = xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, nm: any): ReadonlyMap<unknown, unknown> => {
        if (cs.has(nm)) {
          return m;
        } else {
          const r = xavA64CspRoot(al, nm, 16n);
          const ty = (
            al_truthy(member(al_map_get_or(gcs, r, null), [sym("b1"), sym("tag0")]))
              ? "i64"
              : al_map_get_or(al_at(af, 3n), nm, "val")
          );
          if (al_equal(al_map_get_or(m, r, ""), "val")) {
            return m;
          } else {
            return mapPut(m, r, ty);
          }
        }
      }),
      new Map(),
      la
    );
    const lc = xavListFold(
      ((a: readonly unknown[], nm: any): readonly unknown[] => {
        if ((nth(3n, s)).has(nm)) {
          return cons(nm, a);
        } else {
          return a;
        }
      }),
      null,
      lc0
    );
    const pi = xavA64CspAirIns(af, bid, idx);
    const res = (
      al_truthy(xavA64CspCallOpP(nth(1n, pi)))
        ? xavListFold(
          ((a: readonly unknown[], d: any): readonly unknown[] => {
            return cons(xavA64CspRoot(al, head(d), 16n), a);
          }),
          null,
          nth(0n, pi)
        )
        : null
    );
    const ni = al_len(al_at(al_at(al_at(af, 10n), bid), 6n));
    const w1 = mapPut(w, j, cons(
      cons(
        sym("r1"),
        al_map_fold(((a: readonly unknown[], nm: any, ty: any): readonly unknown[] => {
          return cons(cons(nm, ty), a);
        }), null, lty)
      ),
      al_map_get_or(w, j, null)
    ));
    const tr = al_map_get_or(hm, xavA64CspPk(bid, ni), null);
    const lt = xavA64CspLiveBefore(af, li, bid, al_wrap((ni - 1n)));
    const lco = xavListFold(
      ((a: readonly unknown[], nm: any): readonly unknown[] => {
        if (al_truthy(xavA64CspLiveRootP(lt, al, nm))) {
          return cons(nm, a);
        } else {
          return a;
        }
      }),
      null,
      append(res, lc)
    );
    const tj0 = ((!pairp(tr)) ? -1n : ((nth(0n, tr) < nth(1n, tr)) ? nth(0n, tr) : al_wrap((xavA64CspBlkLastEnd(hm, bid, ni, -1n) - 1n))));
    const cut = xavA64CspFirstCut(v, al_wrap((j + 1n)), tj0);
    const lblCutP = (
      (al_bool((cut >= 0n)) && al_eq(head(al_at(v, cut)), sym("lbl"))) ||
      (al_bool((cut < 0n)) && (al_bool((tj0 > j)) && al_eq(head(al_at(v, tj0)), sym("lbl"))))
    );
    const tj = (((cut >= 0n) && al_eq(head(al_at(v, cut)), sym("lbl"))) ? al_wrap((cut - 1n)) : ((cut >= 0n) ? cut : (al_truthy(lblCutP) ? al_wrap((tj0 - 1n)) : tj0)));
    const postP = (
      al_truthy(lblCutP)
        ? lblCutP
        : (al_bool((cut < 0n)) && (pairp(tr) && al_bool((nth(0n, tr) >= nth(1n, tr)))))
    );
    const wk = (al_truthy(postP) ? al_wrap((-2n - tj)) : tj);
    const w2 = (
      ((tj > j) || (al_truthy(postP) && (tj === j)))
        ? mapPut(w1, wk, cons(cons(sym("avail"), lco), al_map_get_or(w1, wk, null)))
        : w1
    );
    const iv = al_at(al_at(al_at(af, 10n), bid), 6n);
    const w3 = xavA64CspColdWatch(v, cmCold, bid, idx, j, lc, res, lco, iv, ni, al, w2);
    return xavA64CspWatches(af, li, hm, cmCold, tail(sites), xavA64CspBlkWatches(
      iv,
      al_wrap((idx + 1n)),
      ni,
      hm,
      bid,
      idx,
      j,
      al,
      xavA64CspSetOf(append(res, lc)),
      w3
    ), al, v, cs, gcs);
  }
}

/**
 * Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
 * `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
 * lowering merged into that code, which may read the value first), else `s0`.
 */
// local
function xavA64CspUsePoint(hm: ReadonlyMap<unknown, unknown>, bid: bigint, u: bigint, idx: bigint, j: bigint, s0: bigint): bigint {
  const h = al_map_get_or(hm, xavA64CspPk(bid, u), null);
  if ((pairp(h) && (nth(0n, h) < nth(1n, h)))) {
    if ((nth(0n, h) > j)) {
      return nth(0n, h);
    } else {
      return s0;
    }
  } else if ((u <= al_wrap((idx + 1n)))) {
    return s0;
  } else {
    const p = xavA64CspUsePoint(hm, bid, al_wrap((u - 1n)), idx, j, s0);
    if ((p > j)) {
      return p;
    } else {
      return s0;
    }
  }
}

/**
 * Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
 * bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
 * their uses.
 */
// local
function xavA64CspConsts(af: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
      return xavListFold(
        ((m2: ReadonlyMap<unknown, unknown>, pi: readonly unknown[]): ReadonlyMap<unknown, unknown> => {
          const ds = nth(0n, pi);
          if ((pairp(ds) &&
            (tail(ds) === null) &&
            pairp(head(ds)) &&
            (xavA64CspUses(pi, null) === null) &&
            (al_equal(nth(1n, pi), "h.const") || al_truthy(xavA64CspCopyOpP(nth(1n, pi)))))) {
            return mapPut(m2, head(head(ds)), xavA64CspConstWord(pi));
          } else {
            return m2;
          }
        }),
        m,
        al_at(b, 3n)
      );
    }),
    new Map(),
    al_at(af, 1n)
  );
}

/** Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none. */
// local
function xavA64CspHeldNames(st: unknown): ReadonlyMap<unknown, unknown> {
  if ((!vecp(st))) {
    return new Map();
  } else {
    const add = ((m: ReadonlyMap<unknown, unknown>, x: any): ReadonlyMap<unknown, unknown> => {
      return xavListFold(
        ((m2: ReadonlyMap<unknown, unknown>, nm: any): ReadonlyMap<unknown, unknown> => {
          return mapPut(m2, nm, true);
        }),
        m,
        xavA64CspTnames(x)
      );
    });
    return al_map_fold(((m: ReadonlyMap<unknown, unknown>, k: bigint, x: any): ReadonlyMap<unknown, unknown> => {
      return add(m, x);
    }), xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, r: any): ReadonlyMap<unknown, unknown> => {
        return add(m, al_at(st, r));
      }),
      new Map(),
      xavA64CspAllSlots(63n, null)
    ), al_at(st, 64n));
  }
}

/**
 * Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
 * line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
 */
// local
function xavA64CspFirstCut(v: readonly unknown[], i: bigint, e: bigint): bigint {
  if ((i >= e)) {
    return -1n;
  } else if (al_truthy(xavA64CspSiteCutP(al_at(v, i)))) {
    return i;
  } else {
    return xavA64CspFirstCut(v, al_wrap((i + 1n)), e);
  }
}

/** End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1. */
// local
function xavA64CspBlkLastEnd(hm: ReadonlyMap<unknown, unknown>, bid: bigint, i: bigint, best: bigint): bigint {
  if ((i < 0n)) {
    return best;
  } else {
    const h = al_map_get_or(hm, xavA64CspPk(bid, i), null);
    return xavA64CspBlkLastEnd(hm, bid, al_wrap((i - 1n)), ((pairp(h) && (nth(0n, h) < nth(1n, h)) && (nth(1n, h) > best)) ? nth(1n, h) : best));
  }
}

/** AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members). */
// local
function xavA64CspUsePosRoot(af: readonly unknown[], li: unknown, nm: string, al: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return al_map_fold(((acc: readonly unknown[], k: string, ty: any): readonly unknown[] => {
    if (al_equal(xavA64CspRoot(al, k, 16n), nm)) {
      return append(xavA64CspUsePos(af, li, k), acc);
    } else {
      return acc;
    }
  }), xavA64CspUsePos(af, li, nm), al_at(af, 3n));
}

/**
 * `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
 * dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
 */
// local
function xavA64CspBindFn(prep: readonly unknown[], im: unknown, ds: unknown): unknown {
  const fnf = (pairp(tail(im)) ? nth(1n, im) : null);
  const named = (pairp(fnf) && (al_equal(xavA64CspHead(fnf), "fn") && al_bool((xavListLen(fnf) === 2n))));
  const nm = (al_truthy(named) ? xavA64CspAtom(nth(1n, fnf)) : "");
  const af = (al_truthy(named) ? al_map_get_or(al_at(prep, 2n), nm, null) : null);
  if ((al_at(prep, 1n) === null)) {
    if (((tail(im) === null) && (ds === null))) {
      return [null, null];
    } else {
      return "imap/def bindings in a dump without AIR-L";
    }
  } else if ((!al_truthy(named))) {
    return "csp-v1 imap does not name its AIR-L function";
  } else if ((af === null)) {
    return ("csp-v1 imap names no AIR-L function of the dump: " + nm);
  } else if (al_truthy(xavAirListHasIdP(al_at(af, 5n), "a64-aead-hw"))) {
    if (((tail(tail(im)) === null) && (ds === null))) {
      return [null, null];
    } else {
      return "an a64-aead-hw leaf carries no AIR binding";
    }
  } else {
    return [af, tail(tail(im))];
  }
}

/**
 * Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
 * when every csp-v1 record checks.
 */
export function xavA64CspCheckEv(prep: readonly unknown[], fent: readonly unknown[], ev: unknown, v: readonly unknown[]): string | null {
  const sec = (
    (pairp(ev) && (xavListLen(ev) >= 3n))
      ? xavA64CspFindSec(tail(tail(ev)), null)
      : "malformed evidence"
  );
  const okShape = (
    pairp(sec)
      ? (
        (xavListLen(sec) >= 7n)
          ? (
            al_truthy(fixnump(nth(1n, sec)))
              ? (
                al_truthy(fixnump(nth(2n, sec)))
                  ? (
                    al_bool((nth(1n, sec) >= 0n)) &&
                    (
                      al_bool((nth(2n, sec) >= -1n)) &&
                      (
                        al_equal(xavA64CspHead(nth(3n, sec)), "imap") &&
                        (
                          al_equal(xavA64CspHead(nth(4n, sec)), "def") &&
                          (al_equal(nth(5n, sec), [sym("use")]) && al_equal(xavA64CspHead(nth(6n, sec)), "calls"))
                        )
                      )
                    )
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if (stringp(sec)) {
    return sec;
  } else if ((!al_truthy(okShape))) {
    return "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section";
  } else if ((!(xavA64CspCallsShapeErr(tail(nth(6n, sec))) === null))) {
    return xavA64CspCallsShapeErr(tail(nth(6n, sec)));
  } else if ((!(xavA64CspSitesShapeErr(xavA64CspDrop(sec, 7n)) === null))) {
    return xavA64CspSitesShapeErr(xavA64CspDrop(sec, 7n));
  } else if ((!(xavA64CspDefShapeErr(tail(nth(4n, sec))) === null))) {
    return xavA64CspDefShapeErr(tail(nth(4n, sec)));
  } else {
    const bf = xavA64CspBindFn(prep, nth(3n, sec), tail(nth(4n, sec)));
    if (stringp(bf)) {
      return bf;
    } else if ((!(xavA64CspImapShapeErr(al_at(bf, 1n)) === null))) {
      return xavA64CspImapShapeErr(al_at(bf, 1n));
    } else {
      return xavA64CspCheckBody(prep, fent, sec, al_at(bf, 0n), al_at(bf, 1n), v);
    }
  }
}

/** Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free). */
// local
function xavA64CspCheckBody(prep: readonly unknown[], fent: readonly unknown[], sec: readonly unknown[], af: unknown, es: readonly unknown[], v: readonly unknown[]): string | null {
  const n = al_len(v);
  const nn = nth(1n, sec);
  const fr = xavA64CspFrame(v);
  const cm = xavA64CspCallsMap(tail(nth(6n, sec)), new Map());
  const sm = xavA64CspSitesMap(xavA64CspDrop(sec, 7n), new Map());
  if ((!((head(fr) === nn) && (tail(fr) === nth(2n, sec))))) {
    return ("csp-v1 frame (N " + al_str(nn) + ", PEND " + al_str(nth(2n, sec)) + ") differs from the prologue (N " + al_str(head(fr)) + ", PEND " + al_str(tail(fr)) + ")");
  } else if (((nn > 0n) && (!(al_equal(nth(1n, fent), nn))))) {
    return ("csp-v1 N " + al_str(nn) + " differs from the entry's counted slots " + al_str(nth(1n, fent)));
  } else if (stringp(cm)) {
    return cm;
  } else if (stringp(sm)) {
    return sm;
  } else if ((af === null)) {
    return xavA64CspCheckFull(prep, null, v, cm, sm, null, tail(nth(4n, sec)), nn, fent);
  } else {
    const [e1, b] = xavA64CspImapCheck(es, af, v);
    if ((!(e1 === null))) {
      return e1;
    } else {
      return xavA64CspCheckFull(prep, af, v, cm, sm, b, tail(nth(4n, sec)), nn, fent);
    }
  }
}

/**
 * Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
 * AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
 * does not match is a rejection.
 */
// local
function xavA64CspCheckFull(prep: readonly unknown[], af: unknown, v: readonly unknown[], cm: ReadonlyMap<unknown, unknown>, sm: ReadonlyMap<unknown, unknown>, b: unknown, ds: readonly unknown[], nn: bigint, fent: readonly unknown[]): string | null {
  const n = al_len(v);
  const ov = (vecp(b) ? al_at(b, 0n) : vec(...(xavA64CspNils(n, null))));
  const [e2, bound] = xavA64CspCallsLoop(prep, af, v, 0n, n, cm, ov, 0n, new Map());
  const sp = xavA64CspSpans(v, 0n, n, null, null, null, null);
  const e2m = (
    ((e2 === null) && vecp(af))
      ? xavA64CspMissingCalls(prep, af, v, al_at(b, 1n), al_at(b, 2n), bound, 0n)
      : null
  );
  if ((!(e2 === null))) {
    return e2;
  } else if ((!(e2m === null))) {
    return e2m;
  } else if ((vecp(af) && al_truthy(xavA64CspEligErr(prep, af, cm, sm, bound, ov)))) {
    return xavA64CspEligErr(prep, af, cm, sm, bound, ov);
  } else if (al_truthy(xavA64CspSitesLoop(v, sp, 0n, n, nn, sm, 0n, cm, xavA64CspOrdinary(prep, af, cm)))) {
    return xavA64CspSitesLoop(v, sp, 0n, n, nn, sm, 0n, cm, xavA64CspOrdinary(prep, af, cm));
  } else if ((af === null)) {
    return xavA64CspTokens(prep, null, v, cm, sm, null, new Map(), new Map(), nn, fent, sp, new Map());
  } else {
    const [e3, dm, al] = xavA64CspDefsCheck(af, v, ov, bound, sp, ds, al_at(b, 1n), cm);
    if ((!(e3 === null))) {
      return e3;
    } else {
      return xavA64CspTokens(prep, af, v, cm, sm, b, bound, dm, nn, fent, sp, al);
    }
  }
}

/**
 * Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
 * whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
 * whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
 * their words alone (xav-a64-csp-stale).
 */
// local
function xavA64CspRawRoots(af: readonly unknown[], cm: ReadonlyMap<unknown, unknown>, ov: readonly unknown[], eqv: ReadonlyMap<unknown, unknown>, gcs: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  const li = xavA64CspLiveIn(af);
  const pf = al_map_fold(((a: ReadonlyMap<unknown, unknown>, nm: any, ty: any): ReadonlyMap<unknown, unknown> => {
    if (al_truthy(member(al_map_get_or(gcs, xavA64CspRoot(eqv, nm, 16n), null), [sym("b1"), sym("tag0")]))) {
      return mapPut(a, nm, true);
    } else {
      return a;
    }
  }), new Map(), al_at(af, 3n));
  return al_map_fold(((m: ReadonlyMap<unknown, unknown>, j: bigint, r: any): ReadonlyMap<unknown, unknown> => {
    const ow = (((j >= 0n) && (j < al_len(ov))) ? al_at(ov, j) : null);
    if ((vecp(ow) && (nth(2n, r) === 1n))) {
      const ty = xavListFold(
        ((t1: ReadonlyMap<unknown, unknown>, nm: any): ReadonlyMap<unknown, unknown> => {
          const rt = xavA64CspRoot(eqv, nm, 16n);
          if (al_equal(al_map_get_or(t1, rt, ""), "val")) {
            return t1;
          } else {
            return mapPut(t1, rt, al_map_get_or(al_at(af, 3n), nm, "val"));
          }
        }),
        new Map(),
        xavA64CspLiveAcross(af, li, al_at(ow, 0n), al_at(ow, 1n))
      );
      return mapPut(m, j, al_map_fold(((a: ReadonlyMap<unknown, unknown>, rt: any, t2: any): ReadonlyMap<unknown, unknown> => {
        if ((al_equal(t2, "val") &&
          (!(al_truthy(member(al_map_get_or(gcs, rt, null), [sym("b1"), sym("tag0")])))))) {
          return a;
        } else {
          return mapPut(a, rt, true);
        }
      }), pf, ty));
    } else {
      return m;
    }
  }), new Map(), cm);
}

/** The token abstract interpretation and its check pass (A-CSP-2..6) for one entry. */
// local
function xavA64CspTokens(prep: readonly unknown[], af: unknown, v: readonly unknown[], cm: ReadonlyMap<unknown, unknown>, sm: ReadonlyMap<unknown, unknown>, b: unknown, bound: ReadonlyMap<unknown, unknown>, dm: ReadonlyMap<unknown, unknown>, nn: bigint, fent: readonly unknown[], sp: readonly unknown[], al: ReadonlyMap<unknown, unknown>): string | null {
  const n = al_len(v);
  const ov = (vecp(b) ? al_at(b, 0n) : vec(...(xavA64CspNils(n, null))));
  const cfg = xavA64CspCfg(v, ((xavListLen(fent) >= 6n) ? nth(5n, fent) : null));
  const nb = al_len(al_at(cfg, 0n));
  const facts = al_map_fold(((m: ReadonlyMap<unknown, unknown>, j: bigint, r: any): ReadonlyMap<unknown, unknown> => {
    return mapPut(m, j, xavA64CspCallFact(af, r));
  }), new Map(), cm);
  const eqv = xavA64CspEqv(af, al);
  const gcs = xavA64CspGcNames(eqv, af);
  const cdm0 = xavA64CspCanonDefs((dm.has(-2n) ? mapDel(dm, -2n) : dm), eqv);
  const cdm = (vecp(af) ? xavA64CspDupValDefs(af, v, ov, eqv, cdm0, 0n, n) : cdm0);
  const cx0 = [
    cdm,
    facts,
    (vecp(af) ? al_at(af, 3n) : null),
    nn,
    new Map(),
    (vecp(af) ? xavA64CspRawRoots(af, cm, ov, eqv, gcs) : new Map()),
    gcs
  ];
  const li = (vecp(af) ? xavA64CspLiveIn(af) : null);
  const ax = [
    af,
    (vecp(af) ? xavA64CspParamRen(al_at(af, 4n), 0n, 0n, null, eqv) : null),
    ov,
    eqv,
    (vecp(b) ? al_at(b, 1n) : new Map()),
    v,
    al_map_get_or(dm, -2n, new Map()),
    (vecp(af) ? xavA64CspParamTc(al_at(af, 4n), 0n, 0n, 0n, null, eqv) : null),
    gcs,
    (vecp(af) ? xavA64CspConsts(af) : new Map()),
    li
  ];
  const bstart = (vecp(b) ? xavA64CspDupStarts(ov, 1n, n, xavA64CspBstarts(af, al_at(b, 1n))) : new Map());
  const fx0 = xavA64CspFix(v, cfg, cx0, ax, bstart, [0n], new Map(), new Map(), xavA64CspFixSweeps());
  const sg = (vecp(fx0) ? xavA64CspMoveNames(v, cfg, al_at(fx0, 0n), cx0, ax, bstart) : new Map());
  const cx = ((al_len(sg) === 0n) ? cx0 : mapPut(cx0, 4n, sg));
  const fx_2 = (
    (al_len(sg) === 0n)
      ? fx0
      : xavA64CspFix(v, cfg, cx, ax, bstart, [0n], new Map(), new Map(), xavA64CspFixSweeps())
  );
  const sites = (
    vecp(fx_2)
      ? al_map_fold(((acc: readonly unknown[], j: bigint, r: any): readonly unknown[] => {
        const ow = al_at(ov, j);
        if ((vecp(ow) && (nth(2n, r) === 1n))) {
          return cons(
            [
              j,
              al_at(ow, 0n),
              al_at(ow, 1n),
              xavA64CspHeldNames(xavA64CspStateAt(v, cfg, al_at(fx_2, 0n), cx, ax, bstart, j))
            ],
            acc
          );
        } else {
          return acc;
        }
      }), null, cm)
      : null
  );
  const watch = (
    vecp(af)
      ? xavA64CspWatches(af, li, al_at(b, 1n), al_at(b, 2n), sites, new Map(), eqv, v, al_at(ax, 9n), gcs)
      : new Map()
  );
  const k = [nn, xavA64CspProMap(v, 0n, n, null, -1n, -1n), v, cx, watch];
  if ((!vecp(fx_2))) {
    return "the token fixpoint does not converge";
  } else {
    return xavA64CspCheckBlks(v, cfg, al_at(fx_2, 0n), cx, ax, bstart, [
      nn,
      al_at(k, 1n),
      v,
      al_at(cx, 2n),
      watch,
      (vecp(af) ? al_at(ax, 8n) : new Map()),
      al_at(ax, 6n),
      (
        vecp(af)
          ? xavListFold(
            ((m: ReadonlyMap<unknown, unknown>, p: any): ReadonlyMap<unknown, unknown> => {
              return mapPut(m, xavA64CspRoot(eqv, head(p), 16n), true);
            }),
            new Map(),
            al_at(af, 4n)
          )
          : new Map()
      )
    ], 0n, nb);
  }
}

/**
 * Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
 * fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
 * computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
 */
// local
function xavA64CspMoveNames(v: readonly unknown[], cfg: readonly unknown[], ins: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return al_map_fold(((m: ReadonlyMap<unknown, unknown>, j: bigint, ws: any): ReadonlyMap<unknown, unknown> => {
    const op = head(al_at(v, j));
    const st = (
      al_truthy(member(
        op,
        [
          sym("mov-rr"),
          sym("fmov-dd"),
          sym("fmov-xd"),
          sym("fmov-dx"),
          sym("ldur-x"),
          sym("ldr-x"),
          sym("ldur-d"),
          sym("ldr-d")
        ]
      ))
        ? xavA64CspStateAt(v, cfg, ins, cx, ax, bstart, j)
        : null
    );
    const t0 = (
      (st === null)
        ? null
        : xavA64CspCopySrc(st, al_at(v, j), (pairp(ws) ? head(tail(head(ws))) : -1n))
    );
    if ((pairp(t0) && al_eq(head(t0), sym("i")) && pairp(ws))) {
      const jj = (tail(t0) >> 6n);
      return mapPut(m, jj, cons(cons(t0, head(head(ws))), al_map_get_or(m, jj, null)));
    } else {
      return m;
    }
  }), new Map(), al_at(cx, 0n));
}

/** The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached. */
// local
function xavA64CspStateAt(v: readonly unknown[], cfg: readonly unknown[], ins: readonly unknown[], cx: readonly unknown[], ax: readonly unknown[], bstart: ReadonlyMap<unknown, unknown>, j: bigint): unknown {
  const b = al_at(al_at(cfg, 2n), j);
  const s0 = ((b === null) ? null : al_at(ins, b));
  if ((s0 === null)) {
    return null;
  } else {
    return xavA64CspRunBlk(v, al_at(al_at(cfg, 0n), b), j, s0, cx, ax, bstart, al_at(al_at(cfg, 0n), b));
  }
}

/**
 * GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
 * value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
 * `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
 * too (xav-a64-csp-fxk-p).
 */
// local
function xavA64CspGcNames(eqv: ReadonlyMap<unknown, unknown>, af: unknown): ReadonlyMap<unknown, unknown> {
  if (vecp(af)) {
    return xavA64CspTag0Prop(
      af,
      eqv,
      xavA64CspEntryFixNames(
        af,
        eqv,
        0n,
        16n,
        xavListFold(
          ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
            return xavListFold(
              ((m2: ReadonlyMap<unknown, unknown>, pi: readonly unknown[]): ReadonlyMap<unknown, unknown> => {
                if ((pairp(nth(0n, pi)) &&
                  pairp(head(nth(0n, pi))) &&
                  ((al_equal(nth(1n, pi), "l.fix.word") && al_truthy(xavAirClausesHasAttrP(nth(3n, pi), "tag0"))) ||
                    al_truthy(xavA64CspAirTag0P(pi))))) {
                  return mapPut(m2, xavA64CspRoot(eqv, head(head(nth(0n, pi))), 16n), sym("tag0"));
                } else {
                  return m2;
                }
              }),
              m,
              al_at(b, 3n)
            );
          }),
          al_map_fold(((m: ReadonlyMap<unknown, unknown>, nm: string, x: any): ReadonlyMap<unknown, unknown> => {
            return mapPut(m, xavA64CspRoot(eqv, nm, 16n), sym("tag0"));
          }), al_map_fold(((m: ReadonlyMap<unknown, unknown>, nm: string, ty: any): ReadonlyMap<unknown, unknown> => {
            if (al_equal(ty, "b1")) {
              return mapPut(m, nm, sym("b1"));
            } else {
              return m;
            }
          }), xavA64CspValRoots(eqv, al_at(af, 3n)), al_at(af, 3n)), al_at(af, 11n)),
          al_at(af, 1n)
        )
      ),
      3n
    );
  } else {
    return new Map();
  }
}

/**
 * Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
 * `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
 */
// local
function xavA64CspValRoots(eqv: ReadonlyMap<unknown, unknown>, vt: unknown): ReadonlyMap<unknown, unknown> {
  if (mapp(vt)) {
    return al_map_fold(((m: ReadonlyMap<unknown, unknown>, nm: string, ty: any): ReadonlyMap<unknown, unknown> => {
      if (al_equal(ty, "val")) {
        return mapPut(m, xavA64CspRoot(eqv, nm, 16n), true);
      } else {
        return m;
      }
    }), new Map(), vt);
  } else {
    return new Map();
  }
}

/**
 * Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
 * `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
 * class root (xav-a64-csp-root) names its token.
 */
// local
function xavA64CspEqv(af: unknown, al: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((!vecp(af))) {
    return al;
  } else {
    return xavListFold(
      ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
        return xavListFold(
          ((m2: ReadonlyMap<unknown, unknown>, pi: any): ReadonlyMap<unknown, unknown> => {
            const vs = xavA64CspUses(pi, null);
            if ((pairp(nth(0n, pi)) &&
              (tail(nth(0n, pi)) === null) &&
              (xavListLen(vs) === 1n) &&
              (al_truthy(xavA64CspCopyOpP(nth(1n, pi))) ||
                (al_equal(nth(1n, pi), "l.fix.word") && al_truthy(xavAirClausesHasAttrP(nth(3n, pi), "tag0")))))) {
              return mapPut(m2, head(head(nth(0n, pi))), head(vs));
            } else {
              return m2;
            }
          }),
          m,
          al_at(b, 3n)
        );
      }),
      al,
      al_at(af, 1n)
    );
  }
}

/**
 * Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
 * anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
 * weak token proves availability but carries no type), ROOT the name's identity-class root.
 */
// local
function xavA64CspCanonDefs(dm: ReadonlyMap<unknown, unknown>, eqv: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return al_map_fold(((m: ReadonlyMap<unknown, unknown>, j: bigint, ws: any): ReadonlyMap<unknown, unknown> => {
    return mapPut(m, j, xavListFold(
      ((a: readonly unknown[], w: any): readonly unknown[] => {
        return cons(
          cons(
            cons((al_truthy(nth(2n, w)) ? sym("v") : sym("w")), xavA64CspRoot(eqv, nth(0n, w), 16n)),
            cons(nth(1n, w), al_equal(xavA64CspRoot(eqv, nth(0n, w), 16n), nth(0n, w)))
          ),
          a
        );
      }),
      null,
      ws
    ));
  }), new Map(), dm);
}

/**
 * True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
 * position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
 * this position, computes the next instruction's result: the binding is then weak).
 */
// local
function xavA64CspInOwnP(hm: ReadonlyMap<unknown, unknown>, ds: readonly unknown[], j: bigint): boolean {
  const h = al_map_get_or(hm, xavA64CspPk(nth(0n, ds), nth(1n, ds)), null);
  const h2 = al_map_get_or(hm, xavA64CspPk(nth(0n, ds), al_wrap((nth(1n, ds) + 1n))), null);
  return (
    pairp(h) &&
    (
      al_bool((j >= nth(0n, h))) &&
      (al_bool((j < nth(1n, h))) && al_bool((!(pairp(h2) && (nth(0n, h2) === nth(1n, h2))))))
    )
  );
}

/** True when some value of the live set `live` has `nm` as its alias root. */
// local
function xavA64CspLiveRootP(live: ReadonlyMap<unknown, unknown>, al: ReadonlyMap<unknown, unknown>, nm: string): boolean {
  return al_map_fold(((acc: boolean, k: string, x: any): boolean => {
    return (al_truthy(acc) ? acc : al_equal(xavA64CspRoot(al, k, 16n), nm));
  }), null, live);
}

/**
 * `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
 * AIR call, all eight of each otherwise) and whether the call is a safepoint.
 */
// local
function xavA64CspCallFact(af: unknown, r: readonly unknown[]): readonly unknown[] {
  const o = nth(1n, r);
  if ((vecp(af) && al_equal(xavA64CspHead(o), "air"))) {
    const pi = xavA64CspAirIns(af, nth(1n, o), nth(2n, o));
    if ((pairp(pi) && (xavListLen(nth(0n, pi)) <= 1n))) {
      return [1n, 1n, al_bool((nth(2n, r) === 1n))];
    } else {
      return [8n, 8n, al_bool((nth(2n, r) === 1n))];
    }
  } else {
    return [8n, 8n, al_bool((nth(2n, r) === 1n))];
  }
}

/** Root of value name `nm` through the alias map `al` (at most 16 steps). */
// local
function xavA64CspRoot(al: ReadonlyMap<unknown, unknown>, nm: string, k: bigint): string {
  if (((k <= 0n) || (!al.has(nm)))) {
    return nm;
  } else {
    return xavA64CspRoot(al, (al.get(nm) ?? null), al_wrap((k - 1n)));
  }
}

/**
 * `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
 * predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
 * edge renames apply there, a pass placed the copy after other code without a label).
 */
// local
function xavA64CspDupStarts(ov: readonly unknown[], j: bigint, n: bigint, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((j >= n)) {
    return m;
  } else {
    const o = al_at(ov, j);
    const p = al_at(ov, al_wrap((j - 1n)));
    return xavA64CspDupStarts(ov, al_wrap((j + 1n)), n, (
      (vecp(o) &&
        al_equal(al_at(o, 2n), "dup") &&
        (!(vecp(p) && al_equal(al_at(p, 2n), "dup") && (al_at(p, 0n) === al_at(o, 0n)))) &&
        (!m.has(j)))
        ? mapPut(m, j, al_at(o, 0n))
        : m
    ));
  }
}

/** Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass). */
// local
function xavA64CspBstarts(af: readonly unknown[], hm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return xavListFold(
    ((m: ReadonlyMap<unknown, unknown>, b: any): ReadonlyMap<unknown, unknown> => {
      const bid = al_at(b, 0n);
      const h0 = al_map_get_or(hm, xavA64CspPk(bid, 0n), null);
      const ht = al_map_get_or(hm, xavA64CspPk(bid, al_len(al_at(b, 6n))), null);
      if ((pairp(h0) && pairp(ht) && (nth(0n, h0) < nth(1n, ht)) && (!(m.has(nth(0n, h0)))))) {
        return mapPut(m, nth(0n, h0), bid);
      } else {
        return m;
      }
    }),
    new Map(),
    al_at(af, 1n)
  );
}

/**
 * Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
 * safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
 * entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
 */
export function xavA64CspCheck(fent: readonly unknown[], imap: unknown, cfg: unknown, lmod: unknown): [boolean, string] {
  if ((!(xavListLen(fent) === 7n))) {
    return [true, "OK"];
  } else {
    const prep = (
      (vecp(lmod) && (al_len(lmod) > 1n) && al_eq(al_at(lmod, 0n), sym("csp-prep")))
        ? lmod
        : xavA64CspPrep(lmod, null, null)
    );
    const ev = nth(6n, fent);
    if ((al_truthy(al_at(prep, 4n)) &&
      pairp(ev) &&
      (xavListLen(ev) >= 3n) &&
      al_equal(xavA64CspFindSec(tail(tail(ev)), null), "evidence lacks its (csp-v1 ...) section"))) {
      return [true, "OK"];
    } else {
      const err = xavA64CspCheckEv(prep, fent, ev, (vecp(imap) ? imap : vec(...(nth(4n, fent)))));
      if ((err === null)) {
        return [true, "OK"];
      } else {
        return [null, (al_str(nth(0n, fent)) + ": [A-CSP] " + err)];
      }
    }
  }
}

