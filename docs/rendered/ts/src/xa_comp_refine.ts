// [Alien pure view (ts) | 196 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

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
 * `(map k (vec k))` and `(fn (a) bool)` stay type applications; Wave-T18 borrow heads (`&vec`, `&strbuf` ...) too.
 */
export function xaRefParamHeadP(s: unknown): unknown {
  return al_or(
    xaBorHeadP(s),
    () => xaStrIn(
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
    )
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
  return xaStrIn(s, "let", "let*", "par-let", "lambda");
}

/**
 * Heads whose sub-expression the free-variable scan skips: `quote` and `quasiquote`, whose datum is data, not
 * an expression.
 */
export function xaRefFvOpaqueHeadP(s: unknown): unknown {
  return xaStrIn(s, "quote", "quasiquote");
}

/**
 * Binding forms the free-variable scan cannot read (`bind`, `mv-let`, `match`, `recv-match`, `for`): a predicate
 * using one fails closed, since skipping it would let a free name inside capture a use-site binding.
 */
export function xaRefFvUnmodelledHeadP(s: unknown): unknown {
  return xaStrIn(s, "bind", "mv-let", "match", "recv-match", "for");
}

/** Pushes the scrutinee and every clause body of a `case` (its keys are data) onto the scan worklist. */
export function xaRefFvPushCase(e: unknown, sc: unknown, stk: unknown): unknown {
  return xaRefFvPushCaseCls(tail(tail(e)), sc, (pairp(tail(e)) ? cons(cons(nth(1n, e), sc), stk) : stk));
}

/** Clause-body worker of `xa-ref-fv-push-case`. */
export function xaRefFvPushCaseCls(cls: unknown, sc: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    return xaRefFvPushCaseCls(tail(cls), sc, (pairp(head(cls)) ? xaRefFvPushBody(tail(head(cls)), sc, stk) : stk));
  }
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
    } else if (al_truthy(xaRefFvUnmodelledHeadP(xaRefLow(head(e))))) {
      throw new Error(("Type error: refinement predicate in " + (ctx + (" uses " + (xaRefLow(head(e)) + ", whose binders the capture check does not model")))));
    } else if (al_equal(xaRefLow(head(e)), "case")) {
      return xaRefFvScan(xaRefFvPushCase(e, sc, rem), bsym, ctx, (n + 1n));
    } else if (al_truthy(xaRefFvBinderHeadP(xaRefLow(head(e))))) {
      const hs = xaRefLow(head(e));
      const bs = nth(1n, e);
      const nsc = xaRefFvAddNames(bs, sc);
      if (al_equal(hs, "lambda")) {
        return xaRefFvScan(xaRefFvPushBody(xaRefFvLamBody(e), nsc, rem), bsym, ctx, (n + 1n));
      } else if (al_truthy(xaStrIn(hs, "let", "par-let"))) {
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
 * outward; a plain alias is followed through, a chain ending at a foreign refined alias (the `" ?foreign"` table of
 * `tab`) takes its serialized levels first, and a repeated name is a cycle and fails closed.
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
      return xaAppendFast(xaSbGetVal(nm, xaSbGetVal(" ?foreign", tab)), acc);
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
      return xaRefCtrAliasPred(rawt, to, rtab, tnames, tpset, ctx);
    } else {
      return cons(rawt, p);
    }
  } else if ((!(xaRefCtrParts(rawt, tnames) === null))) {
    return xaRefCtrTypePred(rawt, to, rtab, tnames, tpset, ctx);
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
      () => al_or(
        tail(xaRecRefinePred(rawret, sym("result"), rtab, tnames, tpset, ctx, xaSbGetVal(" ?recalias", rtab))),
        () => tail(xaRefCtrAliasPred(rawret, sym("result"), rtab, tnames, tpset, ctx))
      )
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
  const wbody = xaRefWrBody(nth(4n, sig), nth(2n, f), rtab, tnames, tpset, ctx);
  const body = ((al_truthy(isvals) && (!(tail(vr) === null))) ? xaAppendFast(tail(vr), wbody) : wbody);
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
    } else if ((al_truthy(xaRecTypeP(tgt)) || (!(xaRefCtrParts(tgt, tnames) === null)))) {
      return [head(f), hdr, xaRecStripRef(tgt, tnames, tpset)];
    } else {
      return f;
    }
  }
}

/** True for the length index of a length-indexed `(vec E N)`: an integer literal or a length variable symbol. */
export function xaRefLenIdxP(x: unknown): unknown {
  return ((numberp(x) && al_bool((!f64p(x)))) || (symbolp(x) && al_bool((!(x === null)))));
}

/**
 * Splits a container annotation whose element types may carry refinements into `(kind key-type elem-type)`:
 * `(list E)`, `(vec E)`, a length-indexed `(vec E N)` and `(pvec E)` give a nil key type and `(map K V)` gives
 * both; a unique `(!vec E)` / `(!vec E N)` / `(!map K V)` reports kind `"uniq"`. Nil for every other type,
 * including a head the unit declares itself.
 */
export function xaRefCtrParts(rawt: unknown, tnames: unknown): unknown {
  if ((pairp(rawt) &&
    al_truthy(xaProperListP(rawt)) &&
    symbolp(head(rawt)) &&
    (!(head(rawt) === null)))) {
    const h = xaRefLow(head(rawt));
    const n = xaListLen(rawt);
    if ((!(xaSbHasP(h, tnames) === null))) {
      return null;
    } else if ((al_equal(n, 2n) && al_truthy(xaStrIn(h, "list", "vec", "pvec")))) {
      return [h, null, nth(1n, rawt)];
    } else if ((al_equal(n, 2n) && al_equal(h, "vector"))) {
      return ["vec", null, nth(1n, rawt)];
    } else if ((al_equal(n, 3n) &&
      al_truthy(xaStrIn(h, "vec", "vector")) &&
      al_truthy(xaRefLenIdxP(nth(2n, rawt))))) {
      return ["vec", null, nth(1n, rawt)];
    } else if ((al_equal(n, 3n) && al_equal(h, "map"))) {
      return ["map", nth(1n, rawt), nth(2n, rawt)];
    } else if ((al_equal(n, 2n) && al_equal(h, "!vec"))) {
      return ["uniq", null, nth(1n, rawt)];
    } else if ((al_equal(n, 3n) && al_equal(h, "!vec") && al_truthy(xaRefLenIdxP(nth(2n, rawt))))) {
      return ["uniq", null, nth(1n, rawt)];
    } else if ((al_equal(n, 3n) && al_equal(h, "!map"))) {
      return ["uniq", nth(1n, rawt), nth(2n, rawt)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True for an alias target the container-alias table follows: a container form (whose head the unit does not
 * redeclare), a nullable `(? T)`, or another alias name (`(type MorePorts Ports)`).
 */
export function xaRefTaliasTargetP(tgt: unknown, tnames: unknown): unknown {
  return (
    (!(xaRefCtrParts(tgt, tnames) === null))
      ? true
      : (
        (symbolp(tgt) && (!(tgt === null)) && (!(al_eq(tgt, true))))
          ? true
          : (
            pairp(tgt)
              ? (
                al_truthy(xaProperListP(tgt))
                  ? (al_equal(xaListLen(tgt), 2n) ? xaRecSymIsP(head(tgt), "?") : null)
                  : null
              )
              : null
          )
      )
  );
}

/** Container-alias table entry of a 0-arity `(type Name T)` whose target `xa-ref-talias-target-p` accepts. */
export function xaRefCtrAliasEntry(f: unknown, tnames: unknown, acc: unknown): unknown {
  if ((pairp(f) &&
    symbolp(head(f)) &&
    al_equal(xaRefLow(head(f)), "type") &&
    al_truthy(xaProperListP(f)) &&
    al_equal(xaListLen(f), 3n) &&
    symbolp(nth(1n, f)) &&
    (!(nth(1n, f) === null)) &&
    al_truthy(xaRefTaliasTargetP(nth(2n, f), tnames)))) {
    return xaAvlPut(xaRefLow(nth(1n, f)), nth(2n, f), acc);
  } else {
    return acc;
  }
}

/**
 * Collects the unit's container-valued aliases (`(type Ports (vec Port))`) so a parameter typed by the alias
 * name carries the element refinement of its target.
 */
export function xaRefCollectCtrAliases(forms: unknown, tnames: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    return xaRefCollectCtrAliases(tail(forms), tnames, xaRefCtrAliasEntry(head(forms), tnames, acc));
  }
}

/**
 * True when following container alias names from `stk` (a worklist of raw types) never revisits `seen`
 * aliases, so the element-predicate recursion over container aliases is finite. Bounded by a node budget.
 */
export function xaRefCtrAcyclicP(stk: unknown, ctab: unknown, seen: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else if ((n > 4096n)) {
    return null;
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)))) {
    const nm = xaRefLow(head(stk));
    const tgt = xaSbGetVal(nm, ctab);
    if ((tgt === null)) {
      return xaRefCtrAcyclicP(tail(stk), ctab, seen, (n + 1n));
    } else if ((!(xaSbHasP(nm, seen) === null))) {
      return null;
    } else {
      return xaRefCtrAcyclicP(cons(tgt, tail(stk)), ctab, xaAvlPut(nm, true, seen), (n + 1n));
    }
  } else if ((pairp(head(stk)) && al_truthy(xaProperListP(head(stk))))) {
    return xaRefCtrAcyclicP(xaAppendFast(tail(head(stk)), tail(stk)), ctab, seen, (n + 1n));
  } else {
    return xaRefCtrAcyclicP(tail(stk), ctab, seen, (n + 1n));
  }
}

/**
 * Keeps only the container aliases whose expansion through other container aliases is acyclic; a cyclic one is
 * left for the alias validator to reject with its own diagnostic.
 */
export function xaRefCtrPrune(names: unknown, ctab: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaRefCtrPrune(tail(names), ctab, (
      al_truthy(xaRefCtrAcyclicP([head(names)], ctab, null, 0n))
        ? xaAvlPut(head(names), xaSbGetVal(head(names), ctab), acc)
        : acc
    ));
  }
}

/**
 * Element variable of the generated element-check `lambda`; each nesting level rebinds the same reserved name,
 * and the reserved `__xa_` namespace keeps user code from capturing it.
 */
export function xaRefElVar(): unknown {
  return sym("__xa_re");
}

/**
 * `(lambda ((__xa_re any)) pred)` checking one element against `etype`, or nil when the element type is
 * unrefined. The binder is typed `any` (the container's own guard already checks element kinds), so
 * `--strict-types` accepts the lambda and no alias inside a generated predicate needs expanding.
 */
export function xaRefElLam(etype: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if ((etype === null)) {
    return null;
  } else {
    const r = xaRefTypePred(etype, xaRefElVar(), rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return null;
    } else {
      return [sym("lambda"), [[xaRefElVar(), sym("any")]], tail(r)];
    }
  }
}

/**
 * Rejects an element refinement inside a unique `!vec` / `!map`: the generated all-elements check would read a
 * linear value outside its single owner, so it fails closed rather than dropping the predicate.
 */
export function xaRefCtrUniqChk(lk: unknown, lv: unknown, ctx: unknown): unknown {
  if (((lk === null) && (lv === null))) {
    return true;
  } else {
    throw new Error(("Type error: refined element type in a unique container is not supported in " + (ctx + "; use (vec T) / (map K V)")));
  }
}

/**
 * All-elements predicate over `to` of a container split by `xa-ref-ctr-parts`: a call of the shadow-proof,
 * tail-recursive `__xa_ref_all_<kind>` loop the desugaring appends to the unit, or nil when no element (or map
 * key) type is refined.
 */
export function xaRefCtrPred(parts: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  const kind = nth(0n, parts);
  const lk = xaRefElLam(nth(1n, parts), rtab, tnames, tpset, ctx);
  const lv = xaRefElLam(nth(2n, parts), rtab, tnames, tpset, ctx);
  if (al_equal(kind, "uniq")) {
    const _u = xaRefCtrUniqChk(lk, lv, ctx);
    return null;
  } else if (((lk === null) && (lv === null))) {
    return null;
  } else if (al_equal(kind, "list")) {
    return [sym("__xa_ref_all_list"), to, lv];
  } else if (al_equal(kind, "vec")) {
    return [sym("__xa_ref_all_vec"), to, lv, 0n, [sym("__xa_b_len"), to]];
  } else if (al_equal(kind, "pvec")) {
    return [sym("__xa_ref_all_pvec"), to, lv];
  } else {
    return [sym("__xa_ref_all_map"), to, [sym("__xa_b_map-keys"), to], lk, lv];
  }
}

/**
 * `(base . pred)` of a container annotation with a refined element type, the base keeping its spelling with inline
 * element refinements stripped (`xa-rec-strip-ref`); nil when nothing inside is refined.
 */
export function xaRefCtrTypePred(rawt: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  const parts = xaRefCtrParts(rawt, tnames);
  if ((parts === null)) {
    return null;
  } else {
    const p = xaRefCtrPred(parts, to, rtab, tnames, tpset, ctx);
    if ((p === null)) {
      return null;
    } else {
      return cons(xaRecStripRef(rawt, tnames, tpset), p);
    }
  }
}

/**
 * `(Name . pred)` for an alias name of the container-alias table (`Ports` from `(type Ports (vec Port))`, a chained
 * `(type MorePorts Ports)`, a nullable `(type OptPorts (? (vec Port)))`), or nil. The table is pruned acyclic, so
 * the recursion through `xa-ref-type-pred` is finite.
 */
export function xaRefCtrAliasPred(rawt: unknown, to: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  const tgt = xaSbGetVal(xaRefLow(rawt), xaSbGetVal(" ?ctralias", rtab));
  if ((tgt === null)) {
    return null;
  } else {
    const r = xaRefTypePred(tgt, to, rtab, tnames, tpset, ctx);
    if ((r === null)) {
      return null;
    } else {
      return cons(rawt, tail(r));
    }
  }
}

/**
 * Final non-alias target of a container-alias chain from `t0` (following alias names and peeling `(? ...)`),
 * bounded by 32 hops; `t0` itself when it is no alias.
 */
export function xaRefCtabFinal(t0: unknown, rtab: unknown, n: unknown): unknown {
  const t1 = head(xaRefUnwrapOpt(t0, 0n));
  if ((symbolp(t1) && (!(t1 === null)) && (n < 32n))) {
    const tgt = xaSbGetVal(xaRefLow(t1), xaSbGetVal(" ?ctralias", rtab));
    if ((tgt === null)) {
      return t1;
    } else {
      return xaRefCtabFinal(tgt, rtab, (n + 1n));
    }
  } else {
    return t1;
  }
}

/**
 * Strips inline element refinements out of a container annotation (`(vec (i64 p (> p 0)))` -> `(vec i64)`) at
 * any depth, through `xa-rec-strip-ref` so records nested in elements and containers nested in record fields agree.
 */
export function xaRefCtrStrip(rawt: unknown, tnames: unknown, tpset: unknown): unknown {
  return cons(head(rawt), xaRefCtrStripItems(tail(rawt), tnames, tpset, null));
}

/** Strips each type argument of a container annotation. */
export function xaRefCtrStripItems(xs: unknown, tnames: unknown, tpset: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    return xaRefCtrStripItems(tail(xs), tnames, tpset, cons(xaRecStripRef(head(xs), tnames, tpset), acc));
  }
}

/**
 * True when a type nests a list of 3+ items inside a container element position (also under `(? ...)` and
 * record fields), the shallow signal that an inline element refinement may be present.
 */
export function xaRefCtrScanP(typ: unknown): unknown {
  return xaRefCtrScanLoop([cons(typ, null)], 0n);
}

/** Worklist worker of `xa-ref-ctr-scan-p`; each item is `(type . inside-element-p)`. */
export function xaRefCtrScanLoop(stk: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 4096n))) {
    return null;
  } else {
    const x = head(head(stk));
    const inel = tail(head(stk));
    const rem = tail(stk);
    const parts = xaRefCtrParts(x, null);
    if ((!(parts === null))) {
      return xaRefCtrScanLoop(cons(cons(nth(2n, parts), true), cons(cons(nth(1n, parts), true), rem)), (n + 1n));
    } else if (((pairp(x) ? xaProperListP(x) : null) === null)) {
      return xaRefCtrScanLoop(rem, (n + 1n));
    } else if ((al_equal(xaListLen(x), 2n) && al_truthy(xaRecSymIsP(head(x), "?")))) {
      return xaRefCtrScanLoop(cons(cons(nth(1n, x), inel), rem), (n + 1n));
    } else if (al_truthy(xaRecTypeP(x))) {
      return xaRefCtrScanLoop(xaRefCtrScanRec(tail(x), rem), (n + 1n));
    } else if ((al_truthy(inel) && al_truthy(xaRefSpecMaybeP(x)))) {
      return true;
    } else {
      return xaRefCtrScanLoop(rem, (n + 1n));
    }
  }
}

/** Pushes the field types of a record's items onto the container scan worklist (not as element positions). */
export function xaRefCtrScanRec(items: unknown, stk: unknown): unknown {
  if ((pairp(items) === null)) {
    return stk;
  } else if ((pairp(head(items)) && al_truthy(xaProperListP(head(items))) && (xaListLen(head(items)) >= 2n))) {
    return xaRefCtrScanRec(tail(items), cons(cons(head(reverse(head(items))), null), stk));
  } else {
    return xaRefCtrScanRec(tail(items), stk);
  }
}

/**
 * Collects, as a lookup set, every generated `__xa_ref_all_<kind>` loop name the worklist `stk` of rewritten forms
 * mentions outside quoted data.
 */
export function xaRefCtrUsed(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if (pairp(head(stk))) {
    const x = head(stk);
    if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
      return xaRefCtrUsed(tail(stk), acc);
    } else {
      return xaRefCtrUsed(cons(head(x), cons(tail(x), tail(stk))), acc);
    }
  } else if ((symbolp(head(stk)) &&
    (!(head(stk) === null)) &&
    al_truthy(xaRefPrefixP(al_str(head(stk)), "__xa_ref_all_")))) {
    return xaRefCtrUsed(tail(stk), xaAvlPut(al_str(head(stk)), true, acc));
  } else {
    return xaRefCtrUsed(tail(stk), acc);
  }
}

/**
 * Generated all-elements loop of one container kind: tail recursive, element reads through the shadow-proof
 * `__xa_b_` builtins (a `pvec` through the private stdlib readers `xa-pvec-len` / `xa-pvec-ref`, which no user
 * definition may replace, read inside the top-level helper so no local binding can shadow them either), and a map
 * checks each key and value test that is present.
 */
export function xaRefCtrHelper(nm: unknown): unknown {
  if (al_equal(nm, "__xa_ref_all_list")) {
    return [
      sym("def-"),
      sym("__xa_ref_all_list"),
      [sym("xs"), sym("f")],
      [
        sym("if"),
        [sym("__xa_b_pairp"), sym("xs")],
        [
          sym("if"),
          [sym("__xa_b_funcall"), sym("f"), [sym("__xa_b_car"), sym("xs")]],
          [sym("__xa_ref_all_list"), [sym("__xa_b_cdr"), sym("xs")], sym("f")],
          null
        ],
        true
      ]
    ];
  } else if (al_equal(nm, "__xa_ref_all_vec")) {
    return [
      sym("def-"),
      sym("__xa_ref_all_vec"),
      [sym("v"), sym("f"), sym("i"), sym("n")],
      [
        sym("if"),
        [sym("__xa_b_fx<"), sym("i"), sym("n")],
        [
          sym("if"),
          [sym("__xa_b_funcall"), sym("f"), [sym("__xa_b_at"), sym("v"), sym("i")]],
          [sym("__xa_ref_all_vec"), sym("v"), sym("f"), [sym("__xa_b_fx+"), sym("i"), 1n], sym("n")],
          null
        ],
        true
      ]
    ];
  } else if (al_equal(nm, "__xa_ref_all_pvec")) {
    return [
      sym("def-"),
      sym("__xa_ref_all_pvec"),
      [sym("v"), sym("f")],
      [sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), 0n, [sym("xa-pvec-len"), sym("v")]]
    ];
  } else if (al_equal(nm, "__xa_ref_all_pvec_l")) {
    return [
      sym("def-"),
      sym("__xa_ref_all_pvec_l"),
      [sym("v"), sym("f"), sym("i"), sym("n")],
      [
        sym("if"),
        [sym("__xa_b_fx<"), sym("i"), sym("n")],
        [
          sym("if"),
          [sym("__xa_b_funcall"), sym("f"), [sym("xa-pvec-ref"), sym("v"), sym("i")]],
          [sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), [sym("__xa_b_fx+"), sym("i"), 1n], sym("n")],
          null
        ],
        true
      ]
    ];
  } else {
    return [
      sym("def-"),
      sym("__xa_ref_all_map"),
      [sym("m"), sym("ks"), sym("kf"), sym("vf")],
      [
        sym("if"),
        [sym("__xa_b_pairp"), sym("ks")],
        [
          sym("if"),
          [
            sym("if"),
            [sym("__xa_b_null"), sym("kf")],
            true,
            [sym("__xa_b_funcall"), sym("kf"), [sym("__xa_b_car"), sym("ks")]]
          ],
          [
            sym("if"),
            [
              sym("if"),
              [sym("__xa_b_null"), sym("vf")],
              true,
              [
                sym("__xa_b_funcall"),
                sym("vf"),
                [sym("__xa_b_map-get"), sym("m"), [sym("__xa_b_car"), sym("ks")]]
              ]
            ],
            [sym("__xa_ref_all_map"), sym("m"), [sym("__xa_b_cdr"), sym("ks")], sym("kf"), sym("vf")],
            null
          ],
          null
        ],
        true
      ]
    ];
  }
}

/** True when the unit already defines `nm` at top level (a second desugaring run over its own output). */
export function xaRefDefinesP(forms: unknown, nm: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) &&
    pairp(tail(head(forms))) &&
    symbolp(nth(1n, head(forms))) &&
    al_equal(al_str(nth(1n, head(forms))), nm))) {
    return true;
  } else {
    return xaRefDefinesP(tail(forms), nm);
  }
}

/** Appends the generated loop of every container kind the rewritten unit references and does not define yet. */
export function xaRefCtrAddHelpers(forms: unknown): unknown {
  const used = xaRefCtrUsed(forms, null);
  if ((used === null)) {
    return forms;
  } else {
    return xaAppendFast(
      forms,
      xaRefCtrHelpersFor([
        "__xa_ref_all_list",
        "__xa_ref_all_vec",
        "__xa_ref_all_pvec",
        "__xa_ref_all_pvec_l",
        "__xa_ref_all_map"
      ], used, forms, null)
    );
  }
}

/** Helper definitions for the used, not yet defined loop names of `nms`. */
export function xaRefCtrHelpersFor(nms: unknown, used: unknown, forms: unknown, acc: unknown): unknown {
  if ((nms === null)) {
    return reverse(acc);
  } else if ((((!(xaSbHasP(head(nms), used) === null)) ||
      (al_equal(head(nms), "__xa_ref_all_pvec_l") &&
        (!(xaSbHasP("__xa_ref_all_pvec", used) === null)))) &&
    (xaRefDefinesP(forms, head(nms)) === null))) {
    return xaRefCtrHelpersFor(tail(nms), used, forms, cons(xaRefCtrHelper(head(nms)), acc));
  } else {
    return xaRefCtrHelpersFor(tail(nms), used, forms, acc);
  }
}

/** Value variable of a generated write check; reserved, so user code can neither bind nor capture it. */
export function xaRefWrVar(): unknown {
  return sym("__xa_rv");
}

/**
 * Container parts `(kind key-type elem-type)` a declared binder type denotes, peeling `(? ...)` and following
 * container-alias chains; nil when the type is no container.
 */
export function xaRefWrParts(rawt: unknown, rtab: unknown, tnames: unknown): unknown {
  return xaRefCtrParts(xaRefCtabFinal(rawt, rtab, 0n), tnames);
}

/**
 * Name a `let` / `let*` binding, `lambda` parameter or `bind` variable entry introduces (`x`, `(x T)`, `(x init)`,
 * `((x T) init)`), with its declared type when the entry carries one: `(name . type-or-nil)`, or nil.
 */
export function xaRefWrBnd(b: unknown, letP: unknown): unknown {
  if ((symbolp(b) && (!(b === null)))) {
    return cons(b, null);
  } else if ((pairp(b) === null)) {
    return null;
  } else if ((pairp(head(b)) && symbolp(head(head(b))) && pairp(tail(head(b))))) {
    return cons(head(head(b)), nth(1n, head(b)));
  } else if ((symbolp(head(b)) && al_truthy(letP))) {
    return cons(head(b), null);
  } else if ((symbolp(head(b)) && pairp(tail(b)))) {
    return cons(head(b), nth(1n, b));
  } else if (symbolp(head(b))) {
    return cons(head(b), null);
  } else {
    return null;
  }
}

/**
 * Extends the write-check scope with one binder: a typed binder records its declared type, an untyped one
 * shadows any outer tracked binder of the same name.
 */
export function xaRefWrEnvAdd(env: unknown, nb: unknown): unknown {
  if (((nb === null) || (head(nb) === null))) {
    return env;
  } else {
    return xaAvlPut(xaRefLow(head(nb)), ((tail(nb) === null) ? " ?sh" : tail(nb)), env);
  }
}

/** Receiver a write or alias names, seen through `(progn ... last)` wrappers: the symbol or the original form. */
export function xaRefWrRecv(c: unknown): unknown {
  if ((pairp(c) &&
    symbolp(head(c)) &&
    al_equal(xaRefLow(head(c)), "progn") &&
    pairp(tail(c)) &&
    al_truthy(xaProperListP(c)))) {
    return xaRefWrRecv(head(reverse(c)));
  } else {
    return c;
  }
}

/**
 * One `let` binding `(nm init)` as a scope entry: an untyped binding whose initializer names a tracked binder of
 * `oenv` (directly or through `progn`) inherits that binder's declared type, so `(let ((ys xs)) ...)` keeps the
 * write check; every other entry goes through `xa-ref-wr-bnd`.
 */
export function xaRefWrLetBnd(b: unknown, oenv: unknown): unknown {
  const init = (
    (pairp(b) && symbolp(head(b)) && pairp(tail(b)) && (tail(tail(b)) === null))
      ? xaRefWrRecv(nth(1n, b))
      : null
  );
  const ty = ((symbolp(init) && (!(init === null))) ? xaSbGetVal(xaRefLow(init), oenv) : null);
  if (((ty === null) || al_equal(ty, " ?sh"))) {
    return xaRefWrBnd(b, true);
  } else {
    return cons(head(b), ty);
  }
}

/** Extends `env` with every binding of a parallel `let` list, initializers read in the outer scope `oenv`. */
export function xaRefWrEnvLets(env: unknown, bs: unknown, oenv: unknown): unknown {
  if ((pairp(bs) === null)) {
    return env;
  } else {
    return xaRefWrEnvLets(xaRefWrEnvAdd(env, xaRefWrLetBnd(head(bs), oenv)), tail(bs), oenv);
  }
}

/** Extends the scope with every entry of a binding or parameter list. */
export function xaRefWrEnvAdds(env: unknown, bs: unknown, letP: unknown): unknown {
  if ((pairp(bs) === null)) {
    return env;
  } else {
    return xaRefWrEnvAdds(xaRefWrEnvAdd(env, xaRefWrBnd(head(bs), letP)), tail(bs), letP);
  }
}

/**
 * Shadows every symbol of a pattern (a `match` / `recv-match` clause head or a loop spec): conservative, since
 * a pattern binds names in shapes this pass does not model.
 */
export function xaRefWrEnvShadow(stk: unknown, env: unknown): unknown {
  if ((stk === null)) {
    return env;
  } else if (pairp(head(stk))) {
    return xaRefWrEnvShadow(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), env);
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)))) {
    return xaRefWrEnvShadow(tail(stk), xaAvlPut(xaRefLow(head(stk)), " ?sh", env));
  } else {
    return xaRefWrEnvShadow(tail(stk), env);
  }
}

/** Plan items walking every element of `xs` as an expression under `env` (an improper tail stays verbatim). */
export function xaRefWrItems(xs: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaRevPrepend(acc, [cons(sym("tail"), xs)]);
  } else {
    return xaRefWrItems(tail(xs), env, cons([sym("e"), head(xs), env], acc));
  }
}

/** Plan items of a parallel `let` binding list: each initializer under the outer scope. */
export function xaRefWrLetItems(bs: unknown, env: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else if ((pairp(bs) === null)) {
    return xaRevPrepend(acc, [cons(sym("tail"), bs)]);
  } else if ((pairp(head(bs)) && al_truthy(xaProperListP(head(bs))) && al_equal(xaListLen(head(bs)), 2n))) {
    return xaRefWrLetItems(tail(bs), env, cons([sym("s"), [cons(sym("r"), head(head(bs))), [sym("e"), nth(1n, head(bs)), env]]], acc));
  } else {
    return xaRefWrLetItems(tail(bs), env, cons(cons(sym("r"), head(bs)), acc));
  }
}

/**
 * Plan items of a sequential `let*` binding list: each initializer under the scope its predecessors extend;
 * returns `(items . body-env)`.
 */
export function xaRefWrLetstarItems(bs: unknown, env: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return cons(reverse(acc), env);
  } else if ((pairp(bs) === null)) {
    return cons(xaRevPrepend(acc, [cons(sym("tail"), bs)]), env);
  } else if ((pairp(head(bs)) && al_truthy(xaProperListP(head(bs))) && al_equal(xaListLen(head(bs)), 2n))) {
    return xaRefWrLetstarItems(tail(bs), xaRefWrEnvAdd(env, xaRefWrLetBnd(head(bs), env)), cons([sym("s"), [cons(sym("r"), head(head(bs))), [sym("e"), nth(1n, head(bs)), env]]], acc));
  } else {
    return xaRefWrLetstarItems(tail(bs), xaRefWrEnvAdd(env, xaRefWrBnd(head(bs), true)), cons(cons(sym("r"), head(bs)), acc));
  }
}

/**
 * Plan items of `match` / `case` / `recv-match` clauses: a clause head stays verbatim and its body is walked,
 * under a scope where every pattern symbol is shadowed when `pat-p`.
 */
export function xaRefWrClauseItems(cls: unknown, env: unknown, patP: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaRevPrepend(acc, [cons(sym("tail"), cls)]);
  } else if ((pairp(head(cls)) && al_truthy(xaProperListP(head(cls))))) {
    const cenv = (al_truthy(patP) ? xaRefWrEnvShadow([head(head(cls))], env) : env);
    return xaRefWrClauseItems(tail(cls), env, patP, cons(
      [sym("s"), cons(cons(sym("r"), head(head(cls))), xaRefWrItems(tail(head(cls)), cenv, null))],
      acc
    ));
  } else {
    return xaRefWrClauseItems(tail(cls), env, patP, cons(cons(sym("r"), head(cls)), acc));
  }
}

/**
 * Plan items of `cond` clauses: every element of a clause (test and body) is walked as an expression, but the
 * clause list itself is never a call, so `(cond (vec-set xs 0 0) ...)` is not mistaken for a write.
 */
export function xaRefWrCondItems(cls: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaRevPrepend(acc, [cons(sym("tail"), cls)]);
  } else if (pairp(head(cls))) {
    return xaRefWrCondItems(tail(cls), env, cons([sym("s"), xaRefWrItems(head(cls), env, null)], acc));
  } else {
    return xaRefWrCondItems(tail(cls), env, cons(cons(sym("r"), head(cls)), acc));
  }
}

/**
 * Plan items of a `lambda`: parameters and an optional `-> T` stay verbatim, the body is walked under the
 * parameters' scope (a typed refined-container parameter is tracked).
 */
export function xaRefWrLamItems(x: unknown, env: unknown): unknown {
  const benv = xaRefWrEnvAdds(env, nth(1n, x), null);
  const rest = tail(tail(x));
  const arrow = (
    pairp(rest) &&
    (symbolp(head(rest)) && (al_equal(xaRefLow(head(rest)), "->") && pairp(tail(rest))))
  );
  return cons(
    cons(sym("r"), head(x)),
    cons(
      cons(sym("r"), nth(1n, x)),
      (
        al_truthy(arrow)
          ? cons(
            cons(sym("r"), head(rest)),
            cons(cons(sym("r"), nth(1n, rest)), xaRefWrItems(tail(tail(rest)), benv, null))
          )
          : xaRefWrItems(rest, benv, null)
      )
    )
  );
}

/** Plan of the binding forms (`let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`) for the write-check walk. */
export function xaRefWrPlanBind(x: unknown, hs: unknown, env: unknown): unknown {
  if (al_equal(hs, "lambda")) {
    return xaRefWrLamItems(x, env);
  } else if (al_truthy(xaStrIn(hs, "let", "par-let"))) {
    return cons(
      cons(sym("r"), head(x)),
      cons(
        [sym("s"), xaRefWrLetItems(nth(1n, x), env, null)],
        xaRefWrItems(tail(tail(x)), xaRefWrEnvLets(env, nth(1n, x), env), null)
      )
    );
  } else if (al_equal(hs, "let*")) {
    const r = xaRefWrLetstarItems(nth(1n, x), env, null);
    return cons(cons(sym("r"), head(x)), cons([sym("s"), head(r)], xaRefWrItems(tail(tail(x)), tail(r), null)));
  } else {
    return cons(
      cons(sym("r"), head(x)),
      cons(
        cons(sym("r"), nth(1n, x)),
        cons(
          [sym("e"), nth(2n, x), env],
          xaRefWrItems(tail(tail(tail(x))), xaRefWrEnvAdds(env, nth(1n, x), null), null)
        )
      )
    );
  }
}

/**
 * Plan items of one pair node: how each element is rebuilt (`r` verbatim, `e` walked under a scope, `s` a nested
 * list of items, `tail` an improper tail). Quoted data is never walked; binding forms extend the scope.
 */
export function xaRefWrPlan(x: unknown, env: unknown): unknown {
  const hs = (symbolp(head(x)) ? xaRefLow(head(x)) : "");
  if ((xaProperListP(x) === null)) {
    return xaRefWrItems(x, env, null);
  } else if (al_truthy(xaStrIn(hs, "quote", "quasiquote"))) {
    return null;
  } else if ((al_truthy(xaStrIn(hs, "let", "let*", "par-let", "lambda")) &&
    pairp(tail(x)) &&
    pairp(tail(tail(x))))) {
    return xaRefWrPlanBind(x, hs, env);
  } else if ((al_truthy(xaStrIn(hs, "bind", "mv-let")) && (xaListLen(x) >= 3n))) {
    return xaRefWrPlanBind(x, hs, env);
  } else if ((al_truthy(xaStrIn(hs, "match", "case")) && pairp(tail(x)))) {
    return cons(
      cons(sym("r"), head(x)),
      cons(
        [sym("e"), nth(1n, x), env],
        xaRefWrClauseItems(tail(tail(x)), env, al_equal(hs, "match"), null)
      )
    );
  } else if (al_equal(hs, "recv-match")) {
    return cons(cons(sym("r"), head(x)), xaRefWrClauseItems(tail(x), env, true, null));
  } else if (al_equal(hs, "cond")) {
    return cons(cons(sym("r"), head(x)), xaRefWrCondItems(tail(x), env, null));
  } else if ((al_truthy(xaStrIn(hs, "for", "dolist", "dotimes", "do")) && pairp(tail(x)))) {
    const benv = xaRefWrEnvShadow([nth(1n, x)], env);
    return cons(
      cons(sym("r"), head(x)),
      cons(cons(sym("r"), nth(1n, x)), xaRefWrItems(tail(tail(x)), benv, null))
    );
  } else {
    return xaRefWrItems(x, env, null);
  }
}

/**
 * Wraps a written element `expr` in the `__xa_contract_check` marker testing it against `etype` (lowered to an
 * active check under `--check-contracts`, to `expr` itself otherwise); unchanged when `etype` is unrefined.
 */
export function xaRefWrWrap(expr: unknown, etype: unknown, cx: unknown, hs: unknown, nm: unknown): unknown {
  const p = (
    (etype === null)
      ? null
      : xaRefTypePred(etype, xaRefWrVar(), nth(0n, cx), nth(1n, cx), nth(2n, cx), nth(3n, cx))
  );
  if ((p === null)) {
    return expr;
  } else {
    return [
      sym("__xa_contract_check"),
      expr,
      xaRefWrVar(),
      tail(p),
      ("Contract violation: " + (hs + (" element written into " + (al_str(nm) + " failed refinement check"))))
    ];
  }
}

/**
 * Rewrites one rebuilt write `(vec-set c i v)`, `(put c k v)`, `(map-put m k v)`, `(pvec-set c i v)`,
 * `(pvec-push c v)` or `(map-merge m other)`, also called through `(funcall vec-set ...)`, whose container is a
 * binder in scope with a refined-element container type, so the written key and element are checked; every other
 * node is returned unchanged. A write through any other receiver expression is checked at the next refined boundary.
 */
export function xaRefWrFix(node: unknown, env: unknown, cx: unknown): unknown {
  const hs = ((pairp(node) && symbolp(head(node))) ? xaRefLow(head(node)) : "");
  if ((al_equal(hs, "funcall") &&
    pairp(tail(node)) &&
    symbolp(nth(1n, node)) &&
    (!(nth(1n, node) === null)) &&
    (xaSbGetVal("funcall", env) === null))) {
    return cons(head(node), xaRefWrFixDirect(tail(node), env, cx));
  } else {
    return xaRefWrFixDirect(node, env, cx);
  }
}

/**
 * `xa-ref-wr-fix` of a direct call node (also the callee-and-arguments tail of `(funcall vec-set ...)`): the
 * container is a refined binder in scope, named directly or through `progn` (and an untyped `let` alias of one,
 * see `xa-ref-wr-let-bnd`). `(map-merge m other)` into a refined map checks every key and value of `other`.
 */
export function xaRefWrFixDirect(node: unknown, env: unknown, cx: unknown): unknown {
  const hs = ((pairp(node) && symbolp(head(node))) ? xaRefLow(head(node)) : "");
  const n = (
    al_truthy(xaStrIn(hs, "vec-set", "put", "map-put", "pvec-set", "pvec-push", "map-merge"))
      ? xaListLen(node)
      : 0n
  );
  const c = ((n > 2n) ? nth(1n, node) : null);
  const rc = xaRefWrRecv(c);
  const ty = (
    (symbolp(rc) && (!(rc === null)) && (xaSbGetVal(hs, env) === null))
      ? xaSbGetVal(xaRefLow(rc), env)
      : null
  );
  const parts = (((ty === null) || al_equal(ty, " ?sh")) ? null : xaRefWrParts(ty, nth(0n, cx), nth(1n, cx)));
  const kind = ((parts === null) ? "" : nth(0n, parts));
  if ((al_equal(n, 4n) && al_equal(kind, "vec") && al_truthy(xaStrIn(hs, "vec-set", "put")))) {
    return [head(node), c, nth(2n, node), xaRefWrWrap(nth(3n, node), nth(2n, parts), cx, hs, rc)];
  } else if ((al_equal(n, 4n) && al_equal(kind, "map") && al_truthy(xaStrIn(hs, "put", "map-put")))) {
    return [
      head(node),
      c,
      xaRefWrWrap(nth(2n, node), nth(1n, parts), cx, hs, rc),
      xaRefWrWrap(nth(3n, node), nth(2n, parts), cx, hs, rc)
    ];
  } else if ((al_equal(n, 4n) && al_equal(kind, "pvec") && al_equal(hs, "pvec-set"))) {
    return [head(node), c, nth(2n, node), xaRefWrWrap(nth(3n, node), nth(2n, parts), cx, hs, rc)];
  } else if ((al_equal(n, 3n) && al_equal(kind, "pvec") && al_equal(hs, "pvec-push"))) {
    return [head(node), c, xaRefWrWrap(nth(2n, node), nth(2n, parts), cx, hs, rc)];
  } else if ((al_equal(n, 3n) && al_equal(kind, "map") && al_equal(hs, "map-merge"))) {
    return [head(node), c, xaRefWrWrapAll(nth(2n, node), parts, cx, hs, rc)];
  } else {
    return node;
  }
}

/** Wraps a whole merged-in map `expr` in a `__xa_contract_check` of the refined map's all-entries predicate. */
export function xaRefWrWrapAll(expr: unknown, parts: unknown, cx: unknown, hs: unknown, nm: unknown): unknown {
  const p = xaRefCtrPred(parts, xaRefWrVar(), nth(0n, cx), nth(1n, cx), nth(2n, cx), nth(3n, cx));
  if ((p === null)) {
    return expr;
  } else {
    return [
      sym("__xa_contract_check"),
      expr,
      xaRefWrVar(),
      p,
      ("Contract violation: " + (hs + (" entries merged into " + (al_str(nm) + " failed refinement check"))))
    ];
  }
}

/**
 * Starts walking expression `x` under scope `env`: a leaf or quoted datum is a finished value, a pair pushes a
 * node frame `(n items acc env tail)` holding its rebuild plan.
 */
export function xaRefWrEval(x: unknown, env: unknown, cx: unknown, kstk: unknown): unknown {
  if ((pairp(x) === null)) {
    return xaRefWrCont(x, cx, kstk);
  } else if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
    return xaRefWrCont(x, cx, kstk);
  } else {
    return xaRefWrStep(cx, cons([sym("n"), xaRefWrPlan(x, env), null, env, null], kstk));
  }
}

/**
 * Advances the top frame by one plan item; a finished node frame is rebuilt and passed through
 * `xa-ref-wr-fix`, a finished nested list frame is rebuilt as is.
 */
export function xaRefWrStep(cx: unknown, kstk: unknown): unknown {
  const fr = head(kstk);
  const items = nth(1n, fr);
  const acc = nth(2n, fr);
  const rem = tail(kstk);
  if ((items === null)) {
    const v = xaRevPrepend(acc, nth(4n, fr));
    return xaRefWrCont((al_eq(head(fr), sym("n")) ? xaRefWrFix(v, nth(3n, fr), cx) : v), cx, rem);
  } else {
    const it = head(items);
    const nfr = [head(fr), tail(items), acc, nth(3n, fr), nth(4n, fr)];
    if (al_eq(head(it), sym("r"))) {
      return xaRefWrStep(cx, cons([head(fr), tail(items), cons(tail(it), acc), nth(3n, fr), nth(4n, fr)], rem));
    } else if (al_eq(head(it), sym("tail"))) {
      return xaRefWrStep(cx, cons([head(fr), tail(items), acc, nth(3n, fr), tail(it)], rem));
    } else if (al_eq(head(it), sym("s"))) {
      return xaRefWrStep(cx, cons([sym("s"), nth(1n, it), null, null, null], cons(nfr, rem)));
    } else {
      return xaRefWrEval(nth(1n, it), nth(2n, it), cx, cons(nfr, rem));
    }
  }
}

/** Hands a finished value to the frame below it (or returns it when the stack is empty). */
export function xaRefWrCont(v: unknown, cx: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return v;
  } else {
    const fr = head(kstk);
    return xaRefWrStep(cx, cons([head(fr), nth(1n, fr), cons(v, nth(2n, fr)), nth(3n, fr), nth(4n, fr)], tail(kstk)));
  }
}

/** True when a definition's parameters declare a container type, the cheap gate for the write-check walk. */
export function xaRefWrAnyCtrP(ps: unknown, rtab: unknown, tnames: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) &&
    pairp(tail(head(ps))) &&
    (!(xaRefWrParts(nth(1n, head(ps)), rtab, tnames) === null)))) {
    return true;
  } else {
    return xaRefWrAnyCtrP(tail(ps), rtab, tnames);
  }
}

/**
 * True when a body mentions a lambda or typed binder that may declare a container (a cheap textual gate: any
 * `lambda`, `let`, `let*`, `par-let`, `bind` or `mv-let` head outside quoted data).
 */
export function xaRefWrBindersP(stk: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 200000n))) {
    return al_bool((n > 200000n));
  } else if (pairp(head(stk))) {
    const x = head(stk);
    if ((symbolp(head(x)) && al_truthy(xaStrIn(xaRefLow(head(x)), "quote", "quasiquote")))) {
      return xaRefWrBindersP(tail(stk), (n + 1n));
    } else if ((symbolp(head(x)) &&
      al_truthy(xaStrIn(xaRefLow(head(x)), "lambda", "let", "let*", "par-let", "bind", "mv-let")))) {
      return true;
    } else {
      return xaRefWrBindersP(cons(head(x), cons(tail(x), tail(stk))), (n + 1n));
    }
  } else {
    return xaRefWrBindersP(tail(stk), (n + 1n));
  }
}

/** Write-check walk of one definition body (a list of forms) under the scope of its raw parameter list `ps`. */
export function xaRefWrBody(body: unknown, ps: unknown, rtab: unknown, tnames: unknown, tpset: unknown, ctx: unknown): unknown {
  if (((xaRefWrAnyCtrP(ps, rtab, tnames) === null) && (xaRefWrBindersP([body], 0n) === null))) {
    return body;
  } else {
    return xaRefWrEval(body, xaRefWrEnvAdds(null, ps, null), [rtab, tnames, tpset, ctx], null);
  }
}

/** Node budget of one serialized refinement mark, so a hostile interface record cannot make validation loop. */
export function xaRefMarkLim(): unknown {
  return 4096n;
}

/** True when the worklist `stk` holds no symbol in the reserved `__xa_` namespace and fits the node budget. */
export function xaRefMarkCleanP(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else if ((n > xaRefMarkLim())) {
    return null;
  } else if (pairp(head(stk))) {
    return xaRefMarkCleanP(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1n));
  } else if ((symbolp(head(stk)) &&
    (!(head(stk) === null)) &&
    al_truthy(xaRefPrefixP(xaRefLow(head(stk)), "__xa_")))) {
    return null;
  } else {
    return xaRefMarkCleanP(tail(stk), (n + 1n));
  }
}

/** Fails closed on a malformed refinement mark of foreign alias `nm`. */
export function xaRefMarkErr(nm: unknown): unknown {
  throw new Error(("Type error: malformed refinement predicate in __xa_type_meta record for " + nm));
}

/**
 * Validates one serialized chain level `(binder pred ...)` of foreign alias `nm` exactly as a local refined alias
 * is validated (binder shape, predicate grammar, free variables, and the frontend's internal-op scan).
 */
export function xaRefChkLevel(lv: unknown, nm: unknown): unknown {
  if (((
    pairp(lv)
      ? (
        al_truthy(xaProperListP(lv))
          ? (
            (xaListLen(lv) >= 2n)
              ? (al_truthy(xaRefBinderSymP(head(lv))) ? xaRefPredsShapeP(tail(lv)) : null)
              : null
          )
          : null
      )
      : null
  ) === null)) {
    return xaRefMarkErr(nm);
  } else {
    const _fv = xaRefFvChkPreds(tail(lv), head(lv), ("type " + nm));
    const _fe = xaFeScanFormsOpts(tail(lv), null);
    return true;
  }
}

/** Validates every chain level of a `(refine lv ...)` mark. */
export function xaRefChkLevels(lvs: unknown, nm: unknown): unknown {
  if ((lvs === null)) {
    return true;
  } else if ((pairp(lvs) === null)) {
    return xaRefMarkErr(nm);
  } else {
    const _l = xaRefChkLevel(head(lvs), nm);
    return xaRefChkLevels(tail(lvs), nm);
  }
}

/**
 * Validates slot 5 of a foreign `__xa_type_meta`: `(refine lv ...)` (a refined alias with its base-first chain
 * levels) or `(ctr T)` (a container alias whose raw target carries element refinements); returns the mark.
 */
export function xaRefChkMark(nm: unknown, mark: unknown): unknown {
  if (((
    pairp(mark)
      ? (
        al_truthy(xaProperListP(mark))
          ? (pairp(tail(mark)) ? xaRefMarkCleanP([mark], 0n) : null)
          : null
      )
      : null
  ) === null)) {
    return xaRefMarkErr(nm);
  } else if ((symbolp(head(mark)) && al_equal(xaRefLow(head(mark)), "refine"))) {
    const _c = xaRefChkLevels(tail(mark), nm);
    return mark;
  } else if ((symbolp(head(mark)) &&
    al_equal(xaRefLow(head(mark)), "ctr") &&
    (tail(tail(mark)) === null) &&
    al_truthy(xaRefMarkTopTypeP(nth(1n, mark))))) {
    const _t = xaRefChkTypeMark([nth(1n, mark)], nm, 0n);
    return mark;
  } else {
    return xaRefMarkErr(nm);
  }
}

/** True for the top of a `(ctr T)` mark: a container, a nullable `(? container)` or `(? Name)`, or a record form. */
export function xaRefMarkTopTypeP(x: unknown): unknown {
  const uw = xaRefUnwrapOpt(x, 0n);
  const t0 = head(uw);
  return al_or(
    xaRecTypeP(t0),
    () => (
      (
        al_bool((tail(uw) > 0n)) &&
        (symbolp(t0) && (al_bool((!(t0 === null))) && al_bool((!(al_eq(t0, true))))))
      ) ||
      (
        al_bool((!(xaRefCtrParts(t0, null) === null))) &&
        al_bool((!(al_equal(head(xaRefCtrParts(t0, null)), "uniq"))))
      )
    )
  );
}

/**
 * Validates every type node of a `(ctr T)` mark: names, length indices, containers (never unique), `(? T)`,
 * record forms and inline refinement specs, each spec's predicates checked like a `(refine ...)` level.
 */
export function xaRefChkTypeMark(stk: unknown, nm: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((n > xaRefMarkLim())) {
      return xaRefMarkErr(nm);
    } else if ((symbolp(x) || al_truthy(xaRefLenIdxP(x)))) {
      return xaRefChkTypeMark(rem, nm, (n + 1n));
    } else if (((pairp(x) ? xaProperListP(x) : null) === null)) {
      return xaRefMarkErr(nm);
    } else if ((!(xaRefCtrParts(x, null) === null))) {
      if (al_equal(head(xaRefCtrParts(x, null)), "uniq")) {
        return xaRefMarkErr(nm);
      } else {
        return xaRefChkTypeMark(xaAppendFast(tail(x), rem), nm, (n + 1n));
      }
    } else if ((al_equal(xaListLen(x), 2n) && al_truthy(xaRecSymIsP(head(x), "?")))) {
      return xaRefChkTypeMark(cons(nth(1n, x), rem), nm, (n + 1n));
    } else if (al_truthy(xaRecTypeP(x))) {
      return xaRefChkTypeMark(xaRecRefScanItems(tail(x), rem), nm, (n + 1n));
    } else if (al_equal(xaRefSpecKind(x, null, null), 2n)) {
      const _l = xaRefChkLevel(cons(nth(1n, x), tail(tail(x))), nm);
      return xaRefChkTypeMark(cons(head(x), rem), nm, (n + 1n));
    } else {
      return xaRefMarkErr(nm);
    }
  }
}

/**
 * Shallow shape of a slot-5 refinement mark, the interface-reader check (`xa-ta-valid-meta-p`); the full
 * validation runs when a unit's refinement pass seeds itself from the record (`xa-ref-chk-mark`).
 */
export function xaRefMarkShapeP(mark: unknown): unknown {
  return (
    pairp(mark)
      ? (
        al_truthy(xaProperListP(mark))
          ? (
            symbolp(head(mark))
              ? (pairp(tail(mark)) ? xaStrIn(xaRefLow(head(mark)), "refine", "ctr") : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Raw foreign alias tables `(alias-table . container-table)` read from the sibling interface metas `ifm`: every
 * `__xa_type_meta` maps to `(own-levels . target)` (own levels from a validated `(refine ...)` mark, else nil), and a
 * validated `(ctr T)` mark maps the alias to its raw container target.
 */
export function xaRefForeignRaw(ifm: unknown, at: unknown, ct: unknown): unknown {
  if ((pairp(ifm) === null)) {
    return cons(at, ct);
  } else {
    const m = head(ifm);
    if ((pairp(m) &&
      symbolp(head(m)) &&
      al_equal(xaRefLow(head(m)), "__xa_type_meta") &&
      al_truthy(xaProperListP(m)) &&
      (xaListLen(m) >= 5n) &&
      stringp(nth(1n, m)))) {
      const nm = stringDowncase(nth(1n, m));
      const mark = ((al_equal(xaListLen(m), 6n) && pairp(nth(5n, m))) ? xaRefChkMark(nm, nth(5n, m)) : null);
      const refp = (al_bool((!(mark === null))) && al_equal(xaRefLow(head(mark)), "refine"));
      const at1 = xaAvlPut(nm, cons((al_truthy(refp) ? tail(mark) : null), nth(4n, m)), at);
      const ctgt = (al_truthy(refp) ? null : ((!(mark === null)) ? nth(1n, mark) : xaRefPlainCtrTarget(nth(4n, m))));
      return xaRefForeignRaw(tail(ifm), at1, ((ctgt === null) ? ct : xaAvlPut(nm, ctgt, ct)));
    } else {
      return xaRefForeignRaw(tail(ifm), at, ct);
    }
  }
}

/**
 * Container-alias table target an UNMARKED foreign alias contributes: its target when it is an alias name, a
 * nullable, container or record form carrying no inline refinement spec (an interface written before a sibling's
 * refined element alias was known keeps that name, so the importer still resolves it); else nil.
 */
export function xaRefPlainCtrTarget(tgt: unknown): unknown {
  if ((symbolp(tgt) && (!(tgt === null)) && (!(al_eq(tgt, true))))) {
    return tgt;
  } else if (((xaRefMarkTopTypeP(tgt) === null) ||
    al_truthy(xaRefCtrScanP(tgt)) ||
    al_truthy(xaRecRefScanP(tgt)))) {
    return null;
  } else if ((xaRefMarkCleanP([tgt], 0n) === null)) {
    return null;
  } else {
    return tgt;
  }
}

/**
 * Base-first refinement levels of foreign alias `nm`: its own serialized levels after those of the foreign alias
 * its target names, followed through plain and refined foreign aliases alike (an interface written before its
 * siblings were known keeps a chained base unexpanded); a cycle stops the walk for the alias validator to reject.
 */
export function xaRefForeignResolve(nm: unknown, at: unknown, seen: unknown, acc: unknown): unknown {
  const e = xaSbGetVal(nm, at);
  if (((e === null) || (!(xaSbHasP(nm, seen) === null)))) {
    return acc;
  } else {
    const acc1 = xaAppendFast(head(e), acc);
    const tg = tail(e);
    if ((symbolp(tg) && (!(tg === null)))) {
      return xaRefForeignResolve(xaRefLow(tg), at, xaAvlPut(nm, true, seen), acc1);
    } else {
      return acc1;
    }
  }
}

/** Resolved foreign levels table over every name of the raw alias table, keeping the refined ones. */
export function xaRefForeignLevels(names: unknown, at: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const lvs = xaRefForeignResolve(head(names), at, null, null);
    return xaRefForeignLevels(tail(names), at, ((lvs === null) ? acc : xaAvlPut(head(names), lvs, acc)));
  }
}

/**
 * Foreign refinement tables `(levels-table . container-table)` seeded from the sibling interface metas `ifm`,
 * validating every serialized mark; nil tables when no sibling publishes a refinement.
 */
export function xaRefForeignTabs(ifm: unknown, lt: unknown, ct: unknown): unknown {
  const raw = xaRefForeignRaw(ifm, null, ct);
  const at = head(raw);
  return cons(((at === null) ? lt : xaRefForeignLevels(xaAvlKeysStk([at], null), at, lt)), tail(raw));
}

/** Copies every foreign alias's levels into the resolved table unless the unit resolved that name itself. */
export function xaRefAddForeign(names: unknown, lt: unknown, rtab: unknown): unknown {
  if ((names === null)) {
    return rtab;
  } else {
    return xaRefAddForeign(tail(names), lt, (
      (xaSbHasP(head(names), rtab) === null)
        ? xaAvlPut(head(names), xaSbGetVal(head(names), lt), rtab)
        : rtab
    ));
  }
}

/** Foreign container-alias table entries (every non-record target of the foreign table `ct`). */
export function xaRefForeignCtrAliases(ct: unknown, tnames: unknown): unknown {
  return xaRefForeignSplit(xaAvlKeysStk([ct], null), ct, null, tnames, null);
}

/** Record alias table seeded with the record-form targets of the foreign table `ct`. */
export function xaRefForeignRecAliases(ct: unknown, ratab: unknown): unknown {
  return xaRefForeignSplit(xaAvlKeysStk([ct], null), ct, true, null, ratab);
}

/**
 * Worker of the two foreign splits: copies the record-form targets when `rec-p`, every other accepted target
 * otherwise, keeping an entry the unit already declares.
 */
export function xaRefForeignSplit(names: unknown, ct: unknown, recP: unknown, tnames: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const tg = xaSbGetVal(head(names), ct);
    const isrec = xaRecTypeP(tg);
    const take = (
      (xaSbHasP(head(names), acc) === null)
        ? (al_truthy(recP) ? isrec : ((isrec === null) ? xaRefTaliasTargetP(tg, tnames) : null))
        : null
    );
    return xaRefForeignSplit(tail(names), ct, recP, tnames, (al_truthy(take) ? xaAvlPut(head(names), tg, acc) : acc));
  }
}

/**
 * Builds `(rtab tnames)` for a unit seeded with the foreign tables `ft`: local refined aliases (a local alias whose
 * chain reaches a foreign refined alias inherits its levels), foreign refined aliases, record aliases, and local
 * plus foreign container aliases.
 */
export function xaRefBuildTabs(forms: unknown, ft: unknown): unknown {
  const tnames = xaRefCollectTnames(forms, null);
  const col = xaRefCollectRefs(forms, tnames, null, null, null);
  const lt = head(ft);
  const tab = ((lt === null) ? nth(0n, col) : xaAvlPut(" ?foreign", lt, nth(0n, col)));
  const rtab00 = xaRefResolveAll(nth(2n, col), tab, nth(1n, col), null);
  const rtab0 = ((lt === null) ? rtab00 : xaRefAddForeign(xaAvlKeysStk([lt], null), lt, rtab00));
  const ratab = xaRefForeignRecAliases(tail(ft), xaRecCollectAliases(forms, null));
  const ctab0 = xaRefCollectCtrAliases(forms, tnames, xaRefForeignCtrAliases(tail(ft), tnames));
  const ctab = ((ctab0 === null) ? null : xaRefCtrPrune(xaAvlKeysStk([ctab0], null), ctab0, null));
  const rtab1 = ((ratab === null) ? rtab0 : xaAvlPut(" ?recalias", ratab, rtab0));
  const rtab = ((ctab === null) ? rtab1 : xaAvlPut(" ?ctralias", ctab, rtab1));
  const _self = xaRefChkNoSelf(nth(2n, col), rtab);
  const _tfv = xaRefFvChkTypeForms(forms, tnames);
  return [rtab, tnames];
}

/**
 * Runs the free-variable check over the inline refinement specs nested inside every compound `(type Name T)` target
 * (container elements, `(? ...)`, record fields): an alias is expanded at every use site, so such a predicate may
 * name only its own binder and functions, exactly like a top-level refined alias.
 */
export function xaRefFvChkTypeForms(forms: unknown, tnames: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(xaRefLow(head(head(forms))), "type") &&
    al_truthy(xaProperListP(head(forms))) &&
    al_equal(xaListLen(head(forms)), 3n) &&
    pairp(nth(2n, head(forms))) &&
    (!(al_equal(xaRefSpecKind(nth(2n, head(forms)), tnames, null), 2n))))) {
    const _c = xaRefFvChkType([nth(2n, head(forms))], tnames, ("type " + al_str(nth(1n, head(forms)))), 0n);
    return xaRefFvChkTypeForms(tail(forms), tnames);
  } else {
    return xaRefFvChkTypeForms(tail(forms), tnames);
  }
}

/** Worklist worker of `xa-ref-fv-chk-type-forms` over one target's type nodes, bounded by a node budget. */
export function xaRefFvChkType(stk: unknown, tnames: unknown, ctx: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 4096n))) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (((pairp(x) ? xaProperListP(x) : null) === null)) {
      return xaRefFvChkType(rem, tnames, ctx, (n + 1n));
    } else if ((!(xaRefCtrParts(x, tnames) === null))) {
      return xaRefFvChkType(xaAppendFast(tail(x), rem), tnames, ctx, (n + 1n));
    } else if ((al_equal(xaListLen(x), 2n) && al_truthy(xaRecSymIsP(head(x), "?")))) {
      return xaRefFvChkType(cons(nth(1n, x), rem), tnames, ctx, (n + 1n));
    } else if (al_truthy(xaRecTypeP(x))) {
      return xaRefFvChkType(xaRecRefScanItems(tail(x), rem), tnames, ctx, (n + 1n));
    } else if (al_equal(xaRefSpecKind(x, tnames, null), 2n)) {
      const _f = xaRefFvChkPreds(tail(tail(x)), nth(1n, x), ctx);
      return xaRefFvChkType(rem, tnames, ctx, (n + 1n));
    } else {
      return xaRefFvChkType(rem, tnames, ctx, (n + 1n));
    }
  }
}

/**
 * Slot-5 mark the unit publishes for its own alias `nm`: `(refine lv ...)` when it resolves to refinement levels
 * (refined, chained, or a plain alias of a refined one), `(ctr T)` with `T` the raw container (or `(? container)`)
 * a container-alias chain ends at, or the raw record form of a record alias, when it carries a refinement; else nil.
 */
export function xaRefOwnMark(nm: unknown, rtab: unknown, tnames: unknown): unknown {
  const lvs = xaSbGetVal(nm, rtab);
  const ctgt = xaSbGetVal(nm, xaSbGetVal(" ?ctralias", rtab));
  const cfin = ((ctgt === null) ? null : xaRefCtrFinalForm(ctgt, rtab));
  const rtgt = xaRecRefineTarget(stringToSymbol(nm), xaSbGetVal(" ?recalias", rtab));
  if ((!(lvs === null))) {
    return cons(sym("refine"), lvs);
  } else if (((!(cfin === null)) &&
    (!(al_equal(head(xaRefCtrParts(head(xaRefUnwrapOpt(cfin, 0n)), tnames)), "uniq"))) &&
    (!(xaRefTypePred(cfin, sym("__xa_re"), rtab, tnames, null, ("type " + nm)) === null)))) {
    return [sym("ctr"), cfin];
  } else if (((!(rtgt === null)) &&
    (!(xaRecRefinePred(
      rtgt,
      sym("__xa_re"),
      rtab,
      tnames,
      null,
      ("type " + nm),
      xaSbGetVal(" ?recalias", rtab)
    ) === null)))) {
    return [sym("ctr"), rtgt];
  } else {
    return null;
  }
}

/**
 * Raw form a container-alias chain ends at, keeping one `(? ...)` wrapper when any link is nullable: the container
 * form, `(? container)` or `(? Name)` (a nullable refined alias) a `(ctr T)` mark publishes, or nil otherwise.
 */
export function xaRefCtrFinalForm(tgt: unknown, rtab: unknown): unknown {
  const fin = xaRefCtabFinal(tgt, rtab, 0n);
  const opt = xaRefCtabOptP(tgt, rtab, 0n);
  if ((al_truthy(opt) && symbolp(fin) && (!(fin === null)))) {
    return [sym("?"), fin];
  } else if ((xaRefCtrParts(fin, null) === null)) {
    return null;
  } else if (al_truthy(opt)) {
    return [sym("?"), fin];
  } else {
    return fin;
  }
}

/** True when some link of a container-alias chain from `t0` is a nullable `(? ...)`. */
export function xaRefCtabOptP(t0: unknown, rtab: unknown, n: unknown): unknown {
  if ((n > 32n)) {
    return null;
  } else if ((tail(xaRefUnwrapOpt(t0, 0n)) > 0n)) {
    return true;
  } else if ((symbolp(t0) && (!(t0 === null)))) {
    const tgt = xaSbGetVal(xaRefLow(t0), xaSbGetVal(" ?ctralias", rtab));
    if ((tgt === null)) {
      return null;
    } else {
      return xaRefCtabOptP(tgt, rtab, (n + 1n));
    }
  } else {
    return null;
  }
}

/**
 * Marks of the unit's own `(type Name ...)` aliases as a table name -> mark, read from the RAW forms (the
 * desugaring rewrites refined aliases into plain ones) under the foreign tables of `ifm`.
 */
export function xaRefExportMarks(forms0: unknown, ifm: unknown): unknown {
  const ft = xaRefForeignTabs(ifm, null, null);
  if (((head(ft) === null) &&
    (tail(ft) === null) &&
    (xaRefNeedsTopP(forms0) === null) &&
    (xaRefCollectCtrAliases(forms0, null, null) === null))) {
    return null;
  } else {
    const bt = xaRefBuildTabs(forms0, ft);
    return xaRefExportLoop(forms0, nth(0n, bt), nth(1n, bt), null);
  }
}

/** Worker of `xa-ref-export-marks`. */
export function xaRefExportLoop(forms: unknown, rtab: unknown, tnames: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(xaRefLow(head(f)), "type") &&
      al_truthy(xaProperListP(f)) &&
      al_equal(xaListLen(f), 3n))) {
      const nm = stringDowncase(nth(0n, xaParseTypeHdr(nth(1n, f), "Type error")));
      const mk = xaRefOwnMark(nm, rtab, tnames);
      return xaRefExportLoop(tail(forms), rtab, tnames, ((mk === null) ? acc : xaAvlPut(nm, mk, acc)));
    } else {
      return xaRefExportLoop(tail(forms), rtab, tnames, acc);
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
 * returning `(params . guards)`. The reserved element binder of a generated element-check lambda is kept as is:
 * its predicate is the lambda's whole body already.
 */
export function xaRefLamParams(ps: unknown, rtab: unknown, tnames: unknown, pacc: unknown, gacc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(pacc), reverse(gacc));
  } else if ((pairp(ps) === null)) {
    return cons(xaRevPrepend(pacc, ps), reverse(gacc));
  } else if ((pairp(head(ps)) && al_eq(head(head(ps)), xaRefElVar()))) {
    return xaRefLamParams(tail(ps), rtab, tnames, cons(head(ps), pacc), gacc);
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
 * reads, it accepts the two-element `(T pred)` form a `def` return already accepts (`T` a refined alias, a
 * container alias or a refined container), so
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
          ? (al_equal(xaListLen(rawret), 2n) && al_bool((!(head(rawret) === null))))
          : null
      )
      : null
  ) === null)) {
    return null;
  } else {
    const r2 = xaRefTypePred(head(rawret), sym("__xa_lrr"), rtab, tnames, null, "lambda");
    if ((r2 === null)) {
      return null;
    } else {
      return cons(head(r2), xaRefConj(tail(r2), xaRefBindPred(nth(1n, rawret), sym("result"), sym("__xa_lrr"))));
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
 * True when `ty` could be a refinement spec `(Base b pred ...)` (never false-negative: matches every form for which
 * `xa-ref-spec-kind` returns 1 or 2, while rejecting plain compound types like `(map K V)`, `(pair A B)` and `(fn ...)`).
 */
export function xaRefSpecMaybeP(ty: unknown): unknown {
  return (
    pairp(ty)
      ? (
        al_truthy(xaProperListP(ty))
          ? (
            (xaListLen(ty) >= 3n)
              ? (
                symbolp(head(ty))
                  ? (
                    (!(head(ty) === null))
                      ? (
                        al_truthy((() => {
                          const s = xaRefLow(head(ty));
                          return (
                            al_bool((al_len(s) > 0n)) &&
                            (al_bool((!(al_equal(al_at(s, 0n), 33n)))) && al_bool((xaRefParamHeadP(s) === null)))
                          );
                        })())
                          ? xaRefPredsShapeP(tail(tail(ty)))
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
 * Explicit-stack check: true when any type on `stk` may hold an inline refinement spec (directly, inside `values`,
 * `?`, `or`, a record field or a container element). Conservatively returns `t` if the node budget is exceeded.
 */
export function xaRefTyRefinedLoop(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > 4096n)) {
    return true;
  } else {
    const ty = head(stk);
    const rem = tail(stk);
    if ((!(pairp(ty) && al_truthy(xaProperListP(ty))))) {
      return xaRefTyRefinedLoop(rem, (n + 1n));
    } else if (al_truthy(xaRefSpecMaybeP(ty))) {
      return true;
    } else if ((symbolp(head(ty)) && al_truthy(xaStrIn(xaRefLow(head(ty)), "values", "or", "?")))) {
      return xaRefTyRefinedLoop(xaAppendFast(tail(ty), rem), (n + 1n));
    } else if ((al_truthy(xaRecRefScanP(ty)) || al_truthy(xaRefCtrScanP(ty)))) {
      return true;
    } else {
      return xaRefTyRefinedLoop(rem, (n + 1n));
    }
  }
}

/** True when raw type `ty` may hold an inline refinement spec at any depth. */
export function xaRefTyRefinedP(ty: unknown): unknown {
  return (pairp(ty) ? xaRefTyRefinedLoop([ty], 0n) : null);
}

/**
 * True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
 * without refined aliases still need the pass.
 */
export function xaRefBindersRefinedP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && al_truthy(xaRefTyRefinedP(nth(1n, head(ps)))))) {
    return true;
  } else {
    return xaRefBindersRefinedP(tail(ps));
  }
}

/**
 * True when a `lambda` parameter list carries refinement syntax: a nested inline spec on a binder type or an
 * inline predicate written directly on the binder (`(x Port (> x 1023))`, `(x i64 strict)`).
 */
export function xaRefLamBindersNeedP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) &&
    al_truthy(xaProperListP(head(ps))) &&
    al_equal(xaListLen(head(ps)), 3n) &&
    symbolp(head(head(ps))))) {
    return true;
  } else if (al_truthy(xaRefBindersRefinedP([head(ps)]))) {
    return true;
  } else {
    return xaRefLamBindersNeedP(tail(ps));
  }
}

/**
 * Shape view of a `lambda` parameter list for the pre-macro check: an inline predicate written directly on a
 * binder (`(x T pred)`) is dropped so the binder is checked like `(x T)`; the refinement pass rewrites the
 * predicate into the lambda's always-on entry check later. Every other entry, and an improper tail, is kept.
 */
export function xaRefLamStripPreds(ps: unknown): unknown {
  return xaRefLamStripLoop(ps, null);
}

/** Worker of `xa-ref-lam-strip-preds`. */
export function xaRefLamStripLoop(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaRevPrepend(acc, ps);
  } else if ((pairp(head(ps)) &&
    al_truthy(xaProperListP(head(ps))) &&
    al_equal(xaListLen(head(ps)), 3n) &&
    symbolp(head(head(ps))))) {
    return xaRefLamStripLoop(tail(ps), cons([head(head(ps)), nth(1n, head(ps))], acc));
  } else {
    return xaRefLamStripLoop(tail(ps), cons(head(ps), acc));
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
  return (al_truthy(nth(0n, sig)) ? xaRefTyRefinedP(nth(1n, sig)) : null);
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
        al_truthy(xaRefTyRefinedP(nth(2n, f))))) {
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
 * True when a `let` / `let*` / `par-let` binding list has a typed binder `((x T) init)` whose type nests an inline
 * refinement spec (directly, in a record field or in a container element).
 */
export function xaRefLetBndsRefinedP(bs: unknown): unknown {
  if ((pairp(bs) === null)) {
    return null;
  } else if ((pairp(head(bs)) &&
    al_truthy(xaProperListP(head(bs))) &&
    al_equal(xaListLen(head(bs)), 2n) &&
    pairp(head(head(bs))) &&
    symbolp(head(head(head(bs)))) &&
    al_truthy(xaRefBindersRefinedP([head(head(bs))])))) {
    return true;
  } else {
    return xaRefLetBndsRefinedP(tail(bs));
  }
}

/** True when string `s` contains an ASCII uppercase letter from index `i` onward. */
export function xaRefHasUpperP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return (al_bool((c >= 65n)) && al_bool((c <= 90n)));
  })())) {
    return true;
  } else {
    return xaRefHasUpperP(s, al_wrap((i + 1n)), n);
  }
}

/**
 * Classifies a form head symbol for `xa-ref-lam-refined-p` without allocating on common lowercase symbols:
 * 1 quote/quasiquote, 2 lambda, 3 let/let* /par-let, 4 bind/mv-let, 0 other.
 */
export function xaRefLamHeadKind(c: unknown): unknown {
  if (((c === null) || (!symbolp(c)))) {
    return 0n;
  } else if ((al_eq(c, sym("quote")) || al_eq(c, sym("quasiquote")))) {
    return 1n;
  } else if (al_eq(c, sym("lambda"))) {
    return 2n;
  } else if ((al_eq(c, sym("let")) || al_eq(c, sym("let*")) || al_eq(c, sym("par-let")))) {
    return 3n;
  } else if ((al_eq(c, sym("bind")) || al_eq(c, sym("mv-let")))) {
    return 4n;
  } else {
    const s = al_str(c);
    const n = al_len(s);
    if (((n >= 3n) && (n <= 10n) && al_truthy(xaRefHasUpperP(s, 0n, n)))) {
      const hs = stringDowncase(s);
      if (al_truthy(xaStrIn(hs, "quote", "quasiquote"))) {
        return 1n;
      } else if (al_equal(hs, "lambda")) {
        return 2n;
      } else if (al_truthy(xaStrIn(hs, "let", "let*", "par-let"))) {
        return 3n;
      } else if (al_truthy(xaStrIn(hs, "bind", "mv-let"))) {
        return 4n;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/**
 * Pushes every compound element (and improper pair tail) of list spine `xs` onto `rem`, never treating spine tails
 * as form heads.
 */
export function xaRefLamPushSpine(xs: unknown, rem: unknown): unknown {
  if ((xs === null)) {
    return rem;
  } else if ((!pairp(xs))) {
    return rem;
  } else if (pairp(head(xs))) {
    return xaRefLamPushSpine(tail(xs), cons(head(xs), rem));
  } else {
    return xaRefLamPushSpine(tail(xs), rem);
  }
}

/**
 * True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
 * return, or some typed `let` / `bind` binder carries one. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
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
    const hk = xaRefLamHeadKind(head(x));
    if ((hk === 1n)) {
      return xaRefLamRefinedP(rem);
    } else if (((hk === 2n) &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))) &&
      al_truthy(xaRefLamPlistP(nth(1n, x))) &&
      (al_truthy(xaRefLamBindersNeedP(nth(1n, x))) || al_truthy(xaRefRetRefinedP(tail(tail(x))))))) {
      return true;
    } else if (((hk === 3n) &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))) &&
      al_truthy(xaRefLetBndsRefinedP(nth(1n, x))))) {
      return true;
    } else if (((hk === 4n) &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))) &&
      pairp(tail(tail(tail(x)))) &&
      al_truthy(xaRefBindersRefinedP(nth(1n, x))))) {
      return true;
    } else {
      const rem1 = xaRefLamPushSpine(tail(x), rem);
      return xaRefLamRefinedP((pairp(head(x)) ? cons(head(x), rem1) : rem1));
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
  const wbody = xaRefWrBody(nth(4n, sig), nth(2n, f), rtab, tnames, tpset, ctx);
  const body = ((al_truthy(isvals) && (!(tail(vr) === null))) ? xaAppendFast(tail(vr), wbody) : (al_truthy(refined) ? cons([sym("ensures"), nth(1n, nr)], wbody) : wbody));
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
  return xaRefDesugarIf(forms, null);
}

/**
 * `xa-ref-desugar` seeded with the sibling interface metas `ifm`, so an alias refined in another compilation unit
 * keeps its predicate here; a unit with foreign refinement marks always runs the pass, which also validates them.
 */
export function xaRefDesugarIf(forms: unknown, ifm: unknown): unknown {
  const ft = xaRefForeignTabs(ifm, null, null);
  if (((head(ft) === null) && (tail(ft) === null) && (xaRefNeedsP(forms) === null))) {
    return forms;
  } else {
    const bt = xaRefBuildTabs(forms, ft);
    const top = xaRefRwTop(forms, nth(0n, bt), nth(1n, bt), null);
    return xaMpatRefMark(xaRefCtrAddHelpers(xaRefRwLams(top, nth(0n, bt), nth(1n, bt), null)), nth(0n, bt));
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

/** Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` or `__xa_contract_check` marker. */
export function xaRefHasAssertP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((pairp(head(stk)) === null)) {
    return xaRefHasAssertP(tail(stk));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    const hd = head(x);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("quasiquote")))) {
      return xaRefHasAssertP(rem);
    } else if ((al_eq(hd, sym("__xa_contract_assert")) || al_eq(hd, sym("__xa_contract_check")))) {
      return true;
    } else if ((symbolp(hd) && (!(hd === null)) && (xaRefLamHeadKind(hd) === 1n))) {
      return xaRefHasAssertP(rem);
    } else {
      const rem1 = xaRefLamPushSpine(tail(x), rem);
      return xaRefHasAssertP((pairp(hd) ? cons(hd, rem1) : rem1));
    }
  }
}

/**
 * Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
 * `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise, and
 * every `__xa_contract_check` write-check marker through `xa-ref-lower-check`.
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
      const out = ((symbolp(head(node)) &&
        al_equal(al_str(head(node)), "__xa_contract_assert") &&
        pairp(tail(node)) &&
        pairp(tail(tail(node)))) ? (
        al_truthy(checkP)
          ? [sym("if"), nth(1n, node), null, [sym("__xa_contract_fail"), nth(2n, node)]]
          : null
      ) : ((symbolp(head(node)) &&
        al_equal(al_str(head(node)), "__xa_contract_check") &&
        al_truthy(xaProperListP(node)) &&
        al_equal(xaListLen(node), 5n)) ? xaRefLowerCheck(node, checkP) : node));
      return xaRefLowerAssertCont(out, checkP, rem);
    }
  }
}

/**
 * Lowers one `(__xa_contract_check expr var pred msg)` write-check marker: under `--check-contracts` the value is
 * bound once to `var` and returned only when `pred` holds, otherwise the marker erases to `expr` itself.
 */
export function xaRefLowerCheck(node: unknown, checkP: unknown): unknown {
  if (al_truthy(checkP)) {
    return [
      sym("let"),
      [[nth(2n, node), nth(1n, node)]],
      [sym("if"), nth(3n, node), nth(2n, node), [sym("__xa_contract_fail"), nth(4n, node)]]
    ];
  } else {
    return nth(1n, node);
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

