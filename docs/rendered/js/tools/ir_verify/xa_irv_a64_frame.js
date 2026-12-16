// [Alien pure view (js) | 101 fns, 0 structs | 0 effectful]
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

/** Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF). */
/** @returns {boolean} */
function xavA64FsPrivOpP(op) {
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

/** True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64FsSysregReadableP(enc) {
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

/** True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64FsSysregWritableP(enc) {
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

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregReadableP(enc) {
  return ((enc === 16640n) ? true : xavA64FsSysregReadableP(enc));
}

/** True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access. */
// local
/** @param {bigint} enc @returns {boolean} */
function xavA64SysregWritableP(enc) {
  return ((enc === 16640n) ? true : xavA64FsSysregWritableP(enc));
}

/**
 * Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
 * reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
 */
/** @param {readonly unknown[]} ins @param {string} fnName @param {bigint} idx @param {boolean} strictP @param {boolean} allowPriv @returns {string} */
function xavA64ChkD4aOp(ins, fnName, idx, strictP, allowPriv) {
  if ((al_truthy(strictP) && (!al_truthy(allowPriv)))) {
    return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(head(ins)));
  } else if ((al_truthy(strictP) && al_truthy(allowPriv) && (!al_truthy(xavA64FsPrivOpP(head(ins)))))) {
    return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: " + al_str(head(ins)));
  } else {
    const op = head(ins);
    const n = xavListLen(ins);
    const fsP = (al_truthy(strictP) ? allowPriv : null);
    switch (op) {
      case sym("mrs-sysreg"):
      {
        if ((!((n === 3n) &&
          al_truthy(xavA64Gpr30P(xavI1(ins))) &&
          al_truthy(xavA64FxP(xavI2(ins))) &&
          (xavI2(ins) >= 0n) &&
          (xavI2(ins) <= 65535n)))) {
          return (fnName + "@" + al_str(idx) + ": invalid mrs-sysreg operands");
        } else if ((!(al_truthy((al_truthy(fsP) ? xavA64FsSysregReadableP(xavI2(ins)) : xavA64SysregReadableP(xavI2(ins))))))) {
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
        } else if ((!(al_truthy((al_truthy(fsP) ? xavA64FsSysregWritableP(xavI2(ins)) : xavA64SysregWritableP(xavI2(ins))))))) {
          return (fnName + "@" + al_str(idx) + ": disallowed msr-sysreg encoding: " + al_str(xavI2(ins)));
        } else {
          return "";
        }
      }
      case sym("hvc"):
      case sym("smc"):
      {
        if ((!((n === 2n) && al_truthy(xavA64FxP(xavI1(ins))) && (xavI1(ins) >= 0n) && (xavI1(ins) <= 65535n)))) {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " immediate");
        } else if ((al_truthy(fsP) && (!(xavI1(ins) === 0n)))) {
          return (fnName + "@" + al_str(idx) + ": disallowed " + al_str(op) + " immediate under --allow-priv-isa (only #0 allowed): " + al_str(xavI1(ins)));
        } else {
          return "";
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
        if ((!((n === 2n) && al_truthy(xavA64Gpr30P(xavI1(ins)))))) {
          return (fnName + "@" + al_str(idx) + ": invalid " + al_str(op) + " register operand");
        } else if ((xavI1(ins) === 28n)) {
          return (fnName + "@" + al_str(idx) + ": forbidden " + al_str(op) + " from x28");
        } else if ((al_eq(op, sym("dc-ivac")) && (xavI1(ins) === 29n))) {
          return (fnName + "@" + al_str(idx) + ": forbidden dc-ivac from frame pointer x29");
        } else {
          return "";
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

/**
 * True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
 * save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
 */
/** @param {readonly unknown[]} ins @returns {boolean} */
function xavA64CdStpPreP(ins) {
  return (
    al_eq(head(ins), sym("stp-pre"))
      ? (
        al_equal(xavI3(ins), 31n)
          ? (
            al_equal(xavI4(ins), -2n)
              ? (
                al_truthy(fixnump(xavI1(ins)))
                  ? (
                    al_truthy(fixnump(xavI2(ins)))
                      ? (
                        al_bool((xavI1(ins) >= 0n)) &&
                        (al_bool((xavI1(ins) < 16n)) && (al_bool((xavI2(ins) >= 0n)) && al_bool((xavI2(ins) < 16n))))
                      )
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
      const allowPriv = (al_bool((al_len(ctx) > 11n)) && al_bool((!(al_at(ctx, 11n) === null))));
      if ((al_truthy(strictP) && ((!al_truthy(allowPriv)) || (!al_truthy(xavA64FsPrivOpP(op)))))) {
        return (fnName + "@" + al_str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + al_str(op));
      } else if ((al_eq(op, sym("dc-ivac")) && al_truthy(xavA64FrameAddrRegP(xavI1(ins), st)))) {
        return (fnName + "@" + al_str(idx) + ": forbidden dc-ivac from frame/stack/TC/unknown pointer x" + al_str(xavI1(ins)));
      } else if (((al_eq(op, sym("msr-sysreg")) ||
          al_eq(op, sym("tlbi-aside1is")) ||
          al_eq(op, sym("tlbi-vae1is")) ||
          al_eq(op, sym("dc-cvac")) ||
          al_eq(op, sym("dc-civac")) ||
          al_eq(op, sym("ic-ivau"))) &&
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
 * mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
 * `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
 * `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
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
    const cm = (chkM & al_at(st, 33n));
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
                                      al_equal(lbl, "rt_b_str_eq") ||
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
                                  (!((al_at(st, 14n)).has(r)))
                                    ? (
                                      (!((al_at(st, 15n)).has(r)))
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

/** True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound. */
/** @param {bigint} x @returns {boolean} */
function xavA64OffOkP(x) {
  return (al_bool((x >= -1000000000n)) && al_bool((x <= 1000000000n)));
}

/** Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil. */
/** @param {bigint} bo @param {bigint} delta @returns {(bigint | null)} */
function xavA64OffAdd(bo, delta) {
  if ((al_truthy(xavA64OffOkP(bo)) && al_truthy(xavA64OffOkP(delta)))) {
    const s = al_wrap((bo + delta));
    if (al_truthy(xavA64OffOkP(s))) {
      return s;
    } else {
      return null;
    }
  } else {
    return null;
  }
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
 * Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
 * or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
 */
/** @param {bigint} imm @param {bigint} hw @returns {(bigint | null)} */
function xavA64MovwK48(op, imm, hw) {
  if ((!((imm >= 0n) && (imm <= 65535n) && (hw >= 0n) && (hw <= 3n)))) {
    return null;
  } else {
    const lo = xavA64MovwLo(op, imm, hw);
    const hi = xavA64MovwHi(op, imm, hw);
    if ((hi === 0n)) {
      return lo;
    } else if ((hi === 65535n)) {
      return al_wrap((lo - 281474976710656n));
    } else {
      return null;
    }
  }
}

/**
 * Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
 * when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
 */
/** @param {bigint} old @param {bigint} imm @param {bigint} hw @returns {(bigint | null)} */
function xavA64MovkK48(old, imm, hw) {
  if ((!(al_truthy(xavA64K48P(old)) && (imm >= 0n) && (imm <= 65535n) && (hw >= 0n) && (hw <= 3n)))) {
    return null;
  } else {
    const lo0 = (old & 281474976710655n);
    if ((hw <= 2n)) {
      const sh = al_wrap((hw * 16n));
      const lo = ((lo0 & (al_wrap((65535n << (sh & 63n))) ^ 281474976710655n)) | al_wrap((imm << (sh & 63n))));
      if ((old < 0n)) {
        return al_wrap((lo - 281474976710656n));
      } else {
        return lo;
      }
    } else if ((imm === 0n)) {
      return lo0;
    } else if ((imm === 65535n)) {
      return al_wrap((lo0 - 281474976710656n));
    } else {
      return null;
    }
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
 * Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
 * `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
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

/** True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`). */
// local
/** @param {XaiStrSet} acc @returns {boolean} */
function xavA64GcLselArmFixP(a, acc) {
  return (
    (pairp(a) && al_equal(xavAirId(head(a)), "i") && pairp(tail(a)) && al_equal(nth(1n, a), 0n))
      ? true
      : (() => {
        const sn = xavAirId(a);
        return (stringp(sn) && al_bool(acc.has(sn)));
      })()
  );
}

/** True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums. */
/** @param {XaiStrSet} acc @returns {boolean} */
function xavA64GcLselFixP(dst, rhs, acc) {
  return (
    pairp(dst)
      ? (
        pairp(tail(dst))
          ? (
            al_equal(xavAirId(nth(1n, dst)), "val")
              ? (
                pairp(rhs)
                  ? (
                    al_equal(xavAirId(head(rhs)), "l.select")
                      ? (
                        (xavListLen(rhs) === 4n)
                          ? (
                            al_truthy(xavA64GcLselArmFixP(nth(2n, rhs), acc))
                              ? xavA64GcLselArmFixP(nth(3n, rhs), acc)
                              : null
                          )
                          : null
                      )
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

/** True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause. */
// local
/** @returns {boolean} */
function xavA64GcAnyHandlerP(blks) {
  if ((!pairp(blks))) {
    return null;
  } else if (al_truthy((() => {
    const b = head(blks);
    const body = (
      (pairp(b) && al_equal(xavAirId(head(b)), "block") && (xavListLen(b) >= 4n))
        ? tail(tail(tail(b)))
        : null
    );
    return (
      pairp(body)
        ? (
          pairp(head(body))
            ? (
              al_equal(xavAirId(head(head(body))), "attrs")
                ? xavA64GcAttrsHasP(tail(head(body)), "handler")
                : null
            )
            : null
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xavA64GcAnyHandlerP(tail(blks));
  }
}

/** Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block). */
// local
/** @param {ReadonlyMap<unknown, unknown>} bm @param {XaiStrIntMap} pc @returns {[unknown, ReadonlyMap<unknown, unknown>, XaiStrIntMap]} */
function xavA64GcEntryCfg(blks, entry, bm, pc) {
  if ((!pairp(blks))) {
    return [entry, bm, pc];
  } else {
    const b = head(blks);
    if ((pairp(b) && al_equal(xavAirId(head(b)), "block") && (xavListLen(b) >= 4n))) {
      const bn = xavAirId(nth(1n, b));
      const body = tail(tail(tail(b)));
      const tm = xavA64GcLastElem(body);
      const pc1 = xavA64GcIncRefs(xavA64GcBparamTermEdges(tm), pc);
      return xavA64GcEntryCfg(tail(blks), ((entry === null) ? bn : entry), (stringp(bn) ? mapPut(bm, bn, b) : bm), pc1);
    } else {
      return xavA64GcEntryCfg(tail(blks), entry, bm, pc);
    }
  }
}

/** Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`. */
// local
/** @param {readonly unknown[]} refs @param {XaiStrIntMap} pc @returns {XaiStrIntMap} */
function xavA64GcIncRefs(refs, pc) {
  if ((refs === null)) {
    return pc;
  } else {
    const bn = head(head(refs));
    return xavA64GcIncRefs(tail(refs), (stringp(bn) ? mapPut(pc, bn, al_wrap((al_map_get_or(pc, bn, 0n) + 1n))) : pc));
  }
}

/** True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} bm @param {string} bn @returns {boolean} */
function xavA64GcPureTrapP(bm, bn) {
  const b = al_map_get_or(bm, bn, null);
  if ((!(pairp(b) && (xavListLen(b) >= 4n)))) {
    return null;
  } else {
    const body0 = tail(tail(tail(b)));
    const body = (
      (pairp(body0) && pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs"))
        ? tail(body0)
        : body0
    );
    return (
      pairp(body) &&
      (
        al_bool((tail(body) === null)) &&
        (pairp(head(body)) && al_equal(xavAirId(head(head(body))), "trap"))
      )
    );
  }
}

/** True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops. */
// local
/** @returns {boolean} */
function xavA64GcGuardBodyPureP(insts) {
  if (((!pairp(insts)) || (tail(insts) === null))) {
    return true;
  } else {
    const it = head(insts);
    const rhs = ((pairp(it) && al_equal(xavAirId(head(it)), "=") && (xavListLen(it) >= 3n)) ? nth(2n, it) : it);
    const op = (pairp(rhs) ? xavAirId(head(rhs)) : "");
    if ((al_equal(op, "call") ||
      al_equal(op, "call.u") ||
      al_equal(op, "call.clo") ||
      al_equal(op, "call.rt") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "l.catch.enter"))) {
      return null;
    } else {
      return xavA64GcGuardBodyPureP(tail(insts));
    }
  }
}

/** Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil. */
// local
/** @returns {unknown} */
function xavA64GcPlainBref(ref) {
  if (pairp(ref)) {
    if ((tail(ref) === null)) {
      return xavAirId(head(ref));
    } else {
      return null;
    }
  } else {
    return xavAirId(ref);
  }
}

/** Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil. */
// local
/** @param {ReadonlyMap<unknown, unknown>} defs @param {string} condNm @param {string} wantOp @returns {unknown} */
function xavA64GcMatchFixGuard(defs, condNm, wantOp) {
  const p1 = al_map_get_or(defs, condNm, null);
  if ((!(pairp(p1) && al_equal(xavAirId(head(p1)), wantOp) && (xavListLen(p1) === 3n)))) {
    return null;
  } else {
    const a1 = nth(1n, p1);
    const a2 = nth(2n, p1);
    const mnm = ((pairp(a2) && al_equal(xavAirId(head(a2)), "i") && al_equal(nth(1n, a2), 0n)) ? xavAirId(a1) : ((pairp(a1) && al_equal(xavAirId(head(a1)), "i") && al_equal(nth(1n, a1), 0n)) ? xavAirId(a2) : null));
    const p2 = (stringp(mnm) ? al_map_get_or(defs, mnm, null) : null);
    if ((!(pairp(p2) && al_equal(xavAirId(head(p2)), "l.and") && (xavListLen(p2) === 3n)))) {
      return null;
    } else {
      const b1 = nth(1n, p2);
      const b2 = nth(2n, p2);
      const bnm = ((pairp(b2) && al_equal(xavAirId(head(b2)), "i") && al_equal(nth(1n, b2), 7n)) ? xavAirId(b1) : ((pairp(b1) && al_equal(xavAirId(head(b1)), "i") && al_equal(nth(1n, b1), 7n)) ? xavAirId(b2) : null));
      const p3 = (stringp(bnm) ? al_map_get_or(defs, bnm, null) : null);
      if ((pairp(p3) && al_equal(xavAirId(head(p3)), "l.val.bits") && (xavListLen(p3) === 2n))) {
        return xavAirId(nth(1n, p3));
      } else {
        return null;
      }
    }
  }
}

/** Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} m @returns {ReadonlyMap<unknown, unknown>} */
function xavA64GcBlkDefs(insts, m) {
  if (((!pairp(insts)) || (tail(insts) === null))) {
    return m;
  } else {
    const it = head(insts);
    const m1 = (
      (pairp(it) &&
        al_equal(xavAirId(head(it)), "=") &&
        (xavListLen(it) >= 3n) &&
        pairp(nth(1n, it)) &&
        (!(pairp(head(nth(1n, it))))))
        ? (() => {
          const dnm = xavAirId(head(nth(1n, it)));
          if (stringp(dnm)) {
            return mapPut(m, dnm, nth(2n, it));
          } else {
            return m;
          }
        })()
        : m
    );
    return xavA64GcBlkDefs(tail(insts), m1);
  }
}

/** Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} bm @param {XaiStrIntMap} pc @param {XaiStrSet} vis @param {bigint} fuel @param {XaiStrSet} acc @returns {XaiStrSet} */
function xavA64GcEntryGuardsLoop(bm, pc, bn, vis, fuel, acc) {
  if (((fuel <= 0n) || (!stringp(bn)) || vis.has(bn) || (!bm.has(bn)))) {
    return acc;
  } else {
    const b = (bm.get(bn) ?? null);
    const body0 = tail(tail(tail(b)));
    const body = (
      (pairp(body0) && pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs"))
        ? tail(body0)
        : body0
    );
    const tm = xavA64GcLastElem(body);
    if ((!(al_truthy(xavA64GcGuardBodyPureP(body)) &&
      pairp(tm) &&
      al_equal(xavAirId(head(tm)), "br") &&
      (xavListLen(tm) === 4n)))) {
      return acc;
    } else {
      const cn = xavAirId(nth(1n, tm));
      const t0 = xavA64GcPlainBref(nth(2n, tm));
      const t1 = xavA64GcPlainBref(nth(3n, tm));
      const tr0 = (stringp(t0) ? xavA64GcPureTrapP(bm, t0) : null);
      const tr1 = (stringp(t1) ? xavA64GcPureTrapP(bm, t1) : null);
      const defs = (
        (stringp(cn) && (al_truthy(tr0) || al_truthy(tr1)))
          ? xavA64GcBlkDefs(body, new Map())
          : new Map()
      );
      if ((al_truthy(tr1) && (!al_truthy(tr0)) && stringp(t0) && (al_map_get_or(pc, t0, 0n) === 1n))) {
        const v = (stringp(cn) ? xavA64GcMatchFixGuard(defs, cn, "l.eq") : null);
        return xavA64GcEntryGuardsLoop(bm, pc, t0, mapPut(vis, bn, true), al_wrap((fuel - 1n)), (stringp(v) ? mapPut(acc, v, true) : acc));
      } else if ((al_truthy(tr0) && (!al_truthy(tr1)) && stringp(t1) && (al_map_get_or(pc, t1, 0n) === 1n))) {
        const v = (stringp(cn) ? xavA64GcMatchFixGuard(defs, cn, "l.ne") : null);
        return xavA64GcEntryGuardsLoop(bm, pc, t1, mapPut(vis, bn, true), al_wrap((fuel - 1n)), (stringp(v) ? mapPut(acc, v, true) : acc));
      } else {
        return acc;
      }
    }
  }
}

/** Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists). */
/** @param {XaiStrSet} acc @returns {XaiStrSet} */
function xavA64GcEntryFixGuards(blks, acc) {
  if (((!pairp(blks)) || al_truthy(xavA64GcAnyHandlerP(blks)))) {
    return acc;
  } else {
    const [entry, bm, pc] = xavA64GcEntryCfg(blks, null, new Map(), new Map());
    if ((stringp(entry) && (al_map_get_or(pc, entry, 0n) === 0n))) {
      return xavA64GcEntryGuardsLoop(bm, pc, entry, new Map(), 16n, acc);
    } else {
      return acc;
    }
  }
}

/** Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`). */
/** @param {string} op @param {readonly unknown[]} ins */
function xavA64SaSpoffUbStore(op, ins, soIn, soOut) {
  if ((soIn === null)) {
    return soOut;
  } else if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
    al_equal(xavI2(ins), 29n) &&
    (xavI3(ins) < 0n) &&
    (xavI3(ins) >= -1000n) &&
    al_truthy(fixnump(xavI1(ins))) &&
    soIn.has(al_wrap((500n + xavI1(ins)))))) {
    return mapPut(((soOut === null) ? new Map() : soOut), al_wrap((7000n + xavI3(ins))), (soIn.get(al_wrap((500n + xavI1(ins)))) ?? null));
  } else if ((al_eq(op, sym("stp-off")) &&
    al_equal(xavI3(ins), 29n) &&
    al_truthy(fixnump(xavI4(ins))) &&
    (xavI4(ins) < 0n) &&
    (xavI4(ins) >= -125n))) {
    const o1 = al_wrap((8n * xavI4(ins)));
    const o2 = al_wrap((o1 + 8n));
    const r1 = xavI1(ins);
    const r2 = xavI2(ins);
    const s1 = (
      (al_truthy(fixnump(r1)) && soIn.has(al_wrap((500n + r1))))
        ? mapPut(((soOut === null) ? new Map() : soOut), al_wrap((7000n + o1)), (soIn.get(al_wrap((500n + r1))) ?? null))
        : soOut
    );
    if ((al_truthy(fixnump(r2)) && soIn.has(al_wrap((500n + r2))))) {
      return mapPut(((s1 === null) ? new Map() : s1), al_wrap((7000n + o2)), (soIn.get(al_wrap((500n + r2))) ?? null));
    } else {
      return s1;
    }
  } else {
    return soOut;
  }
}

/** Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op). */
/** @param {string} op @param {readonly unknown[]} ins */
function xavA64SaStepU8idx(op, ins, soIn, soOut) {
  const d = xavI1(ins);
  if ((!(al_truthy(fixnump(d)) && (d >= 0n) && (d < 30n)))) {
    return soOut;
  } else if ((al_eq(op, sym("ldr-b")) || al_eq(op, sym("ldur-b")) || al_eq(op, sym("ldr-rb")))) {
    return mapPut(((soOut === null) ? new Map() : soOut), al_wrap((550n + d)), 1n);
  } else if ((al_eq(op, sym("mov-rr")) &&
    (!(soIn === null)) &&
    al_truthy(fixnump(xavI2(ins))) &&
    soIn.has(al_wrap((550n + xavI2(ins)))))) {
    return mapPut(((soOut === null) ? new Map() : soOut), al_wrap((550n + d)), 1n);
  } else {
    return soOut;
  }
}

