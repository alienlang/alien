// [Alien pure view (js) | 52 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Tests whether a lowercase head names a Wave-T18E record. */
/** @param {string} h @returns {boolean} */
function xalXuHeadP(h) {
  return xalT15MemberP(h, ["__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none"]);
}

/**
 * The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
 * digits stay and every other byte becomes `z<hh>`.
 */
/** @param {string} s @returns {string} */
function xalXuZenc(s) {
  const low = stringDowncase(s);
  return xalXuZencLoop(low, 0n, al_len(low), null);
}

/** Byte loop of `xal-xu-zenc`. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XalStrlist} acc @returns {string} */
function xalXuZencLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    return xalXuZencLoop(s, al_wrap((i + 1n)), n, cons(
      ((c === 122n) ? "zz" : ((((c >= 97n) && (c <= 122n)) || ((c >= 48n) && (c <= 57n))) ? al_sub(s, i, al_wrap((i + 1n))) : ("z" + (xalXuHex((c >> 4n)) + xalXuHex((c & 15n)))))),
      acc
    ));
  }
}

/** Lowercase hex digit of a nibble. */
/** @param {bigint} v @returns {string} */
function xalXuHex(v) {
  return al_sub("0123456789abcdef", v, al_wrap((v + 1n)));
}

/** Base name of a possibly module-qualified name. */
/** @param {string} nm @returns {string} */
function xalXuBase(nm) {
  const sl = xalXifLastSlash(nm, 0n, al_len(nm), -1n);
  if ((sl < 0n)) {
    return nm;
  } else {
    return al_sub(nm, al_wrap((sl + 1n)), al_len(nm));
  }
}

/** Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`. */
/** @param {string} tlow @param {string} comp @returns {string} */
function xalXuBimplPfx(tlow, comp) {
  return ("__xat_bimpl_" + (xalXuZenc(tlow) + ("_" + (comp + "_"))));
}

/** Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`. */
/** @param {string} tlow @param {string} m @returns {string} */
function xalXuTdefName(tlow, m) {
  return ("__xat_tdef_" + (xalXuZenc(tlow) + ("_" + xalXuZenc(xalXuBase(m)))));
}

/**
 * A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
 * `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
 */
/** @returns {boolean} */
function xalXuTnameP(s) {
  return (
    stringp(s)
      ? (
        (al_len(s) > 0n)
          ? (
            al_equal(s, stringDowncase(s))
              ? (
                (stringFind(s, "__xat_", 0n) < 0n)
                  ? (
                    (stringFind(s, " ", 0n) < 0n)
                      ? (() => {
                        const sl = stringFind(s, "/", 0n);
                        return (
                          (sl < 0n)
                            ? true
                            : (
                              (sl > 0n)
                                ? (
                                  (sl < al_wrap((al_len(s) - 1n)))
                                    ? ((stringFind(s, "/", al_wrap((sl + 1n))) < 0n) ? xalXuModnameP(al_sub(s, 0n, sl)) : null)
                                    : null
                                )
                                : null
                            )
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
  );
}

/**
 * A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
 * `-` (the compiler's `xa-mod-valid-name-p`).
 */
/** @param {string} s @returns {boolean} */
function xalXuModnameP(s) {
  return (
    (al_len(s) >= 1n)
      ? (
        (al_len(s) <= 64n)
          ? ((xalXuCountByte(s, 46n, 0n, 0n) <= 7n) ? xalXuModnameLoop(s, 0n, al_len(s), true) : null)
          : null
      )
      : null
  );
}

/** Number of bytes `b` in `s` from `i`. */
/** @param {string} s @param {bigint} b @param {bigint} i @param {bigint} acc @returns {bigint} */
function xalXuCountByte(s, b, i, acc) {
  if ((i >= al_len(s))) {
    return acc;
  } else {
    return xalXuCountByte(s, b, al_wrap((i + 1n)), ((al_at(s, i) === b) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} start @returns {boolean} */
function xalXuModnameLoop(s, i, n, start) {
  if ((i >= n)) {
    return al_bool((!al_truthy(start)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (al_truthy(start)) {
        return null;
      } else {
        return xalXuModnameLoop(s, al_wrap((i + 1n)), n, true);
      }
    } else if ((((c >= 97n) && (c <= 122n)) || (c === 95n))) {
      return xalXuModnameLoop(s, al_wrap((i + 1n)), n, null);
    } else if (((!al_truthy(start)) && (((c >= 48n) && (c <= 57n)) || (c === 45n)))) {
      return xalXuModnameLoop(s, al_wrap((i + 1n)), n, null);
    } else {
      return null;
    }
  }
}

/** Every string of a list is a valid published trait name. */
/** @returns {boolean} */
function xalXuTnamesP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xalXuTnameP(head(xs))))) {
    return xalXuTnamesP(tail(xs));
  } else {
    return null;
  }
}

/**
 * The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
 * variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
 * for any other shape.
 */
/** @param {XalStrlist} ivs @returns {unknown} */
function xalXuTargetsComp(ts, ivs, acc) {
  if ((!pairp(ts))) {
    return acc;
  } else {
    const t0 = head(ts);
    const c = ((symbolp(t0) && (!(t0 === null)) && al_truthy(xalT15MemberP(stringDowncase(al_str(t0)), ivs))) ? "zv" : ((symbolp(t0) && (!(t0 === null))) ? xalXuZenc(al_str(t0)) : ((pairp(t0) && symbolp(head(t0)) && (!(head(t0) === null))) ? xalXuZenc(al_str(head(t0))) : null)));
    if ((c === null)) {
      return null;
    } else {
      return xalXuTargetsComp(tail(ts), ivs, ((acc === null) ? c : (acc + ("__" + c))));
    }
  }
}

/** A mangled component: non-empty lowercase letters, digits and `_`. */
/** @returns {boolean} */
function xalXuCompP(s) {
  return (stringp(s) ? ((al_len(s) > 0n) ? xalXuCompLoop(s, 0n, al_len(s)) : null) : null);
}

/** Byte loop of `xal-xu-comp-p`. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xalXuCompLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return (
      (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 95n)))
    );
  })())) {
    return xalXuCompLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** A default-method name: a non-empty lowercase base name outside `__xat_`. */
/** @returns {boolean} */
function xalXuMethP(s) {
  return (
    stringp(s) &&
    (
      al_bool((al_len(s) > 0n)) &&
      (
        al_equal(s, stringDowncase(s)) &&
        (al_bool((stringFind(s, "/", 0n) < 0n)) && al_bool((stringFind(s, "__xat_", 0n) < 0n)))
      )
    )
  );
}

/** An owner slot: "" (a top-level impl) or a lowercase module name. */
/** @returns {boolean} */
function xalXuOwnerP(s) {
  return (
    stringp(s)
      ? (al_equal(s, "") ? true : (al_equal(s, stringDowncase(s)) ? xalXuModnameP(s) : null))
      : null
  );
}

/**
 * Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
 * constraint a valid trait name.
 */
/** @param {XalStrset} seen @returns {boolean} */
function xalXuIvarsP(es, seen) {
  if ((es === null)) {
    return true;
  } else if ((!pairp(es))) {
    return null;
  } else if ((pairp(head(es)) &&
    al_truthy(xalXifProperListP(head(es))) &&
    al_truthy(xalXuLstrsP(head(es))) &&
    (!seen.has(head(head(es)))) &&
    al_truthy(xalXuMethP(head(head(es)))) &&
    al_truthy(xalXuTnamesP(tail(head(es)))))) {
    return xalXuIvarsP(tail(es), mapPut(seen, head(head(es)), true));
  } else {
    return null;
  }
}

/** A proper list of non-empty lowercase strings. */
/** @returns {boolean} */
function xalXuLstrsP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) &&
    stringp(head(xs)) &&
    (al_len(head(xs)) > 0n) &&
    al_equal(head(xs), stringDowncase(head(xs))))) {
    return xalXuLstrsP(tail(xs));
  } else {
    return null;
  }
}

/**
 * One parameterized-impl method template: a proper definition whose header names a template of this impl over
 * valid generic parameters (constrained or not), with proper parameters and a body.
 */
/** @param {string} pfx @returns {boolean} */
function xalXuBdefP(f, pfx) {
  return (
    pairp(f)
      ? (
        al_truthy(xalXifProperListP(f))
          ? (
            (xalListLen(f) >= 4n)
              ? (
                symbolp(head(f))
                  ? (
                    (!(head(f) === null))
                      ? (
                        al_truthy(xalT15MemberP(stringDowncase(al_str(head(f))), ["def", "def-", "defun", "defun-local"]))
                          ? (
                            al_truthy((() => {
                              const hdr = nth(1n, f);
                              return (
                                pairp(hdr)
                                  ? (
                                    al_truthy(xalXifProperListP(hdr))
                                      ? (
                                        symbolp(head(hdr))
                                          ? (
                                            (!(head(hdr) === null))
                                              ? (
                                                pairp(tail(hdr))
                                                  ? (
                                                    al_truthy((() => {
                                                      const nm = stringDowncase(al_str(head(hdr)));
                                                      return (
                                                        (al_len(nm) > al_len(pfx))
                                                          ? (al_truthy(stringEqAt(nm, 0n, pfx)) ? xalXuCompP(al_sub(nm, al_len(pfx), al_len(nm))) : null)
                                                          : null
                                                      );
                                                    })())
                                                      ? xalXuTpsP(tail(hdr))
                                                      : null
                                                  )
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
                            })())
                              ? (al_truthy(xalXifProperListP(nth(2n, f))) ? xalTgenHasBodyP(tail(tail(tail(f)))) : null)
                              : null
                          )
                          : null
                      )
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

/** Generic parameters of a method template header: bare or constrained entries, or a `:where` tail. */
/** @returns {boolean} */
function xalXuTpsP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && symbolp(head(xs)) && al_equal(stringDowncase(al_str(head(xs))), ":where"))) {
    return xalT15WhereP(tail(xs));
  } else if ((pairp(xs) && al_truthy(xalTgenTpP(head(xs))))) {
    return xalXuTpsP(tail(xs));
  } else {
    return null;
  }
}

/** Every template of a group, with distinct names. */
/** @param {string} pfx @param {XalStrset} seen @returns {boolean} */
function xalXuBdefsP(ds, pfx, seen) {
  if ((ds === null)) {
    return true;
  } else if ((!pairp(ds))) {
    return null;
  } else if ((al_truthy(xalXuBdefP(head(ds), pfx)) &&
    (!(seen.has(stringDowncase(al_str(head(nth(1n, head(ds)))))))))) {
    return xalXuBdefsP(tail(ds), pfx, mapPut(seen, stringDowncase(al_str(head(nth(1n, head(ds))))), true));
  } else {
    return null;
  }
}

/**
 * A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
 * private entry only for a module-qualified function of the owning module.
 */
/** @param {string} own @returns {boolean} */
function xalXuLinksP(ls, own) {
  if ((ls === null)) {
    return true;
  } else if ((!pairp(ls))) {
    return null;
  } else if ((pairp(head(ls)) &&
    al_truthy(xalXifProperListP(head(ls))) &&
    (xalListLen(head(ls)) === 6n) &&
    al_truthy(xalTgenNameP(nth(0n, head(ls)))) &&
    al_truthy(xalTgenLinksP([head(ls)], xalTgenModOf(nth(0n, head(ls))))) &&
    (al_eq(nth(4n, head(ls)), true) ||
      ((al_len(own) > 0n) && al_equal(xalTgenModOf(nth(0n, head(ls))), own))))) {
    return xalXuLinksP(tail(ls), own);
  } else {
    return null;
  }
}

/** A non-empty proper list of type expressions. */
/** @returns {boolean} */
function xalXuTargetsP(ts) {
  return (pairp(ts) ? (al_truthy(xalXifProperListP(ts)) ? xalT15TyxP([ts]) : null) : null);
}

/**
 * `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
 * record must be spelled in the compiler's lowercase.
 */
/** @param {string} h @param {string} m @returns {boolean} */
function xalXuValidP(h, m, f) {
  return (
    al_truthy(stringEqAt(m, 0n, ("(" + (h + " "))))
      ? (
        al_truthy(xalXuTnameP(nth(1n, f)))
          ? (al_equal(h, "__xa_pimpl_meta") ? (
            (xalListLen(f) === 9n)
              ? (
                al_truthy(xalXuCompP(nth(2n, f)))
                  ? (
                    al_truthy(xalXuTargetsP(nth(3n, f)))
                      ? (
                        al_truthy(xalXifProperListP(nth(4n, f)))
                          ? (
                            al_truthy(xalXuIvarsP(nth(4n, f), new Map()))
                              ? (
                                al_truthy(xalXuOwnerP(nth(5n, f)))
                                  ? (
                                    al_truthy(xalT15IvarsUsedP(xalT15IvarNames(nth(4n, f), null), nth(3n, f)))
                                      ? (
                                        al_equal(xalXuTargetsComp(nth(3n, f), xalT15IvarNames(nth(4n, f), null), null), nth(2n, f))
                                          ? (
                                            pairp(nth(6n, f))
                                              ? (
                                                al_truthy(xalXuBdefsP(nth(6n, f), xalXuBimplPfx(nth(1n, f), nth(2n, f)), new Map()))
                                                  ? (al_truthy(xalXuLinksP(nth(7n, f), nth(5n, f))) ? xalTgenFreesP(nth(8n, f)) : null)
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          ) : (al_equal(h, "__xa_tdef_meta") ? (
            (xalListLen(f) === 7n)
              ? (
                al_truthy(xalXuMethP(nth(2n, f)))
                  ? (
                    al_truthy(xalXuOwnerP(nth(3n, f)))
                      ? (
                        al_equal(nth(3n, f), xalTgenModOf(nth(1n, f)))
                          ? (
                            al_truthy(xalTgenDefP(nth(4n, f), xalXuTdefName(nth(1n, f), nth(2n, f))))
                              ? (al_truthy(xalXuLinksP(nth(5n, f), nth(3n, f))) ? xalTgenFreesP(nth(6n, f)) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          ) : (al_equal(h, "__xa_pimpl_none") ? (
            (xalListLen(f) === 4n)
              ? (
                al_truthy(xalXuCompP(nth(2n, f)))
                  ? (stringp(nth(3n, f)) && al_bool((al_len(nth(3n, f)) > 0n)))
                  : null
              )
              : null
          ) : (al_equal(h, "__xa_tdef_none") ? (
            (xalListLen(f) === 4n)
              ? (
                al_truthy(xalXuMethP(nth(2n, f)))
                  ? (stringp(nth(3n, f)) && al_bool((al_len(nth(3n, f)) > 0n)))
                  : null
              )
              : null
          ) : null))))
          : null
      )
      : null
  );
}

/** Parses one metadata text into its form, or nil. */
/** @param {string} m @returns {unknown} */
function xalXuParse(m) {
  const r = tryParseLisp(m);
  if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))) {
    return head(al_at(r, 1n));
  } else {
    return null;
  }
}

/**
 * The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
 * record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
 */
/** @param {string} m @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXuTgenForms(m, acc) {
  const h = xalT15MetaHead(m);
  const f = ((al_equal(h, "__xa_pimpl_meta") || al_equal(h, "__xa_tdef_meta")) ? xalXuParse(m) : null);
  if ((!pairp(f))) {
    return acc;
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return cons([sym("__xa_tgen_meta"), "", true, nth(4n, f), nth(5n, f), nth(6n, f)], acc);
  } else {
    return cons([sym("__xa_tgen_meta"), "", true, null, nth(7n, f), nth(8n, f)], acc);
  }
}

/**
 * Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
 * default method in the manifest.
 */
/** @param {string} m */
function xalXuDupKey(m) {
  const h = xalT15MetaHead(m);
  const f = xalXuParse(m);
  if ((!(pairp(f) && (xalListLen(f) >= 3n) && stringp(nth(1n, f)) && stringp(nth(2n, f))))) {
    return null;
  } else if ((al_equal(h, "__xa_pimpl_meta") || al_equal(h, "__xa_pimpl_none"))) {
    return cons("pimpl", (nth(1n, f) + (" at " + nth(2n, f))));
  } else {
    return cons("tdef", (nth(1n, f) + (" method " + nth(2n, f))));
  }
}

/** Mangled method names of the impl records of one trait in one unit's metadata texts. */
/** @param {XalStrlist} ms @param {string} tlow @param {XalStrset} acc @returns {XalStrset} */
function xalXuImplNames(ms, tlow, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const h = xalT15MetaHead(head(ms));
    const f = (
      (al_equal(h, "__xa_impl_meta") || al_equal(h, "__xa_impl_meta2"))
        ? xalXuParse(head(ms))
        : null
    );
    return xalXuImplNames(tail(ms), tlow, (
      (pairp(f) && (xalListLen(f) >= 4n) && al_equal(nth(1n, f), tlow))
        ? xalXuMangled(nth(3n, f), acc)
        : acc
    ));
  }
}

/** Adds the mangled names of a `(("<m>" "<mangled>") ...)` list. */
/** @param {XalStrset} acc @returns {XalStrset} */
function xalXuMangled(ps, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && stringp(nth(1n, head(ps))))) {
    return xalXuMangled(tail(ps), mapPut(acc, nth(1n, head(ps)), true));
  } else {
    return xalXuMangled(tail(ps), acc);
  }
}

/** Tests whether some template of a group is named by an impl record of the same unit. */
/** @param {XalStrset} names @returns {boolean} */
function xalXuSomeNamedP(ds, names) {
  if ((!pairp(ds))) {
    return null;
  } else if (names.has(stringDowncase(al_str(head(nth(1n, head(ds))))))) {
    return true;
  } else {
    return xalXuSomeNamedP(tail(ds), names);
  }
}

/**
 * One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
 * targets with every declared variable as a pattern variable and every other position a constructor pattern or
 * a concrete key, the shape `xal-t15-overlap-p` compares.
 */
/** @param {unknown} f @param {bigint} idx */
function xalXuTarget(f, idx) {
  return [
    nth(1n, f),
    xalXuPats(nth(3n, f), xalT15IvarNames(nth(4n, f), null), null),
    xalT15PatsShow(nth(3n, f), null),
    idx
  ];
}

/** Pattern form of a target list. */
/** @param {XalStrlist} ivs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXuPats(ts, ivs, acc) {
  if ((!pairp(ts))) {
    return reverse(acc);
  } else {
    const t0 = head(ts);
    return xalXuPats(tail(ts), ivs, cons(
      ((symbolp(t0) && (!(t0 === null)) && al_truthy(xalT15MemberP(stringDowncase(al_str(t0)), ivs))) ? t0 : ((pairp(t0) && symbolp(head(t0))) ? t0 : (symbolp(t0) ? stringDowncase(al_str(t0)) : formatSexp(t0)))),
      acc
    ));
  }
}

/**
 * Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
 * another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
 * trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
 * module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
 * record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
 * `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
 */
/** @param {XalStrlist} ms @param {XalStrlist} all @param {bigint} idx @param {readonly unknown[]} prev @param {XalStrlist} paths @param {ReadonlyMap<string, unknown>} tm @param {XalStrset} mods @param {XalStrset} sn */
function xalXuUnit(ms, all, idx, prev, paths, tm, mods, sn) {
  if ((ms === null)) {
    return cons(null, prev);
  } else {
    const h = xalT15MetaHead(head(ms));
    const f = ((al_truthy(xalXuHeadP(h)) || al_equal(h, "__xa_tgen_meta")) ? xalXuParse(head(ms)) : null);
    const e = ((!pairp(f)) ? null : (al_equal(h, "__xa_tgen_meta") ? xalXuTgenErr(f, mods, sn) : xalXuOwnErr(h, f, all, idx, tm, mods, sn)));
    if ((!pairp(f))) {
      return xalXuUnit(tail(ms), all, idx, prev, paths, tm, mods, sn);
    } else if (al_truthy(e)) {
      return cons(
        ("Link error: " + (h + (" record of " + (nth(1n, f) + (" in " + (nth(idx, paths) + (": " + e))))))),
        prev
      );
    } else if ((!(al_equal(h, "__xa_pimpl_meta")))) {
      return xalXuUnit(tail(ms), all, idx, prev, paths, tm, mods, sn);
    } else {
      const tg = xalXuTarget(f, idx);
      const oe = xalT15OverlapOne(tg, prev, paths);
      if (al_truthy(oe)) {
        return cons(oe, prev);
      } else {
        return xalXuUnit(tail(ms), all, idx, cons(tg, prev), paths, tm, mods, sn);
      }
    }
  }
}

/**
 * Ownership error of the link list of a template record published by one unit, or nil. Every function a template
 * of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
 * `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
 * must define: a forged entry can name no other unit's function, public flag or not.
 */
/** @param {string} home @param {XalStrset} mods @param {XalStrset} sn @returns {unknown} */
function xalXuLinksErr(ls, home, mods, sn) {
  if ((!pairp(ls))) {
    return null;
  } else if (al_eq(nth(4n, head(ls)), true)) {
    if (sn.has(nth(0n, head(ls)))) {
      return xalXuLinksErr(tail(ls), home, mods, sn);
    } else {
      return ("link entry " + (nth(0n, head(ls)) + " is not a public function of that unit"));
    }
  } else if (((al_len(home) > 0n) && mods.has(home) && al_equal(xalTgenModOf(nth(0n, head(ls))), home))) {
    return xalXuLinksErr(tail(ls), home, mods, sn);
  } else {
    return ("link entry " + (nth(0n, head(ls)) + " is not a function of a module that unit defines"));
  }
}

/**
 * Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
 * unit defines, and its link list obeys `xal-xu-links-err`.
 */
/** @param {XalStrset} mods @param {XalStrset} sn @returns {unknown} */
function xalXuTgenErr(f, mods, sn) {
  const home = xalTgenModOf(nth(1n, f));
  if (((al_len(home) > 0n) && (!mods.has(home)))) {
    return "its module is not defined by that unit";
  } else {
    return xalXuLinksErr(nth(4n, f), home, mods, sn);
  }
}

/** Lowercase names of a unit's `S` signatures. */
/** @param {XalVeclist} sigs @param {XalStrset} acc @returns {XalStrset} */
function xalXuSigNames(sigs, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    return xalXuSigNames(tail(sigs), mapPut(acc, stringDowncase(al_at(head(sigs), 0n)), true));
  }
}

/** Ownership error of one parsed Wave-T18E record of unit `idx`, or nil. */
/** @param {string} h @param {XalStrlist} all @param {bigint} idx @param {ReadonlyMap<string, unknown>} tm @param {XalStrset} mods @param {XalStrset} sn @returns {unknown} */
function xalXuOwnErr(h, f, all, idx, tm, mods, sn) {
  const tr = (tm.get(nth(1n, f)) ?? null);
  if (al_equal(h, "__xa_pimpl_meta")) {
    if ((!(al_equal(nth(5n, f), "") || mods.has(nth(5n, f))))) {
      return "its owner module is not defined by that unit";
    } else if (al_truthy(xalXuLinksErr(nth(7n, f), nth(5n, f), mods, sn))) {
      return xalXuLinksErr(nth(7n, f), nth(5n, f), mods, sn);
    } else if ((tr === null)) {
      return "no unit publishes the trait";
    } else if ((!(al_truthy(xalXuTmplNamesOkP(nth(6n, f), xalXuBimplPfx(nth(1n, f), nth(2n, f)), al_at(tr, 1n)))))) {
      return "a template is not a method of the trait at that impl";
    } else if ((!(al_truthy(xalXuSomeNamedP(nth(6n, f), xalXuImplNames(all, nth(1n, f), new Map())))))) {
      return "it matches no impl record of that unit";
    } else {
      return null;
    }
  } else if (al_equal(h, "__xa_pimpl_none")) {
    if (al_truthy(xalXuPfxNamedP(mapKeys(xalXuImplNames(all, nth(1n, f), new Map())), xalXuBimplPfx(nth(1n, f), nth(2n, f))))) {
      return null;
    } else {
      return "it matches no impl record of that unit";
    }
  } else if (((tr === null) || (!(al_at(tr, 0n) === idx)))) {
    return "that unit does not publish the trait";
  } else if ((!(al_truthy(xalT15MemberP(nth(2n, f), al_at(tr, 1n)))))) {
    return "the trait declares no such method";
  } else if ((al_equal(h, "__xa_tdef_meta") &&
    (!(al_eq(al_at(tr, 2n), sym("any")))) &&
    (!(al_truthy(xalT15MemberP(nth(2n, f), al_at(tr, 2n))))))) {
    return "the trait declares no default for that method";
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return xalXuLinksErr(nth(5n, f), nth(3n, f), mods, sn);
  } else {
    return null;
  }
}

/** Tests whether every template of a group is named `<prefix><method>` for a method of the trait. */
/** @param {string} pfx @param {XalStrlist} ms @returns {boolean} */
function xalXuTmplNamesOkP(ds, pfx, ms) {
  if ((!pairp(ds))) {
    return true;
  } else if (al_truthy((() => {
    const nm = stringDowncase(al_str(head(nth(1n, head(ds)))));
    return (
      al_truthy(stringEqAt(nm, 0n, pfx))
        ? xalXuZencMemberP(al_sub(nm, al_len(pfx), al_len(nm)), ms)
        : null
    );
  })())) {
    return xalXuTmplNamesOkP(tail(ds), pfx, ms);
  } else {
    return null;
  }
}

/** Tests whether a mangled method component is the z-encoding of a method base name of a list. */
/** @param {string} c @param {XalStrlist} ms @returns {boolean} */
function xalXuZencMemberP(c, ms) {
  if ((ms === null)) {
    return null;
  } else if (al_equal(xalXuZenc(head(ms)), c)) {
    return true;
  } else {
    return xalXuZencMemberP(c, tail(ms));
  }
}

/** Tests whether some name of a list starts with `pfx`. */
/** @param {XalStrlist} ns @param {string} pfx @returns {boolean} */
function xalXuPfxNamedP(ns, pfx) {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(stringEqAt(head(ns), 0n, pfx))) {
    return true;
  } else {
    return xalXuPfxNamedP(tail(ns), pfx);
  }
}

/**
 * Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
 * a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {ReadonlyMap<string, unknown>} acc @returns {ReadonlyMap<string, unknown>} */
function xalXuTraitMap(i, n, imap, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalXuTraitMap(al_wrap((i + 1n)), n, imap, xalXuUnitTraits(al_at((imap.get(i) ?? null), 1n), i, acc));
  }
}

/** Adds one unit's trait records to a trait map. */
/** @param {XalStrlist} ms @param {bigint} idx @param {ReadonlyMap<string, unknown>} acc @returns {ReadonlyMap<string, unknown>} */
function xalXuUnitTraits(ms, idx, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const h = xalT15MetaHead(head(ms));
    const f = (
      (al_equal(h, "__xa_trait_meta") || al_equal(h, "__xa_trait_meta2"))
        ? xalXuParse(head(ms))
        : null
    );
    return xalXuUnitTraits(tail(ms), idx, (
      (pairp(f) && (xalListLen(f) >= 5n) && stringp(nth(1n, f)))
        ? mapPut(acc, nth(1n, f), [
          idx,
          xalXuMethBases(nth(4n, f), null),
          (al_equal(h, "__xa_trait_meta2") ? xalXuStrBases(nth(7n, f), null) : sym("any"))
        ])
        : acc
    ));
  }
}

/** Lowercase base names of the method tuples of a trait record. */
/** @param {XalStrlist} acc @returns {XalStrlist} */
function xalXuMethBases(ms, acc) {
  if ((!pairp(ms))) {
    return acc;
  } else if ((pairp(head(ms)) && stringp(head(head(ms))))) {
    return xalXuMethBases(tail(ms), cons(stringDowncase(xalXuBase(head(head(ms)))), acc));
  } else {
    return xalXuMethBases(tail(ms), acc);
  }
}

/** Lowercase base names of a list of strings. */
/** @param {XalStrlist} acc @returns {XalStrlist} */
function xalXuStrBases(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else if (stringp(head(xs))) {
    return xalXuStrBases(tail(xs), cons(stringDowncase(xalXuBase(head(xs))), acc));
  } else {
    return xalXuStrBases(tail(xs), acc);
  }
}

/** Names of the modules a unit defines (its `__xa_mod_meta` records). */
/** @param {XalStrlist} ms @param {XalStrset} acc @returns {XalStrset} */
function xalXuUnitMods(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const f = (al_equal(xalT15MetaHead(head(ms)), "__xa_mod_meta") ? xalXuParse(head(ms)) : null);
    return xalXuUnitMods(tail(ms), ((pairp(f) && stringp(nth(1n, f))) ? mapPut(acc, stringDowncase(nth(1n, f)), true) : acc));
  }
}

/** Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXuAllTargets(i, n, imap, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalXuAllTargets(al_wrap((i + 1n)), n, imap, xalXuUnitTargets(al_at((imap.get(i) ?? null), 1n), i, acc));
  }
}

/** Adds one unit's impl targets. */
/** @param {XalStrlist} ms @param {bigint} idx @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXuUnitTargets(ms, idx, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const tg = xalT15ImplTarget(head(ms), idx);
    return xalXuUnitTargets(tail(ms), idx, ((tg === null) ? acc : cons(tg, acc)));
  }
}

/**
 * Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
 * that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
 * transport targets included) of another unit. Returns an error string or nil.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {XalStrlist} paths @param {readonly unknown[]} prev @param {ReadonlyMap<string, unknown>} tm */
function xalXuCheck(i, n, imap, paths, prev, tm) {
  if ((i >= n)) {
    return null;
  } else {
    const ms = al_at((imap.get(i) ?? null), 1n);
    const r = xalXuUnit(ms, ms, i, prev, paths, tm, xalXuUnitMods(ms, new Map()), xalXuSigNames(((al_len((imap.get(i) ?? null)) > 2n) ? al_at((imap.get(i) ?? null), 2n) : null), new Map()));
    if (al_truthy(head(r))) {
      return head(r);
    } else {
      return xalXuCheck(al_wrap((i + 1n)), n, imap, paths, tail(r), tm);
    }
  }
}

/** Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`). */
/** @param {bigint} n @param {XalIdxvecmap} imap @param {XalStrlist} paths */
function xalXuCoherence(n, imap, paths) {
  const e = xalT15OverlapCheck(0n, n, imap, paths, null);
  if (al_truthy(e)) {
    return e;
  } else {
    return xalXuCheck(0n, n, imap, paths, xalXuAllTargets(0n, n, imap, null), xalXuTraitMap(0n, n, imap, new Map()));
  }
}

/**
 * Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
 * components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
 * duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
 * a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
 * transported instances (equal identities fold, a differing member identity fails the link).
 */
/** @returns {(string | null)} */
function xalRunSelfTestXu() {
  const def1 = "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))";
  const stub = "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)";
  const lk = ("((\"m/count\" 2 0 0 nil " + stub + "))");
  const pm = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " (\"null\"))");
  const tdef = "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))";
  const td = ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " + tdef + " () (\">\"))");
  const ok = [
    pm,
    td,
    "(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
    "(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")"
  ];
  const bad = [
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + ")"),
    ("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + " " + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) " + lk + " ())"),
    ("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" " + tdef + " () ())"),
    ("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" " + tdef + " () ())"),
    ("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" " + tdef + " () ())"),
    "(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())",
    ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " + tdef + " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (" + def1 + ") " + lk + " ())"),
    ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (" + def1 + ") " + lk + " ())"),
    "(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
    "(__xa_tdef_none \"m/ord\" \"gt\")"
  ];
  const fs = xalTgenForms([pm, td], null);
  const im = "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
  const tr = "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))";
  const md = "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)";
  const sq = "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))";
  const tdl = "(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())";
  const rogue = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) " + lk + " ())");
  const u0 = [tr, md, im, pm, td];
  const pubq = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())");
  const tg = "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())";
  const imv = "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
  const paths = ["a.xao", "b.xao"];
  const inst = "xfn:__xat_impl_mz2ford_list_p_cmp";
  const gid = mapPut(new Map(), "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 41n);
  const o1 = xalStDupObj("o11111111_", [inst], gid);
  const o2 = xalStDupObj("o22222222_", [inst], gid);
  const o3 = xalStDupObj("o33333333_", [inst], mapPut(new Map(), "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 42n));
  if ((!(al_equal(xalXuZenc("m/ord"), "mz2ford") && al_equal(xalXuZenc("zed"), "zzed")))) {
    return "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract";
  } else if ((!(al_truthy(xalXifValidMetaP(nth(0n, ok))) &&
    al_truthy(xalXifValidMetaP(nth(1n, ok))) &&
    al_truthy(xalXifValidMetaP(nth(2n, ok))) &&
    al_truthy(xalXifValidMetaP(nth(3n, ok)))))) {
    return "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record";
  } else if (al_truthy(xalStAnyValidMetaP(bad))) {
    return ("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record " + xalXuFirstValid(bad));
  } else if ((!((xalListLen(fs) === 2n) &&
    (xalTgenLinkMap(fs, new Map())).has("m/count") &&
    (xalTgenTokens(fs, new Map(), new Map())).has(">") &&
    (xalTgenTokens(fs, new Map(), new Map())).has("null")))) {
    return "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references";
  } else if ((!(al_equal(xalXifMetaDupKey(pm), cons("pimpl", "m/ord at list"))))) {
    return "Self-test failed: Wave-T18E duplicate key";
  } else if ((!(xalXuCoherence(1n, mapPut(new Map(), 0n, [null, u0]), paths) === null))) {
    return ("Self-test failed: records owned by their unit were rejected: " + al_str(xalXuCoherence(1n, mapPut(new Map(), 0n, [null, u0]), paths)));
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [tr, md, pm]]), paths),
    "matches no impl record"
  ))))) {
    return "Self-test failed: a transport without an impl record of its unit was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(2n, mapPut(mapPut(new Map(), 0n, [null, [tr, md, imv, pm]]), 1n, [null, [im]]), paths),
    "overlapping impls of trait m/ord"
  ))))) {
    return "Self-test failed: a transport overlapping another unit's impl was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(2n, mapPut(mapPut(new Map(), 0n, [null, [tr, md]]), 1n, [null, [im, pm]]), paths),
    "owner module is not defined by that unit"
  ))))) {
    return "Self-test failed: a transport naming another unit's module as its owner was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(2n, mapPut(mapPut(new Map(), 0n, [null, [tr, md]]), 1n, [null, [td]]), paths),
    "does not publish the trait"
  ))))) {
    return "Self-test failed: a default-method record published by a unit that does not own the trait was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(2n, mapPut(mapPut(new Map(), 0n, [null, [tr, md]]), 1n, [null, [nth(3n, ok)]]), paths),
    "does not publish the trait"
  ))))) {
    return "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(2n, mapPut(mapPut(new Map(), 0n, [null, [tr, md, im]]), 1n, [null, [nth(2n, ok)]]), paths),
    "matches no impl record"
  ))))) {
    return "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [sq, md, tdl]]), paths),
    "declares no default"
  ))))) {
    return "Self-test failed: a default-method record for a method without a default was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [tr, md, im, rogue]]), paths),
    "not a method of the trait"
  ))))) {
    return "Self-test failed: a transport smuggling a template that is no method of the trait was accepted";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [tr, md, im, pubq]]), paths),
    "q/count is not a public function"
  ))))) {
    return "Self-test failed: a transport link entry claiming another unit's function public was accepted";
  } else if ((!(xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [tr, md, im, pubq], [["q/count", 2n, ""]]]), paths) === null))) {
    return "Self-test failed: a transport link entry naming a public function of its unit was rejected";
  } else if ((!(al_truthy(xalStHasP(
    xalXuCoherence(1n, mapPut(new Map(), 0n, [null, [md, tg]]), paths),
    "its module is not defined by that unit"
  ))))) {
    return "Self-test failed: a template record of a module its unit does not define was accepted";
  } else if ((!(xalCheckDupSyms([cons(0n, o1), cons(1n, o2)]) === null))) {
    return "Self-test failed: equal transported impl instances in two units were not folded";
  } else if ((!(al_truthy(xalStHasP(xalCheckDupSyms([cons(0n, o1), cons(1n, o3)]), "differs between"))))) {
    return "Self-test failed: transported impl instances with different identities were folded";
  } else {
    return null;
  }
}

/** First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics). */
/** @param {XalStrlist} ms @returns {string} */
function xalXuFirstValid(ms) {
  if ((ms === null)) {
    return "";
  } else if (al_truthy(xalXifValidMetaP(head(ms)))) {
    return head(ms);
  } else {
    return xalXuFirstValid(tail(ms));
  }
}

