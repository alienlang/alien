// [Alien pure view (ts) | 46 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Test whether static data label `lbl` names an immutable startup-initialized `.data` constant safe to read speculatively. */
// local
function xaBeA64PeepConstDataLblP(lbl: unknown): unknown {
  return (
    stringp(lbl)
      ? al_or(
        (
          (al_len(lbl) >= 5n)
            ? (() => {
              const p5 = al_sub(lbl, 0n, 5n);
              return (al_equal(p5, "xsym_") || (al_equal(p5, "xstr_") || al_equal(p5, "xbig_")));
            })()
            : null
        ),
        () => (al_bool((al_len(lbl) >= 3n)) && al_equal(al_sub(lbl, 0n, 3n), "xq_"))
      )
      : null
  );
}

/** Return the destination GPR `d` (`0..28`, `d != 16`) if `ins` is a pure non-faulting non-flag-setting op reading no `x16`, else `-1`. */
// local
function xaBeA64PeepCselOpDst(ins: unknown): unknown {
  const op = head(ins);
  const d = nth(1n, ins);
  if ((!(numberp(d) && (d >= 0n) && (d <= 28n) && (!(d === 16n))))) {
    return -1n;
  } else {
    switch (op) {
      case sym("movz"):
      case sym("movn"):
      case sym("adr-lbl"):
      case sym("adr-lbl-add"):
      {
        return d;
      }
      case sym("adr-ldr-x"):
      {
        if (al_truthy(xaBeA64PeepConstDataLblP(nth(2n, ins)))) {
          return d;
        } else {
          return -1n;
        }
      }
      case sym("mov-rr"):
      case sym("neg-r"):
      case sym("mvn-r"):
      case sym("add-i"):
      case sym("sub-i"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("and-bm"):
      case sym("orr-bm"):
      case sym("eor-bm"):
      case sym("ubfm"):
      case sym("sbfm"):
      {
        const s = nth(2n, ins);
        if (((s >= 0n) && (s < 31n) && (!(s === 16n)))) {
          return d;
        } else {
          return -1n;
        }
      }
      case sym("add-r"):
      case sym("sub-r"):
      case sym("and-r"):
      case sym("orr-r"):
      case sym("eor-r"):
      case sym("bic-r"):
      case sym("orn-r"):
      case sym("add-r-lsl"):
      case sym("sub-r-lsl"):
      {
        const a = nth(2n, ins);
        const b = nth(3n, ins);
        if (((a >= 0n) && (a < 31n) && (!(a === 16n)) && (b >= 0n) && (b < 31n) && (!(b === 16n)))) {
          return d;
        } else {
          return -1n;
        }
      }
      default:
      {
        return -1n;
      }
    }
  }
}

/** Classify a pure `csel` diamond arm as `'zero`, `'one`, `'neg1`, `(cons 'reg s)`, or `'op`. */
// local
function xaBeA64PeepCselKind(ins: unknown): unknown {
  const op = head(ins);
  if ((al_eq(op, sym("movz")) && (nth(3n, ins) === 0n) && (nth(2n, ins) === 0n))) {
    return sym("zero");
  } else if ((al_eq(op, sym("movz")) && (nth(3n, ins) === 0n) && (nth(2n, ins) === 1n))) {
    return sym("one");
  } else if ((al_eq(op, sym("movn")) && (nth(3n, ins) === 0n) && (nth(2n, ins) === 0n))) {
    return sym("neg1");
  } else if (al_eq(op, sym("mov-rr"))) {
    return cons(sym("reg"), nth(2n, ins));
  } else {
    return sym("op");
  }
}

/** Rewrite the destination GPR of a `csel-op-dst`-verified instruction to `nd` (`16`). */
// local
function xaBeA64PeepCselRetgt(ins: unknown, nd: unknown): unknown {
  return cons(head(ins), cons(nd, tail(tail(ins))));
}

/** Build a branchless `csel`/`csinc`/`csinv`/`cset` sequence computing `ins-t` when `cc` holds else `ins-f` into `d`, or nil. */
// local
function xaBeA64PeepCselPair(d: unknown, insT: unknown, insF: unknown, cc: unknown, x16Dead: unknown): unknown {
  const kt = xaBeA64PeepCselKind(insT);
  const kf = xaBeA64PeepCselKind(insF);
  const inv = xaBeA64InvertCc(cc);
  if ((inv === null)) {
    return null;
  } else if ((al_eq(kt, sym("one")) && al_eq(kf, sym("zero")))) {
    return [[sym("cset"), d, cc]];
  } else if ((al_eq(kt, sym("zero")) && al_eq(kf, sym("one")))) {
    return [[sym("cset"), d, inv]];
  } else if ((al_eq(kt, sym("neg1")) && al_eq(kf, sym("zero")))) {
    return [[sym("csinv"), d, 31n, 31n, inv]];
  } else if ((al_eq(kt, sym("zero")) && al_eq(kf, sym("neg1")))) {
    return [[sym("csinv"), d, 31n, 31n, cc]];
  } else if ((pairp(kt) && pairp(kf))) {
    return [[sym("csel"), d, tail(kt), tail(kf), cc]];
  } else if ((pairp(kt) && al_eq(kf, sym("zero")))) {
    return [[sym("csel"), d, tail(kt), 31n, cc]];
  } else if ((al_eq(kt, sym("zero")) && pairp(kf))) {
    return [[sym("csel"), d, 31n, tail(kf), cc]];
  } else if ((pairp(kt) && al_eq(kf, sym("one")))) {
    return [[sym("csinc"), d, tail(kt), 31n, cc]];
  } else if ((al_eq(kt, sym("one")) && pairp(kf))) {
    return [[sym("csinc"), d, tail(kf), 31n, inv]];
  } else if ((pairp(kt) && al_eq(kf, sym("neg1")))) {
    return [[sym("csinv"), d, tail(kt), 31n, cc]];
  } else if ((al_eq(kt, sym("neg1")) && pairp(kf))) {
    return [[sym("csinv"), d, tail(kf), 31n, inv]];
  } else if (al_eq(kf, sym("zero"))) {
    return [insT, [sym("csel"), d, d, 31n, cc]];
  } else if (al_eq(kt, sym("zero"))) {
    return [insF, [sym("csel"), d, 31n, d, cc]];
  } else if (al_eq(kf, sym("one"))) {
    return [insT, [sym("csinc"), d, d, 31n, cc]];
  } else if (al_eq(kt, sym("one"))) {
    return [insF, [sym("csinc"), d, d, 31n, inv]];
  } else if (al_eq(kf, sym("neg1"))) {
    return [insT, [sym("csinv"), d, d, 31n, cc]];
  } else if (al_eq(kt, sym("neg1"))) {
    return [insF, [sym("csinv"), d, d, 31n, inv]];
  } else if (pairp(kf)) {
    if ((!(tail(kf) === d))) {
      return [insT, [sym("csel"), d, d, tail(kf), cc]];
    } else if (al_truthy(x16Dead)) {
      return [xaBeA64PeepCselRetgt(insT, 16n), [sym("csel"), d, 16n, tail(kf), cc]];
    } else {
      return null;
    }
  } else if (pairp(kt)) {
    if ((!(tail(kt) === d))) {
      return [insF, [sym("csel"), d, tail(kt), d, cc]];
    } else if (al_truthy(x16Dead)) {
      return [xaBeA64PeepCselRetgt(insF, 16n), [sym("csel"), d, tail(kt), 16n, cc]];
    } else {
      return null;
    }
  } else if (al_truthy(x16Dead)) {
    return [xaBeA64PeepCselRetgt(insT, 16n), insF, [sym("csel"), d, 16n, d, cc]];
  } else {
    return null;
  }
}

/**
 * Fold zero-scratch skip-1 conditional updates and full 4/5-instruction non-faulting diamonds (`bcond`, `cbz`/`cbnz`,
 * `tbz`/`tbnz`) into branchless `csel`/`csinc`/`csinv`/`cset` sequences while strictly preserving NZCV, `x16` hygiene, and refcounts.
 */
// local
function xaBeA64PeepFoldSelectEx(br: unknown, r1: unknown, tgt: unknown, refM: unknown, backM: unknown, flagM: unknown, x16OkP: unknown): unknown {
  const op = head(br);
  if ((r1 === null)) {
    return null;
  } else if ((al_eq(op, sym("bcond")) && al_truthy(xaBeA64PeepLeadingLblP(tail(r1), tgt)))) {
    const sel0 = xaBeA64PeepBranchSelect(br, r1, tgt);
    if ((sel0 === null)) {
      return null;
    } else {
      return cons([sel0], tail(r1));
    }
  } else if ((al_truthy(xaBeA64PeepLocalLblP(tgt)) &&
    al_equal((refM.get(tgt) ?? null), 1n) &&
    (!backM.has(tgt)) &&
    pairp(tail(r1)) &&
    al_eq(head(head(tail(r1))), sym("b")) &&
    pairp(tail(tail(r1))) &&
    al_eq(head(head(tail(tail(r1)))), sym("lbl")) &&
    al_equal(nth(1n, head(tail(tail(r1)))), tgt) &&
    pairp(tail(tail(tail(r1)))))) {
    const insF = head(r1);
    const lj = nth(1n, head(tail(r1)));
    const r3 = tail(tail(tail(r1)));
    const insT = head(r3);
    const tail_2 = tail(r3);
    if ((al_equal(tgt, lj) || (!(al_truthy(xaBeA64PeepLeadingLblP(tail_2, lj)))))) {
      return null;
    } else {
      const d = xaBeA64PeepCselOpDst(insF);
      if (((d < 0n) || (!(xaBeA64PeepCselOpDst(insT) === d)))) {
        return null;
      } else {
        const condOk = (al_eq(op, sym("bcond")) ? ((xaBeA64CcCode(nth(1n, br)) < 14n) ? cons(null, nth(1n, br)) : null) : ((al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) ? (() => {
          const r = nth(1n, br);
          if (((r >= 0n) &&
            (r <= 28n) &&
            (!(r === 16n)) &&
            al_truthy(xaBeA64PeepFlagsDeadNextP(tail_2, flagM, 16n)))) {
            return cons([sym("cmp-i"), r, 0n], (al_eq(op, sym("cbz")) ? "eq" : "ne"));
          } else {
            return null;
          }
        })() : ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) ? (() => {
          const r = nth(1n, br);
          const bit = nth(2n, br);
          if (((r >= 0n) &&
            (r <= 28n) &&
            (!(r === 16n)) &&
            (bit >= 0n) &&
            (bit <= 63n) &&
            al_truthy(xaBeA64PeepFlagsDeadNextP(tail_2, flagM, 16n)))) {
            return cons([sym("tst-bm"), r, (al_wrap((64n - bit)) & 63n), 0n], (al_eq(op, sym("tbz")) ? "eq" : "ne"));
          } else {
            return null;
          }
        })() : null)));
        if ((condOk === null)) {
          return null;
        } else {
          const preCmp = head(condOk);
          const cc = tail(condOk);
          const x16Dead = xaBeA64PeepX16DeadTailP(tail_2, x16OkP, 12n);
          const seq = xaBeA64PeepCselPair(d, insT, insF, cc, x16Dead);
          if ((seq === null)) {
            return null;
          } else {
            return cons(((preCmp === null) ? seq : cons(preCmp, seq)), tail_2);
          }
        }
      }
    }
  } else {
    return null;
  }
}

/**
 * Replace a branch over one register-only assignment with the corresponding conditional select.
 * The fallthrough assignment is not an independent entry point; the join label and NZCV stay intact.
 */
export function xaBeA64PeepBranchSelect(br: unknown, rest: unknown, tgt: unknown): unknown {
  if ((al_eq(head(br), sym("bcond")) &&
    pairp(rest) &&
    al_truthy(xaBeA64PeepLeadingLblP(tail(rest), tgt)) &&
    (xaBeA64CcCode(nth(1n, br)) < 14n))) {
    const ins = head(rest);
    const op = head(ins);
    const d = nth(1n, ins);
    const s = nth(2n, ins);
    const cc = nth(1n, br);
    switch (op) {
      case sym("mov-rr"):
      case sym("neg-r"):
      case sym("mvn-r"):
      case sym("add-i"):
      {
        if (((d < 31n) && (s < 31n) && ((!(al_eq(op, sym("add-i")))) || al_equal(nth(3n, ins), 1n)))) {
          return [
            (() => {
              switch (op) {
                case sym("mov-rr"):
                {
                  return sym("csel");
                }
                case sym("neg-r"):
                {
                  return sym("csneg");
                }
                case sym("mvn-r"):
                {
                  return sym("csinv");
                }
                default:
                {
                  return sym("csinc");
                }
              }
            })(),
            d,
            d,
            s,
            cc
          ];
        } else {
          return null;
        }
      }
      case sym("movn"):
      case sym("movz"):
      {
        if (((d < 31n) && (nth(3n, ins) === 0n) && ((s === 0n) || (al_eq(op, sym("movz")) && (s === 1n))))) {
          return [(al_eq(op, sym("movn")) ? sym("csinv") : ((s === 1n) ? sym("csinc") : sym("csel"))), d, d, 31n, cc];
        } else {
          return null;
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
}

/** Exact key-value intersection of two association lists `a1` and `a2`. */
export function xaBeA64PeepAlIsect(a1: unknown, a2: unknown, acc: unknown): unknown {
  if (((a1 === null) || (a2 === null))) {
    return acc;
  } else {
    const p = head(a1);
    const hit = xaBeA64PeepAlGet(head(p), a2);
    if (((!(hit === null)) && al_equal(hit, tail(p)))) {
      return xaBeA64PeepAlIsect(tail(a1), a2, cons(p, acc));
    } else {
      return xaBeA64PeepAlIsect(tail(a1), a2, acc);
    }
  }
}

/** Intersect two constant-fact alists `(reg . int|'nz)`, preserving exact constants and joining distinct non-zero facts to `'nz`. */
export function xaBeA64PeepConstIsect(c1: unknown, c2: unknown, acc: unknown): unknown {
  if (((c1 === null) || (c2 === null))) {
    return acc;
  } else {
    const p = head(c1);
    const k = head(p);
    const v1 = tail(p);
    const v2 = xaBeA64PeepAlGet(k, c2);
    if ((v2 === null)) {
      return xaBeA64PeepConstIsect(tail(c1), c2, acc);
    } else if (al_equal(v1, v2)) {
      return xaBeA64PeepConstIsect(tail(c1), c2, cons(p, acc));
    } else if (((al_eq(v1, sym("nz")) || (numberp(v1) && (!(v1 === 0n)))) &&
      (al_eq(v2, sym("nz")) || (numberp(v2) && (!(v2 === 0n)))))) {
      return xaBeA64PeepConstIsect(tail(c1), c2, cons(cons(k, sym("nz")), acc));
    } else {
      return xaBeA64PeepConstIsect(tail(c1), c2, acc);
    }
  }
}

/** Read-only key presence check for single-key alists (`const-m`, `tag-m`). */
export function xaBeA64PeepAlHasKeyP(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === k)) {
    return true;
  } else {
    return xaBeA64PeepAlHasKeyP(k, tail(al));
  }
}

/** Tail-recursive single-key filter for `const-m`/`tag-m`. */
export function xaBeA64PeepAlDelKeyLoop(k: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((head(p) === k)) {
      return xaBeA64PeepAlDelKeyLoop(k, tail(al), acc);
    } else {
      return xaBeA64PeepAlDelKeyLoop(k, tail(al), cons(p, acc));
    }
  }
}

/** Remove key `k` from a single-key alist without allocating when `k` is absent. */
export function xaBeA64PeepAlDelKey(k: unknown, al: unknown): unknown {
  if (((al === null) || (!(al_truthy(xaBeA64PeepAlHasKeyP(k, al)))))) {
    return al;
  } else {
    return xaBeA64PeepAlDelKeyLoop(k, al, null);
  }
}

/** Kill GPR `d` from `(const-m . tag-m)` pair `kt`. */
export function xaBeA64PeepKtKill(d: unknown, kt: unknown): unknown {
  if (((d >= 31n) || ((head(kt) === null) && (tail(kt) === null)))) {
    return kt;
  } else {
    return cons(xaBeA64PeepAlDelKey(d, head(kt)), xaBeA64PeepAlDelKey(d, tail(kt)));
  }
}

/** Kill `d` and optionally bind `(d . cval)` in `const-m` and `(d . tval)` in `tag-m`. */
export function xaBeA64PeepKtSet(d: unknown, cval: unknown, tval: unknown, kt: unknown): unknown {
  if ((d >= 31n)) {
    return kt;
  } else {
    const c0 = xaBeA64PeepAlDelKey(d, head(kt));
    const t0 = xaBeA64PeepAlDelKey(d, tail(kt));
    const c1 = ((cval === null) ? c0 : cons(cons(d, cval), c0));
    const t1 = ((tval === null) ? t0 : cons(cons(d, tval), t0));
    return cons(c1, t1);
  }
}

/** Filter `tag-m` across a call (`bl`): callee-saved `x19..x25` preserve their low 3 tag bits even across copying GC. */
export function xaBeA64PeepTagKeepCs(tm: unknown, acc: unknown): unknown {
  if ((tm === null)) {
    return acc;
  } else {
    const p = head(tm);
    const r = head(p);
    if (((r >= 19n) && (r <= 25n))) {
      return xaBeA64PeepTagKeepCs(tail(tm), cons(p, acc));
    } else {
      return xaBeA64PeepTagKeepCs(tail(tm), acc);
    }
  }
}

/** Update `(const-m . tag-m)` across a `bl` call (clearing `const-m` and caller-saved `tag-m`, preserving callee-saved `tag-m`). */
export function xaBeA64PeepKtBl(kt: unknown): unknown {
  if ((tail(kt) === null)) {
    return cons(null, null);
  } else {
    return cons(null, xaBeA64PeepTagKeepCs(tail(kt), null));
  }
}

/** Single-pass check returning bitmask of whether `x16` (bit 0) and/or `x17` (bit 1) are upward-exposed after any label in `xs`. */
export function xaBeA64PeepRegs1617UeLoop(xs: unknown, in16: unknown, in17: unknown, ue: unknown): unknown {
  if (((xs === null) || (ue === 3n))) {
    return ue;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64PeepRegs1617UeLoop(tail(xs), al_bool(((ue & 1n) === 0n)), al_bool(((ue & 2n) === 0n)), ue);
    } else if (((!al_truthy(in16)) && (!al_truthy(in17)))) {
      return xaBeA64PeepRegs1617UeLoop(tail(xs), null, null, ue);
    } else if ((al_eq(op, sym("bl")) || al_eq(op, sym("ret")) || al_eq(op, sym("brk")))) {
      return xaBeA64PeepRegs1617UeLoop(tail(xs), null, null, ue);
    } else if ((al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("stp-pre")) ||
      al_eq(op, sym("ldp-post")) ||
      al_eq(op, sym("nop")))) {
      return xaBeA64PeepRegs1617UeLoop(tail(xs), in16, in17, ue);
    } else if ((al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("cbz-far")) ||
      al_eq(op, sym("cbnz-far")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("tbz-far")) ||
      al_eq(op, sym("tbnz-far")))) {
      const r = head(tail(ins));
      const u16 = (al_truthy(in16) ? al_equal(r, 16n) : null);
      const u17 = (al_truthy(in17) ? al_equal(r, 17n) : null);
      const ue1 = (ue | ((al_truthy(u16) ? 1n : 0n) | (al_truthy(u17) ? 2n : 0n)));
      return xaBeA64PeepRegs1617UeLoop(tail(xs), (al_truthy(in16) ? al_bool((!al_truthy(u16))) : null), (al_truthy(in17) ? al_bool((!al_truthy(u17))) : null), ue1);
    } else {
      const n16 = ((!al_truthy(in16)) ? null : (al_truthy(xaBeA64PeepKillsGprP(ins, 16n)) ? null : (al_truthy(xaBeA64PeepNotReadsGprP(ins, 16n)) ? true : sym("ue"))));
      const n17 = ((!al_truthy(in17)) ? null : (al_truthy(xaBeA64PeepKillsGprP(ins, 17n)) ? null : (al_truthy(xaBeA64PeepNotReadsGprP(ins, 17n)) ? true : sym("ue"))));
      const ue1 = (ue | ((al_eq(n16, sym("ue")) ? 1n : 0n) | (al_eq(n17, sym("ue")) ? 2n : 0n)));
      return xaBeA64PeepRegs1617UeLoop(tail(xs), al_eq(n16, true), al_eq(n17, true), ue1);
    }
  }
}

/** Check whether GPR `reg` (`16` or `17`) is ever upward-exposed (read before written) after any label in `xs`. */
export function xaBeA64PeepRegUeP(xs: unknown, reg: unknown, inBlk: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64PeepRegUeP(tail(xs), reg, true);
    } else if ((!al_truthy(inBlk))) {
      return xaBeA64PeepRegUeP(tail(xs), reg, null);
    } else if ((al_truthy(xaBeA64PeepKillsGprP(ins, reg)) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("ret")) ||
      al_eq(op, sym("brk")))) {
      return xaBeA64PeepRegUeP(tail(xs), reg, null);
    } else if ((al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("stp-pre")) ||
      al_eq(op, sym("ldp-post")) ||
      al_eq(op, sym("nop")))) {
      return xaBeA64PeepRegUeP(tail(xs), reg, inBlk);
    } else if ((al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("cbz-far")) ||
      al_eq(op, sym("cbnz-far")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("tbz-far")) ||
      al_eq(op, sym("tbnz-far")))) {
      if (al_equal(nth(1n, ins), reg)) {
        return true;
      } else {
        return xaBeA64PeepRegUeP(tail(xs), reg, inBlk);
      }
    } else if (al_truthy(xaBeA64PeepNotReadsGprP(ins, reg))) {
      return xaBeA64PeepRegUeP(tail(xs), reg, inBlk);
    } else {
      return true;
    }
  }
}

/** Check whether `x16` is ever upward-exposed (read before written) after any label in `xs`. */
export function xaBeA64PeepX16UeP(xs: unknown, inBlk: unknown): unknown {
  return xaBeA64PeepRegUeP(xs, 16n, inBlk);
}

/** Prove `x16` is dead in straight-line `tail` (assuming `x16-ok-p` proves `x16` is never upward-exposed at any label). */
export function xaBeA64PeepX16DeadTailP(xs: unknown, x16OkP: unknown, fuel: unknown): unknown {
  if ((!al_truthy(x16OkP))) {
    return null;
  } else if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(xaBeA64PeepKillsGprP(ins, 16n)) ||
      al_eq(op, sym("lbl")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("ret")) ||
      al_eq(op, sym("brk")))) {
      return true;
    } else if ((al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("stp-pre")) ||
      al_eq(op, sym("ldp-post")) ||
      al_eq(op, sym("nop")))) {
      return xaBeA64PeepX16DeadTailP(tail(xs), x16OkP, al_wrap((fuel - 1n)));
    } else if ((al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("cbz-far")) ||
      al_eq(op, sym("cbnz-far")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("tbz-far")) ||
      al_eq(op, sym("tbnz-far")))) {
      if (al_equal(nth(1n, ins), 16n)) {
        return null;
      } else {
        return xaBeA64PeepX16DeadTailP(tail(xs), x16OkP, al_wrap((fuel - 1n)));
      }
    } else if (al_truthy(xaBeA64PeepNotReadsGprP(ins, 16n))) {
      return xaBeA64PeepX16DeadTailP(tail(xs), x16OkP, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** Statically evaluate `cmp c, imm` (`0 <= imm <= 4095`, signed fixnum `c`) under ARMv8 condition `cc`; returns `'t`, `'f`, or `'unk`. */
export function xaBeA64PeepEvalCmpCc(cc: unknown, c: unknown, imm: unknown): unknown {
  if ((al_equal(cc, "eq") || al_equal(cc, "e"))) {
    if ((c === imm)) {
      return true;
    } else {
      return sym("f");
    }
  } else if (al_equal(cc, "ne")) {
    if ((!(c === imm))) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "lt") || al_equal(cc, "l"))) {
    if ((c < imm)) {
      return true;
    } else {
      return sym("f");
    }
  } else if (al_equal(cc, "ge")) {
    if ((c >= imm)) {
      return true;
    } else {
      return sym("f");
    }
  } else if (al_equal(cc, "le")) {
    if ((c <= imm)) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "gt") || al_equal(cc, "g"))) {
    if ((c > imm)) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "cc") || al_equal(cc, "lo") || al_equal(cc, "b"))) {
    if (((c >= 0n) && (c < imm))) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "cs") || al_equal(cc, "hs") || al_equal(cc, "ae"))) {
    if (((c < 0n) || (c >= imm))) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "ls") || al_equal(cc, "be"))) {
    if (((c >= 0n) && (c <= imm))) {
      return true;
    } else {
      return sym("f");
    }
  } else if ((al_equal(cc, "hi") || al_equal(cc, "a"))) {
    if (((c < 0n) || (c > imm))) {
      return true;
    } else {
      return sym("f");
    }
  } else {
    return sym("unk");
  }
}

/** Skip an optional `(b L_out)` before leading `(lbl L_out)` so un-inverted `b.le L_in; b L_out; L_out:` matches range fusion. */
export function xaBeA64PeepRangeSkipB(tail_2: unknown, lOut: unknown): unknown {
  if ((pairp(tail_2) &&
    al_eq(head(head(tail_2)), sym("b")) &&
    al_equal(nth(1n, head(tail_2)), lOut) &&
    al_truthy(xaBeA64PeepLeadingLblP(tail(tail_2), lOut)))) {
    return tail(tail_2);
  } else {
    return tail_2;
  }
}

/**
 * Try signed range-check fusion on `(cmp-i r lo)` + `r1` with active `copy-m` substitution on the second compare
 * (handling direct `b.lt L_out`, un-inverted `b.ge L_mid; b L_out; L_mid:`, closed `[lo, hi]`, and half-open `[lo, hi)`):
 * 1) `cmp r, lo; b.lt L_out; cmp r, hi; b.le L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.ls L_in`
 * 2) `cmp r, lo; b.lt L_out; cmp r, hi; b.gt L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.hi L_out`
 * 3) `cmp r, lo; b.lt L_out; cmp r, hi; b.lt L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.cc L_in`
 * 4) `cmp r, lo; b.lt L_out; cmp r, hi; b.ge L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.cs L_out`
 * Valid for all 64-bit signed `r` when `0 <= lo <= hi <= 4095` (`lo < hi` for half-open), NZCV flags and `x16` are dead.
 */
// local
function xaBeA64PeepFoldRangeCm(r: unknown, lo: unknown, r1: unknown, refM: unknown, flagM: unknown, x16OkP: unknown, copyM: unknown): unknown {
  if (((!al_truthy(x16OkP)) ||
    (r < 0n) ||
    (r > 28n) ||
    (r === 16n) ||
    (lo < 0n) ||
    (lo > 4095n) ||
    (!(pairp(r1) && pairp(tail(r1)) && pairp(tail(tail(r1))))))) {
    return null;
  } else {
    const b1 = head(r1);
    const s1 = ((al_eq(head(b1), sym("bcond")) && (al_equal(nth(1n, b1), "lt") || al_equal(nth(1n, b1), "l"))) ? cons(nth(2n, b1), tail(r1)) : ((al_eq(head(b1), sym("bcond")) &&
      al_equal(nth(1n, b1), "ge") &&
      al_eq(head(nth(1n, r1)), sym("b")) &&
      al_eq(head(nth(2n, r1)), sym("lbl")) &&
      al_equal(nth(1n, nth(2n, r1)), nth(2n, b1)) &&
      al_equal((refM.get(nth(2n, b1)) ?? null), 1n)) ? cons(nth(1n, nth(1n, r1)), tail(tail(tail(r1)))) : null));
    if (((s1 === null) || (!(pairp(tail(s1)) && pairp(tail(tail(s1))))))) {
      return null;
    } else {
      const lOut = head(s1);
      const after1 = tail(s1);
      const c2 = head(after1);
      const b2 = nth(1n, after1);
      const tail0 = tail(tail(after1));
      if ((al_eq(head(c2), sym("cmp-i")) &&
        (xaBeA64PeepCpReg(nth(1n, c2), copyM) === r) &&
        al_truthy((() => {
          const hi = nth(2n, c2);
          return (al_bool((hi >= lo)) && al_bool((hi <= 4095n)));
        })()) &&
        al_eq(head(b2), sym("bcond")))) {
        const hi = nth(2n, c2);
        const cc2 = nth(1n, b2);
        const lTgt = nth(2n, b2);
        const tail1 = xaBeA64PeepRangeSkipB(tail0, lOut);
        if ((al_equal(cc2, "le") &&
          al_truthy(xaBeA64PeepLeadingLblP(tail1, lOut)) &&
          al_truthy(xaBeA64PeepFlagsDeadBothP(tail1, lTgt, flagM)) &&
          al_truthy(xaBeA64PeepX16DeadTailP(tail1, x16OkP, 12n)))) {
          return cons(
            [sym("sub-i"), 16n, r, lo],
            cons([sym("cmp-i"), 16n, al_wrap((hi - lo))], cons([sym("bcond"), "ls", lTgt], tail1))
          );
        } else if (((al_equal(cc2, "gt") || al_equal(cc2, "g")) &&
          al_equal(lTgt, lOut) &&
          al_truthy(xaBeA64PeepFlagsDeadBothP(tail0, lOut, flagM)) &&
          al_truthy(xaBeA64PeepX16DeadTailP(tail0, x16OkP, 12n)))) {
          return cons(
            [sym("sub-i"), 16n, r, lo],
            cons([sym("cmp-i"), 16n, al_wrap((hi - lo))], cons([sym("bcond"), "hi", lOut], tail0))
          );
        } else if (((hi > lo) &&
          (al_equal(cc2, "lt") || al_equal(cc2, "l")) &&
          al_truthy(xaBeA64PeepLeadingLblP(tail1, lOut)) &&
          al_truthy(xaBeA64PeepFlagsDeadBothP(tail1, lTgt, flagM)) &&
          al_truthy(xaBeA64PeepX16DeadTailP(tail1, x16OkP, 12n)))) {
          return cons(
            [sym("sub-i"), 16n, r, lo],
            cons([sym("cmp-i"), 16n, al_wrap((hi - lo))], cons([sym("bcond"), "cc", lTgt], tail1))
          );
        } else if (((hi > lo) &&
          al_equal(cc2, "ge") &&
          al_equal(lTgt, lOut) &&
          al_truthy(xaBeA64PeepFlagsDeadBothP(tail0, lOut, flagM)) &&
          al_truthy(xaBeA64PeepX16DeadTailP(tail0, x16OkP, 12n)))) {
          return cons(
            [sym("sub-i"), 16n, r, lo],
            cons([sym("cmp-i"), 16n, al_wrap((hi - lo))], cons([sym("bcond"), "cs", lOut], tail0))
          );
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Public wrapper for signed range-check fusion with empty `copy-m`. */
export function xaBeA64PeepFoldRange(r: unknown, lo: unknown, r1: unknown, refM: unknown, flagM: unknown, x16OkP: unknown): unknown {
  return xaBeA64PeepFoldRangeCm(r, lo, r1, refM, flagM, x16OkP, null);
}

/**
 * Record/intersect forward-only incoming edge state `(copy and slot ext const tag csig mvclr)` at local label `tgt`.
 * Strip `x16`/`x17` from every register-tracked map to preserve strict intra-block scratch register discipline.
 */
export function xaBeA64PeepRecordEdge(tgt: unknown, copyM: unknown, andM: unknown, slotM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, backM: unknown, edgeM: unknown): unknown {
  if (((!al_truthy(xaBeA64PeepLocalLblP(tgt))) || backM.has(tgt))) {
    return edgeM;
  } else {
    const cm0 = (
      (copyM === null)
        ? null
        : xaBeA64PeepAlDelCopy(17n, xaBeA64PeepAlDelCopy(16n, copyM, null), null)
    );
    const am0 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(17n, xaBeA64PeepAlDelAnd(16n, andM, null), null));
    const sm0 = (
      (slotM === null)
        ? null
        : xaBeA64PeepAlDelSlotReg(17n, xaBeA64PeepAlDelSlotReg(16n, slotM, null), null)
    );
    const em0 = ((extM === null) ? null : xaBeA64PeepAlDelExt(17n, xaBeA64PeepAlDelExt(16n, extM, null), null));
    const kc0 = xaBeA64PeepAlDelKey(17n, xaBeA64PeepAlDelKey(16n, head(kt)));
    const kt0 = xaBeA64PeepAlDelKey(17n, xaBeA64PeepAlDelKey(16n, tail(kt)));
    const cs0 = xaBeA64PeepCsigKill(17n, xaBeA64PeepCsigKill(16n, cmpSig));
    if ((!edgeM.has(tgt))) {
      return mapPut(edgeM, tgt, [cm0, am0, sm0, em0, kc0, kt0, cs0, mvclrP]);
    } else {
      const prev = (edgeM.get(tgt) ?? null);
      return mapPut(edgeM, tgt, [
        xaBeA64PeepAlIsect(nth(0n, prev), cm0, null),
        xaBeA64PeepAlIsect(nth(1n, prev), am0, null),
        xaBeA64PeepAlIsect(nth(2n, prev), sm0, null),
        xaBeA64PeepAlIsect(nth(3n, prev), em0, null),
        xaBeA64PeepConstIsect(nth(4n, prev), kc0, null),
        xaBeA64PeepAlIsect(nth(5n, prev), kt0, null),
        (al_equal(nth(6n, prev), cs0) ? cs0 : null),
        (al_truthy(nth(7n, prev)) ? mvclrP : null)
      ]);
    }
  }
}

/** Derive branch-sensitive `(taken-kt . fall-kt)` for `(bcond cc tgt)` using `cmp-sig` and `and-m`. */
export function xaBeA64PeepRefineBcond(cc: unknown, cmpSig: unknown, andM: unknown, kt: unknown): unknown {
  if ((cmpSig === null)) {
    return cons(kt, kt);
  } else {
    const ci = nth(0n, cmpSig);
    const cop = head(ci);
    if ((al_eq(cop, sym("cmp-i")) && (nth(1n, ci) < 31n))) {
      const r = nth(1n, ci);
      const imm = nth(2n, ci);
      const amHit = (((imm >= 0n) && (imm <= 7n) && (!(andM === null))) ? xaBeA64PeepAlGet(r, andM) : null);
      const tagBase = (
        (pairp(amHit) &&
          al_eq(nth(1n, amHit), sym("and-bm")) &&
          al_equal(nth(2n, amHit), 0n) &&
          al_equal(nth(3n, amHit), 2n))
          ? nth(0n, amHit)
          : -1n
      );
      const eqKt0 = xaBeA64PeepKtSet(r, imm, (imm & 7n), kt);
      const eqKt = (
        (tagBase >= 0n)
          ? xaBeA64PeepKtSet(tagBase, xaBeA64PeepAlGet(tagBase, head(eqKt0)), imm, eqKt0)
          : eqKt0
      );
      const neKt = (
        ((imm === 0n) && (xaBeA64PeepAlGet(r, head(kt)) === null))
          ? xaBeA64PeepKtSet(r, sym("nz"), xaBeA64PeepAlGet(r, tail(kt)), kt)
          : kt
      );
      if ((al_equal(cc, "eq") || al_equal(cc, "e"))) {
        return cons(eqKt, neKt);
      } else if (al_equal(cc, "ne")) {
        return cons(neKt, eqKt);
      } else {
        return cons(kt, kt);
      }
    } else if ((al_eq(cop, sym("tst-bm")) &&
      (nth(1n, ci) < 31n) &&
      al_equal(nth(2n, ci), 0n) &&
      al_equal(nth(3n, ci), 2n))) {
      const r = nth(1n, ci);
      const zKt = xaBeA64PeepKtSet(r, xaBeA64PeepAlGet(r, head(kt)), 0n, kt);
      if ((al_equal(cc, "eq") || al_equal(cc, "e"))) {
        return cons(zKt, kt);
      } else if (al_equal(cc, "ne")) {
        return cons(kt, zKt);
      } else {
        return cons(kt, kt);
      }
    } else {
      return cons(kt, kt);
    }
  }
}

/**
 * Single-pass O(n) forward AArch64 peephole optimizer with forward-edge state intersection (`edge-m`),
 * branch-sensitive `const-m`/`tag-m` propagation, static branch folding, signed range-check fusion,
 * `[x28+224]` clear tracking, and `fpd-env` x29-derived alias tracking.
 * `cfg` is `(vec ref-m flag-m ret1-m back-m sv-m x16-ok-p)`.
 */
export function xaBeA64PeepRunR6(xs: unknown, cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, fpd: unknown, copyM: unknown, andM: unknown, slotM0: unknown, qslotM0: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins0 = head(xs);
    const ins = ((copyM === null) ? ins0 : xaBeA64PeepCopyProp(ins0, copyM));
    const r1 = tail(xs);
    const op = head(ins);
    const fpdHit = ((!(fpd === 0n)) ? xaBeA64PeepFpdStoreHitP(ins, fpd) : null);
    const slotM = (al_truthy(fpdHit) ? null : slotM0);
    const qslotM = (al_truthy(fpdHit) ? null : qslotM0);
    const fpd1 = ((fpdEnv === null) ? 0n : xaBeA64PeepFpdStep(ins, fpd, fpdEnv, safeSlotMin));
    switch (op) {
      case sym("lbl"):
      {
        const lbl = head(tail(ins));
        const refM = al_vec_ref(cfg, 0n);
        const backM = al_vec_ref(cfg, 3n);
        const fallP = (
          al_bool((acc === null)) ||
          al_bool((!(al_truthy((() => {
            switch (head(head(acc))) {
              case sym("b"):
              case sym("b-far"):
              case sym("ret"):
              case sym("brk"):
              case sym("br"):
              {
                return true;
              }
              default:
              {
                return null;
              }
            }
          })()))))
        );
        const acc1 = xaBeA64PeepTrimAccLbl(acc, lbl);
        if ((al_truthy(xaBeA64PeepLocalLblP(lbl)) && (!refM.has(lbl)))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc1);
        } else if ((al_truthy(xaBeA64PeepLocalLblP(lbl)) && (!backM.has(lbl)) && edgeM.has(lbl))) {
          const ec = (edgeM.get(lbl) ?? null);
          const cmIn = (al_truthy(fallP) ? xaBeA64PeepAlIsect(copyM, nth(0n, ec), null) : nth(0n, ec));
          const amIn = (al_truthy(fallP) ? xaBeA64PeepAlIsect(andM, nth(1n, ec), null) : nth(1n, ec));
          const smIn = (al_truthy(fallP) ? xaBeA64PeepAlIsect(slotM, nth(2n, ec), null) : nth(2n, ec));
          const emIn = (al_truthy(fallP) ? xaBeA64PeepAlIsect(extM, nth(3n, ec), null) : nth(3n, ec));
          const kcIn = (al_truthy(fallP) ? xaBeA64PeepConstIsect(head(kt), nth(4n, ec), null) : nth(4n, ec));
          const ktIn = (al_truthy(fallP) ? xaBeA64PeepAlIsect(tail(kt), nth(5n, ec), null) : nth(5n, ec));
          const csIn = (al_truthy(fallP) ? (al_equal(cmpSig, nth(6n, ec)) ? cmpSig : null) : nth(6n, ec));
          const mvIn = (al_truthy(fallP) ? (al_truthy(mvclrP) ? nth(7n, ec) : null) : nth(7n, ec));
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cmIn, amIn, smIn, null, emIn, cons(kcIn, ktIn), csIn, mvIn, edgeM, cons(ins, acc1));
        } else {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, edgeM, cons(ins, acc1));
        }
      }
      case sym("mov-rr"):
      {
        const d = head(tail(ins));
        const s = nth(2n, ins);
        const fmo = (
          ((d < 31n) && (s < 31n) && (!(d === 29n)) && (!(d === s)) && pairp(r1))
            ? (() => {
              const f0 = xaBeA64PeepFoldMovOp(d, s, head(r1));
              if ((!(f0 === null))) {
                return f0;
              } else {
                return xaBeA64PeepFoldMovMem(d, s, head(r1), tail(r1));
              }
            })()
            : null
        );
        const fmc = (
          ((fmo === null) && (d < 31n) && (s < 31n) && (!(d === 29n)) && (!(d === s)))
            ? xaBeA64PeepFoldMovCmpBr(d, s, r1, al_vec_ref(cfg, 2n))
            : null
        );
        if (al_equal(d, s)) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if ((!(fmo === null))) {
          return xaBeA64PeepRunR6(cons(fmo, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if ((!(fmc === null))) {
          return xaBeA64PeepRunR6(fmc, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if (((d < 31n) && (!(d === 29n)) && pairp(r1) && al_truthy(xaBeA64PeepKillsGprP(head(r1), d)))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if (((d < 31n) &&
          (s < 31n) &&
          (!(copyM === null)) &&
          al_truthy((() => {
            const c1 = xaBeA64PeepAlGet(d, copyM);
            const c2 = xaBeA64PeepAlGet(s, copyM);
            return (
              (al_bool((!(c1 === null))) && al_bool((c1 === s))) ||
              (al_bool((!(c2 === null))) && al_bool((c2 === d)))
            );
          })()))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if (((d < 31n) && (s < 31n))) {
          const cm1 = cons(cons(d, s), ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null)));
          const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
          const fpRef = al_bool((s === 29n));
          const sm1 = (al_truthy(fpRef) ? null : ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null)));
          const qsm1 = (al_truthy(fpRef) ? null : qslotM);
          const sext = ((extM === null) ? null : xaBeA64PeepAlGet(s, extM));
          const em0 = ((extM === null) ? null : xaBeA64PeepAlDelExt(d, extM, null));
          const em1 = ((sext === null) ? em0 : cons(cons(d, sext), em0));
          const sc = ((head(kt) === null) ? null : xaBeA64PeepAlGet(s, head(kt)));
          const st = ((tail(kt) === null) ? null : xaBeA64PeepAlGet(s, tail(kt)));
          const kt1 = xaBeA64PeepKtSet(d, sc, st, kt);
          const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
        } else {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, edgeM, cons(ins, acc));
        }
      }
      case sym("b"):
      {
        const tgt = head(tail(ins));
        const backM = al_vec_ref(cfg, 3n);
        if (al_truthy(xaBeA64PeepLeadingLblP(r1, tgt))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if ((pairp(acc) &&
          al_truthy((() => {
            const op0 = head(head(acc));
            return (
              (al_eq(op0, sym("bcond")) ||
                al_eq(op0, sym("cbz")) ||
                al_eq(op0, sym("cbnz")) ||
                al_eq(op0, sym("tbz")) ||
                al_eq(op0, sym("tbnz")))
                ? xaBeA64PeepLeadingLblP(r1, xaBeA64PeepBrTgt(head(acc)))
                : null
            );
          })()))) {
          const inv = xaBeA64PeepInvertBr(head(acc), tgt);
          const em1 = xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM);
          if ((!(inv === null))) {
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, em1, cons(inv, tail(acc)));
          } else {
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, em1, cons(ins, acc));
          }
        } else {
          const em1 = xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, em1, cons(ins, acc));
        }
      }
      default:
      {
        return xaBeA64PeepRunR6G2(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
      }
    }
  }
}

/**
 * Dispatch group 2 of `xa-be-a64-peep-run-r6` covering the `bcond cbz cbnz tbz tbnz` arm, split out to
 * respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g3`.
 */
// local
function xaBeA64PeepRunR6G2(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("tbz"):
    case sym("tbnz"):
    {
      const tgt = xaBeA64PeepBrTgt(ins);
      const refM = al_vec_ref(cfg, 0n);
      const flagM = al_vec_ref(cfg, 1n);
      const r1s = xaBeA64PeepSkipUnrefLbls(r1, refM);
      const backM = al_vec_ref(cfg, 3n);
      const selectEx = xaBeA64PeepFoldSelectEx(ins, r1, tgt, refM, backM, flagM, al_vec_ref(cfg, 5n));
      const stat = ((al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) ? (() => {
        const cv = ((head(kt) === null) ? null : xaBeA64PeepAlGet(nth(1n, ins), head(kt)));
        if ((cv === null)) {
          return sym("unk");
        } else if (al_equal(cv, 0n)) {
          if (al_eq(op, sym("cbz"))) {
            return true;
          } else {
            return sym("f");
          }
        } else {
          if (al_eq(op, sym("cbz"))) {
            return sym("f");
          } else {
            return true;
          }
        }
      })() : ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) ? (() => {
        const r = nth(1n, ins);
        const bit = nth(2n, ins);
        const cv = ((head(kt) === null) ? null : xaBeA64PeepAlGet(r, head(kt)));
        const tv = (((bit <= 2n) && (!(tail(kt) === null))) ? xaBeA64PeepAlGet(r, tail(kt)) : null);
        if ((numberp(cv) && ((bit <= 59n) || (bit === 63n)))) {
          const setP = ((bit === 63n) ? al_bool((cv < 0n)) : al_bool((!((cv & al_wrap((1n << (bit & 63n)))) === 0n))));
          if (al_eq(op, sym("tbnz"))) {
            if (al_truthy(setP)) {
              return true;
            } else {
              return sym("f");
            }
          } else if (al_truthy(setP)) {
            return sym("f");
          } else {
            return true;
          }
        } else if ((!(tv === null))) {
          const setP = al_bool((!((tv & al_wrap((1n << (bit & 63n)))) === 0n)));
          if (al_eq(op, sym("tbnz"))) {
            if (al_truthy(setP)) {
              return true;
            } else {
              return sym("f");
            }
          } else if (al_truthy(setP)) {
            return sym("f");
          } else {
            return true;
          }
        } else {
          return sym("unk");
        }
      })() : ((al_eq(op, sym("bcond")) && (!(cmpSig === null)) && al_eq(head(nth(0n, cmpSig)), sym("cmp-i"))) ? (() => {
        const ci = nth(0n, cmpSig);
        const r = nth(1n, ci);
        const imm = nth(2n, ci);
        const cc = nth(1n, ins);
        const cv = ((head(kt) === null) ? null : xaBeA64PeepAlGet(r, head(kt)));
        const tv = ((tail(kt) === null) ? null : xaBeA64PeepAlGet(r, tail(kt)));
        if (numberp(cv)) {
          return xaBeA64PeepEvalCmpCc(cc, cv, imm);
        } else if ((al_eq(cv, sym("nz")) && (imm === 0n) && (al_equal(cc, "eq") || al_equal(cc, "e")))) {
          return sym("f");
        } else if ((al_eq(cv, sym("nz")) && (imm === 0n) && al_equal(cc, "ne"))) {
          return true;
        } else if (((!(tv === null)) && (!((imm & 7n) === tv)) && (al_equal(cc, "eq") || al_equal(cc, "e")))) {
          return sym("f");
        } else if (((!(tv === null)) && (!((imm & 7n) === tv)) && al_equal(cc, "ne"))) {
          return true;
        } else {
          return sym("unk");
        }
      })() : sym("unk"))));
      if (al_eq(stat, sym("f"))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (al_eq(stat, true)) {
        return xaBeA64PeepRunR6(cons([sym("b"), tgt], r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((!(selectEx === null))) {
        return xaBeA64PeepRunR6(xaAppendFast(head(selectEx), tail(selectEx)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (al_truthy(xaBeA64PeepLeadingLblP(r1, tgt))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((pairp(r1s) &&
        al_eq(head(head(r1s)), sym("b")) &&
        al_truthy(xaBeA64PeepLeadingLblP(tail(r1s), tgt)))) {
        const tgt2 = nth(1n, head(r1s));
        const inv = xaBeA64PeepInvertBr(ins, tgt2);
        if ((!(inv === null))) {
          if (al_truthy(xaBeA64PeepLeadingLblP(tail(r1s), tgt2))) {
            return xaBeA64PeepRunR6(tail(r1s), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else {
            return xaBeA64PeepRunR6(cons(inv, tail(r1s)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          }
        } else {
          const em1 = xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, em1, cons(ins, acc));
        }
      } else {
        const refPr = (al_eq(op, sym("cbz")) ? (() => {
          const r = nth(1n, ins);
          return cons(
            xaBeA64PeepKtSet(r, 0n, 0n, kt),
            (
              (xaBeA64PeepAlGet(r, head(kt)) === null)
                ? xaBeA64PeepKtSet(r, sym("nz"), xaBeA64PeepAlGet(r, tail(kt)), kt)
                : kt
            )
          );
        })() : (al_eq(op, sym("cbnz")) ? (() => {
          const r = nth(1n, ins);
          return cons(
            (
              (xaBeA64PeepAlGet(r, head(kt)) === null)
                ? xaBeA64PeepKtSet(r, sym("nz"), xaBeA64PeepAlGet(r, tail(kt)), kt)
                : kt
            ),
            xaBeA64PeepKtSet(r, 0n, 0n, kt)
          );
        })() : (al_eq(op, sym("bcond")) ? xaBeA64PeepRefineBcond(nth(1n, ins), cmpSig, andM, kt) : cons(kt, kt))));
        const em1 = xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, head(refPr), cmpSig, mvclrP, backM, edgeM);
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, tail(refPr), cmpSig, mvclrP, em1, cons(ins, acc));
      }
    }
    default:
    {
      return xaBeA64PeepRunR6G3(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
    }
  }
}

/**
 * Dispatch group 3 of `xa-be-a64-peep-run-r6` covering the `cmp-i` through `cmp-r tst-r cmp-r-lsl cmp-r-lsr cmp-r...` arms, split out to
 * respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g4`.
 */
// local
function xaBeA64PeepRunR6G3(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("cmp-i"):
    {
      const r = head(tail(ins));
      const imm = nth(2n, ins);
      const flagM = al_vec_ref(cfg, 1n);
      const nextBcond = (pairp(r1) && al_eq(head(head(r1)), sym("bcond")));
      const stBr = (
        (al_truthy(nextBcond) && (r < 31n) && ((!(head(kt) === null)) || (!(tail(kt) === null))))
          ? (() => {
            const cv = ((head(kt) === null) ? null : xaBeA64PeepAlGet(r, head(kt)));
            const tv = ((tail(kt) === null) ? null : xaBeA64PeepAlGet(r, tail(kt)));
            if (((!(cv === null)) || (!(tv === null)))) {
              const cc1 = nth(1n, head(r1));
              const raw = (numberp(cv) ? xaBeA64PeepEvalCmpCc(cc1, cv, imm) : ((al_eq(cv, sym("nz")) && (imm === 0n) && (al_equal(cc1, "eq") || al_equal(cc1, "e"))) ? sym("f") : ((al_eq(cv, sym("nz")) && (imm === 0n) && al_equal(cc1, "ne")) ? true : (((!(tv === null)) && (!((imm & 7n) === tv)) && (al_equal(cc1, "eq") || al_equal(cc1, "e"))) ? sym("f") : (((!(tv === null)) && (!((imm & 7n) === tv)) && al_equal(cc1, "ne")) ? true : sym("unk"))))));
              if ((al_eq(raw, sym("f")) && al_truthy(xaBeA64PeepFlagsDeadNextP(tail(r1), flagM, 16n)))) {
                return sym("f");
              } else if ((al_eq(raw, true) &&
                al_truthy((() => {
                  const btgt = nth(2n, head(r1));
                  return (al_bool((!al_truthy(xaBeA64PeepLocalLblP(btgt)))) || al_bool(flagM.has(btgt)));
                })()))) {
                return true;
              } else {
                return sym("unk");
              }
            } else {
              return sym("unk");
            }
          })()
          : sym("unk")
      );
      const rng = (
        (al_truthy(nextBcond) && al_eq(stBr, sym("unk")))
          ? xaBeA64PeepFoldRangeCm(r, imm, r1, al_vec_ref(cfg, 0n), flagM, al_vec_ref(cfg, 5n), copyM)
          : null
      );
      if (al_eq(stBr, sym("f"))) {
        return xaBeA64PeepRunR6(tail(r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (al_eq(stBr, true)) {
        return xaBeA64PeepRunR6(cons([sym("b"), nth(2n, head(r1))], tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((!(rng === null))) {
        return xaBeA64PeepRunR6(rng, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((al_equal(imm, 0n) &&
        (r < 31n) &&
        pairp(r1) &&
        al_eq(head(head(r1)), sym("bcond")) &&
        al_truthy((() => {
          const cc1 = nth(1n, head(r1));
          return (
            al_equal(cc1, "eq") ||
            (
              al_equal(cc1, "e") ||
              (
                al_equal(cc1, "ne") ||
                (
                  al_equal(cc1, "lt") ||
                  (
                    al_equal(cc1, "l") ||
                    (
                      al_equal(cc1, "ge") ||
                      (
                        al_equal(cc1, "ls") ||
                        (
                          al_equal(cc1, "be") ||
                          (
                            al_equal(cc1, "hi") ||
                            (
                              al_equal(cc1, "a") ||
                              (
                                al_equal(cc1, "cc") ||
                                (
                                  al_equal(cc1, "lo") ||
                                  (al_equal(cc1, "b") || (al_equal(cc1, "cs") || (al_equal(cc1, "hs") || al_equal(cc1, "ae"))))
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
        })()))) {
        const cc1 = nth(1n, head(r1));
        const tgt1 = nth(2n, head(r1));
        if ((al_equal(cc1, "cc") || al_equal(cc1, "lo") || al_equal(cc1, "b"))) {
          if (al_truthy(xaBeA64PeepFlagsDeadNextP(tail(r1), flagM, 16n))) {
            return xaBeA64PeepRunR6(tail(r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else {
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, r, -1n], mvclrP, edgeM, cons(ins, acc));
          }
        } else if ((al_equal(cc1, "cs") || al_equal(cc1, "hs") || al_equal(cc1, "ae"))) {
          if (((!al_truthy(xaBeA64PeepLocalLblP(tgt1))) || flagM.has(tgt1))) {
            return xaBeA64PeepRunR6(cons([sym("b"), tgt1], tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else {
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, r, -1n], mvclrP, edgeM, cons(ins, acc));
          }
        } else if (al_truthy(xaBeA64PeepFlagsDeadBothP(tail(r1), tgt1, flagM))) {
          const br1 = ((al_equal(cc1, "eq") || al_equal(cc1, "e") || al_equal(cc1, "ls") || al_equal(cc1, "be")) ? [sym("cbz"), r, tgt1] : ((al_equal(cc1, "ne") || al_equal(cc1, "hi") || al_equal(cc1, "a")) ? [sym("cbnz"), r, tgt1] : ((al_equal(cc1, "lt") || al_equal(cc1, "l")) ? [sym("tbnz"), r, 63n, tgt1] : [sym("tbz"), r, 63n, tgt1])));
          return xaBeA64PeepRunR6(cons(br1, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, r, -1n], mvclrP, edgeM, cons(ins, acc));
        }
      } else if (((!(cmpSig === null)) && al_equal(nth(0n, cmpSig), ins))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, r, -1n], mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("tst-bm"):
    {
      if ((al_equal(nth(3n, ins), 0n) &&
        (head(tail(ins)) < 31n) &&
        pairp(r1) &&
        al_eq(head(head(r1)), sym("bcond")) &&
        (al_equal(nth(1n, head(r1)), "eq") || al_equal(nth(1n, head(r1)), "ne")) &&
        al_truthy(xaBeA64PeepFlagsDeadBothP(tail(r1), nth(2n, head(r1)), al_vec_ref(cfg, 1n))))) {
        const tb = [
          (al_equal(nth(1n, head(r1)), "eq") ? sym("tbz") : sym("tbnz")),
          nth(1n, ins),
          (al_wrap((64n - nth(2n, ins))) & 63n),
          nth(2n, head(r1))
        ];
        return xaBeA64PeepRunR6(cons(tb, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (((!(cmpSig === null)) && al_equal(nth(0n, cmpSig), ins))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, nth(1n, ins), -1n], mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("tst-bm0"):
    {
      if (((!(cmpSig === null)) && al_equal(nth(0n, cmpSig), ins))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, nth(1n, ins), -1n], mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("cmp-r"):
    case sym("tst-r"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    {
      if (((!(cmpSig === null)) && al_equal(nth(0n, cmpSig), ins))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, [ins, nth(1n, ins), nth(2n, ins)], mvclrP, edgeM, cons(ins, acc));
      }
    }
    default:
    {
      return xaBeA64PeepRunR6G4(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
    }
  }
}

/**
 * Dispatch group 4 of `xa-be-a64-peep-run-r6` covering the `add-i sub-i` through `ubfm sbfm` arms, split out to
 * respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g5`.
 */
// local
function xaBeA64PeepRunR6G4(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("add-i"):
    case sym("sub-i"):
    {
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      if ((al_equal(nth(1n, ins), nth(2n, ins)) && al_equal(nth(3n, ins), 0n))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const aa = (pairp(r1) ? xaBeA64PeepFoldAddAdd(ins, head(r1)) : null);
        if (al_eq(aa, sym("nop"))) {
          return xaBeA64PeepRunR6(tail(r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if ((!(aa === null))) {
          return xaBeA64PeepRunR6(cons(aa, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const folded = (pairp(r1) ? xaBeA64PeepFoldAddLoad(ins, head(r1)) : null);
          if ((!(folded === null))) {
            return xaBeA64PeepRunR6(cons(folded, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else {
            const d = nth(1n, ins);
            const rn = nth(2n, ins);
            const imm = nth(3n, ins);
            const sig = (((d < 31n) && (rn < 31n) && (!(d === rn)) && (!(rn === 29n))) ? [rn, op, imm] : null);
            const cur = (((sig === null) || (andM === null)) ? null : xaBeA64PeepAlGet(d, andM));
            if (((!(sig === null)) && al_equal(cur, sig))) {
              return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
            } else {
              const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
              const am0 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
              const am1 = ((sig === null) ? am0 : cons(cons(d, sig), am0));
              const em1 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
              const fpRef = al_equal(rn, 29n);
              const sm1 = (al_truthy(fpRef) ? null : (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM));
              const qsm1 = (al_truthy(fpRef) ? null : qslotM);
              const kt1 = xaBeA64PeepKtKill(d, kt);
              const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
              return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
            }
          }
        }
      }
    }
    case sym("ubfm"):
    case sym("sbfm"):
    {
      const d = nth(1n, ins);
      const rn = nth(2n, ins);
      const immr = nth(3n, ins);
      const imms = nth(4n, ins);
      const isLsl = (al_eq(op, sym("ubfm")) && (al_bool((immr >= 1n)) && al_bool((imms === al_wrap((immr - 1n))))));
      const lslK = (al_truthy(isLsl) ? al_wrap((64n - immr)) : 0n);
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      const shAlu = (((retgt === null) && pairp(r1)) ? xaBeA64PeepFoldShiftAluEx(ins, head(r1), tail(r1)) : null);
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (((immr === 0n) &&
        (d < 31n) &&
        (rn < 31n) &&
        (!(extM === null)) &&
        al_truthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), al_eq(op, sym("sbfm")), imms)))) {
        if ((d === rn)) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          return xaBeA64PeepRunR6(cons([sym("mov-rr"), d, rn], r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        }
      } else if ((al_truthy(isLsl) &&
        (d < 31n) &&
        (rn < 31n) &&
        pairp(r1) &&
        al_eq(head(head(r1)), sym("and-bm")) &&
        (nth(1n, head(r1)) < 31n) &&
        al_equal(nth(2n, head(r1)), d) &&
        (nth(3n, head(r1)) >= 1n) &&
        (nth(4n, head(r1)) === al_wrap((nth(3n, head(r1)) - 1n))) &&
        (al_wrap((64n - nth(3n, head(r1)))) <= lslK))) {
        const d2 = nth(1n, head(r1));
        return xaBeA64PeepRunR6((al_equal(d2, d) ? cons(ins, tail(r1)) : cons(ins, cons([sym("mov-rr"), d2, d], tail(r1)))), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((al_truthy(isLsl) &&
        (d < 31n) &&
        (rn < 31n) &&
        pairp(r1) &&
        (al_eq(head(head(r1)), sym("sbfm")) || al_eq(head(head(r1)), sym("ubfm"))) &&
        al_equal(nth(1n, head(r1)), d) &&
        al_equal(nth(2n, head(r1)), d) &&
        (nth(3n, head(r1)) >= lslK) &&
        al_equal(nth(4n, head(r1)), 63n))) {
        return xaBeA64PeepRunR6(cons([head(head(r1)), d, rn, al_wrap((nth(3n, head(r1)) - lslK)), al_wrap((63n - lslK))], tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((al_eq(op, sym("sbfm")) &&
        (imms === 63n) &&
        (d < 31n) &&
        (rn < 31n) &&
        pairp(r1) &&
        al_eq(head(head(r1)), sym("sbfm")) &&
        al_equal(nth(1n, head(r1)), d) &&
        al_equal(nth(2n, head(r1)), d) &&
        al_equal(nth(3n, head(r1)), 0n) &&
        (al_wrap((immr + nth(4n, head(r1)))) <= 63n))) {
        return xaBeA64PeepRunR6(cons([sym("sbfm"), d, rn, immr, al_wrap((immr + nth(4n, head(r1))))], tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if (((al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))) &&
        (imms === 63n) &&
        (d < 31n) &&
        (rn < 31n) &&
        pairp(r1) &&
        al_eq(head(head(r1)), sym("and-bm")) &&
        al_equal(nth(1n, head(r1)), d) &&
        al_equal(nth(2n, head(r1)), d) &&
        al_equal(nth(3n, head(r1)), 0n) &&
        (al_wrap((immr + nth(4n, head(r1)))) <= 63n))) {
        return xaBeA64PeepRunR6(cons([sym("ubfm"), d, rn, immr, al_wrap((immr + nth(4n, head(r1))))], tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((!(shAlu === null))) {
        return xaBeA64PeepRunR6(cons(shAlu, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
        const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
        const sm1 = (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM);
        const em0 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
        const em1 = (
          ((immr === 0n) && (d < 31n))
            ? cons(cons(d, cons((al_eq(op, sym("sbfm")) ? sym("sext") : sym("zext")), imms)), em0)
            : em0
        );
        const kt1 = (
          (al_truthy(isLsl) && (lslK >= 3n))
            ? xaBeA64PeepKtSet(d, null, 0n, kt)
            : xaBeA64PeepKtKill(d, kt)
        );
        const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
      }
    }
    default:
    {
      return xaBeA64PeepRunR6G5(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
    }
  }
}

/**
 * Dispatch group 5 of `xa-be-a64-peep-run-r6` covering the `and-bm and-bm0` through `cmp-sp cmp-r-asr63 ccmp-i fcmp-d fcmp-s` arms, split out to
 * respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g6`.
 */
// local
function xaBeA64PeepRunR6G5(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("and-bm"):
    case sym("and-bm0"):
    {
      const d = nth(1n, ins);
      const rn = nth(2n, ins);
      const immr = nth(3n, ins);
      const imms = nth(4n, ins);
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((al_eq(op, sym("and-bm")) &&
        (immr === 0n) &&
        (d < 31n) &&
        (rn < 31n) &&
        (!(extM === null)) &&
        al_truthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), null, imms)))) {
        if ((d === rn)) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          return xaBeA64PeepRunR6(cons([sym("mov-rr"), d, rn], r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        }
      } else if (((d < 31n) && (rn < 31n))) {
        const sig = [rn, op, immr, imms];
        const cur = ((andM === null) ? null : xaBeA64PeepAlGet(d, andM));
        if (al_equal(cur, sig)) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null));
          const am0 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
          const am1 = ((d === rn) ? am0 : cons(cons(d, sig), am0));
          const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null));
          const em0 = ((extM === null) ? null : xaBeA64PeepAlDelExt(d, extM, null));
          const em1 = (
            (al_eq(op, sym("and-bm")) && (immr === 0n))
              ? cons(cons(d, cons(sym("zext"), imms)), em0)
              : em0
          );
          const rt = (
            (al_eq(op, sym("and-bm")) && (immr === 0n) && (imms === 2n) && (!(tail(kt) === null)))
              ? xaBeA64PeepAlGet(rn, tail(kt))
              : null
          );
          const kt1 = ((!(rt === null)) ? xaBeA64PeepKtSet(d, rt, rt, kt) : xaBeA64PeepKtKill(d, kt));
          const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
        }
      } else if ((d < 31n)) {
        const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
        const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null));
        const em0 = ((extM === null) ? null : xaBeA64PeepAlDelExt(d, extM, null));
        const em1 = (
          (al_eq(op, sym("and-bm")) && (immr === 0n))
            ? cons(cons(d, cons(sym("zext"), imms)), em0)
            : em0
        );
        const kt1 = xaBeA64PeepKtKill(d, kt);
        const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("mul"):
    {
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      const ma = (((retgt === null) && pairp(r1)) ? xaBeA64PeepFoldMulAdd(ins, head(r1)) : null);
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else if ((!(ma === null))) {
        return xaBeA64PeepRunR6(cons(ma, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const d = nth(1n, ins);
        const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
        const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
        const sm1 = (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM);
        const em1 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
        const kt1 = xaBeA64PeepKtKill(d, kt);
        const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("ldur-x"):
    {
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const rt = nth(1n, ins);
        const rn = nth(2n, ins);
        const off = nth(3n, ins);
        if ((al_equal(rn, 29n) && (rt < 31n) && (off < 0n) && (off >= safeSlotMin))) {
          const cached = ((slotM === null) ? null : xaBeA64PeepAlGet(off, slotM));
          if (((!(cached === null)) && (cached === rt))) {
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else if ((!(cached === null))) {
            return xaBeA64PeepRunR6(cons([sym("mov-rr"), rt, cached], r1), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
          } else {
            const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(rt, copyM, null));
            const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(rt, andM, null));
            const sm0 = (
              (slotM === null)
                ? null
                : xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, slotM, null), null)
            );
            const sm1 = ((rt === 29n) ? sm0 : cons(cons(off, rt), sm0));
            const em1 = ((extM === null) ? null : xaBeA64PeepAlDelExt(rt, extM, null));
            const kt1 = xaBeA64PeepKtKill(rt, kt);
            const cs1 = xaBeA64PeepCsigKill(rt, cmpSig);
            return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
          }
        } else {
          const cm1 = (((rt < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(rt, copyM, null) : copyM);
          const am1 = (((rt < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(rt, andM, null) : andM);
          const sm1 = (((rt < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(rt, slotM, null) : slotM);
          const em1 = (((rt < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(rt, extM, null) : extM);
          const kt1 = xaBeA64PeepKtKill(rt, kt);
          const cs1 = xaBeA64PeepCsigKill(rt, cmpSig);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
        }
      }
    }
    case sym("stur-x"):
    {
      const rt = nth(1n, ins);
      const rn = nth(2n, ins);
      const off = nth(3n, ins);
      if ((!(al_equal(rn, 29n)))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      } else if (((off < 0n) && (off >= safeSlotMin))) {
        const cached = ((slotM === null) ? null : xaBeA64PeepAlGet(off, slotM));
        if (((rt < 31n) && (!(cached === null)) && (cached === rt))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const sm0 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotOverlap(off, 8n, slotM, null));
          const sm1 = (((rt < 31n) && (!(rt === 29n))) ? cons(cons(off, rt), sm0) : sm0);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, sm1, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
        }
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("ldur-q"):
    {
      const rt = nth(1n, ins);
      const rn = nth(2n, ins);
      const off = nth(3n, ins);
      if ((al_equal(rn, 29n) && (off < 0n) && (off >= safeSlotMin))) {
        const cached = ((qslotM === null) ? null : xaBeA64PeepAlGet(off, qslotM));
        if (((!(cached === null)) && (cached === rt))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else if ((!(cached === null))) {
          const qsm1 = xaBeA64PeepAlDelSlotReg(rt, qslotM, null);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons([sym("v-mov"), rt, cached], acc));
        } else {
          const qsm0 = (
            (qslotM === null)
              ? null
              : xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, qslotM, null), null)
          );
          const qsm1 = cons(cons(off, rt), qsm0);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
        }
      } else {
        const qsm1 = ((qslotM === null) ? null : xaBeA64PeepAlDelSlotReg(rt, qslotM, null));
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("stur-q"):
    {
      const rt = nth(1n, ins);
      const rn = nth(2n, ins);
      const off = nth(3n, ins);
      if ((!(al_equal(rn, 29n)))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      } else if (((off < 0n) && (off >= safeSlotMin))) {
        const cached = ((qslotM === null) ? null : xaBeA64PeepAlGet(off, qslotM));
        if (((!(cached === null)) && (cached === rt))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const qsm0 = ((qslotM === null) ? null : xaBeA64PeepAlDelSlotOverlap(off, 16n, qslotM, null));
          const qsm1 = cons(cons(off, rt), qsm0);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
        }
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("cmp-sp"):
    case sym("cmp-r-asr63"):
    case sym("ccmp-i"):
    case sym("fcmp-d"):
    case sym("fcmp-s"):
    {
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, null, mvclrP, edgeM, cons(ins, acc));
    }
    default:
    {
      return xaBeA64PeepRunR6G6(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
    }
  }
}

/**
 * Dispatch group 6 of `xa-be-a64-peep-run-r6` covering the `bcond-far cbz-far cbnz-far tbz-far tb...` through `add-r add-r-lsl` arms, split out to
 * respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g7`.
 */
// local
function xaBeA64PeepRunR6G6(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("bcond-far"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    {
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
    }
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("fadd-d"):
    case sym("fsub-d"):
    case sym("fmul-d"):
    case sym("fdiv-d"):
    case sym("fsqrt-d"):
    case sym("fmadd-d"):
    case sym("fmsub-d"):
    case sym("fcsel-d"):
    case sym("fmov-dd"):
    case sym("fmov-dx"):
    case sym("scvtf-dx"):
    case sym("fadd-s"):
    case sym("fsub-s"):
    case sym("fmul-s"):
    case sym("fdiv-s"):
    case sym("fsqrt-s"):
    case sym("fmadd-s"):
    case sym("fmsub-s"):
    case sym("fcvt-ds"):
    case sym("fcvt-sd"):
    case sym("fmov-ss"):
    case sym("fmov-sx"):
    case sym("fcvt-sh"):
    case sym("fcvt-hs"):
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-movi0"):
    case sym("fmov-di"):
    case sym("v-rev32"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su0"):
    case sym("v-sha256su1"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-saddlp-s4"):
    {
      const qsm1 = ((qslotM === null) ? null : xaBeA64PeepAlDelSlotReg(nth(1n, ins), qslotM, null));
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
    }
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fsqrt"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-eor"):
    case sym("v-bsl"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-gpr"):
    case sym("v-dup-elt"):
    {
      const qsm1 = ((qslotM === null) ? null : xaBeA64PeepAlDelSlotReg(nth(2n, ins), qslotM, null));
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
    }
    case sym("ldp-d-off"):
    case sym("ldp-q-off"):
    {
      const qsm0 = ((qslotM === null) ? null : xaBeA64PeepAlDelSlotReg(nth(1n, ins), qslotM, null));
      const qsm1 = ((qsm0 === null) ? null : xaBeA64PeepAlDelSlotReg(nth(2n, ins), qsm0, null));
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qsm1, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
    }
    case sym("ldp-off"):
    {
      const r0 = nth(1n, ins);
      const r2 = nth(2n, ins);
      const cm0 = (((r0 < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(r0, copyM, null) : copyM);
      const cm1 = (((r2 < 31n) && (!(cm0 === null))) ? xaBeA64PeepAlDelCopy(r2, cm0, null) : cm0);
      const am0 = (((r0 < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(r0, andM, null) : andM);
      const am1 = (((r2 < 31n) && (!(am0 === null))) ? xaBeA64PeepAlDelAnd(r2, am0, null) : am0);
      const sm0 = (((r0 < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(r0, slotM, null) : slotM);
      const sm1 = (((r2 < 31n) && (!(sm0 === null))) ? xaBeA64PeepAlDelSlotReg(r2, sm0, null) : sm0);
      const em0 = (((r0 < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(r0, extM, null) : extM);
      const em1 = (((r2 < 31n) && (!(em0 === null))) ? xaBeA64PeepAlDelExt(r2, em0, null) : em0);
      const kt1 = xaBeA64PeepKtKill(r2, xaBeA64PeepKtKill(r0, kt));
      const cs1 = xaBeA64PeepCsigKill(r2, xaBeA64PeepCsigKill(r0, cmpSig));
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
    }
    case sym("adr-str-x"):
    {
      const d = nth(2n, ins);
      const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
      const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
      const sm1 = (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM);
      const em1 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
      const kt1 = xaBeA64PeepKtKill(d, kt);
      const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, null, edgeM, cons(ins, acc));
    }
    case sym("str-x"):
    {
      const rt = nth(1n, ins);
      const rn = nth(2n, ins);
      const off = nth(3n, ins);
      if ((al_equal(rt, 31n) && al_equal(rn, 28n) && al_equal(off, 224n))) {
        if (al_truthy(mvclrP)) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, true, edgeM, acc);
        } else {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, true, edgeM, cons(ins, acc));
        }
      } else if (al_equal(rn, 29n)) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      }
    }
    case sym("str-w"):
    case sym("stur-w"):
    case sym("str-h"):
    case sym("stur-h"):
    case sym("str-b"):
    case sym("stur-b"):
    case sym("str-d"):
    case sym("stur-d"):
    case sym("str-s"):
    case sym("stur-s"):
    case sym("str-q"):
    {
      if ((!(al_equal(nth(2n, ins), 29n)))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("str-rx"):
    case sym("str-rw"):
    case sym("str-rh"):
    case sym("str-rb"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    {
      if ((al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      }
    }
    case sym("stp-off"):
    case sym("stp-d-off"):
    case sym("stp-q-off"):
    {
      if ((!(al_equal(nth(3n, ins), 29n)))) {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, null, edgeM, cons(ins, acc));
      } else {
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, null, null, extM, kt, cmpSig, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("movz"):
    case sym("movn"):
    {
      const retgt = xaBeA64PeepTryRetarget(ins, r1);
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const d = nth(1n, ins);
        const imm = nth(2n, ins);
        const hw = nth(3n, ins);
        const cval = ((hw === 0n) ? (al_eq(op, sym("movz")) ? imm : al_wrap((-1n - imm))) : null);
        const hasMovk = (pairp(r1) && (al_eq(head(head(r1)), sym("movk")) && al_equal(nth(1n, head(r1)), d)));
        const curC = (
          ((!al_truthy(hasMovk)) && (!(cval === null)) && (d < 31n) && (!(head(kt) === null)))
            ? xaBeA64PeepAlGet(d, head(kt))
            : null
        );
        const sig = (((d < 31n) && (!(d === 29n))) ? [-1n, op, imm, hw] : null);
        const cur = (((sig === null) || (andM === null)) ? null : xaBeA64PeepAlGet(d, andM));
        if ((((!(sig === null)) && al_equal(cur, sig)) ||
          ((!al_truthy(hasMovk)) && (!(cval === null)) && numberp(curC) && (curC === cval)))) {
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
          const am0 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
          const am1 = ((sig === null) ? am0 : cons(cons(d, sig), am0));
          const sm1 = (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM);
          const em0 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
          const mext = (
            (d < 31n)
              ? (al_eq(op, sym("movz")) ? xaBeA64PeepMovzExt(imm, hw) : xaBeA64PeepMovnExt(imm, hw))
              : null
          );
          const em1 = ((mext === null) ? em0 : cons(cons(d, mext), em0));
          const kt1 = (
            ((!al_truthy(hasMovk)) && (!(cval === null)))
              ? xaBeA64PeepKtSet(d, cval, (cval & 7n), kt)
              : xaBeA64PeepKtKill(d, kt)
          );
          const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qslotM, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
        }
      }
    }
    case sym("add-r"):
    case sym("add-r-lsl"):
    {
      const rx = (pairp(r1) ? xaBeA64PeepFoldAddrRx(ins, head(r1), tail(r1)) : null);
      if ((!(rx === null))) {
        return xaBeA64PeepRunR6(cons(rx, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const retgt = xaBeA64PeepTryRetarget(ins, r1);
        if ((!(retgt === null))) {
          return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
        } else {
          const d = nth(1n, ins);
          const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
          const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
          const fpRef = (al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n));
          const sm1 = (al_truthy(fpRef) ? null : (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM));
          const qsm1 = (al_truthy(fpRef) ? null : qslotM);
          const em1 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
          const kt1 = xaBeA64PeepKtKill(d, kt);
          const cs1 = xaBeA64PeepCsigKill(d, cmpSig);
          return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
        }
      }
    }
    default:
    {
      return xaBeA64PeepRunR6G7(cfg, safeSlotMin, fpdEnv, copyM, andM, extM, kt, cmpSig, mvclrP, edgeM, acc, ins, r1, op, slotM, qslotM, fpd1);
    }
  }
}

/**
 * Dispatch group 7 of `xa-be-a64-peep-run-r6` covering the `movk add-i12 sub-i12 adds-i subs-i ad...` through `bl` arms, split out to
 * respect the function size cap; it also holds the original fallback.
 */
// local
function xaBeA64PeepRunR6G7(cfg: unknown, safeSlotMin: unknown, fpdEnv: unknown, copyM: unknown, andM: unknown, extM: unknown, kt: unknown, cmpSig: unknown, mvclrP: unknown, edgeM: unknown, acc: unknown, ins: unknown, r1: unknown, op: unknown, slotM: unknown, qslotM: unknown, fpd1: unknown): unknown {
  switch (op) {
    case sym("movk"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("madd"):
    case sym("msub"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("rbit"):
    case sym("clz"):
    case sym("rev"):
    case sym("rev32"):
    case sym("neg-r"):
    case sym("mvn-r"):
    case sym("cset"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    case sym("ldr-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    {
      const retgt = (al_eq(op, sym("movk")) ? null : xaBeA64PeepTryRetarget(ins, r1));
      if ((!(retgt === null))) {
        return xaBeA64PeepRunR6(cons(retgt, tail(r1)), cfg, safeSlotMin, fpdEnv, fpd1, copyM, andM, slotM, qslotM, extM, kt, cmpSig, mvclrP, edgeM, acc);
      } else {
        const d = nth(1n, ins);
        const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
        const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
        const fpRef = al_or(
          (
            al_truthy((() => {
              switch (op) {
                case sym("add-i12"):
                case sym("sub-i12"):
                case sym("adds-i"):
                case sym("subs-i"):
                case sym("adds-i12"):
                case sym("subs-i12"):
                case sym("sub-r"):
                case sym("adds-r"):
                case sym("subs-r"):
                case sym("add-r-lsr"):
                case sym("add-r-asr"):
                case sym("sub-r-lsl"):
                case sym("sub-r-lsr"):
                case sym("sub-r-asr"):
                {
                  return true;
                }
                default:
                {
                  return null;
                }
              }
            })())
              ? al_equal(nth(2n, ins), 29n)
              : null
          ),
          () => (
            al_truthy((() => {
              switch (op) {
                case sym("adds-r"):
                case sym("subs-r"):
                case sym("add-r-lsr"):
                case sym("add-r-asr"):
                case sym("sub-r-lsl"):
                case sym("sub-r-lsr"):
                case sym("sub-r-asr"):
                {
                  return true;
                }
                default:
                {
                  return null;
                }
              }
            })())
              ? al_equal(nth(3n, ins), 29n)
              : null
          )
        );
        const sm1 = (al_truthy(fpRef) ? null : (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM));
        const qsm1 = (al_truthy(fpRef) ? null : qslotM);
        const em0 = (((d < 31n) && (!(extM === null))) ? xaBeA64PeepAlDelExt(d, extM, null) : extM);
        const oext = ((!(d < 31n)) ? null : (al_eq(op, sym("csel")) ? xaBeA64PeepJoinExt(xaBeA64PeepRegExt(nth(2n, ins), extM), xaBeA64PeepRegExt(nth(3n, ins), extM)) : xaBeA64PeepOpExt(op)));
        const em1 = ((oext === null) ? em0 : cons(cons(d, oext), em0));
        const kt1 = xaBeA64PeepKtKill(d, kt);
        const cs1 = (al_truthy(xaBeA64PeepFlagSinkP(op)) ? null : xaBeA64PeepCsigKill(d, cmpSig));
        return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclrP, edgeM, cons(ins, acc));
      }
    }
    case sym("bl"):
    {
      const tgt = head(tail(ins));
      const svM = al_vec_ref(cfg, 4n);
      const mv1 = al_or(
        xaBeA64PeepRtSvP(tgt),
        () => (al_bool((!(svM === null))) && (al_bool((!(al_eq(svM, true)))) && al_bool(svM.has(tgt))))
      );
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, xaBeA64PeepKtBl(kt), null, mv1, edgeM, cons(ins, acc));
    }
    default:
    {
      return xaBeA64PeepRunR6(r1, cfg, safeSlotMin, fpdEnv, fpd1, null, null, null, null, null, cons(null, null), null, null, edgeM, cons(ins, acc));
    }
  }
}

/** Single-pass O(n) local peephole optimizer core wrapper delegating to `xa-be-a64-peep-run-r6`. */
export function xaBeA64PeepRunLoop(xs: unknown, refM: unknown, flagM: unknown, ret1M: unknown, safeSlotMin: unknown, hasJtblP: unknown, fpdEnv: unknown, fpd: unknown, copyM: unknown, andM: unknown, slotM0: unknown, qslotM0: unknown, extM: unknown, cmpSig: unknown, mvclrP: unknown, acc: unknown): unknown {
  return xaBeA64PeepRunR6(xs, [
    refM,
    flagM,
    ret1M,
    new Map(),
    (al_eq(hasJtblP, true) ? null : hasJtblP),
    al_bool((!(al_truthy(xaBeA64PeepX16UeP(xs, null)))))
  ], safeSlotMin, fpdEnv, fpd, copyM, andM, slotM0, qslotM0, extM, cons(null, null), cmpSig, mvclrP, new Map(), acc);
}

/**
 * Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, extensions, and NZCV cmp-sig.
 * With slot forwarding on (`safe-slot-min < 0`) a pre-scan fixes which registers may hold x29-derived addresses at each label.
 */
export function xaBeA64PeepRun(xs: unknown, info: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, qslotM: unknown, extM: unknown, cmpSig: unknown, acc: unknown): unknown {
  return xaBeA64PeepRunR6(xs, [
    nth(0n, info),
    nth(1n, info),
    nth(2n, info),
    new Map(),
    null,
    al_bool((!(al_truthy(xaBeA64PeepX16UeP(xs, null)))))
  ], safeSlotMin, xaBeA64PeepFpdEnv(xs, safeSlotMin), 0n, copyM, andM, slotM, qslotM, extM, cons(null, null), cmpSig, null, new Map(), acc);
}

/** Convert GPR index `0..28` to its 29-bit fixnum liveness bitmask (returns 0 for `x29`/`x30`/`x31`). */
export function xaBeA64PeepGbit(r: bigint): bigint {
  if (((r >= 0n) && (r <= 28n))) {
    return al_wrap((1n << (r & 63n)));
  } else {
    return 0n;
  }
}

/** Check whether string `s` begins with ASCII prefix `pfx` without allocating substrings. */
export function xaBeA64StrPfxLoop(s: unknown, pfx: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) === al_at(pfx, i))) {
    return xaBeA64StrPfxLoop(s, pfx, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Fast zero-alloc string prefix check used to identify 8-byte-aligned static data symbols. */
export function xaBeA64StrPfxP(s: unknown, pfx: unknown): unknown {
  const np = al_len(pfx);
  return ((al_len(s) >= np) ? xaBeA64StrPfxLoop(s, pfx, 0n, np) : null);
}

/**
 * Identify static `.data` labels guaranteed 8-byte aligned so `adr-lbl + ldr/str/add` can fuse safely.
 * Uses exact names for `rt_*` globals (never prefix-matching code labels like `rt_gc_run` or `rt_cli_file_arg`).
 */
export function xaBeA64PeepAligned8LblP(lbl: unknown): unknown {
  if ((!stringp(lbl))) {
    return null;
  } else {
    const n = al_len(lbl);
    if ((n < 3n)) {
      return null;
    } else {
      switch (al_at(lbl, 0n)) {
        case 120n:
        {
          switch (al_at(lbl, 1n)) {
            case 115n:
            {
              return al_or(xaBeA64StrPfxP(lbl, "xsym_"), () => xaBeA64StrPfxP(lbl, "xstr_"));
            }
            case 98n:
            {
              return al_or(xaBeA64StrPfxP(lbl, "xbig_"), () => xaBeA64StrPfxP(lbl, "xba_d"));
            }
            case 113n:
            {
              return xaBeA64StrPfxP(lbl, "xq_");
            }
            case 112n:
            {
              return xaBeA64StrPfxP(lbl, "xpc_");
            }
            case 99n:
            {
              return xaBeA64StrPfxP(lbl, "xclo_");
            }
            case 97n:
            {
              return (
                al_equal(lbl, "xa_bss_base") ||
                (al_equal(lbl, "xa_exports_table") || al_equal(lbl, "xa_prof_table"))
              );
            }
            default:
            {
              return null;
            }
          }
        }
        case 114n:
        {
          if (((n < 8n) || (!(al_at(lbl, 1n) === 116n)) || (!(al_at(lbl, 2n) === 95n)))) {
            return null;
          } else {
            switch (al_at(lbl, 3n)) {
              case 97n:
              {
                switch (n) {
                  case 13n:
                  {
                    return al_equal(lbl, "rt_actor_lock");
                  }
                  case 16n:
                  {
                    return al_equal(lbl, "rt_actor_buckets");
                  }
                  case 18n:
                  {
                    return al_equal(lbl, "rt_arena_epoch_gen");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 99n:
              {
                switch (n) {
                  case 11n:
                  {
                    return (al_equal(lbl, "rt_cli_argc") || (al_equal(lbl, "rt_cli_argv") || al_equal(lbl, "rt_cli_envp")));
                  }
                  case 12n:
                  {
                    return al_equal(lbl, "rt_conn_pend");
                  }
                  case 13n:
                  {
                    return al_equal(lbl, "rt_cpend_next");
                  }
                  case 15n:
                  {
                    return al_equal(lbl, "rt_const_frozen");
                  }
                  case 16n:
                  {
                    return al_equal(lbl, "rt_cli_call_args");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 100n:
              {
                return (
                  al_bool((n === 16n)) &&
                  (al_equal(lbl, "rt_dead_thr_head") || al_equal(lbl, "rt_dead_thr_lock"))
                );
              }
              case 102n:
              {
                return (
                  (al_bool((n === 17n)) && al_equal(lbl, "rt_ffi_state_root")) ||
                  (al_bool((n === 22n)) && al_equal(lbl, "rt_ffi_handle_next_gen"))
                );
              }
              case 104n:
              {
                switch (n) {
                  case 10n:
                  {
                    return al_equal(lbl, "rt_hs_next");
                  }
                  case 11n:
                  {
                    return al_equal(lbl, "rt_hs_slots");
                  }
                  case 12n:
                  {
                    return (al_equal(lbl, "rt_hash_seed") || al_equal(lbl, "rt_has_sse42"));
                  }
                  case 13n:
                  {
                    return al_equal(lbl, "rt_has_sha_ni");
                  }
                  case 15n:
                  {
                    return al_equal(lbl, "rt_has_avx2_fma");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 106n:
              {
                return (al_bool((n === 13n)) && al_equal(lbl, "rt_jit_symtab"));
              }
              case 108n:
              {
                switch (n) {
                  case 12n:
                  {
                    return al_equal(lbl, "rt_listen_fd");
                  }
                  case 14n:
                  {
                    return al_equal(lbl, "rt_listen_port");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 109n:
              {
                switch (n) {
                  case 11n:
                  {
                    return al_equal(lbl, "rt_mmap_tab");
                  }
                  case 14n:
                  {
                    return al_equal(lbl, "rt_mon_fl_lock");
                  }
                  case 15n:
                  {
                    return (al_equal(lbl, "rt_mon_freelist") || al_equal(lbl, "rt_msg_slab_cnt"));
                  }
                  case 16n:
                  {
                    return (al_equal(lbl, "rt_msg_slab_head") || al_equal(lbl, "rt_msg_slab_lock"));
                  }
                  case 17n:
                  {
                    return al_equal(lbl, "rt_main_stk_limit");
                  }
                  case 19n:
                  {
                    return al_equal(lbl, "rt_multicore_active");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 110n:
              {
                switch (n) {
                  case 10n:
                  {
                    return al_equal(lbl, "rt_node_id");
                  }
                  case 14n:
                  {
                    return al_equal(lbl, "rt_nur_rsv_end");
                  }
                  case 15n:
                  {
                    return al_equal(lbl, "rt_nur_rsv_base");
                  }
                  case 16n:
                  {
                    return al_equal(lbl, "rt_next_local_id");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 111n:
              {
                return (al_bool((n === 15n)) && al_equal(lbl, "rt_opt_sbworker"));
              }
              case 112n:
              {
                switch (n) {
                  case 11n:
                  {
                    return (al_equal(lbl, "rt_perm_end") || (al_equal(lbl, "rt_perm_ptr") || al_equal(lbl, "rt_proc_tab")));
                  }
                  case 12n:
                  {
                    return (
                      al_equal(lbl, "rt_peer_lock") ||
                      (
                        al_equal(lbl, "rt_perm_lock") ||
                        (al_equal(lbl, "rt_pool_lock") || al_equal(lbl, "rt_proc_lock"))
                      )
                    );
                  }
                  case 14n:
                  {
                    return (
                      al_equal(lbl, "rt_pool_inited") ||
                      (
                        al_equal(lbl, "rt_pool_l0_gen") ||
                        (al_equal(lbl, "rt_pool_l0_job") || al_equal(lbl, "rt_pool_l1_job"))
                      )
                    );
                  }
                  case 15n:
                  {
                    return (
                      al_equal(lbl, "rt_peer_buckets") ||
                      (
                        al_equal(lbl, "rt_pool_l0_done") ||
                        (
                          al_equal(lbl, "rt_pool_l0_lock") ||
                          (al_equal(lbl, "rt_pool_l1_done") || al_equal(lbl, "rt_pool_l1_lock"))
                        )
                      )
                    );
                  }
                  case 16n:
                  {
                    return (
                      al_equal(lbl, "rt_pool_fut_head") ||
                      (
                        al_equal(lbl, "rt_pool_fut_lock") ||
                        (
                          al_equal(lbl, "rt_pool_fut_ring") ||
                          (
                            al_equal(lbl, "rt_pool_fut_tail") ||
                            (al_equal(lbl, "rt_pool_nworkers") || al_equal(lbl, "rt_pool_wake_seq"))
                          )
                        )
                      )
                    );
                  }
                  case 18n:
                  {
                    return (
                      al_equal(lbl, "rt_pool_l0_scratch") ||
                      (al_equal(lbl, "rt_pool_l1_helpers") || al_equal(lbl, "rt_proc_generation"))
                    );
                  }
                  case 21n:
                  {
                    return (al_equal(lbl, "rt_pool_l0_inline_job") || al_equal(lbl, "rt_pool_l1_inline_job"));
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 114n:
              {
                switch (n) {
                  case 14n:
                  {
                    return al_equal(lbl, "rt_remote_pend");
                  }
                  case 18n:
                  {
                    return al_equal(lbl, "rt_rl_stdin_poison");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 115n:
              {
                switch (n) {
                  case 10n:
                  {
                    return al_equal(lbl, "rt_shm_tab");
                  }
                  case 11n:
                  {
                    return al_equal(lbl, "rt_sym_lock");
                  }
                  case 12n:
                  {
                    return (al_equal(lbl, "rt_semi_size") || al_equal(lbl, "rt_str_empty"));
                  }
                  case 14n:
                  {
                    return al_equal(lbl, "rt_sym_buckets");
                  }
                  case 17n:
                  {
                    return al_equal(lbl, "rt_shm_generation");
                  }
                  case 19n:
                  {
                    return al_equal(lbl, "rt_static_roots_end");
                  }
                  case 21n:
                  {
                    return al_equal(lbl, "rt_static_roots_start");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 116n:
              {
                return (al_bool((n === 15n)) && al_equal(lbl, "rt_tcp_conn_cnt"));
              }
              case 117n:
              {
                switch (n) {
                  case 12n:
                  {
                    return al_equal(lbl, "rt_uring_tab");
                  }
                  case 13n:
                  {
                    return al_equal(lbl, "rt_ux_fd_lock");
                  }
                  case 14n:
                  {
                    return al_equal(lbl, "rt_unix_fd_tab");
                  }
                  case 16n:
                  {
                    return al_equal(lbl, "rt_user_cli_list");
                  }
                  case 19n:
                  {
                    return al_equal(lbl, "rt_ux_fd_generation");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 118n:
              {
                switch (n) {
                  case 8n:
                  {
                    return al_equal(lbl, "rt_val_t");
                  }
                  case 16n:
                  {
                    return al_equal(lbl, "rt_val_empty_str");
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              case 119n:
              {
                return (al_bool((n === 13n)) && al_equal(lbl, "rt_weak_swept"));
              }
              case 120n:
              {
                switch (n) {
                  case 13n:
                  {
                    return al_equal(lbl, "rt_xf_blk_cnt");
                  }
                  case 14n:
                  {
                    return (al_equal(lbl, "rt_xf_blk_head") || al_equal(lbl, "rt_xf_blk_lock"));
                  }
                  default:
                  {
                    return null;
                  }
                }
              }
              default:
              {
                return null;
              }
            }
          }
        }
        default:
        {
          return null;
        }
      }
    }
  }
}

/** Identify known noreturn runtime error labels (reads at most `x0`, never returns to caller). */
export function xaBeA64PeepNoreturnTrapP(lbl: unknown): unknown {
  return (
    stringp(lbl) &&
    (
      al_bool((al_len(lbl) >= 9n)) &&
      (
        al_bool((al_at(lbl, 0n) === 114n)) &&
        (
          al_bool((al_at(lbl, 1n) === 116n)) &&
          (
            al_equal(lbl, "rt_sb_stack_err") ||
            (
              al_equal(lbl, "rt_sandbox_fuel_err") ||
              (
                al_equal(lbl, "rt_err_type") ||
                (
                  al_equal(lbl, "rt_err_pair") ||
                  (
                    al_equal(lbl, "rt_err_not_num") ||
                    (
                      al_equal(lbl, "rt_err_i64_val") ||
                      (
                        al_equal(lbl, "rt_prim_oob") ||
                        (
                          al_equal(lbl, "rt_div_zero") ||
                          (
                            al_equal(lbl, "rt_err_arity") ||
                            (
                              al_equal(lbl, "rt_err_i64raw_ovf") ||
                              (
                                al_equal(lbl, "rt_sb_cap_err") ||
                                (al_equal(lbl, "rt_gc_oom") || al_equal(lbl, "rt_err_catch_depth"))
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
 * Compute the 29-bit GPR use mask of `(bl lbl)`, honoring noreturn traps, `rt_tail_guard_chk` (`x0, x11`), and exact
 * per-callee argument masks in `call-use-m` while always preserving GC roots `x19..x22`, `x26..x28` (`x23..x25` if `ladr-p`).
 */
export function xaBeA64PeepBlUse(lbl: unknown, blUse: unknown, trapLive: unknown, callUseM: unknown): unknown {
  if (al_truthy(xaBeA64PeepNoreturnTrapP(lbl))) {
    return trapLive;
  } else if (((!(callUseM === null)) && callUseM.has(lbl))) {
    const v = (callUseM.get(lbl) ?? null);
    return ((blUse & 536346624n) | (pairp(v) ? head(v) : v));
  } else if (al_equal(lbl, "rt_tail_guard_chk")) {
    return (trapLive | 2048n);
  } else {
    return blUse;
  }
}

/** Return packed 58-bit fixnum `(use-mask | (def-mask << 29))` for one AArch64 IR instruction (zero allocation). */
export function xaBeA64PeepLiveUd(ins: unknown, blUse: unknown, trapLive: unknown, callUseM: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("lbl"):
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("ret"):
    case sym("dmb-oshld"):
    case sym("dmb-osh"):
    case sym("dmb-ishld"):
    case sym("dmb-ish"):
    case sym("dsb-ish"):
    case sym("dsb-ishst"):
    case sym("dsb-sy"):
    case sym("isb"):
    case sym("wfi"):
    case sym("yield"):
    case sym("clrex"):
    case sym("nop"):
    case sym("align8"):
    case sym("align16"):
    case sym("align32"):
    case sym("brk"):
    case sym("fadd-d"):
    case sym("fsub-d"):
    case sym("fmul-d"):
    case sym("fdiv-d"):
    case sym("fsqrt-d"):
    case sym("fmadd-d"):
    case sym("fmsub-d"):
    case sym("fcmp-d"):
    case sym("fcsel-d"):
    case sym("fmov-dd"):
    case sym("fadd-s"):
    case sym("fsub-s"):
    case sym("fmul-s"):
    case sym("fdiv-s"):
    case sym("fsqrt-s"):
    case sym("fmadd-s"):
    case sym("fmsub-s"):
    case sym("fcmp-s"):
    case sym("fmov-ss"):
    case sym("fcvt-ds"):
    case sym("fcvt-sd"):
    case sym("fcvt-sh"):
    case sym("fcvt-hs"):
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-movi0"):
    case sym("fmov-di"):
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fsqrt"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-eor"):
    case sym("v-bsl"):
    case sym("v-rev32"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su0"):
    case sym("v-sha256su1"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-saddlp-s4"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-elt"):
    {
      return 0n;
    }
    case sym("movz"):
    case sym("movn"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("cset"):
    case sym("mrs-cntvct"):
    case sym("mrs-tpidr"):
    case sym("mrs-ctr-el0"):
    case sym("mrs-sysreg"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    {
      return al_wrap((xaBeA64PeepGbit(head(tail(ins))) << 29n));
    }
    case sym("movk"):
    {
      return xaBeA64PeepGbit(head(tail(ins)));
    }
    case sym("mov-rr"):
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("ldar-x"):
    case sym("ldar-w"):
    case sym("ldar-h"):
    case sym("ldar-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    {
      return (xaBeA64PeepGbit(nth(2n, ins)) | al_wrap((xaBeA64PeepGbit(head(tail(ins))) << 29n)));
    }
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-ext"):
    case sym("sub-ext"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    case sym("stlxr-x"):
    case sym("stlxr-w"):
    case sym("stlxr-h"):
    case sym("stlxr-b"):
    {
      return ((xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins))) | al_wrap((xaBeA64PeepGbit(head(tail(ins))) << 29n)));
    }
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    {
      return ((xaBeA64PeepGbit(head(tail(ins))) | (xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins)))) | al_wrap((xaBeA64PeepGbit(head(tail(ins))) << 29n)));
    }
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
      return ((xaBeA64PeepGbit(head(tail(ins))) | xaBeA64PeepGbit(nth(3n, ins))) | al_wrap((xaBeA64PeepGbit(nth(2n, ins)) << 29n)));
    }
    case sym("madd"):
    case sym("msub"):
    {
      return ((xaBeA64PeepGbit(nth(2n, ins)) | (xaBeA64PeepGbit(nth(3n, ins)) | xaBeA64PeepGbit(nth(4n, ins)))) | al_wrap((xaBeA64PeepGbit(head(tail(ins))) << 29n)));
    }
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("ccmp-i"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("tbz"):
    case sym("tbnz"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    case sym("dc-cvau"):
    case sym("dc-cvac"):
    case sym("dc-civac"):
    case sym("dc-ivac"):
    case sym("ic-ivau"):
    case sym("msr-tpidr"):
    case sym("msr-sysreg"):
    case sym("br"):
    {
      return xaBeA64PeepGbit(head(tail(ins)));
    }
    case sym("cmp-r"):
    case sym("cmp-r-asr63"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-r"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    case sym("str-x"):
    case sym("stur-x"):
    case sym("str-w"):
    case sym("stur-w"):
    case sym("str-h"):
    case sym("stur-h"):
    case sym("str-b"):
    case sym("stur-b"):
    case sym("stlr-x"):
    case sym("stlr-w"):
    case sym("stlr-h"):
    case sym("stlr-b"):
    {
      return (xaBeA64PeepGbit(head(tail(ins))) | xaBeA64PeepGbit(nth(2n, ins)));
    }
    case sym("cmp-sp"):
    case sym("fmov-dx"):
    case sym("fmov-sx"):
    case sym("scvtf-dx"):
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldur-q"):
    case sym("str-d"):
    case sym("stur-d"):
    case sym("str-s"):
    case sym("stur-s"):
    case sym("str-q"):
    case sym("stur-q"):
    {
      return xaBeA64PeepGbit(nth(2n, ins));
    }
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    {
      return (xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins)));
    }
    case sym("str-rx"):
    case sym("str-rw"):
    case sym("str-rh"):
    case sym("str-rb"):
    {
      return (xaBeA64PeepGbit(head(tail(ins))) | (xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins))));
    }
    case sym("adr-str-x"):
    {
      return (xaBeA64PeepGbit(head(tail(ins))) | al_wrap((xaBeA64PeepGbit(nth(2n, ins)) << 29n)));
    }
    case sym("ldp-off"):
    {
      return (xaBeA64PeepGbit(nth(3n, ins)) | al_wrap(((xaBeA64PeepGbit(head(tail(ins))) | xaBeA64PeepGbit(nth(2n, ins))) << 29n)));
    }
    case sym("ldp-post"):
    {
      return (xaBeA64PeepGbit(nth(3n, ins)) | al_wrap(((xaBeA64PeepGbit(head(tail(ins))) | (xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins)))) << 29n)));
    }
    case sym("stp-off"):
    case sym("stp-pre"):
    {
      return (xaBeA64PeepGbit(head(tail(ins))) | (xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins))));
    }
    case sym("stp-d-off"):
    case sym("ldp-d-off"):
    case sym("stp-q-off"):
    case sym("ldp-q-off"):
    case sym("v-dup-gpr"):
    {
      return xaBeA64PeepGbit(nth(3n, ins));
    }
    case sym("bl"):
    {
      const lbl = head(tail(ins));
      const v = (((!(callUseM === null)) && callUseM.has(lbl)) ? (callUseM.get(lbl) ?? null) : null);
      const dmask = (pairp(v) ? al_wrap((tail(v) << 29n)) : 140736951484416n);
      return (xaBeA64PeepBlUse(lbl, blUse, trapLive, callUseM) | dmask);
    }
    case sym("blr"):
    {
      return ((blUse | xaBeA64PeepGbit(head(tail(ins)))) | 140736951484416n);
    }
    case sym("svc"):
    {
      return 536871231n;
    }
    default:
    {
      return 536870911n;
    }
  }
}

/** Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination `0..25` is dead. */
export function xaBeA64PeepPureDceP(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("mov-rr"):
    case sym("movz"):
    case sym("movn"):
    case sym("movk"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("madd"):
    case sym("msub"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("rbit"):
    case sym("clz"):
    case sym("rev"):
    case sym("rev32"):
    case sym("neg-r"):
    case sym("mvn-r"):
    case sym("cset"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    {
      const d = nth(1n, ins);
      return (al_bool((d >= 0n)) && al_bool((d <= 25n)));
    }
    default:
    {
      return null;
    }
  }
}

/** Check whether `ins` can be retargeted to a new destination GPR `0..25` by replacing `(nth 1 ins)` (never `x26..x28`). */
export function xaBeA64PeepRetargetableP(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("mov-rr"):
    case sym("movz"):
    case sym("movn"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("madd"):
    case sym("msub"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("rbit"):
    case sym("clz"):
    case sym("rev"):
    case sym("rev32"):
    case sym("neg-r"):
    case sym("mvn-r"):
    case sym("cset"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    {
      const d = nth(1n, ins);
      return (al_bool((d >= 0n)) && al_bool((d <= 25n)));
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Partition `ir` into basic blocks `(bid rev-insns buse bdef succ-lbls exit-live fallthrough-p)`,
 * computing `buse`/`bdef` incrementally in one pass and tracking local `adr-lbl` (catch handlers) without a pre-scan.
 * When `raw-mv-p` is true, `(ret)` always preserves `x0..x7` (`536346879`) even if `(str-x 31 28 224)` ran earlier.
 */
export function xaBeA64PeepSplitBlksEx(xs: unknown, bid: unknown, curRev: unknown, curNonlbl: unknown, seenClr: unknown, buse: unknown, bdef: unknown, blUse: unknown, trapLive: unknown, callUseM: unknown, rawMvP: unknown, hasLadr: unknown, lblM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    const acc1 = ((curRev === null) ? acc : cons([bid, curRev, buse, bdef, null, 536870911n, null], acc));
    return [acc1, lblM, hasLadr];
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case sym("lbl"):
      {
        const l = nth(1n, ins);
        if (al_truthy(curNonlbl)) {
          const nbid = al_wrap((bid + 1n));
          return xaBeA64PeepSplitBlksEx(r1, nbid, [ins], null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, mapPut(lblM, l, nbid), cons([bid, curRev, buse, bdef, null, 0n, true], acc));
        } else {
          return xaBeA64PeepSplitBlksEx(r1, bid, cons(ins, curRev), null, seenClr, buse, bdef, blUse, trapLive, callUseM, rawMvP, hasLadr, mapPut(lblM, l, bid), acc);
        }
      }
      case sym("b"):
      case sym("b-far"):
      {
        return xaBeA64PeepSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, lblM, cons([bid, cons(ins, curRev), buse, bdef, [nth(1n, ins)], 0n, null], acc));
      }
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
      {
        const ud = xaBeA64PeepLiveUd(ins, blUse, trapLive, callUseM);
        const buse1 = (buse | ((ud & 536870911n) & (536870911n ^ bdef)));
        const tgt = (
          (al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbnz-far")))
            ? nth(3n, ins)
            : nth(2n, ins)
        );
        return xaBeA64PeepSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, lblM, cons([bid, cons(ins, curRev), buse1, bdef, [tgt], 0n, true], acc));
      }
      case sym("ret"):
      {
        const ex = ((al_truthy(seenClr) && (!al_truthy(rawMvP))) ? 536346625n : 536346879n);
        return xaBeA64PeepSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, lblM, cons([bid, cons(ins, curRev), buse, bdef, null, ex, null], acc));
      }
      case sym("brk"):
      {
        return xaBeA64PeepSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, lblM, cons([bid, cons(ins, curRev), buse, bdef, null, 0n, null], acc));
      }
      case sym("br"):
      {
        const u = xaBeA64PeepGbit(nth(1n, ins));
        const buse1 = (buse | (u & (536870911n ^ bdef)));
        return xaBeA64PeepSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, blUse, trapLive, callUseM, rawMvP, hasLadr, lblM, cons([bid, cons(ins, curRev), buse1, bdef, null, 536870911n, null], acc));
      }
      default:
      {
        const ud = xaBeA64PeepLiveUd(ins, blUse, trapLive, callUseM);
        const u = (ud & 536870911n);
        const d = (ud >> 29n);
        const buse1 = (buse | (u & (536870911n ^ bdef)));
        const bdef1 = (bdef | d);
        const ladr1 = (
          al_truthy(hasLadr)
            ? hasLadr
            : al_or(
              (al_eq(op, sym("adr-lbl")) ? xaBeA64PeepLocalLblP(nth(2n, ins)) : null),
              () => (
                (al_eq(op, sym("bl")) || al_eq(op, sym("u64-lbl")) || al_eq(op, sym("addr")))
                  ? xaBeA64PeepLocalLblP(head(tail(ins)))
                  : null
              )
            )
        );
        const sc1 = ((al_eq(op, sym("str-x")) && al_equal(nth(2n, ins), 28n) && al_equal(nth(3n, ins), 224n)) ? al_equal(nth(1n, ins), 31n) : ((al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) ? null : seenClr));
        return xaBeA64PeepSplitBlksEx(r1, bid, cons(ins, curRev), true, sc1, buse1, bdef1, blUse, trapLive, callUseM, rawMvP, ladr1, lblM, acc);
      }
    }
  }
}

/** Legacy single-ABI wrapper for `xa-be-a64-peep-split-blks-ex` (`raw-mv-p = nil`). */
export function xaBeA64PeepSplitBlks(xs: unknown, bid: unknown, curRev: unknown, curNonlbl: unknown, seenClr: unknown, buse: unknown, bdef: unknown, blUse: unknown, trapLive: unknown, callUseM: unknown, hasLadr: unknown, lblM: unknown, acc: unknown): unknown {
  return xaBeA64PeepSplitBlksEx(xs, bid, curRev, curNonlbl, seenClr, buse, bdef, blUse, trapLive, callUseM, null, hasLadr, lblM, acc);
}

