// [Alien pure view (ts) | 17 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

export namespace macros {
  // export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*

  /** Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists. */
  // local
  function properListP(xs: unknown): unknown {
    if ((xs === null)) {
      return true;
    } else if (pairp(xs)) {
      return properListP(tail(xs));
    } else {
      return null;
    }
  }

  /**
   * Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
   * compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
   */
  // local
  function validSymP(s: unknown): unknown {
    if (((symbolp(s) === null) || (s === null) || al_eq(s, true))) {
      return null;
    } else {
      const low = stringDowncase(String(s));
      const n = al_len(low);
      if ((n === 0n)) {
        return null;
      } else if (al_equal(low, "nil")) {
        return null;
      } else if (al_equal(low, "t")) {
        return null;
      } else if ((al_at(low, 0n) === 58n)) {
        return null;
      } else if ((al_at(low, 0n) === 33n)) {
        return null;
      } else if (al_equal(low, "&rest")) {
        return null;
      } else if (al_equal(low, "quote")) {
        return null;
      } else if (al_equal(low, "quasiquote")) {
        return null;
      } else if (al_equal(low, "unquote")) {
        return null;
      } else if (al_equal(low, "unquote-splicing")) {
        return null;
      } else if (((n >= 5n) && al_equal(al_sub(low, 0n, 5n), "__xa_"))) {
        return null;
      } else if (((n >= 6n) && al_equal(al_sub(low, 0n, 6n), "__xam_"))) {
        return null;
      } else if (((n >= 7n) && al_equal(al_sub(low, 0n, 7n), "xa-std-"))) {
        return null;
      } else {
        return true;
      }
    }
  }

  /** Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'. */
  // local
  function validBinderP(s: unknown): unknown {
    return (al_truthy(validSymP(s)) ? al_bool((stringFind(String(s), "/", 0n) < 0n)) : null);
  }

  /** Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal. */
  // local
  function seqBody(body: unknown): unknown {
    if ((body === null)) {
      return null;
    } else if ((tail(body) === null)) {
      return head(body);
    } else {
      return cons(sym("progn"), body);
    }
  }

  /** Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name. */
  // local
  function checkBindingPair(bnd: unknown, who: unknown): unknown {
    if ((pairp(bnd) && pairp(tail(bnd)) && (tail(tail(bnd)) === null) && al_truthy(validBinderP(head(bnd))))) {
      return true;
    } else {
      throw new Error((who + ": expected binding (var expr) with a valid variable symbol"));
    }
  }

  /** Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps. */
  // local
  function validStepHeadSymP(s: unknown): unknown {
    return validSymP(s);
  }

  /** Inserts the threaded accumulator as the first argument of a bare symbol or call list step. */
  // local
  function threadStep(acc: unknown, step: unknown, who: unknown): unknown {
    if (symbolp(step)) {
      if (al_truthy(validStepHeadSymP(step))) {
        return [step, acc];
      } else {
        throw new Error((who + (": invalid step " + formatSexp(step))));
      }
    } else if ((pairp(step) && al_truthy(properListP(step)))) {
      const hd = head(step);
      if ((pairp(hd) || al_truthy(validStepHeadSymP(hd)))) {
        return cons(hd, cons(acc, tail(step)));
      } else {
        throw new Error((who + (": invalid step head in " + formatSexp(step))));
      }
    } else {
      throw new Error((who + (": invalid step " + formatSexp(step))));
    }
  }

  /** Left-folds threading steps via thread-step to build the nested expansion of ->. */
  // local
  function threadFirstLoop(acc: unknown, steps: unknown): unknown {
    if ((steps === null)) {
      return acc;
    } else {
      return threadFirstLoop(threadStep(acc, head(steps), "->"), tail(steps));
    }
  }

  /** Rewrites each doto step to take the shared target gensym as its first argument in original order. */
  // local
  function dotoSteps(vsym: unknown, steps: unknown, acc: unknown): unknown {
    if ((steps === null)) {
      return reverse(acc);
    } else {
      return dotoSteps(vsym, tail(steps), cons(threadStep(vsym, head(steps), "doto"), acc));
    }
  }

  /** Pre-validates every (var expr) entry in a let-ok binding list before expansion. */
  // local
  function checkLetOkBnds(bnds: unknown): unknown {
    if ((bnds === null)) {
      return true;
    } else {
      const _b = checkBindingPair(head(bnds), "let-ok");
      return checkLetOkBnds(tail(bnds));
    }
  }

  /**
   * Expands let-ok into nested hygienic match forms that short-circuit on err/nil pairs or #(err _)
   * and unwrap ok/t payloads, raising a runtime error on any unrecognized result shape.
   */
  // local
  function expandLetOk(bnds: unknown, body: unknown, rgs: unknown, vgs: unknown, idx: unknown): unknown {
    if ((bnds === null)) {
      return seqBody(body);
    } else {
      const b = head(bnds);
      const var_ = head(b);
      const expr = nth(1n, b);
      const rsym = stringToSymbol((String(rgs) + ("_" + String(idx))));
      const vsym = stringToSymbol((String(vgs) + ("_" + String(idx))));
      const rest = expandLetOk(tail(bnds), body, rgs, vgs, (idx + 1n));
      return [sym("let"), [[rsym, expr]], [sym("if"), [sym("match"), rsym, [[sym("or"), [sym("cons"), [sym("quote"), sym("err")], sym("_")], [sym("cons"), null, sym("_")], [sym("vec"), [sym("quote"), sym("err")], sym("_")]], [sym("quote"), true]], [sym("_"), null]], rsym, [sym("let"), [[var_, [sym("match"), rsym, [[sym("cons"), [sym("quote"), sym("ok")], vsym], vsym], [[sym("cons"), true, vsym], vsym], [[sym("vec"), [sym("quote"), sym("ok")], vsym], vsym], [sym("_"), [sym("error"), "let-ok: expected ok/err result"]]]]], rest]]];
    }
  }

  /**
   * Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
   * and returning the tested value directly when a clause has no body forms.
   */
  // local
  function expandCondLet(clauses: unknown, tgs: unknown, idx: unknown): unknown {
    if ((clauses === null)) {
      return null;
    } else {
      const cl = head(clauses);
      const rem = tail(clauses);
      if (((pairp(cl) === null) || (properListP(cl) === null))) {
        throw new Error(("cond-let: invalid clause " + formatSexp(cl)));
      } else if ((symbolp(head(cl)) && al_equal(stringDowncase(String(head(cl))), "else"))) {
        if ((!(rem === null))) {
          throw new Error("cond-let: else clause must be last");
        } else {
          return seqBody(tail(cl));
        }
      } else if ((pairp(tail(cl)) === null)) {
        throw new Error(("cond-let: clause must be (var expr body...) or (else ...): " + formatSexp(cl)));
      } else {
        const var_ = head(cl);
        const expr = nth(1n, cl);
        const body = tail(tail(cl));
        if ((validBinderP(var_) === null)) {
          throw new Error(("cond-let: invalid binding variable " + formatSexp(var_)));
        } else {
          const tsym = stringToSymbol((String(tgs) + ("_" + String(idx))));
          const thenExpr = ((body === null) ? tsym : [sym("let"), [[var_, tsym]], seqBody(body)]);
          const elseExpr = expandCondLet(rem, tgs, (idx + 1n));
          return [sym("let"), [[tsym, expr]], [sym("if"), tsym, thenExpr, elseExpr]];
        }
      }
    }
  }

  /** Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate. */
  // local
  function expandSomeThread(x: unknown, forms: unknown, sgs: unknown, idx: unknown): unknown {
    if ((forms === null)) {
      return x;
    } else {
      const ssym = stringToSymbol((String(sgs) + ("_" + String(idx))));
      const stepExpr = threadStep(ssym, head(forms), "some->");
      const rest = tail(forms);
      const nextExpr = ((rest === null) ? stepExpr : expandSomeThread(stepExpr, rest, sgs, (idx + 1n)));
      return [sym("let"), [[ssym, x]], [sym("if"), ssym, nextExpr, null]];
    }
  }

  /** Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol. */
  // local
  function asThreadBindings(name: unknown, forms: unknown): unknown {
    if ((forms === null)) {
      return null;
    } else {
      return cons([name, head(forms)], asThreadBindings(name, tail(forms)));
    }
  }

  /** Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts. */
  // local
  function expandCondThread(acc: unknown, clauses: unknown, vgs: unknown, idx: unknown): unknown {
    if ((clauses === null)) {
      return acc;
    } else if ((tail(clauses) === null)) {
      throw new Error("cond->: expected an even number of test/form clauses");
    } else {
      const test = head(clauses);
      const step = head(tail(clauses));
      const rest = tail(tail(clauses));
      const stepExpr = threadStep(acc, step, "cond->");
      const branch = [sym("if"), test, stepExpr, acc];
      if ((rest === null)) {
        return branch;
      } else {
        const vsym = stringToSymbol((String(vgs) + ("_" + String(idx))));
        return [sym("let"), [[vsym, branch]], expandCondThread(vsym, rest, vgs, (idx + 1n))];
      }
    }
  }

  /** Pre-validates every (var expr) entry in an and-let* binding list before expansion. */
  // local
  function checkAndLetBnds(bnds: unknown): unknown {
    if ((bnds === null)) {
      return true;
    } else {
      const _b = checkBindingPair(head(bnds), "and-let*");
      return checkAndLetBnds(tail(bnds));
    }
  }

  /**
   * Builds the short-circuiting let/if chain for and-let*, yielding the last bound value when
   * body is empty or t when both bindings and body are empty.
   */
  // local
  function expandAndLet(bnds: unknown, body: unknown, vgs: unknown, idx: unknown, lastVsym: unknown): unknown {
    if ((bnds === null)) {
      if ((!(body === null))) {
        return seqBody(body);
      } else if ((lastVsym === null)) {
        return [sym("quote"), true];
      } else {
        return lastVsym;
      }
    } else {
      const b = head(bnds);
      const var_ = head(b);
      const expr = nth(1n, b);
      const vsym = stringToSymbol((String(vgs) + ("_" + String(idx))));
      const rem = tail(bnds);
      const rest = expandAndLet(rem, body, vgs, (idx + 1n), vsym);
      const thenExpr = (((rem === null) && (body === null)) ? vsym : [sym("let"), [[var_, vsym]], rest]);
      return [sym("let"), [[vsym, expr]], [sym("if"), vsym, thenExpr, null]];
    }
  }

  /** Evaluates body forms in sequence when cond is truthy and returns nil otherwise. */
  defmacro(when, null, ((body === null) ? quasiquote((al_truthy(unquote(cond)) ? null : null)) : ((tail(body) === null) ? quasiquote((al_truthy(unquote(cond)) ? unquote(head(body)) : null)) : quasiquote((al_truthy(unquote(cond)) ? unquoteSplicing(body) : null)))));

  /** Evaluates body forms in sequence only when cond is nil, returning nil when truthy. */
  defmacro(unless, null, ((body === null) ? quasiquote((al_truthy(unquote(cond)) ? null : null)) : ((tail(body) === null) ? quasiquote((al_truthy(unquote(cond)) ? null : unquote(head(body)))) : quasiquote((al_truthy(unquote(cond)) ? null : unquoteSplicing(body))))));

  /**
   * Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
   * or evaluates the optional single else expression (default nil) otherwise.
   */
  defmacro(ifLet, bnd(then, _rest, else_), (() => {
    const _ok = checkBindingPair(bnd, "if-let");
    if ((pairp(else_) && pairp(tail(else_)))) {
      throw new Error("if-let: expected at most 1 else expression");
    } else {
      const elseExpr = ((else_ === null) ? null : head(else_));
      return quasiquote((() => {
    const val_ = unquote(nth(1n, bnd));
    if (al_truthy(val_)) {
      const unquote: Car<Bnd> = val_;
      return unquote(then);
    } else {
      return unquote(elseExpr);
    }
  })());
    }
  })());

  /** Evaluates the binding expression once and runs body with the var bound when truthy, else nil. */
  defmacro(whenLet, bnd(_rest, body), (() => {
    const _ok = checkBindingPair(bnd, "when-let");
    if ((body === null)) {
      return quasiquote((() => {
    const val_ = unquote(nth(1n, bnd));
    if (al_truthy(val_)) {
      return null;
    } else {
      return null;
    }
  })());
    } else if ((tail(body) === null)) {
      return quasiquote((() => {
    const val_ = unquote(nth(1n, bnd));
    if (al_truthy(val_)) {
      const unquote: Car<Bnd> = val_;
      return unquote(head(body));
    } else {
      return null;
    }
  })());
    } else {
      return quasiquote((() => {
    const val_ = unquote(nth(1n, bnd));
    if (al_truthy(val_)) {
      const unquote: Car<Bnd> = val_;
      return unquoteSplicing(body);
    } else {
      return null;
    }
  })());
    }
  })());

  /** Thread-first macro: pipes x as the first argument through each successive step form or symbol. */
  defmacro(to, x(_rest, steps), threadFirstLoop(x, steps));

  /** Evaluates expr once, threads it as the first argument into each step, and returns that original value. */
  defmacro(doto, expr(_rest, steps), ((steps === null) ? expr : (() => {
    const vs = quasiquote(v_);
    const forms = dotoSteps(vs, steps, null);
    return quasiquote((() => {
    const unquote: Vs = unquote(expr);
    unquoteSplicing(forms);
    return unquote(vs);
  })());
  })()));

  /** Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values. */
  defmacro(letOk, bnds(_rest, body), ((properListP(bnds) === null) ? (() => { throw new Error("let-ok: bindings must be a proper list"); })() : (() => {
    const _ok = checkLetOkBnds(bnds);
    return expandLetOk(bnds, body, quasiquote(r_), quasiquote(v_), 0n);
  })()));

  /** Sequential conditional binding form executing the first truthy clause, with optional final (else ...). */
  defmacro(condLet, _rest(clauses), expandCondLet(clauses, quasiquote(t_), 0n));

  /** Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil. */
  defmacro(someTo, x(_rest, forms), ((properListP(forms) === null) ? (() => { throw new Error("some->: steps must be a proper list"); })() : expandSomeThread(x, forms, quasiquote(s_), 0n)));

  /** Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot. */
  defmacro(asTo, expr(name, _rest, forms), ((validBinderP(name) === null) ? (() => { throw new Error(("as->: invalid binding variable " + formatSexp(name))); })() : ((properListP(forms) === null) ? (() => { throw new Error("as->: forms must be a proper list"); })() : ((forms === null) ? expr : quasiquote((() => {
    const unquote: Name = unquote(expr);
    const unquoteSplicing = asThreadBindings(name, forms);
    return unquote(name);
  })())))));

  /** Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy. */
  defmacro(condTo, expr(_rest, clauses), ((properListP(clauses) === null) ? (() => { throw new Error("cond->: clauses must be a proper list"); })() : ((clauses === null) ? expr : (() => {
    const vgs = quasiquote(v_);
    const v0 = stringToSymbol((String(vgs) + "_0"));
    return [sym("let"), [[v0, expr]], expandCondThread(v0, clauses, vgs, 1n)];
  })())));

  /**
   * SRFI-2 style short-circuiting sequential let*.
   * Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
   * immediately without evaluating remaining bindings or body.
   * When all bindings are truthy:
   *   - non-empty body -> evaluates (progn ,@body)
   *   - empty body, non-empty bindings -> returns the last bound var's value
   *   - empty bindings and empty body -> returns t
   */
  defmacro(andLetStar, bindings(_rest, body), ((properListP(bindings) === null) ? (() => { throw new Error("and-let*: bindings must be a proper list"); })() : ((properListP(body) === null) ? (() => { throw new Error("and-let*: body must be a proper list"); })() : (() => {
    const _ok = checkAndLetBnds(bindings);
    return expandAndLet(bindings, body, quasiquote(a_), 0n, null);
  })())));

}

