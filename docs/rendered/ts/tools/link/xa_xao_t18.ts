// [Alien pure view (ts) | 71 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header). */
export function xalT18cXao8P(raw: string): boolean {
  return ((al_len(raw) >= 100n) ? stringEqAt(raw, 0n, "XAO8") : null);
}

/** XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections. */
export function xalT18cXao8SecNames(): readonly string[] {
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
export function xalT18cObjBexp(obj: readonly unknown[]): string {
  if ((al_len(obj) > 25n)) {
    return al_at(obj, 25n);
  } else {
    return "";
  }
}

/** Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector. */
export function xalT18cObjBchk(obj: readonly unknown[]): string {
  if ((al_len(obj) > 26n)) {
    return al_at(obj, 26n);
  } else {
    return "";
  }
}

/** True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits. */
export function xalT18cBorBinOkP(bin: string, pos: bigint, end: bigint): boolean {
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
export function xalT18cBorSecsOk(raw: string, pv: readonly unknown[]): boolean {
  return (
    al_truthy(xalT18cBorBinOkP(raw, al_at(pv, 20n), al_at(pv, 21n)))
      ? xalT18cBorBinOkP(raw, al_at(pv, 21n), al_at(pv, 22n))
      : null
  );
}

/** Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary. */
export function xalT18cSumBor(sum_2: readonly unknown[]): string {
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
export function xalT18cBorKey(nm: string): string {
  return (" ?b " + nm);
}

/** Folds one unit's packed borrow masks into the capability map under the reserved borrow keys. */
export function xalT18cMergeBorLoop(bin: string, pos: bigint, n: bigint, cmap: XalIntmap): XalIntmap {
  if ((pos >= n)) {
    return cmap;
  } else {
    const [nm, p1] = xalReadStrAt(bin, pos);
    return xalT18cMergeBorLoop(bin, al_wrap((p1 + 8n)), n, mapPut(cmap, xalT18cBorKey(nm), xalReadU64At(bin, p1)));
  }
}

/** Folds a unit's packed borrow masks into the extern channel's capability map. */
export function xalT18cMergeBor(bin: string, cmap: XalIntmap): XalIntmap {
  if ((al_len(bin) === 0n)) {
    return cmap;
  } else {
    return xalT18cMergeBorLoop(bin, 0n, al_len(bin), cmap);
  }
}

/** Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion). */
export function xalT18cDelBor(cmap: XalIntmap, nm: string): XalIntmap {
  const k = xalT18cBorKey(nm);
  if (cmap.has(k)) {
    return mapDel(cmap, k);
  } else {
    return cmap;
  }
}

/** Borrow mask the extern channel publishes for `sym`, or 0. */
export function xalT18cBorOf(cmap: XalIntmap, sym_2: string): bigint {
  const b = al_map_get_or(cmap, xalT18cBorKey(sym_2), 0n);
  if ((b > 0n)) {
    return b;
  } else {
    return 0n;
  }
}

/** True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker. */
export function xalT18cBorTokP(tok: string): boolean {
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
export function xalT18cScanBorBit(mst: readonly unknown[], rdepth: bigint, pc: bigint, isSym: boolean, tok: string): bigint {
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
export function xalT18cModBor(curMod: string, mexp: XalStrset, mdefs: readonly unknown[], bmap: XalIntmap): XalIntmap {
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
export function xalT18cComdatBorAgreeP(fn: string, a: readonly unknown[], b: readonly unknown[]): boolean {
  return al_equal((xalUnpackU64Map(xalT18cObjBexp(a)).get(fn) ?? null), (xalUnpackU64Map(xalT18cObjBexp(b)).get(fn) ?? null));
}

/** Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`). */
export function xalT18cAllBexp(iobjs: readonly XalIdxobjpair[], mp: XalIntmap): XalIntmap {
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
export function xalT18cChkBchk(ks: readonly string[], bchk: XalIntmap, allBexp: XalIntmap, refs: XalIntmap): unknown {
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
export function xalT18cRelFns(rbin: string, pos: bigint, n: bigint, acc: XalIntmap): XalIntmap {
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
export function xalT18cVerifyBorLoop(iobjs: readonly XalIdxobjpair[], allBexp: XalIntmap): unknown {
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
export function xalVerifyBorrowLinks(iobjs: readonly XalIdxobjpair[]): unknown {
  return xalT18cVerifyBorLoop(iobjs, xalT18cAllBexp(iobjs, new Map()));
}

/**
 * XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
 * metadata `meta` lines before END.
 */
export function xalT18cStObj(id: string, fn: string, callee: string, meta: string): string {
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
export function xalT18cStWire(text: string): unknown {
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
export function xalStT18cObjChecks(): unknown {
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
export function xalT18cStP60Src(i: bigint, acc: string): string {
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
export function xalStT18cSigChecks(): unknown {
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
export function xalStT18cBorrowChecks(): unknown {
  return al_or(xalStT18cObjChecks(), () => xalStT18cSigChecks());
}

/**
 * Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
 * `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
 * the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
 */
/** @caps (!io !fs !exec !actors !try) */
export function xalStT18cXif(comp: string): unknown {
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

/** True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21. */
export function xalT18FeatMarkerP(m: string): boolean {
  return (
    al_equal(m, "(__xa_xif_feat \"t15\")") ||
    (al_equal(m, "(__xa_xif_feat \"t18\")") || al_equal(m, "(__xa_xif_feat \"t21\")"))
  );
}

/** Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln. */
export function xalT18CapBaseP(low: string): boolean {
  return (
    al_equal(low, "io") ||
    (
      al_equal(low, "fs-ro") ||
      (
        al_equal(low, "fs-rw") ||
        (
          al_equal(low, "fs") ||
          (
            al_equal(low, "net") ||
            (
              al_equal(low, "exec") ||
              (
                al_equal(low, "actors") ||
                (
                  al_equal(low, "jit") ||
                  (al_equal(low, "try") || (al_equal(low, "dyn") || al_equal(low, "ffi")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln. */
export function xalT18FbipBaseP(low: string): boolean {
  return (
    al_equal(low, "strbuf") ||
    (
      al_equal(low, "vec") ||
      (
        al_equal(low, "map") ||
        (
          al_equal(low, "i64-vec") ||
          (
            al_equal(low, "f64-vec") ||
            (al_equal(low, "f32-vec") || (al_equal(low, "i32-vec") || al_equal(low, "u8-vec")))
          )
        )
      )
    )
  );
}

/** True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables). */
export function xalT18CapStrP(x: unknown): boolean {
  return (
    stringp(x)
      ? (
        (al_len(x) >= 2n)
          ? (
            (al_at(x, 0n) === 33n)
              ? (al_equal(x, stringDowncase(x)) ? xalT18CapBaseP(al_sub(x, 1n, al_len(x))) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base). */
export function xalT18EffVarStrP(x: unknown): boolean {
  return (
    stringp(x)
      ? (
        (al_len(x) >= 2n)
          ? (
            (al_at(x, 0n) === 33n)
              ? (
                al_equal(x, stringDowncase(x))
                  ? (
                    (stringFind(x, "/", 0n) < 0n)
                      ? (
                        (stringFind(x, " ", 0n) < 0n)
                          ? (() => {
                            const low = al_sub(x, 1n, al_len(x));
                            return (
                              al_bool((!(al_equal(low, "pure")))) &&
                              (
                                al_bool((!(al_equal(low, "unique")))) &&
                                (al_bool((!al_truthy(xalT18CapBaseP(low)))) && al_bool((!al_truthy(xalT18FbipBaseP(low)))))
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
      )
      : null
  );
}

/** True for a proper list of valid effect variable strings. */
export function xalT18EffVarsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT18EffVarStrP(head(xs)))) {
    return xalT18EffVarsP(tail(xs));
  } else {
    return null;
  }
}

/** True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`). */
export function xalT18VarianceP(x: unknown): boolean {
  return (stringp(x) && (al_equal(x, "co") || (al_equal(x, "contra") || al_equal(x, "inv"))));
}

/** True for a proper list of valid variance strings. */
export function xalT18VariancesP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT18VarianceP(head(xs)))) {
    return xalT18VariancesP(tail(xs));
  } else {
    return null;
  }
}

/** Byte-order strict less-than comparison helper on two strings starting at index `i`. */
export function xalT18StrLtAt(a: string, b: string, i: bigint, na: bigint, nb: bigint): boolean {
  if (((i >= na) && (i >= nb))) {
    return null;
  } else if ((i >= na)) {
    return true;
  } else if ((i >= nb)) {
    return null;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xalT18StrLtAt(a, b, al_wrap((i + 1n)), na, nb);
  }
}

/** Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists. */
export function xalT18StrLtP(a: string, b: string): boolean {
  return xalT18StrLtAt(a, b, 0n, al_len(a), al_len(b));
}

/** True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot. */
export function xalT18EffKwP(x: unknown): boolean {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(stringDowncase(al_str(x)), ":eff")));
}

/** Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths. */
export function xalT18TraitEffP(slot: unknown): boolean {
  return (
    pairp(slot)
      ? (
        al_truthy(xalXifProperListP(slot))
          ? (
            (xalListLen(slot) === 3n)
              ? (
                al_truthy(xalT18EffKwP(nth(0n, slot)))
                  ? (
                    pairp(nth(1n, slot))
                      ? (
                        al_truthy(xalT18EffVarsP(nth(1n, slot)))
                          ? (
                            al_truthy(xalT15DistinctP(nth(1n, slot), new Map()))
                              ? (
                                al_truthy(xalT18VariancesP(nth(2n, slot)))
                                  ? al_bool((xalListLen(nth(1n, slot)) === xalListLen(nth(2n, slot))))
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

/** True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter. */
export function xalT18MethodEffOkP(e: unknown, eparams: XalStrlist): boolean {
  return (
    stringp(e)
      ? (al_equal(e, "!pure") ? true : al_or(xalT18CapStrP(e), () => xalT15MemberP(e, eparams)))
      : null
  );
}

/** Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters. */
export function xalT18MethodEffsP(es: unknown, eparams: XalStrlist): boolean {
  if ((es === null)) {
    return true;
  } else if ((!pairp(es))) {
    return null;
  } else if (al_truthy(xalT18MethodEffOkP(head(es), eparams))) {
    return xalT18MethodEffsP(tail(es), eparams);
  } else {
    return null;
  }
}

/** Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords. */
export function xalT18IvarEntryP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((al_truthy(xalT15StrP(head(xs))) &&
    (!(al_at(head(xs), 0n) === 33n)) &&
    (!(al_at(head(xs), 0n) === 58n)))) {
    return xalT18IvarEntryP(tail(xs));
  } else {
    return null;
  }
}

/** Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`. */
export function xalT18EffNormListP(xs: unknown, eparams: XalStrlist, prev: string | null): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else {
    const s = head(xs);
    return (
      stringp(s)
        ? (
          al_truthy(al_or(xalT18CapStrP(s), () => xalT15MemberP(s, eparams)))
            ? (
              al_truthy(((prev === null) ? true : xalT18StrLtP(prev, s)))
                ? xalT18EffNormListP(tail(xs), eparams, s)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string. */
export function xalT18EffArgP(e: unknown, eparams: XalStrlist): boolean {
  if (stringp(e)) {
    return xalT15MemberP(e, eparams);
  } else if ((e === null)) {
    return true;
  } else if ((pairp(e) && al_truthy(xalXifProperListP(e)))) {
    return xalT18EffNormListP(e, eparams, null);
  } else {
    return null;
  }
}

/** Validates a proper list of effect arguments in `impl_meta2` index 6. */
export function xalT18EffArgsP(es: unknown, eparams: XalStrlist): boolean {
  if ((es === null)) {
    return true;
  } else if ((!pairp(es))) {
    return null;
  } else if (al_truthy(xalT18EffArgP(head(es), eparams))) {
    return xalT18EffArgsP(tail(es), eparams);
  } else {
    return null;
  }
}

/** Records any listed effect parameters appearing in a validated effect argument `e` into `det`. */
export function xalT18CollectDet(e: unknown, eparams: XalStrlist, det: XalStrset): XalStrset {
  if ((e === null)) {
    return det;
  } else if (stringp(e)) {
    if (al_truthy(xalT15MemberP(e, eparams))) {
      return mapPut(det, e, true);
    } else {
      return det;
    }
  } else if (pairp(e)) {
    const d1 = (
      (stringp(head(e)) && al_truthy(xalT15MemberP(head(e), eparams)))
        ? mapPut(det, head(e), true)
        : det
    );
    return xalT18CollectDet(tail(e), eparams, d1);
  } else {
    return det;
  }
}

/** Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params. */
export function xalT18ConsEffsP(es: unknown, eparams: XalStrlist, det: XalStrset): unknown {
  if ((es === null)) {
    return cons(true, det);
  } else if ((!pairp(es))) {
    return null;
  } else if (al_truthy(xalT18EffArgP(head(es), eparams))) {
    return xalT18ConsEffsP(tail(es), eparams, xalT18CollectDet(head(es), eparams, det));
  } else {
    return null;
  }
}

/** Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6. */
export function xalT18ConsArgsP(args: unknown, ivars: XalStrlist, eparams: XalStrlist, ntys: bigint, det: XalStrset): unknown {
  if ((args === null)) {
    if ((ntys > 0n)) {
      return cons(true, det);
    } else {
      return null;
    }
  } else if ((!pairp(args))) {
    return null;
  } else if ((stringp(head(args)) && (al_len(head(args)) > 0n) && (!(al_at(head(args), 0n) === 33n)))) {
    if ((al_equal(head(args), stringDowncase(head(args))) &&
      (al_truthy(xalT15MemberP(head(args), ivars)) || (al_at(head(args), 0n) === 40n)))) {
      return xalT18ConsArgsP(tail(args), ivars, eparams, al_wrap((ntys + 1n)), det);
    } else {
      return null;
    }
  } else if ((ntys > 0n)) {
    return xalT18ConsEffsP(args, eparams, det);
  } else {
    return null;
  }
}

/** Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil. */
export function xalT18ConsListP(cs: unknown, ivars: XalStrlist, eparams: XalStrlist, det: XalStrset): unknown {
  if ((cs === null)) {
    return cons(true, det);
  } else if ((!pairp(cs))) {
    return null;
  } else {
    const c = head(cs);
    if ((pairp(c) &&
      al_truthy(xalXifProperListP(c)) &&
      al_truthy(xalT15NameP(head(c))) &&
      pairp(tail(c)))) {
      const r = xalT18ConsArgsP(tail(c), ivars, eparams, 0n, det);
      if ((r === null)) {
        return null;
      } else {
        return xalT18ConsListP(tail(cs), ivars, eparams, tail(r));
      }
    } else {
      return null;
    }
  }
}

/** Checks the determination rule: every listed effect parameter appears in `det`. */
export function xalT18AllDetP(eparams: XalStrlist, det: XalStrset): boolean {
  if ((eparams === null)) {
    return true;
  } else if (det.has(head(eparams))) {
    return xalT18AllDetP(tail(eparams), det);
  } else {
    return null;
  }
}

/** Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`. */
export function xalT18ImplEffP(slot: unknown, ivars: XalStrlist): boolean {
  return (
    pairp(slot)
      ? (
        al_truthy(xalXifProperListP(slot))
          ? (
            (xalListLen(slot) === 4n)
              ? (
                al_truthy(xalT18EffKwP(nth(0n, slot)))
                  ? (
                    al_truthy(xalT18EffVarsP(nth(1n, slot)))
                      ? (
                        al_truthy(xalT15DistinctP(nth(1n, slot), new Map()))
                          ? (
                            (pairp(nth(1n, slot)) || pairp(nth(2n, slot)))
                              ? (
                                al_truthy(xalT18EffArgsP(nth(2n, slot), nth(1n, slot)))
                                  ? (() => {
                                    const r = xalT18ConsListP(nth(3n, slot), ivars, nth(1n, slot), new Map());
                                    return ((!(r === null)) ? xalT18AllDetP(nth(1n, slot), tail(r)) : null);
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
  );
}

/** True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`. */
export function xalT18MetaNeedsMarkerP(m: string): boolean {
  const h = xalT15MetaHead(m);
  if ((!(al_equal(h, "__xa_trait_meta2") || al_equal(h, "__xa_impl_meta2")))) {
    return null;
  } else {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
      return null;
    } else {
      const n = xalListLen(head(al_at(r, 1n)));
      return (
        (al_equal(h, "__xa_trait_meta2") && al_bool((n === 9n))) ||
        (al_equal(h, "__xa_impl_meta2") && al_bool((n === 7n)))
      );
    }
  }
}

/** Scans one interface's metadata list to verify whether any record requires the `t18` feature marker. */
export function xalT18MetasNeedMarkerP(ms: XalStrlist): boolean {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xalT18MetaNeedsMarkerP(head(ms)))) {
    return true;
  } else {
    return xalT18MetasNeedMarkerP(tail(ms));
  }
}

/** Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`. */
export function xalT18IfaceMetaOkP(metas: XalStrlist): boolean {
  if (al_truthy(xalT15MemberP("(__xa_xif_feat \"t18\")", metas))) {
    return true;
  } else {
    return al_bool((!al_truthy(xalT18MetasNeedMarkerP(metas))));
  }
}

/** True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`). */
export function xalT18EffListSymP(x: unknown): boolean {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (() => {
            const raw = al_str(x);
            return (
              (al_len(raw) >= 2n)
                ? (
                  (al_at(raw, 0n) === 33n)
                    ? (
                      (stringFind(raw, "/", 0n) < 0n)
                        ? (() => {
                          const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
                          return (
                            al_bool((!(al_equal(low, "pure")))) &&
                            (al_bool((!(al_equal(low, "unique")))) && al_bool((!al_truthy(xalT18FbipBaseP(low)))))
                          );
                        })()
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

/** True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header. */
export function xalT18HdrEffListP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT18EffListSymP(head(xs)))) {
    return xalT18HdrEffListP(tail(xs));
  } else {
    return null;
  }
}

/** Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`. */
export function xalT18HdrEntryArgsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (((symbolp(head(xs)) && (!(head(xs) === null))) ||
    (pairp(head(xs)) &&
      al_truthy(xalXifProperListP(head(xs))) &&
      al_truthy(xalT18HdrEffListP(head(xs)))))) {
    return xalT18HdrEntryArgsP(tail(xs));
  } else {
    return null;
  }
}

/** True for the `dyn` type head symbol in an XIF1 signature stub. */
export function xalT18DynHeadP(h: unknown): boolean {
  return (symbolp(h) && (al_bool((!(h === null))) && al_equal(stringDowncase(al_str(h)), "dyn")));
}

/** True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space). */
export function xalT18TraitSymP(x: unknown): boolean {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (
            (!(al_eq(x, true)))
              ? (() => {
                const s = al_str(x);
                return (
                  al_bool((al_len(s) > 0n)) &&
                  (
                    al_bool((!(al_at(s, 0n) === 58n))) &&
                    (al_bool((!(al_at(s, 0n) === 33n))) && al_bool((!(al_at(s, 0n) === 32n))))
                  )
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists. */
export function xalT18DynEffSymP(x: unknown, allowPure: boolean): boolean {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (() => {
            const raw = al_str(x);
            return (
              (al_len(raw) >= 2n)
                ? (
                  (al_at(raw, 0n) === 33n)
                    ? (
                      (stringFind(raw, "/", 0n) < 0n)
                        ? (() => {
                          const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
                          if (al_equal(low, "pure")) {
                            return allowPure;
                          } else if ((al_equal(low, "dyn") || al_equal(low, "unique") || al_truthy(xalT18FbipBaseP(low)))) {
                            return null;
                          } else {
                            return true;
                          }
                        })()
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

/** True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`). */
export function xalT18DynEffListP(xs: unknown, seen: XalStrset): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT18DynEffSymP(head(xs), null))) {
    const k = stringDowncase(al_str(head(xs)));
    if (seen.has(k)) {
      return null;
    } else {
      return xalT18DynEffListP(tail(xs), mapPut(seen, k, true));
    }
  } else {
    return null;
  }
}

/** True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`. */
export function xalT18DynEffArgP(x: unknown): boolean {
  return al_or(
    xalT18DynEffSymP(x, true),
    () => (pairp(x) ? (al_truthy(xalXifProperListP(x)) ? xalT18DynEffListP(x, new Map()) : null) : null)
  );
}

/** True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec. */
export function xalT18DynAssocP(x: unknown): boolean {
  return (
    pairp(x)
      ? (
        al_truthy(xalXifProperListP(x))
          ? (
            (xalListLen(x) === 3n)
              ? (
                symbolp(nth(0n, x))
                  ? (
                    (!(nth(0n, x) === null))
                      ? (
                        al_equal(al_str(nth(0n, x)), "=")
                          ? (
                            pairp(nth(1n, x))
                              ? (
                                al_truthy(xalXifProperListP(nth(1n, x)))
                                  ? (
                                    (xalListLen(nth(1n, x)) === 1n)
                                      ? (al_truthy(xalT18TraitSymP(head(nth(1n, x)))) ? al_bool((!(nth(2n, x) === null))) : null)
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

/** Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types. */
export function xalT18DynItemsP(xs: unknown, inAssocs: boolean, seen: XalStrset): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT18DynAssocP(head(xs)))) {
    const k = stringDowncase(al_str(head(nth(1n, head(xs)))));
    if (seen.has(k)) {
      return null;
    } else {
      return xalT18DynItemsP(tail(xs), true, mapPut(seen, k, true));
    }
  } else if (((!al_truthy(inAssocs)) && al_truthy(xalT18DynEffArgP(head(xs))))) {
    return xalT18DynItemsP(tail(xs), null, seen);
  } else {
    return null;
  }
}

/** Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub. */
export function xalT18DynTypeP(x: unknown): boolean {
  return (
    pairp(x)
      ? (
        al_truthy(xalXifProperListP(x))
          ? (
            (xalListLen(x) === 2n)
              ? (
                al_truthy(xalT18DynHeadP(head(x)))
                  ? (() => {
                    const spec = nth(1n, x);
                    return al_or(
                      xalT18TraitSymP(spec),
                      () => (
                        pairp(spec)
                          ? (
                            al_truthy(xalXifProperListP(spec))
                              ? (al_truthy(xalT18TraitSymP(head(spec))) ? xalT18DynItemsP(tail(spec), null, new Map()) : null)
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
  );
}

/** Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking. */
export function xalT18DynPushItems(xs: unknown, rem: unknown): unknown {
  if ((!pairp(xs))) {
    return rem;
  } else if (al_truthy(xalT18DynAssocP(head(xs)))) {
    return xalT18DynPushItems(tail(xs), cons(nth(2n, head(xs)), rem));
  } else {
    return xalT18DynPushItems(tail(xs), rem);
  }
}

/** Collects nested type expressions from a validated `(dyn ...)` type onto `rem`. */
export function xalT18DynPushTypes(x: unknown, rem: unknown): unknown {
  const spec = nth(1n, x);
  if (pairp(spec)) {
    return xalT18DynPushItems(tail(spec), rem);
  } else {
    return rem;
  }
}

/** Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records. */
export function xalT18StMeta(): string | null {
  const tr8c = "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)";
  const tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
  const im6 = "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)";
  const im7c = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
  const im7p = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))";
  const im7b = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))";
  const im7m = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))";
  const tgen = "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))";
  const bad = [
    "(__xa_xif_feat \"t99\")",
    "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s)) i64 (\"!x\") nil)) nil nil nil)",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"bogus\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\" \"!e\") (\"co\" \"inv\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!x\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!io\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!vec\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff () ()))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\" \"inv\")))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) nil))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"show\" \"s\"))))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\"!e\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\":where\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!io\" \"!fs\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!fs\" \"!fs\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!pure\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!x\")) nil))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"z\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil nil nil))"
  ];
  if ((!(al_truthy(xalXifValidMetaP("(__xa_xif_feat \"t15\")")) &&
    al_truthy(xalXifValidMetaP("(__xa_xif_feat \"t18\")")) &&
    (xalXifMetaDupKey("(__xa_xif_feat \"t18\")") === null)))) {
    return "Self-test failed: Wave-T18 feature marker validation or dup key";
  } else if ((!(al_truthy(xalXifValidMetaP(tr8c)) &&
    al_truthy(xalXifValidMetaP(tr9)) &&
    al_truthy(xalXifValidMetaP(im6)) &&
    al_truthy(xalXifValidMetaP(im7c)) &&
    al_truthy(xalXifValidMetaP(im7p)) &&
    al_truthy(xalXifValidMetaP(im7b)) &&
    al_truthy(xalXifValidMetaP(im7m)) &&
    al_truthy(xalXifValidMetaP(tgen))))) {
    return "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record";
  } else if (al_truthy(xalStAnyValidMetaP(bad))) {
    return "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record";
  } else if ((!(al_equal(xalXifTraitMethodsOf([tr9], null), [cons("store-get", "store")])))) {
    return "Self-test failed: 9-element trait2 members were not collected";
  } else {
    return null;
  }
}

/** Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs. */
export function xalT18StIface(): string | null {
  const tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
  const im6 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)";
  const im7 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
  const xifOk = bytesConcat(
    [
      "XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
      tr9,
      "\nM ",
      im7,
      "\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n"
    ]
  );
  const xifNoT18Tr = bytesConcat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", tr9, "\n"]);
  const xifNoT18Im = bytesConcat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", im7, "\n"]);
  const imap = mapPut(mapPut(new Map(), 0n, [null, [im6]]), 1n, [null, [im7]]);
  const paths = ["u1.xao", "u2.xao"];
  if (al_truthy(xalErrOf(xalXifParse(xifOk)))) {
    return "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker";
  } else if ((!(al_truthy(xalErrOf(xalXifParse(xifNoT18Tr))) && al_truthy(xalErrOf(xalXifParse(xifNoT18Im)))))) {
    return "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker";
  } else if ((!(al_truthy(xalStHasP(xalT15OverlapCheck(0n, 2n, imap, paths, null), "overlapping impls of trait store"))))) {
    return "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2";
  } else if ((!(al_truthy(xalXifValidStubP("lookup", "(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)")) &&
    al_truthy(xalXifValidStubP(
      "lookup",
      "(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)"
    )) &&
    al_truthy(xalXifHdrTparamP(head(al_at(tryParseLisp("(Store a (!io !fs))"), 1n))))))) {
    return "Self-test failed: XIF1 rejected :where effect args in generic stub header";
  } else if ((!(al_truthy(xalXifValidStubP("total", "(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)")) &&
    al_truthy(xalXifValidStubP("mk", "(def mk () -> (dyn (source !pure)) nil)")) &&
    al_truthy(xalXifValidStubP(
      "it",
      "(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)"
    )) &&
    al_truthy(xalXifValidStubP("bare", "(def bare ((x (dyn show))) -> str nil)")) &&
    al_truthy(xalXifValidStubP("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)"))))) {
    return "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub";
  } else if ((al_truthy(xalXifValidStubP("bad1", "(def bad1 ((x (dyn))) -> i64 nil)")) ||
    al_truthy(xalXifValidStubP("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)")) ||
    al_truthy(xalXifValidStubP("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)")) ||
    al_truthy(xalXifValidStubP("bad4", "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)")) ||
    al_truthy(xalXifValidStubP("bad5", "(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)")) ||
    al_truthy(xalXifValidStubP("bad6", "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)")))) {
    return "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub";
  } else {
    return null;
  }
}

/** Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil. */
export function xalRunSelfTestT18(): string | null {
  return al_or(xalT18StMeta(), () => xalT18StIface());
}

