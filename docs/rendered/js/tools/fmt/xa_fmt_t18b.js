// [Alien pure view (js) | 13 fns, 0 structs | 1 effectful]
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Recognize effect tokens without folding a unique type annotation into an effect argument. */
// local
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT18bEffectTokenP(nd) {
  const name = xafSymLow(nd);
  return (
    (!(name === null))
      ? (
        (al_len(name) > 1n)
          ? (
            (al_at(name, 0n) === 33n)
              ? (() => {
                const base = al_sub(name, 1n, al_len(name));
                return (
                  al_bool((!(al_truthy(member(
                    base,
                    ["vec", "map", "record", "strbuf", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "unique"]
                  ))))) &&
                  al_bool((bytesFindByte(name, 0n, 47n) < 0n))
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Detect a direct effect argument or parameter, including a grouped effect list. */
// local
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT18bEffectArgP(nd) {
  return al_or(
    xafT18bEffectTokenP(nd),
    () => (
      al_eq(al_at(nd, 0n), sym("list"))
        ? (
          pairp(al_at(nd, 1n))
            ? xafAllP(
              al_at(nd, 1n),
              ((it) => {
                return xafT18bEffectTokenP(xafItemNode(it));
              })
            )
            : null
        )
        : null
    )
  );
}

/** Recognize the effect-parameter spelling, distinct from a concrete impl's !cap argument. */
// local
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT18bEffectParamP(nd) {
  return (al_truthy(xafT18bEffectTokenP(nd)) ? al_bool((!al_truthy(xafCapSymP(xafSymLow(nd))))) : null);
}

/** Identify the new impl prefix independently of the effect arguments in its target. */
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT18bImplPrefixP(nd) {
  return (
    al_eq(al_at(nd, 0n), sym("list"))
      ? (
        pairp(al_at(nd, 1n))
          ? (() => {
            const [pre, whereIt, constraints] = xafT15SplitWhere(al_at(nd, 1n), null);
            return (
              pairp(pre)
                ? (
                  al_truthy(xafAllP(pre, xafImplConsElemP))
                    ? (
                      ((!(whereIt === null)) && pairp(constraints))
                        ? true
                        : xafAnyP(
                          pre,
                          ((it) => {
                            return xafT18bEffectParamP(xafItemNode(it));
                          })
                        )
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

/** Render one header item inline only when doing so preserves every comment and quoted atom. */
// local
/** @param {string} src @param {readonly unknown[]} it @param {bigint} col */
function xafT18bHeaderItem(src, it, col) {
  if (((!(xafItemTriv(it) === null)) || (al_len(xafItemEol(it)) > 0n))) {
    return null;
  } else {
    return xafT18bHeaderNode(src, xafItemNode(it), col);
  }
}

/** Reflow whitespace in a comment-free header, with no line-break budget for effect argument lists. */
// local
/** @param {string} src @param {readonly (readonly unknown[])[]} items @param {bigint} col @param {readonly string[]} acc */
function xafT18bHeaderList(src, items, col, acc) {
  if ((items === null)) {
    return stringJoin(reverse(acc), " ");
  } else {
    const part = xafT18bHeaderItem(src, head(items), col);
    if ((part === null)) {
      return null;
    } else {
      return xafT18bHeaderList(src, tail(items), al_wrap((col + al_wrap((al_len(part) + 1n)))), cons(part, acc));
    }
  }
}

/** Preserve ordinary atom spelling; fall back to the existing emitter for comment-bearing or complex headers. */
// local
/** @param {string} src @param {readonly unknown[]} nd @param {bigint} col */
function xafT18bHeaderNode(src, nd, col) {
  if (al_eq(al_at(nd, 0n), sym("list"))) {
    if ((!(al_at(nd, 2n) === null))) {
      return null;
    } else {
      const inside = xafT18bHeaderList(src, al_at(nd, 1n), al_wrap((col + 1n)), null);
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

/** Find a direct effect argument or one within a supertrait / :where application. */
// local
/** @param {readonly unknown[]} nd @returns {boolean} */
function xafT18bHeaderEffectP(nd) {
  return al_or(
    xafT18bEffectArgP(nd),
    () => (
      al_eq(al_at(nd, 0n), sym("list"))
        ? xafAnyP(
          al_at(nd, 1n),
          ((it) => {
            return xafT18bHeaderEffectP(xafItemNode(it));
          })
        )
        : null
    )
  );
}

/** Flatten an effectful generic header only when width and trivia permit its normal inline layout. */
/** @param {string} src @param {readonly unknown[]} nd @param {bigint} col */
function xafT18bFlatEffectHeader(src, nd, col) {
  if (al_truthy(xafT18bHeaderEffectP(nd))) {
    return xafT18bHeaderNode(src, nd, col);
  } else {
    return null;
  }
}

/** Hand the ordinary emitter the same item whenever comments, not width, need to break the line. */
/** @param {string} src @param {readonly unknown[]} it @param {bigint} col @returns {string} */
function xafT18bEmitTraitHdrItem(src, it, col) {
  const nd = xafItemNode(it);
  const flat = (al_truthy(xafT18bHeaderEffectP(nd)) ? xafT18bHeaderItem(src, it, col) : null);
  if ((flat === null)) {
    return xafEmitItemBody(src, it, col);
  } else {
    return flat;
  }
}

/** Force a declaration rebuild only where a comment-free effect header is not already canonical. */
/** @param {readonly (readonly unknown[])[]} hdr @returns {boolean} */
function xafT18bTraitHdrChangeP(hdr, bound) {
  const src = al_map_get_or(bound, "__xaf_src__", "");
  return (
    (al_len(src) > 0n)
      ? xafAnyP(
        hdr,
        ((it) => {
          const nd = xafItemNode(it);
          const start = xafNodeStart(nd);
          const stop = xafNodeEnd(nd);
          const flat = (
            ((start >= 0n) && al_truthy(xafT18bHeaderEffectP(nd)))
              ? xafT18bHeaderItem(src, it, xafNodeCol(nd))
              : null
          );
          return (al_bool((!(flat === null))) && al_bool((!(al_equal(flat, al_sub(src, start, stop))))));
        })
      )
      : null
  );
}

/** Rebuild only the receiver expression of a pack, leaving the effect-bearing trait spec as type syntax. */
function xafT18bXformPack(nd, items, bound, flags) {
  if ((!(xafListLen(items) === 3n))) {
    return [null, nd];
  } else {
    const receiver = nth(2n, items);
    const [changed, value] = xafXformNode(xafItemNode(receiver), bound, flags);
    return xafRetListIf(
      changed,
      [head(items), head(tail(items)), xafItemWithNode(receiver, value)],
      al_at(nd, 2n),
      nd
    );
  }
}

/** Exercise reflow and idempotence for explicit, grouped and constraint-determined effects. */
/** @caps (!io !fs !exec) */
function xafRunWaveT18bSelfTests() {
  const flags = [true, true, true, true, null, null];
  return xafAllPass(
    xafStCase(
      "t18b-effect-impl-header-reflow",
      ("(impl (s !e :where (Store s !e)) (Store (Cached s)\n" + "  !e)\n" + "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
      ("(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" + "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
      flags
    ),
    xafStUnchanged(
      "t18b-headers-and-pack",
      ("(trait (Store s !e)\n" + "  (store-get ((x s)) -> str !e))\n" + "(impl (Store Db (!io !fs))\n" + "  (def store-get ((x Db)) -> str (!io !fs) (Db-label x)))\n" + "(def (get-store s !e :where (Store s !e)) ((x s)) -> str !e\n" + "  (store-get x))\n" + "(def wrap ((x Db)) -> (dyn (Store (!io !fs)))\n" + "  (pack-dyn (Store (!io !fs)) x))\n"),
      flags
    ),
    xafStCase(
      "t18b-where-effect-arguments-stay-with-constraint",
      ("(def (load s :where (Store s\n" + "  (!io !fs))) ((x s)) -> str\n" + "  (store-get x))\n"),
      ("(def (load s :where (Store s (!io !fs))) ((x s)) -> str\n" + "  (store-get x))\n"),
      flags
    )
  );
}

