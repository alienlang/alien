// [Alien pure view (js) | 84 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six). */
// local
/** @param {bigint} n @returns {bigint} */
function xavAmirArityMask(n) {
  switch (n) {
    case 0n:
    {
      return 0n;
    }
    case 1n:
    {
      return 128n;
    }
    case 2n:
    {
      return 192n;
    }
    case 3n:
    {
      return 196n;
    }
    case 4n:
    {
      return 198n;
    }
    case 5n:
    {
      return 454n;
    }
    default:
    {
      return 966n;
    }
  }
}

/** GPRs a direct `rt_*` call or jump reads as arguments (the registers xav-amir-call-prov-err checks), or 0 for a trap. */
// local
/** @param {string} tgt @returns {bigint} */
function xavAmirRtUseMask(tgt) {
  if (al_equal(tgt, "rt_call_clo")) {
    return 196n;
  } else if (al_truthy(xavRtVariadicNameP(tgt))) {
    return 192n;
  } else if (al_equal(tgt, "rt_unwind_return")) {
    return 128n;
  } else if (al_truthy(xavTrapLabelP(tgt))) {
    return 0n;
  } else if (al_equal(tgt, "rt_tail_guard_chk")) {
    return 2049n;
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    return 198n;
  } else {
    return xavAmirArityMask(xavAmirRtArity(tgt));
  }
}

/**
 * Locate the `lea-rip r11, lbl` target of a `rt_tail_guard` transfer within the preceding `rem` instructions of
 * the same straight-line code, or nil.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} rem */
function xavAmirTgTarget(imap, i, rem) {
  if (((i < 0n) || (rem < 0n))) {
    return null;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if (((op === 15n) && al_equal(xavI1(ins), 11n) && stringp(xavI2(ins)))) {
      return xavI2(ins);
    } else if (((op === 0n) || (op === 9n) || (op === 59n))) {
      return null;
    } else if ((!((xavGprWriteSuperset(ins) & 2048n) === 0n))) {
      return null;
    } else {
      return xavAmirTgTarget(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)));
    }
  }
}

/**
 * Proven SysV argument mask of the dynamic closure dispatch through `treg` at `i + 1`: scanning backward within
 * straight-line code, `treg` must be last written by the code-pointer load `(2 treg clo 4)`, and `clo` (followed back
 * through plain `mov` copies, never otherwise rewritten) must have passed the exact arity guard
 * `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments. The
 * guard may also test a register copied to or from `clo` before it (xav-amir-clo-chk-scan), or a reload of the frame
 * slot `clo` was reloaded from (xav-amir-clo-slot-scan).
 * Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} treg @returns {bigint} */
function xavAmirCloArityMask(imap, i, treg) {
  return xavAmirCloTgtScan(imap, i, 24n, treg);
}

/** Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard. */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} rem @param {bigint} treg @returns {bigint} */
function xavAmirCloTgtScan(imap, i, rem, treg) {
  if (((i < 0n) || (rem < 0n))) {
    return 966n;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if (((op === 0n) || (op === 9n) || (op === 59n))) {
      return 966n;
    } else if (((xavGprWriteSuperset(ins) & xavBitm(treg)) === 0n)) {
      return xavAmirCloTgtScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), treg);
    } else if (((op === 2n) &&
      al_equal(xavI1(ins), treg) &&
      al_equal(xavI3(ins), 4n) &&
      al_truthy(fixnump(xavI2(ins))) &&
      (!(xavI2(ins) === treg)))) {
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI2(ins), -1n, 0n);
    } else {
      return 966n;
    }
  }
}

/**
 * The exact arity guard `(2 r x 12) (10 r K) (5|6 "ne" ...)` ending at `i`: `(x . K)`, `x` the closure register whose
 * arity field is tested and `K` its proven argument count (0..6), or nil. Callers check the loaded `r` themselves.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i */
function xavAmirCloGuardAt(imap, i) {
  const ins = al_at(imap, i);
  if (((i >= 2n) && ((head(ins) === 5n) || (head(ins) === 6n)) && al_equal(xavI1(ins), "ne"))) {
    const cmp = al_at(imap, al_wrap((i - 1n)));
    const ld = al_at(imap, al_wrap((i - 2n)));
    if (((head(cmp) === 10n) &&
      (head(ld) === 2n) &&
      al_equal(xavI1(cmp), xavI1(ld)) &&
      al_equal(xavI3(ld), 12n) &&
      al_truthy(fixnump(xavI2(ld))) &&
      al_truthy(fixnump(xavI2(cmp))) &&
      (xavI2(cmp) >= 0n) &&
      (xavI2(cmp) <= 6n))) {
      return cons(xavI2(ld), xavI2(cmp));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Look backward for the arity guard of closure register `clo`, following plain `mov clo, src` copies to `src`; any
 * other write to `clo`, a call or a label fails closed (966). A guard on another register `x` stays pending (`px`
 * with arity `pk`; `px` -1 when none) and proves `pk` when the nearest earlier write to `clo` or `x` is the copy
 * `mov clo, x` or `mov x, clo`, so `x` held the closure at the guard (any other write to `x` drops it). A reload
 * `(2 clo 5 off)` from a frame slot continues with that slot's guards (xav-amir-clo-slot-scan).
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} rem @param {bigint} clo @param {bigint} px @param {bigint} pk @returns {bigint} */
function xavAmirCloChkScan(imap, i, rem, clo, px, pk) {
  if (((i < 2n) || (rem < 0n))) {
    return 966n;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const w = xavGprWriteSuperset(ins);
    const g = xavAmirCloGuardAt(imap, i);
    if (((op === 0n) || (op === 9n) || (op === 59n))) {
      return 966n;
    } else if (((px >= 0n) &&
      (op === 1n) &&
      ((al_equal(xavI1(ins), clo) && al_equal(xavI2(ins), px)) ||
        (al_equal(xavI1(ins), px) && al_equal(xavI2(ins), clo))))) {
      return xavAmirArityMask(pk);
    } else if ((pairp(g) &&
      al_equal(head(g), clo) &&
      (!(al_equal(xavI1(al_at(imap, al_wrap((i - 2n)))), clo))))) {
      return xavAmirArityMask(tail(g));
    } else if ((pairp(g) &&
      (!(al_equal(head(g), clo))) &&
      (!(al_equal(xavI1(al_at(imap, al_wrap((i - 2n)))), clo))))) {
      return xavAmirCloChkScan(imap, al_wrap((i - 3n)), al_wrap((rem - 3n)), clo, head(g), tail(g));
    } else if (((w & xavBitm(clo)) === 0n)) {
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), clo, (((px >= 0n) && (!((w & xavBitm(px)) === 0n))) ? -1n : px), pk);
    } else if (((op === 1n) && al_equal(xavI1(ins), clo) && al_truthy(fixnump(xavI2(ins))))) {
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI2(ins), (al_equal(xavI2(ins), px) ? -1n : px), pk);
    } else if (((op === 2n) &&
      al_equal(xavI1(ins), clo) &&
      al_equal(xavI2(ins), 5n) &&
      al_truthy(fixnump(xavI3(ins))))) {
      return xavAmirCloSlotScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI3(ins));
    } else {
      return 966n;
    }
  }
}

/**
 * True when `ins` may write the 8-byte frame slot `[rbp + off]`: a store to an overlapping rbp offset, any store
 * through another base or a SIB address (a frame address can escape into a register), a `push r` or `push imm`
 * (xav-amir-mem-info classes neither as a store, and after a `pop` or an rsp adjustment `[rsp - 8]` may be the slot),
 * a string move or syscall, or any write to rbp, which moves the slot (MIR rejects such writes on its own). A call
 * writes its return address below rsp: it writes every GPR in xav-gpr-write-superset, rbp included.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} off @returns {boolean} */
function xavAmirMayWriteSlotP(ins, off) {
  const op = head(ins);
  return (
    (op === 18n)
      ? true
      : (
        (op === 20n)
          ? true
          : (
            (op === 53n)
              ? true
              : (
                (op === 54n)
                  ? true
                  : (
                    (op === 55n)
                      ? true
                      : (
                        (op === 72n)
                          ? true
                          : (
                            (op === 73n)
                              ? true
                              : (
                                (op === 74n)
                                  ? true
                                  : (
                                    (!((xavGprWriteSuperset(ins) & 32n) === 0n))
                                      ? true
                                      : (() => {
                                        const [mk, b, d, w] = xavAmirMemInfo(ins);
                                        return (
                                          al_bool((mk === 7n)) ||
                                          (
                                            (al_bool((mk === 3n)) || (al_bool((mk === 4n)) || al_bool((mk === 5n)))) &&
                                            (
                                              al_bool((!(al_equal(b, 5n)))) ||
                                              (
                                                al_bool((!al_truthy(fixnump(d)))) ||
                                                (
                                                  al_bool((!al_truthy(fixnump(w)))) ||
                                                  (al_bool((d < al_wrap((off + 8n)))) && al_bool((off < al_wrap((d + w)))))
                                                )
                                              )
                                            )
                                          )
                                        );
                                      })()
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

/**
 * Look backward for the arity guard of the closure held in frame slot `[rbp + off]`: a guard whose arity load
 * `(2 r y 12)` follows the reload `(2 y 5 off)` of the same slot proves `K` while nothing between it and the dispatch's
 * own reload may write the slot (xav-amir-may-write-slot-p); a call or label fails closed (966).
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} rem @param {bigint} off @returns {bigint} */
function xavAmirCloSlotScan(imap, i, rem, off) {
  if (((i < 3n) || (rem < 0n))) {
    return 966n;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const g = xavAmirCloGuardAt(imap, i);
    const sl = al_at(imap, al_wrap((i - 3n)));
    if (((op === 0n) || (op === 9n) || (op === 59n))) {
      return 966n;
    } else if ((pairp(g) &&
      (head(sl) === 2n) &&
      al_equal(xavI1(sl), head(g)) &&
      al_equal(xavI2(sl), 5n) &&
      al_equal(xavI3(sl), off))) {
      return xavAmirArityMask(tail(g));
    } else if (al_truthy(xavAmirMayWriteSlotP(ins, off))) {
      return 966n;
    } else {
      return xavAmirCloSlotScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), off);
    }
  }
}

/**
 * True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
 * pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @param {boolean} sawTrap @returns {boolean} */
function xavAmirTrapLeafBlkP(imap, idx, end, sawTrap) {
  if ((idx >= end)) {
    return sawTrap;
  } else {
    const ins = al_at(imap, idx);
    const op = head(ins);
    if ((((op === 9n) || (op === 7n) || (op === 8n)) && al_truthy(xavTrapLabelP(xavI1(ins))))) {
      return xavAmirTrapLeafBlkP(imap, al_wrap((idx + 1n)), end, true);
    } else if (((op === 9n) ||
      (op === 59n) ||
      (op === 60n) ||
      (op === 21n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 14n) ||
      (op === 18n) ||
      (op === 19n) ||
      (op === 20n) ||
      (op === 53n) ||
      (op === 54n) ||
      (op === 55n) ||
      (op === 148n))) {
      return null;
    } else if (((op === 1n) && (al_equal(xavI2(ins), 4n) || al_equal(xavI2(ins), 5n)))) {
      return null;
    } else if (al_truthy((() => {
      const [mk, _b, _d, _w] = xavAmirMemInfo(ins);
      return al_bool((!(mk === 0n)));
    })())) {
      return null;
    } else {
      return xavAmirTrapLeafBlkP(imap, al_wrap((idx + 1n)), end, sawTrap);
    }
  }
}

/**
 * Scan backward before a `ret` at `i + 1` within straight-line code for the explicit publication `(4 11 K)
 * (71 216 11)` or `(150 216 K)` plus a `(71 224 r)` marker with no intervening call, label, branch, syscall or
 * `(150 224 0)`: the proven count 2..4, or 1 when unproven. The count must come from the gs:[216] write closest to
 * the `ret`, so any other gs:[216] or gs:[224] immediate write, a second gs:[216] write, or an r11 rewrite between
 * `(4 11 K)` and `(71 216 11)` fails closed to 1.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} rem @param {boolean} has224 @param {boolean} saw216 @param {bigint} k @returns {bigint} */
function xavAmirRetMvKLoop(imap, i, rem, has224, saw216, k) {
  if (((i < 0n) || (rem < 0n) || (al_truthy(has224) && (k >= 2n)))) {
    if ((al_truthy(has224) && (k >= 2n))) {
      if ((k > 4n)) {
        return 4n;
      } else {
        return k;
      }
    } else {
      return 1n;
    }
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const gsOff = (((op === 71n) || (op === 150n)) ? xavI1(ins) : -1n);
    if (((op === 0n) ||
      (op === 9n) ||
      (op === 59n) ||
      (op === 53n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 21n) ||
      (op === 60n))) {
      return 1n;
    } else if (((op === 71n) && al_equal(gsOff, 224n))) {
      return xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), true, saw216, k);
    } else if ((((op === 150n) && al_equal(gsOff, 224n)) ||
      (al_equal(gsOff, 216n) && (al_truthy(saw216) || (k >= 2n))))) {
      return 1n;
    } else if (((op === 71n) && al_equal(gsOff, 216n))) {
      if (al_equal(xavI2(ins), 11n)) {
        return xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), has224, true, k);
      } else {
        return 1n;
      }
    } else if (((op === 150n) && al_equal(gsOff, 216n))) {
      const iv = xavI2(ins);
      if ((al_truthy(fixnump(iv)) && (iv >= 2n) && (iv <= 8n))) {
        return xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), has224, null, iv);
      } else {
        return 1n;
      }
    } else if ((al_truthy(saw216) && (op === 4n) && al_equal(xavI1(ins), 11n))) {
      const iv = xavI2(ins);
      if ((al_truthy(fixnump(iv)) && (iv >= 2n) && (iv <= 8n))) {
        return xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), has224, null, iv);
      } else {
        return 1n;
      }
    } else if ((al_truthy(saw216) && (!((xavGprWriteSuperset(ins) & 2048n) === 0n)))) {
      return 1n;
    } else {
      return xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), has224, saw216, k);
    }
  }
}

/**
 * Uses of a direct, conditional or indirect transfer `ins` at `idx` for xav-amir-blk-arg-sum:
 * `(values use-mask def-mask callee)`, `callee` a user target string whose live-on-entry mask also flows in, or nil.
 */
// local
/** @param {XaiInstVec} imap @param {readonly unknown[]} ins @param {bigint} idx @param {boolean} isJtbl @returns {[bigint, bigint, unknown]} */
function xavAmirXferArgUse(imap, ins, idx, isJtbl) {
  const op = head(ins);
  const tgt = (((op === 5n) || (op === 6n)) ? xavI2(ins) : xavI1(ins));
  const callP = (al_bool((op === 9n)) || al_bool((op === 59n)));
  if (((op === 59n) || (op === 60n))) {
    return [(xavBitm(tgt) | (
      ((op === 60n) && al_truthy(isJtbl))
        ? 0n
        : (1024n | xavAmirCloArityMask(imap, al_wrap((idx - 1n)), tgt))
    )), (al_truthy(callP) ? 263n : 0n), null];
  } else if (al_equal(tgt, "rt_tail_guard")) {
    const rtgt = xavAmirTgTarget(imap, al_wrap((idx - 1n)), 12n);
    if ((al_equal(rtgt, "rt_b_apply") || al_equal(rtgt, "rt_b_funcall"))) {
      return [2241n, 0n, null];
    } else if ((stringp(rtgt) && (!(al_truthy(stringEqAt(rtgt, 0n, "rt_")))))) {
      return [2049n, 0n, rtgt];
    } else {
      return [(3073n | xavAmirCloArityMask(imap, al_wrap((idx - 1n)), 11n)), 0n, null];
    }
  } else if ((stringp(tgt) && al_truthy(stringEqAt(tgt, 0n, "rt_")))) {
    return [xavAmirRtUseMask(tgt), ((!al_truthy(callP)) ? 0n : ((al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply") || al_equal(tgt, "rt_call_clo")) ? 263n : 1n)), null];
  } else if (stringp(tgt)) {
    return [0n, (al_truthy(callP) ? 263n : 0n), tgt];
  } else {
    return [966n, (al_truthy(callP) ? 263n : 0n), null];
  }
}

/**
 * Summarize block `[idx, end)` for conservative live-on-entry GPR reads (mask 53199: every GPR but rsp/rbp/r12/r13):
 * `(values use-mask def-mask user-callees)` where each user callee is `(tgt . avail)`, `avail` the registers the
 * block has not yet defined at the transfer. Only full writes define a register (cmov, setcc, partial and implicit
 * writes never do); a frame spill feeding a trap-only leaf successor (`trap-succ`) is no use. A multi-value count store
 * `(71 216 r)` or `(150 216 K)` uses the rdx/rcx/r8 registers its count returns (all three when the count is not an
 * adjacent constant), since a caller reads them as values after the call.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @param {XaiStrIntMap} l2b @param {boolean} isJtbl @param {boolean} trapSucc @param {bigint} used @param {bigint} defd @param {readonly unknown[]} callees */
function xavAmirBlkArgSum(imap, idx, end, l2b, isJtbl, trapSucc, used, defd, callees) {
  if ((idx >= end)) {
    return [used, defd, callees];
  } else {
    const ins = al_at(imap, idx);
    const op = head(ins);
    const avail = (53199n & (defd ^ 65535n));
    switch (op) {
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      {
        if (l2b.has(xavLblKey((((op === 5n) || (op === 6n)) ? xavI2(ins) : xavI1(ins))))) {
          return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, used, defd, callees);
        } else {
          return xavAmirBlkArgXfer(imap, ins, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 9n:
      case 59n:
      case 60n:
      {
        return xavAmirBlkArgXfer(imap, ins, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
      }
      case 21n:
      {
        return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (1n & avail)), defd, callees);
      }
      case 18n:
      {
        if (((al_wrap((idx + 20n)) === end) && al_truthy(xavAmirCatchArenaUnwindP(imap, idx, end)))) {
          return [(used | (512n & avail)), defd, callees];
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 4n:
      {
        if (((al_wrap((idx + 11n)) === end) && al_truthy(xavAmirCatchRetTailP(imap, idx, end)))) {
          const k = xavI2(ins);
          const rm = ((k >= 4n) ? 902n : ((k === 3n) ? 646n : 644n));
          return [(used | (rm & avail)), defd, callees];
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 71n:
      {
        if (al_equal(xavI1(ins), 216n)) {
          const r = xavI2(ins);
          const prv = ((idx > 0n) ? al_at(imap, al_wrap((idx - 1n))) : null);
          const k = (
            (pairp(prv) && (head(prv) === 4n) && al_equal(xavI1(prv), r) && al_truthy(fixnump(xavI2(prv))))
              ? xavI2(prv)
              : 4n
          );
          const rm = (xavBitm(r) | xavAmirMvNeedMask(k));
          return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), defd, callees);
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 150n:
      {
        if (al_equal(xavI1(ins), 216n)) {
          const iv = xavI2(ins);
          const rm = xavAmirMvNeedMask((al_truthy(fixnump(iv)) ? iv : 4n));
          return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), defd, callees);
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 140n:
      {
        if (((al_wrap((idx + 1n)) < end) &&
          al_truthy(xavAmirSetccZextP(al_at(imap, al_wrap((idx + 1n))), ins)))) {
          return xavAmirBlkArgSum(imap, al_wrap((idx + 2n)), end, l2b, isJtbl, trapSucc, used, (defd | (xavBitm(xavI2(ins)) & 53199n)), callees);
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      case 3n:
      {
        if ((al_truthy(trapSucc) && al_equal(xavI1(ins), 5n))) {
          return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, used, defd, callees);
        } else {
          return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
        }
      }
      default:
      {
        return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail);
      }
    }
  }
}

/**
 * xav-amir-blk-arg-sum step for a non-local transfer (xav-amir-xfer-arg-use): its argument uses, return-register
 * definitions and user callee edge.
 */
// local
/** @param {XaiInstVec} imap @param {readonly unknown[]} ins @param {bigint} idx @param {bigint} end @param {XaiStrIntMap} l2b @param {boolean} isJtbl @param {boolean} trapSucc @param {bigint} used @param {bigint} defd @param {readonly unknown[]} callees @param {bigint} avail */
function xavAmirBlkArgXfer(imap, ins, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail) {
  const [rm, dm, callee] = xavAmirXferArgUse(imap, ins, idx, isJtbl);
  return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), (defd | (dm & 53199n)), ((callee === null) ? callees : cons(cons(callee, avail), callees)));
}

/**
 * xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
 * setcc, bsf/bsr or syscall) defines its destination.
 */
// local
/** @param {XaiInstVec} imap @param {readonly unknown[]} ins @param {bigint} op @param {bigint} idx @param {bigint} end @param {XaiStrIntMap} l2b @param {boolean} isJtbl @param {boolean} trapSucc @param {bigint} used @param {bigint} defd @param {readonly unknown[]} callees @param {bigint} avail */
function xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail) {
  const [rm, wm, _xr, _xw] = xavAmirRwMasks(ins);
  const fullW = al_bool((!((op === 76n) || (op === 140n) || (op === 78n) || (op === 139n) || (op === 53n))));
  return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), (al_truthy(fullW) ? (defd | (wm & 53199n)) : defd), callees);
}

/**
 * Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
 * whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
 * rejects its function anyway. Returns (values t acc acyclic cl), `acyclic` when every successor follows its block
 * (one backward pass then reaches the liveness fixed point) and `cl` every user callee target, `fn-name` included,
 * which also stands for a jump back to the function's own entry block 0 (re-entering its entry environment).
 */
// local
/** @param {bigint} b @param {bigint} nb @param {XaiBlkVec} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName @param {boolean} hasJtbl @param {XaiJtblMap} jtblMap @param {ReadonlyMap<bigint, unknown>} acc @param {boolean} acyc @param {readonly unknown[]} cl */
function xavAmirFnArgBlks(b, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap, acc, acyc, cl) {
  if ((b >= nb)) {
    return [true, acc, acyc, cl];
  } else {
    const [succs, isJtbl, err, _dt] = xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap);
    if ((!(err === null))) {
      return xavAmirFnArgBlks(al_wrap((b + 1n)), nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap, mapPut(acc, b, [53199n, 0n, null, null]), acyc, cl);
    } else {
      const br = al_at(bmap, b);
      const trapSucc = (
        pairp(succs)
          ? (
            (tail(succs) === null)
              ? (() => {
                const sbr = al_at(bmap, head(succs));
                return xavAmirTrapLeafBlkP(imap, head(sbr), tail(sbr), null);
              })()
              : null
          )
          : null
      );
      const [u, d, cs] = xavAmirBlkArgSum(imap, head(br), tail(br), l2b, isJtbl, trapSucc, 0n, 0n, null);
      return xavAmirFnArgBlks(al_wrap((b + 1n)), nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap, mapPut(acc, b, [u, d, succs, cs]), (al_truthy(acyc) ? xavAmirSuccsAfterP(succs, b) : null), (() => {
        const cl1 = ((cs === null) ? cl : xavAmirCsTgts(cs, cl));
        if (al_truthy(xavAmirHasBlkP(succs, 0n))) {
          return cons(fnName, cl1);
        } else {
          return cl1;
        }
      })());
    }
  }
}

/** True when block id `k` is in `succs`. */
// local
/** @param {XaiIntList} succs @param {bigint} k @returns {boolean} */
function xavAmirHasBlkP(succs, k) {
  if ((succs === null)) {
    return null;
  } else if ((head(succs) === k)) {
    return true;
  } else {
    return xavAmirHasBlkP(tail(succs), k);
  }
}

/** True when every successor block id in `succs` is greater than `b` (no back edge or self loop). */
// local
/** @param {XaiIntList} succs @param {bigint} b @returns {boolean} */
function xavAmirSuccsAfterP(succs, b) {
  if ((succs === null)) {
    return true;
  } else if ((head(succs) <= b)) {
    return null;
  } else {
    return xavAmirSuccsAfterP(tail(succs), b);
  }
}

/**
 * Live-on-entry mask of block 0 under the current callee masks: one backward pass for an acyclic CFG, else the
 * iterated fixed point (xav-amir-fn-liveness-fix).
 */
// local
/** @param {bigint} nb @param {ReadonlyMap<bigint, unknown>} bsum @param {XaiStrIntMap} masks @param {boolean} acyc @returns {bigint} */
function xavAmirFnLiveIn(nb, bsum, masks, acyc) {
  if (al_truthy(acyc)) {
    const [lin2, _chg] = xavAmirFnLivenessPass(al_wrap((nb - 1n)), bsum, masks, new Map(), null);
    return al_map_get_or(lin2, 0n, 0n);
  } else {
    return xavAmirFnLivenessFix(nb, bsum, masks, new Map(), al_wrap((24n + nb)));
  }
}

/** Union the live-in masks `lin` of successor blocks `succs`. */
// local
/** @param {XaiIntList} succs @param {XaiIntIntMap} lin @param {bigint} acc @returns {bigint} */
function xavAmirSuccLiveOr(succs, lin, acc) {
  if ((succs === null)) {
    return acc;
  } else {
    return xavAmirSuccLiveOr(tail(succs), lin, (acc | al_map_get_or(lin, head(succs), 0n)));
  }
}

/** Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list. */
// local
/** @param {readonly unknown[]} cs @param {XaiStrIntMap} masks @param {bigint} acc @returns {bigint} */
function xavAmirArgEdgesOr(cs, masks, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    const c = head(cs);
    return xavAmirArgEdgesOr(tail(cs), masks, (acc | (al_map_get_or(masks, head(c), 53199n) & tail(c))));
  }
}

/** One backward liveness pass over blocks `b` down to 0: (values lin changed). */
// local
/** @param {bigint} b @param {ReadonlyMap<bigint, unknown>} bsum @param {XaiStrIntMap} masks @param {XaiIntIntMap} lin @param {boolean} chg */
function xavAmirFnLivenessPass(b, bsum, masks, lin, chg) {
  if ((b < 0n)) {
    return [lin, chg];
  } else {
    const v = (bsum.get(b) ?? null);
    const cs = al_at(v, 3n);
    const u = ((cs === null) ? al_at(v, 0n) : xavAmirArgEdgesOr(cs, masks, al_at(v, 0n)));
    const nv = (u | (xavAmirSuccLiveOr(al_at(v, 2n), lin, 0n) & (53199n & (al_at(v, 1n) ^ 65535n))));
    const ov = al_map_get_or(lin, b, 0n);
    if ((nv === ov)) {
      return xavAmirFnLivenessPass(al_wrap((b - 1n)), bsum, masks, lin, chg);
    } else {
      return xavAmirFnLivenessPass(al_wrap((b - 1n)), bsum, masks, mapPut(lin, b, nv), true);
    }
  }
}

/** Iterate intra-procedural liveness to its fixed point and return block 0's live-in mask (53199 if not converged). */
// local
/** @param {bigint} nb @param {ReadonlyMap<bigint, unknown>} bsum @param {XaiStrIntMap} masks @param {XaiIntIntMap} lin @param {bigint} steps @returns {bigint} */
function xavAmirFnLivenessFix(nb, bsum, masks, lin, steps) {
  if ((steps <= 0n)) {
    return 53199n;
  } else {
    const [lin2, chg] = xavAmirFnLivenessPass(al_wrap((nb - 1n)), bsum, masks, lin, null);
    if (al_truthy(chg)) {
      return xavAmirFnLivenessFix(nb, bsum, masks, lin2, al_wrap((steps - 1n)));
    } else {
      return al_map_get_or(lin2, 0n, 0n);
    }
  }
}

/** True when some block in `[b, nb)` has a user callee. */
// local
/** @param {bigint} b @param {bigint} nb @param {ReadonlyMap<bigint, unknown>} bsum @returns {boolean} */
function xavAmirFnHasCalleesP(b, nb, bsum) {
  if ((b >= nb)) {
    return null;
  } else if ((!(al_at((bsum.get(b) ?? null), 3n) === null))) {
    return true;
  } else {
    return xavAmirFnHasCalleesP(al_wrap((b + 1n)), nb, bsum);
  }
}

/**
 * Minimum straight-line MV count over every `ret` of a function and its non-local tail callees: (values k callees);
 * an indirect tail jump that is no verified jump-table dispatch, or a tail transfer into the runtime, proves only 1.
 */
// local
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} n @param {XaiStrIntMap} l2b @param {bigint} mink @param {readonly unknown[]} tcallees */
function xavAmirFnMvScan(imap, i, n, l2b, mink, tcallees) {
  if (((i >= n) || (mink <= 1n))) {
    return [mink, tcallees];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((op === 21n)) {
      const k = xavAmirRetMvKLoop(imap, al_wrap((i - 1n)), 16n, null, null, 0n);
      return xavAmirFnMvScan(imap, al_wrap((i + 1n)), n, l2b, ((k < mink) ? k : mink), tcallees);
    } else if (((op === 7n) || (op === 8n) || (op === 5n) || (op === 6n))) {
      const tgt = (((op === 5n) || (op === 6n)) ? xavI2(ins) : xavI1(ins));
      if ((l2b.has(xavLblKey(tgt)) || al_truthy(xavTrapLabelP(tgt)))) {
        return xavAmirFnMvScan(imap, al_wrap((i + 1n)), n, l2b, mink, tcallees);
      } else if ((stringp(tgt) && (!(al_truthy(stringEqAt(tgt, 0n, "rt_")))))) {
        return xavAmirFnMvScan(imap, al_wrap((i + 1n)), n, l2b, mink, cons(tgt, tcallees));
      } else {
        return [1n, null];
      }
    } else if ((op === 60n)) {
      const [_jl, tlbl] = xavAmirJtblLoadSite(imap, 0n, al_wrap((i - 1n)), xavI1(ins), 3n);
      if ((tlbl === null)) {
        return [1n, null];
      } else {
        return xavAmirFnMvScan(imap, al_wrap((i + 1n)), n, l2b, mink, tcallees);
      }
    } else {
      return xavAmirFnMvScan(imap, al_wrap((i + 1n)), n, l2b, mink, tcallees);
    }
  }
}

/**
 * Targets of one block's `(tgt . avail)` callee list consed onto `acc`, a self transfer included (a function that
 * reads r10 and calls or jumps to itself is a closure-environment sink, xav-amir-env-callers).
 */
// local
/** @param {readonly unknown[]} cs @returns {readonly unknown[]} */
function xavAmirCsTgts(cs, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    return xavAmirCsTgts(tail(cs), cons(head(head(cs)), acc));
  }
}

/**
 * Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
 * its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`, and
 * its references to other user functions (direct transfers, lea-rip entry addresses) and static closure records into
 * `xrefs` as `(fn callees erefs crefs)` (xav-amir-env-callers, xav-env-ungrounded, xav-sclo-roots).
 */
// local
/** @param {XaiStrIntMap} masks @param {readonly unknown[]} cfgs @param {XaiStrIntMap} mvmap @param {readonly unknown[]} edges @param {ReadonlyMap<unknown, unknown>} icache @param {readonly unknown[]} xrefs */
function xavAmirInterprocFn(fe, masks, cfgs, mvmap, edges, icache, xrefs) {
  const fnName = al_str(nth(0n, fe));
  const idxRes = xavIndexFn(nth(4n, fe));
  const n = nth(0n, idxRes);
  const imap = nth(1n, idxRes);
  const bmap = nth(2n, idxRes);
  const nb = nth(3n, idxRes);
  const l2b = nth(4n, idxRes);
  const llist = nth(5n, idxRes);
  const hasJtbl = al_bool((xavListLen(fe) === 6n));
  const jmap = (
    al_truthy(hasJtbl)
      ? (() => {
        const [jok, _je, jm, _cl] = xavAmirBuildJtblMap(nth(5n, fe), l2b, fnName, new Map(), new Map());
        if (al_truthy(jok)) {
          return jm;
        } else {
          return new Map();
        }
      })()
      : new Map()
  );
  const [okS, bsum, acyc, cl] = xavAmirFnArgBlks(0n, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jmap, new Map(), true, null);
  const [mk, tcs] = xavAmirFnMvScan(imap, 0n, n, l2b, 5n, null);
  const m0 = (al_truthy(okS) ? xavAmirFnLiveIn(nb, bsum, masks, acyc) : 53199n);
  const initK = ((mk <= 1n) ? 1n : ((mk > 4n) ? ((tcs === null) ? 1n : 4n) : mk));
  const er = nth(9n, idxRes);
  const cr = nth(10n, idxRes);
  return [mapPut(masks, fnName, m0), (
    (al_truthy(okS) && al_truthy(xavAmirFnHasCalleesP(0n, nb, bsum)))
      ? cons([fnName, nb, bsum, acyc], cfgs)
      : cfgs
  ), ((initK > 1n) ? mapPut(mvmap, fnName, initK) : mvmap), (((initK > 1n) && (!(tcs === null))) ? cons(cons(fnName, tcs), edges) : edges), mapPut(icache, fnName, idxRes), (((cl === null) && (er === null) && (cr === null)) ? xrefs : cons([fnName, cl, er, cr], xrefs))];
}

/**
 * Run the Analysis 1 bounds check (xav-amir-fn-bounds-err with the local labels of `llmaps`, rt context `bx` =
 * `(fn-entries code-lbls strict-p)`) and then xav-amir-interproc-fn over every function entry in order, so each
 * function's code is walked while it is cache-hot and the summaries only ever read operands that passed the check:
 * (values berr masks cfgs mvmap edges icache xrefs), berr the first bounds error (the walk stops there).
 */
// local
/** @param {readonly unknown[]} fents @param {readonly unknown[]} llmaps @param {readonly unknown[]} bx @param {XaiStrIntMap} masks @param {readonly unknown[]} cfgs @param {XaiStrIntMap} mvmap @param {readonly unknown[]} edges @param {ReadonlyMap<unknown, unknown>} icache @param {readonly unknown[]} xrefs */
function xavAmirInterprocInit(fents, llmaps, bx, masks, cfgs, mvmap, edges, icache, xrefs) {
  if ((fents === null)) {
    return [null, masks, cfgs, mvmap, edges, icache, xrefs];
  } else {
    const berr = xavAmirFnBoundsErr(
      head(fents),
      (pairp(llmaps) ? head(llmaps) : null),
      nth(0n, bx),
      nth(1n, bx),
      nth(2n, bx)
    );
    if ((!(berr === null))) {
      return [berr, masks, cfgs, mvmap, edges, icache, xrefs];
    } else {
      const [m1, c1, v1, e1, i1, x1] = xavAmirInterprocFn(head(fents), masks, cfgs, mvmap, edges, icache, xrefs);
      return xavAmirInterprocInit(tail(fents), (pairp(llmaps) ? tail(llmaps) : null), bx, m1, c1, v1, e1, i1, x1);
    }
  }
}

/** One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg). */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrIntMap} masks @param {boolean} chg */
function xavAmirArgMasksPass(cfgs, masks, chg) {
  if ((cfgs === null)) {
    return [masks, chg];
  } else {
    const e = head(cfgs);
    const fn = nth(0n, e);
    const ov = al_map_get_or(masks, fn, 0n);
    const nv = (ov | xavAmirFnLiveIn(nth(1n, e), nth(2n, e), masks, nth(3n, e)));
    if ((nv === ov)) {
      return xavAmirArgMasksPass(tail(cfgs), masks, chg);
    } else {
      return xavAmirArgMasksPass(tail(cfgs), mapPut(masks, fn, nv), true);
    }
  }
}

/** Set every function of `cfgs` to the all-GPR mask 53199 (fail closed when the fixed point is not reached). */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrIntMap} masks @returns {XaiStrIntMap} */
function xavAmirArgMasksTop(cfgs, masks) {
  if ((cfgs === null)) {
    return masks;
  } else {
    return xavAmirArgMasksTop(tail(cfgs), mapPut(masks, nth(0n, head(cfgs)), 53199n));
  }
}

/**
 * Iterate the argument masks to their least fixed point; each pass grows some mask by a bit, so 16 bits per function
 * plus one bound it, and an unconverged result fails closed to 53199 for every function with callees.
 */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrIntMap} masks @param {bigint} steps @returns {XaiStrIntMap} */
function xavAmirArgMasksFix(cfgs, masks, steps) {
  if ((steps <= 0n)) {
    return xavAmirArgMasksTop(cfgs, masks);
  } else {
    const [m2, chg] = xavAmirArgMasksPass(cfgs, masks, null);
    if (al_truthy(chg)) {
      return xavAmirArgMasksFix(cfgs, m2, al_wrap((steps - 1n)));
    } else {
      return m2;
    }
  }
}

/** Minimum MV count over the tail callees `tcs` (an unknown callee counts as 1). */
// local
/** @param {readonly unknown[]} tcs @param {XaiStrIntMap} mvmap @param {bigint} acc @returns {bigint} */
function xavAmirMvMinTcs(tcs, mvmap, acc) {
  if (((tcs === null) || (acc <= 1n))) {
    return acc;
  } else {
    const ck = al_map_get_or(mvmap, head(tcs), 1n);
    return xavAmirMvMinTcs(tail(tcs), mvmap, ((ck < acc) ? ck : acc));
  }
}

/** One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg). */
// local
/** @param {readonly unknown[]} edges @param {XaiStrIntMap} mvmap @param {boolean} chg */
function xavAmirMvMinPass(edges, mvmap, chg) {
  if ((edges === null)) {
    return [mvmap, chg];
  } else {
    const e = head(edges);
    const fn = head(e);
    const ov = al_map_get_or(mvmap, fn, 1n);
    const nv = xavAmirMvMinTcs(tail(e), mvmap, ov);
    if ((nv === ov)) {
      return xavAmirMvMinPass(tail(edges), mvmap, chg);
    } else {
      return xavAmirMvMinPass(tail(edges), ((nv <= 1n) ? mapDel(mvmap, fn) : mapPut(mvmap, fn, nv)), true);
    }
  }
}

/** Iterate `fn-mv-min` pruning to convergence; an unconverged result fails closed to the empty map (every count 1). */
// local
/** @param {readonly unknown[]} edges @param {XaiStrIntMap} mvmap @param {bigint} steps @returns {XaiStrIntMap} */
function xavAmirMvMinFix(edges, mvmap, steps) {
  if ((steps <= 0n)) {
    return new Map();
  } else {
    const [m2, chg] = xavAmirMvMinPass(edges, mvmap, null);
    if (al_truthy(chg)) {
      return xavAmirMvMinFix(edges, m2, al_wrap((steps - 1n)));
    } else {
      return m2;
    }
  }
}

/**
 * Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199.
 * It runs before the bounds check of xav-amir-interproc-init, so a malformed (non-list) entry is skipped here.
 */
// local
/** @param {readonly unknown[]} fents @param {XaiStrIntMap} masks @returns {XaiStrIntMap} */
function xavAmirArgMasksSeed(fents, masks) {
  if ((!pairp(fents))) {
    return masks;
  } else if ((!pairp(head(fents)))) {
    return xavAmirArgMasksSeed(tail(fents), masks);
  } else {
    return xavAmirArgMasksSeed(tail(fents), mapPut(masks, al_str(nth(0n, head(fents))), 0n));
  }
}

/** True when `masks` marks user function `lbl` of this dump as reading r10 on entry (live-on-entry bit 1024). */
// local
/** @param {XaiStrIntMap} masks @returns {boolean} */
function xavAmirReadsR10P(lbl, masks) {
  return (
    stringp(lbl) &&
    (al_bool(masks.has(lbl)) && al_bool((!(((masks.get(lbl) ?? null) & 1024n) === 0n))))
  );
}

/** True when some target in `ts` reads r10 on entry (xav-amir-reads-r10-p). */
// local
/** @param {readonly unknown[]} ts @param {XaiStrIntMap} masks @returns {boolean} */
function xavAmirAnyR10ReaderP(ts, masks) {
  if ((ts === null)) {
    return null;
  } else if (al_truthy(xavAmirReadsR10P(head(ts), masks))) {
    return true;
  } else {
    return xavAmirAnyR10ReaderP(tail(ts), masks);
  }
}

/**
 * Functions of the `(fn callees erefs)` references `xrefs` with a direct transfer (a self transfer included) into
 * an r10-reading closure body under the final masks: CFI sinks, so their CFI words are tracked (xav-amir-verify-fn).
 */
// local
/** @param {readonly unknown[]} xrefs @param {XaiStrIntMap} masks @param {XaiStrSet} callers @returns {XaiStrSet} */
function xavAmirEnvCallers(xrefs, masks, callers) {
  if ((xrefs === null)) {
    return callers;
  } else {
    const x = head(xrefs);
    return xavAmirEnvCallers(tail(xrefs), masks, (
      al_truthy(xavAmirAnyR10ReaderP(nth(1n, x), masks))
        ? mapPut(callers, nth(0n, x), true)
        : callers
    ));
  }
}

/**
 * Reference graph `(fn . targets)` of every function entry of `fents`, the targets its direct transfers name and the
 * entries whose exact address it takes (the `xrefs` of xav-amir-interproc-fn), for xav-env-ungrounded.
 */
// local
/** @param {readonly unknown[]} fents @param {ReadonlyMap<unknown, unknown>} xm @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavAmirEnvAdjl(fents, xm, acc) {
  if ((!pairp(fents))) {
    return acc;
  } else {
    const fn = (pairp(head(fents)) ? al_str(nth(0n, head(fents))) : "");
    return xavAmirEnvAdjl(tail(fents), xm, cons(cons(fn, al_map_get_or(xm, fn, null)), acc));
  }
}

/** Map from each function of `xrefs` to its callee and entry-address targets. */
// local
/** @param {readonly unknown[]} xrefs @param {ReadonlyMap<unknown, unknown>} m @returns {ReadonlyMap<unknown, unknown>} */
function xavAmirXrefsMap(xrefs, m) {
  if ((xrefs === null)) {
    return m;
  } else {
    const x = head(xrefs);
    return xavAmirXrefsMap(tail(xrefs), mapPut(m, nth(0n, x), xavAppendFast(nth(1n, x), nth(2n, x))));
  }
}

/** Functions of `fents` that read r10 on entry (xav-amir-reads-r10-p), as a set. */
// local
/** @param {readonly unknown[]} fents @param {XaiStrIntMap} masks @param {XaiStrSet} acc @returns {XaiStrSet} */
function xavAmirR10Readers(fents, masks, acc) {
  if ((!pairp(fents))) {
    return acc;
  } else {
    const fn = (pairp(head(fents)) ? al_str(nth(0n, head(fents))) : "");
    return xavAmirR10Readers(tail(fents), masks, (al_truthy(xavAmirReadsR10P(fn, masks)) ? mapPut(acc, fn, true) : acc));
  }
}

/**
 * True when `lbl` names the program's synthetic top-level entry, which the runtime start code calls by name
 * (`xfn___air_top_init*`, or the XAO `xa_top_*` / `xfn_xa_top_*` init of an object module).
 */
/** @returns {boolean} */
function xavAmirTopEntryLblP(lbl) {
  return (
    stringp(lbl)
      ? (
        (stringFind(lbl, "__air_top_init", 0n) >= 0n)
          ? true
          : al_or(stringEqAt(lbl, 0n, "xa_top_"), () => stringEqAt(lbl, 0n, "xfn_xa_top_"))
      )
      : null
  );
}

/**
 * True when `lbl` names an externally callable entry (`xfn:*` bare or object-prefixed, non-lambda `<objpfx>xfn_*`,
 * or C-ABI `alien_*`) whose entry or 0-capture static closure record another unit or C caller may invoke without a
 * verified closure environment (matching the cross-unit complement of xav-sclo-same-unit-p).
 */
/** @returns {boolean} */
function xavEnvExtEntryP(lbl) {
  return (
    stringp(lbl)
      ? al_or(
        xavAmirUserNsP(lbl, "xfn:"),
        () => al_or(
          xavStrStartsWithP(lbl, "alien_"),
          () => (
            (xavAmirObjpfxLen(lbl) > 0n)
              ? (
                al_truthy(xavAmirUserNsP(lbl, "xfn_"))
                  ? al_bool((!(al_truthy(xavAmirUserNsP(lbl, "xfn_lam_")))))
                  : null
              )
              : null
          )
        )
      )
      : null
  );
}

/**
 * True when another Tier A unit may branch to, call, or take the entry address of undefined code label `lbl`:
 * an externally callable Alien entry (xav-env-ext-entry-p), never a C-ABI `alien_*` wrapper, `rt_*`, or a
 * runtime-reserved namespace. Exact caller-side dual of xav-env-ext-entry-p.
 */
/** @returns {boolean} */
function xavEnvExtCallP(lbl) {
  return (
    stringp(lbl)
      ? (
        (!(al_truthy(xavStrStartsWithP(lbl, "rt_"))))
          ? (
            (!(al_truthy(xavStrStartsWithP(lbl, "alien_"))))
              ? ((!al_truthy(xavAmirRtReservedLblP(lbl))) ? xavEnvExtEntryP(lbl) : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * True when `lbl` may be defined as a function entry in an AArch64 MIR dump: user code namespaces (`xfn_*` / `xfn:*`,
 * bare or behind an XAO object prefix), or (only for Tier B `a64-alien-s` Layer-0 leaf modules, `s-mode-p`) non-data,
 * non-local identifiers; never `rt_*`, runtime-reserved namespaces, or C/M4b trampolines (`main`, `alien_*`).
 */
/** @param {boolean} sModeP @returns {boolean} */
function xavA64FnLblOkP(lbl, sModeP) {
  return (
    stringp(lbl)
      ? (
        (al_len(lbl) > 0n)
          ? (
            (!(al_truthy(xavStrStartsWithP(lbl, "rt_"))))
              ? (
                (!al_truthy(xavAmirRtReservedLblP(lbl)))
                  ? (
                    (!al_truthy(xavAmirRtTrampCodeLblP(lbl)))
                      ? (
                        al_truthy(sModeP)
                          ? (al_bool((!al_truthy(xavA64DataLblP(lbl)))) && al_bool((!al_truthy(xavA64LocalLblP(lbl)))))
                          : al_or(xavAmirUserNsP(lbl, "xfn_"), () => xavAmirUserNsP(lbl, "xfn:"))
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

/**
 * Reverse edges of the reference graph `adjl` (`(fn . targets)` pairs) restricted to the functions of `nset`: a map
 * from each such target to its referrers other than itself.
 */
// local
/** @param {readonly unknown[]} adjl @param {XaiStrSet} nset @param {ReadonlyMap<unknown, unknown>} rev @returns {ReadonlyMap<unknown, unknown>} */
function xavEnvRev(adjl, nset, rev) {
  if ((adjl === null)) {
    return rev;
  } else {
    return xavEnvRev(tail(adjl), nset, xavEnvRevTgts(tail(head(adjl)), head(head(adjl)), nset, rev));
  }
}

/** xav-env-rev over the targets `ts` of function `fn`. */
// local
/** @param {readonly unknown[]} ts @param {XaiStrSet} nset @param {ReadonlyMap<unknown, unknown>} rev @returns {ReadonlyMap<unknown, unknown>} */
function xavEnvRevTgts(ts, fn, nset, rev) {
  if ((!pairp(ts))) {
    return rev;
  } else if ((al_equal(head(ts), fn) || (!nset.has(head(ts))))) {
    return xavEnvRevTgts(tail(ts), fn, nset, rev);
  } else {
    return xavEnvRevTgts(tail(ts), fn, nset, mapPut(rev, head(ts), cons(fn, al_map_get_or(rev, head(ts), null))));
  }
}

/** True when every label of `ls` is in `m`. */
// local
/** @param {readonly unknown[]} ls @returns {boolean} */
function xavEnvAllInP(ls, m) {
  if ((ls === null)) {
    return true;
  } else if ((!m.has(head(ls)))) {
    return null;
  } else {
    return xavEnvAllInP(tail(ls), m);
  }
}

/**
 * One pass of the dead-lambda greatest fixed point over the lambda names `ls`: drop from `dead` every lambda with a
 * referrer outside `dead`; (values dead changed).
 */
// local
/** @param {readonly unknown[]} ls @param {ReadonlyMap<unknown, unknown>} rev @param {XaiStrSet} dead @param {boolean} chg @returns {[XaiStrSet, boolean]} */
function xavEnvDeadPass(ls, rev, dead, chg) {
  if ((ls === null)) {
    return [dead, chg];
  } else if ((dead.has(head(ls)) && (!(al_truthy(xavEnvAllInP(al_map_get_or(rev, head(ls), null), dead)))))) {
    return xavEnvDeadPass(tail(ls), rev, mapDel(dead, head(ls)), true);
  } else {
    return xavEnvDeadPass(tail(ls), rev, dead, chg);
  }
}

/** Iterate xav-env-dead-pass until no lambda leaves `dead` (at most one pass per lambda plus one). */
// local
/** @param {readonly unknown[]} ls @param {ReadonlyMap<unknown, unknown>} rev @param {XaiStrSet} dead @param {bigint} k @returns {XaiStrSet} */
function xavEnvDeadFix(ls, rev, dead, k) {
  const [d2, chg] = xavEnvDeadPass(ls, rev, dead, null);
  if ((al_truthy(chg) && (k > 0n))) {
    return xavEnvDeadFix(ls, rev, d2, al_wrap((k - 1n)));
  } else {
    return d2;
  }
}

/** Forward closure of the grounded set `g` from the worklist `wl` over the reference map `adj`. */
// local
/** @param {readonly unknown[]} wl @param {ReadonlyMap<unknown, unknown>} adj @param {XaiStrSet} g @returns {XaiStrSet} */
function xavEnvGround(wl, adj, g) {
  if ((wl === null)) {
    return g;
  } else {
    const [g2, wl2] = xavEnvGroundTgts(al_map_get_or(adj, head(wl), null), g, tail(wl));
    return xavEnvGround(wl2, adj, g2);
  }
}

/** Add the targets `ts` not yet in `g` to `g` and to the worklist `wl`: (values g wl). */
// local
/** @param {readonly unknown[]} ts @param {XaiStrSet} g @param {readonly unknown[]} wl @returns {[XaiStrSet, readonly unknown[]]} */
function xavEnvGroundTgts(ts, g, wl) {
  if ((!pairp(ts))) {
    return [g, wl];
  } else if (g.has(head(ts))) {
    return xavEnvGroundTgts(tail(ts), g, wl);
  } else {
    return xavEnvGroundTgts(tail(ts), mapPut(g, head(ts), true), cons(head(ts), wl));
  }
}

/**
 * Environment readers of the reference graph `adjl` (`(fn . targets)` for every function of the dump) with no verified
 * producer: maps each refused reader name (`readers`) to `t` when it is the named program entry
 * (xav-amir-top-entry-lbl-p), an externally callable entry (xav-env-ext-entry-p), or ungrounded (no non-reader outside
 * the dead lambdas reaches it, unless dead itself), and to `'wp-top` when it is a locally grounded bare whole-program
 * top-level function (`xfn_*` outside `xfn_lam_*`, which the host can enter via its static closure record or C/lib
 * trampoline). O(V + E) apart from the dead-lambda fixpoint.
 */
/** @param {readonly unknown[]} adjl @param {XaiStrSet} readers @returns {ReadonlyMap<unknown, unknown>} */
function xavEnvUngrounded(adjl, readers) {
  const nset = xavListFold(
    ((acc, c) => {
      return mapPut(acc, head(c), true);
    }),
    new Map(),
    adjl
  );
  const adj = xavListFold(
    ((acc, c) => {
      return mapPut(acc, head(c), tail(c));
    }),
    new Map(),
    adjl
  );
  const rev = xavEnvRev(adjl, nset, new Map());
  const lams = xavListFold(
    ((acc, c) => {
      if (al_truthy(xavAmirUserNsP(head(c), "xfn_lam_"))) {
        return cons(head(c), acc);
      } else {
        return acc;
      }
    }),
    null,
    adjl
  );
  const dead = xavEnvDeadFix(lams, rev, xavListFold(
    ((acc, l) => {
      return mapPut(acc, l, true);
    }),
    new Map(),
    lams
  ), al_wrap((xavListLen(lams) + 1n)));
  const seeds = xavListFold(
    ((acc, c) => {
      if ((readers.has(head(c)) || dead.has(head(c)))) {
        return acc;
      } else {
        return cons(head(c), acc);
      }
    }),
    null,
    adjl
  );
  const g = xavEnvGround(seeds, adj, xavListFold(
    ((acc, l) => {
      return mapPut(acc, l, true);
    }),
    new Map(),
    seeds
  ));
  return xavListFold(
    ((acc, c) => {
      const fn = head(c);
      if ((!readers.has(fn))) {
        return acc;
      } else if ((al_truthy(xavAmirTopEntryLblP(fn)) ||
        al_truthy(xavEnvExtEntryP(fn)) ||
        ((!g.has(fn)) && (!dead.has(fn))))) {
        return mapPut(acc, fn, true);
      } else if ((al_truthy(xavAmirUserNsP(fn, "xfn_")) && (!(al_truthy(xavAmirUserNsP(fn, "xfn_lam_")))))) {
        return mapPut(acc, fn, sym("wp-top"));
      } else {
        return acc;
      }
    }),
    new Map(),
    adjl
  );
}

/**
 * True when `lbl` names a static closure record of the user namespace (`xclo_*` / `xclo:*`, bare or behind an object
 * prefix, xav-amir-user-ns-p).
 */
/** @returns {boolean} */
function xavScloLblP(lbl) {
  return (stringp(lbl) ? al_or(xavAmirUserNsP(lbl, "xclo_"), () => xavAmirUserNsP(lbl, "xclo:")) : null);
}

/**
 * Index `k` of the `<digits>` that end `lbl` at `n` when its rest from `i` is `lam_t_<digits>` or
 * `lam_f<digits>_<digits>` (a lifted-lambda record), else -1.
 */
// local
/** @param {string} lbl @param {bigint} i @param {bigint} n @returns {bigint} */
function xavScloLamIdx(lbl, i, n) {
  if ((!((al_wrap((i + 5n)) < n) && al_truthy(stringEqAt(lbl, i, "lam_"))))) {
    return -1n;
  } else if (al_truthy(stringEqAt(lbl, al_wrap((i + 4n)), "t_"))) {
    const k = al_wrap((i + 6n));
    if (((k < n) && (xavAmirDigitEnd(lbl, k, n) === n))) {
      return k;
    } else {
      return -1n;
    }
  } else if (al_truthy(stringEqAt(lbl, al_wrap((i + 4n)), "f"))) {
    const e = xavAmirDigitEnd(lbl, al_wrap((i + 5n)), n);
    if (((e > al_wrap((i + 5n))) &&
      (al_wrap((e + 1n)) < n) &&
      (al_at(lbl, e) === 95n) &&
      (xavAmirDigitEnd(lbl, al_wrap((e + 1n)), n) === n))) {
      return al_wrap((e + 1n));
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/**
 * Function labels static closure record `lbl` may hold under the compiler's naming (the lambda body and, for an
 * `xclo_lam_*` record, also the plain `xfn_lam_*` reading, so either spelling is checked), or nil when `lbl` is no
 * static closure record (xav-sclo-lbl-p).
 */
/** @returns {readonly unknown[]} */
function xavScloCodeLbls(lbl) {
  if ((!al_truthy(xavScloLblP(lbl)))) {
    return null;
  } else {
    const p = xavAmirObjpfxLen(lbl);
    const n = al_len(lbl);
    const pf = al_sub(lbl, 0n, p);
    const rest = al_sub(lbl, al_wrap((p + 5n)), n);
    if (al_truthy(stringEqAt(lbl, p, "xclo:"))) {
      return [(pf + "xfn:" + rest)];
    } else {
      const k = xavScloLamIdx(lbl, al_wrap((p + 5n)), n);
      const direct = (pf + "xfn_" + rest);
      if ((k < 0n)) {
        return [direct];
      } else {
        return [(pf + "xfn_lam_" + al_sub(lbl, k, n)), direct];
      }
    }
  }
}

/** First label of `ls` in `m`, or nil. */
// local
function xavScloFirstIn(ls, m) {
  if ((ls === null)) {
    return null;
  } else if (m.has(head(ls))) {
    return head(ls);
  } else {
    return xavScloFirstIn(tail(ls), m);
  }
}

/**
 * True when static closure record `lbl` must hold a function of the dump itself: any lambda record (`<pfx>xclo_lam_*`,
 * since the entire lambda namespace is private to its unit and never externally callable) or an unprefixed `xclo_*`
 * record. Exact complement of xav-env-ext-entry-p on user static closure records: only non-lambda `<pfx>xclo_*` or
 * exported `xclo:` records may name code outside the dump in Tier A.
 */
// local
/** @param {string} lbl @returns {boolean} */
function xavScloSameUnitP(lbl) {
  const p = xavAmirObjpfxLen(lbl);
  return (
    al_truthy(stringEqAt(lbl, p, "xclo_"))
      ? ((p === 0n) ? true : stringEqAt(lbl, p, "xclo_lam_"))
      : null
  );
}

/**
 * Why the dump may not materialize static closure record `lbl`, or nil: its function (xav-sclo-code-lbls) reads the
 * closure environment register `env` on entry (`readers`), or it is none of the dump's functions `fns` while the record
 * is a same-unit one (xav-sclo-same-unit-p) or Tier B (`strict-p`) is on. In Tier A a top-level record of another unit
 * names an externally callable entry (xav-env-ext-entry-p), which that unit forbids from reading the environment.
 */
/** @param {XaiStrSet} readers @param {string} env @param {boolean} strictP @returns {(string | null)} */
function xavScloErr(lbl, fns, readers, env, strictP) {
  const cs = xavScloCodeLbls(lbl);
  const rd = xavScloFirstIn(cs, readers);
  if ((cs === null)) {
    return null;
  } else if ((!(rd === null))) {
    return ("static closure record " + lbl + " materialized for " + rd + ", which reads " + env + " as its closure environment (its captured slots lie past the 0-capture static record)");
  } else if (((xavScloFirstIn(cs, fns) === null) && (al_truthy(strictP) || al_truthy(xavScloSameUnitP(lbl))))) {
    return ("static closure record " + lbl + " of a function this dump does not define");
  } else {
    return null;
  }
}

/**
 * First refusal (xav-sclo-err) among the static closure labels `ls` (a function's lea-rip `(idx . lbl)` records when
 * `pairs`, else its AArch64 transfer and `adr-lbl` targets, of which only static closure records count), or nil.
 */
// local
/** @param {readonly unknown[]} ls @param {boolean} pairs @param {XaiStrSet} readers @param {string} env @param {boolean} strictP @returns {(string | null)} */
function xavScloFirstErr(ls, pairs, fns, readers, env, strictP) {
  if ((ls === null)) {
    return null;
  } else {
    const l = (al_truthy(pairs) ? tail(head(ls)) : head(ls));
    const e = (
      (stringp(l) && (stringFind(l, "xclo", 0n) >= 0n))
        ? xavScloErr(l, fns, readers, env, strictP)
        : null
    );
    if ((e === null)) {
      return xavScloFirstErr(tail(ls), pairs, fns, readers, env, strictP);
    } else if (al_truthy(pairs)) {
      return ("@" + al_str(head(head(ls))) + ": " + e);
    } else {
      return (": " + e);
    }
  }
}

/**
 * Environment roots `roots` (xav-env-ungrounded) plus every function of `refs` (`(fn . labels)` pairs, see
 * xav-sclo-first-err) that materializes a refused static closure record, mapped to its diagnostic suffix; a function
 * already rejected as a root keeps that diagnostic (xav-amir-verify-fn, xav-a64-verify-fns-loop report both after
 * the function's own body verifies).
 */
/** @param {readonly unknown[]} refs @param {boolean} pairs @param {XaiStrSet} readers @param {string} env @param {boolean} strictP @returns {ReadonlyMap<unknown, unknown>} */
function xavScloRoots(refs, pairs, fns, readers, env, strictP, roots) {
  if ((refs === null)) {
    return roots;
  } else {
    const fn = head(head(refs));
    const e = (roots.has(fn) ? null : xavScloFirstErr(tail(head(refs)), pairs, fns, readers, env, strictP));
    return xavScloRoots(tail(refs), pairs, fns, readers, env, strictP, ((e === null) ? roots : mapPut(roots, fn, e)));
  }
}

/**
 * Module-wide Analysis 1 bounds check fused with the inter-procedural summaries of a dump whose shape and labels
 * passed (xav-amir-dump-pre; `llmaps` its local label maps, `bx` = `(fn-entries code-lbls strict-p)`): (values berr
 * fn-amasks fn-mv-min icache env-callers env-roots), berr nil or the first bounds error (then no summary is used),
 * `icache` each function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice,
 * `env-callers` (xav-amir-env-callers) and `env-roots` the r10 readers with no verified producer (xav-env-ungrounded,
 * value t) plus the functions materializing a refused static closure record (xav-sclo-roots, value its diagnostic).
 */
/** @param {readonly unknown[]} fents @param {readonly unknown[]} llmaps @param {readonly unknown[]} bx @returns {[(string | null), XaiStrIntMap, XaiStrIntMap, ReadonlyMap<unknown, unknown>, XaiStrSet, ReadonlyMap<unknown, unknown>]} */
function xavAmirComputeInterproc(fents, llmaps, bx) {
  const [berr, masks0, cfgs, mvmap, edges, icache, xrefs] = xavAmirInterprocInit(fents, llmaps, bx, xavAmirArgMasksSeed(fents, new Map()), null, new Map(), null, new Map(), null);
  if ((!(berr === null))) {
    return [berr, new Map(), new Map(), new Map(), new Map(), new Map()];
  } else {
    const nf = xavListLen(fents);
    const masks = (
      (cfgs === null)
        ? masks0
        : xavAmirArgMasksFix(cfgs, masks0, al_wrap((2n + al_wrap((16n * nf)))))
    );
    const readers = xavAmirR10Readers(fents, masks, new Map());
    return [null, masks, ((edges === null) ? mvmap : xavAmirMvMinFix(edges, mvmap, al_wrap((2n + al_wrap((3n * nf)))))), icache, xavAmirEnvCallers(xrefs, masks, new Map()), xavScloRoots(xavAmirScloRefs(xrefs, null), true, masks, readers, "r10", nth(2n, bx), xavEnvUngrounded(xavAmirEnvAdjl(fents, xavAmirXrefsMap(xrefs, new Map()), null), readers))];
  }
}

/** `(fn . crefs)` pairs of the functions of `xrefs` (`(fn callees erefs crefs)`) that materialize static closure records. */
// local
/** @param {readonly unknown[]} xrefs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavAmirScloRefs(xrefs, acc) {
  if ((xrefs === null)) {
    return acc;
  } else {
    const x = head(xrefs);
    return xavAmirScloRefs(tail(xrefs), ((nth(3n, x) === null) ? acc : cons(cons(nth(0n, x), reverse(nth(3n, x))), acc)));
  }
}

/**
 * True when transfer target `lbl` is a function of the dump that reads x9 on entry: fn-entries holds the key
 * newline + `lbl` (xav-a64-env-cfgs; no function label starts with a newline, and a stray key could only add checks).
 * Only a function entry of the dump can carry the mark, so other labels skip building the key.
 */
// local
/** @param {XaiStrSet} env @returns {boolean} */
function xavA64EnvFnP(lbl, env) {
  return (stringp(lbl) && (al_bool(env.has(lbl)) && al_bool(env.has(("\n" + lbl)))));
}

/**
 * True when `ins` may read GPR x9: as a value operand (xav-a64-gpr-val-read-mask), a memory base or index register, or
 * by a direct transfer to a function of `env` that reads x9 on entry.
 */
// local
/** @param {readonly unknown[]} ins @param {XaiStrSet} env @returns {boolean} */
function xavA64X9ReadP(ins, env) {
  const op = head(ins);
  return (
    (!((xavA64GprValReadMask(ins) & 512n) === 0n))
      ? true
      : (() => {
        switch (op) {
          case sym("ldr-x"):
          case sym("ldr-w"):
          case sym("ldrsw-x"):
          case sym("ldr-h"):
          case sym("ldrsh-x"):
          case sym("ldr-b"):
          case sym("ldrsb-x"):
          case sym("ldr-d"):
          case sym("ldr-s"):
          case sym("ldr-q"):
          case sym("ldur-x"):
          case sym("ldur-w"):
          case sym("ldursw-x"):
          case sym("ldur-h"):
          case sym("ldursh-x"):
          case sym("ldur-b"):
          case sym("ldursb-x"):
          case sym("ldur-d"):
          case sym("ldur-s"):
          case sym("ldur-q"):
          case sym("ldar-x"):
          case sym("ldar-w"):
          case sym("ldar-h"):
          case sym("ldar-b"):
          case sym("ldaxr-x"):
          case sym("ldaxr-w"):
          case sym("ldaxr-h"):
          case sym("ldaxr-b"):
          case sym("str-x"):
          case sym("str-w"):
          case sym("str-h"):
          case sym("str-b"):
          case sym("str-d"):
          case sym("str-s"):
          case sym("str-q"):
          case sym("stur-x"):
          case sym("stur-w"):
          case sym("stur-h"):
          case sym("stur-b"):
          case sym("stur-d"):
          case sym("stur-s"):
          case sym("stur-q"):
          case sym("stlr-x"):
          case sym("stlr-w"):
          case sym("stlr-h"):
          case sym("stlr-b"):
          {
            return al_equal(xavI2(ins), 9n);
          }
          case sym("ldr-rx"):
          case sym("ldr-rw"):
          case sym("ldrsw-rx"):
          case sym("ldr-rh"):
          case sym("ldrsh-rx"):
          case sym("ldr-rb"):
          case sym("ldrsb-rx"):
          case sym("ldr-rd"):
          case sym("ldr-rs"):
          case sym("ldr-rq"):
          case sym("str-rx"):
          case sym("str-rw"):
          case sym("str-rh"):
          case sym("str-rb"):
          case sym("str-rd"):
          case sym("str-rs"):
          case sym("str-rq"):
          {
            return (al_equal(xavI2(ins), 9n) || al_equal(xavI3(ins), 9n));
          }
          case sym("stp-pre"):
          case sym("stp-off"):
          case sym("stp-d-off"):
          case sym("stp-q-off"):
          case sym("ldp-post"):
          case sym("ldp-off"):
          case sym("ldp-d-off"):
          case sym("ldp-q-off"):
          case sym("stlxr-x"):
          case sym("stlxr-w"):
          case sym("stlxr-h"):
          case sym("stlxr-b"):
          case sym("casal-x"):
          case sym("casal-w"):
          case sym("casal-h"):
          case sym("casal-b"):
          case sym("ldaddal-x"):
          case sym("ldaddal-w"):
          case sym("ldaddal-h"):
          case sym("ldaddal-b"):
          case sym("swpal-x"):
          case sym("swpal-w"):
          case sym("swpal-h"):
          case sym("swpal-b"):
          case sym("ldsetal-x"):
          case sym("ldsetal-w"):
          case sym("ldclral-x"):
          case sym("ldclral-w"):
          {
            return al_equal(xavI3(ins), 9n);
          }
          case sym("b"):
          case sym("bl"):
          {
            return xavA64EnvFnP(xavI1(ins), env);
          }
          case sym("bcond"):
          case sym("cbz"):
          case sym("cbnz"):
          {
            return xavA64EnvFnP(xavI2(ins), env);
          }
          case sym("tbz"):
          case sym("tbnz"):
          {
            return xavA64EnvFnP(xavI3(ins), env);
          }
          default:
          {
            return null;
          }
        }
      })()
  );
}

/**
 * Frame slot (x29-relative byte offset, at least -4096) a store `ins` spills x9 into (`stur-x 9 29 off`, or x9 in an
 * `stp-off` pair through x29), else -1000000: a spill the same block restores untouched (xav-a64-x9-restored-p) only
 * saves x9 around a call (the compiler's slow-path allocation spills) and reads no environment.
 */
// local
/** @param {readonly unknown[]} ins @returns {bigint} */
function xavA64X9SpillSlot(ins) {
  const op = head(ins);
  if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
    al_equal(xavI1(ins), 9n) &&
    al_equal(xavI2(ins), 29n) &&
    al_truthy(fixnump(xavI3(ins))))) {
    return xavI3(ins);
  } else if ((al_eq(op, sym("stp-off")) &&
    al_equal(xavI3(ins), 29n) &&
    al_truthy(fixnump(xavI4(ins))) &&
    (!(al_equal(xavI1(ins), xavI2(ins)))))) {
    if (al_equal(xavI1(ins), 9n)) {
      return al_wrap((8n * xavI4(ins)));
    } else if (al_equal(xavI2(ins), 9n)) {
      return al_wrap((al_wrap((8n * xavI4(ins))) + 8n));
    } else {
      return -1000000n;
    }
  } else {
    return -1000000n;
  }
}

/**
 * Frame byte range `(lo . hi)` accessed through x29 by a 64-bit or pair load/store `ins` (`nil` for any other op):
 * used by xav-a64-x9-restore-idx to verify that nothing between an x9 save and its reload aliases or reads `slot`.
 */
// local
/** @param {readonly unknown[]} ins */
function xavA64X29SlotRange(ins) {
  const op = head(ins);
  if (((al_eq(op, sym("ldur-x")) ||
      al_eq(op, sym("ldr-x")) ||
      al_eq(op, sym("ldur-d")) ||
      al_eq(op, sym("ldr-d")) ||
      al_eq(op, sym("stur-x")) ||
      al_eq(op, sym("str-x")) ||
      al_eq(op, sym("stur-d")) ||
      al_eq(op, sym("str-d"))) &&
    al_equal(xavI2(ins), 29n) &&
    al_truthy(fixnump(xavI3(ins))))) {
    return cons(xavI3(ins), al_wrap((xavI3(ins) + 8n)));
  } else if (((al_eq(op, sym("ldp-off")) ||
      al_eq(op, sym("ldp-d-off")) ||
      al_eq(op, sym("stp-off")) ||
      al_eq(op, sym("stp-d-off"))) &&
    al_equal(xavI3(ins), 29n) &&
    al_truthy(fixnump(xavI4(ins))))) {
    const lo = al_wrap((8n * xavI4(ins)));
    return cons(lo, al_wrap((lo + 16n)));
  } else {
    return null;
  }
}

/**
 * True when `ins` is any AArch64 memory load or store instruction (other than the safe x29 64-bit/pair forms checked
 * separately): rejecting all other memory ops inside an x9 save/reload window blocks partial-width loads/stores and
 * pre-aliased-base reads of `slot`.
 */
// local
/** @param {readonly unknown[]} ins @returns {boolean} */
function xavA64AnyMemP(ins) {
  switch (head(ins)) {
    case sym("ldr-x"):
    case sym("ldr-w"):
    case sym("ldrsw-x"):
    case sym("ldr-h"):
    case sym("ldrsh-x"):
    case sym("ldr-b"):
    case sym("ldrsb-x"):
    case sym("ldr-d"):
    case sym("ldr-s"):
    case sym("ldr-q"):
    case sym("ldur-x"):
    case sym("ldur-w"):
    case sym("ldursw-x"):
    case sym("ldur-h"):
    case sym("ldursh-x"):
    case sym("ldur-b"):
    case sym("ldursb-x"):
    case sym("ldur-d"):
    case sym("ldur-s"):
    case sym("ldur-q"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("ldp-post"):
    case sym("ldp-off"):
    case sym("ldp-d-off"):
    case sym("ldp-q-off"):
    case sym("str-x"):
    case sym("str-w"):
    case sym("str-h"):
    case sym("str-b"):
    case sym("str-d"):
    case sym("str-s"):
    case sym("str-q"):
    case sym("stur-x"):
    case sym("stur-w"):
    case sym("stur-h"):
    case sym("stur-b"):
    case sym("stur-d"):
    case sym("stur-s"):
    case sym("stur-q"):
    case sym("str-rx"):
    case sym("str-rw"):
    case sym("str-rh"):
    case sym("str-rb"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    case sym("stp-pre"):
    case sym("stp-off"):
    case sym("stp-d-off"):
    case sym("stp-q-off"):
    case sym("ldar-x"):
    case sym("ldar-w"):
    case sym("ldar-h"):
    case sym("ldar-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    case sym("stlr-x"):
    case sym("stlr-w"):
    case sym("stlr-h"):
    case sym("stlr-b"):
    case sym("stlxr-x"):
    case sym("stlxr-w"):
    case sym("stlxr-h"):
    case sym("stlxr-b"):
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    case sym("ldaddal-x"):
    case sym("ldaddal-w"):
    case sym("ldaddal-h"):
    case sym("ldaddal-b"):
    case sym("swpal-x"):
    case sym("swpal-w"):
    case sym("swpal-h"):
    case sym("swpal-b"):
    case sym("ldsetal-x"):
    case sym("ldsetal-w"):
    case sym("ldclral-x"):
    case sym("ldclral-w"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Instruction index in `imap[i..e)` of the matching reload of x9 from frame slot `slot` (x29-relative), or -1 when
 * not cleanly restored: rejects any overlapping x29 load/store, any other memory op (blocking partial-width and
 * aliased-x29 accesses to `slot`), any x9 read, any x29 write/alias, rt_tail_guard, or control-flow op in between.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} e @param {bigint} slot @param {XaiStrSet} env @returns {bigint} */
function xavA64X9RestoreIdx(imap, i, e, slot, env) {
  if ((i >= e)) {
    return -1n;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const rng = xavA64X29SlotRange(ins);
    const lo = (pairp(rng) ? head(rng) : -1000000n);
    const hi = (pairp(rng) ? tail(rng) : -1000000n);
    if (((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) &&
      al_equal(xavI1(ins), 9n) &&
      (lo === slot))) {
      return i;
    } else if ((al_eq(op, sym("ldp-off")) &&
      al_equal(xavI1(ins), 9n) &&
      (!(al_equal(xavI2(ins), 9n))) &&
      (lo === slot))) {
      return i;
    } else if ((al_eq(op, sym("ldp-off")) &&
      al_equal(xavI2(ins), 9n) &&
      (!(al_equal(xavI1(ins), 9n))) &&
      (al_wrap((lo + 8n)) === slot))) {
      return i;
    } else if ((pairp(rng) && (lo < al_wrap((slot + 8n))) && (hi > slot))) {
      return -1n;
    } else if (((!pairp(rng)) && al_truthy(xavA64AnyMemP(ins)))) {
      return -1n;
    } else if (((!pairp(rng)) && (!((xavA64GprValReadMask(ins) & xavBit(29n)) === 0n)))) {
      return -1n;
    } else if (al_truthy(xavA64X9ReadP(ins, env))) {
      return -1n;
    } else if ((al_eq(op, sym("adr-lbl")) && al_equal(xavI1(ins), 10n))) {
      return -1n;
    } else if (((al_eq(op, sym("b")) || al_eq(op, sym("bl"))) && al_equal(xavI1(ins), "rt_tail_guard"))) {
      return -1n;
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(29n)) === 0n))) {
      return -1n;
    } else if ((al_eq(op, sym("lbl")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("br")) ||
      al_eq(op, sym("ret")) ||
      al_eq(op, sym("bcond")) ||
      al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")))) {
      return -1n;
    } else {
      return xavA64X9RestoreIdx(imap, al_wrap((i + 1n)), e, slot, env);
    }
  }
}

/**
 * True when instruction `ins` may matter to the x9 liveness of xav-a64-x9-blk-eff: it names register 9 or 10 in some
 * operand (every explicit GPR read, write, spill and `adr-lbl x10` does), or it is a call (bl / blr clobber x9 and
 * x10 implicitly) or a branch whose target may read x9. Any other instruction neither reads nor writes x9 or x10.
 */
// local
/** @param {readonly unknown[]} ins @returns {boolean} */
function xavA64X9CandP(ins) {
  switch (head(ins)) {
    case sym("b"):
    case sym("bl"):
    case sym("blr"):
    case sym("br"):
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("tbz"):
    case sym("tbnz"):
    {
      return true;
    }
    default:
    {
      return xavA64Names910P(tail(ins));
    }
  }
}

/** True when some element of operand list `xs` is the register number 9 or 10. */
// local
/** @returns {boolean} */
function xavA64Names910P(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if ((al_eq(head(xs), 9n) || al_eq(head(xs), 10n))) {
    return true;
  } else {
    return xavA64Names910P(tail(xs));
  }
}

/**
 * x9 effect of the instructions `imap[i..e)` of a block: 1 when one may read the x9 the block was entered with
 * (xav-a64-x9-read-p, or a rt_tail_guard transfer while x10 holds a same-block `adr-lbl` of an x9 reader, `x10e`),
 * 2 when x9 is overwritten first, 0 when neither; a frame spill of x9 cleanly restored in the same block is treated
 * as a pass-through (jumping past the matching reload so any subsequent read of x9 is still detected).
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} e @param {XaiStrSet} env @param {boolean} x10e @returns {bigint} */
function xavA64X9BlkEff(imap, i, e, env, x10e) {
  if ((i >= e)) {
    return 0n;
  } else if ((!(al_truthy(xavA64X9CandP(al_at(imap, i)))))) {
    return xavA64X9BlkEff(imap, al_wrap((i + 1n)), e, env, x10e);
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const wm = xavA64GprWriteMask(ins);
    const sl = xavA64X9SpillSlot(ins);
    const ri = ((sl >= -4096n) ? xavA64X9RestoreIdx(imap, al_wrap((i + 1n)), e, sl, env) : -1n);
    if ((ri >= 0n)) {
      return xavA64X9BlkEff(imap, al_wrap((ri + 1n)), e, env, x10e);
    } else if ((al_truthy(xavA64X9ReadP(ins, env)) ||
      (al_truthy(x10e) &&
        (al_eq(op, sym("b")) || al_eq(op, sym("bl"))) &&
        al_equal(xavI1(ins), "rt_tail_guard")))) {
      return 1n;
    } else if ((!((wm & 512n) === 0n))) {
      return 2n;
    } else {
      return xavA64X9BlkEff(imap, al_wrap((i + 1n)), e, env, ((al_eq(op, sym("adr-lbl")) && al_equal(xavI1(ins), 10n)) ? xavA64EnvFnP(xavI2(ins), env) : ((!((wm & 1024n) === 0n)) ? null : x10e)));
    }
  }
}

/**
 * CFG successors of block `b` (of `nb`, `bmap` holding `(s . e)` ranges) for the x9 liveness pre-pass: its local branch
 * targets and fallthrough, the jump-table arms `jt` after a `br` (a `br` outside a verified dispatch leaves the
 * function), and the address-taken blocks `addr` (catch handlers, entered by the unwinder from any throw point).
 */
// local
/** @param {readonly unknown[]} imap @param {readonly unknown[]} bmap @param {bigint} b @param {bigint} nb @param {XaiStrIntMap} l2b @param {readonly unknown[]} addr @param {readonly unknown[]} jt @returns {readonly unknown[]} */
function xavA64X9Succs(imap, bmap, b, nb, l2b, addr, jt) {
  const ins = al_at(imap, al_wrap((tail(al_at(bmap, b)) - 1n)));
  const op = head(ins);
  const tl = (() => {
    switch (op) {
      case sym("b"):
      {
        return xavI1(ins);
      }
      case sym("bcond"):
      case sym("cbz"):
      case sym("cbnz"):
      {
        return xavI2(ins);
      }
      case sym("tbz"):
      case sym("tbnz"):
      {
        return xavI3(ins);
      }
      default:
      {
        return null;
      }
    }
  })();
  const tb = (((!(tl === null)) && l2b.has(xavLblKey(tl))) ? [(l2b.get(xavLblKey(tl)) ?? null)] : null);
  const fall = ((al_wrap((b + 1n)) < nb) ? [al_wrap((b + 1n))] : null);
  return append(
    addr,
    (() => {
      switch (op) {
        case sym("b"):
        {
          return tb;
        }
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        {
          return append(tb, fall);
        }
        case sym("br"):
        {
          return jt;
        }
        case sym("ret"):
        case sym("brk"):
        {
          return null;
        }
        default:
        {
          return fall;
        }
      }
    })()
  );
}

/** Blocks of the jump-table arm labels of the function's table metadata `jtbls` (`(xjtbl_* lbl ...)` lists). */
// local
/** @param {XaiStrIntMap} l2b @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavA64JtBlks(jtbls, l2b, acc) {
  if ((!pairp(jtbls))) {
    return acc;
  } else {
    return xavA64JtBlks(tail(jtbls), l2b, (
      pairp(head(jtbls))
        ? xavListFold(
          ((a, l) => {
            if (l2b.has(xavLblKey(l))) {
              return cons((l2b.get(xavLblKey(l)) ?? null), a);
            } else {
              return a;
            }
          }),
          acc,
          tail(head(jtbls))
        )
        : acc
    ));
  }
}

/**
 * One backward pass of the x9 liveness of a function: the blocks from `b` down to 0 joining `live` (a set), returning
 * `(values live changed)`.
 */
// local
/** @param {readonly unknown[]} cfg @param {bigint} b @param {XaiStrSet} env @param {XaiIntSet} live @param {boolean} changed @returns {[XaiIntSet, boolean]} */
function xavA64X9Pass(cfg, b, env, live, changed) {
  if ((b < 0n)) {
    return [live, changed];
  } else {
    const imap = nth(0n, cfg);
    const bmap = nth(1n, cfg);
    const nb = nth(2n, cfg);
    const l2b = nth(3n, cfg);
    const addr = nth(4n, cfg);
    const jt = nth(5n, cfg);
    const eff = (live.has(b) ? 3n : xavA64X9BlkEff(imap, head(al_at(bmap, b)), tail(al_at(bmap, b)), env, null));
    const on = (
      (eff === 1n)
        ? true
        : (
          (eff === 0n)
            ? xavListFold(
              ((acc, sb) => {
                return (al_truthy(acc) ? acc : al_bool(live.has(sb)));
              }),
              null,
              xavA64X9Succs(imap, bmap, b, nb, l2b, addr, jt)
            )
            : null
        )
    );
    if (((!(eff === 3n)) && al_truthy(on))) {
      return xavA64X9Pass(cfg, al_wrap((b - 1n)), env, mapPut(live, b, true), true);
    } else {
      return xavA64X9Pass(cfg, al_wrap((b - 1n)), env, live, changed);
    }
  }
}

/**
 * True when the function of `cfg` (xav-a64-x9-cfg) may read the x9 it was entered with on some path (backward passes
 * until no block changes; a pass budget `k` that runs out answers t, fail closed).
 */
// local
/** @param {readonly unknown[]} cfg @param {XaiStrSet} env @param {XaiIntSet} live @param {bigint} k @returns {boolean} */
function xavA64X9LiveInP(cfg, env, live, k) {
  const [nlive, ch] = xavA64X9Pass(cfg, al_wrap((nth(2n, cfg) - 1n)), env, live, null);
  if (nlive.has(0n)) {
    return true;
  } else if ((!al_truthy(ch))) {
    return null;
  } else if ((k > 0n)) {
    return xavA64X9LiveInP(cfg, env, nlive, al_wrap((k - 1n)));
  } else {
    return true;
  }
}

/**
 * Liveness CFG `(imap bmap nb l2b addr jt tgts llbls scl)` of the function entry `fe`, or nil when it is malformed or
 * fails the operand pre-check (xav-a64-verify-fn rejects it then); `tgts` the labels its transfers and `adr-lbl`s name
 * and `scl` the static closure records its `adr-lbl`s name (xav-a64-addr-tgts), and the whole CFG is reused by
 * xav-a64-verify-fn instead of indexing the function twice.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64X9Cfg(fe) {
  if ((!(pairp(fe) && (xavListLen(fe) >= 5n) && stringp(nth(0n, fe)) && pairp(nth(4n, fe))))) {
    return null;
  } else {
    const insts = nth(4n, fe);
    const imap = vec(...insts);
    const n = al_len(imap);
    if ((!(al_equal(xavA64PrecheckLoop(imap, 0n, n, null, nth(0n, fe)), "")))) {
      return null;
    } else {
      const ix = xavA64IndexLoop(insts, 0n, 0n, 0n, null, null, new Map(), new Map());
      const bmap = vec(...(nth(0n, ix)));
      const l2b = nth(1n, ix);
      const [addr, tgts, scl] = xavA64AddrTgts(imap, 0n, n, l2b, nth(0n, fe), null, null, null);
      return [
        imap,
        bmap,
        al_len(bmap),
        l2b,
        addr,
        xavA64JtBlks(((xavListLen(fe) >= 6n) ? nth(5n, fe) : null), l2b, null),
        tgts,
        nth(2n, ix),
        reverse(scl)
      ];
    }
  }
}

/**
 * One walk over `imap[i..n)` (function `fn`): (values addr tgts scl), `addr` the blocks of the local labels that
 * `adr-lbl` / `adr-lbl-add` take the address of (catch handlers, xav-a64-x9-succs), `tgts` the labels other than `fn`
 * that the transfers (b, bl, b.cond, cbz/cbnz, tbz/tbnz) and `adr-lbl`s name: the functions whose x9 summary can change
 * this function's (its callees and rt_tail_guard targets), and the references that give a function a verified caller
 * (xav-a64-env-roots), and `scl` the static closure records (`xclo_*` / `xclo:*`) the `adr-lbl`s name (xav-sclo-roots).
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {XaiStrIntMap} l2b @param {string} fn @param {readonly unknown[]} addr @param {readonly unknown[]} tgts @param {readonly unknown[]} scl */
function xavA64AddrTgts(imap, i, n, l2b, fn, addr, tgts, scl) {
  if ((i >= n)) {
    return [addr, tgts, scl];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const l = (() => {
      switch (op) {
        case sym("b"):
        case sym("bl"):
        {
          return xavI1(ins);
        }
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("adr-lbl"):
        case sym("adr-lbl-add"):
        {
          return xavI2(ins);
        }
        case sym("tbz"):
        case sym("tbnz"):
        {
          return xavI3(ins);
        }
        default:
        {
          return null;
        }
      }
    })();
    const adr = (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add")));
    return xavA64AddrTgts(imap, al_wrap((i + 1n)), n, l2b, fn, ((al_truthy(adr) && l2b.has(xavLblKey(l))) ? cons((l2b.get(xavLblKey(l)) ?? null), addr) : addr), ((stringp(l) && (!(al_equal(l, fn)))) ? cons(l, tgts) : tgts), ((al_truthy(adr) && stringp(l) && (stringFind(l, "xclo", 0n) >= 0n)) ? cons(l, scl) : scl));
  }
}

/** True when some label of `ts` is in `fresh` (the functions the previous round marked). */
// local
/** @param {readonly unknown[]} ts @param {XaiStrSet} fresh @returns {boolean} */
function xavA64AnyFreshP(ts, fresh) {
  if ((ts === null)) {
    return null;
  } else if (fresh.has(head(ts))) {
    return true;
  } else {
    return xavA64AnyFreshP(tail(ts), fresh);
  }
}

/**
 * One round of the inter-procedural x9 summary: mark in `env` (xav-a64-env-fn-p) every function of `cfgs` (`(name . cfg)` pairs)
 * that reads x9 on entry, transfers to such a function included; `(values env added)`. Only the first round (`fresh`
 * nil) evaluates every function: a later one re-evaluates only a function naming one that the previous round added
 * (`fresh`), since nothing else its liveness reads has changed.
 */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrSet} env @param {unknown} fresh @param {XaiStrSet} added @returns {[XaiStrSet, XaiStrSet]} */
function xavA64EnvRound(cfgs, env, fresh, added) {
  if ((cfgs === null)) {
    return [env, added];
  } else {
    const nm = head(head(cfgs));
    const cfg = tail(head(cfgs));
    if (((cfg === null) ||
      al_truthy(xavA64EnvFnP(nm, env)) ||
      ((!(fresh === null)) && (!(al_truthy(xavA64AnyFreshP(nth(6n, cfg), fresh))))) ||
      (!(al_truthy(xavA64X9LiveInP(cfg, env, new Map(), al_wrap((nth(2n, cfg) + 2n)))))))) {
      return xavA64EnvRound(tail(cfgs), env, fresh, added);
    } else {
      return xavA64EnvRound(tail(cfgs), mapPut(env, ("\n" + nm), true), fresh, mapPut(added, nm, true));
    }
  }
}

/**
 * First round of the inter-procedural x9 summary fused with building the liveness CFGs, so each function's code is
 * walked while it is still cache-hot: (values cfgs env added), `cfgs` the `(name . cfg)` pairs (xav-a64-x9-cfg) of the
 * dump functions `fents`, `env` the function entries with every function found to read x9 on entry marked
 * (xav-a64-env-fn-p, as in xav-a64-env-round), and `added` the functions this round marked.
 */
/** @param {XaiStrSet} env @returns {[readonly unknown[], XaiStrSet, XaiStrSet]} */
function xavA64EnvCfgs(fents, env) {
  return xavA64EnvCfgsLoop((pairp(fents) ? fents : null), null, env, new Map());
}

/** Loop of xav-a64-env-cfgs over the remaining entries `fents`. */
// local
/** @param {readonly unknown[]} fents @param {readonly unknown[]} cfgs @param {XaiStrSet} env @param {XaiStrSet} added @returns {[readonly unknown[], XaiStrSet, XaiStrSet]} */
function xavA64EnvCfgsLoop(fents, cfgs, env, added) {
  if ((!pairp(fents))) {
    return [cfgs, env, added];
  } else {
    const fe = head(fents);
    const nm = (pairp(fe) ? head(fe) : null);
    const cfg = xavA64X9Cfg(fe);
    if ((pairp(cfg) &&
      stringp(nm) &&
      (!(al_truthy(xavA64EnvFnP(nm, env)))) &&
      al_truthy(xavA64X9LiveInP(cfg, env, new Map(), al_wrap((nth(2n, cfg) + 2n)))))) {
      return xavA64EnvCfgsLoop(tail(fents), cons(cons(nm, cfg), cfgs), mapPut(env, ("\n" + nm), true), mapPut(added, nm, true));
    } else {
      return xavA64EnvCfgsLoop(tail(fents), cons(cons(nm, cfg), cfgs), env, added);
    }
  }
}

/**
 * Environment readers of an AArch64 dump with no verified producer (xav-env-ungrounded over the liveness CFGs `cfgs`,
 * whose targets are the labels each function transfers to or takes the address of; `env` the x9 readers of
 * xav-a64-env-fix-rounds), value t, plus the functions whose `adr-lbl` / `adr-lbl-add` name a refused static closure
 * record (xav-sclo-roots over each CFG's `scl`, value its diagnostic), as on x86-64.
 */
/** @param {readonly unknown[]} cfgs @param {XaiStrSet} env @param {boolean} strictP @returns {ReadonlyMap<unknown, unknown>} */
function xavA64EnvRoots(cfgs, env, strictP) {
  const adjl = xavListFold(
    ((acc, c) => {
      return cons(cons(head(c), (pairp(tail(c)) ? nth(6n, tail(c)) : null)), acc);
    }),
    null,
    cfgs
  );
  const refs = xavListFold(
    ((acc, c) => {
      if ((pairp(tail(c)) && pairp(nth(8n, tail(c))))) {
        return cons(cons(head(c), nth(8n, tail(c))), acc);
      } else {
        return acc;
      }
    }),
    null,
    cfgs
  );
  const readers = xavListFold(
    ((acc, c) => {
      if (al_truthy(xavA64EnvFnP(head(c), env))) {
        return mapPut(acc, head(c), true);
      } else {
        return acc;
      }
    }),
    new Map(),
    cfgs
  );
  return xavScloRoots(refs, null, env, readers, "x9", strictP, xavEnvUngrounded(adjl, readers));
}

/**
 * Function entries `env` marked (xav-a64-env-fn-p) for each function of `cfgs` that reads x9 (its closure
 * environment) on entry, a least fixed point over direct and tail transfers: after the first round (xav-a64-env-cfgs),
 * iterate xav-a64-env-round from the functions `fresh` the previous round added until a round adds none or `k` rounds
 * ran. A function that loads through or computes from its entry x9 is found in the first round; a summary that has not
 * converged can only miss functions that merely forward x9 to a reader, whose own forwarding transfer then fails
 * xav-a64-sink-err, so it never accepts more.
 */
/** @param {readonly unknown[]} cfgs @param {XaiStrSet} env @param {bigint} k @returns {XaiStrSet} */
function xavA64EnvFixRounds(cfgs, env, fresh, k) {
  const [env2, added] = xavA64EnvRound(cfgs, env, fresh, new Map());
  if (((al_len(added) > 0n) && (k > 0n))) {
    return xavA64EnvFixRounds(cfgs, env2, added, al_wrap((k - 1n)));
  } else {
    return env2;
  }
}

