// [Alien pure view (ts) | 34 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns. */
export function xaDwlParamName(p: unknown): unknown {
  if (symbolp(p)) {
    const n = symbolToString(p);
    if (((al_len(n) === 0n) || (al_at(n, 0n) === 38n))) {
      return null;
    } else {
      return n;
    }
  } else if ((pairp(p) && symbolp(head(p)))) {
    return xaDwlParamName(head(p));
  } else {
    return null;
  }
}

/**
 * True when a type-table parameter type is `f64` (aliases are already resolved there; a refinement keeps the base
 * type at its head).
 */
export function xaDwlF64TypeP(ty: unknown): unknown {
  if (stringp(ty)) {
    return al_equal(ty, "f64");
  } else if (symbolp(ty)) {
    return al_equal(symbolToString(ty), "f64");
  } else if (pairp(ty)) {
    return xaDwlF64TypeP(head(ty));
  } else {
    return null;
  }
}

/** True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`). */
export function xaDwlF64FnP(name: unknown, ftypes: unknown): unknown {
  const hit = ((ftypes === null) ? null : xaSbGet(name, ftypes));
  return (pairp(hit) ? (pairp(tail(hit)) ? xaDwlAnyF64P(head(tail(hit))) : null) : null);
}

/** True when a parameter type list holds an `f64`. */
export function xaDwlAnyF64P(tys: unknown): unknown {
  if ((!pairp(tys))) {
    return null;
  } else if (al_truthy(xaDwlF64TypeP(head(tys)))) {
    return true;
  } else {
    return xaDwlAnyF64P(tail(tys));
  }
}

/** Parameter names of the function table entry `rec`, or nil (none, or not describable). */
export function xaDwlParams(rec: unknown): unknown {
  if ((pairp(rec) && pairp(tail(rec)) && pairp(tail(tail(rec))))) {
    return xaDwlParamsLoop(nth(2n, rec), null);
  } else {
    return null;
  }
}

/** Collect the names of the parameter specs `ps`; nil as soon as one cannot be described. */
export function xaDwlParamsLoop(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((!pairp(ps))) {
    return null;
  } else {
    const n = xaDwlParamName(head(ps));
    if ((n === null)) {
      return null;
    } else {
      return xaDwlParamsLoop(tail(ps), cons(n, acc));
    }
  }
}

/**
 * Mask of the registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are preserved,
 * r12, r13, rbp and rsp pinned).
 */
export function xaDwlCallMask(): unknown {
  return 4039n;
}

/** Bit of hardware register `r`. */
export function xaDwlBit(r: unknown): unknown {
  return al_wrap((1n << (r & 63n)));
}

/** ModRM reg field extended by REX.R. */
export function xaDwlReg(m: unknown, rex: unknown): unknown {
  return (((m >> 3n) & 7n) | (((rex & 4n) === 0n) ? 0n : 8n));
}

/** ModRM rm field extended by REX.B. */
export function xaDwlRm(m: unknown, rex: unknown): unknown {
  return ((m & 7n) | (((rex & 1n) === 0n) ? 0n : 8n));
}

/** Register in the low three opcode bits, extended by REX.B. */
export function xaDwlOpreg(op: unknown, rex: unknown): unknown {
  return ((op & 7n) | (((rex & 1n) === 0n) ? 0n : 8n));
}

/** Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory. */
export function xaDwlRmWrite(m: unknown, rex: unknown): unknown {
  return [1n, (((m >> 6n) === 3n) ? xaDwlBit(xaDwlRm(m, rex)) : 0n)];
}

/** Effect of the instruction `[i, end)` of `s` (decoded length known). */
export function xaDwlEffect(s: unknown, i: unknown, end: unknown): unknown {
  return xaDwlEffPfx(s, i, end);
}

/** Skip legacy prefixes, then a REX byte, and classify the opcode. */
export function xaDwlEffPfx(s: unknown, i: unknown, end: unknown): unknown {
  if ((i >= end)) {
    return [4n];
  } else {
    const b = al_at(s, i);
    if (al_truthy(xaDwcLegacyPfxP(b))) {
      return xaDwlEffPfx(s, al_wrap((i + 1n)), end);
    } else if (((b >= 64n) && (b <= 79n))) {
      return xaDwlEffOp(s, al_wrap((i + 1n)), end, b);
    } else {
      return xaDwlEffOp(s, i, end, 0n);
    }
  }
}

/** ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing. */
export function xaDwlEffAlu(op: unknown, m: unknown, rex: unknown): unknown {
  const lo = (op & 7n);
  if ((lo >= 6n)) {
    return [4n];
  } else if (((op & 56n) === 56n)) {
    return [1n, 0n];
  } else if ((lo < 2n)) {
    return xaDwlRmWrite(m, rex);
  } else if ((lo < 4n)) {
    return [1n, xaDwlBit(xaDwlReg(m, rex))];
  } else {
    return [1n, 1n];
  }
}

/** Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`. */
export function xaDwlEffGrp(op: unknown, g: unknown, m: unknown, rex: unknown): unknown {
  if ((op < 254n)) {
    if ((g < 2n)) {
      return [1n, 0n];
    } else if ((g < 4n)) {
      return xaDwlRmWrite(m, rex);
    } else {
      return [1n, 5n];
    }
  } else if ((g < 2n)) {
    return xaDwlRmWrite(m, rex);
  } else if ((g < 4n)) {
    return [3n];
  } else if ((g < 6n)) {
    return [0n];
  } else if ((g === 6n)) {
    return [1n, 0n];
  } else {
    return [4n];
  }
}

/** One-byte opcodes `40`-`FF`. */
export function xaDwlEff1b(op: unknown, m: unknown, rex: unknown): unknown {
  const w = al_bool((!((rex & 8n) === 0n)));
  const mod3 = al_bool(((m >> 6n) === 3n));
  const reg = xaDwlReg(m, rex);
  if (((op >= 80n) && (op <= 87n))) {
    return [1n, 0n];
  } else if (((op >= 88n) && (op <= 95n))) {
    return [1n, xaDwlBit(xaDwlOpreg(op, rex))];
  } else if (((op === 104n) ||
    (op === 106n) ||
    (op === 132n) ||
    (op === 133n) ||
    (op === 168n) ||
    (op === 169n))) {
    return [1n, 0n];
  } else if (((op === 105n) || (op === 107n) || (op === 138n) || (op === 141n))) {
    return [1n, xaDwlBit(reg)];
  } else if (((op >= 112n) && (op <= 127n))) {
    return [1n, 0n];
  } else if (((op >= 128n) && (op <= 131n))) {
    if ((((m >> 3n) & 7n) === 7n)) {
      return [1n, 0n];
    } else {
      return xaDwlRmWrite(m, rex);
    }
  } else if (((op === 134n) || (op === 135n))) {
    return [1n, (xaDwlBit(reg) | (al_truthy(mod3) ? xaDwlBit(xaDwlRm(m, rex)) : 0n))];
  } else if ((op === 136n)) {
    return xaDwlRmWrite(m, rex);
  } else if ((op === 137n)) {
    if ((al_truthy(mod3) && al_truthy(w))) {
      return [2n, xaDwlRm(m, rex), reg];
    } else {
      return xaDwlRmWrite(m, rex);
    }
  } else if ((op === 139n)) {
    if ((al_truthy(mod3) && al_truthy(w))) {
      return [2n, reg, xaDwlRm(m, rex)];
    } else {
      return [1n, xaDwlBit(reg)];
    }
  } else if (((op >= 144n) && (op <= 151n))) {
    const r = xaDwlOpreg(op, rex);
    if ((r === 0n)) {
      return [1n, 0n];
    } else {
      return [1n, (1n | xaDwlBit(r))];
    }
  } else if ((op === 152n)) {
    return [1n, 1n];
  } else if ((op === 153n)) {
    return [1n, 4n];
  } else if (((op >= 176n) && (op <= 191n))) {
    return [1n, xaDwlBit(xaDwlOpreg(op, rex))];
  } else if (((op === 192n) ||
    (op === 193n) ||
    ((op >= 208n) && (op <= 211n)) ||
    (op === 198n) ||
    (op === 199n))) {
    return xaDwlRmWrite(m, rex);
  } else if (((op === 194n) ||
    (op === 195n) ||
    (op === 204n) ||
    (op === 205n) ||
    (op === 233n) ||
    (op === 235n))) {
    return [0n];
  } else if ((op === 201n)) {
    return [1n, 48n];
  } else if ((op === 232n)) {
    return [3n];
  } else if (((op === 246n) || (op === 247n) || (op === 254n) || (op === 255n))) {
    return xaDwlEffGrp(op, ((m >> 3n) & 7n), m, rex);
  } else {
    return [4n];
  }
}

/** Opcode at `i` (after prefixes and REX `rex`). */
export function xaDwlEffOp(s: unknown, i: unknown, end: unknown, rex: unknown): unknown {
  if ((i >= end)) {
    return [4n];
  } else {
    const op = al_at(s, i);
    const m = ((al_wrap((i + 1n)) < end) ? al_at(s, al_wrap((i + 1n))) : 0n);
    if ((op === 15n)) {
      return xaDwlEff0f(s, al_wrap((i + 1n)), end, rex);
    } else if ((op < 64n)) {
      return xaDwlEffAlu(op, m, rex);
    } else {
      return xaDwlEff1b(op, m, rex);
    }
  }
}

/**
 * Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
 * destination is a vector register (or memory or flags).
 */
export function xaDwlEff0f(s: unknown, i: unknown, end: unknown, rex: unknown): unknown {
  if ((i >= end)) {
    return [4n];
  } else {
    const op = al_at(s, i);
    const m = ((al_wrap((i + 1n)) < end) ? al_at(s, al_wrap((i + 1n))) : 0n);
    const reg = xaDwlReg(m, rex);
    if ((op === 5n)) {
      return [1n, 2051n];
    } else if ((op === 11n)) {
      return [0n];
    } else if (((op === 31n) || (op === 163n) || ((op >= 128n) && (op <= 143n)))) {
      return [1n, 0n];
    } else if ((op === 49n)) {
      return [1n, 5n];
    } else if ((op === 162n)) {
      return [1n, 15n];
    } else if ((((op >= 64n) && (op <= 79n)) ||
      (op === 175n) ||
      (op === 182n) ||
      (op === 183n) ||
      (op === 190n) ||
      (op === 191n) ||
      (op === 188n) ||
      (op === 189n) ||
      (op === 184n) ||
      (op === 44n) ||
      (op === 45n) ||
      (op === 80n) ||
      (op === 197n) ||
      (op === 215n))) {
      return [1n, xaDwlBit(reg)];
    } else if ((((op >= 144n) && (op <= 159n)) ||
      (op === 171n) ||
      (op === 179n) ||
      (op === 187n) ||
      (op === 164n) ||
      (op === 165n) ||
      (op === 172n) ||
      (op === 173n) ||
      (op === 126n))) {
      return xaDwlRmWrite(m, rex);
    } else if ((op === 186n)) {
      if ((((m >> 3n) & 7n) === 4n)) {
        return [1n, 0n];
      } else {
        return xaDwlRmWrite(m, rex);
      }
    } else if (((op >= 200n) && (op <= 207n))) {
      return [1n, xaDwlBit(xaDwlOpreg(op, rex))];
    } else if (((op === 16n) ||
      (op === 17n) ||
      (op === 40n) ||
      (op === 41n) ||
      (op === 46n) ||
      (op === 47n) ||
      ((op >= 81n) && (op <= 95n)) ||
      (op === 110n) ||
      (op === 194n) ||
      (op === 198n) ||
      (op === 214n) ||
      (op === 127n) ||
      (op === 111n))) {
      return [1n, 0n];
    } else {
      return [4n];
    }
  }
}

/** Initial states of `n` parameters: parameter k in the k-th argument register when k < 6. */
export function xaDwlInit(k: unknown, n: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return reverse(acc);
  } else {
    const r = ((k < 6n) ? nth(k, [7n, 6n, 2n, 1n, 8n, 9n]) : -1n);
    return xaDwlInit(al_wrap((k + 1n)), n, cons([((r < 0n) ? 0n : xaDwlBit(r)), r, 0n, null], acc));
  }
}

/** Lowest register of a non-zero mask. */
export function xaDwlLow(mask: unknown, r: unknown): unknown {
  if (((mask & xaDwlBit(r)) === 0n)) {
    return xaDwlLow(mask, al_wrap((r + 1n)));
  } else {
    return r;
  }
}

/**
 * One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
 * range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
 * address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
 * (after a call, a callee-saved one) takes over from the same point.
 */
export function xaDwlStep(p: unknown, eff: unknown, i: unknown, nxt: unknown): unknown {
  const mask = al_at(p, 0n);
  const k = head(eff);
  const m2 = ((k === 1n) ? (mask & xaDwlNot(head(tail(eff)))) : ((k === 2n) ? (
    ((mask & xaDwlBit(nth(2n, eff))) === 0n)
      ? (mask & xaDwlNot(xaDwlBit(head(tail(eff)))))
      : ((mask & xaDwlNot(xaDwlBit(head(tail(eff))))) | xaDwlBit(head(tail(eff))))
  ) : ((k === 3n) ? (mask & xaDwlNot(xaDwlCallMask())) : ((k === 4n) ? 0n : mask))));
  const prim = al_at(p, 1n);
  const cut = ((k === 3n) ? i : nxt);
  if (((prim >= 0n) && (!((m2 & xaDwlBit(prim)) === 0n)))) {
    return [m2, prim, al_at(p, 2n), al_at(p, 3n)];
  } else {
    return [
      m2,
      ((m2 === 0n) ? -1n : xaDwlLow(m2, 0n)),
      cut,
      (
        ((prim >= 0n) && (al_at(p, 2n) < cut))
          ? cons([al_at(p, 2n), cut, prim], al_at(p, 3n))
          : al_at(p, 3n)
      )
    ];
  }
}

/** Complement of `x` within the 16 register bits. */
export function xaDwlNot(x: unknown): unknown {
  return ((x ^ 65535n) & 65535n);
}

/** States of all parameters after effect `eff` of the instruction `[i, nxt)`. */
export function xaDwlStepAll(ps: unknown, eff: unknown, i: unknown, nxt: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaDwlStepAll(tail(ps), eff, i, nxt, cons(xaDwlStep(head(ps), eff, i, nxt), acc));
  }
}

/** Ranges of all parameters, closing every open range at `e`; each list ascending. */
export function xaDwlClose(ps: unknown, e: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const rs = (
      ((al_at(p, 1n) >= 0n) && (al_at(p, 2n) < e))
        ? cons([al_at(p, 2n), e, al_at(p, 1n)], al_at(p, 3n))
        : al_at(p, 3n)
    );
    return xaDwlClose(tail(ps), e, cons(reverse(rs), acc));
  }
}

/**
 * True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
 * that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
 */
export function xaDwlCallStubP(s: unknown, off: unknown, fnlen: unknown, nxt: unknown, pk: unknown, tcnt: unknown): unknown {
  if (((xaDwcPkKind(pk) === 10n) && al_equal((tcnt.get(nxt) ?? null), 1n))) {
    const ctgt = al_wrap((nxt + xaDwcPkArg(pk)));
    if (((ctgt >= 0n) && (ctgt < fnlen) && al_equal((tcnt.get(ctgt) ?? null), 1n))) {
      const pk1 = xaDwcDecode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)));
      if (((!(pk1 === 0n)) && (xaDwcPkKind(pk1) === 18n))) {
        const c2 = al_wrap((ctgt + xaDwcPkLen(pk1)));
        const pk2 = xaDwcDecode(s, al_wrap((off + c2)), al_wrap((off + fnlen)));
        return (
          al_bool((!(pk2 === 0n))) &&
          (
            al_bool((xaDwcPkKind(pk2) === 9n)) &&
            al_bool((al_wrap((al_wrap((c2 + xaDwcPkLen(pk2))) + xaDwcPkArg(pk2))) === nxt))
          )
        );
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
 * Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
 * `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub.
 */
export function xaDwlWalk(s: unknown, off: unknown, fnlen: unknown, i: unknown, tcnt: unknown, skipP: unknown, ps: unknown): unknown {
  if (((i >= fnlen) || ((!al_truthy(skipP)) && (i > 0n) && tcnt.has(i)))) {
    return xaDwlClose(ps, i, null);
  } else {
    const pk = xaDwcDecode(s, al_wrap((off + i)), al_wrap((off + fnlen)));
    if ((pk === 0n)) {
      return xaDwlClose(ps, i, null);
    } else {
      const nxt = al_wrap((i + xaDwcPkLen(pk)));
      const stubP = xaDwlCallStubP(s, off, fnlen, nxt, pk, tcnt);
      const eff = (al_truthy(stubP) ? [3n] : xaDwlEffect(s, al_wrap((off + i)), al_wrap((off + nxt))));
      const ps2 = xaDwlStepAll(ps, eff, i, nxt, null);
      if ((head(eff) === 0n)) {
        return xaDwlClose(ps2, nxt, null);
      } else {
        return xaDwlWalk(s, off, fnlen, nxt, tcnt, stubP, ps2);
      }
    }
  }
}

/** Count occurrences of each internal branch target offset in `xs`. */
export function xaDwlTargetCounts(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const k = head(xs);
    const c = (m.get(k) ?? null);
    return xaDwlTargetCounts(tail(xs), mapPut(m, k, ((c === null) ? 1n : al_wrap((c + 1n)))));
  }
}

/**
 * Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
 * function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
 */
export function xaDwlFnLocs(s: unknown, off: unknown, fnlen: unknown, n: unknown): unknown {
  const dec = xaDwcFnDecode(s, off, al_wrap((off + fnlen)), off, null, null);
  if ((!al_truthy(head(dec)))) {
    return null;
  } else {
    return xaDwlWalk(s, off, fnlen, 0n, xaDwlTargetCounts(xaDwcFnTargets(reverse(tail(dec)), fnlen, null), new Map()), null, xaDwlInit(0n, n, null));
  }
}

/** DWARF number of x86-64 hardware register `r` (rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15). */
export function xaDwlDwreg(r: unknown): unknown {
  if ((r >= 8n)) {
    return r;
  } else {
    return nth(r, [0n, 2n, 1n, 3n, 7n, 6n, 4n, 5n]);
  }
}

/**
 * Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
 * (low three bits clear), as a computed value.
 */
export function xaDwlExpr(r: unknown): unknown {
  return xaDwcBytes(reverse([al_wrap((112n + xaDwlDwreg(r))), 0n, 18n, 55n, 26n, 40n, 2n, 0n, 51n, 38n, 159n]));
}

/** Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry. */
export function xaDwlLoclist(rs: unknown, base: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return xaDwJoin(reverse(cons(xaDwJoin([xaDwU64(0n), xaDwU64(0n)]), acc)));
  } else {
    const r = head(rs);
    const e = xaDwlExpr(nth(2n, r));
    return xaDwlLoclist(tail(rs), base, cons(
      xaDwJoin(
        [
          xaDwU64(al_wrap((base + nth(0n, r)))),
          xaDwU64(al_wrap((base + nth(1n, r)))),
          xaDwU16(al_len(e)),
          e
        ]
      ),
      acc
    ));
  }
}

/**
 * Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
 * strings, `pos` bytes so far); returns `(entries pos . loc)`.
 */
export function xaDwlFnParams(names: unknown, ranges: unknown, base: unknown, pos: unknown, loc: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return cons(reverse(acc), cons(pos, loc));
  } else {
    const rs = (pairp(ranges) ? head(ranges) : null);
    if ((rs === null)) {
      return xaDwlFnParams(tail(names), (pairp(ranges) ? tail(ranges) : null), base, pos, loc, cons(cons(head(names), null), acc));
    } else {
      const ll = xaDwlLoclist(rs, base, null);
      return xaDwlFnParams(tail(names), tail(ranges), base, al_wrap((pos + al_len(ll))), cons(ll, loc), cons(cons(head(names), pos), acc));
    }
  }
}

/**
 * Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
 * and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
 */
export function xaDwlCuParams(fs: unknown, funs: unknown, ftypes: unknown, img: unknown, vb: unknown, m: unknown, pos: unknown, loc: unknown): unknown {
  if ((fs === null)) {
    return cons(m, xaDwJoin(reverse(loc)));
  } else {
    const f = head(fs);
    const names = (
      (al_truthy(al_at(f, 3n)) &&
        (al_at(f, 6n) === 0n) &&
        (!(al_truthy(xaDwlF64FnP(al_at(f, 2n), ftypes)))))
        ? xaDwlParams(xaSbGetVal(al_at(f, 2n), funs))
        : null
    );
    if ((names === null)) {
      return xaDwlCuParams(tail(fs), funs, ftypes, img, vb, m, pos, loc);
    } else {
      const rngs = xaDwlFnLocs(img, al_wrap((al_at(f, 0n) - vb)), al_wrap((al_at(f, 1n) - al_at(f, 0n))), al_len(names));
      const r = xaDwlFnParams(names, rngs, al_at(f, 0n), pos, loc, null);
      return xaDwlCuParams(tail(fs), funs, ftypes, img, vb, mapPut(m, al_at(f, 0n), head(r)), head(tail(r)), tail(tail(r)));
    }
  }
}

