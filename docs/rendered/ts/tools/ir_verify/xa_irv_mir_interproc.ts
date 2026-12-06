// [Alien pure view (ts) | 31 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function mapDel(m: any, k: any): any { const out = new Map(m); out.delete(k); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six). */
// local
function xavAmirArityMask(n: bigint): bigint {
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
function xavAmirRtUseMask(tgt: string): bigint {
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
function xavAmirTgTarget(imap: XaiInstVec, i: bigint, rem: bigint): unknown {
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
 * `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments.
 * Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
 */
// local
function xavAmirCloArityMask(imap: XaiInstVec, i: bigint, treg: bigint): bigint {
  return xavAmirCloTgtScan(imap, i, 24n, treg);
}

/** Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard. */
// local
function xavAmirCloTgtScan(imap: XaiInstVec, i: bigint, rem: bigint, treg: bigint): bigint {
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
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI2(ins));
    } else {
      return 966n;
    }
  }
}

/**
 * Look backward for the arity guard `(2 r clo 12) (10 r K) (5|6 "ne" ...)` of closure register `clo`, following plain
 * `mov clo, src` copies to `src`; any other write to `clo`, a call or a label fails closed (966).
 */
// local
function xavAmirCloChkScan(imap: XaiInstVec, i: bigint, rem: bigint, clo: bigint): bigint {
  if (((i < 2n) || (rem < 0n))) {
    return 966n;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if (((op === 0n) || (op === 9n) || (op === 59n))) {
      return 966n;
    } else if ((((op === 5n) || (op === 6n)) && al_equal(xavI1(ins), "ne"))) {
      const cmp = al_at(imap, al_wrap((i - 1n)));
      const ld = al_at(imap, al_wrap((i - 2n)));
      if (((head(cmp) === 10n) &&
        (head(ld) === 2n) &&
        al_equal(xavI1(cmp), xavI1(ld)) &&
        al_equal(xavI2(ld), clo) &&
        al_equal(xavI3(ld), 12n) &&
        (!(al_equal(xavI1(ld), clo))) &&
        al_truthy(fixnump(xavI2(cmp))) &&
        (xavI2(cmp) >= 0n) &&
        (xavI2(cmp) <= 6n))) {
        return xavAmirArityMask(xavI2(cmp));
      } else {
        return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), clo);
      }
    } else if (((xavGprWriteSuperset(ins) & xavBitm(clo)) === 0n)) {
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), clo);
    } else if (((op === 1n) && al_equal(xavI1(ins), clo) && al_truthy(fixnump(xavI2(ins))))) {
      return xavAmirCloChkScan(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI2(ins));
    } else {
      return 966n;
    }
  }
}

/**
 * True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
 * pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
 */
// local
function xavAmirTrapLeafBlkP(imap: XaiInstVec, idx: bigint, end: bigint, sawTrap: boolean): boolean {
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
function xavAmirRetMvKLoop(imap: XaiInstVec, i: bigint, rem: bigint, has224: boolean, saw216: boolean, k: bigint): bigint {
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
function xavAmirXferArgUse(imap: XaiInstVec, ins: readonly unknown[], idx: bigint, isJtbl: boolean): [bigint, bigint, unknown] {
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
function xavAmirBlkArgSum(imap: XaiInstVec, idx: bigint, end: bigint, l2b: XaiStrIntMap, isJtbl: boolean, trapSucc: boolean, used: bigint, defd: bigint, callees: readonly unknown[]): unknown {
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
function xavAmirBlkArgXfer(imap: XaiInstVec, ins: readonly unknown[], idx: bigint, end: bigint, l2b: XaiStrIntMap, isJtbl: boolean, trapSucc: boolean, used: bigint, defd: bigint, callees: readonly unknown[], avail: bigint): unknown {
  const [rm, dm, callee] = xavAmirXferArgUse(imap, ins, idx, isJtbl);
  return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), (defd | (dm & 53199n)), ((callee === null) ? callees : cons(cons(callee, avail), callees)));
}

/**
 * xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
 * setcc, bsf/bsr or syscall) defines its destination.
 */
// local
function xavAmirBlkArgPlain(imap: XaiInstVec, ins: readonly unknown[], op: bigint, idx: bigint, end: bigint, l2b: XaiStrIntMap, isJtbl: boolean, trapSucc: boolean, used: bigint, defd: bigint, callees: readonly unknown[], avail: bigint): unknown {
  const [rm, wm, _xr, _xw] = xavAmirRwMasks(ins);
  const fullW = al_bool((!((op === 76n) || (op === 140n) || (op === 78n) || (op === 139n) || (op === 53n))));
  return xavAmirBlkArgSum(imap, al_wrap((idx + 1n)), end, l2b, isJtbl, trapSucc, (used | (rm & avail)), (al_truthy(fullW) ? (defd | (wm & 53199n)) : defd), callees);
}

/**
 * Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
 * whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
 * rejects its function anyway. Returns (values t acc acyclic), `acyclic` when every successor follows its block
 * (one backward pass then reaches the liveness fixed point).
 */
// local
function xavAmirFnArgBlks(b: bigint, nb: bigint, bmap: XaiBlkVec, imap: XaiInstVec, llist: readonly unknown[], l2b: XaiStrIntMap, fnName: string, hasJtbl: boolean, jtblMap: XaiJtblMap, acc: ReadonlyMap<bigint, unknown>, acyc: boolean): unknown {
  if ((b >= nb)) {
    return [true, acc, acyc];
  } else {
    const [succs, isJtbl, err, _dt] = xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap);
    if ((!(err === null))) {
      return xavAmirFnArgBlks(al_wrap((b + 1n)), nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap, mapPut(acc, b, [53199n, 0n, null, null]), acyc);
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
      return xavAmirFnArgBlks(al_wrap((b + 1n)), nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap, mapPut(acc, b, [u, d, succs, cs]), (al_truthy(acyc) ? xavAmirSuccsAfterP(succs, b) : null));
    }
  }
}

/** True when every successor block id in `succs` is greater than `b` (no back edge or self loop). */
// local
function xavAmirSuccsAfterP(succs: XaiIntList, b: bigint): boolean {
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
function xavAmirFnLiveIn(nb: bigint, bsum: ReadonlyMap<bigint, unknown>, masks: XaiStrIntMap, acyc: boolean): bigint {
  if (al_truthy(acyc)) {
    const [lin2, _chg] = xavAmirFnLivenessPass(al_wrap((nb - 1n)), bsum, masks, new Map(), null);
    return al_map_get_or(lin2, 0n, 0n);
  } else {
    return xavAmirFnLivenessFix(nb, bsum, masks, new Map(), al_wrap((24n + nb)));
  }
}

/** Union the live-in masks `lin` of successor blocks `succs`. */
// local
function xavAmirSuccLiveOr(succs: XaiIntList, lin: XaiIntIntMap, acc: bigint): bigint {
  if ((succs === null)) {
    return acc;
  } else {
    return xavAmirSuccLiveOr(tail(succs), lin, (acc | al_map_get_or(lin, head(succs), 0n)));
  }
}

/** Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list. */
// local
function xavAmirArgEdgesOr(cs: readonly unknown[], masks: XaiStrIntMap, acc: bigint): bigint {
  if ((cs === null)) {
    return acc;
  } else {
    const c = head(cs);
    return xavAmirArgEdgesOr(tail(cs), masks, (acc | (al_map_get_or(masks, head(c), 53199n) & tail(c))));
  }
}

/** One backward liveness pass over blocks `b` down to 0: (values lin changed). */
// local
function xavAmirFnLivenessPass(b: bigint, bsum: ReadonlyMap<bigint, unknown>, masks: XaiStrIntMap, lin: XaiIntIntMap, chg: boolean): unknown {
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
function xavAmirFnLivenessFix(nb: bigint, bsum: ReadonlyMap<bigint, unknown>, masks: XaiStrIntMap, lin: XaiIntIntMap, steps: bigint): bigint {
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
function xavAmirFnHasCalleesP(b: bigint, nb: bigint, bsum: ReadonlyMap<bigint, unknown>): boolean {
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
function xavAmirFnMvScan(imap: XaiInstVec, i: bigint, n: bigint, l2b: XaiStrIntMap, mink: bigint, tcallees: readonly unknown[]): unknown {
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
 * Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
 * its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`.
 */
// local
function xavAmirInterprocFn(fe: unknown, masks: XaiStrIntMap, cfgs: readonly unknown[], mvmap: XaiStrIntMap, edges: readonly unknown[], icache: ReadonlyMap<unknown, unknown>): unknown {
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
  const [okS, bsum, acyc] = xavAmirFnArgBlks(0n, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jmap, new Map(), true);
  const [mk, tcs] = xavAmirFnMvScan(imap, 0n, n, l2b, 5n, null);
  const m0 = (al_truthy(okS) ? xavAmirFnLiveIn(nb, bsum, masks, acyc) : 53199n);
  const initK = ((mk <= 1n) ? 1n : ((mk > 4n) ? ((tcs === null) ? 1n : 4n) : mk));
  return [mapPut(masks, fnName, m0), (
    (al_truthy(okS) && al_truthy(xavAmirFnHasCalleesP(0n, nb, bsum)))
      ? cons([fnName, nb, bsum, acyc], cfgs)
      : cfgs
  ), ((initK > 1n) ? mapPut(mvmap, fnName, initK) : mvmap), (((initK > 1n) && (!(tcs === null))) ? cons(cons(fnName, tcs), edges) : edges), mapPut(icache, fnName, idxRes)];
}

/** Run xav-amir-interproc-fn over every function entry: (values masks cfgs mvmap edges icache). */
// local
function xavAmirInterprocInit(fents: readonly unknown[], masks: XaiStrIntMap, cfgs: readonly unknown[], mvmap: XaiStrIntMap, edges: readonly unknown[], icache: ReadonlyMap<unknown, unknown>): unknown {
  if ((fents === null)) {
    return [masks, cfgs, mvmap, edges, icache];
  } else {
    const [m1, c1, v1, e1, i1] = xavAmirInterprocFn(head(fents), masks, cfgs, mvmap, edges, icache);
    return xavAmirInterprocInit(tail(fents), m1, c1, v1, e1, i1);
  }
}

/** One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg). */
// local
function xavAmirArgMasksPass(cfgs: readonly unknown[], masks: XaiStrIntMap, chg: boolean): unknown {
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
function xavAmirArgMasksTop(cfgs: readonly unknown[], masks: XaiStrIntMap): XaiStrIntMap {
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
function xavAmirArgMasksFix(cfgs: readonly unknown[], masks: XaiStrIntMap, steps: bigint): XaiStrIntMap {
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
function xavAmirMvMinTcs(tcs: readonly unknown[], mvmap: XaiStrIntMap, acc: bigint): bigint {
  if (((tcs === null) || (acc <= 1n))) {
    return acc;
  } else {
    const ck = al_map_get_or(mvmap, head(tcs), 1n);
    return xavAmirMvMinTcs(tail(tcs), mvmap, ((ck < acc) ? ck : acc));
  }
}

/** One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg). */
// local
function xavAmirMvMinPass(edges: readonly unknown[], mvmap: XaiStrIntMap, chg: boolean): unknown {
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
function xavAmirMvMinFix(edges: readonly unknown[], mvmap: XaiStrIntMap, steps: bigint): XaiStrIntMap {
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

/** Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199. */
// local
function xavAmirArgMasksSeed(fents: readonly unknown[], masks: XaiStrIntMap): XaiStrIntMap {
  if ((fents === null)) {
    return masks;
  } else {
    return xavAmirArgMasksSeed(tail(fents), mapPut(masks, al_str(nth(0n, head(fents))), 0n));
  }
}

/**
 * Compute the inter-procedural summaries of a well-formed dump: (values fn-amasks fn-mv-min icache), `icache` each
 * function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice.
 */
export function xavAmirComputeInterproc(fents: readonly unknown[]): [XaiStrIntMap, XaiStrIntMap, ReadonlyMap<unknown, unknown>] {
  const [masks, cfgs, mvmap, edges, icache] = xavAmirInterprocInit(fents, xavAmirArgMasksSeed(fents, new Map()), null, new Map(), null, new Map());
  const nf = xavListLen(fents);
  return [((cfgs === null) ? masks : xavAmirArgMasksFix(cfgs, masks, al_wrap((2n + al_wrap((16n * nf)))))), ((edges === null) ? mvmap : xavAmirMvMinFix(edges, mvmap, al_wrap((2n + al_wrap((3n * nf)))))), icache];
}

