// [Alien pure view (ts) | 249 fns, 0 structs | 4 effectful]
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
 * `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
 * immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
 */
export function xaBeX64ShMovInfo(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if (((d === 4n) ||
        (d === 5n) ||
        (d === 12n) ||
        (d === 13n) ||
        (d === s) ||
        (s === 4n) ||
        (s === 5n))) {
        return null;
      } else {
        return [sym("reg"), d, s];
      }
    }
    case 2n:
    {
      const d = nth(1n, ins);
      const off = nth(3n, ins);
      if (((nth(2n, ins) === 5n) &&
        (off < -8n) &&
        ((off & 7n) === 0n) &&
        (!(d === 4n)) &&
        (!(d === 5n)) &&
        (!(d === 12n)) &&
        (!(d === 13n)))) {
        return [sym("reg"), d, off];
      } else {
        return null;
      }
    }
    case 3n:
    {
      const off = nth(2n, ins);
      const s = nth(3n, ins);
      if (((nth(1n, ins) === 5n) && (off < -8n) && ((off & 7n) === 0n) && (!(s === 4n)) && (!(s === 5n)))) {
        return [sym("slot"), off, s];
      } else {
        return null;
      }
    }
    case 4n:
    {
      const d = nth(1n, ins);
      if (((d === 4n) || (d === 5n) || (d === 12n) || (d === 13n))) {
        return null;
      } else {
        return [sym("reg"), d, null];
      }
    }
    case 142n:
    {
      const off = nth(2n, ins);
      if (((nth(1n, ins) === 5n) && (off < -8n) && ((off & 7n) === 0n))) {
        return [sym("slot"), off, null];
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

/**
 * Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
 * label, else nil.
 */
export function xaBeX64ShStub(iv: unknown, i: unknown, n: unknown, k: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    if ((op === 7n)) {
      const lt = nth(1n, ins);
      if (((k > 0n) && al_truthy(xaBeX64PeepLocalLblP(lt)))) {
        return cons(reverse(acc), lt);
      } else {
        return null;
      }
    } else if ((k >= 2n)) {
      return null;
    } else if ((xaBeX64ShMovInfo(ins) === null)) {
      return null;
    } else {
      return xaBeX64ShStub(iv, al_wrap((i + 1n)), n, al_wrap((k + 1n)), cons(ins, acc));
    }
  }
}

/** True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`. */
export function xaBeX64ShOverlapP(disp: unknown, w: unknown, off: unknown): unknown {
  return (al_bool((disp < al_wrap((off + 8n)))) && al_bool((al_wrap((disp + w)) > off)));
}

/**
 * Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
 * `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
 * copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
 * call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
 */
export function xaBeX64ShSlotTouch(ins: unknown, off: unknown, groot: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      if ((!(nth(2n, ins) === 5n))) {
        return null;
      } else if ((nth(1n, ins) === 4n)) {
        return sym("kill");
      } else {
        return sym("use");
      }
    }
    case 3n:
    case 142n:
    {
      if ((nth(1n, ins) === 5n)) {
        const d = nth(2n, ins);
        if ((d === off)) {
          return sym("kill");
        } else if (al_truthy(xaBeX64ShOverlapP(d, 8n, off))) {
          return sym("use");
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
    case 39n:
    case 136n:
    case 144n:
    case 96n:
    case 115n:
    case 98n:
    case 151n:
    case 107n:
    case 122n:
    case 128n:
    {
      if (((nth(1n, ins) === 5n) && al_truthy(xaBeX64ShOverlapP(nth(2n, ins), 32n, off)))) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 2n:
    case 38n:
    case 135n:
    case 143n:
    case 95n:
    case 114n:
    case 81n:
    case 97n:
    case 111n:
    case 126n:
    case 134n:
    case 171n:
    case 106n:
    case 121n:
    case 127n:
    {
      if (((nth(2n, ins) === 5n) && al_truthy(xaBeX64ShOverlapP(nth(3n, ins), 32n, off)))) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 14n:
    {
      if ((nth(2n, ins) === 5n)) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 148n:
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 196n:
    case 197n:
    case 210n:
    case 120n:
    {
      if (((nth(2n, ins) === 5n) || (nth(3n, ins) === 5n))) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 190n:
    case 211n:
    {
      if (((nth(1n, ins) === 5n) || (nth(2n, ins) === 5n))) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 72n:
    case 73n:
    case 74n:
    {
      if ((nth(1n, ins) === 5n)) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 9n:
    {
      const tgt = nth(1n, ins);
      if ((al_truthy(groot) || (!stringp(tgt)) || (stringFind(tgt, "arena", 0n) >= 0n))) {
        return sym("use");
      } else {
        return null;
      }
    }
    case 54n:
    case 55n:
    case 59n:
    case 243n:
    case 244n:
    {
      return sym("use");
    }
    default:
    {
      return null;
    }
  }
}

/**
 * True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
 * spin-wait hint, falls through like an ordinary instruction).
 */
export function xaBeX64ShPauseExitP(iv: unknown, i: unknown): unknown {
  return (
    (i > 0n)
      ? (() => {
        const p = al_vec_ref(iv, al_wrap((i - 1n)));
        return ((head(p) === 9n) ? xaBeX64GcdNoreturnLblP(nth(1n, p)) : null);
      })()
      : null
  );
}

/**
 * At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
 * read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
 */
export function xaBeX64ShExitOkP(kind: unknown, dst: unknown, mask: unknown): unknown {
  if (al_eq(kind, sym("slot"))) {
    return true;
  } else if (al_eq(kind, sym("groot"))) {
    return null;
  } else {
    return al_bool(((mask & al_wrap((1n << (dst & 63n)))) === 0n));
  }
}

/** Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven. */
// local
/** @unique seen: !map */
function xaBeX64ShDeadP(iv: unknown, n: unknown, lblPos: unknown, kind: unknown, dst: unknown, callArityM: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if (seen.has(head(wl))) {
    return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, tail(wl), seen, budget);
  } else {
    return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, xaBeX64ShPathBody(iv, n, head(wl)), tail(wl), mapPut(seen, head(wl), true), budget);
  }
}

/**
 * First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
 * instruction after it.
 */
export function xaBeX64ShPathBody(iv: unknown, n: unknown, s: unknown): unknown {
  if (((s < n) && (head(al_vec_ref(iv, s)) === 0n))) {
    return al_wrap((s + 1n));
  } else {
    return s;
  }
}

/**
 * Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
 * read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
 * budget, unknown transfers and missing labels fail closed (nil).
 */
// local
/** @unique seen: !map */
function xaBeX64ShDeadWalk(iv: unknown, n: unknown, lblPos: unknown, kind: unknown, dst: unknown, callArityM: unknown, i: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if (((budget <= 0n) || (i >= n))) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    const b1 = al_wrap((budget - 1n));
    switch (op) {
      case 0n:
      {
        if (seen.has(i)) {
          return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
        } else {
          return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, mapPut(seen, i, true), b1);
        }
      }
      case 51n:
      case 191n:
      {
        return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, seen, b1);
      }
      case 5n:
      case 6n:
      {
        const tgt = nth(2n, ins);
        const ti = (lblPos.get(tgt) ?? null);
        if ((!(ti === null))) {
          return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), cons(ti, wl), seen, b1);
        } else if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
          return null;
        } else if (((al_eq(kind, sym("slot")) || al_eq(kind, sym("groot"))) &&
          (!(al_equal(tgt, "rt_sb_stack_err"))))) {
          return null;
        } else if (al_truthy(xaBeX64ShExitOkP(kind, dst, (al_equal(tgt, "rt_sb_stack_err") ? 13360n : 65535n)))) {
          return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, seen, b1);
        } else {
          return null;
        }
      }
      case 7n:
      case 8n:
      {
        const tgt = nth(1n, ins);
        const ti = (lblPos.get(tgt) ?? null);
        if ((!(ti === null))) {
          return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, cons(ti, wl), seen, b1);
        } else if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
          return null;
        } else if (al_truthy(xaBeX64ShExitOkP(kind, dst, (49160n | xaBeX64LvCallUseMask(tgt, callArityM))))) {
          return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
        } else {
          return null;
        }
      }
      case 21n:
      {
        if ((al_eq(kind, sym("groot")) || al_truthy(xaBeX64ShExitOkP(kind, dst, 61759n)))) {
          return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
        } else {
          return null;
        }
      }
      case 60n:
      {
        return null;
      }
      case 75n:
      {
        if (al_truthy(xaBeX64ShPauseExitP(iv, i))) {
          return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
        } else {
          return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, seen, b1);
        }
      }
      default:
      {
        if ((al_eq(kind, sym("slot")) || al_eq(kind, sym("groot")))) {
          const tc = xaBeX64ShSlotTouch(ins, dst, al_eq(kind, sym("groot")));
          if (al_eq(tc, sym("use"))) {
            return null;
          } else if (al_eq(tc, sym("kill"))) {
            return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
          } else {
            return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, seen, b1);
          }
        } else {
          const bit = al_wrap((1n << (dst & 63n)));
          const u = xaBeX64LvStep(ins, 0n, null, null, callArityM, 61759n);
          const a = xaBeX64LvStep(ins, 131071n, null, null, callArityM, 61759n);
          if ((!((u & bit) === 0n))) {
            return null;
          } else if (((a & bit) === 0n)) {
            return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1);
          } else {
            return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, al_wrap((i + 1n)), wl, seen, b1);
          }
        }
      }
    }
  }
}

/**
 * True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
 * (the counted GC-root region) are walked as 'groot.
 */
export function xaBeX64ShMovesDeadP(moves: unknown, iv: unknown, n: unknown, lblPos: unknown, start: unknown, callArityM: unknown, gcLo: unknown): unknown {
  if ((moves === null)) {
    return true;
  } else {
    const mi = xaBeX64ShMovInfo(head(moves));
    const k0 = head(mi);
    const k = ((al_eq(k0, sym("slot")) && (nth(1n, mi) >= gcLo)) ? sym("groot") : k0);
    return (
      al_truthy(xaBeX64ShDeadP(iv, n, lblPos, k, nth(1n, mi), callArityM, [start], new Map(), 96n))
        ? xaBeX64ShMovesDeadP(tail(moves), iv, n, lblPos, start, callArityM, gcLo)
        : null
    );
  }
}

/**
 * Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
 * its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
 * the count header `[rbp - 8]` is ever written.
 */
export function xaBeX64ShGcLo(iv: unknown, n: unknown): unknown {
  const pidx = xaBeX64ShFindPush(iv, 0n, ((n < 16n) ? n : 16n));
  if (((pidx < 0n) ||
    (al_wrap((pidx + 2n)) >= n) ||
    (!(al_truthy(xaBeX64RtcIns3P(al_vec_ref(iv, al_wrap((pidx + 1n))), 1n, 5n, 4n)))) ||
    (!(head(al_vec_ref(iv, al_wrap((pidx + 2n)))) === 20n)) ||
    (!(numberp(nth(1n, al_vec_ref(iv, al_wrap((pidx + 2n))))))) ||
    (nth(1n, al_vec_ref(iv, al_wrap((pidx + 2n)))) < 0n) ||
    al_truthy(xaBeX64ShHdrWrittenP(iv, al_wrap((pidx + 3n)), n)))) {
    return -1000000000n;
  } else {
    return al_wrap((-8n - al_wrap((8n * nth(1n, al_vec_ref(iv, al_wrap((pidx + 2n))))))));
  }
}

/** Index of the first frame push `push rbp` in `iv` before index `lim`, or -1. */
export function xaBeX64ShFindPush(iv: unknown, i: unknown, lim: unknown): unknown {
  if ((i >= lim)) {
    return -1n;
  } else if (al_truthy(xaBeX64GsPushRbpP(al_vec_ref(iv, i)))) {
    return i;
  } else {
    return xaBeX64ShFindPush(iv, al_wrap((i + 1n)), lim);
  }
}

/** True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`. */
export function xaBeX64ShHdrWrittenP(iv: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const ins = al_vec_ref(iv, i);
    switch (head(ins)) {
      case 3n:
      case 142n:
      case 39n:
      case 136n:
      case 144n:
      case 96n:
      case 115n:
      case 98n:
      case 151n:
      case 107n:
      case 122n:
      case 128n:
      {
        return ((nth(1n, ins) === 5n) ? xaBeX64ShOverlapP(nth(2n, ins), 32n, -8n) : null);
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return true;
  } else {
    return xaBeX64ShHdrWrittenP(iv, al_wrap((i + 1n)), n);
  }
}

/** GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op. */
export function xaBeX64ShFlagSrcMask(ins: unknown): unknown {
  switch (head(ins)) {
    case 10n:
    case 13n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 22n:
    case 28n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
 * constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
 * tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
 * pair equality/ordering and unsigned range checks have no prior and are never hoisted.
 */
export function xaBeX64ShHotArmP(fs: unknown, cc: unknown): unknown {
  const op = head(fs);
  const zeroTest = (al_bool((op === 28n)) && al_bool((nth(1n, fs) === nth(2n, fs))));
  const maskTest = (al_bool((op === 13n)) || (al_bool((op === 28n)) && al_bool((!al_truthy(zeroTest)))));
  const vsConst = ((op === 10n) ? true : zeroTest);
  const k = xaBeX64ShCcClass(cc);
  if ((k === 4n)) {
    return true;
  } else if (al_truthy(maskTest)) {
    return al_bool((k === 1n));
  } else if ((!al_truthy(vsConst))) {
    return null;
  } else {
    return (al_bool((k === 2n)) || al_bool((k === 3n)));
  }
}

/**
 * Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
 * 0 anything else.
 */
export function xaBeX64ShCcClass(cc: unknown): unknown {
  const n = al_len(cc);
  if ((n === 1n)) {
    const c0 = al_at(cc, 0n);
    if ((c0 === 101n)) {
      return 1n;
    } else if (((c0 === 103n) || (c0 === 108n))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((n === 2n)) {
    const c0 = al_at(cc, 0n);
    const c1 = al_at(cc, 1n);
    if (((c0 === 110n) && (c1 === 101n))) {
      return 2n;
    } else if ((((c0 === 103n) || (c0 === 108n)) && (c1 === 101n))) {
      return 3n;
    } else if (((c0 === 110n) && ((c1 === 115n) || (c1 === 111n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** GPR write mask of hoistable `moves`. */
export function xaBeX64ShMovesWmask(moves: unknown, acc: unknown): unknown {
  if ((moves === null)) {
    return acc;
  } else {
    const mi = xaBeX64ShMovInfo(head(moves));
    return xaBeX64ShMovesWmask(tail(moves), (al_eq(head(mi), sym("reg")) ? (acc | al_wrap((1n << (nth(1n, mi) & 63n)))) : acc));
  }
}

/** Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`. */
export function xaBeX64ShLocs(moves: unknown, acc: unknown): unknown {
  if ((moves === null)) {
    return acc;
  } else {
    const mi = xaBeX64ShMovInfo(head(moves));
    const a1 = cons(nth(1n, mi), acc);
    return xaBeX64ShLocs(tail(moves), ((nth(2n, mi) === null) ? a1 : cons(nth(2n, mi), a1)));
  }
}

/** True when any key in `ks` is in `m`. */
export function xaBeX64ShAnyKeyP(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (m.has(head(ks))) {
    return true;
  } else {
    return xaBeX64ShAnyKeyP(tail(ks), m);
  }
}

/** Add every key in `ks` to `m`. */
export function xaBeX64ShPutKeys(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaBeX64ShPutKeys(tail(ks), mapPut(m, head(ks), true));
  }
}

/** Map each local label to its instruction index. */
// local
/** @unique m: !map */
function xaBeX64ShLblPos(iv: unknown, i: unknown, n: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((i >= n)) {
    return m;
  } else {
    const ins = al_vec_ref(iv, i);
    return xaBeX64ShLblPos(iv, al_wrap((i + 1n)), n, (
      ((head(ins) === 0n) && al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))))
        ? mapPut(m, nth(1n, ins), i)
        : m
    ));
  }
}

/**
 * Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
 * switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
 */
// local
/** @unique m: !map */
function xaBeX64ShBodyLblPos(iv: unknown, i: unknown, n: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((i >= n)) {
    return m;
  } else {
    const ins = al_vec_ref(iv, i);
    return xaBeX64ShBodyLblPos(iv, al_wrap((i + 1n)), n, ((head(ins) === 0n) ? mapPut(m, nth(1n, ins), i) : m));
  }
}

/** True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications. */
export function xaBeX64ShHasSeteP(iv: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const ins = al_vec_ref(iv, i);
    return (al_bool((head(ins) === 140n)) && al_equal(nth(1n, ins), "e"));
  })())) {
    return true;
  } else {
    return xaBeX64ShHasSeteP(iv, al_wrap((i + 1n)), n);
  }
}

/**
 * True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
 * fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
 * it, so such a store must stay below the fixnum-proving `test r, 7`.
 */
export function xaBeX64ShMovesRegStoreP(moves: unknown): unknown {
  if ((moves === null)) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(moves);
    return (al_bool((head(ins) === 3n)) && al_bool((nth(1n, ins) === 5n)));
  })())) {
    return true;
  } else {
    return xaBeX64ShMovesRegStoreP(tail(moves));
  }
}

/**
 * True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
 * register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
 */
export function xaBeX64ShMovesReadRegP(moves: unknown): unknown {
  if ((moves === null)) {
    return null;
  } else if (al_truthy((() => {
    const op = head(head(moves));
    return (al_bool((op === 1n)) || al_bool((op === 3n)));
  })())) {
    return true;
  } else {
    return xaBeX64ShMovesReadRegP(tail(moves));
  }
}

/**
 * True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
 * plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
 * idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
 * so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
 * A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
 */
export function xaBeX64ShRegKilledP(iv: unknown, i: unknown, r: unknown, f: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    if (((op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 21n) ||
      (op === 60n))) {
      return null;
    } else if ((op === 141n)) {
      if ((nth(1n, ins) === f)) {
        return null;
      } else {
        return xaBeX64ShRegKilledP(iv, al_wrap((i - 1n)), r, f);
      }
    } else if (((op === 9n) || (op === 59n))) {
      return true;
    } else if (((op === 76n) && (nth(2n, ins) === r))) {
      return true;
    } else if ((((op === 1n) ||
        (op === 2n) ||
        (op === 4n) ||
        (op === 14n) ||
        (op === 11n) ||
        (op === 12n) ||
        (op === 23n) ||
        (op === 24n) ||
        (op === 25n) ||
        (op === 26n) ||
        (op === 27n) ||
        (op === 31n) ||
        (op === 32n) ||
        (op === 33n) ||
        (op === 34n) ||
        (op === 35n) ||
        (op === 36n) ||
        (op === 37n)) &&
      (nth(1n, ins) === r))) {
      return true;
    } else {
      return xaBeX64ShRegKilledP(iv, al_wrap((i - 1n)), r, f);
    }
  }
}

/**
 * True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
 * (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
 */
export function xaBeX64ShSrcsKilledP(moves: unknown, iv: unknown, fi: unknown, f: unknown): unknown {
  if ((moves === null)) {
    return true;
  } else if (al_truthy((() => {
    const ins = head(moves);
    const op = head(ins);
    return (
      (al_bool((op === 1n)) || al_bool((op === 3n))) &&
      al_bool((!(al_truthy(xaBeX64ShRegKilledP(iv, al_wrap((fi - 1n)), ((op === 1n) ? nth(2n, ins) : nth(3n, ins)), f)))))
    );
  })())) {
    return null;
  } else {
    return xaBeX64ShSrcsKilledP(tail(moves), iv, fi, f);
  }
}

/**
 * True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
 * `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
 * register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
 * may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
 * xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
 * witness (xa-be-x64-sh-reg-killed-p).
 */
export function xaBeX64ShGuardHazardP(iv: unknown, fi: unknown, moves: unknown, hasSeteP: unknown): unknown {
  const fs = al_vec_ref(iv, fi);
  const op = head(fs);
  const prev = ((fi > 0n) ? al_vec_ref(iv, al_wrap((fi - 1n))) : null);
  const pop = ((prev === null) ? -1n : head(prev));
  if (((op === 13n) && al_equal(nth(2n, fs), 7n))) {
    return (
      ((pop === 25n) && (nth(1n, prev) === nth(1n, fs)))
        ? true
        : (
          ((pop === 2n) && (nth(1n, prev) === nth(1n, fs)) && (nth(2n, prev) === 5n))
            ? true
            : xaBeX64ShMovesRegStoreP(moves)
        )
    );
  } else if ((((op === 28n) && (nth(1n, fs) === nth(2n, fs))) || ((op === 10n) && al_equal(nth(2n, fs), 0n)))) {
    return (
      ((pop === 31n) && (nth(1n, prev) === nth(1n, fs)) && al_equal(nth(2n, prev), 7n))
        ? true
        : (
          al_truthy(hasSeteP)
            ? (
              (op === 28n)
                ? (
                  al_equal(nth(1n, al_vec_ref(iv, al_wrap((fi + 1n)))), "ne")
                    ? (
                      al_truthy(xaBeX64ShMovesReadRegP(moves))
                        ? (
                          al_bool((!(al_truthy(xaBeX64ShRegKilledP(iv, al_wrap((fi - 1n)), nth(1n, fs), nth(1n, fs)))))) &&
                          al_bool((!(al_truthy(xaBeX64ShSrcsKilledP(moves, iv, fi, nth(1n, fs))))))
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
    );
  } else {
    return null;
  }
}

/** Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`. */
export function xaBeX64ShFirstLbl(iv: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if (((head(al_vec_ref(iv, i)) === 0n) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, al_vec_ref(iv, i)))))) {
    return i;
  } else {
    return xaBeX64ShFirstLbl(iv, al_wrap((i + 1n)), n);
  }
}

/**
 * Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
 * stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
 * A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
 */
export function xaBeX64ShCollect(iv: unknown, i: unknown, n: unknown, lblPos: unknown, callArityM: unknown, safeMin: unknown, gcLo: unknown, hasSeteP: unknown, touched: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(iv, i);
    if (((head(ins) === 5n) && al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))))) {
      const fs = al_vec_ref(iv, al_wrap((i - 1n)));
      const fm = (al_truthy(xaBeX64ShHotArmP(fs, nth(1n, ins))) ? xaBeX64ShFlagSrcMask(fs) : -1n);
      const si = ((fm < 0n) ? null : (lblPos.get(nth(2n, ins)) ?? null));
      const sb = ((si === null) ? null : xaBeX64ShStub(iv, al_wrap((si + 1n)), n, 0n, null));
      const ks = ((sb === null) ? null : xaBeX64ShLocs(head(sb), null));
      if (((!(sb === null)) &&
        (!(al_equal(tail(sb), nth(2n, ins)))) &&
        (!((lblPos.get(tail(sb)) ?? null) === null)) &&
        ((fm & xaBeX64ShMovesWmask(head(sb), 0n)) === 0n) &&
        al_truthy(xaBeX64ShMovesSafeP(head(sb), safeMin)) &&
        (!(al_truthy(xaBeX64ShGuardHazardP(iv, al_wrap((i - 1n)), head(sb), hasSeteP)))) &&
        (!(al_truthy(xaBeX64ShAnyKeyP(ks, touched)))) &&
        al_truthy(xaBeX64ShMovesDeadP(head(sb), iv, n, lblPos, al_wrap((i + 1n)), callArityM, gcLo)))) {
        return xaBeX64ShCollect(iv, al_wrap((i + 1n)), n, lblPos, callArityM, safeMin, gcLo, hasSeteP, xaBeX64ShPutKeys(ks, touched), cons([al_wrap((i - 1n)), i, head(sb), tail(sb)], acc));
      } else {
        return xaBeX64ShCollect(iv, al_wrap((i + 1n)), n, lblPos, callArityM, safeMin, gcLo, hasSeteP, touched, acc);
      }
    } else {
      return xaBeX64ShCollect(iv, al_wrap((i + 1n)), n, lblPos, callArityM, safeMin, gcLo, hasSeteP, touched, acc);
    }
  }
}

/** Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`). */
export function xaBeX64ShApply(iv: unknown, i: unknown, n: unknown, insM: unknown, tgtM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(iv, i);
    const pre = (insM.get(i) ?? null);
    const acc1 = ((pre === null) ? acc : xaRevPrepend(pre, acc));
    const nt = (tgtM.get(i) ?? null);
    return xaBeX64ShApply(iv, al_wrap((i + 1n)), n, insM, tgtM, cons(((nt === null) ? ins : [5n, nth(1n, ins), nt]), acc1));
  }
}

/** Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps. */
export function xaBeX64ShMaps(cands: unknown, insM: unknown, tgtM: unknown): unknown {
  if ((cands === null)) {
    return cons(insM, tgtM);
  } else {
    const c = head(cands);
    return xaBeX64ShMaps(tail(cands), mapPut(insM, nth(0n, c), nth(2n, c)), mapPut(tgtM, nth(1n, c), nth(3n, c)));
  }
}

/** True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased). */
export function xaBeX64ShMovesSafeP(moves: unknown, safeMin: unknown): unknown {
  if ((moves === null)) {
    return true;
  } else if (al_truthy((() => {
    const mi = xaBeX64ShMovInfo(head(moves));
    return (al_eq(head(mi), sym("slot")) && al_bool((nth(1n, mi) < safeMin)));
  })())) {
    return null;
  } else {
    return xaBeX64ShMovesSafeP(tail(moves), safeMin);
  }
}

/** True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label. */
export function xaBeX64ShStubListP(xs: unknown, k: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 7n)) {
    return ((k > 0n) ? xaBeX64PeepLocalLblP(nth(1n, head(xs))) : null);
  } else if ((k >= 2n)) {
    return null;
  } else if ((xaBeX64ShMovInfo(head(xs)) === null)) {
    return null;
  } else {
    return xaBeX64ShStubListP(tail(xs), al_wrap((k + 1n)));
  }
}

/**
 * Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
 * the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
 */
export function xaBeX64StubHoist(ir: unknown, hasFpGetP: unknown, callArityM: unknown, safeMin: unknown): unknown {
  if (((ir === null) || al_truthy(hasFpGetP))) {
    return ir;
  } else {
    const pf = xaBeX64SteadyPrescan(ir, null, null, null, 0n);
    if ((((pf & 1n) === 1n) && ((pf & 4n) === 0n))) {
      return xaBeX64StubHoistRun(ir, callArityM, safeMin);
    } else {
      return ir;
    }
  }
}

/**
 * Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
 * join-reload forwarding.
 */
export function xaBeX64StubHoistRun(ir: unknown, callArityM: unknown, safeMin: unknown): unknown {
  if ((ir === null)) {
    return ir;
  } else {
    const iv = xaAirListToVec(ir);
    const n = al_len(iv);
    const body0 = xaBeX64GsSkipLbls(iv, 0n, n);
    const lblPos = xaBeX64ShBodyLblPos(iv, body0, n, new Map());
    const start = xaBeX64ShFirstLbl(iv, 1n, n);
    const cands = (
      (start >= n)
        ? null
        : xaBeX64ShCollect(iv, al_wrap((start + 1n)), n, lblPos, callArityM, safeMin, xaBeX64ShGcLo(iv, n), xaBeX64ShHasSeteP(iv, body0, n), new Map(), null)
    );
    if ((cands === null)) {
      return ir;
    } else {
      const ms = xaBeX64ShMaps(cands, new Map(), new Map());
      return xaBeX64JoinReloadFwd(xaBeX64ShApply(iv, 0n, n, head(ms), tail(ms), null));
    }
  }
}

/**
 * The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
 * `j - 1` followed by a register-only cmp/test at `j`), or nil.
 */
export function xaBeX64JrfFact(iv: unknown, j: unknown, off: unknown): unknown {
  if ((j < 0n)) {
    return null;
  } else {
    const ins = al_vec_ref(iv, j);
    if (((head(ins) === 3n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === off))) {
      return nth(3n, ins);
    } else if (((xaBeX64ShFlagSrcMask(ins) >= 0n) && (j > 0n))) {
      const p = al_vec_ref(iv, al_wrap((j - 1n)));
      if (((head(p) === 3n) && (nth(1n, p) === 5n) && (nth(2n, p) === off))) {
        return nth(3n, p);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
 * escapes (RIP-relative use or data reference) as 'bad.
 */
// local
/** @unique m: !map */
function xaBeX64JrfPreds(iv: unknown, i: unknown, n: unknown, lblPos: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((i >= n)) {
    return m;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    const l = (((op === 5n) || (op === 6n) || (op === 15n) || (op === 16n)) ? nth(2n, ins) : (((op === 7n) || (op === 8n) || (op === 17n) || (op === 47n)) ? nth(1n, ins) : null));
    if (((l === null) || (!lblPos.has(l)))) {
      return xaBeX64JrfPreds(iv, al_wrap((i + 1n)), n, lblPos, m);
    } else {
      const tgt = (lblPos.get(l) ?? null);
      const first = xaBeX64GsSkipLbls(iv, tgt, n);
      const ld = ((first < n) ? al_vec_ref(iv, first) : null);
      const off = ((pairp(ld) && (head(ld) === 2n) && (nth(2n, ld) === 5n)) ? nth(3n, ld) : null);
      const f = ((off === null) ? sym("bad") : (((op === 5n) || (op === 6n) || (op === 7n) || (op === 8n)) ? xaBeX64JrfFact(iv, al_wrap((i - 1n)), off) : sym("bad")));
      const old = (m.get(l) ?? null);
      return xaBeX64JrfPreds(iv, al_wrap((i + 1n)), n, lblPos, mapPut(m, l, cons(((f === null) ? sym("bad") : f), ((old === null) ? null : old))));
    }
  }
}

/** True when every element of `fs` is the register `r`. */
export function xaBeX64JrfAllP(fs: unknown, r: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else if (al_equal(head(fs), r)) {
    return xaBeX64JrfAllP(tail(fs), r);
  } else {
    return null;
  }
}

/**
 * Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
 * predecessor (if any) and every jump predecessor store the same register to the slot.
 */
export function xaBeX64JrfRw(iv: unknown, i: unknown, n: unknown, pm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(iv, i);
    if (((head(ins) === 2n) &&
      (nth(2n, ins) === 5n) &&
      (i > 0n) &&
      (head(al_vec_ref(iv, al_wrap((i - 1n)))) === 0n))) {
      const ls = xaBeX64JrfRunLbls(iv, al_wrap((i - 1n)), null);
      const lstart = al_wrap((i - xaListLen(ls)));
      const prev = ((lstart > 0n) ? al_vec_ref(iv, al_wrap((lstart - 1n))) : null);
      const falls = (pairp(prev) && al_bool((!al_truthy(xaBeX64JrfTermP(prev)))));
      const ff = (al_truthy(falls) ? xaBeX64JrfFact(iv, al_wrap((lstart - 1n)), nth(3n, ins)) : null);
      const jf = xaBeX64JrfLabelFacts(ls, pm, null);
      const r = (al_eq(jf, sym("bad")) ? null : (al_truthy(falls) ? ff : (pairp(jf) ? head(jf) : null)));
      if (((!(r === null)) &&
        (!(al_eq(jf, sym("bad")))) &&
        al_truthy(xaBeX64JrfAllP(jf, r)) &&
        (!(r === 4n)) &&
        (!(r === 5n)) &&
        (!(r === 11n)))) {
        return xaBeX64JrfRw(iv, al_wrap((i + 1n)), n, pm, ((r === nth(1n, ins)) ? acc : cons([1n, nth(1n, ins), r], acc)));
      } else {
        return xaBeX64JrfRw(iv, al_wrap((i + 1n)), n, pm, cons(ins, acc));
      }
    } else {
      return xaBeX64JrfRw(iv, al_wrap((i + 1n)), n, pm, cons(ins, acc));
    }
  }
}

/** Labels of the run of consecutive label instructions ending at index `j` (scanning backwards). */
export function xaBeX64JrfRunLbls(iv: unknown, j: unknown, acc: unknown): unknown {
  if (((j >= 0n) && (head(al_vec_ref(iv, j)) === 0n))) {
    return xaBeX64JrfRunLbls(iv, al_wrap((j - 1n)), cons(nth(1n, al_vec_ref(iv, j)), acc));
  } else {
    return acc;
  }
}

/**
 * True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
 * falling through, which only forgoes forwarding after an unreachable trap tail.
 */
export function xaBeX64JrfTermP(ins: unknown): unknown {
  switch (head(ins)) {
    case 7n:
    case 8n:
    case 21n:
    case 60n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact. */
export function xaBeX64JrfLabelFacts(ls: unknown, pm: unknown, acc: unknown): unknown {
  if ((ls === null)) {
    return acc;
  } else if ((!al_truthy(xaBeX64PeepLocalLblP(head(ls))))) {
    return sym("bad");
  } else {
    const fs = (pm.get(head(ls)) ?? null);
    if (al_truthy(xaBeX64JrfAnyBadP(fs))) {
      return sym("bad");
    } else {
      return xaBeX64JrfLabelFacts(tail(ls), pm, xaAppendFast(fs, acc));
    }
  }
}

/** True when the fact list `fs` contains 'bad. */
export function xaBeX64JrfAnyBadP(fs: unknown): unknown {
  if ((fs === null)) {
    return null;
  } else if (al_eq(head(fs), sym("bad"))) {
    return true;
  } else {
    return xaBeX64JrfAnyBadP(tail(fs));
  }
}

/** Join-reload forwarding over a function's IR. */
export function xaBeX64JoinReloadFwd(ir: unknown): unknown {
  const iv = xaAirListToVec(ir);
  const n = al_len(iv);
  const lblPos = xaBeX64ShLblPos(iv, 0n, n, new Map());
  const pm = xaBeX64JrfPreds(iv, 0n, n, lblPos, new Map());
  return xaBeX64JrfRw(iv, 0n, n, pm, null);
}

/** True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality). */
export function xaBeX64RtcIns3P(ins: unknown, op: unknown, a: unknown, b: unknown): unknown {
  return (
    al_bool((head(ins) === op)) &&
    (al_bool((nth(1n, ins) === a)) && al_bool((nth(2n, ins) === b)))
  );
}

/** True for the MV-marker clear `mov qword gs:[224], 0`. */
export function xaBeX64RtcMvClearP(ins: unknown): unknown {
  return (
    al_bool((head(ins) === 150n)) &&
    (al_bool((nth(1n, ins) === 224n)) && al_equal(nth(2n, ins), 0n))
  );
}

/**
 * Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
 * when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
 */
export function xaBeX64RtcEpi(xs: unknown, k: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (((k < 5n) &&
    (head(head(xs)) === 2n) &&
    (nth(2n, head(xs)) === 5n) &&
    (nth(3n, head(xs)) < 0n) &&
    al_truthy((() => {
      const r = nth(1n, head(xs));
      return (
        al_bool((r === 3n)) ||
        (
          al_bool((r === 12n)) ||
          (al_bool((r === 13n)) || (al_bool((r === 14n)) || al_bool((r === 15n))))
        )
      );
    })()))) {
    return xaBeX64RtcEpi(tail(xs), al_wrap((k + 1n)), cons(head(xs), acc));
  } else if ((al_truthy(xaBeX64RtcIns3P(head(xs), 1n, 4n, 5n)) &&
    pairp(tail(xs)) &&
    (head(nth(1n, xs)) === 19n) &&
    (nth(1n, nth(1n, xs)) === 5n) &&
    pairp(tail(tail(xs))) &&
    (head(nth(2n, xs)) === 21n))) {
    return cons(reverse(cons([19n, 5n], cons([1n, 4n, 5n], acc))), tail(tail(tail(xs))));
  } else {
    return null;
  }
}

/**
 * One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
 * 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
 * call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
 * `lea`) or catch-frame push (tail-call conversion declined).
 */
export function xaBeX64SteadyPrescan(xs: unknown, prev: unknown, stubs: unknown, jccs: unknown, flags: unknown): unknown {
  if ((xs === null)) {
    if ((pairp(jccs) &&
      pairp(stubs) &&
      al_truthy(xaBeX64ShAnyKeyP(jccs, xaBeX64ShPutKeys(stubs, new Map()))))) {
      return (flags | 1n);
    } else {
      return flags;
    }
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      return xaBeX64SteadyPrescan(tail(xs), ins, (
        (al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) && al_truthy(xaBeX64ShStubListP(tail(xs), 0n)))
          ? cons(nth(1n, ins), stubs)
          : stubs
      ), jccs, flags);
    } else if ((op === 5n)) {
      return xaBeX64SteadyPrescan(tail(xs), ins, stubs, (
        (pairp(prev) &&
          (xaBeX64ShFlagSrcMask(prev) >= 0n) &&
          al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))) &&
          al_truthy(xaBeX64ShHotArmP(prev, nth(1n, ins))))
          ? cons(nth(2n, ins), jccs)
          : jccs
      ), flags);
    } else if ((op === 9n)) {
      const tgt = nth(1n, ins);
      const f1 = (((!stringp(tgt)) || (!(stringFind(tgt, "arena", 0n) < 0n))) ? (flags | 4n) : flags);
      const f2 = (
        (((f1 & 2n) === 0n) &&
          al_truthy(xaBeX64PeepRtSvP(tgt)) &&
          (!(xaBeX64RtcEpi(((pairp(tail(xs)) && al_truthy(xaBeX64RtcMvClearP(nth(1n, xs)))) ? tail(tail(xs)) : tail(xs)), 0n, null) === null)))
          ? (f1 | 2n)
          : f1
      );
      return xaBeX64SteadyPrescan(tail(xs), ins, stubs, jccs, f2);
    } else if (((op === 71n) && (nth(1n, ins) === 208n))) {
      return xaBeX64SteadyPrescan(tail(xs), ins, stubs, jccs, (flags | 12n));
    } else if (al_truthy(xaBeX64ShRbpEscapeP(ins))) {
      return xaBeX64SteadyPrescan(tail(xs), ins, stubs, jccs, (flags | 12n));
    } else {
      return xaBeX64SteadyPrescan(tail(xs), ins, stubs, jccs, flags);
    }
  }
}

/**
 * True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
 * than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
 */
export function xaBeX64ShRbpEscapeP(ins: unknown): unknown {
  switch (head(ins)) {
    case 14n:
    {
      return al_bool((nth(2n, ins) === 5n));
    }
    case 148n:
    {
      return (al_bool((nth(2n, ins) === 5n)) || al_bool((nth(3n, ins) === 5n)));
    }
    case 1n:
    {
      return (al_bool((nth(2n, ins) === 5n)) && al_bool((!(nth(1n, ins) === 4n))));
    }
    case 3n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 190n:
    case 72n:
    case 73n:
    case 74n:
    case 76n:
    case 136n:
    case 144n:
    case 145n:
    {
      return al_bool((nth(3n, ins) === 5n));
    }
    case 17n:
    case 56n:
    case 71n:
    case 79n:
    {
      return al_bool((nth(2n, ins) === 5n));
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
 * the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
 * module-less builds.
 */
export function xaBeX64SteadyPeep(ir: unknown, fr: unknown, hasFpGetP: unknown, callArityM: unknown, safeMin: unknown, cmodOut: unknown): unknown {
  if (((ir === null) ||
    al_truthy(hasFpGetP) ||
    (cmodOut === null) ||
    al_truthy(xaCmodSandboxP(cmodOut)))) {
    return ir;
  } else {
    const pf = xaBeX64SteadyPrescan(ir, null, null, null, 0n);
    const ir1 = ((((pf & 1n) === 1n) && ((pf & 4n) === 0n)) ? xaBeX64StubHoistRun(ir, callArityM, safeMin) : ir);
    if ((((pf & 2n) === 2n) &&
      ((pf & 8n) === 0n) &&
      (!(xaBeX64FrAllocaBase(fr) < 0n)) &&
      al_truthy(xaBeX64RtTailcallAnyP(ir1)))) {
      return xaBeX64RtTailcall(ir1, null);
    } else {
      return ir1;
    }
  }
}

/**
 * True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
 * passing the same test), so a list without one is kept as is.
 */
export function xaBeX64RtTailcallAnyP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(xs);
    return (
      (head(ins) === 9n)
        ? (
          al_truthy(xaBeX64PeepRtSvP(nth(1n, ins)))
            ? (() => {
              const r1 = ((pairp(tail(xs)) && al_truthy(xaBeX64RtcMvClearP(nth(1n, xs)))) ? tail(tail(xs)) : tail(xs));
              return al_bool((!(xaBeX64RtcEpi(r1, 0n, null) === null)));
            })()
            : null
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeX64RtTailcallAnyP(tail(xs));
  }
}

/** Rewrite every eligible runtime call-then-return into a tail jump. */
export function xaBeX64RtTailcall(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((head(ins) === 9n) && al_truthy(xaBeX64PeepRtSvP(nth(1n, ins))))) {
      const r1 = ((pairp(tail(xs)) && al_truthy(xaBeX64RtcMvClearP(nth(1n, xs)))) ? tail(tail(xs)) : tail(xs));
      const ep = xaBeX64RtcEpi(r1, 0n, null);
      if ((ep === null)) {
        return xaBeX64RtTailcall(tail(xs), cons(ins, acc));
      } else {
        return xaBeX64RtTailcall(tail(ep), cons([7n, nth(1n, ins)], xaRevPrepend(head(ep), acc)));
      }
    } else {
      return xaBeX64RtTailcall(tail(xs), cons(ins, acc));
    }
  }
}

/**
 * True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
 * immediate, or any other instruction writing rsp (fail closed).
 */
export function xaBeX64GsGrowP(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 9n:
    case 59n:
    case 18n:
    case 20n:
    {
      return true;
    }
    case 12n:
    {
      return al_bool((nth(1n, ins) === 4n));
    }
    case 11n:
    {
      return (al_bool((nth(1n, ins) === 4n)) && al_bool((!(numberp(nth(2n, ins)) && (nth(2n, ins) >= 0n)))));
    }
    case 72n:
    case 73n:
    {
      return al_bool((nth(3n, ins) === 4n));
    }
    case 76n:
    case 140n:
    case 145n:
    {
      return al_bool((nth(2n, ins) === 4n));
    }
    case 1n:
    case 2n:
    case 4n:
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
    case 187n:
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
    case 163n:
    case 177n:
    {
      return al_bool((nth(1n, ins) === 4n));
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
 * none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
 */
// local
/** @unique seen: !map */
function xaBeX64GsReachOkP(iv: unknown, n: unknown, lblPos: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if (seen.has(head(wl))) {
    return xaBeX64GsReachOkP(iv, n, lblPos, tail(wl), seen, budget);
  } else {
    return xaBeX64GsReachWalk(iv, n, lblPos, xaBeX64ShPathBody(iv, n, head(wl)), tail(wl), mapPut(seen, head(wl), true), budget);
  }
}

/** Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path. */
// local
/** @unique seen: !map */
function xaBeX64GsReachWalk(iv: unknown, n: unknown, lblPos: unknown, i: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if (((budget <= 0n) || (i >= n))) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    const b1 = al_wrap((budget - 1n));
    if ((op === 0n)) {
      if (seen.has(i)) {
        return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1);
      } else {
        return xaBeX64GsReachWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, mapPut(seen, i, true), b1);
      }
    } else if (al_truthy(xaBeX64GsPushRbpP(ins))) {
      return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1);
    } else if (al_truthy(xaBeX64GsGrowP(ins))) {
      return null;
    } else if (((op === 5n) || (op === 6n))) {
      const tgt = nth(2n, ins);
      const ti = (lblPos.get(tgt) ?? null);
      if ((!(ti === null))) {
        return xaBeX64GsReachWalk(iv, n, lblPos, al_wrap((i + 1n)), cons(ti, wl), seen, b1);
      } else if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return null;
      } else {
        return xaBeX64GsReachWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, seen, b1);
      }
    } else if (((op === 7n) || (op === 8n))) {
      const tgt = nth(1n, ins);
      const ti = (lblPos.get(tgt) ?? null);
      if ((!(ti === null))) {
        return xaBeX64GsReachOkP(iv, n, lblPos, cons(ti, wl), seen, b1);
      } else if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return null;
      } else {
        return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1);
      }
    } else if (((op === 21n) || ((op === 75n) && al_truthy(xaBeX64ShPauseExitP(iv, i))))) {
      return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1);
    } else if ((op === 60n)) {
      return null;
    } else {
      return xaBeX64GsReachWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, seen, b1);
    }
  }
}

/**
 * Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
 * returns -1 on a malformed frame push.
 */
export function xaBeX64GsPushes(iv: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else if (al_truthy(xaBeX64GsPushRbpP(al_vec_ref(iv, i)))) {
    if (((al_wrap((i + 1n)) < n) &&
      al_truthy(xaBeX64RtcIns3P(al_vec_ref(iv, al_wrap((i + 1n))), 1n, 5n, 4n)))) {
      return xaBeX64GsPushes(iv, al_wrap((i + 1n)), n, cons(i, acc));
    } else {
      return -1n;
    }
  } else {
    return xaBeX64GsPushes(iv, al_wrap((i + 1n)), n, acc);
  }
}

/**
 * True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
 * branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
 */
// local
/** @unique seen: !map */
function xaBeX64GsFlagsDeadP(iv: unknown, n: unknown, lblPos: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if (seen.has(head(wl))) {
    return xaBeX64GsFlagsDeadP(iv, n, lblPos, tail(wl), seen, budget);
  } else {
    return xaBeX64GsFlagsWalk(iv, n, lblPos, xaBeX64ShPathBody(iv, n, head(wl)), tail(wl), mapPut(seen, head(wl), true), budget);
  }
}

/** Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path. */
// local
/** @unique seen: !map */
function xaBeX64GsFlagsWalk(iv: unknown, n: unknown, lblPos: unknown, i: unknown, wl: unknown, seen: ReadonlyMap<unknown, unknown>, budget: unknown): unknown {
  if (((budget <= 0n) || (i >= n))) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    const b1 = al_wrap((budget - 1n));
    if ((op === 0n)) {
      if (seen.has(i)) {
        return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1);
      } else {
        return xaBeX64GsFlagsWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, mapPut(seen, i, true), b1);
      }
    } else if (((op === 51n) || (op === 191n))) {
      return xaBeX64GsFlagsWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, seen, b1);
    } else if (((op === 5n) || (op === 6n) || (op === 60n))) {
      return null;
    } else if (((op === 7n) || (op === 8n))) {
      const tgt = nth(1n, ins);
      const ti = (lblPos.get(tgt) ?? null);
      if ((!(ti === null))) {
        return xaBeX64GsFlagsDeadP(iv, n, lblPos, cons(ti, wl), seen, b1);
      } else if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return null;
      } else {
        return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1);
      }
    } else if (((op === 21n) || ((op === 75n) && al_truthy(xaBeX64ShPauseExitP(iv, i))))) {
      return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1);
    } else {
      const u = xaBeX64LvStep(ins, 0n, null, null, null, 61759n);
      const a = xaBeX64LvStep(ins, 131071n, null, null, null, 61759n);
      if ((!((u & 65536n) === 0n))) {
        return null;
      } else if (((a & 65536n) === 0n)) {
        return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1);
      } else {
        return xaBeX64GsFlagsWalk(iv, n, lblPos, al_wrap((i + 1n)), wl, seen, b1);
      }
    }
  }
}

/** True when r11 and RFLAGS are dead at every frame-push index in `ps`. */
export function xaBeX64GsClobberOkP(ps: unknown, iv: unknown, n: unknown, lblPos: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else {
    const lc = xaBeX64GsLocalClobber(iv, head(ps), n, null, null, 24n);
    if (al_eq(lc, sym("live"))) {
      return null;
    } else if (((!(al_eq(lc, sym("dead")))) &&
      (!(al_truthy(xaBeX64ShDeadP(iv, n, lblPos, sym("reg"), 11n, null, [head(ps)], new Map(), 512n)))))) {
      return null;
    } else if (((!(al_eq(lc, sym("dead")))) &&
      (!(al_truthy(xaBeX64GsFlagsDeadP(iv, n, lblPos, [head(ps)], new Map(), 512n)))))) {
      return null;
    } else {
      return xaBeX64GsClobberOkP(tail(ps), iv, n, lblPos);
    }
  }
}

/**
 * Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
 * read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
 */
export function xaBeX64GsLocalClobber(iv: unknown, i: unknown, n: unknown, r11Done: unknown, flDone: unknown, k: unknown): unknown {
  if (((i >= n) || (k <= 0n))) {
    return sym("unknown");
  } else {
    const ins = al_vec_ref(iv, i);
    const op = head(ins);
    if (al_truthy((() => {
      switch (op) {
        case 0n:
        case 5n:
        case 6n:
        case 7n:
        case 8n:
        case 21n:
        case 51n:
        case 191n:
        case 60n:
        case 75n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return sym("unknown");
    } else {
      const u = xaBeX64LvStep(ins, 0n, null, null, null, 61759n);
      const a = xaBeX64LvStep(ins, 131071n, null, null, null, 61759n);
      if (((!al_truthy(r11Done)) && (!((u & 2048n) === 0n)))) {
        return sym("live");
      } else if (((!al_truthy(flDone)) && (!((u & 65536n) === 0n)))) {
        return sym("live");
      } else {
        const r1 = (al_truthy(r11Done) ? r11Done : al_bool(((a & 2048n) === 0n)));
        const f1 = (al_truthy(flDone) ? flDone : al_bool(((a & 65536n) === 0n)));
        if ((al_truthy(r1) && al_truthy(f1))) {
          return sym("dead");
        } else {
          return xaBeX64GsLocalClobber(iv, al_wrap((i + 1n)), n, r1, f1, al_wrap((k - 1n)));
        }
      }
    }
  }
}

/** Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push. */
export function xaBeX64GsRebuild(iv: unknown, i: unknown, n: unknown, g0: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else if (((i >= g0) && (i < al_wrap((g0 + 3n))))) {
    return xaBeX64GsRebuild(iv, al_wrap((i + 1n)), n, g0, acc);
  } else if (al_truthy(xaBeX64GsPushRbpP(al_vec_ref(iv, i)))) {
    return xaBeX64GsRebuild(iv, al_wrap((i + 1n)), n, g0, cons(
      al_vec_ref(iv, i),
      cons([5n, "be", "rt_sb_stack_err"], cons([22n, 4n, 11n], cons([70n, 11n, 504n], acc)))
    ));
  } else {
    return xaBeX64GsRebuild(iv, al_wrap((i + 1n)), n, g0, cons(al_vec_ref(iv, i), acc));
  }
}

/**
 * Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
 * frame push comes next, and some frame push exists later.
 */
export function xaBeX64GsPrecheck(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 0n)) {
    return xaBeX64GsPrecheck(tail(xs));
  } else {
    return (
      pairp(tail(xs))
        ? (
          pairp(tail(tail(xs)))
            ? (
              pairp(tail(tail(tail(xs))))
                ? (
                  al_truthy(xaBeX64GsFastGuardP(head(xs), nth(1n, xs), nth(2n, xs)))
                    ? (
                      (!(al_truthy(xaBeX64GsPushRbpP(nth(3n, xs)))))
                        ? xaBeX64GsHasPushP(tail(tail(tail(xs))))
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
}

/** True when `xs` contains a frame push `(18 5)`. */
export function xaBeX64GsHasPushP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaBeX64GsPushRbpP(head(xs)))) {
    return true;
  } else {
    return xaBeX64GsHasPushP(tail(xs));
  }
}

/** True for a frame push `push rbp` `(18 5)`. */
export function xaBeX64GsPushRbpP(ins: unknown): unknown {
  return (al_bool((head(ins) === 18n)) && al_bool((nth(1n, ins) === 5n)));
}

/** True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`. */
export function xaBeX64GsFastGuardP(a: unknown, b: unknown, c: unknown): unknown {
  return (
    al_truthy(xaBeX64RtcIns3P(a, 70n, 11n, 504n))
      ? (
        al_truthy(xaBeX64RtcIns3P(b, 22n, 4n, 11n))
          ? (
            al_bool((head(c) === 5n)) &&
            (al_equal(nth(2n, c), "rt_sb_stack_err") && al_equal(nth(1n, c), "be"))
          )
          : null
      )
      : null
  );
}

/** Index of the first non-label instruction of `iv` from `i`. */
export function xaBeX64GsSkipLbls(iv: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (head(al_vec_ref(iv, i)) === 0n))) {
    return xaBeX64GsSkipLbls(iv, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/**
 * Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
 * builds); otherwise return `ir` unchanged.
 */
export function xaBeX64GuardSink(ir: unknown, cmod: unknown): unknown {
  if (((ir === null) ||
    (cmod === null) ||
    al_truthy(xaCmodSandboxP(cmod)) ||
    (!al_truthy(xaBeX64GsPrecheck(ir))))) {
    return ir;
  } else if (al_truthy(xaBeX64GsTrapsOnlyP(ir))) {
    return xaBeX64GsSinkList(ir, null, null);
  } else {
    return xaBeX64GuardSinkCfg(ir);
  }
}

/**
 * True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
 * pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
 * frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
 */
export function xaBeX64GsTrapsOnlyP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaBeX64GsPushRbpP(head(xs)))) {
    return (al_truthy(xaBeX64FgsTrapFrameP(xs)) ? xaBeX64GsTrapsOnlyP(tail(tail(tail(tail(xs))))) : null);
  } else if (al_truthy(xaBeX64GsGrowP(head(xs)))) {
    return null;
  } else {
    return xaBeX64GsTrapsOnlyP(tail(xs));
  }
}

/** True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap. */
export function xaBeX64FgsTrapFrameP(xs: unknown): unknown {
  return (
    pairp(tail(xs))
      ? (
        al_truthy(xaBeX64RtcIns3P(nth(1n, xs), 1n, 5n, 4n))
          ? (
            pairp(tail(tail(xs)))
              ? (
                (head(nth(2n, xs)) === 9n)
                  ? (
                    al_truthy(xaBeX64GcdNoreturnLblP(nth(1n, nth(2n, xs))))
                      ? (pairp(tail(tail(tail(xs)))) && al_bool((head(nth(3n, xs)) === 75n)))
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
 * Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
 * front of every frame push, onto reversed `acc`.
 */
export function xaBeX64GsSinkList(xs: unknown, dropped: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (((!al_truthy(dropped)) && (head(head(xs)) === 70n))) {
    return xaBeX64GsSinkList(tail(tail(tail(xs))), true, acc);
  } else if (al_truthy(xaBeX64GsPushRbpP(head(xs)))) {
    return xaBeX64GsSinkList(tail(xs), dropped, cons(
      head(xs),
      cons([5n, "be", "rt_sb_stack_err"], cons([22n, 4n, 11n], cons([70n, 11n, 504n], acc)))
    ));
  } else {
    return xaBeX64GsSinkList(tail(xs), dropped, cons(head(xs), acc));
  }
}

/**
 * Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
 * push and that r11 and RFLAGS are dead at every frame push.
 */
export function xaBeX64GuardSinkCfg(ir: unknown): unknown {
  if ((ir === null)) {
    return ir;
  } else {
    const iv = xaAirListToVec(ir);
    const n = al_len(iv);
    const g0 = xaBeX64GsSkipLbls(iv, 0n, n);
    if ((!((al_wrap((g0 + 3n)) < n) &&
      al_truthy(xaBeX64GsFastGuardP(al_vec_ref(iv, g0), al_vec_ref(iv, al_wrap((g0 + 1n))), al_vec_ref(iv, al_wrap((g0 + 2n))))) &&
      (!(al_truthy(xaBeX64GsPushRbpP(al_vec_ref(iv, al_wrap((g0 + 3n)))))))))) {
      return ir;
    } else {
      const ps = xaBeX64GsPushes(iv, al_wrap((g0 + 3n)), n, null);
      if (((!pairp(ps)) || (xaListLen(ps) > 64n))) {
        return ir;
      } else {
        const lblPos = xaBeX64ShBodyLblPos(iv, al_wrap((g0 + 3n)), n, new Map());
        if ((al_truthy(xaBeX64GsReachOkP(iv, n, lblPos, [al_wrap((g0 + 3n))], new Map(), 4096n)) &&
          al_truthy(xaBeX64GsClobberOkP(ps, iv, n, lblPos)))) {
          return xaBeX64GsRebuild(iv, 0n, n, g0, null);
        } else {
          return ir;
        }
      }
    }
  }
}

/**
 * Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
 * reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
 */
// local
function xaBeX64NzcRefs(stk: unknown, m: unknown): unknown {
  if ((stk === null)) {
    return m;
  } else if ((!pairp(head(stk)))) {
    return xaBeX64NzcRefs(tail(stk), m);
  } else if ((al_eq(head(head(stk)), sym("blk-ref")) && pairp(tail(head(stk))))) {
    const nm = nth(1n, head(stk));
    return xaBeX64NzcRefs(cons(tail(tail(head(stk))), tail(stk)), mapPut(m, nm, al_wrap(((m.has(nm) ? (m.get(nm) ?? null) : 0n) + 1n))));
  } else {
    return xaBeX64NzcRefs(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), m);
  }
}

/** Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans. */
// local
function xaBeX64NzcAllForms(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const tm = xaAirBlkTerm(b);
    return xaBeX64NzcAllForms(blks, al_wrap((i + 1n)), n, xaBeX64NzcInstsForms(insts, 0n, xaAirVNinsts(insts), ((tm === null) ? acc : cons(xaAirTermArgs(tm), acc))));
  }
}

/** Pushes the operand lists of instructions i..n-1 of one block onto acc. */
// local
function xaBeX64NzcInstsForms(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeX64NzcInstsForms(insts, al_wrap((i + 1n)), n, cons(xaAirInstArgs(xaAirVInstAt(insts, i)), acc));
  }
}

/** Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once). */
// local
function xaBeX64NzcDefs(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, i));
    return xaBeX64NzcDefs(blks, al_wrap((i + 1n)), n, xaBeX64NzcDefsInsts(insts, 0n, xaAirVNinsts(insts), m));
  }
}

/** Adds the single-destination definitions of instructions i..n-1 to m. */
// local
function xaBeX64NzcDefsInsts(insts: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    return xaBeX64NzcDefsInsts(insts, al_wrap((i + 1n)), n, ((pairp(ds) && (tail(ds) === null)) ? mapPut(m, xaAirVDstName(head(ds)), ins) : m));
  }
}

/** Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil. */
// local
function xaBeX64NzcVarImm(args: unknown, valtbl: unknown): unknown {
  const a = nth(0n, args);
  const b = nth(1n, args);
  if ((al_eq(xaAirVOpTag(a), sym("var")) &&
    al_eq(xaAirVOpTag(b), sym("imm-i")) &&
    al_equal(al_str(xaAirVOpType(a, valtbl)), "i64"))) {
    return cons(xaAirVOpArg1(a), xaAirVOpArg1(b));
  } else if ((al_eq(xaAirVOpTag(b), sym("var")) &&
    al_eq(xaAirVOpTag(a), sym("imm-i")) &&
    al_equal(al_str(xaAirVOpType(b, valtbl)), "i64"))) {
    return cons(xaAirVOpArg1(b), xaAirVOpArg1(a));
  } else {
    return null;
  }
}

/** True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`). */
// local
function xaBeX64NzcFixBitsP(v: unknown, defs: unknown, valtbl: unknown): unknown {
  const vd = (defs.get(v) ?? null);
  const vargs = (
    ((!(vd === null)) && al_equal(al_str(xaAirInstOp(vd)), "l.val.bits"))
      ? xaAirInstArgs(vd)
      : null
  );
  const p = (
    (pairp(vargs) && al_eq(xaAirVOpTag(head(vargs)), sym("var")))
      ? xaAirVOpArg1(head(vargs))
      : null
  );
  const vt = ((p === null) ? null : (valtbl.get(p) ?? null));
  const fs = (pairp(vt) ? nth(2n, vt) : null);
  const pd = ((p === null) ? null : (defs.get(p) ?? null));
  return (
    (!(p === null))
      ? al_or(
        xaAirVHasFactP(fs, "fix"),
        () => (al_bool((!(pd === null))) && al_equal(al_str(xaAirInstOp(pd)), "l.fix.word"))
      )
      : null
  );
}

/**
 * True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
 * `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
 */
// local
function xaBeX64NzcDiffP(ins: unknown, v: unknown, k: unknown, vFixP: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const a = nth(0n, args);
  const b = nth(1n, args);
  const aV = (al_eq(xaAirVOpTag(a), sym("var")) && al_equal(xaAirVOpArg1(a), v));
  const bV = (al_eq(xaAirVOpTag(b), sym("var")) && al_equal(xaAirVOpArg1(b), v));
  const aK = (al_eq(xaAirVOpTag(a), sym("imm-i")) && al_bool((xaAirVOpArg1(a) === k)));
  const bK = (al_eq(xaAirVOpTag(b), sym("imm-i")) && al_bool((xaAirVOpArg1(b) === k)));
  if ((!(al_equal(al_str(xaAirVDstType(head(xaAirInstDsts(ins)))), "i64")))) {
    return null;
  } else if (al_equal(op, "l.xor")) {
    return al_or((al_truthy(aV) ? bK : null), () => (al_truthy(bV) ? aK : null));
  } else if (al_equal(op, "l.sub")) {
    return (al_truthy(aV) ? bK : null);
  } else if (al_equal(op, "l.add")) {
    return al_or(
      (
        al_truthy(aV)
          ? (al_eq(xaAirVOpTag(b), sym("imm-i")) && al_bool(((xaAirVOpArg1(b) + k) === 0n)))
          : null
      ),
      () => (
        al_truthy(bV)
          ? (al_eq(xaAirVOpTag(a), sym("imm-i")) && al_bool(((xaAirVOpArg1(a) + k) === 0n)))
          : null
      )
    );
  } else if (al_equal(op, "l.not")) {
    return (al_truthy(aV) ? al_bool((k === -1n)) : null);
  } else if (al_equal(op, "l.sar")) {
    return (
      al_truthy(vFixP)
        ? (
          al_truthy(aV)
            ? (al_eq(xaAirVOpTag(b), sym("imm-i")) && al_bool((xaAirVOpArg1(b) === 3n)))
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
 * `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
 */
// local
function xaBeX64NzcScan(insts: unknown, i: unknown, n: unknown, v: unknown, k: unknown, vFixP: unknown, nzs: unknown, res: unknown): unknown {
  if ((i >= n)) {
    return res;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const d = ((pairp(ds) && (tail(ds) === null)) ? head(ds) : null);
    const args = xaAirInstArgs(ins);
    const a = (pairp(args) ? head(args) : null);
    if ((d === null)) {
      return xaBeX64NzcScan(insts, al_wrap((i + 1n)), n, v, k, vFixP, nzs, res);
    } else if ((al_equal(al_str(xaAirInstOp(ins)), "l.ctz") &&
      al_eq(xaAirVOpTag(a), sym("var")) &&
      al_equal(al_str(xaAirVDstType(d)), "i64") &&
      nzs.has(xaAirVOpArg1(a)))) {
      return xaBeX64NzcScan(insts, al_wrap((i + 1n)), n, v, k, vFixP, nzs, mapPut(res, xaAirVDstName(d), true));
    } else if (al_truthy(xaBeX64NzcDiffP(ins, v, k, vFixP))) {
      return xaBeX64NzcScan(insts, al_wrap((i + 1n)), n, v, k, vFixP, mapPut(nzs, xaAirVDstName(d), true), res);
    } else {
      return xaBeX64NzcScan(insts, al_wrap((i + 1n)), n, v, k, vFixP, nzs, res);
    }
  }
}

/**
 * For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
 * the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
 */
// local
function xaBeX64NzcBlk(blks: unknown, i: unknown, defs: unknown, refs: unknown, valtbl: unknown, entry: unknown, res: unknown): unknown {
  const tm = xaAirBlkTerm(xaAirVBlkAt(blks, i));
  const targs = ((!(tm === null)) ? xaAirTermArgs(tm) : null);
  const c = (pairp(targs) ? head(targs) : null);
  const cdef = (
    ((!(tm === null)) &&
      al_equal(al_str(xaAirTermOp(tm)), "br") &&
      al_eq(xaAirVOpTag(c), sym("var")) &&
      defs.has(xaAirVOpArg1(c)))
      ? (defs.get(xaAirVOpArg1(c)) ?? null)
      : null
  );
  const cop = ((cdef === null) ? "" : al_str(xaAirInstOp(cdef)));
  const vk = (
    (al_equal(cop, "l.ne") || al_equal(cop, "l.eq"))
      ? xaBeX64NzcVarImm(xaAirInstArgs(cdef), valtbl)
      : null
  );
  const tn = ((vk === null) ? null : xaAirVOpArg1(nth(1n, targs)));
  const fn = ((vk === null) ? null : xaAirVOpArg1(nth(2n, targs)));
  const sn = (al_equal(cop, "l.ne") ? tn : fn);
  if (((vk === null) ||
    (!stringp(tn)) ||
    (!stringp(fn)) ||
    al_equal(tn, fn) ||
    al_equal(sn, entry) ||
    (!refs.has(sn)) ||
    (!((refs.get(sn) ?? null) === 1n)))) {
    return res;
  } else {
    return xaBeX64NzcTarget(blks, 0n, xaAirVNblks(blks), sn, head(vk), tail(vk), ((tail(vk) === 0n) ? xaBeX64NzcFixBitsP(head(vk), defs, valtbl) : null), res);
  }
}

/** Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0). */
// local
function xaBeX64NzcTarget(blks: unknown, j: unknown, n: unknown, sn: unknown, v: unknown, k: unknown, vFixP: unknown, res: unknown): unknown {
  if ((j >= n)) {
    return res;
  } else if (al_equal(xaAirBlkName(xaAirVBlkAt(blks, j)), sn)) {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, j));
    return xaBeX64NzcScan(insts, 0n, xaAirVNinsts(insts), v, k, vFixP, ((k === 0n) ? mapPut(new Map(), v, true) : new Map()), res);
  } else {
    return xaBeX64NzcTarget(blks, al_wrap((j + 1n)), n, sn, v, k, vFixP, res);
  }
}

/** Applies xa-be-x64-nzc-blk to blocks i..n-1. */
// local
function xaBeX64NzcBlks(blks: unknown, i: unknown, n: unknown, defs: unknown, refs: unknown, valtbl: unknown, entry: unknown, res: unknown): unknown {
  if ((i >= n)) {
    return res;
  } else {
    return xaBeX64NzcBlks(blks, al_wrap((i + 1n)), n, defs, refs, valtbl, entry, xaBeX64NzcBlk(blks, i, defs, refs, valtbl, entry, res));
  }
}

/** True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis). */
// local
function xaBeX64NzcHasCtzP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaBeX64NzcInstsCtzP(xaAirBlkInsts(xaAirVBlkAt(blks, i)), 0n, xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(blks, i)))))) {
    return true;
  } else {
    return xaBeX64NzcHasCtzP(blks, al_wrap((i + 1n)), n);
  }
}

/** True when one of instructions i..n-1 is an `l.ctz`. */
// local
function xaBeX64NzcInstsCtzP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(al_str(xaAirInstOp(xaAirVInstAt(insts, i))), "l.ctz")) {
    return true;
  } else {
    return xaBeX64NzcInstsCtzP(insts, al_wrap((i + 1n)), n);
  }
}

/**
 * Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
 * reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
 * Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
 */
export function xaBeX64NzCtzMap(airFn: unknown): unknown {
  const blks = xaAirFnBlocks(airFn);
  const n = xaAirVNblks(blks);
  if (((n === 0n) || (!(al_truthy(xaBeX64NzcHasCtzP(blks, 0n, n)))))) {
    return null;
  } else {
    const refs = xaBeX64NzcRefs(xaBeX64NzcAllForms(blks, 0n, n, null), new Map());
    const defs = xaBeX64NzcDefs(blks, 0n, n, new Map());
    return xaBeX64NzcBlks(blks, 0n, n, defs, refs, xaAirFnValtbl(airFn), xaAirBlkName(xaAirVBlkAt(blks, 0n)), new Map());
  }
}

/** True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero. */
export function xaBeX64NzCtzP(ctx: unknown, d0: unknown): unknown {
  const m = ((al_len(ctx) > 14n) ? al_at(ctx, 14n) : null);
  return (al_bool((!(m === null))) && al_bool(m.has(xaAirVDstName(d0))));
}

/**
 * MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
 * one for sub), or 0.
 */
// local
function xaBeX64RmwOp(ins: unknown, w: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const a = nth(0n, args);
  const b = nth(1n, args);
  const aW = (al_eq(xaAirVOpTag(a), sym("var")) && al_equal(xaAirVOpArg1(a), w));
  const bW = (al_eq(xaAirVOpTag(b), sym("var")) && al_equal(xaAirVOpArg1(b), w));
  const code = (al_equal(op, "l.add") ? 23n : (al_equal(op, "l.sub") ? 24n : (al_equal(op, "l.or") ? 25n : (al_equal(op, "l.and") ? 26n : (al_equal(op, "l.xor") ? 27n : 0n)))));
  if (((code === 0n) || (al_truthy(aW) && al_truthy(bW)))) {
    return 0n;
  } else if ((code === 24n)) {
    if (al_truthy(aW)) {
      return 24n;
    } else {
      return 0n;
    }
  } else if ((al_truthy(aW) || al_truthy(bW))) {
    return code;
  } else {
    return 0n;
  }
}

/**
 * True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
 * store or call, so delaying the load past them changes nothing.
 */
// local
function xaBeX64RmwPureP(ins: unknown): unknown {
  return xaAirRtInListP(
    al_str(xaAirInstOp(ins)),
    [
      "l.add",
      "l.sub",
      "l.mul",
      "l.and",
      "l.or",
      "l.xor",
      "l.shl",
      "l.shr",
      "l.sar",
      "l.not",
      "l.neg",
      "l.ctz",
      "l.clz",
      "l.popcnt",
      "l.eq",
      "l.ne",
      "l.lt",
      "l.le",
      "l.gt",
      "l.ge",
      "l.ult",
      "l.ule",
      "l.ugt",
      "l.uge",
      "l.zext",
      "l.sext",
      "l.trunc"
    ]
  );
}

/** Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1. */
// local
function xaBeX64RmwFindOp(insts: unknown, k: unknown, n: unknown, w: unknown, fuel: unknown): unknown {
  if (((k >= n) || (fuel <= 0n))) {
    return -1n;
  } else if ((xaBeX64RmwOp(xaAirVInstAt(insts, k), w) > 0n)) {
    return k;
  } else if (al_truthy(xaBeX64RmwPureP(xaAirVInstAt(insts, k)))) {
    return xaBeX64RmwFindOp(insts, al_wrap((k + 1n)), n, w, al_wrap((fuel - 1n)));
  } else {
    return -1n;
  }
}

/** GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var. */
// local
function xaBeX64RmwGpr(o: unknown, ctx: unknown): unknown {
  if (al_eq(xaAirVOpTag(o), sym("var"))) {
    return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(o), al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n)));
  } else {
    return -1n;
  }
}

/** True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o. */
// local
function xaBeX64RmwMemP(ins: unknown, opname: unknown, p: unknown, o: unknown): unknown {
  const args = xaAirInstArgs(ins);
  return (
    al_equal(al_str(xaAirInstOp(ins)), opname) &&
    (
      al_eq(xaAirVOpTag(head(args)), sym("imm-type")) &&
      (
        al_equal(al_str(xaAirVOpArg1(head(args))), "i64") &&
        (
          al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
          (
            al_eq(xaAirVOpTag(nth(2n, args)), sym("var")) &&
            (
              al_bool((p === null)) ||
              (al_equal(xaAirVOpArg1(nth(1n, args)), p) && al_equal(xaAirVOpArg1(nth(2n, args)), o))
            )
          )
        )
      )
    )
  );
}

/**
 * Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
 * store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
 * register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
 */
// local
function xaBeX64RmwAt(insts: unknown, i: unknown, n: unknown, ctx: unknown, m: unknown): unknown {
  const ld = xaAirVInstAt(insts, i);
  const ds = xaAirInstDsts(ld);
  if ((!(pairp(ds) &&
    (tail(ds) === null) &&
    al_equal(al_str(xaAirVDstType(head(ds))), "i64") &&
    al_truthy(xaBeX64RmwMemP(ld, "l.load", null, null))))) {
    return m;
  } else {
    const w = xaAirVDstName(head(ds));
    const args = xaAirInstArgs(ld);
    const p = xaAirVOpArg1(nth(1n, args));
    const o = xaAirVOpArg1(nth(2n, args));
    const k = (
      al_equal(xaBeX64UseCnt(al_at(ctx, 8n), w), 1n)
        ? xaBeX64RmwFindOp(insts, al_wrap((i + 1n)), n, w, 8n)
        : -1n
    );
    const a = ((k >= 0n) ? xaAirVInstAt(insts, k) : null);
    const ads = ((a === null) ? null : xaAirInstDsts(a));
    const nw = (
      (pairp(ads) && (tail(ads) === null) && al_equal(al_str(xaAirVDstType(head(ads))), "i64"))
        ? xaAirVDstName(head(ads))
        : null
    );
    const s = (((!(nw === null)) && (al_wrap((k + 1n)) < n)) ? xaAirVInstAt(insts, al_wrap((k + 1n))) : null);
    const sv = ((s === null) ? null : nth(3n, xaAirInstArgs(s)));
    const bg = xaBeX64RmwGpr(nth(1n, args), ctx);
    const ig = xaBeX64RmwGpr(nth(2n, args), ctx);
    if ((!((!(s === null)) &&
      al_truthy(xaBeX64RmwMemP(s, "l.store", p, o)) &&
      al_eq(xaAirVOpTag(sv), sym("var")) &&
      al_equal(xaAirVOpArg1(sv), nw) &&
      al_equal(xaBeX64UseCnt(al_at(ctx, 8n), nw), 1n) &&
      (al_truthy(xaBeX64SibRegsOkP(bg, ig)) || al_truthy(xaBeX64SibRegsOkP(ig, bg)))))) {
      return m;
    } else {
      const aargs = xaAirInstArgs(a);
      const x = (
        (al_eq(xaAirVOpTag(head(aargs)), sym("var")) && al_equal(xaAirVOpArg1(head(aargs)), w))
          ? nth(1n, aargs)
          : head(aargs)
      );
      const swap = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, ig)))));
      if ((!(al_eq(xaAirVOpTag(x), sym("var")) ||
        (al_eq(xaAirVOpTag(x), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(x))))))) {
        return m;
      } else {
        return mapPut(mapPut(mapPut(m, ("s:" + w), true), ("s:" + nw), true), ("r:" + nw), [(al_truthy(swap) ? ig : bg), (al_truthy(swap) ? bg : ig), x, xaBeX64RmwOp(a, w)]);
      }
    }
  }
}

/** Scans instructions i..n-1 of one block for fusible read-modify-write triples. */
// local
function xaBeX64RmwInsts(insts: unknown, i: unknown, n: unknown, ctx: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaBeX64RmwInsts(insts, al_wrap((i + 1n)), n, ctx, xaBeX64RmwAt(insts, i, n, ctx, m));
  }
}

/** Scans blocks i..n-1. */
// local
function xaBeX64RmwBlks(blks: unknown, i: unknown, n: unknown, ctx: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, i));
    return xaBeX64RmwBlks(blks, al_wrap((i + 1n)), n, ctx, xaBeX64RmwInsts(insts, 0n, xaAirVNinsts(insts), ctx, m));
  }
}

/**
 * Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
 * "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
 */
export function xaBeX64RmwMap(airFn: unknown, ctx: unknown): unknown {
  const blks = xaAirFnBlocks(airFn);
  const m = xaBeX64RmwBlks(blks, 0n, xaAirVNblks(blks), ctx, new Map());
  if ((al_len(m) === 0n)) {
    return null;
  } else {
    return m;
  }
}

/** True for the ALU opcodes a read-modify-write (190) may name. */
export function xaBeX64RmwAluP(op: unknown): unknown {
  return (numberp(op) && (al_bool((!f64p(op))) && (al_bool((op >= 23n)) && al_bool((op <= 27n)))));
}

/**
 * The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
 * fused store, else nil.
 */
export function xaBeX64RmwEntry(ctx: unknown, ins: unknown): unknown {
  const m = ((al_len(ctx) > 15n) ? al_at(ctx, 15n) : null);
  if ((m === null)) {
    return null;
  } else {
    const ds = xaAirInstDsts(ins);
    if ((pairp(ds) && (tail(ds) === null) && m.has(("s:" + xaAirVDstName(head(ds)))))) {
      return sym("skip");
    } else if (((ds === null) &&
      al_equal(al_str(xaAirInstOp(ins)), "l.store") &&
      pairp(tail(tail(tail(xaAirInstArgs(ins))))) &&
      al_eq(xaAirVOpTag(nth(3n, xaAirInstArgs(ins))), sym("var")))) {
      return (m.get(("r:" + xaAirVOpArg1(nth(3n, xaAirInstArgs(ins))))) ?? null);
    } else {
      return null;
    }
  }
}

/**
 * True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
 * fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
 */
export function xaBeX64RmwNearP(ctx: unknown, insts: unknown, i: unknown, j: unknown, n: unknown): unknown {
  if (((i >= j) || (i >= n) || (!(al_len(ctx) > 15n)) || (al_at(ctx, 15n) === null))) {
    return null;
  } else if ((!(xaBeX64RmwEntry(ctx, xaAirVInstAt(insts, i)) === null))) {
    return true;
  } else {
    return xaBeX64RmwNearP(ctx, insts, al_wrap((i + 1n)), j, n);
  }
}

/** Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first. */
export function xaBeX64EmitRmw(e: unknown, ctx: unknown, st: unknown): unknown {
  const x = nth(2n, e);
  const xg = xaBeX64RmwGpr(x, ctx);
  if ((xg >= 0n)) {
    return xaBeX64Emit([190n, nth(0n, e), nth(1n, e), xg, 0n, nth(3n, e)], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(
      x,
      11n,
      al_at(ctx, 2n),
      al_at(ctx, 3n),
      al_at(ctx, 4n),
      null,
      al_at(ctx, 1n),
      __th_1
    );
    return xaBeX64Emit([190n, nth(0n, e), nth(1n, e), 11n, 0n, nth(3n, e)], __th_2);
  }
}

/** Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors). */
/** @unique acc: !map, -> !map */
export function xaBeX64PredSets(blks: unknown, b: unknown, nb: unknown, bmap: unknown, acc: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaBeX64PredSets(blks, al_wrap((b + 1n)), nb, bmap, xaBeX64PredAdd(b, xaAirOptBlkSuccs(xaAirVBlkAt(blks, b), bmap), acc));
  }
}

/** Record block `b` as a predecessor of every successor id in `ss`. */
/** @unique acc: !map, -> !map */
export function xaBeX64PredAdd(b: unknown, ss: unknown, acc: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ss === null)) {
    return acc;
  } else {
    return xaBeX64PredAdd(b, tail(ss), mapPut(acc, head(ss), cons(b, (acc.get(head(ss)) ?? null))));
  }
}

/** Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header. */
export function xaBeX64FtAlignM(ord: unknown, blks: unknown, bmap: unknown, alignM: unknown): unknown {
  const nb = xaAirVNblks(blks);
  if (((nb <= 1n) || (!(al_truthy(xaBeX64BlksHasLhP(blks, 1n, nb)))))) {
    return alignM;
  } else {
    return xaBeX64FtAlignLoop(ord, null, xaBeX64PredSets(blks, 0n, nb, bmap, new Map()), alignM);
  }
}

/** Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record. */
export function xaBeX64FtAlignLoop(ord: unknown, prev: unknown, pc: unknown, alignM: unknown): unknown {
  if ((ord === null)) {
    return alignM;
  } else {
    const bid = head(ord);
    const ps = (pc.has(bid) ? (pc.get(bid) ?? null) : null);
    const ft = (
      al_bool((!(prev === null))) &&
      (
        pairp(ps) &&
        (
          al_bool((tail(ps) === null)) &&
          (al_equal(head(ps), prev) && (al_bool((alignM === null)) || al_bool((!alignM.has(bid)))))
        )
      )
    );
    return xaBeX64FtAlignLoop(tail(ord), bid, pc, (al_truthy(ft) ? mapPut(((alignM === null) ? new Map() : alignM), bid, sym("ft")) : alignM));
  }
}

/**
 * Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
 * `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
 */
export function xaBeX64EmitFnBodySvTd(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, fnLblMap: unknown, dataMap: unknown, fnLbl: unknown, entryAliases: unknown, noguardP: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, bjoinM: unknown, emitOrd: unknown, target: unknown, cloSelfVids: unknown, cmod1: unknown, svM: unknown, td: unknown): unknown {
  const blks = xaAirFnBlocks(airLFn);
  const fscanFl = ((al_len(fr) > 26n) ? al_at(fr, 26n) : null);
  const hasSw = (
    (fscanFl === null)
      ? head(xaBeX64FnHasJtblOrFpP(blks, 0n, xaAirVNblks(blks), null, null))
      : al_bool((!((fscanFl & 8n) === 0n)))
  );
  const hasFpGet = (
    (fscanFl === null)
      ? tail(xaBeX64FnHasJtblOrFpP(blks, 0n, xaAirVNblks(blks), null, null))
      : al_bool((!((fscanFl & 4n) === 0n)))
  );
  const jblRes = (
    al_truthy(hasSw)
      ? xaBeX64AllocJtblBlkLbls(
        airLFn,
        emitOrd,
        bmap,
        bjoinM,
        [fnLblMap, dataMap, locMap, vmap, fr, raRes, blkLblMap, bmap, useCntM, bjoinM, null, null, null, td],
        cmod1
      )
      : cons(null, cmod1)
  );
  const jtblBlkM = head(jblRes);
  const cmod2 = tail(jblRes);
  const layout = xaAirOptLoopLayout(emitOrd, blks, bmap, null, null);
  const ctx0 = [
    fnLblMap,
    dataMap,
    locMap,
    vmap,
    fr,
    raRes,
    blkLblMap,
    bmap,
    useCntM,
    bjoinM,
    xaBeX64FtAlignM(head(layout), blks, bmap, tail(layout)),
    xaBeX64SavePlanMap(xaAirRaResSavePlan(raRes), new Map()),
    jtblBlkM,
    td,
    xaBeX64NzCtzMap(airLFn),
    null
  ];
  const ctx = vecSet(ctx0, 15n, xaBeX64RmwMap(airLFn, ctx0));
  const st0 = [null, null, xaDwsX64Reset(cmod2)];
  const st1 = xaBeX64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0);
  const st2 = xaBeX64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1);
  const st3 = xaBeX64LowerBlksLoop(head(layout), airLFn, ctx, st2);
  const dbgM = xaDwsX64Map(st3);
  const coldIr = reverse(nth(1n, st3));
  const irRaw = xaRevPrepend(nth(0n, st3), coldIr);
  const coldFirst = ((coldIr === null) ? null : head(coldIr));
  const coldSet0 = xaBeX64ColdLblSet(head(layout), blks, bjoinM, blkLblMap, null);
  const gcdColdM = (
    (pairp(coldFirst) && (head(coldFirst) === 0n))
      ? mapPut(((coldSet0 === null) ? new Map() : coldSet0), nth(1n, coldFirst), true)
      : coldSet0
  );
  const callArM = (
    ((((fscanFl === null) ? 17n : fscanFl) & 17n) === 0n)
      ? null
      : xaBeX64CollectFnArities(blks, 0n, xaAirVNblks(blks), fnLblMap, new Map())
  );
  const isrP = xaAirVHasAttrP(xaAirFnAttrs(airLFn), "isr");
  const mvRetP = al_bool((xaBeX64RetGprCount(xaAirFnRets(airLFn), 0n) >= 2n));
  const irPeep = (
    al_truthy(isrP)
      ? irRaw
      : xaBeX64PeepholeSvEx(
        irRaw,
        fr,
        hasSw,
        hasFpGet,
        cmod1,
        nth(2n, st3),
        coldFirst,
        callArM,
        svM,
        mvRetP
      )
  );
  const irRcs = (
    al_truthy(isrP)
      ? irPeep
      : xaBeX64RemapCalleeSavedEx(irPeep, fr, cloSelfVids, hasFpGet, callArM, mvRetP)
  );
  const irGcd = (
    al_truthy(isrP)
      ? xaBeX64TrimFrame(irRcs, fr)
      : xaBeX64Gcd(xaBeX64TrimFrame(irRcs, fr), fr, cmod1, nth(2n, st3), gcdColdM)
  );
  const ccwRes = (
    al_truthy(isrP)
      ? cons(irGcd, nth(2n, st3))
      : xaBeX64ColdCallWrap(
        irGcd,
        airLFn,
        fr,
        gcdColdM,
        cloSelfVids,
        hasSw,
        hasFpGet,
        callArM,
        nth(2n, st3)
      )
  );
  const swRes = (
    al_truthy(isrP)
      ? ccwRes
      : xaBeX64ShrinkWrapEx(head(ccwRes), airLFn, fr, fnLbl, noguardP, svM, useCntM, tail(ccwRes))
  );
  const fxRes = xaBeX64FixExtJcc(head(swRes), fr, tail(swRes), al_bool((!(al_eq(irRcs, irPeep)))));
  const irDead = xaBeX64DropDeadBlks(head(fxRes), null);
  const irClean = (al_truthy(isrP) ? irDead : xaBeX64CompactRawFrame(irDead, airLFn, fr, noguardP, hasFpGet));
  return xaDwsX64FinishFn(
    xaBeX64GuardSink(irClean, tail(fxRes)),
    dbgM,
    fnLbl,
    airLFn,
    locMap,
    vmap,
    fr,
    al_bool((!(al_eq(irRcs, irPeep)))),
    al_bool((!(al_eq(irClean, irDead)))),
    tail(fxRes)
  );
}

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`. */
export function xaBeX64EmitFnBodySv(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, fnLblMap: unknown, dataMap: unknown, fnLbl: unknown, entryAliases: unknown, noguardP: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, bjoinM: unknown, emitOrd: unknown, target: unknown, cloSelfVids: unknown, cmod1: unknown, svM: unknown): unknown {
  return xaBeX64EmitFnBodySvTd(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1, svM, null);
}

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list. */
export function xaBeX64EmitFnBodyEx(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, fnLblMap: unknown, dataMap: unknown, fnLbl: unknown, entryAliases: unknown, noguardP: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, bjoinM: unknown, emitOrd: unknown, target: unknown, cloSelfVids: unknown, cmod1: unknown): unknown {
  return xaBeX64EmitFnBodySv(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1, null);
}

/**
 * Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
 * mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
 * sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
 */
export function xaBeX64GcdSplit(xs: unknown, nTot: unknown, roots: unknown, k: unknown, phase: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    switch (phase) {
      case 0n:
      {
        if ((head(ins) === 0n)) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [70n, 11n, 504n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [22n, 4n, 11n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [5n, "be", "rt_sb_stack_err"])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [18n, 5n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 1n, cons(ins, acc));
        } else {
          return null;
        }
      }
      case 1n:
      {
        if (al_equal(ins, [1n, 5n, 4n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 2n, cons(ins, acc));
        } else {
          return null;
        }
      }
      case 2n:
      {
        if (al_equal(ins, [20n, nTot])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 3n, cons([20n, k], acc));
        } else {
          return null;
        }
      }
      case 3n:
      {
        if ((!(roots === null))) {
          if (al_equal(ins, [18n, xaBeX64GprId(head(roots))])) {
            return xaBeX64GcdSplit(tail(xs), nTot, tail(roots), k, 3n, cons(ins, acc));
          } else {
            return null;
          }
        } else {
          return xaBeX64GcdSkipNils(xs, al_wrap((nTot - k)), acc);
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split). */
export function xaBeX64GcdSkipNils(xs: unknown, n: unknown, acc: unknown): unknown {
  if ((n > 0n)) {
    if (((!(xs === null)) && al_equal(head(xs), [20n, 7n]))) {
      return xaBeX64GcdSkipNils(tail(xs), al_wrap((n - 1n)), acc);
    } else {
      return null;
    }
  } else if (((!(xs === null)) &&
    (head(head(xs)) === 12n) &&
    al_equal(nth(1n, head(xs)), 4n) &&
    numberp(nth(2n, head(xs))))) {
    return [acc, nth(2n, head(xs)), tail(xs)];
  } else {
    return [acc, 0n, xs];
  }
}

/**
 * True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
 * that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
 */
export function xaBeX64GcdNoreturnLblP(lbl: unknown): unknown {
  return (
    stringp(lbl) &&
    (
      (al_bool((al_len(lbl) > 7n)) && al_equal(al_sub(lbl, 0n, 7n), "rt_err_")) ||
      (
        al_equal(lbl, "rt_prim_oob") ||
        (
          al_equal(lbl, "rt_prim_oob_val") ||
          (
            al_equal(lbl, "rt_div_zero") ||
            (
              al_equal(lbl, "rt_sb_cap_err") ||
              (
                al_equal(lbl, "rt_sb_stack_err") ||
                (
                  al_equal(lbl, "rt_sandbox_fuel_err") ||
                  (al_equal(lbl, "rt_gc_oom") || (al_equal(lbl, "rt_fatal_str") || al_equal(lbl, "rt_b_error")))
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
 * Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
 * a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
 * bleeding backward from unrelated cold blocks through `pause` to function entry.
 */
export function xaBeX64GcdMarkTraps(xs: unknown, prevTrapP: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(prevTrapP) && (op === 75n))) {
      return xaBeX64GcdMarkTraps(tail(xs), null, cons([46n, 0n], acc));
    } else {
      return xaBeX64GcdMarkTraps(tail(xs), ((op === 9n) ? xaBeX64GcdNoreturnLblP(nth(1n, ins)) : null), cons(ins, acc));
    }
  }
}

/** True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`). */
export function xaBeX64GcdHasHotPlanP(plan: unknown, coldIdx: unknown): unknown {
  if ((plan === null)) {
    return null;
  } else if ((head(head(plan)) < coldIdx)) {
    return true;
  } else {
    return xaBeX64GcdHasHotPlanP(tail(plan), coldIdx);
  }
}

/**
 * Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
 * and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
 */
export function xaBeX64GcdHotBlks(xs: unknown, i: unknown, coldIdx: unknown, plan: unknown, bid: unknown, curMp: unknown, curSucc: unknown, curInd: unknown, hasIns: unknown, lblM: unknown, acc: unknown): unknown {
  if (((xs === null) || (i >= coldIdx))) {
    const acc1 = (al_truthy(hasIns) ? cons([bid, curMp, curSucc, null, curInd], acc) : acc);
    return cons(xaAirListToVec(reverse(acc1)), lblM);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const pHit = (pairp(plan) && al_bool((head(head(plan)) === i)));
    const mp1 = (al_truthy(pHit) ? xaBeX64Max2(curMp, nth(2n, head(plan))) : curMp);
    const plan1 = (al_truthy(pHit) ? tail(plan) : plan);
    if ((op === 0n)) {
      if ((!al_truthy(hasIns))) {
        return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, bid, mp1, curSucc, curInd, null, mapPut(lblM, nth(1n, ins), bid), acc);
      } else {
        const nbid = al_wrap((bid + 1n));
        return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, nbid, 0n, null, null, null, mapPut(lblM, nth(1n, ins), nbid), cons([bid, curMp, curSucc, true, curInd], acc));
      }
    } else if (((op === 5n) || (op === 6n))) {
      return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, bid, mp1, cons(nth(2n, ins), curSucc), curInd, true, lblM, acc);
    } else if (((op === 7n) || (op === 8n))) {
      return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, al_wrap((bid + 1n)), 0n, null, null, null, lblM, cons([bid, mp1, cons(nth(1n, ins), curSucc), null, curInd], acc));
    } else if (((op === 21n) || (op === 46n))) {
      return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, al_wrap((bid + 1n)), 0n, null, null, null, lblM, cons([bid, mp1, curSucc, null, curInd], acc));
    } else if ((op === 60n)) {
      return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, al_wrap((bid + 1n)), 0n, null, null, null, lblM, cons([bid, mp1, curSucc, null, true], acc));
    } else {
      return xaBeX64GcdHotBlks(tail(xs), al_wrap((i + 1n)), coldIdx, plan1, bid, mp1, curSucc, curInd, true, lblM, acc);
    }
  }
}

/** Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge). */
export function xaBeX64GcdHasBackP(succs: unknown, bid: unknown, lblM: unknown): unknown {
  if ((succs === null)) {
    return null;
  } else if (al_truthy((() => {
    const tbid = (lblM.get(head(succs)) ?? null);
    return (al_bool((!(tbid === null))) && al_bool((tbid <= bid)));
  })())) {
    return true;
  } else {
    return xaBeX64GcdHasBackP(tail(succs), bid, lblM);
  }
}

/** Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`). */
export function xaBeX64GcdSeedBack(blks: unknown, i: unknown, nb: unknown, lblM: unknown, m: unknown): unknown {
  if ((i >= nb)) {
    return m;
  } else {
    const b = al_vec_ref(blks, i);
    return xaBeX64GcdSeedBack(blks, al_wrap((i + 1n)), nb, lblM, (al_truthy(xaBeX64GcdHasBackP(al_at(b, 2n), i, lblM)) ? mapPut(m, i, true) : m));
  }
}

/** Return true if any label in `succs` targets a block marked in `in-loop`. */
export function xaBeX64GcdSuccInLoopP(succs: unknown, lblM: unknown, inLoop: unknown): unknown {
  if ((succs === null)) {
    return null;
  } else if (al_truthy((() => {
    const tbid = (lblM.get(head(succs)) ?? null);
    return (al_bool((!(tbid === null))) && al_bool(inLoop.has(tbid)));
  })())) {
    return true;
  } else {
    return xaBeX64GcdSuccInLoopP(tail(succs), lblM, inLoop);
  }
}

/**
 * One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
 * dispatch targets whose arms exit without looping).
 */
export function xaBeX64GcdLoopSweep(blks: unknown, i: unknown, nb: unknown, lblM: unknown, inLoop: unknown, chg: unknown): unknown {
  if ((i < 0n)) {
    return cons(inLoop, chg);
  } else if (inLoop.has(i)) {
    return xaBeX64GcdLoopSweep(blks, al_wrap((i - 1n)), nb, lblM, inLoop, chg);
  } else {
    const b = al_vec_ref(blks, i);
    const reach = al_or(
      (
        al_truthy(al_at(b, 3n))
          ? (al_bool((al_wrap((i + 1n)) < nb)) && al_bool(inLoop.has(al_wrap((i + 1n)))))
          : null
      ),
      () => xaBeX64GcdSuccInLoopP(al_at(b, 2n), lblM, inLoop)
    );
    if (al_truthy(reach)) {
      return xaBeX64GcdLoopSweep(blks, al_wrap((i - 1n)), nb, lblM, mapPut(inLoop, i, true), true);
    } else {
      return xaBeX64GcdLoopSweep(blks, al_wrap((i - 1n)), nb, lblM, inLoop, chg);
    }
  }
}

/** Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence). */
export function xaBeX64GcdLoopFix(blks: unknown, nb: unknown, lblM: unknown, inLoop: unknown, iter: unknown): unknown {
  if ((iter >= 24n)) {
    return null;
  } else {
    const r = xaBeX64GcdLoopSweep(blks, al_wrap((nb - 1n)), nb, lblM, inLoop, null);
    if (al_truthy(tail(r))) {
      return xaBeX64GcdLoopFix(blks, nb, lblM, head(r), al_wrap((iter + 1n)));
    } else {
      return head(r);
    }
  }
}

/** Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge. */
export function xaBeX64GcdMaxLoopPlan(blks: unknown, i: unknown, nb: unknown, inLoop: unknown, fl: unknown): unknown {
  if ((i >= nb)) {
    return fl;
  } else {
    const b = al_vec_ref(blks, i);
    const mp = al_at(b, 1n);
    return xaBeX64GcdMaxLoopPlan(blks, al_wrap((i + 1n)), nb, inLoop, (((mp > fl) && inLoop.has(i)) ? mp : fl));
  }
}

/** Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores. */
export function xaBeX64GcdSafeFloor(bodyGcd: unknown, coldIdx: unknown, plan: unknown, fl: unknown, nTot: unknown): unknown {
  if ((!(al_truthy(xaBeX64GcdHasHotPlanP(plan, coldIdx))))) {
    return fl;
  } else {
    const hb = xaBeX64GcdHotBlks(bodyGcd, 0n, coldIdx, plan, 0n, 0n, null, null, null, new Map(), null);
    const blks = head(hb);
    const lblM = tail(hb);
    const nb = al_len(blks);
    const seed = xaBeX64GcdSeedBack(blks, 0n, nb, lblM, new Map());
    if ((al_len(seed) === 0n)) {
      return fl;
    } else {
      const inLoop = xaBeX64GcdLoopFix(blks, nb, lblM, seed, 0n);
      if ((inLoop === null)) {
        return nTot;
      } else {
        return xaBeX64GcdMaxLoopPlan(blks, 0n, nb, inLoop, fl);
      }
    }
  }
}

/**
 * Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
 * and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
 */
export function xaBeX64GcdFilterPlan(plan: unknown, fl2: unknown, clearM: unknown, acc: unknown): unknown {
  if ((plan === null)) {
    return reverse(acc);
  } else {
    const p = head(plan);
    const cnt = nth(2n, p);
    if ((cnt <= fl2)) {
      return xaBeX64GcdFilterPlan(tail(plan), fl2, clearM, acc);
    } else {
      return xaBeX64GcdFilterPlan(tail(plan), fl2, clearM, cons([nth(0n, p), (nth(1n, p) & clearM), cnt], acc));
    }
  }
}

/**
 * Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
 * of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
 * safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
 */
export function xaBeX64Gcd(ir: unknown, fr: unknown, cmodIn: unknown, cmodOut: unknown, coldFirst: unknown): unknown {
  if (((!al_truthy(xaBeX64FrCountedP(fr))) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    (!al_truthy(xaCmodO2P(cmodOut))))) {
    return ir;
  } else {
    const nTot = xaBeX64FrNTot(fr);
    const roots = xaBeX64FrSavedRoots(fr);
    const k = xaListLen(roots);
    const sp = ((k < nTot) ? xaBeX64GcdSplit(ir, nTot, roots, k, 0n, null) : null);
    const bodyGcd = ((sp === null) ? null : xaBeX64GcdMarkTraps(nth(2n, sp), null, null));
    const coldIdx = ((sp === null) ? 1073741824n : xaBeX64GcdColdIdx(nth(2n, sp), coldFirst, 0n));
    const dyn = (
      (sp === null)
        ? null
        : xaGcdRunEx([bodyGcd], nTot, k, xaCmodXcmdata(cmodOut), xaCmodXcmdata(cmodIn), new Map(), coldIdx)
    );
    if ((dyn === null)) {
      return ir;
    } else {
      const fl0 = nth(2n, dyn);
      const plan0 = nth(1n, dyn);
      const ekill = nth(3n, dyn);
      const fl = xaBeX64GcdSafeFloor(bodyGcd, coldIdx, plan0, fl0, nTot);
      const init0 = head(dyn);
      const initm = (
        (fl === fl0)
          ? init0
          : (((xaGcdLowmask(fl) & (ekill ^ -1n)) | init0) & (xaGcdLowmask(k) ^ -1n))
      );
      const fullm = (xaGcdLowmask(nTot) & (xaGcdLowmask(k) ^ -1n));
      if (((fl >= nTot) && (initm === fullm))) {
        return ir;
      } else {
        const plan = ((fl >= nTot) ? null : ((fl === fl0) ? plan0 : xaBeX64GcdFilterPlan(plan0, fl, (xaGcdLowmask(fl) ^ -1n), null)));
        const sub = al_wrap((al_wrap((8n * al_wrap((nTot - k)))) + nth(1n, sp)));
        const pre = xaBeX64GcdSetCount(nth(0n, sp), k, fl, null);
        const acc = ((sub > 0n) ? cons([12n, 4n, sub], pre) : pre);
        return reverse(xaGcdRewrite(nth(2n, sp), null, 0n, plan, xaGcdEmitFills(initm, 0n, acc)));
      }
    }
  }
}

/**
 * Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
 * label names -> t) that starts the out-of-line cold code, or a huge index when absent.
 */
export function xaBeX64GcdColdIdx(xs: unknown, coldSpec: unknown, i: unknown): unknown {
  if (((xs === null) || (coldSpec === null))) {
    return 1073741824n;
  } else if (pairp(coldSpec)) {
    if ((!(al_eq(head(coldSpec), 0n)))) {
      return 1073741824n;
    } else if ((al_eq(head(head(xs)), 0n) && al_equal(head(xs), coldSpec))) {
      return i;
    } else {
      return xaBeX64GcdColdIdx(tail(xs), coldSpec, al_wrap((i + 1n)));
    }
  } else if ((al_len(coldSpec) === 0n)) {
    return 1073741824n;
  } else if ((al_eq(head(head(xs)), 0n) && coldSpec.has(nth(1n, head(xs))))) {
    return i;
  } else {
    return xaBeX64GcdColdIdx(tail(xs), coldSpec, al_wrap((i + 1n)));
  }
}

/**
 * Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
 * xa-gcd-run chose (k in running mode, the largest needed count in static mode).
 */
export function xaBeX64GcdSetCount(xs: unknown, k: unknown, c: unknown, acc: unknown): unknown {
  if ((k === c)) {
    return xs;
  } else if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(head(xs), [20n, k])) {
    return xaRevPrepend(acc, cons([20n, c], tail(xs)));
  } else {
    return xaBeX64GcdSetCount(tail(xs), k, c, cons(head(xs), acc));
  }
}

/** Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled. */
export function xaBeX64EmitFnBody(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, fnLblMap: unknown, dataMap: unknown, fnLbl: unknown, entryAliases: unknown, noguardP: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, emitOrd: unknown, target: unknown, cloSelfVids: unknown, cmod1: unknown): unknown {
  return xaBeX64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, null, emitOrd, target, cloSelfVids, cmod1);
}

/** Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`. */
export function xaBeX64SvScanBlks(blks: unknown, i: unknown, n: unknown, fnLblMap: unknown, deps: unknown): unknown {
  if ((i >= n)) {
    return cons(true, deps);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    if ((tm === null)) {
      return xaBeX64SvScanBlks(blks, al_wrap((i + 1n)), n, fnLblMap, deps);
    } else {
      const top0 = xaAirTermOp(tm);
      const top = (stringp(top0) ? top0 : (symbolp(top0) ? symbolToString(top0) : al_str(top0)));
      const targs = xaAirTermArgs(tm);
      if (al_equal(top, "ret")) {
        if ((xaListLen(targs) > 1n)) {
          return cons(null, null);
        } else {
          return xaBeX64SvScanBlks(blks, al_wrap((i + 1n)), n, fnLblMap, deps);
        }
      } else if ((al_equal(top, "tailcall") || al_equal(top, "tailcall.u"))) {
        const flbl = xaBeX64FnLbl(xaAirVCalleeName(targs), fnLblMap);
        return xaBeX64SvScanBlks(blks, al_wrap((i + 1n)), n, fnLblMap, cons(flbl, deps));
      } else if (al_equal(top, "tailcall.rt")) {
        const rnm = xaAirVCalleeName(targs);
        if (al_truthy(xaBeX64PeepRtSvP(rnm))) {
          return xaBeX64SvScanBlks(blks, al_wrap((i + 1n)), n, fnLblMap, deps);
        } else {
          return cons(null, null);
        }
      } else if ((al_equal(top, "tailcall.clo") || al_equal(top, "h.catch-ret"))) {
        return cons(null, null);
      } else {
        return xaBeX64SvScanBlks(blks, al_wrap((i + 1n)), n, fnLblMap, deps);
      }
    }
  }
}

/** Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning. */
export function xaBeX64SvInitLoop(funcs: unknown, fnLblMap: unknown, svM: unknown, deps: unknown): unknown {
  if ((funcs === null)) {
    return cons(svM, deps);
  } else {
    const fn = head(funcs);
    const blks = xaAirFnBlocks(fn);
    const flbl = xaBeX64FnLbl(xaAirFnName(fn), fnLblMap);
    const sr = (
      al_truthy(xaAirFnNoSvClearP(fn))
        ? cons(null, null)
        : xaBeX64SvScanBlks(blks, 0n, xaAirVNblks(blks), fnLblMap, null)
    );
    if (al_truthy(head(sr))) {
      return xaBeX64SvInitLoop(tail(funcs), fnLblMap, mapPut(svM, flbl, true), ((tail(sr) === null) ? deps : cons(cons(flbl, tail(sr)), deps)));
    } else {
      return xaBeX64SvInitLoop(tail(funcs), fnLblMap, svM, deps);
    }
  }
}

/** Check whether every tailcall dependency label in `ds` remains present in `sv-m`. */
export function xaBeX64SvDepsOkP(ds: unknown, svM: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if ((!svM.has(head(ds)))) {
    return null;
  } else {
    return xaBeX64SvDepsOkP(tail(ds), svM);
  }
}

/** One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`. */
export function xaBeX64SvPrunePass(deps: unknown, svM: unknown, keep: unknown, chg: unknown): unknown {
  if ((deps === null)) {
    return [svM, keep, chg];
  } else {
    const ent = head(deps);
    const flbl = head(ent);
    if ((!svM.has(flbl))) {
      return xaBeX64SvPrunePass(tail(deps), svM, keep, chg);
    } else if (al_truthy(xaBeX64SvDepsOkP(tail(ent), svM))) {
      return xaBeX64SvPrunePass(tail(deps), svM, cons(ent, keep), chg);
    } else {
      return xaBeX64SvPrunePass(tail(deps), mapDel(svM, flbl), keep, true);
    }
  }
}

/** Iterate single-value tailcall pruning to a fixed point. */
export function xaBeX64SvFixpoint(deps: unknown, svM: unknown): unknown {
  const pr = xaBeX64SvPrunePass(deps, svM, null, null);
  if (al_truthy(nth(2n, pr))) {
    return xaBeX64SvFixpoint(nth(1n, pr), nth(0n, pr));
  } else {
    return nth(0n, pr);
  }
}

/** Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`. */
export function xaBeX64ComputeSvLbls(funcs: unknown, fnLblMap: unknown): unknown {
  const ir = xaBeX64SvInitLoop(funcs, fnLblMap, new Map(), null);
  if ((tail(ir) === null)) {
    return head(ir);
  } else {
    return xaBeX64SvFixpoint(tail(ir), head(ir));
  }
}

/**
 * Classify a call for transitive GC analysis. Only explicit, audited runtime
 * entries qualify; an instruction-level `nogc` hint is not a transitive proof.
 */
// local
function xaBeX64NogcCallDeps(op: unknown, args: unknown, attrs: unknown, deps: unknown): unknown {
  const callee = xaAirVCalleeName(args);
  if (((callee === null) || al_truthy(xaAirVHasAttrP(attrs, "safepoint")))) {
    return null;
  } else if (al_truthy(xaAirVCallOpP(op))) {
    return cons(callee, (al_eq(deps, true) ? null : deps));
  } else if ((al_truthy(xaBeX64RtNogcP(callee)) &&
    (!(al_truthy(stringEqAt(callee, 0n, "rt_arena_")))) &&
    (!(al_equal(op, "tailcall.rt") && al_truthy(xaBeX64RtVariadicP(callee)))))) {
    return deps;
  } else {
    return null;
  }
}

/**
 * Scan one block's instructions. Dependencies are t (none yet), a nonempty
 * list of callees, or nil for a locally unproved function.
 */
// local
function xaBeX64NogcInstDeps(insts: unknown, i: unknown, n: unknown, deps: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const d1 = ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "call.rt")) ? xaBeX64NogcCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps) : ((al_equal(op, "h.const") || al_equal(op, "h.refine")) ? deps : (al_truthy(stringEqAt(op, 0n, "v.")) ? deps : ((al_truthy(stringEqAt(op, 0n, "l.")) &&
      (!(al_equal(op, "l.alloc") ||
        al_equal(op, "l.alloc.fill") ||
        al_equal(op, "l.gc.poll") ||
        al_equal(op, "l.sys") ||
        al_equal(op, "l.store.wb")))) ? deps : null))));
    return xaBeX64NogcInstDeps(insts, al_wrap((i + 1n)), n, d1);
  }
}

/**
 * Scan every block, including cold overflow paths and tail jumps that leave
 * no MIR safepoint in this frame but can still allocate in the destination.
 */
// local
function xaBeX64NogcBlkDeps(blocks: unknown, i: unknown, n: unknown, deps: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    const d1 = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ? null : ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "tailcall.rt")) ? xaBeX64NogcCallDeps(op, args, xaAirTermAttrs(tm), deps) : ((al_equal(op, "ret") ||
      al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "unreachable")) ? deps : ((al_equal(op, "trap") && (!(al_equal(al_str(xaAirVOpArg1(head(args))), "user")))) ? deps : null))));
    return xaBeX64NogcBlkDeps(blocks, al_wrap((i + 1n)), n, xaBeX64NogcInstDeps(ins, 0n, xaAirVNinsts(ins), d1));
  }
}

/**
 * Collect optimistic candidates and edges. Calls to missing or GC-capable
 * functions are rejected by pruning, while closed recursive cycles survive.
 */
// local
function xaBeX64NogcInit(funcs: unknown, candidates: unknown, edges: unknown): unknown {
  if ((funcs === null)) {
    return cons(candidates, edges);
  } else {
    const fn = head(funcs);
    const nm = xaAirFnName(fn);
    const blocks = xaAirFnBlocks(fn);
    const deps = xaBeX64NogcBlkDeps(blocks, 0n, xaAirVNblks(blocks), true);
    return xaBeX64NogcInit(tail(funcs), (al_truthy(deps) ? mapPut(candidates, nm, true) : candidates), (pairp(deps) ? cons(cons(nm, deps), edges) : edges));
  }
}

/**
 * Prove transitive no-GC over the functions actually supplied to this backend
 * invocation. External callees (including other XAO shards) remain unknown.
 */
export function xaBeX64ComputeNogcFns(funcs: unknown): unknown {
  const init = xaBeX64NogcInit(funcs, new Map(), null);
  return xaBeX64MapOrNil(xaBeX64SvFixpoint(tail(init), head(init)));
}

/**
 * Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
 * and never require GC-rooted argv staging.
 */
export function xaBeX64RtNhrP(callee: unknown): unknown {
  return (
    al_truthy(xaBeX64RtNogcP(callee))
      ? (
        al_bool((!(al_truthy(stringEqAt(callee, 0n, "rt_arena_"))))) &&
        (
          al_bool((!al_truthy(xaBeX64RtVariadicP(callee)))) &&
          (
            al_bool((!(al_equal(callee, "rt_rem_slot")))) &&
            (
              al_bool((!(al_equal(callee, "rt_b_recv_stash_put")))) &&
              (
                al_bool((!(al_equal(callee, "rt_ffi_memset")))) &&
                (
                  al_bool((!(al_equal(callee, "rt_fatal_str")))) &&
                  (
                    al_bool((!(al_equal(callee, "rt_w1d_in_nursery")))) &&
                    (
                      al_bool((!(al_equal(callee, "rt_w1d_vec_writable")))) &&
                      (
                        al_bool((!(al_equal(callee, "rt_w1d_strbuf_writable")))) &&
                        (
                          al_bool((!(al_equal(callee, "rt_b_equal")))) &&
                          (
                            al_bool((!(al_equal(callee, "rt_equal_bool")))) &&
                            (
                              al_bool((!(al_equal(callee, "rt_b_map_get")))) &&
                              (
                                al_bool((!(al_equal(callee, "rt_b_map_has")))) &&
                                (
                                  al_bool((!(al_equal(callee, "rt_b_map_get_raw")))) &&
                                  (
                                    al_bool((!(al_equal(callee, "rt_b_map_has_raw")))) &&
                                    (
                                      al_bool((!(al_equal(callee, "rt_b_map_get_sym_raw")))) &&
                                      (
                                        al_bool((!(al_equal(callee, "rt_b_map_has_sym_raw")))) &&
                                        (
                                          al_bool((!(al_equal(callee, "rt_map_get_str_range")))) &&
                                          (
                                            al_bool((!(al_equal(callee, "rt_b_fx_add")))) &&
                                            (
                                              al_bool((!(al_equal(callee, "rt_b_fx_sub")))) &&
                                              (
                                                al_bool((!(al_equal(callee, "rt_b_fx_mul")))) &&
                                                (al_bool((!(al_equal(callee, "rt_b_fx_div")))) && al_bool((!(al_equal(callee, "rt_b_fx_mod")))))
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
                      )
                    )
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

/** Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled. */
export function xaBeX64LeafFns(funcs: unknown, m: unknown): unknown {
  if ((funcs === null)) {
    return m;
  } else if (al_truthy(xaAirVHasAttrP(xaAirFnAttrs(head(funcs)), "no-tc"))) {
    return xaBeX64LeafFns(tail(funcs), mapPut(m, xaAirFnName(head(funcs)), true));
  } else {
    return xaBeX64LeafFns(tail(funcs), m);
  }
}

/**
 * A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
 * the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
 * treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
 */
export function xaBeX64LeafCallP(op: unknown, callee: unknown, attrs: unknown, leafM: unknown): unknown {
  return (
    (!(leafM === null))
      ? (
        al_equal(op, "call.rt")
          ? (
            leafM.has(callee)
              ? (
                pairp(attrs)
                  ? (() => {
                    const ng = xaAirVGetAttr(attrs, "nogc");
                    return (
                      al_bool((!(ng === null))) &&
                      (
                        al_bool((!(tail(ng) === null))) &&
                        al_bool(((tail(xaAirVAttrEffMask(attrs, 0n, null)) & 28n) === 0n))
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
}

/**
 * Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
 * and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
 */
// local
function xaBeX64NhrCallDeps(op: unknown, args: unknown, attrs: unknown, deps: unknown, leafM: unknown): unknown {
  const callee = xaAirVCalleeName(args);
  if (((callee === null) || al_truthy(xaAirVHasAttrP(attrs, "safepoint")))) {
    return null;
  } else if (al_truthy(xaAirVCallOpP(op))) {
    return cons(callee, (al_eq(deps, true) ? null : deps));
  } else if (al_truthy(xaBeX64RtNhrP(callee))) {
    return deps;
  } else if (al_truthy(xaBeX64LeafCallP(op, callee, attrs, leafM))) {
    return cons(callee, (al_eq(deps, true) ? null : deps));
  } else {
    return null;
  }
}

/** Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get). */
// local
function xaBeX64NhrInstDeps(insts: unknown, i: unknown, n: unknown, deps: unknown, leafM: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const d1 = ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "call.rt")) ? xaBeX64NhrCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps, leafM) : ((al_equal(op, "h.const") || al_equal(op, "h.refine")) ? deps : (al_truthy(stringEqAt(op, 0n, "v.")) ? deps : ((al_truthy(stringEqAt(op, 0n, "l.")) &&
      (!(al_equal(op, "l.alloc") ||
        al_equal(op, "l.alloc.fill") ||
        al_equal(op, "l.gc.poll") ||
        al_equal(op, "l.sys") ||
        al_equal(op, "l.store.wb") ||
        al_equal(op, "l.fp.get") ||
        al_equal(op, "l.arena.enter") ||
        al_equal(op, "l.arena.exit") ||
        al_equal(op, "l.hp.get") ||
        al_equal(op, "l.hp.set") ||
        al_equal(op, "l.hl.get") ||
        al_equal(op, "l.hl.set")))) ? deps : null))));
    return xaBeX64NhrInstDeps(insts, al_wrap((i + 1n)), n, d1, leafM);
  }
}

/** Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls). */
// local
function xaBeX64NhrBlkDeps(blocks: unknown, i: unknown, n: unknown, deps: unknown, leafM: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    const d1 = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ? null : ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "tailcall.rt")) ? xaBeX64NhrCallDeps(op, args, xaAirTermAttrs(tm), deps, leafM) : ((al_equal(op, "ret") ||
      al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "unreachable")) ? deps : ((al_equal(op, "trap") && (!(al_equal(al_str(xaAirVOpArg1(head(args))), "user")))) ? deps : null))));
    return xaBeX64NhrBlkDeps(blocks, al_wrap((i + 1n)), n, xaBeX64NhrInstDeps(ins, 0n, xaAirVNinsts(ins), d1, leafM), leafM);
  }
}

/** Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning. */
// local
function xaBeX64NhrInit(funcs: unknown, candidates: unknown, edges: unknown, leafM: unknown): unknown {
  if ((funcs === null)) {
    return cons(candidates, edges);
  } else {
    const fn = head(funcs);
    const nm = xaAirFnName(fn);
    const blocks = xaAirFnBlocks(fn);
    const deps = xaBeX64NhrBlkDeps(blocks, 0n, xaAirVNblks(blocks), true, leafM);
    return xaBeX64NhrInit(tail(funcs), (al_truthy(deps) ? mapPut(candidates, nm, true) : candidates), (pairp(deps) ? cons(cons(nm, deps), edges) : edges), leafM);
  }
}

/**
 * Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
 * directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
 */
export function xaBeX64ComputeNhrFns(funcs: unknown): unknown {
  const init = xaBeX64NhrInit(funcs, new Map(), null, xaBeX64LeafFns(funcs, new Map()));
  return xaBeX64MapOrNil(xaBeX64SvFixpoint(tail(init), head(init)));
}

/** Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies). */
export function xaBeX64MkNhrCtx(funcs: unknown, target: unknown): unknown {
  if (((target === null) || (!(al_equal(xaAirRaTgtName(target), "x86-64"))))) {
    return null;
  } else {
    const nhr = xaBeX64ComputeNhrFns(funcs);
    if ((nhr === null)) {
      return null;
    } else {
      return cons(nhr, xaAirRaTargetX64ForNhr(target));
    }
  }
}

/** True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks). */
// local
function xaBeX64NhrAllSelfP(deps: unknown, selfNm: unknown): unknown {
  if ((deps === null)) {
    return true;
  } else if (al_equal(head(deps), selfNm)) {
    return xaBeX64NhrAllSelfP(tail(deps), selfNm);
  } else {
    return null;
  }
}

/**
 * Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
 * or purely self-recursive functions.
 */
export function xaBeX64FnLocalNhrP(airFn: unknown): unknown {
  const blocks = xaAirFnBlocks(airFn);
  const deps = xaBeX64NhrBlkDeps(blocks, 0n, xaAirVNblks(blocks), true, null);
  if ((deps === null)) {
    return null;
  } else if (al_eq(deps, true)) {
    return true;
  } else {
    return xaBeX64NhrAllSelfP(deps, xaAirFnName(airFn));
  }
}

/**
 * Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
 * leaves called from inside the module), or nil.
 */
export function xaBeX64IpraInit(funcs: unknown, nhrCtx: unknown): unknown {
  const nhr = (pairp(nhrCtx) ? head(nhrCtx) : null);
  if ((!al_truthy(xaCmodMapP(nhr)))) {
    return null;
  } else {
    const leafM = xaBeX64IpraLeafSet(funcs, nhr, new Map());
    if ((al_len(leafM) === 0n)) {
      return null;
    } else {
      return [leafM, new Map(), new Map(), xaBeX64IpraCallees(funcs, leafM, new Map())];
    }
  }
}

/** Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p). */
export function xaBeX64IpraCallees(funcs: unknown, leafM: unknown, m: unknown): unknown {
  if ((funcs === null)) {
    return m;
  } else {
    const blocks = xaAirFnBlocks(head(funcs));
    return xaBeX64IpraCallees(tail(funcs), leafM, xaBeX64IpraCalleesBlks(blocks, 0n, xaAirVNblks(blocks), leafM, m));
  }
}

/** Block walk of xa-be-x64-ipra-callees. */
export function xaBeX64IpraCalleesBlks(blocks: unknown, i: unknown, n: unknown, leafM: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blocks, i));
    return xaBeX64IpraCalleesBlks(blocks, al_wrap((i + 1n)), n, leafM, xaBeX64IpraCalleesInsts(insts, 0n, xaAirVNinsts(insts), leafM, m));
  }
}

/** Instruction walk of xa-be-x64-ipra-callees. */
export function xaBeX64IpraCalleesInsts(insts: unknown, j: unknown, n: unknown, leafM: unknown, m: unknown): unknown {
  if ((j >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, j);
    const args = xaAirInstArgs(ins);
    const callee = (pairp(args) ? xaAirVCalleeName(args) : null);
    return xaBeX64IpraCalleesInsts(insts, al_wrap((j + 1n)), n, leafM, (
      (stringp(callee) &&
        al_truthy(xaBeX64LeafCallP(al_str(xaAirInstOp(ins)), callee, xaAirInstAttrs(ins), leafM)))
        ? mapPut(m, callee, true)
        : m
    ));
  }
}

/** True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local). */
export function xaCmodMapP(m: unknown): unknown {
  return (
    al_bool((!(m === null))) &&
    (al_bool((!symbolp(m))) && (al_bool((!pairp(m))) && al_bool((al_len(m) > 0n))))
  );
}

/**
 * Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
 * whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
 * which the narrowed clobbers never list).
 */
export function xaBeX64IpraLeafSet(funcs: unknown, nhr: unknown, m: unknown): unknown {
  if ((funcs === null)) {
    return m;
  } else if ((al_truthy(xaAirVHasAttrP(xaAirFnAttrs(head(funcs)), "no-tc")) &&
    nhr.has(xaAirFnName(head(funcs))) &&
    al_truthy(xaBeX64IpraIntParamsP(xaAirFnParams(head(funcs)))) &&
    al_truthy(xaBeX64IpraIntTysP(xaAirFnRets(head(funcs)))))) {
    return xaBeX64IpraLeafSet(tail(funcs), nhr, mapPut(m, xaAirFnName(head(funcs)), true));
  } else {
    return xaBeX64IpraLeafSet(tail(funcs), nhr, m);
  }
}

/** True for the integer and raw-pointer AIR types that travel in GPRs only. */
export function xaBeX64IpraIntTyP(ty: unknown): unknown {
  const t0 = (stringp(ty) ? ty : al_str(ty));
  return (
    al_equal(t0, "i64") ||
    (
      al_equal(t0, "i32") ||
      (al_equal(t0, "i16") || (al_equal(t0, "i8") || (al_equal(t0, "b1") || al_equal(t0, "ptr"))))
    )
  );
}

/** True when every type in the list is an integer or raw pointer type. */
export function xaBeX64IpraIntTysP(tys: unknown): unknown {
  if ((tys === null)) {
    return true;
  } else if (al_truthy(xaBeX64IpraIntTyP(head(tys)))) {
    return xaBeX64IpraIntTysP(tail(tys));
  } else {
    return null;
  }
}

/** True when every `(name type)` parameter has an integer or raw pointer type. */
export function xaBeX64IpraIntParamsP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && al_truthy(xaBeX64IpraIntTyP(nth(1n, head(ps)))))) {
    return xaBeX64IpraIntParamsP(tail(ps));
  } else {
    return null;
  }
}

/** True when every call argument is an integer literal or an integer/pointer variable. */
export function xaBeX64IpraIntArgsP(args: unknown, valtbl: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("imm-i"))) {
    return xaBeX64IpraIntArgsP(tail(args), valtbl);
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("var")) &&
    al_truthy(xaBeX64IpraIntTyP(xaAirVOpType(head(args), valtbl))))) {
    return xaBeX64IpraIntArgsP(tail(args), valtbl);
  } else {
    return null;
  }
}

/** True when every `(name type)` destination has an integer or raw pointer type. */
export function xaBeX64IpraIntDstsP(ds: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if (al_truthy(xaBeX64IpraIntTyP(xaAirVDstType(head(ds))))) {
    return xaBeX64IpraIntDstsP(tail(ds));
  } else {
    return null;
  }
}

/** Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR. */
export function xaBeX64IpraRecord(ipra: unknown, fn: unknown, ir: unknown): unknown {
  if (((ipra === null) || (!(al_vec_ref(ipra, 0n)).has(xaAirFnName(fn))))) {
    return ipra;
  } else {
    const mask = xaBeX64IpraIrMask(ir, xaBeX64IpraOwnLbls(ir, new Map()), al_vec_ref(ipra, 2n), 0n);
    if ((mask < 0n)) {
      return ipra;
    } else {
      return [
        al_vec_ref(ipra, 0n),
        mapPut(al_vec_ref(ipra, 1n), xaAirFnName(fn), mask),
        xaBeX64IpraPutLbls(ir, mask, al_vec_ref(ipra, 2n)),
        al_vec_ref(ipra, 3n)
      ];
    }
  }
}

/** String labels defined in a function's IR (its entry label and aliases). */
export function xaBeX64IpraOwnLbls(ir: unknown, m: unknown): unknown {
  if ((ir === null)) {
    return m;
  } else if (((head(head(ir)) === 0n) && stringp(nth(1n, head(ir))))) {
    return xaBeX64IpraOwnLbls(tail(ir), mapPut(m, nth(1n, head(ir)), true));
  } else {
    return xaBeX64IpraOwnLbls(tail(ir), m);
  }
}

/** Maps every string label defined in `ir` to `mask`. */
export function xaBeX64IpraPutLbls(ir: unknown, mask: unknown, m: unknown): unknown {
  if ((ir === null)) {
    return m;
  } else if (((head(head(ir)) === 0n) && stringp(nth(1n, head(ir))))) {
    return xaBeX64IpraPutLbls(tail(ir), mask, mapPut(m, nth(1n, head(ir)), mask));
  } else {
    return xaBeX64IpraPutLbls(tail(ir), mask, m);
  }
}

/**
 * Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
 * no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
 */
export function xaBeX64IpraTgtMask(tgt: unknown, own: unknown, lblM: unknown): unknown {
  if (numberp(tgt)) {
    return 0n;
  } else if ((!stringp(tgt))) {
    return -1n;
  } else if (own.has(tgt)) {
    return 0n;
  } else if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
    return 0n;
  } else if (lblM.has(tgt)) {
    return (lblM.get(tgt) ?? null);
  } else {
    return -1n;
  }
}

/**
 * GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
 * an FP/SIMD register.
 */
export function xaBeX64IpraInsMask(ins: unknown, own: unknown, lblM: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 9n:
    {
      return xaBeX64IpraTgtMask(nth(1n, ins), own, lblM);
    }
    case 5n:
    case 6n:
    {
      return xaBeX64IpraTgtMask(nth(2n, ins), own, lblM);
    }
    case 7n:
    case 8n:
    {
      return xaBeX64IpraTgtMask(nth(1n, ins), own, lblM);
    }
    case 20n:
    case 21n:
    case 75n:
    {
      return 0n;
    }
    case 18n:
    case 19n:
    case 57n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 79n:
    case 92n:
    {
      return -1n;
    }
    default:
    {
      return xaBeX64CcwInsGprMask(ins);
    }
  }
}

/**
 * Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
 * every function's own frame), or -1 as soon as one instruction is unknown.
 */
export function xaBeX64IpraIrMask(ir: unknown, own: unknown, lblM: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return (acc & 4039n);
  } else {
    const m = xaBeX64IpraInsMask(head(ir), own, lblM);
    if ((m < 0n)) {
      return -1n;
    } else {
      return xaBeX64IpraIrMask(tail(ir), own, lblM, (acc | m));
    }
  }
}

/** Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated). */
export function xaBeX64IpraGprName(r: unknown): unknown {
  switch (r) {
    case 0n:
    {
      return "rax";
    }
    case 1n:
    {
      return "rcx";
    }
    case 2n:
    {
      return "rdx";
    }
    case 6n:
    {
      return "rsi";
    }
    case 7n:
    {
      return "rdi";
    }
    case 8n:
    {
      return "r8";
    }
    case 9n:
    {
      return "r9";
    }
    case 10n:
    {
      return "r10";
    }
    default:
    {
      return null;
    }
  }
}

/** Register names for the bits of `mask` among `regs`. */
export function xaBeX64IpraMaskNames(regs: unknown, mask: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return reverse(acc);
  } else if (((mask & al_wrap((1n << (head(regs) & 63n)))) === 0n)) {
    return xaBeX64IpraMaskNames(tail(regs), mask, acc);
  } else {
    return xaBeX64IpraMaskNames(tail(regs), mask, cons(xaBeX64IpraGprName(head(regs)), acc));
  }
}

/** Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup. */
export function xaBeX64IpraArgMask(n: unknown): unknown {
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

/**
 * Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
 * xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
 */
export function xaBeX64IpraApply(mir: unknown, airFn: unknown, ipraM: unknown): unknown {
  const blocks = xaAirFnBlocks(airFn);
  if (((ipraM === null) ||
    (al_len(ipraM) === 0n) ||
    al_truthy(xaAirRaBlocksHaveHandlerP(blocks, 0n, xaAirVNblks(blocks))))) {
    return mir;
  } else {
    const mfn = nth(0n, mir);
    return cons(
      vecSet(
        mfn,
        3n,
        xaBeX64IpraApplyBlks(blocks, 0n, xaAirVNblks(blocks), xaAirRaMfnBlks(mfn), ipraM, xaAirFnValtbl(airFn))
      ),
      tail(mir)
    );
  }
}

/** Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector. */
export function xaBeX64IpraApplyBlks(blocks: unknown, i: unknown, n: unknown, mblks: unknown, ipraM: unknown, valtbl: unknown): unknown {
  if ((i >= n)) {
    return mblks;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blocks, i));
    const mb = al_vec_ref(mblks, i);
    const ms = xaAirRaMblkMinsts(mb);
    const ms1 = xaBeX64IpraApplyInsts(insts, 0n, xaAirVNinsts(insts), ms, ipraM, valtbl);
    return xaBeX64IpraApplyBlks(blocks, al_wrap((i + 1n)), n, (al_eq(ms1, ms) ? mblks : vecSet(mblks, i, vecSet(mb, 4n, ms1))), ipraM, valtbl);
  }
}

/**
 * Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
 * the updated instruction vector.
 */
export function xaBeX64IpraApplyInsts(insts: unknown, j: unknown, n: unknown, minsts: unknown, ipraM: unknown, valtbl: unknown): unknown {
  if ((j >= n)) {
    return minsts;
  } else {
    const mi = al_vec_ref(minsts, j);
    const mask = xaBeX64IpraSiteMask(xaAirVInstAt(insts, j), mi, ipraM, valtbl);
    return xaBeX64IpraApplyInsts(insts, al_wrap((j + 1n)), n, (
      (mask >= 0n)
        ? vecSet(
          minsts,
          j,
          xaAirRaMkMinst(
            al_vec_ref(mi, 0n),
            al_vec_ref(mi, 1n),
            al_vec_ref(mi, 2n),
            cons("flags", xaBeX64IpraMaskNames([0n, 1n, 2n, 6n, 7n, 8n, 9n, 10n], mask, null)),
            0n
          )
        )
        : minsts
    ), ipraM, valtbl);
  }
}

/**
 * Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
 * integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
 * cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
 * stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
 */
export function xaBeX64IpraSiteMask(ins: unknown, mi: unknown, ipraM: unknown, valtbl: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const callee = (pairp(args) ? xaAirVCalleeName(args) : null);
  if ((stringp(callee) &&
    ipraM.has(callee) &&
    (al_vec_ref(mi, 4n) === 2n) &&
    (xaListLen(tail(args)) <= 6n) &&
    al_truthy(xaBeX64IpraIntArgsP(tail(args), valtbl)) &&
    al_truthy(xaBeX64IpraIntDstsP(xaAirInstDsts(ins))) &&
    al_truthy(xaBeX64LeafCallP(al_str(xaAirInstOp(ins)), callee, xaAirInstAttrs(ins), ipraM)))) {
    return ((ipraM.get(callee) ?? null) | (1n | xaBeX64IpraArgMask(xaListLen(tail(args)))));
  } else {
    return -1n;
  }
}

/** Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts. */
export function xaBeX64CompileFnWithFactsNhr(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  return xaBeX64CompileFnWithFactsIpra(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, nogcFns, nhrCtx, null);
}

/** As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`. */
export function xaBeX64CompileFnWithFactsIpra(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, nogcFns: unknown, nhrCtx: unknown, ipraM: unknown): unknown {
  const wideSite = xaBeX64WideAbiSite(airLFn);
  if ((wideSite === null)) {
    return xaBeX64CompileFnRaSvTdIpra(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, null, nogcFns, nhrCtx, ipraM);
  } else {
    return xaAirErr(("x64 SIMD: 256-bit vector crosses a function boundary as " + (wideSite + (" in " + al_str(xaAirFnName(airLFn))))));
  }
}

/** Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check). */
// local
function xaBeX64CompileFnWithFacts(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, nogcFns: unknown): unknown {
  return xaBeX64CompileFnWithFactsNhr(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, nogcFns, sym("local"));
}

/**
 * Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
 * a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
 */
export function xaBeX64CompileFnWithTgt(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown): unknown {
  return xaBeX64CompileFnWithFacts(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, null, null);
}

/** An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups. */
export function xaBeX64MapOrNil(m: unknown): unknown {
  if ((al_len(m) === 0n)) {
    return null;
  } else {
    return m;
  }
}

/**
 * MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
 * safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
 * is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
 * larger. The O(N) fast allocator does neither.
 */
export function xaBeX64RaRemat(airFn0: unknown, fastRaP: unknown, checkP: unknown, target: unknown, nogcFns: unknown): unknown {
  return xaBeX64RaRematIpra(airFn0, fastRaP, checkP, target, nogcFns, null);
}

/**
 * xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
 * function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
 * without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
 * load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
 * (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
 */
export function xaBeX64RaRematIpra(airFn00: unknown, fastRaP: unknown, checkP: unknown, target: unknown, nogcFns: unknown, ipraM: unknown): unknown {
  const dual = xaAirOptLvAvx2P(airFn00);
  const r = (
    (al_truthy(dual) && al_truthy(fastRaP))
      ? null
      : xaBeX64RaRematCore(airFn00, fastRaP, checkP, target, nogcFns, ipraM)
  );
  if ((al_truthy(dual) &&
    ((r === null) ||
      al_truthy(xaBeX64WideUnloweredP(nth(0n, r), nth(1n, nth(1n, r)), xaAirRaResLocMap(nth(2n, r))))))) {
    return xaBeX64RaRematCore(xaAirOptLvAvx2StripFn(airFn00), fastRaP, checkP, target, nogcFns, ipraM);
  } else {
    return r;
  }
}

/**
 * xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
 * first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
 */
export function xaBeX64RaRematCore(airFn00: unknown, fastRaP: unknown, checkP: unknown, target: unknown, nogcFns: unknown, ipraM: unknown): unknown {
  const airFn0 = xaBeX64VsibFoldFn(xaAirLR1wFn(airFn00));
  const airFn = (al_truthy(fastRaP) ? airFn0 : xaAirRaRematPresplit(airFn0, target));
  const mir0 = xaBeX64IpraApply(xaBeX64BuildMirNogc(airFn, target, nogcFns), airFn, ipraM);
  const ra0 = (
    al_truthy(fastRaP)
      ? xaAirRaAllocateFastOpts(nth(0n, mir0), target, checkP)
      : xaAirRaAllocateOpts(nth(0n, mir0), target, checkP)
  );
  const fn1 = (al_truthy(fastRaP) ? null : xaAirRaRematFn(airFn, nth(0n, mir0), ra0, target));
  if ((fn1 === null)) {
    return [airFn, mir0, ra0];
  } else {
    const mir1 = xaBeX64IpraApply(xaBeX64BuildMirNogc(fn1, target, nogcFns), fn1, ipraM);
    const ra1 = xaAirRaAllocateOpts(nth(0n, mir1), target, checkP);
    if (al_truthy(xaAirRaRematBetterP(ra0, ra1))) {
      return [fn1, mir1, ra1];
    } else {
      return [airFn, mir0, ra0];
    }
  }
}

/**
 * Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
 * `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
 */
export function xaBeX64CompileFnRaSvTdNhr(airLFn0: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target0: unknown, svM: unknown, td: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  return xaBeX64CompileFnRaSvTdIpra(airLFn0, fnLblMap, dataMap, cmod, fastRaP, checkP, target0, svM, td, nogcFns, nhrCtx, null);
}

/** Attach internal proof metadata once per module compilation, never under a user function's string key. */
export function xaBeX64FpxLabelMap(labels: unknown): unknown {
  const m = ((labels === null) ? new Map() : labels);
  if (m.has(sym("xa-fpx-preconditions"))) {
    return m;
  } else {
    return mapPut(m, sym("xa-fpx-preconditions"), xaBeX64FpxUserTable());
  }
}

/** Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key. */
export function xaBeX64CompileFnRaSvTdIpra(airLFn0: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target0: unknown, svM: unknown, td: unknown, nogcFns: unknown, nhrCtx: unknown, ipraM: unknown): unknown {
  const rt = (al_truthy(fnLblMap) ? (fnLblMap.get(sym("xa-fpx-runtime-preconditions")) ?? null) : null);
  const p = (
    al_truthy(rt)
      ? rt
      : (al_truthy(fnLblMap) ? (fnLblMap.get(sym("xa-fpx-preconditions")) ?? null) : null)
  );
  return xaBeX64CompileFnLegalized(xaBeX64LegalizeFpx(airLFn0, p, al_bool((!(rt === null)))), fnLblMap, dataMap, cmod, fastRaP, checkP, target0, svM, td, nogcFns, nhrCtx, ipraM);
}

/** Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first. */
export function xaBeX64CompileFnLegalized(airLFn0: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target0: unknown, svM: unknown, td: unknown, nogcFns: unknown, nhrCtx: unknown, ipraM: unknown): unknown {
  if ((al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "x64-hw-leaf")) &&
    ((td === null) || (!al_truthy(xaTgtWindowsP(td)))))) {
    return xaX64CompileMediaLeaf(xaAirFnName(airLFn0), cmod);
  } else if ((al_equal(xaAirFnName(airLFn0), "rt_sha1_blocks_shani") &&
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "hw-sha1")) &&
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "noguard")) &&
    ((td === null) || (!al_truthy(xaTgtWindowsP(td)))))) {
    const bl = xaBeX64ReserveBlkLbls(2n, cmod);
    return xaAirOk(
      [
        xaBeX64Sha1HwIr(xaBeX64FnLbl("rt_sha1_blocks_shani", fnLblMap), head(bl), al_wrap((head(bl) + 1n))),
        tail(bl),
        [0n, 0n, 0n, sym("fast"), (al_truthy(checkP) ? [null, 0n, true, 0n] : null)]
      ]
    );
  } else {
    const fn0Name = xaAirFnName(airLFn0);
    const nhrTag = (pairp(nhrCtx) ? head(nhrCtx) : nhrCtx);
    const nhrTgt = (pairp(nhrCtx) ? tail(nhrCtx) : null);
    const isNhr = (
      (!al_truthy(fastRaP))
        ? (
          (!al_truthy(xaCmodSandboxP(cmod)))
            ? (
              al_equal(xaAirRaTgtName(target0), "x86-64")
                ? (al_eq(nhrTag, sym("local")) ? xaBeX64FnLocalNhrP(airLFn0) : ((nhrTag === null) ? null : al_bool(nhrTag.has(fn0Name))))
                : null
            )
            : null
        )
        : null
    );
    const target = (al_truthy(isNhr) ? ((nhrTgt === null) ? xaAirRaTargetX64ForNhr(target0) : nhrTgt) : target0);
    const effNogc = ((!al_truthy(isNhr)) ? nogcFns : ((nogcFns === null) ? mapPut(new Map(), fn0Name, true) : (nogcFns.has(fn0Name) ? nogcFns : mapPut(nogcFns, fn0Name, true))));
    const rm = xaBeX64RaRematIpra(airLFn0, fastRaP, checkP, target, effNogc, ipraM);
    const airLFn = nth(0n, rm);
    const mirRes = nth(1n, rm);
    const mfn = nth(0n, mirRes);
    const vmap = nth(1n, mirRes);
    const vrepM = nth(2n, mirRes);
    const bmap = nth(3n, mirRes);
    const cloSelfVids = nth(4n, mirRes);
    const raRes = nth(2n, rm);
    const raChk = (al_truthy(checkP) ? xaAirRaCheckResult(mfn, target, raRes) : [true, null]);
    if ((nth(0n, raChk) === null)) {
      return xaAirErr(("Post-RA check failed in " + (xaAirFnName(airLFn) + (": " + xaBeX64JoinErrs(nth(1n, raChk))))));
    } else {
      const fname = xaAirFnName(airLFn);
      const fnLbl = xaBeX64FnLbl(fname, fnLblMap);
      const fattrs = xaAirFnAttrs(airLFn);
      const noguardP = xaAirVHasAttrP(fattrs, "noguard");
      const entryAliases = xaBeX64FnEntryAliases(fattrs, null);
      const blks = xaAirFnBlocks(airLFn);
      const nblks = xaAirVNblks(blks);
      const blRes = xaBeX64ReserveBlkLbls(nblks, cmod);
      const blkLblMap = head(blRes);
      const cmod1 = tail(blRes);
      const locMap = xaAirRaResLocMap(raRes);
      const useCntM = xaBeX64CountFnUses(blks, nblks, vmap, al_len(xaAirRaMfnVregs(mfn)));
      const bjoinM = xaBeX64MapOrNil(xaBeX64BuildBoolJoins(blks, 0n, nblks, useCntM, new Map()));
      const emitOrd = xaBeX64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, null, null);
      const fr0 = xaBeX64FrWithScratch(xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, sym("try-frameless")), target);
      const res0 = xaBeX64EmitFnBodySvTd(airLFn, raRes, locMap, vmap, fr0, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1, svM, td);
      const needRetry = (al_truthy(xaBeX64FrFramelessP(fr0)) ? xaBeX64IrUsesNegRbpP(head(res0)) : null);
      const fr = (
        al_truthy(needRetry)
          ? xaBeX64FrWithScratch(xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, sym("force-frame")), target)
          : fr0
      );
      const res1 = (
        al_truthy(needRetry)
          ? xaBeX64EmitFnBodySvTd(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1, svM, td)
          : res0
      );
      const irList = head(res1);
      const newCmod = tail(res1);
      const nVregs = al_len(xaAirRaMfnVregs(mfn));
      const nGcSlots = xaBeX64FrNTot(fr);
      const totBytes = xaBeX64FrTotBytes(fr);
      const pushi0 = xaBeX64IrFirstPushi(irList);
      const nGcMin = (
        (numberp(pushi0) && (pushi0 < nGcSlots) && al_truthy(xaCmodO2P(cmod1)))
          ? xaListLen(xaBeX64FrSavedRoots(fr))
          : nGcSlots
      );
      const minGuard = (al_truthy(xaBeX64FrFramelessP(fr)) ? 0n : al_wrap((totBytes + 16n)));
      const chk = (
        al_truthy(checkP)
          ? xaBeX64CheckIrFull(irList, xaBeX64FrCountedP(fr), nGcMin, noguardP, minGuard)
          : cons(true, null)
      );
      if ((head(chk) === null)) {
        return xaAirErr(("Post-emission IR check failed in " + (fname + (": " + xaBeX64JoinErrs(tail(chk))))));
      } else {
        return xaAirOk(
          [
            irList,
            newCmod,
            [
              nVregs,
              nGcSlots,
              totBytes,
              xaAirRaResMode(raRes),
              (al_truthy(checkP) ? [xaBeX64FrCountedP(fr), nGcMin, noguardP, minGuard] : null)
            ]
          ]
        );
      }
    }
  }
}

/**
 * Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
 * the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
 */
export function xaBeX64FinalIrErr(fname: unknown, ir: unknown, meta: unknown): unknown {
  const ca = xaNthSafe(4n, meta);
  const chk = (
    pairp(ca)
      ? xaBeX64CheckIrFull(ir, nth(0n, ca), nth(1n, ca), nth(2n, ca), nth(3n, ca))
      : cons(null, ["no post-emission frame facts"])
  );
  if (al_truthy(head(chk))) {
    return null;
  } else {
    return ("Post-peephole IR check failed in " + (fname + (": " + xaBeX64JoinErrs(tail(chk)))));
  }
}

/** Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`. */
export function xaBeX64CompileFnRaSvTd(airLFn0: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, td: unknown, nogcFns: unknown): unknown {
  return xaBeX64CompileFnRaSvTdNhr(airLFn0, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, td, nogcFns, sym("local"));
}

/** Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`. */
export function xaBeX64CompileFnRaSv(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown): unknown {
  return xaBeX64CompileFnRaSvTd(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, null, null);
}

/**
 * Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
 * emission with automatic framed retry on negative-rbp access, and IR check.
 */
export function xaBeX64CompileFnRa(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown): unknown {
  return xaBeX64CompileFnRaSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, null);
}

/** Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags. */
export function xaBeX64CompileFnOpts(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown): unknown {
  return xaBeX64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64());
}

/** Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled. */
export function xaBeX64CompileFn(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown): unknown {
  return xaBeX64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true);
}

/** Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering. */
export function xaBeX64BuildDataMapLoop(entries: unknown, dm: unknown): unknown {
  if ((entries === null)) {
    return dm;
  } else {
    const d = head(entries);
    return xaBeX64BuildDataMapLoop(tail(entries), mapPut(dm, al_str(nth(0n, d)), [al_str(nth(1n, d)), nth(2n, d)]));
  }
}

/**
 * `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
 * and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
 */
export function xaBeX64DataQuote(kind: unknown, lbl: unknown, payload: unknown, cm: unknown): unknown {
  if ((al_equal(kind, "vec") ||
    (al_equal(kind, "f64") &&
      f64p(payload) &&
      (xaBeX64FloatSpecialBits(f64ToStr(payload)) === null)))) {
    const hit = xaCmodQuoteLblGet(lbl, payload, cm);
    if ((hit === null)) {
      return xaCmodAddQuoteLbl(lbl, payload, xaBeX64NormQval(payload), cm);
    } else {
      return cons(hit, cm);
    }
  } else {
    return xaCmodAddQuote(xaBeX64NormQval(payload), cm);
  }
}

/**
 * Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
 * the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
 * caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
 */
// local
function xaBeX64CompileModLoopFacts(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, nogcFns: unknown, nhrCtx: unknown, ipra: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return xaAirOk([reverse(acc), cmod]);
  } else {
    const res = xaBeX64CompileFnWithFactsIpra(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, nogcFns, nhrCtx, ((ipra === null) ? null : al_vec_ref(ipra, 1n)));
    if (al_truthy(xaAirErrP(res))) {
      return res;
    } else {
      const payload = tail(res);
      const fnIr = nth(0n, payload);
      const cmod1 = nth(1n, payload);
      const e = (
        al_truthy(checkP)
          ? xaBeX64FinalIrErr(xaAirFnName(head(funcs)), xaPeepholeForMod(fnIr, cmod1), nth(2n, payload))
          : null
      );
      if (al_truthy(e)) {
        return xaAirErr(e);
      } else {
        return xaBeX64CompileModLoopFacts(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, target, svM, nogcFns, nhrCtx, xaBeX64IpraRecord(ipra, head(funcs), fnIr), cons(xaBeX64IpraAlign(ipra, head(funcs), fnIr), acc));
      }
    }
  }
}

/**
 * Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
 * leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
 */
export function xaBeX64IpraAlign(ipra: unknown, fn: unknown, ir: unknown): unknown {
  if (((ipra === null) || (!(al_vec_ref(ipra, 3n)).has(xaAirFnName(fn))))) {
    return ir;
  } else {
    return cons([191n], ir);
  }
}

/** Compute the GC and no-heap-regs facts once for all functions supplied to the module backend. */
export function xaBeX64CompileModLoopTgtSv(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, svM: unknown, acc: unknown): unknown {
  const nhrCtx = xaBeX64MkNhrCtx(funcs, target);
  return xaBeX64CompileModLoopFacts(funcs, xaBeX64FpxLabelMap(fnLblMap), dataMap, cmod, fastRaP, checkP, target, svM, xaBeX64ComputeNogcFns(funcs), nhrCtx, (al_truthy(fastRaP) ? null : xaBeX64IpraInit(funcs, nhrCtx)), acc);
}

/** Compile every function in an AIR-L module sequentially using a hoisted target descriptor. */
export function xaBeX64CompileModLoopTgt(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, acc: unknown): unknown {
  return xaBeX64CompileModLoopTgtSv(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, target, null, acc);
}

/** Compile every function in an AIR-L module sequentially while threading updated cmod intern tables. */
export function xaBeX64CompileModLoopOpts(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, acc: unknown): unknown {
  return xaBeX64CompileModLoopTgtSv(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64(), xaBeX64ComputeSvLbls(funcs, fnLblMap), acc);
}

/** Compile a module's function list with post-RA and post-emission checks enabled. */
export function xaBeX64CompileModLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, acc: unknown): unknown {
  return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc);
}

/** Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags. */
export function xaBeX64CompileModFullOpts(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown, allowPrivP: unknown, verifyP: unknown, checkP: unknown): unknown {
  const vres = (al_truthy(verifyP) ? xaAirVerifyModOpts(airLMod, allowPrivP) : [true, null]);
  if ((nth(0n, vres) === null)) {
    return xaAirErr(("AIR module verification failed: " + xaBeX64JoinErrs(nth(1n, vres))));
  } else {
    const dm = xaBeX64BuildDataMapLoop(xaAirModData(airLMod), new Map());
    return xaBeX64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, null);
  }
}

/** Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission. */
export function xaBeX64CompileModOpts(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown, allowPrivP: unknown): unknown {
  return xaBeX64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true);
}

/** Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR. */
export function xaBeX64CompileMod(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown): unknown {
  return xaBeX64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, null);
}

/**
 * Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
 * backend (exercising module-wide nogc propagation).
 */
/** @caps (!io !fs-rw) */
export function xaBeX64NogcFixtureCli(): unknown {
  const args = xaObjCliAfterDd(sysArgv());
  const parsed = xaAirParseStr(readFile(head(args)));
  const md = (al_truthy(xaAirErrP(parsed)) ? (() => { throw new Error(tail(parsed)); })() : tail(parsed));
  const cm = xaCmodNew();
  const r = xaBeX64CompileModOpts(md, new Map(), cm, null, true);
  const irs = (al_truthy(xaAirErrP(r)) ? (() => { throw new Error(tail(r)); })() : head(tail(r)));
  const code = xaNormInsts(xaObjFlattenIrsRev(irs, null));
  const defs = xaObjX64CollectDefs(code, new Map());
  const exts = xaObjX64CollectExts(code, defs, new Map(), null);
  const obj = xaEmitX64ObjBundle(code, null, 0n, null, exts, null);
  xaObjWriteFile(head(tail(args)), xaObjElfEmit(obj));
  return 0n;
}

/** Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary. */
export function xaBeX64EmitAirRawElf(forms: unknown): unknown {
  const pr = xaAirParseMod(head(forms));
  const unit = (
    (al_truthy(head(pr)) && al_truthy(nth(3n, forms)))
      ? xaAirRtLinkFixture(tail(pr))
      : cons(tail(pr), new Map())
  );
  const cr = (
    al_truthy(head(pr))
      ? xaBeX64CompileModOpts(head(unit), tail(unit), xaCmodNew(), null, true)
      : xaAirErr(("parse: " + al_str(tail(pr))))
  );
  if (al_truthy(xaAirErrP(cr))) {
    throw new Error(("xa-be-x64-emit-air-raw-elf: " + al_str(tail(cr))));
  } else {
    const drv = xaNormInsts(head(tail(forms)));
    const dat = xaAppendFast(xaNormInsts(nth(2n, forms)), xaNormInsts(reverse(xaCmodXcmdata(nth(1n, tail(cr))))));
    const code = xaAppendFast(drv, xaNormInsts(xaObjFlattenIrsRev(nth(0n, tail(cr)), null)));
    return xaEmitElfPacked(code, dat, 0n);
  }
}

/** Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist. */
export function xaBeX64JitExtTbl(symalist: unknown, tbl: unknown): unknown {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeX64JitExtTbl(tail(symalist), mapPut(tbl, head(ent), tail(ent)));
  }
}

/**
 * Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
 * reference to a local definition can never be pre-bound to a same-named runtime address.
 */
export function xaBeX64JitSeedTbl(symalist: unknown, localLbls: unknown, tbl: unknown): unknown {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeX64JitSeedTbl(tail(symalist), localLbls, (localLbls.has(head(ent)) ? tbl : xaLblPut(head(ent), tail(ent), tbl)));
  }
}

/** Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`. */
export function xaBeX64JitLookupExt(sym_2: unknown, extTbl: unknown): unknown {
  const hit = (extTbl.get(sym_2) ?? null);
  if ((hit === null)) {
    throw new Error(("Unknown x86-64 JIT symbol: " + al_str(sym_2)));
  } else {
    return hit;
  }
}

/**
 * True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
 * reaches `addr` without signed 32-bit displacement overflow.
 */
export function xaBeX64JitRel32SafeP(addr: unknown, jitvbase: unknown): unknown {
  return (
    al_bool(((addr - (jitvbase + 33619968n)) >= -2147483648n)) &&
    al_bool(((addr - jitvbase) <= 2147483647n))
  );
}

/** Record every string label defined in a normalized IR/data list (numeric labels stay function-local). */
export function xaBeX64JitCollectLbls(insts: unknown, tbl: unknown): unknown {
  if ((insts === null)) {
    return tbl;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && (head(ins) === 0n) && stringp(nth(1n, ins)))) {
      return xaBeX64JitCollectLbls(tail(insts), mapPut(tbl, nth(1n, ins), true));
    } else {
      return xaBeX64JitCollectLbls(tail(insts), tbl);
    }
  }
}

/** Record the string labels of every normalized function IR in `irs`. */
export function xaBeX64JitCollectIrsLbls(irs: unknown, tbl: unknown): unknown {
  if ((irs === null)) {
    return tbl;
  } else {
    return xaBeX64JitCollectIrsLbls(tail(irs), xaBeX64JitCollectLbls(head(irs), tbl));
  }
}

/**
 * Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
 * does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
 * in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
 */
export function xaBeX64JitNeedLbls(insts: unknown, localLbls: unknown, need: unknown): unknown {
  if ((insts === null)) {
    return need;
  } else {
    const ins = head(insts);
    const lbl = (() => {
      switch (head(ins)) {
        case 7n:
        case 8n:
        case 9n:
        case 17n:
        case 47n:
        {
          return nth(1n, ins);
        }
        case 5n:
        case 6n:
        case 15n:
        case 16n:
        case 180n:
        {
          return nth(2n, ins);
        }
        default:
        {
          return null;
        }
      }
    })();
    return xaBeX64JitNeedLbls(tail(insts), localLbls, ((stringp(lbl) && (!localLbls.has(lbl)) && (!need.has(lbl))) ? mapPut(need, lbl, true) : need));
  }
}

/** Collect the external labels referenced by every normalized function IR in `irs`. */
export function xaBeX64JitNeedIrs(irs: unknown, localLbls: unknown, need: unknown): unknown {
  if ((irs === null)) {
    return need;
  } else {
    return xaBeX64JitNeedIrs(tail(irs), localLbls, xaBeX64JitNeedLbls(head(irs), localLbls, need));
  }
}

/**
 * Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
 * `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
 * symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
 */
export function xaBeX64JitExtNeed(symalist: unknown, need: unknown, tbl: unknown): unknown {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeX64JitExtNeed(tail(symalist), need, (need.has(head(ent)) ? mapPut(tbl, head(ent), tail(ent)) : tbl));
  }
}

/** Normalize every function IR in `irs` to numeric opcodes, preserving order. */
export function xaBeX64JitNormIrs(irs: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return reverse(acc);
  } else {
    return xaBeX64JitNormIrs(tail(irs), cons(xaNormInsts(head(irs)), acc));
  }
}

/** External target of a label operand: a string label not defined by the unit itself, else nil. */
export function xaBeX64JitExtTarget(lbl: unknown, localLbls: unknown): unknown {
  if ((stringp(lbl) && (!localLbls.has(lbl)))) {
    return lbl;
  } else {
    return null;
  }
}

/**
 * Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
 * macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
 */
export function xaBeX64CmodResetCode(mod: unknown): unknown {
  return cons(null, cons(null, tail(tail(mod))));
}

/** Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata. */
export function xaBeX64CmodResetHot(mod: unknown): unknown {
  return cons(null, tail(mod));
}

/** Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules. */
export function xaBeX64CmodSetPureO2(mod: unknown, o2val: unknown): unknown {
  return xaCmodWithV(mod, mapPut(mapPut(tail(tail(tail(mod))), 20n, true), 21n, o2val));
}

/** First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label. */
export function xaBeX64JitFreeVenId(id: unknown, localLbls: unknown, extTbl: unknown): unknown {
  const vlbl = (".Ljit_ven_" + al_str(id));
  if ((localLbls.has(vlbl) || extTbl.has(vlbl))) {
    return xaBeX64JitFreeVenId(al_wrap((id + 1n)), localLbls, extTbl);
  } else {
    return id;
  }
}

/**
 * Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
 * `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
 * Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
 */
export function xaBeX64JitAddVeneer(sym_2: unknown, jc: unknown, nextId: unknown, venMap: unknown, venRev: unknown): unknown {
  const hit = (venMap.get(sym_2) ?? null);
  if ((!(hit === null))) {
    return [hit, nextId, venMap, venRev];
  } else {
    const addr = xaBeX64JitLookupExt(sym_2, nth(1n, jc));
    const vid = xaBeX64JitFreeVenId(nextId, nth(0n, jc), nth(1n, jc));
    const vlbl = (".Ljit_ven_" + al_str(vid));
    const venRev2 = cons([46n, addr], cons([46n, 796855659068007935n], cons([0n, vlbl], venRev)));
    return [vlbl, al_wrap((vid + 1n)), mapPut(venMap, sym_2, vlbl), venRev2];
  }
}

/**
 * Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
 * short rel8 forms are widened since external targets are never within rel8 range.
 */
export function xaBeX64JitRwBranch(wop: unknown, cc: unknown, ext: unknown, jc: unknown, nextId: unknown, venMap: unknown, venRev: unknown, acc: unknown): unknown {
  const addr = xaBeX64JitLookupExt(ext, nth(1n, jc));
  if (al_truthy(xaBeX64JitRel32SafeP(addr, nth(2n, jc)))) {
    return [cons(((cc === null) ? [wop, ext] : [wop, cc, ext]), acc), nextId, venMap, venRev];
  } else {
    const vr = xaBeX64JitAddVeneer(ext, jc, nextId, venMap, venRev);
    const vlbl = nth(0n, vr);
    return [cons(((cc === null) ? [wop, vlbl] : [wop, cc, vlbl]), acc), nth(1n, vr), nth(2n, vr), nth(3n, vr)];
  }
}

/**
 * Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
 * (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
 * through r11, and external `quad-label` words become absolute quads.
 */
export function xaBeX64JitRwIns(ins: unknown, jc: unknown, nextId: unknown, venMap: unknown, venRev: unknown, acc: unknown): unknown {
  const op = head(ins);
  const localLbls = nth(0n, jc);
  const extTbl = nth(1n, jc);
  const jitvbase = nth(2n, jc);
  if (((op === 7n) || (op === 8n) || (op === 9n))) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return xaBeX64JitRwBranch(((op === 9n) ? 9n : 7n), null, ext, jc, nextId, venMap, venRev, acc);
    }
  } else if (((op === 5n) || (op === 6n))) {
    const ext = xaBeX64JitExtTarget(nth(2n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return xaBeX64JitRwBranch(5n, nth(1n, ins), ext, jc, nextId, venMap, venRev, acc);
    }
  } else if (((op === 15n) || (op === 16n))) {
    const ext = xaBeX64JitExtTarget(nth(2n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      const addr = xaBeX64JitLookupExt(ext, extTbl);
      const reg = nth(1n, ins);
      if (al_truthy(xaBeX64JitRel32SafeP(addr, jitvbase))) {
        return [cons(ins, acc), nextId, venMap, venRev];
      } else if ((op === 15n)) {
        return [cons([4n, reg, addr], acc), nextId, venMap, venRev];
      } else {
        return [cons([2n, reg, reg, 0n], cons([4n, reg, addr], acc)), nextId, venMap, venRev];
      }
    }
  } else if ((op === 17n)) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      const addr = xaBeX64JitLookupExt(ext, extTbl);
      const reg = nth(2n, ins);
      if (al_truthy(xaBeX64JitRel32SafeP(addr, jitvbase))) {
        return [cons(ins, acc), nextId, venMap, venRev];
      } else if ((reg === 11n)) {
        throw new Error("x86-64 JIT far mov-ripr from r11 unsupported");
      } else {
        return [cons([3n, 11n, 0n, reg], cons([4n, 11n, addr], acc)), nextId, venMap, venRev];
      }
    }
  } else if ((op === 180n)) {
    const ext = xaBeX64JitExtTarget(nth(2n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      const addr = xaBeX64JitLookupExt(ext, extTbl);
      const reg = nth(1n, ins);
      if (al_truthy(xaBeX64JitRel32SafeP(addr, jitvbase))) {
        return [cons(ins, acc), nextId, venMap, venRev];
      } else {
        return [cons([81n, reg, 11n, 0n], cons([4n, 11n, addr], acc)), nextId, venMap, venRev];
      }
    }
  } else if ((op === 47n)) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return [cons([46n, xaBeX64JitLookupExt(ext, extTbl)], acc), nextId, venMap, venRev];
    }
  } else {
    return [cons(ins, acc), nextId, venMap, venRev];
  }
}

/** Rewrite normalized function IR, threading veneer state only for opcodes with possible external references. */
export function xaBeX64JitRwLoop(insts: unknown, jc: unknown, nextId: unknown, venMap: unknown, venRev: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return [reverse(acc), nextId, venMap, venRev];
  } else {
    const ins = head(insts);
    switch (head(ins)) {
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      case 9n:
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      case 180n:
      {
        const r = xaBeX64JitRwIns(ins, jc, nextId, venMap, venRev, acc);
        return xaBeX64JitRwLoop(tail(insts), jc, nth(1n, r), nth(2n, r), nth(3n, r), nth(0n, r));
      }
      default:
      {
        return xaBeX64JitRwLoop(tail(insts), jc, nextId, venMap, venRev, cons(ins, acc));
      }
    }
  }
}

/** Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute). */
export function xaBeX64JitRewriteData(dforms: unknown, localLbls: unknown, extTbl: unknown, acc: unknown): unknown {
  if ((dforms === null)) {
    return reverse(acc);
  } else {
    const ins = head(dforms);
    const ext = ((head(ins) === 47n) ? xaBeX64JitExtTarget(nth(1n, ins), localLbls) : null);
    return xaBeX64JitRewriteData(tail(dforms), localLbls, extTbl, cons(((ext === null) ? ins : [46n, xaBeX64JitLookupExt(ext, extTbl)]), acc));
  }
}

/**
 * Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
 * returns (sst next-id ven-map ven-rev).
 */
export function xaBeX64JitStreamIrs(irs: unknown, jc: unknown, nextId: unknown, venMap: unknown, venRev: unknown, sst: unknown): unknown {
  if ((irs === null)) {
    return [sst, nextId, venMap, venRev];
  } else {
    const rw = xaBeX64JitRwLoop(head(irs), jc, nextId, venMap, venRev, null);
    return xaBeX64JitStreamIrs(tail(irs), jc, nth(1n, rw), nth(2n, rw), nth(3n, rw), xaStreamAddFnIr(nth(0n, rw), nth(2n, jc), sst));
  }
}

/**
 * Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
 * `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
 * table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
 * units); it doubles as the assembler seed since no referenced external is a unit-local label.
 */
export function xaBeX64EmitJit(uIrs: unknown, initIr: unknown, topIrs: unknown, udata: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const uN = xaBeX64JitNormIrs(uIrs, null);
  const initN = xaNormInsts(initIr);
  const topN = xaBeX64JitNormIrs(topIrs, null);
  const udataN = xaNormInsts(udata);
  const localLbls = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeX64JitCollectIrsLbls(uN, __th_1);
    const __th_3 = xaBeX64JitCollectLbls(initN, __th_2);
    const __th_4 = xaBeX64JitCollectIrsLbls(topN, __th_3);
    return xaBeX64JitCollectLbls(udataN, __th_4);
  })();
  const need = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeX64JitNeedIrs(uN, localLbls, __th_1);
    const __th_3 = xaBeX64JitNeedLbls(initN, localLbls, __th_2);
    const __th_4 = xaBeX64JitNeedIrs(topN, localLbls, __th_3);
    return xaBeX64JitNeedLbls(udataN, localLbls, __th_4);
  })();
  const extTbl = ((al_len(need) === 0n) ? new Map() : xaBeX64JitExtNeed(symalist, need, new Map()));
  const jc = [localLbls, extTbl, jitvbase];
  const sst0 = xaStreamNew(0n, extTbl);
  const r1 = xaBeX64JitStreamIrs(uN, jc, 0n, new Map(), null, sst0);
  const r2 = xaBeX64JitStreamIrs([initN], jc, nth(1n, r1), nth(2n, r1), nth(3n, r1), nth(0n, r1));
  const r3 = xaBeX64JitStreamIrs(topN, jc, nth(1n, r2), nth(2n, r2), nth(3n, r2), nth(0n, r2));
  const venRev = nth(3n, r3);
  const sst4 = ((venRev === null) ? nth(0n, r3) : xaStreamAddIr(reverse(venRev), jitvbase, nth(0n, r3)));
  return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, null), jitvbase);
}

/**
 * Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
 * symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
 * to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
 * const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
 */
export function xaBeX64JitInitProgramIr(cmod: unknown, topFn: unknown, fnLblMap: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaBeX64CmodResetCode(cmod);
  const rq = xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0);
  const qmod1 = tail(rq);
  const quocode = reverse(xaCmodXcmcode(qmod1));
  const smod2 = xaBeX64CmodResetHot(qmod1);
  const objpfx = xaCmodXcmobjpfx(smod2);
  const nslots0 = al_wrap((3n + xaFnctxXfcmaxslot(head(rq))));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const sbP = xaCmodSandboxP(smod2);
  const _sbFchk = (
    (al_truthy(sbP) && (nslots > 4096n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const sgSt = xaBeX64EmitStackGuard(
    al_wrap((8n * al_wrap((nslots + 4n)))),
    [[[0n, "xa_init_program"]], null, smod2]
  );
  const b0 = nth(0n, sgSt);
  const smod3 = nth(2n, sgSt);
  const b1 = (
    al_truthy(sbP)
      ? xaAsm(b0, movRgs(11n, 328n), subRi(11n, 1n), movGsr(328n, 11n), jcc("l", "rt_sandbox_fuel_err"))
      : b0
  );
  const b2 = xaRtProWith(nslots, 0n, b1);
  const b3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod3)), objpfx, b2);
  const b4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod3)), objpfx, b3);
  const b5 = xaRevPrepend(quocode, b4);
  const b5f = (al_truthy(sbP) ? b5 : xaAsm(b5, call("rt_w2s_jit_init_freeze")));
  const b6 = ((xaCmodXcmtops(smod3) === null) ? b5f : xaAsm(b5f, call(xaBeX64FnLbl(topFn, fnLblMap))));
  const b7 = xaRtEpiOnto(b6);
  return cons(smod3, xaPeepholeForMod(reverse(b7), smod3));
}

/**
 * Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
 * non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
 */
export function xaBeX64JitCompileIrsSeq(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, o2PeepP: unknown, target: unknown, nogcFns: unknown, nhrCtx: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(reverse(acc), cmod);
  } else {
    const res = xaBeX64CompileFnWithFactsNhr(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target, null, nogcFns, nhrCtx);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const cmod1 = xaBeX64CmodResetHot(nth(1n, payload));
      const ir = nth(0n, payload);
      const opt = (al_truthy(o2PeepP) ? xaPeepholeO2(ir) : xaPeepholeForMod(ir, cmod1));
      return xaBeX64JitCompileIrsSeq(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, o2PeepP, target, nogcFns, nhrCtx, cons(opt, acc));
    }
  }
}

/**
 * Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
 * labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
 */
export function xaBeX64JitParSpan(): unknown {
  return 10000000n;
}

/**
 * Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
 * cold code, intern order lists, quotes and data, and the chunk's private label-id base.
 */
export function xaBeX64JitParCmod(mod: unknown, baseId: unknown): unknown {
  const v = tail(tail(tail(mod)));
  return cons(
    null,
    cons(
      null,
      cons(
        baseId,
        mapPut(mapPut(mapPut(mapPut(mapPut(v, 7n, null), 9n, null), 11n, null), 12n, null), 13n, null)
      )
    )
  );
}

/**
 * `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
 * fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
 * what the chunk added (newest first).
 */
export function xaBeX64JitParChunk(task: unknown): unknown {
  const r = xaBeX64JitCompileIrsSeq(al_at(task, 1n), al_at(task, 3n), al_at(task, 4n), al_at(task, 2n), al_at(task, 5n), al_at(task, 6n), al_at(task, 7n), xaAirRaTargetX64(), al_at(task, 8n), al_at(task, 9n), null);
  const cm = tail(r);
  return [
    head(r),
    xaCmodXcmsymord(cm),
    xaCmodXcmstrord(cm),
    xaCmodXcmbigord(cm),
    xaCmodXcmquos(cm),
    xaCmodXcmdata(cm),
    xaCmodXcmcold(cm),
    al_at(task, 0n),
    xaCmodXcmid(cm)
  ];
}

/** Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`. */
export function xaBeX64JitParTasks(chunks: unknown, k: unknown, id0: unknown, cmod: unknown, fnLblMap: unknown, dataMap: unknown, fastRaP: unknown, checkP: unknown, o2PeepP: unknown, nogcFns: unknown, nhrCtx: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const base = al_wrap((id0 + al_wrap((al_wrap((k + 1n)) * xaBeX64JitParSpan()))));
    return xaBeX64JitParTasks(tail(chunks), al_wrap((k + 1n)), id0, cmod, fnLblMap, dataMap, fastRaP, checkP, o2PeepP, nogcFns, nhrCtx, cons(
      [
        base,
        head(chunks),
        xaBeX64JitParCmod(cmod, base),
        fnLblMap,
        dataMap,
        fastRaP,
        checkP,
        o2PeepP,
        nogcFns,
        nhrCtx
      ],
      acc
    ));
  }
}

/** Codegen cost proxy of one AIR-L function: its instruction count plus one per block. */
export function xaBeX64JitFnWeightLoop(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeX64JitFnWeightLoop(blks, al_wrap((i + 1n)), n, al_wrap((acc + al_wrap((1n + xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(blks, i))))))));
  }
}

/** Weights of `funcs` in order. */
export function xaBeX64JitFnWeights(funcs: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return reverse(acc);
  } else {
    const blks = xaAirFnBlocks(head(funcs));
    return xaBeX64JitFnWeights(tail(funcs), cons(xaBeX64JitFnWeightLoop(blks, 0n, xaAirVNblks(blks), 0n), acc));
  }
}

/** Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached. */
export function xaBeX64JitParNextJ(c: unknown, k: unknown, wt: unknown, j: unknown): unknown {
  if (((j < k) && (al_wrap((c * k)) >= al_wrap((j * wt))))) {
    return xaBeX64JitParNextJ(c, k, wt, al_wrap((j + 1n)));
  } else {
    return j;
  }
}

/**
 * Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
 * closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
 */
export function xaBeX64JitParSplit(funcs: unknown, ws: unknown, k: unknown, wt: unknown, c: unknown, j: unknown, cur: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return reverse(((cur === null) ? acc : cons(reverse(cur), acc)));
  } else {
    const c1 = al_wrap((c + head(ws)));
    const cur1 = cons(head(funcs), cur);
    if (((j < k) && (al_wrap((c1 * k)) >= al_wrap((j * wt))))) {
      return xaBeX64JitParSplit(tail(funcs), tail(ws), k, wt, c1, xaBeX64JitParNextJ(c1, k, wt, j), null, cons(reverse(cur1), acc));
    } else {
      return xaBeX64JitParSplit(tail(funcs), tail(ws), k, wt, c1, j, cur1, acc);
    }
  }
}

/** Sum of a weight list. */
export function xaBeX64JitSum(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    return xaBeX64JitSum(tail(ws), al_wrap((acc + head(ws))));
  }
}

/**
 * Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
 * that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
 * the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
 */
export function xaBeX64JitParMergeOrd(fwd: unknown, pfx: unknown, mod: unknown, tbl: unknown, mord: unknown, ren: unknown): unknown {
  if ((fwd === null)) {
    return [tbl, mord, ren];
  } else {
    const it = head(fwd);
    const hit = xaSbGetVal(tail(it), tbl);
    if ((hit === null)) {
      return xaBeX64JitParMergeOrd(tail(fwd), pfx, mod, xaSbPut(tail(it), head(it), tbl), cons(it, mord), ren);
    } else {
      return xaBeX64JitParMergeOrd(tail(fwd), pfx, mod, tbl, mord, mapPut(ren, xaObjSym(pfx, head(it), mod), xaObjSym(pfx, hit, mod)));
    }
  }
}

/**
 * The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
 * numeric), or nil when it carries no label from `ren`.
 */
export function xaBeX64JitParRenLbl(ins: unknown, ren: unknown): unknown {
  const op = (numberp(head(ins)) ? head(ins) : xaOpId(head(ins)));
  switch (op) {
    case 7n:
    case 8n:
    case 9n:
    case 17n:
    case 47n:
    {
      return (ren.get(nth(1n, ins)) ?? null);
    }
    case 5n:
    case 6n:
    case 15n:
    case 16n:
    {
      return (ren.get(nth(2n, ins)) ?? null);
    }
    default:
    {
      return null;
    }
  }
}

/** True when some instruction of `insts` references a label renamed in `ren`. */
export function xaBeX64JitParRenHitP(insts: unknown, ren: unknown): unknown {
  if ((insts === null)) {
    return null;
  } else if ((xaBeX64JitParRenLbl(head(insts), ren) === null)) {
    return xaBeX64JitParRenHitP(tail(insts), ren);
  } else {
    return true;
  }
}

/** Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form). */
export function xaBeX64JitParRenInsts(insts: unknown, ren: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return reverse(acc);
  } else {
    const ins = head(insts);
    const nl = xaBeX64JitParRenLbl(ins, ren);
    const op = (numberp(head(ins)) ? head(ins) : xaOpId(head(ins)));
    return xaBeX64JitParRenInsts(tail(insts), ren, cons(
      ((nl === null) ? ins : (al_truthy((() => {
        switch (op) {
          case 7n:
          case 8n:
          case 9n:
          case 17n:
          case 47n:
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })()) ? cons(op, cons(nl, tail(tail(ins)))) : cons(op, cons(nth(1n, ins), cons(nl, tail(tail(tail(ins)))))))),
      acc
    ));
  }
}

/** Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label. */
export function xaBeX64JitParRenIrs(irs: unknown, ren: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return reverse(acc);
  } else {
    return xaBeX64JitParRenIrs(tail(irs), ren, cons(
      (
        al_truthy(xaBeX64JitParRenHitP(head(irs), ren))
          ? xaBeX64JitParRenInsts(head(irs), ren, null)
          : head(irs)
      ),
      acc
    ));
  }
}

/**
 * Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
 * above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
 * sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
 */
export function xaBeX64JitParMerge(resVec: unknown, idx: unknown, mod: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown, cold: unknown, irsRev: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    const v = tail(tail(tail(mod)));
    return cons(
      reverse(irsRev),
      cons(
        null,
        cons(
          cold,
          cons(
            al_wrap((xaCmodXcmid(mod) + al_wrap((al_wrap((idx + 1n)) * xaBeX64JitParSpan())))),
            mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(v, 6n, syms), 7n, symord), 8n, strs), 9n, strord), 10n, bigs), 11n, bigord), 12n, quos), 13n, data)
          )
        )
      )
    );
  } else {
    const res = al_at(resVec, idx);
    if ((al_at(res, 8n) >= al_wrap((al_at(res, 7n) + xaBeX64JitParSpan())))) {
      throw new Error("x86-64 JIT parallel codegen: chunk label-id span exhausted");
    } else {
      const ms = xaBeX64JitParMergeOrd(reverse(al_at(res, 1n)), "xsym_", mod, syms, symord, new Map());
      const mt = xaBeX64JitParMergeOrd(reverse(al_at(res, 2n)), "xstr_", mod, strs, strord, nth(2n, ms));
      const mb = xaBeX64JitParMergeOrd(reverse(al_at(res, 3n)), "xbig_", mod, bigs, bigord, nth(2n, mt));
      const ren = nth(2n, mb);
      const dupP = al_bool((al_len(ren) > 0n));
      const cirs = (al_truthy(dupP) ? xaBeX64JitParRenIrs(al_at(res, 0n), ren, null) : al_at(res, 0n));
      const cdata = (al_truthy(dupP) ? xaBeX64JitParRenInsts(al_at(res, 5n), ren, null) : al_at(res, 5n));
      return xaBeX64JitParMerge(resVec, al_wrap((idx + 1n)), mod, nth(0n, ms), nth(1n, ms), nth(0n, mt), nth(1n, mt), nth(0n, mb), nth(1n, mb), xaAppendFast(al_at(res, 4n), quos), xaAppendFast(cdata, data), xaAppendFast(al_at(res, 6n), cold), xaRevPrepend(cirs, irsRev));
    }
  }
}

/**
 * Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
 * `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
 * non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
 * so chunks never build a second quote object for a label another chunk also references.
 */
export function xaBeX64JitParCompileIrs(funcs: unknown, n: unknown, fnLblMap: unknown, dataMap: unknown, cmod0: unknown, fastRaP: unknown, checkP: unknown, o2PeepP: unknown): unknown {
  const cmod = xaCmodPreregQuoteDm(dataMap, cmod0);
  const ws = xaBeX64JitFnWeights(funcs, null);
  const k = xaBeX64JitParNchunks(n);
  const chunks = xaBeX64JitParSplit(funcs, ws, k, xaBeX64JitSum(ws, 0n), 0n, 1n, null, null);
  const tasks = xaBeX64JitParTasks(chunks, 0n, xaCmodXcmid(cmod), cmod, fnLblMap, dataMap, fastRaP, checkP, o2PeepP, xaBeX64ComputeNogcFns(funcs), xaBeX64MkNhrCtx(funcs, xaAirRaTargetX64()), null);
  const resVec = pmapVec(xaBeX64JitParChunk, tasks);
  return xaBeX64JitParMerge(resVec, 0n, cmod, xaCmodXcmsyms(cmod), xaCmodXcmsymord(cmod), xaCmodXcmstrs(cmod), xaCmodXcmstrord(cmod), xaCmodXcmbigs(cmod), xaCmodXcmbigord(cmod), xaCmodXcmquos(cmod), xaCmodXcmdata(cmod), xaCmodXcmcold(cmod), null);
}

/** Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance. */
export function xaBeX64JitParNchunks(n: unknown): unknown {
  const k = al_wrap(al_div(n, 3n));
  if ((k < 8n)) {
    return 8n;
  } else if ((k > 24n)) {
    return 24n;
  } else {
    return k;
  }
}

/**
 * Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
 * fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
 * to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
 */
export function xaBeX64JitCompileIrs(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, o2PeepP: unknown, target: unknown, acc: unknown): unknown {
  const n = (((acc === null) && (xaCmodSandboxP(cmod) === null)) ? xaListLen(funcs) : 0n);
  if ((n >= 24n)) {
    return xaBeX64JitParCompileIrs(funcs, n, fnLblMap, dataMap, cmod, fastRaP, checkP, o2PeepP);
  } else {
    return xaBeX64JitCompileIrsSeq(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, o2PeepP, target, xaBeX64ComputeNogcFns(funcs), xaBeX64MkNhrCtx(funcs, target), acc);
  }
}

/**
 * Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
 * sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
 * `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
 */
export function xaBeX64CompileJitFromCmod(cmod0: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["jit", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const sb = al_bool((!(xaCmodSandboxP(cmod0) === null)));
  const lmod = (al_truthy(sb) ? xaAirOptVerifyHmod(true, hmod) : xaAirOptCompileHmod(null, hmod));
  const lfuncs = xaAirModFuncs(lmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0);
  const target = xaAirRaTargetX64();
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const upr = xaBeX64JitCompileIrs(head(fSp), fnLblMap, dataMap, cmod0b, sb, sb, al_bool((!al_truthy(sb))), target, null);
  const tpr = xaBeX64JitCompileIrs(tail(fSp), fnLblMap, dataMap, tail(upr), sb, sb, null, target, null);
  const ipr = xaBeX64JitInitProgramIr(tail(tpr), topFn, fnLblMap);
  return xaBeX64EmitJit(head(upr), tail(ipr), head(tpr), xaBuildUserData(head(ipr)), symalist, jitvbase);
}

/**
 * Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
 * lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
 * error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
 */
/** @caps (!jit !io !try) */
export function xaBeX64JitFrontend(forms: unknown): unknown {
  const upm = xaExpandUserMacrosPm(forms, null, null);
  const uforms = head(upm);
  const mforms = xaModLocalizeGenPrivs(
    xaPrepFormsWith(uforms, al_or(xaFormsUseStdP([uforms]), () => xaAirRestApplyPlpP(uforms))),
    tail(upm)
  );
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0 = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodSetO2(mod0a, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod1r = xaScanTopLoopPre(mforms, mod0);
  const _ffi = xaFfiValidateMod(mod1r);
  const mod1 = xaRstlLowerCmod(mod1r);
  const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), null)), null);
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  return cons(mod1ty, uforms);
}

/**
 * Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
 * AIR W^X JIT package linked against the host runtime symbols in `symalist`.
 */
/** @caps (!jit !io !try) */
export function xaBeX64CompileJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaBeX64CompileJitFromCmod(head(xaBeX64JitFrontend(forms)), symalist, jitvbase);
}

/**
 * Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
 * compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
 * budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
 * `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
 * user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
 * their `__xa_b_` aliases (`xa-umac-shield-forms`).
 */
/** @caps !io */
export function xaBeX64CompileJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  const forms = xaNormVecLits(forms0);
  const mscratch = xaMacroScratchCapsP(caps);
  const _dchk = (al_truthy(mscratch) ? true : xaSbxCheckDepth(forms));
  const _chk = xaCheckNoInternalOps(forms);
  const _pchk = xaCheckPureSyntax(forms);
  const _sbok = (al_truthy(mscratch) ? true : xaSbValidateAst(forms));
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModules(forms) : forms);
  const _nomac = (
    al_truthy(xaUmacHasDefmacroP(mforms))
      ? (() => { throw new Error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first"); })()
      : true
  );
  const expanded = xaExpandMacrosLim(mforms, (al_truthy(mscratch) ? 0n : 20000n));
  const _dchk2 = (al_truthy(mscratch) ? true : xaSbxCheckDepth(expanded));
  const _nstd = xaSbCheckNoStdRedef(expanded);
  const snames = xaPrepShadowNames(expanded, null);
  const uforms = ((al_truthy(mscratch) && (!(snames === null))) ? xaUmacShieldForms(expanded, snames) : expanded);
  const stdforms = xaPrepStdFormsSn(snames);
  const pforms = xaAppendFast(stdforms, uforms);
  const cspec = xaSandboxCapsSpec(caps);
  const cf = xaCflagsWithTc([null, cspec, true], xaCliNoTypecheckDirectP(), xaCliStrictTypesDirectP());
  const mod0a = xaCmodNew();
  const mod0 = xaBeX64CmodSetPureO2(mod0a, [null, null, null, cf]);
  const mod1 = xaRstlLowerCmod(xaScanTopLoopPre(pforms, mod0));
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true));
  const mod1s = (al_truthy(mscratch) ? xaUmacScratchShake(mod1u, uforms, stdforms) : xaShakeMod(mod1u, null));
  const mod1c = xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true));
  const mod1f = xaInferFixparams(mod1c);
  const mod1ty = xaInferTypesMod(mod1f);
  return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase);
}

