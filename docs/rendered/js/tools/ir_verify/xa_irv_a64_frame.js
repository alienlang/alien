// [Alien pure view (js) | 167 fns, 0 structs | 0 effectful]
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

/** True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0). */
/** @param {unknown} tgt @param {readonly unknown[]} st @returns {boolean} */
function xavA64GcErrValBadP(tgt, st) {
  return (
    stringp(tgt) &&
    (
      (al_equal(tgt, "rt_err_val") || al_equal(tgt, "rt_err_i64_val")) &&
      al_bool((!((al_at(st, 4n) & 1n) === 0n)))
    )
  );
}

/** True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`). */
// local
/** @param {readonly unknown[]} st @returns {boolean} */
function xavA64ForgedValP(st) {
  return (
    (al_at(st, 13n)).has(0n)
      ? (() => {
        const v = ((al_at(st, 13n)).get(0n) ?? null);
        const tg = (v & 7n);
        return (al_truthy(xavA64K48P(v)) ? (al_bool((!(tg === 0n))) && al_bool((!(v === 7n)))) : null);
      })()
      : null
  );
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
  } else if ((al_equal(tgt, "rt_err_i64_val") || al_equal(tgt, "rt_err_val"))) {
    if ((!((pm8 & 1n) === 0n))) {
      return xavA64ArgBadMsg(1n, pmPtr, tgt, fnName, idx);
    } else if (al_truthy(xavA64ForgedValP(st))) {
      return (fnName + "@" + al_str(idx) + ": forged tagged constant in x0 passed to " + tgt);
    } else {
      return "";
    }
  } else if ((pm8 === 0n)) {
    return "";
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
                                    al_equal(lbl, "rt_b_vec2") ||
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

/** Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS). */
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
    8589934591n,
    561850441793536n,
    126100789566636031n
  ];
}

/** Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree). */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {readonly unknown[]} */
function xavA64SaSumOr(a, b) {
  const ta = al_at(a, 7n);
  const tb = al_at(b, 7n);
  const ha = ((ta >> 51n) & 255n);
  const hb = ((tb >> 51n) & 255n);
  const tlo = (((ta & 8589934591n) | (tb & 8589934591n)) | al_wrap((((ha > hb) ? ha : hb) << 51n)));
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
    t7,
    (al_at(a, 8n) | al_at(b, 8n)),
    (al_at(a, 9n) | al_at(b, 9n))
  ];
}

/** True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`. */
/** @param {string} op @returns {boolean} */
function xavA64SaAlu1SpP(op) {
  switch (op) {
    case sym("mov-rr"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel. */
/** @param {readonly unknown[]} order @param {ReadonlyMap<unknown, unknown>} sums @returns {[ReadonlyMap<unknown, unknown>, bigint, bigint, XaiIntIntMap, bigint]} */
function xavA64SaFailClosed(order, sums) {
  const top = xavA64SaTopSum(255n);
  return [xavListFold(
    ((acc, nm) => {
      return mapPut(acc, nm, top);
    }),
    sums,
    order
  ), al_at(top, 0n), 1023n, mapPut(new Map(), -1n, 1023n), al_at(top, 9n)];
}

/** Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`. */
/** @param {string} op @param {bigint} r1 @param {bigint} r2 @param {bigint} b @param {bigint} off @param {bigint} tcm0 @returns {bigint} */
function xavA64SaLdpTcm(op, r1, r2, b, off, spOff, tcm0) {
  const t1 = xavA64TcmSetNt5(xavA64TcmSetNt5(tcm0, r1, null), r2, null);
  if ((al_eq(op, sym("ldp-off")) && al_equal(b, 29n) && (!(spOff === null)) && spOff.has(380n))) {
    if (((spOff.get(380n) ?? null) === off)) {
      return xavA64TcmSetNt5(t1, r1, true);
    } else if (((spOff.get(380n) ?? null) === al_wrap((off + 8n)))) {
      return xavA64TcmSetNt5(t1, r2, true);
    } else {
      return t1;
    }
  } else {
    return t1;
  }
}

/**
 * Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
 * matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
 */
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} j @returns {bigint} */
function xavA64SaFindX1Spill(imap, s, j) {
  if ((j < s)) {
    return 0n;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
      al_equal(xavI1(ins), 1n) &&
      al_equal(xavI2(ins), 29n) &&
      al_truthy(fixnump(xavI3(ins))) &&
      (xavI3(ins) < 0n))) {
      return xavI3(ins);
    } else if ((al_eq(op, sym("lbl")) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("blr")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("br")) ||
      al_eq(op, sym("ret")))) {
      return 0n;
    } else if ((!((xavA64GprWriteMask(ins) & 2n) === 0n))) {
      return 0n;
    } else {
      return xavA64SaFindX1Spill(imap, s, al_wrap((j - 1n)));
    }
  }
}

/**
 * Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
 * probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
 */
/** @param {bigint} tr @returns {bigint} */
function xavA64SaTsinkMask(tr) {
  const lo = ((!((tr & 2199023255552n) === 0n)) ? ((tr >> 33n) & 255n) : (tr & 255n));
  const hi = ((!((tr & 1125899906842624n) === 0n)) ? al_wrap((((tr >> 42n) & 255n) << 8n)) : (tr & 65280n));
  const hn = al_wrap((((tr >> 51n) & 255n) << 51n));
  return (lo | (hi | (hn | (tr & 8589869056n))));
}

/**
 * Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
 * the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
 */
/** @param {string} op @param {readonly unknown[]} ins @param {bigint} tcm @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 */
function xavA64SaGenericSpoff(op, ins, spOff, tcm, p0, p1, p2, p3, p4, p5) {
  if ((al_eq(op, sym("stp-off")) &&
    al_equal(xavI3(ins), 29n) &&
    al_truthy(fixnump(xavI4(ins))) &&
    (xavI4(ins) < 0n))) {
    const o1 = al_wrap((8n * xavI4(ins)));
    const o2 = al_wrap((o1 + 8n));
    const r1 = xavI1(ins);
    const r2 = xavI2(ins);
    const k2 = (
      al_truthy(fixnump(r2))
        ? (
          al_truthy(xavA64TcmNt5P(tcm, r2))
            ? al_bool((!((xavA64PGet(r2, p0, p1, p2, p3, p4, p5) & 1024n) === 0n)))
            : null
        )
        : null
    );
    const k1 = (
      al_truthy(fixnump(r1))
        ? (
          al_truthy(xavA64TcmNt5P(tcm, r1))
            ? al_bool((!((xavA64PGet(r1, p0, p1, p2, p3, p4, p5) & 1024n) === 0n)))
            : null
        )
        : null
    );
    if (al_truthy(k2)) {
      return mapPut(((spOff === null) ? new Map() : spOff), 380n, o2);
    } else if (al_truthy(k1)) {
      return mapPut(((spOff === null) ? new Map() : spOff), 380n, o1);
    } else if (((!(spOff === null)) &&
      spOff.has(380n) &&
      (((spOff.get(380n) ?? null) === o1) || ((spOff.get(380n) ?? null) === o2)))) {
      return mapDel(spOff, 380n);
    } else {
      return spOff;
    }
  } else {
    return spOff;
  }
}

/** True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`). */
/** @param {bigint} c @returns {boolean} */
function xavA64SaStrBaseMarkP(c) {
  return (
    al_bool((c === -281474976720000n)) ||
    (al_bool((c === -281474976710668n)) || al_bool((xavA64XstrBaseLen(c) > 0n)))
  );
}

/** True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base). */
/** @param {bigint} c @returns {boolean} */
function xavA64SaVecBaseMarkP(c) {
  return al_or(
    xavA64SaStrBaseMarkP(c),
    () => al_or(xavA64ScloMarkP(c), () => al_bool((c === -281474976710669n)))
  );
}

/** True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`). */
/** @param {bigint} r @returns {boolean} */
function xavA64SaRegShiftedP(spOff, r) {
  return (
    al_bool((!(spOff === null))) &&
    (
      al_bool((r >= 0n)) &&
      (al_bool((r < 30n)) && al_bool((!((al_map_get_or(spOff, 395n, 0n) & xavBit(r)) === 0n))))
    )
  );
}

/** Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`). */
/** @param {bigint} b @param {boolean} flag */
function xavA64SaShSet(so, b, flag) {
  const cur = ((so === null) ? 0n : al_map_get_or(so, 395n, 0n));
  if (((!al_truthy(flag)) && (cur === 0n))) {
    return so;
  } else if (al_truthy(flag)) {
    const nv = (cur | xavBit(b));
    if ((nv === cur)) {
      return so;
    } else {
      return mapPut(((so === null) ? new Map() : so), 395n, nv);
    }
  } else {
    const nv = (cur & (xavBit(b) ^ 8589934591n));
    if ((nv === cur)) {
      return so;
    } else if ((nv === 0n)) {
      const m = mapDel(so, 395n);
      if ((al_len(m) === 0n)) {
        return null;
      } else {
        return m;
      }
    } else {
      return mapPut(so, 395n, nv);
    }
  }
}

/** Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`. */
/** @param {string} op @param {bigint} d @param {bigint} v */
function xavA64SaShAlu1(op, d, sr, v, soIn, soOut) {
  if (((d < 0n) || (d >= 30n))) {
    return soOut;
  } else if ((v === 0n)) {
    return xavA64SaShSet(soOut, d, null);
  } else if (al_eq(op, sym("mov-rr"))) {
    return xavA64SaShSet(soOut, d, (al_truthy(fixnump(sr)) ? xavA64SaRegShiftedP(soIn, sr) : null));
  } else {
    return xavA64SaShSet(soOut, d, true);
  }
}

/** Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`. */
/** @param {string} op @param {bigint} d @param {bigint} v */
function xavA64SaShAlu2(op, d, s1, s2, v, soIn, soOut) {
  if (((d < 0n) || (d >= 30n))) {
    return soOut;
  } else if ((v === 0n)) {
    return xavA64SaShSet(soOut, d, null);
  } else if (al_eq(op, sym("csel"))) {
    return xavA64SaShSet(soOut, d, al_or(
      (al_truthy(fixnump(s1)) ? xavA64SaRegShiftedP(soIn, s1) : null),
      () => (al_truthy(fixnump(s2)) ? xavA64SaRegShiftedP(soIn, s2) : null)
    ));
  } else {
    return xavA64SaShSet(soOut, d, true);
  }
}

/** Track shifted-pointer state in `so-out[395]` across `movk d imm hw`. */
/** @param {bigint} p0 @param {bigint} p1 @param {bigint} p2 @param {bigint} p3 @param {bigint} p4 @param {bigint} p5 */
function xavA64SaShMovk(d, soOut, p0, p1, p2, p3, p4, p5) {
  if ((al_truthy(fixnump(d)) &&
    (d >= 0n) &&
    (d < 30n) &&
    (!(xavA64PGet(d, p0, p1, p2, p3, p4, p5) === 0n)))) {
    return xavA64SaShSet(soOut, d, true);
  } else {
    return soOut;
  }
}

/** Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`). */
// local
/** @param {bigint} w @param {bigint} hi */
function xavA64SaShMarkSpan(so, w, hi) {
  if (((w >= hi) || (w >= 0n) || (w < -1000n))) {
    return so;
  } else {
    return xavA64SaShMarkSpan(mapPut(so, al_wrap((8000n + w)), 1n), al_wrap((w + 8n)), hi);
  }
}

/**
 * Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
 * Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
 */
/** @param {string} op @param {readonly unknown[]} ins @param {bigint} spRel @param {bigint} spm @param {bigint} tcm */
function xavA64SaShStore(op, ins, spRel, spm, tcm, soIn, soOut) {
  const sh = ((soIn === null) ? 0n : al_map_get_or(soIn, 395n, 0n));
  const fpSt = al_or(
    xavA64FpStoreOpP(op),
    () => (al_eq(op, sym("str-rd")) || (al_eq(op, sym("str-rs")) || al_eq(op, sym("str-rq"))))
  );
  const r1 = (al_truthy(fpSt) ? -1n : xavI1(ins));
  const r2 = (
    (al_eq(op, sym("stp-off")) ||
      al_eq(op, sym("stp-pre")) ||
      al_truthy((() => {
        switch (op) {
          case sym("stlxr-x"):
          case sym("stlxr-w"):
          case sym("stlxr-h"):
          case sym("stlxr-b"):
          case sym("casal-x"):
          case sym("casal-w"):
          case sym("casal-h"):
          case sym("casal-b"):
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })()))
      ? xavI2(ins)
      : -1n
  );
  const h1 = (
    al_truthy(fpSt)
      ? fpSt
      : (
        al_truthy(fixnump(r1))
          ? (al_bool((r1 >= 0n)) && (al_bool((r1 < 30n)) && al_bool((!((sh & xavBit(r1)) === 0n)))))
          : null
      )
  );
  const h2 = (
    al_truthy(fpSt)
      ? fpSt
      : (
        al_truthy(fixnump(r2))
          ? (al_bool((r2 >= 0n)) && (al_bool((r2 < 30n)) && al_bool((!((sh & xavBit(r2)) === 0n)))))
          : null
      )
  );
  if ((!(al_truthy(h1) || al_truthy(h2)))) {
    return soOut;
  } else {
    const db = xavA64DynStoreBase(ins);
    if ((db >= 0n)) {
      const di = xavA64DynIndex(ins);
      const spHit = (
        al_bool((db === 29n)) ||
        (
          al_bool((db === 31n)) ||
          (
            (al_bool((db >= 0n)) && (al_bool((db < 31n)) && al_bool((!((spm & xavBit(db)) === 0n))))) ||
            (
              al_bool((di === 29n)) ||
              (
                al_bool((di === 31n)) ||
                (al_bool((di >= 0n)) && (al_bool((di < 31n)) && al_bool((!((spm & xavBit(di)) === 0n)))))
              )
            )
          )
        )
      );
      const tcHit = (
        al_bool((db === 28n)) ||
        (
          (al_bool((db >= 0n)) && (al_bool((db < 31n)) && al_bool((!((tcm & xavBit(db)) === 0n))))) ||
          (
            al_bool((di === 28n)) ||
            (al_bool((di >= 0n)) && (al_bool((di < 31n)) && al_bool((!((tcm & xavBit(di)) === 0n)))))
          )
        )
      );
      const s1 = (al_truthy(spHit) ? xavA64SaShSet(soOut, 31n, true) : soOut);
      if (al_truthy(tcHit)) {
        return xavA64SaShSet(s1, 30n, true);
      } else {
        return s1;
      }
    } else {
      const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
      if ((!al_truthy(isSt))) {
        return soOut;
      } else {
        const hasX = (
          al_bool((base === 29n)) ||
          (
            (al_bool((base === 31n)) && al_bool((spRel <= 0n))) ||
            (al_bool((!(soIn === null))) && al_bool(soIn.has(base)))
          )
        );
        const xlo = ((base === 29n) ? lo : ((base === 31n) ? al_wrap((spRel + lo)) : (al_truthy(hasX) ? al_wrap(((soIn.get(base) ?? null) + lo)) : 0n)));
        const xhi = al_wrap((xlo + al_wrap((hi - lo))));
        const w0 = (xlo & -8n);
        if ((al_truthy(hasX) && (xlo < 0n) && (w0 >= -1000n) && (xhi <= 0n))) {
          const s0 = xavA64SaShSet(soOut, 32n, true);
          if (((!al_truthy(fpSt)) &&
            (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-pre"))) &&
            ((xlo & 7n) === 0n))) {
            const s1 = (al_truthy(h1) ? mapPut(s0, al_wrap((8000n + xlo)), 1n) : s0);
            if ((al_truthy(h2) && (al_wrap((xlo + 8n)) < 0n))) {
              return mapPut(s1, al_wrap((8008n + xlo)), 1n);
            } else {
              return s1;
            }
          } else {
            const s1 = xavA64SaShMarkSpan(s0, w0, xhi);
            if (((xlo & 7n) === 0n)) {
              return s1;
            } else {
              return mapPut(s1, al_wrap((8000n + xlo)), 1n);
            }
          }
        } else if ((al_truthy(hasX) ||
          (base === 31n) ||
          ((base >= 0n) && (base < 31n) && (!((spm & xavBit(base)) === 0n))))) {
          return xavA64SaShSet(soOut, 31n, true);
        } else if (((base === 28n) || ((base >= 0n) && (base < 31n) && (!((tcm & xavBit(base)) === 0n))))) {
          return xavA64SaShSet(soOut, 30n, true);
        } else {
          return soOut;
        }
      }
    }
  }
}

/** Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero. */
// local
/** @param {bigint} w30 @param {readonly unknown[]} nv */
function xavA64SaShGenLoop(w30, nv, so) {
  if ((w30 === 0n)) {
    return so;
  } else {
    const r = xavA64FirstBit(w30, 0n);
    const v = xavA64PGet(
      r,
      al_at(nv, 0n),
      al_at(nv, 1n),
      al_at(nv, 2n),
      al_at(nv, 3n),
      al_at(nv, 4n),
      al_at(nv, 5n)
    );
    return xavA64SaShGenLoop((w30 & al_wrap((w30 - 1n))), nv, ((v === 0n) ? so : xavA64SaShSet(so, r, true)));
  }
}

/** Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`. */
/** @param {string} op @param {readonly unknown[]} ins @param {readonly unknown[]} imap @param {bigint} i @param {boolean} isRo @param {bigint} spRel @param {readonly unknown[]} nv @param {bigint} st1 @param {bigint} tr1 @param {bigint} pk @param {bigint} vb0 @param {bigint} x0k @param {readonly unknown[]} acc */
function xavA64SaBlkGenPost(op, ins, imap, i, isRo, spOff, spRel, nv, st1, tr1, pk, vb0, x0k, acc) {
  const stM = ((st1 & 1023n) | (((st1 & 2048n) === 0n) ? 0n : 512n));
  const trM = (((st1 & 2048n) === 0n) ? tr1 : (tr1 | 4294967296n));
  const acc0a = ((pk === 2n) ? xavA64SaOcRecord(acc, 1n, vb0) : acc);
  const acc0 = ((stM === 0n) ? acc0a : mapPut(acc0a, 5n, (al_at(acc0a, 5n) | stM)));
  const acc1 = ((trM === 0n) ? acc0 : mapPut(acc0, 7n, xavA64SaTrOr(al_at(acc0, 7n), trM)));
  const so0 = xavA64SaStepU8idx(op, ins, spOff, (al_truthy(isRo) ? xavA64SaStepRoUbnd(op, ins, imap, i, spOff, al_at(nv, 15n)) : al_at(nv, 15n)));
  const so1 = xavA64SaShGeneric(op, ins, spRel, al_at(nv, 9n), al_at(nv, 10n), spOff, so0, nv);
  const xk1 = (((xavA64GprWriteMask(ins) & 1n) === 0n) ? x0k : -281474976710657n);
  return [so1, acc1, xk1];
}

/** Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.). */
/** @param {string} op @param {readonly unknown[]} ins @param {bigint} spRel @param {bigint} spm @param {bigint} tcm @param {readonly unknown[]} nv */
function xavA64SaShGeneric(op, ins, spRel, spm, tcm, soIn, soOut, nv) {
  const s1 = xavA64SaShStore(op, ins, spRel, spm, tcm, soIn, soOut);
  const w30 = (xavA64GprWriteMask(ins) & 1073741823n);
  if ((w30 === 0n)) {
    return s1;
  } else {
    return xavA64SaShGenLoop(w30, nv, s1);
  }
}

/** Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks). */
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
 * Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
 * per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
 * and heap loads always mark `d` shifted.
 */
/** @param {bigint} off @param {bigint} v @param {bigint} spRel @param {bigint} spm @param {bigint} tcm */
function xavA64SaShLoadMem(d, rb, off, v, spRel, spm, tcm, soIn, soOut) {
  if (((!al_truthy(fixnump(d))) || (d < 0n) || (d >= 30n) || (v === 0n))) {
    return soOut;
  } else {
    const sh = ((soIn === null) ? 0n : al_map_get_or(soIn, 395n, 0n));
    const hasX = (
      al_equal(rb, 29n)
        ? true
        : (
          (al_equal(rb, 31n) && (spRel <= 0n))
            ? true
            : ((!(soIn === null)) ? (al_truthy(fixnump(rb)) ? al_bool(soIn.has(rb)) : null) : null)
        )
    );
    if (al_truthy(hasX)) {
      const xlo = (al_equal(rb, 29n) ? off : (al_equal(rb, 31n) ? al_wrap((spRel + off)) : al_wrap(((soIn.get(rb) ?? null) + off))));
      const w0 = (xlo & -8n);
      if (((!((sh & 2147483648n) === 0n)) ||
        ((!(soIn === null)) &&
          (((xlo < 0n) && (xlo >= -1000n) && soIn.has(al_wrap((8000n + xlo)))) ||
            ((w0 < 0n) && (w0 >= -1000n) && soIn.has(al_wrap((8000n + w0)))) ||
            ((!((xlo & 7n) === 0n)) &&
              (al_wrap((w0 + 8n)) < 0n) &&
              (al_wrap((w0 + 8n)) >= -1000n) &&
              soIn.has(al_wrap((8008n + w0)))))))) {
        return xavA64SaShSet(soOut, d, true);
      } else {
        return soOut;
      }
    } else if ((al_equal(rb, 31n) ||
      (al_truthy(fixnump(rb)) && (rb >= 0n) && (rb < 31n) && (!((spm & xavBit(rb)) === 0n))))) {
      if ((!((sh & 6442450944n) === 0n))) {
        return xavA64SaShSet(soOut, d, true);
      } else {
        return soOut;
      }
    } else if ((al_equal(rb, 28n) ||
      (al_truthy(fixnump(rb)) && (rb >= 0n) && (rb < 31n) && (!((tcm & xavBit(rb)) === 0n))))) {
      if ((!((sh & 1073741824n) === 0n))) {
        return xavA64SaShSet(soOut, d, true);
      } else {
        return soOut;
      }
    } else {
      return xavA64SaShSet(soOut, d, true);
    }
  }
}

/** Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance. */
// local
/** @param {bigint} r @param {bigint} retM @param {bigint} sh @param {bigint} p0 @param {bigint} p1 @param {bigint} acc @returns {bigint} */
function xavA64SaRetShLoop(r, retM, sh, p0, p1, acc) {
  if ((r >= 8n)) {
    return acc;
  } else {
    const rb = xavBit(r);
    const hit = (
      al_bool((!((retM & rb) === 0n))) &&
      (al_bool((!((sh & rb) === 0n))) && al_bool((!(xavA64PGet(r, p0, p1, 0n, 0n, 0n, 0n) === 0n))))
    );
    return xavA64SaRetShLoop(al_wrap((r + 1n)), retM, sh, p0, p1, (al_truthy(hit) ? (acc | rb) : acc));
  }
}

/** Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction. */
/** @param {bigint} p0 @param {bigint} p1 @param {bigint} retM @returns {bigint} */
function xavA64SaRetShBits(p0, p1, tc, spOff, retM) {
  const sh = ((spOff === null) ? 0n : al_map_get_or(spOff, 395n, 0n));
  if ((sh === 0n)) {
    return 0n;
  } else {
    const g = xavA64SaRetShLoop(0n, retM, sh, p0, p1, 0n);
    const tcb = (((!((sh & 1073741824n) === 0n)) && (!(xavA64SaTcOut(tc) === 0n))) ? 256n : 0n);
    return al_wrap(((g | tcb) << 40n));
  }
}

/** OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`). */
/** @param {readonly unknown[]} acc @param {bigint} bits @returns {readonly unknown[]} */
function xavA64SaAccSh(acc, bits) {
  if ((bits === 0n)) {
    return acc;
  } else {
    return mapPut(acc, 8n, (al_at(acc, 8n) | bits));
  }
}

/** Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input. */
// local
/** @param {bigint} r @param {bigint} rsh @param {bigint} shIn @param {bigint} g0 @param {bigint} g1 @param {bigint} np0 @param {bigint} np1 @param {bigint} acc @returns {bigint} */
function xavA64SaCallRetShLoop(r, rsh, shIn, g0, g1, np0, np1, acc) {
  if ((r >= 8n)) {
    return acc;
  } else {
    const rb = xavBit(r);
    const npr = xavA64PGet(r, np0, np1, 0n, 0n, 0n, 0n);
    const hit = (
      (!(npr === 0n))
        ? (
          (!((rsh & rb) === 0n))
            ? true
            : (() => {
              const dep = (
                (r < 5n)
                  ? ((g0 >> (al_wrap((r * 10n)) & 63n)) & 1023n)
                  : ((g1 >> (al_wrap((al_wrap((r - 5n)) * 10n)) & 63n)) & 1023n)
              );
              return al_bool((!((dep & shIn) === 0n)));
            })()
        )
        : null
    );
    return xavA64SaCallRetShLoop(al_wrap((r + 1n)), rsh, shIn, g0, g1, np0, np1, (al_truthy(hit) ? (acc | rb) : acc));
  }
}

/** Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call. */
/** @param {bigint} rtPm @param {bigint} np0 @param {bigint} np1 @returns {bigint} */
function xavA64SaCallRetSh(sv, rtPm, spOff, np0, np1, ntc) {
  if ((!vecp(sv))) {
    if (((!(rtPm === 0n)) && (!((np0 & 4095n) === 0n)))) {
      return 1n;
    } else {
      return 0n;
    }
  } else {
    const sh0 = ((spOff === null) ? 0n : al_map_get_or(spOff, 395n, 0n));
    const shIn = ((sh0 & 255n) | (((sh0 & 1073741824n) === 0n) ? 0n : 768n));
    const rsh = ((al_len(sv) >= 9n) ? ((al_at(sv, 8n) >> 40n) & 511n) : 0n);
    if (((rsh === 0n) && (shIn === 0n))) {
      return 0n;
    } else {
      const g = xavA64SaCallRetShLoop(0n, rsh, shIn, al_at(sv, 1n), al_at(sv, 2n), np0, np1, 0n);
      const tcoDep = ((al_at(sv, 5n) >> 10n) & 1023n);
      const tcb = (
        ((!(xavA64SaTcOut(ntc) === 0n)) && ((!((rsh & 256n) === 0n)) || (!((tcoDep & shIn) === 0n))))
          ? 256n
          : 0n
      );
      return (g | tcb);
    }
  }
}

/** Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30). */
/** @param {bigint} outSh */
function xavA64SaShApplyCall(so, outSh) {
  if ((outSh === 0n)) {
    return so;
  } else {
    const m = ((outSh & 255n) | (((outSh & 256n) === 0n) ? 0n : 1073741824n));
    const cur = ((so === null) ? 0n : al_map_get_or(so, 395n, 0n));
    const nv = (cur | m);
    if ((nv === cur)) {
      return so;
    } else {
      return mapPut(((so === null) ? new Map() : so), 395n, nv);
    }
  }
}

/**
 * Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
 * Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
 */
/** @param {string} op @param {bigint} off @param {bigint} v0 @param {XaiStrIntMap} xlens @param {bigint} spm @param {bigint} tcm @param {readonly unknown[]} imap @param {bigint} idx @returns {bigint} */
function xavA64SaStrLenLdK(op, off, rb, v0, xlens, spm, tcm, spOff, imap, idx) {
  if ((!(al_eq(op, sym("ldur-x")) &&
    al_truthy(fixnump(rb)) &&
    (rb >= 0n) &&
    (rb < 28n) &&
    (((spm | tcm) & xavBit(rb)) === 0n) &&
    ((spOff === null) || (!spOff.has(rb))) &&
    (!(al_truthy(xavA64SaRegShiftedP(spOff, rb))))))) {
    return 0n;
  } else {
    const genP = al_bool((!((v0 & 1024n) === 0n)));
    const bc = ((spOff === null) ? 0n : al_map_get_or(spOff, al_wrap((300n + rb)), 0n));
    if (((off === 6n) &&
      (al_len(xlens) > 0n) &&
      ((!al_truthy(genP)) || al_truthy(xavA64SaStrBaseMarkP(bc))))) {
      return 1n;
    } else if (((off === 3n) &&
      (idx > 5n) &&
      al_truthy(xavA64SaVecLenGuardP(
        imap,
        al_wrap((idx - 1n)),
        ((al_wrap((idx - 24n)) > 0n) ? al_wrap((idx - 24n)) : 0n),
        rb,
        null
      )) &&
      ((!al_truthy(genP)) || al_truthy(xavA64SaVecBaseMarkP(bc))))) {
      return 2n;
    } else {
      return 0n;
    }
  }
}

/** Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`. */
/** @param {readonly unknown[]} acc @param {bigint} ocK @param {bigint} v0 @returns {readonly unknown[]} */
function xavA64SaOcRecord(acc, ocK, v0) {
  const p = (v0 & 1023n);
  if (((ocK === 0n) || (p === 0n))) {
    return acc;
  } else {
    const bits = ((ocK === 1n) ? p : al_wrap((p << 10n)));
    return mapPut(acc, 8n, (al_at(acc, 8n) | bits));
  }
}

/** Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7). */
/** @param {bigint} w0 @param {bigint} w1 @returns {bigint} */
function xavA64SaSumP10Union(w0, w1) {
  const a = ((w0 & 1023n) | (((w0 >> 10n) & 1023n) | (((w0 >> 20n) & 1023n) | (((w0 >> 30n) & 1023n) | ((w0 >> 40n) & 1023n)))));
  const b = ((w1 & 1023n) | (((w1 >> 10n) & 1023n) | ((w1 >> 20n) & 1023n)));
  return (a | b);
}

/** Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return. */
/** @param {readonly unknown[]} res @param {readonly unknown[]} rno @returns {readonly unknown[]} */
function xavA64SaFinalizeOc(res, rno) {
  const oc0 = al_at(res, 8n);
  const ocS = (oc0 & 1023n);
  const ocV = ((oc0 >> 10n) & 1023n);
  const ocAll = (ocS | ocV);
  const rsh = (oc0 & 561850441793536n);
  const ocWr = ((al_at(rno, 5n) & 1023n) & ocAll);
  const retG = xavA64SaSumP10Union(al_at(rno, 1n), al_at(rno, 2n));
  const retF = (xavA64SaSumP10Union(al_at(rno, 3n), al_at(rno, 4n)) | ((al_at(rno, 5n) >> 20n) & 1023n));
  const retTc = ((al_at(rno, 5n) >> 10n) & 1023n);
  const ocRet = ((retG | (retF | retTc)) & ocAll);
  const keep = (ocWr | ocRet);
  const rfp = (((retF & ocAll) === 0n) ? 0n : 562949953421312n);
  const rtc = (((retTc & ocAll) === 0n) ? 0n : 1125899906842624n);
  const oc1 = ((ocS & keep) | (al_wrap(((ocV & keep) << 10n)) | (al_wrap((ocWr << 20n)) | (al_wrap((ocRet << 30n)) | (rsh | (rfp | rtc))))));
  if ((oc1 === oc0)) {
    return res;
  } else {
    return mapPut(res, 8n, oc1);
  }
}

/** Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`. */
// local
/** @param {bigint} k @param {bigint} ocS @param {bigint} ocV @param {bigint} ocWr @param {bigint} ocRet @param {bigint} p0 @param {bigint} p1 @param {boolean} noOc @param {bigint} bwr @param {bigint} bret @param {bigint} ns @param {bigint} nv @returns {[bigint, bigint, bigint, bigint]} */
function xavA64SaCallOcLoop(k, ocS, ocV, ocWr, ocRet, p0, p1, spOff, noOc, bwr, bret, ns, nv) {
  if ((k >= 8n)) {
    return [bwr, bret, ns, nv];
  } else {
    const kb = xavBit(k);
    const inS = al_bool((!((ocS & kb) === 0n)));
    const inV = al_bool((!((ocV & kb) === 0n)));
    const inWr = al_bool((!((ocWr & kb) === 0n)));
    const inRet = al_bool((!((ocRet & kb) === 0n)));
    if ((!((al_truthy(inS) || al_truthy(inV)) && (al_truthy(inWr) || al_truthy(inRet))))) {
      return xavA64SaCallOcLoop(al_wrap((k + 1n)), ocS, ocV, ocWr, ocRet, p0, p1, spOff, noOc, bwr, bret, ns, nv);
    } else {
      const pk = xavA64PGet(k, p0, p1, 0n, 0n, 0n, 0n);
      const p10 = (pk & 1023n);
      const genP = al_bool((!((pk & 1024n) === 0n)));
      const ck = ((spOff === null) ? 0n : al_map_get_or(spOff, al_wrap((300n + k)), 0n));
      const genBad = (
        al_truthy(genP)
          ? al_or(
            (al_truthy(inS) ? al_bool((!al_truthy(xavA64SaStrBaseMarkP(ck)))) : null),
            () => (al_truthy(inV) ? al_bool((!al_truthy(xavA64SaVecBaseMarkP(ck)))) : null)
          )
          : null
      );
      const shP = ((!(p10 === 0n)) ? (al_truthy(noOc) ? noOc : xavA64SaRegShiftedP(spOff, k)) : null);
      const bk = ((al_truthy(genBad) ? 1024n : 0n) | (al_truthy(shP) ? p10 : 0n));
      const bwr1 = (al_truthy(inWr) ? (bwr | (bk & 1023n)) : bwr);
      const bret1 = (al_truthy(inRet) ? (bret | bk) : bret);
      const ns1 = (((!al_truthy(noOc)) && al_truthy(inS) && (!al_truthy(shP))) ? (ns | p10) : ns);
      const nv1 = (((!al_truthy(noOc)) && al_truthy(inV) && (!al_truthy(shP))) ? (nv | p10) : nv);
      return xavA64SaCallOcLoop(al_wrap((k + 1n)), ocS, ocV, ocWr, ocRet, p0, p1, spOff, noOc, bwr1, bret1, ns1, nv1);
    }
  }
}

/** Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`. */
/** @param {bigint} p0 @param {bigint} p1 @param {bigint} fp0 @param {bigint} fp1 @param {bigint} fph @param {bigint} np0 @param {bigint} np1 @param {bigint} nfp0 @param {bigint} nfp1 @param {boolean} noOc @param {readonly unknown[]} acc @returns {[bigint, bigint, bigint, bigint, ([XaiIntIntMap, bigint] | null), readonly unknown[]]} */
function xavA64SaCallOc(sv, p0, p1, fp0, fp1, fph, tc, spOff, np0, np1, nfp0, nfp1, ntc, noOc, acc) {
  if ((!(vecp(sv) && (al_len(sv) >= 9n) && (!((al_at(sv, 8n) & 1048575n) === 0n))))) {
    return [np0, np1, nfp0, nfp1, ntc, acc];
  } else {
    const oc = al_at(sv, 8n);
    const ocS = (oc & 1023n);
    const ocV = ((oc >> 10n) & 1023n);
    const ocWr = ((oc >> 20n) & 1023n);
    const ocRet = ((oc >> 30n) & 1023n);
    const ocEff = (ocWr | ocRet);
    if ((ocEff === 0n)) {
      return [np0, np1, nfp0, nfp1, ntc, acc];
    } else {
      const [bwr0, bret0, ns0, nv0] = xavA64SaCallOcLoop(0n, ocS, ocV, ocWr, ocRet, p0, p1, spOff, noOc, 0n, 0n, 0n, 0n);
      const fpIn = (
        ((!((ocEff & 256n) === 0n)) && ((!(fp0 === 0n)) || (!(fp1 === 0n)) || (!(fph === 0n))))
          ? xavA64FpCallerUnion(fp0, fp1, fph)
          : 0n
      );
      const tcIn = ((!((ocEff & 512n) === 0n)) ? xavA64SaTcOut(tc) : 0n);
      const tcP10 = (tcIn & 1023n);
      const tcSh = (
        (!(tcP10 === 0n))
          ? (
            al_truthy(noOc)
              ? noOc
              : (
                al_bool((!(spOff === null))) &&
                al_bool((!((al_map_get_or(spOff, 395n, 0n) & 1073741824n) === 0n)))
              )
          )
          : null
      );
      const tcBad = ((tcIn & 1024n) | (al_truthy(tcSh) ? tcP10 : 0n));
      const ns = (((!al_truthy(noOc)) && (!al_truthy(tcSh)) && (!((ocS & 512n) === 0n))) ? (ns0 | tcP10) : ns0);
      const nv = (((!al_truthy(noOc)) && (!al_truthy(tcSh)) && (!((ocV & 512n) === 0n))) ? (nv0 | tcP10) : nv0);
      const bwr = (bwr0 | ((((ocWr & 256n) === 0n) ? 0n : (fpIn & 1023n)) | (((ocWr & 512n) === 0n) ? 0n : (tcBad & 1023n))));
      const bret = (bret0 | ((((ocRet & 256n) === 0n) ? 0n : fpIn) | (((ocRet & 512n) === 0n) ? 0n : tcBad)));
      const p5 = (
        (bret === 0n)
          ? 0n
          : (bret | (al_wrap((bret << 12n)) | (al_wrap((bret << 24n)) | (al_wrap((bret << 36n)) | al_wrap((bret << 48n))))))
      );
      const p3 = ((bret === 0n) ? 0n : (bret | (al_wrap((bret << 12n)) | al_wrap((bret << 24n)))));
      const t0 = ((bret === 0n) ? np0 : (np0 | p5));
      const t1 = ((bret === 0n) ? np1 : (np1 | p3));
      const tfp0 = (((!(bret === 0n)) && (!((oc & 562949953421312n) === 0n))) ? (nfp0 | p5) : nfp0);
      const tfp1 = (((!(bret === 0n)) && (!((oc & 562949953421312n) === 0n))) ? (nfp1 | p3) : nfp1);
      const ttc = (((!(bret === 0n)) && (!((oc & 1125899906842624n) === 0n))) ? xavA64SaTcOrUnk(ntc, bret) : ntc);
      const acc0 = ((bwr === 0n) ? acc : mapPut(acc, 5n, (al_at(acc, 5n) | bwr)));
      const noc = (al_truthy(noOc) ? 0n : (ns | al_wrap((nv << 10n))));
      const acc1 = ((noc === 0n) ? acc0 : mapPut(acc0, 8n, (al_at(acc0, 8n) | noc)));
      return [t0, t1, tfp0, tfp1, ttc, acc1];
    }
  }
}

/** Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass. */
// local
/** @param {bigint} k @param {bigint} sa8 @param {bigint} ocS @param {bigint} ocV @param {XaiIntIntMap} consts @param {bigint} bad @returns {bigint} */
function xavA64SaOcBadLoop(k, sa8, ocS, ocV, consts, bad) {
  if ((k >= 8n)) {
    return bad;
  } else {
    const kb = xavBit(k);
    if (((sa8 & kb) === 0n)) {
      return xavA64SaOcBadLoop(al_wrap((k + 1n)), sa8, ocS, ocV, consts, bad);
    } else {
      const ck = al_map_get_or(consts, k, 0n);
      const fail = (
        (al_bool((!((ocS & kb) === 0n))) && al_bool((!al_truthy(xavA64SaStrBaseMarkP(ck))))) ||
        (al_bool((!((ocV & kb) === 0n))) && al_bool((!al_truthy(xavA64SaVecBaseMarkP(ck)))))
      );
      return xavA64SaOcBadLoop(al_wrap((k + 1n)), sa8, ocS, ocV, consts, (al_truthy(fail) ? (bad | kb) : bad));
    }
  }
}

/** Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`). */
/** @param {readonly unknown[]} st @param {bigint} sa8 @param {bigint} fsa @param {bigint} tcin @returns {bigint} */
function xavA64SaOcBadMask(sv, st, sa8, fsa, tcin) {
  if ((!(vecp(sv) && (al_len(sv) >= 9n) && (!((al_at(sv, 8n) & 1048575n) === 0n))))) {
    return 0n;
  } else {
    const oc = al_at(sv, 8n);
    const ocS = (oc & 1023n);
    const ocV = ((oc >> 10n) & 1023n);
    const ocAll = (ocS | ocV);
    const b0 = xavA64SaOcBadLoop(0n, sa8, ocS, ocV, al_at(st, 13n), 0n);
    const b1 = (((!(fsa === 0n)) && (!((ocAll & 256n) === 0n))) ? (b0 | 256n) : b0);
    if (((!(tcin === 0n)) && (!((ocAll & 512n) === 0n)))) {
      return (b1 | 512n);
    } else {
      return b1;
    }
  }
}

/** Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`. */
/** @param {readonly unknown[]} st @param {bigint} sa8 @param {bigint} fsa @param {bigint} tcinOc @param {bigint} hit0 @returns {bigint} */
function xavA64SaOcHit(sv, st, sa8, fsa, tcinOc, hit0) {
  if ((!(hit0 === 0n))) {
    return hit0;
  } else {
    const ocW = ((vecp(sv) && (al_len(sv) >= 9n)) ? ((al_at(sv, 8n) >> 20n) & 1023n) : 0n);
    if ((ocW === 0n)) {
      return 0n;
    } else {
      return (xavA64SaOcBadMask(sv, st, sa8, fsa, tcinOc) & ocW);
    }
  }
}

/** Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`. */
/** @param {readonly unknown[]} st @param {bigint} sa8 @param {bigint} fsa @param {bigint} tcin @param {bigint} pack @returns {bigint} */
function xavA64SaOcPack(sv, st, sa8, fsa, tcin, pack) {
  if ((!(vecp(sv) && (al_len(sv) >= 9n)))) {
    return pack;
  } else {
    const oc = al_at(sv, 8n);
    const ocRet = ((oc >> 30n) & 1023n);
    if ((ocRet === 0n)) {
      return pack;
    } else {
      const tcin1 = (((!((ocRet & 512n) === 0n)) && al_truthy(xavA64TcfHasSaP(al_at(st, 24n)))) ? 512n : tcin);
      if (((xavA64SaOcBadMask(sv, st, sa8, fsa, tcin1) & ocRet) === 0n)) {
        return pack;
      } else {
        const fpB = (((oc & 562949953421312n) === 0n) ? 0n : al_wrap((4294902015n << 8n)));
        const tcB = (((oc & 1125899906842624n) === 0n) ? 0n : 1099511627776n);
        return ((pack & 1152914907537080319n) | (255n | (fpB | tcB)));
      }
    }
  }
}

/** Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store. */
/** @param {readonly unknown[]} nv @returns {bigint} */
function xavA64SaOcAtakenStin(nv) {
  if ((al_len(nv) >= 9n)) {
    return ((al_at(nv, 8n) >> 20n) & 1023n);
  } else {
    return 0n;
  }
}

/**
 * Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
 * whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
 */
// local
/** @param {bigint} m @param {bigint} saa @param {bigint} sab @param {XaiIntIntMap} ca @param {XaiIntIntMap} cb @param {XaiIntIntMap} acc @returns {XaiIntIntMap} */
function xavA64MergeOcLoop(m, saa, sab, ca, cb, acc) {
  if ((m === 0n)) {
    return acc;
  } else {
    const r = xavA64FirstBit(m, 0n);
    const m1 = (m & al_wrap((m - 1n)));
    if (acc.has(r)) {
      return xavA64MergeOcLoop(m1, saa, sab, ca, cb, acc);
    } else {
      const rb = xavBit(r);
      const ac = al_bool(((saa & rb) === 0n));
      const bc = al_bool(((sab & rb) === 0n));
      const va = al_map_get_or(ca, r, 0n);
      const vb = al_map_get_or(cb, r, 0n);
      const nv = (((al_truthy(ac) || al_truthy(xavA64SaStrBaseMarkP(va))) &&
        (al_truthy(bc) || al_truthy(xavA64SaStrBaseMarkP(vb)))) ? -281474976720000n : (((al_truthy(ac) || al_truthy(xavA64SaVecBaseMarkP(va))) &&
        (al_truthy(bc) || al_truthy(xavA64SaVecBaseMarkP(vb)))) ? -281474976710669n : 0n));
      return xavA64MergeOcLoop(m1, saa, sab, ca, cb, ((nv === 0n) ? acc : mapPut(acc, r, nv)));
    }
  }
}

/** Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers. */
/** @param {XaiIntIntMap} c @param {XaiIntIntMap} ca @param {XaiIntIntMap} cb @param {bigint} saA @param {bigint} saB @returns {XaiIntIntMap} */
function xavA64MergeOcConsts(c, ca, cb, saA, saB) {
  const saa = ((saA & 1073741823n) | (saA >> 30n));
  const sab = ((saB & 1073741823n) | (saB >> 30n));
  const m = (saa | sab);
  if ((m === 0n)) {
    return c;
  } else {
    return xavA64MergeOcLoop(m, saa, sab, ca, cb, c);
  }
}

/** Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return. */
/** @param {readonly unknown[]} nv @returns {bigint} */
function xavA64SaOcAtakenGen(nv) {
  const oc = ((al_len(nv) >= 9n) ? al_at(nv, 8n) : 0n);
  const ocRet = ((oc >> 30n) & 1023n);
  if ((ocRet === 0n)) {
    return 0n;
  } else {
    return (255n | ((((oc & 562949953421312n) === 0n) ? 0n : al_wrap((4294902015n << 8n))) | (((oc & 1125899906842624n) === 0n) ? 0n : 1099511627776n)));
  }
}

/** Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`. */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} didx */
function xavA64BcsBceFindLbl(imap, j, lim, didx) {
  if ((j < lim)) {
    return [-1n, null];
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      return [j, xavI1(ins)];
    } else if (al_truthy((() => {
      switch (op) {
        case sym("bl"):
        case sym("blr"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return [-1n, null];
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(didx)) === 0n))) {
      return [-1n, null];
    } else {
      return xavA64BcsBceFindLbl(imap, al_wrap((j - 1n)), lim, didx);
    }
  }
}

/**
 * True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
 * (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @returns {boolean} */
function xavA64BcsFrameEscP(imap, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const vrm = xavA64GprValReadMask(ins);
    if (((vrm & 2684354560n) === 0n)) {
      return xavA64BcsFrameEscP(imap, al_wrap((i + 1n)), n);
    } else {
      const safe = (
        (al_eq(op, sym("stp-pre")) &&
          al_equal(xavI1(ins), 29n) &&
          al_equal(xavI2(ins), 30n) &&
          al_equal(xavI3(ins), 31n) &&
          (al_wrap((i + 1n)) < n) &&
          al_equal(al_at(imap, al_wrap((i + 1n))), [sym("mov-rr"), 29n, 31n]))
          ? true
          : (
            al_equal(ins, [sym("mov-rr"), 29n, 31n])
              ? true
              : (
                al_equal(ins, [sym("mov-rr"), 31n, 29n])
                  ? true
                  : al_or(
                    (
                      al_truthy((() => {
                        switch (op) {
                          case sym("add-i"):
                          case sym("sub-i"):
                          case sym("add-i12"):
                          case sym("sub-i12"):
                          {
                            return true;
                          }
                          default:
                          {
                            return null;
                          }
                        }
                      })())
                        ? (al_equal(xavI1(ins), 31n) && al_equal(xavI2(ins), 31n))
                        : null
                    ),
                    () => al_or(
                      (() => {
                        switch (op) {
                          case sym("cmp-r"):
                          case sym("cmp-sp"):
                          case sym("cmp-i"):
                          case sym("cmp-i12"):
                          case sym("cmn-i"):
                          case sym("cmn-i12"):
                          case sym("ccmp-i"):
                          case sym("tst-r"):
                          case sym("tst-r-lsl"):
                          case sym("tst-r-lsr"):
                          case sym("tst-r-asr"):
                          case sym("tst-bm"):
                          case sym("tst-bm0"):
                          {
                            return true;
                          }
                          default:
                          {
                            return null;
                          }
                        }
                      })(),
                      () => (
                        al_eq(op, sym("mov-rr"))
                          ? (
                            al_equal(xavI2(ins), 31n)
                              ? (
                                (al_wrap((i + 1n)) < n)
                                  ? (
                                    al_eq(head(al_at(imap, al_wrap((i + 1n)))), sym("bl"))
                                      ? xavA64TrapLblP(xavI1(al_at(imap, al_wrap((i + 1n)))))
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                    )
                  )
              )
          )
      );
      if (al_truthy(safe)) {
        return xavA64BcsFrameEscP(imap, al_wrap((i + 1n)), n);
      } else {
        return true;
      }
    }
  }
}

/** True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store). */
// local
/** @param {readonly unknown[]} ins @param {bigint} off @returns {boolean} */
function xavA64BcsSlotClobP(ins, off) {
  if ((!((xavA64GprWriteMask(ins) & 536870912n) === 0n))) {
    return true;
  } else {
    const db = xavA64DynStoreBase(ins);
    if ((db >= 0n)) {
      return (al_bool((db === 29n)) || al_bool((db === 31n)));
    } else {
      const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
      return (
        al_truthy(isSt)
          ? (
            al_bool((base === 31n)) ||
            (al_bool((base === 29n)) && (al_bool((lo < al_wrap((off + 8n)))) && al_bool((hi > off))))
          )
          : null
      );
    }
  }
}

/** True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`). */
// local
/** @param {readonly unknown[]} ins @param {bigint} rstr @param {bigint} ssl @returns {boolean} */
function xavA64BcsBceRstrOkP(ins, rstr, ssl) {
  const op = head(ins);
  return (
    (!(al_eq(op, sym("br"))))
      ? (
        (!(al_eq(op, sym("blr"))))
          ? (
            (ssl < 0n)
              ? al_bool((!(al_truthy(xavA64BcsSlotClobP(ins, ssl)))))
              : al_bool(((xavA64GprWriteMask(ins) & xavBit(rstr)) === 0n))
          )
          : null
      )
      : null
  );
}

/** True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`. */
// local
/** @param {bigint} p @param {readonly unknown[]} ranges @returns {boolean} */
function xavA64BcsBceInRangesP(p, ranges) {
  if ((ranges === null)) {
    return null;
  } else if (((p >= head(head(ranges))) && (p < tail(head(ranges))))) {
    return true;
  } else {
    return xavA64BcsBceInRangesP(p, tail(ranges));
  }
}

/** Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry). */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {readonly unknown[]} ranges @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @returns {boolean} */
function xavA64BcsBceLblClosedP(imap, i, n, lbl, ranges, l2b, indBlks) {
  if (((i === 0n) && al_truthy(xavA64BcsIndHitP(imap, al_str(xavLblKey(lbl)), l2b, indBlks)))) {
    return null;
  } else if ((i >= n)) {
    return true;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const tg = (() => {
      switch (op) {
        case sym("b"):
        case sym("b-far"):
        {
          return xavI1(ins);
        }
        case sym("bcond"):
        case sym("bcond-far"):
        case sym("cbz"):
        case sym("cbz-far"):
        case sym("cbnz"):
        case sym("cbnz-far"):
        {
          return xavI2(ins);
        }
        case sym("tbz"):
        case sym("tbz-far"):
        case sym("tbnz"):
        case sym("tbnz-far"):
        {
          return xavI3(ins);
        }
        default:
        {
          return null;
        }
      }
    })();
    if (((!(tg === null)) && al_equal(tg, lbl) && (!(al_truthy(xavA64BcsBceInRangesP(i, ranges)))))) {
      return null;
    } else {
      return xavA64BcsBceLblClosedP(imap, al_wrap((i + 1n)), n, lbl, ranges, l2b, indBlks);
    }
  }
}

/**
 * Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
 * call, branch, or intervening write to `rstr` or `oreg`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} rstr @param {bigint} oreg @returns {boolean} */
function xavA64BcsBceMovOregP(imap, j, lim, rstr, oreg) {
  if ((j < lim)) {
    return null;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if (al_equal(ins, [sym("mov-rr"), rstr, oreg])) {
      return true;
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("bl"):
        case sym("blr"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return null;
    } else if ((!((xavA64GprWriteMask(ins) & (xavBit(rstr) | xavBit(oreg))) === 0n))) {
      return null;
    } else {
      return xavA64BcsBceMovOregP(imap, al_wrap((j - 1n)), lim, rstr, oreg);
    }
  }
}

/**
 * Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
 * `[x29 + off]`, returning the save index or `-1`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} ivT @param {bigint} off @param {bigint} rstr @param {bigint} ssl @returns {bigint} */
function xavA64BcsBceFindSave(imap, j, lim, ivT, off, rstr, ssl) {
  if ((j < lim)) {
    return -1n;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if ((!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
      return -1n;
    } else if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
      al_equal(xavI2(ins), 29n) &&
      al_equal(xavI3(ins), off))) {
      if (al_equal(xavI1(ins), ivT)) {
        return j;
      } else {
        return -1n;
      }
    } else if ((al_eq(op, sym("stp-off")) && al_equal(xavI3(ins), 29n) && al_truthy(fixnump(xavI4(ins))))) {
      const o0 = al_wrap((8n * xavI4(ins)));
      if ((o0 === off)) {
        if (al_equal(xavI1(ins), ivT)) {
          return j;
        } else {
          return -1n;
        }
      } else if ((al_wrap((o0 + 8n)) === off)) {
        if (al_equal(xavI2(ins), ivT)) {
          return j;
        } else {
          return -1n;
        }
      } else {
        return xavA64BcsBceFindSave(imap, al_wrap((j - 1n)), lim, ivT, off, rstr, ssl);
      }
    } else if (al_truthy(xavA64BcsSlotClobP(ins, off))) {
      return -1n;
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return -1n;
    } else {
      return xavA64BcsBceFindSave(imap, al_wrap((j - 1n)), lim, ivT, off, rstr, ssl);
    }
  }
}

/**
 * Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
 * fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} ivT @param {bigint} rstr @param {bigint} ssl @param {boolean} fesc @returns {bigint} */
function xavA64BcsBceColdPrefix(imap, j, lim, ivT, rstr, ssl, fesc) {
  if ((j < lim)) {
    return -1n;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      if (((j >= 1n) &&
        al_truthy((() => {
          switch (head(al_at(imap, al_wrap((j - 1n))))) {
            case sym("b"):
            case sym("b-far"):
            case sym("ret"):
            case sym("br"):
            case sym("brk"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()))) {
        return j;
      } else {
        return -1n;
      }
    } else if (al_truthy((() => {
      switch (op) {
        case sym("b"):
        case sym("b-far"):
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        case sym("blr"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return -1n;
    } else if ((!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
      return -1n;
    } else if (((xavA64GprWriteMask(ins) & xavBit(ivT)) === 0n)) {
      return xavA64BcsBceColdPrefix(imap, al_wrap((j - 1n)), lim, ivT, rstr, ssl, fesc);
    } else if (((!al_truthy(fesc)) &&
      al_eq(op, sym("ldur-x")) &&
      al_equal(xavI1(ins), ivT) &&
      al_equal(xavI2(ins), 29n) &&
      al_truthy(fixnump(xavI3(ins))) &&
      (xavI3(ins) < 0n))) {
      const sv = xavA64BcsBceFindSave(imap, al_wrap((j - 1n)), lim, ivT, xavI3(ins), rstr, ssl);
      if ((sv < 0n)) {
        return -1n;
      } else {
        return xavA64BcsBceColdPrefix(imap, al_wrap((sv - 1n)), lim, ivT, rstr, ssl, fesc);
      }
    } else if (((!al_truthy(fesc)) &&
      al_eq(op, sym("ldp-off")) &&
      al_equal(xavI3(ins), 29n) &&
      al_truthy(fixnump(xavI4(ins))) &&
      (xavI4(ins) < 0n) &&
      (al_equal(xavI1(ins), ivT) || al_equal(xavI2(ins), ivT)) &&
      (!(al_equal(xavI1(ins), xavI2(ins)))))) {
      const o0 = al_wrap((8n * xavI4(ins)));
      const off = (al_equal(xavI1(ins), ivT) ? o0 : al_wrap((o0 + 8n)));
      const sv = xavA64BcsBceFindSave(imap, al_wrap((j - 1n)), lim, ivT, off, rstr, ssl);
      if ((sv < 0n)) {
        return -1n;
      } else {
        return xavA64BcsBceColdPrefix(imap, al_wrap((sv - 1n)), lim, ivT, rstr, ssl, fesc);
      }
    } else {
      return -1n;
    }
  }
}

/**
 * Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
 * with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} ivT @param {bigint} off @param {bigint} rstr @param {bigint} ssl @returns {bigint} */
function xavA64BcsBceSlotStep(imap, j, lim, ivT, off, rstr, ssl) {
  if ((j < lim)) {
    return -1n;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if ((!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
      return -1n;
    } else if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
      al_equal(xavI2(ins), 29n) &&
      al_equal(xavI3(ins), off))) {
      if ((al_equal(xavI1(ins), ivT) &&
        (j >= 1n) &&
        al_equal(al_at(imap, al_wrap((j - 1n))), [sym("add-i"), ivT, ivT, 8n]))) {
        return al_wrap((j - 1n));
      } else {
        return -1n;
      }
    } else if (al_truthy(xavA64BcsSlotClobP(ins, off))) {
      return -1n;
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return -1n;
    } else {
      return xavA64BcsBceSlotStep(imap, al_wrap((j - 1n)), lim, ivT, off, rstr, ssl);
    }
  }
}

/**
 * Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
 * (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} k @param {bigint} rstr @param {bigint} oreg @param {bigint} ssl @returns {boolean} */
function xavA64BcsBceGuardScan(imap, j, lim, k, rstr, oreg, ssl) {
  if ((j < lim)) {
    return null;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if ((!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
      return null;
    } else if ((al_eq(op, sym("bcond")) && al_equal(xavI1(ins), "le") && (j >= 2n))) {
      const c1 = al_at(imap, al_wrap((j - 1n)));
      const c2 = al_at(imap, al_wrap((j - 2n)));
      return (
        al_eq(head(c1), sym("cmp-i"))
          ? (
            al_truthy(fixnump(xavI2(c1)))
              ? (
                (xavI2(c1) >= k)
                  ? (
                    (xavI2(c1) < 4096n)
                      ? (
                        al_eq(head(c2), sym("ldur-x"))
                          ? (
                            al_equal(xavI1(c2), xavI1(c1))
                              ? (
                                al_equal(xavI3(c2), 6n)
                                  ? (
                                    ((ssl < 0n) || (!(al_equal(xavI1(c2), rstr))))
                                      ? (
                                        (ssl < 0n)
                                          ? (
                                            al_bool((j >= 3n)) &&
                                            al_equal(al_at(imap, al_wrap((j - 3n))), [sym("ldur-x"), xavI2(c2), 29n, ssl])
                                          )
                                          : (
                                            al_equal(xavI2(c2), rstr)
                                              ? true
                                              : (
                                                (oreg >= 0n)
                                                  ? (
                                                    al_equal(xavI2(c2), oreg)
                                                      ? xavA64BcsBceMovOregP(imap, al_wrap((j - 3n)), ((al_wrap((j - 12n)) > 0n) ? al_wrap((j - 12n)) : 0n), rstr, oreg)
                                                      : null
                                                  )
                                                  : null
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
      );
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("bl"):
        case sym("blr"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return null;
    } else {
      return xavA64BcsBceGuardScan(imap, al_wrap((j - 1n)), lim, k, rstr, oreg, ssl);
    }
  }
}

/** True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`. */
// local
/** @param {readonly unknown[]} imap @param {bigint} jb @param {bigint} didx @param {bigint} k @param {bigint} rstr @param {bigint} oreg @param {bigint} ssl @returns {boolean} */
function xavA64BcsBcePreP(imap, jb, didx, k, rstr, oreg, ssl) {
  const n = al_len(imap);
  const hasZ0 = (
    (jb >= 1n)
      ? (
        al_equal(al_at(imap, al_wrap((jb - 1n))), [sym("movz"), didx, 0n, 0n])
          ? true
          : (
            (jb >= 2n)
              ? (
                al_equal(al_at(imap, al_wrap((jb - 2n))), [sym("movz"), didx, 0n, 0n])
                  ? (() => {
                    const m1 = al_at(imap, al_wrap((jb - 1n)));
                    return (
                      ((xavA64GprWriteMask(m1) & xavBit(didx)) === 0n)
                        ? (
                          al_truthy(xavA64BcsBceRstrOkP(m1, rstr, ssl))
                            ? al_bool((!(al_truthy((() => {
                              switch (head(m1)) {
                                case sym("lbl"):
                                case sym("bl"):
                                case sym("blr"):
                                case sym("b"):
                                case sym("b-far"):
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
                                case sym("ret"):
                                case sym("br"):
                                case sym("brk"):
                                {
                                  return true;
                                }
                                default:
                                {
                                  return null;
                                }
                              }
                            })()))))
                            : null
                        )
                        : null
                    );
                  })()
                  : null
              )
              : null
          )
      )
      : null
  );
  if (((!al_truthy(hasZ0)) || (jb >= n))) {
    return null;
  } else {
    return xavA64BcsBceGuardScan(imap, al_wrap((jb - 1n)), ((al_wrap((jb - 8n)) > 0n) ? al_wrap((jb - 8n)) : 0n), k, rstr, oreg, ssl);
  }
}

/**
 * Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
 * for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} ivT @param {bigint} rstr @param {bigint} ssl @returns {bigint} */
function xavA64BcsBceCsStep(imap, j, lim, ivT, rstr, ssl) {
  if ((j < lim)) {
    return -1n;
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if (al_equal(ins, [sym("add-i"), ivT, ivT, 8n])) {
      return j;
    } else if ((!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl))))) {
      return -1n;
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("b-far"):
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
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return -1n;
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(ivT)) === 0n))) {
      return -1n;
    } else {
      return xavA64BcsBceCsStep(imap, al_wrap((j - 1n)), lim, ivT, rstr, ssl);
    }
  }
}

/**
 * Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
 * returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} k @param {bigint} didx @param {bigint} ivT @param {bigint} rstr @param {bigint} ssl @param {boolean} fesc @returns {[bigint, bigint]} */
function xavA64BcsBceBackSpan(imap, k, didx, ivT, rstr, ssl, fesc) {
  const sp = (((k >= 2n) && al_equal(al_at(imap, al_wrap((k - 1n))), [sym("sbfm"), didx, ivT, 3n, 63n])) ? al_wrap((k - 2n)) : (((k >= 3n) &&
    al_equal(al_at(imap, al_wrap((k - 1n))), [sym("mov-rr"), didx, ivT]) &&
    al_equal(al_at(imap, al_wrap((k - 2n))), [sym("sbfm"), ivT, ivT, 3n, 63n])) ? al_wrap((k - 3n)) : (((k >= 4n) &&
    al_equal(al_at(imap, al_wrap((k - 1n))), [sym("mov-rr"), didx, ivT]) &&
    al_equal(al_at(imap, al_wrap((k - 3n))), [sym("sbfm"), ivT, ivT, 3n, 63n]) &&
    al_truthy((() => {
      const m2 = al_at(imap, al_wrap((k - 2n)));
      return (
        ((xavA64GprWriteMask(m2) & xavBit(ivT)) === 0n)
          ? (
            al_truthy(xavA64BcsBceRstrOkP(m2, rstr, ssl))
              ? al_bool((!(al_truthy((() => {
                switch (head(m2)) {
                  case sym("lbl"):
                  case sym("bl"):
                  case sym("blr"):
                  case sym("b"):
                  case sym("b-far"):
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
                  case sym("ret"):
                  case sym("br"):
                  case sym("brk"):
                  {
                    return true;
                  }
                  default:
                  {
                    return null;
                  }
                }
              })()))))
              : null
          )
          : null
      );
    })())) ? al_wrap((k - 4n)) : -1n)));
  if ((sp < 0n)) {
    return [-1n, -1n];
  } else {
    const p = al_at(imap, sp);
    const stPos = (al_equal(p, [sym("add-i"), ivT, ivT, 8n]) ? sp : (((ivT >= 19n) &&
      (ivT <= 25n) &&
      al_eq(head(p), sym("bl")) &&
      al_truthy(xavA64BcsBceRstrOkP(p, rstr, ssl))) ? xavA64BcsBceCsStep(imap, al_wrap((sp - 1n)), ((al_wrap((sp - 24n)) > 0n) ? al_wrap((sp - 24n)) : 0n), ivT, rstr, ssl) : (((!al_truthy(fesc)) &&
      al_eq(head(p), sym("ldur-x")) &&
      al_equal(xavI1(p), ivT) &&
      al_equal(xavI2(p), 29n) &&
      al_truthy(fixnump(xavI3(p))) &&
      (xavI3(p) < 0n)) ? xavA64BcsBceSlotStep(imap, al_wrap((sp - 1n)), ((al_wrap((sp - 24n)) > 0n) ? al_wrap((sp - 24n)) : 0n), ivT, xavI3(p), rstr, ssl) : -1n)));
    if ((stPos < 0n)) {
      return [-1n, -1n];
    } else {
      const cs = xavA64BcsBceColdPrefix(imap, al_wrap((stPos - 1n)), ((al_wrap((stPos - 120n)) > 0n) ? al_wrap((stPos - 120n)) : 0n), ivT, rstr, ssl, fesc);
      if ((cs < 0n)) {
        return [-1n, -1n];
      } else {
        return [cs, stPos];
      }
    }
  }
}

/**
 * Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
 * `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
 * any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} p @param {bigint} end @param {bigint} lbPos @param {bigint} bj @param {bigint} jb @param {bigint} didx @param {bigint} ivT @param {bigint} rstr @param {bigint} ssl @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @returns {boolean} */
function xavA64BcsBceBodyOkP(imap, p, end, lbPos, bj, jb, lhdr, didx, ivT, rstr, ssl, l2b, indBlks) {
  if ((p >= end)) {
    return true;
  } else {
    const ins = al_at(imap, p);
    const op = head(ins);
    if ((al_eq(op, sym("br")) || al_eq(op, sym("blr")))) {
      return null;
    } else if ((al_eq(op, sym("lbl")) &&
      (!(al_truthy(xavA64BcsBceLblClosedP(imap, 0n, al_len(imap), xavI1(ins), [cons(lbPos, bj)], l2b, indBlks)))))) {
      return null;
    } else if (((!((ssl < 0n) && (p === al_wrap((jb - 1n))))) &&
      (!(al_truthy(xavA64BcsBceRstrOkP(ins, rstr, ssl)))))) {
      return null;
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(ivT)) === 0n))) {
      if (((al_wrap((p + 2n)) < end) &&
        al_equal(ins, [sym("add-i"), ivT, ivT, 8n]) &&
        al_equal(al_at(imap, al_wrap((p + 1n))), [sym("sbfm"), didx, ivT, 3n, 63n]) &&
        al_equal(al_at(imap, al_wrap((p + 2n))), [sym("b"), lhdr]))) {
        return xavA64BcsBceBodyOkP(imap, al_wrap((p + 3n)), end, lbPos, bj, jb, lhdr, didx, ivT, rstr, ssl, l2b, indBlks);
      } else {
        return null;
      }
    } else {
      return xavA64BcsBceBodyOkP(imap, al_wrap((p + 1n)), end, lbPos, bj, jb, lhdr, didx, ivT, rstr, ssl, l2b, indBlks);
    }
  }
}

/**
 * Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
 * backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} k @param {bigint} n @param {bigint} lhPos @param {bigint} lbPos @param {bigint} bj @param {bigint} didx @param {bigint} limK @param {bigint} rstr @param {bigint} oreg @param {bigint} ssl @param {bigint} ivT @param {boolean} hasPre @param {readonly unknown[]} cspans @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @param {boolean} fesc @returns {boolean} */
function xavA64BcsBceEdgesOkP(imap, k, n, lhdr, lhPos, lbPos, bj, didx, limK, rstr, oreg, ssl, ivT, hasPre, cspans, l2b, indBlks, fesc) {
  if ((k >= n)) {
    return (
      al_truthy(hasPre)
        ? (() => {
          const allowed = cons(cons(al_wrap((lbPos + 2n)), al_wrap((bj - 4n))), cspans);
          return xavListFold(
            ((ok, sp) => {
              return (
                al_truthy(ok)
                  ? xavA64BcsBceLblClosedP(imap, 0n, n, xavI1(al_at(imap, head(sp))), allowed, l2b, indBlks)
                  : null
              );
            }),
            true,
            cspans
          );
        })()
        : null
    );
  } else {
    const ins = al_at(imap, k);
    const op = head(ins);
    const tg = (() => {
      switch (op) {
        case sym("b"):
        case sym("b-far"):
        {
          return xavI1(ins);
        }
        case sym("bcond"):
        case sym("bcond-far"):
        case sym("cbz"):
        case sym("cbz-far"):
        case sym("cbnz"):
        case sym("cbnz-far"):
        {
          return xavI2(ins);
        }
        case sym("tbz"):
        case sym("tbz-far"):
        case sym("tbnz"):
        case sym("tbnz-far"):
        {
          return xavI3(ins);
        }
        default:
        {
          return null;
        }
      }
    })();
    if (((tg === null) || (!(al_equal(tg, lhdr))))) {
      return xavA64BcsBceEdgesOkP(imap, al_wrap((k + 1n)), n, lhdr, lhPos, lbPos, bj, didx, limK, rstr, oreg, ssl, ivT, hasPre, cspans, l2b, indBlks, fesc);
    } else if ((al_eq(op, sym("b")) &&
      (k < lhPos) &&
      al_truthy(xavA64BcsBcePreP(imap, k, didx, limK, rstr, oreg, ssl)))) {
      return xavA64BcsBceEdgesOkP(imap, al_wrap((k + 1n)), n, lhdr, lhPos, lbPos, bj, didx, limK, rstr, oreg, ssl, ivT, true, cspans, l2b, indBlks, fesc);
    } else if ((al_eq(op, sym("b")) &&
      (k >= al_wrap((lbPos + 2n))) &&
      (k < al_wrap((bj - 4n))) &&
      (k >= 2n) &&
      al_equal(al_at(imap, al_wrap((k - 1n))), [sym("sbfm"), didx, ivT, 3n, 63n]) &&
      al_equal(al_at(imap, al_wrap((k - 2n))), [sym("add-i"), ivT, ivT, 8n]))) {
      return xavA64BcsBceEdgesOkP(imap, al_wrap((k + 1n)), n, lhdr, lhPos, lbPos, bj, didx, limK, rstr, oreg, ssl, ivT, hasPre, cspans, l2b, indBlks, fesc);
    } else if (al_eq(op, sym("b"))) {
      const [cs, stp] = xavA64BcsBceBackSpan(imap, k, didx, ivT, rstr, ssl, fesc);
      if ((cs < 0n)) {
        return null;
      } else {
        return xavA64BcsBceEdgesOkP(imap, al_wrap((k + 1n)), n, lhdr, lhPos, lbPos, bj, didx, limK, rstr, oreg, ssl, ivT, hasPre, cons(cons(cs, stp), cspans), l2b, indBlks, fesc);
      }
    } else {
      return null;
    }
  }
}

/**
 * True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
 * entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
 * `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} idx @param {bigint} jb @param {bigint} didx @param {bigint} rstr @param {bigint} oreg @param {bigint} ssl @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @returns {boolean} */
function xavA64BcsBceLoopP(imap, idx, jb, didx, rstr, oreg, ssl, l2b, indBlks) {
  const [lbPos, lbody] = xavA64BcsBceFindLbl(imap, al_wrap((idx - 1n)), ((al_wrap((idx - 6n)) > 0n) ? al_wrap((idx - 6n)) : 0n), didx);
  const fesc = xavA64BcsFrameEscP(imap, 0n, al_len(imap));
  if ((((ssl < 0n) && al_truthy(fesc)) ||
    (lbPos < 2n) ||
    (jb <= lbPos) ||
    (jb >= idx) ||
    (al_wrap((lbPos + 1n)) >= al_len(imap)) ||
    (rstr === 18n) ||
    (rstr === didx) ||
    (!(al_truthy((() => {
      switch (head(al_at(imap, al_wrap((lbPos - 1n))))) {
        case sym("b"):
        case sym("b-far"):
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })()))))) {
    return null;
  } else {
    const u = al_at(imap, al_wrap((lbPos + 1n)));
    const ivT = (
      (al_eq(head(u), sym("ubfm")) &&
        al_equal(xavI2(u), didx) &&
        al_equal(xavI3(u), 61n) &&
        al_equal(xavI4(u), 60n) &&
        al_truthy(fixnump(xavI1(u))) &&
        (xavI1(u) >= 0n) &&
        (xavI1(u) < 28n) &&
        (!(al_equal(xavI1(u), 18n))) &&
        (!(al_equal(xavI1(u), didx))) &&
        (!(al_equal(xavI1(u), rstr))))
        ? xavI1(u)
        : -1n
    );
    const bj = (
      (ivT >= 0n)
        ? xavA64BcsSoleBr(imap, 0n, al_len(imap), al_str(xavLblKey(lbody)), -1n, l2b, indBlks)
        : -1n
    );
    if (((bj < 4n) || (bj <= idx) || (al_wrap((bj - 4n)) < al_wrap((lbPos + 2n))))) {
      return null;
    } else {
      const bi = al_at(imap, bj);
      const ci = al_at(imap, al_wrap((bj - 1n)));
      const li = al_at(imap, al_wrap((bj - 2n)));
      const fi = al_at(imap, al_wrap((bj - 3n)));
      return (
        al_eq(head(bi), sym("bcond"))
          ? (
            al_equal(xavI1(bi), "le")
              ? (
                al_eq(head(ci), sym("cmp-i"))
                  ? (
                    al_equal(xavI1(ci), didx)
                      ? (
                        al_truthy(fixnump(xavI2(ci)))
                          ? (
                            (xavI2(ci) >= 0n)
                              ? (
                                (xavI2(ci) < 4096n)
                                  ? (
                                    al_eq(head(li), sym("lbl"))
                                      ? (
                                        (!(al_truthy(xavA64BcsIndHitP(imap, al_str(xavLblKey(xavI1(li))), l2b, indBlks))))
                                          ? (
                                            al_equal(fi, [sym("sbfm"), didx, ivT, 3n, 63n])
                                              ? (
                                                al_equal(al_at(imap, al_wrap((bj - 4n))), [sym("add-i"), ivT, ivT, 8n])
                                                  ? (
                                                    al_truthy(xavA64BcsBceBodyOkP(imap, al_wrap((lbPos + 2n)), al_wrap((bj - 4n)), lbPos, bj, jb, xavI1(li), didx, ivT, rstr, ssl, l2b, indBlks))
                                                      ? xavA64BcsBceEdgesOkP(imap, 0n, al_len(imap), xavI1(li), al_wrap((bj - 2n)), lbPos, bj, didx, xavI2(ci), rstr, oreg, ssl, ivT, null, null, l2b, indBlks, fesc)
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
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
}

/** True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`). */
// local
/** @param {readonly unknown[]} imap @param {bigint} k @param {bigint} n @param {bigint} ecut @param {bigint} m @param {XaiStrIntMap} lmap @returns {boolean} */
function xavA64BcsNoBackP(imap, k, n, ecut, m, lmap) {
  if ((k >= n)) {
    return true;
  } else {
    const ins = al_at(imap, k);
    const op = head(ins);
    const tg = xavA64BcsBrTgt(ins);
    const ak = (
      al_truthy((() => {
        switch (op) {
          case sym("adr-lbl"):
          case sym("adr-lbl-add"):
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })())
        ? xavLblKey(xavI2(ins))
        : null
    );
    const ti = (stringp(tg) ? al_map_get_or(lmap, tg, -1n) : -1n);
    const ai = (stringp(ak) ? al_map_get_or(lmap, ak, -1n) : -1n);
    if ((((ti > ecut) && (ti <= al_wrap((m + 1n)))) || ((ai > ecut) && (ai <= al_wrap((m + 1n)))))) {
      return null;
    } else {
      return xavA64BcsNoBackP(imap, al_wrap((k + 1n)), n, ecut, m, lmap);
    }
  }
}

/**
 * True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
 * with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} k @param {bigint} m @param {XaiStrIntMap} lmap @param {(XaiIntIntMap | null)} reach @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @returns {boolean} */
function xavA64BcsFwdDagP(imap, k, m, lmap, reach, l2b, indBlks) {
  if ((k >= m)) {
    return true;
  } else {
    const ins = al_at(imap, k);
    const op = head(ins);
    if (al_eq(op, sym("br"))) {
      return null;
    } else if (al_eq(op, sym("lbl"))) {
      const lk = xavLblKey(xavI1(ins));
      if ((stringp(lk) && (!(al_truthy(xavA64BcsIndHitP(imap, lk, l2b, indBlks)))))) {
        return xavA64BcsFwdDagP(imap, al_wrap((k + 1n)), m, lmap, reach, l2b, indBlks);
      } else {
        return null;
      }
    } else if (al_truthy((() => {
      switch (op) {
        case sym("b"):
        case sym("b-far"):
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
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      const tg = xavA64BcsBrTgt(ins);
      if ((stringp(tg) && al_truthy(xavA64TrapLblP(tg)))) {
        return xavA64BcsFwdDagP(imap, al_wrap((k + 1n)), m, lmap, reach, l2b, indBlks);
      } else if (((reach === null) || (tg === null))) {
        return null;
      } else {
        const ts = al_map_get_or(lmap, tg, -1n);
        if (((ts >= 0n) && ((!reach.has(ts)) || ((ts > al_wrap((k + 1n))) && (ts <= al_wrap((m + 1n))))))) {
          return xavA64BcsFwdDagP(imap, al_wrap((k + 1n)), m, lmap, reach, l2b, indBlks);
        } else {
          return null;
        }
      }
    } else {
      return xavA64BcsFwdDagP(imap, al_wrap((k + 1n)), m, lmap, reach, l2b, indBlks);
    }
  }
}

/**
 * Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
 * for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} j @param {bigint} lim @param {bigint} jb @param {bigint} rstr @returns {[bigint, bigint]} */
function xavA64BcsFindSsl(imap, j, lim, jb, rstr) {
  if ((j < lim)) {
    return [jb, 0n];
  } else {
    const ins = al_at(imap, j);
    const op = head(ins);
    if ((al_eq(op, sym("ldur-x")) &&
      al_equal(xavI1(ins), rstr) &&
      al_equal(xavI2(ins), 29n) &&
      al_truthy(fixnump(xavI3(ins))) &&
      (xavI3(ins) < 0n))) {
      return [j, xavI3(ins)];
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("b-far"):
        case sym("bl"):
        case sym("blr"):
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return [jb, 0n];
    } else if ((!((xavA64GprWriteMask(ins) & xavBit(rstr)) === 0n))) {
      return [jb, 0n];
    } else {
      return xavA64BcsFindSsl(imap, al_wrap((j - 1n)), lim, jb, rstr);
    }
  }
}

/**
 * Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
 * `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} k @param {bigint} lim @param {bigint} ecut @param {bigint} n @param {bigint} jb @param {bigint} bstart @param {XaiStrIntMap} lmap @param {(XaiIntIntMap | null)} reach @param {XaiStrIntMap} l2b @param {[unknown, unknown]} indBlks @returns {[bigint, bigint]} */
function xavA64BcsPostDom(imap, k, lim, ecut, n, jb, bstart, lmap, reach, l2b, indBlks) {
  if (((reach === null) || (k > lim))) {
    return [-1n, -1n];
  } else {
    const ins = al_at(imap, k);
    if ((al_eq(head(ins), sym("lbl")) &&
      al_truthy((() => {
        const lk = xavLblKey(xavI1(ins));
        return (stringp(lk) && al_bool((!(al_truthy(xavA64BcsIndHitP(imap, lk, l2b, indBlks))))));
      })()) &&
      al_truthy(xavA64BcsFwdDagP(imap, ecut, k, lmap, reach, l2b, indBlks)) &&
      al_truthy(xavA64BcsNoBackP(imap, k, n, ecut, k, lmap)))) {
      const e2 = xavA64BcsEntryCut(imap, al_wrap((k + 1n)), n, lmap, reach);
      if (((e2 > al_wrap((k + 1n))) && (e2 <= jb) && (e2 <= bstart))) {
        return [k, e2];
      } else {
        return [-1n, -1n];
      }
    } else {
      return xavA64BcsPostDom(imap, al_wrap((k + 1n)), lim, ecut, n, jb, bstart, lmap, reach, l2b, indBlks);
    }
  }
}

