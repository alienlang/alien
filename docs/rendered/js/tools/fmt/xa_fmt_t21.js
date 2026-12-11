// [Alien pure view (js) | 16 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable). */
/** @param {string} s @returns {boolean} */
function xafT21VecBuiltinP(s) {
  return (
    al_equal(s, "vec-append") ||
    (
      al_equal(s, "vec-push") ||
      (
        al_equal(s, "vec-sub") ||
        (al_equal(s, "vec-take") || (al_equal(s, "vec-drop") || al_equal(s, "vec-tail")))
      )
    )
  );
}

/** Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`). */
/** @param {string} hn @returns {boolean} */
function xafT21PolyVecHeadP(hn) {
  return (
    al_equal(hn, "vec") ||
    (al_equal(hn, "!vec") || (al_equal(hn, "&vec") || al_equal(hn, "pvec")))
  );
}

/** Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms. */
/** @param {string} hn @returns {boolean} */
function xafT21PackedVecHeadP(hn) {
  return (
    al_equal(hn, "i64-vec") ||
    (
      al_equal(hn, "!i64-vec") ||
      (
        al_equal(hn, "&i64-vec") ||
        (
          al_equal(hn, "f64-vec") ||
          (
            al_equal(hn, "!f64-vec") ||
            (
              al_equal(hn, "&f64-vec") ||
              (
                al_equal(hn, "f32-vec") ||
                (
                  al_equal(hn, "!f32-vec") ||
                  (
                    al_equal(hn, "&f32-vec") ||
                    (
                      al_equal(hn, "i32-vec") ||
                      (
                        al_equal(hn, "!i32-vec") ||
                        (
                          al_equal(hn, "&i32-vec") ||
                          (al_equal(hn, "u8-vec") || (al_equal(hn, "!u8-vec") || al_equal(hn, "&u8-vec")))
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

/** Recognize any length-indexed vector type constructor head. */
/** @param {string} hn @returns {boolean} */
function xafT21VecnHeadP(hn) {
  return al_or(xafT21PolyVecHeadP(hn), () => xafT21PackedVecHeadP(hn));
}

/** Recognize a linear length arithmetic operator head (`+`, `-`, `*`). */
// local
/** @param {string} hn @returns {boolean} */
function xafT21LenOpP(hn) {
  return (al_equal(hn, "+") || (al_equal(hn, "-") || al_equal(hn, "*")));
}

/** Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree). */
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT21LenExprNodeP(nd) {
  return (
    al_eq(al_at(nd, 0n), sym("list"))
      ? (() => {
        const items = al_at(nd, 1n);
        return (
          pairp(items)
            ? (
              pairp(tail(items))
                ? (
                  pairp(tail(tail(items)))
                    ? (() => {
                      const hn = xafSymLow(xafItemNode(head(items)));
                      return (
                        (!(hn === null))
                          ? (
                            al_truthy(xafT21LenOpP(hn))
                              ? xafAllP(
                                tail(items),
                                ((it) => {
                                  const cnd = xafItemNode(it);
                                  return (al_eq(al_at(cnd, 0n), sym("atom")) ? true : xafT21LenExprNodeP(cnd));
                                })
                              )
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
        );
      })()
      : null
  );
}

/** Check whether a compound length CST node is completely free of leading, inline, or trailing comments. */
// local
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT21LenCmtFreeP(nd) {
  if (al_eq(al_at(nd, 0n), sym("atom"))) {
    return true;
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    return (
      (xafStripBlankTriv(al_at(nd, 2n), null) === null)
        ? xafAllP(
          al_at(nd, 1n),
          ((it) => {
            return ((!al_truthy(xafItemHasCmtsP(it))) ? xafT21LenCmtFreeP(xafItemNode(it)) : null);
          })
        )
        : null
    );
  } else {
    return null;
  }
}

/** Render a comment-free CST item inside a compound length expression onto a single line. */
// local
/** @param {string} src @param {readonly unknown[]} it @param {bigint} col */
function xafT21FlatLenItem(src, it, col) {
  if (al_truthy(xafItemHasCmtsP(it))) {
    return null;
  } else {
    return xafT21FlatLenNode(src, xafItemNode(it), col);
  }
}

/** Join rendered child items of a comment-free compound length list with single spaces. */
// local
/** @param {string} src @param {readonly (readonly unknown[])[]} items @param {bigint} col @param {readonly string[]} acc */
function xafT21FlatLenList(src, items, col, acc) {
  if ((items === null)) {
    return stringJoin(reverse(acc), " ");
  } else {
    const part = xafT21FlatLenItem(src, head(items), col);
    if ((part === null)) {
      return null;
    } else {
      return xafT21FlatLenList(src, tail(items), al_wrap((col + al_wrap((al_len(part) + 1n)))), cons(part, acc));
    }
  }
}

/** Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it. */
/** @param {string} src @param {readonly unknown[]} nd @param {bigint} col */
function xafT21FlatLenNode(src, nd, col) {
  if (al_eq(al_at(nd, 0n), sym("list"))) {
    if ((!(xafStripBlankTriv(al_at(nd, 2n), null) === null))) {
      return null;
    } else {
      const inside = xafT21FlatLenList(src, al_at(nd, 1n), al_wrap((col + 1n)), null);
      if ((inside === null)) {
        return null;
      } else {
        return ("(" + inside + ")");
      }
    }
  } else {
    const out = xafEmitNode(src, nd, col);
    if (al_truthy(xafHasNl(out))) {
      return null;
    } else {
      return out;
    }
  }
}

/** Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line. */
// local
/** @param {readonly (readonly unknown[])[]} items */
function xafT21TagLenItems(items, acc) {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    const cnd = xafItemNode(it);
    const nnd = (al_eq(al_at(cnd, 0n), sym("list")) ? xafT21TagLenNode(cnd) : cnd);
    return xafT21TagLenItems(tail(items), cons(xafMkItem(null, nnd, ""), acc));
  }
}

/** Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression. */
// local
/** @param {readonly unknown[]} nd @returns {readonly unknown[]} */
function xafT21TagLenNode(nd) {
  return [sym("list"), xafT21TagLenItems(al_at(nd, 1n), null), null, -1n, -1n, -1n, sym("t21-len")];
}

/** Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments. */
/** @param {readonly unknown[]} nd */
function xafT21XformLenNode(nd, src) {
  if (((!al_truthy(xafT21LenExprNodeP(nd))) || (!al_truthy(xafT21LenCmtFreeP(nd))))) {
    return [null, nd];
  } else {
    const st = xafNodeStart(nd);
    if (((st < 0n) || (src === null))) {
      return [null, nd];
    } else {
      const flat = xafT21FlatLenNode(src, nd, xafNodeCol(nd));
      const orig = al_sub(src, st, xafNodeEnd(nd));
      if (((!(flat === null)) && (!(al_equal(flat, orig))))) {
        return [true, xafT21TagLenNode(nd)];
      } else {
        return [null, nd];
      }
    }
  }
}

/** Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line. */
// local
/** @param {boolean} chg @param {readonly (readonly unknown[])[]} items @param {readonly unknown[]} orig */
function xafT21RetVecnIf(chg, items, trail, orig) {
  if ((!al_truthy(chg))) {
    return [null, orig];
  } else if (((xafStripBlankTriv(trail, null) === null) &&
    al_truthy(xafAllP(
      items,
      ((it) => {
        return al_bool((!al_truthy(xafItemHasCmtsP(it))));
      })
    )))) {
    return [true, [sym("list"), items, null, -1n, -1n, -1n, sym("t21-len")]];
  } else {
    return [true, xafMkListNode(items, trail)];
  }
}

/** Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line. */
/** @param {readonly unknown[]} nd @param {readonly (readonly unknown[])[]} items */
function xafT21XformVecnType(nd, items, bound, flags, src) {
  const hdIt = head(items);
  const hn = xafSymLow(xafItemNode(hdIt));
  const args = tail(items);
  const argc = xafListLen(args);
  if ((al_truthy(xafT21PolyVecHeadP(hn)) && (argc === 2n))) {
    const eIt = head(args);
    const lIt = head(tail(args));
    const [echg, e2] = xafXformTypeNode(xafItemNode(eIt), bound, flags);
    const [lchg, l2] = xafT21XformLenNode(xafItemNode(lIt), src);
    return xafT21RetVecnIf((al_truthy(echg) ? echg : lchg), [hdIt, xafItemWithNode(eIt, e2), xafItemWithNode(lIt, l2)], al_at(nd, 2n), nd);
  } else if ((al_truthy(xafT21PackedVecHeadP(hn)) && (argc === 1n))) {
    const lIt = head(args);
    const [lchg, l2] = xafT21XformLenNode(xafItemNode(lIt), src);
    return xafT21RetVecnIf(lchg, [hdIt, xafItemWithNode(lIt, l2)], al_at(nd, 2n), nd);
  } else if ((al_truthy(xafT21PolyVecHeadP(hn)) && (argc === 1n))) {
    const eIt = head(args);
    const [echg, e2] = xafXformTypeNode(xafItemNode(eIt), bound, flags);
    return xafRetListIf(echg, [hdIt, xafItemWithNode(eIt, e2)], al_at(nd, 2n), nd);
  } else {
    return [null, nd];
  }
}

/** Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety. */
/** @caps (!io !fs !exec) */
function xafRunWaveT21SelfTests() {
  const all = [true, true, true, true, null, null];
  const fold = [true, true, true, true, true, null];
  return xafAllPass(
    xafStCase(
      "t21c-compound-len-reflow-one-line",
      ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n" + "  -> (vec i64 (+\n" + "               M\n" + "               N))\n" + "  (vec-append a b))\n" + "(def (tail-f N) ((v (f64-vec (+\n" + "                               (* 2 N)\n" + "                               1)))) -> (f64-vec (-\n" + "                                                   (* 2 N)\n" + "                                                   0))\n" + "  (vec-tail v))\n"),
      ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" + "  (vec-append a b))\n" + "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n" + "  (vec-tail v))\n"),
      all
    ),
    xafStCase(
      "t21c-long-compound-len-stays-one-line",
      ("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n" + "                                                                          h)))))\n" + "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" + "  xs)\n"),
      ("(def (wide-concat a b c d e f g h) ((xs\n" + "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" + "  xs)\n"),
      all
    ),
    xafStUnchanged(
      "t21c-all-families-and-disambig-idempotent",
      ("(def (six M N)\n" + "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n" + "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n" + "  -> (? (vec i64 (+ M N)))\n" + "  (vec-append a (vec-push (vec-take a M) 1)))\n" + "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n" + "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n" + "  v)\n" + "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n" + "  (vec-tail v))\n"),
      all
    ),
    xafStCmtOk(
      "t21c-compound-len-comments-preserved",
      ("(def (f M N)\n" + "  ((v (vec i64 (+ M ; left\n" + "                  N)))) ; right\n" + "  -> (vec i64 (+ M N))\n" + "  (let ((x (vec-take v M)))\n" + "    (let ((y (vec-drop v M)))\n" + "      (vec-append x y))))\n"),
      all
    ),
    xafStCase(
      "t21c-body-letstar-and-builtins-preserved",
      ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (let ((x (vec-sub a 0 M)))\n" + "    (let ((y (vec-sub b 0 N)))\n" + "      (vec-append x y))))\n"),
      ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (let* ((x (vec-sub a 0 M))\n" + "         (y (vec-sub b 0 N)))\n" + "    (vec-append x y)))\n"),
      all
    ),
    xafStUnchanged(
      "t21c-fold-macros-does-not-duplicate-vec-push",
      ("(defmacro dup2 (x) `(list ,x ,x))\n" + "(def f ((v (vec i64))) -> (list (vec i64))\n" + "  (list (vec-push v 1) (vec-push v 1)))\n"),
      fold
    ),
    xafStThreadTyping(
      "t21c-compound-uniq-and-bor-no-thread",
      all,
      "(import ext)\n",
      ("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", true),
      ("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", true)
    )
  );
}

