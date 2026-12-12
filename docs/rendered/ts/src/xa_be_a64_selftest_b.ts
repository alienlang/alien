// [Alien pure view (ts) | 63 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
 * instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
 */
export function xaBeA64ParcopyMixedSelftest(): unknown {
  const fr = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    null,
    null,
    mapPut(mapPut(new Map(), 0n, -96n), 1n, -104n),
    -32n,
    -48n,
    -64n,
    -80n,
    112n,
    new Map(),
    null,
    new Map(),
    null,
    null,
    null,
    null,
    null,
    new Map()
  ];
  const s0 = [null, null, null];
  const c1 = [cons("d3", [sym("raw-slot"), 0n]), cons([sym("raw-slot"), 0n], "x5"), cons("x5", "d3")];
  const c2 = [cons("x5", [sym("raw-slot"), 0n]), cons([sym("raw-slot"), 0n], "d3"), cons("d3", "x5")];
  const c3 = [
    cons("x5", [sym("raw-slot"), 1n]),
    cons([sym("raw-slot"), 1n], "d2"),
    cons("d2", [sym("raw-slot"), 0n]),
    cons([sym("raw-slot"), 0n], "x5"),
    cons("x6", "x7"),
    cons("x7", "x6")
  ];
  return (
    al_equal(head(xaBeA64MovXloc(cons(sym("gpr"), 5n), cons(sym("mem-16tmp"), -32n), fr, s0)), [[sym("ldur-x"), 5n, 29n, -32n]])
      ? (
        al_equal(head(xaBeA64MovXloc(cons(sym("mem-16tmp"), -48n), cons(sym("gpr"), 6n), fr, s0)), [[sym("stur-x"), 6n, 29n, -48n]])
          ? (
            al_equal(head(xaBeA64MovXloc(cons(sym("gpr"), 7n), cons(sym("mem-simd"), -64n), fr, s0)), [[sym("ldur-x"), 7n, 29n, -64n]])
              ? (
                al_equal(head(xaBeA64MovXloc(cons(sym("mem-simd"), -80n), cons(sym("gpr"), 8n), fr, s0)), [[sym("stur-x"), 8n, 29n, -80n]])
                  ? (
                    al_truthy(xaBeA64PcmixRun(c1, fr))
                      ? (al_truthy(xaBeA64PcmixRun(c2, fr)) ? xaBeA64PcmixRun(c3, fr) : null)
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

/** Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit). */
export function xaBeA64Cmp0TstCase(tail_2: unknown): unknown {
  return xaBeA64Peephole(append([[sym("lbl"), "cmp0_fn"], [sym("and-bm"), 9n, 10n, 0n, 0n], [sym("cmp-i"), 9n, 0n]], tail_2));
}

/**
 * Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
 * the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
 */
export function xaBeA64ShcmpReuseSelftest(): unknown {
  const out = xaBeA64Peephole(
    [
      [sym("lbl"), "shcmp_reuse"],
      [sym("ldur-x"), 4n, 19n, 3n],
      [sym("ubfm"), 9n, 4n, 61n, 60n],
      [sym("cmp-r"), 9n, 23n],
      [sym("bcond"), "le", 34n],
      [sym("movn"), 0n, 63n, 0n],
      [sym("b"), 44n],
      [sym("lbl"), 34n],
      [sym("cmp-r"), 9n, 23n],
      [sym("bcond"), "lt", 35n],
      [sym("movn"), 0n, 31n, 0n],
      [sym("b"), 44n],
      [sym("lbl"), 35n],
      [sym("movz"), 0n, 8n, 0n],
      [sym("lbl"), 44n],
      [sym("ret")]
    ]
  );
  if (((!(al_truthy(xaBeA64IrHasOpP(out, sym("cmp-r-lsl"))))) &&
    al_truthy(xaBeA64IrHasExactOpP(out, [sym("cmp-r"), 9n, 23n])) &&
    al_truthy(xaBeA64IrHasExactOpP(out, [sym("bcond"), "le", 34n])))) {
    return true;
  } else {
    throw new Error(("a64 shifted-compare flag-reuse selftest failed: " + formatSexp(out)));
  }
}

/**
 * Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
 * carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
 */
export function xaBeA64Cmp0TstSelftest(): unknown {
  const exitTail = [
    [sym("movz"), 0n, 1n, 0n],
    [sym("ret")],
    [sym("lbl"), ".Lc0"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("ret")]
  ];
  const rHi = xaBeA64Cmp0TstCase(cons([sym("bcond"), "hi", ".Lc0"], exitTail));
  const rLs = xaBeA64Cmp0TstCase(cons([sym("bcond"), "ls", ".Lc0"], exitTail));
  const rHs = xaBeA64Cmp0TstCase(cons([sym("bcond"), "hs", ".Lc0"], exitTail));
  const rLo = xaBeA64Cmp0TstCase(cons([sym("bcond"), "lo", ".Lc0"], exitTail));
  const rCset = xaBeA64Cmp0TstCase([[sym("cset"), 0n, "hs"], [sym("ret")]]);
  const rCsel = xaBeA64Cmp0TstCase([[sym("csel"), 0n, 1n, 2n, "hi"], [sym("ret")]]);
  const rTgt = xaBeA64Cmp0TstCase([
    [sym("bcond"), "gt", ".Lc1"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("ret")],
    [sym("lbl"), ".Lc1"],
    [sym("cset"), 0n, "hi"],
    [sym("ret")]
  ]);
  const rGt = xaBeA64Cmp0TstCase(cons([sym("bcond"), "gt", ".Lc0"], exitTail));
  const rCsNe = xaBeA64Cmp0TstCase([[sym("cset"), 0n, "ne"], [sym("ret")]]);
  const bad = (al_truthy(xaBeA64IrHasOpP(rHi, sym("tst-bm"))) ? sym("hi") : (al_truthy(xaBeA64IrHasOpP(rLs, sym("tst-bm"))) ? sym("ls") : (al_truthy(xaBeA64IrHasOpP(rHs, sym("tst-bm"))) ? sym("hs") : (al_truthy(xaBeA64IrHasOpP(rLo, sym("tst-bm"))) ? sym("lo") : (al_truthy(xaBeA64IrHasOpP(rCset, sym("tst-bm"))) ? sym("cset-hs") : (al_truthy(xaBeA64IrHasOpP(rCsel, sym("tst-bm"))) ? sym("csel-hi") : (al_truthy(xaBeA64IrHasOpP(rTgt, sym("tst-bm"))) ? sym("target-hi") : ((!(al_truthy(xaBeA64IrHasExactOpP(rGt, [sym("tst-bm"), 10n, 0n, 0n])))) ? sym("gt-fold") : ((!(al_equal(rCsNe, [[sym("lbl"), "cmp0_fn"], [sym("and-bm"), 0n, 10n, 0n, 0n], [sym("ret")]]))) ? sym("cset-ne-fold") : null)))))))));
  if ((bad === null)) {
    return true;
  } else {
    throw new Error(("a64 cmp0->tst carry selftest failed: " + formatSexp([bad, rHi, rLs, rHs, rLo, rCset, rCsel, rTgt, rGt, rCsNe])));
  }
}

/** Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`. */
export function xaBeA64R11NilBump(m: unknown, off: unknown, k: unknown): unknown {
  if ((k <= 0n)) {
    return m;
  } else {
    const c = (m.get(off) ?? null);
    return xaBeA64R11NilBump(mapPut(m, off, ((c === null) ? 1n : al_wrap((c + 1n)))), al_wrap((off + 8n)), al_wrap((k - 1n)));
  }
}

/**
 * Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
 * returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
 */
// local
function xaBeA64R11NilMarkReg(ins: unknown, m: unknown, abase: unknown, nreg: unknown, areg: unknown): unknown {
  const op = head(ins);
  if ((al_eq(op, sym("stur-x")) &&
    al_equal(nth(1n, ins), nreg) &&
    al_equal(nth(2n, ins), 29n) &&
    (nth(3n, ins) >= -256n) &&
    (nth(3n, ins) <= 255n))) {
    return cons(xaBeA64R11NilBump(m, nth(3n, ins), 1n), abase);
  } else if ((al_eq(op, sym("stp-off")) &&
    al_equal(nth(1n, ins), nreg) &&
    al_equal(nth(2n, ins), nreg) &&
    al_equal(nth(3n, ins), 29n) &&
    (nth(4n, ins) >= -64n) &&
    (nth(4n, ins) <= 63n))) {
    return cons(xaBeA64R11NilBump(m, al_wrap((nth(4n, ins) * 8n)), 2n), abase);
  } else if ((al_eq(op, sym("stp-q-off")) &&
    al_equal(nth(1n, ins), 31n) &&
    al_equal(nth(2n, ins), 31n) &&
    al_equal(nth(3n, ins), 29n) &&
    (nth(4n, ins) >= -64n) &&
    (nth(4n, ins) <= 63n))) {
    return cons(xaBeA64R11NilBump(m, al_wrap((nth(4n, ins) * 16n)), 4n), abase);
  } else if ((al_eq(op, sym("sub-i")) && al_equal(nth(1n, ins), areg) && al_equal(nth(2n, ins), 29n))) {
    return cons(m, al_wrap((0n - nth(3n, ins))));
  } else if ((al_eq(op, sym("str-x")) &&
    al_equal(nth(1n, ins), nreg) &&
    al_equal(nth(2n, ins), areg) &&
    (!(abase === null)))) {
    return cons(xaBeA64R11NilBump(m, al_wrap((abase + nth(3n, ins))), 1n), abase);
  } else {
    return null;
  }
}

/**
 * Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
 * `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
 */
export function xaBeA64R11NilMark(ins: unknown, m: unknown, x17: unknown): unknown {
  return xaBeA64R11NilMarkReg(ins, m, x17, 16n, 17n);
}

/** Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`. */
// local
function xaBeA64R11NilWalkReg(xs: unknown, m: unknown, abase: unknown, dup: unknown, nreg: unknown, areg: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else if (al_equal(head(xs), [sym("v-dup-gpr"), sym("d2"), 31n, nreg])) {
    return xaBeA64R11NilWalkReg(tail(xs), m, abase, true, nreg, areg);
  } else if ((al_eq(head(head(xs)), sym("stp-q-off")) && (!al_truthy(dup)))) {
    return null;
  } else {
    const r = xaBeA64R11NilMarkReg(head(xs), m, abase, nreg, areg);
    if ((r === null)) {
      return null;
    } else {
      return xaBeA64R11NilWalkReg(tail(xs), head(r), tail(r), dup, nreg, areg);
    }
  }
}

/**
 * Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
 * Returns the slot write-count map, or nil when any instruction is rejected.
 */
export function xaBeA64R11NilWalk(xs: unknown, m: unknown, x17: unknown, dup: unknown): unknown {
  return xaBeA64R11NilWalkReg(xs, m, x17, dup, 16n, 17n);
}

/** True when counted slots `idx..lim-1` each have exactly one write in `m`. */
export function xaBeA64R11NilOnceP(m: unknown, idx: unknown, lim: unknown): unknown {
  if ((idx >= lim)) {
    return true;
  } else if (al_equal((m.get(xaBeA64GcSlotOff(idx)) ?? null), 1n)) {
    return xaBeA64R11NilOnceP(m, al_wrap((idx + 1n)), lim);
  } else {
    return null;
  }
}

/**
 * True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
 * and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
 */
export function xaBeA64R11NilExactP(idx: unknown, lim: unknown): unknown {
  const m16 = xaBeA64R11NilWalkReg(reverse(nth(0n, xaBeA64InitNilSlots(idx, lim, [null, null, null]))), new Map(), null, null, 16n, 17n);
  const m17 = xaBeA64R11NilWalkReg(reverse(nth(0n, xaBeA64InitNilSlotsReg(17n, idx, lim, [null, null, null]))), new Map(), null, null, 17n, 16n);
  return (
    (!(m16 === null))
      ? (
        (al_len(m16) === al_wrap((lim - idx)))
          ? (
            al_truthy(xaBeA64R11NilOnceP(m16, idx, lim))
              ? (
                (!(m17 === null))
                  ? ((al_len(m17) === al_wrap((lim - idx))) ? xaBeA64R11NilOnceP(m17, idx, lim) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge). */
export function xaBeA64R11NilSweep(idx: unknown, lim: unknown): unknown {
  if ((idx > 9n)) {
    return true;
  } else if ((lim > 140n)) {
    return xaBeA64R11NilSweep(al_wrap((idx + 1n)), al_wrap((idx + 1n)));
  } else if (al_truthy(xaBeA64R11NilExactP(idx, lim))) {
    return xaBeA64R11NilSweep(idx, al_wrap((lim + 1n)));
  } else {
    return null;
  }
}

/** Build `n` placeholder instructions so latch-search bounds can be exercised. */
export function xaBeA64R11Nops(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeA64R11Nops(al_wrap((n - 1n)), cons([sym("nop")], acc));
  }
}

/**
 * Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
 * adds, shifted or wide constants, SP destinations and arms longer than one instruction).
 */
export function xaBeA64R11SelectEdgeP(): unknown {
  const j = [[sym("lbl"), 12n]];
  return (
    al_equal(xaBeA64PeepBranchSelect([sym("bcond"), "lt", 12n], cons([sym("mov-rr"), 3n, 4n], j), 12n), [sym("csel"), 3n, 3n, 4n, "lt"]) &&
    (
      al_equal(xaBeA64PeepBranchSelect([sym("bcond"), "hi", 12n], cons([sym("neg-r"), 3n, 4n], j), 12n), [sym("csneg"), 3n, 3n, 4n, "hi"]) &&
      (
        al_equal(xaBeA64PeepBranchSelect([sym("bcond"), "vs", 12n], cons([sym("mvn-r"), 3n, 3n], j), 12n), [sym("csinv"), 3n, 3n, 3n, "vs"]) &&
        (
          al_equal(xaBeA64PeepBranchSelect([sym("bcond"), "mi", 12n], cons([sym("movz"), 5n, 0n, 0n], j), 12n), [sym("csel"), 5n, 5n, 31n, "mi"]) &&
          (
            al_equal(xaBeA64PeepBranchSelect([sym("bcond"), "pl", 12n], cons([sym("movz"), 5n, 1n, 0n], j), 12n), [sym("csinc"), 5n, 5n, 31n, "pl"]) &&
            (
              al_equal(xaBeA64PeepBranchSelect(
                [sym("bcond"), "ne", 12n],
                [[sym("mov-rr"), 3n, 4n], [sym("lbl"), 13n], [sym("lbl"), 12n]],
                12n
              ), [sym("csel"), 3n, 3n, 4n, "ne"]) &&
              (
                al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "al", 12n], cons([sym("mov-rr"), 3n, 4n], j), 12n) === null)) &&
                (
                  al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "nv", 12n], cons([sym("mov-rr"), 3n, 4n], j), 12n) === null)) &&
                  (
                    al_bool((xaBeA64PeepBranchSelect([sym("cbz"), 3n, 12n], cons([sym("mov-rr"), 3n, 4n], j), 12n) === null)) &&
                    (
                      al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("add-i"), 3n, 4n, 2n], j), 12n) === null)) &&
                      (
                        al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("add-i"), 3n, 31n, 1n], j), 12n) === null)) &&
                        (
                          al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("mov-rr"), 31n, 4n], j), 12n) === null)) &&
                          (
                            al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("movz"), 3n, 1n, 1n], j), 12n) === null)) &&
                            (
                              al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("movz"), 3n, 2n, 0n], j), 12n) === null)) &&
                              (
                                al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("movn"), 3n, 1n, 0n], j), 12n) === null)) &&
                                (
                                  al_bool((xaBeA64PeepBranchSelect([sym("bcond"), "eq", 12n], cons([sym("sub-i"), 3n, 4n, 1n], j), 12n) === null)) &&
                                  al_bool((xaBeA64PeepBranchSelect(
                                    [sym("bcond"), "eq", 12n],
                                    [[sym("mov-rr"), 3n, 4n], [sym("add-i"), 3n, 3n, 1n], [sym("lbl"), 12n]],
                                    12n
                                  ) === null))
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
  );
}

/**
 * Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
 * latch-adjacency and latch-distance guards.
 */
export function xaBeA64R11RotateEdgeP(): unknown {
  const cbzIr = [
    [sym("lbl"), "f"],
    [sym("movz"), 0n, 3n, 0n],
    [sym("lbl"), 10n],
    [sym("cbz"), 0n, 12n],
    [sym("lbl"), 11n],
    [sym("sub-i"), 0n, 0n, 1n],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const cbzOut = [
    [sym("lbl"), "f"],
    [sym("movz"), 0n, 3n, 0n],
    [sym("b"), 10n],
    [sym("lbl"), 11n],
    [sym("sub-i"), 0n, 0n, 1n],
    [sym("lbl"), 10n],
    [sym("cbnz"), 0n, 11n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const retIr = [
    [sym("lbl"), "f"],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "ge", 12n],
    [sym("lbl"), 11n],
    [sym("add-i"), 0n, 0n, 1n],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const retOut = [
    [sym("lbl"), "f"],
    [sym("ret")],
    [sym("lbl"), 11n],
    [sym("add-i"), 0n, 0n, 1n],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "lt", 11n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const alIr = [
    [sym("lbl"), "f"],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "al", 12n],
    [sym("lbl"), 11n],
    [sym("add-i"), 0n, 0n, 1n],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const fuelIr = [
    [sym("lbl"), "f"],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("cmp-i"), 1n, 3n],
    [sym("tst-r"), 0n, 1n],
    [sym("bcond"), "ge", 12n],
    [sym("lbl"), 11n],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const extIr = [
    [sym("lbl"), "f"],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "ge", 12n],
    [sym("lbl"), 11n],
    [sym("lbl"), "g"],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const gapIr = [
    [sym("lbl"), "f"],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "ge", 12n],
    [sym("lbl"), 11n],
    [sym("b"), 10n],
    [sym("nop")],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const farIr = cons(
    [sym("lbl"), "f"],
    cons(
      [sym("lbl"), 10n],
      cons(
        [sym("cbz"), 0n, 12n],
        cons([sym("lbl"), 11n], xaBeA64R11Nops(96n, [[sym("b"), 10n], [sym("lbl"), 12n], [sym("ret")]]))
      )
    )
  );
  return (
    al_equal(xaBeA64PeepRotateLoops(cbzIr, null), cbzOut) &&
    (
      al_equal(xaBeA64PeepRotateLoops(retIr, null), retOut) &&
      (
        al_equal(xaBeA64PeepRotateLoops(alIr, null), alIr) &&
        (
          al_equal(xaBeA64PeepRotateLoops(fuelIr, null), fuelIr) &&
          (
            al_equal(xaBeA64PeepRotateLoops(extIr, null), extIr) &&
            (
              al_equal(xaBeA64PeepRotateLoops(gapIr, null), gapIr) &&
              al_equal(xaBeA64PeepRotateLoops(farIr, null), farIr)
            )
          )
        )
      )
    )
  );
}

/**
 * Exercise address folding across an independent load against aliasing middles (writes to an address component,
 * index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
 */
export function xaBeA64R11AddrEdgeP(): unknown {
  const adr = [sym("add-r"), 13n, 8n, 12n];
  const mem = [sym("ldur-x"), 15n, 13n, 0n];
  return (
    al_equal(xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldur-x"), 14n, 9n, 8n], mem, 0n), [sym("ldr-rx"), 15n, 8n, 12n, 0n]) &&
    (
      al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldur-x"), 12n, 9n, 8n], mem, 0n) === null)) &&
      (
        al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldur-x"), 13n, 9n, 8n], mem, 0n) === null)) &&
        (
          al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldr-rx"), 14n, 9n, 13n, 1n], mem, 0n) === null)) &&
          (
            al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("str-x"), 14n, 9n, 8n], mem, 0n) === null)) &&
            (
              al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldur-x"), 14n, 9n, 8n], [sym("stur-x"), 13n, 13n, 0n], 0n) === null)) &&
              (
                al_bool((xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldur-x"), 14n, 9n, 8n], [sym("ldur-x"), 15n, 13n, 8n], 0n) === null)) &&
                al_bool((xaBeA64PeepBwdFoldAddrMiddle(
                  [sym("add-r-lsl"), 13n, 8n, 12n, 2n],
                  [sym("ldur-x"), 14n, 9n, 8n],
                  mem,
                  0n
                ) === null))
              )
            )
          )
        )
      )
    )
  );
}

/** Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches. */
export function xaBeA64R11ReloadEdgeP(): unknown {
  const keep = [
    [sym("stur-x"), 0n, 29n, -24n],
    [sym("ldur-x"), 1n, 29n, -24n],
    [sym("stur-w"), 2n, 29n, -32n],
    [sym("ldur-x"), 2n, 29n, -32n],
    [sym("stp-off"), 3n, 4n, 29n, -6n],
    [sym("ldur-x"), 3n, 29n, -40n],
    [sym("stur-x"), 5n, 29n, -8n],
    [sym("ldur-x"), 5n, 29n, -8n],
    [sym("stur-x"), 6n, 29n, -72n],
    [sym("ldur-x"), 6n, 29n, -72n],
    [sym("ret")]
  ];
  const drop = [
    [sym("stp-off"), 3n, 3n, 29n, -6n],
    [sym("ldur-x"), 3n, 29n, -40n],
    [sym("ldur-x"), 3n, 29n, -48n],
    [sym("ret")]
  ];
  return (
    al_equal(xaBeA64PeepFinalReloads(keep, -64n, null), keep) &&
    al_equal(xaBeA64PeepFinalReloads(drop, -64n, null), [[sym("stp-off"), 3n, 3n, 29n, -6n], [sym("ret")]])
  );
}

/** Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil. */
export function xaBeA64R11PeepEdgeSelftest(): unknown {
  if ((!(al_truthy(xaBeA64R11NilSweep(0n, 0n))))) {
    return "nil-init sweep";
  } else if ((!(al_truthy(xaBeA64R11NilExactP(0n, 257n)) &&
    al_truthy(xaBeA64R11NilExactP(3n, 300n)) &&
    al_truthy(xaBeA64R11NilExactP(119n, 127n)) &&
    al_truthy(xaBeA64R11NilExactP(122n, 140n)) &&
    al_truthy(xaBeA64R11NilExactP(126n, 131n)) &&
    al_truthy(xaBeA64R11NilExactP(127n, 135n))))) {
    return "nil-init edges";
  } else if ((!al_truthy(xaBeA64R11SelectEdgeP()))) {
    return "branch-select";
  } else if ((!al_truthy(xaBeA64R11RotateEdgeP()))) {
    return "loop rotation";
  } else if ((!al_truthy(xaBeA64R11AddrEdgeP()))) {
    return "address folding";
  } else if ((!al_truthy(xaBeA64R11ReloadEdgeP()))) {
    return "frame reloads";
  } else {
    return null;
  }
}

/**
 * Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
 * 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
 */
export function xaBeA64R6CodegenSelftest(): unknown {
  const _branchSensitiveConstTagVals = xaBeA64R6CodegenSelftestBranchSensitiveConstTag();
  const ktOut = head(_branchSensitiveConstTagVals);
  const tagOut = nth(1n, _branchSensitiveConstTagVals);
  const rngOut = nth(2n, _branchSensitiveConstTagVals);
  const rng2Out = nth(3n, _branchSensitiveConstTagVals);
  const rngBadOut = nth(4n, _branchSensitiveConstTagVals);
  const maddOut = nth(5n, _branchSensitiveConstTagVals);
  const sinkOut = nth(6n, _branchSensitiveConstTagVals);
  const mvFwdOut = nth(7n, _branchSensitiveConstTagVals);
  const mvBwdOut = nth(8n, _branchSensitiveConstTagVals);
  const mvKeepOut = nth(9n, _branchSensitiveConstTagVals);
  const frTco = nth(10n, _branchSensitiveConstTagVals);
  const tcoOut = nth(11n, _branchSensitiveConstTagVals);
  const tcoEscOut = xaBeA64R6CodegenSelftestTcoEscOut(frTco);
  const _coldCallShrinkWrapVals = xaBeA64R6CodegenSelftestColdCallShrinkWrap(ktOut, tagOut, rngOut, rng2Out, rngBadOut, maddOut, sinkOut, mvFwdOut, mvBwdOut, mvKeepOut, frTco, tcoOut, tcoEscOut);
  const okKt = head(_coldCallShrinkWrapVals);
  const okTag = nth(1n, _coldCallShrinkWrapVals);
  const okRng = nth(2n, _coldCallShrinkWrapVals);
  const okRng2 = nth(3n, _coldCallShrinkWrapVals);
  const okRngBad = nth(4n, _coldCallShrinkWrapVals);
  const okMadd = nth(5n, _coldCallShrinkWrapVals);
  const okSink = nth(6n, _coldCallShrinkWrapVals);
  const okMv = nth(7n, _coldCallShrinkWrapVals);
  const okTco = nth(8n, _coldCallShrinkWrapVals);
  const okCc = nth(9n, _coldCallShrinkWrapVals);
  const okAdv = nth(10n, _coldCallShrinkWrapVals);
  if ((al_truthy(okKt) &&
    al_truthy(okTag) &&
    al_truthy(okRng) &&
    al_truthy(okRng2) &&
    al_truthy(okRngBad) &&
    al_truthy(okMadd) &&
    al_truthy(okSink) &&
    al_truthy(okMv) &&
    al_truthy(okTco) &&
    al_truthy(okCc) &&
    al_truthy(okAdv))) {
    return true;
  } else {
    throw new Error(("a64 R6 codegen selftest failed: " + formatSexp(
  [
    sym("kt"),
    okKt,
    sym("tag"),
    okTag,
    sym("rng"),
    okRng,
    sym("rng2"),
    okRng2,
    sym("rbad"),
    okRngBad,
    sym("madd"),
    okMadd,
    sym("sink"),
    okSink,
    sym("mv"),
    okMv,
    sym("tco"),
    okTco,
    sym("cc"),
    okCc,
    sym("adv"),
    okAdv
  ]
)));
  }
}

/**
 * Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
 * Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
 */
// local
function xaBeA64R6CodegenSelftestBranchSensitiveConstTag(): unknown {
  const ktIr = [
    [sym("lbl"), "r6_kt"],
    [sym("cbz"), 0n, 10n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", 20n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("cbz"), 0n, 20n],
    [sym("movz"), 0n, 9n, 0n],
    [sym("lbl"), 20n],
    [sym("ret")]
  ];
  const ktOut = xaBeA64Peephole(ktIr);
  const tagIr = [
    [sym("lbl"), "r6_tag"],
    [sym("and-bm"), 1n, 19n, 0n, 2n],
    [sym("cmp-i"), 1n, 1n],
    [sym("bcond"), "ne", 10n],
    [sym("bl"), "rt_b_cons"],
    [sym("cmp-i"), 19n, 7n],
    [sym("bcond"), "eq", 10n],
    [sym("movz"), 0n, 1n, 0n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")]
  ];
  const tagOut = xaBeA64Peephole(tagIr);
  const rngIr = [
    [sym("lbl"), "r6_rng"],
    [sym("cmp-i"), 0n, 384n],
    [sym("bcond"), "lt", 20n],
    [sym("cmp-i"), 0n, 456n],
    [sym("bcond"), "le", 30n],
    [sym("lbl"), 20n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")],
    [sym("lbl"), 30n],
    [sym("movz"), 0n, 8n, 0n],
    [sym("ret")]
  ];
  const rngOut = xaBeA64Peephole(rngIr);
  const rng2Ir = [
    [sym("lbl"), "r6_rng2"],
    [sym("cmp-i"), 2n, 776n],
    [sym("bcond"), "ge", 10n],
    [sym("b"), 20n],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 2n, 976n],
    [sym("bcond"), "le", 30n],
    [sym("lbl"), 20n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")],
    [sym("lbl"), 30n],
    [sym("movz"), 0n, 8n, 0n],
    [sym("ret")]
  ];
  const rng2Out = xaBeA64Peephole(rng2Ir);
  const rngBadIr = [
    [sym("lbl"), "r6_rng_bad"],
    [sym("movz"), 16n, 99n, 0n],
    [sym("cmp-i"), 0n, 384n],
    [sym("bcond"), "lt", 20n],
    [sym("cmp-i"), 0n, 456n],
    [sym("bcond"), "le", 30n],
    [sym("lbl"), 20n],
    [sym("mov-rr"), 0n, 16n],
    [sym("ret")],
    [sym("lbl"), 30n],
    [sym("mov-rr"), 0n, 16n],
    [sym("ret")]
  ];
  const rngBadOut = xaBeA64Peephole(rngBadIr);
  const maddIr = [
    [sym("lbl"), "r6_madd"],
    [sym("mul"), 9n, 2n, 3n],
    [sym("sub-i"), 10n, 10n, 384n],
    [sym("add-r"), 0n, 9n, 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const maddOut = xaBeA64Peephole(maddIr);
  const sinkIr = [
    [sym("lbl"), "r6_sink"],
    [sym("movz"), 0n, 16n, 0n],
    [sym("cbz"), 1n, 10n],
    [sym("mov-rr"), 0n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("mov-rr"), 1n, 0n],
    [sym("mov-rr"), 0n, 2n],
    [sym("bl"), "rt_b_vec_ref"],
    [sym("ret")]
  ];
  const sinkOut = xaBeA64Peephole(sinkIr);
  const mvFwdIr = [
    [sym("lbl"), "r6_mvf"],
    [sym("cbz"), 0n, 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("b"), 20n],
    [sym("lbl"), 10n],
    [sym("bl"), "rt_b_cons"],
    [sym("lbl"), 20n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const mvFwdOut = xaBeA64PeepMvclrOpt(mvFwdIr, null);
  const mvBwdIr = [
    [sym("lbl"), "r6_mvb"],
    [sym("bl"), "xfn_foo"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("bl"), "xfn_bar"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const mvBwdOut = xaBeA64PeepMvclrOpt(mvBwdIr, null);
  const mvKeepIr = [
    [sym("lbl"), "r6_mvk"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("bl"), "xfn_mv"],
    [sym("ldr-x"), 16n, 28n, 224n],
    [sym("ret")]
  ];
  const mvKeepOut = xaBeA64PeepMvclrOpt(mvKeepIr, null);
  const frTco = [
    sym("fr"),
    true,
    null,
    1n,
    0n,
    1n,
    0n,
    null,
    [cons("x19", -16n)],
    null,
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    16n,
    null,
    null,
    null,
    null,
    0n,
    0n,
    null,
    0n,
    null
  ];
  const tcoIr = [
    [sym("lbl"), "r6_tco"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("bl"), "rt_b_cons"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const tcoOut = xaBeA64PeepSiblingTco(tcoIr, frTco, null, null);
  return [
    ktOut,
    tagOut,
    rngOut,
    rng2Out,
    rngBadOut,
    maddOut,
    sinkOut,
    mvFwdOut,
    mvBwdOut,
    mvKeepOut,
    frTco,
    tcoOut
  ];
}

/**
 * Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
 * caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
 */
// local
function xaBeA64R6CodegenSelftestTcoEscOut(frTco: unknown): unknown {
  const tcoEscIr = [
    [sym("lbl"), "r6_tco_esc"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("add-i"), 0n, 29n, 16n],
    [sym("bl"), "rt_b_cons"],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const tcoRaiseIr = [
    [sym("lbl"), "r6_tco_raise"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("bl"), "rt_b_vec_ref"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const tcoEscOut = xaBeA64PeepSiblingTco(tcoEscIr, frTco, null, null);
  return xaAppendFast(tcoEscOut, xaBeA64PeepSiblingTco(tcoRaiseIr, frTco, null, null));
}

/**
 * Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
 * Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
 */
// local
function xaBeA64R6CodegenSelftestColdCallShrinkWrap(ktOut: unknown, tagOut: unknown, rngOut: unknown, rng2Out: unknown, rngBadOut: unknown, maddOut: unknown, sinkOut: unknown, mvFwdOut: unknown, mvBwdOut: unknown, mvKeepOut: unknown, frTco: unknown, tcoOut: unknown, tcoEscOut: unknown): unknown {
  const ccOkIr = [
    [sym("lbl"), "r6_cc_ok"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 19n, 0n],
    [sym("cbz"), 1n, 10n],
    [sym("mov-rr"), 0n, 19n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), "rt_b_char_code_at"],
    [sym("add-r"), 0n, 0n, 19n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const ccOkOut = xaBeA64ColdCallSw(ccOkIr, frTco, null, null, null, xaCmodNew());
  const ccBadIr = [
    [sym("lbl"), "r6_cc_bad"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 19n, 0n],
    [sym("cbz"), 1n, 10n],
    [sym("mov-rr"), 0n, 19n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("add-i"), 19n, 19n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), "rt_b_char_code_at"],
    [sym("mov-rr"), 0n, 19n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const ccBadOut = xaBeA64ColdCallSw(ccBadIr, frTco, null, null, null, xaCmodNew());
  const x16EdgeIr = [
    [sym("lbl"), "r6_x16e"],
    [sym("movz"), 16n, 7n, 0n],
    [sym("cbz"), 0n, 10n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("mov-rr"), 0n, 16n],
    [sym("ret")]
  ];
  const x16EdgeOut = xaBeA64Peephole(x16EdgeIr);
  const ccX16Ir = [
    [sym("lbl"), "r6_cc_x16"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("mul"), 0n, 0n, 16n],
    [sym("cbz"), 1n, 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("bl"), "rt_b_char_code_at"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const ccX16Out = xaBeA64ColdCallSw(ccX16Ir, frTco, null, null, null, xaCmodNew());
  const invFlagM = mapPut(new Map(), 20n, [sym("ret"), null, null, true, null]);
  const invFlagBad = xaBeA64SwParseInvSplit(
    10n,
    [[sym("bcond"), "le", 20n], [sym("cmp-i"), 0n, 5n], [sym("bcond"), "eq", 20n]],
    0n,
    null,
    null,
    0n,
    invFlagM
  );
  const mvFtIr = [
    [sym("lbl"), "r6_mvft"],
    [sym("cbz"), 0n, 10n],
    [sym("bl"), "xfn_maybe_mv"],
    [sym("lbl"), 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const mvFtOut = xaBeA64PeepMvclrOpt(mvFtIr, null);
  const ren0 = mapPut(mapPut(new Map(), 0n, 10n), 3n, 11n);
  const stRet = xaBeA64SwBuildDirectStub([sym("ret"), null, null, true, null], new Map(), ren0, 0n, null);
  const stTail = xaBeA64SwBuildDirectStub([sym("tail"), null, "xfn_g", null, null], new Map(), ren0, 0n, null);
  const okKt = (
    (!(al_truthy(xaBeA64IrHasExactOpP(ktOut, [sym("cmp-i"), 0n, 0n]))))
      ? (
        (!(al_truthy(xaBeA64IrHasExactOpP(ktOut, [sym("movz"), 0n, 0n, 0n]))))
          ? xaBeA64IrHasExactOpP(ktOut, [sym("b"), 20n])
          : null
      )
      : null
  );
  const okTag = al_bool((!(al_truthy(xaBeA64IrHasExactOpP(tagOut, [sym("cmp-i"), 19n, 7n])))));
  const okRng = (
    al_truthy(xaBeA64IrHasExactOpP(rngOut, [sym("sub-i"), 16n, 0n, 384n]))
      ? xaBeA64IrHasExactOpP(rngOut, [sym("cmp-i"), 16n, 72n])
      : null
  );
  const okRng2 = (
    al_truthy(xaBeA64IrHasExactOpP(rng2Out, [sym("sub-i"), 16n, 2n, 776n]))
      ? xaBeA64IrHasExactOpP(rng2Out, [sym("cmp-i"), 16n, 200n])
      : null
  );
  const okRngBad = al_bool((!(al_truthy(xaBeA64IrHasExactOpP(rngBadOut, [sym("sub-i"), 16n, 0n, 384n])))));
  const okMadd = xaBeA64IrHasExactOpP(maddOut, [sym("madd"), 0n, 2n, 3n, 10n]);
  const okSink = (
    al_truthy(xaBeA64IrHasExactOpP(sinkOut, [sym("movz"), 1n, 16n, 0n]))
      ? al_bool((!(al_truthy(xaBeA64IrHasExactOpP(sinkOut, [sym("movz"), 0n, 16n, 0n])))))
      : null
  );
  const okMv = (
    al_bool((xaBeA64IrCountOpLoop(mvFwdOut, sym("str-x"), 0n) === 1n)) &&
    (
      al_bool((xaBeA64IrCountOpLoop(mvBwdOut, sym("str-x"), 0n) === 1n)) &&
      al_bool((xaBeA64IrCountOpLoop(mvKeepOut, sym("str-x"), 0n) === 1n))
    )
  );
  const okTco = (
    al_truthy(xaBeA64IrHasExactOpP(tcoOut, [sym("b"), "rt_b_cons"]))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(tcoOut, sym("bl")))))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(tcoEscOut, [sym("bl"), "rt_b_cons"]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(tcoEscOut, [sym("bl"), "rt_b_vec_ref"]))
                  ? al_bool((!(al_truthy(xaBeA64IrHasExactOpP(tcoEscOut, [sym("b"), "rt_b_vec_ref"])))))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const okCc = (
    (!(al_equal(nth(1n, ccOkOut), [sym("stp-pre"), 29n, 30n, 31n, -2n])))
      ? (al_truthy(xaBeA64IrHasOpP(ccOkOut, sym("stp-pre"))) ? al_equal(ccBadOut, ccBadIr) : null)
      : null
  );
  const okAdv = (
    al_truthy(xaBeA64IrHasExactOpP(x16EdgeOut, [sym("movz"), 0n, 7n, 0n]))
      ? (
        al_equal(ccX16Out, ccX16Ir)
          ? (
            (invFlagBad === null)
              ? (
                (xaBeA64IrCountOpLoop(mvFtOut, sym("str-x"), 0n) === 1n)
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(stRet, [sym("mov-rr"), 0n, 10n]))
                      ? (
                        (!(al_truthy(xaBeA64IrHasExactOpP(stRet, [sym("mov-rr"), 3n, 11n]))))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(stTail, [sym("mov-rr"), 0n, 10n]))
                              ? xaBeA64IrHasExactOpP(stTail, [sym("mov-rr"), 3n, 11n])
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
  return [okKt, okTag, okRng, okRng2, okRngBad, okMadd, okSink, okMv, okTco, okCc, okAdv];
}

/**
 * Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
 * `[x29, -16..-40]` before the first `bl` call.
 */
export function xaBeA64PadReloadsRootsScan(xs: unknown, mask: unknown): unknown {
  if ((xs === null)) {
    return al_bool((mask === 15n));
  } else if (al_eq(head(head(xs)), sym("bl"))) {
    return al_bool((mask === 15n));
  } else if (al_equal(head(xs), [sym("ldur-x"), 19n, 29n, -16n])) {
    return xaBeA64PadReloadsRootsScan(tail(xs), (mask | 1n));
  } else if (al_equal(head(xs), [sym("ldur-x"), 20n, 29n, -24n])) {
    return xaBeA64PadReloadsRootsScan(tail(xs), (mask | 2n));
  } else if (al_equal(head(xs), [sym("ldur-x"), 21n, 29n, -32n])) {
    return xaBeA64PadReloadsRootsScan(tail(xs), (mask | 4n));
  } else if (al_equal(head(xs), [sym("ldur-x"), 22n, 29n, -40n])) {
    return xaBeA64PadReloadsRootsScan(tail(xs), (mask | 8n));
  } else {
    return xaBeA64PadReloadsRootsScan(tail(xs), mask);
  }
}

/** Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`. */
export function xaBeA64PadReloadsRootsP(ir: unknown, lbl: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), [sym("lbl"), lbl])) {
    return xaBeA64PadReloadsRootsScan(tail(ir), 0n);
  } else {
    return xaBeA64PadReloadsRootsP(tail(ir), lbl);
  }
}

/**
 * Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
 * non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
 */
export function xaBeA64R12Selftest(): unknown {
  const wCcmpEq = xaBeA64InstWord([sym("ccmp-i"), 17n, 1n, 4n, "eq"], 0n, new Map());
  const wCcmpGt = xaBeA64InstWord([sym("ccmp-i"), 17n, 2n, 4n, "gt"], 0n, new Map());
  const chkOk = head(xaBeA64CheckIrFull(
    [[sym("lbl"), "f"], [sym("ccmp-i"), 17n, 1n, 4n, "eq"], [sym("ret")]],
    null,
    0n,
    true,
    0n
  ));
  const chkBadImm = al_bool((head(xaBeA64CheckIrFull(
    [[sym("lbl"), "f"], [sym("ccmp-i"), 17n, 32n, 4n, "eq"], [sym("ret")]],
    null,
    0n,
    true,
    0n
  )) === null));
  const chkBadNzcv = al_bool((head(xaBeA64CheckIrFull(
    [[sym("lbl"), "f"], [sym("ccmp-i"), 17n, 1n, 16n, "eq"], [sym("ret")]],
    null,
    0n,
    true,
    0n
  )) === null));
  const frMv = [
    sym("a64-frame"),
    true,
    null,
    2n,
    0n,
    3n,
    2n,
    ["x19", "x20"],
    null,
    null,
    null,
    new Map(),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    32n,
    new Map()
  ];
  const mv3Ir = reverse(
    nth(
      0n,
      xaBeA64EmitMvGprRecvCore(
        ["x0", "x1", "x2"],
        [cons(sym("gpr"), 0n), cons(sym("gpr"), 1n), cons(sym("gpr"), 2n)],
        [true, true, true],
        frMv,
        null,
        [null, null, xaCmodNew()]
      )
    )
  );
  const mv4sIr = reverse(
    nth(
      0n,
      xaBeA64EmitMvGprRecvCore(
        ["x0", "x1", "x2", "x3"],
        [cons(sym("gpr"), 0n), cons(sym("gpr"), 1n), cons(sym("gpr"), 2n), cons(sym("gpr"), 3n)],
        [true, null, true, true],
        frMv,
        null,
        [null, null, xaCmodNew()]
      )
    )
  );
  const mv3Ok = (
    al_truthy(xaBeA64IrHasExactOpP(mv3Ir, [sym("ldp-off"), 17n, 16n, 28n, 27n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(mv3Ir, [sym("ccmp-i"), 17n, 1n, 4n, "eq"]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(mv3Ir, [sym("ccmp-i"), 17n, 2n, 4n, "gt"]))
              ? (
                (xaBeA64IrCountOpLoop(mv3Ir, sym("csel"), 0n) === 2n)
                  ? (
                    (!(al_truthy(xaBeA64IrHasOpP(mv3Ir, sym("bcond")))))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(mv4sIr, [sym("ldp-off"), 17n, 16n, 28n, 27n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(mv4sIr, [sym("ccmp-i"), 17n, 2n, 4n, "eq"]))
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(mv4sIr, [sym("ccmp-i"), 17n, 3n, 4n, "gt"]))
                                  ? (
                                    al_bool((xaBeA64IrCountOpLoop(mv4sIr, sym("csel"), 0n) === 2n)) &&
                                    al_bool((!(al_truthy(xaBeA64IrHasOpP(mv4sIr, sym("bcond"))))))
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
  const diaBool = xaBeA64Peephole(
    [
      [sym("cmp-r"), 1n, 2n],
      [sym("bcond"), "eq", 10n],
      [sym("movz"), 0n, 7n, 0n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("adr-ldr-x"), 0n, "xsym_t"],
      [sym("lbl"), 11n],
      [sym("ret")]
    ]
  );
  const diaAlu = xaBeA64Peephole(
    [
      [sym("cmp-i"), 1n, 0n],
      [sym("bcond"), "gt", 10n],
      [sym("add-i"), 0n, 0n, 8n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("sub-i"), 0n, 0n, 8n],
      [sym("lbl"), 11n],
      [sym("ret")]
    ]
  );
  const diaCbz = xaBeA64Peephole(
    [
      [sym("cbz"), 1n, 10n],
      [sym("mov-rr"), 0n, 2n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 3n],
      [sym("lbl"), 11n],
      [sym("ret")]
    ]
  );
  const diaHeapNo = xaBeA64Peephole(
    [
      [sym("cmp-i"), 1n, 0n],
      [sym("bcond"), "eq", 10n],
      [sym("movz"), 0n, 7n, 0n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("ldur-x"), 0n, 2n, 7n],
      [sym("lbl"), 11n],
      [sym("ret")]
    ]
  );
  const diaNzcvNo = xaBeA64Peephole(
    [
      [sym("cmp-i"), 4n, 5n],
      [sym("cbz"), 1n, 10n],
      [sym("mov-rr"), 0n, 2n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 3n],
      [sym("lbl"), 11n],
      [sym("csel"), 0n, 0n, 4n, "eq"],
      [sym("ret")]
    ]
  );
  const diaOk = (
    al_truthy(xaBeA64IrHasOpP(diaBool, sym("csel")))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(diaBool, sym("bcond")))))
          ? (
            al_truthy(xaBeA64IrHasOpP(diaAlu, sym("csel")))
              ? (
                (!(al_truthy(xaBeA64IrHasOpP(diaAlu, sym("bcond")))))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(diaCbz, [sym("csel"), 0n, 3n, 2n, "eq"]))
                      ? (
                        (!(al_truthy(xaBeA64IrHasOpP(diaCbz, sym("cbz")))))
                          ? (
                            (!(al_truthy(xaBeA64IrHasOpP(diaHeapNo, sym("csel")))))
                              ? (
                                al_truthy(xaBeA64IrHasOpP(diaHeapNo, sym("cbz")))
                                  ? xaBeA64IrHasOpP(diaNzcvNo, sym("cbz"))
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
  const thrIr = xaBeA64PeepThreadJmps(
    [
      [sym("cbnz"), 0n, 10n],
      [sym("cbz"), 0n, 10n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("cbz"), 0n, 20n],
      [sym("lbl"), 11n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 20n],
      [sym("movz"), 0n, 2n, 0n],
      [sym("ret")]
    ]
  );
  const thrBpIr = xaBeA64PeepThreadJmpsBp(
    [
      [sym("tbnz"), 23n, 63n, 10n],
      [sym("tbnz"), 23n, 63n, 30n],
      [sym("tbnz"), 23n, 63n, 40n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("tbnz"), 23n, 63n, 20n],
      [sym("ret")],
      [sym("lbl"), 30n],
      [sym("tbnz"), 23n, 63n, 20n],
      [sym("ret")],
      [sym("lbl"), 40n],
      [sym("tbnz"), 23n, 63n, 10n],
      [sym("ret")],
      [sym("lbl"), 20n],
      [sym("ret")]
    ],
    mapPut(new Map(), 10n, true)
  );
  const thrOk = (
    al_truthy(xaBeA64IrHasExactOpP(thrIr, [sym("cbnz"), 0n, 11n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(thrIr, [sym("cbz"), 0n, 20n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(thrBpIr, [sym("tbnz"), 23n, 63n, 10n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(thrBpIr, [sym("tbnz"), 23n, 63n, 20n]))
                  ? xaBeA64IrHasExactOpP(thrBpIr, [sym("tbnz"), 23n, 63n, 40n])
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const smOut = xaBeA64Peephole(
    [
      [sym("movz"), 5n, 7n, 0n],
      [sym("cbnz"), 9n, 11n],
      [sym("and-r"), 5n, 8n, 19n],
      [sym("b"), 12n],
      [sym("lbl"), 13n],
      [sym("sub-i"), 5n, 0n, 1n],
      [sym("lbl"), 11n],
      [sym("lbl"), 12n],
      [sym("ret")]
    ]
  );
  const smRev = xaBeA64Peephole(
    [
      [sym("movz"), 5n, 7n, 0n],
      [sym("cbnz"), 9n, 11n],
      [sym("and-r"), 5n, 8n, 19n],
      [sym("b"), 12n],
      [sym("lbl"), 13n],
      [sym("sub-i"), 5n, 0n, 1n],
      [sym("lbl"), 12n],
      [sym("lbl"), 11n],
      [sym("ret")]
    ]
  );
  const smEnt = xaBeA64Peephole(
    [
      [sym("lbl"), 11n],
      [sym("add-r"), 0n, 0n, 5n],
      [sym("cbz"), 0n, 12n],
      [sym("movz"), 5n, 7n, 0n],
      [sym("cbnz"), 9n, 11n],
      [sym("movz"), 5n, 9n, 0n],
      [sym("lbl"), 12n],
      [sym("ret")]
    ]
  );
  const smOk = (
    al_bool((xaBeA64IrIndexExact(smOut, [sym("movz"), 5n, 7n, 0n], 0n) >= 0n)) &&
    (
      al_bool((xaBeA64IrIndexExact(smOut, [sym("movz"), 5n, 7n, 0n], 0n) < xaBeA64IrIndexExact(smOut, [sym("cbnz"), 9n, 12n], 0n))) &&
      (
        al_bool((xaBeA64IrIndexExact(smRev, [sym("movz"), 5n, 7n, 0n], 0n) >= 0n)) &&
        (
          al_bool((xaBeA64IrIndexExact(smRev, [sym("movz"), 5n, 7n, 0n], 0n) < xaBeA64IrIndexExact(smRev, [sym("cbnz"), 9n, 11n], 0n))) &&
          al_bool((xaBeA64IrIndexExact(smEnt, [sym("movz"), 5n, 7n, 0n], 0n) > xaBeA64IrIndexExact(smEnt, [sym("add-r"), 0n, 0n, 5n], 0n)))
        )
      )
    )
  );
  if ((al_equal(wCcmpEq, 4198566436n) &&
    al_equal(wCcmpGt, 4198681124n) &&
    al_truthy(chkOk) &&
    al_truthy(chkBadImm) &&
    al_truthy(chkBadNzcv) &&
    al_truthy(mv3Ok) &&
    al_truthy(diaOk) &&
    al_truthy(thrOk) &&
    al_truthy(smOk))) {
    return true;
  } else {
    throw new Error(("a64 r12 selftest failed: " + formatSexp(
  [
    sym("weq"),
    wCcmpEq,
    sym("wgt"),
    wCcmpGt,
    sym("chk"),
    chkOk,
    sym("bimm"),
    chkBadImm,
    sym("bnzcv"),
    chkBadNzcv,
    sym("mv3"),
    mv3Ok,
    sym("dia"),
    diaOk,
    sym("thr"),
    thrOk,
    sym("sm"),
    smOk,
    sym("dbool"),
    diaBool,
    sym("dalu"),
    diaAlu,
    sym("dcbz"),
    diaCbz,
    sym("dheap"),
    diaHeapNo,
    sym("dnzcv"),
    diaNzcvNo,
    sym("smout"),
    smOut,
    sym("smrev"),
    smRev,
    sym("sment"),
    smEnt
  ]
)));
  }
}

/** Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives. */
// local
function xaBeA64TestReadU32(s: unknown, i: unknown): unknown {
  return (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | (al_wrap((al_at(s, al_wrap((i + 2n))) << 16n)) | al_wrap((al_at(s, al_wrap((i + 3n))) << 24n)))));
}

/** Exercise file/memory sizes and a data relocation to a moved standalone buffer. */
// local
function xaBeA64AcrBssSelftest(): unknown {
  const forms = [[sym("lbl"), "_start"]];
  const ch = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(forms, 0n, xaBeA64StreamNew(0n, null)));
  const rtData = [[sym("lbl"), "rt_unix_fd_tab"], [sym("zeros"), 32768n]];
  const userData = [[sym("lbl"), "ptr"], [sym("addr"), "rt_unix_fd_tab"]];
  const elf = xaBeA64LinkAcrPacked([ch], rtData, userData);
  const s = xaChunksToBytes(tail(elf));
  const dataOff = xaBeA64TestReadU32(s, 128n);
  const dataVa = xaBeA64TestReadU32(s, 136n);
  return (
    al_bool((xaBeA64TestReadU32(s, 152n) === 8n)) &&
    (
      al_bool((xaBeA64TestReadU32(s, 160n) === 32784n)) &&
      (
        al_bool((al_len(s) === al_wrap((dataOff + 8n)))) &&
        al_bool((xaBeA64TestReadU32(s, dataOff) === al_wrap((dataVa + 16n))))
      )
    )
  );
}

/** Exercise a split pair, both GPR dependencies, and the signed scaled offset limits. */
// local
function xaBeA64R16PairSelftest(): unknown {
  const split = [
    [sym("ldur-x"), 1n, 29n, -16n],
    [sym("add-i"), 5n, 2n, 1n],
    [sym("add-i"), 6n, 1n, 2n],
    [sym("ldur-x"), 2n, 29n, -8n]
  ];
  const blocked = [
    [sym("ldur-x"), 1n, 29n, -16n],
    [sym("add-i"), 5n, 1n, 1n],
    [sym("add-i"), 6n, 2n, 2n],
    [sym("ldur-x"), 2n, 29n, -8n]
  ];
  const outOfRange = [
    [sym("ldr-x"), 1n, 0n, 512n],
    [sym("movz"), 4n, 1n, 0n],
    [sym("movz"), 5n, 1n, 0n],
    [sym("ldr-x"), 2n, 0n, 520n]
  ];
  const baseChanged = [
    [sym("str-x"), 1n, 3n, 0n],
    [sym("add-i"), 3n, 3n, 8n],
    [sym("movz"), 4n, 1n, 0n],
    [sym("str-x"), 2n, 3n, 8n]
  ];
  return (
    al_equal(xaBeA64PeepPairLdst(split, null), [[sym("add-i"), 5n, 2n, 1n], [sym("ldp-off"), 1n, 2n, 29n, -2n], [sym("add-i"), 6n, 1n, 2n]]) &&
    (
      al_equal(xaBeA64PeepPairLdst(blocked, null), blocked) &&
      (
        al_equal(xaBeA64PeepPairLdst(baseChanged, null), baseChanged) &&
        (
          al_equal(xaBeA64PeepPairLdst(outOfRange, null), outOfRange) &&
          al_equal(xaBeA64PeepPairLdst(
            [
              [sym("ldr-x"), 1n, 0n, 512n],
              [sym("movz"), 4n, 1n, 0n],
              [sym("movz"), 5n, 1n, 0n],
              [sym("ldr-x"), 2n, 0n, 504n]
            ],
            null
          ), [[sym("movz"), 4n, 1n, 0n], [sym("movz"), 5n, 1n, 0n], [sym("ldp-off"), 2n, 1n, 0n, 63n]])
        )
      )
    )
  );
}

/** Place one branch at an exact signed displacement and check both streaming and non-streaming layout. */
// local
function xaBeA64R16BranchLimit(op: unknown, farOp: unknown, limit: unknown, delta: unknown): unknown {
  const bitP = al_eq(op, sym("tbz"));
  const br = (al_truthy(bitP) ? [op, 0n, 63n, 2n] : [op, 0n, 2n]);
  const forms = (
    (delta < 0n)
      ? [
        [sym("lbl"), 2n],
        [sym("ret")],
        [sym("zeros"), al_wrap((al_wrap((0n - delta)) - 4n))],
        br,
        [sym("ret")]
      ]
      : [br, [sym("zeros"), al_wrap((delta - 4n))], [sym("lbl"), 2n], [sym("ret")]]
  );
  const layout = xaBeA64FnLayoutFixpoint(forms, 0n, 4194304n, new Map(), null);
  const raw = xaBeA64LayoutCodeFixpoint(forms, 0n, 4194304n);
  const expected = (((delta >= al_wrap((0n - limit))) && (delta < limit)) ? op : farOp);
  const pos = ((delta < 0n) ? 3n : 0n);
  return (
    al_eq(head(nth(pos, nth(4n, layout))), expected) &&
    al_eq(head(nth(pos, nth(2n, raw))), expected)
  );
}

/** Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range. */
// local
function xaBeA64R16BranchSelftest(): unknown {
  const cascade = [
    [sym("tbz"), 0n, 63n, 1n],
    [sym("cbnz"), 1n, 2n],
    [sym("zeros"), 32756n],
    [sym("lbl"), 1n],
    [sym("ret")],
    [sym("zeros"), 1048576n],
    [sym("lbl"), 2n],
    [sym("ret")]
  ];
  const wide = nth(4n, xaBeA64FnLayoutFixpoint(cascade, 0n, 4194304n, new Map(), null));
  const wideRaw = nth(2n, xaBeA64LayoutCodeFixpoint(cascade, 0n, 4194304n));
  return (
    al_truthy(xaBeA64R16BranchLimit(sym("tbz"), sym("tbz-far"), 32768n, 32764n))
      ? (
        al_truthy(xaBeA64R16BranchLimit(sym("tbz"), sym("tbz-far"), 32768n, 32768n))
          ? (
            al_truthy(xaBeA64R16BranchLimit(sym("tbz"), sym("tbz-far"), 32768n, -32768n))
              ? (
                al_truthy(xaBeA64R16BranchLimit(sym("tbz"), sym("tbz-far"), 32768n, -32772n))
                  ? (
                    al_truthy(xaBeA64R16BranchLimit(sym("cbnz"), sym("cbnz-far"), 1048576n, 1048572n))
                      ? (
                        al_truthy(xaBeA64R16BranchLimit(sym("cbnz"), sym("cbnz-far"), 1048576n, 1048576n))
                          ? (
                            al_truthy(xaBeA64R16BranchLimit(sym("cbnz"), sym("cbnz-far"), 1048576n, -1048576n))
                              ? (
                                al_truthy(xaBeA64R16BranchLimit(sym("cbnz"), sym("cbnz-far"), 1048576n, -1048580n))
                                  ? (
                                    al_equal(head(wide), [sym("tbz-far"), 0n, 63n, 1n]) &&
                                    (al_equal(head(tail(wide)), [sym("cbnz-far"), 1n, 2n]) && al_equal(wideRaw, wide))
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
}

/**
 * Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
 * when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
 */
export function xaBeA64CcswEcClobberSelftest(): unknown {
  const fr2 = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    [cons("x19", -16n), cons("x20", -24n)],
    null,
    null,
    null,
    -48n,
    -64n,
    -80n,
    -96n,
    32n,
    null,
    null,
    null,
    null,
    0n,
    0n,
    null,
    24n,
    null,
    0n,
    null
  ];
  const fr3 = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    [cons("x19", -16n), cons("x20", -24n), cons("x21", -32n)],
    null,
    null,
    null,
    -48n,
    -64n,
    -80n,
    -96n,
    32n,
    null,
    null,
    null,
    null,
    0n,
    0n,
    null,
    32n,
    null,
    0n,
    null
  ];
  const body = [
    [sym("add-i"), 8n, 1n, 1n],
    [sym("add-i"), 9n, 2n, 1n],
    [sym("add-i"), 10n, 3n, 1n],
    [sym("add-i"), 11n, 4n, 1n],
    [sym("add-i"), 12n, 4n, 2n],
    [sym("add-r"), 13n, 8n, 9n],
    [sym("add-r"), 14n, 10n, 11n],
    [sym("add-r"), 15n, 12n, 13n],
    [sym("add-r"), 0n, 14n, 15n],
    [sym("cbnz"), 1n, 99n]
  ];
  const ir2 = xaAppendFast(
    [
      [sym("lbl"), "ccsw_ec2"],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 32n],
      [sym("stur-x"), 31n, 29n, -8n],
      [sym("stur-x"), 19n, 29n, -16n],
      [sym("stur-x"), 20n, 29n, -24n],
      [sym("mov-rr"), 19n, 0n],
      [sym("mov-rr"), 20n, 7n]
    ],
    xaAppendFast(
      body,
      [
        [sym("add-r"), 0n, 19n, 20n],
        [sym("str-x"), 31n, 28n, 224n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("ldur-x"), 20n, 29n, -24n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")],
        [sym("lbl"), 99n],
        [sym("mov-rr"), 0n, 19n],
        [sym("mov-rr"), 1n, 20n],
        [sym("bl"), "rt_add2"],
        [sym("add-r"), 0n, 0n, 19n],
        [sym("add-r"), 0n, 0n, 20n],
        [sym("str-x"), 31n, 28n, 224n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("ldur-x"), 20n, 29n, -24n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]
    )
  );
  const out2 = xaBeA64ColdCallSw(ir2, fr2, null, null, null, xaCmodNew());
  const ok2 = (
    al_truthy(xaBeA64IrHasExactOpP(out2, [sym("mov-rr"), 6n, 0n]))
      ? (
        (!(al_truthy(xaBeA64IrHasExactOpP(out2, [sym("mov-rr"), 7n, 0n]))))
          ? (
            (!(al_truthy(xaBeA64IrHasExactOpP(out2, [sym("mov-rr"), 6n, 7n]))))
              ? xaBeA64IrHasExactOpP(out2, [sym("add-r"), 0n, 6n, 7n])
              : null
          )
          : null
      )
      : null
  );
  const ir3 = xaAppendFast(
    [
      [sym("lbl"), "ccsw_ec3"],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 32n],
      [sym("stur-x"), 31n, 29n, -8n],
      [sym("stur-x"), 19n, 29n, -16n],
      [sym("stur-x"), 20n, 29n, -24n],
      [sym("stur-x"), 21n, 29n, -32n],
      [sym("mov-rr"), 19n, 0n],
      [sym("mov-rr"), 20n, 7n],
      [sym("mov-rr"), 21n, 7n]
    ],
    xaAppendFast(
      body,
      [
        [sym("add-r"), 0n, 19n, 20n],
        [sym("add-r"), 0n, 0n, 21n],
        [sym("str-x"), 31n, 28n, 224n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("ldur-x"), 20n, 29n, -24n],
        [sym("ldur-x"), 21n, 29n, -32n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")],
        [sym("lbl"), 99n],
        [sym("mov-rr"), 0n, 19n],
        [sym("mov-rr"), 1n, 20n],
        [sym("bl"), "rt_add2"],
        [sym("add-r"), 0n, 0n, 21n],
        [sym("str-x"), 31n, 28n, 224n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("ldur-x"), 20n, 29n, -24n],
        [sym("ldur-x"), 21n, 29n, -32n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]
    )
  );
  const out3 = xaBeA64ColdCallSw(ir3, fr3, null, null, null, xaCmodNew());
  const ok3 = (
    (!(al_truthy(xaBeA64IrHasExactOpP(out3, [sym("mov-rr"), 7n, 0n]))))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(out3, [sym("mov-rr"), 6n, 0n]))
          ? xaBeA64IrHasExactOpP(out3, [sym("mov-rr"), 5n, 7n])
          : null
      )
      : null
  );
  return (al_truthy(ok2) ? ok3 : null);
}

/**
 * Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
 * full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
 */
export function xaBeA64Selftest(): unknown {
  const _encoderBitPatternSpotVals = xaBeA64SelftestEncoderBitPatternSpot();
  const lmod = head(_encoderBitPatternSpotVals);
  const cmod0 = nth(1n, _encoderBitPatternSpotVals);
  const fmap = nth(2n, _encoderBitPatternSpotVals);
  const irs = nth(3n, _encoderBitPatternSpotVals);
  const irArith = nth(4n, _encoderBitPatternSpotVals);
  const irReg = nth(5n, _encoderBitPatternSpotVals);
  const mfr = nth(6n, _encoderBitPatternSpotVals);
  const mfn = nth(7n, _encoderBitPatternSpotVals);
  const casIr = nth(8n, _encoderBitPatternSpotVals);
  const _rawStringDataRecordsVals = xaBeA64SelftestRawStringDataRecords(cmod0, fmap, casIr);
  const badChk = head(_rawStringDataRecordsVals);
  const badBig = nth(1n, _rawStringDataRecordsVals);
  const badStl = nth(2n, _rawStringDataRecordsVals);
  const badOrd = nth(3n, _rawStringDataRecordsVals);
  const m4bSysOk = nth(4n, _rawStringDataRecordsVals);
  const irAl = nth(5n, _rawStringDataRecordsVals);
  const irFl = nth(6n, _rawStringDataRecordsVals);
  const irSy = nth(7n, _rawStringDataRecordsVals);
  const trIr = nth(8n, _rawStringDataRecordsVals);
  const trStubs = nth(9n, _rawStringDataRecordsVals);
  const _auditBackstopsRootGatingVals = xaBeA64SelftestAuditBackstopsRootGating(cmod0, fmap, mfr, m4bSysOk, irAl, irFl, irSy, trIr, trStubs);
  const shkU = head(_auditBackstopsRootGatingVals);
  const m4bOk = nth(1n, _auditBackstopsRootGatingVals);
  const limOk = nth(2n, _auditBackstopsRootGatingVals);
  const erNojit = nth(3n, _auditBackstopsRootGatingVals);
  const gateOk = nth(4n, _auditBackstopsRootGatingVals);
  const rxVm = nth(5n, _auditBackstopsRootGatingVals);
  const rxLm = nth(6n, _auditBackstopsRootGatingVals);
  const rxL64 = nth(7n, _auditBackstopsRootGatingVals);
  const rxL32 = nth(8n, _auditBackstopsRootGatingVals);
  const rxL1 = nth(9n, _auditBackstopsRootGatingVals);
  const rxLf64 = nth(10n, _auditBackstopsRootGatingVals);
  const rxS64 = nth(11n, _auditBackstopsRootGatingVals);
  const rxS32 = nth(12n, _auditBackstopsRootGatingVals);
  const rxD16 = nth(13n, _auditBackstopsRootGatingVals);
  const rxSc3 = nth(14n, _auditBackstopsRootGatingVals);
  const shiftOk = nth(15n, _auditBackstopsRootGatingVals);
  const _r3ChecksCombinedRtVals = xaBeA64SelftestR3ChecksCombinedRt(shkU, rxL64, rxL32, rxL1, rxLf64, rxS64, rxS32, rxD16, rxSc3);
  const rxOk = head(_r3ChecksCombinedRtVals);
  const cbzLbls = nth(1n, _r3ChecksCombinedRtVals);
  const wCbz = nth(2n, _r3ChecksCombinedRtVals);
  const wCbnz = nth(3n, _r3ChecksCombinedRtVals);
  const wCbzFar = nth(4n, _r3ChecksCombinedRtVals);
  const badCbz = nth(5n, _r3ChecksCombinedRtVals);
  const widenCbz = nth(6n, _r3ChecksCombinedRtVals);
  const rtFullPr = nth(7n, _r3ChecksCombinedRtVals);
  const rtShkPr = nth(8n, _r3ChecksCombinedRtVals);
  const r3Mod = nth(9n, _r3ChecksCombinedRtVals);
  const _r4PerfCodegenChecksVals = xaBeA64SelftestR4PerfCodegenChecks(lmod, cmod0, fmap, irs, irArith, irReg, mfn, trIr, cbzLbls, wCbz, wCbnz, wCbzFar, badCbz, widenCbz, rtFullPr, rtShkPr, r3Mod);
  const irLeafOk = head(_r4PerfCodegenChecksVals);
  const irLeafFr = nth(1n, _r4PerfCodegenChecksVals);
  const irMem = nth(2n, _r4PerfCodegenChecksVals);
  const lfId2p = nth(3n, _r4PerfCodegenChecksVals);
  const r4Ok = nth(4n, _r4PerfCodegenChecksVals);
  const r3Ok = nth(5n, _r4PerfCodegenChecksVals);
  const sbTrIr = nth(6n, _r4PerfCodegenChecksVals);
  const irClo = nth(4n, irs);
  const abiF64str = xaBeA64RtAbi("rt_f64_to_str_raw");
  const bm0 = xaBeA64EncodeBitmask(6148914691236517205n);
  const immBm0 = reverse(xaBeA64EmitImm64Onto(0n, 6148914691236517205n, null));
  const _r5IrsVals = xaBeA64SelftestR5Irs(cmod0, mfr, rxVm, rxLm);
  const peepOut = head(_r5IrsVals);
  const sd16Ir = nth(1n, _r5IrsVals);
  const ovfAddR = nth(2n, _r5IrsVals);
  const addcNegR = nth(3n, _r5IrsVals);
  const fmaIr = nth(4n, _r5IrsVals);
  const r5Mod = nth(5n, _r5IrsVals);
  const r5Irs = nth(6n, _r5IrsVals);
  const irR5Tst = nth(0n, r5Irs);
  const r5Ok = xaBeA64SelftestR5Ok(cmod0, erNojit, sbTrIr, irClo, abiF64str, bm0, immBm0, peepOut, sd16Ir, ovfAddR, addcNegR, fmaIr, r5Mod, r5Irs, irR5Tst);
  const _adversarialAuditRegressionsBjoinVals = xaBeA64SelftestAdversarialAuditRegressionsBjoin(cmod0, sbTrIr);
  const r15Ok = head(_adversarialAuditRegressionsBjoinVals);
  const advOk = nth(1n, _adversarialAuditRegressionsBjoinVals);
  if ((al_truthy(xaBeA64FarUnconditionalSelftest()) &&
    al_truthy(xaBeA64NeonSelftest()) &&
    al_truthy(xaBeA64W256Selftest()) &&
    al_truthy(xaBeA64ScalarDensSelftest()) &&
    al_truthy(xaBeA64OptCodegenSelftest()) &&
    al_truthy(xaBeA64P4CodegenSelftest()) &&
    al_truthy(xaBeA64R2CodegenSelftest()) &&
    al_truthy(xaBeA64R3CodegenSelftest()) &&
    al_truthy(xaBeA64Cmp0TstSelftest()) &&
    al_truthy(xaBeA64ShcmpReuseSelftest()) &&
    al_truthy(xaBeA64R12Selftest()) &&
    al_truthy(xaBeA64CcswEcClobberSelftest()) &&
    stringp(xaBeA64LeafSelftest()) &&
    (head(badChk) === null) &&
    (head(badBig) === null) &&
    (head(badStl) === null) &&
    (head(badOrd) === null) &&
    al_truthy(m4bOk) &&
    al_truthy(limOk) &&
    al_truthy(gateOk) &&
    al_truthy(rxOk) &&
    al_truthy(shiftOk) &&
    al_truthy(r3Ok) &&
    al_truthy(r4Ok) &&
    al_truthy(r5Ok) &&
    al_truthy(advOk))) {
    return true;
  } else {
    throw new Error(("a64 selftest failed: " + formatSexp(
  [
    sym("m4b"),
    m4bOk,
    sym("lim"),
    limOk,
    sym("gate"),
    gateOk,
    sym("rx"),
    rxOk,
    sym("shift"),
    shiftOk,
    sym("r3"),
    r3Ok,
    sym("r4"),
    r4Ok,
    sym("r5"),
    r5Ok,
    sym("r15"),
    r15Ok,
    sym("wcbz"),
    wCbz,
    sym("wcbnz"),
    wCbnz,
    sym("wcfar"),
    wCbzFar,
    sym("badcbz"),
    head(badCbz),
    sym("widen"),
    xaBeA64IrHasOpP(nth(2n, widenCbz), sym("cbz-far")),
    sym("reg-stp"),
    xaBeA64IrHasOpP(irReg, sym("stp-pre")),
    sym("leaf-stp"),
    xaBeA64IrHasOpP(irLeafOk, sym("stp-pre")),
    sym("lfr-stp"),
    xaBeA64IrHasOpP(irLeafFr, sym("stp-pre")),
    sym("lfid"),
    lfId2p,
    sym("c0id"),
    xaCmodXcmid(cmod0),
    sym("arith-csel"),
    xaBeA64IrHasOpP(irArith, sym("csel")),
    sym("leaf-csel"),
    xaBeA64IrHasOpP(irLeafOk, sym("csel")),
    sym("leaf-ir"),
    irLeafOk,
    sym("mem-ir"),
    irMem,
    sym("w64"),
    xaBeA64InstWord([sym("ldr-rx"), 0n, 1n, 2n, 1n], 0n, new Map()),
    sym("w32"),
    xaBeA64InstWord([sym("ldrsw-rx"), 0n, 1n, 2n, 1n], 0n, new Map()),
    sym("ws64"),
    xaBeA64InstWord([sym("str-rx"), 0n, 1n, 2n, 0n], 0n, new Map()),
    sym("l64"),
    rxL64,
    sym("l32"),
    rxL32,
    sym("l1"),
    rxL1,
    sym("lf64"),
    rxLf64,
    sym("s64"),
    rxS64,
    sym("s32"),
    rxS32,
    sym("d16"),
    rxD16,
    sym("sc3"),
    rxSc3
  ]
)));
  }
}

/**
 * Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
 * live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
 * Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
 */
export function xaBeA64RawMvPeepSelftest(): unknown {
  const dceIr = [
    [sym("lbl"), "rmv_dce"],
    [sym("bl"), "xfn_rmv_callee"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("movz"), 1n, 5n, 0n],
    [sym("movz"), 2n, 7n, 0n],
    [sym("ret")]
  ];
  const dceRmv = xaBeA64PeepholeCoreSvEx(dceIr, -1000000000n, true, null, null, true);
  const dceSv = xaBeA64PeepholeCoreSvEx(dceIr, -1000000000n, true, null, null, null);
  const r1Ir = [
    [sym("lbl"), "rmv_ret1"],
    [sym("mov-rr"), 1n, 0n],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", 10n],
    [sym("movz"), 1n, 9n, 0n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const r1Rmv = xaBeA64PeepholeCoreSvEx(r1Ir, -1000000000n, true, null, null, true);
  const r1Sv = xaBeA64PeepholeCoreSvEx(r1Ir, -1000000000n, true, null, null, null);
  const exIr = [
    [sym("lbl"), "rmv_ex"],
    [sym("bl"), "xfn_rmv_callee"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ret")]
  ];
  const pbRmv = head(nth(
    0n,
    xaBeA64PeepSplitBlksEx(
      exIr,
      0n,
      null,
      null,
      null,
      0n,
      0n,
      477630463n,
      477626369n,
      null,
      true,
      null,
      new Map(),
      null
    )
  ));
  const pbSv = head(nth(
    0n,
    xaBeA64PeepSplitBlksEx(
      exIr,
      0n,
      null,
      null,
      null,
      0n,
      0n,
      477630463n,
      477626369n,
      null,
      null,
      null,
      new Map(),
      null
    )
  ));
  const rbRmv = head(head(xaBeA64RcsSplitBlksEx(exIr, 0n, null, null, null, 0n, 0n, 0n, null, true, new Map(), null)));
  const rbSv = head(head(xaBeA64RcsSplitBlksEx(exIr, 0n, null, null, null, 0n, 0n, 0n, null, null, new Map(), null)));
  return (
    al_truthy(xaBeA64IrHasExactOpP(dceRmv, [sym("movz"), 1n, 5n, 0n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(dceRmv, [sym("movz"), 2n, 7n, 0n]))
          ? (
            (!(al_truthy(xaBeA64IrHasExactOpP(dceSv, [sym("movz"), 1n, 5n, 0n]))))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(r1Rmv, [sym("mov-rr"), 1n, 0n]))
                  ? (
                    al_bool((!(al_truthy(xaBeA64IrHasExactOpP(r1Sv, [sym("mov-rr"), 1n, 0n]))))) &&
                    (
                      al_bool((nth(5n, pbRmv) === 536346879n)) &&
                      (
                        al_bool((nth(5n, pbSv) === 536346625n)) &&
                        (al_bool((nth(5n, rbRmv) === 536346879n)) && al_bool((nth(5n, rbSv) === 536346625n)))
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
}

/**
 * Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
 * Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
 */
// local
function xaBeA64SelftestEncoderBitPatternSpot(): unknown {
  const _r16Pair = (
    al_truthy(xaBeA64R16PairSelftest())
      ? true
      : (() => { throw new Error("a64 R16 pairing selftest failed"); })()
  );
  const _r16Branch = (
    al_truthy(xaBeA64R16BranchSelftest())
      ? true
      : (() => { throw new Error("a64 R16 branch range selftest failed"); })()
  );
  const _rawMvPeep = (
    al_truthy(xaBeA64RawMvPeepSelftest())
      ? true
      : (() => { throw new Error("a64 raw-mv peephole selftest failed"); })()
  );
  const _acrBssCheck = (
    al_truthy(xaBeA64AcrBssSelftest())
      ? true
      : (() => { throw new Error("a64 ACR BSS layout selftest failed"); })()
  );
  const _tailFrameCheck = xaBeX64TailFrameSelftest(true);
  const _localPeepCheck = (
    al_truthy(xaBeA64R5LocalPeepSelftest())
      ? true
      : (() => { throw new Error("a64 R5 local peephole selftest failed"); })()
  );
  const _pcMixedCheck = (
    al_truthy(xaBeA64ParcopyMixedSelftest())
      ? true
      : (() => { throw new Error("a64 mixed GPR/FP parcopy selftest failed"); })()
  );
  const _cmp0TstCheck = xaBeA64Cmp0TstSelftest();
  const _p9PeepCheck = xaBeA64P9PeepSelftest();
  const _rotateCheck = xaBeA64RotateSelftest();
  const _mmioCheck = xaBeA64MmioSelftest();
  const _r11PeepFail = xaBeA64R11PeepEdgeSelftest();
  const _r11PeepCheck = (
    (_r11PeepFail === null)
      ? true
      : (() => { throw new Error(("a64 R11 peephole edge selftest failed: " + _r11PeepFail)); })()
  );
  const _r6Check = (
    al_truthy(xaBeA64R6CodegenSelftest())
      ? true
      : (() => { throw new Error("a64 R6 codegen selftest failed"); })()
  );
  const wRet = xaBeA64InstWord([sym("ret")], 4194480n, null);
  const wSvc = xaBeA64InstWord([sym("svc"), 0n], 4194480n, null);
  const wCmpAsr63 = xaBeA64InstWord([sym("cmp-r-asr63"), 16n, 0n], 4194480n, null);
  const wCmpsp = xaBeA64InstWord([sym("cmp-sp"), 31n, 16n], 4194480n, null);
  const wCnt = xaBeA64InstWord([sym("cnt-8b"), 31n, 31n], 4194480n, null);
  const wAddext = xaBeA64InstWord([sym("add-ext"), 31n, 31n, 16n], 4194480n, null);
  const wSubext = xaBeA64InstWord([sym("sub-ext"), 31n, 31n, 16n], 4194480n, null);
  const wBrk = xaBeA64InstWord([sym("brk"), 1n], 4194480n, null);
  const wDccvau = xaBeA64InstWord([sym("dc-cvau"), 16n], 4194480n, null);
  const wIcivau = xaBeA64InstWord([sym("ic-ivau"), 16n], 4194480n, null);
  const wCtr = xaBeA64InstWord([sym("mrs-ctr-el0"), 11n], 4194480n, null);
  const lblsT = mapPut(new Map(), "t", cons(4259840n, null));
  const wAdrp = xaBeA64AdrpWords(0n, "t", 4194480n, lblsT);
  const encOk = (
    al_bool((wRet === 3596551104n)) &&
    (
      al_bool((wSvc === 3556769793n)) &&
      (
        al_bool((wCmpAsr63 === 3951099423n)) &&
        (
          al_bool((wCmpsp === 3945817087n)) &&
          (
            al_bool((wCnt === 237001727n)) &&
            (
              al_bool((wAddext === 2335204351n)) &&
              (
                al_bool((wSubext === 3408946175n)) &&
                (
                  al_bool((wBrk === 3558866976n)) &&
                  (
                    al_bool((wDccvau === 3574299440n)) &&
                    (
                      al_bool((wIcivau === 3574297904n)) &&
                      (
                        al_bool((wCtr === 3577413675n)) &&
                        (al_bool((head(wAdrp) === 2415919232n)) && al_bool((tail(wAdrp) === 2432696320n)))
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
  const _e1 = (
    al_truthy(encOk)
      ? null
      : (() => { throw new Error(("enc-ok failed: cmp-asr63=" + al_str(wCmpAsr63))); })()
  );
  const rawElf = xaBeA64EmitRawElf(
    [
      [sym("label"), "_start"],
      [sym("movz"), 0n, 42n, 0n],
      [sym("movz"), 8n, 93n, 0n],
      [sym("svc"), 0n],
      [sym("ret")]
    ]
  );
  const seg2Elf = xaBeA64EmitElf(
    [
      [sym("lbl"), "_start"],
      [sym("adr-lbl"), 0n, "msg"],
      [sym("movz"), 0n, 0n, 0n],
      [sym("movz"), 8n, 94n, 0n],
      [sym("svc"), 0n]
    ],
    [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6n]],
    0n
  );
  const _e2 = (
    ((head(rawElf) > 120n) &&
      (head(seg2Elf) > 176n) &&
      (head(seg2Elf) < 65536n) &&
      al_equal(xaBeA64DataSegLayout(290001n, 4194304n), cons(290016n, 4549856n)) &&
      al_equal(xaBeA64DataSegLayout(65536n, 4194304n), cons(65536n, 4259840n)))
      ? null
      : (() => { throw new Error("elf size check failed"); })()
  );
  const pr = xaAirParseStr(xaBeA64SelftestSrc());
  const hmod = (
    al_truthy(head(pr))
      ? tail(pr)
      : (() => { throw new Error(("selftest parse error: " + tail(pr))); })()
  );
  const lr = xaAirH2lMod(hmod);
  const lmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const cmod0 = xaCmodNew();
  const fmap = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3n]), "m3_features", ["xfn_m3_features", "xclo_m3_features", 2n]), "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2n]), "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2n]), "sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3n]), "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2n]), "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2n]), "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11n]), "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4n]), "helper", ["xfn_helper", "xclo_helper", 7n]);
  const crFull = xaBeA64CompileModOpts(lmod, fmap, cmod0, null, null);
  const crFast = xaBeA64CompileModOpts(lmod, fmap, cmod0, true, null);
  const _fullChk = (al_truthy(xaAirErrP(crFull)) ? (() => { throw new Error(tail(crFull)); })() : null);
  const _fastChk = (al_truthy(xaAirErrP(crFast)) ? (() => { throw new Error(tail(crFast)); })() : null);
  const prPriv = xaAirParseStr(xaBeA64SelftestPrivSrc());
  const privMod = (
    al_truthy(head(prPriv))
      ? tail(prPriv)
      : (() => { throw new Error(("priv parse error: " + tail(prPriv))); })()
  );
  const crPriv = xaBeA64CompileModOpts(privMod, fmap, cmod0, null, true);
  const _privChk = (al_truthy(xaAirErrP(crPriv)) ? (() => { throw new Error(tail(crPriv)); })() : null);
  const irs = nth(0n, tail(crFull));
  const pirs = nth(0n, tail(crPriv));
  const irArith = nth(1n, irs);
  const irReg = nth(8n, irs);
  const irSys = nth(0n, pirs);
  const irOk = (
    al_truthy(xaBeA64IrHasOpP(irArith, sym("smulh")))
      ? (
        al_truthy(xaBeA64IrHasOpP(irArith, sym("cmp-r-asr63")))
          ? (
            al_truthy(xaBeA64IrHasLblRefP(irArith, "rt_sb_stack_err"))
              ? (
                al_truthy(xaBeA64IrHasOpP(irArith, sym("fadd-d")))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irArith, sym("fcvtzs-xd")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(irSys, sym("svc")))
                          ? (
                            al_truthy(xaBeA64IrHasLblDefP(irSys, "my_sys_alias"))
                              ? (
                                (!(al_truthy(xaBeA64IrHasLblRefP(irSys, "rt_sb_stack_err"))))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(irReg, [sym("fmov-dx"), 30n, 17n]))
                                      ? (
                                        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(irReg, [sym("fmov-dx"), 30n, 16n]))))) &&
                                        al_bool((xaBeA64IrCountOpLoop(irReg, sym("fcvt-ds"), 0n) === 1n))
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
  const _e3 = (al_truthy(irOk) ? null : (() => { throw new Error("ir-ok check failed"); })());
  const mfr = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    null,
    null,
    mapPut(new Map(), 0n, -32n),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    null,
    new Map()
  ];
  const mfn = xaAirMkFn("m", null, null, null, null, null, new Map(), null, new Map(), null);
  const cvtVm = mapPut(mapPut(new Map(), "fx", 1n), "d", 0n);
  const cvtLm = mapPut(mapPut(new Map(), 1n, "d0"), 0n, [sym("raw-slot"), 0n]);
  const cvtCtx = [fmap, new Map(), cvtLm, cvtVm, mfr, null, new Map(), new Map(), new Map(), null];
  const cvtIns = xaAirMkInst([["d", "i64"]], "l.cvt.i64.f64", [[sym("var"), "fx"]], null, null, null);
  const cvtIr = reverse(nth(0n, xaBeA64LowerInst(cvtIns, 0n, mfn, cvtCtx, [null, null, cmod0])));
  const cvtOk = (
    al_truthy(xaBeA64IrHasExactOpP(cvtIr, [sym("adds-i"), 31n, 17n, 1n]))
      ? al_bool((!(al_truthy(xaBeA64IrHasExactOpP(cvtIr, [sym("adds-i"), 17n, 17n, 1n])))))
      : null
  );
  const _e4a = (
    al_truthy(cvtOk)
      ? null
      : (() => { throw new Error("l.cvt.i64.f64 spilled dst check failed"); })()
  );
  const casVm = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "n", 4n), "o", 3n), "p", 2n), "ok", 1n), "d", 0n);
  const casLm = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), 4n, "x3"), 3n, "x2"), 2n, "x11"), 1n, "x1"), 0n, "x0");
  const casIr = reverse(
    nth(
      0n,
      xaBeA64EmitAtomic(
        "cas",
        "i64",
        [["d", "i64"], ["ok", "b1"]],
        [[sym("var"), "p"], [sym("i"), 0n], [sym("var"), "o"], [sym("var"), "n"]],
        casLm,
        casVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const casOk = (
    al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -48n]))))) &&
    (
      al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -64n]))))) &&
      (
        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -80n]))))) &&
        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("str-x"), 11n, 31n, 0n])))))
      )
    )
  );
  const _e4b = (
    al_truthy(casOk)
      ? null
      : (() => { throw new Error("l.cas x11 preservation check failed"); })()
  );
  const lepSt = xaBeA64LoadExtraParams(true, null, mfr, [null, null, cmod0]);
  const _e4c = (
    al_truthy(xaBeA64IrHasExactOpP(nth(0n, lepSt), [sym("str-x"), 31n, 28n, 200n]))
      ? null
      : (() => { throw new Error("load-extra-params stale [x28+200] check failed"); })()
  );
  const qfR = xaBeA64InitQval(f64(1.5), 0n, 0n, cmod0, null);
  const qvR = xaBeA64InitQval(xaBeA64NormQval([10n, [20n, 30n]]), 0n, 0n, cmod0, null);
  const _e4d = (
    (pairp(nth(2n, qfR)) &&
      al_truthy((() => {
        const qfi = head(nth(2n, qfR));
        return (
          al_eq(head(qfi), sym("adr-lbl-add")) &&
          (al_equal(nth(1n, qfi), 0n) && al_equal(nth(3n, qfi), 5n))
        );
      })()) &&
      (nth(0n, qvR) >= 4n))
      ? null
      : (() => { throw new Error("init-qval f64/nested-vec check failed"); })()
  );
  return [lmod, cmod0, fmap, irs, irArith, irReg, mfr, mfn, casIr];
}

/**
 * Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
 * Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
 */
// local
function xaBeA64SelftestRawStringDataRecords(cmod0: unknown, fmap: unknown, casIr: unknown): unknown {
  const sg17Ir = reverse(nth(0n, xaBeA64StoreGpr(cons(sym("mem"), -300n), 17n, [null, null, cmod0])));
  const _e4e = (
    (al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("str-x"), 16n, 31n, 0n])) &&
      al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("ldr-x"), 16n, 31n, 0n])) &&
      al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("str-x"), 17n, 16n, 0n])))
      ? null
      : (() => { throw new Error("store-gpr x17 deep-slot x16 save/restore check failed"); })()
  );
  const _e4f = (
    (al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stp-pre"), 14n, 15n, 31n, -2n])) &&
      al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("ldp-post"), 14n, 15n, 31n, 2n])) &&
      (!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 14n, 29n, -80n])))))
      ? null
      : (() => { throw new Error("emit-atomic t2/t3 stack save check failed"); })()
  );
  const spOffIr = reverse(xaBeA64EmitStoreOffOnto(sym("x"), 17n, 31n, -300n, 31n, null));
  const _e4g = (
    al_truthy(xaBeA64IrHasExactOpP(spOffIr, [sym("sub-i"), 15n, 31n, 284n]))
      ? null
      : (() => { throw new Error("emit-store-off-onto rn=31 offset adjust check failed"); })()
  );
  const _e4h = (
    (al_truthy(xaBeA64RawStrAlignOkP(24n)) && al_truthy(xaBeA64BcloAlignOkP()))
      ? null
      : (() => { throw new Error("raw string / static closure .data 8-byte alignment check failed"); })()
  );
  const badChk = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("ret")]], null, 0n, null);
  const badBig = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("movz"), 0n, 184467440737095516160n, 0n], [sym("ret")]],
    null,
    0n,
    true
  );
  const badStl = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("stlxr-x"), 8n, 8n, 9n], [sym("ret")]], null, 0n, true);
  const badOrd = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("mov-rr"), 29n, 31n], [sym("stp-pre"), 29n, 30n, 31n, -2n], [sym("ret")]],
    true,
    0n,
    true
  );
  const m4bSysOk = (
    al_equal(xaBeA64SysNum("fchmod"), 52n) &&
    (
      al_equal(xaBeA64SysNum("fchmodat"), 53n) &&
      (
        al_equal(xaBeA64SysNum("prctl"), 167n) &&
        (
          al_equal(xaBeA64SysNum("accept4"), 242n) &&
          (
            al_equal(xaBeA64SysNum("prlimit64"), 261n) &&
            (
              al_equal(xaBeA64SysNum("seccomp"), 277n) &&
              (al_equal(xaBeA64SysNum("statx"), 291n) && al_equal(xaBeA64SysNum("close_range"), 436n))
            )
          )
        )
      )
    )
  );
  const m4bSrc = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
  const m4bPr = xaAirParseStr(m4bSrc);
  const m4bMod = (
    al_truthy(head(m4bPr))
      ? tail(m4bPr)
      : (() => { throw new Error(("m4b a64 parse: " + tail(m4bPr))); })()
  );
  const m4bCr = xaBeA64CompileModOpts(m4bMod, fmap, cmod0, null, true);
  const _m4bChk = (al_truthy(xaAirErrP(m4bCr)) ? (() => { throw new Error(tail(m4bCr)); })() : null);
  const m4bIrs = nth(0n, tail(m4bCr));
  const irAl = nth(0n, m4bIrs);
  const irFl = nth(1n, m4bIrs);
  const irSy = nth(2n, m4bIrs);
  const trIr = xaBeA64TrampolineIr();
  const trStubs = [
    [sym("lbl"), "rt_sigaction_ign_pipe"],
    [sym("ret")],
    [sym("lbl"), "rt_init_main_stk"],
    [sym("ret")],
    [sym("lbl"), "rt_w1s_init_heap"],
    [sym("ret")],
    [sym("lbl"), "rt_intern_buf"],
    [sym("ret")],
    [sym("lbl"), "xa_init_program"],
    [sym("ret")],
    [sym("lbl"), "rt_freeze_const_globals"],
    [sym("ret")],
    [sym("lbl"), "rt_w1s_str_from_cstr"],
    [sym("ret")],
    [sym("lbl"), "rt_b_cons"],
    [sym("ret")],
    [sym("lbl"), "rt_sandbox_worker_main"],
    [sym("ret")],
    [sym("lbl"), "rt_find_export"],
    [sym("ret")],
    [sym("lbl"), "rt_b_string_to_number"],
    [sym("ret")],
    [sym("lbl"), "rt_b_parse_lisp"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_args_list"],
    [sym("ret")],
    [sym("lbl"), "rt_b_car"],
    [sym("ret")],
    [sym("lbl"), "rt_b_cdr"],
    [sym("ret")],
    [sym("lbl"), "rt_b_reverse"],
    [sym("ret")],
    [sym("lbl"), "rt_apply_list"],
    [sym("ret")],
    [sym("lbl"), "rt_b_format_sexp"],
    [sym("ret")],
    [sym("lbl"), "rt_write_cstr"],
    [sym("ret")],
    [sym("lbl"), "rt_gc_run"],
    [sym("ret")],
    [sym("lbl"), "rt_err_notfn"],
    [sym("ret")],
    [sym("lbl"), "rt_err_arity"],
    [sym("ret")],
    [sym("lbl"), "rt_err_arity_clo"],
    [sym("ret")],
    [sym("lbl"), "rt_err_type"],
    [sym("ret")],
    [sym("lbl"), "rt_err_i64_val"],
    [sym("ret")],
    [sym("lbl"), "rt_err_not_vec"],
    [sym("ret")],
    [sym("lbl"), "rt_sb_stack_err"],
    [sym("ret")],
    [sym("lbl"), "rt_err_catch_depth"],
    [sym("ret")],
    [sym("lbl"), "rt_arena_unwind_to"],
    [sym("ret")],
    [sym("lbl"), "rt_arena_unwind_to_depth"],
    [sym("ret")],
    [sym("lbl"), "rt_b_vec"],
    [sym("ret")],
    [sym("lbl"), "rt_fatal_str"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_file_arg"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_aln_file_arg"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_aln_manifest"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_env_telemetry"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_validate_flags"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_run_repl"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_run_comp_daemon"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_emit_result"],
    [sym("ret")],
    [sym("lbl"), "rt_print_profile"],
    [sym("ret")],
    [sym("lbl"), "rt_w2s_jit_cli_exec"],
    [sym("ret")],
    [sym("lbl"), "rt_w2s_jit_cli_cleanup"],
    [sym("ret")]
  ];
  return [badChk, badBig, badStl, badOrd, m4bSysOk, irAl, irFl, irSy, trIr, trStubs];
}

/**
 * Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
 * Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
 */
// local
function xaBeA64SelftestAuditBackstopsRootGating(cmod0: unknown, fmap: unknown, mfr: unknown, m4bSysOk: unknown, irAl: unknown, irFl: unknown, irSy: unknown, trIr: unknown, trStubs: unknown): unknown {
  const trElf = xaBeA64EmitElf(
    xaAppendFast(trIr, trStubs),
    xaAppendFast(
      xaBeA64RtDataFor(null),
      [
        [sym("lbl"), "xa_exports_table"],
        [sym("u64"), 0n],
        [sym("u64"), 0n],
        [sym("u64"), 0n],
        [sym("lbl"), "xa_prof_table"],
        [sym("u64"), 0n]
      ]
    ),
    0n
  );
  const shkUPr = xaAirParseStr("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))");
  const shkU = (al_truthy(head(shkUPr)) ? tail(shkUPr) : (() => { throw new Error("shk_u parse"); })());
  const shkRt = xaBeA64ShakeRtFns(shkU, xaAirRtCoreMod("aarch64"), null);
  const shkFns = xaAirModFuncs(shkRt);
  const m4bOk = (
    al_truthy(m4bSysOk)
      ? (
        al_truthy(xaBeA64IrHasOpP(irAl, sym("stp-pre")))
          ? (
            al_truthy(xaBeA64IrHasOpP(irAl, sym("sub-i")))
              ? (
                al_truthy(head(xaBeA64CheckIrOpts(irAl, null, 0n, null)))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irFl, sym("mrs-ctr-el0")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(irFl, sym("dc-cvau")))
                          ? (
                            al_truthy(xaBeA64IrHasOpP(irFl, sym("dsb-ish")))
                              ? (
                                al_truthy(xaBeA64IrHasOpP(irFl, sym("ic-ivau")))
                                  ? (
                                    al_truthy(xaBeA64IrHasOpP(irFl, sym("isb")))
                                      ? (
                                        al_truthy(head(xaBeA64CheckIrOpts(irFl, null, 0n, null)))
                                          ? (
                                            al_truthy(xaBeA64IrHasOpP(irSy, sym("svc")))
                                              ? (
                                                al_truthy(head(xaBeA64CheckIrOpts(irSy, null, 0n, null)))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_call_clo"))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_tail_guard"))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_tail_guard_chk"))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_call_clo_vec"))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_clone_thread"))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_jit_invoke_tramp"))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_sb_longjmp"))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_b_xa_try"))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_try_catch"))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_unwind_return"))
                                                                                          ? (
                                                                                            (head(trElf) > 176n)
                                                                                              ? (
                                                                                                al_truthy(nth(3n, xaBeA64RtAbi("rt_b_i64_vec_ref")))
                                                                                                  ? (
                                                                                                    al_equal(nth(1n, xaBeA64RtAbi("rt_call_clo_vec")), 2n)
                                                                                                      ? (
                                                                                                        al_equal(nth(1n, xaBeA64RtAbi("rt_clone_thread")), 4n)
                                                                                                          ? (
                                                                                                            al_equal(nth(1n, xaBeA64RtAbi("rt_jit_invoke_tramp")), 7n)
                                                                                                              ? (
                                                                                                                al_equal(nth(1n, xaBeA64RtAbi("rt_sb_longjmp")), 1n)
                                                                                                                  ? (
                                                                                                                    (!(xaAirRtFindFn(shkFns, "rt_b_cons") === null))
                                                                                                                      ? (
                                                                                                                        (!(xaAirRtFindFn(shkFns, "rt_gc_run") === null))
                                                                                                                          ? (
                                                                                                                            (xaAirRtFindFn(shkFns, "rt_b_reverse") === null)
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movz"), 17n, 65520n, 0n]))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movk"), 17n, 253n, 1n]))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("str-x"), 17n, 16n, 4040n]))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("mov-rr"), 17n, 31n]))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("cmp-r"), 16n, 17n]))
                                                                                                                                                  ? (
                                                                                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("cmp-r"), 16n, 31n]))))
                                                                                                                                                      ? (
                                                                                                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_ccv_nomv"))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_ccv_stk_ok"))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_cli_chk_raw"))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaBeA64IrHasLblDefP(xaBeA64RtDataFor(null), "rt_opt_sbworker"))
                                                                                                                                                                      ? xaBeA64IrHasExactOpP(
                                                                                                                                                                        tail(xaBeA64InitProgramIr(cmod0, "helper", fmap)),
                                                                                                                                                                        [sym("bcond"), "ne", ".La_skip_top"]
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
  const limOk = (
    al_truthy(xaBeA64MvOffOkP(11n))
      ? (
        (!al_truthy(xaBeA64MvOffOkP(12n)))
          ? (
            al_truthy(xaBeA64FpRetCountOkP(8n))
              ? (
                (!al_truthy(xaBeA64FpRetCountOkP(9n)))
                  ? (
                    al_truthy(xaBeA64ExtraArgSlotOkP(1023n, sym("gpr")))
                      ? (
                        (!(al_truthy(xaBeA64ExtraArgSlotOkP(1024n, sym("gpr")))))
                          ? (
                            al_truthy(xaBeA64ExtraArgSlotOkP(1022n, sym("simd")))
                              ? al_bool((!(al_truthy(xaBeA64ExtraArgSlotOkP(1023n, sym("simd"))))))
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
  const erNojit = xaBeA64ExtraRoots(cmod0, null, null);
  const erJit = xaBeA64ExtraRoots(cmod0, null, true);
  const stubsNj = xaBeA64UnusedJitCliStubs(shkRt);
  const gateOk = (
    (!(al_truthy(xaBeA64InListP("rt_sandbox_worker_main", erNojit))))
      ? (
        (!(al_truthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erNojit))))
          ? (
            (!(al_truthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erNojit))))
              ? (
                al_truthy(xaBeA64InListP("rt_cli_file_arg", erNojit))
                  ? (
                    al_truthy(xaBeA64InListP("rt_cli_aln_file_arg", erNojit))
                      ? (
                        al_truthy(xaBeA64InListP("rt_cli_emit_result", erNojit))
                          ? (
                            al_truthy(xaBeA64InListP("rt_b_format_sexp", erNojit))
                              ? (
                                al_truthy(xaBeA64InListP("rt_b_parse_lisp", erNojit))
                                  ? (
                                    al_truthy(xaBeA64InListP("rt_cli_args_list", erNojit))
                                      ? (
                                        al_truthy(xaBeA64InListP("rt_sandbox_worker_main", erJit))
                                          ? (
                                            al_truthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erJit))
                                              ? (
                                                al_truthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erJit))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasLblDefP(stubsNj, "rt_sandbox_worker_main"))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_exec"))
                                                          ? xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_cleanup")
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
  const rxVm = mapPut(mapPut(mapPut(new Map(), "v", 2n), "i", 1n), "b", 0n);
  const rxLm = mapPut(mapPut(mapPut(new Map(), 2n, "x2"), 1n, "x1"), 0n, "x0");
  const rxL64 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("gpr"), 2n),
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 8n],
          [sym("imm-i"), 0n]
        ],
        "i64",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxL32 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("gpr"), 2n),
        [
          [sym("imm-type"), "i32"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 4n],
          [sym("imm-i"), 0n]
        ],
        "i32",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxL1 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("gpr"), 2n),
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 0n]
        ],
        "i64",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxLf64 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("fpr"), 0n),
        [
          [sym("imm-type"), "f64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 8n],
          [sym("imm-i"), 0n]
        ],
        "f64",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxS64 = reverse(
    nth(
      0n,
      xaBeA64EmitStorex(
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 8n],
          [sym("imm-i"), 0n],
          [sym("var"), "v"]
        ],
        new Map(),
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxS32 = reverse(
    nth(
      0n,
      xaBeA64EmitStorex(
        [
          [sym("imm-type"), "i32"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 4n],
          [sym("imm-i"), 0n],
          [sym("var"), "v"]
        ],
        new Map(),
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxD16 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("gpr"), 2n),
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 8n],
          [sym("imm-i"), 16n]
        ],
        "i64",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const rxSc3 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(
        cons(sym("gpr"), 2n),
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 3n],
          [sym("imm-i"), 0n]
        ],
        "i64",
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const shiftB = [sym("var"), "b"];
  const shiftD = cons(sym("gpr"), 2n);
  const shift5 = [sym("imm-i"), 5n];
  const shiftSt = [null, null, cmod0];
  const shiftOk = (
    al_equal(head(xaBeA64EmitShift("shl", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("ubfm"), 2n, 0n, 59n, 58n]]) &&
    (
      al_equal(head(xaBeA64EmitShift("shr", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("ubfm"), 2n, 0n, 5n, 63n]]) &&
      (
        al_equal(head(xaBeA64EmitShift("sar", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("sbfm"), 2n, 0n, 5n, 63n]]) &&
        (
          al_equal(head(xaBeA64EmitShift("sar", "i8", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [
            [sym("sbfm"), 2n, 2n, 0n, 7n],
            [sym("sbfm"), 2n, 2n, 5n, 63n],
            [sym("sbfm"), 2n, 2n, 0n, 7n],
            [sym("mov-rr"), 2n, 0n]
          ]) &&
          al_equal(head(xaBeA64EmitShift(
            "shl",
            "i64",
            shiftD,
            shiftB,
            [sym("imm-i"), 64n],
            rxLm,
            rxVm,
            mfr,
            new Map(),
            shiftSt
          )), [[sym("mov-rr"), 2n, 0n]])
        )
      )
    )
  );
  return [
    shkU,
    m4bOk,
    limOk,
    erNojit,
    gateOk,
    rxVm,
    rxLm,
    rxL64,
    rxL32,
    rxL1,
    rxLf64,
    rxS64,
    rxS32,
    rxD16,
    rxSc3,
    shiftOk
  ];
}

/**
 * Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
 * Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
 */
// local
function xaBeA64SelftestR3ChecksCombinedRt(shkU: unknown, rxL64: unknown, rxL32: unknown, rxL1: unknown, rxLf64: unknown, rxS64: unknown, rxS32: unknown, rxD16: unknown, rxSc3: unknown): unknown {
  const rxOk = (
    al_equal(xaBeA64InstWord([sym("ldr-rx"), 0n, 1n, 2n, 1n], 0n, new Map()), 4167202848n)
      ? (
        al_equal(xaBeA64InstWord([sym("ldrsw-rx"), 0n, 1n, 2n, 1n], 0n, new Map()), 3097655328n)
          ? (
            al_equal(xaBeA64InstWord([sym("str-rx"), 0n, 1n, 2n, 0n], 0n, new Map()), 4163004448n)
              ? (
                al_truthy(xaBeA64IrHasExactOpP(rxL64, [sym("ldr-rx"), 2n, 0n, 1n, 1n]))
                  ? (
                    (xaListLen(rxL64) === 1n)
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(rxL32, [sym("ldrsw-rx"), 2n, 0n, 1n, 1n]))
                          ? (
                            (xaBeA64IrCountOpLoop(rxL32, sym("sbfm"), 0n) === 0n)
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(rxL1, [sym("ldr-rx"), 2n, 0n, 1n, 0n]))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(rxLf64, [sym("ldr-rd"), 0n, 0n, 1n, 1n]))
                                      ? (
                                        al_truthy(xaBeA64IrHasExactOpP(rxS64, [sym("str-rx"), 2n, 0n, 1n, 1n]))
                                          ? (
                                            (xaListLen(rxS64) === 1n)
                                              ? (
                                                al_truthy(xaBeA64IrHasExactOpP(rxS32, [sym("str-rw"), 2n, 0n, 1n, 1n]))
                                                  ? (
                                                    (xaListLen(rxS32) === 1n)
                                                      ? (
                                                        al_truthy(xaBeA64IrHasExactOpP(rxD16, [sym("add-i"), 16n, 0n, 16n]))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasExactOpP(rxD16, [sym("ldr-rx"), 2n, 16n, 1n, 1n]))
                                                              ? (
                                                                (!(al_truthy(xaBeA64IrHasOpP(rxSc3, sym("ldr-rx")))))
                                                                  ? (
                                                                    al_truthy(head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxL64, [[sym("ret")]])), null, 0n, true)))
                                                                      ? (
                                                                        al_truthy(head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxL32, [[sym("ret")]])), null, 0n, true)))
                                                                          ? head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxS64, [[sym("ret")]])), null, 0n, true))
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
  const cbzLbls = mapPut(new Map(), "t", cons(4194488n, true));
  const wCbz = xaBeA64InstWord([sym("cbz"), 0n, "t"], 4194480n, cbzLbls);
  const wCbnz = xaBeA64InstWord([sym("cbnz"), 1n, "t"], 4194480n, cbzLbls);
  const wCbzFar = xaBeA64CbzFarWords(null, 0n, "t", 4194480n, cbzLbls);
  const badCbz = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("cbz"), 31n, "f"], [sym("ret")]], null, 0n, true);
  const widenCbz = xaBeA64LayoutCodeFixpoint(
    [
      [sym("lbl"), "s"],
      [sym("cbz"), 0n, "far"],
      [sym("zeros"), 1048580n],
      [sym("lbl"), "far"],
      [sym("ret")]
    ],
    0n,
    0n
  );
  const rtFullPr = xaAirRtFullModAndLblMap("aarch64");
  const rtShkPr = xaAirRtShakenModAndLblMapOpts("aarch64", shkU, null, null);
  const r3Src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))";
  const r3Pr = xaAirParseStr(r3Src);
  const r3Mod = (
    al_truthy(head(r3Pr))
      ? tail(r3Pr)
      : (() => { throw new Error(("r3 parse: " + tail(r3Pr))); })()
  );
  return [rxOk, cbzLbls, wCbz, wCbnz, wCbzFar, badCbz, widenCbz, rtFullPr, rtShkPr, r3Mod];
}

/**
 * Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
 * Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
 */
// local
function xaBeA64SelftestR4PerfCodegenChecks(lmod: unknown, cmod0: unknown, fmap: unknown, irs: unknown, irArith: unknown, irReg: unknown, mfn: unknown, trIr: unknown, cbzLbls: unknown, wCbz: unknown, wCbnz: unknown, wCbzFar: unknown, badCbz: unknown, widenCbz: unknown, rtFullPr: unknown, rtShkPr: unknown, r3Mod: unknown): unknown {
  const r3Fmap = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3n]), "tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2n]), "leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2n]), "leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2n]), "leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3n]);
  const r3Cr = xaBeA64CompileModOpts(r3Mod, r3Fmap, cmod0, null, true);
  const _r3Chk = (al_truthy(xaAirErrP(r3Cr)) ? (() => { throw new Error(tail(r3Cr)); })() : null);
  const r3Irs = nth(0n, tail(r3Cr));
  const irLeafOk = nth(0n, r3Irs);
  const irLeafFr = nth(1n, r3Irs);
  const irLeafMulh = nth(2n, r3Irs);
  const irTbz = nth(3n, r3Irs);
  const irMem = nth(4n, r3Irs);
  const lfFn = nth(1n, xaAirModFuncs(r3Mod));
  const lf2p = xaBeA64CompileFnOpts(lfFn, r3Fmap, new Map(), cmod0, null, true);
  const lfId2p = xaCmodXcmid(nth(1n, tail(lf2p)));
  const irHelper = nth(0n, irs);
  const skipForms = [
    [sym("lbl"), "s"],
    [sym("bcond"), "eq", "e"],
    [sym("zeros"), 4096n],
    [sym("lbl"), "e"],
    [sym("ret")]
  ];
  const skipLay = xaBeA64LayoutCodeFixpoint(skipForms, 0n, 0n);
  const wTbz = xaBeA64InstWord([sym("tbz"), 0n, 3n, "t"], 4194480n, cbzLbls);
  const wTbnz = xaBeA64InstWord([sym("tbnz"), 1n, 35n, "t"], 4194480n, cbzLbls);
  const wTbzFar = xaBeA64TbzFarWords(null, 0n, 3n, "t", 4194480n, cbzLbls);
  const badTbz = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("tbz"), 0n, 64n, "f"], [sym("ret")]], null, 0n, true);
  const badNumlbl = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("b"), 999999n], [sym("ret")]], null, 0n, true);
  const widenTbz = xaBeA64LayoutCodeFixpoint(
    [
      [sym("lbl"), "s"],
      [sym("tbz"), 0n, 3n, "far"],
      [sym("zeros"), 32772n],
      [sym("lbl"), "far"],
      [sym("ret")]
    ],
    0n,
    0n
  );
  const lblNewR = xaBeA64NewLbl(".Ltst_", [null, null, cmod0]);
  const blkLblR = xaBeA64AllocBlkLbls(0n, 2n, new Map(), cmod0);
  const xaoTbzLoc = xaBeA64EncTextXao([[sym("lbl"), "fn_t"], [sym("lbl"), 12345n], [sym("tbz"), 0n, 3n, 12345n], [sym("ret")]]);
  const xaoTbzExt = xaBeA64EncTextXao([[sym("lbl"), "fn_e"], [sym("tbnz"), 1n, 33n, "ext_tgt"], [sym("ret")]]);
  const mhVm = mapPut(mapPut(mapPut(new Map(), "b", 2n), "a", 1n), "d", 0n);
  const mhLm = mapPut(mapPut(mapPut(new Map(), 2n, [sym("raw-slot"), 2n]), 1n, [sym("raw-slot"), 1n]), 0n, [sym("raw-slot"), 0n]);
  const mhFr = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    null,
    null,
    mapPut(mapPut(mapPut(new Map(), 2n, -32n), 1n, -24n), 0n, -16n),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    null,
    new Map()
  ];
  const mhCtx = [fmap, new Map(), mhLm, mhVm, mhFr, null, new Map(), new Map(), new Map(), null];
  const mhIns = xaAirMkInst([["d", "i64"]], "l.umulh", [[sym("var"), "a"], [sym("var"), "b"]], null, null, null);
  const mhIr = reverse(nth(0n, xaBeA64LowerInst(mhIns, 0n, mfn, mhCtx, [null, null, cmod0])));
  const mirNoHnd = xaBeA64BuildMir(nth(0n, xaAirModFuncs(r3Mod)), xaAirRaTargetA64());
  const mirWHnd = xaBeA64BuildMir(nth(4n, xaAirModFuncs(lmod)), xaAirRaTargetA64());
  const r4Ok = (
    al_eq(nth(2n, skipLay), skipForms)
      ? (
        numberp(head(lblNewR))
          ? (
            numberp((head(blkLblR).get(0n) ?? null))
              ? (
                numberp((head(blkLblR).get(1n) ?? null))
                  ? (
                    al_equal(nth(2n, xaoTbzLoc), [cons("fn_t", 0n)])
                      ? (
                        (nth(3n, xaoTbzLoc) === null)
                          ? (
                            al_equal(nth(3n, xaoTbzExt), [["TEXT_REL_A64_JUMP26", 4n, "ext_tgt"]])
                              ? (
                                (head(badTbz) === null)
                                  ? (
                                    (head(badNumlbl) === null)
                                      ? (
                                        (wTbz === 907542592n)
                                          ? (
                                            (wTbnz === 3071803457n)
                                              ? (
                                                (head(wTbzFar) === 924319808n)
                                                  ? (
                                                    (tail(wTbzFar) === 335544321n)
                                                      ? (
                                                        al_truthy(xaBeA64IrHasOpP(nth(2n, widenTbz), sym("tbz-far")))
                                                          ? (
                                                            (!(al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("stp-pre")))))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("smulh")))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("umulh")))
                                                                      ? (
                                                                        (!(al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("stur-x")))))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("ldur-x"), 16n, 29n, -24n]))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("ldur-x"), 17n, 29n, -32n]))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("umulh"), 16n, 16n, 17n]))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("stur-x"), 16n, 29n, -16n]))
                                                                                          ? (
                                                                                            (xaListLen(mhIr) === 4n)
                                                                                              ? (
                                                                                                (!(al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("stur-x"), 11n, 29n, -48n]))))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(irLeafOk, [sym("str-x"), 31n, 28n, 224n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasExactOpP(irHelper, [sym("str-x"), 16n, 28n, 224n]))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64IrHasOpP(irHelper, sym("stp-off")))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64IrHasOpP(irHelper, sym("ldp-off")))
                                                                                                                  ? (
                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(irTbz, sym("and-bm")))))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaBeA64IrHasOpP(irTbz, sym("tbnz")))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64IrHasOpP(irTbz, sym("tbz")))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movz"), 21n, 64n, 1n]))
                                                                                                                                  ? (al_bool((!(nth(0n, mirNoHnd) === null))) && al_bool((!(nth(0n, mirWHnd) === null))))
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
  const r3Ok = (
    (wCbz === 3019898944n)
      ? (
        (wCbnz === 3036676161n)
          ? (
            (head(wCbzFar) === 3036676160n)
              ? (
                (tail(wCbzFar) === 335544321n)
                  ? (
                    (head(badCbz) === null)
                      ? (
                        al_truthy(xaBeA64IrHasOpP(nth(2n, widenCbz), sym("cbz-far")))
                          ? (
                            tail(rtFullPr).has("rt_call_clo_vec")
                              ? (
                                (!(xaAirRtFindFn(xaAirModFuncs(head(rtShkPr)), "rt_b_cons") === null))
                                  ? (
                                    tail(rtShkPr).has("rt_gc_entry")
                                      ? (
                                        (!(al_truthy(xaBeA64IrHasOpP(irReg, sym("stp-pre")))))
                                          ? (
                                            (!(al_truthy(xaBeA64IrHasOpP(irLeafOk, sym("stp-pre")))))
                                              ? (
                                                al_truthy(xaBeA64IrHasOpP(irLeafFr, sym("stp-pre")))
                                                  ? (
                                                    (lfId2p === (xaCmodXcmid(cmod0) + 3n))
                                                      ? (
                                                        al_truthy(al_or(xaBeA64IrHasOpP(irLeafOk, sym("cbz")), () => xaBeA64IrHasOpP(irLeafOk, sym("cbnz"))))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasOpP(irArith, sym("csel")))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasOpP(irLeafOk, sym("csel")))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(irLeafOk, [sym("csel"), 0n, 16n, 31n, "ne"]))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasOpP(irMem, sym("ldr-x")))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasOpP(irMem, sym("str-x")))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasOpP(irMem, sym("cbz")))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasOpP(irMem, sym("subs-i")))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasOpP(irMem, sym("ldr-b")))
                                                                                          ? (
                                                                                            al_truthy(xaBeA64IrHasOpP(irMem, sym("str-b")))
                                                                                              ? (
                                                                                                al_truthy(xaBeA64RtNogcP("rt_b_lt"))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64RtNogcP("rt_b_gt"))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64RtNogcP("rt_b_le"))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64RtNogcP("rt_b_ge"))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64RtNogcP("rt_b_num_eq"))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaBeA64RtNogcP("rt_b_nth"))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaBeA64RtNogcP("rt_f64_both"))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64RtNogcP("rt_big_cmp_abs"))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64RtNogcP("rt_el_core"))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaBeA64RtNogcP("rt_ryu_ent_mv"))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaBeA64RtNogcP("rt_ffi_read_i64_fx"))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaBeA64RtNogcP("rt_ffi_read_leb128_to"))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaBeA64RtNogcP("rt_b_f64_vec_dot_u"))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaBeA64RtNogcP("rt_b_f64_vec_sum_u"))
                                                                                                                                                      ? (
                                                                                                                                                        al_bool((!al_truthy(xaBeA64RtNogcP("rt_fbip_f64_vec_axpy_u")))) &&
                                                                                                                                                        (
                                                                                                                                                          al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_int")))) &&
                                                                                                                                                          (
                                                                                                                                                            al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_f64_to_int")))) &&
                                                                                                                                                            (
                                                                                                                                                              al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_string_to_number")))) &&
                                                                                                                                                              (
                                                                                                                                                                al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_string_ref")))) &&
                                                                                                                                                                al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_elt"))))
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
  const sbTrIr = xaBeA64TrampSbIr();
  return [irLeafOk, irLeafFr, irMem, lfId2p, r4Ok, r3Ok, sbTrIr];
}

/** Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks. */
// local
function xaBeA64SelftestR5Irs(cmod0: unknown, mfr: unknown, rxVm: unknown, rxLm: unknown): unknown {
  const peepIn = [
    [sym("lbl"), "fn"],
    [sym("mov-rr"), 0n, 0n],
    [sym("add-i"), 1n, 1n, 0n],
    [sym("sub-i"), 2n, 2n, 0n],
    [sym("b"), 10n],
    [sym("lbl"), 10n],
    [sym("stur-x"), 2n, 29n, -16n],
    [sym("ldur-x"), 3n, 29n, -16n],
    [sym("mov-rr"), 3n, 2n],
    [sym("mov-rr"), 2n, 3n],
    [sym("stur-x"), 4n, 29n, -24n],
    [sym("ldur-x"), 4n, 29n, -24n],
    [sym("stur-x"), 31n, 29n, -16n],
    [sym("ldur-x"), 0n, 29n, -16n],
    [sym("ret")]
  ];
  const peepOut = xaBeA64Peephole(peepIn);
  const sd16Ir = reverse(
    nth(
      0n,
      xaBeA64EmitStorex(
        [
          [sym("imm-type"), "i64"],
          [sym("var"), "b"],
          [sym("var"), "i"],
          [sym("imm-i"), 8n],
          [sym("imm-i"), 16n],
          [sym("var"), "v"]
        ],
        new Map(),
        rxLm,
        rxVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const ovfAddR = xaBeA64EmitAluOvfCore(
    sym("add-ovf"),
    cons(sym("gpr"), 0n),
    null,
    null,
    [sym("var"), "b"],
    [sym("imm-i"), 42n],
    rxLm,
    rxVm,
    mfr,
    new Map(),
    [null, null, cmod0]
  );
  const addcNegR = xaBeA64EmitAluOvfCore(
    sym("add-c"),
    cons(sym("gpr"), 0n),
    null,
    null,
    [sym("var"), "b"],
    [sym("imm-i"), -1n],
    rxLm,
    rxVm,
    mfr,
    new Map(),
    [null, null, cmod0]
  );
  const fmaVm = mapPut(mapPut(mapPut(mapPut(new Map(), "c", 3n), "b", 2n), "a", 1n), "d", 0n);
  const fmaLm = mapPut(mapPut(mapPut(mapPut(new Map(), 3n, [sym("raw-slot"), 0n]), 2n, "d2"), 1n, "d1"), 0n, "d0");
  const fmaIr = reverse(
    nth(
      0n,
      xaBeA64EmitFma(
        cons(sym("gpr"), -1n),
        "f64",
        [sym("var"), "a"],
        [sym("var"), "b"],
        [sym("var"), "c"],
        fmaLm,
        fmaVm,
        mfr,
        new Map(),
        [null, null, cmod0]
      )
    )
  );
  const r5Src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))";
  const r5Pr = xaAirParseStr(r5Src);
  const r5Mod = (
    al_truthy(head(r5Pr))
      ? tail(r5Pr)
      : (() => { throw new Error(("r5 parse: " + tail(r5Pr))); })()
  );
  const r5Fmap = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1n]), "r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1n]), "r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2n]), "r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2n]), "r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1n]);
  const r5Cr = xaBeA64CompileModOpts(r5Mod, r5Fmap, cmod0, null, true);
  const _r5Chk = (al_truthy(xaAirErrP(r5Cr)) ? (() => { throw new Error(tail(r5Cr)); })() : null);
  const r5Irs = nth(0n, tail(r5Cr));
  return [peepOut, sd16Ir, ovfAddR, addcNegR, fmaIr, r5Mod, r5Irs];
}

/**
 * Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
 * Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
 */
// local
function xaBeA64SelftestR5Ok(cmod0: unknown, erNojit: unknown, sbTrIr: unknown, irClo: unknown, abiF64str: unknown, bm0: unknown, immBm0: unknown, peepOut: unknown, sd16Ir: unknown, ovfAddR: unknown, addcNegR: unknown, fmaIr: unknown, r5Mod: unknown, r5Irs: unknown, irR5Tst: unknown): unknown {
  const irR5Mcp = nth(1n, r5Irs);
  const irR5McpBig = nth(2n, r5Irs);
  const irR5F64 = nth(3n, r5Irs);
  const irR5Trap = nth(4n, r5Irs);
  const shkF64 = xaBeA64ShakeRtFns(r5Mod, xaAirRtFullMod("aarch64"), null);
  const r1Src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))";
  const r1Pr = xaAirParseStr(r1Src);
  const r1Mod = (
    al_truthy(head(r1Pr))
      ? tail(r1Pr)
      : (() => { throw new Error(("r1 parse: " + tail(r1Pr))); })()
  );
  const r1Fmap = mapPut(mapPut(mapPut(mapPut(new Map(), "r1_udiv32", ["xfn_r1_udiv32", "xclo_r1_udiv32", 2n]), "r1_urem16", ["xfn_r1_urem16", "xclo_r1_urem16", 2n]), "r1_udiv8", ["xfn_r1_udiv8", "xclo_r1_udiv8", 2n]), "r1_cret", ["xfn_r1_cret", "xclo_r1_cret", 2n]);
  const r1Cr = xaBeA64CompileModOpts(r1Mod, r1Fmap, cmod0, null, true);
  const _r1Chk = (al_truthy(xaAirErrP(r1Cr)) ? (() => { throw new Error(tail(r1Cr)); })() : null);
  const r1Irs = nth(0n, tail(r1Cr));
  const irR1Cr = nth(0n, r1Irs);
  const irR1U8 = nth(1n, r1Irs);
  const irR1R16 = nth(2n, r1Irs);
  const irR1U32 = nth(3n, r1Irs);
  const r1AuwIdx = xaBeA64IrIndexExact(irR1Cr, [sym("bl"), "rt_arena_unwind_to"], 0n);
  const r1MvcIdx = xaBeA64IrIndexExact(irR1Cr, [sym("str-x"), 16n, 28n, 216n], 0n);
  const r1MvmIdx = xaBeA64IrIndexExact(irR1Cr, [sym("str-x"), 16n, 28n, 224n], 0n);
  const wbOnlyPr = xaAirParseStr("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
  const wbOnlyMod = (
    al_truthy(head(wbOnlyPr))
      ? tail(wbOnlyPr)
      : (() => { throw new Error(("wb parse: " + tail(wbOnlyPr))); })()
  );
  const wbOnlyRefs = xaBeA64ShakeScanModFns(xaAirModFuncs(wbOnlyMod), null);
  const r1Ok = (
    (r1AuwIdx >= 0n)
      ? (
        (r1AuwIdx < r1MvcIdx)
          ? (
            (r1AuwIdx < r1MvmIdx)
              ? (
                al_truthy(xaBeA64InListP("rt_rem_slot", wbOnlyRefs))
                  ? (
                    al_bool((xaBeA64IrIndexOp(irR1U8, sym("udiv"), 0n) >= 0n)) &&
                    (
                      al_bool((xaBeA64IrIndexOp(irR1U8, sym("udiv"), 0n) < xaBeA64IrIndexOp(irR1U8, sym("sbfm"), 0n))) &&
                      (
                        al_bool((xaBeA64IrIndexOp(irR1R16, sym("msub"), 0n) >= 0n)) &&
                        (
                          al_bool((xaBeA64IrIndexOp(irR1R16, sym("msub"), 0n) < xaBeA64IrIndexOp(irR1R16, sym("sbfm"), 0n))) &&
                          (
                            al_bool((xaBeA64IrIndexOp(irR1U32, sym("udiv"), 0n) >= 0n)) &&
                            al_bool((xaBeA64IrIndexOp(irR1U32, sym("udiv"), 0n) < xaBeA64IrIndexOp(irR1U32, sym("sbfm"), 0n)))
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
  const btblA64 = xaBeA64X86dataToA64Loop([[0n, "xa_exports_table"], [46n, 0n], [46n, 1112817986n], [46n, 0n]], null);
  const pkSst = xaBeA64StreamAddFnIr(
    [
      [sym("lbl"), "_start"],
      [sym("lbl"), 1n],
      [sym("adr-lbl"), 0n, "msg"],
      [sym("cbz"), 0n, 1n],
      [sym("bcond"), "eq", "ext_miss"],
      [sym("movz"), 8n, 93n, 0n],
      [sym("svc"), 0n]
    ],
    0n,
    xaBeA64StreamNew(0n, null)
  );
  const pkCh0 = xaBeA64StreamFinishChunk(pkSst);
  const pkCh1 = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr([[sym("lbl"), "ext_miss"], [sym("ret")]], 0n, xaBeA64StreamNew(0n, null)));
  const pkElf = xaBeA64ParMergePacked(
    [pkCh0, pkCh1],
    [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6n]],
    0n
  );
  const r5Ok = (
    al_truthy(xaBeA64PackedFarUnconditionalSelftest())
      ? (
        al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("ldur-x"), 0n, 29n, -240n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("bl"), "rt_arena_unwind_to_depth"]))
              ? (
                (!(al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("bl"), "rt_arena_unwind_to"]))))
                  ? (
                    al_truthy(xaBeA64InListP("rt_arena_unwind_to_depth", erNojit))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(irClo, [sym("blr"), 16n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(irClo, [sym("bl"), "rt_call_clo"]))
                              ? (
                                al_equal(nth(1n, abiF64str), 1n)
                                  ? (
                                    (nth(2n, abiF64str) === null)
                                      ? (
                                        al_equal(nth(3n, abiF64str), true)
                                          ? (
                                            (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_f64_to_str_raw") === null))
                                              ? (
                                                (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_ryu_format") === null))
                                                  ? (
                                                    al_equal(xaBeA64InstWord([sym("madd"), 0n, 1n, 2n, 3n], 0n, new Map()), 2600602656n)
                                                      ? (
                                                        (!(bm0 === null))
                                                          ? (
                                                            (nth(0n, bm0) === 0n)
                                                              ? (
                                                                (xaListLen(immBm0) === 1n)
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasOpP(immBm0, sym("orr-bm0")))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 3n, 2n]))
                                                                          ? (
                                                                            (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 0n, 0n]))))
                                                                              ? (
                                                                                (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 2n, 3n]))))
                                                                                  ? (
                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("add-i"), 1n, 1n, 0n]))))
                                                                                      ? (
                                                                                        (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("b"), 10n]))))
                                                                                          ? (
                                                                                            (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("ldur-x"), 4n, 29n, -24n]))))
                                                                                              ? (
                                                                                                al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("stur-x"), 31n, 29n, -16n]))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasExactOpP(sd16Ir, [sym("add-i"), 16n, 0n, 16n]))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64IrHasExactOpP(sd16Ir, [sym("str-rx"), 2n, 16n, 1n, 1n]))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64IrHasOpP(reverse(nth(0n, tail(ovfAddR))), sym("adds-i")))
                                                                                                                  ? (
                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(reverse(nth(0n, tail(addcNegR))), sym("subs-i")))))
                                                                                                                      ? (
                                                                                                                        (!(al_truthy(xaBeA64IrHasOpP(fmaIr, sym("stur-d")))))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(fmaIr, [sym("fmadd-d"), 30n, 1n, 2n, 30n]))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasOpP(irR5Tst, sym("tst-bm")))
                                                                                                                                  ? (
                                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(irR5Tst, sym("and-bm")))))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("ldp-off")))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("stp-off")))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("ldr-x")))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("str-x")))
                                                                                                                                                      ? (
                                                                                                                                                        (!(al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("cmp-i")))))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaBeA64IrHasOpP(irR5McpBig, sym("cmp-i")))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(irR5F64, [sym("bl"), "rt_f64_to_str_raw"]))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("stp-pre"), 29n, 30n, 31n, -2n]))
                                                                                                                                                                      ? (
                                                                                                                                                                        al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("mov-rr"), 29n, 31n]))
                                                                                                                                                                          ? (
                                                                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("bl"), "rt_err_i64_val"]))
                                                                                                                                                                              ? (
                                                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("brk"), 0n]))
                                                                                                                                                                                  ? (
                                                                                                                                                                                    (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_print_backtrace") === null))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_any") === null))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_tbl") === null))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_equal(nth(2n, btblA64), [sym("u64"), 1112817986n])
                                                                                                                                                                                                  ? ((head(pkElf) > 176n) ? ((head(pkElf) < 65536n) ? r1Ok : null) : null)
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
  return r5Ok;
}

/**
 * Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
 * Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
 */
// local
function xaBeA64SelftestAdversarialAuditRegressionsBjoin(cmod0: unknown, sbTrIr: unknown): unknown {
  const bjPr = xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
  const bjMod = (
    al_truthy(head(bjPr))
      ? tail(bjPr)
      : (() => { throw new Error(("a64 bj parse: " + tail(bjPr))); })()
  );
  const bjFmap = mapPut(new Map(), "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2n]);
  const bjCr = xaBeA64CompileModOpts(bjMod, bjFmap, cmod0, null, true);
  const bjIr = (al_truthy(xaAirErrP(bjCr)) ? null : nth(0n, nth(0n, tail(bjCr))));
  const flPeep = xaBeA64Peephole(
    [
      [sym("cmp-i"), 0n, 0n],
      [sym("bcond"), "eq", 10n],
      [sym("mov-rr"), 2n, 3n],
      [sym("csel"), 2n, 1n, 0n, "eq"],
      [sym("lbl"), 10n]
    ]
  );
  const bigfPr = xaAirParseStr("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))");
  const bigfMod = (
    al_truthy(head(bigfPr))
      ? tail(bigfPr)
      : (() => { throw new Error(("a64 bigf parse: " + tail(bigfPr))); })()
  );
  const bigfFmap = mapPut(new Map(), "bigf_alloca", ["xfn_bigf_alloca", "xclo_bigf_alloca", 1n]);
  const bigfCr = xaBeA64CompileModOpts(bigfMod, bigfFmap, cmod0, null, true);
  const bigfIr = (al_truthy(xaAirErrP(bigfCr)) ? null : nth(0n, nth(0n, tail(bigfCr))));
  const tryTrIr = xaBeA64TrampTryIr();
  const badSgFast = xaBeA64CheckIrFull(
    [
      [sym("lbl"), "f"],
      [sym("ldr-x"), 16n, 28n, 504n],
      [sym("cmp-sp"), 31n, 16n],
      [sym("bcond"), "ls", "rt_sb_stack_err"],
      [sym("ret")]
    ],
    null,
    0n,
    null,
    8208n
  );
  const badSgSmall = xaBeA64CheckIrFull(
    [
      [sym("lbl"), "f"],
      [sym("ldr-x"), 16n, 28n, 504n],
      [sym("cbz"), 16n, ".Lsg_0"],
      [sym("movz"), 17n, 4112n, 0n],
      [sym("adds-r"), 16n, 16n, 17n],
      [sym("bcond"), "cs", "rt_sb_stack_err"],
      [sym("cmp-sp"), 31n, 16n],
      [sym("bcond"), "ls", "rt_sb_stack_err"],
      [sym("lbl"), ".Lsg_0"],
      [sym("ret")]
    ],
    null,
    0n,
    null,
    8208n
  );
  const badSgSkip = xaBeA64CheckIrFull(
    [
      [sym("lbl"), "f"],
      [sym("ldr-x"), 16n, 28n, 504n],
      [sym("cbz"), 16n, ".Lwrong"],
      [sym("movz"), 17n, 8208n, 0n],
      [sym("adds-r"), 16n, 16n, 17n],
      [sym("bcond"), "cs", "rt_sb_stack_err"],
      [sym("cmp-sp"), 31n, 16n],
      [sym("bcond"), "ls", "rt_sb_stack_err"],
      [sym("lbl"), ".Lsg_0"],
      [sym("ret")]
    ],
    null,
    0n,
    null,
    8208n
  );
  const okSgBig = xaBeA64CheckIrFull(
    [
      [sym("lbl"), "f"],
      [sym("ldr-x"), 16n, 28n, 504n],
      [sym("cbz"), 16n, ".Lsg_0"],
      [sym("movz"), 17n, 8208n, 0n],
      [sym("adds-r"), 16n, 16n, 17n],
      [sym("bcond"), "cs", "rt_sb_stack_err"],
      [sym("cmp-sp"), 31n, 16n],
      [sym("bcond"), "ls", "rt_sb_stack_err"],
      [sym("lbl"), ".Lsg_0"],
      [sym("ret")]
    ],
    null,
    0n,
    null,
    8208n
  );
  const r15Ok = (
    al_truthy(xaBeA64PadReloadsRootsP(tryTrIr, "rt_try_catch"))
      ? (
        al_truthy(xaBeA64PadReloadsRootsP(sbTrIr, "rt_sb_catch_a64"))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("add-i12"), 10n, 28n, 16n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("add-i"), 10n, 10n, 1088n]))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("add-i12"), 11n, 28n, 17n]))
                      ? (
                        (!al_truthy(xaAirErrP(bigfCr)))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(bigfIr, [sym("adds-r"), 16n, 16n, 17n]))
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(bigfIr, [sym("bcond"), "cs", "rt_sb_stack_err"]))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(bigfIr, [sym("cmp-sp"), 31n, 16n]))
                                      ? (
                                        al_truthy(xaBeA64IrHasExactOpP(bigfIr, [sym("bcond"), "ls", "rt_sb_stack_err"]))
                                          ? (
                                            (head(badSgFast) === null)
                                              ? ((head(badSgSmall) === null) ? ((head(badSgSkip) === null) ? head(okSgBig) : null) : null)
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
  const advOk = (
    (!al_truthy(xaAirErrP(bjCr)))
      ? (
        al_truthy(xaBeA64IrHasOpP(bjIr, sym("cset")))
          ? (al_truthy(xaBeA64IrHasExactOpP(flPeep, [sym("cmp-i"), 0n, 0n])) ? r15Ok : null)
          : null
      )
      : null
  );
  return [r15Ok, advOk];
}

/** Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order. */
// local
function xaBeA64StRor64Cnts(ir: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), sym("ror-i64")))) {
    return xaBeA64StRor64Cnts(tail(ir), cons(nth(3n, head(ir)), acc));
  } else {
    return xaBeA64StRor64Cnts(tail(ir), acc);
  }
}

/**
 * The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
 * and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
 * objdump and clang for sample registers and counts.
 */
export function xaBeA64RotateSelftest(): unknown {
  const pr = xaAirParseStr(xaBeX64RotSelftestSrc());
  const full = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), null, true)
      : xaAirErr("rot parse")
  );
  const fast = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), true, true)
      : xaAirErr("rot parse")
  );
  const fi = (al_truthy(xaAirErrP(full)) ? null : nth(0n, tail(full)));
  const ai = (al_truthy(xaAirErrP(fast)) ? null : nth(0n, tail(fast)));
  if (((!al_truthy(xaAirErrP(full))) &&
    (!al_truthy(xaAirErrP(fast))) &&
    al_equal(xaBeA64StRor64Cnts(nth(0n, fi), null), [33n]) &&
    al_equal(xaBeA64StRor64Cnts(nth(1n, fi), null), [1n]) &&
    al_equal(xaBeA64StRor64Cnts(nth(2n, fi), null), [57n]) &&
    al_equal(xaBeA64StRor64Cnts(nth(0n, ai), null), [33n]) &&
    al_equal(xaBeA64StRor64Cnts(nth(2n, ai), null), [57n]) &&
    (xaBeA64StRor64Cnts(nth(3n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(4n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(5n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(6n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(7n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(8n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(9n, fi), null) === null) &&
    (xaBeA64StRor64Cnts(nth(8n, ai), null) === null) &&
    (xaBeA64StRor64Cnts(nth(9n, ai), null) === null) &&
    (xaBeA64InstWord([sym("ror-i64"), 0n, 1n, 33n], 0n, null) === 2478933024n) &&
    (xaBeA64InstWord([sym("ror-i64"), 28n, 28n, 1n], 0n, null) === 2480670620n) &&
    (xaBeA64InstWord([sym("ror-i64"), 5n, 30n, 63n], 0n, null) === 2480865221n) &&
    (xaBeA64InstWord([sym("ror-i64"), 17n, 16n, 32n], 0n, null) === 2479915537n))) {
    return true;
  } else {
    throw new Error("a64 selftest: 64-bit rotate idiom (ror/EXTR) regression");
  }
}

/** Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list. */
// local
function xaBeA64StNonfpMemCnt(ir: unknown, storeP: unknown, n: unknown): unknown {
  if ((ir === null)) {
    return n;
  } else {
    const ins = head(ir);
    const op = head(ins);
    const rn = ((pairp(tail(ins)) && pairp(tail(tail(ins)))) ? nth(2n, ins) : -1n);
    const hit = (
      al_truthy((
        al_truthy(storeP)
          ? (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")))
          : (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")))
      ))
        ? (al_bool((!(al_equal(rn, 29n)))) && al_bool((!(al_equal(rn, 28n)))))
        : null
    );
    return xaBeA64StNonfpMemCnt(tail(ir), storeP, (al_truthy(hit) ? al_wrap((n + 1n)) : n));
  }
}

/** Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences. */
export function xaBeA64MmioSelftest(): unknown {
  const pr = xaAirParseStr(xaBeX64MmioSelftestSrc());
  const full = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), null, true)
      : xaAirErr("mmio parse")
  );
  const fast = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), true, true)
      : xaAirErr("mmio parse")
  );
  const fi = (al_truthy(xaAirErrP(full)) ? null : nth(0n, tail(full)));
  const ai = (al_truthy(xaAirErrP(fast)) ? null : nth(0n, tail(fast)));
  const rw32 = ((fi === null) ? null : nth(0n, fi));
  const rw64 = ((fi === null) ? null : nth(1n, fi));
  const pair64 = ((fi === null) ? null : nth(2n, fi));
  const leg = ((fi === null) ? null : nth(3n, fi));
  const rw32F = ((ai === null) ? null : nth(0n, ai));
  const rw64F = ((ai === null) ? null : nth(1n, ai));
  if (((!al_truthy(xaAirErrP(full))) &&
    (!al_truthy(xaAirErrP(fast))) &&
    (al_truthy(xaBeA64IrHasOpP(rw32, sym("str-w"))) ||
      al_truthy(xaBeA64IrHasOpP(rw32, sym("stur-w")))) &&
    (al_truthy(xaBeA64IrHasOpP(rw32, sym("ldr-w"))) ||
      al_truthy(xaBeA64IrHasOpP(rw32, sym("ldur-w")))) &&
    al_truthy(xaBeA64IrHasOpP(rw32, sym("dmb-osh"))) &&
    al_truthy(xaBeA64IrHasOpP(rw32, sym("dmb-oshld"))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32, sym("dmb-ish"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32, sym("dmb-ishld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32, sym("dsb-sy"))))) &&
    al_truthy(xaBeA64IrHasOpP(rw32F, sym("dmb-osh"))) &&
    al_truthy(xaBeA64IrHasOpP(rw32F, sym("dmb-oshld"))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32F, sym("dmb-ish"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32F, sym("dmb-ishld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw32F, sym("dsb-sy"))))) &&
    al_truthy(xaBeA64IrHasOpP(rw64, sym("dsb-sy"))) &&
    al_truthy(xaBeA64IrHasOpP(rw64F, sym("dsb-sy"))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw64, sym("dmb-osh"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw64, sym("dmb-oshld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw64, sym("dmb-ish"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw64, sym("dmb-ishld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(rw64, sym("stp-off"))))) &&
    (xaBeA64StNonfpMemCnt(rw64, true, 0n) === 2n) &&
    (xaBeA64StNonfpMemCnt(rw64, null, 0n) === 2n) &&
    (!(al_truthy(xaBeA64IrHasOpP(pair64, sym("ldp-off"))))) &&
    (xaBeA64StNonfpMemCnt(pair64, null, 0n) === 2n) &&
    al_truthy(xaBeA64IrHasOpP(leg, sym("dmb-ish"))) &&
    (!(al_truthy(xaBeA64IrHasOpP(leg, sym("dmb-osh"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(leg, sym("dmb-oshld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(leg, sym("dmb-ishld"))))) &&
    (!(al_truthy(xaBeA64IrHasOpP(leg, sym("dsb-sy"))))) &&
    al_truthy(xaBeA64RcsKnownOpP(sym("dmb-oshld"))) &&
    al_truthy(xaBeA64RcsKnownOpP(sym("dmb-osh"))) &&
    (xaBeA64ChkOneInst([sym("dmb-oshld")], 0n, null) === null) &&
    (xaBeA64ChkOneInst([sym("dmb-osh")], 0n, null) === null) &&
    (xaBeA64ChkOneInst([sym("dsb-sy")], 0n, null) === null) &&
    (xaBeA64InstWord([sym("dmb-oshld")], 0n, null) === 3573756351n) &&
    (xaBeA64InstWord([sym("dmb-osh")], 0n, null) === 3573756863n) &&
    (xaBeA64InstWord([sym("dmb-ishld")], 0n, null) === 3573758399n) &&
    (xaBeA64InstWord([sym("dmb-ish")], 0n, null) === 3573758911n) &&
    (xaBeA64InstWord([sym("dsb-sy")], 0n, null) === 3573759903n))) {
    return true;
  } else {
    throw new Error("a64 selftest: MMIO volatile load/store and hardware I/O fence regression");
  }
}

/**
 * AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
 * `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
 */
export function xaBeA64W13aFnSrc(nm: unknown, call: unknown, blkAttr: unknown): unknown {
  return ("(func " + (nm + (" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) " + ("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) " + ("(block slow () (attrs " + (blkAttr + (") " + (call + (" (jump j r)) " + ("(block fast () (jump j y)) " + "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))"))))))))));
}

/** Parsed AIR-L function of xa-be-a64-w13a-fn-src. */
export function xaBeA64W13aFn(nm: unknown, call: unknown, blkAttr: unknown): unknown {
  return tail(xaAirParseFunc(head(xaStdParseLisp(xaBeA64W13aFnSrc(nm, call, blkAttr)))));
}

/** MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1. */
export function xaBeA64W13aOpFlags(blks: unknown, i: unknown, op: unknown): unknown {
  if ((i >= al_len(blks))) {
    return -1n;
  } else {
    const r = xaBeA64W13aOpFlagsInsts(al_vec_ref(al_vec_ref(blks, i), 4n), 0n, op);
    if ((r >= 0n)) {
      return r;
    } else {
      return xaBeA64W13aOpFlags(blks, al_wrap((i + 1n)), op);
    }
  }
}

/** MIR flags of the first instruction named `op` in minsts from `j`, or -1. */
export function xaBeA64W13aOpFlagsInsts(ms: unknown, j: unknown, op: unknown): unknown {
  if ((j >= al_len(ms))) {
    return -1n;
  } else if (al_equal(al_vec_ref(al_vec_ref(ms, j), 0n), op)) {
    return al_vec_ref(al_vec_ref(ms, j), 4n);
  } else {
    return xaBeA64W13aOpFlagsInsts(ms, al_wrap((j + 1n)), op);
  }
}

/** MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`. */
export function xaBeA64W13aCallFlags(f: unknown, op: unknown, nhrM: unknown): unknown {
  const mir = xaBeA64BuildMirWithScanNhr(f, xaAirRaTargetA64(), new Map(), nhrM);
  return xaBeA64W13aOpFlags(al_vec_ref(nth(0n, mir), 3n), 0n, op);
}

/** True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256). */
export function xaBeA64W13aCspIsP(f: unknown, op: unknown, nhrM: unknown, wantP: unknown): unknown {
  const fl = xaBeA64W13aCallFlags(f, op, nhrM);
  return (
    (fl >= 0n)
      ? (al_truthy(wantP) ? al_bool(((fl & 259n) === 259n)) : al_bool(((fl & 256n) === 0n)))
      : null
  );
}

/**
 * MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
 * call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
 * ordinary. Returns nil or the first failing label.
 */
export function xaBeA64W13aMirChecks(): unknown {
  const rt = xaBeA64W13aFn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
  const ng = xaBeA64W13aFn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold");
  const cl = xaBeA64W13aFn("f_cl", "(= (r val) (call.clo y x))", "cold");
  const us = xaBeA64W13aFn("f_us", "(= (r val) (call (sym g) x y))", "cold");
  const hd = xaBeA64W13aFn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler");
  const ht = xaBeA64W13aFn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header");
  if ((!(al_truthy(xaBeA64W13aCspIsP(rt, "call.rt", null, true))))) {
    return "cold call.rt is not a cold safepoint";
  } else if ((!(al_truthy(xaBeA64W13aCspIsP(us, "call", null, true))))) {
    return "cold call is not a cold safepoint";
  } else if ((!(al_truthy(xaBeA64W13aCspIsP(ng, "call.rt", null, null))))) {
    return "nogc call.rt became a cold safepoint";
  } else if ((!(al_truthy(xaBeA64W13aCspIsP(cl, "call.clo", null, null))))) {
    return "call.clo became a cold safepoint";
  } else if ((!(al_truthy(xaBeA64W13aCspIsP(us, "call", mapPut(new Map(), "g", true), null))))) {
    return "NHR-demoted call became a cold safepoint";
  } else if (al_truthy(xaBeA64ColdCspOkP(hd))) {
    return "handler function admitted cold safepoints";
  } else if ((!(al_truthy(xaBeA64W13aCspIsP(ht, "call.rt", null, null))))) {
    return "hot-block call became a cold safepoint";
  } else if ((!(al_truthy(xaAirRaTgtColdCallsP(xaAirRaTargetA64())) &&
    al_truthy(xaAirRaTgtColdCallsP(xaAirRaTargetX64())) &&
    (!al_truthy(xaAirRaTgtColdCallsP(xaAirRaTargetX64Nhr())))))) {
    return "loop-exit cold-call target predicate";
  } else {
    return null;
  }
}

/**
 * Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
 * compile error.
 */
export function xaBeA64W13aCompile(f: unknown, fastP: unknown): unknown {
  const r = xaBeA64CompileFnWithTgt(f, new Map(), new Map(), xaCmodNew(), fastP, true, xaAirRaTargetA64());
  if (al_truthy(xaAirErrP(r))) {
    return null;
  } else {
    return nth(0n, tail(r));
  }
}

/**
 * Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
 * reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
 * and the site. Returns nil or the first failing label.
 */
export function xaBeA64W13aEmitChecks(): unknown {
  const fRt = xaBeA64W13aFn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
  const ir = xaBeA64W13aCompile(fRt, null);
  const irFast = xaBeA64W13aCompile(fRt, true);
  const v = ((ir === null) ? [] : xaAirListToVec(ir));
  const ev = ((ir === null) ? "" : xaBeA64CspEvText(v));
  const pr = xaStdParseLisp(ev);
  if ((ir === null)) {
    return "f_rt fixture failed to compile";
  } else if ((irFast === null)) {
    return "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator";
  } else if ((stringFind(ev, "(site ", 0n) < 0n)) {
    return ("no site record in the evidence: " + ev);
  } else if ((stringFind(ev, "(call \"rt_add2\") 1)", 0n) < 0n)) {
    return ("rt_add2 call record missing: " + ev);
  } else if ((!(pairp(pr) && (xaListLen(head(pr)) >= 7n)))) {
    return ("evidence does not parse: " + ev);
  } else if ((stringFind(xaBeA64MirDumpEv(null, ir), " (ev 1 (csp-v1 ", 0n) < 0n)) {
    return "dump evidence element shape";
  } else if ((!(al_equal(xaBeA64MirDumpRoot(), "xa-air-a64-mir-dump-v2")))) {
    return "dump root is not -v2";
  } else if ((stringFind(
    xaBeA64MirDumpHead("a64-alien-s", null, null),
    "(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil",
    0n
  ) < 0n)) {
    return "Typed Alien-S dump head";
  } else if (al_truthy(xaBeA64CspModeOkP(xaCmodNew(), true, null))) {
    return "fast-RA / sandbox compile admitted cold safepoints";
  } else if (al_truthy(xaBeA64CspModeOkP(
    xaCmodNew(),
    null,
    xaSbPut("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0n], new Map())
  ))) {
    return "ACR compile admitted cold safepoints";
  } else if ((!(al_truthy(xaBeA64CspModeOkP(xaCmodNew(), null, null))))) {
    return "stock compile refused cold safepoints";
  } else {
    return null;
  }
}

/** Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap. */
export function xaBeA64W13aEvFixture(): unknown {
  return [
    [sym("lbl"), "f"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stp-off"), 16n, 16n, 29n, -4n],
    [sym("cbz"), 0n, 9n],
    [sym("stur-x"), 1n, 29n, -32n],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), "rt_add2"],
    [sym("mov-rr"), 2n, 0n],
    [sym("ldur-x"), 1n, 29n, -32n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -32n],
    [sym("mov-rr"), 0n, 1n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 9n],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ];
}

/** Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site. */
export function xaBeA64W13aEvChecks(): unknown {
  const v = xaAirListToVec(xaBeA64W13aEvFixture());
  const ev = xaBeA64CspEvText(v);
  const want = ("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))" + " (site 11 (plan (\"x1\" val -32))))");
  if (al_equal(ev, want)) {
    return null;
  } else {
    return ("fixture evidence " + ev + " != " + want);
  }
}

/**
 * W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
 * else an error naming the first failing check.
 */
export function xaBeA64W13aCspSelftest(): unknown {
  const e1 = xaBeA64W13aMirChecks();
  if ((!(e1 === null))) {
    throw new Error(("w13a csp selftest (MIR): " + e1));
  } else {
    const e2 = xaBeA64W13aEmitChecks();
    if ((!(e2 === null))) {
      throw new Error(("w13a csp selftest (emit): " + e2));
    } else {
      const e3 = xaBeA64W13aEvChecks();
      if ((!(e3 === null))) {
        throw new Error(("w13a csp selftest (evidence): " + e3));
      } else {
        return true;
      }
    }
  }
}

/** Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`. */
// local
function xaBeA64W256SelftestSrc(): unknown {
  return ("(air-module a64_w256\n" + "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" + "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" + "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" + "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n" + "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" + "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n" + "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" + "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n" + "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" + "    (block done ((ix i64))\n      (ret d))))\n");
}

/** Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip. */
// local
function xaBeA64W256BadExitSrc(): unknown {
  return ("(air-module a64_w256_bad\n" + "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" + "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" + "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n" + "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" + "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n" + "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n" + "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" + "    (block done ((ix i64))\n      (ret d))\n" + "    (block done2 ((iy i64))\n      (ret a))))\n");
}

/** Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture. */
// local
function xaBeA64W256LenofSrc(): unknown {
  return ("(air-module a64_w256_lf\n" + "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n" + "    (block p4 () (jump (h4 (i 0) d)))\n" + "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n" + "    (block vz () (v.zeroupper) (jump (done i4)))\n" + "    (block p2 () (jump (h2 (i 0) d)))\n" + "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n" + "    (block done ((ix i64)) (ret d)))\n" + "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" + "    (attrs (effects read write) loop-opt)\n" + "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" + "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" + "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n");
}

/** Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`. */
export function xaBeA64W256Selftest(): unknown {
  const fwd = xaBeA64PeepPairLdstEx(
    [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 1n, 0n], [sym("ldr-rq"), 1n, 20n, 2n, 0n]],
    null,
    null
  );
  const rev = xaBeA64PeepPairLdstEx(
    [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 2n, 0n], [sym("ldr-rq"), 1n, 20n, 1n, 0n]],
    null,
    null
  );
  const dupLd = xaBeA64PeepPairLdstEx(
    [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 1n, 0n], [sym("ldr-rq"), 0n, 20n, 2n, 0n]],
    null,
    null
  );
  const dupSt = xaBeA64PeepPairLdstEx(
    [[sym("add-i"), 2n, 1n, 16n], [sym("str-rq"), 0n, 19n, 1n, 0n], [sym("str-rq"), 0n, 19n, 2n, 0n]],
    null,
    null
  );
  const clob = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("add-i"), 1n, 1n, 8n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n]
    ],
    null,
    null
  );
  const clobLdp = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("ldp-post"), 5n, 6n, 1n, 16n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n]
    ],
    null,
    null
  );
  const clobStp = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("stp-pre"), 5n, 6n, 1n, -16n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n]
    ],
    null,
    null
  );
  const vol = xaBeA64PeepPairLdstEx(
    [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 1n, 0n], [sym("ldr-rq"), 1n, 20n, 2n, 0n]],
    null,
    true
  );
  const live16 = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("movz"), 16n, 42n, 0n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n],
      [sym("add-r"), 0n, 0n, 16n],
      [sym("ret")]
    ],
    null,
    null
  );
  const live16Br = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("movz"), 16n, 42n, 0n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n],
      [sym("b"), ".Luse16"],
      [sym("lbl"), ".Luse16"],
      [sym("add-r"), 0n, 0n, 16n],
      [sym("ret")]
    ],
    null,
    null
  );
  const dead16Ok = xaBeA64PeepPairLdstEx(
    [
      [sym("add-i"), 2n, 1n, 16n],
      [sym("movz"), 16n, 42n, 0n],
      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
      [sym("ldr-rq"), 1n, 20n, 2n, 0n],
      [sym("movz"), 16n, 99n, 0n],
      [sym("add-r"), 0n, 0n, 16n],
      [sym("ret")]
    ],
    null,
    null
  );
  const pr = xaAirParseStr(xaBeA64W256SelftestSrc());
  const fn0 = (al_truthy(head(pr)) ? head(xaAirModFuncs(tail(pr))) : null);
  const fn1 = ((fn0 === null) ? null : xaBeA64NeonW256Fn(fn0));
  const bpr = xaAirParseStr(xaBeA64W256BadExitSrc());
  const bfn0 = (al_truthy(head(bpr)) ? head(xaAirModFuncs(tail(bpr))) : null);
  const bfn1 = ((bfn0 === null) ? null : xaBeA64NeonW256Fn(bfn0));
  const bStrip = ((bfn1 === null) ? null : al_equal(xaAirBlkName(al_vec_ref(xaAirFnBlocks(bfn1), 1n)), "sel"));
  const bNoH4 = ((bfn1 === null) ? null : al_bool(((xaAirFnBlkidx(bfn1).get("h4") ?? null) === null)));
  const lpr = xaAirParseStr(xaBeA64W256LenofSrc());
  const lf0 = (al_truthy(head(lpr)) ? nth(0n, xaAirModFuncs(tail(lpr))) : null);
  const lf1 = ((lf0 === null) ? null : xaBeA64NeonW256Fn(lf0));
  const lp2 = (
    (lf1 === null)
      ? null
      : (() => {
        const pi = (xaAirFnBlkidx(lf1).get("p2") ?? null);
        if (numberp(pi)) {
          return al_vec_ref(xaAirFnBlocks(lf1), pi);
        } else {
          return null;
        }
      })()
  );
  const lfOk = (
    al_bool((!(lp2 === null))) &&
    al_equal(xaAirVParamFacts(head(xaAirBlkParams(lp2))), [["len-of", xaAirVParamName(nth(1n, xaAirBlkParams(lp2)))]])
  );
  const dv0 = (al_truthy(head(lpr)) ? nth(1n, xaAirModFuncs(tail(lpr))) : null);
  const dv1 = ((dv0 === null) ? null : xaBeA64NeonF32QuietFn(dv0));
  const dvOk = (
    al_bool((!(dv1 === null))) &&
    al_bool((al_len(xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(dv1), 0n))) > al_len(xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(dv0), 0n)))))
  );
  const cr = (
    (fn0 === null)
      ? xaAirErr("parse")
      : xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), null, true)
  );
  const ir = (al_truthy(xaAirErrP(cr)) ? null : head(nth(0n, tail(cr))));
  const ok = (
    al_equal(fwd, [[sym("add-i"), 2n, 1n, 16n], [sym("add-r"), 16n, 20n, 1n], [sym("ldp-q-off"), 0n, 1n, 16n, 0n]])
      ? (
        al_equal(rev, [[sym("add-i"), 2n, 1n, 16n], [sym("add-r"), 16n, 20n, 1n], [sym("ldp-q-off"), 1n, 0n, 16n, 0n]])
          ? (
            al_equal(dupLd, [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 1n, 0n], [sym("ldr-rq"), 0n, 20n, 2n, 0n]])
              ? (
                al_equal(dupSt, [[sym("add-i"), 2n, 1n, 16n], [sym("add-r"), 16n, 19n, 1n], [sym("stp-q-off"), 0n, 0n, 16n, 0n]])
                  ? (
                    al_equal(clob, [
                      [sym("add-i"), 2n, 1n, 16n],
                      [sym("add-i"), 1n, 1n, 8n],
                      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
                      [sym("ldr-rq"), 1n, 20n, 2n, 0n]
                    ])
                      ? (
                        al_equal(clobLdp, [
                          [sym("add-i"), 2n, 1n, 16n],
                          [sym("ldp-post"), 5n, 6n, 1n, 16n],
                          [sym("ldr-rq"), 0n, 20n, 1n, 0n],
                          [sym("ldr-rq"), 1n, 20n, 2n, 0n]
                        ])
                          ? (
                            al_equal(clobStp, [
                              [sym("add-i"), 2n, 1n, 16n],
                              [sym("stp-pre"), 5n, 6n, 1n, -16n],
                              [sym("ldr-rq"), 0n, 20n, 1n, 0n],
                              [sym("ldr-rq"), 1n, 20n, 2n, 0n]
                            ])
                              ? (
                                al_equal(vol, [[sym("add-i"), 2n, 1n, 16n], [sym("ldr-rq"), 0n, 20n, 1n, 0n], [sym("ldr-rq"), 1n, 20n, 2n, 0n]])
                                  ? (
                                    al_equal(live16, [
                                      [sym("add-i"), 2n, 1n, 16n],
                                      [sym("movz"), 16n, 42n, 0n],
                                      [sym("ldr-rq"), 0n, 20n, 1n, 0n],
                                      [sym("ldr-rq"), 1n, 20n, 2n, 0n],
                                      [sym("add-r"), 0n, 0n, 16n],
                                      [sym("ret")]
                                    ])
                                      ? (
                                        al_equal(live16Br, [
                                          [sym("add-i"), 2n, 1n, 16n],
                                          [sym("movz"), 16n, 42n, 0n],
                                          [sym("ldr-rq"), 0n, 20n, 1n, 0n],
                                          [sym("ldr-rq"), 1n, 20n, 2n, 0n],
                                          [sym("b"), ".Luse16"],
                                          [sym("lbl"), ".Luse16"],
                                          [sym("add-r"), 0n, 0n, 16n],
                                          [sym("ret")]
                                        ])
                                          ? (
                                            al_equal(dead16Ok, [
                                              [sym("add-i"), 2n, 1n, 16n],
                                              [sym("movz"), 16n, 42n, 0n],
                                              [sym("add-r"), 16n, 20n, 1n],
                                              [sym("ldp-q-off"), 0n, 1n, 16n, 0n],
                                              [sym("movz"), 16n, 99n, 0n],
                                              [sym("add-r"), 0n, 0n, 16n],
                                              [sym("ret")]
                                            ])
                                              ? (
                                                (!(fn1 === null))
                                                  ? (
                                                    (!al_truthy(xaAirOptLvAvx2P(fn1)))
                                                      ? (
                                                        (!(bfn1 === null))
                                                          ? (
                                                            (!al_truthy(xaAirOptLvAvx2P(bfn1)))
                                                              ? (
                                                                al_truthy(bStrip)
                                                                  ? (
                                                                    al_truthy(bNoH4)
                                                                      ? (
                                                                        al_truthy(lfOk)
                                                                          ? (
                                                                            al_truthy(dvOk)
                                                                              ? (
                                                                                (!(ir === null))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasOpP(ir, sym("ldp-q-off")))
                                                                                      ? (al_truthy(xaBeA64IrHasOpP(ir, sym("stp-q-off"))) ? xaBeA64IrHasOpP(ir, sym("v-fadd")) : null)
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
  if (al_truthy(ok)) {
    return true;
  } else {
    throw new Error(("w256 selftest: " + formatSexp(
  [
    sym("pr"),
    head(pr),
    sym("fn1"),
    al_bool((!(fn1 === null))),
    sym("avx2"),
    (al_truthy(fn1) ? xaAirOptLvAvx2P(fn1) : sym("no")),
    sym("bpr"),
    head(bpr),
    sym("b-no-h4"),
    bNoH4,
    sym("lf-ok"),
    lfOk,
    sym("dv-ok"),
    dvOk,
    sym("clob-ldp"),
    clobLdp,
    sym("clob-stp"),
    clobStp,
    sym("cr"),
    (al_truthy(xaAirErrP(cr)) ? cr : sym("ok")),
    sym("ldp"),
    (al_truthy(ir) ? xaBeA64IrHasOpP(ir, sym("ldp-q-off")) : null),
    sym("stp"),
    (al_truthy(ir) ? xaBeA64IrHasOpP(ir, sym("stp-q-off")) : null),
    sym("fadd"),
    (al_truthy(ir) ? xaBeA64IrHasOpP(ir, sym("v-fadd")) : null)
  ]
)));
  }
}

/**
 * Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
 * dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
 */
export function xaBeA64ScalarDensSelftest(): unknown {
  const csetOrr = xaBeA64PeepPost(
    [
      [sym("lbl"), "f1"],
      [sym("cmp-i"), 0n, 1n],
      [sym("cset"), 23n, "eq"],
      [sym("adds-r"), 2n, 0n, 1n],
      [sym("cset"), 9n, "vs"],
      [sym("orr-r"), 23n, 23n, 9n],
      [sym("mov-rr"), 0n, 23n],
      [sym("ret")]
    ]
  );
  const csetAndNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f2"],
      [sym("cmp-i"), 0n, 1n],
      [sym("cset"), 9n, "eq"],
      [sym("and-r"), 1n, 1n, 9n],
      [sym("mov-rr"), 0n, 1n],
      [sym("ret")]
    ]
  );
  const csetTst = xaBeA64PeepPost(
    [
      [sym("lbl"), "f3"],
      [sym("cmp-i"), 0n, 1n],
      [sym("cset"), 4n, "eq"],
      [sym("cmp-i"), 2n, 3n],
      [sym("cset"), 9n, "lt"],
      [sym("tst-r"), 4n, 9n],
      [sym("bcond"), "eq", 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 2n, 0n],
      [sym("ret")]
    ]
  );
  const csetSink = xaBeA64PeepPost(
    [
      [sym("lbl"), "f4"],
      [sym("cmp-r"), 2n, 3n],
      [sym("cset"), 9n, "cc"],
      [sym("ubfm"), 2n, 2n, 61n, 60n],
      [sym("cbnz"), 9n, 10n],
      [sym("bl"), "rt_prim_oob"],
      [sym("brk"), 0n],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 2n],
      [sym("ret")]
    ]
  );
  const cmp1b = xaBeA64PeepPost(
    [
      [sym("lbl"), "f5"],
      [sym("cmp-i"), 0n, 65n],
      [sym("bcond"), "eq", 10n],
      [sym("cmp-i"), 0n, 97n],
      [sym("bcond"), "eq", 10n],
      [sym("movz"), 0n, 0n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")]
    ]
  );
  const cmp1bNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f6"],
      [sym("cmp-i"), 0n, 65n],
      [sym("bcond"), "eq", 10n],
      [sym("cmp-i"), 0n, 68n],
      [sym("bcond"), "eq", 10n],
      [sym("movz"), 0n, 0n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")]
    ]
  );
  const td = xaBeA64PeepPost(
    [
      [sym("lbl"), "f7"],
      [sym("cbz"), 0n, 10n],
      [sym("mov-rr"), 1n, 2n],
      [sym("b"), 11n],
      [sym("lbl"), 10n],
      [sym("neg-r"), 2n, 2n],
      [sym("mov-rr"), 1n, 2n],
      [sym("lbl"), 11n],
      [sym("mov-rr"), 0n, 1n],
      [sym("ret")]
    ]
  );
  const epiMix = xaBeA64PeepPairLdst(
    [
      [sym("lbl"), "xfn_em"],
      [sym("cbz"), 0n, 10n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 7n, 0n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")]
    ],
    null
  );
  const st2Ok = xaBeA64PeepPairLdst(
    [
      [sym("lbl"), "f8"],
      [sym("movz"), 16n, 1n, 0n],
      [sym("stur-x"), 16n, 0n, 0n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("stur-x"), 16n, 0n, 8n],
      [sym("movz"), 17n, 0n, 0n],
      [sym("ret")]
    ],
    null
  );
  const st2TcNeg = xaBeA64PeepPairLdst(
    [
      [sym("lbl"), "f9"],
      [sym("movz"), 16n, 1n, 0n],
      [sym("str-x"), 16n, 28n, 216n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("str-x"), 16n, 28n, 224n],
      [sym("movz"), 17n, 0n, 0n],
      [sym("ret")]
    ],
    null
  );
  const idx11 = xaBeA64PeepPost(
    [
      [sym("lbl"), "f10"],
      [sym("add-i"), 16n, 20n, 11n],
      [sym("ldr-rd"), 0n, 16n, 0n, 0n],
      [sym("add-i"), 16n, 21n, 11n],
      [sym("ldr-rd"), 1n, 16n, 0n, 0n],
      [sym("fadd-d"), 0n, 0n, 1n],
      [sym("add-i"), 16n, 22n, 11n],
      [sym("str-rd"), 0n, 16n, 0n, 0n],
      [sym("movz"), 16n, 0n, 0n],
      [sym("ret")]
    ]
  );
  const unscBm = xaBeA64PeepPost(
    [
      [sym("lbl"), "f11"],
      [sym("ldr-rb"), 9n, 2n, 3n, 0n],
      [sym("ubfm"), 9n, 9n, 61n, 60n],
      [sym("and-bm"), 9n, 9n, 55n, 1n],
      [sym("cmp-i"), 9n, 1024n],
      [sym("bcond"), "ne", 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 0n, 0n],
      [sym("ret")]
    ]
  );
  const unscB63Neg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f11b"],
      [sym("ldrsw-x"), 9n, 2n, 0n],
      [sym("ubfm"), 9n, 9n, 61n, 60n],
      [sym("tst-bm"), 9n, 1n, 0n],
      [sym("bcond"), "mi", 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 0n, 0n],
      [sym("ret")]
    ]
  );
  const mul3 = xaBeA64PeepPost(
    [
      [sym("lbl"), "f12"],
      [sym("ubfm"), 9n, 0n, 62n, 61n],
      [sym("sub-r"), 9n, 9n, 0n],
      [sym("mov-rr"), 0n, 9n],
      [sym("movz"), 9n, 0n, 0n],
      [sym("ret")]
    ]
  );
  const csId = xaBeA64PeepPost([[sym("lbl"), "f13"], [sym("csel"), 0n, 2n, 2n, "eq"], [sym("orr-r"), 0n, 0n, 0n], [sym("ret")]]);
  const movkNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f14"],
      [sym("movz"), 13n, 1n, 0n],
      [sym("movk"), 13n, 1n, 1n],
      [sym("cmp-i"), 1n, 2n],
      [sym("cset"), 14n, "lt"],
      [sym("and-r"), 9n, 13n, 14n],
      [sym("mov-rr"), 0n, 9n],
      [sym("ret")]
    ]
  );
  const unkNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f15"],
      [sym("movz"), 13n, 1n, 0n],
      [sym("crc32cx"), 13n, 13n, 1n],
      [sym("cmp-i"), 1n, 2n],
      [sym("cset"), 14n, "lt"],
      [sym("and-r"), 9n, 13n, 14n],
      [sym("mov-rr"), 0n, 9n],
      [sym("ret")]
    ]
  );
  const msrNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f16"],
      [sym("cmp-r"), 2n, 3n],
      [sym("cset"), 9n, "cc"],
      [sym("msr-sysreg"), 2n, 0n],
      [sym("cbnz"), 9n, 10n],
      [sym("bl"), "rt_prim_oob"],
      [sym("brk"), 0n],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 2n],
      [sym("ret")]
    ]
  );
  const x30SinkNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f17"],
      [sym("and-bm"), 9n, 30n, 0n, 0n],
      [sym("mov-rr"), 30n, 0n],
      [sym("cbnz"), 9n, 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 2n, 0n],
      [sym("ret")]
    ]
  );
  const x29SinkNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f18"],
      [sym("and-bm"), 9n, 29n, 0n, 0n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("cbnz"), 9n, 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 2n, 0n],
      [sym("ret")]
    ]
  );
  const stppreB1Neg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f19"],
      [sym("movz"), 1n, 1n, 0n],
      [sym("stp-pre"), 5n, 6n, 1n, -16n],
      [sym("cmp-i"), 2n, 3n],
      [sym("cset"), 9n, "eq"],
      [sym("orr-r"), 0n, 1n, 9n],
      [sym("ret")]
    ]
  );
  const stppreAndNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f20"],
      [sym("and-bm"), 9n, 1n, 0n, 0n],
      [sym("stp-pre"), 5n, 6n, 1n, -16n],
      [sym("cbnz"), 9n, 10n],
      [sym("movz"), 0n, 1n, 0n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("movz"), 0n, 2n, 0n],
      [sym("ret")]
    ]
  );
  const stppreIdxNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f21"],
      [sym("add-i"), 16n, 20n, 11n],
      [sym("ldr-rd"), 0n, 16n, 1n, 0n],
      [sym("stp-pre"), 5n, 6n, 1n, -16n],
      [sym("add-i"), 16n, 21n, 11n],
      [sym("ldr-rd"), 1n, 16n, 1n, 0n],
      [sym("fadd-d"), 0n, 0n, 1n],
      [sym("movz"), 16n, 0n, 0n],
      [sym("ret")]
    ]
  );
  const c16HdrNeg = xaBeA64PeepPairLdst(
    [
      [sym("lbl"), "f22"],
      [sym("ldur-x"), 16n, 29n, -40n],
      [sym("stur-x"), 16n, 29n, -16n],
      [sym("ldur-x"), 16n, 29n, -32n],
      [sym("stur-x"), 16n, 29n, -8n],
      [sym("movz"), 16n, 0n, 0n],
      [sym("movz"), 17n, 0n, 0n],
      [sym("ret")]
    ],
    null
  );
  const x18BlNeg = xaBeA64PeepPost(
    [
      [sym("lbl"), "f23"],
      [sym("movz"), 18n, 1n, 0n],
      [sym("bl"), "foo"],
      [sym("cmp-i"), 2n, 3n],
      [sym("cset"), 9n, "eq"],
      [sym("orr-r"), 0n, 18n, 9n],
      [sym("ret")]
    ]
  );
  const ok = (
    al_truthy(xaBeA64IrHasExactOpP(csetOrr, [sym("csinc"), 23n, 23n, 31n, "vc"]))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(csetAndNeg, sym("csel")))))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(csetTst, [sym("ccmp-i"), 4n, 0n, 4n, "lt"]))
              ? (
                (!(al_truthy(xaBeA64IrHasOpP(csetSink, sym("cset")))))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(csetSink, [sym("bcond"), "cc", 10n]))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(cmp1b, [sym("orr-bm"), 16n, 0n, 59n, 0n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(cmp1b, [sym("cmp-i"), 16n, 97n]))
                              ? (
                                (!(al_truthy(xaBeA64IrHasOpP(cmp1bNeg, sym("orr-bm")))))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(td, [sym("cbnz"), 0n, 10n]))
                                      ? (
                                        (!(al_truthy(xaBeA64IrHasOpP(td, sym("b")))))
                                          ? (
                                            al_truthy(xaBeA64IrHasExactOpP(epiMix, [sym("lbl"), ".Ltm_xfn_em_0"]))
                                              ? (
                                                al_truthy(xaBeA64IrHasExactOpP(epiMix, [sym("b"), ".Ltm_xfn_em_0"]))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasExactOpP(st2Ok, [sym("stp-off"), 17n, 16n, 0n, 0n]))
                                                      ? (
                                                        (!(al_truthy(xaBeA64IrHasOpP(st2TcNeg, sym("stp-off")))))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasExactOpP(idx11, [sym("add-i"), 16n, 0n, 11n]))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasExactOpP(idx11, [sym("ldr-rd"), 1n, 21n, 16n, 0n]))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(idx11, [sym("str-rd"), 0n, 22n, 16n, 0n]))
                                                                      ? (
                                                                        (!(al_truthy(xaBeA64IrHasOpP(unscBm, sym("ubfm")))))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasExactOpP(unscBm, [sym("and-bm"), 9n, 9n, 58n, 1n]))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(unscBm, [sym("cmp-i"), 9n, 128n]))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasExactOpP(unscB63Neg, [sym("tst-bm"), 9n, 1n, 0n]))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasExactOpP(mul3, [sym("add-r-lsl"), 0n, 0n, 0n, 1n]))
                                                                                          ? (
                                                                                            al_equal(csId, [[sym("lbl"), "f13"], [sym("mov-rr"), 0n, 2n], [sym("ret")]])
                                                                                              ? (
                                                                                                (!(al_truthy(xaBeA64IrHasOpP(movkNeg, sym("csel")))))
                                                                                                  ? (
                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(unkNeg, sym("csel")))))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasOpP(msrNeg, sym("cset")))
                                                                                                          ? (
                                                                                                            al_bool((!(al_truthy(xaBeA64IrHasOpP(x30SinkNeg, sym("tbnz")))))) &&
                                                                                                            (
                                                                                                              al_bool((!(al_truthy(xaBeA64IrHasOpP(x29SinkNeg, sym("tbnz")))))) &&
                                                                                                              (
                                                                                                                al_bool((!(al_truthy(xaBeA64IrHasOpP(stppreB1Neg, sym("csinc")))))) &&
                                                                                                                (
                                                                                                                  al_bool((!(al_truthy(xaBeA64IrHasOpP(stppreAndNeg, sym("tbnz")))))) &&
                                                                                                                  (
                                                                                                                    al_bool((!(al_truthy(xaBeA64IrHasExactOpP(stppreIdxNeg, [sym("add-i"), 16n, 1n, 11n]))))) &&
                                                                                                                    (
                                                                                                                      al_bool((!(al_truthy(xaBeA64IrHasOpP(c16HdrNeg, sym("stp-off")))))) &&
                                                                                                                      al_bool((!(al_truthy(xaBeA64IrHasOpP(x18BlNeg, sym("csinc"))))))
                                                                                                                    )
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
  if (al_truthy(ok)) {
    return true;
  } else {
    throw new Error(("a64 scalar-dens selftest failed: " + formatSexp(
  [
    sym("orr"),
    csetOrr,
    sym("and-neg"),
    csetAndNeg,
    sym("tst"),
    csetTst,
    sym("sink"),
    csetSink,
    sym("c1b"),
    cmp1b,
    sym("c1b-neg"),
    cmp1bNeg,
    sym("td"),
    td,
    sym("epi"),
    epiMix,
    sym("st2"),
    st2Ok,
    sym("st2-neg"),
    st2TcNeg,
    sym("idx11"),
    idx11,
    sym("unsc"),
    unscBm,
    sym("mul3"),
    mul3,
    sym("cs-id"),
    csId
  ]
)));
  }
}

/**
 * Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
 * branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
 */
export function xaBeA64OptCodegenSelftest(): unknown {
  const src = "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))";
  const pr = xaAirParseStr(src);
  const m = (al_truthy(head(pr)) ? tail(pr) : (() => { throw new Error(("opt-cg parse: " + tail(pr))); })());
  const fm = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "red_v2", ["xfn_red_v2", "xclo_red_v2", 2n]), "mul3_ovf", ["xfn_mul3_ovf", "xclo_mul3_ovf", 1n]), "mul1_ovf", ["xfn_mul1_ovf", "xclo_mul1_ovf", 1n]), "mul0_ovf", ["xfn_mul0_ovf", "xclo_mul0_ovf", 1n]), "mulm1_ovf", ["xfn_mulm1_ovf", "xclo_mulm1_ovf", 1n]), "mul8_ovf", ["xfn_mul8_ovf", "xclo_mul8_ovf", 1n]);
  const cr = xaBeA64CompileModOpts(m, fm, xaCmodNew(), null, true);
  const _chk = (al_truthy(xaAirErrP(cr)) ? (() => { throw new Error(tail(cr)); })() : null);
  const irs = nth(0n, tail(cr));
  const irM8 = nth(0n, irs);
  const irMm1 = nth(1n, irs);
  const irM0 = nth(2n, irs);
  const irM1 = nth(3n, irs);
  const irM3 = nth(4n, irs);
  const irRv = nth(5n, irs);
  const vfn1 = [[sym("lbl"), "f1"], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("ret")]];
  const vfn2 = [[sym("lbl"), "f2"], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("ret")]];
  const s0 = xaBeA64StreamNew(0n, new Map());
  const s1 = xaBeA64StreamAddFnIr(vfn1, 4194304n, s0);
  const s2 = xaBeA64StreamAddFnIr(vfn2, 4194304n, s1);
  const sFar0 = [950000n, nth(1n, s1), null, null, 0n, null];
  const sFar1 = xaBeA64StreamAddFnIr(vfn2, 4194304n, sFar0);
  const venOk = (
    al_bool((nth(0n, s1) === 12n)) &&
    (
      al_bool((nth(0n, s2) === 20n)) &&
      (
        al_bool((nth(0n, sFar1) === 950012n)) &&
        (
          al_bool((nth(1n, s1)).has(".L_a64ven_rt_sb_stack_err")) &&
          al_bool((!(al_truthy(xaBeA64IrHasOpP(nth(5n, s1), ".L_a64ven_rt_sb_stack_err")))))
        )
      )
    )
  );
  const rotIr = xaBeA64RotRun(
    [
      [sym("lbl"), "rf"],
      [sym("movz"), 0n, 0n, 0n],
      [sym("lbl"), 10n],
      [sym("tbz"), 1n, 63n, 20n],
      [sym("add-i"), 1n, 1n, 1n],
      [sym("b"), 10n],
      [sym("lbl"), 20n],
      [sym("ret")]
    ]
  );
  const pUbf = xaBeA64Peephole([[sym("lbl"), "pu"], [sym("ubfm"), 0n, 0n, 61n, 60n], [sym("and-bm"), 0n, 0n, 0n, 7n], [sym("ret")]]);
  const pM17 = xaBeA64Peephole([[sym("lbl"), "pm"], [sym("mov-rr"), 17n, 16n], [sym("stur-x"), 17n, 29n, -16n], [sym("ret")]]);
  const pEpi = xaBeA64Peephole(
    [
      [sym("lbl"), "pe"],
      [sym("cbz"), 0n, 10n],
      [sym("adr-ldr-x"), 0n, "xsym_a"],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("adr-ldr-x"), 0n, "xsym_a"],
      [sym("ret")]
    ]
  );
  const pXq = xaBeA64Peephole(
    [
      [sym("lbl"), "px"],
      [sym("cbz"), 0n, 10n],
      [sym("adr-ldr-x"), 0n, "xq_0"],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("adr-ldr-x"), 0n, "xq_0"],
      [sym("ret")]
    ]
  );
  const ppCneg = xaBeA64PostPeep(
    [
      [sym("lbl"), "pc"],
      [sym("cmp-i"), 1n, 0n],
      [sym("neg-r"), 4n, 1n],
      [sym("cset"), 3n, "lt"],
      [sym("cmp-i"), 3n, 0n],
      [sym("csel"), 1n, 4n, 1n, "ne"],
      [sym("mov-rr"), 0n, 1n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ],
    new Map(),
    null,
    null
  );
  const ppUbw = xaBeA64PostPeep(
    [
      [sym("lbl"), "pw"],
      [sym("ubfm"), 2n, 0n, 0n, 31n],
      [sym("stur-w"), 2n, 1n, 32n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ],
    new Map(),
    null,
    null
  );
  const ppUbwMv = xaBeA64PostPeep(
    [
      [sym("lbl"), "pw2"],
      [sym("ubfm"), 2n, 0n, 0n, 31n],
      [sym("stur-w"), 2n, 1n, 32n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ],
    new Map(),
    null,
    true
  );
  const ok = (
    al_truthy(xaBeA64IrHasExactOpP(irM8, [sym("cmp-r-asr"), 0n, 16n, 3n]))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(irM8, sym("smulh")))))
          ? (
            (!(al_truthy(xaBeA64IrHasOpP(irM8, sym("stp-pre")))))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(irMm1, [sym("subs-r"), 0n, 31n, 0n]))
                  ? (
                    (!(al_truthy(xaBeA64IrHasOpP(irMm1, sym("smulh")))))
                      ? (
                        (!(al_truthy(xaBeA64IrHasOpP(irM0, sym("cmp-r")))))
                          ? (
                            (!(al_truthy(xaBeA64IrHasOpP(irM0, sym("smulh")))))
                              ? (
                                (xaBeA64IrCountOpLoop(irM0, sym("bcond"), 0n) === 1n)
                                  ? (
                                    (!(al_truthy(xaBeA64IrHasOpP(irM1, sym("cmp-r")))))
                                      ? (
                                        (!(al_truthy(xaBeA64IrHasOpP(irM1, sym("smulh")))))
                                          ? (
                                            (xaBeA64IrCountOpLoop(irM1, sym("bcond"), 0n) === 1n)
                                              ? (
                                                (!(al_truthy(xaBeA64IrHasOpP(irM3, sym("stp-pre")))))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasOpP(irRv, sym("v-umov-d")))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasOpP(irRv, sym("v-dup-d")))
                                                          ? (
                                                            (!(al_truthy(xaBeA64IrHasOpP(irRv, sym("stur-q")))))
                                                              ? (
                                                                al_truthy(venOk)
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(rotIr, [sym("tbnz"), 1n, 63n, 10n]))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasExactOpP(pUbf, [sym("ubfm"), 0n, 0n, 61n, 4n]))
                                                                          ? (
                                                                            (!(al_truthy(xaBeA64IrHasOpP(pUbf, sym("and-bm")))))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(pM17, [sym("stur-x"), 16n, 29n, -16n]))
                                                                                  ? (
                                                                                    (xaBeA64IrCountOpLoop(pEpi, sym("adr-ldr-x"), 0n) === 1n)
                                                                                      ? (
                                                                                        (xaBeA64IrCountOpLoop(pXq, sym("adr-ldr-x"), 0n) === 2n)
                                                                                          ? (
                                                                                            al_truthy(xaBeA64IrHasExactOpP(ppCneg, [sym("csneg"), 1n, 1n, 1n, "ge"]))
                                                                                              ? (
                                                                                                (!(al_truthy(xaBeA64IrHasOpP(ppCneg, sym("cset")))))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(ppUbw, [sym("stur-w"), 0n, 1n, 32n]))
                                                                                                      ? (
                                                                                                        (!(al_truthy(xaBeA64IrHasOpP(ppUbw, sym("ubfm")))))
                                                                                                          ? xaBeA64IrHasOpP(ppUbwMv, sym("ubfm"))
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if (al_truthy(ok)) {
    return true;
  } else {
    throw new Error(("a64 opt-codegen selftest failed: " + formatSexp(
  [
    sym("m8"),
    irM8,
    sym("mm1"),
    irMm1,
    sym("m3"),
    irM3,
    sym("rv"),
    irRv,
    sym("ven"),
    venOk,
    sym("rot"),
    rotIr,
    sym("ubf"),
    pUbf,
    sym("m17"),
    pM17,
    sym("epi"),
    pEpi,
    sym("xq"),
    pXq,
    sym("cneg"),
    ppCneg,
    sym("ubw"),
    ppUbw,
    sym("mv"),
    ppUbwMv
  ]
)));
  }
}

