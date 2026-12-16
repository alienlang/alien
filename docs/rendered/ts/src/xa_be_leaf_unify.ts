// [Alien pure view (ts) | 256 fns, 0 structs | 0 effectful]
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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
 * Apply one script step `(round rule a b)` to ref through its checked applier, returning the new ref or 'fail. A step
 * of a later round first discards the cached analysis, so every round re-proves on a fresh post-fixpoint.
 */
export function xaBeLeafUbStep(ref: unknown, step: unknown): unknown {
  const rnd = nth(0n, step);
  const rule = nth(1n, step);
  const a = nth(2n, step);
  const b = nth(3n, step);
  const ref0 = (() => {
    const r0 = ((rnd > (ref.get("round") ?? null)) ? xaBeLeafRwDirty(mapPut(ref, "round", rnd)) : ref);
    if ((al_eq(rule, sym("r6")) || ((r0.get("r6-an") ?? null) === null))) {
      return r0;
    } else {
      return mapPut(mapPut(r0, "r6-an", null), "r6-tch", null);
    }
  })();
  if ((rnd < (ref.get("round") ?? null))) {
    return sym("fail");
  } else if (al_eq(rule, sym("r0"))) {
    return xaBeLeafRwR0(ref0, a);
  } else if (al_eq(rule, sym("r1"))) {
    return xaBeLeafRwR1(ref0, a);
  } else if (al_eq(rule, sym("r1b"))) {
    return xaBeLeafRwR1b(ref0, a);
  } else if (al_eq(rule, sym("r1bt"))) {
    return xaBeLeafRwR1bt(ref0, a);
  } else if (al_eq(rule, sym("r2"))) {
    return xaBeLeafRwR2(ref0, a);
  } else if (al_eq(rule, sym("r2z"))) {
    return xaBeLeafRwR2z(ref0, a);
  } else if (al_eq(rule, sym("r3"))) {
    return xaBeLeafRwR3(ref0, a);
  } else if (al_eq(rule, sym("r3w"))) {
    return xaBeLeafRwR3w(ref0, a);
  } else if (al_eq(rule, sym("r5"))) {
    return xaBeLeafRwR5(ref0, a);
  } else if (al_eq(rule, sym("r5u"))) {
    return xaBeLeafRwR5u(ref0, a);
  } else if (al_eq(rule, sym("r5u64"))) {
    return xaBeLeafRwR5u64(ref0);
  } else if (al_eq(rule, sym("r5u64a"))) {
    return xaBeLeafRwR5u64a(ref0);
  } else if (al_eq(rule, sym("r5f"))) {
    return xaBeLeafRwR5f(ref0);
  } else if (al_eq(rule, sym("r5s"))) {
    return xaBeLeafRwR5s(ref0, a);
  } else if (al_eq(rule, sym("r5a"))) {
    return xaBeLeafRwR5a(ref0, a);
  } else if (al_eq(rule, sym("r6"))) {
    return xaBeLeafRwR6(ref0, a);
  } else if (al_eq(rule, sym("r6final"))) {
    return xaBeLeafRwR6Final(ref0);
  } else if (al_eq(rule, sym("r7"))) {
    return xaBeLeafRwR7(ref0, a);
  } else if (al_eq(rule, sym("r7b"))) {
    return xaBeLeafRwR7b(ref0);
  } else if (al_eq(rule, sym("r8"))) {
    return xaBeLeafRwR8(ref0, a);
  } else if (al_eq(rule, sym("r8nc"))) {
    return xaBeLeafRwR8nc(ref0, a);
  } else if (al_eq(rule, sym("r8edge"))) {
    return xaBeLeafRwR8edge(ref0, a, b);
  } else if (al_eq(rule, sym("r8e"))) {
    return xaBeLeafRwR8e(ref0, a);
  } else if (al_eq(rule, sym("r8ncro"))) {
    return xaBeLeafRwR8ncRo(ref0, a);
  } else if (al_eq(rule, sym("r9g"))) {
    return xaBeLeafRwR9g(ref0, a);
  } else if (al_eq(rule, sym("r9"))) {
    return xaBeLeafRwR9(ref0, a);
  } else if (al_eq(rule, sym("r10"))) {
    return xaBeLeafRwR10(ref0, a);
  } else if (al_eq(rule, sym("r10p"))) {
    return xaBeLeafRwR10p(ref0, a, b);
  } else if (al_eq(rule, sym("r10s"))) {
    return xaBeLeafRwR10s(ref0, a);
  } else if (al_eq(rule, sym("r10m"))) {
    return xaBeLeafRwR10m(ref0, a);
  } else if (al_eq(rule, sym("r11u"))) {
    return xaBeLeafRwR11U64(ref0, a);
  } else if (al_eq(rule, sym("r11b"))) {
    return xaBeLeafRwR11Bool(ref0, a);
  } else if (al_eq(rule, sym("r11bj"))) {
    return xaBeLeafRwR11BoolJoint(ref0);
  } else if (al_eq(rule, sym("r11f"))) {
    return xaBeLeafRwR11F64(ref0);
  } else if (al_eq(rule, sym("r11p"))) {
    return xaBeLeafRwR11Ptr(ref0, a);
  } else if (al_eq(rule, sym("r16"))) {
    return xaBeLeafRwR16(ref0, a);
  } else if (al_eq(rule, sym("r12"))) {
    return xaBeLeafRwR12Opt(ref0, a, null);
  } else if (al_eq(rule, sym("r12g"))) {
    return xaBeLeafRwR12Opt(ref0, a, true);
  } else if (al_eq(rule, sym("r12w"))) {
    return xaBeLeafRwDirty(ref0);
  } else if (al_eq(rule, sym("r13"))) {
    return xaBeLeafRwR13(ref0, a);
  } else if (al_eq(rule, sym("r14"))) {
    return xaBeLeafRwR14(ref0, a);
  } else if (al_eq(rule, sym("r15"))) {
    return xaBeLeafRwR15(ref0, a);
  } else if (al_eq(rule, sym("r17"))) {
    return xaBeLeafRwR17(ref0, a);
  } else {
    return sym("fail");
  }
}

/** Search state `(ref script-rev applied-p budget)`: try step while budget > 0; on success record it. */
export function xaBeLeafUbTry(s: unknown, step: unknown): unknown {
  const rem = nth(3n, s);
  if ((rem <= 0n)) {
    return s;
  } else {
    const r = xaBeLeafUbStep(nth(0n, s), step);
    if (al_eq(r, sym("fail"))) {
      return [nth(0n, s), nth(1n, s), nth(2n, s), al_wrap((rem - 1n))];
    } else {
      return [r, cons(step, nth(1n, s)), true, al_wrap((rem - 1n))];
    }
  }
}

/** Try `(rnd rule x)` for every x of xs, stopping early if the global work budget is exhausted. */
export function xaBeLeafUbTryEach(s: unknown, rnd: unknown, rule: unknown, xs: unknown): unknown {
  if (((xs === null) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    return xaBeLeafUbTryEach(xaBeLeafUbTry(s, [rnd, rule, head(xs)]), rnd, rule, tail(xs));
  }
}

/**
 * xa-be-leaf-ub-try-each that also stops once the clone exceeds the post-unbox block cap: each checked R6 return adds
 * blocks and no later finish pass removes any, so such a clone can only decline and further analysis is wasted.
 */
export function xaBeLeafUbTryEachCapped(s: unknown, rnd: unknown, rule: unknown, xs: unknown): unknown {
  if (((xs === null) ||
    (nth(3n, s) <= 0n) ||
    (xaListLen(((nth(0n, s)).get("order") ?? null)) > xaBeLeafUbMaxBlks()))) {
    return s;
  } else {
    return xaBeLeafUbTryEachCapped(xaBeLeafUbTry(s, [rnd, rule, head(xs)]), rnd, rule, tail(xs));
  }
}

/** Blocks of ref carrying `cold` with at least two incoming references (Step 3b candidates; O(N) via `pc`). */
export function xaBeLeafUbSharedCold(ref: unknown, ns: unknown): unknown {
  return xaBeLeafUbSharedColdAcc(ref, ns, xaBeLeafRwPredCounts(ref), null);
}

export function xaBeLeafUbSharedColdAcc(ref: unknown, ns: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else if ((pc.has(head(ns)) &&
    ((pc.get(head(ns)) ?? null) >= 2n) &&
    al_truthy(xaBeLeafRwColdP(xaBeLeafRwBlk(ref, head(ns)))))) {
    return xaBeLeafUbSharedColdAcc(ref, tail(ns), pc, cons(head(ns), acc));
  } else {
    return xaBeLeafUbSharedColdAcc(ref, tail(ns), pc, acc);
  }
}

/** Names of blocks of ref ending in `br` / `ret`, and of cold-or-trap blocks. */
export function xaBeLeafUbBlksByTop(ref: unknown, ns: unknown, top: unknown): unknown {
  return xaBeLeafUbBlksByTopAcc(ref, ns, top, null);
}

export function xaBeLeafUbBlksByTopAcc(ref: unknown, ns: unknown, top: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else if (al_equal(xaBeLeafRwTop(xaBeLeafRwBlk(ref, head(ns))), top)) {
    return xaBeLeafUbBlksByTopAcc(ref, tail(ns), top, cons(head(ns), acc));
  } else {
    return xaBeLeafUbBlksByTopAcc(ref, tail(ns), top, acc);
  }
}

/** True when `ref` has at least one static 64-bit BigInt constant in `[-2^63, 2^64 - 1]` (candidate for `R5u64a`). */
export function xaBeLeafUbHasU64BigP(ref: unknown): unknown {
  return xaBeLeafUbHasU64BigKs((ref.get("bigs") ?? null), mapKeys((ref.get("bigs") ?? null)));
}

export function xaBeLeafUbHasU64BigKs(bm: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (al_truthy((() => {
    const bv = (bm.get(head(ks)) ?? null);
    return (
      numberp(bv) &&
      (al_bool((bv >= -9223372036854775808n)) && al_bool((bv <= 18446744073709551615n)))
    );
  })())) {
    return true;
  } else {
    return xaBeLeafUbHasU64BigKs(bm, tail(ks));
  }
}

/**
 * True when block `b` contains a fresh `l.alloc`, static 64-bit BigInt constant, or 64-bit arithmetic fallback on a
 * BigInt/u64 carrier that `R5s`/`R5u64a` may lower once ordinary cold fallbacks and error arms are pruned first.
 */
export function xaBeLeafUbDeferR8U64P(ref: unknown, b: unknown): unknown {
  return xaBeLeafUbDeferIsP(ref, xaBeLeafRbInsts(b), xaBeLeafUbHasU64BigP(ref));
}

export function xaBeLeafUbDeferIsP(ref: unknown, is: unknown, hasBigs: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_truthy((() => {
    const i = head(is);
    const op = xaBeLeafRwOp(i);
    const rs = xaBeLeafRwRtSym(i);
    const a0 = (al_equal(op, "h.const") ? xaBeLeafRwArg(i, 0n) : null);
    return (
      al_equal(op, "l.alloc")
        ? true
        : (
          al_equal(rs, "rt_b_u8_vec_make")
            ? true
            : (
              al_equal(rs, "rt_b_i32_vec_make")
                ? true
                : (
                  al_equal(rs, "rt_b_i64_vec_make")
                    ? true
                    : (
                      al_equal(rs, "rt_b_f64_vec_make")
                        ? true
                        : al_or(
                          xaBeLeafRwR17SymP(rs),
                          () => (
                            al_truthy(hasBigs)
                              ? al_or(
                                (
                                  pairp(a0)
                                    ? (
                                      al_eq(head(a0), sym("imm-data"))
                                        ? (() => {
                                          const bv = ((ref.get("bigs") ?? null).get(al_str(nth(1n, a0))) ?? null);
                                          return (
                                            numberp(bv) &&
                                            (al_bool((bv >= -9223372036854775808n)) && al_bool((bv <= 18446744073709551615n)))
                                          );
                                        })()
                                        : null
                                    )
                                    : null
                                ),
                                () => (
                                  (al_equal(rs, "rt_div2") ||
                                    al_equal(rs, "rt_sub2") ||
                                    al_equal(rs, "rt_mul2") ||
                                    al_equal(rs, "rt_add2"))
                                    ? (
                                      (xaListLen(xaAirInstArgs(i)) === 3n)
                                        ? al_or(
                                          xaBeLeafRwR5u64aBig(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 1n))),
                                          () => xaBeLeafRwR5u64aBig(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 2n)))
                                        )
                                        : null
                                    )
                                    : null
                                )
                              )
                              : null
                          )
                        )
                    )
                )
            )
        )
    );
  })())) {
    return true;
  } else {
    return xaBeLeafUbDeferIsP(ref, tail(is), hasBigs);
  }
}

export function xaBeLeafUbBailCandsTch(ref: unknown, ns: unknown, tch: unknown, acc: unknown): unknown {
  const all = xaBeLeafUbBailCandsRaw(ref, ns, tch, null);
  const nonDef = xaBeLeafUbR8ncNondef(ref, all, null);
  if (pairp(nonDef)) {
    return cons(true, nonDef);
  } else {
    return cons(null, null);
  }
}

export function xaBeLeafUbBailCandsRaw(ref: unknown, ns: unknown, tch: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else if (al_truthy((() => {
    const b = xaBeLeafRwBlk(ref, head(ns));
    return (
      (!tch.has(head(ns)))
        ? (
          (!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))))
            ? (
              al_truthy(al_or(xaBeLeafRwColdP(b), () => al_equal(xaBeLeafRwTop(b), "trap")))
                ? xaBeLeafRwR8BodyOkP(ref, b)
                : null
            )
            : null
        )
        : null
    );
  })())) {
    return xaBeLeafUbBailCandsRaw(ref, tail(ns), tch, cons(head(ns), acc));
  } else {
    return xaBeLeafUbBailCandsRaw(ref, tail(ns), tch, acc);
  }
}

/**
 * Iterate R8 bailouts within the current round, refreshing conservative `tch` (reusing cached `an`, zero extra
 * `iv-analyze` calls) whenever bailing cold blocks remove outgoing edges that un-touch downstream cold blocks;
 * yields back to the next round once non-deferred cold blocks finish and only deferred BigInt/alloc blocks remain.
 */
export function xaBeLeafUbBailStep(s: unknown, r: unknown): unknown {
  return xaBeLeafUbBailFix(s, r, 64n, null);
}

export function xaBeLeafUbBailFix(s: unknown, r: unknown, fuel: unknown, didNondef: unknown): unknown {
  if (((fuel <= 0n) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    const ref0 = (
      al_truthy(((nth(0n, s)).get("tch-stale") ?? null))
        ? mapPut(mapPut(nth(0n, s), "tch", null), "tch-stale", null)
        : nth(0n, s)
    );
    const rt = xaBeLeafRwTouchedRes(ref0);
    const ref1 = head(rt);
    const tch = tail(rt);
    const cr = xaBeLeafUbBailCandsTch(ref1, (ref1.get("order") ?? null), tch, null);
    const ndP = head(cr);
    const cs = tail(cr);
    if (((cs === null) || (al_truthy(didNondef) && (!al_truthy(ndP))))) {
      return [ref1, nth(1n, s), nth(2n, s), nth(3n, s)];
    } else {
      const s1 = xaBeLeafUbTryEach([ref1, nth(1n, s), null, nth(3n, s)], r, sym("r8"), cs);
      const s2 = [nth(0n, s1), nth(1n, s1), al_or(nth(2n, s), () => nth(2n, s1)), nth(3n, s1)];
      const over = al_bool((xaBeLeafUbCountBails(nth(0n, s2), ((nth(0n, s2)).get("order") ?? null), 0n) >= 96n));
      if (((!(al_truthy(nth(2n, s1)))) ||
        al_truthy(over) ||
        (!(al_truthy(((nth(0n, s2)).get("tch-stale") ?? null)))))) {
        return s2;
      } else {
        return xaBeLeafUbBailFix(s2, r, al_wrap((fuel - 1n)), (al_truthy(didNondef) ? didNondef : ndP));
      }
    }
  }
}

/** O(N) candidate pre-filters for R3, R3w, R5u, R7b, R5f (avoiding full-graph failed applier scans per round). */
export function xaBeLeafUbHasRtsymP(ref: unknown, ns: unknown, syms: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbIsRtsymP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), syms))) {
    return true;
  } else {
    return xaBeLeafUbHasRtsymP(ref, tail(ns), syms);
  }
}

export function xaBeLeafUbIsRtsymP(is: unknown, syms: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_truthy(xaBeX64LeafInP(xaBeLeafRwRtSym(head(is)), syms))) {
    return true;
  } else {
    return xaBeLeafUbIsRtsymP(tail(is), syms);
  }
}

export function xaBeLeafUbR3Cands(ref: unknown): unknown {
  if ((!(al_truthy(xaBeLeafUbHasRtsymP(ref, (ref.get("order") ?? null), ["rt_ffi_read_i64", "rt_ffi_read_u64_be", "rt_i64_to_val"]))))) {
    return null;
  } else {
    return xaBeLeafUbR3CandsAcc(ref, (ref.get("order") ?? null), xaBeLeafRwPredCounts(ref), null);
  }
}

export function xaBeLeafUbR3CandsAcc(ref: unknown, ns: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else if ((pc.has(head(ns)) &&
    ((pc.get(head(ns)) ?? null) === 2n) &&
    (xaListLen(xaBeLeafRbParams(xaBeLeafRwBlk(ref, head(ns)))) === 1n))) {
    return xaBeLeafUbR3CandsAcc(ref, tail(ns), pc, cons(head(ns), acc));
  } else {
    return xaBeLeafUbR3CandsAcc(ref, tail(ns), pc, acc);
  }
}

export function xaBeLeafUbR3wCands(ref: unknown): unknown {
  const ord = (ref.get("order") ?? null);
  if (((ord === null) ||
    (!(al_truthy(xaBeLeafUbHasRtsymP(ref, ord, ["rt_ffi_write_i64", "rt_ffi_write_u64_be"])))))) {
    return null;
  } else {
    return xaBeLeafUbR3wCandsAcc(ref, tail(ord), xaBeLeafRwPredCounts(ref), null);
  }
}

export function xaBeLeafUbR3wCandsAcc(ref: unknown, ns: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else if (al_truthy((() => {
    const b = xaBeLeafRwBlk(ref, head(ns));
    return (
      al_bool(pc.has(head(ns))) &&
      (
        al_bool(((pc.get(head(ns)) ?? null) === 1n)) &&
        (
          al_bool((xaBeLeafRbParams(b) === null)) &&
          al_bool((!(xaBeLeafRwR3wOnlyStore(xaBeLeafRbInsts(b), null) === null)))
        )
      )
    );
  })())) {
    return xaBeLeafUbR3wCandsAcc(ref, tail(ns), pc, cons(head(ns), acc));
  } else {
    return xaBeLeafUbR3wCandsAcc(ref, tail(ns), pc, acc);
  }
}

export function xaBeLeafUbR5uCands(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbR5uCands(ref, tail(ns), xaBeLeafUbR5uIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), acc));
  }
}

export function xaBeLeafUbR5uIs(is: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else if ((al_truthy(xaBeLeafRwU64BoxSymP(xaBeLeafRwRtSym(head(is)))) &&
    al_equal(xaBeLeafRwDty(head(is)), "val"))) {
    return xaBeLeafUbR5uIs(tail(is), cons(xaBeLeafRwD0(head(is)), acc));
  } else {
    return xaBeLeafUbR5uIs(tail(is), acc);
  }
}

export function xaBeLeafUbHasBoolSeedP(ref: unknown): unknown {
  return (
    (mapp((ref.get("vb") ?? null)) && (al_len((ref.get("vb") ?? null)) > 0n))
      ? true
      : xaBeLeafUbHasBconstNs(ref, (ref.get("order") ?? null))
  );
}

export function xaBeLeafUbHasBconstNs(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbHasBconstIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafUbHasBconstNs(ref, tail(ns));
  }
}

export function xaBeLeafUbHasBconstIs(is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_equal(xaBeLeafRwOp(head(is)), "h.const") &&
    (al_equal(xaBeLeafRwArg(head(is), 0n), [sym("imm-t")]) ||
      al_equal(xaBeLeafRwArg(head(is), 0n), [sym("imm-nil")])))) {
    return true;
  } else {
    return xaBeLeafUbHasBconstIs(tail(is));
  }
}

export function xaBeLeafUbHasF64BoxP(ref: unknown): unknown {
  return (
    (mapp((ref.get("f64s") ?? null)) && (al_len((ref.get("f64s") ?? null)) > 0n))
      ? true
      : xaBeLeafUbHasFboxNs(ref, (ref.get("order") ?? null))
  );
}

export function xaBeLeafUbHasFboxNs(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbHasFboxIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafUbHasFboxNs(ref, tail(ns));
  }
}

export function xaBeLeafUbHasFboxIs(is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_equal(xaBeLeafRwRtSym(head(is)), "rt_f64_box") ||
    (al_equal(xaBeLeafRwOp(head(is)), "l.alloc") &&
      al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(head(is), 0n), 16n)) &&
      al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(head(is), 1n), 4312n))))) {
    return true;
  } else {
    return xaBeLeafUbHasFboxIs(tail(is));
  }
}

/** Destinations of every `val` select (R7 candidates) and every division (R9 candidates). */
export function xaBeLeafUbInstsWhere(ref: unknown, ns: unknown, ops: unknown, ty: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbInstsWhere(ref, tail(ns), ops, ty, xaBeLeafUbIw(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), ops, ty, acc));
  }
}

export function xaBeLeafUbIw(is: unknown, ops: unknown, ty: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else if ((al_truthy(member(xaBeLeafRwOp(head(is)), ops)) &&
    ((ty === null) || al_equal(xaBeLeafRwDty(head(is)), ty)))) {
    return xaBeLeafUbIw(tail(is), ops, ty, cons(xaBeLeafRwD0(head(is)), acc));
  } else {
    return xaBeLeafUbIw(tail(is), ops, ty, acc);
  }
}

/** Unused parameters `(blk . j)` of non-entry blocks (R10p all-edge prune candidates), highest index first, via O(1) `uc`. */
export function xaBeLeafUbDeadParams(ref: unknown, ns: unknown, acc: unknown): unknown {
  return xaBeLeafUbDeadParamsUc(ref, ns, xaBeLeafRwUseCounts(ref), acc);
}

export function xaBeLeafUbDeadParamsUc(ref: unknown, ns: unknown, uc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    return xaBeLeafUbDeadParamsUc(ref, tail(ns), uc, xaBeLeafUbDp(uc, head(ns), xaBeLeafRbParams(xaBeLeafRwBlk(ref, head(ns))), 0n, acc));
  }
}

export function xaBeLeafUbDp(uc: unknown, bn: unknown, ps: unknown, j: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if ((!uc.has(head(head(ps))))) {
    return xaBeLeafUbDp(uc, bn, tail(ps), al_wrap((j + 1n)), cons(cons(bn, j), acc));
  } else {
    return xaBeLeafUbDp(uc, bn, tail(ps), al_wrap((j + 1n)), acc);
  }
}

export function xaBeLeafUbTryDps(s: unknown, rnd: unknown, dps: unknown): unknown {
  if (((dps === null) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    return xaBeLeafUbTryDps(xaBeLeafUbTry(s, [rnd, sym("r10p"), head(head(dps)), tail(head(dps))]), rnd, tail(dps));
  }
}

/** Collect dead pure instruction destination names in reverse order using the incremental `uc` map. */
export function xaBeLeafUbDeadDsts(ref: unknown): unknown {
  return xaBeLeafUbDdBlks(ref, (ref.get("order") ?? null), xaBeLeafRwUseCounts(ref), null);
}

export function xaBeLeafUbDdBlks(ref: unknown, ns: unknown, uc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    return xaBeLeafUbDdBlks(ref, tail(ns), uc, xaBeLeafUbDdIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), uc, acc));
  }
}

export function xaBeLeafUbDdIs(is: unknown, uc: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else if ((al_truthy(xaBeLeafRwPureP(head(is))) &&
    al_truthy(xaBeLeafUbDdAllZeroP(xaAirInstDsts(head(is)), uc)) &&
    al_truthy(xaBeLeafRwD0(head(is))))) {
    return xaBeLeafUbDdIs(tail(is), uc, cons(xaBeLeafRwD0(head(is)), acc));
  } else {
    return xaBeLeafUbDdIs(tail(is), uc, acc);
  }
}

export function xaBeLeafUbDdAllZeroP(ds: unknown, uc: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if (uc.has(xaAirVDstName(head(ds)))) {
    return null;
  } else {
    return xaBeLeafUbDdAllZeroP(tail(ds), uc);
  }
}

/**
 * R10 to a fixpoint over every dead pure instruction: index lookups (`defm`/`uc`/`useb`) are O(1), while
 * `xa-be-leaf-rw-del-def` / `xa-be-leaf-rw-rm-inst` scans and rebuilds the block's instruction-list prefix
 * (O(I) per deletion, so up to O(I^2) for I dead defs in one block).
 */
export function xaBeLeafUbDce(s: unknown, rnd: unknown, fuel: unknown): unknown {
  const ds = ((nth(3n, s) <= 0n) ? null : xaBeLeafUbDeadDsts(nth(0n, s)));
  const s1 = (
    (ds === null)
      ? [nth(0n, s), nth(1n, s), null, nth(3n, s)]
      : xaBeLeafUbTryEach([nth(0n, s), nth(1n, s), null, nth(3n, s)], rnd, sym("r10"), ds)
  );
  if (((!(al_truthy(nth(2n, s1)))) || (fuel <= 0n) || (nth(3n, s1) <= 0n))) {
    return [nth(0n, s1), nth(1n, s1), al_or(nth(2n, s), () => nth(2n, s1)), nth(3n, s1)];
  } else {
    return xaBeLeafUbDce([nth(0n, s1), nth(1n, s1), true, nth(3n, s1)], rnd, al_wrap((fuel - 1n)));
  }
}

/**
 * Phase 0 (Steps 3b, 3a, R11 carriers): split shared cold blocks, try each parameter carrier, the joint `raw-bool`
 * and `raw-f64` batches, the I1 sandbox folds (both `br` and loop-versioning `l.zext`), and box-only R5f.
 */
export function xaBeLeafUbPhase0(s: unknown): unknown {
  const ref = nth(0n, s);
  const s1 = xaBeLeafUbTryEach(s, 0n, sym("r0"), xaBeLeafUbSharedCold(ref, (ref.get("order") ?? null)));
  const s2 = xaBeLeafUbCarriers(s1, 0n, ((nth(0n, s1)).get("params") ?? null));
  const s2b = (
    pairp(xaBeLeafRwPendingBool(nth(0n, s2), ((nth(0n, s2)).get("params") ?? null)))
      ? xaBeLeafUbTry(s2, [0n, sym("r11bj")])
      : s2
  );
  const s3 = (
    pairp(xaBeLeafRwPendingF64(nth(0n, s2b), ((nth(0n, s2b)).get("params") ?? null)))
      ? xaBeLeafUbTry(s2b, [0n, sym("r11f")])
      : s2b
  );
  const s4 = xaBeLeafUbTryEach(s3, 0n, sym("r2"), xaBeLeafUbBlksByTop(nth(0n, s3), ((nth(0n, s3)).get("order") ?? null), "br"));
  const s4z = xaBeLeafUbTryEach(s4, 0n, sym("r2z"), xaBeLeafUbInstsWhere(nth(0n, s4), ((nth(0n, s4)).get("order") ?? null), ["l.zext"], "i64", null));
  if (al_truthy(xaBeLeafUbHasF64BoxP(nth(0n, s4z)))) {
    return xaBeLeafUbTry(s4z, [0n, sym("r5f")]);
  } else {
    return s4z;
  }
}

export function xaBeLeafUbCarriers(s: unknown, r: unknown, ps: unknown): unknown {
  if (((ps === null) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    const pn = head(head(ps));
    const tg = (((nth(0n, s)).get("tags") ?? null).get(pn) ?? null);
    return xaBeLeafUbCarriers((al_equal(tg, "val-bool-pending") ? xaBeLeafUbTry(s, [r, sym("r11b"), pn]) : ((al_equal(tg, "tagged-60-unsigned") || al_equal(tg, "tagged-61-signed")) ? xaBeLeafUbTry(s, [r, sym("r11u"), pn]) : s)), r, tail(ps));
  }
}

/** Warm the cached analysis of search state s once (so failed `try` steps never discard `an` and re-run `iv-analyze`). */
export function xaBeLeafUbWarm(s: unknown): unknown {
  return [head(xaBeLeafRwAn(nth(0n, s))), nth(1n, s), nth(2n, s), nth(3n, s)];
}

/**
 * Precompute once per round the set of `br` blocks `tn` that are the SOLE surviving W2 nonzero witness for some
 * reachable integer division in `ref` AND whose failing edge targets a cold block eligible for R8 bailout: R1 skips
 * folding `tn` in the search so the 1-cycle zero-test survives for R9 and both MIR verifiers. Cost separates into
 * `iv-analyze`, O(V) W2 index construction (`single-entry-p` fast-rejects multi-pred joins via `pc`), and per-division
 * classification (`alias-src`, `idom` walks in `xa-be-leaf-iv-dom-p`, and cold-arm body checks).
 */
export function xaBeLeafUbKeepW2Map(ref: unknown): unknown {
  if ((!al_truthy(xaBeLeafRwHasDivP(ref)))) {
    return new Map();
  } else {
    const ra = xaBeLeafRwAn(ref);
    const ref1 = head(ra);
    const an = tail(ra);
    if (al_eq(an, sym("fail"))) {
      return new Map();
    } else {
      return xaBeLeafUbKw2Blks(ref1, an, xaBeLeafRwW2Index(ref1, an), (ref1.get("order") ?? null), new Map());
    }
  }
}

export function xaBeLeafUbKw2Blks(ref: unknown, an: unknown, wm: unknown, ns: unknown, km: unknown): unknown {
  if ((ns === null)) {
    return km;
  } else {
    return xaBeLeafUbKw2Blks(ref, an, wm, tail(ns), xaBeLeafUbKw2Is(ref, an, wm, head(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), km));
  }
}

export function xaBeLeafUbKw2Is(ref: unknown, an: unknown, wm: unknown, dbn: unknown, is: unknown, km: unknown): unknown {
  if ((is === null)) {
    return km;
  } else {
    const i = head(is);
    const op = xaBeLeafRwOp(i);
    const dv = (
      ((al_equal(op, "l.sdiv") ||
          al_equal(op, "l.srem") ||
          al_equal(op, "l.udiv") ||
          al_equal(op, "l.urem")) &&
        al_equal(xaBeLeafRwDty(i), "i64"))
        ? xaBeLeafRwVname(xaBeLeafRwArg(i, 1n))
        : null
    );
    const dv0 = (al_truthy(dv) ? xaBeLeafRwAliasSrc(ref, dv, 8n) : null);
    const sole = (al_truthy(dv0) ? xaBeLeafRwW2SoleWm(ref, an, wm, dbn, dv0) : null);
    const km1 = (
      (al_truthy(sole) && (!km.has(sole)) && al_truthy(xaBeLeafUbKw2ArmOkP(ref, sole)))
        ? mapPut(km, sole, true)
        : km
    );
    return xaBeLeafUbKw2Is(ref, an, wm, dbn, tail(is), km1);
  }
}

export function xaBeLeafUbKw2ArmOkP(ref: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const ta = ((al_truthy(b) && al_equal(xaBeLeafRwTop(b), "br")) ? xaAirTermArgs(xaBeLeafRbTerm(b)) : null);
  const ci = (al_truthy(ta) ? xaBeLeafRwDinst(ref, xaBeLeafRwVname(head(ta))) : null);
  const cm = xaBeLeafRwW2Cmp(ci);
  const fsl = (al_truthy(cm) ? ((tail(cm) === 1n) ? 2n : 1n) : null);
  const fb = (al_truthy(fsl) ? xaBeLeafRwBlk(ref, nth(1n, nth(fsl, ta))) : null);
  return (
    al_truthy(fb)
      ? (
        al_truthy(xaBeLeafRwColdP(fb))
          ? al_or(xaBeLeafRwBailTermP(xaBeLeafRbTerm(fb)), () => xaBeLeafRwR8BodyOkP(ref, fb))
          : null
      )
      : null
  );
}

/** Non-entry blocks with non-empty params and pred-count == 1 (R10s single-predecessor param elimination candidates). */
export function xaBeLeafUbSpBlks(ref: unknown): unknown {
  return xaBeLeafUbSpLoop(ref, tail((ref.get("order") ?? null)), xaBeLeafRwPredCounts(ref), null);
}

export function xaBeLeafUbSpLoop(ref: unknown, ns: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const hit = (pairp(xaBeLeafRbParams(b)) && (al_bool(pc.has(bn)) && al_bool(((pc.get(bn) ?? null) === 1n))));
    return xaBeLeafUbSpLoop(ref, tail(ns), pc, (al_truthy(hit) ? cons(bn, acc) : acc));
  }
}

/** One-pass collector returning `(r5a-cands . r17-cands)` for a round (skips `R17` when `ffi` cap is absent). */
export function xaBeLeafUbR5a17Cands(ref: unknown, ns: unknown, is: unknown, ffiP: unknown, a5: unknown, a17: unknown): unknown {
  if (pairp(is)) {
    if ((!(al_equal(xaBeLeafRwOp(head(is)), "call.rt")))) {
      return xaBeLeafUbR5a17Cands(ref, ns, tail(is), ffiP, a5, a17);
    } else {
      const rs = xaBeLeafRwRtSym(head(is));
      if ((al_equal(rs, "rt_b_u8_vec_make") ||
        al_equal(rs, "rt_b_i32_vec_make") ||
        al_equal(rs, "rt_b_i64_vec_make") ||
        al_equal(rs, "rt_b_f64_vec_make"))) {
        return xaBeLeafUbR5a17Cands(ref, ns, tail(is), ffiP, cons(xaBeLeafRwD0(head(is)), a5), a17);
      } else if ((al_truthy(ffiP) && al_truthy(xaBeLeafRwR17SymP(rs)))) {
        return xaBeLeafUbR5a17Cands(ref, ns, tail(is), ffiP, a5, cons(xaBeLeafRwD0(head(is)), a17));
      } else {
        return xaBeLeafUbR5a17Cands(ref, ns, tail(is), ffiP, a5, a17);
      }
    }
  } else if ((ns === null)) {
    return cons(reverse(a5), reverse(a17));
  } else {
    return xaBeLeafUbR5a17Cands(ref, tail(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), ffiP, a5, a17);
  }
}

/**
 * One Step 3e round r: fold proven-constant branches (prune), fold constant-BigInt comparisons (R1b), collapse wide
 * reads and wide writes, return boxes and fixnum-range u64/i64 boxes, booleans (single select and closed networks),
 * fresh f64 boxes, fresh non-escaping pair/struct SRA (R5s), small stack-scratch promotion (R5a), single-pred param
 * elim (R10s), delete dead code, then rewrite every cold/trap block strictly inside PRE to `(trap "leaf_bail")`.
 */
export function xaBeLeafUbRound(s: unknown, r: unknown): unknown {
  const s0 = xaBeLeafUbWarm([xaBeLeafRwDirty(mapPut(nth(0n, s), "round", r)), nth(1n, s), null, nth(3n, s)]);
  const km = xaBeLeafUbKeepW2Map(nth(0n, s0));
  const s1 = xaBeLeafUbTryEach(s0, r, sym("r1"), xaBeLeafRwUnseen(
    xaBeLeafUbBlksByTop(nth(0n, s0), ((nth(0n, s0)).get("order") ?? null), "br"),
    km,
    null
  ));
  const hasSa = (
    al_bool((al_len(((nth(0n, s1)).get("bigs") ?? null)) > 0n)) ||
    pairp(xaBeLeafUbInstsWhere(nth(0n, s1), ((nth(0n, s1)).get("order") ?? null), ["l.alloc"], "ptr", null))
  );
  const s1s = (al_truthy(hasSa) ? xaBeLeafUbTryEach(s1, r, sym("r10s"), xaBeLeafUbSpBlks(nth(0n, s1))) : s1);
  const s1a = xaBeLeafUbTryEach(s1s, r, sym("r5s"), xaBeLeafUbInstsWhere(nth(0n, s1s), ((nth(0n, s1s)).get("order") ?? null), ["l.alloc"], "ptr", null));
  const r517 = (
    ((r > 1n) && al_truthy(((nth(0n, s1a)).get("no-r5a17") ?? null)))
      ? cons(null, null)
      : xaBeLeafUbR5a17Cands(nth(0n, s1a), ((nth(0n, s1a)).get("order") ?? null), null, xaAirCapAllowedP(
        xaAirCapBit("ffi"),
        (() => {
          const c = ((nth(0n, s1a)).get("caps") ?? null);
          if ((c === null)) {
            return 0n;
          } else {
            return c;
          }
        })()
      ), null, null)
  );
  const s1a1 = (
    ((head(r517) === null) && (tail(r517) === null))
      ? [mapPut(nth(0n, s1a), "no-r5a17", true), nth(1n, s1a), nth(2n, s1a), nth(3n, s1a)]
      : s1a
  );
  const s1a2 = (pairp(head(r517)) ? xaBeLeafUbTryEach(s1a1, r, sym("r5a"), head(r517)) : s1a1);
  const s1a30 = (pairp(tail(r517)) ? xaBeLeafUbTryEach(s1a2, r, sym("r17"), tail(r517)) : s1a2);
  const s1a3 = (
    al_eq(nth(1n, s1a30), nth(1n, s1a2))
      ? s1a30
      : xaBeLeafUbCarriers(s1a30, r, ((nth(0n, s1a30)).get("params") ?? null))
  );
  const s1u = (
    (al_len(((nth(0n, s1a3)).get("bigs") ?? null)) > 0n)
      ? xaBeLeafUbTry(s1a3, [r, sym("r5u64a")])
      : s1a3
  );
  const s1b = (
    (al_len(((nth(0n, s1u)).get("bigs") ?? null)) > 0n)
      ? xaBeLeafUbTryEach(s1u, r, sym("r1b"), xaBeLeafUbBlksByTop(nth(0n, s1u), ((nth(0n, s1u)).get("order") ?? null), "br"))
      : s1u
  );
  const s1bt = (
    ((!(al_truthy(nth(2n, s1u)))) && (al_len(((nth(0n, s1b)).get("bigs") ?? null)) > 0n))
      ? xaBeLeafUbTryEach(s1b, r, sym("r1bt"), xaBeLeafUbBlksByTop(nth(0n, s1b), ((nth(0n, s1b)).get("order") ?? null), "br"))
      : s1b
  );
  const s2 = xaBeLeafUbTryEach(s1bt, r, sym("r3"), xaBeLeafUbR3Cands(nth(0n, s1bt)));
  const s2w = xaBeLeafUbTryEach(s2, r, sym("r3w"), xaBeLeafUbR3wCands(nth(0n, s2)));
  const s3 = (
    al_equal(((nth(0n, s2w)).get("cret") ?? null), "u64")
      ? xaBeLeafUbTryEach(s2w, r, sym("r5"), xaBeLeafUbBlksByTop(nth(0n, s2w), ((nth(0n, s2w)).get("order") ?? null), "ret"))
      : s2w
  );
  const s3u = xaBeLeafUbTryEach(s3, r, sym("r5u"), xaBeLeafUbR5uCands(nth(0n, s3), ((nth(0n, s3)).get("order") ?? null), null));
  const s3u64 = (
    pairp(xaBeLeafUbR5uCands(nth(0n, s3u), ((nth(0n, s3u)).get("order") ?? null), null))
      ? xaBeLeafUbTry(s3u, [r, sym("r5u64")])
      : s3u
  );
  const s4 = xaBeLeafUbTryEach(s3u64, r, sym("r7"), xaBeLeafUbInstsWhere(nth(0n, s3u64), ((nth(0n, s3u64)).get("order") ?? null), ["l.select"], "val", null));
  const s4b = (al_truthy(xaBeLeafUbHasBoolSeedP(nth(0n, s4))) ? xaBeLeafUbTry(s4, [r, sym("r7b")]) : s4);
  const s5 = (al_truthy(xaBeLeafUbHasF64BoxP(nth(0n, s4b))) ? xaBeLeafUbTry(s4b, [r, sym("r5f")]) : s4b);
  const s6 = xaBeLeafUbDce(s5, r, 128n);
  const s7 = xaBeLeafUbTryDps(s6, r, xaBeLeafUbDeadParams(nth(0n, s6), tail(((nth(0n, s6)).get("order") ?? null)), null));
  const s8 = ((al_truthy(hasSa) && al_truthy(nth(2n, s7))) ? s7 : xaBeLeafUbBailStep(s7, r));
  if ((((r === 1n) || al_truthy(nth(2n, s8))) &&
    pairp(xaBeLeafRwPendingF64(nth(0n, s8), ((nth(0n, s8)).get("params") ?? null))))) {
    return xaBeLeafUbTry(s8, [r, sym("r11f")]);
  } else {
    return s8;
  }
}

/** Candidate jump blocks whose target has incoming pred-count == 1 (bottom-up over block order). */
export function xaBeLeafUbMergeCands(ref: unknown): unknown {
  return xaBeLeafUbMcLoop(ref, (ref.get("order") ?? null), xaBeLeafRwPredCounts(ref), null);
}

export function xaBeLeafUbMcLoop(ref: unknown, ns: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const ta = (
      ((!al_truthy(xaBeLeafRwColdP(b))) && al_equal(xaBeLeafRwTop(b), "jump"))
        ? xaAirTermArgs(xaBeLeafRbTerm(b))
        : null
    );
    const tgt = (
      (pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref")))
        ? nth(1n, head(ta))
        : null
    );
    const hit = (
      al_truthy(tgt)
        ? (
          al_bool((!(al_equal(tgt, bn)))) &&
          (
            al_bool((!(al_equal(tgt, head((ref.get("order") ?? null)))))) &&
            (al_bool(pc.has(tgt)) && al_bool(((pc.get(tgt) ?? null) === 1n)))
          )
        )
        : null
    );
    return xaBeLeafUbMcLoop(ref, tail(ns), pc, (al_truthy(hit) ? cons(bn, acc) : acc));
  }
}

/** Collapse single-predecessor straight-line jump chains to a fixpoint (only runs when block count > 96). */
export function xaBeLeafUbMerge(s: unknown, rnd: unknown, fuel: unknown): unknown {
  const cs = ((nth(3n, s) <= 0n) ? null : xaBeLeafUbMergeCands(nth(0n, s)));
  const s1 = (
    (cs === null)
      ? [nth(0n, s), nth(1n, s), null, nth(3n, s)]
      : xaBeLeafUbTryEach([nth(0n, s), nth(1n, s), null, nth(3n, s)], rnd, sym("r10m"), cs)
  );
  if (((!(al_truthy(nth(2n, s1)))) || (fuel <= 1n) || (nth(3n, s1) <= 0n))) {
    return [nth(0n, s1), nth(1n, s1), al_or(nth(2n, s), () => nth(2n, s1)), nth(3n, s1)];
  } else {
    return xaBeLeafUbMerge([nth(0n, s1), nth(1n, s1), true, nth(3n, s1)], rnd, al_wrap((fuel - 1n)));
  }
}

/** Count `(trap "leaf_bail")` blocks in ref (used for the >= 96 batch-end cutoff heuristic). */
export function xaBeLeafUbCountBails(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else if (al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(ns)))))) {
    return xaBeLeafUbCountBails(ref, tail(ns), al_wrap((acc + 1n)));
  } else {
    return xaBeLeafUbCountBails(ref, tail(ns), acc);
  }
}

/** O(N) estimate of post-R10m block count: total blocks minus non-cold non-entry non-trap single-pred jump targets. */
export function xaBeLeafUbIrredCount(ref: unknown): unknown {
  const ns = (ref.get("order") ?? null);
  return xaBeLeafUbIcLoop(ref, ns, head(ns), xaBeLeafRwPredCounts(ref), xaListLen(ns));
}

export function xaBeLeafUbIcLoop(ref: unknown, ns: unknown, entry: unknown, pc: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const ta = (
      ((!al_truthy(xaBeLeafRwColdP(b))) && al_equal(xaBeLeafRwTop(b), "jump"))
        ? xaAirTermArgs(xaBeLeafRbTerm(b))
        : null
    );
    const tgt = (
      (pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref")))
        ? nth(1n, head(ta))
        : null
    );
    const tb = (
      (al_truthy(tgt) &&
        (!(al_equal(tgt, bn))) &&
        (!(al_equal(tgt, entry))) &&
        pc.has(tgt) &&
        ((pc.get(tgt) ?? null) === 1n))
        ? xaBeLeafRwBlk(ref, tgt)
        : null
    );
    const mOk = (
      al_truthy(tb)
        ? (
          al_bool((!al_truthy(xaBeLeafRwColdP(tb)))) &&
          al_bool((!(al_equal(xaBeLeafRwTop(tb), "trap"))))
        )
        : null
    );
    return xaBeLeafUbIcLoop(ref, tail(ns), entry, pc, (al_truthy(mOk) ? al_wrap((acc - 1n)) : acc));
  }
}

/**
 * Iterate Step 3e rounds until fixpoint, round cap `cap`, applier-attempt budget exhaustion, >= 96 `leaf_bail`
 * batch-end cutoff heuristic (not a proof of permanence since later CFG pruning can remove a bailout), or
 * non-convergence (`r >= 3`, post-merge estimate > `max-blks`, and < 25% reduction of excess above `max-blks`).
 * Collapses straight-line jump chains via R10m after round 1 when block count > 96. The `1024 + 12 * (blks + insts)`
 * cap bounds applier attempts, not total work per attempt (R1 and R8 still prune via a CFG walk per successful step).
 */
export function xaBeLeafUbRounds(s: unknown, r: unknown, cap: unknown, prevIr: unknown): unknown {
  const s1 = xaBeLeafUbRound(s, r);
  const s2 = (
    ((r <= 8n) &&
      al_truthy(nth(2n, s1)) &&
      (nth(3n, s1) > 0n) &&
      (xaListLen(((nth(0n, s1)).get("order") ?? null)) > 96n))
      ? xaBeLeafUbMerge(s1, r, 16n)
      : s1
  );
  const ref2 = nth(0n, s2);
  const curIr = xaBeLeafUbIrredCount(ref2);
  const maxb = xaBeLeafUbMaxBlks();
  const overBail = al_bool((xaBeLeafUbCountBails(ref2, (ref2.get("order") ?? null), 0n) >= 96n));
  const stalled = (
    al_bool((r >= 3n)) &&
    (
      al_bool((curIr > maxb)) &&
      al_bool((al_wrap((4n * al_wrap((prevIr - curIr)))) < al_wrap((prevIr - maxb))))
    )
  );
  if ((al_truthy(overBail) || al_truthy(stalled))) {
    return cons([ref2, nth(1n, s2), nth(2n, s2), 0n], r);
  } else if (((!(al_truthy(nth(2n, s2)))) || (r >= cap) || (nth(3n, s2) <= 0n))) {
    return cons(s2, r);
  } else {
    return xaBeLeafUbRounds(s2, al_wrap((r + 1n)), cap, curIr);
  }
}

/**
 * Step 3d tail and Step 3e division work in the final round f: per-`ret` conversions, the uniform return type, raw-bool
 * select fusion (R15, on its own attempt counter), the untagging passes (R11p, R16, R12, R13, and the loop-raw R14 / R12g
 * variant), guarded W2 injection (`R9g`) for un-witnessed divisions at `touched == false`, `u32` stripping /
 * witnessed `nz`, and dead-code removal.
 */
export function xaBeLeafUbFinish(s: unknown, f: unknown, usedNc: unknown): unknown {
  const sm = (
    ((nth(3n, s) > 0n) && (xaListLen(((nth(0n, s)).get("order") ?? null)) > xaBeLeafUbMaxBlks()))
      ? xaBeLeafUbMerge(s, f, 16n)
      : s
  );
  const s0 = xaBeLeafUbWarm([xaBeLeafRwDirty(mapPut(nth(0n, sm), "round", f)), nth(1n, sm), null, nth(3n, sm)]);
  const s0r = [xaBeLeafRwR6Seed(nth(0n, s0)), nth(1n, s0), nth(2n, s0), nth(3n, s0)];
  const s1 = xaBeLeafUbTryEachCapped(s0r, f, sym("r6"), xaBeLeafUbBlksByTop(nth(0n, s0r), ((nth(0n, s0r)).get("order") ?? null), "ret"));
  const s2r = xaBeLeafUbTry(s1, [f, sym("r6final")]);
  const s2 = xaBeLeafUbR15Pass(s2r, f);
  if (al_truthy(((nth(0n, s2)).get("no-untag") ?? null))) {
    return xaBeLeafUbFinishTail(s2, f);
  } else if (al_truthy(((nth(0n, s2)).get("no-loopraw") ?? null))) {
    return xaBeLeafUbFinishPick(s2, xaBeLeafUbUntag(s2, f, null), f, usedNc);
  } else {
    return xaBeLeafUbFinishLoopraw(s2, f, usedNc);
  }
}

/**
 * Final-round completion with the two untagging variants: the base variant (R11p, R16, R12, R13) completed through
 * `xa-be-leaf-ub-finish-pick`, and the loop-raw variant (R11p, R14 raw loop carriers, R12g generalized distribution,
 * R13), carried past R14 only when R14 applied and completed only when its live cost could still win. The loop-raw
 * completion is kept only when it passes every completion check with no more bailout blocks and a loop-weighted
 * instruction cost (`xa-be-leaf-ub-cost`) lower by at least one loop instruction (16); otherwise the base result
 * stands, so code the new rules cannot clearly improve is unchanged. A kept loop-raw state carries the base state rb as
 * a fifth element, the base-variant result the drivers compare it against at machine level.
 */
export function xaBeLeafUbFinishLoopraw(s2: unknown, f: unknown, usedNc: unknown): unknown {
  const s1p = xaBeLeafUbUntagR11p(s2, f);
  if (al_truthy(xaBeLeafUbUntagIdleP(s2, s1p))) {
    return xaBeLeafUbFinishTail(s2, f);
  } else {
    return xaBeLeafUbFinishVariants(s2, s1p, f, usedNc);
  }
}

/**
 * R15 over every select of s2 on its own attempt counter (one attempt per select), so it never spends the global search
 * budget; the result carries s2's remaining budget unchanged.
 */
export function xaBeLeafUbR15Pass(s2: unknown, f: unknown): unknown {
  const cs = xaBeLeafUbInstsWhere(nth(0n, s2), ((nth(0n, s2)).get("order") ?? null), ["l.select"], null, null);
  const r = (
    (cs === null)
      ? s2
      : xaBeLeafUbTryEach([nth(0n, s2), nth(1n, s2), nth(2n, s2), xaListLen(cs)], f, sym("r15"), cs)
  );
  return [nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, s2)];
}

/**
 * True when no untagging pass can fire on s2 (R11p applied nothing in s1p, and there are no R16, R12, R13 or R14
 * candidates), so both variants would complete exactly as the tail on s2 (a search-side shortcut; the replay replays
 * the recorded steps).
 */
export function xaBeLeafUbUntagIdleP(s2: unknown, s1p: unknown): unknown {
  const ref = nth(0n, s1p);
  return (
    al_eq(nth(1n, s1p), nth(1n, s2)) &&
    (
      al_bool((xaBeLeafUbR16Cands(ref) === null)) &&
      (
        al_bool((xaBeLeafUbR12Cands(ref, (ref.get("order") ?? null), null, null) === null)) &&
        (
          al_bool((xaBeLeafUbIv8Cands(ref, tail((ref.get("order") ?? null)), null) === null)) &&
          (
            al_bool((!al_truthy(xaBeLeafUbBackEdgeP(ref)))) ||
            al_bool((xaBeLeafUbR14Cands(ref, tail((ref.get("order") ?? null)), null) === null))
          )
        )
      )
    )
  );
}

/** True when some block reference targets a block at or before its source in block order (every CFG cycle has one). */
export function xaBeLeafUbBackEdgeP(ref: unknown): unknown {
  return xaBeLeafUbBackEdgeNs(ref, (ref.get("order") ?? null), xaBeLeafUbPosMap((ref.get("order") ?? null), 0n, new Map()));
}

export function xaBeLeafUbPosMap(ns: unknown, k: unknown, m: unknown): unknown {
  if ((ns === null)) {
    return m;
  } else {
    return xaBeLeafUbPosMap(tail(ns), al_wrap((k + 1n)), mapPut(m, head(ns), k));
  }
}

export function xaBeLeafUbBackEdgeNs(ref: unknown, ns: unknown, pos: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbBackRs(xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(ns)))), (pos.get(head(ns)) ?? null), pos))) {
    return true;
  } else {
    return xaBeLeafUbBackEdgeNs(ref, tail(ns), pos);
  }
}

export function xaBeLeafUbBackRs(rs: unknown, k: unknown, pos: unknown): unknown {
  if ((rs === null)) {
    return null;
  } else if ((pos.has(nth(1n, head(rs))) && ((pos.get(nth(1n, head(rs))) ?? null) <= k))) {
    return true;
  } else {
    return xaBeLeafUbBackRs(tail(rs), k, pos);
  }
}

/** Both untagging variants after the shared R11p state s1p (see `xa-be-leaf-ub-finish-loopraw`). */
export function xaBeLeafUbFinishVariants(s2: unknown, s1p: unknown, f: unknown, usedNc: unknown): unknown {
  const rb = xaBeLeafUbFinishPick(s2, xaBeLeafUbUntagRest(s1p, s2, f, null), f, usedNc);
  const sa = xaBeLeafUbUntagRest(s1p, s2, f, true);
  if (((!(al_truthy(xaBeLeafUbRuleInP(nth(1n, sa), sym("r14"))))) ||
    (al_wrap((xaBeLeafUbLiveCost(nth(0n, sa)) + 16n)) > xaBeLeafUbCost(nth(0n, rb))))) {
    return rb;
  } else {
    const ra = xaBeLeafUbFinishTail(sa, f);
    if ((al_truthy(xaBeLeafUbFinishOkP(ra, usedNc)) &&
      (xaBeLeafUbCountBails(nth(0n, ra), ((nth(0n, ra)).get("order") ?? null), 0n) <= xaBeLeafUbCountBails(nth(0n, rb), ((nth(0n, rb)).get("order") ?? null), 0n)) &&
      (al_wrap((xaBeLeafUbCost(nth(0n, ra)) + 16n)) <= xaBeLeafUbCost(nth(0n, rb))))) {
      return [nth(0n, ra), nth(1n, ra), nth(2n, ra), nth(3n, ra), rb];
    } else {
      return rb;
    }
  }
}

/**
 * Loop-weighted static instruction cost of ref: every code-emitting instruction counts 1, or 16 inside a block on a
 * CFG cycle (the dynamic count a loop-carried rewrite saves dominates the entry and exit code it adds).
 */
export function xaBeLeafUbCost(ref: unknown): unknown {
  return xaBeLeafUbCostNs(ref, (ref.get("order") ?? null), 0n);
}

export function xaBeLeafUbCostNs(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    const k = xaBeLeafUbRealInsts(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), 0n);
    return xaBeLeafUbCostNs(ref, tail(ns), al_wrap((acc + (al_truthy(xaBeLeafUbCyclicP(ref, head(ns))) ? al_wrap((16n * k)) : k))));
  }
}

/**
 * Loop-weighted cost of the instructions of ref whose results are read (or that have no result), an estimate of the
 * cost after dead-code removal used to skip completing a loop-raw variant that cannot win.
 */
export function xaBeLeafUbLiveCost(ref: unknown): unknown {
  return xaBeLeafUbLiveCostNs(ref, (ref.get("order") ?? null), 0n);
}

export function xaBeLeafUbLiveCostNs(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    const k = xaBeLeafUbLiveInsts(ref, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), 0n);
    return xaBeLeafUbLiveCostNs(ref, tail(ns), al_wrap((acc + (al_truthy(xaBeLeafUbCyclicP(ref, head(ns))) ? al_wrap((16n * k)) : k))));
  }
}

export function xaBeLeafUbLiveInsts(ref: unknown, is: unknown, n: unknown): unknown {
  if ((is === null)) {
    return n;
  } else if ((al_truthy((() => {
      const o = xaBeLeafRwOp(head(is));
      return (
        al_equal(o, "l.val.bits") ||
        (al_equal(o, "l.fix.word") || (al_equal(o, "l.i64.to.ptr") || al_equal(o, "h.const")))
      );
    })()) ||
    (al_truthy(xaBeLeafRwD0(head(is))) &&
      al_truthy(xaBeLeafRwPureP(head(is))) &&
      (xaBeLeafRwNuses(ref, xaBeLeafRwD0(head(is))) === 0n)))) {
    return xaBeLeafUbLiveInsts(ref, tail(is), n);
  } else {
    return xaBeLeafUbLiveInsts(ref, tail(is), al_wrap((n + 1n)));
  }
}

/**
 * Number of instructions of is that emit machine code (`l.val.bits`, `l.fix.word`, `l.i64.to.ptr` and `h.const` are
 * representation views or folded immediates and cost nothing).
 */
export function xaBeLeafUbRealInsts(is: unknown, n: unknown): unknown {
  if ((is === null)) {
    return n;
  } else if (al_truthy((() => {
    const o = xaBeLeafRwOp(head(is));
    return (
      al_equal(o, "l.val.bits") ||
      (al_equal(o, "l.fix.word") || (al_equal(o, "l.i64.to.ptr") || al_equal(o, "h.const")))
    );
  })())) {
    return xaBeLeafUbRealInsts(tail(is), n);
  } else {
    return xaBeLeafUbRealInsts(tail(is), al_wrap((n + 1n)));
  }
}

/** True when block bn reaches itself through CFG successors (a visited-set walk). */
export function xaBeLeafUbCyclicP(ref: unknown, bn: unknown): unknown {
  return xaBeLeafUbReachP(ref, bn, xaBeLeafUbSuccs(ref, bn), new Map());
}

export function xaBeLeafUbReachP(ref: unknown, target: unknown, work: unknown, seen: unknown): unknown {
  if ((work === null)) {
    return null;
  } else if (al_equal(head(work), target)) {
    return true;
  } else if (seen.has(head(work))) {
    return xaBeLeafUbReachP(ref, target, tail(work), seen);
  } else {
    return xaBeLeafUbReachP(ref, target, xaAppendFast(xaBeLeafUbSuccs(ref, head(work)), tail(work)), mapPut(seen, head(work), true));
  }
}

export function xaBeLeafUbSuccs(ref: unknown, bn: unknown): unknown {
  return xaBeLeafUbSuccNames(xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, bn))), null);
}

export function xaBeLeafUbSuccNames(rs: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return acc;
  } else {
    return xaBeLeafUbSuccNames(tail(rs), cons(nth(1n, head(rs)), acc));
  }
}

/**
 * Completion of the final round from the pre-untag state s2 and its untagged successor s2u: the tail on s2u when no
 * untagging step applied or its result passes every completion check, else the tail on s2 (the result without
 * untagging, so untagging never turns a qualifying clone into a decline). When the untagged result is Tier 2 through
 * an R9g bailout, the result without untagging wins if it has no bailout at all (a strictly better tier).
 */
export function xaBeLeafUbFinishPick(s2: unknown, s2u: unknown, f: unknown, usedNc: unknown): unknown {
  const r = xaBeLeafUbFinishTail(s2u, f);
  if (al_eq(nth(1n, s2u), nth(1n, s2))) {
    return r;
  } else if ((!(al_truthy(xaBeLeafUbFinishOkP(r, usedNc))))) {
    return xaBeLeafUbFinishTail(s2, f);
  } else if (al_truthy(xaBeLeafUbR9gBailP(r))) {
    return xaBeLeafUbFinishBetter(s2, r, f, usedNc);
  } else {
    return r;
  }
}

/**
 * True when finished state r holds a `(trap "leaf_bail")` block and its script an R9g step (untagging may have cost a
 * division witness, so the clone without untagging can be Tier 1 where r is Tier 2).
 */
export function xaBeLeafUbR9gBailP(r: unknown): unknown {
  return (
    al_truthy(xaBeLeafUbRuleInP(nth(1n, r), sym("r9g")))
      ? al_bool((xaBeLeafUbCountBails(nth(0n, r), ((nth(0n, r)).get("order") ?? null), 0n) > 0n))
      : null
  );
}

/**
 * The completion without untagging when it passes every check with no bailout block (a strictly better tier than the
 * untagged r), else r.
 */
export function xaBeLeafUbFinishBetter(s2: unknown, r: unknown, f: unknown, usedNc: unknown): unknown {
  const r0 = xaBeLeafUbFinishTail(s2, f);
  if ((al_truthy(xaBeLeafUbFinishOkP(r0, usedNc)) &&
    (xaBeLeafUbCountBails(nth(0n, r0), ((nth(0n, r0)).get("order") ?? null), 0n) === 0n))) {
    return r0;
  } else {
    return r;
  }
}

/**
 * Final-round tail after the untagging passes: guarded W2 injection (`R9g`) and witnessed `nz` / `u32` stripping
 * (`R9`) on the final untagged IR, then dead-code and dead-parameter removal (and dead code once more when a pruned
 * parameter leaves its edge arguments dead).
 */
export function xaBeLeafUbFinishTail(s2: unknown, f: unknown): unknown {
  const s2g = xaBeLeafUbTryEach(xaBeLeafUbWarm(s2), f, sym("r9g"), xaBeLeafUbInstsWhere(nth(0n, s2), ((nth(0n, s2)).get("order") ?? null), ["l.sdiv", "l.srem", "l.udiv", "l.urem"], null, null));
  const s2w = xaBeLeafUbWarm(s2g);
  const s3 = xaBeLeafUbTryEach(s2w, f, sym("r9"), xaBeLeafUbInstsWhere(nth(0n, s2w), ((nth(0n, s2w)).get("order") ?? null), ["l.sdiv", "l.srem", "l.udiv", "l.urem"], null, null));
  const s4 = xaBeLeafUbDce(s3, f, 128n);
  const s5 = xaBeLeafUbTryDps(s4, f, xaBeLeafUbDeadParams(nth(0n, s4), tail(((nth(0n, s4)).get("order") ?? null)), null));
  if (al_eq(nth(1n, s5), nth(1n, s4))) {
    return s5;
  } else {
    return xaBeLeafUbDce(s5, f, 128n);
  }
}

/**
 * True when finished search state s passes the completion checks of `xa-be-leaf-ub-search-data` (budget left, block
 * cap, R8nc profitability when used-nc, re-derived final obligations, clone size cap).
 */
export function xaBeLeafUbFinishOkP(s: unknown, usedNc: unknown): unknown {
  const ref = nth(0n, s);
  return (
    (nth(3n, s) > 0n)
      ? (
        (xaListLen((ref.get("order") ?? null)) <= xaBeLeafUbMaxBlks())
          ? (
            al_truthy(((!al_truthy(usedNc)) ? true : xaBeLeafUbR8ncProfitableP(ref)))
              ? (al_truthy(xaBeLeafUbFinalOkP(ref)) ? xaBeLeafUbSizeOkP(xaBeLeafUbMkUnpriv(ref)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Untagging passes of the final round f, after R6final and before R9g/R9 so division witnesses are computed on the
 * untagged IR: R11p raw `c-ptr` carriers, R16 return words, R12 shift-pair cancellation to a fixpoint, R13 scaled
 * induction-variable descale. They draw on their own attempt counter (the global budget is restored afterwards), and
 * `xa-be-leaf-ub-finish` falls back to the tail without them when the untagged completion fails any check, so they
 * never turn a qualifying clone into a decline.
 */
export function xaBeLeafUbUntag(s: unknown, f: unknown, g: unknown): unknown {
  return xaBeLeafUbUntagRest(xaBeLeafUbUntagR11p(s, f), s, f, g);
}

/** The R11p transactions of the untagging passes (shared by both variants of `xa-be-leaf-ub-finish-loopraw`). */
export function xaBeLeafUbUntagR11p(s: unknown, f: unknown): unknown {
  return xaBeLeafUbTryEach(s, f, sym("r11p"), xaBeLeafUbPtrParams(nth(0n, s), ((nth(0n, s)).get("params") ?? null), null));
}

/**
 * The untagging passes after R11p (state s1p) on the pre-untag state s. The loop-raw variant (g) stops right after
 * R14 when R14 applied nothing: its caller then discards it.
 * R16 candidates: `i64` words of a structurally `Z` fix.word, in block order.
 */
export function xaBeLeafUbR16Cands(ref: unknown): unknown {
  return xaBeLeafUbR16Keep(ref, xaBeLeafUbInstsWhere(ref, (ref.get("order") ?? null), ["l.val.bits"], "i64", null), null);
}

export function xaBeLeafUbR16Keep(ref: unknown, ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbR16Keep(ref, tail(ws), (al_truthy(xaBeLeafRwR16X(ref, head(ws))) ? cons(head(ws), acc) : acc));
  }
}

export function xaBeLeafUbUntagRest(s1p: unknown, s: unknown, f: unknown, g: unknown): unknown {
  const c14 = (
    (al_truthy(g) && al_truthy(xaBeLeafUbBackEdgeP(nth(0n, s1p))))
      ? xaBeLeafUbR14Cands(nth(0n, s1p), tail(((nth(0n, s1p)).get("order") ?? null)), null)
      : null
  );
  const s1 = ((c14 === null) ? s1p : xaBeLeafUbTryEach(s1p, f, sym("r14"), c14));
  if ((al_truthy(g) && (!(al_truthy(xaBeLeafUbRuleInP(nth(1n, s1), sym("r14"))))))) {
    return [nth(0n, s1), nth(1n, s1), nth(2n, s1), nth(3n, s)];
  } else {
    const s16 = xaBeLeafUbTryEach(s1, f, sym("r16"), xaBeLeafUbR16Cands(nth(0n, s1)));
    const s2 = xaBeLeafUbR12Fix(s16, f, (al_truthy(g) ? 8n : 4n), g);
    const c13 = xaBeLeafUbIv8Cands(nth(0n, s2), tail(((nth(0n, s2)).get("order") ?? null)), null);
    const s3 = ((c13 === null) ? s2 : xaBeLeafUbTryEachW(s2, f, sym("r13"), c13));
    return [nth(0n, s3), nth(1n, s3), nth(2n, s3), nth(3n, s)];
  }
}

/**
 * `xa-be-leaf-ub-try-each` that warms the cached analysis before every attempt (a no-op unless the previous success
 * dirtied it), so a failed attempt never discards a freshly computed analysis and the next one recomputes it. The
 * analysis is computed on the same program state the validator's replay computes it on (failed attempts change
 * nothing), so search and replay decide identically.
 */
export function xaBeLeafUbTryEachW(s: unknown, rnd: unknown, rule: unknown, xs: unknown): unknown {
  if (((xs === null) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    return xaBeLeafUbTryEachW(xaBeLeafUbTry(xaBeLeafUbWarm(s), [rnd, rule, head(xs)]), rnd, rule, tail(xs));
  }
}

/** `val` parameters of non-entry blocks (R14 seeds), block order. */
export function xaBeLeafUbR14Cands(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbR14Cands(ref, tail(ns), xaBeLeafUbR14Ps(xaBeLeafRbParams(xaBeLeafRwBlk(ref, head(ns))), acc));
  }
}

export function xaBeLeafUbR14Ps(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if (al_equal(al_str(xaAirVParamType(head(ps))), "val")) {
    return xaBeLeafUbR14Ps(tail(ps), cons(head(head(ps)), acc));
  } else {
    return xaBeLeafUbR14Ps(tail(ps), acc);
  }
}

/** Function parameters still carrying `tagged-56-ptr` (R11p candidates), in parameter order. */
export function xaBeLeafUbPtrParams(ref: unknown, ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_equal(((ref.get("tags") ?? null).get(head(head(ps))) ?? null), "tagged-56-ptr")) {
    return xaBeLeafUbPtrParams(ref, tail(ps), cons(head(head(ps)), acc));
  } else {
    return xaBeLeafUbPtrParams(ref, tail(ps), acc);
  }
}

/** `i64` parameters of non-entry blocks read by some `(l.sar p (i 3))` (R13 seeds), block order. */
export function xaBeLeafUbIv8Cands(ref: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbIv8Cands(ref, tail(ns), xaBeLeafUbIv8Ps(ref, xaBeLeafRbParams(xaBeLeafRwBlk(ref, head(ns))), acc));
  }
}

export function xaBeLeafUbIv8Ps(ref: unknown, ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if ((al_equal(al_str(xaAirVParamType(head(ps))), "i64") &&
    al_truthy(xaBeLeafUbSar3SiteP(xaBeLeafRwSites(ref, head(head(ps))), head(head(ps)))))) {
    return xaBeLeafUbIv8Ps(ref, tail(ps), cons(head(head(ps)), acc));
  } else {
    return xaBeLeafUbIv8Ps(ref, tail(ps), acc);
  }
}

export function xaBeLeafUbSar3SiteP(ss: unknown, n: unknown): unknown {
  if ((ss === null)) {
    return null;
  } else if ((al_eq(nth(1n, head(ss)), sym("inst")) &&
    al_equal(xaBeLeafRwOp(nth(2n, head(ss))), "l.sar") &&
    al_truthy(xaBeLeafRwVarP(xaBeLeafRwArg(nth(2n, head(ss)), 0n), n)) &&
    al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(nth(2n, head(ss)), 1n), 3n)))) {
    return true;
  } else {
    return xaBeLeafUbSar3SiteP(tail(ss), n);
  }
}

/** True when some operand of os is an `l.sar` or `l.shr` result (an R12 mask-arm candidate). */
export function xaBeLeafUbR12ShrReadP(ref: unknown, os: unknown): unknown {
  if ((os === null)) {
    return null;
  } else if (al_truthy((() => {
    const y = xaBeLeafRwVname(head(os));
    return (
      al_truthy(y)
        ? al_or(xaBeLeafRwDop(ref, y, "l.sar"), () => xaBeLeafRwDop(ref, y, "l.shr"))
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeLeafUbR12ShrReadP(ref, tail(os));
  }
}

/**
 * R12 passes to a fixpoint (at most fuel passes), each over the candidates of the current ref; an R12g pass starts with
 * an explicit `R12w` analysis refresh when a prior `R12g` step has not yet been refreshed (a script step, so the replay
 * refreshes at the same point), because R12g's distributions keep the cached analysis within a pass, and a g fixpoint
 * that ends with an R12g step after its last `R12w` (stopped by fuel or budget, or by a pass with no candidates) closes
 * with one more `R12w`, budget or not, so the later rules never read an analysis older than the last R12g step.
 */
export function xaBeLeafUbR12Fix(s: unknown, rnd: unknown, fuel: unknown, g: unknown): unknown {
  const cs = (
    (nth(3n, s) <= 0n)
      ? null
      : xaBeLeafUbR12Cands(nth(0n, s), ((nth(0n, s)).get("order") ?? null), null, g)
  );
  const s0 = (
    (al_truthy(g) && al_truthy(cs) && al_truthy(xaBeLeafUbR12wPendingP(nth(1n, s))))
      ? xaBeLeafUbTry([nth(0n, s), nth(1n, s), null, nth(3n, s)], [rnd, sym("r12w")])
      : [nth(0n, s), nth(1n, s), null, nth(3n, s)]
  );
  const s1 = (
    (cs === null)
      ? s0
      : xaBeLeafUbTryEachW([nth(0n, s0), nth(1n, s0), null, nth(3n, s0)], rnd, (al_truthy(g) ? sym("r12g") : sym("r12")), cs)
  );
  if (((!(al_truthy(nth(2n, s1)))) || (fuel <= 1n) || (nth(3n, s1) <= 0n))) {
    const s2 = (
      (al_truthy(g) && al_truthy(xaBeLeafUbR12wPendingP(nth(1n, s1))))
        ? xaBeLeafUbR12wClose(s1, rnd)
        : s1
    );
    return [nth(0n, s2), nth(1n, s2), al_or(nth(2n, s), () => nth(2n, s1)), nth(3n, s2)];
  } else {
    return xaBeLeafUbR12Fix([nth(0n, s1), nth(1n, s1), true, nth(3n, s1)], rnd, al_wrap((fuel - 1n)), g);
  }
}

/** True when script sc (newest step first) has an R12g step after its last R12w step: the cached analysis predates it. */
export function xaBeLeafUbR12wPendingP(sc: unknown): unknown {
  if ((sc === null)) {
    return null;
  } else if (al_eq(nth(1n, head(sc)), sym("r12w"))) {
    return null;
  } else if (al_eq(nth(1n, head(sc)), sym("r12g"))) {
    return true;
  } else {
    return xaBeLeafUbR12wPendingP(tail(sc));
  }
}

/**
 * Close an R12g fixpoint with an `R12w` refresh step regardless of the remaining budget, through the shared step
 * dispatcher (R12w only marks the analysis dirty and cannot fail; the replay applies it at the same point).
 */
export function xaBeLeafUbR12wClose(s: unknown, rnd: unknown): unknown {
  const step = [rnd, sym("r12w")];
  return [xaBeLeafUbStep(nth(0n, s), step), cons(step, nth(1n, s)), nth(2n, s), nth(3n, s)];
}

/**
 * Destinations of `l.sar`/`l.shr`/`l.add`/`l.sub`/compare instructions reading a `(l.shl x (i a))` word and of `l.shl` instructions
 * reading a `(l.sar x (i a))` word, `a <= 3` (R12 candidates), block order.
 */
export function xaBeLeafUbR12Cands(ref: unknown, ns: unknown, acc: unknown, g: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbR12Cands(ref, tail(ns), xaBeLeafUbR12Is(ref, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))), acc, g), g);
  }
}

export function xaBeLeafUbR12Is(ref: unknown, is: unknown, acc: unknown, g: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else if (al_truthy((() => {
    const op = xaBeLeafRwOp(head(is));
    return (
      al_truthy(xaBeLeafRwD0(head(is)))
        ? al_or(
          (
            al_truthy((
              al_equal(op, "l.sar")
                ? true
                : (
                  al_equal(op, "l.shr")
                    ? true
                    : (
                      al_equal(op, "l.add")
                        ? true
                        : (
                          al_equal(op, "l.sub")
                            ? true
                            : al_or(
                              xaBeLeafIvCmpOpP(op),
                              () => (
                                al_truthy(g)
                                  ? (al_equal(op, "l.and") || (al_equal(op, "l.or") || al_equal(op, "l.xor")))
                                  : null
                              )
                            )
                        )
                    )
                )
            ))
              ? xaBeLeafUbR12ReadsP(ref, xaAirInstArgs(head(is)))
              : null
          ),
          () => al_or(
            (
              al_truthy(g)
                ? (al_equal(op, "l.and") ? xaBeLeafUbR12ShrReadP(ref, xaAirInstArgs(head(is))) : null)
                : null
            ),
            () => (
              al_equal(op, "l.shl")
                ? xaBeLeafRwSarSrc(ref, xaBeLeafRwVname(xaBeLeafRwArg(head(is), 0n)))
                : null
            )
          )
        )
        : null
    );
  })())) {
    return xaBeLeafUbR12Is(ref, tail(is), cons(xaBeLeafRwD0(head(is)), acc), g);
  } else {
    return xaBeLeafUbR12Is(ref, tail(is), acc, g);
  }
}

export function xaBeLeafUbR12ReadsP(ref: unknown, os: unknown): unknown {
  if ((os === null)) {
    return null;
  } else if (al_truthy(xaBeLeafRwShlSrc(ref, xaBeLeafRwVname(head(os))))) {
    return true;
  } else {
    return xaBeLeafUbR12ReadsP(ref, tail(os));
  }
}

/**
 * Audited AIR-L allowlist of unified leaf clones (Section 3.3): pure scalar ops, scalar FP, `ffi`-capable foreign
 * memory ops, carry/overflow, and division (destination `i64`). Every other opcode fails closed.
 */
export function xaBeLeafUbOpOkP(op: unknown): unknown {
  return al_or(
    xaBeX64LeafAirOpOkP(op),
    () => xaSetHas(
      op,
      " l.fadd l.fsub l.fmul l.fdiv l.fsqrt l.ffloor l.fceil l.ftrunc l.fmin l.fmax l.fcmp l.cvt.f64.i64 l.bitcast l.i64.to.ptr l.alloca l.load l.loadx l.store l.storex l.memcpy l.cvt.f64.f32 l.cvt.f32.f64 l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.sdiv l.srem l.udiv l.urem "
    )
  );
}

/**
 * True when `l.load`/`l.store`/`l.loadx`/`l.storex` instruction `i` in block `bn` accesses an `l.alloca (i N)` base
 * strictly within `[0, N)` as proven by analysis `an` (so stack scratch can never overwrite frame/caller memory).
 */
export function xaBeLeafUbAllocaMemOkP(ref: unknown, an: unknown, bn: unknown, i: unknown): unknown {
  const op = xaBeLeafRwOp(i);
  const as = xaAirInstArgs(i);
  const ty = (
    (pairp(as) && pairp(head(as)) && al_eq(head(head(as)), sym("imm-type")))
      ? al_str(nth(1n, head(as)))
      : ""
  );
  const sz = (al_equal(ty, "i8") ? 1n : (al_equal(ty, "i16") ? 2n : ((al_equal(ty, "i32") || al_equal(ty, "f32")) ? 4n : ((al_equal(ty, "i64") || al_equal(ty, "f64")) ? 8n : 0n))));
  const ai = (
    ((sz > 0n) && pairp(tail(as)))
      ? xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(1n, as)), "l.alloca")
      : null
  );
  const a0 = (al_truthy(ai) ? xaBeLeafRwArg(ai, 0n) : null);
  const asz = (
    (pairp(a0) &&
      al_eq(head(a0), sym("imm-i")) &&
      numberp(nth(1n, a0)) &&
      (!(f64p(nth(1n, a0)))) &&
      (nth(1n, a0) >= 1n) &&
      (nth(1n, a0) <= 2048n))
      ? nth(1n, a0)
      : null
  );
  if ((asz === null)) {
    return null;
  } else if ((al_equal(op, "l.load") || al_equal(op, "l.store"))) {
    return (
      pairp(nth(2n, as)) &&
      (
        al_eq(head(nth(2n, as)), sym("imm-i")) &&
        (
          numberp(nth(1n, nth(2n, as))) &&
          (
            al_bool((!(f64p(nth(1n, nth(2n, as)))))) &&
            (al_bool((nth(1n, nth(2n, as)) >= 0n)) && al_bool(((nth(1n, nth(2n, as)) + sz) <= asz)))
          )
        )
      )
    );
  } else if (((al_equal(op, "l.loadx") || al_equal(op, "l.storex")) &&
    al_truthy(bn) &&
    (!(al_eq(an, sym("fail")))) &&
    pairp(nth(3n, as)) &&
    al_eq(head(nth(3n, as)), sym("imm-i")) &&
    numberp(nth(1n, nth(3n, as))) &&
    (!(f64p(nth(1n, nth(3n, as))))) &&
    pairp(nth(4n, as)) &&
    al_eq(head(nth(4n, as)), sym("imm-i")) &&
    numberp(nth(1n, nth(4n, as))) &&
    (!(f64p(nth(1n, nth(4n, as))))))) {
    const sc = nth(1n, nth(3n, as));
    const disp = nth(1n, nth(4n, as));
    const av = xaBeLeafRwAv(an, bn, nth(2n, as));
    return (
      al_bool((sc > 0n)) &&
      (
        al_bool((sc <= 8n)) &&
        (
          vecp(av) &&
          (
            al_bool((((sc * xaBeLeafIvLo(av)) + disp) >= 0n)) &&
            al_bool(((((sc * xaBeLeafIvHi(av)) + disp) + sz) <= asz))
          )
        )
      )
    );
  } else {
    return null;
  }
}

/** True when operand o names a `ptr-raw` value (produced by `l.i64.to.ptr`). */
export function xaBeLeafUbPtrP(ref: unknown, o: unknown): unknown {
  return al_bool((!(xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.i64.to.ptr") === null)));
}

/**
 * True when every site in `ss` is a proven in-bounds read-only load on immutable `.rodata` entry `re` via `(var nm)`.
 * Byte-buffer LUTs (`'str`, `'u8v`) admit `i8`/`i16`/`i32`/`i64` loads (`bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`,
 * `bytes-u64-at`), and all LUT kinds admit constant base offsets `disp >= base` (`C + idx`) proven strictly in `[0, n*eb)`.
 */
export function xaBeLeafUbRoSitesOkP(an: unknown, nm: unknown, re: unknown, ss: unknown): unknown {
  if ((ss === null)) {
    return true;
  } else {
    const s = head(ss);
    const instP = al_eq(nth(1n, s), sym("inst"));
    const bn = nth(0n, s);
    const i = nth(2n, s);
    const op = (al_truthy(instP) ? xaBeLeafRwOp(i) : "");
    const as = (al_truthy(instP) ? xaAirInstArgs(i) : null);
    const k = head(re);
    const n = nth(1n, re);
    const na = xaListLen(as);
    const ty = (
      (pairp(as) && pairp(head(as)) && al_eq(head(head(as)), sym("imm-type")))
        ? al_str(nth(1n, head(as)))
        : ""
    );
    const md = (al_eq(k, sym("str")) ? ["i8", 1n, 6n, 14n] : (al_eq(k, sym("vec")) ? ["val", 8n, 3n, 11n] : (al_eq(k, sym("u8v")) ? ["i8", 1n, 3n, 11n] : (al_eq(k, sym("i32v")) ? ["i32", 4n, 3n, 11n] : ["i64", 8n, 3n, 11n]))));
    const ety = nth(0n, md);
    const eb = nth(1n, md);
    const loOff = nth(2n, md);
    const base = nth(3n, md);
    const byteP = (al_eq(k, sym("str")) || al_eq(k, sym("u8v")));
    const aw = (al_equal(ty, ety) ? eb : (al_truthy(byteP) ? (al_equal(ty, "i16") ? 2n : (al_equal(ty, "i32") ? 4n : (al_equal(ty, "i64") ? 8n : 0n))) : 0n));
    const ok = ((al_equal(op, "l.load") &&
      (na === 3n) &&
      al_truthy(xaBeLeafRwVarP(nth(1n, as), nm)) &&
      pairp(nth(2n, as)) &&
      al_eq(head(nth(2n, as)), sym("imm-i")) &&
      numberp(nth(1n, nth(2n, as))) &&
      (!(f64p(nth(1n, nth(2n, as)))))) ? (() => {
      const off = nth(1n, nth(2n, as));
      return (
        (al_equal(ty, "i64") && (off === loOff))
          ? true
          : (
            (aw > 0n)
              ? (
                (off >= base)
                  ? (
                    (((off - base) + aw) <= (n * eb))
                      ? (al_truthy(byteP) ? byteP : al_bool((((off - base) & al_wrap((eb - 1n))) === 0n)))
                      : null
                  )
                  : null
              )
              : null
          )
      );
    })() : ((al_equal(op, "l.loadx") &&
      (na === 5n) &&
      al_truthy(xaBeLeafRwVarP(nth(1n, as), nm)) &&
      (aw > 0n) &&
      pairp(nth(3n, as)) &&
      al_eq(head(nth(3n, as)), sym("imm-i")) &&
      numberp(nth(1n, nth(3n, as))) &&
      (!(f64p(nth(1n, nth(3n, as))))) &&
      pairp(nth(4n, as)) &&
      al_eq(head(nth(4n, as)), sym("imm-i")) &&
      numberp(nth(1n, nth(4n, as))) &&
      (!(f64p(nth(1n, nth(4n, as)))))) ? (() => {
      const sc = nth(1n, nth(3n, as));
      const disp = nth(1n, nth(4n, as));
      const av = (al_eq(an, sym("fail")) ? null : xaBeLeafRwAv(an, bn, nth(2n, as)));
      return (
        vecp(av)
          ? (
            (disp >= base)
              ? (
                al_truthy(byteP)
                  ? (
                    (
                      al_bool((sc === 1n)) ||
                      (al_bool((sc === 2n)) || (al_bool((sc === 4n)) || al_bool((sc === 8n))))
                    ) &&
                    (
                      al_bool((((sc * xaBeLeafIvLo(av)) + (disp - base)) >= 0n)) &&
                      al_bool(((((sc * xaBeLeafIvHi(av)) + (disp - base)) + aw) <= n))
                    )
                  )
                  : (
                    ((disp - base) <= (n * eb))
                      ? (
                        (((disp - base) & al_wrap((eb - 1n))) === 0n)
                          ? (
                            ((sc === eb) &&
                              (((sc * xaBeLeafIvLo(av)) + (disp - base)) >= 0n) &&
                              ((((sc * xaBeLeafIvHi(av)) + (disp - base)) + eb) <= (n * eb)))
                              ? true
                              : (
                                (eb === 8n)
                                  ? (
                                    (sc === 1n)
                                      ? (
                                        al_truthy(xaBeLeafIvZ(av))
                                          ? (
                                            al_bool(((xaBeLeafIvLo(av) + (disp - base)) >= 0n)) &&
                                            al_bool((((xaBeLeafIvHi(av) + (disp - base)) + 8n) <= (n * 8n)))
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                          )
                          : null
                      )
                      : null
                  )
              )
              : null
          )
          : null
      );
    })() : null));
    return (al_truthy(ok) ? xaBeLeafUbRoSitesOkP(an, nm, re, tail(ss)) : null);
  }
}

/**
 * True when SSA name `nm` is an immutable `.rodata` LUT `val` (`val-ro`) whose EVERY use is a proven in-bounds
 * read-only load (never escapes to `ret`, stores, calls, or block-param edges).
 */
export function xaBeLeafUbRoValP(ref: unknown, an: unknown, nm: unknown): unknown {
  const ro = (ref.get("ro") ?? null);
  const i = ((mapp(ro) && (al_len(ro) > 0n) && al_truthy(nm)) ? xaBeLeafRwDop(ref, nm, "h.const") : null);
  const a0 = ((al_truthy(i) && al_equal(xaBeLeafRwDty(i), "val")) ? xaBeLeafRwArg(i, 0n) : null);
  const re = (
    (pairp(a0) && al_eq(head(a0), sym("imm-data")) && ro.has(al_str(nth(1n, a0))))
      ? (ro.get(al_str(nth(1n, a0))) ?? null)
      : null
  );
  return (
    al_truthy(re)
      ? (
        (!(al_eq(an, sym("fail"))))
          ? xaBeLeafUbRoSitesOkP(an, nm, re, xaBeLeafRwSites(ref, nm))
          : null
      )
      : null
  );
}

/**
 * Per-instruction obligation: allowlisted op; `h.const` an in-range fixnum `val` or non-escaping `val-ro` LUT;
 * foreign memory on `ptr-raw` bases (or read-only `val-ro` LUT bases); `l.memcpy` length `0 <= k <= 64`;
 * `l.i64.to.ptr` carrying `("cap" "ffi")`; no residual `"u32"` on a division; overflow/division destinations `i64`.
 */
export function xaBeLeafUbInstOkAnP(ref: unknown, an: unknown, bn: unknown, i: unknown): unknown {
  const op = xaBeLeafRwOp(i);
  const a0 = xaBeLeafRwArg(i, 0n);
  const as = xaAirInstArgs(i);
  return (
    al_truthy(xaBeLeafUbOpOkP(op))
      ? (al_equal(op, "h.const") ? (
        al_equal(xaBeLeafRwDty(i), "val")
          ? (
            pairp(a0)
              ? al_or(
                (al_eq(head(a0), sym("imm-i")) ? xaBeLeafIvFixP(nth(1n, a0)) : null),
                () => (al_eq(head(a0), sym("imm-data")) ? xaBeLeafUbRoValP(ref, an, xaBeLeafRwD0(i)) : null)
              )
              : null
          )
          : null
      ) : (al_equal(op, "l.alloca") ? (
        al_equal(xaBeLeafRwDty(i), "ptr") &&
        (
          pairp(a0) &&
          (
            al_eq(head(a0), sym("imm-i")) &&
            (
              numberp(nth(1n, a0)) &&
              (
                al_bool((!(f64p(nth(1n, a0))))) &&
                (
                  al_bool((nth(1n, a0) >= 1n)) &&
                  (
                    al_bool((nth(1n, a0) <= 2048n)) &&
                    al_bool((xaBeLeafRwR5aTa(ref, (ref.get("order") ?? null), null, 0n) <= 2048n))
                  )
                )
              )
            )
          )
        )
      ) : ((al_equal(op, "l.load") || al_equal(op, "l.loadx")) ? (
        pairp(a0)
          ? (
            al_eq(head(a0), sym("imm-type"))
              ? (
                al_truthy((() => {
                  const ty = al_str(nth(1n, a0));
                  return (
                    al_equal(ty, "i8") ||
                    (
                      al_equal(ty, "i16") ||
                      (
                        al_equal(ty, "i32") ||
                        (al_equal(ty, "i64") || (al_equal(ty, "f32") || (al_equal(ty, "f64") || al_equal(ty, "val"))))
                      )
                    )
                  );
                })())
                  ? al_or(
                    ((!(al_equal(al_str(nth(1n, a0)), "val"))) ? xaBeLeafUbPtrP(ref, xaBeLeafRwArg(i, 1n)) : null),
                    () => al_or(
                      (
                        (!((ref.get("ro") ?? null) === null))
                          ? xaBeLeafUbRoValP(ref, an, xaBeLeafRwVname(xaBeLeafRwArg(i, 1n)))
                          : null
                      ),
                      () => (al_truthy((ref.get("has-alloca") ?? null)) ? xaBeLeafUbAllocaMemOkP(ref, an, bn, i) : null)
                    )
                  )
                  : null
              )
              : null
          )
          : null
      ) : ((al_equal(op, "l.store") || al_equal(op, "l.storex")) ? (
        pairp(a0)
          ? (
            al_eq(head(a0), sym("imm-type"))
              ? (
                al_truthy((() => {
                  const ty = al_str(nth(1n, a0));
                  return (
                    al_equal(ty, "i8") ||
                    (
                      al_equal(ty, "i16") ||
                      (al_equal(ty, "i32") || (al_equal(ty, "i64") || (al_equal(ty, "f32") || al_equal(ty, "f64"))))
                    )
                  );
                })())
                  ? al_or(
                    xaBeLeafUbPtrP(ref, xaBeLeafRwArg(i, 1n)),
                    () => (al_truthy((ref.get("has-alloca") ?? null)) ? xaBeLeafUbAllocaMemOkP(ref, an, bn, i) : null)
                  )
                  : null
              )
              : null
          )
          : null
      ) : (al_equal(op, "l.memcpy") ? (
        (xaListLen(as) === 3n)
          ? (
            al_truthy(xaBeLeafUbPtrP(ref, nth(0n, as)))
              ? (
                al_truthy(xaBeLeafUbPtrP(ref, nth(1n, as)))
                  ? (
                    pairp(nth(2n, as)) &&
                    (
                      al_eq(head(nth(2n, as)), sym("imm-i")) &&
                      (al_bool((nth(1n, nth(2n, as)) >= 0n)) && al_bool((nth(1n, nth(2n, as)) <= 64n)))
                    )
                  )
                  : null
              )
              : null
          )
          : null
      ) : (al_equal(op, "l.i64.to.ptr") ? (() => {
        const c = xaAirVGetAttr(xaAirInstAttrs(i), "cap");
        return (al_truthy(c) ? al_equal(al_str(tail(c)), "ffi") : null);
      })() : ((al_equal(op, "l.sdiv") ||
        al_equal(op, "l.srem") ||
        al_equal(op, "l.udiv") ||
        al_equal(op, "l.urem")) ? (
        al_equal(xaBeLeafRwDty(i), "i64") &&
        al_bool((xaAirVGetAttr(xaAirInstAttrs(i), "u32") === null))
      ) : true)))))))
      : null
  );
}

/** Every instruction of every block satisfies its obligation. */
export function xaBeLeafUbInstsOkAnP(ref: unknown, an: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if (al_truthy(xaBeLeafUbIsOkAnP(ref, an, head(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns)))))) {
    return xaBeLeafUbInstsOkAnP(ref, an, tail(ns));
  } else {
    return null;
  }
}

export function xaBeLeafUbIsOkAnP(ref: unknown, an: unknown, bn: unknown, is: unknown): unknown {
  if ((is === null)) {
    return true;
  } else if (al_truthy(xaBeLeafUbInstOkAnP(ref, an, bn, head(is)))) {
    return xaBeLeafUbIsOkAnP(ref, an, bn, tail(is));
  } else {
    return null;
  }
}

export function xaBeLeafUbInstsOkP(ref: unknown, ns: unknown): unknown {
  const ra = xaBeLeafRwAn(ref);
  return xaBeLeafUbInstsOkAnP(head(ra), tail(ra), ns);
}

/**
 * Terminator obligation: `jump`, `br`, `switch`, `ret`, or `(trap "leaf_bail")` with zero extra operands;
 * strict bailouts require strict `touched-effect == false` (`tch`), and only per-site verified `R8e` blocks
 * in `r8eb` may use read-only `wr-touched == false` (`wtch`).
 */
export function xaBeLeafUbTermsOkP(ref: unknown, ns: unknown, tch: unknown, wtch: unknown, r8eb: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if (al_truthy((() => {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const op = xaBeLeafRwTop(b);
    return (
      al_equal(op, "jump")
        ? true
        : (
          al_equal(op, "br")
            ? true
            : (
              al_equal(op, "switch")
                ? true
                : (
                  al_equal(op, "ret")
                    ? true
                    : (
                      al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))
                        ? al_bool((!(((mapp(r8eb) && r8eb.has(bn)) ? wtch : tch).has(bn))))
                        : null
                    )
                )
            )
        )
    );
  })())) {
    return xaBeLeafUbTermsOkP(ref, tail(ns), tch, wtch, r8eb);
  } else {
    return null;
  }
}

/**
 * Closed-sort obligation for every `val` value (instruction destinations and block/function parameters): it must be
 * `val-fx` (re-derived `Z` at its definition); any `val` with no sort (nil, BigInt, heap, boxes) declines.
 */
export function xaBeLeafUbValsFxP(ref: unknown, an: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if (al_truthy(xaBeLeafUbBlkValsFxP(ref, an, head(ns)))) {
    return xaBeLeafUbValsFxP(ref, an, tail(ns));
  } else {
    return null;
  }
}

export function xaBeLeafUbBlkValsFxP(ref: unknown, an: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  return (
    al_truthy(xaBeLeafUbNamesFxP(ref, an, bn, xaBeLeafUbValNames(xaBeLeafRbParams(b), null)))
      ? xaBeLeafUbNamesFxP(ref, an, bn, xaBeLeafUbValDsts(xaBeLeafRbInsts(b), null))
      : null
  );
}

export function xaBeLeafUbValNames(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if (al_equal(al_str(xaAirVParamType(head(ps))), "val")) {
    return xaBeLeafUbValNames(tail(ps), cons(head(head(ps)), acc));
  } else {
    return xaBeLeafUbValNames(tail(ps), acc);
  }
}

export function xaBeLeafUbValDsts(is: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else {
    return xaBeLeafUbValDsts(tail(is), xaBeLeafUbValNames(xaAirInstDsts(head(is)), acc));
  }
}

export function xaBeLeafUbNamesFxP(ref: unknown, an: unknown, bn: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if ((al_truthy(xaBeLeafIvZ(xaBeLeafRwAv(an, bn, [sym("var"), head(ns)]))) ||
    al_truthy(xaBeLeafUbRoValP(ref, an, head(ns))))) {
    return xaBeLeafUbNamesFxP(ref, an, bn, tail(ns));
  } else {
    return null;
  }
}

/**
 * Representation tags are final and agree with the parameter carriers: `val` for `tagged-*`/`raw-i32`/`raw-u32`,
 * `i64` for `raw-u64-mod`/`raw-bool`/`raw-ptr56`, `f64` for `raw-f64`.
 */
export function xaBeLeafUbTagsOkP(ref: unknown, ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (al_truthy((() => {
    const tg = ((ref.get("tags") ?? null).get(head(head(ps))) ?? null);
    const ty = al_str(xaAirVParamType(head(ps)));
    if ((al_equal(tg, "tagged-61-signed") ||
      al_equal(tg, "tagged-60-unsigned") ||
      al_equal(tg, "tagged-56-ptr") ||
      al_equal(tg, "raw-i32") ||
      al_equal(tg, "raw-u32"))) {
      return al_equal(ty, "val");
    } else if ((al_equal(tg, "raw-u64-mod") || al_equal(tg, "raw-bool") || al_equal(tg, "raw-ptr56"))) {
      return al_equal(ty, "i64");
    } else if (al_equal(tg, "raw-f64")) {
      return al_equal(ty, "f64");
    } else {
      return null;
    }
  })())) {
    return xaBeLeafUbTagsOkP(ref, tail(ps));
  } else {
    return null;
  }
}

/** True when ref contains a `(trap "leaf_bail")`. */
export function xaBeLeafUbHasBailP(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafUbHasBailP(ref, tail(ns));
  }
}

/** True when some instruction of ref is `l.i64.to.ptr`. */
export function xaBeLeafUbHasI2pP(ref: unknown): unknown {
  return pairp(xaBeLeafUbInstsWhere(ref, (ref.get("order") ?? null), ["l.i64.to.ptr"], null, null));
}

/**
 * Re-derived final obligations on ref (shared by the unboxer and the validator): the final post-fixpoint exists,
 * tags and carriers agree, every instruction and terminator is admitted (Step 3f), every `val` is `val-fx`, the
 * return type is the uniform type, and `(caps ffi)` covers every `l.i64.to.ptr`.
 */
export function xaBeLeafUbFinalOkP(ref: unknown): unknown {
  const ra = xaBeLeafRwAn(ref);
  const ref1 = head(ra);
  const an = tail(ra);
  const ns = (ref1.get("order") ?? null);
  const r8eb = (ref1.get("ro-err-blks") ?? null);
  const hasR8e = (mapp(r8eb) && al_bool((al_len(r8eb) > 0n)));
  const tch = tail(xaBeLeafRwTouchedCore(ref1, null));
  const wtch = (al_truthy(hasR8e) ? tail(xaBeLeafRwTouchedCore(ref1, true)) : tch);
  return (
    (!(al_eq(an, sym("fail"))))
      ? (
        al_truthy(xaBeLeafUbTagsOkP(ref1, (ref1.get("params") ?? null)))
          ? (
            al_equal((ref1.get("rets") ?? null), [xaBeLeafRwUniformRet((ref1.get("cret") ?? null))])
              ? (
                al_truthy(xaBeLeafUbInstsOkAnP(ref1, an, ns))
                  ? (
                    al_truthy(xaBeLeafUbTermsOkP(ref1, ns, tch, wtch, r8eb))
                      ? (
                        al_truthy(xaBeLeafUbValsFxP(ref1, an, ns))
                          ? (
                            (!al_truthy(xaBeLeafUbHasI2pP(ref1)))
                              ? true
                              : xaAirCapAllowedP(
                                xaAirCapBit("ffi"),
                                (() => {
                                  const c = (ref1.get("caps") ?? null);
                                  if ((c === null)) {
                                    return 0n;
                                  } else {
                                    return c;
                                  }
                                })()
                              )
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
}

/** Used effect mask of AIR function f (body ops plus the loop `div` bit, as `xa-air-v-check-caps-and-effects`). */
export function xaBeLeafUbUsedEff(f: unknown): unknown {
  const blks = xaAirFnBlocks(f);
  const res = xaAirVCapsEffBlks(
    blks,
    0n,
    xaAirVNblks(blks),
    null,
    xaAirFnCaps(f),
    new Map(),
    xaAirFnName(f),
    0n,
    null
  );
  const cfg = xaBeLeafIvCfg(f);
  const rpo = (al_eq(cfg, sym("fail")) ? null : xaBeLeafIvRpo(cfg));
  const pos = xaBeLeafIvRpoPos(rpo, 0n, new Map());
  const loopP = ((!(al_eq(cfg, sym("fail")))) ? xaBeLeafUbRetreatP(cfg, rpo, pos) : null);
  return (head(res) | ((al_truthy(loopP) && (xaAirVHasAttrP(xaAirFnAttrs(f), "total") === null)) ? 64n : 0n));
}

export function xaBeLeafUbRetreatP(cfg: unknown, rpo: unknown, pos: unknown): unknown {
  if ((rpo === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbRetreatRs(xaBeLeafIvSuccs(cfg, head(rpo)), head(rpo), pos))) {
    return true;
  } else {
    return xaBeLeafUbRetreatP(cfg, tail(rpo), pos);
  }
}

export function xaBeLeafUbRetreatRs(rs: unknown, b: unknown, pos: unknown): unknown {
  if ((rs === null)) {
    return null;
  } else if (((pos.get(nth(1n, head(rs))) ?? null) <= (pos.get(b) ?? null))) {
    return true;
  } else {
    return xaBeLeafUbRetreatRs(tail(rs), b, pos);
  }
}

/**
 * Build the unprivileged clone function from ref: recomputed `used-eff`, caps verbatim, fn-pre attributes, and NO
 * `"no-tc"` / `"noguard"`.
 */
export function xaBeLeafUbMkUnpriv(ref: unknown): unknown {
  const f0 = xaBeLeafRwToFn(ref);
  const ue = xaBeLeafUbUsedEff(f0);
  return xaAirMkFn(
    xaAirFnName(f0),
    xaAirFnParams(f0),
    xaAirFnRets(f0),
    ue,
    xaAirFnCaps(f0),
    xaAirFnBlocks(f0),
    xaAirFnValtbl(f0),
    xaAirFnValord(f0),
    xaAirFnBlkidx(f0),
    xaAirFnAttrs(f0)
  );
}

/** Comparable form of an instruction: destinations, op, operands, attributes (facts and source spans excluded). */
export function xaBeLeafUbInstKey(i: unknown): unknown {
  return [xaAirInstDsts(i), al_str(xaAirInstOp(i)), xaAirInstArgs(i), xaAirInstAttrs(i)];
}

export function xaBeLeafUbTermKey(tm: unknown): unknown {
  return [al_str(xaAirTermOp(tm)), xaAirTermArgs(tm)];
}

export function xaBeLeafUbInstsKey(is: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbInstsKey(is, al_wrap((i + 1n)), n, cons(xaBeLeafUbInstKey(xaAirVInstAt(is, i)), acc));
  }
}

export function xaBeLeafUbBlkKey(b: unknown): unknown {
  return [
    xaAirBlkName(b),
    xaAirBlkParams(b),
    xaBeLeafUbInstsKey(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), null),
    xaBeLeafUbTermKey(xaAirBlkTerm(b)),
    xaAirBlkAttrs(b)
  ];
}

export function xaBeLeafUbBlksKey(bs: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbBlksKey(bs, al_wrap((i + 1n)), n, cons(xaBeLeafUbBlkKey(xaAirVBlkAt(bs, i)), acc));
  }
}

/**
 * Exact equality of two AIR functions in name, parameters, return types, function attributes, `used-eff`, caps, and
 * every block (labels, block parameters, ordered instructions with operands and attributes, terminators).
 */
export function xaBeLeafUbFnEqualP(a: unknown, b: unknown): unknown {
  return (
    al_equal(al_str(xaAirFnName(a)), al_str(xaAirFnName(b)))
      ? (
        al_equal(xaAirFnParams(a), xaAirFnParams(b))
          ? (
            al_equal(xaAirFnRets(a), xaAirFnRets(b))
              ? (
                al_equal(xaAirFnAttrs(a), xaAirFnAttrs(b))
                  ? (
                    al_equal(xaAirFnEffects(a), xaAirFnEffects(b))
                      ? (
                        al_equal(xaAirFnCaps(a), xaAirFnCaps(b))
                          ? (() => {
                            const ba = xaAirFnBlocks(a);
                            const bb = xaAirFnBlocks(b);
                            return (
                              al_bool((xaAirVNblks(ba) === xaAirVNblks(bb))) &&
                              al_equal(xaBeLeafUbBlksKey(ba, 0n, xaAirVNblks(ba), null), xaBeLeafUbBlksKey(bb, 0n, xaAirVNblks(bb), null))
                            );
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
}

/** Effect trace of a block: in-order `(op . dst)` of its allocation, memory, TC, call, division, and FP instructions. */
export function xaBeLeafUbEffects(is: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = xaAirVInstAt(is, i);
    return xaBeLeafUbEffects(is, al_wrap((i + 1n)), n, (
      al_truthy(xaBeLeafRwEffectOpP(xaBeLeafRwOp(ins)))
        ? cons(cons(xaBeLeafRwOp(ins), xaBeLeafRwD0(ins)), acc)
        : acc
    ));
  }
}

/** Suffix non-nil destination names of effect list es with sfx (preserving destination-less stores verbatim). */
export function xaBeLeafUbEffSfx(es: unknown, sfx: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbEffSfx(tail(es), sfx, cons(cons(head(head(es)), (al_truthy(tail(head(es))) ? (tail(head(es)) + sfx) : null)), acc));
  }
}

/** Seed expected effect map `bn -> effects(bn)` from fn-pre blocks. */
export function xaBeLeafUbEffInit(bs: unknown, i: unknown, n: unknown, em: unknown): unknown {
  if ((i >= n)) {
    return em;
  } else {
    const b = xaAirVBlkAt(bs, i);
    return xaBeLeafUbEffInit(bs, al_wrap((i + 1n)), n, mapPut(em, xaAirBlkName(b), xaBeLeafUbEffects(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), null)));
  }
}

/** Duplicate origin effect trace into each R0 split copy with its suffix. */
export function xaBeLeafUbEffR0(orig: unknown, copies: unknown, base: unknown, em: unknown): unknown {
  if ((copies === null)) {
    return em;
  } else {
    const c = head(copies);
    const sfx = al_sub(c, al_len(orig), al_len(c));
    return xaBeLeafUbEffR0(orig, tail(copies), base, mapPut(em, c, xaBeLeafUbEffSfx(base, sfx, null)));
  }
}

/**
 * Replay chronological (oldest-first) log entries onto `(em . r8)` in O((|log| + total_split_copies) * max_blk_eff)
 * (plus constant work per entry/copy when traces are empty; each `R0` entry fans out across all split copies in that
 * entry, and the 4096-inst pre-unbox cap bounds input instructions rather than total copied trace volume): tracks exact
 * ordered effects per block across R0 splits, R8 bailouts, R10m merges, fresh R6 blocks, and 4-tuple deletions;
 * returns 'fail if any merge or deletion misses a block/effect.
 */
export function xaBeLeafUbEffReplay(es: unknown, em: unknown, r8: unknown): unknown {
  if ((es === null)) {
    return cons(em, r8);
  } else {
    const e = head(es);
    const tag = (pairp(e) ? nth(0n, e) : null);
    if ((al_eq(tag, sym("r0")) && pairp(nth(2n, e)))) {
      if ((!(em.has(nth(1n, e))))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapDel(xaBeLeafUbEffR0(nth(1n, e), nth(2n, e), (em.get(nth(1n, e)) ?? null), em), nth(1n, e)), r8);
      }
    } else if (((al_eq(tag, sym("r0")) && al_eq(nth(2n, e), sym("bail"))) || al_eq(tag, sym("r6ok")))) {
      return xaBeLeafUbEffReplay(tail(es), mapPut(em, nth(1n, e), null), r8);
    } else if (al_eq(tag, sym("r8"))) {
      return xaBeLeafUbEffReplay(tail(es), mapPut(em, nth(1n, e), null), mapPut(r8, nth(1n, e), true));
    } else if (al_eq(tag, sym("r8edge"))) {
      if (em.has(nth(1n, e))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(em, nth(1n, e), null), mapPut(r8, nth(1n, e), true));
      }
    } else if (al_eq(tag, sym("r10m"))) {
      if (((!(em.has(nth(1n, e)))) || (!(em.has(nth(2n, e)))))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapDel(mapPut(em, nth(1n, e), xaAppendFast((em.get(nth(1n, e)) ?? null), (em.get(nth(2n, e)) ?? null))), nth(2n, e)), r8);
      }
    } else if (al_eq(tag, sym("r5u64add"))) {
      const bn = (pairp(tail(e)) ? nth(1n, e) : null);
      if ((!((xaListLen(e) === 5n) &&
        (al_equal(nth(3n, e), "l.urem") || al_equal(nth(3n, e), "l.udiv")) &&
        al_eq(nth(4n, e), sym("add")) &&
        em.has(bn)))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(em, bn, xaAppendFast((em.get(bn) ?? null), [cons(nth(3n, e), nth(2n, e))])), r8);
      }
    } else if (al_eq(tag, sym("r5aswap"))) {
      const bn = nth(1n, e);
      const dn = nth(2n, e);
      const sptr = nth(3n, e);
      const nst = nth(4n, e);
      const rep = (
        em.has(bn)
          ? xaBeLeafUbEffR5a((em.get(bn) ?? null), cons("call.rt", dn), cons(cons("l.alloca", sptr), xaBeLeafUbEffNst(nst, null)), null)
          : null
      );
      if ((rep === null)) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(em, bn, rep), r8);
      }
    } else if (al_eq(tag, sym("r5aloop"))) {
      const bn = nth(1n, e);
      const idn = nth(2n, e);
      const dn = nth(3n, e);
      const sptr = nth(4n, e);
      const ih = nth(5n, e);
      const ib = nth(6n, e);
      const sp = ((em.has(bn) && (!em.has(idn))) ? xaBeLeafUbEffSplit((em.get(bn) ?? null), dn, null) : null);
      if ((sp === null)) {
        return sym("fail");
      } else {
        const em1 = mapPut(mapPut(mapPut(mapPut(em, bn, xaAppendFast(head(sp), [cons("l.alloca", sptr)])), ih, null), ib, [cons("l.storex", null)]), idn, tail(tail(sp)));
        return xaBeLeafUbEffReplay(tail(es), em1, r8);
      }
    } else if (al_eq(tag, sym("r5fadd"))) {
      const bn = nth(1n, e);
      const dn = nth(2n, e);
      const op = nth(3n, e);
      const pos = nth(4n, e);
      if ((!(em.has(bn) && al_equal(op, "l.bitcast") && numberp(pos) && (pos >= 0n)))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(em, bn, xaBeLeafUbEffInsAt((em.get(bn) ?? null), pos, cons(op, dn), null)), r8);
      }
    } else if (al_eq(tag, sym("r17"))) {
      const bn = nth(1n, e);
      const jn = nth(2n, e);
      const dn = nth(3n, e);
      const peffs = nth(4n, e);
      const beffs = nth(5n, e);
      const bail = nth(6n, e);
      const sp = ((em.has(bn) && (!em.has(jn))) ? xaBeLeafUbEffSplit((em.get(bn) ?? null), dn, null) : null);
      if ((sp === null)) {
        return sym("fail");
      } else {
        const em1 = mapPut(mapPut(em, bn, xaAppendFast(head(sp), peffs)), jn, tail(tail(sp)));
        const em2 = xaBeLeafUbEffPutAll(beffs, em1);
        const r81 = (al_truthy(bail) ? mapPut(r8, bail, true) : r8);
        return xaBeLeafUbEffReplay(tail(es), em2, r81);
      }
    } else if (al_eq(tag, sym("r9g"))) {
      const dbn = nth(1n, e);
      const okn = nth(2n, e);
      const bln = nth(3n, e);
      const dn = nth(4n, e);
      const sp = (
        (em.has(dbn) && (!em.has(okn)) && (!em.has(bln)))
          ? (
            al_eq(dn, sym("after-pure"))
              ? cons(null, (em.get(dbn) ?? null))
              : xaBeLeafUbEffSplit((em.get(dbn) ?? null), dn, null)
          )
          : null
      );
      if ((sp === null)) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(mapPut(mapPut(em, dbn, head(sp)), okn, tail(sp)), bln, null), mapPut(r8, bln, true));
      }
    } else if ((pairp(e) && (xaListLen(e) === 4n) && al_truthy(xaBeLeafRwEffectOpP(nth(3n, e))))) {
      const bn = nth(1n, e);
      const it = cons(nth(3n, e), nth(2n, e));
      if (((!em.has(bn)) || (!(al_truthy(member(it, (em.get(bn) ?? null))))))) {
        return sym("fail");
      } else {
        return xaBeLeafUbEffReplay(tail(es), mapPut(em, bn, xaBeLeafRwListRm((em.get(bn) ?? null), it)), r8);
      }
    } else {
      return xaBeLeafUbEffReplay(tail(es), em, r8);
    }
  }
}

/**
 * Complete, ordered effect accounting (Section 3.4 (b)), checked independently of the appliers: replays the log
 * chronologically over `fn-pre`'s per-block effect traces (handling R0 splits, R8 bailouts, R10m merges, and every
 * logged footprint deletion) and requires every surviving clone block to match its exact ordered effect list.
 */
export function xaBeLeafUbEffectsOkP(fnPre: unknown, lfn: unknown, log: unknown): unknown {
  const pb = xaAirFnBlocks(fnPre);
  const em0 = xaBeLeafUbEffInit(pb, 0n, xaAirVNblks(pb), new Map());
  const rep = xaBeLeafUbEffReplay(reverse(log), em0, new Map());
  const lb = xaAirFnBlocks(lfn);
  if (al_eq(rep, sym("fail"))) {
    return null;
  } else {
    return xaBeLeafUbEffectsChk(head(rep), tail(rep), lb, 0n, xaAirVNblks(lb));
  }
}

export function xaBeLeafUbBlkIndex(bs: unknown, i: unknown, m: unknown): unknown {
  if ((i >= xaAirVNblks(bs))) {
    return m;
  } else {
    return xaBeLeafUbBlkIndex(bs, al_wrap((i + 1n)), mapPut(m, xaAirBlkName(xaAirVBlkAt(bs, i)), xaAirVBlkAt(bs, i)));
  }
}

export function xaBeLeafUbEffectsChk(em: unknown, r8: unknown, lb: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(lb, i);
    const bn = xaAirBlkName(b);
    const le = xaBeLeafUbEffects(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), null);
    return (
      em.has(bn)
        ? (
          al_equal((em.get(bn) ?? null), le)
            ? (
              al_truthy(((!r8.has(bn)) ? true : xaBeLeafRwBailTermP(xaAirBlkTerm(b))))
                ? xaBeLeafUbEffectsChk(em, r8, lb, al_wrap((i + 1n)), n)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Split effect list `es` at the first `(op . dn)` entry: returns `(pre . post)` or nil. */
export function xaBeLeafUbEffSplit(es: unknown, dn: unknown, pre: unknown): unknown {
  if ((es === null)) {
    return null;
  } else if (al_equal(tail(head(es)), dn)) {
    return cons(reverse(pre), es);
  } else {
    return xaBeLeafUbEffSplit(tail(es), dn, cons(head(es), pre));
  }
}

export function xaBeLeafUbEffNst(k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaBeLeafUbEffNst(al_wrap((k - 1n)), cons(cons("l.store", null), acc));
  }
}

export function xaBeLeafUbEffR5a(es: unknown, old: unknown, news: unknown, pre: unknown): unknown {
  if ((es === null)) {
    return null;
  } else if (al_equal(head(es), old)) {
    return xaRevPrepend(pre, xaAppendFast(news, tail(es)));
  } else {
    return xaBeLeafUbEffR5a(tail(es), old, news, cons(head(es), pre));
  }
}

export function xaBeLeafUbEffPutAll(ps: unknown, em: unknown): unknown {
  if ((ps === null)) {
    return em;
  } else {
    return xaBeLeafUbEffPutAll(tail(ps), mapPut(em, head(head(ps)), tail(head(ps))));
  }
}

/** Insert one effect record `item` at index `k` of block effect list `es` (for `R5fadd` bitcast replay). */
export function xaBeLeafUbEffInsAt(es: unknown, k: unknown, item: unknown, pre: unknown): unknown {
  if (((k <= 0n) || (es === null))) {
    return xaRevPrepend(pre, cons(item, es));
  } else {
    return xaBeLeafUbEffInsAt(tail(es), al_wrap((k - 1n)), item, cons(head(es), pre));
  }
}

/** Single O(|log|) pass building `(mm rm r0s r8m)` maps for O(N + |log|) exit accounting. */
export function xaBeLeafUbExitMaps(es: unknown, mm: unknown, rm: unknown, r0s: unknown, r8m: unknown): unknown {
  if ((es === null)) {
    return [mm, rm, r0s, r8m];
  } else {
    const e = head(es);
    const tag = (pairp(e) ? nth(0n, e) : null);
    if (al_eq(tag, sym("r10m"))) {
      return xaBeLeafUbExitMaps(tail(es), (mm.has(nth(2n, e)) ? mm : mapPut(mm, nth(2n, e), nth(1n, e))), rm, r0s, r8m);
    } else if (al_eq(tag, sym("r9g"))) {
      return xaBeLeafUbExitMaps(tail(es), (mm.has(nth(1n, e)) ? mm : mapPut(mm, nth(1n, e), nth(2n, e))), rm, r0s, mapPut(r8m, nth(3n, e), true));
    } else if (al_eq(tag, sym("r5aloop"))) {
      return xaBeLeafUbExitMaps(tail(es), (mm.has(nth(1n, e)) ? mm : mapPut(mm, nth(1n, e), nth(2n, e))), rm, r0s, r8m);
    } else if (al_eq(tag, sym("r17"))) {
      return xaBeLeafUbExitMaps(tail(es), (mm.has(nth(1n, e)) ? mm : mapPut(mm, nth(1n, e), nth(2n, e))), rm, r0s, (al_truthy(nth(6n, e)) ? mapPut(r8m, nth(6n, e), true) : r8m));
    } else if (al_eq(tag, sym("prune"))) {
      return xaBeLeafUbExitMaps(tail(es), mm, mapPut(rm, nth(1n, e), true), r0s, r8m);
    } else if ((al_eq(tag, sym("r0")) && pairp(nth(2n, e)))) {
      return xaBeLeafUbExitMaps(tail(es), mm, mapPut(rm, nth(1n, e), true), mapPut(r0s, nth(1n, e), true), r8m);
    } else if ((al_eq(tag, sym("r8")) || al_eq(tag, sym("r8edge")))) {
      return xaBeLeafUbExitMaps(tail(es), mm, rm, r0s, mapPut(r8m, nth(1n, e), true));
    } else {
      return xaBeLeafUbExitMaps(tail(es), mm, rm, r0s, r8m);
    }
  }
}

/** Follow R10m owner chain with path-compression memoization (`(owner . memo1)`), bounded at 1024 hops. */
export function xaBeLeafUbOwnerMemo(mm: unknown, memo: unknown, bn: unknown): unknown {
  if (memo.has(bn)) {
    return cons((memo.get(bn) ?? null), memo);
  } else {
    return xaBeLeafUbOwnerWalk(mm, memo, bn, null, 1024n);
  }
}

export function xaBeLeafUbOwnerWalk(mm: unknown, memo: unknown, cur: unknown, trail: unknown, fuel: unknown): unknown {
  if (memo.has(cur)) {
    return cons((memo.get(cur) ?? null), xaBeLeafUbMemoFill(memo, trail, (memo.get(cur) ?? null)));
  } else if ((fuel <= 0n)) {
    return cons(cur, memo);
  } else if ((!mm.has(cur))) {
    return cons(cur, xaBeLeafUbMemoFill(memo, cons(cur, trail), cur));
  } else {
    return xaBeLeafUbOwnerWalk(mm, memo, (mm.get(cur) ?? null), cons(cur, trail), al_wrap((fuel - 1n)));
  }
}

export function xaBeLeafUbMemoFill(memo: unknown, trail: unknown, root: unknown): unknown {
  if ((trail === null)) {
    return memo;
  } else {
    return xaBeLeafUbMemoFill(mapPut(memo, head(trail), root), tail(trail), root);
  }
}

/**
 * Exit accounting (Section 3.4 (b)), O(N + |log|): every `ret` / `trap` exit block of fn-pre appears in the clone
 * in the same (or R10m-merged owning) block (`ret` stays `ret` or becomes R6 `br`; `trap` becomes R8
 * `(trap "leaf_bail")`), or the log proves its block removed; non-exit blocks skip owner walks.
 */
export function xaBeLeafUbExitsOkP(fnPre: unknown, lfn: unknown, log: unknown): unknown {
  const ems = xaBeLeafUbExitMaps(reverse(log), new Map(), new Map(), new Map(), new Map());
  return xaBeLeafUbExitsBlks(xaAirFnBlocks(fnPre), 0n, xaBeLeafUbBlkIndex(xaAirFnBlocks(lfn), 0n, new Map()), nth(0n, ems), nth(1n, ems), nth(2n, ems), nth(3n, ems), new Map());
}

export function xaBeLeafUbExitsBlks(bs: unknown, i: unknown, lm: unknown, mm: unknown, rm: unknown, r0s: unknown, r8m: unknown, memo: unknown): unknown {
  if ((i >= xaAirVNblks(bs))) {
    return true;
  } else {
    const b = xaAirVBlkAt(bs, i);
    const op = al_str(xaAirTermOp(xaAirBlkTerm(b)));
    if ((!(al_equal(op, "ret") || al_equal(op, "trap")))) {
      return xaBeLeafUbExitsBlks(bs, al_wrap((i + 1n)), lm, mm, rm, r0s, r8m, memo);
    } else {
      const bn = xaAirBlkName(b);
      const om = xaBeLeafUbOwnerMemo(mm, memo, bn);
      const ow = head(om);
      const memo1 = tail(om);
      const c = (lm.has(ow) ? (lm.get(ow) ?? null) : null);
      const cop = (al_truthy(c) ? al_str(xaAirTermOp(xaAirBlkTerm(c))) : "");
      return (
        al_truthy(((c === null) ? (al_bool(rm.has(bn)) || (al_bool(rm.has(ow)) || al_bool(r0s.has(bn)))) : (al_equal(op, "ret") ? (
          al_equal(cop, "ret")
            ? true
            : (
              al_equal(cop, "br")
                ? true
                : (al_truthy(xaBeLeafRwBailTermP(xaAirBlkTerm(c))) ? al_bool(r8m.has(ow)) : null)
            )
        ) : (
          al_truthy(xaBeLeafRwBailTermP(xaAirBlkTerm(c)))
            ? (r8m.has(ow) ? true : xaBeLeafRwBailTermP(xaAirBlkTerm(b)))
            : null
        ))))
          ? xaBeLeafUbExitsBlks(bs, al_wrap((i + 1n)), lm, mm, rm, r0s, r8m, memo1)
          : null
      );
    }
  }
}

/**
 * Replay script steps from ref, returning the final ref or 'fail at the first step that fails to re-prove or
 * transitively prunes an `R8ncro`-excluded `div0`/scalar-FFI block tracked in `(get ref "r8ncro-excl")`.
 */
export function xaBeLeafUbReplay(ref: unknown, steps: unknown): unknown {
  if (al_truthy(xaBeLeafRwExclMissingP(ref, (ref.get("r8ncro-excl") ?? null)))) {
    return sym("fail");
  } else if ((steps === null)) {
    return ref;
  } else {
    const r = xaBeLeafUbStep(ref, head(steps));
    if (al_eq(r, sym("fail"))) {
      return sym("fail");
    } else {
      return xaBeLeafUbReplay(r, tail(steps));
    }
  }
}

/** Build packed module static-data descriptor `#(leaf-mod-data v-data-map bigs-map ro-map ro-vdm f64s-map)` once per module. */
export function xaBeLeafModDataPack(modData: unknown): unknown {
  const vr = (
    (modData === null)
      ? cons(new Map(), null)
      : xaAirVBuildDataMapOpts(modData, new Map(), null, null)
  );
  const ro0 = xaBeLeafModRo(modData, new Map());
  const rv0 = (
    head(vr).has("__leaf_crc32c_t0")
      ? new Map()
      : mapPut(new Map(), "__leaf_crc32c_t0", "i32-vec")
  );
  const rvdm = xaBeLeafMdRoVdmKs(head(vr), mapKeys(ro0), rv0);
  if ((!(tail(vr) === null))) {
    return null;
  } else {
    return [
      sym("leaf-mod-data"),
      head(vr),
      xaBeLeafModBigs(modData, new Map()),
      ro0,
      rvdm,
      xaBeLeafModF64s(modData, new Map())
    ];
  }
}

/** Collect static module `f64` constants (`label -> f64`) for compile-time `f64-vec` fill & `R5f` unboxing. */
export function xaBeLeafModF64s(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    const d = head(ds);
    const lbl = al_str(nth(0n, d));
    const kind = al_str(nth(1n, d));
    const pl = ((pairp(tail(d)) && pairp(tail(tail(d)))) ? nth(2n, d) : null);
    return xaBeLeafModF64s(tail(ds), ((al_equal(kind, "f64") && f64p(pl)) ? mapPut(m, lbl, pl) : m));
  }
}

export function xaBeLeafModBigs(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    const d = head(ds);
    const lbl = al_str(nth(0n, d));
    const kind = al_str(nth(1n, d));
    const pl = ((pairp(tail(d)) && pairp(tail(tail(d)))) ? nth(2n, d) : null);
    return xaBeLeafModBigs(tail(ds), (
      (al_equal(kind, "bigint") && numberp(pl) && (!f64p(pl)) && (!al_truthy(xaBeLeafIvFixP(pl))))
        ? mapPut(m, lbl, pl)
        : m
    ));
  }
}

/**
 * Collect read-only LUT entries (`string`/`bytes` <= 16384 B; all-fixnum `vec`, `u8-vec`/`i32-vec`/`i64-vec` <= 1024 elems).
 * Skips internal data (`rt_*`, `xbx_*`, `m4b_*`, `__leaf_*`) and checks `vec-len <= 1024` BEFORE list conversion (O(1)).
 */
export function xaBeLeafModRo(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    const d = head(ds);
    const kind = al_str(nth(1n, d));
    const sP = (al_equal(kind, "string") || al_equal(kind, "bytes"));
    const vP = (
      al_bool((!al_truthy(sP))) &&
      (
        al_equal(kind, "vec") ||
        (al_equal(kind, "u8-vec") || (al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec")))
      )
    );
    if ((!(al_truthy(sP) || al_truthy(vP)))) {
      return xaBeLeafModRo(tail(ds), m);
    } else {
      const lbl = al_str(nth(0n, d));
      const pl = ((pairp(tail(d)) && pairp(tail(tail(d)))) ? nth(2n, d) : null);
      const ent = ((al_truthy(xaBeLeafMdPrefixP(lbl, "rt_")) ||
        al_truthy(xaBeLeafMdPrefixP(lbl, "xbx_")) ||
        al_truthy(xaBeLeafMdPrefixP(lbl, "m4b_")) ||
        al_truthy(xaBeLeafMdPrefixP(lbl, "__leaf_"))) ? null : ((al_truthy(sP) && stringp(pl) && (al_len(pl) >= 1n) && (al_len(pl) <= 16384n)) ? [sym("str"), al_len(pl), pl] : ((al_truthy(vP) && ((vecp(pl) && (al_len(pl) >= 1n) && (al_len(pl) <= 1024n)) || pairp(pl))) ? (() => {
        const xs = xaBeX64VecToList(pl);
        const n = xaListLen(xs);
        const k = (al_equal(kind, "vec") ? sym("vec") : (al_equal(kind, "u8-vec") ? sym("u8v") : (al_equal(kind, "i32-vec") ? sym("i32v") : sym("i64v"))));
        if (((n >= 1n) && (n <= 1024n))) {
          return xaBeLeafModRoChk(xs, k, n, null, null);
        } else {
          return null;
        }
      })() : null)));
      return xaBeLeafModRo(tail(ds), (al_truthy(ent) ? mapPut(m, lbl, ent) : m));
    }
  }
}

export function xaBeLeafModRoChk(xs: unknown, k: unknown, n: unknown, mn: unknown, mx: unknown): unknown {
  const r = xaBeLeafModRoLoop(xs, k, mn, mx, null);
  if ((r === null)) {
    return null;
  } else if (al_eq(k, sym("vec"))) {
    return [sym("vec"), n, nth(0n, r), nth(1n, r), nth(2n, r)];
  } else {
    return [k, n, nth(2n, r)];
  }
}

export function xaBeLeafModRoLoop(xs: unknown, k: unknown, mn: unknown, mx: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [mn, mx, reverse(acc)];
  } else {
    const e = head(xs);
    if ((numberp(e) &&
      (!f64p(e)) &&
      al_truthy((al_eq(k, sym("vec")) ? xaBeLeafIvFixP(e) : (al_eq(k, sym("u8v")) ? (al_bool((e >= 0n)) && al_bool((e <= 255n))) : (al_eq(k, sym("i32v")) ? (al_bool((e >= -2147483648n)) && al_bool((e <= 2147483647n))) : (al_bool((e >= -9223372036854775808n)) && al_bool((e <= 9223372036854775807n))))))))) {
      return xaBeLeafModRoLoop(tail(xs), k, (((mn === null) || (e < mn)) ? e : mn), (((mx === null) || (e > mx)) ? e : mx), cons(e, acc));
    } else {
      return null;
    }
  }
}

export function xaBeLeafMdVdm(md: unknown): unknown {
  if ((vecp(md) && (al_len(md) >= 3n) && al_eq(al_vec_ref(md, 0n), sym("leaf-mod-data")))) {
    return al_vec_ref(md, 1n);
  } else {
    return new Map();
  }
}

export function xaBeLeafMdBigs(md: unknown): unknown {
  if ((vecp(md) && (al_len(md) >= 3n) && al_eq(al_vec_ref(md, 0n), sym("leaf-mod-data")))) {
    return al_vec_ref(md, 2n);
  } else {
    return new Map();
  }
}

export function xaBeLeafMdRo(md: unknown): unknown {
  if ((vecp(md) && (al_len(md) >= 4n) && al_eq(al_vec_ref(md, 0n), sym("leaf-mod-data")))) {
    return al_vec_ref(md, 3n);
  } else {
    return new Map();
  }
}

/** Return verified read-only data-type map for `mdata` (empty when `mdata` is nil). */
export function xaBeLeafMdRoVdm(mdata: unknown): unknown {
  if ((vecp(mdata) && (al_len(mdata) >= 5n) && al_eq(al_vec_ref(mdata, 0n), sym("leaf-mod-data")))) {
    return al_vec_ref(mdata, 4n);
  } else {
    return new Map();
  }
}

export function xaBeLeafMdRoVdmKs(vdm: unknown, ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaBeLeafMdRoVdmKs(vdm, tail(ks), (vdm.has(head(ks)) ? mapPut(acc, head(ks), (vdm.get(head(ks)) ?? null)) : acc));
  }
}

/** Collect distinct `imm-data` label names referenced in AIR function `f` that exist in `mdata`'s read-only map. */
export function xaBeLeafFnRoLbls(f: unknown, mdata: unknown): unknown {
  const ro = xaBeLeafMdRo(mdata);
  const crcOk = al_bool(xaBeLeafMdRoVdm(mdata).has("__leaf_crc32c_t0"));
  const roP = (mapp(ro) && al_bool((al_len(ro) > 0n)));
  if (((!al_truthy(roP)) && ((!al_truthy(crcOk)) || (!(al_truthy(xaBeLeafFnHasOpP(f, ["l.loadx"]))))))) {
    return null;
  } else {
    return mapKeys(xaBeLeafFnRoBlks(xaAirFnBlocks(f), 0n, 0n, ro, crcOk, new Map()));
  }
}

export function xaBeLeafFnRoBlks(bs: unknown, i: unknown, k: unknown, ro: unknown, crcOk: unknown, acc: unknown): unknown {
  if ((i >= xaAirVNblks(bs))) {
    return acc;
  } else {
    const is = xaAirBlkInsts(xaAirVBlkAt(bs, i));
    if ((k >= xaAirVNinsts(is))) {
      return xaBeLeafFnRoBlks(bs, al_wrap((i + 1n)), 0n, ro, crcOk, acc);
    } else {
      const ins = xaAirVInstAt(is, k);
      const a0 = (al_equal(xaBeLeafRwOp(ins), "h.const") ? xaBeLeafRwArg(ins, 0n) : null);
      const nm = ((pairp(a0) && al_eq(head(a0), sym("imm-data"))) ? al_str(nth(1n, a0)) : null);
      return xaBeLeafFnRoBlks(bs, i, al_wrap((k + 1n)), ro, crcOk, (
        (al_truthy(nm) && (ro.has(nm) || (al_truthy(crcOk) && al_equal(nm, "__leaf_crc32c_t0"))))
          ? mapPut(acc, nm, true)
          : acc
      ));
    }
  }
}

/** Canonical static `.rodata` symbol, clone `data-map` enrichment, and allowed label set. */
export function xaBeLeafRoAddDm(dm: unknown, lbls: unknown, ro: unknown): unknown {
  if ((lbls === null)) {
    return dm;
  } else {
    const l = head(lbls);
    const re = (ro.has(l) ? (ro.get(l) ?? null) : [sym("i32v"), 256n, null]);
    return xaBeLeafRoAddDm(mapPut(dm, l, ["leaf-ro", ("xa_lf_ro_" + l), re]), tail(lbls), ro);
  }
}

export function xaBeLeafRoSymSet(lbls: unknown, acc: unknown): unknown {
  if ((lbls === null)) {
    return acc;
  } else {
    return xaBeLeafRoSymSet(tail(lbls), mapPut(acc, ("xa_lf_ro_" + head(lbls)), true));
  }
}

/** Scan `exp-ir` for referenced `xa_lf_ro_*` symbols and emit each referenced immutable `.rodata` table once. */
export function xaBeLeafCmodAddRo(expIr: unknown, mdata: unknown, cm: unknown, isa: unknown): unknown {
  if ((expIr === null)) {
    return cm;
  } else {
    const used = xaBeLeafScanRoIr(expIr, isa, new Map());
    if ((al_len(used) === 0n)) {
      return cm;
    } else {
      return xaBeLeafCmodEmitRoKs(mapKeys(used), xaBeLeafMdRo(mdata), cm);
    }
  }
}

export function xaBeLeafScanRoIr(xs: unknown, isa: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const ins = head(xs);
    const lbl = (
      (pairp(ins) &&
        stringp(nth(2n, ins)) &&
        ((al_equal(isa, "x86-64") && al_equal(head(ins), 15n)) ||
          ((!(al_equal(isa, "x86-64"))) &&
            (al_eq(head(ins), sym("adr-lbl-add")) || al_eq(head(ins), sym("adr-lbl"))))))
        ? nth(2n, ins)
        : null
    );
    return xaBeLeafScanRoIr(tail(xs), isa, (
      (al_truthy(lbl) && al_truthy(xaBeLeafMdPrefixP(lbl, "xa_lf_ro_")))
        ? mapPut(acc, al_sub(lbl, 9n, al_len(lbl)), true)
        : acc
    ));
  }
}

export function xaBeLeafCmodEmitRoKs(ks: unknown, ro: unknown, cm: unknown): unknown {
  if ((ks === null)) {
    return cm;
  } else {
    const l = head(ks);
    const re = (al_equal(l, "__leaf_crc32c_t0") ? xaBeLeafCrc32cLoop(0n, 0n, 8n, null) : ((mapp(ro) && ro.has(l)) ? (ro.get(l) ?? null) : null));
    if ((re === null)) {
      return xaBeLeafCmodEmitRoKs(tail(ks), ro, cm);
    } else {
      const k = head(re);
      const n = nth(1n, re);
      const dlbl = ("xa_lf_ro_" + l);
      const md = (al_eq(k, sym("str")) ? [16n, 1n, 17n] : (al_eq(k, sym("vec")) ? [104n, 8n, 16n] : (al_eq(k, sym("u8v")) ? [248n, 1n, 16n] : (al_eq(k, sym("i32v")) ? [184n, 4n, 16n] : [136n, 8n, 16n]))));
      const al = xaBeX64AlignUp((nth(2n, md) + (n * nth(1n, md))), 8n);
      const cm1 = (() => {
        const __th_1 = cm;
        const __th_2 = xaCmodEmitData([50n], __th_1);
        const __th_3 = xaCmodEmitData([0n, dlbl], __th_2);
        const __th_4 = xaCmodEmitData([46n, (nth(0n, md) + (al * 256n))], __th_3);
        return xaCmodEmitData([46n, n], __th_4);
      })();
      const cm2 = (al_eq(k, sym("str")) ? xaCmodEmitData([49n, al_wrap((al - al_wrap((16n + n))))], xaCmodEmitData([48n, nth(2n, re)], cm1)) : (al_eq(k, sym("vec")) ? xaBeLeafEmitFixWords(nth(4n, re), cm1) : (al_eq(k, sym("u8v")) ? xaBeX64EmitByteListData(nth(2n, re), cm1) : (al_eq(k, sym("i32v")) ? xaBeX64EmitI32ListData(nth(2n, re), cm1) : xaBeX64EmitI64ListData(nth(2n, re), cm1)))));
      return xaBeLeafCmodEmitRoKs(tail(ks), ro, cm2);
    }
  }
}

export function xaBeLeafEmitFixWords(xs: unknown, cm: unknown): unknown {
  if ((xs === null)) {
    return cm;
  } else {
    return xaBeLeafEmitFixWords(tail(xs), xaCmodEmitData([46n, (head(xs) * 8n)], cm));
  }
}

/** Extract packed module data from leaf index `idx` (under symbol key `'xa-leaf-mod-data`), or nil. */
export function xaBeLeafIdxModData(idx: unknown): unknown {
  if ((mapp(idx) && idx.has(sym("xa-leaf-mod-data")))) {
    return (idx.get(sym("xa-leaf-mod-data")) ?? null);
  } else {
    return null;
  }
}

/** Translation validator with optional packed module data `mdata`, returning final replay state `ref` or nil. */
export function xaBeLeafUbVerifyFnRefData(fnPre: unknown, lfnUnpriv: unknown, cps: unknown, cret: unknown, script: unknown, mdata: unknown): unknown {
  return xaBeLeafUbVerifyFnRefFrom(fnPre, lfnUnpriv, cps, cret, script, mdata, null);
}

/**
 * The same, with pre `(k . ref-k)` (or nil) the replay of script's first k steps from fn-pre, computed once and shared by
 * two scripts with that common prefix (replay is a pure function of the steps, so replaying the rest from ref-k is
 * the replay of the whole script).
 */
export function xaBeLeafUbVerifyFnRefFrom(fnPre: unknown, lfnUnpriv: unknown, cps: unknown, cret: unknown, script: unknown, mdata: unknown, pre: unknown): unknown {
  const ref = ((!(al_truthy(xaBeLeafUbPreSizeOkP(fnPre)) && al_truthy(xaBeLeafUbSizeOkP(lfnUnpriv)))) ? sym("fail") : (pairp(pre) ? (
    al_eq(tail(pre), sym("fail"))
      ? sym("fail")
      : xaBeLeafUbReplay(tail(pre), xaBeLeafUbDrop(script, head(pre)))
  ) : xaBeLeafUbReplay(xaBeLeafRwOfFnEx(
    fnPre,
    cps,
    cret,
    [
      sym("bigs-ro"),
      xaBeLeafMdBigs(mdata),
      xaBeLeafMdRo(mdata),
      al_bool(xaBeLeafMdRoVdm(mdata).has("__leaf_crc32c_t0")),
      ((vecp(mdata) && (al_len(mdata) >= 6n)) ? al_vec_ref(mdata, 5n) : new Map())
    ]
  ), script)));
  if (((!(al_eq(ref, sym("fail")))) &&
    (!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(lfnUnpriv), "no-tc")))) &&
    (!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(lfnUnpriv), "noguard")))) &&
    al_truthy(xaBeLeafUbFinalOkP(ref)) &&
    al_truthy((() => {
      const rf = xaBeLeafUbMkUnpriv(ref);
      const de = (() => {
        const e = xaAirFnEffects(fnPre);
        if ((e === null)) {
          return 0n;
        } else {
          return e;
        }
      })();
      const allow = (de | (al_truthy(xaBeLeafUbHasBailP(ref, (ref.get("order") ?? null))) ? 288n : 0n));
      const ue = xaAirFnEffects(rf);
      return (
        ((ue & allow) === ue)
          ? (
            al_truthy(xaBeLeafUbFnEqualP(rf, lfnUnpriv))
              ? (
                al_truthy(xaBeLeafUbEffectsOkP(fnPre, lfnUnpriv, (ref.get("log") ?? null)))
                  ? xaBeLeafUbExitsOkP(fnPre, lfnUnpriv, (ref.get("log") ?? null))
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    return ref;
  } else {
    return null;
  }
}

/**
 * Per-division witness table of clone f in AIR order (blocks, then instructions): one record `(name kind . val)` per AIR
 * division keyed by its SSA destination name (the identity the selector tags its MIR division with in a clone context),
 * with the validator's re-derived R9 witness `('w1 . u)` / `('w2 . sar-p)` from replay map nz, or `('none . nil)` for a
 * division without one (Section 3.4: the validator passes the MIR verifier, per division, the witness kind and the
 * expected copy-chain shape).
 */
export function xaBeLeafUbWits(f: unknown, nz: unknown): unknown {
  return xaBeLeafUbWitsB(xaAirFnBlocks(f), 0n, ((nz === null) ? new Map() : nz), null);
}

export function xaBeLeafUbWitsB(bs: unknown, i: unknown, nz: unknown, acc: unknown): unknown {
  if ((i >= xaAirVNblks(bs))) {
    return reverse(acc);
  } else {
    return xaBeLeafUbWitsB(bs, al_wrap((i + 1n)), nz, xaBeLeafUbWitsIs(xaAirBlkInsts(xaAirVBlkAt(bs, i)), 0n, nz, acc));
  }
}

export function xaBeLeafUbWitsIs(is: unknown, k: unknown, nz: unknown, acc: unknown): unknown {
  if ((k >= xaAirVNinsts(is))) {
    return acc;
  } else {
    const ins = xaAirVInstAt(is, k);
    const d = xaBeLeafRwD0(ins);
    return xaBeLeafUbWitsIs(is, al_wrap((k + 1n)), nz, (
      al_truthy((() => {
        const o = xaBeLeafRwOp(ins);
        return (
          al_equal(o, "l.sdiv") ||
          (al_equal(o, "l.srem") || (al_equal(o, "l.udiv") || al_equal(o, "l.urem")))
        );
      })())
        ? cons(
          cons(
            d,
            (
              (al_truthy(d) && nz.has(d) && pairp((nz.get(d) ?? null)))
                ? (nz.get(d) ?? null)
                : cons(sym("none"), null)
            )
          ),
          acc
        )
        : acc
    ));
  }
}

/** Verify an AIR function unprivileged through `xa-air-v-verify-fn-opts2` with data-map `dm` and `allow-leaf-bail-p`. */
export function xaBeLeafUbVerifyAirDmP(f: unknown, dm: unknown, allowLeafBailP: unknown): unknown {
  return head(xaAirVVerifyFnOpts2(
    f,
    null,
    mapPut(new Map(), xaAirFnName(f), f),
    (mapp(dm) ? dm : new Map()),
    null,
    allowLeafBailP
  ));
}

/**
 * Verify an AIR function unprivileged against empty data-map (soundness backstop guaranteeing zero `imm-data` survives
 * in `lfn-unpriv`; cold/dead static data in `fn-pre` pruned by R1/R8 or deleted by R10 is permitted before search).
 */
export function xaBeLeafUbVerifyAirP(f: unknown, allowLeafBailP: unknown): unknown {
  return xaBeLeafUbVerifyAirDmP(f, new Map(), allowLeafBailP);
}

/**
 * Pre-unbox admission caps (paired with O(1) incremental def/use/pred index lookups, O(V + E) worklist touched
 * propagation after NON_PRE seed classification, indexed W2 witness lookup, and a `1024 + 12 * (blks + insts)`
 * applier-attempt cap; the cap bounds attempts, not per-attempt work such as R1/R8 CFG pruning) and tight post-unbox
 * emitted-clone caps (Section 6.3, enforced on `lfn-unpriv` after dead cold-block pruning, DCE, and R10m merging).
 */
export function xaBeLeafUbPreMaxBlks(): unknown {
  return 768n;
}

export function xaBeLeafUbPreMaxInsts(): unknown {
  return 4096n;
}

export function xaBeLeafUbMaxBlks(): unknown {
  return 384n;
}

export function xaBeLeafUbMaxInsts(): unknown {
  return 3072n;
}

export function xaBeLeafUbNinsts(bs: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeLeafUbNinsts(bs, al_wrap((i + 1n)), n, al_wrap((acc + xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(bs, i))))));
  }
}

export function xaBeLeafUbPreSizeOkP(f: unknown): unknown {
  const bs = xaAirFnBlocks(f);
  const nb = xaAirVNblks(bs);
  return (
    al_bool((nb <= xaBeLeafUbPreMaxBlks())) &&
    al_bool((xaBeLeafUbNinsts(bs, 0n, nb, 0n) <= xaBeLeafUbPreMaxInsts()))
  );
}

export function xaBeLeafUbSizeOkP(f: unknown): unknown {
  const bs = xaAirFnBlocks(f);
  const nb = xaAirVNblks(bs);
  return (
    al_bool((nb <= xaBeLeafUbMaxBlks())) &&
    al_bool((xaBeLeafUbNinsts(bs, 0n, nb, 0n) <= xaBeLeafUbMaxInsts()))
  );
}

/** True when every C parameter type and the C return type are in the unified leaf signature gate (Section 3.1). */
export function xaBeLeafUbSigP(cps: unknown, cret: unknown): unknown {
  return (
    (al_equal(cret, "i64") ||
      al_equal(cret, "int") ||
      al_equal(cret, "u64") ||
      al_equal(cret, "i32") ||
      al_equal(cret, "u32") ||
      al_equal(cret, "bool") ||
      al_equal(cret, "void") ||
      al_equal(cret, "f64"))
      ? xaBeLeafUbCpsOkP(cps)
      : null
  );
}

export function xaBeLeafUbCpsOkP(cps: unknown): unknown {
  if ((cps === null)) {
    return true;
  } else if (al_truthy((() => {
    const ty = xaBeX64ParamFty(head(cps));
    return (
      al_equal(ty, "i64") ||
      (
        al_equal(ty, "int") ||
        (
          al_equal(ty, "u64") ||
          (
            al_equal(ty, "c-ptr") ||
            (al_equal(ty, "i32") || (al_equal(ty, "u32") || (al_equal(ty, "bool") || al_equal(ty, "f64"))))
          )
        )
      )
    );
  })())) {
    return xaBeLeafUbCpsOkP(tail(cps));
  } else {
    return null;
  }
}

/**
 * Collect non-entry `touched == false` blocks still holding an irreducible instruction, non-bail trap, or a NON_PRE
 * instruction (such as an un-witnessed slow-path division) that strictly dominates a remaining irreducible block.
 * Deepest non-entry `touched == false` strict dominator of any `touched == true` irreducible block in `ibs` (avoids
 * bailing a live fast-path `l.alloc` when a sibling slow arm holds `touched == true` irreducible code).
 */
export function xaBeLeafUbR8ncIdomScan(ref: unknown, an: unknown, ns: unknown, tch: unknown, ibs: unknown, best: unknown): unknown {
  if ((ns === null)) {
    if (al_truthy(best)) {
      return [best];
    } else {
      return null;
    }
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const bi = xaBeLeafIvBidx(an, bn);
    const hit = (
      al_truthy(bi)
        ? (
          (!tch.has(bn))
            ? (
              (!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))))
                ? xaBeLeafUbDomAnyTchP(ref, an, (an.get("idom") ?? null), bi, tch, ibs)
                : null
            )
            : null
        )
        : null
    );
    return xaBeLeafUbR8ncIdomScan(ref, an, tail(ns), tch, ibs, (al_truthy(hit) ? bn : best));
  }
}

export function xaBeLeafUbDomAnyTchP(ref: unknown, an: unknown, idom: unknown, bi: unknown, tch: unknown, ibs: unknown): unknown {
  if ((ibs === null)) {
    return null;
  } else {
    const ti = head(ibs);
    const tn = xaAirBlkName(xaAirVBlkAt(((an.get("cfg") ?? null).get("blks") ?? null), ti));
    if ((tch.has(tn) && (!(bi === ti)) && al_truthy(xaBeLeafIvDomP(idom, bi, ti)))) {
      return true;
    } else {
      return xaBeLeafUbDomAnyTchP(ref, an, idom, bi, tch, tail(ibs));
    }
  }
}

export function xaBeLeafUbR8ncCands(ref: unknown): unknown {
  const rt = xaBeLeafRwTouchedRes(ref);
  const ref0 = head(rt);
  const tch = tail(rt);
  const ra0 = xaBeLeafRwAn(ref0);
  const ref1 = head(ra0);
  const an = tail(ra0);
  const ord = (ref1.get("order") ?? null);
  const direct0 = (pairp(ord) ? xaBeLeafUbR8ncScan(ref1, tail(ord), tch, null) : null);
  const nonDef = xaBeLeafUbR8ncNondef(ref1, direct0, null);
  if (pairp(nonDef)) {
    return cons(ref1, nonDef);
  } else {
    const ibs = (al_eq(an, sym("fail")) ? null : xaBeLeafUbIrredBidxs(ref1, an, tail(ord), null));
    const doms = ((ibs === null) ? null : xaBeLeafUbR8ncDomScan(ref1, an, tail(ord), tch, ibs, null));
    const idoms = (
      (pairp(doms) || (ibs === null))
        ? null
        : xaBeLeafUbR8ncIdomScan(ref1, an, tail(ord), tch, ibs, null)
    );
    if (pairp(doms)) {
      return cons(ref1, doms);
    } else if (pairp(idoms)) {
      return cons(ref1, idoms);
    } else if (pairp(direct0)) {
      return cons(ref1, [head(reverse(direct0))]);
    } else {
      return cons(ref1, null);
    }
  }
}

export function xaBeLeafUbR8ncNondef(ref: unknown, bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    const b = xaBeLeafRwBlk(ref, head(bs));
    return xaBeLeafUbR8ncNondef(ref, tail(bs), ((al_truthy(b) && al_truthy(xaBeLeafUbDeferR8U64P(ref, b))) ? acc : cons(head(bs), acc)));
  }
}

export function xaBeLeafUbR8ncScan(ref: unknown, ns: unknown, tch: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const hit = (
      (!tch.has(bn))
        ? ((!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))) ? xaBeLeafRwHasIrredP(ref, b) : null)
        : null
    );
    return xaBeLeafUbR8ncScan(ref, tail(ns), tch, (al_truthy(hit) ? cons(bn, acc) : acc));
  }
}

export function xaBeLeafUbIrredBidxs(ref: unknown, an: unknown, ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const bi = xaBeLeafIvBidx(an, bn);
    return xaBeLeafUbIrredBidxs(ref, an, tail(ns), ((al_truthy(bi) && al_truthy(xaBeLeafRwHasIrredP(ref, b))) ? cons(bi, acc) : acc));
  }
}

export function xaBeLeafUbDomAnyP(idom: unknown, bi: unknown, ibs: unknown): unknown {
  if ((ibs === null)) {
    return null;
  } else if (((!(bi === head(ibs))) && al_truthy(xaBeLeafIvDomP(idom, bi, head(ibs))))) {
    return true;
  } else {
    return xaBeLeafUbDomAnyP(idom, bi, tail(ibs));
  }
}

export function xaBeLeafUbR8ncDomScan(ref: unknown, an: unknown, ns: unknown, tch: unknown, ibs: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const bi = xaBeLeafIvBidx(an, bn);
    const hit = (
      al_truthy(bi)
        ? (
          (!tch.has(bn))
            ? (
              (!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))))
                ? (
                  al_truthy(xaBeLeafRwNonpreBlkAtP(ref, an, bn, b))
                    ? xaBeLeafUbDomAnyP((an.get("idom") ?? null), bi, ibs)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xaBeLeafUbR8ncDomScan(ref, an, tail(ns), tch, ibs, (al_truthy(hit) ? cons(bn, acc) : acc));
  }
}

/** Scan non-entry blocks for `R8e` terminal cold-error candidates (`wr-touched[bn] == false`). */
export function xaBeLeafUbR8eScan(ref: unknown, ns: unknown, wt: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const hit = ((!wt.has(bn)) ? xaBeLeafRwR8eBlkOkP(ref, b) : null);
    return xaBeLeafUbR8eScan(ref, tail(ns), wt, (al_truthy(hit) ? cons(bn, acc) : acc));
  }
}

/**
 * True when any reachable block ends in a non-bail, non-`div0` `trap` terminator (triggers late `R8e` outlining
 * even when all instructions in the function are already leaf-admissible, e.g. bare `(trap bounds)` after a load).
 */
export function xaBeLeafUbHasR8eTrapP(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafRwR8eTrapP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafUbHasR8eTrapP(ref, tail(ns));
  }
}

/** Enqueue unvisited predecessor block names `prs` onto reverse-BFS worklist `wl` and visited map `vis`. */
// local
function xaBeLeafUbRevEnq(prs: unknown, wl: unknown, vis: unknown): unknown {
  if ((prs === null)) {
    return cons(wl, vis);
  } else if (vis.has(head(prs))) {
    return xaBeLeafUbRevEnq(tail(prs), wl, vis);
  } else {
    return xaBeLeafUbRevEnq(tail(prs), cons(head(prs), wl), mapPut(vis, head(prs), true));
  }
}

/** Reverse CFG BFS over `ref["preds"]` from seed list `wl`: returns map of every block that can reach a seed (`O(B+E)`). */
// local
function xaBeLeafUbRevBfs(ref: unknown, wl: unknown, vis: unknown): unknown {
  if ((wl === null)) {
    return vis;
  } else {
    const pr = (ref.get("preds") ?? null);
    const prs = (pr.has(head(wl)) ? mapKeys((pr.get(head(wl)) ?? null)) : null);
    const nx = xaBeLeafUbRevEnq(prs, tail(wl), vis);
    return xaBeLeafUbRevBfs(ref, head(nx), tail(nx));
  }
}

/** Single-pass scan collecting irreducible-op and `"lv-bce-fh"` seeds as `(list ir-wl ir-vis lv-wl lv-vis)`. */
// local
function xaBeLeafUbR8edgeSeeds(ref: unknown, ns: unknown, irWl: unknown, irVis: unknown, lvWl: unknown, lvVis: unknown): unknown {
  if ((ns === null)) {
    return [irWl, irVis, lvWl, lvVis];
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const isIr = (al_truthy(b) ? xaBeLeafRwHasIrredP(ref, b) : null);
    const isLv = (al_truthy(b) ? xaAirVHasAttrP(xaBeLeafRbAttrs(b), "lv-bce-fh") : null);
    return xaBeLeafUbR8edgeSeeds(ref, tail(ns), (al_truthy(isIr) ? cons(bn, irWl) : irWl), (al_truthy(isIr) ? mapPut(irVis, bn, true) : irVis), (al_truthy(isLv) ? cons(bn, lvWl) : lvWl), (al_truthy(isLv) ? mapPut(lvVis, bn, true) : lvVis));
  }
}

/** True when an `"lv-bce-fh"` fast loop header is reachable within `fuel` `jump`/`br` hops from `wl` (`O(1)`). */
// local
function xaBeLeafUbHasLvfhP(ref: unknown, wl: unknown, vis: unknown, fuel: unknown): unknown {
  if (((wl === null) || (fuel <= 0n))) {
    return null;
  } else {
    const bn = head(wl);
    const b = xaBeLeafRwBlk(ref, bn);
    if ((b === null)) {
      return xaBeLeafUbHasLvfhP(ref, tail(wl), vis, fuel);
    } else if (al_truthy(xaAirVHasAttrP(xaBeLeafRbAttrs(b), "lv-bce-fh"))) {
      return true;
    } else {
      const top = xaBeLeafRwTop(b);
      const nx = (
        (al_equal(top, "jump") || al_equal(top, "br"))
          ? xaBeLeafUbCanRetEnq(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tail(wl), vis)
          : cons(tail(wl), vis)
      );
      return xaBeLeafUbHasLvfhP(ref, head(nx), tail(nx), al_wrap((fuel - 1n)));
    }
  }
}

/** Check whether `R8edge` may bail PRE `br` arm `t-self` using precomputed `rir` and multi-source `rlv` (`O(1)`). */
// local
function xaBeLeafUbR8edgeArmP(ref: unknown, rir: unknown, rlv: unknown, tSelf: unknown, tSib: unknown): unknown {
  const tb = xaBeLeafRwBlk(ref, tSelf);
  if ((!(al_truthy(tb) &&
    rir.has(tSelf) &&
    (!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(tb)))) &&
    (!(al_truthy(xaAirVHasAttrP(xaBeLeafRbAttrs(tb), "lv-bce-fh"))))))) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaBeLeafRbAttrs(tb), "loop-header"))) {
    return true;
  } else if (((al_len(rlv) === 0n) || rlv.has(tSelf) || (!rlv.has(tSib)))) {
    return null;
  } else {
    return xaBeLeafUbHasLvfhP(ref, [tSib], mapPut(new Map(), tSib, true), 4n);
  }
}

/** Walk PRE `br` blocks in `ns` using precomputed `rir` and `rlv`, accumulating `(bn . slot)` `R8edge` candidates. */
// local
function xaBeLeafUbR8edgeWalk(ref: unknown, an: unknown, ns: unknown, tch: unknown, rir: unknown, rlv: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const ok = (
      al_truthy(b)
        ? (
          al_bool((!tch.has(bn))) &&
          (
            al_equal(xaBeLeafRwTop(b), "br") &&
            al_bool((!(al_truthy(xaBeLeafRwNonpreBlkAtP(ref, an, bn, b)))))
          )
        )
        : null
    );
    const ta = (al_truthy(ok) ? xaAirTermArgs(xaBeLeafRbTerm(b)) : null);
    const t1 = ((al_truthy(ok) && (xaListLen(ta) === 3n)) ? nth(1n, nth(1n, ta)) : null);
    const t2 = ((al_truthy(ok) && (xaListLen(ta) === 3n)) ? nth(1n, nth(2n, ta)) : null);
    const diff = (al_truthy(t1) ? (al_truthy(t2) ? al_bool((!(al_equal(t1, t2)))) : null) : null);
    const acc1 = (
      (al_truthy(diff) && al_truthy(xaBeLeafUbR8edgeArmP(ref, rir, rlv, t1, t2)))
        ? cons(cons(bn, 1n), acc)
        : acc
    );
    const acc2 = (
      (al_truthy(diff) && al_truthy(xaBeLeafUbR8edgeArmP(ref, rir, rlv, t2, t1)))
        ? cons(cons(bn, 2n), acc1)
        : acc1
    );
    return xaBeLeafUbR8edgeWalk(ref, an, tail(ns), tch, rir, rlv, acc2);
  }
}

/** Scan PRE `br` blocks for `R8edge` bailout candidates in strict `O(B+E+I)` via two multi-source reverse BFS passes. */
// local
function xaBeLeafUbR8edgeScan(ref: unknown, an: unknown, ns: unknown, tch: unknown, acc: unknown): unknown {
  const sd = xaBeLeafUbR8edgeSeeds(ref, ns, null, new Map(), null, new Map());
  const rir = xaBeLeafUbRevBfs(ref, nth(0n, sd), nth(1n, sd));
  if ((al_len(rir) === 0n)) {
    return null;
  } else {
    const rlv = xaBeLeafUbRevBfs(ref, nth(2n, sd), nth(3n, sd));
    return xaBeLeafUbR8edgeWalk(ref, an, ns, tch, rir, rlv, acc);
  }
}

/** Attempt each `(bn . slot)` `R8edge` candidate in `es` against state `s` until fuel runs out. */
// local
function xaBeLeafUbTryR8edge(s: unknown, rnd: unknown, es: unknown): unknown {
  if (((es === null) || (nth(3n, s) <= 0n))) {
    return s;
  } else {
    return xaBeLeafUbTryR8edge(xaBeLeafUbTry(s, [rnd, sym("r8edge"), head(head(es)), tail(head(es))]), rnd, tail(es));
  }
}

/**
 * Late `R8nc`/`R8e`/`R8ncro`/`R8edge` phase (up to `fuel` iterations): only runs after standard rounds stall with irreducible
 * ops or `R8e`-eligible non-`div0` traps remaining; priority order: (1) direct `touched == false` non-deferred `R8nc`,
 * (2) `wr-touched == false` terminal cold-error/trap blocks (`R8e`), (3) direct `wr-touched == false` non-deferred
 * `R8ncro` (so cold arms after a hot load bail directly without bailing any hot dominating load block),
 * (4) strict `touched == false` `R8nc` dominator/deferred fallback, (5) direct deferred `wr-touched == false` `R8ncro`
 * (never runs `dom-scan`, so hot dominating load blocks are not selected solely for dominating an irreducible block).
 */
export function xaBeLeafUbR8ncPhase(s: unknown, r: unknown, cap: unknown, fuel: unknown, usedP: unknown): unknown {
  const ref = nth(0n, s);
  const ord0 = (ref.get("order") ?? null);
  if (((fuel <= 0n) ||
    (nth(3n, s) <= 0n) ||
    (xaListLen(ord0) > xaBeLeafUbPreMaxBlks()) ||
    (al_truthy(xaBeLeafUbInstsOkP(ref, ord0)) && (!(al_truthy(xaBeLeafUbHasR8eTrapP(ref, ord0))))))) {
    return [s, r, usedP];
  } else {
    const rt = xaBeLeafRwTouchedRes(ref);
    const ref0 = head(rt);
    const tch = tail(rt);
    const ord = (ref0.get("order") ?? null);
    const d0 = (pairp(ord) ? xaBeLeafUbR8ncScan(ref0, tail(ord), tch, null) : null);
    const nd = xaBeLeafUbR8ncNondef(ref0, d0, null);
    const t1 = (
      pairp(nd)
        ? xaBeLeafUbTryEach([ref0, nth(1n, s), null, nth(3n, s)], al_wrap((r + 1n)), sym("r8nc"), nd)
        : null
    );
    if ((al_truthy(t1) && al_truthy(nth(2n, t1)))) {
      return xaBeLeafUbR8ncStep(t1, al_wrap((r + 1n)), cap, fuel);
    } else {
      const r0 = (al_truthy(t1) ? al_wrap((r + 1n)) : r);
      const s0 = (al_truthy(t1) ? t1 : [ref0, nth(1n, s), null, nth(3n, s)]);
      const re = xaBeLeafRwTouchedCore(nth(0n, s0), true);
      const rref = head(re);
      const wt = tail(re);
      const rord = (rref.get("order") ?? null);
      const es = (pairp(rord) ? xaBeLeafUbR8eScan(rref, tail(rord), wt, null) : null);
      const t2 = (
        pairp(es)
          ? xaBeLeafUbTryEach([rref, nth(1n, s0), null, nth(3n, s0)], al_wrap((r0 + 1n)), sym("r8e"), es)
          : null
      );
      if ((al_truthy(t2) && al_truthy(nth(2n, t2)))) {
        return xaBeLeafUbR8ncStep(t2, al_wrap((r0 + 1n)), cap, fuel);
      } else {
        const r1 = (al_truthy(t2) ? al_wrap((r0 + 1n)) : r0);
        const s1 = (al_truthy(t2) ? t2 : [rref, nth(1n, s0), null, nth(3n, s0)]);
        const re1 = xaBeLeafRwTouchedCore(nth(0n, s1), true);
        const rref1 = head(re1);
        const wt1 = tail(re1);
        const ro1 = (rref1.get("order") ?? null);
        const dr0 = (pairp(ro1) ? xaBeLeafUbR8ncScan(rref1, tail(ro1), wt1, null) : null);
        const ndr = xaBeLeafUbR8ncNondef(rref1, dr0, null);
        const t3 = (
          pairp(ndr)
            ? xaBeLeafUbTryEach([rref1, nth(1n, s1), null, nth(3n, s1)], al_wrap((r1 + 1n)), sym("r8ncro"), ndr)
            : null
        );
        if ((al_truthy(t3) && al_truthy(nth(2n, t3)))) {
          const res3 = xaBeLeafUbR8ncStepRo(t3, al_wrap((r1 + 1n)), cap, fuel);
          if (al_truthy(res3)) {
            return res3;
          } else {
            return [s1, r1, usedP];
          }
        } else {
          const r2 = (al_truthy(t3) ? al_wrap((r1 + 1n)) : r1);
          const s2 = (al_truthy(t3) ? t3 : [rref1, nth(1n, s1), null, nth(3n, s1)]);
          const rt2 = xaBeLeafRwTouchedRes(nth(0n, s2));
          const ra2 = xaBeLeafRwAn(head(rt2));
          const es2 = (
            al_eq(tail(ra2), sym("fail"))
              ? null
              : xaBeLeafUbR8edgeScan(head(ra2), tail(ra2), (head(ra2).get("order") ?? null), tail(rt2), null)
          );
          const t3b = (
            pairp(es2)
              ? xaBeLeafUbTryR8edge([head(ra2), nth(1n, s2), null, nth(3n, s2)], al_wrap((r2 + 1n)), es2)
              : null
          );
          if ((al_truthy(t3b) && al_truthy(nth(2n, t3b)))) {
            return xaBeLeafUbR8ncStep(t3b, al_wrap((r2 + 1n)), cap, fuel);
          } else {
            const r2b = (al_truthy(t3b) ? al_wrap((r2 + 1n)) : r2);
            const s2b = (al_truthy(t3b) ? t3b : [head(ra2), nth(1n, s2), null, nth(3n, s2)]);
            const rc = xaBeLeafUbR8ncCands(nth(0n, s2b));
            const cs = tail(rc);
            const t4 = (
              pairp(cs)
                ? xaBeLeafUbTryEach([head(rc), nth(1n, s2b), null, nth(3n, s2b)], al_wrap((r2b + 1n)), sym("r8nc"), cs)
                : null
            );
            if ((al_truthy(t4) && al_truthy(nth(2n, t4)))) {
              return xaBeLeafUbR8ncStep(t4, al_wrap((r2b + 1n)), cap, fuel);
            } else {
              const r3 = (al_truthy(t4) ? al_wrap((r2b + 1n)) : r2b);
              const s3 = (al_truthy(t4) ? t4 : [head(rc), nth(1n, s2b), null, nth(3n, s2b)]);
              const re2 = xaBeLeafRwTouchedCore(nth(0n, s3), true);
              const rref2 = head(re2);
              const wt2 = tail(re2);
              const ro2 = (rref2.get("order") ?? null);
              const cs2 = (pairp(ro2) ? xaBeLeafUbR8ncScan(rref2, tail(ro2), wt2, null) : null);
              const t5 = (
                pairp(cs2)
                  ? xaBeLeafUbTryEach([rref2, nth(1n, s3), null, nth(3n, s3)], al_wrap((r3 + 1n)), sym("r8ncro"), cs2)
                  : null
              );
              if ((al_truthy(t5) && al_truthy(nth(2n, t5)))) {
                const res5 = xaBeLeafUbR8ncStepRo(t5, al_wrap((r3 + 1n)), cap, fuel);
                if (al_truthy(res5)) {
                  return res5;
                } else {
                  return [s3, r3, usedP];
                }
              } else {
                return [
                  (al_truthy(t5) ? t5 : [rref2, nth(1n, s3), null, nth(3n, s3)]),
                  (al_truthy(t5) ? al_wrap((r3 + 1n)) : r3),
                  usedP
                ];
              }
            }
          }
        }
      }
    }
  }
}

/** Resume standard unbox rounds after a successful `R8nc`/`R8e` step and recurse with `fuel - 1`. */
export function xaBeLeafUbR8ncStep(s1: unknown, r1: unknown, cap: unknown, fuel: unknown): unknown {
  const rr = xaBeLeafUbRounds(s1, al_wrap((r1 + 1n)), al_wrap((r1 + 16n)), xaBeLeafUbIrredCount(nth(0n, s1)));
  return xaBeLeafUbR8ncPhase(head(rr), tail(rr), cap, al_wrap((fuel - 1n)), true);
}

/**
 * Same as `xa-be-leaf-ub-r8nc-step` for `R8ncro`, verifying across resumed rounds AND subsequent late steps that no
 * excluded `div0`/`rt_div_zero`/scalar-FFI block recorded in `"r8ncro-excl"` was transitively pruned.
 */
export function xaBeLeafUbR8ncStepRo(s1: unknown, r1: unknown, cap: unknown, fuel: unknown): unknown {
  const rr = xaBeLeafUbRounds(s1, al_wrap((r1 + 1n)), al_wrap((r1 + 16n)), xaBeLeafUbIrredCount(nth(0n, s1)));
  const s2 = head(rr);
  if (al_truthy(xaBeLeafRwExclMissingP(nth(0n, s2), ((nth(0n, s2)).get("r8ncro-excl") ?? null)))) {
    return null;
  } else {
    const res = xaBeLeafUbR8ncPhase(s2, tail(rr), cap, al_wrap((fuel - 1n)), true);
    if (al_truthy(xaBeLeafRwExclMissingP(nth(0n, nth(0n, res)), ((nth(0n, nth(0n, res))).get("r8ncro-excl") ?? null)))) {
      return null;
    } else {
      return res;
    }
  }
}

/**
 * Search-only profitability gate for `R8nc`-assisted clones: rejects degenerate error-only stubs that ONLY return
 * negative error constants/phis with zero return-reaching foreign memory ops and zero non-negative fast-path returns.
 */
export function xaBeLeafUbR8ncProfitableP(ref: unknown): unknown {
  return al_or(
    xaBeLeafUbHasRetMemOpP(ref, (ref.get("order") ?? null)),
    () => (() => {
      const ra = xaBeLeafRwAn(ref);
      const an = tail(ra);
      return (
        (!(al_eq(an, sym("fail"))))
          ? xaBeLeafUbHasGoodRetP(head(ra), an, (ref.get("order") ?? null), null)
          : null
      );
    })()
  );
}

/** True when at least one `ret` block is reachable in the CFG from block `bn` (rejects dead-load-then-always-bail stubs). */
export function xaBeLeafUbCanRetP(ref: unknown, bn: unknown): unknown {
  return xaBeLeafUbCanRetWl(ref, [bn], mapPut(new Map(), bn, true));
}

export function xaBeLeafUbCanRetWl(ref: unknown, wl: unknown, vis: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const bn = head(wl);
    const b = xaBeLeafRwBlk(ref, bn);
    if ((b === null)) {
      return xaBeLeafUbCanRetWl(ref, tail(wl), vis);
    } else if (al_equal(xaBeLeafRwTop(b), "ret")) {
      return true;
    } else {
      const nx = xaBeLeafUbCanRetEnq(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tail(wl), vis);
      return xaBeLeafUbCanRetWl(ref, head(nx), tail(nx));
    }
  }
}

export function xaBeLeafUbCanRetEnq(rs: unknown, wl: unknown, vis: unknown): unknown {
  if ((rs === null)) {
    return cons(wl, vis);
  } else {
    const t1 = nth(1n, head(rs));
    return xaBeLeafUbCanRetEnq(tail(rs), (vis.has(t1) ? wl : cons(t1, wl)), mapPut(vis, t1, true));
  }
}

export function xaBeLeafUbHasRetMemOpP(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if ((al_truthy(xaBeLeafUbIsMemP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns))))) &&
    al_truthy(xaBeLeafUbCanRetP(ref, head(ns))))) {
    return true;
  } else {
    return xaBeLeafUbHasRetMemOpP(ref, tail(ns));
  }
}

export function xaBeLeafUbHasMemOpP(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafUbIsMemP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafUbHasMemOpP(ref, tail(ns));
  }
}

export function xaBeLeafUbIsMemP(is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_truthy((() => {
    const o = xaBeLeafRwOp(head(is));
    return (
      al_equal(o, "l.load") ||
      (
        al_equal(o, "l.loadx") ||
        (al_equal(o, "l.store") || (al_equal(o, "l.storex") || al_equal(o, "l.memcpy")))
      )
    );
  })())) {
    return true;
  } else {
    return xaBeLeafUbIsMemP(tail(is));
  }
}

export function xaBeLeafUbHasGoodRetP(ref: unknown, an: unknown, ns: unknown, seenNonneg: unknown): unknown {
  if ((ns === null)) {
    return al_bool((xaListLen(seenNonneg) >= 2n));
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const ta = (al_equal(xaBeLeafRwTop(b), "ret") ? xaAirTermArgs(xaBeLeafRbTerm(b)) : null);
    const o = (pairp(ta) ? head(ta) : null);
    if ((o === null)) {
      return xaBeLeafUbHasGoodRetP(ref, an, tail(ns), seenNonneg);
    } else if ((pairp(o) && al_eq(head(o), sym("var")))) {
      if ((xaBeLeafIvHi(xaBeLeafRwAv(an, bn, o)) >= 0n)) {
        return true;
      } else {
        return xaBeLeafUbHasGoodRetP(ref, an, tail(ns), seenNonneg);
      }
    } else if ((pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1n, o)) && (nth(1n, o) >= 0n))) {
      return xaBeLeafUbHasGoodRetP(ref, an, tail(ns), (al_truthy(member(nth(1n, o), seenNonneg)) ? seenNonneg : cons(nth(1n, o), seenNonneg)));
    } else {
      return xaBeLeafUbHasGoodRetP(ref, an, tail(ns), seenNonneg);
    }
  }
}

/** Run the unboxer search on fn-pre with optional packed module data `mdata`: `(lfn-unpriv script ref)` or nil. */
export function xaBeLeafUbSearchData(fnPre: unknown, cps: unknown, cret: unknown, mdata: unknown): unknown {
  return xaBeLeafUbSearchDataOpt(fnPre, cps, cret, mdata, true);
}

/**
 * The unboxer search with the untagging passes enabled only when untag-p: t tries both untagging variants, 'base
 * only the base variant (R11p, R16, R12, R13, no loop-raw R14 / R12g), nil none.
 */
export function xaBeLeafUbSearchDataOpt(fnPre: unknown, cps: unknown, cret: unknown, mdata: unknown, untagP: unknown): unknown {
  const bs = xaAirFnBlocks(fnPre);
  const nb0 = xaAirVNblks(bs);
  const ni0 = xaBeLeafUbNinsts(bs, 0n, nb0, 0n);
  const budget = al_wrap((1024n + al_wrap((12n * al_wrap((nb0 + ni0))))));
  const ref0 = mapPut(mapPut(xaBeLeafRwOfFnEx(
    fnPre,
    cps,
    cret,
    [
      sym("bigs-ro"),
      xaBeLeafMdBigs(mdata),
      xaBeLeafMdRo(mdata),
      al_bool(xaBeLeafMdRoVdm(mdata).has("__leaf_crc32c_t0")),
      ((vecp(mdata) && (al_len(mdata) >= 6n)) ? al_vec_ref(mdata, 5n) : new Map())
    ]
  ), "no-untag", al_bool((!al_truthy(untagP)))), "no-loopraw", al_eq(untagP, sym("base")));
  const s0 = xaBeLeafUbPhase0([ref0, null, null, budget]);
  const cap = xaBeLeafIvMin(64n, al_wrap((xaListLen(((nth(0n, s0)).get("order") ?? null)) + 8n)));
  const rr0 = xaBeLeafUbRounds(s0, 1n, cap, xaBeLeafUbIrredCount(nth(0n, s0)));
  const nc = (
    ((nth(3n, head(rr0)) > 0n) &&
      al_truthy((() => {
        const r0 = nth(0n, head(rr0));
        const o0 = ((nth(0n, head(rr0))).get("order") ?? null);
        return ((!(al_truthy(xaBeLeafUbInstsOkP(r0, o0)))) ? true : xaBeLeafUbHasR8eTrapP(r0, o0));
      })()))
      ? xaBeLeafUbR8ncPhase(head(rr0), tail(rr0), cap, 8n, null)
      : [head(rr0), tail(rr0), null]
  );
  const sNc = nth(0n, nc);
  const rNc = nth(1n, nc);
  const usedNc = nth(2n, nc);
  const sm = (
    ((nth(3n, sNc) > 0n) &&
      (xaListLen(((nth(0n, sNc)).get("order") ?? null)) > xaBeLeafUbMaxBlks()))
      ? xaBeLeafUbMerge(sNc, al_wrap((rNc + 1n)), 16n)
      : sNc
  );
  const s1 = (
    ((nth(3n, sm) <= 0n) || (xaListLen(((nth(0n, sm)).get("order") ?? null)) > xaBeLeafUbMaxBlks()))
      ? sm
      : xaBeLeafUbFinish(sm, al_wrap((rNc + 2n)), usedNc)
  );
  const out = xaBeLeafUbSearchOut(s1, usedNc);
  if ((al_truthy(out) &&
    al_truthy(xaBeLeafUbRuleInP(nth(1n, out), sym("r14"))) &&
    (xaListLen(s1) > 4n))) {
    return [nth(0n, out), nth(1n, out), nth(2n, out), xaBeLeafUbSearchOut(nth(4n, s1), usedNc)];
  } else {
    return out;
  }
}

/** Final checks of a finished search state: `(u script ref)` or nil. */
export function xaBeLeafUbSearchOut(s1: unknown, usedNc: unknown): unknown {
  const ref = nth(0n, s1);
  if (((nth(3n, s1) > 0n) &&
    (xaListLen((ref.get("order") ?? null)) <= xaBeLeafUbMaxBlks()) &&
    ((!al_truthy(usedNc)) || al_truthy(xaBeLeafUbR8ncProfitableP(ref))) &&
    al_truthy(xaBeLeafUbFinalOkP(ref)))) {
    const u = xaBeLeafUbMkUnpriv(ref);
    if (al_truthy(xaBeLeafUbSizeOkP(u))) {
      return [u, reverse(nth(1n, s1)), ref];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Unified AIR-L leaf pipeline (Section 3.1 Steps 2-4) with optional packed module data `mdata`:
 * returns `(lfn lfn-unpriv script tags wits)` with `lfn = lfn-unpriv + ("no-tc" "noguard")` and the tags and per-division
 * witnesses re-derived by the validator's replay, or nil to decline cleanly.
 */
export function xaBeLeafUnifyData(fn: unknown, cps: unknown, cret: unknown, mdata: unknown): unknown {
  return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, true);
}

/**
 * The unified pipeline with the untagging passes enabled only when untag-p (t, 'base or nil, as in
 * `xa-be-leaf-ub-search-data-opt`). A search whose clone the unprivileged verifier or the replay rejects is redone
 * with the base variant when it carried a loop-raw R14 step, and otherwise without untagging (the drivers likewise
 * retry when an untagged clone declines in the backend), so untagging never costs an export its leaf.
 */
export function xaBeLeafUnifyDataOpt(fn: unknown, cps: unknown, cret: unknown, mdata: unknown, untagP: unknown): unknown {
  if (((!(al_truthy(xaBeLeafUbSigP(cps, cret)))) ||
    (!(xaListLen(xaAirFnParams(fn)) === xaListLen(cps))) ||
    (!al_truthy(xaBeLeafUbPreSizeOkP(fn))) ||
    (!(al_truthy(xaBeLeafUbVerifyAirDmP(fn, xaBeLeafMdVdm(mdata), null)))))) {
    return null;
  } else {
    const sr = xaBeLeafUbSearchDataOpt(fn, cps, cret, mdata, untagP);
    const pre = (
      (al_truthy(sr) && pairp(nth(3n, sr)))
        ? xaBeLeafUbSharedPre(fn, cps, cret, mdata, nth(1n, sr), nth(1n, nth(3n, sr)))
        : null
    );
    const r = (al_truthy(sr) ? xaBeLeafUnifyCheck(fn, sr, cps, cret, mdata, pre) : null);
    if (pairp(r)) {
      if (al_truthy(nth(3n, sr))) {
        return xaAppendFast(r, [xaBeLeafUnifyCheck(fn, nth(3n, sr), cps, cret, mdata, pre)]);
      } else {
        return r;
      }
    } else if (al_eq(r, sym("bad"))) {
      return null;
    } else if ((al_truthy(sr) && al_eq(untagP, true) && al_truthy(xaBeLeafUbRuleInP(nth(1n, sr), sym("r14"))))) {
      return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, sym("base"));
    } else if ((al_truthy(sr) && al_truthy(untagP) && al_truthy(xaBeLeafUbUntagScriptP(nth(1n, sr))))) {
      return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, null);
    } else {
      return null;
    }
  }
}

/**
 * Shared prefix replay `(k . ref-k)` of scripts a and b: k their common prefix length and ref-k the replay of those
 * steps from fn ('fail when the prefix fails), so the loop-raw and base results each replay only their own suffix.
 */
export function xaBeLeafUbSharedPre(fn: unknown, cps: unknown, cret: unknown, mdata: unknown, a: unknown, b: unknown): unknown {
  const k = xaBeLeafUbCommonLen(a, b, 0n);
  return cons(
    k,
    xaBeLeafUbReplayN(xaBeLeafRwOfFnEx(
      fn,
      cps,
      cret,
      [
        sym("bigs-ro"),
        xaBeLeafMdBigs(mdata),
        xaBeLeafMdRo(mdata),
        al_bool(xaBeLeafMdRoVdm(mdata).has("__leaf_crc32c_t0")),
        ((vecp(mdata) && (al_len(mdata) >= 6n)) ? al_vec_ref(mdata, 5n) : new Map())
      ]
    ), a, k)
  );
}

/** Length of the common prefix of step lists a and b. */
export function xaBeLeafUbCommonLen(a: unknown, b: unknown, k: unknown): unknown {
  if ((pairp(a) && pairp(b) && al_equal(head(a), head(b)))) {
    return xaBeLeafUbCommonLen(tail(a), tail(b), al_wrap((k + 1n)));
  } else {
    return k;
  }
}

/** Replay the first n steps of steps on ref: the resulting ref, or 'fail (enforcing `"r8ncro-excl"` across prefixes). */
export function xaBeLeafUbReplayN(ref: unknown, steps: unknown, n: unknown): unknown {
  if (al_truthy(xaBeLeafRwExclMissingP(ref, (ref.get("r8ncro-excl") ?? null)))) {
    return sym("fail");
  } else if (((n <= 0n) || (steps === null))) {
    return ref;
  } else {
    const r = xaBeLeafUbStep(ref, head(steps));
    if (al_eq(r, sym("fail"))) {
      return sym("fail");
    } else {
      return xaBeLeafUbReplayN(r, tail(steps), al_wrap((n - 1n)));
    }
  }
}

/** steps without its first n elements. */
export function xaBeLeafUbDrop(steps: unknown, n: unknown): unknown {
  if (((n <= 0n) || (steps === null))) {
    return steps;
  } else {
    return xaBeLeafUbDrop(tail(steps), al_wrap((n - 1n)));
  }
}

/**
 * Verify and replay one search result sr `(u script ref ...)`: `(lfn u script tags wits)`, nil when the unprivileged
 * verifier or the replay rejects it, or 'bad when only the final attribute check fails. pre is the shared prefix
 * replay of `xa-be-leaf-ub-verify-fn-ref-from` (or nil).
 */
export function xaBeLeafUnifyCheck(fn: unknown, sr: unknown, cps: unknown, cret: unknown, mdata: unknown, pre: unknown): unknown {
  const vref = (
    (al_truthy(sr) && al_truthy(xaBeLeafUbVerifyAirDmP(nth(0n, sr), xaBeLeafMdRoVdm(mdata), true)))
      ? xaBeLeafUbVerifyFnRefFrom(fn, nth(0n, sr), cps, cret, nth(1n, sr), mdata, pre)
      : null
  );
  if ((vref === null)) {
    return null;
  } else {
    const u = nth(0n, sr);
    const lfn = xaAirMkFn(
      xaAirFnName(u),
      xaAirFnParams(u),
      xaAirFnRets(u),
      xaAirFnEffects(u),
      xaAirFnCaps(u),
      xaAirFnBlocks(u),
      xaAirFnValtbl(u),
      xaAirFnValord(u),
      xaAirFnBlkidx(u),
      xaAppendFast(xaAirFnAttrs(u), ["no-tc", "noguard"])
    );
    if (al_truthy(xaBeLeafUbAttrsDeltaP(lfn, u))) {
      const w0 = xaBeLeafUbWits(u, (vref.get("nz") ?? null));
      const r8eb = (vref.get("ro-err-blks") ?? null);
      return [
        lfn,
        u,
        nth(1n, sr),
        (vref.get("tags") ?? null),
        ((mapp(r8eb) && (al_len(r8eb) > 0n)) ? cons(cons(sym("ro-err"), r8eb), w0) : w0)
      ];
    } else {
      return sym("bad");
    }
  }
}

export function xaBeLeafUnify(fn: unknown, cps: unknown, cret: unknown): unknown {
  return xaBeLeafUnifyData(fn, cps, cret, null);
}

/** `lfn` differs from `lfn-unpriv` in exactly the two function attributes `"no-tc"` and `"noguard"` and nothing else. */
export function xaBeLeafUbAttrsDeltaP(lfn: unknown, u: unknown): unknown {
  return (
    al_equal(xaAirFnAttrs(lfn), xaAppendFast(xaAirFnAttrs(u), ["no-tc", "noguard"])) &&
    (
      al_bool((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(u), "no-tc"))))) &&
      (
        al_bool((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(u), "noguard"))))) &&
        (
          al_equal(xaAirFnParams(lfn), xaAirFnParams(u)) &&
          (
            al_equal(xaAirFnRets(lfn), xaAirFnRets(u)) &&
            (
              al_eq(xaAirFnBlocks(lfn), xaAirFnBlocks(u)) &&
              (al_equal(xaAirFnEffects(lfn), xaAirFnEffects(u)) && al_equal(xaAirFnCaps(lfn), xaAirFnCaps(u)))
            )
          )
        )
      )
    )
  );
}

/** True when AIR function f contains a `(trap "leaf_bail")` terminator. */
export function xaBeLeafFnHasBailP(f: unknown): unknown {
  return xaBeLeafFnBailBlks(xaAirFnBlocks(f), 0n);
}

export function xaBeLeafFnBailBlks(bs: unknown, i: unknown): unknown {
  if ((i >= xaAirVNblks(bs))) {
    return null;
  } else if (al_truthy(xaBeLeafRwBailTermP(xaAirBlkTerm(xaAirVBlkAt(bs, i))))) {
    return true;
  } else {
    return xaBeLeafFnBailBlks(bs, al_wrap((i + 1n)));
  }
}

/** Representation tags of the C parameters in order, from the unified result's tag map. */
export function xaBeLeafUbTagList(fps: unknown, m: unknown): unknown {
  return xaBeLeafUbTagListAcc(fps, m, null);
}

export function xaBeLeafUbTagListAcc(fps: unknown, m: unknown, acc: unknown): unknown {
  if ((fps === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafUbTagListAcc(tail(fps), m, cons((m.get(xaAirVParamName(head(fps))) ?? null), acc));
  }
}

/**
 * Backend entry: the unified clone `(lfn . tags)` (tags in C parameter order) of export fn, or nil. These f64 entries
 * compile one clone with no machine-level variant choice, so they use the base untagging variant.
 */
export function xaBeLeafUnboxAirTags(fn: unknown, params: unknown, retTy: unknown): unknown {
  const r = xaBeLeafUnifyDataOpt(fn, params, retTy, null, sym("base"));
  if ((r === null)) {
    return null;
  } else {
    return cons(nth(0n, r), xaBeLeafUbTagList(xaAirFnParams(fn), nth(3n, r)));
  }
}

/**
 * Unified AIR-L leaf pipeline with optional Wave 4A-2 helper splicing (Section 3.1 Step 2) and module static data:
 * when fn contains direct module-local calls/tailcalls, splices the acyclic helper DAG from fn-map into `fn-pre`
 * first, then runs Step 3-4.
 */
export function xaBeLeafUnifyModData(fn: unknown, fnMap: unknown, cps: unknown, cret: unknown, mdata: unknown): unknown {
  return xaBeLeafUnifyModDataOpt(fn, fnMap, cps, cret, mdata, true);
}

/** The same with the untagging passes enabled only when untag-p. */
export function xaBeLeafUnifyModDataOpt(fn: unknown, fnMap: unknown, cps: unknown, cret: unknown, mdata: unknown, untagP: unknown): unknown {
  const fnPre = xaBeLeafSpliceHelpers(fn, fnMap);
  if ((fnPre === null)) {
    return null;
  } else {
    return xaBeLeafUnifyDataOpt(fnPre, cps, cret, mdata, untagP);
  }
}

/** Backend entry of the unified clone drivers with optional helper splicing and module static data: `(lfn tags wits)` or nil. */
export function xaBeLeafUnboxAirWitsModData(fn: unknown, fnMap: unknown, params: unknown, retTy: unknown, mdata: unknown): unknown {
  return xaBeLeafUnboxAirWitsModDataOpt(fn, fnMap, params, retTy, mdata, true);
}

/**
 * The same with the untagging passes enabled only when untag-p: `(lfn tags wits retry)`, retry non-nil when the
 * replayed script applied an untagging step (R11p, R16, R12, R13), so a backend decline of this clone is retried without
 * them (a clone that qualifies is never compiled twice); retry is 'r9g when the script also has a guarded W2 injection
 * (R9g), the one way untagging can add a bailout and so turn a Tier-1 clone into a Tier-2 one, and 'loopraw when it
 * has a loop-raw R14 step, so the driver also compiles the base variant and keeps the better machine code.
 */
export function xaBeLeafUnboxAirWitsModDataOpt(fn: unknown, fnMap: unknown, params: unknown, retTy: unknown, mdata: unknown, untagP: unknown): unknown {
  const r = xaBeLeafUnifyModDataOpt(fn, fnMap, params, retTy, mdata, untagP);
  return xaBeLeafUnboxWitsOf(fn, r);
}

/**
 * Driver view `(lfn tags wits retry [base])` of a unified result r (nil passes through); base is the driver view of the
 * base-variant result r carries as its sixth element, when present.
 */
export function xaBeLeafUnboxWitsOf(fn: unknown, r: unknown): unknown {
  if ((r === null)) {
    return null;
  } else {
    return xaAppendFast(
      xaBeLeafUnboxWits1(fn, r),
      (pairp(nth(5n, r)) ? [xaBeLeafUnboxWits1(fn, nth(5n, r))] : null)
    );
  }
}

/** Driver view `(lfn tags wits retry)` of one unified result r. */
export function xaBeLeafUnboxWits1(fn: unknown, r: unknown): unknown {
  return [
    nth(0n, r),
    xaBeLeafUbTagList(xaAirFnParams(fn), nth(3n, r)),
    nth(4n, r),
    ((!(al_truthy(xaBeLeafUbUntagScriptP(nth(2n, r))))) ? null : (al_truthy(xaBeLeafUbRuleInP(nth(2n, r), sym("r14"))) ? sym("loopraw") : (al_truthy(xaBeLeafUbRuleInP(nth(2n, r), sym("r9g"))) ? sym("r9g") : true)))
  ];
}

/**
 * Retry marker of a driver attempt on driver view u: `('loopraw . base-view)` for a loop-raw clone (base-view the
 * precomputed base-variant view, or nil to recompute it), else u's retry (nil, t or 'r9g).
 */
export function xaBeLeafURetry(u: unknown): unknown {
  if ((!pairp(u))) {
    return null;
  } else if (al_eq(nth(3n, u), sym("loopraw"))) {
    return cons(sym("loopraw"), nth(4n, u));
  } else {
    return nth(3n, u);
  }
}

/** True when retry marker m names a loop-raw clone. */
export function xaBeLeafLooprawRetryP(m: unknown): unknown {
  return (pairp(m) && al_eq(head(m), sym("loopraw")));
}

/**
 * Machine-level choice between a loop-raw clone a and the base-variant clone b (each `#(leaf-clone fast desc tier
 * ...)`, or a non-vector for a decline): a only when it is a clone of no higher tier whose fast body has a strictly
 * lower loop-weighted machine cost (`xa-be-leaf-mc-cost`), so the loop-raw variant never makes an export worse.
 * Target td with the test-only `"leaf-force-loopraw"` tag keeps any loop-raw clone a (live tests of rejected clones).
 */
export function xaBeLeafPickLooprawTd(a: unknown, b: unknown, td: unknown): unknown {
  if ((vecp(a) && pairp(td) && al_truthy(xaTgtImplHasP(nth(7n, td), "leaf-force-loopraw")))) {
    return a;
  } else {
    return xaBeLeafPickLoopraw(a, b);
  }
}

export function xaBeLeafPickLoopraw(a: unknown, b: unknown): unknown {
  if ((!vecp(a))) {
    return b;
  } else if ((!vecp(b))) {
    return a;
  } else if (((al_vec_ref(a, 3n) <= al_vec_ref(b, 3n)) &&
    (xaBeLeafMcCost(al_vec_ref(a, 1n)) < xaBeLeafMcCost(al_vec_ref(b, 1n))))) {
    return a;
  } else {
    return b;
  }
}

/**
 * Loop-weighted machine cost of a fast body (x86-64 or AArch64 instruction list): every instruction counts 1 and 16
 * inside a loop, a span from a label to a later branch back to it (labels are `(0 name)` or `(lbl name)` items).
 */
export function xaBeLeafMcCost(is: unknown): unknown {
  const v = xaAirListToVec(is);
  return xaBeLeafMcCostAt(v, 0n, al_len(v), xaBeLeafMcLoops(v, 0n, al_len(v), new Map(), null), 0n);
}

/** True when instruction x is a label item. */
export function xaBeLeafMcLblP(x: unknown): unknown {
  return (
    pairp(x) &&
    (
      (al_equal(head(x), 0n) || al_eq(head(x), sym("lbl"))) &&
      (pairp(tail(x)) && stringp(nth(1n, x)))
    )
  );
}

/** Loop spans `(start . end)` of v: a non-label item at i whose last operand names a label already seen at j < i. */
export function xaBeLeafMcLoops(v: unknown, i: unknown, n: unknown, seen: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const x = al_vec_ref(v, i);
    const lp = xaBeLeafMcLblP(x);
    const tl = ((pairp(x) && (!al_truthy(lp))) ? xaBeLeafMcLast(x) : null);
    const j = (stringp(tl) ? (seen.get(tl) ?? null) : null);
    return xaBeLeafMcLoops(v, al_wrap((i + 1n)), n, (al_truthy(lp) ? mapPut(seen, nth(1n, x), i) : seen), ((j === null) ? acc : cons(cons(j, i), acc)));
  }
}

/** Last element of list x. */
export function xaBeLeafMcLast(x: unknown): unknown {
  if ((tail(x) === null)) {
    return head(x);
  } else {
    return xaBeLeafMcLast(tail(x));
  }
}

/** Sum of item costs of v from i: labels 0, items inside a loop span 16, others 1. */
export function xaBeLeafMcCostAt(v: unknown, i: unknown, n: unknown, spans: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeLeafMcCostAt(v, al_wrap((i + 1n)), n, spans, al_wrap((acc + (al_truthy(xaBeLeafMcLblP(al_vec_ref(v, i))) ? 0n : (al_truthy(xaBeLeafMcInSpanP(i, spans)) ? 16n : 1n)))));
  }
}

/** True when position i lies in one of spans. */
export function xaBeLeafMcInSpanP(i: unknown, spans: unknown): unknown {
  if ((spans === null)) {
    return null;
  } else if (((i >= head(head(spans))) && (i <= tail(head(spans))))) {
    return true;
  } else {
    return xaBeLeafMcInSpanP(i, tail(spans));
  }
}

/** True when script sc holds a step of rule. */
export function xaBeLeafUbRuleInP(sc: unknown, rule: unknown): unknown {
  if ((sc === null)) {
    return null;
  } else if (al_eq(nth(1n, head(sc)), rule)) {
    return true;
  } else {
    return xaBeLeafUbRuleInP(tail(sc), rule);
  }
}

/** True when script sc holds an R11p, R12 or R13 step. */
export function xaBeLeafUbUntagScriptP(sc: unknown): unknown {
  if ((sc === null)) {
    return null;
  } else if (al_truthy((() => {
    switch (nth(1n, head(sc))) {
      case sym("r11p"):
      case sym("r12"):
      case sym("r12g"):
      case sym("r13"):
      case sym("r14"):
      case sym("r16"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return true;
  } else {
    return xaBeLeafUbUntagScriptP(tail(sc));
  }
}

/** True when tags only use the representations the shared legacy (freestanding) leaf entries pack identically. */
export function xaBeLeafLegacyTagsP(tags: unknown): unknown {
  if ((tags === null)) {
    return true;
  } else if (al_truthy((() => {
    const tg = head(tags);
    return (
      al_equal(tg, "tagged-61-signed") ||
      (
        al_equal(tg, "tagged-60-unsigned") ||
        (al_equal(tg, "raw-i32") || (al_equal(tg, "raw-u32") || al_equal(tg, "raw-f64")))
      )
    );
  })())) {
    return xaBeLeafLegacyTagsP(tail(tags));
  } else {
    return null;
  }
}

/**
 * Entry-packing view of C parameters under representation tags: `raw-u64-mod` -> "leaf-raw64" (no check, raw
 * register), `raw-bool` -> "leaf-rawbool" (`zext(low8 != 0)`), `tagged-56-ptr` -> "leaf-ptr56" (`x >> 56 == 0`, `shl 3`),
 * `raw-ptr56` -> "leaf-rawptr56" (`x >> 56 == 0`, raw register); every other parameter keeps its C type.
 */
export function xaBeLeafEntryParams(params: unknown, tags: unknown): unknown {
  return xaBeLeafEntryParamsAcc(params, tags, null);
}

export function xaBeLeafEntryParamsAcc(params: unknown, tags: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const tg = (pairp(tags) ? head(tags) : null);
    const nm = (pairp(head(params)) ? head(head(params)) : "p");
    return xaBeLeafEntryParamsAcc(tail(params), (pairp(tags) ? tail(tags) : null), cons(
      (al_equal(tg, "raw-u64-mod") ? cons(nm, "leaf-raw64") : (al_equal(tg, "raw-bool") ? cons(nm, "leaf-rawbool") : (al_equal(tg, "tagged-56-ptr") ? cons(nm, "leaf-ptr56") : (al_equal(tg, "raw-ptr56") ? cons(nm, "leaf-rawptr56") : head(params))))),
      acc
    ));
  }
}

/** True when entry-packed parameter type fty holds a tagged fixnum after packing. */
export function xaBeLeafTaggedFtyP(fty: unknown): unknown {
  return al_or(xaBeX64LeafIntFtyP(fty), () => al_equal(fty, "leaf-ptr56"));
}

/** MIR return-conversion selector of a unified clone: none (`"raw"`) for the uniform `i64`, `"f64"` for `f64`. */
export function xaBeLeafCloneRetTy(lfn: unknown): unknown {
  if (al_equal(xaAirFnRets(lfn), ["f64"])) {
    return "f64";
  } else {
    return "raw";
  }
}

