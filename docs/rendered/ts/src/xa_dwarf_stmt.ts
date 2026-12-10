// [Alien pure view (ts) | 57 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Pack a file index and a 1-based line into a source position. */
export function xaDwsSrc(file: unknown, line: unknown): unknown {
  return al_wrap((al_wrap((file * 16777216n)) + line));
}

/** File index of a source position. */
export function xaDwsSrcFile(src: unknown): unknown {
  return (src >> 24n);
}

/** Line of a source position. */
export function xaDwsSrcLine(src: unknown): unknown {
  return (src & 16777215n);
}

/** Number of elements of the proper part of a list. */
export function xaDwsPlen(xs: unknown, n: unknown): unknown {
  if (pairp(xs)) {
    return xaDwsPlen(tail(xs), al_wrap((n + 1n)));
  } else {
    return n;
  }
}

/**
 * Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
 * summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
 * equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
 * mostly do not.
 */
export function xaDwsKey(form: unknown): unknown {
  return [
    (symbolp(head(form)) ? symbolToString(head(form)) : ""),
    xaDwsPlen(form, 0n),
    xaDwsSig(tail(form), 4n, null)
  ];
}

/** Signature string of up to `k` elements of `xs`. */
export function xaDwsSig(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((k <= 0n) || (!pairp(xs)))) {
    return xaDwJoin(reverse(acc));
  } else {
    const x = head(xs);
    return xaDwsSig(tail(xs), al_wrap((k - 1n)), cons(
      (symbolp(x) ? (symbolToString(x) + " ") : (numberp(x) ? (al_str(x) + " ") : (pairp(x) ? "( " : ((x === null) ? "n " : "? ")))),
      acc
    ));
  }
}

/**
 * True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
 * sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
 * (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
 */
export function xaDwsSameP(a: unknown, b: unknown): unknown {
  return xaDwsSameLoop([cons(a, b)], 4096n);
}

/** Compare the pairs of the worklist `wl` within `budget` nodes. */
export function xaDwsSameLoop(wl: unknown, budget: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if ((budget <= 0n)) {
    return null;
  } else {
    const x = head(head(wl));
    const y = tail(head(wl));
    if (al_eq(x, y)) {
      return xaDwsSameLoop(tail(wl), al_wrap((budget - 1n)));
    } else if ((pairp(x) && pairp(y))) {
      const r = xaDwsSameLevel(x, y, tail(wl), al_wrap((budget - 1n)));
      if ((r === null)) {
        return null;
      } else {
        return xaDwsSameLoop(head(r), tail(r));
      }
    } else if ((pairp(x) || pairp(y) || vecp(x) || vecp(y))) {
      return null;
    } else if (al_equal(x, y)) {
      return xaDwsSameLoop(tail(wl), al_wrap((budget - 1n)));
    } else {
      return null;
    }
  }
}

/**
 * Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
 * `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
 */
export function xaDwsSameLevel(x: unknown, y: unknown, wl: unknown, budget: unknown): unknown {
  if ((budget < 0n)) {
    return null;
  } else if ((pairp(x) && pairp(y))) {
    const a = head(x);
    const b = head(y);
    if ((pairp(a) && pairp(b))) {
      return xaDwsSameLevel(tail(x), tail(y), cons(cons(a, b), wl), al_wrap((budget - 1n)));
    } else if ((pairp(a) || pairp(b) || vecp(a) || vecp(b))) {
      if ((vecp(a) && vecp(b) && al_equal(a, b))) {
        return xaDwsSameLevel(tail(x), tail(y), wl, al_wrap((budget - 1n)));
      } else {
        return null;
      }
    } else if ((al_eq(a, b) || al_equal(a, b))) {
      return xaDwsSameLevel(tail(x), tail(y), wl, al_wrap((budget - 1n)));
    } else {
      return null;
    }
  } else if ((pairp(x) || pairp(y))) {
    return null;
  } else if ((al_eq(x, y) || al_equal(x, y))) {
    return cons(wl, budget);
  } else {
    return null;
  }
}

/** Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between). */
export function xaDwsLineAt(s: unknown, from: unknown, to: unknown, line: unknown): unknown {
  const nl = stringFind(s, "\n", from);
  if (((nl < 0n) || (nl >= to))) {
    return line;
  } else {
    return xaDwsLineAt(s, al_wrap((nl + 1n)), to, al_wrap((line + 1n)));
  }
}

/** Lowercased name of a symbol, or nil. */
export function xaDwsSymName(x: unknown): unknown {
  if (symbolp(x)) {
    return stringDowncase(symbolToString(x));
  } else {
    return null;
  }
}

/** The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list. */
export function xaDwsDefName(form: unknown): unknown {
  const h = (pairp(tail(form)) ? head(tail(form)) : null);
  if (symbolp(h)) {
    return xaDwsSymName(h);
  } else if (pairp(h)) {
    return xaDwsSymName(head(h));
  } else {
    return null;
  }
}

/**
 * Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
 * stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
 * function, `module` and `impl` forms open their bodies, and anything else records nothing.
 */
export function xaDwsChildCtx(form: unknown, ctx: unknown): unknown {
  const hd = xaDwsSymName(head(form));
  if (stringp(ctx)) {
    return ctx;
  } else if ((hd === null)) {
    return null;
  } else if (al_truthy(xaDwDefHeadP(hd))) {
    const nm = xaDwsDefName(form);
    if ((nm === null)) {
      return null;
    } else if ((ctx === null)) {
      return nm;
    } else if (al_eq(al_at(ctx, 0n), sym("mod"))) {
      return (al_at(ctx, 1n) + nm);
    } else {
      return xaTrImplName(al_at(ctx, 1n), al_at(ctx, 2n), nm);
    }
  } else if ((al_equal(hd, "module") && (ctx === null))) {
    const m = xaDwsDefName(form);
    if ((m === null)) {
      return null;
    } else {
      return [sym("mod"), (m + "/")];
    }
  } else if ((al_equal(hd, "impl") &&
    pairp(tail(form)) &&
    pairp(head(tail(form))) &&
    pairp(tail(head(tail(form)))))) {
    const tr = xaDwsSymName(head(head(tail(form))));
    const ty = xaDwsSymName(head(tail(head(tail(form)))));
    if ((al_truthy(tr) && al_truthy(ty))) {
      return [sym("impl"), tr, ty];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`). */
export function xaDwsQuoteP(form: unknown, c: unknown): unknown {
  const hd = xaDwsSymName(head(form));
  return (
    pairp(tail(form)) &&
    (
      al_bool((tail(tail(form)) === null)) &&
      (
        (al_bool((c === 39n)) && al_equal(hd, "quote")) ||
        (
          (al_bool((c === 96n)) && al_equal(hd, "quasiquote")) ||
          (al_bool((c === 44n)) && (al_equal(hd, "unquote") || al_equal(hd, "unquote-splicing")))
        )
      )
    )
  );
}

/**
 * Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
 * offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
 * Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
 */
export function xaDwsVisit(form: unknown, ctx: unknown, s: unknown, n: unknown, fi: unknown, p: unknown, stk: unknown, lp: unknown, ln: unknown, acc: unknown): unknown {
  const q = xaDwSkipWs(s, p, n);
  if ((q >= n)) {
    return null;
  } else {
    const c = al_at(s, q);
    if ((!pairp(form))) {
      return xaDwsStep(s, n, fi, xaDwSkipDatum(s, q, n, 0n), stk, lp, ln, acc);
    } else if ((c === 40n)) {
      const ln2 = xaDwsLineAt(s, lp, q, ln);
      const src = xaDwsSrc(fi, ln2);
      const cctx = xaDwsChildCtx(form, ctx);
      const acc1 = (stringp(ctx) ? cons([ctx, form, src], acc) : acc);
      const acc2 = ((stringp(cctx) && (!stringp(ctx))) ? cons([cctx, null, src], acc1) : acc1);
      return xaDwsStep(s, n, fi, al_wrap((q + 1n)), cons([0n, form, cctx], stk), q, ln2, acc2);
    } else if (al_truthy(xaDwsQuoteP(form, c))) {
      const ln2 = xaDwsLineAt(s, lp, q, ln);
      const acc1 = (stringp(ctx) ? cons([ctx, form, xaDwsSrc(fi, ln2)], acc) : acc);
      const w = (((c === 44n) && (al_wrap((q + 1n)) < n) && (al_at(s, al_wrap((q + 1n))) === 64n)) ? 2n : 1n);
      return xaDwsVisit(head(tail(form)), ctx, s, n, fi, al_wrap((q + w)), cons([1n, null, ctx], stk), q, ln2, acc1);
    } else {
      return null;
    }
  }
}

/**
 * Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
 * parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
 * folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
 * the dot is the whole remaining list (or atom), whatever shape it now has.
 */
export function xaDwsStep(s: unknown, n: unknown, fi: unknown, p: unknown, stk: unknown, lp: unknown, ln: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return [p, lp, ln, acc];
  } else {
    const fr = head(stk);
    if ((al_at(fr, 0n) === 1n)) {
      return xaDwsStep(s, n, fi, p, tail(stk), lp, ln, acc);
    } else {
      const rest = al_at(fr, 1n);
      const q = xaDwSkipWs(s, p, n);
      if ((q >= n)) {
        return null;
      } else if (al_truthy(xaDwsBareDotP(s, q, n))) {
        return xaDwsVisit(rest, al_at(fr, 2n), s, n, fi, al_wrap((q + 1n)), cons([0n, null, al_at(fr, 2n)], tail(stk)), lp, ln, acc);
      } else if (pairp(rest)) {
        return xaDwsVisit(head(rest), al_at(fr, 2n), s, n, fi, p, cons([0n, tail(rest), al_at(fr, 2n)], tail(stk)), lp, ln, acc);
      } else if ((rest === null)) {
        if ((al_at(s, q) === 41n)) {
          return xaDwsStep(s, n, fi, al_wrap((q + 1n)), tail(stk), lp, ln, acc);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end. */
export function xaDwsBareDotP(s: unknown, q: unknown, n: unknown): unknown {
  return (
    (al_at(s, q) === 46n)
      ? (
        (al_wrap((q + 1n)) >= n)
          ? true
          : (() => {
            const c = al_at(s, al_wrap((q + 1n)));
            return (
              al_bool((c <= 32n)) ||
              (
                al_bool((c === 40n)) ||
                (
                  al_bool((c === 41n)) ||
                  (
                    al_bool((c === 34n)) ||
                    (
                      al_bool((c === 59n)) ||
                      (al_bool((c === 39n)) || (al_bool((c === 96n)) || al_bool((c === 44n))))
                    )
                  )
                )
              )
            );
          })()
      )
      : null
  );
}

/**
 * Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
 * cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
 */
export function xaDwsWalkTop(forms: unknown, s: unknown, n: unknown, fi: unknown, p: unknown, lp: unknown, ln: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const r = xaDwsVisit(head(forms), null, s, n, fi, p, null, lp, ln, acc);
    if ((r === null)) {
      const q = xaDwSkipWs(s, p, n);
      if ((q >= n)) {
        return acc;
      } else {
        return xaDwsWalkTop(tail(forms), s, n, fi, xaDwSkipDatum(s, q, n, 0n), lp, ln, acc);
      }
    } else {
      return xaDwsWalkTop(tail(forms), s, n, fi, al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n));
    }
  }
}

/** Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable. */
export function xaDwsSourceRecs(s: unknown, fi: unknown): unknown {
  const n = al_len(s);
  const start = (((n >= 2n) && al_truthy(stringEqAt(s, 0n, "#!"))) ? xaStdTokComment(s, 2n, n) : 0n);
  const pr = xaStdParseLispTry(s);
  if ((!(al_eq(al_vec_ref(pr, 0n), sym("ok"))))) {
    return null;
  } else {
    return xaDwsWalkTop(al_vec_ref(pr, 1n), s, n, fi, start, 0n, 1n, null);
  }
}

/**
 * Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
 * earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
 */
export function xaDwsAddRecs(recs: unknown, tb: unknown): unknown {
  if ((recs === null)) {
    return tb;
  } else {
    const r = head(recs);
    const owner = head(r);
    const form = head(tail(r));
    const src = nth(2n, r);
    const cur = (tb.get(owner) ?? null);
    const dsrc = ((cur === null) ? null : al_at(cur, 0n));
    const km = ((cur === null) ? new Map() : al_at(cur, 1n));
    return xaDwsAddRecs(tail(recs), mapPut(tb, owner, (
      (form === null)
        ? [((dsrc === null) ? src : dsrc), km]
        : (() => {
          const k = xaDwsKey(form);
          return [dsrc, mapPut(km, k, cons(cons(form, src), (km.get(k) ?? null)))];
        })()
    )));
  }
}

/** Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables. */
/** @caps (!fs-ro !try) */
export function xaDwsTables(paths: unknown, fi: unknown, tb: unknown): unknown {
  if ((paths === null)) {
    return tb;
  } else {
    const r = xaTry(
      (() => {
        return readFile(head(paths));
      })
    );
    const txt = ((al_eq(al_at(r, 0n), sym("ok")) && stringp(al_at(r, 1n))) ? al_at(r, 1n) : null);
    return xaDwsTables(tail(paths), al_wrap((fi + 1n)), ((txt === null) ? tb : xaDwsAddRecs(xaDwsSourceRecs(txt, fi), tb)));
  }
}

/** The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`. */
/** @caps (!fs-ro !try) */
export function xaDwsCtx(paths: unknown): unknown {
  return [sym("xa-dwarf"), xaDwsTables(paths, 1n, new Map()), null];
}

/**
 * Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
 * function of a trait specialization); nil without `-g` or when the function has no table.
 */
export function xaDwsDefInfo(fname: unknown, cmod: unknown): unknown {
  const d = xaCmodXcmdbg(cmod);
  if ((!vecp(d))) {
    return null;
  } else {
    const hit = ((al_at(d, 1n)).get(fname) ?? null);
    if ((hit === null)) {
      return ((al_at(d, 1n)).get(xaDwLineKey(fname)) ?? null);
    } else {
      return hit;
    }
  }
}

/** Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none). */
export function xaDwsDefWithInfo(def: unknown, fname: unknown, cmod: unknown): unknown {
  const info = xaDwsDefInfo(fname, cmod);
  if (((info === null) || (al_at(info, 0n) === null))) {
    return def;
  } else {
    return append(def, [info]);
  }
}

/**
 * Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
 * padded with nil), for the passes that keep only the first fields.
 */
export function xaDwsDefKeep(d: unknown, nd: unknown): unknown {
  if ((xaListLen(d) > 13n)) {
    return xaDwsPad13(nd, 0n, nth(13n, d), null);
  } else {
    return nd;
  }
}

/** The first 13 fields of `xs` (nil-padded) followed by `info`. */
export function xaDwsPad13(xs: unknown, i: unknown, info: unknown, acc: unknown): unknown {
  if ((i >= 13n)) {
    return reverse(cons(info, acc));
  } else {
    return xaDwsPad13((pairp(xs) ? tail(xs) : null), al_wrap((i + 1n)), info, cons((pairp(xs) ? head(xs) : null), acc));
  }
}

/**
 * Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
 * nearest before it; nil when no candidate is structurally equal.
 */
export function xaDwsPick(cs: unknown, form: unknown, cur: unknown, after: unknown, before: unknown): unknown {
  if ((cs === null)) {
    if ((after === null)) {
      return before;
    } else {
      return after;
    }
  } else {
    const c = head(cs);
    if ((!(al_truthy(xaDwsSameP(head(c), form))))) {
      return xaDwsPick(tail(cs), form, cur, after, before);
    } else {
      const s = tail(c);
      if ((s >= cur)) {
        return xaDwsPick(tail(cs), form, cur, (((after === null) || (s < after)) ? s : after), before);
      } else {
        return xaDwsPick(tail(cs), form, cur, after, (((before === null) || (s > before)) ? s : before));
      }
    }
  }
}

/** Source position of list form `form` for the debug slot `d`, or nil when it has no different known line. */
export function xaDwsLSrc(form: unknown, d: unknown): unknown {
  const cs = ((al_at(d, 1n)).get(xaDwsKey(form)) ?? null);
  const s = ((cs === null) ? null : xaDwsPick(cs, form, al_at(d, 0n), null, null));
  if (((s === null) || (s === al_at(d, 0n)))) {
    return null;
  } else {
    return s;
  }
}

/** `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one. */
export function xaDwsLEvalCall(expr: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  const d = xaAirLStDbg(st);
  const s = xaDwsLSrc(expr, d);
  if ((s === null)) {
    return xaAirLEvalCall(expr, env, inTail, wantMv, kstk, st);
  } else {
    return xaAirLEvalCall(
      expr,
      env,
      inTail,
      wantMv,
      cons([sym("dbg-src"), al_at(d, 0n)], kstk),
      xaAirLStSetDbg(st, [s, al_at(d, 1n)])
    );
  }
}

/** `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one. */
export function xaDwsLEvalCond(test: unknown, env: unknown, trueBlk: unknown, falseBlk: unknown, allowT: unknown, allowF: unknown, kstk: unknown, st: unknown): unknown {
  const d = xaAirLStDbg(st);
  const s = (pairp(test) ? xaDwsLSrc(test, d) : null);
  if ((s === null)) {
    return xaAirLEvalCondAt(test, env, trueBlk, falseBlk, allowT, allowF, kstk, st);
  } else {
    return xaAirLEvalCondAt(
      test,
      env,
      trueBlk,
      falseBlk,
      allowT,
      allowF,
      cons([sym("dbg-src"), al_at(d, 0n)], kstk),
      xaAirLStSetDbg(st, [s, al_at(d, 1n)])
    );
  }
}

/** Restore the current source position `src` saved by a `dbg-src` frame. */
export function xaDwsLRestore(st: unknown, src: unknown): unknown {
  const d = xaAirLStDbg(st);
  if ((d === null)) {
    return st;
  } else {
    return xaAirLStSetDbg(st, [src, al_at(d, 1n)]);
  }
}

/** Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet. */
export function xaDwsLStamp(ins: unknown, d: unknown): unknown {
  const isInst = (
    vecp(ins)
      ? al_eq(al_vec_ref(ins, 0n), sym("air-inst"))
      : (pairp(ins) && al_eq(head(ins), sym("air-inst")))
  );
  if (((!al_truthy(isInst)) || (al_at(d, 0n) === null) || (!(xaAirInstSrc(ins) === null)))) {
    return ins;
  } else {
    return xaAirMkInst(
      xaAirInstDsts(ins),
      xaAirInstOp(ins),
      xaAirInstArgs(ins),
      xaAirInstFacts(ins),
      al_at(d, 0n),
      xaAirInstAttrs(ins)
    );
  }
}

/** Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet. */
export function xaDwsLStampTerm(term: unknown, d: unknown): unknown {
  const isTerm = (
    vecp(term)
      ? al_eq(al_vec_ref(term, 0n), sym("air-term"))
      : (pairp(term) && al_eq(head(term), sym("air-term")))
  );
  if (((!al_truthy(isTerm)) || (al_at(d, 0n) === null) || (!(xaAirTermSrc(term) === null)))) {
    return term;
  } else {
    return xaAirMkTerm(xaAirTermOp(term), xaAirTermArgs(term), al_at(d, 0n), xaAirTermAttrs(term));
  }
}

/** Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty). */
export function xaDwsX64Reset(cmod: unknown): unknown {
  const d = xaCmodXcmdbg(cmod);
  if (((!vecp(d)) || (al_at(d, 2n) === null))) {
    return cmod;
  } else {
    return xaCmodUpd(cmod, _dbg, [al_at(d, 0n), al_at(d, 1n), null]);
  }
}

/** Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position). */
export function xaDwsX64CkptAt(insts: unknown, i: unknown, st: unknown): unknown {
  const d = xaCmodXcmdbg(nth(2n, st));
  if ((!vecp(d))) {
    return st;
  } else {
    const src = xaAirInstSrc(xaAirVInstAt(insts, i));
    if ((src === null)) {
      return st;
    } else {
      return [
        nth(0n, st),
        nth(1n, st),
        xaCmodUpd(
          nth(2n, st),
          _dbg,
          [al_at(d, 0n), al_at(d, 1n), cons([nth(0n, st), nth(1n, st), src], al_at(d, 2n))]
        )
      ];
    }
  }
}

/**
 * Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
 * terminator, when there is one.
 */
export function xaDwsX64CkptEnd(insts: unknown, n: unknown, st: unknown): unknown {
  if (((!(vecp(xaCmodXcmdbg(nth(2n, st))))) || (n >= xaAirVNinsts(insts)))) {
    return st;
  } else {
    return xaDwsX64CkptAt(insts, n, st);
  }
}

/**
 * `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
 * list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
 */
export function xaDwsX64Assign(pos: unknown, ks: unknown, w: unknown, acc: unknown): unknown {
  if (((ks === null) || (!pairp(pos)))) {
    return acc;
  } else if (al_eq(pos, nth(w, head(ks)))) {
    return xaDwsX64Assign(pos, tail(ks), w, acc);
  } else {
    return xaDwsX64Assign(tail(pos), ks, w, cons(cons(head(pos), nth(2n, head(ks))), acc));
  }
}

/** Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content. */
export function xaDwsX64Bucket(rev: unknown, m: unknown): unknown {
  if ((rev === null)) {
    return m;
  } else {
    const ins = head(head(rev));
    return xaDwsX64Bucket(tail(rev), mapPut(m, ins, cons(head(rev), (m.get(ins) ?? null))));
  }
}

/** The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`. */
export function xaDwsX64Map(st3: unknown): unknown {
  const d = xaCmodXcmdbg(nth(2n, st3));
  if (((!vecp(d)) || (al_at(d, 2n) === null))) {
    return null;
  } else {
    const hot = xaDwsX64Assign(nth(0n, st3), al_at(d, 2n), 0n, null);
    const cold = xaDwsX64Assign(nth(1n, st3), al_at(d, 2n), 1n, null);
    return xaDwsX64Bucket(reverse(append(hot, cold)), new Map());
  }
}

/** Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent. */
export function xaDwsTakeEq(es: unknown, ins: unknown, pre: unknown): unknown {
  if ((es === null)) {
    return null;
  } else if (al_eq(head(head(es)), ins)) {
    return cons(tail(head(es)), xaRevPrepend(pre, tail(es)));
  } else {
    return xaDwsTakeEq(tail(es), ins, cons(head(es), pre));
  }
}

/**
 * Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
 * `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
 */
export function xaDwsX64Label(ir: unknown, dm: unknown, fnLbl: unknown): unknown {
  if (((dm === null) || (!pairp(ir)))) {
    return ir;
  } else {
    const fl = (stringp(fnLbl) ? fnLbl : formatSexp(fnLbl));
    const out = xaDwsX64LabelLoop(tail(ir), dm, fl, null, 0n, null);
    return cons(head(ir), cons([0n, xaDwJoin(["xdbg_", fl, "_m"])], out));
  }
}

/**
 * Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
 * tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
 */
export function xaDwsX64LabelLoop(xs: unknown, dm: unknown, fl: unknown, cur: unknown, k: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((!pairp(ins)) || al_eq(head(ins), 0n) || al_eq(head(ins), 150n))) {
      return xaDwsX64LabelLoop(tail(xs), dm, fl, cur, k, cons(ins, acc));
    } else {
      const hit = xaDwsTakeEq((dm.get(ins) ?? null), ins, null);
      const src = ((hit === null) ? null : head(hit));
      const dm1 = ((hit === null) ? dm : mapPut(dm, ins, tail(hit)));
      if (((src === null) || al_eq(src, cur))) {
        return xaDwsX64LabelLoop(tail(xs), dm1, fl, cur, k, cons(ins, acc));
      } else {
        return xaDwsX64LabelLoop(tail(xs), dm1, fl, src, al_wrap((k + 1n)), cons(
          ins,
          cons([0n, xaDwJoin(["xdbg_", fl, "_", numberToString(k), "_", numberToString(src)])], acc)
        ));
      }
    }
  }
}

/** True for a `-g` statement or marker label instruction. */
export function xaDwsDbgLabelP(ins: unknown): unknown {
  return (
    pairp(ins)
      ? (
        al_eq(head(ins), 0n)
          ? (
            pairp(tail(ins))
              ? (stringp(head(tail(ins))) ? xaDwPrefixP(head(tail(ins)), "xdbg_") : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
 * may follow an entry align16/align32).
 */
export function xaDwsIrMarkedP(insts: unknown): unknown {
  if ((pairp(insts) &&
    pairp(head(insts)) &&
    (al_equal(head(insts), [51n]) || al_equal(head(insts), [191n])))) {
    return xaDwsIrMarkedP(tail(insts));
  } else {
    return (pairp(insts) ? (pairp(tail(insts)) ? xaDwsDbgLabelP(head(tail(insts))) : null) : null);
  }
}

/**
 * Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
 * `(object . labels)` entries (program order) of the instructions they preceded.
 */
export function xaDwsSplit(xs: unknown, pend: unknown, acc: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), m);
  } else if (al_truthy(xaDwsDbgLabelP(head(xs)))) {
    return xaDwsSplit(tail(xs), cons(head(xs), pend), acc, m);
  } else if (((pend === null) || (!pairp(head(xs))) || al_eq(head(head(xs)), 0n))) {
    return xaDwsSplit(tail(xs), pend, cons(head(xs), acc), m);
  } else {
    const ins = head(xs);
    return xaDwsSplit(tail(xs), null, cons(ins, acc), mapPut(m, ins, append((m.get(ins) ?? null), [cons(ins, reverse(pend))])));
  }
}

/** Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`. */
export function xaDwsMerge(xs: unknown, m: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((!pairp(ins)) || al_eq(head(ins), 0n))) {
      return xaDwsMerge(tail(xs), m, cons(ins, acc));
    } else {
      const hit = xaDwsTakeEq((m.get(ins) ?? null), ins, null);
      if ((hit === null)) {
        return xaDwsMerge(tail(xs), m, cons(ins, acc));
      } else {
        return xaDwsMerge(tail(xs), mapPut(m, ins, tail(hit)), cons(ins, xaRevPrepend(head(hit), acc)));
      }
    }
  }
}

/** The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place. */
export function xaDwsPeep(insts: unknown, o2: unknown): unknown {
  const sp = xaDwsSplit(tail(tail(insts)), null, null, new Map());
  const plain = cons(head(insts), head(sp));
  const res = (al_truthy(o2) ? xaPeepholeO2(plain) : xaPeephole(plain));
  if (pairp(res)) {
    return cons(head(res), cons(head(tail(insts)), xaDwsMerge(tail(res), tail(sp), null)));
  } else {
    return res;
  }
}

/**
 * Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
 * terminator when present, else the terminator's own position.
 */
export function xaDwsA64CkptEnd(insts: unknown, n: unknown, term: unknown, st: unknown): unknown {
  const d = xaCmodXcmdbg(nth(2n, st));
  if ((!vecp(d))) {
    return st;
  } else {
    const src = (((n < xaAirVNinsts(insts)) && (!(xaAirInstSrc(xaAirVInstAt(insts, n)) === null))) ? xaAirInstSrc(xaAirVInstAt(insts, n)) : (((!(term === null)) && (!(xaAirTermSrc(term) === null))) ? xaAirTermSrc(term) : null));
    if ((src === null)) {
      return st;
    } else {
      return [
        nth(0n, st),
        nth(1n, st),
        xaCmodUpd(
          nth(2n, st),
          _dbg,
          [al_at(d, 0n), al_at(d, 1n), cons([nth(0n, st), nth(1n, st), src], al_at(d, 2n))]
        )
      ];
    }
  }
}

/**
 * Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
 * post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
 */
export function xaDwsA64SaveMap(cmod: unknown, dm: unknown): unknown {
  const d = xaCmodXcmdbg(cmod);
  if ((!vecp(d))) {
    return cmod;
  } else {
    return xaCmodUpd(cmod, _dbg, [al_at(d, 0n), al_at(d, 1n), dm]);
  }
}

/** True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction. */
export function xaDwsA64NonInsP(ins: unknown): unknown {
  return (
    (!pairp(ins))
      ? true
      : (() => {
        const op = head(ins);
        return (
          al_eq(op, sym("lbl")) ||
          (
            al_eq(op, sym("align8")) ||
            (
              al_eq(op, sym("align16")) ||
              (
                al_eq(op, sym("align32")) ||
                (
                  al_eq(op, sym("zeros")) ||
                  (
                    al_eq(op, sym("u64")) ||
                    (al_eq(op, sym("u64-lbl")) || (al_eq(op, sym("bytes")) || al_eq(op, sym("air-mark"))))
                  )
                )
              )
            )
          )
        );
      })()
  );
}

/**
 * Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
 * (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
 */
export function xaDwsA64Label(ir: unknown, cmod: unknown, fnLbl: unknown): unknown {
  const d = xaCmodXcmdbg(cmod);
  if (((!vecp(d)) || (!(mapp(al_at(d, 2n)))) || (!pairp(ir)))) {
    return ir;
  } else {
    const fl = (stringp(fnLbl) ? fnLbl : formatSexp(fnLbl));
    return cons(head(ir), xaDwsA64LabelLoop(tail(ir), al_at(d, 2n), fl, null, 0n, null));
  }
}

/** Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes. */
export function xaDwsA64LabelLoop(xs: unknown, dm: unknown, fl: unknown, cur: unknown, k: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (al_truthy(xaDwsA64NonInsP(ins))) {
      return xaDwsA64LabelLoop(tail(xs), dm, fl, cur, k, cons(ins, acc));
    } else {
      const hit = xaDwsTakeEq((dm.get(ins) ?? null), ins, null);
      const src = ((hit === null) ? null : head(hit));
      const dm1 = ((hit === null) ? dm : mapPut(dm, ins, tail(hit)));
      if (((src === null) || al_eq(src, cur))) {
        return xaDwsA64LabelLoop(tail(xs), dm1, fl, cur, k, cons(ins, acc));
      } else {
        return xaDwsA64LabelLoop(tail(xs), dm1, fl, src, al_wrap((k + 1n)), cons(
          ins,
          cons([sym("lbl"), xaDwJoin(["xdbg_", fl, "_", numberToString(k), "_", numberToString(src)])], acc)
        ));
      }
    }
  }
}

/** Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label. */
export function xaDwsParseLabel(l: unknown): unknown {
  if ((!(stringp(l) && al_truthy(xaDwPrefixP(l, "xdbg_"))))) {
    return null;
  } else {
    const u2 = xaDwsLastUs(l, al_wrap((al_len(l) - 1n)));
    const u1 = ((u2 > 0n) ? xaDwsLastUs(l, al_wrap((u2 - 1n))) : -1n);
    if ((u1 < 5n)) {
      return null;
    } else {
      const k = xaDwDigits(al_sub(l, al_wrap((u1 + 1n)), u2), 0n);
      const src = xaDwDigits(l, al_wrap((u2 + 1n)));
      if (((k === null) || (src === null))) {
        return null;
      } else {
        return cons(k, src);
      }
    }
  }
}

/** Index of the last `_` at or before `i`, or -1. */
export function xaDwsLastUs(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 95n)) {
    return i;
  } else {
    return xaDwsLastUs(s, al_wrap((i - 1n)));
  }
}

/**
 * Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
 * larger k (the later one, which the following bytes belong to) wins.
 */
export function xaDwsLabelMap(lbls: unknown, tbl: unknown, lo: unknown, hi: unknown, m: unknown): unknown {
  if ((lbls === null)) {
    return m;
  } else {
    const l = head(lbls);
    const ks = xaDwsParseLabel(l);
    const a = ((ks === null) ? null : xaDwLblAddr((tbl.get(l) ?? null)));
    const old = (numberp(a) ? (m.get(a) ?? null) : null);
    return xaDwsLabelMap(tail(lbls), tbl, lo, hi, (
      (numberp(a) && (a >= lo) && (a < hi) && ((old === null) || (head(ks) > head(old))))
        ? mapPut(m, a, ks)
        : m
    ));
  }
}

/** Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`. */
export function xaDwsLabelRows(tbl: unknown, lo: unknown, hi: unknown): unknown {
  const m = xaDwsLabelMap(mapKeys(tbl), tbl, lo, hi, new Map());
  return xaDwsRowsOf(xaDwcIsort(mapKeys(m)), m, null);
}

/** `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`. */
export function xaDwsRowsOf(as: unknown, m: unknown, acc: unknown): unknown {
  if ((as === null)) {
    return reverse(acc);
  } else {
    return xaDwsRowsOf(tail(as), m, cons(cons(head(as), tail((m.get(head(as)) ?? null))), acc));
  }
}

