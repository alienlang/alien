// [Alien pure view (js) | 93 fns, 0 structs | 0 effectful]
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

/**
 * Build entry argument values, tagging exact boxed `(rawbuf, fix)` entry span pairs `(i, i+1)` with
 * `"p:arg<i>"` and `"c:arg<i>"` in slot 13 for proven-disjoint `rt_ffi_zc_*` output span verification.
 */
/** @param {XaiCfgMap} c @param {XaiStrList} kinds @param {bigint} i @param {readonly unknown[]} idxs @param {XctAmap} ovr @param {readonly unknown[]} acc */
function xctEntryArgsZc(c, kinds, i, idxs, ovr, prevId, acc) {
  if ((kinds === null)) {
    return [c, reverse(acc)];
  } else {
    const ki = head(kinds);
    const oi = (ovr.get(i) ?? null);
    const k = ((oi === null) ? ki : oi);
    const sec = xavListAnyP(
      ((j) => {
        return al_bool((j === i));
      }),
      idxs
    );
    const id = ("arg" + al_str(i));
    const pairP = (
      (prevId === null)
        ? (
          (al_equal(oi, "rawbuf-s") || al_equal(oi, "rawbuf-p"))
            ? (
              (al_equal(ki, "fix") || al_equal(ki, "val"))
                ? (
                  pairp(tail(kinds))
                    ? (
                      al_equal(head(tail(kinds)), "fix")
                        ? (
                          al_truthy((() => {
                            const on = (ovr.get(al_wrap((i + 1n))) ?? null);
                            return (al_bool((on === null)) || al_equal(on, "fix"));
                          })())
                            ? al_bool((!(al_truthy(xavListAnyP(
                              ((j) => {
                                return al_bool((j === al_wrap((i + 1n))));
                              }),
                              idxs
                            )))))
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
    const [c2, av0] = xctEntryArg(c, k, i, sec);
    const av = (al_truthy(pairP) ? mapPut(av0, 13n, ("p:" + id)) : (stringp(prevId) ? mapPut(av0, 13n, ("c:" + prevId)) : av0));
    return xctEntryArgsZc(c2, tail(kinds), al_wrap((i + 1n)), idxs, ovr, (al_truthy(pairP) ? id : null), cons(av, acc));
  }
}

/** Return the set of functions in call graph `adj` (`fn -> (list callee)`) lying on any directed cycle (`u ->+ u`). */
// local
/** @param {XctAmap} adj @returns {XctAmap} */
function xctCgRecFns(adj) {
  return xavListFold(
    ((acc, u) => {
      if (al_truthy(xctCgReachesP(adj, u, (adj.get(u) ?? null), new Map()))) {
        return mapPut(acc, u, true);
      } else {
        return acc;
      }
    }),
    new Map(),
    mapKeys(adj)
  );
}

/** True when `want` is reachable from worklist `wl` in call graph `adj` (BFS/DFS with visited map `vis`). */
// local
/** @param {XctAmap} adj @param {string} want @param {readonly unknown[]} wl @param {XctAmap} vis @returns {boolean} */
function xctCgReachesP(adj, want, wl, vis) {
  if ((wl === null)) {
    return null;
  } else {
    const v = head(wl);
    if (al_equal(v, want)) {
      return true;
    } else if (vis.has(v)) {
      return xctCgReachesP(adj, want, tail(wl), vis);
    } else {
      return xctCgReachesP(adj, want, xavAppendFast(al_map_get_or(adj, v, null), tail(wl)), mapPut(vis, v, true));
    }
  }
}

/** Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` before memoized rounds. */
/** @param {XaiCfgMap} fns @param {boolean} rtMode @returns {XctAmap} */
function xctPrecomputeRecFns(fns, rtMode) {
  const adj = xavListFold(
    ((acc, fn) => {
      const f = (fns.get(fn) ?? null);
      const bs = ((pairp(f) && (xavListLen(f) >= 4n)) ? tail(tail(tail(f))) : null);
      return mapPut(acc, fn, mapKeys(xctAirCgBlks(bs, fns, rtMode, new Map())));
    }),
    new Map(),
    mapKeys(fns)
  );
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

/** Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns`. */
/** @param {XaiCfgMap} mfns @param {boolean} a64P @returns {XctAmap} */
function xcbPrecomputeRecFns(mfns, a64P) {
  const adj = xavListFold(
    ((acc, lbl) => {
      const ent = (mfns.get(lbl) ?? null);
      const insts = ((pairp(ent) && (xavListLen(ent) >= 5n)) ? nth(4n, ent) : null);
      return mapPut(acc, lbl, mapKeys(xcbMirCgInsts(insts, mfns, a64P, new Map())));
    }),
    new Map(),
    mapKeys(mfns)
  );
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
 * `(air-fn NAME)` tags when AIR-L is present instead of silently falling back to raw GPR argument kinds.
 */
/** @param {XaiCfgMap} fns @param {string} lbl @param {boolean} allInFns */
function xcbMirAirFn(fns, byAir, fe, lbl, allInFns) {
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
  } else if ((al_truthy(xcbExactLblOkP(lbl, allInFns)) && fns.has(lbl))) {
    return [(fns.get(lbl) ?? null), null];
  } else {
    return [null, null];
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

/** Resolve the unique highest-priority MIR label matching AIR name `by-air`: `(values lbl err)`, rejecting ties. */
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {string} byAir @param {boolean} allInFns */
function xcbResolveMirLbl(mfns, mnames, labels, byAir, allInFns) {
  return xcbResolveMirLblLoop(mfns, mnames, labels, byAir, allInFns, 0n, null, null);
}

/** Pick the unique MIR label for `want`/`by-air`, checking AIR-name priority/ties before eligible raw MIR label fallback. */
/** @param {XaiCfgMap} mfns @param {XaiCfgMap} mnames @param {readonly unknown[]} labels @param {string} want @param {boolean} exactP @param {boolean} allInFns */
function xcbPickMirLbl(mfns, mnames, labels, byAir, want, exactP, allInFns) {
  if ((!(byAir === null))) {
    const [rl, re] = xcbResolveMirLbl(mfns, mnames, labels, byAir, allInFns);
    if ((!(re === null))) {
      return [null, re];
    } else if ((!(rl === null))) {
      return [rl, null];
    } else if (((!al_truthy(exactP)) &&
      mfns.has(want) &&
      (stringp(xcbMirAirTag((mfns.get(want) ?? null))) ||
        (al_truthy(xcbExactLblOkP(want, allInFns)) && al_equal((mnames.get(want) ?? null), byAir))))) {
      return [want, null];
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

/** True when `mir` and `lnames` have equal length and no explicit `(air-fn NAME)` tag contradicts its positional `lnames` entry. */
/** @param {readonly unknown[]} mir @param {readonly unknown[]} lnames @returns {boolean} */
function xcbMirPosOrderOkP(mir, lnames) {
  if (((mir === null) && (lnames === null))) {
    return true;
  } else if (((mir === null) || (lnames === null))) {
    return null;
  } else {
    const tag = xcbMirAirTag(head(mir));
    if ((stringp(tag) && (!(al_equal(tag, head(lnames)))))) {
      return null;
    } else {
      return xcbMirPosOrderOkP(tail(mir), tail(lnames));
    }
  }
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

/**
 * Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
 * (`all-in-fns` or non-`xfn_<digits>` label when positional order is absent or all untagged labels match), else positional `lnames`.
 */
/** @param {XaiCfgMap} nm @param {string} lbl @param {XaiCfgMap} fns @param {readonly unknown[]} lnames @param {boolean} allInFns @returns {XaiCfgMap} */
function xcbMirPutName(nm, lbl, fe, fns, lnames, allInFns) {
  const tag = xcbMirAirTag(fe);
  if (stringp(tag)) {
    return mapPut(nm, lbl, tag);
  } else if ((fns.has(lbl) &&
    (al_truthy(allInFns) || ((lnames === null) && (!al_truthy(xcbGenMirLblP(lbl))))))) {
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
      (al_equal(kind, "zc-gcm-hw") || (al_equal(kind, "zc-cc-hw") || al_equal(kind, "zc-shani")))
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

/** Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots). */
function xctDiInter(a, b) {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else {
    return xavListFold(
      ((acc, k) => {
        if (b.has(k)) {
          return mapPut(acc, k, true);
        } else {
          return acc;
        }
      }),
      new Map(),
      mapKeys(a)
    );
  }
}

/** Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`). */
/** @returns {XctAmap} */
function xctDiUnion(dst, src) {
  const d = (mapp(dst) ? dst : new Map());
  if ((!mapp(src))) {
    return d;
  } else {
    return xavListFold(
      ((acc, k) => {
        return mapPut(acc, k, true);
      }),
      d,
      mapKeys(src)
    );
  }
}

/** Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map). */
/** @returns {XctAmap} */
function xctDiOnly(fm) {
  if ((!mapp(fm))) {
    return new Map();
  } else {
    return xavListFold(
      ((acc, k) => {
        if (al_truthy(xavStrStartsWithP(k, "di:"))) {
          return mapPut(acc, k, true);
        } else {
          return acc;
        }
      }),
      new Map(),
      mapKeys(fm)
    );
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
        const nv = (
          (numberp(xctUub(nv0)) && (xctUub(nv0) <= 65536n))
            ? mapPut(mapPut(xctWithNn(nv0), 3n, true), 4n, true)
            : nv0
        );
        return xctRefineUFacts(tail(ks), n, vn, nv);
      } else {
        return xctRefineUFacts(tail(ks), n, vn, v);
      }
    } else {
      return xctRefineUFacts(tail(ks), n, vn, v);
    }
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

/**
 * Join of two object positions: exact match stays unchanged; two distinct exact integers widen immediately (stopping
 * `p += k` streaming pointer loops in 1 step); merging with a finite interval `(lo . hi)` up to 4096 preserves bounded
 * `l.alloca` loop offsets in Level A SSA joins without climbing on streaming pointers.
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
    if ((numberp(a) && numberp(b))) {
      return [lo];
    } else if ((numberp(ua) && numberp(ub) && (lo >= 0n))) {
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

/** Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom). */
/** @returns {string} */
function xctDiSer(m) {
  if ((m === null)) {
    return "_";
  } else if (al_eq(m, sym("bot"))) {
    return "!";
  } else {
    return xavListFold(
      ((acc, k) => {
        return (acc + ";" + k);
      }),
      "",
      mapKeys(m)
    );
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

/** Drop all `di` and `diz` entries matching prefix `pfx` from register map `regs`. */
/** @param {XctAmap} regs @param {string} pfx @returns {XctAmap} */
function xcbRegsDropDiPfx(regs, pfx) {
  const r1 = (regs.has("di") ? mapPut(regs, "di", xcbDiDropPfx((regs.get("di") ?? null), pfx)) : regs);
  const r2 = (r1.has("diz") ? mapPut(r1, "diz", xcbDiDropPfx((r1.get("diz") ?? null), pfx)) : r1);
  return r2;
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
                      ? xavListAllP(
                        ((id) => {
                          return (
                            al_bool((!(al_equal(id, "unk")))) &&
                            (
                              al_bool((!(al_equal(id, "tcb")))) &&
                              (
                                (al_bool((alsz === null)) || al_bool((!alsz.has(id)))) &&
                                al_equal(al_at(xctRgGet(c, id), 3n), "rawbuf")
                              )
                            )
                          );
                        }),
                        mapKeys(rs)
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
 * True when `(pv, cv)` is an exact, unmodified boxed entry borrowed-buffer `(ptr, cap)` span pair (`"p:arg<i>"`
 * paired with fixnum `"c:arg<i>"` on single `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_u64(pv)`
 * and `rt_ffi_val_to_i64(cv)` decode the exact caller-borrowed span validated by `rt_zc_span_bad` before any write.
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
                                              (al_bool((xavListLen(mapKeys(rs)) === 1n)) && al_bool(rs.has(id)))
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

/**
 * True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
 * entry borrowed-buffer parameter pair (proven disjoint from saved-LR slot `entry_sp - 8` and every Alien frame).
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @returns {boolean} */
function xcbZcFfiDisjointP(c, name, args) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 2n), xctArg(args, 3n));
  } else if (al_equal(name, "rt_ffi_zc_hmac_sha256")) {
    return xcbZcFfiSpanOkP(c, xctArg(args, 4n), xctArg(args, 5n));
  } else if (al_truthy(xavStrEndsWithP(name, "_seal"))) {
    return (
      al_truthy(xcbZcFfiSpanOkP(c, xctArg(args, 8n), xctArg(args, 9n)))
        ? xcbZcFfiSpanOkP(c, xctArg(args, 10n), xctArg(args, 11n))
        : null
    );
  } else if (al_truthy(xavStrEndsWithP(name, "_open"))) {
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

/** Level B helper: apply conditional zero-return definite-init map `diz:<vn>` onto `st` when `vn == 0` holds. */
function xcbApplyDiz(st, vn) {
  if ((vn === null)) {
    return st;
  } else {
    const diz = ((al_at(st, 3n)).get(("diz:" + al_str(vn))) ?? null);
    if ((mapp(diz) && (al_len(diz) > 0n))) {
      return xcbSetDi(st, xctDiUnion(xcbDi(st), diz));
    } else {
      return st;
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

/** True when every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`). */
// local
/** @returns {boolean} */
function xctZcAttrPtrP(v) {
  const rs = xctRs(v);
  return (
    (!(rs === null))
      ? xavListAllP(
        ((id) => {
          return (al_bool((!(al_equal(id, "unk")))) && al_bool((!(al_equal(id, "tcb")))));
        }),
        mapKeys(rs)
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
 * True when `fn` is one of the 5 audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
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
        (al_equal(fn, "rt_zc_cc_aead_hw") || al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx"))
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

/**
 * Exact CT summary for the `--ct-leaf`-audited GCM and ChaCha20-Poly1305 HW leaves in `--ct-rt` mode only.
 * Validates `ctx`, `outp`, `tagp`, and all input spans (`kp`, `np`, `ap`, `inp`) against `l.alloca` sizes.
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
      const decKnown = (
        al_truthy(xctKnownP(isdec))
          ? (al_bool((xctKo(isdec) === 0n)) || al_bool((xctKo(isdec) === 1n)))
          : null
      );
      const fastOk = (
        al_truthy(gcmP)
          ? (
            al_truthy(xctKnownP((wm.get(88n) ?? null)))
              ? (
                (xctKo((wm.get(88n) ?? null)) === 0n)
                  ? (
                    al_truthy(xctKnownP((wm.get(96n) ?? null)))
                      ? (
                        (xctKo((wm.get(96n) ?? null)) === 0n)
                          ? (
                            al_truthy(xctKnownP((wm.get(104n) ?? null)))
                              ? al_bool((xctKo((wm.get(104n) ?? null)) === 0n))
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
          : (
            al_truthy(xctKnownP((wm.get(72n) ?? null)))
              ? al_bool((xctKo((wm.get(72n) ?? null)) === 0n))
              : null
          )
      );
      const c4a = (
        al_truthy(decKnown)
          ? c3
          : xctViol(
            c3,
            (where + ": non-constant or out-of-range isdec in ctx passed to " + name + " (fail closed)")
          )
      );
      const c4 = (
        al_truthy(fastOk)
          ? c4a
          : xctViol(
            c4a,
            (where + ": non-zero auxiliary ctx slot outside exact ZC fast path in " + name + " (fail closed)")
          )
      );
      const dstOk = (al_truthy(xctZcAttrPtrP(outp)) ? xctZcAttrPtrP(tagp) : null);
      const klen = (al_equal(name, "rt_aead_aes128_gcm_hw") ? 16n : 32n);
      const nlen = (
        al_truthy(gcmP)
          ? (al_truthy(xctKnownP((wm.get(80n) ?? null))) ? xctKo((wm.get(80n) ?? null)) : null)
          : 12n
      );
      const an = (al_truthy(xctKnownP(alen)) ? xctKo(alen) : null);
      const inN = (al_truthy(xctKnownP(ilen)) ? xctKo(ilen) : null);
      const bufAe = al_or(
        xctZcBufAllocaErr(c4, outp, inN, "out", name),
        () => al_or(
          xctZcBufAllocaErr(c4, tagp, 16n, "tag", name),
          () => al_or(
            xctZcBufAllocaErr(c4, kp, klen, "key", name),
            () => al_or(
              xctZcBufAllocaErr(c4, np, nlen, "nonce", name),
              () => al_or(
                xctZcBufAllocaErr(c4, ap, an, "aad", name),
                () => xctZcBufAllocaErr(c4, inp, inN, "in", name)
              )
            )
          )
        )
      );
      const c5 = ((!al_truthy(dstOk)) ? xctViol(c4, (where + ": unattributed out/tag pointer in ctx passed to " + name + " (fail closed)")) : ((!(bufAe === null)) ? xctViol(c4, (where + ": " + bufAe)) : c4));
      const inIds = append(
        xctBaseIds(kp),
        append(xctBaseIds(np), append(xctBaseIds(ap), append(xctBaseIds(inp), xctBaseIds(tagp))))
      );
      const [cs, _cfx] = xctRgReadLoop(c5, inIds, null, null, true);
      const c6 = xctRgWriteLoop(c5, xctBaseIds(outp), null, cs, null);
      const openOnly = (al_truthy(decKnown) ? al_bool((xctKo(isdec) === 1n)) : null);
      const c7 = (al_truthy(openOnly) ? c6 : xctRgWriteLoop(c6, xctBaseIds(tagp), null, cs, null));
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
  const stOk = xctZcAttrPtrP(st);
  const stAe = (al_truthy(stOk) ? xctZcBufAllocaErr(c1, st, 32n, "state", name) : null);
  const blkAe = xctZcBufAllocaErr(c1, blk, (
    (al_truthy(xctKnownP(nblks)) && (xctKo(nblks) >= 0n) && (xctKo(nblks) <= 67108864n))
      ? al_wrap((xctKo(nblks) * 64n))
      : null
  ), "block", name);
  const c2 = ((!al_truthy(stOk)) ? xctViol(c1, (where + ": unattributed state pointer passed to " + name + " (fail closed)")) : ((!(stAe === null)) ? xctViol(c1, (where + ": " + stAe)) : ((!(blkAe === null)) ? xctViol(c1, (where + ": " + blkAe)) : c1)));
  const [cs, _cfx] = xctRgReadLoop(c2, append(xctBaseIds(st), xctBaseIds(blk)), null, null, true);
  return [xctRgWriteLoop(c2, xctBaseIds(st), null, cs, null), xctSec()];
}

/**
 * Conservatively record an arbitrary raw-pointer secret write from `rt_ffi_zc_*`: kills every field-tracked
 * slot and taints every non-TCB heap/global/borrowed-buffer region in `c["store"]` (preserving `"rawbuf"` kind
 * on external borrowed buffers) without poisoning `TCB[504]` stack guards or `TCB[512..]` extra-argument spill words.
 */
// local
/** @param {XaiCfgMap} c @returns {XaiCfgMap} */
function xctZcFfiTaintMem(c) {
  const c1 = xavListFold(
    ((acc, id) => {
      return xctFldKill(acc, id);
    }),
    c,
    mapKeys((c.get("fld") ?? null))
  );
  return xavListFold(
    ((acc, id) => {
      if (al_equal(id, "tcb")) {
        return acc;
      } else {
        const k = (al_equal(al_at(xctRgGet(acc, id), 3n), "rawbuf") ? "rawbuf" : "obj");
        return xctRgPut(xctMarkDhdr(acc, id), id, true, true, null, k);
      }
    }),
    c1,
    mapKeys((c1.get("store") ?? null))
  );
}

/**
 * Exact CT summary for the 8 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`):
 * requires all 4 / 6 / 12 boxed `(ptr, len)` arguments public (never secret pointers or secret lengths), conservatively
 * applies an unattributed secret memory write over all non-TCB heap/global/buffer regions (killing all `fld` slots),
 * and returns a secret fixnum on `*_open` unless explicitly `--ct-declassify`'d.
 */
/** @param {XaiCfgMap} c @param {string} name @param {readonly unknown[]} args @param {string} where */
function xctRtZcFfi(c, name, args, where) {
  const n = (al_equal(name, "rt_ffi_zc_sha256") ? 4n : (al_equal(name, "rt_ffi_zc_hmac_sha256") ? 6n : 12n));
  const c1 = (
    (xavListLen(args) < n)
      ? xctViol(c, (where + ": missing arguments to " + name + " (fail closed)"))
      : xctRtZcFfiChk(c, args, 0n, n, name, where)
  );
  const c2 = xctZcFfiTaintMem(c1);
  const openP = xavStrEndsWithP(name, "_open");
  const secRet = (al_truthy(openP) ? al_bool((!(al_truthy(xctDeclassP(c, (c.get("fn") ?? null)))))) : null);
  return [c2, xctFixnumAv(secRet)];
}

/** Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no secret pointer targets or raw stack pointers. */
// local
/** @param {XaiCfgMap} c @param {readonly unknown[]} args @param {bigint} i @param {bigint} n @param {string} name @param {string} where @returns {XaiCfgMap} */
function xctRtZcFfiChk(c, args, i, n, name, where) {
  if ((i >= n)) {
    return c;
  } else {
    const v = xctArg(args, i);
    const c1 = xctNeedPub(c, v, ("argument #" + al_str(i) + " passed to " + name), where);
    const c2 = ((!(xctSo(v) === null)) ? xctViol(
      c1,
      (where + ": raw stack pointer argument #" + al_str(i) + " passed to " + name + " (fail closed)")
    ) : ((al_truthy(xctReachSecretP(c1, v)) &&
      (!(((i & 1n) === 0n) && al_truthy(xctZcRawbufPtrP(c1, v))))) ? xctViol(
      c1,
      (where + ": argument #" + al_str(i) + " reaching secret heap data passed to " + name + " (fail closed)")
    ) : c1));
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
  } else if (al_equal(kind, "zc-ffi-aead")) {
    return al_wrap((12n - nreg));
  } else {
    return 0n;
  }
}

/** Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc`: `(values c args)`. */
/** @param {XaiCfgMap} c @param {bigint} i @param {bigint} k @param {string} where @param {readonly unknown[]} acc */
function xcbRtLoadExtra(c, st, i, k, where, acc) {
  if ((i >= k)) {
    return [c, xavAppendFast(acc, null)];
  } else {
    const [c1, v] = xcbTcPathLoad(c, st, al_wrap((512n + al_wrap((8n * i)))), where);
    return xcbRtLoadExtra(c1, st, al_wrap((i + 1n)), k, where, xavAppendFast(acc, [v]));
  }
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
    const fname = al_map_get_or((c.get("mnames") ?? null), lbl, lbl);
    const afns = (c.get("afns") ?? null);
    const afn = (afns.get(fname) ?? null);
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

