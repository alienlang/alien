// [Alien pure view (ts) | 95 fns, 0 structs | 16 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

/** Lowercase method names of the `(trait ...)` forms in a module body, as an AVL set. */
export function xaModOwnTraitMethods(body: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return acc;
  } else {
    return xaModOwnTraitMethods(tail(body), (
      al_equal(xaMpmHead(head(body)), "trait")
        ? xaMpmPutSyms(xaModSpecHeads(xaListTailSafe(head(body), 2n), null, null), acc)
        : acc
    ));
  }
}

/**
 * Method names a trait body declares: a signature names itself by its head, a default method by the name after
 * `def`, while a `:super` keyword and the supertrait spec that follows it name no method at all.
 */
export function xaModSpecHeads(ms: unknown, skip: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else {
    const x = head(ms);
    const kw = (symbolp(x) ? ((!(x === null)) ? xaModKwNameP(al_str(x)) : null) : null);
    const nm = ((al_truthy(skip) || al_truthy(kw)) ? null : xaModTraitElemName(x));
    return xaModSpecHeads(tail(ms), kw, ((nm === null) ? acc : cons(nm, acc)));
  }
}

/** Method name of one trait body element, or nil when it declares none. */
export function xaModTraitElemName(x: unknown): unknown {
  if ((pairp(x) === null)) {
    return null;
  } else if ((symbolp(head(x)) === null)) {
    return null;
  } else if (al_truthy(xaStrIn(stringDowncase(al_str(head(x))), "def", "def-", "defun", "defun-local"))) {
    return xaDefHdrName(xaListNthSafe(x, 1n));
  } else if ((stringFind(al_str(head(x)), "/", 0n) >= 0n)) {
    return null;
  } else {
    return head(x);
  }
}

/** Whether a symbol name is a keyword (`:super`). */
export function xaModKwNameP(s: unknown): unknown {
  return (al_bool((al_len(s) > 1n)) && al_equal(al_sub(s, 0n, 1n), ":"));
}

/** Tail of `x` after `n` elements, or nil when the structure runs out (improper lists included). */
export function xaListTailSafe(x: unknown, n: unknown): unknown {
  if ((pairp(x) === null)) {
    return null;
  } else if ((n <= 0n)) {
    return x;
  } else {
    return xaListTailSafe(tail(x), (n - 1n));
  }
}

/** Element `n` of `x`, or nil when `x` is shorter or improper. */
export function xaListNthSafe(x: unknown, n: unknown): unknown {
  const tl = xaListTailSafe(x, n);
  if (pairp(tl)) {
    return head(tl);
  } else {
    return null;
  }
}

/** Adds the lowercase names a `let`-style binding list binds to `bnd`, typed binders `((name T) init)` included. */
export function xaModUsesBindNames(bs: unknown, bnd: unknown): unknown {
  if ((pairp(bs) === null)) {
    return bnd;
  } else {
    return xaModUsesBindNames(tail(bs), xaModUsesBindOne(xaModUsesBindName(head(bs)), bnd));
  }
}

/** The name one binding pair binds, plain `(name init)` or typed `((name T) init)`, or nil. */
export function xaModUsesBindName(b: unknown): unknown {
  if ((pairp(b) === null)) {
    return null;
  } else {
    const h = head(b);
    if ((symbolp(h) && (!(h === null)))) {
      return h;
    } else if ((pairp(h) && symbolp(head(h)) && (!(head(h) === null)))) {
      return head(h);
    } else {
      return null;
    }
  }
}

/** Adds one binder name to `bnd`. */
export function xaModUsesBindOne(nm: unknown, bnd: unknown): unknown {
  if ((nm === null)) {
    return bnd;
  } else {
    return xaAvlPut(stringDowncase(al_str(nm)), true, bnd);
  }
}

/** Adds every lowercase symbol of a parameter list or match pattern to `bnd`. */
export function xaModUsesPatNames(stk: unknown, bnd: unknown): unknown {
  if ((stk === null)) {
    return bnd;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((symbolp(x) && (!(x === null)))) {
      return xaModUsesPatNames(rem, xaAvlPut(stringDowncase(al_str(x)), true, bnd));
    } else if (pairp(x)) {
      return xaModUsesPatNames(cons(head(x), cons(tail(x), rem)), bnd);
    } else {
      return xaModUsesPatNames(rem, bnd);
    }
  }
}

/** Pushes each element of `xs` onto the call-head work stack under binder set `bnd`. */
export function xaModUsesPush(xs: unknown, bnd: unknown, stk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return stk;
  } else {
    return xaModUsesPush(tail(xs), bnd, cons(cons(head(xs), bnd), stk));
  }
}

/**
 * Pushes each clause body of a `match` (`patp`: under the pattern's variables, never its constructor head) or of a
 * `case` (its keys are data, and bind nothing).
 */
export function xaModUsesClauses(cs: unknown, bnd: unknown, patp: unknown, stk: unknown): unknown {
  if ((pairp(cs) === null)) {
    return stk;
  } else {
    return xaModUsesClauses(tail(cs), bnd, patp, (() => {
      const c = head(cs);
      if ((pairp(c) === null)) {
        return stk;
      } else {
        return xaModUsesPush(xaListTailSafe(c, 1n), (al_truthy(patp) ? xaModUsesPatNames(xaModPatVars(head(c)), bnd) : bnd), (al_truthy(patp) ? xaModUsesPush(xaMpatDfltExprs(head(c)), bnd, stk) : stk));
      }
    })());
  }
}

/** The variable positions of a match pattern: every element but a constructor head, which names a data variant. */
export function xaModPatVars(p: unknown): unknown {
  if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)))) {
    return xaListTailSafe(p, 1n);
  } else {
    return [p];
  }
}

/**
 * Lowercase names called in head position by the work stack's expressions, as an AVL set. Lexically bound names
 * (parameters, `let` / `bind` / `lambda` / `match` binders) and quoted data never count: only a call of a free name
 * can be captured by a module-scope binding of that name. Threading steps (`->>`, `->`) name functions in argument
 * position, and `quasiquote` templates are code wherever they unquote, so both are scanned.
 */
export function xaModUsesLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const it = head(stk);
    const x = head(it);
    const bnd = tail(it);
    const rem = tail(stk);
    const hn = (pairp(x) ? xaMpmHead(x) : "");
    if ((pairp(x) === null)) {
      return xaModUsesLoop(rem, acc);
    } else if (al_truthy(xaStrIn(hn, "quote", "__xa_vec_lit"))) {
      return xaModUsesLoop(rem, acc);
    } else if (al_equal(hn, "quasiquote")) {
      return xaModUsesLoop(xaModUsesPush(xaChkPushQqUnqRaw([cons(xaListNthSafe(x, 1n), 0n)], null), bnd, rem), acc);
    } else if (al_truthy(xaStrIn(hn, "let", "let*", "par-let"))) {
      return xaModUsesLoop(xaModUsesLet(x, hn, bnd, rem), acc);
    } else if (al_truthy(xaStrIn(hn, "lambda", "bind", "mv-let"))) {
      return xaModUsesLoop(xaModUsesPush(xaListTailSafe(x, (al_equal(hn, "lambda") ? 2n : 3n)), xaModUsesPatNames([xaListNthSafe(x, 1n)], bnd), (al_equal(hn, "lambda") ? rem : xaModUsesPush([xaListNthSafe(x, 2n)], bnd, rem))), acc);
    } else if (al_truthy(xaStrIn(hn, "match", "recv-match"))) {
      return xaModUsesLoop(xaModUsesClauses(xaListTailSafe(x, 2n), bnd, true, xaModUsesPush([xaListNthSafe(x, 1n)], bnd, rem)), acc);
    } else if (al_equal(hn, "case")) {
      return xaModUsesLoop(xaModUsesClauses(xaListTailSafe(x, 2n), bnd, null, xaModUsesPush([xaListNthSafe(x, 1n)], bnd, rem)), acc);
    } else if (al_equal(hn, "cond")) {
      return xaModUsesLoop(xaModUsesCondClauses(xaListTailSafe(x, 1n), bnd, rem), acc);
    } else if (al_truthy(xaStrIn(hn, "->>", "->"))) {
      return xaModUsesLoop(xaModUsesSteps(xaListTailSafe(x, 1n), bnd, rem), acc);
    } else {
      const h = head(x);
      const nm = ((symbolp(h) && (!(h === null))) ? stringDowncase(al_str(h)) : null);
      const acc2 = (((nm === null) || (!(xaSbHasP(nm, bnd) === null))) ? acc : xaAvlPut(nm, true, acc));
      return xaModUsesLoop(xaModUsesPush((pairp(h) ? x : xaListTailSafe(x, 1n)), bnd, rem), acc2);
    }
  }
}

/**
 * Pushes a `let` family form: the body sees every binder, while a `let*` initializer sees only the binders before
 * it and a `let` or `par-let` initializer only the outer ones.
 */
export function xaModUsesLet(x: unknown, hn: unknown, bnd: unknown, rem: unknown): unknown {
  const bs = xaListNthSafe(x, 1n);
  const nb = xaModUsesBindNames(bs, bnd);
  return xaModUsesLetInits(bs, al_equal(hn, "let*"), bnd, xaModUsesPush(xaListTailSafe(x, 2n), nb, rem));
}

/** Pushes each initializer of a binding list under the binders in scope for it. */
export function xaModUsesLetInits(bs: unknown, seq: unknown, bnd: unknown, stk: unknown): unknown {
  if ((pairp(bs) === null)) {
    return stk;
  } else {
    return xaModUsesLetInits(tail(bs), seq, (al_truthy(seq) ? xaModUsesBindOne(xaModUsesBindName(head(bs)), bnd) : bnd), xaModUsesPush(xaListTailSafe(head(bs), 1n), bnd, stk));
  }
}

/** Pushes the steps of a `->>` / `->` chain: a bare symbol step names the function the chain calls. */
export function xaModUsesSteps(xs: unknown, bnd: unknown, stk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return stk;
  } else {
    return xaModUsesSteps(tail(xs), bnd, (
      (symbolp(head(xs)) && (!(head(xs) === null)))
        ? cons(cons([head(xs)], bnd), stk)
        : cons(cons(head(xs), bnd), stk)
    ));
  }
}

/** Pushes every element of each `cond` clause: a clause is a test plus body forms, never a call. */
export function xaModUsesCondClauses(cs: unknown, bnd: unknown, stk: unknown): unknown {
  if ((pairp(cs) === null)) {
    return stk;
  } else {
    return xaModUsesCondClauses(tail(cs), bnd, (pairp(head(cs)) ? xaModUsesPush(head(cs), bnd, stk) : stk));
  }
}

/**
 * Body forms of a definition: the `-> <type>` return annotation and the effect tags that follow it name types and
 * effects, not calls, so the scanner starts after them.
 */
export function xaModDefBody(rest: unknown): unknown {
  if ((pairp(rest) === null)) {
    return null;
  } else if ((symbolp(head(rest)) && al_equal(al_str(head(rest)), "->"))) {
    return xaModDefBody(xaListTailSafe(rest, 2n));
  } else if (al_truthy(xaModEffFormP(head(rest)))) {
    return xaModDefBody(tail(rest));
  } else {
    return rest;
  }
}

/** Whether a form is an effect tag (`!io`) or a list of them. */
export function xaModEffFormP(x: unknown): unknown {
  if ((symbolp(x) && (!(x === null)))) {
    return xaModBangNameP(al_str(x));
  } else if ((pairp(x) && symbolp(head(x)) && (!(head(x) === null)))) {
    return xaModBangNameP(al_str(head(x)));
  } else {
    return null;
  }
}

/** Whether a symbol name starts with `!`. */
export function xaModBangNameP(s: unknown): unknown {
  return (al_bool((al_len(s) > 1n)) && al_equal(al_sub(s, 0n, 1n), "!"));
}

/** Adds the lowercase parameter names of a definition header's parameter list to `bnd`. */
export function xaModUsesParamNames(ps: unknown, bnd: unknown): unknown {
  if ((pairp(ps) === null)) {
    return bnd;
  } else {
    return xaModUsesParamNames(tail(ps), (() => {
      const p = head(ps);
      if ((symbolp(p) && (!(p === null)))) {
        return xaAvlPut(stringDowncase(al_str(p)), true, bnd);
      } else if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)))) {
        return xaAvlPut(stringDowncase(al_str(head(p))), true, bnd);
      } else {
        return bnd;
      }
    })());
  }
}

/**
 * Call heads of one module-body form: a definition's body under its parameter names, an impl block's methods, or a
 * top-level expression. A `defmacro` body is walked raw (every symbol of a template can become a call head), and
 * declarations and `import` / `export` clauses name nothing the body calls.
 */
export function xaModFormUses(f: unknown, acc: unknown): unknown {
  const hn = xaMpmHead(f);
  if (al_truthy(xaStrIn(hn, "import", "export", "type"))) {
    return acc;
  } else if (al_truthy(xaStrIn(hn, "struct", "defstruct"))) {
    return xaModUsesLoop(xaModUsesSpecs(xaListTailSafe(f, 2n), null, null), acc);
  } else if (al_equal(hn, "data")) {
    return xaModUsesLoop(xaModUsesVariantSpecs(xaListTailSafe(f, 2n), null), acc);
  } else if (al_equal(hn, "trait")) {
    return xaModTraitUses(xaListTailSafe(f, 2n), acc);
  } else if ((al_equal(hn, "defmacro") && pairp(tail(f)))) {
    return xaMpmSymSetLoop([xaListTailSafe(f, 2n)], acc);
  } else if ((al_truthy(xaStrIn(hn, "def", "def-", "defun", "defun-local")) && pairp(tail(f)))) {
    const bnd = xaModUsesParamNames(xaListNthSafe(f, 2n), null);
    return xaModUsesLoop(xaModUsesPush(xaModDefBody(xaListTailSafe(f, 3n)), bnd, xaModUsesSpecs(xaListNthSafe(f, 2n), bnd, null)), acc);
  } else if ((al_equal(hn, "impl") && pairp(tail(f)))) {
    return xaModImplUses(xaListTailSafe(f, 2n), acc);
  } else {
    return xaModUsesLoop([cons(f, null)], acc);
  }
}

/** Pushes the refinement predicate of each `(name type pred ...)` spec: a predicate is code, a type is not. */
export function xaModUsesSpecs(ps: unknown, bnd: unknown, stk: unknown): unknown {
  if ((pairp(ps) === null)) {
    return stk;
  } else {
    return xaModUsesSpecs(tail(ps), bnd, (pairp(head(ps)) ? xaModUsesPush(xaListTailSafe(head(ps), 2n), bnd, stk) : stk));
  }
}

/** Pushes the refinement predicates of every variant's fields in a `data` declaration. */
export function xaModUsesVariantSpecs(vs: unknown, stk: unknown): unknown {
  if ((pairp(vs) === null)) {
    return stk;
  } else {
    return xaModUsesVariantSpecs(tail(vs), (pairp(head(vs)) ? xaModUsesSpecs(xaListTailSafe(head(vs), 1n), null, stk) : stk));
  }
}

/** Call heads of the default method bodies a trait declaration carries; its signatures declare no calls. */
export function xaModTraitUses(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else {
    return xaModTraitUses(tail(ms), (
      (pairp(head(ms)) &&
        symbolp(head(head(ms))) &&
        al_truthy(xaStrIn(stringDowncase(al_str(head(head(ms)))), "def", "def-", "defun", "defun-local")))
        ? xaModFormUses(head(ms), acc)
        : acc
    ));
  }
}

/** Call heads of an impl block's method definitions. */
export function xaModImplUses(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else {
    return xaModImplUses(tail(ms), (pairp(head(ms)) ? xaModFormUses(head(ms), acc) : acc));
  }
}

/** Call heads of a whole module body. */
export function xaModBodyUses(body: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return acc;
  } else {
    return xaModBodyUses(tail(body), xaModFormUses(head(body), acc));
  }
}

/**
 * Adds each name of `ks` the module body calls to `acc` as `name -> "<what> in module <mname>"`, skipping the
 * methods of its own traits (`own`), which shadow a top-level trait's method of the same name by design; `pfx` is
 * nil for the body's own definitions and macros or the module an unqualified import binds `ks` from.
 */
export function xaModScopeBinds(ks: unknown, own: unknown, uses: unknown, pfx: unknown, mname: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaModScopeBinds(tail(ks), own, uses, pfx, mname, (
      (al_truthy(xaSbHasP(head(ks), own)) || (xaSbHasP(head(ks), uses) === null))
        ? acc
        : xaAvlPut(
          head(ks),
          (((pfx === null) ? ("the definition of " + head(ks)) : ("imported " + (pfx + ("/" + head(ks))))) + (" in module " + mname)),
          acc
        )
    ));
  }
}

/**
 * Adds the names each unqualified `(import ...)` clause of a module body binds and calls (`:only` names, or every
 * export when there is neither `:as` nor `:only`) to `acc` through `xa-mod-scope-binds`.
 */
export function xaModImportBinds(body: unknown, modmap: unknown, uses: unknown, mname: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return acc;
  } else {
    const f = head(body);
    const tname = (
      (al_equal(xaMpmHead(f), "import") && pairp(tail(f)) && symbolp(nth(1n, f)))
        ? stringDowncase(al_str(nth(1n, f)))
        : null
    );
    const mhit = ((tname === null) ? null : xaAvlGet(tname, modmap));
    const expmap = ((mhit === null) ? null : nth(0n, tail(mhit)));
    const opts = ((mhit === null) ? null : xaModParseImpOpts(tail(tail(f)), tname, expmap, null, null, null));
    const ks = (
      ((opts === null) || (!(nth(0n, opts) === null)))
        ? null
        : xaAvlKeysStk([(al_truthy(nth(2n, opts)) ? nth(1n, opts) : expmap)], null)
    );
    return xaModImportBinds(tail(body), modmap, uses, mname, xaModScopeBinds(ks, null, uses, tname, mname, acc));
  }
}

/**
 * Every unqualified name the `(module ...)` bodies of `forms` bind and call, merged into one map
 * `name -> "<what> in module <m>"` for the trait-method capture checks.
 */
export function xaModScopeBindsAll(forms: unknown, modmap: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    const mname = (
      (al_equal(xaMpmHead(f), "module") && pairp(tail(f)) && symbolp(nth(1n, f)))
        ? stringDowncase(al_str(nth(1n, f)))
        : null
    );
    const mhit = ((mname === null) ? null : xaAvlGet(mname, modmap));
    const body = ((mhit === null) ? null : tail(tail(f)));
    const uses = ((mhit === null) ? null : xaModBodyUses(body, null));
    return xaModScopeBindsAll(tail(forms), modmap, (
      (uses === null)
        ? acc
        : xaModImportBinds(body, modmap, uses, mname, xaModScopeBinds(xaAvlKeysStk([nth(1n, tail(mhit))], null), xaModOwnTraitMethods(body, null), uses, null, mname, acc))
    ));
  }
}

/**
 * Module-scope bindings of a unit's own modules, collected before macro expansion flattens them so every wave's
 * macro-generated top-level `(trait ...)` is checked against them too (`xa-umac-chk-scope-traits`).
 */
export function xaModScopeBindMap(forms: unknown, ifm: unknown): unknown {
  const outerTypes = xaModIfmTypes(ifm, null);
  const seedMods = xaModIfmMods(ifm, null);
  const globalTypes = xaModPrescanTypes(forms, outerTypes);
  const globalDecls = xaModPutTdecls(xaAvlKeysStk([globalTypes], null), globalTypes, null);
  const modExptyps = xaModPrescanModExptyps(forms, xaModSeedExptyps(xaAvlKeysStk([seedMods], null), seedMods, null));
  const col = xaModCollectLoop(forms, seedMods, null, null, null, globalDecls, modExptyps);
  return xaModScopeBindsAll(forms, nth(0n, col), null);
}

/**
 * A trait method visible in a module body (a top-level trait's, or one a sibling interface seeds) may not be called
 * there under a name an unqualified binding of that body takes (a definition, a macro or an unqualified import),
 * exactly as at the top level: the binding would silently capture the call.
 */
export function xaModChkScopeTraits(forms: unknown, ifm: unknown, modmap: unknown): unknown {
  const binds = ((modmap === null) ? null : xaModScopeBindsAll(forms, modmap, null));
  if ((binds === null)) {
    return true;
  } else {
    return xaUmacChkScopeTraits(((ifm === null) ? forms : xaAppendFast(forms, ifm)), binds);
  }
}

/**
 * Rejects any top-level trait of `forms`, written or emitted by a macro wave, whose method name a module-scope
 * binding of `binds` takes and calls.
 */
export function xaUmacChkScopeTraits(forms: unknown, binds: unknown): unknown {
  if ((binds === null)) {
    return true;
  } else {
    const hit = xaTrMacroHit(xaModTraitForms(forms, null), binds);
    if ((hit === null)) {
      return true;
    } else {
      throw new Error(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with " + tail(xaAvlGet(head(hit), binds))))))));
    }
  }
}

/** The top-level `(trait ...)` forms and seeded `__xa_trait_meta` records of `forms`, in order. */
export function xaModTraitForms(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return reverse(acc);
  } else {
    const hn = xaMpmHead(head(forms));
    return xaModTraitForms(tail(forms), (
      al_truthy(xaStrIn(hn, "trait", "__xa_trait_meta", "__xa_trait_meta2"))
        ? cons(head(forms), acc)
        : acc
    ));
  }
}

/** Union the unit's written module privacy with its authenticated expansion metadata; written ownership wins. */
export function xaModUnitPrivmap(forms: unknown, ifm: unknown, xme: unknown): unknown {
  const own = (al_truthy(xaModHasFormsP(forms)) ? tail(xaModUnitIface(forms, ifm)) : null);
  if ((xme === null)) {
    return own;
  } else {
    return xaModPrivUnion(xaAvlKeysStk([xme], null), xme, own);
  }
}

/** Adds the entries of `src` that `dst` does not already own. */
export function xaModPrivUnion(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    return xaModPrivUnion(tail(ks), src, (
      (xaAvlGet(head(ks), dst) === null)
        ? xaAvlPut(head(ks), tail(xaAvlGet(head(ks), src)), dst)
        : dst
    ));
  }
}

/** Write privacy, optional vector aliases, and optional module interface metas in the authenticated XME payload. */
export function xaModPrivmetaSrcEx(privmap: unknown, aliases: unknown, modMetas: unknown): unknown {
  if (((privmap === null) && (aliases === null) && (modMetas === null))) {
    return null;
  } else {
    const pm = [sym("quote"), xaModPrivAlist(xaAvlKeysStk([privmap], null), privmap, null)];
    if ((!(modMetas === null))) {
      return [
        sym("__xa_mod_priv_meta"),
        pm,
        [sym("quote"), aliases],
        [sym("quote"), xaXaoModMetasToEntries(modMetas, null)]
      ];
    } else if ((aliases === null)) {
      return [sym("__xa_mod_priv_meta"), pm];
    } else {
      return [sym("__xa_mod_priv_meta"), pm, [sym("quote"), aliases]];
    }
  }
}

/** Write privacy and optional vector aliases only in the authenticated XME payload, never ordinary source text. */
export function xaModPrivmetaSrc(privmap: unknown, aliases: unknown): unknown {
  return xaModPrivmetaSrcEx(privmap, aliases, null);
}

/** `((name . owner) ...)` of a privacy map, in canonical key order. */
export function xaModPrivAlist(ks: unknown, privmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    return xaModPrivAlist(tail(ks), privmap, cons(cons(head(ks), tail(xaAvlGet(head(ks), privmap))), acc));
  }
}

/** Whether `forms` carry a top-level privacy record. */
export function xaModHasPrivmetaP(forms: unknown): unknown {
  if ((pairp(forms) === null)) {
    return null;
  } else if (al_equal(xaMpmHead(head(forms)), "__xa_mod_priv_meta")) {
    return true;
  } else {
    return xaModHasPrivmetaP(tail(forms));
  }
}

/** Decode authenticated XME records into `(list forms privmap mod-metas)` with shared vector identity restored. */
export function xaModXaoXmeMeta(forms: unknown): unknown {
  if ((xaModHasPrivmetaP(forms) === null)) {
    return [forms, null, null];
  } else {
    return xaModXaoPrivmetaLoop(forms, null, null, null, null);
  }
}

/** Decode the authenticated XME records, returning `(forms . privmap)` with shared vector identity restored. */
export function xaModXaoPrivmeta(forms: unknown): unknown {
  const r = xaModXaoXmeMeta(forms);
  return cons(nth(0n, r), nth(1n, r));
}

/** Separate metadata from code before restoring aliases; ordinary compiler entry points reject the record. */
export function xaModXaoPrivmetaLoop(forms: unknown, pm: unknown, aliases: unknown, mods: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return [xaXmeRestoreAliases(reverse(acc), aliases), pm, mods];
  } else {
    const f = head(forms);
    if (al_equal(xaMpmHead(f), "__xa_mod_priv_meta")) {
      const a = xaListNthSafe(f, 2n);
      const m = xaListNthSafe(f, 3n);
      const nmods = (
        (pairp(m) && al_eq(head(m), sym("quote")))
          ? xaAppendFast(mods, xaXaoReadPreMods(xaListNthSafe(m, 1n), null))
          : mods
      );
      return xaModXaoPrivmetaLoop(tail(forms), xaModPrivFromSrc(xaListNthSafe(f, 1n), pm), ((pairp(a) && al_eq(head(a), sym("quote"))) ? xaListNthSafe(a, 1n) : aliases), nmods, acc);
    } else {
      return xaModXaoPrivmetaLoop(tail(forms), pm, aliases, mods, cons(f, acc));
    }
  }
}

/**
 * Rebuilds a privacy map from the `((name . owner) ...)` alist a printed record carries; entries of any other shape
 * are ignored, and a hand-written record can only make more names private, never fewer.
 */
export function xaModPrivFromSrc(x: unknown, pm: unknown): unknown {
  return xaModPrivPutAlist(((al_equal(xaMpmHead(x), "quote") && pairp(tail(x))) ? xaListNthSafe(x, 1n) : x), pm);
}

/** Accumulating half of `xa-mod-priv-from-src`. */
export function xaModPrivPutAlist(al: unknown, pm: unknown): unknown {
  if ((pairp(al) === null)) {
    return pm;
  } else {
    return xaModPrivPutAlist(tail(al), (() => {
      const e = head(al);
      if ((pairp(e) && stringp(head(e)) && stringp(tail(e)))) {
        return xaAvlPut(head(e), tail(e), pm);
      } else {
        throw new Error("Module error: malformed module privacy record");
      }
    })());
  }
}

/** Leading `(module ...)` forms of `forms` and the forms after them: `(mods . rest)`. */
export function xaMppSplit(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) && al_equal(xaMpmHead(head(forms)), "module"))) {
    return xaMppSplit(tail(forms), cons(head(forms), acc));
  } else {
    return cons(reverse(acc), forms);
  }
}

/** True when no form of `forms` is a `(module ...)` declaration. */
export function xaMppNoModsP(forms: unknown): unknown {
  if ((pairp(forms) === null)) {
    return true;
  } else if (al_equal(xaMpmHead(head(forms)), "module")) {
    return null;
  } else {
    return xaMppNoModsP(tail(forms));
  }
}

/**
 * Body forms of module `mname` without the definitions the reference expansion pruned (`mname/name` absent from
 * `rdefs`, e.g. helpers only its macros called).
 */
export function xaMppKeepDefs(body: unknown, mname: unknown, rdefs: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return reverse(acc);
  } else {
    const nm = xaUmacAnyDefName(head(body));
    return xaMppKeepDefs(tail(body), mname, rdefs, (
      ((!(nm === null)) && (xaAvlGet((mname + ("/" + nm)), rdefs) === null))
        ? acc
        : cons(head(body), acc)
    ));
  }
}

/** Header clauses with the macro names of `mset` dropped from every `(export ...)`: the expansion consumed the macros. */
export function xaMppHdrs(hdrs: unknown, mset: unknown, acc: unknown): unknown {
  if ((hdrs === null)) {
    return reverse(acc);
  } else {
    const f = head(hdrs);
    return xaMppHdrs(tail(hdrs), mset, cons(
      (al_equal(xaMpmHead(f), "export") ? cons(head(f), xaMppDropSyms(tail(f), mset, null)) : f),
      acc
    ));
  }
}

/** Elements of `syms` other than symbols naming a key of `mset`. */
export function xaMppDropSyms(syms: unknown, mset: unknown, acc: unknown): unknown {
  if ((pairp(syms) === null)) {
    return reverse(acc);
  } else {
    return xaMppDropSyms(tail(syms), mset, (
      (symbolp(head(syms)) &&
        (!(head(syms) === null)) &&
        (!(xaAvlGet(stringDowncase(al_str(head(syms))), mset) === null)))
        ? acc
        : cons(head(syms), acc)
    ));
  }
}

/**
 * Expands a module body's own macros in isolation, as Tier 1 does (`xa-mpm-body-prep`, the waves, `xa-mpm-body-post`),
 * returning `(t . expanded-body)`, or nil when any step rejects the body.
 */
/** @caps (!try !jit) */
export function xaMppExpandBody(body: unknown): unknown {
  const pr = xaTry(
    (() => {
      return xaMpmBodyPrep(body);
    })
  );
  if ((!(al_equal(al_at(pr, 0n), sym("ok"))))) {
    return null;
  } else {
    const res = xaUmacRunPassTryMpm(
      body,
      al_at(pr, 1n),
      0n,
      null,
      xaUmacTotalFuel(),
      null,
      null,
      xaMpmSymSetLoop([body], null)
    );
    if ((head(res) === null)) {
      return null;
    } else {
      const po = xaTry(
        (() => {
          return xaMpmBodyPost(head(tail(res)), tail(tail(res)));
        })
      );
      if (al_equal(al_at(po, 0n), sym("ok"))) {
        return cons(true, al_at(po, 1n));
      } else {
        return null;
      }
    }
  }
}

/**
 * Module form `mf` with its own macros expanded inside its body and the definitions the reference expansion pruned
 * dropped (`xa-mpp-keep-defs`), or nil when its body cannot be expanded on its own.
 */
/** @caps (!try !jit) */
export function xaMppModule(mf: unknown, rdefs: unknown): unknown {
  const sp = xaTry(
    (() => {
      return xaMpmSplitBody(tail(tail(mf)), null, null);
    })
  );
  if ((!(al_equal(al_at(sp, 0n), sym("ok"))))) {
    return null;
  } else {
    const hdrs = head(al_at(sp, 1n));
    const body = tail(al_at(sp, 1n));
    const mset = xaMpmMacroNames(body, null);
    const eb = ((mset === null) ? cons(true, body) : xaMppExpandBody(body));
    if ((eb === null)) {
      return null;
    } else {
      return cons(
        sym("module"),
        cons(
          nth(1n, mf),
          xaAppendFast(
            xaMppHdrs(hdrs, mset, null),
            xaMppKeepDefs(tail(eb), stringDowncase(al_str(nth(1n, mf))), rdefs, null)
          )
        )
      );
    }
  }
}

/** `xa-mpp-module` of every leading module form, `(t . modules)`, or nil if any of them fails. */
/** @caps (!try !jit) */
export function xaMppModules(mods: unknown, rdefs: unknown, acc: unknown): unknown {
  if ((mods === null)) {
    return cons(true, reverse(acc));
  } else {
    const m2 = xaMppModule(head(mods), rdefs);
    if ((m2 === null)) {
      return null;
    } else {
      return xaMppModules(tail(mods), rdefs, cons(m2, acc));
    }
  }
}

/** `(import <mod> :only ())` for each module of `mods`: canonical qualified access with no unqualified binding. */
export function xaMppImports(mods: unknown, acc: unknown): unknown {
  if ((mods === null)) {
    return reverse(acc);
  } else {
    return xaMppImports(tail(mods), cons([sym("import"), nth(1n, head(mods)), sym(":only"), null], acc));
  }
}

/** `xs` without its first `n` elements. */
export function xaMppDrop(xs: unknown, n: unknown): unknown {
  if (((n <= 0n) || (pairp(xs) === null))) {
    return xs;
  } else {
    return xaMppDrop(tail(xs), (n - 1n));
  }
}

/**
 * Module-preserving source of `forms0` equal (up to gensym numbering) to its flattened reference expansion `ref`, or
 * nil: the leading modules stay `(module ...)` forms (own macros expanded inside, as in Tier 1), the rest comes from
 * `ref`. Flattened text loses the privacy only `__xa_mod_priv_meta` gives struct/data/trait helpers, so a Tier-2
 * cached build of it would export what the direct build keeps private; macro-free programs print the same way, so a
 * Tier-1 pre-expanded bundle and its uncached original give identical `--expand-macros` text.
 */
/** @caps (!try !jit) */
export function xaMppSource(forms0: unknown, ref: unknown): unknown {
  const forms = xaNormVecLits(forms0);
  const sp = xaMppSplit(forms, null);
  const mods = head(sp);
  const mr = (
    ((mods === null) || (xaMppNoModsP(tail(sp)) === null))
      ? null
      : xaMppModules(mods, xaMpmDefNames(ref, null), null)
  );
  const fr = (
    (mr === null)
      ? null
      : xaTry(
        (() => {
          return xaMpmFlatten(tail(mr));
        })
      )
  );
  if (((fr === null) || (!(al_equal(al_at(fr, 0n), sym("ok")))))) {
    return null;
  } else {
    const cand = xaAppendFast(
      tail(mr),
      xaAppendFast(xaMppImports(mods, null), xaMppDrop(ref, xaListLen(al_at(fr, 1n))))
    );
    const txt = xaFmtSrcProgLoop(cand, null, xaStdLparen(), xaStdRparen());
    const chk = xaTry(
      (() => {
        const back = xaNormVecLits(xaStdParseLisp(txt));
        if (al_truthy(xaUmacHasDefmacroP(back))) {
          return null;
        } else {
          return xaExpandProgram(back);
        }
      })
    );
    if ((al_equal(al_at(chk, 0n), sym("ok")) &&
      (!(al_at(chk, 1n) === null)) &&
      al_truthy(xaMpmAlphaEq(xaNormVecLits(ref), xaNormVecLits(al_at(chk, 1n)))))) {
      return txt;
    } else {
      return null;
    }
  }
}

/**
 * The private `(name . owning-module)` a lowercase name resolves to in `privmap`, or nil. An impl helper
 * `__xat_impl_*` is as private as the trait it implements, and a specialization or check copy
 * `<mod>/<fn>__xat_<suffix>` as its template `<mod>/<fn>`, so a macro synthesizing such a name reaches nothing
 * the module keeps private.
 */
export function xaModPrivHit(low: unknown, privmap: unknown): unknown {
  const hit = xaAvlGet(low, privmap);
  if ((!(hit === null))) {
    return cons(low, tail(hit));
  } else {
    const tr = xaTrHelperTrait(low);
    const cut = ((tr === null) ? xaTrLastXat(low, 0n, -1n) : -1n);
    if ((!(tr === null))) {
      if ((stringFind(tr, "/", 0n) < 0n)) {
        return null;
      } else {
        return xaModPrivHit(tr, privmap);
      }
    } else if (((cut > 0n) && (stringFind(low, "/", 0n) >= 0n))) {
      return xaModPrivHit(al_sub(low, 0n, cut), privmap);
    } else {
      return null;
    }
  }
}

/**
 * Drops the `__xa_trait_meta` / impl records of traits a module keeps private, so a sibling unit never sees (or can
 * name) a trait its owner does not export. A private trait named in a public signature stays visible so that
 * signature keeps typechecking, matched by its full `<module>/<trait>` name: an unrelated public type of the same
 * base name must not republish it.
 */
export function xaXifPubTraitMetas(metas: unknown, privmap: unknown, sigTypes: unknown, acc: unknown): unknown {
  if ((privmap === null)) {
    return metas;
  } else if ((pairp(metas) === null)) {
    return reverse(acc);
  } else {
    const m = head(metas);
    const nm = ((pairp(m) && pairp(tail(m)) && stringp(nth(1n, m))) ? stringDowncase(nth(1n, m)) : null);
    const keep = (
      al_bool((nm === null)) ||
      (al_bool((xaModPrivHit(nm, privmap) === null)) || al_bool((!(xaSbHasP(nm, sigTypes) === null))))
    );
    return xaXifPubTraitMetas(tail(metas), privmap, sigTypes, (al_truthy(keep) ? cons(m, acc) : acc));
  }
}

/** Print the canonical macro expansion for tooling, preserving module structure when possible. */
/** @caps (!try !jit) */
export function xaExpandProgramSource(forms0: unknown): unknown {
  return xaExpandProgramSourceMode(forms0, null);
}

/** Return only the nocache marker when the expansion cannot be safely read back for compilation. */
/** @caps (!try !jit) */
export function xaExpandProgramSourceCacheable(forms0: unknown): unknown {
  return xaExpandProgramSourceMode(forms0, true);
}

/** Share the source printer, but let tooling request text even when flattening loses privacy or vector identity. */
/** @caps (!try !jit) */
export function xaExpandProgramSourceMode(forms0: unknown, cacheable: unknown): unknown {
  const fp = xaExpandProgramPm(forms0, null);
  const forms = head(fp);
  if ((forms === null)) {
    return "";
  } else if ((al_truthy(cacheable) && al_truthy(xaEsqLoop(forms, new Map())))) {
    return ";; xa-nocache: shared vector literal\n";
  } else {
    const mp = xaMppSource(forms0, forms);
    if (stringp(mp)) {
      return mp;
    } else {
      const losesP = xaModFlatDropsPrivacyP(forms, tail(fp));
      if ((al_truthy(cacheable) && al_truthy(losesP))) {
        return ";; xa-nocache: flattened module privacy\n";
      } else {
        return ((al_truthy(losesP) ? xaModNocacheMarker() : "") + xaFmtSrcProgLoop(forms, null, xaStdLparen(), xaStdRparen()));
      }
    }
  }
}

/**
 * Whether flattening `forms` loses privacy the expansion knew: a definition keeps it as `defun-local`, but a
 * `struct`, `data`, `trait` or `impl` declaration of a module with private names expands into helpers only the
 * privacy map can mark, so text carrying one is not reusable.
 */
export function xaModFlatDropsPrivacyP(forms: unknown, privmap: unknown): unknown {
  if ((privmap === null)) {
    return null;
  } else {
    return xaModFlatDeclP(forms, xaModPrivOwners(xaAvlKeysStk([privmap], null), privmap, null));
  }
}

/** The set of modules that own a private name. */
export function xaModPrivOwners(ks: unknown, privmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaModPrivOwners(tail(ks), privmap, xaAvlPut(tail(xaAvlGet(head(ks), privmap)), true, acc));
  }
}

/** Whether any flattened declaration belongs to a module of `owners`. */
export function xaModFlatDeclP(forms: unknown, owners: unknown): unknown {
  if ((pairp(forms) === null)) {
    return null;
  } else if (al_truthy(xaModDeclOwnerP(head(forms), owners))) {
    return true;
  } else {
    return xaModFlatDeclP(tail(forms), owners);
  }
}

/** Whether one form declares a `struct`, `data`, `trait` or `impl` owned by a module of `owners`. */
export function xaModDeclOwnerP(f: unknown, owners: unknown): unknown {
  const hn = xaMpmHead(f);
  const hdr = (
    al_truthy(xaStrIn(hn, "struct", "defstruct", "data", "trait", "impl"))
      ? xaListNthSafe(f, 1n)
      : null
  );
  const nm0 = (pairp(hdr) ? head(hdr) : hdr);
  const nm = ((symbolp(nm0) && (!(nm0 === null))) ? stringDowncase(al_str(nm0)) : null);
  const sl = ((nm === null) ? -1n : xaModLastSlash(nm, 0n, -1n));
  return (al_bool((sl > 0n)) && al_bool((!(xaSbHasP(al_sub(nm, 0n, sl), owners) === null))));
}

/** Leading comment line marking printed source whose module privacy the flattening dropped: the CLI never caches it. */
export function xaModNocacheMarker(): unknown {
  return ";; xa-mod-flat: module privacy is not preserved in this flattened expansion; not cacheable\n";
}

/**
 * Checks a symbol against `privmap` (through `xa-mod-priv-hit`) and raises a privacy error if referenced from
 * outside its owning module.
 */
export function xaModPrivFail(low: unknown, privmap: unknown, ownmod: unknown): unknown {
  const hit = xaModPrivHit(low, privmap);
  if (((hit === null) || ((!(ownmod === null)) && al_equal(tail(hit), ownmod)))) {
    return true;
  } else {
    const nm = head(hit);
    const sl = xaModLastSlash(nm, 0n, -1n);
    const mem = ((sl < 0n) ? nm : al_sub(nm, (sl + 1n), al_len(nm)));
    throw new Error(("Module error: symbol " + (mem + (" is not exported by module " + tail(hit)))));
  }
}

/**
 * Program frontend expansion returning `(forms . privmap)`: the privacy map of this unit's `(module ...)` forms, or
 * the one a cached or cross-unit expansion carried in its `(__xa_mod_priv_meta ...)` record, so the caller can
 * localize the struct, data and trait helpers that `xa-prep-forms-opts` generates after this point.
 */
/** @caps !jit */
export function xaExpandProgramPm(forms0: unknown, ifm: unknown): unknown {
  if (al_truthy(xaUmacHasDefmacroP(forms0))) {
    return xaExpandUserMacrosPm(forms0, null, ifm);
  } else {
    const forms = xaNormVecLits(forms0);
    const spm = null;
    const _chk = xaCheckNoInternalOps(forms);
    const _chkx = xaUmacChkNoXamDefs(forms);
    const _nchk = xaModChkNestedModimp(forms);
    const hasm = xaModHasFormsP(forms);
    if ((hasm === null)) {
      return cons(xaNtDesugarForms(forms), spm);
    } else {
      const ex = xaExpandModulesIf(xaNtDesugarForms(forms), ifm);
      const pm = nth(1n, xaModFindPrivmeta(ex, null, null, null, null));
      return cons(xaModEnforcePrivs(ex), ((pm === null) ? spm : pm));
    }
  }
}

/** Shares the frontend with standalone builds while keeping XIF type names visible during module flattening. */
/** @caps !jit */
export function xaExpandProgramIf(forms0: unknown, ifm: unknown): unknown {
  return head(xaExpandProgramPm(forms0, ifm));
}

/**
 * Rejects a top-level `(trait (Name ...) ...)` that a macro wave produced (or a module macro left in a `__xa_mod_top`
 * wrapper) whose name an unqualified top-level import binds, exactly as module flattening rejects a written one.
 */
export function xaUmacChkTraitNames(forms: unknown, unqual: unknown): unknown {
  if (((unqual === null) || (pairp(forms) === null))) {
    return true;
  } else {
    const f0 = head(forms);
    const f = (
      (al_equal(xaMpmHead(f0), "__xa_mod_top") && pairp(tail(f0)) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const hdr = ((al_equal(xaMpmHead(f), "trait") && pairp(tail(f))) ? nth(1n, f) : null);
    const tn = (
      (pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null)))
        ? stringDowncase(al_str(head(hdr)))
        : null
    );
    const hit = ((tn === null) ? null : xaAvlGet(tn, unqual));
    if ((hit === null)) {
      return xaUmacChkTraitNames(tail(forms), unqual);
    } else {
      throw new Error(("Module error: top-level definition of " + (tn + (" conflicts with imported " + tail(tail(hit))))));
    }
  }
}

/**
 * The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
 * here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
 */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64Xme(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoA64CoreFmt(forms, objid, head(u), null, tail(u), null, true);
}

/** `XAO7` sibling of `xa-compile-xao-a64-xme`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7A64Xme(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoA64CoreFmt(forms, objid, head(u), null, tail(u), true, true);
}

/**
 * The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
 * here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
 */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64Xme(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoAirX64CoreFmt(forms, objid, head(u), null, tail(u), null, true);
}

/** `XAO7` sibling of `xa-compile-xao-air-x64-xme`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7AirX64Xme(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoAirX64CoreFmt(forms, objid, head(u), null, tail(u), true, true);
}

/** The `.xme` variant of `xa-xao-iface-with`: reads the privacy record of an authenticated macro expansion. */
/** @caps (!jit !try) */
export function xaXaoIfaceWithXme(forms0: unknown, extforms: unknown): unknown {
  const _shape = (
    ((extforms === null) || (pairp(extforms) && (tail(extforms) === null)))
      ? true
      : (() => { throw new Error("Malformed XAO extforms"); })()
  );
  const items0 = (pairp(extforms) ? head(extforms) : null);
  const _ok = xaXaoChkIfitems(items0);
  const items = xaNteItems(items0);
  const _t18 = xaTrefChkItemsT18(items, null, null);
  const ifm = xaXifPickItemMetas(items, null);
  return xaXaoIfaceCore(forms0, ifm, xaXifPickDbasePins(items, null), al_bool((ifm === null)), true);
}

/** The `.xme` variant of `xa-xao-iface`: reads the privacy record of an authenticated macro expansion. */
/** @caps (!jit !try) */
export function xaXaoIfaceXme(forms0: unknown): unknown {
  return xaXaoIfaceCore(forms0, null, null, true, true);
}

/**
 * Expanded source contains every vector in print order, plus a sparse list of `(use prior)` aliases for source
 * objects seen twice. Do not intern equal contents: they only select a bounded identity-lookup bucket.
 */
export function xaXmeVecAliases(forms: unknown): unknown {
  return xaXmeAliasScan([forms], new Map(), 0n, null);
}

/** Match the source printer's raw and normalized vector forms, including quoted and nested data. */
export function xaXmeVecP(x: unknown): unknown {
  return (vecp(x) ? true : xaFmtSrcIsVeclitP(x));
}

/** Return the vector's elements in source order regardless of its representation. */
export function xaXmeVecElems(x: unknown): unknown {
  if (vecp(x)) {
    return xaXmeRawElems(x, al_wrap((al_len(x) - 1n)), null);
  } else {
    return tail(x);
  }
}

/** Build the sequence of children without recursion on vector depth. */
export function xaXmeRawElems(x: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaXmeRawElems(x, al_wrap((i - 1n)), cons(al_vec_ref(x, i), acc));
  }
}

/** Search only as far as AIR's identity bucket window, keeping the cost bounded even for identical contents. */
export function xaXmeAliasFind(entries: unknown, x: unknown, fuel: unknown): unknown {
  if (((entries === null) || (fuel === 0n))) {
    return null;
  } else if (al_eq(head(head(entries)), x)) {
    return tail(head(entries));
  } else {
    return xaXmeAliasFind(tail(entries), x, al_wrap((fuel - 1n)));
  }
}

/** Walk the syntax in the same preorder as the source printer: vector before its children, then left to right. */
export function xaXmeAliasScan(stk: unknown, seen: unknown, i: unknown, aliases: unknown): unknown {
  if ((stk === null)) {
    return reverse(aliases);
  } else {
    const x = head(stk);
    const rest = tail(stk);
    if (al_truthy(xaXmeVecP(x))) {
      const key = xaEsqKey(x);
      const ents = (seen.get(key) ?? null);
      const hit = xaXmeAliasFind(ents, x, 256n);
      const kids = xaAppendFast(xaXmeVecElems(x), rest);
      if ((hit === null)) {
        return xaXmeAliasScan(kids, mapPut(seen, key, cons(cons(x, i), ents)), al_wrap((i + 1n)), aliases);
      } else {
        return xaXmeAliasScan(kids, seen, al_wrap((i + 1n)), cons([i, hit], aliases));
      }
    } else if (pairp(x)) {
      return xaXmeAliasScan(cons(head(x), cons(tail(x), rest)), seen, i, aliases);
    } else {
      return xaXmeAliasScan(rest, seen, i, aliases);
    }
  }
}

/** Index the sparse alias records and mark their referenced ordinals as canonical values to retain during re-read. */
export function xaXmeAliasIndex(aliases: unknown, idx: unknown, prev: unknown): unknown {
  if ((aliases === null)) {
    return idx;
  } else {
    const a = (pairp(aliases) ? head(aliases) : null);
    if ((pairp(a) &&
      pairp(tail(a)) &&
      (tail(tail(a)) === null) &&
      numberp(head(a)) &&
      (!f64p(head(a))) &&
      numberp(nth(1n, a)) &&
      (!(f64p(nth(1n, a)))) &&
      (head(a) > prev) &&
      (nth(1n, a) >= 0n) &&
      (nth(1n, a) < head(a)))) {
      const prior = nth(1n, a);
      return xaXmeAliasIndex(tail(aliases), mapPut(mapPut(idx, prior, prior), head(a), prior), head(a));
    } else {
      throw new Error("Malformed XME vector identity metadata");
    }
  }
}

/** Normalize first: normalizing two shared raw vectors separately would rebuild two distinct literal forms again. */
export function xaXmeRestoreAliases(forms: unknown, aliases: unknown): unknown {
  if ((aliases === null)) {
    return forms;
  } else {
    return xaXmeRestoreLoop([cons(0n, xaNormVecLits(forms))], null, 0n, xaXmeAliasIndex(aliases, new Map(), -1n), new Map());
  }
}

/** Schedule vector children from right to left so the explicit worklist visits them in source order. */
export function xaXmeRestoreKids(rev: unknown, stk: unknown): unknown {
  if ((rev === null)) {
    return stk;
  } else {
    return xaXmeRestoreKids(tail(rev), cons(cons(0n, head(rev)), stk));
  }
}

/** Rebuild just the paths to aliases, retaining the first vector object for each referenced ordinal. */
export function xaXmeRestoreLoop(stk: unknown, vals: unknown, i: unknown, pending: unknown, saved: unknown): unknown {
  if ((stk === null)) {
    if ((al_len(pending) === 0n)) {
      return head(vals);
    } else {
      throw new Error("Unresolved XME vector identity metadata");
    }
  } else {
    const fr = head(stk);
    const kind = head(fr);
    const x = tail(fr);
    const rest = tail(stk);
    if (al_eq(kind, 1n)) {
      const a = nth(1n, vals);
      const d = head(vals);
      return xaXmeRestoreLoop(rest, cons(((al_eq(a, head(x)) && al_eq(d, tail(x))) ? x : cons(a, d)), tail(tail(vals))), i, pending, saved);
    } else if (al_eq(kind, 2n)) {
      const ord = nth(0n, x);
      const orig = nth(1n, x);
      const kids = nth(2n, x);
      const p = xaNvlPopN(xaListLen(kids), vals, null);
      const elems = head(p);
      const prior = (pending.get(ord) ?? null);
      if (((!(prior === null)) && (!(al_eq(ord, prior))))) {
        const v = (saved.get(prior) ?? null);
        if ((v === null)) {
          throw new Error("Missing XME vector identity target");
        } else {
          return xaXmeRestoreLoop(rest, cons(v, tail(p)), i, mapDel(pending, ord), saved);
        }
      } else {
        const v = (al_truthy(xaNvlSameP(elems, kids)) ? orig : (vecp(orig) ? vec(...elems) : cons(sym("__xa_vec_lit"), elems)));
        if ((prior === null)) {
          return xaXmeRestoreLoop(rest, cons(v, tail(p)), i, pending, saved);
        } else {
          return xaXmeRestoreLoop(rest, cons(v, tail(p)), i, mapDel(pending, ord), mapPut(saved, ord, v));
        }
      }
    } else if (al_truthy(xaXmeVecP(x))) {
      const kids = xaXmeVecElems(x);
      const resume = cons(cons(2n, [i, x, kids]), rest);
      return xaXmeRestoreLoop(xaXmeRestoreKids(reverse(kids), resume), vals, al_wrap((i + 1n)), pending, saved);
    } else if (pairp(x)) {
      return xaXmeRestoreLoop(cons(cons(0n, head(x)), cons(cons(0n, tail(x)), cons(cons(1n, x), rest))), vals, i, pending, saved);
    } else {
      return xaXmeRestoreLoop(rest, cons(x, vals), i, pending, saved);
    }
  }
}

/** Expand one XAO unit. Attach literal aliases alongside privacy metadata, leaving its source readable by the linker. */
/** @caps !jit */
export function xaXaoExpandUnitXme(unitForms: unknown, preludeItems: unknown, unitIdxStr: unknown): unknown {
  const res = xaXaoExpandUnitCore(unitForms, preludeItems, unitIdxStr);
  const forms = xaNormVecLits(nth(0n, res));
  const hdr = (";; xao-xme-meta: " + (xaStdFormatSexp([nth(1n, res), nth(2n, res)]) + "\n"));
  const meta = xaModPrivmetaSrcEx(nth(3n, res), xaXmeVecAliases(forms), nth(4n, res));
  const out = ((meta === null) ? forms : xaAppendFast(forms, [meta]));
  const body = ((out === null) ? "" : xaFmtSrcProgLoop(out, null, xaStdLparen(), xaStdRparen()));
  return (hdr + body);
}

/** Find identical vector datum `d` in bucket `ents`, returning `'hit`, `'miss`, or `'full` after `lim` entries. */
export function xaEsqFind(ents: unknown, d: unknown, lim: unknown): unknown {
  if ((ents === null)) {
    return sym("miss");
  } else if ((lim <= 0n)) {
    return sym("full");
  } else if (al_eq(head(ents), d)) {
    return sym("hit");
  } else {
    return xaEsqFind(tail(ents), d, al_wrap((lim - 1n)));
  }
}

/** Count the pairs on `x`'s spine (improper tails allowed) for large-vector bucket keys. */
export function xaEsqPlen(x: unknown, n: unknown): unknown {
  if (pairp(x)) {
    return xaEsqPlen(tail(x), al_wrap((n + 1n)));
  } else {
    return n;
  }
}

/** Bucket key for a vector datum: compact printed text when <=128 nodes, else element count or spine length. */
export function xaEsqKey(d: unknown): unknown {
  if (al_truthy(xaAirLSmallSexpP(d, null, 128n))) {
    return ("C:" + xaStdFormatSexp(d));
  } else if (vecp(d)) {
    return ("V:" + numberToString(al_len(d)));
  } else {
    return ("L:" + numberToString(xaEsqPlen(d, 0n)));
  }
}

/** Check whether `d` is a vector datum (raw vector or `(__xa_vec_lit ...)` form). */
export function xaEsqVecP(d: unknown): unknown {
  return (
    vecp(d) ||
    (pairp(d) && (symbolp(head(d)) && al_equal(symbolToString(head(d)), "__xa_vec_lit")))
  );
}

/** Record vector datum `d` in `seen`, failing closed (nil) on a duplicate object or a >256-entry equal-content bucket. */
export function xaEsqNote(d: unknown, seen: unknown): unknown {
  const k = xaEsqKey(d);
  const ents = (seen.get(k) ?? null);
  if (al_eq(xaEsqFind(ents, d, 256n), sym("miss"))) {
    return mapPut(seen, k, cons(d, ents));
  } else {
    return null;
  }
}

/** Walk worklist `stk`; t when one quoted or code-position vector datum object is reached from two sites (or hits cap). */
export function xaEsqLoop(stk: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rest = tail(stk);
    if (vecp(x)) {
      const s1 = xaEsqNote(x, seen);
      if ((s1 === null)) {
        return true;
      } else {
        return xaEsqLoop(rest, s1);
      }
    } else if ((!pairp(x))) {
      return xaEsqLoop(rest, seen);
    } else if ((symbolp(head(x)) && al_equal(symbolToString(head(x)), "quote") && pairp(tail(x)))) {
      const d = head(tail(x));
      if (al_truthy(xaEsqVecP(d))) {
        const s1 = xaEsqNote(d, seen);
        if ((s1 === null)) {
          return true;
        } else {
          return xaEsqLoop(rest, s1);
        }
      } else {
        return xaEsqLoop(rest, seen);
      }
    } else if (al_truthy(xaEsqVecP(x))) {
      const s1 = xaEsqNote(x, seen);
      if ((s1 === null)) {
        return true;
      } else {
        return xaEsqLoop(rest, s1);
      }
    } else {
      return xaEsqLoop(cons(head(x), cons(tail(x), rest)), seen);
    }
  }
}

/** Enforces module privacy on `(__xa_uniq kind expr (quote T))`, checking the type quote only when `chk-types-p` is set. */
export function xaModChkPrivUniq(args: unknown, rem: unknown, privmap: unknown, ownmod: unknown, chkTypesP: unknown): unknown {
  const _tok = (
    (al_truthy(chkTypesP) && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))
      ? xaModChkPrivQuote([nth(2n, args)], privmap, ownmod)
      : true
  );
  const next = ((pairp(args) && pairp(tail(args))) ? cons(nth(1n, args), rem) : rem);
  return xaModChkPrivLoopEx(next, privmap, ownmod, chkTypesP);
}

