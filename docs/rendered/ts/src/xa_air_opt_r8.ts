// [Alien pure view (ts) | 213 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`. */
// local
function xaAirR22SeedS61Ps(ps: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    const p = head(ps);
    const nm = xaAirVParamName(p);
    const ty = al_str(xaAirVParamType(p));
    const rg = xaAirR18rfRangeFact(xaAirVParamFacts(p));
    return xaAirR22SeedS61Ps(tail(ps), (
      (al_equal(ty, "i64") &&
        pairp(rg) &&
        (head(rg) >= -1152921504606846976n) &&
        (tail(rg) <= 1152921504606846975n))
        ? mapPut(m, nm, true)
        : m
    ));
  }
}

/** Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`). */
// local
function xaAirR22S61Iv(iv: readonly unknown[], i: bigint, n: bigint, vt: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    const ok = (
      pairp(ds)
        ? (
          (tail(ds) === null)
            ? (
              al_equal(al_str(xaAirVParamType(head(ds))), "i64")
                ? (
                  (xaListLen(as) === 2n)
                    ? al_or(
                      (
                        al_equal(op, "l.sar")
                          ? (
                            al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i"))
                              ? (
                                al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, as))))
                                  ? (al_bool((xaAirVOpArg1(nth(1n, as)) >= 3n)) && al_bool((xaAirVOpArg1(nth(1n, as)) <= 63n)))
                                  : null
                              )
                              : null
                          )
                          : null
                      ),
                      () => (
                        (al_equal(op, "l.sext") || al_equal(op, "l.zext")) &&
                        (
                          al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
                          (
                            al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i64") &&
                            (
                              al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
                              al_equal(al_str(xaAirVOpType(nth(1n, as), vt)), "i32")
                            )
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
    return xaAirR22S61Iv(iv, al_wrap((i + 1n)), n, vt, (al_truthy(ok) ? mapPut(m, xaAirVDstName(head(ds)), true) : m));
  }
}

/** Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`. */
// local
function xaAirR22S61Blks(blks: readonly unknown[], b: bigint, nb: bigint, vt: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const blk = al_vec_ref(blks, b);
    const iv = xaAirBlkInsts(blk);
    const m1 = xaAirR22SeedS61Ps(xaAirBlkParams(blk), m);
    return xaAirR22S61Blks(blks, al_wrap((b + 1n)), nb, vt, xaAirR22S61Iv(iv, 0n, al_len(iv), vt, m1));
  }
}

/** Collect instruction-level `blk-ref` targets across `ops`. */
// local
function xaAirR22IrefOps(ops: unknown, m: unknown): unknown {
  if ((ops === null)) {
    return m;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("blk-ref"))) {
    return xaAirR22IrefOps(tail(ops), mapPut(m, al_str(xaAirVOpArg1(head(ops))), true));
  } else {
    return xaAirR22IrefOps(tail(ops), m);
  }
}

/** Collect instruction-level `blk-ref` targets across one block's instructions. */
// local
function xaAirR22IrefIv(iv: readonly unknown[], i: bigint, n: bigint, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirR22IrefIv(iv, al_wrap((i + 1n)), n, xaAirR22IrefOps(xaAirInstArgs(al_vec_ref(iv, i)), m));
  }
}

/** Collect instruction-level `blk-ref` targets across all blocks. */
// local
function xaAirR22IrefBlks(blks: readonly unknown[], b: bigint, nb: bigint, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blks, b));
    return xaAirR22IrefBlks(blks, al_wrap((b + 1n)), nb, xaAirR22IrefIv(iv, 0n, al_len(iv), m));
  }
}

/**
 * Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
 * Returns `(cons ok-p non-self-p)`.
 */
// local
function xaAirR22InOps(ops: unknown, bnm: string, pidx: bigint, pnm: string, s61M: unknown, ok: unknown, nself: unknown): unknown {
  if (((!al_truthy(ok)) || (ops === null))) {
    return cons(ok, nself);
  } else {
    const a = head(ops);
    if ((al_eq(xaAirVOpTag(a), sym("blk-ref")) && al_equal(al_str(xaAirVOpArg1(a)), bnm))) {
      const ea = xaAirVOpArg2(a);
      if ((xaListLen(ea) <= pidx)) {
        return cons(null, null);
      } else {
        const v = nth(pidx, ea);
        const tg = xaAirVOpTag(v);
        if ((al_eq(tg, sym("var")) && al_equal(xaAirVOpArg1(v), pnm))) {
          return xaAirR22InOps(tail(ops), bnm, pidx, pnm, s61M, ok, nself);
        } else if ((al_eq(tg, sym("var")) && s61M.has(xaAirVOpArg1(v)))) {
          return xaAirR22InOps(tail(ops), bnm, pidx, pnm, s61M, ok, true);
        } else if ((al_eq(tg, sym("imm-i")) && al_truthy(xaAirS3FixnumP(xaAirVOpArg1(v))))) {
          return xaAirR22InOps(tail(ops), bnm, pidx, pnm, s61M, ok, true);
        } else {
          return cons(null, null);
        }
      }
    } else if (al_eq(xaAirVOpTag(a), sym("sw-arm"))) {
      return xaAirR22InOps(cons(nth(2n, a), tail(ops)), bnm, pidx, pnm, s61M, ok, nself);
    } else {
      return xaAirR22InOps(tail(ops), bnm, pidx, pnm, s61M, ok, nself);
    }
  }
}

/** Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`. */
// local
function xaAirR22ParamS61P(blks: readonly unknown[], b: bigint, nb: bigint, bnm: string, pidx: bigint, pnm: string, s61M: unknown, nself: unknown): boolean {
  if ((b >= nb)) {
    return nself;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blks, b));
    const r = (
      (tm === null)
        ? cons(true, nself)
        : xaAirR22InOps(xaAirTermArgs(tm), bnm, pidx, pnm, s61M, true, nself)
    );
    if ((!al_truthy(head(r)))) {
      return null;
    } else {
      return xaAirR22ParamS61P(blks, al_wrap((b + 1n)), nb, bnm, pidx, pnm, s61M, tail(r));
    }
  }
}

/** Promote block params of `blk` whose every incoming edge is already in `s61-m`. */
// local
function xaAirR22S61BlkPs(ps: unknown, pidx: bigint, bnm: string, blks: readonly unknown[], nb: bigint, s61M: unknown): unknown {
  if ((ps === null)) {
    return s61M;
  } else {
    const p = head(ps);
    const nm = xaAirVParamName(p);
    const ty = al_str(xaAirVParamType(p));
    return xaAirR22S61BlkPs(tail(ps), al_wrap((pidx + 1n)), bnm, blks, nb, (
      (al_equal(ty, "i64") &&
        (!s61M.has(nm)) &&
        al_truthy(xaAirR22ParamS61P(blks, 0n, nb, bnm, pidx, nm, s61M, null)))
        ? mapPut(s61M, nm, true)
        : s61M
    ));
  }
}

/** Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s. */
// local
function xaAirR22S61Params(blks: readonly unknown[], b: bigint, nb: bigint, irefM: unknown, s61M: unknown): unknown {
  if ((b >= nb)) {
    return s61M;
  } else {
    const blk = al_vec_ref(blks, b);
    const bnm = al_str(xaAirBlkName(blk));
    const s1 = (
      ((b === 0n) || al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) || irefM.has(bnm))
        ? s61M
        : xaAirR22S61BlkPs(xaAirBlkParams(blk), 0n, bnm, blks, nb, s61M)
    );
    return xaAirR22S61Params(blks, al_wrap((b + 1n)), nb, irefM, s1);
  }
}

/** True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE. */
// local
function xaAirR22MtyP(ty: string): boolean {
  return (
    al_equal(ty, "i8") ||
    (
      al_equal(ty, "i16") ||
      (al_equal(ty, "i32") || (al_equal(ty, "i64") || (al_equal(ty, "f64") || al_equal(ty, "val"))))
    )
  );
}

/**
 * Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
 * Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
 */
// local
function xaAirR22EdgeSt(b: bigint, blks: readonly unknown[], bi: unknown, predsM: unknown, defM: unknown, vt: unknown, irefM: unknown, outM: unknown, idom: unknown): unknown {
  const idb = (idom.get(b) ?? null);
  const idSt = (((b > 0n) && (!(idb === null)) && outM.has(idb)) ? (outM.get(idb) ?? null) : null);
  const eq0 = ((idSt === null) ? new Map() : nth(0n, idSt));
  const ne0 = ((idSt === null) ? new Map() : nth(1n, idSt));
  const nn0 = ((idSt === null) ? new Map() : nth(2n, idSt));
  const ps = (predsM.get(b) ?? null);
  const bblk = ((b > 0n) ? al_vec_ref(blks, b) : null);
  const bnm = ((bblk === null) ? "" : al_str(xaAirBlkName(bblk)));
  const soleP = (
    al_bool((b > 0n)) &&
    (
      pairp(ps) &&
      (
        al_bool((tail(ps) === null)) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bblk), "handler"))))) &&
          al_bool((!irefM.has(bnm)))
        )
      )
    )
  );
  const pSt = ((al_truthy(soleP) && outM.has(head(ps))) ? (outM.get(head(ps)) ?? null) : null);
  const ld0 = ((pSt === null) ? new Map() : nth(3n, pSt));
  const st0 = ((pSt === null) ? new Map() : nth(4n, pSt));
  if ((!al_truthy(soleP))) {
    return [eq0, ne0, nn0, ld0, st0];
  } else {
    const p = head(ps);
    const pblk = al_vec_ref(blks, p);
    const tm = xaAirBlkTerm(pblk);
    const tas = ((tm === null) ? null : xaAirTermArgs(tm));
    if ((!((!(tm === null)) &&
      al_equal(al_str(xaAirTermOp(tm)), "br") &&
      (xaListLen(tas) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, tas)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, tas)), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(nth(2n, tas)), sym("blk-ref"))))) {
      return [eq0, ne0, nn0, ld0, st0];
    } else {
      const tb = (bi.get(al_str(xaAirVOpArg1(nth(1n, tas)))) ?? null);
      const fb = (bi.get(al_str(xaAirVOpArg1(nth(2n, tas)))) ?? null);
      if (((tb === null) || (fb === null) || (tb === fb) || ((!(b === tb)) && (!(b === fb))))) {
        return [eq0, ne0, nn0, ld0, st0];
      } else {
        const isT = al_bool((b === tb));
        const ci = (defM.get(xaAirVOpArg1(nth(0n, tas))) ?? null);
        const cop = ((ci === null) ? "" : al_str(xaAirInstOp(ci)));
        const cas = ((ci === null) ? null : xaAirInstArgs(ci));
        if ((!((xaListLen(cas) === 2n) &&
          al_eq(xaAirVOpTag(nth(0n, cas)), sym("var")) &&
          al_equal(al_str(xaAirVOpType(nth(0n, cas), vt)), "i64") &&
          al_eq(xaAirVOpTag(nth(1n, cas)), sym("imm-i")) &&
          al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, cas))))))) {
          return [eq0, ne0, nn0, ld0, st0];
        } else {
          const x = xaAirVOpArg1(nth(0n, cas));
          const k = xaAirVOpArg1(nth(1n, cas));
          const eq1 = (
            ((al_equal(cop, "l.eq") && al_truthy(isT)) || (al_equal(cop, "l.ne") && (!al_truthy(isT))))
              ? mapPut(eq0, x, k)
              : eq0
          );
          const neOld = (ne0.get(x) ?? null);
          const ne1 = (
            (((al_equal(cop, "l.eq") && (!al_truthy(isT))) || (al_equal(cop, "l.ne") && al_truthy(isT))) &&
              (!(al_truthy(xaAirR17spMemI(neOld, k)))) &&
              (xaListLen(neOld) < 8n))
              ? mapPut(ne0, x, cons(k, neOld))
              : ne0
          );
          const nn1 = (
            ((al_equal(cop, "l.lt") && (!al_truthy(isT)) && (k >= 0n)) ||
              (al_equal(cop, "l.ge") && al_truthy(isT) && (k >= 0n)) ||
              (al_equal(cop, "l.le") && (!al_truthy(isT)) && (k >= -1n)) ||
              (al_equal(cop, "l.gt") && al_truthy(isT) && (k >= -1n)) ||
              (al_equal(cop, "l.ult") && al_truthy(isT) && (k > 0n)) ||
              (al_equal(cop, "l.ule") && al_truthy(isT) && (k >= 0n)))
              ? mapPut(nn0, x, true)
              : nn0
          );
          return [eq1, ne1, nn1, ld0, st0];
        }
      }
    }
  }
}

/** Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd). */
// local
function xaAirR22FoldIv(iv: readonly unknown[], i: bigint, n: bigint, vt: unknown, defM: unknown, hrefM: unknown, s61M: unknown, eqM: unknown, neM: unknown, nnM: unknown, ldM: unknown, stM: unknown, subM: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : iv), defM, ldM, stM, subM, chg];
  } else {
    const ins = al_vec_ref(iv, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    const plain = (al_bool((xaAirInstAttrs(ins) === null)) && al_bool((xaAirInstFacts(ins) === null)));
    const oneD = (al_truthy(plain) ? (pairp(ds) && al_bool((tail(ds) === null))) : null);
    const dnm = (al_truthy(oneD) ? xaAirVDstName(head(ds)) : "");
    const dty = (al_truthy(oneD) ? al_str(xaAirVParamType(head(ds))) : "");
    if ((al_truthy(plain) &&
      al_equal(op, "l.store") &&
      (xaListLen(as) === 4n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_truthy(xaAirR22MtyP(al_str(xaAirVOpArg1(nth(0n, as))))) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, as)))) &&
      (xaAirVOpArg1(nth(2n, as)) >= 0n))) {
      const ty = al_str(xaAirVOpArg1(nth(0n, as)));
      const b = xaAirVOpArg1(nth(1n, as));
      const off = xaAirVOpArg1(nth(2n, as));
      const vop = xaAirOptSubstResolve(nth(3n, as), subM, 0n);
      const key = (ty + "|" + b + "|" + al_str(off));
      const vnm = (al_eq(xaAirVOpTag(vop), sym("var")) ? xaAirVOpArg1(vop) : "");
      const vOk = (al_bool((!(al_equal(vnm, "")))) && al_equal(al_str(xaAirVOpType(vop, vt)), ty));
      if ((al_truthy(vOk) && al_equal((ldM.get(vnm) ?? null), key))) {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, acc, true);
      } else {
        const st1 = (al_truthy(vOk) ? mapPut(new Map(), key, cons(vop, ty)) : new Map());
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, new Map(), st1, subM, cons(ins, acc), chg);
      }
    } else if ((al_truthy(oneD) &&
      al_equal(op, "l.load") &&
      (xaListLen(as) === 3n) &&
      al_truthy(xaAirR22MtyP(dty)) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, as))), dty) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, as)))) &&
      (xaAirVOpArg1(nth(2n, as)) >= 0n))) {
      const key = (dty + "|" + xaAirVOpArg1(nth(1n, as)) + "|" + al_str(xaAirVOpArg1(nth(2n, as))));
      const hit = (stM.get(key) ?? null);
      if ((pairp(hit) && al_equal(tail(hit), dty) && (!hrefM.has(dnm)))) {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, ldM, stM, mapPut(subM, dnm, head(hit)), acc, true);
      } else {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, mapPut(ldM, dnm, key), mapPut(stM, key, cons([sym("var"), dnm], dty)), subM, cons(ins, acc), chg);
      }
    } else if ((al_truthy(oneD) &&
      (al_equal(op, "l.eq") || al_equal(op, "l.ne")) &&
      al_equal(dty, "b1") &&
      (xaListLen(as) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
      al_equal(al_str(xaAirVOpType(nth(0n, as), vt)), "i64") &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) &&
      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, as)))))) {
      const x0 = xaAirVOpArg1(nth(0n, as));
      const k0 = xaAirVOpArg1(nth(1n, as));
      const xi = ((k0 === 0n) ? (defM.get(x0) ?? null) : null);
      const xop = ((xi === null) ? "" : al_str(xaAirInstOp(xi)));
      const xas = ((xi === null) ? null : xaAirInstArgs(xi));
      const subOk = (
        al_equal(xop, "l.sub")
          ? (
            (xaAirInstAttrs(xi) === null)
              ? (
                (xaAirInstFacts(xi) === null)
                  ? (
                    (xaListLen(xas) === 2n)
                      ? (
                        al_eq(xaAirVOpTag(nth(0n, xas)), sym("var"))
                          ? (
                            al_equal(al_str(xaAirVOpType(nth(0n, xas), vt)), "i64")
                              ? (
                                al_eq(xaAirVOpTag(nth(1n, xas)), sym("imm-i"))
                                  ? xaAirS3FixnumP(xaAirVOpArg1(nth(1n, xas)))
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
      const x = (al_truthy(subOk) ? xaAirVOpArg1(nth(0n, xas)) : x0);
      const k = (al_truthy(subOk) ? xaAirVOpArg1(nth(1n, xas)) : k0);
      const isEq = al_equal(op, "l.eq");
      const foldV = (((eqM.has(x) && ((eqM.get(x) ?? null) === k)) ||
        (al_truthy(subOk) && eqM.has(x0) && ((eqM.get(x0) ?? null) === 0n))) ? (al_truthy(isEq) ? sym("b1-t") : sym("b1-f")) : ((eqM.has(x) ||
        al_truthy(xaAirR17spMemI((neM.get(x) ?? null), k)) ||
        (al_truthy(subOk) && (eqM.has(x0) || al_truthy(xaAirR17spMemI((neM.get(x0) ?? null), 0n))))) ? (al_truthy(isEq) ? sym("b1-f") : sym("b1-t")) : null));
      if ((!(foldV === null))) {
        const ni = xaAirMkInst(
          ds,
          "l.eq",
          (
            al_eq(foldV, sym("b1-t"))
              ? [[sym("imm-i"), 0n], [sym("imm-i"), 0n]]
              : [[sym("imm-i"), 0n], [sym("imm-i"), 1n]]
          ),
          null,
          xaAirInstSrc(ins),
          null
        );
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, mapPut(defM, dnm, ni), hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ni, acc), true);
      } else if (al_truthy(subOk)) {
        const ni = xaAirMkInst(ds, op, [nth(0n, xas), nth(1n, xas)], null, xaAirInstSrc(ins), null);
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, mapPut(defM, dnm, ni), hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ni, acc), true);
      } else {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ins, acc), chg);
      }
    } else if ((al_truthy(oneD) &&
      al_equal(op, "l.sar") &&
      al_equal(dty, "i64") &&
      (xaListLen(as) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(1n, as)), 3n))) {
      const xi = (defM.get(xaAirVOpArg1(nth(0n, as))) ?? null);
      const xop = ((xi === null) ? "" : al_str(xaAirInstOp(xi)));
      const xas = ((xi === null) ? null : xaAirInstArgs(xi));
      const ni = (
        ((al_equal(xop, "l.sub") || al_equal(xop, "l.add")) &&
          (xaListLen(xas) === 2n) &&
          al_eq(xaAirVOpTag(nth(0n, xas)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, xas)), sym("imm-i")) &&
          al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, xas)))))
          ? (() => {
            const k2 = xaAirVOpArg1(nth(1n, xas));
            const shi = (defM.get(xaAirVOpArg1(nth(0n, xas))) ?? null);
            if ((((k2 & 7n) === 0n) &&
              (k2 >= -8192n) &&
              (k2 <= 8192n) &&
              (!(shi === null)) &&
              al_equal(al_str(xaAirInstOp(shi)), "l.shl") &&
              (xaListLen(xaAirInstArgs(shi)) === 2n) &&
              al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(shi))), sym("var")) &&
              al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(shi))), sym("imm-i")) &&
              al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(shi))), 3n))) {
              const wnm = xaAirVOpArg1(nth(0n, xaAirInstArgs(shi)));
              const dk = (k2 >> 3n);
              const delta = (al_equal(xop, "l.sub") ? al_wrap((0n - dk)) : dk);
              if ((s61M.has(wnm) && ((delta === 0n) || ((delta < 0n) && (delta >= -1024n) && nnM.has(wnm))))) {
                return xaAirMkInst(ds, xop, [[sym("var"), wnm], [sym("imm-i"), dk]], null, xaAirInstSrc(ins), null);
              } else {
                return null;
              }
            } else {
              return null;
            }
          })()
          : null
      );
      if ((!(ni === null))) {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, mapPut(defM, dnm, ni), hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ni, acc), true);
      } else {
        return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ins, acc), chg);
      }
    } else if ((al_truthy(xaAirR17spPureOpP(op)) || al_equal(op, "l.load") || al_equal(op, "l.loadx"))) {
      return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, ldM, stM, subM, cons(ins, acc), chg);
    } else {
      return xaAirR22FoldIv(iv, al_wrap((i + 1n)), n, vt, defM, hrefM, s61M, eqM, neM, nnM, new Map(), new Map(), subM, cons(ins, acc), chg);
    }
  }
}

/** RPO walk for R22-A across all blocks of a function. */
// local
function xaAirR22Rpo(rpo: unknown, blks: readonly unknown[], bi: unknown, predsM: unknown, idom: unknown, vt: unknown, defM: unknown, hrefM: unknown, irefM: unknown, s61M: unknown, nb: bigint, outM: unknown, subM: unknown, edits: unknown, chg: unknown): unknown {
  if ((rpo === null)) {
    return [xaAirR2ApplyEdits(blks, 0n, nb, edits, null), subM, chg];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blks, b);
    const iv = xaAirBlkInsts(blk);
    const es = xaAirR22EdgeSt(b, blks, bi, predsM, defM, vt, irefM, outM, idom);
    const r = xaAirR22FoldIv(iv, 0n, al_len(iv), vt, defM, hrefM, s61M, nth(0n, es), nth(1n, es), nth(2n, es), nth(3n, es), nth(4n, es), subM, null, null);
    const bchg = nth(5n, r);
    const edits1 = (
      al_truthy(bchg)
        ? mapPut(edits, b, xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        ))
        : edits
    );
    const ost = [nth(0n, es), nth(1n, es), nth(2n, es), nth(2n, r), nth(3n, r)];
    return xaAirR22Rpo(tail(rpo), blks, bi, predsM, idom, vt, nth(1n, r), hrefM, irefM, s61M, nb, mapPut(outM, b, ost), nth(4n, r), edits1, (al_truthy(chg) ? chg : bchg));
  }
}

/** Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1. */
// local
function xaAirR22FactsI32len(fs: unknown, hasK: unknown, n: bigint): bigint {
  if ((fs === null)) {
    if ((al_truthy(hasK) && (n > 0n))) {
      return n;
    } else {
      return -1n;
    }
  } else if ((pairp(head(fs)) &&
    al_equal(al_str(head(head(fs))), "kind") &&
    pairp(tail(head(fs))) &&
    al_equal(al_str(head(tail(head(fs)))), "i32-vec"))) {
    return xaAirR22FactsI32len(tail(fs), true, n);
  } else if ((pairp(head(fs)) &&
    al_equal(al_str(head(head(fs))), "len-is") &&
    pairp(tail(head(fs))) &&
    al_truthy(xaAirS3FixnumP(head(tail(head(fs))))) &&
    (head(tail(head(fs))) > 0n))) {
    return xaAirR22FactsI32len(tail(fs), hasK, head(tail(head(fs))));
  } else {
    return xaAirR22FactsI32len(tail(fs), hasK, n);
  }
}

/** Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1. */
// local
function xaAirR22ParamI32len(ps: unknown, base: string): bigint {
  if ((ps === null)) {
    return -1n;
  } else if (al_equal(xaAirVParamName(head(ps)), base)) {
    return xaAirR22FactsI32len(xaAirVParamFacts(head(ps)), null, -1n);
  } else {
    return xaAirR22ParamI32len(tail(ps), base);
  }
}

/** Proven `i32-vec` length of `base` dominating block `b1`, or -1. */
// local
function xaAirR22I32vLen(fn: unknown, blks: readonly unknown[], base: string, b1: bigint, vt: unknown, defM: unknown, idom: unknown, nb: bigint): bigint {
  const pl = xaAirR22ParamI32len(xaAirFnParams(fn), base);
  if ((pl > 0n)) {
    return pl;
  } else {
    const ve = (vt.get(base) ?? null);
    const db = ((ve === null) ? -1n : nth(3n, ve));
    if (((!numberp(db)) || (db < 0n) || (!((db === b1) || al_truthy(xaAirR1DomP(db, b1, idom, nb)))))) {
      return -1n;
    } else {
      const bpl = xaAirR22ParamI32len(xaAirBlkParams(al_vec_ref(blks, db)), base);
      if ((bpl > 0n)) {
        return bpl;
      } else {
        const ins = (defM.get(base) ?? null);
        if ((ins === null)) {
          return -1n;
        } else {
          return xaAirR22FactsI32len(xaAirInstFacts(ins), null, -1n);
        }
      }
    }
  }
}

/** True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load). */
// local
function xaAirR22ZaInstOkP(ins: unknown, fn: unknown, blks: readonly unknown[], b1: bigint, vt: unknown, defM: unknown, idom: unknown, nb: bigint, rm: unknown): boolean {
  const op = al_str(xaAirInstOp(ins));
  const as = xaAirInstArgs(ins);
  if (((!(xaAirInstAttrs(ins) === null)) || (!(xaAirInstFacts(ins) === null)))) {
    return null;
  } else if ((al_equal(op, "l.sext") ||
    al_equal(op, "l.zext") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.sar") ||
    al_equal(op, "l.shr") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne"))) {
    return true;
  } else if ((al_equal(op, "l.load") &&
    (xaListLen(as) === 3n) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i32") &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
    al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, as)))))) {
    const disp = xaAirVOpArg1(nth(2n, as));
    const blen = xaAirR22I32vLen(fn, blks, xaAirVOpArg1(nth(1n, as)), b1, vt, defM, idom, nb);
    return (
      al_bool((blen > 0n)) &&
      (
        al_bool((blen <= 268435455n)) &&
        (
          al_bool((disp >= 11n)) &&
          (
            al_bool(((al_wrap((disp - 11n)) & 3n) === 0n)) &&
            al_bool(((al_wrap((disp - 11n)) >> 2n) < blen))
          )
        )
      )
    );
  } else if ((al_equal(op, "l.loadx") &&
    (xaListLen(as) === 5n) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i32") &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, as)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(3n, as)), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(nth(3n, as)), 4n) &&
    al_eq(xaAirVOpTag(nth(4n, as)), sym("imm-i")) &&
    al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(4n, as)))))) {
    const disp = xaAirVOpArg1(nth(4n, as));
    const blen = xaAirR22I32vLen(fn, blks, xaAirVOpArg1(nth(1n, as)), b1, vt, defM, idom, nb);
    const irg = (rm.get(xaAirVOpArg1(nth(2n, as))) ?? null);
    return (
      al_bool((blen > 0n)) &&
      (
        al_bool((blen <= 268435455n)) &&
        (
          al_bool((disp >= 11n)) &&
          (
            al_bool(((al_wrap((disp - 11n)) & 3n) === 0n)) &&
            (
              pairp(irg) &&
              (
                al_bool((head(irg) >= 0n)) &&
                (
                  al_bool((tail(irg) <= 268435455n)) &&
                  al_bool((al_wrap(((al_wrap((disp - 11n)) >> 2n) + tail(irg))) < blen))
                )
              )
            )
          )
        )
      )
    );
  } else {
    return null;
  }
}

/** Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`. */
// local
function xaAirR22ZaIvOkP(iv: readonly unknown[], i: bigint, lim: bigint, fn: unknown, blks: readonly unknown[], b1: bigint, vt: unknown, defM: unknown, idom: unknown, nb: bigint, rm: unknown): boolean {
  if ((i >= lim)) {
    return true;
  } else if ((!(al_truthy(xaAirR22ZaInstOkP(al_vec_ref(iv, i), fn, blks, b1, vt, defM, idom, nb, rm))))) {
    return null;
  } else {
    return xaAirR22ZaIvOkP(iv, al_wrap((i + 1n)), lim, fn, blks, b1, vt, defM, idom, nb, rm);
  }
}

/** Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`. */
// local
function xaAirR22ZaEq0Var(ins: unknown, cnm: string, vt: unknown): string {
  const ds = xaAirInstDsts(ins);
  const as = xaAirInstArgs(ins);
  if (((xaAirInstAttrs(ins) === null) &&
    (xaAirInstFacts(ins) === null) &&
    al_equal(al_str(xaAirInstOp(ins)), "l.eq") &&
    pairp(ds) &&
    (tail(ds) === null) &&
    al_equal(xaAirVDstName(head(ds)), cnm) &&
    al_equal(al_str(xaAirVParamType(head(ds))), "b1") &&
    (xaListLen(as) === 2n) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
    al_equal(al_str(xaAirVOpType(nth(0n, as), vt)), "i64") &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(nth(1n, as)), 0n))) {
    return xaAirVOpArg1(nth(0n, as));
  } else {
    return "";
  }
}

/**
 * Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
 * in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
 */
// local
function xaAirR22ZaTakeZ(iv: readonly unknown[], i: bigint, lim: bigint, ztarget: string, vt: unknown, acc: unknown): unknown {
  if ((i >= lim)) {
    return acc;
  } else {
    const ins = al_vec_ref(iv, i);
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    const ni = (
      ((!(al_equal(ztarget, ""))) &&
        (xaAirInstAttrs(ins) === null) &&
        (xaAirInstFacts(ins) === null) &&
        al_equal(al_str(xaAirInstOp(ins)), "l.sext") &&
        pairp(ds) &&
        (tail(ds) === null) &&
        al_equal(xaAirVDstName(head(ds)), ztarget) &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
        al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i64") &&
        al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
        al_equal(al_str(xaAirVOpType(nth(1n, as), vt)), "i32"))
        ? xaAirMkInst(ds, "l.zext", as, null, xaAirInstSrc(ins), null)
        : ins
    );
    return xaAirR22ZaTakeZ(iv, al_wrap((i + 1n)), lim, ztarget, vt, cons(ni, acc));
  }
}

/**
 * True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
 * (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
 */
// local
function xaAirR22ZaChainedP(b1: bigint, blks: readonly unknown[], predsM: unknown, fOp: unknown): boolean {
  const ps1 = (predsM.get(b1) ?? null);
  if ((!(pairp(ps1) && (tail(ps1) === null)))) {
    return null;
  } else {
    const p0 = head(ps1);
    const tm0 = xaAirBlkTerm(al_vec_ref(blks, p0));
    const tas0 = ((tm0 === null) ? null : xaAirTermArgs(tm0));
    return (
      al_bool((!(tm0 === null))) &&
      (
        al_equal(al_str(xaAirTermOp(tm0)), "br") &&
        (al_bool((xaListLen(tas0) === 3n)) && al_equal(nth(2n, tas0), fOp))
      )
    );
  }
}

/**
 * RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
 * when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
 * in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
 */
// local
function xaAirR22ZaRpo(rpo: unknown, fn: unknown, blks: readonly unknown[], bi: unknown, predsM: unknown, idom: unknown, vt: unknown, defM: unknown, ucM: unknown, irefM: unknown, nb: bigint, rmEntry: unknown, outRmM: unknown, edits: unknown, merged: unknown, fid: bigint, chg: unknown): unknown {
  if ((rpo === null)) {
    return cons((al_truthy(chg) ? xaAirR2ApplyEdits(blks, 0n, nb, edits, null) : blks), chg);
  } else {
    const b1 = head(rpo);
    const blk1 = al_vec_ref(blks, b1);
    const iv1 = xaAirBlkInsts(blk1);
    const n1 = al_len(iv1);
    const rmIn = ((b1 === 0n) ? rmEntry : xaAirR20RfEdgeRm(b1, blks, bi, predsM, defM, vt, outRmM, idom));
    const rm0 = xaAirR18rfSeedParams(xaAirBlkParams(blk1), rmIn);
    const tm1 = xaAirBlkTerm(blk1);
    const tas1 = ((tm1 === null) ? null : xaAirTermArgs(tm1));
    const ok1 = (
      (!merged.has(b1))
        ? (
          (n1 >= 1n)
            ? (
              (!(tm1 === null))
                ? (
                  al_equal(al_str(xaAirTermOp(tm1)), "br")
                    ? (
                      (xaListLen(tas1) === 3n)
                        ? (
                          al_eq(xaAirVOpTag(nth(0n, tas1)), sym("var"))
                            ? (
                              al_eq(xaAirVOpTag(nth(1n, tas1)), sym("blk-ref"))
                                ? (
                                  (xaAirVOpArg2(nth(1n, tas1)) === null)
                                    ? (
                                      al_eq(xaAirVOpTag(nth(2n, tas1)), sym("blk-ref"))
                                        ? xaAirR22ZaChainedP(b1, blks, predsM, nth(2n, tas1))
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
    const c1nm = (al_truthy(ok1) ? xaAirVOpArg1(nth(0n, tas1)) : "");
    const v1nm = (
      (al_truthy(ok1) && al_equal((ucM.get(c1nm) ?? null), 1n))
        ? xaAirR22ZaEq0Var(al_vec_ref(iv1, al_wrap((n1 - 1n))), c1nm, vt)
        : ""
    );
    const b2 = ((!(al_equal(v1nm, ""))) ? (bi.get(al_str(xaAirVOpArg1(nth(1n, tas1)))) ?? null) : null);
    const ps2 = ((b2 === null) ? null : (predsM.get(b2) ?? null));
    const blk2 = (
      ((!(b2 === null)) &&
        (!(b2 === b1)) &&
        (!merged.has(b2)) &&
        pairp(ps2) &&
        (tail(ps2) === null) &&
        (head(ps2) === b1))
        ? al_vec_ref(blks, b2)
        : null
    );
    const b2nm = ((blk2 === null) ? "" : al_str(xaAirBlkName(blk2)));
    const iv2 = ((blk2 === null) ? null : xaAirBlkInsts(blk2));
    const n2 = ((iv2 === null) ? 0n : al_len(iv2));
    const tm2 = ((blk2 === null) ? null : xaAirBlkTerm(blk2));
    const tas2 = ((tm2 === null) ? null : xaAirTermArgs(tm2));
    const ok2 = (
      al_bool((!(blk2 === null))) &&
      (
        al_bool((xaAirBlkParams(blk2) === null)) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk2), "handler"))))) &&
          (
            al_bool((!irefM.has(b2nm))) &&
            (
              al_bool((n2 >= 1n)) &&
              (
                al_bool((n2 <= 4n)) &&
                (
                  al_bool((!(tm2 === null))) &&
                  (
                    al_equal(al_str(xaAirTermOp(tm2)), "br") &&
                    (
                      al_bool((xaListLen(tas2) === 3n)) &&
                      (
                        al_eq(xaAirVOpTag(nth(0n, tas2)), sym("var")) &&
                        (
                          al_eq(xaAirVOpTag(nth(1n, tas2)), sym("blk-ref")) &&
                          (
                            al_equal(nth(2n, tas2), nth(2n, tas1)) &&
                            al_bool((!(al_equal(al_str(xaAirVOpArg1(nth(1n, tas2))), b2nm))))
                          )
                        )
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
    const c2nm = (al_truthy(ok2) ? xaAirVOpArg1(nth(0n, tas2)) : "");
    const v2nm = (
      (al_truthy(ok2) && al_equal((ucM.get(c2nm) ?? null), 1n))
        ? xaAirR22ZaEq0Var(al_vec_ref(iv2, al_wrap((n2 - 1n))), c2nm, vt)
        : ""
    );
    const fire = (
      (!(al_equal(v2nm, "")))
        ? xaAirR22ZaIvOkP(iv2, 0n, al_wrap((n2 - 1n)), fn, blks, b1, vt, defM, idom, nb, rm0)
        : null
    );
    if ((!al_truthy(fire))) {
      return xaAirR22ZaRpo(tail(rpo), fn, blks, bi, predsM, idom, vt, defM, ucM, irefM, nb, rmEntry, mapPut(outRmM, b1, rm0), edits, merged, fid, chg);
    } else {
      const src2 = xaAirInstSrc(al_vec_ref(iv2, al_wrap((n2 - 1n))));
      const z1 = (al_equal((ucM.get(v1nm) ?? null), 1n) ? v1nm : "");
      const z2 = (al_equal((ucM.get(v2nm) ?? null), 1n) ? v2nm : "");
      const p1 = xaAirR22ZaTakeZ(iv1, 0n, al_wrap((n1 - 1n)), z1, vt, null);
      const p2 = xaAirR22ZaTakeZ(iv2, 0n, al_wrap((n2 - 1n)), z2, vt, p1);
      const fr = xaAirOptFreshVar("_r22zo_", fid, vt);
      const ornm = head(fr);
      const fid1 = tail(fr);
      const iOr = xaAirMkInst([[ornm, "i64"]], "l.or", [[sym("var"), v1nm], [sym("var"), v2nm]], null, src2, null);
      const iEq = xaAirMkInst([[c2nm, "b1"]], "l.eq", [[sym("var"), ornm], [sym("imm-i"), 0n]], null, src2, null);
      const niv1 = xaAirListToVec(reverse(cons(iEq, cons(iOr, p2))));
      const nb1 = xaAirMkBlk(b1, xaAirBlkName(blk1), xaAirBlkParams(blk1), niv1, tm2, xaAirBlkAttrs(blk1));
      return xaAirR22ZaRpo(tail(rpo), fn, blks, bi, predsM, idom, vt, defM, ucM, irefM, nb, rmEntry, mapPut(outRmM, b1, rm0), mapPut(edits, b1, nb1), mapPut(mapPut(merged, b1, true), b2, true), fid1, true);
    }
  }
}

/**
 * General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
 * `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
 */
// local
function xaAirR22ZaRounds(fn: unknown, rem: bigint): unknown {
  if (((rem <= 0n) || (!al_truthy(xaAirOptLoopEnabledP(fn))))) {
    return fn;
  } else {
    const blks = xaAirFnBlocks(fn);
    const nb = al_len(blks);
    const vt = xaAirFnValtbl(fn);
    const bi = xaAirFnBlkidx(fn);
    const pri = xaAirOptBlksPri(blks, bi);
    const predsM = nth(0n, pri);
    const rpo = nth(1n, pri);
    const idom = nth(2n, pri);
    if ((!(xaListLen(rpo) === nb))) {
      return fn;
    } else {
      const defM = nth(0n, xaAirR1ScanBlks(blks, 0n, nb, new Map(), new Map(), new Map(), new Map()));
      const ucM = xaAirOptCountUsesBlks(blks, 0n, nb, new Map());
      const irefM = xaAirR22IrefBlks(blks, 0n, nb, new Map());
      const rm0 = xaAirR18rfSeedParams(xaAirFnParams(fn), new Map());
      const r = xaAirR22ZaRpo(rpo, fn, blks, bi, predsM, idom, vt, defM, ucM, irefM, nb, rm0, new Map(), new Map(), new Map(), 0n, null);
      if ((!al_truthy(tail(r)))) {
        return fn;
      } else {
        return xaAirR22ZaRounds(xaAirOptLCfgDce(xaAirOptLFnCore(xaAirOptRebuildFn(fn, head(r)))), al_wrap((rem - 1n)));
      }
    }
  }
}

/**
 * General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
 * 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
 */
export function xaAirOptR22Fn(fn: unknown): unknown {
  const f1 = (
    (!al_truthy(xaAirOptLoopEnabledP(fn)))
      ? fn
      : (() => {
        const blks = xaAirFnBlocks(fn);
        const nb = al_len(blks);
        const vt = xaAirFnValtbl(fn);
        const bi = xaAirFnBlkidx(fn);
        const pri = xaAirOptBlksPri(blks, bi);
        const predsM = nth(0n, pri);
        const rpo = nth(1n, pri);
        const idom = nth(2n, pri);
        if ((!(xaListLen(rpo) === nb))) {
          return fn;
        } else {
          const defM = nth(0n, xaAirR1ScanBlks(blks, 0n, nb, new Map(), new Map(), new Map(), new Map()));
          const hrefM = xaAirR18HrefBlks(blks, 0n, nb, new Map());
          const irefM = xaAirR22IrefBlks(blks, 0n, nb, new Map());
          const s610 = xaAirR22S61Blks(blks, 0n, nb, vt, xaAirR22SeedS61Ps(xaAirFnParams(fn), new Map()));
          const s61M = xaAirR22S61Params(blks, 0n, nb, irefM, s610);
          const r = xaAirR22Rpo(rpo, blks, bi, predsM, idom, vt, defM, hrefM, irefM, s61M, nb, new Map(), new Map(), new Map(), null);
          if ((!(al_truthy(nth(2n, r))))) {
            return fn;
          } else {
            const __th_1 = (
              (al_len(nth(1n, r)) === 0n)
                ? nth(0n, r)
                : xaAirOptApplySubstBlks(nth(0n, r), 0n, nb, nth(1n, r), null)
            );
            const __th_2 = xaAirOptRebuildFn(fn, __th_1);
            const __th_3 = xaAirOptLFnCore(__th_2);
            return xaAirOptLCfgDce(__th_3);
          }
        }
      })()
  );
  return xaAirR22ZaRounds(f1, 2n);
}

/**
 * Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
 * `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
 */
// local
function xaAirR1OvfWalk(wl: unknown, tid: bigint, defM: unknown, vt: unknown, ovfM: unknown): unknown {
  if ((wl === null)) {
    return ovfM;
  } else {
    const it = head(wl);
    const rest = tail(wl);
    const cn = head(it);
    const d = tail(it);
    const ins = ((d <= 0n) ? null : (defM.get(cn) ?? null));
    if ((ins === null)) {
      return xaAirR1OvfWalk(rest, tid, defM, vt, ovfM);
    } else {
      const op = al_str(xaAirInstOp(ins));
      const as = xaAirInstArgs(ins);
      const d1 = al_wrap((d - 1n));
      if ((al_equal(op, "l.ne") &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
        al_equal(nth(1n, as), [sym("imm-i"), 0n]))) {
        return xaAirR1OvfWalk(cons(cons(xaAirVOpArg1(nth(0n, as)), d1), rest), tid, defM, vt, ovfM);
      } else if ((al_equal(op, "l.zext") &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(1n, as)), sym("var")))) {
        return xaAirR1OvfWalk(cons(cons(xaAirVOpArg1(nth(1n, as)), d1), rest), tid, defM, vt, ovfM);
      } else if ((al_equal(op, "l.and") && (xaListLen(as) === 2n))) {
        const w1 = (
          al_eq(xaAirVOpTag(nth(1n, as)), sym("var"))
            ? cons(cons(xaAirVOpArg1(nth(1n, as)), d1), rest)
            : rest
        );
        const w2 = (
          al_eq(xaAirVOpTag(nth(0n, as)), sym("var"))
            ? cons(cons(xaAirVOpArg1(nth(0n, as)), d1), w1)
            : w1
        );
        return xaAirR1OvfWalk(w2, tid, defM, vt, ovfM);
      } else if ((al_equal(op, "l.gt") &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, as)), sym("var")))) {
        const ai = (defM.get(xaAirVOpArg1(nth(0n, as))) ?? null);
        const y = xaAirVOpArg1(nth(1n, as));
        const aas = (
          ((!(ai === null)) &&
            al_equal(al_str(xaAirInstOp(ai)), "l.add") &&
            al_equal(al_str(xaAirVParamType(head(xaAirInstDsts(ai)))), "i64") &&
            al_equal(al_str(xaAirVValType(y, vt)), "i64"))
            ? xaAirInstArgs(ai)
            : null
        );
        const m1 = (
          ((xaListLen(aas) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, aas)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(0n, aas)), y) &&
            al_eq(xaAirVOpTag(nth(1n, aas)), sym("imm-i")) &&
            al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, aas)))) &&
            (xaAirVOpArg1(nth(1n, aas)) > 0n) &&
            ((xaAirVOpArg1(nth(1n, aas)) & 7n) === 0n))
            ? mapPut(ovfM, y, cons([sym("gt"), tid, (xaAirVOpArg1(nth(1n, aas)) >> 3n)], (ovfM.get(y) ?? null)))
            : ovfM
        );
        return xaAirR1OvfWalk(rest, tid, defM, vt, m1);
      } else if ((al_equal(op, "l.lt") &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, as)), sym("var")))) {
        const y = xaAirVOpArg1(nth(0n, as));
        const z = xaAirVOpArg1(nth(1n, as));
        const si = (defM.get(y) ?? null);
        const sas = (
          ((!(si === null)) &&
            al_equal(al_str(xaAirInstOp(si)), "l.sub") &&
            al_equal(al_str(xaAirVParamType(head(xaAirInstDsts(si)))), "i64") &&
            al_equal(al_str(xaAirVValType(z, vt)), "i64"))
            ? xaAirInstArgs(si)
            : null
        );
        const m1 = (
          ((xaListLen(sas) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, sas)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(0n, sas)), z) &&
            al_eq(xaAirVOpTag(nth(1n, sas)), sym("imm-i")) &&
            al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, sas)))) &&
            (xaAirVOpArg1(nth(1n, sas)) > 0n) &&
            ((xaAirVOpArg1(nth(1n, sas)) & 7n) === 0n))
            ? mapPut(ovfM, y, cons([sym("sub"), tid, (xaAirVOpArg1(nth(1n, sas)) >> 3n), z], (ovfM.get(y) ?? null)))
            : ovfM
        );
        return xaAirR1OvfWalk(rest, tid, defM, vt, m1);
      } else {
        return xaAirR1OvfWalk(rest, tid, defM, vt, ovfM);
      }
    }
  }
}

/** Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`. */
export function xaAirR1CollectLt(blocks: readonly unknown[], b: bigint, nb: bigint, blkidx: unknown, predCnt: unknown, defM: unknown, vt: unknown, m8M: unknown, swM: unknown, ltM: unknown, ovfM: unknown): unknown {
  if ((b >= nb)) {
    return cons(ltM, ovfM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const tm = xaAirBlkTerm(blk);
    if (((tm === null) || (!(al_equal(al_str(xaAirTermOp(tm)), "br"))))) {
      return xaAirR1CollectLt(blocks, al_wrap((b + 1n)), nb, blkidx, predCnt, defM, vt, m8M, swM, ltM, ovfM);
    } else {
      const tas = xaAirTermArgs(tm);
      const ok = (
        al_bool((xaListLen(tas) === 3n)) &&
        (
          al_eq(xaAirVOpTag(nth(0n, tas)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, tas)), sym("blk-ref"))
        )
      );
      const tid = (al_truthy(ok) ? (blkidx.get(xaAirVOpArg1(nth(1n, tas))) ?? null) : null);
      if (((tid === null) || (!(al_equal((predCnt.get(tid) ?? null), 1n))))) {
        return xaAirR1CollectLt(blocks, al_wrap((b + 1n)), nb, blkidx, predCnt, defM, vt, m8M, swM, ltM, ovfM);
      } else {
        const cn = xaAirVOpArg1(nth(0n, tas));
        const ci = (defM.get(cn) ?? null);
        const ovf1 = xaAirR1OvfWalk([cons(cn, 10n)], tid, defM, vt, ovfM);
        const lt1 = (
          ((!(ci === null)) &&
            al_equal(al_str(xaAirInstOp(ci)), "l.lt") &&
            (xaListLen(xaAirInstArgs(ci)) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(ci))), sym("var")) &&
            al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(ci))), sym("var")))
            ? (() => {
              const vx = xaAirVOpArg1(nth(0n, xaAirInstArgs(ci)));
              const vy = xaAirVOpArg1(nth(1n, xaAirInstArgs(ci)));
              if ((al_equal(al_str(xaAirVValType(vx, vt)), "i64") &&
                al_equal(al_str(xaAirVValType(vy, vt)), "i64") &&
                (m8M.has(vy) || (xaAirR1OpSw([sym("var"), vy], swM) <= 61n)))) {
                return mapPut(ltM, vx, cons(cons(tid, vy), (ltM.get(vx) ?? null)));
              } else {
                return ltM;
              }
            })()
            : ltM
        );
        return xaAirR1CollectLt(blocks, al_wrap((b + 1n)), nb, blkidx, predCnt, defM, vt, m8M, swM, lt1, ovf1);
      }
    }
  }
}

/**
 * Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
 * On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
 */
// local
function xaAirR1YHeadroom(y: unknown, b: bigint, rawP: unknown, defM: unknown, ovfM: unknown, idom: unknown, nb: bigint, d: bigint): unknown {
  if ((d <= 0n)) {
    return 1n;
  } else {
    const yi = (al_truthy(rawP) ? (defM.get(y) ?? null) : null);
    const yas = (
      ((!(yi === null)) &&
        al_equal(al_str(xaAirInstOp(yi)), "l.sar") &&
        al_equal(al_str(xaAirVParamType(head(xaAirInstDsts(yi)))), "i64"))
        ? xaAirInstArgs(yi)
        : null
    );
    const y0 = ((!al_truthy(rawP)) ? y : (((xaListLen(yas) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, yas)), sym("var")) &&
      al_equal(nth(1n, yas), [sym("imm-i"), 3n])) ? xaAirVOpArg1(nth(0n, yas)) : null));
    if ((y0 === null)) {
      return 1n;
    } else {
      return xaAirR1YhScan((ovfM.get(y0) ?? null), b, defM, ovfM, idom, nb, d, 1n);
    }
  }
}

/** Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards. */
// local
function xaAirR1YhScan(es: unknown, b: bigint, defM: unknown, ovfM: unknown, idom: unknown, nb: bigint, d: bigint, best: bigint): unknown {
  if ((es === null)) {
    return best;
  } else {
    const e = head(es);
    const tag = nth(0n, e);
    const tb = nth(1n, e);
    if ((!(al_truthy(xaAirR1DomP(tb, b, idom, nb))))) {
      return xaAirR1YhScan(tail(es), b, defM, ovfM, idom, nb, d, best);
    } else {
      const h = (
        al_eq(tag, sym("gt"))
          ? al_wrap((nth(2n, e) + 1n))
          : al_wrap((nth(2n, e) + xaAirR1YHeadroom(nth(3n, e), b, null, defM, ovfM, idom, nb, al_wrap((d - 1n)))))
      );
      return xaAirR1YhScan(tail(es), b, defM, ovfM, idom, nb, d, ((h > best) ? h : best));
    }
  }
}

/**
 * True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
 * On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
 */
export function xaAirR1LtOkP(es: unknown, k: bigint, b: bigint, rawP: unknown, swM: unknown, defM: unknown, ovfM: unknown, idom: unknown, nb: bigint): unknown {
  if ((es === null)) {
    return null;
  } else if (al_truthy((() => {
    const vy = tail(head(es));
    return (
      al_truthy(xaAirR1DomP(head(head(es)), b, idom, nb))
        ? (
          (al_bool((!al_truthy(rawP))) || al_bool((xaAirR1OpSw([sym("var"), vy], swM) <= 61n))) &&
          (
            al_bool((k === 1n)) ||
            (
              (al_bool((!al_truthy(rawP))) && al_bool((xaAirR1OpSw([sym("var"), vy], swM) <= 61n))) ||
              al_bool((xaAirR1YHeadroom(vy, b, rawP, defM, ovfM, idom, nb, 3n) >= k))
            )
          )
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaAirR1LtOkP(tail(es), k, b, rawP, swM, defM, ovfM, idom, nb);
  }
}

/** True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch. */
// local
function xaAirR1UltDomP(v: unknown, b: bigint, ultM: unknown, idom: unknown, nb: bigint): unknown {
  const tb = (ultM.get(v) ?? null);
  return ((!(tb === null)) ? xaAirR1DomP(tb, b, idom, nb) : null);
}

/** Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks. */
// local
function xaAirR1DomS3List(es: unknown, b: bigint, idx: bigint, selfDn: unknown, ctx: unknown): unknown {
  if ((es === null)) {
    return null;
  } else {
    const e = head(es);
    const dn = nth(0n, e);
    const db = nth(1n, e);
    const di = nth(2n, e);
    const idom = al_vec_ref(ctx, 4n);
    const nb = al_vec_ref(ctx, 6n);
    const buseM = al_vec_ref(ctx, 8n);
    const predCnt = al_vec_ref(ctx, 9n);
    const domOk = (
      (!(al_equal(dn, selfDn)))
        ? ((db === b) ? al_bool((di < idx)) : xaAirR1DomP(db, b, idom, nb))
        : null
    );
    const nearOk = (
      al_bool((db === b)) ||
      (
        al_bool((db === 0n)) ||
        (
          al_bool((buseM.get(b) ?? null).has(dn)) ||
          (al_equal((idom.get(b) ?? null), db) && al_equal((predCnt.get(b) ?? null), 1n))
        )
      )
    );
    if ((al_truthy(domOk) && al_truthy(nearOk))) {
      return dn;
    } else {
      return xaAirR1DomS3List(tail(es), b, idx, selfDn, ctx);
    }
  }
}

/** Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`). */
export function xaAirR1AnyDomS3(es: unknown, b: bigint, idx: bigint, defM: unknown, idom: unknown, nb: bigint): unknown {
  if ((es === null)) {
    return null;
  } else {
    const e = head(es);
    const dn = nth(0n, e);
    const db = nth(1n, e);
    const di = nth(2n, e);
    const ins = (defM.get(dn) ?? null);
    if (((!(ins === null)) &&
      al_equal(al_str(xaAirVParamType(head(xaAirInstDsts(ins)))), "i64") &&
      al_truthy(((db === b) ? al_bool((di < idx)) : xaAirR1DomP(db, b, idom, nb))))) {
      return dn;
    } else {
      return xaAirR1AnyDomS3(tail(es), b, idx, defM, idom, nb);
    }
  }
}

/** Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`. */
// local
function xaAirR1DomS3(v: unknown, b: bigint, idx: bigint, selfDn: unknown, ctx: unknown): unknown {
  return xaAirR1DomS3List(((al_vec_ref(ctx, 3n)).get(v) ?? null), b, idx, selfDn, ctx);
}

/** Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`. */
// local
function xaAirR1DomS3aList(es: unknown, k: bigint, b: bigint, idx: bigint, selfDn: unknown, ctx: unknown): unknown {
  if ((es === null)) {
    return null;
  } else {
    const e = head(es);
    const s1 = nth(0n, e);
    const k1 = nth(1n, e);
    const db = nth(2n, e);
    const di = nth(3n, e);
    const dk = al_wrap((k - k1));
    const domOk = (
      (!(al_equal(s1, selfDn)))
        ? (
          (db === b)
            ? al_bool((di < idx))
            : xaAirR1DomP(db, b, al_vec_ref(ctx, 4n), al_vec_ref(ctx, 6n))
        )
        : null
    );
    if ((al_truthy(domOk) &&
      (dk >= 1n) &&
      (dk <= 16n) &&
      al_truthy(xaAirR1UltDomP(s1, b, al_vec_ref(ctx, 5n), al_vec_ref(ctx, 4n), al_vec_ref(ctx, 6n))))) {
      return [sym("bin"), "l.add", [sym("var"), s1], [sym("imm"), dk]];
    } else {
      return xaAirR1DomS3aList(tail(es), k, b, idx, selfDn, ctx);
    }
  }
}

/** Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`). */
export function xaAirOptLvLinMul(op: unknown, qv: unknown, cx: unknown, d: bigint): unknown {
  const r = xaAirOptLvURes(op, al_vec_ref(cx, 3n), 0n);
  const fx_2 = al_vec_ref(cx, 1n);
  if ((d > 4n)) {
    return null;
  } else if (al_equal(r, qv)) {
    return 1n;
  } else if ((!al_truthy(xaAirOptLicmVarP(r)))) {
    return null;
  } else {
    return xaAirOptLvLinMulOp(xaAirOptLoopDefOp(r, fx_2), xaAirOptLoopDefArgs(r, fx_2), qv, cx, d);
  }
}

/** Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops. */
// local
function xaAirOptLvLinMulOp(iop: unknown, as: unknown, qv: unknown, cx: unknown, d: bigint): unknown {
  if ((!(xaListLen(as) === 2n))) {
    return null;
  } else {
    const a0 = xaAirOptLvURes(nth(0n, as), al_vec_ref(cx, 3n), 0n);
    const a1 = xaAirOptLvURes(nth(1n, as), al_vec_ref(cx, 3n), 0n);
    const c0 = xaAirOptLvI64Const(nth(0n, as), cx);
    const c1 = xaAirOptLvI64Const(nth(1n, as), cx);
    if (al_equal(iop, "l.mul")) {
      if ((al_equal(a0, qv) && numberp(c1))) {
        return c1;
      } else if ((al_equal(a1, qv) && numberp(c0))) {
        return c0;
      } else {
        return null;
      }
    } else if (al_equal(iop, "l.shl")) {
      if ((al_equal(a0, qv) && numberp(c1) && (c1 >= 0n) && (c1 <= 30n))) {
        return al_wrap((1n << (c1 & 63n)));
      } else {
        return null;
      }
    } else if ((al_equal(iop, "l.add") || al_equal(iop, "l.sub"))) {
      const k0 = xaAirOptLvLinMul(nth(0n, as), qv, cx, al_wrap((d + 1n)));
      const k1 = xaAirOptLvLinMul(nth(1n, as), qv, cx, al_wrap((d + 1n)));
      if ((numberp(k0) && numberp(k1))) {
        if (al_equal(iop, "l.add")) {
          return (k0 + k1);
        } else {
          return (k0 - k1);
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Candidate variable leaf inside a `lin-mul` expression `pr`. */
export function xaAirOptLvLinMulRoot(pr: unknown, cx: unknown, d: bigint): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  if (((d > 4n) || (!al_truthy(xaAirOptLicmVarP(pr))))) {
    return null;
  } else {
    const iop = xaAirOptLoopDefOp(pr, fx_2);
    const as = xaAirOptLoopDefArgs(pr, fx_2);
    if ((al_equal(iop, "l.mul") && (xaListLen(as) === 2n))) {
      return xaAirOptLvURes(nth((numberp(xaAirOptLvI64Const(nth(1n, as), cx)) ? 0n : 1n), as), pb, 0n);
    } else if ((al_equal(iop, "l.shl") && (xaListLen(as) === 2n))) {
      return xaAirOptLvURes(nth(0n, as), pb, 0n);
    } else if (((al_equal(iop, "l.add") || al_equal(iop, "l.sub")) && (xaListLen(as) === 2n))) {
      return xaAirOptLvLinMulRoot(xaAirOptLvURes(nth(0n, as), pb, 0n), cx, al_wrap((d + 1n)));
    } else {
      return pr;
    }
  }
}

/** Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil. */
export function xaAirOptLvMatchSdiv(r: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  const iop = (al_truthy(xaAirOptLicmVarP(r)) ? xaAirOptLoopDefOp(r, fx_2) : "");
  const as = (al_truthy(xaAirOptLicmVarP(r)) ? xaAirOptLoopDefArgs(r, fx_2) : null);
  if ((al_equal(iop, "l.sdiv") && (xaListLen(as) === 2n))) {
    const d = xaAirOptLvI64Const(nth(1n, as), cx);
    if ((numberp(d) && (d >= 2n) && (d <= 2147483647n))) {
      return cons(xaAirOptLvURes(nth(0n, as), pb, 0n), d);
    } else {
      return null;
    }
  } else if ((al_equal(iop, "l.add") && (xaListLen(as) === 2n))) {
    const a0 = xaAirOptLvURes(nth(0n, as), pb, 0n);
    const a1 = xaAirOptLvURes(nth(1n, as), pb, 0n);
    const s0 = (
      al_truthy(xaAirOptLicmVarP(a0))
        ? (
          al_equal(xaAirOptLoopDefOp(a0, fx_2), "l.shr") &&
          al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(a0, fx_2)), cx), 63n)
        )
        : null
    );
    const s1 = (
      al_truthy(xaAirOptLicmVarP(a1))
        ? (
          al_equal(xaAirOptLoopDefOp(a1, fx_2), "l.shr") &&
          al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(a1, fx_2)), cx), 63n)
        )
        : null
    );
    if (al_truthy(s1)) {
      return xaAirOptLvMatchSdivMulh(a0, xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(a1, fx_2)), pb, 0n), cx);
    } else if (al_truthy(s0)) {
      return xaAirOptLvMatchSdivMulh(a1, xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(a0, fx_2)), pb, 0n), cx);
    } else {
      return null;
    }
  } else if ((al_equal(iop, "l.sar") && (xaListLen(as) === 2n))) {
    const k = xaAirOptLvI64Const(nth(1n, as), cx);
    const sum_2 = xaAirOptLvURes(nth(0n, as), pb, 0n);
    if ((numberp(k) &&
      (k >= 1n) &&
      (k <= 30n) &&
      al_truthy(xaAirOptLicmVarP(sum_2)) &&
      al_equal(xaAirOptLoopDefOp(sum_2, fx_2), "l.add"))) {
      return xaAirOptLvMatchSdivP2(xaAirOptLoopDefArgs(sum_2, fx_2), k, cx);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`. */
// local
function xaAirOptLvMatchSdivMulh(sh: unknown, x: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  const sop = (al_truthy(xaAirOptLicmVarP(sh)) ? xaAirOptLoopDefOp(sh, fx_2) : "");
  const sas = (al_truthy(xaAirOptLicmVarP(sh)) ? xaAirOptLoopDefArgs(sh, fx_2) : null);
  const hasS = (
    al_equal(sop, "l.sar") &&
    (al_bool((xaListLen(sas) === 2n)) && numberp(xaAirOptLvI64Const(nth(1n, sas), cx)))
  );
  const s = (al_truthy(hasS) ? xaAirOptLvI64Const(nth(1n, sas), cx) : 0n);
  const mid = (al_truthy(hasS) ? xaAirOptLvURes(nth(0n, sas), pb, 0n) : sh);
  const mas = (
    (al_truthy(xaAirOptLicmVarP(mid)) && al_equal(xaAirOptLoopDefOp(mid, fx_2), "l.add"))
      ? xaAirOptLoopDefArgs(mid, fx_2)
      : null
  );
  const addX = (
    al_bool((xaListLen(mas) === 2n)) &&
    (
      al_equal(xaAirOptLvURes(nth(0n, mas), pb, 0n), x) ||
      al_equal(xaAirOptLvURes(nth(1n, mas), pb, 0n), x)
    )
  );
  const mh = ((!al_truthy(addX)) ? mid : (al_equal(xaAirOptLvURes(nth(0n, mas), pb, 0n), x) ? xaAirOptLvURes(nth(1n, mas), pb, 0n) : xaAirOptLvURes(nth(0n, mas), pb, 0n)));
  if ((!((s >= 0n) &&
    (s <= 62n) &&
    al_truthy(xaAirOptLicmVarP(mh)) &&
    al_equal(xaAirOptLoopDefOp(mh, fx_2), "l.mulh")))) {
    return null;
  } else {
    const ha = xaAirOptLoopDefArgs(mh, fx_2);
    const h0 = xaAirOptLvURes(nth(0n, ha), pb, 0n);
    const h1 = xaAirOptLvURes(nth(1n, ha), pb, 0n);
    const ms = (al_equal(h0, x) ? xaAirOptLvI64Const(h1, cx) : (al_equal(h1, x) ? xaAirOptLvI64Const(h0, cx) : null));
    if (((!numberp(ms)) || (!(al_eq(al_bool((ms < 0n)), addX))))) {
      return null;
    } else {
      const mu = ((ms < 0n) ? (ms + 18446744073709551616n) : ms);
      const d = ((mu > 0n) ? al_div((xaAirOptLvPow2(al_wrap((64n + s)), 1n) + (mu - 1n)), mu) : 0n);
      const mg = (((d >= 3n) && (d <= 2147483647n)) ? xaAirOptSdivMagic(d) : null);
      if ((pairp(mg) && (head(mg) === s) && (xaAirOptI64Wrap(tail(mg)) === ms))) {
        return cons(x, d);
      } else {
        return null;
      }
    }
  }
}

/** Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend. */
// local
function xaAirOptLvMatchSdivP2(as: unknown, k: bigint, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  const a0 = xaAirOptLvURes(nth(0n, as), pb, 0n);
  const a1 = xaAirOptLvURes(nth(1n, as), pb, 0n);
  if (al_truthy(xaAirOptLvSdivP2Adj(a1, a0, k, fx_2, pb, cx))) {
    return cons(a0, al_wrap((1n << (k & 63n))));
  } else if (al_truthy(xaAirOptLvSdivP2Adj(a0, a1, k, fx_2, pb, cx))) {
    return cons(a1, al_wrap((1n << (k & 63n))));
  } else {
    return null;
  }
}

/** True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`. */
// local
function xaAirOptLvSdivP2Adj(adj: unknown, x: unknown, k: bigint, fx_2: unknown, pb: unknown, cx: unknown): unknown {
  if ((!(al_truthy(xaAirOptLicmVarP(adj)) && al_equal(xaAirOptLoopDefOp(adj, fx_2), "l.shr")))) {
    return null;
  } else {
    const as = xaAirOptLoopDefArgs(adj, fx_2);
    const sh = xaAirOptLvI64Const(nth(1n, as), cx);
    const in_ = xaAirOptLvURes(nth(0n, as), pb, 0n);
    return (
      ((k === 1n) && al_equal(sh, 63n) && al_equal(in_, x))
        ? true
        : (
          (k >= 2n)
            ? (
              al_equal(sh, al_wrap((64n - k)))
                ? (
                  al_truthy(xaAirOptLicmVarP(in_))
                    ? (
                      al_equal(xaAirOptLoopDefOp(in_, fx_2), "l.sar") &&
                      (
                        al_equal(xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(in_, fx_2)), pb, 0n), x) &&
                        al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(in_, fx_2)), cx), 63n)
                      )
                    )
                    : null
                )
                : null
            )
            : null
        )
    );
  }
}

/** Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil. */
export function xaAirOptLvMatchFdiv(r: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  if ((!(al_truthy(xaAirOptLicmVarP(r)) && al_equal(xaAirOptLoopDefOp(r, fx_2), "l.add")))) {
    return null;
  } else {
    const as = xaAirOptLoopDefArgs(r, fx_2);
    const a0 = xaAirOptLvURes(nth(0n, as), pb, 0n);
    const a1 = xaAirOptLvURes(nth(1n, as), pb, 0n);
    const r1 = xaAirOptLvMatchFdivPair(a0, a1, cx);
    if (al_truthy(r1)) {
      return r1;
    } else {
      return xaAirOptLvMatchFdivPair(a1, a0, cx);
    }
  }
}

/** Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order. */
// local
function xaAirOptLvMatchFdivPair(qt: unknown, adj: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  if ((!(al_truthy(xaAirOptLicmVarP(adj)) &&
    al_equal(xaAirOptLoopDefOp(adj, fx_2), "l.sar") &&
    al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(adj, fx_2)), cx), 63n)))) {
    return null;
  } else {
    const sr = xaAirOptLvMatchSrem(xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(adj, fx_2)), pb, 0n), cx);
    if ((pairp(sr) && al_equal(nth(2n, sr), qt))) {
      return cons(nth(0n, sr), nth(1n, sr));
    } else {
      return null;
    }
  }
}

/** Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil. */
export function xaAirOptLvMatchFmod(r: unknown, tagP: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  const iop = (al_truthy(xaAirOptLicmVarP(r)) ? xaAirOptLoopDefOp(r, fx_2) : "");
  const as = (al_truthy(xaAirOptLicmVarP(r)) ? xaAirOptLoopDefArgs(r, fx_2) : null);
  if (((!al_truthy(tagP)) && al_equal(iop, "l.add") && (xaListLen(as) === 2n))) {
    const a0 = xaAirOptLvURes(nth(0n, as), pb, 0n);
    const a1 = xaAirOptLvURes(nth(1n, as), pb, 0n);
    const m1 = xaAirOptLvMatchFmodPair(a0, a1, cx);
    if (al_truthy(m1)) {
      return m1;
    } else {
      return xaAirOptLvMatchFmodPair(a1, a0, cx);
    }
  } else if ((al_equal(iop, "l.sub") && (xaListLen(as) === 2n))) {
    const x = xaAirOptLvURes(nth(0n, as), pb, 0n);
    const pr = xaAirOptLvURes(nth(1n, as), pb, 0n);
    const qv0 = xaAirOptLvLinMulRoot(pr, cx, 0n);
    const sh3 = (
      al_truthy(tagP)
        ? (
          al_truthy(xaAirOptLicmVarP(qv0))
            ? (
              al_equal(xaAirOptLoopDefOp(qv0, fx_2), "l.shl") &&
              al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(qv0, fx_2)), cx), 3n)
            )
            : null
        )
        : null
    );
    const qv = (al_truthy(sh3) ? xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(qv0, fx_2)), pb, 0n) : qv0);
    const fd = ((qv === null) ? null : xaAirOptLvMatchFdiv(qv, cx));
    const xm = (
      pairp(fd)
        ? (
          (!al_truthy(tagP))
            ? al_equal(head(fd), x)
            : al_or(
              (
                al_truthy(xaAirOptLicmVarP(head(fd)))
                  ? (
                    al_equal(xaAirOptLoopDefOp(head(fd), fx_2), "l.sar") &&
                    (
                      al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(head(fd), fx_2)), cx), 3n) &&
                      al_equal(xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(head(fd), fx_2)), pb, 0n), x)
                    )
                  )
                  : null
              ),
              () => (
                al_truthy(xaAirOptLicmVarP(x))
                  ? (
                    al_equal(xaAirOptLoopDefOp(x, fx_2), "l.shl") &&
                    (
                      al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(x, fx_2)), cx), 3n) &&
                      al_equal(xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(x, fx_2)), pb, 0n), head(fd))
                    )
                  )
                  : null
              )
            )
        )
        : null
    );
    const want = (pairp(fd) ? ((al_truthy(tagP) && (!al_truthy(sh3))) ? (8n * tail(fd)) : tail(fd)) : null);
    if ((al_truthy(xm) && al_equal(xaAirOptLvLinMul(pr, qv0, cx, 0n), want))) {
      return cons(x, tail(fd));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order. */
// local
function xaAirOptLvMatchFmodPair(rem: unknown, adj: unknown, cx: unknown): unknown {
  const fx_2 = al_vec_ref(cx, 1n);
  const pb = al_vec_ref(cx, 3n);
  if ((!(al_truthy(xaAirOptLicmVarP(adj)) && al_equal(xaAirOptLoopDefOp(adj, fx_2), "l.and")))) {
    return null;
  } else {
    const aa = xaAirOptLoopDefArgs(adj, fx_2);
    const sr = xaAirOptLvMatchSrem(rem, cx);
    const d = (pairp(sr) ? nth(1n, sr) : null);
    const a0 = xaAirOptLvURes(nth(0n, aa), pb, 0n);
    const a1 = xaAirOptLvURes(nth(1n, aa), pb, 0n);
    const sgn = ((numberp(d) && al_equal(xaAirOptLvI64Const(a1, cx), d)) ? a0 : ((numberp(d) && al_equal(xaAirOptLvI64Const(a0, cx), d)) ? a1 : null));
    if (((!(sgn === null)) &&
      al_truthy(xaAirOptLicmVarP(sgn)) &&
      al_equal(xaAirOptLoopDefOp(sgn, fx_2), "l.sar") &&
      al_equal(xaAirOptLvURes(nth(0n, xaAirOptLoopDefArgs(sgn, fx_2)), pb, 0n), rem) &&
      al_equal(xaAirOptLvI64Const(nth(1n, xaAirOptLoopDefArgs(sgn, fx_2)), cx), 63n))) {
      return cons(nth(0n, sr), d);
    } else {
      return null;
    }
  }
}

/** Unwrap any nested `'idg` wrappers to get the inner node. */
export function xaAirOptLvI32Unwrap(nd: unknown): unknown {
  if ((pairp(nd) && al_eq(head(nd), sym("idg")))) {
    return xaAirOptLvI32Unwrap(nth(2n, nd));
  } else {
    return nd;
  }
}

/** Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`). */
export function xaAirOptLvI32GetIv(nd: unknown, ivmap: unknown): unknown {
  if ((pairp(nd) && al_eq(head(nd), sym("ic")))) {
    return cons(nth(1n, nd), nth(1n, nd));
  } else if ((pairp(nd) && al_eq(head(nd), sym("idg")) && (!(ivmap === null)) && ivmap.has(nth(1n, nd)))) {
    return (ivmap.get(nth(1n, nd)) ?? null);
  } else if (((!(ivmap === null)) && ivmap.has(("iv:" + al_str(nd))))) {
    return (ivmap.get(("iv:" + al_str(nd))) ?? null);
  } else {
    return cons(-2147483648n, 2147483647n);
  }
}

/** Deduplicated trace load names in order from load leaves `ls`. */
export function xaAirOptLvI32Lnames(ls: unknown, acc: unknown, seen: unknown): unknown {
  if ((ls === null)) {
    return reverse(acc);
  } else if (seen.has(nth(8n, head(ls)))) {
    return xaAirOptLvI32Lnames(tail(ls), acc, seen);
  } else {
    return xaAirOptLvI32Lnames(tail(ls), cons(nth(8n, head(ls)), acc), mapPut(seen, nth(8n, head(ls)), true));
  }
}

/** Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil. */
export function xaAirOptLvSvSmallDiv(vx: unknown, hi: unknown, d: unknown, ks: unknown, vty: unknown, ms: unknown, fx_2: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const k = head(ks);
    const p2 = al_wrap((1n << (k & 63n)));
    const m = al_div((p2 + (d - 1n)), d);
    const rem = ((m * d) - p2);
    if ((((hi * m) < 4294967296n) && ((hi * rem) < p2))) {
      const cm = xaAirOptLvSvIc(m, vty, ms, fx_2);
      const pr = xaAirOptLoopEmit(tail(cm), "lv_dm", vty, "v.mul", [vx, head(cm)], fx_2);
      return xaAirOptLoopEmit(tail(pr), "lv_ds", vty, "v.shr", [head(pr), [sym("imm-i"), k]], fx_2);
    } else {
      return xaAirOptLvSvSmallDiv(vx, hi, d, tail(ks), vty, ms, fx_2);
    }
  }
}

/** True when block `b` has the `loop-header` attribute. */
// local
function xaR8mlLhP(blk: unknown): unknown {
  return xaAirVHasAttrP(xaAirBlkAttrs(blk), "loop-header");
}

/** Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate). */
// local
function xaR8mlCountLh(blocks: readonly unknown[], i: bigint, n: bigint, c: bigint): unknown {
  if ((i >= n)) {
    return c;
  } else if (al_truthy(xaR8mlLhP(al_vec_ref(blocks, i)))) {
    return xaR8mlCountLh(blocks, al_wrap((i + 1n)), n, al_wrap((c + 1n)));
  } else {
    return xaR8mlCountLh(blocks, al_wrap((i + 1n)), n, c);
  }
}

/** Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`. */
// local
function xaR8mlDefsInsts(insts: readonly unknown[], i: bigint, n: bigint, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const op = al_str(xaAirInstOp(ins));
    if ((pairp(ds) &&
      (tail(ds) === null) &&
      (xaAirInstAttrs(ins) === null) &&
      (al_equal(op, "l.sub") ||
        al_equal(op, "l.add") ||
        al_equal(op, "l.ptr.add") ||
        al_equal(op, "l.trunc")))) {
      return xaR8mlDefsInsts(insts, al_wrap((i + 1n)), n, mapPut(m, xaAirVDstName(head(ds)), ins));
    } else {
      return xaR8mlDefsInsts(insts, al_wrap((i + 1n)), n, m);
    }
  }
}

/** Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name. */
// local
function xaR8mlScanBlks(blocks: readonly unknown[], i: bigint, n: bigint, defM: unknown, pcM: unknown): unknown {
  if ((i >= n)) {
    return cons(defM, pcM);
  } else {
    const blk = al_vec_ref(blocks, i);
    const iv = xaAirBlkInsts(blk);
    const dm1 = xaR8mlDefsInsts(iv, 0n, al_len(iv), defM);
    const tm = xaAirBlkTerm(blk);
    const pc1 = ((tm === null) ? pcM : xaR8mlCountTermPreds(xaAirTermArgs(tm), pcM));
    return xaR8mlScanBlks(blocks, al_wrap((i + 1n)), n, dm1, pc1);
  }
}

/** Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`. */
// local
function xaR8mlCountTermPreds(xs: unknown, pcM: unknown): unknown {
  if ((xs === null)) {
    return pcM;
  } else {
    const a = head(xs);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    if (al_eq(tg, sym("blk-ref"))) {
      const tn = xaAirVOpArg1(a);
      return xaR8mlCountTermPreds(tail(xs), mapPut(pcM, tn, al_wrap(((pcM.has(tn) ? (pcM.get(tn) ?? null) : 0n) + 1n))));
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaR8mlCountTermPreds(cons(nth(2n, a), tail(xs)), pcM);
    } else {
      return xaR8mlCountTermPreds(tail(xs), pcM);
    }
  }
}

/** True when any operand in worklist `wl` references variable name `vn`. */
// local
function xaR8mlOpsUseP(wl: unknown, vn: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const a = head(wl);
    const r = tail(wl);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    if ((al_eq(tg, sym("var")) && al_equal(xaAirVOpArg1(a), vn))) {
      return true;
    } else if (al_eq(tg, sym("blk-ref"))) {
      return xaR8mlOpsUseP(xaAppendFast(xaAirVOpArg2(a), r), vn);
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaR8mlOpsUseP(cons(nth(2n, a), r), vn);
    } else {
      return xaR8mlOpsUseP(r, vn);
    }
  }
}

/** True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`. */
// local
function xaR8mlUsedOutsideP(blocks: readonly unknown[], i: bigint, n: bigint, skipM: unknown, vn: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, i);
    if (skipM.has(xaAirBlkName(blk))) {
      return xaR8mlUsedOutsideP(blocks, al_wrap((i + 1n)), n, skipM, vn);
    } else {
      const iv = xaAirBlkInsts(blk);
      const tm = xaAirBlkTerm(blk);
      const hit = al_or(
        xaR8mlInstsUseP(iv, 0n, al_len(iv), vn),
        () => ((!(tm === null)) ? xaR8mlOpsUseP(xaAirTermArgs(tm), vn) : null)
      );
      if (al_truthy(hit)) {
        return true;
      } else {
        return xaR8mlUsedOutsideP(blocks, al_wrap((i + 1n)), n, skipM, vn);
      }
    }
  }
}

/** True when any instruction in `insts[i..n)` uses variable `vn`. */
// local
function xaR8mlInstsUseP(insts: readonly unknown[], i: bigint, n: bigint, vn: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaR8mlOpsUseP(xaAirInstArgs(al_vec_ref(insts, i)), vn))) {
    return true;
  } else {
    return xaR8mlInstsUseP(insts, al_wrap((i + 1n)), n, vn);
  }
}

/** Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`. */
// local
function xaR8mlAddr(op: unknown, args: unknown, iv: unknown, ldefM: unknown): unknown {
  if ((al_equal(op, "l.loadx") || al_equal(op, "l.storex"))) {
    const bp = nth(1n, args);
    const ix = nth(2n, args);
    const sc = nth(3n, args);
    const dp = nth(4n, args);
    if ((al_eq(xaAirVOpTag(bp), sym("var")) &&
      al_eq(xaAirVOpTag(ix), sym("var")) &&
      al_equal(xaAirVOpArg1(ix), iv) &&
      al_equal(sc, [sym("imm-i"), 1n]) &&
      al_eq(xaAirVOpTag(dp), sym("imm-i")) &&
      (xaAirVOpArg1(dp) >= 0n) &&
      (xaAirVOpArg1(dp) <= 65536n))) {
      return cons(bp, xaAirVOpArg1(dp));
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.load") || al_equal(op, "l.store"))) {
    const bp = nth(1n, args);
    const of_ = nth(2n, args);
    if ((al_eq(xaAirVOpTag(bp), sym("var")) &&
      al_eq(xaAirVOpTag(of_), sym("var")) &&
      al_equal(xaAirVOpArg1(of_), iv))) {
      return cons(bp, 0n);
    } else if ((al_eq(xaAirVOpTag(bp), sym("var")) &&
      al_eq(xaAirVOpTag(of_), sym("var")) &&
      ldefM.has(xaAirVOpArg1(of_)))) {
      const ai = (ldefM.get(xaAirVOpArg1(of_)) ?? null);
      const aa = xaAirInstArgs(ai);
      if ((!(al_equal(al_str(xaAirInstOp(ai)), "l.add")))) {
        return null;
      } else if ((al_eq(xaAirVOpTag(nth(0n, aa)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, aa)), iv) &&
        al_eq(xaAirVOpTag(nth(1n, aa)), sym("imm-i")) &&
        (xaAirVOpArg1(nth(1n, aa)) >= 0n) &&
        (xaAirVOpArg1(nth(1n, aa)) <= 65536n))) {
        return cons(bp, xaAirVOpArg1(nth(1n, aa)));
      } else if ((al_eq(xaAirVOpTag(nth(1n, aa)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, aa)), iv) &&
        al_eq(xaAirVOpTag(nth(0n, aa)), sym("imm-i")) &&
        (xaAirVOpArg1(nth(0n, aa)) >= 0n) &&
        (xaAirVOpArg1(nth(0n, aa)) <= 65536n))) {
        return cons(bp, xaAirVOpArg1(nth(0n, aa)));
      } else {
        return null;
      }
    } else if ((al_eq(xaAirVOpTag(bp), sym("var")) &&
      al_eq(xaAirVOpTag(of_), sym("imm-i")) &&
      (xaAirVOpArg1(of_) >= 0n) &&
      (xaAirVOpArg1(of_) <= 65536n) &&
      ldefM.has(xaAirVOpArg1(bp)))) {
      const pi = (ldefM.get(xaAirVOpArg1(bp)) ?? null);
      const pa = xaAirInstArgs(pi);
      if ((al_equal(al_str(xaAirInstOp(pi)), "l.ptr.add") &&
        al_eq(xaAirVOpTag(nth(0n, pa)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, pa)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, pa)), iv))) {
        return cons(nth(0n, pa), xaAirVOpArg1(of_));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
 * Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
 */
// local
function xaR8mlMatchQhdr(blk: unknown, defM: unknown): unknown {
  const ps = xaAirBlkParams(blk);
  const tm = xaAirBlkTerm(blk);
  const iv = xaAirBlkInsts(blk);
  const ni = al_len(iv);
  if ((!(al_truthy(xaR8mlLhP(blk)) &&
    pairp(ps) &&
    (tail(ps) === null) &&
    al_equal(al_str(xaAirVParamType(head(ps))), "i64") &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "br") &&
    (ni >= 1n) &&
    (ni <= 2n)))) {
    return null;
  } else {
    const pnm = xaAirVParamName(head(ps));
    const targs = xaAirTermArgs(tm);
    const cOp = nth(0n, targs);
    const tb = nth(1n, targs);
    const fb = nth(2n, targs);
    const ci = al_vec_ref(iv, al_wrap((ni - 1n)));
    const cds = xaAirInstDsts(ci);
    const cas = xaAirInstArgs(ci);
    if ((!(al_eq(xaAirVOpTag(cOp), sym("var")) &&
      pairp(cds) &&
      (tail(cds) === null) &&
      al_equal(xaAirVDstName(head(cds)), xaAirVOpArg1(cOp)) &&
      al_equal(al_str(xaAirInstOp(ci)), "l.le") &&
      (xaAirVOpArg2(tb) === null) &&
      al_equal(xaAirVOpArg2(fb), [[sym("var"), pnm]])))) {
      return null;
    } else {
      const c0 = nth(0n, cas);
      const c1 = nth(1n, cas);
      if (((ni === 1n) &&
        al_eq(xaAirVOpTag(c0), sym("var")) &&
        al_equal(xaAirVOpArg1(c0), pnm) &&
        al_eq(xaAirVOpTag(c1), sym("imm-i")) &&
        numberp(xaAirVOpArg1(c1)) &&
        (!f64p(xaAirVOpArg1(c1))) &&
        (xaAirVOpArg1(c1) >= 0n) &&
        (xaAirVOpArg1(c1) <= 2147483639n))) {
        return [pnm, [sym("imm-i"), (xaAirVOpArg1(c1) + 8n)], xaAirVOpArg1(tb), fb, null];
      } else if (((ni === 1n) &&
        al_eq(xaAirVOpTag(c0), sym("var")) &&
        al_equal(xaAirVOpArg1(c0), pnm) &&
        al_eq(xaAirVOpTag(c1), sym("var")) &&
        defM.has(xaAirVOpArg1(c1)))) {
        const si = (defM.get(xaAirVOpArg1(c1)) ?? null);
        const sa = xaAirInstArgs(si);
        if ((al_equal(al_str(xaAirInstOp(si)), "l.sub") && al_equal(nth(1n, sa), [sym("imm-i"), 8n]))) {
          return [pnm, nth(0n, sa), xaAirVOpArg1(tb), fb, null];
        } else {
          return null;
        }
      } else if ((ni === 2n)) {
        const a0 = al_vec_ref(iv, 0n);
        const a0d = xaAirInstDsts(a0);
        const a0a = xaAirInstArgs(a0);
        if ((al_equal(al_str(xaAirInstOp(a0)), "l.add") &&
          pairp(a0d) &&
          (tail(a0d) === null) &&
          al_eq(xaAirVOpTag(c0), sym("var")) &&
          al_equal(xaAirVOpArg1(c0), xaAirVDstName(head(a0d))) &&
          ((al_eq(xaAirVOpTag(nth(0n, a0a)), sym("var")) &&
              al_equal(xaAirVOpArg1(nth(0n, a0a)), pnm) &&
              al_equal(nth(1n, a0a), [sym("imm-i"), 8n])) ||
            (al_eq(xaAirVOpTag(nth(1n, a0a)), sym("var")) &&
              al_equal(xaAirVOpArg1(nth(1n, a0a)), pnm) &&
              al_equal(nth(0n, a0a), [sym("imm-i"), 8n]))))) {
          return [pnm, c1, xaAirVOpArg1(tb), fb, xaAirVDstName(head(a0d))];
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil. */
// local
function xaR8mlMatchBhdr(blk: unknown, wantN: unknown): unknown {
  const ps = xaAirBlkParams(blk);
  const tm = xaAirBlkTerm(blk);
  const iv = xaAirBlkInsts(blk);
  if ((!(al_truthy(xaR8mlLhP(blk)) &&
    pairp(ps) &&
    (tail(ps) === null) &&
    al_equal(al_str(xaAirVParamType(head(ps))), "i64") &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "br") &&
    (al_len(iv) === 1n)))) {
    return null;
  } else {
    const pnm = xaAirVParamName(head(ps));
    const targs = xaAirTermArgs(tm);
    const ci = al_vec_ref(iv, 0n);
    const cds = xaAirInstDsts(ci);
    const cas = xaAirInstArgs(ci);
    if ((al_eq(xaAirVOpTag(nth(0n, targs)), sym("var")) &&
      pairp(cds) &&
      (tail(cds) === null) &&
      al_equal(xaAirVDstName(head(cds)), xaAirVOpArg1(nth(0n, targs))) &&
      al_equal(al_str(xaAirInstOp(ci)), "l.lt") &&
      al_eq(xaAirVOpTag(nth(0n, cas)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, cas)), pnm) &&
      al_equal(nth(1n, cas), wantN) &&
      (xaAirVOpArg2(nth(1n, targs)) === null))) {
      return [pnm, xaAirVOpArg1(nth(1n, targs)), nth(2n, targs)];
    } else {
      return null;
    }
  }
}

/** Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil. */
// local
function xaR8mlMatchCopyBody(blk: unknown, hdrNm: unknown, iv: unknown, mty: unknown, step: bigint): unknown {
  const tm = xaAirBlkTerm(blk);
  const insts = xaAirBlkInsts(blk);
  if ((!((xaAirBlkParams(blk) === null) &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "jump")))) {
    return null;
  } else {
    const jb = nth(0n, xaAirTermArgs(tm));
    const ja = xaAirVOpArg2(jb);
    const ldef = xaR8mlDefsInsts(insts, 0n, al_len(insts), new Map());
    if ((!(al_equal(xaAirVOpArg1(jb), hdrNm) &&
      pairp(ja) &&
      (tail(ja) === null) &&
      al_eq(xaAirVOpTag(head(ja)), sym("var")) &&
      ldef.has(xaAirVOpArg1(head(ja)))))) {
      return null;
    } else {
      const si = (ldef.get(xaAirVOpArg1(head(ja))) ?? null);
      const sa = xaAirInstArgs(si);
      const stepOk = (
        al_equal(al_str(xaAirInstOp(si)), "l.add") &&
        (
          (
            al_eq(xaAirVOpTag(nth(0n, sa)), sym("var")) &&
            (al_equal(xaAirVOpArg1(nth(0n, sa)), iv) && al_equal(nth(1n, sa), [sym("imm-i"), step]))
          ) ||
          (
            al_eq(xaAirVOpTag(nth(1n, sa)), sym("var")) &&
            (al_equal(xaAirVOpArg1(nth(1n, sa)), iv) && al_equal(nth(0n, sa), [sym("imm-i"), step]))
          )
        )
      );
      if ((!al_truthy(stepOk))) {
        return null;
      } else {
        return xaR8mlScanCopyBody(insts, 0n, al_len(insts), iv, mty, ldef, null, null);
      }
    }
  }
}

/** Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load. */
// local
function xaR8mlScanCopyBody(insts: readonly unknown[], i: bigint, n: bigint, iv: unknown, mty: unknown, ldef: unknown, ldInfo: unknown, stInfo: unknown): unknown {
  if ((i >= n)) {
    if (((!(ldInfo === null)) && (!(stInfo === null)))) {
      return [nth(1n, ldInfo), nth(2n, ldInfo), head(stInfo), tail(stInfo)];
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    if ((!(xaAirInstAttrs(ins) === null))) {
      return null;
    } else if ((al_equal(op, "l.add") || al_equal(op, "l.ptr.add"))) {
      return xaR8mlScanCopyBody(insts, al_wrap((i + 1n)), n, iv, mty, ldef, ldInfo, stInfo);
    } else if (((al_equal(op, "l.load") || al_equal(op, "l.loadx")) &&
      (ldInfo === null) &&
      (stInfo === null) &&
      pairp(ds) &&
      (tail(ds) === null) &&
      al_equal(al_str(xaAirVParamType(head(ds))), mty))) {
      const ad = xaR8mlAddr(op, as, iv, ldef);
      if ((ad === null)) {
        return null;
      } else {
        return xaR8mlScanCopyBody(insts, al_wrap((i + 1n)), n, iv, mty, ldef, [xaAirVDstName(head(ds)), head(ad), tail(ad)], null);
      }
    } else if (((al_equal(op, "l.store") || al_equal(op, "l.storex")) &&
      (!(ldInfo === null)) &&
      (stInfo === null) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, as))), mty))) {
      const vop = (al_equal(op, "l.store") ? nth(3n, as) : nth(5n, as));
      const ad = xaR8mlAddr(op, as, iv, ldef);
      if (((!(ad === null)) &&
        al_eq(xaAirVOpTag(vop), sym("var")) &&
        al_equal(xaAirVOpArg1(vop), nth(0n, ldInfo)))) {
        return xaR8mlScanCopyBody(insts, al_wrap((i + 1n)), n, iv, mty, ldef, ldInfo, ad);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`). */
// local
function xaR8mlZeroValP(v: unknown, ldef: unknown): unknown {
  if (al_equal(v, [sym("imm-i"), 0n])) {
    return true;
  } else if ((al_eq(xaAirVOpTag(v), sym("var")) && ldef.has(xaAirVOpArg1(v)))) {
    const ti = (ldef.get(xaAirVOpArg1(v)) ?? null);
    return (
      al_equal(al_str(xaAirInstOp(ti)), "l.trunc") &&
      al_equal(nth(1n, xaAirInstArgs(ti)), [sym("imm-i"), 0n])
    );
  } else {
    return null;
  }
}

/** Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil. */
// local
function xaR8mlMatchZeroBody(blk: unknown, hdrNm: unknown, iv: unknown, mty: unknown, step: bigint, hdrStepVar: unknown): unknown {
  const tm = xaAirBlkTerm(blk);
  const insts = xaAirBlkInsts(blk);
  if ((!((xaAirBlkParams(blk) === null) &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "jump")))) {
    return null;
  } else {
    const jb = nth(0n, xaAirTermArgs(tm));
    const ja = xaAirVOpArg2(jb);
    const ldef = xaR8mlDefsInsts(insts, 0n, al_len(insts), new Map());
    if ((!(al_equal(xaAirVOpArg1(jb), hdrNm) &&
      pairp(ja) &&
      (tail(ja) === null) &&
      al_eq(xaAirVOpTag(head(ja)), sym("var"))))) {
      return null;
    } else {
      const jnm = xaAirVOpArg1(head(ja));
      const stepOk = (
        ((!(hdrStepVar === null)) && al_equal(jnm, hdrStepVar))
          ? true
          : (
            ldef.has(jnm)
              ? (() => {
                const si = (ldef.get(jnm) ?? null);
                const sa = xaAirInstArgs(si);
                return (
                  al_equal(al_str(xaAirInstOp(si)), "l.add") &&
                  (
                    (
                      al_eq(xaAirVOpTag(nth(0n, sa)), sym("var")) &&
                      (al_equal(xaAirVOpArg1(nth(0n, sa)), iv) && al_equal(nth(1n, sa), [sym("imm-i"), step]))
                    ) ||
                    (
                      al_eq(xaAirVOpTag(nth(1n, sa)), sym("var")) &&
                      (al_equal(xaAirVOpArg1(nth(1n, sa)), iv) && al_equal(nth(0n, sa), [sym("imm-i"), step]))
                    )
                  )
                );
              })()
              : null
          )
      );
      if ((!al_truthy(stepOk))) {
        return null;
      } else {
        return xaR8mlScanZeroBody(insts, 0n, al_len(insts), iv, mty, ldef, null);
      }
    }
  }
}

/** Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store. */
// local
function xaR8mlScanZeroBody(insts: readonly unknown[], i: bigint, n: bigint, iv: unknown, mty: unknown, ldef: unknown, stInfo: unknown): unknown {
  if ((i >= n)) {
    return stInfo;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if ((!(xaAirInstAttrs(ins) === null))) {
      return null;
    } else if ((al_equal(op, "l.add") || al_equal(op, "l.ptr.add") || al_equal(op, "l.trunc"))) {
      return xaR8mlScanZeroBody(insts, al_wrap((i + 1n)), n, iv, mty, ldef, stInfo);
    } else if (((al_equal(op, "l.store") || al_equal(op, "l.storex")) &&
      (stInfo === null) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, as))), mty))) {
      const vop = (al_equal(op, "l.store") ? nth(3n, as) : nth(5n, as));
      const ad = xaR8mlAddr(op, as, iv, ldef);
      if (((!(ad === null)) && (tail(ad) === 0n) && al_truthy(xaR8mlZeroValP(vop, ldef)))) {
        return xaR8mlScanZeroBody(insts, al_wrap((i + 1n)), n, iv, mty, ldef, ad);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`. */
// local
function xaR8mlPc(pcM: unknown, bn: unknown): unknown {
  if (pcM.has(bn)) {
    return (pcM.get(bn) ?? null);
  } else {
    return 0n;
  }
}

/** Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`. */
// local
function xaR8mlRedirBref(opnd: unknown, oldNm: unknown, newNm: unknown, wantZeroP: unknown): unknown {
  if ((pairp(opnd) && al_eq(xaAirVOpTag(opnd), sym("blk-ref")) && al_equal(xaAirVOpArg1(opnd), oldNm))) {
    if ((al_truthy(wantZeroP) && (!(al_equal(xaAirVOpArg2(opnd), [[sym("imm-i"), 0n]]))))) {
      return opnd;
    } else {
      return [sym("blk-ref"), newNm, (al_truthy(wantZeroP) ? null : xaAirVOpArg2(opnd))];
    }
  } else {
    return opnd;
  }
}

/** Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`. */
// local
function xaR8mlRedirOp(opnd: unknown, oldNm: unknown, newNm: unknown, wantZeroP: unknown): unknown {
  if ((pairp(opnd) && al_eq(xaAirVOpTag(opnd), sym("sw-arm")))) {
    return [sym("sw-arm"), nth(1n, opnd), xaR8mlRedirBref(nth(2n, opnd), oldNm, newNm, wantZeroP)];
  } else {
    return xaR8mlRedirBref(opnd, oldNm, newNm, wantZeroP);
  }
}

/** Apply `xa-r8ml-redir-op` across a terminator's argument list. */
// local
function xaR8mlRedirArgs(xs: unknown, oldNm: unknown, newNm: unknown, wantZeroP: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaR8mlRedirArgs(tail(xs), oldNm, newNm, wantZeroP, cons(xaR8mlRedirOp(head(xs), oldNm, newNm, wantZeroP), acc));
  }
}

/** Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`. */
// local
function xaR8mlRedirBlks(blocks: readonly unknown[], i: bigint, n: bigint, skipNm: unknown, oldNm: unknown, newNm: unknown, wantZeroP: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, i);
    const bn = xaAirBlkName(blk);
    const tm = xaAirBlkTerm(blk);
    if ((al_equal(bn, skipNm) || (tm === null))) {
      return xaR8mlRedirBlks(blocks, al_wrap((i + 1n)), n, skipNm, oldNm, newNm, wantZeroP, cons(blk, acc));
    } else {
      const nargs = xaR8mlRedirArgs(xaAirTermArgs(tm), oldNm, newNm, wantZeroP, null);
      return xaR8mlRedirBlks(blocks, al_wrap((i + 1n)), n, skipNm, oldNm, newNm, wantZeroP, cons(
        xaAirMkBlk(
          xaAirBlkId(blk),
          bn,
          xaAirBlkParams(blk),
          xaAirBlkInsts(blk),
          xaAirMkTerm(xaAirTermOp(tm), nargs, xaAirTermSrc(tm), xaAirTermAttrs(tm)),
          xaAirBlkAttrs(blk)
        ),
        acc
      ));
    }
  }
}

/** Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs. */
// local
function xaR8mlMarkCold(blocks: readonly unknown[], idx: bigint): unknown {
  const b = al_vec_ref(blocks, idx);
  const at = xaAirBlkAttrs(b);
  if (al_truthy(xaAirVHasAttrP(at, "cold"))) {
    return blocks;
  } else {
    return vecSet(
      blocks,
      idx,
      xaAirMkBlk(
        xaAirBlkId(b),
        xaAirBlkName(b),
        xaAirBlkParams(b),
        xaAirBlkInsts(b),
        xaAirBlkTerm(b),
        cons("cold", at)
      )
    );
  }
}

/**
 * Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
 * preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
 */
// local
function xaR8mlRebindQhdr(blocks: readonly unknown[], idx: bigint, iv: unknown, newLim: unknown): unknown {
  const b = al_vec_ref(blocks, idx);
  const insts = xaAirBlkInsts(b);
  if ((!(al_len(insts) === 1n))) {
    return blocks;
  } else {
    const ci = al_vec_ref(insts, 0n);
    const i1 = xaAirMkInst(
      xaAirInstDsts(ci),
      "l.le",
      [[sym("var"), iv], [sym("var"), newLim]],
      xaAirInstFacts(ci),
      xaAirInstSrc(ci),
      xaAirInstAttrs(ci)
    );
    return vecSet(
      blocks,
      idx,
      xaAirMkBlk(
        xaAirBlkId(b),
        xaAirBlkName(b),
        xaAirBlkParams(b),
        xaAirListToVec([i1]),
        xaAirBlkTerm(b),
        xaAirBlkAttrs(b)
      )
    );
  }
}

/**
 * Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
 * chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
 */
// local
function xaR8mlConstCopyTail(src: unknown, dsrc: bigint, dst: unknown, ddst: bigint, off: bigint, rem: bigint, pfx: unknown, k: bigint, acc: unknown): unknown {
  if ((rem <= 0n)) {
    return acc;
  } else {
    const w = ((rem >= 8n) ? 8n : ((rem >= 4n) ? 4n : ((rem >= 2n) ? 2n : 1n)));
    const mty = ((w === 8n) ? "i64" : ((w === 4n) ? "i32" : ((w === 2n) ? "i16" : "i8")));
    const vn = (pfx + ("t" + al_str(k)));
    const ld = xaAirMkInst(
      [[vn, mty]],
      "l.load",
      [[sym("imm-type"), mty], src, [sym("imm-i"), al_wrap((dsrc + off))]],
      null,
      null,
      null
    );
    const st = xaAirMkInst(
      null,
      "l.store",
      [[sym("imm-type"), mty], dst, [sym("imm-i"), al_wrap((ddst + off))], [sym("var"), vn]],
      null,
      null,
      null
    );
    return xaR8mlConstCopyTail(src, dsrc, dst, ddst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1n)), cons(st, cons(ld, acc)));
  }
}

/** Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`. */
// local
function xaR8mlConstCopyV16(src: unknown, dsrc: bigint, dst: unknown, ddst: bigint, off: bigint, pfx: unknown, k: bigint, acc: unknown): unknown {
  if ((off < 0n)) {
    return reverse(acc);
  } else {
    const vt = [sym("vec"), "i8", 16n];
    const it = [sym("imm-type"), vt];
    const vn = (pfx + ("v" + al_str(k)));
    const ld = xaAirMkInst(
      [[vn, vt]],
      "v.load",
      [it, src, [sym("imm-i"), al_wrap((dsrc + off))]],
      null,
      null,
      null
    );
    const st = xaAirMkInst(
      null,
      "v.store",
      [it, dst, [sym("imm-i"), al_wrap((ddst + off))], [sym("var"), vn]],
      null,
      null,
      null
    );
    return xaR8mlConstCopyV16(src, dsrc, dst, ddst, al_wrap((off - 16n)), pfx, al_wrap((k + 1n)), cons(st, cons(ld, acc)));
  }
}

/**
 * Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
 * `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
 */
// local
function xaR8mlBuildCopyBlks(tag: unknown, nOp: unknown, src: unknown, dsrc: unknown, dst: unknown, ddst: unknown, whQNm: unknown, exitBref: unknown, valtbl: unknown): unknown {
  const p = ("mlc" + al_str(tag) + "_");
  const constN = (
    (al_eq(xaAirVOpTag(nOp), sym("imm-i")) &&
      numberp(xaAirVOpArg1(nOp)) &&
      (!f64p(xaAirVOpArg1(nOp))) &&
      (xaAirVOpArg1(nOp) >= 16n) &&
      (xaAirVOpArg1(nOp) <= 64n))
      ? xaAirVOpArg1(nOp)
      : null
  );
  const vt = [sym("vec"), "i8", 16n];
  const it = [sym("imm-type"), vt];
  const bnChk = (p + "chk");
  const bnAl = (p + "al");
  const bnVi = (p + "vi");
  const bnV16 = (p + "v16");
  const bnTl = (p + "tl");
  const bnFb = (p + "fb");
  const vN16 = (p + "n16");
  const vCn = (p + "cn");
  const vSp = (p + "sp");
  const vDp = (p + "dp");
  const vSi = (p + "si");
  const vDi = (p + "di");
  const vDf = (p + "df");
  const vKd = (p + "kd");
  const vSh = (p + "sh");
  const vNm1 = (p + "nm1");
  const vSn = (p + "sn");
  const vDj = (p + "dj");
  const vV0 = (p + "v0");
  const vC32 = (p + "c32");
  const vLm = (p + "lm");
  const vVi = (p + "vi");
  const vVl = (p + "vl");
  const vVi1 = (p + "vi1");
  const vCv = (p + "cv");
  const vVt = (p + "vt");
  const fb = [sym("blk-ref"), bnFb, null];
  const spOp = ((dsrc === 0n) ? src : [sym("var"), vSp]);
  const dpOp = ((ddst === 0n) ? dst : [sym("var"), vDp]);
  const dk = al_wrap((al_wrap((ddst - dsrc)) - 1n));
  const bFb = xaAirMkBlk(
    0n,
    bnFb,
    null,
    xaAirListToVec([xaAirMkInst([[vLm, "i64"]], "l.sub", [nOp, [sym("imm-i"), 8n]], null, null, null)]),
    xaAirMkTerm("jump", [[sym("blk-ref"), whQNm, [[sym("imm-i"), 0n]]]], null, null),
    ["cold"]
  );
  if ((!(constN === null))) {
    const rem = (constN & 15n);
    const c16 = al_wrap((constN - rem));
    const bAl = xaAirMkBlk(
      0n,
      bnAl,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vDi, "i64"]], "l.ptr.to.i64", [dst], null, null, null),
          xaAirMkInst([[vSi, "i64"]], "l.ptr.to.i64", [src], null, null, null),
          xaAirMkInst([[vDf, "i64"]], "l.sub", [[sym("var"), vDi], [sym("var"), vSi]], null, null, null),
          xaAirMkInst(
            [[vSh, "i64"]],
            "l.add",
            [[sym("var"), vDf], [sym("imm-i"), al_wrap((constN + dk))]],
            null,
            null,
            null
          ),
          xaAirMkInst(
            [[vDj, "b1"]],
            "l.ule",
            [[sym("var"), vSh], [sym("imm-i"), al_wrap((2n * al_wrap((constN - 1n))))]],
            null,
            null,
            null
          )
        ]
      ),
      xaAirMkTerm("br", [[sym("var"), vDj], fb, [sym("blk-ref"), bnVi, null]], null, null),
      null
    );
    const tis = xaR8mlConstCopyTail(src, dsrc, dst, ddst, c16, rem, p, 0n, null);
    const vis = xaR8mlConstCopyV16(src, dsrc, dst, ddst, al_wrap((c16 - 16n)), p, 0n, tis);
    const bVi = xaAirMkBlk(0n, bnVi, null, xaAirListToVec(vis), xaAirMkTerm("jump", [exitBref], null, null), null);
    return [bnAl, vLm, [bAl, bVi, bFb]];
  } else {
    const bChk = xaAirMkBlk(
      0n,
      bnChk,
      null,
      xaAirListToVec([xaAirMkInst([[vCn, "b1"]], "l.lt", [nOp, [sym("imm-i"), 16n]], null, null, null)]),
      xaAirMkTerm("br", [[sym("var"), vCn], fb, [sym("blk-ref"), (p + "hi"), null]], null, null),
      null
    );
    const bHi = xaAirMkBlk(
      0n,
      (p + "hi"),
      null,
      xaAirListToVec([xaAirMkInst([[(p + "ch"), "b1"]], "l.gt", [nOp, [sym("imm-i"), 2147483647n]], null, null, null)]),
      xaAirMkTerm("br", [[sym("var"), (p + "ch")], fb, [sym("blk-ref"), bnAl, null]], null, null),
      null
    );
    const bAl = xaAirMkBlk(
      0n,
      bnAl,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vDi, "i64"]], "l.ptr.to.i64", [dst], null, null, null),
          xaAirMkInst([[vSi, "i64"]], "l.ptr.to.i64", [src], null, null, null),
          xaAirMkInst([[vDf, "i64"]], "l.sub", [[sym("var"), vDi], [sym("var"), vSi]], null, null, null),
          xaAirMkInst([[vKd, "i64"]], "l.add", [nOp, [sym("imm-i"), dk]], null, null, null),
          xaAirMkInst([[vSh, "i64"]], "l.add", [[sym("var"), vDf], [sym("var"), vKd]], null, null, null),
          xaAirMkInst([[vNm1, "i64"]], "l.sub", [nOp, [sym("imm-i"), 1n]], null, null, null),
          xaAirMkInst([[vSn, "i64"]], "l.shl", [[sym("var"), vNm1], [sym("imm-i"), 1n]], null, null, null),
          xaAirMkInst([[vDj, "b1"]], "l.ule", [[sym("var"), vSh], [sym("var"), vSn]], null, null, null)
        ]
      ),
      xaAirMkTerm("br", [[sym("var"), vDj], fb, [sym("blk-ref"), bnVi, null]], null, null),
      null
    );
    const viIs0 = [
      xaAirMkInst([[vN16, "i64"]], "l.sub", [nOp, [sym("imm-i"), 16n]], null, null, null),
      xaAirMkInst([[vVt, vt]], "v.load", [it, spOp, [sym("var"), vN16]], null, null, null),
      xaAirMkInst(null, "v.store", [it, dpOp, [sym("var"), vN16], [sym("var"), vVt]], null, null, null),
      xaAirMkInst([[vC32, "b1"]], "l.gt", [[sym("var"), vN16], [sym("imm-i"), 16n]], null, null, null)
    ];
    const viIs1 = (
      (ddst === 0n)
        ? viIs0
        : cons(xaAirMkInst([[vDp, "ptr"]], "l.ptr.add", [dst, [sym("imm-i"), ddst]], null, null, null), viIs0)
    );
    const viIs2 = (
      (dsrc === 0n)
        ? viIs1
        : cons(xaAirMkInst([[vSp, "ptr"]], "l.ptr.add", [src, [sym("imm-i"), dsrc]], null, null, null), viIs1)
    );
    const bnV2 = (p + "v2");
    const vV2 = (p + "v2");
    const vC48 = (p + "c48");
    const bVi = xaAirMkBlk(
      0n,
      bnVi,
      null,
      xaAirListToVec(viIs2),
      xaAirMkTerm(
        "br",
        [[sym("var"), vC32], [sym("blk-ref"), bnV2, null], [sym("blk-ref"), bnTl, null]],
        null,
        null
      ),
      null
    );
    const bV2 = xaAirMkBlk(
      0n,
      bnV2,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vV2, vt]], "v.load", [it, spOp, [sym("imm-i"), 16n]], null, null, null),
          xaAirMkInst(null, "v.store", [it, dpOp, [sym("imm-i"), 16n], [sym("var"), vV2]], null, null, null),
          xaAirMkInst([[vC48, "b1"]], "l.gt", [[sym("var"), vN16], [sym("imm-i"), 32n]], null, null, null)
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vC48], [sym("blk-ref"), bnV16, [[sym("imm-i"), 32n]]], [sym("blk-ref"), bnTl, null]],
        null,
        null
      ),
      null
    );
    const bV16 = xaAirMkBlk(
      0n,
      bnV16,
      [[vVi, "i64"]],
      xaAirListToVec(
        [
          xaAirMkInst([[vVl, vt]], "v.load", [it, spOp, [sym("var"), vVi]], null, null, null),
          xaAirMkInst(null, "v.store", [it, dpOp, [sym("var"), vVi], [sym("var"), vVl]], null, null, null),
          xaAirMkInst([[vVi1, "i64"]], "l.add", [[sym("var"), vVi], [sym("imm-i"), 16n]], null, null, null),
          xaAirMkInst([[vCv, "b1"]], "l.lt", [[sym("var"), vVi1], [sym("var"), vN16]], null, null, null)
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vCv], [sym("blk-ref"), bnV16, [[sym("var"), vVi1]]], [sym("blk-ref"), bnTl, null]],
        null,
        null
      ),
      ["loop-header", "cold"]
    );
    const bTl = xaAirMkBlk(
      0n,
      bnTl,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vV0, vt]], "v.load", [it, spOp, [sym("imm-i"), 0n]], null, null, null),
          xaAirMkInst(null, "v.store", [it, dpOp, [sym("imm-i"), 0n], [sym("var"), vV0]], null, null, null)
        ]
      ),
      xaAirMkTerm("jump", [exitBref], null, null),
      null
    );
    return [bnChk, vLm, [bChk, bHi, bAl, bVi, bV2, bV16, bTl, bFb]];
  }
}

/** Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`). */
// local
function xaR8mlConstZeroInsts(dst: unknown, off: bigint, rem: bigint, pfx: unknown, k: bigint, acc: unknown): unknown {
  if ((rem <= 0n)) {
    return reverse(acc);
  } else {
    const w = ((rem >= 8n) ? 8n : ((rem >= 4n) ? 4n : ((rem >= 2n) ? 2n : 1n)));
    const mty = ((w === 8n) ? "i64" : ((w === 4n) ? "i32" : ((w === 2n) ? "i16" : "i8")));
    const vn = (pfx + ("z" + al_str(k)));
    const acc1 = (
      (w === 8n)
        ? cons(
          xaAirMkInst(
            null,
            "l.store",
            [[sym("imm-type"), "i64"], dst, [sym("imm-i"), off], [sym("imm-i"), 0n]],
            null,
            null,
            null
          ),
          acc
        )
        : cons(
          xaAirMkInst(
            null,
            "l.store",
            [[sym("imm-type"), mty], dst, [sym("imm-i"), off], [sym("var"), vn]],
            null,
            null,
            null
          ),
          cons(
            xaAirMkInst([[vn, mty]], "l.trunc", [[sym("imm-type"), mty], [sym("imm-i"), 0n]], null, null, null),
            acc
          )
        )
    );
    return xaR8mlConstZeroInsts(dst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1n)), acc1);
  }
}

/** Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil. */
// local
function xaR8mlConstEntryArg(blocks: readonly unknown[], i: bigint, n: bigint, skipNm: unknown, hqNm: unknown, found: unknown): unknown {
  if ((i >= n)) {
    if (al_eq(found, sym("none"))) {
      return null;
    } else {
      return found;
    }
  } else {
    const blk = al_vec_ref(blocks, i);
    const tm = xaAirBlkTerm(blk);
    if ((al_equal(xaAirBlkName(blk), skipNm) || (tm === null))) {
      return xaR8mlConstEntryArg(blocks, al_wrap((i + 1n)), n, skipNm, hqNm, found);
    } else {
      const nf = xaR8mlConstEntryInArgs(xaAirTermArgs(tm), hqNm, found);
      if ((nf === null)) {
        return null;
      } else {
        return xaR8mlConstEntryArg(blocks, al_wrap((i + 1n)), n, skipNm, hqNm, nf);
      }
    }
  }
}

/** Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency. */
// local
function xaR8mlConstEntryInArgs(xs: unknown, hqNm: unknown, found: unknown): unknown {
  if ((xs === null)) {
    return found;
  } else {
    const a = head(xs);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    if ((al_eq(tg, sym("blk-ref")) && al_equal(xaAirVOpArg1(a), hqNm))) {
      const ea = xaAirVOpArg2(a);
      if ((pairp(ea) &&
        (tail(ea) === null) &&
        al_eq(xaAirVOpTag(head(ea)), sym("imm-i")) &&
        numberp(xaAirVOpArg1(head(ea))) &&
        (!f64p(xaAirVOpArg1(head(ea)))))) {
        const v = xaAirVOpArg1(head(ea));
        if ((al_eq(found, sym("none")) || (found === v))) {
          return xaR8mlConstEntryInArgs(tail(xs), hqNm, v);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaR8mlConstEntryInArgs(cons(nth(2n, a), tail(xs)), hqNm, found);
    } else {
      return xaR8mlConstEntryInArgs(tail(xs), hqNm, found);
    }
  }
}

/**
 * Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
 * For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
 */
// local
function xaR8mlBuildZeroBlks(tag: unknown, nOp: unknown, dst: unknown, whZqNm: unknown, exitBref: unknown): unknown {
  const p = ("mlz" + al_str(tag) + "_");
  const vt = [sym("vec"), "i8", 16n];
  const it = [sym("imm-type"), vt];
  const constN = (
    (al_eq(xaAirVOpTag(nOp), sym("imm-i")) &&
      numberp(xaAirVOpArg1(nOp)) &&
      (!f64p(xaAirVOpArg1(nOp))) &&
      (xaAirVOpArg1(nOp) >= 16n) &&
      (xaAirVOpArg1(nOp) <= 2147483647n))
      ? xaAirVOpArg1(nOp)
      : null
  );
  const bnFast = (p + "f8");
  const bnChk = (p + "chk");
  const bnRem = (p + "rem");
  const bnGe8 = (p + "ge8");
  const bn816 = (p + "816");
  const bnBig = (p + "big");
  const bnVi = (p + "vi");
  const bnV16 = (p + "v16");
  const bnVtl = (p + "vtl");
  const bnLt8 = (p + "lt8");
  const bn17 = (p + "17");
  const bn47 = (p + "47");
  const bn13 = (p + "13");
  const bn23 = (p + "23");
  const bn1 = (p + "1");
  const vZk = (p + "zk");
  const vCd = (p + "cd");
  const vRm = (p + "rm");
  const vG8 = (p + "g8");
  const vL16 = (p + "l16");
  const vFsub = (p + "fs");
  const vFok = (p + "fo");
  const vN8 = (p + "n8");
  const vOk = (p + "ok");
  const vVz = (p + "vz");
  const vN16 = (p + "n16");
  const vZi = (p + "zi");
  const vZi1 = (p + "zi1");
  const vCz = (p + "cz");
  const vNg = (p + "ng");
  const vG4 = (p + "g4");
  const vZ32 = (p + "z32");
  const vN4 = (p + "n4");
  const vG2 = (p + "g2");
  const vZ16 = (p + "z16");
  const vN2 = (p + "n2");
  const vZ8 = (p + "z8");
  const fb = [sym("blk-ref"), whZqNm, [[sym("var"), vZk]]];
  const jex = xaAirMkTerm("jump", [exitBref], null, null);
  const bFast = (
    (constN === null)
      ? null
      : xaAirMkBlk(
        0n,
        bnFast,
        [[vZk, "i64"]],
        xaAirListToVec(
          [
            xaAirMkInst(
              [[vFsub, "i64"]],
              "l.sub",
              [[sym("var"), vZk], [sym("imm-i"), al_wrap((constN - 16n))]],
              null,
              null,
              null
            ),
            xaAirMkInst([[vFok, "b1"]], "l.ule", [[sym("var"), vFsub], [sym("imm-i"), 8n]], null, null, null)
          ]
        ),
        xaAirMkTerm(
          "br",
          [[sym("var"), vFok], [sym("blk-ref"), bn816, null], [sym("blk-ref"), bnChk, null]],
          null,
          null
        ),
        null
      )
  );
  const bChk = xaAirMkBlk(
    0n,
    bnChk,
    ((constN === null) ? [[vZk, "i64"]] : null),
    xaAirListToVec([xaAirMkInst([[vCd, "b1"]], "l.ge", [[sym("var"), vZk], nOp], null, null, null)]),
    xaAirMkTerm("br", [[sym("var"), vCd], exitBref, [sym("blk-ref"), bnRem, null]], null, null),
    ((constN === null) ? null : ["cold"])
  );
  const bRem = xaAirMkBlk(
    0n,
    bnRem,
    null,
    xaAirListToVec(
      [
        xaAirMkInst([[vRm, "i64"]], "l.sub", [nOp, [sym("var"), vZk]], null, null, null),
        xaAirMkInst([[vG8, "b1"]], "l.ge", [[sym("var"), vRm], [sym("imm-i"), 8n]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [[sym("var"), vG8], [sym("blk-ref"), bnGe8, null], [sym("blk-ref"), bnLt8, null]],
      null,
      null
    ),
    ((constN === null) ? null : ["cold"])
  );
  const bGe8 = xaAirMkBlk(
    0n,
    bnGe8,
    null,
    xaAirListToVec([xaAirMkInst([[vL16, "b1"]], "l.ule", [[sym("var"), vRm], [sym("imm-i"), 16n]], null, null, null)]),
    xaAirMkTerm(
      "br",
      [[sym("var"), vL16], [sym("blk-ref"), bn816, null], [sym("blk-ref"), bnBig, null]],
      null,
      null
    ),
    ((constN === null) ? null : ["cold"])
  );
  const b816 = xaAirMkBlk(
    0n,
    bn816,
    null,
    xaAirListToVec(
      [
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i64"], dst, [sym("var"), vZk], [sym("imm-i"), 0n]],
          null,
          null,
          null
        ),
        xaAirMkInst([[vN8, "i64"]], "l.sub", [nOp, [sym("imm-i"), 8n]], null, null, null),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i64"], dst, [sym("var"), vN8], [sym("imm-i"), 0n]],
          null,
          null,
          null
        )
      ]
    ),
    jex,
    null
  );
  const bBig = xaAirMkBlk(
    0n,
    bnBig,
    null,
    xaAirListToVec(
      [
        xaAirMkInst(
          [[vOk, "b1"]],
          "l.ule",
          [[sym("var"), vRm], [sym("imm-i"), 2147483631n]],
          null,
          null,
          null
        )
      ]
    ),
    xaAirMkTerm("br", [[sym("var"), vOk], [sym("blk-ref"), bnVi, null], fb], null, null),
    ["cold"]
  );
  const bVi = xaAirMkBlk(
    0n,
    bnVi,
    null,
    xaAirListToVec(
      [
        xaAirMkInst([[vVz, vt]], "v.broadcast", [it, [sym("imm-i"), 0n]], null, null, null),
        xaAirMkInst([[vN16, "i64"]], "l.sub", [nOp, [sym("imm-i"), 16n]], null, null, null)
      ]
    ),
    xaAirMkTerm("jump", [[sym("blk-ref"), bnV16, [[sym("var"), vZk]]]], null, null),
    ["cold"]
  );
  const bV16 = xaAirMkBlk(
    0n,
    bnV16,
    [[vZi, "i64"]],
    xaAirListToVec(
      [
        xaAirMkInst(null, "v.store", [it, dst, [sym("var"), vZi], [sym("var"), vVz]], null, null, null),
        xaAirMkInst([[vZi1, "i64"]], "l.add", [[sym("var"), vZi], [sym("imm-i"), 16n]], null, null, null),
        xaAirMkInst([[vCz, "b1"]], "l.le", [[sym("var"), vZi1], [sym("var"), vN16]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [[sym("var"), vCz], [sym("blk-ref"), bnV16, [[sym("var"), vZi1]]], [sym("blk-ref"), bnVtl, null]],
      null,
      null
    ),
    ["loop-header", "cold"]
  );
  const bVtl = xaAirMkBlk(
    0n,
    bnVtl,
    null,
    xaAirListToVec([xaAirMkInst(null, "v.store", [it, dst, [sym("var"), vN16], [sym("var"), vVz]], null, null, null)]),
    jex,
    ["cold"]
  );
  const bLt8 = xaAirMkBlk(
    0n,
    bnLt8,
    null,
    xaAirListToVec([xaAirMkInst([[vNg, "b1"]], "l.le", [[sym("var"), vRm], [sym("imm-i"), 0n]], null, null, null)]),
    xaAirMkTerm("br", [[sym("var"), vNg], fb, [sym("blk-ref"), bn17, null]], null, null),
    ["cold"]
  );
  const b17 = xaAirMkBlk(
    0n,
    bn17,
    null,
    xaAirListToVec([xaAirMkInst([[vG4, "b1"]], "l.ge", [[sym("var"), vRm], [sym("imm-i"), 4n]], null, null, null)]),
    xaAirMkTerm(
      "br",
      [[sym("var"), vG4], [sym("blk-ref"), bn47, null], [sym("blk-ref"), bn13, null]],
      null,
      null
    ),
    ["cold"]
  );
  const b47 = xaAirMkBlk(
    0n,
    bn47,
    null,
    xaAirListToVec(
      [
        xaAirMkInst(
          [[vZ32, "i32"]],
          "l.trunc",
          [[sym("imm-type"), "i32"], [sym("imm-i"), 0n]],
          null,
          null,
          null
        ),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i32"], dst, [sym("var"), vZk], [sym("var"), vZ32]],
          null,
          null,
          null
        ),
        xaAirMkInst([[vN4, "i64"]], "l.sub", [nOp, [sym("imm-i"), 4n]], null, null, null),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i32"], dst, [sym("var"), vN4], [sym("var"), vZ32]],
          null,
          null,
          null
        )
      ]
    ),
    jex,
    ["cold"]
  );
  const b13 = xaAirMkBlk(
    0n,
    bn13,
    null,
    xaAirListToVec([xaAirMkInst([[vG2, "b1"]], "l.ge", [[sym("var"), vRm], [sym("imm-i"), 2n]], null, null, null)]),
    xaAirMkTerm(
      "br",
      [[sym("var"), vG2], [sym("blk-ref"), bn23, null], [sym("blk-ref"), bn1, null]],
      null,
      null
    ),
    ["cold"]
  );
  const b23 = xaAirMkBlk(
    0n,
    bn23,
    null,
    xaAirListToVec(
      [
        xaAirMkInst(
          [[vZ16, "i16"]],
          "l.trunc",
          [[sym("imm-type"), "i16"], [sym("imm-i"), 0n]],
          null,
          null,
          null
        ),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i16"], dst, [sym("var"), vZk], [sym("var"), vZ16]],
          null,
          null,
          null
        ),
        xaAirMkInst([[vN2, "i64"]], "l.sub", [nOp, [sym("imm-i"), 2n]], null, null, null),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i16"], dst, [sym("var"), vN2], [sym("var"), vZ16]],
          null,
          null,
          null
        )
      ]
    ),
    jex,
    ["cold"]
  );
  const b1_2 = xaAirMkBlk(
    0n,
    bn1,
    null,
    xaAirListToVec(
      [
        xaAirMkInst(
          [[vZ8, "i8"]],
          "l.trunc",
          [[sym("imm-type"), "i8"], [sym("imm-i"), 0n]],
          null,
          null,
          null
        ),
        xaAirMkInst(
          null,
          "l.store",
          [[sym("imm-type"), "i8"], dst, [sym("var"), vZk], [sym("var"), vZ8]],
          null,
          null,
          null
        )
      ]
    ),
    jex,
    ["cold"]
  );
  const tailBlks = [bChk, bRem, bGe8, b816, bBig, bVi, bV16, bVtl, bLt8, b17, b47, b13, b23, b1_2];
  if ((constN === null)) {
    return cons(bnChk, tailBlks);
  } else {
    return cons(bnFast, cons(bFast, tailBlks));
  }
}

/** Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time. */
// local
function xaR8mlScanRound(fn: unknown, i: bigint, tag: bigint, defM: unknown, pcM: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const bidx = xaAirFnBlkidx(fn);
  if ((i >= nb)) {
    return null;
  } else {
    const hq = al_vec_ref(blocks, i);
    const hqNm = xaAirBlkName(hq);
    const qh = (
      (al_truthy(xaR8mlLhP(hq)) && (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(hq), "ml-done")))))
        ? xaR8mlMatchQhdr(hq, defM)
        : null
    );
    if ((qh === null)) {
      return xaR8mlScanRound(fn, al_wrap((i + 1n)), tag, defM, pcM);
    } else {
      const iv = nth(0n, qh);
      const nOp = nth(1n, qh);
      const wbqNm = nth(2n, qh);
      const hbRef = nth(3n, qh);
      const stepV = nth(4n, qh);
      const hbNm = xaAirVOpArg1(hbRef);
      const wbqI = (bidx.get(wbqNm) ?? null);
      const hbI = (bidx.get(hbNm) ?? null);
      const bh = (
        ((!(wbqI === null)) &&
          (!(hbI === null)) &&
          (xaR8mlPc(pcM, wbqNm) === 1n) &&
          (xaR8mlPc(pcM, hbNm) === 2n))
          ? xaR8mlMatchBhdr(al_vec_ref(blocks, hbI), nOp)
          : null
      );
      const wbbNm = ((bh === null) ? null : nth(1n, bh));
      const wbbI = ((wbbNm === null) ? null : (bidx.get(wbbNm) ?? null));
      const okSh = (al_bool((!(wbbI === null))) && al_bool((xaR8mlPc(pcM, wbbNm) === 1n)));
      if ((!al_truthy(okSh))) {
        return xaR8mlScanRound(fn, al_wrap((i + 1n)), tag, defM, pcM);
      } else {
        const jv = nth(0n, bh);
        const exRef = nth(2n, bh);
        const skip = mapPut(mapPut(mapPut(mapPut(new Map(), hqNm, true), wbqNm, true), hbNm, true), wbbNm, true);
        const exUsesIv = xaR8mlOpsUseP(xaAirVOpArg2(exRef), iv);
        const exUsesJv = xaR8mlOpsUseP(xaAirVOpArg2(exRef), jv);
        const valtbl = xaAirFnValtbl(fn);
        const deadIvs = (
          (!al_truthy(exUsesIv))
            ? (
              (!(al_truthy(xaR8mlUsedOutsideP(blocks, 0n, nb, skip, iv))))
                ? (
                  (!(al_truthy(xaR8mlUsedOutsideP(blocks, 0n, nb, skip, jv))))
                    ? (
                      al_truthy(xaR8mlBlkDefsDeadP(xaAirBlkInsts(al_vec_ref(blocks, i)), 0n, al_len(xaAirBlkInsts(al_vec_ref(blocks, i))), blocks, nb, skip))
                        ? xaR8mlBlkDefsDeadP(xaAirBlkInsts(al_vec_ref(blocks, hbI)), 0n, al_len(xaAirBlkInsts(al_vec_ref(blocks, hbI))), blocks, nb, skip)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        const cpExRef = (al_truthy(exUsesJv) ? xaR8mlSubstExRef(exRef, jv, nOp) : exRef);
        const cpQ = (
          (al_truthy(deadIvs) && (xaR8mlPc(pcM, hqNm) === 2n))
            ? xaR8mlMatchCopyBody(al_vec_ref(blocks, wbqI), hqNm, iv, "i64", 8n)
            : null
        );
        const cpB = ((cpQ === null) ? null : xaR8mlMatchCopyBody(al_vec_ref(blocks, wbbI), hbNm, jv, "i8", 1n));
        const cpOk = (
          (!(cpB === null))
            ? (
              al_equal(cpQ, cpB)
                ? (
                  al_equal(al_str(xaAirVOpType(nth(0n, cpQ), valtbl)), "ptr")
                    ? (
                      al_equal(al_str(xaAirVOpType(nth(2n, cpQ), valtbl)), "ptr")
                        ? xaR8mlHasZeroEntryP(blocks, 0n, nb, wbqNm, hqNm)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        const zrQ = (
          (al_truthy(deadIvs) && (!al_truthy(exUsesJv)) && (!al_truthy(cpOk)))
            ? xaR8mlMatchZeroBody(al_vec_ref(blocks, wbqI), hqNm, iv, "i64", 8n, stepV)
            : null
        );
        const zrB = (
          (zrQ === null)
            ? null
            : xaR8mlMatchZeroBody(al_vec_ref(blocks, wbbI), hbNm, jv, "i8", 1n, null)
        );
        const zrOk = (
          al_bool((!(zrB === null))) &&
          (al_equal(zrQ, zrB) && al_equal(al_str(xaAirVOpType(head(zrQ), valtbl)), "ptr"))
        );
        if (al_truthy(cpOk)) {
          const built = xaR8mlBuildCopyBlks(tag, nOp, nth(0n, cpQ), nth(1n, cpQ), nth(2n, cpQ), nth(3n, cpQ), hqNm, cpExRef, xaAirFnValtbl(fn));
          const b0 = xaR8mlRebindQhdr(xaR8mlMarkDone(blocks, i), i, iv, nth(1n, built));
          const b1 = xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(b0, i), wbqI), hbI), wbbI);
          const b2 = xaR8mlRedirBlks(b1, 0n, nb, wbqNm, hqNm, nth(0n, built), true, null);
          return xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(b2, 0n, nb, nth(2n, built), null));
        } else if (al_truthy(zrOk)) {
          const ck = xaR8mlConstEntryArg(blocks, 0n, nb, wbqNm, hqNm, sym("none"));
          const cn = (
            ((!(ck === null)) &&
              al_eq(xaAirVOpTag(nOp), sym("imm-i")) &&
              numberp(xaAirVOpArg1(nOp)) &&
              (!f64p(xaAirVOpArg1(nOp))))
              ? xaAirVOpArg1(nOp)
              : null
          );
          const built = (
            ((!(cn === null)) && (ck >= 0n) && (cn > ck) && ((cn - ck) <= 64n))
              ? (() => {
                const p = ("mlz" + al_str(tag) + "_");
                const bn = (p + "cz");
                const zb = xaAirMkBlk(
                  0n,
                  bn,
                  [[(p + "zk"), "i64"]],
                  xaAirListToVec(xaR8mlConstZeroInsts(head(zrQ), ck, (cn - ck), p, 0n, null)),
                  xaAirMkTerm("jump", [exRef], null, null),
                  null
                );
                return cons(bn, [zb]);
              })()
              : xaR8mlBuildZeroBlks(tag, nOp, head(zrQ), hqNm, exRef)
          );
          const b1 = xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkDone(blocks, i), i), wbqI), hbI), wbbI);
          const b2 = xaR8mlRedirBlks(b1, 0n, nb, wbqNm, hqNm, head(built), null, null);
          return xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(b2, 0n, nb, tail(built), null));
        } else {
          return xaR8mlScanRound(fn, al_wrap((i + 1n)), tag, defM, pcM);
        }
      }
    }
  }
}

/** Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`). */
// local
function xaR8mlSubstExArgs(args: unknown, jv: unknown, nOp: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    return xaR8mlSubstExArgs(tail(args), jv, nOp, cons(
      ((pairp(a) && al_eq(xaAirVOpTag(a), sym("var")) && al_equal(xaAirVOpArg1(a), jv)) ? nOp : a),
      acc
    ));
  }
}

/** Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`. */
// local
function xaR8mlSubstExRef(exRef: unknown, jv: unknown, nOp: unknown): unknown {
  return [sym("blk-ref"), xaAirVOpArg1(exRef), xaR8mlSubstExArgs(xaAirVOpArg2(exRef), jv, nOp, null)];
}

/** True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`. */
// local
function xaR8mlHasZeroEntryP(blocks: readonly unknown[], i: bigint, n: bigint, skipNm: unknown, hqNm: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, i);
    const tm = xaAirBlkTerm(blk);
    if ((al_equal(xaAirBlkName(blk), skipNm) || (tm === null))) {
      return xaR8mlHasZeroEntryP(blocks, al_wrap((i + 1n)), n, skipNm, hqNm);
    } else if (al_truthy(xaR8mlArgsHasZeroRefP(xaAirTermArgs(tm), hqNm))) {
      return true;
    } else {
      return xaR8mlHasZeroEntryP(blocks, al_wrap((i + 1n)), n, skipNm, hqNm);
    }
  }
}

/** True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`. */
// local
function xaR8mlArgsHasZeroRefP(xs: unknown, hqNm: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((pairp(head(xs)) &&
    al_eq(xaAirVOpTag(head(xs)), sym("blk-ref")) &&
    al_equal(xaAirVOpArg1(head(xs)), hqNm) &&
    al_equal(xaAirVOpArg2(head(xs)), [[sym("imm-i"), 0n]]))) {
    return true;
  } else {
    return xaR8mlArgsHasZeroRefP(tail(xs), hqNm);
  }
}

/** Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again. */
// local
function xaR8mlMarkDone(blocks: readonly unknown[], idx: bigint): unknown {
  const b = al_vec_ref(blocks, idx);
  const nb = xaAirMkBlk(
    xaAirBlkId(b),
    xaAirBlkName(b),
    xaAirBlkParams(b),
    xaAirBlkInsts(b),
    xaAirBlkTerm(b),
    cons("ml-done", xaAirBlkAttrs(b))
  );
  return vecSet(blocks, idx, nb);
}

/**
 * Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
 * zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
 * place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
 */
// local
function xaR8mlSchedCopyZero(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const bidx = xaAirFnBlkidx(fn);
  return xaR8mlSczScan(fn, blocks, 0n, nb, bidx);
}

/** Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`. */
// local
function xaR8mlSczScan(fn: unknown, blocks: readonly unknown[], i: bigint, nb: bigint, bidx: unknown): unknown {
  if ((i >= nb)) {
    return fn;
  } else {
    const al = al_vec_ref(blocks, i);
    const an = xaAirBlkName(al);
    const tm = xaAirBlkTerm(al);
    if ((!((al_len(an) >= 7n) &&
      al_truthy(stringEqAt(an, 0n, "mlc")) &&
      (!(tm === null)) &&
      al_equal(al_str(xaAirTermOp(tm)), "br")))) {
      return xaR8mlSczScan(fn, blocks, al_wrap((i + 1n)), nb, bidx);
    } else {
      const targs = xaAirTermArgs(tm);
      const viNm = xaAirVOpArg1(nth(2n, targs));
      const viI = (bidx.get(viNm) ?? null);
      const vi = ((viI === null) ? null : al_vec_ref(blocks, viI));
      const vtm = ((vi === null) ? null : xaAirBlkTerm(vi));
      const czNm = (
        ((!(vtm === null)) && al_equal(al_str(xaAirTermOp(vtm)), "jump"))
          ? xaAirVOpArg1(head(xaAirTermArgs(vtm)))
          : null
      );
      const czI = (
        ((!(czNm === null)) && (al_len(czNm) >= 7n) && al_truthy(stringEqAt(czNm, 0n, "mlz")))
          ? (bidx.get(czNm) ?? null)
          : null
      );
      if (((czI === null) || (!(al_truthy(xaR8mlSczOkP(al, vi, al_vec_ref(blocks, czI))))))) {
        return xaR8mlSczScan(fn, blocks, al_wrap((i + 1n)), nb, bidx);
      } else {
        return xaR8mlSczApply(fn, blocks, i, viI, czI);
      }
    }
  }
}

/** Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores. */
// local
function xaR8mlSczOkP(al: unknown, vi: unknown, cz: unknown): unknown {
  const ais = xaAirBlkInsts(al);
  const vis = xaAirBlkInsts(vi);
  const zis = xaAirBlkInsts(cz);
  return (
    al_bool((al_len(ais) === 5n)) &&
    (
      al_bool((al_len(vis) >= 4n)) &&
      (
        al_bool((al_len(zis) >= 1n)) &&
        (
          al_bool((al_len(zis) <= 12n)) &&
          (
            al_equal(al_str(xaAirInstOp(al_vec_ref(ais, 3n))), "l.add") &&
            (
              al_equal(al_str(xaAirInstOp(al_vec_ref(ais, 4n))), "l.ule") &&
              (
                al_equal(al_str(xaAirInstOp(al_vec_ref(vis, al_wrap((al_len(vis) - 2n))))), "v.load") &&
                (
                  al_equal(al_str(xaAirInstOp(al_vec_ref(vis, al_wrap((al_len(vis) - 1n))))), "v.store") &&
                  (
                    al_bool((!(xaAirBlkTerm(cz) === null))) &&
                    (
                      al_equal(al_str(xaAirTermOp(xaAirBlkTerm(cz))), "jump") &&
                      al_bool((!(xaR8mlSczZspan(zis, 0n, al_len(zis), nth(1n, xaAirInstArgs(al_vec_ref(vis, al_wrap((al_len(vis) - 1n))))), 2147483647n, -1n) === null)))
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

/** Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid. */
// local
function xaR8mlSczZspan(zis: readonly unknown[], i: bigint, n: bigint, dst: unknown, mn: bigint, mx: bigint): unknown {
  if ((i >= n)) {
    if ((mx > 0n)) {
      return cons(mn, mx);
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(zis, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if (al_equal(op, "l.trunc")) {
      return xaR8mlSczZspan(zis, al_wrap((i + 1n)), n, dst, mn, mx);
    } else if ((al_equal(op, "l.store") &&
      al_equal(nth(1n, as), dst) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")))) {
      const ty = al_str(xaAirVOpArg1(nth(0n, as)));
      const w = (al_equal(ty, "i64") ? 8n : (al_equal(ty, "i32") ? 4n : (al_equal(ty, "i16") ? 2n : (al_equal(ty, "i8") ? 1n : 0n))));
      const o = xaAirVOpArg1(nth(2n, as));
      const e = al_wrap((o + w));
      if ((w === 0n)) {
        return null;
      } else {
        return xaR8mlSczZspan(zis, al_wrap((i + 1n)), n, dst, ((o < mn) ? o : mn), ((e > mx) ? e : mx));
      }
    } else {
      return null;
    }
  }
}

/** Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`. */
// local
function xaR8mlSczApply(fn: unknown, blocks: readonly unknown[], alI: bigint, viI: bigint, czI: bigint): unknown {
  const al = al_vec_ref(blocks, alI);
  const vi = al_vec_ref(blocks, viI);
  const cz = al_vec_ref(blocks, czI);
  const ais = xaAirBlkInsts(al);
  const vis = xaAirBlkInsts(vi);
  const zis = xaAirBlkInsts(cz);
  const nv = al_len(vis);
  const nz = al_len(zis);
  const stH = al_vec_ref(vis, al_wrap((nv - 1n)));
  const ldH = al_vec_ref(vis, al_wrap((nv - 2n)));
  const ddst = xaAirVOpArg1(nth(2n, xaAirInstArgs(stH)));
  const dsrc = xaAirVOpArg1(nth(2n, xaAirInstArgs(ldH)));
  const zsp = xaR8mlSczZspan(zis, 0n, nz, nth(1n, xaAirInstArgs(stH)), 2147483647n, -1n);
  const zmin = head(zsp);
  const zend = tail(zsp);
  const oldSpan = xaAirVOpArg1(nth(1n, xaAirInstArgs(al_vec_ref(ais, 4n))));
  const cSrc = al_wrap(((oldSpan >> 1n) + 1n));
  const cDst = al_wrap((zend - ddst));
  const newK = al_wrap((al_wrap((al_wrap((ddst - dsrc)) + cDst)) - 1n));
  const newSpan = al_wrap((al_wrap((cDst + cSrc)) - 2n));
  if ((!((zmin >= al_wrap((ddst + cSrc))) && (cDst >= cSrc) && (newSpan <= 4096n)))) {
    return fn;
  } else {
    const a3 = al_vec_ref(ais, 3n);
    const a4 = al_vec_ref(ais, 4n);
    const na3 = xaAirMkInst(
      xaAirInstDsts(a3),
      "l.add",
      [nth(0n, xaAirInstArgs(a3)), [sym("imm-i"), newK]],
      null,
      null,
      null
    );
    const na4 = xaAirMkInst(
      xaAirInstDsts(a4),
      "l.ule",
      [nth(0n, xaAirInstArgs(a4)), [sym("imm-i"), newSpan]],
      null,
      null,
      null
    );
    const nal = xaAirMkBlk(
      xaAirBlkId(al),
      xaAirBlkName(al),
      xaAirBlkParams(al),
      vecSet(vecSet(ais, 3n, na3), 4n, na4),
      xaAirBlkTerm(al),
      xaAirBlkAttrs(al)
    );
    const nvis = xaR8mlSczMergeVi(vis, 0n, al_wrap((nv - 2n)), zis, 0n, nz, ldH, stH, new Map(), xaAirFnValtbl(fn), new Map(), null);
    const __th_1 = xaAirMkBlk(
      xaAirBlkId(vi),
      xaAirBlkName(vi),
      xaAirBlkParams(vi),
      nvis,
      xaAirBlkTerm(cz),
      xaAirBlkAttrs(vi)
    );
    const __th_2 = vecSet(vecSet(blocks, alI, nal), viI, __th_1);
    const __th_3 = xaAirOptRebuildFn(fn, __th_2);
    return xaAirOptLFnCore(__th_3);
  }
}

/** Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`. */
// local
function xaR8FreshVar(pfx: string, tag: bigint, vt: unknown, taken: unknown): unknown {
  const cand = (pfx + al_str(tag));
  if (((mapp(vt) && vt.has(cand)) || taken.has(cand))) {
    return xaR8FreshVar(pfx, al_wrap((tag + 1n)), vt, taken);
  } else {
    return [cand, al_wrap((tag + 1n)), mapPut(taken, cand, true)];
  }
}

/** Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`. */
// local
function xaR8mlPickTag(tag: bigint, vt: unknown, bidx: unknown): bigint {
  const s = al_str(tag);
  const pc = ("mlc" + (s + "_"));
  const pz = ("mlz" + (s + "_"));
  if ((((!mapp(vt)) ||
      (al_truthy(xaAirOptBwPfxFreeM(vt, pc)) && al_truthy(xaAirOptBwPfxFreeM(vt, pz)))) &&
    ((!mapp(bidx)) ||
      (al_truthy(xaAirOptBwPfxFreeM(bidx, pc)) && al_truthy(xaAirOptBwPfxFreeM(bidx, pz)))))) {
    return tag;
  } else {
    return xaR8mlPickTag(al_wrap((tag + 1n)), vt, bidx);
  }
}

/** Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector. */
// local
function xaR8mlSczMergeVi(vis: readonly unknown[], i: bigint, nv2: bigint, zis: readonly unknown[], j: bigint, nz: bigint, ldH: unknown, stH: unknown, rmap: unknown, vt: unknown, taken: unknown, acc: unknown): unknown {
  if ((i < nv2)) {
    return xaR8mlSczMergeVi(vis, al_wrap((i + 1n)), nv2, zis, j, nz, ldH, stH, rmap, vt, taken, cons(al_vec_ref(vis, i), acc));
  } else if ((j < nz)) {
    const zi = xaAirOptSubstInst(al_vec_ref(zis, j), rmap);
    const ds = xaAirInstDsts(zi);
    if ((pairp(ds) && (tail(ds) === null))) {
      const old = xaAirVDstName(head(ds));
      const fr = xaR8FreshVar(("scz_" + (old + "_")), 0n, vt, taken);
      const nw = nth(0n, fr);
      const nzi = xaAirMkInst(
        [[nw, xaAirVParamType(head(ds))]],
        xaAirInstOp(zi),
        xaAirInstArgs(zi),
        xaAirInstFacts(zi),
        xaAirInstSrc(zi),
        xaAirInstAttrs(zi)
      );
      return xaR8mlSczMergeVi(vis, i, nv2, zis, al_wrap((j + 1n)), nz, ldH, stH, mapPut(rmap, old, [sym("var"), nw]), vt, nth(2n, fr), cons(nzi, acc));
    } else {
      return xaR8mlSczMergeVi(vis, i, nv2, zis, al_wrap((j + 1n)), nz, ldH, stH, rmap, vt, taken, cons(zi, acc));
    }
  } else {
    return xaAirListToVec(reverse(cons(stH, cons(ldH, acc))));
  }
}

/** Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names). */
// local
function xaR8mlRounds(fn: unknown, tag: bigint, rem: bigint, chg: unknown): unknown {
  if ((rem <= 0n)) {
    if (al_truthy(chg)) {
      return xaAirOptLFnCore(xaAirOptDceFn(xaR8mlSchedCopyZero(fn)));
    } else {
      return fn;
    }
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const sc = xaR8mlScanBlks(blocks, 0n, nb, new Map(), new Map());
    const tag1 = xaR8mlPickTag(tag, xaAirFnValtbl(fn), xaAirFnBlkidx(fn));
    const nf = xaR8mlScanRound(fn, 0n, tag1, head(sc), tail(sc));
    if ((nf === null)) {
      if (al_truthy(chg)) {
        return xaAirOptLFnCore(xaAirOptDceFn(xaR8mlSchedCopyZero(fn)));
      } else {
        return fn;
      }
    } else {
      return xaR8mlRounds(nf, al_wrap((tag1 + 1n)), al_wrap((rem - 1n)), true);
    }
  }
}

/** True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks. */
// local
function xaR8mlBlkDefsDeadP(insts: readonly unknown[], i: bigint, n: bigint, blocks: readonly unknown[], nb: bigint, skip: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ds = xaAirInstDsts(al_vec_ref(insts, i));
    if ((pairp(ds) && al_truthy(xaR8mlUsedOutsideP(blocks, 0n, nb, skip, xaAirVDstName(head(ds)))))) {
      return null;
    } else {
      return xaR8mlBlkDefsDeadP(insts, al_wrap((i + 1n)), n, blocks, nb, skip);
    }
  }
}

/** Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names. */
// local
function xaR8mlCountMlBlks(blocks: readonly unknown[], i: bigint, nb: bigint, acc: bigint): unknown {
  if ((i >= nb)) {
    return acc;
  } else {
    const bn = xaAirBlkName(al_vec_ref(blocks, i));
    return xaR8mlCountMlBlks(blocks, al_wrap((i + 1n)), nb, (
      (stringp(bn) &&
        (al_len(bn) >= 3n) &&
        (al_truthy(stringEqAt(bn, 0n, "mlc")) || al_truthy(stringEqAt(bn, 0n, "mlz"))))
        ? al_wrap((acc + 1n))
        : acc
    ));
  }
}

/** General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails. */
export function xaAirOptR8MemloopFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const attrs = xaAirFnAttrs(fn);
  if (((nb < 4n) ||
    (xaAirFnBlkidx(fn) === null) ||
    (!(al_truthy(xaAirVHasAttrP(attrs, "noguard")))) ||
    al_truthy(xaAirVHasAttrP(attrs, "isr")) ||
    al_truthy(xaAirVHasAttrP(attrs, "tgt-wasm")) ||
    al_truthy(xaAirVHasAttrP(attrs, "no-loop-vec")) ||
    al_truthy(xaAirVHasAttrP(attrs, "opt-size")) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)) ||
    (xaR8mlCountLh(blocks, 0n, nb, 0n) < 2n))) {
    return fn;
  } else {
    return xaR8mlRounds(fn, xaR8mlCountMlBlks(blocks, 0n, nb, 0n), 4n, null);
  }
}

/**
 * Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
 * into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
 */
// local
function xaR8imInsts(insts: readonly unknown[], i: bigint, n: bigint, addM: unknown, paddM: unknown, valtbl: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), chg);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    const at = xaAirInstAttrs(ins);
    const d0 = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    if (((!(d0 === null)) && (at === null) && al_equal(op, "l.add") && pairp(as) && pairp(tail(as)))) {
      const a0 = nth(0n, as);
      const a1 = nth(1n, as);
      if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
        al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
        (xaAirVOpArg1(a1) >= 0n) &&
        (xaAirVOpArg1(a1) <= 2147483647n))) {
        return xaR8imInsts(insts, al_wrap((i + 1n)), n, mapPut(addM, d0, cons(a0, xaAirVOpArg1(a1))), paddM, valtbl, cons(ins, acc), chg);
      } else if ((al_eq(xaAirVOpTag(a1), sym("var")) &&
        al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
        (xaAirVOpArg1(a0) >= 0n) &&
        (xaAirVOpArg1(a0) <= 2147483647n))) {
        return xaR8imInsts(insts, al_wrap((i + 1n)), n, mapPut(addM, d0, cons(a1, xaAirVOpArg1(a0))), paddM, valtbl, cons(ins, acc), chg);
      } else {
        return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(ins, acc), chg);
      }
    } else if (((!(d0 === null)) &&
      (at === null) &&
      al_equal(op, "l.ptr.add") &&
      pairp(as) &&
      pairp(tail(as)) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
      (al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) ||
        (al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) &&
          (xaAirVOpArg1(nth(1n, as)) >= 0n) &&
          (xaAirVOpArg1(nth(1n, as)) <= 65536n))))) {
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, mapPut(paddM, d0, cons(nth(0n, as), nth(1n, as))), valtbl, cons(ins, acc), chg);
    } else if (((at === null) &&
      al_equal(op, "v.load") &&
      (xaListLen(as) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      paddM.has(xaAirVOpArg1(nth(1n, as))) &&
      al_eq(xaAirVOpTag(tail((paddM.get(xaAirVOpArg1(nth(1n, as))) ?? null))), sym("imm-i")))) {
      const pr = (paddM.get(xaAirVOpArg1(nth(1n, as))) ?? null);
      const c = (xaAirVOpArg1(tail(pr)) + xaAirVOpArg1(nth(2n, as)));
      const rw = (
        ((c >= 0n) && (c <= 2147483647n))
          ? xaAirMkInst(
            ds,
            "v.load",
            [nth(0n, as), head(pr), [sym("imm-i"), c]],
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            null
          )
          : null
      );
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(((rw === null) ? ins : rw), acc), (al_truthy(chg) ? chg : al_bool((!(rw === null)))));
    } else if (((at === null) &&
      al_equal(op, "v.store") &&
      (xaListLen(as) === 4n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      paddM.has(xaAirVOpArg1(nth(1n, as))) &&
      al_eq(xaAirVOpTag(tail((paddM.get(xaAirVOpArg1(nth(1n, as))) ?? null))), sym("imm-i")))) {
      const pr = (paddM.get(xaAirVOpArg1(nth(1n, as))) ?? null);
      const c = (xaAirVOpArg1(tail(pr)) + xaAirVOpArg1(nth(2n, as)));
      const rw = (
        ((c >= 0n) && (c <= 2147483647n))
          ? xaAirMkInst(
            null,
            "v.store",
            [nth(0n, as), head(pr), [sym("imm-i"), c], nth(3n, as)],
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            null
          )
          : null
      );
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(((rw === null) ? ins : rw), acc), (al_truthy(chg) ? chg : al_bool((!(rw === null)))));
    } else if (((at === null) &&
      al_equal(op, "l.load") &&
      (xaListLen(as) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_equal(al_str(xaAirVOpType(nth(1n, as), valtbl)), "ptr"))) {
      const bp = nth(1n, as);
      const of_ = nth(2n, as);
      const rw = ((al_eq(xaAirVOpTag(of_), sym("var")) && addM.has(xaAirVOpArg1(of_))) ? (() => {
        const pr = (addM.get(xaAirVOpArg1(of_)) ?? null);
        return xaAirMkInst(
          ds,
          "l.loadx",
          [nth(0n, as), bp, head(pr), [sym("imm-i"), 1n], [sym("imm-i"), tail(pr)]],
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          null
        );
      })() : ((al_eq(xaAirVOpTag(of_), sym("imm-i")) &&
        (xaAirVOpArg1(of_) >= 0n) &&
        (xaAirVOpArg1(of_) <= 2147483647n) &&
        paddM.has(xaAirVOpArg1(bp)) &&
        al_eq(xaAirVOpTag(tail((paddM.get(xaAirVOpArg1(bp)) ?? null))), sym("var"))) ? (() => {
        const pr = (paddM.get(xaAirVOpArg1(bp)) ?? null);
        return xaAirMkInst(
          ds,
          "l.loadx",
          [nth(0n, as), head(pr), tail(pr), [sym("imm-i"), 1n], of_],
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          null
        );
      })() : null));
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(((rw === null) ? ins : rw), acc), (al_truthy(chg) ? chg : al_bool((!(rw === null)))));
    } else if (((at === null) &&
      al_equal(op, "l.store") &&
      (xaListLen(as) === 4n) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      (!(al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i16"))) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_equal(al_str(xaAirVOpType(nth(1n, as), valtbl)), "ptr"))) {
      const bp = nth(1n, as);
      const of_ = nth(2n, as);
      const val = nth(3n, as);
      const rw = ((al_eq(xaAirVOpTag(of_), sym("var")) && addM.has(xaAirVOpArg1(of_))) ? (() => {
        const pr = (addM.get(xaAirVOpArg1(of_)) ?? null);
        return xaAirMkInst(
          null,
          "l.storex",
          [nth(0n, as), bp, head(pr), [sym("imm-i"), 1n], [sym("imm-i"), tail(pr)], val],
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          null
        );
      })() : ((al_eq(xaAirVOpTag(of_), sym("imm-i")) &&
        (xaAirVOpArg1(of_) >= 0n) &&
        (xaAirVOpArg1(of_) <= 2147483647n) &&
        paddM.has(xaAirVOpArg1(bp)) &&
        al_eq(xaAirVOpTag(tail((paddM.get(xaAirVOpArg1(bp)) ?? null))), sym("var"))) ? (() => {
        const pr = (paddM.get(xaAirVOpArg1(bp)) ?? null);
        return xaAirMkInst(
          null,
          "l.storex",
          [nth(0n, as), head(pr), tail(pr), [sym("imm-i"), 1n], of_, val],
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          null
        );
      })() : null));
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(((rw === null) ? ins : rw), acc), (al_truthy(chg) ? chg : al_bool((!(rw === null)))));
    } else {
      return xaR8imInsts(insts, al_wrap((i + 1n)), n, addM, paddM, valtbl, cons(ins, acc), chg);
    }
  }
}

/** Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`. */
// local
function xaR8imBlks(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const r = xaR8imInsts(iv, 0n, al_len(iv), new Map(), new Map(), valtbl, null, null);
    const nblk = (
      al_truthy(tail(r))
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaR8imBlks(blocks, al_wrap((b + 1n)), nb, valtbl, cons(nblk, acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/** General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`. */
export function xaAirOptR8FoldIdxMemFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const attrs = xaAirFnAttrs(fn);
  if (((nb === 0n) ||
    (!(al_truthy(xaAirVHasAttrP(attrs, "noguard")))) ||
    al_truthy(xaAirVHasAttrP(attrs, "tgt-wasm")))) {
    return fn;
  } else {
    const r = xaR8imBlks(blocks, 0n, nb, xaAirFnValtbl(fn), null, null);
    if (al_truthy(tail(r))) {
      return xaAirOptDceFn(xaAirOptRebuildFn(fn, head(r)));
    } else {
      return fn;
    }
  }
}

/** True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`. */
// local
function xaR8cpArgsTargetP(xs: unknown, tgtNm: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const a = head(xs);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    if ((al_eq(tg, sym("blk-ref")) && al_equal(xaAirVOpArg1(a), tgtNm))) {
      return true;
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaR8cpArgsTargetP(cons(nth(2n, a), tail(xs)), tgtNm);
    } else {
      return xaR8cpArgsTargetP(tail(xs), tgtNm);
    }
  }
}

/** True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`. */
// local
function xaR8cpEntryHasPredP(blks: readonly unknown[], i: bigint, nb: bigint, entryNm: unknown): unknown {
  if ((i >= nb)) {
    return null;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blks, i));
    if (((!(tm === null)) && al_truthy(xaR8cpArgsTargetP(xaAirTermArgs(tm), entryNm)))) {
      return true;
    } else {
      return xaR8cpEntryHasPredP(blks, al_wrap((i + 1n)), nb, entryNm);
    }
  }
}

/** True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization. */
// local
function xaR8cpCalleeOkP(fn: unknown): unknown {
  const at = xaAirFnAttrs(fn);
  const nm = al_str(xaAirFnName(fn));
  const blks = xaAirFnBlocks(fn);
  const nb = (vecp(blks) ? al_len(blks) : 0n);
  return (
    (nb >= 4n)
      ? (
        (nb <= 80n)
          ? (
            (xaR8mlCountLh(blks, 0n, nb, 0n) > 0n)
              ? (
                (!(al_truthy(xaR8cpEntryHasPredP(blks, 0n, nb, xaAirBlkName(al_vec_ref(blks, 0n))))))
                  ? (
                    (!(al_truthy(xaBeX64FnHasVolP(blks, 0n, nb))))
                      ? (
                        al_truthy(xaAirVHasAttrP(at, "noguard"))
                          ? (
                            al_truthy(xaAirVHasAttrP(at, "no-tc"))
                              ? (
                                al_bool((!(al_truthy(xaAirVHasAttrP(at, "isr"))))) &&
                                (
                                  al_bool((!(al_truthy(xaAirVHasAttrP(at, "entry"))))) &&
                                  (
                                    al_bool((!(al_truthy(xaAirVHasAttrP(at, "ffi-export"))))) &&
                                    (
                                      al_bool((!(al_truthy(xaAirVHasAttrP(at, "opt-size"))))) &&
                                      (
                                        al_bool((!((al_len(nm) >= 3n) && al_truthy(stringEqAt(nm, 0n, "rt_"))))) &&
                                        al_bool((!(al_truthy(xaAirOptHasHandlerP(blks, 0n, nb)))))
                                      )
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
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Build a map of parameter name -> param index for `i64` parameters of `fn`. */
// local
function xaR8cpParamIdx(ps: unknown, k: bigint, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    const p = head(ps);
    return xaR8cpParamIdx(tail(ps), al_wrap((k + 1n)), (al_equal(al_str(xaAirVParamType(p)), "i64") ? mapPut(m, xaAirVParamName(p), k) : m));
  }
}

/** True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`. */
// local
function xaR8cpUsedInCmpInsts(insts: readonly unknown[], i: bigint, n: bigint, pnm: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if (((al_truthy(xaAirOptLCmpOpP(op)) || al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
      al_truthy(xaR8mlOpsUseP(xaAirInstArgs(ins), pnm)))) {
      return true;
    } else {
      return xaR8cpUsedInCmpInsts(insts, al_wrap((i + 1n)), n, pnm);
    }
  }
}

/** Block walk for `xa-r8cp-used-in-cmp-insts`. */
// local
function xaR8cpUsedInCmpBlks(blocks: readonly unknown[], b: bigint, nb: bigint, pnm: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaR8cpUsedInCmpInsts(iv, 0n, al_len(iv), pnm);
  })())) {
    return true;
  } else {
    return xaR8cpUsedInCmpBlks(blocks, al_wrap((b + 1n)), nb, pnm);
  }
}

/** Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`. */
// local
function xaR8cpMatchArgs(args: unknown, ps: unknown, k: bigint, cblks: unknown, cnb: unknown, acc: unknown): unknown {
  if (((args === null) || (ps === null))) {
    return reverse(acc);
  } else {
    const a = head(args);
    const p = head(ps);
    const hit = (
      al_equal(al_str(xaAirVParamType(p)), "i64")
        ? (
          al_eq(xaAirVOpTag(a), sym("imm-i"))
            ? (
              numberp(xaAirVOpArg1(a))
                ? ((!f64p(xaAirVOpArg1(a))) ? xaR8cpUsedInCmpBlks(cblks, 0n, cnb, xaAirVParamName(p)) : null)
                : null
            )
            : null
        )
        : null
    );
    return xaR8cpMatchArgs(tail(args), tail(ps), al_wrap((k + 1n)), cblks, cnb, (al_truthy(hit) ? cons(cons(k, xaAirVOpArg1(a)), acc) : acc));
  }
}

/** Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones. */
// local
function xaR8cpKey(cnm: unknown, pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return (cnm + acc);
  } else {
    return xaR8cpKey(cnm, tail(pairs), (acc + ("|" + (al_str(head(head(pairs))) + ("=" + al_str(tail(head(pairs))))))));
  }
}

/** Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params. */
// local
function xaR8cpSubstMap(ps: unknown, k: bigint, pairs: unknown, m: unknown): unknown {
  if (((ps === null) || (pairs === null))) {
    return m;
  } else if ((k === head(head(pairs)))) {
    return xaR8cpSubstMap(tail(ps), al_wrap((k + 1n)), tail(pairs), mapPut(m, xaAirVParamName(head(ps)), [sym("imm-i"), tail(head(pairs))]));
  } else {
    return xaR8cpSubstMap(tail(ps), al_wrap((k + 1n)), pairs, m);
  }
}

/** Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`. */
// local
function xaR8cpSubstBlks(blocks: readonly unknown[], b: bigint, nb: bigint, sm: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const niv = xaR8cpSubstInsts(iv, 0n, al_len(iv), sm, null);
    const tm = xaAirBlkTerm(blk);
    const ntm = ((tm === null) ? null : xaAirOptSubstTerm(tm, sm));
    return xaR8cpSubstBlks(blocks, al_wrap((b + 1n)), nb, sm, cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), niv, ntm, xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

/** Substitute constant parameters across `insts[i..n)`. */
// local
function xaR8cpSubstInsts(insts: readonly unknown[], i: bigint, n: bigint, sm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaR8cpSubstInsts(insts, al_wrap((i + 1n)), n, sm, cons(xaAirOptSubstInst(al_vec_ref(insts, i), sm), acc));
  }
}

/** Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`. */
// local
function xaR8cpMakeClone(callee: unknown, cloneNm: unknown, pairs: unknown): unknown {
  const blks = xaAirFnBlocks(callee);
  const nb = al_len(blks);
  const sm = xaR8cpSubstMap(xaAirBlkParams(al_vec_ref(blks, 0n)), 0n, pairs, new Map());
  const nblks = xaR8cpSubstBlks(blks, 0n, nb, sm, null);
  const f0 = xaAirMkFn(
    cloneNm,
    xaAirFnParams(callee),
    xaAirFnRets(callee),
    xaAirFnEffects(callee),
    xaAirFnCaps(callee),
    nblks,
    null,
    null,
    null,
    xaAirFnAttrs(callee)
  );
  return xaAirOptLFnPre(xaAirOptRebuildFn(f0, nblks));
}

/** Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`. */
// local
function xaR8cpFreshName(cnm: unknown, cid: bigint, allNames: unknown): unknown {
  const cand = ("xfn_" + (cnm + ("__cp" + al_str(cid))));
  if (((!allNames.has(cand)) && (!(allNames.has(al_sub(cand, 4n, al_len(cand))))))) {
    return cons(cand, al_wrap((cid + 1n)));
  } else {
    return xaR8cpFreshName(cnm, al_wrap((cid + 1n)), allNames);
  }
}

/** Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`. */
// local
function xaR8cpRwInsts(insts: readonly unknown[], i: bigint, n: bigint, callerNm: unknown, fnMap: unknown, allNames: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), st, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const cid = al_at(st, 2n);
    const cnm = (
      (al_equal(op, "call.rt") && pairp(as) && al_eq(xaAirVOpTag(head(as)), sym("imm-sym")))
        ? al_str(xaAirVOpArg1(head(as)))
        : null
    );
    const callee = (
      ((!(cnm === null)) && (!(al_equal(cnm, callerNm))) && (cid < 8n) && fnMap.has(cnm))
        ? (fnMap.get(cnm) ?? null)
        : null
    );
    const pairs = (
      (callee === null)
        ? null
        : (() => {
          const cblks = xaAirFnBlocks(callee);
          return xaR8cpMatchArgs(tail(as), xaAirFnParams(callee), 0n, cblks, al_len(cblks), null);
        })()
    );
    if ((pairs === null)) {
      return xaR8cpRwInsts(insts, al_wrap((i + 1n)), n, callerNm, fnMap, allNames, st, cons(ins, acc), chg);
    } else {
      const key = xaR8cpKey(cnm, pairs, "");
      const km = al_at(st, 1n);
      const existing = (km.has(key) ? (km.get(key) ?? null) : null);
      const fr = ((!(existing === null)) ? cons(existing, cid) : xaR8cpFreshName(cnm, cid, allNames));
      const clNm = head(fr);
      const st1 = (
        (!(existing === null))
          ? st
          : (() => {
            const clFn = xaR8cpMakeClone(callee, clNm, pairs);
            return [cons(clFn, al_at(st, 0n)), mapPut(km, key, clNm), tail(fr)];
          })()
      );
      const nins = xaAirMkInst(
        xaAirInstDsts(ins),
        "call.rt",
        cons([sym("imm-sym"), clNm], tail(as)),
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      );
      return xaR8cpRwInsts(insts, al_wrap((i + 1n)), n, callerNm, fnMap, allNames, st1, cons(nins, acc), true);
    }
  }
}

/** Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`. */
// local
function xaR8cpRwBlks(blocks: readonly unknown[], b: bigint, nb: bigint, callerNm: unknown, fnMap: unknown, allNames: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), st, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const r = xaR8cpRwInsts(iv, 0n, al_len(iv), callerNm, fnMap, allNames, st, null, null);
    const nblk = (
      al_truthy(nth(2n, r))
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaR8cpRwBlks(blocks, al_wrap((b + 1n)), nb, callerNm, fnMap, allNames, nth(1n, r), cons(nblk, acc), (al_truthy(chg) ? chg : nth(2n, r)));
  }
}

/** Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies. */
// local
function xaR8cpIndexCallees(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    const f = head(fns);
    return xaR8cpIndexCallees(tail(fns), (al_truthy(xaR8cpCalleeOkP(f)) ? mapPut(m, al_str(xaAirFnName(f)), f) : m));
  }
}

/** Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning). */
// local
function xaR8cpAllNames(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    return xaR8cpAllNames(tail(fns), mapPut(m, al_str(xaAirFnName(head(fns))), true));
  }
}

/** Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained. */
export function xaAirOptR8ConstpropIndex(origFns: unknown): unknown {
  const fnMap = xaR8cpIndexCallees(origFns, new Map());
  if ((al_len(fnMap) === 0n)) {
    return null;
  } else {
    return cons(fnMap, xaR8cpAllNames(origFns, new Map()));
  }
}

/** Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA). */
// local
function xaR8cpWalkFns(fns: unknown, fnMap: unknown, allNames: unknown, st: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return xaAppendFast(reverse(al_at(st, 0n)), reverse(acc));
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    const nb = (vecp(blks) ? al_len(blks) : 0n);
    const at = xaAirFnAttrs(fn);
    if (((nb === 0n) || (!(al_truthy(xaAirVHasAttrP(at, "no-tc")))))) {
      return xaR8cpWalkFns(tail(fns), fnMap, allNames, st, cons(fn, acc));
    } else {
      const r = xaR8cpRwBlks(blks, 0n, nb, al_str(xaAirFnName(fn)), fnMap, allNames, st, null, null);
      const nfn = (al_truthy(nth(2n, r)) ? xaAirOptRebuildFn(fn, nth(0n, r)) : fn);
      return xaR8cpWalkFns(tail(fns), fnMap, allNames, nth(1n, r), cons(nfn, acc));
    }
  }
}

/**
 * Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
 * Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
 */
export function xaAirOptR8ConstpropMod(fns: unknown, cpIdx: unknown): unknown {
  if ((cpIdx === null)) {
    return fns;
  } else {
    return xaR8cpWalkFns(fns, head(cpIdx), tail(cpIdx), [null, new Map(), 0n], null);
  }
}

/** Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`). */
// local
function xaR8seUseBlks(blocks: readonly unknown[], i: bigint, nb: bigint, vn: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return acc;
  } else if ((xaListLen(acc) > 2n)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, i);
    const iv = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const hit = al_or(
      xaR8mlInstsUseP(iv, 0n, al_len(iv), vn),
      () => ((!(tm === null)) ? xaR8mlOpsUseP(xaAirTermArgs(tm), vn) : null)
    );
    return xaR8seUseBlks(blocks, al_wrap((i + 1n)), nb, vn, (al_truthy(hit) ? cons(i, acc) : acc));
  }
}

/** Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args). */
// local
function xaR8seCntOps(wl: unknown, vn: unknown, c: bigint): unknown {
  if ((wl === null)) {
    return c;
  } else {
    const a = head(wl);
    const r = tail(wl);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    if ((al_eq(tg, sym("var")) && al_equal(xaAirVOpArg1(a), vn))) {
      return xaR8seCntOps(r, vn, al_wrap((c + 1n)));
    } else if (al_eq(tg, sym("blk-ref"))) {
      return xaR8seCntOps(xaAppendFast(xaAirVOpArg2(a), r), vn, c);
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaR8seCntOps(cons(nth(2n, a), r), vn, c);
    } else {
      return xaR8seCntOps(r, vn, c);
    }
  }
}

/** Count uses of `vn` across `blocks[i..nb)`. */
// local
function xaR8seUses(blocks: readonly unknown[], i: bigint, nb: bigint, vn: unknown, c: bigint): unknown {
  if (((i >= nb) || (c > 2n))) {
    return c;
  } else {
    const blk = al_vec_ref(blocks, i);
    const iv = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const c1 = xaR8seUsesInsts(iv, 0n, al_len(iv), vn, c);
    const c2 = ((tm === null) ? c1 : xaR8seCntOps(xaAirTermArgs(tm), vn, c1));
    return xaR8seUses(blocks, al_wrap((i + 1n)), nb, vn, c2);
  }
}

/** Count uses of `vn` in `insts[i..n)`. */
// local
function xaR8seUsesInsts(insts: readonly unknown[], i: bigint, n: bigint, vn: unknown, c: bigint): unknown {
  if ((i >= n)) {
    return c;
  } else {
    return xaR8seUsesInsts(insts, al_wrap((i + 1n)), n, vn, xaR8seCntOps(xaAirInstArgs(al_vec_ref(insts, i)), vn, c));
  }
}

/**
 * Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
 * Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
 */
// local
function xaR8seSpliceInto(blocks: readonly unknown[], ub: bigint, iShr: unknown, iAnd: unknown, shrNm: unknown, andNm: unknown, tag: bigint, vt: unknown, taken: unknown): unknown {
  const blk = al_vec_ref(blocks, ub);
  const iv = xaAirBlkInsts(blk);
  const tm = xaAirBlkTerm(blk);
  const fs = xaR8FreshVar((shrNm + "_sk"), tag, vt, taken);
  const ns = nth(0n, fs);
  const fa = xaR8FreshVar((andNm + "_sk"), tag, vt, nth(2n, fs));
  const na = nth(0n, fa);
  const nt = ((nth(1n, fs) > nth(1n, fa)) ? nth(1n, fs) : nth(1n, fa));
  const i1 = xaAirMkInst([[ns, "i64"]], "l.shr", xaAirInstArgs(iShr), null, null, null);
  const i2 = xaAirMkInst(
    [[na, "i64"]],
    "l.and",
    [[sym("var"), ns], nth(1n, xaAirInstArgs(iAnd))],
    null,
    null,
    null
  );
  const sm = mapPut(new Map(), andNm, [sym("var"), na]);
  const niv = xaR8seRwInsts(iv, 0n, al_len(iv), sm, [i2, i1]);
  const ntm = ((tm === null) ? null : xaAirOptSubstTerm(tm, sm));
  const at = xaAirBlkAttrs(blk);
  const nat = (al_truthy(xaAirVHasAttrP(at, "cold")) ? at : cons("cold", at));
  return [
    vecSet(
      blocks,
      ub,
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), niv, ntm, nat)
    ),
    nt,
    nth(2n, fa)
  ];
}

/** Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`. */
// local
function xaR8seRwInsts(insts: readonly unknown[], i: bigint, n: bigint, sm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaR8seRwInsts(insts, al_wrap((i + 1n)), n, sm, cons(xaAirOptSubstInst(al_vec_ref(insts, i), sm), acc));
  }
}

/** True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`. */
// local
function xaR8seUbsOkP(ubs: unknown, srcB: bigint, blocks: readonly unknown[], pcM: unknown): unknown {
  if ((ubs === null)) {
    return true;
  } else if (((head(ubs) <= 0n) ||
    (head(ubs) === srcB) ||
    al_truthy((() => {
      const b = al_vec_ref(blocks, head(ubs));
      return al_or(xaR8mlLhP(b), () => al_bool((!(xaR8mlPc(pcM, xaAirBlkName(b)) === 1n))));
    })()))) {
    return null;
  } else {
    return xaR8seUbsOkP(tail(ubs), srcB, blocks, pcM);
  }
}

/**
 * Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
 * non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
 */
// local
function xaR8seScan(fn: unknown, blocks: readonly unknown[], b: bigint, nb: bigint, pcM: unknown, tag: bigint): unknown {
  if ((b >= nb)) {
    return fn;
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const ni = al_len(iv);
    if (((ni < 3n) || al_truthy(xaR8mlLhP(blk)))) {
      return xaR8seScan(fn, blocks, al_wrap((b + 1n)), nb, pcM, tag);
    } else {
      const i0 = al_vec_ref(iv, 0n);
      const i1 = al_vec_ref(iv, 1n);
      const d0 = xaAirInstDsts(i0);
      const d1 = xaAirInstDsts(i1);
      const a0 = xaAirInstArgs(i0);
      const a1 = xaAirInstArgs(i1);
      const ok0 = (
        al_equal(al_str(xaAirInstOp(i0)), "l.shr") &&
        (
          al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
          (
            al_bool((xaAirInstAttrs(i0) === null)) &&
            (
              al_bool((xaAirInstAttrs(i1) === null)) &&
              (
                pairp(d0) &&
                (
                  al_bool((tail(d0) === null)) &&
                  (
                    pairp(d1) &&
                    (
                      al_bool((tail(d1) === null)) &&
                      (
                        al_equal(al_str(xaAirVParamType(head(d0))), "i64") &&
                        (
                          al_equal(al_str(xaAirVParamType(head(d1))), "i64") &&
                          (
                            al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-i")) &&
                            (
                              al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
                              (
                                al_equal(xaAirVOpArg1(nth(0n, a1)), xaAirVDstName(head(d0))) &&
                                al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i"))
                              )
                            )
                          )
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
      if ((!al_truthy(ok0))) {
        return xaR8seScan(fn, blocks, al_wrap((b + 1n)), nb, pcM, tag);
      } else {
        const sn = xaAirVDstName(head(d0));
        const an = xaAirVDstName(head(d1));
        const ubs = ((xaR8seUses(blocks, 0n, nb, sn, 0n) === 1n) ? xaR8seUseBlks(blocks, 0n, nb, an, null) : null);
        if (((ubs === null) || (xaListLen(ubs) > 2n) || (!(al_truthy(xaR8seUbsOkP(ubs, b, blocks, pcM)))))) {
          return xaR8seScan(fn, blocks, al_wrap((b + 1n)), nb, pcM, tag);
        } else {
          const niv = xaR8seRwInsts(iv, 2n, ni, new Map(), null);
          const b0 = vecSet(
            blocks,
            b,
            xaAirMkBlk(
              xaAirBlkId(blk),
              xaAirBlkName(blk),
              xaAirBlkParams(blk),
              niv,
              xaAirBlkTerm(blk),
              xaAirBlkAttrs(blk)
            )
          );
          const sr = xaR8seSpliceAll(ubs, b0, i0, i1, sn, an, tag, xaAirFnValtbl(fn), new Map());
          const nfn = xaAirOptRebuildFn(fn, nth(0n, sr));
          return xaR8seScan(nfn, xaAirFnBlocks(nfn), al_wrap((b + 1n)), nb, pcM, nth(1n, sr));
        }
      }
    }
  }
}

/** Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`. */
// local
function xaR8seSpliceAll(ubs: unknown, blocks: readonly unknown[], i0: unknown, i1: unknown, sn: unknown, an: unknown, tag: bigint, vt: unknown, taken: unknown): unknown {
  if ((ubs === null)) {
    return [blocks, tag, taken];
  } else {
    const r = xaR8seSpliceInto(blocks, head(ubs), i0, i1, sn, an, tag, vt, taken);
    return xaR8seSpliceAll(tail(ubs), nth(0n, r), i0, i1, sn, an, nth(1n, r), vt, nth(2n, r));
  }
}

/** General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children. */
export function xaAirOptR8SinkExtractFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const at = xaAirFnAttrs(fn);
  if (((nb < 4n) ||
    (!(al_truthy(xaAirVHasAttrP(at, "noguard")))) ||
    al_truthy(xaAirVHasAttrP(at, "opt-size")) ||
    al_truthy(xaAirVHasAttrP(at, "isr")) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)))) {
    return fn;
  } else {
    const pcM = tail(xaR8mlScanBlks(blocks, 0n, nb, new Map(), new Map()));
    return xaR8seScan(fn, blocks, 0n, nb, pcM, 0n);
  }
}

/** True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil. */
// local
function xaR8crRetConst(blk: unknown): unknown {
  const iv = xaAirBlkInsts(blk);
  const tm = xaAirBlkTerm(blk);
  const at = xaAirBlkAttrs(blk);
  if (((xaAirBlkParams(blk) === null) &&
    ((vecp(iv) ? al_len(iv) : 0n) === 0n) &&
    (!(al_truthy(xaAirVHasAttrP(at, "loop-header")))) &&
    (!(al_truthy(xaAirVHasAttrP(at, "handler")))) &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "ret") &&
    al_truthy((() => {
      const as = xaAirTermArgs(tm);
      return (
        pairp(as) &&
        (
          al_bool((tail(as) === null)) &&
          (pairp(head(as)) && al_eq(xaAirVOpTag(head(as)), sym("imm-i")))
        )
      );
    })()))) {
    return xaAirVOpArg1(head(xaAirTermArgs(tm)));
  } else {
    return null;
  }
}

/**
 * Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
 * whether any loop header exists, and whether any positive/other return exists.
 */
// local
function xaR8crScan(blocks: unknown, i: bigint, n: bigint, canonM: unknown, redirM: unknown, hasLh: unknown, hasOther: unknown): unknown {
  if ((i >= n)) {
    return [canonM, redirM, hasLh, hasOther];
  } else {
    const blk = al_vec_ref(blocks, i);
    const at = xaAirBlkAttrs(blk);
    const lh1 = (al_truthy(hasLh) ? hasLh : xaAirVHasAttrP(at, "loop-header"));
    const k = ((i === 0n) ? null : xaR8crRetConst(blk));
    if ((k === null)) {
      const tm = xaAirBlkTerm(blk);
      const oth1 = (
        al_truthy(hasOther)
          ? hasOther
          : (al_bool((!(tm === null))) && al_equal(al_str(xaAirTermOp(tm)), "ret"))
      );
      return xaR8crScan(blocks, al_wrap((i + 1n)), n, canonM, redirM, lh1, oth1);
    } else {
      const bn = xaAirBlkName(blk);
      const oth1 = (al_truthy(hasOther) ? hasOther : al_bool((k > 0n)));
      if (canonM.has(k)) {
        return xaR8crScan(blocks, al_wrap((i + 1n)), n, canonM, mapPut(redirM, bn, (canonM.get(k) ?? null)), lh1, oth1);
      } else {
        return xaR8crScan(blocks, al_wrap((i + 1n)), n, mapPut(canonM, k, bn), redirM, lh1, oth1);
      }
    }
  }
}

/** Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`. */
// local
function xaR8crRwArgs(args: unknown, redirM: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const tg = (pairp(a) ? xaAirVOpTag(a) : null);
    return xaR8crRwArgs(tail(args), redirM, cons(
      ((al_eq(tg, sym("blk-ref")) && redirM.has(xaAirVOpArg1(a))) ? [sym("blk-ref"), (redirM.get(xaAirVOpArg1(a)) ?? null), xaAirVOpArg2(a)] : ((al_eq(tg, sym("sw-arm")) &&
        pairp(nth(2n, a)) &&
        al_eq(xaAirVOpTag(nth(2n, a)), sym("blk-ref")) &&
        redirM.has(xaAirVOpArg1(nth(2n, a)))) ? [
        sym("sw-arm"),
        nth(1n, a),
        [sym("blk-ref"), (redirM.get(xaAirVOpArg1(nth(2n, a))) ?? null), xaAirVOpArg2(nth(2n, a))]
      ] : a)),
      acc
    ));
  }
}

/** Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`. */
// local
function xaR8crRewrite(blocks: unknown, i: bigint, n: bigint, oid: bigint, redirM: unknown, coldM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, i);
    const bn = xaAirBlkName(blk);
    if (redirM.has(bn)) {
      return xaR8crRewrite(blocks, al_wrap((i + 1n)), n, oid, redirM, coldM, acc);
    } else {
      const tm = xaAirBlkTerm(blk);
      const ntm = (
        (tm === null)
          ? tm
          : xaAirMkTerm(
            xaAirTermOp(tm),
            xaR8crRwArgs(xaAirTermArgs(tm), redirM, null),
            xaAirTermSrc(tm),
            xaAirTermAttrs(tm)
          )
      );
      const at = xaAirBlkAttrs(blk);
      const nat = ((coldM.has(bn) && (!(al_truthy(xaAirVHasAttrP(at, "cold"))))) ? cons("cold", at) : at);
      const nb = xaAirMkBlk(oid, bn, xaAirBlkParams(blk), xaAirBlkInsts(blk), ntm, nat);
      return xaR8crRewrite(blocks, al_wrap((i + 1n)), n, al_wrap((oid + 1n)), redirM, coldM, cons(nb, acc));
    }
  }
}

/** Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true. */
// local
function xaR8crColdSet(ks: unknown, canonM: unknown, hasOther: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    return xaR8crColdSet(tail(ks), canonM, hasOther, ((al_truthy(hasOther) && (k <= 0n)) ? mapPut(m, (canonM.get(k) ?? null), true) : m));
  }
}

/**
 * General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
 * out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
 */
export function xaAirOptR8ColdRetFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const at = xaAirFnAttrs(fn);
  if (((nb < 6n) ||
    (!(al_truthy(xaAirVHasAttrP(at, "noguard")))) ||
    al_truthy(xaAirVHasAttrP(at, "isr")) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)))) {
    return fn;
  } else {
    const sc = xaR8crScan(blocks, 0n, nb, new Map(), new Map(), null, null);
    const canonM = nth(0n, sc);
    const redirM = nth(1n, sc);
    const hasLh = nth(2n, sc);
    const hasOther = nth(3n, sc);
    if (((!al_truthy(hasLh)) || (al_len(redirM) < 2n))) {
      return fn;
    } else {
      const coldM = xaR8crColdSet(mapKeys(canonM), canonM, hasOther, new Map());
      const nblks = xaR8crRewrite(blocks, 0n, nb, 0n, redirM, coldM, null);
      return xaAirOptRebuildFn(fn, nblks);
    }
  }
}

/** True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`. */
// local
function xaR8icArgsMatch(at: unknown, af: unknown, vOp: unknown, v1: unknown, hits: unknown): unknown {
  if (((at === null) && (af === null))) {
    return al_bool((hits === 1n));
  } else if (((at === null) || (af === null))) {
    return null;
  } else if (al_equal(head(at), head(af))) {
    return xaR8icArgsMatch(tail(at), tail(af), vOp, v1, hits);
  } else if ((al_equal(head(af), vOp) &&
    pairp(head(at)) &&
    al_eq(xaAirVOpTag(head(at)), sym("var")) &&
    al_equal(xaAirVOpArg1(head(at)), v1))) {
    return xaR8icArgsMatch(tail(at), tail(af), vOp, v1, al_wrap((hits + 1n)));
  } else {
    return null;
  }
}

/** Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`. */
// local
function xaR8icMatchArm(incBlk: unknown, jref: unknown): unknown {
  const iv = xaAirBlkInsts(incBlk);
  const tm = xaAirBlkTerm(incBlk);
  const at = xaAirBlkAttrs(incBlk);
  if ((!((xaAirBlkParams(incBlk) === null) &&
    (al_len(iv) === 1n) &&
    (!(al_truthy(xaAirVHasAttrP(at, "loop-header")))) &&
    (!(al_truthy(xaAirVHasAttrP(at, "handler")))) &&
    (!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "jump") &&
    al_truthy((() => {
      const tas = xaAirTermArgs(tm);
      return (
        pairp(tas) &&
        (
          al_bool((tail(tas) === null)) &&
          (
            al_eq(xaAirVOpTag(head(tas)), sym("blk-ref")) &&
            al_equal(xaAirVOpArg1(head(tas)), xaAirVOpArg1(jref))
          )
        )
      );
    })())))) {
    return null;
  } else {
    const ins = al_vec_ref(iv, 0n);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    const argsT = xaAirVOpArg2(head(xaAirTermArgs(tm)));
    const argsF = xaAirVOpArg2(jref);
    if ((al_equal(op, "l.add") &&
      pairp(ds) &&
      (tail(ds) === null) &&
      al_equal(al_str(xaAirVParamType(head(ds))), "i64") &&
      pairp(as) &&
      pairp(tail(as)) &&
      (tail(tail(as)) === null) &&
      pairp(nth(1n, as)) &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(1n, as)), 1n) &&
      al_truthy(xaR8icArgsMatch(argsT, argsF, nth(0n, as), xaAirVParamName(head(ds)), 0n)))) {
      return [xaAirVParamName(head(ds)), nth(0n, as), argsT];
    } else {
      return null;
    }
  }
}

/** Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`. */
// local
function xaR8icScan(blocks: unknown, i: bigint, n: bigint, bidx: unknown, pcM: unknown, vt: unknown, dropM: unknown, tag: bigint, taken: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    if (al_truthy(chg)) {
      return cons(xaR8icPrune(reverse(acc), dropM, 0n, null), true);
    } else {
      return cons(blocks, null);
    }
  } else {
    const blk = al_vec_ref(blocks, i);
    const bn = xaAirBlkName(blk);
    const tm = xaAirBlkTerm(blk);
    if ((dropM.has(bn) || (tm === null) || (!(al_equal(al_str(xaAirTermOp(tm)), "br"))))) {
      return xaR8icScan(blocks, al_wrap((i + 1n)), n, bidx, pcM, vt, dropM, tag, taken, cons(blk, acc), chg);
    } else {
      const tas = xaAirTermArgs(tm);
      const cOp = nth(0n, tas);
      const tref = nth(1n, tas);
      const fref = nth(2n, tas);
      const tnm = xaAirVOpArg1(tref);
      const tid = (
        ((xaAirVOpArg2(tref) === null) &&
          pcM.has(tnm) &&
          ((pcM.get(tnm) ?? null) === 1n) &&
          (!(al_equal(tnm, bn))) &&
          bidx.has(tnm))
          ? (bidx.get(tnm) ?? null)
          : -1n
      );
      const m = ((tid > 0n) ? xaR8icMatchArm(al_vec_ref(blocks, tid), fref) : null);
      if ((m === null)) {
        return xaR8icScan(blocks, al_wrap((i + 1n)), n, bidx, pcM, vt, dropM, tag, taken, cons(blk, acc), chg);
      } else {
        const v1 = nth(0n, m);
        const vOp = nth(1n, m);
        const argsT = nth(2n, m);
        const fr = xaR8FreshVar("_r8ic_", tag, vt, taken);
        const vz = nth(0n, fr);
        const iZ = xaAirMkInst([[vz, "i64"]], "l.zext", [[sym("imm-type"), "i64"], cOp], null, null, null);
        const iA = xaAirMkInst([[v1, "i64"]], "l.add", [vOp, [sym("var"), vz]], null, null, null);
        const iv = xaAirBlkInsts(blk);
        const niv = xaAirOptLicmVecAppend(iv, 0n, al_len(iv), [iZ, iA], null);
        const ntm = xaAirMkTerm(
          "jump",
          [[sym("blk-ref"), xaAirVOpArg1(fref), argsT]],
          xaAirTermSrc(tm),
          xaAirTermAttrs(tm)
        );
        const nblk = xaAirMkBlk(xaAirBlkId(blk), bn, xaAirBlkParams(blk), niv, ntm, xaAirBlkAttrs(blk));
        return xaR8icScan(blocks, al_wrap((i + 1n)), n, bidx, pcM, vt, mapPut(dropM, tnm, true), nth(1n, fr), nth(2n, fr), cons(nblk, acc), true);
      }
    }
  }
}

/** Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially. */
// local
function xaR8icPrune(xs: unknown, dropM: unknown, oid: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = head(xs);
    if (dropM.has(xaAirBlkName(b))) {
      return xaR8icPrune(tail(xs), dropM, oid, acc);
    } else {
      return xaR8icPrune(tail(xs), dropM, al_wrap((oid + 1n)), cons(
        xaAirMkBlk(
          oid,
          xaAirBlkName(b),
          xaAirBlkParams(b),
          xaAirBlkInsts(b),
          xaAirBlkTerm(b),
          xaAirBlkAttrs(b)
        ),
        acc
      ));
    }
  }
}

/** General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`. */
export function xaAirOptR8IfconvIncFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const bidx = xaAirFnBlkidx(fn);
  const at = xaAirFnAttrs(fn);
  if (((nb < 3n) ||
    (bidx === null) ||
    (!(al_truthy(xaAirVHasAttrP(at, "noguard")))) ||
    al_truthy(xaAirVHasAttrP(at, "isr")) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)))) {
    return fn;
  } else {
    const pcM = tail(xaR8mlScanBlks(blocks, 0n, nb, new Map(), new Map()));
    const r = xaR8icScan(blocks, 0n, nb, bidx, pcM, xaAirFnValtbl(fn), new Map(), 0n, new Map(), null, null);
    if (al_truthy(tail(r))) {
      return xaAirOptRebuildFn(fn, head(r));
    } else {
      return fn;
    }
  }
}

/** Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms. */
// local
function xaAirRtSStrLtLoop(a: unknown, b: unknown, i: bigint, na: bigint, nb: bigint): unknown {
  if ((i >= na)) {
    return al_bool((na < nb));
  } else if ((i >= nb)) {
    return null;
  } else if ((!(al_at(a, i) === al_at(b, i)))) {
    return al_bool((al_at(a, i) < al_at(b, i)));
  } else {
    return xaAirRtSStrLtLoop(a, b, al_wrap((i + 1n)), na, nb);
  }
}

/** Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`. */
export function xaAirRtSSumAtom(a: unknown, b: unknown): unknown {
  if (al_truthy(xaAirRtSStrLtLoop(a, b, 0n, al_len(a), al_len(b)))) {
    return ("xa-s-sum|" + (a + ("|" + b)));
  } else {
    return ("xa-s-sum|" + (b + ("|" + a)));
  }
}

/** True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`. */
export function xaAirRtSSumAtomP(s: unknown): unknown {
  return (al_bool((al_len(s) > 10n)) && al_equal(al_sub(s, 0n, 9n), "xa-s-sum|"));
}

/** Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`). */
export function xaAirRtSSumParts(s: unknown): unknown {
  if ((!al_truthy(xaAirRtSSumAtomP(s)))) {
    return null;
  } else {
    const bar = xaAirRtSFindBar(s, 9n, al_len(s));
    if (((bar < 0n) || (xaAirRtSFindBar(s, al_wrap((bar + 1n)), al_len(s)) >= 0n))) {
      return null;
    } else {
      return cons(al_sub(s, 9n, bar), al_sub(s, al_wrap((bar + 1n)), al_len(s)));
    }
  }
}

/** Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1. */
// local
function xaAirRtSFindBar(s: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === 124n)) {
    return i;
  } else {
    return xaAirRtSFindBar(s, al_wrap((i + 1n)), n);
  }
}

/** True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding). */
// local
function xaAirRtSNoBarP(s: unknown): unknown {
  return al_bool((xaAirRtSFindBar(s, 0n, al_len(s)) < 0n));
}

/** Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`. */
export function xaAirRtSSumAtomsFor(atoms: unknown, nm: unknown, acc: unknown): unknown {
  if ((atoms === null)) {
    return acc;
  } else {
    const a = head(atoms);
    const ps = xaAirRtSSumParts(a);
    const hit = (al_bool((!(ps === null))) && (al_equal(head(ps), nm) || al_equal(tail(ps), nm)));
    return xaAirRtSSumAtomsFor(tail(atoms), nm, (al_truthy(hit) ? cons(a, acc) : acc));
  }
}

/**
 * Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
 * Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
 * if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
 */
export function xaAirRtSSumNoovfP(fs: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaAirRtSNoBarP(a)) && al_truthy(xaAirRtSNoBarP(b))))) {
    return null;
  } else {
    const z = xaAirRtSZero();
    const la = xaAirRtSBound(fs, z, a);
    const lb = xaAirRtSBound(fs, z, b);
    if ((!((!(la === null)) && (la <= 0n) && (!(lb === null)) && (lb <= 0n)))) {
      return null;
    } else {
      const ls = xaAirRtSBound(fs, z, xaAirRtSSumAtom(a, b));
      if (((!(ls === null)) && (ls <= 0n))) {
        return true;
      } else {
        const ha = xaAirRtSBound(fs, a, z);
        const hb = xaAirRtSBound(fs, b, z);
        return (
          al_bool((!(ha === null))) &&
          (al_bool((!(hb === null))) && al_bool(((ha + hb) <= 9223372036854775807n)))
        );
      }
    }
  }
}

/** Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`. */
export function xaAirRtSPropSumLb(atoms: unknown, v: unknown, fs: unknown): unknown {
  if ((atoms === null)) {
    return fs;
  } else {
    const sa = head(atoms);
    const ps = xaAirRtSSumParts(sa);
    const fs1 = (
      ((!(ps === null)) && al_truthy(xaAirRtSSumNoovfP(fs, head(ps), tail(ps))))
        ? (() => {
          const z = xaAirRtSZero();
          const other = (al_equal(head(ps), v) ? tail(ps) : head(ps));
          const lv = xaAirRtSBound(fs, z, v);
          if (((!(lv === null)) && (lv <= 0n) && al_truthy(xaAirRtSSmallP(lv)))) {
            return xaAirRtSFactAdd(fs, other, sa, lv);
          } else {
            return fs;
          }
        })()
        : fs
    );
    return xaAirRtSPropSumLb(tail(atoms), v, fs1);
  }
}

/**
 * When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
 * `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
 */
export function xaAirRtSSumInboundsP(idx: unknown, n: unknown, w: unknown, env: unknown, fs: unknown): unknown {
  if ((!(al_truthy(xaAirRtSFormP(idx, 3n)) &&
    al_eq(head(idx), sym("+")) &&
    symbolp(nth(1n, idx)) &&
    symbolp(nth(2n, idx))))) {
    return null;
  } else {
    const a = symbolToString(nth(1n, idx));
    const b = symbolToString(nth(2n, idx));
    const z = xaAirRtSZero();
    if ((!(al_eq(xaSbGetVal(a, env), sym("i64")) &&
      al_eq(xaSbGetVal(b, env), sym("i64")) &&
      al_truthy(xaAirRtSProve(fs, z, a, 0n)) &&
      al_truthy(xaAirRtSProve(fs, z, b, 0n))))) {
      return null;
    } else {
      return xaAirRtSSumInbScan(xaAirRtSAtoms(fs, null), a, b, n, w, fs);
    }
  }
}

/** Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`. */
// local
function xaAirRtSSumInbScan(atoms: unknown, a: unknown, b: unknown, n: unknown, w: unknown, fs: unknown): unknown {
  if ((atoms === null)) {
    return null;
  } else {
    const sa = head(atoms);
    const ps = xaAirRtSSumParts(sa);
    if (((!(ps === null)) &&
      al_truthy(xaAirRtSSumNoovfP(fs, head(ps), tail(ps))) &&
      al_truthy(xaAirRtSProve(fs, sa, n, 0n)) &&
      ((al_equal(head(ps), a) && al_truthy(xaAirRtSProve(fs, b, tail(ps), (0n - w)))) ||
        (al_equal(tail(ps), a) && al_truthy(xaAirRtSProve(fs, b, head(ps), (0n - w)))) ||
        (al_equal(head(ps), b) && al_truthy(xaAirRtSProve(fs, a, tail(ps), (0n - w)))) ||
        (al_equal(tail(ps), b) && al_truthy(xaAirRtSProve(fs, a, head(ps), (0n - w))))))) {
      return true;
    } else {
      return xaAirRtSSumInbScan(tail(atoms), a, b, n, w, fs);
    }
  }
}

/** Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil. */
export function xaAirRtSLinSumAtom(x: unknown, env: unknown): unknown {
  if ((al_truthy(xaAirRtSFormP(x, 3n)) &&
    al_eq(head(x), sym("+")) &&
    symbolp(nth(1n, x)) &&
    symbolp(nth(2n, x)))) {
    const a = symbolToString(nth(1n, x));
    const b = symbolToString(nth(2n, x));
    const ea = xaSbGet(a, env);
    const eb = xaSbGet(b, env);
    if (((!(ea === null)) &&
      al_eq(tail(ea), sym("i64")) &&
      (!(eb === null)) &&
      al_eq(tail(eb), sym("i64")) &&
      al_truthy(xaAirRtSNoBarP(a)) &&
      al_truthy(xaAirRtSNoBarP(b)) &&
      al_truthy(xaAirRtSRelP(a, env)) &&
      al_truthy(xaAirRtSRelP(b, env)))) {
      return cons(xaAirRtSSumAtom(a, b), 0n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom). */
// local
function xaAirRtSPostCmpOne(l: unknown, fs: unknown): unknown {
  if ((l === null)) {
    return fs;
  } else {
    const a = head(l);
    const ps = xaAirRtSSumParts(a);
    if ((!(ps === null))) {
      return xaAirRtSPropSumLb([a], tail(ps), xaAirRtSPropSumLb([a], head(ps), fs));
    } else if ((!(al_equal(a, xaAirRtSZero())))) {
      const sas = xaAirRtSSumAtomsFor(xaAirRtSAtoms(fs, null), a, null);
      if ((sas === null)) {
        return fs;
      } else {
        return xaAirRtSPropSumLb(sas, a, fs);
      }
    } else {
      return fs;
    }
  }
}

/** Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`. */
export function xaAirRtSPostCmpSums(la: unknown, lb: unknown, fs: unknown): unknown {
  return xaAirRtSPostCmpOne(lb, xaAirRtSPostCmpOne(la, fs));
}

/** Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted. */
export function xaAirRtSElimSums(fs: unknown, x: unknown): unknown {
  const sas = xaAirRtSSumAtomsFor(xaAirRtSAtoms(fs, null), x, null);
  if ((sas === null)) {
    return fs;
  } else {
    return xaAirRtSElimOnes(fs, sas);
  }
}

/** True when synthetic sum atom `a` mentions local name `x` as either addend. */
export function xaAirRtSSumHasP(a: unknown, x: unknown): unknown {
  const ps = xaAirRtSSumParts(a);
  return (al_bool((!(ps === null))) && (al_equal(head(ps), x) || al_equal(tail(ps), x)));
}

/** True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil. */
// local
function xaAirRtSMatchSymAdd(e: unknown, nm: unknown): unknown {
  if ((al_truthy(xaAirRtSFormP(e, 3n)) && al_eq(head(e), sym("+")))) {
    if ((symbolp(nth(1n, e)) &&
      al_equal(al_str(nth(1n, e)), nm) &&
      numberp(nth(2n, e)) &&
      (!(f64p(nth(2n, e)))) &&
      al_truthy(xaAirRtSSmallP(nth(2n, e))))) {
      return nth(2n, e);
    } else if ((symbolp(nth(2n, e)) &&
      al_equal(al_str(nth(2n, e)), nm) &&
      numberp(nth(1n, e)) &&
      (!(f64p(nth(1n, e)))) &&
      al_truthy(xaAirRtSSmallP(nth(1n, e))))) {
      return nth(1n, e);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`. */
// local
function xaAirRtSSum3BindsAny(bs: unknown, a: unknown, b: unknown, c: unknown, sn: unknown, bnd: unknown): unknown {
  if ((bs === null)) {
    return null;
  } else if ((pairp(head(bs)) &&
    symbolp(head(head(bs))) &&
    al_truthy((() => {
      const nm = al_str(head(head(bs)));
      return (
        al_equal(nm, a) ||
        (
          al_equal(nm, b) ||
          (al_equal(nm, c) || (al_equal(nm, bnd) || (al_bool((!(sn === null))) && al_equal(nm, sn))))
        )
      );
    })()))) {
    return true;
  } else {
    return xaAirRtSSum3BindsAny(tail(bs), a, b, c, sn, bnd);
  }
}

/** True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil. */
// local
function xaAirRtSSum3LtBound(condE: unknown, c: unknown): unknown {
  if ((al_truthy(xaAirRtSFormP(condE, 3n)) &&
    al_eq(head(condE), sym("<")) &&
    symbolp(nth(1n, condE)) &&
    al_equal(al_str(nth(1n, condE)), c) &&
    symbolp(nth(2n, condE)))) {
    return al_str(nth(2n, condE));
  } else if ((pairp(condE) && al_eq(head(condE), sym("and")) && pairp(tail(condE)))) {
    return xaAirRtSSum3LtBound(nth(1n, condE), c);
  } else {
    return null;
  }
}

/** Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil. */
// local
function xaAirRtSSum3LtPair(condE: unknown): unknown {
  if ((al_truthy(xaAirRtSFormP(condE, 3n)) &&
    al_eq(head(condE), sym("<")) &&
    symbolp(nth(1n, condE)) &&
    symbolp(nth(2n, condE)))) {
    return cons(al_str(nth(1n, condE)), al_str(nth(2n, condE)));
  } else if ((pairp(condE) && al_eq(head(condE), sym("and")) && pairp(tail(condE)))) {
    return xaAirRtSSum3LtPair(nth(1n, condE));
  } else {
    return null;
  }
}

/** True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`). */
// local
function xaAirRtSSum3InnerOk(xs: unknown, c: unknown): unknown {
  return (
    pairp(xs)
      ? (
        (tail(xs) === null)
          ? (
            al_truthy(xaAirRtSFormP(head(xs), 3n))
              ? (
                al_eq(head(head(xs)), sym("set!")) &&
                (
                  symbolp(nth(1n, head(xs))) &&
                  (
                    al_equal(al_str(nth(1n, head(xs))), c) &&
                    al_equal(xaAirRtSMatchSymAdd(nth(2n, head(xs)), c), 1n)
                  )
                )
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`. */
// local
function xaAirRtSSum3Stmts(xs: unknown, a: unknown, b: unknown, c: unknown, bnd: unknown, st: unknown): unknown {
  if (((xs === null) || al_eq(st, sym("exit")) || al_eq(st, sym("bad")))) {
    return st;
  } else {
    return xaAirRtSSum3Stmts(tail(xs), a, b, c, bnd, xaAirRtSSum3Stmt(head(xs), a, b, c, bnd, st));
  }
}

/** Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`). */
// local
function xaAirRtSSum3Set(v: unknown, e: unknown, a: unknown, b: unknown, c: unknown, st: unknown): unknown {
  const vn = al_str(v);
  const d = head(st);
  const sn = head(tail(st));
  const cs = tail(tail(st));
  if (al_equal(vn, c)) {
    const k = xaAirRtSMatchSymAdd(e, c);
    if ((!(al_equal(k, 1n) && (cs === 0n)))) {
      return sym("bad");
    } else if ((numberp(d) && (!(sn === null)) && al_equal(d, 0n))) {
      return cons(sym("snap"), cons(sn, 1n));
    } else if (numberp(d)) {
      return cons((d - 1n), cons(null, 1n));
    } else {
      return sym("bad");
    }
  } else if (al_equal(vn, b)) {
    if ((al_equal(e, 0n) && numberp(d))) {
      return cons(sym("b0"), cons(sn, cs));
    } else if ((numberp(d) &&
      al_truthy((() => {
        const k = xaAirRtSMatchSymAdd(e, b);
        return (al_bool((!(k === null))) && al_bool((k >= 0n)));
      })()))) {
      return cons((d + xaAirRtSMatchSymAdd(e, b)), cons(sn, cs));
    } else if ((al_eq(d, sym("snap")) &&
      (!(sn === null)) &&
      al_truthy(xaAirRtSFormP(e, 3n)) &&
      al_eq(head(e), sym("+")) &&
      symbolp(nth(1n, e)) &&
      al_equal(al_str(nth(1n, e)), b) &&
      al_truthy(xaAirRtSFormP(nth(2n, e), 3n)) &&
      al_eq(head(nth(2n, e)), sym("-")) &&
      symbolp(nth(1n, nth(2n, e))) &&
      al_equal(al_str(nth(1n, nth(2n, e))), c) &&
      symbolp(nth(2n, nth(2n, e))) &&
      al_equal(al_str(nth(2n, nth(2n, e))), sn))) {
      return cons(0n, cons(null, cs));
    } else {
      return sym("bad");
    }
  } else if (al_equal(vn, a)) {
    const k = xaAirRtSMatchSymAdd(e, c);
    if ((al_eq(d, sym("b0")) && (!(k === null)) && (k >= 0n))) {
      return cons(k, cons(null, cs));
    } else {
      return sym("bad");
    }
  } else if (((!(sn === null)) && al_equal(vn, sn))) {
    if (numberp(d)) {
      return cons(d, cons(null, cs));
    } else {
      return sym("bad");
    }
  } else {
    return st;
  }
}

/** Abstract-step `(a + b) - c` across one Typed Alien-S statement. */
// local
function xaAirRtSSum3Stmt(s: unknown, a: unknown, b: unknown, c: unknown, bnd: unknown, st: unknown): unknown {
  if ((!(pairp(s) && al_truthy(xaAirProperListP(s))))) {
    return sym("bad");
  } else {
    const op = head(s);
    const n = xaListLen(s);
    const d = head(st);
    const sn = head(tail(st));
    const cs = tail(tail(st));
    if (al_eq(op, sym("return"))) {
      return sym("exit");
    } else if (al_eq(op, sym("break"))) {
      if (al_equal(d, 0n)) {
        return sym("exit");
      } else {
        return sym("bad");
      }
    } else if (al_eq(op, sym("progn"))) {
      return xaAirRtSSum3Stmts(tail(s), a, b, c, bnd, st);
    } else if ((al_eq(op, sym("if")) && ((n === 3n) || (n === 4n)))) {
      const rt = xaAirRtSSum3Stmts([nth(2n, s)], a, b, c, bnd, st);
      const re = ((n === 4n) ? xaAirRtSSum3Stmts([nth(3n, s)], a, b, c, bnd, st) : st);
      if (al_eq(rt, sym("bad"))) {
        return sym("bad");
      } else if (al_eq(re, sym("bad"))) {
        return sym("bad");
      } else if (al_eq(rt, sym("exit"))) {
        return re;
      } else if (al_eq(re, sym("exit"))) {
        return rt;
      } else if ((pairp(rt) &&
        pairp(re) &&
        al_equal(head(rt), head(re)) &&
        al_equal(head(tail(rt)), head(tail(re))))) {
        return cons(
          head(rt),
          cons(head(tail(rt)), ((tail(tail(rt)) > tail(tail(re))) ? tail(tail(rt)) : tail(tail(re))))
        );
      } else {
        return sym("bad");
      }
    } else if (((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) &&
      (n >= 3n) &&
      al_truthy(xaAirProperListP(nth(1n, s))))) {
      const bs = nth(1n, s);
      if (al_truthy(xaAirRtSSum3BindsAny(bs, a, b, c, sn, bnd))) {
        return sym("bad");
      } else if (((xaListLen(bs) === 1n) &&
        al_truthy(xaAirRtSFormP(head(bs), 3n)) &&
        symbolp(head(head(bs))) &&
        symbolp(nth(2n, head(bs))) &&
        al_equal(al_str(nth(2n, head(bs))), c) &&
        al_equal(d, 0n))) {
        const r = xaAirRtSSum3Stmts(tail(tail(s)), a, b, c, bnd, cons(0n, cons(al_str(head(head(bs))), cs)));
        if ((pairp(r) && numberp(head(r)))) {
          return cons(head(r), cons(null, tail(tail(r))));
        } else if (al_eq(r, sym("exit"))) {
          return sym("exit");
        } else {
          return sym("bad");
        }
      } else {
        return xaAirRtSSum3Stmts(tail(tail(s)), a, b, c, bnd, st);
      }
    } else if ((al_eq(op, sym("while")) && (n >= 3n))) {
      if (((!(sn === null)) &&
        (al_equal(d, 0n) || al_eq(d, sym("snap"))) &&
        al_equal(xaAirRtSSum3LtBound(nth(1n, s), c), bnd) &&
        al_truthy(xaAirRtSSum3InnerOk(tail(tail(s)), c)))) {
        return cons(sym("snap"), cons(sn, 1n));
      } else {
        return sym("bad");
      }
    } else if ((al_eq(op, sym("set!")) && (n === 3n) && symbolp(nth(1n, s)))) {
      return xaAirRtSSum3Set(nth(1n, s), nth(2n, s), a, b, c, st);
    } else if (al_truthy(xaAirRtInListP(
      op,
      [sym("put!"), sym("put-u16!"), sym("put-u32!"), sym("put-u64!"), sym("field-put!")]
    ))) {
      return st;
    } else {
      return sym("bad");
    }
  }
}

/** Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`. */
// local
function xaAirRtSSum3CandsC(cs: unknown, a: unknown, b: unknown, fs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else {
    const c = head(cs);
    return xaAirRtSSum3CandsC(tail(cs), a, b, fs, (
      ((!(al_equal(c, a))) &&
        (!(al_equal(c, b))) &&
        al_truthy(xaAirRtSProve(fs, a, c, 0n)) &&
        al_truthy(xaAirRtSProve(fs, c, a, 0n)))
        ? cons([a, b, c], acc)
        : acc
    ));
  }
}

/** Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`. */
// local
function xaAirRtSSum3CandsB(bs: unknown, a: unknown, assigned: unknown, fs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return acc;
  } else {
    const b = head(bs);
    const z = xaAirRtSZero();
    return xaAirRtSSum3CandsB(tail(bs), a, assigned, fs, (
      ((!(al_equal(b, a))) &&
        al_truthy(xaAirRtSProve(fs, z, b, 0n)) &&
        al_truthy(xaAirRtSProve(fs, b, z, 0n)))
        ? xaAirRtSSum3CandsC(assigned, a, b, fs, acc)
        : acc
    ));
  }
}

/** Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification. */
// local
function xaAirRtSSum3Cands(as: unknown, assigned: unknown, fs: unknown, acc: unknown): unknown {
  if ((as === null)) {
    return acc;
  } else {
    const a = head(as);
    const z = xaAirRtSZero();
    return xaAirRtSSum3Cands(tail(as), assigned, fs, (
      al_truthy(xaAirRtSProve(fs, z, a, 0n))
        ? xaAirRtSSum3CandsB(assigned, a, assigned, fs, acc)
        : acc
    ));
  }
}

/** Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`. */
// local
function xaAirRtSSum3Check(triples: unknown, condE: unknown, body: unknown, assigned: unknown, entryFs: unknown, outFs: unknown): unknown {
  if ((triples === null)) {
    return outFs;
  } else {
    const t0 = head(triples);
    const a = nth(0n, t0);
    const b = nth(1n, t0);
    const c = nth(2n, t0);
    const z = xaAirRtSZero();
    const bnd = xaAirRtSSum3LtBound(condE, c);
    const ok = (
      (!(bnd === null))
        ? (
          al_truthy(xaAirRtSNoBarP(a))
            ? (
              al_truthy(xaAirRtSNoBarP(b))
                ? (
                  (!(al_truthy(xaAirRtInListP(bnd, assigned))))
                    ? (
                      al_truthy(xaAirRtSProve(entryFs, c, bnd, 0n))
                        ? (
                          al_truthy(xaAirRtSProve(outFs, z, a, 0n))
                            ? (
                              al_truthy(xaAirRtSProve(outFs, z, c, 0n))
                                ? (() => {
                                  const r = xaAirRtSSum3Stmts(body, a, b, c, bnd, cons(0n, cons(null, 0n)));
                                  return (al_eq(r, sym("exit")) || (pairp(r) && al_equal(head(r), 0n)));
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
        )
        : null
    );
    const nfs = (
      al_truthy(ok)
        ? (() => {
          const sa = xaAirRtSSumAtom(a, b);
          const f1 = xaAirRtSFactAdd(outFs, z, b, 0n);
          const f2 = xaAirRtSFactAdd(f1, c, bnd, 0n);
          const f3 = xaAirRtSFactAdd(f2, sa, c, 0n);
          return xaAirRtSFactAdd(f3, c, sa, 0n);
        })()
        : outFs
    );
    return xaAirRtSSum3Check(tail(triples), condE, body, assigned, entryFs, nfs);
  }
}

/** Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`. */
export function xaAirRtSSum3AfterWhile(condE: unknown, body: unknown, assigned: unknown, entryFs: unknown, outFs: unknown): unknown {
  if ((xaListLen(assigned) < 3n)) {
    return outFs;
  } else {
    const ts = xaAirRtSSum3Cands(assigned, assigned, entryFs, null);
    if ((ts === null)) {
      return outFs;
    } else {
      return xaAirRtSSum3Check(ts, condE, body, assigned, entryFs, outFs);
    }
  }
}

/** True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`). */
// local
function xaAirRtSZtwMatch(g: unknown, entryFs: unknown): unknown {
  const z = xaAirRtSZero();
  if ((al_truthy(xaAirRtSFormP(g, 3n)) &&
    al_eq(head(g), sym("=")) &&
    symbolp(nth(1n, g)) &&
    numberp(nth(2n, g)) &&
    (!(f64p(nth(2n, g)))) &&
    al_truthy(xaAirRtSSmallP(nth(2n, g))))) {
    const v = al_str(nth(1n, g));
    const k = nth(2n, g);
    return (al_truthy(xaAirRtSProve(entryFs, v, z, k)) ? xaAirRtSProve(entryFs, z, v, (0n - k)) : null);
  } else if ((pairp(g) && al_eq(head(g), sym("or")))) {
    return xaAirRtSZtwAny(tail(g), entryFs);
  } else {
    return null;
  }
}

/** Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`. */
// local
function xaAirRtSZtwAny(xs: unknown, entryFs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaAirRtSZtwMatch(head(xs), entryFs))) {
    return true;
  } else {
    return xaAirRtSZtwAny(tail(xs), entryFs);
  }
}

/** True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`. */
// local
function xaAirRtSAtomInvP(a: unknown, assigned: unknown): unknown {
  if (al_truthy(xaAirRtInListP(a, assigned))) {
    return null;
  } else {
    const ps = xaAirRtSSumParts(a);
    if ((ps === null)) {
      return true;
    } else {
      return (
        al_bool((!(al_truthy(xaAirRtInListP(head(ps), assigned))))) &&
        al_bool((!(al_truthy(xaAirRtInListP(tail(ps), assigned)))))
      );
    }
  }
}

/** Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry. */
// local
function xaAirRtSZtwAddInv(atoms: unknown, c: unknown, bnd: unknown, assigned: unknown, entryFs: unknown, fs: unknown): unknown {
  if ((atoms === null)) {
    return fs;
  } else {
    const a = head(atoms);
    const ok = (
      (!(al_equal(a, c)))
        ? (
          (!(al_equal(a, bnd)))
            ? (
              al_truthy(xaAirRtSAtomInvP(a, assigned))
                ? (al_truthy(xaAirRtSProve(entryFs, a, c, 0n)) ? xaAirRtSProve(entryFs, c, a, 0n) : null)
                : null
            )
            : null
        )
        : null
    );
    return xaAirRtSZtwAddInv(tail(atoms), c, bnd, assigned, entryFs, (al_truthy(ok) ? xaAirRtSFactAdd(fs, a, bnd, -1n) : fs));
  }
}

/** Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true. */
// local
function xaAirRtSSumRevive(atoms: unknown, fs: unknown): unknown {
  if ((atoms === null)) {
    return fs;
  } else {
    const a = head(atoms);
    const ps = xaAirRtSSumParts(a);
    return xaAirRtSSumRevive(tail(atoms), ((ps === null) ? fs : xaAirRtSPropSumLb([a], tail(ps), xaAirRtSPropSumLb([a], head(ps), fs))));
  }
}

/**
 * Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
 * that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
 */
export function xaAirRtSWhileNonzeroTrip(wh: unknown, ifSt: unknown, entryFs: unknown, fs2: unknown): unknown {
  if ((!(pairp(wh) &&
    al_eq(head(wh), sym("while")) &&
    pairp(tail(wh)) &&
    al_truthy(xaAirRtSFormP(ifSt, 3n)) &&
    al_eq(head(ifSt), sym("if")) &&
    pairp(nth(2n, ifSt)) &&
    al_eq(head(nth(2n, ifSt)), sym("return")) &&
    al_truthy(xaAirRtSZtwMatch(nth(1n, ifSt), entryFs))))) {
    return fs2;
  } else {
    const lp = xaAirRtSSum3LtPair(nth(1n, wh));
    if ((lp === null)) {
      return fs2;
    } else {
      const c = head(lp);
      const bnd = tail(lp);
      const z = xaAirRtSZero();
      if ((!(al_truthy(xaAirRtSProve(entryFs, z, c, 0n))))) {
        return fs2;
      } else {
        const assigned = xaAirRtSAssigned(tail(tail(wh)), null);
        if (al_truthy(xaAirRtInListP(bnd, assigned))) {
          return fs2;
        } else {
          const f1 = xaAirRtSFactAdd(fs2, z, bnd, -1n);
          const f2 = xaAirRtSZtwAddInv(xaAirRtSAtoms(entryFs, null), c, bnd, assigned, entryFs, f1);
          const f3 = xaAirRtSSumRevive(xaAirRtSAtoms(f2, null), f2);
          const efs1 = xaAirRtSFactAdd(entryFs, c, bnd, -1n);
          return xaAirRtSSum3AfterWhile(nth(1n, wh), tail(tail(wh)), assigned, efs1, f3);
        }
      }
    }
  }
}

/** True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup). */
// local
function xaAirDtUnsafeInstsP(is: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const op = al_str(xaAirInstOp(al_vec_ref(is, i)));
    if ((al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "h.case"))) {
      return true;
    } else {
      return xaAirDtUnsafeInstsP(is, al_wrap((i + 1n)), n);
    }
  }
}

/** True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup). */
export function xaAirDtUnsafeP(blks: unknown, bi: bigint, nb: bigint): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const b = al_vec_ref(blks, bi);
    const is = xaAirBlkInsts(b);
    if ((al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")) ||
      (vecp(is) && al_truthy(xaAirDtUnsafeInstsP(is, 0n, al_len(is)))))) {
      return true;
    } else {
      return xaAirDtUnsafeP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap). */
// local
function xaAirDtBlkKey(b: unknown): unknown {
  const ps = xaAirBlkParams(b);
  const is = xaAirBlkInsts(b);
  const ni = (vecp(is) ? al_len(is) : 0n);
  const tm = xaAirBlkTerm(b);
  if ((tm === null)) {
    return null;
  } else {
    const top = al_str(xaAirTermOp(tm));
    const ta = xaAirTermArgs(tm);
    if ((ps === null)) {
      if (((ni === 0n) && al_equal(top, "unreachable"))) {
        return "unr";
      } else if (((ni === 0n) &&
        al_equal(top, "trap") &&
        (xaListLen(ta) === 1n) &&
        al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")))) {
        return ("t0:" + al_str(xaAirVOpArg1(head(ta))));
      } else if (((ni === 0n) &&
        al_equal(top, "trap") &&
        (xaListLen(ta) === 2n) &&
        al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
        al_equal(al_str(xaAirVOpArg1(head(ta))), "user") &&
        al_eq(xaAirVOpTag(nth(1n, ta)), sym("imm-data")))) {
        return ("u1:" + al_str(xaAirVOpArg1(nth(1n, ta))));
      } else if (((ni === 1n) &&
        al_equal(top, "trap") &&
        (xaListLen(ta) === 2n) &&
        al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
        al_equal(al_str(xaAirVOpArg1(head(ta))), "user") &&
        al_eq(xaAirVOpTag(nth(1n, ta)), sym("var")))) {
        const i0 = al_vec_ref(is, 0n);
        const ds = xaAirInstDsts(i0);
        const ia = xaAirInstArgs(i0);
        if ((al_equal(al_str(xaAirInstOp(i0)), "h.const") &&
          pairp(ds) &&
          (tail(ds) === null) &&
          al_equal(nth(0n, head(ds)), xaAirVOpArg1(nth(1n, ta))) &&
          (xaListLen(ia) === 1n) &&
          al_eq(xaAirVOpTag(head(ia)), sym("imm-data")))) {
          return ("u1:" + al_str(xaAirVOpArg1(head(ia))));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((pairp(ps) &&
      (tail(ps) === null) &&
      al_equal(al_str(nth(1n, head(ps))), "val") &&
      (xaAirVParamFacts(head(ps)) === null) &&
      (ni === 0n) &&
      al_equal(top, "trap") &&
      (xaListLen(ta) === 2n) &&
      al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(ta))), "i64") &&
      al_eq(xaAirVOpTag(nth(1n, ta)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(1n, ta)), nth(0n, head(ps))))) {
      return "i64p";
    } else {
      return null;
    }
  }
}

/** Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical. */
// local
function xaAirDtScan(blks: unknown, bi: bigint, seen: unknown, redir: unknown): unknown {
  if ((bi <= 0n)) {
    return redir;
  } else {
    const b = al_vec_ref(blks, bi);
    const k = xaAirDtBlkKey(b);
    if ((k === null)) {
      return xaAirDtScan(blks, al_wrap((bi - 1n)), seen, redir);
    } else {
      const bn = xaAirBlkName(b);
      const c = (seen.get(k) ?? null);
      if ((c === null)) {
        return xaAirDtScan(blks, al_wrap((bi - 1n)), mapPut(seen, k, bn), redir);
      } else {
        return xaAirDtScan(blks, al_wrap((bi - 1n)), seen, mapPut(redir, bn, c));
      }
    }
  }
}

/** Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`. */
// local
function xaAirDtRwOps(ops: unknown, redir: unknown, acc: unknown, chg: unknown): unknown {
  if ((ops === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const o = head(ops);
    const tg = (pairp(o) ? head(o) : null);
    if (al_eq(tg, sym("blk-ref"))) {
      const nt = (redir.get(nth(1n, o)) ?? null);
      if ((nt === null)) {
        return xaAirDtRwOps(tail(ops), redir, cons(o, acc), chg);
      } else {
        return xaAirDtRwOps(tail(ops), redir, cons([sym("blk-ref"), nt, nth(2n, o)], acc), true);
      }
    } else if (al_eq(tg, sym("sw-arm"))) {
      const br = nth(2n, o);
      const nt = (redir.get(nth(1n, br)) ?? null);
      if ((nt === null)) {
        return xaAirDtRwOps(tail(ops), redir, cons(o, acc), chg);
      } else {
        return xaAirDtRwOps(tail(ops), redir, cons([sym("sw-arm"), nth(1n, o), [sym("blk-ref"), nt, nth(2n, br)]], acc), true);
      }
    } else {
      return xaAirDtRwOps(tail(ops), redir, cons(o, acc), chg);
    }
  }
}

/** Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`. */
// local
function xaAirDtApply(blks: unknown, bi: bigint, nb: bigint, redir: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = al_vec_ref(blks, bi);
    const bn = xaAirBlkName(b);
    if (redir.has(bn)) {
      return xaAirDtApply(blks, al_wrap((bi + 1n)), nb, redir, acc);
    } else {
      const tm = xaAirBlkTerm(b);
      const na = ((tm === null) ? null : xaAirDtRwOps(xaAirTermArgs(tm), redir, null, null));
      const nb1 = (
        (na === null)
          ? b
          : xaAirMkBlk(
            xaAirBlkId(b),
            bn,
            xaAirBlkParams(b),
            xaAirBlkInsts(b),
            xaAirMkTerm(xaAirTermOp(tm), na, xaAirTermSrc(tm), xaAirTermAttrs(tm)),
            xaAirBlkAttrs(b)
          )
      );
      return xaAirDtApply(blks, al_wrap((bi + 1n)), nb, redir, cons(nb1, acc));
    }
  }
}

/**
 * Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
 * in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
 * Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
 */
export function xaAirOptDedupTrapsFn(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = (vecp(blks) ? al_len(blks) : 0n);
  if (((nb <= 2n) || al_truthy(xaAirDtUnsafeP(blks, 0n, nb)))) {
    return fn;
  } else {
    const redir = xaAirDtScan(blks, al_wrap((nb - 1n)), new Map(), new Map());
    if ((al_len(redir) === 0n)) {
      return fn;
    } else {
      return xaAirOptRebuildFn(fn, xaAirDtApply(blks, 0n, nb, redir, null));
    }
  }
}

/** Construct a single-dst AIR instruction with no facts/src/attrs. */
export function xaAirR8Mk(vn: unknown, ty: unknown, op: unknown, args: unknown): unknown {
  return xaAirMkInst([[vn, ty]], op, args, null, null, null);
}

/** Return the string opcode of `ins` without allocating when already a string. */
export function xaAirR8Opstr(ins: unknown): unknown {
  const o = xaAirInstOp(ins);
  if (stringp(o)) {
    return o;
  } else {
    return al_str(o);
  }
}

/** Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil. */
export function xaAirR8Load3Var(ins: unknown, noFa: unknown): unknown {
  const as = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((al_equal(xaAirR8Opstr(ins), "l.load") &&
    (xaListLen(as) === 3n) &&
    (xaAirInstAttrs(ins) === null) &&
    ((!al_truthy(noFa)) || ((xaAirInstFacts(ins) === null) && pairp(ds) && (tail(ds) === null))) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "i64") &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
    al_equal(nth(2n, as), [sym("imm-i"), 3n]))) {
    return xaAirVOpArg1(nth(1n, as));
  } else {
    return null;
  }
}

/** Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`). */
export function xaAirR8TermEdges(ops: unknown, hnm: unknown, pb: bigint, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    const tg = xaAirVOpTag(o);
    if ((al_eq(tg, sym("blk-ref")) && al_equal(al_str(xaAirVOpArg1(o)), hnm))) {
      const ea = xaAirVOpArg2(o);
      return xaAirR8TermEdges(tail(ops), hnm, pb, cons(((pb >= 0n) ? cons(pb, ea) : ea), acc));
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaAirR8TermEdges(cons(nth(2n, o), tail(ops)), hnm, pb, acc);
    } else {
      return xaAirR8TermEdges(tail(ops), hnm, pb, acc);
    }
  }
}

/** Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`. */
export function xaAirR8RenBlk(blk: unknown, iv1: unknown, vren: unknown, bsetN: unknown, sfx: unknown, nat: unknown): unknown {
  const nis = xaAirR2uRenInsts(iv1, 0n, al_len(iv1), vren, bsetN, "", "", sfx, null);
  const nps = xaAirR2uRenDsts(xaAirBlkParams(blk), vren, null);
  const tm = xaAirBlkTerm(blk);
  const ntm = (
    (tm === null)
      ? null
      : xaAirMkTerm(
        xaAirTermOp(tm),
        xaAirR2uRenOps(xaAirTermArgs(tm), vren, bsetN, "", "", sfx, null),
        xaAirTermSrc(tm),
        xaAirTermAttrs(tm)
      )
  );
  return xaAirMkBlk(-1n, (al_str(xaAirBlkName(blk)) + sfx), nps, nis, ntm, nat);
}

/** Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`. */
export function xaAirR8EmitZand(cvar: unknown, accOk: unknown, id: bigint, vt: unknown, accIs: unknown): unknown {
  const fz = xaAirOptFreshVar("_cd_z", id, vt);
  const zn = head(fz);
  const fa = xaAirOptFreshVar("_cd_a", tail(fz), vt);
  const an = head(fa);
  return [
    an,
    tail(fa),
    cons(
      xaAirR8Mk(an, "i64", "l.and", [[sym("var"), accOk], [sym("var"), zn]]),
      cons(xaAirR8Mk(zn, "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), cvar]]), accIs)
    )
  ];
}

/** Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`. */
export function xaAirR8FreshN(n: bigint, pfx: unknown, id: bigint, vt: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return cons(reverse(acc), id);
  } else {
    const f = xaAirOptFreshVar(pfx, id, vt);
    return xaAirR8FreshN(al_wrap((n - 1n)), pfx, tail(f), vt, cons(head(f), acc));
  }
}

/** Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil. */
export function xaAirR8LoopCtx(fn: unknown, blocks: readonly unknown[], nb: bigint, needPc: unknown): unknown {
  const bi = xaAirFnBlkidx(fn);
  const vt = xaAirFnValtbl(fn);
  const pri = xaAirOptBlksPri(blocks, bi);
  const predsM = nth(0n, pri);
  const rpo = nth(1n, pri);
  const idom = nth(2n, pri);
  if (((!(xaListLen(rpo) === nb)) || al_truthy(xaAirOptRpoHasHcaseP(rpo, blocks)))) {
    return null;
  } else {
    const hm = xaAirOptLicmBackedges(rpo, blocks, bi, idom, new Map());
    const hdrs = xaAirOptLicmHeaders(rpo, hm, null);
    if ((hdrs === null)) {
      return null;
    } else {
      return [
        bi,
        vt,
        predsM,
        idom,
        hm,
        hdrs,
        xaAirOptBuildRpoNum(rpo, 0n, new Map()),
        xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map()),
        nth(0n, xaAirR1ScanBlks(blocks, 0n, nb, new Map(), new Map(), new Map(), new Map())),
        blocks,
        nb,
        (al_truthy(needPc) ? xaAirOptLDpPredCounts(blocks, 0n, nb, bi, new Map()) : null)
      ];
    }
  }
}

/** Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil. */
export function xaAirR8HdrDset(h: bigint, cx: readonly unknown[], flag: unknown, maxD: bigint): unknown {
  const blocks = al_vec_ref(cx, 9n);
  const hat = xaAirBlkAttrs(al_vec_ref(blocks, h));
  if (((h <= 0n) || al_truthy(xaAirVHasAttrP(hat, "cold")) || al_truthy(xaAirVHasAttrP(hat, flag)))) {
    return null;
  } else {
    const predsM = al_vec_ref(cx, 2n);
    const body = xaAirOptLicmBodyWl(
      ((al_vec_ref(cx, 4n)).get(h) ?? null),
      mapPut(new Map(), h, true),
      predsM,
      al_vec_ref(cx, 6n)
    );
    const pre = xaAirR8usFindPre((predsM.get(h) ?? null), body, -1n);
    const ptm = ((pre >= 0n) ? xaAirBlkTerm(al_vec_ref(blocks, pre)) : null);
    if (((ptm === null) || (!(xaAirTermAttrs(ptm) === null)))) {
      return null;
    } else {
      const dsr = xaAirR3wgDomSet(
        blocks,
        0n,
        al_vec_ref(cx, 10n),
        h,
        al_vec_ref(cx, 3n),
        al_vec_ref(cx, 7n),
        new Map(),
        0n
      );
      if (((!(dsr === null)) && (tail(dsr) <= maxD))) {
        return [body, pre, ptm, head(dsr)];
      } else {
        return null;
      }
    }
  }
}

/** Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`. */
export function xaAirKdSecBacks(rpo: unknown, blocks: readonly unknown[], rn: unknown, hr: bigint, hnm: unknown, liveM: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    const pb = head(rpo);
    const pr = xaAirOptRnGet(rn, pb);
    if (((!liveM.has(pb)) || (pr === null) || (pr < hr))) {
      return xaAirKdSecBacks(tail(rpo), blocks, rn, hr, hnm, liveM, acc);
    } else {
      const tm = xaAirBlkTerm(al_vec_ref(blocks, pb));
      return xaAirKdSecBacks(tail(rpo), blocks, rn, hr, hnm, liveM, ((tm === null) ? acc : xaAirR8TermEdges(xaAirTermArgs(tm), hnm, pb, acc)));
    }
  }
}

/** True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all). */
// local
function xaAirKdSecDomOkP(h: bigint, backs: unknown, idom: unknown): unknown {
  if (((backs === null) || (h === 0n))) {
    return true;
  } else if ((!(al_truthy(xaAirVDomP(h, head(head(backs)), idom))))) {
    return null;
  } else {
    return xaAirKdSecDomOkP(h, tail(backs), idom);
  }
}

/** Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil. */
// local
function xaAirKdSecStep(backs: unknown, idx: bigint, pn: unknown, mulM: unknown, dmin: unknown, dmax: unknown): unknown {
  if ((backs === null)) {
    if ((dmin === null)) {
      return null;
    } else {
      return cons(dmin, dmax);
    }
  } else {
    const ea = tail(head(backs));
    if ((idx >= xaListLen(ea))) {
      return null;
    } else {
      const p = xaAirOptKdAffOf(nth(idx, ea), mulM);
      if (((p === null) || (!(al_equal(head(p), pn))) || (tail(p) < 0n) || (tail(p) > 1048576n))) {
        return null;
      } else {
        const d = tail(p);
        return xaAirKdSecStep(tail(backs), idx, pn, mulM, (((dmin === null) || (d < dmin)) ? d : dmin), (((dmax === null) || (d > dmax)) ? d : dmax));
      }
    }
  }
}

/** Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`. */
// local
function xaAirKdSecTrips(params: unknown, idx: bigint, fwdJ: unknown, seenJ: unknown, backs: unknown, mulM: unknown, best: unknown): unknown {
  if (((params === null) || (fwdJ === null) || (seenJ === null))) {
    return best;
  } else {
    const pn = xaAirVParamName(head(params));
    const fj = head(fwdJ);
    const sj = head(seenJ);
    const st = (
      (pairp(fj) &&
        (head(fj) === tail(fj)) &&
        pairp(sj) &&
        (head(sj) === head(fj)) &&
        (tail(sj) >= head(fj)))
        ? xaAirKdSecStep(backs, idx, pn, mulM, null, null)
        : null
    );
    const m = (
      (pairp(st) &&
        (head(st) > 0n) &&
        (head(st) === tail(st)) &&
        ((tail(sj) + head(st)) <= xaAirOptKdMax64()))
        ? (() => {
          const t0 = al_div((tail(sj) - head(fj)), head(st));
          if (((t0 >= 0n) && (t0 <= 100000000n))) {
            return t0;
          } else {
            return null;
          }
        })()
        : null
    );
    return xaAirKdSecTrips(tail(params), al_wrap((idx + 1n)), tail(fwdJ), tail(seenJ), backs, mulM, (((!(m === null)) && ((best === null) || (m < best))) ? m : best));
  }
}

/** Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`. */
// local
function xaAirKdSecFill(h: bigint, params: unknown, idx: bigint, fwdJ: unknown, seenJ: unknown, backs: unknown, mulM: unknown, m: unknown, secM: unknown): unknown {
  if (((params === null) || (fwdJ === null))) {
    return secM;
  } else {
    const pn = xaAirVParamName(head(params));
    const fj = head(fwdJ);
    const sj = (pairp(seenJ) ? head(seenJ) : null);
    const st = (pairp(fj) ? xaAirKdSecStep(backs, idx, pn, mulM, null, null) : null);
    const nr = (
      (pairp(st) && (tail(st) > 0n))
        ? (() => {
          const lo = head(fj);
          const hi = (tail(fj) + (m * tail(st)));
          if (((lo >= (xaAirOptKdMin64() + 67108864n)) && (hi <= (xaAirOptKdMax64() - 67108864n)))) {
            return xaAirOptKdMk(lo, hi);
          } else {
            return null;
          }
        })()
        : null
    );
    const tighter = (
      al_bool((!(nr === null))) &&
      (al_bool((sj === null)) || (al_bool((tail(sj) > tail(nr))) || al_bool((head(sj) < head(nr)))))
    );
    return xaAirKdSecFill(h, tail(params), al_wrap((idx + 1n)), tail(fwdJ), (pairp(seenJ) ? tail(seenJ) : null), backs, mulM, m, (al_truthy(tighter) ? mapPut(secM, (al_str(h) + ("#" + al_str(idx))), nr) : secM));
  }
}

/** Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`. */
// local
function xaAirKdSecHdrs(hdrs: unknown, rpo: unknown, blocks: unknown, blkidx: unknown, rn: unknown, specM: unknown, entrySeed: unknown, liveM: unknown, seenM: unknown, pendM: unknown, mulM: unknown, idom: unknown, acc: unknown): unknown {
  if ((hdrs === null)) {
    return acc;
  } else {
    const h = head(hdrs);
    const blk = al_vec_ref(blocks, h);
    const params = xaAirBlkParams(blk);
    const seenJ = (seenM.get(h) ?? null);
    const f0 = (pendM.get(h) ?? null);
    const fedges = (((h === 0n) && (!(entrySeed === null))) ? cons(entrySeed, f0) : f0);
    const ok0 = (
      pairp(params) &&
      (
        pairp(seenJ) &&
        (
          pairp(fedges) &&
          (
            al_bool((!al_truthy(xaAirOptKbAnyTopP(fedges)))) &&
            (
              al_bool((!specM.has(h))) &&
              al_bool((!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))))
            )
          )
        )
      )
    );
    const hr = (al_truthy(ok0) ? xaAirOptRnGet(rn, h) : null);
    const backs = (
      (hr === null)
        ? null
        : xaAirKdSecBacks(rpo, blocks, rn, hr, al_str(xaAirBlkName(blk)), liveM, null)
    );
    const idom1 = (
      (pairp(backs) && (h > 0n) && (idom === null))
        ? nth(2n, xaAirOptBlksPri(blocks, blkidx))
        : idom
    );
    if (((backs === null) || (!(al_truthy(xaAirKdSecDomOkP(h, backs, idom1)))))) {
      return xaAirKdSecHdrs(tail(hdrs), rpo, blocks, blkidx, rn, specM, entrySeed, liveM, seenM, pendM, mulM, idom1, acc);
    } else {
      const fwdJ = xaAirOptKdJoinEdges(params, fedges, null);
      const m = xaAirKdSecTrips(params, 0n, fwdJ, seenJ, backs, mulM, null);
      return xaAirKdSecHdrs(tail(hdrs), rpo, blocks, blkidx, rn, specM, entrySeed, liveM, seenM, pendM, mulM, idom1, ((m === null) ? acc : xaAirKdSecFill(h, params, 0n, fwdJ, seenJ, backs, mulM, m, acc)));
    }
  }
}

/** Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds. */
export function xaAirOptKdSecBounds(rpo: unknown, blocks: unknown, blkidx: unknown, rn: unknown, backM: unknown, specM: unknown, idom: unknown, entrySeed: unknown, wr1: unknown): unknown {
  return xaAirKdSecHdrs(mapKeys(backM), rpo, blocks, blkidx, rn, specM, entrySeed, nth(3n, wr1), nth(4n, wr1), nth(6n, wr1), nth(8n, wr1), idom, new Map());
}

/** True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`. */
export function xaAirKdHasSelfTcP(blks: readonly unknown[], b: bigint, nb: bigint, nm: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blks, b));
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const tas = ((tm === null) ? null : xaAirTermArgs(tm));
    if (((al_equal(top, "tailcall") || al_equal(top, "tailcall.u")) &&
      pairp(tas) &&
      al_eq(xaAirVOpTag(head(tas)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(tas))), nm))) {
      return true;
    } else {
      return xaAirKdHasSelfTcP(blks, al_wrap((b + 1n)), nb, nm);
    }
  }
}

/** Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil. */
export function xaAirKdParamRngFact(ty: unknown, fs: unknown): unknown {
  if ((fs === null)) {
    return null;
  } else if ((pairp(head(fs)) &&
    al_equal(al_str(head(head(fs))), "range") &&
    pairp(tail(head(fs))) &&
    pairp(tail(tail(head(fs)))))) {
    const lo = nth(1n, head(fs));
    const hi = nth(2n, head(fs));
    if (((!numberp(lo)) || f64p(lo) || (!numberp(hi)) || f64p(hi) || (lo > hi))) {
      return null;
    } else if ((al_equal(ty, "val") &&
      al_truthy(xaAirVHasFactP(fs, "fix")) &&
      (lo >= -1152921504606846976n) &&
      (hi <= 1152921504606846975n))) {
      return xaAirOptKdMk((lo * 8n), (hi * 8n));
    } else if (al_equal(ty, "i64")) {
      return xaAirOptKdMk(lo, hi);
    } else {
      return null;
    }
  } else {
    return xaAirKdParamRngFact(ty, tail(fs));
  }
}

/** Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`. */
// local
function xaAirKdMergeB0Ps(ps: unknown, tup: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const r0 = xaAirKdParamRngFact(al_str(xaAirVParamType(p)), xaAirVParamFacts(p));
    const t0 = (pairp(tup) ? head(tup) : null);
    const m = ((r0 === null) ? t0 : ((t0 === null) ? r0 : xaAirOptKdMeet(r0, t0)));
    return xaAirKdMergeB0Ps(tail(ps), (pairp(tup) ? tail(tup) : null), cons(m, acc));
  }
}

/** Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts. */
export function xaAirKdMergeB0Seed(fn: unknown, tup: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  if ((al_len(blks) === 0n)) {
    return tup;
  } else {
    const ps = xaAirBlkParams(al_vec_ref(blks, 0n));
    if ((ps === null)) {
      return null;
    } else {
      return xaAirKdMergeB0Ps(ps, ((pairp(tup) && (xaListLen(tup) === xaListLen(ps))) ? tup : null), null);
    }
  }
}

/** Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil. */
// local
function xaAirKdModStepDef(vn: unknown, defM: unknown): unknown {
  const ins = (defM.get(vn) ?? null);
  if ((ins === null)) {
    return null;
  } else {
    const op = xaAirR8Opstr(ins);
    const as = xaAirInstArgs(ins);
    if (((al_equal(op, "l.add") || al_equal(op, "l.sub")) && pairp(as) && pairp(tail(as)))) {
      const a0 = nth(0n, as);
      const a1 = nth(1n, as);
      if ((al_eq(xaAirVOpTag(a0), sym("var")) && al_eq(xaAirVOpTag(a1), sym("imm-i")))) {
        return cons(xaAirVOpArg1(a0), xaAirVOpArg1(a1));
      } else if ((al_equal(op, "l.add") &&
        al_eq(xaAirVOpTag(a1), sym("var")) &&
        al_eq(xaAirVOpTag(a0), sym("imm-i")))) {
        return cons(xaAirVOpArg1(a1), xaAirVOpArg1(a0));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`. */
// local
function xaAirKdParamMod8Edges(edges: unknown, idx: bigint, pn: unknown, defM: unknown, valtbl: unknown, isBack: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else if ((idx >= xaListLen(head(edges)))) {
    return null;
  } else {
    const a = nth(idx, head(edges));
    const tg = xaAirVOpTag(a);
    const ok = (
      al_truthy(isBack)
        ? (
          al_eq(tg, sym("var"))
            ? (() => {
              const sd = xaAirKdModStepDef(xaAirVOpArg1(a), defM);
              return (
                pairp(sd) &&
                (
                  al_equal(head(sd), pn) &&
                  (numberp(tail(sd)) && (al_bool((!f64p(tail(sd)))) && al_bool((al_mod(tail(sd), 8n) === 0n))))
                )
              );
            })()
            : null
        )
        : (
          (al_eq(tg, sym("imm-i")) &&
            numberp(xaAirVOpArg1(a)) &&
            (!f64p(xaAirVOpArg1(a))) &&
            (al_mod(xaAirVOpArg1(a), 8n) === 0n))
            ? true
            : (
              al_eq(tg, sym("var"))
                ? xaAirOptTagsHasP(xaAirVValFacts(xaAirVOpArg1(a), valtbl), "fix")
                : null
            )
        )
    );
    if (al_truthy(ok)) {
      return xaAirKdParamMod8Edges(tail(edges), idx, pn, defM, valtbl, isBack);
    } else {
      return null;
    }
  }
}

/** Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`. */
// local
function xaAirKdMod8Collect(rpo: unknown, blocks: readonly unknown[], rn: unknown, hr: bigint, hnm: unknown, fwd: unknown, back: unknown): unknown {
  if ((rpo === null)) {
    return cons(fwd, back);
  } else {
    const b = head(rpo);
    const tm = xaAirBlkTerm(al_vec_ref(blocks, b));
    const br = xaAirOptRnGet(rn, b);
    if (((tm === null) || (br === null))) {
      return xaAirKdMod8Collect(tail(rpo), blocks, rn, hr, hnm, fwd, back);
    } else {
      const isB = al_bool((br >= hr));
      return xaAirKdMod8Collect(tail(rpo), blocks, rn, hr, hnm, (al_truthy(isB) ? fwd : xaAirR8TermEdges(xaAirTermArgs(tm), hnm, -1n, fwd)), (al_truthy(isB) ? xaAirR8TermEdges(xaAirTermArgs(tm), hnm, -1n, back) : back));
    }
  }
}

/** Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`. */
// local
function xaAirKdMod8Params(params: unknown, idx: bigint, fwd: unknown, back: unknown, defM: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const p = head(params);
    const pn = xaAirVParamName(p);
    const ok = (
      al_equal(al_str(xaAirVParamType(p)), "i64")
        ? (
          al_truthy(xaAirKdParamMod8Edges(fwd, idx, pn, defM, valtbl, null))
            ? xaAirKdParamMod8Edges(back, idx, pn, defM, valtbl, true)
            : null
        )
        : null
    );
    return xaAirKdMod8Params(tail(params), al_wrap((idx + 1n)), fwd, back, defM, valtbl, (al_truthy(ok) ? mapPut(acc, ("m8:" + pn), true) : acc));
  }
}

/** Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters. */
// local
function xaAirKdMod8Hdrs(hdrs: unknown, rpo: unknown, blocks: readonly unknown[], rn: unknown, defM: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((hdrs === null)) {
    return acc;
  } else {
    const h = head(hdrs);
    const blk = al_vec_ref(blocks, h);
    const ps = xaAirBlkParams(blk);
    const hr = (((h > 0n) && pairp(ps)) ? xaAirOptRnGet(rn, h) : null);
    if ((hr === null)) {
      return xaAirKdMod8Hdrs(tail(hdrs), rpo, blocks, rn, defM, valtbl, acc);
    } else {
      const fb = xaAirKdMod8Collect(rpo, blocks, rn, hr, al_str(xaAirBlkName(blk)), null, null);
      const nacc = (
        (pairp(head(fb)) && pairp(tail(fb)))
          ? xaAirKdMod8Params(ps, 0n, head(fb), tail(fb), defM, valtbl, acc)
          : acc
      );
      return xaAirKdMod8Hdrs(tail(hdrs), rpo, blocks, rn, defM, valtbl, nacc);
    }
  }
}

/** Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter. */
// local
function xaAirKdHdrsHasI64P(hdrs: unknown, ps: unknown, blocks: readonly unknown[]): boolean {
  if (pairp(ps)) {
    if (al_equal(al_str(xaAirVParamType(head(ps))), "i64")) {
      return true;
    } else {
      return xaAirKdHdrsHasI64P(hdrs, tail(ps), blocks);
    }
  } else if ((hdrs === null)) {
    return null;
  } else if ((head(hdrs) > 0n)) {
    return xaAirKdHdrsHasI64P(tail(hdrs), xaAirBlkParams(al_vec_ref(blocks, head(hdrs))), blocks);
  } else {
    return xaAirKdHdrsHasI64P(tail(hdrs), null, blocks);
  }
}

/** Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8. */
export function xaAirKdBuildMod8M(rpo: unknown, blocks: readonly unknown[], rn: unknown, backM: unknown, valtbl: unknown): unknown {
  const hdrs = ((al_len(backM) === 0n) ? null : mapKeys(backM));
  if (((hdrs === null) || (!(al_truthy(xaAirKdHdrsHasI64P(hdrs, null, blocks)))))) {
    return new Map();
  } else {
    return xaAirKdMod8Hdrs(hdrs, rpo, blocks, rn, nth(0n, xaAirR1ScanBlks(blocks, 0n, al_len(blocks), new Map(), new Map(), new Map(), new Map())), valtbl, new Map());
  }
}

/** Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`. */
// local
function xaAirKdStampPs(ps: unknown, vals: unknown, acc: unknown, chg: unknown): unknown {
  if (((ps === null) || (vals === null))) {
    return cons(reverse(xaRevPrepend(ps, acc)), chg);
  } else {
    const p = head(ps);
    const rv = head(vals);
    const fs = xaAirVParamFacts(p);
    const ok = (
      pairp(rv)
        ? (
          al_equal(al_str(xaAirVParamType(p)), "val")
            ? (
              al_truthy(xaAirVHasFactP(fs, "fix"))
                ? al_bool((xaAirKdParamRngFact("val", fs) === null))
                : null
            )
            : null
        )
        : null
    );
    const lo0 = (al_truthy(ok) ? head(rv) : 0n);
    const hi0 = (al_truthy(ok) ? tail(rv) : 0n);
    const lo = (
      al_truthy(ok)
        ? (((lo0 < 0n) && (!(al_mod(lo0, 8n) === 0n))) ? (al_div(lo0, 8n) - 1n) : al_div(lo0, 8n))
        : 0n
    );
    const hi = (
      al_truthy(ok)
        ? (((hi0 > 0n) && (!(al_mod(hi0, 8n) === 0n))) ? (al_div(hi0, 8n) + 1n) : al_div(hi0, 8n))
        : 0n
    );
    const addP = (
      al_truthy(ok)
        ? (
          al_bool((lo <= hi)) &&
          (
            al_bool((lo >= -1152921504606846976n)) &&
            (
              al_bool((hi <= 1152921504606846975n)) &&
              (al_bool((lo > -1152921504606846976n)) || al_bool((hi < 1152921504606846975n)))
            )
          )
        )
        : null
    );
    const np = (al_truthy(addP) ? [xaAirVParamName(p), xaAirVParamType(p), cons(["range", lo, hi], fs)] : p);
    return xaAirKdStampPs(tail(ps), tail(vals), cons(np, acc), (al_truthy(chg) ? chg : addP));
  }
}

/** Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`. */
export function xaAirKdStampHdrRngs(hdrs: unknown, blocks: readonly unknown[], seenM: unknown, blksM: unknown): unknown {
  if ((hdrs === null)) {
    return blksM;
  } else {
    const h = head(hdrs);
    const blk = al_vec_ref(blocks, h);
    const vals = (seenM.get(h) ?? null);
    if (((h <= 0n) || (vals === null) || al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) {
      return xaAirKdStampHdrRngs(tail(hdrs), blocks, seenM, blksM);
    } else {
      const pr = xaAirKdStampPs(xaAirBlkParams(blk), vals, null, null);
      return xaAirKdStampHdrRngs(tail(hdrs), blocks, seenM, (
        al_truthy(tail(pr))
          ? mapPut(blksM, h, xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            head(pr),
            xaAirBlkInsts(blk),
            xaAirBlkTerm(blk),
            xaAirBlkAttrs(blk)
          ))
          : blksM
      ));
    }
  }
}

