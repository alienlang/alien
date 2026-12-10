// [Alien pure view (js) | 48 fns, 0 structs | 0 effectful]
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
 * `crec-m`).
 */
// local
/** @param {bigint} r @param {readonly unknown[]} st @returns {boolean} */
function xavA64UnkPtrRegP(r, st) {
  return (
    al_bool((r >= 0n)) &&
    (
      al_bool((r < 31n)) &&
      al_bool((!(((al_at(st, 16n) | (al_at(st, 17n) | (al_at(st, 18n) | al_at(st, 19n)))) & xavBit(r)) === 0n)))
    )
  );
}

/** True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`). */
// local
/** @param {bigint} r @param {readonly unknown[]} st @returns {boolean} */
function xavA64TcRegP(r, st) {
  return (al_bool((r === 28n)) || al_bool((al_at(st, 14n)).has(r)));
}

/**
 * True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
 * context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
 * reads is unknown, so it may hold a saved frame link or a private TC word.
 */
// local
/** @param {bigint} r @param {readonly unknown[]} st @returns {boolean} */
function xavA64FrameAddrRegP(r, st) {
  return (
    (r === 31n)
      ? true
      : (
        (r === 29n)
          ? true
          : al_or(xavA64TcRegP(r, st), () => ((al_at(st, 15n)).has(r) ? true : xavA64UnkPtrRegP(r, st)))
      )
  );
}

/**
 * True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
 * the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
 * and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
 * [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
 * (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
 * the stack limit 504, the catch-record and arena stacks.
 */
// local
/** @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xavA64TcPlainSpanP(lo, hi) {
  return (
    al_bool((lo < hi)) &&
    (
      (al_bool((lo >= 144n)) && al_bool((hi <= 176n))) ||
      (
        (al_bool((lo >= 200n)) && al_bool((hi <= 208n))) ||
        (
          (al_bool((lo >= 216n)) && al_bool((hi <= 224n))) ||
          (
            (al_bool((lo >= 232n)) && al_bool((hi <= 264n))) ||
            (
              (al_bool((lo >= 320n)) && al_bool((hi <= 344n))) ||
              (
                (al_bool((lo >= 496n)) && al_bool((hi <= 504n))) ||
                (
                  (al_bool((lo >= 512n)) && al_bool((hi <= 8704n))) ||
                  (al_bool((lo >= 65496n)) && al_bool((hi <= 65504n)))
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
 * True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
 * `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} toff @returns {boolean} */
function xavA64TcPlainLoadP(ins, toff) {
  const lo = al_wrap((toff + xavA64LoadOff(ins)));
  return xavA64TcPlainSpanP(lo, al_wrap((lo + xavA64LoadWidth(head(ins)))));
}

/**
 * Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
 * `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
 * or 0 otherwise.
 */
/** @returns {bigint} */
function xavT2FnInBytes(fent, lmod) {
  const rawLmod = xavA64CspRawLmod(lmod);
  if (((rawLmod === null) || (!(pairp(fent) && (xavListLen(fent) === 7n))))) {
    return 0n;
  } else {
    const t2 = xavT2FindSection(nth(6n, fent));
    if ((pairp(t2) &&
      (xavListLen(t2) === 7n) &&
      al_truthy(fixnump(nth(3n, t2))) &&
      (nth(3n, t2) > 0n) &&
      (nth(3n, t2) <= 4096n))) {
      return al_wrap((8n * nth(3n, t2)));
    } else {
      return 0n;
    }
  }
}

/** Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise). */
function xavT2InBytesMap(fents, lmod, acc) {
  if (((lmod === null) || (!pairp(fents)))) {
    return acc;
  } else {
    const fe = head(fents);
    const nb = xavT2FnInBytes(fe, lmod);
    return xavT2InBytesMap(tail(fents), lmod, (((nb > 0n) && stringp(nth(0n, fe))) ? mapPut(acc, nth(0n, fe), nb) : acc));
  }
}

/**
 * Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
 * follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
 * caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
 * a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
 * spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
 * caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
 * with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
 * xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
 * register-offset load with an x28 or TC pointer base or index); 0 neither.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} t2InB @returns {bigint} */
function xavA64LinkLoadKind(ins, st, t2InB) {
  const op = head(ins);
  const w = xavA64LoadWidth(op);
  const di = xavA64DynIndex(ins);
  if ((w === 0n)) {
    return 0n;
  } else if ((di >= 0n)) {
    const b = xavI2(ins);
    const ix = ((di < 31n) ? di : -1n);
    if ((al_truthy(xavA64TcRegP(b, st)) || ((ix >= 0n) && al_truthy(xavA64TcRegP(ix, st))))) {
      return 2n;
    } else if ((al_truthy(xavA64FrameAddrRegP(b, st)) ||
      ((ix >= 0n) && al_truthy(xavA64FrameAddrRegP(ix, st))))) {
      return 1n;
    } else {
      return 0n;
    }
  } else {
    const b = (
      (al_eq(op, sym("ldp-off")) ||
        al_eq(op, sym("ldp-post")) ||
        al_eq(op, sym("ldp-d-off")) ||
        al_eq(op, sym("ldp-q-off")))
        ? xavI3(ins)
        : xavI2(ins)
    );
    const off = xavA64LoadOff(ins);
    const [isStk, boff] = xavA64StkBaseOff(b, st);
    const [isTc, toff] = xavA64TcBaseOff(b, al_at(st, 14n));
    if (al_truthy(isStk)) {
      const lo = al_wrap((boff + off));
      const hi = al_wrap((lo + w));
      if ((((hi > 0n) && ((lo < 0n) || (hi > t2InB))) ||
        (lo < al_at(st, 0n)) ||
        (al_truthy(al_at(st, 2n)) && (lo < al_wrap((al_at(st, 3n) + 8n))) && (hi > al_at(st, 3n))) ||
        al_truthy(xavA64WordBitOverlapP(al_at(st, 23n), lo, hi, 4n)))) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_truthy(isTc)) {
      if (al_truthy(xavA64TcPlainLoadP(ins, toff))) {
        return 0n;
      } else {
        return 2n;
      }
    } else if (((b === 29n) || al_truthy(xavA64UnkPtrRegP(b, st)))) {
      return 1n;
    } else {
      return 0n;
    }
  }
}

/**
 * True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
 * frame or TC address that no register map follows.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} t2InB @returns {boolean} */
function xavA64LinkLoadP(ins, st, t2InB) {
  return al_bool((!(xavA64LinkLoadKind(ins, st, t2InB) === 0n)));
}

/**
 * GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
 * load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
 * neither written through, stored, moved into an FP/SIMD register nor returned.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} wmask @param {bigint} t2InB @returns {bigint} */
function xavA64LinkTaintMask(ins, st, wmask, t2InB) {
  if (((!((wmask & 536870911n) === 0n)) && al_truthy(xavA64LinkLoadP(ins, st, t2InB)))) {
    return (wmask & 536870911n);
  } else {
    return 0n;
  }
}

/** True when `op` loads an FP/SIMD register (single, pair or register-offset). */
// local
/** @returns {boolean} */
function xavA64FpLoadOpP(op) {
  switch (op) {
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldur-q"):
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("ldp-d-off"):
    case sym("ldp-q-off"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`. */
/** @returns {boolean} */
function xavA64D4aPrivOpP(op) {
  switch (op) {
    case sym("mrs-sysreg"):
    case sym("msr-sysreg"):
    case sym("hvc"):
    case sym("smc"):
    case sym("wfi"):
    case sym("dc-cvac"):
    case sym("dc-civac"):
    case sym("dc-ivac"):
    case sym("ic-ivau"):
    case sym("tlbi-aside1is"):
    case sym("tlbi-vae1is"):
    case sym("msr-daifset"):
    case sym("msr-daifclr"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregReadableP(enc) {
  switch (enc) {
    case 16389n:
    case 16432n:
    case 16640n:
    case 16944n:
    case 17984n:
    case 17986n:
    case 17987n:
    case 18011n:
    case 18016n:
    case 18018n:
    case 18019n:
    case 18020n:
    case 18021n:
    case 18022n:
    case 18023n:
    case 22816n:
    case 22817n:
    case 24320n:
    case 24322n:
    case 24344n:
    case 24345n:
    case 24346n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregWritableP(enc) {
  switch (enc) {
    case 16640n:
    case 16944n:
    case 17985n:
    case 17987n:
    case 18009n:
    case 18013n:
    case 18014n:
    case 18015n:
    case 18017n:
    case 18019n:
    case 18020n:
    case 18021n:
    case 18022n:
    case 18023n:
    case 24344n:
    case 24345n:
    case 24346n:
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
 * Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
 * reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
 */
/** @param {readonly unknown[]} ins @param {string} fnName @param {bigint} idx @param {boolean} strictP @returns {string} */
function xavA64ChkD4aOp(ins, fnName, idx, strictP) {
  if (al_truthy(strictP)) {
    return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(head(ins)));
  } else {
    const op = head(ins);
    const n = xavListLen(ins);
    switch (op) {
      case sym("mrs-sysreg"):
      {
        if ((!((n === 3n) &&
          al_truthy(xavA64Gpr30P(xavI1(ins))) &&
          al_truthy(xavA64FxP(xavI2(ins))) &&
          (xavI2(ins) >= 0n) &&
          (xavI2(ins) <= 65535n)))) {
          return (fnName + "@" + al_str(idx) + ": invalid mrs-sysreg operands");
        } else if ((!al_truthy(xavA64SysregReadableP(xavI2(ins))))) {
          return (fnName + "@" + al_str(idx) + ": disallowed mrs-sysreg encoding: " + al_str(xavI2(ins)));
        } else {
          return "";
        }
      }
      case sym("msr-sysreg"):
      {
        if ((!((n === 3n) &&
          al_truthy(xavA64Reg31P(xavI1(ins))) &&
          al_truthy(xavA64FxP(xavI2(ins))) &&
          (xavI2(ins) >= 0n) &&
          (xavI2(ins) <= 65535n)))) {
          return (fnName + "@" + al_str(idx) + ": invalid msr-sysreg operands");
        } else if ((xavI1(ins) === 28n)) {
          return (fnName + "@" + al_str(idx) + ": forbidden msr-sysreg from x28");
        } else if ((!al_truthy(xavA64SysregWritableP(xavI2(ins))))) {
          return (fnName + "@" + al_str(idx) + ": disallowed msr-sysreg encoding: " + al_str(xavI2(ins)));
        } else {
          return "";
        }
      }
      case sym("hvc"):
      case sym("smc"):
      {
        if (((n === 2n) && al_truthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0n) && (xavI1(ins) <= 65535n))) {
          return "";
        } else {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " immediate");
        }
      }
      case sym("wfi"):
      {
        if ((n === 1n)) {
          return "";
        } else {
          return (fnName + "@" + al_str(idx) + ": unexpected operand on wfi");
        }
      }
      case sym("dc-cvac"):
      case sym("dc-civac"):
      case sym("dc-ivac"):
      case sym("ic-ivau"):
      {
        if (((n === 2n) && al_truthy(xavA64Gpr30P(xavI1(ins))))) {
          return "";
        } else {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " register operand");
        }
      }
      case sym("tlbi-aside1is"):
      case sym("tlbi-vae1is"):
      {
        if ((!((n === 2n) && al_truthy(xavA64Gpr30P(xavI1(ins)))))) {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " register operand");
        } else if ((xavI1(ins) === 28n)) {
          return (fnName + "@" + al_str(idx) + ": forbidden " + al_str(op) + " from x28");
        } else {
          return "";
        }
      }
      case sym("msr-daifset"):
      case sym("msr-daifclr"):
      {
        if ((!((n === 2n) && al_truthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0n) && (xavI1(ins) <= 15n)))) {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " immediate");
        } else if ((!(xavI1(ins) === 2n))) {
          return (fnName + "@" + al_str(idx) + ": disallowed " + al_str(op) + " immediate (only #2 IRQ mask allowed): " + al_str(xavI1(ins)));
        } else {
          return "";
        }
      }
      default:
      {
        return (fnName + "@" + al_str(idx) + ": unknown D4a privileged opcode: " + al_str(op));
      }
    }
  }
}

/** Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump. */
// local
/** @param {string} fnName @param {bigint} idx @returns {(string | null)} */
function xavA64UnprivD4aInsts(insts, fnName, idx) {
  if ((insts === null)) {
    return null;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && al_truthy(xavA64D4aPrivOpP(head(ins))))) {
      return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: " + al_str(head(ins)));
    } else {
      return xavA64UnprivD4aInsts(tail(insts), fnName, al_wrap((idx + 1n)));
    }
  }
}

/** Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump. */
/** @returns {(string | null)} */
function xavA64CheckUnprivD4aFns(mirFns) {
  if ((mirFns === null)) {
    return null;
  } else {
    const fe = head(mirFns);
    const e = (
      (pairp(fe) && (xavListLen(fe) >= 5n) && pairp(nth(4n, fe)))
        ? xavA64UnprivD4aInsts(nth(4n, fe), al_str(nth(0n, fe)), 0n)
        : null
    );
    if ((!(e === null))) {
      return e;
    } else {
      return xavA64CheckUnprivD4aFns(tail(mirFns));
    }
  }
}

/** Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`. */
// local
/** @param {bigint} base @param {XaiIntIntMap} tcPtrs @returns {[boolean, bigint]} */
function xavA64TcBaseOff(base, tcPtrs) {
  if ((base === 28n)) {
    return [true, 0n];
  } else if (tcPtrs.has(base)) {
    return [true, (tcPtrs.get(base) ?? null)];
  } else {
    return [null, 0n];
  }
}

/**
 * Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
 * `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} wmask @param {boolean} strictP @param {string} fnName @param {bigint} idx @returns {[string, bigint]} */
function xavA64CheckReservedWrites(ins, st, wmask, strictP, fnName, idx) {
  const op = head(ins);
  const hpRem = al_at(st, 10n);
  const consts = al_at(st, 13n);
  const tcPtrs = al_at(st, 14n);
  const flags = al_at(st, 20n);
  if ((!((wmask & xavBit(18n)) === 0n))) {
    return [(fnName + "@" + al_str(idx) + ": forbidden write to platform register x18"), 0n];
  } else if ((!((wmask & xavBit(28n)) === 0n))) {
    return [(fnName + "@" + al_str(idx) + ": forbidden modification of TC register x28"), 0n];
  } else if ((!((wmask & xavBit(26n)) === 0n))) {
    if (((!al_truthy(strictP)) &&
      (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
      (xavI1(ins) === 26n))) {
      const [isTc, toff] = xavA64TcBaseOff(xavI2(ins), tcPtrs);
      if ((al_truthy(isTc) && (al_wrap((toff + xavI3(ins))) === 70024n))) {
        return ["", 0n];
      } else {
        return [(fnName + "@" + al_str(idx) + ": forbidden modification of heap-limit register x26"), 0n];
      }
    } else {
      return [(fnName + "@" + al_str(idx) + ": forbidden modification of heap-limit register x26"), 0n];
    }
  } else if ((!((wmask & xavBit(27n)) === 0n))) {
    if (((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
      (xavI1(ins) === 27n) &&
      (xavI2(ins) === 27n))) {
      const step = (al_eq(op, sym("add-i12")) ? al_wrap((xavI3(ins) * 4096n)) : xavI3(ins));
      if (((step <= 0n) || (!((step & 7n) === 0n)))) {
        return [(fnName + "@" + al_str(idx) + ": unaligned or non-positive heap pointer bump on x27"), 0n];
      } else if ((step > hpRem)) {
        return [(fnName + "@" + al_str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0n];
      } else {
        return ["", al_wrap((hpRem - step))];
      }
    } else if (((al_eq(op, sym("add-r")) || al_eq(op, sym("add-ext"))) &&
      (xavI1(ins) === 27n) &&
      (xavI2(ins) === 27n) &&
      consts.has(xavI3(ins)))) {
      const step = (consts.get(xavI3(ins)) ?? null);
      if (((step > 0n) && ((step & 7n) === 0n) && (step <= hpRem))) {
        return ["", al_wrap((hpRem - step))];
      } else {
        return [(fnName + "@" + al_str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0n];
      }
    } else if ((al_eq(op, sym("mov-rr")) &&
      (xavI1(ins) === 27n) &&
      (xavI2(ins) < 31n) &&
      (!((al_at(st, 9n) & xavBit(xavI2(ins))) === 0n)))) {
      return ["", 0n];
    } else if (((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
      (xavI1(ins) === 27n) &&
      (xavI2(ins) === 0n) &&
      (!((flags & 1n) === 0n)))) {
      const step = (al_eq(op, sym("add-i12")) ? al_wrap((xavI3(ins) * 4096n)) : xavI3(ins));
      if (((step > 0n) && ((step & 7n) === 0n) && (step <= hpRem))) {
        return ["", al_wrap((hpRem - step))];
      } else {
        return [(fnName + "@" + al_str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0n];
      }
    } else if ((al_eq(op, sym("add-r")) &&
      (xavI1(ins) === 27n) &&
      (xavI2(ins) === 0n) &&
      (!((flags & 1n) === 0n)) &&
      consts.has(xavI3(ins)))) {
      const step = (consts.get(xavI3(ins)) ?? null);
      if (((step > 0n) && ((step & 7n) === 0n) && (step <= hpRem))) {
        return ["", al_wrap((hpRem - step))];
      } else {
        return [(fnName + "@" + al_str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0n];
      }
    } else if (((!al_truthy(strictP)) &&
      (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
      (xavI1(ins) === 27n))) {
      const [isTc, toff] = xavA64TcBaseOff(xavI2(ins), tcPtrs);
      if ((al_truthy(isTc) && (al_wrap((toff + xavI3(ins))) === 70016n))) {
        return ["", 0n];
      } else {
        return [(fnName + "@" + al_str(idx) + ": corrupted heap pointer x27"), 0n];
      }
    } else {
      return [(fnName + "@" + al_str(idx) + ": corrupted heap pointer x27"), 0n];
    }
  } else {
    if ((al_eq(op, sym("bl")) && al_equal(xavI1(ins), "rt_alloc"))) {
      const k = (consts.has(0n) ? (consts.get(0n) ?? null) : 0n);
      return ["", (((k > 0n) && (k <= 32768n) && ((k & 7n) === 0n)) ? k : 0n)];
    } else if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")))) {
      return ["", 0n];
    } else {
      return ["", hpRem];
    }
  }
}

/**
 * Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
 * pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
 * then run `xav-a64-check-inst-policy`. "" or why.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {XaiStrSet} fnEntries @param {XaiStrSet} localLbls @param {boolean} strictP @param {string} fnName @param {bigint} idx @param {bigint} t2InB @returns {string} */
function xavA64InstPolicyErr(ins, st, fnEntries, localLbls, strictP, fnName, idx, t2InB) {
  const k = (al_truthy(xavA64FpLoadOpP(head(ins))) ? xavA64LinkLoadKind(ins, st, t2InB) : 0n);
  if ((al_truthy(strictP) && al_truthy(xavA64D4aPrivOpP(head(ins))))) {
    return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(head(ins)));
  } else if (((al_eq(head(ins), sym("msr-sysreg")) ||
      al_eq(head(ins), sym("tlbi-aside1is")) ||
      al_eq(head(ins), sym("tlbi-vae1is"))) &&
    (al_truthy(xavA64TcRegP(xavI1(ins), st)) || al_truthy(xavA64UnkPtrRegP(xavI1(ins), st))))) {
    return (fnName + "@" + al_str(idx) + ": forbidden " + al_str(head(ins)) + " from TC/unknown pointer x" + al_str(xavI1(ins)));
  } else if ((k === 1n)) {
    return (fnName + "@" + al_str(idx) + ": saved frame link escapes into an FP/SIMD register");
  } else if ((k === 2n)) {
    return (fnName + "@" + al_str(idx) + ": private thread-context word escapes into an FP/SIMD register");
  } else if ((al_eq(head(ins), sym("bl")) && (!(al_equal(xavA64UnwindDeliverErr(xavI1(ins), st), ""))))) {
    return (fnName + "@" + al_str(idx) + ": " + xavA64UnwindDeliverErr(xavI1(ins), st));
  } else {
    return xavA64CheckInstPolicy(ins, st, fnEntries, localLbls, strictP, fnName, idx);
  }
}

/**
 * Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
 * which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
 * Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
 * catch-chain and stack addresses in x1..x17 at its exits. "" or why.
 */
/** @param {readonly unknown[]} st @param {string} what @returns {string} */
function xavA64ExitPtrErr(st, what) {
  if ((al_equal(what, "ret") && (!((1n & xavA64AllPtrMask(st)) === 0n)))) {
    return (what + " returns a frame/stack/TC pointer in x0");
  } else {
    return "";
  }
}

/**
 * unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
 * pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
 * the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
 * left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
 * record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
 * unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
 * x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
 * function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
 */
/** @param {readonly unknown[]} st @param {boolean} trapP @returns {bigint} */
function xavA64HdlUnkM(st, trapP) {
  return (67108862n | (xavA64AllPtrMask(st) & (al_truthy(trapP) ? 268435201n : 268435200n)));
}

/**
 * sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
 * label address at the throw (a callee or a trap may leave it as it was).
 */
/** @param {readonly unknown[]} st @param {boolean} trapP @returns {bigint} */
function xavA64HdlSaM(st, trapP) {
  return (65536n | (al_at(st, 25n) & (al_truthy(trapP) ? 268435201n : 268435200n)));
}

/**
 * hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
 * x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
 */
/** @param {readonly unknown[]} st @returns {bigint} */
function xavA64HdlHdlv(st) {
  return (510n | xavA64DeadBits((260352n & (xavA64AllPtrMask(st) ^ -1n))));
}

/**
 * GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
 * x11..x17).
 */
// local
/** @param {bigint} h @returns {bigint} */
function xavA64DeadM(h) {
  return ((((h & xavBit(51n)) === 0n) ? 0n : 256n) | al_wrap((((h >> 52n) & 127n) << 11n)));
}

/** hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m). */
// local
/** @param {bigint} m @returns {bigint} */
function xavA64DeadBits(m) {
  return ((((m & 256n) === 0n) ? 0n : xavBit(51n)) | al_wrap((((m >> 11n) & 127n) << 52n)));
}

/**
 * True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
 * the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
 * stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
 * extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
 * unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @returns {boolean} */
function xavA64DeadSpillP(ins, st) {
  return (
    (al_eq(head(ins), sym("str-x")) || al_eq(head(ins), sym("stur-x")))
      ? (() => {
        const r = xavI1(ins);
        return (
          al_truthy(fixnump(r))
            ? (
              (r >= 0n)
                ? (
                  (r < 18n)
                    ? (
                      (!((xavA64DeadM(al_at(st, 31n)) & xavBit(r)) === 0n))
                        ? (
                          (!((al_at(st, 16n) & xavBit(r)) === 0n))
                            ? (
                              (((al_at(st, 17n) | (al_at(st, 18n) | al_at(st, 19n))) & xavBit(r)) === 0n)
                                ? (
                                  (!(al_at(st, 14n)).has(r))
                                    ? (
                                      (!(al_at(st, 15n)).has(r))
                                        ? (
                                          al_truthy(fixnump(xavI2(ins)))
                                            ? (
                                              al_truthy(fixnump(xavI3(ins)))
                                                ? (() => {
                                                  const [isStk, boff] = xavA64StkBaseOff(xavI2(ins), st);
                                                  const w = al_wrap((boff + xavI3(ins)));
                                                  return (al_truthy(isStk) ? (al_bool(((w & 7n) === 0n)) && al_bool((w >= al_at(st, 0n)))) : null);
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
                    )
                    : null
                )
                : null
            )
            : null
        );
      })()
      : null
  );
}

/**
 * elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
 * eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
 */
/** @param {readonly unknown[]} st @param {boolean} trapP @returns {bigint} */
function xavA64HdlEligM(st, trapP) {
  if (al_truthy(trapP)) {
    return (al_at(st, 22n) & 1n);
  } else {
    return 1n;
  }
}

/**
 * True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
 * which keeps it clear of the far-negative code-address markers.
 */
/** @param {bigint} c @returns {boolean} */
function xavA64K48P(c) {
  return (al_bool((c >= -281474976710656n)) && al_bool((c < 281474976710656n)));
}

/**
 * `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
 * (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
 * without `rd`.
 */
/** @param {XaiIntIntMap} consts @param {bigint} rd @param {bigint} lo @param {bigint} hi @returns {XaiIntIntMap} */
function xavA64PutK48(consts, rd, lo, hi) {
  if ((hi === 0n)) {
    return mapPut(consts, rd, lo);
  } else if ((hi === 65535n)) {
    return mapPut(consts, rd, al_wrap((lo - 281474976710656n)));
  } else {
    return mapDel(consts, rd);
  }
}

/** Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`. */
/** @param {bigint} imm @param {bigint} hw @returns {bigint} */
function xavA64MovwLo(op, imm, hw) {
  const w = ((hw <= 2n) ? al_wrap((imm << (al_wrap((hw * 16n)) & 63n))) : 0n);
  if (al_eq(op, sym("movn"))) {
    return (w ^ 281474976710655n);
  } else {
    return w;
  }
}

/** High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`. */
/** @param {bigint} imm @param {bigint} hw @returns {bigint} */
function xavA64MovwHi(op, imm, hw) {
  const w = ((hw <= 2n) ? 0n : imm);
  if (al_eq(op, sym("movn"))) {
    return (w ^ 65535n);
  } else {
    return w;
  }
}

/**
 * True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
 * tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
 */
// local
/** @param {bigint} r @param {readonly unknown[]} st @returns {boolean} */
function xavA64ForgedCloConstP(r, st) {
  return (
    (al_at(st, 13n)).has(r)
      ? (() => {
        const c = ((al_at(st, 13n)).get(r) ?? null);
        return (al_truthy(xavA64K48P(c)) ? al_bool(((c & 7n) === 4n)) : null);
      })()
      : null
  );
}

/** Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p). */
// local
/** @param {readonly unknown[]} st @param {bigint} r @param {bigint} acc @returns {bigint} */
function xavA64ForgedLanes(st, r, acc) {
  if ((r > 7n)) {
    return acc;
  } else {
    return xavA64ForgedLanes(st, al_wrap((r + 1n)), (al_truthy(xavA64ForgedCloConstP(r, st)) ? (acc | xavBit(r)) : acc));
  }
}

/**
 * "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
 * (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
 * takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
 * returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
 */
/** @param {readonly unknown[]} st @returns {string} */
function xavA64UnwindDeliverErr(tgt, st) {
  if ((!(al_equal(tgt, "rt_unwind_return")))) {
    return "";
  } else if ((!((1n & xavA64AllPtrMask(st)) === 0n))) {
    return "catch-return value x0 is a frame/stack/TC pointer";
  } else if (al_truthy(xavA64ForgedCloConstP(0n, st))) {
    return "catch-return value x0 is a forged closure (an exact tag-4 constant)";
  } else {
    return "";
  }
}

/**
 * Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
 * (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
 */
/** @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @returns {[boolean, readonly unknown[], string]} */
function xavA64TrapUnwindEdges(st, tgt, fnName, idx) {
  const de = xavA64UnwindDeliverErr(tgt, st);
  if (al_equal(de, "")) {
    return xavA64UnwindEdges(st, al_at(st, 26n), fnName, idx, true);
  } else {
    return [null, null, (fnName + "@" + al_str(idx) + ": " + de)];
  }
}

/**
 * Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
 * `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
 * loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
 * multi-value catch-return path emits after publishing its values.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} e @returns {bigint} */
function xavA64CatchUnwindLen(imap, s, e) {
  if ((!((al_wrap((e - s)) >= 4n) &&
    al_equal(al_at(imap, al_wrap((e - 3n))), [sym("mov-rr"), 31n, 16n]) &&
    al_equal(al_at(imap, al_wrap((e - 2n))), [sym("ldr-x"), 16n, 9n, 24n]) &&
    al_equal(al_at(imap, al_wrap((e - 1n))), [sym("br"), 16n])))) {
    return 0n;
  } else if (((al_wrap((e - s)) >= 5n) &&
    al_equal(al_at(imap, al_wrap((e - 5n))), [sym("ldr-x"), 29n, 9n, 8n]) &&
    al_equal(al_at(imap, al_wrap((e - 4n))), [sym("ldr-x"), 16n, 9n, 16n]))) {
    return 5n;
  } else if (al_equal(al_at(imap, al_wrap((e - 4n))), [sym("ldp-off"), 29n, 16n, 9n, 1n])) {
    return 4n;
  } else {
    return 0n;
  }
}

/**
 * "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
 * be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
 * frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
 * dispatch once its count check passes).
 */
/** @param {readonly unknown[]} st @returns {string} */
function xavA64CatchTailErr(st) {
  const pm = (255n & xavA64AllPtrMask(st));
  const fm = xavA64ForgedLanes(st, 0n, 0n);
  if ((!((!((al_at(st, 20n) & 2n) === 0n)) && (!((al_at(st, 17n) & xavBit(9n)) === 0n))))) {
    return "catch unwind tail without verified non-null catch-top in x9";
  } else if (al_truthy(xavA64HstkLiveP(al_at(st, 26n)))) {
    return "catch unwind tail with own catch record still installed";
  } else if ((!(pm === 0n))) {
    return ("catch unwind tail delivers a frame/stack/TC pointer in x" + al_str(xavFirstBitLoop(pm, 0n)));
  } else if ((!(fm === 0n))) {
    return ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" + al_str(xavFirstBitLoop(fm, 0n)));
  } else {
    return "";
  }
}

/**
 * Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
 * (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
 * A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
 * stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
 * them or saves and restores them around a large-offset frame access.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} nst @returns {readonly unknown[]} */
function xavA64StepPost(ins, st, nst) {
  const op = head(ins);
  const n1 = (
    al_truthy(xavA64DeadSpillP(ins, st))
      ? (() => {
        const [_s, boff] = xavA64StkBaseOff(xavI2(ins), st);
        const w = al_wrap((boff + xavI3(ins)));
        return mapPut(nst, 23n, mapPut(al_at(nst, 23n), w, (al_map_get_or(al_at(nst, 23n), w, 0n) | 4n)));
      })()
      : nst
  );
  const n2 = xavA64HdlvPost(ins, st, n1);
  if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")))) {
    return mapPut(mapPut(n2, 16n, (al_at(n2, 16n) | 196608n)), 31n, (al_at(n2, 31n) | xavA64DeadBits(196608n)));
  } else {
    return n2;
  }
}

/**
 * Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
 * afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
 * [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
 * 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
 * x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
 * holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
 * delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
 * the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
 * the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
 * prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
 * and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
 * frame.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} nst @returns {readonly unknown[]} */
function xavA64HdlvPost(ins, st, nst) {
  const h = al_at(st, 31n);
  if (((h === 0n) && (!(al_eq(head(ins), sym("ldr-x")))) && (!(al_eq(head(ins), sym("ldur-x")))))) {
    return nst;
  } else {
    const hl = (
      (al_truthy(al_at(nst, 1n)) && al_truthy(al_at(nst, 2n)) && (al_at(st, 3n) === al_at(nst, 3n)))
        ? (h & 2251799813685247n)
        : 0n
    );
    const n2 = mapPut(nst, 31n, (((hl === 0n) ? 0n : xavA64HdlvNext(ins, st, hl)) | xavA64HdlvDead(ins, st, h)));
    if (((!(hl === 0n)) && al_truthy(xavA64HdlvReviveP(ins, st, hl)))) {
      const d = xavI1(ins);
      return mapPut(mapPut(n2, 16n, (al_at(n2, 16n) & (xavBit(d) ^ 2147483647n))), 22n, (
        al_truthy(xavA64EligRegP(xavI3(ins), al_at(st, 22n)))
          ? (al_at(n2, 22n) | xavBit(d))
          : al_at(n2, 22n)
      ));
    } else {
      return n2;
    }
  }
}

/**
 * Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
 * register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
 * the destination dead (a stale word below sp keeps its mark but grants no spill permission).
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} h @returns {bigint} */
function xavA64HdlvDead(ins, st, h) {
  const op = head(ins);
  const dm = xavA64DeadM(h);
  const d = (dm & (xavA64GprWriteMask(ins) ^ -1n));
  const rd = (
    ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")) || al_eq(op, sym("mov-rr"))) &&
      al_truthy(fixnump(xavI1(ins))))
      ? xavI1(ins)
      : -1n
  );
  return xavA64DeadBits(((!((rd >= 0n) && (rd < 18n) && al_truthy(fixnump(xavI2(ins))))) ? d : (al_eq(op, sym("mov-rr")) ? (((xavI2(ins) < 18n) && (!((dm & xavBit(xavI2(ins))) === 0n))) ? (d | xavBit(rd)) : d) : ((!al_truthy(fixnump(xavI3(ins)))) ? d : (() => {
    const [isStk, boff] = xavA64StkBaseOff(xavI2(ins), st);
    const w = al_wrap((boff + xavI3(ins)));
    if ((al_truthy(isStk) &&
      (w >= al_at(st, 0n)) &&
      ((al_map_get_or(al_at(st, 23n), w, 0n) & 4n) === 4n))) {
      return (d | xavBit(rd));
    } else {
      return d;
    }
  })()))));
}

/**
 * Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
 * only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
 * edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
 */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {bigint} */
function xavA64HdlvMerge(a, b) {
  const ha = al_at(a, 31n);
  const hb = al_at(b, 31n);
  return (((ha & hb) & 2251799813685247n) | xavA64DeadBits(((al_at(a, 16n) | al_at(b, 16n)) & ((xavA64DeadM(ha) | (xavA64AllPtrMask(a) ^ -1n)) & (xavA64DeadM(hb) | (xavA64AllPtrMask(b) ^ -1n))))));
}

/**
 * True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
 * satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
 * a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} h @returns {boolean} */
function xavA64HdlvReviveP(ins, st, h) {
  return (
    al_eq(head(ins), sym("csel"))
      ? (
        al_equal(xavI4(ins), "gt")
          ? (
            (!((h & 2048n) === 0n))
              ? (() => {
                const d = xavI1(ins);
                const k = xavI2(ins);
                const s = xavI3(ins);
                return (
                  al_truthy(fixnump(d))
                    ? (
                      (d >= 0n)
                        ? (
                          (d < 31n)
                            ? (
                              al_truthy(fixnump(k))
                                ? (
                                  (k >= 1n)
                                    ? (
                                      (k <= ((h >> 12n) & 7n))
                                        ? (
                                          (!((h & xavBit(k)) === 0n))
                                            ? (
                                              al_truthy(fixnump(s))
                                                ? (
                                                  al_bool((s >= 0n)) &&
                                                  (al_bool((s < 31n)) && al_bool((((xavA64AllPtrMask(st) | al_at(st, 25n)) & xavBit(s)) === 0n)))
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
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
              })()
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
 * retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
 * the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} h @returns {bigint} */
function xavA64HdlvNext(ins, st, h) {
  const wm = xavA64GprWriteMask(ins);
  const dlv = (h & (254n & (wm ^ 2147483647n)));
  const keep = ((wm ^ 2147483647n) & 262143n);
  const fresh = al_bool((!((h & 256n) === 0n)));
  if (((dlv === 0n) || al_eq(head(ins), sym("bl")) || al_eq(head(ins), sym("blr")))) {
    return 0n;
  } else {
    const [mr, cr] = xavA64HdlvLoads(ins, st, fresh, ((h >> 15n) & keep), ((h >> 33n) & keep));
    return (dlv | (((al_truthy(fresh) && (!(al_truthy(xavA64HdlvMvStoreP(ins, st))))) ? 256n : 0n) | ((h & 512n) | (xavA64HdlvFlags(ins, st, h) | (al_wrap((mr << 15n)) | al_wrap((cr << 33n)))))));
  }
}

/** True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer). */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @returns {boolean} */
function xavA64HdlvMvStoreP(ins, st) {
  const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
  return (
    al_truthy(isSt)
      ? (() => {
        const [isTc, toff] = xavA64TcBaseOff(base, al_at(st, 14n));
        return (
          al_truthy(isTc)
            ? (al_bool((al_wrap((toff + lo)) < 232n)) && al_bool((al_wrap((toff + hi)) > 216n)))
            : null
        );
      })()
      : null
  );
}

/**
 * Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
 * a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
 * distinct destinations, through x28 or an exact TC pointer) records its destination.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} mr @param {bigint} cr @returns {[bigint, bigint]} */
function xavA64HdlvLoads(ins, st, fresh, mr, cr) {
  const op = head(ins);
  if ((!(al_truthy(fresh) &&
    (al_eq(op, sym("ldr-x")) ||
      al_eq(op, sym("ldur-x")) ||
      (al_eq(op, sym("ldp-off")) && (!(al_equal(xavI1(ins), xavI2(ins))))))))) {
    return [mr, cr];
  } else {
    const [isTc, toff] = xavA64TcBaseOff((al_eq(op, sym("ldp-off")) ? xavI3(ins) : xavI2(ins)), al_at(st, 14n));
    if ((!al_truthy(isTc))) {
      return [mr, cr];
    } else {
      const t0 = al_wrap((toff + (al_eq(op, sym("ldp-off")) ? al_wrap((8n * xavI4(ins))) : xavI3(ins))));
      const b1 = ((xavI1(ins) < 18n) ? xavBit(xavI1(ins)) : 0n);
      const b2 = ((al_eq(op, sym("ldp-off")) && (xavI2(ins) < 18n)) ? xavBit(xavI2(ins)) : 0n);
      return [(mr | (((t0 === 224n) ? b1 : 0n) | ((t0 === 216n) ? b2 : 0n))), (cr | (((t0 === 216n) ? b1 : 0n) | ((t0 === 208n) ? b2 : 0n)))];
    }
  }
}

/**
 * Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
 * with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
 * min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
 * does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} h @returns {bigint} */
function xavA64HdlvFlags(ins, st, h) {
  const op = head(ins);
  switch (op) {
    case sym("movz"):
    case sym("mov-rr"):
    case sym("csel"):
    {
      return (h & 31744n);
    }
    case sym("cmp-r"):
    {
      const a = xavI1(ins);
      const b = xavI2(ins);
      const mr = (h >> 15n);
      if ((al_truthy(al_at(st, 1n)) &&
        al_truthy(al_at(st, 2n)) &&
        (((b === 29n) && (a < 18n) && (!((mr & xavBit(a)) === 0n))) ||
          ((a === 29n) && (b < 18n) && (!((mr & xavBit(b)) === 0n)))))) {
        return 1024n;
      } else {
        return 0n;
      }
    }
    case sym("ccmp-i"):
    case sym("cmp-i"):
    {
      const c = xavI1(ins);
      const j = xavI2(ins);
      if ((al_truthy(fixnump(c)) &&
        (c < 18n) &&
        (!(((h >> 33n) & xavBit(c)) === 0n)) &&
        al_truthy(fixnump(j)) &&
        (j >= 0n) &&
        al_truthy((
          al_eq(op, sym("cmp-i"))
            ? al_bool((!((h & 512n) === 0n)))
            : (
              al_equal(xavI3(ins), 4n) &&
              (
                (al_equal(xavI4(ins), "eq") && al_bool((!((h & 1024n) === 0n)))) ||
                (al_equal(xavI4(ins), "gt") && al_bool((!((h & 2048n) === 0n))))
              )
            )
        )))) {
        return (2048n | al_wrap((((j < 7n) ? j : 7n) << 12n)));
      } else {
        return 0n;
      }
    }
    default:
    {
      return 0n;
    }
  }
}

/**
 * xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
 * the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
 */
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} e @param {readonly unknown[]} st @returns {[readonly unknown[], readonly unknown[]]} */
function xavA64RefineBranchMv(imap, s, e, st) {
  const [stT, stF] = xavA64RefineBranch(imap, s, e, st);
  const ins0 = al_at(imap, al_wrap((e - 1n)));
  if (((!(al_eq(head(ins0), sym("bcond")))) || ((al_at(st, 31n) & 1024n) === 0n))) {
    return [stT, stF];
  } else if (al_equal(xavI1(ins0), "ne")) {
    return [stT, xavA64StSetBit(stF, 31n, 512n)];
  } else if (al_equal(xavI1(ins0), "eq")) {
    return [xavA64StSetBit(stT, 31n, 512n), stF];
  } else {
    return [stT, stF];
  }
}

