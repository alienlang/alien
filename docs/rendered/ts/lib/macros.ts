// [Alien pure view (ts) | 28 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
  // export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*, let-result, let-some, newtype, do-with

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
      const low = stringDowncase(al_str(s));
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
      } else if (al_truthy(stringEqAt(low, 0n, "__xa_"))) {
        return null;
      } else if (al_truthy(stringEqAt(low, 0n, "__xam_"))) {
        return null;
      } else if (al_truthy(stringEqAt(low, 0n, "xa-std-"))) {
        return null;
      } else {
        return true;
      }
    }
  }

  /** Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'. */
  // local
  function validBinderP(s: unknown): unknown {
    return (al_truthy(validSymP(s)) ? al_bool((stringFind(al_str(s), "/", 0n) < 0n)) : null);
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
    if ((pairp(bnd) &&
      pairp(tail(bnd)) &&
      (tail(tail(bnd)) === null) &&
      al_truthy(validBinderP(head(bnd))))) {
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

  /** Prepends the reversed steps to the final target form in a single pass. */
  // local
  function dotoBody(rev: unknown, tail_2: unknown): unknown {
    if ((rev === null)) {
      return tail_2;
    } else {
      return dotoBody(tail(rev), cons(head(rev), tail_2));
    }
  }

  /** Rewrites each doto step in source order, then builds the body ending in the shared target. */
  // local
  function dotoSteps(vsym: unknown, steps: unknown, acc: unknown): unknown {
    if ((steps === null)) {
      return dotoBody(acc, [vsym]);
    } else {
      return dotoSteps(vsym, tail(steps), cons(threadStep(vsym, head(steps), "doto"), acc));
    }
  }

  /** Classifies each legacy result once, preserving the original error and evaluating each initializer once. */
  // local
  function expandLetOk(bnds: unknown, body: unknown, rgs: unknown, vgs: unknown, idx: unknown): unknown {
    if ((bnds === null)) {
      return seqBody(body);
    } else {
      const b = head(bnds);
      const rsym = stringToSymbol((al_str(rgs) + "_" + al_str(idx)));
      const rest = expandLetOk(tail(bnds), body, rgs, vgs, (idx + 1n));
      return [
        sym("let"),
        [[rsym, head(tail(b))]],
        [
          sym("match"),
          rsym,
          [
            [
              sym("or"),
              [sym("cons"), [sym("quote"), sym("ok")], vgs],
              [sym("cons"), true, vgs],
              [sym("vec"), [sym("quote"), sym("ok")], vgs]
            ],
            [sym("let"), [[head(b), vgs]], rest]
          ],
          [
            [
              sym("or"),
              [sym("cons"), [sym("quote"), sym("err")], sym("_")],
              [sym("cons"), null, sym("_")],
              [sym("vec"), [sym("quote"), sym("err")], sym("_")]
            ],
            rsym
          ],
          [sym("_"), [sym("error"), "let-ok: expected ok/err result"]]
        ]
      ];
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
      } else if ((symbolp(head(cl)) && al_equal(stringDowncase(al_str(head(cl))), "else"))) {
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
          const tsym = stringToSymbol((al_str(tgs) + ("_" + al_str(idx))));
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
      const ssym = stringToSymbol((al_str(sgs) + ("_" + al_str(idx))));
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
        const vsym = stringToSymbol((al_str(vgs) + ("_" + al_str(idx))));
        return [sym("let"), [[vsym, branch]], expandCondThread(vsym, rest, vgs, (idx + 1n))];
      }
    }
  }

  /** Pre-validates every (var expr) entry in a binding list for a named macro before expansion. */
  // local
  function checkBndsFor(bnds: unknown, who: unknown): unknown {
    if ((bnds === null)) {
      return true;
    } else {
      const _b = checkBindingPair(head(bnds), who);
      return checkBndsFor(tail(bnds), who);
    }
  }

  /** Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors. */
  // local
  function validFnSymP(s: unknown): unknown {
    if ((validSymP(s) === null)) {
      return null;
    } else {
      const low = stringDowncase(al_str(s));
      return (
        al_bool((!(al_equal(low, "_")))) &&
        (
          al_bool((stringFind(low, "|", 0n) >= 0n)) ||
          al_bool((stringFind(
            "|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/newtype|macros/do-with|",
            ("|" + (low + "|")),
            0n
          ) < 0n))
        )
      );
    }
  }

  /**
   * Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
   * validating constructor symbols, proper-list bindings, and non-empty body.
   */
  // local
  function parseAdtLet(arg1: unknown, rest: unknown, defC1: unknown, defC2: unknown, who: unknown): unknown {
    const hc = (
      pairp(arg1) &&
      (
        symbolp(head(arg1)) &&
        (pairp(tail(arg1)) && (symbolp(nth(1n, arg1)) && al_bool((tail(tail(arg1)) === null))))
      )
    );
    const c1 = (al_truthy(hc) ? head(arg1) : stringToSymbol(defC1));
    const c2 = (al_truthy(hc) ? nth(1n, arg1) : stringToSymbol(defC2));
    const bnds = (
      al_truthy(hc)
        ? (
          pairp(rest)
            ? head(rest)
            : (() => { throw new Error((who + ": expected bindings and body")); })()
        )
        : arg1
    );
    const body = (al_truthy(hc) ? tail(rest) : rest);
    if ((al_truthy(hc) && (!(al_truthy(validFnSymP(c1)) && al_truthy(validFnSymP(c2)))))) {
      throw new Error((who + ": invalid constructor pair " + formatSexp(arg1)));
    } else if ((al_truthy(hc) && al_equal(stringDowncase(al_str(c1)), stringDowncase(al_str(c2))))) {
      throw new Error((who + ": constructor pair must be distinct " + formatSexp(arg1)));
    } else if ((properListP(bnds) === null)) {
      throw new Error((who + ": bindings must be a proper list"));
    } else if ((properListP(body) === null)) {
      throw new Error((who + ": body must be a proper list"));
    } else if ((body === null)) {
      throw new Error((who + ": expected body"));
    } else {
      const _ok = checkBndsFor(bnds, who);
      return [c1, c2, bnds, body];
    }
  }

  /** Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor. */
  // local
  function expandLetResult(bnds: unknown, body: unknown, rgs: unknown, idx: unknown, okCtor: unknown, errCtor: unknown): unknown {
    if ((bnds === null)) {
      return seqBody(body);
    } else {
      const b = head(bnds);
      const var_ = head(b);
      const expr = nth(1n, b);
      const rsym = stringToSymbol((al_str(rgs) + ("_" + al_str(idx))));
      const rest = expandLetResult(tail(bnds), body, rgs, (idx + 1n), okCtor, errCtor);
      return [
        sym("let"),
        [[rsym, expr]],
        [sym("match"), rsym, [[errCtor, sym("_")], rsym], adtLetSuccessArm(okCtor, var_, rsym, rest)]
      ];
    }
  }

  /** Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor. */
  // local
  function expandLetSome(bnds: unknown, body: unknown, ogs: unknown, idx: unknown, someCtor: unknown, noneCtor: unknown): unknown {
    if ((bnds === null)) {
      return seqBody(body);
    } else {
      const b = head(bnds);
      const var_ = head(b);
      const expr = nth(1n, b);
      const osym = stringToSymbol((al_str(ogs) + ("_" + al_str(idx))));
      const rest = expandLetSome(tail(bnds), body, ogs, (idx + 1n), someCtor, noneCtor);
      return [
        sym("let"),
        [[osym, expr]],
        [sym("match"), osym, [[noneCtor], osym], adtLetSuccessArm(someCtor, var_, osym, rest)]
      ];
    }
  }

  /**
   * Expands only the required short-circuit checks. A user binding can be the test itself because nil is
   * returned unconditionally on failure. A final body-less initializer is already the result.
   */
  // local
  function expandAndLet(bnds: unknown, body: unknown): unknown {
    if ((bnds === null)) {
      if ((body === null)) {
        return [sym("quote"), true];
      } else {
        return seqBody(body);
      }
    } else {
      const b = head(bnds);
      const rem = tail(bnds);
      const var_ = head(b);
      if (((rem === null) && (body === null))) {
        return head(tail(b));
      } else {
        return [sym("let"), [b], [sym("if"), var_, expandAndLet(rem, body), null]];
      }
    }
  }

  /** Checks that a symbol is a legal user type or type-parameter name, excluding builtins and '_'. */
  // local
  function validTypeIdentP(s: unknown): unknown {
    return (
      al_truthy(validBinderP(s))
        ? (() => {
          const low = stringDowncase(al_str(s));
          return (
            al_bool((stringFind(low, "|", 0n) >= 0n)) ||
            al_bool((stringFind(
              "|any|t|nil|_|?|or|tuple|future|i64|int|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|data|type|module|import|",
              ("|" + (low + "|")),
              0n
            ) < 0n))
          );
        })()
        : null
    );
  }

  /** Validates generic newtype type parameters and rejects duplicates (case-insensitively, including the type name). */
  // local
  function checkNewtypeTparams(ps: unknown, seen: unknown): unknown {
    if ((ps === null)) {
      return true;
    } else {
      const tp = head(ps);
      const low = (
        al_truthy(validTypeIdentP(tp))
          ? stringDowncase(al_str(tp))
          : (() => { throw new Error(("newtype: invalid type parameter " + formatSexp(tp))); })()
      );
      if (al_truthy(member(low, seen))) {
        throw new Error(("newtype: duplicate type parameter " + formatSexp(tp)));
      } else {
        return checkNewtypeTparams(tail(ps), cons(low, seen));
      }
    }
  }

  /** Validates a newtype header as either a plain type identifier or (Name tp1 ...) with >=1 unique type params. */
  // local
  function checkNewtypeHdr(hdr: unknown): unknown {
    if (symbolp(hdr)) {
      if (al_truthy(validTypeIdentP(hdr))) {
        return true;
      } else {
        throw new Error(("newtype: invalid type name " + formatSexp(hdr)));
      }
    } else if ((pairp(hdr) && al_truthy(properListP(hdr)) && al_truthy(validTypeIdentP(head(hdr))))) {
      if (pairp(tail(hdr))) {
        return checkNewtypeTparams(tail(hdr), [stringDowncase(al_str(head(hdr)))]);
      } else {
        throw new Error(("newtype: generic type header expects at least 1 type parameter " + formatSexp(hdr)));
      }
    } else {
      throw new Error(("newtype: invalid type header " + formatSexp(hdr)));
    }
  }

  /** Permits base type symbols including qualified module types and !-prefixed linear types while rejecting '_'. */
  // local
  function validTypeSymP(s: unknown): unknown {
    return (
      symbolp(s)
        ? (() => {
          const low = stringDowncase(al_str(s));
          const n = al_len(low);
          return (
            (n > 0n)
              ? (
                (!(al_equal(low, "_")))
                  ? (
                    (!(al_at(low, 0n) === 47n))
                      ? (
                        (!(al_at(low, (n - 1n)) === 47n))
                          ? (
                            (al_at(low, 0n) === 33n)
                              ? (
                                (n > 1n)
                                  ? (() => {
                                    const base = al_sub(low, 1n, n);
                                    const p = tryParseLisp(base);
                                    return (
                                      (!(al_equal(base, "_")))
                                        ? (
                                          (!(al_at(base, 0n) === 47n))
                                            ? (
                                              al_eq(al_at(p, 0n), sym("ok"))
                                                ? (al_equal(al_at(p, 1n), [stringToSymbol(base)]) ? validSymP(stringToSymbol(base)) : null)
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    );
                                  })()
                                  : null
                              )
                              : validSymP(s)
                          )
                          : null
                      )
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

  /** Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely. */
  // local
  function doWithShadowedP(bfLow: unknown, bnds: unknown): unknown {
    if (((bnds === null) || (tail(bnds) === null))) {
      return null;
    } else {
      return (
        al_equal(stringDowncase(al_str(head(head(bnds)))), bfLow)
          ? true
          : doWithShadowedP(bfLow, tail(bnds))
      );
    }
  }

  /** Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards. */
  // local
  function expandDoWith(bf: unknown, bnds: unknown, body: unknown, dgs: unknown, idx: unknown): unknown {
    if ((bnds === null)) {
      return seqBody(body);
    } else {
      const b = head(bnds);
      const var_ = head(b);
      const p = (al_equal(al_str(var_), "_") ? stringToSymbol((al_str(dgs) + ("_" + al_str(idx)))) : var_);
      const k = [sym("lambda"), [p], expandDoWith(bf, tail(bnds), body, dgs, (idx + 1n))];
      return [bf, nth(1n, b), k];
    }
  }

  /** Evaluates body forms in sequence when cond is truthy and returns nil otherwise. */
  // macro
  export function when(cond: unknown, ...body: readonly unknown[]): unknown {
    return [sym("if"), cond, seqBody(body), null];
  }

  /** Evaluates body forms in sequence only when cond is nil, returning nil when truthy. */
  // macro
  export function unless(cond: unknown, ...body: readonly unknown[]): unknown {
    return [sym("if"), cond, null, seqBody(body)];
  }

  /**
   * Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
   * or evaluates the optional single else expression (default nil) otherwise.
   */
  // macro
  export function ifLet(bnd: unknown, then: unknown, ...else_: readonly unknown[]): unknown {
    const _ok = checkBindingPair(bnd, "if-let");
    if ((pairp(else_) && pairp(tail(else_)))) {
      throw new Error("if-let: expected at most 1 else expression");
    } else {
      const elseExpr = ((else_ === null) ? null : head(else_));
      return [sym("let"), [[sym("val#"), nth(1n, bnd)]], [sym("if"), sym("val#"), [sym("let"), [[head(bnd), sym("val#")]], then], elseExpr]];
    }
  }

  /** Evaluates the binding expression once and runs body with the var bound when truthy, else nil. */
  // macro
  export function whenLet(bnd: unknown, ...body: readonly unknown[]): unknown {
    const _ok = checkBindingPair(bnd, "when-let");
    const val = sym("val#");
    const then = ((body === null) ? null : [sym("let"), [[head(bnd), val]], seqBody(body)]);
    return [sym("let"), [[val, head(tail(bnd))]], [sym("if"), val, then, null]];
  }

  /** Thread-first macro: pipes x as the first argument through each successive step form or symbol. */
  // macro
  export function to(x: unknown, ...steps: readonly unknown[]): unknown {
    return threadFirstLoop(x, steps);
  }

  /** Evaluates expr once, threads it as the first argument into each step, and returns that original value. */
  // macro
  export function doto(expr: unknown, ...steps: readonly unknown[]): unknown {
    if ((steps === null)) {
      return expr;
    } else {
      const vs = sym("v#");
      const forms = dotoSteps(vs, steps, null);
      return cons(sym("let"), cons([[vs, expr]], forms));
    }
  }

  /** Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values. */
  // macro
  export function letOk(bnds: unknown, ...body: readonly unknown[]): unknown {
    if ((properListP(bnds) === null)) {
      throw new Error("let-ok: bindings must be a proper list");
    } else {
      const _ok = checkBndsFor(bnds, "let-ok");
      return expandLetOk(bnds, body, sym("r#"), sym("v#"), 0n);
    }
  }

  /** Sequential conditional binding form executing the first truthy clause, with optional final (else ...). */
  // macro
  export function condLet(...clauses: readonly unknown[]): unknown {
    return expandCondLet(clauses, sym("t#"), 0n);
  }

  /** Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil. */
  // macro
  export function someTo(x: unknown, ...forms: readonly unknown[]): unknown {
    if ((properListP(forms) === null)) {
      throw new Error("some->: steps must be a proper list");
    } else {
      return expandSomeThread(x, forms, sym("s#"), 0n);
    }
  }

  /** Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot. */
  // macro
  export function asTo(expr: unknown, name: unknown, ...forms: readonly unknown[]): unknown {
    if ((validBinderP(name) === null)) {
      throw new Error(("as->: invalid binding variable " + formatSexp(name)));
    } else if ((properListP(forms) === null)) {
      throw new Error("as->: forms must be a proper list");
    } else if ((forms === null)) {
      return expr;
    } else {
      return [sym("let*"), [[name, expr], ...(asThreadBindings(name, forms))], name];
    }
  }

  /** Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy. */
  // macro
  export function condTo(expr: unknown, ...clauses: readonly unknown[]): unknown {
    if ((properListP(clauses) === null)) {
      throw new Error("cond->: clauses must be a proper list");
    } else if ((clauses === null)) {
      return expr;
    } else {
      const vgs = sym("v#");
      const v0 = stringToSymbol((al_str(vgs) + "_0"));
      return [sym("let"), [[v0, expr]], expandCondThread(v0, clauses, vgs, 1n)];
    }
  }

  /**
   * SRFI-2 style short-circuiting sequential let*.
   * Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
   * immediately without evaluating remaining bindings or body.
   * When all bindings are truthy:
   *   - non-empty body -> evaluates (progn ,@body)
   *   - empty body, non-empty bindings -> returns the last bound var's value
   *   - empty bindings and empty body -> returns t
   */
  // macro
  export function andLetStar(bindings: unknown, ...body: readonly unknown[]): unknown {
    if ((properListP(bindings) === null)) {
      throw new Error("and-let*: bindings must be a proper list");
    } else if ((properListP(body) === null)) {
      throw new Error("and-let*: body must be a proper list");
    } else {
      const _ok = checkBndsFor(bindings, "and-let*");
      return expandAndLet(bindings, body);
    }
  }

  /**
   * Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
   * or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
   */
  // macro
  export function letResult(arg1: unknown, ...rest: readonly unknown[]): unknown {
    const p = parseAdtLet(arg1, rest, "result/Ok", "result/Err", "let-result");
    return expandLetResult(nth(2n, p), nth(3n, p), sym("r#"), 0n, nth(0n, p), nth(1n, p));
  }

  /**
   * Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
   * or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
   */
  // macro
  export function letSome(arg1: unknown, ...rest: readonly unknown[]): unknown {
    const p = parseAdtLet(arg1, rest, "result/Some", "result/None", "let-some");
    return expandLetSome(nth(2n, p), nth(3n, p), sym("o#"), 0n, nth(0n, p), nth(1n, p));
  }

  /**
   * Defines a zero-overhead nominal single-field struct wrapper (top-level only; inside (module ...),
   * write (struct Name ((field BaseType))) directly since modules expand before user macros).
   */
  // macro
  export function newtype(hdr: unknown, baseType: unknown, ...rest: readonly unknown[]): unknown {
    const _h = checkNewtypeHdr(hdr);
    const _t = (
      (al_truthy(validTypeSymP(baseType)) ||
        (pairp(baseType) &&
          al_truthy(properListP(baseType)) &&
          al_truthy(validTypeSymP(head(baseType))) &&
          pairp(tail(baseType))))
        ? true
        : (() => { throw new Error(("newtype: invalid base type " + formatSexp(baseType))); })()
    );
    const field = ((rest === null) ? sym("val") : ((pairp(rest) && (tail(rest) === null)) ? (() => {
      const f = head(rest);
      if ((al_truthy(validBinderP(f)) &&
        (!(al_equal(al_str(f), "_"))) &&
        (!(al_equal(stringDowncase(al_str(f)), "p"))))) {
        return f;
      } else {
        throw new Error(("newtype: invalid field name " + formatSexp(f)));
      }
    })() : (() => { throw new Error("newtype: expected (newtype Name BaseType [field-name])"); })()));
    return [sym("struct"), hdr, [[field, baseType]]];
  }

  /**
   * Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
   * direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
   */
  // macro
  export function doWith(bindFn: unknown, bindings: unknown, ...body: readonly unknown[]): unknown {
    if ((!(al_truthy(validFnSymP(bindFn)) || (pairp(bindFn) && al_truthy(properListP(bindFn)))))) {
      throw new Error(("do-with: invalid bind function " + formatSexp(bindFn)));
    } else if ((properListP(bindings) === null)) {
      throw new Error("do-with: bindings must be a proper list");
    } else if ((properListP(body) === null)) {
      throw new Error("do-with: body must be a proper list");
    } else if ((body === null)) {
      throw new Error("do-with: expected body");
    } else {
      const _bs = checkBndsFor(bindings, "do-with");
      if ((bindings === null)) {
        return [sym("let"), [[sym("bf#"), bindFn]], seqBody(body)];
      } else if ((symbolp(bindFn) && (doWithShadowedP(stringDowncase(al_str(bindFn)), bindings) === null))) {
        return expandDoWith(bindFn, bindings, body, sym("d#"), 0n);
      } else {
        const bfsym = sym("bf#");
        return [sym("let"), [[bfsym, bindFn]], expandDoWith(bfsym, bindings, body, sym("d#"), 0n)];
      }
    }
  }

  /** Emits the success arm, binding '_' lexically instead of treating it as a match wildcard. */
  // local
  function adtLetSuccessArm(ctor: unknown, var_: unknown, scrutinee: unknown, rest: unknown): unknown {
    if (al_eq(var_, sym("_"))) {
      const payload = stringToSymbol((al_str(scrutinee) + "_value"));
      return [[ctor, payload], [sym("let"), [[var_, payload]], rest]];
    } else {
      return [[ctor, var_], rest];
    }
  }

}

