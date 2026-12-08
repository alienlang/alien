// [Alien pure view (js) | 17 fns, 0 structs | 0 effectful]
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
  if (((lmod === null) || (!(pairp(fent) && (xavListLen(fent) === 7n))))) {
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
 * a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
 * unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
 * register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
 * ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
 * or a register-offset load with an x28 or TC pointer base or index); 0 neither.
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
        (al_truthy(al_at(st, 2n)) && (lo < al_wrap((al_at(st, 3n) + 8n))) && (hi > al_at(st, 3n))))) {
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
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with read (`ro` or `rw`) access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregReadableP(enc) {
  switch (enc) {
    case 16389n:
    case 16432n:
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

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with write (`wo` or `rw`) access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregWritableP(enc) {
  switch (enc) {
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

/** Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op. */
/** @param {readonly unknown[]} ins @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64ChkD4aOp(ins, fnName, idx) {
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
    default:
    {
      return (fnName + "@" + al_str(idx) + ": unknown D4a privileged opcode: " + al_str(op));
    }
  }
}

/**
 * Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, refuse any FP/SIMD
 * load that may read a saved frame link or a private TC word, then run `xav-a64-check-inst-policy`. "" or why.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {XaiStrSet} fnEntries @param {XaiStrSet} localLbls @param {boolean} strictP @param {string} fnName @param {bigint} idx @param {bigint} t2InB @returns {string} */
function xavA64InstPolicyErr(ins, st, fnEntries, localLbls, strictP, fnName, idx, t2InB) {
  const k = (al_truthy(xavA64FpLoadOpP(head(ins))) ? xavA64LinkLoadKind(ins, st, t2InB) : 0n);
  if ((al_truthy(strictP) && al_truthy(xavA64D4aPrivOpP(head(ins))))) {
    return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(head(ins)));
  } else if ((k === 1n)) {
    return (fnName + "@" + al_str(idx) + ": saved frame link escapes into an FP/SIMD register");
  } else if ((k === 2n)) {
    return (fnName + "@" + al_str(idx) + ": private thread-context word escapes into an FP/SIMD register");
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

