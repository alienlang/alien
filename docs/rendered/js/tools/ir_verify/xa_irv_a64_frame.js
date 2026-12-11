// [Alien pure view (js) | 134 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_map_fold(fn, init, m) { // unordered fold calling fn(acc, k, v) for each entry
  if (typeof fn !== "function") throw new TypeError("map-fold: expected function");
  if (!(m instanceof Map)) throw new TypeError("map-fold: expected map");
  let acc = init;
  for (const [k, v] of m.entries()) acc = fn(acc, k, v);
  return acc;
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
          : (
            (r === 30n)
              ? true
              : al_or(xavA64TcRegP(r, st), () => ((al_at(st, 15n)).has(r) ? true : xavA64UnkPtrRegP(r, st)))
          )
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

/** Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`). */
// local
/** @param {bigint} n @returns {bigint} */
function xavT2A64CountGprs(tys, n) {
  if (((!pairp(tys)) || (n >= 8n))) {
    return n;
  } else if ((al_truthy(xavT2RepFpP(head(tys))) || al_truthy(xavT2RepSimdP(head(tys))))) {
    return xavT2A64CountGprs(tail(tys), n);
  } else {
    return xavT2A64CountGprs(tail(tys), al_wrap((n + 1n)));
  }
}

/**
 * Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
 * its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
 * `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
 */
// local
/** @param {XaiStrIntMap} rmvM @param {XaiStrIntMap} pmM @returns {[XaiStrIntMap, XaiStrIntMap]} */
function xavT2A64AirMapsLoop(fents, posAfns, fmap, rmvM, pmM) {
  if ((!pairp(fents))) {
    return [rmvM, pmM];
  } else {
    const fe = head(fents);
    const pafn = (pairp(posAfns) ? head(posAfns) : null);
    const nextP = (pairp(posAfns) ? tail(posAfns) : null);
    const fnName = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : null);
    if ((!stringp(fnName))) {
      return xavT2A64AirMapsLoop(tail(fents), nextP, fmap, rmvM, pmM);
    } else {
      const [ok, _msg, afn] = xavT2BindOneAirFn(fe, fnName, fmap, pafn, true);
      if (((!al_truthy(ok)) || (afn === null))) {
        return xavT2A64AirMapsLoop(tail(fents), nextP, fmap, rmvM, pmM);
      } else {
        const parts = xavT2AirFnParts(afn);
        const ng = ((parts === null) ? 8n : xavT2A64CountGprs(nth(0n, parts), 0n));
        const pm = al_wrap((xavBit(ng) - 1n));
        const conv = ((parts === null) ? "legacy" : xavT2AirConv(nth(2n, parts)));
        const kr = (
          ((!(parts === null)) && al_truthy(xavT2ConvHasP(conv, "raw-mv")))
            ? xavT2A64CountGprs(nth(1n, parts), 0n)
            : 0n
        );
        return xavT2A64AirMapsLoop(tail(fents), nextP, fmap, ((kr >= 2n) ? mapPut(rmvM, fnName, al_wrap((xavBit(kr) - 1n))) : rmvM), mapPut(pmM, fnName, pm));
      }
    }
  }
}

/** Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent). */
/** @returns {[XaiStrIntMap, XaiStrIntMap]} */
function xavT2A64AirMaps(fents, lmod) {
  const afns = ((lmod === null) ? null : xavT2LmodFuncs(lmod));
  if (((afns === null) || (!pairp(fents)))) {
    return [new Map(), new Map()];
  } else {
    return xavT2A64AirMapsLoop(fents, ((xavListLen(fents) === xavListLen(afns)) ? afns : null), xavT2AirFnMap(afns, new Map()), new Map(), new Map());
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
        (al_truthy(al_at(st, 2n)) && (lo < al_wrap((al_at(st, 3n) + 16n))) && (hi > al_at(st, 3n))) ||
        ((al_at(st, 21n) < 0n) && (lo < al_wrap((al_at(st, 21n) + 16n))) && (hi > al_at(st, 21n))) ||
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
    } else if (((b === 29n) || (b === 30n) || al_truthy(xavA64UnkPtrRegP(b, st)))) {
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
 * Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
 * `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64UnwrittenReadErr(ins, st, fnName, idx) {
  const u = al_at(st, 32n);
  if ((u === null)) {
    return "";
  } else {
    const op = head(ins);
    switch (op) {
      case sym("ldur-x"):
      case sym("ldr-x"):
      case sym("ldur-w"):
      case sym("ldr-w"):
      case sym("ldursw-x"):
      case sym("ldrsw-x"):
      case sym("ldur-h"):
      case sym("ldr-h"):
      case sym("ldursh-x"):
      case sym("ldrsh-x"):
      case sym("ldur-b"):
      case sym("ldr-b"):
      case sym("ldursb-x"):
      case sym("ldrsb-x"):
      case sym("ldur-d"):
      case sym("ldr-d"):
      case sym("ldur-s"):
      case sym("ldr-s"):
      case sym("ldur-q"):
      case sym("ldr-q"):
      case sym("ldp-off"):
      case sym("ldp-post"):
      case sym("ldp-d-off"):
      case sym("ldp-q-off"):
      case sym("ldar-x"):
      case sym("ldar-w"):
      case sym("ldar-h"):
      case sym("ldar-b"):
      case sym("ldaxr-x"):
      case sym("ldaxr-w"):
      case sym("ldaxr-h"):
      case sym("ldaxr-b"):
      {
        if ((al_equal(ins, [sym("ldp-post"), 29n, 30n, 31n, 2n]) ||
          al_equal(ins, [sym("ldp-post"), 9n, 30n, 31n, 2n]))) {
          return "";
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
          const w = xavA64LoadWidth(op);
          const [isStk, boff] = xavA64StkBaseOff(b, st);
          if ((!al_truthy(isStk))) {
            return "";
          } else {
            const lo = al_wrap((boff + off));
            const hi = al_wrap((lo + w));
            if (al_truthy(xavUsHitP(u, lo, hi))) {
              return (fnName + "@" + al_str(idx) + ": read of unwritten stack bytes [" + al_str(lo) + ".." + al_str(hi) + ")");
            } else {
              return "";
            }
          }
        }
      }
      default:
      {
        return "";
      }
    }
  }
}

/**
 * Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
 * or `-1` when `r` has no proven bound.
 */
// local
/** @param {readonly unknown[]} st @param {bigint} r @returns {bigint} */
function xavA64StagedMaxCnt(st, r) {
  const hasU = al_bool((!((al_at(st, 7n) & xavBit(r)) === 0n)));
  const u1 = (al_truthy(hasU) ? al_wrap((((al_at(st, 6n)).get(r) ?? null) - 1n)) : -1n);
  const hasC = (
    al_bool((al_at(st, 13n)).has(r)) &&
    (
      al_bool((((al_at(st, 13n)).get(r) ?? null) >= 0n)) &&
      al_bool((((al_at(st, 13n)).get(r) ?? null) <= 65536n))
    )
  );
  const u2 = (al_truthy(hasC) ? ((al_at(st, 13n)).get(r) ?? null) : -1n);
  if ((al_truthy(hasU) && al_truthy(hasC))) {
    if ((u1 < u2)) {
      return u1;
    } else {
      return u2;
    }
  } else if (al_truthy(hasU)) {
    return u1;
  } else if (al_truthy(hasC)) {
    return u2;
  } else {
    return -1n;
  }
}

/**
 * Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
 * `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
 * `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
 * lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
 * (`eslots` bits 4 or 8). "" or why.
 */
/** @param {readonly unknown[]} st @param {bigint} cntReg @param {bigint} baseReg @param {string} tgt @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64StagedWindowErr(st, cntReg, baseReg, tgt, fnName, idx) {
  const pm = (xavA64AllPtrMask(st) | al_at(st, 33n));
  const maxCnt = xavA64StagedMaxCnt(st, cntReg);
  if ((!((pm & xavBit(cntReg)) === 0n))) {
    return (fnName + "@" + al_str(idx) + ": frame/stack/TC pointer passed as staged-array count in x" + al_str(cntReg) + " to " + tgt);
  } else if ((maxCnt < 0n)) {
    return (fnName + "@" + al_str(idx) + ": staged-array count in x" + al_str(cntReg) + " has no proven upper bound for " + tgt);
  } else if ((maxCnt <= 0n)) {
    return "";
  } else {
    const [isStk, boff] = xavA64StkBaseOff(baseReg, st);
    if ((!al_truthy(isStk))) {
      return (fnName + "@" + al_str(idx) + ": staged-array base in x" + al_str(baseReg) + " is not a tracked own-stack pointer for " + tgt);
    } else {
      const end = al_wrap((boff + al_wrap((8n * maxCnt))));
      const lim = ((al_truthy(al_at(st, 1n)) || al_truthy(al_at(st, 2n))) ? al_at(st, 3n) : 0n);
      const x9s = al_at(st, 21n);
      if ((!((boff & 7n) === 0n))) {
        return (fnName + "@" + al_str(idx) + ": staged-array base [" + al_str(boff) + "] is not 8-byte aligned for " + tgt);
      } else if ((boff < al_at(st, 0n))) {
        return (fnName + "@" + al_str(idx) + ": staged-array base [" + al_str(boff) + "] below allocated stack sp for " + tgt);
      } else if ((end > lim)) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [" + al_str(boff) + ".." + al_str(end) + ") overlaps saved x29/x30 or caller frame for " + tgt);
      } else if (((x9s < 0n) && (boff < al_wrap((x9s + 16n))) && (end > x9s))) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [" + al_str(boff) + ".." + al_str(end) + ") overlaps saved x9/x30 spill for " + tgt);
      } else if (al_truthy(xavUsHitP(al_at(st, 32n), boff, end))) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [" + al_str(boff) + ".." + al_str(end) + ") contains unwritten stack bytes for " + tgt);
      } else if (al_truthy(xavA64WordBitOverlapP(al_at(st, 23n), boff, end, 12n))) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [" + al_str(boff) + ".." + al_str(end) + ") contains dead scratch spill for " + tgt);
      } else {
        return "";
      }
    }
  }
}

/** Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`. */
// local
/** @param {bigint} bad @param {bigint} pmPtr @param {string} tgt @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx) {
  const r = xavFirstBitLoop(bad, 0n);
  return (fnName + "@" + al_str(idx) + ": " + (
    (!((pmPtr & xavBit(r)) === 0n))
      ? "frame/stack/TC pointer passed in x"
      : "call-clobbered dead register passed in x"
  ) + al_str(r) + " to " + tgt);
}

/**
 * Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
 * enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
 * rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
 * helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
 */
// local
/** @param {string} tgt @param {readonly unknown[]} st @param {readonly unknown[]} ctx @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64RtArgErr(tgt, st, ctx, fnName, idx) {
  const pmPtr = xavA64AllPtrMask(st);
  const pm = (pmPtr | (al_at(st, 33n) & 2147483647n));
  const pm8 = (pm & 255n);
  if ((!(al_truthy(xavStrStartsWithP(tgt, "rt_"))))) {
    const pe = (
      (pm8 === 0n)
        ? ""
        : (() => {
          const am = al_at(ctx, 0n);
          const rmvM = al_at(ctx, 1n);
          const cfgm = al_at(ctx, 2n);
          const t2Pm = al_at(ctx, 5n);
          const hasT2 = (al_bool((!(t2Pm === null))) && al_bool(t2Pm.has(tgt)));
          const pmCap = (al_truthy(hasT2) ? (t2Pm.get(tgt) ?? null) : 255n);
          const need = ((al_truthy(hasT2) && (!(rmvM === null)) && rmvM.has(tgt)) ? pmCap : (((!(am === null)) && am.has(tgt)) ? ((am.get(tgt) ?? null) & pmCap) : (((am === null) && (!(cfgm === null)) && cfgm.has(tgt)) ? (((pm8 & pmCap) === 0n) ? 0n : (xavA64ArgMaskFor(tgt, cfgm) & pmCap)) : pmCap)));
          const bad = (pm8 & need);
          if ((bad === 0n)) {
            return "";
          } else {
            return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx);
          }
        })()
    );
    if (al_equal(pe, "")) {
      return xavA64SaParamStoreErr(tgt, st, ctx, fnName, idx);
    } else {
      return pe;
    }
  } else if (al_equal(tgt, "rt_call_clo")) {
    const we = xavA64StagedWindowErr(st, 1n, 2n, tgt, fnName, idx);
    if ((!(al_equal(we, "")))) {
      return we;
    } else if ((!((pm8 & 1n) === 0n))) {
      return xavA64ArgBadMsg(1n, pmPtr, tgt, fnName, idx);
    } else {
      return xavA64SaIndDispErr(tgt, st, ctx, 1n, 2n, 0n, fnName, idx);
    }
  } else if (al_truthy(xavRtVariadicNameP(tgt))) {
    const we = xavA64StagedWindowErr(st, 0n, 1n, tgt, fnName, idx);
    if ((al_equal(we, "") && (al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply")))) {
      return xavA64SaIndDispErr(tgt, st, ctx, 0n, 1n, 1n, fnName, idx);
    } else {
      return we;
    }
  } else if (al_equal(tgt, "rt_arena_unwind_to")) {
    if (((!((al_at(st, 20n) & 2n) === 0n)) && (!((al_at(st, 17n) & 2n) === 0n)))) {
      return "";
    } else {
      return (fnName + "@" + al_str(idx) + ": rt_arena_unwind_to called without verified non-null catch top in x1");
    }
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    const bad = (pm8 & 15n);
    if ((bad === 0n)) {
      return "";
    } else {
      return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx);
    }
  } else if (al_equal(tgt, "rt_tail_guard_chk")) {
    const bad = (pm & 2049n);
    if ((bad === 0n)) {
      return "";
    } else {
      return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx);
    }
  } else if ((pm8 === 0n)) {
    return "";
  } else if (al_equal(tgt, "rt_err_i64_val")) {
    if (((pm8 & 1n) === 0n)) {
      return "";
    } else {
      return xavA64ArgBadMsg(1n, pmPtr, tgt, fnName, idx);
    }
  } else if ((al_equal(tgt, "rt_tail_guard") ||
    al_equal(tgt, "rt_unwind_return") ||
    al_truthy(xavA64TrapLblP(tgt)))) {
    return "";
  } else {
    const ar = xavAmirRtArity(tgt);
    const bad = ((ar <= 0n) ? 0n : (pm8 & al_wrap((al_wrap((1n << (ar & 63n))) - 1n))));
    if ((bad === 0n)) {
      return "";
    } else {
      return xavA64ArgBadMsg(bad, pmPtr, tgt, fnName, idx);
    }
  }
}

/**
 * True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
 * (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
 */
// local
/** @param {bigint} k @param {readonly unknown[]} st @returns {boolean} */
function xavA64CloEligOkP(k, st) {
  if ((k === 1n)) {
    return xavA64EligRegP(0n, al_at(st, 22n));
  } else {
    return (
      (al_bool((al_at(st, 13n)).has(0n)) && al_bool((((al_at(st, 13n)).get(0n) ?? null) === 0n))) ||
      (
        al_bool((al_at(st, 15n)).has(1n)) &&
        al_bool(((al_map_get_or(al_at(st, 23n), ((al_at(st, 15n)).get(1n) ?? null), 0n) & 1n) === 1n))
      )
    );
  }
}

/**
 * True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
 * staged-array window (used for `rt_tail_guard` targets).
 */
/** @param {bigint} k @param {readonly unknown[]} st @returns {boolean} */
function xavA64CloDispOkP(k, st) {
  return (
    al_truthy(xavA64CloEligOkP(k, st))
      ? (
        (k === 1n)
          ? (
            al_bool((((xavA64AllPtrMask(st) | al_at(st, 33n)) & 1n) === 0n)) &&
            al_equal(xavA64StagedWindowErr(st, 1n, 2n, "rt_call_clo", "", 0n), "")
          )
          : al_equal(xavA64StagedWindowErr(st, 0n, 1n, "rt_b_funcall", "", 0n), "")
      )
      : null
  );
}

/**
 * Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
 * checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
 */
// local
/** @param {readonly unknown[]} st @param {readonly unknown[]} ctx @param {bigint} m10 @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64TgArgErr(st, ctx, m10, fnName, idx) {
  const pmPtr = xavA64AllPtrMask(st);
  const pm = (pmPtr | (al_at(st, 33n) & 2147483647n));
  const pm8 = (pm & 255n);
  if ((!((pm & 2048n) === 0n))) {
    return xavA64ArgBadMsg(2048n, pmPtr, "rt_tail_guard", fnName, idx);
  } else if ((m10 === xavA64DispMark(1n))) {
    return xavA64SaIndDispErr("rt_call_clo", st, ctx, 1n, 2n, 0n, fnName, idx);
  } else if ((m10 === xavA64DispMark(2n))) {
    return xavA64SaIndDispErr("rt_b_funcall", st, ctx, 0n, 1n, 1n, fnName, idx);
  } else if (((!((al_at(st, 12n) & xavBit(10n)) === 0n)) &&
    (!((al_at(st, 11n) & xavBit(9n)) === 0n)) &&
    al_truthy(xavA64EnvWrP(st, 10n)))) {
    const am = (
      ((!(pm8 === 0n)) || (!(al_at(al_at(ctx, 9n), 4n) === 0n)))
        ? xavEnvACloUse(al_at(ctx, 3n), al_wrap((idx - 1n)), 32n, 10n, true)
        : 0n
    );
    const bad = (pm8 & am);
    if ((!(bad === 0n))) {
      return xavA64ArgBadMsg(bad, pmPtr, "rt_tail_guard", fnName, idx);
    } else {
      return xavA64SaIndStoreErr(st, ctx, am, fnName, idx, "rt_tail_guard");
    }
  } else {
    const tg = (
      (al_at(ctx, 3n) === null)
        ? null
        : xavA64BlkRegSrc(al_at(ctx, 3n), al_wrap((idx - 1n)), 10n, 256n, true)
    );
    if (stringp(tg)) {
      return xavA64RtArgErr(tg, st, ctx, fnName, idx);
    } else if ((!(pm8 === 0n))) {
      return xavA64ArgBadMsg(pm8, pmPtr, "rt_tail_guard", fnName, idx);
    } else {
      return xavA64SaIndStoreErr(st, ctx, 255n, fnName, idx, "rt_tail_guard");
    }
  }
}

/** Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args). */
/** @param {readonly unknown[]} st @param {XaiStrSet} fnEntries @param {readonly unknown[]} ctx @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64SinkErr(tgt, st, fnEntries, ctx, fnName, idx) {
  const consts = al_at(st, 13n);
  if ((!stringp(tgt))) {
    return "";
  } else if ((al_truthy(xavA64EnvFnP(tgt, fnEntries)) &&
    (!(al_equal(tgt, fnName) && al_truthy(xavA64EnvEnP(st)))))) {
    return (fnName + "@" + al_str(idx) + ": function " + tgt + " reads x9 as its closure environment but is entered " + xavA64EnvEntryWhy(st, al_equal(tgt, fnName)));
  } else if ((al_equal(tgt, "rt_tail_guard") &&
    (al_map_get_or(consts, 10n, 0n) === xavA64EnvEntryMark()) &&
    al_truthy(xavA64EnvX9OkP(st)))) {
    return (fnName + "@" + al_str(idx) + ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure" + " environment, entered directly, not through the code word of its own closure");
  } else if ((xavA64CloDispKind(tgt) > 0n)) {
    if ((!(al_truthy(xavA64CloEligOkP(xavA64CloDispKind(tgt), st))))) {
      return (fnName + "@" + al_str(idx) + ": closure dispatcher " + tgt + " called with an unverified closure value in " + ((xavA64CloDispKind(tgt) === 1n) ? "x0" : "argv[0]"));
    } else {
      return xavA64RtArgErr(tgt, st, ctx, fnName, idx);
    }
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    const ae = xavA64RtArgErr(tgt, st, ctx, fnName, idx);
    if ((!(al_equal(ae, "")))) {
      return ae;
    } else if ((consts.has(0n) &&
      (((consts.get(0n) ?? null) === xavA64FnEntryMark()) ||
        ((consts.get(0n) ?? null) === xavA64EnvEntryMark()) ||
        ((consts.get(0n) ?? null) === xavA64SelfEntryMark())))) {
      return "";
    } else {
      return (fnName + "@" + al_str(idx) + ": rt_alloc_clo code pointer x0 is not a verified function entry");
    }
  } else if ((al_equal(tgt, "rt_tail_guard") &&
    (!((al_at(st, 12n) & xavBit(10n)) === 0n)) &&
    (!((al_at(st, 11n) & xavBit(9n)) === 0n)) &&
    (!(al_truthy(xavA64EnvWrP(st, 10n)))))) {
    return (fnName + "@" + al_str(idx) + ": rt_tail_guard through x10 with the code word of a guarded closure other than the" + " closure environment x9 (mixed closure code word and environment)");
  } else if (al_equal(tgt, "rt_tail_guard")) {
    const m10 = al_map_get_or(consts, 10n, 0n);
    if ((((!((al_at(st, 12n) & xavBit(10n)) === 0n)) &&
        (!((al_at(st, 11n) & xavBit(9n)) === 0n)) &&
        al_truthy(xavA64EnvWrP(st, 10n))) ||
      (m10 === xavA64FnEntryMark()) ||
      ((m10 === xavA64SelfEntryMark()) && al_truthy(xavA64EnvEnP(st))) ||
      ((m10 === xavA64DispMark(1n)) && al_truthy(xavA64CloDispOkP(1n, st))) ||
      ((m10 === xavA64DispMark(2n)) && al_truthy(xavA64CloDispOkP(2n, st))))) {
      return xavA64TgArgErr(st, ctx, m10, fnName, idx);
    } else {
      return (fnName + "@" + al_str(idx) + ": rt_tail_guard target x10 is not a verified closure code word or function entry");
    }
  } else {
    return xavA64RtArgErr(tgt, st, ctx, fnName, idx);
  }
}

/**
 * True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
 * an own aligned stack word inside `[sp, lim)`.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @returns {boolean} */
function xavA64CdOwnSpillP(ins, st) {
  const op = head(ins);
  return (
    (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")) || al_eq(op, sym("stp-off")))
      ? (
        al_truthy((() => {
          const cd = al_at(st, 33n);
          const r1 = xavI1(ins);
          return (
            (al_bool((r1 >= 0n)) && (al_bool((r1 < 31n)) && al_bool((!((cd & xavBit(r1)) === 0n))))) ||
            (
              al_eq(op, sym("stp-off")) &&
              (
                al_bool((xavI2(ins) >= 0n)) &&
                (al_bool((xavI2(ins) < 31n)) && al_bool((!((cd & xavBit(xavI2(ins))) === 0n))))
              )
            )
          );
        })())
          ? (() => {
            const [isSt, sb, lo, hi] = xavA64StoreSpan(ins);
            return (
              al_truthy(isSt)
                ? (
                  al_truthy(fixnump(sb))
                    ? (() => {
                      const [isStk, boff] = xavA64StkBaseOff(sb, st);
                      const elo = al_wrap((boff + lo));
                      const ehi = al_wrap((boff + hi));
                      const lim = ((al_truthy(al_at(st, 1n)) || al_truthy(al_at(st, 2n))) ? al_at(st, 3n) : 0n);
                      return (
                        al_truthy(isStk)
                          ? (al_bool(((elo & 7n) === 0n)) && (al_bool((elo >= al_at(st, 0n))) && al_bool((ehi <= lim))))
                          : null
                      );
                    })()
                    : null
                )
                : null
            );
          })()
          : null
      )
      : null
  );
}

/** Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`. */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} nst @returns {readonly unknown[]} */
function xavA64MarkCdOwn(ins, st, nst) {
  const [_s, sb, lo, _hi] = xavA64StoreSpan(ins);
  const [_k, boff] = xavA64StkBaseOff(sb, st);
  const cd = al_at(st, 33n);
  const w0 = al_wrap((boff + lo));
  const es0 = al_at(nst, 23n);
  const r1 = xavI1(ins);
  const es1 = (
    ((r1 < 31n) && (!((cd & xavBit(r1)) === 0n)))
      ? mapPut(es0, w0, (al_map_get_or(es0, w0, 0n) | 8n))
      : es0
  );
  const es2 = (
    (al_eq(head(ins), sym("stp-off")) &&
      (xavI2(ins) < 31n) &&
      (!((cd & xavBit(xavI2(ins))) === 0n)))
      ? mapPut(es1, al_wrap((w0 + 8n)), (al_map_get_or(es1, al_wrap((w0 + 8n)), 0n) | 8n))
      : es1
  );
  if (al_eq(es2, es0)) {
    return nst;
  } else {
    return mapPut(mapPut(nst, 23n, es2), 33n, (al_at(nst, 33n) | 2147483648n));
  }
}

/**
 * Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
 * into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} base @param {bigint} lo @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64CheckPtrEscape(ins, st, base, lo, fnName, idx) {
  const op = head(ins);
  const vrm = (() => {
    switch (op) {
      case sym("casal-x"):
      case sym("casal-w"):
      case sym("casal-h"):
      case sym("casal-b"):
      {
        return xavA64RegBit(xavI2(ins), null);
      }
      default:
      {
        return xavA64GprValReadMask(ins);
      }
    }
  })();
  const pm = xavA64AllPtrMask(st);
  const esc = (vrm & pm);
  const cdEsc = (vrm & al_at(st, 33n));
  if (((esc === 0n) && (cdEsc === 0n))) {
    return "";
  } else if (((esc === 0n) && (al_truthy(xavA64CdStpPreP(ins)) || al_truthy(xavA64CdOwnSpillP(ins, st))))) {
    return "";
  } else if ((esc === 0n)) {
    return (fnName + "@" + al_str(idx) + ": forbidden store of call-clobbered dead register to memory");
  } else {
    const tcPtrs = al_at(st, 14n);
    const crecM = al_at(st, 19n);
    const isTc = (al_bool((base === 28n)) || al_bool(tcPtrs.has(base)));
    const tcOff = (al_truthy(isTc) ? al_wrap((((base === 28n) ? 0n : (tcPtrs.get(base) ?? null)) + lo)) : -1n);
    const isCrec = (
      ((base < 31n) && (!((crecM & xavBit(base)) === 0n)))
        ? true
        : (al_truthy(isTc) ? (al_bool((tcOff >= 8704n)) && al_bool((tcOff <= 8728n))) : null)
    );
    if ((al_eq(head(ins), sym("stp-pre")) && al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]))) {
      return "";
    } else if ((al_eq(head(ins), sym("stp-pre")) &&
      al_equal(ins, [sym("stp-pre"), 9n, 30n, 31n, -2n]) &&
      (!((al_at(st, 20n) & 2n) === 0n)))) {
      return "";
    } else if ((al_eq(op, sym("str-x")) &&
      al_truthy(isTc) &&
      (tcOff === 224n) &&
      ((al_at(st, 15n)).has(xavI1(ins)) ||
        (xavI1(ins) === 29n) ||
        al_truthy(xavA64UnkPtrRegP(xavI1(ins), st))))) {
      return "";
    } else if ((al_eq(op, sym("str-x")) &&
      al_truthy(isTc) &&
      (tcOff === 208n) &&
      ((!(((crecM | al_at(st, 17n)) & xavBit(xavI1(ins))) === 0n)) ||
        (tcPtrs.has(xavI1(ins)) && ((tcPtrs.get(xavI1(ins)) ?? null) === 8704n))))) {
      return "";
    } else if ((al_eq(op, sym("str-x")) &&
      al_truthy(isCrec) &&
      (((lo === 0n) && (!((al_at(st, 17n) & xavBit(xavI1(ins))) === 0n))) ||
        ((lo === 8n) && (xavI1(ins) === 29n)) ||
        ((lo === 16n) && (al_at(st, 15n)).has(xavI1(ins)))))) {
      return "";
    } else if (al_truthy(xavA64DeadSpillP(ins, st))) {
      return "";
    } else if ((al_eq(op, sym("stp-off")) &&
      al_truthy(isCrec) &&
      (((lo === 0n) && (xavI2(ins) === 29n) && (!((al_at(st, 17n) & xavBit(xavI1(ins))) === 0n))) ||
        ((lo === 16n) &&
          (al_at(st, 15n)).has(xavI1(ins)) &&
          (al_at(st, 13n)).has(xavI2(ins)) &&
          (((al_at(st, 13n)).get(xavI2(ins)) ?? null) === xavA64CodeLblMark()))))) {
      return "";
    } else {
      return (fnName + "@" + al_str(idx) + ": forbidden store escaping TC/frame/stack pointer to memory");
    }
  }
}

/** True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`). */
/** @param {readonly unknown[]} ins @returns {boolean} */
function xavA64CdStpPreP(ins) {
  return (
    al_eq(head(ins), sym("stp-pre")) &&
    (
      al_equal(xavI3(ins), 31n) &&
      (
        al_equal(xavI4(ins), -2n) &&
        (
          (al_equal(xavI1(ins), 0n) && al_equal(xavI2(ins), 1n)) ||
          (
            (al_equal(xavI1(ins), 2n) && al_equal(xavI2(ins), 3n)) ||
            (
              (al_equal(xavI1(ins), 4n) && al_equal(xavI2(ins), 5n)) ||
              (al_equal(xavI1(ins), 6n) && al_equal(xavI2(ins), 7n))
            )
          )
        )
      )
    )
  );
}

/**
 * Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
 * for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {boolean} strictP @param {string} fnName @param {bigint} idx @param {boolean} inPat @param {boolean} rawMvP @returns {string} */
function xavA64CheckStore(ins, st, strictP, fnName, idx, inPat, rawMvP) {
  const op = head(ins);
  switch (op) {
    case sym("movz"):
    case sym("mov-rr"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("cmp-i"):
    case sym("cmp-r"):
    case sym("ldur-x"):
    case sym("ldr-x"):
    case sym("ldp-off"):
    case sym("lbl"):
    case sym("bl"):
    case sym("blr"):
    case sym("tst-bm"):
    case sym("and-bm"):
    case sym("cset"):
    case sym("movk"):
    case sym("ubfm"):
    case sym("sbfm"):
    {
      return "";
    }
    default:
    {
      const tcPtrs = al_at(st, 14n);
      const stkPtrs = al_at(st, 15n);
      const unkM = al_at(st, 16n);
      const crecM = al_at(st, 19n);
      const dbase = xavA64DynStoreBase(ins);
      const didx = ((dbase >= 0n) ? xavA64DynIndex(ins) : -1n);
      const saRaw = al_at(st, 25n);
      const saAll = ((saRaw === 0n) ? 0n : ((saRaw & 1073741823n) | (saRaw >> 30n)));
      if (((didx >= 0n) && (didx < 31n) && (!((saAll & xavBit(didx)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": forbidden store through static code/data label address x" + al_str(didx));
      } else if (((didx >= 0n) && (didx < 31n) && (!((al_at(st, 33n) & xavBit(didx)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": forbidden store through call-clobbered dead register x" + al_str(didx));
      } else if (((didx >= 0n) && (didx < 31n) && al_truthy(xavA64FramePtrRegP(didx, st)))) {
        return (fnName + "@" + al_str(idx) + ": forbidden indexed store with frame/stack/TC index x" + al_str(didx));
      } else if ((dbase >= 0n)) {
        if (((dbase < 31n) && (!((saAll & xavBit(dbase)) === 0n)))) {
          return (fnName + "@" + al_str(idx) + ": forbidden store through static code/data label address x" + al_str(dbase));
        } else if (((dbase < 31n) && (!((al_at(st, 33n) & xavBit(dbase)) === 0n)))) {
          return (fnName + "@" + al_str(idx) + ": forbidden store through call-clobbered dead register x" + al_str(dbase));
        } else if (((dbase === 31n) || al_truthy(xavA64FramePtrRegP(dbase, st)))) {
          return (fnName + "@" + al_str(idx) + ": forbidden indexed/atomic store through frame/stack/TC base x" + al_str(dbase));
        } else {
          return xavA64CheckPtrEscape(ins, st, dbase, 0n, fnName, idx);
        }
      } else {
        const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
        if ((!al_truthy(isSt))) {
          return "";
        } else if (((base >= 0n) && (base < 31n) && (!((saAll & xavBit(base)) === 0n)))) {
          return (fnName + "@" + al_str(idx) + ": forbidden store through static code/data label address x" + al_str(base));
        } else {
          const eEsc = xavA64CheckPtrEscape(ins, st, base, lo, fnName, idx);
          if ((!(al_equal(eEsc, "")))) {
            return eEsc;
          } else if ((al_eq(op, sym("stp-pre")) && al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]))) {
            return "";
          } else if ((al_eq(op, sym("stp-pre")) && (base === 31n))) {
            const nsp = al_wrap((al_at(st, 0n) + lo));
            const lim = ((al_truthy(al_at(st, 1n)) || al_truthy(al_at(st, 2n))) ? al_at(st, 3n) : 0n);
            if (((lo < 0n) && ((nsp & 15n) === 0n) && (al_wrap((nsp + 16n)) <= lim))) {
              return "";
            } else {
              return (fnName + "@" + al_str(idx) + ": unbalanced or out-of-frame stp-pre on sp");
            }
          } else if (((base === 31n) || (base === 29n) || stkPtrs.has(base))) {
            if (((base === 29n) && (!(al_truthy(al_at(st, 1n)))))) {
              return (fnName + "@" + al_str(idx) + ": store through x29 in unframed function");
            } else {
              const [okb, boff] = xavA64StkBaseOff(base, st);
              const elo = al_wrap((boff + lo));
              const ehi = al_wrap((boff + hi));
              const lim = ((al_truthy(al_at(st, 1n)) || al_truthy(al_at(st, 2n))) ? al_at(st, 3n) : 0n);
              if (((base === 31n) && (!((al_at(st, 0n) & 15n) === 0n)))) {
                return (fnName + "@" + al_str(idx) + ": unaligned stack pointer sp on sp-relative store");
              } else if ((elo < al_at(st, 0n))) {
                return (fnName + "@" + al_str(idx) + ": write below stack pointer sp at offset " + al_str(elo));
              } else if ((ehi > lim)) {
                return (fnName + "@" + al_str(idx) + ": store overwrites saved x29/x30 or caller frame");
              } else {
                return "";
              }
            }
          } else if (((base === 28n) || tcPtrs.has(base))) {
            const boff = ((base === 28n) ? 0n : (tcPtrs.get(base) ?? null));
            const elo = al_wrap((boff + lo));
            const ehi = al_wrap((boff + hi));
            if (((!(base === 28n)) && (elo < 232n) && (ehi > 216n))) {
              return (fnName + "@" + al_str(idx) + ": forbidden MV count/marker store through non-x28 TC copy [x28 + " + al_str(elo) + "]");
            } else if ((al_truthy(rawMvP) && (!(base === 28n)) && (elo < 264n) && (ehi > 216n))) {
              return (fnName + "@" + al_str(idx) + ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + " + al_str(elo) + "]");
            } else if (((elo < 232n) && (ehi > 216n) && (!(al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")))))) {
              return (fnName + "@" + al_str(idx) + ": forbidden non-qword-GPR store to MV count/marker [x28 + " + al_str(elo) + "]");
            } else if ((!(al_truthy(xavA64TcStoreSpanOkP(elo, ehi, strictP))))) {
              return (fnName + "@" + al_str(idx) + ": forbidden write to private TC slot [x28 + " + al_str(elo) + "]");
            } else if (((elo < 336n) && (ehi > 328n) && (!(al_truthy(xavA64FuelStoreOkP(ins, st, elo)))))) {
              return (fnName + "@" + al_str(idx) + ": sandbox fuel [x28 + 328] written with a value that is not the current" + " fuel minus a positive immediate");
            } else if (((elo < 8736n) &&
              (ehi > 8704n) &&
              (!(al_truthy(xavA64CrecStoreOkP(ins, al_wrap((elo - 8704n)), st)))))) {
              return (fnName + "@" + al_str(idx) + ": unverified catch record field store at [x28 + " + al_str(elo) + "]");
            } else if (((elo < 8736n) && (ehi > 8704n) && (!al_truthy(inPat)))) {
              return (fnName + "@" + al_str(idx) + ": catch record field store outside the verified catch-enter sequence");
            } else if (((elo < 216n) &&
              (ehi > 208n) &&
              ((!(elo === 208n)) || (!(ehi === 216n)) || (!(al_truthy(xavA64CatchTopSrcOkP(ins, st))))))) {
              return (fnName + "@" + al_str(idx) + ": catch top [x28 + 208] set to an unverified catch record");
            } else if (((elo === 208n) && (!al_truthy(inPat)) && al_truthy(xavA64CrecInstallSrcP(xavI1(ins), st)))) {
              return (fnName + "@" + al_str(idx) + ": catch record installed outside the verified catch-enter sequence");
            } else {
              return "";
            }
          } else if (((base < 31n) && (!((crecM & xavBit(base)) === 0n)))) {
            if ((!(al_truthy(xavA64CrecStoreOkP(ins, lo, st))))) {
              return (fnName + "@" + al_str(idx) + ": unverified catch record field store at offset " + al_str(lo));
            } else if ((!al_truthy(inPat))) {
              return (fnName + "@" + al_str(idx) + ": catch record field store outside the verified catch-enter sequence");
            } else {
              return "";
            }
          } else if (((base < 31n) &&
            ((base === 30n) || (!(((unkM | (al_at(st, 17n) | al_at(st, 18n))) & xavBit(base)) === 0n))))) {
            return (fnName + "@" + al_str(idx) + ": store through unknown-offset frame/TC pointer x" + al_str(base));
          } else if (((base >= 0n) && (base < 31n) && (!((al_at(st, 33n) & xavBit(base)) === 0n)))) {
            return (fnName + "@" + al_str(idx) + ": forbidden store through call-clobbered dead register x" + al_str(base));
          } else {
            return "";
          }
        }
      }
    }
  }
}

/**
 * Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
 * reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64CdLoadErr(ins, st, fnName, idx) {
  const cd = al_at(st, 33n);
  if ((cd === 0n)) {
    return "";
  } else {
    const op = head(ins);
    const w = xavA64LoadWidth(op);
    if ((w === 0n)) {
      return "";
    } else {
      const di = xavA64DynIndex(ins);
      const b = (
        ((di < 0n) &&
          (al_eq(op, sym("ldp-off")) ||
            al_eq(op, sym("ldp-post")) ||
            al_eq(op, sym("ldp-d-off")) ||
            al_eq(op, sym("ldp-q-off"))))
          ? xavI3(ins)
          : xavI2(ins)
      );
      if (((b >= 0n) && (b < 31n) && (!((cd & xavBit(b)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": memory load through call-clobbered dead register x" + al_str(b));
      } else if (((di >= 0n) && (di < 31n) && (!((cd & xavBit(di)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": memory load through call-clobbered dead index register x" + al_str(di));
      } else if (((di < 0n) && (!((cd & 2147483648n) === 0n)) && al_truthy(xavA64FpLoadOpP(op)))) {
        const [isStk, boff] = xavA64StkBaseOff(b, st);
        const lo = al_wrap((boff + xavA64LoadOff(ins)));
        if ((al_truthy(isStk) &&
          al_truthy(xavA64WordBitOverlapP(al_at(st, 23n), lo, al_wrap((lo + w)), 8n)))) {
          return (fnName + "@" + al_str(idx) + ": call-clobbered dead register escapes into an FP/SIMD register");
        } else {
          return "";
        }
      } else {
        return "";
      }
    }
  }
}

/**
 * Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
 * sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
 * marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
 * plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} wmask @param {XaiStrIntMap} rmvM @returns {bigint} */
function xavA64StepCd(ins, st, wmask, rmvM) {
  const op = head(ins);
  const cd0 = al_at(st, 33n);
  if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")))) {
    const cdHi = ((cd0 & 2147483648n) | (cd0 & (262143n ^ 2147483647n)));
    const tgt = (al_eq(op, sym("bl")) ? xavI1(ins) : null);
    const retM = ((!stringp(tgt)) ? 1n : ((al_equal(tgt, "rt_arena_enter") || al_equal(tgt, "rt_arena_unwind_to")) ? 0n : (rmvM.has(tgt) ? (rmvM.get(tgt) ?? null) : 1n)));
    const cdLo = (65535n & (retM ^ 65535n));
    return (cdHi | cdLo);
  } else if ((cd0 === 0n)) {
    return 0n;
  } else if (((wmask & 2147483647n) === 0n)) {
    return cd0;
  } else {
    const spBit = (cd0 & 2147483648n);
    const cdGpr = (cd0 & 2147483647n);
    const cdKeep = (spBit | (cdGpr & (wmask ^ 2147483647n)));
    if ((spBit === 0n)) {
      switch (op) {
        case sym("movz"):
        case sym("movn"):
        case sym("adr-lbl"):
        case sym("adr-lbl-add"):
        case sym("adr-ldr-x"):
        case sym("cset"):
        case sym("ldr-x"):
        case sym("ldur-x"):
        case sym("ldp-off"):
        case sym("ldp-post"):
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
        case sym("fmov-xd"):
        case sym("fmov-xs"):
        case sym("fcvtzs-xd"):
        case sym("v-umov-b"):
        case sym("v-umov-h"):
        case sym("v-umov-s"):
        case sym("v-umov-d"):
        {
          return cdKeep;
        }
        case sym("mov-rr"):
        case sym("add-i"):
        case sym("sub-i"):
        case sym("add-i12"):
        case sym("sub-i12"):
        case sym("adds-i"):
        case sym("subs-i"):
        case sym("and-bm"):
        case sym("orr-bm"):
        case sym("eor-bm"):
        case sym("ubfm"):
        case sym("sbfm"):
        case sym("neg-r"):
        case sym("mvn-r"):
        {
          const s = xavI2(ins);
          if (((s >= 0n) && (s < 31n) && (!((cdGpr & xavBit(s)) === 0n)))) {
            return (cdKeep | (wmask & 2147483647n));
          } else {
            return cdKeep;
          }
        }
        case sym("movk"):
        {
          const s = xavI1(ins);
          if (((s >= 0n) && (s < 31n) && (!((cdGpr & xavBit(s)) === 0n)))) {
            return (cdKeep | (wmask & 2147483647n));
          } else {
            return cdKeep;
          }
        }
        case sym("add-r"):
        case sym("sub-r"):
        case sym("orr-r"):
        case sym("eor-r"):
        case sym("and-r"):
        case sym("csel"):
        case sym("mul"):
        {
          const s1 = xavI2(ins);
          const s2 = xavI3(ins);
          if (((al_eq(op, sym("eor-r")) || al_eq(op, sym("sub-r"))) && al_equal(s1, s2))) {
            return cdKeep;
          } else if ((((s1 >= 0n) && (s1 < 31n) && (!((cdGpr & xavBit(s1)) === 0n))) ||
            ((s2 >= 0n) && (s2 < 31n) && (!((cdGpr & xavBit(s2)) === 0n))))) {
            return (cdKeep | (wmask & 2147483647n));
          } else {
            return cdKeep;
          }
        }
        default:
        {
          if ((!((xavA64GprValReadMask(ins) & cdGpr) === 0n))) {
            return (cdKeep | (wmask & 2147483647n));
          } else {
            return cdKeep;
          }
        }
      }
    } else if ((al_eq(op, sym("ldp-post")) || al_eq(op, sym("ldp-off")))) {
      const [isStk, boff] = xavA64StkBaseOff(xavI3(ins), st);
      if ((!al_truthy(isStk))) {
        return cdKeep;
      } else {
        const es = al_at(st, 23n);
        const lo = al_wrap((boff + (al_eq(op, sym("ldp-off")) ? al_wrap((8n * xavI4(ins))) : 0n)));
        const r1 = xavI1(ins);
        const r2 = xavI2(ins);
        const b1 = (
          ((r1 >= 0n) && (r1 < 31n) && al_truthy(xavA64WordBitOverlapP(es, lo, al_wrap((lo + 8n)), 8n)))
            ? xavBit(r1)
            : 0n
        );
        const b2 = (
          ((r2 >= 0n) &&
            (r2 < 31n) &&
            al_truthy(xavA64WordBitOverlapP(es, al_wrap((lo + 8n)), al_wrap((lo + 16n)), 8n)))
            ? xavBit(r2)
            : 0n
        );
        return (cdKeep | (b1 | b2));
      }
    } else if (((xavA64LoadWidth(op) > 0n) && (xavA64DynIndex(ins) < 0n))) {
      const [isStk, boff] = xavA64StkBaseOff(xavI2(ins), st);
      const lo = al_wrap((boff + xavA64LoadOff(ins)));
      if ((al_truthy(isStk) &&
        al_truthy(xavA64WordBitOverlapP(al_at(st, 23n), lo, al_wrap((lo + xavA64LoadWidth(op))), 8n)))) {
        return (cdKeep | (wmask & 2147483647n));
      } else {
        return cdKeep;
      }
    } else if ((cdGpr === 0n)) {
      return spBit;
    } else if (((al_eq(op, sym("eor-r")) || al_eq(op, sym("sub-r"))) && al_equal(xavI2(ins), xavI3(ins)))) {
      return cdKeep;
    } else if ((!((xavA64GprValReadMask(ins) & cdGpr) === 0n))) {
      return (cdKeep | (wmask & 2147483647n));
    } else {
      return cdKeep;
    }
  }
}

/**
 * Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
 * unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
 * delivery, and `xav-a64-check-inst-policy`. "" or why.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {XaiStrSet} fnEntries @param {XaiStrSet} localLbls @param {boolean} strictP @param {string} fnName @param {bigint} idx @param {bigint} t2InB @param {readonly unknown[]} ctx @returns {string} */
function xavA64InstPolicyErr(ins, st, fnEntries, localLbls, strictP, fnName, idx, t2InB, ctx) {
  const op = head(ins);
  switch (op) {
    case sym("movz"):
    case sym("mov-rr"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("cmp-i"):
    case sym("cmp-r"):
    case sym("lbl"):
    case sym("stp-off"):
    case sym("stur-x"):
    case sym("str-x"):
    case sym("stp-pre"):
    case sym("tst-bm"):
    case sym("and-bm"):
    case sym("cset"):
    case sym("movk"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("and-r"):
    case sym("mul"):
    case sym("csel"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("movn"):
    case sym("neg-r"):
    case sym("mvn-r"):
    case sym("orr-bm"):
    case sym("eor-bm"):
    case sym("bic-r"):
    {
      return "";
    }
    case sym("bl"):
    case sym("blr"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("adr-str-x"):
    case sym("fmov-dx"):
    case sym("fmov-sx"):
    case sym("scvtf-dx"):
    case sym("v-dup-gpr"):
    {
      if ((al_eq(op, sym("bl")) && (!(al_equal(xavA64UnwindDeliverErr(xavI1(ins), st), ""))))) {
        return (fnName + "@" + al_str(idx) + ": " + xavA64UnwindDeliverErr(xavI1(ins), st));
      } else {
        return xavA64CheckInstPolicy(ins, st, fnEntries, localLbls, strictP, fnName, idx, ctx);
      }
    }
    case sym("ldur-x"):
    case sym("ldr-x"):
    case sym("ldur-w"):
    case sym("ldr-w"):
    case sym("ldursw-x"):
    case sym("ldrsw-x"):
    case sym("ldur-h"):
    case sym("ldr-h"):
    case sym("ldursh-x"):
    case sym("ldrsh-x"):
    case sym("ldur-b"):
    case sym("ldr-b"):
    case sym("ldursb-x"):
    case sym("ldrsb-x"):
    case sym("ldar-x"):
    case sym("ldar-w"):
    case sym("ldar-h"):
    case sym("ldar-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    {
      const ue = ((al_at(st, 32n) === null) ? "" : xavA64UnwrittenReadErr(ins, st, fnName, idx));
      const b = xavI2(ins);
      if ((!(al_equal(ue, "")))) {
        return ue;
      } else if (((b >= 0n) && (b < 31n) && (!((al_at(st, 33n) & xavBit(b)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": memory load through call-clobbered dead register x" + al_str(b));
      } else {
        return "";
      }
    }
    case sym("ldp-off"):
    case sym("ldp-post"):
    {
      const ue = ((al_at(st, 32n) === null) ? "" : xavA64UnwrittenReadErr(ins, st, fnName, idx));
      const b = xavI3(ins);
      if ((!(al_equal(ue, "")))) {
        return ue;
      } else if (((b >= 0n) && (b < 31n) && (!((al_at(st, 33n) & xavBit(b)) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": memory load through call-clobbered dead register x" + al_str(b));
      } else {
        return "";
      }
    }
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    {
      if ((al_at(st, 33n) === 0n)) {
        return "";
      } else {
        return xavA64CdLoadErr(ins, st, fnName, idx);
      }
    }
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
      const ue = ((al_at(st, 32n) === null) ? "" : xavA64UnwrittenReadErr(ins, st, fnName, idx));
      const ce = ((al_at(st, 33n) === 0n) ? "" : xavA64CdLoadErr(ins, st, fnName, idx));
      const k = xavA64LinkLoadKind(ins, st, t2InB);
      if ((!(al_equal(ue, "")))) {
        return ue;
      } else if ((k === 1n)) {
        return (fnName + "@" + al_str(idx) + ": saved frame link escapes into an FP/SIMD register");
      } else if ((k === 2n)) {
        return (fnName + "@" + al_str(idx) + ": private thread-context word escapes into an FP/SIMD register");
      } else if ((!(al_equal(ce, "")))) {
        return ce;
      } else {
        return "";
      }
    }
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
      if (al_truthy(strictP)) {
        return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(op));
      } else if (((al_eq(op, sym("msr-sysreg")) ||
          al_eq(op, sym("tlbi-aside1is")) ||
          al_eq(op, sym("tlbi-vae1is"))) &&
        (al_truthy(xavA64TcRegP(xavI1(ins), st)) || al_truthy(xavA64UnkPtrRegP(xavI1(ins), st))))) {
        return (fnName + "@" + al_str(idx) + ": forbidden " + al_str(op) + " from TC/unknown pointer x" + al_str(xavI1(ins)));
      } else {
        return "";
      }
    }
    default:
    {
      return "";
    }
  }
}

/**
 * Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
 * mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
 * or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
 * published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
 * `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
 * `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
 */
/** @param {readonly unknown[]} st @param {string} what @param {bigint} retM @returns {string} */
function xavA64ExitPtrErr(st, what, retM) {
  if ((!(al_equal(what, "ret")))) {
    if (((al_at(st, 20n) & 98336n) === 0n)) {
      return "";
    } else {
      return (what + " after unchecked multi-value marker [x28 + 224] publication");
    }
  } else {
    const fl = al_at(st, 20n);
    const badPub = (al_bool(((retM & 255n) <= 1n)) && al_bool((!((fl & 32n) === 0n))));
    const pubP = al_bool((!((fl & 32768n) === 0n)));
    const k = (al_truthy(pubP) ? ((fl >> 6n) & 15n) : 0n);
    const pubM = ((!al_truthy(pubP)) ? 0n : (((k >= 1n) && (k <= 8n)) ? al_wrap((xavBit(k) - 1n)) : 255n));
    const fwdM = ((!((fl & 65536n) === 0n)) ? ((fl >> 17n) & 255n) : 0n);
    const mvM = (pubM | fwdM);
    const chkM = ((1n | (retM & 255n)) | mvM);
    const pm = (chkM & xavA64AllPtrMask(st));
    const cm = ((1n | mvM) & al_at(st, 33n));
    if ((!(pm === 0n))) {
      return (what + " returns a frame/stack/TC pointer in x" + al_str(xavFirstBitLoop(pm, 0n)));
    } else if ((!(cm === 0n))) {
      return (what + " returns a call-clobbered dead register in x" + al_str(xavFirstBitLoop(cm, 0n)));
    } else if (al_truthy(badPub)) {
      return "ret returns after unverified multi-value marker [x28 + 224] publication";
    } else {
      return "";
    }
  }
}

/**
 * Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
 * non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
 * collect local tail-call targets `(values direct-pub tail-tgts)`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {XaiStrIntMap} l2b @param {ReadonlyMap<unknown, unknown>} cfgm @param {boolean} pub @param {readonly unknown[]} ttgts @returns {[boolean, readonly unknown[]]} */
function xavA64ScanMvPub(imap, i, n, l2b, cfgm, pub, ttgts) {
  if ((al_truthy(pub) || (i >= n))) {
    return [pub, ttgts];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    switch (op) {
      case sym("str-x"):
      case sym("stur-x"):
      {
        if ((al_equal(xavI3(ins), 224n) && (!(al_equal(xavI1(ins), 31n))))) {
          return [true, ttgts];
        } else {
          return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
        }
      }
      case sym("str-d"):
      case sym("stur-d"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("str-q"):
      case sym("stur-q"):
      case sym("stp-off"):
      case sym("stp-d-off"):
      case sym("stp-q-off"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("str-b"):
      case sym("stur-b"):
      {
        const [isSt, b, lo, hi] = xavA64StoreSpan(ins);
        if ((al_truthy(isSt) && al_equal(b, 28n) && (lo < 232n) && (hi > 224n))) {
          return [true, ttgts];
        } else {
          return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
        }
      }
      case sym("b"):
      case sym("bcond"):
      case sym("cbz"):
      case sym("cbnz"):
      case sym("tbz"):
      case sym("tbnz"):
      {
        const tgt = (() => {
          switch (op) {
            case sym("b"):
            {
              return xavI1(ins);
            }
            case sym("tbz"):
            case sym("tbnz"):
            {
              return xavI3(ins);
            }
            default:
            {
              return xavI2(ins);
            }
          }
        })();
        if ((stringp(tgt) && (!l2b.has(xavLblKey(tgt))) && (!al_truthy(xavA64TrapLblP(tgt))))) {
          const tg = (
            al_equal(tgt, "rt_tail_guard")
              ? xavA64BlkRegSrc(imap, al_wrap((i - 1n)), 10n, 256n, true)
              : tgt
          );
          if (((!stringp(tg)) ||
            al_equal(tg, "rt_call_clo") ||
            al_equal(tg, "rt_b_funcall") ||
            al_equal(tg, "rt_b_apply") ||
            al_equal(tg, "rt_tail_guard"))) {
            return [true, ttgts];
          } else if (al_truthy(xavStrStartsWithP(tg, "rt_"))) {
            return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
          } else if ((!cfgm.has(tg))) {
            return [true, ttgts];
          } else {
            return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, cons(tg, ttgts));
          }
        } else {
          return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
        }
      }
      case sym("br"):
      {
        if ((al_truthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
          (xavA64CatchUnwindLen(imap, ((i > 5n) ? al_wrap((i - 5n)) : 0n), al_wrap((i + 1n))) > 0n))) {
          return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
        } else {
          return [true, ttgts];
        }
      }
      default:
      {
        return xavA64ScanMvPub(imap, al_wrap((i + 1n)), n, l2b, cfgm, pub, ttgts);
      }
    }
  }
}

/** Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup. */
// local
/** @param {readonly unknown[]} cfgs @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} pubs @param {readonly unknown[]} edges @returns {[XaiStrSet, readonly unknown[]]} */
function xavA64MvPubInit(cfgs, cfgm, pubs, edges) {
  if ((cfgs === null)) {
    return [pubs, edges];
  } else {
    const c = head(cfgs);
    const nm = head(c);
    const cfg = tail(c);
    if ((!pairp(cfg))) {
      return xavA64MvPubInit(tail(cfgs), cfgm, mapPut(pubs, nm, true), edges);
    } else {
      const [pub, tt] = xavA64ScanMvPub(nth(0n, cfg), 0n, al_len(nth(0n, cfg)), nth(3n, cfg), cfgm, null, null);
      return xavA64MvPubInit(tail(cfgs), cfgm, (al_truthy(pub) ? mapPut(pubs, nm, true) : pubs), ((al_truthy(pub) || (tt === null)) ? edges : cons(cons(nm, tt), edges)));
    }
  }
}

/** True when any target in `ts` is already in `pubs`. */
// local
/** @param {readonly unknown[]} ts @param {XaiStrSet} pubs @returns {boolean} */
function xavA64AnyInSetP(ts, pubs) {
  if ((ts === null)) {
    return null;
  } else if (pubs.has(head(ts))) {
    return true;
  } else {
    return xavA64AnyInSetP(tail(ts), pubs);
  }
}

/** One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`. */
// local
/** @param {readonly unknown[]} edges @param {XaiStrSet} pubs @param {readonly unknown[]} rem @param {boolean} chg @returns {[XaiStrSet, readonly unknown[], boolean]} */
function xavA64MvPubPass(edges, pubs, rem, chg) {
  if ((edges === null)) {
    return [pubs, rem, chg];
  } else {
    const e = head(edges);
    if (al_truthy(xavA64AnyInSetP(tail(e), pubs))) {
      return xavA64MvPubPass(tail(edges), mapPut(pubs, head(e), true), rem, true);
    } else {
      return xavA64MvPubPass(tail(edges), pubs, cons(e, rem), chg);
    }
  }
}

/** Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion). */
// local
/** @param {readonly unknown[]} edges @param {XaiStrSet} pubs @param {bigint} k @returns {XaiStrSet} */
function xavA64MvPubFix(edges, pubs, k) {
  if ((edges === null)) {
    return pubs;
  } else if ((k <= 0n)) {
    return xavListFold(
      ((acc, e) => {
        return mapPut(acc, head(e), true);
      }),
      pubs,
      edges
    );
  } else {
    const [p2, r2, chg] = xavA64MvPubPass(edges, pubs, null, null);
    if (al_truthy(chg)) {
      return xavA64MvPubFix(r2, p2, al_wrap((k - 1n)));
    } else {
      return p2;
    }
  }
}

/**
 * Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
 * through a chain of tail calls.
 */
/** @param {readonly unknown[]} cfgs @param {ReadonlyMap<unknown, unknown>} cfgm @returns {XaiStrSet} */
function xavA64BuildMvPubSet(cfgs, cfgm) {
  const [pubs, edges] = xavA64MvPubInit(cfgs, cfgm, new Map(), null);
  return xavA64MvPubFix(edges, pubs, al_wrap((2n + xavListLen(edges))));
}

/**
 * True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
 * `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
 */
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @returns {boolean} */
function xavA64FnReadsMvP(imap, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((al_eq(op, sym("ldp-off")) && al_equal(xavI4(ins), 27n))) {
      return true;
    } else if (((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) && al_equal(xavI3(ins), 224n))) {
      return true;
    } else {
      return xavA64FnReadsMvP(imap, al_wrap((i + 1n)), n);
    }
  }
}

/** Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start). */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @returns {boolean} */
function xavA64MatchJtblBrP(imap, i, r) {
  const [jt, _l, _r] = xavA64MatchJtblBr(imap, ((i > 16n) ? al_wrap((i - 16n)) : 0n), i, r);
  return jt;
}

/**
 * Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
 * `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
 * `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
 */
/** @param {bigint} fa @param {bigint} fb @param {boolean} sameX9s @returns {bigint} */
function xavA64FlagsMerge(fa, fb, sameX9s) {
  const lo0 = ((fa & fb) & 31n);
  const lo1 = (al_truthy(sameX9s) ? lo0 : (lo0 & (4n ^ 31n)));
  const bad = ((fa | fb) & 32n);
  const pub = ((fa | fb) & 32768n);
  const fwd = ((fa | fb) & 33488896n);
  const ca = ((fa >> 6n) & 15n);
  const cb = ((fb >> 6n) & 15n);
  const cnt = ((ca === cb) ? ca : ((!(pub === 0n)) ? ((ca > cb) ? ca : cb) : 0n));
  const ra = ((fa >> 10n) & 31n);
  const rb = ((fb >> 10n) & 31n);
  const cr = ((ra === rb) ? ra : 31n);
  return (lo1 | (bad | (pub | (fwd | (al_wrap((cnt << 6n)) | al_wrap((cr << 10n)))))));
}

/** True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`. */
// local
/** @param {XaiStrSet} mvPub @param {unknown} cfgm @returns {boolean} */
function xavA64TgtMayMvP(tgt, mvPub, cfgm) {
  if ((!stringp(tgt))) {
    return true;
  } else if ((al_equal(tgt, "rt_call_clo") ||
    al_equal(tgt, "rt_b_funcall") ||
    al_equal(tgt, "rt_b_apply") ||
    al_equal(tgt, "rt_tail_guard"))) {
    return true;
  } else if (al_truthy(xavStrStartsWithP(tgt, "rt_"))) {
    return null;
  } else if (mvPub.has(tgt)) {
    return true;
  } else if (((!(cfgm === null)) && cfgm.has(tgt))) {
    return null;
  } else {
    return true;
  }
}

/**
 * Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
 * (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
 */
// local
/** @returns {boolean} */
function xavA64RtMvClrP(lbl) {
  return (
    stringp(lbl)
      ? (
        (al_len(lbl) >= 6n)
          ? (
            (al_at(lbl, 0n) === 114n)
              ? (
                (al_at(lbl, 1n) === 116n)
                  ? (
                    (al_at(lbl, 2n) === 95n)
                      ? (() => {
                        switch (al_at(lbl, 3n)) {
                          case 97n:
                          {
                            return (
                              al_equal(lbl, "rt_add2") ||
                              (al_equal(lbl, "rt_add2_fold") || (al_equal(lbl, "rt_alloc") || al_equal(lbl, "rt_alloc_slow")))
                            );
                          }
                          case 98n:
                          {
                            return (
                              al_equal(lbl, "rt_b_vec_ref") ||
                              (
                                al_equal(lbl, "rt_b_at") ||
                                (
                                  al_equal(lbl, "rt_b_cons") ||
                                  (
                                    al_equal(lbl, "rt_b_equal") ||
                                    (
                                      al_equal(lbl, "rt_b_bytes_skip_ws") ||
                                      (
                                        al_equal(lbl, "rt_b_bytes_find_html_special") ||
                                        (
                                          al_equal(lbl, "rt_b_bytes_scan_atom") ||
                                          (
                                            al_equal(lbl, "rt_b_bytes_find_byte") ||
                                            (
                                              al_equal(lbl, "rt_b_map_get") ||
                                              (
                                                al_equal(lbl, "rt_b_map_put") ||
                                                (
                                                  al_equal(lbl, "rt_b_map_get_raw") ||
                                                  (
                                                    al_equal(lbl, "rt_b_map_get_sym_raw") ||
                                                    (
                                                      al_equal(lbl, "rt_b_map_get_id_sub") ||
                                                      (
                                                        al_equal(lbl, "rt_b_map_get_str_sub") ||
                                                        (
                                                          al_equal(lbl, "rt_b_map_has") ||
                                                          (
                                                            al_equal(lbl, "rt_b_map_del") ||
                                                            (
                                                              al_equal(lbl, "rt_b_map_keys") ||
                                                              (
                                                                al_equal(lbl, "rt_b_make_map") ||
                                                                (
                                                                  al_equal(lbl, "rt_b_reverse") ||
                                                                  (
                                                                    al_equal(lbl, "rt_b_substring") ||
                                                                    (
                                                                      al_equal(lbl, "rt_b_lt") ||
                                                                      (
                                                                        al_equal(lbl, "rt_b_gt") ||
                                                                        (
                                                                          al_equal(lbl, "rt_b_le") ||
                                                                          (
                                                                            al_equal(lbl, "rt_b_ge") ||
                                                                            (
                                                                              al_equal(lbl, "rt_b_num_eq") ||
                                                                              (
                                                                                al_equal(lbl, "rt_b_char_code_at") ||
                                                                                (
                                                                                  al_equal(lbl, "rt_b_char_code") ||
                                                                                  (
                                                                                    al_equal(lbl, "rt_b_int") ||
                                                                                    (
                                                                                      al_equal(lbl, "rt_b_string_ref") ||
                                                                                      (
                                                                                        al_equal(lbl, "rt_b_car") ||
                                                                                        (
                                                                                          al_equal(lbl, "rt_b_cdr") ||
                                                                                          (
                                                                                            al_equal(lbl, "rt_b_bytes_concat") ||
                                                                                            (
                                                                                              al_equal(lbl, "rt_b_string_append") ||
                                                                                              (
                                                                                                al_equal(lbl, "rt_b_string_downcase") ||
                                                                                                (
                                                                                                  al_equal(lbl, "rt_b_format_sexp") ||
                                                                                                  (
                                                                                                    al_equal(lbl, "rt_b_str") ||
                                                                                                    (
                                                                                                      al_equal(lbl, "rt_b_sym") ||
                                                                                                      (
                                                                                                        al_equal(lbl, "rt_b_len") ||
                                                                                                        (
                                                                                                          al_equal(lbl, "rt_b_length") ||
                                                                                                          (
                                                                                                            al_equal(lbl, "rt_b_nth") ||
                                                                                                            (
                                                                                                              al_equal(lbl, "rt_b_elt") ||
                                                                                                              (
                                                                                                                al_equal(lbl, "rt_b_member") ||
                                                                                                                (al_equal(lbl, "rt_b_append") || (al_equal(lbl, "rt_b_assoc") || al_equal(lbl, "rt_b_put")))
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
                            );
                          }
                          case 99n:
                          {
                            return al_equal(lbl, "rt_cmp");
                          }
                          case 100n:
                          {
                            return al_equal(lbl, "rt_div2");
                          }
                          case 101n:
                          {
                            return al_equal(lbl, "rt_equal_bool");
                          }
                          case 102n:
                          {
                            return (al_equal(lbl, "rt_fbip_reverse") || al_equal(lbl, "rt_fbip_map_put"));
                          }
                          case 109n:
                          {
                            return (al_equal(lbl, "rt_mul2") || (al_equal(lbl, "rt_mod2") || al_equal(lbl, "rt_mul2_fold")));
                          }
                          case 110n:
                          {
                            return al_equal(lbl, "rt_neg");
                          }
                          case 115n:
                          {
                            return (
                              al_equal(lbl, "rt_sub2") ||
                              (
                                al_equal(lbl, "rt_str_append2") ||
                                (
                                  al_equal(lbl, "rt_sub2_fold") ||
                                  (al_equal(lbl, "rt_str_range_to_sym") || al_equal(lbl, "rt_str_range_to_str"))
                                )
                              )
                            );
                          }
                          case 116n:
                          {
                            return (al_equal(lbl, "rt_tail_guard_chk") || al_equal(lbl, "rt_tail_guard"));
                          }
                          default:
                          {
                            return null;
                          }
                        }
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
  );
}

/**
 * Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
 * returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} e @param {XaiStrIntMap} l2b @param {XaiStrSet} sv @param {boolean} clr @returns {[boolean, boolean, boolean]} */
function xavA64MvClrBlk(imap, s, i, e, l2b, sv, clr) {
  if ((i >= e)) {
    return [true, clr, null];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    switch (op) {
      case sym("ret"):
      {
        return [clr, clr, true];
      }
      case sym("brk"):
      {
        return [true, clr, true];
      }
      case sym("bl"):
      {
        const tgt = xavI1(ins);
        if ((stringp(tgt) && al_truthy(xavA64TrapLblP(tgt)))) {
          return [true, clr, true];
        } else if ((al_truthy(xavA64RtMvClrP(tgt)) || (stringp(tgt) && sv.has(tgt)))) {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, true);
        } else {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, null);
        }
      }
      case sym("blr"):
      {
        return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, null);
      }
      case sym("str-x"):
      case sym("stur-x"):
      {
        if (al_equal(xavI3(ins), 224n)) {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, (al_equal(xavI1(ins), 31n) && al_equal(xavI2(ins), 28n)));
        } else {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, clr);
        }
      }
      case sym("str-d"):
      case sym("stur-d"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("str-q"):
      case sym("stur-q"):
      case sym("stp-off"):
      case sym("stp-d-off"):
      case sym("stp-q-off"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("str-b"):
      case sym("stur-b"):
      {
        const [isSt, b, lo, hi] = xavA64StoreSpan(ins);
        if ((al_truthy(isSt) && al_equal(b, 28n) && (lo < 232n) && (hi > 224n))) {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, null);
        } else {
          return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, clr);
        }
      }
      case sym("b"):
      case sym("bcond"):
      case sym("cbz"):
      case sym("cbnz"):
      case sym("tbz"):
      case sym("tbnz"):
      {
        const tgt = (() => {
          switch (op) {
            case sym("b"):
            {
              return xavI1(ins);
            }
            case sym("tbz"):
            case sym("tbnz"):
            {
              return xavI3(ins);
            }
            default:
            {
              return xavI2(ins);
            }
          }
        })();
        if ((stringp(tgt) && (!l2b.has(xavLblKey(tgt))) && (!al_truthy(xavA64TrapLblP(tgt))))) {
          const tg = (
            al_equal(tgt, "rt_tail_guard")
              ? xavA64BlkRegSrc(imap, al_wrap((i - 1n)), 10n, 256n, true)
              : tgt
          );
          if ((stringp(tg) && (al_truthy(xavA64RtMvClrP(tg)) || sv.has(tg)))) {
            return [true, clr, al_eq(op, sym("b"))];
          } else {
            return [null, clr, true];
          }
        } else {
          return [true, clr, al_eq(op, sym("b"))];
        }
      }
      case sym("br"):
      {
        if ((al_truthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
          (xavA64CatchUnwindLen(imap, s, al_wrap((i + 1n))) > 0n))) {
          return [true, clr, true];
        } else {
          return [null, clr, true];
        }
      }
      default:
      {
        return xavA64MvClrBlk(imap, s, al_wrap((i + 1n)), e, l2b, sv, clr);
      }
    }
  }
}

/** Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil). */
// local
/** @param {readonly unknown[]} succs @param {boolean} out @param {readonly unknown[]} addr @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} wl @returns {[ReadonlyMap<unknown, unknown>, readonly unknown[]]} */
function xavA64MvClrPush(succs, out, addr, inM, wl) {
  if ((succs === null)) {
    return [inM, wl];
  } else {
    const sb = head(succs);
    const v = (al_truthy(xavAmirHasBlkP(addr, sb)) ? null : out);
    if ((!inM.has(sb))) {
      return xavA64MvClrPush(tail(succs), out, addr, mapPut(inM, sb, v), cons(sb, wl));
    } else {
      const ov = (inM.get(sb) ?? null);
      if ((al_truthy(ov) && (!al_truthy(v)))) {
        return xavA64MvClrPush(tail(succs), out, addr, mapPut(inM, sb, null), cons(sb, wl));
      } else {
        return xavA64MvClrPush(tail(succs), out, addr, inM, wl);
      }
    }
  }
}

/** Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`. */
// local
/** @param {readonly unknown[]} wl @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} cfg @param {XaiStrSet} sv @param {bigint} fuel @returns {boolean} */
function xavA64MvClrWl(wl, inM, cfg, sv, fuel) {
  if ((wl === null)) {
    return true;
  } else if ((fuel <= 0n)) {
    return null;
  } else {
    const b = head(wl);
    const imap = nth(0n, cfg);
    const bmap = nth(1n, cfg);
    const br = al_at(bmap, b);
    const [ok, out, dead] = xavA64MvClrBlk(imap, head(br), head(br), tail(br), nth(3n, cfg), sv, (inM.get(b) ?? null));
    if ((!al_truthy(ok))) {
      return null;
    } else if (al_truthy(dead)) {
      return xavA64MvClrWl(tail(wl), inM, cfg, sv, al_wrap((fuel - 1n)));
    } else {
      const succs = xavA64X9Succs(imap, bmap, b, nth(2n, cfg), nth(3n, cfg), nth(4n, cfg), nth(5n, cfg));
      const [m1, w1] = xavA64MvClrPush(succs, out, nth(4n, cfg), inM, tail(wl));
      return xavA64MvClrWl(w1, m1, cfg, sv, al_wrap((fuel - 1n)));
    }
  }
}

/** Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too. */
// local
/** @param {readonly unknown[]} addr @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} wl @returns {[ReadonlyMap<unknown, unknown>, readonly unknown[]]} */
function xavA64MvClrSeed(addr, inM, wl) {
  if ((addr === null)) {
    return [inM, wl];
  } else {
    const b = head(addr);
    if (inM.has(b)) {
      return xavA64MvClrSeed(tail(addr), inM, wl);
    } else {
      return xavA64MvClrSeed(tail(addr), mapPut(inM, b, null), cons(b, wl));
    }
  }
}

/**
 * One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
 * After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
 */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrSet} sv @param {unknown} dirty @param {XaiStrSet} dropped @returns {[XaiStrSet, XaiStrSet]} */
function xavA64MvClrPass(cfgs, sv, dirty, dropped) {
  if ((cfgs === null)) {
    return [sv, dropped];
  } else {
    const c = head(cfgs);
    const nm = head(c);
    const cfg = tail(c);
    if ((!sv.has(nm))) {
      return xavA64MvClrPass(tail(cfgs), sv, dirty, dropped);
    } else if (((!pairp(cfg)) || (nth(2n, cfg) <= 0n))) {
      return xavA64MvClrPass(tail(cfgs), mapDel(sv, nm), dirty, mapPut(dropped, nm, true));
    } else if (((!(dirty === null)) && (!(al_truthy(xavA64AnyInSetP(nth(6n, cfg), dirty)))))) {
      return xavA64MvClrPass(tail(cfgs), sv, dirty, dropped);
    } else {
      const [im0, wl0] = xavA64MvClrSeed(nth(4n, cfg), mapPut(new Map(), 0n, null), [0n]);
      if (al_truthy(xavA64MvClrWl(wl0, im0, cfg, sv, al_wrap((32n + al_wrap((nth(2n, cfg) * 8n))))))) {
        return xavA64MvClrPass(tail(cfgs), sv, dirty, dropped);
      } else {
        return xavA64MvClrPass(tail(cfgs), mapDel(sv, nm), dirty, mapPut(dropped, nm, true));
      }
    }
  }
}

/** Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion). */
// local
/** @param {readonly unknown[]} cfgs @param {XaiStrSet} sv @param {unknown} dirty @param {bigint} k @returns {XaiStrSet} */
function xavA64MvClrFix(cfgs, sv, dirty, k) {
  if ((k <= 0n)) {
    return new Map();
  } else {
    const [sv2, dropped] = xavA64MvClrPass(cfgs, sv, dirty, new Map());
    if ((al_len(dropped) > 0n)) {
      return xavA64MvClrFix(cfgs, sv2, dropped, al_wrap((k - 1n)));
    } else {
      return sv2;
    }
  }
}

/**
 * Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
 * functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
 * reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
 */
/** @param {readonly unknown[]} cfgs @param {ReadonlyMap<unknown, unknown>} cfgm @returns {readonly unknown[]} */
function xavA64BuildMvSets(cfgs, cfgm) {
  const pubs = xavA64BuildMvPubSet(cfgs, cfgm);
  const rds = xavListFold(
    ((acc, c) => {
      if ((pairp(tail(c)) && al_truthy(xavA64FnReadsMvP(nth(0n, tail(c)), 0n, al_len(nth(0n, tail(c))))))) {
        return mapPut(acc, head(c), true);
      } else {
        return acc;
      }
    }),
    new Map(),
    cfgs
  );
  if ((al_len(rds) === 0n)) {
    return [pubs, new Map(), rds];
  } else {
    const cand = xavListFold(
      ((acc, c) => {
        if ((pairp(tail(c)) && (!pubs.has(head(c))))) {
          return mapPut(acc, head(c), true);
        } else {
          return acc;
        }
      }),
      new Map(),
      cfgs
    );
    return [pubs, xavA64MvClrFix(cfgs, cand, null, 16n), rds];
  }
}

/**
 * Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
 * `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
 * re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
 * proven `mv-clr`/`rt-mv-clr` call.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {bigint} f1 @param {bigint} wmask @param {readonly unknown[]} mvSets @param {unknown} cfgm @returns {bigint} */
function xavA64StepMvFlags(ins, st, f1, wmask, mvSets, cfgm) {
  const op = head(ins);
  const cr0 = ((f1 >> 10n) & 31n);
  const cr1 = (((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
    al_truthy(al_at(st, 1n)) &&
    al_truthy(al_at(st, 2n)) &&
    al_equal(xavI2(ins), 29n) &&
    al_equal(xavI3(ins), 0n) &&
    al_truthy(fixnump(xavI1(ins))) &&
    (xavI1(ins) < 30n)) ? xavI1(ins) : ((al_eq(op, sym("ldp-post")) && al_equal(ins, [sym("ldp-post"), 29n, 30n, 31n, 2n])) ? 31n : (((cr0 < 30n) && (!((wmask & xavBit(cr0)) === 0n))) ? 31n : cr0)));
  const f2 = ((cr1 === cr0) ? f1 : ((f1 & 67077119n) | al_wrap((cr1 << 10n))));
  const w8 = (wmask & 255n);
  const f2b = (((!((f2 & 65536n) === 0n)) && (!(w8 === 0n))) ? (f2 | al_wrap((w8 << 17n))) : f2);
  if (al_eq(op, sym("blr"))) {
    return (f2b & (16n ^ 67108863n));
  } else if (al_eq(op, sym("bl"))) {
    const tgt = xavI1(ins);
    const mvPub = al_at(mvSets, 0n);
    const mvClr = al_at(mvSets, 1n);
    if ((al_truthy(xavA64RtMvClrP(tgt)) || (stringp(tgt) && mvClr.has(tgt)))) {
      return ((f2 & (33522656n ^ 67108863n)) | 16n);
    } else if (((!((f2b & 16n) === 0n)) && al_truthy(xavA64TgtMayMvP(tgt, mvPub, cfgm)))) {
      return (f2b & (16n ^ 67108863n));
    } else {
      return f2b;
    }
  } else if (((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
    al_equal(xavI2(ins), 28n) &&
    al_equal(xavI3(ins), 216n))) {
    const r = xavI1(ins);
    const k = ((al_truthy(fixnump(r)) && (al_at(st, 13n)).has(r)) ? ((al_at(st, 13n)).get(r) ?? null) : 0n);
    const kc = (((k >= 1n) && (k <= 8n)) ? k : 0n);
    if ((!((f2b & 65536n) === 0n))) {
      return ((f2b & (960n ^ 67108863n)) | (960n | 33423360n));
    } else if (((f2b & 32768n) === 0n)) {
      return ((f2b & (33728n ^ 67108863n)) | al_wrap((kc << 6n)));
    } else {
      const ko = ((f2b >> 6n) & 15n);
      const kn = (((kc === 0n) || (ko === 0n)) ? 15n : ((kc > ko) ? kc : ko));
      return ((f2b & (960n ^ 67108863n)) | al_wrap((kn << 6n)));
    }
  } else if (((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
    al_equal(xavI2(ins), 28n) &&
    al_equal(xavI3(ins), 224n))) {
    const r = xavI1(ins);
    const isCfp = (
      ((!(al_truthy(al_at(st, 1n)))) && (!(al_truthy(al_at(st, 2n)))) && al_equal(r, 29n))
        ? true
        : (
          al_truthy(al_at(st, 1n))
            ? (al_truthy(al_at(st, 2n)) ? (al_bool((cr0 < 30n)) && al_equal(r, cr0)) : null)
            : null
        )
    );
    if (al_equal(r, 31n)) {
      return ((f2 & (33522672n ^ 67108863n)) | 16n);
    } else if ((al_truthy(isCfp) && (((f2 >> 6n) & 15n) > 0n))) {
      return ((f2 & (33488944n ^ 67108863n)) | 32768n);
    } else if ((al_truthy(isCfp) &&
      ((al_at(st, 31n) & 768n) === 768n) &&
      al_truthy((() => {
        const ovw = (255n & ((al_at(st, 31n) & 254n) ^ 255n));
        return al_bool(((ovw & (xavA64AllPtrMask(st) | al_at(st, 33n))) === 0n));
      })()))) {
      const ovw = (255n & ((al_at(st, 31n) & 254n) ^ 255n));
      return ((f2 & (33522672n ^ 67108863n)) | (65536n | al_wrap((ovw << 17n))));
    } else {
      return ((f2 & (33522672n ^ 67108863n)) | 32n);
    }
  } else {
    return f2b;
  }
}

/**
 * Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
 * an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
 * layout/slot mismatches are never masked while staying strictly fail-closed.
 */
/** @param {readonly unknown[]} mirFns @param {boolean} v2P @param {string} mode @param {string} msgM @returns {string} */
function xavA64MirFailMsg(mirFns, lmod, v2P, mode, msgM) {
  if (((!(lmod === null)) && (stringFind(msgM, ": read of unwritten stack bytes ", 0n) >= 0n))) {
    const [okT2, msgT2] = xavA64Tier2VerifyMod(mirFns, lmod, v2P);
    if (al_truthy(okT2)) {
      return ("[" + mode + " A64-MIR] " + msgM);
    } else {
      return ("[" + mode + " A64-MIR-T2] " + msgT2);
    }
  } else {
    return ("[" + mode + " A64-MIR] " + msgM);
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
  const km = (al_truthy(trapP) ? 268435201n : 268435200n);
  const sa = al_at(st, 25n);
  return (65536n | ((sa & km) | al_wrap((((sa >> 30n) & km) << 30n))));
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
  } else if ((!((1n & al_at(st, 33n)) === 0n))) {
    return "catch-return value x0 is a call-clobbered dead register";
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

/** Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown. */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} acc @returns {bigint} */
function xavA64CatchDelivMask(imap, s, i, acc) {
  if ((i < s)) {
    return acc;
  } else {
    const ins = al_at(imap, i);
    if ((pairp(ins) &&
      (al_eq(head(ins), sym("str-x")) || al_eq(head(ins), sym("stur-x"))) &&
      al_equal(xavI2(ins), 28n) &&
      al_equal(xavI3(ins), 216n))) {
      const k = ((i > s) ? xavA64BlkRegSrc(imap, al_wrap((i - 1n)), xavI1(ins), 64n, null) : null);
      if ((al_truthy(fixnump(k)) && (k >= 1n) && (k <= 8n))) {
        return al_wrap((xavBit(k) - 1n));
      } else {
        return 255n;
      }
    } else {
      return xavA64CatchDelivMask(imap, s, al_wrap((i - 1n)), acc);
    }
  }
}

/**
 * "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
 * transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
 * frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
 * call-clobbered dead register.
 */
/** @param {readonly unknown[]} st @param {readonly unknown[]} imap @param {bigint} s @param {bigint} bodyEnd @returns {string} */
function xavA64CatchTailErr(st, imap, s, bodyEnd) {
  const pm = (255n & xavA64AllPtrMask(st));
  const cm = (xavA64CatchDelivMask(imap, s, al_wrap((bodyEnd - 1n)), 255n) & al_at(st, 33n));
  const fm = xavA64ForgedLanes(st, 0n, 0n);
  if ((!((!((al_at(st, 20n) & 2n) === 0n)) && (!((al_at(st, 17n) & xavBit(9n)) === 0n))))) {
    return "catch unwind tail without verified non-null catch-top in x9";
  } else if (al_truthy(xavA64HstkLiveP(al_at(st, 26n)))) {
    return "catch unwind tail with own catch record still installed";
  } else if ((!(pm === 0n))) {
    return ("catch unwind tail delivers a frame/stack/TC pointer in x" + al_str(xavFirstBitLoop(pm, 0n)));
  } else if ((!(cm === 0n))) {
    return ("catch unwind tail delivers a call-clobbered dead register in x" + al_str(xavFirstBitLoop(cm, 0n)));
  } else if ((!(fm === 0n))) {
    return ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" + al_str(xavFirstBitLoop(fm, 0n)));
  } else {
    return "";
  }
}

/**
 * Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
 * `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
 */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} nst @returns {readonly unknown[]} */
function xavA64MarkCdStp(ins, st, nst) {
  const cd = al_at(st, 33n);
  const es0 = al_at(nst, 23n);
  const nsp = al_at(nst, 0n);
  const r1 = xavI1(ins);
  const r2 = xavI2(ins);
  const es1 = ((!((cd & xavBit(r1)) === 0n)) ? mapPut(es0, nsp, (al_map_get_or(es0, nsp, 0n) | 8n)) : es0);
  const es2 = (
    (!((cd & xavBit(r2)) === 0n))
      ? mapPut(es1, al_wrap((nsp + 8n)), (al_map_get_or(es1, al_wrap((nsp + 8n)), 0n) | 8n))
      : es1
  );
  if (al_eq(es2, es0)) {
    return nst;
  } else {
    return mapPut(mapPut(nst, 23n, es2), 33n, (al_at(nst, 33n) | 2147483648n));
  }
}

/** Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`). */
/** @param {XaiStrIntMap} rmvM @param {bigint} retM @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64RmvTailErr(tgt, rmvM, retM, fnName, idx) {
  if (((retM <= 1n) || (stringp(tgt) && al_truthy(xavA64TrapLblP(tgt))))) {
    return "";
  } else if ((stringp(tgt) && rmvM.has(tgt) && (((rmvM.get(tgt) ?? null) & retM) === retM))) {
    return "";
  } else {
    return (fnName + "@" + al_str(idx) + ": raw-mv function tail-transfers to target " + al_str(tgt) + " that does not return all required GPR lanes");
  }
}

/**
 * Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
 * (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
 * its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
 * as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
 * `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} nst @param {boolean} mvEn @returns {readonly unknown[]} */
function xavA64StepPost(ins, st, nst, mvEn) {
  const op = head(ins);
  if (((al_at(st, 31n) === 0n) &&
    (!(al_truthy((() => {
      switch (op) {
        case sym("bl"):
        case sym("blr"):
        case sym("str-x"):
        case sym("stur-x"):
        case sym("stp-off"):
        case sym("stp-pre"):
        case sym("ldr-x"):
        case sym("ldur-x"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })()))))) {
    return nst;
  } else {
    const n0 = ((al_at(st, 33n) === 0n) ? nst : (al_truthy(xavA64CdStpPreP(ins)) ? xavA64MarkCdStp(ins, st, nst) : (al_truthy(xavA64CdOwnSpillP(ins, st)) ? xavA64MarkCdOwn(ins, st, nst) : nst)));
    const n1 = (
      al_truthy(xavA64DeadSpillP(ins, st))
        ? (() => {
          const [_s, boff] = xavA64StkBaseOff(xavI2(ins), st);
          const w = al_wrap((boff + xavI3(ins)));
          return mapPut(n0, 23n, mapPut(al_at(n0, 23n), w, (al_map_get_or(al_at(n0, 23n), w, 0n) | 4n)));
        })()
        : n0
    );
    const n2 = xavA64HdlvPost(ins, st, n1);
    if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")))) {
      const cd7 = ((al_truthy(mvEn) && (!((al_at(st, 20n) & 16n) === 0n))) ? (al_at(n2, 33n) & 254n) : 0n);
      const h0 = (al_at(n2, 31n) | xavA64DeadBits(196608n));
      const h1 = ((cd7 === 0n) ? h0 : ((cd7 | 256n) | (h0 & (2251799813685247n ^ -1n))));
      return mapPut(mapPut(n2, 16n, (al_at(n2, 16n) | 196608n)), 31n, h1);
    } else {
      return n2;
    }
  }
}

/**
 * Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
 * multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
 * left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
 * proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
 * `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
 * the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
 * (xav-a64-dead-m, xav-a64-hdlv-dead).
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
      const clr = (xavBit(xavI1(ins)) ^ 2147483647n);
      return mapPut(mapPut(mapPut(n2, 16n, (al_at(n2, 16n) & clr)), 33n, (al_at(n2, 33n) & clr)), 22n, (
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
                                                  (
                                                    al_bool((s < 31n)) &&
                                                    al_bool((((xavA64AllPtrMask(st) | (al_at(st, 25n) | al_at(st, 33n))) & xavBit(s)) === 0n))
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

/** Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple. */
// local
/** @param {XaiIntIntMap} ea @param {XaiIntIntMap} eb @returns {bigint} */
function xavA64DiscUniqSlot(ea, eb) {
  return al_map_fold(((acc, k, v) => {
    if (((acc === 1n) || (k >= 0n) || ((v & 2n) === 0n) || (!((al_map_get_or(eb, k, 0n) & 2n) === 0n)))) {
      return acc;
    } else if ((acc === 0n)) {
      return k;
    } else {
      return 1n;
    }
  }), 0n, ea);
}

/**
 * xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
 * tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
 */
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} e @param {readonly unknown[]} st @param {readonly unknown[]} saInfo @returns {[readonly unknown[], readonly unknown[]]} */
function xavA64RefineBranchMv(imap, s, e, st, saInfo) {
  const [stT0, stF0] = xavA64RefineBranch(imap, s, e, st);
  const i0 = al_wrap((e - 1n));
  const ins0 = al_at(imap, i0);
  const isBc = al_eq(head(ins0), sym("bcond"));
  const cc = (al_truthy(isBc) ? xavI1(ins0) : "");
  const [dm, sw] = (
  (al_truthy(isBc) && (al_equal(cc, "eq") || al_equal(cc, "ne")))
    ? xavA64SaDiscClear(imap, s, i0, st, al_at(saInfo, 0n))
    : [0n, 0n]
);
  const stT1 = (
    (((!(dm === 0n)) || (sw < 0n)) && al_equal(cc, "eq"))
      ? xavA64StDropSaMask(stT0, dm, sw)
      : stT0
  );
  const stF1 = (
    (((!(dm === 0n)) || (sw < 0n)) && al_equal(cc, "ne"))
      ? xavA64StDropSaMask(stF0, dm, sw)
      : stF0
  );
  const [tr, tk] = (
  (al_truthy(isBc) &&
    (al_equal(cc, "eq") || al_equal(cc, "ne")) &&
    ((!((al_at(st, 25n) >> 30n) === 0n)) || (al_len(al_at(st, 23n)) > 0n)))
    ? xavA64TagTestInfo(imap, s, i0)
    : [-1n, -1n]
);
  const pr = (
    (al_truthy(isBc) &&
      (al_equal(cc, "eq") || al_equal(cc, "ne")) &&
      (tk < 0n) &&
      (i0 >= al_wrap((s + 2n))) &&
      (!((al_at(st, 25n) >> 30n) === 0n)) &&
      al_truthy((() => {
        const p1 = al_at(imap, al_wrap((i0 - 1n)));
        const p2 = al_at(imap, al_wrap((i0 - 2n)));
        return (
          al_eq(head(p1), sym("cmp-i")) &&
          (
            al_equal(xavI1(p1), 0n) &&
            (
              al_equal(xavI2(p1), 7n) &&
              (
                al_eq(head(p2), sym("bl")) &&
                (stringp(xavI1(p2)) && al_bool((al_at(saInfo, 6n)).has(xavI1(p2))))
              )
            )
          )
        );
      })()))
      ? xavA64T5PredArgReg(
        imap,
        al_wrap((i0 - 3n)),
        ((al_wrap((i0 - 10n)) > s) ? al_wrap((i0 - 10n)) : s),
        0n
      )
      : -1n
  );
  const stT = ((((tk === 5n) || (tk === 1n)) && al_equal(cc, "eq")) ? xavA64StDropSlotFromLd(xavA64StDropHi(stT1, tr), imap, al_wrap((i0 - 3n)), tr, null) : (((pr >= 0n) && al_equal(cc, "ne")) ? xavA64StDropHi(stT1, pr) : stT1));
  const stF = ((((tk === 5n) || (tk === 1n)) && al_equal(cc, "ne")) ? xavA64StDropSlotFromLd(xavA64StDropHi(stF1, tr), imap, al_wrap((i0 - 3n)), tr, null) : (((pr >= 0n) && al_equal(cc, "eq")) ? xavA64StDropHi(stF1, pr) : stF1));
  if (((!al_truthy(isBc)) || ((al_at(st, 31n) & 1024n) === 0n))) {
    return [stT, stF];
  } else if (al_equal(cc, "ne")) {
    return [(((al_at(st, 31n) & 256n) === 0n) ? stT : xavA64StSetBit(stT, 20n, 16n)), xavA64StSetBit(stF, 31n, 512n)];
  } else if (al_equal(cc, "eq")) {
    return [xavA64StSetBit(stT, 31n, 512n), (((al_at(st, 31n) & 256n) === 0n) ? stF : xavA64StSetBit(stF, 20n, 16n))];
  } else {
    return [stT, stF];
  }
}

/** Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1). */
// local
/** @param {string} nm @param {readonly unknown[]} mvSets @param {XaiStrIntMap} rmvM @returns {bigint} */
function xavA64SaFnRetM(nm, mvSets, rmvM) {
  if ((al_at(mvSets, 0n)).has(nm)) {
    return 255n;
  } else {
    return al_map_get_or(rmvM, nm, 1n);
  }
}

/** Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers. */
// local
/** @returns {bigint} */
function xavA64RtSaPassMask(lbl) {
  if ((!(stringp(lbl) &&
    (al_len(lbl) >= 6n) &&
    (al_at(lbl, 0n) === 114n) &&
    (al_at(lbl, 1n) === 116n) &&
    (al_at(lbl, 2n) === 95n)))) {
    return 0n;
  } else {
    switch (al_at(lbl, 3n)) {
      case 98n:
      {
        if ((al_equal(lbl, "rt_b_car") ||
          al_equal(lbl, "rt_b_cdr") ||
          al_equal(lbl, "rt_b_caar") ||
          al_equal(lbl, "rt_b_cadr") ||
          al_equal(lbl, "rt_b_cdar") ||
          al_equal(lbl, "rt_b_cddr") ||
          al_equal(lbl, "rt_b_vec_ref") ||
          al_equal(lbl, "rt_b_at") ||
          al_equal(lbl, "rt_b_elt") ||
          al_equal(lbl, "rt_b_reverse") ||
          al_equal(lbl, "rt_b_vecx_tail") ||
          al_equal(lbl, "rt_b_vecx_take") ||
          al_equal(lbl, "rt_b_vecx_drop") ||
          al_equal(lbl, "rt_b_vecx_sub") ||
          al_equal(lbl, "rt_b_map_get") ||
          al_equal(lbl, "rt_b_map_get_raw") ||
          al_equal(lbl, "rt_b_map_get_sym_raw") ||
          al_equal(lbl, "rt_b_map_get_id_sub") ||
          al_equal(lbl, "rt_b_map_get_str_sub") ||
          al_equal(lbl, "rt_b_get") ||
          al_equal(lbl, "rt_b_str") ||
          al_equal(lbl, "rt_b_force"))) {
          return 1n;
        } else if ((al_equal(lbl, "rt_b_nth") || al_equal(lbl, "rt_b_assoc") || al_equal(lbl, "rt_b_member"))) {
          return 2n;
        } else if ((al_equal(lbl, "rt_b_append") ||
          al_equal(lbl, "rt_b_vecx_append") ||
          al_equal(lbl, "rt_b_vecx_push"))) {
          return 3n;
        } else {
          return 0n;
        }
      }
      case 102n:
      {
        if (al_equal(lbl, "rt_fbip_reverse")) {
          return 1n;
        } else {
          return 0n;
        }
      }
      case 109n:
      {
        if (al_equal(lbl, "rt_map_get_str_range")) {
          return 1n;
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
}

/**
 * Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
 * `lbl` into `(ataken, ext-clo)`.
 */
// local
/** @param {bigint} ar @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} ataken @param {boolean} extClo @returns {[ReadonlyMap<unknown, unknown>, boolean]} */
function xavA64SaAddAtaken(lbl, ar, cfgm, ataken, extClo) {
  if ((!stringp(lbl))) {
    return [ataken, extClo];
  } else if (cfgm.has(lbl)) {
    return [xavA64SaAtakenPut(ataken, lbl, ar), extClo];
  } else if (al_truthy(xavScloLblP(lbl))) {
    const ls = xavScloCodeLbls(lbl);
    const res = xavListFold(
      ((acc, fn) => {
        if (cfgm.has(fn)) {
          return cons(xavA64SaAtakenPut(head(acc), fn, -1n), true);
        } else {
          return acc;
        }
      }),
      cons(ataken, null),
      ls
    );
    return [head(res), (
      al_truthy(extClo)
        ? extClo
        : (al_bool((!al_truthy(tail(res)))) && al_bool((!al_truthy(xavScloSameUnitP(lbl)))))
    )];
  } else {
    return [ataken, extClo];
  }
}

/**
 * Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
 * bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
 * direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {bigint} m @param {string} nm @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} ataken @param {boolean} extClo @returns {[bigint, ReadonlyMap<unknown, unknown>, boolean]} */
function xavA64SaScanFn(imap, i, n, m, nm, cfgm, ataken, extClo) {
  if ((i >= n)) {
    return [m, ataken, extClo];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add")))) {
      const lbl = xavI2(ins);
      const ar = (
        (al_eq(op, sym("adr-lbl")) && al_equal(xavI1(ins), 0n))
          ? xavA64SaAllocCloArity(
            imap,
            al_wrap((i + 1n)),
            ((al_wrap((i + 7n)) < n) ? al_wrap((i + 7n)) : n),
            -1n
          )
          : -1n
      );
      const roAdr = (
        (stringp(lbl) &&
          ((al_eq(op, sym("adr-lbl")) && al_truthy(xavAmirUserNsP(lbl, "xba_dfk_"))) ||
            (al_eq(op, sym("adr-lbl-add")) &&
              al_equal(xavI3(ins), 2n) &&
              al_truthy(xavAmirUserNsP(lbl, "xstr_")))))
          ? 64n
          : 0n
      );
      const [at1, ex1] = xavA64SaAddAtaken(lbl, ar, cfgm, ataken, extClo);
      return xavA64SaScanFn(imap, al_wrap((i + 1n)), n, (m | (1n | roAdr)), nm, cfgm, at1, ex1);
    } else {
      const m1 = (() => {
        switch (op) {
          case sym("lbl"):
          case sym("mov-rr"):
          case sym("movz"):
          case sym("movn"):
          case sym("movk"):
          case sym("add-i"):
          case sym("sub-i"):
          case sym("add-i12"):
          case sym("sub-i12"):
          case sym("adds-i"):
          case sym("subs-i"):
          case sym("cmp-i"):
          case sym("cmp-r"):
          case sym("bcond"):
          case sym("cbz"):
          case sym("cbnz"):
          case sym("tbz"):
          case sym("tbnz"):
          case sym("ldur-x"):
          case sym("ldr-x"):
          case sym("stur-x"):
          case sym("str-x"):
          case sym("stp-off"):
          case sym("ldp-off"):
          case sym("stp-pre"):
          case sym("ldp-post"):
          case sym("ret"):
          case sym("and-bm"):
          case sym("orr-bm"):
          case sym("eor-bm"):
          case sym("ubfm"):
          case sym("sbfm"):
          case sym("add-r"):
          case sym("sub-r"):
          case sym("orr-r"):
          case sym("eor-r"):
          case sym("and-r"):
          case sym("bic-r"):
          case sym("mul"):
          case sym("sdiv"):
          case sym("udiv"):
          case sym("cset"):
          case sym("csel"):
          case sym("tst-bm"):
          case sym("brk"):
          case sym("nop"):
          {
            return m;
          }
          case sym("blr"):
          case sym("br"):
          {
            return (m | 2n);
          }
          case sym("ldr-rb"):
          case sym("ldr-rx"):
          case sym("ldr-rw"):
          case sym("ldr-rh"):
          {
            return (m | 8n);
          }
          case sym("ldr-rd"):
          case sym("ldur-d"):
          case sym("ldr-d"):
          {
            return (m | 12n);
          }
          case sym("bl"):
          case sym("b"):
          {
            const tgt = xavI1(ins);
            const m0 = (
              (al_equal(tgt, "rt_call_clo") ||
                al_equal(tgt, "rt_b_funcall") ||
                al_equal(tgt, "rt_b_apply") ||
                al_equal(tgt, "rt_tail_guard"))
                ? (m | 2n)
                : m
            );
            const m2 = (al_equal(tgt, nm) ? (m0 | 16n) : m0);
            if ((al_eq(op, sym("bl")) && al_equal(tgt, "rt_w1d_vec_writable"))) {
              return (m2 | 32n);
            } else {
              return m2;
            }
          }
          default:
          {
            if ((((m & 4n) === 0n) &&
              (al_truthy(xavA64FpToGprOpP(op)) ||
                al_truthy(xavA64FpStoreOpP(op)) ||
                (!(xavA64FpDestMask(ins) === 0n))))) {
              return (m | 4n);
            } else {
              return m;
            }
          }
        }
      })();
      return xavA64SaScanFn(imap, al_wrap((i + 1n)), n, m1, nm, cfgm, ataken, extClo);
    }
  }
}

/**
 * Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
 * either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
 */
// local
/** @param {string} tgt @param {readonly unknown[]} st @param {readonly unknown[]} ctx @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64SaParamStoreErr(tgt, st, ctx, fnName, idx) {
  const saRaw = al_at(st, 25n);
  const sa8 = (((saRaw & 1073741823n) | (saRaw >> 30n)) & 255n);
  const fsa = (al_at(st, 28n) & 4294902015n);
  const tcf = al_at(st, 24n);
  if (((sa8 === 0n) && (fsa === 0n) && (al_len(tcf) === 0n))) {
    return "";
  } else {
    const sv = al_map_get_or(al_at(al_at(ctx, 9n), 0n), tgt, null);
    const stin = ((sv === null) ? 0n : (al_at(sv, 5n) & 1023n));
    if ((stin === 0n)) {
      return "";
    } else {
      const tr = ((al_len(sv) >= 8n) ? al_at(sv, 7n) : 8589934591n);
      const tsink = xavA64SaTsinkMask(tr);
      const tcin = (((!((stin & 512n) === 0n)) && al_truthy(xavA64TcfHitsRdP(tcf, tsink))) ? 512n : 0n);
      const hit = ((sa8 | (((fsa === 0n) ? 0n : 256n) | tcin)) & stin);
      if ((hit === 0n)) {
        return "";
      } else {
        return xavA64SaSinkMsg(hit, tgt, fnName, idx);
      }
    }
  }
}

/**
 * Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
 * argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
 * carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
 */
/** @param {readonly unknown[]} st @param {readonly unknown[]} ctx @param {bigint} argMask @param {string} fnName @param {bigint} idx @param {string} who @returns {string} */
function xavA64SaIndStoreErr(st, ctx, argMask, fnName, idx, who) {
  const saInfo = al_at(ctx, 9n);
  const cstin0 = al_at(saInfo, 4n);
  if ((cstin0 === 0n)) {
    return "";
  } else {
    const imap = al_at(ctx, 3n);
    const c9 = al_map_get_or(al_at(st, 13n), 9n, 0n);
    const scOk = xavA64ScloMarkP(c9);
    const ar = (
      ((!al_truthy(scOk)) && vecp(imap))
        ? xavA64SaIndCallArity(
          imap,
          al_wrap((idx - 1n)),
          ((al_wrap((idx - 16n)) > 0n) ? al_wrap((idx - 16n)) : 0n)
        )
        : -1n
    );
    const cstin = (
      al_truthy(scOk)
        ? al_wrap((-281474976711000n - c9))
        : xavA64SaCstinFor(cstin0, al_at(saInfo, 5n), ar)
    );
    if ((cstin === 0n)) {
      return "";
    } else {
      const saRaw = al_at(st, 25n);
      const sa8 = ((((saRaw & 1073741823n) | (saRaw >> 30n)) & 255n) & argMask);
      const fsa = (((al_at(st, 28n) & 4294902015n) === 0n) ? 0n : 256n);
      const tcin = (al_truthy(xavA64TcfHasSaP(al_at(st, 24n))) ? 512n : 0n);
      const hit = ((sa8 | (fsa | tcin)) & cstin);
      if ((hit === 0n)) {
        return "";
      } else {
        return xavA64SaSinkMsg(hit, who, fnName, idx);
      }
    }
  }
}

/**
 * Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
 * bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
 */
// local
/** @param {XaiIntIntMap} es @param {bigint} boff @param {bigint} skip @param {bigint} j @param {bigint} narg @param {bigint} cstin @returns {boolean} */
function xavA64SaStagedHitP(es, boff, skip, j, narg, cstin) {
  if ((j >= narg)) {
    return null;
  } else if ((al_truthy(((j < 8n) ? al_bool((!((cstin & xavBit(j)) === 0n))) : al_bool((!((cstin & 512n) === 0n))))) &&
    al_truthy(xavA64WordBitOverlapP(
      es,
      al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8n)))),
      al_wrap((boff + al_wrap((al_wrap((al_wrap((skip + j)) + 1n)) * 8n)))),
      18n
    )))) {
    return true;
  } else {
    return xavA64SaStagedHitP(es, boff, skip, al_wrap((j + 1n)), narg, cstin);
  }
}

/**
 * Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
 * any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
 */
// local
/** @param {string} tgt @param {readonly unknown[]} st @param {readonly unknown[]} ctx @param {bigint} creg @param {bigint} areg @param {bigint} skip @param {string} fnName @param {bigint} idx @returns {string} */
function xavA64SaIndDispErr(tgt, st, ctx, creg, areg, skip, fnName, idx) {
  const saInfo = al_at(ctx, 9n);
  const cstin0 = al_at(saInfo, 4n);
  if ((cstin0 === 0n)) {
    return "";
  } else {
    const hasK = (al_bool((al_at(st, 13n)).has(creg)) && al_bool((((al_at(st, 13n)).get(creg) ?? null) >= 0n)));
    const k = (al_truthy(hasK) ? ((al_at(st, 13n)).get(creg) ?? null) : 8n);
    const narg = al_wrap((k - skip));
    const c0 = (al_equal(tgt, "rt_call_clo") ? al_map_get_or(al_at(st, 13n), 0n, 0n) : (((al_at(st, 15n)).has(areg) && al_truthy(al_at(st, 1n))) ? (() => {
      const xo = al_wrap((((al_at(st, 15n)).get(areg) ?? null) - al_at(st, 3n)));
      if (((xo < 0n) && (xo >= -1000n))) {
        return al_map_get_or(al_at(st, 13n), al_wrap((4000n + xo)), 0n);
      } else {
        return 0n;
      }
    })() : 0n));
    const scOk = xavA64ScloMarkP(c0);
    const ar = (
      ((!al_truthy(scOk)) && (!(al_equal(tgt, "rt_b_apply"))) && al_truthy(hasK) && (narg >= 0n))
        ? narg
        : -1n
    );
    const cstin = (
      al_truthy(scOk)
        ? al_wrap((-281474976711000n - c0))
        : xavA64SaCstinFor(cstin0, al_at(saInfo, 5n), ar)
    );
    if ((cstin === 0n)) {
      return "";
    } else {
      const fsa = (((al_at(st, 28n) & 4294902015n) === 0n) ? 0n : 256n);
      const tcin = (al_truthy(xavA64TcfHasSaP(al_at(st, 24n))) ? 512n : 0n);
      const hit0 = ((fsa | tcin) & cstin);
      if ((!(hit0 === 0n))) {
        return xavA64SaSinkMsg(hit0, tgt, fnName, idx);
      } else if ((((cstin & 767n) === 0n) || (!(al_at(st, 15n)).has(areg)))) {
        return "";
      } else {
        const boff = ((al_at(st, 15n)).get(areg) ?? null);
        const hit = (
          ((!(al_equal(tgt, "rt_b_apply"))) && al_truthy(hasK) && (narg >= 0n) && (narg <= 32n))
            ? xavA64SaStagedHitP(al_at(st, 23n), boff, skip, 0n, narg, cstin)
            : (
              (narg > 0n)
                ? (
                  (!((cstin & 255n) === 0n))
                    ? xavA64WordBitOverlapP(
                      al_at(st, 23n),
                      al_wrap((boff + al_wrap((skip * 8n)))),
                      al_wrap((boff + al_wrap((((k < 8n) ? k : 8n) * 8n)))),
                      18n
                    )
                    : null
                )
                : null
            )
        );
        if ((!al_truthy(hit))) {
          return "";
        } else {
          return (fnName + "@" + al_str(idx) + ": forbidden static code/data label address in staged arguments to " + tgt + " (stores through parameter)");
        }
      }
    }
  }
}

/** Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1. */
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} r @returns {bigint} */
function xavA64SaFindMovz(imap, j, lim, r) {
  if ((j < lim)) {
    return -1n;
  } else {
    const ins = al_at(imap, j);
    if ((al_eq(head(ins), sym("movz")) && al_equal(xavI1(ins), r) && al_equal(xavI3(ins), 0n))) {
      return xavI2(ins);
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(r)) === 0n))) {
      return -1n;
    } else {
      return xavA64SaFindMovz(imap, al_wrap((j - 1n)), lim, r);
    }
  }
}

/** Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`. */
// local
/** @param {bigint} spUnk @param {bigint} boff @param {bigint} skip @param {bigint} j @param {bigint} narg @param {bigint} m10 @param {bigint} acc @returns {bigint} */
function xavA64SaStagedLoop(spSa, spUnk, boff, skip, j, narg, m10, acc) {
  if ((j >= narg)) {
    return acc;
  } else {
    const hit = ((j < 8n) ? al_bool((!((m10 & xavBit(j)) === 0n))) : al_bool((!((m10 & 512n) === 0n))));
    return xavA64SaStagedLoop(spSa, spUnk, boff, skip, al_wrap((j + 1n)), narg, m10, (
      al_truthy(hit)
        ? (acc | xavA64SaStkRead(spSa, spUnk, al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8n)))), 8n))
        : acc
    ));
  }
}

/**
 * Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
 * falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
 */
// local
/** @param {unknown} tgt @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} m10 @param {bigint} spUnk @returns {bigint} */
function xavA64SaStagedProv(tgt, imap, s, i, m10, spSa, spUnk, spOff) {
  if (((m10 & 767n) === 0n)) {
    return 0n;
  } else {
    const isCc = al_equal(tgt, "rt_call_clo");
    const isFc = al_equal(tgt, "rt_b_funcall");
    const creg = (al_truthy(isCc) ? 1n : 0n);
    const areg = (al_truthy(isCc) ? 2n : 1n);
    const skip = (al_truthy(isCc) ? 0n : 1n);
    const lim = ((al_wrap((i - 8n)) > s) ? al_wrap((i - 8n)) : s);
    const k = (
      (al_truthy(isCc) || al_truthy(isFc))
        ? xavA64SaFindMovz(imap, al_wrap((i - 1n)), lim, creg)
        : -1n
    );
    if (((al_truthy(isCc) || al_truthy(isFc)) &&
      (k >= skip) &&
      (k <= 32n) &&
      (!(spOff === null)) &&
      spOff.has(areg))) {
      return xavA64SaStagedLoop(spSa, spUnk, (spOff.get(areg) ?? null), skip, 0n, al_wrap((k - skip)), m10, 0n);
    } else if (((m10 & 255n) === 0n)) {
      return 0n;
    } else {
      return xavA64SaStkAll(spSa, spUnk);
    }
  }
}

/**
 * Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
 * parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {bigint} spRel @returns {[unknown, bigint, unknown, bigint]} */
function xavA64SaStepStore(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff) {
  const op = head(ins);
  const dbase = xavA64DynStoreBase(ins);
  if ((dbase >= 0n)) {
    const didx = xavA64DynIndex(ins);
    const stB = (
      ((dbase === 31n) ||
        (dbase === 29n) ||
        (dbase === 28n) ||
        (!(((spm | tcm) & xavA64RegBit(dbase, null)) === 0n)))
        ? 0n
        : xavA64PGet(dbase, p0, p1, p2, p3, p4, p5)
    );
    const stI = (((didx >= 0n) && (didx < 30n)) ? xavA64PGet(didx, p0, p1, p2, p3, p4, p5) : 0n);
    const stM = (stB | stI);
    const dp = (
      al_truthy(xavA64FpStoreOpP(op))
        ? xavA64FpGet(xavI1(ins), fp0, fp1, fph)
        : xavA64PGet(xavI1(ins), p0, p1, p2, p3, p4, p5)
    );
    const isSp = (
      al_bool((dbase === 31n)) ||
      (al_bool((dbase === 29n)) || al_bool((!((spm & xavA64RegBit(dbase, null)) === 0n))))
    );
    const isTc = (al_bool((dbase === 28n)) || al_bool((!((tcm & xavA64RegBit(dbase, null)) === 0n))));
    return [spSa, (al_truthy(isSp) ? (spUnk | dp) : spUnk), (al_truthy(isTc) ? xavA64SaTcOrUnk(tc, dp) : tc), (stM & 3071n)];
  } else {
    const [isSt, base, lo, _hi] = xavA64StoreSpan(ins);
    if ((!al_truthy(isSt))) {
      return [spSa, spUnk, tc, 0n];
    } else {
      const isFp = xavA64FpStoreOpP(op);
      const v1 = (
        al_truthy(isFp)
          ? xavA64FpGet(xavI1(ins), fp0, fp1, fph)
          : xavA64PGet(xavI1(ins), p0, p1, p2, p3, p4, p5)
      );
      const isPr = (
        al_eq(op, sym("stp-off")) ||
        (al_eq(op, sym("stp-pre")) || (al_eq(op, sym("stp-d-off")) || al_eq(op, sym("stp-q-off"))))
      );
      const v2 = (
        al_truthy(isPr)
          ? (
            al_truthy(isFp)
              ? xavA64FpGet(xavI2(ins), fp0, fp1, fph)
              : xavA64PGet(xavI2(ins), p0, p1, p2, p3, p4, p5)
          )
          : 0n
      );
      const vall = (v1 | v2);
      const isSpExact = (al_bool((base === 31n)) && al_bool((spRel <= 0n)));
      const isX29 = (
        (base === 29n)
          ? true
          : (al_truthy(isSpExact) ? isSpExact : (al_bool((!(spOff === null))) && al_bool(spOff.has(base))))
      );
      const xlo = ((base === 29n) ? lo : (al_truthy(isSpExact) ? al_wrap((spRel + lo)) : (al_truthy(isX29) ? al_wrap(((spOff.get(base) ?? null) + lo)) : lo)));
      if ((al_truthy(isX29) &&
        (al_eq(op, sym("str-x")) ||
          al_eq(op, sym("stur-x")) ||
          al_eq(op, sym("str-d")) ||
          al_eq(op, sym("stur-d"))))) {
        return [xavA64SaStkPut(spSa, xlo, v1), spUnk, tc, 0n];
      } else if ((al_truthy(isX29) &&
        (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-pre")) || al_eq(op, sym("stp-d-off"))))) {
        return [xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), al_wrap((xlo + 8n)), v2), spUnk, tc, 0n];
      } else if ((al_truthy(isX29) && (al_eq(op, sym("str-q")) || al_eq(op, sym("stur-q"))))) {
        return [xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), al_wrap((xlo + 8n)), v1), spUnk, tc, 0n];
      } else if ((al_truthy(isX29) && al_eq(op, sym("stp-q-off")))) {
        const s1 = xavA64SaStkPut(xavA64SaStkPut(spSa, xlo, v1), al_wrap((xlo + 8n)), v1);
        const s2 = xavA64SaStkPut(xavA64SaStkPut(s1, al_wrap((xlo + 16n)), v2), al_wrap((xlo + 24n)), v2);
        return [s2, spUnk, tc, 0n];
      } else if (((base === 31n) ||
        al_truthy(isX29) ||
        ((base >= 0n) && (base < 31n) && (!((spm & xavBit(base)) === 0n))))) {
        return [spSa, (spUnk | vall), tc, 0n];
      } else if (((base === 28n) &&
        (lo >= 512n) &&
        (lo < 8704n) &&
        (al_eq(op, sym("str-x")) ||
          al_eq(op, sym("stur-x")) ||
          al_eq(op, sym("str-d")) ||
          al_eq(op, sym("stur-d"))))) {
        return [spSa, spUnk, xavA64SaTcPut(tc, lo, v1), 0n];
      } else if (((base === 28n) &&
        (lo >= 512n) &&
        (lo < 8696n) &&
        (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-d-off"))))) {
        return [spSa, spUnk, xavA64SaTcPut(xavA64SaTcPut(tc, lo, v1), al_wrap((lo + 8n)), v2), 0n];
      } else if (((base === 28n) || ((base >= 0n) && (base < 31n) && (!((tcm & xavBit(base)) === 0n))))) {
        return [spSa, spUnk, xavA64SaTcOrUnk(tc, vall), 0n];
      } else {
        return [spSa, spUnk, tc, (xavA64PGet(base, p0, p1, p2, p3, p4, p5) & 3071n)];
      }
    }
  }
}

/**
 * Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
 * instruction `ins`, returning `(values next-st-vec stin tcrd)`.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {bigint} spRel @param {bigint} tcProbe @param {boolean} xstrB @returns {[readonly unknown[], bigint, bigint]} */
function xavA64SaStepGeneric(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, tcProbe, xstrB) {
  const op = head(ins);
  const w30 = (xavA64GprWriteMask(ins) & 1073741823n);
  const dm = xavA64FpDestMask(ins);
  const vrm = xavA64GprValReadMask(ins);
  const spm1 = (
    (w30 === 0n)
      ? spm
      : (() => {
        const s0 = ((spm & (w30 ^ 2147483647n)) | 536870912n);
        const s1 = ((!((vrm & (spm & 2147483647n)) === 0n)) ? (s0 | w30) : s0);
        const z0 = ((((w30 & 1n) === 0n) && (!((spm & 2147483648n) === 0n))) ? 1n : 0n);
        const wr0 = ((spm >> 32n) & 31n);
        const wr = (((wr0 >= 31n) || (!((w30 & (1n | xavBit(wr0))) === 0n))) ? 31n : wr0);
        const z11 = ((((w30 & 2048n) === 0n) && (!((spm & 137438953472n) === 0n))) ? 1n : 0n);
        const okw0 = ((spm >> 38n) & 31n);
        const okw = (((okw0 >= 31n) || (!((w30 & xavBit(okw0)) === 0n))) ? 31n : okw0);
        return (xavA64SpmPack(s1, z0, wr, z11, okw) | ((((w30 & 1n) === 0n) ? (spm & 8796093022208n) : 0n) | (((w30 & 2n) === 0n) ? (spm & 17592186044416n) : 0n)));
      })()
  );
  const tcm1 = (
    (w30 === 0n)
      ? tcm
      : (() => {
        const tlo0 = (((tcm & 1073741823n) & (w30 ^ 1073741823n)) | 268435456n);
        const tlo = ((!(((vrm & 1073741823n) & (tcm & 1073741823n)) === 0n)) ? (tlo0 | w30) : tlo0);
        const nhi = ((tcm >> 30n) & ((w30 & 536870911n) ^ 536870911n));
        return (tlo | al_wrap((nhi << 30n)));
      })()
  );
  const sr1 = (
    (al_eq(op, sym("stp-pre")) && al_equal(xavI3(ins), 31n))
      ? ((spRel <= 0n) ? al_wrap((spRel + al_wrap((8n * xavI4(ins))))) : 1n)
      : spRel
  );
  const so1 = ((spOff === null) ? null : xavA64SpoffDelMask(spOff, w30));
  const w = xavA64LoadWidth(op);
  const [gv, tr1] = ((w30 === 0n) ? [0n, 0n] : (al_truthy(xavA64FpToGprOpP(op)) ? [xavA64FpReadMask(xavA64FpSrcMask(ins), fp0, fp1, fph, 0n), 0n] : ((w > 0n) ? (() => {
  const di = xavA64DynIndex(ins);
  const b = ((al_eq(op, sym("ldp-off")) || al_eq(op, sym("ldp-post"))) ? xavI3(ins) : xavI2(ins));
  if ((di >= 0n)) {
    const tcP = (
      al_bool((b === 28n)) ||
      (
        al_bool((!((tcm & xavA64RegBit(b, null)) === 0n))) ||
        al_bool((!((tcm & xavA64RegBit(di, null)) === 0n)))
      )
    );
    return [((
      ((b === 31n) ||
        (!((spm & xavA64RegBit(b, null)) === 0n)) ||
        (!((spm & xavA64RegBit(di, null)) === 0n)))
        ? xavA64SaStkAll(spSa, spUnk)
        : 0n
    ) | ((al_truthy(tcP) ? (512n | xavA64SaTcOut(tc)) : 0n) | ((al_truthy(xstrB) ? 0n : xavA64PGet(b, p0, p1, p2, p3, p4, p5)) | xavA64PGet(di, p0, p1, p2, p3, p4, p5)))), (al_truthy(tcP) ? 4294967296n : 0n)];
  } else {
    return xavA64SaLoadw(b, xavA64LoadOff(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, tcProbe);
  }
})() : [xavA64PReadMask((vrm & 1073741823n), p0, p1, p2, p3, p4, p5, 0n), 0n])));
  const [sp1, su1, tc1, st1] = (() => {
  switch (op) {
    case sym("add-r"):
    case sym("sub-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("and-r"):
    case sym("csel"):
    case sym("movk"):
    case sym("mul"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("madd"):
    case sym("msub"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("orr-r-lsl"):
    case sym("add-ext"):
    case sym("sub-ext"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldr-rx"):
    case sym("ldr-rb"):
    case sym("ldr-rd"):
    case sym("ldur-d"):
    case sym("ldr-d"):
    case sym("fcmp-d"):
    case sym("fadd-d"):
    case sym("fsub-d"):
    case sym("fmul-d"):
    case sym("fdiv-d"):
    case sym("fmov-dd"):
    case sym("fmov-di"):
    case sym("v-movi0"):
    case sym("fmov-dx"):
    case sym("fmov-xd"):
    case sym("scvtf-dx"):
    case sym("fcvtzs-xd"):
    case sym("v-dup-gpr"):
    {
      return [spSa, spUnk, tc, 0n];
    }
    default:
    {
      return xavA64SaStepStore(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff);
    }
  }
})();
  const [q0, q1, q2, q3, q4, q5] = xavA64PSetMask(w30, gv, p0, p1, p2, p3, p4, p5);
  if ((dm === 0n)) {
    return [[q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1];
  } else if ((al_eq(op, sym("ldp-d-off")) &&
    (al_equal(xavI3(ins), 29n) ||
      (al_equal(xavI3(ins), 31n) && (spRel <= 0n)) ||
      ((!(spOff === null)) && spOff.has(xavI3(ins)))))) {
    const b = xavI3(ins);
    const bo = (al_equal(b, 29n) ? 0n : (al_equal(b, 31n) ? spRel : (spOff.get(b) ?? null)));
    const lo = al_wrap((bo + al_wrap((8n * xavI4(ins)))));
    const v1 = xavA64SaStkRead(spSa, spUnk, lo, 8n);
    const v2 = xavA64SaStkRead(spSa, spUnk, al_wrap((lo + 8n)), 8n);
    const [a0, a1, ah] = xavA64FpSet(xavI1(ins), v1, fp0, fp1, fph);
    const [n0, n1, nh] = xavA64FpSet(xavI2(ins), v2, a0, a1, ah);
    return [[q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1];
  } else {
    const [fv, tr2] = (() => {
  switch (op) {
    case sym("fmov-dx"):
    case sym("fmov-sx"):
    case sym("scvtf-dx"):
    {
      return [xavA64PGet(xavI2(ins), p0, p1, p2, p3, p4, p5), 0n];
    }
    case sym("v-dup-gpr"):
    {
      return [xavA64PGet(xavI3(ins), p0, p1, p2, p3, p4, p5), 0n];
    }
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
      const b = nth(((al_eq(op, sym("ldp-d-off")) || al_eq(op, sym("ldp-q-off"))) ? 3n : 2n), ins);
      const di = xavA64DynIndex(ins);
      const roF64 = xavA64RoSaLoadOkP(ins, spOff);
      if ((al_truthy(roF64) && (di < 0n))) {
        return [0n, 0n];
      } else if ((di >= 0n)) {
        const tcP = (
          al_bool((b === 28n)) ||
          (
            al_bool((!((tcm & xavA64RegBit(b, null)) === 0n))) ||
            al_bool((!((tcm & xavA64RegBit(di, null)) === 0n)))
          )
        );
        return [((
          ((b === 31n) ||
            (!((spm & xavA64RegBit(b, null)) === 0n)) ||
            (!((spm & xavA64RegBit(di, null)) === 0n)))
            ? xavA64SaStkAll(spSa, spUnk)
            : 0n
        ) | ((al_truthy(tcP) ? (512n | xavA64SaTcOut(tc)) : 0n) | ((al_truthy(roF64) ? 0n : xavA64PGet(b, p0, p1, p2, p3, p4, p5)) | xavA64PGet(di, p0, p1, p2, p3, p4, p5)))), (al_truthy(tcP) ? 4294967296n : 0n)];
      } else {
        return xavA64SaLoadw(b, xavA64LoadOff(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, tcProbe);
      }
    }
    default:
    {
      return [xavA64FpReadMask(xavA64FpSrcMask(ins), fp0, fp1, fph, 0n), 0n];
    }
  }
})();
    const [n0, n1, nh] = xavA64FpSetMask(dm, fv, fp0, fp1, fph);
    return [[q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, (tr1 | tr2)];
  }
}

/**
 * Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
 * unwritten TC slot read bit into `tcrd`.
 */
// local
/** @param {bigint} b @param {bigint} off @param {bigint} w @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {bigint} spRel @param {bigint} tcProbe @returns {[bigint, bigint]} */
function xavA64SaLoadw(b, off, w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, tcProbe) {
  if ((b === 29n)) {
    return [xavA64SaStkRead(spSa, spUnk, off, w), 0n];
  } else if (((b === 31n) && (spRel <= 0n))) {
    return [xavA64SaStkRead(spSa, spUnk, al_wrap((spRel + off)), w), 0n];
  } else if (((!(spOff === null)) && spOff.has(b))) {
    return [xavA64SaStkRead(spSa, spUnk, al_wrap(((spOff.get(b) ?? null) + off)), w), 0n];
  } else if (((b === 31n) || ((b >= 0n) && (b < 31n) && (!((spm & xavBit(b)) === 0n))))) {
    return [xavA64SaStkAll(spSa, spUnk), 0n];
  } else if ((b === 28n)) {
    return xavA64SaTcReadInfo(tc, off, w, tcProbe);
  } else if (((b >= 0n) && (b < 31n) && (!((tcm & xavBit(b)) === 0n)))) {
    return [(512n | xavA64SaTcOut(tc)), 4294967296n];
  } else {
    return [xavA64PGet(b, p0, p1, p2, p3, p4, p5), 0n];
  }
}

/** Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op. */
// local
/** @param {string} op @param {readonly unknown[]} ins @param {bigint} d @param {bigint} sr @param {bigint} spRel @param {bigint} fnFl @returns {[bigint, unknown]} */
function xavA64SaStepSpAlu(op, ins, d, sr, spRel, spOff, fnFl) {
  if (((d === 29n) && al_eq(op, sym("mov-rr")) && al_equal(sr, 31n))) {
    return [0n, spOff];
  } else if (((d === 31n) && al_eq(op, sym("mov-rr")) && al_equal(sr, 29n))) {
    return [0n, spOff];
  } else if (((d === 31n) &&
    (al_eq(op, sym("add-i")) ||
      al_eq(op, sym("sub-i")) ||
      al_eq(op, sym("add-i12")) ||
      al_eq(op, sym("sub-i12"))) &&
    al_equal(sr, 31n) &&
    (spRel <= 0n))) {
    return [al_wrap((spRel + (al_eq(op, sym("add-i")) ? xavI3(ins) : (al_eq(op, sym("sub-i")) ? al_wrap((0n - xavI3(ins))) : (al_eq(op, sym("add-i12")) ? al_wrap((4096n * xavI3(ins))) : al_wrap((-4096n * xavI3(ins)))))))), spOff];
  } else if ((d === 31n)) {
    return [1n, spOff];
  } else if (((al_eq(op, sym("mov-rr")) ||
      al_eq(op, sym("add-i")) ||
      al_eq(op, sym("sub-i")) ||
      al_eq(op, sym("add-i12")) ||
      al_eq(op, sym("sub-i12"))) &&
    (al_equal(sr, 29n) ||
      (al_equal(sr, 31n) && (spRel <= 0n)) ||
      ((!(spOff === null)) && spOff.has(sr))))) {
    const bo = (al_equal(sr, 29n) ? 0n : (al_equal(sr, 31n) ? spRel : (spOff.get(sr) ?? null)));
    const dl = (al_eq(op, sym("mov-rr")) ? 0n : (al_eq(op, sym("add-i")) ? xavI3(ins) : (al_eq(op, sym("sub-i")) ? al_wrap((0n - xavI3(ins))) : (al_eq(op, sym("add-i12")) ? al_wrap((4096n * xavI3(ins))) : al_wrap((-4096n * xavI3(ins)))))));
    const s0 = ((spOff === null) ? null : xavA64SpoffDel(spOff, d));
    return [spRel, mapPut(((s0 === null) ? new Map() : s0), d, al_wrap((bo + dl)))];
  } else if ((al_eq(op, sym("sub-i")) &&
    (d === 0n) &&
    al_equal(xavI3(ins), 5n) &&
    al_truthy(fixnump(sr)) &&
    (sr >= 0n) &&
    (sr < 19n) &&
    (!(spOff === null)) &&
    spOff.has(al_wrap((100n + sr))))) {
    const v = (spOff.get(al_wrap((100n + sr))) ?? null);
    const s0 = xavA64SpoffDel(spOff, 0n);
    return [spRel, mapPut(((s0 === null) ? new Map() : s0), 201n, v)];
  } else if (((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
    al_truthy(fixnump(d)) &&
    (d >= 0n) &&
    (d < 30n) &&
    al_truthy(fixnump(sr)) &&
    (!(spOff === null)) &&
    (!(xavA64XstrStepAdd(op, ins, al_map_get_or(spOff, al_wrap((300n + sr)), 0n)) === 0n)))) {
    const nm = xavA64XstrStepAdd(op, ins, al_map_get_or(spOff, al_wrap((300n + sr)), 0n));
    const s0 = xavA64SpoffDel(spOff, d);
    return [spRel, mapPut(((s0 === null) ? new Map() : s0), al_wrap((300n + d)), nm)];
  } else if ((al_eq(op, sym("mov-rr")) &&
    al_truthy(fixnump(d)) &&
    (d >= 0n) &&
    (d < 30n) &&
    al_truthy(fixnump(sr)) &&
    (!(spOff === null)) &&
    spOff.has(al_wrap((300n + sr))))) {
    const s0 = xavA64SpoffDel(spOff, d);
    return [spRel, mapPut(((s0 === null) ? new Map() : s0), al_wrap((300n + d)), (spOff.get(al_wrap((300n + sr))) ?? null))];
  } else if (((!((fnFl & 2n) === 0n)) &&
    al_eq(op, sym("mov-rr")) &&
    (d >= 19n) &&
    (d <= 25n) &&
    al_truthy(fixnump(sr)) &&
    (sr >= 0n) &&
    (sr < 19n))) {
    const s0 = xavA64SpoffDel(spOff, d);
    return [spRel, mapPut(((s0 === null) ? new Map() : s0), al_wrap((100n + sr)), d)];
  } else if ((spOff === null)) {
    return [spRel, null];
  } else {
    return [spRel, xavA64SpoffDel(spOff, d)];
  }
}

/**
 * Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
 * proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
 * paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
 */
// local
/** @param {bigint} spm31 @param {bigint} z0 @param {bigint} wr @param {bigint} z11 @param {bigint} okw @returns {bigint} */
function xavA64SpmPack(spm31, z0, wr, z11, okw) {
  return ((spm31 & 2147483647n) | (((z0 === 0n) ? 0n : 2147483648n) | (al_wrap(((wr & 31n) << 32n)) | (((z11 === 0n) ? 0n : 137438953472n) | al_wrap(((okw & 31n) << 38n))))));
}

/**
 * Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
 * with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
 * `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
 */
// local
/** @param {string} op @param {readonly unknown[]} ins @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} spm @param {bigint} d @returns {bigint} */
function xavA64SpmMetaStep(op, ins, imap, s, i, spm, d) {
  const z0 = (((spm & 2147483648n) === 0n) ? 0n : 1n);
  const wr = ((spm >> 32n) & 31n);
  const z11 = (((spm & 137438953472n) === 0n) ? 0n : 1n);
  const okw = ((spm >> 38n) & 31n);
  const okw1 = ((d === okw) ? 31n : okw);
  const nt5 = (spm & 8796093022208n);
  const nt51 = (spm & 17592186044416n);
  if ((d === 0n)) {
    const nt5b = (
      (al_eq(op, sym("movz")) &&
        al_equal(xavI3(ins), 0n) &&
        al_truthy(fixnump(xavI2(ins))) &&
        (!((xavI2(ins) & 7n) === 5n)) &&
        (!((xavI2(ins) & 7n) === 1n)))
        ? 8796093022208n
        : 0n
    );
    return ((nt5b | nt51) | ((al_eq(op, sym("movz")) && al_equal(xavI2(ins), 0n) && al_equal(xavI3(ins), 0n)) ? xavA64SpmPack(spm, 1n, 31n, z11, okw1) : ((al_eq(op, sym("movz")) && al_equal(xavI2(ins), 1n) && al_equal(xavI3(ins), 0n)) ? xavA64SpmPack(spm, 0n, okw1, z11, okw1) : ((al_eq(op, sym("mov-rr")) && al_equal(xavI2(ins), 11n) && (z11 === 1n)) ? xavA64SpmPack(spm, 1n, 31n, z11, okw1) : ((al_eq(op, sym("mov-rr")) &&
      al_truthy(fixnump(xavI2(ins))) &&
      (xavI2(ins) >= 0n) &&
      (xavI2(ins) < 30n) &&
      (xavA64SaFindK48(
        imap,
        al_wrap((i - 1n)),
        ((al_wrap((i - 20n)) > 0n) ? al_wrap((i - 20n)) : 0n),
        xavI2(ins)
      ) === 0n)) ? xavA64SpmPack(spm, 1n, 31n, z11, okw1) : ((al_eq(op, sym("cset")) &&
      al_equal(xavI2(ins), "ne") &&
      (wr < 31n) &&
      (i > s) &&
      al_truthy((() => {
        const pv = al_at(imap, al_wrap((i - 1n)));
        return (al_eq(head(pv), sym("cmp-i")) && (al_equal(xavI1(pv), 0n) && al_equal(xavI2(pv), 0n)));
      })())) ? xavA64SpmPack(spm, 0n, wr, z11, okw1) : ((al_eq(op, sym("and-r")) &&
      (wr < 31n) &&
      (al_equal(xavI2(ins), 0n) || al_equal(xavI3(ins), 0n))) ? xavA64SpmPack(spm, 0n, wr, z11, okw1) : xavA64SpmPack(spm, 0n, 31n, z11, okw1))))))));
  } else if ((d === 1n)) {
    return (spm & 17592186044415n);
  } else if ((d === 11n)) {
    return ((nt5 | nt51) | xavA64SpmPack(spm, z0, ((d === wr) ? 31n : wr), ((al_eq(op, sym("movz")) && al_equal(xavI2(ins), 0n) && al_equal(xavI3(ins), 0n)) ? 1n : 0n), okw1));
  } else if (((d === wr) || (d === okw))) {
    return ((nt5 | nt51) | xavA64SpmPack(spm, z0, ((d === wr) ? 31n : wr), z11, okw1));
  } else {
    return spm;
  }
}

/**
 * Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
 * returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
 * spilled `x29` frame slot.
 */
// local
/** @param {unknown} tgt @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @returns {[bigint, bigint]} */
function xavA64SaBlWrInfo(tgt, imap, s, i, spOff) {
  if ((al_equal(tgt, "rt_w1d_vec_writable") && (i > s))) {
    const pv = al_at(imap, al_wrap((i - 1n)));
    if ((al_eq(head(pv), sym("sub-i")) &&
      al_equal(xavI1(pv), 0n) &&
      al_equal(xavI3(pv), 5n) &&
      al_truthy(fixnump(xavI2(pv))))) {
      const r = xavI2(pv);
      if (((r >= 19n) && (r <= 25n))) {
        return [r, 0n];
      } else if (((!(spOff === null)) && spOff.has(201n))) {
        const v = (spOff.get(201n) ?? null);
        if ((v < 0n)) {
          return [31n, v];
        } else {
          return [v, 0n];
        }
      } else if (((r >= 0n) && (r < 19n) && (!(spOff === null)) && spOff.has(al_wrap((100n + r))))) {
        const v = (spOff.get(al_wrap((100n + r))) ?? null);
        if ((v < 0n)) {
          return [31n, v];
        } else {
          return [v, 0n];
        }
      } else {
        return [31n, 0n];
      }
    } else {
      return [31n, 0n];
    }
  } else {
    return [31n, 0n];
  }
}

/**
 * Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
 * else `31` (none).
 */
/** @param {unknown} tgt @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @returns {bigint} */
function xavA64SaBlWrReg(tgt, imap, s, i) {
  const [wr, _sl] = xavA64SaBlWrInfo(tgt, imap, s, i, null);
  return wr;
}

/** Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`. */
// local
/** @param {readonly unknown[]} fctx @param {string} op @param {readonly unknown[]} ins @param {bigint} s @param {bigint} i @param {bigint} p0 @param {bigint} p1 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {readonly unknown[]} acc @returns {[readonly unknown[], readonly unknown[]]} */
function xavA64SaStepCall(fctx, op, ins, s, i, p0, p1, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spOff, acc) {
  const imap = al_at(fctx, 0n);
  const isBl = al_eq(op, sym("bl"));
  const tgt = (al_truthy(isBl) ? xavI1(ins) : null);
  const [_u, sv, rtPm] = (
  al_truthy(isBl)
    ? xavA64SaResolveTgt(tgt, al_at(fctx, 2n), al_at(fctx, 3n), al_at(fctx, 5n), al_at(fctx, 7n), imap, i)
    : (() => {
      const ar = xavA64SaIndCallArity(imap, al_wrap((i - 1n)), ((al_wrap((i - 16n)) > s) ? al_wrap((i - 16n)) : s));
      const cs = xavA64SaCstinFor(al_at(fctx, 5n), al_at(fctx, 7n), ar);
      return [null, [al_at(fctx, 3n), 0n, 0n, 0n, 0n, cs, -281474976710657n, (((cs & 512n) === 0n) ? 0n : 8589934591n)], 0n];
    })()
);
  const stP = (
    al_truthy(isBl)
      ? (al_equal(tgt, "rt_call_clo") || (al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply")))
      : null
  );
  const [np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xavA64SaCallEffect(
  sv,
  rtPm,
  p0,
  p1,
  fp0,
  fp1,
  fph,
  tc,
  stP,
  (
    al_truthy(stP)
      ? xavA64SaStagedProv(tgt, imap, s, i, ((sv === null) ? 0n : (al_at(sv, 5n) & 1023n)), spSa, spUnk, spOff)
      : 0n
  ),
  al_at(fctx, 6n)
);
  const np0 = (
    (al_truthy(isBl) &&
      (al_equal(tgt, "rt_b_at") || al_equal(tgt, "rt_b_vec_ref")) &&
      ((p0 & 1023n) === 0n) &&
      ((!((spm & 8796093022208n) === 0n)) || al_truthy(xavA64TcmNt5P(tcm, 0n))))
      ? 0n
      : np0a
  );
  const [wr, wsl] = (al_truthy(isBl) ? xavA64SaBlWrInfo(tgt, imap, s, i, spOff) : [31n, 0n]);
  const acc0 = ((nstin === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | nstin)));
  const acc1 = ((ptcr === 0n) ? acc0 : mapPut(acc0, 7n, (al_at(acc0, 7n) | ptcr)));
  const nt5 = (
    (vecp(sv) &&
      ((al_at(sv, 0n) & 2199023255552n) === 0n) &&
      al_truthy(xavA64SaInNt5P((al_at(sv, 1n) & 1023n), p0, p1, fp0, fp1, fph, tc, tcm)))
      ? 8796093022208n
      : 0n
  );
  const nt51 = (
    (vecp(sv) &&
      ((al_at(sv, 0n) & 4398046511104n) === 0n) &&
      al_truthy(xavA64SaInNt5P(((al_at(sv, 1n) >> 10n) & 1023n), p0, p1, fp0, fp1, fph, tc, tcm)))
      ? 17592186044416n
      : 0n
  );
  const spm1 = (xavA64SpmPack(((spm & 1073217536n) | 536870912n), 0n, wr, 0n, ((spm >> 38n) & 31n)) | (nt5 | nt51));
  const nhi = (((tcm >> 30n) & 536346624n) | ((((!(nt5 === 0n)) || ((np0 & 2047n) === 0n)) ? 1n : 0n) | (((!(nt51 === 0n)) || (((np0 >> 12n) & 2047n) === 0n)) ? 2n : 0n)));
  const tcm1 = ((((tcm & 1073741823n) & 1073217536n) | 268435456n) | al_wrap((nhi << 30n)));
  const so0 = ((spOff === null) ? null : xavA64SpoffDelMask(spOff, 524287n));
  const so1 = ((wsl < 0n) ? mapPut(((so0 === null) ? new Map() : so0), 200n, wsl) : so0);
  return [[np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1], acc1];
}

/**
 * Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
 * direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
 */
// local
/** @param {readonly unknown[]} fctx @param {string} op @param {readonly unknown[]} ins @param {bigint} s @param {bigint} i @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {bigint} spRel @param {bigint} x0k @param {readonly unknown[]} acc @returns {[readonly unknown[], readonly unknown[], boolean]} */
function xavA64SaStepBranch(fctx, op, ins, s, i, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc) {
  const imap = al_at(fctx, 0n);
  const stOut = [p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k];
  if (al_eq(op, sym("br"))) {
    if ((al_truthy(xavA64MatchJtblBrP(imap, i, xavI1(ins))) ||
      (xavA64CatchUnwindLen(imap, s, al_wrap((i + 1n))) > 0n))) {
      return [stOut, acc, true];
    } else {
      const ar = xavA64SaIndCallArity(imap, al_wrap((i - 1n)), ((al_wrap((i - 16n)) > s) ? al_wrap((i - 16n)) : s));
      const cs = xavA64SaCstinFor(al_at(fctx, 5n), al_at(fctx, 7n), ar);
      const [np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xavA64SaCallEffect(
  [al_at(fctx, 3n), 0n, 0n, 0n, 0n, cs, -281474976710657n, (((cs & 512n) === 0n) ? 0n : 8589934591n)],
  0n,
  p0,
  p1,
  fp0,
  fp1,
  fph,
  tc,
  null,
  0n,
  al_at(fctx, 6n)
);
      const acc0 = ((nstin === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | nstin)));
      const acc0b = ((ptcr === 0n) ? acc0 : mapPut(acc0, 7n, (al_at(acc0, 7n) | ptcr)));
      const nt5 = (al_bool(((al_at(fctx, 3n) & 2199023255552n) === 0n)) && al_bool(((np0 & 1023n) === 0n)));
      const nt51 = (
        al_bool(((al_at(fctx, 3n) & 4398046511104n) === 0n)) &&
        al_bool((((np0 >> 12n) & 1023n) === 0n))
      );
      const acc1 = xavA64SaAccRet(
        np0,
        np1,
        nfp0,
        nfp1,
        nfph,
        ntc,
        -281474976710657n,
        nt5,
        nt51,
        al_at(fctx, 4n),
        acc0b
      );
      return [stOut, acc1, true];
    }
  } else {
    const tgt = (() => {
      switch (op) {
        case sym("b"):
        {
          return xavI1(ins);
        }
        case sym("tbz"):
        case sym("tbnz"):
        {
          return xavI3(ins);
        }
        default:
        {
          return xavI2(ins);
        }
      }
    })();
    if ((stringp(tgt) && (!(al_at(fctx, 1n)).has(xavLblKey(tgt))) && (!al_truthy(xavA64TrapLblP(tgt))))) {
      const [_u, sv, rtPm] = xavA64SaResolveTgt(tgt, al_at(fctx, 2n), al_at(fctx, 3n), al_at(fctx, 5n), al_at(fctx, 7n), imap, i);
      const stP = (al_equal(tgt, "rt_call_clo") || (al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply")));
      const [np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xavA64SaCallEffect(
  sv,
  rtPm,
  p0,
  p1,
  fp0,
  fp1,
  fph,
  tc,
  stP,
  (
    al_truthy(stP)
      ? xavA64SaStagedProv(tgt, imap, s, i, ((sv === null) ? 0n : (al_at(sv, 5n) & 1023n)), spSa, spUnk, spOff)
      : 0n
  ),
  al_at(fctx, 6n)
);
      const acc0 = ((nstin === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | nstin)));
      const acc0b = ((ptcr === 0n) ? acc0 : mapPut(acc0, 7n, (al_at(acc0, 7n) | ptcr)));
      const tk = ((vecp(sv) && (al_len(sv) >= 7n)) ? al_at(sv, 6n) : -281474976710657n);
      const nt5 = (
        vecp(sv)
          ? (
            ((al_at(sv, 0n) & 2199023255552n) === 0n)
              ? xavA64SaInNt5P((al_at(sv, 1n) & 1023n), p0, p1, fp0, fp1, fph, tc, tcm)
              : null
          )
          : null
      );
      const nt51 = (
        vecp(sv)
          ? (
            ((al_at(sv, 0n) & 4398046511104n) === 0n)
              ? xavA64SaInNt5P(((al_at(sv, 1n) >> 10n) & 1023n), p0, p1, fp0, fp1, fph, tc, tcm)
              : null
          )
          : null
      );
      const acc1 = xavA64SaAccRet(np0, np1, nfp0, nfp1, nfph, ntc, tk, nt5, nt51, al_at(fctx, 4n), acc0b);
      return [stOut, acc1, al_eq(op, sym("b"))];
    } else {
      return [stOut, acc, (al_eq(op, sym("b")) ? (stringp(tgt) ? xavA64TrapLblP(tgt) : null) : null)];
    }
  }
}

/** Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`. */
// local
/** @param {string} op @param {readonly unknown[]} ins @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} spm @param {bigint} tcm @param {XaiStrIntMap} xlens @param {bigint} fnFl @returns {[bigint, unknown, bigint]} */
function xavA64SaStepAdr(op, ins, imap, s, i, spm, spOff, tcm, xlens, fnFl) {
  const d = xavI1(ins);
  const spm0 = (
    ((!((fnFl & 2n) === 0n)) || al_equal(d, 0n) || al_equal(d, 1n) || al_equal(d, 11n))
      ? xavA64SpmMetaStep(op, ins, imap, s, i, spm, d)
      : spm
  );
  const ntOk = (
    al_eq(op, sym("adr-lbl")) ||
    (al_bool((!((xavI3(ins) & 7n) === 5n))) && al_bool((!((xavI3(ins) & 7n) === 1n))))
  );
  const spm1 = (al_equal(d, 0n) ? (al_truthy(ntOk) ? (spm0 | 8796093022208n) : (spm0 & 26388279066623n)) : (al_equal(d, 1n) ? (al_truthy(ntOk) ? (spm0 | 17592186044416n) : (spm0 & 17592186044415n)) : spm0));
  const so0 = ((spOff === null) ? null : xavA64SpoffDel(spOff, d));
  const so1 = ((al_eq(op, sym("adr-lbl-add")) &&
    al_truthy(fixnump(d)) &&
    (d >= 0n) &&
    (d < 30n) &&
    al_equal(xavI3(ins), 2n) &&
    stringp(xavI2(ins)) &&
    al_truthy(xavAmirUserNsP(xavI2(ins), "xstr_"))) ? (() => {
    const bl = al_map_get_or(xlens, xavI2(ins), -1n);
    if (((bl > 0n) && (bl <= 16777215n))) {
      return mapPut(((so0 === null) ? new Map() : so0), al_wrap((300n + d)), al_wrap((-281474976720000n - bl)));
    } else {
      return so0;
    }
  })() : ((al_eq(op, sym("adr-lbl")) &&
    al_truthy(fixnump(d)) &&
    (d >= 0n) &&
    (d < 30n) &&
    stringp(xavI2(ins)) &&
    al_truthy(xavAmirUserNsP(xavI2(ins), "xba_dfk_"))) ? mapPut(((so0 === null) ? new Map() : so0), al_wrap((300n + d)), -281474976710667n) : so0));
  const tcm1 = (al_truthy(fixnump(d)) ? xavA64TcmSetNt5(tcm, d, ntOk) : tcm);
  return [spm1, so1, tcm1];
}

/** Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`. */
// local
/** @param {readonly unknown[]} ins @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i @param {bigint} d @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} spm @param {bigint} tcm @param {bigint} x0k @param {boolean} hasWr @returns {[bigint, bigint, bigint, unknown, bigint]} */
function xavA64SaStepAlu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, spOff, x0k, hasWr) {
  const s1 = xavI2(ins);
  const s2 = xavI3(ins);
  const db = xavBit(d);
  const k = (db ^ 2147483647n);
  const bm = (((al_truthy(fixnump(s1)) && (s1 >= 0n) && (s1 < 31n)) ? xavBit(s1) : 0n) | ((al_truthy(fixnump(s2)) && (s2 >= 0n) && (s2 < 31n)) ? xavBit(s2) : 0n));
  const v = (xavA64PGet(s1, p0, p1, p2, p3, p4, p5) | xavA64PGet(s2, p0, p1, p2, p3, p4, p5));
  const ns0 = ((spm & (k | 35182224605184n)) | 536870912n);
  const ns1 = (((!((spm & bm) === 0n)) || al_equal(s1, 31n) || al_equal(s2, 31n)) ? (ns0 | db) : ns0);
  const ns = (
    (al_truthy(hasWr) || (d === 0n) || (d === 1n) || (d === 11n))
      ? xavA64SpmMetaStep(op, ins, imap, s, i, ns1, d)
      : ns1
  );
  const nt0 = (((tcm & 1073741823n) & k) | (268435456n | (tcm & 576460751229681664n)));
  const tcm1 = xavA64SaCselTcm(
    op,
    d,
    s1,
    s2,
    p0,
    p1,
    p2,
    p3,
    p4,
    p5,
    ((!(((tcm & 1073741823n) & bm) === 0n)) ? (nt0 | db) : nt0)
  );
  return [v, ns, tcm1, ((spOff === null) ? null : xavA64SpoffDel(spOff, d)), ((d === 0n) ? -281474976710657n : x0k)];
}

/** Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks). */
// local
/** @param {string} op @param {bigint} d @param {readonly unknown[]} imap @param {bigint} i @param {bigint} x0k @returns {bigint} */
function xavA64SaAlu1X0k(op, d, sr, imap, i, spOff, x0k) {
  if ((!(d === 0n))) {
    return x0k;
  } else if ((al_eq(op, sym("mov-rr")) && al_equal(sr, 1n) && (!(spOff === null)) && spOff.has(390n))) {
    return (spOff.get(390n) ?? null);
  } else if ((al_eq(op, sym("mov-rr")) && al_truthy(fixnump(sr)) && (sr >= 0n) && (sr < 30n))) {
    return xavA64SaFindK48(imap, al_wrap((i - 1n)), ((al_wrap((i - 12n)) > 0n) ? al_wrap((i - 12n)) : 0n), sr);
  } else {
    return -281474976710657n;
  }
}

/** Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`. */
// local
/** @param {bigint} x0k @returns {bigint} */
function xavA64SaRetErrk(x0k, spOff) {
  if (al_truthy(xavA64K48P(x0k))) {
    return x0k;
  } else if (((!(spOff === null)) &&
    spOff.has(391n) &&
    spOff.has(392n) &&
    (al_map_get_or(spOff, 393n, 1n) === 0n) &&
    (!(((spOff.get(392n) ?? null) & 2n) === 0n)))) {
    return (spOff.get(391n) ?? null);
  } else {
    return x0k;
  }
}

/**
 * Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
 * accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
 */
// local
/** @param {readonly unknown[]} fctx @param {bigint} s @param {bigint} i @param {bigint} e @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} spm @param {bigint} tcm @param {bigint} spUnk @param {bigint} spRel @param {bigint} x0k @param {readonly unknown[]} acc @returns {[readonly unknown[], readonly unknown[], boolean]} */
function xavA64SaBlkStep(fctx, s, i, e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc) {
  if ((i >= e)) {
    return [[p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k], acc, null];
  } else {
    const imap = al_at(fctx, 0n);
    const ins = al_at(imap, i);
    const op = head(ins);
    const fnFl = al_at(fctx, 9n);
    const isRo = al_bool((!((fnFl & 1n) === 0n)));
    const hasWr = al_bool((!((fnFl & 2n) === 0n)));
    switch (op) {
      case sym("lbl"):
      case sym("cmp-i"):
      case sym("cmp-r"):
      case sym("tst-bm"):
      case sym("cmp-sp"):
      case sym("ccmp-i"):
      case sym("nop"):
      case sym("align32"):
      case sym("fcmp-d"):
      case sym("fcmp-s"):
      case sym("cmn-i"):
      case sym("cmn-r"):
      case sym("tst-r"):
      case sym("cmp-r-lsl"):
      {
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc);
      }
      case sym("mov-rr"):
      case sym("add-i"):
      case sym("sub-i"):
      case sym("and-bm"):
      case sym("ubfm"):
      case sym("sbfm"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      case sym("orr-bm"):
      case sym("eor-bm"):
      case sym("neg-r"):
      case sym("mvn-r"):
      {
        const d = xavI1(ins);
        const sr = xavI2(ins);
        const [sr1, so1a] = xavA64SaStepSpAlu(op, ins, d, sr, spRel, spOff, fnFl);
        const so1b = (
          (al_eq(op, sym("mov-rr")) && al_equal(d, 1n))
            ? xavA64SaAlu1Spoff(op, imap, i, d, sr, so1a)
            : so1a
        );
        const so1 = (al_truthy(isRo) ? xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1b) : so1b);
        if ((al_truthy(fixnump(d)) && (d >= 0n) && (d < 30n))) {
          const db = xavBit(d);
          const k = (db ^ 2147483647n);
          const sb = ((al_truthy(fixnump(sr)) && (sr >= 0n) && (sr < 31n)) ? xavBit(sr) : 0n);
          const v = (
            (al_eq(op, sym("and-bm")) &&
              (xavI4(ins) <= 7n) &&
              (al_wrap((xavI4(ins) + (al_wrap((64n - xavI3(ins))) & 63n))) < 12n))
              ? 0n
              : xavA64PGet(sr, p0, p1, p2, p3, p4, p5)
          );
          const isBm = (al_eq(op, sym("and-bm")) || (al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))));
          const ns0 = ((spm & (k | 35182224605184n)) | 536870912n);
          const ns1 = (((!((spm & sb) === 0n)) || (al_equal(sr, 31n) && (!al_truthy(isBm)))) ? (ns0 | db) : ns0);
          const ns = (
            (al_truthy(hasWr) || (d === 0n) || (d === 1n) || (d === 11n))
              ? xavA64SpmMetaStep(op, ins, imap, s, i, ns1, d)
              : ns1
          );
          const nt = (
            ((v === 0n) &&
              (((tcm & 1073741823n) & (db | sb)) === 0n) &&
              ((d >= 29n) || (!(((tcm >> 30n) & db) === 0n))))
              ? tcm
              : xavA64SaAlu1Tcm(op, ins, d, sr, v, isBm, tcm)
          );
          const xk1 = xavA64SaAlu1X0k(op, d, sr, imap, i, spOff, x0k);
          if ((v === xavA64PGet(d, p0, p1, p2, p3, p4, p5))) {
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, nt, tc, spSa, spUnk, sr1, so1, xk1, acc);
          } else {
            const [q0, q1, q2, q3, q4, q5] = xavA64PSet(d, v, p0, p1, p2, p3, p4, p5);
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, nt, tc, spSa, spUnk, sr1, so1, xk1, acc);
          }
        } else {
          return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, sr1, so1, x0k, acc);
        }
      }
      case sym("ldur-x"):
      case sym("ldr-x"):
      case sym("ldr-w"):
      case sym("ldur-w"):
      case sym("ldr-b"):
      case sym("ldur-b"):
      case sym("ldr-h"):
      case sym("ldur-h"):
      case sym("ldrsw-x"):
      case sym("ldursw-x"):
      {
        const d = xavI1(ins);
        if ((al_truthy(fixnump(d)) && (d >= 0n) && (d < 30n))) {
          const k = (xavBit(d) ^ 2147483647n);
          const w = ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) ? 8n : xavA64LoadWidth(op));
          const off = ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) ? xavI3(ins) : xavA64LoadOff(ins));
          const ns0 = ((spm & (k | 35182224605184n)) | 536870912n);
          const spm1a = (
            (al_truthy(hasWr) || (d === 0n) || (d === 1n) || (d === 11n))
              ? xavA64SpmMetaStep(op, ins, imap, s, i, ns0, d)
              : ns0
          );
          const tcm1a = (((tcm & 1073741823n) & k) | (268435456n | (tcm & 576460751229681664n)));
          const xk1 = ((d === 0n) ? -281474976710657n : x0k);
          const [so1a, spm1, tcm1] = xavA64SaLdSpoff(op, ins, d, off, spOff, spm1a, tcm1a, hasWr);
          const so1 = (al_truthy(isRo) ? xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1a) : so1a);
          const [v, tr] = xavA64SaLoadw(xavI2(ins), off, w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, al_at(fctx, 6n));
          const acc1 = ((tr === 0n) ? acc : mapPut(acc, 7n, (al_at(acc, 7n) | tr)));
          if ((v === xavA64PGet(d, p0, p1, p2, p3, p4, p5))) {
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc1);
          } else {
            const [q0, q1, q2, q3, q4, q5] = xavA64PSet(d, v, p0, p1, p2, p3, p4, p5);
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc1);
          }
        } else {
          return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc);
        }
      }
      case sym("stur-x"):
      case sym("str-x"):
      case sym("stp-off"):
      case sym("str-d"):
      case sym("stur-d"):
      case sym("stp-d-off"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("str-b"):
      case sym("stur-b"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("str-q"):
      case sym("stur-q"):
      case sym("stp-q-off"):
      case sym("str-rx"):
      case sym("str-rb"):
      case sym("str-rw"):
      case sym("str-rd"):
      case sym("str-rh"):
      {
        const [sp1, su1, tc1, st1] = xavA64SaStepStore(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff);
        const stM = ((st1 & 1023n) | (((st1 & 2048n) === 0n) ? 0n : 512n));
        const acc0 = ((stM === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | stM)));
        const acc1 = (((st1 & 2048n) === 0n) ? acc0 : mapPut(acc0, 7n, (al_at(acc0, 7n) | 4294967296n)));
        const so1 = xavA64SaSpoffStore(op, ins, spRel, spOff, spm, tcm, p0, p1, p2, p3, p4, p5);
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc1, sp1, su1, spRel, so1, x0k, acc1);
      }
      case sym("bcond"):
      case sym("b"):
      case sym("cbz"):
      case sym("cbnz"):
      case sym("tbz"):
      case sym("tbnz"):
      case sym("br"):
      {
        return xavA64SaStepBranch(fctx, op, ins, s, i, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc);
      }
      case sym("movz"):
      case sym("movn"):
      case sym("cset"):
      {
        const d = xavI1(ins);
        if ((al_truthy(fixnump(d)) && (d >= 0n) && (d < 30n))) {
          const k = (xavBit(d) ^ 2147483647n);
          const so0 = ((spOff === null) ? null : xavA64SpoffDel(spOff, d));
          const so1a = (
            ((d === 1n) && al_eq(op, sym("movz")) && (xavI3(ins) <= 2n) && (xavI2(ins) >= 256n))
              ? mapPut(((so0 === null) ? new Map() : so0), 390n, al_wrap((xavI2(ins) << (al_wrap((xavI3(ins) * 16n)) & 63n))))
              : so0
          );
          const so1 = (al_truthy(isRo) ? xavA64SaStepRoUbnd(op, ins, imap, i, spOff, so1a) : so1a);
          const ns0 = ((spm & (k | 35182224605184n)) | 536870912n);
          const spm1 = (
            (al_truthy(hasWr) || (d === 0n) || (d === 1n) || (d === 11n))
              ? xavA64SpmMetaStep(op, ins, imap, s, i, ns0, d)
              : ns0
          );
          const tcm1 = (
            ((((tcm & 1073741823n) & xavBit(d)) === 0n) &&
              ((d >= 29n) || (!(((tcm >> 30n) & xavBit(d)) === 0n))))
              ? tcm
              : xavA64TcmSetNt5((((tcm & 1073741823n) & k) | (268435456n | (tcm & 576460751229681664n))), d, true)
          );
          const xk1 = ((d === 0n) ? xavA64SaStepX0k(op, ins, x0k) : x0k);
          if ((xavA64PGet(d, p0, p1, p2, p3, p4, p5) === 0n)) {
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc);
          } else {
            const [q0, q1, q2, q3, q4, q5] = xavA64PSet(d, 0n, p0, p1, p2, p3, p4, p5);
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc);
          }
        } else {
          return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc);
        }
      }
      case sym("bl"):
      case sym("blr"):
      {
        if ((al_eq(op, sym("bl")) && stringp(xavI1(ins)) && al_truthy(xavA64TrapLblP(xavI1(ins))))) {
          return [[p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k], acc, true];
        } else {
          const [cv, acc1] = xavA64SaStepCall(fctx, op, ins, s, i, p0, p1, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spOff, acc);
          return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, al_at(cv, 0n), al_at(cv, 1n), 0n, (p3 & 1152640029630136320n), p4, p5, al_at(cv, 2n), al_at(cv, 3n), al_at(cv, 4n), al_at(cv, 5n), al_at(cv, 6n), al_at(cv, 7n), spSa, spUnk, spRel, al_at(cv, 8n), -281474976710657n, acc1);
        }
      }
      case sym("ldp-off"):
      case sym("ldp-post"):
      {
        const r1 = xavI1(ins);
        const r2 = xavI2(ins);
        const b = xavI3(ins);
        const off = (al_eq(op, sym("ldp-off")) ? al_wrap((8n * xavI4(ins))) : 0n);
        const k = ((xavA64RegBit(r1, null) | xavA64RegBit(r2, null)) ^ 2147483647n);
        const sr1 = (
          (al_eq(op, sym("ldp-post")) && al_equal(b, 31n) && (spRel <= 0n))
            ? al_wrap((spRel + al_wrap((8n * xavI4(ins)))))
            : spRel
        );
        const so1 = xavA64SaLdpSpoff(
          op,
          ins,
          ((spOff === null) ? null : xavA64SpoffDel(xavA64SpoffDel(spOff, r1), r2)),
          spOff
        );
        const tcm1 = xavA64SaLdpTcm(
          op,
          r1,
          r2,
          b,
          off,
          spOff,
          (((tcm & 1073741823n) & k) | (268435456n | (tcm & 576460751229681664n)))
        );
        const ns0 = ((spm & (k | 35182224605184n)) | 536870912n);
        const spm1 = (
          (al_truthy(hasWr) ||
            al_equal(r1, 0n) ||
            al_equal(r2, 0n) ||
            al_equal(r1, 1n) ||
            al_equal(r2, 1n) ||
            al_equal(r1, 11n) ||
            al_equal(r2, 11n))
            ? xavA64SpmMetaStep(op, ins, imap, s, i, xavA64SpmMetaStep(op, ins, imap, s, i, ns0, r1), r2)
            : ns0
        );
        const xk1 = ((al_equal(r1, 0n) || al_equal(r2, 0n)) ? -281474976710657n : x0k);
        const [v1, tr1] = xavA64SaLoadw(b, off, 8n, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, al_at(fctx, 6n));
        const [v2, tr2] = xavA64SaLoadw(b, al_wrap((off + 8n)), 8n, p0, p1, p2, p3, p4, p5, spm, tcm, tc, spSa, spUnk, spRel, spOff, al_at(fctx, 6n));
        const acc1 = (((tr1 | tr2) === 0n) ? acc : mapPut(acc, 7n, (al_at(acc, 7n) | (tr1 | tr2))));
        const [a0, a1, a2, a3, a4, a5] = xavA64PSet(r1, v1, p0, p1, p2, p3, p4, p5);
        const [q0, q1, q2, q3, q4, q5] = xavA64PSet(r2, v2, a0, a1, a2, a3, a4, a5);
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, sr1, so1, xk1, acc1);
      }
      case sym("add-r"):
      case sym("sub-r"):
      case sym("adds-r"):
      case sym("subs-r"):
      case sym("orr-r"):
      case sym("eor-r"):
      case sym("and-r"):
      case sym("bic-r"):
      case sym("mul"):
      case sym("sdiv"):
      case sym("udiv"):
      case sym("lsl-r"):
      case sym("lsr-r"):
      case sym("asr-r"):
      case sym("add-r-lsl"):
      case sym("add-r-lsr"):
      case sym("add-r-asr"):
      case sym("sub-r-lsl"):
      case sym("orr-r-lsl"):
      case sym("add-ext"):
      case sym("sub-ext"):
      case sym("csel"):
      {
        const d = xavI1(ins);
        if ((al_truthy(fixnump(d)) && (d >= 0n) && (d < 30n))) {
          const [v, ns, tcm1, so1, xk1] = xavA64SaStepAlu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, spOff, x0k, hasWr);
          if ((v === xavA64PGet(d, p0, p1, p2, p3, p4, p5))) {
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc);
          } else {
            const [q0, q1, q2, q3, q4, q5] = xavA64PSet(d, v, p0, p1, p2, p3, p4, p5);
            return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, tcm1, tc, spSa, spUnk, spRel, so1, xk1, acc);
          }
        } else {
          return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k, acc);
        }
      }
      case sym("ret"):
      {
        return [[p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k], xavA64SaAccRet(
          p0,
          p1,
          fp0,
          fp1,
          fph,
          tc,
          xavA64SaRetErrk(x0k, spOff),
          ((!((spm & 8796093022208n) === 0n)) ? true : xavA64TcmNt5P(tcm, 0n)),
          ((!((spm & 17592186044416n) === 0n)) ? true : xavA64TcmNt5P(tcm, 1n)),
          al_at(fctx, 4n),
          acc
        ), true];
      }
      case sym("brk"):
      {
        return [[p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, x0k], acc, true];
      }
      case sym("adr-lbl"):
      case sym("adr-lbl-add"):
      {
        const d = xavI1(ins);
        const [spm1, so1, tcm1] = xavA64SaStepAdr(op, ins, imap, s, i, spm, spOff, tcm, al_at(fctx, 8n), fnFl);
        const [q0, q1, q2, q3, q4, q5] = xavA64PSet(d, 1024n, p0, p1, p2, p3, p4, p5);
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, spSa, spUnk, spRel, so1, (al_equal(d, 0n) ? -281474976710657n : x0k), acc);
      }
      case sym("movk"):
      {
        const d = xavI1(ins);
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, (
          (al_truthy(fixnump(d)) && (al_truthy(hasWr) || (d === 0n) || (d === 1n) || (d === 11n)))
            ? xavA64SpmMetaStep(op, ins, imap, s, i, spm, d)
            : spm
        ), ((al_truthy(fixnump(d)) && al_equal(xavI3(ins), 0n)) ? xavA64TcmSetNt5(tcm, d, null) : tcm), tc, spSa, spUnk, spRel, xavA64SaMovkSpoff(ins, d, spOff), xavA64SaStepX0k(op, ins, x0k), acc);
      }
      default:
      {
        const [nv, st1, tr1] = xavA64SaStepGeneric(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, spSa, spUnk, spRel, spOff, al_at(fctx, 6n), (
  (al_eq(op, sym("ldr-rb")) ||
    al_eq(op, sym("ldr-rx")) ||
    al_eq(op, sym("ldr-rw")) ||
    al_eq(op, sym("ldr-rh")))
    ? xavA64RoSaLoadOkP(ins, spOff)
    : null
));
        const stM = ((st1 & 1023n) | (((st1 & 2048n) === 0n) ? 0n : 512n));
        const trM = (((st1 & 2048n) === 0n) ? tr1 : (tr1 | 4294967296n));
        const acc0 = ((stM === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | stM)));
        const acc1 = ((trM === 0n) ? acc0 : mapPut(acc0, 7n, (al_at(acc0, 7n) | trM)));
        const so1 = (al_truthy(isRo) ? xavA64SaStepRoUbnd(op, ins, imap, i, spOff, al_at(nv, 15n)) : al_at(nv, 15n));
        const xk1 = (((xavA64GprWriteMask(ins) & 1n) === 0n) ? x0k : -281474976710657n);
        return xavA64SaBlkStep(fctx, s, al_wrap((i + 1n)), e, al_at(nv, 0n), al_at(nv, 1n), al_at(nv, 2n), al_at(nv, 3n), al_at(nv, 4n), al_at(nv, 5n), al_at(nv, 6n), al_at(nv, 7n), al_at(nv, 8n), al_at(nv, 9n), al_at(nv, 10n), al_at(nv, 11n), al_at(nv, 12n), al_at(nv, 13n), al_at(nv, 14n), so1, xk1, acc1);
      }
    }
  }
}

/** Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`. */
// local
/** @param {readonly unknown[]} succs @param {readonly unknown[]} sv @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} inq @returns {[ReadonlyMap<unknown, unknown>, readonly unknown[]]} */
function xavA64SaPushQ(succs, sv, inM, inq) {
  if ((succs === null)) {
    return [inM, inq];
  } else {
    const sb = head(succs);
    if ((!inM.has(sb))) {
      return xavA64SaPushQ(tail(succs), sv, mapPut(inM, sb, sv), xavA64SaInsBlk(sb, inq));
    } else {
      const ov = (inM.get(sb) ?? null);
      if (al_eq(ov, sv)) {
        return xavA64SaPushQ(tail(succs), sv, inM, inq);
      } else {
        const n0 = (al_at(ov, 0n) | al_at(sv, 0n));
        const n1 = (al_at(ov, 1n) | al_at(sv, 1n));
        const n2 = (al_at(ov, 2n) | al_at(sv, 2n));
        const n3 = (al_at(ov, 3n) | al_at(sv, 3n));
        const n4 = (al_at(ov, 4n) | al_at(sv, 4n));
        const n5 = (al_at(ov, 5n) | al_at(sv, 5n));
        const nf0 = (al_at(ov, 6n) | al_at(sv, 6n));
        const nf1 = (al_at(ov, 7n) | al_at(sv, 7n));
        const nfh = (al_at(ov, 8n) | al_at(sv, 8n));
        const nsp0 = ((al_at(ov, 9n) & 2147483647n) | (al_at(sv, 9n) & 2147483647n));
        const z0A = al_bool((!((al_at(ov, 9n) & 2147483648n) === 0n)));
        const z0B = al_bool((!((al_at(sv, 9n) & 2147483648n) === 0n)));
        const nz0 = ((al_truthy(z0A) && al_truthy(z0B)) ? 1n : 0n);
        const wr1 = ((al_at(ov, 9n) >> 32n) & 31n);
        const wr2 = ((al_at(sv, 9n) >> 32n) & 31n);
        const nwr = ((wr1 === wr2) ? wr1 : (al_truthy(z0A) ? wr2 : (al_truthy(z0B) ? wr1 : 31n)));
        const nz11 = (
          ((!((al_at(ov, 9n) & 137438953472n) === 0n)) && (!((al_at(sv, 9n) & 137438953472n) === 0n)))
            ? 1n
            : 0n
        );
        const okw1 = ((al_at(ov, 9n) >> 38n) & 31n);
        const okw2 = ((al_at(sv, 9n) >> 38n) & 31n);
        const nsp = (xavA64SpmPack(nsp0, nz0, nwr, nz11, ((okw1 === okw2) ? okw1 : 31n)) | ((al_at(ov, 9n) & al_at(sv, 9n)) & 26388279066624n));
        const ntc0 = xavA64TcmJoin(ov, sv);
        const ntc = xavA64SaTcJoin(al_at(ov, 11n), al_at(sv, 11n));
        const nsps = xavA64SaStkJoin(al_at(ov, 12n), al_at(sv, 12n));
        const nsu = (al_at(ov, 13n) | al_at(sv, 13n));
        const nsr = ((al_at(ov, 14n) === al_at(sv, 14n)) ? al_at(ov, 14n) : 1n);
        const nso = (
          ((al_at(ov, 15n) === null) &&
            (al_at(sv, 15n) === null) &&
            (al_at(ov, 16n) === -281474976710657n) &&
            (al_at(sv, 16n) === -281474976710657n))
            ? null
            : xavA64SaMergeX1d(
              xavA64SpoffJoin(al_at(ov, 15n), al_at(sv, 15n)),
              al_at(ov, 15n),
              al_at(sv, 15n),
              ov,
              sv
            )
        );
        const nxk = ((al_at(ov, 16n) === al_at(sv, 16n)) ? al_at(ov, 16n) : -281474976710657n);
        if (((n0 === al_at(ov, 0n)) &&
          (n1 === al_at(ov, 1n)) &&
          (n2 === al_at(ov, 2n)) &&
          (n3 === al_at(ov, 3n)) &&
          (n4 === al_at(ov, 4n)) &&
          (n5 === al_at(ov, 5n)) &&
          (nf0 === al_at(ov, 6n)) &&
          (nf1 === al_at(ov, 7n)) &&
          (nfh === al_at(ov, 8n)) &&
          (nsp === al_at(ov, 9n)) &&
          (ntc0 === al_at(ov, 10n)) &&
          (nsu === al_at(ov, 13n)) &&
          (nsr === al_at(ov, 14n)) &&
          (nxk === al_at(ov, 16n)) &&
          al_truthy(xavA64SaTcEqP(ntc, al_at(ov, 11n))) &&
          al_truthy(xavA64SaStkEqP(nsps, al_at(ov, 12n))) &&
          al_truthy(xavA64SaStkEqP(nso, al_at(ov, 15n))))) {
          return xavA64SaPushQ(tail(succs), sv, inM, inq);
        } else {
          return xavA64SaPushQ(tail(succs), sv, mapPut(inM, sb, [n0, n1, n2, n3, n4, n5, nf0, nf1, nfh, nsp, ntc0, ntc, nsps, nsu, nsr, nso, nxk]), xavA64SaInsBlk(sb, inq));
        }
      }
    }
  }
}

/** Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`). */
// local
/** @param {readonly unknown[]} sv @param {bigint} r @param {bigint} off @param {boolean} recOk @returns {readonly unknown[]} */
function xavA64SaStClearReg(sv, r, off, recOk) {
  const [q0, q1, q2, q3, q4, q5] = xavA64PSet(
  r,
  0n,
  al_at(sv, 0n),
  al_at(sv, 1n),
  al_at(sv, 2n),
  al_at(sv, 3n),
  al_at(sv, 4n),
  al_at(sv, 5n)
);
  const s9 = al_at(sv, 9n);
  const s9b = (
    al_truthy(recOk)
      ? (xavA64SpmPack(s9, (((s9 & 2147483648n) === 0n) ? 0n : 1n), ((s9 >> 32n) & 31n), (((s9 & 137438953472n) === 0n) ? 0n : 1n), r) | (s9 & 8796093022208n))
      : s9
  );
  return [
    q0,
    q1,
    q2,
    q3,
    q4,
    q5,
    al_at(sv, 6n),
    al_at(sv, 7n),
    al_at(sv, 8n),
    s9b,
    al_at(sv, 10n),
    al_at(sv, 11n),
    ((off < 0n) ? xavA64SaStkPut(al_at(sv, 12n), off, 0n) : al_at(sv, 12n)),
    al_at(sv, 13n),
    al_at(sv, 14n),
    al_at(sv, 15n),
    al_at(sv, 16n)
  ];
}

/**
 * On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
 * a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} e @param {readonly unknown[]} stOut @returns {readonly unknown[]} */
function xavA64SaFtRefine(imap, s, e, stOut) {
  const ins = al_at(imap, al_wrap((e - 1n)));
  const wr = ((al_at(stOut, 9n) >> 32n) & 31n);
  const so = al_at(stOut, 15n);
  const wsl = (((!(so === null)) && so.has(200n)) ? (so.get(200n) ?? null) : 0n);
  if ((al_eq(head(ins), sym("cbz")) && al_equal(xavI1(ins), 0n) && (wr < 29n))) {
    return xavA64SaStClearReg(stOut, wr, 0n, true);
  } else if ((al_eq(head(ins), sym("cbz")) && al_equal(xavI1(ins), 0n) && (wsl < 0n))) {
    return xavA64SaStClearReg(stOut, 31n, wsl, null);
  } else {
    return stOut;
  }
}

/**
 * Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
 * 0..9) on summary state vector `sv`.
 */
// local
/** @param {bigint} rm @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 @returns {[bigint, bigint, bigint, bigint, bigint, bigint]} */
function xavA64PClrGenMask(rm, p0, p1, p2, p3, p4, p5) {
  if ((rm === 0n)) {
    return [p0, p1, p2, p3, p4, p5];
  } else {
    const r = xavA64FirstBit(rm, 0n);
    const v = (xavA64PGet(r, p0, p1, p2, p3, p4, p5) & 1023n);
    const [q0, q1, q2, q3, q4, q5] = xavA64PSet(r, v, p0, p1, p2, p3, p4, p5);
    return xavA64PClrGenMask((rm & al_wrap((rm - 1n))), q0, q1, q2, q3, q4, q5);
  }
}

/** Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`. */
// local
/** @param {readonly unknown[]} sv @param {bigint} rm @param {bigint} soff @returns {readonly unknown[]} */
function xavA64SaStClearMask(sv, rm, soff) {
  const m = (rm & 1073741823n);
  const sp0 = al_at(sv, 12n);
  const sp1 = (
    ((soff < 0n) && (!(sp0 === null)) && sp0.has(soff))
      ? mapPut(sp0, soff, ((sp0.get(soff) ?? null) & 1023n))
      : sp0
  );
  if (((m === 0n) && al_eq(sp1, sp0))) {
    return sv;
  } else {
    const [q0, q1, q2, q3, q4, q5] = xavA64PClrGenMask(m, al_at(sv, 0n), al_at(sv, 1n), al_at(sv, 2n), al_at(sv, 3n), al_at(sv, 4n), al_at(sv, 5n));
    return [
      q0,
      q1,
      q2,
      q3,
      q4,
      q5,
      al_at(sv, 6n),
      al_at(sv, 7n),
      al_at(sv, 8n),
      al_at(sv, 9n),
      al_at(sv, 10n),
      al_at(sv, 11n),
      sp1,
      al_at(sv, 13n),
      al_at(sv, 14n),
      al_at(sv, 15n),
      al_at(sv, 16n)
    ];
  }
}

/**
 * Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
 * `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i0 @param {ReadonlyMap<unknown, unknown>} sums @returns {bigint} */
function xavA64SaDiscClearSum(imap, s, i0, sums) {
  if ((i0 < al_wrap((s + 2n)))) {
    return 0n;
  } else {
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    if ((!(al_eq(head(ins1), sym("cmp-r"))))) {
      return 0n;
    } else {
      const a = xavI1(ins1);
      const b = xavI2(ins1);
      const rc = (al_equal(a, 0n) ? b : (al_equal(b, 0n) ? a : -1n));
      const kTest = ((rc >= 0n) ? xavA64SaImmBefore(imap, s, al_wrap((i0 - 1n)), rc) : -281474976710657n);
      if ((!al_truthy(xavA64K48P(kTest)))) {
        return 0n;
      } else {
        const lim = ((al_wrap((i0 - 18n)) > s) ? al_wrap((i0 - 18n)) : s);
        const bi = xavA64SaDiscFindBl(imap, al_wrap((i0 - 2n)), lim);
        if ((bi < 0n)) {
          return 0n;
        } else {
          const tgt = xavI1(al_at(imap, bi));
          const sv = (stringp(tgt) ? al_map_get_or(sums, tgt, null) : null);
          if ((vecp(sv) &&
            (al_len(sv) >= 7n) &&
            al_truthy(xavA64K48P(al_at(sv, 6n))) &&
            (!(al_at(sv, 6n) === kTest)))) {
            const [rm, _so] = xavA64SaDiscFwd(imap, al_wrap((bi + 1n)), al_wrap((i0 - 1n)), 2n, 0n, 0n);
            return rm;
          } else {
            return 0n;
          }
        }
      }
    }
  }
}

/**
 * Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
 * `(tr & 7) == tk != 1 && != 5` on this edge.
 */
// local
/** @param {readonly unknown[]} sv @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i0 @param {boolean} eqEdge @returns {readonly unknown[]} */
function xavA64SaMarkNt5(sv, imap, s, i0, eqEdge) {
  if ((!al_truthy(eqEdge))) {
    return sv;
  } else {
    const [tr, tk] = xavA64TagTestInfo(imap, s, i0);
    if (((tr >= 0n) && (tr < 29n) && (tk >= 0n) && (!((tk & 7n) === 5n)) && (!((tk & 7n) === 1n)))) {
      const nt = xavA64TcmSetNt5(al_at(sv, 10n), tr, true);
      if ((nt === al_at(sv, 10n))) {
        return sv;
      } else {
        return mapPut(sv, 10n, nt);
      }
    } else {
      return sv;
    }
  }
}

/**
 * Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
 * or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} i0 @param {boolean} eqEdge @returns {boolean} */
function xavA64SaEdgeNt5P(imap, s, i0, eqEdge) {
  return (
    al_truthy(eqEdge)
      ? (
        (i0 >= al_wrap((s + 1n)))
          ? (() => {
            const p1 = al_at(imap, al_wrap((i0 - 1n)));
            return al_or(
              (
                al_eq(head(p1), sym("cmp-i"))
                  ? (
                    al_equal(xavI1(p1), 0n)
                      ? (
                        al_truthy(fixnump(xavI2(p1)))
                          ? (al_bool((!((xavI2(p1) & 7n) === 5n))) && al_bool((!((xavI2(p1) & 7n) === 1n))))
                          : null
                      )
                      : null
                  )
                  : null
              ),
              () => (() => {
                const [tr, tk] = xavA64TagTestInfo(imap, s, i0);
                return (
                  al_bool((tr === 0n)) &&
                  (al_bool((tk >= 0n)) && (al_bool((!((tk & 7n) === 5n))) && al_bool((!((tk & 7n) === 1n)))))
                );
              })()
            );
          })()
          : null
      )
      : null
  );
}

/** Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads). */
// local
/** @param {bigint} rm @returns {readonly unknown[]} */
function xavA64SaTopSum(rm) {
  return [
    (rm | (al_wrap((4294902015n << 8n)) | (1099511627776n | 6597069766656n))),
    1099511627775n,
    1099511627775n,
    1099511627775n,
    1099511627775n,
    (1048575n | (al_wrap((1023n << 20n)) | al_wrap((65535n << 30n)))),
    -281474976710657n,
    8589934591n
  ];
}

/**
 * Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
 * and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
 */
// local
/** @param {readonly unknown[]} inq @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} cfg @param {readonly unknown[]} fctx @param {readonly unknown[]} acc @param {bigint} fuel @returns {readonly unknown[]} */
function xavA64SaSolve(inq, inM, cfg, fctx, acc, fuel) {
  if ((inq === null)) {
    return acc;
  } else if ((fuel <= 0n)) {
    return xavA64SaTopSum(al_at(fctx, 4n));
  } else {
    const b = head(inq);
    const inq1 = tail(inq);
    const imap = nth(0n, cfg);
    const bmap = nth(1n, cfg);
    const br = al_at(bmap, b);
    const sv = (inM.get(b) ?? null);
    const [stOut, acc1, dead] = xavA64SaBlkStep(fctx, head(br), head(br), tail(br), al_at(sv, 0n), al_at(sv, 1n), al_at(sv, 2n), al_at(sv, 3n), al_at(sv, 4n), al_at(sv, 5n), al_at(sv, 6n), al_at(sv, 7n), al_at(sv, 8n), al_at(sv, 9n), al_at(sv, 10n), al_at(sv, 11n), al_at(sv, 12n), al_at(sv, 13n), al_at(sv, 14n), al_at(sv, 15n), al_at(sv, 16n), acc);
    if (al_truthy(dead)) {
      return xavA64SaSolve(inq1, inM, cfg, fctx, acc1, al_wrap((fuel - 1n)));
    } else {
      const lastIns = al_at(imap, al_wrap((tail(br) - 1n)));
      const lop = head(lastIns);
      const isBc = al_eq(lop, sym("bcond"));
      const ft = al_wrap((b + 1n));
      if ((!(al_truthy(isBc) || al_eq(lop, sym("cbz")) || al_eq(lop, sym("cbnz"))))) {
        const [m1, inq2] = xavA64SaPushQ(xavA64X9Succs(imap, bmap, b, nth(2n, cfg), nth(3n, cfg), nth(4n, cfg), nth(5n, cfg)), stOut, inM, inq1);
        return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1n)));
      } else {
        const z0Dead = (
          al_eq(lop, sym("cbnz")) &&
          (al_equal(xavI1(lastIns), 0n) && al_bool((!((al_at(stOut, 9n) & 2147483648n) === 0n))))
        );
        const succs = (
          (al_truthy(z0Dead) && (ft < nth(2n, cfg)))
            ? [ft]
            : xavA64X9Succs(imap, bmap, b, nth(2n, cfg), nth(3n, cfg), nth(4n, cfg), nth(5n, cfg))
        );
        const bcc = (al_truthy(isBc) ? xavI1(lastIns) : "");
        const isEqNe = (al_truthy(isBc) ? (al_equal(bcc, "eq") || al_equal(bcc, "ne")) : null);
        const hasGen = al_bool((!(((al_at(stOut, 0n) | (al_at(stOut, 1n) | (al_at(stOut, 2n) | (al_at(stOut, 3n) | (al_at(stOut, 4n) | al_at(stOut, 5n)))))) & 1126174883218432n) === 0n)));
        const dm0a = (
          (al_truthy(isEqNe) && (!((al_at(stOut, 0n) & 4194304n) === 0n)))
            ? xavA64SaDiscClearSum(imap, head(br), al_wrap((tail(br) - 1n)), al_at(fctx, 2n))
            : 0n
        );
        const soOut = al_at(stOut, 15n);
        const dm0 = (
          (al_truthy(isEqNe) &&
            al_truthy(hasGen) &&
            (!(soOut === null)) &&
            soOut.has(391n) &&
            soOut.has(392n) &&
            (al_wrap((tail(br) - 1n)) >= al_wrap((head(br) + 2n))))
            ? (() => {
              const p1 = al_at(imap, al_wrap((tail(br) - 2n)));
              const dr = al_map_get_or(soOut, 393n, 1n);
              if ((al_eq(head(p1), sym("cmp-r")) && (al_equal(xavI1(p1), dr) || al_equal(xavI2(p1), dr)))) {
                const rc = (al_equal(xavI1(p1), dr) ? xavI2(p1) : xavI1(p1));
                const kt = (
                  al_truthy(fixnump(rc))
                    ? xavA64SaImmBefore(imap, head(br), al_wrap((tail(br) - 2n)), rc)
                    : -281474976710657n
                );
                if ((al_truthy(xavA64K48P(kt)) && (!(kt === (soOut.get(391n) ?? null))))) {
                  return (dm0a | (soOut.get(392n) ?? null));
                } else {
                  return dm0a;
                }
              } else {
                return dm0a;
              }
            })()
            : dm0a
        );
        const dOff = ((al_truthy(isEqNe) && (!((dm0a & 2n) === 0n))) ? xavA64SaFindX1Spill(imap, head(br), al_wrap((tail(br) - 2n))) : ((al_truthy(isEqNe) && al_truthy(hasGen) && (!(soOut === null)) && soOut.has(380n)) ? (() => {
          const [tr, tk] = xavA64TagTestInfo(imap, head(br), al_wrap((tail(br) - 1n)));
          if ((((tk === 5n) || (tk === 1n)) &&
            (al_wrap((tail(br) - 4n)) >= head(br)) &&
            al_truthy((() => {
              const p3 = al_at(imap, al_wrap((tail(br) - 4n)));
              return (
                (al_eq(head(p3), sym("stur-x")) || al_eq(head(p3), sym("str-x"))) &&
                (
                  al_equal(xavI1(p3), tr) &&
                  (al_equal(xavI2(p3), 29n) && al_equal(xavI3(p3), (soOut.get(380n) ?? null)))
                )
              );
            })()))) {
            return (soOut.get(380n) ?? null);
          } else {
            return 0n;
          }
        })() : 0n));
        const tcmOut = al_at(stOut, 10n);
        const dm = (
          (al_truthy(isEqNe) && al_truthy(hasGen) && (!((tcmOut >> 30n) === 0n)))
            ? (() => {
              const [tr, tk] = xavA64TagTestInfo(imap, head(br), al_wrap((tail(br) - 1n)));
              if ((((tk === 5n) || (tk === 1n)) && (tr >= 0n) && (tr < 29n))) {
                const m1 = (al_truthy(xavA64TcmNt5P(tcmOut, tr)) ? (dm0 | xavBit(tr)) : dm0);
                const m2 = (
                  (al_wrap((tail(br) - 4n)) >= head(br))
                    ? (() => {
                      const p3 = al_at(imap, al_wrap((tail(br) - 4n)));
                      if ((al_eq(head(p3), sym("mov-rr")) &&
                        al_equal(xavI2(p3), tr) &&
                        al_truthy(fixnump(xavI1(p3))) &&
                        al_truthy(xavA64TcmNt5P(tcmOut, xavI1(p3))))) {
                        return (m1 | xavBit(xavI1(p3)));
                      } else {
                        return m1;
                      }
                    })()
                    : m1
                );
                return m2;
              } else {
                return dm0;
              }
            })()
            : dm0
        );
        const isRo = al_bool((!((al_at(fctx, 9n) & 1n) === 0n)));
        const stFt0 = (() => {
          const f0 = (al_eq(lop, sym("cbz")) ? xavA64SaFtRefine(imap, head(br), tail(br), stOut) : stOut);
          const f1 = (
            (((!(dm === 0n)) || (dOff < 0n)) && al_equal(bcc, "ne"))
              ? xavA64SaStClearMask(f0, dm, dOff)
              : f0
          );
          const f2a = (
            (al_truthy(isBc) &&
              al_equal(bcc, "ne") &&
              (!((al_at(f1, 0n) & 1024n) === 0n)) &&
              al_truthy(xavA64SaEdgeNt5P(imap, head(br), al_wrap((tail(br) - 1n)), true)))
              ? mapPut(f1, 9n, (al_at(f1, 9n) | 8796093022208n))
              : f1
          );
          const f2b = (
            (al_truthy(isBc) && al_truthy(hasGen) && al_equal(bcc, "ne"))
              ? xavA64SaEqSmallClear(f2a, imap, head(br), al_wrap((tail(br) - 1n)), true)
              : f2a
          );
          const f2 = (
            (al_truthy(isBc) && al_truthy(hasGen) && al_equal(bcc, "ne"))
              ? xavA64SaMarkNt5(f2b, imap, head(br), al_wrap((tail(br) - 1n)), true)
              : f2b
          );
          if ((al_eq(lop, sym("cbnz")) &&
            al_equal(xavI1(lastIns), 0n) &&
            ((al_at(f2, 9n) & 2147483648n) === 0n))) {
            return mapPut(f2, 9n, (al_at(f2, 9n) | 2147483648n));
          } else {
            return f2;
          }
        })();
        const stFt = (
          al_truthy(isRo)
            ? xavA64SaRefineRoUbnd(stFt0, imap, head(br), al_wrap((tail(br) - 1n)), null)
            : stFt0
        );
        const stTk0 = ((((!(dm === 0n)) || (dOff < 0n)) && al_equal(bcc, "eq")) ? xavA64SaStClearMask(stOut, dm, dOff) : ((al_eq(lop, sym("cbz")) &&
          al_equal(xavI1(lastIns), 0n) &&
          ((al_at(stOut, 9n) & 2147483648n) === 0n)) ? mapPut(stOut, 9n, (al_at(stOut, 9n) | 2147483648n)) : ((al_eq(lop, sym("cbnz")) &&
          al_equal(xavI1(lastIns), 0n) &&
          (((al_at(stOut, 9n) >> 32n) & 31n) < 29n)) ? xavA64SaStClearReg(stOut, ((al_at(stOut, 9n) >> 32n) & 31n), 0n, true) : ((al_eq(lop, sym("cbnz")) &&
          al_equal(xavI1(lastIns), 0n) &&
          (!(soOut === null)) &&
          soOut.has(200n) &&
          ((soOut.get(200n) ?? null) < 0n)) ? xavA64SaStClearReg(stOut, 31n, (soOut.get(200n) ?? null), null) : stOut))));
        const stTk1 = (
          (al_truthy(isBc) &&
            al_equal(bcc, "eq") &&
            (!((al_at(stTk0, 0n) & 1024n) === 0n)) &&
            al_truthy(xavA64SaEdgeNt5P(imap, head(br), al_wrap((tail(br) - 1n)), true)))
            ? mapPut(stTk0, 9n, (al_at(stTk0, 9n) | 8796093022208n))
            : stTk0
        );
        const stTk2 = (
          (al_truthy(isBc) && al_truthy(hasGen) && al_equal(bcc, "eq"))
            ? xavA64SaEqSmallClear(stTk1, imap, head(br), al_wrap((tail(br) - 1n)), true)
            : stTk1
        );
        const stTk3 = (
          (al_truthy(isBc) && al_truthy(hasGen) && al_equal(bcc, "eq"))
            ? xavA64SaMarkNt5(stTk2, imap, head(br), al_wrap((tail(br) - 1n)), true)
            : stTk2
        );
        const stTk = (
          al_truthy(isRo)
            ? xavA64SaRefineRoUbnd(stTk3, imap, head(br), al_wrap((tail(br) - 1n)), true)
            : stTk3
        );
        if ((((!(al_eq(stFt, stOut))) || (!(al_eq(stTk, stOut)))) && (ft < nth(2n, cfg)))) {
          const [m0, inq0] = xavA64SaPushQ([ft], stFt, inM, inq1);
          const other = ((pairp(succs) && (head(succs) === ft)) ? tail(succs) : ((pairp(succs) && pairp(tail(succs)) && (head(tail(succs)) === ft)) ? [head(succs)] : succs));
          const [m1, inq2] = xavA64SaPushQ(other, stTk, m0, inq0);
          return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1n)));
        } else {
          const [m1, inq2] = xavA64SaPushQ(succs, stTk, inM, inq1);
          return xavA64SaSolve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1n)));
        }
      }
    }
  }
}

/**
 * Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
 * exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
 */
// local
/** @param {readonly unknown[]} cfg @param {ReadonlyMap<unknown, unknown>} sums @param {bigint} cloGen @param {bigint} cloStin @param {XaiIntIntMap} cloAstin @param {bigint} retM @param {boolean} hasFp @param {XaiStrIntMap} xlens @param {bigint} fnFl @returns {readonly unknown[]} */
function xavA64SaEvalFn(cfg, sums, cloGen, cloStin, cloAstin, retM, hasFp, xlens, fnFl) {
  if (((!pairp(cfg)) || (nth(2n, cfg) <= 0n))) {
    return [0n, 0n, 0n, 0n, 0n, 0n, -281474976710658n, 0n];
  } else {
    const p0 = 4504149450301441n;
    const p1 = 2147745824n;
    const fp0 = (al_truthy(hasFp) ? 72075190519988480n : 0n);
    const fp1 = (al_truthy(hasFp) ? 17596482060544n : 0n);
    const fph = (al_truthy(hasFp) ? 4294901760n : 0n);
    const spm0 = xavA64SpmPack(536870912n, 0n, 31n, 0n, 31n);
    const fctx = [nth(0n, cfg), nth(3n, cfg), sums, cloGen, retM, cloStin, 0n, cloAstin, xlens, fnFl];
    const acc0 = [0n, 0n, 0n, 0n, 0n, 0n, -281474976710658n, 0n];
    const tcm0 = 576460751498117120n;
    const res = (
      (nth(2n, cfg) === 1n)
        ? (() => {
          const br = al_at(nth(1n, cfg), 0n);
          const [_st, acc1, _d] = xavA64SaBlkStep(fctx, head(br), head(br), tail(br), p0, p1, 0n, 0n, 0n, 0n, fp0, fp1, fph, spm0, tcm0, null, null, 0n, 1n, null, -281474976710657n, acc0);
          return acc1;
        })()
        : (() => {
          const st0 = [p0, p1, 0n, 0n, 0n, 0n, fp0, fp1, fph, spm0, tcm0, null, null, 0n, 1n, null, -281474976710657n];
          return xavA64SaSolve([0n], mapPut(new Map(), 0n, st0), cfg, fctx, acc0, al_wrap((256n + al_wrap((nth(2n, cfg) * 48n)))));
        })()
    );
    const tr0 = al_at(res, 7n);
    const tr8 = (tr0 & 255n);
    const tr1 = (
      (((tr0 & 4294967296n) === 0n) && (!(tr8 === 0n)) && (!((tr8 & al_wrap((tr8 - 1n))) === 0n)))
        ? (
          (((al_at(res, 5n) & 537395712n) === 0n) &&
            (((al_at(res, 1n) | (al_at(res, 2n) | (al_at(res, 3n) | al_at(res, 4n)))) & 550293209600n) === 0n))
            ? ((tr0 & 8589934336n) | 2199023255552n)
            : (() => {
              const fctx2 = [nth(0n, cfg), nth(3n, cfg), sums, cloGen, retM, cloStin, 1n, cloAstin, xlens, fnFl];
              const acc2 = [0n, 0n, 0n, 0n, 0n, 0n, -281474976710658n, 0n];
              const pr = (
                (nth(2n, cfg) === 1n)
                  ? (() => {
                    const br = al_at(nth(1n, cfg), 0n);
                    const [_st, a1, _d] = xavA64SaBlkStep(fctx2, head(br), head(br), tail(br), 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, spm0, 268435456n, null, null, 0n, 1n, null, -281474976710657n, acc2);
                    return a1;
                  })()
                  : (() => {
                    const st2 = [0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, spm0, 268435456n, null, null, 0n, 1n, null, -281474976710657n];
                    return xavA64SaSolve([0n], mapPut(new Map(), 0n, st2), cfg, fctx2, acc2, al_wrap((256n + al_wrap((nth(2n, cfg) * 48n)))));
                  })()
              );
              const u8 = xavA64SaSumUsed8(pr);
              const s8 = (al_at(pr, 5n) & 255n);
              return (((tr0 & 8589934336n) | (tr8 & u8)) | (2199023255552n | al_wrap(((tr8 & s8) << 33n))));
            })()
        )
        : tr0
    );
    const trh = ((tr0 >> 8n) & 255n);
    const tr2 = (
      (((tr0 & 4294967296n) === 0n) && (!(trh === 0n)))
        ? (
          ((al_at(res, 5n) & 512n) === 0n)
            ? (tr1 | 1125899906842624n)
            : (() => {
              const fctx3 = [nth(0n, cfg), nth(3n, cfg), sums, cloGen, retM, cloStin, 2n, cloAstin, xlens, fnFl];
              const acc3 = [0n, 0n, 0n, 0n, 0n, 0n, -281474976710658n, 0n];
              const prh = (
                (nth(2n, cfg) === 1n)
                  ? (() => {
                    const br = al_at(nth(1n, cfg), 0n);
                    const [_st, a1, _d] = xavA64SaBlkStep(fctx3, head(br), head(br), tail(br), 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, spm0, 268435456n, null, null, 0n, 1n, null, -281474976710657n, acc3);
                    return a1;
                  })()
                  : (() => {
                    const st3 = [0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, spm0, 268435456n, null, null, 0n, 1n, null, -281474976710657n];
                    return xavA64SaSolve([0n], mapPut(new Map(), 0n, st3), cfg, fctx3, acc3, al_wrap((256n + al_wrap((nth(2n, cfg) * 48n)))));
                  })()
              );
              const sh = (al_at(prh, 5n) & 255n);
              return (tr1 | (1125899906842624n | al_wrap(((trh & sh) << 42n))));
            })()
        )
        : tr1
    );
    if ((tr2 === tr0)) {
      return res;
    } else {
      return mapPut(res, 7n, tr2);
    }
  }
}

/** Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree). */
// local
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {readonly unknown[]} */
function xavA64SaSumOr(a, b) {
  const ta = al_at(a, 7n);
  const tb = al_at(b, 7n);
  const tlo = ((ta & 8589934591n) | (tb & 8589934591n));
  const pa = al_bool((!((ta & 2199023255552n) === 0n)));
  const pb = al_bool((!((tb & 2199023255552n) === 0n)));
  const qa = al_bool((!((ta & 1125899906842624n) === 0n)));
  const qb = al_bool((!((tb & 1125899906842624n) === 0n)));
  const t7a = (
    (al_truthy(pa) && al_truthy(pb) && ((tlo & 4294967296n) === 0n))
      ? (tlo | (2199023255552n | al_wrap(((((ta >> 33n) & 255n) | ((tb >> 33n) & 255n)) << 33n))))
      : tlo
  );
  const t7 = (
    (al_truthy(qa) && al_truthy(qb) && ((tlo & 4294967296n) === 0n))
      ? (t7a | (1125899906842624n | al_wrap(((((ta >> 42n) & 255n) | ((tb >> 42n) & 255n)) << 42n))))
      : t7a
  );
  return [
    (al_at(a, 0n) | al_at(b, 0n)),
    (al_at(a, 1n) | al_at(b, 1n)),
    (al_at(a, 2n) | al_at(b, 2n)),
    (al_at(a, 3n) | al_at(b, 3n)),
    (al_at(a, 4n) | al_at(b, 4n)),
    (al_at(a, 5n) | al_at(b, 5n)),
    xavA64SaErrkJoin(al_at(a, 6n), al_at(b, 6n)),
    t7
  ];
}

/** Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel. */
// local
/** @param {readonly unknown[]} order @param {ReadonlyMap<unknown, unknown>} sums @returns {[ReadonlyMap<unknown, unknown>, bigint, bigint, XaiIntIntMap]} */
function xavA64SaFailClosed(order, sums) {
  const top = xavA64SaTopSum(255n);
  return [xavListFold(
    ((acc, nm) => {
      return mapPut(acc, nm, top);
    }),
    sums,
    order
  ), al_at(top, 0n), 1023n, mapPut(new Map(), -1n, 1023n)];
}

/**
 * Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
 * chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
 */
// local
/** @param {readonly unknown[]} qf @param {readonly unknown[]} qb @param {XaiStrSet} inq @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} callers @param {ReadonlyMap<unknown, unknown>} sums @param {bigint} cloGen @param {bigint} cloStin @param {XaiIntIntMap} cloAstin @param {readonly unknown[]} mvSets @param {XaiStrIntMap} rmvM @param {readonly unknown[]} icallLs @param {XaiStrSet} fpfns @param {ReadonlyMap<unknown, unknown>} ataken @param {readonly unknown[]} order @param {readonly unknown[]} wmeta @param {bigint} fuel @returns {[ReadonlyMap<unknown, unknown>, bigint, bigint, XaiIntIntMap]} */
function xavA64SaWl(qf, qb, inq, cfgm, callers, sums, cloGen, cloStin, cloAstin, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, fuel) {
  if (((qf === null) && (qb === null))) {
    return [sums, cloGen, cloStin, cloAstin];
  } else if ((fuel <= 0n)) {
    return xavA64SaFailClosed(order, sums);
  } else if ((qf === null)) {
    return xavA64SaWl(reverse(qb), null, inq, cfgm, callers, sums, cloGen, cloStin, cloAstin, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, fuel);
  } else {
    const nm = head(qf);
    const qf1 = tail(qf);
    const inq1 = mapDel(inq, nm);
    const cfg = al_map_get_or(cfgm, nm, null);
    if (((!pairp(cfg)) || (nth(2n, cfg) <= 0n))) {
      return xavA64SaWl(qf1, qb, inq1, cfgm, callers, sums, cloGen, cloStin, cloAstin, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, al_wrap((fuel - 1n)));
    } else {
      const old = al_map_get_or(sums, nm, null);
      const fnFl = (((al_at(wmeta, 1n)).has(nm) ? 1n : 0n) | ((al_at(wmeta, 2n)).has(nm) ? 2n : 0n));
      const raw = xavA64SaEvalFn(cfg, sums, cloGen, cloStin, cloAstin, xavA64SaFnRetM(nm, mvSets, rmvM), al_bool(fpfns.has(nm)), al_at(wmeta, 0n), fnFl);
      const nv = ((old === null) ? raw : xavA64SaSumOr(old, raw));
      if ((((old === null) && al_truthy(xavA64SaSumZeroP(nv))) ||
        ((!(old === null)) && al_truthy(xavA64SaSumEqP(nv, old))))) {
        return xavA64SaWl(qf1, qb, inq1, cfgm, callers, sums, cloGen, cloStin, cloAstin, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, al_wrap((fuel - 1n)));
      } else {
        const hasAt = al_bool((al_len(ataken) > 0n));
        const cg1 = (((!al_truthy(hasAt)) || ataken.has(nm)) ? (cloGen | al_at(nv, 0n)) : cloGen);
        const stM = (al_at(nv, 5n) & 1023n);
        const cs1 = (ataken.has(nm) ? (cloStin | stM) : cloStin);
        const ca1 = (
          (ataken.has(nm) && (!(stM === 0n)))
            ? (() => {
              const ar = (ataken.get(nm) ?? null);
              const ov = al_map_get_or(cloAstin, ar, 0n);
              const nv2 = (ov | stM);
              if ((nv2 === ov)) {
                return cloAstin;
              } else {
                return mapPut(cloAstin, ar, nv2);
              }
            })()
            : cloAstin
        );
        const csWl = (
          (al_at(wmeta, 3n)).has(nm)
            ? cons(nm, al_map_get_or(callers, nm, null))
            : al_map_get_or(callers, nm, null)
        );
        const [qb1, inq2] = xavA64SaWlEnq(csWl, al_at(wmeta, 4n), qb, inq1);
        const [qb2, inq3] = (
  (((!(cg1 === cloGen)) || (!(cs1 === cloStin)) || (!(al_eq(ca1, cloAstin)))) && pairp(icallLs))
    ? xavA64SaWlEnq(icallLs, al_at(wmeta, 4n), qb1, inq2)
    : [qb1, inq2]
);
        return xavA64SaWl(qf1, qb2, inq3, cfgm, callers, mapPut(sums, nm, nv), cg1, cs1, ca1, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, al_wrap((fuel - 1n)));
      }
    }
  }
}

/** Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`. */
// local
/** @param {readonly unknown[]} cfgs @param {ReadonlyMap<unknown, unknown>} cfgm @param {readonly unknown[]} adrFns @param {XaiStrSet} icalls @param {XaiStrSet} fpfns @param {ReadonlyMap<unknown, unknown>} ataken @param {boolean} extClo @param {XaiStrIntMap} t5p @param {XaiStrSet} roSet @param {XaiStrSet} selfrec @param {XaiStrSet} wrSet @returns {[readonly unknown[], XaiStrSet, XaiStrSet, ReadonlyMap<unknown, unknown>, boolean, XaiStrIntMap, readonly unknown[]]} */
function xavA64SaCollect(cfgs, cfgm, adrFns, icalls, fpfns, ataken, extClo, t5p, roSet, selfrec, wrSet) {
  if ((cfgs === null)) {
    return [adrFns, icalls, fpfns, ataken, extClo, t5p, [roSet, selfrec, wrSet]];
  } else {
    const c = head(cfgs);
    const cfg = tail(c);
    if ((!pairp(cfg))) {
      return xavA64SaCollect(tail(cfgs), cfgm, adrFns, icalls, fpfns, ataken, extClo, t5p, roSet, selfrec, wrSet);
    } else {
      const nm = head(c);
      const tk = xavA64SaT5PredKind(cfg);
      const [fl, at1, ex1] = xavA64SaScanFn(nth(0n, cfg), 0n, al_len(nth(0n, cfg)), 0n, nm, cfgm, ataken, extClo);
      return xavA64SaCollect(tail(cfgs), cfgm, (((fl & 1n) === 0n) ? adrFns : cons(nm, adrFns)), (((fl & 2n) === 0n) ? icalls : mapPut(icalls, nm, true)), (((fl & 4n) === 0n) ? fpfns : mapPut(fpfns, nm, true)), at1, ex1, ((tk === 0n) ? t5p : mapPut(t5p, nm, tk)), (((fl & 72n) === 72n) ? mapPut(roSet, nm, true) : roSet), (((fl & 16n) === 0n) ? selfrec : mapPut(selfrec, nm, true)), (((fl & 32n) === 0n) ? wrSet : mapPut(wrSet, nm, true)));
    }
  }
}

/**
 * Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
 * per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
 */
/** @param {readonly unknown[]} cfgs @param {ReadonlyMap<unknown, unknown>} cfgm @param {readonly unknown[]} mvSets @param {XaiStrIntMap} rmvM @param {readonly unknown[]} mirFns @returns {readonly unknown[]} */
function xavA64BuildSaRet(cfgs, cfgm, mvSets, rmvM, mirFns, lmod) {
  const [adrFns, icalls, fpfns0, ataken, extClo, t5p, sets3] = xavA64SaCollect(cfgs, cfgm, null, new Map(), new Map(), new Map(), null, new Map(), new Map(), new Map(), new Map());
  const roSet = al_at(sets3, 0n);
  const selfrec = al_at(sets3, 1n);
  const wrSet = al_at(sets3, 2n);
  if (((adrFns === null) && (!al_truthy(extClo)))) {
    return [new Map(), 0n, icalls, fpfns0, 0n, new Map(), t5p, roSet, null, new Map()];
  } else {
    const [order0, callers] = xavA64CgOrderCallers(cfgs, cfgm);
    const xlens = xavA64BuildXstrLens(mirFns, lmod, roSet);
    const icallLs = mapKeys(icalls);
    const [order, need] = xavA64SaPruneOrder(order0, adrFns, callers, cfgm, icalls, icallLs, ataken, extClo);
    const wmeta = [xlens, roSet, wrSet, selfrec, need];
    const fpSeeds = ((al_len(fpfns0) === 0n) ? null : append(mapKeys(fpfns0), icallLs));
    const fpfns1 = xavListFold(
      ((acc, nm) => {
        return mapPut(acc, nm, true);
      }),
      fpfns0,
      fpSeeds
    );
    const fpfns = ((fpSeeds === null) ? fpfns1 : xavA64SaFpBfs(fpSeeds, null, callers, fpfns1));
    const inq0 = xavListFold(
      ((acc, nm) => {
        return mapPut(acc, nm, true);
      }),
      new Map(),
      order
    );
    const cg0 = (al_truthy(extClo) ? al_at(xavA64SaTopSum(255n), 0n) : 0n);
    const cs0 = (al_truthy(extClo) ? 1023n : 0n);
    const ca0 = (al_truthy(extClo) ? mapPut(new Map(), -1n, 1023n) : new Map());
    const [sums, cloGen, cloStin, cloAstin] = xavA64SaWl(order, null, inq0, cfgm, callers, new Map(), cg0, cs0, ca0, mvSets, rmvM, icallLs, fpfns, ataken, order, wmeta, al_wrap((256n + al_wrap((32n * xavListLen(order))))));
    const hasTco = (
      (!((cloGen & 1099511627776n) === 0n))
        ? true
        : al_map_fold(((b, _k, v) => {
          return (al_truthy(b) ? b : al_bool((!((al_at(v, 0n) & 1099511627776n) === 0n))));
        }), null, sums)
    );
    return [sums, cloGen, icalls, fpfns, cloStin, cloAstin, t5p, roSet, hasTco, xlens];
  }
}

/**
 * Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
 * the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
 * to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} st @param {readonly unknown[]} ctx @returns {bigint} */
function xavA64CallSaPack(ins, st, ctx) {
  const op = head(ins);
  const saInfo = al_at(ctx, 9n);
  const sums = al_at(saInfo, 0n);
  const cloGen = al_at(saInfo, 1n);
  if (al_eq(op, sym("blr"))) {
    return cloGen;
  } else {
    const tgt = xavI1(ins);
    if ((!stringp(tgt))) {
      return cloGen;
    } else if ((al_equal(tgt, "rt_call_clo") || al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply"))) {
      return cloGen;
    } else if (al_truthy(xavStrStartsWithP(tgt, "rt_"))) {
      const pm = xavA64RtSaPassMask(tgt);
      const saAll = ((al_at(st, 25n) & 1073741823n) | (al_at(st, 25n) >> 30n));
      if (((!(pm === 0n)) && (!((saAll & pm) === 0n)))) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      const sv = al_map_get_or(sums, tgt, null);
      const fsaCs = (al_at(st, 28n) & 4294902015n);
      const fpKeep = (((!(fsaCs === 0n)) && (!(al_at(saInfo, 3n)).has(tgt))) ? al_wrap((fsaCs << 8n)) : 0n);
      if ((sv === null)) {
        return fpKeep;
      } else {
        const saRaw = al_at(st, 25n);
        const t5Trap = al_bool((al_map_get_or(al_at(saInfo, 6n), tgt, 0n) === 2n));
        const saHi = (al_truthy(t5Trap) ? ((saRaw >> 30n) & 1073741822n) : (saRaw >> 30n));
        const sa8 = (((saRaw & 1073741823n) | saHi) & 255n);
        const fin = ((fsaCs === 0n) ? 0n : 256n);
        const tcin = (
          al_truthy(xavA64TcfHitsRdP(al_at(st, 24n), ((al_len(sv) >= 8n) ? (al_at(sv, 7n) & 8589934591n) : 8589934591n)))
            ? 512n
            : 0n
        );
        const in10 = (sa8 | (fin | tcin));
        const x1GenOnly = (
          ((!((al_at(sv, 0n) & 2n) === 0n)) && ((((al_at(sv, 1n) >> 10n) & 1023n) & in10) === 0n))
            ? 2199023255552n
            : 0n
        );
        const x0Hi = (
          ((!((al_at(sv, 0n) & 1n) === 0n)) &&
            (((al_at(sv, 1n) & 1023n) & in10) === 0n) &&
            ((al_at(sv, 0n) & 2199023255552n) === 0n))
            ? 8796093022208n
            : 0n
        );
        const x1Hi = (((!(x1GenOnly === 0n)) && ((al_at(sv, 0n) & 4398046511104n) === 0n)) ? 4398046511104n : 0n);
        return (x0Hi | (x1Hi | (x1GenOnly | (fpKeep | (xavA64SaEvalSum(sv, in10) & 1152914907537080319n)))));
      }
    }
  }
}

