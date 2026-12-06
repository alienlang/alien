// [Alien pure view (js) | 60 fns, 0 structs | 4 effectful]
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants! */
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls */
function xavAmirStepInst(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const amask = nth(3n, st);
  const r12b = nth(4n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const soffs = nth(7n, st);
  const aux = nth(8n, st);
  const nfx = nth(9n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const rbpSaved = xavFlagP(flags, 4n);
  const inGcPro = xavFlagP(flags, 512n);
  const strictNoalloc = nth(0n, rtTbls);
  const [rmask, wmask, _xrm, _xwm] = xavAmirRwMasks(ins);
  const [mkind, base, disp, width] = xavAmirMemInfo(ins);
  const isWr = (al_bool((mkind === 3n)) || (al_bool((mkind === 4n)) || al_bool((mkind === 5n))));
  const isFlt = al_bool((mkind === 5n));
  const isSibWr = al_bool((mkind === 7n));
  const isBd = (al_bool((mkind >= 1n)) && al_bool((mkind <= 5n)));
  const be = ((al_truthy(isBd) || al_truthy(isSibWr)) ? xavFpBaseEa(base, rsp, framed, fpm) : null);
  const fb = numberp(be);
  const fea = (al_truthy(fb) ? al_wrap((be + disp)) : 0n);
  const rbpOff = al_wrap((fea + 8n));
  const rbpEnd = al_wrap((rbpOff + width));
  const escErr = xavAmirEscapeErr(ins, rsp, framed, fpm);
  const tcEscErr = xavAmirTcEscapeErr(ins, fpm);
  const tcWrErr = (
    (al_truthy(isBd) && al_truthy(isWr))
      ? xavAmirTcWriteErr(ins, base, disp, width, fpm, xavAmirHlblP(ins, prevIns, l2b))
      : ""
  );
  const impErr = xavAmirImplicitMemErr(ins, fpm);
  const llblEscErr = xavAmirLlblEscapeErr(ins, prevIns, fpm, l2b);
  const tcbp = ((al_truthy(isBd) && al_truthy(isWr)) ? xavFpmTcProv(fpm, base) : null);
  const elblEscErr = xavAmirElblEscapeErr(ins, be, tcbp, fpm);
  const mvrErr = (((op === 71n) || (op === 150n)) ? xavAmirRootWordStoreErr(ins, nth(1n, ins), 8n, vk) : ((pairp(tcbp) &&
    al_eq(head(tcbp), sym("tcb")) &&
    numberp(tail(tcbp)) &&
    numberp(disp) &&
    (disp >= -1000000000n) &&
    (disp <= 1000000000n)) ? xavAmirRootWordStoreErr(ins, al_wrap((tail(tcbp) + disp)), width, vk) : ""));
  const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const gcHi = al_wrap((-8n * al_wrap((nhi + 1n))));
  const isUncountedCsSave = (
    al_truthy(framed)
      ? (
        al_truthy(hasPushi)
          ? (
            al_bool((nslots === 0n)) &&
            (
              al_bool((op === 3n)) &&
              (
                al_bool((base === 5n)) &&
                (
                  (
                    al_bool((!(xavAmirCsSavedBit(nth(3n, ins)) === 0n))) &&
                    (
                      al_bool((!(al_truthy(xavFlagP(flags, xavAmirCsSavedBit(nth(3n, ins))))))) &&
                      al_bool((!(al_truthy(xavFlagP(flags, xavAmirCsDirtyBit(nth(3n, ins)))))))
                    )
                  ) ||
                  (
                    (al_bool((nth(3n, ins) === 12n)) || al_bool((nth(3n, ins) === 13n))) &&
                    (
                      al_bool((disp === xavAmirNhrExpOff(fpm, nth(3n, ins)))) &&
                      (
                        al_bool((!(disp === 0n))) &&
                        (
                          al_bool((!(al_truthy(xavAmirNhrSavedP(fpm, nth(3n, ins)))))) &&
                          al_bool((!(al_truthy(xavAmirNhrRegDirtyP(fpm, nth(3n, ins))))))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
          : null
      )
      : null
  );
  if (((op === 46n) || (op === 47n) || (op === 48n) || (op === 49n) || (op === 50n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": data pseudo-op " + al_str(op) + " reached by control flow")];
  } else if (((op === 142n) && al_eq(nth(1n, ins), 5n) && al_eq(nth(2n, ins), -8n))) {
    return xavAmirCountStore(ins, st, fnName, idx);
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    ((mkind === 1n) || (mkind === 2n) || (op === 72n) || (op === 73n) || (op === 74n)) &&
    al_truthy(fb) &&
    (metaNgc > 0n) &&
    al_truthy(xavAmirUninitGcReadP(rslots, rbpOff, width, metaNgc)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": read of a GC slot never written or left unscanned across a GC call")];
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    (op === 19n) &&
    (metaNgc > 0n) &&
    al_truthy(xavAmirUninitGcReadP(rslots, al_wrap((rsp + 8n)), 8n, metaNgc)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": read of a GC slot never written or left unscanned across a GC call")];
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    (metaNgc > 0n) &&
    (!(xavAmirUncountedGcAddrOff(ins, rsp, framed, fpm, metaNgc, gcLo) === null)))) {
    const loff = xavAmirUncountedGcAddrOff(ins, rsp, framed, fpm, metaNgc, gcLo);
    return [null, st, (fnName + "@" + al_str(idx) + ": address of GC slot [rbp" + al_str(loff) + "] escapes outside the counted window (nslots=" + al_str(nslots) + ")")];
  } else if (((mkind === 2n) && al_truthy(xavFpmTcStackLoadP(fpm, base, disp, width)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": frame-derived address escapes into an XMM register")];
  } else if (((mkind === 2n) && al_truthy(xavFpmTcPtrLoadP(fpm, base, disp, width)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": thread-context address escapes into an XMM register")];
  } else if (((mkind === 2n) &&
    (al_truthy(xavAmirLlblRegP(fpm, base)) ||
      al_truthy(xavTcHandlerLoadP(xavFpmTcProv(fpm, base), disp, width))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": local code label escapes into an XMM register")];
  } else if ((al_truthy(isSibWr) && (!(be === null)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden SIB store via " + xavRegName(base))];
  } else if ((al_truthy(isSibWr) && (!(xavFpBaseEa(nth(2n, ins), rsp, framed, fpm) === null)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden SIB store with frame-derived index")];
  } else if ((al_truthy(isBd) && (!al_truthy(framed)) && al_truthy(fb) && (fea < rsp))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed access [" + xavRegName(base) + "+" + al_str(disp) + "] below rsp")];
  } else if ((al_truthy(isBd) &&
    (!al_truthy(framed)) &&
    al_truthy(isWr) &&
    al_truthy(fb) &&
    al_truthy((
      al_truthy(rbpSaved)
        ? al_bool((al_wrap((fea + width)) > -8n))
        : al_bool((al_wrap((fea + width)) > 0n))
    )))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed write overlaps saved rbp/caller frame")];
  } else if ((al_truthy(isBd) && (!al_truthy(framed)) && al_truthy(isWr) && (base === 5n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed write through caller [rbp+" + al_str(disp) + "]")];
  } else if ((al_truthy(isWr) && al_eq(be, sym("raw")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": store through frame-derived address of unknown offset")];
  } else if ((al_truthy(isBd) && al_truthy(framed) && al_truthy(fb) && (fea < rsp))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": frame access below current rsp")];
  } else if ((al_truthy(isBd) && al_truthy(framed) && al_truthy(isWr) && al_truthy(fb) && (rbpEnd > -8n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    al_truthy(isWr) &&
    al_truthy(fb) &&
    (!al_truthy(isUncountedCsSave)) &&
    al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, rbpOff, rbpEnd)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 write overwrites saved callee-saved register slot")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    al_truthy(hasPushi) &&
    al_truthy(isFlt) &&
    al_truthy(fb) &&
    (nhi > 0n) &&
    (rbpOff < -8n) &&
    (rbpEnd > gcHi))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R2 violation: unboxed float/SIMD write overlaps GC-root slots")];
  } else {
    return xavAmirStepRegs(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, rmask, wmask, [mkind, base, disp, width, isBd, isWr, isSibWr, isUncountedCsSave], [escErr, tcEscErr, tcWrErr, impErr, llblEscErr, elblEscErr, mvrErr]);
  }
}

/**
 * Second check stage of xav-amir-step-inst: escape, TC-write, code-label and rip-label store/load, root-word and
 * r13/r12/rbp write checks, in their original order; `mi`/`errs` carry the first stage's memory facts and messages.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} rmask @param {bigint} wmask */
function xavAmirStepRegs(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, rmask, wmask, mi, errs) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const flags = nth(2n, st);
  const amask = nth(3n, st);
  const r12b = nth(4n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const rbpSaved = xavFlagP(flags, 4n);
  const mkind = al_at(mi, 0n);
  const base = al_at(mi, 1n);
  const isWr = al_at(mi, 5n);
  const isSibWr = al_at(mi, 6n);
  const escErr = al_at(errs, 0n);
  const tcEscErr = al_at(errs, 1n);
  const tcWrErr = al_at(errs, 2n);
  const impErr = al_at(errs, 3n);
  const llblEscErr = al_at(errs, 4n);
  const elblEscErr = al_at(errs, 5n);
  const mvrErr = al_at(errs, 6n);
  if ((!(al_equal(escErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + escErr)];
  } else if ((!(al_equal(tcEscErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + tcEscErr)];
  } else if ((!(al_equal(tcWrErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + tcWrErr)];
  } else if ((al_truthy(isSibWr) &&
    ((!(xavFpmTcProv(fpm, base) === null)) || (!(xavFpmTcProv(fpm, nth(2n, ins)) === null))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden SIB store into the thread context")];
  } else if ((!(al_equal(impErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + impErr)];
  } else if (((al_truthy(isWr) && al_truthy(xavAmirLlblRegP(fpm, base))) ||
    (al_truthy(isSibWr) &&
      (al_truthy(xavAmirLlblRegP(fpm, base)) || al_truthy(xavAmirLlblRegP(fpm, nth(2n, ins))))) ||
    ((op === 17n) && al_truthy(xavAmirCodeRefP(nth(1n, ins), l2b))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": store through a local code label or jump-table address")];
  } else if (((al_truthy(isWr) && al_truthy(xavAmirElblRegP(fpm, base))) ||
    (al_truthy(isSibWr) &&
      (al_truthy(xavAmirElblRegP(fpm, base)) || al_truthy(xavAmirElblRegP(fpm, nth(2n, ins))))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": store through a rip-relative label address")];
  } else if (((((mkind === 1n) || (mkind === 2n)) && al_truthy(xavAmirElblRegP(fpm, base))) ||
    ((mkind === 6n) &&
      (al_truthy(xavAmirElblRegP(fpm, base)) || al_truthy(xavAmirElblRegP(fpm, nth(3n, ins))))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": load through a rip-relative label address")];
  } else if ((!(al_equal(llblEscErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + llblEscErr)];
  } else if ((!(al_equal(elblEscErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + elblEscErr)];
  } else if ((!(al_equal(mvrErr, "")))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + mvrErr)];
  } else if (((!((wmask & 8192n) === 0n)) && (!(al_truthy(xavAmirNhrSavedP(fpm, 13n)))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden write to nursery limit reg r13")];
  } else if (((!((wmask & 4096n) === 0n)) &&
    (!(al_truthy(xavAmirNhrSavedP(fpm, 12n)))) &&
    (!(((op === 11n) && (nth(1n, ins) === 12n) && (nth(2n, ins) > 0n) && ((nth(2n, ins) & 7n) === 0n)) ||
      ((op === 14n) &&
        (nth(1n, ins) === 12n) &&
        (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
        (nth(3n, ins) > 0n) &&
        ((nth(3n, ins) & 7n) === 0n)) ||
      ((op === 1n) && (nth(1n, ins) === 12n) && (!((r12b & xavBit(nth(2n, ins))) === 0n))))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to nursery pointer r12")];
  } else if (((!((wmask & 32n) === 0n)) &&
    (!(((op === 1n) &&
        (nth(1n, ins) === 5n) &&
        (nth(2n, ins) === 4n) &&
        (!al_truthy(framed)) &&
        (rsp === -8n) &&
        al_truthy(rbpSaved)) ||
      ((op === 19n) && (nth(1n, ins) === 5n) && al_truthy(rbpSaved) && (rsp === -8n)))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to frame pointer rbp")];
  } else {
    return xavAmirStepCs(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, rmask, wmask, mi);
  }
}

/**
 * Third stage of xav-amir-step-inst: rejects writes to unsaved callee-saved registers, then computes the dirty bits,
 * saved offsets, alloc/r12 masks, aux word and frame map that the opcode transfer stages consume.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} rmask @param {bigint} wmask */
function xavAmirStepCs(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, rmask, wmask, mi) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const flags = nth(2n, st);
  const amask = nth(3n, st);
  const r12b = nth(4n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const soffs = nth(7n, st);
  const aux = nth(8n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const base = al_at(mi, 1n);
  const disp = al_at(mi, 2n);
  const width = al_at(mi, 3n);
  const isBd = al_at(mi, 4n);
  const isWr = al_at(mi, 5n);
  const isUncountedCsSave = al_at(mi, 7n);
  const wCs = (wmask & 49160n);
  const savedCsRegs = ((al_truthy(xavFlagP(flags, 8n)) ? 8n : 0n) | ((al_truthy(xavFlagP(flags, 16n)) ? 16384n : 0n) | (al_truthy(xavFlagP(flags, 32n)) ? 32768n : 0n)));
  const unsavedW = (wCs & (savedCsRegs ^ 65535n));
  if ((!(unsavedW === 0n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: write to unsaved callee-saved reg " + xavRegName(xavFirstBitLoop(unsavedW, 0n)))];
  } else {
    const isRest3 = (
      al_bool((op === 2n)) &&
      (
        al_bool((nth(1n, ins) === 3n)) &&
        (
          al_bool((nth(2n, ins) === 5n)) &&
          (al_bool(soffs.has(3n)) && al_bool((nth(3n, ins) === soffs.get(3n))))
        )
      )
    );
    const isRest14 = (
      al_bool((op === 2n)) &&
      (
        al_bool((nth(1n, ins) === 14n)) &&
        (
          al_bool((nth(2n, ins) === 5n)) &&
          (al_bool(soffs.has(14n)) && al_bool((nth(3n, ins) === soffs.get(14n))))
        )
      )
    );
    const isRest15 = (
      al_bool((op === 2n)) &&
      (
        al_bool((nth(1n, ins) === 15n)) &&
        (
          al_bool((nth(2n, ins) === 5n)) &&
          (al_bool(soffs.has(15n)) && al_bool((nth(3n, ins) === soffs.get(15n))))
        )
      )
    );
    const f1 = (al_truthy(isRest3) ? xavFlagClr(flags, 64n) : ((!((wmask & 8n) === 0n)) ? xavFlagSet(flags, 64n) : flags));
    const f2 = (al_truthy(isRest14) ? xavFlagClr(f1, 128n) : ((!((wmask & 16384n) === 0n)) ? xavFlagSet(f1, 128n) : f1));
    const f3 = (al_truthy(isRest15) ? xavFlagClr(f2, 256n) : ((!((wmask & 32768n) === 0n)) ? xavFlagSet(f2, 256n) : f2));
    const f3b = (
      ((!((wmask & 512n) === 0n)) ||
        (op === 53n) ||
        (((op === 71n) || (op === 150n)) &&
          al_truthy((() => {
            const off = nth(1n, ins);
            return (al_bool((!numberp(off))) || (al_bool((off > 200n)) && al_bool((off < 216n))));
          })())) ||
        (al_truthy(isBd) && al_truthy(isWr) && al_truthy(xavAmirTcbMvWriteP(fpm, base, disp, width))))
        ? xavFlagClr(f3, 2048n)
        : f3
    );
    const mvCmovP = xavAmirMvCmovOkP(prevIns, ins, (
      al_truthy(xavFlagP(f3b, 4096n))
        ? (al_truthy(xavFlagP(f3b, 8192n)) ? xavFlagP(f3b, 16384n) : null)
        : null
    ), vk);
    const f3c = (((op === 18n) ||
      (op === 19n) ||
      (op === 20n) ||
      (!((wmask & 16n) === 0n)) ||
      (((op === 71n) || (op === 150n)) &&
        al_truthy((() => {
          const off = nth(1n, ins);
          return (numberp(off) && (al_bool((off > 208n)) && al_bool((off < 232n))));
        })())) ||
      (al_truthy(isBd) && al_truthy(isWr) && al_truthy(xavAmirTcbMvWriteP(fpm, base, disp, width)))) ? xavFlagClr(f3b, 28672n) : (((op === 70n) &&
      (nth(1n, ins) === 11n) &&
      (nth(2n, ins) === 216n) &&
      al_truthy(xavFlagP(f3b, 4096n))) ? xavFlagSet(f3b, 8192n) : (() => {
      const fc0 = ((!((wmask & 2048n) === 0n)) ? xavFlagClr(f3b, 8192n) : f3b);
      if (((!al_truthy(mvCmovP)) && (!((wmask & 262n) === 0n)))) {
        return xavFlagClr(fc0, 16384n);
      } else {
        return fc0;
      }
    })()));
    const f4 = (
      (al_truthy(isUncountedCsSave) && (!(xavAmirCsSavedBit(nth(3n, ins)) === 0n)))
        ? xavFlagSet(f3c, xavAmirCsSavedBit(nth(3n, ins)))
        : f3c
    );
    const soffs1 = (al_truthy(isUncountedCsSave) ? mapPut(soffs, nth(3n, ins), disp) : soffs);
    const isNhrSave12 = (al_truthy(isUncountedCsSave) ? al_bool((nth(3n, ins) === 12n)) : null);
    const isNhrSave13 = (al_truthy(isUncountedCsSave) ? al_bool((nth(3n, ins) === 13n)) : null);
    const isRest12 = (
      al_bool((op === 2n)) &&
      (
        al_bool((nth(1n, ins) === 12n)) &&
        (
          al_bool((nth(2n, ins) === 5n)) &&
          (al_bool(soffs.has(12n)) && al_bool((nth(3n, ins) === soffs.get(12n))))
        )
      )
    );
    const isRest13 = (
      al_bool((op === 2n)) &&
      (
        al_bool((nth(1n, ins) === 13n)) &&
        (
          al_bool((nth(2n, ins) === 5n)) &&
          (al_bool(soffs.has(13n)) && al_bool((nth(3n, ins) === soffs.get(13n))))
        )
      )
    );
    const w12 = al_bool((!((wmask & 4096n) === 0n)));
    const w13 = al_bool((!((wmask & 8192n) === 0n)));
    const nhrCs0 = al_map_get_or(fpm, 39n, 0n);
    const nhrCs1 = (al_truthy(isNhrSave12) ? (nhrCs0 | 1n) : (al_truthy(isNhrSave13) ? (nhrCs0 | 2n) : nhrCs0));
    const nhrCs2 = (al_truthy(isRest12) ? (nhrCs1 & (4n ^ -1n)) : ((al_truthy(w12) && (!((nhrCs1 & 1n) === 0n))) ? (nhrCs1 | 4n) : nhrCs1));
    const nhrCs3 = (al_truthy(isRest13) ? (nhrCs2 & (8n ^ -1n)) : ((al_truthy(w13) && (!((nhrCs2 & 2n) === 0n))) ? (nhrCs2 | 8n) : nhrCs2));
    const r12BorrowedP = al_bool((!((nhrCs3 & 5n) === 0n)));
    const notw = ((wmask ^ 65535n) & 65535n);
    const am1 = (() => {
      const a0 = (al_truthy(r12BorrowedP) ? (amask & (notw & (4096n ^ 65535n))) : ((amask & notw) | 4096n));
      if (((op === 1n) && (!((amask & xavBit(nth(2n, ins))) === 0n)))) {
        return (a0 | xavBit(nth(1n, ins)));
      } else if (((op === 14n) &&
        (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
        (nth(3n, ins) >= 0n) &&
        ((nth(3n, ins) & 7n) === 0n))) {
        return (a0 | xavBit(nth(1n, ins)));
      } else {
        return a0;
      }
    })();
    const b1 = (
      (al_truthy(w12) || al_truthy(r12BorrowedP))
        ? 0n
        : (() => {
          const b0 = (r12b & notw);
          if (((op === 14n) &&
            (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
            (nth(3n, ins) > 0n) &&
            ((nth(3n, ins) & 7n) === 0n))) {
            return (b0 | xavBit(nth(1n, ins)));
          } else if (((op === 11n) &&
            (nth(2n, ins) > 0n) &&
            ((nth(2n, ins) & 7n) === 0n) &&
            ((!((amask & xavBit(nth(1n, ins))) === 0n)) || (!((r12b & xavBit(nth(1n, ins))) === 0n))))) {
            return (b0 | xavBit(nth(1n, ins)));
          } else {
            return b0;
          }
        })()
    );
    const aux1 = xavAmirFxSlotLoad(
      xavAmirStepAux(ins, prevIns, prevAux, aux, vk, amask, wmask),
      ins,
      rsp,
      framed,
      rslots,
      fpm
    );
    const fpm0 = xavAmirLlblStep(
      ins,
      prevIns,
      fpm,
      xavAmirCstackStep(
        ins,
        fpm,
        xavAmirCslotFillStep(
          ins,
          prevIns,
          rsp,
          fpm,
          xavStepFpm(ins, rsp, framed, xavAmirPairFpm(ins, prevIns, fpm), rmask, wmask)
        )
      ),
      l2b,
      rmask,
      wmask,
      codeLbls
    );
    const fpm1 = ((!(nhrCs3 === 0n)) ? mapPut(fpm0, 39n, nhrCs3) : (fpm0.has(39n) ? mapDel(fpm0, 39n) : fpm0));
    return xavAmirStepXfer(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, [f4, soffs1, am1, b1, aux1, fpm1, mvCmovP], wmask);
  }
}

/**
 * Fourth stage of xav-amir-step-inst: dispatches the opcode-specific transfer (push/pop, rsp arithmetic, calls, or
 * control flow and every other instruction) in the original clause order.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} wmask */
function xavAmirStepXfer(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask) {
  const op = head(ins);
  if (((op === 18n) || (op === 20n) || (op === 19n))) {
    return xavAmirStepPushPop(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask);
  } else if ((((op === 1n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === 4n)) ||
    ((op === 1n) && (nth(1n, ins) === 4n) && (nth(2n, ins) === 5n)) ||
    ((op === 12n) && (nth(1n, ins) === 4n)) ||
    ((op === 11n) && (nth(1n, ins) === 4n)))) {
    return xavAmirStepRsp(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask);
  } else if (((op === 9n) || (op === 59n))) {
    return xavAmirStepCall(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask);
  } else {
    return xavAmirStepCtl(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask);
  }
}

/**
 * Transfer for push r (18), push-i (20) and pop r (19): frame-slot, saved-register and prologue checks plus the
 * pushed or popped slot's value kind.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} wmask */
function xavAmirStepPushPop(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const nfx = nth(9n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const rbpSaved = xavFlagP(flags, 4n);
  const inGcPro = xavFlagP(flags, 512n);
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const f4 = al_at(nx, 0n);
  const soffs1 = al_at(nx, 1n);
  const am1 = al_at(nx, 2n);
  const b1 = al_at(nx, 3n);
  const aux1 = al_at(nx, 4n);
  const fpm1 = al_at(nx, 5n);
  if ((op === 18n)) {
    const r = nth(1n, ins);
    const nrsp = al_wrap((rsp - 8n));
    const poff = al_wrap((nrsp + 8n));
    if (((r === 5n) && (al_truthy(framed) || (!(rsp === 0n)) || al_truthy(rbpSaved)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": non-canonical push rbp")];
    } else if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: framed prologue must start with push-i nslots")];
    } else if ((al_truthy(framed) &&
      al_truthy(hasPushi) &&
      ((poff > -16n) ||
        al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, al_wrap((poff + 8n))))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: push overwrites protected frame slot")];
    } else {
      const csb = xavAmirCsSavedBit(r);
      const isProSave = (
        al_truthy(framed)
          ? (
            al_truthy(hasPushi)
              ? (
                al_truthy(inGcPro)
                  ? (
                    (nslots > 0n)
                      ? (
                        (!(csb === 0n))
                          ? ((!(al_truthy(xavFlagP(f4, csb)))) ? xavAmirIsGcSlotP(framed, hasPushi, nslots, poff) : null)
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
      const nfl = (((r === 5n) && (!al_truthy(framed)) && (rsp === 0n) && (!al_truthy(rbpSaved))) ? xavFlagSet(f4, 4n) : (al_truthy(isProSave) ? xavFlagSet(f4, csb) : xavFlagClr(f4, 512n)));
      const soffs2 = (al_truthy(isProSave) ? mapPut(soffs1, r, poff) : soffs1);
      const nrslots = (
        (al_truthy(framed) && (!al_truthy(isProSave)) && (poff <= -16n))
          ? (() => {
            const rk = xavVkGet(vk, r);
            if (((rk === 2n) || (rk === 0n))) {
              return mapPut(rslots, poff, true);
            } else if (al_truthy(xavNfxP(nfx, r))) {
              return mapPut(rslots, poff, sym("nfx"));
            } else if (rslots.has(poff)) {
              return mapDel(rslots, poff);
            } else {
              return rslots;
            }
          })()
          : rslots
      );
      return [true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), null];
    }
  } else if ((op === 20n)) {
    const imm = nth(1n, ins);
    const nrsp = al_wrap((rsp - 8n));
    const poff = al_wrap((nrsp + 8n));
    if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
      const nhrMeta = ((metaNgc === 0n) ? xavAmirNhrHdrMeta(imm) : 0n);
      if ((nhrMeta > 0n)) {
        const pfl = xavHiSet(xavFlagSet(xavFlagSet(f4, 2n), 512n), 0n);
        return [true, xavAmirMkSt(nrsp, 0n, pfl, am1, b1, vk, rslots, soffs1, aux1, nfx, mapPut(fpm1, 38n, nhrMeta)), null];
      } else if ((imm < 0n)) {
        return [null, st, (fnName + "@" + al_str(idx) + ": negative prologue nslots " + al_str(imm))];
      } else {
        const pfl = xavHiSet(xavFlagSet(xavFlagSet(f4, 2n), 512n), imm);
        return [true, xavAmirMkSt(
          nrsp,
          imm,
          (((metaNgc > 0n) && (imm < metaNgc)) ? xavFlagSet(pfl, 1024n) : pfl),
          am1,
          b1,
          vk,
          rslots,
          soffs1,
          aux1,
          nfx,
          fpm1
        ), null];
      }
    } else if ((al_truthy(framed) &&
      al_truthy(hasPushi) &&
      ((poff > -16n) ||
        al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, al_wrap((poff + 8n))))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: push-i overwrites protected frame slot")];
    } else {
      const nfl = xavFlagClr(f4, 512n);
      const nrslots = (
        (al_truthy(framed) && (poff <= -16n))
          ? (al_equal(imm, 7n) ? mapPut(rslots, poff, sym("nfx")) : (al_equal(al_mod(imm, 8n), 0n) ? (rslots.has(poff) ? mapDel(rslots, poff) : rslots) : mapPut(rslots, poff, true)))
          : rslots
      );
      return [true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else if ((op === 19n)) {
    const r = nth(1n, ins);
    const nrsp = al_wrap((rsp + 8n));
    if ((r === 4n)) {
      return [null, st, (fnName + "@" + al_str(idx) + ": forbidden pop rsp")];
    } else if ((nrsp > 0n)) {
      return [null, st, (fnName + "@" + al_str(idx) + ": pop underflow (rsp > 0)")];
    } else if (((r === 5n) && ((!al_truthy(rbpSaved)) || (!(rsp === -8n))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": non-canonical pop rbp")];
    } else if ((al_truthy(framed) &&
      al_truthy((
        al_truthy(hasPushi)
          ? (
            (nrsp > -16n)
              ? true
              : (
                ((nhi > 0n) && (nrsp > al_wrap((-8n * al_wrap((nhi + 2n))))))
                  ? true
                  : xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, al_wrap((nrsp + 8n)))
              )
          )
          : al_bool((nrsp > -8n))
      )))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: pop rises into protected frame slot")];
    } else if ((al_truthy(rbpSaved) && (!(r === 5n)) && (nrsp > -8n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: pop rises above saved rbp slot")];
    } else {
      const poff = al_wrap((rsp + 8n));
      const rtag = ((al_truthy(framed) && (poff <= -16n)) ? rslots.get(poff) : null);
      const nfl = ((r === 5n) ? xavFlagClr(f4, 2623n) : xavFlagClr(f4, 512n));
      const nsoffs = ((r === 5n) ? new Map() : soffs1);
      const nrslots = ((al_truthy(framed) && rslots.has(poff)) ? mapDel(rslots, poff) : rslots);
      const popVk = (((r === 5n) || (!al_truthy(framed))) ? 2n : ((poff > -16n) ? 2n : ((al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))) ? 1n : (al_eq(rtag, sym("uninit")) ? (
        ((!(al_truthy(xavFlagP(f4, 1024n)))) ||
          al_truthy(xavAmirIsGcSlotP(framed, hasPushi, nhi, poff)))
          ? 2n
          : 3n
      ) : ((!(rtag === null)) ? 2n : 3n)))));
      const nnfx = xavNfxPut(
        nfx,
        r,
        (
          al_truthy(framed)
            ? (al_bool((!(r === 5n))) && (al_bool((poff <= -16n)) && al_eq(rtag, sym("nfx"))))
            : null
        )
      );
      return [true, xavAmirMkSt(
        nrsp,
        nslots,
        nfl,
        am1,
        b1,
        xavVkSet(vk, r, popVk),
        nrslots,
        nsoffs,
        aux1,
        nnfx,
        ((r === 5n) ? xavAmirNhrTeardownFpm(fpm1) : fpm1)
      ), null];
    }
  } else {
    return null;
  }
}

/** Transfer for the rsp/rbp frame moves (mov rbp,rsp / mov rsp,rbp) and rsp arithmetic (sub/add rsp, k). */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} wmask */
function xavAmirStepRsp(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const nfx = nth(9n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const rbpSaved = xavFlagP(flags, 4n);
  const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const f4 = al_at(nx, 0n);
  const soffs1 = al_at(nx, 1n);
  const am1 = al_at(nx, 2n);
  const b1 = al_at(nx, 3n);
  const aux1 = al_at(nx, 4n);
  const fpm1 = al_at(nx, 5n);
  if (((op === 1n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === 4n))) {
    return [true, xavAmirMkSt(rsp, nslots, xavFlagSet(f4, 1n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
  } else if (((op === 1n) && (nth(1n, ins) === 4n) && (nth(2n, ins) === 5n))) {
    if ((!(al_truthy(framed) && al_truthy(rbpSaved)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": illegal mov rsp, rbp")];
    } else {
      return [true, xavAmirMkSt(
        -8n,
        nslots,
        xavFlagClr(f4, 2619n),
        am1,
        b1,
        vk,
        new Map(),
        new Map(),
        aux1,
        nfx,
        xavAmirNhrTeardownFpm(fpm1)
      ), null];
    }
  } else if (((op === 12n) && (nth(1n, ins) === 4n))) {
    const k = nth(2n, ins);
    if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: framed prologue missing push-i nslots")];
    } else if (((k < 0n) || (!((k & 7n) === 0n)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": invalid sub rsp, " + al_str(k))];
    } else {
      const nrsp = al_wrap((rsp - k));
      const nrslots0 = (
        (al_truthy(framed) && al_truthy(hasPushi) && (nslots > 0n))
          ? xavAmirTaintGcRange(al_wrap((nrsp + 8n)), al_wrap((rsp + 8n)), gcLo, rslots)
          : rslots
      );
      const nrslots = (
        al_truthy(framed)
          ? xavAmirUninitBelowWindow(al_wrap((nrsp + 8n)), al_wrap((rsp + 8n)), nslots, nrslots0, null)
          : nrslots0
      );
      return [true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else if (((op === 11n) && (nth(1n, ins) === 4n))) {
    const k = nth(2n, ins);
    const nrsp = al_wrap((rsp + k));
    if (((k < 0n) ||
      (!((k & 7n) === 0n)) ||
      (nrsp > 0n) ||
      (al_truthy(rbpSaved) && (nrsp > -8n)) ||
      (al_truthy(framed) &&
        al_truthy((
          al_truthy(hasPushi)
            ? (
              (nrsp > -16n)
                ? true
                : (
                  ((nhi > 0n) && (nrsp > al_wrap((-8n * al_wrap((nhi + 2n))))))
                    ? true
                    : xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, al_wrap((nrsp + 8n)))
                )
            )
            : al_bool((nrsp > -8n))
        ))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": invalid add rsp, " + al_str(k))];
    } else {
      return [true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else {
    return null;
  }
}

/** Transfer for call (9) / call-r (59): R1 and R4 checks at the safepoint, then the post-call clobbered state. */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} wmask */
function xavAmirStepCall(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const nfx = nth(9n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const strictNoalloc = nth(0n, rtTbls);
  const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const f4 = al_at(nx, 0n);
  const soffs1 = al_at(nx, 1n);
  const am1 = al_at(nx, 2n);
  const b1 = al_at(nx, 3n);
  const aux1 = al_at(nx, 4n);
  if (((op === 9n) || (op === 59n))) {
    const tgt = ((op === 9n) ? nth(1n, ins) : null);
    const isTrap = ((!(tgt === null)) ? xavTrapLabelP(tgt) : null);
    const isGcCall = (
      al_bool((!al_truthy(isTrap))) &&
      (al_bool((tgt === null)) || al_bool((!strictNoalloc.has(tgt))))
    );
    if (((rsp > 0n) || (!((rsp & 7n) === 0n)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": unaligned/positive rsp=" + al_str(rsp) + " at call")];
    } else if (((op === 59n) && (!((al_map_get_or(fpm, 36n, 0n) & xavBit(nth(1n, ins))) === 0n)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": forbidden indirect call-r to local code label")];
    } else if (((op === 9n) && al_truthy(xavAmirLlblRegP(fpm, xavAmirTrampTargetReg(tgt))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": forbidden indirect transfer through " + tgt + " to local code label in " + xavRegName(xavAmirTrampTargetReg(tgt)))];
    } else if ((al_truthy(isTrap) &&
      al_equal(tgt, "rt_unwind_return") &&
      (!(al_equal(xavAmirDeliverErr(st, 1n), ""))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": " + xavAmirDeliverErr(st, 1n))];
    } else if (al_truthy(xavAmirNhrUnsavedDeclP(fpm))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: call/trap " + ((tgt === null) ? "<indirect>" : tgt) + " before declared r12/r13 save")];
    } else if (((fpm.has(38n) || al_truthy(xavAmirNhrDirtyP(fpm))) &&
      (!al_truthy(isTrap)) &&
      al_truthy((() => {
        const mirNhr = ((xavListLen(rtTbls) > 5n) ? nth(5n, rtTbls) : null);
        return (
          al_bool((op === 59n)) ||
          al_bool((!(stringp(tgt) &&
            (al_truthy(xavAmirRtNhrSafeP(tgt, strictNoalloc)) || ((!(mirNhr === null)) && mirNhr.has(tgt))))))
        );
      })()))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: heap-register-clobbering call " + ((tgt === null) ? "<indirect>" : tgt) + " while r12/r13 borrowed")];
    } else if ((al_truthy(isTrap) && (!(al_equal(xavAmirCallProvErr(op, tgt, st, fnName, idx), ""))))) {
      return [null, st, xavAmirCallProvErr(op, tgt, st, fnName, idx)];
    } else if (al_truthy(isTrap)) {
      return [true, st, null];
    } else if ((al_truthy(isGcCall) && (!(al_truthy(framed) && al_truthy(hasPushi))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: GC-capable call " + ((tgt === null) ? "<indirect>" : tgt) + " without counted frame header")];
    } else if ((al_truthy(isGcCall) &&
      (metaNgc > 0n) &&
      (nslots < metaNgc) &&
      (!(al_truthy(xavFlagP(f4, 1024n)))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: push-i nslots=" + al_str(nslots) + " smaller than required GC slots " + al_str(metaNgc))];
    } else if ((al_truthy(isGcCall) && (nhi > 0n) && (rsp > al_wrap((-8n * al_wrap((nhi + 2n))))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: nslots=" + al_str(nhi) + " exceeds allocated stack rsp=" + al_str(rsp))];
    } else if ((al_truthy(isGcCall) &&
      (nhi > 0n) &&
      al_truthy(xavAmirRslotsBadP(rslots, framed, hasPushi, nslots, nhi)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R1 violation: raw/uninit value live in GC-root slot at call " + ((tgt === null) ? "<indirect>" : tgt))];
    } else if ((al_truthy(isGcCall) &&
      (nhi > 0n) &&
      ((al_truthy(xavFlagP(f4, 8n)) && (xavVkGet(vk, 3n) === 2n)) ||
        (al_truthy(xavFlagP(f4, 16n)) && (xavVkGet(vk, 14n) === 2n)) ||
        (al_truthy(xavFlagP(f4, 32n)) && (xavVkGet(vk, 15n) === 2n))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R1 violation: raw unboxed value in callee-saved GC root reg at call " + ((tgt === null) ? "<indirect>" : tgt))];
    } else if ((al_truthy(isGcCall) &&
      al_truthy(xavFlagP(f4, 1024n)) &&
      al_truthy(framed) &&
      (metaNgc > 0n) &&
      (!(al_equal(xavAmirFpmUncountedGcErr(fpm, 0n, nslots, metaNgc, gcLo), ""))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": " + xavAmirFpmUncountedGcErr(fpm, 0n, nslots, metaNgc, gcLo))];
    } else if ((!(al_equal(xavAmirCallProvErr(op, ((op === 59n) ? nth(1n, ins) : tgt), st, fnName, idx), "")))) {
      return [null, st, xavAmirCallProvErr(op, ((op === 59n) ? nth(1n, ins) : tgt), st, fnName, idx)];
    } else {
      const [gset, _gclr, _xset, _xclr] = xavCallClobberMasks(tgt, rtTbls, new Map());
      const isAllocCall = (al_equal(tgt, "rt_alloc") || al_equal(tgt, "rt_alloc_slow"));
      const isF64abiTgt = (stringp(tgt) ? xavStrEndsWithP(tgt, "$f64") : null);
      const isUserCall = ((!al_truthy(isF64abiTgt)) ? xavMvUserCallP(tgt) : null);
      const retVk = ((al_truthy(isF64abiTgt) || al_truthy(isAllocCall) || al_truthy(xavRtI64UnboxP(tgt))) ? 2n : 1n);
      const vk0 = xavVkClobberMaskLoop(vk, gset, 0n);
      const vk1a = xavVkSet(vk0, 0n, retVk);
      const vk1 = (
        (al_truthy(isUserCall) && (!(al_equal(tgt, "rt_b_funcall"))))
          ? xavVkSet(xavVkSet(xavVkSet(vk1a, 2n, 1n), 1n, 1n), 8n, 1n)
          : vk1a
      );
      const nam = (al_truthy(isGcCall) ? (al_truthy(isAllocCall) ? 4097n : 4096n) : ((am1 & 53256n) | 4096n));
      const nb1 = (al_truthy(isGcCall) ? 0n : (b1 & 53256n));
      const nauxFx = (() => {
        const csFx = ((aux1 >> 16n) & 49160n);
        if (al_truthy(xavRtFxRetP(tgt))) {
          return (csFx | 1n);
        } else {
          return csFx;
        }
      })();
      const naux = xavAmirPackAux(0n, nauxFx, 0n);
      const nnfx0 = (nfx & ((gset ^ 65535n) & 65535n));
      const nnfx = xavNfxPut(nnfx0, 0n, xavRtNonfxRetP(tgt));
      const nfpm = xavUbndDelMaskLoop(
        xavAmirLlblClr(
          xavFpmCatchChanged(xavFpmDelMask(fpm, (gset | 1n))),
          (al_equal(tgt, "rt_tail_guard_chk") ? 0n : 1n)
        ),
        (gset | 1n),
        0n
      );
      const nflCall = (() => {
        const fc = xavFlagClr(f4, 31232n);
        if (al_truthy(isUserCall)) {
          return xavFlagSet(fc, 16384n);
        } else {
          return fc;
        }
      })();
      return [true, xavAmirMkSt(
        rsp,
        nslots,
        nflCall,
        nam,
        nb1,
        vk1,
        (
          (al_truthy(isGcCall) && al_truthy(framed) && al_truthy(xavFlagP(f4, 1024n)))
            ? xavAmirUninitBelowWindow(al_wrap((rsp + 8n)), -8n, nslots, rslots, true)
            : rslots
        ),
        soffs1,
        naux,
        nnfx,
        nfpm
      ), null];
    }
  } else {
    return null;
  }
}

/**
 * Transfer for conditional tail jcc, ret (21), jmp (7/8) and jmp-r (60) R3 checks; every other instruction updates
 * the value kinds and raw slots (xav-amir-update-vkind).
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} wmask */
function xavAmirStepCtl(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls, nx, wmask) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const amask = nth(3n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const aux = nth(8n, st);
  const nfx = nth(9n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const rbpSaved = xavFlagP(flags, 4n);
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const f4 = al_at(nx, 0n);
  const soffs1 = al_at(nx, 1n);
  const am1 = al_at(nx, 2n);
  const b1 = al_at(nx, 3n);
  const aux1 = al_at(nx, 4n);
  const fpm1 = al_at(nx, 5n);
  const mvCmovP = al_at(nx, 6n);
  if ((((op === 5n) || (op === 6n)) &&
    al_equal(nth(2n, ins), "rt_unwind_return") &&
    (!(al_equal(xavAmirDeliverErr(st, 1n), ""))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": " + xavAmirDeliverErr(st, 1n))];
  } else if ((((op === 5n) || (op === 6n)) &&
    al_truthy(xavTrapLabelP(nth(2n, ins))) &&
    al_truthy(xavAmirNhrUnsavedDeclP(fpm)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: trap jump " + al_str(nth(2n, ins)) + " before declared r12/r13 save")];
  } else if ((((op === 5n) || (op === 6n)) &&
    (!(l2b.has(xavLblKey(nth(2n, ins))))) &&
    (!(al_equal(xavAmirCallProvErr(op, nth(2n, ins), st, fnName, idx), ""))))) {
    return [null, st, xavAmirCallProvErr(op, nth(2n, ins), st, fnName, idx)];
  } else if ((((op === 5n) || (op === 6n)) &&
    (!(l2b.has(xavLblKey(nth(2n, ins))))) &&
    (!(al_truthy(xavTrapLabelP(nth(2n, ins))))) &&
    ((!(rsp === 0n)) ||
      al_truthy(framed) ||
      al_truthy(rbpSaved) ||
      (!((f4 & 448n) === 0n)) ||
      al_truthy(xavAmirNhrDirtyP(fpm1)) ||
      pairp(al_map_get_or(fpm, 35n, null))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: conditional tail jcc to " + al_str(nth(2n, ins)) + ((!(rsp === 0n)) ? (" with rsp=" + al_str(rsp)) : ((al_truthy(framed) || al_truthy(rbpSaved)) ? " with unpopped frame" : (((!((f4 & 448n) === 0n)) || al_truthy(xavAmirNhrDirtyP(fpm1))) ? " with dirty callee-saved reg" : " with a catch record still installed"))))];
  } else if ((op === 21n)) {
    if ((!(rsp === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with non-zero rsp=" + al_str(rsp))];
    } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with unpopped frame")];
    } else if (((!((f4 & 448n) === 0n)) || al_truthy(xavAmirNhrDirtyP(fpm1)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with unrestored callee-saved reg")];
    } else if (pairp(al_map_get_or(fpm, 35n, null))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with a catch record still installed")];
    } else {
      return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else if (((op === 7n) || (op === 8n))) {
    const tgt = nth(1n, ins);
    if ((al_equal(tgt, "rt_unwind_return") && (!(al_equal(xavAmirDeliverErr(st, 1n), ""))))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": " + xavAmirDeliverErr(st, 1n))];
    } else if ((al_truthy(xavTrapLabelP(tgt)) && al_truthy(xavAmirNhrUnsavedDeclP(fpm)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: trap jump " + al_str(tgt) + " before declared r12/r13 save")];
    } else if (al_truthy(xavAmirLlblRegP(fpm, xavAmirTrampTargetReg(tgt)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": forbidden indirect transfer through " + tgt + " to local code label in " + xavRegName(xavAmirTrampTargetReg(tgt)))];
    } else if ((!(al_equal(xavAmirCallProvErr(op, tgt, st, fnName, idx), "")))) {
      return [null, st, xavAmirCallProvErr(op, tgt, st, fnName, idx)];
    } else if ((l2b.has(xavLblKey(tgt)) || al_truthy(xavTrapLabelP(tgt)))) {
      return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    } else if ((!(rsp === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with rsp=" + al_str(rsp))];
    } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with unpopped frame")];
    } else if (((!((f4 & 448n) === 0n)) || al_truthy(xavAmirNhrDirtyP(fpm1)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with dirty callee-saved reg")];
    } else if (pairp(al_map_get_or(fpm, 35n, null))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with a catch record still installed")];
    } else {
      return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else if ((op === 60n)) {
    if (al_truthy(isJtblLast)) {
      return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    } else if ((!((al_map_get_or(fpm, 36n, 0n) & xavBit(nth(1n, ins))) === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": forbidden indirect jmp-r to local code label")];
    } else if ((!(al_equal(xavAmirCallProvErr(op, nth(1n, ins), st, fnName, idx), "")))) {
      return [null, st, xavAmirCallProvErr(op, nth(1n, ins), st, fnName, idx)];
    } else if ((!(rsp === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with rsp=" + al_str(rsp))];
    } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with unpopped frame")];
    } else if (((!((f4 & 448n) === 0n)) || al_truthy(xavAmirNhrDirtyP(fpm1)))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with dirty callee-saved reg")];
    } else if (pairp(al_map_get_or(fpm, 35n, null))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with a catch record still installed")];
    } else {
      return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
    }
  } else {
    if ((!((wmask & 16n) === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to rsp")];
    } else if (al_truthy(mvCmovP)) {
      const d = nth(2n, ins);
      const s = nth(3n, ins);
      const nvk = xavVkSet(vk, d, 1n);
      const nnfx = xavNfxPut(nfx, d, al_or(xavNfxP(nfx, d), () => xavNfxP(nfx, s)));
      const cf0 = xavFpmDelMask(fpm1, xavBit(d));
      const cf1 = (fpm.has(s) ? mapPut(cf0, d, sym("raw")) : cf0);
      const cf2 = (fpm.has(al_wrap((s + 16n))) ? mapPut(cf1, al_wrap((d + 16n)), sym("raw")) : cf1);
      return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, nvk, rslots, soffs1, aux1, nnfx, cf2), null];
    } else {
      const [nvk0, nrslots, nnfx0] = xavAmirUpdateVkind(
  ins,
  prevIns,
  prevVk,
  prevAux,
  prevNfx,
  rsp,
  framed,
  hasPushi,
  nhi,
  amask,
  aux,
  vk,
  rslots,
  nfx,
  codeLbls,
  fpm
);
      const rawLd = xavAmirRawLoadP(ins, rsp, framed, xavFlagP(f4, 1024n), rslots, aux1, fpm);
      const nvk = (al_truthy(rawLd) ? xavVkSet(nvk0, xavAmirLoadDst(ins), 2n) : nvk0);
      const nnfx = (al_truthy(rawLd) ? xavNfxClr(nnfx0, xavAmirLoadDst(ins)) : nnfx0);
      return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), null];
    }
  }
}

/**
 * Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
 * value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
 * operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
 */
/** @param {bigint} vk @param {bigint} mask @param {bigint} r @returns {bigint} */
function xavVkFxMaskLoop(vk, mask, r) {
  if ((r >= 16n)) {
    return vk;
  } else {
    return xavVkFxMaskLoop((((mask & xavBit(r)) === 0n) ? vk : xavVkSet(vk, r, 1n)), mask, al_wrap((r + 1n)));
  }
}

/**
 * Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
 * frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), untagged heap-object
 * pointers (`aux >> 32`, field 8) and local code labels or exact label addresses (fpm keys 36, 37: a 16-byte aligned
 * label passes the guard yet is never a value) of state `st`.
 */
/** @param {bigint} mask @param {readonly unknown[]} st @returns {bigint} */
function xavFxVkMask(mask, st) {
  const fpm = nth(10n, st);
  const deny = (12336n | ((nth(3n, st) & 65535n) | (((nth(8n, st) >> 32n) & 65535n) | (al_map_get_or(fpm, 36n, 0n) | al_map_get_or(fpm, 37n, 0n)))));
  return xavFxVkMaskLoop((mask & (deny ^ 65535n)), fpm, 0n);
}

/** Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`. */
/** @param {bigint} mask @param {XaiFpMap} fpm @param {bigint} r @returns {bigint} */
function xavFxVkMaskLoop(mask, fpm, r) {
  if (((r >= 16n) || (al_len(fpm) === 0n))) {
    return mask;
  } else if (((!((mask & xavBit(r)) === 0n)) && fpm.has(r))) {
    return xavFxVkMaskLoop((mask ^ xavBit(r)), fpm, al_wrap((r + 1n)));
  } else {
    return xavFxVkMaskLoop(mask, fpm, al_wrap((r + 1n)));
  }
}

/** Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber. */
/** @param {bigint} vk @param {bigint} mask @param {bigint} r @returns {bigint} */
function xavVkClobberMaskLoop(vk, mask, r) {
  if ((r >= 16n)) {
    return vk;
  } else {
    const vk1 = ((!((mask & xavBit(r)) === 0n)) ? xavVkSet(vk, r, 2n) : vk);
    return xavVkClobberMaskLoop(vk1, mask, al_wrap((r + 1n)));
  }
}

/**
 * Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
 * with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
 */
/** @param {readonly unknown[]} ins @param {boolean} mvCntOk @param {bigint} vk @returns {boolean} */
function xavAmirMvCmovOkP(prevIns, ins, mvCntOk, vk) {
  return (
    al_truthy(mvCntOk)
      ? (
        (!(prevIns === null))
          ? (
            (head(prevIns) === 10n)
              ? (
                (nth(1n, prevIns) === 11n)
                  ? (
                    (head(ins) === 76n)
                      ? (
                        al_equal(nth(1n, ins), "le")
                          ? (
                            (xavVkGet(vk, nth(3n, ins)) === 1n)
                              ? (() => {
                                const k = nth(2n, prevIns);
                                const d = nth(2n, ins);
                                return (
                                  (al_bool((k === 1n)) && al_bool((d === 2n))) ||
                                  ((al_bool((k === 2n)) && al_bool((d === 1n))) || (al_bool((k === 3n)) && al_bool((d === 8n))))
                                );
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
  );
}

/**
 * Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
 * proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk @returns {boolean} */
function xavAmirFallthroughMvMarkerP(imap, s, e, l2b, fallBlk) {
  return (
    (al_wrap((e - s)) >= 3n)
      ? (() => {
        const i2 = al_at(imap, al_wrap((e - 3n)));
        const i1 = al_at(imap, al_wrap((e - 2n)));
        const i0 = al_at(imap, al_wrap((e - 1n)));
        return (
          (head(i2) === 70n)
            ? (
              (nth(2n, i2) === 224n)
                ? (
                  (head(i1) === 22n)
                    ? (
                      (nth(1n, i1) === nth(1n, i2))
                        ? (
                          (nth(2n, i1) === 4n)
                            ? (
                              ((head(i0) === 5n) || (head(i0) === 6n))
                                ? (
                                  al_equal(nth(1n, i0), "ne")
                                    ? (() => {
                                      const tgt = nth(2n, i0);
                                      return al_or(
                                        xavTrapLabelP(tgt),
                                        () => (() => {
                                          const tk = xavLblKey(tgt);
                                          return (al_bool(l2b.has(tk)) && al_bool((!(l2b.get(tk) === fallBlk))));
                                        })()
                                      );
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
        );
      })()
      : null
  );
}

/**
 * Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
 * proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @returns {boolean} */
function xavAmirFallthroughCatchPtrP(imap, s, e) {
  return (
    al_bool((al_wrap((e - s)) >= 3n)) &&
    (
      al_equal(al_at(imap, al_wrap((e - 3n))), [70n, 9n, 208n]) &&
      (
        al_equal(al_at(imap, al_wrap((e - 2n))), [10n, 9n, 0n]) &&
        al_equal(al_at(imap, al_wrap((e - 1n))), [5n, "e", "rt_unwind_return"])
      )
    )
  );
}

/**
 * Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
 * that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
 */
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @returns {boolean} */
function xavAmirCatchArenaUnwindP(imap, idx, end) {
  return (
    al_bool((al_wrap((idx + 20n)) === end)) &&
    (
      al_equal(al_at(imap, idx), [18n, 7n]) &&
      (
        al_equal(al_at(imap, al_wrap((idx + 1n))), [18n, 2n]) &&
        (
          al_equal(al_at(imap, al_wrap((idx + 2n))), [18n, 1n]) &&
          (
            al_equal(al_at(imap, al_wrap((idx + 3n))), [18n, 8n]) &&
            (
              al_equal(al_at(imap, al_wrap((idx + 4n))), [18n, 9n]) &&
              (
                al_equal(al_at(imap, al_wrap((idx + 5n))), [1n, 10n, 4n]) &&
                (
                  al_equal(al_at(imap, al_wrap((idx + 6n))), [31n, 4n, -16n]) &&
                  (
                    al_equal(al_at(imap, al_wrap((idx + 7n))), [18n, 10n]) &&
                    (
                      al_equal(al_at(imap, al_wrap((idx + 8n))), [12n, 4n, 8n]) &&
                      (
                        al_equal(al_at(imap, al_wrap((idx + 9n))), [2n, 7n, 9n, 8n]) &&
                        (
                          al_equal(al_at(imap, al_wrap((idx + 10n))), [1n, 6n, 9n]) &&
                          (
                            al_equal(al_at(imap, al_wrap((idx + 11n))), [9n, "rt_arena_unwind_to"]) &&
                            (
                              al_equal(al_at(imap, al_wrap((idx + 12n))), [11n, 4n, 8n]) &&
                              (
                                al_equal(al_at(imap, al_wrap((idx + 13n))), [19n, 10n]) &&
                                (
                                  al_equal(al_at(imap, al_wrap((idx + 14n))), [1n, 4n, 10n]) &&
                                  (
                                    al_equal(al_at(imap, al_wrap((idx + 15n))), [19n, 9n]) &&
                                    (
                                      al_equal(al_at(imap, al_wrap((idx + 16n))), [19n, 8n]) &&
                                      (
                                        al_equal(al_at(imap, al_wrap((idx + 17n))), [19n, 1n]) &&
                                        (
                                          al_equal(al_at(imap, al_wrap((idx + 18n))), [19n, 2n]) &&
                                          al_equal(al_at(imap, al_wrap((idx + 19n))), [19n, 7n])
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

/**
 * Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
 * publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
 */
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @returns {boolean} */
function xavAmirCatchRetTailP(imap, idx, end) {
  return (
    (al_wrap((idx + 11n)) === end)
      ? (
        al_truthy((() => {
          const i0 = al_at(imap, idx);
          return (
            pairp(i0) &&
            (
              al_bool((xavListLen(i0) === 3n)) &&
              (
                al_equal(head(i0), 4n) &&
                (
                  al_equal(nth(1n, i0), 11n) &&
                  (
                    numberp(nth(2n, i0)) &&
                    (
                      al_bool((!(f64p(nth(2n, i0))))) &&
                      (al_bool((nth(2n, i0) >= 2n)) && al_bool((nth(2n, i0) <= 8n)))
                    )
                  )
                )
              )
            )
          );
        })())
          ? (
            al_equal(al_at(imap, al_wrap((idx + 1n))), [71n, 216n, 11n]) &&
            (
              al_equal(al_at(imap, al_wrap((idx + 2n))), [2n, 10n, 9n, 16n]) &&
              (
                al_equal(al_at(imap, al_wrap((idx + 3n))), [71n, 224n, 10n]) &&
                (
                  al_equal(al_at(imap, al_wrap((idx + 4n))), [2n, 10n, 9n, 0n]) &&
                  (
                    al_equal(al_at(imap, al_wrap((idx + 5n))), [71n, 208n, 10n]) &&
                    (
                      al_equal(al_at(imap, al_wrap((idx + 6n))), [2n, 5n, 9n, 8n]) &&
                      (
                        al_equal(al_at(imap, al_wrap((idx + 7n))), [2n, 4n, 9n, 16n]) &&
                        (
                          al_equal(al_at(imap, al_wrap((idx + 8n))), [2n, 11n, 9n, 24n]) &&
                          (
                            al_equal(al_at(imap, al_wrap((idx + 9n))), [1n, 0n, 7n]) &&
                            al_equal(al_at(imap, al_wrap((idx + 10n))), [60n, 11n])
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
      )
      : null
  );
}

/**
 * Raw-slot map without its 'fx proofs (they become clean, i.e. tagged), for the registration edge of a handler
 * (xav-amir-exec-blk): no fixnum proof from where its address was materialized may outlive a later store.
 */
/** @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavRslotsDropFx(rslots) {
  if ((al_len(rslots) === 0n)) {
    return rslots;
  } else {
    return xavRslotsDropFxLoop(mapKeys(rslots), rslots);
  }
}

/** Delete the 'fx entries among keys `ks` of `rslots`. */
/** @param {XaiIntList} ks @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavRslotsDropFxLoop(ks, rslots) {
  if ((ks === null)) {
    return rslots;
  } else if (al_eq(rslots.get(head(ks)), sym("fx"))) {
    return xavRslotsDropFxLoop(tail(ks), mapDel(rslots, head(ks)));
  } else {
    return xavRslotsDropFxLoop(tail(ks), rslots);
  }
}

/**
 * Lea-rip entry `(r L rsp)` of register `r` in `lrip`: `r` still holds label L's raw address from an earlier same-block
 * `lea-rip` executed at entry_rsp-relative `rsp`, or nil.
 */
/** @param {readonly unknown[]} lrip @param {bigint} r */
function xavAmirLripEnt(lrip, r) {
  if ((lrip === null)) {
    return null;
  } else if ((head(head(lrip)) === r)) {
    return head(lrip);
  } else {
    return xavAmirLripEnt(tail(lrip), r);
  }
}

/** Keep the lea-rip provenance entries whose register is outside the write mask `wm`. */
/** @param {readonly unknown[]} lrip @param {bigint} wm @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavAmirLripKill(lrip, wm, acc) {
  if ((lrip === null)) {
    return reverse(acc);
  } else if (((wm & xavBit(head(head(lrip)))) === 0n)) {
    return xavAmirLripKill(tail(lrip), wm, cons(head(lrip), acc));
  } else {
    return xavAmirLripKill(tail(lrip), wm, acc);
  }
}

/**
 * Advance same-block lea-rip provenance across `ins`, executed at entry_rsp-relative `rsp`: drop every register `ins`
 * may write (fail-closed superset, all registers on calls and unknown ops), then record `(15 r L)` as `(r L rsp)`: `r`
 * holds label L's raw address (a named label or a numbered local code label), materialized where rsp was `rsp`.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} lrip @param {bigint} rsp @returns {readonly unknown[]} */
function xavAmirLripStep(ins, lrip, rsp) {
  const wm = xavGprWriteSuperset(ins);
  const kept = (((lrip === null) || (wm === 0n)) ? lrip : xavAmirLripKill(lrip, wm, null));
  if (((head(ins) === 15n) &&
    numberp(nth(1n, ins)) &&
    (stringp(nth(2n, ins)) || numberp(nth(2n, ins))))) {
    return cons([nth(1n, ins), nth(2n, ins), rsp], kept);
  } else {
    return kept;
  }
}

/**
 * Previous instruction handed to the static-object tagging rules and the catch-record handler check: when `ins` tags
 * (lea-rm 14 / add-ri 11) or stores (mov-mr 3) a register that still holds a lea-rip raw address from earlier in the
 * block (a scheduler or the Rule-5d move commute may slot independent instructions in between), the synthetic adjacent
 * `(15 r L rsp)`, whose 4th element is the rsp at that lea-rip (the rsp of the catch edge it emitted); otherwise the
 * real previous instruction.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} lrip */
function xavAmirLripPrev(ins, prevIns, lrip) {
  if ((lrip === null)) {
    return prevIns;
  } else {
    const op = head(ins);
    const r = ((op === 14n) ? nth(2n, ins) : ((op === 11n) ? nth(1n, ins) : ((op === 3n) ? nth(3n, ins) : -1n)));
    const ent = ((r < 0n) ? null : xavAmirLripEnt(lrip, r));
    if ((ent === null)) {
      return prevIns;
    } else {
      return [15n, r, nth(1n, ent), nth(2n, ent)];
    }
  }
}

/** Advance `idx` past any leading `(0 lbl)` label pseudo-instructions inside `[idx, end)`. */
// local
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @returns {bigint} */
function xavAmirSkipLbls(imap, idx, end) {
  if (((idx < end) && (head(al_at(imap, idx)) === 0n))) {
    return xavAmirSkipLbls(imap, al_wrap((idx + 1n)), end);
  } else {
    return idx;
  }
}

/**
 * Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting the catch edges of its throw points
 * into the handler of the innermost catch record this function installed (xav-amir-throw-edge).
 * `next-tail-k` is the MV count (`2..8`) of the block's sole fallthrough `xav-amir-catch-ret-tail-p` successor (or `0`
 * when the successor is not an immediate catch-ret unwind tail, rejecting non-tail `xav-amir-catch-arena-unwind-p`).
 * `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
 * `jinfo` is `nil` or `(list load-idx tlbl span)` for verified jump-table blocks (enforcing `0 <= idx < span` pre-step).
 */
/** @param {bigint} idx @param {bigint} end @param {XaiInstVec} imap @param {readonly unknown[]} st @param {string} fnName @param {boolean} isJtbl @param {bigint} nextTailK @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {XaiEdgeList} catchEdges @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} lrip */
function xavAmirExecBlk(idx, end, imap, st, fnName, metaNgc, isJtbl, jinfo, nextTailK, l2b, rtTbls, codeLbls, catchEdges, prevIns, prevVk, prevAux, prevNfx, lrip) {
  if ((idx >= end)) {
    return [true, st, catchEdges, null];
  } else if ((al_truthy(xavAmirCatchArenaUnwindP(imap, idx, end)) &&
    al_truthy((() => {
      const rsp = nth(0n, st);
      const fl = nth(2n, st);
      const soffs = nth(7n, st);
      return (
        al_truthy(xavFlagP(fl, 2048n))
          ? (
            al_truthy(xavFlagP(fl, 1n))
              ? (
                al_truthy(xavFlagP(fl, 2n))
                  ? (
                    al_bool((!(al_truthy(xavFlagP(fl, 512n))))) &&
                    (
                      al_bool((rsp <= -16n)) &&
                      (
                        al_bool(((rsp & 7n) === 0n)) &&
                        al_bool((!(al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, al_wrap((rsp - 32n)), al_wrap((rsp + 8n)))))))
                      )
                    )
                  )
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    if ((nextTailK <= 0n)) {
      return [null, st, catchEdges, (fnName + "@" + al_str(idx) + ": h.catch-ret arena-unwind block must fall through directly to a catch-ret unwind tail")];
    } else {
      const derr = xavAmirDeliverErr(st, nextTailK);
      const fpm = nth(10n, st);
      const f0 = xavFpmCallClobber(fpm, 2049n, 0n);
      const f1 = xavFpmDelMask(f0, 1088n);
      const f2 = (fpm.has(9n) ? mapPut(f1, 6n, fpm.get(9n)) : f1);
      const f3 = (fpm.has(25n) ? mapPut(f2, 22n, fpm.get(25n)) : f2);
      const f4 = mapPut(f3, 10n, xavFpmAddOff(nth(0n, st), -40n));
      const nst = xavAmirMkSt(
        nth(0n, st),
        nth(1n, st),
        xavFlagClr(nth(2n, st), 29184n),
        ((nth(3n, st) & 53256n) | 4096n),
        (nth(4n, st) & 53256n),
        xavVkClobberMaskLoop(nth(5n, st), 3137n, 0n),
        nth(6n, st),
        nth(7n, st),
        xavAmirPackAux(0n, ((nth(8n, st) >> 16n) & 49160n), 0n),
        (nth(9n, st) & 62398n),
        xavUbndDelMaskLoop(xavFpmCatchChanged(f4), 4039n, 0n)
      );
      if (al_equal(derr, "")) {
        return [true, nst, catchEdges, null];
      } else {
        return [null, st, catchEdges, (fnName + "@" + al_str(idx) + ": " + derr)];
      }
    }
  } else if ((al_truthy(xavAmirCatchRetTailP(imap, idx, end)) &&
    al_truthy((() => {
      const rsp = nth(0n, st);
      const fl = nth(2n, st);
      return (
        al_truthy(xavFlagP(fl, 2048n))
          ? (
            al_truthy(xavFlagP(fl, 1n))
              ? (
                al_truthy(xavFlagP(fl, 2n))
                  ? (
                    al_bool((!(al_truthy(xavFlagP(fl, 512n))))) &&
                    (al_bool((rsp <= 0n)) && al_bool(((rsp & 7n) === 0n)))
                  )
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    const derr = xavAmirDeliverErr(st, nth(2n, al_at(imap, idx)));
    if ((!(al_equal(derr, "")))) {
      return [null, st, catchEdges, (fnName + "@" + al_str(idx) + ": " + derr)];
    } else {
      const [tok, tedges, terr] = xavAmirThrowEdge(al_at(imap, idx), st, st, true, l2b, fnName, idx, catchEdges);
      if ((tok === null)) {
        return [null, st, catchEdges, terr];
      } else {
        return [true, st, tedges, null];
      }
    }
  } else {
    const ins = al_at(imap, idx);
    const isLast = al_bool((idx === al_wrap((end - 1n))));
    const curVk = nth(5n, st);
    const curAux = nth(8n, st);
    const curNfx = nth(9n, st);
    const jberr = (
      (pairp(jinfo) && (idx === nth(0n, jinfo)))
        ? xavAmirJtblBoundsErr(ins, st, nth(1n, jinfo), nth(2n, jinfo), fnName, idx)
        : ""
    );
    if ((!(al_equal(jberr, "")))) {
      return [null, st, catchEdges, jberr];
    } else {
      const [ok, nst0, err] = xavAmirStepInst(ins, xavAmirLripPrev(ins, prevIns, lrip), prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, (al_truthy(isLast) ? isJtbl : null), l2b, rtTbls, codeLbls);
      if ((ok === null)) {
        return [null, st, catchEdges, err];
      } else {
        const nst1 = xavAmirLlblRawSt(nst0);
        const nfpmU = xavUbndStepInst(ins, nth(10n, nst1));
        const nst = xavAmirMkSt(
          nth(0n, nst1),
          nth(1n, nst1),
          nth(2n, nst1),
          nth(3n, nst1),
          nth(4n, nst1),
          nth(5n, nst1),
          nth(6n, nst1),
          nth(7n, nst1),
          nth(8n, nst1),
          nth(9n, nst1),
          nfpmU
        );
        const [tok, ce1, terr] = xavAmirThrowEdge(ins, st, nst, null, l2b, fnName, idx, catchEdges);
        if ((tok === null)) {
          return [null, st, catchEdges, terr];
        } else {
          const ce2 = (
            ((head(ins) === 15n) &&
              l2b.has(xavLblKey(nth(2n, ins))) &&
              (l2b.get(xavLblKey(nth(2n, ins))) > 0n))
              ? cons(
                cons(
                  l2b.get(xavLblKey(nth(2n, ins))),
                  xavAmirHandlerSt(
                    xavAmirMkSt(
                      nth(0n, nst),
                      nth(1n, nst),
                      nth(2n, nst),
                      nth(3n, nst),
                      nth(4n, nst),
                      nth(5n, nst),
                      xavRslotsDropFx(nth(6n, nst)),
                      nth(7n, nst),
                      nth(8n, nst),
                      nth(9n, nst),
                      nth(10n, nst)
                    ),
                    nth(0n, st),
                    al_map_get_or(nth(10n, st), 35n, null)
                  )
                ),
                ce1
              )
              : ce1
          );
          return xavAmirExecBlk(al_wrap((idx + 1n)), end, imap, nst, fnName, metaNgc, isJtbl, jinfo, nextTailK, l2b, rtTbls, codeLbls, ce2, ins, curVk, curAux, curNfx, xavAmirLripStep(ins, lrip, nth(0n, st)));
        }
      }
    }
  }
}

/** Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist. */
/** @param {XaiEdgeList} edges @param {XaiStateMap} inStates @param {XaiIntList} wl @param {string} fnName */
function xavAmirPropEdges(edges, inStates, wl, fnName) {
  if ((edges === null)) {
    return [true, inStates, wl, null];
  } else {
    const e = head(edges);
    const tgt = head(e);
    const st = tail(e);
    if ((!inStates.has(tgt))) {
      return xavAmirPropEdges(tail(edges), mapPut(inStates, tgt, st), cons(tgt, wl), fnName);
    } else {
      const [ok, mrg] = xavAmirStMerge(inStates.get(tgt), st, fnName, tgt);
      if ((ok === null)) {
        return [null, inStates, wl, mrg];
      } else if (al_truthy(xavAmirStEqP(inStates.get(tgt), mrg))) {
        return xavAmirPropEdges(tail(edges), inStates, wl, fnName);
      } else {
        return xavAmirPropEdges(tail(edges), mapPut(inStates, tgt, mrg), cons(tgt, wl), fnName);
      }
    }
  }
}

/**
 * Recognize AIR switch jump-table dispatch:
 *   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
 * The table may also sit behind an XAO object prefix (`std_xjtbl_1`, xav-amir-user-ns-p), which xav-amir-block-succs
 * then rejects as another unit's table.
 * Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!). The table load must
 * be the plain 4-operand form (a displacement would read past the table), and no instruction between it and the
 * `jmp dst` may write dst: xav-gpr-write-superset fails closed on calls, call-r and unknown ops (whose GPR write mask
 * is 0 in the rw tables), and a syscall or `rep movs` aborts the match outright, so the jump goes through the table
 * word the load produced.
 */
/** @param {XaiInstVec} imap @param {bigint} startIdx @param {bigint} curIdx @param {bigint} dstReg @param {bigint} rem */
function xavAmirJtblFindMov(imap, startIdx, curIdx, dstReg, rem) {
  if (((curIdx < startIdx) || (rem < 0n))) {
    return null;
  } else {
    const ins = al_at(imap, curIdx);
    const op = head(ins);
    if (((op === 44n) && (nth(1n, ins) === dstReg))) {
      if (((curIdx > startIdx) && (xavListLen(ins) === 4n))) {
        const i2 = al_at(imap, al_wrap((curIdx - 1n)));
        if (((head(i2) === 15n) &&
          (nth(1n, i2) === nth(2n, ins)) &&
          stringp(nth(2n, i2)) &&
          al_truthy(xavAmirUserNsP(nth(2n, i2), "xjtbl_")))) {
          return nth(2n, i2);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (((op === 9n) || (op === 59n) || (op === 53n) || (op === 54n) || (op === 55n))) {
      return null;
    } else if ((!((xavGprWriteSuperset(ins) & xavBit(dstReg)) === 0n))) {
      return null;
    } else {
      return xavAmirJtblFindMov(imap, startIdx, al_wrap((curIdx - 1n)), dstReg, al_wrap((rem - 1n)));
    }
  }
}

/** Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors. */
/** @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {XaiIntList} acc @returns {XaiIntList} */
function xavAmirCollectXjtaLoop(llist, l2b, acc) {
  if ((llist === null)) {
    return acc;
  } else {
    const lbl = head(llist);
    if ((stringp(lbl) &&
      (al_truthy(xavStrStartsWithP(lbl, "xjta_")) || al_truthy(xavStrStartsWithP(lbl, "xjtd_"))))) {
      return xavAmirCollectXjtaLoop(tail(llist), l2b, cons(l2b.get(xavLblKey(lbl)), acc));
    } else {
      return xavAmirCollectXjtaLoop(tail(llist), l2b, acc);
    }
  }
}

/**
 * Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
 * if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
 */
/** @param {string} tlbl @param {XaiStrIntMap} l2b @param {string} fnName @param {XaiIntSet} bseen @param {XaiIntList} bids @param {XaiStrSet} claimed */
function xavAmirResolveJtblTgts(tgts, tlbl, l2b, fnName, bseen, bids, claimed) {
  if ((tgts === null)) {
    return [true, null, reverse(bids), claimed];
  } else {
    const tgt = head(tgts);
    const k = xavLblKey(tgt);
    if ((!l2b.has(k))) {
      return [null, (fnName + ": jump table " + tlbl + " references unknown local label " + tgt), null, claimed];
    } else {
      const bid = l2b.get(k);
      const claimed1 = mapPut(claimed, k, true);
      if (bseen.has(bid)) {
        return xavAmirResolveJtblTgts(tail(tgts), tlbl, l2b, fnName, bseen, bids, claimed1);
      } else {
        return xavAmirResolveJtblTgts(tail(tgts), tlbl, l2b, fnName, mapPut(bseen, bid, true), cons(bid, bids), claimed1);
      }
    }
  }
}

/**
 * Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
 * 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
 */
/** @param {XaiStrIntMap} l2b @param {string} fnName @param {XaiJtblMap} jmap @param {XaiStrSet} claimed */
function xavAmirBuildJtblMap(jtbls, l2b, fnName, jmap, claimed) {
  if ((jtbls === null)) {
    return [true, null, jmap, claimed];
  } else {
    const jt = head(jtbls);
    const tlbl = head(jt);
    if (jmap.has(tlbl)) {
      return [null, (fnName + ": duplicate jump-table metadata for " + tlbl), jmap, claimed];
    } else {
      const [ok, err, bids, claimed1] = xavAmirResolveJtblTgts(tail(jt), tlbl, l2b, fnName, new Map(), null, claimed);
      if ((ok === null)) {
        return [null, err, jmap, claimed1];
      } else {
        return xavAmirBuildJtblMap(tail(jtbls), l2b, fnName, mapPut(jmap, tlbl, bids), claimed1);
      }
    }
  }
}

/** Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata. */
/** @param {readonly unknown[]} llist @param {XaiStrSet} claimed @param {string} fnName */
function xavAmirCheckUnclaimedJtblLbls(llist, claimed, fnName) {
  if ((llist === null)) {
    return null;
  } else {
    const lbl = head(llist);
    if ((stringp(lbl) &&
      (al_truthy(xavStrStartsWithP(lbl, "xjta_")) || al_truthy(xavStrStartsWithP(lbl, "xjtd_"))) &&
      (!claimed.has(xavLblKey(lbl))))) {
      return (fnName + ": jump-table target label " + lbl + " is unaccounted for in jump-table metadata");
    } else {
      return xavAmirCheckUnclaimedJtblLbls(tail(llist), claimed, fnName);
    }
  }
}

/** Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG. */
/** @param {XaiStrList} keys @param {XaiStrSet} seenJtbls @param {string} fnName */
function xavAmirCheckUnreachedJtbls(keys, seenJtbls, fnName) {
  if ((keys === null)) {
    return null;
  } else if ((!seenJtbls.has(head(keys)))) {
    return (fnName + ": jump table " + head(keys) + " in metadata is never reached by any verified dispatch");
  } else {
    return xavAmirCheckUnreachedJtbls(tail(keys), seenJtbls, fnName);
  }
}

/**
 * Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
 * verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
 * `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
 */
/** @param {bigint} b @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap */
function xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap) {
  const br = bmap.get(b);
  const s = nth(0n, br);
  const e = nth(1n, br);
  const lastIdx = al_wrap((e - 1n));
  const ins = al_at(imap, lastIdx);
  const op = head(ins);
  if ((op === 60n)) {
    const tlbl = xavAmirJtblFindMov(imap, s, al_wrap((lastIdx - 1n)), nth(1n, ins), 3n);
    if (((!(tlbl === null)) && (!(al_truthy(xavStrStartsWithP(tlbl, "xjtbl_")))))) {
      return [null, null, (fnName + "@" + al_str(lastIdx) + ": jump-table dispatch through another unit's table " + tlbl), null];
    } else if ((!(tlbl === null))) {
      if (al_truthy(hasJtblMeta)) {
        if ((!jtblMap.has(tlbl))) {
          return [null, null, (fnName + "@" + al_str(lastIdx) + ": jump-table dispatch " + tlbl + " missing from jump-table metadata"), null];
        } else {
          const js = jtblMap.get(tlbl);
          if ((js === null)) {
            return [null, null, (fnName + "@" + al_str(lastIdx) + ": empty jump-table target list for " + tlbl), null];
          } else {
            return [js, true, null, tlbl];
          }
        }
      } else {
        return [null, null, (fnName + "@" + al_str(lastIdx) + ": jump-table dispatch " + tlbl + " missing jump-table metadata"), null];
      }
    } else {
      return [null, null, null, null];
    }
  } else {
    const [succs, isJtbl, fallErr] = xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName);
    return [succs, isJtbl, fallErr, null];
  }
}

/**
 * Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
 * slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
 * / `mv-marker-ok` (4096) along `fall-blk`.
 */
/** @param {XaiIntList} succs @param {readonly unknown[]} st @param {bigint} fallBlk @param {bigint} fxBlk @param {bigint} fxMask @param {bigint} zBlk @param {bigint} zMask @param {boolean} catchFallP @param {boolean} mvFallP @param {XaiEdgeList} acc @returns {XaiEdgeList} */
function xavAmirMakeEdgesFx(succs, st, fallBlk, fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, acc) {
  if ((succs === null)) {
    return acc;
  } else {
    const sb = head(succs);
    const doFx1 = (al_bool((!(fxMask === 0n))) && al_bool((sb === fxBlk)));
    const doZ = (al_bool((!al_truthy(doFx1))) && (al_bool((!(zMask === 0n))) && al_bool((sb === zBlk))));
    const doFx = (al_truthy(doFx1) ? doFx1 : doZ);
    const em = (al_truthy(doFx1) ? fxMask : (al_truthy(doZ) ? zMask : 0n));
    const doCp = (al_truthy(catchFallP) ? al_bool((sb === fallBlk)) : null);
    const doMv = (al_truthy(mvFallP) ? al_bool((sb === fallBlk)) : null);
    const est = (
      (al_truthy(doFx) || al_truthy(doCp) || al_truthy(doMv))
        ? (() => {
          const fl0 = nth(2n, st);
          const fl1 = (al_truthy(doCp) ? xavFlagSet(fl0, 2048n) : fl0);
          const nfl = (al_truthy(doMv) ? xavFlagSet(fl1, 4096n) : fl1);
          const aux = nth(8n, st);
          const fvm = (al_truthy(doFx) ? xavFxVkMask(em, st) : 0n);
          const nfxm = ((fvm ^ 65535n) & 65535n);
          const naux = (
            al_truthy(doFx)
              ? xavAmirPackAux((aux & 65535n), (((aux >> 16n) & 65535n) | fvm), (((aux >> 32n) & 65535n) & nfxm))
              : aux
          );
          const nnfx = (al_truthy(doFx) ? (nth(9n, st) & nfxm) : nth(9n, st));
          const nvk = (al_truthy(doFx) ? xavVkFxMaskLoop(nth(5n, st), fvm, 0n) : nth(5n, st));
          const rtag = (
            (al_truthy(doFx1) && (!(fvm === 0n)) && (!(fxSlot === null)))
              ? (nth(6n, st)).get(fxSlot)
              : true
          );
          const nrs = (
            (al_truthy(doFx1) &&
              (!(fvm === 0n)) &&
              (!(fxSlot === null)) &&
              al_truthy(xavFlagP(fl0, 1n)) &&
              ((rtag === null) || al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))))
              ? mapPut(nth(6n, st), fxSlot, sym("fx"))
              : nth(6n, st)
          );
          return xavAmirMkSt(
            nth(0n, st),
            nth(1n, st),
            nfl,
            nth(3n, st),
            nth(4n, st),
            nvk,
            nrs,
            nth(7n, st),
            naux,
            nnfx,
            nth(10n, st)
          );
        })()
        : st
    );
    return xavAmirMakeEdgesFx(tail(succs), st, fallBlk, fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, cons(cons(sb, est), acc));
  }
}

/**
 * Target block of the zero edge of a catch-chain emptiness test ending block `[s, e)` (`cmp r, 0` or `test r, r`,
 * then `je`/`jne` between two local blocks) when `r` holds exactly gs:[208] ('ctop) in `st`, else -1. Never accepts
 * non-zero fixnum constants like `cmp r, 64` that `xav-zero-guard-edge` generalizes for fixnum-constant guards.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk @param {readonly unknown[]} st @returns {bigint} */
function xavAmirCemptyBlk(imap, s, e, l2b, fallBlk, st) {
  const i0 = al_wrap((e - 1n));
  if ((i0 < al_wrap((s + 1n)))) {
    return -1n;
  } else {
    const ins0 = al_at(imap, i0);
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    const op0 = head(ins0);
    const op1 = head(ins1);
    const r = (((op1 === 28n) && numberp(nth(1n, ins1)) && al_equal(nth(1n, ins1), nth(2n, ins1))) ? nth(1n, ins1) : (((op1 === 10n) && numberp(nth(1n, ins1)) && al_equal(nth(2n, ins1), 0n)) ? nth(1n, ins1) : -1n));
    if (((r < 0n) ||
      (r >= 16n) ||
      (!((op0 === 5n) || (op0 === 6n))) ||
      (!(al_eq(xavFpmTcKind(nth(10n, st), r), sym("ctop")))))) {
      return -1n;
    } else {
      const cc = nth(1n, ins0);
      const tgt = nth(2n, ins0);
      const tk = xavLblKey(tgt);
      if (al_equal(cc, "ne")) {
        if ((al_truthy(xavTrapLabelP(tgt)) || (l2b.has(tk) && (!(l2b.get(tk) === fallBlk))))) {
          return fallBlk;
        } else {
          return -1n;
        }
      } else if ((al_equal(cc, "e") && l2b.has(tk) && (!(l2b.get(tk) === fallBlk)))) {
        return l2b.get(tk);
      } else {
        return -1n;
      }
    }
  }
}

/**
 * Target block of the non-zero edge of the catch-chain emptiness test that xav-amir-cempty-blk recognizes (the fall
 * edge of `je`, the local target of `jne`), where gs:[208] is a record and `ctop + 32` the free slot, else -1.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk @param {readonly unknown[]} st @returns {bigint} */
function xavAmirCnonemptyBlk(imap, s, e, l2b, fallBlk, st) {
  if ((xavAmirCemptyBlk(imap, s, e, l2b, fallBlk, st) < 0n)) {
    return -1n;
  } else {
    const i0 = al_at(imap, al_wrap((e - 1n)));
    const tk = xavLblKey(nth(2n, i0));
    if (al_equal(nth(1n, i0), "e")) {
      return fallBlk;
    } else if (l2b.has(tk)) {
      return l2b.get(tk);
    } else {
      return -1n;
    }
  }
}

/**
 * Target block of the in-bounds edge of the h.catch.enter depth check ending block `[s, e)` (`cmp slot, lim` with
 * `slot` exactly the free 'cslot and `lim` exactly `tcb + 63392`, the end of the primary catch-record stack, in `st`,
 * then `jae`, whose fall edge is in bounds, or `jb`, whose taken edge is, between two distinct blocks), else -1.
 * Records are 32-byte aligned from gs:[0] + 8704, so `slot < tcb + 63392` keeps all 32 bytes of the free record
 * inside the stack.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk @param {readonly unknown[]} st @returns {bigint} */
function xavAmirCboundBlk(imap, s, e, l2b, fallBlk, st) {
  if ((al_wrap((e - s)) < 2n)) {
    return -1n;
  } else {
    const i1 = al_at(imap, al_wrap((e - 2n)));
    const i0 = al_at(imap, al_wrap((e - 1n)));
    const fpm = nth(10n, st);
    if ((!(al_equal(head(i1), 22n) &&
      (al_equal(head(i0), 5n) || al_equal(head(i0), 6n)) &&
      al_eq(xavFpmTcKind(fpm, nth(1n, i1)), sym("cslot")) &&
      al_equal(xavFpmTcProv(fpm, nth(2n, i1)), cons(sym("tcb"), 63392n))))) {
      return -1n;
    } else {
      const cc = nth(1n, i0);
      const tk = xavLblKey(nth(2n, i0));
      const tb = (l2b.has(tk) ? l2b.get(tk) : -1n);
      if ((tb === fallBlk)) {
        return -1n;
      } else if (al_equal(cc, "ae")) {
        return fallBlk;
      } else if ((al_equal(cc, "b") && (tb >= 0n))) {
        return tb;
      } else {
        return -1n;
      }
    }
  }
}

/** `fpm` with each catch-chain fact `(key . value)` of `facts` set (see xav-fpm-drop-catch-facts). */
/** @param {XaiFpMap} fpm @param {readonly unknown[]} facts @returns {XaiFpMap} */
function xavFpmPutFacts(fpm, facts) {
  if ((facts === null)) {
    return fpm;
  } else {
    return xavFpmPutFacts(mapPut(fpm, head(head(facts)), tail(head(facts))), tail(facts));
  }
}

/**
 * Mark the edges of `edges` that enter block `cb` with the catch-chain facts `facts`: on the zero edge of a gs:[208]
 * test (xav-amir-cempty-blk) the proven-empty chain (key 32 'cempty), whose free slot gs:[0] + 8704 is inside the
 * catch-record stack (key 34 'cbound), on its non-zero edge (xav-amir-cnonempty-blk) the non-empty chain (key 32
 * 'cnonempty), and on the in-bounds edge of the depth check (xav-amir-cbound-blk) 'cbound alone; the edge order is
 * kept.
 */
/** @param {XaiEdgeList} edges @param {bigint} cb @param {readonly unknown[]} facts @param {XaiEdgeList} acc @returns {XaiEdgeList} */
function xavAmirMarkFacts(edges, cb, facts, acc) {
  if ((edges === null)) {
    return reverse(acc);
  } else {
    const ed = head(edges);
    const st = tail(ed);
    const ned = (
      (head(ed) === cb)
        ? cons(
          head(ed),
          xavAmirMkSt(
            nth(0n, st),
            nth(1n, st),
            nth(2n, st),
            nth(3n, st),
            nth(4n, st),
            nth(5n, st),
            nth(6n, st),
            nth(7n, st),
            nth(8n, st),
            nth(9n, st),
            xavFpmPutFacts(nth(10n, st), facts)
          )
        )
        : ed
    );
    return xavAmirMarkFacts(tail(edges), cb, facts, cons(ned, acc));
  }
}

/** Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, jump-table bounds, catch-ret unwinds, and catch edges. */
/** @param {XaiIntList} wl @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {XaiStateMap} inStates @param {string} fnName @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap @param {XaiStrIntMap} jspanMap @param {XaiStrSet} seenJtbls @param {bigint} steps @param {ReadonlyMap<unknown, unknown>} eqM */
function xavAmirWlLoop(wl, nb, bmap, imap, llist, l2b, inStates, fnName, metaNgc, rtTbls, codeLbls, hasJtblMeta, jtblMap, jspanMap, seenJtbls, steps, eqM) {
  if ((wl === null)) {
    if (al_truthy(hasJtblMeta)) {
      const uerr = xavAmirCheckUnreachedJtbls(mapKeys(jtblMap), seenJtbls, fnName);
      if ((uerr === null)) {
        return [true, "OK"];
      } else {
        return [null, uerr];
      }
    } else {
      return [true, "OK"];
    }
  } else if ((steps <= 0n)) {
    return [null, (fnName + ": AIR MIR CFG verifier exceeded iteration bound")];
  } else {
    const b = head(wl);
    const rem = tail(wl);
    const br = bmap.get(b);
    const s = nth(0n, br);
    const e = nth(1n, br);
    const [succs, isJtbl, fallErr, dispTlbl] = xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap);
    if ((!(fallErr === null))) {
      return [null, fallErr];
    } else {
      const seen2 = ((dispTlbl === null) ? seenJtbls : mapPut(seenJtbls, dispTlbl, true));
      const nb1 = al_wrap((b + 1n));
      const jinfo = (
        al_truthy(isJtbl)
          ? (
            ((dispTlbl === null) || (!jspanMap.has(dispTlbl)))
              ? sym("jtbl-err")
              : (() => {
                const [jlidx, jtl] = xavAmirJtblLoadSite(imap, s, al_wrap((e - 2n)), nth(1n, al_at(imap, al_wrap((e - 1n)))), 3n);
                if (((jlidx >= 0n) && al_equal(jtl, dispTlbl))) {
                  return [jlidx, jtl, jspanMap.get(dispTlbl)];
                } else {
                  return sym("jtbl-err");
                }
              })()
          )
          : null
      );
      const nextTailK = (
        ((nb1 < nb) && al_equal(succs, [nb1]))
          ? (() => {
            const nbr = bmap.get(nb1);
            const ns = xavAmirSkipLbls(imap, nth(0n, nbr), nth(1n, nbr));
            if (al_truthy(xavAmirCatchRetTailP(imap, ns, nth(1n, nbr)))) {
              return nth(2n, al_at(imap, ns));
            } else {
              return 0n;
            }
          })()
          : 0n
      );
      if (al_eq(jinfo, sym("jtbl-err"))) {
        return [null, (fnName + ": jump-table dispatch " + al_str(dispTlbl) + " failed bounds-site match")];
      } else {
        const [okB, outSt, cedges, errB] = xavAmirExecBlk(s, e, imap, inStates.get(b), fnName, metaNgc, isJtbl, jinfo, nextTailK, l2b, rtTbls, codeLbls, null, null, 0n, 0n, 0n, null);
        if ((okB === null)) {
          return [null, errB];
        } else {
          const [fxBlk, fxMask, zBlk, zMask] = (() => {
  const pre = eqM.get(b);
  const [gb, gm] = xavFxGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? head(pre) : null));
  if ((gb >= 0n)) {
    return [gb, gm, -1n, 0n];
  } else {
    const [ib, im] = xavImplGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? tail(pre) : null));
    const [zb, zm] = xavZeroGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? head(pre) : null));
    if ((ib >= 0n)) {
      return [ib, im, zb, zm];
    } else {
      return [zb, zm, -1n, 0n];
    }
  }
})();
          const [ubBlk, ubReg, ubLim] = xavUbndBranchEdge(imap, s, e, l2b, al_wrap((b + 1n)));
          const catchFallP = xavAmirFallthroughCatchPtrP(imap, s, e);
          const mvFallP = xavAmirFallthroughMvMarkerP(imap, s, e, l2b, al_wrap((b + 1n)));
          const fxSlot = ((fxBlk < 0n) ? null : xavFxGuardSlot(imap, s, e));
          const ceBlk = xavAmirCemptyBlk(imap, s, e, l2b, al_wrap((b + 1n)), outSt);
          const cnBlk = xavAmirCnonemptyBlk(imap, s, e, l2b, al_wrap((b + 1n)), outSt);
          const cbBlk = xavAmirCboundBlk(imap, s, e, l2b, al_wrap((b + 1n)), outSt);
          const fxEdges = xavAmirMakeEdgesFx(succs, outSt, al_wrap((b + 1n)), fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, null);
          const ubEdges = ((ubBlk < 0n) ? fxEdges : xavUbndMarkEdges(fxEdges, ubBlk, ubReg, ubLim, null));
          const ceEdges0 = (
            (ceBlk < 0n)
              ? ubEdges
              : xavAmirMarkFacts(ubEdges, ceBlk, [cons(32n, sym("cempty")), cons(34n, sym("cbound"))], null)
          );
          const ceEdges = (
            (cnBlk < 0n)
              ? ceEdges0
              : xavAmirMarkFacts(ceEdges0, cnBlk, [cons(32n, sym("cnonempty"))], null)
          );
          const allEdges = xavAppendFast(
            ((cbBlk < 0n) ? ceEdges : xavAmirMarkFacts(ceEdges, cbBlk, [cons(34n, sym("cbound"))], null)),
            cedges
          );
          const [okP, is2, wl2, errP] = xavAmirPropEdges(allEdges, inStates, rem, fnName);
          if ((okP === null)) {
            return [null, errP];
          } else {
            return xavAmirWlLoop(wl2, nb, bmap, imap, llist, l2b, is2, fnName, metaNgc, rtTbls, codeLbls, hasJtblMeta, jtblMap, jspanMap, seen2, al_wrap((steps - 1n)), eqM);
          }
        }
      }
    }
  }
}

/**
 * Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
 * or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
 */
/** @param {readonly unknown[]} insts @returns {boolean} */
function xavAmirHasGuardP(insts, minFrame) {
  if ((insts === null)) {
    return null;
  } else if ((pairp(tail(insts)) &&
    pairp(tail(tail(insts))) &&
    al_equal(head(insts), [70n, 11n, 504n]) &&
    (((minFrame <= 4096n) &&
        al_equal(nth(1n, insts), [22n, 4n, 11n]) &&
        al_equal(nth(2n, insts), [5n, "be", "rt_sb_stack_err"])) ||
      (al_equal(nth(1n, insts), [28n, 11n, 11n]) &&
        pairp(nth(2n, insts)) &&
        al_equal(head(nth(2n, insts)), 5n) &&
        al_equal(nth(1n, nth(2n, insts)), "e") &&
        pairp(tail(tail(tail(insts)))) &&
        al_truthy((() => {
          const lok = nth(2n, nth(2n, insts));
          const r3 = tail(tail(tail(insts)));
          return (
            (al_equal(head(r3), [7n, "rt_sb_stack_err"]) &&
              pairp(tail(r3)) &&
              al_equal(nth(1n, r3), [0n, lok]))
              ? true
              : (
                pairp(tail(r3))
                  ? (
                    pairp(tail(tail(r3)))
                      ? (
                        pairp(tail(tail(tail(r3))))
                          ? (
                            pairp(tail(tail(tail(tail(r3)))))
                              ? (
                                pairp(head(r3))
                                  ? (
                                    al_equal(head(head(r3)), 11n)
                                      ? (
                                        al_equal(nth(1n, head(r3)), 11n)
                                          ? (
                                            al_truthy((() => {
                                              const imm = nth(2n, head(r3));
                                              return (
                                                numberp(imm) &&
                                                (al_bool((!f64p(imm))) && (al_bool((imm > 4096n)) && al_bool((imm >= minFrame))))
                                              );
                                            })())
                                              ? (
                                                al_equal(nth(1n, r3), [5n, "b", "rt_sb_stack_err"]) &&
                                                (
                                                  al_equal(nth(2n, r3), [22n, 4n, 11n]) &&
                                                  (al_equal(nth(3n, r3), [5n, "be", "rt_sb_stack_err"]) && al_equal(nth(4n, r3), [0n, lok]))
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
          );
        })()))))) {
    return true;
  } else {
    return xavAmirHasGuardP(tail(insts), minFrame);
  }
}

/** Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls]) */
/** @param {XaiStrSet} fnEntries @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls */
function xavAmirVerifyFn(fent, fnEntries, rtTbls, codeLbls) {
  const flen = (pairp(fent) ? xavListLen(fent) : -1n);
  if ((!((flen === 5n) || (flen === 6n)))) {
    return [null, "malformed AIR MIR function entry", 0n];
  } else {
    const fnName = al_str(nth(0n, fent));
    const metaNgc = nth(1n, fent);
    const totBytes = nth(2n, fent);
    const noguardP = nth(3n, fent);
    const insts = nth(4n, fent);
    const hasJtblMeta = al_bool((flen === 6n));
    const reqFrame = ((numberp(totBytes) && (!f64p(totBytes)) && (totBytes > 0n)) ? (totBytes + 16n) : 0n);
    if (((insts === null) ||
      (xavListLen(insts) < 1n) ||
      (!pairp(head(insts))) ||
      (!(al_equal(head(head(insts)), 0n))) ||
      (!pairp(tail(head(insts)))) ||
      (!(al_equal(xavLblKey(nth(1n, head(insts))), xavLblKey(fnName)))))) {
      return [null, (fnName + ": AIR MIR function must start with (0 fn-lbl)"), 0n];
    } else if (((noguardP === null) && (!(al_truthy(xavAmirHasGuardP(insts, reqFrame)))))) {
      return [null, (fnName + ": missing entry stack guard (gs:[504])"), 0n];
    } else {
      const localLbls = xavCollectLabelsLoop(insts, new Map());
      const strictP = xavRtStrictUnprivP(rtTbls);
      const berr = xavAmirCheckBoundsLoop(insts, 0n, fnName, localLbls, fnEntries, codeLbls, strictP);
      if ((!(berr === null))) {
        return [null, berr, 0n];
      } else {
        const idxRes = xavIndexFn(insts);
        const n = nth(0n, idxRes);
        const imap = nth(1n, idxRes);
        const l2i = nth(2n, idxRes);
        const llist = nth(3n, idxRes);
        const bstarts = nth(4n, idxRes);
        const blkRes = xavBuildBlocksLoop(0n, n, bstarts, 0n, 0n, new Map(), new Map());
        const nb = nth(0n, blkRes);
        const bmap = nth(1n, blkRes);
        const i2b = nth(2n, blkRes);
        const l2b = xavMapLblsToBlks(mapKeys(l2i), l2i, i2b, new Map());
        const in0 = mapPut(new Map(), 0n, xavAmirEntrySt());
        if (al_truthy(hasJtblMeta)) {
          const [jok, jerr, jtblMap, claimed] = xavAmirBuildJtblMap(nth(5n, fent), l2b, fnName, new Map(), new Map());
          if ((jok === null)) {
            return [null, jerr, n];
          } else {
            const cerr = xavAmirCheckUnclaimedJtblLbls(llist, claimed, fnName);
            const jspanMap = xavAmirBuildJspanMap(nth(5n, fent), new Map());
            if ((!(cerr === null))) {
              return [null, cerr, n];
            } else {
              const [ok, msg] = xavAmirWlLoop([0n], nb, bmap, imap, llist, l2b, in0, fnName, metaNgc, rtTbls, codeLbls, true, jtblMap, jspanMap, new Map(), 40000n, xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, true, jtblMap));
              if (al_truthy(ok)) {
                return [true, "OK", n];
              } else {
                return [null, msg, n];
              }
            }
          }
        } else {
          const [ok, msg] = xavAmirWlLoop([0n], nb, bmap, imap, llist, l2b, in0, fnName, metaNgc, rtTbls, codeLbls, null, new Map(), new Map(), new Map(), 40000n, xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, null, new Map()));
          if (al_truthy(ok)) {
            return [true, "OK", n];
          } else {
            return [null, msg, n];
          }
        }
      }
    }
  }
}

/**
 * Record the jump-table metadata names of `jtbls` (function `fname`) in `owners`: (values owners err), err the first
 * table name already defined by any function.
 */
/** @param {string} fname @param {XaiStrStrMap} owners */
function xavAmirDupJtblNames(jtbls, fname, owners) {
  if ((!pairp(jtbls))) {
    return [owners, null];
  } else if ((!(pairp(head(jtbls)) && stringp(head(head(jtbls)))))) {
    return xavAmirDupJtblNames(tail(jtbls), fname, owners);
  } else {
    const k = head(head(jtbls));
    if (owners.has(k)) {
      return [owners, (fname + ": jump table " + k + " already defined by " + owners.get(k))];
    } else {
      return xavAmirDupJtblNames(tail(jtbls), fname, mapPut(owners, k, ("table of " + fname)));
    }
  }
}

/**
 * Record every label `(0 lbl)` of instruction stream `insts` (function `fname`) in `owners`: (values owners err), err
 * the first label whose key some function already defines (in its stream or as a metadata jump table).
 */
/** @param {string} fname @param {XaiStrStrMap} owners */
function xavAmirDupLblInsts(insts, fname, owners) {
  if ((!pairp(insts))) {
    return [owners, null];
  } else {
    const ins = head(insts);
    if ((pairp(ins) &&
      al_equal(head(ins), 0n) &&
      pairp(tail(ins)) &&
      (stringp(nth(1n, ins)) || numberp(nth(1n, ins))))) {
      const k = xavLblKey(nth(1n, ins));
      if (owners.has(k)) {
        return [owners, (fname + ": duplicate label definition " + al_str(nth(1n, ins)) + " (already defined by " + owners.get(k) + ")")];
      } else {
        return xavAmirDupLblInsts(tail(insts), fname, mapPut(owners, k, fname));
      }
    } else {
      return xavAmirDupLblInsts(tail(insts), fname, owners);
    }
  }
}

/** Fold xav-amir-dup-jtbl-names over every function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`. */
/** @param {readonly unknown[]} fents @param {XaiStrStrMap} owners */
function xavAmirDupJtblFns(fents, owners) {
  if ((!pairp(fents))) {
    return [owners, null];
  } else {
    const fe = head(fents);
    if ((pairp(fe) && (xavListLen(fe) === 6n))) {
      const [o1, err] = xavAmirDupJtblNames(nth(5n, fe), al_str(nth(0n, fe)), owners);
      if ((err === null)) {
        return xavAmirDupJtblFns(tail(fents), o1);
      } else {
        return [o1, err];
      }
    } else {
      return xavAmirDupJtblFns(tail(fents), owners);
    }
  }
}

/** Fold xav-amir-dup-lbl-insts over every function entry. */
/** @param {readonly unknown[]} fents @param {XaiStrStrMap} owners */
function xavAmirDupLblFns(fents, owners) {
  if ((!pairp(fents))) {
    return [owners, null];
  } else {
    const fe = head(fents);
    if ((pairp(fe) && ((xavListLen(fe) === 5n) || (xavListLen(fe) === 6n)))) {
      const [o1, err] = xavAmirDupLblInsts(nth(4n, fe), al_str(nth(0n, fe)), owners);
      if ((err === null)) {
        return xavAmirDupLblFns(tail(fents), o1);
      } else {
        return [o1, err];
      }
    } else {
      return xavAmirDupLblFns(tail(fents), owners);
    }
  }
}

/**
 * Every label of a dump must name exactly one place: the direct ELF assembler keeps one label table for the whole
 * program and lets a later definition silently overwrite an earlier one (xa-lbl-put), so a label defined twice (in one
 * function, in two, as another function's entry, or as a code label named like a metadata jump table) would send
 * direct calls, jumps and table words to code this verifier only checked elsewhere or never. nil, or the diagnostic
 * for the first such label.
 */
/** @param {readonly unknown[]} fents @returns {(string | null)} */
function xavAmirDupLblErr(fents) {
  const [o1, err1] = xavAmirDupJtblFns(fents, new Map());
  if ((!(err1 === null))) {
    return err1;
  } else {
    const [_o2, err2] = xavAmirDupLblFns(fents, o1);
    return err2;
  }
}

/** Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated. */
/** @param {readonly unknown[]} fents @param {XaiStrSet} m @returns {XaiStrSet} */
function xavAmirCollectEntries(fents, m) {
  if ((fents === null)) {
    return m;
  } else {
    const fe = head(fents);
    const nm = (pairp(fe) ? al_str(nth(0n, fe)) : null);
    return xavAmirCollectEntries(tail(fents), ((nm === null) ? m : mapPut(m, xavLblKey(nm), true)));
  }
}

/** Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts. */
/** @param {readonly unknown[]} fents @param {XaiStrSet} fnEntries @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} nf @param {bigint} ni */
function xavAmirVerifyFnsLoop(fents, fnEntries, rtTbls, codeLbls, nf, ni) {
  if ((fents === null)) {
    return [true, "OK", nf, ni];
  } else {
    const [ok, msg, cnt] = xavAmirVerifyFn(head(fents), fnEntries, rtTbls, codeLbls);
    if ((ok === null)) {
      return [null, msg, nf, ni];
    } else {
      return xavAmirVerifyFnsLoop(tail(fents), fnEntries, rtTbls, codeLbls, al_wrap((nf + 1n)), al_wrap((ni + cnt)));
    }
  }
}

/**
 * Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
 * AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
 * non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
 */
/** @param {bigint} idx @param {string} what @param {bigint} maxOp */
function xavIrShapeErr(insts, idx, what, maxOp) {
  if ((insts === null)) {
    return null;
  } else if ((!pairp(insts))) {
    return (what + ": instruction stream is not a proper list");
  } else if (al_truthy((() => {
    const ins = head(insts);
    return al_bool((!(pairp(ins) &&
      (xavListLen(ins) > 0n) &&
      numberp(head(ins)) &&
      (head(ins) >= 0n) &&
      (head(ins) <= maxOp))));
  })())) {
    return (what + "@" + al_str(idx) + ": malformed IR instruction (expected a proper list headed by an opcode 0.." + al_str(maxOp) + "): " + al_str(head(insts)));
  } else {
    return xavIrShapeErr(tail(insts), al_wrap((idx + 1n)), what, maxOp);
  }
}

/** True when `xs` is a proper list of label strings. */
/** @returns {boolean} */
function xavAmirJtblStrsOkP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((!stringp(head(xs)))) {
    return null;
  } else {
    return xavAmirJtblStrsOkP(tail(xs));
  }
}

/**
 * Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
 * `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
 */
/** @param {string} fnName */
function xavAmirJtblsShapeErr(jtbls, fnName) {
  if ((jtbls === null)) {
    return null;
  } else if ((!pairp(jtbls))) {
    return (fnName + ": malformed AIR MIR jump-table metadata (expected proper list)");
  } else {
    const jt = head(jtbls);
    if ((pairp(jt) &&
      (xavListLen(jt) >= 2n) &&
      stringp(head(jt)) &&
      al_truthy(xavStrStartsWithP(head(jt), "xjtbl_")) &&
      al_truthy(xavAmirJtblStrsOkP(tail(jt))))) {
      return xavAmirJtblsShapeErr(tail(jtbls), fnName);
    } else {
      return (fnName + ": malformed AIR MIR jump-table entry: " + al_str(jt));
    }
  }
}

/**
 * AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
 * nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
 * instruction (opcodes in 0..183), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
 */
function xavAmirShapeErr(fents) {
  if ((!pairp(fents))) {
    return null;
  } else {
    const fe = head(fents);
    const flen = (pairp(fe) ? xavListLen(fe) : -1n);
    const okEnt = (al_bool((flen === 5n)) || al_bool((flen === 6n)));
    const ngc = (al_truthy(okEnt) ? nth(1n, fe) : 0n);
    const e = ((!al_truthy(okEnt)) ? null : ((!(numberp(ngc) && (ngc >= 0n) && (ngc <= 2147483647n))) ? (al_str(nth(0n, fe)) + ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): " + al_str(ngc)) : (() => {
      const ie = xavIrShapeErr(nth(4n, fe), 0n, al_str(nth(0n, fe)), 183n);
      if ((!(ie === null))) {
        return ie;
      } else if ((flen === 6n)) {
        return xavAmirJtblsShapeErr(nth(5n, fe), al_str(nth(0n, fe)));
      } else {
        return null;
      }
    })()));
    if ((e === null)) {
      return xavAmirShapeErr(tail(fents));
    } else {
      return e;
    }
  }
}

/**
 * Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
 * diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
 */
function xavAmirDumpShapeErr(form) {
  if ((!(xavListLen(form) === 5n))) {
    return "malformed xa-air-mir-dump (expected 5 elements)";
  } else if (((nth(2n, form) === null) && (nth(3n, form) === null) && (nth(4n, form) === null))) {
    return "empty xa-air-mir-dump (no AIR or MIR input)";
  } else {
    const e = xavAmirShapeErr(nth(4n, form));
    if ((e === null)) {
      return null;
    } else {
      return ("[" + al_str(nth(1n, form)) + " MIR] " + e);
    }
  }
}

/** Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables. */
/** @param {readonly unknown[]} rtTbls */
function xavVerifyAirFormRt(form, rtTbls) {
  if ((!pairp(form))) {
    return [null, "AIR dump root must be a list", 0n, 0n, 0n];
  } else if (al_equal(xavAirId(head(form)), "air-module")) {
    const [ok, msg, nf] = xavAirVerifyMod(form);
    return [ok, msg, nf, 0n, 0n];
  } else if (al_equal(xavAirId(head(form)), "xa-air-mir-dump")) {
    const serr = xavAmirDumpShapeErr(form);
    if ((!(serr === null))) {
      return [null, serr, 0n, 0n, 0n];
    } else {
      const mode = nth(1n, form);
      const hmod = nth(2n, form);
      const lmod = nth(3n, form);
      const mirFns = nth(4n, form);
      const [okH, msgH, nfH] = ((hmod === null) ? [true, "OK", 0n] : xavAirVerifyModOpts(hmod, al_bool((mirFns === null))));
      if ((okH === null)) {
        return [null, ("[" + al_str(mode) + " AIR-H] " + msgH), 0n, 0n, 0n];
      } else {
        const [okL, msgL, nfL] = ((lmod === null) ? [true, "OK", 0n] : xavAirVerifyModOpts(lmod, al_bool((mirFns === null))));
        if ((okL === null)) {
          return [null, ("[" + al_str(mode) + " AIR-L] " + msgL), nfH, 0n, 0n];
        } else if (((!(mirFns === null)) && (xavListLen(mirFns) < 0n))) {
          return [null, ("[" + al_str(mode) + " MIR] malformed mir-fns list (dotted tail)"), al_wrap((nfH + nfL)), 0n, 0n];
        } else {
          const fnEntries = xavAmirCollectEntries(mirFns, new Map());
          const codeLbls = xavAmirCollectCodeLbls(mirFns, new Map());
          const dupErr = xavAmirDupLblErr(mirFns);
          const mirNhr = (
            ((mirFns === null) || (!(dupErr === null)))
              ? new Map()
              : xavAmirComputeNhrSet(mirFns, nth(0n, rtTbls))
          );
          const rtTblsNhr = [
            nth(0n, rtTbls),
            nth(1n, rtTbls),
            nth(2n, rtTbls),
            nth(3n, rtTbls),
            nth(4n, rtTbls),
            mirNhr,
            xavRtStrictUnprivP(rtTbls)
          ];
          const [okM, msgM, mFns, mInsts] = ((mirFns === null) ? [true, "OK", 0n, 0n] : ((!(dupErr === null)) ? [null, dupErr, 0n, 0n] : xavAmirVerifyFnsLoop(mirFns, fnEntries, rtTblsNhr, codeLbls, 0n, 0n)));
          if ((okM === null)) {
            return [null, ("[" + al_str(mode) + " MIR] " + msgM), al_wrap((nfH + nfL)), mFns, mInsts];
          } else {
            return [true, "OK", al_wrap((nfH + nfL)), mFns, mInsts];
          }
        }
      }
    }
  } else {
    return [null, ("unknown AIR dump head: " + al_str(head(form))), 0n, 0n, 0n];
  }
}

/** Verify the parsed forms of one dump file: exactly one dump form, since a trailing form would never be verified. */
/** @param {readonly unknown[]} forms @param {readonly unknown[]} rtTbls @param {string} what @returns {[boolean, string, bigint, bigint, bigint]} */
function xavVerifyAirFormsRt(forms, rtTbls, what) {
  if ((forms === null)) {
    return [null, ("empty AIR file: " + what), 0n, 0n, 0n];
  } else if ((!(tail(forms) === null))) {
    return [null, ("unexpected top-level forms after the AIR dump in " + what), 0n, 0n, 0n];
  } else {
    return xavVerifyAirFormRt(head(forms), rtTbls);
  }
}

/**
 * Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
 * runtime tables (trailing forms are rejected rather than silently left unverified).
 */
/** @param {string} airPath @param {readonly unknown[]} rtTbls @caps (!fs-ro !try) @returns {[boolean, string, bigint, bigint, bigint]} */
function xavVerifyAirFileRt(airPath, rtTbls) {
  if ((!al_truthy(xavFileExistsP(airPath)))) {
    return [null, ("AIR file not found: " + airPath), 0n, 0n, 0n];
  } else {
    const rf = xaTry(
      (() => {
        return readFile(airPath);
      })
    );
    if ((!(vecp(rf) && al_eq(al_at(rf, 0n), sym("ok"))))) {
      return [null, ("AIR parse error in " + airPath + ": " + al_str(al_at(rf, 1n))), 0n, 0n, 0n];
    } else {
      const pr = xaTry(
        (() => {
          return parseLisp(al_at(rf, 1n));
        })
      );
      if ((!(vecp(pr) && al_eq(al_at(pr, 0n), sym("ok"))))) {
        return [null, ("AIR parse error in " + airPath + ": " + al_str(al_at(pr, 1n))), 0n, 0n, 0n];
      } else {
        return xavVerifyAirFormsRt(al_at(pr, 1n), rtTbls, airPath);
      }
    }
  }
}

/** Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR. */
/** @param {string} airPath @caps (!fs-ro !try) @returns {[boolean, string, bigint, bigint, bigint]} */
function xavVerifyAirFile(airPath) {
  return xavVerifyAirFileRt(airPath, xavMakeRtTables());
}

/**
 * Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
 * runtime tables, like xav-verify-lisp-air-rt.
 */
/** @param {string} comp @param {string} lispPath @param {string} td @param {string} tag @param {readonly unknown[]} rtTbls @caps (!fs-ro !exec !try) */
function xavVerifyLispAirO2Rt(comp, lispPath, td, tag, rtTbls) {
  const ap = xavPathJoin(td, (tag + ".airdump"));
  const [okD, msgD] = xavRunCmd(
  [comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lispPath, "--arg", ap],
  ("dump-air-o2 " + tag)
);
  if ((okD === null)) {
    return [null, msgD, 0n, 0n, 0n];
  } else {
    return xavVerifyAirFileRt(ap, rtTbls);
  }
}

/** Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables. */
/** @param {string} comp @param {string} lispPath @param {string} td @param {string} tag @param {boolean} m4bP @param {readonly unknown[]} rtTbls @caps (!fs-ro !exec !try) */
function xavVerifyLispAirRt(comp, lispPath, td, tag, m4bP, rtTbls) {
  const ap = xavPathJoin(td, (tag + ".airdump"));
  const fnName = (al_truthy(m4bP) ? "xa-dump-air-m4b-mir-to" : "xa-dump-air-mir-to");
  const [okD, msgD] = xavRunCmd([comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", ap], ("dump-air " + tag));
  if ((okD === null)) {
    return [null, msgD, 0n, 0n, 0n];
  } else {
    return xavVerifyAirFileRt(ap, rtTbls);
  }
}

