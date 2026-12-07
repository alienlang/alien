// [Alien pure view (js) | 28 fns, 0 structs | 1 effectful]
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header). */
/** @param {string} raw @returns {boolean} */
function xalT18cXao8P(raw) {
  return ((al_len(raw) >= 100n) ? stringEqAt(raw, 0n, "XAO8") : null);
}

/** XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections. */
/** @returns {readonly string[]} */
function xalT18cXao8SecNames() {
  return [
    "obj_id",
    "init_sym",
    "text",
    "gdata",
    "mdata",
    "cdata",
    "text_defs",
    "gdata_defs",
    "mdata_defs",
    "cdata_defs",
    "text_rel32",
    "cdata_rel64",
    "rel_syms",
    "exports",
    "xclo_defs",
    "uexp",
    "uchk",
    "cexp",
    "cchk",
    "btbl",
    "bexp",
    "bchk"
  ];
}

/** Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector. */
/** @param {readonly unknown[]} obj @returns {string} */
function xalT18cObjBexp(obj) {
  if ((al_len(obj) > 25n)) {
    return al_at(obj, 25n);
  } else {
    return "";
  }
}

/** Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector. */
/** @param {readonly unknown[]} obj @returns {string} */
function xalT18cObjBchk(obj) {
  if ((al_len(obj) > 26n)) {
    return al_at(obj, 26n);
  } else {
    return "";
  }
}

/** True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits. */
/** @param {string} bin @param {bigint} pos @param {bigint} end @returns {boolean} */
function xalT18cBorBinOkP(bin, pos, end) {
  if ((pos >= end)) {
    return al_bool((pos === end));
  } else if ((al_wrap((pos + 4n)) > end)) {
    return null;
  } else {
    const slen = bytesU32At(bin, pos);
    if (((slen > 268435456n) || (slen > al_wrap((end - al_wrap((pos + 4n))))))) {
      return null;
    } else {
      const vpos = al_wrap((al_wrap((pos + 4n)) + slen));
      const npos = al_wrap((vpos + 8n));
      return (
        (npos <= end)
          ? ((bytesU32At(bin, al_wrap((vpos + 4n))) < 268435456n) ? xalT18cBorBinOkP(bin, npos, end) : null)
          : null
      );
    }
  }
}

/** Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder. */
/** @param {string} raw @param {readonly unknown[]} pv @returns {boolean} */
function xalT18cBorSecsOk(raw, pv) {
  return (
    al_truthy(xalT18cBorBinOkP(raw, al_at(pv, 20n), al_at(pv, 21n)))
      ? xalT18cBorBinOkP(raw, al_at(pv, 21n), al_at(pv, 22n))
      : null
  );
}

/** Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary. */
/** @param {readonly unknown[]} sum_2 @returns {string} */
function xalT18cSumBor(sum_2) {
  if ((al_len(sum_2) > 11n)) {
    return al_at(sum_2, 11n);
  } else {
    return "";
  }
}

/**
 * Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
 * space, so the key never collides with a capability entry).
 */
/** @param {string} nm @returns {string} */
function xalT18cBorKey(nm) {
  return (" ?b " + nm);
}

/** Folds one unit's packed borrow masks into the capability map under the reserved borrow keys. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntmap} cmap @returns {XalIntmap} */
function xalT18cMergeBorLoop(bin, pos, n, cmap) {
  if ((pos >= n)) {
    return cmap;
  } else {
    const [nm, p1] = xalReadStrAt(bin, pos);
    return xalT18cMergeBorLoop(bin, al_wrap((p1 + 8n)), n, mapPut(cmap, xalT18cBorKey(nm), xalReadU64At(bin, p1)));
  }
}

/** Folds a unit's packed borrow masks into the extern channel's capability map. */
/** @param {string} bin @param {XalIntmap} cmap @returns {XalIntmap} */
function xalT18cMergeBor(bin, cmap) {
  if ((al_len(bin) === 0n)) {
    return cmap;
  } else {
    return xalT18cMergeBorLoop(bin, 0n, al_len(bin), cmap);
  }
}

/** Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion). */
/** @param {XalIntmap} cmap @param {string} nm @returns {XalIntmap} */
function xalT18cDelBor(cmap, nm) {
  const k = xalT18cBorKey(nm);
  if (cmap.has(k)) {
    return mapDel(cmap, k);
  } else {
    return cmap;
  }
}

/** Borrow mask the extern channel publishes for `sym`, or 0. */
/** @param {XalIntmap} cmap @param {string} sym_2 @returns {bigint} */
function xalT18cBorOf(cmap, sym_2) {
  const b = al_map_get_or(cmap, xalT18cBorKey(sym_2), 0n);
  if ((b > 0n)) {
    return b;
  } else {
    return 0n;
  }
}

/** True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker. */
/** @param {string} tok @returns {boolean} */
function xalT18cBorTokP(tok) {
  return (
    al_equal(tok, "&vec") ||
    (
      al_equal(tok, "&map") ||
      (
        al_equal(tok, "&record") ||
        (
          al_equal(tok, "&strbuf") ||
          (
            al_equal(tok, "&i64-vec") ||
            (
              al_equal(tok, "&f64-vec") ||
              (al_equal(tok, "&f32-vec") || (al_equal(tok, "&i32-vec") || al_equal(tok, "&u8-vec")))
            )
          )
        )
      )
    )
  );
}

/**
 * Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
 * state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
 * `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
 */
/** @param {readonly unknown[]} mst @param {bigint} rdepth @param {bigint} pc @param {boolean} isSym @param {string} tok @returns {bigint} */
function xalT18cScanBorBit(mst, rdepth, pc, isSym, tok) {
  const bm0 = al_at(mst, 14n);
  const k = al_wrap((pc - 1n));
  const ptok = al_at(mst, 8n);
  const hit = (
    al_truthy(isSym)
      ? (
        (k >= 0n)
          ? (
            (k < 60n)
              ? (
                al_truthy(xalT18cBorTokP(tok))
                  ? (
                    (al_bool((rdepth === 3n)) && al_bool((ptok === 1n))) ||
                    (al_bool((rdepth === 4n)) && al_bool((ptok === 2n)))
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if ((al_truthy(hit) && ((bm0 & al_wrap((1n << (k & 63n)))) === 0n))) {
    return (bm0 | al_wrap((1n << (k & 63n))));
  } else {
    return bm0;
  }
}

/**
 * Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
 * unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
 */
/** @param {string} curMod @param {XalStrset} mexp @param {readonly unknown[]} mdefs @param {XalIntmap} bmap @returns {XalIntmap} */
function xalT18cModBor(curMod, mexp, mdefs, bmap) {
  if ((mdefs === null)) {
    return bmap;
  } else {
    const ent = head(mdefs);
    const raw = al_at(ent, 1n);
    const bm = ((al_len(ent) > 5n) ? al_at(ent, 5n) : 0n);
    const isExp = (al_bool(mexp.has(raw)) || (al_bool(mexp.has("*")) || al_bool(mexp.has(":all"))));
    return xalT18cModBor(curMod, mexp, tail(mdefs), (
      ((al_at(ent, 0n) === 1n) && al_truthy(isExp) && (bm > 0n))
        ? mapPut(bmap, (curMod + "/" + raw), bm)
        : bmap
    ));
  }
}

/** Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`. */
/** @param {string} fn @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {boolean} */
function xalT18cComdatBorAgreeP(fn, a, b) {
  return al_equal((xalUnpackU64Map(xalT18cObjBexp(a)).get(fn) ?? null), (xalUnpackU64Map(xalT18cObjBexp(b)).get(fn) ?? null));
}

/** Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`). */
/** @param {readonly XalIdxobjpair[]} iobjs @param {XalIntmap} mp @returns {XalIntmap} */
function xalT18cAllBexp(iobjs, mp) {
  if ((iobjs === null)) {
    return mp;
  } else {
    const be = xalT18cObjBexp(tail(head(iobjs)));
    return xalT18cAllBexp(tail(iobjs), ((al_len(be) === 0n) ? mp : xalUnpackU64MapLoop(be, 0n, al_len(be), mp)));
  }
}

/**
 * Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
 * the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
 * caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
 * cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
 */
/** @param {readonly string[]} ks @param {XalIntmap} bchk @param {XalIntmap} allBexp @param {XalIntmap} refs @returns {unknown} */
function xalT18cChkBchk(ks, bchk, allBexp, refs) {
  if ((ks === null)) {
    return null;
  } else {
    const fn = head(ks);
    const want = (bchk.get(fn) ?? null);
    const have = al_map_get_or(allBexp, fn, 0n);
    if (((want > 0n) && refs.has(fn) && (!((want & have) === want)))) {
      return ("Link error: cross-unit &borrow contract mismatch for " + fn);
    } else {
      return xalT18cChkBchk(tail(ks), bchk, allBexp, refs);
    }
  }
}

/**
 * Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
 * unchecked-entry suffix), read from its packed rel-syms table.
 */
/** @param {string} rbin @param {bigint} pos @param {bigint} n @param {XalIntmap} acc @returns {XalIntmap} */
function xalT18cRelFns(rbin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [sym_2, npos] = xalReadStrAt(rbin, pos);
    const pr = xalParseRelSym(sym_2);
    return xalT18cRelFns(rbin, npos, n, (
      (al_truthy(pr) && al_eq(al_at(pr, 0n), sym("fn")))
        ? (() => {
          const a1 = mapPut(acc, al_at(pr, 1n), 1n);
          if (al_truthy(al_at(pr, 2n))) {
            return mapPut(a1, al_at(pr, 2n), 1n);
          } else {
            return a1;
          }
        })()
        : acc
    ));
  }
}

/** Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks. */
/** @param {readonly XalIdxobjpair[]} iobjs @param {XalIntmap} allBexp @returns {unknown} */
function xalT18cVerifyBorLoop(iobjs, allBexp) {
  if ((iobjs === null)) {
    return null;
  } else {
    const obj = tail(head(iobjs));
    const bchk = xalUnpackU64Map(xalT18cObjBchk(obj));
    const err = (
      (al_len(bchk) === 0n)
        ? null
        : xalT18cChkBchk(mapKeys(bchk), bchk, allBexp, xalT18cRelFns(al_at(obj, 13n), 0n, al_len(al_at(obj, 13n)), new Map()))
    );
    if (al_truthy(err)) {
      return err;
    } else {
      return xalT18cVerifyBorLoop(tail(iobjs), allBexp);
    }
  }
}

/**
 * Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
 * unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
 */
/** @param {readonly XalIdxobjpair[]} iobjs @returns {unknown} */
function xalVerifyBorrowLinks(iobjs) {
  return xalT18cVerifyBorLoop(iobjs, xalT18cAllBexp(iobjs, new Map()));
}

/**
 * XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
 * metadata `meta` lines before END.
 */
/** @param {string} id @param {string} fn @param {string} callee @param {string} meta @returns {string} */
function xalT18cStObj(id, fn, callee, meta) {
  return bytesConcat(
    [
      "XAO1 ",
      id,
      "\nINIT NONE\n",
      ((al_len(callee) === 0n) ? "TEXT_LEN 1\nTEXT_HEX c3\n" : "TEXT_LEN 5\nTEXT_HEX e800000000\n"),
      "TEXT_DEF xfn:",
      fn,
      " 0\n",
      ((al_len(callee) === 0n) ? "" : ("TEXT_REL32 1 xfn:" + callee + "\n")),
      "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
      meta,
      "END\n"
    ]
  );
}

/** Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string. */
/** @param {string} text @returns {unknown} */
function xalT18cStWire(text) {
  const [o, e] = xalParseXao1(text);
  if (al_truthy(e)) {
    return ("Self-test failed: t18c XAO1 parse: " + e);
  } else {
    const w = xalEncodeXao2(o);
    const [o2, e2] = xalDecodeXao2(w);
    if (al_truthy(e2)) {
      return ("Self-test failed: t18c XAO decode: " + e2);
    } else {
      return [o2, w];
    }
  }
}

/**
 * Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
 * XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
 */
/** @returns {unknown} */
function xalStT18cObjChecks() {
  const rc = xalT18cStWire(xalT18cStObj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n"));
  const rn = xalT18cStWire(xalT18cStObj("o_b2_", "rd", "", ""));
  const rk = xalT18cStWire(xalT18cStObj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n"));
  const rd1 = xalT18cStWire(xalT18cStObj("o_d1_", "__xat_f", "", "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n"));
  const rd2 = xalT18cStWire(xalT18cStObj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n"));
  if (stringp(rc)) {
    return rc;
  } else if (stringp(rn)) {
    return rn;
  } else if (stringp(rk)) {
    return rk;
  } else if (stringp(rd1)) {
    return rd1;
  } else if (stringp(rd2)) {
    return rd2;
  } else if ((!(al_truthy(stringEqAt(al_at(rc, 1n), 0n, "XAO8"))))) {
    return "Self-test failed: t18c borrowing object not encoded as XAO8";
  } else if ((!(al_truthy(stringEqAt(al_at(rn, 1n), 0n, "XAO7"))))) {
    return "Self-test failed: t18c borrow-free object not encoded as XAO7";
  } else if ((!(al_equal(xalT18cObjBexp(al_at(rn, 0n)), "") && al_equal(xalT18cObjBchk(al_at(rn, 0n)), "")))) {
    return "Self-test failed: t18c XAO7 object did not decode with empty borrow slots";
  } else if ((!(al_equal(((xalUnpackU64Map(xalT18cObjBexp(al_at(rc, 0n)))).get("rd") ?? null), 1n)))) {
    return "Self-test failed: t18c XAO8 bexp slot lost";
  } else if ((stringFind(xalSerializeXao1(al_at(rk, 0n)), "UNIQ_BORROW_CHECKED rd 1\n", 0n) < 0n)) {
    return "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization";
  } else if (al_truthy(xalVerifyBorrowLinks(xalIdxList([al_at(rc, 0n), al_at(rk, 0n)], 0n, null)))) {
    return "Self-test failed: t18c valid borrow link rejected";
  } else if ((!(al_equal(xalVerifyBorrowLinks(xalIdxList([al_at(rn, 0n), al_at(rk, 0n)], 0n, null)), "Link error: cross-unit &borrow contract mismatch for rd")))) {
    return "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)";
  } else if ((xalCheckDupSyms(xalIdxList([al_at(rd1, 0n), al_at(rd2, 0n)], 0n, null)) === null)) {
    return "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded";
  } else if (al_truthy(xalCheckDupSyms(xalIdxList([al_at(rd1, 0n), al_at(rd1, 0n)], 0n, null)))) {
    return "Self-test failed: t18c identical COMDAT borrow masks rejected";
  } else {
    return null;
  }
}

/** Source with a 61-parameter function whose only borrow is parameter 60 (never published). */
/** @param {bigint} i @param {string} acc @returns {string} */
function xalT18cStP60Src(i, acc) {
  if ((i >= 60n)) {
    return ("(def wide (" + acc + " (z &strbuf)) -> i64 0)\n");
  } else {
    return xalT18cStP60Src(al_wrap((i + 1n)), (acc + " (p" + al_str(i) + " i64)"));
  }
}

/**
 * Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
 * module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
 * `(arity umask cmask . bmask)`.
 */
/** @returns {unknown} */
function xalStT18cSigChecks() {
  const h = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
  const src = "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n";
  const sum_2 = xalScanSummary(src, al_len(src), 1n, h);
  const bm = xalUnpackU64Map(xalT18cSumBor(sum_2));
  const um = xalUnpackU64Map(al_at(sum_2, 8n));
  const msrc = "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n";
  const mbm = xalUnpackU64Map(xalT18cSumBor(xalScanSummary(msrc, al_len(msrc), 1n, h)));
  const wsrc = xalT18cStP60Src(0n, "");
  const wbm = xalUnpackU64Map(xalT18cSumBor(xalScanSummary(wsrc, al_len(wsrc), 1n, h)));
  const blob = xalEncSigEntries(["u.aln"], mapPut(new Map(), "u.aln", sum_2), [bytesU32(1n), "XSG8"]);
  const warm = ((xalDecSigEntries(blob, 8n, al_len(blob), 1n, new Map())).get("u.aln") ?? null);
  const cm = xalT18cMergeBor(xalT18cSumBor(sum_2), new Map());
  const ev = xalExtSigVal("rd", 4n, um, cm);
  if ((!(al_equal((bm.get("rd") ?? null), 6n)))) {
    return ("Self-test failed: t18c scanner borrow mask for rd: " + al_str((bm.get("rd") ?? null)));
  } else if (bm.has("plain")) {
    return "Self-test failed: t18c scanner took &rest for a borrow";
  } else if ((!(al_equal((um.get("rd") ?? null), 8n)))) {
    return "Self-test failed: t18c scanner unique mask changed by borrows";
  } else if ((!(al_equal((mbm.get("mb/rd") ?? null), 1n) && (!mbm.has("mb/hid"))))) {
    return "Self-test failed: t18c module borrow masks";
  } else if (wbm.has("wide")) {
    return "Self-test failed: t18c borrow at parameter index 60 was published";
  } else if ((!(al_equal(xalT18cSumBor(warm), xalT18cSumBor(sum_2))))) {
    return "Self-test failed: t18c warm sig cache lost bor-bin";
  } else if ((!(al_equal(ev, cons(4n, cons(8n, cons(0n, 6n))))))) {
    return ("Self-test failed: t18c extern value " + al_str(ev));
  } else if ((!(al_equal(xalFormatExterns([cons("rd", ev)]), "((\"rd\" 4 8 0 . 6))\n")))) {
    return ("Self-test failed: t18c extern format " + xalFormatExterns([cons("rd", ev)]));
  } else {
    return null;
  }
}

/** Every Wave-T18 borrow-mask linker self-test. */
/** @returns {unknown} */
function xalStT18cBorrowChecks() {
  return al_or(xalStT18cObjChecks(), () => xalStT18cSigChecks());
}

/**
 * Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
 * `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
 * the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
 */
/** @param {string} comp @caps (!io !fs !exec !actors !try) */
function xalStT18cXif(comp) {
  return al_or(
    xalStXifBuild(
      comp,
      "cross-unit &borrow lend",
      [
        "(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
        "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))"
      ],
      "49",
      null
    ),
    () => al_or(
      xalStXifBuild(
        comp,
        "cross-unit &borrow sibling update",
        [
          "(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
          "(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))"
        ],
        "cannot consume borrowed unique variable v in sibling argument",
        true
      ),
      () => al_or(
        xalStXifBuild(
          comp,
          "cross-unit &borrow constrained generic",
          [
            "(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
            "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))"
          ],
          "47",
          null
        ),
        () => xalStXifBuild(
          comp,
          "cross-unit &borrow escape",
          ["(def keep ((v (&vec i64))) -> (vec i64) v)", "(def main () -> i64 (len (keep (vec 1))))"],
          "Borrow error: borrowed parameter v of keep cannot be returned",
          true
        )
      )
    )
  );
}

