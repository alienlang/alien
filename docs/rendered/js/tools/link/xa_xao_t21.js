// [Alien pure view (js) | 55 fns, 0 structs | 2 effectful]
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
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot. */
/** @param {string} hs @returns {boolean} */
function xalT21VecHeadP(hs) {
  return (al_equal(hs, "vec") || (al_equal(hs, "!vec") || al_equal(hs, "&vec")));
}

/** Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings. */
/** @param {string} hs @returns {boolean} */
function xalT21LenvecHeadP(hs) {
  return (
    al_equal(hs, "f64-vec") ||
    (
      al_equal(hs, "i64-vec") ||
      (
        al_equal(hs, "f32-vec") ||
        (
          al_equal(hs, "i32-vec") ||
          (
            al_equal(hs, "u8-vec") ||
            (
              al_equal(hs, "!f64-vec") ||
              (
                al_equal(hs, "!i64-vec") ||
                (
                  al_equal(hs, "!f32-vec") ||
                  (
                    al_equal(hs, "!i32-vec") ||
                    (
                      al_equal(hs, "!u8-vec") ||
                      (
                        al_equal(hs, "&f64-vec") ||
                        (
                          al_equal(hs, "&i64-vec") ||
                          (al_equal(hs, "&f32-vec") || (al_equal(hs, "&i32-vec") || al_equal(hs, "&u8-vec")))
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

/** True for an exact integer literal (non-float number). */
/** @returns {boolean} */
function xalT21IntLitP(x) {
  return (numberp(x) && al_bool((!f64p(x))));
}

/** Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input. */
/** @param {bigint} lim @returns {boolean} */
function xalT21InBoundP(x, lim) {
  return (al_truthy(xalT21IntLitP(x)) ? (al_bool((x >= (0n - lim))) && al_bool((x <= lim))) : null);
}

/** Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`). */
/** @param {string} s @returns {boolean} */
function xalT21PrimTypeP(s) {
  return xalT15MemberP(
    s,
    [
      "any",
      "t",
      "nil",
      "_",
      "i64",
      "int",
      "fixnum",
      "f64",
      "float",
      "bool",
      "boolean",
      "str",
      "string",
      "sym",
      "symbol",
      "slice",
      "strbuf",
      "f64-vec",
      "i64-vec",
      "f32-vec",
      "i32-vec",
      "u8-vec",
      "vec",
      "vector",
      "pvec",
      "map",
      "pid",
      "pair",
      "list",
      "fn",
      "function",
      "values",
      "struct",
      "data",
      "type",
      "module",
      "import",
      "?",
      "tuple",
      "future",
      "or",
      "record",
      "dyn",
      "num",
      "number"
    ]
  );
}

/** Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`). */
/** @returns {(string | null)} */
function xalT21LenSymName(x) {
  if ((!symbolp(x))) {
    return null;
  } else {
    const s = stringDowncase(al_str(x));
    if ((al_len(s) === 0n)) {
      return null;
    } else if ((al_at(s, 0n) === 33n)) {
      return null;
    } else if (al_truthy(xalT21PrimTypeP(s))) {
      return null;
    } else {
      return s;
    }
  }
}

/** Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound. */
/** @param {string} v */
function xalT21Insert(v, c, ts, acc) {
  if (al_equal(c, 0n)) {
    return cons(true, append(reverse(acc), ts));
  } else if ((ts === null)) {
    return cons(true, reverse(cons(cons(v, c), acc)));
  } else {
    const e = head(ts);
    if (al_truthy(xalT18StrLtP(v, head(e)))) {
      return cons(true, append(reverse(cons(cons(v, c), acc)), ts));
    } else if (al_truthy(xalT18StrLtP(head(e), v))) {
      return xalT21Insert(v, c, tail(ts), cons(e, acc));
    } else {
      const n = (c + tail(e));
      if ((!(al_truthy(xalT21InBoundP(n, 1073741824n))))) {
        return null;
      } else if (al_equal(n, 0n)) {
        return cons(true, append(reverse(acc), tail(ts)));
      } else {
        return cons(true, append(reverse(cons(cons(v, n), acc)), tail(ts)));
      }
    }
  }
}

/** Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow. */
function xalT21InsertAll(xs, ts) {
  if ((xs === null)) {
    return cons(true, ts);
  } else {
    const e = head(xs);
    const r = (
      al_truthy(xalT21InBoundP(tail(e), 1073741824n))
        ? xalT21Insert(head(e), tail(e), ts, null)
        : null
    );
    if ((r === null)) {
      return null;
    } else {
      return xalT21InsertAll(tail(xs), tail(r));
    }
  }
}

/** Scales a canonical term list by exact integer `k` within the 2^30 work bound. */
function xalT21ScaleTerms(ts, k, acc) {
  if ((ts === null)) {
    return cons(true, reverse(acc));
  } else {
    const n = (k * tail(head(ts)));
    if (al_truthy(xalT21InBoundP(n, 1073741824n))) {
      return xalT21ScaleTerms(tail(ts), k, (al_equal(n, 0n) ? acc : cons(cons(head(head(ts)), n), acc)));
    } else {
      return null;
    }
  }
}

/** Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap. */
function xalT21WorkAdd(a, b) {
  if ((al_truthy(a) && al_truthy(b))) {
    const c = (head(a) + head(b));
    const r = xalT21InsertAll(nth(1n, b), nth(1n, a));
    if ((al_truthy(r) && al_truthy(xalT21InBoundP(c, 1073741824n)) && (xalListLen(tail(r)) <= 16n))) {
      return [c, tail(r)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scales one work form by exact integer `k` within the 2^30 work bound. */
function xalT21WorkScale(a, k) {
  if ((al_truthy(a) && al_truthy(xalT21InBoundP(k, 1073741824n)))) {
    const c = (head(a) * k);
    const r = xalT21ScaleTerms(nth(1n, a), k, null);
    if ((al_truthy(r) && al_truthy(xalT21InBoundP(c, 1073741824n)))) {
      return [c, tail(r)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Checks that every final canonical coefficient lies within `[-lim, lim]`. */
/** @param {bigint} lim @returns {boolean} */
function xalT21CoeffsInBoundP(ts, lim) {
  if ((ts === null)) {
    return true;
  } else if (al_truthy(xalT21InBoundP(tail(head(ts)), lim))) {
    return xalT21CoeffsInBoundP(tail(ts), lim);
  } else {
    return null;
  }
}

/** Pushes child operands of a length application onto the parser budget worklist at `depth`. */
/** @param {bigint} depth */
function xalT21PushNodes(xs, depth, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalT21PushNodes(tail(xs), depth, cons(cons(head(xs), depth), acc));
  }
}

/** Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`). */
/** @param {bigint} count @param {XalStrset} names @param {boolean} signed @returns {boolean} */
function xalT21Scan(pending, count, names, signed) {
  if ((pending === null)) {
    return al_bool((xalListLen(mapKeys(names)) <= 8n));
  } else if (((count >= 32n) || (tail(head(pending)) > 8n))) {
    return null;
  } else {
    const node = head(head(pending));
    const depth = tail(head(pending));
    const rem = tail(pending);
    if (pairp(node)) {
      if (al_truthy(xalXifProperListP(node))) {
        return xalT21Scan(xalT21PushNodes(tail(node), al_wrap((depth + 1n)), rem), al_wrap((count + 1n)), names, signed);
      } else {
        return null;
      }
    } else if ((al_truthy(xalT21IntLitP(node)) && (!al_truthy(signed)) && (node < 0n))) {
      return null;
    } else {
      const nm = xalT21LenSymName(node);
      return xalT21Scan(rem, al_wrap((count + 1n)), (al_truthy(nm) ? mapPut(names, nm, true) : names), signed);
    }
  }
}

/** Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget. */
/** @param {boolean} signed */
function xalT21ParseWork(x, signed) {
  const nm = xalT21LenSymName(x);
  if (al_truthy(xalT21InBoundP(x, 1048576n))) {
    return [x, null];
  } else if (al_truthy(xalT21IntLitP(x))) {
    return null;
  } else if (al_truthy(nm)) {
    return [0n, [cons(nm, 1n)]];
  } else if ((pairp(x) && al_truthy(xalXifProperListP(x)) && symbolp(head(x)) && (!(head(x) === null)))) {
    return xalT21ParseOp(x, signed);
  } else {
    return null;
  }
}

/** Folds a validated `+` operand list left to right within work bounds. */
/** @param {boolean} signed */
function xalT21ParseSum(xs, w, signed) {
  if (((xs === null) || (w === null))) {
    return w;
  } else {
    return xalT21ParseSum(tail(xs), xalT21WorkAdd(w, xalT21ParseWork(head(xs), signed)), signed);
  }
}

/** Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application. */
/** @param {boolean} signed */
function xalT21ParseOp(x, signed) {
  const op = al_str(head(x));
  const xs = tail(x);
  const n = xalListLen(xs);
  if (al_equal(op, "+")) {
    if (((n >= 2n) && (n <= 8n))) {
      return xalT21ParseSum(xs, [0n, null], signed);
    } else {
      return null;
    }
  } else if (al_equal(op, "-")) {
    if ((n === 2n)) {
      return xalT21WorkAdd(xalT21ParseWork(head(xs), signed), xalT21WorkScale(xalT21ParseWork(nth(1n, xs), signed), -1n));
    } else {
      return null;
    }
  } else if (al_equal(op, "*")) {
    if ((!(n === 2n))) {
      return null;
    } else if (al_truthy(xalT21InBoundP(head(xs), 1048576n))) {
      if ((al_truthy(signed) || (head(xs) >= 0n))) {
        return xalT21WorkScale(xalT21ParseWork(nth(1n, xs), signed), head(xs));
      } else {
        return null;
      }
    } else if (al_truthy(xalT21InBoundP(nth(1n, xs), 1048576n))) {
      if ((al_truthy(signed) || (nth(1n, xs) >= 0n))) {
        return xalT21WorkScale(xalT21ParseWork(head(xs), signed), nth(1n, xs));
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

/** Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants. */
/** @param {boolean} signed @returns {boolean} */
function xalT21VlinOkP(expr, signed) {
  if ((!(al_truthy(xalT21Scan([cons(expr, 1n)], 0n, new Map(), signed))))) {
    return null;
  } else {
    const w = xalT21ParseWork(expr, signed);
    return (
      (!(w === null))
        ? (
          al_truthy(xalT21InBoundP(head(w), 1048576n))
            ? (
              al_truthy(xalT21CoeffsInBoundP(nth(1n, w), 1048576n))
                ? (al_truthy(signed) ? signed : (al_bool((!(nth(1n, w) === null))) || al_bool((head(w) >= 0n))))
                : null
            )
            : null
        )
        : null
    );
  }
}

/** True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc. */
/** @returns {boolean} */
function xalT21VecFormP(x) {
  if ((pairp(x) && al_truthy(xalXifProperListP(x)) && symbolp(head(x)) && (!(head(x) === null)))) {
    const hs = stringDowncase(al_str(head(x)));
    const n = xalListLen(x);
    return al_or(
      (al_truthy(xalT21VecHeadP(hs)) ? al_bool((n === 3n)) : null),
      () => (al_truthy(xalT21LenvecHeadP(hs)) ? al_bool((n === 2n)) : null)
    );
  } else {
    return null;
  }
}

/** Length slot of a validated `xal-t21-vec-form-p` vector type. */
function xalT21VecLenOf(x) {
  if ((xalListLen(x) === 3n)) {
    return nth(2n, x);
  } else {
    return nth(1n, x);
  }
}

/** Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression). */
/** @returns {boolean} */
function xalT21VecTypeOkP(x) {
  const l = xalT21VecLenOf(x);
  if (al_truthy(xalT21IntLitP(l))) {
    return (al_bool((l >= 0n)) && al_bool((l <= 1048576n)));
  } else if (symbolp(l)) {
    return al_bool((!(xalT21LenSymName(l) === null)));
  } else if (pairp(l)) {
    return xalT21VlinOkP(l, null);
  } else {
    return null;
  }
}

/** Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation. */
function xalT21VecPushTypes(x, rem) {
  if ((xalListLen(x) === 3n)) {
    return cons(nth(1n, x), rem);
  } else {
    return rem;
  }
}

/** Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type. */
/** @returns {boolean} */
function xalT21RecFieldsOkP(items) {
  if ((!pairp(items))) {
    return true;
  } else if ((symbolp(head(items)) &&
    (!(head(items) === null)) &&
    al_equal(stringDowncase(al_str(head(items))), "&open"))) {
    return true;
  } else {
    const it = head(items);
    const fty = ((!(pairp(it) && pairp(tail(it)))) ? null : (pairp(tail(tail(it))) ? nth(2n, it) : nth(1n, it)));
    if ((al_truthy(xalT21VecFormP(fty)) && pairp(xalT21VecLenOf(fty)))) {
      return null;
    } else {
      return xalT21RecFieldsOkP(tail(items));
    }
  }
}

/** Canonical XIF1 feature marker string for Wave-T21. */
/** @returns {string} */
function xalT21MarkerStr() {
  return "(__xa_xif_feat \"t21\")";
}

/** Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix. */
/** @param {string} s @returns {boolean} */
function xalT21DescStrP(s) {
  const idx = stringFind(s, "#L:", 0n);
  if ((idx < 0n)) {
    return null;
  } else {
    const r = tryParseLisp(al_sub(s, al_wrap((idx + 3n)), al_len(s)));
    return (
      al_eq(al_at(r, 0n), sym("ok"))
        ? (
          pairp(al_at(r, 1n))
            ? ((tail(al_at(r, 1n)) === null) ? xalT21VlinOkP(head(al_at(r, 1n)), true) : null)
            : null
        )
        : null
    );
  }
}

/** Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears. */
/** @param {bigint} n @returns {boolean} */
function xalT21TypesNeedP(stk, n) {
  if ((stk === null)) {
    return null;
  } else if ((n > 100000n)) {
    throw new Error("XIF1: length feature scan exceeds the type budget");
  } else if (stringp(head(stk))) {
    if ((stringFind(head(stk), "#L:", 0n) >= 0n)) {
      return true;
    } else {
      return xalT21TypesNeedP(tail(stk), al_wrap((n + 1n)));
    }
  } else if ((!(pairp(head(stk)) && al_truthy(xalXifProperListP(head(stk)))))) {
    return xalT21TypesNeedP(tail(stk), al_wrap((n + 1n)));
  } else if ((!(symbolp(head(head(stk))) && (!(head(head(stk)) === null))))) {
    return xalT21TypesNeedP(xalXifPushElems(head(stk), tail(stk)), al_wrap((n + 1n)));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    const hs = stringDowncase(al_str(head(x)));
    if (al_equal(hs, "quote")) {
      return xalT21TypesNeedP(rem, al_wrap((n + 1n)));
    } else if (al_truthy(xalT21VecFormP(x))) {
      if (pairp(xalT21VecLenOf(x))) {
        return true;
      } else {
        return xalT21TypesNeedP(xalT21VecPushTypes(x, rem), al_wrap((n + 1n)));
      }
    } else if ((al_equal(hs, "record") || al_equal(hs, "!record") || al_equal(hs, "&record"))) {
      return xalT21TypesNeedP(xalXifRecPushTypes(tail(x), rem), al_wrap((n + 1n)));
    } else if ((al_equal(hs, "fn") && pairp(tail(x)) && pairp(tail(tail(x))))) {
      const rem1 = cons(nth(2n, x), rem);
      return xalT21TypesNeedP((al_truthy(xalXifProperListP(nth(1n, x))) ? append(nth(1n, x), rem1) : rem1), al_wrap((n + 1n)));
    } else if ((al_equal(hs, "dyn") && pairp(tail(x)) && pairp(nth(1n, x)))) {
      return xalT21TypesNeedP(xalT18DynPushTypes(x, rem), al_wrap((n + 1n)));
    } else {
      return xalT21TypesNeedP(xalXifPushElems(tail(x), rem), al_wrap((n + 1n)));
    }
  }
}

/** Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`. */
function xalT21WhereTypes(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else if ((symbolp(head(xs)) &&
    (!(head(xs) === null)) &&
    al_equal(stringDowncase(al_str(head(xs))), ":where"))) {
    return append(tail(xs), acc);
  } else {
    return xalT21WhereTypes(tail(xs), acc);
  }
}

/** Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form. */
function xalT21DefTypes(f, acc) {
  if ((!(pairp(f) && pairp(tail(f)) && pairp(tail(tail(f)))))) {
    return acc;
  } else {
    const hdr = nth(1n, f);
    const a1 = (pairp(hdr) ? xalT21WhereTypes(tail(hdr), acc) : acc);
    const a2 = xalXifStubParamTypes(nth(2n, f), a1);
    const tail_2 = tail(tail(tail(f)));
    if ((pairp(tail_2) &&
      symbolp(head(tail_2)) &&
      al_equal(al_str(head(tail_2)), "->") &&
      pairp(tail(tail_2)))) {
      return cons(nth(1n, tail_2), a2);
    } else {
      return a2;
    }
  }
}

/** Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples. */
function xalT21TmethodsTypes(ms, acc) {
  if ((!pairp(ms))) {
    return acc;
  } else {
    const m = head(ms);
    return xalT21TmethodsTypes(tail(ms), (
      (pairp(m) && pairp(tail(m)) && pairp(tail(tail(m))))
        ? xalXifStubParamTypes(nth(1n, m), cons(nth(2n, m), acc))
        : acc
    ));
  }
}

/** Collects associated-type RHS types from `__xa_impl_meta2` bindings. */
function xalT21BindsTypes(bs, acc) {
  if ((!pairp(bs))) {
    return acc;
  } else {
    return xalT21BindsTypes(tail(bs), ((pairp(head(bs)) && pairp(tail(head(bs)))) ? cons(nth(1n, head(bs)), acc) : acc));
  }
}

/** Collects descriptor codes and raw field types from `__xa_data_meta` variants. */
function xalT21DataTypes(vmeta, rawvars, acc) {
  if (pairp(vmeta)) {
    const v = head(vmeta);
    return xalT21DataTypes(tail(vmeta), rawvars, ((pairp(v) && (xalListLen(v) >= 4n) && pairp(nth(3n, v))) ? append(nth(3n, v), acc) : acc));
  } else if (pairp(rawvars)) {
    const v = head(rawvars);
    return xalT21DataTypes(null, tail(rawvars), ((pairp(v) && pairp(tail(v))) ? append(tail(v), acc) : acc));
  } else {
    return acc;
  }
}

/** Collects signature types from a template's `def` forms and `links` stubs. */
function xalT21DefsLinksTypes(defs, links, acc) {
  if (pairp(defs)) {
    return xalT21DefsLinksTypes(tail(defs), links, xalT21DefTypes(head(defs), acc));
  } else if (pairp(links)) {
    const e = head(links);
    return xalT21DefsLinksTypes(null, tail(links), (
      (pairp(e) && (xalListLen(e) >= 6n) && pairp(nth(5n, e)))
        ? xalT21DefTypes(nth(5n, e), acc)
        : acc
    ));
  } else {
    return acc;
  }
}

/** Extracts the type-position worklist of a parsed XIF1 metadata record `f`. */
function xalT21MetaFormTypes(f) {
  const h = stringDowncase(al_str(head(f)));
  const ml = xalListLen(f);
  if (al_equal(h, "__xa_type_meta")) {
    const a0 = ((ml >= 5n) ? [nth(4n, f)] : null);
    if (((ml === 6n) &&
      pairp(nth(5n, f)) &&
      symbolp(head(nth(5n, f))) &&
      al_equal(stringDowncase(al_str(head(nth(5n, f)))), "ctr") &&
      pairp(tail(nth(5n, f))))) {
      return cons(nth(1n, nth(5n, f)), a0);
    } else {
      return a0;
    }
  } else if (al_equal(h, "__xa_struct_meta")) {
    const a0 = (((ml >= 4n) && pairp(nth(3n, f))) ? nth(3n, f) : null);
    if (((ml >= 6n) && pairp(nth(5n, f)))) {
      return append(nth(5n, f), a0);
    } else {
      return a0;
    }
  } else if (al_equal(h, "__xa_data_meta")) {
    return xalT21DataTypes(((ml >= 4n) ? nth(3n, f) : null), ((ml >= 7n) ? nth(6n, f) : null), null);
  } else if ((al_equal(h, "__xa_trait_meta") || al_equal(h, "__xa_trait_meta2"))) {
    if ((ml >= 5n)) {
      return xalT21TmethodsTypes(nth(4n, f), null);
    } else {
      return null;
    }
  } else if (al_equal(h, "__xa_impl_meta2")) {
    if ((ml >= 6n)) {
      return xalT21BindsTypes(nth(5n, f), null);
    } else {
      return null;
    }
  } else if (al_equal(h, "__xa_tgen_meta")) {
    return xalT21DefsLinksTypes(((ml >= 4n) ? [nth(3n, f)] : null), ((ml >= 5n) ? nth(4n, f) : null), null);
  } else if (al_equal(h, "__xa_pimpl_meta")) {
    return xalT21DefsLinksTypes(((ml >= 7n) ? nth(6n, f) : null), ((ml >= 8n) ? nth(7n, f) : null), null);
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return xalT21DefsLinksTypes(((ml >= 5n) ? [nth(4n, f)] : null), ((ml >= 6n) ? nth(5n, f) : null), null);
  } else {
    return null;
  }
}

/** True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor). */
/** @param {string} m @returns {boolean} */
function xalT21MetaNeedsMarkerP(m) {
  if (((stringFind(m, "vec", 0n) < 0n) && (stringFind(m, "#L:", 0n) < 0n))) {
    return null;
  } else {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
      return null;
    } else {
      return xalT21TypesNeedP(xalT21MetaFormTypes(head(al_at(r, 1n))), 0n);
    }
  }
}

/** True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types). */
/** @param {string} stub @returns {boolean} */
function xalT21StubNeedsMarkerP(stub) {
  if ((stringFind(stub, "vec", 0n) < 0n)) {
    return null;
  } else {
    const r = tryParseLisp(stub);
    if ((!(al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && pairp(head(al_at(r, 1n)))))) {
      return null;
    } else {
      return xalT21TypesNeedP(xalT21DefTypes(head(al_at(r, 1n)), null), 0n);
    }
  }
}

/** Scans an interface's metadata list for any record requiring the `t21` marker. */
/** @param {XalStrlist} ms @returns {boolean} */
function xalT21MetasNeedMarkerP(ms) {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xalT21MetaNeedsMarkerP(head(ms)))) {
    return true;
  } else {
    return xalT21MetasNeedMarkerP(tail(ms));
  }
}

/** Scans an interface's parsed signature vector list for any stub requiring the `t21` marker. */
/** @param {XalVeclist} sigs @returns {boolean} */
function xalT21SigsNeedMarkerP(sigs) {
  if ((sigs === null)) {
    return null;
  } else if (al_truthy(xalT21StubNeedsMarkerP(al_at(head(sigs), 2n)))) {
    return true;
  } else {
    return xalT21SigsNeedMarkerP(tail(sigs));
  }
}

/** Validates every compound length and `#L:` descriptor string in a metadata type worklist. */
/** @param {bigint} n @returns {boolean} */
function xalT21TypesValidP(stk, n) {
  if ((stk === null)) {
    return true;
  } else if ((n > 100000n)) {
    return null;
  } else if (stringp(head(stk))) {
    if ((stringFind(head(stk), "#L:", 0n) >= 0n)) {
      return (al_truthy(xalT21DescStrP(head(stk))) ? xalT21TypesValidP(tail(stk), al_wrap((n + 1n))) : null);
    } else {
      return xalT21TypesValidP(tail(stk), al_wrap((n + 1n)));
    }
  } else if ((!(pairp(head(stk)) && al_truthy(xalXifProperListP(head(stk)))))) {
    return xalT21TypesValidP(tail(stk), al_wrap((n + 1n)));
  } else if ((!(symbolp(head(head(stk))) && (!(head(head(stk)) === null))))) {
    return xalT21TypesValidP(xalXifPushElems(head(stk), tail(stk)), al_wrap((n + 1n)));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    const hs = stringDowncase(al_str(head(x)));
    if (al_equal(hs, "quote")) {
      return xalT21TypesValidP(rem, al_wrap((n + 1n)));
    } else if (al_truthy(xalT21VecFormP(x))) {
      return (
        al_truthy(xalT21VecTypeOkP(x))
          ? xalT21TypesValidP(xalT21VecPushTypes(x, rem), al_wrap((n + 1n)))
          : null
      );
    } else if ((al_equal(hs, "record") || al_equal(hs, "!record") || al_equal(hs, "&record"))) {
      return (
        al_truthy(xalT21RecFieldsOkP(tail(x)))
          ? xalT21TypesValidP(xalXifRecPushTypes(tail(x), rem), al_wrap((n + 1n)))
          : null
      );
    } else if ((al_equal(hs, "fn") && pairp(tail(x)) && pairp(tail(tail(x))))) {
      const rem1 = cons(nth(2n, x), rem);
      return xalT21TypesValidP((al_truthy(xalXifProperListP(nth(1n, x))) ? append(nth(1n, x), rem1) : rem1), al_wrap((n + 1n)));
    } else if ((al_equal(hs, "dyn") && pairp(tail(x)) && pairp(nth(1n, x)))) {
      return xalT21TypesValidP(xalT18DynPushTypes(x, rem), al_wrap((n + 1n)));
    } else {
      return xalT21TypesValidP(xalXifPushElems(tail(x), rem), al_wrap((n + 1n)));
    }
  }
}

/** Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`. */
/** @param {XalStrlist} ms @returns {boolean} */
function xalT21MetasVlinOkP(ms) {
  if ((ms === null)) {
    return true;
  } else if (((stringFind(head(ms), "vec", 0n) < 0n) && (stringFind(head(ms), "#L:", 0n) < 0n))) {
    return xalT21MetasVlinOkP(tail(ms));
  } else {
    const r = tryParseLisp(head(ms));
    return (
      al_eq(al_at(r, 0n), sym("ok"))
        ? (
          pairp(al_at(r, 1n))
            ? (
              pairp(head(al_at(r, 1n)))
                ? (
                  al_truthy(xalT21TypesValidP(xalT21MetaFormTypes(head(al_at(r, 1n))), 0n))
                    ? xalT21MetasVlinOkP(tail(ms))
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

/** Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed. */
/** @param {XalStrlist} metas @param {XalVeclist} sigs @returns {boolean} */
function xalT21IfaceOkP(metas, sigs) {
  return (
    al_truthy(xalT21MetasVlinOkP(metas))
      ? (
        al_truthy(xalT15MemberP(xalT21MarkerStr(), metas))
          ? true
          : al_bool((!(al_truthy(xalT21MetasNeedMarkerP(metas)) || al_truthy(xalT21SigsNeedMarkerP(sigs)))))
      )
      : null
  );
}

/** Classifies one producer interface record: `2` (has `t21` marker), `1` (valid without `t21`), or `-1` (missing `t21`). */
/** @param {readonly unknown[]} rec @returns {bigint} */
function xalT21ProducerStatus(rec) {
  const metas = al_at(rec, 1n);
  const sigs = al_at(rec, 2n);
  if (al_truthy(xalT15MemberP(xalT21MarkerStr(), metas))) {
    return 2n;
  } else if ((al_truthy(xalT21MetasNeedMarkerP(metas)) || al_truthy(xalT21SigsNeedMarkerP(sigs)))) {
    return -1n;
  } else {
    return 1n;
  }
}

/** Builds the per-producer Wave-T21 status cache (`idx -> 1|2|-1`) stored in `ictx` slot 6. */
/** @param {XalIdxvecmap} imap @param {XalIntlist} ks @param {XalIdxintmap} acc @returns {XalIdxintmap} */
function xalT21StatusMap(imap, ks, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const u = head(ks);
    const rec = (imap.get(u) ?? null);
    return xalT21StatusMap(imap, tail(ks), mapPut(acc, u, (al_truthy(rec) ? xalT21ProducerStatus(rec) : 1n)));
  }
}

/** Formats the exact Section 7.1 missing-marker diagnostic for producer unit `u`. */
/** @param {bigint} u @returns {string} */
function xalT21MissingErr(u) {
  return ("cross-unit interface of " + al_str(u) + " uses Wave-T21 records without the t21 marker");
}

/** Validates producer `u` directly against `imap` before flattening metadata, raising on a missing `t21` marker. */
/** @param {bigint} u @param {XalIdxvecmap} imap @returns {boolean} */
function xalT21ChkProducer(u, imap) {
  const rec = (imap.get(u) ?? null);
  if ((al_truthy(rec) && (xalT21ProducerStatus(rec) === -1n))) {
    throw new Error(xalT21MissingErr(u));
  } else {
    return true;
  }
}

/** Validates producer `u` using the cached status map in `ictx` slot 6 (or `imap`), raising on a missing `t21` marker. */
/** @param {bigint} u @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21ChkProducerCtx(u, ictx) {
  const stmap = al_vec_get_or(ictx, 6n, null);
  if ((stmap === null)) {
    return xalT21ChkProducer(u, al_at(ictx, 0n));
  } else if ((al_map_get_or(stmap, u, 1n) === -1n)) {
    throw new Error(xalT21MissingErr(u));
  } else {
    return true;
  }
}

/** True when producer `u`'s interface carries `(__xa_xif_feat "t21")`. */
/** @param {bigint} u @param {readonly unknown[]} ictx @returns {boolean} */
function xalT21ProducerHasMarkerP(u, ictx) {
  const stmap = al_vec_get_or(ictx, 6n, null);
  if ((stmap === null)) {
    const rec = ((al_at(ictx, 0n)).get(u) ?? null);
    return ((!(rec === null)) ? xalT15MemberP(xalT21MarkerStr(), al_at(rec, 1n)) : null);
  } else {
    return al_bool((al_map_get_or(stmap, u, 1n) === 2n));
  }
}

/** Partitions sorted signature names by their producing unit index, adding every signature producer to `pset`. */
/** @param {XalStrlist} snames @param {XalVecmap} smap @param {XalIdxset} pset @param {ReadonlyMap<bigint, XalStrlist>} psigs */
function xalT21GroupSigs(snames, smap, pset, psigs) {
  if ((snames === null)) {
    return cons(pset, psigs);
  } else {
    const nm = head(snames);
    const rec = (smap.get(nm) ?? null);
    const u = al_at(rec, 0n);
    return xalT21GroupSigs(tail(snames), smap, mapPut(pset, u, true), mapPut(psigs, u, cons(nm, al_map_get_or(psigs, u, null))));
  }
}

/** Emits `(xif-unit <idx> <t21-p>)` followed by that producer's metadata and sorted signatures for each producer in `pids`. */
/** @param {XalIntlist} pids @param {XalIdxset} mset @param {ReadonlyMap<bigint, XalStrlist>} psigs @param {readonly unknown[]} ictx @param {XalStrlist} acc @returns {XalStrlist} */
function xalT21EmitGroups(pids, mset, psigs, ictx, acc) {
  if ((pids === null)) {
    return acc;
  } else {
    const u = head(pids);
    const _chk = xalT21ChkProducerCtx(u, ictx);
    const imap = al_at(ictx, 0n);
    const smap = al_at(ictx, 2n);
    const umRev = (mset.has(u) ? xalXifMetaItemsOne(al_at((imap.get(u) ?? null), 1n), null) : null);
    const usRev = xalXifSigItems(reverse(al_map_get_or(psigs, u, null)), smap, null);
    if (((umRev === null) && (usRev === null))) {
      return xalT21EmitGroups(tail(pids), mset, psigs, ictx, acc);
    } else {
      const hdr = ("(xif-unit " + al_str(u) + (al_truthy(xalT21ProducerHasMarkerP(u, ictx)) ? " t)\n" : " nil)\n"));
      return xalT21EmitGroups(tail(pids), mset, psigs, ictx, append(usRev, append(umRev, cons(hdr, acc))));
    }
  }
}

/** Shared producer-grouped serializer for `xal-xif-meta-text-for` (phase-2 metadata imports; pins stay outside groups). */
/** @param {XalIdxset} mods @param {readonly unknown[]} ictx @returns {string} */
function xalT21MetaTextFor(mods, ictx) {
  const pids = xalXifSortFx(mapKeys(mods));
  const items = ((pids === null) ? null : xalT21EmitGroups(pids, mods, new Map(), ictx, null));
  if ((items === null)) {
    return "";
  } else {
    return bytesConcat(cons("(", append(reverse(items), [")\n"])));
  }
}

/** Shared producer-grouped serializer for `xal-xif-text-of` (both metadata and signatures grouped per producer; `xif-ustd` outside). */
/** @param {XalIdxset} mods @param {XalStrlist} snames @param {XalStrlist} uItems @param {readonly unknown[]} ictx @returns {string} */
function xalT21TextOf(mods, snames, uItems, ictx) {
  const sg = xalT21GroupSigs(snames, al_at(ictx, 2n), mods, new Map());
  const pids = xalXifSortFx(mapKeys(head(sg)));
  const gItems = ((pids === null) ? null : xalT21EmitGroups(pids, mods, tail(sg), ictx, null));
  if (((gItems === null) && (uItems === null))) {
    return "";
  } else {
    return bytesConcat(cons("(", append(reverse(gItems), append(reverse(uItems), [")\n"]))));
  }
}

/** Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation. */
/** @returns {(string | null)} */
function xalT21StGrammar() {
  const okStubs = [
    "(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
    "(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
    "(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
    "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
    "(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)"
  ];
  const badStubs = [
    "(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
    "(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
    "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
    "(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
    "(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)"
  ];
  if ((!(al_truthy(xalXifValidMetaP("(__xa_xif_feat \"t21\")")) &&
    (!(al_truthy(xalXifValidMetaP("(__xa_xif_feat \"t99\")")))) &&
    (xalXifMetaDupKey("(__xa_xif_feat \"t21\")") === null)))) {
    return "Self-test failed: Wave-T21 feature marker validation or dup key";
  } else if ((!(al_truthy(xalT21StAllStubsP(okStubs, true))))) {
    return "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub";
  } else if ((!(al_truthy(xalT21StAllStubsP(badStubs, null))))) {
    return "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub";
  } else {
    return null;
  }
}

/** Checks that every stub in `xs` matches expected validity `want`. */
/** @param {XalStrlist} xs @param {boolean} want @returns {boolean} */
function xalT21StAllStubsP(xs, want) {
  if ((xs === null)) {
    return true;
  } else if (al_eq(xalXifValidStubP("f", head(xs)), want)) {
    return xalT21StAllStubsP(tail(xs), want);
  } else {
    return null;
  }
}

/** True when an `xa-try` result trapped with an error message containing `needle`. */
/** @param {string} needle @returns {boolean} */
function xalT21StErrHasP(res, needle) {
  return (
    al_bool((!(al_eq(al_at(res, 0n), sym("ok"))))) &&
    (stringp(al_at(res, 1n)) && al_bool((stringFind(al_at(res, 1n), needle, 0n) >= 0n)))
  );
}

/** Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups. */
/** @caps !try @returns {(string | null)} */
function xalT21StProvenance() {
  const stT21 = "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)";
  const stPlain = "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)";
  const mT21 = "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))";
  const mT21Feat = xalT21MarkerStr();
  const xifOk = bytesConcat(["XIF1\nT\nM ", mT21Feat, "\nS grow 1 ", stT21, "\n"]);
  const xifNoS = bytesConcat(["XIF1\nT\nS grow 1 ", stT21, "\n"]);
  const xifNoM = bytesConcat(["XIF1\nT vplus\nM ", mT21, "\n"]);
  const xifBadM = bytesConcat(
    [
      "XIF1\nT vplus\nM ",
      mT21Feat,
      "\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n"
    ]
  );
  const rA = [null, [mT21Feat], [["grow", 1n, stT21]]];
  const rBBad = [null, null, [["grow2", 1n, "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"]]];
  const rBOk = [null, null, [["idv", 1n, stPlain]]];
  const rMOk = [["vplus"], [mT21Feat, mT21], null];
  const rMBad = [["vplus"], [mT21], null];
  const imapAb = mapPut(mapPut(mapPut(new Map(), 0n, rA), 1n, rBOk), 2n, [null, null, null]);
  const imapBa = mapPut(mapPut(mapPut(new Map(), 0n, rBOk), 1n, rA), 2n, [null, null, null]);
  const imapBadAb = mapPut(mapPut(mapPut(new Map(), 0n, rA), 1n, rBBad), 2n, [null, null, null]);
  const imapBadBa = mapPut(mapPut(mapPut(new Map(), 0n, rBBad), 1n, rA), 2n, [null, null, null]);
  const imapMOk = mapPut(mapPut(new Map(), 0n, rMOk), 1n, [null, null, null]);
  const imapMBad = mapPut(mapPut(new Map(), 0n, rMBad), 1n, [null, null, null]);
  const ictxAb = xalXifContext(imapAb, 3n, mapPut(new Map(), "vec-get-or", true));
  const ictxBa = xalXifContext(imapBa, 3n, mapPut(new Map(), "vec-get-or", true));
  const ictxBadAb = xalXifContext(imapBadAb, 3n, new Map());
  const ictxBadBa = xalXifContext(imapBadBa, 3n, new Map());
  const ictxMOk = xalXifContext(imapMOk, 2n, new Map());
  const ictxMBad = xalXifContext(imapMBad, 2n, new Map());
  const cbin = bytesConcat([bytesU32(4n), "grow", bytesU32(3n), "idv", bytesU32(10n), "vec-get-or"]);
  const cbinBad = bytesConcat([bytesU32(4n), "grow", bytesU32(5n), "grow2"]);
  const cbinM = bytesConcat([bytesU32(5n), "vplus"]);
  const txtAb = xalXifTextFor(2n, cbin, "", "", ictxAb);
  const txtBa = xalXifTextFor(2n, cbin, "", "", ictxBa);
  const mtxtOk = xalXifItemsWithPins(
    xalXifMetaTextFor(1n, cbinM, "", "", ictxMOk),
    "(xif-meta (__xa_data_base \"d\" 1000))"
  );
  const want = "uses Wave-T21 records without the t21 marker";
  const errBadAb = xaTry(
    (() => {
      return xalXifTextFor(2n, cbinBad, "", "", ictxBadAb);
    })
  );
  const errBadBa = xaTry(
    (() => {
      return xalXifTextFor(2n, cbinBad, "", "", ictxBadBa);
    })
  );
  const errMBad = xaTry(
    (() => {
      return xalXifMetaTextFor(1n, cbinM, "", "", ictxMBad);
    })
  );
  const errMiBad = xaTry(
    (() => {
      return xalXifMetaItems([0n], imapMBad, null);
    })
  );
  const errSelBad = xaTry(
    (() => {
      return xalXifAddSig("grow2", 2n, ictxBadAb, new Map());
    })
  );
  if (al_truthy(xalErrOf(xalXifParse(xifOk)))) {
    return "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker";
  } else if ((!(al_truthy(xalErrOf(xalXifParse(xifNoS))) &&
    al_truthy(xalErrOf(xalXifParse(xifNoM))) &&
    al_truthy(xalErrOf(xalXifParse(xifBadM)))))) {
    return "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata";
  } else if (((stringFind(txtAb, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", 0n) < 0n) ||
    (stringFind(txtAb, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", 0n) < 0n) ||
    (stringFind(txtAb, "(xif-ustd \"vec-get-or\")", 0n) < 0n) ||
    (stringFind(txtBa, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", 0n) < 0n) ||
    (stringFind(txtBa, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", 0n) < 0n))) {
    return "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order";
  } else if (((stringFind(mtxtOk, "(xif-unit 0 t)\n", 0n) < 0n) ||
    (stringFind(mtxtOk, "(xif-meta (__xa_data_base \"d\" 1000)))", 0n) < 0n))) {
    return "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin";
  } else if ((!(al_truthy(xalT21StErrHasP(errBadAb, want)) &&
    al_truthy(xalT21StErrHasP(errBadBa, want)) &&
    al_truthy(xalT21StErrHasP(errMBad, want)) &&
    al_truthy(xalT21StErrHasP(errMiBad, want)) &&
    al_truthy(xalT21StErrHasP(errSelBad, want))))) {
    return "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening";
  } else {
    return null;
  }
}

/** Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil. */
/** @caps !try @returns {(string | null)} */
function xalRunSelfTestT21() {
  return al_or(
    xalT21StGrammar(),
    () => al_or(
      xalT21StProvenance(),
      () => (() => {
        const r = xaTry(
          (() => {
            return xalT21TypesNeedP([[sym("vec"), sym("i64"), [sym("+"), sym("n"), 1n]]], 100001n);
          })
        );
        if ((al_eq(al_at(r, 0n), sym("err")) &&
          (stringFind(al_str(al_at(r, 1n)), "exceeds the type budget", 0n) >= 0n))) {
          return null;
        } else {
          return "T21 XIF type walk must fail closed on budget exhaustion";
        }
      })()
    )
  );
}

