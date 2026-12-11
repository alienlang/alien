// [Alien pure view (js) | 43 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when byte `c` is a Lisp delimiter matching `xa-std-is-delim` in `src/xa_stdlib.aln`. */
// local
/** @param {bigint} c @returns {boolean} */
function xacWuDelimP(c) {
  return (
    al_bool((c === 9n)) ||
    (
      al_bool((c === 10n)) ||
      (
        al_bool((c === 13n)) ||
        (
          al_bool((c === 32n)) ||
          (
            al_bool((c === 34n)) ||
            (
              al_bool((c === 39n)) ||
              (
                al_bool((c === 40n)) ||
                (
                  al_bool((c === 41n)) ||
                  (al_bool((c === 44n)) || (al_bool((c === 59n)) || al_bool((c === 96n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Advance to the end of a bare atom starting at `i` in `s`, matching `xa-std-scan-atom`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacWuTokEnd(s, i, n) {
  if (((i < n) && (!(al_truthy(xacWuDelimP(al_at(s, i))))))) {
    return xacWuTokEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Skip a double-quoted string literal starting right after `"`, returning `(vec next-i next-ln next-ls)` or nil on EOF. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} ln @param {bigint} ls @returns {unknown} */
function xacWuSkipStr(s, i, n, ln, ls) {
  if ((i >= n)) {
    return null;
  } else if ((al_at(s, i) === 92n)) {
    if ((al_wrap((i + 1n)) >= n)) {
      return null;
    } else {
      const nc = al_at(s, al_wrap((i + 1n)));
      return xacWuSkipStr(s, al_wrap((i + 2n)), n, ((nc === 10n) ? al_wrap((ln + 1n)) : ln), ((nc === 10n) ? al_wrap((i + 2n)) : ls));
    }
  } else if ((al_at(s, i) === 34n)) {
    return [al_wrap((i + 1n)), ln, ls];
  } else if ((al_at(s, i) === 10n)) {
    return xacWuSkipStr(s, al_wrap((i + 1n)), n, al_wrap((ln + 1n)), al_wrap((i + 1n)));
  } else {
    return xacWuSkipStr(s, al_wrap((i + 1n)), n, ln, ls);
  }
}

/** Decode a single backslash escape character inside a `|...|` bar-quoted symbol, matching `xa-std-unesc`. */
// local
/** @param {bigint} c @returns {string} */
function xacWuUnesc(c) {
  if ((c === 110n)) {
    return "\n";
  } else if ((c === 116n)) {
    return "\t";
  } else if ((c === 114n)) {
    return "\r";
  } else if ((c === 34n)) {
    return "\"";
  } else if ((c === 92n)) {
    return "\\";
  } else {
    return bytesByte(c);
  }
}

/** Scan a `|...|` bar-quoted symbol starting right after `|`, returning `(vec next-i next-ln next-ls text)` or nil on EOF. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} ln @param {bigint} ls @param {XacStrlist} acc @returns {unknown} */
function xacWuReadBar(s, i, n, ln, ls, acc) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if ((c === 92n)) {
      if ((al_wrap((i + 1n)) >= n)) {
        return null;
      } else {
        const nc = al_at(s, al_wrap((i + 1n)));
        const nln = ((nc === 10n) ? al_wrap((ln + 1n)) : ln);
        const nls = ((nc === 10n) ? al_wrap((i + 2n)) : ls);
        return xacWuReadBar(s, al_wrap((i + 2n)), n, nln, nls, cons(xacWuUnesc(nc), acc));
      }
    } else if ((c === 124n)) {
      return [al_wrap((i + 1n)), ln, ls, bytesConcat(reverse(acc))];
    } else if ((c === 10n)) {
      return xacWuReadBar(s, al_wrap((i + 1n)), n, al_wrap((ln + 1n)), al_wrap((i + 1n)), cons("\n", acc));
    } else {
      return xacWuReadBar(s, al_wrap((i + 1n)), n, ln, ls, cons(bytesByte(c), acc));
    }
  }
}

/** Advance past contiguous ASCII decimal digits in `s` starting at `i`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacWuScanDigits(s, i, n) {
  if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xacWuScanDigits(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** True when bare token `tok` matches Alien's base-10 integer or f64 literal grammar (`xa-std-parse-atom`). */
// local
/** @param {string} tok @returns {boolean} */
function xacWuNumTokP(tok) {
  const n = al_len(tok);
  if ((n === 0n)) {
    return null;
  } else {
    const c0 = al_at(tok, 0n);
    const signed = (al_bool((c0 === 45n)) || al_bool((c0 === 43n)));
    const i1 = (al_truthy(signed) ? 1n : 0n);
    const e1 = xacWuScanDigits(tok, i1, n);
    if ((e1 === i1)) {
      return null;
    } else if ((e1 === n)) {
      return al_bool((!(c0 === 43n)));
    } else {
      const dot = (al_bool((e1 < n)) && al_bool((al_at(tok, e1) === 46n)));
      const e2 = (al_truthy(dot) ? xacWuScanDigits(tok, al_wrap((e1 + 1n)), n) : e1);
      if ((al_truthy(dot) && (e2 === al_wrap((e1 + 1n))))) {
        return null;
      } else {
        const e3 = (
          ((e2 < n) && ((al_at(tok, e2) === 101n) || (al_at(tok, e2) === 69n)))
            ? (() => {
              const j = (
                ((al_wrap((e2 + 1n)) < n) &&
                  ((al_at(tok, al_wrap((e2 + 1n))) === 45n) || (al_at(tok, al_wrap((e2 + 1n))) === 43n)))
                  ? al_wrap((e2 + 2n))
                  : al_wrap((e2 + 1n))
              );
              const k = xacWuScanDigits(tok, j, n);
              if ((k === j)) {
                return -1n;
              } else {
                return k;
              }
            })()
            : e2
        );
        return ((e3 === n) ? (al_truthy(dot) ? dot : al_bool((e3 > e2))) : null);
      }
    }
  }
}

/** Convert any stray `'dot` marker node back to an ordinary `'sym` `"."` node. */
// local
/** @param {readonly unknown[]} nd @returns {readonly unknown[]} */
function xacWuUndot(nd) {
  if (al_eq(al_at(nd, 0n), sym("dot"))) {
    return [sym("sym"), ".", al_at(nd, 2n), al_at(nd, 3n), al_at(nd, 4n), al_at(nd, 5n)];
  } else {
    return nd;
  }
}

/** Reverse accumulated frame elements while normalizing any stray `'dot` markers to `'sym` `"."`. */
// local
/** @param {readonly (readonly unknown[])[]} rxs @param {readonly (readonly unknown[])[]} acc @returns {readonly (readonly unknown[])[]} */
function xacWuFixDots(rxs, acc) {
  if ((rxs === null)) {
    return acc;
  } else {
    return xacWuFixDots(tail(rxs), cons(xacWuUndot(head(rxs)), acc));
  }
}

/** True when reversed frame elements `rxs` have a bare `'dot` marker in penultimate position. */
// local
/** @param {readonly (readonly unknown[])[]} rxs @returns {boolean} */
function xacWuDotPenultP(rxs) {
  return (
    pairp(rxs) &&
    (pairp(tail(rxs)) && (pairp(tail(tail(rxs))) && al_eq(al_at(nth(1n, rxs), 0n), sym("dot"))))
  );
}

/** Attach finished spanned node `nd` onto pending prefix frames and the enclosing list/vector or top-level list. */
// local
/** @param {readonly unknown[]} nd @param {readonly (readonly unknown[])[]} open @param {readonly (readonly unknown[])[]} tops @returns {[readonly (readonly unknown[])[], readonly (readonly unknown[])[]]} */
function xacWuAttach(nd, open, tops) {
  if ((open === null)) {
    return cons(null, cons(nd, tops));
  } else if (al_eq(al_at(head(open), 0n), sym("pfx"))) {
    const pf = head(open);
    return xacWuAttach([al_at(pf, 1n), nd, al_at(pf, 2n), al_at(pf, 3n), al_at(pf, 4n), al_at(nd, 5n)], tail(open), tops);
  } else {
    const fr = head(open);
    return cons(
      cons(
        [al_at(fr, 0n), cons(nd, al_at(fr, 1n)), al_at(fr, 2n), al_at(fr, 3n), al_at(fr, 4n)],
        tail(open)
      ),
      tops
    );
  }
}

/** Close the active `'list` or `'vec` frame on `)` at byte `i`, returning `(cons open tops)` or nil on syntax error. */
// local
/** @param {bigint} i @param {readonly (readonly unknown[])[]} open @param {readonly (readonly unknown[])[]} tops @returns {unknown} */
function xacWuCloseParen(i, open, tops) {
  if (((open === null) || al_eq(al_at(head(open), 0n), sym("pfx")))) {
    return null;
  } else {
    const fr = head(open);
    const fkind = al_at(fr, 0n);
    const ritems = al_at(fr, 1n);
    const ln = al_at(fr, 2n);
    const col = al_at(fr, 3n);
    const s0 = al_at(fr, 4n);
    if (al_eq(fkind, sym("vec"))) {
      if (al_truthy(xacWuDotPenultP(ritems))) {
        return null;
      } else {
        return xacWuAttach([sym("vec"), xacWuFixDots(ritems, null), ln, col, s0, al_wrap((i + 1n))], tail(open), tops);
      }
    } else if (al_truthy(xacWuDotPenultP(ritems))) {
      const nd = [
        sym("dlist"),
        cons(xacWuFixDots(tail(tail(ritems)), null), xacWuUndot(head(ritems))),
        ln,
        col,
        s0,
        al_wrap((i + 1n))
      ];
      return xacWuAttach(nd, tail(open), tops);
    } else {
      return xacWuAttach([sym("list"), xacWuFixDots(ritems, null), ln, col, s0, al_wrap((i + 1n))], tail(open), tops);
    }
  }
}

/** Explicit-stack spanned S-expression reader matching `xa-std-parse-lisp` (shebang, `#(...)`, `|...|`, dotted pairs). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} ln @param {bigint} ls @param {readonly (readonly unknown[])[]} open @param {readonly (readonly unknown[])[]} tops @returns {readonly (readonly unknown[])[]} */
function xacWuParseLoop(s, i, n, ln, ls, open, tops) {
  if ((i >= n)) {
    if ((open === null)) {
      return xacWuFixDots(tops, null);
    } else {
      return null;
    }
  } else {
    const c = al_at(s, i);
    if (((i === 0n) && (c === 35n) && (1n < n) && (al_at(s, 1n) === 33n))) {
      const nl = stringFind(s, "\n", 0n);
      if ((nl < 0n)) {
        return null;
      } else {
        return xacWuParseLoop(s, al_wrap((nl + 1n)), n, 2n, al_wrap((nl + 1n)), open, tops);
      }
    } else if ((c === 10n)) {
      return xacWuParseLoop(s, al_wrap((i + 1n)), n, al_wrap((ln + 1n)), al_wrap((i + 1n)), open, tops);
    } else if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xacWuParseLoop(s, al_wrap((i + 1n)), n, ln, ls, open, tops);
    } else if ((c === 59n)) {
      const nl = stringFind(s, "\n", i);
      if ((nl < 0n)) {
        if ((open === null)) {
          return xacWuFixDots(tops, null);
        } else {
          return null;
        }
      } else {
        return xacWuParseLoop(s, al_wrap((nl + 1n)), n, al_wrap((ln + 1n)), al_wrap((nl + 1n)), open, tops);
      }
    } else if ((c === 40n)) {
      return xacWuParseLoop(s, al_wrap((i + 1n)), n, ln, ls, cons([sym("list"), null, ln, al_wrap((al_wrap((i - ls)) + 1n)), i], open), tops);
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      return xacWuParseLoop(s, al_wrap((i + 2n)), n, ln, ls, cons([sym("vec"), null, ln, al_wrap((al_wrap((i - ls)) + 1n)), i], open), tops);
    } else if ((c === 41n)) {
      const atR = xacWuCloseParen(i, open, tops);
      if ((atR === null)) {
        return null;
      } else {
        return xacWuParseLoop(s, al_wrap((i + 1n)), n, ln, ls, head(atR), tail(atR));
      }
    } else if ((c === 39n)) {
      return xacWuParseLoop(s, al_wrap((i + 1n)), n, ln, ls, cons([sym("pfx"), sym("quote"), ln, al_wrap((al_wrap((i - ls)) + 1n)), i], open), tops);
    } else if ((c === 96n)) {
      return xacWuParseLoop(s, al_wrap((i + 1n)), n, ln, ls, cons([sym("pfx"), sym("qq"), ln, al_wrap((al_wrap((i - ls)) + 1n)), i], open), tops);
    } else if ((c === 44n)) {
      const sp = (al_bool((al_wrap((i + 1n)) < n)) && al_bool((al_at(s, al_wrap((i + 1n))) === 64n)));
      return xacWuParseLoop(s, al_wrap((i + (al_truthy(sp) ? 2n : 1n))), n, ln, ls, cons(
        [sym("pfx"), (al_truthy(sp) ? sym("unqs") : sym("unq")), ln, al_wrap((al_wrap((i - ls)) + 1n)), i],
        open
      ), tops);
    } else if ((c === 34n)) {
      const r = xacWuSkipStr(s, al_wrap((i + 1n)), n, ln, ls);
      if ((r === null)) {
        return null;
      } else {
        const atR = xacWuAttach([sym("str"), "", ln, al_wrap((al_wrap((i - ls)) + 1n)), i, al_at(r, 0n)], open, tops);
        return xacWuParseLoop(s, al_at(r, 0n), n, al_at(r, 1n), al_at(r, 2n), head(atR), tail(atR));
      }
    } else if ((c === 124n)) {
      const r = xacWuReadBar(s, al_wrap((i + 1n)), n, ln, ls, null);
      if ((r === null)) {
        return null;
      } else {
        const atR = xacWuAttach([sym("bsym"), al_at(r, 3n), ln, al_wrap((al_wrap((i - ls)) + 1n)), i, al_at(r, 0n)], open, tops);
        return xacWuParseLoop(s, al_at(r, 0n), n, al_at(r, 1n), al_at(r, 2n), head(atR), tail(atR));
      }
    } else {
      const e = xacWuTokEnd(s, al_wrap((i + 1n)), n);
      const tok = al_sub(s, i, e);
      const pfxP = (pairp(open) && al_eq(al_at(head(open), 0n), sym("pfx")));
      const kind = (((!al_truthy(pfxP)) && al_equal(tok, ".")) ? sym("dot") : (al_truthy(xacWuNumTokP(tok)) ? sym("num") : sym("sym")));
      const atR = xacWuAttach([kind, tok, ln, al_wrap((al_wrap((i - ls)) + 1n)), i, e], open, tops);
      return xacWuParseLoop(s, e, n, ln, ls, head(atR), tail(atR));
    }
  }
}

/** Push paired `(cons span-elem real-elem)` entries for a proper list, returning updated worklist or nil on mismatch. */
// local
/** @param {readonly (readonly unknown[])[]} ses @param {unknown} r @param {readonly unknown[]} stk @returns {unknown} */
function xacWuPairList(ses, r, stk) {
  if ((ses === null)) {
    if ((r === null)) {
      return cons(true, stk);
    } else {
      return null;
    }
  } else if ((!pairp(r))) {
    return null;
  } else {
    return xacWuPairList(tail(ses), tail(r), cons(cons(head(ses), head(r)), stk));
  }
}

/** Push paired `(cons span-elem real-elem)` entries for a dotted list, returning `(cons t stk)` or nil on mismatch. */
// local
/** @param {readonly (readonly unknown[])[]} ses @param {readonly unknown[]} tl @param {unknown} r @param {readonly unknown[]} stk @returns {unknown} */
function xacWuPairDlist(ses, tl, r, stk) {
  if ((ses === null)) {
    return cons(true, cons(cons(tl, r), stk));
  } else if ((!pairp(r))) {
    return null;
  } else {
    return xacWuPairDlist(tail(ses), tl, tail(r), cons(cons(head(ses), head(r)), stk));
  }
}

/** Push paired `(cons span-elem real-elem)` entries for a vector literal, returning `(cons t stk)` or nil on mismatch. */
// local
/** @param {readonly (readonly unknown[])[]} ses @param {unknown} rv @param {bigint} idx @param {readonly unknown[]} stk @returns {unknown} */
function xacWuPairVec(ses, rv, idx, stk) {
  if ((ses === null)) {
    return cons(true, stk);
  } else {
    return xacWuPairVec(tail(ses), rv, al_wrap((idx + 1n)), cons(cons(head(ses), al_vec_ref(rv, idx)), stk));
  }
}

/** Iterative fail-closed structural parity check verifying a spanned AST matches `xa-std-parse-lisp` output exactly. */
// local
/** @param {readonly unknown[]} stk @returns {boolean} */
function xacWuParityStk(stk) {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const nd = head(it);
    const r = tail(it);
    const rest = tail(stk);
    const k = al_at(nd, 0n);
    if (al_eq(k, sym("sym"))) {
      const low = stringDowncase(al_at(nd, 1n));
      if (al_equal(low, "nil")) {
        return ((r === null) ? xacWuParityStk(rest) : null);
      } else {
        return (
          symbolp(r)
            ? ((!(r === null)) ? (al_equal(symbolToString(r), low) ? xacWuParityStk(rest) : null) : null)
            : null
        );
      }
    } else if (al_eq(k, sym("bsym"))) {
      const low = stringDowncase(al_at(nd, 1n));
      return (
        symbolp(r)
          ? ((!(r === null)) ? (al_equal(symbolToString(r), low) ? xacWuParityStk(rest) : null) : null)
          : null
      );
    } else if (al_eq(k, sym("str"))) {
      return (stringp(r) ? xacWuParityStk(rest) : null);
    } else if (al_eq(k, sym("num"))) {
      return ((numberp(r) || f64p(r)) ? xacWuParityStk(rest) : null);
    } else if ((al_eq(k, sym("quote")) || al_eq(k, sym("qq")) || al_eq(k, sym("unq")) || al_eq(k, sym("unqs")))) {
      const qsym = (al_eq(k, sym("quote")) ? sym("quote") : (al_eq(k, sym("qq")) ? sym("quasiquote") : (al_eq(k, sym("unq")) ? sym("unquote") : sym("unquote-splicing"))));
      return (
        pairp(r)
          ? (
            al_eq(head(r), qsym)
              ? (
                pairp(tail(r))
                  ? ((tail(tail(r)) === null) ? xacWuParityStk(cons(cons(al_at(nd, 1n), nth(1n, r)), rest)) : null)
                  : null
              )
              : null
          )
          : null
      );
    } else if (al_eq(k, sym("vec"))) {
      return (
        vecp(r)
          ? (
            (al_len(al_at(nd, 1n)) === al_len(r))
              ? (() => {
                const pr = xacWuPairVec(al_at(nd, 1n), r, 0n, rest);
                return ((!(pr === null)) ? xacWuParityStk(tail(pr)) : null);
              })()
              : null
          )
          : null
      );
    } else if (al_eq(k, sym("list"))) {
      const pr = xacWuPairList(al_at(nd, 1n), r, rest);
      return ((!(pr === null)) ? xacWuParityStk(tail(pr)) : null);
    } else if (al_eq(k, sym("dlist"))) {
      const pr = xacWuPairDlist(head(al_at(nd, 1n)), tail(al_at(nd, 1n)), r, rest);
      return ((!(pr === null)) ? xacWuParityStk(tail(pr)) : null);
    } else {
      return null;
    }
  }
}

/** Keep only top-level spanned forms whose structure agrees 100% with the corresponding `xa-std-parse-lisp` form. */
// local
/** @param {readonly (readonly unknown[])[]} sfs @param {readonly unknown[]} rfs @param {readonly (readonly unknown[])[]} acc @returns {readonly (readonly unknown[])[]} */
function xacWuFilterParity(sfs, rfs, acc) {
  if (((sfs === null) && (rfs === null))) {
    return reverse(acc);
  } else if (((sfs === null) || (rfs === null))) {
    return null;
  } else if (al_truthy(xacWuParityStk([cons(head(sfs), head(rfs))]))) {
    return xacWuFilterParity(tail(sfs), tail(rfs), cons(head(sfs), acc));
  } else {
    return xacWuFilterParity(tail(sfs), tail(rfs), acc);
  }
}

/** Back up byte index `e` past any UTF-8 continuation bytes (`0x80..0xBF`) so truncation never splits a character. */
// local
/** @param {string} src @param {bigint} s0 @param {bigint} e @returns {bigint} */
function xacWuTrimUtf8(src, s0, e) {
  if (((e > s0) && (al_at(src, e) >= 128n) && (al_at(src, e) < 192n))) {
    return xacWuTrimUtf8(src, s0, al_wrap((e - 1n)));
  } else {
    return e;
  }
}

/** Extract a UTF-8-safe single-line source snippet (at most 64 bytes) for spanned node `nd`. */
// local
/** @param {string} src @param {readonly unknown[]} nd @returns {string} */
function xacWuSnippet(src, nd) {
  const s0 = al_at(nd, 4n);
  const e0 = al_at(nd, 5n);
  const nl = stringFind(src, "\n", s0);
  const e1 = (((nl >= 0n) && (nl < e0)) ? nl : e0);
  const e2 = (((e1 > s0) && (al_at(src, al_wrap((e1 - 1n))) === 13n)) ? al_wrap((e1 - 1n)) : e1);
  const e3 = ((al_wrap((e2 - s0)) > 64n) ? xacWuTrimUtf8(src, s0, al_wrap((s0 + 64n))) : e2);
  if ((e3 > s0)) {
    return al_sub(src, s0, e3);
  } else {
    return "";
  }
}

/** Lowercased symbol name of spanned node `nd`, or "" if not a `'sym` or `'bsym` node. */
// local
/** @param {readonly unknown[]} nd @returns {string} */
function xacWuSymLow(nd) {
  if ((al_eq(al_at(nd, 0n), sym("sym")) || al_eq(al_at(nd, 0n), sym("bsym")))) {
    return stringDowncase(al_at(nd, 1n));
  } else {
    return "";
  }
}

/** Lowercased head symbol of spanned `'list` node `nd`, or "". */
// local
/** @param {readonly unknown[]} nd @returns {string} */
function xacWuHead(nd) {
  if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
    return xacWuSymLow(head(al_at(nd, 1n)));
  } else {
    return "";
  }
}

/** Extract lowercased binder name from a spanned parameter or let-binding LHS node. */
// local
/** @param {readonly unknown[]} nd @returns {string} */
function xacWuBinderName(nd) {
  if ((al_eq(al_at(nd, 0n), sym("sym")) || al_eq(al_at(nd, 0n), sym("bsym")))) {
    return stringDowncase(al_at(nd, 1n));
  } else if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
    return xacWuSymLow(head(al_at(nd, 1n)));
  } else {
    return "";
  }
}

/** Bind all parameter names of a spanned parameter list node into `env`. */
// local
/** @param {unknown} ps @param {XacStrset} env @returns {XacStrset} */
function xacWuBindParams(ps, env) {
  if ((!pairp(ps))) {
    return env;
  } else {
    const nm = xacWuBinderName(head(ps));
    return xacWuBindParams(tail(ps), ((al_equal(nm, "") || al_equal(nm, "_")) ? env : mapPut(env, nm, true)));
  }
}

/** Skip optional `-> Type` and effect tag clauses at the start of a spanned body list. */
// local
/** @param {readonly (readonly unknown[])[]} body @returns {readonly (readonly unknown[])[]} */
function xacWuSkipRetEff(body) {
  const b1 = (
    (pairp(body) && al_equal(xacWuSymLow(head(body)), "->") && pairp(tail(body)))
      ? tail(tail(body))
      : body
  );
  const h = (pairp(b1) ? head(b1) : null);
  const hs = (al_truthy(h) ? xacWuSymLow(h) : "");
  const hcs = (al_truthy(h) ? xacWuHead(h) : "");
  if ((pairp(b1) &&
    pairp(tail(b1)) &&
    (al_truthy(xacStartsWithP(hs, "!")) || al_truthy(xacStartsWithP(hcs, "!"))))) {
    return tail(b1);
  } else {
    return b1;
  }
}

/** Insert variant constructor names from one `(data ...)` variant list into `acc`. */
// local
/** @param {readonly (readonly unknown[])[]} vs @param {XacStrset} acc @returns {XacStrset} */
function xacWuAddDataVariants(vs, acc) {
  if ((vs === null)) {
    return acc;
  } else {
    const v = head(vs);
    const nm = ((al_eq(al_at(v, 0n), sym("sym")) || al_eq(al_at(v, 0n), sym("bsym"))) ? stringDowncase(al_at(v, 1n)) : ((al_eq(al_at(v, 0n), sym("list")) && pairp(al_at(v, 1n))) ? xacWuSymLow(head(al_at(v, 1n))) : ""));
    return xacWuAddDataVariants(tail(vs), (al_equal(nm, "") ? acc : mapPut(acc, nm, true)));
  }
}

/** Insert symbol names from an `(import mod :only (...))` list into `acc`. */
// local
/** @param {readonly (readonly unknown[])[]} xs @param {XacStrset} acc @returns {XacStrset} */
function xacWuAddOnlySyms(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    const nm = xacWuSymLow(head(xs));
    return xacWuAddOnlySyms(tail(xs), (al_equal(nm, "") ? acc : mapPut(acc, nm, true)));
  }
}

/** Scan `(import mod opts...)` clauses, adding `:only` names to `dvars` and flagging unqualified imports. */
// local
/** @param {readonly (readonly unknown[])[]} opts @param {XacStrset} dvars @param {boolean} hasAs @param {boolean} hasOnly @returns {[XacStrset, boolean]} */
function xacWuScanImportOpts(opts, dvars, hasAs, hasOnly) {
  if ((opts === null)) {
    return cons(dvars, al_bool((!(al_truthy(hasAs) || al_truthy(hasOnly)))));
  } else {
    const kw = xacWuSymLow(head(opts));
    if ((al_equal(kw, ":as") && pairp(tail(opts)))) {
      return xacWuScanImportOpts(tail(tail(opts)), dvars, true, hasOnly);
    } else if ((al_equal(kw, ":only") && pairp(tail(opts)) && al_eq(al_at(nth(1n, opts), 0n), sym("list")))) {
      return xacWuScanImportOpts(tail(tail(opts)), xacWuAddOnlySyms(al_at(nth(1n, opts), 1n), dvars), hasAs, true);
    } else {
      return cons(dvars, true);
    }
  }
}

/** Collect `(vec dvars has-unqual-imp macs)` across top-level and `(module ...)` forms. */
// local
/** @param {readonly (readonly unknown[])[]} forms @param {XacStrset} dvars @param {boolean} unqual @param {XacStrset} macs @returns {readonly unknown[]} */
function xacWuCollectTopInfo(forms, dvars, unqual, macs) {
  if ((forms === null)) {
    return [dvars, unqual, macs];
  } else {
    const f = head(forms);
    const h = xacWuHead(f);
    if ((al_equal(h, "module") && pairp(al_at(f, 1n)) && pairp(tail(al_at(f, 1n))))) {
      return xacWuCollectTopInfo(append(tail(tail(al_at(f, 1n))), tail(forms)), dvars, unqual, macs);
    } else if ((al_equal(h, "data") && pairp(al_at(f, 1n)) && pairp(tail(al_at(f, 1n))))) {
      return xacWuCollectTopInfo(tail(forms), xacWuAddDataVariants(tail(tail(al_at(f, 1n))), dvars), unqual, macs);
    } else if ((al_equal(h, "import") && pairp(al_at(f, 1n)) && pairp(tail(al_at(f, 1n))))) {
      const ir = xacWuScanImportOpts(tail(tail(al_at(f, 1n))), dvars, null, null);
      return xacWuCollectTopInfo(tail(forms), head(ir), (al_truthy(unqual) ? unqual : tail(ir)), macs);
    } else if ((al_equal(h, "defmacro") && pairp(al_at(f, 1n)) && pairp(tail(al_at(f, 1n))))) {
      const mn = xacWuSymLow(nth(1n, al_at(f, 1n)));
      return xacWuCollectTopInfo(tail(forms), dvars, unqual, (al_equal(mn, "") ? macs : mapPut(macs, mn, true)));
    } else {
      return xacWuCollectTopInfo(tail(forms), dvars, unqual, macs);
    }
  }
}

/** Bind pattern variables from a spanned `match` pattern (list, dotted pair, or vector) into `env`. */
// local
/** @param {readonly (readonly unknown[])[]} stk @param {XacStrset} env @returns {XacStrset} */
function xacWuBindPatStk(stk, env) {
  if ((stk === null)) {
    return env;
  } else {
    const p = head(stk);
    const rest = tail(stk);
    if ((al_eq(al_at(p, 0n), sym("sym")) || al_eq(al_at(p, 0n), sym("bsym")))) {
      const nm = stringDowncase(al_at(p, 1n));
      return xacWuBindPatStk(rest, (
        (al_equal(nm, "_") ||
          al_equal(nm, "nil") ||
          al_equal(nm, "t") ||
          al_equal(nm, ".") ||
          al_truthy(xacStartsWithP(nm, ":")))
          ? env
          : mapPut(env, nm, true)
      ));
    } else if (al_eq(al_at(p, 0n), sym("list"))) {
      const h = xacWuHead(p);
      if ((al_equal(h, "quote") || al_equal(h, "quasiquote"))) {
        return xacWuBindPatStk(rest, env);
      } else {
        return xacWuBindPatStk((pairp(al_at(p, 1n)) ? append(tail(al_at(p, 1n)), rest) : rest), env);
      }
    } else if (al_eq(al_at(p, 0n), sym("dlist"))) {
      return xacWuBindPatStk(append(head(al_at(p, 1n)), cons(tail(al_at(p, 1n)), rest)), env);
    } else if (al_eq(al_at(p, 0n), sym("vec"))) {
      return xacWuBindPatStk(append(al_at(p, 1n), rest), env);
    } else {
      return xacWuBindPatStk(rest, env);
    }
  }
}

/** True when spanned `cond` test node `tst` is an unshadowed unconditional catch-all (`t`, `else`, or `otherwise`). */
// local
/** @param {readonly unknown[]} tst @param {XacStrset} env @returns {boolean} */
function xacWuCondCatchallP(tst, env) {
  if ((!(al_eq(al_at(tst, 0n), sym("sym")) || al_eq(al_at(tst, 0n), sym("bsym"))))) {
    return null;
  } else {
    const nm = stringDowncase(al_at(tst, 1n));
    return (
      (al_equal(nm, "t") || (al_equal(nm, "else") || al_equal(nm, "otherwise"))) &&
      al_bool((!env.has(nm)))
    );
  }
}

/** True when a spanned `match` pattern is an unconditional catch-all (`_`, `else`, safe bare variable, or `or` with one). */
// local
/** @param {readonly unknown[]} pat @param {XacStrset} dvars @param {boolean} unqual @returns {boolean} */
function xacWuMatchCatchallP(pat, dvars, unqual) {
  if ((al_eq(al_at(pat, 0n), sym("sym")) || al_eq(al_at(pat, 0n), sym("bsym")))) {
    const raw = al_at(pat, 1n);
    const low = stringDowncase(raw);
    const c0 = ((al_len(raw) > 0n) ? al_at(raw, 0n) : 0n);
    if ((al_equal(low, "_") || al_equal(low, "else"))) {
      return true;
    } else if ((al_equal(low, "nil") || al_equal(low, "t") || al_equal(low, "."))) {
      return null;
    } else if ((al_truthy(xacStartsWithP(low, ":")) || (stringFind(raw, "/", 0n) >= 0n))) {
      return null;
    } else if (dvars.has(low)) {
      return null;
    } else if (((c0 >= 65n) && (c0 <= 90n))) {
      return null;
    } else if (al_truthy(unqual)) {
      return null;
    } else {
      return true;
    }
  } else if ((al_eq(al_at(pat, 0n), sym("list")) && al_equal(xacWuHead(pat), "or"))) {
    return xacWuAnyCatchallP(tail(al_at(pat, 1n)), dvars, unqual);
  } else {
    return null;
  }
}

/** True when any pattern in `ps` is an unconditional catch-all. */
// local
/** @param {readonly (readonly unknown[])[]} ps @param {XacStrset} dvars @param {boolean} unqual @returns {boolean} */
function xacWuAnyCatchallP(ps, dvars, unqual) {
  if ((ps === null)) {
    return null;
  } else if (al_truthy(xacWuMatchCatchallP(head(ps), dvars, unqual))) {
    return true;
  } else {
    return xacWuAnyCatchallP(tail(ps), dvars, unqual);
  }
}

/** Push `(vec node env qq)` frames for reversed spanned nodes `rxs` onto `stk`. */
// local
/** @param {readonly (readonly unknown[])[]} rxs @param {XacStrset} env @param {bigint} qq @param {readonly (readonly unknown[])[]} stk @returns {readonly (readonly unknown[])[]} */
function xacWuPushNodesRev(rxs, env, qq, stk) {
  if ((rxs === null)) {
    return stk;
  } else {
    return xacWuPushNodesRev(tail(rxs), env, qq, cons([head(rxs), env, qq], stk));
  }
}

/** Push `(vec node env qq)` frames for spanned nodes `xs` onto `stk` preserving source order. */
// local
/** @param {readonly (readonly unknown[])[]} xs @param {XacStrset} env @param {bigint} qq @param {readonly (readonly unknown[])[]} stk @returns {readonly (readonly unknown[])[]} */
function xacWuPushNodes(xs, env, qq, stk) {
  return xacWuPushNodesRev(reverse(xs), env, qq, stk);
}

/** Check `cond` clauses for arms after an unconditional catch-all, pushing reachable arms onto `stk`. */
// local
/** @param {readonly (readonly unknown[])[]} cls @param {boolean} seen @param {string} src @param {XacStrset} env @param {readonly (readonly unknown[])[]} stk @param {readonly (readonly unknown[])[]} ws @returns {readonly unknown[]} */
function xacWuCheckCond(cls, seen, src, env, stk, ws) {
  if ((cls === null)) {
    return [stk, ws];
  } else {
    const cl = head(cls);
    if (al_truthy(seen)) {
      const w = [
        "unreachable",
        xacWuSnippet(src, cl),
        "unreachable cond arm after unconditional catch-all",
        al_at(cl, 2n),
        al_at(cl, 3n)
      ];
      return xacWuCheckCond(tail(cls), true, src, env, stk, cons(w, ws));
    } else if ((al_eq(al_at(cl, 0n), sym("list")) && pairp(al_at(cl, 1n)))) {
      const elems = al_at(cl, 1n);
      const tst = head(elems);
      const ca = xacWuCondCatchallP(tst, env);
      const stk2 = xacWuPushNodes(elems, env, 0n, stk);
      return xacWuCheckCond(tail(cls), ca, src, env, stk2, ws);
    } else {
      return xacWuCheckCond(tail(cls), null, src, env, stk, ws);
    }
  }
}

/** Check `match` clauses for arms after an unguarded catch-all, pushing reachable guards/bodies onto `stk`. */
// local
/** @param {readonly (readonly unknown[])[]} cls @param {boolean} seen @param {string} src @param {XacStrset} env @param {XacStrset} dvars @param {boolean} unqual @param {readonly (readonly unknown[])[]} stk @param {readonly (readonly unknown[])[]} ws @returns {readonly unknown[]} */
function xacWuCheckMatch(cls, seen, src, env, dvars, unqual, stk, ws) {
  if ((cls === null)) {
    return [stk, ws];
  } else {
    const cl = head(cls);
    if (al_truthy(seen)) {
      const w = [
        "unreachable",
        xacWuSnippet(src, cl),
        "unreachable match arm after unguarded catch-all pattern",
        al_at(cl, 2n),
        al_at(cl, 3n)
      ];
      return xacWuCheckMatch(tail(cls), true, src, env, dvars, unqual, stk, cons(w, ws));
    } else if ((al_eq(al_at(cl, 0n), sym("list")) && pairp(al_at(cl, 1n)))) {
      const elems = al_at(cl, 1n);
      const pat = head(elems);
      const crest = tail(elems);
      const guarded = (pairp(crest) && al_equal(xacWuSymLow(head(crest)), ":when"));
      const env2 = (al_equal(xacWuSymLow(pat), "else") ? env : xacWuBindPatStk([pat], env));
      const bodyNodes = (al_truthy(guarded) ? tail(crest) : crest);
      const stk2 = xacWuPushNodes(bodyNodes, env2, 0n, stk);
      const ca = ((!al_truthy(guarded)) ? xacWuMatchCatchallP(pat, dvars, unqual) : null);
      return xacWuCheckMatch(tail(cls), ca, src, env, dvars, unqual, stk2, ws);
    } else {
      return xacWuCheckMatch(tail(cls), null, src, env, dvars, unqual, stk, ws);
    }
  }
}

/** Check `(if test then [else])` for constant `nil`/`t` conditions with dead branches. */
// local
/** @param {readonly (readonly unknown[])[]} args @param {string} src @param {XacStrset} env @param {readonly (readonly unknown[])[]} stk @param {readonly (readonly unknown[])[]} ws @returns {readonly unknown[]} */
function xacWuCheckIf(args, src, env, stk, ws) {
  if (((args === null) || (tail(args) === null))) {
    return [xacWuPushNodes(args, env, 0n, stk), ws];
  } else {
    const tst = head(args);
    const thn = nth(1n, args);
    const hasEls = pairp(tail(tail(args)));
    const els = (al_truthy(hasEls) ? nth(2n, args) : null);
    const tlow = xacWuSymLow(tst);
    if ((al_eq(al_at(tst, 0n), sym("sym")) && al_equal(tlow, "nil") && (!env.has("nil")))) {
      const w = [
        "unreachable",
        xacWuSnippet(src, thn),
        "dead then-branch in constant (if nil ...)",
        al_at(thn, 2n),
        al_at(thn, 3n)
      ];
      return [(al_truthy(hasEls) ? cons([els, env, 0n], stk) : stk), cons(w, ws)];
    } else if (((al_eq(al_at(tst, 0n), sym("sym")) || al_eq(al_at(tst, 0n), sym("bsym"))) &&
      al_equal(tlow, "t") &&
      (!env.has("t")))) {
      const stk2 = cons([thn, env, 0n], stk);
      if (al_truthy(hasEls)) {
        return [
          stk2,
          cons(
            [
              "unreachable",
              xacWuSnippet(src, els),
              "dead else-branch in constant (if t ...)",
              al_at(els, 2n),
              al_at(els, 3n)
            ],
            ws
          )
        ];
      } else {
        return [stk2, ws];
      }
    } else {
      return [xacWuPushNodes(args, env, 0n, stk), ws];
    }
  }
}

/** Push `let` binding init expressions and body onto `stk` with bound names added to `benv`. */
// local
/** @param {readonly (readonly unknown[])[]} bnds @param {readonly (readonly unknown[])[]} body @param {XacStrset} env @param {XacStrset} benv @param {readonly (readonly unknown[])[]} stk @returns {readonly (readonly unknown[])[]} */
function xacWuPushLet(bnds, body, env, benv, stk) {
  if ((bnds === null)) {
    return xacWuPushNodes(body, benv, 0n, stk);
  } else {
    const b = head(bnds);
    if ((al_eq(al_at(b, 0n), sym("list")) && pairp(al_at(b, 1n)) && pairp(tail(al_at(b, 1n))))) {
      const nm = xacWuBinderName(head(al_at(b, 1n)));
      const benv2 = ((al_equal(nm, "") || al_equal(nm, "_")) ? benv : mapPut(benv, nm, true));
      return xacWuPushLet(tail(bnds), body, env, benv2, cons([nth(1n, al_at(b, 1n)), env, 0n], stk));
    } else {
      return xacWuPushLet(tail(bnds), body, env, benv, stk);
    }
  }
}

/** Push `let*` (or `let-some`/`let-result`) binding init expressions sequentially and body onto `stk`. */
// local
/** @param {readonly (readonly unknown[])[]} bnds @param {readonly (readonly unknown[])[]} body @param {XacStrset} env @param {readonly (readonly unknown[])[]} stk @returns {readonly (readonly unknown[])[]} */
function xacWuPushLetstar(bnds, body, env, stk) {
  if ((bnds === null)) {
    return xacWuPushNodes(body, env, 0n, stk);
  } else {
    const b = head(bnds);
    if ((al_eq(al_at(b, 0n), sym("list")) && pairp(al_at(b, 1n)) && pairp(tail(al_at(b, 1n))))) {
      const nm = xacWuBinderName(head(al_at(b, 1n)));
      const env2 = ((al_equal(nm, "") || al_equal(nm, "_")) ? env : mapPut(env, nm, true));
      return xacWuPushLetstar(tail(bnds), body, env2, cons([nth(1n, al_at(b, 1n)), env, 0n], stk));
    } else {
      return xacWuPushLetstar(tail(bnds), body, env, stk);
    }
  }
}

/** Dispatch one live (`qq == 0`) spanned `'list` node for unreachable-branch analysis. */
// local
/** @param {readonly unknown[]} nd @param {string} src @param {XacStrset} env @param {readonly unknown[]} info @param {readonly (readonly unknown[])[]} rest @param {readonly (readonly unknown[])[]} ws @returns {readonly unknown[]} */
function xacWuStepList(nd, src, env, info, rest, ws) {
  const elems = al_at(nd, 1n);
  const h = (pairp(elems) ? xacWuSymLow(head(elems)) : "");
  const args = (pairp(elems) ? tail(elems) : null);
  const dvars = al_at(info, 0n);
  const unqual = al_at(info, 1n);
  const macs = al_at(info, 2n);
  if ((al_equal(h, "quote") ||
    al_equal(h, "type") ||
    al_equal(h, "struct") ||
    al_equal(h, "data") ||
    al_equal(h, "import") ||
    al_equal(h, "export") ||
    al_equal(h, "trait") ||
    macs.has(h))) {
    return [rest, ws];
  } else if (al_equal(h, "quasiquote")) {
    return [xacWuPushNodes(args, env, 1n, rest), ws];
  } else if (al_equal(h, "cond")) {
    return xacWuCheckCond(args, null, src, env, rest, ws);
  } else if ((al_equal(h, "match") && pairp(args))) {
    return xacWuCheckMatch(tail(args), null, src, env, dvars, unqual, cons([head(args), env, 0n], rest), ws);
  } else if (al_equal(h, "if")) {
    return xacWuCheckIf(args, src, env, rest, ws);
  } else if ((al_equal(h, "module") && pairp(args))) {
    return [xacWuPushNodes(tail(args), env, 0n, rest), ws];
  } else if ((al_equal(h, "impl") && pairp(args))) {
    return [xacWuPushNodes(tail(args), env, 0n, rest), ws];
  } else if (((al_equal(h, "def") ||
      al_equal(h, "def-") ||
      al_equal(h, "defun") ||
      al_equal(h, "defun-local") ||
      al_equal(h, "defmacro")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(al_at(nth(1n, args), 0n), sym("list")))) {
    const env2 = xacWuBindParams(al_at(nth(1n, args), 1n), new Map());
    const body = xacWuSkipRetEff(tail(tail(args)));
    return [xacWuPushNodes(body, env2, 0n, rest), ws];
  } else if ((al_equal(h, "lambda") && pairp(args) && al_eq(al_at(head(args), 0n), sym("list")))) {
    const env2 = xacWuBindParams(al_at(head(args), 1n), env);
    const body = xacWuSkipRetEff(tail(args));
    return [xacWuPushNodes(body, env2, 0n, rest), ws];
  } else if ((al_equal(h, "let") && pairp(args))) {
    const named = (
      (al_eq(al_at(head(args), 0n), sym("sym")) || al_eq(al_at(head(args), 0n), sym("bsym"))) &&
      (pairp(tail(args)) && al_eq(al_at(nth(1n, args), 0n), sym("list")))
    );
    const bndsNd = (al_truthy(named) ? nth(1n, args) : head(args));
    const body = (al_truthy(named) ? tail(tail(args)) : tail(args));
    const benv0 = (al_truthy(named) ? mapPut(env, xacWuSymLow(head(args)), true) : env);
    if (al_eq(al_at(bndsNd, 0n), sym("list"))) {
      return [xacWuPushLet(al_at(bndsNd, 1n), body, env, benv0, rest), ws];
    } else {
      return [xacWuPushNodes(args, env, 0n, rest), ws];
    }
  } else if (((al_equal(h, "let*") || al_equal(h, "and-let*")) &&
    pairp(args) &&
    al_eq(al_at(head(args), 0n), sym("list")))) {
    return [xacWuPushLetstar(al_at(head(args), 1n), tail(args), env, rest), ws];
  } else if (((al_equal(h, "let-some") || al_equal(h, "let-result")) &&
    pairp(args) &&
    al_eq(al_at(head(args), 0n), sym("list")))) {
    const a0 = al_at(head(args), 1n);
    const hasCtors = (
      pairp(a0) &&
      (
        al_bool((!(al_eq(al_at(head(a0), 0n), sym("list"))))) &&
        (pairp(tail(args)) && al_eq(al_at(nth(1n, args), 0n), sym("list")))
      )
    );
    const bnds = (al_truthy(hasCtors) ? al_at(nth(1n, args), 1n) : a0);
    const body = (al_truthy(hasCtors) ? tail(tail(args)) : tail(args));
    return [xacWuPushLetstar(bnds, body, env, rest), ws];
  } else if (((al_equal(h, "if-some") || al_equal(h, "if-let") || al_equal(h, "when-let")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(al_at(head(args), 0n), sym("list")) &&
    pairp(al_at(head(args), 1n)) &&
    pairp(tail(al_at(head(args), 1n))))) {
    const spec = al_at(head(args), 1n);
    const nm = xacWuBinderName(head(spec));
    const env2 = ((al_equal(nm, "") || al_equal(nm, "_")) ? env : mapPut(env, nm, true));
    const s1 = (pairp(tail(tail(args))) ? cons([nth(2n, args), env, 0n], rest) : rest);
    return [cons([nth(1n, spec), env, 0n], cons([nth(1n, args), env2, 0n], s1)), ws];
  } else if (((al_equal(h, "dolist") || al_equal(h, "dotimes")) &&
    pairp(args) &&
    al_eq(al_at(head(args), 0n), sym("list")) &&
    pairp(al_at(head(args), 1n)) &&
    pairp(tail(al_at(head(args), 1n))))) {
    const spec = al_at(head(args), 1n);
    const nm = xacWuBinderName(head(spec));
    const env2 = ((al_equal(nm, "") || al_equal(nm, "_")) ? env : mapPut(env, nm, true));
    return [cons([nth(1n, spec), env, 0n], xacWuPushNodes(tail(args), env2, 0n, rest)), ws];
  } else if (((al_equal(h, "bind") || al_equal(h, "mv-let")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(al_at(head(args), 0n), sym("list")))) {
    const env2 = xacWuBindParams(al_at(head(args), 1n), env);
    return [cons([nth(1n, args), env, 0n], xacWuPushNodes(tail(tail(args)), env2, 0n, rest)), ws];
  } else {
    return [xacWuPushNodes(elems, env, 0n, rest), ws];
  }
}

/** Explicit-stack walker collecting located unreachable warnings across spanned AST nodes. */
// local
/** @param {readonly (readonly unknown[])[]} stk @param {string} src @param {readonly unknown[]} info @param {readonly (readonly unknown[])[]} ws @returns {readonly (readonly unknown[])[]} */
function xacWuWalk(stk, src, info, ws) {
  if ((stk === null)) {
    return reverse(ws);
  } else {
    const fr = head(stk);
    const nd = al_at(fr, 0n);
    const env = al_at(fr, 1n);
    const qq = al_at(fr, 2n);
    const rest = tail(stk);
    const k = al_at(nd, 0n);
    if ((al_eq(k, sym("sym")) ||
      al_eq(k, sym("bsym")) ||
      al_eq(k, sym("str")) ||
      al_eq(k, sym("num")) ||
      al_eq(k, sym("quote")))) {
      return xacWuWalk(rest, src, info, ws);
    } else if (al_eq(k, sym("vec"))) {
      if ((qq > 0n)) {
        return xacWuWalk(xacWuPushNodes(al_at(nd, 1n), env, qq, rest), src, info, ws);
      } else {
        return xacWuWalk(rest, src, info, ws);
      }
    } else if (al_eq(k, sym("dlist"))) {
      if ((qq > 0n)) {
        return xacWuWalk(xacWuPushNodes(head(al_at(nd, 1n)), env, qq, cons([tail(al_at(nd, 1n)), env, qq], rest)), src, info, ws);
      } else {
        return xacWuWalk(rest, src, info, ws);
      }
    } else if (al_eq(k, sym("qq"))) {
      return xacWuWalk(cons([al_at(nd, 1n), env, al_wrap((qq + 1n))], rest), src, info, ws);
    } else if ((al_eq(k, sym("unq")) || al_eq(k, sym("unqs")))) {
      if ((qq > 0n)) {
        return xacWuWalk(cons([al_at(nd, 1n), env, al_wrap((qq - 1n))], rest), src, info, ws);
      } else {
        return xacWuWalk(rest, src, info, ws);
      }
    } else if ((qq > 0n)) {
      const h = xacWuHead(nd);
      if (al_equal(h, "quasiquote")) {
        return xacWuWalk(xacWuPushNodes(tail(al_at(nd, 1n)), env, al_wrap((qq + 1n)), rest), src, info, ws);
      } else if ((al_equal(h, "unquote") || al_equal(h, "unquote-splicing"))) {
        return xacWuWalk(xacWuPushNodes(tail(al_at(nd, 1n)), env, al_wrap((qq - 1n)), rest), src, info, ws);
      } else {
        return xacWuWalk(xacWuPushNodes(al_at(nd, 1n), env, qq, rest), src, info, ws);
      }
    } else {
      const r = xacWuStepList(nd, src, env, info, rest, ws);
      return xacWuWalk(al_at(r, 0n), src, info, al_at(r, 1n));
    }
  }
}

/** Run `--warn=unreachable` analysis directly on user source `src` with fail-closed `xa-std-parse-lisp` parity checking. */
/** @param {string} src @caps !try @returns {readonly (readonly unknown[])[]} */
function xacWarnAnalyzeUnreachable(src) {
  const pr = xaTry(
    (() => {
      return xaStdParseLisp(src);
    })
  );
  if ((!(al_eq(al_at(pr, 0n), sym("ok"))))) {
    return null;
  } else {
    const rtops = al_at(pr, 1n);
    const stops = xacWuParseLoop(src, 0n, al_len(src), 1n, 0n, null, null);
    const verified = (
      ((stops === null) || (!(al_len(stops) === al_len(rtops))))
        ? null
        : xacWuFilterParity(stops, rtops, null)
    );
    if ((verified === null)) {
      return null;
    } else {
      const info = xacWuCollectTopInfo(stops, new Map(), null, new Map());
      return xacWuWalk(xacWuPushNodes(verified, new Map(), 0n, null), src, info, null);
    }
  }
}

