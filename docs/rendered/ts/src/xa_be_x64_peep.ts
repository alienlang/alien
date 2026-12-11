// [Alien pure view (ts) | 157 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Lookup integer key `k` in peephole alist `al`, returning its cdr or nil. */
export function xaBeX64PeepAlGet(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === k)) {
    return tail(head(al));
  } else {
    return xaBeX64PeepAlGet(k, tail(al));
  }
}

/** Return true if GPR `r` appears as destination or source in register-copy alist `al`. */
export function xaBeX64PeepAlHasCopyP(r: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (((head(head(al)) === r) || (tail(head(al)) === r))) {
    return true;
  } else {
    return xaBeX64PeepAlHasCopyP(r, tail(al));
  }
}

/** Tail-recursively filter register-copy cache entries involving GPR `r`. */
export function xaBeX64PeepAlDelCopyLoop(r: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    return xaBeX64PeepAlDelCopyLoop(r, tail(al), (((head(p) === r) || (tail(p) === r)) ? acc : cons(p, acc)));
  }
}

/** Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent). */
export function xaBeX64PeepAlDelCopy(r: unknown, al: unknown, acc: unknown): unknown {
  if (((acc === null) && (!(al_truthy(xaBeX64PeepAlHasCopyP(r, al)))))) {
    return al;
  } else {
    return xaBeX64PeepAlDelCopyLoop(r, al, acc);
  }
}

/** Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`. */
export function xaBeX64PeepAlHasAndP(r: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (((head(head(al)) === r) || (head(tail(head(al))) === r))) {
    return true;
  } else {
    return xaBeX64PeepAlHasAndP(r, tail(al));
  }
}

/** Tail-recursively filter cached `and`-mask facts involving GPR `r`. */
export function xaBeX64PeepAlDelAndLoop(r: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    return xaBeX64PeepAlDelAndLoop(r, tail(al), (((head(p) === r) || (head(tail(p)) === r)) ? acc : cons(p, acc)));
  }
}

/** Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent). */
export function xaBeX64PeepAlDelAnd(r: unknown, al: unknown, acc: unknown): unknown {
  if (((acc === null) && (!(al_truthy(xaBeX64PeepAlHasAndP(r, al)))))) {
    return al;
  } else {
    return xaBeX64PeepAlDelAndLoop(r, al, acc);
  }
}

/** Return true if any stack-slot cache entry currently maps to GPR `r`. */
export function xaBeX64PeepAlHasSlotRegP(r: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((tail(head(al)) === r)) {
    return true;
  } else {
    return xaBeX64PeepAlHasSlotRegP(r, tail(al));
  }
}

/** Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`. */
export function xaBeX64PeepAlDelSlotRegLoop(r: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    return xaBeX64PeepAlDelSlotRegLoop(r, tail(al), ((tail(p) === r) ? acc : cons(p, acc)));
  }
}

/** Find another live GPR aliased to `r` in copy alist `cm`, or -1. */
// local
function xaBeX64PeepCopyPeer(r: unknown, cm: unknown): unknown {
  if ((cm === null)) {
    return -1n;
  } else if ((head(head(cm)) === r)) {
    return tail(head(cm));
  } else if ((tail(head(cm)) === r)) {
    return head(head(cm));
  } else {
    return xaBeX64PeepCopyPeer(r, tail(cm));
  }
}

/** Rewrite stack-slot entries cached in `r` to peer GPR `p`. */
// local
function xaBeX64PeepAlXferSlotLoop(r: unknown, p: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const e = head(al);
    return xaBeX64PeepAlXferSlotLoop(r, p, tail(al), cons(((tail(e) === r) ? cons(head(e), p) : e), acc));
  }
}

/** Transfer stack-slot entries cached in `r` to a live copy peer in `cm`, else drop them (zero-alloc when absent). */
// local
function xaBeX64PeepAlXferSlotReg(r: unknown, cm: unknown, sm: unknown): unknown {
  if (((sm === null) || (!(al_truthy(xaBeX64PeepAlHasSlotRegP(r, sm)))))) {
    return sm;
  } else {
    const p = ((cm === null) ? -1n : xaBeX64PeepCopyPeer(r, cm));
    if (((p >= 0n) && (!(p === 4n)) && (!(p === 5n)))) {
      return xaBeX64PeepAlXferSlotLoop(r, p, sm, null);
    } else {
      return xaBeX64PeepAlDelSlotRegLoop(r, sm, null);
    }
  }
}

/** Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent). */
export function xaBeX64PeepAlDelSlotReg(r: unknown, al: unknown, acc: unknown): unknown {
  if (((acc === null) && (!(al_truthy(xaBeX64PeepAlHasSlotRegP(r, al)))))) {
    return al;
  } else {
    return xaBeX64PeepAlDelSlotRegLoop(r, al, acc);
  }
}

/** Return true if frame offset `off` is present in stack-slot cache `al`. */
export function xaBeX64PeepAlHasSlotOffP(off: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === off)) {
    return true;
  } else {
    return xaBeX64PeepAlHasSlotOffP(off, tail(al));
  }
}

/** Tail-recursively filter the stack-slot cache entry for frame offset `off`. */
export function xaBeX64PeepAlDelSlotOffLoop(off: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    return xaBeX64PeepAlDelSlotOffLoop(off, tail(al), ((head(p) === off) ? acc : cons(p, acc)));
  }
}

/** Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent). */
export function xaBeX64PeepAlDelSlotOff(off: unknown, al: unknown, acc: unknown): unknown {
  if (((acc === null) && (!(al_truthy(xaBeX64PeepAlHasSlotOffP(off, al)))))) {
    return al;
  } else {
    return xaBeX64PeepAlDelSlotOffLoop(off, al, acc);
  }
}

/** Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`. */
export function xaBeX64PeepAlDelSlotOverlap(off: unknown, w: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    const k = head(p);
    if (((al_wrap((k + w)) > off) && (k < al_wrap((off + w))))) {
      return xaBeX64PeepAlDelSlotOverlap(off, w, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelSlotOverlap(off, w, tail(al), cons(p, acc));
    }
  }
}

/**
 * Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
 * (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
 */
export function xaBeX64PeepSkipUnrefLbls(xs: unknown, refM: unknown): unknown {
  if ((pairp(xs) &&
    (head(head(xs)) === 0n) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(xs)))) &&
    (!(head(refM).has(nth(1n, head(xs))))))) {
    return xaBeX64PeepSkipUnrefLbls(tail(xs), refM);
  } else {
    return xs;
  }
}

/** Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string). */
export function xaBeX64PeepLocalLblP(lbl: unknown): unknown {
  return (
    numberp(lbl) ||
    (
      stringp(lbl) &&
      (
        al_bool((al_len(lbl) >= 2n)) &&
        (al_bool((al_at(lbl, 0n) === 46n)) && al_bool((al_at(lbl, 1n) === 76n)))
      )
    )
  );
}

/** Record a predecessor fact once. Any disagreement (including an unknown input) is absorbing. */
// local
function xaBeX64PeepNotePred(m: unknown, lbl: unknown, fact: unknown): unknown {
  const old = (m.get(lbl) ?? null);
  if (al_eq(old, sym("bad"))) {
    return m;
  } else if ((old === null)) {
    return mapPut(m, lbl, fact);
  } else if (al_equal(old, fact)) {
    return m;
  } else {
    return mapPut(m, lbl, sym("bad"));
  }
}

/** A single predecessor can supply either a slot store or a register copy, never both. */
// local
function xaBeX64PeepPredFact(ins: unknown): unknown {
  if ((ins === null)) {
    return sym("bad");
  } else if (((head(ins) === 3n) &&
    (head(tail(ins)) === 5n) &&
    (nth(2n, ins) < 0n) &&
    (!(nth(3n, ins) === 5n)))) {
    return cons(sym("slot"), cons(nth(2n, ins), nth(3n, ins)));
  } else if ((head(ins) === 1n)) {
    const d = head(tail(ins));
    const src = nth(2n, ins);
    if (((d === src) || (d === 4n) || (d === 5n) || (src === 4n) || (src === 5n))) {
      return sym("bad");
    } else {
      return cons(sym("copy"), cons(d, src));
    }
  } else {
    return sym("bad");
  }
}

/**
 * Collect refs, flags, back edges, and a uniform predecessor fact for each local target.
 * A target with mixed or unknown inputs gets no fact, just as with separate store/copy tables.
 * The labels already passed live in a bit table over the span of the fixnum labels `xs` defines when `seen` starts
 * empty and the span is at most 65536 (`xa-be-x64-peep-label-info-bs`), else in the `seen` map.
 */
export function xaBeX64PeepLabelInfoR2(xs: unknown, refM: unknown, flagM: unknown, seen: unknown, backM: unknown, predM: unknown, prevIns: unknown): unknown {
  const rg = ((al_len(seen) === 0n) ? xaBeX64PeepDefLblSpan(xs, 0n, 0n, null) : null);
  if (((rg === null) || (al_wrap((tail(rg) - head(rg))) > 65535n))) {
    return xaBeX64PeepLabelInfoM(xs, refM, flagM, seen, backM, predM, prevIns);
  } else {
    return xaBeX64PeepLabelInfoBs(xs, refM, flagM, new Array(al_idx(al_wrap((al_wrap((tail(rg) - head(rg))) + 1n)))).fill(0n), head(rg), tail(rg), seen, backM, predM, prevIns);
  }
}

/** `(lo . hi)` of the fixnum labels that label instructions of `xs` define, or nil when there are none. */
export function xaBeX64PeepDefLblSpan(xs: unknown, lo: unknown, hi: unknown, found: unknown): unknown {
  if ((xs === null)) {
    if (al_truthy(found)) {
      return cons(lo, hi);
    } else {
      return null;
    }
  } else {
    const ins = head(xs);
    if (((head(ins) === 0n) && numberp(head(tail(ins))))) {
      const l = head(tail(ins));
      if (al_truthy(found)) {
        return xaBeX64PeepDefLblSpan(tail(xs), ((l < lo) ? l : lo), ((l > hi) ? l : hi), true);
      } else {
        return xaBeX64PeepDefLblSpan(tail(xs), l, l, true);
      }
    } else {
      return xaBeX64PeepDefLblSpan(tail(xs), lo, hi, found);
    }
  }
}

/**
 * xa-be-x64-peep-label-info-m with the passed fixnum labels `lo..hi` marked in slot `l - lo` of `sb`, filled in place
 * (other labels go to the `seen` map).
 */
// local
/** @unique sb: !i64-vec */
function xaBeX64PeepLabelInfoBs(xs: unknown, refM: unknown, flagM: unknown, sb: bigint[], lo: bigint, hi: bigint, seen: unknown, backM: unknown, predM: unknown, prevIns: unknown): unknown {
  if ((xs === null)) {
    return [refM, flagM, backM, predM];
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = head(tail(ins));
        const inP = (numberp(l) && (al_bool((l >= lo)) && al_bool((l <= hi))));
        return xaBeX64PeepLabelInfoBs(rest, refM, (al_truthy(xaBeX64PeepFlagsDeadNextP(rest, null, 8n)) ? mapPut(flagM, l, true) : flagM), (al_truthy(inP) ? i64VecSet(sb, al_wrap((l - lo)), 1n) : sb), lo, hi, (al_truthy(inP) ? seen : mapPut(seen, l, true)), backM, predM, null);
      }
      case 51n:
      case 191n:
      {
        return xaBeX64PeepLabelInfoBs(rest, refM, flagM, sb, lo, hi, seen, backM, predM, prevIns);
      }
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      {
        const jcc = al_bool((op <= 6n));
        const l = (al_truthy(jcc) ? nth(2n, ins) : head(tail(ins)));
        const pred1 = (
          al_truthy(xaBeX64PeepLocalLblP(l))
            ? xaBeX64PeepNotePred(predM, l, (al_truthy(jcc) ? sym("bad") : xaBeX64PeepPredFact(prevIns)))
            : predM
        );
        const seenP = (
          (numberp(l) && (l >= lo) && (l <= hi))
            ? al_bool((al_vec_ref(sb, al_wrap((l - lo))) === 1n))
            : al_bool(seen.has(l))
        );
        return xaBeX64PeepLabelInfoBs(rest, (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, sb, lo, hi, seen, (al_truthy(seenP) ? mapPut(backM, l, true) : backM), pred1, null);
      }
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      {
        const l = ((op <= 16n) ? nth(2n, ins) : head(tail(ins)));
        const pred1 = (al_truthy(xaBeX64PeepLocalLblP(l)) ? xaBeX64PeepNotePred(predM, l, sym("bad")) : predM);
        return xaBeX64PeepLabelInfoBs(rest, (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, sb, lo, hi, seen, mapPut(backM, l, true), pred1, null);
      }
      default:
      {
        return xaBeX64PeepLabelInfoBs(rest, refM, flagM, sb, lo, hi, seen, backM, predM, ins);
      }
    }
  }
}

/** xa-be-x64-peep-label-info-r2 with every passed label in the `seen` map. */
// local
function xaBeX64PeepLabelInfoM(xs: unknown, refM: unknown, flagM: unknown, seen: unknown, backM: unknown, predM: unknown, prevIns: unknown): unknown {
  if ((xs === null)) {
    return [refM, flagM, backM, predM];
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = head(tail(ins));
        return xaBeX64PeepLabelInfoM(rest, refM, (al_truthy(xaBeX64PeepFlagsDeadNextP(rest, null, 8n)) ? mapPut(flagM, l, true) : flagM), mapPut(seen, l, true), backM, predM, null);
      }
      case 51n:
      case 191n:
      {
        return xaBeX64PeepLabelInfoM(rest, refM, flagM, seen, backM, predM, prevIns);
      }
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      {
        const jcc = al_bool((op <= 6n));
        const l = (al_truthy(jcc) ? nth(2n, ins) : head(tail(ins)));
        const pred1 = (
          al_truthy(xaBeX64PeepLocalLblP(l))
            ? xaBeX64PeepNotePred(predM, l, (al_truthy(jcc) ? sym("bad") : xaBeX64PeepPredFact(prevIns)))
            : predM
        );
        return xaBeX64PeepLabelInfoM(rest, (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, (seen.has(l) ? mapPut(backM, l, true) : backM), pred1, null);
      }
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      {
        const l = ((op <= 16n) ? nth(2n, ins) : head(tail(ins)));
        const pred1 = (al_truthy(xaBeX64PeepLocalLblP(l)) ? xaBeX64PeepNotePred(predM, l, sym("bad")) : predM);
        return xaBeX64PeepLabelInfoM(rest, (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, mapPut(backM, l, true), pred1, null);
      }
      default:
      {
        return xaBeX64PeepLabelInfoM(rest, refM, flagM, seen, backM, predM, ins);
      }
    }
  }
}

/**
 * Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
 * targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
 */
export function xaBeX64PeepLabelInfoEx(xs: unknown, refM: unknown, flagM: unknown, seen: unknown, backM: unknown): unknown {
  const r = xaBeX64PeepLabelInfoR2(xs, refM, flagM, seen, backM, new Map(), null);
  return [nth(0n, r), nth(1n, r), nth(2n, r)];
}

/** Collect referenced labels and independently prove which label entries discard incoming flags. */
export function xaBeX64PeepLabelInfo(xs: unknown, refM: unknown, flagM: unknown): unknown {
  const r = xaBeX64PeepLabelInfoEx(xs, refM, flagM, new Map(), new Map());
  return cons(nth(0n, r), nth(1n, r));
}

/** Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r. */
export function xaBeX64PeepCopyRoot(r: unknown, copyM: unknown, fuel: unknown): unknown {
  if (((copyM === null) || (fuel <= 0n))) {
    return r;
  } else {
    const hit = xaBeX64PeepAlGet(r, copyM);
    if ((hit === null)) {
      return r;
    } else {
      return xaBeX64PeepCopyRoot(hit, copyM, al_wrap((fuel - 1n)));
    }
  }
}

/**
 * Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
 * Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
 * (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
 */
export function xaBeX64PeepSubstIns(ins: unknown, copyM: unknown): unknown {
  if ((copyM === null)) {
    return ins;
  } else {
    const op = head(ins);
    switch (op) {
      case 1n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [1n, d, s1];
        }
      }
      case 10n:
      case 13n:
      {
        const r = nth(1n, ins);
        const r1 = xaBeX64PeepCopyRoot(r, copyM, 4n);
        if ((r1 === r)) {
          return ins;
        } else {
          return [op, r1, nth(2n, ins)];
        }
      }
      case 22n:
      case 28n:
      {
        const a = nth(1n, ins);
        const b = nth(2n, ins);
        const a1 = xaBeX64PeepCopyRoot(a, copyM, 4n);
        const b1 = xaBeX64PeepCopyRoot(b, copyM, 4n);
        if (((a1 === a) && (b1 === b))) {
          return ins;
        } else {
          return [op, a1, b1];
        }
      }
      case 2n:
      case 14n:
      case 38n:
      case 135n:
      case 143n:
      case 245n:
      {
        const b = nth(2n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        if ((b1 === b)) {
          return ins;
        } else {
          return [op, nth(1n, ins), b1, nth(3n, ins)];
        }
      }
      case 3n:
      case 39n:
      case 136n:
      case 144n:
      {
        const b = nth(1n, ins);
        const v = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if (((b1 === b) && (v1 === v))) {
          return ins;
        } else {
          return [op, b1, nth(2n, ins), v1];
        }
      }
      case 148n:
      {
        const b = nth(2n, ins);
        const idx = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        if (((b1 === b) && (i1 === idx))) {
          return ins;
        } else {
          return [148n, nth(1n, ins), b1, i1, nth(4n, ins), nth(5n, ins)];
        }
      }
      case 40n:
      case 42n:
      case 44n:
      case 187n:
      case 120n:
      case 246n:
      case 247n:
      {
        const b = nth(2n, ins);
        const idx = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        if (((b1 === b) && (i1 === idx))) {
          return ins;
        } else {
          const t4 = tail(tail(tail(tail(ins))));
          if (pairp(t4)) {
            return [op, nth(1n, ins), b1, i1, head(t4)];
          } else {
            return [op, nth(1n, ins), b1, i1];
          }
        }
      }
      case 41n:
      case 43n:
      case 45n:
      case 188n:
      case 248n:
      {
        const b = nth(1n, ins);
        const idx = nth(2n, ins);
        const v = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if (((b1 === b) && (i1 === idx) && (v1 === v))) {
          return ins;
        } else {
          const t4 = tail(tail(tail(tail(ins))));
          if (pairp(t4)) {
            return [op, b1, i1, v1, head(t4)];
          } else {
            return [op, b1, i1, v1];
          }
        }
      }
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 27n:
      case 37n:
      case 56n:
      case 69n:
      case 78n:
      case 189n:
      case 79n:
      case 92n:
      case 139n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        if (((op === 27n) && (d === s))) {
          return ins;
        } else {
          const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
          if ((s1 === s)) {
            return ins;
          } else {
            return [op, d, s1];
          }
        }
      }
      case 77n:
      {
        const s = nth(2n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [77n, nth(1n, ins), s1, nth(3n, ins)];
        }
      }
      case 76n:
      {
        const s = nth(3n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [76n, nth(1n, ins), nth(2n, ins), s1];
        }
      }
      case 145n:
      {
        const s = nth(3n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [145n, nth(1n, ins), nth(2n, ins), s1];
        }
      }
      case 71n:
      {
        const v = nth(2n, ins);
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if ((v1 === v)) {
          return ins;
        } else {
          return [71n, nth(1n, ins), v1];
        }
      }
      case 17n:
      {
        const v = nth(2n, ins);
        const v0 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        const v1 = ((v0 === 11n) ? v : v0);
        if ((v1 === v)) {
          return ins;
        } else {
          return [17n, nth(1n, ins), v1];
        }
      }
      default:
      {
        return ins;
      }
    }
  }
}

/** Preserve a non-nested base flag fact (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across a flag-free def of GPR `d`. */
export function xaBeX64PeepBaseFlagsOnDef(lf: unknown, d: unknown): unknown {
  if (((lf === null) || al_eq(head(lf), sym("logic")))) {
    return null;
  } else {
    switch (head(lf)) {
      case sym("cmp-ri"):
      case sym("test-ri"):
      {
        if ((nth(1n, lf) === d)) {
          return null;
        } else {
          return lf;
        }
      }
      case sym("cmp-rr"):
      case sym("test-rr"):
      {
        if (((nth(1n, lf) === d) || (nth(2n, lf) === d))) {
          return null;
        } else {
          return lf;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`/`setcc`) across flag-free defs that do not
 * modify any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
 */
export function xaBeX64PeepFlagsOnDef(lastFlags: unknown, d: unknown): unknown {
  if (((lastFlags === null) || al_eq(head(lastFlags), sym("logic")))) {
    return null;
  } else if (al_eq(head(lastFlags), sym("setcc"))) {
    const b1 = xaBeX64PeepBaseFlagsOnDef(nth(1n, lastFlags), d);
    if ((nth(2n, lastFlags) === d)) {
      return b1;
    } else {
      return [sym("setcc"), b1, nth(2n, lastFlags), nth(3n, lastFlags)];
    }
  } else {
    return xaBeX64PeepBaseFlagsOnDef(lastFlags, d);
  }
}

/** Upsert `(r . v)` into `const-m`, removing any prior binding for `r` (and skipping rsp/rbp). */
export function xaBeX64PeepConstSet(r: unknown, v: unknown, constM: unknown): unknown {
  if (((r === 4n) || (r === 5n))) {
    return constM;
  } else {
    return cons(cons(r, v), ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null)));
  }
}

/** Statically evaluate `(5 cc tgt)` against `last-flags` and `const-m`; returns `'taken`, `'not-taken`, or nil. */
export function xaBeX64PeepStaticJcc(cc: unknown, lastFlags: unknown, constM: unknown): unknown {
  const lf = (((lastFlags === null) || (constM === null)) ? null : (al_eq(head(lastFlags), sym("setcc")) ? nth(1n, lastFlags) : lastFlags));
  if ((lf === null)) {
    return null;
  } else {
    const tag = head(lf);
    if (((al_eq(tag, sym("test-rr")) && (nth(1n, lf) === nth(2n, lf))) || al_eq(tag, sym("logic")))) {
      const k = xaBeX64PeepAlGet((al_eq(tag, sym("logic")) ? tail(lf) : nth(1n, lf)), constM);
      if ((k === null)) {
        return null;
      } else if (al_equal(k, 0n)) {
        switch (cc) {
          case "e":
          {
            return sym("taken");
          }
          case "ne":
          {
            return sym("not-taken");
          }
          default:
          {
            return null;
          }
        }
      } else if ((al_eq(k, sym("nz")) || (numberp(k) && (!(al_equal(k, 0n)))))) {
        switch (cc) {
          case "e":
          {
            return sym("not-taken");
          }
          case "ne":
          {
            return sym("taken");
          }
          default:
          {
            return null;
          }
        }
      } else {
        return null;
      }
    } else if (al_eq(tag, sym("cmp-ri"))) {
      const imm = nth(2n, lf);
      const k = xaBeX64PeepAlGet(nth(1n, lf), constM);
      if ((al_eq(k, sym("nz")) && al_equal(imm, 0n))) {
        switch (cc) {
          case "e":
          {
            return sym("not-taken");
          }
          case "ne":
          {
            return sym("taken");
          }
          default:
          {
            return null;
          }
        }
      } else if ((numberp(k) && al_truthy(xaBeX64I32Fits(k)) && al_truthy(xaBeX64I32Fits(imm)))) {
        switch (cc) {
          case "e":
          {
            if (al_equal(k, imm)) {
              return sym("taken");
            } else {
              return sym("not-taken");
            }
          }
          case "ne":
          {
            if (al_equal(k, imm)) {
              return sym("not-taken");
            } else {
              return sym("taken");
            }
          }
          case "l":
          {
            if ((k < imm)) {
              return sym("taken");
            } else {
              return sym("not-taken");
            }
          }
          case "le":
          {
            if ((k <= imm)) {
              return sym("taken");
            } else {
              return sym("not-taken");
            }
          }
          case "g":
          {
            if ((k > imm)) {
              return sym("taken");
            } else {
              return sym("not-taken");
            }
          }
          case "ge":
          {
            if ((k >= imm)) {
              return sym("taken");
            } else {
              return sym("not-taken");
            }
          }
          default:
          {
            return null;
          }
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Refine `const-m` along the taken and fallthrough edges of `(5 cc tgt)` using `last-flags` (`cmp-ri`, `test-rr`,
 * `logic`, and `setcc+movzx` boolean flags); returns `(cons taken-const-m fall-const-m)`.
 */
export function xaBeX64PeepBranchConsts(cc: unknown, lastFlags: unknown, constM: unknown): unknown {
  if ((lastFlags === null)) {
    return cons(constM, constM);
  } else {
    const isSc = al_eq(head(lastFlags), sym("setcc"));
    const baseLf = (al_truthy(isSc) ? nth(1n, lastFlags) : lastFlags);
    const inv = xaBeX64InvertCc(cc);
    const tk0 = (
      al_truthy(isSc)
        ? (() => {
          const sr = nth(2n, lastFlags);
          const scc = nth(3n, lastFlags);
          if (al_equal(cc, scc)) {
            return xaBeX64PeepConstSet(sr, 1n, constM);
          } else if (al_equal(inv, scc)) {
            return xaBeX64PeepConstSet(sr, 0n, constM);
          } else {
            return constM;
          }
        })()
        : constM
    );
    const fl0 = (
      al_truthy(isSc)
        ? (() => {
          const sr = nth(2n, lastFlags);
          const scc = nth(3n, lastFlags);
          if (al_equal(cc, scc)) {
            return xaBeX64PeepConstSet(sr, 0n, constM);
          } else if (al_equal(inv, scc)) {
            return xaBeX64PeepConstSet(sr, 1n, constM);
          } else {
            return constM;
          }
        })()
        : constM
    );
    if ((baseLf === null)) {
      return cons(tk0, fl0);
    } else {
      const tag = head(baseLf);
      if (al_eq(tag, sym("cmp-ri"))) {
        const r = nth(1n, baseLf);
        const imm = nth(2n, baseLf);
        if (al_equal(cc, "e")) {
          return cons(
            xaBeX64PeepConstSet(r, imm, tk0),
            (al_equal(imm, 0n) ? xaBeX64PeepConstSet(r, sym("nz"), fl0) : fl0)
          );
        } else if (al_equal(cc, "ne")) {
          return cons(
            (al_equal(imm, 0n) ? xaBeX64PeepConstSet(r, sym("nz"), tk0) : tk0),
            xaBeX64PeepConstSet(r, imm, fl0)
          );
        } else {
          return cons(tk0, fl0);
        }
      } else if (((al_eq(tag, sym("test-rr")) && (nth(1n, baseLf) === nth(2n, baseLf))) ||
        al_eq(tag, sym("logic")))) {
        const r = (al_eq(tag, sym("logic")) ? tail(baseLf) : nth(1n, baseLf));
        if (al_equal(cc, "e")) {
          return cons(xaBeX64PeepConstSet(r, 0n, tk0), xaBeX64PeepConstSet(r, sym("nz"), fl0));
        } else if (al_equal(cc, "ne")) {
          return cons(xaBeX64PeepConstSet(r, sym("nz"), tk0), xaBeX64PeepConstSet(r, 0n, fl0));
        } else {
          return cons(tk0, fl0);
        }
      } else {
        return cons(tk0, fl0);
      }
    }
  }
}

/**
 * Drop a dead `cmp`/`test` immediately at the head of reversed `acc` after folding a statically not-taken `jcc`,
 * provided RFLAGS is dead in `r1`.
 */
export function xaBeX64PeepTrimDeadCmp(acc: unknown, r1: unknown, flagM: unknown): unknown {
  if ((pairp(acc) &&
    al_truthy((() => {
      const op0 = head(head(acc));
      return (
        al_bool((op0 === 10n)) ||
        (al_bool((op0 === 13n)) || (al_bool((op0 === 22n)) || al_bool((op0 === 28n))))
      );
    })()) &&
    al_truthy(xaBeX64PeepFlagsDeadNextP(r1, flagM, 12n)))) {
    return tail(acc);
  } else {
    return acc;
  }
}

/** Skip unreachable straight-line non-label instructions immediately following a statically folded unconditional jump. */
export function xaBeX64PeepSkipDeadToLbl(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 0n)) {
    return xs;
  } else {
    return xaBeX64PeepSkipDeadToLbl(tail(xs));
  }
}

/**
 * Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
 * Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
 */
export function xaBeX64PeepFlagSinkP(op: unknown): unknown {
  switch (op) {
    case 9n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 21n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 31n:
    case 32n:
    case 33n:
    case 59n:
    case 60n:
    case 69n:
    case 91n:
    case 163n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Allow straight-line copies and address calculations between a zero and its flag overwrite. */
export function xaBeX64PeepFlagTranspP(op: unknown): unknown {
  switch (op) {
    case 0n:
    case 1n:
    case 2n:
    case 3n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 17n:
    case 18n:
    case 19n:
    case 20n:
    case 34n:
    case 35n:
    case 36n:
    case 38n:
    case 39n:
    case 40n:
    case 41n:
    case 42n:
    case 43n:
    case 44n:
    case 187n:
    case 45n:
    case 188n:
    case 51n:
    case 191n:
    case 56n:
    case 70n:
    case 71n:
    case 245n:
    case 246n:
    case 247n:
    case 248n:
    case 79n:
    case 80n:
    case 81n:
    case 92n:
    case 93n:
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 114n:
    case 115n:
    case 120n:
    case 135n:
    case 136n:
    case 141n:
    case 142n:
    case 143n:
    case 144n:
    case 145n:
    case 148n:
    case 150n:
    case 151n:
    case 152n:
    case 168n:
    case 180n:
    case 181n:
    case 192n:
    case 193n:
    case 194n:
    case 195n:
    case 196n:
    case 197n:
    case 198n:
    case 199n:
    case 200n:
    case 201n:
    case 202n:
    case 203n:
    case 204n:
    case 205n:
    case 206n:
    case 208n:
    case 209n:
    case 210n:
    case 211n:
    case 212n:
    case 213n:
    case 214n:
    case 215n:
    case 216n:
    case 217n:
    case 218n:
    case 219n:
    case 220n:
    case 221n:
    case 222n:
    case 223n:
    case 224n:
    case 225n:
    case 226n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall. */
export function xaBeX64PeepFlagsDeadNextP(rest: unknown, flagM: unknown, fuel: unknown): unknown {
  if (((rest === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(rest);
    const op = head(ins);
    if (al_truthy(xaBeX64PeepFlagSinkP(op))) {
      return al_bool((!al_truthy(xaPeepNopP(ins))));
    } else if (((op === 7n) || (op === 8n))) {
      const tgt = nth(1n, ins);
      return (
        al_bool((!al_truthy(xaBeX64PeepLocalLblP(tgt)))) ||
        (al_bool((!(flagM === null))) && al_bool(flagM.has(tgt)))
      );
    } else if (al_truthy(xaBeX64PeepFlagTranspP(op))) {
      return xaBeX64PeepFlagsDeadNextP(tail(rest), flagM, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs. */
export function xaBeX64PeepLeadingLblP(xs: unknown, targetLbl: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      if (al_equal(nth(1n, ins), targetLbl)) {
        return true;
      } else {
        return xaBeX64PeepLeadingLblP(tail(xs), targetLbl);
      }
    } else if (((op === 51n) || (op === 191n))) {
      return xaBeX64PeepLeadingLblP(tail(xs), targetLbl);
    } else {
      return null;
    }
  }
}

/** Strictly check whether ins1 unconditionally overwrites GPR d without reading d. */
export function xaBeX64PeepOverwritesGprP(ins1: unknown, d: unknown): unknown {
  const op1 = head(ins1);
  if ((op1 === 1n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if ((op1 === 4n)) {
    return al_bool((nth(1n, ins1) === d));
  } else if ((op1 === 2n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if ((op1 === 14n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if (((op1 === 27n) || (op1 === 163n))) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((nth(2n, ins1) === d)));
  } else {
    return null;
  }
}

/** Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl. */
export function xaBeX64PeepTrimAccLbl(acc: unknown, lbl: unknown): unknown {
  if ((acc === null)) {
    return acc;
  } else {
    const p0 = head(acc);
    const op0 = head(p0);
    if (((op0 === 7n) && al_equal(nth(1n, p0), lbl))) {
      return xaBeX64PeepTrimAccLbl(tail(acc), lbl);
    } else if (((op0 === 5n) && al_equal(nth(2n, p0), lbl))) {
      return xaBeX64PeepTrimAccLbl(tail(acc), lbl);
    } else if (((op0 === 7n) &&
      pairp(tail(acc)) &&
      (head(head(tail(acc))) === 5n) &&
      al_equal(nth(2n, head(tail(acc))), lbl) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, p0))))) {
      return cons([5n, xaBeX64InvertCc(nth(1n, head(tail(acc)))), nth(1n, p0)], tail(tail(acc)));
    } else {
      return acc;
    }
  }
}

/** Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch). */
export function xaBeX64PeepSingleGprDefP(op: unknown): unknown {
  switch (op) {
    case 1n:
    case 2n:
    case 4n:
    case 11n:
    case 12n:
    case 14n:
    case 15n:
    case 16n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 29n:
    case 30n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 245n:
    case 246n:
    case 247n:
    case 56n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 67n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 189n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 183n:
    case 138n:
    case 207n:
    case 139n:
    case 141n:
    case 143n:
    case 148n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result. */
export function xaBeX64PeepLogicOpP(op: unknown): unknown {
  return (
    al_bool((op === 25n)) ||
    (
      al_bool((op === 26n)) ||
      (
        al_bool((op === 27n)) ||
        (al_bool((op === 31n)) || (al_bool((op === 32n)) || al_bool((op === 33n))))
      )
    )
  );
}

/** Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result. */
export function xaBeX64PeepAddsubOpP(op: unknown): unknown {
  return (
    al_bool((op === 11n)) ||
    (al_bool((op === 12n)) || (al_bool((op === 23n)) || al_bool((op === 24n))))
  );
}

/** Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`. */
export function xaBeX64PeepFoldLeaLoad(ins: unknown, ins1: unknown): unknown {
  const r = nth(1n, ins);
  const base = nth(2n, ins);
  const disp = nth(3n, ins);
  const op1 = head(ins1);
  if ((((op1 === 40n) ||
      (op1 === 42n) ||
      (op1 === 44n) ||
      (op1 === 187n) ||
      (op1 === 120n) ||
      (op1 === 246n) ||
      (op1 === 247n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(3n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, r, base, nth(3n, ins1)];
      } else {
        return [op1, r, base, nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else if ((((op1 === 2n) || (op1 === 38n) || (op1 === 135n) || (op1 === 143n) || (op1 === 245n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r))) {
    const sum_2 = (disp + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, r, base, sum_2];
    } else {
      return null;
    }
  } else if (((op1 === 148n) && (nth(1n, ins1) === r) && (nth(4n, ins1) === 0n))) {
    const b2 = nth(2n, ins1);
    const i2 = nth(3n, ins1);
    const sum_2 = (disp + nth(5n, ins1));
    if ((!al_truthy(xaBeX64I32Fits(sum_2)))) {
      return null;
    } else if (((i2 === r) &&
      (!(b2 === r)) &&
      (!((base & 7n) === 4n)) &&
      (!(((b2 === 5n) || (base === 5n)) && (sum_2 < 0n))))) {
      return [148n, r, b2, base, 0n, sum_2];
    } else if (((b2 === r) &&
      (!(i2 === r)) &&
      (!((i2 & 7n) === 4n)) &&
      (!(((base === 5n) || (i2 === 5n)) && (sum_2 < 0n))))) {
      return [148n, r, base, i2, 0n, sum_2];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Retarget an address calculation copied back to its base when the next instruction kills the temporary. */
export function xaBeX64PeepFoldLeaCopy(ins: unknown, rest: unknown): unknown {
  const mv = head(rest);
  const tmp = nth(1n, ins);
  const base = nth(2n, ins);
  if (((head(mv) === 1n) &&
    (nth(1n, mv) === base) &&
    (nth(2n, mv) === tmp) &&
    (!(base === tmp)) &&
    (!((base === 4n) || (base === 5n) || (tmp === 4n) || (tmp === 5n))) &&
    pairp(tail(rest)))) {
    const kill = head(tail(rest));
    const kOp = head(kill);
    if ((((kOp === 1n) || (kOp === 4n) || (kOp === 14n)) &&
      (nth(1n, kill) === tmp) &&
      ((kOp === 4n) || (!(nth(2n, kill) === tmp))))) {
      return [14n, base, base, nth(3n, ins)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`). */
export function xaBeX64PeepAlIsect(a1: unknown, a2: unknown, acc: unknown): unknown {
  if (((a1 === null) || (a2 === null))) {
    return acc;
  } else {
    const p = head(a1);
    const hit = xaBeX64PeepAlGet(head(p), a2);
    if (((!(hit === null)) && al_equal(hit, tail(p)))) {
      return xaBeX64PeepAlIsect(tail(a1), a2, cons(p, acc));
    } else {
      return xaBeX64PeepAlIsect(tail(a1), a2, acc);
    }
  }
}

/** Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both. */
export function xaBeX64PeepCopyIsect(cm1: unknown, cm2: unknown, acc: unknown): unknown {
  return xaBeX64PeepAlIsect(cm1, cm2, acc);
}

/** Extract the back-edge map from a bare map/nil or the peephole configuration vector. */
export function xaBeX64PeepCfgBm(cfg: unknown): unknown {
  if (vecp(cfg)) {
    return al_vec_ref(cfg, 0n);
  } else {
    return cfg;
  }
}

/** Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join). */
export function xaBeX64PeepRecordEdgeEx(tgt: unknown, copyM: unknown, slotM: unknown, constM: unknown, backM: unknown, edgeCm: unknown): unknown {
  const bm = xaBeX64PeepCfgBm(backM);
  if (((bm === null) || (!al_truthy(xaBeX64PeepLocalLblP(tgt))) || bm.has(tgt))) {
    return edgeCm;
  } else {
    const prev = (edgeCm.get(tgt) ?? null);
    if ((prev === null)) {
      return mapPut(edgeCm, tgt, [copyM, slotM, constM]);
    } else if (((head(prev) === null) && (head(tail(prev)) === null) && (nth(2n, prev) === null))) {
      return edgeCm;
    } else {
      return mapPut(edgeCm, tgt, [
        xaBeX64PeepAlIsect(head(prev), copyM, null),
        xaBeX64PeepAlIsect(head(tail(prev)), slotM, null),
        xaBeX64PeepAlIsect(nth(2n, prev), constM, null)
      ]);
    }
  }
}

/** Backwards-compatible forward-edge recorder carrying `copy-m` only. */
export function xaBeX64PeepRecordEdge(tgt: unknown, copyM: unknown, backM: unknown, edgeCm: unknown): unknown {
  return xaBeX64PeepRecordEdgeEx(tgt, copyM, null, null, backM, edgeCm);
}

/** Return true if key `r` is bound in constant-reg alist `al`. */
export function xaBeX64PeepAlHasConstP(r: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === r)) {
    return true;
  } else {
    return xaBeX64PeepAlHasConstP(r, tail(al));
  }
}

/** Tail-recursively filter constant-reg binding `r` from `const-m`. */
export function xaBeX64PeepAlDelConstLoop(r: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    return xaBeX64PeepAlDelConstLoop(r, tail(al), ((head(p) === r) ? acc : cons(p, acc)));
  }
}

/** Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent). */
export function xaBeX64PeepAlDelConst(r: unknown, al: unknown, acc: unknown): unknown {
  if (((acc === null) && (!(al_truthy(xaBeX64PeepAlHasConstP(r, al)))))) {
    return al;
  } else {
    return xaBeX64PeepAlDelConstLoop(r, al, acc);
  }
}

/** Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`. */
export function xaBeX64PeepRtSvP(lbl: unknown): unknown {
  return (
    stringp(lbl)
      ? (
        (al_len(lbl) >= 6n)
          ? (
            (al_at(lbl, 0n) === 114n)
              ? (
                (al_at(lbl, 1n) === 116n)
                  ? (
                    (al_at(lbl, 2n) === 95n)
                      ? (() => {
                        switch (al_at(lbl, 3n)) {
                          case 97n:
                          {
                            return (al_equal(lbl, "rt_add2") || al_equal(lbl, "rt_add2_fold"));
                          }
                          case 98n:
                          {
                            return (
                              al_equal(lbl, "rt_b_vec_ref") ||
                              (
                                al_equal(lbl, "rt_b_at") ||
                                (
                                  al_equal(lbl, "rt_b_cons") ||
                                  (
                                    al_equal(lbl, "rt_b_equal") ||
                                    (
                                      al_equal(lbl, "rt_b_bytes_skip_ws") ||
                                      (
                                        al_equal(lbl, "rt_b_bytes_find_html_special") ||
                                        (
                                          al_equal(lbl, "rt_b_bytes_scan_atom") ||
                                          (
                                            al_equal(lbl, "rt_b_bytes_find_byte") ||
                                            (
                                              al_equal(lbl, "rt_b_map_get") ||
                                              (
                                                al_equal(lbl, "rt_b_map_put") ||
                                                (al_equal(lbl, "rt_b_reverse") || al_equal(lbl, "rt_b_substring"))
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            );
                          }
                          case 99n:
                          {
                            return al_equal(lbl, "rt_cmp");
                          }
                          case 100n:
                          {
                            return al_equal(lbl, "rt_div2");
                          }
                          case 101n:
                          {
                            return al_equal(lbl, "rt_equal_bool");
                          }
                          case 102n:
                          {
                            return al_equal(lbl, "rt_fbip_reverse");
                          }
                          case 109n:
                          {
                            return (al_equal(lbl, "rt_mul2") || (al_equal(lbl, "rt_mod2") || al_equal(lbl, "rt_mul2_fold")));
                          }
                          case 110n:
                          {
                            return al_equal(lbl, "rt_neg");
                          }
                          case 115n:
                          {
                            return (
                              al_equal(lbl, "rt_sub2") ||
                              (
                                al_equal(lbl, "rt_str_append2") ||
                                (
                                  al_equal(lbl, "rt_sub2_fold") ||
                                  (al_equal(lbl, "rt_str_range_to_sym") || al_equal(lbl, "rt_str_range_to_str"))
                                )
                              )
                            );
                          }
                          default:
                          {
                            return null;
                          }
                        }
                      })()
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

/** Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load. */
export function xaBeX64PeepFoldLeasibLoad(ins: unknown, ins1: unknown): unknown {
  const r = nth(1n, ins);
  const base = nth(2n, ins);
  const idx = nth(3n, ins);
  const sc = nth(4n, ins);
  const op1 = head(ins1);
  const sop = (((op1 === 2n) && (sc === 3n)) ? 44n : (((op1 === 2n) && (sc === 0n)) ? 187n : (((op1 === 135n) && (sc === 2n)) ? 42n : (((op1 === 135n) && (sc === 0n)) ? 247n : (((op1 === 245n) && (sc === 0n)) ? 246n : (((op1 === 38n) && (sc === 0n)) ? 40n : 0n))))));
  if (((!(sop === 0n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r) &&
    al_truthy(xaBeX64SibRegsOkP(base, idx)))) {
    const sum_2 = (nth(5n, ins) + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!(((base === 5n) || (idx === 5n)) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [sop, r, base, idx];
      } else {
        return [sop, r, base, idx, sum_2];
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Return true when `(1 d s)` immediately precedes `(7 tgt)`, `(8 tgt)`, or `(0 tgt)` (past markers) whose
 * precomputed `pred-m` entry relies on that copy edge (including post-`subst-ins` `copy-root` sources), so
 * rewriting `(1 d s)` to `(4 d sc)` would break R1 copy tracking.
 */
// local
function xaBeX64PeepPredCopyP(d: bigint, s: bigint, xs: unknown, copyM: unknown, backM: unknown): unknown {
  if (((xs === null) || (!vecp(backM)) || (al_len(backM) <= 1n))) {
    return null;
  } else if (al_truthy((() => {
    const op = head(head(xs));
    return (al_bool((op === 51n)) || al_bool((op === 191n)));
  })())) {
    return xaBeX64PeepPredCopyP(d, s, tail(xs), copyM, backM);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const pm = al_vec_ref(backM, 1n);
    return (
      (!(pm === null))
        ? (
          ((op === 7n) || (op === 8n) || (op === 0n))
            ? (() => {
              const fact = (pm.get(head(tail(ins))) ?? null);
              return (
                pairp(fact)
                  ? (
                    al_eq(head(fact), sym("copy"))
                      ? (() => {
                        const fd = head(tail(fact));
                        const fs = tail(tail(fact));
                        return (
                          (
                            al_bool((fd === d)) &&
                            (al_bool((fs === s)) || al_bool((xaBeX64PeepCopyRoot(fs, copyM, 4n) === s)))
                          ) ||
                          (
                            al_bool((op === 0n)) &&
                            (
                              al_bool((fs === d)) &&
                              (al_bool((fd === s)) || al_bool((xaBeX64PeepCopyRoot(fd, copyM, 4n) === s)))
                            )
                          )
                        );
                      })()
                      : null
                  )
                  : null
              );
            })()
            : null
        )
        : null
    );
  }
}

/**
 * Return true when register `d` feeds a nearby fixnum tag guard (`or`/`test`/`and` with 7) before being
 * overwritten or crossing control flow, so `(1 d s)` keeps its copy link for R1 verification.
 */
// local
function xaBeX64PeepFeedsFxGuardP(d: bigint, xs: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 25n) && ((nth(1n, ins) === d) || (nth(2n, ins) === d)))) {
      return true;
    } else if ((((op === 13n) || (op === 31n)) && (nth(1n, ins) === d) && al_equal(nth(2n, ins), 7n))) {
      return true;
    } else if (((op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 21n) ||
      (op === 75n) ||
      (op === 186n))) {
      return null;
    } else if (al_truthy(xaBeX64PeepOverwritesGprP(ins, d))) {
      return null;
    } else {
      return xaBeX64PeepFeedsFxGuardP(d, tail(xs), al_wrap((fuel - 1n)));
    }
  }
}

/**
 * Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
 * exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
 * elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
 */
export function xaBeX64PeepRunEx(xs: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins0 = head(xs);
    const ins = xaBeX64PeepSubstIns(ins0, copyM);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        return xaBeX64PeepArm0(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      }
      case 51n:
      case 191n:
      {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
      case 1n:
      {
        return xaBeX64PeepArm1(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      }
      case 2n:
      {
        return xaBeX64PeepArm2(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      }
      default:
      {
        return xaBeX64PeepRunExTail(ins, op, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      }
    }
  }
}

/** Dispatch remaining (less-common) opcode arms of `xa-be-x64-peep-run-ex` to keep the main dispatcher under 150 LOC. */
export function xaBeX64PeepRunExTail(ins: unknown, op: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  switch (op) {
    case 3n:
    {
      const base = head(tail(ins));
      const off = nth(2n, ins);
      const r = nth(3n, ins);
      if ((!(base === 5n))) {
        const rc = ((constM === null) ? null : xaBeX64PeepAlGet(r, constM));
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
        if ((numberp(rc) && al_truthy(xaBeX64I32Fits(rc)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons([142n, base, off, rc], acc));
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
        }
      } else if (((off < 0n) && (off >= safeSlotMin))) {
        const cached = ((slotM === null) ? null : xaBeX64PeepAlGet(off, slotM));
        if (((!(cached === null)) && (cached === r))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const sm0 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotOverlap(off, 8n, slotM, null));
          const sm1 = ((r === 5n) ? sm0 : cons(cons(off, r), sm0));
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, sm1, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        }
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 4n:
    {
      const r = head(tail(ins));
      const imm = nth(2n, ins);
      const curK = ((constM === null) ? null : xaBeX64PeepAlGet(r, constM));
      if (((!(curK === null)) && al_equal(curK, imm))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
        const sm1 = xaBeX64PeepAlXferSlotReg(r, copyM, slotM);
        const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
        const km1 = (((r === 4n) || (r === 5n)) ? km0 : cons(cons(r, imm), km0));
        if ((al_equal(imm, 0n) && al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, cons(sym("logic"), r), backM, edgeCm, cons([163n, r, r], acc));
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, xaBeX64PeepFlagsOnDef(lastFlags, r), backM, edgeCm, cons(ins, acc));
        }
      }
    }
    case 5n:
    {
      return xaBeX64PeepArm5(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 6n:
    {
      const ecm1 = xaBeX64PeepRecordEdgeEx(nth(2n, ins), copyM, slotM, constM, backM, edgeCm);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, ecm1, cons(ins, acc));
    }
    case 7n:
    {
      if (al_truthy(xaBeX64PeepLeadingLblP(r1, head(tail(ins))))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else if ((pairp(acc) &&
        (head(head(acc)) === 5n) &&
        al_truthy(xaBeX64PeepLocalLblP(head(tail(ins)))) &&
        al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, head(acc)))))) {
        const inv = [5n, xaBeX64InvertCc(nth(1n, head(acc))), head(tail(ins))];
        const ecm1 = xaBeX64PeepRecordEdgeEx(head(tail(ins)), copyM, slotM, constM, backM, edgeCm);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(inv, tail(acc)));
      } else {
        const ecm1 = xaBeX64PeepRecordEdgeEx(head(tail(ins)), copyM, slotM, constM, backM, edgeCm);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(ins, acc));
      }
    }
    case 8n:
    {
      const ecm1 = xaBeX64PeepRecordEdgeEx(head(tail(ins)), copyM, slotM, constM, backM, edgeCm);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(ins, acc));
    }
    case 10n:
    {
      const r = head(tail(ins));
      const imm = nth(2n, ins);
      if (((!(lastFlags === null)) &&
        al_eq(head(lastFlags), sym("cmp-ri")) &&
        (nth(1n, lastFlags) === r) &&
        al_equal(nth(2n, lastFlags), imm))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("cmp-ri"), r, imm], backM, edgeCm, cons(ins, acc));
      }
    }
    case 13n:
    {
      const r = head(tail(ins));
      const imm = nth(2n, ins);
      if (((!(lastFlags === null)) &&
        al_eq(head(lastFlags), sym("test-ri")) &&
        (nth(1n, lastFlags) === r) &&
        al_equal(nth(2n, lastFlags), imm))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("test-ri"), r, imm], backM, edgeCm, cons(ins, acc));
      }
    }
    case 22n:
    {
      const a = head(tail(ins));
      const b = nth(2n, ins);
      const bc = ((constM === null) ? null : xaBeX64PeepAlGet(b, constM));
      if ((numberp(bc) && al_truthy(xaBeX64I32Fits(bc)))) {
        return xaBeX64PeepRunEx(cons([10n, a, bc], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else if (((!(lastFlags === null)) &&
        al_eq(head(lastFlags), sym("cmp-rr")) &&
        (nth(1n, lastFlags) === a) &&
        (nth(2n, lastFlags) === b))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("cmp-rr"), a, b], backM, edgeCm, cons(ins, acc));
      }
    }
    case 28n:
    {
      const a = head(tail(ins));
      const b = nth(2n, ins);
      if (((!(lastFlags === null)) &&
        (a === b) &&
        al_eq(head(lastFlags), sym("logic")) &&
        (tail(lastFlags) === a))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else if (((!(lastFlags === null)) &&
        al_eq(head(lastFlags), sym("test-rr")) &&
        (((nth(1n, lastFlags) === a) && (nth(2n, lastFlags) === b)) ||
          ((nth(1n, lastFlags) === b) && (nth(2n, lastFlags) === a))))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("test-rr"), a, b], backM, edgeCm, cons(ins, acc));
      }
    }
    case 15n:
    {
      const r = head(tail(ins));
      const lbl = nth(2n, ins);
      const fold = (
        pairp(r1) &&
        (
          al_bool((head(head(r1)) === 2n)) &&
          (
            al_bool((nth(1n, head(r1)) === r)) &&
            (al_bool((nth(2n, head(r1)) === r)) && al_bool((nth(3n, head(r1)) === 0n)))
          )
        )
      );
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
      const sm1 = xaBeX64PeepAlXferSlotReg(r, copyM, slotM);
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
      return xaBeX64PeepRunEx((al_truthy(fold) ? tail(r1) : r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons((al_truthy(fold) ? [16n, r, lbl] : ins), acc));
    }
    case 14n:
    {
      return xaBeX64PeepArm14(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 148n:
    {
      const fls = (pairp(r1) ? xaBeX64PeepFoldLeasibLoad(ins, head(r1)) : null);
      const d = ((fls === null) ? head(tail(ins)) : nth(1n, fls));
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = (
        ((fls === null) && ((nth(2n, ins) === 5n) || (nth(3n, ins) === 5n)))
          ? null
          : xaBeX64PeepAlXferSlotReg(d, copyM, slotM)
      );
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
      return xaBeX64PeepRunEx(((fls === null) ? r1 : tail(r1)), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(((fls === null) ? ins : fls), acc));
    }
    case 145n:
    {
      return xaBeX64PeepArm145(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    default:
    {
      return xaBeX64PeepRunExTailB(ins, op, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
  }
}

/**
 * Sign-extend an integer immediate `v` to sub-64-bit AIR width `wty` ("i8"/"i16"/"i32"), matching `movsx`
 * (normalizes negative `mod` remainders so negative fixnums and BigInts match 2's-complement bit truncation).
 */
export function xaBeX64FoldTruncImm(v: unknown, wty: unknown): unknown {
  if (al_equal(wty, "i8")) {
    const b = al_mod(v, 256n);
    const u = ((b < 0n) ? (b + 256n) : b);
    if ((u >= 128n)) {
      return (u - 256n);
    } else {
      return u;
    }
  } else if (al_equal(wty, "i16")) {
    const b = al_mod(v, 65536n);
    const u = ((b < 0n) ? (b + 65536n) : b);
    if ((u >= 32768n)) {
      return (u - 65536n);
    } else {
      return u;
    }
  } else if (al_equal(wty, "i32")) {
    const b = al_mod(v, 4294967296n);
    const u = ((b < 0n) ? (b + 4294967296n) : b);
    if ((u >= 2147483648n)) {
      return (u - 4294967296n);
    } else {
      return u;
    }
  } else {
    return v;
  }
}

/** True when `op` is a narrow memory store whose width (8/16/32) is at most `w`, so it only reads the low bits. */
// local
function xaBeX64PeepNarrowStoreP(op: unknown, w: unknown): unknown {
  return (
    (al_bool((op === 39n)) && al_bool((w >= 8n))) ||
    (
      (al_bool((op === 144n)) && al_bool((w >= 16n))) ||
      (al_bool((op === 136n)) && al_bool((w >= 32n)))
    )
  );
}

/** True when GPR `d` is neither a multi-value return register (rax/rcx/rdx/r8) nor callee-saved/frame/stack reg. */
// local
function xaBeX64PeepDeadAtRetP(d: unknown): unknown {
  return (
    al_bool((!(d === 0n))) &&
    (
      al_bool((!(d === 1n))) &&
      (
        al_bool((!(d === 2n))) &&
        (
          al_bool((!(d === 8n))) &&
          (
            al_bool((!(d === 3n))) &&
            (
              al_bool((!(d === 4n))) &&
              (
                al_bool((!(d === 5n))) &&
                (
                  al_bool((!(d === 12n))) &&
                  (al_bool((!(d === 13n))) && (al_bool((!(d === 14n))) && al_bool((!(d === 15n)))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** True when GPR `d` is immediately dead (overwritten without being read, or function returns with d dead) in `xs`. */
// local
function xaBeX64PeepDeadAfterP(d: unknown, xs: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 21n)) {
      return xaBeX64PeepDeadAtRetP(d);
    } else if ((op === 4n)) {
      if ((head(tail(ins)) === d)) {
        return true;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if ((((op === 27n) || (op === 163n)) && (head(tail(ins)) === nth(2n, ins)))) {
      if ((head(tail(ins)) === d)) {
        return true;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if (((op === 1n) ||
      (op === 2n) ||
      (op === 14n) ||
      (op === 38n) ||
      (op === 135n) ||
      (op === 143n) ||
      (op === 245n))) {
      if (((head(tail(ins)) === d) && (!(nth(2n, ins) === d)))) {
        return true;
      } else if ((nth(2n, ins) === d)) {
        return null;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if (((op === 40n) ||
      (op === 42n) ||
      (op === 44n) ||
      (op === 148n) ||
      (op === 187n) ||
      (op === 246n) ||
      (op === 247n))) {
      if (((head(tail(ins)) === d) && (!(nth(2n, ins) === d)) && (!(nth(3n, ins) === d)))) {
        return true;
      } else if (((nth(2n, ins) === d) || (nth(3n, ins) === d))) {
        return null;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if (((op === 10n) ||
      (op === 11n) ||
      (op === 12n) ||
      (op === 13n) ||
      (op === 31n) ||
      (op === 32n) ||
      (op === 33n) ||
      (op === 34n) ||
      (op === 35n) ||
      (op === 36n))) {
      if (((head(tail(ins)) === d) || (!(numberp(nth(2n, ins)))))) {
        return null;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if (((op === 39n) || (op === 136n) || (op === 144n) || (op === 3n))) {
      if (((head(tail(ins)) === d) || (nth(3n, ins) === d))) {
        return null;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else if ((op === 150n)) {
      return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
    } else if ((op === 142n)) {
      if ((head(tail(ins)) === d)) {
        return null;
      } else {
        return xaBeX64PeepDeadAfterP(d, tail(xs), al_wrap((fuel - 1n)));
      }
    } else {
      return null;
    }
  }
}

/**
 * Try to eliminate `(189 d s)` + `(1 r d)` (e.g. `tzcnt rsi, rcx; mov rcx, rsi`) by targeting `r` directly and
 * substituting straight-line uses of `d` -> `r` until `d` dies (ret/overwrite) before `r` is modified.
 * Returns the rewritten tail `(cons (list 189 r s) rest')` or nil.
 */
// local
function xaBeX64PeepTzcntCoal(d: unknown, s: unknown, r: unknown, rest: unknown, fuel: bigint, acc: unknown): unknown {
  if (((rest === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(rest);
    const op = head(ins);
    if (((op === 21n) && al_truthy(xaBeX64PeepDeadAtRetP(d)))) {
      return xaRevPrepend(cons(ins, acc), tail(rest));
    } else if (((op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 59n) ||
      (op === 60n))) {
      return null;
    } else if (((op === 4n) && (!(head(tail(ins)) === r)))) {
      if ((head(tail(ins)) === d)) {
        return xaRevPrepend(acc, rest);
      } else {
        return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons(ins, acc));
      }
    } else if ((((op === 57n) || (op === 58n) || (op === 67n)) &&
      (!(d === 1n)) &&
      (!(r === 1n)) &&
      (!(head(tail(ins)) === r)) &&
      (!(head(tail(ins)) === d)))) {
      return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons(ins, acc));
    } else if ((((op === 34n) || (op === 35n) || (op === 36n) || (op === 11n) || (op === 12n)) &&
      (!(head(tail(ins)) === r)) &&
      (!(head(tail(ins)) === d)))) {
      return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons(ins, acc));
    } else if (((op === 1n) && (!(head(tail(ins)) === r)) && (!(head(tail(ins)) === d)))) {
      const s2 = ((nth(2n, ins) === d) ? r : nth(2n, ins));
      return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons([1n, head(tail(ins)), s2], acc));
    } else if ((((op === 23n) || (op === 24n) || (op === 25n) || (op === 26n) || (op === 27n)) &&
      (!(head(tail(ins)) === r)) &&
      (!(head(tail(ins)) === d)))) {
      const s2 = ((nth(2n, ins) === d) ? r : nth(2n, ins));
      return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons([op, head(tail(ins)), s2], acc));
    } else if ((((op === 188n) || (op === 45n)) && (!(nth(1n, ins) === d)) && (!(nth(2n, ins) === d)))) {
      const sv = ((nth(3n, ins) === d) ? r : nth(3n, ins));
      const nins = (
        pairp(tail(tail(tail(tail(ins)))))
          ? [op, nth(1n, ins), nth(2n, ins), sv, nth(4n, ins)]
          : [op, nth(1n, ins), nth(2n, ins), sv]
      );
      return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons(nins, acc));
    } else if (((op === 148n) && (!(head(tail(ins)) === r)) && (!(head(tail(ins)) === d)))) {
      const b = ((nth(2n, ins) === d) ? r : nth(2n, ins));
      const ix = ((nth(3n, ins) === d) ? r : nth(3n, ins));
      if ((ix === 4n)) {
        return null;
      } else {
        return xaBeX64PeepTzcntCoal(d, s, r, tail(rest), al_wrap((fuel - 1n)), cons([148n, head(tail(ins)), b, ix, nth(4n, ins), nth(5n, ins)], acc));
      }
    } else {
      return null;
    }
  }
}

/** `(145 w d s)` arm: drop redundant movsx before narrow stores (or 8-bit `and 255`) by forwarding `s` directly. */
export function xaBeX64PeepArm145(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const w = head(tail(ins));
  const d = nth(2n, ins);
  const s = nth(3n, ins);
  const sk = xaBeX64Peep145Skip(w, d, s, r1, acc, refM);
  if ((!(sk === null))) {
    return xaBeX64PeepRunEx((al_eq(sk, sym("drop2")) ? tail(r1) : r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if ((pairp(r1) &&
    (!(s === 4n)) &&
    (!(s === 5n)) &&
    al_truthy(xaBeX64PeepNarrowStoreP(head(head(r1)), w)) &&
    (nth(3n, head(r1)) === d) &&
    (!(nth(1n, head(r1)) === d)))) {
    const stIns = head(r1);
    const nst = [head(stIns), nth(1n, stIns), nth(2n, stIns), s];
    if (al_truthy(xaBeX64PeepDeadAfterP(d, tail(r1), 4n))) {
      return xaBeX64PeepRunEx(cons(nst, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    } else {
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
      return xaBeX64PeepRunEx(cons(nst, tail(r1)), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
    }
  } else {
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
  }
}

/** `(189 d s)` arm: coalesce `(189 d s)` + `(1 r d)` into `(189 r s)` when `d` dies before `r` changes. */
export function xaBeX64PeepArm189(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const d = head(tail(ins));
  const s = nth(2n, ins);
  const coal = (
    (pairp(r1) &&
      (head(head(r1)) === 1n) &&
      (nth(2n, head(r1)) === d) &&
      al_truthy((() => {
        const r = head(tail(head(r1)));
        return (al_bool((!(r === d))) && (al_bool((!(r === 4n))) && al_bool((!(r === 5n)))));
      })()))
      ? xaBeX64PeepTzcntCoal(d, s, head(tail(head(r1))), tail(r1), 12n, null)
      : null
  );
  if ((!(coal === null))) {
    const r = head(tail(head(r1)));
    const acc0 = (
      (pairp(acc) &&
        (head(head(acc)) === 163n) &&
        (head(tail(head(acc))) === d) &&
        (nth(2n, head(acc)) === d))
        ? tail(acc)
        : acc
    );
    const acc1 = ((r === s) ? acc0 : cons([163n, r, r], acc0));
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, xaBeX64PeepAlDelCopy(d, copyM, null), null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, xaBeX64PeepAlDelAnd(d, andM, null), null));
    const sm1 = (
      (slotM === null)
        ? null
        : xaBeX64PeepAlDelSlotReg(r, xaBeX64PeepAlDelSlotReg(d, slotM, null), null)
    );
    const km1 = (
      (constM === null)
        ? null
        : xaBeX64PeepAlDelConst(r, xaBeX64PeepAlDelConst(d, constM, null), null)
    );
    return xaBeX64PeepRunEx(coal, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons([189n, r, s], acc1));
  } else {
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
  }
}

/**
 * Fold `(34 d k)` (`shl d, k`, k in 1..3) + optional `(11 d imm)` / `(14 t d imm)` + optional independent
 * stack reload `(2 tmp 5 off)` + `(148 dst b idx 0 disp2)` into one scaled `lea-sib` `(148 dst b d k disp)`
 * when `d` (and `t`) and flags are dead after the `lea-sib`. Returns `(cons emitted-list rest)` or nil.
 */
// local
function xaBeX64PeepFoldShlLeasib(ins: unknown, r1: unknown, refM: unknown): unknown {
  const d = head(tail(ins));
  const k = nth(2n, ins);
  if (((r1 === null) || (!numberp(k)) || (k < 1n) || (k > 3n) || (d === 4n) || (d === 5n))) {
    return null;
  } else {
    const ins1 = head(r1);
    const op1 = head(ins1);
    if (((op1 === 148n) && (nth(4n, ins1) === 0n))) {
      const dst = nth(1n, ins1);
      const b = nth(2n, ins1);
      const i = nth(3n, ins1);
      const disp = nth(5n, ins1);
      const other = (((i === d) && (!(b === d))) ? b : (((b === d) && (!(i === d))) ? i : -1n));
      const r2 = tail(r1);
      if (((other >= 0n) &&
        (!((other === 5n) && (disp < 0n))) &&
        ((dst === d) || al_truthy(xaBeX64PeepDeadAfterP(d, r2, 8n))) &&
        al_truthy(xaBeX64PeepFlagsDeadNextP(r2, tail(refM), 16n)))) {
        return cons([[148n, dst, other, d, k, disp]], r2);
      } else {
        return null;
      }
    } else if ((pairp(tail(r1)) &&
      (((op1 === 11n) && (head(tail(ins1)) === d)) ||
        ((op1 === 14n) &&
          (nth(2n, ins1) === d) &&
          (!(head(tail(ins1)) === 4n)) &&
          (!(head(tail(ins1)) === 5n)))))) {
      const treg = head(tail(ins1));
      const imm = ((op1 === 11n) ? nth(2n, ins1) : nth(3n, ins1));
      const m1 = head(tail(r1));
      const skipLd = (
        al_bool((head(m1) === 2n)) &&
        (
          al_bool((nth(2n, m1) === 5n)) &&
          (
            al_bool((!(head(tail(m1)) === d))) &&
            (
              al_bool((!(head(tail(m1)) === treg))) &&
              (pairp(tail(tail(r1))) && al_bool((head(head(tail(tail(r1)))) === 148n)))
            )
          )
        )
      );
      const ins2 = (al_truthy(skipLd) ? head(tail(tail(r1))) : m1);
      const r3 = (al_truthy(skipLd) ? tail(tail(tail(r1))) : tail(tail(r1)));
      if ((!((head(ins2) === 148n) && (nth(4n, ins2) === 0n)))) {
        return null;
      } else {
        const dst = nth(1n, ins2);
        const b = nth(2n, ins2);
        const i = nth(3n, ins2);
        const sum_2 = (imm + nth(5n, ins2));
        const other = (((i === treg) && (!(b === treg)) && (!(b === d))) ? b : (((b === treg) && (!(i === treg)) && (!(i === d))) ? i : -1n));
        if (((other >= 0n) &&
          al_truthy(xaBeX64I32Fits(sum_2)) &&
          (!((other === 5n) && (sum_2 < 0n))) &&
          ((!al_truthy(skipLd)) || ((!(head(tail(m1)) === other)) && (!(head(tail(m1)) === dst)))) &&
          ((dst === d) || al_truthy(xaBeX64PeepDeadAfterP(d, r3, 8n))) &&
          ((treg === d) || (dst === treg) || al_truthy(xaBeX64PeepDeadAfterP(treg, r3, 8n))) &&
          al_truthy(xaBeX64PeepFlagsDeadNextP(r3, tail(refM), 16n)))) {
          return cons(
            (al_truthy(skipLd) ? [m1, [148n, dst, other, d, k, sum_2]] : [[148n, dst, other, d, k, sum_2]]),
            r3
          );
        } else {
          return null;
        }
      }
    } else {
      return null;
    }
  }
}

/**
 * True when `(31 d 65535)` immediately after `(143 d base disp)` is dead because `d` only feeds a 16-bit/8-bit
 * store `(144/39 sb sd d)` (with `sb != d`) across up to 2 pure address instructions, then `d` and flags are dead.
 */
// local
function xaBeX64PeepU16StoreDeadMaskP(d: unknown, xs: unknown, refM: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 144n) || (op === 39n)) && (nth(3n, ins) === d) && (!(nth(1n, ins) === d)))) {
      return (
        al_truthy(xaBeX64PeepDeadAfterP(d, tail(xs), 10n))
          ? xaBeX64PeepFlagsDeadNextP(tail(xs), tail(refM), 32n)
          : null
      );
    } else if ((((op === 14n) || (op === 148n)) &&
      (!(nth(1n, ins) === d)) &&
      (!(nth(2n, ins) === d)) &&
      ((op === 14n) || (!(nth(3n, ins) === d))))) {
      return xaBeX64PeepU16StoreDeadMaskP(d, tail(xs), refM, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** `(143 d base disp)` arm: drop dead `(31 d 65535)` mask when `d` only feeds a 16-bit/8-bit store. */
// local
function xaBeX64PeepArm143(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const d = head(tail(ins));
  const dropMask = (
    (!(d === 4n))
      ? (
        (!(d === 5n))
          ? (
            pairp(r1)
              ? (
                (head(head(r1)) === 31n)
                  ? (
                    (head(tail(head(r1))) === d)
                      ? (
                        al_equal(nth(2n, head(r1)), 65535n)
                          ? xaBeX64PeepU16StoreDeadMaskP(d, tail(r1), refM, 3n)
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
  const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
  const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
  const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
  const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
  const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
  return xaBeX64PeepRunEx((al_truthy(dropMask) ? tail(r1) : r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
}

/** `(34 d k)` arm: fold shift + optional add/lea + optional stack reload + scale-0 `lea-sib` into one scaled `lea-sib`. */
// local
function xaBeX64PeepArm34(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const fl = xaBeX64PeepFoldShlLeasib(ins, r1, refM);
  if ((!(fl === null))) {
    return xaBeX64PeepRunEx(xaAppendFast(head(fl), tail(fl)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else {
    const d = head(tail(ins));
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
  }
}

/** Continuation of `xa-be-x64-peep-run-ex-tail`: remaining opcode arms. */
export function xaBeX64PeepRunExTailB(ins: unknown, op: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  switch (op) {
    case 76n:
    {
      const d = nth(2n, ins);
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
    }
    case 140n:
    {
      const d = nth(2n, ins);
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const lf0 = xaBeX64PeepFlagsOnDef(lastFlags, d);
      if ((pairp(r1) &&
        (head(head(r1)) === 141n) &&
        (nth(1n, head(r1)) === d) &&
        (!(d === 4n)) &&
        (!(d === 5n)))) {
        return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, [sym("setcc"), lf0, d, head(tail(ins))], backM, edgeCm, cons(head(r1), cons(ins, acc)));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf0, backM, edgeCm, cons(ins, acc));
      }
    }
    case 150n:
    {
      const off = head(tail(ins));
      const imm = nth(2n, ins);
      if (((off === 224n) && al_equal(imm, 0n))) {
        if ((!(xaBeX64PeepAlGet(-1n, constM) === null))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(cons(-1n, true), constM), lastFlags, backM, edgeCm, cons(ins, acc));
        }
      } else if (((off >= 217n) && (off <= 231n))) {
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 71n:
    {
      const off = head(tail(ins));
      const r = nth(2n, ins);
      if (((off === 224n) && (!(constM === null)) && al_equal(xaBeX64PeepAlGet(r, constM), 0n))) {
        const km1 = ((!(xaBeX64PeepAlGet(-1n, constM) === null)) ? constM : cons(cons(-1n, true), constM));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else if (((off >= 217n) && (off <= 231n))) {
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 17n:
    {
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(11n, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(11n, andM, null));
      const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(11n, slotM, null));
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(11n, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, 11n);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
    }
    case 79n:
    case 94n:
    case 95n:
    case 97n:
    case 114n:
    case 168n:
    case 196n:
    case 197n:
    case 210n:
    {
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 211n:
    case 248n:
    {
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
      if (((head(tail(ins)) === 5n) || (nth(2n, ins) === 5n))) {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 142n:
    {
      const base = head(tail(ins));
      const off = nth(2n, ins);
      if ((!(base === 5n))) {
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else if (((off < 0n) && (off >= safeSlotMin))) {
        const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotOverlap(off, 8n, slotM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, sm1, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 39n:
    case 136n:
    case 144n:
    case 96n:
    case 98n:
    case 115n:
    {
      if ((!(head(tail(ins)) === 5n))) {
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(-1n, constM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, km1, lastFlags, backM, edgeCm, cons(ins, acc));
      } else {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
    }
    case 25n:
    case 26n:
    case 27n:
    case 31n:
    case 32n:
    case 33n:
    {
      const d = head(tail(ins));
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
      const zself = (al_bool((op === 27n)) && al_bool((d === nth(2n, ins))));
      const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const km1 = ((al_truthy(zself) && (!(d === 4n)) && (!(d === 5n))) ? cons(cons(d, 0n), km0) : km0);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, (al_truthy(xaPeepNopP(ins)) ? null : cons(sym("logic"), d)), backM, edgeCm, cons((al_truthy(zself) ? [163n, d, d] : ins), acc));
    }
    case 11n:
    case 12n:
    {
      return xaBeX64PeepArm1112(ins, op, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 143n:
    {
      return xaBeX64PeepArm143(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 16n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 245n:
    case 246n:
    case 247n:
    case 56n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 141n:
    {
      const d = head(tail(ins));
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
    }
    case 77n:
    {
      const d = head(tail(ins));
      const s = nth(2n, ins);
      const imm = nth(3n, ins);
      const sc = (
        ((!(d === 4n)) &&
          (!(d === 5n)) &&
          (!(s === 4n)) &&
          (!(s === 5n)) &&
          (!((s & 7n) === 4n)) &&
          al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))
          ? xaBeX64MulLeaSc(imm)
          : 0n
      );
      if ((sc > 0n)) {
        return xaBeX64PeepRunEx(cons([148n, d, s, s, sc, 0n], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
      } else {
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
        const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
      }
    }
    case 189n:
    {
      return xaBeX64PeepArm189(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 34n:
    {
      return xaBeX64PeepArm34(ins, r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
    case 23n:
    case 24n:
    case 29n:
    case 30n:
    case 35n:
    case 36n:
    case 37n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 67n:
    case 69n:
    case 78n:
    case 137n:
    case 183n:
    case 138n:
    case 207n:
    case 139n:
    case 163n:
    {
      const d = head(tail(ins));
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
      const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
      const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      const km1 = (
        ((op === 163n) && (d === nth(2n, ins)) && (!(d === 4n)) && (!(d === 5n)))
          ? cons(cons(d, 0n), km0)
          : km0
      );
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
    }
    case 9n:
    {
      const tgt = head(tail(ins));
      const svHit = al_or(
        xaBeX64PeepRtSvP(tgt),
        () => (
          vecp(backM)
            ? (
              (al_len(backM) > 3n)
                ? (() => {
                  const svm = al_vec_ref(backM, 3n);
                  return (al_bool((!(svm === null))) && al_bool(svm.has(tgt)));
                })()
                : null
            )
            : null
        )
      );
      const km1 = (al_truthy(svHit) ? [cons(-1n, true)] : null);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, km1, null, backM, edgeCm, cons(ins, acc));
    }
    default:
    {
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, edgeCm, cons(ins, acc));
    }
  }
}

/** `(0 lbl)` arm: drop unreferenced local labels and refresh alias/const/slot state at join points from edge records. */
export function xaBeX64PeepArm0(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const lbl = head(tail(ins));
  const fallP = (
    pairp(acc)
      ? (() => {
        const pop = head(head(acc));
        return al_bool((!((pop === 7n) || (pop === 8n) || (pop === 21n) || (pop === 60n))));
      })()
      : null
  );
  const acc1 = xaBeX64PeepTrimAccLbl(acc, lbl);
  const bm = xaBeX64PeepCfgBm(backM);
  if (((!al_truthy(hasJtblP)) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && (!head(refM).has(lbl)))) {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc1));
  } else if (((!(bm === null)) && (!bm.has(lbl)) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && edgeCm.has(lbl))) {
    const ec = (edgeCm.get(lbl) ?? null);
    const ecCm = nth(0n, ec);
    const ecSm = nth(1n, ec);
    const ecKm = nth(2n, ec);
    const cmIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(copyM, ecCm, null) : ecCm);
    const smIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(slotM, ecSm, null) : ecSm);
    const kmIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(constM, ecKm, null) : ecKm);
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cmIn, null, smIn, kmIn, null, backM, edgeCm, cons(ins, acc1));
  } else if ((vecp(backM) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && (!(al_vec_ref(backM, 2n)).has(lbl)))) {
    const fact = ((al_vec_ref(backM, 1n)).get(lbl) ?? null);
    const ps = ((pairp(fact) && al_eq(head(fact), sym("slot"))) ? tail(fact) : null);
    const smIn = (
      (pairp(ps) &&
        (head(ps) >= safeSlotMin) &&
        ((!al_truthy(fallP)) ||
          al_truthy((() => {
            const h = xaBeX64PeepAlGet(head(ps), slotM);
            return (al_bool((!(h === null))) && al_bool((h === tail(ps))));
          })())))
        ? [ps]
        : null
    );
    const pc = ((pairp(fact) && al_eq(head(fact), sym("copy"))) ? tail(fact) : null);
    const cmIn = (
      (pairp(pc) &&
        ((!al_truthy(fallP)) ||
          al_truthy((() => {
            const h1 = xaBeX64PeepAlGet(head(pc), copyM);
            const h2 = xaBeX64PeepAlGet(tail(pc), copyM);
            return (
              (al_bool((!(h1 === null))) && al_bool((h1 === tail(pc)))) ||
              (al_bool((!(h2 === null))) && al_bool((h2 === head(pc))))
            );
          })())))
        ? [pc]
        : null
    );
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cmIn, null, smIn, null, null, backM, edgeCm, cons(ins, acc1));
  } else {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, edgeCm, cons(ins, acc1));
  }
}

/** `(1 d s)` mov-rr arm: see earlier commit for full behavior comment. */
export function xaBeX64PeepArm1(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const d = head(tail(ins));
  const s = nth(2n, ins);
  const sc = ((constM === null) ? null : xaBeX64PeepAlGet(s, constM));
  const fcl = (
    (pairp(r1) && (!(d === 4n)) && (!(d === 5n)) && (!(d === s)))
      ? xaBeX64PeepFoldLeaLoad([14n, d, s, 0n], head(r1))
      : null
  );
  const cs = ((fcl === null) ? xaBeX64PeepTryCommSwap(d, s, r1, refM) : null);
  if ((d === s)) {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if ((!(fcl === null))) {
    return xaBeX64PeepRunEx(cons(fcl, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if ((!(cs === null))) {
    return xaBeX64PeepRunEx(cons(cs, tail(tail(r1))), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((!(d === 4n)) &&
    (!(d === 5n)) &&
    (!(d === 11n)) &&
    (!(s === 4n)) &&
    (!(s === 5n)) &&
    (!(s === 11n)) &&
    (!(d === s)) &&
    pairp(r1) &&
    (head(head(r1)) === 2n) &&
    (head(tail(head(r1))) === 11n) &&
    (nth(2n, head(r1)) === 5n) &&
    pairp(tail(r1)) &&
    al_truthy((() => {
      const i2 = head(tail(r1));
      return (
        ((head(i2) === 23n) ||
          (head(i2) === 25n) ||
          (head(i2) === 26n) ||
          (head(i2) === 27n) ||
          (head(i2) === 37n))
          ? (
            (head(tail(i2)) === d)
              ? ((nth(2n, i2) === 11n) ? xaBeX64PeepDeadAfterP(11n, tail(tail(r1)), 10n) : null)
              : null
          )
          : null
      );
    })()))) {
    const ld = head(r1);
    const alu = head(tail(r1));
    const r3 = tail(tail(r1));
    return xaBeX64PeepRunEx(cons([2n, d, 5n, nth(3n, ld)], cons([head(alu), d, s], r3)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((s === 11n) &&
    (!(d === 4n)) &&
    (!(d === 5n)) &&
    (!(d === 11n)) &&
    pairp(r1) &&
    (head(head(r1)) === 33n) &&
    (nth(1n, head(r1)) === d) &&
    pairp(tail(r1)) &&
    (head(head(tail(r1))) === 190n) &&
    al_truthy((() => {
      const rmw = head(tail(r1));
      return (
        (nth(3n, rmw) === d)
          ? (
            (!(nth(1n, rmw) === d))
              ? (
                (!(nth(2n, rmw) === d))
                  ? (
                    (!(nth(1n, rmw) === 11n))
                      ? (
                        (!(nth(2n, rmw) === 11n))
                          ? (
                            al_truthy(xaBeX64PeepDeadAfterP(d, tail(tail(r1)), 6n))
                              ? xaBeX64PeepDeadAfterP(11n, tail(tail(r1)), 6n)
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
    })()))) {
    const xorI = head(r1);
    const rmw = head(tail(r1));
    const nxor = [33n, 11n, nth(2n, xorI)];
    const nrmw = [190n, nth(1n, rmw), nth(2n, rmw), 11n, nth(4n, rmw), nth(5n, rmw)];
    return xaBeX64PeepRunEx(cons(nxor, cons(nrmw, tail(tail(r1)))), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((!(d === 4n)) &&
    (!(d === 5n)) &&
    pairp(r1) &&
    al_truthy(xaBeX64PeepOverwritesGprP(head(r1), d)))) {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if ((pairp(r1) && (head(head(r1)) === 31n) && (nth(1n, head(r1)) === d))) {
    const ins1 = head(r1);
    const imm = nth(2n, ins1);
    const r2 = tail(r1);
    const curAnd = ((andM === null) ? null : xaBeX64PeepAlGet(d, andM));
    const nextCmpP = (
      (!(curAnd === null))
        ? (
          (head(curAnd) === s)
            ? (
              (tail(curAnd) === imm)
                ? (
                  pairp(r2)
                    ? (() => {
                      const op2 = head(head(r2));
                      return (
                        (al_bool((op2 === 10n)) && al_bool((nth(1n, head(r2)) === d))) ||
                        (
                          al_bool((op2 === 22n)) &&
                          (al_bool((nth(1n, head(r2)) === d)) || al_bool((nth(2n, head(r2)) === d)))
                        )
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
    if (al_truthy(nextCmpP)) {
      return xaBeX64PeepRunEx(r2, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
    } else {
      const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const am1 = cons(cons(d, cons(s, imm)), ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null)));
      const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
      const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
      return xaBeX64PeepRunEx(r2, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, cons(sym("logic"), d), backM, edgeCm, cons(ins1, cons(ins, acc)));
    }
  } else if (((!(copyM === null)) &&
    al_truthy((() => {
      const c1 = xaBeX64PeepAlGet(d, copyM);
      const c2 = xaBeX64PeepAlGet(s, copyM);
      return (
        (al_bool((!(c1 === null))) && al_bool((c1 === s))) ||
        (al_bool((!(c2 === null))) && al_bool((c2 === d)))
      );
    })()))) {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((!(d === 4n)) &&
    (!(d === 5n)) &&
    numberp(sc) &&
    al_truthy(xaBeX64I32Fits(sc)) &&
    (!(al_truthy(xaBeX64PeepFeedsFxGuardP(d, r1, 4n)))) &&
    (!(al_truthy(xaBeX64PeepPredCopyP(d, s, r1, copyM, backM)))))) {
    return xaBeX64PeepRunEx(cons([4n, d, sc], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((!(d === 4n)) &&
    (!(s === 4n)) &&
    (!(d === 5n)) &&
    (!(s === 5n)) &&
    pairp(r1) &&
    ((head(head(r1)) === 11n) || (head(head(r1)) === 12n)) &&
    (nth(1n, head(r1)) === d) &&
    al_truthy((() => {
      const disp = ((head(head(r1)) === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
      return (al_truthy(xaBeX64I32Fits(disp)) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 16n) : null);
    })()))) {
    const disp = ((head(head(r1)) === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
    if ((disp === 0n)) {
      return xaBeX64PeepRunEx(cons(ins, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    } else {
      const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      return xaBeX64PeepRunEx(cons([14n, d, s, disp], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    }
  } else if (((!(d === 4n)) &&
    (!(s === 4n)) &&
    (!(d === 5n)) &&
    (!(s === 5n)) &&
    pairp(r1) &&
    (head(head(r1)) === 23n) &&
    (nth(1n, head(r1)) === d) &&
    al_truthy((() => {
      const rawR2 = nth(2n, head(r1));
      const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const r2 = xaBeX64PeepCopyRoot(rawR2, cmD, 4n);
      return (
        (!(rawR2 === d))
          ? (
            (!(r2 === d))
              ? (
                (!(r2 === 4n))
                  ? (
                    (!(r2 === 5n))
                      ? (
                        ((!((r2 & 7n) === 4n)) || (!((s & 7n) === 4n)))
                          ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)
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
    })()))) {
    const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const r2 = xaBeX64PeepCopyRoot(nth(2n, head(r1)), cmD, 4n);
    const swp = al_bool(((r2 & 7n) === 4n));
    const lb = (al_truthy(swp) ? r2 : s);
    const li = (al_truthy(swp) ? s : r2);
    return xaBeX64PeepRunEx(cons([148n, d, lb, li, 0n, 0n], tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if (((!(d === 4n)) &&
    (!(s === 4n)) &&
    (!(d === 5n)) &&
    (!(s === 5n)) &&
    (!((s & 7n) === 4n)) &&
    pairp(r1) &&
    (head(head(r1)) === 34n) &&
    (nth(1n, head(r1)) === d) &&
    (nth(2n, head(r1)) === 1n) &&
    al_truthy(xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)))) {
    return xaBeX64PeepRunEx(cons([148n, d, s, s, 0n, 0n], tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else {
    const cm0 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const cm1 = (((d === 4n) || (d === 5n) || (s === 4n) || (s === 5n)) ? cm0 : cons(cons(d, s), cm0));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
  }
}

/** `(2 r base off)` load arm. */
export function xaBeX64PeepArm2(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const r = head(tail(ins));
  const base = nth(2n, ins);
  const off = nth(3n, ins);
  const spP = (al_bool((base === 5n)) && (al_bool((off < 0n)) && al_bool((off >= safeSlotMin))));
  const cached = ((al_truthy(spP) && (!(slotM === null))) ? xaBeX64PeepAlGet(off, slotM) : null);
  if (((!(cached === null)) && (cached === r))) {
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else if ((!(cached === null))) {
    return xaBeX64PeepRunEx(cons([1n, r, cached], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else {
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
    const sm0 = xaBeX64PeepAlXferSlotReg(r, copyM, ((al_truthy(spP) && (!(slotM === null))) ? xaBeX64PeepAlDelSlotOff(off, slotM, null) : slotM));
    const sm1 = ((al_truthy(spP) && (!(r === 5n))) ? cons(cons(off, r), sm0) : sm0);
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
    const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
  }
}

/** `(5 cc tgt)` jcc arm. */
export function xaBeX64PeepArm5(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const cc = head(tail(ins));
  const tgt = nth(2n, ins);
  const jtblFnP = (
    al_truthy(hasJtblP)
      ? hasJtblP
      : al_or(
        (
          vecp(backM)
            ? (
              (al_len(backM) > 2n)
                ? (() => {
                  const r0 = al_vec_ref(backM, 2n);
                  return (al_bool((!(r0 === null))) && al_bool((al_len(r0) > 0n)));
                })()
                : null
            )
            : null
        ),
        () => (vecp(backM) && (al_bool((al_len(backM) > 4n)) && al_bool((!(al_vec_ref(backM, 4n) === null)))))
      )
  );
  const stJcc = (
    ((!al_truthy(jtblFnP)) && al_truthy(xaBeX64PeepLocalLblP(tgt)))
      ? xaBeX64PeepStaticJcc(cc, lastFlags, constM)
      : null
  );
  if (al_eq(stJcc, sym("not-taken"))) {
    const acc1 = xaBeX64PeepTrimDeadCmp(acc, r1, tail(refM));
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, (al_eq(acc1, acc) ? lastFlags : null), backM, edgeCm, acc1);
  } else if (al_eq(stJcc, sym("taken"))) {
    if (al_truthy(xaBeX64PeepLeadingLblP(r1, tgt))) {
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    } else {
      const ecm1 = xaBeX64PeepRecordEdgeEx(tgt, copyM, slotM, constM, backM, edgeCm);
      return xaBeX64PeepRunEx(xaBeX64PeepSkipDeadToLbl(r1), refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons([7n, tgt], acc));
    }
  } else {
    const r1s = (al_truthy(hasJtblP) ? r1 : xaBeX64PeepSkipUnrefLbls(r1, refM));
    if (al_truthy(xaBeX64PeepLeadingLblP(r1, tgt))) {
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
    } else if ((pairp(r1s) &&
      (head(head(r1s)) === 7n) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(r1s)))) &&
      al_truthy(xaBeX64PeepLeadingLblP(tail(r1s), tgt)))) {
      const bc = xaBeX64PeepBranchConsts(cc, lastFlags, constM);
      const tkKm = head(bc);
      const flKm = tail(bc);
      const tgt2 = nth(1n, head(r1s));
      const inv = [5n, xaBeX64InvertCc(cc), tgt2];
      const dropInv = xaBeX64PeepLeadingLblP(tail(r1s), tgt2);
      const ecm1 = (al_truthy(dropInv) ? edgeCm : xaBeX64PeepRecordEdgeEx(tgt2, copyM, slotM, flKm, backM, edgeCm));
      return xaBeX64PeepRunEx(tail(r1s), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, (al_truthy(dropInv) ? constM : tkKm), lastFlags, backM, ecm1, (al_truthy(dropInv) ? acc : cons(inv, acc)));
    } else {
      const bc = xaBeX64PeepBranchConsts(cc, lastFlags, constM);
      const tkKm = head(bc);
      const flKm = tail(bc);
      const ecm1 = xaBeX64PeepRecordEdgeEx(tgt, copyM, slotM, tkKm, backM, edgeCm);
      return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, flKm, lastFlags, backM, ecm1, cons(ins, acc));
    }
  }
}

/** `(14 d base disp)` lea-disp arm. */
export function xaBeX64PeepArm14(ins: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const folded = (
    pairp(r1)
      ? al_or(xaBeX64PeepFoldLeaCopy(ins, r1), () => xaBeX64PeepFoldLeaLoad(ins, head(r1)))
      : null
  );
  if ((!(folded === null))) {
    const r = nth(1n, folded);
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
    const fpEsc = (
      al_bool((head(folded) === 148n)) &&
      (al_bool((nth(2n, folded) === 5n)) || al_bool((nth(3n, folded) === 5n)))
    );
    const sm1 = (al_truthy(fpEsc) ? null : xaBeX64PeepAlXferSlotReg(r, copyM, slotM));
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
    const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
    return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(folded, acc));
  } else if ((pairp(r1) &&
    al_truthy((() => {
      const d = head(tail(ins));
      const base = nth(2n, ins);
      const ins1 = head(r1);
      return (
        (!(d === 4n))
          ? (
            (!(d === 5n))
              ? (
                (!(base === 4n))
                  ? (
                    (!(base === 5n))
                      ? (
                        ((head(ins1) === 11n) || (head(ins1) === 12n))
                          ? (
                            (nth(1n, ins1) === d)
                              ? (() => {
                                const sum_2 = (nth(3n, ins) + ((head(ins1) === 11n) ? nth(2n, ins1) : al_wrap((0n - nth(2n, ins1)))));
                                return (al_truthy(xaBeX64I32Fits(sum_2)) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n) : null);
                              })()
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
    })()))) {
    const d = head(tail(ins));
    const base = nth(2n, ins);
    const ins1 = head(r1);
    const sum_2 = (nth(3n, ins) + ((head(ins1) === 11n) ? nth(2n, ins1) : al_wrap((0n - nth(2n, ins1)))));
    if (((sum_2 === 0n) && (d === base))) {
      return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
    } else if ((sum_2 === 0n)) {
      const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      return xaBeX64PeepRunEx(cons([1n, d, base], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, null, backM, edgeCm, acc);
    } else {
      const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      return xaBeX64PeepRunEx(cons([14n, d, base, sum_2], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, null, backM, edgeCm, acc);
    }
  } else if ((pairp(r1) &&
    (head(head(r1)) === 23n) &&
    (nth(1n, head(r1)) === head(tail(ins))) &&
    al_truthy((() => {
      const d = head(tail(ins));
      const base = nth(2n, ins);
      const rawR2 = nth(2n, head(r1));
      const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
      const r2 = xaBeX64PeepCopyRoot(rawR2, cmD, 4n);
      return (
        (!(d === 4n))
          ? (
            (!(d === 5n))
              ? (
                (!(base === 4n))
                  ? (
                    (!(base === 5n))
                      ? (
                        (!(rawR2 === d))
                          ? (
                            (!(r2 === d))
                              ? (
                                (!(r2 === 4n))
                                  ? (
                                    (!(r2 === 5n))
                                      ? (
                                        ((!((r2 & 7n) === 4n)) || (!((base & 7n) === 4n)))
                                          ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)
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
    })()))) {
    const d = head(tail(ins));
    const base = nth(2n, ins);
    const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const r2 = xaBeX64PeepCopyRoot(nth(2n, head(r1)), cmD, 4n);
    const swp = al_bool(((r2 & 7n) === 4n));
    const lb = (al_truthy(swp) ? r2 : base);
    const li = (al_truthy(swp) ? base : r2);
    return xaBeX64PeepRunEx(cons([148n, d, lb, li, 0n, nth(3n, ins)], tail(r1)), refM, safeSlotMin, hasJtblP, cmD, andM, slotM, constM, null, backM, edgeCm, acc);
  } else {
    const d = head(tail(ins));
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = (
      ((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))
        ? null
        : xaBeX64PeepAlXferSlotReg(d, copyM, slotM)
    );
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
  }
}

/** `(11 d k)` / `(12 d k)` add-ri/sub-ri arm. */
export function xaBeX64PeepArm1112(ins: unknown, op: unknown, r1: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, constM: unknown, lastFlags: unknown, backM: unknown, edgeCm: unknown, acc: unknown): unknown {
  const d = head(tail(ins));
  const dRoot = (((copyM === null) || (d === 4n) || (d === 5n)) ? d : xaBeX64PeepCopyRoot(d, copyM, 4n));
  const disp0 = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
  if (((!(d === 4n)) &&
    (!(d === 5n)) &&
    pairp(r1) &&
    ((head(head(r1)) === 11n) || (head(head(r1)) === 12n)) &&
    (nth(1n, head(r1)) === d) &&
    al_truthy((() => {
      const op1 = head(head(r1));
      const d2 = ((op1 === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
      const delta = al_wrap((disp0 + d2));
      return (
        (delta >= -2147483647n)
          ? ((delta <= 2147483647n) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n) : null)
          : null
      );
    })()))) {
    const op1 = head(head(r1));
    const d2 = ((op1 === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
    const delta = al_wrap((disp0 + d2));
    if ((delta === 0n)) {
      return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
    } else {
      const folded = ((delta > 0n) ? [11n, d, delta] : [12n, d, al_wrap((0n - delta))]);
      return xaBeX64PeepRunEx(cons(folded, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
    }
  } else if (((!(dRoot === d)) &&
    (!(dRoot === 4n)) &&
    (!(dRoot === 5n)) &&
    (!(disp0 === 0n)) &&
    al_truthy(xaBeX64I32Fits(disp0)) &&
    al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))) {
    const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    return xaBeX64PeepRunEx(cons([14n, d, dRoot, disp0], r1), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
  } else {
    const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
    const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
    const sm1 = xaBeX64PeepAlXferSlotReg(d, copyM, slotM);
    const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
    return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
  }
}

/** Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`. */
export function xaBeX64PeepRun(xs: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, lastFlags: unknown, acc: unknown): unknown {
  return xaBeX64PeepRunEx(xs, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, null, lastFlags, null, null, acc);
}

/** Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds. */
export function xaBeX64FnHasJtblOrFpP(blks: unknown, i: unknown, n: unknown, hasSw: unknown, hasFp: unknown): unknown {
  if ((i >= n)) {
    return cons(hasSw, hasFp);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    const sw1 = (
      al_truthy(hasSw)
        ? hasSw
        : (al_bool((!(tm === null))) && al_equal(al_str(xaAirTermOp(tm)), "switch"))
    );
    const fp1 = (
      al_truthy(hasFp)
        ? hasFp
        : xaBeX64BlkHasFpGetP(xaAirBlkInsts(blk), 0n, xaAirVNinsts(xaAirBlkInsts(blk)))
    );
    return xaBeX64FnHasJtblOrFpP(blks, al_wrap((i + 1n)), n, sw1, fp1);
  }
}

/** Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers. */
export function xaBeX64BlkHasFpGetP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const op = xaAirInstOp(xaAirVInstAt(insts, i));
    return (al_eq(op, sym("l.fp.get")) || al_equal(op, "l.fp.get"));
  })())) {
    return true;
  } else {
    return xaBeX64BlkHasFpGetP(insts, al_wrap((i + 1n)), n);
  }
}

/** Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`. */
export function xaBeX64PeepCollectDataLbls(dNew: unknown, dOld: unknown, refM: unknown): unknown {
  if (((dNew === null) || al_eq(dNew, dOld))) {
    return refM;
  } else {
    const it = head(dNew);
    if ((pairp(it) && (head(it) === 47n))) {
      const l = nth(1n, it);
      return xaBeX64PeepCollectDataLbls(tail(dNew), dOld, (refM.has(l) ? refM : mapPut(refM, l, true)));
    } else {
      return xaBeX64PeepCollectDataLbls(tail(dNew), dOld, refM);
    }
  }
}

/** Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`. */
export function xaBeX64CollectBlkArities(insts: unknown, i: unknown, n: unknown, fnLblMap: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : (symbolp(op0) ? symbolToString(op0) : al_str(op0)));
    if (((al_len(op) > 0n) &&
      (al_at(op, 0n) === 99n) &&
      (al_equal(op, "call") || al_equal(op, "call.u")))) {
      const cname = xaAirVCalleeName(xaAirInstArgs(ins));
      const h = (((cname === null) || (fnLblMap === null)) ? null : (fnLblMap.get(cname) ?? null));
      if (((!(h === null)) && numberp(nth(2n, h)) && (nth(2n, h) >= 0n) && (nth(2n, h) <= 5n))) {
        return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, mapPut(m, nth(0n, h), nth(2n, h)));
      } else {
        return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, m);
      }
    } else {
      return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, m);
    }
  }
}

/** Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function. */
export function xaBeX64CollectFnArities(blks: unknown, i: unknown, n: unknown, fnLblMap: unknown, m: unknown): unknown {
  if (((i >= n) || (fnLblMap === null))) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeX64CollectBlkArities(insts, 0n, xaAirVNinsts(insts), fnLblMap, m);
    const tm = xaAirBlkTerm(blk);
    if ((tm === null)) {
      return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
    } else {
      const top0 = xaAirTermOp(tm);
      const top = (stringp(top0) ? top0 : (symbolp(top0) ? symbolToString(top0) : al_str(top0)));
      if (((al_len(top) > 0n) &&
        (al_at(top, 0n) === 116n) &&
        (al_equal(top, "tailcall") || al_equal(top, "tailcall.u")))) {
        const cname = xaAirVCalleeName(xaAirTermArgs(tm));
        const h = ((cname === null) ? null : (fnLblMap.get(cname) ?? null));
        if (((!(h === null)) && numberp(nth(2n, h)) && (nth(2n, h) >= 0n) && (nth(2n, h) <= 5n))) {
          return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, mapPut(m1, nth(0n, h), nth(2n, h)));
        } else {
          return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
        }
      } else {
        return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
      }
    }
  }
}

/**
 * Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
 * go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
 * and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
 */
export function xaBeX64ParcopyFpo(fr: unknown): unknown {
  if (al_truthy(xaBeX64FrHasSimd(fr))) {
    return null;
  } else if (al_truthy(xaBeX64XmmFreeP(fr, 15n))) {
    return ["xmm15"];
  } else {
    return [null];
  }
}

/**
 * Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
 * its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
 */
export function xaBeX64ResolveParcopyFr(pairs: unknown, fr: unknown): unknown {
  return xaAirRaResolveParcopyFp(pairs, "r11", xaBeX64ParcopyFpo(fr));
}

/** Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label. */
// local
function xaBeX64ExtLblRefs(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 5n) || (op === 6n) || (op === 15n) || (op === 16n) || (op === 180n))) {
      const l = nth(2n, ins);
      return xaBeX64ExtLblRefs(tail(xs), mapPut(m, l, al_wrap(((m.has(l) ? (m.get(l) ?? null) : 0n) + 1n))));
    } else if (((op === 7n) || (op === 8n) || (op === 9n) || (op === 17n) || (op === 47n))) {
      const l = nth(1n, ins);
      return xaBeX64ExtLblRefs(tail(xs), mapPut(m, l, al_wrap(((m.has(l) ? (m.get(l) ?? null) : 0n) + 1n))));
    } else {
      return xaBeX64ExtLblRefs(tail(xs), m);
    }
  }
}

/** True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed. */
// local
function xaBeX64ExtHasIndirectP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 60n)) {
    return true;
  } else {
    return xaBeX64ExtHasIndirectP(tail(xs));
  }
}

/** Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value. */
// local
function xaBeX64ExtSext16(k: unknown): unknown {
  if ((k >= 32768n)) {
    return (k - 65536n);
  } else {
    return k;
  }
}

/** True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix). */
// local
function xaBeX64ExtIndepInsP(ins: unknown, r: unknown): unknown {
  const op = head(ins);
  if (((op === 51n) || (op === 191n))) {
    return true;
  } else if (((op === 1n) ||
    (op === 2n) ||
    (op === 14n) ||
    (op === 22n) ||
    (op === 26n) ||
    (op === 28n) ||
    (op === 38n) ||
    (op === 135n) ||
    (op === 143n) ||
    (op === 245n))) {
    return (al_bool((!(head(tail(ins)) === r))) && al_bool((!(nth(2n, ins) === r))));
  } else if (((op === 4n) || (op === 10n) || (op === 31n) || (op === 141n))) {
    return al_bool((!(head(tail(ins)) === r)));
  } else if ((op === 140n)) {
    return al_bool((!(nth(2n, ins) === r)));
  } else {
    return null;
  }
}

/**
 * Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
 * `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
 */
// local
function xaBeX64ExtSkipU16(r: unknown, xs: unknown, ltM: unknown, lrcM: unknown, inM: unknown, pendM: unknown, fuel: bigint, acc: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 10n) && (head(tail(ins)) === r))) {
      if ((al_len(pendM) === 0n)) {
        return cons(acc, xs);
      } else {
        return null;
      }
    } else if ((op === 0n)) {
      const l = nth(1n, ins);
      if ((inM.has(l) && ((inM.get(l) ?? null) === (lrcM.has(l) ? (lrcM.get(l) ?? null) : 0n)))) {
        return xaBeX64ExtSkipU16(r, tail(xs), ltM, lrcM, inM, (pendM.has(l) ? mapDel(pendM, l) : pendM), al_wrap((fuel - 1n)), cons(ins, acc));
      } else {
        return null;
      }
    } else if (((op === 5n) || (op === 6n))) {
      const l = nth(2n, ins);
      const in1 = mapPut(inM, l, al_wrap(((inM.has(l) ? (inM.get(l) ?? null) : 0n) + 1n)));
      const deadP = xaBeX64PpDeadAtTgtP(r, l, ltM, true);
      const p1 = (al_truthy(deadP) ? pendM : mapPut(pendM, l, true));
      return xaBeX64ExtSkipU16(r, tail(xs), ltM, lrcM, in1, p1, al_wrap((fuel - 1n)), cons(ins, acc));
    } else if (al_truthy(xaBeX64ExtIndepInsP(ins, r))) {
      return xaBeX64ExtSkipU16(r, tail(xs), ltM, lrcM, inM, pendM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/** Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s. */
// local
function xaBeX64ExtTryU16Join(ins: unknown, r1: unknown, ltM: unknown, lrcM: unknown): unknown {
  const r = head(tail(ins));
  if (((r === 4n) ||
    (r === 5n) ||
    (r1 === null) ||
    (!(head(head(r1)) === 31n)) ||
    (!(head(tail(head(r1))) === r)) ||
    (!(al_equal(nth(2n, head(r1)), 65535n))) ||
    (tail(r1) === null) ||
    (!(al_truthy(xaBeX64PpFlagsDeadP(tail(r1), 16n)))))) {
    return null;
  } else {
    const sk = xaBeX64ExtSkipU16(r, tail(r1), ltM, lrcM, new Map(), new Map(), 28n, null);
    if ((sk === null)) {
      return null;
    } else {
      const preRev = head(sk);
      const c2 = tail(sk);
      const ci = head(c2);
      if ((!((head(ci) === 10n) &&
        (head(tail(ci)) === r) &&
        numberp(nth(2n, ci)) &&
        (nth(2n, ci) >= 0n) &&
        (nth(2n, ci) <= 65535n) &&
        pairp(tail(c2)) &&
        ((head(head(tail(c2))) === 5n) || (head(head(tail(c2))) === 6n)) &&
        (al_equal(head(tail(head(tail(c2)))), "e") || al_equal(head(tail(head(tail(c2)))), "ne")) &&
        al_truthy(xaBeX64PpDeadAtTgtP(r, nth(2n, head(tail(c2))), ltM, true)) &&
        al_truthy(xaBeX64PpFlagsDeadP((ltM.get(nth(2n, head(tail(c2)))) ?? null), 16n))))) {
        return null;
      } else {
        const sk1 = xaBeX64ExtSext16(nth(2n, ci));
        const j1 = head(tail(c2));
        const r3 = tail(tail(c2));
        const mid = xaAppendFast(preRev, [ins]);
        if ((al_truthy(xaBeX64PpOverwritesSoonP(r, r3, ltM, 12n)) &&
          al_truthy(xaBeX64PpFlagsDeadP(r3, 16n)))) {
          return cons(cons(j1, cons([10n, r, sk1], mid)), r3);
        } else if ((pairp(r3) &&
          (head(head(r3)) === 10n) &&
          (head(tail(head(r3))) === r) &&
          numberp(nth(2n, head(r3))) &&
          (nth(2n, head(r3)) >= 0n) &&
          (nth(2n, head(r3)) <= 65535n) &&
          pairp(tail(r3)) &&
          ((head(head(tail(r3))) === 5n) || (head(head(tail(r3))) === 6n)) &&
          (al_equal(head(tail(head(tail(r3)))), "e") || al_equal(head(tail(head(tail(r3)))), "ne")) &&
          al_truthy(xaBeX64PpDeadAtTgtP(r, nth(2n, head(tail(r3))), ltM, true)) &&
          al_truthy(xaBeX64PpFlagsDeadP((ltM.get(nth(2n, head(tail(r3)))) ?? null), 16n)) &&
          al_truthy(xaBeX64PpFlagsDeadP(tail(tail(r3)), 16n)) &&
          al_truthy(xaBeX64PpOverwritesSoonP(r, tail(tail(r3)), ltM, 16n)))) {
          return cons(
            cons(
              head(tail(r3)),
              cons([10n, r, xaBeX64ExtSext16(nth(2n, head(r3)))], cons(j1, cons([10n, r, sk1], mid)))
            ),
            tail(tail(r3))
          );
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
 * rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
 */
// local
function xaBeX64ExtScanU16Pair(r1: unknown, xs: unknown, ltM: unknown, fuel: bigint, acc: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rest = tail(xs);
    if (((op === 143n) &&
      (!(head(tail(ins)) === r1)) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      (!(nth(2n, ins) === r1)) &&
      pairp(rest) &&
      (head(head(rest)) === 31n) &&
      (head(tail(head(rest))) === head(tail(ins))) &&
      al_equal(nth(2n, head(rest)), 65535n) &&
      pairp(tail(rest)) &&
      (head(head(tail(rest))) === 22n) &&
      pairp(tail(tail(rest))) &&
      ((head(head(tail(tail(rest)))) === 5n) || (head(head(tail(tail(rest)))) === 6n)) &&
      (al_equal(head(tail(head(tail(tail(rest))))), "e") ||
        al_equal(head(tail(head(tail(tail(rest))))), "ne")))) {
      const r2 = head(tail(ins));
      const cmpi = head(tail(rest));
      const jcc = head(tail(tail(rest)));
      const tail_2 = tail(tail(tail(rest)));
      const ca = head(tail(cmpi));
      const cb = nth(2n, cmpi);
      if (((((ca === r1) && (cb === r2)) || ((ca === r2) && (cb === r1))) &&
        al_truthy(xaBeX64PpFlagsDeadP(tail_2, 16n)) &&
        al_truthy(xaBeX64PpFlagsDeadP((ltM.get(nth(2n, jcc)) ?? null), 16n)) &&
        al_truthy(xaBeX64PpDeadAtTgtP(r1, nth(2n, jcc), ltM, true)) &&
        al_truthy(xaBeX64PpDeadAtTgtP(r2, nth(2n, jcc), ltM, true)) &&
        al_truthy(xaBeX64PpOverwritesSoonP(r1, tail_2, ltM, 16n)) &&
        al_truthy(xaBeX64PpOverwritesSoonP(r2, tail_2, ltM, 16n)))) {
        return cons(cons(jcc, cons(cmpi, cons(ins, acc))), tail_2);
      } else {
        return null;
      }
    } else if (((op === 10n) &&
      (head(tail(ins)) === r1) &&
      numberp(nth(2n, ins)) &&
      (nth(2n, ins) >= 0n) &&
      (nth(2n, ins) <= 65535n) &&
      pairp(rest) &&
      (head(head(rest)) === 140n) &&
      (al_equal(head(tail(head(rest))), "e") || al_equal(head(tail(head(rest))), "ne")) &&
      (!(nth(2n, head(rest)) === r1)) &&
      al_truthy(xaBeX64PpFlagsDeadP(tail(rest), 16n)))) {
      return xaBeX64ExtScanU16Pair(r1, tail(rest), ltM, al_wrap((fuel - 2n)), cons(head(rest), cons([10n, r1, xaBeX64ExtSext16(nth(2n, ins))], acc)));
    } else if ((((op === 5n) || (op === 6n)) && al_truthy(xaBeX64PpDeadAtTgtP(r1, nth(2n, ins), ltM, true)))) {
      return xaBeX64ExtScanU16Pair(r1, rest, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else if (al_truthy(xaBeX64ExtIndepInsP(ins, r1))) {
      return xaBeX64ExtScanU16Pair(r1, rest, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/** Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask. */
// local
function xaBeX64ExtTryU16Pair(ins: unknown, r1: unknown, ltM: unknown): unknown {
  const r = head(tail(ins));
  if (((r === 4n) ||
    (r === 5n) ||
    (r1 === null) ||
    (!(head(head(r1)) === 31n)) ||
    (!(head(tail(head(r1))) === r)) ||
    (!(al_equal(nth(2n, head(r1)), 65535n))) ||
    (tail(r1) === null) ||
    (!(al_truthy(xaBeX64PpFlagsDeadP(tail(r1), 16n)))))) {
    return null;
  } else {
    return xaBeX64ExtScanU16Pair(r, tail(r1), ltM, 24n, [ins]);
  }
}

/** Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies. */
// local
function xaBeX64ExtTryLeaMem(ins: unknown, r1: unknown, ltM: unknown): unknown {
  if (((r1 === null) || (!(nth(4n, ins) === 0n)))) {
    return null;
  } else {
    const tmp = nth(1n, ins);
    const b = nth(2n, ins);
    const ix = nth(3n, ins);
    const d0 = nth(5n, ins);
    const i1 = head(r1);
    const op1 = head(i1);
    const r2 = tail(r1);
    if (((tmp === 4n) || (tmp === 5n) || (ix === 4n))) {
      return null;
    } else if (((op1 === 38n) &&
      (nth(2n, i1) === tmp) &&
      (!(tmp === b)) &&
      (!(tmp === ix)) &&
      (!(head(tail(i1)) === tmp)) &&
      (!(head(tail(i1)) === b)) &&
      (!(head(tail(i1)) === ix)) &&
      pairp(r2) &&
      (head(head(r2)) === 34n) &&
      (head(tail(head(r2))) === head(tail(i1))) &&
      pairp(tail(r2)) &&
      (head(head(tail(r2))) === 38n) &&
      (head(tail(head(tail(r2)))) === tmp) &&
      (nth(2n, head(tail(r2))) === tmp) &&
      al_truthy(xaBeX64I32Fits((d0 + nth(3n, i1)))) &&
      al_truthy(xaBeX64I32Fits((d0 + nth(3n, head(tail(r2)))))) &&
      (!((b === 5n) && (((d0 + nth(3n, i1)) < 0n) || ((d0 + nth(3n, head(tail(r2)))) < 0n)))))) {
      return cons(
        [
          [40n, tmp, b, ix, (d0 + nth(3n, head(tail(r2))))],
          head(r2),
          [40n, head(tail(i1)), b, ix, (d0 + nth(3n, i1))]
        ],
        tail(tail(r2))
      );
    } else if ((((op1 === 2n) || (op1 === 38n)) &&
      (nth(2n, i1) === tmp) &&
      al_truthy(xaBeX64I32Fits((d0 + nth(3n, i1)))) &&
      (!((b === 5n) && ((d0 + nth(3n, i1)) < 0n))) &&
      ((head(tail(i1)) === tmp) || al_truthy(xaBeX64PpOverwritesSoonP(tmp, r2, ltM, 12n))))) {
      return cons([[((op1 === 2n) ? 187n : 40n), head(tail(i1)), b, ix, (d0 + nth(3n, i1))]], r2);
    } else if ((((op1 === 3n) || (op1 === 39n)) &&
      (nth(1n, i1) === tmp) &&
      (!(nth(3n, i1) === tmp)) &&
      al_truthy(xaBeX64I32Fits((d0 + nth(2n, i1)))) &&
      (!((b === 5n) && ((d0 + nth(2n, i1)) < 0n))) &&
      al_truthy(xaBeX64PpOverwritesSoonP(tmp, r2, ltM, 12n)))) {
      return cons([[((op1 === 3n) ? 188n : 41n), b, ix, nth(3n, i1), (d0 + nth(2n, i1))]], r2);
    } else {
      return null;
    }
  }
}

/** Linear pass for extended u16-mask elision and `lea` + indexed load/store folding. */
// local
function xaBeX64ExtU16LeaLoop(xs: unknown, ltM: unknown, lrcM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 143n) && (!(xaBeX64ExtTryU16Join(ins, r1, ltM, lrcM) === null)))) {
      const m = xaBeX64ExtTryU16Join(ins, r1, ltM, lrcM);
      return xaBeX64ExtU16LeaLoop(tail(m), ltM, lrcM, append(head(m), acc));
    } else if (((op === 148n) && (!(xaBeX64ExtTryLeaMem(ins, r1, ltM) === null)))) {
      const m = xaBeX64ExtTryLeaMem(ins, r1, ltM);
      return xaBeX64ExtU16LeaLoop(tail(m), ltM, lrcM, append(head(m), acc));
    } else {
      return xaBeX64ExtU16LeaLoop(r1, ltM, lrcM, cons(ins, acc));
    }
  }
}

/** Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding). */
// local
function xaBeX64ExtU16PairLoop(xs: unknown, ltM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 143n) && (!(xaBeX64ExtTryU16Pair(ins, r1, ltM) === null)))) {
      const m = xaBeX64ExtTryU16Pair(ins, r1, ltM);
      return xaBeX64ExtU16PairLoop(tail(m), ltM, append(head(m), acc));
    } else {
      return xaBeX64ExtU16PairLoop(r1, ltM, cons(ins, acc));
    }
  }
}

/** Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative). */
// local
function xaBeX64ExtDefMask(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 3n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 10n:
    case 13n:
    case 18n:
    case 20n:
    case 21n:
    case 22n:
    case 28n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 50n:
    case 51n:
    case 71n:
    case 75n:
    case 136n:
    case 142n:
    case 144n:
    case 186n:
    case 188n:
    case 190n:
    case 191n:
    case 210n:
    case 211n:
    case 248n:
    {
      return 0n;
    }
    case 17n:
    {
      return 2048n;
    }
    case 1n:
    case 2n:
    case 4n:
    case 11n:
    case 12n:
    case 14n:
    case 15n:
    case 16n:
    case 19n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 29n:
    case 30n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 56n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 67n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 138n:
    case 207n:
    case 139n:
    case 141n:
    case 143n:
    case 148n:
    case 163n:
    case 183n:
    case 187n:
    case 189n:
    case 245n:
    case 246n:
    case 247n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 76n:
    case 140n:
    case 145n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 52n:
    {
      return 4n;
    }
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 238n:
    {
      return 5n;
    }
    default:
    {
      return 65535n;
    }
  }
}

/** Clear bit `r` from a 16-bit GPR mask. */
// local
function xaBeX64ExtClr(m: unknown, r: unknown): unknown {
  return (m & (65535n ^ al_wrap((1n << (r & 63n)))));
}

/** Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls). */
// local
function xaBeX64ExtStepU16m(ins: unknown, u8: unknown, u16: unknown, lo: unknown): unknown {
  const op = head(ins);
  if (((op === 0n) || (op === 9n) || (op === 59n) || (op === 60n))) {
    return [0n, 0n, 0n];
  } else if (((op === 38n) || (op === 40n))) {
    const b = al_wrap((1n << (head(tail(ins)) & 63n)));
    return [(u8 | b), (u16 | b), (lo | b)];
  } else if (((op === 31n) && numberp(nth(2n, ins)) && (nth(2n, ins) >= 0n) && (nth(2n, ins) <= 65535n))) {
    const d = head(tail(ins));
    const b = al_wrap((1n << (d & 63n)));
    const k = nth(2n, ins);
    return [
      ((k <= 255n) ? (u8 | b) : xaBeX64ExtClr(u8, d)),
      (u16 | b),
      ((k <= 60000n) ? (lo | b) : xaBeX64ExtClr(lo, d))
    ];
  } else if (((op === 34n) &&
    al_equal(nth(2n, ins), 8n) &&
    (!((u8 & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)))) {
    const d = head(tail(ins));
    const b = al_wrap((1n << (d & 63n)));
    return [xaBeX64ExtClr(u8, d), (u16 | b), xaBeX64ExtClr(lo, d)];
  } else if (((op === 25n) &&
    (!((u16 & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)) &&
    (!((u16 & al_wrap((1n << (nth(2n, ins) & 63n)))) === 0n)))) {
    const d = head(tail(ins));
    return [xaBeX64ExtClr(u8, d), (u16 | al_wrap((1n << (d & 63n)))), xaBeX64ExtClr(lo, d)];
  } else if (((op === 33n) &&
    al_equal(nth(2n, ins), 65535n) &&
    (!((u16 & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)))) {
    const d = head(tail(ins));
    return [xaBeX64ExtClr(u8, d), (u16 | al_wrap((1n << (d & 63n)))), xaBeX64ExtClr(lo, d)];
  } else if (((op === 32n) &&
    numberp(nth(2n, ins)) &&
    (nth(2n, ins) >= 0n) &&
    (nth(2n, ins) <= 65535n) &&
    (!((u16 & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)))) {
    const d = head(tail(ins));
    return [xaBeX64ExtClr(u8, d), (u16 | al_wrap((1n << (d & 63n)))), xaBeX64ExtClr(lo, d)];
  } else if ((op === 1n)) {
    const d = head(tail(ins));
    const s = nth(2n, ins);
    const bd = al_wrap((1n << (d & 63n)));
    const bs = al_wrap((1n << (s & 63n)));
    return [
      (((u8 & bs) === 0n) ? xaBeX64ExtClr(u8, d) : (u8 | bd)),
      (((u16 & bs) === 0n) ? xaBeX64ExtClr(u16, d) : (u16 | bd)),
      (((lo & bs) === 0n) ? xaBeX64ExtClr(lo, d) : (lo | bd))
    ];
  } else if (((op === 14n) &&
    numberp(nth(3n, ins)) &&
    (nth(3n, ins) >= 0n) &&
    (nth(3n, ins) <= 4096n) &&
    (!((lo & al_wrap((1n << (nth(2n, ins) & 63n)))) === 0n)))) {
    const d = head(tail(ins));
    const b = al_wrap((1n << (d & 63n)));
    return [xaBeX64ExtClr(u8, d), (u16 | b), xaBeX64ExtClr(lo, d)];
  } else {
    const km = (65535n ^ xaBeX64ExtDefMask(ins));
    return [(u8 & km), (u16 & km), (lo & km)];
  }
}

/** Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16. */
// local
function xaBeX64ExtBs16Loop(xs: unknown, ltM: unknown, lrc: unknown, u8: unknown, u16: unknown, lo: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 28n) &&
      (head(tail(ins)) === nth(2n, ins)) &&
      pairp(r1) &&
      ((head(head(r1)) === 5n) || (head(head(r1)) === 6n)) &&
      al_equal(head(tail(head(r1))), "s") &&
      pairp(tail(r1)) &&
      (head(head(tail(r1))) === 10n) &&
      (head(tail(head(tail(r1)))) === head(tail(ins))) &&
      numberp(nth(2n, head(tail(r1)))) &&
      (nth(2n, head(tail(r1))) >= 0n) &&
      (nth(2n, head(tail(r1))) <= 60000n) &&
      pairp(tail(tail(r1))) &&
      ((head(head(tail(tail(r1)))) === 5n) || (head(head(tail(tail(r1)))) === 6n)) &&
      al_equal(head(tail(head(tail(tail(r1))))), "g"))) {
      const b = al_wrap((1n << (head(tail(ins)) & 63n)));
      return xaBeX64ExtBs16Loop(tail(tail(tail(r1))), ltM, lrc, u8, (u16 | b), (lo | b), cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc)))));
    } else if (((op === 10n) &&
      numberp(nth(2n, ins)) &&
      (nth(2n, ins) >= 65535n) &&
      (!((u16 & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)) &&
      pairp(r1) &&
      ((head(head(r1)) === 5n) || (head(head(r1)) === 6n)) &&
      al_equal(head(tail(head(r1))), "a") &&
      al_truthy(xaBeX64PpFlagsDeadP(tail(r1), 16n)))) {
      return xaBeX64ExtBs16Loop(tail(r1), ltM, lrc, u8, u16, lo, acc);
    } else if (((op === 56n) &&
      (!(head(tail(ins)) === nth(2n, ins))) &&
      (!(xaBeX64ExtMatchCsumFold(ins, r1, lrc) === null)))) {
      const mf = xaBeX64ExtMatchCsumFold(ins, r1, lrc);
      const res = nth(0n, mf);
      const oth = nth(1n, mf);
      const hasCl = nth(4n, mf);
      return xaBeX64ExtBs16Loop(nth(2n, mf), ltM, lrc, (al_truthy(hasCl) ? 0n : xaBeX64ExtClr(xaBeX64ExtClr(u8, res), oth)), (
        al_truthy(hasCl)
          ? al_wrap((1n << (res & 63n)))
          : (xaBeX64ExtClr(u16, oth) | al_wrap((1n << (res & 63n))))
      ), (al_truthy(hasCl) ? 0n : xaBeX64ExtClr(xaBeX64ExtClr(lo, res), oth)), append(nth(3n, mf), acc));
    } else if (((op === 1n) &&
      (!(head(tail(ins)) === nth(2n, ins))) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      (!((u16 & al_wrap((1n << (nth(2n, ins) & 63n)))) === 0n)) &&
      pairp(r1) &&
      al_equal(head(r1), [35n, head(tail(ins)), 8n]) &&
      pairp(tail(r1)) &&
      al_equal(head(tail(r1)), [34n, nth(2n, ins), 8n]) &&
      pairp(tail(tail(r1))) &&
      al_equal(head(tail(tail(r1))), [31n, nth(2n, ins), 65280n]) &&
      pairp(tail(tail(tail(r1)))) &&
      al_equal(head(tail(tail(tail(r1)))), [25n, head(tail(ins)), nth(2n, ins)]) &&
      al_truthy(xaBeX64PpOverwritesSoonP(nth(2n, ins), tail(tail(tail(tail(r1)))), ltM, 20n)) &&
      al_truthy(xaBeX64PpFlagsDeadP(tail(tail(tail(tail(r1)))), 16n)))) {
      const a = head(tail(ins));
      const v = nth(2n, ins);
      return xaBeX64ExtBs16Loop(tail(tail(tail(tail(r1)))), ltM, lrc, xaBeX64ExtClr(u8, a), (u16 | al_wrap((1n << (a & 63n)))), xaBeX64ExtClr(lo, a), cons([35n, a, 16n], cons([138n, a], cons([1n, a, v], acc))));
    } else if (((op === 1n) &&
      (!(head(tail(ins)) === nth(2n, ins))) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      (!((u16 & al_wrap((1n << (nth(2n, ins) & 63n)))) === 0n)) &&
      pairp(r1) &&
      al_equal(head(r1), [35n, head(tail(ins)), 8n]) &&
      pairp(tail(r1)) &&
      (head(head(tail(r1))) === 1n) &&
      (nth(2n, head(tail(r1))) === nth(2n, ins)) &&
      al_truthy((() => {
        const a = head(tail(ins));
        const v = nth(2n, ins);
        const b = head(tail(head(tail(r1))));
        const r3 = tail(tail(r1));
        return (
          (!(b === a))
            ? (
              (!(b === v))
                ? (
                  (!(b === 4n))
                    ? (
                      (!(b === 5n))
                        ? (
                          pairp(r3)
                            ? (
                              al_equal(head(r3), [34n, b, 8n])
                                ? (
                                  pairp(tail(r3))
                                    ? (
                                      al_equal(head(tail(r3)), [31n, b, 65280n])
                                        ? (
                                          pairp(tail(tail(r3)))
                                            ? (
                                              al_equal(head(tail(tail(r3))), [25n, a, b])
                                                ? (
                                                  al_truthy(xaBeX64PpOverwritesSoonP(b, tail(tail(tail(r3))), ltM, 20n))
                                                    ? xaBeX64PpFlagsDeadP(tail(tail(tail(r3))), 16n)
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
                )
                : null
            )
            : null
        );
      })()))) {
      const a = head(tail(ins));
      const v = nth(2n, ins);
      const tail_2 = tail(tail(tail(tail(tail(r1)))));
      return xaBeX64ExtBs16Loop(tail_2, ltM, lrc, xaBeX64ExtClr(u8, a), (u16 | al_wrap((1n << (a & 63n)))), xaBeX64ExtClr(lo, a), cons([35n, a, 16n], cons([138n, a], cons([1n, a, v], acc))));
    } else {
      const st = xaBeX64ExtStepU16m(ins, u8, u16, lo);
      return xaBeX64ExtBs16Loop(r1, ltM, lrc, nth(0n, st), nth(1n, st), nth(2n, st), cons(ins, acc));
    }
  }
}

/** Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`. */
// local
function xaBeX64ExtMatchF16(xs: unknown, dst: unknown, src: unknown): unknown {
  if ((pairp(xs) &&
    al_equal(head(xs), [1n, dst, src]) &&
    pairp(tail(xs)) &&
    al_equal(head(tail(xs)), [31n, dst, 65535n]) &&
    pairp(tail(tail(xs))) &&
    al_equal(head(tail(tail(xs))), [35n, src, 16n]) &&
    pairp(tail(tail(tail(xs)))) &&
    al_equal(head(tail(tail(tail(xs)))), [23n, dst, src]))) {
    return cons(
      [head(tail(tail(tail(xs)))), head(tail(tail(xs))), head(tail(xs)), head(xs)],
      tail(tail(tail(tail(xs))))
    );
  } else {
    return null;
  }
}

/**
 * Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
 * and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
 */
// local
function xaBeX64ExtMatchCsumFold(ins: unknown, r1: unknown, lrc: unknown): unknown {
  const d = head(tail(ins));
  const s = nth(2n, ins);
  if ((!(pairp(r1) &&
    al_equal(head(r1), [35n, s, 32n]) &&
    pairp(tail(r1)) &&
    al_equal(head(tail(r1)), [23n, d, s])))) {
    return null;
  } else {
    const p0 = [head(tail(r1)), head(r1), ins];
    const m1 = xaBeX64ExtMatchF16(tail(tail(r1)), s, d);
    if ((m1 === null)) {
      return null;
    } else {
      const m2 = xaBeX64ExtMatchF16(tail(m1), d, s);
      if ((m2 === null)) {
        return null;
      } else {
        const m3 = xaBeX64ExtMatchF16(tail(m2), s, d);
        if ((m3 === null)) {
          return null;
        } else {
          const acc0 = append(head(m3), append(head(m2), append(head(m1), p0)));
          const t0 = tail(m3);
          const hasX = (pairp(t0) && al_equal(head(t0), [33n, s, 65535n]));
          const acc1 = (al_truthy(hasX) ? cons(head(t0), acc0) : acc0);
          const t1 = (al_truthy(hasX) ? tail(t0) : t0);
          const hasCl = (
            al_truthy(hasX)
              ? (
                pairp(t1) &&
                (
                  (al_bool((head(head(t1)) === 5n)) || al_bool((head(head(t1)) === 6n))) &&
                  (
                    al_equal(head(tail(head(t1))), "ne") &&
                    (
                      pairp(tail(t1)) &&
                      (
                        al_equal(head(tail(t1)), [4n, s, 65535n]) &&
                        (
                          pairp(tail(tail(t1))) &&
                          (
                            al_equal(head(tail(tail(t1))), [0n, nth(2n, head(t1))]) &&
                            al_bool(((lrc.has(nth(2n, head(t1))) ? (lrc.get(nth(2n, head(t1))) ?? null) : 0n) === 1n))
                          )
                        )
                      )
                    )
                  )
                )
              )
              : null
          );
          if (al_truthy(hasCl)) {
            return [
              s,
              d,
              tail(tail(tail(t1))),
              cons(head(tail(tail(t1))), cons(head(tail(t1)), cons(head(t1), acc1))),
              true
            ];
          } else {
            return [s, d, t1, acc1, null];
          }
        }
      }
    }
  }
}

/**
 * Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
 * `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
 */
// local
function xaBeX64ExtTryZext32(ins: unknown, r1: unknown, ltM: unknown): unknown {
  const m = head(tail(ins));
  if (((m === 4n) || (m === 5n) || (!(al_equal(nth(2n, ins), 4294967295n))) || (r1 === null))) {
    return null;
  } else {
    const i1 = head(r1);
    const r2 = tail(r1);
    if (((head(i1) === 1n) &&
      (!(head(tail(i1)) === m)) &&
      (!(nth(2n, i1) === m)) &&
      (!(head(tail(i1)) === 4n)) &&
      (!(head(tail(i1)) === 5n)) &&
      pairp(r2) &&
      (head(head(r2)) === 26n) &&
      (head(tail(head(r2))) === head(tail(i1))) &&
      (nth(2n, head(r2)) === m) &&
      al_truthy(xaBeX64PpFlagsDeadP(tail(r2), 16n)))) {
      const d = head(tail(i1));
      const s = nth(2n, i1);
      const tail_2 = tail(r2);
      const p2 = xaBeX64ExtScanZext32Second(m, tail_2, ltM, 4n, null);
      if ((!(p2 === null))) {
        return cons(xaAppendFast(head(p2), [[56n, d, s]]), tail(p2));
      } else if (al_truthy(xaBeX64PpOverwritesSoonP(m, tail_2, ltM, 12n))) {
        return cons([[56n, d, s]], tail_2);
      } else {
        return null;
      }
    } else if (((head(i1) === 26n) &&
      (head(tail(i1)) === m) &&
      (!(nth(2n, i1) === m)) &&
      al_truthy(xaBeX64PpFlagsDeadP(r2, 16n)))) {
      return cons([[56n, m, nth(2n, i1)]], r2);
    } else {
      return null;
    }
  }
}

/** Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`. */
// local
function xaBeX64ExtScanZext32Second(m: unknown, xs: unknown, ltM: unknown, fuel: bigint, acc: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rest = tail(xs);
    if (((op === 26n) &&
      (head(tail(ins)) === m) &&
      (!(nth(2n, ins) === m)) &&
      al_truthy(xaBeX64PpFlagsDeadP(rest, 16n)))) {
      return cons(cons([56n, m, nth(2n, ins)], acc), rest);
    } else if ((((op === 35n) || (op === 34n) || (op === 36n) || (op === 11n) || (op === 12n)) &&
      (!(head(tail(ins)) === m)))) {
      return xaBeX64ExtScanZext32Second(m, rest, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else if ((((op === 23n) || (op === 24n) || (op === 25n) || (op === 27n) || (op === 1n)) &&
      (!(head(tail(ins)) === m)) &&
      (!(nth(2n, ins) === m)))) {
      return xaBeX64ExtScanZext32Second(m, rest, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/** Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks. */
// local
function xaBeX64ExtZextDupLoop(xs: unknown, ltM: unknown, pA: unknown, pB: unknown, pCc: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 4n) && (!(xaBeX64ExtTryZext32(ins, r1, ltM) === null)))) {
      const m = xaBeX64ExtTryZext32(ins, r1, ltM);
      return xaBeX64ExtZextDupLoop(tail(m), ltM, -1n, -1n, "", append(head(m), acc));
    } else if (((op === 22n) &&
      pairp(r1) &&
      ((head(head(r1)) === 5n) || (head(head(r1)) === 6n)) &&
      al_truthy(xaBeX64SpTrapLblP(nth(2n, head(r1)), ltM)))) {
      const a = head(tail(ins));
      const b = nth(2n, ins);
      const cc = head(tail(head(r1)));
      if (((a === pA) && (b === pB) && al_equal(cc, pCc) && al_truthy(xaBeX64PpFlagsDeadP(tail(r1), 16n)))) {
        return xaBeX64ExtZextDupLoop(tail(r1), ltM, pA, pB, pCc, acc);
      } else {
        return xaBeX64ExtZextDupLoop(tail(r1), ltM, a, b, cc, cons(head(r1), cons(ins, acc)));
      }
    } else if (((op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 21n) ||
      (op === 59n) ||
      (op === 60n))) {
      return xaBeX64ExtZextDupLoop(r1, ltM, -1n, -1n, "", cons(ins, acc));
    } else {
      const dm = xaBeX64ExtDefMask(ins);
      const keep = (
        al_bool((pA >= 0n)) &&
        (
          al_bool(((dm & al_wrap((1n << (pA & 63n)))) === 0n)) &&
          al_bool(((dm & al_wrap((1n << (pB & 63n)))) === 0n))
        )
      );
      return xaBeX64ExtZextDupLoop(r1, ltM, (al_truthy(keep) ? pA : -1n), (al_truthy(keep) ? pB : -1n), (al_truthy(keep) ? pCc : ""), cons(ins, acc));
    }
  }
}

/**
 * Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
 * Fails closed if the function contains any indirect register jump (`op 60`).
 */
export function xaBeX64PpExtPass(ir: unknown): unknown {
  if (((ir === null) || al_truthy(xaBeX64ExtHasIndirectP(ir)))) {
    return ir;
  } else {
    const lt1 = xaBeX64PpLblTails(ir, new Map());
    const lrc1 = xaBeX64ExtLblRefs(ir, new Map());
    const ir1 = xaBeX64ExtU16LeaLoop(ir, lt1, lrc1, null);
    const lt2 = xaBeX64PpLblTails(ir1, new Map());
    const ir2 = xaBeX64ExtU16PairLoop(ir1, lt2, null);
    const lt3 = xaBeX64PpLblTails(ir2, new Map());
    const lrc3 = xaBeX64ExtLblRefs(ir2, new Map());
    const ir3 = xaBeX64ExtBs16Loop(ir2, lt3, lrc3, 0n, 0n, 0n, null);
    const lt4 = xaBeX64PpLblTails(ir3, new Map());
    return xaBeX64ExtZextDupLoop(ir3, lt4, -1n, -1n, "", null);
  }
}

/**
 * Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
 * Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
 */
// local
function xaBeX64SpScanRbp(xs: unknown, badM: unknown, offsM: unknown): unknown {
  if ((xs === null)) {
    return cons(badM, offsM);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 2n) && (nth(2n, ins) === 5n))) {
      if (((head(tail(ins)) === 5n) || (head(tail(ins)) === 4n))) {
        return null;
      } else {
        const off = nth(3n, ins);
        return xaBeX64SpScanRbp(tail(xs), (((off >= -8n) || (!((off & 7n) === 0n))) ? mapPut(badM, off, true) : badM), mapPut(offsM, off, al_wrap(((offsM.has(off) ? (offsM.get(off) ?? null) : 0n) + 1n))));
      }
    } else if ((((op === 3n) || (op === 142n)) && (nth(1n, ins) === 5n))) {
      if (((op === 3n) && ((nth(3n, ins) === 5n) || (nth(3n, ins) === 4n)))) {
        return null;
      } else {
        const off = nth(2n, ins);
        return xaBeX64SpScanRbp(tail(xs), (((off >= -8n) || (!((off & 7n) === 0n))) ? mapPut(badM, off, true) : badM), mapPut(offsM, off, al_wrap(((offsM.has(off) ? (offsM.get(off) ?? null) : 0n) + 1n))));
      }
    } else if ((al_equal(ins, [18n, 5n]) ||
      al_equal(ins, [19n, 5n]) ||
      al_equal(ins, [1n, 5n, 4n]) ||
      al_equal(ins, [1n, 4n, 5n]))) {
      return xaBeX64SpScanRbp(tail(xs), badM, offsM);
    } else if ((al_truthy(xaBeX64SpMentionsRegP(ins, 5n)) || al_truthy(xaBeX64SpMentionsRegP(ins, 4n)))) {
      return null;
    } else {
      return xaBeX64SpScanRbp(tail(xs), badM, offsM);
    }
  }
}

/** True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops). */
// local
function xaBeX64SpMentionsRegP(ins: unknown, r: unknown): unknown {
  const op = head(ins);
  if (((op === 0n) ||
    (op === 5n) ||
    (op === 6n) ||
    (op === 7n) ||
    (op === 8n) ||
    (op === 9n) ||
    (op === 20n) ||
    (op === 21n) ||
    (op === 50n) ||
    (op === 51n) ||
    (op === 52n) ||
    (op === 75n) ||
    (op === 186n) ||
    (op === 191n))) {
    return null;
  } else if (((op === 1n) ||
    (op === 2n) ||
    (op === 14n) ||
    (op === 22n) ||
    (op === 23n) ||
    (op === 24n) ||
    (op === 25n) ||
    (op === 26n) ||
    (op === 27n) ||
    (op === 28n) ||
    (op === 29n) ||
    (op === 30n) ||
    (op === 37n) ||
    (op === 38n) ||
    (op === 56n) ||
    (op === 69n) ||
    (op === 77n) ||
    (op === 78n) ||
    (op === 135n) ||
    (op === 139n) ||
    (op === 143n) ||
    (op === 245n) ||
    (op === 163n) ||
    (op === 189n))) {
    return (al_bool((nth(1n, ins) === r)) || al_bool((nth(2n, ins) === r)));
  } else if (((op === 3n) ||
    (op === 39n) ||
    (op === 72n) ||
    (op === 73n) ||
    (op === 74n) ||
    (op === 136n) ||
    (op === 144n))) {
    return (al_bool((nth(1n, ins) === r)) || al_bool((nth(3n, ins) === r)));
  } else if (((op === 4n) ||
    (op === 10n) ||
    (op === 11n) ||
    (op === 12n) ||
    (op === 13n) ||
    (op === 15n) ||
    (op === 16n) ||
    (op === 18n) ||
    (op === 19n) ||
    (op === 31n) ||
    (op === 32n) ||
    (op === 33n) ||
    (op === 34n) ||
    (op === 35n) ||
    (op === 36n) ||
    (op === 57n) ||
    (op === 58n) ||
    (op === 61n) ||
    (op === 62n) ||
    (op === 63n) ||
    (op === 64n) ||
    (op === 65n) ||
    (op === 66n) ||
    (op === 238n) ||
    (op === 67n) ||
    (op === 70n) ||
    (op === 137n) ||
    (op === 138n) ||
    (op === 207n) ||
    (op === 141n) ||
    (op === 142n) ||
    (op === 183n))) {
    return al_bool((nth(1n, ins) === r));
  } else if (((op === 40n) ||
    (op === 41n) ||
    (op === 42n) ||
    (op === 43n) ||
    (op === 44n) ||
    (op === 45n) ||
    (op === 120n) ||
    (op === 148n) ||
    (op === 187n) ||
    (op === 188n) ||
    (op === 190n) ||
    (op === 246n) ||
    (op === 247n) ||
    (op === 248n))) {
    return (
      al_bool((nth(1n, ins) === r)) ||
      (al_bool((nth(2n, ins) === r)) || al_bool((nth(3n, ins) === r)))
    );
  } else if (((op === 76n) || (op === 145n))) {
    return (al_bool((nth(2n, ins) === r)) || al_bool((nth(3n, ins) === r)));
  } else if (((op === 17n) || (op === 140n))) {
    return al_bool((nth(2n, ins) === r));
  } else {
    return true;
  }
}

/** Index instructions into a vector and map each local label `(0 L)` to its vector index. */
// local
function xaBeX64SpIndexIr(xs: unknown, idx: unknown, lblM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(vec(...reverse(acc)), lblM);
  } else {
    const ins = head(xs);
    const lm1 = ((head(ins) === 0n) ? mapPut(lblM, nth(1n, ins), idx) : lblM);
    return xaBeX64SpIndexIr(tail(xs), al_wrap((idx + 1n)), lm1, cons(ins, acc));
  }
}

/** Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls). */
// local
function xaBeX64SpCsDefs(v: unknown, i: unknown, n: unknown, saveOffM: unknown, cntM: unknown, idxM: unknown): unknown {
  if ((i >= n)) {
    return cons(cntM, idxM);
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (((op === 9n) || ((op === 2n) && (nth(2n, ins) === 5n) && saveOffM.has(nth(3n, ins))))) {
      return xaBeX64SpCsDefs(v, al_wrap((i + 1n)), n, saveOffM, cntM, idxM);
    } else {
      const dm = (xaBeX64ExtDefMask(ins) & 61448n);
      if ((dm === 0n)) {
        return xaBeX64SpCsDefs(v, al_wrap((i + 1n)), n, saveOffM, cntM, idxM);
      } else {
        const c1 = xaBeX64SpAddCsBits(dm, cntM, [3n, 12n, 13n, 14n, 15n]);
        const ix1 = xaBeX64SpSetCsIdx(dm, i, idxM, [3n, 12n, 13n, 14n, 15n]);
        return xaBeX64SpCsDefs(v, al_wrap((i + 1n)), n, saveOffM, c1, ix1);
      }
    }
  }
}

/** Increment def counts for callee-saved regs set in bitmask `dm`. */
// local
function xaBeX64SpAddCsBits(dm: unknown, m: unknown, rs: unknown): unknown {
  if ((rs === null)) {
    return m;
  } else {
    const r = head(rs);
    return xaBeX64SpAddCsBits(dm, (
      ((dm & al_wrap((1n << (r & 63n)))) === 0n)
        ? m
        : mapPut(m, r, al_wrap(((m.has(r) ? (m.get(r) ?? null) : 0n) + 1n)))
    ), tail(rs));
  }
}

/** Record instruction index `i` for callee-saved regs set in bitmask `dm`. */
// local
function xaBeX64SpSetCsIdx(dm: unknown, i: unknown, m: unknown, rs: unknown): unknown {
  if ((rs === null)) {
    return m;
  } else {
    const r = head(rs);
    return xaBeX64SpSetCsIdx(dm, i, (((dm & al_wrap((1n << (r & 63n)))) === 0n) ? m : mapPut(m, r, i)), tail(rs));
  }
}

/**
 * Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
 * any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
 */
// local
function xaBeX64SpXCleanP(v: unknown, n: unknown, lblM: unknown, storeIdx: unknown, off: unknown, xreg: unknown, work: unknown, vis: unknown): unknown {
  if ((work === null)) {
    return true;
  } else {
    const st = head(work);
    const i = head(st);
    const dirty = tail(st);
    const key = (al_wrap((i << 1n)) | dirty);
    const rest = tail(work);
    if (((i < 0n) || (i >= n) || (i === storeIdx) || vis.has(key))) {
      return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis);
    } else {
      const vis1 = mapPut(vis, key, true);
      const ins = al_vec_ref(v, i);
      const op = head(ins);
      if (((dirty === 1n) && (op === 2n) && (nth(2n, ins) === 5n) && (nth(3n, ins) === off))) {
        return null;
      } else if (((op === 60n) || (op === 59n) || (op === 46n) || (op === 47n) || (op === 48n) || (op === 49n))) {
        return null;
      } else if ((op === 21n)) {
        return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1);
      } else if ((((op === 7n) || (op === 8n)) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
        return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1);
      } else if (((op === 9n) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
        return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1);
      } else if (((op === 7n) || (op === 8n))) {
        const tgt = (lblM.has(nth(1n, ins)) ? (lblM.get(nth(1n, ins)) ?? null) : -1n);
        if ((tgt < 0n)) {
          return null;
        } else {
          return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, cons(cons(tgt, dirty), rest), vis1);
        }
      } else if (((op === 5n) || (op === 6n))) {
        const tgt = nth(2n, ins);
        if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
          return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, cons(cons(al_wrap((i + 1n)), dirty), rest), vis1);
        } else if (lblM.has(tgt)) {
          return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, cons(cons((lblM.get(tgt) ?? null), dirty), cons(cons(al_wrap((i + 1n)), dirty), rest)), vis1);
        } else {
          return null;
        }
      } else {
        const writesX = (
          al_bool((!(op === 9n))) &&
          al_bool((!((xaBeX64ExtDefMask(ins) & al_wrap((1n << (xreg & 63n)))) === 0n)))
        );
        const d1 = (al_truthy(writesX) ? 1n : dirty);
        return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, cons(cons(al_wrap((i + 1n)), d1), rest), vis1);
      }
    }
  }
}

/**
 * Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
 * `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
 */
// local
function xaBeX64SpCheckAddSlot(v: unknown, n: unknown, lblM: unknown, ltM: unknown, off: unknown, csCnt: unknown, csIdx: unknown): unknown {
  const st = xaBeX64SpScanSlotUses(v, 0n, n, ltM, off, -1n, 0n, -1n, 0n);
  if (((st === null) || (!(nth(1n, st) === 1n)) || (nth(3n, st) <= 0n) || (nth(2n, st) < 0n))) {
    return null;
  } else {
    const sidx = nth(0n, st);
    const baseR = nth(2n, st);
    if (((sidx <= 0n) ||
      (!((csCnt.has(baseR) ? (csCnt.get(baseR) ?? null) : 0n) === 1n)) ||
      ((csIdx.get(baseR) ?? null) >= sidx))) {
      return null;
    } else {
      const sins = al_vec_ref(v, sidx);
      const pins = al_vec_ref(v, al_wrap((sidx - 1n)));
      if ((!((head(sins) === 3n) &&
        (nth(1n, sins) === 5n) &&
        (nth(2n, sins) === off) &&
        (head(pins) === 14n) &&
        (head(tail(pins)) === nth(3n, sins)) &&
        (!(nth(2n, pins) === 4n)) &&
        (!(nth(2n, pins) === 5n)) &&
        (!(nth(2n, pins) === baseR)) &&
        (!(head(tail(pins)) === 4n)) &&
        (!(head(tail(pins)) === 5n)) &&
        al_truthy(xaBeX64I32Fits(nth(3n, pins))) &&
        al_truthy(xaBeX64PpOverwritesSoonP(
          nth(3n, sins),
          xaBeX64SpVecTail(v, al_wrap((sidx + 1n)), n, null),
          ltM,
          32n
        ))))) {
        return null;
      } else {
        const xr = nth(2n, pins);
        const disp = nth(3n, pins);
        if ((((xr === 3n) || (xr === 12n) || (xr === 13n) || (xr === 14n) || (xr === 15n)) &&
          al_truthy(xaBeX64SpXCleanP(v, n, lblM, sidx, off, xr, [cons(al_wrap((sidx + 1n)), 0n)], new Map())))) {
          return [sym("remat"), sidx, baseR, xr, disp];
        } else if ((nth(3n, st) >= 2n)) {
          return [sym("fold"), sidx, baseR, xr, disp];
        } else {
          return null;
        }
      }
    }
  }
}

/** Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks. */
// local
function xaBeX64SpVecTail(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if (((i >= n) || (xaListLen(acc) >= 40n))) {
    return reverse(acc);
  } else {
    return xaBeX64SpVecTail(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), acc));
  }
}

/** Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`. */
// local
function xaBeX64SpScanSlotUses(v: unknown, i: unknown, n: unknown, ltM: unknown, off: unknown, sidx: unknown, scnt: unknown, baseR: unknown, lcnt: unknown): unknown {
  if ((i >= n)) {
    return [sidx, scnt, baseR, lcnt];
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (((op === 3n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
      return xaBeX64SpScanSlotUses(v, al_wrap((i + 1n)), n, ltM, off, i, al_wrap((scnt + 1n)), baseR, lcnt);
    } else if (((op === 142n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
      return null;
    } else if (((op === 2n) && (nth(2n, ins) === 5n) && (nth(3n, ins) === off))) {
      if ((al_wrap((i + 1n)) >= n)) {
        return null;
      } else {
        const nxt = al_vec_ref(v, al_wrap((i + 1n)));
        const d = head(tail(ins));
        const b = nth(2n, nxt);
        if (((head(nxt) === 23n) &&
          (head(tail(nxt)) === d) &&
          (!(b === d)) &&
          ((b === 3n) || (b === 12n) || (b === 13n) || (b === 14n) || (b === 15n)) &&
          ((baseR < 0n) || (baseR === b)) &&
          al_truthy(xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, al_wrap((i + 2n)), n, null), 40n)))) {
          return xaBeX64SpScanSlotUses(v, al_wrap((i + 2n)), n, ltM, off, sidx, scnt, b, al_wrap((lcnt + 1n)));
        } else {
          return null;
        }
      }
    } else {
      return xaBeX64SpScanSlotUses(v, al_wrap((i + 1n)), n, ltM, off, sidx, scnt, baseR, lcnt);
    }
  }
}

/** Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`). */
// local
function xaBeX64SpCollectAddPlans(ks: unknown, badM: unknown, csFloor: unknown, v: unknown, n: unknown, lblM: unknown, ltM: unknown, csCnt: unknown, csIdx: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const off = head(ks);
    if (((off >= csFloor) || badM.has(off))) {
      return xaBeX64SpCollectAddPlans(tail(ks), badM, csFloor, v, n, lblM, ltM, csCnt, csIdx, acc);
    } else {
      const pl = xaBeX64SpCheckAddSlot(v, n, lblM, ltM, off, csCnt, csIdx);
      return xaBeX64SpCollectAddPlans(tail(ks), badM, csFloor, v, n, lblM, ltM, csCnt, csIdx, ((pl === null) ? acc : mapPut(acc, off, pl)));
    }
  }
}

/** Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list. */
// local
function xaBeX64SpApplyAddPlans(v: unknown, i: unknown, n: unknown, plans: unknown, sidxM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (sidxM.has(al_wrap((i + 1n)))) {
      const pl = (sidxM.get(al_wrap((i + 1n))) ?? null);
      const kind = nth(0n, pl);
      const sins = al_vec_ref(v, al_wrap((i + 1n)));
      if (al_eq(kind, sym("remat"))) {
        return xaBeX64SpApplyAddPlans(v, al_wrap((i + 2n)), n, plans, sidxM, acc);
      } else {
        return xaBeX64SpApplyAddPlans(v, al_wrap((i + 2n)), n, plans, sidxM, cons(sins, cons([148n, head(tail(ins)), nth(2n, pl), nth(3n, pl), 0n, nth(4n, pl)], acc)));
      }
    } else if (((op === 2n) && (nth(2n, ins) === 5n) && plans.has(nth(3n, ins)))) {
      const pl = (plans.get(nth(3n, ins)) ?? null);
      const kind = nth(0n, pl);
      const d = head(tail(ins));
      if (al_eq(kind, sym("remat"))) {
        return xaBeX64SpApplyAddPlans(v, al_wrap((i + 2n)), n, plans, sidxM, cons([148n, d, nth(2n, pl), nth(3n, pl), 0n, nth(4n, pl)], acc));
      } else {
        return xaBeX64SpApplyAddPlans(v, al_wrap((i + 2n)), n, plans, sidxM, cons(ins, acc));
      }
    } else {
      return xaBeX64SpApplyAddPlans(v, al_wrap((i + 1n)), n, plans, sidxM, cons(ins, acc));
    }
  }
}

/** Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`. */
// local
function xaBeX64SpPlansBySidx(ks: unknown, plans: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const pl = (plans.get(head(ks)) ?? null);
    return xaBeX64SpPlansBySidx(tail(ks), plans, mapPut(acc, nth(1n, pl), pl));
  }
}

/** Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR. */
// local
function xaBeX64RematAddSpills(ir: unknown): unknown {
  const sp = xaBeX64FcsSplitPro(ir, null);
  if ((sp === null)) {
    return ir;
  } else {
    const saves = nth(1n, sp);
    const sm = xaBeX64FcsSaveMaps(saves, new Map(), new Map());
    const csFloor = xaBeX64SpMinOff(saves, -8n);
    const scan = xaBeX64SpScanRbp(nth(2n, sp), new Map(), new Map());
    if ((scan === null)) {
      return ir;
    } else {
      const ix = xaBeX64SpIndexIr(nth(2n, sp), 0n, new Map(), null);
      const v = head(ix);
      const lblM = tail(ix);
      const n = al_len(v);
      const ltM = xaBeX64PpLblTails(nth(2n, sp), new Map());
      const cd = xaBeX64SpCsDefs(v, 0n, n, tail(sm), new Map(), new Map());
      const plans = xaBeX64SpCollectAddPlans(mapKeys(tail(scan)), head(scan), csFloor, v, n, lblM, ltM, head(cd), tail(cd), new Map());
      if ((al_len(plans) === 0n)) {
        return ir;
      } else {
        const sidxM = xaBeX64SpPlansBySidx(mapKeys(plans), plans, new Map());
        const nb = xaBeX64SpApplyAddPlans(v, 0n, n, plans, sidxM, null);
        return xaRevPrepend(nth(0n, sp), nb);
      }
    }
  }
}

/** Minimum negative rbp offset among prologue `saves`, or `cur` when empty. */
// local
function xaBeX64SpMinOff(saves: unknown, cur: unknown): unknown {
  if ((saves === null)) {
    return cur;
  } else {
    const o = head(head(saves));
    return xaBeX64SpMinOff(tail(saves), ((o < cur) ? o : cur));
  }
}

/** Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue. */
// local
function xaBeX64SpProNhrInfo(proRev: unknown, hdr: unknown, subK: unknown): unknown {
  if ((proRev === null)) {
    if ((numberp(hdr) && ((hdr & -256n) === 1515870720n) && numberp(subK) && (subK >= 48n))) {
      return cons(hdr, subK);
    } else {
      return null;
    }
  } else {
    const ins = head(proRev);
    const op = head(ins);
    if ((op === 20n)) {
      return xaBeX64SpProNhrInfo(tail(proRev), nth(1n, ins), subK);
    } else if (((op === 12n) && (nth(1n, ins) === 4n) && numberp(nth(2n, ins)))) {
      return xaBeX64SpProNhrInfo(tail(proRev), hdr, nth(2n, ins));
    } else {
      return xaBeX64SpProNhrInfo(tail(proRev), hdr, subK);
    }
  }
}

/**
 * Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
 * (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
 */
// local
function xaBeX64SpAllFramedRetsP(xs: unknown, lblM: unknown, prev2: unknown, prev1: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 60n)) {
      return null;
    } else if ((((op === 7n) || (op === 8n)) &&
      (!(lblM.has(nth(1n, ins)))) &&
      (!(al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))))) {
      return null;
    } else if (((op === 21n) && (!(al_equal(prev2, [1n, 4n, 5n]) && al_equal(prev1, [19n, 5n]))))) {
      return null;
    } else {
      return xaBeX64SpAllFramedRetsP(tail(xs), lblM, prev1, ins);
    }
  }
}

/**
 * BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
 * Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
 */
// local
function xaBeX64SpDefBeforeUseP(v: unknown, n: unknown, lblM: unknown, off: unknown, work: unknown, vis: unknown): unknown {
  if ((work === null)) {
    return true;
  } else {
    const i = head(work);
    const rest = tail(work);
    if (((i < 0n) || (i >= n) || vis.has(i))) {
      return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis);
    } else {
      const vis1 = mapPut(vis, i, true);
      const ins = al_vec_ref(v, i);
      const op = head(ins);
      if (((op === 2n) && (nth(2n, ins) === 5n) && (nth(3n, ins) === off))) {
        return null;
      } else if (((op === 60n) || (op === 59n) || (op === 46n) || (op === 47n) || (op === 48n) || (op === 49n))) {
        return null;
      } else if ((((op === 3n) || (op === 142n)) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
        return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1);
      } else if ((op === 21n)) {
        return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1);
      } else if ((((op === 7n) || (op === 8n) || (op === 9n)) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
        return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1);
      } else if (((op === 7n) || (op === 8n))) {
        const tgt = (lblM.has(nth(1n, ins)) ? (lblM.get(nth(1n, ins)) ?? null) : -1n);
        if ((tgt < 0n)) {
          return null;
        } else {
          return xaBeX64SpDefBeforeUseP(v, n, lblM, off, cons(tgt, rest), vis1);
        }
      } else if (((op === 5n) || (op === 6n))) {
        const tgt = nth(2n, ins);
        if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
          return xaBeX64SpDefBeforeUseP(v, n, lblM, off, cons(al_wrap((i + 1n)), rest), vis1);
        } else if (lblM.has(tgt)) {
          return xaBeX64SpDefBeforeUseP(v, n, lblM, off, cons((lblM.get(tgt) ?? null), cons(al_wrap((i + 1n)), rest)), vis1);
        } else {
          return null;
        }
      } else {
        return xaBeX64SpDefBeforeUseP(v, n, lblM, off, cons(al_wrap((i + 1n)), rest), vis1);
      }
    }
  }
}

/** First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`. */
// local
function xaBeX64SpFreeSaveSlot(cands: unknown, usedOffs: unknown, minOff: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else if (((head(cands) >= minOff) && (!usedOffs.has(head(cands))))) {
    return head(cands);
  } else {
    return xaBeX64SpFreeSaveSlot(tail(cands), usedOffs, minOff);
  }
}

/** Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven. */
// local
function xaBeX64SpPickHotSlot(ks: unknown, badM: unknown, offsM: unknown, v: unknown, n: unknown, lblM: unknown, bestOff: unknown, bestCnt: unknown): unknown {
  if ((ks === null)) {
    return bestOff;
  } else {
    const off = head(ks);
    const cnt = (offsM.get(off) ?? null);
    if (((off < -48n) &&
      (!badM.has(off)) &&
      (cnt >= 4n) &&
      (cnt > bestCnt) &&
      al_truthy(xaBeX64SpDefBeforeUseP(v, n, lblM, off, [0n], new Map())))) {
      return xaBeX64SpPickHotSlot(tail(ks), badM, offsM, v, n, lblM, off, cnt);
    } else {
      return xaBeX64SpPickHotSlot(tail(ks), badM, offsM, v, n, lblM, bestOff, bestCnt);
    }
  }
}

/**
 * Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
 * before every `(1 4 5) (19 5) (21)` epilogue.
 */
// local
function xaBeX64SpRewriteBody(xs: unknown, off: unknown, reg: unknown, saveOff: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_equal(ins, [1n, 4n, 5n]) &&
      pairp(tail(xs)) &&
      al_equal(head(tail(xs)), [19n, 5n]) &&
      pairp(tail(tail(xs))) &&
      al_equal(head(tail(tail(xs))), [21n]))) {
      return xaBeX64SpRewriteBody(tail(tail(tail(xs))), off, reg, saveOff, cons([21n], cons([19n, 5n], cons([1n, 4n, 5n], cons([2n, reg, 5n, saveOff], acc)))));
    } else if (((op === 2n) && (nth(2n, ins) === 5n) && (nth(3n, ins) === off))) {
      const d = head(tail(ins));
      return xaBeX64SpRewriteBody(tail(xs), off, reg, saveOff, ((d === reg) ? acc : cons([1n, d, reg], acc)));
    } else if (((op === 3n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
      const s = nth(3n, ins);
      return xaBeX64SpRewriteBody(tail(xs), off, reg, saveOff, ((s === reg) ? acc : cons([1n, reg, s], acc)));
    } else if (((op === 142n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
      const k = nth(3n, ins);
      return xaBeX64SpRewriteBody(tail(xs), off, reg, saveOff, cons(
        (
          (al_equal(k, 0n) && al_truthy(xaBeX64PpFlagsDeadP(tail(xs), 16n)))
            ? [163n, reg, reg]
            : [4n, reg, k]
        ),
        acc
      ));
    } else {
      return xaBeX64SpRewriteBody(tail(xs), off, reg, saveOff, cons(ins, acc));
    }
  }
}

/** Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`. */
// local
function xaBeX64SpPatchPro(proRev: unknown, newHdr: unknown, saveOff: unknown, reg: unknown, acc: unknown): unknown {
  if ((proRev === null)) {
    return cons([3n, 5n, saveOff, reg], reverse(acc));
  } else {
    const ins = head(proRev);
    return xaBeX64SpPatchPro(tail(proRev), newHdr, saveOff, reg, cons(((head(ins) === 20n) ? [20n, newHdr] : ins), acc));
  }
}

/** Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string. */
// local
function xaBeX64SpCsName(r: unknown): unknown {
  if ((r === 3n)) {
    return "rbx";
  } else if ((r === 12n)) {
    return "r12";
  } else if ((r === 13n)) {
    return "r13";
  } else if ((r === 14n)) {
    return "r14";
  } else if ((r === 15n)) {
    return "r15";
  } else {
    return null;
  }
}

/** Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`. */
// local
function xaBeX64SpSavesToNamed(saves: unknown, acc: unknown): unknown {
  if ((saves === null)) {
    return acc;
  } else {
    const sv = head(saves);
    return xaBeX64SpSavesToNamed(tail(saves), cons(cons(xaBeX64SpCsName(tail(sv)), head(sv)), acc));
  }
}

/** Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`). */
// local
function xaBeX64SpCleanupReg(xs: unknown, reg: unknown, ltM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 2n) &&
      (!(head(tail(ins)) === reg)) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      pairp(r1) &&
      al_equal(head(r1), [1n, reg, head(tail(ins))]) &&
      al_truthy(xaBeX64PpOverwritesSoonP(head(tail(ins)), tail(r1), ltM, 12n)))) {
      return xaBeX64SpCleanupReg(tail(r1), reg, ltM, cons([2n, reg, nth(2n, ins), nth(3n, ins)], acc));
    } else if ((al_equal(ins, [1n, 11n, reg]) &&
      pairp(r1) &&
      (head(head(r1)) === 3n) &&
      (nth(3n, head(r1)) === 11n) &&
      (!(nth(1n, head(r1)) === 11n)) &&
      al_truthy(xaBeX64PpOverwritesSoonP(11n, tail(r1), ltM, 12n)))) {
      return xaBeX64SpCleanupReg(tail(r1), reg, ltM, cons([3n, nth(1n, head(r1)), nth(2n, head(r1)), reg], acc));
    } else if (((op === 1n) &&
      (nth(2n, ins) === reg) &&
      (!(head(tail(ins)) === reg)) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      pairp(r1) &&
      ((head(head(r1)) === 23n) || (head(head(r1)) === 11n)) &&
      (head(tail(head(r1))) === head(tail(ins))) &&
      ((head(head(r1)) === 11n) || (!(nth(2n, head(r1)) === head(tail(ins))))) &&
      pairp(tail(r1)) &&
      al_equal(head(tail(r1)), [1n, reg, head(tail(ins))]) &&
      al_truthy(xaBeX64PpOverwritesSoonP(head(tail(ins)), tail(tail(r1)), ltM, 12n)))) {
      return xaBeX64SpCleanupReg(tail(tail(r1)), reg, ltM, cons([head(head(r1)), reg, nth(2n, head(r1))], acc));
    } else {
      return xaBeX64SpCleanupReg(r1, reg, ltM, cons(ins, acc));
    }
  }
}

/** Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`. */
// local
function xaBeX64SpFindFreeCs(cands: unknown, usedMask: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else if (((usedMask & al_wrap((1n << (head(cands) & 63n)))) === 0n)) {
    return head(cands);
  } else {
    return xaBeX64SpFindFreeCs(tail(cands), usedMask);
  }
}

/** Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov). */
// local
function xaBeX64SpUsedCsMask(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const ins = head(xs);
    if ((al_equal(ins, [18n, 5n]) ||
      al_equal(ins, [19n, 5n]) ||
      al_equal(ins, [1n, 5n, 4n]) ||
      al_equal(ins, [1n, 4n, 5n]) ||
      (head(ins) === 20n))) {
      return xaBeX64SpUsedCsMask(tail(xs), acc);
    } else {
      return xaBeX64SpUsedCsMask(tail(xs), (acc | xaBeX64CrfInsCsMask(ins)));
    }
  }
}

/** Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs). */
// local
function xaBeX64SpSavesMask(saves: unknown, acc: unknown): unknown {
  if ((saves === null)) {
    return acc;
  } else {
    return xaBeX64SpSavesMask(tail(saves), (acc | al_wrap((1n << (tail(head(saves)) & 63n)))));
  }
}

/** Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR. */
// local
function xaBeX64PromoteOneSpill(ir: unknown): unknown {
  const sp = xaBeX64FcsSplitPro(ir, null);
  if ((sp === null)) {
    return ir;
  } else {
    const proRev = nth(0n, sp);
    const saves = nth(1n, sp);
    const body = nth(2n, sp);
    const nhrInfo = xaBeX64SpProNhrInfo(proRev, null, null);
    const ix = xaBeX64SpIndexIr(body, 0n, new Map(), null);
    if (((nhrInfo === null) || (!(al_truthy(xaBeX64SpAllFramedRetsP(body, tail(ix), null, null)))))) {
      return ir;
    } else {
      const usedCs = xaBeX64SpUsedCsMask(body, xaBeX64SpSavesMask(saves, 0n));
      const freeR = xaBeX64SpFindFreeCs([13n, 12n, 3n, 14n, 15n], usedCs);
      if ((freeR === null)) {
        return ir;
      } else {
        const scan = xaBeX64SpScanRbp(body, new Map(), new Map());
        if ((scan === null)) {
          return ir;
        } else {
          const sm = xaBeX64FcsSaveMaps(saves, new Map(), new Map());
          const usedOffs = xaBeX64SpMergeKeys(mapKeys(tail(scan)), tail(sm));
          const saveOff = xaBeX64SpFreeSaveSlot([-16n, -24n, -32n, -40n, -48n], usedOffs, al_wrap((-8n - tail(nhrInfo))));
          if ((saveOff === null)) {
            return ir;
          } else {
            const hotOff = xaBeX64SpPickHotSlot(mapKeys(tail(scan)), head(scan), tail(scan), head(ix), al_len(head(ix)), tail(ix), null, 0n);
            if ((hotOff === null)) {
              return ir;
            } else {
              const nsaves = cons(cons(saveOff, freeR), saves);
              const newHdr = xaBeX64NhrHdrTag(xaBeX64SpSavesToNamed(nsaves, null));
              const nproRev = xaBeX64SpPatchPro(proRev, newHdr, saveOff, freeR, null);
              const nb0 = xaBeX64SpRewriteBody(body, hotOff, freeR, saveOff, null);
              const nb1 = xaBeX64SpCleanupReg(nb0, freeR, xaBeX64PpLblTails(nb0, new Map()), null);
              return xaRevPrepend(nproRev, nb1);
            }
          }
        }
      }
    }
  }
}

/** Insert every key of list `ks` into map `m` with value `t`. */
// local
function xaBeX64SpMergeKeys(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaBeX64SpMergeKeys(tail(ks), mapPut(m, head(ks), true));
  }
}

/** Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`). */
// local
function xaBeX64SpMaxLbl(xs: unknown, cur: unknown): unknown {
  if ((xs === null)) {
    return cur;
  } else {
    const ins = head(xs);
    return xaBeX64SpMaxLbl(tail(xs), (((head(ins) === 0n) && numberp(nth(1n, ins)) && (nth(1n, ins) > cur)) ? nth(1n, ins) : cur));
  }
}

/**
 * True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
 * directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
 */
// local
function xaBeX64SpTrapLblP(lbl: unknown, ltM: unknown): unknown {
  if (al_truthy(xaBeX64NoreturnRtP(lbl))) {
    return true;
  } else if ((!ltM.has(lbl))) {
    return null;
  } else {
    const tail_2 = (ltM.get(lbl) ?? null);
    return (
      pairp(tail_2)
        ? (
          ((head(head(tail_2)) === 7n) || (head(head(tail_2)) === 9n))
            ? xaBeX64NoreturnRtP(nth(1n, head(tail_2)))
            : null
        )
        : null
    );
  }
}

/** Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1. */
// local
function xaBeX64SpSingleCsMask(csCnt: unknown, rs: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return acc;
  } else {
    const r = head(rs);
    return xaBeX64SpSingleCsMask(csCnt, tail(rs), ((csCnt.has(r) && ((csCnt.get(r) ?? null) === 1n)) ? (acc | al_wrap((1n << (r & 63n)))) : acc));
  }
}

/**
 * Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
 * ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
 */
// local
function xaBeX64SpEntryTests(xs: unknown, ltM: unknown, singleM: unknown, seenDef: unknown, srcOfCs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if ((op === 0n)) {
      return acc;
    } else if (((op === 1n) &&
      (!(head(tail(ins)) === nth(2n, ins))) &&
      (!((singleM & al_wrap((1n << (head(tail(ins)) & 63n)))) === 0n)))) {
      const cs = head(tail(ins));
      const src = nth(2n, ins);
      const cb = al_wrap((1n << (cs & 63n)));
      const sm1 = mapPut(xaBeX64SpDropSrcMap(mapKeys(srcOfCs), cb, srcOfCs), src, cs);
      return xaBeX64SpEntryTests(r1, ltM, singleM, (seenDef | cb), sm1, acc);
    } else if (((op === 13n) &&
      numberp(nth(2n, ins)) &&
      pairp(r1) &&
      ((head(head(r1)) === 5n) || (head(head(r1)) === 6n)) &&
      al_equal(head(tail(head(r1))), "ne") &&
      al_truthy(xaBeX64SpTrapLblP(nth(2n, head(r1)), ltM)))) {
      const r = head(tail(ins));
      const k = nth(2n, ins);
      const cs = ((!((seenDef & al_wrap((1n << (r & 63n)))) === 0n)) ? r : (srcOfCs.has(r) ? (srcOfCs.get(r) ?? null) : -1n));
      return xaBeX64SpEntryTests(tail(r1), ltM, singleM, seenDef, srcOfCs, ((cs >= 0n) ? mapPut(acc, cs, ((acc.has(cs) ? (acc.get(cs) ?? null) : 0n) | k)) : acc));
    } else if (((op === 7n) || (op === 8n) || (op === 9n) || (op === 21n) || (op === 59n) || (op === 60n))) {
      return acc;
    } else if ((((op === 5n) || (op === 6n)) && (!(al_truthy(xaBeX64SpTrapLblP(nth(2n, ins), ltM)))))) {
      return acc;
    } else {
      const dm = xaBeX64ExtDefMask(ins);
      return xaBeX64SpEntryTests(r1, ltM, singleM, (seenDef | (dm & singleM)), xaBeX64SpDropSrcMap(mapKeys(srcOfCs), dm, srcOfCs), acc);
    }
  }
}

/** Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`. */
// local
function xaBeX64SpDropSrcMap(ks: unknown, dm: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    return xaBeX64SpDropSrcMap(tail(ks), dm, (((dm & al_wrap((1n << (k & 63n)))) === 0n) ? m : mapDel(m, k)));
  }
}

/** Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`. */
// local
function xaBeX64SpDropDomTests(xs: unknown, ltM: unknown, proven: unknown, seenLbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if ((op === 0n)) {
      return xaBeX64SpDropDomTests(r1, ltM, proven, true, cons(ins, acc));
    } else if ((al_truthy(seenLbl) &&
      (op === 13n) &&
      proven.has(head(tail(ins))) &&
      numberp(nth(2n, ins)) &&
      (((proven.get(head(tail(ins))) ?? null) & nth(2n, ins)) === nth(2n, ins)) &&
      pairp(r1) &&
      ((head(head(r1)) === 5n) || (head(head(r1)) === 6n)) &&
      al_equal(head(tail(head(r1))), "ne") &&
      al_truthy(xaBeX64SpTrapLblP(nth(2n, head(r1)), ltM)) &&
      al_truthy(xaBeX64PpFlagsDeadP(tail(r1), 16n)))) {
      return xaBeX64SpDropDomTests(tail(r1), ltM, proven, seenLbl, acc);
    } else {
      return xaBeX64SpDropDomTests(r1, ltM, proven, seenLbl, cons(ins, acc));
    }
  }
}

/** Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block. */
// local
function xaBeX64DropEntryDomTests(ir: unknown): unknown {
  const sp = xaBeX64FcsSplitPro(ir, null);
  if ((sp === null)) {
    return ir;
  } else {
    const body = nth(2n, sp);
    const sm = xaBeX64FcsSaveMaps(nth(1n, sp), new Map(), new Map());
    const ix = xaBeX64SpIndexIr(body, 0n, new Map(), null);
    const cd = xaBeX64SpCsDefs(head(ix), 0n, al_len(head(ix)), tail(sm), new Map(), new Map());
    const singleM = xaBeX64SpSingleCsMask(head(cd), [3n, 12n, 13n, 14n, 15n], 0n);
    const ltM = xaBeX64PpLblTails(body, new Map());
    const proven = xaBeX64SpEntryTests(body, ltM, singleM, 0n, new Map(), new Map());
    if ((al_len(proven) === 0n)) {
      return ir;
    } else {
      return xaRevPrepend(nth(0n, sp), xaBeX64SpDropDomTests(body, ltM, proven, null, null));
    }
  }
}

/** True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading). */
// local
function xaBeX64SpLblAheadP(lbl: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (((head(head(xs)) === 0n) && al_equal(nth(1n, head(xs)), lbl))) {
    return true;
  } else {
    return xaBeX64SpLblAheadP(lbl, tail(xs));
  }
}

/**
 * Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
 * `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
 * directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
 */
// local
function xaBeX64SpThreadDiamond(xs: unknown, ltM: unknown, nextLbl: unknown, insM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 0n) && insM.has(nth(1n, ins)))) {
      const nlbl = (insM.get(nth(1n, ins)) ?? null);
      const i1 = head(r1);
      const i2 = head(tail(r1));
      const i3 = head(tail(tail(r1)));
      const i4 = head(tail(tail(tail(r1))));
      const i5 = head(tail(tail(tail(tail(r1)))));
      const i6 = head(tail(tail(tail(tail(tail(r1))))));
      const tail_2 = tail(tail(tail(tail(tail(tail(r1))))));
      return xaBeX64SpThreadDiamond(tail_2, ltM, nextLbl, mapDel(insM, nth(1n, ins)), cons([0n, nlbl], cons(i6, cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, cons(ins, acc)))))))));
    } else if (((op === 1n) &&
      pairp(r1) &&
      (head(head(r1)) === 24n) &&
      (head(tail(head(r1))) === head(tail(ins))) &&
      pairp(tail(r1)) &&
      (head(head(tail(r1))) === 31n) &&
      (head(tail(head(tail(r1)))) === head(tail(ins))) &&
      pairp(tail(tail(r1))) &&
      (head(head(tail(tail(r1)))) === 3n) &&
      (nth(1n, head(tail(tail(r1)))) === 5n) &&
      (nth(3n, head(tail(tail(r1)))) === nth(2n, head(r1))) &&
      pairp(tail(tail(tail(r1)))) &&
      (head(head(tail(tail(tail(r1))))) === 10n) &&
      (head(tail(head(tail(tail(tail(r1)))))) === head(tail(ins))) &&
      pairp(tail(tail(tail(tail(r1))))) &&
      ((head(head(tail(tail(tail(tail(r1)))))) === 5n) ||
        (head(head(tail(tail(tail(tail(r1)))))) === 6n)) &&
      al_equal(head(tail(head(tail(tail(tail(tail(r1))))))), "l"))) {
      const a = nth(2n, ins);
      const b = nth(2n, head(r1));
      const m = nth(2n, head(tail(r1)));
      const off = nth(2n, head(tail(tail(r1))));
      const k = nth(2n, head(tail(tail(tail(r1)))));
      const jcc = head(tail(tail(tail(tail(r1)))));
      const ljoin = nth(2n, jcc);
      const jt = (
        ((!(a === b)) &&
          (!(a === head(tail(ins)))) &&
          (!(b === head(tail(ins)))) &&
          (!(a === 5n)) &&
          (!(b === 5n)) &&
          (!insM.has(ljoin)) &&
          ltM.has(ljoin) &&
          al_truthy(xaBeX64SpLblAheadP(ljoin, tail(tail(tail(tail(tail(r1))))))))
          ? (ltM.get(ljoin) ?? null)
          : null
      );
      if ((pairp(jt) &&
        pairp(tail(jt)) &&
        pairp(tail(tail(jt))) &&
        pairp(tail(tail(tail(jt)))) &&
        pairp(tail(tail(tail(tail(jt))))) &&
        pairp(tail(tail(tail(tail(tail(jt)))))) &&
        al_truthy((() => {
          const t1 = head(jt);
          const t2 = head(tail(jt));
          const t3 = head(tail(tail(jt)));
          const t4 = head(tail(tail(tail(jt))));
          const t5 = head(tail(tail(tail(tail(jt)))));
          const t6 = head(tail(tail(tail(tail(tail(jt))))));
          const after = tail(tail(tail(tail(tail(tail(jt))))));
          return (
            (head(t1) === 1n)
              ? (
                (nth(2n, t1) === a)
                  ? (
                    (head(t2) === 2n)
                      ? (
                        (nth(2n, t2) === 5n)
                          ? (
                            (nth(3n, t2) === off)
                              ? (
                                (!(head(tail(t2)) === head(tail(t1))))
                                  ? (
                                    (head(t3) === 24n)
                                      ? (
                                        (head(tail(t3)) === head(tail(t1)))
                                          ? (
                                            (nth(2n, t3) === head(tail(t2)))
                                              ? (
                                                (head(t4) === 31n)
                                                  ? (
                                                    (head(tail(t4)) === head(tail(t1)))
                                                      ? (
                                                        al_equal(nth(2n, t4), m)
                                                          ? (
                                                            (head(t5) === 10n)
                                                              ? (
                                                                (head(tail(t5)) === head(tail(t1)))
                                                                  ? (
                                                                    al_equal(nth(2n, t5), k)
                                                                      ? (
                                                                        ((head(t6) === 5n) || (head(t6) === 6n))
                                                                          ? (
                                                                            al_equal(head(tail(t6)), "ge")
                                                                              ? (
                                                                                al_truthy(xaBeX64PpOverwritesSoonP(head(tail(t1)), after, ltM, 16n))
                                                                                  ? (
                                                                                    al_truthy(xaBeX64PpOverwritesSoonP(head(tail(t2)), after, ltM, 16n))
                                                                                      ? xaBeX64PpFlagsDeadP(after, 16n)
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
                  )
                  : null
              )
              : null
          );
        })()))) {
        const nlbl = nextLbl;
        return xaBeX64SpThreadDiamond(tail(tail(tail(tail(tail(r1))))), ltM, al_wrap((nextLbl + 1n)), mapPut(insM, ljoin, nlbl), cons(
          [head(jcc), "l", nlbl],
          cons(
            head(tail(tail(tail(r1)))),
            cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc))))
          )
        ));
      } else {
        return xaBeX64SpThreadDiamond(r1, ltM, nextLbl, insM, cons(ins, acc));
      }
    } else {
      return xaBeX64SpThreadDiamond(r1, ltM, nextLbl, insM, cons(ins, acc));
    }
  }
}

/**
 * Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
 * Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
 */
// local
function xaBeX64SpRegDeadBfs(v: unknown, n: unknown, lblM: unknown, r: unknown, saveOffM: unknown, work: unknown, vis: unknown): unknown {
  if ((work === null)) {
    return true;
  } else {
    const i = head(work);
    const rest = tail(work);
    if (((i < 0n) || (i >= n) || vis.has(i))) {
      return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis);
    } else {
      const vis1 = mapPut(vis, i, true);
      const ins = al_vec_ref(v, i);
      const op = head(ins);
      if (((op === 60n) || (op === 59n) || (op === 46n) || (op === 47n) || (op === 48n) || (op === 49n))) {
        return null;
      } else if ((op === 21n)) {
        if (((r === 10n) || (r === 11n))) {
          return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
        } else {
          return null;
        }
      } else if ((((op === 7n) || (op === 8n) || (op === 9n)) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
      } else if (((op === 7n) || (op === 8n))) {
        const tgt = (lblM.has(nth(1n, ins)) ? (lblM.get(nth(1n, ins)) ?? null) : -1n);
        if ((tgt < 0n)) {
          return null;
        } else {
          return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons(tgt, rest), vis1);
        }
      } else if (((op === 5n) || (op === 6n))) {
        const tgt = nth(2n, ins);
        if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
          return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons(al_wrap((i + 1n)), rest), vis1);
        } else if (lblM.has(tgt)) {
          return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons((lblM.get(tgt) ?? null), cons(al_wrap((i + 1n)), rest)), vis1);
        } else {
          return null;
        }
      } else if ((op === 9n)) {
        if (((r === 3n) || (r === 12n) || (r === 13n) || (r === 14n) || (r === 15n))) {
          return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons(al_wrap((i + 1n)), rest), vis1);
        } else {
          return null;
        }
      } else if ((((op === 1n) ||
          (op === 2n) ||
          (op === 14n) ||
          (op === 38n) ||
          (op === 135n) ||
          (op === 143n) ||
          (op === 245n)) &&
        (head(tail(ins)) === r) &&
        (!(nth(2n, ins) === r)))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
      } else if ((((op === 40n) ||
          (op === 42n) ||
          (op === 44n) ||
          (op === 120n) ||
          (op === 148n) ||
          (op === 187n) ||
          (op === 246n) ||
          (op === 247n)) &&
        (head(tail(ins)) === r) &&
        (!(nth(2n, ins) === r)) &&
        (!(nth(3n, ins) === r)))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
      } else if (((op === 4n) && (head(tail(ins)) === r))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
      } else if ((((op === 27n) || (op === 163n)) && (head(tail(ins)) === r) && (nth(2n, ins) === r))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1);
      } else if ((al_equal(ins, [1n, 4n, 5n]) || al_equal(ins, [19n, 5n]))) {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons(al_wrap((i + 1n)), rest), vis1);
      } else if ((!((xaBeX64CrfInsCsMask(ins) & al_wrap((1n << (r & 63n)))) === 0n))) {
        return null;
      } else {
        return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, cons(al_wrap((i + 1n)), rest), vis1);
      }
    }
  }
}

/**
 * Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
 * using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
 * Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
 */
// local
function xaBeX64SpPostPolish(v: unknown, i: unknown, n: unknown, lblM: unknown, ltM: unknown, badM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (((op === 148n) &&
      (nth(4n, ins) === 0n) &&
      (al_wrap((i + 5n)) < n) &&
      al_truthy((() => {
        const r = head(tail(ins));
        const b = nth(2n, ins);
        const x = nth(3n, ins);
        const d1 = nth(5n, ins);
        const st1 = al_vec_ref(v, al_wrap((i + 1n)));
        const addi = al_vec_ref(v, al_wrap((i + 2n)));
        const zro = al_vec_ref(v, al_wrap((i + 3n)));
        const lea2 = al_vec_ref(v, al_wrap((i + 4n)));
        const st2 = al_vec_ref(v, al_wrap((i + 5n)));
        return (
          (head(st1) === 142n)
            ? (
              (nth(1n, st1) === r)
                ? (
                  al_equal(nth(2n, st1), 0n)
                    ? (
                      (head(addi) === 11n)
                        ? (
                          (head(tail(addi)) === x)
                            ? (
                              (head(zro) === 163n)
                                ? (
                                  (head(tail(zro)) === nth(2n, zro))
                                    ? (
                                      (!(head(tail(zro)) === r))
                                        ? (
                                          (head(lea2) === 148n)
                                            ? (
                                              (head(tail(lea2)) === r)
                                                ? (
                                                  (nth(4n, lea2) === 0n)
                                                    ? (
                                                      al_equal(nth(5n, lea2), 0n)
                                                        ? (
                                                          (((nth(2n, lea2) === x) && (nth(3n, lea2) === b)) ||
                                                            ((nth(2n, lea2) === b) && (nth(3n, lea2) === x)))
                                                            ? (
                                                              (head(st2) === 136n)
                                                                ? (
                                                                  (nth(1n, st2) === r)
                                                                    ? (
                                                                      al_equal(nth(2n, st2), 0n)
                                                                        ? (
                                                                          (nth(3n, st2) === head(tail(zro)))
                                                                            ? (
                                                                              (!(r === b))
                                                                                ? (
                                                                                  (!(r === x))
                                                                                    ? (
                                                                                      ((x === 3n) || (x === 12n) || (x === 13n) || (x === 14n) || (x === 15n))
                                                                                        ? (
                                                                                          al_truthy(xaBeX64I32Fits((nth(2n, addi) - d1)))
                                                                                            ? (
                                                                                              al_truthy(xaBeX64SpRegDeadBfs(v, n, lblM, x, null, [al_wrap((i + 6n))], new Map()))
                                                                                                ? xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, al_wrap((i + 6n)), n, null), 16n)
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
      })()))) {
      const r = head(tail(ins));
      const d1 = nth(5n, ins);
      const st1 = al_vec_ref(v, al_wrap((i + 1n)));
      const d2 = nth(2n, al_vec_ref(v, al_wrap((i + 2n))));
      const zro = al_vec_ref(v, al_wrap((i + 3n)));
      return xaBeX64SpPostPolish(v, al_wrap((i + 6n)), n, lblM, ltM, badM, cons([136n, r, (d2 - d1), head(tail(zro))], cons(zro, cons(st1, cons(ins, acc)))));
    } else if (((!(badM === null)) &&
      (op === 2n) &&
      (nth(2n, ins) === 5n) &&
      (al_wrap((i + 5n)) < n) &&
      al_truthy((() => {
        const d = head(tail(ins));
        const off = nth(3n, ins);
        const i1 = al_vec_ref(v, al_wrap((i + 1n)));
        const i2 = al_vec_ref(v, al_wrap((i + 2n)));
        const i3 = al_vec_ref(v, al_wrap((i + 3n)));
        const i4 = al_vec_ref(v, al_wrap((i + 4n)));
        const i5 = al_vec_ref(v, al_wrap((i + 5n)));
        return (
          (!badM.has(off))
            ? (
              (!(d === 11n))
                ? (
                  (!(d === 4n))
                    ? (
                      (!(d === 5n))
                        ? (
                          (head(i1) === 31n)
                            ? (
                              (head(tail(i1)) === d)
                                ? (
                                  (head(i2) === 2n)
                                    ? (
                                      (nth(2n, i2) === 5n)
                                        ? (
                                          (!(head(tail(i2)) === d))
                                            ? (
                                              (!(head(tail(i2)) === 11n))
                                                ? (
                                                  (head(i3) === 148n)
                                                    ? (
                                                      (head(tail(i3)) === 11n)
                                                        ? (
                                                          (nth(3n, i3) === d)
                                                            ? (
                                                              (!(nth(2n, i3) === d))
                                                                ? (
                                                                  (!(nth(2n, i3) === 4n))
                                                                    ? (
                                                                      (!(nth(2n, i3) === 5n))
                                                                        ? (
                                                                          (!(nth(2n, i3) === 11n))
                                                                            ? (
                                                                              (head(i4) === 144n)
                                                                                ? (
                                                                                  (nth(1n, i4) === 11n)
                                                                                    ? (
                                                                                      (nth(3n, i4) === head(tail(i2)))
                                                                                        ? (
                                                                                          al_equal(i5, ins)
                                                                                            ? xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, al_wrap((i + 6n)), n, null), 16n)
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
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
      })()))) {
      const d = head(tail(ins));
      const i1 = al_vec_ref(v, al_wrap((i + 1n)));
      const i2 = al_vec_ref(v, al_wrap((i + 2n)));
      const i3 = al_vec_ref(v, al_wrap((i + 3n)));
      const i4 = al_vec_ref(v, al_wrap((i + 4n)));
      return xaBeX64SpPostPolish(v, al_wrap((i + 6n)), n, lblM, ltM, badM, cons(
        i4,
        cons(
          [148n, 11n, nth(2n, i3), 11n, nth(4n, i3), nth(5n, i3)],
          cons(i2, cons([31n, 11n, nth(2n, i1)], cons([1n, 11n, d], cons(ins, acc))))
        )
      ));
    } else if (((op === 11n) &&
      (!(head(tail(ins)) === 4n)) &&
      (!(head(tail(ins)) === 5n)) &&
      (!(xaBeX64SpTryAddLeaFold(v, i, n, ltM) === null)))) {
      const m = xaBeX64SpTryAddLeaFold(v, i, n, ltM);
      return xaBeX64SpPostPolish(v, tail(m), n, lblM, ltM, badM, append(head(m), acc));
    } else {
      return xaBeX64SpPostPolish(v, al_wrap((i + 1n)), n, lblM, ltM, badM, cons(ins, acc));
    }
  }
}

/** Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp). */
// local
function xaBeX64SpTryAddLeaFold(v: unknown, i: unknown, n: unknown, ltM: unknown): unknown {
  const ins = al_vec_ref(v, i);
  const r = head(tail(ins));
  const imm1 = nth(2n, ins);
  if ((!(al_truthy(xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, al_wrap((i + 1n)), n, null), 16n))))) {
    return null;
  } else {
    return xaBeX64SpScanAddLea(v, al_wrap((i + 1n)), n, r, imm1, ltM, 5n, null);
  }
}

/** Helper walk for `xa-be-x64-sp-try-add-lea-fold`. */
// local
function xaBeX64SpScanAddLea(v: unknown, j: unknown, n: unknown, r: unknown, imm1: unknown, ltM: unknown, fuel: bigint, acc: unknown): unknown {
  if (((j >= n) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = al_vec_ref(v, j);
    const op = head(ins);
    if (((op === 148n) &&
      (head(tail(ins)) === r) &&
      (nth(4n, ins) === 0n) &&
      (((nth(3n, ins) === r) && (!(nth(2n, ins) === r))) ||
        ((nth(2n, ins) === r) && (!(nth(3n, ins) === r)))) &&
      al_truthy((() => {
        const b = ((nth(3n, ins) === r) ? nth(2n, ins) : nth(3n, ins));
        const d2 = (imm1 + nth(5n, ins));
        return (al_truthy(xaBeX64I32Fits(d2)) ? al_bool((!((b === 5n) && (d2 < 0n)))) : null);
      })()))) {
      const b = ((nth(3n, ins) === r) ? nth(2n, ins) : nth(3n, ins));
      return cons(cons([148n, r, b, r, 0n, (imm1 + nth(5n, ins))], acc), al_wrap((j + 1n)));
    } else if ((((op === 4n) || (op === 10n) || (op === 11n) || (op === 12n)) && (!(head(tail(ins)) === r)))) {
      return xaBeX64SpScanAddLea(v, al_wrap((j + 1n)), n, r, imm1, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else if (((op === 22n) && (!(head(tail(ins)) === r)) && (!(nth(2n, ins) === r)))) {
      return xaBeX64SpScanAddLea(v, al_wrap((j + 1n)), n, r, imm1, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else if ((((op === 5n) || (op === 6n)) && al_truthy(xaBeX64SpTrapLblP(nth(2n, ins), ltM)))) {
      return xaBeX64SpScanAddLea(v, al_wrap((j + 1n)), n, r, imm1, ltM, al_wrap((fuel - 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/**
 * Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
 * entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
 * Fails closed if `ir` contains any indirect register jump (`op 60`).
 */
export function xaBeX64FramedRawOpt(ir: unknown, allowP: unknown): unknown {
  if (((ir === null) || (!al_truthy(allowP)) || al_truthy(xaBeX64ExtHasIndirectP(ir)))) {
    return ir;
  } else {
    const ir1 = xaBeX64RematAddSpills(ir);
    const ir2 = xaBeX64PromoteOneSpill(ir1);
    const ir3 = xaBeX64DropEntryDomTests(ir2);
    const lt = xaBeX64PpLblTails(ir3, new Map());
    const mx = al_wrap((xaBeX64SpMaxLbl(ir3, 100000n) + 1n));
    const ir4 = xaBeX64SpThreadDiamond(ir3, lt, mx, new Map(), null);
    const sp4 = xaBeX64FcsSplitPro(ir4, null);
    const sc4 = ((sp4 === null) ? null : xaBeX64SpScanRbp(nth(2n, sp4), new Map(), new Map()));
    const bad4 = ((sc4 === null) ? null : head(sc4));
    const ix = xaBeX64SpIndexIr(ir4, 0n, new Map(), null);
    const lt4 = xaBeX64PpLblTails(ir4, new Map());
    return xaBeX64SpPostPolish(head(ix), 0n, al_len(head(ix)), tail(ix), lt4, bad4, null);
  }
}

/** Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die. */
export function xaBeX64LvFoldAddSib(d: unknown, s: unknown, o0: unknown, l0: unknown): unknown {
  if (((d === 4n) || (d === 5n) || (s === 4n) || (s === 5n) || (!((l0 & 65536n) === 0n)))) {
    return null;
  } else {
    const op0 = head(o0);
    const dDead = al_bool(((l0 & al_wrap((1n << (d & 63n)))) === 0n));
    if ((((op0 === 11n) || (op0 === 12n)) &&
      (nth(1n, o0) === d) &&
      al_truthy((() => {
        const dp = ((op0 === 11n) ? nth(2n, o0) : al_wrap((0n - nth(2n, o0))));
        return xaBeX64I32Fits(dp);
      })()))) {
      return [148n, d, d, s, 0n, ((op0 === 11n) ? nth(2n, o0) : al_wrap((0n - nth(2n, o0))))];
    } else if (((op0 === 14n) &&
      (nth(2n, o0) === d) &&
      ((nth(1n, o0) === d) || al_truthy(dDead)) &&
      (!(nth(1n, o0) === 4n)) &&
      (!(nth(1n, o0) === 5n)) &&
      al_truthy(xaBeX64I32Fits(nth(3n, o0))))) {
      return [148n, nth(1n, o0), d, s, 0n, nth(3n, o0)];
    } else if ((((op0 === 2n) || (op0 === 38n)) &&
      (nth(2n, o0) === d) &&
      ((nth(1n, o0) === d) || al_truthy(dDead)) &&
      al_truthy(xaBeX64I32Fits(nth(3n, o0))))) {
      const nop = ((op0 === 2n) ? 187n : 40n);
      const dp = nth(3n, o0);
      if ((dp === 0n)) {
        return [nop, nth(1n, o0), d, s];
      } else {
        return [nop, nth(1n, o0), d, s, dp];
      }
    } else if ((((op0 === 3n) || (op0 === 39n)) &&
      (nth(1n, o0) === d) &&
      al_truthy(dDead) &&
      (!(nth(3n, o0) === d)) &&
      al_truthy(xaBeX64I32Fits(nth(2n, o0))))) {
      const nop = ((op0 === 3n) ? 188n : 41n);
      const dp = nth(2n, o0);
      if ((dp === 0n)) {
        return [nop, d, s, nth(3n, o0)];
      } else {
        return [nop, d, s, nth(3n, o0), dp];
      }
    } else {
      return null;
    }
  }
}

/** Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op. */
export function xaBeX64LvFoldShlAdd(a: unknown, k: unknown, o0: unknown, l0: unknown): unknown {
  if (((!numberp(k)) || (k < 1n) || (k > 3n) || (a === 4n) || (a === 5n) || (!((l0 & 65536n) === 0n)))) {
    return null;
  } else {
    const op0 = head(o0);
    const ad = al_bool(((l0 & al_wrap((1n << (a & 63n)))) === 0n));
    if ((op0 === 23n)) {
      const d = nth(1n, o0);
      const b = nth(2n, o0);
      if (((d === 4n) || (d === 5n) || (b === 4n) || (b === 5n) || (d === b))) {
        return null;
      } else if ((d === a)) {
        return [148n, a, b, a, k, 0n];
      } else if (((b === a) && al_truthy(ad))) {
        return [148n, d, d, a, k, 0n];
      } else {
        return null;
      }
    } else if (((op0 === 148n) && (nth(4n, o0) === 0n) && ((nth(1n, o0) === a) || al_truthy(ad)))) {
      const b = nth(2n, o0);
      const ix = nth(3n, o0);
      const other = (((ix === a) && (!(b === a))) ? b : (((b === a) && (!(ix === a))) ? ix : -1n));
      if (((other < 0n) || (other === 5n))) {
        return null;
      } else {
        return [148n, nth(1n, o0), other, a, k, nth(5n, o0)];
      }
    } else if (((k === 3n) && (op0 === 187n) && ((nth(1n, o0) === a) || al_truthy(ad)))) {
      const b = nth(2n, o0);
      const ix = nth(3n, o0);
      const dp = xaIdxDisp(o0);
      const other = (((ix === a) && (!(b === a))) ? b : (((b === a) && (!(ix === a))) ? ix : -1n));
      if (((other < 0n) || (other === 5n))) {
        return null;
      } else if ((dp === 0n)) {
        return [44n, nth(1n, o0), other, a];
      } else {
        return [44n, nth(1n, o0), other, a, dp];
      }
    } else if (((k === 3n) && (op0 === 188n) && al_truthy(ad) && (!(nth(3n, o0) === a)))) {
      const b = nth(1n, o0);
      const ix = nth(2n, o0);
      const dp = xaIdxDisp(o0);
      const other = (((ix === a) && (!(b === a))) ? b : (((b === a) && (!(ix === a))) ? ix : -1n));
      if (((other < 0n) || (other === 5n))) {
        return null;
      } else if ((dp === 0n)) {
        return [45n, other, a, nth(3n, o0)];
      } else {
        return [45n, other, a, nth(3n, o0), dp];
      }
    } else {
      return null;
    }
  }
}

/** Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store. */
export function xaBeX64LvFoldLeasib(ins: unknown, o0: unknown, l0: unknown): unknown {
  const d = nth(1n, ins);
  const b = nth(2n, ins);
  const ix = nth(3n, ins);
  const sc = nth(4n, ins);
  const dp1 = nth(5n, ins);
  const op0 = head(o0);
  const dDead = al_bool(((l0 & al_wrap((1n << (d & 63n)))) === 0n));
  if (((b === 5n) || (ix === 4n) || (ix === 5n))) {
    return null;
  } else if ((((op0 === 11n) || (op0 === 12n)) && (nth(1n, o0) === d) && ((l0 & 65536n) === 0n))) {
    const sum_2 = (dp1 + ((op0 === 11n) ? nth(2n, o0) : al_wrap((0n - nth(2n, o0)))));
    if (al_truthy(xaBeX64I32Fits(sum_2))) {
      return [148n, d, b, ix, sc, sum_2];
    } else {
      return null;
    }
  } else if (((op0 === 14n) &&
    (nth(2n, o0) === d) &&
    ((nth(1n, o0) === d) || al_truthy(dDead)) &&
    (!(nth(1n, o0) === 4n)) &&
    (!(nth(1n, o0) === 5n)) &&
    al_truthy(xaBeX64I32Fits((dp1 + nth(3n, o0)))))) {
    return [148n, nth(1n, o0), b, ix, sc, (dp1 + nth(3n, o0))];
  } else if ((((op0 === 2n) || (op0 === 38n) || (op0 === 135n) || (op0 === 245n)) &&
    (nth(2n, o0) === d) &&
    ((nth(1n, o0) === d) || al_truthy(dDead)) &&
    al_truthy(xaBeX64I32Fits((dp1 + nth(3n, o0)))))) {
    const sum_2 = (dp1 + nth(3n, o0));
    const nop = (((op0 === 2n) && (sc === 3n)) ? 44n : (((op0 === 2n) && (sc === 0n)) ? 187n : (((op0 === 38n) && (sc === 0n)) ? 40n : (((op0 === 245n) && (sc === 0n)) ? 246n : (((op0 === 135n) && (sc === 2n)) ? 42n : (((op0 === 135n) && (sc === 0n)) ? 247n : 0n))))));
    if ((nop === 0n)) {
      return null;
    } else if ((sum_2 === 0n)) {
      return [nop, nth(1n, o0), b, ix];
    } else {
      return [nop, nth(1n, o0), b, ix, sum_2];
    }
  } else if ((((op0 === 3n) || (op0 === 39n) || (op0 === 136n)) &&
    (nth(1n, o0) === d) &&
    al_truthy(dDead) &&
    (!(nth(3n, o0) === d)) &&
    al_truthy(xaBeX64I32Fits((dp1 + nth(2n, o0)))))) {
    const sum_2 = (dp1 + nth(2n, o0));
    const nop = (((op0 === 3n) && (sc === 3n)) ? 45n : (((op0 === 3n) && (sc === 0n)) ? 188n : (((op0 === 39n) && (sc === 0n)) ? 41n : (((op0 === 136n) && (sc === 2n)) ? 43n : (((op0 === 136n) && (sc === 0n)) ? 248n : 0n)))));
    if ((nop === 0n)) {
      return null;
    } else if ((sum_2 === 0n)) {
      return [nop, b, ix, nth(3n, o0)];
    } else {
      return [nop, b, ix, nth(3n, o0), sum_2];
    }
  } else {
    return null;
  }
}

/** Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision. */
// local
function xaBeX64LvShlCmpJccs(r: unknown, xs: unknown, ls: unknown, lblToBid: unknown, liveInM: unknown, jn: unknown, acc: unknown): unknown {
  if (((jn > 0n) &&
    pairp(xs) &&
    al_truthy((() => {
      const x = head(xs);
      return (
        ((head(x) === 5n) || (head(x) === 6n))
          ? (
            al_truthy(xaBeX64InvertibleCcP(nth(1n, x)))
              ? (() => {
                const tin = xaBeX64LvTgtIn(nth(2n, x), lblToBid, liveInM);
                return (al_bool((tin >= 0n)) && al_bool(((tin & al_wrap((1n << (r & 63n)))) === 0n)));
              })()
              : null
          )
          : null
      );
    })()))) {
    return xaBeX64LvShlCmpJccs(r, tail(xs), tail(ls), lblToBid, liveInM, al_wrap((jn - 1n)), cons(head(xs), acc));
  } else {
    return [acc, xs, ls];
  }
}

/**
 * Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
 * every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
 */
export function xaBeX64LvShlCmpChain(r: unknown, k: unknown, mask: unknown, xs: unknown, ls: unknown, lblToBid: unknown, liveInM: unknown, n: unknown, acc: unknown): unknown {
  if (((n <= 0n) || (xs === null))) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    if (((head(x) === 10n) &&
      (nth(1n, x) === r) &&
      al_truthy((() => {
        const imm = nth(2n, x);
        return (numberp(imm) && (al_bool((imm >= 0n)) && al_bool(((imm & mask) === 0n))));
      })()))) {
      const ncmp = [10n, r, (nth(2n, x) >> (k & 63n))];
      if (((lx & al_wrap((1n << (r & 63n)))) === 0n)) {
        if (((tail(xs) === null) ||
          (!((head(head(tail(xs))) === 5n) || (head(head(tail(xs))) === 6n))) ||
          al_truthy(xaBeX64InvertibleCcP(nth(1n, head(tail(xs))))))) {
          return [cons(ncmp, acc), lx, tail(xs), tail(ls)];
        } else {
          return null;
        }
      } else {
        const jr = xaBeX64LvShlCmpJccs(r, tail(xs), tail(ls), lblToBid, liveInM, 2n, cons(ncmp, acc));
        if (al_eq(nth(1n, jr), tail(xs))) {
          return null;
        } else {
          return xaBeX64LvShlCmpChain(r, k, mask, nth(1n, jr), nth(2n, jr), lblToBid, liveInM, al_wrap((n - 1n)), nth(0n, jr));
        }
      }
    } else {
      return null;
    }
  }
}

