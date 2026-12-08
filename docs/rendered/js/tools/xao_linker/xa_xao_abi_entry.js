// [Alien pure view (js) | 7 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Vet the `abi-entry` records of one XIF1 interface text before it is parsed; the stub accepts every interface. */
/** @param {string} text @returns {boolean} */
function xaXaoAbiEntryCheck(text) {
  return true;
}

/**
 * True when the relocation against worker alias `sym` in linked object `obj` (index `oi`) is a checked direct call
 * or jump backed by a matching importer record and provider descriptor, given every linked object `iobjs`, the target
 * (`is-a64`) and the alias owners `owners` (alias -> defining object index); the stub accepts it.
 */
/** @param {string} sym_2 @param {bigint} oi @param {readonly unknown[]} obj @param {readonly XalIdxobjpair[]} iobjs @param {boolean} isA64 @param {XalIntmap} owners @returns {boolean} */
function xaXaoAbiEntryRelOkP(sym_2, oi, obj, iobjs, isA64, owners) {
  return true;
}

/**
 * `(vec owners err)` after recording every `__air_w_*` definition of the packed `[u32 off, u32 slen, sym]*` table
 * `bin` of object `oi` in `owners`; `err` names an alias a second object defines (no COMDAT folding), else nil.
 */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} oi @param {XalIntmap} owners @returns {readonly unknown[]} */
function xaXaoAbiEntryOwnersBin(bin, pos, n, oi, owners) {
  if ((pos >= n)) {
    return [owners, null];
  } else {
    const slen = xalReadU32At(bin, al_wrap((pos + 4n)));
    const s0 = al_wrap((pos + 8n));
    const sym_2 = xalReadSliceAt(bin, s0, slen, "def sym");
    const wP = stringEqAt(sym_2, 0n, "__air_w_");
    const prev = (al_truthy(wP) ? (owners.get(sym_2) ?? null) : null);
    if ((!al_truthy(wP))) {
      return xaXaoAbiEntryOwnersBin(bin, al_wrap((s0 + slen)), n, oi, owners);
    } else if (((!(prev === null)) && (!(prev === oi)))) {
      return [
        owners,
        ("Link error: guard-eliding worker alias " + sym_2 + " is defined twice or by a foreign object")
      ];
    } else {
      return xaXaoAbiEntryOwnersBin(bin, al_wrap((s0 + slen)), n, oi, mapPut(owners, sym_2, oi));
    }
  }
}

/**
 * `(vec owners err)` over the global text and deferred closure definition tables of every user object of `iobjs`
 * (the objects xal-check-dup-syms walks), pinning each worker alias to its one defining object.
 */
/** @param {readonly XalIdxobjpair[]} iobjs @param {XalIntmap} owners @returns {readonly unknown[]} */
function xaXaoAbiEntryOwners(iobjs, owners) {
  if ((iobjs === null)) {
    return [owners, null];
  } else {
    const oi = head(head(iobjs));
    const obj = tail(head(iobjs));
    if ((al_truthy(al_at(obj, 2n)) || (!(al_truthy(xalObjHasLocalPfx(al_at(obj, 0n))))))) {
      return xaXaoAbiEntryOwners(tail(iobjs), owners);
    } else {
      const r1 = xaXaoAbiEntryOwnersBin(al_at(obj, 7n), 0n, al_len(al_at(obj, 7n)), oi, owners);
      const r2 = (
        al_truthy(al_at(r1, 1n))
          ? r1
          : xaXaoAbiEntryOwnersBin(al_at(obj, 15n), 0n, al_len(al_at(obj, 15n)), oi, al_at(r1, 0n))
      );
      if (al_truthy(al_at(r2, 1n))) {
        return r2;
      } else {
        return xaXaoAbiEntryOwners(tail(iobjs), al_at(r2, 0n));
      }
    }
  }
}

/**
 * First diagnostic for a relocation of object `obj` (index `oi`, packed relocation symbol table `rbin`) against a
 * worker alias that xa-xao-abi-entry-rel-ok-p rejects, or nil; `ctx` is `(vec iobjs is-a64 owners)`.
 */
/** @param {string} rbin @param {bigint} pos @param {bigint} n @param {bigint} oi @param {readonly unknown[]} obj @param {readonly unknown[]} ctx @returns {unknown} */
function xaXaoAbiEntryObjRels(rbin, pos, n, oi, obj, ctx) {
  if ((pos >= n)) {
    return null;
  } else {
    const [sym_2, npos] = xalReadStrAt(rbin, pos);
    if ((al_truthy(stringEqAt(sym_2, 0n, "__air_w_")) &&
      (!(al_truthy(xaXaoAbiEntryRelOkP(sym_2, oi, obj, al_at(ctx, 0n), al_at(ctx, 1n), al_at(ctx, 2n))))))) {
      return ("Link error: relocation against guard-eliding worker alias " + sym_2 + " in " + al_str(al_at(obj, 0n)) + " is not a checked direct call");
    } else {
      return xaXaoAbiEntryObjRels(rbin, npos, n, oi, obj, ctx);
    }
  }
}

/** First relocation diagnostic over the final packed relocation tables of the objects `xs` (fresh or decoded), or nil. */
/** @param {readonly XalIdxobjpair[]} xs @param {readonly unknown[]} ctx @returns {unknown} */
function xaXaoAbiEntryRelsLoop(xs, ctx) {
  if ((xs === null)) {
    return null;
  } else {
    const obj = tail(head(xs));
    const err = xaXaoAbiEntryObjRels(al_at(obj, 13n), 0n, al_len(al_at(obj, 13n)), head(head(xs)), obj, ctx);
    if (al_truthy(err)) {
      return err;
    } else {
      return xaXaoAbiEntryRelsLoop(tail(xs), ctx);
    }
  }
}

/**
 * Full `abi-entry` link check over every linked object `iobjs` for the target `is-a64`: pin each worker alias to one
 * defining object, then check every relocation against one; returns the first diagnostic or nil.
 */
/** @param {readonly XalIdxobjpair[]} iobjs @param {boolean} isA64 @returns {unknown} */
function xaXaoAbiEntryVerifyLinks(iobjs, isA64) {
  const ow = xaXaoAbiEntryOwners(iobjs, new Map());
  if (al_truthy(al_at(ow, 1n))) {
    return al_at(ow, 1n);
  } else {
    return xaXaoAbiEntryRelsLoop(iobjs, [iobjs, isA64, al_at(ow, 0n)]);
  }
}

