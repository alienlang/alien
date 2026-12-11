// [Alien pure view (js) | 22 fns, 0 structs | 0 effectful]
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot. */
/** @param {string} s @returns {boolean} */
function xaoT21BorTypedVecCtorP(s) {
  return (
    al_equal(s, "&i64-vec") ||
    (
      al_equal(s, "&f64-vec") ||
      (al_equal(s, "&f32-vec") || (al_equal(s, "&i32-vec") || al_equal(s, "&u8-vec")))
    )
  );
}

/** Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head. */
/** @param {string} s @returns {boolean} */
function xaoT21AnyPackedVecCtorP(s) {
  return al_or(
    xaoTypedVecCtorP(s),
    () => al_or(xaoUniqTypedVecCtorP(s), () => xaoT21BorTypedVecCtorP(s))
  );
}

/** Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30]. */
// local
/** @param {bigint} n @returns {boolean} */
function xaoT21WorkOkP(n) {
  return (al_bool((n >= -1073741824n)) && al_bool((n <= 1073741824n)));
}

/** Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576]. */
// local
/** @param {bigint} n @returns {boolean} */
function xaoT21CanonOkP(n) {
  return (al_bool((n >= -1048576n)) && al_bool((n <= 1048576n)));
}

/** Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576. */
// local
/** @returns {boolean} */
function xaoT21LitOkP(x) {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= 0n)) && al_bool((x <= 1048576n)))));
}

/** Check whether a list head is one of the three linear length operators (+, -, *). */
// local
/** @returns {boolean} */
function xaoT21LenOpSymP(hd) {
  return (
    al_truthy(xaoNonNilSymP(hd))
      ? (() => {
        const s = stringDowncase(al_str(hd));
        return (al_equal(s, "+") || (al_equal(s, "-") || al_equal(s, "*")));
      })()
      : null
  );
}

/**
 * Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
 * coefficient bound and the 16-term work cap; returns `(ok . map)`.
 */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, bigint>} m1 @param {ReadonlyMap<string, bigint>} m2 @param {bigint} sgn @returns {[boolean, unknown]} */
function xaoT21MergeTerms(ks, m1, m2, sgn) {
  if ((ks === null)) {
    return cons(al_bool((al_len(m1) <= 16n)), m1);
  } else {
    const k = head(ks);
    const v2 = (m2.get(k) ?? null);
    const v1 = al_map_get_or(m1, k, 0n);
    const nv = (v1 + (sgn * v2));
    if ((!al_truthy(xaoT21WorkOkP(nv)))) {
      return cons(null, null);
    } else {
      const next = ((nv === 0n) ? mapDel(m1, k) : mapPut(m1, k, nv));
      if ((al_len(next) > 16n)) {
        return cons(null, null);
      } else {
        return xaoT21MergeTerms(tail(ks), next, m2, sgn);
      }
    }
  }
}

/** Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, bigint>} m @param {bigint} k @param {ReadonlyMap<string, bigint>} acc @returns {[boolean, unknown]} */
function xaoT21ScaleTerms(ks, m, k, acc) {
  if ((ks === null)) {
    return cons(true, acc);
  } else {
    const nm = head(ks);
    const nv = ((m.get(nm) ?? null) * k);
    if ((!al_truthy(xaoT21WorkOkP(nv)))) {
      return cons(null, null);
    } else {
      return xaoT21ScaleTerms(tail(ks), m, k, ((nv === 0n) ? acc : mapPut(acc, nm, nv)));
    }
  }
}

/** Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1). */
// local
/** @param {readonly unknown[]} t1 @param {readonly unknown[]} t2 @param {bigint} sgn */
function xaoT21LinCombine(t1, t2, sgn) {
  const nc0 = (al_at(t1, 0n) + (sgn * al_at(t2, 0n)));
  if ((!al_truthy(xaoT21WorkOkP(nc0)))) {
    return null;
  } else {
    const mr = xaoT21MergeTerms(mapKeys(al_at(t2, 1n)), al_at(t1, 1n), al_at(t2, 1n), sgn);
    if ((head(mr) === null)) {
      return null;
    } else {
      return [nc0, tail(mr)];
    }
  }
}

/** Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`. */
// local
/** @param {readonly unknown[]} t0 @param {bigint} k */
function xaoT21LinScale(t0, k) {
  const nc0 = (al_at(t0, 0n) * k);
  if ((!al_truthy(xaoT21WorkOkP(nc0)))) {
    return null;
  } else if ((k === 0n)) {
    return [0n, new Map()];
  } else {
    const sr = xaoT21ScaleTerms(mapKeys(al_at(t0, 1n)), al_at(t0, 1n), k, new Map());
    if ((head(sr) === null)) {
      return null;
    } else {
      return [nc0, tail(sr)];
    }
  }
}

/** Verify every coefficient in the final canonical term lies within [-1048576, 1048576]. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, bigint>} m @returns {boolean} */
function xaoT21TermsCanonOkP(ks, m) {
  if ((ks === null)) {
    return true;
  } else if (al_truthy(xaoT21CanonOkP((m.get(head(ks)) ?? null)))) {
    return xaoT21TermsCanonOkP(tail(ks), m);
  } else {
    return null;
  }
}

/** Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets. */
// local
/** @param {bigint} sdepth @param {bigint} depth @param {bigint} nodes @param {ReadonlyMap<string, boolean>} vars */
function xaoT21ParsePlusLoop(args, acc, tpset, subst, sdepth, depth, nodes, vars) {
  if ((args === null)) {
    return [true, acc, nodes, vars];
  } else {
    const [ok1, t1, n1, v1] = xaoT21ParseLen(head(args), tpset, subst, sdepth, depth, nodes, vars);
    if ((ok1 === null)) {
      return [null, null, n1, v1];
    } else {
      const comb = xaoT21LinCombine(acc, t1, 1n);
      if ((comb === null)) {
        return [null, null, n1, v1];
      } else {
        return xaoT21ParsePlusLoop(tail(args), comb, tpset, subst, sdepth, depth, n1, v1);
      }
    }
  }
}

/** Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules. */
// local
/** @param {bigint} sdepth @param {bigint} depth @param {bigint} nodes @param {ReadonlyMap<string, boolean>} vars */
function xaoT21ParseLenApp(x, tpset, subst, sdepth, depth, nodes, vars) {
  const hd = head(x);
  const args = tail(x);
  const argc = xaoProperListLen(args);
  const op = (al_truthy(xaoNonNilSymP(hd)) ? stringDowncase(al_str(hd)) : "");
  const nd1 = al_wrap((depth + 1n));
  if (al_equal(op, "+")) {
    if (((argc < 2n) || (argc > 8n))) {
      return [null, null, nodes, vars];
    } else {
      const [ok0, t0, n0, v0] = xaoT21ParseLen(head(args), tpset, subst, sdepth, nd1, nodes, vars);
      if ((ok0 === null)) {
        return [null, null, n0, v0];
      } else {
        return xaoT21ParsePlusLoop(tail(args), t0, tpset, subst, sdepth, nd1, n0, v0);
      }
    }
  } else if (al_equal(op, "-")) {
    if ((!(argc === 2n))) {
      return [null, null, nodes, vars];
    } else {
      const [ok1, t1, n1, v1] = xaoT21ParseLen(head(args), tpset, subst, sdepth, nd1, nodes, vars);
      if ((ok1 === null)) {
        return [null, null, n1, v1];
      } else {
        const [ok2, t2, n2, v2] = xaoT21ParseLen(head(tail(args)), tpset, subst, sdepth, nd1, n1, v1);
        if ((ok2 === null)) {
          return [null, null, n2, v2];
        } else {
          const comb = xaoT21LinCombine(t1, t2, -1n);
          return [al_bool((!(comb === null))), comb, n2, v2];
        }
      }
    }
  } else if (al_equal(op, "*")) {
    if ((!(argc === 2n))) {
      return [null, null, nodes, vars];
    } else {
      const a = head(args);
      const b = head(tail(args));
      if (al_truthy(xaoT21LitOkP(a))) {
        if ((al_wrap((nodes + 1n)) > 32n)) {
          return [null, null, al_wrap((nodes + 1n)), vars];
        } else {
          const [okb, tb, nb, vb] = xaoT21ParseLen(b, tpset, subst, sdepth, nd1, al_wrap((nodes + 1n)), vars);
          if ((okb === null)) {
            return [null, null, nb, vb];
          } else {
            const sc = xaoT21LinScale(tb, a);
            return [al_bool((!(sc === null))), sc, nb, vb];
          }
        }
      } else if (al_truthy(xaoT21LitOkP(b))) {
        if ((al_wrap((nodes + 1n)) > 32n)) {
          return [null, null, al_wrap((nodes + 1n)), vars];
        } else {
          const [oka, ta, na, va] = xaoT21ParseLen(a, tpset, subst, sdepth, nd1, al_wrap((nodes + 1n)), vars);
          if ((oka === null)) {
            return [null, null, na, va];
          } else {
            const sc = xaoT21LinScale(ta, b);
            return [al_bool((!(sc === null))), sc, na, va];
          }
        }
      } else {
        return [null, null, nodes, vars];
      }
    }
  } else {
    return [null, null, nodes, vars];
  }
}

/** Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps. */
// local
/** @param {bigint} sdepth @param {bigint} depth @param {bigint} nodes @param {ReadonlyMap<string, boolean>} vars */
function xaoT21ParseLen(x, tpset, subst, sdepth, depth, nodes, vars) {
  const n1 = al_wrap((nodes + 1n));
  if (((depth > 8n) || (n1 > 32n) || al_truthy(xaoFlFormP(x)))) {
    return [null, null, n1, vars];
  } else if (al_truthy(xaoT21LitOkP(x))) {
    return [true, [x, new Map()], n1, vars];
  } else if (al_truthy(xaoNonNilSymP(x))) {
    const s = stringDowncase(al_str(x));
    if (((!(subst === null)) && subst.has(s))) {
      if ((sdepth >= 32n)) {
        return [null, null, n1, vars];
      } else {
        const bnd = (subst.get(s) ?? null);
        return xaoT21ParseLen(al_at(bnd, 0n), tpset, al_at(bnd, 1n), al_wrap((sdepth + 1n)), depth, nodes, vars);
      }
    } else if (((!(tpset === null)) && tpset.has(s))) {
      const v2 = mapPut(vars, s, true);
      if ((al_len(v2) > 8n)) {
        return [null, null, n1, v2];
      } else {
        return [true, [0n, mapPut(new Map(), s, 1n)], n1, v2];
      }
    } else {
      return [null, null, n1, vars];
    }
  } else if ((pairp(x) && al_truthy(xaoProperListP(x)) && al_truthy(xaoNonNilSymP(head(x))))) {
    return xaoT21ParseLenApp(x, tpset, subst, sdepth, depth, n1, vars);
  } else {
    return [null, null, n1, vars];
  }
}

/** Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression). */
/** @param {bigint} depth @returns {boolean} */
function xaoT21VecLenCtxP(x, tpset, subst, depth) {
  if (al_truthy(xaoT21LitOkP(x))) {
    return true;
  } else if ((al_truthy(xaoNonNilSymP(x)) && (depth < 32n))) {
    const s = stringDowncase(al_str(x));
    if (((!(subst === null)) && subst.has(s))) {
      const bnd = (subst.get(s) ?? null);
      return xaoT21VecLenCtxP(al_at(bnd, 0n), tpset, al_at(bnd, 1n), al_wrap((depth + 1n)));
    } else if (((!(tpset === null)) && tpset.has(s))) {
      return true;
    } else {
      return null;
    }
  } else if ((pairp(x) && al_truthy(xaoProperListP(x)) && al_truthy(xaoNonNilSymP(head(x))))) {
    const [ok, term, _nodes, _vars] = xaoT21ParseLen(x, tpset, subst, depth, 0n, 0n, new Map());
    if (((ok === null) || (term === null))) {
      return null;
    } else {
      const c0 = al_at(term, 0n);
      const tm = al_at(term, 1n);
      return (
        al_truthy(xaoT21CanonOkP(c0))
          ? (
            al_truthy(xaoT21TermsCanonOkP(mapKeys(tm), tm))
              ? (al_bool((al_len(tm) > 0n)) || al_bool((c0 >= 0n)))
              : null
          )
          : null
      );
    }
  } else {
    return null;
  }
}

/**
 * Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
 * record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
 */
/** @returns {boolean} */
function xaoT21LenPosOkP(x, intarg) {
  if (((intarg === null) || al_eq(intarg, sym("opt")) || al_eq(intarg, sym("fn")))) {
    return true;
  } else if (al_eq(intarg, sym("field"))) {
    return al_bool((!pairp(x)));
  } else {
    return xaoT21LitOkP(x);
  }
}

/** Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash). */
/** @returns {boolean} */
function xaoT21LenMentionsP(elem, lenx) {
  if ((!al_truthy(xaoNonNilSymP(elem)))) {
    return null;
  } else {
    return xaoT21LenMentionsLoop([lenx], stringDowncase(al_str(elem)), 64n);
  }
}

/** Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression. */
// local
/** @param {string} target @param {bigint} fuel @returns {boolean} */
function xaoT21LenMentionsLoop(stk, target, fuel) {
  if (((stk === null) || (fuel <= 0n))) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaoNonNilSymP(x))) {
      if (al_equal(stringDowncase(al_str(x)), target)) {
        return true;
      } else {
        return xaoT21LenMentionsLoop(rem, target, al_wrap((fuel - 1n)));
      }
    } else if ((pairp(x) && al_truthy(xaoProperListP(x)))) {
      return xaoT21LenMentionsLoop(xaoAppendFast(tail(x), rem), target, al_wrap((fuel - 1n)));
    } else {
      return xaoT21LenMentionsLoop(rem, target, al_wrap((fuel - 1n)));
    }
  }
}

/** Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`. */
function xaoT21TyuseLenNote(x, subst, tpset, lset) {
  return xaoT21TyuseLenLoop([x], subst, tpset, lset, 64n);
}

/** Explicit-stack walk recording all length-variable occurrences inside a linear length expression. */
// local
/** @param {bigint} fuel */
function xaoT21TyuseLenLoop(stk, subst, tpset, lset, fuel) {
  if (((stk === null) || (fuel <= 0n))) {
    return lset;
  } else {
    const cur = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaoNonNilSymP(cur))) {
      const r = xaoTyuseResolve(cur, subst, 0n);
      if (al_truthy(xaoNonNilSymP(r))) {
        return xaoT21TyuseLenLoop(rem, subst, tpset, xaoTyuseNote(stringDowncase(al_str(r)), tpset, lset), al_wrap((fuel - 1n)));
      } else {
        return xaoT21TyuseLenLoop(cons(r, rem), subst, tpset, lset, al_wrap((fuel - 1n)));
      }
    } else if ((pairp(cur) && al_truthy(xaoProperListP(cur)) && al_truthy(xaoT21LenOpSymP(head(cur))))) {
      return xaoT21TyuseLenLoop(xaoAppendFast(tail(cur), rem), subst, tpset, lset, al_wrap((fuel - 1n)));
    } else {
      return xaoT21TyuseLenLoop(rem, subst, tpset, lset, al_wrap((fuel - 1n)));
    }
  }
}

/**
 * True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
 * so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
 */
/** @returns {boolean} */
function xaoT21LenHeadP(p0, tpset, epset) {
  return (
    pairp(p0)
      ? (
        al_truthy(xaoProperListP(p0))
          ? (
            al_truthy(xaoT21LenOpSymP(head(p0)))
              ? al_bool((!(al_truthy(xaoRetMentionsResultWithP(p0, tpset, epset)))))
              : null
          )
          : null
      )
      : null
  );
}

/** Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation. */
/** @returns {boolean} */
function xaoT21LenShapeP(x) {
  return al_or(
    xaoT21LitOkP(x),
    () => al_or(
      xaoNonNilSymP(x),
      () => (pairp(x) ? (al_truthy(xaoProperListP(x)) ? xaoT21LenOpSymP(head(x)) : null) : null)
    )
  );
}

