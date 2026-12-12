// [Alien pure view (js) | 43 fns, 0 structs | 4 effectful]
// effects: pmap=2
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
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string. */
// local
/** @returns {boolean} */
function xalT21aTparamsP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((al_truthy(xalT15NameP(head(xs))) && al_equal(head(xs), stringDowncase(head(xs))))) {
    return xalT21aTparamsP(tail(xs));
  } else {
    return null;
  }
}

/** True when a raw base type slot is a non-boolean symbol or a non-empty proper list. */
// local
/** @returns {boolean} */
function xalT21aRawTypeP(x) {
  return (
    (symbolp(x) && (!(x === null)) && (!(al_eq(x, true))))
      ? true
      : (pairp(x) ? xalXifProperListP(x) : null)
  );
}

/** Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes. */
// local
/** @param {readonly unknown[]} stk @param {bigint} n @returns {boolean} */
function xalT21aCleanP(stk, n) {
  if ((stk === null)) {
    return true;
  } else if ((n > 4096n)) {
    return null;
  } else if (pairp(head(stk))) {
    if (al_truthy(xalXifProperListP(head(stk)))) {
      return xalT21aCleanP(append(head(stk), tail(stk)), al_wrap((n + 1n)));
    } else {
      return null;
    }
  } else if ((symbolp(head(stk)) &&
    (!(head(stk) === null)) &&
    al_truthy((() => {
      const s = stringDowncase(al_str(head(stk)));
      return (al_bool((al_len(s) >= 5n)) && al_equal(al_sub(s, 0n, 5n), "__xa_"));
    })()))) {
    return null;
  } else {
    return xalT21aCleanP(tail(stk), al_wrap((n + 1n)));
  }
}

/** Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record. */
/** @param {string} m @returns {boolean} */
function xalT21aMetaP(m, f) {
  return (
    al_truthy(stringEqAt(m, 0n, "(__xa_newtype_meta "))
      ? (
        (xalListLen(f) === 7n)
          ? (() => {
            const nm = nth(1n, f);
            const ntp = nth(2n, f);
            const tps = nth(3n, f);
            const base = nth(4n, f);
            const fld = nth(5n, f);
            const preds = nth(6n, f);
            return (
              al_truthy(xalT15NameP(nm))
                ? (
                  al_equal(nm, stringDowncase(nm))
                    ? (
                      numberp(ntp)
                        ? (
                          (!f64p(ntp))
                            ? (
                              (ntp >= 0n)
                                ? (
                                  al_truthy(xalXifProperListP(tps))
                                    ? (
                                      (xalListLen(tps) === ntp)
                                        ? (
                                          al_truthy(xalT21aTparamsP(tps))
                                            ? (
                                              al_truthy(xalT21aRawTypeP(base))
                                                ? (
                                                  al_truthy(xalT21aCleanP([base], 0n))
                                                    ? (
                                                      al_truthy(xalT15NameP(fld))
                                                        ? (
                                                          (preds === null)
                                                            ? true
                                                            : (
                                                              pairp(preds)
                                                                ? (al_truthy(xalXifProperListP(preds)) ? xalT21aCleanP([preds], 0n) : null)
                                                                : null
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
            );
          })()
          : null
      )
      : null
  );
}

/** Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable. */
/** @param {string} m */
function xalT21aDupKey(m) {
  const nm = xalXifMetaName(m);
  if ((nm === null)) {
    return null;
  } else {
    return cons("nt", nm);
  }
}

/**
 * Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
 * Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
 * `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
 */
/** @param {string} m @param {bigint} idx @param {XalStrlist} paths @param {ReadonlyMap<string, unknown>} seen @returns {[unknown, ReadonlyMap<string, unknown>]} */
function xalT21aDupStep(m, kn, idx, paths, seen) {
  const kind = head(kn);
  const nm = tail(kn);
  const key = (kind + ":" + nm);
  const prev = (seen.get(key) ?? null);
  if (al_equal(kind, "nt")) {
    const tprev = (seen.get(("typ:" + nm)) ?? null);
    if (((!(tprev === null)) && (!(tprev === idx)))) {
      return cons(
        ("Link error: cross-unit newtype mismatch: " + nm + " (conflicts with type in " + nth(tprev, paths) + " and " + nth(idx, paths) + ")"),
        seen
      );
    } else if ((prev === null)) {
      return cons(null, mapPut(seen, key, cons(idx, m)));
    } else if (al_equal(tail(prev), m)) {
      return cons(null, seen);
    } else {
      return cons(
        ("Link error: cross-unit newtype mismatch: " + nm + " (defined differently in " + nth(head(prev), paths) + " and " + nth(idx, paths) + ")"),
        seen
      );
    }
  } else if ((al_equal(kind, "typ") && seen.has(("nt:" + nm)))) {
    const nprev = (seen.get(("nt:" + nm)) ?? null);
    if ((!(head(nprev) === idx))) {
      return cons(
        ("Link error: cross-unit newtype mismatch: " + nm + " (conflicts with type in " + nth(head(nprev), paths) + " and " + nth(idx, paths) + ")"),
        seen
      );
    } else {
      return cons(null, mapPut(seen, key, idx));
    }
  } else if (((!(prev === null)) && (!(prev === idx)))) {
    return cons(
      (xalXifDupKindMsg(kind) + nm + " defined in both " + nth(prev, paths) + " and " + nth(idx, paths)),
      seen
    );
  } else {
    return cons(null, mapPut(seen, key, idx));
  }
}

/** Strips a single leading `!` or `&` sigil from a lowercased type name token. */
// local
/** @param {string} s @returns {string} */
function xalT21aStripSigil(s) {
  if (((al_len(s) > 1n) && ((al_at(s, 0n) === 33n) || (al_at(s, 0n) === 38n)))) {
    return al_sub(s, 1n, al_len(s));
  } else {
    return s;
  }
}

/** True for the five packed vector family base names (after sigil stripping). */
// local
/** @param {string} s @returns {boolean} */
function xalT21aPackedVecP(s) {
  return (
    al_equal(s, "i64-vec") ||
    (
      al_equal(s, "f64-vec") ||
      (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
    )
  );
}

/** Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`. */
// local
/** @param {XalStrlist} ms @param {XalStrset} acc @returns {XalStrset} */
function xalT21aCollectNtMetas(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const m = head(ms);
    const nm = (al_equal(xalT15MetaHead(m), "__xa_newtype_meta") ? xalXifMetaName(m) : null);
    return xalT21aCollectNtMetas(tail(ms), (al_truthy(nm) ? mapPut(acc, stringDowncase(nm), true) : acc));
  }
}

/** Walks every unit index in `ks` to union all declared newtype names in `imap`. */
// local
/** @param {XalIntlist} ks @param {XalIdxvecmap} imap @param {XalStrset} acc @returns {XalStrset} */
function xalT21aNtNamesLoop(ks, imap, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const rec = (imap.get(head(ks)) ?? null);
    return xalT21aNtNamesLoop(tail(ks), imap, ((rec === null) ? acc : xalT21aCollectNtMetas(al_at(rec, 1n), acc)));
  }
}

/** Set of all lowercase newtype names declared anywhere in `imap`. */
/** @param {XalIdxvecmap} imap @returns {XalStrset} */
function xalT21aNtNames(imap) {
  return xalT21aNtNamesLoop(mapKeys(imap), imap, new Map());
}

/** Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length. */
// local
/** @param {readonly unknown[]} stk @param {XalStrset} ntNames @param {bigint} n @returns {boolean} */
function xalT21aTypeNeedsT21P(stk, ntNames, n) {
  if (((stk === null) || (n > 100000n))) {
    return null;
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)))) {
    const low = xalT21aStripSigil(stringDowncase(al_str(head(stk))));
    if (ntNames.has(low)) {
      return true;
    } else {
      return xalT21aTypeNeedsT21P(tail(stk), ntNames, al_wrap((n + 1n)));
    }
  } else if (pairp(head(stk))) {
    const x = head(stk);
    if ((al_truthy(xalXifProperListP(x)) && symbolp(head(x)) && (!(head(x) === null)))) {
      const hlow = xalT21aStripSigil(stringDowncase(al_str(head(x))));
      const ln = xalListLen(x);
      if (ntNames.has(hlow)) {
        return true;
      } else if ((al_equal(hlow, "vec") && (ln === 3n) && pairp(nth(2n, x)))) {
        return true;
      } else if ((al_truthy(xalT21aPackedVecP(hlow)) && (ln === 2n) && pairp(nth(1n, x)))) {
        return true;
      } else {
        return xalT21aTypeNeedsT21P(xalXifPushElems(tail(x), tail(stk)), ntNames, al_wrap((n + 1n)));
      }
    } else {
      return xalT21aTypeNeedsT21P(xalXifPushElems(x, tail(stk)), ntNames, al_wrap((n + 1n)));
    }
  } else {
    return xalT21aTypeNeedsT21P(tail(stk), ntNames, al_wrap((n + 1n)));
  }
}

/** True when one XIF1 `M` metadata record requires the `t21` feature marker. */
/** @param {string} m @param {XalStrset} ntNames @returns {boolean} */
function xalT21aMetaNeedsT21P(m, ntNames) {
  const h = xalT15MetaHead(m);
  if (al_equal(h, "__xa_newtype_meta")) {
    return true;
  } else if ((al_equal(h, "__xa_xif_feat") ||
    al_equal(h, "__xa_mod_meta") ||
    al_equal(h, "__xa_data_base") ||
    al_equal(h, "__xa_tgen_retry") ||
    al_equal(h, "__xa_tgen_none"))) {
    return null;
  } else {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
      return null;
    } else {
      const f = head(al_at(r, 1n));
      if ((al_equal(h, "__xa_struct_meta") && (xalListLen(f) >= 6n))) {
        return xalT21aTypeNeedsT21P([nth(5n, f)], ntNames, 0n);
      } else if ((al_equal(h, "__xa_data_meta") && (xalListLen(f) >= 7n))) {
        return xalT21aTypeNeedsT21P([nth(6n, f)], ntNames, 0n);
      } else if ((al_equal(h, "__xa_type_meta") && (xalListLen(f) >= 5n))) {
        return xalT21aTypeNeedsT21P([nth(4n, f)], ntNames, 0n);
      } else if ((al_equal(h, "__xa_trait_meta") ||
        al_equal(h, "__xa_trait_meta2") ||
        al_equal(h, "__xa_impl_meta") ||
        al_equal(h, "__xa_impl_meta2") ||
        al_equal(h, "__xa_tgen_meta"))) {
        return xalT21aTypeNeedsT21P([tail(f)], ntNames, 0n);
      } else {
        return null;
      }
    }
  }
}

/** True when any metadata entry of a unit requires the `t21` feature marker. */
// local
/** @param {XalStrlist} ms @param {XalStrset} ntNames @returns {boolean} */
function xalT21aMetasNeedT21P(ms, ntNames) {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xalT21aMetaNeedsT21P(head(ms), ntNames))) {
    return true;
  } else {
    return xalT21aMetasNeedT21P(tail(ms), ntNames);
  }
}

/** True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions. */
/** @param {string} stub @param {XalStrset} ntNames @returns {boolean} */
function xalT21aSigNeedsT21P(stub, ntNames) {
  const r = tryParseLisp(stub);
  if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
    return null;
  } else {
    const f = head(al_at(r, 1n));
    if ((pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f)))))) {
      return xalT21aTypeNeedsT21P(xalXifStubParamTypes(nth(2n, f), [tail(tail(tail(f)))]), ntNames, 0n);
    } else {
      return null;
    }
  }
}

/** True when any signature record of a unit requires the `t21` feature marker. */
// local
/** @param {XalVeclist} sigs @param {XalStrset} ntNames @returns {boolean} */
function xalT21aSigsNeedT21P(sigs, ntNames) {
  if ((sigs === null)) {
    return null;
  } else if (al_truthy(xalT21aSigNeedsT21P(al_at(head(sigs), 2n), ntNames))) {
    return true;
  } else {
    return xalT21aSigsNeedT21P(tail(sigs), ntNames);
  }
}

/**
 * Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
 * `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
 */
// local
/** @param {XalIntlist} ks @param {XalIdxvecmap} imap @param {XalStrset} ntNames @param {XalIdxvecmap} acc @returns {XalIdxvecmap} */
function xalT21aBuildPmap(ks, imap, ntNames, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const u = head(ks);
    const rec = (imap.get(u) ?? null);
    const metas = ((rec === null) ? null : al_at(rec, 1n));
    const sigs = ((rec === null) ? null : al_at(rec, 2n));
    const hasMk = xalT15MemberP("(__xa_xif_feat \"t21\")", metas);
    const needs = al_or(
      xalT21aMetasNeedT21P(metas, ntNames),
      () => al_or(
        xalT21aSigsNeedT21P(sigs, ntNames),
        () => al_or(xalT21MetasNeedMarkerP(metas), () => xalT21SigsNeedMarkerP(sigs))
      )
    );
    const err = (
      (al_truthy(needs) && (!al_truthy(hasMk)))
        ? ("cross-unit interface of " + al_str(u) + " uses Wave-T21 records without the t21 marker")
        : null
    );
    return xalT21aBuildPmap(tail(ks), imap, ntNames, mapPut(acc, u, [hasMk, needs, err]));
  }
}

/** Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`. */
/** @param {XalIdxvecmap} imap @returns {readonly unknown[]} */
function xalT21aBuildInfo(imap) {
  const ntNames = xalT21aNtNames(imap);
  return [ntNames, xalT21aBuildPmap(mapKeys(imap), imap, ntNames, new Map())];
}

/** Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6. */
/** @param {readonly unknown[]} ictx @returns {readonly unknown[]} */
function xalT21aInfoOf(ictx) {
  const cached = al_vec_get_or(ictx, 6n, null);
  if ((cached === null)) {
    return xalT21aBuildInfo(al_at(ictx, 0n));
  } else {
    return cached;
  }
}

/** Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error. */
/** @param {(() => readonly unknown[])} thunk @caps (!io !fs !exec !actors !try) @returns {readonly unknown[]} */
function xalT21aRunPipe(thunk) {
  const r = xaTry(thunk);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return [null, null, 0n, 0n, al_str(al_at(r, 1n)), null];
  }
}

/**
 * Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
 * diagnostic if its metadata or signatures use Wave-T21 records without the marker.
 */
/** @param {bigint} pidx @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21aChkProducer(pidx, ictx) {
  const pmap = al_at(xalT21aInfoOf(ictx), 1n);
  const pinfo = (pmap.get(pidx) ?? null);
  if ((al_truthy(pinfo) && al_truthy(al_at(pinfo, 2n)))) {
    throw new Error(al_at(pinfo, 2n));
  } else {
    return true;
  }
}

/** True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap). */
// local
/** @param {XalIntlist} pids @param {XalIdxvecmap} pmap @returns {boolean} */
function xalT21aPidsPendingP(pids, pmap) {
  if ((pids === null)) {
    return null;
  } else {
    const pinfo = (pmap.get(head(pids)) ?? null);
    if ((al_truthy(pinfo) && al_truthy(al_at(pinfo, 2n)))) {
      return true;
    } else {
      return xalT21aPidsPendingP(tail(pids), pmap);
    }
  }
}

/**
 * True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
 * own phase-2 re-derivation.
 */
/** @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21aAnyPendingP(ictx) {
  const pmap = al_at(xalT21aInfoOf(ictx), 1n);
  return xalT21aPidsPendingP(mapKeys(pmap), pmap);
}

/** Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`). */
// local
/** @param {XalIntlist} ks @param {XalIdxvecmap} pmap @returns {XalIdxvecmap} */
function xalT21aRelaxPmap(ks, pmap) {
  if ((ks === null)) {
    return pmap;
  } else {
    const pinfo = (pmap.get(head(ks)) ?? null);
    return xalT21aRelaxPmap(tail(ks), (
      (al_truthy(pinfo) && al_truthy(al_at(pinfo, 2n)))
        ? mapPut(pmap, head(ks), [true, al_at(pinfo, 1n), null])
        : pmap
    ));
  }
}

/**
 * Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
 * from the same compiler, and the strict context is still used for the final interfaces and every object compile.
 */
/** @param {readonly unknown[]} ictx @returns {readonly unknown[]} */
function xalT21aRelaxPending(ictx) {
  const info = xalT21aInfoOf(ictx);
  return [
    al_at(ictx, 0n),
    al_at(ictx, 1n),
    al_at(ictx, 2n),
    al_at(ictx, 3n),
    al_vec_get_or(ictx, 4n, null),
    al_vec_get_or(ictx, 5n, null),
    [al_at(info, 0n), xalT21aRelaxPmap(mapKeys(al_at(info, 1n)), al_at(info, 1n))]
  ];
}

/** True when producer `pidx` carries `(__xa_xif_feat "t21")`. */
// local
/** @param {bigint} pidx @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21aProdHasMarkerP(pidx, ictx) {
  const pinfo = ((al_at(xalT21aInfoOf(ictx), 1n)).get(pidx) ?? null);
  if ((pinfo === null)) {
    return null;
  } else {
    return al_at(pinfo, 0n);
  }
}

/** True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker. */
/** @param {XalIntlist} pids @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21aAnyT21ProducerP(pids, ictx) {
  if ((pids === null)) {
    return null;
  } else {
    const pinfo = ((al_at(xalT21aInfoOf(ictx), 1n)).get(head(pids)) ?? null);
    if ((al_truthy(pinfo) && (al_truthy(al_at(pinfo, 0n)) || al_truthy(al_at(pinfo, 1n))))) {
      return true;
    } else {
      return xalT21aAnyT21ProducerP(tail(pids), ictx);
    }
  }
}

/** True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters. */
// local
/** @param {string} m @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalT21aNtMetaNeedsP(m, self, tmap) {
  const r = tryParseLisp(m);
  if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
    return null;
  } else {
    const f = head(al_at(r, 1n));
    if ((xalListLen(f) === 7n)) {
      return xalXifSymsHitSib(xalXifSymsLoop([nth(4n, f)], null), nth(3n, f), self, tmap);
    } else {
      return null;
    }
  }
}

/** Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger. */
// local
/** @param {XalStrlist} metas @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalT21aNtMetasRefineP(metas, self, tmap) {
  if ((metas === null)) {
    return null;
  } else if ((al_truthy(stringEqAt(head(metas), 0n, "(__xa_newtype_meta ")) &&
    al_truthy(xalT21aNtMetaNeedsP(head(metas), self, tmap)))) {
    return true;
  } else {
    return xalT21aNtMetasRefineP(tail(metas), self, tmap);
  }
}

/** Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement). */
// local
/** @param {XalVeclist} sigs @param {bigint} self @param {XalStrset} ntNames @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalT21aSigsRefineP(sigs, self, ntNames, tmap) {
  if ((sigs === null)) {
    return null;
  } else if (al_truthy((() => {
    const stub = al_at(head(sigs), 2n);
    return (
      al_truthy(xalT21aSigNeedsT21P(stub, ntNames))
        ? xalXifSymsHitSib(xalXifMetaTrigSyms(stub), null, self, tmap)
        : null
    );
  })())) {
    return true;
  } else {
    return xalT21aSigsRefineP(tail(sigs), self, ntNames, tmap);
  }
}

/** Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes. */
/** @param {bigint} self @param {readonly unknown[]} rec @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21aNeedsRefineP(self, rec, ictx) {
  const ntNames = al_at(xalT21aInfoOf(ictx), 0n);
  const tmap = al_at(ictx, 1n);
  return al_or(
    xalT21aNtMetasRefineP(al_at(rec, 1n), self, tmap),
    () => ((al_len(ntNames) > 0n) ? xalT21aSigsRefineP(al_at(rec, 2n), self, ntNames, tmap) : null)
  );
}

/** Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`. */
// local
/** @param {XalStrlist} snames @param {XalVecmap} smap @param {XalIdxset} acc @returns {XalIdxset} */
function xalT21aSigProds(snames, smap, acc) {
  if ((snames === null)) {
    return acc;
  } else {
    const rec = (smap.get(head(snames)) ?? null);
    return xalT21aSigProds(tail(snames), smap, (al_truthy(rec) ? mapPut(acc, al_at(rec, 0n), true) : acc));
  }
}

/** Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order. */
// local
/** @param {XalStrlist} snames @param {bigint} pidx @param {XalVecmap} smap @param {XalStrlist} acc @returns {XalStrlist} */
function xalT21aSigsForProd(snames, pidx, smap, acc) {
  if ((snames === null)) {
    return reverse(acc);
  } else {
    const rec = (smap.get(head(snames)) ?? null);
    return xalT21aSigsForProd(tail(snames), pidx, smap, ((al_truthy(rec) && (al_at(rec, 0n) === pidx)) ? cons(head(snames), acc) : acc));
  }
}

/** Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order). */
// local
/** @param {XalStrlist} xs @param {XalStrlist} acc @returns {XalStrlist} */
function xalT21aPushRev(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalT21aPushRev(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
 * in sorted name order, accumulating items in reverse order into `acc`.
 */
// local
/** @param {XalIntlist} pids @param {XalIdxset} mods @param {XalStrlist} snames @param {readonly unknown[]} ictx @param {XalStrlist} acc @returns {XalStrlist} */
function xalT21aGroupItemsLoop(pids, mods, snames, ictx, acc) {
  if ((pids === null)) {
    return acc;
  } else {
    const p = head(pids);
    const _chk = xalT21aChkProducer(p, ictx);
    const mRev = (mods.has(p) ? xalXifMetaItemsOne(al_at(((al_at(ictx, 0n)).get(p) ?? null), 1n), null) : null);
    const psigs = xalT21aSigsForProd(snames, p, al_at(ictx, 2n), null);
    const sRev = xalXifSigItems(psigs, al_at(ictx, 2n), null);
    if (((mRev === null) && (sRev === null))) {
      return xalT21aGroupItemsLoop(tail(pids), mods, snames, ictx, acc);
    } else {
      const bnd = ("(xif-unit " + al_str(p) + " " + (al_truthy(xalT21aProdHasMarkerP(p, ictx)) ? "t" : "nil") + ")\n");
      const __th_1 = acc;
      const __th_2 = cons(bnd, __th_1);
      const __th_3 = xalT21aPushRev(reverse(mRev), __th_2);
      const __th_4 = xalT21aPushRev(reverse(sRev), __th_3);
      return xalT21aGroupItemsLoop(tail(pids), mods, snames, ictx, __th_4);
    }
  }
}

/**
 * Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
 * Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
 */
/** @param {XalIdxset} mods @param {readonly unknown[]} ictx @returns {string} */
function xalT21aMetaTextFor(mods, ictx) {
  const midx = xalXifSortFx(mapKeys(mods));
  if ((midx === null)) {
    return "";
  } else if (al_truthy(xalT21aAnyT21ProducerP(midx, ictx))) {
    const items = xalT21aGroupItemsLoop(midx, mods, null, ictx, null);
    if ((items === null)) {
      return "";
    } else {
      return bytesConcat(cons("(", append(reverse(items), [")\n"])));
    }
  } else {
    const mItems = xalXifMetaItems(midx, ictx, null);
    if ((mItems === null)) {
      return "";
    } else {
      return bytesConcat(cons("(", append(reverse(mItems), [")\n"])));
    }
  }
}

/**
 * Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
 * when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
 */
/** @param {XalIdxset} mods @param {XalStrlist} snames @param {XalStrset} ustd @param {readonly unknown[]} ictx @returns {string} */
function xalT21aTextOf(mods, snames, ustd, ictx) {
  const pAll = xalT21aSigProds(snames, al_at(ictx, 2n), mods);
  const pids = xalXifSortFx(mapKeys(pAll));
  const uItems = xalXifUstdItems(xalSortStrList(mapKeys(ustd)), null);
  if (al_truthy(xalT21aAnyT21ProducerP(pids, ictx))) {
    const gItems = xalT21aGroupItemsLoop(pids, mods, snames, ictx, null);
    if (((gItems === null) && (uItems === null))) {
      return "";
    } else {
      return bytesConcat(cons("(", append(reverse(gItems), append(reverse(uItems), [")\n"]))));
    }
  } else {
    const midx = xalXifSortFx(mapKeys(mods));
    const mItems = xalXifMetaItems(midx, ictx, null);
    const sItems = xalXifSigItems(snames, al_at(ictx, 2n), null);
    if (((mItems === null) && (sItems === null) && (uItems === null))) {
      return "";
    } else {
      return bytesConcat(cons("(", append(reverse(mItems), append(reverse(sItems), append(reverse(uItems), [")\n"])))));
    }
  }
}

/** Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text. */
// local
/** @param {string} label @param {string} needle @param {(() => unknown)} thunk @caps !try @returns {(string | null)} */
function xalT21aStExpectErr(label, needle, thunk) {
  const r = xaTry(thunk);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return ("Self-test failed: t21a " + label + ": expected error containing " + needle + ", got ok");
  } else if ((stringFind(al_str(al_at(r, 1n)), needle, 0n) >= 0n)) {
    return null;
  } else {
    return ("Self-test failed: t21a " + label + ": expected " + needle + ", got " + al_str(al_at(r, 1n)));
  }
}

/** Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers. */
// local
/** @returns {(string | null)} */
function xalT21aStRecords() {
  const nt1 = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const nt2 = "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)";
  const nt3 = "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)";
  const nt4 = "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))";
  const nt5 = "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)";
  const bad = [
    "(__xa_xif_feat \"t99\")",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
    "(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))"
  ];
  const dh1 = al_at(xalScanSigs("(newtype UserId i64)\n"), 7n);
  const dh2 = al_at(xalScanSigs("(newtype UserId f64)\n"), 7n);
  const tmap = mapPut(new Map(), "buf", [0n]);
  const [hk1, may1] = xalIfaceHeaderKey("(newtype UserId i64)\n", "0123456789abcdef");
  const [hk2, may2] = xalIfaceHeaderKey("(newtype UserId f64)\n", "fedcba9876543210");
  if ((!(al_equal(xalSigScannerVer(), "xsg8-scan-v10")))) {
    return "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10";
  } else if ((!(al_map_get_or(al_at(xalScanSigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)"), 8n), "f-rec", 0n) === 1n))) {
    return "Self-test failed: xal-scan-sigs missed !record uniqueness bit";
  } else if ((!(al_truthy(xalXifValidMetaP("(__xa_xif_feat \"t21\")")) &&
    (xalXifMetaDupKey("(__xa_xif_feat \"t21\")") === null)))) {
    return "Self-test failed: t21a feature marker validation or dup key";
  } else if ((!(al_truthy(xalXifValidMetaP(nt1)) &&
    al_truthy(xalXifValidMetaP(nt2)) &&
    al_truthy(xalXifValidMetaP(nt3)) &&
    al_truthy(xalXifValidMetaP(nt4)) &&
    al_truthy(xalXifValidMetaP(nt5))))) {
    return "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta";
  } else if (al_truthy(xalStAnyValidMetaP(bad))) {
    return "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker";
  } else if (((!al_truthy(may1)) || (!al_truthy(may2)) || (al_len(hk1) === 0n) || al_equal(hk1, hk2))) {
    return "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype";
  } else if (((al_len(dh1) === 0n) || al_equal(dh1, dh2))) {
    return "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration";
  } else if ((!(al_equal(xalXifTrigIdxs("&buf", tmap), [0n]) && al_equal(xalXifTrigIdxs("!buf", tmap), [0n])))) {
    return "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &";
  } else {
    return null;
  }
}

/** Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision. */
// local
/** @returns {(string | null)} */
function xalT21aStDups() {
  const ntI = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const ntF = "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)";
  const stU = "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)";
  const paths = ["a.aln", "b.aln"];
  const imapSame = mapPut(mapPut(new Map(), 0n, [null, [ntI], null]), 1n, [null, [ntI], null]);
  const imapDiff = mapPut(mapPut(new Map(), 0n, [null, [ntI], null]), 1n, [null, [ntF], null]);
  const imapColl = mapPut(mapPut(new Map(), 0n, [null, [stU], null]), 1n, [null, [ntI], null]);
  const errSame = xalXifDupCheck(0n, 2n, imapSame, paths, new Map());
  const errDiff = xalXifDupCheck(0n, 2n, imapDiff, paths, new Map());
  const errColl = xalXifDupCheck(0n, 2n, imapColl, paths, new Map());
  if ((!(errSame === null))) {
    return ("Self-test failed: t21a identical newtype metas did not merge: " + al_str(errSame));
  } else if (((errDiff === null) || (stringFind(errDiff, "cross-unit newtype mismatch: userid", 0n) < 0n))) {
    return ("Self-test failed: t21a conflicting newtype metas not rejected: " + al_str(errDiff));
  } else if (((errColl === null) || (stringFind(errColl, "cross-unit newtype mismatch: userid", 0n) < 0n))) {
    return ("Self-test failed: t21a newtype/struct collision not rejected: " + al_str(errColl));
  } else {
    return null;
  }
}

/** Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders. */
// local
/** @caps !try @returns {(string | null)} */
function xalT21aStProducers() {
  const mk = "(__xa_xif_feat \"t21\")";
  const nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const sgNt = ["use-id", 1n, "(def use-id ((u UserId)) -> i64 nil)"];
  const sgOk = ["plain", 1n, "(def plain ((x i64)) -> i64 nil)"];
  const sgCl = ["grow", 1n, "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)"];
  const imNomk = mapPut(mapPut(new Map(), 0n, [["userid"], [nt], null]), 1n, [null, null, null]);
  const icNomk = xalXifContext(imNomk, 2n, new Map());
  const imSigOk = mapPut(mapPut(mapPut(new Map(), 0n, [["userid"], [mk, nt], null]), 1n, [null, [mk], [sgNt]]), 2n, [null, null, null]);
  const icSigOk = xalXifContext(imSigOk, 3n, new Map());
  const imSigBad = mapPut(mapPut(mapPut(new Map(), 0n, [["userid"], [mk, nt], null]), 1n, [null, null, [sgNt]]), 2n, [null, null, null]);
  const icSigBad = xalXifContext(imSigBad, 3n, new Map());
  const imRevBad = mapPut(mapPut(mapPut(new Map(), 0n, [null, null, [sgNt]]), 1n, [["userid"], [mk, nt], null]), 2n, [null, null, null]);
  const icRevBad = xalXifContext(imRevBad, 3n, new Map());
  const imAbOk = mapPut(mapPut(mapPut(new Map(), 0n, [["userid"], [mk, nt], null]), 1n, [null, null, [sgOk]]), 2n, [null, null, null]);
  const icAbOk = xalXifContext(imAbOk, 3n, new Map());
  const imBaOk = mapPut(mapPut(mapPut(new Map(), 0n, [null, null, [sgOk]]), 1n, [["userid"], [mk, nt], null]), 2n, [null, null, null]);
  const icBaOk = xalXifContext(imBaOk, 3n, new Map());
  const imClBad = mapPut(mapPut(new Map(), 0n, [null, null, [sgCl]]), 1n, [null, null, null]);
  const icClBad = xalXifContext(imClBad, 2n, new Map());
  const cUid = bytesConcat([bytesU32(6n), "userid"]);
  const cUse = bytesConcat([bytesU32(6n), "use-id"]);
  const cBoth = bytesConcat([bytesU32(6n), "userid", bytesU32(5n), "plain"]);
  const cGrow = bytesConcat([bytesU32(4n), "grow"]);
  return al_or(
    xalT21aStExpectErr("meta-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (() => {
      return xalXifMetaTextFor(1n, cUid, "", "", icNomk);
    })),
    () => al_or(
      xalT21aStExpectErr("sig-only-without-marker", "cross-unit interface of 1 uses Wave-T21 records without the t21 marker", (() => {
        return xalXifTextFor(2n, cUse, "", "", icSigBad);
      })),
      () => al_or(
        xalT21aStExpectErr("two-prods-ba-rej", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (() => {
          return xalXifTextFor(2n, cUse, "", "", icRevBad);
        })),
        () => al_or(
          xalT21aStExpectErr("compound-len-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (() => {
            return xalXifTextFor(1n, cGrow, "", "", icClBad);
          })),
          () => (() => {
            const ok1 = xalXifTextFor(2n, cUse, "", "", icSigOk);
            const ok2 = xalXifTextFor(2n, cBoth, "", "", icAbOk);
            const ok3 = xalXifTextFor(2n, cBoth, "", "", icBaOk);
            if (((stringFind(ok1, "(xif-unit 0 t)\n", 0n) < 0n) ||
              (stringFind(ok1, "(xif-unit 1 t)\n", 0n) < 0n) ||
              (stringFind(ok1, "(xif-sig \"use-id\"", 0n) < 0n))) {
              return ("Self-test failed: t21a sig-only producer grouping: " + ok1);
            } else if (((stringFind(ok2, "(xif-unit 0 t)\n", 0n) < 0n) ||
              (stringFind(ok2, "(xif-unit 1 nil)\n", 0n) < 0n))) {
              return ("Self-test failed: t21a two-producers AB grouping: " + ok2);
            } else if (((stringFind(ok3, "(xif-unit 0 nil)\n", 0n) < 0n) ||
              (stringFind(ok3, "(xif-unit 1 t)\n", 0n) < 0n))) {
              return ("Self-test failed: t21a two-producers BA grouping: " + ok3);
            } else {
              return null;
            }
          })()
        )
      )
    )
  );
}

/**
 * Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
 * stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
 */
// local
/** @returns {(string | null)} */
function xalT21aStGrouping() {
  const mk = "(__xa_xif_feat \"t21\")";
  const nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const st = "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)";
  const sgA = ["alpha", 1n, "(def alpha ((u UserId)) -> i64 nil)"];
  const sgB = ["beta", 1n, "(def beta ((x i64)) -> i64 nil)"];
  const imLeg = mapPut(mapPut(new Map(), 0n, [["pt"], [st], [sgB]]), 1n, [null, null, null]);
  const icLeg = xalXifContext(imLeg, 2n, new Map());
  const cLeg = bytesConcat([bytesU32(2n), "pt", bytesU32(4n), "beta"]);
  const tLeg = xalXifTextFor(1n, cLeg, "", "", icLeg);
  const mLeg = xalXifMetaTextFor(1n, cLeg, "", "", icLeg);
  const imT21 = mapPut(mapPut(mapPut(new Map(), 0n, [["userid"], [mk, nt], [sgA]]), 1n, [null, null, [sgB]]), 2n, [null, null, null]);
  const icT21 = xalXifContext(imT21, 3n, mapPut(new Map(), "my-std", true));
  const cT21 = bytesConcat([bytesU32(6n), "userid", bytesU32(5n), "alpha", bytesU32(4n), "beta", bytesU32(6n), "my-std"]);
  const tT21 = xalXifTextFor(2n, cT21, "", "", icT21);
  const tPin = xalXifItemsWithPins(tT21, "(xif-meta (__xa_data_base \"d\" 1000))");
  const mT21 = xalXifMetaTextFor(2n, cT21, "", "", icT21);
  const pU0 = stringFind(tPin, "(xif-unit 0 t)\n", 0n);
  const pNt = stringFind(tPin, "(xif-meta (__xa_newtype_meta", 0n);
  const pAl = stringFind(tPin, "(xif-sig \"alpha\"", 0n);
  const pU1 = stringFind(tPin, "(xif-unit 1 nil)\n", 0n);
  const pBe = stringFind(tPin, "(xif-sig \"beta\"", 0n);
  const pUs = stringFind(tPin, "(xif-ustd \"my-std\")", 0n);
  const pDb = stringFind(tPin, "(xif-meta (__xa_data_base", 0n);
  if (((stringFind(tLeg, "xif-unit", 0n) >= 0n) || (stringFind(mLeg, "xif-unit", 0n) >= 0n))) {
    return "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary";
  } else if ((!((pU0 >= 0n) &&
    (pNt > pU0) &&
    (pAl > pNt) &&
    (pU1 > pAl) &&
    (pBe > pU1) &&
    (pUs > pBe) &&
    (pDb > pUs)))) {
    return ("Self-test failed: t21a grouped output order wrong: " + tPin);
  } else if (((stringFind(mT21, "(xif-unit 0 t)\n", 0n) < 0n) ||
    (stringFind(mT21, "(xif-meta (__xa_newtype_meta", 0n) < 0n) ||
    (stringFind(mT21, "xif-sig", 0n) >= 0n))) {
    return ("Self-test failed: t21a meta-text-for grouping wrong: " + mT21);
  } else if ((!(al_truthy(xalT21aNeedsRefineP(1n, [null, null, [sgA]], icT21))))) {
    return "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype";
  } else {
    return null;
  }
}

/** Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil. */
/** @caps !try @returns {(string | null)} */
function xalRunSelfTestT21a() {
  return al_or(
    xalT21aStRecords(),
    () => al_or(xalT21aStDups(), () => al_or(xalT21aStProducers(), () => xalT21aStGrouping()))
  );
}

