// [Alien pure view (ts) | 180 fns, 0 structs | 0 effectful]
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding. */
export function xaQqConstP(e: unknown): unknown {
  return (
    al_bool((e === null)) ||
    (
      al_eq(e, true) ||
      (
        numberp(e) ||
        (
          stringp(e) ||
          (
            pairp(e) &&
            (al_eq(head(e), sym("quote")) && (pairp(tail(e)) && al_bool((tail(tail(e)) === null))))
          )
        )
      )
    )
  );
}

/** Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding. */
export function xaQqConstVal(e: unknown): unknown {
  if ((pairp(e) && al_eq(head(e), sym("quote")))) {
    return nth(1n, e);
  } else {
    return e;
  }
}

/**
 * Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
 * args) or `append`.
 */
export function xaQqMkCons(a: unknown, b: unknown): unknown {
  if ((al_truthy(xaQqConstP(a)) && al_truthy(xaQqConstP(b)))) {
    return [sym("quote"), cons(xaQqConstVal(a), xaQqConstVal(b))];
  } else if ((b === null)) {
    return [sym("list"), a];
  } else if ((pairp(b) && al_eq(head(b), sym("list")) && (xaListLen(tail(b)) < 64n))) {
    return cons(sym("list"), cons(a, tail(b)));
  } else if ((pairp(b) && al_eq(head(b), sym("list")))) {
    return [sym("append"), [sym("list"), a], b];
  } else if ((pairp(b) &&
    al_eq(head(b), sym("append")) &&
    pairp(tail(b)) &&
    pairp(tail(tail(b))) &&
    (tail(tail(tail(b))) === null) &&
    pairp(nth(1n, b)) &&
    al_eq(head(nth(1n, b)), sym("list")))) {
    if ((xaListLen(tail(nth(1n, b))) < 64n)) {
      return [sym("append"), cons(sym("list"), cons(a, tail(nth(1n, b)))), nth(2n, b)];
    } else {
      return [sym("append"), [sym("list"), a], b];
    }
  } else if ((pairp(b) && al_eq(head(b), sym("append")))) {
    return [sym("append"), [sym("list"), a], b];
  } else if ((pairp(b) &&
    al_eq(head(b), sym("quote")) &&
    pairp(tail(b)) &&
    (tail(tail(b)) === null) &&
    al_truthy(xaProperListP(nth(1n, b))))) {
    return [sym("append"), [sym("list"), a], b];
  } else {
    return [sym("cons"), a, b];
  }
}

/** Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand. */
export function xaQqOneArgP(tl: unknown): unknown {
  return (pairp(tl) && al_bool((tail(tl) === null)));
}

/** Converts a raw vector into a list of its elements for quasiquote lowering. */
export function xaQqVecToList(v: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaQqVecToList(v, (i - 1n), cons(al_vec_ref(v, i), acc));
  }
}

/**
 * Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
 * element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
 */
export function xaQqVecEval(elems: unknown, depth: unknown, kstk: unknown): unknown {
  if ((elems === null)) {
    return xaQqCont(null, kstk);
  } else {
    const el = head(elems);
    const rest = tail(elems);
    if ((al_equal(depth, 0n) &&
      pairp(el) &&
      symbolp(head(el)) &&
      al_equal(stringDowncase(al_str(head(el))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(el)) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else {
        return xaQqVecEval(rest, 0n, cons([2n, nth(1n, el)], kstk));
      }
    } else {
      return xaQqEval(el, depth, cons([5n, rest, depth], kstk));
    }
  }
}

/** Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates. */
export function xaQqEval(form: unknown, depth: unknown, kstk: unknown): unknown {
  if (vecp(form)) {
    return xaQqVecEval(xaQqVecToList(form, (al_len(form) - 1n), null), depth, cons([4n, null], kstk));
  } else if ((pairp(form) === null)) {
    const lit = (
      ((form === null) || al_eq(form, true) || numberp(form) || stringp(form))
        ? form
        : [sym("quote"), form]
    );
    return xaQqCont(lit, kstk);
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
      if ((xaProperListP(tl) === null)) {
        throw new Error("Malformed vector literal");
      } else {
        return xaQqVecEval(tl, depth, cons([4n, null], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed unquote: expects 1 argument");
      } else if (al_equal(depth, 0n)) {
        return xaQqCont(head(tl), kstk);
      } else {
        return xaQqEval(head(tl), (depth - 1n), cons([3n, sym("unquote")], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote-splicing"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else if (al_equal(depth, 0n)) {
        throw new Error("unquote-splicing (,@) only valid inside list quasiquote");
      } else {
        return xaQqEval(head(tl), (depth - 1n), cons([3n, sym("unquote-splicing")], kstk));
      }
    } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "quasiquote"))) {
      if ((xaQqOneArgP(tl) === null)) {
        throw new Error("Malformed quasiquote: expects 1 argument");
      } else {
        return xaQqEval(head(tl), (depth + 1n), cons([3n, sym("quasiquote")], kstk));
      }
    } else if ((al_equal(depth, 0n) &&
      pairp(hd) &&
      symbolp(head(hd)) &&
      al_equal(stringDowncase(al_str(head(hd))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(hd)) === null)) {
        throw new Error("Malformed unquote-splicing: expects 1 argument");
      } else {
        return xaQqEval(tl, 0n, cons([2n, nth(1n, hd)], kstk));
      }
    } else {
      return xaQqEval(hd, depth, cons([0n, tl, depth], kstk));
    }
  }
}

/** Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds. */
export function xaQqCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      return xaQqEval(nth(1n, fr), nth(2n, fr), cons([1n, val], rem));
    } else if (al_equal(kind, 1n)) {
      return xaQqCont(xaQqMkCons(nth(1n, fr), val), rem);
    } else if (al_equal(kind, 2n)) {
      const spl = xaQqSpliceChk(nth(1n, fr));
      return xaQqCont(((val === null) ? spl : [sym("append"), spl, val]), rem);
    } else if (al_equal(kind, 4n)) {
      const vres = (
        al_truthy(xaQqConstP(val))
          ? cons(sym("__xa_vec_lit"), xaQqConstVal(val))
          : [sym("apply"), sym("vec"), val]
      );
      return xaQqCont(vres, rem);
    } else if (al_equal(kind, 5n)) {
      return xaQqVecEval(nth(1n, fr), nth(2n, fr), cons([1n, val], rem));
    } else {
      return xaQqCont(xaQqMkCons([sym("quote"), nth(1n, fr)], xaQqMkCons(val, null)), rem);
    }
  }
}

/** run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval */
export function xaQqSpliceChk(x: unknown): unknown {
  return [
    sym("let"),
    [[sym("__xa_qs"), x]],
    [
      sym("if"),
      [sym("xa-std-proper-list-p"), sym("__xa_qs")],
      sym("__xa_qs"),
      [
        sym("error"),
        [sym("cat"), "unquote-splicing: expected proper list, got ", [sym("format-sexp"), sym("__xa_qs")]]
      ]
    ]
  ];
}

/** Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`. */
export function xaQqExpandArgs(args: unknown): unknown {
  if ((xaQqOneArgP(args) === null)) {
    throw new Error("Malformed quasiquote: expects 1 argument");
  } else {
    return xaQqEval(head(args), 0n, null);
  }
}

/** Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST. */
export function xaMacRwQq(args: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  const form = xaQqExpandArgs(args);
  const _sbx = xaMacSbxChk(form, stbl);
  return xaMacRwEval(form, kstk, stbl, gid);
}

/**
 * Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
 * `par-let`, `->>`, and `map`.
 */
export function xaMacRwEval(expr: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaMacRwCont(expr, kstk, stbl, gid);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaMacRwList(expr, kstk, stbl, gid);
    } else {
      const hn = stringDowncase(al_str(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacRwCont(expr, kstk, stbl, gid);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        return xaMacRwLet(hd, args, kstk, stbl, gid);
      } else if (al_equal(hn, "par-let")) {
        return xaMacRwParLet(args, kstk, stbl, gid);
      } else if (al_equal(hn, "future")) {
        return xaMacRwFuture(args, kstk, stbl, gid);
      } else if (al_equal(hn, "->>")) {
        return xaMacRwThread(args, kstk, stbl, gid);
      } else if (al_equal(hn, "quasiquote")) {
        return xaMacRwQq(args, kstk, stbl, gid);
      } else if (al_equal(hn, "unquote")) {
        throw new Error("Syntax error: unquote outside quasiquote");
      } else if (al_equal(hn, "unquote-splicing")) {
        throw new Error("Syntax error: unquote-splicing outside quasiquote");
      } else if (al_equal(hn, "cond")) {
        return xaMacRwCond(hd, args, kstk, stbl, gid);
      } else if (al_equal(hn, "lambda")) {
        const lh = xaParseLambdaHdr(args);
        const pfx = (al_truthy(nth(2n, lh)) ? [hd, nth(0n, lh), sym("->"), nth(3n, lh)] : [hd, nth(0n, lh)]);
        return xaMacRwList(nth(4n, lh), cons([1n, pfx], kstk), stbl, gid);
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        const nhd = (al_equal(hn, "bind") ? sym("mv-let") : hd);
        return xaMacRwList(tail(args), cons([1n, [nhd, head(args)]], kstk), stbl, gid);
      } else if (al_equal(hn, "__xa_setq")) {
        return xaMacRwList(tail(args), cons([1n, [hd, head(args)]], kstk), stbl, gid);
      } else if (al_equal(hn, "case")) {
        return xaMacRwEval(head(args), cons([5n, hd, tail(args)], kstk), stbl, gid);
      } else if (al_equal(hn, "match")) {
        return xaMacRwEval(head(args), cons([6n, tail(args)], kstk), stbl, gid);
      } else if (al_truthy(xaStrIn(hn, "if-some", "when-some", "if-match", "when-match"))) {
        const bf = xaMpatBindingForm(hn, args, gid);
        return xaMacRwEval(head(bf), kstk, stbl, tail(bf));
      } else if (al_equal(hn, "recv-match")) {
        const parsed = xaMacParseRecvRaw(args, null, null, null);
        return xaMacRwClauses(xaMacRecvToClauses(parsed), cons([9n], kstk), stbl, gid);
      } else if ((al_equal(hn, "map") && al_truthy(xaMacEvenLenP(args)))) {
        if ((args === null)) {
          return xaMacRwCont([sym("make-map")], kstk, stbl, gid);
        } else {
          return xaMacRwList(args, cons([8n], kstk), stbl, gid);
        }
      } else {
        return xaMacRwList(args, cons([1n, [hd]], kstk), stbl, gid);
      }
    }
  }
}

/**
 * Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
 * parallel thunks.
 */
export function xaMacRwCont(val: unknown, kstk: unknown, stbl: unknown, gid: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, gid);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        return xaMacRwEval(head(todo), cons([0n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 1n)) {
      return xaMacRwCont(xaAppendFast(nth(1n, fr), val), rem, stbl, gid);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const tinfo = nth(6n, fr);
      const bval = ((tinfo === null) ? val : [sym("__xa_uniq"), head(tinfo), val, [sym("quote"), tail(tinfo)]]);
      const ndone = cons([nth(5n, fr), bval], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaMacRwList(body, cons([1n, [hd, reverse(ndone)]], rem), stbl, gid);
      } else {
        const bn = head(btodo);
        return xaMacRwEval(nth(1n, bn), cons([2n, hd, ndone, tail(btodo), body, xaMacBndVar(bn), xaMacRwBndTypeIn(bn, stbl)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        return xaMacRwList(head(todo), cons([3n, ndone, tail(todo)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaMacRwCont(reverse(ndone), rem, stbl, gid);
      } else {
        const nxt = head(todo);
        return xaMacRwList(tail(nxt), cons([4n, ndone, tail(todo), head(nxt)], rem), stbl, gid);
      }
    } else if (al_equal(kind, 5n)) {
      return xaMacRwClauses(nth(2n, fr), cons([1n, [nth(1n, fr), val]], rem), stbl, gid);
    } else if (al_equal(kind, 6n)) {
      return xaMacRwClauses(nth(1n, fr), cons([7n, val], rem), stbl, gid);
    } else if (al_equal(kind, 7n)) {
      const mr = xaMacExpandMatch(nth(1n, fr), val, stbl, gid);
      return xaMacRwCont(head(mr), rem, stbl, tail(mr));
    } else if (al_equal(kind, 8n)) {
      return xaMacRwCont(xaMacBuildMapPut(val, [sym("make-map")]), rem, stbl, gid);
    } else if (al_equal(kind, 9n)) {
      const mr = xaMacExpandRecvMatch(val, stbl, gid);
      return xaMacRwCont(head(mr), rem, stbl, tail(mr));
    } else if (al_equal(kind, 10n)) {
      const form = [sym("__xa_future"), [sym("lambda"), null, val]];
      const _chk = xaMacSbxChk(form, stbl);
      return xaMacRwCont(form, rem, stbl, gid);
    } else if (al_equal(kind, 11n)) {
      const ndone = cons(val, nth(1n, fr));
      const btodo = nth(2n, fr);
      const lhss = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaMacRwList(body, cons([12n, reverse(lhss), reverse(ndone)], rem), stbl, gid);
      } else {
        const bn = head(btodo);
        return xaMacRwEval(nth(1n, bn), cons([11n, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid);
      }
    } else {
      const lhss = nth(1n, fr);
      const vals = nth(2n, fr);
      if ((lhss === null)) {
        const form = cons(sym("let"), cons(null, val));
        const _chk = xaMacSbxChk(form, stbl);
        return xaMacRwCont(form, rem, stbl, gid);
      } else {
        const gs = xaMacGensymPfx("__pl_", gid);
        const gsym = head(gs);
        const gid1 = tail(gs);
        const thunks = xaMacParBuildThunks(lhss, vals, stbl, null);
        const extbnds = xaMacParBuildExtracts(lhss, gsym, 0n, stbl, null);
        const inner = cons(sym("let"), cons(extbnds, val));
        const form = [sym("let"), [[gsym, [sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]], inner];
        const _chk = xaMacSbxChk(form, stbl);
        return xaMacRwCont(form, rem, stbl, gid1);
      }
    }
  }
}

/** Macro-expands any refinement predicate expressions attached to typed `defun` parameters. */
export function xaMacRwParamPreds(ps: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(acc), gid);
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      const pred = nth(2n, p);
      if (al_truthy(xaMacHasMatchLoop([pred]))) {
        const rw = xaMacRwEval(pred, null, stbl, gid);
        return xaMacRwParamPreds(tail(ps), stbl, tail(rw), cons([nth(0n, p), nth(1n, p), head(rw)], acc));
      } else {
        return xaMacRwParamPreds(tail(ps), stbl, gid, cons(p, acc));
      }
    } else {
      return xaMacRwParamPreds(tail(ps), stbl, gid, cons(p, acc));
    }
  }
}

/**
 * Macro-expands the parameter and return refinement predicates of the helpers a `struct` / `data` expansion just
 * emitted, the forms of `nacc` ahead of `prev`, as the definition arm does for a written `def`. A field invariant
 * holding a typed `let`, `bind`, `match` or other sugar reached the generated constructor, accessor and updater
 * contracts raw, and `-O2` rejected them ("Malformed let form"). Returns `(forms . gid)`.
 */
export function xaMacRwGenPreds(nacc: unknown, prev: unknown, stbl: unknown, gid: unknown, racc: unknown): unknown {
  if ((al_eq(nacc, prev) || (pairp(nacc) === null))) {
    return cons(xaRevPrepend(racc, nacc), gid);
  } else {
    const r = xaMacRwGenDefun(head(nacc), stbl, gid);
    return xaMacRwGenPreds(tail(nacc), prev, stbl, tail(r), cons(head(r), racc));
  }
}

/**
 * One generated helper `(defun hdr params -> ret body)` with its parameter and return predicates macro-expanded under
 * the helper's own type parameters, or the form itself when none needs it. Returns `(form . gid)`.
 */
export function xaMacRwGenDefun(f: unknown, stbl: unknown, gid: unknown): unknown {
  if (((
    pairp(f) &&
    (
      symbolp(head(f)) &&
      (al_equal(al_str(head(f)), "defun") && (pairp(tail(f)) && pairp(tail(tail(f)))))
    )
  ) === null)) {
    return cons(f, gid);
  } else {
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const hasret = nth(0n, sig);
    if (((xaMacParamsNeedP(nth(2n, f)) === null) && (xaMacRetNeedsP(hasret, nth(1n, sig)) === null))) {
      return cons(f, gid);
    } else {
      const hdr = nth(1n, f);
      const tps = (pairp(hdr) ? nth(2n, xaParseFnHdr(hdr, "Function error")) : null);
      const fnstbl = (pairp(hdr) ? xaAvlPut("__fn_tparams", xaStrListToAvl(tps, null), stbl) : stbl);
      const rwp = xaMacRwParamPreds(nth(2n, f), fnstbl, gid, null);
      const rwr = xaMacRwRetPred(hasret, nth(1n, sig), fnstbl, tail(rwp));
      const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), nth(4n, sig)) : nth(4n, sig));
      const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(head(rwr), withcap)) : withcap);
      return cons(cons(head(f), cons(hdr, cons(head(rwp), nrest))), tail(rwr));
    }
  }
}

/** Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched. */
export function xaMacRwRetPred(hasret: unknown, rawret: unknown, stbl: unknown, gid: unknown): unknown {
  if ((hasret === null)) {
    return cons(rawret, gid);
  } else {
    const fntp = (
      (stbl === null)
        ? null
        : (() => {
          const h = xaAvlGet("__fn_tparams", stbl);
          if ((h === null)) {
            return null;
          } else {
            return tail(h);
          }
        })()
    );
    const sp = xaSplitRetRefinementTp(rawret, stbl, null, fntp);
    if ((tail(sp) === null)) {
      return cons(rawret, gid);
    } else if (al_truthy(xaMacHasMatchLoop([tail(sp)]))) {
      const rw = xaMacRwEval(tail(sp), null, stbl, gid);
      return cons([head(sp), head(rw)], tail(rw));
    } else {
      return cons(rawret, gid);
    }
  }
}

/** Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set. */
export function xaMacParamNamesAvl(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    if ((symbolp(ps) && (!(ps === null)))) {
      return xaAvlPut(stringDowncase(al_str(ps)), true, acc);
    } else {
      return acc;
    }
  } else {
    const p = head(ps);
    return xaMacParamNamesAvl(tail(ps), ((symbolp(p) && (!(p === null))) ? xaAvlPut(stringDowncase(al_str(p)), true, acc) : ((pairp(p) && symbolp(head(p)) && (!(head(p) === null))) ? xaAvlPut(stringDowncase(al_str(head(p))), true, acc) : acc)));
  }
}

/** Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set. */
export function xaMacBndNamesAvl(bnds: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    const v = (symbolp(b) ? b : (pairp(b) ? xaMacBndVar(b) : null));
    return xaMacBndNamesAvl(tail(bnds), ((symbolp(v) && (!(v === null))) ? xaAvlPut(stringDowncase(al_str(v)), true, acc) : acc));
  }
}

/** Adds every symbol of a pattern (any of them may be a pattern variable, including `:kw` puns) to an AVL set. */
export function xaMacPatSymsAvl(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const p = head(stk);
    if (pairp(p)) {
      return xaMacPatSymsAvl(cons(head(p), cons(tail(p), tail(stk))), acc);
    } else if ((symbolp(p) && (!(p === null)))) {
      const s = stringDowncase(al_str(p));
      const acc1 = xaAvlPut(s, true, acc);
      const acc2 = (
        ((al_len(s) >= 2n) && al_equal(al_at(s, 0n), 58n))
          ? xaAvlPut(al_sub(s, 1n, al_len(s)), true, acc1)
          : acc1
      );
      return xaMacPatSymsAvl(tail(stk), acc2);
    } else {
      return xaMacPatSymsAvl(tail(stk), acc);
    }
  }
}

/** Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set. */
export function xaMacClsPatSymsAvl(cls: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else if (pairp(head(cls))) {
    return xaMacClsPatSymsAvl(tail(cls), xaMacPatSymsAvl([head(head(cls))], acc));
  } else {
    return xaMacClsPatSymsAvl(tail(cls), acc);
  }
}

/**
 * Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
 * nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
 */
export function xaMacBodyBinders(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaMacBodyBinders(rem, acc);
    } else {
      const hd = head(e);
      const args = tail(e);
      const hn = ((symbolp(hd) && (!(hd === null))) ? stringDowncase(al_str(hd)) : "");
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaMacBodyBinders(rem, acc);
      } else {
        const nacc = ((pairp(args) === null) ? acc : ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) ? xaMacBndNamesAvl(head(args), acc) : ((al_equal(hn, "lambda") || al_equal(hn, "mv-let") || al_equal(hn, "bind")) ? xaMacParamNamesAvl(head(args), acc) : ((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")) ? xaMacParamNamesAvl((pairp(tail(args)) ? nth(1n, args) : null), xaMacParamNamesAvl([head(args)], acc)) : ((al_equal(hn, "setq") || al_equal(hn, "__xa_setq") || al_equal(hn, "defvar")) ? xaMacParamNamesAvl([head(args)], acc) : ((al_equal(hn, "if-some") ||
          al_equal(hn, "when-some") ||
          al_equal(hn, "if-match") ||
          al_equal(hn, "when-match") ||
          al_equal(hn, "for") ||
          al_equal(hn, "dotimes") ||
          al_equal(hn, "dolist")) ? xaMacPatSymsAvl([head(args)], acc) : (al_equal(hn, "match") ? xaMacClsPatSymsAvl(tail(args), acc) : (al_equal(hn, "recv-match") ? xaMacClsPatSymsAvl(args, acc) : acc))))))));
        return xaMacBodyBinders(xaModPushAny(e, rem), nacc);
      }
    }
  }
}

/** Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds. */
export function xaMacTypedParams(params: unknown, rebound: unknown, acc: unknown): unknown {
  if ((pairp(params) === null)) {
    return acc;
  } else {
    const p = head(params);
    const nacc = (
      (pairp(p) &&
        symbolp(head(p)) &&
        (!(head(p) === null)) &&
        pairp(tail(p)) &&
        (xaSbHasP(stringDowncase(al_str(head(p))), rebound) === null))
        ? xaAvlPut(stringDowncase(al_str(head(p))), nth(1n, p), acc)
        : acc
    );
    return xaMacTypedParams(tail(params), rebound, nacc);
  }
}

/**
 * Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
 * cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
 */
export function xaMacDefScopeStbl(params: unknown, body: unknown, stbl: unknown): unknown {
  const typed = xaMacTypedParams(params, null, null);
  const scoped = (
    (typed === null)
      ? null
      : (() => {
        const rebound = xaMacBodyBinders(body, null);
        if ((rebound === null)) {
          return typed;
        } else {
          return xaMacTypedParams(params, rebound, null);
        }
      })()
  );
  return xaAvlPut(" ?mtparams", scoped, stbl);
}

/** Count only the new output spine cells and their forms. Its unchanged suffix is already counted. */
export function xaMacTopCountNew(acc: unknown, prev: unknown, cnt: unknown, lim: unknown): unknown {
  if ((cnt > lim)) {
    throw new Error("Sandbox error: expanded expression too large");
  } else if (al_eq(acc, prev)) {
    return cnt;
  } else {
    return xaMacTopCountNew(tail(acc), prev, xaMacCountNodesSpine(head(acc), null, (cnt + 1n), lim), lim);
  }
}

/**
 * Scopes `stbl` with `__fn_tparams` when a `__xa_mod_top` form wraps a generic `def`/`defun`, so `let` binder
 * validation inside module-scoped generics sees the function's type parameters.
 */
export function xaMacModTopStbl(inner: unknown, stbl: unknown): unknown {
  if ((pairp(inner) &&
    symbolp(head(inner)) &&
    pairp(tail(inner)) &&
    pairp(nth(1n, inner)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(inner))), "def", "def-", "defun", "defun-local")))) {
    const hi = xaParseFnHdr(nth(1n, inner), "Function error");
    return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2n, hi), null), stbl);
  } else {
    return stbl;
  }
}

/** Check the size of newly emitted forms before expanding the next top-level form. */
export function xaMacTopNext(forms: unknown, stbl: unknown, gid: unknown, acc: unknown, prev: unknown, lim: unknown, cnt: unknown): unknown {
  const n = ((lim === null) ? cnt : xaMacTopCountNew(acc, prev, cnt, lim));
  return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, n);
}

/** Iterate the top-level expansion, retaining the sandbox node count across steps. */
export function xaMacExpandTopCounted(forms: unknown, stbl: unknown, gid: unknown, acc: unknown, lim: unknown, cnt: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = al_str(head(f));
      if (al_truthy(xaNtCarrierP(f))) {
        const r = xaMacRwGenPreds(xaNtExpandDecl(f, stbl, acc), acc, stbl, gid, null);
        return xaMacTopNext(rem, stbl, tail(r), head(r), acc, lim, cnt);
      } else if ((al_equal(hn, "defstruct") || al_equal(hn, "struct"))) {
        const r = xaMacRwGenPreds(xaMacExpandDefstruct(f, stbl, acc), acc, stbl, gid, null);
        return xaMacTopNext(rem, stbl, tail(r), head(r), acc, lim, cnt);
      } else if (al_equal(hn, "data")) {
        const r = xaMacRwGenPreds(xaMacExpandData(f, stbl, acc), acc, stbl, gid, null);
        return xaMacTopNext(rem, stbl, tail(r), head(r), acc, lim, cnt);
      } else if ((al_equal(hn, "export") ||
        al_equal(hn, "extern-c") ||
        al_equal(hn, "export-c") ||
        al_equal(hn, "__xa_mod_priv_meta") ||
        al_equal(hn, "__xa_struct_meta") ||
        al_equal(hn, "__xa_data_meta") ||
        al_equal(hn, "__xa_type_meta") ||
        al_equal(hn, "__xa_newtype_meta"))) {
        return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
      } else if (al_equal(hn, "__xa_mod_top")) {
        const inner = nth(2n, f);
        if ((xaMacHasMatchLoop([inner]) === null)) {
          return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
        } else {
          const rw = xaMacRwEval(inner, null, xaMacModTopStbl(inner, stbl), gid);
          return xaMacTopNext(rem, stbl, tail(rw), cons([sym("__xa_mod_top"), nth(1n, f), head(rw)], acc), acc, lim, cnt);
        }
      } else if ((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-"))) {
        const normhd = ((al_equal(hn, "def") || al_equal(hn, "defun")) ? sym("defun") : sym("defun-local"));
        const hdr = nth(1n, f);
        const fnstbl = (
          pairp(hdr)
            ? (() => {
              const hi = xaParseFnHdr(hdr, "Function error");
              return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2n, hi), null), stbl);
            })()
            : stbl
        );
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const hasret = nth(0n, sig);
        const rawret = nth(1n, sig);
        const hascap = nth(2n, sig);
        const rawcap = nth(3n, sig);
        const body = nth(4n, sig);
        const bodyNeeds = xaMacHasMatchLoop(body);
        if (((bodyNeeds === null) &&
          (xaMacParamsNeedP(nth(2n, f)) === null) &&
          (xaMacRetNeedsP(hasret, rawret) === null))) {
          const nf = ((al_equal(hn, "def") || al_equal(hn, "def-")) ? cons(normhd, tail(f)) : f);
          return xaMacTopNext(rem, stbl, gid, cons(nf, acc), acc, lim, cnt);
        } else {
          const rwp = xaMacRwParamPreds(nth(2n, f), fnstbl, gid, null);
          const rwr = xaMacRwRetPred(hasret, rawret, fnstbl, tail(rwp));
          const rw = (
            al_truthy(bodyNeeds)
              ? xaMacRwList(body, null, xaMacDefScopeStbl(nth(2n, f), body, fnstbl), tail(rwr))
              : cons(body, tail(rwr))
          );
          const withcap = (al_truthy(hascap) ? cons(rawcap, head(rw)) : head(rw));
          const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(head(rwr), withcap)) : withcap);
          const nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)));
          return xaMacTopNext(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt);
        }
      } else if ((xaMacHasMatchLoop([f]) === null)) {
        return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
      } else {
        const rw = xaMacRwEval(f, null, stbl, gid);
        return xaMacTopNext(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt);
      }
    } else if ((xaMacHasMatchLoop([f]) === null)) {
      return xaMacTopNext(rem, stbl, gid, cons(f, acc), acc, lim, cnt);
    } else {
      const rw = xaMacRwEval(f, null, stbl, gid);
      return xaMacTopNext(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt);
    }
  }
}

/** Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output. */
export function xaMacExpandTopLoop(forms: unknown, stbl: unknown, gid: unknown, acc: unknown): unknown {
  const hit = xaAvlGet("__sbx_nodelim", stbl);
  const lim = tail(hit);
  const cnt = ((hit === null) ? 0n : xaMacCountNodesSpine(acc, null, 0n, lim));
  if ((al_truthy(hit) && (cnt > lim))) {
    throw new Error("Sandbox error: expanded expression too large");
  } else {
    return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, cnt);
  }
}

/** Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code. */
export function xaInternalOpNameP(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "__xa_raw_f64_struct",
    "__xa_raw_f64_ref",
    "__xa_raw_i64_struct",
    "__xa_raw_i64_ref",
    "__xa_raw_f64_struct_p",
    "__xa_raw_i64_struct_p",
    "__xa_plain_vec_p",
    "__xa_lam_ret",
    "__xa_recv_stash_take",
    "__xa_recv_stash_put",
    "__xa_recv_deadline",
    "__xa_recv_mbox_raw",
    "__xa_uniq",
    "__xa_while",
    "__xa_setq",
    "__xa_str_range_to_sym",
    "__xa_map_get_str_range",
    "__xa_mod_priv_meta",
    "__xa_mod_meta",
    "__xa_mod_top",
    "__xa_contract_fail",
    "__xa_contract_nonnegative",
    "__xa_contract_assert",
    "__xa_contract_check",
    "__xa_str_range_eq",
    "__xa_str_range_to_str",
    "__xa_slice_chk",
    "__xa_struct_meta",
    "__xa_data_meta",
    "__xa_type_meta",
    "__xa_par_run",
    "__xa_future",
    "__xa_par_vec",
    "__xa_par_ref",
    "__xa_ffi_cb",
    "__xa_ntbase",
    "__xa_ntu",
    "__xa_ntb",
    "__xa_ntwrap",
    "__xa_ntunwrap",
    "__xa_newtype_meta"
  );
}

/** Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings. */
export function xaChkLicmPfxP(s: unknown): unknown {
  return (
    al_bool((al_len(s) >= 10n)) &&
    (
      al_bool((al_at(s, 0n) === 95n)) &&
      (al_bool((al_at(s, 1n) === 95n)) && al_equal(al_sub(stringDowncase(s), 0n, 10n), "__xa_licm_"))
    )
  );
}

/**
 * Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
 * allowing `__xa_licm_`).
 */
export function xaChkBadBindP(s: unknown, allowLicm: unknown): unknown {
  const n = al_len(s);
  if ((n < 5n)) {
    return null;
  } else {
    const c0 = al_at(s, 0n);
    if ((c0 === 95n)) {
      if ((al_at(s, 1n) === 95n)) {
        const low = stringDowncase(s);
        if (al_equal(low, "__xa_vec_lit")) {
          return true;
        } else if (al_truthy(xaInternalOpNameP(low))) {
          return true;
        } else if (al_equal(al_sub(low, 0n, 5n), "__xa_")) {
          if (al_truthy(allowLicm)) {
            return al_bool((xaChkLicmPfxP(low) === null));
          } else {
            return true;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (((n === 5n) && ((c0 === 113n) || (c0 === 81n)))) {
      return al_equal(stringDowncase(s), "quote");
    } else {
      return null;
    }
  }
}

/** Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps. */
export function xaChkBadValSymP(s: unknown): unknown {
  if (((al_len(s) >= 5n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) === 95n))) {
    const low = stringDowncase(s);
    if ((al_equal(low, "__xa_vec_lit") || al_truthy(xaInternalOpNameP(low)))) {
      return true;
    } else {
      return (al_equal(al_sub(low, 0n, 5n), "__xa_") && al_bool((xaChkLicmPfxP(low) === null)));
    }
  } else {
    return null;
  }
}

/**
 * Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
 * aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
 */
export function xaMtpShieldedBiP(nm: unknown): unknown {
  return (
    al_equal(nm, "error") ||
    (
      al_bool((!((al_len(nm) >= 5n) && al_equal(al_sub(nm, 0n, 5n), "__xa_")))) &&
      al_bool((!(xaOpRequiredCap(nm) === null)))
    )
  );
}

/**
 * Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
 * `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
 */
export function xaChkBadOpHeadOpts(s: unknown, allowStash: unknown): unknown {
  if (((al_len(s) >= 5n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) === 95n))) {
    const low = stringDowncase(s);
    if ((al_truthy(allowStash) &&
      (al_equal(low, "__xa_recv_stash_take") || al_equal(low, "__xa_recv_stash_put")))) {
      return null;
    } else if (al_truthy(xaInternalOpNameP(low))) {
      return true;
    } else if (al_equal(low, "__xa_vec_lit")) {
      return null;
    } else if (((al_len(low) > 7n) &&
      al_equal(al_sub(low, 0n, 7n), "__xa_b_") &&
      al_truthy(xaMtpShieldedBiP(al_sub(low, 7n, al_len(low)))))) {
      return null;
    } else {
      return al_equal(al_sub(low, 0n, 5n), "__xa_");
    }
  } else {
    return null;
  }
}

/** Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist. */
export function xaChkPushList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushList(tail(xs), cons(head(xs), acc));
  } else {
    return cons(xs, acc);
  }
}

/** Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack. */
export function xaChkPushExprs(xs: unknown, istop: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushExprs(tail(xs), istop, cons(cons(head(xs), istop), acc));
  } else {
    return cons(cons(xs, istop), acc);
  }
}

/** Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails. */
export function xaChkPushProperList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushProperList(tail(xs), cons(head(xs), acc));
  } else {
    throw new Error("Malformed expression: improper argument list");
  }
}

/** Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails. */
export function xaChkPushProperExprs(xs: unknown, istop: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaChkPushProperExprs(tail(xs), istop, cons(cons(head(xs), istop), acc));
  } else {
    throw new Error("Malformed expression: improper argument list");
  }
}

/**
 * Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. A
 * `#(...)` vector literal in a refinement predicate (the `__xa_vec_lit` form, or a vector object from the daemon's
 * reader) has only its elements checked: data, and the holes of a quasiquoted template.
 */
export function xaChkDeclLoop(dstk: unknown): unknown {
  if ((dstk === null)) {
    return true;
  } else {
    const d = head(dstk);
    const rem = tail(dstk);
    if (symbolp(d)) {
      const dn = al_str(d);
      if (al_truthy(xaChkBadBindP(dn, null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + dn));
      } else {
        return xaChkDeclLoop(rem);
      }
    } else if (al_truthy(xaSymTypeQuoteP(d))) {
      return xaChkDeclLoop(rem);
    } else if ((pairp(d) && symbolp(head(d)) && al_equal(al_str(head(d)), "__xa_vec_lit"))) {
      return xaChkDeclLoop(xaChkPushList(tail(d), rem));
    } else if (vecp(d)) {
      return xaChkDeclLoop(xaAppendFast(xaQqVecToList(d, (al_len(d) - 1n), null), rem));
    } else if (pairp(d)) {
      return xaChkDeclLoop(xaChkPushList(d, rem));
    } else {
      return xaChkDeclLoop(rem);
    }
  }
}

/**
 * Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
 * queueing RHS expressions.
 */
export function xaChkLetBnds(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return acc;
  } else if ((pairp(bnds) === null)) {
    return cons(cons(bnds, null), acc);
  } else {
    const b = head(bnds);
    if (pairp(b)) {
      const v = head(b);
      const _ok = (symbolp(v) ? (
        al_truthy(xaChkBadBindP(al_str(v), true))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(v))); })()
          : true
      ) : (pairp(v) ? (() => {
        const vn = head(v);
        if (symbolp(vn)) {
          const _vok = (
            al_truthy(xaChkBadBindP(al_str(vn), true))
              ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(vn))); })()
              : true
          );
          return xaChkDeclLoop(xaChkPushList(tail(v), null));
        } else {
          return xaChkDeclLoop([v]);
        }
      })() : true));
      return xaChkLetBnds(tail(bnds), xaChkPushExprs(tail(b), null, acc));
    } else {
      const _ok = (
        (symbolp(b) && al_truthy(xaChkBadBindP(al_str(b), true)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(b))); })()
          : true
      );
      return xaChkLetBnds(tail(bnds), acc);
    }
  }
}

/** Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation. */
export function xaChkCondCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCondCls(tail(cls), xaChkPushExprs(cl, null, acc));
    } else {
      return xaChkCondCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Queues `case` clause bodies for validation while skipping literal datum key lists. */
export function xaChkCaseCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCaseCls(tail(cls), xaChkPushExprs(tail(cl), null, acc));
    } else {
      return xaChkCaseCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns. */
export function xaChkPatLoop(pstk: unknown): unknown {
  if ((pstk === null)) {
    return true;
  } else {
    const p = head(pstk);
    const rem = tail(pstk);
    if (symbolp(p)) {
      const pn = al_str(p);
      if (al_truthy(xaChkBadBindP(pn, null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + pn));
      } else {
        return xaChkPatLoop(rem);
      }
    } else if ((pairp(p) === null)) {
      return xaChkPatLoop(rem);
    } else {
      const hd = head(p);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaChkPatLoop(rem);
        } else if (al_truthy(xaChkBadBindP(hn, null))) {
          throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
        } else {
          return xaChkPatLoop(xaChkPushList(tail(p), rem));
        }
      } else {
        return xaChkPatLoop(xaChkPushList(p, rem));
      }
    }
  }
}

/** Validates patterns and queues guard/body expressions for every clause of a `match` form. */
export function xaChkMatchCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const _pok = xaChkPatLoop([head(cl)]);
      return xaChkMatchCls(tail(cls), xaChkPushExprs(tail(cl), null, acc));
    } else {
      return xaChkMatchCls(tail(cls), cons(cons(cl, null), acc));
    }
  }
}

/** Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops. */
export function xaChkRecvCls(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cons(cls, null), acc);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaChkRecvCls(tail(cls), cons(cons(cl, null), acc));
    } else {
      const pat = head(cl);
      if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        return xaChkRecvCls(tail(cls), xaChkPushExprs(tail(cl), null, xaChkPushExprs(tail(pat), null, acc)));
      } else {
        const _pok = xaChkPatLoop([pat]);
        const rest = tail(cl);
        const exprs = (
          (pairp(rest) && symbolp(head(rest)) && al_equal(stringDowncase(al_str(head(rest))), ":when"))
            ? tail(rest)
            : rest
        );
        return xaChkRecvCls(tail(cls), xaChkPushExprs(exprs, null, acc));
      }
    }
  }
}

/** Validates symbol elements as non-internal binders and queues any compound elements for expression checking. */
export function xaChkSymsOrExprs(xs: unknown, allowLicm: unknown, rem: unknown): unknown {
  if ((xs === null)) {
    return rem;
  } else if ((pairp(xs) === null)) {
    if (symbolp(xs)) {
      if (al_truthy(xaChkBadBindP(al_str(xs), allowLicm))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(xs)));
      } else {
        return rem;
      }
    } else {
      return cons(cons(xs, null), rem);
    }
  } else {
    const x = head(xs);
    if (symbolp(x)) {
      if (al_truthy(xaChkBadBindP(al_str(x), allowLicm))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(x)));
      } else {
        return xaChkSymsOrExprs(tail(xs), allowLicm, rem);
      }
    } else {
      return xaChkSymsOrExprs(tail(xs), allowLicm, cons(cons(x, null), rem));
    }
  }
}

/**
 * Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
 * (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
 * on a signature whose earlier parameters carry refinements.
 */
export function xaChkParamListP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaChkParamListP(tail(ps));
    } else if ((pairp(p) && symbolp(head(p)) && al_truthy(xaProperListP(p)) && pairp(tail(p)))) {
      return xaChkParamListP(tail(ps));
    } else {
      return null;
    }
  }
}

/**
 * Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
 * `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
 * identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
 */
export function xaRestMarkerP(p: unknown): unknown {
  return al_eq(p, sym("&rest"));
}

/** Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`. */
export function xaRestMarkerIdx(ps: unknown, i: unknown): unknown {
  if ((pairp(ps) === null)) {
    return -1n;
  } else if (al_truthy(xaRestMarkerP(head(ps)))) {
    return i;
  } else {
    return xaRestMarkerIdx(tail(ps), (i + 1n));
  }
}

/**
 * Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
 * stays gradual and is accepted.
 */
export function xaRestListTypeP(rawt: unknown): unknown {
  if ((rawt === null)) {
    return true;
  } else if (symbolp(rawt)) {
    return al_equal(stringDowncase(al_str(rawt)), "list");
  } else if ((pairp(rawt) && symbolp(head(rawt)))) {
    return al_equal(stringDowncase(al_str(head(rawt))), "list");
  } else {
    return null;
  }
}

/**
 * Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
 * required and `!unique` is rejected.
 */
export function xaChkRestType(rawt: unknown): unknown {
  if (al_truthy(xaTypeIsUniqueP(rawt))) {
    throw new Error("Type error: &rest parameter cannot be unique");
  } else if (al_truthy(xaBorTypeP(rawt))) {
    throw new Error(xaBorPosMsg());
  } else if (al_truthy(xaRestListTypeP(rawt))) {
    return true;
  } else {
    throw new Error("Type error: &rest parameter annotation must be a list type");
  }
}

/** Validates the raw annotation of the rest parameter following a `&rest` marker, if any. */
export function xaChkRestTailType(rest: unknown): unknown {
  if ((pairp(rest) && pairp(head(rest)) && pairp(tail(head(rest))))) {
    return xaChkRestType(nth(1n, head(rest)));
  } else {
    return true;
  }
}

/**
 * Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
 * and never `!unique` (the list-type requirement is enforced after type-alias expansion).
 */
export function xaChkRestTail(rest: unknown): unknown {
  if ((pairp(rest) === null)) {
    throw new Error("Type error: &rest must be followed by a rest parameter");
  } else if ((!(tail(rest) === null))) {
    throw new Error("Type error: no parameters may follow &rest");
  } else if (symbolp(head(rest))) {
    if (al_truthy(xaChkBadBindP(al_str(head(rest)), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(rest))));
    } else {
      return true;
    }
  } else if ((pairp(head(rest)) &&
    al_truthy(xaProperListP(head(rest))) &&
    symbolp(head(head(rest))) &&
    pairp(tail(head(rest))) &&
    (tail(tail(head(rest))) === null))) {
    if (al_truthy(xaChkBadBindP(al_str(head(head(rest))), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(head(rest)))));
    } else if (al_truthy(xaTypeIsUniqueP(nth(1n, head(rest))))) {
      throw new Error("Type error: &rest parameter cannot be unique");
    } else {
      return xaChkDeclLoop([head(rest)]);
    }
  } else {
    throw new Error("Type error: invalid &rest parameter specification");
  }
}

/** Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails. */
export function xaChkTypedParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    if ((symbolp(ps) && al_truthy(xaChkBadBindP(al_str(ps), null)))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(ps)));
    } else {
      return true;
    }
  } else {
    const p = head(ps);
    if (al_truthy(xaRestMarkerP(p))) {
      return xaChkRestTail(tail(ps));
    } else if (symbolp(p)) {
      if (al_truthy(xaChkBadBindP(al_str(p), null))) {
        throw new Error(("Forbidden internal compiler op in user code: " + al_str(p)));
      } else {
        return xaChkTypedParams(tail(ps));
      }
    } else if (pairp(p)) {
      const _ok = xaChkDeclLoop([p]);
      return xaChkTypedParams(tail(ps));
    } else {
      return xaChkTypedParams(tail(ps));
    }
  }
}

/**
 * Duplicate binder / case-key checks (run on the raw user forms before expansion).
 * Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
 */
export function xaChkBinderName(b: unknown): unknown {
  if (symbolp(b)) {
    return b;
  } else if ((pairp(b) && symbolp(head(b)))) {
    return head(b);
  } else {
    return null;
  }
}

/** Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`. */
export function xaChkDupBinders(xs: unknown, seen: unknown, what: unknown, ctx: unknown): unknown {
  if ((pairp(xs) === null)) {
    return true;
  } else {
    const nm = xaChkBinderName(head(xs));
    if ((nm === null)) {
      return xaChkDupBinders(tail(xs), seen, what, ctx);
    } else {
      const key = stringDowncase(al_str(nm));
      if ((al_bool((xaSbHasP(key, seen) === null)) === null)) {
        throw new Error(("Duplicate " + (what + (" " + (al_str(nm) + (" in " + ctx))))));
      } else {
        return xaChkDupBinders(tail(xs), xaAvlPut(key, true, seen), what, ctx);
      }
    }
  }
}

/** Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists. */
export function xaChkDupLetBnds(bnds: unknown, seen: unknown, hn: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return true;
  } else {
    const b = head(bnds);
    const nm = (pairp(b) ? xaChkBinderName(head(b)) : xaChkBinderName(b));
    if ((nm === null)) {
      return xaChkDupLetBnds(tail(bnds), seen, hn);
    } else {
      const key = stringDowncase(al_str(nm));
      if ((al_bool((xaSbHasP(key, seen) === null)) === null)) {
        throw new Error(("Duplicate binding " + (al_str(nm) + (" in " + hn))));
      } else {
        return xaChkDupLetBnds(tail(bnds), xaAvlPut(key, true, seen), hn);
      }
    }
  }
}

/** Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide. */
export function xaChkCaseKeyTag(k: unknown): unknown {
  if ((k === null)) {
    return "o:nil";
  } else if (symbolp(k)) {
    return ("y:" + stringDowncase(al_str(k)));
  } else if (numberp(k)) {
    return ("n:" + al_str(k));
  } else if (stringp(k)) {
    return ("s:" + k);
  } else {
    return ("o:" + al_str(k));
  }
}

/** Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms. */
export function xaChkCaseKeys(ks: unknown, seen: unknown): unknown {
  if ((pairp(ks) === null)) {
    return seen;
  } else {
    const tag = xaChkCaseKeyTag(head(ks));
    if ((al_bool((xaSbHasP(tag, seen) === null)) === null)) {
      throw new Error(("Duplicate case key " + ((head(ks) === null) ? "nil" : al_str(head(ks)))));
    } else {
      return xaChkCaseKeys(tail(ks), xaAvlPut(tag, true, seen));
    }
  }
}

/** Walks all non-default `case` arms to enforce uniqueness of every match key before lowering. */
export function xaChkCaseDups(cls: unknown, seen: unknown): unknown {
  if ((pairp(cls) === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && (xaCaseIsDefHeadP(head(cl)) === null))) {
      const hd = head(cl);
      return xaChkCaseDups(tail(cls), xaChkCaseKeys((pairp(hd) ? hd : ((hd === null) ? null : [hd])), seen));
    } else {
      return xaChkCaseDups(tail(cls), seen);
    }
  }
}

/** Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head. */
export function xaChkDupForm(hn: unknown, args: unknown): unknown {
  if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    const fn0 = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((!(fn0 === null)) && pairp(tail(args)))) {
      return xaChkDupBinders(nth(1n, args), null, "parameter", al_str(fn0));
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xaChkDupBinders(head(args), null, "parameter", "lambda");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if (pairp(args)) {
      return xaChkDupBinders(head(args), null, "variable", hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
    if (pairp(args)) {
      return xaChkDupLetBnds(head(args), null, hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "case") && pairp(args))) {
    return xaChkCaseDups(tail(args), null);
  } else {
    return true;
  }
}

/**
 * Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
 * malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
 * The messages mirror the reference evaluator's.
 * Computes the length of a proper list or returns `-1` if the list is improper (dotted).
 */
export function xaChkPlen(xs: unknown, n: unknown): unknown {
  if (pairp(xs)) {
    return xaChkPlen(tail(xs), (n + 1n));
  } else if ((xs === null)) {
    return n;
  } else {
    return -1n;
  }
}

/** Identifies special forms whose argument list shape and arity are strictly checked before expansion. */
export function xaChkShapeSpecialP(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "if",
    "let",
    "par-let",
    "let*",
    "quote",
    "setq",
    "while",
    "lambda",
    "bind",
    "mv-let",
    "case",
    "cond",
    "defvar",
    "match",
    "recv-match",
    "def",
    "defun",
    "def-",
    "defun-local",
    "return-val",
    "progn",
    "and",
    "or",
    "with-arena",
    "catch-return",
    "values",
    "future",
    "->>",
    "quasiquote",
    "unquote",
    "unquote-splicing"
  );
}

/** Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs. */
export function xaChkShapeLetBnds(bnds: unknown, hn: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    throw new Error(("Malformed " + (hn + " bindings list")));
  } else {
    const b = head(bnds);
    const n = (pairp(b) ? xaChkPlen(b, 0n) : -1n);
    if ((al_equal(n, 2n) &&
      (al_bool((head(b) === null)) === null) &&
      (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b))))))) {
      return xaChkShapeLetBnds(tail(bnds), hn);
    } else {
      throw new Error(("Invalid " + (hn + (" binding: " + formatSexp(b)))));
    }
  }
}

/** Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs. */
export function xaChkShapeParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed argument list");
  } else {
    const p = head(ps);
    if (((symbolp(p) && (al_bool((p === null)) === null)) || (pairp(p) && symbolp(head(p))))) {
      return xaChkShapeParams(tail(ps));
    } else {
      throw new Error("Malformed argument list");
    }
  }
}

/** Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types. */
export function xaChkShapeLamBindParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed argument list");
  } else {
    const p = head(ps);
    if ((symbolp(p) && (al_bool((p === null)) === null))) {
      return xaChkShapeLamBindParams(tail(ps));
    } else if ((pairp(p) &&
      al_equal(xaChkPlen(p, 0n), 2n) &&
      symbolp(head(p)) &&
      (al_bool((head(p) === null)) === null))) {
      if (al_truthy(xaTypeIsUniqueP(nth(1n, p)))) {
        throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
      } else {
        const _b = xaBorChkLambdaParam(nth(1n, p));
        return xaChkShapeLamBindParams(tail(ps));
      }
    } else {
      throw new Error("Malformed argument list");
    }
  }
}

/** Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms. */
export function xaChkShapeCaseCls(cls: unknown, seen: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Malformed case clauses");
    } else if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed case clauses");
    } else if ((pairp(head(cl)) && (xaChkPlen(head(cl), 0n) < 0n))) {
      throw new Error("Malformed case datum list");
    } else if (al_truthy(xaCaseIsDefHeadP(head(cl)))) {
      if (al_truthy(seen)) {
        throw new Error("Duplicate else clause in case");
      } else {
        return xaChkShapeCaseCls(tail(cls), true);
      }
    } else {
      return xaChkShapeCaseCls(tail(cls), seen);
    }
  }
}

/** Validates that every `cond` clause is a non-empty proper list. */
export function xaChkShapeCondCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((cl === null)) {
      throw new Error("Empty cond clause");
    } else if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed cond clauses");
    } else {
      return xaChkShapeCondCls(tail(cls));
    }
  }
}

/** Validates that every `match` clause is a non-empty proper list. */
export function xaChkShapeMatchCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((xaChkPlen(cl, 0n) < 1n)) {
      throw new Error("Malformed match clauses");
    } else {
      return xaChkShapeMatchCls(tail(cls));
    }
  }
}

/**
 * Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
 * `return-val`, `future`, and `->>`.
 */
export function xaChkShapeFormB(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "case")) {
    if ((n < 1n)) {
      throw new Error("case requires a key expression");
    } else {
      return xaChkShapeCaseCls(tail(args), null);
    }
  } else if (al_equal(hn, "cond")) {
    return xaChkShapeCondCls(args);
  } else if (al_equal(hn, "defvar")) {
    if ((al_equal(n, 2n) && symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      throw new Error("defvar requires name and value");
    }
  } else if (al_equal(hn, "match")) {
    if ((n < 1n)) {
      throw new Error("match requires a scrutinee expression");
    } else {
      return xaChkShapeMatchCls(tail(args));
    }
  } else if (al_equal(hn, "recv-match")) {
    if ((n < 1n)) {
      throw new Error("recv-match: expected at least one clause");
    } else {
      return xaChkShapeMatchCls(args);
    }
  } else if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    if (((n >= 3n) && symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return xaChkShapeParams(nth(1n, args));
    } else if (((n >= 3n) &&
      pairp(head(args)) &&
      al_truthy(xaProperListP(head(args))) &&
      symbolp(head(head(args))) &&
      (al_bool((head(head(args)) === null)) === null))) {
      const hi = xaParseFnHdr(head(args), "Function error");
      const _rl = xaVecnChkSigRoles(hi, args);
      return xaChkShapeParams(nth(1n, args));
    } else {
      throw new Error("defun requires name, params, and body");
    }
  } else if (al_equal(hn, "return-val")) {
    if ((n > 1n)) {
      throw new Error("return-val expects at most 1 arg");
    } else {
      return true;
    }
  } else if (al_equal(hn, "future")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("future expects 1 arg");
    }
  } else if (al_equal(hn, "->>")) {
    if ((n < 1n)) {
      throw new Error("Syntax error: ->> requires at least 1 argument");
    } else {
      return xaChkShapeThreadSteps(tail(args));
    }
  } else {
    return true;
  }
}

/**
 * Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
 * a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
 */
export function xaLamRetHasUniqListP(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaTypeIsUniqueP(head(xs)))) {
    return true;
  } else {
    return xaLamRetHasUniqListP(tail(xs));
  }
}

/** Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`). */
export function xaLamRetHasUniqP(rt: unknown): unknown {
  if (al_truthy(xaTypeIsUniqueP(rt))) {
    return true;
  } else if ((pairp(rt) &&
    symbolp(head(rt)) &&
    al_equal(stringDowncase(al_str(head(rt))), "values") &&
    pairp(tail(rt)))) {
    return xaLamRetHasUniqListP(tail(rt));
  } else {
    return null;
  }
}

/**
 * First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
 * `while`, `lambda`, and `mv-let`.
 */
export function xaChkShapeFormA(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "if")) {
    if (((n < 2n) || (n > 3n))) {
      throw new Error("Malformed if");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if ((n < 2n)) {
      throw new Error(("Malformed " + hn));
    } else {
      return xaChkShapeLetBnds(head(args), hn);
    }
  } else if (al_equal(hn, "quote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("quote expects 1 arg");
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("quasiquote expects 1 arg");
    }
  } else if (al_equal(hn, "unquote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("unquote expects 1 arg");
    }
  } else if (al_equal(hn, "unquote-splicing")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      throw new Error("unquote-splicing expects 1 arg");
    }
  } else if (al_equal(hn, "setq")) {
    if ((al_equal(n, 2n) === null)) {
      throw new Error("Malformed setq");
    } else if ((symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      throw new Error(("setq target must be symbol: " + formatSexp(head(args))));
    }
  } else if (al_equal(hn, "while")) {
    if ((n < 1n)) {
      throw new Error("Malformed while");
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if ((n < 2n)) {
      throw new Error("lambda requires params and body");
    } else if ((pairp(tail(args)) &&
      symbolp(nth(1n, args)) &&
      al_equal(al_str(nth(1n, args)), "->") &&
      (n < 4n))) {
      throw new Error("Malformed lambda: -> return type requires a body");
    } else if ((pairp(tail(args)) &&
      symbolp(nth(1n, args)) &&
      al_equal(al_str(nth(1n, args)), "->") &&
      al_truthy(xaLamRetHasUniqP(nth(2n, args))))) {
      throw new Error("Type error: uniqueness annotation ! is not supported in lambda return type");
    } else {
      return xaChkShapeLamBindParams(xaRefLamStripPreds(head(args)));
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if ((n < 3n)) {
      throw new Error("mv-let requires vars, producer, and body");
    } else {
      return xaChkShapeLamBindParams(head(args));
    }
  } else {
    return xaChkShapeFormB(hn, args, n);
  }
}

/** Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion. */
export function xaChkShapeForm(hn: unknown, args: unknown): unknown {
  if (al_truthy(xaChkShapeSpecialP(hn))) {
    const n = xaChkPlen(args, 0n);
    if ((n < 0n)) {
      throw new Error(("Malformed " + (hn + ": improper argument list")));
    } else {
      return xaChkShapeFormA(hn, args, n);
    }
  } else {
    return true;
  }
}

/** Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion. */
export function xaChkInternalForm(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, allowStash: unknown): unknown {
  const _shape = xaChkShapeForm(hn, args);
  if (al_equal(hn, "quote")) {
    return xaCheckInternalLoop(rem, allowStash);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    if ((xaChkPlen(args, 0n) < 0n)) {
      throw new Error("Malformed vector literal: improper argument list");
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else {
    const _dup = xaChkDupForm(hn, args);
    return xaChkInternalFormB(hd, hn, args, istop, rem, allowStash);
  }
}

/** Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist. */
export function xaChkPushQqList(xs: unknown, d: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaChkPushQqList(tail(xs), d, cons(cons(head(xs), d), stk));
  } else {
    return cons(cons(xs, d), stk);
  }
}

/**
 * Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
 * check stack.
 */
export function xaChkPushQqUnq(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaChkPushQqUnq(rem, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaChkPushQqUnq(xaChkPushQqList(tl, d, rem), out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaChkPushQqUnq(rem, cons(cons(head(tl), null), out));
        } else {
          return xaChkPushQqUnq(cons(cons(head(tl), (d - 1n)), rem), out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaChkPushQqUnq(cons(cons(head(tl), (d + 1n)), rem), out);
      } else {
        return xaChkPushQqUnq(cons(cons(hd, d), cons(cons(tl, d), rem)), out);
      }
    }
  }
}

/** Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack. */
export function xaChkPushQqUnqRaw(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaChkPushQqUnqRaw(rem, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaChkPushQqUnqRaw(xaChkPushQqList(tl, d, rem), out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaChkPushQqUnqRaw(rem, cons(head(tl), out));
        } else {
          return xaChkPushQqUnqRaw(cons(cons(head(tl), (d - 1n)), rem), out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaChkPushQqUnqRaw(cons(cons(head(tl), (d + 1n)), rem), out);
      } else {
        return xaChkPushQqUnqRaw(cons(cons(hd, d), cons(cons(tl, d), rem)), out);
      }
    }
  }
}

/** Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names. */
export function xaChkDefmacroParamsBad(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (symbolp(ps)) {
    if (al_truthy(xaChkBadBindP(al_str(ps), null))) {
      throw new Error(("Forbidden internal compiler op in user code: " + al_str(ps)));
    } else {
      return true;
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const _ok = (
      (symbolp(p) && al_truthy(xaChkBadBindP(al_str(p), null)))
        ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(p))); })()
        : true
    );
    return xaChkDefmacroParamsBad(tail(ps));
  } else {
    return true;
  }
}

/**
 * Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
 * `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
 */
export function xaChkInternalFormB(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, allowStash: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return xaCheckInternalLoop(rem, allowStash);
  } else if (al_equal(hn, "quasiquote")) {
    if ((pairp(args) && (tail(args) === null))) {
      return xaCheckInternalLoop(xaChkPushQqUnq([cons(head(args), 0n)], rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if ((al_truthy(istop) && al_equal(hn, "defmacro"))) {
    if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
      const _mok = (
        (symbolp(head(args)) && al_truthy(xaChkBadBindP(al_str(head(args)), null)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(args)))); })()
          : true
      );
      const _pok = xaChkDefmacroParamsBad(nth(1n, args));
      return xaCheckInternalLoop(xaChkPushExprs(tail(tail(args)), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if (al_truthy(xaChkBadOpHeadOpts(hn, allowStash))) {
    throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
  } else if ((al_truthy(istop) && al_equal(hn, "trait"))) {
    return xaCheckInternalLoop(xaChkTraitArgs(args, rem), allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "impl"))) {
    if (pairp(args)) {
      const _dok = xaChkDeclLoop([head(args)]);
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), true, rem), allowStash);
    } else {
      return xaCheckInternalLoop(rem, allowStash);
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if (pairp(args)) {
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, xaChkLetBnds(head(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "cond")) {
    return xaCheckInternalLoop(xaChkCondCls(args, rem), allowStash);
  } else if (al_equal(hn, "case")) {
    if (pairp(args)) {
      return xaCheckInternalLoop(cons(cons(head(args), null), xaChkCaseCls(tail(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "match")) {
    if (pairp(args)) {
      return xaCheckInternalLoop(cons(cons(head(args), null), xaChkMatchCls(tail(args), rem)), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if (al_equal(hn, "recv-match")) {
    return xaCheckInternalLoop(xaChkRecvCls(args, rem), allowStash);
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      const _pok = xaChkTypedParams(head(args));
      const lh = xaParseLambdaHdr(args);
      const _rok = (al_truthy(nth(2n, lh)) ? xaChkDeclLoop([nth(3n, lh)]) : true);
      return xaCheckInternalLoop(xaChkPushExprs(nth(4n, lh), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if (pairp(args)) {
      const _pok = xaChkTypedParams(head(args));
      return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, rem), allowStash);
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_equal(hn, "setq") || al_equal(hn, "defvar"))) {
    if (pairp(args)) {
      const vn = head(args);
      if (symbolp(vn)) {
        if (al_truthy(xaChkBadBindP(al_str(vn), al_equal(hn, "setq")))) {
          throw new Error(("Forbidden internal compiler op in user code: " + al_str(vn)));
        } else {
          return xaCheckInternalLoop(xaChkPushExprs(tail(args), null, rem), allowStash);
        }
      } else {
        return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
      }
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defun") ||
      al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local")))) {
    const fn = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((!(fn === null)) && pairp(tail(args)) && al_truthy(xaChkParamListP(nth(1n, args))))) {
      const _fnok = (
        al_truthy(xaChkBadBindP(al_str(fn), null))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(fn))); })()
          : true
      );
      const _hdok = (pairp(head(args)) ? xaChkDeclLoop([head(args)]) : true);
      const _pok = xaChkTypedParams(nth(1n, args));
      const rest = tail(tail(args));
      if (al_truthy(xaDefunHasRetP(rest))) {
        const _rok = xaChkDeclLoop([nth(1n, rest)]);
        return xaCheckInternalLoop(xaChkPushExprs(tail(tail(rest)), null, rem), allowStash);
      } else {
        return xaCheckInternalLoop(xaChkPushExprs(rest, null, rem), allowStash);
      }
    } else {
      return xaCheckInternalLoop(xaChkPushExprs(args, null, rem), allowStash);
    }
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defstruct") ||
      al_equal(hn, "struct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(xaNtDeclArgs(hn, args), null));
    return xaCheckInternalLoop(rem, allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "export"))) {
    return xaCheckInternalLoop(xaChkSymsOrExprs(args, null, rem), allowStash);
  } else if ((al_truthy(istop) && (al_equal(hn, "extern-c") || al_equal(hn, "export-c")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(args, null));
    return xaCheckInternalLoop(rem, allowStash);
  } else if ((al_truthy(istop) && al_equal(hn, "module") && pairp(args) && al_truthy(xaProperListP(args)))) {
    return xaCheckInternalLoop(cons(cons(head(args), null), xaChkPushExprs(tail(args), true, rem)), allowStash);
  } else {
    return xaCheckInternalLoop(xaChkPushProperExprs(args, null, rem), allowStash);
  }
}

/**
 * Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
 * forbidden `__xa_*` ops.
 */
export function xaCheckInternalLoop(stk: unknown, allowStash: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const istop = tail(top);
    if (symbolp(expr)) {
      const sn = al_str(expr);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaCheckInternalLoop(rem, allowStash);
      }
    } else if ((pairp(expr) === null)) {
      return xaCheckInternalLoop(rem, allowStash);
    } else {
      const hd = head(expr);
      if (symbolp(hd)) {
        return xaChkInternalForm(hd, stringDowncase(al_str(hd)), tail(expr), istop, rem, allowStash);
      } else {
        return xaCheckInternalLoop(xaChkPushProperExprs(expr, null, rem), allowStash);
      }
    }
  }
}

/**
 * Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
 * (optionally allowing host stash ops in trusted evaluator builds).
 */
export function xaCheckNoInternalOpsOpts(forms: unknown, allowStash: unknown): unknown {
  return xaCheckInternalLoop(xaChkPushExprs(forms, true, null), allowStash);
}

/**
 * Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
 * `__xa_*` ops.
 */
export function xaCheckNoInternalOps(forms: unknown): unknown {
  return xaCheckNoInternalOpsOpts(forms, null);
}

/**
 * Zero-alloc spine walker for `xa-chk-int-syms-loop`, walking list tails in place and filtering heads by identity
 * and first byte before calling `string-downcase`.
 */
// local
function xaChkIntSymsSpine(xs: unknown, rem: unknown, allowStash: unknown): unknown {
  if (pairp(xs)) {
    const e = head(xs);
    const tl = tail(xs);
    if (pairp(e)) {
      return xaChkIntSymsLoop(cons(e, ((tl === null) ? rem : cons(cons(0n, tl), rem))), allowStash);
    } else if (symbolp(e)) {
      const sn = al_str(e);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaChkIntSymsSpine(tl, rem, allowStash);
      }
    } else {
      return xaChkIntSymsSpine(tl, rem, allowStash);
    }
  } else if (symbolp(xs)) {
    const sn = al_str(xs);
    if (al_truthy(xaChkBadValSymP(sn))) {
      throw new Error(("Forbidden internal compiler op in user code: " + sn));
    } else {
      return xaChkIntSymsLoop(rem, allowStash);
    }
  } else {
    return xaChkIntSymsLoop(rem, allowStash);
  }
}

/**
 * Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
 * shape checks.
 */
export function xaChkIntSymsLoop(stk: unknown, allowStash: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      const sn = al_str(e);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaChkIntSymsLoop(rem, allowStash);
      }
    } else if ((pairp(e) === null)) {
      return xaChkIntSymsLoop(rem, allowStash);
    } else if (al_eq(head(e), 0n)) {
      return xaChkIntSymsSpine(tail(e), rem, allowStash);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
        return xaChkIntSymsLoop(rem, allowStash);
      } else if (al_eq(hd, sym("quasiquote"))) {
        if ((pairp(tl) && (tail(tl) === null))) {
          return xaChkIntSymsLoop(xaChkPushQqUnqRaw([cons(head(tl), 0n)], rem), allowStash);
        } else {
          return xaChkIntSymsLoop(rem, allowStash);
        }
      } else if (symbolp(hd)) {
        const raw = al_str(hd);
        const n = al_len(raw);
        const c0 = ((n > 0n) ? al_at(raw, 0n) : 0n);
        if ((((n >= 5n) && (c0 === 95n) && (al_at(raw, 1n) === 95n)) ||
          (((n === 5n) || (n === 10n)) && ((c0 === 113n) || (c0 === 81n))) ||
          ((n === 6n) && ((c0 === 115n) || (c0 === 83n))) ||
          ((n === 9n) && ((c0 === 100n) || (c0 === 68n))))) {
          const hn = stringDowncase(raw);
          if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
            return xaChkIntSymsLoop(rem, allowStash);
          } else if (al_equal(hn, "quasiquote")) {
            if ((pairp(tl) && (tail(tl) === null))) {
              return xaChkIntSymsLoop(xaChkPushQqUnqRaw([cons(head(tl), 0n)], rem), allowStash);
            } else {
              return xaChkIntSymsLoop(rem, allowStash);
            }
          } else if (al_truthy(xaChkBadOpHeadOpts(hn, allowStash))) {
            throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
          } else {
            return xaChkIntSymsSpine(xaNtDeclArgs(hn, tl), rem, allowStash);
          }
        } else {
          return xaChkIntSymsSpine(tl, rem, allowStash);
        }
      } else {
        return xaChkIntSymsSpine(e, rem, allowStash);
      }
    }
  }
}

/**
 * Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
 * (optionally allowing host stash ops in trusted evaluator builds).
 */
export function xaCheckNoInternalSymsOnlyOpts(forms: unknown, allowStash: unknown): unknown {
  return xaChkIntSymsLoop(xaChkPushList(forms, null), allowStash);
}

/** Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references. */
export function xaCheckNoInternalSymsOnly(forms: unknown): unknown {
  return xaCheckNoInternalSymsOnlyOpts(forms, null);
}

/** Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine. */
export function xaSbStdOrIntNameP(s: unknown): unknown {
  const low = stringDowncase(s);
  return (
    (al_bool((al_len(low) >= 7n)) && al_equal(al_sub(low, 0n, 7n), "xa-std-")) ||
    (
      (al_bool((al_len(low) >= 8n)) && al_equal(al_sub(low, 0n, 8n), "xa-pvec-")) ||
      (al_bool((al_len(low) >= 5n)) && al_equal(al_sub(low, 0n, 5n), "__xa_"))
    )
  );
}

/** Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names. */
export function xaSbCheckNoStdRedef(forms: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defvar"))) {
        const nm = (pairp(tail(f)) ? xaDefHdrName(nth(1n, f)) : null);
        if (((!(nm === null)) && al_truthy(xaSbStdOrIntNameP(al_str(nm))))) {
          throw new Error("Sandbox forbids redefining stdlib/internal functions");
        } else {
          return xaSbCheckNoStdRedef(tail(forms));
        }
      } else {
        return xaSbCheckNoStdRedef(tail(forms));
      }
    } else {
      return xaSbCheckNoStdRedef(tail(forms));
    }
  }
}

/** Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits. */
export function xaSbCheckProperList(xs: unknown, lim: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((lim <= 0n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if (pairp(xs)) {
    return xaSbCheckProperList(tail(xs), (lim - 1n));
  } else {
    throw new Error("Sandbox improper list in code position");
  }
}

/** Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode. */
export function xaSbCheckQuotedLoop(qstk: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((qstk === null)) {
    return qcnt;
  } else {
    const top = head(qstk);
    const rem = tail(qstk);
    const val = head(top);
    const d = tail(top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if (pairp(val)) {
      const s1 = cons(cons(tail(val), d), rem);
      return xaSbCheckQuotedLoop(cons(cons(head(val), (d + 1n)), s1), (qcnt + 1n));
    } else {
      return xaSbCheckQuotedLoop(rem, qcnt);
    }
  }
}

/** Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget. */
export function xaSbCheckQuoted(datum: unknown, depth: unknown, nodes: unknown): unknown {
  const qcnt = xaSbCheckQuotedLoop([cons(datum, depth)], 0n);
  const nn = (nodes + (qcnt + 1n));
  if ((nn > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else {
    return nn;
  }
}

/**
 * Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
 * and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
 */
export function xaSbCheckQqVec(xs: unknown, d: unknown, qqd: unknown, qstk: unknown, astk: unknown, nodes: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return xaSbCheckQqLoop(qstk, astk, nodes, qcnt);
  } else if ((pairp(xs) === null)) {
    throw new Error("Malformed vector literal");
  } else {
    const el = head(xs);
    const rest = tail(xs);
    if ((al_equal(qqd, 0n) &&
      pairp(el) &&
      symbolp(head(el)) &&
      al_equal(stringDowncase(al_str(head(el))), "unquote-splicing"))) {
      if ((xaQqOneArgP(tail(el)) === null)) {
        throw new Error("Sandbox improper list in code position");
      } else {
        return xaSbCheckQqVec(rest, d, qqd, qstk, cons(cons(nth(1n, el), (d + 1n)), astk), (nodes + 2n), (qcnt + 1n));
      }
    } else {
      return xaSbCheckQqVec(rest, d, qqd, cons([el, (d + 1n), qqd], qstk), astk, (nodes + 1n), (qcnt + 1n));
    }
  }
}

/** Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes. */
export function xaSbCheckQqLoop(qstk: unknown, astk: unknown, nodes: unknown, qcnt: unknown): unknown {
  if ((qcnt > 4096n)) {
    throw new Error("Sandbox quoted literal too large");
  } else if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((qstk === null)) {
    return cons(astk, nodes);
  } else {
    const top = head(qstk);
    const rem = tail(qstk);
    const val = nth(0n, top);
    const d = nth(1n, top);
    const qqd = nth(2n, top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(val) === null)) {
      return xaSbCheckQqLoop(rem, astk, (nodes + 1n), qcnt);
    } else {
      const hd = head(val);
      const tl = tail(val);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xaSbCheckQqVec(tl, d, qqd, rem, astk, (nodes + 1n), (qcnt + 1n));
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else if (al_equal(qqd, 0n)) {
          return xaSbCheckQqLoop(rem, cons(cons(head(tl), (d + 1n)), astk), (nodes + 2n), qcnt);
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd - 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote-splicing"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else if (al_equal(qqd, 0n)) {
          throw new Error("unquote-splicing (,@) only valid inside list quasiquote");
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd - 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "quasiquote"))) {
        if ((xaQqOneArgP(tl) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else {
          return xaSbCheckQqLoop(cons([head(tl), (d + 1n), (qqd + 1n)], rem), astk, (nodes + 1n), (qcnt + 1n));
        }
      } else if ((al_equal(qqd, 0n) &&
        pairp(hd) &&
        symbolp(head(hd)) &&
        al_equal(stringDowncase(al_str(head(hd))), "unquote-splicing"))) {
        if ((xaQqOneArgP(tail(hd)) === null)) {
          throw new Error("Sandbox improper list in code position");
        } else {
          return xaSbCheckQqLoop(cons([tl, d, 0n], rem), cons(cons(nth(1n, hd), (d + 1n)), astk), (nodes + 2n), (qcnt + 1n));
        }
      } else {
        const s1 = cons([tl, d, qqd], rem);
        return xaSbCheckQqLoop(cons([hd, (d + 1n), qqd], s1), astk, (nodes + 1n), (qcnt + 1n));
      }
    }
  }
}

/** Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget. */
export function xaSbPushListChecked(xs: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return cons(stk, nodes);
  } else if ((pairp(xs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    return xaSbPushListChecked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1n));
  }
}

/** Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits. */
export function xaSbCheckDeclLoop(dstk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((dstk === null)) {
    return nodes;
  } else {
    const top = head(dstk);
    const rem = tail(dstk);
    const node = head(top);
    const d = tail(top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(node) === null)) {
      return xaSbCheckDeclLoop(rem, (nodes + 1n));
    } else {
      const pr = xaSbPushListChecked(node, (d + 1n), rem, (nodes + 1n));
      return xaSbCheckDeclLoop(head(pr), tail(pr));
    }
  }
}

/** Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps. */
export function xaSbCheckLetBnds(bnds: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((bnds === null)) {
    return cons(stk, nodes);
  } else if ((pairp(bnds) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null) || (!(tail(tail(b)) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const lhs = head(b);
      const rhs = nth(1n, b);
      if (symbolp(lhs)) {
        return xaSbCheckLetBnds(tail(bnds), depth, cons(cons(rhs, (depth + 2n)), stk), (nodes + 2n));
      } else if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, lhs), (depth + 2n))], (nodes + 2n));
        return xaSbCheckLetBnds(tail(bnds), depth, cons(cons(rhs, (depth + 2n)), stk), nn);
      } else {
        throw new Error("Sandbox improper list in code position");
      }
    }
  }
}

/** Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget. */
export function xaSbCheckCondCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return cons(stk, nodes);
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const pr = xaSbPushListChecked(cl, (depth + 2n), stk, (nodes + 1n));
      return xaSbCheckCondCls(tail(cls), depth, head(pr), tail(pr));
    }
  }
}

/** Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps. */
export function xaSbCheckCaseCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return cons(stk, nodes);
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckQuoted(head(cl), (depth + 2n), (nodes + 1n));
      const pr = xaSbPushListChecked(tail(cl), (depth + 2n), stk, nn);
      return xaSbCheckCaseCls(tail(cls), depth, head(pr), tail(pr));
    }
  }
}

/** Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity. */
export function xaSbPushPatArgs(xs: unknown, depth: unknown, ordepth: unknown, pstk: unknown, nodes: unknown, arms: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((xs === null)) {
    return [pstk, nodes, arms];
  } else if ((pairp(xs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    return xaSbPushPatArgs(tail(xs), depth, ordepth, cons([head(xs), depth, ordepth], pstk), (nodes + 1n), (arms + 1n));
  }
}

/**
 * Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
 * product <=64.
 */
export function xaSbCheckPatLoop(pstk: unknown, nodes: unknown, orprod: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((pstk === null)) {
    return cons(nodes, orprod);
  } else {
    const top = head(pstk);
    const rem = tail(pstk);
    const pat = nth(0n, top);
    const d = nth(1n, top);
    const od = nth(2n, top);
    if ((d > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(pat) === null)) {
      return xaSbCheckPatLoop(rem, (nodes + 1n), orprod);
    } else {
      const hd = head(pat);
      if (symbolp(hd)) {
        const hn = stringDowncase(al_str(hd));
        if (al_equal(hn, "quote")) {
          if (((pairp(tail(pat)) === null) || (!(tail(tail(pat)) === null)))) {
            throw new Error("Sandbox improper list in code position");
          } else {
            const nn = xaSbCheckQuoted(nth(1n, pat), (d + 1n), (nodes + 1n));
            return xaSbCheckPatLoop(rem, nn, orprod);
          }
        } else if (al_equal(hn, "__xa_vec_lit")) {
          const _ok = xaSbCheckProperList(tail(pat), 4096n);
          const nn = xaSbCheckQuoted(tail(pat), (d + 1n), (nodes + 1n));
          return xaSbCheckPatLoop(rem, nn, orprod);
        } else if (al_equal(hn, "or")) {
          const nod = (od + 1n);
          const pr = xaSbPushPatArgs(tail(pat), (d + 1n), nod, rem, (nodes + 1n), 0n);
          const arms = nth(2n, pr);
          const mult = ((arms > 1n) ? arms : 1n);
          const nprod = (orprod * mult);
          if (((arms > 16n) || (nod > 4n) || (nprod > 64n))) {
            throw new Error("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded");
          } else {
            return xaSbCheckPatLoop(head(pr), nth(1n, pr), nprod);
          }
        } else {
          const pr = xaSbPushPatArgs(tail(pat), (d + 1n), od, rem, (nodes + 1n), 0n);
          return xaSbCheckPatLoop(head(pr), nth(1n, pr), orprod);
        }
      } else {
        const pr = xaSbPushPatArgs(pat, (d + 1n), od, rem, (nodes + 1n), 0n);
        return xaSbCheckPatLoop(head(pr), nth(1n, pr), orprod);
      }
    }
  }
}

/** Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps. */
export function xaSbCheckMatchCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return [stk, nodes, ormult];
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const ppr = xaSbCheckPatLoop([[head(cl), (depth + 2n), 0n]], (nodes + 1n), 1n);
      const nn = head(ppr);
      const nm = ((tail(ppr) > 1n) ? (ormult + tail(ppr)) : ormult);
      if ((nm > 256n)) {
        throw new Error("Sandbox match complexity limit exceeded");
      } else {
        const pr = xaSbPushListChecked(tail(cl), (depth + 2n), stk, nn);
        return xaSbCheckMatchCls(tail(cls), depth, head(pr), tail(pr), nm);
      }
    }
  }
}

/** Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits. */
export function xaSbCheckRecvCls(cls: unknown, depth: unknown, stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((cls === null)) {
    return [stk, nodes, ormult];
  } else if ((pairp(cls) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const pat = head(cl);
      if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        const pr1 = xaSbPushListChecked(tail(pat), (depth + 2n), stk, (nodes + 1n));
        const pr2 = xaSbPushListChecked(tail(cl), (depth + 2n), head(pr1), tail(pr1));
        return xaSbCheckRecvCls(tail(cls), depth, head(pr2), tail(pr2), ormult);
      } else {
        const ppr = xaSbCheckPatLoop([[pat, (depth + 2n), 0n]], (nodes + 1n), 1n);
        const nn = head(ppr);
        const nm = ((tail(ppr) > 1n) ? (ormult + tail(ppr)) : ormult);
        if ((nm > 256n)) {
          throw new Error("Sandbox match complexity limit exceeded");
        } else {
          const rest = tail(cl);
          const exprs = (
            (pairp(rest) && symbolp(head(rest)) && al_equal(stringDowncase(al_str(head(rest))), ":when"))
              ? tail(rest)
              : rest
          );
          const pr = xaSbPushListChecked(exprs, (depth + 2n), stk, nn);
          return xaSbCheckRecvCls(tail(cls), depth, head(pr), tail(pr), nm);
        }
      }
    }
  }
}

/** Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits. */
export function xaSbCheckLamParams(ps: unknown, depth: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((ps === null)) {
    return nodes;
  } else if ((pairp(ps) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaSbCheckLamParams(tail(ps), depth, (nodes + 1n));
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)) === null))) {
      const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
      return xaSbCheckLamParams(tail(ps), depth, nn);
    } else {
      throw new Error("Sandbox improper list in code position");
    }
  }
}

/**
 * Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
 * sandbox caps.
 */
export function xaSbCheckTypedParams(ps: unknown, depth: unknown, nodes: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((ps === null)) {
    return nodes;
  } else if ((pairp(ps) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xaSbCheckTypedParams(tail(ps), depth, (nodes + 1n));
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)))) {
      if ((tail(tail(p)) === null)) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
        return xaSbCheckTypedParams(tail(ps), depth, nn);
      } else if ((tail(tail(tail(p))) === null)) {
        const nn = xaSbCheckDeclLoop([cons(nth(1n, p), (depth + 2n))], (nodes + 1n));
        const nn2 = xaSbAstLoop([cons(nth(2n, p), (depth + 2n))], nn, 0n);
        return xaSbCheckTypedParams(tail(ps), depth, nn2);
      } else {
        throw new Error("Sandbox improper list in code position");
      }
    } else {
      throw new Error("Sandbox improper list in code position");
    }
  }
}

/** Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names. */
export function xaSbCheckDataVars(vs: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if ((pairp(vs) === null)) {
    throw new Error("Sandbox improper list in code position");
  } else {
    const v = head(vs);
    const vn = (symbolp(v) ? al_str(v) : ((pairp(v) && symbolp(head(v))) ? al_str(head(v)) : ""));
    if (((al_len(vn) > 0n) && al_truthy(xaSbStdOrIntNameP(vn)))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      return xaSbCheckDataVars(tail(vs));
    }
  }
}

/** Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps. */
export function xaSbAstForm(hd: unknown, hn: unknown, args: unknown, depth: unknown, rem: unknown, nodes: unknown, ormult: unknown): unknown {
  if (al_equal(hn, "quote")) {
    if (((pairp(args) === null) || (!(tail(args) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckQuoted(head(args), (depth + 1n), nodes);
      return xaSbAstLoop(rem, nn, ormult);
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (((pairp(args) === null) || (!(tail(args) === null)))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const qpr = xaSbCheckQqLoop([[head(args), (depth + 1n), 0n]], rem, (nodes + 1n), 0n);
      return xaSbAstLoop(head(qpr), tail(qpr), ormult);
    }
  } else if (al_equal(hn, "__xa_vec_lit")) {
    const _ok = xaSbCheckProperList(args, 4096n);
    const nn = xaSbCheckQuoted(args, (depth + 1n), nodes);
    return xaSbAstLoop(rem, nn, ormult);
  } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const bpr = xaSbCheckLetBnds(head(args), depth, rem, nodes);
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), head(bpr), tail(bpr));
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if (al_equal(hn, "cond")) {
    const pr = xaSbCheckCondCls(args, depth, rem, nodes);
    return xaSbAstLoop(head(pr), tail(pr), ormult);
  } else if (al_equal(hn, "case")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const cpr = xaSbCheckCaseCls(tail(args), depth, cons(cons(head(args), (depth + 1n)), rem), (nodes + 1n));
      return xaSbAstLoop(head(cpr), tail(cpr), ormult);
    }
  } else if (al_equal(hn, "match")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const mpr = xaSbCheckMatchCls(tail(args), depth, cons(cons(head(args), (depth + 1n)), rem), (nodes + 1n), ormult);
      return xaSbAstLoop(nth(0n, mpr), nth(1n, mpr), nth(2n, mpr));
    }
  } else if (al_equal(hn, "recv-match")) {
    const rpr = xaSbCheckRecvCls(args, depth, rem, (nodes + 1n), ormult);
    return xaSbAstLoop(nth(0n, rpr), nth(1n, rpr), nth(2n, rpr));
  } else if (al_equal(hn, "lambda")) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckLamParams(head(args), depth, nodes);
      const lh = xaParseLambdaHdr(args);
      const rn = (al_truthy(nth(2n, lh)) ? xaSbCheckDeclLoop([cons(nth(3n, lh), (depth + 1n))], nn) : nn);
      const pr = xaSbPushListChecked(nth(4n, lh), (depth + 1n), rem, rn);
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if ((pairp(args) === null)) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const nn = xaSbCheckLamParams(head(args), depth, nodes);
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), rem, nn);
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "defun") ||
    al_equal(hn, "def") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    const fn0 = (pairp(args) ? xaDefHdrName(head(args)) : null);
    if (((pairp(args) === null) || (fn0 === null) || (pairp(tail(args)) === null))) {
      throw new Error("Sandbox improper list in code position");
    } else if (al_truthy(xaSbStdOrIntNameP(al_str(fn0)))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      const hn0 = (
        pairp(head(args))
          ? xaSbCheckDeclLoop([cons(head(args), (depth + 1n))], (nodes + 1n))
          : (nodes + 1n)
      );
      const pn = xaSbCheckTypedParams(nth(1n, args), depth, hn0);
      const rest = tail(tail(args));
      if (al_truthy(xaDefunHasRetP(rest))) {
        const rn = xaSbCheckDeclLoop([cons(nth(1n, rest), (depth + 1n))], pn);
        const pr = xaSbPushListChecked(tail(tail(rest)), (depth + 1n), rem, rn);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      } else {
        const pr = xaSbPushListChecked(rest, (depth + 1n), rem, pn);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      }
    }
  } else if (al_equal(hn, "defvar")) {
    if (((pairp(args) === null) || (symbolp(head(args)) === null))) {
      throw new Error("Sandbox improper list in code position");
    } else if (al_truthy(xaSbStdOrIntNameP(al_str(head(args))))) {
      throw new Error("Sandbox forbids redefining stdlib/internal functions");
    } else {
      const pr = xaSbPushListChecked(tail(args), (depth + 1n), rem, (nodes + 1n));
      return xaSbAstLoop(head(pr), tail(pr), ormult);
    }
  } else if ((al_equal(hn, "defstruct") ||
    al_equal(hn, "struct") ||
    al_equal(hn, "data") ||
    al_equal(hn, "type"))) {
    if (((pairp(args) === null) ||
      ((symbolp(head(args)) === null) && (!(pairp(head(args)) && symbolp(head(head(args)))))))) {
      throw new Error("Sandbox improper list in code position");
    } else {
      const tn0 = (symbolp(head(args)) ? head(args) : head(head(args)));
      if (al_truthy(xaSbStdOrIntNameP(al_str(tn0)))) {
        throw new Error("Sandbox forbids redefining stdlib/internal functions");
      } else {
        const _dok = (al_equal(hn, "data") ? xaSbCheckDataVars(tail(args)) : true);
        const dpr = xaSbPushListChecked((pairp(head(args)) ? args : tail(args)), (depth + 1n), null, (nodes + 1n));
        const nn = xaSbCheckDeclLoop(head(dpr), tail(dpr));
        return xaSbAstLoop(rem, nn, ormult);
      }
    }
  } else {
    const pr = xaSbPushListChecked(args, (depth + 1n), rem, nodes);
    return xaSbAstLoop(head(pr), tail(pr), ormult);
  }
}

/** Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps. */
export function xaSbAstLoop(stk: unknown, nodes: unknown, ormult: unknown): unknown {
  if ((nodes > 32768n)) {
    throw new Error("Sandbox AST node limit exceeded");
  } else if ((stk === null)) {
    return nodes;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const node = head(top);
    const depth = tail(top);
    if ((depth > 128n)) {
      throw new Error("Sandbox AST depth limit exceeded");
    } else if ((pairp(node) === null)) {
      return xaSbAstLoop(rem, nodes, ormult);
    } else {
      const hd = head(node);
      if (symbolp(hd)) {
        return xaSbAstForm(hd, stringDowncase(al_str(hd)), tail(node), depth, rem, nodes, ormult);
      } else {
        const pr = xaSbPushListChecked(node, (depth + 1n), rem, nodes);
        return xaSbAstLoop(head(pr), tail(pr), ormult);
      }
    }
  }
}

/** Entry point validating raw user forms against all sandbox AST resource and redefinition invariants. */
export function xaSbValidateAst(forms: unknown): unknown {
  const init = xaSbPushListChecked(forms, 0n, null, 0n);
  return xaSbAstLoop(head(init), tail(init), 0n);
}

/** Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack. */
export function xaPurePushItems(xs: unknown, bnd: unknown, istop: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaPurePushItems(tail(xs), bnd, istop, cons([head(xs), bnd, istop], stk));
  }
}

/** Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking. */
export function xaPureParamNames(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const sym0 = (pairp(p) ? head(p) : p);
    const nacc = (symbolp(sym0) ? cons(sym0, acc) : acc);
    return xaPureParamNames(tail(ps), nacc);
  }
}

/** Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope. */
export function xaPurePushParamPreds(ps: unknown, bnd: unknown, stk: unknown): unknown {
  if ((ps === null)) {
    return stk;
  } else {
    const p = head(ps);
    const ns = (
      (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))
        ? cons([nth(2n, p), bnd, null], stk)
        : stk
    );
    return xaPurePushParamPreds(tail(ps), bnd, ns);
  }
}

/** Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope. */
export function xaPurePushLet(bnds: unknown, bnd: unknown, body: unknown, stk: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return xaPurePushItems(body, xaSymSetAddList(acc, bnd), null, stk);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const bv = xaMacBndVar(b);
      const nacc = (symbolp(bv) ? cons(bv, acc) : acc);
      return xaPurePushLet(tail(bnds), bnd, body, cons([nth(1n, b), bnd, null], stk), nacc);
    } else {
      return xaPurePushLet(tail(bnds), bnd, body, stk, acc);
    }
  }
}

/** Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body. */
export function xaPurePushLetstar(bnds: unknown, bnd: unknown, body: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return xaPurePushItems(body, bnd, null, stk);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const bv = xaMacBndVar(b);
      const nbnd = (symbolp(bv) ? xaAvlPut(al_str(bv), true, bnd) : bnd);
      return xaPurePushLetstar(tail(bnds), nbnd, body, cons([nth(1n, b), bnd, null], stk));
    } else {
      return xaPurePushLetstar(tail(bnds), bnd, body, stk);
    }
  }
}

/** Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack. */
export function xaPurePushCond(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const ns = (pairp(cl) ? xaPurePushItems(cl, bnd, null, stk) : stk);
    return xaPurePushCond(tail(cls), bnd, ns);
  }
}

/** Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys. */
export function xaPurePushCase(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const ns = (pairp(cl) ? xaPurePushItems(tail(cl), bnd, null, stk) : stk);
    return xaPurePushCase(tail(cls), bnd, ns);
  }
}

/** Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope. */
export function xaPurePushMatch(cls: unknown, bnd: unknown, isrecv: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaPurePushMatch(tail(cls), bnd, isrecv, stk);
    } else {
      const pat = head(cl);
      const crest = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(al_str(head(pat))), ":after"))) {
        const s1 = (pairp(tail(pat)) ? cons([nth(1n, pat), bnd, null], stk) : stk);
        return xaPurePushMatch(tail(cls), bnd, isrecv, xaPurePushItems(crest, bnd, null, s1));
      } else {
        const pvs = xaMacAvlValsStk([xaMacPatFlatVarsLoop([pat], null, null, null)], null);
        const pbnd = xaSymSetAddList(pvs, bnd);
        const exprs = (
          (pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(al_str(head(crest))), ":when"))
            ? tail(crest)
            : crest
        );
        return xaPurePushMatch(tail(cls), bnd, isrecv, xaPurePushItems(exprs, pbnd, null, stk));
      }
    }
  }
}

/**
 * Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
 * `--pure` checking.
 */
export function xaPureTopSkipP(hn: unknown): unknown {
  return (
    al_equal(hn, "import") ||
    (
      al_equal(hn, "export") ||
      (
        al_equal(hn, "extern-c") ||
        (
          al_equal(hn, "export-c") ||
          (
            al_equal(hn, "defstruct") ||
            (
              al_equal(hn, "struct") ||
              (
                al_equal(hn, "data") ||
                (
                  al_equal(hn, "type") ||
                  (
                    al_equal(hn, "__xa_struct_meta") ||
                    (
                      al_equal(hn, "__xa_data_meta") ||
                      (
                        al_equal(hn, "__xa_type_meta") ||
                        (al_equal(hn, "__xa_newtype_meta") || al_equal(hn, "__xa_mod_priv_meta"))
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

/**
 * Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
 * `lambda`/`bind` params.
 */
export function xaPureSyntaxLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const bnd = nth(1n, it);
    const istop = nth(2n, it);
    if ((pairp(expr) === null)) {
      return xaPureSyntaxLoop(rem);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaPureSyntaxLoop(xaPurePushItems(expr, bnd, null, rem));
      } else {
        const raw = al_str(hd);
        const hn = stringDowncase(raw);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaPureSyntaxLoop(rem);
        } else if (al_equal(hn, "quasiquote")) {
          if ((pairp(args) && (tail(args) === null))) {
            return xaPureSyntaxLoop(cons([xaQqExpandArgs(args), bnd, null], rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_equal(hn, "defmacro"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(xaPurePushItems(tail(tail(args)), bnd, null, rem));
          }
        } else if ((al_truthy(istop) && al_equal(hn, "module"))) {
          if ((pairp(args) && pairp(tail(args)))) {
            return xaPureSyntaxLoop(xaPurePushItems(tail(args), bnd, true, rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_equal(hn, "__xa_mod_top"))) {
          if ((pairp(args) && pairp(tail(args)))) {
            return xaPureSyntaxLoop(cons([nth(1n, args), bnd, true], rem));
          } else {
            return xaPureSyntaxLoop(rem);
          }
        } else if ((al_truthy(istop) && al_truthy(xaPureTopSkipP(hn)))) {
          return xaPureSyntaxLoop(rem);
        } else if (al_equal(hn, "defvar")) {
          throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
        } else if (al_equal(hn, "setq")) {
          throw new Error("Pure error: Alien is strictly pure; setq is not supported");
        } else if (al_equal(hn, "while")) {
          throw new Error("Pure error: Alien is strictly pure; while is not supported");
        } else if ((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            const ps = nth(1n, args);
            const fntps = (
              pairp(head(args))
                ? xaStrListToAvl(nth(2n, xaParseFnHdr(head(args), "Function error")), null)
                : null
            );
            const nbnd = xaSymSetAddList(xaPureParamNames(ps, null), bnd);
            const sig = xaSplitDefunSig(tail(tail(args)));
            const s1 = xaPurePushItems(nth(4n, sig), nbnd, null, xaPurePushParamPreds(ps, nbnd, rem));
            const sp = (
              (al_truthy(head(sig)) && pairp(nth(1n, sig)))
                ? xaSplitRetRefinementTp(nth(1n, sig), null, null, fntps)
                : cons(null, null)
            );
            const s2 = ((tail(sp) === null) ? s1 : cons([tail(sp), xaAvlPut("result", true, nbnd), null], s1));
            return xaPureSyntaxLoop(s2);
          }
        } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else if (al_truthy(xaProperListP(head(args)))) {
            return xaPureSyntaxLoop(xaPurePushLet(head(args), bnd, tail(args), rem, null));
          } else {
            return xaPureSyntaxLoop(xaPurePushItems(args, bnd, null, rem));
          }
        } else if (al_equal(hn, "let*")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(xaPurePushLetstar(head(args), bnd, tail(args), rem));
          }
        } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaPureSyntaxLoop(rem);
          } else {
            const nbnd = xaSymSetAddList(xaPureParamNames(xaPureIdChk(head(args)), null), bnd);
            return xaPureSyntaxLoop(cons([nth(1n, args), bnd, null], xaPurePushItems(tail(tail(args)), nbnd, null, rem)));
          }
        } else if (al_equal(hn, "lambda")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            const _idok = xaPureIdChk(xaRefLamStripPreds(head(args)));
            const lh = xaParseLambdaHdr(args);
            const _retok = (
              (al_truthy(nth(2n, lh)) && al_truthy(xaLamRetHasUniqP(nth(3n, lh))))
                ? (() => { throw new Error("Type error: uniqueness annotation ! is not supported in lambda return type"); })()
                : true
            );
            const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
            return xaPureSyntaxLoop(xaPurePushItems(nth(4n, lh), nbnd, null, rem));
          }
        } else if (al_equal(hn, "cond")) {
          return xaPureSyntaxLoop(xaPurePushCond(args, bnd, rem));
        } else if (al_equal(hn, "case")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(cons([head(args), bnd, null], xaPurePushCase(tail(args), bnd, rem)));
          }
        } else if (al_equal(hn, "match")) {
          if ((pairp(args) === null)) {
            return xaPureSyntaxLoop(rem);
          } else {
            return xaPureSyntaxLoop(cons([head(args), bnd, null], xaPurePushMatch(tail(args), bnd, null, rem)));
          }
        } else if (al_equal(hn, "recv-match")) {
          return xaPureSyntaxLoop(xaPurePushMatch(args, bnd, true, rem));
        } else {
          return xaPureSyntaxLoop(xaPurePushItems(args, bnd, null, rem));
        }
      }
    }
  }
}

/** Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation. */
export function xaPureTypedBinderP(ps: unknown): unknown {
  if (pairp(ps)) {
    if (pairp(head(ps))) {
      return true;
    } else {
      return xaPureTypedBinderP(tail(ps));
    }
  } else {
    return null;
  }
}

/** Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types. */
export function xaPureIdChkLoop(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    throw new Error("Malformed lambda/bind parameter specification");
  } else {
    const p = head(ps);
    if ((symbolp(p) && (al_bool((p === null)) === null))) {
      return xaPureIdChkLoop(tail(ps));
    } else if ((pairp(p) &&
      al_truthy(xaProperListP(p)) &&
      symbolp(head(p)) &&
      (al_bool((head(p) === null)) === null) &&
      pairp(tail(p)) &&
      (tail(tail(p)) === null))) {
      if (al_truthy(xaTypeIsUniqueP(nth(1n, p)))) {
        throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
      } else {
        const _b = xaBorChkLambdaParam(nth(1n, p));
        return xaPureIdChkLoop(tail(ps));
      }
    } else {
      throw new Error("Malformed lambda/bind parameter specification");
    }
  }
}

/** Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders. */
export function xaPureIdChk(ps: unknown): unknown {
  const _ok = xaPureIdChkLoop(ps);
  return ps;
}

/**
 * Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
 * typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
 */
export function xaChkBinderUniqLoop(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return true;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && al_truthy(xaTypeIsUniqueP(nth(1n, head(ps)))))) {
    throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))))) {
    const _b = xaBorChkLambdaParam(nth(1n, head(ps)));
    return xaChkBinderUniqLoop(tail(ps));
  } else {
    return xaChkBinderUniqLoop(tail(ps));
  }
}

/**
 * Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
 * `--no-typecheck`.
 */
export function xaChkBinderNotValuesLoop(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return true;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))))) {
    const _ok = xaChkNotValuesType(nth(1n, head(ps)));
    return xaChkBinderNotValuesLoop(tail(ps));
  } else {
    return xaChkBinderNotValuesLoop(tail(ps));
  }
}

/**
 * Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
 * `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
 */
export function xaChkLamHdrTypes(lh: unknown): unknown {
  const ps = nth(0n, lh);
  const _uq = xaChkBinderUniqLoop(ps);
  const _nv = xaChkBinderNotValuesLoop(ps);
  if ((al_truthy(nth(2n, lh)) && al_truthy(xaLamRetHasUniqP(nth(3n, lh))))) {
    throw new Error("Type error: uniqueness annotation ! is not supported in lambda/bind");
  } else if (al_truthy(nth(2n, lh))) {
    return xaBorChkNotHere(nth(3n, lh));
  } else {
    return true;
  }
}

/** Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`). */
export function xaCheckPureSyntax(forms: unknown): unknown {
  return xaPureSyntaxLoop(xaPurePushItems(forms, null, true, null));
}

/**
 * True when raw AST worklist `stk` contains a vector object or `__xa_vec_lit` symbol (failing closed to sandbox
 * so quoted vector literals `'#(1 2)` compile as true vectors rather than lists).
 */
// local
function xaFevHasVeclitP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (vecp(x)) {
      return true;
    } else if (symbolp(x)) {
      if (al_equal(stringDowncase(al_str(x)), "__xa_vec_lit")) {
        return true;
      } else {
        return xaFevHasVeclitP(rem);
      }
    } else if (pairp(x)) {
      return xaFevHasVeclitP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaFevHasVeclitP(rem);
    }
  }
}

/** Verify a quasiquote template is structurally valid (and contains no vector literals) before calling `xa-qq-expand-args`. */
// local
function xaFevQqOkP(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if (vecp(e)) {
      return null;
    } else if ((!pairp(e))) {
      return xaFevQqOkP(rem);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return null;
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote"))) {
        if ((pairp(tl) && (tail(tl) === null))) {
          if ((d === 0n)) {
            return xaFevQqOkP(rem);
          } else {
            return xaFevQqOkP(cons(cons(head(tl), al_wrap((d - 1n))), rem));
          }
        } else {
          return null;
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "unquote-splicing"))) {
        if ((pairp(tl) && (tail(tl) === null) && (d > 0n))) {
          return xaFevQqOkP(cons(cons(head(tl), al_wrap((d - 1n))), rem));
        } else {
          return null;
        }
      } else if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "quasiquote"))) {
        if ((pairp(tl) && (tail(tl) === null))) {
          return xaFevQqOkP(cons(cons(head(tl), al_wrap((d + 1n))), rem));
        } else {
          return null;
        }
      } else if (((d === 0n) &&
        pairp(hd) &&
        symbolp(head(hd)) &&
        al_equal(stringDowncase(al_str(head(hd))), "unquote-splicing"))) {
        if ((pairp(tail(hd)) && (tail(tail(hd)) === null))) {
          return xaFevQqOkP(cons(cons(tl, 0n), rem));
        } else {
          return null;
        }
      } else {
        return xaFevQqOkP(cons(cons(hd, d), cons(cons(tl, d), rem)));
      }
    }
  }
}

/** Lower a `->>` pipeline `(x step1 ...)` into nested calls; returns `(t . lowered)` or `nil` on malformed step. */
// local
function xaFevThreadLoop(cur: unknown, steps: unknown): unknown {
  if ((steps === null)) {
    return cons(true, cur);
  } else {
    const st = head(steps);
    if ((symbolp(st) && (!(st === null)) && (!(al_eq(st, true))))) {
      return xaFevThreadLoop([st, cur], tail(steps));
    } else if ((pairp(st) && (xaFevPlen(st, 0n) >= 1n))) {
      return xaFevThreadLoop(xaAppendFast(st, [cur]), tail(steps));
    } else {
      return null;
    }
  }
}

/** True when `hn` is a supported direct-host builtin and `argc` matches its exact arity. */
// local
function xaFevBiArityOkP(hn: unknown, argc: unknown): unknown {
  if (al_truthy(xaStrIn(hn, "list", "append", "cat", "string-append"))) {
    return true;
  } else if (al_truthy(xaStrIn(
    hn,
    "car",
    "cdr",
    "caar",
    "cadr",
    "cdar",
    "cddr",
    "reverse",
    "null",
    "not",
    "pairp",
    "symbolp",
    "stringp",
    "numberp",
    "f64p",
    "vecp",
    "str",
    "sym",
    "string-to-symbol",
    "string-downcase",
    "len",
    "length",
    "string-length",
    "format-sexp",
    "error",
    "__xam_spl",
    "xa-std-proper-list-p"
  ))) {
    return al_bool((argc === 1n));
  } else if (al_truthy(xaStrIn(
    hn,
    "cons",
    "nth",
    "eq",
    "equal",
    "member",
    "assoc",
    "char-code-at",
    "at",
    "byte",
    "fx+",
    "fx-",
    "fx*",
    "fx/",
    "fxmod",
    "fx=",
    "fx<",
    "fx>",
    "fx<=",
    "fx>=",
    "+",
    "-",
    "*",
    "/",
    "mod",
    "=",
    "<",
    ">",
    "<=",
    ">=",
    "__xam_mg",
    "__xam_len",
    "__xam_drop"
  ))) {
    return al_bool((argc === 2n));
  } else if (al_truthy(xaStrIn(hn, "sub", "substring", "string-find", "string-eq-at"))) {
    return al_bool((argc === 3n));
  } else {
    return null;
  }
}

/** True when every binding in a `let`/`let*` header is a plain `(sym init)` form (rejecting duplicate binders in `let`). */
// local
function xaFevLetBndsOkP(bs: unknown, isStar: unknown, seen: unknown): unknown {
  if ((bs === null)) {
    return true;
  } else if ((pairp(bs) &&
    pairp(head(bs)) &&
    (xaFevPlen(head(bs), 0n) === 2n) &&
    symbolp(head(head(bs))) &&
    (!(head(head(bs)) === null)) &&
    (!(al_eq(head(head(bs)), true))))) {
    const bn = stringDowncase(al_str(head(head(bs))));
    if ((al_truthy(xaChkBadBindP(bn, null)) || ((!al_truthy(isStar)) && seen.has(bn)))) {
      return null;
    } else {
      return xaFevLetBndsOkP(tail(bs), isStar, (al_truthy(isStar) ? seen : mapPut(seen, bn, true)));
    }
  } else {
    return null;
  }
}

/** Insert a list of lowercase variable names into lexical scope map `lex`, returning `nil` on duplicates. */
// local
function xaFevPutNames(xs: unknown, lex: unknown): unknown {
  if ((xs === null)) {
    return lex;
  } else if (lex.has(head(xs))) {
    return null;
  } else {
    return xaFevPutNames(tail(xs), mapPut(lex, head(xs), true));
  }
}

/** Record one atomic `case` datum key into `seen`, returning `nil` on duplicate or unsupported key so the sandbox handles it. */
// local
function xaFevCaseAddAtom(k: unknown, seen: unknown): unknown {
  if (((k === null) || pairp(k) || vecp(k))) {
    return null;
  } else if ((symbolp(k) || numberp(k) || f64p(k) || stringp(k))) {
    const nk = (symbolp(k) ? stringToSymbol(stringDowncase(al_str(k))) : k);
    if (seen.has(nk)) {
      return null;
    } else {
      return mapPut(seen, nk, true);
    }
  } else {
    return null;
  }
}

/** Record a list of `case` datum keys into `seen`, returning updated `seen` or `nil` on duplicate/malformed key. */
// local
function xaFevCaseAddList(ks: unknown, seen: unknown): unknown {
  if ((ks === null)) {
    return seen;
  } else if ((!pairp(ks))) {
    return null;
  } else {
    const s1 = xaFevCaseAddAtom(head(ks), seen);
    if ((s1 === null)) {
      return null;
    } else {
      return xaFevCaseAddList(tail(ks), s1);
    }
  }
}

/** Validate one `case` clause key spec (atom, proper key list, or last-only `t`/`else`) and update duplicate-key set `seen`. */
// local
function xaFevCaseKeyAdd(k: unknown, isLast: unknown, seen: unknown): unknown {
  if ((k === null)) {
    return seen;
  } else if ((symbolp(k) && (al_eq(k, true) || al_equal(stringDowncase(al_str(k)), "else")))) {
    if (al_truthy(isLast)) {
      return seen;
    } else {
      return null;
    }
  } else if (pairp(k)) {
    return xaFevCaseAddList(k, seen);
  } else {
    return xaFevCaseAddAtom(k, seen);
  }
}

/**
 * Pre-pass one expression for the direct host macro evaluator, lowering `quasiquote` and `->>`, checking static lexical
 * bindings, shadowed builtin/helper call heads, duplicate `let`/`case` keys, and exact call arities; returns `(t . expr)` or `nil`.
 */
// local
function xaFevPrepEv(e: unknown, lex: unknown, harity: unknown, kstk: unknown): unknown {
  if (((e === null) || al_eq(e, true) || numberp(e) || f64p(e) || stringp(e))) {
    return xaFevPrepCo(e, harity, kstk);
  } else if (symbolp(e)) {
    if (lex.has(stringDowncase(al_str(e)))) {
      return xaFevPrepCo(e, harity, kstk);
    } else {
      return null;
    }
  } else if ((!pairp(e))) {
    return null;
  } else if (((!symbolp(head(e))) || (head(e) === null) || (xaFevPlen(e, 0n) < 1n))) {
    return null;
  } else {
    const hd = head(e);
    const args = tail(e);
    const hn = stringDowncase(al_str(head(e)));
    if (al_equal(hn, "quote")) {
      if ((pairp(args) && (tail(args) === null) && (!al_truthy(xaFevHasVeclitP([head(args)]))))) {
        return xaFevPrepCo(e, harity, kstk);
      } else {
        return null;
      }
    } else if (al_equal(hn, "quasiquote")) {
      if ((pairp(args) && (tail(args) === null) && al_truthy(xaFevQqOkP([cons(head(args), 0n)])))) {
        return xaFevPrepEv(xaQqExpandArgs(args), lex, harity, kstk);
      } else {
        return null;
      }
    } else if (al_equal(hn, "->>")) {
      if (pairp(args)) {
        const th = xaFevThreadLoop(head(args), tail(args));
        if ((th === null)) {
          return null;
        } else {
          return xaFevPrepEv(tail(th), lex, harity, kstk);
        }
      } else {
        return null;
      }
    } else if (al_equal(hn, "if")) {
      const n = xaFevPlen(args, 0n);
      if (((n === 2n) || (n === 3n))) {
        return xaFevPrepList(args, lex, harity, cons([1n, hd], kstk));
      } else {
        return null;
      }
    } else if ((al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn"))) {
      return xaFevPrepList(args, lex, harity, cons([1n, hd], kstk));
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
      const isSt = al_equal(hn, "let*");
      if ((pairp(args) && pairp(tail(args)) && al_truthy(xaFevLetBndsOkP(head(args), isSt, new Map())))) {
        return xaFevPrepBnds(head(args), null, tail(args), hd, lex, lex, isSt, harity, kstk);
      } else {
        return null;
      }
    } else if (al_equal(hn, "cond")) {
      return xaFevPrepCond(args, null, hd, lex, harity, kstk);
    } else if (al_equal(hn, "case")) {
      if (pairp(args)) {
        return xaFevPrepEv(head(args), lex, harity, cons([4n, hd, tail(args), lex], kstk));
      } else {
        return null;
      }
    } else if (lex.has(hn)) {
      return null;
    } else if (harity.has(hn)) {
      if ((xaFevPlen(args, 0n) === (harity.get(hn) ?? null))) {
        return xaFevPrepList(args, lex, harity, cons([1n, hd], kstk));
      } else {
        return null;
      }
    } else if (al_truthy(xaFevBiArityOkP(hn, xaFevPlen(args, 0n)))) {
      return xaFevPrepList(args, lex, harity, cons([1n, hd], kstk));
    } else {
      return null;
    }
  }
}

/** Pre-pass a list of argument/body expressions under `lex` onto continuation stack `kstk`. */
// local
function xaFevPrepList(xs: unknown, lex: unknown, harity: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaFevPrepCo(null, harity, kstk);
  } else {
    return xaFevPrepEv(head(xs), lex, harity, cons([0n, null, tail(xs), lex], kstk));
  }
}

/** Pre-pass `let`/`let*` binding initializers then body expressions tracking static lexical bindings. */
// local
function xaFevPrepBnds(bs: unknown, done: unknown, body: unknown, hd: unknown, olex: unknown, blex: unknown, isSt: unknown, harity: unknown, kstk: unknown): unknown {
  if ((bs === null)) {
    return xaFevPrepList(body, blex, harity, cons([2n, hd, reverse(done)], kstk));
  } else {
    const b = head(bs);
    const bn = stringDowncase(al_str(head(b)));
    const ilev = (al_truthy(isSt) ? blex : olex);
    return xaFevPrepEv(nth(1n, b), ilev, harity, cons([3n, hd, head(b), done, tail(bs), body, olex, mapPut(blex, bn, true), isSt], kstk));
  }
}

/** Pre-pass `cond` clauses validating non-empty clauses and honoring lexical shadowing of `else`. */
// local
function xaFevPrepCond(cls: unknown, done: unknown, hd: unknown, lex: unknown, harity: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaFevPrepCo(cons(hd, reverse(done)), harity, kstk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) && (xaFevPlen(cl, 0n) >= 1n))) {
      const ct = head(cl);
      if ((symbolp(ct) && al_equal(stringDowncase(al_str(ct)), "else") && (!lex.has("else")))) {
        if ((tail(cl) === null)) {
          return null;
        } else {
          return xaFevPrepList(tail(cl), lex, harity, cons([1n, ct], cons([5n, hd, done, tail(cls), lex], kstk)));
        }
      } else {
        return xaFevPrepList(cl, lex, harity, cons([5n, hd, done, tail(cls), lex], kstk));
      }
    } else {
      return null;
    }
  }
}

/** Pre-pass `case` clauses validating key specs (rejecting duplicates) and pre-passing clause body forms under `lex`. */
// local
function xaFevPrepCase(cls: unknown, done: unknown, hd: unknown, scrut: unknown, lex: unknown, harity: unknown, seen: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaFevPrepCo(cons(hd, cons(scrut, reverse(done))), harity, kstk);
  } else {
    const cl = head(cls);
    const rest = tail(cls);
    if ((pairp(cl) && (xaFevPlen(cl, 0n) >= 2n))) {
      const s1 = xaFevCaseKeyAdd(head(cl), al_bool((rest === null)), seen);
      if ((s1 === null)) {
        return null;
      } else {
        return xaFevPrepList(tail(cl), lex, harity, cons([6n, hd, scrut, head(cl), done, rest, lex, s1], kstk));
      }
    } else {
      return null;
    }
  }
}

/** Continuation dispatcher for `xa-fev-prep-ev`. */
// local
function xaFevPrepCo(val: unknown, harity: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return cons(true, val);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if ((k === 0n)) {
      const nd = cons(val, nth(1n, fr));
      const td = nth(2n, fr);
      if ((td === null)) {
        return xaFevPrepCo(reverse(nd), harity, rem);
      } else {
        return xaFevPrepEv(head(td), nth(3n, fr), harity, cons([0n, nd, tail(td), nth(3n, fr)], rem));
      }
    } else if ((k === 1n)) {
      return xaFevPrepCo(cons(nth(1n, fr), val), harity, rem);
    } else if ((k === 2n)) {
      return xaFevPrepCo(cons(nth(1n, fr), cons(nth(2n, fr), val)), harity, rem);
    } else if ((k === 3n)) {
      return xaFevPrepBnds(nth(4n, fr), cons([nth(2n, fr), val], nth(3n, fr)), nth(5n, fr), nth(1n, fr), nth(6n, fr), nth(7n, fr), nth(8n, fr), harity, rem);
    } else if ((k === 4n)) {
      return xaFevPrepCase(nth(2n, fr), null, nth(1n, fr), val, nth(3n, fr), harity, new Map(), rem);
    } else if ((k === 5n)) {
      return xaFevPrepCond(nth(3n, fr), cons(val, nth(2n, fr)), nth(1n, fr), nth(4n, fr), harity, rem);
    } else {
      return xaFevPrepCase(nth(5n, fr), cons(cons(nth(3n, fr), val), nth(4n, fr)), nth(1n, fr), nth(2n, fr), nth(6n, fr), harity, nth(7n, fr), rem);
    }
  }
}

/** Normalize a simple scalar/list type annotation (`i64`, `str`, `bool`, `sym`, `any`, `list`) to a tag, else `nil`. */
// local
function xaFevScalarTy(rawt: unknown): unknown {
  if ((symbolp(rawt) && (!(rawt === null)))) {
    const s = stringDowncase(al_str(rawt));
    if ((al_equal(s, "i64") ||
      al_equal(s, "str") ||
      al_equal(s, "bool") ||
      al_equal(s, "sym") ||
      al_equal(s, "any") ||
      al_equal(s, "list"))) {
      return s;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Parse helper parameter specs (bare symbols or 2-elem `(sym ScalarType)`) into `(names . tys)`, else `nil`. */
// local
function xaFevParseHparams(ps: unknown, nacc: unknown, tacc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(nacc), reverse(tacc));
  } else if ((!pairp(ps))) {
    return null;
  } else {
    const p = head(ps);
    if ((symbolp(p) &&
      (!(p === null)) &&
      (!(al_eq(p, true))) &&
      (!(al_equal(stringDowncase(al_str(p)), "&rest"))))) {
      const bn = stringDowncase(al_str(p));
      if (al_truthy(xaChkBadBindP(bn, null))) {
        return null;
      } else {
        return xaFevParseHparams(tail(ps), cons(bn, nacc), cons(null, tacc));
      }
    } else if ((pairp(p) &&
      (xaFevPlen(p, 0n) === 2n) &&
      symbolp(head(p)) &&
      (!(head(p) === null)) &&
      (!(al_eq(head(p), true))))) {
      const bn = stringDowncase(al_str(head(p)));
      const ty = xaFevScalarTy(nth(1n, p));
      if (((ty === null) || al_truthy(xaChkBadBindP(bn, null)))) {
        return null;
      } else {
        return xaFevParseHparams(tail(ps), cons(bn, nacc), cons(ty, tacc));
      }
    } else {
      return null;
    }
  }
}

/** True when helper form head `hhd` is a type/data/struct declaration ignored unless its ops are actually called. */
// local
function xaFevTypeDeclP(hhd: unknown): unknown {
  return (
    al_equal(hhd, "struct") ||
    (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
  );
}

/**
 * Collect eligible helper names and exact arities into `harity`, recording struct/data generated ops as `-1`
 * (so any call fails closed to sandbox) and returning `nil` on duplicate or malformed helpers.
 */
// local
function xaFevCollectHnames(helpers: unknown, harity: unknown): unknown {
  if (((helpers === null) || (harity === null))) {
    return harity;
  } else {
    const hf = head(helpers);
    if ((pairp(hf) && symbolp(head(hf)))) {
      const hhd = stringDowncase(al_str(head(hf)));
      if (al_truthy(xaFevTypeDeclP(hhd))) {
        return xaFevCollectHnames(tail(helpers), xaUmacFevAddTdecl(hhd, hf, harity));
      } else if (((xaFevPlen(hf, 0n) >= 4n) &&
        symbolp(nth(1n, hf)) &&
        (!(nth(1n, hf) === null)) &&
        (al_equal(hhd, "def") ||
          al_equal(hhd, "defun") ||
          al_equal(hhd, "def-") ||
          al_equal(hhd, "defun-local")))) {
        const hnm = stringDowncase(al_str(nth(1n, hf)));
        const np = xaFevPlen(nth(2n, hf), 0n);
        if (((np < 0n) || harity.has(hnm))) {
          return null;
        } else {
          return xaFevCollectHnames(tail(helpers), mapPut(harity, hnm, np));
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** True when any helper parameter type list contains an explicit non-nil type annotation. */
// local
function xaFevAnyTyP(tys: unknown): unknown {
  if ((tys === null)) {
    return null;
  } else if ((!(head(tys) === null))) {
    return true;
  } else {
    return xaFevAnyTyP(tail(tys));
  }
}

/** Index eligible pure helpers into `(fn-map . has-typed-p)`, checking lexical scope, arity, and rejecting vector literals. */
// local
function xaFevIndexHelpers(helpers: unknown, harity: unknown, fnMap: unknown, typedP: unknown): unknown {
  if ((helpers === null)) {
    return cons(fnMap, typedP);
  } else {
    const hf = head(helpers);
    const hhd = stringDowncase(al_str(head(hf)));
    if (al_truthy(xaFevTypeDeclP(hhd))) {
      return xaFevIndexHelpers(tail(helpers), harity, fnMap, typedP);
    } else {
      const hnm = stringDowncase(al_str(nth(1n, hf)));
      const pinfo = xaFevParseHparams(nth(2n, hf), null, null);
      const lex0 = ((pinfo === null) ? null : xaFevPutNames(head(pinfo), new Map()));
      const sig = xaSplitDefunSig(tail(tail(tail(hf))));
      const cs = xaSplitDefunContracts(nth(4n, sig), null, null, null);
      const rty = (al_truthy(head(sig)) ? xaFevScalarTy(nth(1n, sig)) : sym("none"));
      const body = nth(4n, sig);
      if (((lex0 === null) ||
        (rty === null) ||
        al_truthy(nth(2n, sig)) ||
        al_truthy(xaFevHasVeclitP(body)) ||
        (!(nth(0n, cs) === null)) ||
        (!(nth(1n, cs) === null)) ||
        (!(nth(2n, cs) === null)) ||
        (body === null))) {
        return null;
      } else {
        const b0 = ((tail(body) === null) ? head(body) : cons(sym("progn"), body));
        const bp = xaFevPrepEv(b0, lex0, harity, null);
        if ((bp === null)) {
          return null;
        } else {
          const rty1 = (al_eq(rty, sym("none")) ? null : rty);
          return xaFevIndexHelpers(tail(helpers), harity, mapPut(fnMap, hnm, [head(pinfo), tail(pinfo), rty1, tail(bp)]), (al_truthy(typedP) ? typedP : ((!(rty1 === null)) ? true : xaFevAnyTyP(tail(pinfo)))));
        }
      }
    }
  }
}

/** Lower symbolic names in a `defmacro` fixed parameter list to lowercase strings. */
// local
function xaFevSymNames(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaFevSymNames(tail(xs), cons(stringDowncase(al_str(head(xs))), acc));
  }
}

/** Index eligible ready `defmacro` definitions into `mac-map`, rejecting empty macro names and vector literals. */
// local
function xaFevIndexMacros(ready: unknown, harity: unknown, macMap: unknown): unknown {
  if ((ready === null)) {
    return macMap;
  } else {
    const mf = head(ready);
    const mname = stringDowncase(al_str(nth(1n, mf)));
    const ps = xaUmacParseParamsLoop(nth(2n, mf), null, null, mname);
    const fixed = xaFevSymNames(head(ps), null);
    const rname = ((tail(ps) === null) ? null : stringDowncase(al_str(tail(ps))));
    const lex0 = xaFevPutNames(fixed, (
      (rname === null)
        ? mapPut(new Map(), "__xam_mid", true)
        : mapPut(mapPut(new Map(), "__xam_mid", true), rname, true)
    ));
    const rawBody = tail(tail(tail(mf)));
    const b0 = ((tail(rawBody) === null) ? head(rawBody) : cons(sym("progn"), rawBody));
    const b1 = xaUmacRwGsEval(b0, null, 0n, null);
    const bp = (
      ((al_len(mname) === 0n) || (lex0 === null) || al_truthy(xaFevHasVeclitP(rawBody)))
        ? null
        : xaFevPrepEv(b1, lex0, harity, null)
    );
    if ((bp === null)) {
      return null;
    } else {
      return xaFevIndexMacros(tail(ready), harity, mapPut(macMap, mname, [fixed, rname, xaFevPlen(fixed, 0n), tail(bp)]));
    }
  }
}

/** True when static type `act` is compatible with declared target type `exp` under Alien gradual typing. */
// local
function xaFevTyCompatP(act: unknown, exp: unknown): unknown {
  if (((exp === null) ||
    al_equal(exp, "any") ||
    al_equal(act, "any") ||
    al_equal(act, "bot") ||
    al_equal(act, exp))) {
    return true;
  } else if ((al_equal(act, "nil") && (al_equal(exp, "bool") || al_equal(exp, "list")))) {
    return true;
  } else if ((al_equal(act, "pair") && al_equal(exp, "list"))) {
    return true;
  } else {
    return null;
  }
}

/** Join two branch static types conservatively. */
// local
function xaFevTyJoin(t1: unknown, t2: unknown): unknown {
  if (al_equal(t1, "bot")) {
    return t2;
  } else if (al_equal(t2, "bot")) {
    return t1;
  } else if (al_equal(t1, t2)) {
    return t1;
  } else if ((al_equal(t1, "unk") || al_equal(t2, "unk"))) {
    return "unk";
  } else if (((al_equal(t1, "pair") || al_equal(t1, "list")) &&
    (al_equal(t2, "pair") || al_equal(t2, "list")))) {
    return "list";
  } else if ((al_equal(t1, "nil") && (al_equal(t2, "bool") || al_equal(t2, "list")))) {
    return t2;
  } else if ((al_equal(t2, "nil") && (al_equal(t1, "bool") || al_equal(t1, "list")))) {
    return t1;
  } else {
    return "any";
  }
}

/** Join a list of branch static types conservatively into `acc`. */
// local
function xaFevTyJoinAll(ts: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return acc;
  } else {
    return xaFevTyJoinAll(tail(ts), xaFevTyJoin(acc, head(ts)));
  }
}

/** Check every argument type in `atys` against helper parameter types `ptys`. */
// local
function xaFevTchkArgsP(atys: unknown, ptys: unknown): unknown {
  if (((atys === null) && (ptys === null))) {
    return true;
  } else if (((atys === null) || (ptys === null))) {
    return null;
  } else if (al_truthy(xaFevTyCompatP(head(atys), head(ptys)))) {
    return xaFevTchkArgsP(tail(atys), tail(ptys));
  } else {
    return null;
  }
}

/** Check every argument type in `atys` against a uniform expected type `exp`. */
// local
function xaFevTchkAllP(atys: unknown, exp: unknown): unknown {
  if ((atys === null)) {
    return true;
  } else if (al_truthy(xaFevTyCompatP(head(atys), exp))) {
    return xaFevTchkAllP(tail(atys), exp);
  } else {
    return null;
  }
}

/** Static type check + result type for builtin `hn` applied to `atys`; returns type string or `nil` on mismatch. */
// local
function xaFevBiTchk(hn: unknown, atys: unknown): unknown {
  if (al_equal(hn, "error")) {
    return "bot";
  } else if (al_truthy(xaStrIn(hn, "cat", "string-append", "string-downcase"))) {
    if (al_truthy(xaFevTchkAllP(atys, "str"))) {
      return "str";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "sub", "substring"))) {
    if (al_truthy(xaFevTchkArgsP(atys, ["str", "i64", "i64"]))) {
      return "str";
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-find")) {
    if (al_truthy(xaFevTchkArgsP(atys, ["str", "str", "i64"]))) {
      return "i64";
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-eq-at")) {
    if (al_truthy(xaFevTchkArgsP(atys, ["str", "i64", "str"]))) {
      return "bool";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "char-code-at", "byte"))) {
    if (al_truthy(xaFevTchkArgsP(atys, ["str", "i64"]))) {
      return "i64";
    } else {
      return null;
    }
  } else if (al_equal(hn, "string-length")) {
    if (al_truthy(xaFevTchkArgsP(atys, ["str"]))) {
      return "i64";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "len", "length"))) {
    return "i64";
  } else if (al_equal(hn, "at")) {
    if (al_truthy(xaFevTyCompatP(nth(1n, atys), "i64"))) {
      if (al_equal(head(atys), "str")) {
        return "i64";
      } else if (al_equal(head(atys), "unk")) {
        return "unk";
      } else {
        return "any";
      }
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "str", "format-sexp"))) {
    return "str";
  } else if (al_truthy(xaStrIn(hn, "sym", "string-to-symbol"))) {
    return "sym";
  } else if (al_truthy(xaStrIn(hn, "fx+", "fx-", "fx*", "fx/", "fxmod", "+", "-", "*", "/", "mod"))) {
    if (al_truthy(xaFevTchkArgsP(atys, ["i64", "i64"]))) {
      return "i64";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "fx=", "fx<", "fx>", "fx<=", "fx>=", "=", "<", ">", "<=", ">="))) {
    if (al_truthy(xaFevTchkArgsP(atys, ["i64", "i64"]))) {
      return "bool";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(
    hn,
    "null",
    "not",
    "pairp",
    "symbolp",
    "stringp",
    "numberp",
    "f64p",
    "vecp",
    "eq",
    "equal",
    "xa-std-proper-list-p"
  ))) {
    return "bool";
  } else if (al_equal(hn, "nth")) {
    if (al_truthy(xaFevTyCompatP(head(atys), "i64"))) {
      return "any";
    } else {
      return null;
    }
  } else if (al_equal(hn, "__xam_mg")) {
    if (al_truthy(xaFevTchkArgsP(atys, ["i64", "str"]))) {
      return "sym";
    } else {
      return null;
    }
  } else if (al_equal(hn, "__xam_len")) {
    if (al_truthy(xaFevTyCompatP(nth(1n, atys), "i64"))) {
      return "i64";
    } else {
      return null;
    }
  } else if (al_equal(hn, "__xam_drop")) {
    if (al_truthy(xaFevTyCompatP(head(atys), "i64"))) {
      return "any";
    } else {
      return null;
    }
  } else if (al_truthy(xaStrIn(hn, "list", "reverse"))) {
    return "list";
  } else if (al_equal(hn, "cons")) {
    return "pair";
  } else {
    return "any";
  }
}

/**
 * Tail-recursive conservative static type checker over pre-passed expressions (invoked only when typed helpers exist
 * so dead-branch call/return mismatches fall back cleanly to the sandbox compiler).
 */
// local
function xaFevTchkEv(e: unknown, tenv: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if ((e === null)) {
    return xaFevTchkCo("nil", fnMap, req, kstk);
  } else if (al_eq(e, true)) {
    return xaFevTchkCo("bool", fnMap, req, kstk);
  } else if (f64p(e)) {
    return xaFevTchkCo("f64", fnMap, req, kstk);
  } else if (numberp(e)) {
    return xaFevTchkCo((() => {
      const d = xaTypIntLitType(e);
      if (al_equal(d, 1n)) {
        return "i64";
      } else if (al_equal(d, 0n)) {
        return "any";
      } else {
        return "int";
      }
    })(), fnMap, req, kstk);
  } else if (stringp(e)) {
    return xaFevTchkCo("str", fnMap, req, kstk);
  } else if (symbolp(e)) {
    return xaFevTchkCo((() => {
      const v = (tenv.get(stringDowncase(al_str(e))) ?? null);
      if ((v === null)) {
        return "any";
      } else {
        return v;
      }
    })(), fnMap, req, kstk);
  } else {
    const hn = stringDowncase(al_str(head(e)));
    const args = tail(e);
    if (al_equal(hn, "quote")) {
      const q = head(args);
      return xaFevTchkCo(((q === null) ? "nil" : (al_eq(q, true) ? "bool" : (symbolp(q) ? "sym" : (stringp(q) ? "str" : (f64p(q) ? "f64" : (numberp(q) ? (() => {
        const d = xaTypIntLitType(q);
        if (al_equal(d, 1n)) {
          return "i64";
        } else if (al_equal(d, 0n)) {
          return "any";
        } else {
          return "int";
        }
      })() : (pairp(q) ? "list" : "any"))))))), fnMap, req, kstk);
    } else if (al_equal(hn, "if")) {
      return xaFevTchkEv(head(args), tenv, fnMap, null, cons([0n, nth(1n, args), (pairp(tail(tail(args))) ? nth(2n, args) : null), tenv, req], kstk));
    } else if (al_equal(hn, "progn")) {
      return xaFevTchkSeq(args, tenv, fnMap, req, kstk);
    } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
      if ((args === null)) {
        return xaFevTchkCo("bool", fnMap, req, kstk);
      } else {
        return xaFevTchkList(args, tenv, fnMap, cons([7n, al_equal(hn, "or"), req], kstk));
      }
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
      const bs = head(args);
      const body = tail(args);
      if ((bs === null)) {
        return xaFevTchkSeq(body, tenv, fnMap, req, kstk);
      } else {
        return xaFevTchkEv(nth(1n, head(bs)), tenv, fnMap, null, cons(
          [2n, stringDowncase(al_str(head(head(bs)))), tail(bs), body, tenv, tenv, al_equal(hn, "let*"), req],
          kstk
        ));
      }
    } else if (al_equal(hn, "cond")) {
      if ((args === null)) {
        return xaFevTchkCo("nil", fnMap, req, kstk);
      } else {
        return xaFevTchkCond(args, "bot", null, tenv, fnMap, req, kstk);
      }
    } else if (al_equal(hn, "case")) {
      return xaFevTchkEv(head(args), tenv, fnMap, null, cons([4n, tail(args), tenv, req], kstk));
    } else if ((args === null)) {
      return xaFevTchkCall(hn, null, fnMap, req, kstk);
    } else {
      return xaFevTchkList(args, tenv, fnMap, cons([6n, hn, req], kstk));
    }
  }
}

/** Type-check a sequence of body expressions, enforcing `req` only on the tail expression. */
// local
function xaFevTchkSeq(xs: unknown, tenv: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaFevTchkCo("nil", fnMap, req, kstk);
  } else if ((tail(xs) === null)) {
    return xaFevTchkEv(head(xs), tenv, fnMap, req, kstk);
  } else {
    return xaFevTchkEv(head(xs), tenv, fnMap, null, cons([8n, tail(xs), tenv, req], kstk));
  }
}

/** Type-check a list of expressions under `tenv`, delivering reversed types to `kstk`. */
// local
function xaFevTchkList(xs: unknown, tenv: unknown, fnMap: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaFevTchkCo(null, fnMap, null, kstk);
  } else {
    return xaFevTchkEv(head(xs), tenv, fnMap, null, cons([5n, null, tail(xs), tenv], kstk));
  }
}

/** Type-check `cond` clauses, checking each clause body against `req` and accounting for implicit nil fallthrough. */
// local
function xaFevTchkCond(cls: unknown, accTy: unknown, hasDef: unknown, tenv: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    if (((!al_truthy(hasDef)) && (!(req === null)) && (!(al_truthy(xaFevTyCompatP("nil", req)))))) {
      return null;
    } else {
      return xaFevTchkCo((al_truthy(hasDef) ? (al_equal(accTy, "bot") ? "nil" : accTy) : xaFevTyJoin(accTy, "nil")), fnMap, req, kstk);
    }
  } else {
    const cl = head(cls);
    const ct = head(cl);
    const cb = tail(cl);
    if ((symbolp(ct) && al_equal(stringDowncase(al_str(ct)), "else") && (!tenv.has("else")))) {
      return xaFevTchkSeq(cb, tenv, fnMap, req, cons([3n, tail(cls), accTy, true, tenv, req], kstk));
    } else {
      return xaFevTchkEv(ct, tenv, fnMap, null, cons([9n, cb, tail(cls), accTy, (al_truthy(hasDef) ? hasDef : al_eq(ct, true)), tenv, req], kstk));
    }
  }
}

/** Type-check `case` clause bodies against `req` and account for implicit nil fallthrough when no default clause exists. */
// local
function xaFevTchkCase(cls: unknown, accTy: unknown, hasDef: unknown, tenv: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    if (((!al_truthy(hasDef)) && (!(req === null)) && (!(al_truthy(xaFevTyCompatP("nil", req)))))) {
      return null;
    } else {
      return xaFevTchkCo((al_truthy(hasDef) ? (al_equal(accTy, "bot") ? "nil" : accTy) : xaFevTyJoin(accTy, "nil")), fnMap, req, kstk);
    }
  } else {
    const cl = head(cls);
    const ck = head(cl);
    const defP = (
      al_truthy(hasDef)
        ? hasDef
        : (symbolp(ck) && (al_eq(ck, true) || al_equal(stringDowncase(al_str(ck)), "else")))
    );
    return xaFevTchkSeq(tail(cl), tenv, fnMap, req, cons([10n, tail(cls), accTy, defP, tenv, req], kstk));
  }
}

/** Verify call `(hn . atys)` against helper signature or builtin table. */
// local
function xaFevTchkCall(hn: unknown, atys: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if (fnMap.has(hn)) {
    const hf = (fnMap.get(hn) ?? null);
    if (al_truthy(xaFevTchkArgsP(atys, nth(1n, hf)))) {
      return xaFevTchkCo((() => {
        const rt = nth(2n, hf);
        if ((rt === null)) {
          const it = nth(4n, hf);
          if ((it === null)) {
            return "bot";
          } else {
            return it;
          }
        } else {
          return rt;
        }
      })(), fnMap, req, kstk);
    } else {
      return null;
    }
  } else {
    const rt = xaFevBiTchk(hn, atys);
    if ((rt === null)) {
      return null;
    } else {
      return xaFevTchkCo(rt, fnMap, req, kstk);
    }
  }
}

/** Continuation dispatcher for `xa-fev-tchk-ev`, failing closed (`nil`) on any type mismatch against `req`. */
// local
function xaFevTchkCo(ty: unknown, fnMap: unknown, req: unknown, kstk: unknown): unknown {
  if (((!(req === null)) && (!(al_truthy(xaFevTyCompatP(ty, req)))))) {
    return null;
  } else if ((kstk === null)) {
    return ty;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if ((k === 0n)) {
      return xaFevTchkEv(nth(1n, fr), nth(3n, fr), fnMap, nth(4n, fr), cons([1n, nth(2n, fr), nth(3n, fr), nth(4n, fr)], rem));
    } else if ((k === 1n)) {
      return xaFevTchkEv(nth(1n, fr), nth(2n, fr), fnMap, nth(3n, fr), cons([11n, ty, nth(3n, fr)], rem));
    } else if ((k === 2n)) {
      const isSt = nth(6n, fr);
      const td = nth(2n, fr);
      const nenv = mapPut(nth(5n, fr), nth(1n, fr), ty);
      if ((td === null)) {
        return xaFevTchkSeq(nth(3n, fr), nenv, fnMap, nth(7n, fr), rem);
      } else {
        return xaFevTchkEv(nth(1n, head(td)), (al_truthy(isSt) ? nenv : nth(4n, fr)), fnMap, null, cons(
          [
            2n,
            stringDowncase(al_str(head(head(td)))),
            tail(td),
            nth(3n, fr),
            nth(4n, fr),
            nenv,
            isSt,
            nth(7n, fr)
          ],
          rem
        ));
      }
    } else if ((k === 3n)) {
      return xaFevTchkCond(nth(1n, fr), xaFevTyJoin(nth(2n, fr), ty), nth(3n, fr), nth(4n, fr), fnMap, nth(5n, fr), rem);
    } else if ((k === 4n)) {
      return xaFevTchkCase(nth(1n, fr), "bot", null, nth(2n, fr), fnMap, nth(3n, fr), rem);
    } else if ((k === 5n)) {
      const nd = cons(ty, nth(1n, fr));
      const td = nth(2n, fr);
      if ((td === null)) {
        return xaFevTchkCo(reverse(nd), fnMap, null, rem);
      } else {
        return xaFevTchkEv(head(td), nth(3n, fr), fnMap, null, cons([5n, nd, tail(td), nth(3n, fr)], rem));
      }
    } else if ((k === 6n)) {
      return xaFevTchkCall(nth(1n, fr), ty, fnMap, nth(2n, fr), rem);
    } else if ((k === 7n)) {
      return xaFevTchkCo((al_truthy(nth(1n, fr)) ? xaFevTyJoinAll(ty, "bot") : (al_equal(head(reverse(ty)), "bool") ? "bool" : "any")), fnMap, nth(2n, fr), rem);
    } else if ((k === 8n)) {
      return xaFevTchkSeq(nth(1n, fr), nth(2n, fr), fnMap, nth(3n, fr), rem);
    } else if ((k === 9n)) {
      if ((nth(1n, fr) === null)) {
        return xaFevTchkCond(nth(2n, fr), xaFevTyJoin(nth(3n, fr), ty), nth(4n, fr), nth(5n, fr), fnMap, nth(6n, fr), rem);
      } else {
        return xaFevTchkSeq(nth(1n, fr), nth(5n, fr), fnMap, nth(6n, fr), cons([3n, nth(2n, fr), nth(3n, fr), nth(4n, fr), nth(5n, fr), nth(6n, fr)], rem));
      }
    } else if ((k === 10n)) {
      return xaFevTchkCase(nth(1n, fr), xaFevTyJoin(nth(2n, fr), ty), nth(3n, fr), nth(4n, fr), fnMap, nth(5n, fr), rem);
    } else {
      return xaFevTchkCo(xaFevTyJoin(nth(1n, fr), ty), fnMap, nth(2n, fr), rem);
    }
  }
}

/** Build initial parameter type map for `xa-fev-tchk-ev`. */
// local
function xaFevTchkPenv(pnames: unknown, ptys: unknown, env: unknown): unknown {
  if ((pnames === null)) {
    return env;
  } else {
    return xaFevTchkPenv(tail(pnames), ((ptys === null) ? null : tail(ptys)), mapPut(env, head(pnames), (((ptys === null) || (head(ptys) === null)) ? "any" : head(ptys))));
  }
}

/** Type-check every indexed helper body in `fn-map`. */
// local
function xaFevTchkHelpers(ks: unknown, fnMap: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else {
    const hf = (fnMap.get(head(ks)) ?? null);
    const tenv = xaFevTchkPenv(nth(0n, hf), nth(1n, hf), new Map());
    if ((xaFevTchkEv(nth(3n, hf), tenv, fnMap, nth(2n, hf), null) === null)) {
      return null;
    } else {
      return xaFevTchkHelpers(tail(ks), fnMap);
    }
  }
}

/** Type-check every indexed macro body in `mac-map` against `fn-map`. */
// local
function xaFevTchkMacros(ks: unknown, macMap: unknown, fnMap: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else {
    const mf = (macMap.get(head(ks)) ?? null);
    const t0 = mapPut(new Map(), "__xam_mid", "i64");
    const t1 = ((nth(1n, mf) === null) ? t0 : mapPut(t0, nth(1n, mf), "list"));
    const tenv = xaFevTchkPenv(nth(0n, mf), null, t1);
    if ((xaFevTchkEv(nth(3n, mf), tenv, fnMap, null, null) === null)) {
      return null;
    } else {
      return xaFevTchkMacros(tail(ks), macMap, fnMap);
    }
  }
}

/** One untyped-helper inference pass: slot 4 := body type under `src` (`unk` on error; uninferred callees read `bot`). */
// local
function xaFevInferPass(ks: unknown, src: unknown, fm: unknown, chg: unknown): unknown {
  if ((ks === null)) {
    return cons(fm, chg);
  } else {
    const hf = (src.get(head(ks)) ?? null);
    const ty = (
      (nth(2n, hf) === null)
        ? xaFevTchkEv(nth(3n, hf), xaFevTchkPenv(nth(0n, hf), nth(1n, hf), new Map()), src, null, null)
        : true
    );
    const it = ((ty === null) ? "unk" : ty);
    if (al_eq(ty, true)) {
      return xaFevInferPass(tail(ks), src, fm, chg);
    } else {
      return xaFevInferPass(tail(ks), src, mapPut(fm, head(ks), [nth(0n, hf), nth(1n, hf), null, nth(3n, hf), it]), (al_truthy(chg) ? chg : al_bool((!(al_equal(it, nth(4n, hf)))))));
    }
  }
}

/** Infer untyped helper result types (the sandbox compiler infers them) to a fixpoint within `n` passes, else `nil`. */
// local
function xaFevInferRtys(fm: unknown, n: unknown): unknown {
  const r = xaFevInferPass(mapKeys(fm), fm, fm, null);
  if ((!al_truthy(tail(r)))) {
    return head(r);
  } else if ((n > 0n)) {
    return xaFevInferRtys(head(r), al_wrap((n - 1n)));
  } else {
    return null;
  }
}

/**
 * Build `(fn-map . mac-map)` for direct host macro evaluation when no builtins are shadowed, all ready macros and
 * helpers lie inside the pure Stage-0 subset, and static checks pass; returns `nil` to fall back to sandbox JIT.
 */
export function xaFevBuildEnv(ready: unknown, helpers: unknown, forms: unknown): unknown {
  if ((!(xaPrepShadowNames(forms, null) === null))) {
    return null;
  } else {
    const hset = xaFevCollectHnames(helpers, new Map());
    if ((hset === null)) {
      return null;
    } else {
      const hres = xaFevIndexHelpers(helpers, hset, new Map(), null);
      if ((hres === null)) {
        return null;
      } else {
        const typedP = tail(hres);
        const fnMap = (al_truthy(typedP) ? xaFevInferRtys(head(hres), 6n) : head(hres));
        const macMap = xaFevIndexMacros(ready, hset, new Map());
        if (((fnMap === null) || (macMap === null))) {
          return null;
        } else if ((al_truthy(typedP) &&
          ((xaFevTchkHelpers(mapKeys(fnMap), fnMap) === null) ||
            (xaFevTchkMacros(mapKeys(macMap), macMap, fnMap) === null)))) {
          return null;
        } else {
          return cons(fnMap, macMap);
        }
      }
    }
  }
}

/** Check whether runtime value `v` satisfies scalar/list guard `ty`, charging fuel on `list` checks; returns remaining fuel or -1. */
// local
function xaFevValTyFuel(v: unknown, ty: unknown, fuel: unknown): unknown {
  if (((ty === null) || al_equal(ty, "any"))) {
    return fuel;
  } else if (al_equal(ty, "bool")) {
    if (((v === null) || al_eq(v, true))) {
      return fuel;
    } else {
      return -1n;
    }
  } else if (al_equal(ty, "i64")) {
    if ((numberp(v) && (!f64p(v)) && al_truthy(xaFixnumFits(v)))) {
      return fuel;
    } else {
      return -1n;
    }
  } else if (al_equal(ty, "str")) {
    if (stringp(v)) {
      return fuel;
    } else {
      return -1n;
    }
  } else if (al_equal(ty, "sym")) {
    if (symbolp(v)) {
      return fuel;
    } else {
      return -1n;
    }
  } else if (al_equal(ty, "list")) {
    const pl = xaFevPlenLim(v, 0n, fuel);
    if ((pl >= 0n)) {
      return al_wrap((fuel - al_wrap((pl + 1n))));
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/** Bind helper arguments `vals` to `pnames` checking scalar/list guards and charging fuel; returns `(cons env rem-fuel)` or `nil`. */
// local
function xaFevBindHargs(pnames: unknown, ptys: unknown, vals: unknown, env: unknown, fuel: unknown): unknown {
  if (((pnames === null) && (vals === null))) {
    return cons(env, fuel);
  } else if (((pnames === null) || (vals === null))) {
    return null;
  } else {
    const f1 = xaFevValTyFuel(head(vals), head(ptys), fuel);
    if ((f1 <= 0n)) {
      return null;
    } else {
      return xaFevBindHargs(tail(pnames), tail(ptys), tail(vals), mapPut(env, head(pnames), head(vals)), f1);
    }
  }
}

/** Bind macro call arguments `args` against `(fixed-names rest-name)` plus `__xam_mid`, returning env or `nil` on arity error. */
// local
function xaFevBindMargs(fixed: unknown, restName: unknown, args: unknown, env: unknown): unknown {
  if ((fixed === null)) {
    if ((!(restName === null))) {
      return mapPut(env, restName, args);
    } else if ((args === null)) {
      return env;
    } else {
      return null;
    }
  } else if ((pairp(args) === null)) {
    return null;
  } else {
    return xaFevBindMargs(tail(fixed), restName, tail(args), mapPut(env, head(fixed), head(args)));
  }
}

/** Fuel-charged `case` key match: returns `(list t matched-bool rem-fuel)` or `nil` on fuel exhaustion (NEVER silently returns miss!). */
// local
function xaFevCaseMatch(k: unknown, v: unknown, fuel: unknown): unknown {
  if ((fuel <= 0n)) {
    return null;
  } else if ((k === null)) {
    return [true, null, al_wrap((fuel - 1n))];
  } else if ((symbolp(k) && (al_eq(k, true) || al_equal(stringDowncase(al_str(k)), "else")))) {
    return [true, true, al_wrap((fuel - 1n))];
  } else if (pairp(k)) {
    const m = xaFevSafeMember(v, k, fuel);
    if ((m === null)) {
      return null;
    } else {
      return [true, al_bool((!(nth(1n, m) === null))), nth(2n, m)];
    }
  } else {
    return xaFevSafeEqual([cons(k, v)], fuel);
  }
}

/** Dispatch a `case` scrutinee value `v` against `clauses` in the CESK evaluator, bailing to sandbox on fuel exhaustion. */
// local
function xaFevCaseStep(v: unknown, cls: unknown, env: unknown, fnMap: unknown, fuel: unknown, mem: unknown, depth: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xaFevCo(null, fnMap, fuel, mem, depth, kstk);
  } else {
    const cl = head(cls);
    const mr = xaFevCaseMatch(head(cl), v, fuel);
    if ((mr === null)) {
      return null;
    } else if (al_truthy(nth(1n, mr))) {
      return xaFevEvalSeq(tail(cl), env, fnMap, nth(2n, mr), mem, depth, kstk);
    } else {
      return xaFevCaseStep(v, tail(cls), env, fnMap, nth(2n, mr), mem, depth, kstk);
    }
  }
}

/** Evaluate a non-empty sequence of body expressions in tail position (only the last expression is in tail position). */
// local
function xaFevEvalSeq(xs: unknown, env: unknown, fnMap: unknown, fuel: unknown, mem: unknown, depth: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaFevCo(null, fnMap, fuel, mem, depth, kstk);
  } else if ((tail(xs) === null)) {
    return xaFevEval(head(xs), env, fnMap, fuel, mem, depth, kstk);
  } else {
    return xaFevEval(head(xs), env, fnMap, fuel, mem, depth, cons([4n, tail(xs), env], kstk));
  }
}

/** Tail-recursive fuel- and memory-bounded CESK expression evaluator for pure Stage-0 macro bodies and helpers. */
// local
function xaFevEval(e: unknown, env: unknown, fnMap: unknown, fuel: unknown, mem: unknown, depth: unknown, kstk: unknown): unknown {
  if (((fuel <= 0n) || (mem <= 0n))) {
    return null;
  } else {
    const f1 = al_wrap((fuel - 1n));
    if (((e === null) || al_eq(e, true) || numberp(e) || f64p(e) || stringp(e))) {
      return xaFevCo(e, fnMap, f1, mem, depth, kstk);
    } else if (symbolp(e)) {
      const nm = stringDowncase(al_str(e));
      if (env.has(nm)) {
        return xaFevCo((env.get(nm) ?? null), fnMap, f1, mem, depth, kstk);
      } else {
        return null;
      }
    } else if ((!pairp(e))) {
      return null;
    } else {
      const hn = stringDowncase(al_str(head(e)));
      const args = tail(e);
      if (al_equal(hn, "quote")) {
        return xaFevCo(head(args), fnMap, f1, mem, depth, kstk);
      } else if (al_equal(hn, "if")) {
        return xaFevEval(head(args), env, fnMap, f1, mem, depth, cons([0n, nth(1n, args), (pairp(tail(tail(args))) ? nth(2n, args) : null), env], kstk));
      } else if (al_equal(hn, "cond")) {
        if ((args === null)) {
          return xaFevCo(null, fnMap, f1, mem, depth, kstk);
        } else {
          const ct = head(head(args));
          const cb = tail(head(args));
          if ((symbolp(ct) && al_equal(stringDowncase(al_str(ct)), "else") && (!env.has("else")))) {
            return xaFevEvalSeq(cb, env, fnMap, f1, mem, depth, kstk);
          } else {
            return xaFevEval(ct, env, fnMap, f1, mem, depth, cons([1n, cb, tail(args), env], kstk));
          }
        }
      } else if (al_equal(hn, "and")) {
        if ((args === null)) {
          return xaFevCo(true, fnMap, f1, mem, depth, kstk);
        } else if ((tail(args) === null)) {
          return xaFevEval(head(args), env, fnMap, f1, mem, depth, kstk);
        } else {
          return xaFevEval(head(args), env, fnMap, f1, mem, depth, cons([2n, tail(args), env], kstk));
        }
      } else if (al_equal(hn, "or")) {
        if ((args === null)) {
          return xaFevCo(null, fnMap, f1, mem, depth, kstk);
        } else if ((tail(args) === null)) {
          return xaFevEval(head(args), env, fnMap, f1, mem, depth, kstk);
        } else {
          return xaFevEval(head(args), env, fnMap, f1, mem, depth, cons([3n, tail(args), env], kstk));
        }
      } else if (al_equal(hn, "progn")) {
        return xaFevEvalSeq(args, env, fnMap, f1, mem, depth, kstk);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        const bs = head(args);
        const body = tail(args);
        if ((bs === null)) {
          return xaFevEvalSeq(body, env, fnMap, f1, mem, depth, kstk);
        } else {
          return xaFevEval(nth(1n, head(bs)), env, fnMap, f1, al_wrap((mem - 64n)), depth, cons(
            [5n, stringDowncase(al_str(head(head(bs)))), null, tail(bs), body, env, env, al_equal(hn, "let*")],
            kstk
          ));
        }
      } else if (al_equal(hn, "case")) {
        return xaFevEval(head(args), env, fnMap, f1, mem, depth, cons([6n, tail(args), env], kstk));
      } else if ((args === null)) {
        return xaFevApplyCall(hn, null, fnMap, f1, mem, depth, kstk);
      } else {
        return xaFevEval(head(args), env, fnMap, f1, mem, depth, cons([7n, hn, null, tail(args), env], kstk));
      }
    }
  }
}

/** Bind parallel `let` results `(name . val)` onto `env`. */
// local
function xaFevBindPairs(ps: unknown, env: unknown): unknown {
  if ((ps === null)) {
    return env;
  } else {
    return xaFevBindPairs(tail(ps), mapPut(env, head(head(ps)), tail(head(ps))));
  }
}

/** Apply evaluated call `(hn . vals)` to a pure builtin or helper in `fn-map` with tail-call frame reuse. */
// local
function xaFevApplyCall(hn: unknown, vals: unknown, fnMap: unknown, fuel: unknown, mem: unknown, depth: unknown, kstk: unknown): unknown {
  if (fnMap.has(hn)) {
    const hf = (fnMap.get(hn) ?? null);
    const br = xaFevBindHargs(nth(0n, hf), nth(1n, hf), vals, new Map(), fuel);
    if ((br === null)) {
      return null;
    } else {
      const nenv = head(br);
      const f1 = tail(br);
      const m1 = al_wrap((mem - 64n));
      const rty = nth(2n, hf);
      const tailOk = (
        al_bool((rty === null)) ||
        (pairp(kstk) && (al_bool((head(head(kstk)) === 8n)) && al_equal(nth(1n, head(kstk)), rty)))
      );
      if ((m1 <= 0n)) {
        return null;
      } else if ((al_truthy(tailOk) && ((kstk === null) || (head(head(kstk)) === 8n)))) {
        return xaFevEval(nth(3n, hf), nenv, fnMap, f1, m1, depth, kstk);
      } else if ((depth >= 64n)) {
        return null;
      } else {
        return xaFevEval(nth(3n, hf), nenv, fnMap, f1, m1, al_wrap((depth + 1n)), cons([8n, rty, depth], kstk));
      }
    }
  } else {
    const r = xaFevApplyBi(hn, vals, fuel, mem);
    if ((r === null)) {
      return null;
    } else {
      return xaFevCo(nth(1n, r), fnMap, nth(2n, r), nth(3n, r), depth, kstk);
    }
  }
}

/** Continuation dispatcher for `xa-fev-eval`; returns `(list t val rem-fuel rem-mem)` on success or `nil` on fallback. */
// local
function xaFevCo(val: unknown, fnMap: unknown, fuel: unknown, mem: unknown, depth: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return [true, val, fuel, mem];
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if ((k === 0n)) {
      return xaFevEval(((val === null) ? nth(2n, fr) : nth(1n, fr)), nth(3n, fr), fnMap, fuel, mem, depth, rem);
    } else if ((k === 1n)) {
      if ((!(val === null))) {
        const cb = nth(1n, fr);
        if ((cb === null)) {
          return xaFevCo(val, fnMap, fuel, mem, depth, rem);
        } else {
          return xaFevEvalSeq(cb, nth(3n, fr), fnMap, fuel, mem, depth, rem);
        }
      } else {
        const rc = nth(2n, fr);
        if ((rc === null)) {
          return xaFevCo(null, fnMap, fuel, mem, depth, rem);
        } else {
          const ct = head(head(rc));
          const cb = tail(head(rc));
          if ((symbolp(ct) && al_equal(stringDowncase(al_str(ct)), "else") && (!(nth(3n, fr)).has("else")))) {
            return xaFevEvalSeq(cb, nth(3n, fr), fnMap, fuel, mem, depth, rem);
          } else {
            return xaFevEval(ct, nth(3n, fr), fnMap, fuel, mem, depth, cons([1n, cb, tail(rc), nth(3n, fr)], rem));
          }
        }
      }
    } else if ((k === 2n)) {
      if ((val === null)) {
        return xaFevCo(null, fnMap, fuel, mem, depth, rem);
      } else {
        const rs = nth(1n, fr);
        if ((tail(rs) === null)) {
          return xaFevEval(head(rs), nth(2n, fr), fnMap, fuel, mem, depth, rem);
        } else {
          return xaFevEval(head(rs), nth(2n, fr), fnMap, fuel, mem, depth, cons([2n, tail(rs), nth(2n, fr)], rem));
        }
      }
    } else if ((k === 3n)) {
      if ((!(val === null))) {
        return xaFevCo(val, fnMap, fuel, mem, depth, rem);
      } else {
        const rs = nth(1n, fr);
        if ((tail(rs) === null)) {
          return xaFevEval(head(rs), nth(2n, fr), fnMap, fuel, mem, depth, rem);
        } else {
          return xaFevEval(head(rs), nth(2n, fr), fnMap, fuel, mem, depth, cons([3n, tail(rs), nth(2n, fr)], rem));
        }
      }
    } else if ((k === 4n)) {
      return xaFevEvalSeq(nth(1n, fr), nth(2n, fr), fnMap, fuel, mem, depth, rem);
    } else if ((k === 5n)) {
      const isSt = nth(7n, fr);
      const td = nth(3n, fr);
      const nenv = (al_truthy(isSt) ? mapPut(nth(6n, fr), nth(1n, fr), val) : nth(6n, fr));
      const nd = (al_truthy(isSt) ? null : cons(cons(nth(1n, fr), val), nth(2n, fr)));
      if ((td === null)) {
        return xaFevEvalSeq(nth(4n, fr), (al_truthy(isSt) ? nenv : xaFevBindPairs(reverse(nd), nth(5n, fr))), fnMap, fuel, mem, depth, rem);
      } else {
        const b = head(td);
        return xaFevEval(nth(1n, b), (al_truthy(isSt) ? nenv : nth(5n, fr)), fnMap, fuel, mem, depth, cons([5n, stringDowncase(al_str(head(b))), nd, tail(td), nth(4n, fr), nth(5n, fr), nenv, isSt], rem));
      }
    } else if ((k === 6n)) {
      return xaFevCaseStep(val, nth(1n, fr), nth(2n, fr), fnMap, fuel, mem, depth, rem);
    } else if ((k === 7n)) {
      const nd = cons(val, nth(2n, fr));
      const td = nth(3n, fr);
      if ((td === null)) {
        return xaFevApplyCall(nth(1n, fr), reverse(nd), fnMap, fuel, mem, depth, rem);
      } else {
        return xaFevEval(head(td), nth(4n, fr), fnMap, fuel, mem, depth, cons([7n, nth(1n, fr), nd, tail(td), nth(4n, fr)], rem));
      }
    } else {
      const f1 = xaFevValTyFuel(val, nth(1n, fr), fuel);
      if ((f1 <= 0n)) {
        return null;
      } else {
        return xaFevCo(val, fnMap, f1, mem, nth(2n, fr), rem);
      }
    }
  }
}

/**
 * Invoke macro `mname` directly on raw unevaluated `args` at gensym id `mid` under step budget `fuel` and allocation
 * byte cap `mem`; returns `(list t expanded-form rem-fuel rem-mem)` on success or `nil` to fall back to sandbox JIT.
 */
export function xaFevCallMacro(mname: unknown, args: unknown, mid: unknown, fenv: unknown, fuel: unknown, mem: unknown): unknown {
  const fnMap = head(fenv);
  const macMap = tail(fenv);
  const mspec = (macMap.get(mname) ?? null);
  if ((mspec === null)) {
    return null;
  } else {
    const menv = xaFevBindMargs(nth(0n, mspec), nth(1n, mspec), args, mapPut(new Map(), "__xam_mid", mid));
    if ((menv === null)) {
      return null;
    } else {
      return xaFevEval(nth(3n, mspec), menv, fnMap, fuel, mem, 0n, null);
    }
  }
}

