// [Alien pure view (js) | 192 fns, 0 structs | 0 effectful]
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
function al_map_fold(fn, init, m) { // unordered fold calling fn(acc, k, v) for each entry
  if (typeof fn !== "function") throw new TypeError("map-fold: expected function");
  if (!(m instanceof Map)) throw new TypeError("map-fold: expected map");
  let acc = init;
  for (const [k, v] of m.entries()) acc = fn(acc, k, v);
  return acc;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
 * Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
 */
/** @param {XaiCfgMap} c @param {readonly unknown[]} fs @param {string} id */
function xctEntryCStruct(c, fs, id) {
  const [c2, m] = xctEntryCFields(c, fs, id, 0n, 0n, new Map());
  return [xctFldInit(mapPut(xctRgPut(c2, id, true, true, null, "obj"), "sspec", true), id, m), xctWithPo(xctMk(null, 0n, 0n, null, null, mapPut(new Map(), id, true), null), 0n)];
}

/** Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`. */
// local
/** @param {XaiCfgMap} c @param {readonly unknown[]} fs @param {string} id @param {bigint} off @param {bigint} k @param {XctAmap} m */
function xctEntryCFields(c, fs, id, off, k, m) {
  if ((fs === null)) {
    return [c, m];
  } else {
    const [c2, v] = xctEntryCField(c, head(fs), (id + "." + al_str(k)));
    return xctEntryCFields(c2, tail(fs), id, al_wrap((off + 8n)), al_wrap((k + 1n)), mapPut(m, off, v));
  }
}

/**
 * Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
 * `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
 */
// local
/** @param {XaiCfgMap} c @param {string} id */
function xctEntryCField(c, f, id) {
  if (pairp(f)) {
    return xctEntryCStruct(c, nth(1n, f), id);
  } else if (numberp(f)) {
    return [c, xctConst(f)];
  } else if (al_equal(f, "p")) {
    return [c, xctPub()];
  } else if (al_equal(f, "x")) {
    return [c, xctSec()];
  } else if (al_equal(f, "b")) {
    return xctEntryAv(c, "rawbuf-s", id, true);
  } else if (al_equal(f, "B")) {
    return xctEntryAv(c, "rawbuf-p", id, null);
  } else {
    return [c, xctTop()];
  }
}

/** True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`. */
/** @returns {boolean} */
function xctSpanEntryP(v) {
  return (pairp(v) && (al_eq(head(v), sym("span")) || al_eq(head(v), sym("fspan"))));
}

/**
 * Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
 * returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
 */
/** @param {string} s @param {bigint} i @param {bigint} acc */
function xctParseSpanCap(s, i, acc) {
  const k = xctSuffixKind(al_at(s, i));
  const sep = al_at(s, al_wrap((i + 1n)));
  const e = xctDigitsEnd(s, al_wrap((i + 2n)));
  const nd = al_wrap((e - al_wrap((i + 2n))));
  if (((!stringp(k)) || (nd <= 0n) || (!((e === al_len(s)) || (al_at(s, e) === 44n))))) {
    return sym("bad");
  } else if ((sep === 61n)) {
    if ((nd > 6n)) {
      return sym("bad");
    } else {
      const cap = xctDigitsVal(s, al_wrap((i + 2n)), e, 0n);
      if ((cap === acc)) {
        return sym("bad");
      } else {
        return cons([sym("span"), k, cap], e);
      }
    }
  } else if ((sep === 64n)) {
    if ((nd > 10n)) {
      return sym("bad");
    } else {
      const sz = xctDigitsVal(s, al_wrap((i + 2n)), e, 0n);
      if (((sz > 0n) && (sz <= 1073741824n))) {
        return cons([sym("fspan"), k, sz], e);
      } else {
        return sym("bad");
      }
    }
  } else {
    return sym("bad");
  }
}

/**
 * Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
 * and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
 */
/** @param {readonly unknown[]} idxs @param {XctAmap} ovr @returns {boolean} */
function xctSpanOvrOkP(idxs, ovr) {
  return head(xavListFold(
    ((st, k) => {
      if ((!al_truthy(head(st)))) {
        return st;
      } else {
        const v = (ovr.get(k) ?? null);
        if ((pairp(v) && al_eq(head(v), sym("span")))) {
          const cap = nth(2n, v);
          if (((cap === k) ||
            tail(st).has(cap) ||
            ovr.has(cap) ||
            al_truthy(xavListAnyP(
              ((j) => {
                return al_bool((j === cap));
              }),
              idxs
            )))) {
            return cons(null, tail(st));
          } else {
            return cons(true, mapPut(tail(st), cap, true));
          }
        } else if ((pairp(v) && al_eq(head(v), sym("fspan")))) {
          if ((al_truthy(fixnump(nth(2n, v))) && (nth(2n, v) > 0n) && (nth(2n, v) <= 1073741824n))) {
            return st;
          } else {
            return cons(null, tail(st));
          }
        } else {
          return st;
        }
      }
    }),
    cons(true, new Map()),
    mapKeys(ovr)
  ));
}

/** Build O(1) lookup set of secret parameter indices from `idxs`. */
// local
/** @param {readonly unknown[]} idxs @returns {XctAmap} */
function xctIdxSet(idxs) {
  return xavListFold(
    ((m, j) => {
      return mapPut(m, j, true);
    }),
    new Map(),
    idxs
  );
}

/**
 * Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
 * Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
 */
/** @param {string} name @param {XaiStrList} kinds @param {readonly unknown[]} idxs @param {XctAmap} ovr @returns {(string | null)} */
function xctSpanBindErr(name, kinds, idxs, ovr) {
  const kv = (pairp(kinds) ? vec(...kinds) : []);
  const n = al_len(kv);
  const iset = xctIdxSet(idxs);
  return head(xavListFold(
    ((st, i) => {
      if ((!(head(st) === null))) {
        return st;
      } else {
        const oi = (ovr.get(i) ?? null);
        if ((pairp(oi) && al_eq(head(oi), sym("fspan")))) {
          const sz = nth(2n, oi);
          const ki = (((i >= 0n) && (i < n)) ? al_at(kv, i) : "");
          const err = (((i < 0n) || (i >= n)) ? (name + ": invalid borrowed-span pointer index " + al_str(i) + " out of range (arity " + al_str(n) + ")") : (((!al_truthy(fixnump(sz))) || (sz <= 0n) || (sz > 1073741824n)) ? (name + ": invalid fixed context capacity " + al_str(sz) + " on parameter " + al_str(i)) : ((!(al_equal(ki, "fix") || al_equal(ki, "val"))) ? (name + ": invalid borrowed-span pointer parameter " + al_str(i) + " (expected boxed fix/val, got " + ki + ")") : null)));
          if ((err === null)) {
            return st;
          } else {
            return cons(err, tail(st));
          }
        } else if ((pairp(oi) && al_eq(head(oi), sym("span")))) {
          const cap = nth(2n, oi);
          const ki = (((i >= 0n) && (i < n)) ? al_at(kv, i) : "");
          const kc = (((cap >= 0n) && (cap < n)) ? al_at(kv, cap) : "");
          const err = (((i < 0n) || (i >= n)) ? (name + ": invalid borrowed-span pointer index " + al_str(i) + " out of range (arity " + al_str(n) + ")") : (((cap < 0n) || (cap >= n)) ? (name + ": invalid borrowed-span capacity index " + al_str(cap) + " out of range (arity " + al_str(n) + ")") : ((cap === i) ? (name + ": invalid borrowed-span self-capacity on parameter " + al_str(i)) : (tail(st).has(cap) ? (name + ": duplicate borrowed-span capacity parameter " + al_str(cap)) : ((ovr.has(cap) || iset.has(cap)) ? (name + ": invalid borrowed-span capacity parameter " + al_str(cap) + " is secret or overridden") : ((!(al_equal(ki, "fix") || al_equal(ki, "val"))) ? (name + ": invalid borrowed-span pointer parameter " + al_str(i) + " (expected boxed fix/val, got " + ki + ")") : ((!(al_equal(kc, "fix"))) ? (name + ": invalid borrowed-span capacity parameter " + al_str(cap) + " (expected boxed fixnum, got " + kc + ")") : null)))))));
          if ((err === null)) {
            return cons(null, mapPut(tail(st), cap, true));
          } else {
            return cons(err, tail(st));
          }
        } else {
          return st;
        }
      }
    }),
    cons(null, new Map()),
    mapKeys(ovr)
  ));
}

/**
 * Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
 * every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
 */
/** @param {boolean} keepPtr */
function xctAndRaw(a, b, keepPtr) {
  const hz = al_or(xctHz(a), () => xctHz(b));
  const nfx = al_or((al_truthy(xctNn(a)) ? xctFx(a) : null), () => (al_truthy(xctNn(b)) ? xctFx(b) : null));
  const rs0 = xctRsUnion(xctMemRs(a), xctMemRs(b));
  const rs = (((rs0 === null) || al_truthy(keepPtr)) ? rs0 : xctRsAddUnk(rs0));
  const r = xctMk(
    al_or(xctS(a), () => xctS(b)),
    (xctKz(a) | xctKz(b)),
    (xctKo(a) & xctKo(b)),
    hz,
    (al_truthy(hz) ? hz : (al_truthy(nfx) ? nfx : (al_truthy(xctFx(a)) ? xctFx(b) : null))),
    rs,
    null
  );
  const r1 = ((al_truthy(xctNn(a)) || al_truthy(xctNn(b))) ? xctWithNn(r) : r);
  const ua = (
    (al_truthy(xctNn(a)) && al_truthy(xctScalarP(a)) && al_truthy(xctScalarP(b)))
      ? xctUub(a)
      : null
  );
  const ub = (
    (al_truthy(xctNn(b)) && al_truthy(xctScalarP(a)) && al_truthy(xctScalarP(b)))
      ? xctUub(b)
      : null
  );
  const u = ((numberp(ua) && numberp(ub)) ? ((ua < ub) ? ua : ub) : (numberp(ua) ? ua : (numberp(ub) ? ub : null)));
  if ((numberp(u) && (!al_truthy(xctKnownP(r1))))) {
    return mapPut(r1, 12n, u);
  } else {
    return r1;
  }
}

/** Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set). */
/** @param {readonly unknown[]} avs */
function xctDataUnattr(avs) {
  const r = xctData(avs);
  const rs = xctRs(r);
  if ((rs === null)) {
    return r;
  } else {
    return xctWithRs(r, xctRsAddUnk(rs), null);
  }
}

/** Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`. */
function xcbGptrAv(lbl) {
  const p = xctPtrAv(("g:" + al_str(lbl)), "obj");
  if ((stringp(lbl) && al_truthy(xavStrStartsWithP(lbl, "xstr_")))) {
    return xctWithPo(p, 0n);
  } else {
    return p;
  }
}

/** True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`. */
/** @returns {boolean} */
function xctHconstStrP(x, cls) {
  return (
    (pairp(x) && al_equal(xavAirId(head(x)), "str"))
      ? true
      : (
        pairp(x)
          ? (
            al_equal(xavAirId(head(x)), "data")
              ? (
                pairp(cls)
                  ? xavListAnyP(
                    ((cl) => {
                      return (
                        pairp(cl)
                          ? (al_equal(xavAirId(head(cl)), "facts") ? xctFactsKindP(tail(cl), "string") : null)
                          : null
                      );
                    }),
                    cls
                  )
                  : null
              )
              : null
          )
          : null
      )
  );
}

/** Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions. */
// local
/** @param {XaiStrList} kinds @param {XctAmap} iset @param {XctAmap} ovr */
function xctSpanBindMaps(kinds, iset, ovr) {
  const kv = (pairp(kinds) ? vec(...kinds) : []);
  const n = al_len(kv);
  return al_map_fold(((st, i, oi) => {
    if ((pairp(oi) && al_eq(head(oi), sym("span")))) {
      const cap = nth(2n, oi);
      const ki = (((i >= 0n) && (i < n)) ? al_at(kv, i) : "");
      const kc = (((cap >= 0n) && (cap < n)) ? al_at(kv, cap) : "");
      const ok = (
        (al_equal(ki, "fix") || al_equal(ki, "val")) &&
        (al_equal(kc, "fix") && (al_bool((!ovr.has(cap))) && al_bool((!iset.has(cap)))))
      );
      if (al_truthy(ok)) {
        return [mapPut(al_at(st, 0n), i, true), mapPut(al_at(st, 1n), cap, ("arg" + al_str(i))), al_at(st, 2n)];
      } else {
        return st;
      }
    } else if ((pairp(oi) && al_eq(head(oi), sym("fspan")))) {
      const sz = nth(2n, oi);
      const ki = (((i >= 0n) && (i < n)) ? al_at(kv, i) : "");
      if (((al_equal(ki, "fix") || al_equal(ki, "val")) &&
        al_truthy(fixnump(sz)) &&
        (sz > 0n) &&
        (sz <= 1073741824n))) {
        return [al_at(st, 0n), al_at(st, 1n), mapPut(al_at(st, 2n), i, sz)];
      } else {
        return st;
      }
    } else {
      return st;
    }
  }), [new Map(), new Map(), new Map()], ovr);
}

/** Extract concrete AIR parameter fact kind ("fix", or K from `(kind K)`), or "" when absent. */
// local
/** @returns {string} */
function xctParamFactKind(fs) {
  if ((!pairp(fs))) {
    return "";
  } else if (al_truthy(xctFactsHasP(fs, "fix"))) {
    return "fix";
  } else {
    return xavListFold(
      ((acc, f) => {
        if (((al_len(acc) === 0n) && pairp(f) && al_equal(xavAirId(head(f)), "kind") && pairp(tail(f)))) {
          const k = xavAirId(nth(1n, f));
          if (stringp(k)) {
            return k;
          } else {
            return "";
          }
        } else {
          return acc;
        }
      }),
      "",
      fs
    );
  }
}

/** Extract integer immediate `K` from AIR operand `(i K)`, or -1 when absent. */
// local
/** @returns {bigint} */
function xctImmIVal(op) {
  if ((pairp(op) &&
    al_equal(xavAirId(head(op)), "i") &&
    pairp(tail(op)) &&
    al_truthy(fixnump(nth(1n, op))))) {
    return nth(1n, op);
  } else {
    return -1n;
  }
}

/** Extract `(var-name . imm-K)` from binary `(op a (i K))` or `(op (i K) a)` operand list, or nil. */
// local
function xctBinVarImm(args) {
  if ((!(pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null)))) {
    return null;
  } else {
    const a = nth(0n, args);
    const b = nth(1n, args);
    if ((symbolp(a) && (xctImmIVal(b) >= 0n))) {
      return cons(al_str(a), xctImmIVal(b));
    } else if ((symbolp(b) && (xctImmIVal(a) >= 0n))) {
      return cons(al_str(b), xctImmIVal(a));
    } else {
      return null;
    }
  }
}

/**
 * Match an entry-dominator tag/header trap condition `cond-nm` against SSA `defs` and param aliases `pals`:
 * returns `(list param-name tag-or--1 hdr-or--1)` or nil.
 */
// local
/** @param {string} condNm @param {string} wantOp @param {XctAmap} defs @param {XctAmap} pals */
function xctMatchGuardCond(condNm, wantOp, defs, pals) {
  const ci = (defs.get(condNm) ?? null);
  if ((!(pairp(ci) && al_equal(nth(1n, ci), wantOp)))) {
    return null;
  } else {
    const vi = xctBinVarImm(nth(2n, ci));
    if ((vi === null)) {
      return null;
    } else {
      const ai = (defs.get(head(vi)) ?? null);
      const k = tail(vi);
      if ((!(pairp(ai) && al_equal(nth(1n, ai), "l.and")))) {
        return null;
      } else {
        const mi = xctBinVarImm(nth(2n, ai));
        if ((mi === null)) {
          return null;
        } else if (((tail(mi) === 7n) && (k >= 0n) && (k <= 7n))) {
          const bi = (defs.get(head(mi)) ?? null);
          if ((pairp(bi) &&
            al_equal(nth(1n, bi), "l.val.bits") &&
            pairp(nth(2n, bi)) &&
            symbolp(head(nth(2n, bi))))) {
            const pn = (pals.get(al_str(head(nth(2n, bi)))) ?? null);
            if (stringp(pn)) {
              return [pn, k, -1n];
            } else {
              return null;
            }
          } else {
            return null;
          }
        } else if (((tail(mi) === 248n) && (k >= 0n) && (k <= 255n))) {
          const li = (defs.get(head(mi)) ?? null);
          if ((pairp(li) &&
            al_equal(nth(1n, li), "l.load") &&
            (xavListLen(nth(2n, li)) >= 3n) &&
            symbolp(nth(1n, nth(2n, li))) &&
            al_equal(nth(2n, nth(2n, li)), [sym("i"), -5n]))) {
            const pn = (pals.get(al_str(nth(1n, nth(2n, li)))) ?? null);
            if (stringp(pn)) {
              return [pn, 5n, k];
            } else {
              return null;
            }
          } else {
            return null;
          }
        } else {
          return null;
        }
      }
    }
  }
}

/** True when block `bname` in `bmap` terminates unconditionally in `(trap ...)` or `(unreachable)` (noreturn error block). */
// local
/** @param {XaiCfgMap} bmap @param {string} bname @returns {boolean} */
function xctGuardTrapBlkP(bmap, bname) {
  const b = (bmap.get(bname) ?? null);
  return (
    al_bool((!(b === null))) &&
    (
      pairp(al_at(b, 3n)) &&
      (al_equal(nth(1n, al_at(b, 3n)), "trap") || al_equal(nth(1n, al_at(b, 3n)), "unreachable"))
    )
  );
}

/** Block target name of a `br`/`jump` arm operand (`blk` or `(blk args...)`). */
// local
/** @returns {string} */
function xctGuardArmName(x) {
  const s = xavAirId((pairp(x) ? head(x) : x));
  if (stringp(s)) {
    return s;
  } else {
    return "";
  }
}

/** Block argument list carried by a `br`/`jump` arm operand (`(blk args...)` -> `args`, bare `blk` -> `nil`). */
// local
/** @returns {readonly unknown[]} */
function xctGuardArmArgs(x) {
  if (pairp(x)) {
    return tail(x);
  } else {
    return null;
  }
}

/** Bind parallel target block arguments `jargs` onto block `tnm` parameters in `pals` (clearing overwritten non-aliases). */
// local
/** @param {XaiCfgMap} bmap @param {string} tnm @param {readonly unknown[]} jargs @param {XctAmap} pals @returns {XctAmap} */
function xctGuardEdgePals(bmap, tnm, jargs, pals) {
  const tb = (bmap.get(tnm) ?? null);
  if (((!(tb === null)) && (xavListLen(al_at(tb, 1n)) === xavListLen(jargs)))) {
    return xctGuardBindJargs(al_at(tb, 1n), jargs, pals, pals);
  } else {
    return pals;
  }
}

/** Walk straight-line entry-dominator trap guards in parsed AIR-L function `pf` (O(|blocks|) bounded by `vis`, no arbitrary cap). */
// local
/** @param {XaiCfgMap} bmap @param {string} bnm @param {XctAmap} defs @param {XctAmap} pals @param {XctAmap} vis @param {XctAmap} eg @returns {XctAmap} */
function xctEntryGuardsWalk(bmap, bnm, defs, pals, vis, eg) {
  const b = (vis.has(bnm) ? null : (bmap.get(bnm) ?? null));
  if ((b === null)) {
    return eg;
  } else {
    const vis1 = mapPut(vis, bnm, true);
    const dp = xavListFold(
      ((st, ins) => {
        const ds = nth(0n, ins);
        const op = nth(1n, ins);
        const as = nth(2n, ins);
        const dn = ((pairp(ds) && pairp(head(ds))) ? head(head(ds)) : null);
        const d1 = (stringp(dn) ? mapPut(head(st), dn, ins) : head(st));
        const p1 = (
          (stringp(dn) &&
            pairp(as) &&
            symbolp(head(as)) &&
            (al_equal(op, "h.refine") ||
              al_equal(op, "l.copy") ||
              al_equal(op, "h.copy") ||
              al_equal(op, "l.mov")))
            ? (() => {
              const pn = (tail(st).get(al_str(head(as))) ?? null);
              if (stringp(pn)) {
                return mapPut(tail(st), dn, pn);
              } else {
                return tail(st);
              }
            })()
            : tail(st)
        );
        return cons(d1, p1);
      }),
      cons(defs, pals),
      al_at(b, 2n)
    );
    const d1 = head(dp);
    const p1 = tail(dp);
    const tm = al_at(b, 3n);
    const top = nth(1n, tm);
    const tas = nth(2n, tm);
    if ((al_equal(top, "jump") && pairp(tas))) {
      const tnm = xctGuardArmName(head(tas));
      const jargs = (pairp(head(tas)) ? tail(head(tas)) : tail(tas));
      return xctEntryGuardsWalk(bmap, tnm, d1, xctGuardEdgePals(bmap, tnm, jargs, p1), vis1, eg);
    } else if ((al_equal(top, "br") && (xavListLen(tas) >= 3n) && symbolp(nth(0n, tas)))) {
      const cn = al_str(nth(0n, tas));
      const tArm = nth(1n, tas);
      const fArm = nth(2n, tas);
      const tNm = xctGuardArmName(tArm);
      const fNm = xctGuardArmName(fArm);
      const tTr = xctGuardTrapBlkP(bmap, tNm);
      const fTr = xctGuardTrapBlkP(bmap, fNm);
      if ((al_truthy(fTr) && (!al_truthy(tTr)))) {
        const g = xctMatchGuardCond(cn, "l.eq", d1, p1);
        return xctEntryGuardsWalk(bmap, tNm, d1, xctGuardEdgePals(bmap, tNm, xctGuardArmArgs(tArm), p1), vis1, xctGuardRec(eg, g));
      } else if ((al_truthy(tTr) && (!al_truthy(fTr)))) {
        const g = xctMatchGuardCond(cn, "l.ne", d1, p1);
        return xctEntryGuardsWalk(bmap, fNm, d1, xctGuardEdgePals(bmap, fNm, xctGuardArmArgs(fArm), p1), vis1, xctGuardRec(eg, g));
      } else {
        return eg;
      }
    } else {
      return eg;
    }
  }
}

/** Parallel bind of edge arguments `jargs` onto target block parameter aliases in `acc`, reading original aliases from `p0`. */
/** @param {readonly unknown[]} bps @param {readonly unknown[]} jargs @param {XctAmap} p0 @param {XctAmap} acc @returns {XctAmap} */
function xctGuardBindJargs(bps, jargs, p0, acc) {
  if (((bps === null) || (jargs === null))) {
    return acc;
  } else {
    const bp = head(bps);
    const a = head(jargs);
    const anm = (symbolp(a) ? al_str(a) : null);
    return xctGuardBindJargs(tail(bps), tail(jargs), p0, ((stringp(anm) && p0.has(anm)) ? mapPut(acc, bp, (p0.get(anm) ?? null)) : mapDel(acc, bp)));
  }
}

/** Record matched guard `(param-name tag hdr)` into `eg` map `param-name -> (tag . hdr)`. */
// local
/** @param {XctAmap} eg @returns {XctAmap} */
function xctGuardRec(eg, g) {
  if ((g === null)) {
    return eg;
  } else {
    const pn = nth(0n, g);
    const tg = nth(1n, g);
    const hd = nth(2n, g);
    const old = al_map_get_or(eg, pn, cons(-1n, -1n));
    return mapPut(eg, pn, cons(((tg >= 0n) ? tg : head(old)), ((hd >= 0n) ? hd : tail(old))));
  }
}

/** Extract parameter identifier from either a typed formal `(name ty ...)` or bare symbol `name`. */
// local
/** @returns {(string | null)} */
function xctFormalName(fp) {
  const nm = (pairp(fp) ? xavAirId(head(fp)) : xavAirId(fp));
  if (stringp(nm)) {
    return nm;
  } else {
    return null;
  }
}

/** Pass 1 of entry parameter seeding: map every function formal `fn-p[i] -> fn-p[i]` (handling bare-symbol formals). */
// local
/** @param {readonly unknown[]} fps @param {XctAmap} acc @returns {XctAmap} */
function xctGuardSeedFps(fps, acc) {
  if ((fps === null)) {
    return acc;
  } else {
    const fnm = xctFormalName(head(fps));
    return xctGuardSeedFps(tail(fps), (stringp(fnm) ? mapPut(acc, fnm, fnm) : acc));
  }
}

/** Pass 2 of entry parameter seeding: overlay positional entry-block aliases `blk-p[i] -> fn-p[i]` without swapped-name clobber. */
// local
/** @param {readonly unknown[]} fps @param {readonly unknown[]} eps @param {XctAmap} acc @returns {XctAmap} */
function xctGuardSeedEps(fps, eps, acc) {
  if (((fps === null) || (eps === null))) {
    return acc;
  } else {
    const fnm = xctFormalName(head(fps));
    const ep = head(eps);
    const enm = (stringp(ep) ? ep : xctFormalName(ep));
    return xctGuardSeedEps(tail(fps), tail(eps), ((stringp(fnm) && stringp(enm)) ? mapPut(acc, enm, fnm) : acc));
  }
}

/** Collect straight-line entry-dominator type guards (`param-name -> (tag . hdr)`) of AIR-L function form `f`. */
/** @returns {XctAmap} */
function xctEntryGuards(f) {
  const pf = xctParseFunc(f);
  if ((stringp(pf) || (al_at(pf, 2n) === null))) {
    return new Map();
  } else {
    const eb = head(al_at(pf, 2n));
    const fps = nth(2n, f);
    const pals = xctGuardSeedEps(fps, al_at(eb, 1n), xctGuardSeedFps(fps, new Map()));
    return xctEntryGuardsWalk(al_at(pf, 3n), al_at(eb, 0n), new Map(), pals, new Map(), new Map());
  }
}

/** Human-readable label of an override spec entry `oi`. */
// local
/** @returns {string} */
function xctSpecLabel(oi) {
  if (al_equal(oi, "str")) {
    return "s (str)";
  } else if (al_equal(oi, "i64vec")) {
    return "v (i64-vec)";
  } else if (al_equal(oi, "i64fix")) {
    return "n (i64-vec fixnum)";
  } else if (al_equal(oi, "fix")) {
    return "x (fixnum)";
  } else if (al_equal(oi, "rawbuf-s")) {
    return "p (rawbuf)";
  } else if (al_equal(oi, "rawbuf-p")) {
    return "P (rawbuf)";
  } else if ((pairp(oi) && al_eq(head(oi), sym("span")))) {
    return ((al_equal(nth(1n, oi), "rawbuf-s") ? "p=" : "P=") + al_str(nth(2n, oi)));
  } else if ((pairp(oi) && al_eq(head(oi), sym("fspan")))) {
    return ((al_equal(nth(1n, oi), "rawbuf-s") ? "p@" : "P@") + al_str(nth(2n, oi)));
  } else if ((pairp(oi) && al_eq(head(oi), sym("c")))) {
    return "c[...] (C struct)";
  } else if ((pairp(oi) && al_eq(head(oi), true))) {
    return "r[...] (raw struct)";
  } else if (pairp(oi)) {
    return "[...] (boxed struct)";
  } else {
    return al_str(oi);
  }
}

/** Validate one override entry `oi` on parameter `#i` (`pnm`, AIR type `pty`, fact `fkind`, entry guard `(gtag . ghdr)`). */
// local
/** @param {string} name @param {bigint} i @param {string} pnm @param {string} pty @param {string} fkind @param {bigint} gtag @param {bigint} ghdr @returns {(string | null)} */
function xctSpecOneErr(name, i, pnm, pty, fkind, gtag, ghdr, oi) {
  const pfx = (name + ": incompatible --ct-check spec '" + xctSpecLabel(oi) + "' on parameter #" + al_str(i) + " (" + pnm + "): ");
  const rawPtrP = (al_equal(pty, "ptr") || al_equal(pty, "i64"));
  const valP = al_equal(pty, "val");
  const tvecFactP = (al_equal(fkind, "i64-vec") || (al_equal(fkind, "i32-vec") || al_equal(fkind, "u8-vec")));
  const tvecHdrP = (al_bool((ghdr === 136n)) || (al_bool((ghdr === 184n)) || al_bool((ghdr === 248n))));
  if (al_equal(oi, "str")) {
    if ((!al_truthy(valP))) {
      return (pfx + "unboxed " + pty + " parameter cannot hold a tagged string");
    } else if (((al_len(fkind) > 0n) && (!(al_equal(fkind, "string"))))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not string");
    } else if (((gtag >= 0n) && (!(gtag === 2n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not string (tag 2)");
    } else {
      return null;
    }
  } else if ((al_equal(oi, "i64vec") || al_equal(oi, "i64fix"))) {
    if ((!al_truthy(valP))) {
      return (pfx + "unboxed " + pty + " parameter cannot hold a tagged typed vector");
    } else if (((al_len(fkind) > 0n) && (!al_truthy(tvecFactP)))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not i64-vec/i32-vec/u8-vec");
    } else if (((gtag >= 0n) && (!(gtag === 5n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not typed vector (tag 5)");
    } else if (((ghdr >= 0n) && (!al_truthy(tvecHdrP)))) {
      return (pfx + "entry guard requires header " + al_str(ghdr) + ", not i64-vec/i32-vec/u8-vec");
    } else {
      return null;
    }
  } else if (al_equal(oi, "fix")) {
    if ((!al_truthy(valP))) {
      return (pfx + "unboxed " + pty + " parameter cannot use tagged fixnum suffix x (omit suffix for raw scalar)");
    } else if (((al_len(fkind) > 0n) && (!(al_equal(fkind, "fix"))))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not fix");
    } else if (((gtag >= 0n) && (!(gtag === 0n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not fixnum (tag 0)");
    } else {
      return null;
    }
  } else if ((al_equal(oi, "rawbuf-s") ||
    al_equal(oi, "rawbuf-p") ||
    (pairp(oi) &&
      (al_eq(head(oi), sym("c")) || al_eq(head(oi), sym("span")) || al_eq(head(oi), sym("fspan")))))) {
    if (((!al_truthy(valP)) && (!al_truthy(rawPtrP)))) {
      return (pfx + "unboxed " + pty + " parameter cannot hold a raw buffer/C-struct pointer");
    } else if ((al_truthy(valP) && (al_len(fkind) > 0n) && (!(al_equal(fkind, "fix"))))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not fix");
    } else if ((al_truthy(valP) && (gtag >= 0n) && (!(gtag === 0n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not fixnum (tag 0)");
    } else {
      return null;
    }
  } else if ((pairp(oi) && al_eq(head(oi), true))) {
    if ((!al_truthy(valP))) {
      return (pfx + "unboxed " + pty + " parameter cannot hold a raw Alien struct");
    } else if (((al_len(fkind) > 0n) && (!(al_equal(fkind, "raw-i64-struct") || al_equal(fkind, "vec"))))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not raw-i64-struct/vec");
    } else if (((gtag >= 0n) && (!(gtag === 5n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not raw struct (tag 5)");
    } else if (((ghdr >= 0n) && (!(ghdr === 152n)))) {
      return (pfx + "entry guard requires header " + al_str(ghdr) + ", not raw-i64-struct (152)");
    } else {
      return null;
    }
  } else if (pairp(oi)) {
    if ((!al_truthy(valP))) {
      return (pfx + "unboxed " + pty + " parameter cannot hold a boxed Alien struct");
    } else if (((al_len(fkind) > 0n) && (!(al_equal(fkind, "vec"))))) {
      return (pfx + "AIR parameter fact is " + fkind + ", not vec (boxed struct)");
    } else if (((gtag >= 0n) && (!(gtag === 5n)))) {
      return (pfx + "entry guard requires tag " + al_str(gtag) + ", not boxed struct (tag 5)");
    } else if (((ghdr >= 0n) && (!(ghdr === 104n)))) {
      return (pfx + "entry guard requires header " + al_str(ghdr) + ", not boxed struct (104)");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Fail-closed validation of all explicit parameter kind overrides `ovr` against AIR-L function form `f`
 * (checking unboxed AIR parameter types, AIR `(fix)`/`(kind K)` facts, and straight-line entry-dominator trap guards).
 * Iterates `ovr` in sorted parameter-index order so diagnostics are independent of HAMT hash layout.
 */
/** @param {string} name @param {XctAmap} ovr @returns {(string | null)} */
function xctSpecCompatErr(name, f, ovr) {
  if (((f === null) || (al_len(ovr) === 0n))) {
    return null;
  } else {
    const ps = nth(2n, f);
    const pv = (pairp(ps) ? vec(...ps) : []);
    const n = al_len(pv);
    const eg = xctEntryGuards(f);
    return xavListFold(
      ((err, i) => {
        if ((!(err === null))) {
          return err;
        } else if (((i < 0n) || (i >= n))) {
          return (name + ": secret parameter index " + al_str(i) + " out of range (arity " + al_str(n) + ")");
        } else {
          const p = al_at(pv, i);
          const pnm0 = xctFormalName(p);
          const pnm = (stringp(pnm0) ? pnm0 : ("#" + al_str(i)));
          const pty = ((pairp(p) && pairp(tail(p))) ? xavAirTypeStr(nth(1n, p)) : "val");
          const fs = ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) ? nth(2n, p) : null);
          const fkind = xctParamFactKind(fs);
          const g = al_map_get_or(eg, pnm, cons(-1n, -1n));
          return xctSpecOneErr(name, i, pnm, pty, fkind, head(g), tail(g), (ovr.get(i) ?? null));
        }
      }),
      null,
      mapKeys(ovr)
    );
  }
}

/**
 * Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
 * and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
 * Records `"kspec" t` whenever any explicit kind override is active so trap-only non-returning runs fail closed.
 */
/** @param {XaiCfgMap} c @param {XaiStrList} kinds @param {bigint} i @param {readonly unknown[]} idxs @param {XctAmap} ovr @param {readonly unknown[]} acc */
function xctEntryArgsZc(c, kinds, i, idxs, ovr, prevId, acc) {
  const iset = xctIdxSet(idxs);
  const bm = ((prevId === null) ? xctSpanBindMaps(kinds, iset, ovr) : prevId);
  const c0 = ((al_len(ovr) > 0n) ? mapPut(c, "kspec", true) : c);
  return xctEntryArgsZcLoop(c0, kinds, i, iset, ovr, al_at(bm, 0n), al_at(bm, 1n), al_at(bm, 2n), acc);
}

/**
 * Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings in O(P).
 * Guards tagged `"fix"` override against unboxed `"raw"` parameters (defense in depth: never stamp `kz=7` on raw scalars).
 */
// local
/** @param {XaiCfgMap} c @param {XaiStrList} kinds @param {bigint} i @param {XctAmap} iset @param {XctAmap} ovr @param {XctAmap} pok @param {XctAmap} c2p @param {XctAmap} fpok @param {readonly unknown[]} acc */
function xctEntryArgsZcLoop(c, kinds, i, iset, ovr, pok, c2p, fpok, acc) {
  if ((kinds === null)) {
    return [c, reverse(acc)];
  } else {
    const ki = head(kinds);
    const oi = (ovr.get(i) ?? null);
    const spanP = (pairp(oi) && al_eq(head(oi), sym("span")));
    const fspanP = (pairp(oi) && al_eq(head(oi), sym("fspan")));
    const k = ((al_truthy(spanP) || al_truthy(fspanP)) ? nth(1n, oi) : ((oi === null) ? ki : ((al_equal(oi, "fix") && al_equal(ki, "raw")) ? "raw" : oi)));
    const sec = al_bool(iset.has(i));
    const [c2, av0] = xctEntryArg(c, k, i, sec);
    const av = ((al_truthy(spanP) && pok.has(i)) ? mapPut(av0, 13n, ("p:arg" + al_str(i))) : ((al_truthy(fspanP) && fpok.has(i)) ? mapPut(av0, 13n, ("ctx:arg" + al_str(i) + ":" + al_str((fpok.get(i) ?? null)))) : (c2p.has(i) ? mapPut(av0, 13n, ("c:" + (c2p.get(i) ?? null))) : av0)));
    return xctEntryArgsZcLoop(c2, tail(kinds), al_wrap((i + 1n)), iset, ovr, pok, c2p, fpok, cons(av, acc));
  }
}

/** Pop one SCC rooted at `u` from Tarjan stack `tstk`, clearing `onstk` (`arr[2*n + x]`) in place, then tail-resuming `xct-tarjan-run`. */
// local
/** @param {bigint} u @param {bigint} i @param {bigint} n @param {readonly unknown[]} nbrs @param {readonly unknown[]} nmv @param {bigint[]} self @param {readonly unknown[]} rest @param {bigint[]} arr @param {bigint} tmr @param {readonly unknown[]} tstk @param {XctAmap} rec @param {readonly unknown[]} comp @param {bigint} cnt @unique arr: !i64-vec @returns {XctAmap} */
function xctTarjanPop(u, i, n, nbrs, nmv, self, rest, arr, tmr, tstk, rec, comp, cnt) {
  const x = head(tstk);
  const ts1 = tail(tstk);
  const a1 = i64VecSet(arr, al_wrap((al_wrap((2n * n)) + x)), 0n); // !unique
  const c1 = cons(x, comp);
  const n1 = al_wrap((cnt + 1n));
  if ((x === u)) {
    const rec1 = (
      ((n1 > 1n) || (al_at(self, u) === 1n))
        ? xavListFold(
          ((m, id) => {
            return mapPut(m, al_at(nmv, id), true);
          }),
          rec,
          c1
        )
        : rec
    );
    return xctTarjanRun(i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec1);
  } else {
    return xctTarjanPop(u, i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec, c1, n1);
  }
}

/** Iterative Tarjan SCC over explicit DFS stack `cstk` using one affine `!i64-vec` (`[0..n)=disc`, `[n..2n)=low`, `[2n..3n)=onstk`), strict O(F + E). */
// local
/** @param {bigint} i @param {bigint} n @param {readonly unknown[]} nbrs @param {readonly unknown[]} nmv @param {bigint[]} self @param {readonly unknown[]} cstk @param {bigint[]} arr @param {bigint} tmr @param {readonly unknown[]} tstk @param {XctAmap} rec @unique arr: !i64-vec @returns {XctAmap} */
function xctTarjanRun(i, n, nbrs, nmv, self, cstk, arr, tmr, tstk, rec) {
  if ((cstk === null)) {
    if ((i >= n)) {
      return rec;
    } else if ((al_at(arr, i) >= 0n)) {
      return xctTarjanRun(al_wrap((i + 1n)), n, nbrs, nmv, self, null, arr, tmr, tstk, rec);
    } else {
      const a1 = i64VecSet(arr, i, tmr); // !unique
      const a2 = i64VecSet(a1, al_wrap((n + i)), tmr); // !unique
      const a3 = i64VecSet(a2, al_wrap((al_wrap((2n * n)) + i)), 1n); // !unique
      return xctTarjanRun(al_wrap((i + 1n)), n, nbrs, nmv, self, [cons(i, al_at(nbrs, i))], a3, al_wrap((tmr + 1n)), cons(i, tstk), rec);
    }
  } else {
    const top = head(cstk);
    const u = head(top);
    const rem = tail(top);
    const rest = tail(cstk);
    if (pairp(rem)) {
      const w = head(rem);
      const cstk1 = cons(cons(u, tail(rem)), rest);
      const dw = al_at(arr, w);
      if ((dw < 0n)) {
        const a1 = i64VecSet(arr, w, tmr); // !unique
        const a2 = i64VecSet(a1, al_wrap((n + w)), tmr); // !unique
        const a3 = i64VecSet(a2, al_wrap((al_wrap((2n * n)) + w)), 1n); // !unique
        return xctTarjanRun(i, n, nbrs, nmv, self, cons(cons(w, al_at(nbrs, w)), cstk1), a3, al_wrap((tmr + 1n)), cons(w, tstk), rec);
      } else if ((al_at(arr, al_wrap((al_wrap((2n * n)) + w))) === 1n)) {
        const lu = al_at(arr, al_wrap((n + u)));
        return xctTarjanRun(i, n, nbrs, nmv, self, cstk1, ((dw < lu) ? i64VecSet(arr, al_wrap((n + u)), dw) : arr), tmr, tstk, rec);
      } else {
        return xctTarjanRun(i, n, nbrs, nmv, self, cstk1, arr, tmr, tstk, rec);
      }
    } else {
      const lu = al_at(arr, al_wrap((n + u)));
      const du = al_at(arr, u);
      const a1 = (
        pairp(rest)
          ? (() => {
            const p = head(head(rest));
            const lp = al_at(arr, al_wrap((n + p)));
            if ((lu < lp)) {
              return i64VecSet(arr, al_wrap((n + p)), lu);
            } else {
              return arr;
            }
          })()
          : arr
      ); // !unique
      if ((lu === du)) {
        return xctTarjanPop(u, i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec, null, 0n);
      } else {
        return xctTarjanRun(i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec);
      }
    }
  }
}

/** Build dense integer adjacency vector and self-loop flags from call graph `adj` (`fn -> callee-set-map`) in O(F + E). */
// local
/** @param {bigint} i @param {bigint} n @param {readonly unknown[]} nmv @param {XctAmap} idM @param {XctAmap} adj @param {readonly unknown[]} nbrs @param {bigint[]} self @unique nbrs: (!vec any), self: !i64-vec @returns {[readonly unknown[], bigint[]]} */
function xctCgBuildDense(i, n, nmv, idM, adj, nbrs, self) {
  if ((i >= n)) {
    return [nbrs, self];
  } else {
    const cs = (adj.get(al_at(nmv, i)) ?? null);
    const st = (
      mapp(cs)
        ? al_map_fold(((acc, c, _v) => {
          if (idM.has(c)) {
            const ci = (idM.get(c) ?? null);
            if ((ci === i)) {
              return cons(head(acc), true);
            } else {
              return cons(cons(ci, head(acc)), tail(acc));
            }
          } else {
            return acc;
          }
        }), cons(null, null), cs)
        : cons(null, null)
    );
    return xctCgBuildDense(al_wrap((i + 1n)), n, nmv, idM, adj, vecSet(nbrs, i, head(st)), (al_truthy(tail(st)) ? i64VecSet(self, i, 1n) : self));
  }
}

/** Return the set of functions in call graph `adj` (`fn -> callee-set-map`) lying on any directed cycle (`u ->+ u`) in O(F + E). */
// local
/** @param {XctAmap} adj @returns {XctAmap} */
function xctCgRecFns(adj) {
  const n = al_len(adj);
  if ((n === 0n)) {
    return new Map();
  } else {
    const st = al_map_fold(((acc, u, _cs) => {
      const k = al_at(acc, 0n);
      return [al_wrap((k + 1n)), mapPut(al_at(acc, 1n), u, k), cons(u, al_at(acc, 2n))];
    }), [0n, new Map(), null], adj);
    const idM = al_at(st, 1n);
    const nmv = vec(...(reverse(al_at(st, 2n))));
    const [nbrs, self] = xctCgBuildDense(0n, n, nmv, idM, adj, new Array(al_idx(n)).fill(null), new Array(al_idx(n)).fill(0n));
    return xctTarjanRun(0n, n, nbrs, nmv, self, null, new Array(al_idx(al_wrap((3n * n)))).fill(-1n), 0n, null, new Map());
  }
}

/** Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` in O(F + E). */
/** @param {XaiCfgMap} fns @param {boolean} rtMode @returns {XctAmap} */
function xctPrecomputeRecFns(fns, rtMode) {
  const adj = al_map_fold(((acc, fn, f) => {
    const bs = ((pairp(f) && (xavListLen(f) >= 4n)) ? tail(tail(tail(f))) : null);
    return mapPut(acc, fn, xctAirCgBlks(bs, fns, rtMode, new Map()));
  }), new Map(), fns);
  return xctCgRecFns(adj);
}

/** Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`. */
// local
/** @param {XaiCfgMap} fns @param {boolean} rtMode @param {XctAmap} seen @returns {XctAmap} */
function xctAirCgBlks(bs, fns, rtMode, seen) {
  if ((bs === null)) {
    return seen;
  } else {
    const b = head(bs);
    if ((pairp(b) && al_equal(xavAirId(head(b)), "block") && (xavListLen(b) >= 4n))) {
      return xctAirCgBlks(tail(bs), fns, rtMode, xctAirCgForms(tail(tail(tail(b))), fns, rtMode, seen));
    } else {
      return xctAirCgBlks(tail(bs), fns, rtMode, seen);
    }
  }
}

/** Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`. */
// local
/** @param {XaiCfgMap} fns @param {boolean} rtMode @param {XctAmap} seen @returns {XctAmap} */
function xctAirCgForms(forms, fns, rtMode, seen) {
  if ((!pairp(forms))) {
    return seen;
  } else {
    const fm = head(forms);
    if ((pairp(fm) && al_equal(xavAirId(head(fm)), "attrs"))) {
      return xctAirCgForms(tail(forms), fns, rtMode, seen);
    } else {
      const [ok, p, _err] = xavAirParseInst(fm);
      const op = (al_truthy(ok) ? nth(1n, p) : "");
      const args = (al_truthy(ok) ? nth(2n, p) : null);
      const callP = (
        al_truthy(ok)
          ? (
            al_equal(op, "call")
              ? true
              : (
                al_equal(op, "tailcall")
                  ? true
                  : (
                    al_equal(op, "call.u")
                      ? true
                      : (
                        al_equal(op, "tailcall.u")
                          ? true
                          : (al_truthy(rtMode) ? (al_equal(op, "call.rt") || al_equal(op, "tailcall.rt")) : null)
                      )
                  )
              )
          )
          : null
      );
      const tgt = ((al_truthy(callP) && pairp(args)) ? xctSymName(head(args)) : null);
      const seen2 = ((stringp(tgt) && fns.has(tgt)) ? mapPut(seen, tgt, true) : seen);
      return xctAirCgForms(tail(forms), fns, rtMode, seen2);
    }
  }
}

/** Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns` in O(F + E). */
/** @param {XaiCfgMap} mfns @param {boolean} a64P @returns {XctAmap} */
function xcbPrecomputeRecFns(mfns, a64P) {
  const adj = al_map_fold(((acc, lbl, ent) => {
    const insts = ((pairp(ent) && (xavListLen(ent) >= 5n)) ? nth(4n, ent) : null);
    return mapPut(acc, lbl, xcbMirCgInsts(insts, mfns, a64P, new Map()));
  }), new Map(), mfns);
  return xctCgRecFns(adj);
}

/** Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`. */
// local
/** @param {XaiCfgMap} mfns @param {boolean} a64P @param {XctAmap} seen @returns {XctAmap} */
function xcbMirCgInsts(insts, mfns, a64P, seen) {
  if ((!pairp(insts))) {
    return seen;
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : null);
    const al = (pairp(ins) ? xavListLen(ins) : 0n);
    const tgt = ((!pairp(ins)) ? null : (al_truthy(a64P) ? (((al_eq(op, sym("bl")) || al_eq(op, sym("b"))) && (al >= 2n)) ? nth(1n, ins) : (((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) && (al >= 3n)) ? nth(2n, ins) : (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (al >= 4n)) ? nth(3n, ins) : null))) : ((numberp(op) && ((op === 9n) || (op === 7n)) && (al >= 2n)) ? nth(1n, ins) : ((numberp(op) && ((op === 5n) || (op === 6n)) && (al >= 3n)) ? nth(2n, ins) : null))));
    const seen2 = ((stringp(tgt) && mfns.has(tgt)) ? mapPut(seen, tgt, true) : seen);
    return xcbMirCgInsts(tail(insts), mfns, a64P, seen2);
  }
}

/** Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent. */
/** @returns {(string | null)} */
function xcbMirAirTag(fe) {
  const ev = ((pairp(fe) && (xavListLen(fe) >= 7n)) ? nth(6n, fe) : null);
  if ((pairp(ev) && al_eq(head(ev), sym("ev")))) {
    return xavT2FindAirFnTag(ev);
  } else {
    return null;
  }
}

/** True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xcbDigitsP(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return (al_bool((c >= 48n)) && al_bool((c <= 57n)));
  })())) {
    return xcbDigitsP(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`. */
/** @param {string} lbl @returns {boolean} */
function xcbGenMirLblP(lbl) {
  return (
    (al_len(lbl) > 4n)
      ? (al_truthy(xavStrStartsWithP(lbl, "xfn_")) ? xcbDigitsP(lbl, 4n, al_len(lbl)) : null)
      : null
  );
}

/** True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name). */
/** @param {string} lbl @param {boolean} allInFns @returns {boolean} */
function xcbExactLblOkP(lbl, allInFns) {
  return (al_truthy(allInFns) ? allInFns : al_bool((!al_truthy(xcbGenMirLblP(lbl)))));
}

/**
 * Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
 * `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
 */
/** @param {XaiCfgMap} fns @param {XaiCfgMap} mnames @param {string} lbl */
function xcbMirAirFn(fns, mnames, byAir, fe, lbl) {
  const anm = xcbMirAirTag(fe);
  if (stringp(anm)) {
    if ((!fns.has(anm))) {
      return [null, (lbl + ": MIR air-fn tag '" + anm + "' names absent AIR-L function")];
    } else if (((!(byAir === null)) && (!(al_equal(anm, byAir))))) {
      return [null, (lbl + ": MIR air-fn tag '" + anm + "' disagrees with AIR function '" + byAir + "'")];
    } else {
      return [(fns.get(anm) ?? null), null];
    }
  } else if ((!(byAir === null))) {
    return [(fns.get(byAir) ?? null), null];
  } else {
    const mair = (mnames.get(lbl) ?? null);
    if ((stringp(mair) && fns.has(mair))) {
      return [(fns.get(mair) ?? null), null];
    } else {
      return [null, null];
    }
  }
}

/** Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none. */
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {string} l @param {string} byAir @param {boolean} allInFns @returns {bigint} */
function xcbMirBindPrio(mfns, mnames, l, byAir, allInFns) {
  const tag = xcbMirAirTag((mfns.get(l) ?? null));
  if (stringp(tag)) {
    if (al_equal(tag, byAir)) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((al_truthy(xcbExactLblOkP(l, allInFns)) &&
    al_equal(l, byAir) &&
    al_equal((mnames.get(l) ?? null), byAir))) {
    return 2n;
  } else if (al_equal((mnames.get(l) ?? null), byAir)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Return the byte index of the last `/` in `fn` in `O(L)` time, or `-1` when `fn` contains no `/`. */
// local
/** @param {string} fn @param {bigint} pos @param {bigint} last @returns {bigint} */
function xctAirLastSlash(fn, pos, last) {
  const k = stringFind(fn, "/", pos);
  if ((k < 0n)) {
    return last;
  } else {
    return xctAirLastSlash(fn, al_wrap((k + 1n)), k);
  }
}

/** Index the bare leaf name after the last `/` of `fn` into `smap` (`leaf -> list of matching full names`) in `O(L)`. */
// local
/** @param {string} fn @param {XctAmap} smap @returns {XctAmap} */
function xctAirIdxOne(fn, smap) {
  const k = xctAirLastSlash(fn, 0n, -1n);
  if ((k < 0n)) {
    return smap;
  } else {
    const leaf = al_sub(fn, al_wrap((k + 1n)), al_len(fn));
    return mapPut(smap, leaf, cons(fn, al_map_get_or(smap, leaf, null)));
  }
}

/** Build O(1) bare-leaf lookup index `leaf -> list of matching full names` across AIR-L function list `names` in `O(sum L)`. */
/** @param {readonly unknown[]} names @returns {XctAmap} */
function xctBuildAirIdx(names) {
  return xavListFold(
    ((m, fn) => {
      return xctAirIdxOne(fn, m);
    }),
    new Map(),
    names
  );
}

/**
 * Resolve requested AIR-L function `want` in O(1) for exact and bare-leaf names via `fns` + `aidx`, falling back to
 * `xct-resolve-name-ex` only when `want` itself contains `/` (or `aidx` is nil).
 */
/** @param {XaiCfgMap} fns @param {readonly unknown[]} names @param {string} want @param {boolean} exactP */
function xctResolveNameIdx(fns, names, aidx, want, exactP) {
  if (fns.has(want)) {
    return [want, null];
  } else if (al_truthy(exactP)) {
    return [null, ("function not found: " + want)];
  } else if ((mapp(aidx) && (stringFind(want, "/", 0n) < 0n))) {
    const hits = al_map_get_or(aidx, want, null);
    if ((hits === null)) {
      return [null, ("function not found: " + want)];
    } else if ((tail(hits) === null)) {
      return [head(hits), null];
    } else {
      return [null, ("ambiguous function name " + want + ": " + al_str(hits))];
    }
  } else {
    return xctResolveNameEx(names, want, null);
  }
}

/** Build O(1) MIR label resolution index `by-air -> (vec prio lbl tied)` once per dump in O(F). */
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {boolean} allInFns @returns {XctAmap} */
function xcbBuildMirIdx(mfns, mnames, labels, allInFns) {
  return xavListFold(
    ((acc, l) => {
      const tag = xcbMirAirTag((mfns.get(l) ?? null));
      const mn = (stringp(tag) ? tag : (mnames.get(l) ?? null));
      const p = (stringp(tag) ? 3n : ((stringp(mn) && al_truthy(xcbExactLblOkP(l, allInFns)) && al_equal(l, mn)) ? 2n : (stringp(mn) ? 1n : 0n)));
      if (((p === 0n) || (!stringp(mn)))) {
        return acc;
      } else {
        const old = (acc.get(mn) ?? null);
        if (((old === null) || (p > al_at(old, 0n)))) {
          return mapPut(acc, mn, [p, l, null]);
        } else if ((p === al_at(old, 0n))) {
          return mapPut(acc, mn, [p, al_at(old, 1n), true]);
        } else {
          return acc;
        }
      }
    }),
    new Map(),
    labels
  );
}

/** Resolve the unique highest-priority MIR label matching AIR name `by-air` using precomputed `midx` (O(1)) or fallback scan. */
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {string} byAir @param {boolean} allInFns */
function xcbResolveMirLbl(mfns, mnames, labels, midx, byAir, allInFns) {
  if (mapp(midx)) {
    const e = (midx.get(byAir) ?? null);
    if ((e === null)) {
      return [null, null];
    } else if (al_truthy(al_at(e, 2n))) {
      return [null, ("ambiguous MIR binding for AIR function " + byAir)];
    } else {
      return [al_at(e, 1n), null];
    }
  } else {
    return xcbResolveMirLblLoop(mfns, mnames, labels, byAir, allInFns, 0n, null, null);
  }
}

/** Pick the unique MIR label for `want`/`by-air` in O(1) via precomputed `midx` (`nil` falls back to scan). */
/** @param {XaiCfgMap} fns @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {string} want @param {boolean} exactP @param {boolean} allInFns */
function xcbPickMirLbl(fns, mfns, mnames, labels, midx, byAir, want, exactP, allInFns) {
  if ((!(byAir === null))) {
    const [rl, re] = xcbResolveMirLbl(mfns, mnames, labels, midx, byAir, allInFns);
    if ((!(re === null))) {
      return [null, re];
    } else if ((!(rl === null))) {
      return [rl, null];
    } else if (((!al_truthy(exactP)) && mfns.has(want))) {
      const anm = xcbMirAirTag((mfns.get(want) ?? null));
      if (stringp(anm)) {
        return [null, (
          (!fns.has(anm))
            ? (want + ": MIR air-fn tag '" + anm + "' names absent AIR-L function")
            : (want + ": MIR air-fn tag '" + anm + "' disagrees with AIR function '" + byAir + "'")
        )];
      } else {
        return [null, null];
      }
    } else {
      return [null, null];
    }
  } else if (((!al_truthy(exactP)) && mfns.has(want))) {
    return [want, null];
  } else {
    return [null, null];
  }
}

/** Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`. */
// local
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {string} byAir @param {boolean} allInFns @param {bigint} bp @param {boolean} tied */
function xcbResolveMirLblLoop(mfns, mnames, labels, byAir, allInFns, bp, bl, tied) {
  if ((labels === null)) {
    if (al_truthy(tied)) {
      return [null, ("ambiguous MIR binding for AIR function " + byAir)];
    } else {
      return [bl, null];
    }
  } else {
    const l = head(labels);
    const p = xcbMirBindPrio(mfns, mnames, l, byAir, allInFns);
    if ((p > bp)) {
      return xcbResolveMirLblLoop(mfns, mnames, tail(labels), byAir, allInFns, p, l, null);
    } else if (((p > 0n) && (p === bp))) {
      return xcbResolveMirLblLoop(mfns, mnames, tail(labels), byAir, allInFns, bp, bl, true);
    } else {
      return xcbResolveMirLblLoop(mfns, mnames, tail(labels), byAir, allInFns, bp, bl, tied);
    }
  }
}

/**
 * Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
 * `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
 */
// local
/** @param {readonly unknown[]} mir @param {readonly unknown[]} lnames @param {XaiCfgMap} fns @param {bigint} prevId @returns {boolean} */
function xcbMirPosOrderLoop(mir, lnames, fns, prevId) {
  if (((mir === null) && (lnames === null))) {
    return true;
  } else if (((mir === null) || (lnames === null))) {
    return null;
  } else {
    const e = head(mir);
    const tag = xcbMirAirTag(e);
    const lbl = (pairp(e) ? nth(0n, e) : null);
    if ((stringp(tag) && (!(al_equal(tag, head(lnames)))))) {
      return null;
    } else if (((tag === null) && stringp(lbl) && fns.has(lbl) && (!(al_equal(lbl, head(lnames)))))) {
      return null;
    } else if (((tag === null) && stringp(lbl) && al_truthy(xcbGenMirLblP(lbl)))) {
      const id = xcbDigits(al_sub(lbl, 4n, al_len(lbl)), 0n, 0n);
      if ((numberp(id) && (id > prevId))) {
        return xcbMirPosOrderLoop(tail(mir), tail(lnames), fns, id);
      } else {
        return null;
      }
    } else {
      return xcbMirPosOrderLoop(tail(mir), tail(lnames), fns, prevId);
    }
  }
}

/**
 * True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
 * its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
 */
/** @param {readonly unknown[]} mir @param {readonly unknown[]} lnames @param {XaiCfgMap} fns @returns {boolean} */
function xcbMirPosOrderOkP(mir, lnames, fns) {
  return xcbMirPosOrderLoop(mir, lnames, fns, -1n);
}

/** True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump). */
/** @param {readonly unknown[]} mir @param {XaiCfgMap} fns @returns {boolean} */
function xcbMirAllUntaggedInFnsP(mir, fns) {
  if ((mir === null)) {
    return true;
  } else if (al_truthy((() => {
    const e = head(mir);
    const lbl = (pairp(e) ? nth(0n, e) : null);
    return (al_bool((!stringp(lbl))) || (stringp(xcbMirAirTag(e)) || al_bool(fns.has(lbl))));
  })())) {
    return xcbMirAllUntaggedInFnsP(tail(mir), fns);
  } else {
    return null;
  }
}

/** True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`. */
/** @param {readonly unknown[]} mir @returns {boolean} */
function xcbMirHasUntaggedGenP(mir) {
  if ((mir === null)) {
    return null;
  } else if (al_truthy((() => {
    const e = head(mir);
    const lbl = (pairp(e) ? nth(0n, e) : null);
    return (stringp(lbl) ? ((xcbMirAirTag(e) === null) ? xcbGenMirLblP(lbl) : null) : null);
  })())) {
    return true;
  } else {
    return xcbMirHasUntaggedGenP(tail(mir));
  }
}

/**
 * Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
 * (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
 */
/** @param {XaiCfgMap} nm @param {string} lbl @param {XaiCfgMap} fns @param {readonly unknown[]} lnames @param {boolean} allInFns @returns {XaiCfgMap} */
function xcbMirPutName(nm, lbl, fe, fns, lnames, allInFns) {
  const tag = xcbMirAirTag(fe);
  if (stringp(tag)) {
    return mapPut(nm, lbl, tag);
  } else if ((al_truthy(allInFns) && fns.has(lbl) && (pairp(lnames) || (!al_truthy(xcbGenMirLblP(lbl)))))) {
    return mapPut(nm, lbl, lbl);
  } else if (pairp(lnames)) {
    return mapPut(nm, lbl, head(lnames));
  } else {
    return nm;
  }
}

/** True when function `fn` lies on a static or observed recursive call cycle (direct or mutual). */
/** @param {XaiCfgMap} c @param {string} fn @returns {boolean} */
function xctFnRecP(c, fn) {
  return al_bool((al_map_get_or(c, "rec-fns", new Map())).has(fn));
}

/** True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed). */
/** @param {XaiCfgMap} c @param {string} id @returns {boolean} */
function xctAllocaRecP(c, id) {
  const ow = ((al_map_get_or(c, "alown", new Map())).get(id) ?? null);
  return (stringp(ow) ? xctFnRecP(c, ow) : null);
}

/** If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`. */
/** @param {XaiCfgMap} c @param {string} fn @returns {XaiCfgMap} */
function xctRecMark(c, fn) {
  const stk = (c.get("act-stack") ?? null);
  if ((!(al_truthy(xavListAnyP(
    ((s) => {
      return al_equal(s, fn);
    }),
    stk
  ))))) {
    return c;
  } else {
    return xctRecMarkLoop(c, stk, fn);
  }
}

/** Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry. */
// local
/** @param {XaiCfgMap} c @param {readonly unknown[]} stk @param {string} stop @returns {XaiCfgMap} */
function xctRecMarkLoop(c, stk, stop) {
  if ((stk === null)) {
    return c;
  } else {
    const s = head(stk);
    const rf = al_map_get_or(c, "rec-fns", new Map());
    const c1 = (
      rf.has(s)
        ? c
        : mapPut(mapPut(c, "rec-fns", mapPut(rf, s, true)), "sver", al_wrap((al_map_get_or(c, "sver", 0n) + 1n)))
    );
    if (al_equal(s, stop)) {
      return c1;
    } else {
      return xctRecMarkLoop(c1, tail(stk), stop);
    }
  }
}

/**
 * Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
 * `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
 * Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
 */
/** @param {XaiCfgMap} c @param {string} dst @param {readonly unknown[]} args @returns {XaiCfgMap} */
function xctEvalAlloca(c, dst, args) {
  const n = (pairp(args) ? xctImm(head(args)) : null);
  const fn = (c.get("fn") ?? null);
  const site = (fn + "@al@" + dst);
  if (((n === null) || (n < 1n) || (n > 65536n))) {
    return xctViol(c, (xctWhere(c) + ": invalid l.alloca size (fail closed)"));
  } else {
    const c0 = xctRgPut(c, site, true, true, null, "obj");
    const c1 = (al_truthy(xctFnRecP(c0, fn)) ? xctFldKill(c0, site) : xctFldInit(c0, site, new Map()));
    const c2 = mapPut(mapPut(c1, "alsz", mapPut(al_map_get_or(c1, "alsz", new Map()), site, n)), "alown", mapPut(al_map_get_or(c1, "alown", new Map()), site, fn));
    const pfx = ("di:" + site + ":");
    const f1 = xavListFold(
      ((acc, k) => {
        if (al_truthy(xavStrStartsWithP(k, pfx))) {
          return mapDel(acc, k);
        } else {
          return acc;
        }
      }),
      (c2.get("facts") ?? null),
      mapKeys((c2.get("facts") ?? null))
    );
    return xctDef(
      mapPut(c2, "facts", f1),
      dst,
      xctWithPo(xctMk(null, 0n, 0n, null, null, mapPut(new Map(), site, true), null), 0n)
    );
  }
}

/** True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub. */
/** @returns {boolean} */
function xctRtHwLeafKindP(kind) {
  return (
    stringp(kind) &&
    (
      al_equal(kind, "hw-probe") ||
      (
        al_equal(kind, "zc-gcm-hw") ||
        (
          al_equal(kind, "zc-cc-hw") ||
          (
            al_equal(kind, "zc-cc-blk-hw") ||
            (al_equal(kind, "zc-cc-xor-hw") || al_equal(kind, "zc-shani"))
          )
        )
      )
    )
  );
}

/** Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`. */
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {boolean} indexed @param {bigint} w */
function xctAllocaAccessCheck(c, ids, base, indexed, idx, sc, disp, rawOrel, w) {
  const alsz = (c.get("alsz") ?? null);
  if (((alsz === null) ||
    (!(al_truthy(xavListAnyP(
      ((id) => {
        return al_bool(alsz.has(id));
      }),
      ids
    )))))) {
    return [null, null];
  } else if (((!al_truthy(fixnump(w))) || (w <= 0n) || (w > 65536n))) {
    return ["invalid access width on l.alloca region (fail closed)", true];
  } else {
    const po = xctPo(base);
    const d = (numberp(disp) ? disp : null);
    const exactOff = (((!al_truthy(indexed)) && numberp(rawOrel)) ? rawOrel : ((al_truthy(indexed) &&
      numberp(po) &&
      numberp(d) &&
      numberp(sc) &&
      (sc >= 0n) &&
      (sc <= 1024n) &&
      (!(idx === null)) &&
      al_truthy(xctKnownP(idx))) ? (() => {
      const k = xctKo(idx);
      const p1 = xcbFxAdd(po, d);
      if (((p1 === null) || (k < -67108864n) || (k > 67108864n))) {
        return null;
      } else {
        return xcbFxAdd(p1, al_wrap((k * sc)));
      }
    })() : null));
    const bndHi = ((!(exactOff === null)) ? null : (((!al_truthy(indexed)) && pairp(rawOrel) && numberp(tail(rawOrel)) && (head(rawOrel) >= 0n)) ? xcbFxAdd(tail(rawOrel), w) : ((al_truthy(indexed) &&
      numberp(xctPoLb(po)) &&
      numberp(xctPoUb(po)) &&
      numberp(d) &&
      numberp(sc) &&
      (sc >= 0n) &&
      (sc <= 1024n) &&
      (!(idx === null)) &&
      al_truthy(xctNn(idx)) &&
      numberp(xctMaxOf(idx)) &&
      (xctMaxOf(idx) <= 67108864n)) ? (() => {
      const lo1 = xcbFxAdd(xctPoLb(po), d);
      const hi1 = xcbFxAdd(xctPoUb(po), d);
      const sw = xcbFxAdd(al_wrap((xctMaxOf(idx) * sc)), w);
      if (((!(lo1 === null)) && (lo1 >= 0n) && (!(hi1 === null)) && (!(sw === null)))) {
        return xcbFxAdd(hi1, sw);
      } else {
        return null;
      }
    })() : null)));
    return xcbAllocaChkIds(alsz, ids, exactOff, bndHi, w, null, null);
  }
}

/** Exact set equality for `rs`, `ln`, or definite-init maps (`nil`, `'bot`, or `map -> t`) without `map-keys`. */
/** @returns {boolean} */
function xctSetEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if (((a === null) || (b === null) || al_eq(a, sym("bot")) || al_eq(b, sym("bot")))) {
    return null;
  } else if ((!(al_len(a) === al_len(b)))) {
    return null;
  } else {
    return al_map_fold(((ok, k, _v) => {
      return (al_truthy(ok) ? al_bool(b.has(k)) : null);
    }), true, a);
  }
}

/** Exact structural equality of two abstract values (direct O(1)/O(|rs|+|ln|) zero-alloc check). */
/** @returns {boolean} */
function xctSameP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if (((a === null) || (b === null))) {
    return null;
  } else {
    return (
      al_eq(al_bool((!(xctS(a) === null))), al_bool((!(xctS(b) === null))))
        ? (
          (xctKz(a) === xctKz(b))
            ? (
              (xctKo(a) === xctKo(b))
                ? (
                  al_eq(al_bool((!(xctHz(a) === null))), al_bool((!(xctHz(b) === null))))
                    ? (
                      al_eq(al_bool((!(xctFx(a) === null))), al_bool((!(xctFx(b) === null))))
                        ? (
                          al_eq(al_bool((!(xctNn(a) === null))), al_bool((!(xctNn(b) === null))))
                            ? (
                              al_eq(al_bool((!(xctSm(a) === null))), al_bool((!(xctSm(b) === null))))
                                ? (
                                  al_equal(xctSo(a), xctSo(b))
                                    ? (
                                      al_equal(xctPo(a), xctPo(b))
                                        ? (
                                          al_equal(xctLb(a), xctLb(b))
                                            ? (
                                              al_equal(xctUub(a), xctUub(b))
                                                ? (
                                                  al_equal(xctZct(a), xctZct(b))
                                                    ? (al_truthy(xctSetEqP(xctRs(a), xctRs(b))) ? xctSetEqP(xctLn(a), xctLn(b)) : null)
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

/** Push `,xct-ser(v)` for each abstract argument `v` in `avs` into `!strbuf` `sb` in O(N). */
// local
/** @param {readonly unknown[]} avs @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function xctSerListPush(avs, sb) {
  if ((avs === null)) {
    return strbufToStr(sb);
  } else {
    return xctSerListPush(tail(avs), strbufPushStrBang(strbufPushByteBang(sb, 44n), xctSer(head(avs))));
  }
}

/** Serialize an argument list into a context key suffix in O(N) via affine `!strbuf`. */
/** @param {readonly unknown[]} avs @returns {string} */
function xctSerList(avs) {
  if ((avs === null)) {
    return "";
  } else {
    return xctSerListPush(avs, strbufNew(128n));
  }
}

/** Exact structural equality of two Level B register/slot maps (zero serialization, zero `map-keys` sort). */
/** @param {XctAmap} a @param {XctAmap} b @returns {boolean} */
function xcbMapEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if ((!(al_len(a) === al_len(b)))) {
    return null;
  } else {
    return al_map_fold(((ok, k, va) => {
      return (
        al_truthy(ok)
          ? (
            b.has(k)
              ? (
                (al_equal(k, "di") || al_equal(k, "diz"))
                  ? xctSetEqP(va, (b.get(k) ?? null))
                  : xctSameP(va, (b.get(k) ?? null))
              )
              : null
          )
          : null
      );
    }), true, a);
  }
}

/** Exact structural equality of two Level B machine states (matching `xcb-ser` semantics with zero allocation). */
/** @returns {boolean} */
function xcbStEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if (((a === null) || (b === null))) {
    return null;
  } else {
    const fa = al_at(a, 1n);
    const fb = al_at(b, 1n);
    return (
      al_equal(al_at(fa, 0n), al_at(fb, 0n))
        ? (
          al_equal(al_at(fa, 1n), al_at(fb, 1n))
            ? (
              al_truthy(xcbMapEqP(al_at(a, 0n), al_at(b, 0n)))
                ? xcbMapEqP(al_at(a, 2n), al_at(b, 2n))
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Exact structural equality of two GPR equality maps (zero serialization, zero `map-keys` sort). */
/** @param {XctAmap} a @param {XctAmap} b @returns {boolean} */
function xcbEqMapEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if ((!(al_len(a) === al_len(b)))) {
    return null;
  } else {
    return al_map_fold(((ok, k, va) => {
      return (al_truthy(ok) ? (al_bool(b.has(k)) && al_equal(va, (b.get(k) ?? null))) : null);
    }), true, a);
  }
}

/** Prepend region IDs of `v` onto `acc` via `map-fold` (no `map-keys` sort, no `append`). */
/** @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xctAddBaseIds(v, acc) {
  const rs = xctRs(v);
  if ((rs === null)) {
    return cons("unk", acc);
  } else {
    return al_map_fold(((a, id, _v) => {
      return cons(id, a);
    }), acc, rs);
  }
}

/**
 * Pre-index one parsed dump once across all specs in `xcb-run-dump-opts` (O(M + S) instead of O(S * M)).
 * Returns `#(okd lmod mir derr arch okv verr okf fns lnames errf rec-a okl lerr mlbls mfns mnames labels exact-ok rec-b aidx midx n-lnames n-labels)`.
 */
/** @param {string} level @param {boolean} rtMode @returns {readonly unknown[]} */
function xcbPrepDump(form, level, rtMode) {
  const [okd, lmod, mir, derr, arch] = xcbSplitDump(form);
  const [okv, verr, _nfv] = (
  (al_truthy(okd) && (!(lmod === null)))
    ? xavAirVerifyModEx(lmod, null, rtMode)
    : [true, "OK", 0n]
);
  if (((!al_truthy(okd)) || (!al_truthy(okv)))) {
    return [
      okd,
      lmod,
      mir,
      derr,
      arch,
      okv,
      verr,
      null,
      new Map(),
      null,
      null,
      new Map(),
      null,
      null,
      new Map(),
      new Map(),
      new Map(),
      null,
      null,
      new Map(),
      null,
      null,
      0n,
      0n
    ];
  } else {
    const [okf, fns, lnames, errf] = (
  (lmod === null)
    ? [null, new Map(), null, null]
    : xctIndexFuncs((pairp(lmod) ? tail(lmod) : null), new Map(), null)
);
    const recA = ((al_truthy(okf) && (!(al_equal(level, "b")))) ? xctPrecomputeRecFns(fns, rtMode) : new Map());
    const aidx = (al_truthy(okf) ? xctBuildAirIdx(lnames) : null);
    const nLn = (al_truthy(okf) ? xavListLen(lnames) : 0n);
    if (((mir === null) || al_equal(level, "a"))) {
      return [
        okd,
        lmod,
        mir,
        derr,
        arch,
        okv,
        verr,
        okf,
        fns,
        lnames,
        errf,
        recA,
        true,
        null,
        new Map(),
        new Map(),
        new Map(),
        null,
        null,
        new Map(),
        aidx,
        null,
        nLn,
        0n
      ];
    } else {
      const [okl, lerr, mlbls] = xcbAdmitMirLabelsOpts(mir, arch, rtMode);
      if ((okl === null)) {
        return [
          okd,
          lmod,
          mir,
          derr,
          arch,
          okv,
          verr,
          okf,
          fns,
          lnames,
          errf,
          recA,
          null,
          lerr,
          mlbls,
          new Map(),
          new Map(),
          null,
          null,
          new Map(),
          aidx,
          null,
          nLn,
          0n
        ];
      } else {
        const posLn = ((al_truthy(okf) && al_truthy(xcbMirPosOrderOkP(mir, lnames, fns))) ? lnames : null);
        const exactOk = (
          (!(posLn === null))
            ? xcbMirAllUntaggedInFnsP(mir, fns)
            : al_bool((!al_truthy(xcbMirHasUntaggedGenP(mir))))
        );
        const [mfns, mnames, labels] = xcbIndexMir(mir, (al_truthy(okf) ? fns : new Map()), posLn, exactOk, new Map(), new Map(), null);
        return [
          okd,
          lmod,
          mir,
          derr,
          arch,
          okv,
          verr,
          okf,
          fns,
          lnames,
          errf,
          recA,
          true,
          null,
          mlbls,
          mfns,
          mnames,
          labels,
          exactOk,
          xcbPrecomputeRecFns(mfns, al_equal(arch, "a64")),
          aidx,
          xcbBuildMirIdx(mfns, mnames, labels, exactOk),
          nLn,
          xavListLen(labels)
        ];
      }
    }
  }
}

/** Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots). */
function xctDiInter(a, b) {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else if (al_eq(a, b)) {
    return a;
  } else if (((al_len(a) === 0n) || (al_len(b) === 0n))) {
    return new Map();
  } else {
    return al_map_fold(((acc, k, _v) => {
      if (b.has(k)) {
        return mapPut(acc, k, true);
      } else {
        return acc;
      }
    }), new Map(), a);
  }
}

/** Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`). */
/** @returns {XctAmap} */
function xctDiUnion(dst, src) {
  const d = (mapp(dst) ? dst : new Map());
  if ((!mapp(src))) {
    return d;
  } else {
    return al_map_fold(((acc, k, _v) => {
      return mapPut(acc, k, true);
    }), d, src);
  }
}

/** Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map). */
/** @returns {XctAmap} */
function xctDiOnly(fm) {
  if ((!mapp(fm))) {
    return new Map();
  } else {
    return al_map_fold(((acc, k, _v) => {
      if (al_truthy(xavStrStartsWithP(k, "di:"))) {
        return mapPut(acc, k, true);
      } else {
        return acc;
      }
    }), new Map(), fm);
  }
}

/** Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening). */
/** @param {XaiStrList} ks @param {string} n @param {string} vn */
function xctRefineUFacts(ks, n, vn, v) {
  if ((ks === null)) {
    return v;
  } else {
    const k = head(ks);
    if (al_truthy(xavStrStartsWithP(k, "u:"))) {
      const c2 = stringFind(k, ":", 2n);
      if (((c2 > 2n) &&
        (al_equal(al_sub(k, al_wrap((c2 + 1n)), al_len(k)), n) ||
          al_equal(al_sub(k, al_wrap((c2 + 1n)), al_len(k)), vn)))) {
        const u = xcbDigits(al_sub(k, 2n, c2), 0n, 0n);
        const old = xctUub(v);
        const nv0 = ((numberp(u) && (u > 0n) && ((!numberp(old)) || (u < old))) ? mapPut(v, 12n, u) : v);
        const nu = xctUub(nv0);
        const nv = ((numberp(nu) && (nu <= 65536n)) ? mapPut(mapPut(xctWithNn(nv0), 3n, true), 4n, true) : ((numberp(nu) && (nu <= 2147483649n)) ? mapPut(xctWithNn(nv0), 4n, true) : nv0));
        return xctRefineUFacts(tail(ks), n, vn, nv);
      } else {
        return xctRefineUFacts(tail(ks), n, vn, v);
      }
    } else {
      return xctRefineUFacts(tail(ks), n, vn, v);
    }
  }
}

/** True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable). */
// local
/** @returns {boolean} */
function xctEntryUntargetedP(pf) {
  const bs = al_at(pf, 2n);
  const ename = al_at(head(bs), 0n);
  return xavListAllP(
    ((b) => {
      const tm = al_at(b, 3n);
      const op = nth(1n, tm);
      const args = nth(2n, tm);
      if (al_equal(op, "jump")) {
        return al_bool((!(al_equal(xavAirId(head(args)), ename))));
      } else if (al_equal(op, "br")) {
        const [o1, r1, _e1] = xavAirParseBlkRef(nth(1n, args));
        const [o2, r2, _e2] = xavAirParseBlkRef(nth(2n, args));
        return (
          al_truthy(o1)
            ? (
              al_truthy(o2)
                ? (al_bool((!(al_equal(head(r1), ename)))) && al_bool((!(al_equal(head(r2), ename)))))
                : null
            )
            : null
        );
      } else if (al_equal(op, "switch")) {
        const [ok, tgts, _vs, _e] = xavAirTermInfo(tm);
        return (
          al_truthy(ok)
            ? xavListAllP(
              ((tg) => {
                return al_bool((!(al_equal(head(tg), ename))));
              }),
              tgts
            )
            : null
        );
      } else {
        return true;
      }
    }),
    bs
  );
}

/** Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A. */
/** @param {XaiCfgMap} c @param {XctAmap} di @returns {XctAmap} */
function xctRetDizFacts(c, di) {
  const pf = (c.get("pf") ?? null);
  const fks = ((pf === null) ? null : mapKeys((c.get("facts") ?? null)));
  if (((pf === null) ||
    (!(al_truthy(xavListAnyP(
      ((k) => {
        return xavStrStartsWithP(k, "u:");
      }),
      fks
    )))) ||
    (!al_truthy(xctEntryUntargetedP(pf))))) {
    return di;
  } else {
    return xctRetDizAuLoop(c, al_at(head(al_at(pf, 2n)), 1n), 0n, fks, di);
  }
}

/** Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`. */
// local
/** @param {XaiCfgMap} c @param {readonly unknown[]} ps @param {bigint} j @param {XaiStrList} fks @param {XctAmap} acc @returns {XctAmap} */
function xctRetDizAuLoop(c, ps, j, fks, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    const pn = al_str(head(ps));
    const pv = xctTag0Refine(c, pn, ((c.get("vals") ?? null).get(pn) ?? null));
    if (((!(pv === null)) &&
      (!al_truthy(xctS(pv))) &&
      al_truthy(xctScalarP(pv)) &&
      al_truthy(xctNn(pv)))) {
      const u = xctUubOf(pv);
      const a1 = (
        (numberp(u) && (u > 0n) && (u <= 2147483649n))
          ? mapPut(acc, ("au:" + al_str(j) + ":" + al_str(u)), true)
          : acc
      );
      const a2 = xavListFold(
        ((m, fk) => {
          if (al_truthy(xavStrStartsWithP(fk, "u:"))) {
            const c2 = stringFind(fk, ":", 2n);
            if (((c2 > 2n) && al_equal(al_sub(fk, al_wrap((c2 + 1n)), al_len(fk)), pn))) {
              return mapPut(m, ("au:" + al_str(j) + ":" + al_sub(fk, 2n, c2)), true);
            } else {
              return m;
            }
          } else {
            return m;
          }
        }),
        a1,
        fks
      );
      return xctRetDizAuLoop(c, tail(ps), al_wrap((j + 1n)), fks, a2);
    } else {
      return xctRetDizAuLoop(c, tail(ps), al_wrap((j + 1n)), fks, acc);
    }
  }
}

/** Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts. */
/** @param {XaiCfgMap} c @param {string} dst @param {readonly unknown[]} argExprs @returns {XaiCfgMap} */
function xctResolveDizAu(c, dst, argExprs) {
  const dk = ("diz:" + dst);
  const m = ((al_len(dst) > 0n) ? ((c.get("cdefs") ?? null).get(dk) ?? null) : null);
  if ((!mapp(m))) {
    return c;
  } else {
    const m2 = xavListFold(
      ((acc, k) => {
        if ((!(al_truthy(xavStrStartsWithP(k, "au:"))))) {
          return mapPut(acc, k, true);
        } else {
          const c2 = stringFind(k, ":", 3n);
          const j = ((c2 > 3n) ? xcbDigits(al_sub(k, 3n, c2), 0n, 0n) : null);
          const us = ((c2 > 3n) ? al_sub(k, al_wrap((c2 + 1n)), al_len(k)) : "");
          const u = ((al_len(us) > 0n) ? xcbDigits(us, 0n, 0n) : null);
          const ae = ((numberp(j) && (j >= 0n) && (j < xavListLen(argExprs))) ? nth(j, argExprs) : null);
          if ((numberp(u) &&
            (u > 0n) &&
            (u <= 2147483649n) &&
            symbolp(ae) &&
            (!(ae === null)) &&
            (!(al_eq(ae, true))))) {
            const nm = al_str(ae);
            const vn = xctVn(c, ae);
            const a1 = mapPut(mapPut(acc, nm, true), ("u:" + us + ":" + nm), true);
            if (((!(vn === null)) && (!(al_equal(vn, nm))))) {
              return mapPut(mapPut(a1, vn, true), ("u:" + us + ":" + vn), true);
            } else {
              return a1;
            }
          } else {
            return acc;
          }
        }
      }),
      new Map(),
      mapKeys(m)
    );
    return mapPut(c, "cdefs", mapPut((c.get("cdefs") ?? null), dk, m2));
  }
}

/** Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`). */
/** @param {XaiCfgMap} c @param {string} dst */
function xctApplyCallSum(c, sum_2, dst) {
  if ((sum_2 === null)) {
    return [c, null];
  } else {
    const r = nth(0n, sum_2);
    const rdi = nth(1n, sum_2);
    const rdz = nth(2n, sum_2);
    const c1 = (mapp(rdi) ? mapPut(c, "facts", xctDiUnion((c.get("facts") ?? null), rdi)) : c);
    const c2 = (
      ((al_len(dst) > 0n) && mapp(rdz) && (al_len(rdz) > 0n))
        ? mapPut(c1, "cdefs", mapPut((c1.get("cdefs") ?? null), ("diz:" + dst), rdz))
        : c1
    );
    return [c2, r];
  }
}

/**
 * Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
 * `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
 */
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {bigint} w */
function xctFldLoadDi(c, ids, objrel, w, diM) {
  const alsz = (c.get("alsz") ?? null);
  if ((al_truthy(xctFldWordP(objrel, w)) &&
    al_truthy(xavListAllP(
      ((id) => {
        return (
          al_truthy(xctFldLiveP(c, id))
            ? (
              ((c.get("fld") ?? null).get(id) ?? null).has(objrel)
                ? (
                  (alsz === null)
                    ? true
                    : (
                      (!alsz.has(id))
                        ? true
                        : (
                          (!(al_truthy(xctAllocaRecP(c, id))))
                            ? (
                              mapp(diM)
                                ? al_bool(diM.has((id + ":" + al_str(objrel))))
                                : (() => {
                                  const fs = (c.get("facts") ?? null);
                                  return (mapp(fs) && al_bool(fs.has(("di:" + id + ":" + al_str(objrel)))));
                                })()
                            )
                            : null
                        )
                    )
                )
                : null
            )
            : null
        );
      }),
      ids
    )))) {
    return xavListFold(
      ((acc, id) => {
        return xctJoin(acc, (((c.get("fld") ?? null).get(id) ?? null).get(objrel) ?? null));
      }),
      null,
      ids
    );
  } else {
    return null;
  }
}

/** Largest ladder boundary `<= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}` for non-negative `n`. */
// local
/** @param {bigint} n @returns {bigint} */
function xctPoFloorLad(n) {
  if ((n >= 4096n)) {
    return 4096n;
  } else if ((n >= 2048n)) {
    return 2048n;
  } else if ((n >= 1024n)) {
    return 1024n;
  } else if ((n >= 512n)) {
    return 512n;
  } else if ((n >= 256n)) {
    return 256n;
  } else if ((n >= 128n)) {
    return 128n;
  } else if ((n >= 64n)) {
    return 64n;
  } else if ((n >= 32n)) {
    return 32n;
  } else if ((n >= 16n)) {
    return 16n;
  } else if ((n >= 8n)) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Smallest ladder boundary `>= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}`, or `-1` when `n > 4096`. */
// local
/** @param {bigint} n @returns {bigint} */
function xctPoCeilLad(n) {
  if ((n <= 0n)) {
    return 0n;
  } else if ((n <= 8n)) {
    return 8n;
  } else if ((n <= 16n)) {
    return 16n;
  } else if ((n <= 32n)) {
    return 32n;
  } else if ((n <= 64n)) {
    return 64n;
  } else if ((n <= 128n)) {
    return 128n;
  } else if ((n <= 256n)) {
    return 256n;
  } else if ((n <= 512n)) {
    return 512n;
  } else if ((n <= 1024n)) {
    return 1024n;
  } else if ((n <= 2048n)) {
    return 2048n;
  } else if ((n <= 4096n)) {
    return 4096n;
  } else {
    return -1n;
  }
}

/**
 * Join two object positions as a commutative, associative, idempotent semilattice over intervals `[lo, hi]`
 * (`lo < 0` widens to `nil`, non-negative finite intervals with `hi <= 4096` merge to `(lo . hi)`, else `(list lo)`).
 */
function xctPoJoin(a, b) {
  if (((a === null) || (b === null))) {
    return null;
  } else if (al_equal(a, b)) {
    return a;
  } else {
    const lo = ((xctPoLb(a) < xctPoLb(b)) ? xctPoLb(a) : xctPoLb(b));
    const ua = xctPoUb(a);
    const ub = xctPoUb(b);
    if ((lo < 0n)) {
      return null;
    } else if ((numberp(ua) && numberp(ub))) {
      const hi = ((ua > ub) ? ua : ub);
      if ((hi <= 4096n)) {
        return cons(lo, hi);
      } else {
        return [lo];
      }
    } else {
      return [lo];
    }
  }
}

/**
 * Cousot-Cousot widening of object position `old` -> `nw` along `{0, 8, 16, ..., 4096}`: untouched when an endpoint
 * did not expand, snapping strictly-shrinking `lo` down and strictly-growing `hi` up so loops converge in `<= 12` steps.
 */
function xctPoWiden(old, nw) {
  if (((old === null) || (nw === null) || al_equal(old, nw))) {
    return nw;
  } else {
    const lo0 = xctPoLb(old);
    const lo1 = xctPoLb(nw);
    const hi0 = xctPoUb(old);
    const hi1 = xctPoUb(nw);
    if ((lo1 < 0n)) {
      return null;
    } else {
      const lo = ((lo1 < lo0) ? xctPoFloorLad(lo1) : lo1);
      if ((numberp(hi0) && numberp(hi1))) {
        if ((hi1 > hi0)) {
          const ch = xctPoCeilLad(hi1);
          if ((ch >= 0n)) {
            return cons(lo, ch);
          } else {
            return [lo];
          }
        } else if (((!pairp(nw)) && (lo === lo1))) {
          return nw;
        } else {
          return cons(lo, hi1);
        }
      } else {
        return [lo];
      }
    }
  }
}

/** Widen only the object-position slot of joined abstract value `nv` against prior `old` (no-op when `po` is unchanged). */
function xctAvWidenPo(old, nv) {
  if (((old === null) || (nv === null))) {
    return nv;
  } else {
    const p0 = xctPo(old);
    const p1 = xctPo(nv);
    if (al_equal(p0, p1)) {
      return nv;
    } else {
      return xctWithPo(nv, xctPoWiden(p0, p1));
    }
  }
}

/** Pointwise widen object positions across Level B register/slot map `nm` against prior `om`. */
/** @param {XctAmap} om @param {XctAmap} nm @returns {XctAmap} */
function xcbWidenPoMap(om, nm) {
  return al_map_fold(((acc, k, nv) => {
    if ((al_equal(k, "di") || al_equal(k, "diz") || (!om.has(k)))) {
      return acc;
    } else {
      const ov = (om.get(k) ?? null);
      if (((ov === null) || (nv === null) || al_equal(xctPo(ov), xctPo(nv)))) {
        return acc;
      } else {
        return mapPut(acc, k, xctAvWidenPo(ov, nv));
      }
    }
  }), nm, nm);
}

/** Pointwise widen object positions on a Level B machine state `nst` against prior `old` on repeated loop-header merges. */
function xcbWidenPoSt(old, nst) {
  if (((old === null) || (nst === null))) {
    return nst;
  } else {
    return [
      xcbWidenPoMap(al_at(old, 0n), al_at(nst, 0n)),
      al_at(nst, 1n),
      xcbWidenPoMap(al_at(old, 2n), al_at(nst, 2n)),
      al_at(nst, 3n)
    ];
  }
}

/** Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63. */
/** @param {bigint} a @param {bigint} b */
function xctPoSum(a, b) {
  const lim = 288230376151711744n;
  if (((a < al_wrap((0n - lim))) || (a > lim) || (b < al_wrap((0n - lim))) || (b > lim))) {
    return null;
  } else {
    const s = al_wrap((a + b));
    if (((s < al_wrap((0n - lim))) || (s > lim))) {
      return null;
    } else {
      return s;
    }
  }
}

/** Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals). */
/** @param {bigint} k */
function xctPoAdd(p, k) {
  if ((p === null)) {
    return null;
  } else {
    const s = xctPoSum(xctPoLb(p), k);
    const u = xctPoUb(p);
    if ((s === null)) {
      return null;
    } else if ((!pairp(p))) {
      return s;
    } else if (numberp(u)) {
      const su = xctPoSum(u, k);
      if ((su === null)) {
        return [s];
      } else {
        return cons(s, su);
      }
    } else {
      return [s];
    }
  }
}

/**
 * Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
 * bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
 * keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
 */
/** @param {boolean} subP */
function xctPoAddsub(a, b, subP) {
  const pa = xctPo(a);
  const pb = xctPo(b);
  if (((!(pa === null)) && (pb === null) && al_truthy(xctKnownP(b)))) {
    return xctPoAdd(pa, (al_truthy(subP) ? al_wrap((0n - xctKo(b))) : xctKo(b)));
  } else if (((!(pa === null)) &&
    (pb === null) &&
    (!al_truthy(subP)) &&
    al_truthy(xctNn(b)) &&
    (xctRs(b) === null))) {
    const ua = xctPoUb(pa);
    const mb = xctMaxOf(b);
    const lbb = xctLbOf(b);
    if ((numberp(ua) && numberp(mb) && (mb <= 67108864n))) {
      const lo0 = ((numberp(lbb) && (lbb >= 0n)) ? xctPoSum(xctPoLb(pa), lbb) : xctPoLb(pa));
      const lo = ((lo0 === null) ? xctPoLb(pa) : lo0);
      const hi = xctPoSum(ua, mb);
      if ((hi === null)) {
        return [lo];
      } else {
        return cons(lo, hi);
      }
    } else if (numberp(pa)) {
      return [pa];
    } else {
      return null;
    }
  } else if (((!al_truthy(subP)) && (!(pb === null)) && (pa === null) && al_truthy(xctKnownP(a)))) {
    return xctPoAdd(pb, xctKo(a));
  } else if (((!al_truthy(subP)) &&
    (!(pb === null)) &&
    (pa === null) &&
    al_truthy(xctNn(a)) &&
    (xctRs(a) === null))) {
    const ub = xctPoUb(pb);
    const ma = xctMaxOf(a);
    const lba = xctLbOf(a);
    if ((numberp(ub) && numberp(ma) && (ma <= 67108864n))) {
      const lo0 = ((numberp(lba) && (lba >= 0n)) ? xctPoSum(xctPoLb(pb), lba) : xctPoLb(pb));
      const lo = ((lo0 === null) ? xctPoLb(pb) : lo0);
      const hi = xctPoSum(ub, ma);
      if ((hi === null)) {
        return [lo];
      } else {
        return cons(lo, hi);
      }
    } else if (numberp(pb)) {
      return [pb];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Push `;k` for each sorted key `k` of `ks` into `!strbuf` `sb` in O(N). */
// local
/** @param {readonly unknown[]} ks @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function xctDiSerPush(ks, sb) {
  if ((ks === null)) {
    return strbufToStr(sb);
  } else {
    return xctDiSerPush(tail(ks), strbufPushStrBang(strbufPushByteBang(sb, 59n), head(ks)));
  }
}

/** Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom). */
/** @returns {string} */
function xctDiSer(m) {
  if ((m === null)) {
    return "_";
  } else if (al_eq(m, sym("bot"))) {
    return "!";
  } else if ((al_len(m) === 0n)) {
    return "";
  } else {
    return xctDiSerPush(mapKeys(m), strbufNew(al_wrap((16n * al_len(m)))));
  }
}

/** Level B helper: read the definite-init map stored under `"di"` in `st`'s register map. */
/** @returns {XctAmap} */
function xcbDi(st) {
  const m = ((al_at(st, 0n)).get("di") ?? null);
  if (mapp(m)) {
    return m;
  } else {
    return new Map();
  }
}

/** Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`). */
function xcbDiz(st) {
  const m = ((al_at(st, 0n)).get("diz") ?? null);
  if (al_eq(m, sym("bot"))) {
    return null;
  } else if (mapp(m)) {
    return m;
  } else {
    return xcbDi(st);
  }
}

/** Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`). */
/** @param {XctAmap} dm */
function xcbSetDi(st, dm) {
  const rm = mapPut(al_at(st, 0n), "di", dm);
  const oz = (rm.get("diz") ?? null);
  const rm2 = (al_eq(oz, sym("bot")) ? rm : (mapp(oz) ? mapPut(rm, "diz", xctDiUnion(oz, dm)) : rm));
  return [rm2, al_at(st, 1n), al_at(st, 2n), al_at(st, 3n)];
}

/** Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`). */
function xcbJoinDiz(a, b) {
  const xa = (
    a.has("diz")
      ? (a.get("diz") ?? null)
      : (() => {
        const d = (a.get("di") ?? null);
        if (mapp(d)) {
          return d;
        } else {
          return new Map();
        }
      })()
  );
  const xb = (
    b.has("diz")
      ? (b.get("diz") ?? null)
      : (() => {
        const d = (b.get("di") ?? null);
        if (mapp(d)) {
          return d;
        } else {
          return new Map();
        }
      })()
  );
  if ((al_eq(xa, sym("bot")) && al_eq(xb, sym("bot")))) {
    return sym("bot");
  } else if (al_eq(xa, sym("bot"))) {
    return xb;
  } else if (al_eq(xb, sym("bot"))) {
    return xa;
  } else if ((mapp(xa) && mapp(xb))) {
    return xctDiInter(xa, xb);
  } else {
    return new Map();
  }
}

/** Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region. */
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {bigint} w */
function xcbMarkDi(c, st, ids, objrel, w) {
  const alsz = (c.get("alsz") ?? null);
  if (((!(alsz === null)) &&
    (xavListLen(ids) === 1n) &&
    al_truthy(xctFldWordP(objrel, w)) &&
    alsz.has(head(ids)) &&
    (!(al_truthy(xctAllocaRecP(c, head(ids))))))) {
    return xcbSetDi(st, mapPut(xcbDi(st), (head(ids) + ":" + al_str(objrel)), true));
  } else {
    return st;
  }
}

/** Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps). */
/** @param {string} pfx */
function xcbDiDropPfx(m, pfx) {
  if ((!mapp(m))) {
    return m;
  } else {
    return xavListFold(
      ((acc, k) => {
        if (al_truthy(xavStrStartsWithP(k, pfx))) {
          return mapDel(acc, k);
        } else {
          return acc;
        }
      }),
      m,
      mapKeys(m)
    );
  }
}

/** Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`. */
/** @param {XctAmap} regs @param {string} pfx @returns {XctAmap} */
function xcbRegsDropDiPfx(regs, pfx) {
  const r1 = (
    regs.has("di")
      ? mapPut(regs, "di", xcbDiDropPfx(xcbDiDropPfx((regs.get("di") ?? null), pfx), "au:"))
      : regs
  );
  const r2 = (
    r1.has("diz")
      ? mapPut(r1, "diz", xcbDiDropPfx(xcbDiDropPfx((r1.get("diz") ?? null), pfx), "au:"))
      : r1
  );
  return r2;
}

/** True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`. */
// local
/** @param {string} vn @param {boolean} needNn @returns {boolean} */
function xcbVnRefinableP(st, vn, needNn) {
  return xavListAnyP(
    ((k) => {
      return (
        numberp(k)
          ? (
            al_equal(((al_at(st, 3n)).get(k) ?? null), vn)
              ? (() => {
                const v = xcbReg(st, k);
                return (
                  (!al_truthy(xctS(v)))
                    ? (al_truthy(xctScalarP(v)) ? ((!al_truthy(needNn)) ? true : xctNn(v)) : null)
                    : null
                );
              })()
              : null
          )
          : null
      );
    }),
    mapKeys(al_at(st, 3n))
  );
}

/** Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`. */
/** @param {bigint} u @param {boolean} needNn */
function xcbRecordAuDi(st, st1, vn, u, needNn) {
  if ((stringp(vn) &&
    al_truthy(xavStrStartsWithP(vn, "e0r")) &&
    (u > 0n) &&
    (u <= 2147483649n) &&
    al_truthy(xcbVnRefinableP(st, vn, needNn)))) {
    const r = xcbDigits(al_sub(vn, 3n, al_len(vn)), 0n, 0n);
    if ((numberp(r) && (r >= 0n) && (r <= 30n))) {
      return xcbSetDi(st1, mapPut(xcbDi(st1), ("au:" + al_str(r) + ":" + al_str(u)), true));
    } else {
      return st1;
    }
  } else {
    return st1;
  }
}

/**
 * Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
 * Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
 */
// local
/** @param {boolean} a64P @param {XctAmap} w */
function xcbLeafWrittenGprs(insts, a64P, w) {
  if ((!pairp(insts))) {
    return cons(true, w);
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : null);
    if ((!pairp(ins))) {
      return cons(null, null);
    } else if (al_truthy(a64P)) {
      if (al_truthy((() => {
        switch (op) {
          case sym("lbl"):
          case sym("cmp-i"):
          case sym("cmp-r"):
          case sym("ccmp-i"):
          case sym("tst-bm"):
          case sym("tst-r"):
          case sym("ret"):
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })())) {
        return xcbLeafWrittenGprs(tail(insts), true, w);
      } else if ((al_truthy((() => {
          switch (op) {
            case sym("bcond"):
            case sym("cbz"):
            case sym("cbnz"):
            case sym("b"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        numberp(nth((al_eq(op, sym("b")) ? 1n : 2n), ins)))) {
        return xcbLeafWrittenGprs(tail(insts), true, w);
      } else if (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && numberp(nth(3n, ins)))) {
        return xcbLeafWrittenGprs(tail(insts), true, w);
      } else if ((al_truthy((() => {
          switch (op) {
            case sym("movz"):
            case sym("movn"):
            case sym("movk"):
            case sym("mov-rr"):
            case sym("add-i"):
            case sym("add-r"):
            case sym("sub-i"):
            case sym("sub-r"):
            case sym("and-bm"):
            case sym("and-bm0"):
            case sym("orr-bm"):
            case sym("orr-bm0"):
            case sym("eor-bm"):
            case sym("eor-bm0"):
            case sym("and-r"):
            case sym("orr-r"):
            case sym("eor-r"):
            case sym("ubfm"):
            case sym("sbfm"):
            case sym("csel"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        numberp(nth(1n, ins)))) {
        return xcbLeafWrittenGprs(tail(insts), true, mapPut(w, nth(1n, ins), true));
      } else {
        return cons(null, null);
      }
    } else if ((!numberp(op))) {
      return cons(null, null);
    } else if (((op === 0n) || (op === 10n) || (op === 13n) || (op === 21n) || (op === 22n) || (op === 28n))) {
      return xcbLeafWrittenGprs(tail(insts), null, w);
    } else if ((((op === 5n) || (op === 7n)) && numberp(nth(((op === 7n) ? 1n : 2n), ins)))) {
      return xcbLeafWrittenGprs(tail(insts), null, w);
    } else if (((op === 76n) && numberp(nth(2n, ins)))) {
      return xcbLeafWrittenGprs(tail(insts), null, mapPut(w, nth(2n, ins), true));
    } else if ((((op === 1n) ||
        (op === 4n) ||
        (op === 11n) ||
        (op === 12n) ||
        (op === 14n) ||
        (op === 23n) ||
        (op === 24n) ||
        (op === 25n) ||
        (op === 26n) ||
        (op === 27n) ||
        (op === 31n) ||
        (op === 32n) ||
        (op === 33n) ||
        (op === 34n) ||
        (op === 35n) ||
        (op === 36n) ||
        (op === 148n) ||
        (op === 163n)) &&
      numberp(nth(1n, ins)))) {
      return xcbLeafWrittenGprs(tail(insts), null, mapPut(w, nth(1n, ins), true));
    } else {
      return cons(null, null);
    }
  }
}

/**
 * True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
 * linker-veneer scratch `x16`/`x17`, and any register written by the callee).
 */
// local
/** @param {bigint} r @param {bigint} spk @param {bigint} gmax @param {boolean} a64P @param {XctAmap} wr @returns {boolean} */
function xcbAuzGprOkP(r, spk, gmax, a64P, wr) {
  return (
    al_bool((r > 0n)) &&
    (
      al_bool((r < gmax)) &&
      (
        al_bool((!(r === spk))) &&
        (al_bool((!(al_truthy(a64P) && ((r === 16n) || (r === 17n))))) && al_bool((!wr.has(r))))
      )
    )
  );
}

/**
 * Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
 * pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
 */
// local
/** @param {readonly unknown[]} lks @param {XctAmap} wr @param {XctAmap} loc @param {bigint} spk @param {bigint} gmax @param {boolean} a64P @param {string} avn @param {string} cvn @param {boolean} anyP @param {XctAmap} ladd */
function xcbCallAuzLocs(lks, st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd) {
  if ((lks === null)) {
    return [anyP, ladd];
  } else {
    const lk = head(lks);
    if ((numberp(lk) &&
      al_truthy(xcbAuzGprOkP(lk, spk, gmax, a64P, wr)) &&
      al_equal((loc.get(lk) ?? null), avn))) {
      const v = xcbReg(st, lk);
      if (((!al_truthy(xctS(v))) && al_truthy(xctScalarP(v)))) {
        return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, true, mapPut(ladd, lk, cvn));
      } else {
        return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd);
      }
    } else if ((stringp(lk) && al_truthy(xavStrStartsWithP(lk, "sv")))) {
      const e = (loc.get(lk) ?? null);
      if ((pairp(e) &&
        al_equal(tail(e), avn) &&
        numberp(head(e)) &&
        al_truthy(xcbActiveSlotP(sp, head(e))))) {
        const v = xcbSlot(st, sp, head(e));
        if (((!al_truthy(xctS(v))) && al_truthy(xctScalarP(v)))) {
          return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, true, mapPut(ladd, lk, cons(head(e), cvn)));
        } else {
          return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd);
        }
      } else {
        return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd);
      }
    } else {
      return xcbCallAuzLocs(tail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd);
    }
  }
}

/** Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN. */
// local
/** @param {readonly unknown[]} dks @param {XctAmap} wr @param {XctAmap} loc @param {bigint} spk @param {bigint} gmax @param {boolean} a64P @param {readonly unknown[]} lks @param {bigint} idx @param {bigint} seq @param {XctAmap} vmap @param {readonly unknown[]} auz @param {XctAmap} ladd */
function xcbCallAuzLoop(dks, st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd) {
  if ((dks === null)) {
    return [auz, ladd];
  } else {
    const k = head(dks);
    if ((!(al_truthy(xavStrStartsWithP(k, "au:"))))) {
      return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd);
    } else {
      const c2 = stringFind(k, ":", 3n);
      const rj = ((c2 > 3n) ? xcbDigits(al_sub(k, 3n, c2), 0n, 0n) : null);
      const u = ((c2 > 3n) ? xcbDigits(al_sub(k, al_wrap((c2 + 1n)), al_len(k)), 0n, 0n) : null);
      const avn = (numberp(rj) ? xcbVn(st, rj) : null);
      if (((!numberp(rj)) ||
        (al_truthy(a64P) && ((rj === 16n) || (rj === 17n))) ||
        (u === null) ||
        (u <= 0n) ||
        (u > 2147483649n))) {
        return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd);
      } else if (stringp(avn)) {
        const ex = (vmap.get(avn) ?? null);
        if (stringp(ex)) {
          return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, ((al_len(ex) > 0n) ? cons(cons(ex, u), auz) : auz), ladd);
        } else {
          const cvn = ("auv:" + al_str(idx) + ":" + al_str(seq));
          const [anyP, ladd2] = xcbCallAuzLocs(lks, st, wr, loc, spk, sp, gmax, a64P, avn, cvn, null, ladd);
          return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, al_wrap((seq + 1n)), mapPut(vmap, avn, (al_truthy(anyP) ? cvn : "")), (al_truthy(anyP) ? cons(cons(cvn, u), auz) : auz), ladd2);
        }
      } else {
        const rv = xcbReg(st, rj);
        if ((al_truthy(xcbAuzGprOkP(rj, spk, gmax, a64P, wr)) &&
          (!al_truthy(xctS(rv))) &&
          al_truthy(xctScalarP(rv)))) {
          const ex = (vmap.get(rj) ?? null);
          if (stringp(ex)) {
            return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, cons(cons(ex, u), auz), ladd);
          } else {
            const cvn = ("auv:" + al_str(idx) + ":" + al_str(seq));
            return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, al_wrap((seq + 1n)), mapPut(vmap, rj, cvn), cons(cons(cvn, u), auz), mapPut(ladd, rj, cvn));
          }
        } else {
          return xcbCallAuzLoop(tail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd);
        }
      }
    }
  }
}

/** Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call. */
// local
/** @param {XaiCfgMap} c @param {string} lbl @param {bigint} idx @param {XctAmap} exDiz */
function xcbCallAuzBind(c, st, lbl, idx, exDiz) {
  const dks = mapKeys(exDiz);
  const hasAu = xavListAnyP(
    ((k) => {
      return xavStrStartsWithP(k, "au:");
    }),
    dks
  );
  const a64P = al_equal((c.get("arch") ?? null), "a64");
  const fe = (al_truthy(hasAu) ? ((c.get("mfns") ?? null).get(lbl) ?? null) : null);
  const insts = ((pairp(fe) && (xavListLen(fe) >= 5n)) ? nth(4n, fe) : null);
  const lw = (
    (al_truthy(hasAu) &&
      (!(insts === null)) &&
      (!(al_truthy((c.get("unkwr") ?? null)))) &&
      (!(al_truthy((c.get("unkst") ?? null)))) &&
      (!(al_truthy((c.get("unkstk") ?? null)))))
      ? xcbLeafWrittenGprs(insts, a64P, new Map())
      : cons(null, null)
  );
  if ((!al_truthy(head(lw)))) {
    return [null, new Map()];
  } else {
    const wr = (al_truthy(a64P) ? mapPut(mapPut(tail(lw), 16n, true), 17n, true) : tail(lw));
    const loc = al_at(st, 3n);
    const spk = al_map_get_or(c, "spreg", 4n);
    const sp = xctSo(xcbReg(st, spk));
    const gmax = (al_truthy(a64P) ? 30n : 16n);
    const lks = mapKeys(loc);
    return xcbCallAuzLoop(dks, st, wr, loc, spk, sp, gmax, a64P, lks, idx, 0n, new Map(), null, new Map());
  }
}

/** Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs. */
/** @param {XaiCfgMap} c @param {string} lbl @param {boolean} tailP @param {bigint} idx @param {string} cpfx @returns {XctAmap} */
function xcbCallLoc0(c, st, lbl, tailP, idx, exDiz, cpfx) {
  if ((al_truthy(tailP) || (!mapp(exDiz)) || (al_len(exDiz) === 0n))) {
    return new Map();
  } else {
    const rvn = xcbFresh(idx);
    const edz0 = xcbDiDropPfx(exDiz, cpfx);
    const edz = xcbDiDropPfx(edz0, "au:");
    const [auz, ladd] = xcbCallAuzBind(c, st, lbl, idx, edz0);
    const m0 = (((al_len(edz) > 0n) || pairp(auz)) ? mapPut(ladd, 0n, rvn) : new Map());
    const m1 = ((al_len(edz) > 0n) ? mapPut(m0, ("diz:" + rvn), edz) : m0);
    if (pairp(auz)) {
      return mapPut(m1, ("auz:" + rvn), auz);
    } else {
      return m1;
    }
  }
}

/** True when register `x30` currently holds the uncorrupted incoming return address on AArch64. */
/** @returns {boolean} */
function xcbA64LrRegP(st) {
  const v = ((al_at(st, 0n)).get("lr-reg") ?? null);
  return ((!(v === null)) ? (al_truthy(xctKnownP(v)) ? al_bool((xctKo(v) === 1n)) : null) : null);
}

/** Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`. */
function xcbA64MarkLrSlot(st) {
  return [mapPut(al_at(st, 0n), "lr-slot", xctConst(1n)), al_at(st, 1n), al_at(st, 2n), al_at(st, 3n)];
}

/** True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance. */
/** @param {XaiCfgMap} c @returns {boolean} */
function xcbA64LrSavedP(c, st, sp) {
  const lv = ((al_at(st, 0n)).get("lr-slot") ?? null);
  return (
    al_equal((c.get("arch") ?? null), "a64")
      ? (
        numberp(sp)
          ? (
            (sp <= -16n)
              ? (
                (al_at(st, 2n)).has(-8n)
                  ? (
                    (!(al_truthy(xctS(((al_at(st, 2n)).get(-8n) ?? null)))))
                      ? ((!(lv === null)) ? (al_truthy(xctKnownP(lv)) ? al_bool((xctKo(lv) === 1n)) : null) : null)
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
 * Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
 * cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
 */
/** @param {XaiCfgMap} c @param {boolean} disjointP */
function xcbRestoreA64Lr(c, st, st2, sp, disjointP) {
  if ((al_truthy(disjointP) && al_truthy(xcbA64LrSavedP(c, st, sp)))) {
    return xcbA64MarkLrSlot(xcbSetSlot(st2, sp, -8n, xctPub()));
  } else {
    return st2;
  }
}

/**
 * True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
 * at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
 */
/** @param {XaiCfgMap} c @returns {boolean} */
function xctZcRawbufPtrP(c, v) {
  const rs = xctRs(v);
  const alsz = (c.get("alsz") ?? null);
  return (
    (!(v === null))
      ? (
        (!al_truthy(xctS(v)))
          ? (
            (xctSo(v) === null)
              ? (
                (!(rs === null))
                  ? (
                    al_equal(xctPo(v), 0n)
                      ? al_map_fold(((ok, id, _v) => {
                        return (
                          al_truthy(ok)
                            ? (
                              al_bool((!(al_equal(id, "unk")))) &&
                              (
                                al_bool((!(al_equal(id, "tcb")))) &&
                                (
                                  (al_bool((alsz === null)) || al_bool((!alsz.has(id)))) &&
                                  al_equal(al_at(xctRgGet(c, id), 3n), "rawbuf")
                                )
                              )
                            )
                            : null
                        );
                      }), true, rs)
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
 * True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
 * `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
 */
// local
/** @param {XaiCfgMap} c @returns {boolean} */
function xcbZcFfiSpanOkP(c, pv, cv) {
  const pz = ((pv === null) ? null : xctZct(pv));
  const cz = ((cv === null) ? null : xctZct(cv));
  const rs = ((pv === null) ? null : xctRs(pv));
  return (
    al_truthy(xctZcRawbufPtrP(c, pv))
      ? (
        (!(cv === null))
          ? (
            (!al_truthy(xctS(cv)))
              ? (
                (xctSo(cv) === null)
                  ? (
                    (xctRs(cv) === null)
                      ? (
                        al_truthy(xctFixnumP(cv))
                          ? (
                            stringp(pz)
                              ? (
                                stringp(cz)
                                  ? (
                                    al_truthy(xavStrStartsWithP(pz, "p:"))
                                      ? (
                                        al_truthy(xavStrStartsWithP(cz, "c:"))
                                          ? (() => {
                                            const id = al_sub(pz, 2n, al_len(pz));
                                            return (
                                              al_equal(al_sub(cz, 2n, al_len(cz)), id) &&
                                              (al_bool((al_len(rs) === 1n)) && al_bool(rs.has(id)))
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
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed). */
// local
/** @param {string} name @returns {bigint} */
function xcbZcFfiCtxNeed(name) {
  if ((al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_wipe"))) {
    return 256n;
  } else if ((al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_wipe"))) {
    return 320n;
  } else if ((al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_wipe") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_wipe"))) {
    return 2048n;
  } else {
    return 0n;
  }
}

/**
 * True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
 * `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
 */
// local
/** @param {XaiCfgMap} c @param {bigint} need @returns {boolean} */
function xcbZcFfiCtxOkP(c, pv, need) {
  const pz = ((pv === null) ? null : xctZct(pv));
  const rs = ((pv === null) ? null : xctRs(pv));
  return (
    (need > 0n)
      ? (
        al_truthy(xctZcRawbufPtrP(c, pv))
          ? (
            stringp(pz)
              ? (
                al_truthy(xavStrStartsWithP(pz, "ctx:arg"))
                  ? (() => {
                    const k = stringFind(pz, ":", 4n);
                    return (
                      (k > 7n)
                        ? (
                          (al_wrap((k + 1n)) < al_len(pz))
                            ? (() => {
                              const id = al_sub(pz, 4n, k);
                              const e = xctDigitsEnd(pz, al_wrap((k + 1n)));
                              const nd = al_wrap((e - al_wrap((k + 1n))));
                              return (
                                al_bool((e === al_len(pz))) &&
                                (
                                  al_bool((nd > 0n)) &&
                                  (
                                    al_bool((nd <= 10n)) &&
                                    (
                                      al_bool((xctDigitsVal(pz, al_wrap((k + 1n)), e, 0n) >= need)) &&
                                      (al_bool((al_len(rs) === 1n)) && al_bool(rs.has(id)))
                                    )
                                  )
                                )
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
          )
          : null
      )
      : null
  );
}

/** Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`). */
// local
/** @param {string} name @returns {readonly bigint[]} */
function xcbZcFfiOutIdxs(name) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return [2n];
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_init")) || al_truthy(xavStrEndsWithP(name, "_ctx_wipe")))) {
    return [0n];
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
    al_truthy(xavStrEndsWithP(name, "_ctx_hp_mask")))) {
    return [3n];
  } else if ((al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_chacha20_hp_mask") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand"))) {
    return [4n];
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return [5n];
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return [6n];
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return [7n];
  } else if (al_truthy(xavStrEndsWithP(name, "_ctx_seal"))) {
    return [7n, 9n];
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_open")) ||
    al_truthy(xavStrEndsWithP(name, "_ctx_open_noclobb")))) {
    return [9n];
  } else if (al_truthy(xavStrEndsWithP(name, "_seal"))) {
    return [8n, 10n];
  } else if ((al_truthy(xavStrEndsWithP(name, "_open")) || al_truthy(xavStrEndsWithP(name, "_open_noclobb")))) {
    return [10n];
  } else {
    return null;
  }
}

/**
 * True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
 * (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
 */
/** @param {string} name @param {readonly unknown[]} args @returns {boolean} */
function xcbZcFfiOutHasTcP(name, args) {
  const n = xavListLen(args);
  return xavListAnyP(
    ((idx) => {
      return ((idx < n) ? xcaTcP(xctArg(args, idx)) : null);
    }),
    xcbZcFfiOutIdxs(name)
  );
}

/**
 * Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
 * transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
 */
/** @param {string} name @param {readonly unknown[]} args */
function xcbRtWriteAv(name, args) {
  const kind = xctRtKind(name);
  if (al_equal(kind, "vset")) {
    return xctArg(args, 2n);
  } else if (al_equal(kind, "sbpush")) {
    return xctArg(args, 1n);
  } else if ((al_truthy(xavStrStartsWithP(name, "rt_fbip_")) &&
    (al_equal(kind, "vntt") ||
      al_equal(kind, "vpqmul") ||
      al_equal(kind, "vecc") ||
      al_equal(kind, "sbstr") ||
      al_equal(kind, "sbpush-str") ||
      al_equal(kind, "sbpush-slice") ||
      al_equal(kind, "argon2-fill") ||
      al_equal(kind, "sslot-seal-into") ||
      al_equal(kind, "sslot-open-into") ||
      al_equal(kind, "sslot-ecb-into") ||
      al_equal(kind, "sslot-quic-seal") ||
      al_equal(kind, "sslot-quic-open")))) {
    return xctSec();
  } else {
    return null;
  }
}

/**
 * Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
 * span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xcbRtZcFfiUnkWrite(c, st, name, args, where) {
  const d = xctMk(true, 0n, 0n, null, null, xctUnkRs(), null);
  const hasTc = xcbZcFfiOutHasTcP(name, args);
  const disj = ((!al_truthy(hasTc)) ? xcbZcFfiDisjointP(c, name, args) : null);
  if (al_truthy(disj)) {
    return [xcbSticky(c, "unkptr", true), xcbDropSv(st)];
  } else if (al_truthy(hasTc)) {
    return xcbUnkStore(xcbTcStoreCheck(c, null, 8n, d, where), st, d);
  } else {
    return xcbUnkStore(c, st, d);
  }
}

/**
 * True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
 * entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @returns {boolean} */
function xcbZcFfiDisjointP(c, name, args) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 2n), xctArg(args, 3n));
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_init")) || al_truthy(xavStrEndsWithP(name, "_ctx_wipe")))) {
    return xcbZcFfiCtxOkP(c, xctArg(args, 0n), xcbZcFfiCtxNeed(name));
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
    al_truthy(xavStrEndsWithP(name, "_ctx_hp_mask")))) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 3n), xctArg(args, 4n));
  } else if ((al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_chacha20_hp_mask") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand"))) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 4n), xctArg(args, 5n));
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 5n), xctArg(args, 6n));
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 6n), xctArg(args, 7n));
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 7n), xctArg(args, 8n));
  } else if (al_truthy(xavStrEndsWithP(name, "_ctx_seal"))) {
    return (
      al_truthy(xcbZcFfiSpanOkP(c, xctArg(args, 7n), xctArg(args, 8n)))
        ? xcbZcFfiSpanOkP(c, xctArg(args, 9n), xctArg(args, 10n))
        : null
    );
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_open")) ||
    al_truthy(xavStrEndsWithP(name, "_ctx_open_noclobb")))) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 9n), xctArg(args, 10n));
  } else if (al_truthy(xavStrEndsWithP(name, "_seal"))) {
    return (
      al_truthy(xcbZcFfiSpanOkP(c, xctArg(args, 8n), xctArg(args, 9n)))
        ? xcbZcFfiSpanOkP(c, xctArg(args, 10n), xctArg(args, 11n))
        : null
    );
  } else if ((al_truthy(xavStrEndsWithP(name, "_open")) || al_truthy(xavStrEndsWithP(name, "_open_noclobb")))) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 10n), xctArg(args, 11n));
  } else {
    return null;
  }
}

/** True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`. */
/** @param {XctAmap} m @param {string} want @returns {boolean} */
function xcbMnamesHasValP(m, want) {
  return (
    mapp(m)
      ? xavListAnyP(
        ((k) => {
          return al_equal((m.get(k) ?? null), want);
        }),
        mapKeys(m)
      )
      : null
  );
}

/** Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`). */
// local
/** @param {bigint} u */
function xcbTightenUub(v, u) {
  if (((!(v === null)) && (!al_truthy(xctS(v))) && al_truthy(xctScalarP(v)))) {
    const old = xctUub(v);
    const nu = ((numberp(old) && (old < u)) ? old : u);
    const v1 = mapPut(xctWithNn(v), 12n, nu);
    if ((nu <= 2147483649n)) {
      return mapPut(v1, 4n, true);
    } else {
      return v1;
    }
  } else {
    return v;
  }
}

/** Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`. */
function xcbApplyDiz(st, sp, vn) {
  if ((vn === null)) {
    return st;
  } else {
    const diz = ((al_at(st, 3n)).get(("diz:" + al_str(vn))) ?? null);
    const st1 = ((mapp(diz) && (al_len(diz) > 0n)) ? xcbSetDi(st, xctDiUnion(xcbDi(st), diz)) : st);
    const auz = ((al_at(st1, 3n)).get(("auz:" + al_str(vn))) ?? null);
    if ((!pairp(auz))) {
      return st1;
    } else {
      return xavListFold(
        ((acc, e) => {
          const cvn = head(e);
          const u = tail(e);
          if ((stringp(cvn) && numberp(u))) {
            return xcbVnMap(
              acc,
              sp,
              cvn,
              ((v) => {
                return xcbTightenUub(v, u);
              })
            );
          } else {
            return acc;
          }
        }),
        st1,
        auz
      );
    }
  }
}

/**
 * Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
 * or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
 */
// local
/** @returns {bigint} */
function xctVtypeBytes(tform) {
  if ((pairp(tform) && al_equal(xavAirId(head(tform)), "type") && pairp(tail(tform)))) {
    const vt = head(tail(tform));
    const vk = (pairp(vt) ? xavAirId(head(vt)) : "");
    if ((pairp(vt) &&
      (al_equal(vk, "v") || al_equal(vk, "vec")) &&
      (xavListLen(vt) === 3n) &&
      al_truthy(fixnump(nth(2n, vt))) &&
      (nth(2n, vt) > 0n) &&
      (nth(2n, vt) <= 64n))) {
      const el = xavAirId(nth(1n, vt));
      const eb = ((al_equal(el, "i8") || al_equal(el, "u8")) ? 1n : ((al_equal(el, "i16") || al_equal(el, "u16")) ? 2n : ((al_equal(el, "i32") || al_equal(el, "u32") || al_equal(el, "f32")) ? 4n : ((al_equal(el, "i64") ||
        al_equal(el, "u64") ||
        al_equal(el, "f64") ||
        al_equal(el, "val") ||
        al_equal(el, "ptr")) ? 8n : 0n))));
      const w = ((eb > 0n) ? al_wrap((eb * nth(2n, vt))) : 0n);
      if (((w === 8n) || (w === 16n) || (w === 32n) || (w === 64n))) {
        return w;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width. */
/** @param {XaiCfgMap} c @param {readonly unknown[]} dsts @param {readonly unknown[]} args @returns {XaiCfgMap} */
function xctEvalVload(c, dsts, args) {
  if ((xavListLen(args) < 3n)) {
    return xctViol(c, (xctWhere(c) + ": malformed v.load arity (fail closed)"));
  } else {
    const base = xctOpnd(c, nth(1n, args));
    const off = xctOpnd(c, nth(2n, args));
    const w = xctVtypeBytes(nth(0n, args));
    if ((!(al_truthy(xctAllP([base, off]))))) {
      return c;
    } else if ((w <= 0n)) {
      return xctViol(c, (xctWhere(c) + ": unrecognized vector type in v.load (fail closed)"));
    } else {
      const c1 = xctAddrCheck(c, "v.load", base, xctConst(0n), off);
      const ids0 = xctBaseIds(base);
      const disp = xctDispOf(nth(2n, args));
      const dynD = al_bool((disp === null));
      const raw = xctObjrel(base, disp, null, null);
      const orel = xctOrelW(raw, w);
      const [oerr, alw] = xctAllocaAccessCheck(c1, ids0, base, dynD, (al_truthy(dynD) ? off : null), 1n, (al_truthy(dynD) ? 0n : disp), raw, w);
      const c1b = ((oerr === null) ? c1 : xctViol(c1, (xctWhere(c1) + ": " + oerr)));
      const rids = (al_truthy(alw) ? cons("unk", xcbAllocaAllIds(c1b, ids0)) : ids0);
      const [s, _fx] = xctRgReadLoop(c1b, rids, (al_truthy(alw) ? null : orel), null, true);
      return xctDefDsts(c1b, dsts, xctMk(s, 0n, 0n, null, null, null, null));
    }
  }
}

/** Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint. */
/** @param {XaiCfgMap} c @param {readonly unknown[]} args @returns {XaiCfgMap} */
function xctEvalVstore(c, args) {
  if ((xavListLen(args) < 4n)) {
    return xctViol(c, (xctWhere(c) + ": malformed v.store arity (fail closed)"));
  } else {
    const base = xctOpnd(c, nth(1n, args));
    const off = xctOpnd(c, nth(2n, args));
    const val = xctOpnd(c, nth(3n, args));
    const w = xctVtypeBytes(nth(0n, args));
    if ((!(al_truthy(xctAllP([base, off, val]))))) {
      return c;
    } else if ((w <= 0n)) {
      return xctViol(c, (xctWhere(c) + ": unrecognized vector type in v.store (fail closed)"));
    } else {
      const c1 = xctAddrCheck(c, "v.store", base, xctConst(0n), off);
      const ids0 = xctBaseIds(base);
      const disp = xctDispOf(nth(2n, args));
      const dynD = al_bool((disp === null));
      const raw = xctObjrel(base, disp, null, null);
      const orel = xctOrelW(raw, w);
      const [oerr, alw] = xctAllocaAccessCheck(c1, ids0, base, dynD, (al_truthy(dynD) ? off : null), 1n, (al_truthy(dynD) ? 0n : disp), raw, w);
      const c1b = ((oerr === null) ? c1 : xctViol(c1, (xctWhere(c1) + ": " + oerr)));
      const wids = (al_truthy(alw) ? cons("unk", xcbAllocaAllIds(c1b, ids0)) : ids0);
      return xctRgWriteLoop(c1b, wids, (al_truthy(alw) ? null : orel), xctStoreTaint(c1b, val), null);
    }
  }
}

/**
 * Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
 * rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtExtProbeApply(c, name, args, where) {
  if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
    return [xctViol(c, (where + ": external C call " + name + " forbidden outside --ct-rt (fail closed)")), xctTop(), null];
  } else if (al_equal(name, "getenv")) {
    const a0 = xctArg(args, 0n);
    const c1 = xctNeedPub(c, a0, "name pointer passed to getenv", where);
    const c2 = ((!(xctSo(a0) === null)) ? xctViol(c1, (where + ": stack pointer passed to getenv (fail closed)")) : ((!al_truthy(xctZcAttrPtrP(a0))) ? xctViol(c1, (where + ": unattributed pointer passed to getenv (fail closed)")) : (al_truthy(xctReachSecretP(c1, a0)) ? xctViol(c1, (where + ": secret string content passed to getenv (fail closed)")) : c1)));
    return [c2, xctPtrAv("const", "obj"), true];
  } else if (al_equal(name, "getauxval")) {
    const a0 = xctArg(args, 0n);
    const c1 = xctNeedPub(c, a0, "type passed to getauxval", where);
    const c2 = (
      al_truthy(xctReachSecretP(c1, a0))
        ? xctViol(c1, (where + ": secret input passed to getauxval (fail closed)"))
        : c1
    );
    return [c2, xctPub(), true];
  } else {
    return [xctViol(c, (where + ": unaudited external C call " + name + " (fail closed)")), xctTop(), null];
  }
}

/** Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode. */
/** @param {XaiCfgMap} c @param {readonly unknown[]} dsts @param {readonly unknown[]} args @returns {XaiCfgMap} */
function xctEvalExtRaw(c, dsts, args) {
  const name = xctSymName(head(args));
  const avs = xctOpnds(c, tail(tail(args)));
  const where = xctWhere(c);
  if ((!al_truthy(xctAllP(avs)))) {
    return c;
  } else if ((name === null)) {
    return xctViol(c, (where + ": indirect call.ext.raw (fail closed)"));
  } else {
    const [c2, r, _h] = xctRtExtProbeApply(c, name, avs, where);
    return xctDefDsts(c2, dsts, r);
  }
}

/** True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`). */
// local
/** @returns {boolean} */
function xctZcAttrPtrP(v) {
  const rs = ((v === null) ? null : xctRs(v));
  return (
    (!(v === null))
      ? (
        (xctSo(v) === null)
          ? (
            (!(rs === null))
              ? xavListAllP(
                ((id) => {
                  return (al_bool((!(al_equal(id, "unk")))) && al_bool((!(al_equal(id, "tcb")))));
                }),
                mapKeys(rs)
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
 * non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
 */
// local
/** @returns {boolean} */
function xctZcProvenPtrP(v) {
  const po = ((v === null) ? null : xctPo(v));
  const lo = xctPoLb(po);
  const hi = xctPoUb(po);
  return (al_truthy(xctZcAttrPtrP(v)) ? (numberp(lo) && (al_bool((lo >= 0n)) && numberp(hi))) : null);
}

/** Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved. */
// local
/** @param {bigint} lim */
function xctZcLenUb(v, lim) {
  if ((v === null)) {
    return null;
  } else if ((al_truthy(xctKnownP(v)) && (xctKo(v) >= 0n) && (xctKo(v) <= lim))) {
    return xctKo(v);
  } else if ((al_truthy(xctNn(v)) &&
    al_truthy(xctScalarP(v)) &&
    numberp(xctMaxOf(v)) &&
    (xctMaxOf(v) >= 0n) &&
    (xctMaxOf(v) <= lim))) {
    return xctMaxOf(v);
  } else {
    return null;
  }
}

/**
 * True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
 * whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
 */
// local
/** @returns {boolean} */
function xctZcSpanBoundP(pv, nbytes) {
  return (
    al_truthy(xctZcProvenPtrP(pv))
      ? (
        al_truthy(fixnump(nbytes))
          ? (al_bool((nbytes >= 0n)) && al_bool((!(xcbFxAdd(xctPoUb(xctPo(pv)), nbytes) === null))))
          : null
      )
      : null
  );
}

/** Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`. */
// local
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {bigint} off @param {string} name @param {string} where */
function xctZcCtxWord(c, ids, off, name, where) {
  const fv = xctFldLoad(c, ids, off, 8n);
  if ((fv === null)) {
    return [xctViol(
      c,
      (where + ": unverified or missing ctx[" + al_str(off) + "] word passed to " + name + " (fail closed)")
    ), xctTop(), null];
  } else if (al_truthy(xctS(fv))) {
    return [xctViol(
      c,
      (where + ": secret ctx[" + al_str(off) + "] metadata word passed to " + name + " (fail closed)")
    ), fv, null];
  } else {
    return [c, fv, true];
  }
}

/** Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`. */
// local
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {readonly unknown[]} offs @param {string} name @param {string} where @param {XctAmap} wm @param {boolean} ok */
function xctZcCtxCheck(c, ids, offs, name, where, wm, ok) {
  if ((offs === null)) {
    return [c, wm, ok];
  } else {
    const [c1, v, wok] = xctZcCtxWord(c, ids, head(offs), name, where);
    return xctZcCtxCheck(c1, ids, tail(offs), name, where, mapPut(wm, head(offs), v), (al_truthy(ok) ? wok : null));
  }
}

/**
 * True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
 * single `--ct-leaf`-audited MAC verdict branch.
 */
// local
/** @param {string} fn @returns {boolean} */
function xctZcHwOpenOwnerP(fn) {
  return (
    al_equal(fn, "rt_zc_aes_gcm_open_k") ||
    (
      al_equal(fn, "rt_zc_aes128_gcm_open_ctx") ||
      (
        al_equal(fn, "rt_zc_aes256_gcm_open_ctx") ||
        (
          al_equal(fn, "rt_zc_aes_gcm_open_noclobb_k") ||
          (
            al_equal(fn, "rt_zc_aes128_gcm_open_noclobb_ctx") ||
            (
              al_equal(fn, "rt_zc_aes256_gcm_open_noclobb_ctx") ||
              (
                al_equal(fn, "rt_zc_aes_gcm_ctx_open_k") ||
                (
                  al_equal(fn, "rt_zc_aes128_gcm_ctx_open_ctx") ||
                  (
                    al_equal(fn, "rt_zc_aes256_gcm_ctx_open_ctx") ||
                    (
                      al_equal(fn, "rt_zc_aes_gcm_ctx_open_noclobb_k") ||
                      (
                        al_equal(fn, "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") ||
                        (
                          al_equal(fn, "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") ||
                          (
                            al_equal(fn, "rt_zc_cc_aead_hw") ||
                            (
                              al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx") ||
                              al_equal(fn, "rt_zc_chacha20_poly1305_open_noclobb_ctx")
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

/** Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil. */
/** @param {XaiCfgMap} c @param {string} role @param {string} name @returns {(string | null)} */
function xctZcBufAllocaErr(c, pv, nbytes, role, name) {
  const alsz = (c.get("alsz") ?? null);
  if (((alsz === null) || (xctRs(pv) === null))) {
    return null;
  } else {
    const po = xctPo(pv);
    const lo = xctPoLb(po);
    const hi = xctPoUb(po);
    return xavListFold(
      ((acc, id) => {
        if ((!(acc === null))) {
          return acc;
        } else {
          const sz = (alsz.get(id) ?? null);
          if ((!numberp(sz))) {
            return null;
          } else {
            const hiEnd = ((numberp(hi) && al_truthy(fixnump(nbytes)) && (nbytes >= 0n)) ? xcbFxAdd(hi, nbytes) : null);
            if (((!numberp(lo)) || (lo < 0n) || (hiEnd === null) || (hiEnd > sz))) {
              return (role + " buffer into l.alloca region " + id + " (size " + al_str(sz) + ") not proven in-bounds in " + name + " (fail closed)");
            } else {
              return null;
            }
          }
        }
      }),
      null,
      mapKeys(xctRs(pv))
    );
  }
}

/** Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`. */
// local
function xctZcEcbModes(cmv) {
  if ((al_truthy(xctS(cmv)) || (!al_truthy(xctHz(cmv))) || (!((xctKz(cmv) & 65528n) === 65528n)))) {
    return null;
  } else {
    const kz = xctKz(cmv);
    const ko = xctKo(cmv);
    const poss = xavListFold(
      ((acc, m) => {
        if ((((m & kz) === 0n) && ((m & ko) === ko))) {
          return cons(m, acc);
        } else {
          return acc;
        }
      }),
      null,
      [7n, 6n, 5n, 4n, 3n, 2n, 1n, 0n]
    );
    if (((!(poss === null)) &&
      al_truthy(xavListAllP(
        ((m) => {
          return (al_bool((m === 0n)) || (al_bool((m === 2n)) || (al_bool((m === 3n)) || al_bool((m === 6n)))));
        }),
        poss
      )))) {
      return poss;
    } else {
      return null;
    }
  }
}

/**
 * True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
 * or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
 */
// local
/** @param {XaiCfgMap} c @param {bigint} need @returns {boolean} */
function xctZcSrcSpanProvenP(c, pv, need) {
  return (
    al_truthy(xctZcSpanBoundP(pv, need))
      ? al_or(
        xcbZcFfiCtxOkP(c, pv, need),
        () => (() => {
          const alsz = (c.get("alsz") ?? null);
          const hi = xctPoUb(xctPo(pv));
          return (
            (!(alsz === null))
              ? (
                numberp(hi)
                  ? (() => {
                    const hend = xcbFxAdd(hi, need);
                    return (
                      (!(hend === null))
                        ? xavListAllP(
                          ((id) => {
                            const sz = (alsz.get(id) ?? null);
                            return (numberp(sz) && al_bool((hend <= sz)));
                          }),
                          mapKeys(xctRs(pv))
                        )
                        : null
                    );
                  })()
                  : null
              )
              : null
          );
        })()
      )
      : null
  );
}

/**
 * Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
 * fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
 */
// local
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {XaiStrList} excl @returns {XaiStrList} */
function xctZcWidenOtherAllocas(c, ids, excl) {
  const alsz = (c.get("alsz") ?? null);
  if ((alsz === null)) {
    return ids;
  } else {
    return xavListFold(
      ((acc, id) => {
        if ((!(member(id, excl) === null))) {
          return acc;
        } else {
          return cons(id, acc);
        }
      }),
      ids,
      mapKeys(alsz)
    );
  }
}

/**
 * Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
 * Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcEcbHw(c, name, args, where) {
  const ctx = xctArg(args, 0n);
  const c1 = xctNeedPub(c, ctx, ("ctx pointer passed to " + name), where);
  const ctxOk = (al_equal(xctPo(ctx), 0n) ? xctZcAttrPtrP(ctx) : null);
  const ctxAe = (al_truthy(ctxOk) ? xctZcBufAllocaErr(c1, ctx, 40n, "ctx", name) : null);
  const c2 = ((!al_truthy(ctxOk)) ? xctViol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) : ((!(ctxAe === null)) ? xctViol(c1, (where + ": " + ctxAe)) : c1));
  if (((!al_truthy(ctxOk)) || (!(ctxAe === null)))) {
    return [c2, xctSec()];
  } else {
    const [c3, wm, ok] = xctZcCtxCheck(c2, xctBaseIds(ctx), [0n, 8n, 16n, 24n, 32n], name, where, new Map(), true);
    if ((!al_truthy(ok))) {
      return [c3, xctSec()];
    } else {
      const kp = (wm.get(0n) ?? null);
      const ip = (wm.get(8n) ?? null);
      const op = (wm.get(16n) ?? null);
      const cep = (wm.get(24n) ?? null);
      const cmv = (wm.get(32n) ?? null);
      const ms = xctZcEcbModes(cmv);
      const klen = (al_equal(name, "rt_aead_aes256_ecb_hw") ? 32n : 16n);
      const csz = (al_equal(name, "rt_aead_aes256_ecb_hw") ? 304n : 240n);
      if ((ms === null)) {
        return [xctViol(
          c3,
          (where + ": unsupported or non-constant cache_mode passed to " + name + " (fail closed)")
        ), xctSec()];
      } else {
        const has0 = al_bool((!(member(0n, ms) === null)));
        const has2 = al_bool((!(member(2n, ms) === null)));
        const has3 = al_bool((!(member(3n, ms) === null)));
        const has6 = al_bool((!(member(6n, ms) === null)));
        const hasEnc = (al_truthy(has0) ? has0 : (al_truthy(has2) ? has2 : has6));
        const hasC = (al_truthy(has2) ? has2 : (al_truthy(has3) ? has3 : has6));
        const hasK = (al_truthy(has0) ? has0 : has3);
        const outN = ((al_truthy(has0) || al_truthy(has2)) ? 16n : 5n);
        const oOk = ((!al_truthy(hasEnc)) ? true : xctZcSpanBoundP(op, outN));
        const iOk = ((!al_truthy(hasEnc)) ? true : xctZcSpanBoundP(ip, 16n));
        const cOk = ((!al_truthy(hasC)) ? true : xctZcSpanBoundP(cep, csz));
        const kOk = ((!al_truthy(hasK)) ? true : xctZcSpanBoundP(kp, klen));
        const oAe = (al_truthy(hasEnc) ? xctZcBufAllocaErr(c3, op, outN, "out", name) : null);
        const iAe = (al_truthy(hasEnc) ? xctZcBufAllocaErr(c3, ip, 16n, "in", name) : null);
        const cAe = (al_truthy(hasC) ? xctZcBufAllocaErr(c3, cep, csz, "cache", name) : null);
        const kAe = (al_truthy(hasK) ? xctZcBufAllocaErr(c3, kp, klen, "key", name) : null);
        const c4a = (
          al_truthy(oOk)
            ? c3
            : xctViol(c3, (where + ": unattributed out pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c4b = (
          al_truthy(cOk)
            ? c4a
            : xctViol(c4a, (where + ": unattributed cache_ptr in ctx passed to " + name + " (fail closed)"))
        );
        const c4c = (
          al_truthy(kOk)
            ? c4b
            : xctViol(c4b, (where + ": unattributed key pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c4d = (
          al_truthy(iOk)
            ? c4c
            : xctViol(c4c, (where + ": unattributed in pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c4e = ((oAe === null) ? c4d : xctViol(c4d, (where + ": " + oAe)));
        const c4f = ((iAe === null) ? c4e : xctViol(c4e, (where + ": " + iAe)));
        const c4g = ((cAe === null) ? c4f : xctViol(c4f, (where + ": " + cAe)));
        const c4 = ((kAe === null) ? c4g : xctViol(c4g, (where + ": " + kAe)));
        const kSpan = (al_truthy(kOk) ? ((kAe === null) ? xctZcSrcSpanProvenP(c4, kp, klen) : null) : null);
        const kIds = (
          (al_truthy(kOk) && (kAe === null))
            ? xctBaseIds(kp)
            : cons("unk", xcbAllocaAllIds(c4, xctBaseIds(kp)))
        );
        const ctxIds = xctBaseIds(ctx);
        const cWids = ((!al_truthy(cOk)) ? cons("unk", xctZcWidenOtherAllocas(c4, xctBaseIds(cep), ctxIds)) : ((!(cAe === null)) ? xctZcWidenOtherAllocas(c4, xctBaseIds(cep), ctxIds) : xctBaseIds(cep)));
        const [ks0, _kfx] = (al_truthy(has3) ? xctRgReadLoop(c4, kIds, null, null, true) : [null, null]);
        const c5 = (
          al_truthy(has3)
            ? xctRgWriteLoop(c4, cWids, null, ((!al_truthy(kSpan)) ? true : ks0), null)
            : c4
        );
        if ((!al_truthy(hasEnc))) {
          return [c5, xctConst(0n)];
        } else {
          const srcOk = (
            al_truthy(iOk)
              ? (
                (iAe === null)
                  ? (
                    al_truthy((
                      (!(al_truthy(has2) || al_truthy(has6)))
                        ? true
                        : (al_truthy(cOk) ? al_bool((cAe === null)) : null)
                    ))
                      ? ((!al_truthy(has0)) ? true : (al_truthy(kOk) ? al_bool((kAe === null)) : null))
                      : null
                  )
                  : null
              )
              : null
          );
          const srcSpan = (
            al_truthy(srcOk)
              ? (
                al_truthy(xctZcSrcSpanProvenP(c5, ip, 16n))
                  ? (
                    al_truthy(((!(al_truthy(has2) || al_truthy(has6))) ? true : xctZcSrcSpanProvenP(c5, cep, csz)))
                      ? ((!al_truthy(has0)) ? true : xctZcSrcSpanProvenP(c5, kp, klen))
                      : null
                  )
                  : null
              )
              : null
          );
          const inIds0 = append(
            xctBaseIds(ip),
            append(
              ((al_truthy(has2) || al_truthy(has6)) ? xctBaseIds(cep) : null),
              (al_truthy(has0) ? xctBaseIds(kp) : null)
            )
          );
          const inIds = (al_truthy(srcOk) ? inIds0 : cons("unk", xcbAllocaAllIds(c5, inIds0)));
          const oWids = ((!al_truthy(oOk)) ? cons("unk", xctZcWidenOtherAllocas(c5, xctBaseIds(op), ctxIds)) : ((!(oAe === null)) ? xctZcWidenOtherAllocas(c5, xctBaseIds(op), ctxIds) : xctBaseIds(op)));
          const [cs0, _cfx] = xctRgReadLoop(c5, inIds, null, null, true);
          return [xctRgWriteLoop(c5, oWids, null, ((!al_truthy(srcSpan)) ? true : cs0), null), xctConst(0n)];
        }
      }
    }
  }
}

/**
 * Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
 * ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
 * Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
 */
/** @param {XaiCfgMap} c @param {boolean} gcmP @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcAeadHw(c, gcmP, name, args, where) {
  const ctx = xctArg(args, 0n);
  const c1 = xctNeedPub(c, ctx, ("ctx pointer passed to " + name), where);
  const ctxOk = (al_equal(xctPo(ctx), 0n) ? xctZcAttrPtrP(ctx) : null);
  const ctxSz = (al_truthy(gcmP) ? 112n : 88n);
  const ctxAe = (al_truthy(ctxOk) ? xctZcBufAllocaErr(c1, ctx, ctxSz, "ctx", name) : null);
  const c2 = ((!al_truthy(ctxOk)) ? xctViol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) : ((!(ctxAe === null)) ? xctViol(c1, (where + ": " + ctxAe)) : c1));
  const offs = (
    al_truthy(gcmP)
      ? [0n, 8n, 16n, 24n, 32n, 40n, 48n, 56n, 64n, 72n, 80n, 88n, 96n, 104n]
      : [0n, 8n, 16n, 24n, 32n, 40n, 48n, 56n, 64n, 72n, 80n]
  );
  if (((!al_truthy(ctxOk)) || (!(ctxAe === null)))) {
    return [c2, xctSec()];
  } else {
    const [c3, wm, ok] = xctZcCtxCheck(c2, xctBaseIds(ctx), offs, name, where, new Map(), true);
    if ((!al_truthy(ok))) {
      return [c3, xctSec()];
    } else {
      const kp = (wm.get(0n) ?? null);
      const np = (wm.get(8n) ?? null);
      const ap = (wm.get(16n) ?? null);
      const alen = (wm.get(24n) ?? null);
      const inp = (wm.get(32n) ?? null);
      const ilen = (wm.get(40n) ?? null);
      const outp = (wm.get(48n) ?? null);
      const tagp = (wm.get(56n) ?? null);
      const isdec = (wm.get(64n) ?? null);
      const cep = (al_truthy(gcmP) ? (wm.get(88n) ?? null) : null);
      const cmv = (al_truthy(gcmP) ? (wm.get(96n) ?? null) : null);
      const cm = ((al_truthy(gcmP) && al_truthy(xctKnownP(cmv))) ? xctKo(cmv) : 0n);
      const fastLeaf = (al_equal(name, "rt_aead_aes128_gcm_fast_hw") || al_equal(name, "rt_aead_aes256_gcm_fast_hw"));
      const klen = (
        (al_equal(name, "rt_aead_aes128_gcm_hw") || al_equal(name, "rt_aead_aes128_gcm_fast_hw"))
          ? 16n
          : 32n
      );
      const decKnown = (
        al_truthy(xctKnownP(isdec))
          ? (
            (xctKo(isdec) === 0n)
              ? true
              : ((xctKo(isdec) === 1n) ? true : (al_truthy(gcmP) ? al_bool((xctKo(isdec) === 2n)) : null))
          )
          : null
      );
      const auxOk = (
        al_truthy(gcmP)
          ? (
            al_truthy(xctKnownP((wm.get(104n) ?? null)))
              ? (
                (xctKo((wm.get(104n) ?? null)) === 0n)
                  ? (
                    al_truthy(xctKnownP(cmv))
                      ? (al_truthy(fastLeaf) ? (
                        (cm === 2n)
                          ? (
                            al_truthy(xctZcAttrPtrP(cep))
                              ? (
                                al_truthy(xctKnownP((wm.get(80n) ?? null)))
                                  ? al_bool((xctKo((wm.get(80n) ?? null)) === 12n))
                                  : null
                              )
                              : null
                          )
                          : null
                      ) : ((cm === 0n) ? (al_truthy(xctKnownP(cep)) ? al_bool((xctKo(cep) === 0n)) : null) : (((cm === 2n) || (cm === 3n)) ? xctZcAttrPtrP(cep) : null)))
                      : null
                  )
                  : null
              )
              : null
          )
          : (
            al_truthy(xctKnownP((wm.get(72n) ?? null)))
              ? al_bool((xctKo((wm.get(72n) ?? null)) === 0n))
              : null
          )
      );
      if ((al_truthy(gcmP) && al_truthy(auxOk) && (cm === 3n))) {
        const cOk = xctZcSpanBoundP(cep, 1600n);
        const kOk = xctZcSpanBoundP(kp, klen);
        const cAe = xctZcBufAllocaErr(c3, cep, 1600n, "cache", name);
        const kAe = xctZcBufAllocaErr(c3, kp, klen, "key", name);
        const c4a = (
          al_truthy(cOk)
            ? c3
            : xctViol(c3, (where + ": unattributed cache pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c4b = (
          al_truthy(kOk)
            ? c4a
            : xctViol(c4a, (where + ": unattributed key pointer in ctx passed to " + name + " (fail closed)"))
        );
        const ckAe = (al_truthy(cAe) ? cAe : kAe);
        const c4 = ((ckAe === null) ? c4b : xctViol(c4b, (where + ": " + ckAe)));
        const kIds = (
          (al_truthy(kOk) && (kAe === null))
            ? xctBaseIds(kp)
            : cons("unk", xcbAllocaAllIds(c4, xctBaseIds(kp)))
        );
        const cIds = ((!al_truthy(cOk)) ? cons("unk", xcbAllocaAllIds(c4, xctBaseIds(cep))) : ((!(cAe === null)) ? xcbAllocaAllIds(c4, xctBaseIds(cep)) : xctBaseIds(cep)));
        const [cs, _cfx] = xctRgReadLoop(c4, kIds, null, null, true);
        return [xctRgWriteLoop(c4, cIds, null, cs, null), xctConst(1n)];
      } else {
        const c4a = (
          al_truthy(decKnown)
            ? c3
            : xctViol(
              c3,
              (where + ": non-constant or out-of-range isdec in ctx passed to " + name + " (fail closed)")
            )
        );
        const c4 = (
          al_truthy(auxOk)
            ? c4a
            : xctViol(
              c4a,
              (where + ": non-zero auxiliary ctx slot outside exact ZC fast path in " + name + " (fail closed)")
            )
        );
        const useCache = (al_truthy(gcmP) ? al_bool((cm === 2n)) : null);
        const nlen = (al_truthy(gcmP) ? xctZcLenUb((wm.get(80n) ?? null), 1073741824n) : 12n);
        const an = xctZcLenUb(alen, 1073741824n);
        const inN = xctZcLenUb(ilen, 1073741824n);
        const zeroA = (al_truthy(xctKnownP(alen)) ? al_bool((xctKo(alen) === 0n)) : null);
        const zeroIn = (al_truthy(xctKnownP(ilen)) ? al_bool((xctKo(ilen) === 0n)) : null);
        const dstOk = (al_truthy(xctZcSpanBoundP(outp, inN)) ? xctZcSpanBoundP(tagp, 16n) : null);
        const srcOk = (
          al_truthy((al_truthy(useCache) ? xctZcSpanBoundP(cep, 1600n) : xctZcSpanBoundP(kp, klen)))
            ? (
              al_truthy(xctZcSpanBoundP(np, nlen))
                ? (
                  al_truthy((al_truthy(zeroA) ? zeroA : xctZcSpanBoundP(ap, an)))
                    ? (al_truthy(zeroIn) ? zeroIn : xctZcSpanBoundP(inp, inN))
                    : null
                )
                : null
            )
            : null
        );
        const dstAe = al_or(
          xctZcBufAllocaErr(c4, outp, inN, "out", name),
          () => xctZcBufAllocaErr(c4, tagp, 16n, "tag", name)
        );
        const srcAe = al_or(
          (
            al_truthy(useCache)
              ? xctZcBufAllocaErr(c4, cep, 1600n, "cache", name)
              : xctZcBufAllocaErr(c4, kp, klen, "key", name)
          ),
          () => al_or(
            xctZcBufAllocaErr(c4, np, nlen, "nonce", name),
            () => al_or(
              (al_truthy(zeroA) ? null : xctZcBufAllocaErr(c4, ap, an, "aad", name)),
              () => (al_truthy(zeroIn) ? null : xctZcBufAllocaErr(c4, inp, inN, "in", name))
            )
          )
        );
        const bufAe = (al_truthy(dstAe) ? dstAe : srcAe);
        const c5a = (
          al_truthy(dstOk)
            ? c4
            : xctViol(c4, (where + ": unattributed out/tag pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c5b = (
          al_truthy(srcOk)
            ? c5a
            : xctViol(c5a, (where + ": unattributed source pointer in ctx passed to " + name + " (fail closed)"))
        );
        const c5 = ((bufAe === null) ? c5b : xctViol(c5b, (where + ": " + bufAe)));
        const kIds = (al_truthy(useCache) ? xctBaseIds(cep) : xctBaseIds(kp));
        const inIds0 = append(
          kIds,
          append(
            xctBaseIds(np),
            append(
              (al_truthy(zeroA) ? null : xctBaseIds(ap)),
              append((al_truthy(zeroIn) ? null : xctBaseIds(inp)), xctBaseIds(tagp))
            )
          )
        );
        const inIds = ((al_truthy(srcOk) && (srcAe === null)) ? inIds0 : cons("unk", xcbAllocaAllIds(c5, inIds0)));
        const outIds = ((!al_truthy(dstOk)) ? cons("unk", xcbAllocaAllIds(c5, xctBaseIds(outp))) : ((!(dstAe === null)) ? xcbAllocaAllIds(c5, xctBaseIds(outp)) : xctBaseIds(outp)));
        const tagIds = ((!al_truthy(dstOk)) ? cons("unk", xcbAllocaAllIds(c5, xctBaseIds(tagp))) : ((!(dstAe === null)) ? xcbAllocaAllIds(c5, xctBaseIds(tagp)) : xctBaseIds(tagp)));
        const [cs, _cfx] = xctRgReadLoop(c5, inIds, null, null, true);
        const c6 = xctRgWriteLoop(c5, outIds, null, cs, null);
        const openOnly = (
          al_truthy(decKnown)
            ? (al_bool((xctKo(isdec) === 1n)) || al_bool((xctKo(isdec) === 2n)))
            : null
        );
        const c7 = (al_truthy(openOnly) ? c6 : xctRgWriteLoop(c6, tagIds, null, cs, null));
        const fn = (c.get("fn") ?? null);
        const pubOpen = (
          al_truthy(openOnly)
            ? al_or(
              xctDeclassP(c, fn),
              () => (al_truthy((c.get("rt-mode") ?? null)) ? xctZcHwOpenOwnerP(fn) : null)
            )
            : null
        );
        const ret = ((al_truthy(decKnown) && (xctKo(isdec) === 0n)) ? xctConst(1n) : (al_truthy(pubOpen) ? xctMk(null, 65534n, 0n, true, true, null, null) : xctMk(true, 65534n, 0n, true, true, null, null)));
        return [c7, ret];
      }
    }
  }
}

/**
 * Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
 * requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
 * Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcShani(c, name, args, where) {
  const st = xctArg(args, 0n);
  const blk = xctArg(args, 1n);
  const nblks = xctArg(args, 2n);
  const c1 = xctNeedPub(
    xctNeedPub(
      xctNeedPub(c, st, ("state pointer passed to " + name), where),
      blk,
      ("block pointer passed to " + name),
      where
    ),
    nblks,
    ("block count passed to " + name),
    where
  );
  const stOk = xctZcSpanBoundP(st, 32n);
  const zeroB = (al_truthy(xctKnownP(nblks)) ? al_bool((xctKo(nblks) === 0n)) : null);
  const nbUb = xctZcLenUb(nblks, 16777216n);
  const blkN = ((nbUb === null) ? null : al_wrap((nbUb * 64n)));
  const blkOk = (al_truthy(zeroB) ? zeroB : xctZcSpanBoundP(blk, blkN));
  const stAe = (al_truthy(stOk) ? xctZcBufAllocaErr(c1, st, 32n, "state", name) : null);
  const blkAe = (al_truthy(zeroB) ? null : xctZcBufAllocaErr(c1, blk, blkN, "block", name));
  const c2a = (
    al_truthy(stOk)
      ? c1
      : xctViol(c1, (where + ": unattributed state pointer passed to " + name + " (fail closed)"))
  );
  const c2b = (
    al_truthy(blkOk)
      ? c2a
      : xctViol(c2a, (where + ": unattributed block pointer passed to " + name + " (fail closed)"))
  );
  const c2 = ((!(stAe === null)) ? xctViol(c2b, (where + ": " + stAe)) : ((!(blkAe === null)) ? xctViol(c2b, (where + ": " + blkAe)) : c2b));
  const rids0 = (al_truthy(zeroB) ? xctBaseIds(st) : append(xctBaseIds(st), xctBaseIds(blk)));
  const rids = (
    (al_truthy(stOk) && al_truthy(blkOk) && (stAe === null) && (blkAe === null))
      ? rids0
      : cons("unk", xcbAllocaAllIds(c2, rids0))
  );
  const wids = (
    (al_truthy(stOk) && (stAe === null))
      ? xctBaseIds(st)
      : cons("unk", xcbAllocaAllIds(c2, xctBaseIds(st)))
  );
  const [cs, _cfx] = xctRgReadLoop(c2, rids, null, null, true);
  return [xctRgWriteLoop(c2, wids, null, cs, null), xctSec()];
}

/** True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`). */
// local
/** @param {XaiCfgMap} c @returns {boolean} */
function xctZcRawbufHdrPubP(c, v) {
  return (
    al_truthy(xctZcRawbufPtrP(c, v))
      ? xavListAllP(
        ((id) => {
          return al_bool((al_at(xctRgGet(c, id), 0n) === null));
        }),
        mapKeys(xctRs(v))
      )
      : null
  );
}

/**
 * True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
 * and secret key material [32..) into validated `0P@<sz>` arg #0.
 */
// local
/** @param {string} name @returns {boolean} */
function xctZcFfiCtxInitP(name) {
  return (
    al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
    (
      al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
      (
        al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init")
      )
    )
  );
}

/**
 * Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
 * Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
 * (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
 * or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
 * output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
 */
// local
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {boolean} disj @returns {(string | null)} */
function xctZcFfiKeepCtxId(c, name, args, disj) {
  if (((!pairp(args)) ||
    (!((al_truthy(disj) && al_truthy(xctZcFfiCtxInitP(name))) || al_truthy(xctZcFfiCtxReadP(name)))))) {
    return null;
  } else {
    const a0 = xctArg(args, 0n);
    if ((!(al_truthy(xctZcRawbufHdrPubP(c, a0))))) {
      return null;
    } else {
      const ks = mapKeys(xctRs(a0));
      if ((!(pairp(ks) && (tail(ks) === null)))) {
        return null;
      } else {
        const cid = head(ks);
        if (al_truthy(xctZcFfiCtxInitP(name))) {
          return cid;
        } else {
          const n = xavListLen(args);
          if (al_truthy(xavListAnyP(
            ((idx) => {
              return (
                (idx < n)
                  ? (() => {
                    const ors = xctRs(xctArg(args, idx));
                    return (al_bool((!(ors === null))) && al_bool(ors.has(cid)));
                  })()
                  : null
              );
            }),
            xcbZcFfiOutIdxs(name)
          ))) {
            return null;
          } else {
            return cid;
          }
        }
      }
    }
  }
}

/**
 * Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
 * invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
 * and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
 */
// local
/** @param {XaiCfgMap} c @param {boolean} disj @param {(string | null)} keepCtx @returns {XaiCfgMap} */
function xctZcFfiTaintMem(c, disj, keepCtx) {
  const c1 = xavListFold(
    ((acc, id) => {
      return xctFldKill(acc, id);
    }),
    c,
    mapKeys((c.get("fld") ?? null))
  );
  const c2 = xavListFold(
    ((acc, id) => {
      const r = xctRgGet(acc, id);
      const rawP = al_equal(al_at(r, 3n), "rawbuf");
      if ((al_truthy(disj) && al_equal(id, "tcb"))) {
        return acc;
      } else if ((stringp(keepCtx) && al_equal(id, keepCtx) && al_truthy(rawP) && (al_at(r, 0n) === null))) {
        return xctRgPut(xctMarkDhdr(acc, id), id, null, true, null, "rawbuf");
      } else {
        return xctRgPut(xctMarkDhdr(acc, id), id, true, true, null, (al_truthy(rawP) ? "rawbuf" : "obj"));
      }
    }),
    c1,
    mapKeys((c1.get("store") ?? null))
  );
  const c2a = (
    al_truthy((c2.get("unkdhdr") ?? null))
      ? c2
      : mapPut(mapPut(c2, "unkdhdr", true), "sver", al_wrap((al_map_get_or(c2, "sver", 0n) + 1n)))
  );
  const c2b = (
    al_truthy((c2a.get("unkglb") ?? null))
      ? c2a
      : mapPut(mapPut(c2a, "unkglb", true), "sver", al_wrap((al_map_get_or(c2a, "sver", 0n) + 1n)))
  );
  if (al_truthy(disj)) {
    return c2b;
  } else {
    const c3 = xctRgPut(c2b, "tcb", true, true, null, "obj");
    if (al_truthy((c3.get("unkst") ?? null))) {
      return c3;
    } else {
      return mapPut(mapPut(c3, "unkst", true), "sver", al_wrap((al_map_get_or(c3, "sver", 0n) + 1n)));
    }
  }
}

/**
 * True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
 * and every target region has proven `"str"` layout).
 */
// local
/** @param {XaiCfgMap} c @returns {boolean} */
function xctCcStrBaseP(c, v) {
  const alsz = (c.get("alsz") ?? null);
  return (
    al_truthy(xctZcAttrPtrP(v))
      ? (
        al_equal(xctPo(v), 2n)
          ? xavListAllP(
            ((id) => {
              return (
                (al_bool((alsz === null)) || al_bool((!alsz.has(id)))) &&
                al_equal(al_at(xctRgGet(c, id), 3n), "str")
              );
            }),
            mapKeys(xctRs(v))
          )
          : null
      )
      : null
  );
}

/**
 * Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
 * `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
 * over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
 */
// local
/** @param {XaiCfgMap} c @param {string} role @param {string} name @param {string} where */
function xctCcStrArg(c, v, role, name, where) {
  const c1 = xctNeedPub(c, v, (role + " pointer passed to " + name), where);
  const alsz = (c1.get("alsz") ?? null);
  const attrOk = (
    al_truthy(xctZcAttrPtrP(v))
      ? (
        (alsz === null)
          ? true
          : xavListAllP(
            ((id) => {
              return al_bool((!alsz.has(id)));
            }),
            mapKeys(xctRs(v))
          )
      )
      : null
  );
  const pubProvOk = (
    al_truthy(attrOk)
      ? (
        al_equal(xctZct(v), "val0")
          ? true
          : (
            al_equal(xctPo(v), 2n)
              ? xavListAllP(
                ((id) => {
                  return (al_equal(al_at(xctRgGet(c1, id), 3n), "str") ? true : xavStrStartsWithP(id, "g:xstr_"));
                }),
                mapKeys(xctRs(v))
              )
              : null
          )
      )
      : null
  );
  if ((!al_truthy(attrOk))) {
    return [xctViol(
      c1,
      (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
    ), true];
  } else if (al_truthy(xctCcStrBaseP(c1, v))) {
    const ids = xctBaseIds(v);
    const [ms, _mfx] = xctRgReadMeta(c1, ids);
    const [cs, _cfx] = xctRgReadLoop(c1, ids, 16n, null, true);
    return [(al_truthy(ms) ? xctViol(c1, (where + ": secret string length passed to " + name)) : c1), cs];
  } else if ((!al_truthy(pubProvOk))) {
    return [xctViol(
      c1,
      (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
    ), true];
  } else {
    const [anyS, _afx] = xctRgReadLoop(c1, xctBaseIds(v), null, null, true);
    if (al_truthy(anyS)) {
      return [xctViol(
        c1,
        (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
      ), true];
    } else {
      return [c1, null];
    }
  }
}

/**
 * CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
 * requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
 */
/** @param {XaiCfgMap} c @param {boolean} xorP @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtCcStream(c, xorP, name, args, site, where) {
  const a0 = xctArg(args, 0n);
  const a1 = xctArg(args, 1n);
  const a2 = xctArg(args, 2n);
  const a3 = (al_truthy(xorP) ? xctArg(args, 3n) : null);
  const c1 = xctNeedPub(c, a1, ("counter passed to " + name), where);
  const ln = (al_truthy(xorP) ? xctLn(a3) : mapPut(new Map(), 64n, true));
  const [c2, s0] = xctCcStrArg(c1, a0, "key", name, where);
  const [c3, s2] = xctCcStrArg(c2, a2, "nonce", name, where);
  const [c4, s3] = (al_truthy(xorP) ? xctCcStrArg(c3, a3, "data", name, where) : [c3, null]);
  return [xctRgPut(c4, site, null, (al_truthy(s0) ? s0 : (al_truthy(s2) ? s2 : s3)), null, "str"), xctWithLn(xctPtrAv(site, "str"), ln)];
}

/**
 * Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
 * `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
 */
/** @param {XaiCfgMap} c @param {boolean} xorP @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcCcHw(c, xorP, name, args, where) {
  const ctx = xctArg(args, 0n);
  const c1 = xctNeedPub(c, ctx, ("ctx pointer passed to " + name), where);
  const ctxOk = (al_equal(xctPo(ctx), 0n) ? xctZcAttrPtrP(ctx) : null);
  const ctxSz = (al_truthy(xorP) ? 56n : 40n);
  const ctxAe = (al_truthy(ctxOk) ? xctZcBufAllocaErr(c1, ctx, ctxSz, "ctx", name) : null);
  const c2 = ((!al_truthy(ctxOk)) ? xctViol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) : ((!(ctxAe === null)) ? xctViol(c1, (where + ": " + ctxAe)) : c1));
  const pubOffs = (al_truthy(xorP) ? [0n, 8n, 16n, 24n, 32n, 40n, 48n] : [0n, 8n, 24n, 32n]);
  if (((!al_truthy(ctxOk)) || (!(ctxAe === null)))) {
    return [c2, xctSec()];
  } else {
    const [c3, wm, ok] = xctZcCtxCheck(c2, xctBaseIds(ctx), pubOffs, name, where, new Map(), true);
    const ctrv = (al_truthy(xorP) ? (wm.get(16n) ?? null) : xctFldLoad(c3, xctBaseIds(ctx), 16n, 8n));
    const ctrMiss = al_bool((ctrv === null));
    const c3b = (
      al_truthy(ctrMiss)
        ? xctViol(c3, (where + ": unverified or missing ctx[16] word passed to " + name + " (fail closed)"))
        : c3
    );
    if (((!al_truthy(ok)) || al_truthy(ctrMiss))) {
      return [c3b, xctSec()];
    } else {
      const kp = (wm.get(0n) ?? null);
      const np = (wm.get(8n) ?? null);
      const outp = (wm.get((al_truthy(xorP) ? 40n : 24n)) ?? null);
      const ilen = (al_truthy(xorP) ? (wm.get(32n) ?? null) : xctConst(64n));
      const inp = (al_truthy(xorP) ? (wm.get(24n) ?? null) : null);
      const zeroIn = (al_truthy(xorP) ? (al_truthy(xctKnownP(ilen)) ? al_bool((xctKo(ilen) === 0n)) : null) : null);
      const inN = xctZcLenUb(ilen, 1073741824n);
      const dstOk = xctZcSpanBoundP(outp, inN);
      const srcOk = (
        al_truthy(xctZcSpanBoundP(kp, 32n))
          ? (
            al_truthy(xctZcSpanBoundP(np, 12n))
              ? ((!al_truthy(xorP)) ? true : (al_truthy(zeroIn) ? zeroIn : xctZcSpanBoundP(inp, inN)))
              : null
          )
          : null
      );
      const dstAe = xctZcBufAllocaErr(c3b, outp, inN, "out", name);
      const srcAe = al_or(
        xctZcBufAllocaErr(c3b, kp, 32n, "key", name),
        () => al_or(
          xctZcBufAllocaErr(c3b, np, 12n, "nonce", name),
          () => (
            (al_truthy(xorP) && (!al_truthy(zeroIn)))
              ? xctZcBufAllocaErr(c3b, inp, inN, "in", name)
              : null
          )
        )
      );
      const bufAe = (al_truthy(dstAe) ? dstAe : srcAe);
      const c4a = (
        al_truthy(dstOk)
          ? c3b
          : xctViol(c3b, (where + ": unattributed out pointer in ctx passed to " + name + " (fail closed)"))
      );
      const c4b = (
        al_truthy(srcOk)
          ? c4a
          : xctViol(c4a, (where + ": unattributed source pointer in ctx passed to " + name + " (fail closed)"))
      );
      const c4 = ((bufAe === null) ? c4b : xctViol(c4b, (where + ": " + bufAe)));
      const inIds0 = append(
        xctBaseIds(kp),
        (
          (al_truthy(xorP) && (!al_truthy(zeroIn)))
            ? append(xctBaseIds(np), xctBaseIds(inp))
            : xctBaseIds(np)
        )
      );
      const inIds = ((al_truthy(srcOk) && (srcAe === null)) ? inIds0 : cons("unk", xcbAllocaAllIds(c4, inIds0)));
      const outIds = ((!al_truthy(dstOk)) ? cons("unk", xcbAllocaAllIds(c4, xctBaseIds(outp))) : ((!(dstAe === null)) ? xcbAllocaAllIds(c4, xctBaseIds(outp)) : xctBaseIds(outp)));
      const [cs, _cfx] = xctRgReadLoop(c4, inIds, null, null, true);
      const ts = (al_truthy(cs) ? cs : xctS(ctrv));
      return [xctRgWriteLoop(c4, outIds, null, ts, null), xctConst(1n)];
    }
  }
}

/** Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12). */
// local
/** @param {string} name @returns {bigint} */
function xctZcFfiArity(name) {
  if (al_truthy(xavStrEndsWithP(name, "_wipe"))) {
    return 1n;
  } else if (al_truthy(xavStrEndsWithP(name, "_init"))) {
    return 3n;
  } else if (al_equal(name, "rt_ffi_zc_sha256")) {
    return 4n;
  } else if (al_equal(name, "rt_ffi_zc_chacha20_hp_mask")) {
    return 6n;
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return 7n;
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return 9n;
  } else if ((al_truthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
    al_truthy(xavStrEndsWithP(name, "_ctx_hp_mask")))) {
    return 5n;
  } else if ((al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand"))) {
    return 6n;
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return 8n;
  } else if ((al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_seal") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_seal") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open_noclobb"))) {
    return 11n;
  } else {
    return 12n;
  }
}

/** True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`. */
/** @param {string} kind @returns {boolean} */
function xctRtZcKindP(kind) {
  return (
    al_equal(kind, "hw-probe") ||
    (
      al_equal(kind, "zc-ecb-hw") ||
      (
        al_equal(kind, "zc-gcm-hw") ||
        (
          al_equal(kind, "zc-cc-hw") ||
          (
            al_equal(kind, "zc-cc-blk-hw") ||
            (
              al_equal(kind, "zc-cc-xor-hw") ||
              (
                al_equal(kind, "zc-shani") ||
                (
                  al_equal(kind, "zc-ffi") ||
                  (
                    al_equal(kind, "hkdf") ||
                    (
                      al_equal(kind, "wl-crypto") ||
                      (
                        al_equal(kind, "sslot-ecb") ||
                        (al_equal(kind, "sslot-ecb-word") || al_equal(kind, "sslot-ecb-into"))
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

/** Dispatch ZC/HW/HKDF/SecretSlot-ECB/wireless-crypto runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`. */
/** @param {XaiCfgMap} c @param {string} kind @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtApplyZc(c, kind, name, args, site, where) {
  if (al_equal(kind, "hw-probe")) {
    if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
      return [xctViol(c, (where + ": privileged HW probe " + name + " forbidden outside --ct-rt (fail closed)")), xctTop(), null];
    } else {
      return [xctNeedPub(c, xctArg(args, 0n), ("argument passed to " + name), where), xctPub(), true];
    }
  } else if (al_equal(kind, "zc-ecb-hw")) {
    if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
      return [xctViol(
        c,
        (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
      ), xctSec(), null];
    } else {
      const [c2, r] = xctRtZcEcbHw(c, name, args, where);
      return [c2, r, true];
    }
  } else if ((al_equal(kind, "zc-gcm-hw") || al_equal(kind, "zc-cc-hw"))) {
    if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
      return [xctViol(
        c,
        (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
      ), xctSec(), null];
    } else {
      const [c2, r] = xctRtZcAeadHw(c, al_equal(kind, "zc-gcm-hw"), name, args, where);
      return [c2, r, true];
    }
  } else if ((al_equal(kind, "zc-cc-blk-hw") || al_equal(kind, "zc-cc-xor-hw"))) {
    if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
      return [xctViol(
        c,
        (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
      ), xctSec(), null];
    } else {
      const [c2, r] = xctRtZcCcHw(c, al_equal(kind, "zc-cc-xor-hw"), name, args, where);
      return [c2, r, true];
    }
  } else if (al_equal(kind, "zc-shani")) {
    if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
      return [xctViol(
        c,
        (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
      ), xctSec(), null];
    } else {
      const [c2, r] = xctRtZcShani(c, name, args, where);
      return [c2, r, true];
    }
  } else if (al_equal(kind, "zc-ffi")) {
    const [c2, r] = xctRtZcFfi(c, name, args, where);
    return [c2, r, true];
  } else if (al_equal(kind, "hkdf")) {
    const [c2, r] = xctRtHkdf(c, name, args, site, where);
    return [c2, r, true];
  } else if (al_equal(kind, "wl-crypto")) {
    const [c2, r] = xctRtWlCrypto(c, name, args, site, where);
    return [c2, r, true];
  } else if (al_equal(kind, "sslot-ecb")) {
    const [c2, r] = xctRtSslotEcb(c, name, args, site, where);
    return [c2, r, true];
  } else if (al_equal(kind, "sslot-ecb-word")) {
    const [c2, r] = xctRtSslotEcbWord(c, name, args, where);
    return [c2, r, true];
  } else {
    const [c2, r] = xctRtSslotEcbInto(c, name, args, site, where);
    return [c2, r, true];
  }
}

/** Validate exact AIR-L operand count before Level A dispatches native HKDF, wireless crypto, SecretSlot-ECB, or `rt_ffi_zc_*`. */
/** @param {string} name @param {bigint} got @returns {(string | null)} */
function xctRtAirArityErr(name, got) {
  const want = (al_equal(name, "rt_b_bytes_hmac_sha384_init") ? 1n : (al_equal(name, "rt_b_bytes_hmac_sha384_mac") ? 2n : ((al_equal(name, "rt_b_bytes_aes128_ccm_star_seal") ||
    al_equal(name, "rt_b_bytes_aes128_ccm_star_open")) ? 5n : (al_equal(name, "rt_b_bytes_hkdf_sha256_expand") ? 3n : (al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label") ? 4n : ((al_equal(name, "rt_b_secret_slot_aes128_ecb") || al_equal(name, "rt_b_secret_slot_aes256_ecb")) ? 2n : ((al_equal(name, "rt_b_secret_slot_aes128_ecb_into") ||
    al_equal(name, "rt_fbip_secret_slot_aes128_ecb_into") ||
    al_equal(name, "rt_b_secret_slot_aes256_ecb_into") ||
    al_equal(name, "rt_fbip_secret_slot_aes256_ecb_into")) ? 4n : (al_equal(name, "rt_b_secret_slot_aes128_hp_mask5") ? 3n : (al_truthy(xavRtFfiZcPublicP(name)) ? xctZcFfiArity(name) : -1n)))))))));
  if (((want >= 0n) && (!(got === want)))) {
    return ("arity mismatch for " + name + " (expected " + al_str(want) + ", got " + al_str(got) + ", fail closed)");
  } else {
    return null;
  }
}

/**
 * CT summary for pure native `bytes-hmac-sha384-{init,mac}` (1/2 args) & `bytes-aes128-ccm-star-{seal,open}` (5 args).
 * Requires all string pointers, string lengths, and tag-len public; joins content taints into the fresh output string.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtWlCrypto(c, name, args, site, where) {
  if (al_equal(name, "rt_b_bytes_hmac_sha384_init")) {
    const a0 = xctArg(args, 0n);
    const c1 = xctNeedPub(c, a0, ("key pointer passed to " + name), where);
    const [ms, _mfx] = xctRgReadMeta(c1, xctBaseIds(a0));
    const [cs, _cfx] = xctRgReadLoop(c1, xctBaseIds(a0), 16n, null, true);
    return [xctRgPut(
      (al_truthy(ms) ? xctViol(c1, (where + ": secret key length passed to " + name)) : c1),
      site,
      null,
      cs,
      null,
      "str"
    ), xctWithLn(xctPtrAv(site, "str"), mapPut(new Map(), 128n, true))];
  } else if (al_equal(name, "rt_b_bytes_hmac_sha384_mac")) {
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const c1 = xctNeedPub(
      xctNeedPub(c, a0, ("midstate pointer passed to " + name), where),
      a1,
      ("message pointer passed to " + name),
      where
    );
    const [ms0, _mf0] = xctRgReadMeta(c1, xctBaseIds(a0));
    const [ms1, _mf1] = xctRgReadMeta(c1, xctBaseIds(a1));
    const [cs0, _cf0] = xctRgReadLoop(c1, xctBaseIds(a0), 16n, null, true);
    const [cs1, _cf1] = xctRgReadLoop(c1, xctBaseIds(a1), 16n, null, true);
    const c2 = (al_truthy(ms0) ? xctViol(c1, (where + ": secret midstate length passed to " + name)) : c1);
    const c3 = (al_truthy(ms1) ? xctViol(c2, (where + ": secret message length passed to " + name)) : c2);
    return [xctRgPut(c3, site, null, (al_truthy(cs0) ? cs0 : cs1), null, "str"), xctWithLn(xctPtrAv(site, "str"), mapPut(new Map(), 48n, true))];
  } else {
    const opn = al_equal(name, "rt_b_bytes_aes128_ccm_star_open");
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const a2 = xctArg(args, 2n);
    const a3 = xctArg(args, 3n);
    const a4 = xctArg(args, 4n);
    const c1 = xctNeedPub(
      xctNeedPub(
        xctNeedPub(
          xctNeedPub(
            xctNeedPub(c, a0, ("key pointer passed to " + name), where),
            a1,
            ("nonce pointer passed to " + name),
            where
          ),
          a2,
          ("aad pointer passed to " + name),
          where
        ),
        a3,
        ((al_truthy(opn) ? "ciphertext" : "plaintext") + " pointer passed to " + name),
        where
      ),
      a4,
      ("tag-len passed to " + name),
      where
    );
    const i0 = xctBaseIds(a0);
    const i1 = xctBaseIds(a1);
    const i2 = xctBaseIds(a2);
    const i3 = xctBaseIds(a3);
    const tknown = (
      al_truthy(xctKnownP(a4))
        ? (
          al_bool(((xctKo(a4) & 7n) === 0n)) &&
          (al_bool(((xctKo(a4) >> 3n) >= 0n)) && al_bool(((xctKo(a4) >> 3n) <= 16n)))
        )
        : null
    );
    const tv = (al_truthy(tknown) ? (xctKo(a4) >> 3n) : 0n);
    const ln = (
      ((!al_truthy(opn)) && al_truthy(tknown) && (!(xctLn(a3) === null)))
        ? al_map_fold(((m, n, _v) => {
          return mapPut(m, al_wrap((n + tv)), true);
        }), new Map(), xctLn(a3))
        : null
    );
    const [ms0, _mf0] = xctRgReadMeta(c1, i0);
    const [ms1, _mf1] = xctRgReadMeta(c1, i1);
    const [ms2, _mf2] = xctRgReadMeta(c1, i2);
    const [ms3, _mf3] = xctRgReadMeta(c1, i3);
    const [cs0, _cf0] = xctRgReadLoop(c1, i0, 16n, null, true);
    const [cs1, _cf1] = xctRgReadLoop(c1, i1, 16n, null, true);
    const [cs2, _cf2] = xctRgReadLoop(c1, i2, 16n, null, true);
    const [cs3, _cf3] = xctRgReadLoop(c1, i3, 16n, null, true);
    const ms = (al_truthy(ms0) ? ms0 : (al_truthy(ms1) ? ms1 : (al_truthy(ms2) ? ms2 : ms3)));
    const cs = (al_truthy(cs0) ? cs0 : (al_truthy(cs1) ? cs1 : (al_truthy(cs2) ? cs2 : cs3)));
    const c2 = xctRgPut(
      (al_truthy(ms) ? xctViol(c1, (where + ": secret string length passed to " + name)) : c1),
      site,
      null,
      cs,
      null,
      "str"
    );
    const ret = ((!al_truthy(opn)) ? xctWithLn(xctPtrAv(site, "str"), ln) : ((al_truthy(tknown) && (tv === 0n)) ? xctWithLn(xctPtrAv(site, "str"), xctLn(a3)) : xctJoin(xctPtrAv(site, "str"), mapPut(xctConst(7n), 0n, cs))));
    return [c2, ret];
  }
}

/**
 * Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
 * public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcFfi(c, name, args, where) {
  const n = xctZcFfiArity(name);
  const enoughP = al_bool((xavListLen(args) >= n));
  const c1 = (
    (!al_truthy(enoughP))
      ? xctViol(c, (where + ": missing arguments to " + name + " (fail closed)"))
      : xctRtZcFfiChk(c, args, 0n, n, name, where)
  );
  const hasTc = xcbZcFfiOutHasTcP(name, args);
  const disj = (al_truthy(enoughP) ? ((!al_truthy(hasTc)) ? xcbZcFfiDisjointP(c1, name, args) : null) : null);
  const keepCtx = (al_truthy(enoughP) ? xctZcFfiKeepCtxId(c1, name, args, disj) : null);
  const c2 = xctZcFfiTaintMem(c1, disj, keepCtx);
  const openP = al_or(xavStrEndsWithP(name, "_open"), () => xavStrEndsWithP(name, "_open_noclobb"));
  const secRet = (al_truthy(openP) ? al_bool((!(al_truthy(xctDeclassP(c, (c.get("fn") ?? null)))))) : null);
  return [c2, xctFixnumAv(secRet)];
}

/** CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args). */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtHkdf(c, name, args, site, where) {
  const lblP = al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label");
  const want = (al_truthy(lblP) ? 4n : 3n);
  if ((xavListLen(args) < want)) {
    return [xctViol(c, (where + ": missing arguments to " + name + " (fail closed)")), xctTop()];
  } else {
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const a2 = xctArg(args, 2n);
    const a3 = (al_truthy(lblP) ? xctArg(args, 3n) : null);
    const c1 = xctNeedPub(
      xctNeedPub(
        xctNeedPub(c, a0, ("secret pointer passed to " + name), where),
        a1,
        ("info/label pointer passed to " + name),
        where
      ),
      a2,
      ((al_truthy(lblP) ? "context pointer" : "output length") + " passed to " + name),
      where
    );
    const c2 = (al_truthy(lblP) ? xctNeedPub(c1, a3, ("output length passed to " + name), where) : c1);
    const ids0 = append(xctBaseIds(a0), xctBaseIds(a1));
    const ids = (al_truthy(lblP) ? append(ids0, xctBaseIds(a2)) : ids0);
    const ol = (al_truthy(lblP) ? a3 : a2);
    const ln = (
      (al_truthy(xctKnownP(ol)) &&
        ((xctKo(ol) & 7n) === 0n) &&
        ((xctKo(ol) >> 3n) >= 0n) &&
        ((xctKo(ol) >> 3n) <= 8160n))
        ? mapPut(new Map(), (xctKo(ol) >> 3n), true)
        : null
    );
    const [ms, _mfx] = xctRgReadMeta(c2, ids);
    const [cs, _cfx] = xctRgReadLoop(c2, ids, 16n, null, true);
    return [xctRgPut(
      (al_truthy(ms) ? xctViol(c2, (where + ": secret string length passed to " + name)) : c2),
      site,
      null,
      cs,
      null,
      "str"
    ), xctWithLn(xctPtrAv(site, "str"), ln)];
  }
}

/** CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str). */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtSslotEcb(c, name, args, site, where) {
  if ((xavListLen(args) < 2n)) {
    return [xctViol(c, (where + ": missing arguments to " + name + " (fail closed)")), xctTop()];
  } else {
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const c1 = xctNeedPub(
      xctNeedPub(c, a0, ("handle passed to " + name), where),
      a1,
      ("block pointer passed to " + name),
      where
    );
    const [ms, _mfx] = xctRgReadMeta(c1, xctBaseIds(a1));
    const c2 = (al_truthy(ms) ? xctViol(c1, (where + ": secret block length passed to " + name)) : c1);
    return [xctRgPut(c2, site, null, true, null, "str"), xctWithLn(xctPtrAv(site, "str"), mapPut(new Map(), 16n, true))];
  }
}

/**
 * CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
 * Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} site @param {string} where */
function xctRtSslotEcbInto(c, name, args, site, where) {
  if ((xavListLen(args) < 4n)) {
    return [xctViol(c, (where + ": missing arguments to " + name + " (fail closed)")), xctTop()];
  } else {
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const a2 = xctArg(args, 2n);
    const a3 = xctArg(args, 3n);
    const c1 = xctNeedPub(
      xctNeedPub(
        xctNeedPub(
          xctNeedPub(c, a0, ("dst pointer passed to " + name), where),
          a1,
          ("handle passed to " + name),
          where
        ),
        a2,
        ("src pointer passed to " + name),
        where
      ),
      a3,
      ("out-len passed to " + name),
      where
    );
    const dids = xctBaseIds(a0);
    const ids = append(dids, xctBaseIds(a2));
    const fb = xavStrStartsWithP(name, "rt_fbip_");
    const c2 = (
      al_truthy(xctRgMetaSecP(c1, ids, null))
        ? xctViol(c1, (where + ": secret length passed to " + name))
        : c1
    );
    const c3 = (al_truthy(fb) ? xctRgWriteLoop(c2, dids, 16n, true, null) : c2);
    const c4 = xctRgPut(c3, site, null, true, null, "i64vec");
    const rs = (
      al_truthy(fb)
        ? xctRsUnion(mapPut(new Map(), site, true), xctMemRs(a0))
        : mapPut(new Map(), site, true)
    );
    return [c4, xctWithLn(xctWithRs(xctPtrAv(site, "i64vec"), rs, null), xctLn(a0))];
  }
}

/**
 * CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
 * Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtSslotEcbWord(c, name, args, where) {
  if ((!(al_equal(name, "rt_b_secret_slot_aes128_hp_mask5")))) {
    return [xctViol(c, (where + ": " + name + " is not constant-time (secret-dependent boxing, fail closed)")), xctTop()];
  } else if ((xavListLen(args) < 3n)) {
    return [xctViol(c, (where + ": missing arguments to " + name + " (fail closed)")), xctTop()];
  } else {
    const a0 = xctArg(args, 0n);
    const a1 = xctArg(args, 1n);
    const a2 = xctArg(args, 2n);
    const c1 = xctNeedPub(
      xctNeedPub(
        xctNeedPub(c, a0, ("handle passed to " + name), where),
        a1,
        ("src pointer passed to " + name),
        where
      ),
      a2,
      ("offset passed to " + name),
      where
    );
    const c2 = (
      al_truthy(xctRgMetaSecP(c1, xctBaseIds(a1), null))
        ? xctViol(c1, (where + ": secret length passed to " + name))
        : c1
    );
    return [c2, xctFixnumAv(true)];
  }
}

/** True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`). */
// local
/** @param {string} name @returns {boolean} */
function xctZcFfiCtxReadP(name) {
  return al_or(
    xavStrEndsWithP(name, "_ctx_encrypt_block"),
    () => al_or(
      xavStrEndsWithP(name, "_ctx_hp_mask"),
      () => al_or(
        xavStrEndsWithP(name, "_ctx_seal"),
        () => al_or(xavStrEndsWithP(name, "_ctx_open"), () => xavStrEndsWithP(name, "_ctx_open_noclobb"))
      )
    )
  );
}

/** True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position. */
// local
/** @param {bigint} n @param {bigint} i @returns {boolean} */
function xctZcFfiPtrPosP(n, i) {
  if (((n === 7n) || (n === 9n))) {
    return (al_bool((i === 0n)) || (al_bool((i >= 3n)) && al_bool(((i & 1n) === 1n))));
  } else if (((n & 1n) === 1n)) {
    return (al_bool((i === 0n)) || al_bool(((i & 1n) === 1n)));
  } else {
    return al_bool(((i & 1n) === 0n));
  }
}

/**
 * Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
 * no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
 */
// local
/** @param {XaiCfgMap} c @param {readonly unknown[]} args @param {bigint} i @param {bigint} n @param {string} name @param {string} where @returns {XaiCfgMap} */
function xctRtZcFfiChk(c, args, i, n, name, where) {
  if ((i >= n)) {
    return c;
  } else {
    const v = xctArg(args, i);
    const c1 = xctNeedPub(c, v, ("argument #" + al_str(i) + " passed to " + name), where);
    const ctxRd = ((i === 0n) ? xctZcFfiCtxReadP(name) : null);
    const c2 = ((!(xctSo(v) === null)) ? xctViol(
      c1,
      (where + ": raw stack pointer argument #" + al_str(i) + " passed to " + name + " (fail closed)")
    ) : (al_truthy(xcaTcP(v)) ? xctViol(
      c1,
      (where + ": TCB pointer argument #" + al_str(i) + " passed to " + name + " (fail closed)")
    ) : ((al_truthy(ctxRd) &&
      al_truthy(xctReachSecretP(c1, v)) &&
      (!(al_truthy(xctZcRawbufHdrPubP(c1, v))))) ? xctViol(c1, (where + ": secret context header argument #0 passed to " + name + " (fail closed)")) : ((al_truthy(xctReachSecretP(c1, v)) &&
      (!(al_truthy(xctZcFfiPtrPosP(n, i)) && al_truthy(xctZcRawbufPtrP(c1, v))))) ? xctViol(
      c1,
      (where + ": argument #" + al_str(i) + " reaching secret heap data passed to " + name + " (fail closed)")
    ) : c1))));
    return xctRtZcFfiChk(c2, args, al_wrap((i + 1n)), n, name, where);
  }
}

/** Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8). */
/** @param {string} name @param {string} arch @returns {bigint} */
function xcbRtExtraArgN(name, arch) {
  const kind = xctRtKind(name);
  const nreg = xcbNreg(arch);
  if (al_equal(kind, "sslot-quic-seal")) {
    if ((nreg < 8n)) {
      return al_wrap((8n - nreg));
    } else {
      return 0n;
    }
  } else if ((al_equal(kind, "argon2-fill") ||
    al_equal(kind, "sslot-seal-into") ||
    al_equal(kind, "sslot-open-into") ||
    al_equal(kind, "sslot-quic-open"))) {
    if ((nreg < 7n)) {
      return al_wrap((7n - nreg));
    } else {
      return 0n;
    }
  } else if (al_equal(kind, "zc-ffi")) {
    const na = xctZcFfiArity(name);
    if ((na > nreg)) {
      return al_wrap((na - nreg));
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Accumulate `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`) in reverse, then append onto `base`. */
// local
/** @param {XaiCfgMap} c @param {bigint} i @param {bigint} k @param {string} where @param {readonly unknown[]} rev */
function xcbRtLoadExtraRev(c, st, i, k, where, rev) {
  if ((i >= k)) {
    return [c, reverse(rev)];
  } else {
    const [c1, v] = xcbTcPathLoad(c, st, al_wrap((512n + al_wrap((8n * i)))), where);
    return xcbRtLoadExtraRev(c1, st, al_wrap((i + 1n)), k, where, cons(v, rev));
  }
}

/** Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc` in O(k): `(values c args)`. */
/** @param {XaiCfgMap} c @param {bigint} i @param {bigint} k @param {string} where @param {readonly unknown[]} acc */
function xcbRtLoadExtra(c, st, i, k, where, acc) {
  const [c1, ex] = xcbRtLoadExtraRev(c, st, i, k, where, null);
  return [c1, xavAppendFast(acc, ex)];
}

/** Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order. */
// local
/** @returns {readonly unknown[]} */
function xcbScanAllocaBlks(bs, acc) {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    const b = head(bs);
    if ((pairp(b) && al_equal(xavAirId(head(b)), "block") && (xavListLen(b) >= 4n))) {
      return xcbScanAllocaBlks(tail(bs), xcbScanAllocaInsts(tail(tail(tail(b))), acc));
    } else {
      return xcbScanAllocaBlks(tail(bs), acc);
    }
  }
}

/** Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`. */
// local
/** @returns {readonly unknown[]} */
function xcbScanAllocaInsts(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const [ok, p, _err] = xavAirParseInst(head(forms));
    if ((al_truthy(ok) && al_equal(nth(1n, p), "l.alloca") && pairp(nth(2n, p)))) {
      const n = xctImm(head(nth(2n, p)));
      if (((!(n === null)) && (n > 0n))) {
        return xcbScanAllocaInsts(tail(forms), cons(cons(n, (al_wrap((n + 15n)) & -16n)), acc));
      } else {
        return xcbScanAllocaInsts(tail(forms), acc);
      }
    } else {
      return xcbScanAllocaInsts(tail(forms), acc);
    }
  }
}

/**
 * True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
 * `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
 */
// local
/** @param {XctAmap} afns @returns {boolean} */
function xcbHasTier2CallBlks(bs, afns) {
  if ((bs === null)) {
    return null;
  } else if ((pairp(head(bs)) &&
    al_equal(xavAirId(head(head(bs))), "block") &&
    (xavListLen(head(bs)) >= 4n) &&
    al_truthy((() => {
      const b0 = tail(tail(tail(head(bs))));
      const body = ((pairp(b0) && pairp(head(b0)) && al_equal(xavAirId(head(head(b0))), "attrs")) ? tail(b0) : b0);
      return xcbHasTier2CallInsts(body, afns);
    })()))) {
    return true;
  } else {
    return xcbHasTier2CallBlks(tail(bs), afns);
  }
}

/** Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout. */
// local
/** @param {XctAmap} afns @returns {boolean} */
function xcbHasTier2CallInsts(forms, afns) {
  if ((!pairp(forms))) {
    return null;
  } else {
    const [ok, p, _err] = xavAirParseInst(head(forms));
    const op = (al_truthy(ok) ? nth(1n, p) : "");
    const isC = (
      al_truthy(ok)
        ? (
          al_equal(op, "call") ||
          (al_equal(op, "call.u") || (al_equal(op, "tailcall") || al_equal(op, "tailcall.u")))
        )
        : null
    );
    const t2 = (
      al_truthy(isC)
        ? al_or(
          xavListAnyP(
            ((cl) => {
              return (
                pairp(cl)
                  ? al_or(
                    (
                      al_equal(xavAirId(head(cl)), "attr")
                        ? (
                          (xavListLen(cl) >= 3n)
                            ? (al_equal(xavAirId(nth(1n, cl)), "abi") ? xavT2ConvHasP(nth(2n, cl), "raw-f64-v2") : null)
                            : null
                        )
                        : null
                    ),
                    () => (al_equal(xavAirId(head(cl)), "attrs") ? xavT2ConvHasP(tail(cl), "raw-f64-v2") : null)
                  )
                  : null
              );
            }),
            nth(3n, p)
          ),
          () => (() => {
            const nm = (pairp(nth(2n, p)) ? xctSymName(head(nth(2n, p))) : null);
            const cf = ((nm === null) ? null : (afns.get(nm) ?? null));
            return (
              pairp(cf)
                ? xavListAnyP(
                  ((it) => {
                    return (
                      pairp(it)
                        ? (al_equal(xavAirId(head(it)), "attrs") ? xavT2ConvHasP(tail(it), "raw-f64-v2") : null)
                        : null
                    );
                  }),
                  cf
                )
                : null
            );
          })()
        )
        : null
    );
    if (al_truthy(t2)) {
      return true;
    } else {
      return xcbHasTier2CallInsts(tail(forms), afns);
    }
  }
}

/**
 * Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
 * alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
 */
// local
/** @param {boolean} a64P @returns {bigint} */
function xcbProlStart(iv, a64P) {
  const n = al_len(iv);
  const i0 = ((n > 0n) ? al_at(iv, 0n) : null);
  const hasAl = (
    pairp(i0)
      ? (
        (n > 1n)
          ? (
            al_truthy(a64P)
              ? al_eq(head(i0), sym("align32"))
              : (numberp(head(i0)) && (al_bool((head(i0) === 191n)) || al_bool((head(i0) === 267n))))
          )
          : null
      )
      : null
  );
  const eidx = (al_truthy(hasAl) ? 1n : 0n);
  const eins = ((eidx < n) ? al_at(iv, eidx) : null);
  const eok = (
    pairp(eins)
      ? (
        (xavListLen(eins) === 2n)
          ? (
            al_truthy(a64P)
              ? al_eq(head(eins), sym("lbl"))
              : (numberp(head(eins)) && al_bool((head(eins) === 0n)))
          )
          : null
      )
      : null
  );
  if ((!al_truthy(eok))) {
    return -1n;
  } else {
    return xcbProlSkipAlign(iv, al_wrap((eidx + 1n)), al_wrap((eidx + 6n)), n, a64P);
  }
}

/** Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`). */
// local
/** @param {bigint} i @param {bigint} lim @param {bigint} n @param {boolean} a64P @returns {bigint} */
function xcbProlSkipAlign(iv, i, lim, n, a64P) {
  if (((i >= n) || (i >= lim))) {
    return i;
  } else {
    const ins = al_at(iv, i);
    if ((pairp(ins) &&
      al_truthy((
        al_truthy(a64P)
          ? (
            al_eq(head(ins), sym("align32")) ||
            (al_eq(head(ins), sym("align16")) || al_eq(head(ins), sym("align")))
          )
          : (
            numberp(head(ins)) &&
            (
              al_bool((head(ins) === 51n)) ||
              (al_bool((head(ins) === 191n)) || al_bool((head(ins) === 267n)))
            )
          )
      )))) {
      return xcbProlSkipAlign(iv, al_wrap((i + 1n)), lim, n, a64P);
    } else {
      return i;
    }
  }
}

/**
 * Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
 * reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
 */
// local
/** @param {boolean} a64P @returns {bigint} */
function xcbProlFrameSz(iv, a64P) {
  const n = al_len(iv);
  const p = xcbProlStart(iv, a64P);
  if (((p < 0n) || (al_wrap((n - p)) < 2n))) {
    return -1n;
  } else if (al_truthy(a64P)) {
    const s1 = al_at(iv, p);
    const s2 = al_at(iv, al_wrap((p + 1n)));
    if ((pairp(s1) &&
      (xavListLen(s1) === 5n) &&
      al_eq(head(s1), sym("stp-pre")) &&
      al_equal(nth(1n, s1), 29n) &&
      al_equal(nth(2n, s1), 30n) &&
      al_equal(nth(3n, s1), 31n) &&
      al_equal(nth(4n, s1), -2n) &&
      pairp(s2) &&
      (xavListLen(s2) === 3n) &&
      al_eq(head(s2), sym("mov-rr")) &&
      al_equal(nth(1n, s2), 29n) &&
      al_equal(nth(2n, s2), 31n))) {
      return xcbProlA64Loop(iv, al_wrap((p + 2n)), al_wrap((p + 8n)), n, 0n);
    } else {
      return -1n;
    }
  } else {
    const s1 = al_at(iv, p);
    const s2 = al_at(iv, al_wrap((p + 1n)));
    if ((pairp(s1) &&
      (xavListLen(s1) === 2n) &&
      al_equal(nth(0n, s1), 18n) &&
      al_equal(nth(1n, s1), 5n) &&
      pairp(s2) &&
      (xavListLen(s2) === 3n) &&
      al_equal(nth(0n, s2), 1n) &&
      al_equal(nth(1n, s2), 5n) &&
      al_equal(nth(2n, s2), 4n))) {
      return xcbProlX64Loop(iv, al_wrap((p + 2n)), al_wrap((p + 8n)), n, 0n);
    } else {
      return -1n;
    }
  }
}

/** Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`. */
// local
/** @param {bigint} i @param {bigint} lim @param {bigint} n @param {bigint} acc @returns {bigint} */
function xcbProlX64Loop(iv, i, lim, n, acc) {
  if (((i >= n) || (i > lim))) {
    return acc;
  } else {
    const ins = al_at(iv, i);
    if ((pairp(ins) && al_equal(nth(0n, ins), 20n) && (xavListLen(ins) === 2n))) {
      return xcbProlX64Loop(iv, al_wrap((i + 1n)), lim, n, al_wrap((acc + 8n)));
    } else if ((pairp(ins) &&
      al_equal(nth(0n, ins), 12n) &&
      (xavListLen(ins) === 3n) &&
      al_equal(nth(1n, ins), 4n) &&
      numberp(nth(2n, ins)) &&
      (nth(2n, ins) >= 0n))) {
      return xcbProlX64Loop(iv, al_wrap((i + 1n)), lim, n, al_wrap((acc + nth(2n, ins))));
    } else {
      return acc;
    }
  }
}

/** Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`. */
// local
/** @param {bigint} i @param {bigint} lim @param {bigint} n @param {bigint} acc @returns {bigint} */
function xcbProlA64Loop(iv, i, lim, n, acc) {
  if (((i >= n) || (i > lim))) {
    return acc;
  } else {
    const ins = al_at(iv, i);
    if ((pairp(ins) &&
      al_eq(head(ins), sym("sub-i")) &&
      (xavListLen(ins) === 4n) &&
      al_equal(nth(1n, ins), 31n) &&
      al_equal(nth(2n, ins), 31n) &&
      numberp(nth(3n, ins)) &&
      (nth(3n, ins) >= 0n))) {
      return xcbProlA64Loop(iv, al_wrap((i + 1n)), lim, n, al_wrap((acc + nth(3n, ins))));
    } else if ((pairp(ins) &&
      al_eq(head(ins), sym("sub-i12")) &&
      (xavListLen(ins) === 4n) &&
      al_equal(nth(1n, ins), 31n) &&
      al_equal(nth(2n, ins), 31n) &&
      numberp(nth(3n, ins)) &&
      (nth(3n, ins) >= 0n))) {
      return xcbProlA64Loop(iv, al_wrap((i + 1n)), lim, n, al_wrap((acc + al_wrap((nth(3n, ins) * 4096n)))));
    } else {
      return acc;
    }
  }
}

/**
 * Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
 * verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
 * exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
 */
/** @param {XaiCfgMap} c @param {string} lbl @param {bigint} tot */
function xcbBuildAllocaMap(c, lbl, tot, iv) {
  if ((!(al_truthy((c.get("rt-mode") ?? null))))) {
    return [null, null, null];
  } else {
    const fname = ((c.get("mnames") ?? null).get(lbl) ?? null);
    const afns = (c.get("afns") ?? null);
    const afn = (stringp(fname) ? (afns.get(fname) ?? null) : null);
    const sizes = (
      (pairp(afn) && (xavListLen(afn) >= 4n))
        ? xcbScanAllocaBlks(tail(tail(tail(afn))), null)
        : null
    );
    if ((sizes === null)) {
      return [null, null, null];
    } else {
      const a64P = al_equal((c.get("arch") ?? null), "a64");
      const prol = xcbProlFrameSz(iv, a64P);
      if (((tot <= 0n) || (!(prol === tot)))) {
        return [null, null, ("[B] " + fname + ": MIR prologue reservation (" + al_str(prol) + ") mismatches frame metadata (" + al_str(tot) + ") for l.alloca partition (fail closed)")];
      } else if (al_truthy(xcbHasTier2CallBlks(tail(tail(tail(afn))), afns))) {
        return [null, null, ("[B] " + fname + ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)")];
      } else {
        const fpOff = (al_truthy(a64P) ? -16n : -8n);
        const base = al_wrap((fpOff - tot));
        const [am, atop] = xcbBuildAllocaLoop(sizes, base, fpOff, new Map());
        if ((am === null)) {
          return [null, null, ("[B] " + fname + ": l.alloca total size exceeds MIR frame below fp (fail closed)")];
        } else {
          return [am, atop, null];
        }
      }
    }
  }
}

/** Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`. */
// local
/** @param {readonly unknown[]} sizes @param {bigint} cur @param {bigint} fpOff @param {XctAmap} m */
function xcbBuildAllocaLoop(sizes, cur, fpOff, m) {
  if ((sizes === null)) {
    if ((cur <= fpOff)) {
      return [m, cur];
    } else {
      return [null, null];
    }
  } else {
    const p = head(sizes);
    const req = head(p);
    const stride = tail(p);
    return xcbBuildAllocaLoop(tail(sizes), al_wrap((cur + stride)), fpOff, mapPut(m, cur, req));
  }
}

/**
 * Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
 * buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
 * Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
 */
/** @param {XaiCfgMap} c @param {bigint} disp */
function xcbTryAllocaMat(c, base, disp) {
  const almap = (c.get("almap") ?? null);
  const so = xctSo(base);
  if (((almap === null) || (so === null))) {
    return [c, null];
  } else {
    const eff = xcbFxAdd(so, disp);
    const sz = ((eff === null) ? null : (almap.get(eff) ?? null));
    if ((sz === null)) {
      return [c, null];
    } else {
      const fn = (c.get("fn") ?? null);
      const id = ("al:" + fn + "@" + al_str(eff));
      const c0 = xctRgPut(c, id, true, true, null, "obj");
      const c1 = (al_truthy(xctFnRecP(c0, fn)) ? xctFldKill(c0, id) : xctFldInit(c0, id, new Map()));
      const c2 = mapPut(mapPut(c1, "alsz", mapPut(al_map_get_or(c1, "alsz", new Map()), id, sz)), "alown", mapPut(al_map_get_or(c1, "alown", new Map()), id, fn));
      return [c2, xctWithPo(xctMk(null, 0n, 0n, null, null, mapPut(new Map(), id, true), null), 0n)];
    }
  }
}

/**
 * Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
 * Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
 * flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
 * conservatively widen across all `al:...` regions and active stack slots.
 */
/** @param {XaiCfgMap} c @param {XaiStrList} ids @param {bigint} ix @param {bigint} sc @param {bigint} disp @param {bigint} w */
function xcbAllocaAccessCheck(c, ids, ab, ix, ixv, sc, disp, rawOrel, w) {
  const alsz = (c.get("alsz") ?? null);
  if (((alsz === null) ||
    (!(al_truthy(xavListAnyP(
      ((id) => {
        return al_bool(alsz.has(id));
      }),
      ids
    )))))) {
    return [null, null];
  } else if (((!al_truthy(fixnump(w))) || (w <= 0n) || (w > 65536n))) {
    return ["invalid access width on l.alloca region (fail closed)", true];
  } else {
    const po = xctPo(ab);
    const exactOff = (((ix < 0n) && numberp(rawOrel)) ? rawOrel : (((ix >= 0n) &&
      numberp(po) &&
      (sc >= 0n) &&
      (sc <= 1024n) &&
      (!(ixv === null)) &&
      al_truthy(xctKnownP(ixv))) ? (() => {
      const k = xctKo(ixv);
      const p1 = xcbFxAdd(po, disp);
      if (((p1 === null) || (k < -67108864n) || (k > 67108864n))) {
        return null;
      } else {
        return xcbFxAdd(p1, al_wrap((k * sc)));
      }
    })() : null));
    const bndHi = ((!(exactOff === null)) ? null : (((ix < 0n) && pairp(rawOrel) && numberp(tail(rawOrel)) && (head(rawOrel) >= 0n)) ? xcbFxAdd(tail(rawOrel), w) : (((ix >= 0n) &&
      numberp(xctPoLb(po)) &&
      numberp(xctPoUb(po)) &&
      (sc >= 0n) &&
      (sc <= 1024n) &&
      (!(ixv === null)) &&
      al_truthy(xctNn(ixv)) &&
      numberp(xctMaxOf(ixv)) &&
      (xctMaxOf(ixv) <= 67108864n)) ? (() => {
      const lo1 = xcbFxAdd(xctPoLb(po), disp);
      const hi1 = xcbFxAdd(xctPoUb(po), disp);
      const sw = xcbFxAdd(al_wrap((xctMaxOf(ixv) * sc)), w);
      if (((!(lo1 === null)) && (lo1 >= 0n) && (!(hi1 === null)) && (!(sw === null)))) {
        return xcbFxAdd(hi1, sw);
      } else {
        return null;
      }
    })() : null)));
    return xcbAllocaChkIds(alsz, ids, exactOff, bndHi, w, null, null);
  }
}

/** Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`. */
// local
/** @param {XaiStrList} ids @param {bigint} w @param {boolean} widen */
function xcbAllocaChkIds(alsz, ids, exactOff, bndHi, w, oerr, widen) {
  if ((ids === null)) {
    return [oerr, widen];
  } else {
    const id = head(ids);
    const sz = (alsz.get(id) ?? null);
    if ((!numberp(sz))) {
      return xcbAllocaChkIds(alsz, tail(ids), exactOff, bndHi, w, oerr, widen);
    } else if (numberp(exactOff)) {
      const eend = xcbFxAdd(exactOff, w);
      if (((exactOff < 0n) || (eend === null) || (eend > sz))) {
        return [("out-of-bounds access [" + al_str(exactOff) + ".." + al_str(((eend === null) ? exactOff : eend)) + ") on l.alloca region " + id + " (size " + al_str(sz) + ") (fail closed)"), true];
      } else {
        return xcbAllocaChkIds(alsz, tail(ids), exactOff, bndHi, w, oerr, widen);
      }
    } else if ((numberp(bndHi) && (bndHi <= sz))) {
      return xcbAllocaChkIds(alsz, tail(ids), exactOff, bndHi, w, oerr, widen);
    } else {
      return xcbAllocaChkIds(alsz, tail(ids), exactOff, bndHi, w, oerr, true);
    }
  }
}

/** Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening). */
/** @param {XaiCfgMap} c @param {XaiStrList} ids @returns {XaiStrList} */
function xcbAllocaAllIds(c, ids) {
  const alsz = (c.get("alsz") ?? null);
  if ((alsz === null)) {
    return ids;
  } else {
    return append(mapKeys(alsz), ids);
  }
}

/** True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load). */
/** @returns {boolean} */
function xcbAnyStackSecP(st) {
  return xavListAnyP(
    ((a) => {
      return xctS(((al_at(st, 2n)).get(a) ?? null));
    }),
    mapKeys(al_at(st, 2n))
  );
}

/** Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers. */
/** @param {XaiCfgMap} c @param {bigint} off @param {bigint} w @returns {(string | null)} */
function xcbAllocaSpillErr(c, off, w) {
  const altop = (c.get("altop") ?? null);
  if ((numberp(altop) && (off < altop))) {
    return ("direct stack spill [" + al_str(off) + ".." + al_str(al_wrap((off + w))) + ") overlaps l.alloca area below " + al_str(altop) + " (fail closed)");
  } else {
    return null;
  }
}

/** Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`). */
/** @param {XaiCfgMap} c @param {bigint} idx */
function xcbStepZcOps(c, st, ins, idx) {
  const op = nth(0n, ins);
  const al = xavListLen(ins);
  if (((op === 54n) || (op === 55n))) {
    if ((!(al === 1n))) {
      return [xctViol(c, (xcbWhere(c, idx) + ": malformed rep movs arity (fail closed)")), st, 3n, null];
    } else {
      const dv = xcbReg(st, 7n);
      const sv = xcbReg(st, 6n);
      const cv = xcbReg(st, 1n);
      const step = ((op === 55n) ? 8n : 1n);
      const nbytes = ((al_truthy(xctKnownP(cv)) && (xctKo(cv) >= 0n) && (xctKo(cv) <= 67108864n)) ? al_wrap((xctKo(cv) * step)) : ((al_truthy(xctNn(cv)) && numberp(xctMaxOf(cv)) && (xctMaxOf(cv) <= 67108864n)) ? al_wrap((xctMaxOf(cv) * step)) : null));
      const where = xcbWhere(c, idx);
      const c1 = xctNeedPub(
        xctNeedPub(
          xctNeedPub(c, dv, "destination pointer in rep movs", where),
          sv,
          "source pointer in rep movs",
          where
        ),
        cv,
        "count in rep movs",
        where
      );
      const tcHit = al_or(xcaTcP(dv), () => xcaTcP(sv));
      const dAe = xctZcBufAllocaErr(c1, dv, nbytes, "destination", "rep movs");
      const sAe = xctZcBufAllocaErr(c1, sv, nbytes, "source", "rep movs");
      const c2 = (al_truthy(tcHit) ? xctViol(c1, (where + ": rep movs through TCB pointer (fail closed)")) : ((!(xctSo(dv) === null)) ? xctViol(c1, (where + ": rep movs into unpartitioned stack frame (fail closed)")) : ((!(xctSo(sv) === null)) ? xctViol(c1, (where + ": rep movs from unpartitioned stack frame (fail closed)")) : ((!(dAe === null)) ? xctViol(c1, (where + ": " + dAe)) : ((!(sAe === null)) ? xctViol(c1, (where + ": " + sAe)) : c1)))));
      const [rs0, _rfx] = xctRgReadLoop(
  c2,
  ((sAe === null) ? xctBaseIds(sv) : xcbAllocaAllIds(c2, xctBaseIds(sv))),
  null,
  null,
  true
);
      const rs = (al_truthy(rs0) ? rs0 : ((!(sAe === null)) ? xcbAnyStackSecP(st) : null));
      const dids0 = xctBaseIds(dv);
      const unkD = (
        al_truthy(tcHit)
          ? tcHit
          : (
            (!(dAe === null))
              ? true
              : xavListAnyP(
                ((id) => {
                  return al_equal(id, "unk");
                }),
                dids0
              )
          )
      );
      const dids = ((!(dAe === null)) ? cons("unk", xcbAllocaAllIds(c2, dids0)) : (al_truthy(tcHit) ? cons("unk", dids0) : dids0));
      const c3 = xctRgWriteLoop(c2, dids, null, rs, null);
      const ndv = xctMk(xctS(dv), 0n, 0n, null, null, xctMemRs(dv), null);
      const nsv = xctMk(xctS(sv), 0n, 0n, null, null, xctMemRs(sv), null);
      const st1 = xcbSet(xcbSet(xcbSet(st, 1n, xctConst(0n)), 7n, ndv), 6n, nsv);
      if (al_truthy(unkD)) {
        const [c4, st4] = xcbUnkStore(c3, st1, xctMk(rs, 0n, 0n, null, null, xctUnkRs(), null));
        return [c4, st4, 0n, null];
      } else {
        return [c3, st1, 0n, null];
      }
    }
  } else if ((op === 73n)) {
    if ((!((al === 4n) &&
      al_truthy(xavRegOkP(nth(1n, ins))) &&
      al_truthy(xavI32OkP(nth(2n, ins))) &&
      al_truthy(xavRegOkP(nth(3n, ins)))))) {
      return [xctViol(c, (xcbWhere(c, idx) + ": invalid operand in lock xchg (fail closed)")), st, 3n, null];
    } else {
      const b = nth(1n, ins);
      const disp = nth(2n, ins);
      const r = nth(3n, ins);
      const [c1, old] = xcbLoad(c, st, b, -1n, disp, 8n, null, idx);
      const [c2, st2] = xcbStore(c1, st, b, -1n, disp, 8n, xcbReg(st, r), idx);
      return [c2, xcbSetVn(st2, r, old, xcbFresh(idx)), 0n, null];
    }
  } else {
    return [xctViol(c, (xcbWhere(c, idx) + ": unmodeled MIR opcode " + al_str(op) + " (fail closed)")), st, 3n, null];
  }
}

/** Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`. */
/** @param {XaiCfgMap} c @param {string} name @param {bigint} idx @param {boolean} a64P */
function xcbRtExtCall(c, st, name, idx, a64P) {
  const where = xcbWhere(c, idx);
  const args = (al_truthy(a64P) ? xcaArgAvs(st) : xcbArgAvs(st));
  const [c2, r, handled] = xctRtExtProbeApply(c, name, args, where);
  if ((!al_truthy(handled))) {
    return [c2, null];
  } else if (al_truthy(a64P)) {
    return [c2, xcbDropSv(
      xcbKillBelowSp(
        xcbDropTcWords(xcbSetFlags(xcbSet(xcbSet(xcaClobber(st, 0n), 0n, r), 30n, xctPub()), true, null)),
        xcaSp(st)
      )
    )];
  } else {
    const st2 = xcbClobber(xcbClobber(xcbDropTcWords(st), 4039n, 0n, 0n), 65535n, 16n, 0n);
    return [c2, xcbDropSv(xcbKillBelowSp(xcbSetFlags(xcbSet(st2, 0n, r), true, null), xcbSp(st2)))];
  }
}

