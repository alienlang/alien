// [Alien pure view (ts) | 46 fns, 0 structs | 1 effectful]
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Lowercased name of a non-nil symbol, or "" for anything else. */
// local
function xalMvNm(x: unknown): string {
  if ((symbolp(x) && (!(x === null)))) {
    return stringDowncase(al_str(x));
  } else {
    return "";
  }
}

/** True when a symbol spells the reserved boxing prefix in any letter case. */
// local
function xalMvReservedP(x: unknown): boolean {
  const s = xalMvNm(x);
  return al_or(xalStrStartsWithP(s, "xal-mv"), () => xalStrStartsWithP(s, "xalmv"));
}

/** Worklist scan of every atom (quoted data included) for a reserved boxing name. */
// local
function xalMvAnyReserved(stk: unknown): boolean {
  if ((stk === null)) {
    return null;
  } else if (pairp(head(stk))) {
    return xalMvAnyReserved(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))));
  } else if (vecp(head(stk))) {
    return xalMvAnyReserved(append(xalVecToList(head(stk)), tail(stk)));
  } else if (al_truthy(xalMvReservedP(head(stk)))) {
    return true;
  } else {
    return xalMvAnyReserved(tail(stk));
  }
}

/** Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program. */
// local
function xalMvCountSyms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if (pairp(head(stk))) {
    return xalMvCountSyms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc);
  } else if (vecp(head(stk))) {
    return xalMvCountSyms(append(xalVecToList(head(stk)), tail(stk)), acc);
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)))) {
    const k = xalMvNm(head(stk));
    return xalMvCountSyms(tail(stk), mapPut(acc, k, al_wrap((1n + al_map_get_or(acc, k, 0n)))));
  } else {
    return xalMvCountSyms(tail(stk), acc);
  }
}

/** Component types of a homogeneous fixnum product with at least two slots, or nil. */
// local
function xalMvRetTypes(ty: unknown): unknown {
  if ((pairp(ty) &&
    al_equal(xalMvNm(head(ty)), "values") &&
    al_truthy(xalProperListP(ty)) &&
    (xalProperListLen(tail(ty)) >= 2n) &&
    (xalProperListLen(tail(ty)) <= 8n) &&
    al_truthy(xalMvAllI64P(tail(ty))))) {
    return tail(ty);
  } else {
    return null;
  }
}

/** Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic. */
// local
function xalMvAllI64P(tys: unknown): boolean {
  return ((tys === null) ? true : (al_eq(head(tys), sym("i64")) ? xalMvAllI64P(tail(tys)) : null));
}

/** Do not box before declarations that can change name resolution or produce more code. */
// local
function xalMvExpandedTopP(forms: unknown): boolean {
  return (
    (forms === null)
      ? true
      : (
        pairp(head(forms))
          ? (
            (al_eq(head(head(forms)), sym("def")) || al_eq(head(head(forms)), sym("def-")))
              ? xalMvExpandedTopP(tail(forms))
              : null
          )
          : null
      )
  );
}

/** Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil. */
// local
function xalMvCandidate(f: unknown): unknown {
  if ((pairp(f) &&
    al_truthy(xalProperListP(f)) &&
    (xalProperListLen(f) === 6n) &&
    (al_eq(head(f), sym("def")) || al_eq(head(f), sym("def-"))) &&
    symbolp(nth(1n, f)) &&
    (!(nth(1n, f) === null)) &&
    al_equal(xalMvNm(nth(3n, f)), "->"))) {
    const tys = xalMvRetTypes(nth(4n, f));
    if ((tys === null)) {
      return null;
    } else {
      return cons(nth(1n, f), tys);
    }
  } else {
    return null;
  }
}

/** Counts the top-level definitions of each lowercased name. */
// local
function xalMvDefCounts(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const nm = xalRootsDefName(head(forms));
    return xalMvDefCounts(tail(forms), ((nm === null) ? acc : xalMvHit(acc, nm)));
  }
}

/** Initial candidate map: lowercased name -> component types, for names defined exactly once. */
// local
function xalMvCandidates(forms: unknown, defs: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const c = xalMvCandidate(head(forms));
    return xalMvCandidates(tail(forms), defs, (
      ((!(c === null)) && (al_map_get_or(defs, xalMvNm(head(c)), 0n) === 1n))
        ? mapPut(acc, xalMvNm(head(c)), tail(c))
        : acc
    ));
  }
}

/** Whether symbol x names a member of the candidate map s. */
// local
function xalMvMem(s: unknown, x: unknown): unknown {
  return (symbolp(x) && (al_bool((!(x === null))) && al_bool(s.has(xalMvNm(x)))));
}

/** Body forms of a let-like form after its header (or nil when malformed). */
// local
function xalMvTailOf(e: unknown, skip: unknown): unknown {
  if ((al_truthy(xalProperListP(e)) && (xalProperListLen(e) > skip))) {
    return xalMvDrop(skip, e);
  } else {
    return null;
  }
}

/** Drops the first n elements of a list. */
// local
function xalMvDrop(n: unknown, xs: unknown): unknown {
  if (((n <= 0n) || (!pairp(xs)))) {
    return xs;
  } else {
    return xalMvDrop(al_wrap((n - 1n)), tail(xs));
  }
}

/** Last element of a non-empty list. */
// local
function xalMvLast(xs: unknown): unknown {
  if (pairp(tail(xs))) {
    return xalMvLast(tail(xs));
  } else {
    return head(xs);
  }
}

/** True when e, in tail position of a boxed definition with types tys, always yields the n boxed values. */
// local
function xalMvTailOk(e: unknown, s: unknown, tys: unknown): unknown {
  if ((!(pairp(e) && al_truthy(xalProperListP(e))))) {
    return null;
  } else {
    const h = xalMvNm(head(e));
    if (al_equal(h, "values")) {
      return al_bool((xalProperListLen(tail(e)) === xalProperListLen(tys)));
    } else if (al_truthy(xalMvMem(s, head(e)))) {
      return al_equal((s.get(xalMvNm(head(e))) ?? null), tys);
    } else if (al_equal(h, "if")) {
      return (
        (xalProperListLen(e) === 4n)
          ? (al_truthy(xalMvTailOk(nth(2n, e), s, tys)) ? xalMvTailOk(nth(3n, e), s, tys) : null)
          : null
      );
    } else if (al_equal(h, "cond")) {
      return xalMvCondOk(tail(e), s, tys);
    } else if ((al_equal(h, "let") || al_equal(h, "let*"))) {
      return xalMvLastOk(xalMvTailOf(e, 2n), s, tys);
    } else if ((al_equal(h, "bind") || al_equal(h, "mv-let"))) {
      return xalMvLastOk(xalMvTailOf(e, 3n), s, tys);
    } else if (al_equal(h, "progn")) {
      return xalMvLastOk(tail(e), s, tys);
    } else {
      return null;
    }
  }
}

/** The last form of a non-empty body is tail-ok. */
// local
function xalMvLastOk(body: unknown, s: unknown, tys: unknown): unknown {
  return (pairp(body) ? xalMvTailOk(xalMvLast(body), s, tys) : null);
}

/** Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default. */
// local
function xalMvCondOk(cls: unknown, s: unknown, tys: unknown): unknown {
  if ((!pairp(cls))) {
    return null;
  } else if ((!(pairp(head(cls)) && al_truthy(xalProperListP(head(cls))) && pairp(tail(head(cls)))))) {
    return null;
  } else if ((!(al_truthy(xalMvLastOk(tail(head(cls)), s, tys))))) {
    return null;
  } else if ((tail(cls) === null)) {
    return (al_eq(head(head(cls)), true) || al_equal(xalMvNm(head(head(cls))), "else"));
  } else {
    return xalMvCondOk(tail(cls), s, tys);
  }
}

/** Adds one recognized use of name x to the counter map. */
// local
function xalMvHit(acc: unknown, x: unknown): unknown {
  const k = xalMvNm(x);
  return mapPut(acc, k, al_wrap((1n + al_map_get_or(acc, k, 0n))));
}

/** Walks a list of forms in non-tail position. */
// local
function xalMvWalkAll(es: unknown, s: unknown, own: unknown, acc: unknown): unknown {
  if ((!pairp(es))) {
    return acc;
  } else {
    return xalMvWalkAll(tail(es), s, own, xalMvWalk(head(es), s, own, null, acc));
  }
}

/** Walks a body: every form but the last in non-tail position, the last with the given tail flag. */
// local
function xalMvWalkBody(es: unknown, s: unknown, own: unknown, tail_2: unknown, acc: unknown): unknown {
  if ((!pairp(es))) {
    return acc;
  } else if ((tail(es) === null)) {
    return xalMvWalk(head(es), s, own, tail_2, acc);
  } else {
    return xalMvWalkBody(tail(es), s, own, tail_2, xalMvWalk(head(es), s, own, null, acc));
  }
}

/** Walks the values of a let header in non-tail position. */
// local
function xalMvWalkBinds(bs: unknown, s: unknown, own: unknown, acc: unknown): unknown {
  if ((!pairp(bs))) {
    return acc;
  } else {
    return xalMvWalkBinds(tail(bs), s, own, (
      (pairp(head(bs)) && pairp(tail(head(bs))))
        ? xalMvWalk(head(tail(head(bs))), s, own, null, acc)
        : acc
    ));
  }
}

/** Walks cond clauses: tests in non-tail position, clause bodies with the tail flag. */
// local
function xalMvWalkCond(cls: unknown, s: unknown, own: unknown, tail_2: unknown, acc: unknown): unknown {
  if ((!pairp(cls))) {
    return acc;
  } else {
    return xalMvWalkCond(tail(cls), s, own, tail_2, (
      pairp(head(cls))
        ? xalMvWalkBody(tail(head(cls)), s, own, tail_2, xalMvWalk(head(head(cls)), s, own, null, acc))
        : acc
    ));
  }
}

/** Only typed scalar binders are within the fixnum boxing bridge. */
// local
function xalMvI64BindersP(bs: unknown): boolean {
  return (
    (bs === null)
      ? true
      : (() => {
        const b = head(bs);
        return (
          pairp(b)
            ? (
              symbolp(head(b))
                ? (
                  (!(head(b) === null))
                    ? (al_equal(tail(b), [sym("i64")]) ? xalMvI64BindersP(tail(bs)) : null)
                    : null
                )
                : null
            )
            : null
        );
      })()
  );
}

/** A direct bind with an i64 binder for each boxed result, preserving its original annotation. */
// local
function xalMvBoxedBindP(e: unknown, s: unknown): unknown {
  return (
    al_truthy(xalProperListP(e))
      ? (
        (xalProperListLen(e) >= 4n)
          ? (
            (al_eq(head(e), sym("bind")) || al_eq(head(e), sym("mv-let")))
              ? (
                al_truthy(xalProperListP(nth(1n, e)))
                  ? (
                    al_truthy(xalMvI64BindersP(nth(1n, e)))
                      ? (
                        pairp(nth(2n, e))
                          ? (
                            al_truthy(xalProperListP(nth(2n, e)))
                              ? (
                                al_truthy(xalMvMem(s, head(nth(2n, e))))
                                  ? al_bool((xalProperListLen(nth(1n, e)) === xalProperListLen((s.get(xalMvNm(head(nth(2n, e)))) ?? null))))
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

/** Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil). */
// local
function xalMvWalk(e: unknown, s: unknown, own: unknown, tail_2: unknown, acc: unknown): unknown {
  if ((!pairp(e))) {
    return acc;
  } else {
    const h = head(e);
    if (al_eq(h, sym("quote"))) {
      return acc;
    } else if ((!al_truthy(xalProperListP(e)))) {
      return xalMvWalkAll([head(e), tail(e)], s, own, acc);
    } else if (al_truthy(xalMvBoxedBindP(e, s))) {
      return xalMvWalkBody(xalMvDrop(3n, e), s, own, tail_2, xalMvWalkAll(tail(nth(2n, e)), s, own, xalMvHit(acc, head(nth(2n, e)))));
    } else if (((al_eq(h, sym("bind")) || al_eq(h, sym("mv-let"))) && (xalProperListLen(e) >= 4n))) {
      return xalMvWalkBody(xalMvDrop(3n, e), s, own, tail_2, xalMvWalk(nth(2n, e), s, own, null, acc));
    } else if (((al_eq(h, sym("let")) || al_eq(h, sym("let*"))) && (xalProperListLen(e) >= 3n))) {
      return xalMvWalkBody(xalMvDrop(2n, e), s, own, tail_2, xalMvWalkBinds(nth(1n, e), s, own, acc));
    } else if ((al_eq(h, sym("if")) && (xalProperListLen(e) === 4n))) {
      return xalMvWalk(nth(3n, e), s, own, tail_2, xalMvWalk(nth(2n, e), s, own, tail_2, xalMvWalk(nth(1n, e), s, own, null, acc)));
    } else if (al_eq(h, sym("cond"))) {
      return xalMvWalkCond(tail(e), s, own, tail_2, acc);
    } else if (al_eq(h, sym("progn"))) {
      return xalMvWalkBody(tail(e), s, own, tail_2, acc);
    } else if ((al_truthy(tail_2) &&
      (!(own === null)) &&
      al_truthy(xalMvMem(s, h)) &&
      al_equal((s.get(xalMvNm(h)) ?? null), own))) {
      return xalMvWalkAll(tail(e), s, own, xalMvHit(acc, h));
    } else if (symbolp(h)) {
      return xalMvWalkAll(tail(e), s, own, acc);
    } else {
      return xalMvWalkAll(e, s, own, acc);
    }
  }
}

/** Counts recognized uses across all top-level definitions; the walk only enters the body of a definition. */
// local
function xalMvWalkForms(forms: unknown, s: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const c = xalMvCandidate(f);
    const own = (((!(c === null)) && al_truthy(xalMvMem(s, head(c)))) ? tail(c) : null);
    const acc2 = (
      (pairp(f) && al_truthy(xalProperListP(f)) && (!(xalRootsDefName(f) === null)))
        ? (
          (own === null)
            ? xalMvWalkAll(tail(tail(f)), s, null, acc)
            : xalMvWalk(nth(5n, f), s, own, true, acc)
        )
        : xalMvWalkAll([f], s, null, acc)
    );
    return xalMvWalkForms(tail(forms), s, acc2);
  }
}

/** Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use. */
// local
function xalMvKeep(forms: unknown, s: unknown, counts: unknown, hits: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const c = xalMvCandidate(head(forms));
    const k = ((c === null) ? "" : xalMvNm(head(c)));
    const ok = (
      (!(c === null))
        ? (
          s.has(k)
            ? (
              al_truthy(xalMvTailOk(nth(5n, head(forms)), s, tail(c)))
                ? al_bool((al_map_get_or(counts, k, 0n) === al_wrap((1n + al_map_get_or(hits, k, 0n)))))
                : null
            )
            : null
        )
        : null
    );
    return xalMvKeep(tail(forms), s, counts, hits, (al_truthy(ok) ? mapPut(acc, k, tail(c)) : acc));
  }
}

/** Shrinks the candidate set to its greatest fixed point. */
// local
function xalMvFix(forms: unknown, s: unknown, counts: unknown): unknown {
  const s2 = xalMvKeep(forms, s, counts, xalMvWalkForms(forms, s, new Map()), new Map());
  if ((al_len(mapKeys(s2)) === al_len(mapKeys(s)))) {
    return s;
  } else {
    return xalMvFix(forms, s2, counts);
  }
}

/** Assigns one struct index per distinct component type list in source order: list of (types . index). */
// local
function xalMvStructs(forms: unknown, s: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const c = xalMvCandidate(head(forms));
    const tys = (((!(c === null)) && al_truthy(xalMvMem(s, head(c)))) ? tail(c) : null);
    return xalMvStructs(tail(forms), s, (
      ((tys === null) || (!(xalMvAssoc(tys, acc) === null)))
        ? acc
        : cons(cons(tys, al_wrap((1n + al_len(acc)))), acc)
    ));
  }
}

/** Struct index of a component type list. */
// local
function xalMvAssoc(tys: unknown, tab: unknown): unknown {
  if ((tab === null)) {
    return null;
  } else if (al_equal(head(head(tab)), tys)) {
    return tail(head(tab));
  } else {
    return xalMvAssoc(tys, tail(tab));
  }
}

/** Generated symbols: struct name, constructor, accessor and the depth-indexed temporary. */
// local
function xalMvSname(k: unknown): unknown {
  return stringToSymbol(("XalMv" + al_str(k)));
}

// local
function xalMvMake(k: unknown): unknown {
  return stringToSymbol(("make-xalmv" + al_str(k)));
}

// local
function xalMvAcc(k: unknown, i: unknown): unknown {
  return stringToSymbol(("xalmv" + al_str(k) + "-v" + al_str(i)));
}

// local
function xalMvTmp(d: unknown): unknown {
  return stringToSymbol(("xal-mv-t" + al_str(d)));
}

/** `(struct XalMvK (v0 T1) ...)` declarations for the struct table. */
// local
function xalMvStructForms(tab: unknown, acc: unknown): unknown {
  if ((tab === null)) {
    return reverse(acc);
  } else {
    return xalMvStructForms(tail(tab), cons(
      cons(sym("struct"), cons(xalMvSname(tail(head(tab))), xalMvFields(head(head(tab)), 0n, null))),
      acc
    ));
  }
}

/** Field list `(v0 T1) (v1 T2) ...`. */
// local
function xalMvFields(tys: unknown, i: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xalMvFields(tail(tys), al_wrap((i + 1n)), cons([stringToSymbol(("v" + al_str(i))), head(tys)], acc));
  }
}

/** Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation. */
// local
function xalMvAccBinds(bs: unknown, k: unknown, i: unknown, tmp: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    return xalMvAccBinds(tail(bs), k, al_wrap((i + 1n)), tmp, cons([head(bs), [xalMvAcc(k, i), tmp]], acc));
  }
}

/** Rewrites a list of forms in non-tail position. */
// local
function xalMvRwAll(es: unknown, ctx: unknown, d: unknown): unknown {
  if ((!pairp(es))) {
    return es;
  } else {
    return cons(xalMvRw(head(es), ctx, null, d), xalMvRwAll(tail(es), ctx, d));
  }
}

/** Rewrites a body: the last form keeps the tail flag. */
// local
function xalMvRwBody(es: unknown, ctx: unknown, tail_2: unknown, d: unknown): unknown {
  if ((!pairp(es))) {
    return es;
  } else if ((tail(es) === null)) {
    return [xalMvRw(head(es), ctx, tail_2, d)];
  } else {
    return cons(xalMvRw(head(es), ctx, null, d), xalMvRwBody(tail(es), ctx, tail_2, d));
  }
}

/** Rewrites the values of a let header. */
// local
function xalMvRwBinds(bs: unknown, ctx: unknown, d: unknown): unknown {
  if ((!pairp(bs))) {
    return bs;
  } else {
    return cons(
      (
        (pairp(head(bs)) && pairp(tail(head(bs))))
          ? [head(head(bs)), xalMvRw(head(tail(head(bs))), ctx, null, d)]
          : head(bs)
      ),
      xalMvRwBinds(tail(bs), ctx, d)
    );
  }
}

/** Rewrites cond clauses. */
// local
function xalMvRwCond(cls: unknown, ctx: unknown, tail_2: unknown, d: unknown): unknown {
  if ((!pairp(cls))) {
    return cls;
  } else {
    return cons(
      (
        pairp(head(cls))
          ? cons(xalMvRw(head(head(cls)), ctx, null, d), xalMvRwBody(tail(head(cls)), ctx, tail_2, d))
          : head(cls)
      ),
      xalMvRwCond(tail(cls), ctx, tail_2, d)
    );
  }
}

/** Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`. */
// local
function xalMvRwBind(e: unknown, ctx: unknown, tail_2: unknown, d: unknown): unknown {
  const s = al_at(ctx, 0n);
  const k = xalMvAssoc((s.get(xalMvNm(head(nth(2n, e)))) ?? null), al_at(ctx, 1n));
  const tmp = xalMvTmp(d);
  const call = cons(head(nth(2n, e)), xalMvRwAll(tail(nth(2n, e)), ctx, d));
  return [
    sym("let"),
    [[[tmp, xalMvSname(k)], call]],
    cons(
      sym("let*"),
      cons(
        xalMvAccBinds(nth(1n, e), k, 0n, tmp, null),
        xalMvRwBody(xalMvDrop(3n, e), ctx, tail_2, al_wrap((d + 1n)))
      )
    )
  ];
}

/** Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position. */
// local
function xalMvRw(e: unknown, ctx: unknown, tail_2: unknown, d: unknown): unknown {
  if ((!(pairp(e) && al_truthy(xalProperListP(e))))) {
    return e;
  } else {
    const h = head(e);
    if (al_eq(h, sym("quote"))) {
      return e;
    } else if (al_truthy(xalMvBoxedBindP(e, al_at(ctx, 0n)))) {
      return xalMvRwBind(e, ctx, tail_2, d);
    } else if (((al_eq(h, sym("bind")) || al_eq(h, sym("mv-let"))) && (xalProperListLen(e) >= 4n))) {
      return cons(
        h,
        cons(
          nth(1n, e),
          cons(xalMvRw(nth(2n, e), ctx, null, d), xalMvRwBody(xalMvDrop(3n, e), ctx, tail_2, d))
        )
      );
    } else if (((al_eq(h, sym("let")) || al_eq(h, sym("let*"))) && (xalProperListLen(e) >= 3n))) {
      return cons(h, cons(xalMvRwBinds(nth(1n, e), ctx, d), xalMvRwBody(xalMvDrop(2n, e), ctx, tail_2, d)));
    } else if ((al_eq(h, sym("if")) && (xalProperListLen(e) === 4n))) {
      return [
        sym("if"),
        xalMvRw(nth(1n, e), ctx, null, d),
        xalMvRw(nth(2n, e), ctx, tail_2, d),
        xalMvRw(nth(3n, e), ctx, tail_2, d)
      ];
    } else if (al_eq(h, sym("cond"))) {
      return cons(sym("cond"), xalMvRwCond(tail(e), ctx, tail_2, d));
    } else if (al_eq(h, sym("progn"))) {
      return cons(sym("progn"), xalMvRwBody(tail(e), ctx, tail_2, d));
    } else if ((al_truthy(tail_2) && (!(al_at(ctx, 2n) === null)) && al_equal(xalMvNm(h), "values"))) {
      return cons(xalMvMake(al_at(ctx, 2n)), xalMvRwAll(tail(e), ctx, d));
    } else if (symbolp(h)) {
      return cons(h, xalMvRwAll(tail(e), ctx, d));
    } else {
      return xalMvRwAll(e, ctx, d);
    }
  }
}

/** Rewrites one top-level form: boxed definitions get the struct return type and boxed tails. */
// local
function xalMvRwForm(f: unknown, s: unknown, tab: unknown): unknown {
  const c = xalMvCandidate(f);
  const k = (((!(c === null)) && al_truthy(xalMvMem(s, head(c)))) ? xalMvAssoc(tail(c), tab) : null);
  if ((!(k === null))) {
    return [
      nth(0n, f),
      nth(1n, f),
      nth(2n, f),
      nth(3n, f),
      xalMvSname(k),
      xalMvRw(nth(5n, f), [s, tab, k], true, 0n)
    ];
  } else if ((pairp(f) && al_truthy(xalProperListP(f)) && (!(xalRootsDefName(f) === null)))) {
    return cons(head(f), cons(head(tail(f)), xalMvRwAll(tail(tail(f)), [s, tab, null], 0n)));
  } else {
    return f;
  }
}

/** Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled. */
export function xalMvBoxForms(forms: unknown): unknown {
  if (((!al_truthy(xalProperListP(forms))) ||
    (!al_truthy(xalMvExpandedTopP(forms))) ||
    al_truthy(xalMvAnyReserved([forms])))) {
    return forms;
  } else {
    const s0 = xalMvCandidates(forms, xalMvDefCounts(forms, new Map()), new Map());
    const s = ((mapKeys(s0) === null) ? s0 : xalMvFix(forms, s0, xalMvCountSyms([forms], new Map())));
    if ((mapKeys(s) === null)) {
      return forms;
    } else {
      const tab = xalMvStructs(forms, s, null);
      return append(
        xalMvStructForms(tab, null),
        xalListMap(
          ((f) => {
            return xalMvRwForm(f, s, tab);
          }),
          forms
        )
      );
    }
  }
}

/** Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer. */
/** @caps !io */
export function xalStMvBoxing(): boolean {
  const producer = [
    sym("def-"),
    sym("limb-pair"),
    [[sym("x"), sym("i64")]],
    sym("->"),
    [sym("values"), sym("i64"), sym("i64")],
    [sym("values"), sym("x"), [sym("fx+"), sym("x"), 1n]]
  ];
  const tailer = [
    sym("def-"),
    sym("limb-copy"),
    [[sym("x"), sym("i64")]],
    sym("->"),
    [sym("values"), sym("i64"), sym("i64")],
    [sym("limb-pair"), sym("x")]
  ];
  const consumer = [
    sym("def"),
    sym("limb-sum"),
    [[sym("x"), sym("i64")]],
    sym("->"),
    sym("i64"),
    [
      sym("bind"),
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      [sym("limb-copy"), sym("x")],
      [sym("fx+"), sym("a"), sym("b")]
    ]
  ];
  const ok = [producer, tailer, consumer];
  const scalar = [
    producer,
    [
      sym("def"),
      sym("limb-first"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("limb-pair"), sym("x")]
    ]
  ];
  const shadow = [
    producer,
    [
      sym("def"),
      sym("limb-shadow"),
      [[sym("limb-pair"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("limb-pair")
    ]
  ];
  const [yes, code, _n, _lines] = xalTranslateProgramRoots(ok, "BoxedLimbPair", null, null);
  const [bad, _msg, _n2, _lines2] = xalTranslateProgramRoots(scalar, "UnboxedLimbPair", null, null);
  const pass = (
    al_truthy(yes)
      ? (
        al_truthy(xalStrContainsP(code, "structure Xalmv1 where"))
          ? (al_bool((!al_truthy(bad))) && al_equal(xalMvBoxForms(shadow), shadow))
          : null
      )
      : null
  );
  print(((al_truthy(pass) ? "[PASS]" : "[FAIL]") + " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing"));
  return pass;
}

