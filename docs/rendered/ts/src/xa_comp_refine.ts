// [Alien pure view (ts) | 104 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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

/** Lowercased print name of a symbol, the spelling every declaration table in the compiler is keyed by. */
export function xaRefLow(x: unknown): unknown {
  return stringDowncase(al_str(x));
}

/** `xa-ref-low` for a candidate binder of any shape: a non-symbol can never match a declaration name. */
export function xaRefLow2(x: unknown): unknown {
  if (symbolp(x)) {
    return xaRefLow(x);
  } else {
    return "";
  }
}

/** True when `s` starts with `pfx`, used for the generated `<struct>-with-<field>` updater exemption. */
export function xaRefPrefixP(s: unknown, pfx: unknown): unknown {
  return ((al_len(s) >= al_len(pfx)) ? stringEqAt(s, 0n, pfx) : null);
}

/**
 * True when `x` can bind a refinement predicate: a plain non-reserved symbol, never a keyword, number,
 * effect token, qualified name or list.
 */
export function xaRefBinderSymP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (
            (!(al_eq(x, true)))
              ? (() => {
                const s = xaRefLow(x);
                return (
                  al_bool((al_len(s) > 0n)) &&
                  (
                    al_bool((!(al_equal(al_at(s, 0n), 33n)))) &&
                    (
                      al_bool((!(al_equal(s, "_")))) &&
                      (al_bool((!(al_equal(s, "nil")))) && al_bool((stringFind(s, "/", 0n) < 0n)))
                    )
                  )
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Binds a refinement predicate's binder to the value it constrains with a `let` instead of renaming the binder
 * inside the predicate. That is capture-avoiding in both directions: a binding inside the predicate that
 * shadows the binder keeps its own meaning, and a predicate that mentions the target name reads the target it
 * always meant, so no rename can turn a predicate into a tautology.
 */
export function xaRefBindPred(pred: unknown, bsym: unknown, to: unknown): unknown {
  if ((pred === null)) {
    return null;
  } else {
    return [sym("let"), [[bsym, to]], pred];
  }
}

/**
 * Folds a predicate list into one expression: `nil` for none, the predicate itself for one, an `and` chain
 * otherwise, so a single-predicate alias keeps the exact shape the user wrote.
 */
export function xaRefConjList(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((tail(ps) === null)) {
    return head(ps);
  } else {
    return cons(sym("and"), ps);
  }
}

/** Conjoins an alias predicate with an inline one, dropping either side when it is absent. */
export function xaRefConj(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else {
    return [sym("and"), a, b];
  }
}

/**
 * True when `hd` heads a type expression rather than a predicate call, so `(map k (vec k))` is never read as a
 * refinement of `map` and `(> p 0)` always is.
 */
export function xaRefTypeHeadP(hd: unknown, tnames: unknown): unknown {
  return (
    symbolp(hd)
      ? (() => {
        const s = xaRefLow(hd);
        return al_or(
          xaBuiltinTypeNameP(s),
          () => al_or(xaNumericTypeNameP(s), () => al_bool((!(xaSbHasP(s, tnames) === null))))
        );
      })()
      : null
  );
}

/**
 * True when every element of `ps` is a call-shaped predicate form, the locked refinement grammar for the
 * predicates of a refinement spec (several predicates mean their conjunction).
 */
export function xaRefPredsShapeP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) && al_truthy(xaProperListP(head(ps))) && symbolp(head(head(ps))))) {
    return xaRefPredsShapeP(tail(ps));
  } else {
    return null;
  }
}

/**
 * Names a type head that takes type arguments or structure, so it can never be the base of a refinement spec;
 * `(map k (vec k))` and `(fn (a) bool)` stay type applications.
 */
export function xaRefParamHeadP(s: unknown): unknown {
  return xaStrIn(
    s,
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
    "or",
    "opt",
    "map",
    "vec",
    "vector",
    "pvec",
    "list",
    "pair",
    "future",
    "pid",
    "t",
    "nil",
    "_",
    "any",
    "record",
    "!record"
  );
}

/**
 * True when `hd` can be the base of a refinement spec: a symbol naming an atomic type, a 0-arity declared type
 * or another refinement alias, per the locked Wave-T12 refinement grammar (never a compound type expression).
 */
export function xaRefBaseOkP(hd: unknown, tnames: unknown): unknown {
  return (
    symbolp(hd)
      ? (
        (!(hd === null))
          ? (() => {
            const s = xaRefLow(hd);
            return (
              (al_len(s) > 0n)
                ? (
                  (!(al_equal(al_at(s, 0n), 33n)))
                    ? (
                      (xaRefParamHeadP(s) === null)
                        ? (() => {
                          const ar = xaSbGetVal(s, tnames);
                          return (al_bool((ar === null)) || al_equal(ar, 0n));
                        })()
                        : null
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

/**
 * True when the base of a refinement spec provably takes no type arguments: an atomic builtin or numeric
 * type, or a type this unit declares with arity 0. Such a base can never head a type application, so a
 * binder that merely shares a declared type's name (`(type Port (i64 p ...))`, whose own folded name is the
 * binder, or a binder named after a sibling struct) is still a binder, not a type argument.
 */
export function xaRefBaseAtomicP(hd: unknown, tnames: unknown): unknown {
  return (
    symbolp(hd)
      ? (() => {
        const s = xaRefLow(hd);
        return al_or(
          xaBuiltinTypeNameP(s),
          () => al_or(xaNumericTypeNameP(s), () => al_equal(xaSbGetVal(s, tnames), 0n))
        );
      })()
      : null
  );
}

/**
 * Classifies a type expression: 2 for a well-formed refinement spec `(Base binder pred ...)`, 1 for an attempt
 * whose binder is unusable (rejected by the caller), 0 for a plain or parameterized type.
 */
export function xaRefSpecKind(texpr: unknown, tnames: unknown, tpset: unknown): unknown {
  if (((pairp(texpr) === null) || (xaProperListP(texpr) === null) || (xaListLen(texpr) < 3n))) {
    return 0n;
  } else {
    const b = nth(1n, texpr);
    const ps = tail(tail(texpr));
    const atomic = xaRefBaseAtomicP(head(texpr), tnames);
    if ((xaRefBaseOkP(head(texpr), tnames) === null)) {
      return 0n;
    } else if ((xaRefPredsShapeP(ps) === null)) {
      return 0n;
    } else if ((!(xaSbHasP(xaRefLow2(b), tpset) === null))) {
      return 0n;
    } else if (((atomic === null) && (!(xaSbHasP(xaRefLow2(b), tnames) === null)))) {
      return 0n;
    } else if (((atomic === null) && symbolp(b) && al_truthy(xaRefTypeHeadP(b, tnames)))) {
      return 0n;
    } else if ((xaRefBinderSymP(b) === null)) {
      return 1n;
    } else {
      return 2n;
    }
  }
}

/**
 * Rejects a refinement spec whose binder is not a plain variable symbol, keeping a malformed alias or field
 * from silently compiling as an unconstrained type.
 */
export function xaRefChkSpec(kind: unknown, texpr: unknown, ctx: unknown): unknown {
  if (al_equal(kind, 1n)) {
    throw new Error(("Type error: refinement binder must be a variable symbol in " + (ctx + (": " + formatSexp(texpr)))));
  } else {
    return true;
  }
}

/**
 * Collects every declared struct, ADT and type-alias name of the unit with its arity, the vocabulary that keeps
 * a refinement spec apart from a parameterized type application.
 */
export function xaRefCollectTnames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      pairp(tail(f)) &&
      al_truthy(xaStrIn(xaRefLow(head(f)), "type", "struct", "defstruct", "data")))) {
      const h = xaParseTypeHdr(nth(1n, f), "Type error");
      return xaRefCollectTnames(tail(forms), xaAvlPut(nth(0n, h), nth(1n, h), acc));
    } else {
      return xaRefCollectTnames(tail(forms), acc);
    }
  }
}

/**
 * Type parameters of a `(type (Name a) ...)` header as a lookup set, so a generic alias body never reads its own
 * parameter as a refinement binder.
 */
export function xaRefHdrTpset(hdr: unknown): unknown {
  return xaStrListToAvl(nth(2n, xaParseTypeHdr(hdr, "Type error")), null);
}

/**
 * Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
 * the check never turns a pathological but legal predicate into a compile error.
 */
export function xaRefFvLim(): unknown {
  return 2048n;
}

/** Binding special forms the free-variable scan models exactly. */
export function xaRefFvBinderHeadP(s: unknown): unknown {
  return xaStrIn(s, "let", "let*", "lambda");
}

/**
 * Heads the free-variable scan does not model: binding forms whose binders it cannot read, and `quote`,
 * whose datum is not an expression at all. Only that sub-expression is skipped. Every sibling expression
 * still has to pass, so meeting one of these can no longer wave a free variable through the rest of the
 * predicate.
 */
export function xaRefFvOpaqueHeadP(s: unknown): unknown {
  return xaStrIn(s, "bind", "mv-let", "match", "recv-match", "par-let", "with-arena", "case", "quote", "for");
}

/** Names that are values in their own right rather than references: `t`, `nil`, a keyword, an effect token. */
export function xaRefFvLiteralSymP(x: unknown): unknown {
  return (
    (x === null)
      ? true
      : (
        al_eq(x, true)
          ? true
          : (() => {
            const s = xaRefLow(x);
            return (
              al_equal(s, "t") ||
              (
                al_equal(s, "nil") ||
                (
                  al_equal(s, "_") ||
                  (al_bool((al_len(s) > 0n)) && (al_equal(al_at(s, 0n), 58n) || al_equal(al_at(s, 0n), 33n)))
                )
              )
            );
          })()
      )
  );
}

/** Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`). */
export function xaRefFvBndName(b: unknown): unknown {
  if (symbolp(b)) {
    return b;
  } else if ((pairp(b) === null)) {
    return null;
  } else if (symbolp(head(b))) {
    return head(b);
  } else if ((pairp(head(b)) && symbolp(head(head(b))))) {
    return head(head(b));
  } else {
    return null;
  }
}

/** Adds every name a binding or parameter list introduces to the scope set. */
export function xaRefFvAddNames(bs: unknown, sc: unknown): unknown {
  if ((pairp(bs) === null)) {
    return sc;
  } else {
    const nm = xaRefFvBndName(head(bs));
    return xaRefFvAddNames(tail(bs), (symbolp(nm) ? xaAvlPut(xaRefLow(nm), true, sc) : sc));
  }
}

/** Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`. */
export function xaRefFvPushInits(bs: unknown, sc: unknown, stk: unknown): unknown {
  if ((pairp(bs) === null)) {
    return stk;
  } else {
    const b = head(bs);
    return xaRefFvPushInits(tail(bs), sc, ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), sc), stk) : stk));
  }
}

/**
 * Pushes every initializer of a `let*` binding list under the scope in effect AT that binding: the names
 * earlier bindings introduce and no later one. Extending the scope with all of them upfront would let a
 * later binding back-shadow a free name in an earlier initializer, so `(let* ((a y) (y 1)) (= p a))` read
 * the use site's `y` while the scan called it bound.
 */
export function xaRefFvPushInitsSeq(bs: unknown, sc: unknown, stk: unknown): unknown {
  if ((pairp(bs) === null)) {
    return stk;
  } else {
    const b = head(bs);
    const nm = xaRefFvBndName(b);
    const nstk = ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), sc), stk) : stk);
    return xaRefFvPushInitsSeq(tail(bs), (symbolp(nm) ? xaAvlPut(xaRefLow(nm), true, sc) : sc), nstk);
  }
}

/** Pushes every form of a body list onto the scan worklist under scope `sc`. */
export function xaRefFvPushBody(es: unknown, sc: unknown, stk: unknown): unknown {
  if ((pairp(es) === null)) {
    return stk;
  } else {
    return xaRefFvPushBody(tail(es), sc, cons(cons(head(es), sc), stk));
  }
}

/**
 * Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
 * tokens are types rather than expressions.
 */
export function xaRefFvLamBody(e: unknown): unknown {
  const rest = tail(tail(e));
  if ((pairp(rest) && symbolp(head(rest)) && al_equal(xaRefLow(head(rest)), "->"))) {
    return tail(tail(rest));
  } else {
    return rest;
  }
}

/**
 * Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
 * inside the predicate and a call head (a function name) may appear. A refined alias is expanded at every
 * use site, so a free name would silently capture whatever the use site happens to bind under that name
 * (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
 */
export function xaRefFvScan(stk: unknown, bsym: unknown, ctx: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else if ((n > xaRefFvLim())) {
    return true;
  } else {
    const it = head(stk);
    const e = head(it);
    const sc = tail(it);
    const rem = tail(stk);
    if (al_truthy(xaRefFvLiteralSymP(e))) {
      return xaRefFvScan(rem, bsym, ctx, (n + 1n));
    } else if (symbolp(e)) {
      if ((al_equal(xaRefLow(e), xaRefLow(bsym)) || (!(xaSbHasP(xaRefLow(e), sc) === null)))) {
        return xaRefFvScan(rem, bsym, ctx, (n + 1n));
      } else {
        throw new Error(("Type error: refinement predicate in " + (ctx + (" references free variable " + (al_str(e) + ("; only the binder " + (al_str(bsym) + " and function names may appear")))))));
      }
    } else if ((pairp(e) === null)) {
      return xaRefFvScan(rem, bsym, ctx, (n + 1n));
    } else if ((xaProperListP(e) === null)) {
      return xaRefFvScan(rem, bsym, ctx, (n + 1n));
    } else if ((symbolp(head(e)) === null)) {
      return xaRefFvScan(xaRefFvPushBody(e, sc, rem), bsym, ctx, (n + 1n));
    } else if (al_truthy(xaRefFvOpaqueHeadP(xaRefLow(head(e))))) {
      return xaRefFvScan(rem, bsym, ctx, (n + 1n));
    } else if (al_truthy(xaRefFvBinderHeadP(xaRefLow(head(e))))) {
      const hs = xaRefLow(head(e));
      const bs = nth(1n, e);
      const nsc = xaRefFvAddNames(bs, sc);
      if (al_equal(hs, "lambda")) {
        return xaRefFvScan(xaRefFvPushBody(xaRefFvLamBody(e), nsc, rem), bsym, ctx, (n + 1n));
      } else if (al_equal(hs, "let")) {
        return xaRefFvScan(xaRefFvPushInits(bs, sc, xaRefFvPushBody(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1n));
      } else {
        return xaRefFvScan(xaRefFvPushInitsSeq(bs, sc, xaRefFvPushBody(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1n));
      }
    } else {
      return xaRefFvScan(xaRefFvPushBody(tail(e), sc, rem), bsym, ctx, (n + 1n));
    }
  }
}

/** Runs the free-variable check over every predicate of one refined alias. */
export function xaRefFvChkPreds(ps: unknown, bsym: unknown, ctx: unknown): unknown {
  if ((pairp(ps) === null)) {
    return true;
  } else {
    const _r = xaRefFvScan([cons(head(ps), null)], bsym, ctx, 0n);
    return xaRefFvChkPreds(tail(ps), bsym, ctx);
  }
}

/**
 * Collects the unit's refined `(type Name (Base b pred ...))` aliases into `(table plain-table order)`:
 * each refined alias records `(binder preds base)` and each plain `(type A B)` records its target, so a plain
 * alias of a refined one inherits the refinement.
 */
export function xaRefCollectRefs(forms: unknown, tnames: unknown, tab: unknown, plains: unknown, order: unknown): unknown {
  if ((forms === null)) {
    return [tab, plains, reverse(order)];
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(xaRefLow(head(f)), "type") &&
      al_truthy(xaProperListP(f)) &&
      al_equal(xaListLen(f), 3n))) {
      const hdr = nth(1n, f);
      const nm = nth(0n, xaParseTypeHdr(hdr, "Type error"));
      const tgt = nth(2n, f);
      const kind = xaRefSpecKind(tgt, tnames, xaRefHdrTpset(hdr));
      const _chk = xaRefChkSpec(kind, tgt, ("type " + nm));
      if (al_equal(kind, 2n)) {
        if ((!(xaSbHasP(nm, tab) === null))) {
          throw new Error(("Type error: duplicate type alias " + nm));
        } else {
          const _fv = xaRefFvChkPreds(tail(tail(tgt)), nth(1n, tgt), ("type " + nm));
          return xaRefCollectRefs(tail(forms), tnames, xaAvlPut(nm, [nth(1n, tgt), tail(tail(tgt)), head(tgt)], tab), plains, cons(nm, order));
        }
      } else if ((symbolp(tgt) && (!(tgt === null)))) {
        return xaRefCollectRefs(tail(forms), tnames, tab, xaAvlPut(nm, tgt, plains), cons(nm, order));
      } else {
        return xaRefCollectRefs(tail(forms), tnames, tab, plains, order);
      }
    } else {
      return xaRefCollectRefs(tail(forms), tnames, tab, plains, order);
    }
  }
}

/**
 * Walks an alias chain from `nm`, collecting each level as `(binder . predicates)` from the innermost base
 * outward; a plain alias is followed through, and a repeated name is a cycle and fails closed.
 */
export function xaRefChainLoop(nm: unknown, tab: unknown, plains: unknown, seen: unknown, acc: unknown): unknown {
  if ((!(xaSbHasP(nm, seen) === null))) {
    throw new Error(("Type error: cyclic refined type alias " + nm));
  } else {
    const ent = xaSbGetVal(nm, tab);
    const pl = xaSbGetVal(nm, plains);
    if ((!(ent === null))) {
      return xaRefChainLoop(xaRefLow(nth(2n, ent)), tab, plains, xaAvlPut(nm, true, seen), cons(cons(nth(0n, ent), nth(1n, ent)), acc));
    } else if ((!(pl === null))) {
      return xaRefChainLoop(xaRefLow(pl), tab, plains, xaAvlPut(nm, true, seen), acc);
    } else {
      return acc;
    }
  }
}

/**
 * Resolves one alias to its base-first list of `(binder . predicates)` levels, so a chained alias such as
 * `(type PrivPort (Port p (<= p 1023)))` carries `Port`'s range ahead of its own bound.
 */
export function xaRefResolveOne(nm: unknown, tab: unknown, plains: unknown): unknown {
  return xaRefChainLoop(nm, tab, plains, null, null);
}

/**
 * Builds the resolved refinement table keyed by alias name; a plain alias of a refined one resolves to the
 * same levels, so `(type MyPort Port)` keeps `Port`'s predicate.
 */
export function xaRefResolveAll(names: unknown, tab: unknown, plains: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaRefResolveAll(tail(names), tab, plains, xaAvlPut(head(names), xaRefResolveOne(head(names), tab, plains), acc));
  }
}

/** Conjoins the predicates of one chain level under a `let` binding its own binder to `to`. */
export function xaRefLevelPred(lv: unknown, to: unknown): unknown {
  return xaRefBindPred(xaRefConjList(tail(lv)), head(lv), to);
}

/** Folds every chain level of a resolved alias into one predicate over `to`. */
export function xaRefLevelsPred(lvs: unknown, to: unknown, acc: unknown): unknown {
  if ((lvs === null)) {
    return acc;
  } else {
    return xaRefLevelsPred(tail(lvs), to, xaRefConj(acc, xaRefLevelPred(head(lvs), to)));
  }
}

/** Predicate of refined alias `nm` over the value `to`, or nil when `nm` carries no refinement. */
export function xaRefAliasPred(nm: unknown, to: unknown, rtab: unknown): unknown {
  const lvs = xaSbGetVal(nm, rtab);
  if ((lvs === null)) {
    return null;
  } else {
    return xaRefLevelsPred(lvs, to, null);
  }
}

/** Peels outer nullable `(? ...)` wrappers off `rawt`, returning `(inner . depth)` tail-recursively. */
export function xaRefUnwrapOpt(rawt: unknown, depth: unknown): unknown {
  if ((pairp(rawt) &&
    al_truthy(xaProperListP(rawt)) &&
    al_equal(xaListLen(rawt), 2n) &&
    symbolp(head(rawt)) &&
    al_equal(xaRefLow(head(rawt)), "?"))) {
    return xaRefUnwrapOpt(nth(1n, rawt), (depth + 1n));
  } else {
    return cons(rawt, depth);
  }
}

/** Re-applies `depth` nullable `(? ...)` type wrappers around `base` tail-recursively. */
export function xaRefRewrapOpt(base: unknown, depth: unknown): unknown {
  if ((depth <= 0n)) {
    return base;
  } else {
    return xaRefRewrapOpt([sym("?"), base], (depth - 1n));
  }
}

/**
 * Splits a non-nullable type annotation into `(base-type . predicate-for-target)`, handling a refined alias
 * name, an inline refinement spec, and an inline spec stacked on a refined alias; nil when unrefined.
 */
export function xaRefTypePredBase(rawt: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if ((!(xaRecRefineTarget(rawt, xaSbGetVal(" ?recalias", rtab)) === null))) {
    return xaRecRefinePred(rawt, to, rtab, tnames, tpset, ctx, xaSbGetVal(" ?recalias", rtab));
  } else if ((symbolp(rawt) && (!(rawt === null)))) {
    const p = xaRefAliasPred(xaRefLow(rawt), to, rtab);
    if ((p === null)) {
      return null;
    } else {
      return cons(rawt, p);
    }
  } else {
    const kind = xaRefSpecKind(rawt, tnames, tpset);
    const _chk = xaRefChkSpec(kind, rawt, ctx);
    if ((!(al_equal(kind, 2n)))) {
      return null;
    } else {
      const base = head(rawt);
      const inner = xaRefBindPred(xaRefConjList(tail(tail(rawt))), nth(1n, rawt), to);
      const outer = (symbolp(base) ? xaRefAliasPred(xaRefLow(base), to, rtab) : null);
      return cons(base, xaRefConj(outer, inner));
    }
  }
}

/**
 * Splits a type annotation into `(base-type . predicate-for-target)`, including nullable `(? T)` wrappers
 * whose predicate is guarded by `(if (null to) t <pred>)`; nil when unrefined.
 */
export function xaRefTypePred(rawt: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  const uw = xaRefUnwrapOpt(rawt, 0n);
  const r = xaRefTypePredBase(head(uw), to, rtab, tnames, tpset, ctx);
  if ((r === null)) {
    return null;
  } else if ((tail(uw) > 0n)) {
    return cons(xaRefRewrapOpt(head(r), tail(uw)), [sym("if"), [sym("null"), to], true, tail(r)]);
  } else {
    return r;
  }
}

/**
 * Rewrites one `(x T)` / `(x T pred)` binder spec so a refined type contributes its predicate to the inline
 * refinement slot; every other shape is kept verbatim for the existing parameter validation.
 */
export function xaRefRwBinder(p: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if (((pairp(p) === null) ||
    (xaProperListP(p) === null) ||
    (symbolp(head(p)) === null) ||
    (pairp(tail(p)) === null) ||
    (xaListLen(p) > 3n))) {
    return p;
  } else {
    const nm = head(p);
    const old = (pairp(tail(tail(p))) ? nth(2n, p) : null);
    const r = xaRefTypePred(nth(1n, p), nm, rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return p;
    } else {
      return [nm, head(r), xaRefConj(tail(r), old)];
    }
  }
}

/** Rewrites every parameter or field spec of a list, keeping an improper tail or `&rest` marker verbatim. */
export function xaRefRwBinders(ps: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaRevPrepend(acc, ps);
  } else {
    return xaRefRwBinders(tail(ps), rtab, tnames, tpset, ctx, cons(xaRefRwBinder(head(ps), rtab, tnames, tpset, ctx), acc));
  }
}

/**
 * Rewrites a `->` return annotation so a refined return type (including nullable `(? Port)`) becomes the
 * `(T pred)` refinement the contract lowering already turns into an `ensures` over `result`.
 */
export function xaRefRwRet(rawret: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if ((symbolp(rawret) && (!(rawret === null)))) {
    const p = al_or(
      xaRefAliasPred(xaRefLow(rawret), sym("result"), rtab),
      () => tail(xaRecRefinePred(rawret, sym("result"), rtab, tnames, tpset, ctx, xaSbGetVal(" ?recalias", rtab)))
    );
    if ((p === null)) {
      return rawret;
    } else {
      return [rawret, p];
    }
  } else if ((pairp(rawret) && al_truthy(xaProperListP(rawret)) && al_equal(xaListLen(rawret), 2n))) {
    const r = xaRefTypePred(head(rawret), sym("result"), rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return xaRefRwRetSpec(rawret, rtab, tnames, tpset, ctx);
    } else {
      return [head(r), xaRefConj(tail(r), nth(1n, rawret))];
    }
  } else {
    return xaRefRwRetSpec(rawret, rtab, tnames, tpset, ctx);
  }
}

/** Return-position half of `xa-ref-type-pred`: rewrites an inline refinement spec in a `->` annotation. */
export function xaRefRwRetSpec(rawret: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  const r = xaRefTypePred(rawret, sym("result"), rtab, tnames, tpset, ctx);
  if ((r === null)) {
    return rawret;
  } else {
    return [head(r), tail(r)];
  }
}

/**
 * Rewrites each slot of a `-> (values T0 T1 ...)` return type into `(base-values . ensures-forms)`, binding
 * slot `idx` to `result` / `__xa_cr<idx>` to match `xa-contract-result-names`.
 */
export function xaRefRwValuesSlots(slots: unknown, idx: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, bacc: unknown, eacc: unknown): unknown {
  if ((pairp(slots) === null)) {
    return cons(cons(sym("values"), reverse(bacc)), reverse(eacc));
  } else {
    const rsym = (al_equal(idx, 0n) ? sym("result") : stringToSymbol(("__xa_cr" + al_str(idx))));
    const r = xaRefTypePred(head(slots), rsym, rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return xaRefRwValuesSlots(tail(slots), (idx + 1n), rtab, tnames, tpset, ctx, cons(head(slots), bacc), eacc);
    } else {
      return xaRefRwValuesSlots(tail(slots), (idx + 1n), rtab, tnames, tpset, ctx, cons(head(r), bacc), cons([sym("ensures"), tail(r)], eacc));
    }
  }
}

/** True when `rawret` is a multi-value `(values T0 ...)` return annotation. */
export function xaRefValuesRetP(rawret: unknown): unknown {
  return (
    pairp(rawret)
      ? (
        al_truthy(xaProperListP(rawret))
          ? (
            al_bool((xaListLen(rawret) >= 2n)) &&
            (symbolp(head(rawret)) && al_equal(xaRefLow(head(rawret)), "values"))
          )
          : null
      )
      : null
  );
}

/**
 * Rewrites one `def` / `def-` / `defun` / `defun-local`: parameter refinements and the return refinement
 * (including `(? Port)` and multi-value `(values Port ...)` slots), leaving capabilities and body intact.
 */
export function xaRefRwDef(f: unknown, rtab: unknown, tnames: unknown): unknown {
  const hdr = nth(1n, f);
  const tps = (pairp(hdr) ? nth(2n, xaParseFnHdr(hdr, "Function error")) : null);
  const tpset = xaStrListToAvl(tps, null);
  const ctx = (xaRefLow(head(f)) + (" " + al_str(xaDefHdrName(hdr))));
  const nps = xaRefRwBinders(nth(2n, f), rtab, tnames, tpset, ctx, null);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const hasret = nth(0n, sig);
  const rawret = (al_truthy(hasret) ? nth(1n, sig) : null);
  const isvals = (al_truthy(hasret) ? xaRefValuesRetP(rawret) : null);
  const vr = (
    al_truthy(isvals)
      ? xaRefRwValuesSlots(tail(rawret), 0n, rtab, tnames, tpset, ctx, null, null)
      : null
  );
  const nret = (al_truthy(isvals) ? head(vr) : (al_truthy(hasret) ? xaRefRwRet(rawret, rtab, tnames, tpset, ctx) : null));
  const body = (
    (al_truthy(isvals) && (!(tail(vr) === null)))
      ? xaAppendFast(tail(vr), nth(4n, sig))
      : nth(4n, sig)
  );
  const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), body) : body);
  const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
  return cons(head(f), cons(hdr, cons(nps, nrest)));
}

/**
 * Rewrites a `struct` / `defstruct` declaration's field specs, giving every refined field the third-element
 * predicate the generated constructor, updater and accessor read.
 */
export function xaRefRwStruct(f: unknown, rtab: unknown, tnames: unknown): unknown {
  const hdr = nth(1n, f);
  const tpset = xaRefHdrTpset(hdr);
  const ctx = ("struct " + nth(0n, xaParseTypeHdr(hdr, "Struct error")));
  return cons(head(f), cons(hdr, xaRefRwBinders(tail(tail(f)), rtab, tnames, tpset, ctx, null)));
}

/** Rewrites one ADT variant's field specs; a bare variant symbol and an improper variant tail pass through. */
export function xaRefRwVariant(v: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if ((pairp(v) === null)) {
    return v;
  } else {
    return cons(head(v), xaRefRwBinders(tail(v), rtab, tnames, tpset, ctx, null));
  }
}

/** Rewrites every variant of a `data` declaration. */
export function xaRefRwVars(vs: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return reverse(acc);
  } else if ((pairp(vs) === null)) {
    return xaRevPrepend(acc, vs);
  } else {
    return xaRefRwVars(tail(vs), rtab, tnames, tpset, ctx, cons(xaRefRwVariant(head(vs), rtab, tnames, tpset, ctx), acc));
  }
}

/** Rewrites a `data` declaration's variant field specs so ADT constructors inherit their field invariants. */
export function xaRefRwData(f: unknown, rtab: unknown, tnames: unknown): unknown {
  const hdr = nth(1n, f);
  const tpset = xaRefHdrTpset(hdr);
  const ctx = ("data " + nth(0n, xaParseTypeHdr(hdr, "Data error")));
  return cons(head(f), cons(hdr, xaRefRwVars(tail(tail(f)), rtab, tnames, tpset, ctx, null)));
}

/**
 * Replaces a refined `(type Name (Base b pred ...))` declaration with the plain `(type Name Base)` alias the
 * existing expander validates and expands; the predicate lives on in the refinement table. A record-valued alias
 * keeps its record with inline field refinements stripped (`xa-rec-strip-ref`); the record alias table holds them.
 */
export function xaRefRwTypeForm(f: unknown, tnames: unknown): unknown {
  if (((xaProperListP(f) === null) || (!(al_equal(xaListLen(f), 3n))))) {
    return f;
  } else {
    const hdr = nth(1n, f);
    const tgt = nth(2n, f);
    const tpset = xaRefHdrTpset(hdr);
    const kind = xaRefSpecKind(tgt, tnames, tpset);
    if (al_equal(kind, 2n)) {
      return [head(f), hdr, head(tgt)];
    } else if (al_truthy(xaRecTypeP(tgt))) {
      return [head(f), hdr, xaRecStripRef(tgt, tnames, tpset)];
    } else {
      return f;
    }
  }
}

/**
 * Builds the always-on parameter check a refined `lambda` binder lowers to. A lambda already validates its
 * declared parameter types at run time, so its refinement is checked the same way rather than being skipped.
 */
export function xaRefLamGuard(nm: unknown, pred: unknown): unknown {
  return [
    sym("if"),
    pred,
    null,
    [sym("__xa_b_error"), ("Type error: lambda parameter " + (al_str(nm) + " failed refinement check"))]
  ];
}

/**
 * Collects the guard statements of a refined lambda parameter list and the de-refined parameter list itself,
 * returning `(params . guards)`.
 */
export function xaRefLamParams(ps: unknown, rtab: unknown, tnames: unknown, pacc: unknown, gacc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(pacc), reverse(gacc));
  } else if ((pairp(ps) === null)) {
    return cons(xaRevPrepend(pacc, ps), reverse(gacc));
  } else {
    const p = head(ps);
    const np = xaRefRwBinder(p, rtab, tnames, null, "lambda");
    if (((pairp(np) === null) || (pairp(tail(np)) === null) || (pairp(tail(tail(np))) === null))) {
      return xaRefLamParams(tail(ps), rtab, tnames, cons(p, pacc), gacc);
    } else {
      return xaRefLamParams(tail(ps), rtab, tnames, cons([head(np), nth(1n, np)], pacc), cons(xaRefLamGuard(head(np), nth(2n, np)), gacc));
    }
  }
}

/**
 * True for a plausible `lambda` parameter list: every entry is a bare symbol or a `(name T [pred])` spec. It
 * keeps a `case` clause keyed on the bare symbol `lambda` from being rewritten as a lambda form.
 */
export function xaRefLamPlistP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if ((symbolp(head(ps)) && (!(head(ps) === null)))) {
    return xaRefLamPlistP(tail(ps));
  } else if ((pairp(head(ps)) &&
    al_truthy(xaProperListP(head(ps))) &&
    symbolp(head(head(ps))) &&
    (!(head(head(ps)) === null)) &&
    pairp(tail(head(ps))) &&
    (xaListLen(head(ps)) <= 3n))) {
    return xaRefLamPlistP(tail(ps));
  } else {
    return null;
  }
}

/**
 * True when `x` is a `lambda` form whose parameter list may carry a refined binder. A null parameter list
 * counts: `(lambda () -> Port 0)` carries no refined binder but still declares a refined RETURN, and
 * rejecting the form here left that return unenforced.
 */
export function xaRefLamFormP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        symbolp(head(x))
          ? (
            al_equal(xaRefLow(head(x)), "lambda")
              ? (
                pairp(tail(x))
                  ? ((nth(1n, x) === null) ? true : (pairp(nth(1n, x)) ? xaRefLamPlistP(nth(1n, x)) : null))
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
 * Wraps a refined `lambda` return in its always-on check, mirroring how a lambda already validates its
 * declared return type at run time.
 */
export function xaRefLamRetGuard(body: unknown, pred: unknown): unknown {
  return [
    sym("let"),
    [[sym("__xa_lrr"), xaMacMkProgn(body)]],
    [
      sym("if"),
      pred,
      sym("__xa_lrr"),
      [sym("__xa_b_error"), "Type error: lambda return failed refinement check"]
    ]
  ];
}

/**
 * Base type and predicate of a `lambda` return annotation. Besides the inline spec `xa-ref-type-pred`
 * reads, it accepts the two-element `(Alias pred)` form a `def` return already accepts, so
 * `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
 * both. The inline predicate names its value `result`, exactly as on a `def`.
 */
export function xaRefLamRetPred(rawret: unknown, rtab: unknown, tnames: unknown): unknown {
  const r = xaRefTypePred(rawret, sym("__xa_lrr"), rtab, tnames, null, "lambda");
  if ((!(r === null))) {
    return r;
  } else if (((
    pairp(rawret)
      ? (
        al_truthy(xaProperListP(rawret))
          ? (
            al_equal(xaListLen(rawret), 2n) &&
            (symbolp(head(rawret)) && al_bool((!(head(rawret) === null))))
          )
          : null
      )
      : null
  ) === null)) {
    return null;
  } else {
    const p = xaRefAliasPred(xaRefLow(head(rawret)), sym("__xa_lrr"), rtab);
    if ((p === null)) {
      return null;
    } else {
      return cons(head(rawret), xaRefConj(p, xaRefBindPred(nth(1n, rawret), sym("result"), sym("__xa_lrr"))));
    }
  }
}

/**
 * Rewrites one `lambda`: strips refinements off its parameters and its return type and attaches their run-time
 * checks, leaving the capability annotation in place.
 */
export function xaRefRwLam(x: unknown, rtab: unknown, tnames: unknown): unknown {
  const r = xaRefLamParams(nth(1n, x), rtab, tnames, null, null);
  const gs = tail(r);
  const sig = xaSplitDefunSig(tail(tail(x)));
  const rr = (al_truthy(nth(0n, sig)) ? xaRefLamRetPred(nth(1n, sig), rtab, tnames) : null);
  if (((gs === null) && (rr === null))) {
    return x;
  } else {
    const body0 = ((rr === null) ? nth(4n, sig) : [xaRefLamRetGuard(nth(4n, sig), tail(rr))]);
    const body = xaAppendFast(gs, body0);
    const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), body) : body);
    const rett = ((rr === null) ? nth(1n, sig) : head(rr));
    const tail_2 = (al_truthy(nth(0n, sig)) ? cons(sym("->"), cons(rett, withcap)) : withcap);
    return cons(head(x), cons(head(r), tail_2));
  }
}

/**
 * Builds one contract-assertion marker for a refined `let`/`let*`/`bind` binder, lowered to an `if`/`__xa_contract_fail`
 * check under `--check-contracts` and erased to `nil` otherwise.
 */
export function xaRefMkAssert(pred: unknown, who: unknown, nm: unknown): unknown {
  return [
    sym("__xa_contract_assert"),
    pred,
    ("Contract violation: " + (who + (" binder " + (al_str(nm) + " failed refinement check"))))
  ];
}

/**
 * Rewrites one parallel `let`/`par-let` binding list, checking each refined binding inside its own initializer
 * expression `(let (((nm Base) init)) (__xa_contract_assert ...) nm)` so parallel sibling bindings cannot
 * capture top-level function calls in the refinement predicate. Returns `(rewritten-bnds . changed-p)`.
 */
export function xaRefRwLetBnds(bnds: unknown, who: unknown, rtab: unknown, tnames: unknown, bacc: unknown, chg: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(reverse(bacc), chg);
  } else {
    const b = head(bnds);
    if ((pairp(b) &&
      al_truthy(xaProperListP(b)) &&
      al_equal(xaListLen(b), 2n) &&
      pairp(head(b)) &&
      al_truthy(xaProperListP(head(b))) &&
      al_equal(xaListLen(head(b)), 2n) &&
      symbolp(head(head(b))) &&
      (!(head(head(b)) === null)))) {
      const nm = head(head(b));
      const r = xaRefTypePred(nth(1n, head(b)), nm, rtab, tnames, null, who);
      if ((r === null)) {
        return xaRefRwLetBnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg);
      } else {
        const wrapped = [sym("let"), [[[nm, head(r)], nth(1n, b)]], xaRefMkAssert(tail(r), who, nm), nm];
        return xaRefRwLetBnds(tail(bnds), who, rtab, tnames, cons([[nm, head(r)], wrapped], bacc), true);
      }
    } else {
      return xaRefRwLetBnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg);
    }
  }
}

/**
 * Wraps sequential `let*` bindings from right to left so each refined binder's assertion runs immediately after
 * its own binding, before any subsequent initializer can read it.
 */
export function xaRefFoldLetstar(rbnds: unknown, body: unknown, rtab: unknown, tnames: unknown): unknown {
  if ((rbnds === null)) {
    return body;
  } else {
    const b = head(rbnds);
    const g = (
      (pairp(b) &&
        al_truthy(xaProperListP(b)) &&
        al_equal(xaListLen(b), 2n) &&
        pairp(head(b)) &&
        al_truthy(xaProperListP(head(b))) &&
        al_equal(xaListLen(head(b)), 2n) &&
        symbolp(head(head(b))) &&
        (!(head(head(b)) === null)))
        ? (() => {
          const nm = head(head(b));
          const r = xaRefTypePred(nth(1n, head(b)), nm, rtab, tnames, null, "let*");
          if ((r === null)) {
            return null;
          } else {
            return cons([[nm, head(r)], nth(1n, b)], xaRefMkAssert(tail(r), "let*", nm));
          }
        })()
        : null
    );
    const nb = ((g === null) ? b : head(g));
    const nbody = (
      (g === null)
        ? [cons(sym("let"), cons([nb], body))]
        : [cons(sym("let"), cons([nb], cons(tail(g), body)))]
    );
    return xaRefFoldLetstar(tail(rbnds), nbody, rtab, tnames);
  }
}

/** Rewrites a `let`, `let*`, or `par-let` form whose typed binders carry refinements, leaving unrefined forms verbatim. */
export function xaRefRwLetForm(node: unknown, hn: unknown, rtab: unknown, tnames: unknown): unknown {
  if (((xaProperListP(node) === null) ||
    (xaListLen(node) < 3n) ||
    (pairp(nth(1n, node)) === null) ||
    (xaProperListP(nth(1n, node)) === null))) {
    return node;
  } else {
    const r = xaRefRwLetBnds(nth(1n, node), hn, rtab, tnames, null, null);
    if ((tail(r) === null)) {
      return node;
    } else if (al_equal(hn, "let*")) {
      return head(xaRefFoldLetstar(reverse(nth(1n, node)), tail(tail(node)), rtab, tnames));
    } else {
      return cons(head(node), cons(head(r), tail(tail(node))));
    }
  }
}

/** Rewrites a `bind`/`mv-let` binder list, returning `(rewritten-vars . guards)`. */
export function xaRefRwBindVars(vars: unknown, who: unknown, rtab: unknown, tnames: unknown, vacc: unknown, gacc: unknown): unknown {
  if ((pairp(vars) === null)) {
    return cons(reverse(vacc), reverse(gacc));
  } else {
    const v = head(vars);
    if ((pairp(v) &&
      al_truthy(xaProperListP(v)) &&
      al_equal(xaListLen(v), 2n) &&
      symbolp(head(v)) &&
      (!(head(v) === null)))) {
      const nm = head(v);
      const r = xaRefTypePred(nth(1n, v), nm, rtab, tnames, null, who);
      if ((r === null)) {
        return xaRefRwBindVars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc);
      } else {
        return xaRefRwBindVars(tail(vars), who, rtab, tnames, cons([nm, head(r)], vacc), cons(xaRefMkAssert(tail(r), who, nm), gacc));
      }
    } else {
      return xaRefRwBindVars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc);
    }
  }
}

/** Rewrites a `bind` or `mv-let` form whose typed binders carry refinements, leaving unrefined forms verbatim. */
export function xaRefRwBindForm(node: unknown, hn: unknown, rtab: unknown, tnames: unknown): unknown {
  if (((xaProperListP(node) === null) ||
    (xaListLen(node) < 4n) ||
    (pairp(nth(1n, node)) === null) ||
    (xaProperListP(nth(1n, node)) === null))) {
    return node;
  } else {
    const r = xaRefRwBindVars(nth(1n, node), hn, rtab, tnames, null, null);
    if ((tail(r) === null)) {
      return node;
    } else {
      return cons(head(node), cons(head(r), cons(nth(2n, node), xaAppendFast(tail(r), tail(tail(tail(node)))))));
    }
  }
}

/**
 * Rewrites a rebuilt node when it is a `lambda` or a refined `let`/`let*`/`par-let`/`bind`/`mv-let`, after its
 * own children are done, so guards this pass synthesizes are never walked again.
 */
export function xaRefLamFix(node: unknown, rtab: unknown, tnames: unknown): unknown {
  if (al_truthy(xaRefLamFormP(node))) {
    return xaRefRwLam(node, rtab, tnames);
  } else if ((pairp(node) && symbolp(head(node)))) {
    const hn = xaRefLow(head(node));
    if (al_truthy(xaStrIn(hn, "let", "let*", "par-let"))) {
      return xaRefRwLetForm(node, hn, rtab, tnames);
    } else if (al_truthy(xaStrIn(hn, "bind", "mv-let"))) {
      return xaRefRwBindForm(node, hn, rtab, tnames);
    } else {
      return node;
    }
  } else {
    return node;
  }
}

/**
 * Explicit-stack post-order walk rewriting every `lambda` and refined `let`/`bind` reachable in an expression
 * tree, skipping quoted and quasiquoted data/templates.
 */
export function xaRefLamEval(x: unknown, rtab: unknown, tnames: unknown, kstk: unknown): unknown {
  if ((pairp(x) === null)) {
    return xaRefLamCont(x, rtab, tnames, kstk);
  } else if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
    return xaRefLamCont(x, rtab, tnames, kstk);
  } else {
    return xaRefLamEval(head(x), rtab, tnames, cons([0n, tail(x)], kstk));
  }
}

/** Continuation machine of `xa-ref-lam-eval` rebuilding each visited cons cell and rewriting completed lambdas. */
export function xaRefLamCont(val: unknown, rtab: unknown, tnames: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    if (al_equal(head(fr), 0n)) {
      return xaRefLamEval(nth(1n, fr), rtab, tnames, cons([1n, val], rem));
    } else {
      return xaRefLamCont(xaRefLamFix(cons(nth(1n, fr), val), rtab, tnames), rtab, tnames, rem);
    }
  }
}

/** Rewrites refined `lambda` binders across every top-level form of the unit. */
export function xaRefRwLams(forms: unknown, rtab: unknown, tnames: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaRefRwLams(tail(forms), rtab, tnames, cons(xaRefLamEval(head(forms), rtab, tnames, null), acc));
  }
}

/** True for the definition heads whose signature carries refinable parameters and return types. */
export function xaRefDefHeadP(hn: unknown): unknown {
  return xaStrIn(hn, "def", "def-", "defun", "defun-local");
}

/**
 * True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
 * without refined aliases still need the pass.
 */
export function xaRefBindersRefinedP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) &&
    pairp(tail(head(ps))) &&
    pairp(nth(1n, head(ps))) &&
    al_truthy(xaProperListP(nth(1n, head(ps)))) &&
    ((xaListLen(nth(1n, head(ps))) >= 3n) || al_truthy(xaRecRefScanP(nth(1n, head(ps))))))) {
    return true;
  } else {
    return xaRefBindersRefinedP(tail(ps));
  }
}

/** True when any variant of a `data` form nests an inline refined field spec. */
export function xaRefVarsRefinedP(vs: unknown): unknown {
  if ((pairp(vs) === null)) {
    return null;
  } else if ((pairp(head(vs)) && al_truthy(xaRefBindersRefinedP(tail(head(vs)))))) {
    return true;
  } else {
    return xaRefVarsRefinedP(tail(vs));
  }
}

/** True when a definition's `->` return annotation nests an inline refinement spec (also on a record field). */
export function xaRefRetRefinedP(rest: unknown): unknown {
  const sig = xaSplitDefunSig(rest);
  return (
    al_truthy(nth(0n, sig))
      ? (
        pairp(nth(1n, sig))
          ? (
            al_truthy(xaProperListP(nth(1n, sig)))
              ? ((xaListLen(nth(1n, sig)) >= 3n) ? true : xaRecRefScanP(nth(1n, sig)))
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Shallow scan of the unit's top-level declarations for refinement syntax: a refined alias, struct, ADT, or
 * a refined parameter or return on a definition.
 */
export function xaRefNeedsTopP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if (((pairp(f) === null) || (symbolp(head(f)) === null) || (pairp(tail(f)) === null))) {
      return xaRefNeedsTopP(tail(forms));
    } else {
      const hn = xaRefLow(head(f));
      if ((al_equal(hn, "type") &&
        al_truthy(xaProperListP(f)) &&
        al_equal(xaListLen(f), 3n) &&
        pairp(nth(2n, f)) &&
        al_truthy(xaProperListP(nth(2n, f))) &&
        ((xaListLen(nth(2n, f)) >= 3n) || al_truthy(xaRecRefScanP(nth(2n, f)))))) {
        return true;
      } else if ((al_truthy(xaStrIn(hn, "struct", "defstruct")) &&
        al_truthy(xaRefBindersRefinedP(tail(tail(f)))))) {
        return true;
      } else if ((al_equal(hn, "data") && al_truthy(xaRefVarsRefinedP(tail(tail(f)))))) {
        return true;
      } else if ((al_truthy(xaRefDefHeadP(hn)) &&
        pairp(tail(tail(f))) &&
        (al_truthy(xaRefBindersRefinedP(nth(2n, f))) ||
          al_truthy(xaRefRetRefinedP(tail(tail(tail(f)))))))) {
        return true;
      } else {
        return xaRefNeedsTopP(tail(forms));
      }
    }
  }
}

/**
 * True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
 * return. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
 * inside a `lambda`, and only this deeper worklist scan sees it; without it the lambda pass never ran and
 * the refinement was silently dropped. Quoted data is skipped: it is not code.
 */
export function xaRefLamRefinedP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((pairp(head(stk)) === null)) {
    return xaRefLamRefinedP(tail(stk));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    const hs = xaRefLow2(head(x));
    if (al_truthy(xaStrIn(hs, "quote", "quasiquote"))) {
      return xaRefLamRefinedP(rem);
    } else if ((al_equal(hs, "lambda") &&
      pairp(tail(x)) &&
      (al_truthy(xaRefBindersRefinedP(nth(1n, x))) ||
        (pairp(tail(tail(x))) && al_truthy(xaRefRetRefinedP(tail(tail(x)))))))) {
      return true;
    } else {
      return xaRefLamRefinedP(cons(head(x), cons(tail(x), rem)));
    }
  }
}

/**
 * Decides whether a unit uses any refinement syntax at all, so an ordinary program pays one top-level pass
 * and, only when that finds nothing, one read-only tree scan for inline `lambda` refinements.
 */
export function xaRefNeedsP(forms: unknown): unknown {
  if ((xaRefNeedsTopP(forms) === null)) {
    return xaRefLamRefinedP(forms);
  } else {
    return true;
  }
}

/** Rewrites all top-level declarations of the unit under the resolved refinement table. */
export function xaRefRwTop(forms: unknown, rtab: unknown, tnames: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if (((pairp(f) === null) || (symbolp(head(f)) === null) || (pairp(tail(f)) === null))) {
      return xaRefRwTop(tail(forms), rtab, tnames, cons(f, acc));
    } else {
      const hn = xaRefLow(head(f));
      if (al_equal(hn, "type")) {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(xaRefRwTypeForm(f, tnames), acc));
      } else if (al_truthy(xaStrIn(hn, "struct", "defstruct"))) {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(xaRefRwStruct(f, rtab, tnames), acc));
      } else if (al_equal(hn, "data")) {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(xaRefRwData(f, rtab, tnames), acc));
      } else if ((al_truthy(xaRefDefHeadP(hn)) && pairp(tail(tail(f))))) {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(xaRefRwDef(f, rtab, tnames), acc));
      } else if (al_truthy(xaStrIn(hn, "impl", "trait"))) {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(xaRefRwMembers(f, rtab, tnames, null), acc));
      } else {
        return xaRefRwTop(tail(forms), rtab, tnames, cons(f, acc));
      }
    }
  }
}

/**
 * Scans a worklist for a symbol naming a refined alias, skipping quoted data and the level's own binder,
 * whose name may legitimately coincide with a declared alias (`(type P (i64 p (>= p 1)))` folds both to `p`).
 */
export function xaRefNamesAliasLoop(stk: unknown, rtab: unknown, skip: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (pairp(head(stk))) {
    const x = head(stk);
    if ((symbolp(head(x)) && al_equal(xaRefLow(head(x)), "quote"))) {
      return xaRefNamesAliasLoop(tail(stk), rtab, skip);
    } else {
      return xaRefNamesAliasLoop(cons(head(x), cons(tail(x), tail(stk))), rtab, skip);
    }
  } else if ((symbolp(head(stk)) &&
    (!(head(stk) === null)) &&
    (al_equal(xaRefLow(head(stk)), skip) === null) &&
    (!(xaSbHasP(xaRefLow(head(stk)), rtab) === null)))) {
    return xaRefLow(head(stk));
  } else {
    return xaRefNamesAliasLoop(tail(stk), rtab, skip);
  }
}

/**
 * Scans one resolved alias level by level, so each level's predicates are checked with that level's own
 * binder exempted; returns the offending alias name or nil.
 */
export function xaRefSelfHitLvs(lvs: unknown, rtab: unknown): unknown {
  if ((lvs === null)) {
    return null;
  } else {
    const hit = xaRefNamesAliasLoop(tail(head(lvs)), rtab, xaRefLow(head(head(lvs))));
    if ((hit === null)) {
      return xaRefSelfHitLvs(tail(lvs), rtab);
    } else {
      return hit;
    }
  }
}

/**
 * Rejects a refinement predicate that names a refined alias. Such a predicate is only meaningful as an
 * annotation inside the predicate itself (a `lambda` binder, say), and expanding it would re-enter the very
 * alias being expanded, so it fails closed instead of growing without bound.
 */
export function xaRefChkNoSelf(names: unknown, rtab: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const nm = head(names);
    const lvs = xaSbGetVal(nm, rtab);
    const hit = xaRefSelfHitLvs(lvs, rtab);
    if ((hit === null)) {
      return xaRefChkNoSelf(tail(names), rtab);
    } else {
      throw new Error(("Type error: refinement predicate of " + (nm + (" may not name the refined type alias " + hit))));
    }
  }
}

/**
 * Rewrites one `trait` or `impl` member definition. Parameter refinements are desugared exactly as on a
 * top-level definition. A refined RETURN becomes a leading `ensures` instead of the `(T pred)` return slot:
 * the slot changes the member's declared return type, which both the trait/impl signature comparison and
 * the type-alias expander read verbatim (`-> Port` would turn into the type application `(Port pred)`),
 * while an `ensures` leaves the declared type byte-identical and reaches the same contract lowering. So
 * `(impl (HasPort Svc) (def get-port ((x Svc)) -> Port ...))` enforces `Port` under `--check-contracts`
 * exactly as the same definition does at top level.
 */
export function xaRefRwMemberDef(f: unknown, rtab: unknown, tnames: unknown): unknown {
  const hdr = nth(1n, f);
  const tps = (pairp(hdr) ? nth(2n, xaParseFnHdr(hdr, "Function error")) : null);
  const tpset = xaStrListToAvl(tps, null);
  const ctx = (xaRefLow(head(f)) + (" " + al_str(xaDefHdrName(hdr))));
  const nps = xaRefRwBinders(nth(2n, f), rtab, tnames, tpset, ctx, null);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const hasret = nth(0n, sig);
  const rawret = (al_truthy(hasret) ? nth(1n, sig) : null);
  const isvals = (al_truthy(hasret) ? xaRefValuesRetP(rawret) : null);
  const vr = (
    al_truthy(isvals)
      ? xaRefRwValuesSlots(tail(rawret), 0n, rtab, tnames, tpset, ctx, null, null)
      : null
  );
  const nr = ((al_truthy(hasret) && (isvals === null)) ? xaRefRwRet(rawret, rtab, tnames, tpset, ctx) : null);
  const refined = (
    al_truthy(hasret)
      ? (
        (isvals === null)
          ? (
            (al_equal(nr, rawret) === null)
              ? (pairp(nr) ? (al_truthy(xaProperListP(nr)) ? al_equal(xaListLen(nr), 2n) : null) : null)
              : null
          )
          : null
      )
      : null
  );
  const body = ((al_truthy(isvals) && (!(tail(vr) === null))) ? xaAppendFast(tail(vr), nth(4n, sig)) : (al_truthy(refined) ? cons([sym("ensures"), nth(1n, nr)], nth(4n, sig)) : nth(4n, sig)));
  const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), body) : body);
  const nret = (al_truthy(isvals) ? head(vr) : (al_truthy(refined) ? head(nr) : rawret));
  const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
  return cons(head(f), cons(hdr, cons(nps, nrest)));
}

/**
 * Rewrites the member definitions of a `trait` or `impl` body, so an `impl` method and a trait default method
 * carry the same synthesized contracts a top-level definition does, parameters and return alike.
 */
export function xaRefRwMembers(f: unknown, rtab: unknown, tnames: unknown, acc: unknown): unknown {
  if ((f === null)) {
    return reverse(acc);
  } else {
    const m = head(f);
    return xaRefRwMembers(tail(f), rtab, tnames, cons(
      (
        (pairp(m) &&
          symbolp(head(m)) &&
          al_truthy(xaRefDefHeadP(xaRefLow(head(m)))) &&
          pairp(tail(m)) &&
          pairp(tail(tail(m))))
          ? xaRefRwMemberDef(m, rtab, tnames)
          : m
      ),
      acc
    ));
  }
}

/**
 * Lowercased names of the unit's own REFINED `(type Name (Base b pred ...))` aliases, read from the RAW
 * forms. The desugaring rewrites each into a plain `(type Name Base)`, so the interface writer has no other
 * way to tell a published refined alias apart from a plain one.
 */
export function xaRefRefinedNames(forms: unknown): unknown {
  return xaRefRefinedNamesLoop(forms, xaRefCollectTnames(forms, null), null);
}

/** Worker of `xa-ref-refined-names` with the unit's declared type names resolved once. */
export function xaRefRefinedNamesLoop(forms: unknown, tnames: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(xaRefLow(head(f)), "type") &&
      al_truthy(xaProperListP(f)) &&
      al_equal(xaListLen(f), 3n) &&
      al_equal(xaRefSpecKind(nth(2n, f), tnames, xaRefHdrTpset(nth(1n, f))), 2n))) {
      return xaRefRefinedNamesLoop(tail(forms), tnames, cons(stringDowncase(nth(0n, xaParseTypeHdr(nth(1n, f), "Type error"))), acc));
    } else {
      return xaRefRefinedNamesLoop(tail(forms), tnames, acc);
    }
  }
}

/**
 * Desugars every refinement type alias, refined parameter, return and struct/ADT field of a unit into the
 * inline refinement slots the rest of the pipeline already lowers, before type-alias expansion and therefore
 * before contract lowering. Idempotent: a desugared unit declares no refined alias and is returned unchanged.
 */
export function xaRefDesugar(forms: unknown): unknown {
  if ((xaRefNeedsP(forms) === null)) {
    return forms;
  } else {
    const tnames = xaRefCollectTnames(forms, null);
    const col = xaRefCollectRefs(forms, tnames, null, null, null);
    const rtab0 = xaRefResolveAll(nth(2n, col), nth(0n, col), nth(1n, col), null);
    const ratab = xaRecCollectAliases(forms, null);
    const rtab = ((ratab === null) ? rtab0 : xaAvlPut(" ?recalias", ratab, rtab0));
    const _self = xaRefChkNoSelf(nth(2n, col), rtab);
    const top = xaRefRwTop(forms, rtab, tnames, null);
    return xaRefRwLams(top, rtab, tnames, null);
  }
}

/** Refinement predicate carried by a field spec `(f T pred)`, or nil for a plain field. */
export function xaRefFieldPred(sp: unknown): unknown {
  if ((pairp(sp) && pairp(tail(sp)) && pairp(tail(tail(sp))))) {
    return nth(2n, sp);
  } else {
    return null;
  }
}

/**
 * True for the field-spec tail shapes `xa-mac-validate-fields` accepts: nothing, or exactly one refinement
 * predicate.
 */
export function xaRefFieldTailOkP(tl: unknown): unknown {
  return (al_bool((tl === null)) || (pairp(tl) && (al_bool((tail(tl) === null)) && pairp(head(tl)))));
}

/**
 * Constructor parameter of one field spec, carrying the field invariant as an inline refinement so the
 * generated `make-<T>` gets a `requires` for every refined field.
 */
export function xaRefMkParam(sp: unknown): unknown {
  if (((pairp(sp) && pairp(tail(sp))) === null)) {
    return xaMacFieldName(sp);
  } else if ((xaRefFieldPred(sp) === null)) {
    return [head(sp), nth(1n, sp)];
  } else {
    return [head(sp), nth(1n, sp), xaRefFieldPred(sp)];
  }
}

/**
 * Accessor return annotation of one field spec: a refined field returns `(T pred)`, which the contract lowering
 * turns into an `ensures` over `result`.
 */
export function xaRefAccRet(sp: unknown): unknown {
  const p = xaRefFieldPred(sp);
  if ((p === null)) {
    return nth(1n, sp);
  } else {
    return [nth(1n, sp), xaRefBindPred(p, head(sp), sym("result"))];
  }
}

/**
 * Updater value parameter of one field spec: a refined field gives `<T>-with-<field>` a `requires` on the new
 * value under the updater's own binder name.
 */
export function xaRefUpdParam(sp: unknown, vsym: unknown): unknown {
  const p = xaRefFieldPred(sp);
  if ((p === null)) {
    return [vsym, nth(1n, sp)];
  } else {
    return [vsym, nth(1n, sp), xaRefBindPred(p, head(sp), vsym)];
  }
}

/** Declared type name inside a `"struct:<name>"` tag, the spelling the encapsulation diagnostic names. */
export function xaRefTypeNm(v: unknown): unknown {
  if ((stringp(v) && (al_len(v) >= 7n) && al_truthy(stringEqAt(v, 0n, "struct:")))) {
    return al_sub(v, 7n, al_len(v));
  } else {
    return v;
  }
}

/**
 * Rejects `vec-set` / `put` into a declared struct or ADT value, sealing the forgery hole that let a write
 * build a value of a declared type that its constructor would never produce. No caller is exempt: the
 * generated updater rebuilds the value through its constructor op instead of storing into it.
 */
export function xaRefVecsetSeal(hn: unknown, name: unknown): unknown {
  throw new Error(("Type error: " + (hn + (" cannot mutate or forge struct/ADT value of type " + (name + ("; use constructor or " + (name + "-with-<field>")))))));
}

/** Declared struct or ADT name of one closed-union member, or nil when the member names no declared type. */
export function xaRefUnionMemNm(m: unknown, st0: unknown): unknown {
  const nm = ((stringp(m) && al_truthy(xaRefPrefixP(m, "struct:"))) ? al_sub(m, 7n, al_len(m)) : ((pairp(m) && al_equal(head(m), "g") && stringp(nth(1n, m))) ? nth(1n, m) : null));
  if (((nm === null) || (xaSbGetVal((" ?typmeta:" + nm), st0) === null))) {
    return null;
  } else {
    return nm;
  }
}

/** Node budget of the write-seal type walk, so a pathological type code can never make the seal loop. */
export function xaRefSealLim(): unknown {
  return 4096n;
}

/**
 * Direct children of a union-shaped type code: the member list of a closed union `("or" (m ...))`, both
 * sides of the two-sided join `("u" t1 t2)` that `pfold` and friends build, and the inner type of a
 * nullable `("?" t)`. Nil for every other type code, which the struct and ADT paths own.
 */
export function xaRefUnionParts(t0: unknown): unknown {
  if ((pairp(t0) === null)) {
    return null;
  } else if ((al_equal(head(t0), "or") && pairp(tail(t0)) && pairp(nth(1n, t0)))) {
    return nth(1n, t0);
  } else if ((al_equal(head(t0), "u") && pairp(tail(t0)))) {
    return tail(t0);
  } else if ((al_equal(head(t0), "?") && pairp(tail(t0)))) {
    return tail(t0);
  } else {
    return null;
  }
}

/**
 * Seals the first declared struct or ADT reachable through the union wrappers of a written type, opening
 * `("or" ...)`, `("u" t1 t2)` and `("?" ...)` as it goes. A worklist rather than recursion, so a union
 * nested inside a union (a `pfold` accumulator joined with an optional, say) is opened to the same depth.
 */
export function xaRefVecsetSealStk(stk: unknown, hn: unknown, st0: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else if ((n > xaRefSealLim())) {
    return true;
  } else {
    const m = head(stk);
    const nm = xaRefUnionMemNm(m, st0);
    if ((nm === null)) {
      return xaRefVecsetSealStk(xaAppendFast(xaRefUnionParts(m), tail(stk)), hn, st0, (n + 1n));
    } else {
      return xaRefVecsetSeal(hn, nm);
    }
  }
}

/** Union entry point of the write seal; a non-union type is left to the struct and ADT paths. */
export function xaRefVecsetOrSeal(hn: unknown, t0: unknown, st0: unknown): unknown {
  return xaRefVecsetSealStk(xaRefUnionParts(t0), hn, st0, 0n);
}

/**
 * Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
 * instantiation bound to it, or the token unchanged when the alias does not parameterize it.
 */
export function xaTaSubEffTok(x: unknown, submap: unknown): unknown {
  if ((symbolp(x) === null)) {
    return x;
  } else {
    const hit = xaAvlGet(stringDowncase(al_str(x)), submap);
    if ((hit === null)) {
      return x;
    } else {
      return tail(hit);
    }
  }
}

/**
 * Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
 * argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
 */
export function xaTaSubEffList(xs: unknown, submap: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    const v = xaTaSubEffTok(head(xs), submap);
    if ((v === null)) {
      return xaTaSubEffList(tail(xs), submap, acc);
    } else if ((symbolp(v) && al_equal(stringDowncase(al_str(v)), "!pure"))) {
      return xaTaSubEffList(tail(xs), submap, acc);
    } else if ((pairp(v) && al_truthy(xaProperListP(v)))) {
      return xaTaSubEffList(tail(xs), submap, xaRevPrepend(v, acc));
    } else {
      return xaTaSubEffList(tail(xs), submap, cons(v, acc));
    }
  }
}

/**
 * Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
 * alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
 * and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
 * which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
 */
export function xaTaSubEff(eff: unknown, submap: unknown): unknown {
  if ((submap === null)) {
    return eff;
  } else {
    const r = (symbolp(eff) ? xaTaSubEffTok(eff, submap) : ((pairp(eff) && al_truthy(xaProperListP(eff))) ? (() => {
      const l = xaTaSubEffList(eff, submap, null);
      if ((l === null)) {
        return sym("!pure");
      } else {
        return l;
      }
    })() : eff));
    if (al_truthy(xaFnEffSyntaxP(r))) {
      return r;
    } else {
      throw new Error("Type error: a type alias effect parameter needs an effect argument");
    }
  }
}

/** Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` marker. */
export function xaRefHasAssertP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((pairp(head(stk)) === null)) {
    return xaRefHasAssertP(tail(stk));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
      return xaRefHasAssertP(rem);
    } else if ((symbolp(head(x)) && al_equal(al_str(head(x)), "__xa_contract_assert"))) {
      return true;
    } else {
      return xaRefHasAssertP(cons(head(x), cons(tail(x), rem)));
    }
  }
}

/**
 * Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
 * `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise.
 */
export function xaRefLowerAssertEv(x: unknown, checkP: unknown, kstk: unknown): unknown {
  if ((pairp(x) === null)) {
    return xaRefLowerAssertCont(x, checkP, kstk);
  } else if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
    return xaRefLowerAssertCont(x, checkP, kstk);
  } else {
    return xaRefLowerAssertEv(head(x), checkP, cons([0n, tail(x)], kstk));
  }
}

/** Continuation machine of `xa-ref-lower-assert-ev`, rewriting completed `__xa_contract_assert` nodes. */
export function xaRefLowerAssertCont(val: unknown, checkP: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    if (al_equal(head(fr), 0n)) {
      return xaRefLowerAssertEv(nth(1n, fr), checkP, cons([1n, val], rem));
    } else {
      const node = cons(nth(1n, fr), val);
      const out = (
        (symbolp(head(node)) &&
          al_equal(al_str(head(node)), "__xa_contract_assert") &&
          pairp(tail(node)) &&
          pairp(tail(tail(node))))
          ? (
            al_truthy(checkP)
              ? [sym("if"), nth(1n, node), null, [sym("__xa_contract_fail"), nth(2n, node)]]
              : null
          )
          : node
      );
      return xaRefLowerAssertCont(out, checkP, rem);
    }
  }
}

/** Entry point lowering `__xa_contract_assert` markers inside `x` only when the fast pre-scan finds one. */
export function xaRefLowerAsserts(x: unknown, checkP: unknown): unknown {
  if (al_truthy(xaRefHasAssertP([x]))) {
    return xaRefLowerAssertEv(x, checkP, null);
  } else {
    return x;
  }
}

/** Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value. */
export function xaParseUintStr(s: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= al_len(s))) {
    return acc;
  } else {
    const c = (charCode(al_sub(s, idx, (idx + 1n))) - 48n);
    if (((c >= 0n) && (c <= 9n))) {
      return xaParseUintStr(s, (idx + 1n), ((acc * 10n) + c));
    } else {
      return acc;
    }
  }
}

