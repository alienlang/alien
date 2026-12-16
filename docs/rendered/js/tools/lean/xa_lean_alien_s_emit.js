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

/** Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier. */
/** @param {string} raw @returns {string} */
function xalAsFnIdent(raw) {
  const r = xalAsLeanDefIdent(raw);
  if (al_truthy(head(r))) {
    return tail(r);
  } else {
    return xalLeanIdent(raw);
  }
}

/** Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255. */
// local
/** @param {bigint} b @returns {string} */
function xalAsHexEscape(b) {
  const hex = "0123456789abcdef";
  const hi = ((b >> 4n) & 15n);
  const lo = (b & 15n);
  return ("_x" + al_sub(hex, hi, al_wrap((hi + 1n))) + al_sub(hex, lo, al_wrap((lo + 1n))) + "_");
}

/** Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function xalAsVarEncodeLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    if ((((c >= 65n) && (c <= 90n)) || ((c >= 97n) && (c <= 122n)) || ((c >= 48n) && (c <= 57n)))) {
      return xalAsVarEncodeLoop(s, al_wrap((i + 1n)), n, cons(al_sub(s, i, al_wrap((i + 1n))), acc));
    } else if ((c === 95n)) {
      return xalAsVarEncodeLoop(s, al_wrap((i + 1n)), n, cons("_u", acc));
    } else if ((c === 45n)) {
      return xalAsVarEncodeLoop(s, al_wrap((i + 1n)), n, cons("_d", acc));
    } else {
      return xalAsVarEncodeLoop(s, al_wrap((i + 1n)), n, cons(xalAsHexEscape(c), acc));
    }
  }
}

/** Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols. */
/** @param {string} raw @returns {string} */
function xalAsVarBase(raw) {
  return ("v_" + xalAsVarEncodeLoop(raw, 0n, al_len(raw), null));
}

/** Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token. */
// local
/** @param {bigint} c @returns {boolean} */
function xalAsIdentByteP(c) {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    (
      (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c === 95n)) || al_bool((c === 39n))))
    )
  );
}

/** Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`. */
// local
/** @param {string} nm @param {bigint} nlen @param {string} src @param {bigint} slen @param {bigint} i @param {boolean} inStr @returns {boolean} */
function xalAsIdentUsedLoop(nm, nlen, src, slen, i, inStr) {
  if ((i >= slen)) {
    return null;
  } else {
    const c = al_at(src, i);
    if (al_truthy(inStr)) {
      if ((c === 92n)) {
        return xalAsIdentUsedLoop(nm, nlen, src, slen, al_wrap((i + 2n)), true);
      } else if ((c === 34n)) {
        return xalAsIdentUsedLoop(nm, nlen, src, slen, al_wrap((i + 1n)), null);
      } else {
        return xalAsIdentUsedLoop(nm, nlen, src, slen, al_wrap((i + 1n)), true);
      }
    } else if ((c === 34n)) {
      return xalAsIdentUsedLoop(nm, nlen, src, slen, al_wrap((i + 1n)), true);
    } else if (((al_wrap((i + nlen)) <= slen) &&
      al_truthy(stringEqAt(src, i, nm)) &&
      ((i === 0n) || (!(al_truthy(xalAsIdentByteP(al_at(src, al_wrap((i - 1n)))))))) &&
      ((al_wrap((i + nlen)) === slen) ||
        (!(al_truthy(xalAsIdentByteP(al_at(src, al_wrap((i + nlen)))))))))) {
      return true;
    } else {
      return xalAsIdentUsedLoop(nm, nlen, src, slen, al_wrap((i + 1n)), null);
    }
  }
}

/** Returns true when Lean identifier `nm` is referenced outside string literals in `src`. */
/** @param {string} nm @param {string} src @returns {boolean} */
function xalAsIdentUsedP(nm, src) {
  if (((al_len(nm) === 0n) || al_equal(nm, "_"))) {
    return null;
  } else {
    return xalAsIdentUsedLoop(nm, al_len(nm), src, al_len(src), 0n, null);
  }
}

/** Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings. */
/** @param {string} nm @param {string} body @returns {string} */
function xalAsBlankUnused(nm, body) {
  if (al_truthy(xalAsIdentUsedP(nm, body))) {
    return nm;
  } else {
    return "_";
  }
}

/** Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty). */
/** @param {readonly string[]} tys @returns {string} */
function xalAsTupleType(tys) {
  if ((tys === null)) {
    return "Unit";
  } else if ((tail(tys) === null)) {
    return head(tys);
  } else {
    return (head(tys) + " × (" + xalAsTupleType(tail(tys)) + ")");
  }
}

/** Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty). */
/** @param {readonly string[]} vs @returns {string} */
function xalAsTupleVal(vs) {
  if ((vs === null)) {
    return "()";
  } else if ((tail(vs) === null)) {
    return head(vs);
  } else {
    return ("(" + head(vs) + ", " + xalAsTupleVal(tail(vs)) + ")");
  }
}

/** Formats a right-nested Lean pattern tuple blanking any variable unused in `body`. */
/** @param {readonly string[]} vs @param {string} body @returns {string} */
function xalAsTuplePat(vs, body) {
  if ((vs === null)) {
    return "_";
  } else if ((tail(vs) === null)) {
    return xalAsBlankUnused(head(vs), body);
  } else {
    return ("(" + xalAsBlankUnused(head(vs), body) + ", " + xalAsTuplePat(tail(vs), body) + ")");
  }
}

/** Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings. */
/** @param {readonly [string, string][]} mslots @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsMslotsTypes(mslots, acc) {
  if ((mslots === null)) {
    return reverse(acc);
  } else {
    return xalAsMslotsTypes(tail(mslots), cons((al_eq(tail(head(mslots)), sym("io")) ? "IoEnv σ" : "Slice"), acc));
  }
}

/** Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression. */
/** @param {readonly [string, string][]} mslots @param {ReadonlyMap<string, string>} live @returns {string} */
function xalAsPackMs(mslots, live) {
  return xalAsTupleVal(xalAsLiveVars(mslots, live, null));
}

/** Collects current live Lean variable names for `mslots` in slot order. */
/** @param {readonly [string, string][]} mslots @param {ReadonlyMap<string, string>} live @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsLiveVars(mslots, live, acc) {
  if ((mslots === null)) {
    return reverse(acc);
  } else {
    return xalAsLiveVars(tail(mslots), live, cons((live.get(head(head(mslots))) ?? null), acc));
  }
}

/** Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`. */
/** @param {string} _pfx @param {readonly unknown[]} est @returns {[string, readonly unknown[]]} */
function xalAsFreshVar(_pfx, est) {
  const id = al_at(est, 0n);
  const nm = ("t_" + al_str(id));
  return cons(
    nm,
    [
      al_wrap((id + 1n)),
      al_at(est, 1n),
      al_at(est, 2n),
      al_at(est, 3n),
      al_at(est, 4n),
      al_at(est, 5n),
      al_at(est, 6n)
    ]
  );
}

/** Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`. */
/** @param {readonly unknown[]} est @returns {[bigint, readonly unknown[]]} */
function xalAsFreshLid(est) {
  const lid = al_at(est, 1n);
  return cons(
    lid,
    [
      al_at(est, 0n),
      al_wrap((lid + 1n)),
      al_at(est, 2n),
      al_at(est, 3n),
      al_at(est, 4n),
      al_at(est, 5n),
      al_at(est, 6n)
    ]
  );
}

/** Updates `est`'s `live` map for one mutable state slot `key -> new-var`. */
/** @param {readonly unknown[]} est @param {string} key @param {string} v @returns {readonly unknown[]} */
function xalAsSetLive(est, key, v) {
  return [
    al_at(est, 0n),
    al_at(est, 1n),
    al_at(est, 2n),
    al_at(est, 3n),
    mapPut(al_at(est, 4n), key, v),
    al_at(est, 5n),
    al_at(est, 6n)
  ];
}

/** Replaces `est`'s `live` map completely. */
/** @param {readonly unknown[]} est @param {ReadonlyMap<string, string>} nlive @returns {readonly unknown[]} */
function xalAsReplaceLive(est, nlive) {
  return [
    al_at(est, 0n),
    al_at(est, 1n),
    al_at(est, 2n),
    al_at(est, 3n),
    nlive,
    al_at(est, 5n),
    al_at(est, 6n)
  ];
}

/** Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`. */
/** @param {readonly unknown[]} est @param {ReadonlyMap<string, bigint>} nscope @returns {readonly unknown[]} */
function xalAsReplaceScope(est, nscope) {
  return [
    al_at(est, 0n),
    al_at(est, 1n),
    nscope,
    al_at(est, 3n),
    al_at(est, 4n),
    al_at(est, 5n),
    al_at(est, 6n)
  ];
}

/** Updates `est`'s `vals` map for lexical id `lid -> new-var`. */
/** @param {readonly unknown[]} est @param {bigint} lid @param {string} v @returns {readonly unknown[]} */
function xalAsSetVal(est, lid, v) {
  return [
    al_at(est, 0n),
    al_at(est, 1n),
    al_at(est, 2n),
    mapPut(al_at(est, 3n), lid, v),
    al_at(est, 4n),
    al_at(est, 5n),
    al_at(est, 6n)
  ];
}

/** Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`. */
/** @param {readonly unknown[]} est @param {string} srcNm @param {string} lv @returns {readonly unknown[]} */
function xalAsBindScalar(est, srcNm, lv) {
  const r = xalAsFreshLid(est);
  const lid = head(r);
  const e1 = tail(r);
  return [
    al_at(e1, 0n),
    al_at(e1, 1n),
    mapPut(al_at(e1, 2n), srcNm, lid),
    mapPut(al_at(e1, 3n), lid, lv),
    al_at(e1, 4n),
    al_at(e1, 5n),
    al_at(e1, 6n)
  ];
}

/** Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`. */
/** @param {readonly [string, string][]} slots @param {ReadonlyMap<string, string>} live @param {readonly unknown[]} est @param {readonly string[]} acc @returns {readonly unknown[]} */
function xalAsFreshSlots(slots, live, est, acc) {
  if ((slots === null)) {
    return [reverse(acc), live, est];
  } else {
    const sl = head(slots);
    const k = head(sl);
    const pfx = (al_eq(tail(sl), sym("io")) ? "io" : xalAsVarBase(k));
    const fv = xalAsFreshVar(pfx, est);
    return xalAsFreshSlots(tail(slots), mapPut(live, k, head(fv)), tail(fv), cons(head(fv), acc));
  }
}

/** Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`. */
// local
/** @param {string} src @param {bigint} slen @param {bigint} i @returns {bigint} */
function xalAsScanIdentEnd(src, slen, i) {
  if (((i < slen) && al_truthy(xalAsIdentByteP(al_at(src, i))))) {
    return xalAsScanIdentEnd(src, slen, al_wrap((i + 1n)));
  } else {
    return i;
  }
}

/** Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`. */
// local
/** @param {string} src @param {bigint} slen @param {bigint} i @param {boolean} inStr @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalAsCollectIdentsLoop(src, slen, i, inStr, acc) {
  if ((i >= slen)) {
    return acc;
  } else {
    const c = al_at(src, i);
    if (al_truthy(inStr)) {
      if ((c === 92n)) {
        return xalAsCollectIdentsLoop(src, slen, al_wrap((i + 2n)), true, acc);
      } else if ((c === 34n)) {
        return xalAsCollectIdentsLoop(src, slen, al_wrap((i + 1n)), null, acc);
      } else {
        return xalAsCollectIdentsLoop(src, slen, al_wrap((i + 1n)), true, acc);
      }
    } else if ((c === 34n)) {
      return xalAsCollectIdentsLoop(src, slen, al_wrap((i + 1n)), true, acc);
    } else if (al_truthy(xalAsIdentByteP(c))) {
      const j = xalAsScanIdentEnd(src, slen, al_wrap((i + 1n)));
      const tok = al_sub(src, i, j);
      const acc2 = (acc.has(tok) ? acc : mapPut(acc, tok, true));
      return xalAsCollectIdentsLoop(src, slen, j, null, acc2);
    } else {
      return xalAsCollectIdentsLoop(src, slen, al_wrap((i + 1n)), null, acc);
    }
  }
}

/** Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings. */
// local
/** @param {string} nm @param {ReadonlyMap<string, boolean>} used @returns {string} */
function xalAsBlankFromSet(nm, used) {
  if (((al_len(nm) > 0n) && (!(al_equal(nm, "_"))) && used.has(nm))) {
    return nm;
  } else {
    return "_";
  }
}

/** Appends `n` closing parentheses onto `sb`. */
// local
/** @param {Strbuf} sb @param {bigint} n @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function xalAsPushRparens(sb, n) {
  if ((n <= 0n)) {
    return sb;
  } else {
    return xalAsPushRparens(strbufPushByteBang(sb, 41n), al_wrap((n - 1n)));
  }
}

/** Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`. */
// local
/** @param {readonly string[]} vs @param {ReadonlyMap<string, boolean>} used @param {bigint} opens @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function xalAsTuplePatSb(vs, used, opens, sb) {
  if ((tail(vs) === null)) {
    const sb1 = strbufPushStrBang(sb, xalAsBlankFromSet(head(vs), used)); // !unique
    const sb2 = xalAsPushRparens(sb1, opens); // !unique
    return strbufToStr(sb2);
  } else {
    const sb1 = strbufPushByteBang(sb, 40n); // !unique
    const sb2 = strbufPushStrBang(sb1, xalAsBlankFromSet(head(vs), used)); // !unique
    const sb3 = strbufPushStrBang(sb2, ", "); // !unique
    return xalAsTuplePatSb(tail(vs), used, al_wrap((opens + 1n)), sb3);
  }
}

/** Formats a right-nested Lean pattern tuple blanking any variable absent from `used`. */
// local
/** @param {readonly string[]} vs @param {ReadonlyMap<string, boolean>} used @returns {string} */
function xalAsTuplePatSet(vs, used) {
  if ((vs === null)) {
    return "_";
  } else if ((tail(vs) === null)) {
    return xalAsBlankFromSet(head(vs), used);
  } else {
    return xalAsTuplePatSb(vs, used, 0n, strbufNew(64n));
  }
}

/** Appends `n` ASCII space bytes onto `sb` in 64-byte chunks. */
// local
/** @param {Strbuf} sb @param {bigint} n @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function xalAsPushSpaces(sb, n) {
  const sp64 = "                                                                ";
  if ((n <= 0n)) {
    return sb;
  } else if ((n >= 64n)) {
    return xalAsPushSpaces(strbufPushStrBang(sb, sp64), al_wrap((n - 64n)));
  } else {
    return strbufPushSliceBang(sb, sp64, 0n, n);
  }
}

/** Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline. */
// local
/** @param {Strbuf} sb @param {string} s @param {bigint} i @param {bigint} n @param {bigint} sp @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function xalAsPushIndentedLoop(sb, s, i, n, sp) {
  const hit = bytesFindByte(s, i, 10n);
  if (((hit < 0n) || (al_wrap((hit + 1n)) === n))) {
    return strbufPushSliceBang(sb, s, i, n);
  } else {
    const sb1 = strbufPushSliceBang(sb, s, i, al_wrap((hit + 1n))); // !unique
    const sb2 = xalAsPushSpaces(sb1, sp); // !unique
    return xalAsPushIndentedLoop(sb2, s, al_wrap((hit + 1n)), n, sp);
  }
}

/** Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline. */
// local
/** @param {Strbuf} sb @param {string} s @param {bigint} sp @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function xalAsPushIndented(sb, s, sp) {
  if ((sp <= 0n)) {
    return strbufPushStrBang(sb, s);
  } else {
    return xalAsPushIndentedLoop(xalAsPushSpaces(sb, sp), s, 0n, al_len(s), sp);
  }
}

/** Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline. */
// local
/** @param {Strbuf} sb @param {string} s @param {bigint} i @param {bigint} n @param {string} pad @unique sb: !strbuf @returns {string} */
function xalAsIndentSb(sb, s, i, n, pad) {
  const hit = bytesFindByte(s, i, 10n);
  if (((hit < 0n) || (al_wrap((hit + 1n)) === n))) {
    return strbufToStr(strbufPushSliceBang(sb, s, i, n));
  } else {
    const sb1 = strbufPushSliceBang(sb, s, i, al_wrap((hit + 1n))); // !unique
    const sb2 = strbufPushStrBang(sb1, pad); // !unique
    return xalAsIndentSb(sb2, s, al_wrap((hit + 1n)), n, pad);
  }
}

/** Formats an indented block by prefixing `pad` to every line of `s`. */
/** @param {string} s @param {string} pad @returns {string} */
function xalAsIndent(s, pad) {
  const n = al_len(s);
  return xalAsIndentSb(strbufPushStrBang(strbufNew(al_wrap((n + al_len(pad)))), pad), s, 0n, n, pad);
}

/** Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags. */
// local
/** @param {readonly unknown[]} st @param {ReadonlyMap<string, boolean>} used @returns {[string, boolean]} */
function xalAsStepHeader(st, used) {
  const tag = al_at(st, 0n);
  if (al_eq(tag, sym("let-val"))) {
    return cons(
      ("let " + xalAsBlankFromSet(al_at(st, 1n), used) + " : " + al_at(st, 2n) + " := " + al_at(st, 3n) + "\n"),
      null
    );
  } else if (al_eq(tag, sym("let-tuple"))) {
    return cons(("let " + xalAsTuplePatSet(al_at(st, 1n), used) + " := " + al_at(st, 2n) + "\n"), null);
  } else if (al_eq(tag, sym("opt-val"))) {
    return cons(
      ("match " + al_at(st, 2n) + " with\n" + "| none => SRes.trap " + al_at(st, 3n) + "\n" + "| some " + xalAsBlankFromSet(al_at(st, 1n), used) + " =>\n"),
      true
    );
  } else if (al_eq(tag, sym("opt-pair"))) {
    return cons(
      ("match " + al_at(st, 3n) + " with\n" + "| none => SRes.trap " + al_at(st, 4n) + "\n" + "| some (" + xalAsBlankFromSet(al_at(st, 1n), used) + ", " + xalAsBlankFromSet(al_at(st, 2n), used) + ") =>\n"),
      true
    );
  } else if (al_eq(tag, sym("sres-sub"))) {
    return cons(
      ("match " + al_at(st, 3n) + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + "| SRes.ok " + xalAsBlankFromSet(al_at(st, 1n), used) + " " + xalAsTuplePatSet(al_at(st, 2n), used) + " =>\n"),
      true
    );
  } else if (al_eq(tag, sym("sres-call"))) {
    return cons(
      ("match " + al_at(st, 1n) + " with\n" + "| SRes.trap " + al_at(st, 3n) + " => SRes.trap " + al_at(st, 4n) + "\n" + "| SRes.outOfFuel " + al_at(st, 5n) + " => SRes.outOfFuel " + al_at(st, 6n) + "\n" + "| SRes.ok " + xalAsBlankFromSet(al_at(st, 2n), used) + " " + xalAsTuplePatSet(al_at(st, 7n), used) + " =>\n"),
      true
    );
  } else {
    return cons("", null);
  }
}

/** Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers. */
// local
/** @param {readonly (readonly unknown[])[]} steps @param {ReadonlyMap<string, boolean>} used @param {readonly [string, boolean][]} acc @returns {readonly [string, boolean][]} */
function xalAsResolveSteps(steps, used, acc) {
  if ((steps === null)) {
    return acc;
  } else {
    const item = xalAsStepHeader(head(steps), used);
    const hdr = head(item);
    if ((al_len(hdr) === 0n)) {
      return xalAsResolveSteps(tail(steps), used, acc);
    } else {
      return xalAsResolveSteps(tail(steps), xalAsCollectIdentsLoop(hdr, al_len(hdr), 0n, null, used), cons(item, acc));
    }
  }
}

/** Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth. */
// local
/** @param {readonly [string, boolean][]} items @param {bigint} depth @param {string} body @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function xalAsEmitStepsSb(items, depth, body, sb) {
  if ((items === null)) {
    if ((al_len(body) === 0n)) {
      return strbufToStr(sb);
    } else {
      return strbufToStr(xalAsPushIndented(sb, body, al_wrap((depth * 2n))));
    }
  } else {
    const it = head(items);
    const sb1 = xalAsPushIndented(sb, head(it), al_wrap((depth * 2n))); // !unique
    const nd = (al_truthy(tail(it)) ? al_wrap((depth + 1n)) : depth);
    return xalAsEmitStepsSb(tail(items), nd, body, sb1);
  }
}

/** Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`. */
/** @param {readonly (readonly unknown[])[]} steps @param {string} body @returns {string} */
function xalAsWrapSteps(steps, body) {
  if ((steps === null)) {
    return body;
  } else {
    const used = xalAsCollectIdentsLoop(body, al_len(body), 0n, null, new Map());
    const items = xalAsResolveSteps(steps, used, null);
    if ((items === null)) {
      return body;
    } else {
      return xalAsEmitStepsSb(items, 0n, body, strbufNew(al_wrap((al_len(body) + 256n))));
    }
  }
}

/** Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term). */
/** @param {unknown} x @returns {boolean} */
function xalAsExprPureP(x) {
  if ((numberp(x) || symbolp(x))) {
    return true;
  } else if ((!(pairp(x) && al_truthy(xalProperListP(x)) && symbolp(head(x))))) {
    return null;
  } else {
    const op = head(x);
    if ((al_eq(op, sym("len")) || al_eq(op, sym("sizeof")) || al_eq(op, sym("offsetof")))) {
      return true;
    } else if ((al_eq(op, sym("+")) ||
      al_eq(op, sym("-")) ||
      al_eq(op, sym("*")) ||
      al_eq(op, sym("umulh")) ||
      al_eq(op, sym("mulh")) ||
      al_eq(op, sym("bit-and")) ||
      al_eq(op, sym("bit-or")) ||
      al_eq(op, sym("bit-xor")) ||
      al_eq(op, sym("shl")) ||
      al_eq(op, sym("shr")) ||
      al_eq(op, sym("sar")) ||
      al_eq(op, sym("=")) ||
      al_eq(op, sym("!=")) ||
      al_eq(op, sym("<")) ||
      al_eq(op, sym("<=")) ||
      al_eq(op, sym(">")) ||
      al_eq(op, sym(">=")) ||
      al_eq(op, sym("u<")) ||
      al_eq(op, sym("u<=")) ||
      al_eq(op, sym("u>")) ||
      al_eq(op, sym("u>=")) ||
      al_eq(op, sym("ctz")) ||
      al_eq(op, sym("clz")) ||
      al_eq(op, sym("popcnt")) ||
      al_eq(op, sym("popcnt-swar")) ||
      al_eq(op, sym("bswap64")) ||
      al_eq(op, sym("neg")) ||
      al_eq(op, sym("bit-not")) ||
      al_eq(op, sym("and")) ||
      al_eq(op, sym("or")) ||
      al_eq(op, sym("not")) ||
      al_eq(op, sym("if")))) {
      return xalListAllP(xalAsExprPureP, tail(x));
    } else {
      return null;
    }
  }
}

/** Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param). */
/** @param {string} snm @param {readonly unknown[]} ectx @param {readonly unknown[]} est @returns {string} */
function xalAsSliceCurVar(snm, ectx, est) {
  const live = al_at(est, 4n);
  if (live.has(snm)) {
    return (live.get(snm) ?? null);
  } else {
    return ((al_at(ectx, 8n)).get(snm) ?? null);
  }
}

/** Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`. */
/** @param {unknown} n @returns {string} */
function xalAsEmitLit(n) {
  if ((n < 0n)) {
    return ("(sWord (" + al_str(n) + "))");
  } else {
    return ("(sWord " + al_str(n) + ")");
  }
}

/** Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`. */
// local
/** @param {string} op @param {string} a @param {string} b @returns {string} */
function xalAsFmtBinop(op, a, b) {
  if (al_eq(op, sym("+"))) {
    return ("(" + a + " + " + b + ")");
  } else if (al_eq(op, sym("-"))) {
    return ("(" + a + " - " + b + ")");
  } else if (al_eq(op, sym("*"))) {
    return ("(" + a + " * " + b + ")");
  } else if (al_eq(op, sym("umulh"))) {
    return ("(sUmulh " + a + " " + b + ")");
  } else if (al_eq(op, sym("mulh"))) {
    return ("(sMulh " + a + " " + b + ")");
  } else if (al_eq(op, sym("bit-and"))) {
    return ("(" + a + " &&& " + b + ")");
  } else if (al_eq(op, sym("bit-or"))) {
    return ("(" + a + " ||| " + b + ")");
  } else if (al_eq(op, sym("bit-xor"))) {
    return ("(" + a + " ^^^ " + b + ")");
  } else if (al_eq(op, sym("shl"))) {
    return ("(sShl " + a + " " + b + ")");
  } else if (al_eq(op, sym("shr"))) {
    return ("(sShr " + a + " " + b + ")");
  } else if (al_eq(op, sym("sar"))) {
    return ("(sSar " + a + " " + b + ")");
  } else if (al_eq(op, sym("="))) {
    return ("(" + a + " == " + b + ")");
  } else if (al_eq(op, sym("!="))) {
    return ("(" + a + " != " + b + ")");
  } else if (al_eq(op, sym("<"))) {
    return ("(BitVec.slt " + a + " " + b + ")");
  } else if (al_eq(op, sym("<="))) {
    return ("(BitVec.sle " + a + " " + b + ")");
  } else if (al_eq(op, sym(">"))) {
    return ("(BitVec.slt " + b + " " + a + ")");
  } else if (al_eq(op, sym(">="))) {
    return ("(BitVec.sle " + b + " " + a + ")");
  } else if (al_eq(op, sym("u<"))) {
    return ("(BitVec.ult " + a + " " + b + ")");
  } else if (al_eq(op, sym("u<="))) {
    return ("(BitVec.ule " + a + " " + b + ")");
  } else if (al_eq(op, sym("u>"))) {
    return ("(BitVec.ult " + b + " " + a + ")");
  } else if (al_eq(op, sym("u>="))) {
    return ("(BitVec.ule " + b + " " + a + ")");
  } else {
    return ("(" + a + " + " + b + ")");
  }
}

/** Emits a unary ALU expression over already-emitted Lean operand string `a`. */
// local
/** @param {string} op @param {string} a @returns {string} */
function xalAsFmtUnop(op, a) {
  if (al_eq(op, sym("ctz"))) {
    return ("(sCtz " + a + ")");
  } else if (al_eq(op, sym("clz"))) {
    return ("(sClz " + a + ")");
  } else if (al_eq(op, sym("popcnt"))) {
    return ("(sPopcnt " + a + ")");
  } else if (al_eq(op, sym("popcnt-swar"))) {
    return ("(sPopcntSwar " + a + ")");
  } else if (al_eq(op, sym("bswap64"))) {
    return ("(sBswap64 " + a + ")");
  } else if (al_eq(op, sym("neg"))) {
    return ("(-" + a + ")");
  } else if (al_eq(op, sym("bit-not"))) {
    return ("(~~~" + a + ")");
  } else {
    return a;
  }
}

/** Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`. */
// local
/** @param {string} op @param {readonly unknown[]} xs @param {readonly unknown[]} ectx @param {readonly unknown[]} est @returns {string} */
function xalAsEmitPureLogic(op, xs, ectx, est) {
  const sep = (al_eq(op, sym("and")) ? " && " : " || ");
  const parts = xalAsEmitPureList(xs, ectx, est, null);
  if ((tail(parts) === null)) {
    return head(parts);
  } else {
    return ("(" + xalJoin(parts, sep) + ")");
  }
}

/** Emits a list of guaranteed-pure expressions into Lean strings. */
// local
/** @param {readonly unknown[]} xs @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsEmitPureList(xs, ectx, est, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const r = xalAsEmitExpr(head(xs), ectx, est, null);
    return xalAsEmitPureList(tail(xs), ectx, est, cons(al_at(r, 0n), acc));
  }
}

/** Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations. */
// local
/** @param {string} op @param {readonly unknown[]} xs @param {readonly unknown[]} ectx @param {readonly unknown[]} est @returns {[string, readonly unknown[]]} */
function xalAsEmitLogicSres(op, xs, ectx, est) {
  const r = xalAsEmitExpr(head(xs), ectx, est, null);
  const v = al_at(r, 0n);
  const e1 = al_at(r, 1n);
  const st1 = al_at(r, 2n);
  const ms1 = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
  if ((tail(xs) === null)) {
    return cons(xalAsWrapSteps(st1, ("SRes.ok " + v + " " + ms1)), e1);
  } else {
    const restR = xalAsEmitLogicSres(op, tail(xs), ectx, e1);
    const restS = head(restR);
    const e2 = tail(restR);
    const branch = (
      al_eq(op, sym("and"))
        ? ("if !(" + v + ") then\n  SRes.ok false " + ms1 + "\nelse\n" + xalAsIndent(restS, "  "))
        : ("if " + v + " then\n  SRes.ok true " + ms1 + "\nelse\n" + xalAsIndent(restS, "  "))
    );
    return cons(xalAsWrapSteps(st1, branch), e2);
  }
}

/** Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`. */
// local
/** @param {unknown} c @param {unknown} a @param {unknown} b @param {readonly unknown[]} ectx @param {readonly unknown[]} est @returns {[string, readonly unknown[]]} */
function xalAsEmitIfExprSres(c, a, b, ectx, est) {
  const rc = xalAsEmitExpr(c, ectx, est, null);
  const cv = al_at(rc, 0n);
  const e1 = al_at(rc, 1n);
  const stc = al_at(rc, 2n);
  const ra = xalAsEmitExpr(a, ectx, e1, null);
  const ea = al_at(ra, 1n);
  const sa = xalAsWrapSteps(al_at(ra, 2n), ("SRes.ok " + al_at(ra, 0n) + " " + xalAsPackMs(al_at(ectx, 5n), al_at(ea, 4n))));
  const e1b = [
    al_at(ea, 0n),
    al_at(ea, 1n),
    al_at(e1, 2n),
    al_at(e1, 3n),
    al_at(e1, 4n),
    al_at(ea, 5n),
    al_at(ea, 6n)
  ];
  const rb = xalAsEmitExpr(b, ectx, e1b, null);
  const eb = al_at(rb, 1n);
  const sb = xalAsWrapSteps(al_at(rb, 2n), ("SRes.ok " + al_at(rb, 0n) + " " + xalAsPackMs(al_at(ectx, 5n), al_at(eb, 4n))));
  const body = ("if " + cv + " then\n" + xalAsIndent(sa, "  ") + "\nelse\n" + xalAsIndent(sb, "  "));
  return cons(xalAsWrapSteps(stc, body), eb);
}

/** Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots. */
// local
/** @param {readonly unknown[]} args @param {readonly (readonly unknown[])[]} cparams @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @param {readonly string[]} aStrs @param {ReadonlyMap<string, string>} slMap @returns {readonly unknown[]} */
function xalAsEmitCallArgs(args, cparams, ectx, est, steps, aStrs, slMap) {
  if ((args === null)) {
    return [reverse(aStrs), slMap, est, steps];
  } else {
    const a = head(args);
    const cp = head(cparams);
    const pnm = al_at(cp, 0n);
    const pk = al_at(cp, 1n);
    if (al_eq(pk, sym("i64"))) {
      const r = xalAsEmitExpr(a, ectx, est, steps);
      return xalAsEmitCallArgs(tail(args), tail(cparams), ectx, al_at(r, 1n), al_at(r, 2n), cons(al_at(r, 0n), aStrs), slMap);
    } else {
      const snm = symbolToString(a);
      const svar = xalAsSliceCurVar(snm, ectx, est);
      return xalAsEmitCallArgs(tail(args), tail(cparams), ectx, est, steps, cons(svar, aStrs), mapPut(slMap, pnm, snm));
    }
  }
}

/** Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback. */
// local
/** @param {readonly [string, string][]} cms @param {ReadonlyMap<string, string>} slMap @param {readonly [string, string][]} acc @returns {readonly [string, string][]} */
function xalAsMapCalleeSlots(cms, slMap, acc) {
  if ((cms === null)) {
    return reverse(acc);
  } else {
    const sl = head(cms);
    const k = head(sl);
    const kind = tail(sl);
    const ck = (al_eq(kind, sym("io")) ? "io" : (slMap.get(k) ?? null));
    return xalAsMapCalleeSlots(tail(cms), slMap, cons(cons(ck, kind), acc));
  }
}

/** Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback. */
// local
/** @param {readonly unknown[]} x @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {readonly unknown[]} */
function xalAsEmitCallLeaf(x, ectx, est, steps) {
  const cnm = symbolToString(nth(1n, x));
  const cal = ((al_at(ectx, 2n)).get(cnm) ?? null);
  const cparams = al_at(cal, 1n);
  const cio = al_at(cal, 4n);
  const cms = al_at(cal, 6n);
  const ar = xalAsEmitCallArgs(tail(tail(x)), cparams, ectx, est, steps, null, new Map());
  const aStrs = al_at(ar, 0n);
  const slMap = al_at(ar, 1n);
  const e1 = al_at(ar, 2n);
  const st1 = al_at(ar, 3n);
  const liveBefore = al_at(e1, 4n);
  const fullArgs = (al_truthy(cio) ? xalAppendFast(aStrs, ["oracle", (liveBefore.get("io") ?? null)]) : aStrs);
  const calRef = (al_at(ectx, 9n) + "." + xalAsFnIdent(cnm));
  const callExpr = ((fullArgs === null) ? calRef : (calRef + " " + xalJoin(fullArgs, " ")));
  const mapped = xalAsMapCalleeSlots(cms, slMap, null);
  const rv = xalAsFreshVar("rv", e1);
  const tr = xalAsFreshSlots(mapped, liveBefore, tail(rv), null);
  const of_ = xalAsFreshSlots(mapped, liveBefore, al_at(tr, 2n), null);
  const ok = xalAsFreshSlots(mapped, liveBefore, al_at(of_, 2n), null);
  const tpat = ((al_at(tr, 0n) === null) ? "_" : xalAsTupleVal(al_at(tr, 0n)));
  const tms = xalAsPackMs(al_at(ectx, 5n), al_at(tr, 1n));
  const opat = ((al_at(of_, 0n) === null) ? "_" : xalAsTupleVal(al_at(of_, 0n)));
  const oms = xalAsPackMs(al_at(ectx, 5n), al_at(of_, 1n));
  const e2 = xalAsReplaceLive(al_at(ok, 2n), al_at(ok, 1n));
  const step = [sym("sres-call"), callExpr, head(rv), tpat, tms, opat, oms, al_at(ok, 0n)];
  return [head(rv), e2, cons(step, st1)];
}

/** Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`. */
// local
/** @param {readonly unknown[]} x @param {string} op @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {readonly unknown[]} */
function xalAsEmitIsaExpr(x, op, ectx, est, steps) {
  const rOp = (al_eq(op, sym("a64-mrs")) ? (() => {
    const si = xalAsSysregInfo(symbolToString(nth(1n, x)));
    const sr = ((si === null) ? "" : head(si));
    return [("(IoOp.a64Mrs \"" + sr + "\")"), est, steps];
  })() : (al_eq(op, sym("x64-rdtsc")) ? ["IoOp.x64Rdtsc", est, steps] : (() => {
    const ra = xalAsEmitExpr(nth(1n, x), ectx, est, steps);
    const av = al_at(ra, 0n);
    const ops = (al_eq(op, sym("x64-in8")) ? ("(IoOp.x64In 1 " + av + ")") : (al_eq(op, sym("x64-in16")) ? ("(IoOp.x64In 2 " + av + ")") : (al_eq(op, sym("x64-in32")) ? ("(IoOp.x64In 4 " + av + ")") : ("(IoOp.x64Rdmsr " + av + ")"))));
    return [ops, al_at(ra, 1n), al_at(ra, 2n)];
  })()));
  const e1 = al_at(rOp, 1n);
  const st1 = al_at(rOp, 2n);
  const ioCur = ((al_at(e1, 4n)).get("io") ?? null);
  const rv = xalAsFreshVar("isa", e1);
  const nio = xalAsFreshVar("io", tail(rv));
  const e2 = xalAsSetLive(tail(nio), "io", head(nio));
  const rhs = ("sIsaWord oracle " + al_at(rOp, 0n) + " " + ioCur);
  const step = [sym("let-tuple"), [head(rv), head(nio)], rhs];
  return [head(rv), e2, cons(step, st1)];
}

/** Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right. */
// local
/** @param {readonly unknown[]} x @param {string} op @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {readonly unknown[]} */
function xalAsEmitMemExpr(x, op, ectx, est, steps) {
  if (al_eq(op, sym("len"))) {
    return [(xalAsSliceCurVar(symbolToString(nth(1n, x)), ectx, est) + ".len"), est, steps];
  } else if ((al_eq(op, sym("at")) ||
    al_eq(op, sym("at-unchecked")) ||
    al_eq(op, sym("load-u16")) ||
    al_eq(op, sym("load-u32")) ||
    al_eq(op, sym("load-u64")))) {
    const w = ((al_eq(op, sym("at")) || al_eq(op, sym("at-unchecked"))) ? 1n : (al_eq(op, sym("load-u16")) ? 2n : (al_eq(op, sym("load-u32")) ? 4n : 8n)));
    const snm = symbolToString(nth(1n, x));
    const ri = xalAsEmitExpr(nth(2n, x), ectx, est, steps);
    const e1 = al_at(ri, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const rv = xalAsFreshVar("ld", e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const step = [sym("opt-val"), head(rv), ("Slice.load " + al_str(w) + " " + svar + " " + al_at(ri, 0n)), ms];
    return [head(rv), tail(rv), cons(step, al_at(ri, 2n))];
  } else if (al_eq(op, sym("field-get"))) {
    const srec = ((al_at(ectx, 1n)).get(symbolToString(nth(1n, x))) ?? null);
    const frec = ((al_at(srec, 5n)).get(symbolToString(nth(2n, x))) ?? null);
    const snm = symbolToString(nth(3n, x));
    const ri = xalAsEmitExpr(nth(4n, x), ectx, est, steps);
    const e1 = al_at(ri, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const rv = xalAsFreshVar("fld", e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const expr = ("Slice.fieldLoad " + al_str(al_at(frec, 1n)) + " " + al_str(al_at(frec, 2n)) + " " + svar + " " + al_at(ri, 0n));
    const step = [sym("opt-val"), head(rv), expr, ms];
    return [head(rv), tail(rv), cons(step, al_at(ri, 2n))];
  } else if ((al_eq(op, sym("mmio-load-u8")) ||
    al_eq(op, sym("mmio-load-u16")) ||
    al_eq(op, sym("mmio-load-u32")) ||
    al_eq(op, sym("mmio-load-u64")))) {
    const w = (al_eq(op, sym("mmio-load-u8")) ? 1n : (al_eq(op, sym("mmio-load-u16")) ? 2n : (al_eq(op, sym("mmio-load-u32")) ? 4n : 8n)));
    const snm = symbolToString(nth(1n, x));
    const ri = xalAsEmitExpr(nth(2n, x), ectx, est, steps);
    const e1 = al_at(ri, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const rv = xalAsFreshVar("mv", e1);
    if (al_equal(al_at(ectx, 3n), "trace")) {
      const nio = xalAsFreshVar("io", tail(rv));
      const ioCur = ((al_at(e1, 4n)).get("io") ?? null);
      const expr = ("Slice.mmioLoad " + al_str(w) + " oracle " + svar + " " + al_at(ri, 0n) + " " + ioCur);
      const e2 = xalAsSetLive(tail(nio), "io", head(nio));
      const step = [sym("opt-pair"), head(rv), head(nio), expr, ms];
      return [head(rv), e2, cons(step, al_at(ri, 2n))];
    } else {
      const step = [
        sym("opt-val"),
        head(rv),
        ("Slice.mmioLoadRam " + al_str(w) + " " + svar + " " + al_at(ri, 0n)),
        ms
      ];
      return [head(rv), tail(rv), cons(step, al_at(ri, 2n))];
    }
  } else if (al_eq(op, sym("atomic-load-acq-u64"))) {
    const snm = symbolToString(nth(1n, x));
    const ri = xalAsEmitExpr(nth(2n, x), ectx, est, steps);
    const e1 = al_at(ri, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const rv = xalAsFreshVar("al", e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const step = [sym("opt-val"), head(rv), ("Slice.atomicLoadAcq " + svar + " " + al_at(ri, 0n)), ms];
    return [head(rv), tail(rv), cons(step, al_at(ri, 2n))];
  } else if (al_eq(op, sym("atomic-xadd-u64!"))) {
    const snm = symbolToString(nth(1n, x));
    const ri = xalAsEmitExpr(nth(2n, x), ectx, est, steps);
    const rd = xalAsEmitExpr(nth(3n, x), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const e1 = al_at(rd, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const rv = xalAsFreshVar("ax", e1);
    const ns = xalAsFreshVar(xalAsVarBase(snm), tail(rv));
    const e2 = xalAsSetLive(tail(ns), snm, head(ns));
    const step = [
      sym("opt-pair"),
      head(rv),
      head(ns),
      ("Slice.atomicXadd " + svar + " " + al_at(ri, 0n) + " " + al_at(rd, 0n)),
      ms
    ];
    return [head(rv), e2, cons(step, al_at(rd, 2n))];
  } else {
    const snm = symbolToString(nth(1n, x));
    const ri = xalAsEmitExpr(nth(2n, x), ectx, est, steps);
    const re = xalAsEmitExpr(nth(3n, x), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const rd = xalAsEmitExpr(nth(4n, x), ectx, al_at(re, 1n), al_at(re, 2n));
    const e1 = al_at(rd, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const rv = xalAsFreshVar("ac", e1);
    const ns = xalAsFreshVar(xalAsVarBase(snm), tail(rv));
    const e2 = xalAsSetLive(tail(ns), snm, head(ns));
    const expr = ("Slice.atomicCas " + svar + " " + al_at(ri, 0n) + " " + al_at(re, 0n) + " " + al_at(rd, 0n));
    const step = [sym("opt-pair"), head(rv), head(ns), expr, ms];
    return [head(rv), e2, cons(step, al_at(rd, 2n))];
  }
}

/** Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`. */
/** @param {unknown} x @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {readonly unknown[]} */
function xalAsEmitExpr(x, ectx, est, steps) {
  if (numberp(x)) {
    return [xalAsEmitLit(x), est, steps];
  } else if (symbolp(x)) {
    const lid = ((al_at(est, 2n)).get(symbolToString(x)) ?? null);
    return [((al_at(est, 3n)).get(lid) ?? null), est, steps];
  } else {
    const op = head(x);
    if ((al_eq(op, sym("and")) || al_eq(op, sym("or")))) {
      if (al_truthy(xalAsExprPureP(x))) {
        return [xalAsEmitPureLogic(op, tail(x), ectx, est), est, steps];
      } else {
        const sr = xalAsEmitLogicSres(op, tail(x), ectx, est);
        const rv = xalAsFreshVar("b", tail(sr));
        const fs = xalAsFreshSlots(al_at(ectx, 5n), al_at(tail(rv), 4n), tail(rv), null);
        const e2 = xalAsReplaceLive(al_at(fs, 2n), al_at(fs, 1n));
        const step = [sym("sres-sub"), head(rv), al_at(fs, 0n), ("(" + head(sr) + ")")];
        return [head(rv), e2, cons(step, steps)];
      }
    } else if (al_eq(op, sym("not"))) {
      const r = xalAsEmitExpr(nth(1n, x), ectx, est, steps);
      return [("(!(" + al_at(r, 0n) + "))"), al_at(r, 1n), al_at(r, 2n)];
    } else if (al_eq(op, sym("if"))) {
      if (al_truthy(xalAsExprPureP(x))) {
        const rc = xalAsEmitExpr(nth(1n, x), ectx, est, null);
        const ra = xalAsEmitExpr(nth(2n, x), ectx, est, null);
        const rb = xalAsEmitExpr(nth(3n, x), ectx, est, null);
        return [("(if " + al_at(rc, 0n) + " then " + al_at(ra, 0n) + " else " + al_at(rb, 0n) + ")"), est, steps];
      } else {
        const sr = xalAsEmitIfExprSres(nth(1n, x), nth(2n, x), nth(3n, x), ectx, est);
        const rv = xalAsFreshVar("iv", tail(sr));
        const fs = xalAsFreshSlots(al_at(ectx, 5n), al_at(tail(rv), 4n), tail(rv), null);
        const e2 = xalAsReplaceLive(al_at(fs, 2n), al_at(fs, 1n));
        const step = [sym("sres-sub"), head(rv), al_at(fs, 0n), ("(" + head(sr) + ")")];
        return [head(rv), e2, cons(step, steps)];
      }
    } else if ((al_eq(op, sym("+")) ||
      al_eq(op, sym("-")) ||
      al_eq(op, sym("*")) ||
      al_eq(op, sym("umulh")) ||
      al_eq(op, sym("mulh")) ||
      al_eq(op, sym("bit-and")) ||
      al_eq(op, sym("bit-or")) ||
      al_eq(op, sym("bit-xor")) ||
      al_eq(op, sym("shl")) ||
      al_eq(op, sym("shr")) ||
      al_eq(op, sym("sar")) ||
      al_eq(op, sym("=")) ||
      al_eq(op, sym("!=")) ||
      al_eq(op, sym("<")) ||
      al_eq(op, sym("<=")) ||
      al_eq(op, sym(">")) ||
      al_eq(op, sym(">=")) ||
      al_eq(op, sym("u<")) ||
      al_eq(op, sym("u<=")) ||
      al_eq(op, sym("u>")) ||
      al_eq(op, sym("u>=")))) {
      const r1 = xalAsEmitExpr(nth(1n, x), ectx, est, steps);
      const r2 = xalAsEmitExpr(nth(2n, x), ectx, al_at(r1, 1n), al_at(r1, 2n));
      return [xalAsFmtBinop(op, al_at(r1, 0n), al_at(r2, 0n)), al_at(r2, 1n), al_at(r2, 2n)];
    } else if ((al_eq(op, sym("ctz")) ||
      al_eq(op, sym("clz")) ||
      al_eq(op, sym("popcnt")) ||
      al_eq(op, sym("popcnt-swar")) ||
      al_eq(op, sym("bswap64")) ||
      al_eq(op, sym("neg")) ||
      al_eq(op, sym("bit-not")))) {
      const r1 = xalAsEmitExpr(nth(1n, x), ectx, est, steps);
      return [xalAsFmtUnop(op, al_at(r1, 0n)), al_at(r1, 1n), al_at(r1, 2n)];
    } else if (al_eq(op, sym("sizeof"))) {
      return [xalAsEmitLit(al_at(((al_at(ectx, 1n)).get(symbolToString(nth(1n, x))) ?? null), 1n)), est, steps];
    } else if (al_eq(op, sym("offsetof"))) {
      const srec = ((al_at(ectx, 1n)).get(symbolToString(nth(1n, x))) ?? null);
      const frec = ((al_at(srec, 5n)).get(symbolToString(nth(2n, x))) ?? null);
      return [xalAsEmitLit(al_at(frec, 1n)), est, steps];
    } else if (al_eq(op, sym("call-leaf"))) {
      return xalAsEmitCallLeaf(x, ectx, est, steps);
    } else if ((!(xalAsIsaInfo(op) === null))) {
      return xalAsEmitIsaExpr(x, op, ectx, est, steps);
    } else {
      return xalAsEmitMemExpr(x, op, ectx, est, steps);
    }
  }
}

