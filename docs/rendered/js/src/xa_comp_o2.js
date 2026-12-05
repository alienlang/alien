// [Alien pure view (js) | 487 fns, 0 structs | 0 effectful]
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Pushes `case` clause bodies onto the lexical-aware variable-use stack while skipping datum keys. */
function xaEuvPushCase(cls, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    return xaEuvPushCase(tail(cls), xaRevPrepend(tail(cl), stk));
  }
}

/** Checks whether a variable name appears in a binder symbol list (`mv-let`/`lambda`) so shadowing stops search. */
function xaEuvSymInListP(syms, vname) {
  if ((syms === null)) {
    return null;
  } else if (al_equal(al_str(head(syms)), vname)) {
    return true;
  } else {
    return xaEuvSymInListP(tail(syms), vname);
  }
}

/** Checks whether a `let` binding list shadows `vname` in its body. */
function xaEuvBndsHasP(bnds, vname) {
  if ((bnds === null)) {
    return null;
  } else {
    const b = head(bnds);
    if ((pairp(b) && al_equal(al_str(xaMacBndVar(b)), vname))) {
      return true;
    } else {
      return xaEuvBndsHasP(tail(bnds), vname);
    }
  }
}

/** Queues `let*` initializer RHSs and body onto the variable-use stack, stopping once a binding shadows `vname`. */
function xaEuvPushLetstar(bnds, body, stk, vname) {
  if ((bnds === null)) {
    return xaRevPrepend(body, stk);
  } else {
    const b = head(bnds);
    const s1 = cons(nth(1n, b), stk);
    if ((pairp(b) && al_equal(al_str(xaMacBndVar(b)), vname))) {
      return s1;
    } else {
      return xaEuvPushLetstar(tail(bnds), body, s1, vname);
    }
  }
}

/** Lexical-scope-aware explicit-stack scan testing whether `vname` occurs free in any queued expression. */
function xaEuvLoop(stk, vname) {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      if (al_equal(al_str(expr), vname)) {
        return true;
      } else {
        return xaEuvLoop(rem, vname);
      }
    } else if ((pairp(expr) === null)) {
      return xaEuvLoop(rem, vname);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaEuvLoop(xaRevPrepend(expr, rem), vname);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaEuvLoop(rem, vname);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          const s1 = xaPushMcRhss(bnds, rem);
          if (al_truthy(xaEuvBndsHasP(bnds, vname))) {
            return xaEuvLoop(s1, vname);
          } else {
            return xaEuvLoop(xaRevPrepend(tail(args), s1), vname);
          }
        } else if (al_equal(hn, "let*")) {
          return xaEuvLoop(xaEuvPushLetstar(head(args), tail(args), rem, vname), vname);
        } else if (al_equal(hn, "mv-let")) {
          const s1 = cons(nth(1n, args), rem);
          if (al_truthy(xaEuvSymInListP(head(args), vname))) {
            return xaEuvLoop(s1, vname);
          } else {
            return xaEuvLoop(xaRevPrepend(tail(tail(args)), s1), vname);
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_truthy(xaEuvSymInListP(head(args), vname))) {
            return xaEuvLoop(rem, vname);
          } else {
            return xaEuvLoop(xaRevPrepend(tail(args), rem), vname);
          }
        } else if (al_equal(hn, "case")) {
          return xaEuvLoop(cons(head(args), xaEuvPushCase(tail(args), rem)), vname);
        } else if (al_equal(hn, "cond")) {
          return xaEuvLoop(xaLeafCondPush(args, rem), vname);
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_equal(al_str(head(args)), vname)) {
            return true;
          } else {
            return xaEuvLoop(cons(nth(1n, args), rem), vname);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xaEuvLoop((pairp(tail(args)) ? cons(nth(1n, args), rem) : rem), vname);
        } else if ((al_equal(hn, "if") ||
          al_equal(hn, "and") ||
          al_equal(hn, "or") ||
          al_equal(hn, "progn") ||
          al_equal(hn, "__xa_while") ||
          al_equal(hn, "catch-return") ||
          al_equal(hn, "return-val") ||
          al_equal(hn, "values") ||
          al_equal(hn, "with-arena"))) {
          return xaEuvLoop(xaRevPrepend(args, rem), vname);
        } else if (al_equal(hn, vname)) {
          return true;
        } else {
          return xaEuvLoop(xaRevPrepend(args, rem), vname);
        }
      }
    }
  }
}

/** Entry point testing whether `vname` is referenced free anywhere in an expression list (respecting shadowing). */
function xaExprsUseVarP(exprs, vname) {
  return xaEuvLoop(exprs, vname);
}

/** Queues `let*` initializers with incrementally extended shadowing sets during parameter-use counting. */
function xaO2OrdPushLetstar(bnds, shad, stk) {
  if ((bnds === null)) {
    return cons(shad, stk);
  } else {
    const b = head(bnds);
    const s1 = cons(cons(nth(1n, b), shad), stk);
    const nshad = (pairp(b) ? xaAvlPut(al_str(xaMacBndVar(b)), true, shad) : shad);
    return xaO2OrdPushLetstar(tail(bnds), nshad, s1);
  }
}

/** Extracts the ordered list of initializer RHS expressions from a `let` binding list. */
function xaO2CollectRhss(bnds, acc) {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    return xaO2CollectRhss(tail(bnds), cons(nth(1n, head(bnds)), acc));
  }
}

/**
 * Control-flow and dynamic-call heads (`lambda`, `__xa_setq`, `__xa_while`, `with-arena`, `catch-return`,
 * `funcall`) barred from `-O2` inlining.
 */
function xaO2InlineBannedHeadP(hname) {
  if ((al_equal(hname, "lambda") ||
    al_equal(hname, "__xa_setq") ||
    al_equal(hname, "__xa_while") ||
    al_equal(hname, "with-arena"))) {
    return true;
  } else {
    return (
      al_equal(hname, "catch-return") ||
      (al_equal(hname, "return-val") || al_equal(hname, "funcall"))
    );
  }
}

/** Bounded explicit-stack analyzer counting AST nodes (<=95), self-calls, and user calls for `-O2` inline heuristics. */
function xaO2InlineAstLoop(stk, fname, funs, nodes, selfcnt, ucnt) {
  if ((nodes > 95n)) {
    return null;
  } else if ((stk === null)) {
    return [nodes, selfcnt, ucnt];
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    const nn = (nodes + 1n);
    if ((nn > 95n)) {
      return null;
    } else if (symbolp(expr)) {
      if (al_equal(al_str(expr), fname)) {
        return null;
      } else {
        return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2InlineAstLoop(xaRevPrepend(expr, rem), fname, funs, nn, selfcnt, ucnt);
      } else {
        const hname = al_str(hd);
        if (al_equal(hname, fname)) {
          return xaO2InlineAstLoop(xaRevPrepend(args, rem), fname, funs, nn, (selfcnt + 1n), ucnt);
        } else if (al_equal(hname, "__xa_vec_lit")) {
          return null;
        } else if (al_equal(hname, "quote")) {
          if (al_truthy(xaInlineCompoundQuoteP(args))) {
            return null;
          } else {
            return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt);
          }
        } else if (al_truthy(xaO2InlineBannedHeadP(hname))) {
          return null;
        } else if ((al_equal(hname, "let") || al_equal(hname, "let*"))) {
          const s1 = xaPushMcRhss(head(args), rem);
          return xaO2InlineAstLoop(xaRevPrepend(tail(args), s1), fname, funs, nn, selfcnt, ucnt);
        } else if (al_equal(hname, "case")) {
          return xaO2InlineAstLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)), fname, funs, nn, selfcnt, ucnt);
        } else if (al_equal(hname, "mv-let")) {
          return xaO2InlineAstLoop(xaRevPrepend(tail(args), rem), fname, funs, nn, selfcnt, ucnt);
        } else if (al_equal(hname, "cond")) {
          return xaO2InlineAstLoop(xaLeafCondPush(args, rem), fname, funs, nn, selfcnt, ucnt);
        } else {
          const nuc = ((xaSbGet(hname, funs) === null) ? ucnt : (ucnt + 1n));
          return xaO2InlineAstLoop(xaRevPrepend(args, rem), fname, funs, nn, selfcnt, nuc);
        }
      }
    }
  }
}

/** Increments a function's external (non-self) call-site count in the `-O2` inline cost table. */
function xaO2CcInc(nm, cnts) {
  const hit = xaSbGetVal(nm, cnts);
  return xaSbPut(nm, ((hit === null) ? 1n : (hit + 1n)), cnts);
}

/** Reads a function's tallied external call-site count (defaulting to 0). */
function xaO2CcGet(nm, cnts) {
  const hit = xaSbGetVal(nm, cnts);
  if ((hit === null)) {
    return 0n;
  } else {
    return hit;
  }
}

/** Explicit-stack call-site counter tallying non-self direct calls to every user function for `-O2` inline budgeting. */
function xaO2CcScan(stk, curfn, funs, cnts) {
  if ((stk === null)) {
    return cnts;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaO2CcScan(rem, curfn, funs, cnts);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2CcScan(xaRevPrepend(expr, rem), curfn, funs, cnts);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2CcScan(rem, curfn, funs, cnts);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          const s1 = xaPushMcRhss(head(args), rem);
          return xaO2CcScan(xaRevPrepend(tail(args), s1), curfn, funs, cnts);
        } else if (al_equal(hn, "case")) {
          return xaO2CcScan(cons(head(args), xaRefScanPushCase(tail(args), rem)), curfn, funs, cnts);
        } else if (al_equal(hn, "mv-let")) {
          return xaO2CcScan(xaRevPrepend(tail(args), rem), curfn, funs, cnts);
        } else if (al_equal(hn, "cond")) {
          return xaO2CcScan(xaLeafCondPush(args, rem), curfn, funs, cnts);
        } else if (al_equal(hn, "lambda")) {
          return xaO2CcScan(xaRevPrepend(tail(args), rem), curfn, funs, cnts);
        } else {
          const ncnts = (((!(al_equal(hn, curfn))) && al_truthy(xaSbHasP(hn, funs))) ? xaO2CcInc(hn, cnts) : cnts);
          return xaO2CcScan(xaRevPrepend(args, rem), curfn, funs, ncnts);
        }
      }
    }
  }
}

/** Aggregates external call-site counts across all functions in the module. */
function xaO2CcDefuns(names, funs, cnts) {
  if ((names === null)) {
    return cnts;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const ncnts = xaO2CcScan(nth(3n, frec), fn, funs, cnts);
    return xaO2CcDefuns(tail(names), funs, ncnts);
  }
}

/** Predicate checking whether an AST node is a symbol matching `vname`. */
function xaO2IsVarP(expr, vname) {
  return (symbolp(expr) && al_equal(al_str(expr), vname));
}

/** Recognizes a 3-argument `(slice s i j)` call and returns its argument list for slice deforestation analysis. */
function xaO2SliceCallP(expr) {
  if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) && al_equal(al_str(hd), "slice") && al_equal(xaListLen(tail(expr)), 3n))) {
      return tail(expr);
    } else {
      return null;
    }
  }
}

/** Verifies a slice operand is a number or an unmutated, non-global lexical variable safe to sink across code. */
function xaO2SimpleImmP(x, slname, mset, globs, lex) {
  if (numberp(x)) {
    return true;
  } else if (symbolp(x)) {
    const nm = al_str(x);
    if ((al_equal(nm, slname) || al_equal(nm, "t") || al_equal(nm, "nil"))) {
      return null;
    } else {
      return (
        al_bool((al_bool((xaSbHasP(nm, lex) === null)) === null)) &&
        (
          al_bool((xaSbHasP(nm, mset) === null)) &&
          al_bool((xaSbHasP(stringDowncase(nm), globs) === null))
        )
      );
    }
  } else {
    return null;
  }
}

/** Extracts the string name of a symbol operand (or nil for numeric immediates) for shadowing checks. */
function xaO2ImmName(x) {
  if (symbolp(x)) {
    return al_str(x);
  } else {
    return null;
  }
}

/** Tests whether any of the slice's base string or index variables `(sn in jn)` has been shadowed in `shad`. */
function xaO2AnyShadP(shad, sn, in_, jn) {
  if ((al_truthy(sn) && (!(xaSbHasP(sn, shad) === null)))) {
    return true;
  } else if ((al_truthy(in_) && (!(xaSbHasP(in_, shad) === null)))) {
    return true;
  } else {
    return (al_truthy(jn) ? al_bool((!(xaSbHasP(jn, shad) === null))) : null);
  }
}

/** Adds one newly bound variable name to both the immediate-shadow and op-shadow sets of slice escape analysis. */
function xaO2ScAddOne(nm, shads) {
  return cons(xaAvlPut(nm, true, head(shads)), xaAvlPut(nm, true, tail(shads)));
}

/** Adds a list of bound variable symbols to both shadow sets of slice escape analysis. */
function xaO2ScAddList(syms, shads) {
  return cons(xaSymSetAddList(syms, head(shads)), xaSymSetAddList(syms, tail(shads)));
}

/** Verifies all elements of a binder list are bare symbols before slice escape traversal. */
function xaO2ScAllSymsP(xs) {
  if ((xs === null)) {
    return true;
  } else if (symbolp(head(xs))) {
    return xaO2ScAllSymsP(tail(xs));
  } else {
    return null;
  }
}

/** Verifies every `let` binding pair is well-formed with a symbol binder during slice escape analysis. */
function xaO2ScLetBndsOkP(bnds) {
  if ((bnds === null)) {
    return true;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && symbolp(xaMacBndVar(b)))) {
      return xaO2ScLetBndsOkP(tail(bnds));
    } else {
      return null;
    }
  }
}

/** Sequentially combines two `(escape-count . must-check-mode)` results, rejecting if escaping uses exceed 1. */
function xaO2ScSeqComb(r1, r2) {
  if (((r1 === null) || (r2 === null))) {
    return null;
  } else {
    const cnt = (head(r1) + head(r2));
    if ((cnt > 1n)) {
      return null;
    } else {
      const m1 = tail(r1);
      return cons(cnt, (al_equal(m1, 2n) ? 2n : (al_equal(m1, 1n) ? tail(r2) : 0n)));
    }
  }
}

/**
 * Branch-joins two slice escape results taking max escape count and min must-check guarantee (`0`=may-skip,
 * `1`=not-checked, `2`=must-check).
 */
function xaO2ScBrComb(r1, r2) {
  if (((r1 === null) || (r2 === null))) {
    return null;
  } else {
    const c1 = head(r1);
    const c2 = head(r2);
    const m1 = tail(r1);
    const m2 = tail(r2);
    return cons(((c1 > c2) ? c1 : c2), ((m1 < m2) ? m1 : m2));
  }
}

/** Evaluates a sequence of subexpressions in slice escape analysis, downgrading must-check mode on non-trap-free calls. */
function xaO2ScSeq(xs, acc, shads, inLam, isCall, isTf, kstk, slname, sn, in_, jn) {
  if ((xs === null)) {
    const res = (
      al_truthy(isCall)
        ? cons(
          head(acc),
          (al_equal(tail(acc), 2n) ? 2n : ((al_equal(tail(acc), 1n) && al_truthy(isTf)) ? 1n : 0n))
        )
        : acc
    );
    return xaO2ScCont(res, kstk, slname, sn, in_, jn);
  } else {
    return xaO2ScEval(head(xs), shads, inLam, cons([0n, acc, tail(xs), shads, inLam, isCall, isTf], kstk), slname, sn, in_, jn);
  }
}

/** Slice escape analysis dispatcher for `cond`, tracking default-clause presence to preserve must-check soundness. */
function xaO2ScCond(cls, shads, inLam, kstk, slname, sn, in_, jn) {
  if ((cls === null)) {
    return xaO2ScCont(cons(0n, 1n), kstk, slname, sn, in_, jn);
  } else {
    const cl0 = head(cls);
    if ((pairp(cl0) === null)) {
      return null;
    } else {
      const isdef = ((tail(cls) === null) ? xaCondIsDefaultP(head(cl0), xaAvlGet("t", tail(shads))) : null);
      return xaO2ScEval(head(cl0), shads, inLam, cons([7n, tail(cl0), tail(cls), isdef, shads, inLam], kstk), slname, sn, in_, jn);
    }
  }
}

/** Joins slice escape results across `case` arms, combining with `(0 . 1)` when no default arm guarantees coverage. */
function xaO2ScCaseCls(cls, acc, hasdef, shads, inLam, kstk, slname, sn, in_, jn) {
  if ((cls === null)) {
    const res = ((acc === null) ? cons(0n, 1n) : (al_truthy(hasdef) ? acc : xaO2ScBrComb(acc, cons(0n, 1n))));
    return xaO2ScCont(res, kstk, slname, sn, in_, jn);
  } else {
    const cl0 = head(cls);
    if (((pairp(cl0) === null) || (pairp(tail(cl0)) === null))) {
      return null;
    } else {
      const nd = (al_truthy(hasdef) ? hasdef : xaCaseIsDefHeadP(head(cl0)));
      return xaO2ScSeq(tail(cl0), cons(0n, 1n), shads, inLam, null, null, cons([10n, acc, tail(cls), nd, shads, inLam], kstk), slname, sn, in_, jn);
    }
  }
}

/** Threads sequential binding shadowing and escape counts across `let*` bindings and body during slice analysis. */
function xaO2ScLetstar(acc, bnds, body, shads, inLam, kstk, slname, sn, in_, jn) {
  if ((bnds === null)) {
    return xaO2ScSeq(body, cons(0n, 1n), shads, inLam, null, null, cons([4n, acc], kstk), slname, sn, in_, jn);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null) || (symbolp(xaMacBndVar(b0)) === null))) {
      return null;
    } else {
      const nshads = xaO2ScAddOne(al_str(xaMacBndVar(b0)), shads);
      return xaO2ScEval(nth(1n, b0), shads, inLam, cons([11n, acc, tail(bnds), body, nshads, inLam], kstk), slname, sn, in_, jn);
    }
  }
}

/**
 * Recognizes deforestable slice consumers (`slice-to-symbol`, `slice-to-string`, `sym`, `str`,
 * `map-get`/`get` key, `slice-eq`).
 */
function xaO2ScConsumerP(hn, args, slname, immShad, opShad) {
  if (((!(xaO2ShadowedP(hn, opShad) === null)) || (!(xaSbHasP(slname, immShad) === null)))) {
    return null;
  } else {
    const argc = xaListLen(args);
    if ((al_equal(argc, 1n) &&
      (al_equal(hn, "slice-to-symbol") ||
        al_equal(hn, "slice-to-string") ||
        al_equal(hn, "sym") ||
        al_equal(hn, "str")))) {
      return xaO2IsVarP(head(args), slname);
    } else if ((al_equal(argc, 2n) && (al_equal(hn, "map-get") || al_equal(hn, "get")))) {
      return xaO2IsVarP(nth(1n, args), slname);
    } else if ((al_equal(argc, 2n) && al_equal(hn, "slice-eq"))) {
      return al_or(xaO2IsVarP(head(args), slname), () => xaO2IsVarP(nth(1n, args), slname));
    } else {
      return null;
    }
  }
}

/**
 * Analyzes a deforestable slice consumer, ensuring `sn`/`in`/`jn` are unshadowed and marking guaranteed
 * bounds-check (`mode=2`).
 */
function xaO2ScConsumer(hn, args, shads, inLam, kstk, slname, sn, in_, jn) {
  const immShad = head(shads);
  if ((al_truthy(inLam) || al_truthy(xaO2AnyShadP(immShad, sn, in_, jn)))) {
    return null;
  } else if ((al_equal(hn, "slice-to-symbol") ||
    al_equal(hn, "slice-to-string") ||
    al_equal(hn, "sym") ||
    al_equal(hn, "str"))) {
    return xaO2ScCont(cons(0n, 2n), kstk, slname, sn, in_, jn);
  } else if ((al_equal(hn, "map-get") || al_equal(hn, "get"))) {
    return xaO2ScEval(head(args), shads, inLam, cons([12n], kstk), slname, sn, in_, jn);
  } else if (al_truthy(xaO2IsVarP(head(args), slname))) {
    return xaO2ScEval(nth(1n, args), shads, inLam, cons([12n], kstk), slname, sn, in_, jn);
  } else {
    return xaO2ScEval(head(args), shads, inLam, cons([12n], kstk), slname, sn, in_, jn);
  }
}

/**
 * Explicit-stack slice escape analyzer determining whether a `(slice s i j)` binding can be deforested or
 * sunk to <=1 escaping use.
 */
function xaO2ScEval(expr, shads, inLam, kstk, slname, sn, in_, jn) {
  const immShad = head(shads);
  const opShad = tail(shads);
  if (symbolp(expr)) {
    if ((al_equal(al_str(expr), slname) && (xaSbHasP(slname, immShad) === null))) {
      if ((al_truthy(inLam) ||
        al_truthy(xaO2AnyShadP(immShad, sn, in_, jn)) ||
        (!(xaO2ShadowedP("slice", opShad) === null)))) {
        return null;
      } else {
        return xaO2ScCont(cons(1n, 2n), kstk, slname, sn, in_, jn);
      }
    } else {
      return xaO2ScCont(cons(0n, 1n), kstk, slname, sn, in_, jn);
    }
  } else if ((pairp(expr) === null)) {
    return xaO2ScCont(cons(0n, 1n), kstk, slname, sn, in_, jn);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2ScSeq(expr, cons(0n, 1n), shads, inLam, true, null, kstk, slname, sn, in_, jn);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaO2ScCont(cons(0n, 1n), kstk, slname, sn, in_, jn);
      } else if ((al_equal(hn, slname) && (xaSbHasP(slname, immShad) === null))) {
        return null;
      } else if (al_truthy(xaO2ScConsumerP(hn, args, slname, immShad, opShad))) {
        return xaO2ScConsumer(hn, args, shads, inLam, kstk, slname, sn, in_, jn);
      } else {
        return xaO2ScForm(hn, args, shads, inLam, kstk, slname, sn, in_, jn);
      }
    }
  }
}

/** Special-form dispatcher for `-O2` slice escape analysis across branches, `let*`, `mv-let`, `lambda`, and calls. */
function xaO2ScForm(hn, args, shads, inLam, kstk, slname, sn, in_, jn) {
  const immShad = head(shads);
  const opShad = tail(shads);
  if (al_equal(hn, "if")) {
    const argc = xaListLen(args);
    if (al_equal(argc, 2n)) {
      return xaO2ScEval(head(args), shads, inLam, cons([1n, nth(1n, args), null, null, shads, inLam], kstk), slname, sn, in_, jn);
    } else if (al_equal(argc, 3n)) {
      return xaO2ScEval(head(args), shads, inLam, cons([1n, nth(1n, args), nth(2n, args), true, shads, inLam], kstk), slname, sn, in_, jn);
    } else {
      return null;
    }
  } else if (al_equal(hn, "progn")) {
    return xaO2ScSeq(args, cons(0n, 1n), shads, inLam, null, null, kstk, slname, sn, in_, jn);
  } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
    if ((args === null)) {
      return xaO2ScCont(cons(0n, 1n), kstk, slname, sn, in_, jn);
    } else if ((tail(args) === null)) {
      return xaO2ScEval(head(args), shads, inLam, kstk, slname, sn, in_, jn);
    } else {
      return xaO2ScEval(head(args), shads, inLam, cons([6n, cons(stringToSymbol(hn), tail(args)), shads, inLam], kstk), slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "cond")) {
    return xaO2ScCond(args, shads, inLam, kstk, slname, sn, in_, jn);
  } else if (al_equal(hn, "case")) {
    if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
      return null;
    } else {
      return xaO2ScEval(head(args), shads, inLam, cons([9n, tail(args), shads, inLam], kstk), slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "let")) {
    if (((pairp(args) === null) ||
      (pairp(tail(args)) === null) ||
      (xaO2ScLetBndsOkP(head(args)) === null))) {
      return null;
    } else {
      const bnds = head(args);
      const nshads = xaO2ScAddList(xaO2LetBndNames(bnds, null), shads);
      return xaO2ScSeq(xaO2CollectRhss(bnds, null), cons(0n, 1n), shads, inLam, null, null, cons([5n, tail(args), nshads, inLam], kstk), slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "let*")) {
    if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
      return null;
    } else {
      return xaO2ScLetstar(cons(0n, 1n), head(args), tail(args), shads, inLam, kstk, slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "mv-let")) {
    if (((pairp(args) === null) ||
      (pairp(tail(args)) === null) ||
      (pairp(tail(tail(args))) === null) ||
      (xaO2ScAllSymsP(head(args)) === null))) {
      return null;
    } else {
      const nshads = xaO2ScAddList(head(args), shads);
      return xaO2ScEval(nth(1n, args), shads, inLam, cons([5n, tail(tail(args)), nshads, inLam], kstk), slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "lambda")) {
    if (((pairp(args) === null) || (xaO2ScAllSymsP(head(args)) === null))) {
      return null;
    } else {
      const nshads = xaO2ScAddList(head(args), shads);
      return xaO2ScSeq(tail(args), cons(0n, 1n), nshads, true, null, null, cons([13n], kstk), slname, sn, in_, jn);
    }
  } else if ((al_equal(hn, "__xa_while") || al_equal(hn, "with-arena"))) {
    return null;
  } else if (al_equal(hn, "__xa_uniq")) {
    if (pairp(tail(args))) {
      return xaO2ScEval(nth(1n, args), shads, inLam, kstk, slname, sn, in_, jn);
    } else {
      return null;
    }
  } else if ((al_equal(hn, "catch-return") || al_equal(hn, "return-val"))) {
    if ((pairp(args) === null)) {
      return null;
    } else {
      return xaO2ScSeq(tail(args), cons(0n, 1n), shads, true, null, null, cons([14n], kstk), slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "__xa_setq")) {
    if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
      return null;
    } else if ((al_equal(al_str(head(args)), slname) && (xaSbHasP(slname, immShad) === null))) {
      return null;
    } else {
      return xaO2ScSeq(tail(args), cons(0n, 1n), shads, inLam, true, null, kstk, slname, sn, in_, jn);
    }
  } else if (al_equal(hn, "values")) {
    return xaO2ScSeq(args, cons(0n, 1n), shads, inLam, true, true, kstk, slname, sn, in_, jn);
  } else {
    const istf = ((xaO2ShadowedP(hn, opShad) === null) ? xaO2TrapfreeOpP(hn, xaListLen(args)) : null);
    return xaO2ScSeq(args, cons(0n, 1n), shads, inLam, true, istf, kstk, slname, sn, in_, jn);
  }
}

/** Continuation machine for `xa-o2-sc-eval` combining sequential and branch `(escape-count . must-check)` summaries. */
function xaO2ScCont(val, kstk, slname, sn, in_, jn) {
  if ((val === null)) {
    return null;
  } else if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const nacc = xaO2ScSeqComb(nth(1n, fr), val);
      if ((nacc === null)) {
        return null;
      } else {
        const todo = nth(2n, fr);
        if ((todo === null)) {
          const res = (
            al_truthy(nth(5n, fr))
              ? cons(
                head(nacc),
                (al_equal(tail(nacc), 2n) ? 2n : ((al_equal(tail(nacc), 1n) && al_truthy(nth(6n, fr))) ? 1n : 0n))
              )
              : nacc
          );
          return xaO2ScCont(res, rem, slname, sn, in_, jn);
        } else {
          return xaO2ScEval(head(todo), nth(3n, fr), nth(4n, fr), cons([0n, nacc, tail(todo), nth(3n, fr), nth(4n, fr), nth(5n, fr), nth(6n, fr)], rem), slname, sn, in_, jn);
        }
      }
    } else if (al_equal(kind, 1n)) {
      if ((nth(3n, fr) === null)) {
        return xaO2ScEval(nth(1n, fr), nth(4n, fr), nth(5n, fr), cons([15n, val], rem), slname, sn, in_, jn);
      } else {
        return xaO2ScEval(nth(1n, fr), nth(4n, fr), nth(5n, fr), cons([2n, val, nth(2n, fr), nth(4n, fr), nth(5n, fr)], rem), slname, sn, in_, jn);
      }
    } else if (al_equal(kind, 2n)) {
      return xaO2ScEval(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([3n, nth(1n, fr), val], rem), slname, sn, in_, jn);
    } else if (al_equal(kind, 3n)) {
      return xaO2ScCont(xaO2ScSeqComb(nth(1n, fr), xaO2ScBrComb(nth(2n, fr), val)), rem, slname, sn, in_, jn);
    } else if (al_equal(kind, 4n)) {
      return xaO2ScCont(xaO2ScSeqComb(nth(1n, fr), val), rem, slname, sn, in_, jn);
    } else if (al_equal(kind, 5n)) {
      return xaO2ScSeq(nth(1n, fr), cons(0n, 1n), nth(2n, fr), nth(3n, fr), null, null, cons([4n, val], rem), slname, sn, in_, jn);
    } else if (al_equal(kind, 6n)) {
      return xaO2ScEval(nth(1n, fr), nth(2n, fr), nth(3n, fr), cons([15n, val], rem), slname, sn, in_, jn);
    } else if (al_equal(kind, 7n)) {
      if (al_truthy(nth(3n, fr))) {
        return xaO2ScSeq(nth(1n, fr), cons(0n, 1n), nth(4n, fr), nth(5n, fr), null, null, cons([4n, val], rem), slname, sn, in_, jn);
      } else {
        return xaO2ScSeq(nth(1n, fr), cons(0n, 1n), nth(4n, fr), nth(5n, fr), null, null, cons([8n, val, nth(2n, fr), nth(4n, fr), nth(5n, fr)], rem), slname, sn, in_, jn);
      }
    } else if (al_equal(kind, 8n)) {
      return xaO2ScCond(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([3n, nth(1n, fr), val], rem), slname, sn, in_, jn);
    } else if (al_equal(kind, 9n)) {
      return xaO2ScCaseCls(nth(1n, fr), null, null, nth(2n, fr), nth(3n, fr), cons([4n, val], rem), slname, sn, in_, jn);
    } else if (al_equal(kind, 10n)) {
      const nacc = ((nth(1n, fr) === null) ? val : xaO2ScBrComb(nth(1n, fr), val));
      if ((nacc === null)) {
        return null;
      } else {
        return xaO2ScCaseCls(nth(2n, fr), nacc, nth(3n, fr), nth(4n, fr), nth(5n, fr), rem, slname, sn, in_, jn);
      }
    } else if (al_equal(kind, 11n)) {
      const nacc = xaO2ScSeqComb(nth(1n, fr), val);
      if ((nacc === null)) {
        return null;
      } else {
        return xaO2ScLetstar(nacc, nth(2n, fr), nth(3n, fr), nth(4n, fr), nth(5n, fr), rem, slname, sn, in_, jn);
      }
    } else if (al_equal(kind, 12n)) {
      return xaO2ScCont(xaO2ScSeqComb(val, cons(0n, 2n)), rem, slname, sn, in_, jn);
    } else if (al_equal(kind, 13n)) {
      return xaO2ScCont(cons(head(val), 1n), rem, slname, sn, in_, jn);
    } else if (al_equal(kind, 14n)) {
      return xaO2ScCont(cons(head(val), 0n), rem, slname, sn, in_, jn);
    } else {
      return xaO2ScCont(xaO2ScSeqComb(nth(1n, fr), xaO2ScBrComb(val, cons(0n, 1n))), rem, slname, sn, in_, jn);
    }
  }
}

/** Explicit-stack list rewriter used during `-O2` slice deforestation and slice sinking. */
function xaO2SrwList(xs, shads, kstk, slname, s, i, j) {
  if ((xs === null)) {
    return xaO2SrwCont(null, kstk, slname, s, i, j);
  } else {
    return xaO2SrwEval(head(xs), shads, cons([0n, null, tail(xs), shads], kstk), slname, s, i, j);
  }
}

/** Explicit-stack rewriter substituting slice consumers across `case` clause bodies. */
function xaO2SrwClauses(cls, shads, kstk, slname, s, i, j) {
  if ((cls === null)) {
    return xaO2SrwCont(null, kstk, slname, s, i, j);
  } else {
    const cl0 = head(cls);
    return xaO2SrwList(tail(cl0), shads, cons([4n, null, tail(cls), head(cl0), shads], kstk), slname, s, i, j);
  }
}

/** Explicit-stack slice rewriter for `let*` threading sequential shadowing across bindings and body. */
function xaO2SrwLetstar(bnds, body, shads, kstk, slname, s, i, j) {
  if ((bnds === null)) {
    return xaO2SrwList(body, shads, cons([1n, [sym("let*"), null]], kstk), slname, s, i, j);
  } else {
    const b0 = head(bnds);
    return xaO2SrwEval(nth(1n, b0), shads, cons([2n, sym("let*"), null, tail(bnds), body, head(b0), shads, true], kstk), slname, s, i, j);
  }
}

/**
 * Explicit-stack `-O2` slice rewriter replacing escaping refs with `(slice s i j)` and consumers with
 * zero-alloc range ops.
 */
function xaO2SrwEval(expr, shads, kstk, slname, s, i, j) {
  const immShad = head(shads);
  const opShad = tail(shads);
  if (symbolp(expr)) {
    if ((al_equal(al_str(expr), slname) && (xaSbHasP(slname, immShad) === null))) {
      return xaO2SrwCont([sym("slice"), s, i, j], kstk, slname, s, i, j);
    } else {
      return xaO2SrwCont(expr, kstk, slname, s, i, j);
    }
  } else if ((pairp(expr) === null)) {
    return xaO2SrwCont(expr, kstk, slname, s, i, j);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2SrwList(expr, shads, kstk, slname, s, i, j);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaO2SrwCont(expr, kstk, slname, s, i, j);
      } else if (al_truthy(xaO2ScConsumerP(hn, args, slname, immShad, opShad))) {
        return xaO2SrwConsumer(hn, args, shads, kstk, slname, s, i, j);
      } else {
        return xaO2SrwForm(hd, hn, args, shads, kstk, slname, s, i, j);
      }
    }
  }
}

/**
 * Rewrites a deforestable slice consumer into `__xa_str_range_to_sym`, `__xa_str_range_to_str`,
 * `__xa_map_get_str_range`, or `__xa_str_range_eq`.
 */
function xaO2SrwConsumer(hn, args, shads, kstk, slname, s, i, j) {
  if ((al_equal(hn, "slice-to-symbol") || al_equal(hn, "sym"))) {
    return xaO2SrwCont([sym("__xa_str_range_to_sym"), s, i, j], kstk, slname, s, i, j);
  } else if ((al_equal(hn, "slice-to-string") || al_equal(hn, "str"))) {
    return xaO2SrwCont([sym("__xa_str_range_to_str"), s, i, j], kstk, slname, s, i, j);
  } else if ((al_equal(hn, "map-get") || al_equal(hn, "get"))) {
    return xaO2SrwEval(head(args), shads, cons([6n, s, i, j], kstk), slname, s, i, j);
  } else if (al_truthy(xaO2IsVarP(head(args), slname))) {
    return xaO2SrwEval(nth(1n, args), shads, cons([7n, s, i, j], kstk), slname, s, i, j);
  } else {
    return xaO2SrwEval(head(args), shads, cons([7n, s, i, j], kstk), slname, s, i, j);
  }
}

/**
 * Special-form dispatcher for `-O2` slice sinking/deforestation preserving lexical shadowing across `let*`,
 * `mv-let`, and `lambda`.
 */
function xaO2SrwForm(hd, hn, args, shads, kstk, slname, s, i, j) {
  if (al_equal(hn, "let")) {
    const bnds = head(args);
    if ((bnds === null)) {
      return xaO2SrwList(tail(args), shads, cons([1n, [hd, null]], kstk), slname, s, i, j);
    } else {
      const b0 = head(bnds);
      return xaO2SrwEval(nth(1n, b0), shads, cons([2n, hd, null, tail(bnds), tail(args), head(b0), shads, null], kstk), slname, s, i, j);
    }
  } else if (al_equal(hn, "let*")) {
    return xaO2SrwLetstar(head(args), tail(args), shads, kstk, slname, s, i, j);
  } else if (al_equal(hn, "cond")) {
    if ((args === null)) {
      return xaO2SrwCont([hd], kstk, slname, s, i, j);
    } else {
      return xaO2SrwList(head(args), shads, cons([3n, null, tail(args), shads], cons([1n, [hd]], kstk)), slname, s, i, j);
    }
  } else if (al_equal(hn, "case")) {
    return xaO2SrwEval(head(args), shads, cons([5n, hd, tail(args), shads], kstk), slname, s, i, j);
  } else if (al_equal(hn, "mv-let")) {
    const vars = head(args);
    const nshads = xaO2ScAddList(vars, shads);
    return xaO2SrwEval(nth(1n, args), shads, cons([8n, vars, tail(tail(args)), nshads], kstk), slname, s, i, j);
  } else if (al_equal(hn, "lambda")) {
    const nshads = xaO2ScAddList(head(args), shads);
    return xaO2SrwList(tail(args), nshads, cons([1n, [hd, head(args)]], kstk), slname, s, i, j);
  } else if ((al_equal(hn, "__xa_setq") || al_equal(hn, "__xa_uniq"))) {
    return xaO2SrwList(tail(args), shads, cons([1n, [hd, head(args)]], kstk), slname, s, i, j);
  } else {
    return xaO2SrwList(args, shads, cons([1n, [hd]], kstk), slname, s, i, j);
  }
}

/**
 * Continuation handler for `xa-o2-srw-eval` rebuilding rewritten forms and range-specialized
 * `map-get`/`slice-eq` calls.
 */
function xaO2SrwCont(val, kstk, slname, s, i, j) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j);
      } else {
        return xaO2SrwEval(head(todo), nth(3n, fr), cons([0n, ndone, tail(todo), nth(3n, fr)], rem), slname, s, i, j);
      }
    } else if (al_equal(kind, 1n)) {
      return xaO2SrwCont(xaAppendFast(nth(1n, fr), val), rem, slname, s, i, j);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const vsym = nth(5n, fr);
      const ndone = cons([vsym, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const cshads = nth(6n, fr);
      const isstar = nth(7n, fr);
      const bname = al_str(xaMacBndVar([vsym, null]));
      const nshads = (al_truthy(isstar) ? xaO2ScAddOne(bname, cshads) : cshads);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const fshads = (al_truthy(isstar) ? nshads : xaO2ScAddList(xaO2LetBndNames(rbnds, null), cshads));
        return xaO2SrwList(body, fshads, cons([1n, [hd, rbnds]], rem), slname, s, i, j);
      } else {
        const bn = head(btodo);
        return xaO2SrwEval(nth(1n, bn), nshads, cons([2n, hd, ndone, tail(btodo), body, head(bn), nshads, isstar], rem), slname, s, i, j);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j);
      } else {
        return xaO2SrwList(head(todo), nth(3n, fr), cons([3n, ndone, tail(todo), nth(3n, fr)], rem), slname, s, i, j);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j);
      } else {
        const nxt = head(todo);
        return xaO2SrwList(tail(nxt), nth(4n, fr), cons([4n, ndone, tail(todo), head(nxt), nth(4n, fr)], rem), slname, s, i, j);
      }
    } else if (al_equal(kind, 5n)) {
      return xaO2SrwClauses(nth(2n, fr), nth(3n, fr), cons([1n, [nth(1n, fr), val]], rem), slname, s, i, j);
    } else if (al_equal(kind, 6n)) {
      return xaO2SrwCont([sym("__xa_map_get_str_range"), val, nth(1n, fr), nth(2n, fr), nth(3n, fr)], rem, slname, s, i, j);
    } else if (al_equal(kind, 7n)) {
      return xaO2SrwCont([sym("__xa_str_range_eq"), nth(1n, fr), nth(2n, fr), nth(3n, fr), val], rem, slname, s, i, j);
    } else {
      return xaO2SrwList(nth(2n, fr), nth(3n, fr), cons([1n, [sym("mv-let"), nth(1n, fr), val]], rem), slname, s, i, j);
    }
  }
}

/** Tests whether an AST expression is statically falsy (`nil` or `'nil`). */
function xaO2IsFalseLitP(x) {
  if ((x === null)) {
    return true;
  } else {
    return (
      pairp(x) &&
      (symbolp(head(x)) && (al_equal(al_str(head(x)), "quote") && al_bool((nth(1n, x) === null))))
    );
  }
}

/** Recognizes syntactically pure atomic expressions (literals, symbols, `quote`, and `__xa_vec_lit`). */
function xaO2PureAtomP(e) {
  return (
    al_bool((e === null)) ||
    (
      numberp(e) ||
      (
        stringp(e) ||
        (
          symbolp(e) ||
          (
            pairp(e) &&
            (
              symbolp(head(e)) &&
              (al_equal(al_str(head(e)), "quote") || al_equal(al_str(head(e)), "__xa_vec_lit"))
            )
          )
        )
      )
    )
  );
}

/** Verifies an atomic expression is pure and (if a symbol) lexically bound or `t`, avoiding unbound-variable traps. */
function xaO2PureAtomLexP(e, lex) {
  if (symbolp(e)) {
    const nm = al_str(e);
    return (al_equal(nm, "t") || al_bool((!(xaSbHasP(nm, lex) === null))));
  } else {
    return xaO2PureAtomP(e);
  }
}

/** Checks that every element in an argument list satisfies `xa-o2-pure-atom-lex-p`. */
function xaO2AllPureLexP(xs, lex) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaO2PureAtomLexP(head(xs), lex))) {
    return xaO2AllPureLexP(tail(xs), lex);
  } else {
    return null;
  }
}

/** Tests whether an AST literal is an integer fitting in Alien's 61-bit tagged fixnum range. */
function xaO2FixnumLitP(x) {
  return (numberp(x) ? xaFixnumFits(x) : null);
}

/** Extracts the inner operand of an unshadowed 1-arg `(not x)` or `(null x)` call for `if` branch inversion. */
function xaO2NotCallArg(c, shad) {
  if ((pairp(c) && symbolp(head(c)) && pairp(tail(c)) && (tail(tail(c)) === null))) {
    const hn = al_str(head(c));
    if (((al_equal(hn, "not") || al_equal(hn, "null")) && (xaO2ShadowedP(hn, shad) === null))) {
      return tail(c);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Tests whether an AST expression is statically truthy (unshadowed `t`, number, string, vector lit, or non-nil quote). */
function xaO2IsTrueLitP(x, shad) {
  if ((((xaSbHasP("t", shad) === null) && al_eq(x, true)) || numberp(x) || stringp(x))) {
    return true;
  } else {
    return (
      pairp(x) &&
      (
        symbolp(head(x)) &&
        (
          al_equal(al_str(head(x)), "__xa_vec_lit") ||
          (al_equal(al_str(head(x)), "quote") && al_bool((!(nth(1n, x) === null))))
        )
      )
    );
  }
}

/**
 * Bottom-up `-O2` `if` simplifier folding constant conditions and eliminating `(not ...)`/`(null ...)` by
 * swapping branches.
 */
function xaO2SimplifyIf(hd, args, argc, shad) {
  if (al_equal(argc, 2n)) {
    const tst = head(args);
    const thn = nth(1n, args);
    if (al_truthy(xaO2IsTrueLitP(tst, shad))) {
      return thn;
    } else if (al_truthy(xaO2IsFalseLitP(tst))) {
      return null;
    } else {
      const na = xaO2NotCallArg(tst, shad);
      if ((na === null)) {
        return cons(hd, args);
      } else {
        const x = head(na);
        if (al_truthy(xaO2IsTrueLitP(x, shad))) {
          return null;
        } else if (al_truthy(xaO2IsFalseLitP(x))) {
          return thn;
        } else {
          return [sym("if"), x, null, thn];
        }
      }
    }
  } else if (al_equal(argc, 3n)) {
    const tst = head(args);
    const thn = nth(1n, args);
    const els = nth(2n, args);
    if (al_truthy(xaO2IsTrueLitP(tst, shad))) {
      return thn;
    } else if (al_truthy(xaO2IsFalseLitP(tst))) {
      return els;
    } else {
      const na = xaO2NotCallArg(tst, shad);
      if ((na === null)) {
        return cons(hd, args);
      } else {
        const x = head(na);
        if (al_truthy(xaO2IsTrueLitP(x, shad))) {
          return els;
        } else if (al_truthy(xaO2IsFalseLitP(x))) {
          return thn;
        } else {
          return [sym("if"), x, els, thn];
        }
      }
    }
  } else {
    return cons(hd, args);
  }
}

/** Bottom-up `-O2` constant folder for 2-arg `fx*` arithmetic, comparisons, bitwise ops, and overflow-checked shifts. */
function xaO2SimplifyFx2(hd, hn, a, b, shad) {
  if ((al_equal(hn, "fx+") || al_equal(hn, "fx-") || al_equal(hn, "fx*"))) {
    if ((al_truthy(xaO2FixnumLitP(a)) && al_truthy(xaO2FixnumLitP(b)))) {
      const r = (al_equal(hn, "fx+") ? (a + b) : (al_equal(hn, "fx-") ? (a - b) : (a * b)));
      if (al_truthy(xaFixnumFits(r))) {
        return r;
      } else {
        return [hd, a, b];
      }
    } else {
      return [hd, a, b];
    }
  } else if ((al_equal(hn, "fx<") ||
    al_equal(hn, "fx>") ||
    al_equal(hn, "fx<=") ||
    al_equal(hn, "fx>=") ||
    al_equal(hn, "fx="))) {
    if ((al_truthy(xaO2FixnumLitP(a)) && al_truthy(xaO2FixnumLitP(b)))) {
      if (al_equal(hn, "fx<")) {
        if ((a < b)) {
          return [sym("quote"), true];
        } else {
          return null;
        }
      } else if (al_equal(hn, "fx>")) {
        if ((a > b)) {
          return [sym("quote"), true];
        } else {
          return null;
        }
      } else if (al_equal(hn, "fx<=")) {
        if ((a <= b)) {
          return [sym("quote"), true];
        } else {
          return null;
        }
      } else if (al_equal(hn, "fx>=")) {
        if ((a >= b)) {
          return [sym("quote"), true];
        } else {
          return null;
        }
      } else if ((a === b)) {
        return [sym("quote"), true];
      } else {
        return null;
      }
    } else {
      return [hd, a, b];
    }
  } else if ((al_equal(hn, "fxand") || al_equal(hn, "fxor") || al_equal(hn, "fxxor"))) {
    if ((al_truthy(xaO2FixnumLitP(a)) && al_truthy(xaO2FixnumLitP(b)))) {
      const r = (al_equal(hn, "fxand") ? (a & b) : (al_equal(hn, "fxor") ? (a | b) : (a ^ b)));
      if (al_truthy(xaFixnumFits(r))) {
        return r;
      } else {
        return [hd, a, b];
      }
    } else {
      return [hd, a, b];
    }
  } else if ((al_equal(hn, "fxshl") || al_equal(hn, "fxshr"))) {
    if ((al_truthy(xaO2FixnumLitP(a)) && al_truthy(xaO2FixnumLitP(b)) && (b >= 0n) && (b <= 60n))) {
      if (al_equal(hn, "fxshl")) {
        const r = al_wrap((a << (b & 63n)));
        if ((al_truthy(xaFixnumFits(r)) && al_equal((r >> (b & 63n)), a))) {
          return r;
        } else {
          return [hd, a, b];
        }
      } else {
        const r = (a >> (b & 63n));
        if (al_truthy(xaFixnumFits(r))) {
          return r;
        } else {
          return [hd, a, b];
        }
      }
    } else {
      return [hd, a, b];
    }
  } else {
    return [hd, a, b];
  }
}

/**
 * Bottom-up `-O2` scalar replacement (SRA): folds `car`/`cdr` of `cons`, `vec-ref`/`at`/raw-ref of
 * constructors, and `vec-len`/`len` when discarded args are pure.
 */
function xaO2SimplifySra(hd, hn, args, argc, shad) {
  if ((al_equal(argc, 1n) && (al_equal(hn, "car") || al_equal(hn, "cdr")))) {
    const inner = head(args);
    if ((pairp(inner) &&
      symbolp(head(inner)) &&
      (xaO2ShadowedP(al_str(head(inner)), shad) === null) &&
      al_equal(al_str(head(inner)), "cons") &&
      al_equal(xaListLen(tail(inner)), 2n))) {
      const a = nth(1n, inner);
      const b = nth(2n, inner);
      if (al_equal(hn, "car")) {
        if (al_truthy(xaO2PureAtomLexP(b, shad))) {
          return a;
        } else {
          return cons(hd, args);
        }
      } else if (al_truthy(xaO2PureAtomLexP(a, shad))) {
        return b;
      } else {
        return cons(hd, args);
      }
    } else {
      return cons(hd, args);
    }
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "vec-ref") ||
      al_equal(hn, "at") ||
      al_equal(hn, "__xa_raw_f64_ref") ||
      al_equal(hn, "__xa_raw_i64_ref")))) {
    const varg = head(args);
    const idx = nth(1n, args);
    if ((pairp(varg) &&
      symbolp(head(varg)) &&
      (xaO2ShadowedP(al_str(head(varg)), shad) === null) &&
      al_truthy((al_equal(hn, "__xa_raw_f64_ref") ? al_equal(al_str(head(varg)), "__xa_raw_f64_struct") : (al_equal(hn, "__xa_raw_i64_ref") ? al_equal(al_str(head(varg)), "__xa_raw_i64_struct") : al_equal(al_str(head(varg)), "vec")))))) {
      const vargs = tail(varg);
      const minidx = ((al_equal(hn, "__xa_raw_f64_ref") || al_equal(hn, "__xa_raw_i64_ref")) ? 1n : 0n);
      if ((numberp(idx) &&
        (idx >= minidx) &&
        (idx < xaListLen(vargs)) &&
        al_truthy(xaO2AllPureLexP(vargs, shad)))) {
        return nth(idx, vargs);
      } else {
        return cons(hd, args);
      }
    } else {
      return cons(hd, args);
    }
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "vec-len") || al_equal(hn, "len")))) {
    const varg = head(args);
    if ((pairp(varg) &&
      symbolp(head(varg)) &&
      (xaO2ShadowedP(al_str(head(varg)), shad) === null) &&
      (al_equal(al_str(head(varg)), "vec") ||
        al_equal(al_str(head(varg)), "__xa_raw_f64_struct") ||
        al_equal(al_str(head(varg)), "__xa_raw_i64_struct")))) {
      const vargs = tail(varg);
      if (al_truthy(xaO2AllPureLexP(vargs, shad))) {
        return xaListLen(vargs);
      } else {
        return cons(hd, args);
      }
    } else {
      return cons(hd, args);
    }
  } else {
    return cons(hd, args);
  }
}

/** Recognizes compile-time constant atomic expressions (nil, numbers, strings, `quote`, `__xa_vec_lit`). */
function xaO2ConstAtomP(e) {
  return (
    al_bool((e === null)) ||
    (
      numberp(e) ||
      (
        stringp(e) ||
        (
          pairp(e) &&
          (
            symbolp(head(e)) &&
            (al_equal(al_str(head(e)), "quote") || al_equal(al_str(head(e)), "__xa_vec_lit"))
          )
        )
      )
    )
  );
}

/** Checks whether a builtin/special name is shadowed either lexically (`hn`) or flow-insensitively (`" b:<hn>"`). */
function xaO2ShadowedP(hn, shad) {
  return (
    al_bool((!(xaSbHasP(hn, shad) === null))) ||
    al_bool((!(xaSbHasP((" b:" + hn), shad) === null)))
  );
}

/**
 * Builtin-name shadowing, flow-insensitive per function: every parameter / let / let* / mv-let / lambda binder
 * named like a builtin and every user function named like a builtin is recorded under " b:<name>", so no
 * -O2 rewrite or analysis keyed on a builtin name fires where a local or user definition wins (Lisp-1).
 * Marks a builtin name under `" b:<name>"` in the flow-insensitive shadow set if it matches an entry in
 * `xa-builtin-info`.
 */
function xaO2BshadPut(nm, acc) {
  if ((xaBuiltinInfo(nm) === null)) {
    return acc;
  } else {
    return xaAvlPut((" b:" + nm), true, acc);
  }
}

/** Records any parameter or binder names that shadow builtins into the `" b:"` shadow set. */
function xaO2BshadNames(nms, acc) {
  if ((nms === null)) {
    return acc;
  } else {
    const p = head(nms);
    return xaO2BshadNames(tail(nms), xaO2BshadPut(al_str((pairp(p) ? head(p) : p)), acc));
  }
}

/** Records any `let`/`let*` binding variable names that shadow builtins into the `" b:"` shadow set. */
function xaO2BshadBnds(bnds, acc) {
  if ((bnds === null)) {
    return acc;
  } else {
    return xaO2BshadBnds(tail(bnds), xaO2BshadPut(al_str(xaMacBndVar(head(bnds))), acc));
  }
}

/** Records all top-level user function names that shadow builtins into the `" b:"` shadow set. */
function xaO2BshadFns(fnames, acc) {
  if ((fnames === null)) {
    return acc;
  } else {
    return xaO2BshadFns(tail(fnames), xaO2BshadPut(al_str(head(fnames)), acc));
  }
}

/** Explicit-stack scan collecting every local binder in a function body that shadows a builtin name (Lisp-1 hygiene). */
function xaO2BshadLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaO2BshadLoop(rem, acc);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2BshadLoop(xaRevPrepend(expr, rem), acc);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2BshadLoop(rem, acc);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          return xaO2BshadLoop(xaRevPrepend(tail(args), xaPushMcRhss(head(args), rem)), xaO2BshadBnds(head(args), acc));
        } else if (al_equal(hn, "mv-let")) {
          return xaO2BshadLoop(cons(nth(1n, args), xaRevPrepend(tail(tail(args)), rem)), xaO2BshadNames(head(args), acc));
        } else if (al_equal(hn, "lambda")) {
          return xaO2BshadLoop(xaRevPrepend(tail(args), rem), xaO2BshadNames(head(args), acc));
        } else if (al_equal(hn, "cond")) {
          return xaO2BshadLoop(xaLeafCondPush(args, rem), acc);
        } else if (al_equal(hn, "case")) {
          return xaO2BshadLoop(cons(head(args), xaEuvPushCase(tail(args), rem)), acc);
        } else {
          return xaO2BshadLoop(xaRevPrepend(args, rem), acc);
        }
      }
    }
  }
}

/** Matches a 3-arg `(slice s i j)` subexpression only when neither the consumer op nor `slice` is shadowed. */
function xaO2SliceCallSh(expr, hn, shad) {
  if ((al_truthy(xaO2ShadowedP(hn, shad)) || al_truthy(xaO2ShadowedP("slice", shad)))) {
    return null;
  } else {
    return xaO2SliceCallP(expr);
  }
}

/**
 * Fuses immediate `(consumer (slice s i j))` calls directly into zero-allocation `__xa_str_range_*` /
 * `__xa_map_get_str_range` ops.
 */
function xaO2SimplifySliceCall(hd, hn, args, argc, shad) {
  if ((al_equal(argc, 1n) && (al_equal(hn, "slice-to-symbol") || al_equal(hn, "sym")))) {
    const sl = xaO2SliceCallSh(head(args), hn, shad);
    if ((sl === null)) {
      return cons(hd, args);
    } else {
      return cons(sym("__xa_str_range_to_sym"), sl);
    }
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "slice-to-string") || al_equal(hn, "str")))) {
    const sl = xaO2SliceCallSh(head(args), hn, shad);
    if ((sl === null)) {
      return cons(hd, args);
    } else {
      return cons(sym("__xa_str_range_to_str"), sl);
    }
  } else if ((al_equal(argc, 2n) && (al_equal(hn, "map-get") || al_equal(hn, "get")))) {
    const sl = xaO2SliceCallSh(nth(1n, args), hn, shad);
    if ((sl === null)) {
      return cons(hd, args);
    } else {
      return cons(sym("__xa_map_get_str_range"), cons(head(args), sl));
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "slice-eq"))) {
    const sl1 = xaO2SliceCallSh(head(args), hn, shad);
    if (((al_bool((sl1 === null)) === null) && al_truthy(xaO2TrapfreePureP(nth(1n, args), shad)))) {
      return xaAppendFast(cons(sym("__xa_str_range_eq"), sl1), [nth(1n, args)]);
    } else {
      const sl2 = xaO2SliceCallSh(nth(1n, args), hn, shad);
      if (((al_bool((sl2 === null)) === null) && al_truthy(xaO2ConstAtomP(head(args))))) {
        return xaAppendFast(cons(sym("__xa_str_range_eq"), sl2), [head(args)]);
      } else {
        return cons(hd, args);
      }
    }
  } else {
    return cons(hd, args);
  }
}

/** Extracts the quoted symbol from a 1-arg `(quote sym)` expression, or nil otherwise. */
function xaO2EqSymQ(e) {
  if ((pairp(e) &&
    symbolp(head(e)) &&
    al_equal(al_str(head(e)), "quote") &&
    pairp(tail(e)) &&
    (tail(tail(e)) === null) &&
    symbolp(nth(1n, e)))) {
    return nth(1n, e);
  } else {
    return null;
  }
}

/**
 * Normalizes an `eq`-comparable constant (`nil`, unshadowed `t`, fixnum, or quoted nil/symbol/fixnum) into
 * a tagged key.
 */
function xaO2ConstEqKey(e, shad) {
  if ((e === null)) {
    return cons(null, 0n);
  } else if ((al_eq(e, true) && (xaSbHasP("t", shad) === null))) {
    return cons(sym("sym"), "t");
  } else if ((numberp(e) && al_truthy(xaFixnumFits(e)))) {
    return cons(sym("fix"), e);
  } else if ((pairp(e) &&
    symbolp(head(e)) &&
    al_equal(al_str(head(e)), "quote") &&
    pairp(tail(e)) &&
    (tail(tail(e)) === null))) {
    const qv = nth(1n, e);
    if ((qv === null)) {
      return cons(null, 0n);
    } else if (symbolp(qv)) {
      return cons(sym("sym"), stringDowncase(al_str(qv)));
    } else if ((numberp(qv) && al_truthy(xaFixnumFits(qv)))) {
      return cons(sym("fix"), qv);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Constant-folds `(eq k1 k2)` when both operands normalize to constant `eq` keys. */
function xaO2SimplifyEq(hd, args, argc, shad) {
  if ((!(al_equal(argc, 2n)))) {
    return cons(hd, args);
  } else {
    const k1 = xaO2ConstEqKey(head(args), shad);
    if ((k1 === null)) {
      return cons(hd, args);
    } else {
      const k2 = xaO2ConstEqKey(nth(1n, args), shad);
      if ((k2 === null)) {
        return cons(hd, args);
      } else if (al_equal(k1, k2)) {
        return [sym("quote"), true];
      } else {
        return null;
      }
    }
  }
}

/** Simplifies `and` operands by dropping constant truthy prefixes and truncating at the first constant `nil`. */
function xaO2SimplifyAndLoop(xs, acc, shad) {
  if ((xs === null)) {
    return [sym("quote"), true];
  } else {
    const x = head(xs);
    if ((tail(xs) === null)) {
      if ((acc === null)) {
        return x;
      } else {
        return cons(sym("and"), reverse(cons(x, acc)));
      }
    } else if (al_truthy(xaO2IsTrueLitP(x, shad))) {
      return xaO2SimplifyAndLoop(tail(xs), acc, shad);
    } else if (al_truthy(xaO2IsFalseLitP(x))) {
      if ((acc === null)) {
        return null;
      } else {
        return cons(sym("and"), reverse(cons(null, acc)));
      }
    } else {
      return xaO2SimplifyAndLoop(tail(xs), cons(x, acc), shad);
    }
  }
}

/** Bottom-up `-O2` short-circuit simplifier for `(and ...)`. */
function xaO2SimplifyAnd(args, shad) {
  return xaO2SimplifyAndLoop(args, null, shad);
}

/** Simplifies `or` operands by dropping constant `nil` prefixes and truncating at the first constant truthy literal. */
function xaO2SimplifyOrLoop(xs, acc, shad) {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    if ((tail(xs) === null)) {
      if ((acc === null)) {
        return x;
      } else {
        return cons(sym("or"), reverse(cons(x, acc)));
      }
    } else if (al_truthy(xaO2IsFalseLitP(x))) {
      return xaO2SimplifyOrLoop(tail(xs), acc, shad);
    } else if (al_truthy(xaO2IsTrueLitP(x, shad))) {
      if ((acc === null)) {
        return x;
      } else {
        return cons(sym("or"), reverse(cons(x, acc)));
      }
    } else {
      return xaO2SimplifyOrLoop(tail(xs), cons(x, acc), shad);
    }
  }
}

/** Bottom-up `-O2` short-circuit simplifier for `(or ...)`. */
function xaO2SimplifyOr(args, shad) {
  return xaO2SimplifyOrLoop(args, null, shad);
}

/** Encodes a `case` clause key datum (nil, fixnum, symbol) into the same tagged key space as `xa-o2-const-eq-key`. */
function xaO2CaseDatumKey(d) {
  if ((d === null)) {
    return cons(null, 0n);
  } else if ((numberp(d) && al_truthy(xaFixnumFits(d)))) {
    return cons(sym("fix"), d);
  } else if (symbolp(d)) {
    return cons(sym("sym"), stringDowncase(al_str(d)));
  } else {
    return null;
  }
}

/** Checks whether a constant scrutinee key matches any datum in a `case` arm's key list (bailing on unanalyzable keys). */
function xaO2CaseDatumsMatch(k, ds) {
  if ((ds === null)) {
    return cons(true, null);
  } else {
    const dk = xaO2CaseDatumKey(head(ds));
    if ((dk === null)) {
      return null;
    } else if (al_equal(k, dk)) {
      return cons(true, true);
    } else {
      return xaO2CaseDatumsMatch(k, tail(ds));
    }
  }
}

/** Resolves a constant `case` scrutinee against clauses in order to select the matching arm or `else`/`t` default. */
function xaO2CaseFindLoop(k, cls) {
  if ((cls === null)) {
    return cons(true, [null]);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const hd = head(cl);
      const body = tail(cl);
      if ((symbolp(hd) && (al_equal(al_str(hd), "else") || al_equal(al_str(hd), "t")))) {
        return cons(true, body);
      } else {
        const ds = ((hd === null) ? null : (pairp(hd) ? hd : [hd]));
        const mr = xaO2CaseDatumsMatch(k, ds);
        if ((mr === null)) {
          return null;
        } else if (al_truthy(tail(mr))) {
          return cons(true, body);
        } else {
          return xaO2CaseFindLoop(k, tail(cls));
        }
      }
    }
  }
}

/**
 * Constant-folds `(case const-key ...)` into the selected clause body when `case` is unshadowed and keys
 * are analyzable.
 */
function xaO2SimplifyCase(hd, keye, cls, shad) {
  if (((cls === null) || (!(xaO2ShadowedP("case", shad) === null)))) {
    return cons(hd, cons(keye, cls));
  } else {
    const k = xaO2ConstEqKey(keye, shad);
    if ((k === null)) {
      return cons(hd, cons(keye, cls));
    } else {
      const hit = xaO2CaseFindLoop(k, cls);
      if ((hit === null)) {
        return cons(hd, cons(keye, cls));
      } else {
        return xaO2WrapBodyExprs(tail(hit));
      }
    }
  }
}

/** Entry point for `-O2` bottom-up call simplification, bypassing non-special calls when the head is shadowed. */
function xaO2SimplifyCall(hd, args, shad) {
  const hn = al_str(hd);
  if (((al_equal(hn, "if") === null) &&
    (al_equal(hn, "and") === null) &&
    (al_equal(hn, "or") === null) &&
    al_truthy(xaO2ShadowedP(hn, shad)))) {
    return cons(hd, args);
  } else {
    return xaO2SimplifyCallCore(hd, args, shad);
  }
}

/** Dispatches bottom-up `-O2` simplifications across `if`, `and`, `or`, `eq`, `fx*` folding, SRA, and slice fusion. */
function xaO2SimplifyCallCore(hd, args, shad) {
  const hn = al_str(hd);
  const argc = xaListLen(args);
  if (al_equal(hn, "if")) {
    return xaO2SimplifyIf(hd, args, argc, shad);
  } else if (al_equal(hn, "and")) {
    return xaO2SimplifyAnd(args, shad);
  } else if (al_equal(hn, "or")) {
    return xaO2SimplifyOr(args, shad);
  } else if (al_truthy(xaAvlGet(hn, shad))) {
    return cons(hd, args);
  } else if (al_equal(hn, "eq")) {
    return xaO2SimplifyEq(hd, args, argc, shad);
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "fx+") ||
      al_equal(hn, "fx-") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "fx<") ||
      al_equal(hn, "fx>") ||
      al_equal(hn, "fx<=") ||
      al_equal(hn, "fx>=") ||
      al_equal(hn, "fx=") ||
      al_equal(hn, "fxand") ||
      al_equal(hn, "fxor") ||
      al_equal(hn, "fxxor") ||
      al_equal(hn, "fxshl") ||
      al_equal(hn, "fxshr")))) {
    return xaO2SimplifyFx2(hd, hn, head(args), nth(1n, args), shad);
  } else if ((al_equal(hn, "car") ||
    al_equal(hn, "cdr") ||
    al_equal(hn, "vec-ref") ||
    al_equal(hn, "at") ||
    al_equal(hn, "vec-len") ||
    al_equal(hn, "len") ||
    al_equal(hn, "__xa_raw_f64_ref") ||
    al_equal(hn, "__xa_raw_i64_ref"))) {
    return xaO2SimplifySra(hd, hn, args, argc, shad);
  } else {
    return xaO2SimplifySliceCall(hd, hn, args, argc, shad);
  }
}

/** Zips variable names and value expressions into `let` binding pairs for `(mv-let vars (values ...) ...)` lowering. */
function xaO2ZipBnds(vars, exprs, acc) {
  if ((vars === null)) {
    return reverse(acc);
  } else {
    return xaO2ZipBnds(tail(vars), tail(exprs), cons([head(vars), head(exprs)], acc));
  }
}

/** Lowers `(mv-let (v1 ... vn) (values e1 ... en) body...)` with matching arity directly into a plain `let`. */
function xaO2SimplifyMvlet(vars, prod, body) {
  if ((pairp(prod) && symbolp(head(prod)) && al_equal(al_str(head(prod)), "values"))) {
    if (al_equal(xaListLen(vars), xaListLen(tail(prod)))) {
      return cons(sym("let"), cons(xaO2ZipBnds(vars, tail(prod), null), body));
    } else {
      return cons(sym("mv-let"), cons(vars, cons(prod, body)));
    }
  } else {
    return cons(sym("mv-let"), cons(vars, cons(prod, body)));
  }
}

/** Wraps a list of body forms into `nil`, the lone expression, or `(progn ...)`. */
function xaO2WrapBodyExprs(xs) {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return cons(sym("progn"), xs);
  }
}

/**
 * Checks whether any sibling `let` binding other than index `idx` binds `nm` (guarding against
 * duplicate-binder hazards).
 */
function xaO2LetOtherBindsP(bnds, idx, cur, nm) {
  if ((nm === null)) {
    return null;
  } else if ((bnds === null)) {
    return null;
  } else if (al_equal(cur, idx)) {
    return xaO2LetOtherBindsP(tail(bnds), idx, (cur + 1n), nm);
  } else if (al_equal(al_str(xaMacBndVar(head(bnds))), nm)) {
    return true;
  } else {
    return xaO2LetOtherBindsP(tail(bnds), idx, (cur + 1n), nm);
  }
}

/**
 * Builtins (`list`, `vec`, `cons`, `eq`, type predicates) guaranteed never to raise a runtime error
 * regardless of operand values.
 */
function xaO2TrapfreeOpP(hn, argc) {
  if (al_truthy(xaStrIn(hn, "list", "vec"))) {
    return true;
  } else if (al_equal(argc, 1n)) {
    return xaStrIn(
      hn,
      "null",
      "not",
      "pairp",
      "symbolp",
      "stringp",
      "numberp",
      "vecp",
      "__xa_plain_vec_p",
      "mapp",
      "f64p",
      "slicep",
      "pidp",
      "futurep"
    );
  } else if (al_equal(argc, 3n)) {
    return xaStrIn(hn, "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p");
  } else {
    return (al_equal(argc, 2n) ? xaStrIn(hn, "cons", "eq") : null);
  }
}

/** Checks whether an expression is a trap-free pure atom or single-level trap-free builtin call over pure lexical atoms. */
function xaO2TrapfreePureP(expr, lex) {
  if (al_truthy(xaO2PureAtomLexP(expr, lex))) {
    return true;
  } else if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = al_str(head(expr));
    const args = tail(expr);
    return (
      (xaO2ShadowedP(hn, lex) === null)
        ? (al_truthy(xaO2TrapfreeOpP(hn, xaListLen(args))) ? xaO2AllPureLexP(args, lex) : null)
        : null
    );
  } else {
    return null;
  }
}

/** Shared user-function purity check (fid > 0, non-nil body, untraced, cmask = 0, no fncaps, not !dyn). */
function xaO2FunsPureRawP(fname, funs, fncaps, globs, tfn) {
  if (((fname === null) || al_equal(al_len(fname), 0n))) {
    return null;
  } else if (al_truthy(xaTraceMatchesP(tfn, fname))) {
    return null;
  } else {
    const frec = xaSbGetVal(fname, funs);
    if ((frec === null)) {
      return null;
    } else if (((head(frec) <= 0n) || (nth(3n, frec) === null))) {
      return null;
    } else {
      const chit = xaSbGet(fname, fncaps);
      const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
      const dcaps = ((cspec === null) ? null : head(cspec));
      if ((!(dcaps === null))) {
        return null;
      } else {
        const xhit = ((globs === null) ? null : xaSbGet((" ?xf " + stringDowncase(fname)), globs));
        if ((xhit === null)) {
          return true;
        } else {
          return (numberp(tail(xhit)) && al_equal(tail(xhit), 0n));
        }
      }
    }
  }
}

/** Verifies an inferred argument type satisfies a callee parameter type without risking a runtime type trap. */
function xaO2TfTypMatchP(arg, atyp, pt, stypes) {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else if (al_equal(atyp, pt)) {
    return true;
  } else if ((al_equal(pt, "vec") &&
    al_truthy(xaTypIsStructP(atyp)) &&
    (!(xaTypStypesRec(atyp, stypes) === null)))) {
    return true;
  } else {
    return (al_equal(pt, "list") && (al_equal(atyp, "pair") || al_bool((arg === null))));
  }
}

/**
 * Checks whether a type denotes a non-generic 1–6 field all-`i64` raw struct (whose fields can hold full
 * 64-bit ints, not just 61-bit fixnums).
 */
function xaO2RawI64StructP(tp, stypes) {
  if (((stringp(tp) === null) || (stypes === null) || al_truthy(xaTypStypesGenericP(tp, stypes)))) {
    return null;
  } else {
    const rec = xaTypStypesRec(tp, stypes);
    if (((rec === null) || (head(rec) < 0n))) {
      return null;
    } else {
      const nf = head(rec);
      return ((nf >= 1n) ? ((nf <= 6n) ? xaTypAllI64FieldsP(tail(rec)) : null) : null);
    }
  }
}

/**
 * Detects pre-`-O2` generated constructors/updaters of raw-i64 structs whose `i64` parameters may legitimately
 * receive full 64-bit bigints.
 */
function xaO2RawI64CtorBodyP(fname, body, typtbl) {
  if (((typtbl === null) || al_equal(al_len(fname), 0n))) {
    return null;
  } else {
    const ftypes = head(typtbl);
    const stypes = head(tail(typtbl));
    const fhit = xaSbGetVal(fname, ftypes);
    const rt = ((fhit === null) ? 0n : tail(fhit));
    return (
      (!(xaO2RawI64StructP(rt, stypes) === null))
        ? xaTypStypesHasRi64CtorP(fname, body, stypes)
        : null
    );
  }
}

/**
 * Seeds the strict-61-bit-fixnum environment (`sfenv`) from unmutated `i64` parameters (disabled for
 * raw-i64 struct ctors).
 */
function xaO2SfenvInitParams(params, ptypes, allowbig, mset, acc) {
  if ((params === null)) {
    return acc;
  } else {
    const pn = al_str(head(params));
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    const ok = (al_bool((allowbig === null)) && (al_bool((xaSbHasP(pn, mset) === null)) && al_equal(pt, 1n)));
    return xaO2SfenvInitParams(tail(params), rpt, allowbig, mset, xaAvlPut(pn, (al_truthy(ok) ? true : null), acc));
  }
}

/** Clears strict-fixnum knowledge for newly bound local variables (`mv-let`) in `sfenv`. */
function xaO2SfenvShadow(syms, sfenv) {
  if (((syms === null) || (pairp(syms) === null))) {
    return sfenv;
  } else {
    const s = head(syms);
    const nsf = (symbolp(s) ? xaAvlPut(al_str(s), null, sfenv) : (stringp(s) ? xaAvlPut(s, null, sfenv) : sfenv));
    return xaO2SfenvShadow(tail(syms), nsf);
  }
}

/**
 * Length builtins guaranteed to return a non-negative 61-bit fixnum whenever their argument has the
 * matching container type.
 */
function xaO2SfLenOpP(hn) {
  return xaStrIn(
    hn,
    "len",
    "string-length",
    "vec-len",
    "map-len",
    "slice-len",
    "i64-vec-len",
    "f64-vec-len",
    "f32-vec-len",
    "i32-vec-len",
    "u8-vec-len"
  );
}

/** Fixnum arithmetic/bitwise ops whose outputs remain strict 61-bit fixnums when all operands are strict fixnums. */
function xaO2SfFxOpP(hn, argc) {
  if (al_equal(hn, "fx-")) {
    return (al_equal(argc, 1n) || al_equal(argc, 2n));
  } else {
    return (
      al_equal(argc, 2n)
        ? xaStrIn(hn, "fx+", "fx*", "fxand", "fxor", "fxxor", "fxshl", "fxshr")
        : null
    );
  }
}

/** Small-integer element/char-code builtins whose results always fit in a 61-bit tagged fixnum. */
function xaO2SfSmallIntBiP(hn, argc) {
  return (
    (al_equal(argc, 1n) && al_equal(hn, "char-code"))
      ? true
      : (al_equal(argc, 2n) ? xaStrIn(hn, "i32-vec-ref", "u8-vec-ref", "char-code-at", "byte") : null)
  );
}

/** Collects `cond` branch tails up to an unconditional default (`t`/`else`/`otherwise`) for strict-fixnum proof. */
function xaO2SfCondExprs(cls, lex, funs, globs, acc) {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const tst = head(cl);
      const nacc = cons(xaTypLastExpr(tail(cl)), acc);
      if ((al_truthy(xaCondIsDefaultP(tst, xaAvlGet("t", lex))) ||
        al_truthy(xaO2TfCondKwP(tst, lex, funs, globs)))) {
        return reverse(nacc);
      } else {
        return xaO2SfCondExprs(tail(cls), lex, funs, globs, nacc);
      }
    }
  }
}

/**
 * Explicit-stack analyzer proving an expression is strictly a 61-bit fixnum (never a heap bigint), ensuring
 * `fx*` ops cannot trap.
 */
function xaO2SfEval(expr, sfenv, lex, tenv, kstk, sfctx) {
  if (numberp(expr)) {
    return xaO2SfCont(xaFixnumFits(expr), kstk, sfctx);
  } else if (((expr === null) || stringp(expr) || al_eq(expr, true))) {
    return xaO2SfCont(null, kstk, sfctx);
  } else if (symbolp(expr)) {
    const nm = al_str(expr);
    const mset = nth(3n, nth(1n, sfctx));
    return xaO2SfCont(((xaSbHasP(nm, mset) === null) ? xaO2BceAvlTrue(nm, sfenv) : null), kstk, sfctx);
  } else if (((pairp(expr) === null) || (xaProperListP(expr) === null) || (symbolp(head(expr)) === null))) {
    return xaO2SfCont(null, kstk, sfctx);
  } else {
    const hn = al_str(head(expr));
    const args = tail(expr);
    const argc = xaListLen(args);
    if (al_equal(hn, "quote")) {
      return xaO2SfCont((al_equal(argc, 1n) ? (numberp(head(args)) ? xaFixnumFits(head(args)) : null) : null), kstk, sfctx);
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
      if ((args === null)) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        return xaO2SfEval(xaTypLastExpr(args), sfenv, lex, tenv, kstk, sfctx);
      }
    } else if (al_equal(hn, "__xa_uniq")) {
      if (pairp(tail(args))) {
        return xaO2SfEval(nth(1n, args), sfenv, lex, tenv, kstk, sfctx);
      } else {
        return xaO2SfCont(null, kstk, sfctx);
      }
    } else if (al_equal(hn, "if")) {
      if (al_equal(argc, 3n)) {
        return xaO2SfEval(nth(1n, args), sfenv, lex, tenv, cons([0n, [nth(2n, args)], sfenv, lex, tenv], kstk), sfctx);
      } else {
        return xaO2SfCont(null, kstk, sfctx);
      }
    } else if (al_equal(hn, "cond")) {
      const tstate = nth(1n, sfctx);
      const es = xaO2SfCondExprs(args, lex, nth(5n, tstate), nth(2n, sfctx), null);
      if ((es === null)) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        return xaO2SfEval(head(es), sfenv, lex, tenv, cons([0n, tail(es), sfenv, lex, tenv], kstk), sfctx);
      }
    } else if (al_equal(hn, "case")) {
      if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        const es = xaTypCaseExprs(tail(args), null, null);
        if ((es === null)) {
          return xaO2SfCont(null, kstk, sfctx);
        } else {
          return xaO2SfEval(head(es), sfenv, lex, tenv, cons([0n, tail(es), sfenv, lex, tenv], kstk), sfctx);
        }
      }
    } else if (al_equal(hn, "let")) {
      if (((pairp(args) === null) ||
        (pairp(tail(args)) === null) ||
        (xaO2ScLetBndsOkP(head(args)) === null))) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        const bnds = head(args);
        const lastb = xaTypLastExpr(tail(args));
        if ((bnds === null)) {
          return xaO2SfEval(lastb, sfenv, lex, tenv, kstk, sfctx);
        } else {
          const b0 = head(bnds);
          const v0 = al_str(xaMacBndVar(b0));
          const rhs0 = nth(1n, b0);
          return xaO2SfEval(rhs0, sfenv, lex, tenv, cons([1n, v0, rhs0, tail(bnds), bnds, lastb, sfenv, lex, tenv, sfenv, lex, tenv], kstk), sfctx);
        }
      }
    } else if (al_equal(hn, "let*")) {
      if (((pairp(args) === null) ||
        (pairp(tail(args)) === null) ||
        (xaO2ScLetBndsOkP(head(args)) === null))) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        const bnds = head(args);
        const lastb = xaTypLastExpr(tail(args));
        if ((bnds === null)) {
          return xaO2SfEval(lastb, sfenv, lex, tenv, kstk, sfctx);
        } else {
          const b0 = head(bnds);
          const v0 = al_str(xaMacBndVar(b0));
          const rhs0 = nth(1n, b0);
          return xaO2SfEval(rhs0, sfenv, lex, tenv, cons([2n, v0, rhs0, tail(bnds), lastb, sfenv, lex, tenv], kstk), sfctx);
        }
      }
    } else if (al_equal(hn, "mv-let")) {
      if (((pairp(args) === null) ||
        (pairp(tail(args)) === null) ||
        (pairp(tail(tail(args))) === null) ||
        (xaProperListP(head(args)) === null) ||
        (xaO2ScAllSymsP(head(args)) === null))) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        const vars = head(args);
        const nsf = xaO2SfenvShadow(vars, sfenv);
        const nlex = xaSymSetAddList(vars, lex);
        const ntenv = xaTypEnvShadow(vars, tenv);
        return xaO2SfEval(xaTypLastExpr(tail(tail(args))), nsf, nlex, ntenv, kstk, sfctx);
      }
    } else if ((al_equal(hn, "or") ||
      (al_truthy(xaO2SfFxOpP(hn, argc)) &&
        (xaSbHasP(hn, lex) === null) &&
        (xaSbHasP(hn, nth(5n, nth(1n, sfctx))) === null)))) {
      if ((args === null)) {
        return xaO2SfCont(null, kstk, sfctx);
      } else {
        return xaO2SfEval(head(args), sfenv, lex, tenv, cons([0n, tail(args), sfenv, lex, tenv], kstk), sfctx);
      }
    } else if ((al_truthy(xaO2SpecialHeadP(hn)) || (!(xaSbHasP(hn, lex) === null)))) {
      return xaO2SfCont(null, kstk, sfctx);
    } else {
      const totalset = nth(0n, sfctx);
      const tstate = nth(1n, sfctx);
      const funs = nth(5n, tstate);
      const frec = xaSbGetVal(hn, funs);
      if ((!(frec === null))) {
        const ftypes = nth(1n, tstate);
        const fthit = xaSbGetVal(hn, ftypes);
        const okfn = (
          (!(totalset === null))
            ? (
              (!(al_equal(hn, head(tstate))))
                ? (
                  al_truthy(xaSbHasP(hn, totalset))
                    ? (al_equal(argc, nth(1n, frec)) && (al_bool((!(fthit === null))) && al_equal(tail(fthit), 1n)))
                    : null
                )
                : null
            )
            : null
        );
        return xaO2SfCont(okfn, kstk, sfctx);
      } else if (al_truthy(xaO2ShadowedP(hn, lex))) {
        return xaO2SfCont(null, kstk, sfctx);
      } else if ((al_equal(argc, 1n) && al_truthy(xaO2SfLenOpP(hn)))) {
        return xaO2SfCont(xaO2TfLenTypP(hn, xaTypInferVal(head(args), tenv, tstate)), kstk, sfctx);
      } else {
        return xaO2SfCont(xaO2SfSmallIntBiP(hn, argc), kstk, sfctx);
      }
    }
  }
}

/** Continuation handler for `xa-o2-sf-eval` conjoining branch fixnum proofs and tracking `let`/`let*` bindings. */
function xaO2SfCont(val, kstk, sfctx) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      if ((val === null)) {
        return xaO2SfCont(null, rem, sfctx);
      } else {
        const todo = nth(1n, fr);
        if ((todo === null)) {
          return xaO2SfCont(true, rem, sfctx);
        } else {
          return xaO2SfEval(head(todo), nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([0n, tail(todo), nth(2n, fr), nth(3n, fr), nth(4n, fr)], rem), sfctx);
        }
      }
    } else {
      const tstate = nth(1n, sfctx);
      const mset = nth(3n, tstate);
      if (al_equal(kind, 1n)) {
        const vn = nth(1n, fr);
        const rhs = nth(2n, fr);
        const btodo = nth(3n, fr);
        const allb = nth(4n, fr);
        const lastb = nth(5n, fr);
        const osf = nth(6n, fr);
        const olex = nth(7n, fr);
        const otenv = nth(8n, fr);
        const dupp = al_bool((xaO2BceCountBnd(allb, vn, 0n) > 1n));
        const ismut = al_bool((!(xaSbHasP(vn, mset) === null)));
        const nsf = xaAvlPut(vn, (((dupp === null) && (ismut === null) && al_truthy(val)) ? true : null), nth(9n, fr));
        const nlex = xaAvlPut(vn, true, nth(10n, fr));
        const ntenv = xaAvlPut(vn, (al_truthy(ismut) ? 0n : xaTypInferVal(rhs, otenv, tstate)), nth(11n, fr));
        if ((btodo === null)) {
          return xaO2SfEval(lastb, nsf, nlex, ntenv, rem, sfctx);
        } else {
          const bn = head(btodo);
          const nvn = al_str(xaMacBndVar(bn));
          const nrhs = nth(1n, bn);
          return xaO2SfEval(nrhs, osf, olex, otenv, cons([1n, nvn, nrhs, tail(btodo), allb, lastb, osf, olex, otenv, nsf, nlex, ntenv], rem), sfctx);
        }
      } else {
        const vn = nth(1n, fr);
        const rhs = nth(2n, fr);
        const btodo = nth(3n, fr);
        const lastb = nth(4n, fr);
        const ismut = al_bool((!(xaSbHasP(vn, mset) === null)));
        const nsf = xaAvlPut(vn, (((ismut === null) && al_truthy(val)) ? true : null), nth(5n, fr));
        const nlex = xaAvlPut(vn, true, nth(6n, fr));
        const ntenv = xaAvlPut(vn, (al_truthy(ismut) ? 0n : xaTypInferVal(rhs, nth(7n, fr), tstate)), nth(7n, fr));
        if ((btodo === null)) {
          return xaO2SfEval(lastb, nsf, nlex, ntenv, rem, sfctx);
        } else {
          const bn = head(btodo);
          const nvn = al_str(xaMacBndVar(bn));
          const nrhs = nth(1n, bn);
          return xaO2SfEval(nrhs, nsf, nlex, ntenv, cons([2n, nvn, nrhs, tail(btodo), lastb, nsf, nlex, ntenv], rem), sfctx);
        }
      }
    }
  }
}

/** Entry point proving an expression evaluates to a strict 61-bit tagged fixnum under `sfenv`/`tenv`/`totalset`. */
function xaO2StrictFixnumP(expr, sfenv, lex, tenv, tstate, totalset, globs) {
  return xaO2SfEval(expr, sfenv, lex, tenv, null, [totalset, tstate, globs]);
}

/**
 * Verifies every call argument satisfies a total callee's parameter types (requiring strict 61-bit fixnum
 * for `i64` params).
 */
function xaO2TfArgsMatchP(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs) {
  if ((args === null)) {
    return true;
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    const a0 = head(args);
    const ok = (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool")) ? true : (al_equal(pt, 1n) ? xaO2StrictFixnumP(a0, sfenv, lex, tenv, tstate, totalset, globs) : xaO2TfTypMatchP(a0, xaTypInferVal(a0, tenv, tstate), pt, nth(2n, tstate))));
    if (al_truthy(ok)) {
      return xaO2TfArgsMatchP(tail(args), rpt, sfenv, lex, tenv, tstate, totalset, globs);
    } else {
      return null;
    }
  }
}

/**
 * Fixnum arithmetic, comparison, and bitwise ops that are trap-free when every operand is proven a strict
 * 61-bit fixnum.
 */
function xaO2TfFxOpP(hn, argc) {
  if (al_equal(hn, "fx-")) {
    return (al_equal(argc, 1n) || al_equal(argc, 2n));
  } else {
    return (
      al_equal(argc, 2n)
        ? xaStrIn(
          hn,
          "fx+",
          "fx*",
          "fx<",
          "fx>",
          "fx<=",
          "fx>=",
          "fx=",
          "fxand",
          "fxor",
          "fxxor",
          "fxshl",
          "fxshr"
        )
        : null
    );
  }
}

/** Matches each `*-len`/`len` builtin to the container types for which it is guaranteed never to raise a type error. */
function xaO2TfLenTypP(hn, ty) {
  return xaStrCase(
    hn,
    "len"(xaStrIn(ty, "str", "vec", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "map", "slice")),
    "string-length"(al_equal(ty, "str")),
    "vec-len"(al_equal(ty, "vec")),
    "map-len"(al_equal(ty, "map")),
    "slice-len"(al_equal(ty, "slice")),
    "i64-vec-len"(al_equal(ty, "i64-vec")),
    "f64-vec-len"(al_equal(ty, "f64-vec")),
    "f32-vec-len"(al_equal(ty, "f32-vec")),
    "i32-vec-len"(al_equal(ty, "i32-vec")),
    t((al_equal(hn, "u8-vec-len") && al_equal(ty, "u8-vec")))
  );
}

/**
 * Structural equal may raise when it exceeds the comparison depth limit.
 * Checks whether a builtin call is statically trap-free given its argument types and strict-fixnum proofs
 * (excluding `equal`).
 */
function xaO2TfSafeBiP(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs) {
  if (al_truthy(xaO2TrapfreeOpP(hn, argc))) {
    return true;
  } else if ((al_equal(argc, 1n) &&
    al_truthy(xaStrIn(hn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "functionp")))) {
    return true;
  } else if ((al_equal(argc, 1n) && al_truthy(xaO2TfLenTypP(hn, xaTypInferVal(head(args), tenv, tstate))))) {
    return true;
  } else if (al_truthy(xaO2TfFxOpP(hn, argc))) {
    return xaO2TfAllFixnumP(args, sfenv, lex, tenv, tstate, totalset, globs);
  } else {
    return null;
  }
}

/** Verifies every argument in a list is proven a strict 61-bit fixnum via `xa-o2-strict-fixnum-p`. */
function xaO2TfAllFixnumP(args, sfenv, lex, tenv, tstate, totalset, globs) {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaO2StrictFixnumP(head(args), sfenv, lex, tenv, tstate, totalset, globs))) {
    return xaO2TfAllFixnumP(tail(args), sfenv, lex, tenv, tstate, totalset, globs);
  } else {
    return null;
  }
}

/** Recognizes unshadowed `else`/`otherwise` default-clause keywords in `cond` during totality analysis. */
function xaO2TfCondKwP(tst, lex, funs, globs) {
  return (
    symbolp(tst)
      ? (() => {
        const nm = al_str(tst);
        return (
          (al_equal(nm, "else") || al_equal(nm, "otherwise")) &&
          (
            al_bool((xaSbHasP(nm, lex) === null)) &&
            (
              al_bool((xaSbHasP(nm, funs) === null)) &&
              al_bool((xaSbHasP(stringDowncase(nm), globs) === null))
            )
          )
        );
      })()
      : null
  );
}

/** Pushes expressions paired with `(lex tenv sfenv)` onto the trap-free/totality analysis stack. */
function xaO2TfPushXs(xs, lex, tenv, sfenv, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2TfPushXs(tail(xs), lex, tenv, sfenv, cons([head(xs), lex, tenv, sfenv], stk));
  }
}

/** Validates and pushes all `cond` test and body expressions onto the trap-free analysis stack. */
function xaO2TfPushCond(cls, lex, tenv, sfenv, funs, globs, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null))) {
      return null;
    } else {
      const s1 = (
        al_truthy(xaO2TfCondKwP(head(cl), lex, funs, globs))
          ? xaO2TfPushXs(tail(cl), lex, tenv, sfenv, stk)
          : xaO2TfPushXs(cl, lex, tenv, sfenv, stk)
      );
      return xaO2TfPushCond(tail(cls), lex, tenv, sfenv, funs, globs, s1);
    }
  }
}

/** Validates and pushes all `case` clause bodies onto the trap-free analysis stack. */
function xaO2TfPushCase(cls, lex, tenv, sfenv, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null))) {
      return null;
    } else {
      return xaO2TfPushCase(tail(cls), lex, tenv, sfenv, xaO2TfPushXs(tail(cl), lex, tenv, sfenv, stk));
    }
  }
}

/** Extends `(lex tenv sfenv)` across `let` bindings and queues initializers for trap-free verification. */
function xaO2TfBindLet(bnds, allb, olex, otenv, osf, nlex, ntenv, nsf, tstate, mset, totalset, globs, stk) {
  if ((bnds === null)) {
    return [true, nlex, ntenv, nsf, stk];
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) ||
      (xaProperListP(b0) === null) ||
      (pairp(tail(b0)) === null) ||
      (!(tail(tail(b0)) === null)) ||
      (symbolp(xaMacBndVar(b0)) === null))) {
      return null;
    } else {
      const vn = al_str(xaMacBndVar(b0));
      const rhs = nth(1n, b0);
      const ismut = al_bool((!(xaSbHasP(vn, mset) === null)));
      const isdup = al_bool((xaO2BceCountBnd(allb, vn, 0n) > 1n));
      const vt = (al_truthy(ismut) ? 0n : xaTypInferVal(rhs, otenv, tstate));
      const vsf = (
        (al_truthy(ismut) || al_truthy(isdup))
          ? null
          : xaO2StrictFixnumP(rhs, osf, olex, otenv, tstate, totalset, globs)
      );
      return xaO2TfBindLet(tail(bnds), allb, olex, otenv, osf, xaAvlPut(vn, true, nlex), xaAvlPut(vn, vt, ntenv), xaAvlPut(vn, (al_truthy(vsf) ? true : null), nsf), tstate, mset, totalset, globs, cons([rhs, olex, otenv, osf], stk));
    }
  }
}

/**
 * Sequentially extends `(lex tenv sfenv)` across `let*` bindings and queues initializers and body for
 * trap-free verification.
 */
function xaO2TfPushLetstar(bnds, body, lex, tenv, sfenv, tstate, mset, totalset, globs, stk) {
  if ((bnds === null)) {
    return cons(true, xaO2TfPushXs(body, lex, tenv, sfenv, stk));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) ||
      (xaProperListP(b0) === null) ||
      (pairp(tail(b0)) === null) ||
      (!(tail(tail(b0)) === null)) ||
      (symbolp(xaMacBndVar(b0)) === null))) {
      return null;
    } else {
      const vn = al_str(xaMacBndVar(b0));
      const rhs = nth(1n, b0);
      const ismut = al_bool((!(xaSbHasP(vn, mset) === null)));
      const vt = (al_truthy(ismut) ? 0n : xaTypInferVal(rhs, tenv, tstate));
      const vsf = (al_truthy(ismut) ? null : xaO2StrictFixnumP(rhs, sfenv, lex, tenv, tstate, totalset, globs));
      return xaO2TfPushLetstar(tail(bnds), body, xaAvlPut(vn, true, lex), xaAvlPut(vn, vt, tenv), xaAvlPut(vn, (al_truthy(vsf) ? true : null), sfenv), tstate, mset, totalset, globs, cons([rhs, lex, tenv, sfenv], stk));
    }
  }
}

/** Explicit-stack totality/trap-free verifier proving an expression cannot raise runtime errors or perform side effects. */
function xaO2TfLoop(stk, totalset, tstate, funs, ftypes, stypes, globs, mset) {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, top);
    const lex = nth(1n, top);
    const tenv = nth(2n, top);
    const sfenv = nth(3n, top);
    if (((expr === null) || numberp(expr) || stringp(expr) || al_eq(expr, true))) {
      return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset);
    } else if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((al_equal(nm, "t") || al_equal(nm, "nil") || (!(xaSbHasP(nm, lex) === null)))) {
        return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (xaProperListP(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = al_str(head(expr));
      const args = tail(expr);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        if ((al_equal(hn, "quote") && ((pairp(args) === null) || (!(tail(args) === null))))) {
          return null;
        } else {
          return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset);
        }
      } else if ((al_equal(hn, "progn") || al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "values"))) {
        return xaO2TfLoop(xaO2TfPushXs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset);
      } else if (al_equal(hn, "if")) {
        const argc = xaListLen(args);
        if (((argc < 2n) || (argc > 3n))) {
          return null;
        } else {
          return xaO2TfLoop(xaO2TfPushXs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset);
        }
      } else if (al_equal(hn, "cond")) {
        const cr = xaO2TfPushCond(args, lex, tenv, sfenv, funs, globs, rem);
        if ((cr === null)) {
          return null;
        } else {
          return xaO2TfLoop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset);
        }
      } else if (al_equal(hn, "case")) {
        if ((pairp(args) === null)) {
          return null;
        } else {
          const cr = xaO2TfPushCase(tail(args), lex, tenv, sfenv, cons([head(args), lex, tenv, sfenv], rem));
          if ((cr === null)) {
            return null;
          } else {
            return xaO2TfLoop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset);
          }
        }
      } else if (al_equal(hn, "let")) {
        if (((pairp(args) === null) || (xaProperListP(head(args)) === null))) {
          return null;
        } else {
          const lr = xaO2TfBindLet(head(args), head(args), lex, tenv, sfenv, lex, tenv, sfenv, tstate, mset, totalset, globs, rem);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2TfLoop(xaO2TfPushXs(tail(args), nth(1n, lr), nth(2n, lr), nth(3n, lr), nth(4n, lr)), totalset, tstate, funs, ftypes, stypes, globs, mset);
          }
        }
      } else if (al_equal(hn, "let*")) {
        if (((pairp(args) === null) || (xaProperListP(head(args)) === null))) {
          return null;
        } else {
          const lr = xaO2TfPushLetstar(head(args), tail(args), lex, tenv, sfenv, tstate, mset, totalset, globs, rem);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2TfLoop(tail(lr), totalset, tstate, funs, ftypes, stypes, globs, mset);
          }
        }
      } else if (al_equal(hn, "mv-let")) {
        if (((pairp(args) === null) ||
          (pairp(tail(args)) === null) ||
          (xaProperListP(head(args)) === null) ||
          (xaO2ScAllSymsP(head(args)) === null))) {
          return null;
        } else {
          const vars = head(args);
          const nlex = xaSymSetAddList(vars, lex);
          const ntenv = xaTypEnvShadow(vars, tenv);
          const nsf = xaO2SfenvShadow(vars, sfenv);
          return xaO2TfLoop(cons([nth(1n, args), lex, tenv, sfenv], xaO2TfPushXs(tail(tail(args)), nlex, ntenv, nsf, rem)), totalset, tstate, funs, ftypes, stypes, globs, mset);
        }
      } else if ((al_equal(hn, "lambda") ||
        al_equal(hn, "funcall") ||
        al_equal(hn, "apply") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "__xa_while") ||
        al_equal(hn, "__xa_setq") ||
        al_equal(hn, "__xa_uniq") ||
        al_truthy(xaInternalOpNameP(hn)))) {
        return null;
      } else if ((!(xaSbHasP(hn, lex) === null))) {
        return null;
      } else {
        const frec = xaSbGetVal(hn, funs);
        const argc = xaListLen(args);
        if ((!(frec === null))) {
          if (((totalset === null) ||
            al_equal(hn, head(tstate)) ||
            (xaSbHasP(hn, totalset) === null) ||
            (!(al_equal(argc, nth(1n, frec)))))) {
            return null;
          } else {
            const fthit = xaSbGetVal(hn, ftypes);
            const ptypes = ((fthit === null) ? null : head(fthit));
            if (al_truthy(xaO2TfArgsMatchP(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs))) {
              return xaO2TfLoop(xaO2TfPushXs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset);
            } else {
              return null;
            }
          }
        } else if (((xaO2ShadowedP(hn, lex) === null) &&
          al_truthy(xaO2TfSafeBiP(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs)))) {
          return xaO2TfLoop(xaO2TfPushXs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset);
        } else {
          return null;
        }
      }
    }
  }
}

/** Entry point testing whether an expression is provably pure and trap-free (enabling DCE and CSE/LICM hoisting). */
function xaO2TfPureInP(expr, lex, tenv, sfenv, mset, ctxinfo) {
  if ((ctxinfo === null)) {
    return xaO2TrapfreePureP(expr, lex);
  } else {
    const curfn = nth(0n, ctxinfo);
    const funs = nth(1n, ctxinfo);
    const typtbl = nth(3n, ctxinfo);
    const totalset = xaNthSafe(4n, ctxinfo);
    const globs = xaNthSafe(7n, ctxinfo);
    const ftypes = ((typtbl === null) ? null : head(typtbl));
    const stypes = ((typtbl === null) ? null : head(tail(typtbl)));
    const tstate = [curfn, ftypes, stypes, mset, sym("sound"), funs];
    return xaO2TfLoop([[expr, lex, tenv, sfenv]], totalset, tstate, funs, ftypes, stypes, globs, mset);
  }
}

/**
 * Dominating Pure-Call & Pure-Read Common Subexpression Elimination (-O2 CSE)
 * Checks whether a type is a non-generic unboxed raw-f64 or raw-i64 struct (which cannot be read via
 * generic `vec-ref` CSE).
 */
function xaO2CseRawStructP(tp, typtbl) {
  if (((stringp(tp) === null) || (typtbl === null))) {
    return null;
  } else {
    const stypes = head(tail(typtbl));
    if (((stypes === null) || al_truthy(xaTypStypesGenericP(tp, stypes)))) {
      return null;
    } else {
      const rec = xaTypStypesRec(tp, stypes);
      if (((rec === null) || (head(rec) < 0n))) {
        return null;
      } else {
        return al_or(xaTypAllF64FieldsP(tail(rec)), () => xaTypAllI64FieldsP(tail(rec)));
      }
    }
  }
}

/** Checks whether a type is a boxed struct or ADT whose `vec-ref`/`at` reads are pure and safe for `-O2` CSE. */
function xaO2CseBoxedStructOrAdtP(tp, typtbl) {
  if (((stringp(tp) === null) || (typtbl === null))) {
    return null;
  } else {
    const stypes = head(tail(typtbl));
    if ((stypes === null)) {
      return null;
    } else {
      const rec = xaTypStypesRec(tp, stypes);
      if ((!(rec === null))) {
        if ((head(rec) < 0n)) {
          return true;
        } else {
          return al_bool((xaO2CseRawStructP(tp, typtbl) === null));
        }
      } else {
        const low = stringDowncase(tp);
        const dkey = (((al_len(low) >= 5n) && al_equal(al_sub(low, 0n, 5n), "data:")) ? low : (((al_len(low) >= 7n) && al_equal(al_sub(low, 0n, 7n), "struct:")) ? ("data:" + al_sub(low, 7n, al_len(low))) : ("data:" + low)));
        return xaSbHasP(dkey, stypes);
      }
    }
  }
}

/** Queries slot 8 of `ctxinfo` for whether the module defines any raw unboxed structs (conservative `t` if absent). */
function xaO2CtxHasrawP(ctxinfo) {
  if ((xaListLen(ctxinfo) < 9n)) {
    return true;
  } else {
    return al_bool((!(xaNthSafe(8n, ctxinfo) === null)));
  }
}

/** Unary pure builtins (`*-len`, `car`/`cdr`, predicates, `fx-`) eligible for dominating `-O2` CSE. */
function xaO2CseBi1P(hn) {
  return xaStrIn(
    hn,
    "len",
    "string-length",
    "vec-len",
    "i64-vec-len",
    "f64-vec-len",
    "f32-vec-len",
    "i32-vec-len",
    "u8-vec-len",
    "slice-len",
    "map-len",
    "car",
    "cdr",
    "cadr",
    "cddr",
    "caar",
    "cdar",
    "null",
    "not",
    "pairp",
    "symbolp",
    "stringp",
    "numberp",
    "vecp",
    "__xa_plain_vec_p",
    "mapp",
    "f64p",
    "slicep",
    "pidp",
    "fx-",
    "i64-vecp",
    "f64-vecp",
    "f32-vecp",
    "i32-vecp",
    "u8-vecp",
    "functionp",
    "futurep"
  );
}

/**
 * Binary pure builtins and container reads (`at`/`vec-ref` on boxed types, `map-get`, `fx*`, comparisons)
 * eligible for `-O2` CSE.
 */
function xaO2CseBi2P(hn, args, rtenv, mset, ctxinfo) {
  if (al_equal(hn, "at")) {
    const t0 = xaO2RwInferTyp(head(args), rtenv, mset, ctxinfo);
    const hasraw = xaO2CtxHasrawP(ctxinfo);
    return al_or(
      xaStrIn(t0, "str", "slice", "i32-vec", "u8-vec", "map"),
      () => (
        (al_equal(t0, "vec") && (hasraw === null))
          ? true
          : xaO2CseBoxedStructOrAdtP(t0, nth(3n, ctxinfo))
      )
    );
  } else if (al_equal(hn, "vec-ref")) {
    const t0 = xaO2RwInferTyp(head(args), rtenv, mset, ctxinfo);
    const hasraw = xaO2CtxHasrawP(ctxinfo);
    return (
      (al_equal(t0, "vec") && (hasraw === null))
        ? true
        : xaO2CseBoxedStructOrAdtP(t0, nth(3n, ctxinfo))
    );
  } else {
    return xaStrIn(
      hn,
      "char-code-at",
      "byte",
      "i32-vec-ref",
      "u8-vec-ref",
      "map-get",
      "get",
      "map-has",
      "has",
      "fx+",
      "fx-",
      "fx*",
      "fx/",
      "fxmod",
      "fx<",
      "fx>",
      "fx<=",
      "fx>=",
      "fx=",
      "fxand",
      "fxor",
      "fxxor",
      "fxshl",
      "fxshr",
      "eq",
      "equal",
      "<",
      ">",
      "<=",
      ">=",
      "=",
      "bytes-skip-ws",
      "bytes-scan-atom",
      "bytes-u32-at"
    );
  }
}

/** Limits `-O2` CSE to scalar, pure non-allocating calls so a temporary cannot drop secondary values. */
function xaO2CseOpOkP(opname, args, argc, oshad, rtenv, mset, ctxinfo) {
  if (((ctxinfo === null) ||
    al_truthy(xaO2SpecialHeadP(opname)) ||
    al_truthy(xaO2NoncallHeadP(opname)) ||
    (!(xaSbHasP(opname, oshad) === null)))) {
    return null;
  } else {
    const funs = nth(1n, ctxinfo);
    const frec = xaSbGetVal(opname, funs);
    if ((!(frec === null))) {
      if ((!(al_equal(argc, nth(1n, frec))))) {
        return null;
      } else if ((xaO2FunsPureRawP(opname, funs, xaNthSafe(6n, ctxinfo), xaNthSafe(7n, ctxinfo), nth(2n, ctxinfo)) === null)) {
        return null;
      } else {
        const noalloc0 = xaNthSafe(5n, ctxinfo);
        return (
          al_truthy(xaSbHasP(opname, noalloc0))
            ? xaO2FunctionSingleRetP(opname, funs, nth(7n, ctxinfo), xaNthSafe(9n, ctxinfo))
            : null
        );
      }
    } else if (al_truthy(xaO2ShadowedP(opname, oshad))) {
      return null;
    } else {
      const binfo = xaBuiltinInfo(opname);
      if ((binfo === null)) {
        return null;
      } else {
        const rng = xaBuiltinArityRange(opname, head(binfo));
        if (((argc < head(rng)) || ((tail(rng) >= 0n) && (argc > tail(rng))))) {
          return null;
        } else if (al_equal(argc, 1n)) {
          return xaO2CseBi1P(opname);
        } else if (al_equal(argc, 2n)) {
          return xaO2CseBi2P(opname, args, rtenv, mset, ctxinfo);
        } else {
          return (al_equal(argc, 3n) && al_equal(opname, "bytes-find-byte"));
        }
      }
    }
  }
}

/**
 * Validates that all arguments to a CSE candidate are unmutated lexical vars or simple literals and
 * collects watched names.
 */
function xaO2CseArgsInfo(args, vname, rtenv, oshad, mset, globs, watched) {
  if ((args === null)) {
    return cons(true, watched);
  } else {
    const a = head(args);
    if (((a === null) || stringp(a) || al_truthy(xaO2FixnumLitP(a)))) {
      const nw = ((a === null) ? ((xaSbHasP("nil", oshad) === null) ? cons("nil", watched) : null) : watched);
      if (((a === null) && (!(xaSbHasP("nil", oshad) === null)))) {
        return null;
      } else {
        return xaO2CseArgsInfo(tail(args), vname, rtenv, oshad, mset, globs, nw);
      }
    } else if (symbolp(a)) {
      const nm = al_str(a);
      if (al_equal(nm, "t")) {
        if ((!(xaSbHasP("t", oshad) === null))) {
          return null;
        } else {
          return xaO2CseArgsInfo(tail(args), vname, rtenv, oshad, mset, globs, cons("t", watched));
        }
      } else if (al_equal(nm, "nil")) {
        if ((!(xaSbHasP("nil", oshad) === null))) {
          return null;
        } else {
          return xaO2CseArgsInfo(tail(args), vname, rtenv, oshad, mset, globs, cons("nil", watched));
        }
      } else if ((al_equal(nm, vname) ||
        al_truthy(xaO2SpecialHeadP(nm)) ||
        al_truthy(xaO2NoncallHeadP(nm)) ||
        (!(xaSbHasP(nm, mset) === null)))) {
        return null;
      } else if (((xaSbHasP(nm, rtenv) === null) || (!(xaSbGet(stringDowncase(nm), globs) === null)))) {
        return null;
      } else {
        return xaO2CseArgsInfo(tail(args), vname, rtenv, oshad, mset, globs, cons(nm, watched));
      }
    } else if ((pairp(a) &&
      symbolp(head(a)) &&
      al_equal(al_str(head(a)), "quote") &&
      pairp(tail(a)) &&
      (tail(tail(a)) === null))) {
      const qv = nth(1n, a);
      if (((qv === null) || symbolp(qv) || stringp(qv) || al_truthy(xaO2FixnumLitP(qv)))) {
        return xaO2CseArgsInfo(tail(args), vname, rtenv, oshad, mset, globs, watched);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Checks whether any sibling parallel `let` binding shadows one of a CSE candidate's watched names. */
function xaO2CseOtherBindsP(watched, allb, idx, cur) {
  if ((watched === null)) {
    return null;
  } else if (al_truthy(xaO2LetOtherBindsP(allb, idx, cur, head(watched)))) {
    return true;
  } else {
    return xaO2CseOtherBindsP(tail(watched), allb, idx, cur);
  }
}

/** Tests whether any variable or operator name in a CSE candidate's watched list is shadowed in `shad`. */
function xaO2CseAnyShadP(watched, shad) {
  if ((watched === null)) {
    return null;
  } else if ((!(xaSbHasP(head(watched), shad) === null))) {
    return true;
  } else {
    return xaO2CseAnyShadP(tail(watched), shad);
  }
}

/** Queues `let*` RHSs and body for CSE occurrence search, stopping once a sequential binding shadows a watched name. */
function xaO2CsePushLetstar(bnds, body, shad, stk, watched) {
  if ((bnds === null)) {
    return xaPushExprsWith(shad, stk, body);
  } else {
    const b0 = head(bnds);
    const s1 = cons(cons(nth(1n, b0), shad), stk);
    const nshad = xaAvlPut(al_str(xaMacBndVar(b0)), true, shad);
    if (al_truthy(xaO2CseAnyShadP(watched, nshad))) {
      return s1;
    } else {
      return xaO2CsePushLetstar(tail(bnds), body, nshad, s1, watched);
    }
  }
}

/** Explicit-stack scan checking whether a dominating CSE RHS expression recurs unshadowed in its scope. */
function xaO2CseOccursLoop(stk, rhs, watched) {
  if ((stk === null)) {
    return null;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const shad = tail(top);
    if (((pairp(expr) === null) || al_truthy(xaO2CseAnyShadP(watched, shad)))) {
      return xaO2CseOccursLoop(rem, rhs, watched);
    } else if (al_truthy(xaAstEqualP(expr, rhs))) {
      return true;
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2CseOccursLoop(xaPushExprsWith(shad, rem, expr), rhs, watched);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2CseOccursLoop(rem, rhs, watched);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          const nshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
          const s1 = xaPushLetRhss(bnds, shad, rem);
          const s2 = (al_truthy(xaO2CseAnyShadP(watched, nshad)) ? s1 : xaPushExprsWith(nshad, s1, tail(args)));
          return xaO2CseOccursLoop(s2, rhs, watched);
        } else if (al_equal(hn, "let*")) {
          return xaO2CseOccursLoop(xaO2CsePushLetstar(head(args), tail(args), shad, rem, watched), rhs, watched);
        } else if (al_equal(hn, "mv-let")) {
          const nshad = xaSymSetAddList(head(args), shad);
          const s1 = cons(cons(nth(1n, args), shad), rem);
          const s2 = (al_truthy(xaO2CseAnyShadP(watched, nshad)) ? s1 : xaPushExprsWith(nshad, s1, tail(tail(args))));
          return xaO2CseOccursLoop(s2, rhs, watched);
        } else if (al_equal(hn, "lambda")) {
          const nshad = xaSymSetAddList(head(args), shad);
          const s1 = (al_truthy(xaO2CseAnyShadP(watched, nshad)) ? rem : xaPushExprsWith(nshad, rem, tail(args)));
          return xaO2CseOccursLoop(s1, rhs, watched);
        } else if (al_equal(hn, "cond")) {
          return xaO2CseOccursLoop(xaPushCondClauses(args, shad, rem), rhs, watched);
        } else if (al_equal(hn, "case")) {
          return xaO2CseOccursLoop(cons(cons(head(args), shad), xaPushCaseClauses(tail(args), shad, rem)), rhs, watched);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaO2CseOccursLoop((pairp(tail(args)) ? cons(cons(nth(1n, args), shad), rem) : rem), rhs, watched);
        } else {
          return xaO2CseOccursLoop(xaPushExprsWith(shad, rem, args), rhs, watched);
        }
      }
    }
  }
}

/** Explicit-stack CSE list rewriter replacing repeated pure expressions with their dominating binding variable. */
function xaO2CseRwList(xs, shad, kstk, rhs, repl, watched) {
  if ((xs === null)) {
    return xaO2CseRwCont(null, kstk, rhs, repl, watched);
  } else {
    return xaO2CseRwEval(head(xs), shad, cons([0n, null, tail(xs), shad], kstk), rhs, repl, watched);
  }
}

/** Explicit-stack CSE rewriter processing `case` clause bodies while skipping datum keys. */
function xaO2CseRwClauses(cls, shad, kstk, rhs, repl, watched) {
  if ((cls === null)) {
    return xaO2CseRwCont(null, kstk, rhs, repl, watched);
  } else {
    const cl0 = head(cls);
    return xaO2CseRwList(tail(cl0), shad, cons([4n, null, tail(cls), head(cl0), shad], kstk), rhs, repl, watched);
  }
}

/** Explicit-stack CSE rewriter for `let*` stopping substitution once any watched name is shadowed. */
function xaO2CseRwLetstar(bnds, body, shad, kstk, rhs, repl, watched) {
  if ((bnds === null)) {
    if (al_truthy(xaO2CseAnyShadP(watched, shad))) {
      return xaO2CseRwCont(cons(sym("let*"), cons(null, body)), kstk, rhs, repl, watched);
    } else {
      return xaO2CseRwList(body, shad, cons([1n, [sym("let*"), null]], kstk), rhs, repl, watched);
    }
  } else {
    const b0 = head(bnds);
    return xaO2CseRwEval(nth(1n, b0), shad, cons([2n, sym("let*"), null, tail(bnds), body, head(b0), shad, true], kstk), rhs, repl, watched);
  }
}

/**
 * Explicit-stack `-O2` CSE rewriter substituting matching unshadowed subexpressions with the dominating
 * variable `repl`.
 */
function xaO2CseRwEval(expr, shad, kstk, rhs, repl, watched) {
  if (((pairp(expr) === null) || al_truthy(xaO2CseAnyShadP(watched, shad)))) {
    return xaO2CseRwCont(expr, kstk, rhs, repl, watched);
  } else if (al_truthy(xaAstEqualP(expr, rhs))) {
    return xaO2CseRwCont(repl, kstk, rhs, repl, watched);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2CseRwList(expr, shad, kstk, rhs, repl, watched);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaO2CseRwCont(expr, kstk, rhs, repl, watched);
      } else {
        return xaO2CseRwForm(hd, hn, args, shad, kstk, rhs, repl, watched);
      }
    }
  }
}

/**
 * Special-form dispatcher for `-O2` CSE rewriting maintaining shadow sets across `let*`, `mv-let`,
 * `lambda`, and `case`.
 */
function xaO2CseRwForm(hd, hn, args, shad, kstk, rhs, repl, watched) {
  if (al_equal(hn, "let")) {
    const bnds = head(args);
    if ((bnds === null)) {
      return xaO2CseRwList(tail(args), shad, cons([1n, [hd, null]], kstk), rhs, repl, watched);
    } else {
      const b0 = head(bnds);
      return xaO2CseRwEval(nth(1n, b0), shad, cons([2n, hd, null, tail(bnds), tail(args), head(b0), shad, null], kstk), rhs, repl, watched);
    }
  } else if (al_equal(hn, "let*")) {
    return xaO2CseRwLetstar(head(args), tail(args), shad, kstk, rhs, repl, watched);
  } else if (al_equal(hn, "cond")) {
    if ((args === null)) {
      return xaO2CseRwCont([hd], kstk, rhs, repl, watched);
    } else {
      return xaO2CseRwList(head(args), shad, cons([3n, null, tail(args), shad], cons([1n, [hd]], kstk)), rhs, repl, watched);
    }
  } else if (al_equal(hn, "case")) {
    return xaO2CseRwEval(head(args), shad, cons([5n, hd, tail(args), shad], kstk), rhs, repl, watched);
  } else if (al_equal(hn, "mv-let")) {
    const vars = head(args);
    const nshad = xaSymSetAddList(vars, shad);
    return xaO2CseRwEval(nth(1n, args), shad, cons([8n, vars, tail(tail(args)), nshad], kstk), rhs, repl, watched);
  } else if (al_equal(hn, "lambda")) {
    const nshad = xaSymSetAddList(head(args), shad);
    if (al_truthy(xaO2CseAnyShadP(watched, nshad))) {
      return xaO2CseRwCont(cons(hd, args), kstk, rhs, repl, watched);
    } else {
      return xaO2CseRwList(tail(args), nshad, cons([1n, [hd, head(args)]], kstk), rhs, repl, watched);
    }
  } else if (al_equal(hn, "__xa_setq")) {
    return xaO2CseRwList(tail(args), shad, cons([1n, [hd, head(args)]], kstk), rhs, repl, watched);
  } else {
    return xaO2CseRwList(args, shad, cons([1n, [hd]], kstk), rhs, repl, watched);
  }
}

/** Continuation machine for `xa-o2-cse-rw-eval` rebuilding rewritten ASTs after CSE substitution. */
function xaO2CseRwCont(val, kstk, rhs, repl, watched) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched);
      } else {
        return xaO2CseRwEval(head(todo), nth(3n, fr), cons([0n, ndone, tail(todo), nth(3n, fr)], rem), rhs, repl, watched);
      }
    } else if (al_equal(kind, 1n)) {
      return xaO2CseRwCont(xaAppendFast(nth(1n, fr), val), rem, rhs, repl, watched);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const vsym = nth(5n, fr);
      const ndone = cons([vsym, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const cshad = nth(6n, fr);
      const isstar = nth(7n, fr);
      const nshad = (al_truthy(isstar) ? xaAvlPut(al_str(xaMacBndVar([vsym, null])), true, cshad) : cshad);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const fshad = (al_truthy(isstar) ? nshad : xaSymSetAddList(xaO2LetBndNames(rbnds, null), cshad));
        if (al_truthy(xaO2CseAnyShadP(watched, fshad))) {
          return xaO2CseRwCont(cons(hd, cons(rbnds, body)), rem, rhs, repl, watched);
        } else {
          return xaO2CseRwList(body, fshad, cons([1n, [hd, rbnds]], rem), rhs, repl, watched);
        }
      } else {
        const bn = head(btodo);
        return xaO2CseRwEval(nth(1n, bn), nshad, cons([2n, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), rhs, repl, watched);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched);
      } else {
        return xaO2CseRwList(head(todo), nth(3n, fr), cons([3n, ndone, tail(todo), nth(3n, fr)], rem), rhs, repl, watched);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched);
      } else {
        const nxt = head(todo);
        return xaO2CseRwList(tail(nxt), nth(4n, fr), cons([4n, ndone, tail(todo), head(nxt), nth(4n, fr)], rem), rhs, repl, watched);
      }
    } else if (al_equal(kind, 5n)) {
      return xaO2CseRwClauses(nth(2n, fr), nth(3n, fr), cons([1n, [nth(1n, fr), val]], rem), rhs, repl, watched);
    } else {
      const vars = nth(1n, fr);
      const body = nth(2n, fr);
      const nshad = nth(3n, fr);
      if (al_truthy(xaO2CseAnyShadP(watched, nshad))) {
        return xaO2CseRwCont(cons(sym("mv-let"), cons(vars, cons(val, body))), rem, rhs, repl, watched);
      } else {
        return xaO2CseRwList(body, nshad, cons([1n, [sym("mv-let"), vars, val]], rem), rhs, repl, watched);
      }
    }
  }
}

/**
 * Attempts dominating CSE for one `let`/`let*` binding: checks eligibility, verifies recurrence, and
 * rewrites the scope.
 */
function xaO2TryCseIn(vname, rhs, scope, allb, idx, isstar, oshad, rtenv, mset, globs, ctxinfo) {
  if ((al_equal(vname, "nil") ||
    al_equal(vname, "t") ||
    (!(xaSbHasP(vname, mset) === null)) ||
    (!(xaSbGet(stringDowncase(vname), globs) === null)))) {
    return null;
  } else if (((pairp(rhs) === null) || (symbolp(head(rhs)) === null))) {
    return null;
  } else {
    const opname = al_str(head(rhs));
    const args = tail(rhs);
    const argc = xaListLen(args);
    if ((al_equal(opname, vname) ||
      (xaO2CseOpOkP(opname, args, argc, oshad, rtenv, mset, ctxinfo) === null))) {
      return null;
    } else {
      const ai = xaO2CseArgsInfo(args, vname, rtenv, oshad, mset, globs, [vname, opname]);
      if ((ai === null)) {
        return null;
      } else {
        const watched = tail(ai);
        if (((isstar === null) && al_truthy(xaO2CseOtherBindsP(watched, allb, idx, 0n)))) {
          return null;
        } else if (al_truthy(xaO2CseOccursLoop(xaPushExprsWith(null, null, scope), rhs, watched))) {
          return xaO2CseRwList(scope, null, null, rhs, stringToSymbol(vname), watched);
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Tests whether a binding RHS is a cheap constant (nil, fixnum, quoted sym) or unmutated lexical var safe
 * for copy propagation.
 */
function xaO2CopyPropRhsP(rhs, vname, mset, globs, tshad, lex) {
  if ((rhs === null)) {
    return true;
  } else if (al_truthy(xaO2FixnumLitP(rhs))) {
    return true;
  } else if ((pairp(rhs) &&
    symbolp(head(rhs)) &&
    al_equal(al_str(head(rhs)), "quote") &&
    pairp(tail(rhs)) &&
    (tail(tail(rhs)) === null) &&
    symbolp(nth(1n, rhs)))) {
    return true;
  } else if (symbolp(rhs)) {
    const yn = al_str(rhs);
    if ((al_equal(yn, "nil") || (al_equal(yn, "t") && (tshad === null)))) {
      return true;
    } else if ((al_equal(yn, vname) || al_truthy(xaO2SpecialHeadP(yn)))) {
      return null;
    } else {
      return (
        al_bool((xaSbHasP(yn, mset) === null)) &&
        (
          al_bool((xaSbGet(stringDowncase(yn), globs) === null)) &&
          al_bool((!(xaSbHasP(yn, lex) === null)))
        )
      );
    }
  } else {
    return null;
  }
}

/** Recognizes core special-form heads that cannot be treated as ordinary variables or call targets in `-O2` rewrites. */
function xaO2SpecialHeadP(hn) {
  return xaStrIn(
    hn,
    "if",
    "and",
    "or",
    "progn",
    "__xa_while",
    "catch-return",
    "return-val",
    "values",
    "with-arena",
    "let",
    "let*",
    "cond",
    "case",
    "mv-let",
    "lambda",
    "__xa_setq",
    "quote",
    "__xa_vec_lit",
    "__xa_uniq"
  );
}

/** Extracts the variable name of a symbol copy-prop RHS (returning nil for `nil` or non-symbols) for capture checking. */
function xaO2CopyPropSymName(rhs) {
  if (symbolp(rhs)) {
    const yn = al_str(rhs);
    if (al_equal(yn, "nil")) {
      return null;
    } else {
      return yn;
    }
  } else {
    return null;
  }
}

/**
 * Names the `-O2` rewriter must never copy-propagate (ctxinfo slot 10): the function's `!T` parameters (from `utbl`)
 * and every `let`/`let*` binder initialized by a `(__xa_uniq base ...)` cast anywhere in its body (by name).
 */
function xaO2FnUniqNames(fn, params, body, utbl) {
  const uhit = ((utbl === null) ? null : xaUqUtblGet(fn, utbl));
  const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
  return xaO2UniqBindersLoop([body], xaO2UniqParamNames(params, pu, null));
}

/** Adds every parameter whose `utbl` uniqueness slot is non-nil to the unique-name set. */
function xaO2UniqParamNames(params, pu, acc) {
  if (((params === null) || (pu === null))) {
    return acc;
  } else {
    return xaO2UniqParamNames(tail(params), tail(pu), ((head(pu) === null) ? acc : xaAvlPut(al_str(head(params)), true, acc)));
  }
}

/** Recognize a compiler-internal `(__xa_uniq ...)` wrapper marking a uniquely owned FBIP value. */
function xaUqWrapP(expr) {
  return (
    pairp(expr) &&
    (
      symbolp(head(expr)) &&
      (al_equal(al_str(head(expr)), "__xa_uniq") && (pairp(tail(expr)) && pairp(tail(tail(expr)))))
    )
  );
}

/** Adds the binders of a `let`/`let*` binding list whose initializer is a `(__xa_uniq <base> ...)` cast. */
function xaO2UniqBndsAdd(bnds, acc) {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    return xaO2UniqBndsAdd(tail(bnds), (
      (pairp(b) &&
        pairp(tail(b)) &&
        al_truthy(xaUqWrapP(nth(1n, b))) &&
        (!(nth(1n, nth(1n, b)) === null)))
        ? xaAvlPut(al_str(xaMacBndVar(b)), true, acc)
        : acc
    ));
  }
}

/** Explicit-stack walk collecting every unique (`__xa_uniq`-initialized) `let`/`let*` binder in a function body. */
function xaO2UniqBindersLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) === null)) {
      return xaO2UniqBindersLoop(rem, acc);
    } else if ((symbolp(head(x)) &&
      (al_equal(al_str(head(x)), "quote") || al_equal(al_str(head(x)), "__xa_vec_lit")))) {
      return xaO2UniqBindersLoop(rem, acc);
    } else if ((symbolp(head(x)) &&
      (al_equal(al_str(head(x)), "let") || al_equal(al_str(head(x)), "let*")) &&
      pairp(tail(x)))) {
      return xaO2UniqBindersLoop(cons(head(tail(x)), cons(tail(tail(x)), rem)), xaO2UniqBndsAdd(head(tail(x)), acc));
    } else {
      return xaO2UniqBindersLoop(cons(head(x), cons(tail(x), rem)), acc);
    }
  }
}

/**
 * Copy-propagating a unique variable would let every later use of its shared alias reach the consumed `!T`
 * value, which codegen still updates in place (`rt_fbip_*`), so such bindings are kept as real copies.
 */
function xaO2UniqSymP(rhs, ctxinfo) {
  return (
    symbolp(rhs)
      ? (() => {
        const uset = xaNthSafe(10n, ctxinfo);
        return (al_bool((!(uset === null))) && al_bool((!(xaSbHasP(al_str(rhs), uset) === null))));
      })()
      : null
  );
}

/** Explicit-stack check ensuring a copy-propagated symbol `yn` is never shadowed or mutated inside the target scope. */
function xaO2VarNotBoundLoop(stk, yn) {
  if ((stk === null)) {
    return true;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaO2VarNotBoundLoop(rem, yn);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2VarNotBoundLoop(xaRevPrepend(expr, rem), yn);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2VarNotBoundLoop(rem, yn);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          if (al_truthy(xaEuvBndsHasP(head(args), yn))) {
            return null;
          } else {
            return xaO2VarNotBoundLoop(xaRevPrepend(tail(args), xaPushMcRhss(head(args), rem)), yn);
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_truthy(xaEuvSymInListP(head(args), yn))) {
            return null;
          } else {
            return xaO2VarNotBoundLoop(cons(nth(1n, args), xaRevPrepend(tail(tail(args)), rem)), yn);
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_truthy(xaEuvSymInListP(head(args), yn))) {
            return null;
          } else {
            return xaO2VarNotBoundLoop(xaRevPrepend(tail(args), rem), yn);
          }
        } else if (al_equal(hn, "cond")) {
          return xaO2VarNotBoundLoop(xaLeafCondPush(args, rem), yn);
        } else if (al_equal(hn, "case")) {
          return xaO2VarNotBoundLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)), yn);
        } else if (al_equal(hn, "__xa_setq")) {
          if ((pairp(args) && symbolp(head(args)) && al_equal(al_str(head(args)), yn))) {
            return null;
          } else {
            return xaO2VarNotBoundLoop((pairp(tail(args)) ? cons(nth(1n, args), rem) : rem), yn);
          }
        } else {
          return xaO2VarNotBoundLoop(xaRevPrepend(args, rem), yn);
        }
      }
    }
  }
}

/** Capture-avoidance guard verifying `yn` is neither rebound nor assigned anywhere in `exprs`. */
function xaO2VarNotBoundInP(exprs, yn) {
  return xaO2VarNotBoundLoop(exprs, yn);
}

/** Explicit-stack list substitution helper for `-O2` copy propagation. */
function xaO2SubstList(xs, shad, kstk, vname, repl) {
  if ((xs === null)) {
    return xaO2SubstCont(null, kstk, vname, repl);
  } else {
    return xaO2SubstEval(head(xs), shad, cons([0n, null, tail(xs), shad], kstk), vname, repl);
  }
}

/** Explicit-stack substitution helper rewriting `case` clause bodies during `-O2` copy propagation. */
function xaO2SubstClauses(cls, shad, kstk, vname, repl) {
  if ((cls === null)) {
    return xaO2SubstCont(null, kstk, vname, repl);
  } else {
    const cl0 = head(cls);
    return xaO2SubstList(tail(cl0), shad, cons([4n, null, tail(cls), head(cl0), shad], kstk), vname, repl);
  }
}

/** Explicit-stack `let*` substitution helper tracking sequential shadowing during `-O2` copy propagation. */
function xaO2SubstLetstar(bnds, body, shad, kstk, vname, repl) {
  if ((bnds === null)) {
    return xaO2SubstList(body, shad, cons([1n, [sym("let*"), null]], kstk), vname, repl);
  } else {
    const b0 = head(bnds);
    return xaO2SubstEval(nth(1n, b0), shad, cons([2n, sym("let*"), null, tail(bnds), body, head(b0), shad, true], kstk), vname, repl);
  }
}

/** Explicit-stack capture-avoiding variable substitution engine replacing unshadowed `vname` with `repl`. */
function xaO2SubstEval(expr, shad, kstk, vname, repl) {
  if (symbolp(expr)) {
    if ((al_equal(al_str(expr), vname) && (xaSbHasP(vname, shad) === null))) {
      return xaO2SubstCont(repl, kstk, vname, repl);
    } else {
      return xaO2SubstCont(expr, kstk, vname, repl);
    }
  } else if ((pairp(expr) === null)) {
    return xaO2SubstCont(expr, kstk, vname, repl);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2SubstList(expr, shad, kstk, vname, repl);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaO2SubstCont(expr, kstk, vname, repl);
      } else {
        return xaO2SubstForm(hd, hn, args, shad, kstk, vname, repl);
      }
    }
  }
}

/**
 * Identifies control/internal heads (`if`, `progn`, `and`, `or`, `__xa_*`) that are never substituted as
 * call-position variables.
 */
function xaO2NoncallHeadP(hn) {
  return al_or(
    xaStrIn(
      hn,
      "if",
      "progn",
      "and",
      "or",
      "__xa_while",
      "values",
      "with-arena",
      "catch-return",
      "return-val"
    ),
    () => xaInternalOpNameP(hn)
  );
}

/**
 * Special-form dispatcher for `-O2` substitution; wraps call-head variable replacements in `(progn repl)`
 * to preserve call syntax.
 */
function xaO2SubstForm(hd, hn, args, shad, kstk, vname, repl) {
  if (al_equal(hn, "let")) {
    const bnds = head(args);
    if ((bnds === null)) {
      return xaO2SubstList(tail(args), shad, cons([1n, [hd, null]], kstk), vname, repl);
    } else {
      const b0 = head(bnds);
      return xaO2SubstEval(nth(1n, b0), shad, cons([2n, hd, null, tail(bnds), tail(args), head(b0), shad, null], kstk), vname, repl);
    }
  } else if (al_equal(hn, "let*")) {
    return xaO2SubstLetstar(head(args), tail(args), shad, kstk, vname, repl);
  } else if (al_equal(hn, "cond")) {
    if ((args === null)) {
      return xaO2SubstCont([hd], kstk, vname, repl);
    } else {
      return xaO2SubstList(head(args), shad, cons([3n, null, tail(args), shad], cons([1n, [hd]], kstk)), vname, repl);
    }
  } else if (al_equal(hn, "case")) {
    return xaO2SubstEval(head(args), shad, cons([5n, hd, tail(args), shad], kstk), vname, repl);
  } else if (al_equal(hn, "mv-let")) {
    const vars = head(args);
    const nshad = xaSymSetAddList(vars, shad);
    return xaO2SubstEval(nth(1n, args), shad, cons([8n, vars, tail(tail(args)), nshad], kstk), vname, repl);
  } else if (al_equal(hn, "lambda")) {
    const nshad = xaSymSetAddList(head(args), shad);
    return xaO2SubstList(tail(args), nshad, cons([1n, [hd, head(args)]], kstk), vname, repl);
  } else if (al_equal(hn, "__xa_setq")) {
    return xaO2SubstList(tail(args), shad, cons([1n, [hd, head(args)]], kstk), vname, repl);
  } else {
    const operator = (
      (al_equal(hn, vname) &&
        (xaSbHasP(hn, shad) === null) &&
        (xaO2SpecialHeadP(hn) === null) &&
        (xaO2NoncallHeadP(hn) === null))
        ? [sym("progn"), repl]
        : hd
    );
    return xaO2SubstList(args, shad, cons([1n, [operator]], kstk), vname, repl);
  }
}

/** Continuation handler for `xa-o2-subst-eval` rebuilding substituted lists, bindings, and clauses. */
function xaO2SubstCont(val, kstk, vname, repl) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SubstCont(reverse(ndone), rem, vname, repl);
      } else {
        return xaO2SubstEval(head(todo), nth(3n, fr), cons([0n, ndone, tail(todo), nth(3n, fr)], rem), vname, repl);
      }
    } else if (al_equal(kind, 1n)) {
      return xaO2SubstCont(xaAppendFast(nth(1n, fr), val), rem, vname, repl);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const vsym = nth(5n, fr);
      const ndone = cons([vsym, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const cshad = nth(6n, fr);
      const isstar = nth(7n, fr);
      const nshad = (al_truthy(isstar) ? xaAvlPut(al_str(vsym), true, cshad) : cshad);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const fshad = (al_truthy(isstar) ? nshad : xaSymSetAddList(xaLetBindNames(rbnds, null), cshad));
        return xaO2SubstList(body, fshad, cons([1n, [hd, rbnds]], rem), vname, repl);
      } else {
        const bn = head(btodo);
        return xaO2SubstEval(nth(1n, bn), nshad, cons([2n, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), vname, repl);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SubstCont(reverse(ndone), rem, vname, repl);
      } else {
        return xaO2SubstList(head(todo), nth(3n, fr), cons([3n, ndone, tail(todo), nth(3n, fr)], rem), vname, repl);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SubstCont(reverse(ndone), rem, vname, repl);
      } else {
        const nxt = head(todo);
        return xaO2SubstList(tail(nxt), nth(4n, fr), cons([4n, ndone, tail(todo), head(nxt), nth(4n, fr)], rem), vname, repl);
      }
    } else if (al_equal(kind, 5n)) {
      return xaO2SubstClauses(nth(2n, fr), nth(3n, fr), cons([1n, [nth(1n, fr), val]], rem), vname, repl);
    } else {
      return xaO2SubstList(nth(2n, fr), nth(3n, fr), cons([1n, [sym("mv-let"), nth(1n, fr), val]], rem), vname, repl);
    }
  }
}

/** Top-level entry point substituting `vname -> repl` across a list of expressions. */
function xaO2SubstExprs(exprs, vname, repl) {
  return xaO2SubstList(exprs, null, null, vname, repl);
}

/** Tests whether a binding list introduces a binding for `nm`. */
function xaO2BndNamesHasP(bnds, nm) {
  if ((bnds === null)) {
    return null;
  } else if (al_equal(al_str(xaMacBndVar(head(bnds))), nm)) {
    return true;
  } else {
    return xaO2BndNamesHasP(tail(bnds), nm);
  }
}

/** Extracts bound variable symbols from a `let`/`let*` binding list (handling typed binders via `xa-mac-bnd-var`). */
function xaO2LetBndNames(bnds, acc) {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    return xaO2LetBndNames(tail(bnds), cons(xaMacBndVar(head(bnds)), acc));
  }
}

/** Attempts `-O2` copy/constant propagation for a single parallel `let` binding, respecting shadowing and mutation. */
function xaO2TryCopyPropLet(vname, rhs, allb, idx, body, mset, globs, tshad, lex) {
  if (((!(xaSbHasP(vname, mset) === null)) || al_truthy(xaO2LetOtherBindsP(allb, idx, 0n, vname)))) {
    return null;
  } else if ((xaO2CopyPropRhsP(rhs, vname, mset, globs, tshad, lex) === null)) {
    return null;
  } else {
    const yn = xaO2CopyPropSymName(rhs);
    if (((yn === null) ||
      ((xaO2LetOtherBindsP(allb, idx, 0n, yn) === null) && al_truthy(xaO2VarNotBoundInP(body, yn))))) {
      return cons(true, xaO2SubstExprs(body, vname, rhs));
    } else {
      return null;
    }
  }
}

/** Attempts `-O2` copy/constant propagation for a `let*` binding into its remaining bindings and body. */
function xaO2TryCopyPropLetstar(vname, rhs, scope, mset, globs, tshad, lex) {
  if ((!(xaSbHasP(vname, mset) === null))) {
    return null;
  } else if ((xaO2CopyPropRhsP(rhs, vname, mset, globs, tshad, lex) === null)) {
    return null;
  } else {
    const yn = xaO2CopyPropSymName(rhs);
    if (((yn === null) || al_truthy(xaO2VarNotBoundInP(scope, yn)))) {
      return cons(true, xaO2SubstExprs(scope, vname, rhs));
    } else {
      return null;
    }
  }
}

/** Verifies every binding RHS in a list satisfies `xa-o2-trapfree-pure-p`. */
function xaO2AllTrapfreePureRhssP(bnds, shad) {
  if ((bnds === null)) {
    return true;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && al_truthy(xaO2TrapfreePureP(nth(1n, b), shad)))) {
      return xaO2AllTrapfreePureRhssP(tail(bnds), shad);
    } else {
      return null;
    }
  }
}

/**
 * Attempts `-O2` slice deforestation/sinking for `(v (slice s i j))`, prepending `__xa_slice_chk` unless
 * all paths check bounds.
 */
function xaO2TrySinkSlice(vname, rhs, scope, mset, globs, rhsShad, bodyShad) {
  if ((!(xaO2ShadowedP("slice", rhsShad) === null))) {
    return null;
  } else {
    const sl = xaO2SliceCallP(rhs);
    if ((sl === null)) {
      return null;
    } else {
      const s = nth(0n, sl);
      const i = nth(1n, sl);
      const j = nth(2n, sl);
      if ((al_truthy(xaO2SimpleImmP(s, vname, mset, globs, rhsShad)) &&
        al_truthy(xaO2SimpleImmP(i, vname, mset, globs, rhsShad)) &&
        al_truthy(xaO2SimpleImmP(j, vname, mset, globs, rhsShad)))) {
        const sn = xaO2ImmName(s);
        const in_ = xaO2ImmName(i);
        const jn = xaO2ImmName(j);
        const shads = cons(null, xaAvlPut(vname, true, bodyShad));
        const sc = xaO2ScSeq(scope, cons(0n, 1n), shads, null, null, null, null, vname, sn, in_, jn);
        if (((!(sc === null)) && (head(sc) <= 1n))) {
          const rw = xaO2SrwList(scope, shads, null, vname, s, i, j);
          if (al_equal(tail(sc), 2n)) {
            return rw;
          } else {
            return cons([sym("__xa_slice_chk"), s, i, j], rw);
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide. */
function xaO2SraUsedLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      return xaO2SraUsedLoop(rem, xaAvlPut(al_str(x), true, acc));
    } else if (pairp(x)) {
      return xaO2SraUsedLoop(cons(head(x), cons(tail(x), rem)), acc);
    } else {
      return xaO2SraUsedLoop(rem, acc);
    }
  }
}

/** Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA). */
function xaO2SraUsedInit(exprs, bnds, kept) {
  return xaO2SraUsedLoop([exprs, bnds, kept], null);
}

/** Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals. */
function xaO2SraFreshSym(ctr, used, eshad, funs, globs) {
  const nm = ("__sra_" + al_str(ctr));
  if (((!(xaSbHasP(nm, used) === null)) ||
    (!(xaSbHasP(nm, eshad) === null)) ||
    (!(xaSbGet(nm, funs) === null)) ||
    (!(xaSbGet(nm, globs) === null)) ||
    (!(xaSbGet(stringDowncase(nm), globs) === null)))) {
    return xaO2SraFreshSym((ctr + 1n), used, eshad, funs, globs);
  } else {
    return cons(stringToSymbol(nm), cons((ctr + 1n), xaAvlPut(nm, true, used)));
  }
}

/** Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor. */
function xaO2SraMkSyms(elems, ctr, used, eshad, funs, globs, syms_acc, rev_bnds) {
  if ((elems === null)) {
    return [reverse(syms_acc), rev_bnds, ctr, used];
  } else {
    const fr = xaO2SraFreshSym(ctr, used, eshad, funs, globs);
    const s = head(fr);
    const nctr = head(tail(fr));
    const nused = tail(tail(fr));
    return xaO2SraMkSyms(tail(elems), nctr, nused, eshad, funs, globs, cons(s, syms_acc), cons([s, head(elems)], rev_bnds));
  }
}

/** Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`. */
function xaO2RwInferTyp(expr, tenv, mset, ctxinfo) {
  const typtbl = nth(3n, ctxinfo);
  const ftypes = ((typtbl === null) ? null : head(typtbl));
  const stypes = ((typtbl === null) ? null : head(tail(typtbl)));
  return xaTypInferVal(expr, tenv, [nth(0n, ctxinfo), ftypes, stypes, mset, sym("sound"), nth(1n, ctxinfo)]);
}

/**
 * Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
 * SRA eliminates its tag check.
 */
function xaO2SraAllTypP(es, want, tenv, mset, ctxinfo) {
  if ((es === null)) {
    return true;
  } else if (al_equal(xaO2RwInferTyp(head(es), tenv, mset, ctxinfo), want)) {
    return xaO2SraAllTypP(tail(es), want, tenv, mset, ctxinfo);
  } else {
    return null;
  }
}

/** Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA. */
function xaO2SraTagConstP(e) {
  return (al_bool((!(xaO2EqSymQ(e) === null))) || symbolp(e));
}

/**
 * Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
 * returns its layout spec.
 */
function xaO2SraRhsSpec(rhs, shad, rhsTenv, mset, ctxinfo) {
  if (((pairp(rhs) === null) || (symbolp(head(rhs)) === null))) {
    return null;
  } else {
    const hn = al_str(head(rhs));
    const args = tail(rhs);
    if ((!(xaO2ShadowedP(hn, shad) === null))) {
      return null;
    } else if ((al_equal(hn, "cons") && al_equal(xaListLen(args), 2n))) {
      return [sym("cons"), 0n, 2n, args];
    } else if (al_equal(hn, "vec")) {
      return [sym("vec"), 0n, xaListLen(args), args];
    } else if (al_equal(hn, "__xa_raw_f64_struct")) {
      const nlen = xaListLen(args);
      if (((nlen >= 2n) &&
        (nlen <= 7n) &&
        al_truthy(xaO2SraTagConstP(head(args))) &&
        al_truthy(xaO2SraAllTypP(tail(args), "f64", rhsTenv, mset, ctxinfo)))) {
        return [sym("__xa_raw_f64_struct"), 0n, nlen, args];
      } else {
        return null;
      }
    } else if (al_equal(hn, "__xa_raw_i64_struct")) {
      const nlen = xaListLen(args);
      if (((nlen >= 2n) &&
        (nlen <= 7n) &&
        al_truthy(xaO2SraTagConstP(head(args))) &&
        al_truthy(xaO2SraAllTypP(tail(args), 1n, rhsTenv, mset, ctxinfo)))) {
        return [sym("__xa_raw_i64_struct"), 0n, nlen, args];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate. */
function xaO2SraValidReadP(kind, minidx, n, elemsOrCnt, hn, args, argc) {
  if (al_eq(kind, sym("cons"))) {
    return (
      al_equal(argc, 1n) &&
      (
        al_equal(hn, "car") ||
        (
          al_equal(hn, "cdr") ||
          (al_equal(hn, "pairp") || (al_equal(hn, "null") || al_equal(hn, "not")))
        )
      )
    );
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "vecp") || al_equal(hn, "null") || al_equal(hn, "not")))) {
    return true;
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "vec-len") || al_equal(hn, "len")))) {
    return true;
  } else if ((al_equal(argc, 2n) && (al_equal(hn, "vec-ref") || al_equal(hn, "at")))) {
    const ci = nth(1n, args);
    return (numberp(ci) && (al_bool((ci >= minidx)) && al_bool((ci < elemsOrCnt))));
  } else {
    return (
      al_equal(argc, 2n)
        ? (
          ((al_eq(kind, sym("__xa_raw_f64_struct")) && al_equal(hn, "__xa_raw_f64_ref")) ||
            (al_eq(kind, sym("__xa_raw_i64_struct")) && al_equal(hn, "__xa_raw_i64_ref")))
            ? (() => {
              const ci = nth(1n, args);
              return (numberp(ci) && (al_bool((ci >= 1n)) && al_bool((ci < elemsOrCnt))));
            })()
            : null
        )
        : null
    );
  }
}

/** Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack. */
function xaO2SraPushCheck(es, imm, op, inLam, stk) {
  if ((es === null)) {
    return stk;
  } else {
    return xaO2SraPushCheck(tail(es), imm, op, inLam, cons([head(es), imm, op, inLam], stk));
  }
}

/** Queues all `cond` test and body expressions onto the SRA non-escape check stack. */
function xaO2SraPushCondChk(cls, imm, op, inLam, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2SraPushCondChk(tail(cls), imm, op, inLam, xaO2SraPushCheck(cl, imm, op, inLam, stk));
    } else {
      return xaO2SraPushCondChk(tail(cls), imm, op, inLam, stk);
    }
  }
}

/** Queues all `case` clause bodies onto the SRA non-escape check stack. */
function xaO2SraPushCaseChk(cls, imm, op, inLam, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2SraPushCaseChk(tail(cls), imm, op, inLam, xaO2SraPushCheck(tail(cl), imm, op, inLam, stk));
    } else {
      return xaO2SraPushCaseChk(tail(cls), imm, op, inLam, stk);
    }
  }
}

/** Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking. */
function xaO2SraLetstarChk(bnds, body, imm, op, inLam, stk) {
  if ((bnds === null)) {
    return cons(true, xaO2SraPushCheck(body, imm, op, inLam, stk));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (pairp(tail(b0)) === null))) {
      return null;
    } else {
      const bnm = al_str(head(b0));
      const nimm = xaAvlPut(bnm, true, imm);
      const nop = xaAvlPut(bnm, true, op);
      return xaO2SraLetstarChk(tail(bnds), body, nimm, nop, inLam, cons([nth(1n, b0), imm, op, inLam], stk));
    }
  }
}

/**
 * Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
 * predicates, or `if` truthiness.
 */
function xaO2SraCheckLoop(stk, vname, kind, minidx, nlen) {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const imm = nth(1n, it);
    const op = nth(2n, it);
    const inLam = nth(3n, it);
    if (symbolp(expr)) {
      if ((al_equal(al_str(expr), vname) && (xaSbHasP(vname, imm) === null))) {
        return null;
      } else {
        return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2SraCheckLoop(xaO2SraPushCheck(expr, imm, op, inLam, rem), vname, kind, minidx, nlen);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen);
        } else if ((al_equal(hn, vname) && (xaSbHasP(vname, imm) === null))) {
          return null;
        } else if (al_equal(hn, "lambda")) {
          if (((pairp(args) === null) || (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else {
            const nimm = xaSymSetAddList(head(args), imm);
            const nop = xaSymSetAddList(head(args), op);
            return xaO2SraCheckLoop(xaO2SraPushCheck(tail(args), nimm, nop, true, rem), vname, kind, minidx, nlen);
          }
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (xaO2ScLetBndsOkP(head(args)) === null))) {
            return null;
          } else {
            const bnds = head(args);
            const bnames = xaO2LetBndNames(bnds, null);
            const nimm = xaSymSetAddList(bnames, imm);
            const nop = xaSymSetAddList(bnames, op);
            const s1 = xaO2SraPushCheck(tail(args), nimm, nop, inLam, rem);
            return xaO2SraCheckLoop(xaO2SraPushCheck(xaO2CollectRhss(bnds, null), imm, op, inLam, s1), vname, kind, minidx, nlen);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const lr = xaO2SraLetstarChk(head(args), tail(args), imm, op, inLam, rem);
            if ((lr === null)) {
              return null;
            } else {
              return xaO2SraCheckLoop(tail(lr), vname, kind, minidx, nlen);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (pairp(tail(tail(args))) === null) ||
            (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else {
            const nimm = xaSymSetAddList(head(args), imm);
            const nop = xaSymSetAddList(head(args), op);
            const s1 = xaO2SraPushCheck(tail(tail(args)), nimm, nop, inLam, rem);
            return xaO2SraCheckLoop(cons([nth(1n, args), imm, op, inLam], s1), vname, kind, minidx, nlen);
          }
        } else if (al_equal(hn, "cond")) {
          return xaO2SraCheckLoop(xaO2SraPushCondChk(args, imm, op, inLam, rem), vname, kind, minidx, nlen);
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            return xaO2SraCheckLoop(cons([head(args), imm, op, inLam], xaO2SraPushCaseChk(tail(args), imm, op, inLam, rem)), vname, kind, minidx, nlen);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else if ((al_equal(al_str(head(args)), vname) && (xaSbHasP(vname, imm) === null))) {
            return null;
          } else {
            return xaO2SraCheckLoop(xaO2SraPushCheck(tail(args), imm, op, inLam, rem), vname, kind, minidx, nlen);
          }
        } else {
          const argc = xaListLen(args);
          if (((inLam === null) &&
            (xaSbHasP(vname, imm) === null) &&
            al_equal(hn, "if") &&
            (al_equal(argc, 2n) || al_equal(argc, 3n)) &&
            al_truthy(xaO2IsVarP(head(args), vname)))) {
            return xaO2SraCheckLoop(xaO2SraPushCheck(tail(args), imm, op, inLam, rem), vname, kind, minidx, nlen);
          } else if (((inLam === null) &&
            (xaSbHasP(vname, imm) === null) &&
            (xaO2ShadowedP(hn, op) === null) &&
            pairp(args) &&
            al_truthy(xaO2IsVarP(head(args), vname)) &&
            al_truthy(xaO2SraValidReadP(kind, minidx, nlen, nlen, hn, args, argc)))) {
            return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen);
          } else {
            return xaO2SraCheckLoop(xaO2SraPushCheck(args, imm, op, inLam, rem), vname, kind, minidx, nlen);
          }
        }
      }
    }
  }
}

/**
 * Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
 * temp or constant.
 */
function xaO2SraReplVal(hn, args, kind, nlen, syms) {
  if (al_eq(kind, sym("cons"))) {
    if (al_equal(hn, "car")) {
      return nth(0n, syms);
    } else if (al_equal(hn, "cdr")) {
      return nth(1n, syms);
    } else if (al_equal(hn, "pairp")) {
      return [sym("quote"), true];
    } else {
      return null;
    }
  } else if (al_equal(hn, "vecp")) {
    return [sym("quote"), true];
  } else if ((al_equal(hn, "null") || al_equal(hn, "not"))) {
    return null;
  } else if ((al_equal(hn, "vec-len") || al_equal(hn, "len"))) {
    return nlen;
  } else {
    return nth(nth(1n, args), syms);
  }
}

/** Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants. */
function xaO2SraRwList(xs, imm, op, kstk, vname, kind, minidx, nlen, syms) {
  if ((xs === null)) {
    return xaO2SraRwCont(null, kstk, vname, kind, minidx, nlen, syms);
  } else {
    return xaO2SraRwEval(head(xs), imm, op, cons([0n, null, tail(xs), imm, op], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA rewriter processing `case` clause bodies. */
function xaO2SraRwClauses(cls, imm, op, kstk, vname, kind, minidx, nlen, syms) {
  if ((cls === null)) {
    return xaO2SraRwCont(null, kstk, vname, kind, minidx, nlen, syms);
  } else {
    const cl0 = head(cls);
    return xaO2SraRwList(tail(cl0), imm, op, cons([4n, null, tail(cls), head(cl0), imm, op], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body. */
function xaO2SraRwLetstar(bnds, body, imm, op, kstk, vname, kind, minidx, nlen, syms) {
  if ((bnds === null)) {
    return xaO2SraRwList(body, imm, op, cons([1n, [sym("let*"), null]], kstk), vname, kind, minidx, nlen, syms);
  } else {
    const b0 = head(bnds);
    return xaO2SraRwEval(nth(1n, b0), imm, op, cons([2n, sym("let*"), null, tail(bnds), body, head(b0), imm, op, true], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`. */
function xaO2SraRwEval(expr, imm, op, kstk, vname, kind, minidx, nlen, syms) {
  if ((pairp(expr) === null)) {
    return xaO2SraRwCont(expr, kstk, vname, kind, minidx, nlen, syms);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2SraRwList(expr, imm, op, kstk, vname, kind, minidx, nlen, syms);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaO2SraRwCont(expr, kstk, vname, kind, minidx, nlen, syms);
      } else {
        const argc = xaListLen(args);
        if (((xaSbHasP(vname, imm) === null) &&
          (xaO2ShadowedP(hn, op) === null) &&
          pairp(args) &&
          al_truthy(xaO2IsVarP(head(args), vname)) &&
          al_truthy(xaO2SraValidReadP(kind, minidx, nlen, nlen, hn, args, argc)))) {
          return xaO2SraRwCont(xaO2SraReplVal(hn, args, kind, nlen, syms), kstk, vname, kind, minidx, nlen, syms);
        } else if (((xaSbHasP(vname, imm) === null) &&
          al_equal(hn, "if") &&
          (al_equal(argc, 2n) || al_equal(argc, 3n)) &&
          al_truthy(xaO2IsVarP(head(args), vname)))) {
          return xaO2SraRwList(tail(args), imm, op, cons([1n, [sym("if"), [sym("quote"), true]]], kstk), vname, kind, minidx, nlen, syms);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          if ((bnds === null)) {
            return xaO2SraRwList(tail(args), imm, op, cons([1n, [hd, null]], kstk), vname, kind, minidx, nlen, syms);
          } else {
            const b0 = head(bnds);
            return xaO2SraRwEval(nth(1n, b0), imm, op, cons([2n, hd, null, tail(bnds), tail(args), head(b0), imm, op, null], kstk), vname, kind, minidx, nlen, syms);
          }
        } else if (al_equal(hn, "let*")) {
          return xaO2SraRwLetstar(head(args), tail(args), imm, op, kstk, vname, kind, minidx, nlen, syms);
        } else if (al_equal(hn, "cond")) {
          if ((args === null)) {
            return xaO2SraRwCont([hd], kstk, vname, kind, minidx, nlen, syms);
          } else {
            return xaO2SraRwList(head(args), imm, op, cons([3n, null, tail(args), imm, op], cons([1n, [hd]], kstk)), vname, kind, minidx, nlen, syms);
          }
        } else if (al_equal(hn, "case")) {
          return xaO2SraRwEval(head(args), imm, op, cons([5n, hd, tail(args), imm, op], kstk), vname, kind, minidx, nlen, syms);
        } else if (al_equal(hn, "mv-let")) {
          const vars = head(args);
          const nimm = xaSymSetAddList(vars, imm);
          const nop = xaSymSetAddList(vars, op);
          return xaO2SraRwEval(nth(1n, args), imm, op, cons([8n, vars, tail(tail(args)), nimm, nop], kstk), vname, kind, minidx, nlen, syms);
        } else if (al_equal(hn, "lambda")) {
          const nimm = xaSymSetAddList(head(args), imm);
          const nop = xaSymSetAddList(head(args), op);
          return xaO2SraRwList(tail(args), nimm, nop, cons([1n, [hd, head(args)]], kstk), vname, kind, minidx, nlen, syms);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaO2SraRwList(tail(args), imm, op, cons([1n, [hd, head(args)]], kstk), vname, kind, minidx, nlen, syms);
        } else {
          return xaO2SraRwList(args, imm, op, cons([1n, [hd]], kstk), vname, kind, minidx, nlen, syms);
        }
      }
    }
  }
}

/** Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement. */
function xaO2SraRwCont(val, kstk, vname, kind, minidx, nlen, syms) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const fk = head(fr);
    if (al_equal(fk, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        return xaO2SraRwEval(head(todo), nth(3n, fr), nth(4n, fr), cons([0n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem), vname, kind, minidx, nlen, syms);
      }
    } else if (al_equal(fk, 1n)) {
      return xaO2SraRwCont(xaAppendFast(nth(1n, fr), val), rem, vname, kind, minidx, nlen, syms);
    } else if (al_equal(fk, 2n)) {
      const hd = nth(1n, fr);
      const vsym = nth(5n, fr);
      const ndone = cons([vsym, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const cimm = nth(6n, fr);
      const cop = nth(7n, fr);
      const isstar = nth(8n, fr);
      const bnm = al_str(xaMacBndVar([vsym, null]));
      const nimm = (al_truthy(isstar) ? xaAvlPut(bnm, true, cimm) : cimm);
      const nop = (al_truthy(isstar) ? xaAvlPut(bnm, true, cop) : cop);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const bnames = xaO2LetBndNames(rbnds, null);
        const fimm = (al_truthy(isstar) ? nimm : xaSymSetAddList(bnames, cimm));
        const fop = (al_truthy(isstar) ? nop : xaSymSetAddList(bnames, cop));
        return xaO2SraRwList(body, fimm, fop, cons([1n, [hd, rbnds]], rem), vname, kind, minidx, nlen, syms);
      } else {
        const bn = head(btodo);
        return xaO2SraRwEval(nth(1n, bn), nimm, nop, cons([2n, hd, ndone, tail(btodo), body, head(bn), nimm, nop, isstar], rem), vname, kind, minidx, nlen, syms);
      }
    } else if (al_equal(fk, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        return xaO2SraRwList(head(todo), nth(3n, fr), nth(4n, fr), cons([3n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem), vname, kind, minidx, nlen, syms);
      }
    } else if (al_equal(fk, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        const nxt = head(todo);
        return xaO2SraRwList(tail(nxt), nth(4n, fr), nth(5n, fr), cons([4n, ndone, tail(todo), head(nxt), nth(4n, fr), nth(5n, fr)], rem), vname, kind, minidx, nlen, syms);
      }
    } else if (al_equal(fk, 5n)) {
      return xaO2SraRwClauses(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), val]], rem), vname, kind, minidx, nlen, syms);
    } else {
      return xaO2SraRwList(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([1n, [sym("mv-let"), nth(1n, fr), val]], rem), vname, kind, minidx, nlen, syms);
    }
  }
}

/**
 * Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
 * rewrites all reads.
 */
function xaO2TrySra(vname, rhs, scope, allb, kept, mset, globs, rhsShad, bodyShad, rhsTenv, ctxinfo) {
  if ((!(xaSbHasP(vname, mset) === null))) {
    return null;
  } else {
    const sp = xaO2SraRhsSpec(rhs, rhsShad, rhsTenv, mset, ctxinfo);
    if ((sp === null)) {
      return null;
    } else {
      const kind = nth(0n, sp);
      const minidx = nth(1n, sp);
      const nlen = nth(2n, sp);
      const elems = nth(3n, sp);
      if ((xaO2SraCheckLoop(xaO2SraPushCheck(scope, null, bodyShad, null, null), vname, kind, minidx, nlen) === null)) {
        return null;
      } else {
        const used = xaO2SraUsedInit(scope, allb, kept);
        const funs = ((ctxinfo === null) ? null : nth(1n, ctxinfo));
        const mk = xaO2SraMkSyms(elems, 0n, used, bodyShad, funs, globs, null, null);
        const syms = nth(0n, mk);
        const revBnds = nth(1n, mk);
        const rw = xaO2SraRwList(scope, null, bodyShad, null, vname, kind, minidx, nlen, syms);
        return cons(revBnds, rw);
      }
    }
  }
}

/** Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`. */
function xaO2RwStrictFixnumP(expr, sfenv, shad, tenv, mset, ctxinfo) {
  const curfn = nth(0n, ctxinfo);
  const funs = nth(1n, ctxinfo);
  const typtbl = nth(3n, ctxinfo);
  const totalset = xaNthSafe(4n, ctxinfo);
  const globs = xaNthSafe(7n, ctxinfo);
  const ftypes = ((typtbl === null) ? null : head(typtbl));
  const stypes = ((typtbl === null) ? null : head(tail(typtbl)));
  const tstate = [curfn, ftypes, stypes, mset, sym("sound"), funs];
  return xaO2StrictFixnumP(expr, sfenv, shad, tenv, tstate, totalset, globs);
}

/** Evaluates sound gradual types for each element of a `(vec ...)` constructor expression. */
function xaO2RwElemTypesLoop(xs, tenv, mset, ctxinfo, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaO2RwElemTypesLoop(tail(xs), tenv, mset, ctxinfo, cons(xaO2RwInferTyp(head(xs), tenv, mset, ctxinfo), acc));
  }
}

/** Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil. */
function xaO2RwVecElemTypes(rhs, shad, tenv, mset, ctxinfo) {
  if ((pairp(rhs) &&
    symbolp(head(rhs)) &&
    al_equal(al_str(head(rhs)), "vec") &&
    (xaO2ShadowedP("vec", shad) === null) &&
    pairp(tail(rhs)))) {
    return xaO2RwElemTypesLoop(tail(rhs), tenv, mset, ctxinfo, null);
  } else {
    return null;
  }
}

/** Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings. */
function xaO2RwBindLetCvenv(rbnds, allb, oshad, otenv, ocv, mset, ctxinfo, acc) {
  if ((rbnds === null)) {
    return acc;
  } else {
    const b = head(rbnds);
    const bnm = al_str(xaMacBndVar(b));
    const cv = (
      ((!(xaSbHasP(bnm, mset) === null)) || (xaO2BceCountBnd(allb, bnm, 0n) > 1n))
        ? null
        : xaO2RwVecElemTypes(nth(1n, b), oshad, otenv, mset, ctxinfo)
    );
    return xaO2RwBindLetCvenv(tail(rbnds), allb, oshad, otenv, ocv, mset, ctxinfo, xaAvlPut(bnm, cv, acc));
  }
}

/** Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs. */
function xaO2RwBindLetTenv(rbnds, otenv, mset, ctxinfo, acc) {
  if ((rbnds === null)) {
    return acc;
  } else {
    const b = head(rbnds);
    const bnm = al_str(xaMacBndVar(b));
    const bt = ((!(xaSbHasP(bnm, mset) === null)) ? 0n : xaO2RwInferTyp(nth(1n, b), otenv, mset, ctxinfo));
    return xaO2RwBindLetTenv(tail(rbnds), otenv, mset, ctxinfo, xaAvlPut(bnm, bt, acc));
  }
}

/** Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings. */
function xaO2RwBindLetSfenv(rbnds, allb, oshad, otenv, osf, mset, ctxinfo, acc) {
  if ((rbnds === null)) {
    return acc;
  } else {
    const b = head(rbnds);
    const bnm = al_str(xaMacBndVar(b));
    const ok = (
      ((!(xaSbHasP(bnm, mset) === null)) || (xaO2BceCountBnd(allb, bnm, 0n) > 1n))
        ? null
        : xaO2RwStrictFixnumP(nth(1n, b), osf, oshad, otenv, mset, ctxinfo)
    );
    return xaO2RwBindLetSfenv(tail(rbnds), allb, oshad, otenv, osf, mset, ctxinfo, xaAvlPut(bnm, (al_truthy(ok) ? true : null), acc));
  }
}

/**
 * Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
 * per binding.
 */
function xaO2SimplifyLetLoop(bnds, allb, idx, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept) {
  if ((bnds === null)) {
    const rk = reverse(kept);
    if ((rk === null)) {
      return xaO2WrapBodyExprs(body);
    } else {
      return cons(sym("let"), cons(rk, body));
    }
  } else {
    const b = head(bnds);
    const vname = al_str(xaMacBndVar(b));
    const rhs = nth(1n, b);
    const keep = (pairp(head(b)) ? true : xaO2LetOtherBindsP(allb, idx, 0n, vname));
    const sra = (
      al_truthy(keep)
        ? null
        : xaO2TrySra(vname, rhs, body, allb, kept, mset, globs, shad, bshad, otenv, ctxinfo)
    );
    if ((!(sra === null))) {
      return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), tail(sra), mset, globs, shad, bshad, otenv, osf, ctxinfo, xaAppendFast(head(sra), kept));
    } else {
      const sl = (
        ((keep === null) && al_truthy(xaO2AllTrapfreePureRhssP(tail(bnds), shad)))
          ? xaO2SliceCallP(rhs)
          : null
      );
      const rw = (
        ((sl === null) ||
          al_truthy(xaO2LetOtherBindsP(allb, idx, 0n, vname)) ||
          al_truthy(xaO2LetOtherBindsP(allb, idx, 0n, xaO2ImmName(nth(0n, sl)))) ||
          al_truthy(xaO2LetOtherBindsP(allb, idx, 0n, xaO2ImmName(nth(1n, sl)))) ||
          al_truthy(xaO2LetOtherBindsP(allb, idx, 0n, xaO2ImmName(nth(2n, sl)))))
          ? null
          : xaO2TrySinkSlice(vname, rhs, body, mset, globs, shad, bshad)
      );
      if ((!(rw === null))) {
        return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), rw, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept);
      } else {
        const cp = (
          (al_truthy(keep) || al_truthy(xaO2UniqSymP(rhs, ctxinfo)))
            ? null
            : xaO2TryCopyPropLet(vname, rhs, allb, idx, body, mset, globs, xaSbHasP("t", shad), shad)
        );
        if ((!(cp === null))) {
          return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), tail(cp), mset, globs, shad, bshad, otenv, osf, ctxinfo, kept);
        } else {
          const cse = (
            al_truthy(keep)
              ? null
              : xaO2TryCseIn(vname, rhs, body, allb, idx, null, shad, otenv, mset, globs, ctxinfo)
          );
          if ((!(cse === null))) {
            return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), cse, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept));
          } else if (((keep === null) &&
            (xaSbHasP(vname, mset) === null) &&
            al_truthy(xaO2TfPureInP(rhs, shad, otenv, osf, mset, ctxinfo)) &&
            (xaExprsUseVarP(body, vname) === null))) {
            return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept);
          } else {
            return xaO2SimplifyLetLoop(tail(bnds), allb, (idx + 1n), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept));
          }
        }
      }
    }
  }
}

/** Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE. */
function xaO2SimplifyLetstarLoop(rbnds, renvs, curbody, kept, mset, globs, ctxinfo) {
  if ((rbnds === null)) {
    if ((kept === null)) {
      return xaO2WrapBodyExprs(curbody);
    } else {
      return cons(sym("let*"), cons(kept, curbody));
    }
  } else {
    const b = head(rbnds);
    const env = head(renvs);
    const vname = al_str(xaMacBndVar(b));
    const rhs = nth(1n, b);
    const scope = ((kept === null) ? curbody : [cons(sym("let*"), cons(kept, curbody))]);
    const shad = nth(0n, env);
    const rhsTenv = nth(1n, env);
    const rhsSfenv = nth(2n, env);
    const sra = (
      pairp(head(b))
        ? null
        : xaO2TrySra(vname, rhs, scope, rbnds, kept, mset, globs, shad, shad, rhsTenv, ctxinfo)
    );
    if ((!(sra === null))) {
      return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), tail(sra), reverse(head(sra)), mset, globs, ctxinfo);
    } else {
      const rw = (pairp(head(b)) ? null : xaO2TrySinkSlice(vname, rhs, scope, mset, globs, shad, shad));
      if ((!(rw === null))) {
        return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), rw, null, mset, globs, ctxinfo);
      } else {
        const cp = (
          (pairp(head(b)) || al_truthy(xaO2UniqSymP(rhs, ctxinfo)))
            ? null
            : xaO2TryCopyPropLetstar(vname, rhs, scope, mset, globs, xaSbHasP("t", shad), shad)
        );
        if ((!(cp === null))) {
          return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), tail(cp), null, mset, globs, ctxinfo);
        } else {
          const cse = (
            pairp(head(b))
              ? null
              : xaO2TryCseIn(vname, rhs, scope, rbnds, 0n, true, shad, rhsTenv, mset, globs, ctxinfo)
          );
          if ((!(cse === null))) {
            if ((kept === null)) {
              return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), cse, [b], mset, globs, ctxinfo);
            } else {
              return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), tail(tail(head(cse))), cons(b, head(tail(head(cse)))), mset, globs, ctxinfo);
            }
          } else if (((pairp(head(b)) === null) &&
            (xaSbHasP(vname, mset) === null) &&
            al_truthy(xaO2TfPureInP(rhs, shad, rhsTenv, rhsSfenv, mset, ctxinfo)) &&
            (xaExprsUseVarP(scope, vname) === null))) {
            return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), curbody, kept, mset, globs, ctxinfo);
          } else {
            return xaO2SimplifyLetstarLoop(tail(rbnds), tail(renvs), curbody, cons(b, kept), mset, globs, ctxinfo);
          }
        }
      }
    }
  }
}

/** Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots. */
function xaO2SimplifyLetWith(hd, bnds, rbnds, renvs, body, mset, globs, shad, otenv, osf, ctxinfo) {
  if (al_equal(al_str(hd), "let*")) {
    return xaO2SimplifyLetstarLoop(rbnds, renvs, body, null, mset, globs, ctxinfo);
  } else {
    const bshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
    return xaO2SimplifyLetLoop(bnds, bnds, 0n, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, null);
  }
}

/** Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion. */
function xaO2RwList(xs, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo) {
  if ((xs === null)) {
    return xaO2RwCont(null, kstk, mset, globs, ctxinfo);
  } else {
    return xaO2RwEval(head(xs), shad, tenv, sfenv, cvenv, cons([0n, null, tail(xs), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums. */
function xaO2RwClauses(cls, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo) {
  if ((cls === null)) {
    return xaO2RwCont(null, kstk, mset, globs, ctxinfo);
  } else {
    const cl0 = head(cls);
    return xaO2RwList(tail(cl0), shad, tenv, sfenv, cvenv, cons([4n, null, tail(cls), head(cl0), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`. */
function xaO2RwLet(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo) {
  const bnds = head(args);
  const body = tail(args);
  if ((bnds === null)) {
    return xaO2RwList(body, shad, tenv, sfenv, cvenv, cons([9n, hd, null, shad, tenv, sfenv, null, null], kstk), mset, globs, ctxinfo);
  } else {
    const b0 = head(bnds);
    const isstar = al_eq(hd, sym("let*"));
    return xaO2RwEval(nth(1n, b0), shad, tenv, sfenv, cvenv, cons(
      [
        2n,
        hd,
        null,
        tail(bnds),
        body,
        head(b0),
        shad,
        isstar,
        shad,
        tenv,
        tenv,
        sfenv,
        sfenv,
        cvenv,
        cvenv,
        null
      ],
      kstk
    ), mset, globs, ctxinfo);
  }
}

/** Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form. */
function xaO2RwCond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo) {
  if ((args === null)) {
    return xaO2RwCont([hd], kstk, mset, globs, ctxinfo);
  } else {
    return xaO2RwList(head(args), shad, tenv, sfenv, cvenv, cons([3n, null, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification. */
function xaO2RwEval(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo) {
  if ((pairp(expr) === null)) {
    return xaO2RwCont(expr, kstk, mset, globs, ctxinfo);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaO2RwList(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
    } else {
      switch (hd) {
        case sym("quote"):
        {
          return xaO2RwCont(expr, kstk, mset, globs, ctxinfo);
        }
        case sym("let"):
        case sym("let*"):
        {
          return xaO2RwLet(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
        }
        case sym("cond"):
        {
          return xaO2RwCond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
        }
        case sym("mv-let"):
        {
          return xaO2RwEval(nth(1n, args), shad, tenv, sfenv, cvenv, cons(
            [
              6n,
              head(args),
              tail(tail(args)),
              xaSymSetAddList(head(args), shad),
              xaTypEnvShadow(head(args), tenv),
              xaO2SfenvShadow(head(args), sfenv),
              xaO2SfenvShadow(head(args), cvenv)
            ],
            kstk
          ), mset, globs, ctxinfo);
        }
        case sym("lambda"):
        {
          const nshad = xaSymSetAddList(head(args), shad);
          const ntenv = xaTypEnvShadow(head(args), tenv);
          const nsf = xaO2SfenvShadow(head(args), sfenv);
          const ncv = xaO2SfenvShadow(head(args), cvenv);
          return xaO2RwList(tail(args), nshad, ntenv, nsf, ncv, cons([1n, [hd, head(args)]], kstk), mset, globs, ctxinfo);
        }
        case sym("case"):
        {
          return xaO2RwEval(head(args), shad, tenv, sfenv, cvenv, cons([5n, hd, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
        }
        default:
        {
          const hn = al_str(hd);
          if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
            if (al_equal(hn, "__xa_vec_lit")) {
              return xaO2RwCont(expr, kstk, mset, globs, ctxinfo);
            } else if (al_equal(hn, "__xa_setq")) {
              return xaO2RwList(tail(args), shad, tenv, sfenv, cvenv, cons([1n, [hd, head(args)]], kstk), mset, globs, ctxinfo);
            } else {
              if (((args === null) ||
                ((pairp(head(args)) === null) &&
                  ((tail(args) === null) || ((pairp(nth(1n, args)) === null) && (tail(tail(args)) === null)))))) {
                const c1 = xaO2SimplifyCall(hd, args, shad);
                const exp = (
                  (pairp(c1) && al_eq(head(c1), hd))
                    ? xaO2TryExpandCtorCall(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                    : null
                );
                return xaO2RwCont(((exp === null) ? c1 : tail(exp)), kstk, mset, globs, ctxinfo);
              } else {
                return xaO2RwList(args, shad, tenv, sfenv, cvenv, cons([8n, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo);
              }
            }
          } else if (((args === null) ||
            ((pairp(head(args)) === null) &&
              ((tail(args) === null) || ((pairp(nth(1n, args)) === null) && (tail(tail(args)) === null)))))) {
            const c1 = xaO2SimplifyCall(hd, args, shad);
            const exp = (
              (pairp(c1) && al_eq(head(c1), hd))
                ? xaO2TryExpandCtorCall(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                : null
            );
            return xaO2RwCont(((exp === null) ? c1 : tail(exp)), kstk, mset, globs, ctxinfo);
          } else {
            return xaO2RwList(args, shad, tenv, sfenv, cvenv, cons([8n, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo);
          }
        }
      }
    }
  }
}

/** Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding. */
function xaO2RwCont(val, kstk, mset, globs, ctxinfo) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = al_vec_ref(fr, 0n);
    switch (kind) {
      case 0n:
      {
        const ndone = cons(val, al_vec_ref(fr, 1n));
        const todo = al_vec_ref(fr, 2n);
        if ((todo === null)) {
          return xaO2RwCont(reverse(ndone), rem, mset, globs, ctxinfo);
        } else {
          return xaO2RwEval(head(todo), al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), al_vec_ref(fr, 6n), cons(
            [
              0n,
              ndone,
              tail(todo),
              al_vec_ref(fr, 3n),
              al_vec_ref(fr, 4n),
              al_vec_ref(fr, 5n),
              al_vec_ref(fr, 6n)
            ],
            rem
          ), mset, globs, ctxinfo);
        }
      }
      case 1n:
      {
        return xaO2RwCont(xaAppendFast(al_vec_ref(fr, 1n), val), rem, mset, globs, ctxinfo);
      }
      case 2n:
      {
        const hd = al_vec_ref(fr, 1n);
        const vsym = al_vec_ref(fr, 5n);
        const ndone = cons([vsym, val], al_vec_ref(fr, 2n));
        const btodo = al_vec_ref(fr, 3n);
        const body = al_vec_ref(fr, 4n);
        const cshad = al_vec_ref(fr, 6n);
        const isstar = al_vec_ref(fr, 7n);
        const oshad = al_vec_ref(fr, 8n);
        const ctenv = al_vec_ref(fr, 9n);
        const otenv = al_vec_ref(fr, 10n);
        const csf = al_vec_ref(fr, 11n);
        const osf = al_vec_ref(fr, 12n);
        const ccv = al_vec_ref(fr, 13n);
        const ocv = al_vec_ref(fr, 14n);
        const renvs = al_vec_ref(fr, 15n);
        const nrenvs = (al_truthy(isstar) ? cons([cshad, ctenv, csf], renvs) : renvs);
        const bnm = (al_truthy(isstar) ? al_str(xaMacBndVar([vsym, null])) : null);
        const inm = (al_truthy(isstar) ? al_bool((!(xaSbHasP(bnm, mset) === null))) : null);
        const nshad = (al_truthy(isstar) ? xaAvlPut(bnm, true, cshad) : cshad);
        const ntenv = (
          al_truthy(isstar)
            ? xaAvlPut(bnm, (al_truthy(inm) ? 0n : xaO2RwInferTyp(val, ctenv, mset, ctxinfo)), ctenv)
            : ctenv
        );
        const nsf = (
          al_truthy(isstar)
            ? xaAvlPut(
              bnm,
              (
                ((inm === null) && al_truthy(xaO2RwStrictFixnumP(val, csf, cshad, ctenv, mset, ctxinfo)))
                  ? true
                  : null
              ),
              csf
            )
            : csf
        );
        const ncv = (
          al_truthy(isstar)
            ? xaAvlPut(bnm, (al_truthy(inm) ? null : xaO2RwVecElemTypes(val, cshad, ctenv, mset, ctxinfo)), ccv)
            : ccv
        );
        if ((btodo === null)) {
          const rbnds = (al_truthy(isstar) ? null : reverse(ndone));
          const fshad = (al_truthy(isstar) ? nshad : xaSymSetAddList(xaO2LetBndNames(rbnds, null), cshad));
          const ftenv = (al_truthy(isstar) ? ntenv : xaO2RwBindLetTenv(rbnds, otenv, mset, ctxinfo, otenv));
          const fsf = (
            al_truthy(isstar)
              ? nsf
              : xaO2RwBindLetSfenv(rbnds, rbnds, oshad, otenv, osf, mset, ctxinfo, osf)
          );
          const fcv = (
            al_truthy(isstar)
              ? ncv
              : xaO2RwBindLetCvenv(rbnds, rbnds, oshad, otenv, ocv, mset, ctxinfo, ocv)
          );
          return xaO2RwList(body, fshad, ftenv, fsf, fcv, cons([9n, hd, rbnds, oshad, otenv, osf, ndone, nrenvs], rem), mset, globs, ctxinfo);
        } else {
          const bn = head(btodo);
          return xaO2RwEval(nth(1n, bn), nshad, ntenv, nsf, ncv, cons(
            [
              2n,
              hd,
              ndone,
              tail(btodo),
              body,
              head(bn),
              nshad,
              isstar,
              oshad,
              ntenv,
              otenv,
              nsf,
              osf,
              ncv,
              ocv,
              nrenvs
            ],
            rem
          ), mset, globs, ctxinfo);
        }
      }
      case 3n:
      {
        const ndone = cons(val, al_vec_ref(fr, 1n));
        const todo = al_vec_ref(fr, 2n);
        if ((todo === null)) {
          return xaO2RwCont(cons(sym("cond"), reverse(ndone)), rem, mset, globs, ctxinfo);
        } else {
          return xaO2RwList(head(todo), al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), al_vec_ref(fr, 6n), cons(
            [
              3n,
              ndone,
              tail(todo),
              al_vec_ref(fr, 3n),
              al_vec_ref(fr, 4n),
              al_vec_ref(fr, 5n),
              al_vec_ref(fr, 6n)
            ],
            rem
          ), mset, globs, ctxinfo);
        }
      }
      case 4n:
      {
        const ncl = cons(al_vec_ref(fr, 3n), val);
        const ndone = cons(ncl, al_vec_ref(fr, 1n));
        const todo = al_vec_ref(fr, 2n);
        if ((todo === null)) {
          return xaO2RwCont(reverse(ndone), rem, mset, globs, ctxinfo);
        } else {
          const nxt = head(todo);
          return xaO2RwList(tail(nxt), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), al_vec_ref(fr, 6n), al_vec_ref(fr, 7n), cons(
            [
              4n,
              ndone,
              tail(todo),
              head(nxt),
              al_vec_ref(fr, 4n),
              al_vec_ref(fr, 5n),
              al_vec_ref(fr, 6n),
              al_vec_ref(fr, 7n)
            ],
            rem
          ), mset, globs, ctxinfo);
        }
      }
      case 5n:
      {
        return xaO2RwClauses(al_vec_ref(fr, 2n), al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), al_vec_ref(fr, 6n), cons([10n, al_vec_ref(fr, 1n), val, al_vec_ref(fr, 3n)], rem), mset, globs, ctxinfo);
      }
      case 6n:
      {
        return xaO2RwList(al_vec_ref(fr, 2n), al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), al_vec_ref(fr, 6n), cons([7n, al_vec_ref(fr, 1n), val], rem), mset, globs, ctxinfo);
      }
      case 7n:
      {
        return xaO2RwCont(xaO2SimplifyMvlet(al_vec_ref(fr, 1n), al_vec_ref(fr, 2n), val), rem, mset, globs, ctxinfo);
      }
      case 8n:
      {
        const hd = al_vec_ref(fr, 1n);
        const shad = al_vec_ref(fr, 2n);
        const c1 = xaO2SimplifyCall(hd, val, shad);
        const exp = (
          (pairp(c1) && al_eq(head(c1), hd))
            ? xaO2TryExpandCtorCall(al_str(hd), val, shad, ctxinfo, al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), mset)
            : null
        );
        return xaO2RwCont(((exp === null) ? c1 : tail(exp)), rem, mset, globs, ctxinfo);
      }
      case 9n:
      {
        return xaO2RwCont(xaO2SimplifyLetWith(al_vec_ref(fr, 1n), al_vec_ref(fr, 2n), al_vec_ref(fr, 6n), al_vec_ref(fr, 7n), val, mset, globs, al_vec_ref(fr, 3n), al_vec_ref(fr, 4n), al_vec_ref(fr, 5n), ctxinfo), rem, mset, globs, ctxinfo);
      }
      default:
      {
        return xaO2RwCont(xaO2SimplifyCase(al_vec_ref(fr, 1n), al_vec_ref(fr, 2n), val, al_vec_ref(fr, 3n)), rem, mset, globs, ctxinfo);
      }
    }
  }
}

/** Looks up a symbol's 0-based positional index in a constructor/accessor parameter list. */
function xaO2CtorParamIdx(s, params, idx) {
  if ((params === null)) {
    return null;
  } else if (al_equal(al_str(s), al_str(head(params)))) {
    return idx;
  } else {
    return xaO2CtorParamIdx(s, tail(params), (idx + 1n));
  }
}

/**
 * Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
 * and predicates.
 */
function xaO2CtorSubstEval(expr, params, args, kstk) {
  if (symbolp(expr)) {
    const pi = xaO2CtorParamIdx(expr, params, 0n);
    return xaO2CtorSubstCont(((pi === null) ? expr : nth(pi, args)), kstk, params, args);
  } else if ((pairp(expr) === null)) {
    return xaO2CtorSubstCont(expr, kstk, params, args);
  } else {
    const hd = head(expr);
    if ((symbolp(hd) && (al_equal(al_str(hd), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
      return xaO2CtorSubstCont(expr, kstk, params, args);
    } else {
      return xaO2CtorSubstList(expr, kstk, params, args);
    }
  }
}

/** Explicit-stack list helper substituting constructor parameters across subexpressions. */
function xaO2CtorSubstList(xs, kstk, params, args) {
  if ((xs === null)) {
    return xaO2CtorSubstCont(null, kstk, params, args);
  } else {
    return xaO2CtorSubstEval(head(xs), params, args, cons([null, tail(xs)], kstk));
  }
}

/** Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists. */
function xaO2CtorSubstCont(val, kstk, params, args) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const ndone = cons(val, head(fr));
    const todo = nth(1n, fr);
    if ((todo === null)) {
      return xaO2CtorSubstCont(reverse(ndone), rem, params, args);
    } else {
      return xaO2CtorSubstEval(head(todo), params, args, cons([ndone, tail(todo)], rem));
    }
  }
}

/** Recognizes a 1-arg `(quote sym)` expression (struct tag marker). */
function xaO2QuotedSymP(e) {
  return (
    pairp(e) &&
    (
      symbolp(head(e)) &&
      (
        al_equal(al_str(head(e)), "quote") &&
        (pairp(tail(e)) && (al_bool((tail(tail(e)) === null)) && symbolp(nth(1n, e))))
      )
    )
  );
}

/** Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies. */
function xaO2VarCall1P(e, fnm, pname) {
  return (
    pairp(e)
      ? (
        symbolp(head(e))
          ? (
            al_equal(al_str(head(e)), fnm)
              ? (pairp(tail(e)) ? ((tail(tail(e)) === null) ? xaO2IsVarP(nth(1n, e), pname) : null) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies. */
function xaO2VecRef0P(e, pname) {
  return (
    pairp(e)
      ? (
        symbolp(head(e))
          ? (
            al_equal(al_str(head(e)), "vec-ref")
              ? (
                al_equal(xaListLen(tail(e)), 2n)
                  ? (al_truthy(xaO2IsVarP(nth(1n, e), pname)) ? al_equal(nth(2n, e), 0n) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order. */
function xaO2CtorDirectElemsP(xs, params, idx) {
  if ((xs === null)) {
    return al_bool((params === null));
  } else {
    const x = head(xs);
    if ((al_equal(idx, 0n) && (numberp(x) || al_truthy(xaO2QuotedSymP(x))))) {
      return xaO2CtorDirectElemsP(tail(xs), params, (idx + 1n));
    } else if ((pairp(params) && symbolp(x) && al_equal(al_str(x), al_str(head(params))))) {
      return xaO2CtorDirectElemsP(tail(xs), tail(params), (idx + 1n));
    } else {
      return null;
    }
  }
}

/**
 * Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
 * before inlining.
 */
function xaO2CtorArgMatchP(arg, pt, tenv, mset, curfn, ftypes, stypes, funs) {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else {
    const atyp = xaTypEval(arg, tenv, null, [curfn, ftypes, stypes, mset, sym("sound"), funs]);
    return al_equal(atyp, pt);
  }
}

/** Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check. */
function xaO2CtorArgsOkP(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs) {
  if ((args === null)) {
    return true;
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_truthy(xaO2CtorArgMatchP(head(args), pt, tenv, mset, curfn, ftypes, stypes, funs))) {
      return xaO2CtorArgsOkP(tail(args), rpt, tenv, mset, curfn, ftypes, stypes, funs);
    } else {
      return null;
    }
  }
}

/** Checks that every builtin/special name required by an inlined body is unshadowed at the call site. */
function xaO2CtorAllSymsUnshadP(names, shad) {
  if ((names === null)) {
    return true;
  } else if (al_truthy(xaO2ShadowedP(head(names), shad))) {
    return null;
  } else {
    return xaO2CtorAllSymsUnshadP(tail(names), shad);
  }
}

/** Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion. */
function xaO2CtorSymsUnshadTenvP(names, shad, tenv) {
  if ((names === null)) {
    return true;
  } else if ((al_truthy(xaO2ShadowedP(head(names), shad)) || (!(xaSbHasP(head(names), tenv) === null)))) {
    return null;
  } else {
    return xaO2CtorSymsUnshadTenvP(tail(names), shad, tenv);
  }
}

/** Ensures none of the callee's own parameter names shadow the primitive ops used in its body. */
function xaO2CtorNoParamCollideP(names, params) {
  if ((names === null)) {
    return true;
  } else if ((!(xaO2CtorParamIdx(stringToSymbol(head(names)), params, 0n) === null))) {
    return null;
  } else {
    return xaO2CtorNoParamCollideP(tail(names), params);
  }
}

/** Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site. */
function xaO2CtorBodyHygienicP(b0, params, ops, shad, tenv) {
  const bnd = xaSymSetAddList(params, null);
  const frees = tail(xaFreeVarsLoop([cons(b0, bnd)], shad, null, null));
  return (
    al_truthy(xaO2CtorNoParamCollideP(ops, params))
      ? (
        al_truthy(xaO2CtorSymsUnshadTenvP(ops, shad, tenv))
          ? xaO2CtorSymsUnshadTenvP(frees, shad, tenv)
          : null
      )
      : null
  );
}

/** Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates. */
function xaO2PredTailMatchP(e, pname, numonly) {
  if (((pairp(e) === null) || (symbolp(head(e)) === null) || (!(al_equal(al_str(head(e)), "and"))))) {
    return null;
  } else {
    const ea = tail(e);
    return (
      al_equal(xaListLen(ea), 2n)
        ? (() => {
          const c1 = nth(0n, ea);
          const c2 = nth(1n, ea);
          return (
            pairp(c1)
              ? (
                symbolp(head(c1))
                  ? (
                    al_equal(al_str(head(c1)), "fx=")
                      ? (
                        al_equal(xaListLen(tail(c1)), 2n)
                          ? (
                            al_truthy(xaO2VarCall1P(nth(1n, c1), "vec-len", pname))
                              ? (
                                numberp(nth(2n, c1))
                                  ? (
                                    (nth(2n, c1) >= 1n)
                                      ? (
                                        pairp(c2)
                                          ? (
                                            symbolp(head(c2))
                                              ? (
                                                al_equal(al_str(head(c2)), "eq")
                                                  ? (
                                                    al_equal(xaListLen(tail(c2)), 2n)
                                                      ? (
                                                        al_truthy(xaO2VecRef0P(nth(1n, c2), pname))
                                                          ? (al_truthy(numonly) ? numberp(nth(2n, c2)) : xaO2QuotedSymP(nth(2n, c2)))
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
}

/** Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors. */
function xaO2AdtAccBodyP(b0, pname, shad) {
  if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (!(al_equal(al_str(head(b0)), "if"))))) {
    return null;
  } else {
    const args = tail(b0);
    if (((!(al_equal(xaListLen(args), 3n))) ||
      (xaO2CtorAllSymsUnshadP(["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad) === null))) {
      return null;
    } else {
      const tst = nth(0n, args);
      const thn = nth(1n, args);
      const els = nth(2n, args);
      const eh = ((pairp(els) && symbolp(head(els))) ? al_str(head(els)) : "");
      return (
        pairp(tst)
          ? (
            symbolp(head(tst))
              ? (
                al_equal(al_str(head(tst)), "and")
                  ? (
                    al_equal(xaListLen(tail(tst)), 2n)
                      ? (
                        al_truthy(xaO2VarCall1P(nth(1n, tst), "vecp", pname))
                          ? (
                            al_truthy(xaO2PredTailMatchP(nth(2n, tst), pname, true))
                              ? (
                                pairp(thn)
                                  ? (
                                    symbolp(head(thn))
                                      ? (
                                        al_equal(al_str(head(thn)), "vec-ref")
                                          ? (
                                            al_equal(xaListLen(tail(thn)), 2n)
                                              ? (
                                                al_truthy(xaO2IsVarP(nth(1n, thn), pname))
                                                  ? (
                                                    numberp(nth(2n, thn)) &&
                                                    (
                                                      al_bool((nth(2n, thn) >= 1n)) &&
                                                      (
                                                        (
                                                          al_equal(eh, "__xa_b_error") ||
                                                          (al_equal(eh, "error") && al_bool((xaO2ShadowedP("error", shad) === null)))
                                                        ) &&
                                                        (
                                                          al_equal(xaListLen(tail(els)), 1n) &&
                                                          (
                                                            stringp(nth(1n, els)) &&
                                                            (
                                                              al_bool((al_len(nth(1n, els)) >= 27n)) &&
                                                              al_equal(al_sub((nth(1n, els)), 0n, 27n), "ADT accessor tag mismatch: ")
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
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
  }
}

/** Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining. */
function xaO2PredBodyP(b0, pname, shad) {
  if (((pairp(b0) === null) || (symbolp(head(b0)) === null))) {
    return null;
  } else {
    const hn = al_str(head(b0));
    if ((al_equal(hn, "__xa_raw_f64_struct_p") || al_equal(hn, "__xa_raw_i64_struct_p"))) {
      return (
        al_equal(xaListLen(tail(b0)), 3n)
          ? (
            al_truthy(xaO2IsVarP(nth(1n, b0), pname))
              ? (numberp(nth(2n, b0)) ? ((nth(2n, b0) >= 1n) ? xaO2QuotedSymP(nth(3n, b0)) : null) : null)
              : null
          )
          : null
      );
    } else if ((xaO2CtorAllSymsUnshadP(["and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad) === null)) {
      return null;
    } else if (al_equal(hn, "and")) {
      return (
        al_equal(xaListLen(tail(b0)), 2n)
          ? (
            al_truthy(al_or(
              xaO2VarCall1P(nth(1n, b0), "__xa_plain_vec_p", pname),
              () => xaO2VarCall1P(nth(1n, b0), "vecp", pname)
            ))
              ? xaO2PredTailMatchP(nth(2n, b0), pname, null)
              : null
          )
          : null
      );
    } else if (al_equal(hn, "if")) {
      return (
        al_equal(xaListLen(tail(b0)), 3n)
          ? (
            al_truthy(xaO2VarCall1P(nth(1n, b0), "vecp", pname))
              ? (
                (nth(3n, b0) === null)
                  ? (() => {
                    const sub = nth(2n, b0);
                    return (
                      pairp(sub)
                        ? (
                          symbolp(head(sub))
                            ? (
                              al_equal(al_str(head(sub)), "if")
                                ? (
                                  al_equal(xaListLen(tail(sub)), 3n)
                                    ? (
                                      (nth(3n, sub) === null)
                                        ? (() => {
                                          const c1 = nth(1n, sub);
                                          const c2 = nth(2n, sub);
                                          return (
                                            pairp(c1)
                                              ? (
                                                symbolp(head(c1))
                                                  ? (
                                                    al_equal(al_str(head(c1)), "fx=")
                                                      ? (
                                                        al_equal(xaListLen(tail(c1)), 2n)
                                                          ? (
                                                            al_truthy(xaO2VarCall1P(nth(1n, c1), "vec-len", pname))
                                                              ? (
                                                                numberp(nth(2n, c1))
                                                                  ? (
                                                                    (nth(2n, c1) >= 1n)
                                                                      ? (
                                                                        pairp(c2)
                                                                          ? (
                                                                            symbolp(head(c2))
                                                                              ? (
                                                                                al_equal(al_str(head(c2)), "eq")
                                                                                  ? (
                                                                                    al_equal(xaListLen(tail(c2)), 2n)
                                                                                      ? (al_truthy(xaO2VecRef0P(nth(1n, c2), pname)) ? numberp(nth(2n, c2)) : null)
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
                                                      )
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
                                )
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
          )
          : null
      );
    } else {
      return null;
    }
  }
}

/**
 * Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
 * without side effects.
 */
function xaO2CtorLocalImmutSymP(a, tenv, mset) {
  return (
    symbolp(a) &&
    (
      al_bool((!(xaSbHasP(al_str(a), tenv) === null))) &&
      al_bool((xaSbHasP(al_str(a), mset) === null))
    )
  );
}

/**
 * Confirms an expanded constructor/accessor expression statically preserves its declared return type
 * under sound type evaluation (never trusting unchecked boxed-struct fields).
 */
function xaO2CtorRetOkP(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs) {
  if (((rtype === null) || al_equal(rtype, 0n) || al_equal(rtype, "bool"))) {
    return true;
  } else if (al_equal(bh, "vec-ref")) {
    return null;
  } else if ((al_equal(bh, "__xa_raw_i64_ref") && al_equal(rtype, 1n))) {
    return xaTypStypesHasRi64RefP(hn, [b0], stypes);
  } else {
    const cenv = xaTypEnvBindParams(params, ptypes, null);
    return al_equal(xaTypEval(b0, cenv, null, [hn, ftypes, stypes, null, sym("sound"), funs]), rtype);
  }
}

/**
 * Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
 * `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
 */
function xaO2CtorFieldProvenP(arg, idx, rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs) {
  if (((rtype === null) || al_equal(rtype, 0n) || al_equal(rtype, "bool"))) {
    return true;
  } else if (symbolp(arg)) {
    if ((!(xaSbHasP(al_str(arg), mset) === null))) {
      return null;
    } else {
      const ets = xaSbGetVal(al_str(arg), cvenv);
      return (
        al_bool((!(ets === null))) &&
        (al_bool((idx >= 0n)) && (al_bool((idx < xaListLen(ets))) && al_equal(nth(idx, ets), rtype)))
      );
    }
  } else if ((pairp(arg) &&
    symbolp(head(arg)) &&
    al_equal(al_str(head(arg)), "vec") &&
    (xaO2ShadowedP("vec", shad) === null))) {
    const elems = tail(arg);
    return (
      al_bool((idx >= 0n)) &&
      (
        al_bool((idx < xaListLen(elems))) &&
        al_equal(xaTypEval(nth(idx, elems), tenv, null, [curfn, ftypes, stypes, mset, sym("sound"), funs]), rtype)
      )
    );
  } else {
    return null;
  }
}

/**
 * Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
 * `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
 */
function xaO2TryExpandCtorCall(hn, args, shad, ctxinfo, tenv, cvenv, mset) {
  const curfn = nth(0n, ctxinfo);
  const funs = nth(1n, ctxinfo);
  const tfn = nth(2n, ctxinfo);
  const typtbl = nth(3n, ctxinfo);
  if (((typtbl === null) ||
    al_equal(hn, curfn) ||
    (!(xaO2ShadowedP(hn, shad) === null)) ||
    (!(xaBuiltinInfo(hn) === null)) ||
    al_truthy(xaTraceMatchesP(tfn, hn)))) {
    return null;
  } else {
    const frec = xaSbGetVal(hn, funs);
    if ((frec === null)) {
      return null;
    } else {
      const arity = nth(1n, frec);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      if (((body === null) || (!(tail(body) === null)) || (!(al_equal(xaListLen(args), arity))))) {
        return null;
      } else {
        const b0 = head(body);
        if (((pairp(b0) === null) || (symbolp(head(b0)) === null))) {
          return null;
        } else {
          const bh = al_str(head(b0));
          const ftypes = head(typtbl);
          const stypes = head(tail(typtbl));
          const fthit = xaSbGetVal(hn, ftypes);
          const ptypes = ((fthit === null) ? null : head(fthit));
          const rtype = ((fthit === null) ? 0n : tail(fthit));
          if (((al_equal(bh, "vec") ||
              al_equal(bh, "__xa_raw_f64_struct") ||
              (al_equal(bh, "__xa_raw_i64_struct") && al_truthy(xaTypStypesHasRi64CtorP(hn, body, stypes)))) &&
            (!(fthit === null)) &&
            al_equal(xaListLen(ptypes), arity) &&
            al_truthy(xaO2CtorDirectElemsP(tail(b0), params, 0n)) &&
            al_truthy(xaO2CtorBodyHygienicP(b0, params, [bh], shad, tenv)) &&
            al_truthy(xaO2CtorArgsOkP(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs)) &&
            al_truthy(xaO2CtorRetOkP(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)))) {
            return cons(sym("expanded"), xaO2CtorSubstEval(b0, params, args, null));
          } else if ((al_equal(arity, 1n) &&
            (!(fthit === null)) &&
            al_equal(xaListLen(ptypes), 1n) &&
            al_truthy(xaO2CtorLocalImmutSymP(head(args), tenv, mset)) &&
            al_truthy(xaO2AdtAccBodyP(b0, al_str(head(params)), shad)) &&
            al_truthy(xaO2CtorBodyHygienicP(b0, params, (
              al_equal(al_str(head(nth(3n, b0))), "__xa_b_error")
                ? ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"]
                : ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"]
            ), shad, tenv)) &&
            al_truthy(xaO2CtorArgMatchP(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) &&
            al_truthy(xaO2CtorFieldProvenP(head(args), nth(2n, nth(2n, b0)), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs)))) {
            return cons(sym("expanded"), xaO2CtorSubstEval(b0, params, args, null));
          } else if ((al_equal(arity, 1n) &&
            (!(fthit === null)) &&
            al_equal(xaListLen(ptypes), 1n) &&
            al_equal(xaListLen(tail(b0)), 2n) &&
            (al_equal(bh, "vec-ref") ||
              al_equal(bh, "__xa_raw_f64_ref") ||
              al_equal(bh, "__xa_raw_i64_ref")) &&
            al_truthy(xaO2IsVarP(nth(1n, b0), al_str(head(params)))) &&
            numberp(nth(2n, b0)) &&
            (nth(2n, b0) >= 1n) &&
            al_truthy(xaO2CtorBodyHygienicP(b0, params, [bh], shad, tenv)) &&
            al_truthy(xaO2CtorArgMatchP(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) &&
            (al_truthy(xaO2CtorRetOkP(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)) ||
              (al_equal(bh, "vec-ref") &&
                al_truthy(xaO2CtorFieldProvenP(head(args), nth(2n, b0), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs)))))) {
            return cons(sym("expanded"), [head(b0), head(args), nth(2n, b0)]);
          } else if ((al_equal(arity, 1n) &&
            ((fthit === null) || al_equal(xaListLen(ptypes), 1n)) &&
            al_truthy(xaO2CtorLocalImmutSymP(head(args), tenv, mset)) &&
            al_truthy(xaO2PredBodyP(b0, al_str(head(params)), shad)) &&
            al_truthy(xaO2CtorBodyHygienicP(b0, params, [
              "and",
              "if",
              "vecp",
              "__xa_plain_vec_p",
              "__xa_raw_f64_struct_p",
              "__xa_raw_i64_struct_p",
              "fx=",
              "vec-len",
              "eq",
              "vec-ref"
            ], shad, tenv)) &&
            al_truthy(xaO2CtorArgMatchP(head(args), ((ptypes === null) ? 0n : head(ptypes)), tenv, mset, curfn, ftypes, stypes, funs)))) {
            return cons(sym("expanded"), xaO2CtorSubstEval(b0, params, args, null));
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`. */
function xaO2RwFixptPseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, iter, chg) {
  const nshad = xaO2BshadLoop(body, pseed);
  const nbody = xaO2RwList(body, nshad, tenv0, sfenv0, null, null, mset, globs, ctxinfo);
  if (al_truthy(xaAstEqualP(nbody, body))) {
    return cons(nbody, chg);
  } else if ((iter >= 4n)) {
    return cons(nbody, true);
  } else {
    return xaO2RwFixptPseed(nbody, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, (iter + 1n), true);
  }
}

/** Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`. */
function xaO2RwDefunsLoopMres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mresTbl, chg, utbl) {
  if ((names === null)) {
    return [funs, chg, mresTbl];
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const ft0 = ((typtbl === null) ? null : head(typtbl));
    const fhit = xaSbGetVal(fn, ft0);
    const ptypes = ((fhit === null) ? null : head(fhit));
    const mhit = xaSbGetVal(fn, mresTbl);
    const mres = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
    const mset = nth(2n, mres);
    const allowbig = xaO2RawI64CtorBodyP(fn, body, typtbl);
    const tenv0 = xaTypEnvBindParams(params, ptypes, null);
    const sfenv0 = xaO2SfenvInitParams(params, ptypes, allowbig, mset, null);
    const ctxinfo = [
      fn,
      funs,
      tfn,
      typtbl,
      totaltbl0,
      noalloc0,
      fncaps,
      globs,
      hasraw,
      retcnts,
      xaO2FnUniqNames(fn, params, body, utbl)
    ];
    const pseed = xaO2BshadNames(params, xaSymSetAddList(params, fseed));
    const rw = xaO2RwFixptPseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, 0n, null);
    const nbody = head(rw);
    const fchg = tail(rw);
    const nfuns = (al_truthy(fchg) ? xaSbPut(fn, [nth(0n, frec), nth(1n, frec), params, nbody], funs) : funs);
    const nmres = (al_truthy(fchg) ? xaSbPut(fn, xaAnalyzeFnBodyWith(params, nbody), mresTbl) : mresTbl);
    return xaO2RwDefunsLoopMres(tail(names), nfuns, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, nmres, (al_truthy(chg) ? chg : fchg), utbl);
  }
}

/** Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal. */
function xaO2IsCdrOfP(expr, vname) {
  return (
    pairp(expr)
      ? (
        symbolp(head(expr))
          ? (
            al_equal(al_str(head(expr)), "cdr")
              ? (al_equal(xaListLen(tail(expr)), 1n) ? xaO2IsVarP(nth(1n, expr), vname) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression. */
function xaO2LinPushSeq(xs, tail_2, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), tail_2, active, shad], stk);
  } else {
    return xaO2LinPushSeq(tail(xs), tail_2, active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Pushes non-tail expressions onto the FBIP linear-spine verifier stack. */
function xaO2LinPushAllNontail(xs, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2LinPushAllNontail(tail(xs), active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack. */
function xaO2LinPushCond(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else if ((tail(cl) === null)) {
      return xaO2LinPushCond(tail(cls), tail_2, active, shad, cons([head(cl), null, active, shad], stk));
    } else {
      return xaO2LinPushCond(tail(cls), tail_2, active, shad, cons([head(cl), null, active, shad], xaO2LinPushSeq(tail(cl), tail_2, active, shad, stk)));
    }
  }
}

/** Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack. */
function xaO2LinPushCase(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2LinPushCase(tail(cls), tail_2, active, shad, xaO2LinPushSeq(tail(cl), tail_2, active, shad, stk));
    }
  }
}

/** Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`. */
function xaO2LinFindCdrAlias(bnds, active, shad, idx) {
  if (((bnds === null) || (!(xaSbHasP("cdr", shad) === null)))) {
    return null;
  } else {
    const b = head(bnds);
    if (al_truthy(xaO2IsCdrOfP(nth(1n, b), active))) {
      return cons(idx, al_str(xaMacBndVar(b)));
    } else {
      return xaO2LinFindCdrAlias(tail(bnds), active, shad, (idx + 1n));
    }
  }
}

/** Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking. */
function xaO2LinOtherRhss(bnds, skip, idx, acc) {
  if ((bnds === null)) {
    return reverse(acc);
  } else if (al_equal(idx, skip)) {
    return xaO2LinOtherRhss(tail(bnds), skip, (idx + 1n), acc);
  } else {
    return xaO2LinOtherRhss(tail(bnds), skip, (idx + 1n), cons(nth(1n, head(bnds)), acc));
  }
}

/** FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward. */
function xaO2LinLet(args, tail_2, active, shad, rem) {
  if (((pairp(args) === null) ||
    (pairp(tail(args)) === null) ||
    (xaO2ScLetBndsOkP(head(args)) === null))) {
    return null;
  } else {
    const bnds = head(args);
    const lbody = tail(args);
    const nshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
    const ahit = (al_truthy(active) ? xaO2LinFindCdrAlias(bnds, active, shad, 0n) : null);
    if ((ahit === null)) {
      const isshad = (al_truthy(active) ? xaO2BndNamesHasP(bnds, active) : null);
      const nact = (al_truthy(isshad) ? null : active);
      const s1 = xaO2LinPushSeq(lbody, tail_2, nact, nshad, rem);
      return cons(true, xaO2LinPushAllNontail(xaO2CollectRhss(bnds, null), active, shad, s1));
    } else {
      const aidx = head(ahit);
      const aname = tail(ahit);
      if (al_truthy(xaO2LetOtherBindsP(bnds, aidx, 0n, aname))) {
        return null;
      } else if (((!(al_equal(aname, active))) && al_truthy(xaExprsUseVarP(lbody, active)))) {
        return null;
      } else {
        const orhs = xaO2LinOtherRhss(bnds, aidx, 0n, null);
        const s1 = xaO2LinPushSeq(lbody, tail_2, aname, nshad, rem);
        return cons(true, xaO2LinPushAllNontail(orhs, active, shad, s1));
      }
    }
  }
}

/** FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing. */
function xaO2LinLetstar(args, tail_2, active, shad, rem) {
  if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
    return null;
  } else {
    const bnds = head(args);
    const lbody = tail(args);
    if ((bnds === null)) {
      return cons(true, xaO2LinPushSeq(lbody, tail_2, active, shad, rem));
    } else {
      const b0 = head(bnds);
      if (((pairp(b0) === null) || (pairp(tail(b0)) === null) || (symbolp(xaMacBndVar(b0)) === null))) {
        return null;
      } else {
        const v0 = al_str(xaMacBndVar(b0));
        const rhs0 = nth(1n, b0);
        const rest = tail(bnds);
        const rscope = ((rest === null) ? lbody : [cons(sym("let*"), cons(rest, lbody))]);
        const nshad = xaAvlPut(v0, true, shad);
        if ((al_truthy(active) && (xaSbHasP("cdr", shad) === null) && al_truthy(xaO2IsCdrOfP(rhs0, active)))) {
          if (((!(al_equal(v0, active))) && al_truthy(xaExprsUseVarP(rscope, active)))) {
            return null;
          } else {
            return cons(true, xaO2LinPushSeq(rscope, tail_2, v0, nshad, rem));
          }
        } else {
          const nact = ((al_truthy(active) && al_equal(v0, active)) ? null : active);
          const s1 = xaO2LinPushSeq(rscope, tail_2, nact, nshad, rem);
          return cons(true, cons([rhs0, null, active, shad], s1));
        }
      }
    }
  }
}

/**
 * Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
 * `(cons e (cdr active))` (`2`).
 */
function xaO2LinSelfArgK(ak, active, shad) {
  if (al_truthy(xaO2IsVarP(ak, active))) {
    return cons(0n, null);
  } else if (((xaSbHasP("cdr", shad) === null) && al_truthy(xaO2IsCdrOfP(ak, active)))) {
    return cons(0n, null);
  } else if ((pairp(ak) &&
    symbolp(head(ak)) &&
    al_equal(al_str(head(ak)), "cons") &&
    (xaSbHasP("cons", shad) === null) &&
    al_equal(xaListLen(tail(ak)), 2n))) {
    const e = nth(1n, ak);
    const tl = nth(2n, ak);
    if (al_truthy(xaO2IsVarP(tl, active))) {
      return cons(1n, e);
    } else if (((xaSbHasP("cdr", shad) === null) && al_truthy(xaO2IsCdrOfP(tl, active)))) {
      return cons(2n, e);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks. */
function xaO2LinPushOtherArgs(args, idx, k, active, shad, stk) {
  if ((args === null)) {
    return stk;
  } else if (al_equal(idx, k)) {
    return xaO2LinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, stk);
  } else {
    return xaO2LinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, cons([head(args), null, active, shad], stk));
  }
}

/**
 * Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
 * reusable `(cons e (cdr xs))` self-TCO.
 */
function xaO2LinLoop(stk, fname, arity, k, hasReuse) {
  if ((stk === null)) {
    return hasReuse;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const tail_2 = nth(1n, it);
    const active = nth(2n, it);
    const shad = nth(3n, it);
    if (symbolp(expr)) {
      if ((al_truthy(active) && al_equal(al_str(expr), active))) {
        return null;
      } else {
        return xaO2LinLoop(rem, fname, arity, k, hasReuse);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2LinLoop(rem, fname, arity, k, hasReuse);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2LinLoop(xaO2LinPushAllNontail(expr, active, shad, rem), fname, arity, k, hasReuse);
      } else {
        const hn = al_str(hd);
        if ((al_truthy(active) && al_equal(hn, active))) {
          return null;
        } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2LinLoop(rem, fname, arity, k, hasReuse);
        } else if (al_equal(hn, "with-arena")) {
          if ((al_truthy(active) && al_truthy(xaExprsUseVarP(args, active)))) {
            return null;
          } else {
            return xaO2LinLoop(xaO2LinPushAllNontail(args, null, shad, rem), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xaO2LinLoop((pairp(tail(args)) ? cons([nth(1n, args), tail_2, active, shad], rem) : rem), fname, arity, k, hasReuse);
        } else if (al_equal(hn, "if")) {
          return xaO2LinIf(args, tail_2, active, shad, rem, fname, arity, k, hasReuse);
        } else if ((al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn"))) {
          return xaO2LinLoop(xaO2LinPushSeq(args, tail_2, active, shad, rem), fname, arity, k, hasReuse);
        } else if (al_equal(hn, "cond")) {
          const cr = xaO2LinPushCond(args, tail_2, active, shad, rem);
          if ((cr === null)) {
            return null;
          } else {
            return xaO2LinLoop(tail(cr), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const cr = xaO2LinPushCase(tail(args), tail_2, active, shad, cons([head(args), null, active, shad], rem));
            if ((cr === null)) {
              return null;
            } else {
              return xaO2LinLoop(tail(cr), fname, arity, k, hasReuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          const lr = xaO2LinLet(args, tail_2, active, shad, rem);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2LinLoop(tail(lr), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "let*")) {
          const lr = xaO2LinLetstar(args, tail_2, active, shad, rem);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2LinLoop(tail(lr), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (pairp(tail(tail(args))) === null) ||
            (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else {
            const vars = head(args);
            const nact = ((al_truthy(active) && al_truthy(xaEuvSymInListP(vars, active))) ? null : active);
            const nshad = xaSymSetAddList(vars, shad);
            const s1 = xaO2LinPushSeq(tail(tail(args)), tail_2, nact, nshad, rem);
            return xaO2LinLoop(cons([nth(1n, args), null, active, shad], s1), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "lambda")) {
          if (((pairp(args) === null) || (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else if ((al_truthy(active) &&
            (!(al_truthy(xaEuvSymInListP(head(args), active)))) &&
            al_truthy(xaExprsUseVarP(tail(args), active)))) {
            return null;
          } else {
            const nshad = xaSymSetAddList(head(args), shad);
            return xaO2LinLoop(xaO2LinPushAllNontail(tail(args), null, nshad, rem), fname, arity, k, hasReuse);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else if ((al_truthy(active) && al_equal(al_str(head(args)), active))) {
            return null;
          } else {
            return xaO2LinLoop(cons([nth(1n, args), null, active, shad], rem), fname, arity, k, hasReuse);
          }
        } else if ((al_truthy(active) && al_truthy(xaO2LinSafeReadP(hn, args, active, shad)))) {
          return xaO2LinLoop(rem, fname, arity, k, hasReuse);
        } else if ((al_equal(hn, fname) && (xaSbHasP(hn, shad) === null))) {
          if (((tail_2 === null) || (active === null) || (!(al_equal(xaListLen(args), arity))))) {
            return null;
          } else {
            const akres = xaO2LinSelfArgK(nth(k, args), active, shad);
            if ((akres === null)) {
              return null;
            } else {
              const kind = head(akres);
              const nreuse = (al_equal(kind, 2n) ? true : hasReuse);
              const s1 = xaO2LinPushOtherArgs(args, 0n, k, active, shad, rem);
              const s2 = (al_equal(kind, 0n) ? s1 : cons([tail(akres), null, active, shad], s1));
              return xaO2LinLoop(s2, fname, arity, k, nreuse);
            }
          }
        } else {
          return xaO2LinLoop(xaO2LinPushAllNontail(args, active, shad, rem), fname, arity, k, hasReuse);
        }
      }
    }
  }
}

/** FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches. */
function xaO2LinIf(args, tail_2, active, shad, rem, fname, arity, k, hasReuse) {
  const argc = xaListLen(args);
  if (al_equal(argc, 2n)) {
    const s1 = cons([nth(1n, args), tail_2, active, shad], rem);
    return xaO2LinLoop(cons([head(args), null, active, shad], s1), fname, arity, k, hasReuse);
  } else if (al_equal(argc, 3n)) {
    const s1 = cons([nth(2n, args), tail_2, active, shad], rem);
    const s2 = cons([nth(1n, args), tail_2, active, shad], s1);
    return xaO2LinLoop(cons([head(args), null, active, shad], s2), fname, arity, k, hasReuse);
  } else {
    return xaO2LinLoop(xaO2LinPushAllNontail(args, active, shad, rem), fname, arity, k, hasReuse);
  }
}

/** Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable. */
function xaO2LinSafeReadP(hn, args, active, shad) {
  if (((!(xaSbHasP(hn, shad) === null)) || (!(al_equal(xaListLen(args), 1n))))) {
    return null;
  } else {
    const a0 = head(args);
    if (al_equal(hn, "car")) {
      return xaO2IsVarP(a0, active);
    } else if ((al_equal(hn, "null") || al_equal(hn, "pairp"))) {
      return al_or(
        xaO2IsVarP(a0, active),
        () => ((xaSbHasP("cdr", shad) === null) ? xaO2IsCdrOfP(a0, active) : null)
      );
    } else {
      return null;
    }
  }
}

/** Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body. */
function xaO2CheckLinearBody(fname, arity, k, pname, params, body) {
  const shad0 = xaSymSetAddList(params, null);
  return xaO2LinLoop(xaO2LinPushSeq(body, true, pname, shad0, null), fname, arity, k, null);
}

/** Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse. */
function xaO2LinReadsUnshadowedP(bs) {
  return (
    al_bool((xaO2ShadowedP("car", bs) === null)) &&
    (
      al_bool((xaO2ShadowedP("cdr", bs) === null)) &&
      (
        al_bool((xaO2ShadowedP("null", bs) === null)) &&
        al_bool((xaO2ShadowedP("pairp", bs) === null))
      )
    )
  );
}

/** Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters. */
function xaO2LinInitFlags(fname, arity, params, idx, allparams, body, mset, cset, has1, acc, bs) {
  if ((params === null)) {
    if (al_truthy(has1)) {
      return cons(true, reverse(acc));
    } else {
      return null;
    }
  } else {
    const pn = al_str(head(params));
    const ok = (
      (xaSbHasP(pn, mset) === null)
        ? (
          (xaSbHasP(pn, cset) === null)
            ? (
              al_truthy(xaO2LinReadsUnshadowedP(bs))
                ? xaO2CheckLinearBody(fname, arity, idx, pn, allparams, body)
                : null
            )
            : null
        )
        : null
    );
    const flg = (al_truthy(ok) ? 1n : 0n);
    const nh = (al_truthy(ok) ? true : has1);
    return xaO2LinInitFlags(fname, arity, tail(params), (idx + 1n), allparams, body, mset, cset, nh, cons(flg, acc), bs);
  }
}

/** Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`. */
function xaO2BodyMentionsSpine(e, stk, tbl) {
  if (pairp(e)) {
    const hd = head(e);
    if (symbolp(hd)) {
      if (al_truthy(xaSbHasP(al_str(hd), tbl))) {
        return true;
      } else {
        return xaO2BodyMentionsSpine(tail(e), stk, tbl);
      }
    } else if (pairp(hd)) {
      return xaO2BodyMentionsSpine(tail(e), cons(hd, stk), tbl);
    } else {
      return xaO2BodyMentionsSpine(tail(e), stk, tbl);
    }
  } else if ((symbolp(e) && al_truthy(xaSbHasP(al_str(e), tbl)))) {
    return true;
  } else {
    return xaO2BodyMentionsTblLoop(stk, tbl);
  }
}

/** Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`. */
function xaO2BodyMentionsTblLoop(stk, tbl) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (pairp(e)) {
      return xaO2BodyMentionsSpine(e, rem, tbl);
    } else if (symbolp(e)) {
      if (al_truthy(xaSbHasP(al_str(e), tbl))) {
        return true;
      } else {
        return xaO2BodyMentionsTblLoop(rem, tbl);
      }
    } else {
      return xaO2BodyMentionsTblLoop(rem, tbl);
    }
  }
}

/**
 * Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
 * bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
 * Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
 * `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
 */
function xaO2FbipBodyMaskLoop(stk, fname, mask) {
  if (((stk === null) || (mask === 31n))) {
    return mask;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaO2FbipBodyMaskLoop(rem, fname, mask);
    } else {
      const hd = head(e);
      if (symbolp(hd)) {
        const hn = al_str(hd);
        const m1 = (al_equal(hn, fname) ? (mask | 1n) : mask);
        const m2 = (al_equal(hn, "cons") ? (m1 | 2n) : (al_equal(hn, "put") ? (m1 | 12n) : (al_equal(hn, "map-put") ? (m1 | 8n) : (al_equal(hn, "reverse") ? (m1 | 16n) : ((al_equal(hn, "i64-vec-set") ||
          al_equal(hn, "vec-set") ||
          al_equal(hn, "f64-vec-set") ||
          al_equal(hn, "f32-vec-set") ||
          al_equal(hn, "i32-vec-set") ||
          al_equal(hn, "u8-vec-set") ||
          al_equal(hn, "f64-vec-axpy")) ? (m1 | 4n) : m1)))));
        return xaO2FbipBodyMaskLoop(cons(tail(e), rem), fname, m2);
      } else {
        return xaO2FbipBodyMaskLoop(cons(hd, cons(tail(e), rem)), fname, mask);
      }
    }
  }
}

/**
 * Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
 * `cons` ending in fresh spine).
 */
function xaO2FreshSpineP(expr, shad, mod) {
  if ((expr === null)) {
    return true;
  } else if (symbolp(expr)) {
    return (al_equal(al_str(expr), "nil") && al_bool((xaSbHasP("nil", shad) === null)));
  } else if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) === null)) {
      return null;
    } else {
      const hn = al_str(hd);
      if (al_equal(hn, "list")) {
        return (
          al_bool((xaSbHasP("list", shad) === null)) &&
          al_bool((xaSbGet("list", xaCmodXcmfuns(mod)) === null))
        );
      } else if (al_equal(hn, "cons")) {
        if (((xaSbHasP("cons", shad) === null) &&
          (xaSbGet("cons", xaCmodXcmfuns(mod)) === null) &&
          pairp(tail(expr)) &&
          pairp(tail(tail(expr))) &&
          (tail(tail(tail(expr))) === null))) {
          return xaO2FreshSpineP(nth(2n, expr), shad, mod);
        } else {
          return null;
        }
      } else if (al_equal(hn, "quote")) {
        return (
          pairp(tail(expr)) &&
          (al_bool((nth(1n, expr) === null)) && al_bool((tail(tail(expr)) === null)))
        );
      } else {
        return null;
      }
    }
  }
}

/** Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags. */
function xaO2LinMergeExt(args, flags, shad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaO2LinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    } else if (al_truthy(xaO2FreshSpineP(head(args), shad, mod))) {
      return xaO2LinMergeExt(tail(args), tail(flags), shad, mod, cons(1n, acc));
    } else {
      return xaO2LinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    }
  }
}

/**
 * Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
 * skipping self-calls.
 */
function xaO2LinRecordCall(hname, args, curfn, shad, mod, tbl) {
  const hit = xaSbGet(hname, tbl);
  if ((hit === null)) {
    return tbl;
  } else {
    const ent = tail(hit);
    if (al_equal(nth(1n, ent), 1n)) {
      return tbl;
    } else {
      const frec = tail(xaSbGet(hname, xaCmodXcmfuns(mod)));
      if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
        return xaFpMarkEscape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        return tbl;
      } else {
        const nflags = xaO2LinMergeExt(args, nth(2n, ent), shad, mod, null);
        return xaSbPut(hname, [1n, 0n, nflags], tbl);
      }
    }
  }
}

/**
 * Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
 * linear-spine callees.
 */
function xaO2LinScanLoop(stk, curfn, mod, tbl) {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const shad = tail(top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((xaSbHasP(nm, shad) === null)) {
        return xaO2LinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl));
      } else {
        return xaO2LinScanLoop(rem, curfn, mod, tbl);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2LinScanLoop(rem, curfn, mod, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2LinScanLoop(xaPushExprsWith(shad, rem, expr), curfn, mod, tbl);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2LinScanLoop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xaO2LinScanLoop(cons(cons(head(args), shad), xaPushCaseClauses(tail(args), shad, rem)), curfn, mod, tbl);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          const s1 = xaPushLetRhss(bnds, shad, rem);
          const nshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
          return xaO2LinScanLoop(xaPushExprsWith(nshad, s1, tail(args)), curfn, mod, tbl);
        } else if (al_equal(hn, "let*")) {
          const res = xaO2OrdPushLetstar(head(args), shad, rem);
          return xaO2LinScanLoop(xaPushExprsWith(head(res), tail(res), tail(args)), curfn, mod, tbl);
        } else if (al_equal(hn, "mv-let")) {
          const s1 = cons(cons(nth(1n, args), shad), rem);
          const nshad = xaSymSetAddList(head(args), shad);
          return xaO2LinScanLoop(xaPushExprsWith(nshad, s1, tail(tail(args))), curfn, mod, tbl);
        } else if (al_equal(hn, "lambda")) {
          const nshad = xaSymSetAddList(head(args), shad);
          return xaO2LinScanLoop(xaPushExprsWith(nshad, rem, tail(args)), curfn, mod, tbl);
        } else if (al_equal(hn, "cond")) {
          return xaO2LinScanLoop(xaPushCondClauses(args, shad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaO2LinScanLoop(cons(cons(nth(1n, args), shad), rem), curfn, mod, tbl);
        } else {
          const tbl2 = ((xaSbHasP(hn, shad) === null) ? xaO2LinRecordCall(hn, args, curfn, shad, mod, tbl) : tbl);
          return xaO2LinScanLoop(xaPushExprsWith(shad, rem, args), curfn, mod, tbl2);
        }
      }
    }
  }
}

/** Scans every function body in the module to validate external callers of FBIP linear-spine candidates. */
function xaO2LinScanDefuns(names, mod, tbl) {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const body = nth(3n, frec);
    if ((xaO2BodyMentionsTblLoop(body, tbl) === null)) {
      return xaO2LinScanDefuns(tail(names), mod, tbl);
    } else {
      const shad0 = xaSymSetAddList(nth(2n, frec), null);
      const stk0 = xaPushExprsWith(shad0, null, body);
      const tbl2 = xaO2LinScanLoop(stk0, fn, mod, tbl);
      return xaO2LinScanDefuns(tail(names), mod, tbl2);
    }
  }
}

/**
 * Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
 * `null`, or `pairp`.
 */
function xaO2LinOpsShadowedP(funs) {
  return (
    al_bool((!(xaSbGet("car", funs) === null))) ||
    (
      al_bool((!(xaSbGet("cdr", funs) === null))) ||
      (
        al_bool((!(xaSbGet("cons", funs) === null))) ||
        (al_bool((!(xaSbGet("null", funs) === null))) || al_bool((!(xaSbGet("pairp", funs) === null))))
      )
    )
  );
}

/** Collects parameter names whose finalized FBIP linear-ownership flag remained `1`. */
function xaO2LinCollectNames(params, flags, acc) {
  if ((params === null)) {
    return reverse(acc);
  } else if (al_equal(head(flags), 1n)) {
    return xaO2LinCollectNames(tail(params), tail(flags), cons(al_str(head(params)), acc));
  } else {
    return xaO2LinCollectNames(tail(params), tail(flags), acc);
  }
}

/** Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table. */
function xaO2LinFinalize(names, funs, rawtbl, out) {
  if ((names === null)) {
    return out;
  } else {
    const fn = head(names);
    const hit = xaSbGet(fn, rawtbl);
    if ((hit === null)) {
      return xaO2LinFinalize(tail(names), funs, rawtbl, out);
    } else {
      const ent = tail(hit);
      if ((al_equal(nth(0n, ent), 1n) && al_equal(nth(1n, ent), 0n))) {
        const params = nth(2n, tail(xaSbGet(fn, funs)));
        const pnames = xaO2LinCollectNames(params, nth(2n, ent), null);
        if ((pnames === null)) {
          return xaO2LinFinalize(tail(names), funs, rawtbl, out);
        } else {
          return xaO2LinFinalize(tail(names), funs, rawtbl, xaSbPut(fn, pnames, out));
        }
      } else {
        return xaO2LinFinalize(tail(names), funs, rawtbl, out);
      }
    }
  }
}

/**
 * Verifies an external argument expression allocates a fresh, unaliased vector (`vec`,
 * `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
 */
function xaO2FreshVecP(expr, shad, mod) {
  const uexpr = (
    (pairp(expr) &&
      symbolp(head(expr)) &&
      al_equal(al_str(head(expr)), "__xa_uniq") &&
      pairp(tail(tail(expr))))
      ? nth(2n, expr)
      : expr
  );
  if (((pairp(uexpr) === null) || (symbolp(head(uexpr)) === null))) {
    return null;
  } else {
    const hn = al_str(head(uexpr));
    const funs = xaCmodXcmfuns(mod);
    if (((!(xaSbHasP(hn, shad) === null)) || (!(xaSbGet(hn, funs) === null)))) {
      return null;
    } else {
      const argc = xaListLen(tail(uexpr));
      if (al_equal(hn, "vec")) {
        return true;
      } else if (al_equal(argc, 1n)) {
        return xaStrIn(
          hn,
          "i64-vec-from-list",
          "f64-vec-from-list",
          "f32-vec-from-list",
          "i32-vec-from-list",
          "u8-vec-from-list"
        );
      } else if (al_equal(argc, 2n)) {
        return xaStrIn(
          hn,
          "i64-vec-make",
          "f64-vec-add",
          "f64-vec-mul",
          "f64-vec-scale",
          "f32-vec-make",
          "f32-vec-add",
          "f32-vec-scale",
          "i32-vec-make",
          "i32-vec-add",
          "u8-vec-make"
        );
      } else if (al_equal(argc, 3n)) {
        return xaStrIn(
          hn,
          "i64-vec-set",
          "vec-set",
          "f64-vec-set",
          "f64-vec-axpy",
          "f32-vec-set",
          "i32-vec-set",
          "u8-vec-set"
        );
      } else {
        return null;
      }
    }
  }
}

/** Pushes a sequence onto the FBIP flat-vector linear-ownership stack, forwarding `tail` only to the last form. */
function xaO2VlinPushSeq(xs, tail_2, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), tail_2, active, shad], stk);
  } else {
    return xaO2VlinPushSeq(tail(xs), tail_2, active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Pushes non-tail expressions onto the FBIP flat-vector linear-ownership stack. */
function xaO2VlinPushNontail(xs, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2VlinPushNontail(tail(xs), active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Pushes all self-TCO arguments except flat-vector parameter `k` as non-tail non-escape checks. */
function xaO2VlinPushOtherArgs(args, idx, k, active, shad, stk) {
  if ((args === null)) {
    return stk;
  } else if (al_equal(idx, k)) {
    return xaO2VlinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, stk);
  } else {
    return xaO2VlinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, cons([head(args), null, active, shad], stk));
  }
}

/** Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack. */
function xaO2VlinPushCond(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const s1 = (pairp(tail(cl)) ? xaO2VlinPushSeq(tail(cl), tail_2, active, shad, stk) : stk);
      return xaO2VlinPushCond(tail(cls), tail_2, active, shad, cons([head(cl), null, active, shad], s1));
    }
  }
}

/** Validates and pushes `case` clause bodies onto the FBIP flat-vector linearity stack. */
function xaO2VlinPushCase(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2VlinPushCase(tail(cls), tail_2, active, shad, xaO2VlinPushSeq(tail(cl), tail_2, active, shad, stk));
    }
  }
}

/** Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis. */
function xaO2VlinLetBndsOkP(bnds) {
  if ((bnds === null)) {
    return true;
  } else {
    const b = head(bnds);
    if ((pairp(b) && symbolp(head(b)) && pairp(tail(b)))) {
      return xaO2VlinLetBndsOkP(tail(bnds));
    } else {
      return null;
    }
  }
}

/** Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable. */
function xaO2VlinLetstarStep(bnds, lbody, tail_2, active, shad, rem) {
  if ((bnds === null)) {
    return cons(true, xaO2VlinPushSeq(lbody, tail_2, active, shad, rem));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (pairp(tail(b0)) === null))) {
      return null;
    } else {
      const v0 = al_str(head(b0));
      const nact = ((al_truthy(active) && al_equal(v0, active)) ? null : active);
      const nshad = xaAvlPut(v0, true, shad);
      return xaO2VlinLetstarStep(tail(bnds), lbody, tail_2, nact, nshad, cons([nth(1n, b0), null, active, shad], rem));
    }
  }
}

/**
 * Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
 * an active FBIP vector.
 */
function xaO2VlinSafeReadPush(hn, args, active, shad, funs, rem) {
  if (((!(xaSbHasP(hn, shad) === null)) || (!(xaSbGet(hn, funs) === null)))) {
    return null;
  } else {
    const argc = xaListLen(args);
    if (al_equal(argc, 1n)) {
      if ((al_truthy(xaStrIn(
          hn,
          "i64-vec-len",
          "i64-vec-sum",
          "vec-len",
          "f64-vec-len",
          "f64-vec-sum",
          "f64-vecp",
          "f32-vec-len",
          "f32-vec-sum",
          "f32-vecp",
          "i32-vec-len",
          "i32-vec-sum",
          "i32-vecp",
          "u8-vec-len",
          "u8-vec-sum",
          "u8-vecp",
          "len",
          "vecp",
          "i64-vecp"
        )) &&
        al_truthy(xaO2IsVarP(head(args), active)))) {
        return cons(true, rem);
      } else {
        return null;
      }
    } else if (al_equal(argc, 2n)) {
      if (al_truthy(xaStrIn(
        hn,
        "i64-vec-ref",
        "vec-ref",
        "f64-vec-ref",
        "f32-vec-ref",
        "i32-vec-ref",
        "u8-vec-ref",
        "at"
      ))) {
        if (al_truthy(xaO2IsVarP(head(args), active))) {
          return cons(true, cons([nth(1n, args), null, active, shad], rem));
        } else {
          return null;
        }
      } else if (al_truthy(xaStrIn(hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot"))) {
        const a0 = head(args);
        const a1 = nth(1n, args);
        if (al_truthy(xaO2IsVarP(a0, active))) {
          if (al_truthy(xaO2IsVarP(a1, active))) {
            return cons(true, rem);
          } else {
            return cons(true, cons([a1, null, active, shad], rem));
          }
        } else if (al_truthy(xaO2IsVarP(a1, active))) {
          return cons(true, cons([a0, null, active, shad], rem));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((al_equal(argc, 3n) && al_equal(hn, "u8-vec-find") && al_truthy(xaO2IsVarP(head(args), active)))) {
      return cons(
        true,
        cons([nth(1n, args), null, active, shad], cons([nth(2n, args), null, active, shad], rem))
      );
    } else {
      return null;
    }
  }
}

/**
 * Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
 * arguments for flat-vector FBIP.
 */
function xaO2VlinSelfArgK(ak, active, shad, funs) {
  if (al_truthy(xaO2IsVarP(ak, active))) {
    return cons(0n, null);
  } else if (((pairp(ak) === null) || (symbolp(head(ak)) === null))) {
    return null;
  } else {
    const op = al_str(head(ak));
    const args = tail(ak);
    if (((!(xaSbHasP(op, shad) === null)) || (!(xaSbGet(op, funs) === null)))) {
      return null;
    } else if ((!(al_equal(xaListLen(args), 3n)))) {
      return null;
    } else if ((al_equal(op, "i64-vec-set") ||
      al_equal(op, "vec-set") ||
      al_equal(op, "f64-vec-set") ||
      al_equal(op, "put") ||
      al_equal(op, "f32-vec-set") ||
      al_equal(op, "i32-vec-set") ||
      al_equal(op, "u8-vec-set"))) {
      if (al_truthy(xaO2IsVarP(head(args), active))) {
        return cons(1n, [nth(1n, args), nth(2n, args)]);
      } else {
        return null;
      }
    } else if ((al_equal(op, "f64-vec-axpy") && al_truthy(xaO2IsVarP(nth(2n, args), active)))) {
      return cons(1n, [head(args), nth(1n, args)]);
    } else {
      return null;
    }
  }
}

/**
 * Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
 * in-place self-TCO update.
 */
function xaO2VlinLoop(stk, fname, arity, k, funs, hasReuse) {
  if ((stk === null)) {
    return hasReuse;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const tail_2 = nth(1n, it);
    const active = nth(2n, it);
    const shad = nth(3n, it);
    if (symbolp(expr)) {
      if ((al_truthy(active) && al_equal(al_str(expr), active))) {
        if (al_truthy(tail_2)) {
          return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse);
        } else {
          return null;
        }
      } else {
        return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2VlinLoop(xaO2VlinPushNontail(expr, active, shad, rem), fname, arity, k, funs, hasReuse);
      } else {
        const hn = al_str(hd);
        if ((al_truthy(active) && al_equal(hn, active))) {
          return null;
        } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "with-arena")) {
          if ((al_truthy(active) && al_truthy(xaExprsUseVarP(args, active)))) {
            return null;
          } else {
            return xaO2VlinLoop(xaO2VlinPushNontail(args, null, shad, rem), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xaO2VlinLoop((pairp(tail(args)) ? cons([nth(1n, args), tail_2, active, shad], rem) : rem), fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "if")) {
          const argc = xaListLen(args);
          if (al_equal(argc, 2n)) {
            const s1 = cons([nth(1n, args), tail_2, active, shad], rem);
            return xaO2VlinLoop(cons([head(args), null, active, shad], s1), fname, arity, k, funs, hasReuse);
          } else if (al_equal(argc, 3n)) {
            const s1 = cons([nth(2n, args), tail_2, active, shad], rem);
            const s2 = cons([nth(1n, args), tail_2, active, shad], s1);
            return xaO2VlinLoop(cons([head(args), null, active, shad], s2), fname, arity, k, funs, hasReuse);
          } else {
            return xaO2VlinLoop(xaO2VlinPushNontail(args, active, shad, rem), fname, arity, k, funs, hasReuse);
          }
        } else if ((al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn"))) {
          return xaO2VlinLoop(xaO2VlinPushSeq(args, tail_2, active, shad, rem), fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "cond")) {
          const cr = xaO2VlinPushCond(args, tail_2, active, shad, rem);
          if ((cr === null)) {
            return null;
          } else {
            return xaO2VlinLoop(tail(cr), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const cr = xaO2VlinPushCase(tail(args), tail_2, active, shad, cons([head(args), null, active, shad], rem));
            if ((cr === null)) {
              return null;
            } else {
              return xaO2VlinLoop(tail(cr), fname, arity, k, funs, hasReuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (xaO2VlinLetBndsOkP(head(args)) === null))) {
            return null;
          } else {
            const bnds = head(args);
            const nact = ((al_truthy(active) && al_truthy(xaEuvBndsHasP(bnds, active))) ? null : active);
            const nshad = xaSymSetAddList(xaLetBindNames(bnds, null), shad);
            const s1 = xaO2VlinPushSeq(tail(args), tail_2, nact, nshad, rem);
            return xaO2VlinLoop(xaO2VlinPushNontail(xaO2CollectRhss(bnds, null), active, shad, s1), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const lr = xaO2VlinLetstarStep(head(args), tail(args), tail_2, active, shad, rem);
            if ((lr === null)) {
              return null;
            } else {
              return xaO2VlinLoop(tail(lr), fname, arity, k, funs, hasReuse);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return null;
          } else {
            const nact = ((al_truthy(active) && al_truthy(xaEuvSymInListP(head(args), active))) ? null : active);
            const nshad = xaSymSetAddList(head(args), shad);
            const s1 = xaO2VlinPushSeq(tail(tail(args)), tail_2, nact, nshad, rem);
            return xaO2VlinLoop(cons([nth(1n, args), null, active, shad], s1), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "lambda")) {
          if (((pairp(args) === null) ||
            (al_truthy(active) &&
              (!(al_truthy(xaEuvSymInListP(head(args), active)))) &&
              al_truthy(xaExprsUseVarP(tail(args), active))))) {
            return null;
          } else {
            const nshad = xaSymSetAddList(head(args), shad);
            return xaO2VlinLoop(xaO2VlinPushNontail(tail(args), null, nshad, rem), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else if ((al_truthy(active) && al_equal(al_str(head(args)), active))) {
            return null;
          } else {
            return xaO2VlinLoop(cons([nth(1n, args), null, active, shad], rem), fname, arity, k, funs, hasReuse);
          }
        } else {
          const sr = (al_truthy(active) ? xaO2VlinSafeReadPush(hn, args, active, shad, funs, rem) : null);
          if ((al_bool((sr === null)) === null)) {
            return xaO2VlinLoop(tail(sr), fname, arity, k, funs, hasReuse);
          } else if ((al_equal(hn, fname) && (xaSbHasP(hn, shad) === null))) {
            if (((tail_2 === null) || (active === null) || (!(al_equal(xaListLen(args), arity))))) {
              return null;
            } else {
              const akres = xaO2VlinSelfArgK(nth(k, args), active, shad, funs);
              if ((akres === null)) {
                return null;
              } else {
                const kind = head(akres);
                const nreuse = (al_equal(kind, 1n) ? true : hasReuse);
                const s1 = xaO2VlinPushOtherArgs(args, 0n, k, active, shad, rem);
                const s2 = (al_equal(kind, 0n) ? s1 : xaO2VlinPushNontail(tail(akres), active, shad, s1));
                return xaO2VlinLoop(s2, fname, arity, k, funs, nreuse);
              }
            }
          } else {
            return xaO2VlinLoop(xaO2VlinPushNontail(args, active, shad, rem), fname, arity, k, funs, hasReuse);
          }
        }
      }
    }
  }
}

/** Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body. */
function xaO2CheckVlinBody(fname, arity, k, pname, params, body, funs) {
  const shad0 = xaSymSetAddList(params, null);
  return xaO2VlinLoop(xaO2VlinPushSeq(body, true, pname, shad0, null), fname, arity, k, funs, null);
}

/** Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters. */
function xaO2VlinInitFlags(fname, arity, params, idx, allparams, body, mset, cset, has1, funs, acc) {
  if ((params === null)) {
    if (al_truthy(has1)) {
      return cons(true, reverse(acc));
    } else {
      return null;
    }
  } else {
    const pn = al_str(head(params));
    const ok = (
      (xaSbHasP(pn, mset) === null)
        ? (
          (xaSbHasP(pn, cset) === null)
            ? xaO2CheckVlinBody(fname, arity, idx, pn, allparams, body, funs)
            : null
        )
        : null
    );
    const flg = (al_truthy(ok) ? 1n : 0n);
    const nh = (al_truthy(ok) ? true : has1);
    return xaO2VlinInitFlags(fname, arity, tail(params), (idx + 1n), allparams, body, mset, cset, nh, funs, cons(flg, acc));
  }
}

/** Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags. */
function xaO2VlinMergeExt(args, flags, shad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaO2VlinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    } else if (al_truthy(xaO2FreshVecP(head(args), shad, mod))) {
      return xaO2VlinMergeExt(tail(args), tail(flags), shad, mod, cons(1n, acc));
    } else {
      return xaO2VlinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    }
  }
}

/**
 * Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
 * parameter pass-through/in-place updates.
 */
function xaO2VlinMergeSelf(args, params, flags, shad, lshad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    const a0 = head(args);
    const pn = al_str(head(params));
    if (al_equal(flg, 0n)) {
      return xaO2VlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    } else if ((al_truthy(xaO2FreshVecP(a0, shad, mod)) ||
      ((xaSbHasP(pn, lshad) === null) &&
        (!(xaO2VlinSelfArgK(a0, pn, shad, xaCmodXcmfuns(mod)) === null))))) {
      return xaO2VlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1n, acc));
    } else {
      return xaO2VlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    }
  }
}

/**
 * Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
 * validating both external and self-calls.
 */
function xaO2VlinRecordCall(hname, args, curfn, shad, lshad, mod, tbl) {
  const hit = xaSbGet(hname, tbl);
  if ((hit === null)) {
    return tbl;
  } else {
    const ent = tail(hit);
    if (al_equal(nth(1n, ent), 1n)) {
      return tbl;
    } else {
      const frec = tail(xaSbGet(hname, xaCmodXcmfuns(mod)));
      if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
        return xaFpMarkEscape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const nflags = xaO2VlinMergeSelf(args, nth(2n, frec), nth(2n, ent), shad, lshad, mod, null);
        return xaSbPut(hname, [nth(0n, ent), 0n, nflags], tbl);
      } else {
        const nflags = xaO2VlinMergeExt(args, nth(2n, ent), shad, mod, null);
        return xaSbPut(hname, [1n, 0n, nflags], tbl);
      }
    }
  }
}

/**
 * Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
 * flat-vector FBIP callees.
 */
function xaO2VlinScanLoop(stk, curfn, mod, tbl) {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, top);
    const shad = nth(1n, top);
    const lshad = nth(2n, top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((xaSbHasP(nm, shad) === null)) {
        return xaO2VlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl));
      } else {
        return xaO2VlinScanLoop(rem, curfn, mod, tbl);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2VlinScanLoop(rem, curfn, mod, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2VlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaO2VlinScanLoop(rem, curfn, mod, tbl);
          }
          case sym("case"):
          {
            return xaO2VlinScanLoop(cons([head(args), shad, lshad], xaO2RlinPushCase3(tail(args), shad, lshad, rem)), curfn, mod, tbl);
          }
          case sym("let"):
          {
            const bnds = head(args);
            const s1 = xaO2RlinPushRhss3(bnds, shad, lshad, rem);
            const bnames = xaO2LetBndNames(bnds, null);
            const nshad = xaSymSetAddList(bnames, shad);
            const nlshad = xaSymSetAddList(bnames, lshad);
            return xaO2VlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, s1), curfn, mod, tbl);
          }
          case sym("let*"):
          {
            const res = xaO2RlinScanLetstar(head(args), shad, lshad, rem);
            return xaO2VlinScanLoop(xaO2RlinPush3(tail(args), nth(0n, res), nth(1n, res), nth(2n, res)), curfn, mod, tbl);
          }
          case sym("mv-let"):
          {
            const s1 = cons([nth(1n, args), shad, lshad], rem);
            const nshad = xaSymSetAddList(head(args), shad);
            const nlshad = xaSymSetAddList(head(args), lshad);
            return xaO2VlinScanLoop(xaO2RlinPush3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl);
          }
          case sym("lambda"):
          {
            const nshad = xaSymSetAddList(head(args), shad);
            const nlshad = xaSymSetAddList(head(args), lshad);
            return xaO2VlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, rem), curfn, mod, tbl);
          }
          case sym("cond"):
          {
            return xaO2VlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl);
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                return xaO2VlinScanLoop(rem, curfn, mod, tbl);
              } else if (al_equal(hn, "__xa_setq")) {
                return xaO2VlinScanLoop(cons([nth(1n, args), shad, lshad], rem), curfn, mod, tbl);
              } else {
                const tbl2 = (
                  (xaSbHasP(hn, shad) === null)
                    ? xaO2VlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl)
                    : tbl
                );
                return xaO2VlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2);
              }
            } else {
              const tbl2 = (
                (xaSbHasP(hn, shad) === null)
                  ? xaO2VlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl)
                  : tbl
              );
              return xaO2VlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2);
            }
          }
        }
      }
    }
  }
}

/** Scans every function body in the module to validate callers of flat-vector FBIP candidates. */
function xaO2VlinScanDefuns(names, mod, tbl) {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const body = nth(3n, frec);
    if ((xaO2BodyMentionsTblLoop(body, tbl) === null)) {
      return xaO2VlinScanDefuns(tail(names), mod, tbl);
    } else {
      const shad0 = xaSymSetAddList(nth(2n, frec), null);
      const stk0 = xaO2RlinPush3(body, shad0, null, null);
      const tbl2 = xaO2VlinScanLoop(stk0, fn, mod, tbl);
      return xaO2VlinScanDefuns(tail(names), mod, tbl2);
    }
  }
}

/** Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`. */
function xaLintblCons(ltbl) {
  if (pairp(ltbl)) {
    return head(ltbl);
  } else {
    return null;
  }
}

/** Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`. */
function xaLintblVec(ltbl) {
  if ((pairp(ltbl) && pairp(tail(ltbl)))) {
    return head(tail(ltbl));
  } else {
    return null;
  }
}

/** Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`. */
function xaLintblMap(ltbl) {
  if ((pairp(ltbl) && pairp(tail(ltbl)) && pairp(tail(tail(ltbl))))) {
    return head(tail(tail(ltbl)));
  } else {
    return null;
  }
}

/** Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`. */
function xaLintblRev(ltbl) {
  if ((pairp(ltbl) && pairp(tail(ltbl)) && pairp(tail(tail(ltbl))) && pairp(tail(tail(tail(ltbl)))))) {
    return head(tail(tail(tail(ltbl))));
  } else {
    return null;
  }
}

/** Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`. */
function xaLintblNoalloc(ltbl) {
  if ((pairp(ltbl) &&
    pairp(tail(ltbl)) &&
    pairp(tail(tail(ltbl))) &&
    pairp(tail(tail(tail(ltbl)))) &&
    pairp(tail(tail(tail(tail(ltbl))))))) {
    return head(tail(tail(tail(tail(ltbl)))));
  } else {
    return null;
  }
}

/** Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`. */
function xaLintblTotal(lt) {
  return xaNthSafe(5n, lt);
}

/** Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`. */
function xaLintblBce(lt) {
  return xaNthSafe(6n, lt);
}

/**
 * Extracts proven linear-ownership parameter name lists for called, non-escaped functions (shared by `vlin`
 * and `rlin`).
 */
function xaO2VlinFinalize(names, funs, rawtbl, out) {
  if ((names === null)) {
    return out;
  } else {
    const fn = head(names);
    const hit = xaSbGet(fn, rawtbl);
    if ((hit === null)) {
      return xaO2VlinFinalize(tail(names), funs, rawtbl, out);
    } else {
      const ent = tail(hit);
      if ((al_equal(nth(0n, ent), 1n) && al_equal(nth(1n, ent), 0n))) {
        const params = nth(2n, tail(xaSbGet(fn, funs)));
        const pnames = xaO2LinCollectNames(params, nth(2n, ent), null);
        if ((pnames === null)) {
          return xaO2VlinFinalize(tail(names), funs, rawtbl, out);
        } else {
          return xaO2VlinFinalize(tail(names), funs, rawtbl, xaSbPut(fn, pnames, out));
        }
      } else {
        return xaO2VlinFinalize(tail(names), funs, rawtbl, out);
      }
    }
  }
}

/** Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`). */
function xaO2FreshMapP(expr, shad, mod) {
  const uexpr = (
    (pairp(expr) &&
      symbolp(head(expr)) &&
      al_equal(al_str(head(expr)), "__xa_uniq") &&
      pairp(tail(tail(expr))))
      ? nth(2n, expr)
      : expr
  );
  if (((pairp(uexpr) === null) || (symbolp(head(uexpr)) === null) || (!(tail(uexpr) === null)))) {
    return null;
  } else {
    const hn = al_str(head(uexpr));
    const funs = xaCmodXcmfuns(mod);
    if (((!(xaSbHasP(hn, shad) === null)) || (!(xaSbGet(hn, funs) === null)))) {
      return null;
    } else {
      return (al_equal(hn, "make-map") || al_equal(hn, "map"));
    }
  }
}

/** Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression. */
function xaO2MlinPushSeq(xs, tail_2, active, shad, canread, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), tail_2, active, shad, canread], stk);
  } else {
    return xaO2MlinPushSeq(tail(xs), tail_2, active, shad, canread, cons([head(xs), null, active, shad, canread], stk));
  }
}

/** Pushes non-tail expressions onto the FBIP HAMT map linearity stack. */
function xaO2MlinPushNontail(xs, active, shad, canread, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2MlinPushNontail(tail(xs), active, shad, canread, cons([head(xs), null, active, shad, canread], stk));
  }
}

/** Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing. */
function xaO2MlinPushValues(args, active, shad, stk, seen) {
  if ((args === null)) {
    return stk;
  } else {
    const a = head(args);
    if (((seen === null) && al_truthy(xaO2IsVarP(a, active)))) {
      return xaO2MlinPushValues(tail(args), active, shad, cons([a, true, active, shad, true], stk), true);
    } else {
      return xaO2MlinPushValues(tail(args), active, shad, cons([a, null, active, shad, true], stk), seen);
    }
  }
}

/** Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args. */
function xaO2MlinPushOtherArgs(args, idx, k, active, shad, stk) {
  if ((args === null)) {
    return stk;
  } else if (al_equal(idx, k)) {
    return xaO2MlinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, stk);
  } else {
    return xaO2MlinPushOtherArgs(tail(args), (idx + 1n), k, active, shad, cons([head(args), null, active, shad, null], stk));
  }
}

/** Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack. */
function xaO2MlinPushCond(cls, tail_2, active, shad, canread, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const s1 = (pairp(tail(cl)) ? xaO2MlinPushSeq(tail(cl), tail_2, active, shad, canread, stk) : stk);
      return xaO2MlinPushCond(tail(cls), tail_2, active, shad, canread, cons([head(cl), null, active, shad, canread], s1));
    }
  }
}

/** Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack. */
function xaO2MlinPushCase(cls, tail_2, active, shad, canread, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2MlinPushCase(tail(cls), tail_2, active, shad, canread, xaO2MlinPushSeq(tail(cl), tail_2, active, shad, canread, stk));
    }
  }
}

/** Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter. */
function xaO2MlinLetstarStep(bnds, lbody, tail_2, active, shad, canread, rem) {
  if ((bnds === null)) {
    return cons(true, xaO2MlinPushSeq(lbody, tail_2, active, shad, canread, rem));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (pairp(tail(b0)) === null))) {
      return null;
    } else {
      const v0 = al_str(head(b0));
      const nact = ((al_truthy(active) && al_equal(v0, active)) ? null : active);
      const nshad = xaAvlPut(v0, true, shad);
      return xaO2MlinLetstarStep(tail(bnds), lbody, tail_2, nact, nshad, canread, cons([nth(1n, b0), null, active, shad, canread], rem));
    }
  }
}

/**
 * Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
 * `canread` is true.
 */
function xaO2MlinSafeReadPush(hn, args, active, shad, funs, canread, rem) {
  if (((canread === null) || (!(xaSbHasP(hn, shad) === null)) || (!(xaSbGet(hn, funs) === null)))) {
    return null;
  } else {
    const argc = xaListLen(args);
    if (al_equal(argc, 1n)) {
      if (((al_equal(hn, "map-len") || al_equal(hn, "len")) && al_truthy(xaO2IsVarP(head(args), active)))) {
        return cons(true, rem);
      } else {
        return null;
      }
    } else if ((al_equal(argc, 2n) &&
      (al_equal(hn, "map-get") ||
        al_equal(hn, "get") ||
        al_equal(hn, "map-has") ||
        al_equal(hn, "has")) &&
      al_truthy(xaO2IsVarP(head(args), active)))) {
      return cons(true, cons([nth(1n, args), null, active, shad, null], rem));
    } else {
      return null;
    }
  }
}

/** Recognizes pass-through (`0`) or in-place updatable (`1`: `map-put`/`put`) self-TCO arguments for HAMT map FBIP. */
function xaO2MlinSelfArgK(ak, active, shad, funs) {
  if (al_truthy(xaO2IsVarP(ak, active))) {
    return cons(0n, null);
  } else if (((pairp(ak) === null) || (symbolp(head(ak)) === null))) {
    return null;
  } else {
    const op = al_str(head(ak));
    const args = tail(ak);
    if (((!(xaSbHasP(op, shad) === null)) || (!(xaSbGet(op, funs) === null)))) {
      return null;
    } else if ((!(al_equal(xaListLen(args), 3n)))) {
      return null;
    } else if (((al_equal(op, "map-put") || al_equal(op, "put")) && al_truthy(xaO2IsVarP(head(args), active)))) {
      return cons(1n, [nth(1n, args), nth(2n, args)]);
    } else {
      return null;
    }
  }
}

/**
 * Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
 * `map-put` self-TCO.
 */
function xaO2MlinLoop(stk, fname, arity, k, funs, hasReuse) {
  if ((stk === null)) {
    return hasReuse;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const tail_2 = nth(1n, it);
    const active = nth(2n, it);
    const shad = nth(3n, it);
    const canread = nth(4n, it);
    if (symbolp(expr)) {
      if ((al_truthy(active) && al_equal(al_str(expr), active))) {
        if ((al_truthy(tail_2) && al_truthy(canread))) {
          return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse);
        } else {
          return null;
        }
      } else {
        return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2MlinLoop(xaO2MlinPushNontail(expr, active, shad, canread, rem), fname, arity, k, funs, hasReuse);
      } else {
        const hn = al_str(hd);
        if ((al_truthy(active) && al_equal(hn, active))) {
          return null;
        } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "with-arena")) {
          if ((al_truthy(active) && al_truthy(xaExprsUseVarP(args, active)))) {
            return null;
          } else {
            return xaO2MlinLoop(xaO2MlinPushNontail(args, null, shad, canread, rem), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xaO2MlinLoop((pairp(tail(args)) ? cons([nth(1n, args), tail_2, active, shad, canread], rem) : rem), fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "if")) {
          const argc = xaListLen(args);
          if (al_equal(argc, 2n)) {
            const s1 = cons([nth(1n, args), tail_2, active, shad, canread], rem);
            return xaO2MlinLoop(cons([head(args), null, active, shad, canread], s1), fname, arity, k, funs, hasReuse);
          } else if (al_equal(argc, 3n)) {
            const s1 = cons([nth(2n, args), tail_2, active, shad, canread], rem);
            const s2 = cons([nth(1n, args), tail_2, active, shad, canread], s1);
            return xaO2MlinLoop(cons([head(args), null, active, shad, canread], s2), fname, arity, k, funs, hasReuse);
          } else {
            return xaO2MlinLoop(xaO2MlinPushNontail(args, active, shad, canread, rem), fname, arity, k, funs, hasReuse);
          }
        } else if ((al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn"))) {
          return xaO2MlinLoop(xaO2MlinPushSeq(args, tail_2, active, shad, canread, rem), fname, arity, k, funs, hasReuse);
        } else if (al_equal(hn, "values")) {
          if ((al_truthy(tail_2) && al_truthy(active) && al_truthy(canread))) {
            return xaO2MlinLoop(xaO2MlinPushValues(args, active, shad, rem, null), fname, arity, k, funs, hasReuse);
          } else {
            return xaO2MlinLoop(xaO2MlinPushNontail(args, active, shad, canread, rem), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "cond")) {
          const cr = xaO2MlinPushCond(args, tail_2, active, shad, canread, rem);
          if ((cr === null)) {
            return null;
          } else {
            return xaO2MlinLoop(tail(cr), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const cr = xaO2MlinPushCase(tail(args), tail_2, active, shad, canread, cons([head(args), null, active, shad, canread], rem));
            if ((cr === null)) {
              return null;
            } else {
              return xaO2MlinLoop(tail(cr), fname, arity, k, funs, hasReuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (xaO2VlinLetBndsOkP(head(args)) === null))) {
            return null;
          } else {
            const bnds = head(args);
            const nact = ((al_truthy(active) && al_truthy(xaEuvBndsHasP(bnds, active))) ? null : active);
            const nshad = xaSymSetAddList(xaLetBindNames(bnds, null), shad);
            const s1 = xaO2MlinPushSeq(tail(args), tail_2, nact, nshad, canread, rem);
            return xaO2MlinLoop(xaO2MlinPushNontail(xaO2CollectRhss(bnds, null), active, shad, canread, s1), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const lr = xaO2MlinLetstarStep(head(args), tail(args), tail_2, active, shad, canread, rem);
            if ((lr === null)) {
              return null;
            } else {
              return xaO2MlinLoop(tail(lr), fname, arity, k, funs, hasReuse);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return null;
          } else {
            const nact = ((al_truthy(active) && al_truthy(xaEuvSymInListP(head(args), active))) ? null : active);
            const nshad = xaSymSetAddList(head(args), shad);
            const s1 = xaO2MlinPushSeq(tail(tail(args)), tail_2, nact, nshad, canread, rem);
            return xaO2MlinLoop(cons([nth(1n, args), null, active, shad, canread], s1), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "lambda")) {
          if (((pairp(args) === null) ||
            (al_truthy(active) &&
              (!(al_truthy(xaEuvSymInListP(head(args), active)))) &&
              al_truthy(xaExprsUseVarP(tail(args), active))))) {
            return null;
          } else {
            const nshad = xaSymSetAddList(head(args), shad);
            return xaO2MlinLoop(xaO2MlinPushNontail(tail(args), null, nshad, canread, rem), fname, arity, k, funs, hasReuse);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else if ((al_truthy(active) && al_equal(al_str(head(args)), active))) {
            return null;
          } else {
            return xaO2MlinLoop(cons([nth(1n, args), null, active, shad, canread], rem), fname, arity, k, funs, hasReuse);
          }
        } else {
          const sr = (al_truthy(active) ? xaO2MlinSafeReadPush(hn, args, active, shad, funs, canread, rem) : null);
          if ((al_bool((sr === null)) === null)) {
            return xaO2MlinLoop(tail(sr), fname, arity, k, funs, hasReuse);
          } else if ((al_equal(hn, fname) && (xaSbHasP(hn, shad) === null))) {
            if (((tail_2 === null) ||
              (active === null) ||
              (canread === null) ||
              (!(al_equal(xaListLen(args), arity))))) {
              return null;
            } else {
              const akres = xaO2MlinSelfArgK(nth(k, args), active, shad, funs);
              if ((akres === null)) {
                return null;
              } else {
                const kind = head(akres);
                const nreuse = (al_equal(kind, 1n) ? true : hasReuse);
                const s1 = xaO2MlinPushOtherArgs(args, 0n, k, active, shad, rem);
                const s2 = (al_equal(kind, 0n) ? s1 : xaO2MlinPushNontail(tail(akres), active, shad, null, s1));
                return xaO2MlinLoop(s2, fname, arity, k, funs, nreuse);
              }
            }
          } else {
            return xaO2MlinLoop(xaO2MlinPushNontail(args, active, shad, canread, rem), fname, arity, k, funs, hasReuse);
          }
        }
      }
    }
  }
}

/** Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body. */
function xaO2CheckMlinBody(fname, arity, k, pname, params, body, funs) {
  const shad0 = xaSymSetAddList(params, null);
  return xaO2MlinLoop(xaO2MlinPushSeq(body, true, pname, shad0, true, null), fname, arity, k, funs, null);
}

/** Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters. */
function xaO2MlinInitFlags(fname, arity, params, idx, allparams, body, mset, cset, has1, funs, acc) {
  if ((params === null)) {
    if (al_truthy(has1)) {
      return cons(true, reverse(acc));
    } else {
      return null;
    }
  } else {
    const pn = al_str(head(params));
    const ok = (
      (xaSbHasP(pn, mset) === null)
        ? (
          (xaSbHasP(pn, cset) === null)
            ? xaO2CheckMlinBody(fname, arity, idx, pn, allparams, body, funs)
            : null
        )
        : null
    );
    const flg = (al_truthy(ok) ? 1n : 0n);
    const nh = (al_truthy(ok) ? true : has1);
    return xaO2MlinInitFlags(fname, arity, tail(params), (idx + 1n), allparams, body, mset, cset, nh, funs, cons(flg, acc));
  }
}

/** Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags. */
function xaO2MlinMergeExt(args, flags, shad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaO2MlinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    } else if (al_truthy(xaO2FreshMapP(head(args), shad, mod))) {
      return xaO2MlinMergeExt(tail(args), tail(flags), shad, mod, cons(1n, acc));
    } else {
      return xaO2MlinMergeExt(tail(args), tail(flags), shad, mod, cons(0n, acc));
    }
  }
}

/**
 * Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
 * parameter pass-through/`map-put`/`put` updates.
 */
function xaO2MlinMergeSelf(args, params, flags, shad, lshad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    const a0 = head(args);
    const pn = al_str(head(params));
    if (al_equal(flg, 0n)) {
      return xaO2MlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    } else if ((al_truthy(xaO2FreshMapP(a0, shad, mod)) ||
      ((xaSbHasP(pn, lshad) === null) &&
        (!(xaO2MlinSelfArgK(a0, pn, shad, xaCmodXcmfuns(mod)) === null))))) {
      return xaO2MlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1n, acc));
    } else {
      return xaO2MlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    }
  }
}

/**
 * Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
 * validating both external and self-calls.
 */
function xaO2MlinRecordCall(hname, args, curfn, shad, lshad, mod, tbl) {
  const hit = xaSbGet(hname, tbl);
  if ((hit === null)) {
    return tbl;
  } else {
    const ent = tail(hit);
    if (al_equal(nth(1n, ent), 1n)) {
      return tbl;
    } else {
      const frec = tail(xaSbGet(hname, xaCmodXcmfuns(mod)));
      if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
        return xaFpMarkEscape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const nflags = xaO2MlinMergeSelf(args, nth(2n, frec), nth(2n, ent), shad, lshad, mod, null);
        return xaSbPut(hname, [nth(0n, ent), 0n, nflags], tbl);
      } else {
        const nflags = xaO2MlinMergeExt(args, nth(2n, ent), shad, mod, null);
        return xaSbPut(hname, [1n, 0n, nflags], tbl);
      }
    }
  }
}

/** Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees. */
function xaO2MlinScanLoop(stk, curfn, mod, tbl) {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, top);
    const shad = nth(1n, top);
    const lshad = nth(2n, top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((xaSbHasP(nm, shad) === null)) {
        return xaO2MlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl));
      } else {
        return xaO2MlinScanLoop(rem, curfn, mod, tbl);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2MlinScanLoop(rem, curfn, mod, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2MlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2MlinScanLoop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xaO2MlinScanLoop(cons([head(args), shad, lshad], xaO2RlinPushCase3(tail(args), shad, lshad, rem)), curfn, mod, tbl);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          const s1 = xaO2RlinPushRhss3(bnds, shad, lshad, rem);
          const bnames = xaO2LetBndNames(bnds, null);
          const nshad = xaSymSetAddList(bnames, shad);
          const nlshad = xaSymSetAddList(bnames, lshad);
          return xaO2MlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, s1), curfn, mod, tbl);
        } else if (al_equal(hn, "let*")) {
          const res = xaO2RlinScanLetstar(head(args), shad, lshad, rem);
          return xaO2MlinScanLoop(xaO2RlinPush3(tail(args), nth(0n, res), nth(1n, res), nth(2n, res)), curfn, mod, tbl);
        } else if (al_equal(hn, "mv-let")) {
          const s1 = cons([nth(1n, args), shad, lshad], rem);
          const nshad = xaSymSetAddList(head(args), shad);
          const nlshad = xaSymSetAddList(head(args), lshad);
          return xaO2MlinScanLoop(xaO2RlinPush3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl);
        } else if (al_equal(hn, "lambda")) {
          const nshad = xaSymSetAddList(head(args), shad);
          const nlshad = xaSymSetAddList(head(args), lshad);
          return xaO2MlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "cond")) {
          return xaO2MlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaO2MlinScanLoop(cons([nth(1n, args), shad, lshad], rem), curfn, mod, tbl);
        } else {
          const tbl2 = (
            (xaSbHasP(hn, shad) === null)
              ? xaO2MlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl)
              : tbl
          );
          return xaO2MlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2);
        }
      }
    }
  }
}

/** Scans every function body in the module to validate callers of HAMT map FBIP candidates. */
function xaO2MlinScanDefuns(names, mod, tbl) {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const body = nth(3n, frec);
    if ((xaO2BodyMentionsTblLoop(body, tbl) === null)) {
      return xaO2MlinScanDefuns(tail(names), mod, tbl);
    } else {
      const shad0 = xaSymSetAddList(nth(2n, frec), null);
      const stk0 = xaO2RlinPush3(body, shad0, null, null);
      const tbl2 = xaO2MlinScanLoop(stk0, fn, mod, tbl);
      return xaO2MlinScanDefuns(tail(names), mod, tbl2);
    }
  }
}

/** Extracts proven HAMT map linear-ownership parameter lists for called, non-escaped functions. */
function xaO2MlinFinalize(names, funs, rawtbl, out) {
  if ((names === null)) {
    return out;
  } else {
    const fn = head(names);
    const hit = xaSbGet(fn, rawtbl);
    if ((hit === null)) {
      return xaO2MlinFinalize(tail(names), funs, rawtbl, out);
    } else {
      const ent = tail(hit);
      if ((al_equal(nth(0n, ent), 1n) && al_equal(nth(1n, ent), 0n))) {
        const params = nth(2n, tail(xaSbGet(fn, funs)));
        const pnames = xaO2LinCollectNames(params, nth(2n, ent), null);
        if ((pnames === null)) {
          return xaO2MlinFinalize(tail(names), funs, rawtbl, out);
        } else {
          return xaO2MlinFinalize(tail(names), funs, rawtbl, xaSbPut(fn, pnames, out));
        }
      } else {
        return xaO2MlinFinalize(tail(names), funs, rawtbl, out);
      }
    }
  }
}

/**
 * Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
 * `null`, `pairp`, `list`, or `values`.
 */
function xaO2RlinOpsShadowedP(funs) {
  return (
    al_bool((!(xaSbGet("cons", funs) === null))) ||
    (
      al_bool((!(xaSbGet("reverse", funs) === null))) ||
      (
        al_bool((!(xaSbGet("null", funs) === null))) ||
        (
          al_bool((!(xaSbGet("pairp", funs) === null))) ||
          (al_bool((!(xaSbGet("list", funs) === null))) || al_bool((!(xaSbGet("values", funs) === null))))
        )
      )
    )
  );
}

/** Pushes a sequence onto the FBIP `rlin` stack, passing `tail` only to the last expression. */
function xaO2RlinPushSeq(xs, tail_2, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), tail_2, active, shad], stk);
  } else {
    return xaO2RlinPushSeq(tail(xs), tail_2, active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Pushes non-tail expressions onto the FBIP `rlin` stack. */
function xaO2RlinPushNontail(xs, active, shad, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2RlinPushNontail(tail(xs), active, shad, cons([head(xs), null, active, shad], stk));
  }
}

/** Collects all arguments of a self-TCO call except the accumulator at parameter index `k`. */
function xaO2RlinOtherArgs(args, idx, k, acc) {
  if ((args === null)) {
    return reverse(acc);
  } else if (al_equal(idx, k)) {
    return xaO2RlinOtherArgs(tail(args), (idx + 1n), k, acc);
  } else {
    return xaO2RlinOtherArgs(tail(args), (idx + 1n), k, cons(head(args), acc));
  }
}

/** Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP `rlin` stack. */
function xaO2RlinPushCond(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const s1 = (pairp(tail(cl)) ? xaO2RlinPushSeq(tail(cl), tail_2, active, shad, stk) : stk);
      return xaO2RlinPushCond(tail(cls), tail_2, active, shad, cons([head(cl), null, active, shad], s1));
    }
  }
}

/** Validates and pushes `case` clause bodies onto the FBIP `rlin` stack. */
function xaO2RlinPushCase(cls, tail_2, active, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2RlinPushCase(tail(cls), tail_2, active, shad, xaO2RlinPushSeq(tail(cl), tail_2, active, shad, stk));
    }
  }
}

/** Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP `rlin` accumulator. */
function xaO2RlinLetstarStep(bnds, lbody, tail_2, active, shad, rem) {
  if ((bnds === null)) {
    return cons(true, xaO2RlinPushSeq(lbody, tail_2, active, shad, rem));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (pairp(tail(b0)) === null))) {
      return null;
    } else {
      const v0 = al_str(head(b0));
      const nact = ((al_truthy(active) && al_equal(v0, active)) ? null : active);
      const nshad = xaAvlPut(v0, true, shad);
      return xaO2RlinLetstarStep(tail(bnds), lbody, tail_2, nact, nshad, cons([nth(1n, b0), null, active, shad], rem));
    }
  }
}

/** Recognizes `(cons elem active)` accumulator extension in a self-TCO call. */
function xaO2RlinConsOfP(expr, active, shad) {
  return (
    pairp(expr)
      ? (
        symbolp(head(expr))
          ? (
            al_equal(al_str(head(expr)), "cons")
              ? (
                (xaSbHasP("cons", shad) === null)
                  ? (al_equal(xaListLen(tail(expr)), 2n) ? xaO2IsVarP(nth(2n, expr), active) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Recognizes `(reverse active)` in tail position for in-place destructive list reversal. */
function xaO2RlinRevOfP(expr, active, shad) {
  return (
    pairp(expr)
      ? (
        symbolp(head(expr))
          ? (
            al_equal(al_str(head(expr)), "reverse")
              ? (
                (xaSbHasP("reverse", shad) === null)
                  ? (al_equal(xaListLen(tail(expr)), 1n) ? xaO2IsVarP(nth(1n, expr), active) : null)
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
 * Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
 * non-aliasing siblings.
 */
function xaO2RlinValuesSplit(args, active, shad, revseen, others) {
  if ((args === null)) {
    return cons(revseen, reverse(others));
  } else {
    const a = head(args);
    if (((revseen === null) && al_truthy(xaO2RlinRevOfP(a, active, shad)))) {
      return xaO2RlinValuesSplit(tail(args), active, shad, true, others);
    } else {
      return xaO2RlinValuesSplit(tail(args), active, shad, revseen, cons(a, others));
    }
  }
}

/** Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator. */
function xaO2RlinSafePredP(hn, args, active, shad) {
  return (
    (xaSbHasP(hn, shad) === null)
      ? (
        al_equal(xaListLen(args), 1n)
          ? ((al_equal(hn, "null") || al_equal(hn, "pairp")) ? xaO2IsVarP(head(args), active) : null)
          : null
      )
      : null
  );
}

/**
 * Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
 * and ends in tail `reverse`.
 */
function xaO2RlinLoop(stk, fname, arity, k, hasRev) {
  if ((stk === null)) {
    return hasRev;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const tail_2 = nth(1n, it);
    const active = nth(2n, it);
    const shad = nth(3n, it);
    if ((active === null)) {
      return xaO2RlinLoop(rem, fname, arity, k, hasRev);
    } else if (symbolp(expr)) {
      if (al_equal(al_str(expr), active)) {
        return null;
      } else {
        return xaO2RlinLoop(rem, fname, arity, k, hasRev);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2RlinLoop(rem, fname, arity, k, hasRev);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2RlinLoop(xaO2RlinPushNontail(expr, active, shad, rem), fname, arity, k, hasRev);
      } else {
        const hn = al_str(hd);
        if (al_equal(hn, active)) {
          return null;
        } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2RlinLoop(rem, fname, arity, k, hasRev);
        } else if (al_equal(hn, "with-arena")) {
          if (al_truthy(xaExprsUseVarP(args, active))) {
            return null;
          } else {
            return xaO2RlinLoop(rem, fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xaO2RlinLoop((pairp(tail(args)) ? cons([nth(1n, args), tail_2, active, shad], rem) : rem), fname, arity, k, hasRev);
        } else if (al_equal(hn, "if")) {
          const argc = xaListLen(args);
          if (al_equal(argc, 2n)) {
            const s1 = cons([nth(1n, args), tail_2, active, shad], rem);
            return xaO2RlinLoop(cons([head(args), null, active, shad], s1), fname, arity, k, hasRev);
          } else if (al_equal(argc, 3n)) {
            const s1 = cons([nth(2n, args), tail_2, active, shad], rem);
            const s2 = cons([nth(1n, args), tail_2, active, shad], s1);
            return xaO2RlinLoop(cons([head(args), null, active, shad], s2), fname, arity, k, hasRev);
          } else {
            return null;
          }
        } else if (al_equal(hn, "progn")) {
          return xaO2RlinLoop(xaO2RlinPushSeq(args, tail_2, active, shad, rem), fname, arity, k, hasRev);
        } else if (al_equal(hn, "cond")) {
          const cr = xaO2RlinPushCond(args, tail_2, active, shad, rem);
          if ((cr === null)) {
            return null;
          } else {
            return xaO2RlinLoop(tail(cr), fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const cr = xaO2RlinPushCase(tail(args), tail_2, active, shad, cons([head(args), null, active, shad], rem));
            if ((cr === null)) {
              return null;
            } else {
              return xaO2RlinLoop(tail(cr), fname, arity, k, hasRev);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (xaO2VlinLetBndsOkP(head(args)) === null))) {
            return null;
          } else {
            const bnds = head(args);
            const bnames = xaO2LetBndNames(bnds, null);
            const nact = (al_truthy(xaEuvSymInListP(bnames, active)) ? null : active);
            const nshad = xaSymSetAddList(bnames, shad);
            const s1 = xaO2RlinPushSeq(tail(args), tail_2, nact, nshad, rem);
            return xaO2RlinLoop(xaO2RlinPushNontail(xaO2CollectRhss(bnds, null), active, shad, s1), fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const lr = xaO2RlinLetstarStep(head(args), tail(args), tail_2, active, shad, rem);
            if ((lr === null)) {
              return null;
            } else {
              return xaO2RlinLoop(tail(lr), fname, arity, k, hasRev);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (pairp(tail(tail(args))) === null) ||
            (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else {
            const vars = head(args);
            const nact = (al_truthy(xaEuvSymInListP(vars, active)) ? null : active);
            const nshad = xaSymSetAddList(vars, shad);
            const s1 = xaO2RlinPushSeq(tail(tail(args)), tail_2, nact, nshad, rem);
            return xaO2RlinLoop(cons([nth(1n, args), null, active, shad], s1), fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "lambda")) {
          if (((pairp(args) === null) || (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else if (((!(al_truthy(xaEuvSymInListP(head(args), active)))) &&
            al_truthy(xaExprsUseVarP(tail(args), active)))) {
            return null;
          } else {
            return xaO2RlinLoop(rem, fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) || (symbolp(head(args)) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else if (al_equal(al_str(head(args)), active)) {
            return null;
          } else {
            return xaO2RlinLoop(cons([nth(1n, args), null, active, shad], rem), fname, arity, k, hasRev);
          }
        } else if (al_equal(hn, "__xa_while")) {
          if (al_truthy(xaExprsUseVarP(args, active))) {
            return null;
          } else {
            return xaO2RlinLoop(rem, fname, arity, k, hasRev);
          }
        } else if (al_truthy(xaO2RlinSafePredP(hn, args, active, shad))) {
          return xaO2RlinLoop(rem, fname, arity, k, hasRev);
        } else if (al_truthy(xaO2RlinRevOfP(expr, active, shad))) {
          if ((tail_2 === null)) {
            return null;
          } else {
            return xaO2RlinLoop(rem, fname, arity, k, true);
          }
        } else if ((al_equal(hn, "values") && al_truthy(tail_2) && (xaSbHasP("values", shad) === null))) {
          const vr = xaO2RlinValuesSplit(args, active, shad, null, null);
          if (al_truthy(head(vr))) {
            if (al_truthy(xaExprsUseVarP(tail(vr), active))) {
              return null;
            } else {
              return xaO2RlinLoop(xaO2RlinPushNontail(tail(vr), active, shad, rem), fname, arity, k, true);
            }
          } else {
            return xaO2RlinLoop(xaO2RlinPushNontail(args, active, shad, rem), fname, arity, k, hasRev);
          }
        } else if ((al_equal(hn, fname) && (xaSbHasP(hn, shad) === null))) {
          if (((tail_2 === null) || (!(al_equal(xaListLen(args), arity))))) {
            return null;
          } else {
            const ak = nth(k, args);
            const others = xaO2RlinOtherArgs(args, 0n, k, null);
            if (al_truthy(xaO2IsVarP(ak, active))) {
              if (al_truthy(xaExprsUseVarP(others, active))) {
                return null;
              } else {
                return xaO2RlinLoop(xaO2RlinPushNontail(others, active, shad, rem), fname, arity, k, hasRev);
              }
            } else if (al_truthy(xaO2RlinConsOfP(ak, active, shad))) {
              const e = nth(1n, ak);
              if ((al_truthy(xaExprsUseVarP([e], active)) || al_truthy(xaExprsUseVarP(others, active)))) {
                return null;
              } else {
                return xaO2RlinLoop(xaO2RlinPushNontail(cons(e, others), active, shad, rem), fname, arity, k, hasRev);
              }
            } else {
              return null;
            }
          }
        } else {
          return xaO2RlinLoop(xaO2RlinPushNontail(args, active, shad, rem), fname, arity, k, hasRev);
        }
      }
    }
  }
}

/** Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body. */
function xaO2CheckRlinBody(fname, arity, k, pname, params, body) {
  const shad0 = xaSymSetAddList(params, null);
  return xaO2RlinLoop(xaO2RlinPushSeq(body, true, pname, shad0, null), fname, arity, k, null);
}

/** Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates. */
function xaO2RlinCountSym(pn, params, cnt) {
  if ((params === null)) {
    return cnt;
  } else if (al_equal(al_str(head(params)), pn)) {
    return xaO2RlinCountSym(pn, tail(params), (cnt + 1n));
  } else {
    return xaO2RlinCountSym(pn, tail(params), cnt);
  }
}

/** Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters. */
function xaO2RlinInitFlags(fname, arity, params, idx, allparams, body, mset, cset, has1, acc) {
  if ((params === null)) {
    if (al_truthy(has1)) {
      return cons(true, reverse(acc));
    } else {
      return null;
    }
  } else {
    const pn = al_str(head(params));
    const ok = (
      (!(al_equal(pn, "nil")))
        ? (
          (!(al_equal(pn, "t")))
            ? (
              (xaSbHasP(pn, mset) === null)
                ? (
                  (xaSbHasP(pn, cset) === null)
                    ? (
                      al_equal(xaO2RlinCountSym(pn, allparams, 0n), 1n)
                        ? xaO2CheckRlinBody(fname, arity, idx, pn, allparams, body)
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
    const flg = (al_truthy(ok) ? 1n : 0n);
    const nh = (al_truthy(ok) ? true : has1);
    return xaO2RlinInitFlags(fname, arity, tail(params), (idx + 1n), allparams, body, mset, cset, nh, cons(flg, acc));
  }
}

/** Pushes expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack. */
function xaO2RlinPush3(xs, shad, lshad, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2RlinPush3(tail(xs), shad, lshad, cons([head(xs), shad, lshad], stk));
  }
}

/** Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack. */
function xaO2RlinPushRhss3(bnds, shad, lshad, stk) {
  if ((bnds === null)) {
    return stk;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      return xaO2RlinPushRhss3(tail(bnds), shad, lshad, cons([nth(1n, b), shad, lshad], stk));
    } else {
      return xaO2RlinPushRhss3(tail(bnds), shad, lshad, stk);
    }
  }
}

/** Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack. */
function xaO2RlinPushCond3(cls, shad, lshad, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2RlinPushCond3(tail(cls), shad, lshad, xaO2RlinPush3(cl, shad, lshad, stk));
    } else {
      return xaO2RlinPushCond3(tail(cls), shad, lshad, stk);
    }
  }
}

/** Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack. */
function xaO2RlinPushCase3(cls, shad, lshad, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2RlinPushCase3(tail(cls), shad, lshad, xaO2RlinPush3(tail(cl), shad, lshad, stk));
    } else {
      return xaO2RlinPushCase3(tail(cls), shad, lshad, stk);
    }
  }
}

/** Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning. */
function xaO2RlinScanLetstar(bnds, shad, lshad, stk) {
  if ((bnds === null)) {
    return [shad, lshad, stk];
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return xaO2RlinScanLetstar(tail(bnds), shad, lshad, stk);
    } else {
      const s1 = cons([nth(1n, b), shad, lshad], stk);
      const vn = al_str(xaMacBndVar(b));
      return xaO2RlinScanLetstar(tail(bnds), xaAvlPut(vn, true, shad), xaAvlPut(vn, true, lshad), s1);
    }
  }
}

/** Tests whether a self-call passes accumulator `pn` directly or via `(cons _ pn)`. */
function xaO2RlinSelfPassP(arg, pn, shad) {
  return al_or(xaO2IsVarP(arg, pn), () => xaO2RlinConsOfP(arg, pn, shad));
}

/**
 * Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
 * pn)` pass-through.
 */
function xaO2RlinMergeSelf(args, params, flags, shad, lshad, mod, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    const a0 = head(args);
    const pn = al_str(head(params));
    if (al_equal(flg, 0n)) {
      return xaO2RlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    } else if ((al_truthy(xaO2FreshSpineP(a0, shad, mod)) ||
      ((xaSbHasP(pn, lshad) === null) && al_truthy(xaO2RlinSelfPassP(a0, pn, shad))))) {
      return xaO2RlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1n, acc));
    } else {
      return xaO2RlinMergeSelf(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0n, acc));
    }
  }
}

/**
 * Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
 * pass-through on self-calls.
 */
function xaO2RlinRecordCall(hname, args, curfn, shad, lshad, mod, tbl) {
  const hit = xaSbGet(hname, tbl);
  if ((hit === null)) {
    return tbl;
  } else {
    const ent = tail(hit);
    if (al_equal(nth(1n, ent), 1n)) {
      return tbl;
    } else {
      const frec = tail(xaSbGet(hname, xaCmodXcmfuns(mod)));
      if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
        return xaFpMarkEscape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const nflags = xaO2RlinMergeSelf(args, nth(2n, frec), nth(2n, ent), shad, lshad, mod, null);
        return xaSbPut(hname, [nth(0n, ent), 0n, nflags], tbl);
      } else {
        const nflags = xaO2LinMergeExt(args, nth(2n, ent), shad, mod, null);
        return xaSbPut(hname, [1n, 0n, nflags], tbl);
      }
    }
  }
}

/** Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees. */
function xaO2RlinScanLoop(stk, curfn, mod, tbl) {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, top);
    const shad = nth(1n, top);
    const lshad = nth(2n, top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((xaSbHasP(nm, shad) === null)) {
        return xaO2RlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl));
      } else {
        return xaO2RlinScanLoop(rem, curfn, mod, tbl);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2RlinScanLoop(rem, curfn, mod, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2RlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2RlinScanLoop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xaO2RlinScanLoop(cons([head(args), shad, lshad], xaO2RlinPushCase3(tail(args), shad, lshad, rem)), curfn, mod, tbl);
        } else if (al_equal(hn, "let")) {
          const bnds = head(args);
          const s1 = xaO2RlinPushRhss3(bnds, shad, lshad, rem);
          const bnames = xaO2LetBndNames(bnds, null);
          const nshad = xaSymSetAddList(bnames, shad);
          const nlshad = xaSymSetAddList(bnames, lshad);
          return xaO2RlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, s1), curfn, mod, tbl);
        } else if (al_equal(hn, "let*")) {
          const res = xaO2RlinScanLetstar(head(args), shad, lshad, rem);
          return xaO2RlinScanLoop(xaO2RlinPush3(tail(args), nth(0n, res), nth(1n, res), nth(2n, res)), curfn, mod, tbl);
        } else if (al_equal(hn, "mv-let")) {
          const s1 = cons([nth(1n, args), shad, lshad], rem);
          const nshad = xaSymSetAddList(head(args), shad);
          const nlshad = xaSymSetAddList(head(args), lshad);
          return xaO2RlinScanLoop(xaO2RlinPush3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl);
        } else if (al_equal(hn, "lambda")) {
          const nshad = xaSymSetAddList(head(args), shad);
          const nlshad = xaSymSetAddList(head(args), lshad);
          return xaO2RlinScanLoop(xaO2RlinPush3(tail(args), nshad, nlshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "cond")) {
          return xaO2RlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xaO2RlinScanLoop(cons([nth(1n, args), shad, lshad], rem), curfn, mod, tbl);
        } else {
          const tbl2 = (
            (xaSbHasP(hn, shad) === null)
              ? xaO2RlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl)
              : tbl
          );
          return xaO2RlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2);
        }
      }
    }
  }
}

/** Scans every function body in the module to validate callers of FBIP `rlin` candidates. */
function xaO2RlinScanDefuns(names, mod, tbl) {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const body = nth(3n, frec);
    if ((xaO2BodyMentionsTblLoop(body, tbl) === null)) {
      return xaO2RlinScanDefuns(tail(names), mod, tbl);
    } else {
      const shad0 = xaSymSetAddList(nth(2n, frec), null);
      const stk0 = xaO2RlinPush3(body, shad0, null, null);
      const tbl2 = xaO2RlinScanLoop(stk0, fn, mod, tbl);
      return xaO2RlinScanDefuns(tail(names), mod, tbl2);
    }
  }
}

/** Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`. */
function xaO2HasRawStructLoop(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      const nm = al_str(e);
      if ((al_equal(nm, "__xa_raw_f64_struct") || al_equal(nm, "__xa_raw_i64_struct"))) {
        return true;
      } else {
        return xaO2HasRawStructLoop(rem);
      }
    } else if (pairp(e)) {
      if ((symbolp(head(e)) &&
        (al_equal(al_str(head(e)), "quote") || al_equal(al_str(head(e)), "__xa_vec_lit")))) {
        return xaO2HasRawStructLoop(rem);
      } else {
        return xaO2HasRawStructLoop(cons(head(e), cons(tail(e), rem)));
      }
    } else {
      return xaO2HasRawStructLoop(rem);
    }
  }
}

/** Scans all module functions to detect whether any raw unboxed struct is constructed. */
function xaO2HasRawStructDefuns(names, funs) {
  if ((names === null)) {
    return null;
  } else {
    const frec = tail(xaSbGet(head(names), funs));
    if (al_truthy(xaO2HasRawStructLoop(nth(3n, frec)))) {
      return true;
    } else {
      return xaO2HasRawStructDefuns(tail(names), funs);
    }
  }
}

/**
 * Reports whether the module (or separate `.xao` build) may hold raw unboxed structs, guarding generic
 * `vec-ref` assumptions.
 */
function xaO2ModHasRawStructP(mod) {
  return (
    (al_len(xaCmodXcmobjpfx(mod)) > 0n)
      ? true
      : al_or(
        xaO2HasRawStructDefuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod)),
        () => xaO2HasRawStructLoop(xaCmodXcmtops(mod))
      )
  );
}

/** Unary builtins guaranteed never to allocate heap memory or trigger GC. */
function xaO2NoallocBuiltin1P(hn) {
  return xaStrIn(
    hn,
    "car",
    "cdr",
    "cadr",
    "cddr",
    "caar",
    "cdar",
    "null",
    "not",
    "pairp",
    "symbolp",
    "stringp",
    "numberp",
    "vecp",
    "__xa_plain_vec_p",
    "mapp",
    "slicep",
    "pidp",
    "f64p",
    "i64-vecp",
    "f64-vecp",
    "f32-vecp",
    "i32-vecp",
    "u8-vecp",
    "functionp",
    "futurep",
    "fx-",
    "string-length",
    "vec-len",
    "map-len",
    "slice-len",
    "i64-vec-len",
    "f64-vec-len",
    "f32-vec-len",
    "i32-vec-len",
    "u8-vec-len",
    "u8-vec-sum",
    "len",
    "length",
    "char-code"
  );
}

/**
 * Binary builtins guaranteed never to allocate heap memory (limiting `vec-ref` to slot 0 tag reads where
 * boxing cannot occur).
 */
function xaO2NoallocBuiltin2P(hn, args, hasraw) {
  if (al_equal(hn, "vec-ref")) {
    return al_equal(nth(1n, args), 0n);
  } else {
    return xaStrIn(
      hn,
      "eq",
      "fx+",
      "fx-",
      "fx*",
      "fx/",
      "fxmod",
      "fx<",
      "fx>",
      "fx<=",
      "fx>=",
      "fx=",
      "fxand",
      "fxor",
      "fxxor",
      "fxshl",
      "fxshr",
      "char-code-at",
      "byte",
      "bytes-skip-ws",
      "bytes-scan-atom",
      "i32-vec-ref",
      "u8-vec-ref"
    );
  }
}

/** Dispatches non-allocating builtin checks by arity (1-arg, 2-arg, and 3-arg byte/u8-vec find). */
function xaO2NoallocBuiltinP(hn, args, hasraw) {
  const argc = xaListLen(args);
  if (al_equal(argc, 1n)) {
    return xaO2NoallocBuiltin1P(hn);
  } else if (al_equal(argc, 2n)) {
    return xaO2NoallocBuiltin2P(hn, args, hasraw);
  } else {
    return (
      al_equal(argc, 3n)
        ? xaStrIn(hn, "bytes-find-byte", "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
        : null
    );
  }
}

/** Validates and pushes all `cond` test and body expressions onto the `-O2` non-allocating checker stack. */
function xaO2NoallocPushCond(cls, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2NoallocPushCond(tail(cls), shad, xaPushExprsWith(shad, stk, cl));
    }
  }
}

/** Validates and pushes all `case` clause bodies onto the `-O2` non-allocating checker stack. */
function xaO2NoallocPushCase(cls, shad, stk) {
  if ((cls === null)) {
    return cons(true, stk);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      return xaO2NoallocPushCase(tail(cls), shad, xaPushExprsWith(shad, stk, tail(cl)));
    }
  }
}

/** Sequentially pushes `let*` RHSs and extends `shad` for `-O2` non-allocating body analysis. */
function xaO2NoallocLetstarStep(bnds, lbody, shad, rem) {
  if ((bnds === null)) {
    return cons(true, xaPushExprsWith(shad, rem, lbody));
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null) || (pairp(tail(b0)) === null))) {
      return null;
    } else {
      const nshad = xaAvlPut(al_str(head(b0)), true, shad);
      return xaO2NoallocLetstarStep(tail(bnds), lbody, nshad, cons(cons(nth(1n, b0), shad), rem));
    }
  }
}

/** Explicit-stack verifier checking that every call in a function body is a non-allocating builtin or in `curset`. */
function xaO2NoallocBodyLoop(stk, funs, curset, hasraw) {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const shad = tail(top);
    if ((pairp(expr) === null)) {
      return xaO2NoallocBodyLoop(rem, funs, curset, hasraw);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaO2NoallocBodyLoop(rem, funs, curset, hasraw);
        } else if ((al_equal(hn, "if") ||
          al_equal(hn, "progn") ||
          al_equal(hn, "and") ||
          al_equal(hn, "or") ||
          al_equal(hn, "values") ||
          al_equal(hn, "__xa_while"))) {
          return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw);
        } else if (al_equal(hn, "cond")) {
          const cr = xaO2NoallocPushCond(args, shad, rem);
          if ((cr === null)) {
            return null;
          } else {
            return xaO2NoallocBodyLoop(tail(cr), funs, curset, hasraw);
          }
        } else if (al_equal(hn, "case")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const cr = xaO2NoallocPushCase(tail(args), shad, cons(cons(head(args), shad), rem));
            if ((cr === null)) {
              return null;
            } else {
              return xaO2NoallocBodyLoop(tail(cr), funs, curset, hasraw);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (xaO2VlinLetBndsOkP(head(args)) === null))) {
            return null;
          } else {
            const bnds = head(args);
            const s1 = xaPushLetRhss(bnds, shad, rem);
            const nshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
            return xaO2NoallocBodyLoop(xaPushExprsWith(nshad, s1, tail(args)), funs, curset, hasraw);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const lr = xaO2NoallocLetstarStep(head(args), tail(args), shad, rem);
            if ((lr === null)) {
              return null;
            } else {
              return xaO2NoallocBodyLoop(tail(lr), funs, curset, hasraw);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            (pairp(tail(tail(args))) === null) ||
            (xaO2ScAllSymsP(head(args)) === null))) {
            return null;
          } else {
            const nshad = xaSymSetAddList(head(args), shad);
            const s1 = xaPushExprsWith(nshad, cons(cons(nth(1n, args), shad), rem), tail(tail(args)));
            return xaO2NoallocBodyLoop(s1, funs, curset, hasraw);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (((pairp(args) === null) ||
            (symbolp(head(args)) === null) ||
            (pairp(tail(args)) === null) ||
            (!(tail(tail(args)) === null)))) {
            return null;
          } else {
            return xaO2NoallocBodyLoop(cons(cons(nth(1n, args), shad), rem), funs, curset, hasraw);
          }
        } else if ((al_equal(hn, "lambda") ||
          al_equal(hn, "catch-return") ||
          al_equal(hn, "return-val") ||
          al_equal(hn, "funcall") ||
          al_equal(hn, "apply"))) {
          return null;
        } else if ((!(xaSbHasP(hn, shad) === null))) {
          return null;
        } else {
          const frec = xaSbGetVal(hn, funs);
          if ((!(frec === null))) {
            if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
              return null;
            } else if ((curset === null)) {
              if (((!(al_equal(head(frec), 0n))) && (!(nth(3n, frec) === null)))) {
                return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw);
              } else {
                return null;
              }
            } else if (al_truthy(xaSbHasP(hn, curset))) {
              return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw);
            } else {
              return null;
            }
          } else if (al_truthy(xaO2NoallocBuiltinP(hn, args, hasraw))) {
            return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Checks whether a function body performs zero heap allocations under the current candidate `noalloc` set. */
function xaO2NoallocBodyOkP(params, body, funs, curset, hasraw) {
  const shad0 = xaSymSetAddList(params, null);
  return xaO2NoallocBodyLoop(xaPushExprsWith(shad0, null, body), funs, curset, hasraw);
}

/** Builds a per-function `(boxed cset mset)` cache table once for all non-empty function bodies in the module. */
function xaO2MresBuild(names, funs, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const body = ((frec === null) ? null : nth(3n, frec));
    if ((body === null)) {
      return xaO2MresBuild(tail(names), funs, acc);
    } else {
      return xaO2MresBuild(tail(names), funs, xaSbPut(fn, xaAnalyzeFnBodyWith(nth(2n, frec), body), acc));
    }
  }
}

/**
 * Optimistically seeds unmutated, uncaptured functions whose bodies use only non-allocating builtins and
 * direct user calls, reusing precomputed `mres-tbl` entries when available.
 */
function xaO2NoallocSeedWith(names, funs, hasraw, mresTbl, cands, candlist) {
  if ((names === null)) {
    return cons(cands, candlist);
  } else {
    const fn = head(names);
    if (al_equal(al_len(fn), 0n)) {
      return xaO2NoallocSeedWith(tail(names), funs, hasraw, mresTbl, cands, candlist);
    } else {
      const frec = xaSbGetVal(fn, funs);
      if ((al_equal(head(frec), 0n) || (nth(3n, frec) === null))) {
        return xaO2NoallocSeedWith(tail(names), funs, hasraw, mresTbl, cands, candlist);
      } else {
        const params = nth(2n, frec);
        const body = nth(3n, frec);
        const mhit = xaSbGetVal(fn, mresTbl);
        const mres = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
        if (((head(mres) === null) &&
          (nth(1n, mres) === null) &&
          al_truthy(xaO2NoallocBodyOkP(params, body, funs, null, hasraw)))) {
          return xaO2NoallocSeedWith(tail(names), funs, hasraw, mresTbl, xaSbPut(fn, true, cands), cons(fn, candlist));
        } else {
          return xaO2NoallocSeedWith(tail(names), funs, hasraw, mresTbl, cands, candlist);
        }
      }
    }
  }
}

/** Prunes any candidate function that calls a callee no longer in the `noalloc` set, tracking whether the set shrank. */
function xaO2NoallocFixptStep(todo, funs, curset, hasraw, nextset, nextlist, changed) {
  if ((todo === null)) {
    if (al_truthy(changed)) {
      return xaO2NoallocFixpt(nextlist, funs, nextset, hasraw);
    } else {
      return curset;
    }
  } else {
    const fn = head(todo);
    const frec = xaSbGetVal(fn, funs);
    if (al_truthy(xaO2NoallocBodyOkP(nth(2n, frec), nth(3n, frec), funs, curset, hasraw))) {
      return xaO2NoallocFixptStep(tail(todo), funs, curset, hasraw, xaSbPut(fn, true, nextset), cons(fn, nextlist), changed);
    } else {
      return xaO2NoallocFixptStep(tail(todo), funs, curset, hasraw, nextset, nextlist, true);
    }
  }
}

/** Greatest-fixpoint loop converging on the exact set of inter-procedurally non-allocating functions. */
function xaO2NoallocFixpt(candlist, funs, curset, hasraw) {
  if ((candlist === null)) {
    return null;
  } else {
    return xaO2NoallocFixptStep(candlist, funs, curset, hasraw, null, null, null);
  }
}

/** Top-level `-O2` non-allocating function analysis (`noalloc`) reusing precomputed `mres-tbl` entries. */
function xaO2ComputeNoallocWith(mod, hasraw, mresTbl) {
  const sr = xaO2NoallocSeedWith(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), hasraw, mresTbl, null, null);
  return xaO2NoallocFixpt(tail(sr), xaCmodXcmfuns(mod), head(sr), hasraw);
}

/**
 * Seeds pure, unmutated, uncaptured functions whose return types match their bodies into the totality worklist,
 * reusing precomputed `mres-tbl` entries when available.
 */
function xaO2TotalSeedCandsWith(names, funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc) {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    if ((xaO2FunsPureRawP(fn, funs, fncaps, globs, tfn) === null)) {
      return xaO2TotalSeedCandsWith(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc);
    } else {
      const frec = xaSbGetVal(fn, funs);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      if ((xaProperListP(body) === null)) {
        return xaO2TotalSeedCandsWith(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc);
      } else {
        const mhit = xaSbGetVal(fn, mresTbl);
        const mres = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
        if (((!(head(mres) === null)) || (!(nth(1n, mres) === null)) || (!(nth(2n, mres) === null)))) {
          return xaO2TotalSeedCandsWith(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc);
        } else {
          const fhit = xaSbGetVal(fn, ftypes);
          const ptypes = ((fhit === null) ? null : head(fhit));
          const rtype = ((fhit === null) ? 0n : tail(fhit));
          const tenv0 = xaTypEnvBindParams(params, ptypes, null);
          const retok = (
            ((rtype === null) || al_equal(rtype, 0n) || al_equal(rtype, "bool"))
              ? true
              : al_equal(xaTypInferVal(xaTypLastExpr(body), tenv0, [fn, ftypes, stypes, nth(2n, mres), sym("sound"), funs]), rtype)
          );
          if ((retok === null)) {
            return xaO2TotalSeedCandsWith(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc);
          } else {
            const lex0 = xaSymSetAddList(params, null);
            const allowbig = xaO2RawI64CtorBodyP(fn, body, [ftypes, stypes]);
            const sfenv0 = xaO2SfenvInitParams(params, ptypes, allowbig, null, null);
            return xaO2TotalSeedCandsWith(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, cons([fn, body, lex0, tenv0, sfenv0, rtype], acc));
          }
        }
      }
    }
  }
}

/** Build a lookup set of all candidate function names for monotonic upper-bound filtering before least-fixpoint iteration. */
function xaO2TotalCandsetLoop(cands, acc) {
  if ((cands === null)) {
    return acc;
  } else {
    return xaO2TotalCandsetLoop(tail(cands), xaSbPut(nth(0n, head(cands)), true, acc));
  }
}

/** Test whether one totality candidate is trap-free (and strict-fixnum if returning `i64`) under `tset`. */
function xaO2TotalCandOkP(it, tset, funs, ftypes, stypes, globs) {
  const fn = nth(0n, it);
  const body = nth(1n, it);
  const lex0 = nth(2n, it);
  const tenv0 = nth(3n, it);
  const sfenv0 = nth(4n, it);
  const rtype = nth(5n, it);
  const tstate = [fn, ftypes, stypes, null, sym("sound"), funs];
  return (
    al_truthy(xaO2TfLoop(xaO2TfPushXs(body, lex0, tenv0, sfenv0, null), tset, tstate, funs, ftypes, stypes, globs, null))
      ? (
        (!(al_equal(rtype, 1n)))
          ? true
          : xaO2StrictFixnumP(xaTypLastExpr(body), sfenv0, lex0, tenv0, tstate, tset, globs)
      )
      : null
  );
}

/**
 * Single-pass monotonic upper-bound pre-filter: excludes self-calls (via `tstate` `curfn`) and drops every
 * permanently-trapping or self-recursive candidate in one walk instead of up to 8 fixpoint rounds.
 */
function xaO2TotalPrefilter(cands, candset, funs, ftypes, stypes, globs, acc) {
  if ((cands === null)) {
    return reverse(acc);
  } else {
    const it = head(cands);
    if (al_truthy(xaO2TotalCandOkP(it, candset, funs, ftypes, stypes, globs))) {
      return xaO2TotalPrefilter(tail(cands), candset, funs, ftypes, stypes, globs, cons(it, acc));
    } else {
      return xaO2TotalPrefilter(tail(cands), candset, funs, ftypes, stypes, globs, acc);
    }
  }
}

/**
 * Promotes candidate functions whose bodies are provably trap-free (and strict-fixnum if returning `i64`)
 * into `totaltbl`.
 */
function xaO2TotalRoundStep(todo, curset, funs, ftypes, stypes, globs, nextset, remcands, changed) {
  if ((todo === null)) {
    return [changed, nextset, reverse(remcands)];
  } else {
    const it = head(todo);
    const fn = nth(0n, it);
    if (al_truthy(xaO2TotalCandOkP(it, curset, funs, ftypes, stypes, globs))) {
      return xaO2TotalRoundStep(tail(todo), curset, funs, ftypes, stypes, globs, xaSbPut(fn, true, nextset), remcands, true);
    } else {
      return xaO2TotalRoundStep(tail(todo), curset, funs, ftypes, stypes, globs, nextset, cons(it, remcands), changed);
    }
  }
}

/** Least-fixpoint loop (up to 8 rounds) growing the set of inter-procedurally total, trap-free pure functions. */
function xaO2TotalRounds(todo, curset, round, funs, ftypes, stypes, globs) {
  if (((todo === null) || (round >= 8n))) {
    return curset;
  } else {
    const sr = xaO2TotalRoundStep(todo, curset, funs, ftypes, stypes, globs, curset, null, null);
    if ((nth(0n, sr) === null)) {
      return nth(1n, sr);
    } else {
      return xaO2TotalRounds(nth(2n, sr), nth(1n, sr), (round + 1n), funs, ftypes, stypes, globs);
    }
  }
}

/**
 * Top-level `-O2` totality analysis (`totaltbl`) using two-pass self-excluding monotonic upper-bound pre-filtering
 * before least-fixpoint rounds.
 */
function xaO2ComputeTotaltblWith(mod, mresTbl) {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const globs = xaCmodXcmglobs(mod);
  const tt = xaCmodTyptbl(mod);
  const ftypes = ((tt === null) ? null : head(tt));
  const stypes = ((tt === null) ? null : head(tail(tt)));
  const cands = xaO2TotalSeedCandsWith(names, funs, xaCmodFncaps(mod), globs, xaCmodTraceFn(mod), ftypes, stypes, mresTbl, null);
  if ((cands === null)) {
    return null;
  } else {
    const candset = xaO2TotalCandsetLoop(cands, null);
    const viable1 = xaO2TotalPrefilter(cands, candset, funs, ftypes, stypes, globs, null);
    if ((viable1 === null)) {
      return null;
    } else {
      const candset2 = xaO2TotalCandsetLoop(viable1, null);
      const viable2 = xaO2TotalPrefilter(viable1, candset2, funs, ftypes, stypes, globs, null);
      if ((viable2 === null)) {
        return null;
      } else {
        return xaO2TotalRounds(viable2, null, 0n, funs, ftypes, stypes, globs);
      }
    }
  }
}

/**
 * True iff no declared parameter type in `ptypes` carries a runtime guard: absent or `0` is `any`, and `bool`
 * accepts every value, so the compiled entry checks nothing.
 */
function xaO2PtypesGuardFreeP(ptypes) {
  if ((ptypes === null)) {
    return true;
  } else if (((head(ptypes) === null) || al_equal(head(ptypes), 0n) || al_equal(head(ptypes), "bool"))) {
    return xaO2PtypesGuardFreeP(tail(ptypes));
  } else {
    return null;
  }
}

/**
 * Restricts `totaltbl` to callees whose declared parameters carry no runtime guard. A `--no-typecheck` rewriter
 * runs without a type table, so it cannot match call arguments against parameter guards that every compiled
 * build still emits; a call to a guarded total function stays (its guard may trap) instead of being dropped.
 */
function xaO2TotalGuardFree(names, totaltbl, ftypes, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const fhit = xaSbGetVal(fn, ftypes);
    const keep = (
      al_truthy(xaSbHasP(fn, totaltbl))
        ? xaO2PtypesGuardFreeP(((fhit === null) ? null : head(fhit)))
        : null
    );
    return xaO2TotalGuardFree(tail(names), totaltbl, ftypes, (al_truthy(keep) ? xaSbPut(fn, true, acc) : acc));
  }
}

/**
 * Recognizes indexed container types (`str`, `vec`, typed numeric vecs, `slice`) tracked by `-O2`
 * bounds-check elimination.
 */
function xaO2BceCtrTypP(tp) {
  return (
    al_equal(tp, "str") ||
    (
      al_equal(tp, "vec") ||
      (
        al_equal(tp, "i64-vec") ||
        (
          al_equal(tp, "f64-vec") ||
          (
            al_equal(tp, "f32-vec") ||
            (al_equal(tp, "i32-vec") || (al_equal(tp, "u8-vec") || al_equal(tp, "slice")))
          )
        )
      )
    )
  );
}

/** Maps each length builtin to the container type whose length it returns (`"any"` for polymorphic `len`). */
function xaO2BceLenOpTyp(hn) {
  if (al_equal(hn, "len")) {
    return "any";
  } else if (al_equal(hn, "string-length")) {
    return "str";
  } else if (al_equal(hn, "vec-len")) {
    return "vec";
  } else if (al_equal(hn, "i64-vec-len")) {
    return "i64-vec";
  } else if (al_equal(hn, "f64-vec-len")) {
    return "f64-vec";
  } else if (al_equal(hn, "f32-vec-len")) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vec-len")) {
    return "i32-vec";
  } else if (al_equal(hn, "u8-vec-len")) {
    return "u8-vec";
  } else if (al_equal(hn, "slice-len")) {
    return "slice";
  } else {
    return null;
  }
}

/** Identifies length builtins (`*-len`, `string-length`, `map-len`) whose result is guaranteed `>= 0`. */
function xaO2BceGe0LenOpP(hn) {
  return (al_bool((!(xaO2BceLenOpTyp(hn) === null))) || al_equal(hn, "map-len"));
}

/** Verifies a builtin name is shadowed by neither local binders nor user function definitions during BCE. */
function xaO2BceUnshadBiP(hn, shad, funs) {
  return (al_bool((xaSbHasP(hn, shad) === null)) && al_bool((xaSbHasP(hn, funs) === null)));
}

/** Tests whether an AVL map entry exists and stores a non-nil boolean fact. */
function xaO2BceAvlTrue(nm, set_2) {
  return al_bool((!(xaSbGetVal(nm, set_2) === null)));
}

/** Removes a key from a BCE fact map if present and collapses an empty result back to `nil` to keep empty tables canonical. */
function xaO2BceDelKey(m, nm) {
  if ((m === null)) {
    return null;
  } else if (m.has(nm)) {
    const m2 = mapDel(m, nm);
    if ((al_len(m2) === 0n)) {
      return null;
    } else {
      return m2;
    }
  } else {
    return m;
  }
}

/** Extracts the shadowed-names AVL set from slot 0 of a BCE refinement environment (`benv`). */
function xaO2BceEnvShad(benv) {
  return nth(0n, benv);
}

/** Extracts the local gradual type environment from slot 1 of a BCE environment (`benv`). */
function xaO2BceEnvTenv(benv) {
  return nth(1n, benv);
}

/** Extracts the proven non-negative (`>= 0`) variable set from slot 2 of a BCE environment (`benv`). */
function xaO2BceEnvGe0(benv) {
  return nth(2n, benv);
}

/** Extracts the `var <= (len ctr)` relation map from slot 3 of a BCE environment (`benv`). */
function xaO2BceEnvLelen(benv) {
  return nth(3n, benv);
}

/** Extracts the strict upper-bound (`var < bnd`) map from slot 4 of a BCE environment (`benv`). */
function xaO2BceEnvLtbnd(benv) {
  return nth(4n, benv);
}

/** Extracts the proven constant upper-bound (`var <= k`) map from slot 5 of a BCE environment (`benv`). */
function xaO2BceEnvMaxk(benv) {
  return nth(5n, benv);
}

/** Constructs a 6-slot BCE path-refinement environment `(shad tenv ge0 lelen ltbnd maxk)`. */
function xaO2BceEnvMk(shad, tenv, ge0, lelen, ltbnd, maxk) {
  return [shad, tenv, ge0, lelen, ltbnd, maxk];
}

/**
 * Maps container type predicates (`stringp`, `vecp`, `*-vecp`, `slicep`) to the container type they refine
 * on true paths.
 */
function xaO2BcePredTyp(hn) {
  if (al_equal(hn, "stringp")) {
    return "str";
  } else if (al_equal(hn, "vecp")) {
    return "vec";
  } else if (al_equal(hn, "i64-vecp")) {
    return "i64-vec";
  } else if (al_equal(hn, "f64p")) {
    return "f64";
  } else if (al_equal(hn, "f64-vecp")) {
    return "f64-vec";
  } else if (al_equal(hn, "f32-vecp")) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vecp")) {
    return "i32-vec";
  } else if (al_equal(hn, "u8-vecp")) {
    return "u8-vec";
  } else if (al_equal(hn, "slicep")) {
    return "slice";
  } else {
    return null;
  }
}

/** Records a strict upper-bound relation `nm < bnd` (`('var . v)` or `('len . ctr)`) in `ltbnd`. */
function xaO2BceAddLtbnd(nm, bnd, ltbnd) {
  const cur = xaSbGetVal(nm, ltbnd);
  return xaAvlPut(nm, cons(bnd, cur), ltbnd);
}

/** Records that integer variable `nm <= (len vk)` in `lelen`, deduplicating container names. */
function xaO2BceAddLelen(nm, vk, lelen) {
  const cur = xaSbGetVal(nm, lelen);
  if (al_truthy(xaStrInListP(vk, cur))) {
    return lelen;
  } else {
    return xaAvlPut(nm, cons(vk, cur), lelen);
  }
}

/** Tightens a variable's proven constant upper bound `nm <= k` in `maxk` when `k` is within safe fixnum limits. */
function xaO2BceAddMaxk(nm, k, maxk) {
  if (((numberp(k) === null) || (k < -1048576n) || (k > 1000000000n))) {
    return maxk;
  } else {
    const v = xaSbGetVal(nm, maxk);
    if (((!(v === null)) && numberp(v) && (v <= k))) {
      return maxk;
    } else {
      return xaAvlPut(nm, k, maxk);
    }
  }
}

/** Normalizes comparison ops (`<`, `<=`, `>`, `>=`, `=`, and `fx*` variants) under branch truth polarity `wt`. */
function xaO2BceCmpOp(hn, wt) {
  if ((al_equal(hn, "fx<") || al_equal(hn, "<"))) {
    if (al_truthy(wt)) {
      return sym("lt");
    } else {
      return sym("ge");
    }
  } else if ((al_equal(hn, "fx<=") || al_equal(hn, "<="))) {
    if (al_truthy(wt)) {
      return sym("le");
    } else {
      return sym("gt");
    }
  } else if ((al_equal(hn, "fx>") || al_equal(hn, ">"))) {
    if (al_truthy(wt)) {
      return sym("gt");
    } else {
      return sym("le");
    }
  } else if ((al_equal(hn, "fx>=") || al_equal(hn, ">="))) {
    if (al_truthy(wt)) {
      return sym("ge");
    } else {
      return sym("lt");
    }
  } else if ((al_truthy(wt) && (al_equal(hn, "fx=") || al_equal(hn, "=")))) {
    return sym("eq");
  } else {
    return null;
  }
}

/** Tests whether a comparison builtin is a fixnum-only `fx*` comparison (which also refines operands to `i64`). */
function xaO2BceFxCmpOpP(hn) {
  return (
    al_equal(hn, "fx<") ||
    (al_equal(hn, "fx<=") || (al_equal(hn, "fx>") || (al_equal(hn, "fx>=") || al_equal(hn, "fx="))))
  );
}

/** Checks whether a variable is already proven to be a fixnum (via `tenv=1` or membership in `ge0`). */
function xaO2BceKnownFixP(nm, benv) {
  return (
    al_equal(xaTypEnvGet(nm, xaO2BceEnvTenv(benv)), 1n)
      ? true
      : xaO2BceAvlTrue(nm, xaO2BceEnvGe0(benv))
  );
}

/** Recognizes an unshadowed `(<len-op> ctr)` call on an unmutated variable and returns `(ctr-type . var-name)`. */
function xaO2BceLenCallVar(expr, shad, funs, mset) {
  if ((pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && (tail(tail(expr)) === null))) {
    const hn = al_str(head(expr));
    const a0 = nth(1n, expr);
    const ltp = xaO2BceLenOpTyp(hn);
    if (((!(ltp === null)) &&
      al_truthy(xaO2BceUnshadBiP(hn, shad, funs)) &&
      symbolp(a0) &&
      (!(al_equal(al_str(a0), "t"))) &&
      (!(al_equal(al_str(a0), "nil"))) &&
      (xaSbHasP(al_str(a0), mset) === null))) {
      return cons(ltp, al_str(a0));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Path-refines `benv` from an `e1 < e2` or `e1 <= e2` fact (deriving `ge0`, `maxk`, `lelen`, and `ltbnd`
 * including `len - k`).
 */
function xaO2BceNarrowCmpLt(cop, isfx, e1, e2, benv, funs, mset) {
  const shad = xaO2BceEnvShad(benv);
  const tenv = xaO2BceEnvTenv(benv);
  const ge0 = xaO2BceEnvGe0(benv);
  const lelen = xaO2BceEnvLelen(benv);
  const ltbnd = xaO2BceEnvLtbnd(benv);
  const maxk = xaO2BceEnvMaxk(benv);
  if ((numberp(e1) && al_truthy(xaFixnumFits(e1)))) {
    if ((symbolp(e2) && (xaSbHasP(al_str(e2), mset) === null))) {
      const nm2 = al_str(e2);
      const ntenv2 = (al_truthy(isfx) ? xaAvlPut(nm2, 1n, tenv) : tenv);
      const nge2 = (
        ((al_truthy(isfx) || al_truthy(xaO2BceKnownFixP(nm2, benv))) &&
          ((al_eq(cop, sym("lt")) && (e1 >= -1n)) || (al_eq(cop, sym("le")) && (e1 >= 0n))))
          ? xaAvlPut(nm2, true, ge0)
          : ge0
      );
      return xaO2BceEnvMk(shad, ntenv2, nge2, lelen, ltbnd, maxk);
    } else {
      return benv;
    }
  } else if (((symbolp(e1) === null) || (!(xaSbHasP(al_str(e1), mset) === null)))) {
    return benv;
  } else {
    const nm = al_str(e1);
    const ntenv = (al_truthy(isfx) ? xaAvlPut(nm, 1n, tenv) : tenv);
    const isfix = (al_truthy(isfx) ? isfx : xaO2BceKnownFixP(nm, benv));
    if ((numberp(e2) && al_truthy(xaFixnumFits(e2)))) {
      const ub = (al_eq(cop, sym("lt")) ? (e2 - 1n) : e2);
      return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, (al_truthy(isfix) ? xaO2BceAddMaxk(nm, ub, maxk) : maxk));
    } else if (symbolp(e2)) {
      const nltb = (
        (xaSbHasP(al_str(e2), mset) === null)
          ? xaO2BceAddLtbnd(nm, cons(sym("var"), al_str(e2)), ltbnd)
          : ltbnd
      );
      return xaO2BceEnvMk(shad, ntenv, ge0, lelen, nltb, maxk);
    } else {
      const lc = xaO2BceLenCallVar(e2, shad, funs, mset);
      if ((!(lc === null))) {
        const nlel = (al_truthy(isfix) ? xaO2BceAddLelen(nm, tail(lc), lelen) : lelen);
        return xaO2BceEnvMk(shad, ntenv, ge0, nlel, xaO2BceAddLtbnd(nm, cons(sym("len"), tail(lc)), ltbnd), maxk);
      } else if ((pairp(e2) && symbolp(head(e2)) && al_equal(xaListLen(tail(e2)), 2n))) {
        const rhn = al_str(head(e2));
        if (((al_equal(rhn, "fx-") || al_equal(rhn, "-")) && al_truthy(xaO2BceUnshadBiP(rhn, shad, funs)))) {
          const ra0 = nth(1n, e2);
          const rk = nth(2n, e2);
          if ((numberp(rk) && (rk >= 0n) && al_truthy(xaFixnumFits(rk)))) {
            const rlc = xaO2BceLenCallVar(ra0, shad, funs, mset);
            if ((!(rlc === null))) {
              const nlel = (al_truthy(isfix) ? xaO2BceAddLelen(nm, tail(rlc), lelen) : lelen);
              return xaO2BceEnvMk(shad, ntenv, ge0, nlel, xaO2BceAddLtbnd(nm, cons(sym("len"), tail(rlc)), ltbnd), maxk);
            } else if ((symbolp(ra0) &&
              (xaSbHasP(al_str(ra0), mset) === null) &&
              al_truthy(xaO2BceAvlTrue(al_str(ra0), ge0)))) {
              return xaO2BceEnvMk(shad, ntenv, ge0, lelen, xaO2BceAddLtbnd(nm, cons(sym("var"), al_str(ra0)), ltbnd), maxk);
            } else {
              return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk);
            }
          } else {
            return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk);
          }
        } else {
          return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk);
        }
      } else {
        return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk);
      }
    }
  }
}

/** Path-refines `benv` from an `e1 = e2` equality against a non-negative constant or container `(len ctr)`. */
function xaO2BceNarrowCmpEq(isfx, e1, e2, benv, funs, mset) {
  const shad = xaO2BceEnvShad(benv);
  const tenv = xaO2BceEnvTenv(benv);
  const ge0 = xaO2BceEnvGe0(benv);
  const lelen = xaO2BceEnvLelen(benv);
  const maxk = xaO2BceEnvMaxk(benv);
  if ((symbolp(e1) &&
    (xaSbHasP(al_str(e1), mset) === null) &&
    numberp(e2) &&
    (e2 >= 0n) &&
    al_truthy(xaFixnumFits(e2)))) {
    const nm = al_str(e1);
    const ntenv = (al_truthy(isfx) ? xaAvlPut(nm, 1n, tenv) : tenv);
    if ((al_truthy(isfx) || al_truthy(xaO2BceKnownFixP(nm, benv)))) {
      return xaO2BceEnvMk(shad, ntenv, xaAvlPut(nm, true, ge0), lelen, xaO2BceEnvLtbnd(benv), xaO2BceAddMaxk(nm, e2, maxk));
    } else {
      return benv;
    }
  } else if ((symbolp(e2) &&
    (xaSbHasP(al_str(e2), mset) === null) &&
    numberp(e1) &&
    (e1 >= 0n) &&
    al_truthy(xaFixnumFits(e1)))) {
    const nm = al_str(e2);
    const ntenv = (al_truthy(isfx) ? xaAvlPut(nm, 1n, tenv) : tenv);
    if ((al_truthy(isfx) || al_truthy(xaO2BceKnownFixP(nm, benv)))) {
      return xaO2BceEnvMk(shad, ntenv, xaAvlPut(nm, true, ge0), lelen, xaO2BceEnvLtbnd(benv), xaO2BceAddMaxk(nm, e1, maxk));
    } else {
      return benv;
    }
  } else {
    const lc2 = (
      (symbolp(e1) && (xaSbHasP(al_str(e1), mset) === null))
        ? xaO2BceLenCallVar(e2, shad, funs, mset)
        : null
    );
    if ((!(lc2 === null))) {
      const nm = al_str(e1);
      const ntenv = (al_truthy(isfx) ? xaAvlPut(nm, 1n, tenv) : tenv);
      if ((al_truthy(isfx) || al_truthy(xaO2BceKnownFixP(nm, benv)))) {
        return xaO2BceEnvMk(shad, ntenv, xaAvlPut(nm, true, ge0), xaO2BceAddLelen(nm, tail(lc2), lelen), xaO2BceEnvLtbnd(benv), maxk);
      } else {
        return benv;
      }
    } else {
      const lc1 = (
        (symbolp(e2) && (xaSbHasP(al_str(e2), mset) === null))
          ? xaO2BceLenCallVar(e1, shad, funs, mset)
          : null
      );
      if ((!(lc1 === null))) {
        const nm = al_str(e2);
        const ntenv = (al_truthy(isfx) ? xaAvlPut(nm, 1n, tenv) : tenv);
        if ((al_truthy(isfx) || al_truthy(xaO2BceKnownFixP(nm, benv)))) {
          return xaO2BceEnvMk(shad, ntenv, xaAvlPut(nm, true, ge0), xaO2BceAddLelen(nm, tail(lc1), lelen), xaO2BceEnvLtbnd(benv), maxk);
        } else {
          return benv;
        }
      } else {
        return benv;
      }
    }
  }
}

/** Pushes sub-conditions tagged with truth polarity `wt` onto the BCE branch-refinement worklist. */
function xaO2BceNarrowPush(xs, wt, wl) {
  if ((xs === null)) {
    return wl;
  } else {
    return xaO2BceNarrowPush(tail(xs), wt, cons(cons(head(xs), wt), wl));
  }
}

/** Explicit-stack path-refiner propagating `and`/`or`/`not`, container predicates, and integer comparisons into `benv`. */
function xaO2BceNarrowLoop(wl, benv, funs, mset) {
  if ((wl === null)) {
    return benv;
  } else {
    const it = head(wl);
    const rem = tail(wl);
    const e = head(it);
    const wt = tail(it);
    if (((pairp(e) === null) || (symbolp(head(e)) === null))) {
      return xaO2BceNarrowLoop(rem, benv, funs, mset);
    } else {
      const hn = al_str(head(e));
      const args = tail(e);
      const shad = xaO2BceEnvShad(benv);
      if ((al_truthy(wt) && al_equal(hn, "and"))) {
        return xaO2BceNarrowLoop(xaO2BceNarrowPush(reverse(args), true, rem), benv, funs, mset);
      } else if (((wt === null) && al_equal(hn, "or"))) {
        return xaO2BceNarrowLoop(xaO2BceNarrowPush(reverse(args), null, rem), benv, funs, mset);
      } else if (((al_equal(hn, "not") || al_equal(hn, "null")) &&
        pairp(args) &&
        (tail(args) === null) &&
        al_truthy(xaO2BceUnshadBiP(hn, shad, funs)))) {
        return xaO2BceNarrowLoop(cons(cons(head(args), al_bool((wt === null))), rem), benv, funs, mset);
      } else if ((xaO2BceUnshadBiP(hn, shad, funs) === null)) {
        return xaO2BceNarrowLoop(rem, benv, funs, mset);
      } else {
        const pt = ((al_truthy(wt) && pairp(args) && (tail(args) === null)) ? xaO2BcePredTyp(hn) : null);
        if (((!(pt === null)) && symbolp(head(args)) && (xaSbHasP(al_str(head(args)), mset) === null))) {
          const nbenv = xaO2BceEnvMk(shad, xaAvlPut(al_str(head(args)), pt, xaO2BceEnvTenv(benv)), xaO2BceEnvGe0(benv), xaO2BceEnvLelen(benv), xaO2BceEnvLtbnd(benv), xaO2BceEnvMaxk(benv));
          return xaO2BceNarrowLoop(rem, nbenv, funs, mset);
        } else if (al_equal(xaListLen(args), 2n)) {
          const cop = xaO2BceCmpOp(hn, wt);
          if ((cop === null)) {
            return xaO2BceNarrowLoop(rem, benv, funs, mset);
          } else {
            const isfx = xaO2BceFxCmpOpP(hn);
            const nbenv = ((al_eq(cop, sym("lt")) || al_eq(cop, sym("le"))) ? xaO2BceNarrowCmpLt(cop, isfx, head(args), nth(1n, args), benv, funs, mset) : (al_eq(cop, sym("gt")) ? xaO2BceNarrowCmpLt(sym("lt"), isfx, nth(1n, args), head(args), benv, funs, mset) : (al_eq(cop, sym("ge")) ? xaO2BceNarrowCmpLt(sym("le"), isfx, nth(1n, args), head(args), benv, funs, mset) : xaO2BceNarrowCmpEq(isfx, head(args), nth(1n, args), benv, funs, mset))));
            return xaO2BceNarrowLoop(rem, nbenv, funs, mset);
          }
        } else {
          return xaO2BceNarrowLoop(rem, benv, funs, mset);
        }
      }
    }
  }
}

/** Refines `benv` along the true (`wt=t`) or false (`wt=nil`) branch of a condition expression `tst`. */
function xaO2BceNarrow(tst, wt, benv, funs, mset) {
  return xaO2BceNarrowLoop([cons(tst, wt)], benv, funs, mset);
}

/** Checks whether a variable has an upper bound (`lelen`, `maxk`, or `ltbnd`) preventing `i + k` fixnum overflow. */
function xaO2BceVarBoundedP(nm, benv) {
  if ((al_truthy(xaO2BceAvlTrue(nm, xaO2BceEnvLelen(benv))) ||
    al_truthy(xaO2BceAvlTrue(nm, xaO2BceEnvMaxk(benv))))) {
    return true;
  } else {
    const hit = xaAvlGet(nm, xaO2BceEnvLtbnd(benv));
    if (((hit === null) || (tail(hit) === null))) {
      return null;
    } else {
      return xaO2BceLtbndBoundedP(tail(hit), benv);
    }
  }
}

/** Checks whether any `ltbnd` target of a variable is a container length or itself upper-bounded in `lelen`/`maxk`. */
function xaO2BceLtbndBoundedP(bnds, benv) {
  if ((bnds === null)) {
    return null;
  } else {
    const b = head(bnds);
    if (al_eq(head(b), sym("len"))) {
      return true;
    } else {
      const bnm = tail(b);
      if ((al_truthy(xaO2BceAvlTrue(bnm, xaO2BceEnvLelen(benv))) ||
        al_truthy(xaO2BceAvlTrue(bnm, xaO2BceEnvMaxk(benv))))) {
        return true;
      } else {
        return xaO2BceLtbndBoundedP(tail(bnds), benv);
      }
    }
  }
}

/**
 * Checks whether an operand is bounded above (safe fixnum constant, bounded variable, or length call) so `+
 * k` cannot overflow.
 */
function xaO2BceExprBoundedP(expr, benv, funs, mset) {
  if (numberp(expr)) {
    return (al_truthy(xaFixnumFits(expr)) ? al_bool((expr <= 1000000000000n)) : null);
  } else if (symbolp(expr)) {
    return xaO2BceVarBoundedP(al_str(expr), benv);
  } else if ((pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && (tail(tail(expr)) === null))) {
    const hn = al_str(head(expr));
    return (al_truthy(xaO2BceGe0LenOpP(hn)) ? xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs) : null);
  } else {
    return null;
  }
}

/** Proves `(+ a k) >= 0` without fixnum overflow when `a` is non-negative/bounded and `0 <= k <= 1024`. */
function xaO2BceAddGe0PairP(a, k, benv, funs, mset) {
  if (((numberp(k) === null) || (k < 0n) || (xaFixnumFits(k) === null))) {
    return null;
  } else if (numberp(a)) {
    return (
      (a >= 0n)
        ? (
          al_truthy(xaFixnumFits(a))
            ? (() => {
              const s = (a + k);
              return ((s >= 0n) ? xaFixnumFits(s) : null);
            })()
            : null
        )
        : null
    );
  } else {
    return (
      (k <= 1024n)
        ? (
          al_truthy(xaO2BceExprBoundedP(a, benv, funs, mset))
            ? (symbolp(a) ? xaO2BceAvlTrue(al_str(a), xaO2BceEnvGe0(benv)) : pairp(a))
            : null
        )
        : null
    );
  }
}

/**
 * Proves an argument expression is statically `>= 0` (non-negative constant, `ge0` var, length call, or
 * bounded `a + k`).
 */
function xaO2BceArgGe0P(expr, benv, funs, mset) {
  if (numberp(expr)) {
    return ((expr >= 0n) ? xaFixnumFits(expr) : null);
  } else if (symbolp(expr)) {
    return xaO2BceAvlTrue(al_str(expr), xaO2BceEnvGe0(benv));
  } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = al_str(head(expr));
    const args = tail(expr);
    const argc = xaListLen(args);
    if ((xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs) === null)) {
      return null;
    } else if (al_equal(argc, 1n)) {
      return xaO2BceGe0LenOpP(hn);
    } else if ((al_equal(argc, 2n) && (al_equal(hn, "fx+") || al_equal(hn, "+")))) {
      return al_or(
        xaO2BceAddGe0PairP(head(args), nth(1n, args), benv, funs, mset),
        () => xaO2BceAddGe0PairP(nth(1n, args), head(args), benv, funs, mset)
      );
    } else {
      return null;
    }
  }
}

/** Collects `(ctr-type . ctr-var)` pairs proving `expr <= (len ctr)` (handling `(len v)`, `lelen` vars, and `x - c`). */
function xaO2BceExprLelenPairs(expr, benv, funs, mset) {
  const lc = xaO2BceLenCallVar(expr, xaO2BceEnvShad(benv), funs, mset);
  if ((!(lc === null))) {
    return [lc];
  } else if (symbolp(expr)) {
    const hit = xaAvlGet(al_str(expr), xaO2BceEnvLelen(benv));
    if ((hit === null)) {
      return null;
    } else {
      return xaO2BceWrapAnyVars(tail(hit), null);
    }
  } else if ((pairp(expr) && symbolp(head(expr)) && al_equal(xaListLen(tail(expr)), 2n))) {
    const hn = al_str(head(expr));
    if (((al_equal(hn, "fx-") || al_equal(hn, "-")) &&
      al_truthy(xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs)))) {
      const c = nth(2n, expr);
      if ((numberp(c) && (c >= 0n) && (c <= 1024n))) {
        const a0 = nth(1n, expr);
        const lc0 = xaO2BceLenCallVar(a0, xaO2BceEnvShad(benv), funs, mset);
        if ((!(lc0 === null))) {
          return [lc0];
        } else if (symbolp(a0)) {
          const hit = xaAvlGet(al_str(a0), xaO2BceEnvLelen(benv));
          if (((!(hit === null)) && al_truthy(xaO2BceAvlTrue(al_str(a0), xaO2BceEnvGe0(benv))))) {
            return xaO2BceWrapAnyVars(tail(hit), null);
          } else {
            return null;
          }
        } else {
          return null;
        }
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

/** Wraps bare container variable names as `("any" . var)` pairs for uniform `lelen` matching. */
function xaO2BceWrapAnyVars(vs, acc) {
  if ((vs === null)) {
    return acc;
  } else {
    return xaO2BceWrapAnyVars(tail(vs), cons(cons("any", head(vs)), acc));
  }
}

/**
 * Verifies an argument's `lelen` proof matches container argument `vnm` and confirms `vnm` has a valid
 * indexed container type.
 */
function xaO2BceLelenMatchVkP(pairs, vnm, pt_k, tenv) {
  if ((pairs === null)) {
    return null;
  } else {
    const p = head(pairs);
    const ltp = head(p);
    const lvn = tail(p);
    if (al_equal(lvn, vnm)) {
      if (al_truthy(xaO2BceCtrTypP(pt_k))) {
        return true;
      } else if (((!(al_equal(ltp, "any"))) && al_truthy(xaO2BceCtrTypP(ltp)))) {
        return true;
      } else {
        const thit = xaAvlGet(vnm, tenv);
        return ((!(thit === null)) ? xaO2BceCtrTypP(tail(thit)) : null);
      }
    } else {
      return xaO2BceLelenMatchVkP(tail(pairs), vnm, pt_k, tenv);
    }
  }
}

/** Builds an AVL set of shadowed variable names to purge stale relational BCE facts. */
function xaO2BceNamesToSet(names, acc) {
  if (((names === null) || (pairp(names) === null))) {
    return acc;
  } else {
    const x = head(names);
    const nacc = (symbolp(x) ? xaAvlPut(al_str(x), true, acc) : (stringp(x) ? xaAvlPut(x, true, acc) : acc));
    return xaO2BceNamesToSet(tail(names), nacc);
  }
}

/** Removes shadowed container variable names from one variable's `lelen` target list. */
function xaO2BceFilterLelenVals(vs, badset, acc) {
  if ((vs === null)) {
    return reverse(acc);
  } else {
    const v = head(vs);
    return xaO2BceFilterLelenVals(tail(vs), badset, ((xaSbHasP(v, badset) === null) ? cons(v, acc) : acc));
  }
}

/** Removes bounds referencing shadowed variables from one variable's `ltbnd` target list. */
function xaO2BceFilterLtbndVals(bs, badset, acc) {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    const b = head(bs);
    return xaO2BceFilterLtbndVals(tail(bs), badset, ((xaSbHasP(tail(b), badset) === null) ? cons(b, acc) : acc));
  }
}

/** Prunes invalidated variables from each key's `ltbnd` or `lelen` fact list in a BCE map, dropping keys whose entries empty out. */
function xaO2BcePurgeKeys(ks, tr, islt, badset, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const val = tr.get(k);
    if ((val === null)) {
      return xaO2BcePurgeKeys(tail(ks), tr, islt, badset, acc);
    } else {
      const fval = (
        al_truthy(islt)
          ? xaO2BceFilterLtbndVals(val, badset, null)
          : xaO2BceFilterLelenVals(val, badset, null)
      );
      const nacc = (al_equal(fval, val) ? acc : ((fval === null) ? xaO2BceDelKey(acc, k) : xaAvlPut(k, fval, acc)));
      return xaO2BcePurgeKeys(tail(ks), tr, islt, badset, nacc);
    }
  }
}

/** Purges all relational `lelen`/`ltbnd` facts targeting any variable in `names` when those names are rebound. */
function xaO2BcePurgeTargetsBenv(names, benv) {
  const olel = xaO2BceEnvLelen(benv);
  const oltb = xaO2BceEnvLtbnd(benv);
  if (((olel === null) && (oltb === null))) {
    return benv;
  } else {
    const badset = xaO2BceNamesToSet(names, null);
    if ((badset === null)) {
      return benv;
    } else {
      const nlel = ((olel === null) ? null : xaO2BcePurgeKeys(mapKeys(olel), olel, null, badset, olel));
      const nltb = ((oltb === null) ? null : xaO2BcePurgeKeys(mapKeys(oltb), oltb, true, badset, oltb));
      if ((al_eq(nlel, olel) && al_eq(nltb, oltb))) {
        return benv;
      } else {
        return xaO2BceEnvMk(xaO2BceEnvShad(benv), xaO2BceEnvTenv(benv), xaO2BceEnvGe0(benv), nlel, nltb, xaO2BceEnvMaxk(benv));
      }
    }
  }
}

/** Clears all direct `tenv`/`ge0`/`lelen`/`ltbnd`/`maxk` facts for newly bound/shadowed variable names in `benv`. */
function xaO2BceClearNamesBenv(names, benv) {
  if (((names === null) || (pairp(names) === null))) {
    return benv;
  } else {
    const x = head(names);
    const nm = (symbolp(x) ? al_str(x) : (stringp(x) ? x : null));
    if ((nm === null)) {
      return xaO2BceClearNamesBenv(tail(names), benv);
    } else {
      const nshad = xaAvlPut(nm, true, xaO2BceEnvShad(benv));
      const ntenv = xaAvlPut(nm, 0n, xaO2BceEnvTenv(benv));
      const nge0 = xaO2BceDelKey(xaO2BceEnvGe0(benv), nm);
      const nlel = xaO2BceDelKey(xaO2BceEnvLelen(benv), nm);
      const nltb = xaO2BceDelKey(xaO2BceEnvLtbnd(benv), nm);
      const nmx = xaO2BceDelKey(xaO2BceEnvMaxk(benv), nm);
      return xaO2BceClearNamesBenv(tail(names), xaO2BceEnvMk(nshad, ntenv, nge0, nlel, nltb, nmx));
    }
  }
}

/** Soundly updates `benv` on lexical rebinding by clearing direct facts and purging relational bounds on shadowed names. */
function xaO2BceShadowNamesBenv(names, mset, benv) {
  return xaO2BcePurgeTargetsBenv(names, xaO2BceClearNamesBenv(names, benv));
}

/**
 * Propagates gradual type, `ge0`, `lelen`, `ltbnd`, and `maxk` facts from an unmutated `let`/`let*` RHS
 * into `cur-benv`.
 */
function xaO2BceBindOneFact(vn, rhs, outerBenv, curBenv, tstate, funs, mset) {
  if ((!(xaSbHasP(vn, mset) === null))) {
    return curBenv;
  } else {
    const rt = xaTypInferVal(rhs, xaO2BceEnvTenv(outerBenv), tstate);
    const ntenv = xaAvlPut(vn, rt, xaO2BceEnvTenv(curBenv));
    const nge0 = (
      al_truthy(xaO2BceArgGe0P(rhs, outerBenv, funs, mset))
        ? xaAvlPut(vn, true, xaO2BceEnvGe0(curBenv))
        : xaO2BceEnvGe0(curBenv)
    );
    const ps = xaO2BceExprLelenPairs(rhs, outerBenv, funs, mset);
    const nlel = xaO2BceAddLelenList(vn, ps, xaO2BceEnvLelen(curBenv));
    const nltb = (
      (symbolp(rhs) && (xaSbHasP(al_str(rhs), mset) === null))
        ? (() => {
          const rhit = xaAvlGet(al_str(rhs), xaO2BceEnvLtbnd(outerBenv));
          if (((rhit === null) || (tail(rhit) === null))) {
            return xaO2BceEnvLtbnd(curBenv);
          } else {
            return xaAvlPut(vn, tail(rhit), xaO2BceEnvLtbnd(curBenv));
          }
        })()
        : xaO2BceEnvLtbnd(curBenv)
    );
    const nmx = ((numberp(rhs) && al_truthy(xaFixnumFits(rhs))) ? xaO2BceAddMaxk(vn, rhs, xaO2BceEnvMaxk(curBenv)) : ((symbolp(rhs) && (xaSbHasP(al_str(rhs), mset) === null)) ? (() => {
      const mhit = xaAvlGet(al_str(rhs), xaO2BceEnvMaxk(outerBenv));
      if (((!(mhit === null)) && numberp(tail(mhit)))) {
        return xaO2BceAddMaxk(vn, tail(mhit), xaO2BceEnvMaxk(curBenv));
      } else {
        return xaO2BceEnvMaxk(curBenv);
      }
    })() : xaO2BceEnvMaxk(curBenv)));
    return xaO2BceEnvMk(xaO2BceEnvShad(curBenv), ntenv, nge0, nlel, nltb, nmx);
  }
}

/** Inserts every container variable from a list of `lelen` pairs into `vn`'s `lelen` entry. */
function xaO2BceAddLelenList(vn, ps, lelen) {
  if ((ps === null)) {
    return lelen;
  } else {
    return xaO2BceAddLelenList(vn, tail(ps), xaO2BceAddLelen(vn, tail(head(ps)), lelen));
  }
}

/** Counts occurrences of variable `nm` in a `let` binding list to guard against duplicate-binder unsoundness. */
function xaO2BceCountBnd(bnds, nm, cnt) {
  if ((bnds === null)) {
    return cnt;
  } else if (al_equal(al_str(xaMacBndVar(head(bnds))), nm)) {
    return xaO2BceCountBnd(tail(bnds), nm, (cnt + 1n));
  } else {
    return xaO2BceCountBnd(tail(bnds), nm, cnt);
  }
}

/** Propagates BCE facts across all non-duplicate parallel `let` bindings. */
function xaO2BceBindLetFacts(bnds, allb, outerBenv, curBenv, tstate, funs, mset) {
  if ((bnds === null)) {
    return curBenv;
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null))) {
      return xaO2BceBindLetFacts(tail(bnds), allb, outerBenv, curBenv, tstate, funs, mset);
    } else {
      const vn = al_str(xaMacBndVar(b0));
      const nb = (
        (xaO2BceCountBnd(allb, vn, 0n) > 1n)
          ? curBenv
          : xaO2BceBindOneFact(vn, nth(1n, b0), outerBenv, curBenv, tstate, funs, mset)
      );
      return xaO2BceBindLetFacts(tail(bnds), allb, outerBenv, nb, tstate, funs, mset);
    }
  }
}

/**
 * Checks that a self-recursive call passes both bound parameter `j` and container parameter `k` unchanged
 * and unshadowed.
 */
function xaO2BceSelfPairOkP(args, pnames, j, k, pshad) {
  const pnj = nth(j, pnames);
  const pnk = nth(k, pnames);
  const aj = nth(j, args);
  const ak = nth(k, args);
  return (
    symbolp(aj) &&
    (
      al_equal(al_str(aj), pnj) &&
      (
        al_bool((xaSbHasP(pnj, pshad) === null)) &&
        (symbolp(ak) && (al_equal(al_str(ak), pnk) && al_bool((xaSbHasP(pnk, pshad) === null))))
      )
    )
  );
}

/** Retains only `(j . k)` `lelen` candidate pairs that a self-recursive call preserves unchanged. */
function xaO2BceSelfFilterLelen(pairs, args, pnames, pshad, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const pr = head(pairs);
    if (al_truthy(xaO2BceSelfPairOkP(args, pnames, head(pr), tail(pr), pshad))) {
      return xaO2BceSelfFilterLelen(tail(pairs), args, pnames, pshad, cons(pr, acc));
    } else {
      return xaO2BceSelfFilterLelen(tail(pairs), args, pnames, pshad, acc);
    }
  }
}

/** Filters `(j . k)` `lelen` candidate pairs against an external call site's proven `arg_j <= (len arg_k)` facts. */
function xaO2BceFilterExtLelen(pairs, args, ptypes, benv, funs, mset, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const pr = head(pairs);
    const j = head(pr);
    const k = tail(pr);
    const ak = nth(k, args);
    const ok = (
      symbolp(ak)
        ? (() => {
          const vnm = al_str(ak);
          return (
            (!(al_equal(vnm, "t")))
              ? (
                (!(al_equal(vnm, "nil")))
                  ? (
                    (xaSbHasP(vnm, mset) === null)
                      ? (() => {
                        const ps = xaO2BceExprLelenPairs(nth(j, args), benv, funs, mset);
                        const pt_k = ((ptypes === null) ? 0n : nth(k, ptypes));
                        return xaO2BceLelenMatchVkP(ps, vnm, pt_k, xaO2BceEnvTenv(benv));
                      })()
                      : null
                  )
                  : null
              )
              : null
          );
        })()
        : null
    );
    if (al_truthy(ok)) {
      return xaO2BceFilterExtLelen(tail(pairs), args, ptypes, benv, funs, mset, cons(pr, acc));
    } else {
      return xaO2BceFilterExtLelen(tail(pairs), args, ptypes, benv, funs, mset, acc);
    }
  }
}

/** Verifies an incremented loop index `i + k` is guarded by `i < (len ctr)` or `i < bound_j` for a proven `lelen` pair. */
function xaO2BceSelfLelenUbP(ltb, pshad, ge0, lepairs, pnames) {
  if ((ltb === null)) {
    return null;
  } else {
    const b = head(ltb);
    if (al_eq(head(b), sym("len"))) {
      if ((al_truthy(xaStrInListP(tail(b), pnames)) && (xaSbHasP(tail(b), pshad) === null))) {
        return true;
      } else {
        return xaO2BceSelfLelenUbP(tail(ltb), pshad, ge0, lepairs, pnames);
      }
    } else {
      const bj = tail(b);
      if (((xaSbHasP(bj, pshad) === null) &&
        al_truthy(xaO2BceAvlTrue(bj, ge0)) &&
        al_truthy(xaO2BceHasPjInPairsP(bj, pnames, lepairs)))) {
        return true;
      } else {
        return xaO2BceSelfLelenUbP(tail(ltb), pshad, ge0, lepairs, pnames);
      }
    }
  }
}

/** Checks whether parameter name `pj` is the upper-bound variable of any active `(j . k)` `lelen` pair. */
function xaO2BceHasPjInPairsP(pj, pnames, lepairs) {
  if ((lepairs === null)) {
    return null;
  } else {
    const pr = head(lepairs);
    if (al_equal(nth(head(pr), pnames), pj)) {
      return true;
    } else {
      return xaO2BceHasPjInPairsP(pj, pnames, tail(lepairs));
    }
  }
}

/**
 * Proves a self-recursive step `(fx+ i k)` (`1 <= k <= 1024`) stays `>= 0` without overflow because `i` is
 * `ge0` and upper-bounded.
 */
function xaO2BceSelfStepGe0P(arg, pn, pshad, benv, lepairs, funs, pnames) {
  if (((pairp(arg) === null) || (symbolp(head(arg)) === null))) {
    return null;
  } else {
    const hn = al_str(head(arg));
    const args = tail(arg);
    if (((!(al_equal(xaListLen(args), 2n))) ||
      (xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs) === null))) {
      return null;
    } else if ((al_equal(hn, "fx+") || al_equal(hn, "+"))) {
      const a0 = head(args);
      const a1 = nth(1n, args);
      const k = ((symbolp(a0) && al_equal(al_str(a0), pn) && (xaSbHasP(pn, pshad) === null)) ? a1 : ((symbolp(a1) && al_equal(al_str(a1), pn) && (xaSbHasP(pn, pshad) === null)) ? a0 : null));
      if ((numberp(k) && (k >= 1n) && (k <= 1024n))) {
        const lhit = xaAvlGet(pn, xaO2BceEnvLtbnd(benv));
        const ge0 = xaO2BceEnvGe0(benv);
        return (
          (!(lhit === null))
            ? (
              al_truthy(xaO2BceAvlTrue(pn, ge0))
                ? xaO2BceSelfLelenUbP(tail(lhit), pshad, ge0, lepairs, pnames)
                : null
            )
            : null
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Intersects `ge0` parameter flags on a self-recursive call, allowing unchanged pass-through, `>= 0` const,
 * or guarded `i + k` steps.
 */
function xaO2BceMergeSelfGe0(flags, args, pnames, pshad, benv, lepairs, funs, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaO2BceMergeSelfGe0(tail(flags), tail(args), pnames, pshad, benv, lepairs, funs, cons(0n, acc));
    } else {
      const a0 = head(args);
      const pn = head(pnames);
      const ok = (
        (symbolp(a0) && al_equal(al_str(a0), pn) && (xaSbHasP(pn, pshad) === null))
          ? true
          : al_or(
            (numberp(a0) ? ((a0 >= 0n) ? xaFixnumFits(a0) : null) : null),
            () => xaO2BceSelfStepGe0P(a0, pn, pshad, benv, lepairs, funs, pnames)
          )
      );
      return xaO2BceMergeSelfGe0(tail(flags), tail(args), tail(pnames), pshad, benv, lepairs, funs, cons((al_truthy(ok) ? 1n : 0n), acc));
    }
  }
}

/** Intersects `ge0` parameter flags on an external call site using `xa-o2-bce-arg-ge0-p`. */
function xaO2BceMergeExtGe0(flags, args, benv, funs, mset, acc) {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaO2BceMergeExtGe0(tail(flags), tail(args), benv, funs, mset, cons(0n, acc));
    } else {
      const ok = xaO2BceArgGe0P(head(args), benv, funs, mset);
      return xaO2BceMergeExtGe0(tail(flags), tail(args), benv, funs, mset, cons((al_truthy(ok) ? 1n : 0n), acc));
    }
  }
}

/**
 * Marks a function as escaped (first-class value or arity mismatch) in the BCE table, clearing all its
 * range invariants.
 */
function xaO2BceMarkEsc(nm, tbl) {
  const ent = xaSbGetVal(nm, tbl);
  if ((ent === null)) {
    return tbl;
  } else if (al_truthy(nth(0n, ent))) {
    return tbl;
  } else {
    return xaSbPut(nm, [true, nth(1n, ent), null, null], tbl);
  }
}

/** Return true if every flag in a BCE `ge0` flag list is already `0`. */
function xaO2BceFlagsAllZeroP(fs) {
  if ((fs === null)) {
    return true;
  } else if (al_equal(head(fs), 1n)) {
    return null;
  } else {
    return xaO2BceFlagsAllZeroP(tail(fs));
  }
}

/** Records a direct call site against the BCE table in `lelen`, `ge0`, or `both` mode for fixpoint convergence. */
function xaO2BceRecordCall(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl) {
  const ent = xaSbGetVal(hn, tbl);
  if ((ent === null)) {
    return tbl;
  } else if (al_truthy(nth(0n, ent))) {
    return tbl;
  } else {
    const frec = xaSbGetVal(hn, funs);
    if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
      return xaO2BceMarkEsc(hn, tbl);
    } else {
      const olel = nth(2n, ent);
      const oge0 = nth(3n, ent);
      const oseen = nth(1n, ent);
      if ((al_truthy(oseen) && (olel === null) && al_truthy(xaO2BceFlagsAllZeroP(oge0)))) {
        return tbl;
      } else {
        const fi = xaSbGetVal(hn, finfo);
        const pnames = nth(0n, fi);
        const ptypes = nth(1n, fi);
        if (al_eq(mode, sym("both"))) {
          const nlel = ((olel === null) ? null : (al_equal(hn, curfn) ? xaO2BceSelfFilterLelen(olel, args, pnames, pshad, null) : xaO2BceFilterExtLelen(olel, args, ptypes, benv, funs, mset, null)));
          const nge0 = (
            al_equal(hn, curfn)
              ? xaO2BceMergeSelfGe0(oge0, args, pnames, pshad, benv, nlel, funs, null)
              : xaO2BceMergeExtGe0(oge0, args, benv, funs, mset, null)
          );
          const nseen = (al_truthy(oseen) ? oseen : al_bool((!(al_equal(hn, curfn)))));
          return xaSbPut(hn, [null, nseen, nlel, nge0], tbl);
        } else if (al_eq(mode, sym("lelen"))) {
          const nlel = ((olel === null) ? null : (al_equal(hn, curfn) ? xaO2BceSelfFilterLelen(olel, args, pnames, pshad, null) : xaO2BceFilterExtLelen(olel, args, ptypes, benv, funs, mset, null)));
          const nseen = (al_truthy(oseen) ? oseen : al_bool((!(al_equal(hn, curfn)))));
          return xaSbPut(hn, [null, nseen, nlel, oge0], tbl);
        } else {
          const nge0 = (
            al_equal(hn, curfn)
              ? xaO2BceMergeSelfGe0(oge0, args, pnames, pshad, benv, olel, funs, null)
              : xaO2BceMergeExtGe0(oge0, args, benv, funs, mset, null)
          );
          const nseen = (al_truthy(oseen) ? oseen : al_bool((!(al_equal(hn, curfn)))));
          return xaSbPut(hn, [null, nseen, olel, nge0], tbl);
        }
      }
    }
  }
}

/** Pushes expressions paired with `(benv pshad)` onto the BCE call-site scanner stack. */
function xaO2BcePushList(xs, benv, pshad, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2BcePushList(tail(xs), benv, pshad, cons([head(xs), benv, pshad], stk));
  }
}

/** Pushes `and`/`or` operands onto the BCE stack, refining `benv` across short-circuiting left-to-right conditions. */
function xaO2BcePushAndor(args, isand, benv, pshad, funs, mset, stk) {
  if ((args === null)) {
    return stk;
  } else if ((tail(args) === null)) {
    return cons([head(args), benv, pshad], stk);
  } else {
    const a0 = head(args);
    const nb = xaO2BceNarrow(a0, isand, benv, funs, mset);
    return xaO2BcePushAndor(tail(args), isand, nb, pshad, funs, mset, cons([a0, benv, pshad], stk));
  }
}

/**
 * Pushes `cond` clauses onto the BCE stack, refining each body with its test true and later clauses with
 * earlier tests false.
 */
function xaO2BcePushCond(cls, benv, pshad, funs, globs, mset, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaO2BcePushCond(tail(cls), benv, pshad, funs, globs, mset, stk);
    } else {
      const tst = head(cl);
      const cbody = tail(cl);
      const isdef = xaO2TfCondKwP(tst, xaO2BceEnvShad(benv), funs, globs);
      const tbenv = (al_truthy(isdef) ? benv : xaO2BceNarrow(tst, true, benv, funs, mset));
      const nbenv = (
        (al_truthy(isdef) || al_truthy(xaCondIsDefaultP(tst, xaAvlGet("t", xaO2BceEnvShad(benv)))))
          ? benv
          : xaO2BceNarrow(tst, null, benv, funs, mset)
      );
      const s1 = xaO2BcePushList(cbody, tbenv, pshad, stk);
      const s2 = (al_truthy(isdef) ? s1 : cons([tst, benv, pshad], s1));
      return xaO2BcePushCond(tail(cls), nbenv, pshad, funs, globs, mset, s2);
    }
  }
}

/** Pushes `case` clause bodies onto the BCE call-site scanner stack. */
function xaO2BcePushCase(cls, benv, pshad, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const s1 = (pairp(cl) ? xaO2BcePushList(tail(cl), benv, pshad, stk) : stk);
    return xaO2BcePushCase(tail(cls), benv, pshad, s1);
  }
}

/** Sequentially pushes `let*` RHSs, shadowing and propagating BCE facts into each subsequent binding and body. */
function xaO2BcePushLetstar(bnds, lbody, benv, pshad, tstate, funs, mset, stk) {
  if ((bnds === null)) {
    return xaO2BcePushList(lbody, benv, pshad, stk);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null) || (symbolp(xaMacBndVar(b0)) === null))) {
      return xaO2BcePushLetstar(tail(bnds), lbody, benv, pshad, tstate, funs, mset, stk);
    } else {
      const vsym = xaMacBndVar(b0);
      const vn = al_str(vsym);
      const rhs = nth(1n, b0);
      const s1 = cons([rhs, benv, pshad], stk);
      const b1 = xaO2BceShadowNamesBenv([vsym], mset, benv);
      const nb0 = xaO2BceBindOneFact(vn, rhs, benv, b1, tstate, funs, mset);
      const nb = xaO2BcePurgeTargetsBenv([vn], nb0);
      return xaO2BcePushLetstar(tail(bnds), lbody, nb, xaAvlPut(vn, true, pshad), tstate, funs, mset, s1);
    }
  }
}

/** Pushes only compound expressions and symbols present in `tbl` onto the BCE call-site scanner stack. */
function xaO2BcePushListTbl(xs, benv, pshad, tbl, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    const x = head(xs);
    return xaO2BcePushListTbl(tail(xs), benv, pshad, tbl, (
      (pairp(x) || (symbolp(x) && al_truthy(xaSbHasP(al_str(x), tbl))))
        ? cons([x, benv, pshad], stk)
        : stk
    ));
  }
}

/**
 * Explicit-stack BCE call-site scanner tracking flow-sensitive `>= 0` and `< (len c)` facts across `if`, `cond`,
 * `and`/`or`, `let`/`let*`, and `while`.
 */
function xaO2BceScanLoop(stk, curfn, mode, tstate, funs, globs, mset, finfo, tbl) {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, top);
    const benv = nth(1n, top);
    const pshad = nth(2n, top);
    const shad = xaO2BceEnvShad(benv);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((al_truthy(xaSbHasP(nm, tbl)) && (xaSbHasP(nm, shad) === null))) {
        return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, xaO2BceMarkEsc(nm, tbl));
      } else {
        return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2BceScanLoop(xaO2BcePushListTbl(expr, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
          }
          case sym("if"):
          {
            const argc = xaListLen(args);
            if (((argc < 2n) || (argc > 3n))) {
              return xaO2BceScanLoop(xaO2BcePushListTbl(args, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            } else {
              const tst = head(args);
              const s1 = (
                (argc === 3n)
                  ? (() => {
                    const e2 = nth(2n, args);
                    if ((pairp(e2) || (symbolp(e2) && al_truthy(xaSbHasP(al_str(e2), tbl))))) {
                      return cons([e2, xaO2BceNarrow(tst, null, benv, funs, mset), pshad], rem);
                    } else {
                      return rem;
                    }
                  })()
                  : rem
              );
              const e1 = nth(1n, args);
              const s2 = (
                (pairp(e1) || (symbolp(e1) && al_truthy(xaSbHasP(al_str(e1), tbl))))
                  ? cons([e1, xaO2BceNarrow(tst, true, benv, funs, mset), pshad], s1)
                  : s1
              );
              return xaO2BceScanLoop((
                (pairp(tst) || (symbolp(tst) && al_truthy(xaSbHasP(al_str(tst), tbl))))
                  ? cons([tst, benv, pshad], s2)
                  : s2
              ), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            }
          }
          case sym("and"):
          {
            return xaO2BceScanLoop(xaO2BcePushAndor(args, true, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
          }
          case sym("or"):
          {
            return xaO2BceScanLoop(xaO2BcePushAndor(args, null, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
          }
          case sym("cond"):
          {
            return xaO2BceScanLoop(xaO2BcePushCond(args, benv, pshad, funs, globs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
          }
          case sym("case"):
          {
            const s1 = (
              pairp(args)
                ? cons([head(args), benv, pshad], xaO2BcePushCase(tail(args), benv, pshad, rem))
                : rem
            );
            return xaO2BceScanLoop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
          }
          case sym("let"):
          {
            if (((pairp(args) === null) ||
              (pairp(tail(args)) === null) ||
              (xaO2ScLetBndsOkP(head(args)) === null))) {
              return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            } else {
              const bnds = head(args);
              const bnames = xaO2LetBndNames(bnds, null);
              const b1 = xaO2BceShadowNamesBenv(bnames, mset, benv);
              const nb0 = xaO2BceBindLetFacts(bnds, bnds, benv, b1, tstate, funs, mset);
              const nb = xaO2BcePurgeTargetsBenv(bnames, nb0);
              const s1 = xaO2BcePushListTbl(tail(args), nb, xaSymSetAddList(bnames, pshad), tbl, rem);
              return xaO2BceScanLoop(xaO2BcePushListTbl(xaO2CollectRhss(bnds, null), benv, pshad, tbl, s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            }
          }
          case sym("let*"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            } else {
              return xaO2BceScanLoop(xaO2BcePushLetstar(head(args), tail(args), benv, pshad, tstate, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            }
          }
          case sym("mv-let"):
          {
            if (((pairp(args) === null) ||
              (pairp(tail(args)) === null) ||
              (xaProperListP(head(args)) === null) ||
              (xaO2ScAllSymsP(head(args)) === null))) {
              return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            } else {
              const vars = head(args);
              const nb = xaO2BceShadowNamesBenv(vars, mset, benv);
              const s1 = cons(
                [nth(1n, args), benv, pshad],
                xaO2BcePushListTbl(tail(tail(args)), nb, xaSymSetAddList(vars, pshad), tbl, rem)
              );
              return xaO2BceScanLoop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            }
          }
          case sym("lambda"):
          {
            if (((pairp(args) === null) ||
              (xaProperListP(head(args)) === null) ||
              (xaO2ScAllSymsP(head(args)) === null))) {
              return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            } else {
              const ps = head(args);
              const nb = xaO2BceShadowNamesBenv(ps, mset, benv);
              return xaO2BceScanLoop(xaO2BcePushListTbl(tail(args), nb, xaSymSetAddList(ps, pshad), tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
            }
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
              } else if (al_equal(hn, "__xa_while")) {
                if ((pairp(args) === null)) {
                  return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl);
                } else {
                  const s1 = xaO2BcePushListTbl(tail(args), xaO2BceNarrow(head(args), true, benv, funs, mset), pshad, tbl, rem);
                  return xaO2BceScanLoop(cons([head(args), benv, pshad], s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
                }
              } else if ((al_equal(hn, "__xa_setq") || al_equal(hn, "__xa_uniq"))) {
                return xaO2BceScanLoop((pairp(tail(args)) ? cons([nth(1n, args), benv, pshad], rem) : rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl);
              } else {
                const tbl2 = (
                  (al_truthy(xaSbHasP(hn, tbl)) && (xaSbHasP(hn, shad) === null))
                    ? xaO2BceRecordCall(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                    : tbl
                );
                return xaO2BceScanLoop(xaO2BcePushListTbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2);
              }
            } else {
              const tbl2 = (
                (al_truthy(xaSbHasP(hn, tbl)) && (xaSbHasP(hn, shad) === null))
                  ? xaO2BceRecordCall(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                  : tbl
              );
              return xaO2BceScanLoop(xaO2BcePushListTbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2);
            }
          }
        }
      }
    }
  }
}

/**
 * Generates all candidate `(bound-param-idx . ctr-param-idx)` `lelen` pairs for unmutated parameters of a
 * `def-` function.
 */
function xaO2BceSeedLelen(pnames, ptypes, idx, allnames, alltypes, mset, seen, acc) {
  if ((pnames === null)) {
    return reverse(acc);
  } else {
    const pn = head(pnames);
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    const okj = (
      al_bool((!(al_equal(pn, "nil")))) &&
      (
        al_bool((!(al_equal(pn, "t")))) &&
        (
          al_bool((xaSbHasP(pn, seen) === null)) &&
          (al_bool((xaSbHasP(pn, mset) === null)) && (al_equal(pt, 0n) || al_equal(pt, 1n)))
        )
      )
    );
    const nacc = (al_truthy(okj) ? xaO2BceSeedLelenK(idx, pn, allnames, alltypes, 0n, mset, acc) : acc);
    return xaO2BceSeedLelen(tail(pnames), rpt, (idx + 1n), allnames, alltypes, mset, xaAvlPut(pn, true, seen), nacc);
  }
}

/** Pairs candidate bound parameter `j` with every distinct unmutated container-compatible parameter `k`. */
function xaO2BceSeedLelenK(j, pnj, klist, ktypes, k, mset, acc) {
  if ((klist === null)) {
    return acc;
  } else {
    const pnk = head(klist);
    const ptk = ((ktypes === null) ? 0n : head(ktypes));
    const rptk = ((ktypes === null) ? null : tail(ktypes));
    const okk = (
      (!(al_equal(j, k)))
        ? (
          (!(al_equal(pnk, "nil")))
            ? (
              (!(al_equal(pnk, "t")))
                ? ((xaSbHasP(pnk, mset) === null) ? (al_equal(ptk, 0n) ? true : xaO2BceCtrTypP(ptk)) : null)
                : null
            )
            : null
        )
        : null
    );
    return xaO2BceSeedLelenK(j, pnj, tail(klist), rptk, (k + 1n), mset, (al_truthy(okk) ? cons(cons(j, k), acc) : acc));
  }
}

/** Initializes per-parameter `ge0` candidate flags (`1` for unique unmutated `any`/`i64` params, `0` otherwise). */
function xaO2BceSeedGe0(pnames, ptypes, mset, seen, acc) {
  if ((pnames === null)) {
    return reverse(acc);
  } else {
    const pn = head(pnames);
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    const ok = (
      al_bool((!(al_equal(pn, "nil")))) &&
      (
        al_bool((!(al_equal(pn, "t")))) &&
        (
          al_bool((xaSbHasP(pn, seen) === null)) &&
          (al_bool((xaSbHasP(pn, mset) === null)) && (al_equal(pt, 0n) || al_equal(pt, 1n)))
        )
      )
    );
    return xaO2BceSeedGe0(tail(pnames), rpt, mset, xaAvlPut(pn, true, seen), cons((al_truthy(ok) ? 1n : 0n), acc));
  }
}

/** Returns `t` if any entry in a BCE `ge0` flag list is `1` (candidate non-negative parameter). */
function xaO2BceAnyGe0P(flags) {
  if ((flags === null)) {
    return null;
  } else if (al_equal(head(flags), 1n)) {
    return true;
  } else {
    return xaO2BceAnyGe0P(tail(flags));
  }
}

/**
 * Seeds untraced, non-exported `defun-local` functions with initial `lelen` and `ge0` candidate invariants for BCE,
 * skipping functions with no candidate facts and reusing precomputed `mres-tbl` entries when available.
 */
function xaO2BceInitCandsWith(names, mod, hasexps, expset, tfn, funs, ftypes, mresTbl, finfo, tbl) {
  if ((names === null)) {
    return cons(finfo, tbl);
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if ((frec === null)) {
      return xaO2BceInitCandsWith(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mresTbl, finfo, tbl);
    } else {
      const fid = head(frec);
      const arity = nth(1n, frec);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const lhit = xaSbGet(fn, xaCmodXcmlocals(mod));
      const isloc = ((!(lhit === null)) ? tail(lhit) : null);
      const isexp = al_bool((!(xaSbHasP(fn, expset) === null)));
      if (((isloc === null) ||
        al_truthy(isexp) ||
        (fid <= 0n) ||
        (arity <= 0n) ||
        (body === null) ||
        al_truthy(xaTraceMatchesP(tfn, fn)) ||
        al_equal(fn, "xa-std-lparen") ||
        al_equal(fn, "xa-std-rparen"))) {
        return xaO2BceInitCandsWith(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mresTbl, finfo, tbl);
      } else {
        const mhit = xaSbGetVal(fn, mresTbl);
        const mres = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
        const mset = nth(2n, mres);
        const pnames = xaParamNamesList(params, null);
        const fthit = xaSbGetVal(fn, ftypes);
        const ptypes = ((fthit === null) ? null : head(fthit));
        const le0 = xaO2BceSeedLelen(pnames, ptypes, 0n, pnames, ptypes, mset, null, null);
        const ge0 = xaO2BceSeedGe0(pnames, ptypes, mset, null, null);
        if (((le0 === null) && (xaO2BceAnyGe0P(ge0) === null))) {
          return xaO2BceInitCandsWith(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mresTbl, finfo, tbl);
        } else {
          const shad0 = xaSymSetAddList(params, null);
          const tenv0 = xaTypEnvBindParams(params, ptypes, null);
          const nfinfo = xaSbPut(fn, [pnames, ptypes, mset, shad0, tenv0], finfo);
          const ntbl = xaSbPut(fn, [null, null, le0, ge0], tbl);
          return xaO2BceInitCandsWith(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mresTbl, nfinfo, ntbl);
        }
      }
    }
  }
}

/** Populates a function's entry `benv` `lelen` map from its currently proven `(j . k)` parameter pairs. */
function xaO2BceSeedFnLelen(pairs, pnames, lelen) {
  if ((pairs === null)) {
    return lelen;
  } else {
    const pr = head(pairs);
    return xaO2BceSeedFnLelen(tail(pairs), pnames, xaO2BceAddLelen(nth(head(pr), pnames), nth(tail(pr), pnames), lelen));
  }
}

/** Populates a function's entry `benv` `ge0` set from its currently proven `ge0` parameter flags. */
function xaO2BceSeedFnGe0(pnames, flags, ge0) {
  if (((pnames === null) || (flags === null))) {
    return ge0;
  } else if (al_equal(head(flags), 1n)) {
    return xaO2BceSeedFnGe0(tail(pnames), tail(flags), xaAvlPut(head(pnames), true, ge0));
  } else {
    return xaO2BceSeedFnGe0(tail(pnames), tail(flags), ge0);
  }
}

/**
 * Constructs a function's entry BCE environment (`benv`) combining parameter types with current
 * inter-procedural `ge0`/`lelen` proofs.
 */
function xaO2BceFnBenv0(fn, funs, ftypes, tbl, finfo) {
  const fi = xaSbGetVal(fn, finfo);
  if ((!(fi === null))) {
    const pnames = nth(0n, fi);
    const shad0 = nth(3n, fi);
    const tenv0 = nth(4n, fi);
    const ent = xaSbGetVal(fn, tbl);
    if (((ent === null) || al_truthy(nth(0n, ent)))) {
      return xaO2BceEnvMk(shad0, tenv0, null, null, null, null);
    } else {
      const ge0 = xaO2BceSeedFnGe0(pnames, nth(3n, ent), null);
      const lelen = xaO2BceSeedFnLelen(nth(2n, ent), pnames, null);
      return xaO2BceEnvMk(shad0, tenv0, ge0, lelen, null, null);
    }
  } else {
    const frec = xaSbGetVal(fn, funs);
    const params = nth(2n, frec);
    const fthit = xaSbGetVal(fn, ftypes);
    const ptypes = ((fthit === null) ? null : head(fthit));
    const shad0 = xaSymSetAddList(params, null);
    const tenv0 = xaTypEnvBindParams(params, ptypes, null);
    return xaO2BceEnvMk(shad0, tenv0, null, null, null, null);
  }
}

/** Runs one BCE call-site/escape scan sweep across function bodies mentioning any BCE candidate, reusing `mres-tbl`. */
function xaO2BceScanDefunsWith(names, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl) {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const body = nth(3n, frec);
    if (((body === null) || (xaO2BodyMentionsTblLoop(body, tbl) === null))) {
      return xaO2BceScanDefunsWith(tail(names), mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl);
    } else {
      const params = nth(2n, frec);
      const fi = xaSbGetVal(fn, finfo);
      const mset = ((!(fi === null)) ? nth(2n, fi) : ((!(xaSbGetVal(fn, mresTbl) === null)) ? nth(2n, xaSbGetVal(fn, mresTbl)) : nth(2n, xaAnalyzeFnBodyWith(params, body))));
      const benv0 = xaO2BceFnBenv0(fn, funs, ftypes, tbl, finfo);
      const tstate = [fn, ftypes, stypes, mset, sym("sound"), funs];
      const ntbl = xaO2BceScanLoop(xaO2BcePushList(body, benv0, null, null), fn, mode, tstate, funs, globs, mset, finfo, tbl);
      return xaO2BceScanDefunsWith(tail(names), mode, funs, globs, ftypes, stypes, finfo, mresTbl, ntbl);
    }
  }
}

/** Executes one full BCE analysis sweep across all module functions and top-level forms with optional `mres-tbl`. */
function xaO2BceRunPassWith(names, tops, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl) {
  const t1 = xaO2BceScanDefunsWith(names, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl);
  if (((tops === null) || (xaO2BodyMentionsTblLoop(tops, t1) === null))) {
    return t1;
  } else {
    const tmset = xaTypScanMsetLoop(tops, null);
    const benv0 = xaO2BceEnvMk(null, null, null, null, null, null);
    const tstate = ["", ftypes, stypes, tmset, sym("sound"), funs];
    return xaO2BceScanLoop(xaO2BcePushList(tops, benv0, null, null), "", mode, tstate, funs, globs, tmset, finfo, t1);
  }
}

/**
 * Diffs two BCE summary tables over the function list and returns names whose entry-env facts (`esc`, `lelen`, `ge0`)
 * actually changed (ignoring the `called` bit, which does not affect `xa-o2-bce-fn-benv0`).
 */
function xaO2BceChangedNames(names, t1, t2, acc) {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const h1 = xaSbGetVal(fn, t1);
    const h2 = xaSbGetVal(fn, t2);
    if ((al_equal(h1, h2) ||
      ((!(h1 === null)) &&
        (!(h2 === null)) &&
        al_equal(nth(0n, h1), nth(0n, h2)) &&
        al_equal(nth(2n, h1), nth(2n, h2)) &&
        al_equal(nth(3n, h1), nth(3n, h2))))) {
      return xaO2BceChangedNames(tail(names), t1, t2, acc);
    } else {
      return xaO2BceChangedNames(tail(names), t1, t2, cons(fn, acc));
    }
  }
}

/** Iterates BCE inter-procedural analysis over only the dirty function subset (up to 64 rounds), reusing `mres-tbl`. */
function xaO2BceFixptDirtyWith(allnames, dirty, mode, round, funs, globs, ftypes, stypes, finfo, mresTbl, tbl) {
  if ((round >= 64n)) {
    return null;
  } else {
    const ntbl = xaO2BceScanDefunsWith(dirty, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl);
    const ndirty = xaO2BceChangedNames(allnames, tbl, ntbl, null);
    if ((ndirty === null)) {
      return ntbl;
    } else {
      return xaO2BceFixptDirtyWith(allnames, ndirty, mode, (round + 1n), funs, globs, ftypes, stypes, finfo, mresTbl, ntbl);
    }
  }
}

/** Iterates `xa-o2-bce-run-pass-with` up to 64 rounds until inter-procedural `ge0`/`lelen` invariants stabilize. */
function xaO2BceFixptWith(names, tops, mode, round, funs, globs, ftypes, stypes, finfo, mresTbl, tbl) {
  if ((round >= 64n)) {
    return null;
  } else {
    const ntbl = xaO2BceRunPassWith(names, tops, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl);
    const dirty = xaO2BceChangedNames(names, tbl, ntbl, null);
    if ((dirty === null)) {
      return ntbl;
    } else {
      return xaO2BceFixptDirtyWith(names, dirty, mode, (round + 1n), funs, globs, ftypes, stypes, finfo, mresTbl, ntbl);
    }
  }
}

/** Extracts parameter names whose finalized BCE `ge0` flag remained `1`. */
function xaO2BceCollectGe0(pnames, flags, acc) {
  if (((pnames === null) || (flags === null))) {
    return reverse(acc);
  } else {
    return xaO2BceCollectGe0(tail(pnames), tail(flags), (al_equal(head(flags), 1n) ? cons(head(pnames), acc) : acc));
  }
}

/** Maps finalized `(bound-idx . ctr-idx)` BCE `lelen` pairs into `(bound-name . ctr-name)` pairs. */
function xaO2BceCollectLelen(pnames, pairs, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const pr = head(pairs);
    return xaO2BceCollectLelen(pnames, tail(pairs), cons(cons(nth(head(pr), pnames), nth(tail(pr), pnames)), acc));
  }
}

/** Builds the final `bcetbl` mapping called, non-escaped local functions to `(ge0-params . lelen-pairs)`. */
function xaO2BceFinalize(names, tbl, finfo, out) {
  if ((names === null)) {
    return out;
  } else {
    const fn = head(names);
    const ent = xaSbGetVal(fn, tbl);
    if ((ent === null)) {
      return xaO2BceFinalize(tail(names), tbl, finfo, out);
    } else if ((al_truthy(nth(0n, ent)) || (nth(1n, ent) === null))) {
      return xaO2BceFinalize(tail(names), tbl, finfo, out);
    } else {
      const pnames = nth(0n, xaSbGetVal(fn, finfo));
      const ge0s = xaO2BceCollectGe0(pnames, nth(3n, ent), null);
      const lelens = xaO2BceCollectLelen(pnames, nth(2n, ent), null);
      if (((ge0s === null) && (lelens === null))) {
        return xaO2BceFinalize(tail(names), tbl, finfo, out);
      } else {
        return xaO2BceFinalize(tail(names), tbl, finfo, xaSbPut(fn, cons(ge0s, lelens), out));
      }
    }
  }
}

/** Top-level `-O2` inter-procedural BCE analysis reusing precomputed `expset` and `mres-tbl`. */
function xaO2ComputeBcetblWith(mod, hasexps, expset, mresTbl) {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const globs = xaCmodXcmglobs(mod);
  const tt = xaCmodTyptbl(mod);
  const ftypes = ((tt === null) ? null : head(tt));
  const stypes = ((tt === null) ? null : head(tail(tt)));
  const sr = xaO2BceInitCandsWith(names, mod, hasexps, expset, xaCmodTraceFn(mod), funs, ftypes, mresTbl, null, null);
  const finfo = head(sr);
  const tbl0 = tail(sr);
  if ((tbl0 === null)) {
    return null;
  } else {
    const tops = xaCmodXcmtops(mod);
    const tbl1 = xaO2BceFixptWith(names, tops, sym("both"), 0n, funs, globs, ftypes, stypes, finfo, mresTbl, tbl0);
    if ((tbl1 === null)) {
      return null;
    } else {
      return xaO2BceFinalize(names, tbl1, finfo, null);
    }
  }
}

/**
 * Single-pass bitmask-filtered FBIP candidate seeder populating `cons`, `vec`, `map`, and `rev` candidate tables
 * simultaneously while reusing `fseed` and cached `mres-tbl`.
 */
function xaO2FbipSeedAll(names, mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, c0, v0, m0, r0) {
  if ((names === null)) {
    return [c0, v0, m0, r0];
  } else {
    const fn = head(names);
    if ((xaFpCanSeedP(fn, mod, hasexps, expset) === null)) {
      return xaO2FbipSeedAll(tail(names), mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, c0, v0, m0, r0);
    } else {
      const frec = xaSbGetVal(fn, funs);
      const arity = nth(1n, frec);
      if (al_equal(arity, 0n)) {
        return xaO2FbipSeedAll(tail(names), mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, c0, v0, m0, r0);
      } else {
        const params = nth(2n, frec);
        const body = nth(3n, frec);
        const mask = xaO2FbipBodyMaskLoop(body, fn, 0n);
        const needC = (al_truthy(doC) ? al_bool(((mask & 3n) === 3n)) : null);
        const needV = al_bool(((mask & 5n) === 5n));
        const needM = al_bool(((mask & 9n) === 9n));
        const needR = (al_truthy(doR) ? al_bool((!((mask & 16n) === 0n))) : null);
        if (((al_truthy(needC) ? needC : (al_truthy(needV) ? needV : (al_truthy(needM) ? needM : needR))) === null)) {
          return xaO2FbipSeedAll(tail(names), mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, c0, v0, m0, r0);
        } else {
          const mhit = xaSbGetVal(fn, mresTbl);
          const mres = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
          const cset = nth(1n, mres);
          const mset = nth(2n, mres);
          const nc = (
            al_truthy(needC)
              ? (() => {
                const bs = xaO2BshadLoop(body, xaO2BshadNames(params, fseed));
                const fres = xaO2LinInitFlags(fn, arity, params, 0n, params, body, mset, cset, null, null, bs);
                if ((fres === null)) {
                  return c0;
                } else {
                  return xaSbPut(fn, [0n, 0n, tail(fres)], c0);
                }
              })()
              : c0
          );
          const nv = (
            al_truthy(needV)
              ? (() => {
                const fres = xaO2VlinInitFlags(fn, arity, params, 0n, params, body, mset, cset, null, funs, null);
                if ((fres === null)) {
                  return v0;
                } else {
                  return xaSbPut(fn, [0n, 0n, tail(fres)], v0);
                }
              })()
              : v0
          );
          const nm = (
            al_truthy(needM)
              ? (() => {
                const fres = xaO2MlinInitFlags(fn, arity, params, 0n, params, body, mset, cset, null, funs, null);
                if ((fres === null)) {
                  return m0;
                } else {
                  return xaSbPut(fn, [0n, 0n, tail(fres)], m0);
                }
              })()
              : m0
          );
          const nr = (
            al_truthy(needR)
              ? (() => {
                const fres = xaO2RlinInitFlags(fn, arity, params, 0n, params, body, mset, cset, null, null);
                if ((fres === null)) {
                  return r0;
                } else {
                  return xaSbPut(fn, [0n, 0n, tail(fres)], r0);
                }
              })()
              : r0
          );
          return xaO2FbipSeedAll(tail(names), mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, nc, nv, nm, nr);
        }
      }
    }
  }
}

/** Build union lookup table of all seeded FBIP candidates (`ccand`, `vcand`, `mcand`, `rcand`) for single-pass caller filtering. */
function xaO2FbipUnionCands(names, ccand, vcand, mcand, rcand, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    if (((al_truthy(ccand) && al_truthy(xaSbHasP(fn, ccand))) ||
      (al_truthy(vcand) && al_truthy(xaSbHasP(fn, vcand))) ||
      (al_truthy(mcand) && al_truthy(xaSbHasP(fn, mcand))) ||
      (al_truthy(rcand) && al_truthy(xaSbHasP(fn, rcand))))) {
      return xaO2FbipUnionCands(tail(names), ccand, vcand, mcand, rcand, xaSbPut(fn, true, acc));
    } else {
      return xaO2FbipUnionCands(tail(names), ccand, vcand, mcand, rcand, acc);
    }
  }
}

/** Pre-filter module functions once to those whose body mentions any FBIP candidate, avoiding up to 4 full-module AST scans. */
function xaO2FbipFilterCallers(names, funs, unionTbl, acc) {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const body = ((frec === null) ? null : nth(3n, frec));
    if (((!(body === null)) && al_truthy(xaO2BodyMentionsTblLoop(body, unionTbl)))) {
      return xaO2FbipFilterCallers(tail(names), funs, unionTbl, cons(fn, acc));
    } else {
      return xaO2FbipFilterCallers(tail(names), funs, unionTbl, acc);
    }
  }
}

/**
 * FBIP linearity tables `(ctbl vtbl mtbl rtbl)` from unified single-pass seeding and caller pre-filtering, reusing the
 * precomputed `fseed`/`mres-tbl`.
 */
function xaO2LintblFbip(mod, names, funs, tops, hasexps, expset, fseed, mresTbl) {
  const doC = al_bool((xaO2LinOpsShadowedP(funs) === null));
  const doR = al_bool((xaO2RlinOpsShadowedP(funs) === null));
  const seeds = xaO2FbipSeedAll(names, mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, null, null, null, null);
  const ccand = nth(0n, seeds);
  const vcand = nth(1n, seeds);
  const mcand = nth(2n, seeds);
  const rcand = nth(3n, seeds);
  const nActive = al_wrap((((ccand === null) ? 0n : 1n) + al_wrap((((vcand === null) ? 0n : 1n) + al_wrap((((mcand === null) ? 0n : 1n) + ((rcand === null) ? 0n : 1n)))))));
  const scanNames = (
    (nActive >= 2n)
      ? xaO2FbipFilterCallers(names, funs, xaO2FbipUnionCands(names, ccand, vcand, mcand, rcand, null), null)
      : names
  );
  const ctbl = (
    (ccand === null)
      ? null
      : (() => {
        const t1 = xaO2LinScanDefuns(scanNames, mod, ccand);
        const t2 = (
          ((tops === null) || (xaO2BodyMentionsTblLoop(tops, t1) === null))
            ? t1
            : xaO2LinScanLoop(xaPushExprsWith(null, null, tops), "", mod, t1)
        );
        return xaO2LinFinalize(names, funs, t2, null);
      })()
  );
  const vtbl = (
    (vcand === null)
      ? null
      : (() => {
        const t1 = xaO2VlinScanDefuns(scanNames, mod, vcand);
        const t2 = (
          ((tops === null) || (xaO2BodyMentionsTblLoop(tops, t1) === null))
            ? t1
            : xaO2VlinScanLoop(xaO2RlinPush3(tops, null, null, null), "", mod, t1)
        );
        return xaO2VlinFinalize(names, funs, t2, null);
      })()
  );
  const mtbl = (
    (mcand === null)
      ? null
      : (() => {
        const t1 = xaO2MlinScanDefuns(scanNames, mod, mcand);
        const t2 = (
          ((tops === null) || (xaO2BodyMentionsTblLoop(tops, t1) === null))
            ? t1
            : xaO2MlinScanLoop(xaO2RlinPush3(tops, null, null, null), "", mod, t1)
        );
        return xaO2MlinFinalize(names, funs, t2, null);
      })()
  );
  const rtbl = (
    (rcand === null)
      ? null
      : (() => {
        const t1 = xaO2RlinScanDefuns(scanNames, mod, rcand);
        const t2 = (
          ((tops === null) || (xaO2BodyMentionsTblLoop(tops, t1) === null))
            ? t1
            : xaO2RlinScanLoop(xaO2RlinPush3(tops, null, null, null), "", mod, t1)
        );
        return xaO2VlinFinalize(names, funs, t2, null);
      })()
  );
  return [ctbl, vtbl, mtbl, rtbl];
}

/**
 * `pmap-vec` worker running one independent `-O2` lintbl analysis: the FBIP tables, `noalloc`, `totaltbl`, the
 * bounds-check table, or a no-op filler (`nil`) that keeps the wave at the pool's 4-task minimum.
 */
function xaO2LintblTask(task) {
  const tag = head(task);
  const a = tail(task);
  if (al_eq(tag, sym("fbip"))) {
    return xaO2LintblFbip(nth(0n, a), nth(1n, a), nth(2n, a), nth(3n, a), nth(4n, a), nth(5n, a), nth(6n, a), nth(7n, a));
  } else if (al_eq(tag, sym("na"))) {
    return xaO2ComputeNoallocWith(nth(0n, a), nth(1n, a), nth(2n, a));
  } else if (al_eq(tag, sym("tt"))) {
    return xaO2ComputeTotaltblWith(nth(0n, a), nth(1n, a));
  } else if (al_eq(tag, sym("bce"))) {
    return xaO2ComputeBcetblWith(nth(0n, a), nth(1n, a), nth(2n, a), nth(3n, a));
  } else {
    return null;
  }
}

/**
 * Builds the 7-table `-O2` inter-procedural analysis bundle (FBIP linearity, `noalloc`, `totaltbl`, `bcetbl`),
 * using unified single-pass FBIP seeding and caller pre-filtering, precomputed `fseed`/`hasraw`/`mres-tbl`, and reusing
 * `noalloc`/`totaltbl` when AST rewriting made no changes. The analyses are mutually independent, so non-sandbox
 * modules with >=32 defs run them as one 4-task `pmap-vec` wave (in sequential order, so traps keep their precedence).
 */
function xaO2ComputeLintblMres(mod, reuse, noalloc0, totaltbl0, fseed, hasraw, mresTbl) {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const tops = xaCmodXcmtops(mod);
  const exps = xaCmodXcmexports(mod);
  const hasexps = al_bool((al_bool((exps === null)) === null));
  const expset = xaFpBuildExpSet(exps, null);
  const parP = (al_bool((xaCmodSandboxP(mod) === null)) && al_bool((xaListLen(names) >= 32n)));
  const rv = (
    al_truthy(parP)
      ? pmapVec(
        xaO2LintblTask,
        [
          [sym("fbip"), mod, names, funs, tops, hasexps, expset, fseed, mresTbl],
          (al_truthy(reuse) ? [sym("nop")] : [sym("na"), mod, hasraw, mresTbl]),
          (al_truthy(reuse) ? [sym("nop")] : [sym("tt"), mod, mresTbl]),
          [sym("bce"), mod, hasexps, expset, mresTbl]
        ]
      )
      : null
  );
  const fb = (
    al_truthy(parP)
      ? al_at(rv, 0n)
      : xaO2LintblFbip(mod, names, funs, tops, hasexps, expset, fseed, mresTbl)
  );
  const ctbl = nth(0n, fb);
  const vtbl = nth(1n, fb);
  const mtbl = nth(2n, fb);
  const rtbl = nth(3n, fb);
  const noalloc = (al_truthy(reuse) ? noalloc0 : (al_truthy(parP) ? al_at(rv, 1n) : xaO2ComputeNoallocWith(mod, hasraw, mresTbl)));
  const totaltbl = (al_truthy(reuse) ? totaltbl0 : (al_truthy(parP) ? al_at(rv, 2n) : xaO2ComputeTotaltblWith(mod, mresTbl)));
  const bcetbl = (al_truthy(parP) ? al_at(rv, 3n) : xaO2ComputeBcetblWith(mod, hasexps, expset, mresTbl));
  if (((ctbl === null) &&
    (vtbl === null) &&
    (mtbl === null) &&
    (rtbl === null) &&
    (noalloc === null) &&
    (totaltbl === null) &&
    (bcetbl === null))) {
    return null;
  } else {
    return [ctbl, vtbl, mtbl, rtbl, noalloc, totaltbl, bcetbl];
  }
}

/** Push all elements of a vector onto the depth-check worklist at depth `d`. */
function xaAstDepthPushVec(v, i, d, stk) {
  if ((i < 0n)) {
    return stk;
  } else {
    return xaAstDepthPushVec(v, al_wrap((i - 1n)), d, cons(cons(al_at(v, i), d), stk));
  }
}

/**
 * Walk a list spine iteratively at depth `d` (matching `rt_msg_encode`/`rt_w2p_enc_val` spine encoding),
 * pushing nested pair/vector elements at depth `d + 1` onto `stk`.
 */
function xaAstDepthScanList(xs, d, lim, stk) {
  if (pairp(xs)) {
    const hd = head(xs);
    if ((pairp(hd) || vecp(hd))) {
      if ((d >= lim)) {
        return true;
      } else {
        return xaAstDepthScanList(tail(xs), d, lim, cons(cons(hd, al_wrap((d + 1n))), stk));
      }
    } else {
      return xaAstDepthScanList(tail(xs), d, lim, stk);
    }
  } else if (vecp(xs)) {
    if ((d >= lim)) {
      return true;
    } else {
      return xaAstDepthLoop(cons(cons(xs, al_wrap((d + 1n))), stk), lim);
    }
  } else {
    return xaAstDepthLoop(stk, lim);
  }
}

/** Explicit-stack traversal checking whether an S-expression / vector tree exceeds `lim` IPC nesting depth. */
function xaAstDepthLoop(stk, lim) {
  if ((stk === null)) {
    return null;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const x = head(it);
    const d = tail(it);
    if ((d > lim)) {
      return true;
    } else if (pairp(x)) {
      return xaAstDepthScanList(x, d, lim, rem);
    } else if (vecp(x)) {
      if ((d >= lim)) {
        return true;
      } else {
        return xaAstDepthLoop(xaAstDepthPushVec(x, al_wrap((al_len(x) - 1n)), al_wrap((d + 1n)), rem), lim);
      }
    } else {
      return xaAstDepthLoop(rem, lim);
    }
  }
}

/** Return true if `x` exceeds `lim` nesting depth (matching `pmap-vec` IPC's spine-iterative encoding). */
function xaAstExceedsDepthP(x, lim) {
  if ((pairp(x) || vecp(x))) {
    return xaAstDepthLoop([cons(x, 0n)], lim);
  } else {
    return null;
  }
}

/** Pushes element pairs of two equal-length vectors onto the AST equality worklist. */
function xaAstEqualPushVec(a, b, i, stk) {
  if ((i < 0n)) {
    return stk;
  } else {
    return xaAstEqualPushVec(a, b, al_wrap((i - 1n)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), stk));
  }
}

/** Explicit-stack structural equality step for arbitrarily deep ASTs, avoiding runtime `equal`'s 512-level cap. */
function xaAstEqualStep(a, b, stk) {
  if (al_eq(a, b)) {
    if (f64p(a)) {
      if (al_equal(a, b)) {
        if ((stk === null)) {
          return true;
        } else {
          return xaAstEqualStep(head(head(stk)), tail(head(stk)), tail(stk));
        }
      } else {
        return null;
      }
    } else if ((stk === null)) {
      return true;
    } else {
      return xaAstEqualStep(head(head(stk)), tail(head(stk)), tail(stk));
    }
  } else if ((pairp(a) && pairp(b))) {
    const ha = head(a);
    const hb = head(b);
    const ta = tail(a);
    const tb = tail(b);
    if (al_eq(ha, hb)) {
      if (f64p(ha)) {
        if (al_equal(ha, hb)) {
          return xaAstEqualStep(ta, tb, stk);
        } else {
          return null;
        }
      } else {
        return xaAstEqualStep(ta, tb, stk);
      }
    } else if (((pairp(ha) && pairp(hb)) || (vecp(ha) && vecp(hb)))) {
      if (((ta === null) && (tb === null))) {
        return xaAstEqualStep(ha, hb, stk);
      } else {
        return xaAstEqualStep(ha, hb, cons(cons(ta, tb), stk));
      }
    } else if ((pairp(ha) || pairp(hb) || vecp(ha) || vecp(hb))) {
      return null;
    } else if (al_equal(ha, hb)) {
      return xaAstEqualStep(ta, tb, stk);
    } else {
      return null;
    }
  } else if ((vecp(a) && vecp(b))) {
    const na = al_len(a);
    if ((!(na === al_len(b)))) {
      return null;
    } else {
      const nstk = xaAstEqualPushVec(a, b, al_wrap((na - 1n)), stk);
      if ((nstk === null)) {
        return true;
      } else {
        return xaAstEqualStep(head(head(nstk)), tail(head(nstk)), tail(nstk));
      }
    }
  } else if ((pairp(a) || pairp(b) || vecp(a) || vecp(b))) {
    return null;
  } else if (al_equal(a, b)) {
    if ((stk === null)) {
      return true;
    } else {
      return xaAstEqualStep(head(head(stk)), tail(head(stk)), tail(stk));
    }
  } else {
    return null;
  }
}

/** Structural equality for AST expressions and bodies of arbitrary depth without hitting `equal`'s 512-level cap. */
function xaAstEqualP(a, b) {
  return xaAstEqualStep(a, b, null);
}

/**
 * Decide whether a function's 1-expression body may be inlined by `xa-o2-try-inline-ctor-acc` or `xa-typ-fn-returns-raw-i64-p`
 * so `stub-funs` retains it verbatim for parallel `-O2` workers while stripping all other function bodies.
 */
function xaO2RwKeepFrecP(frec) {
  const body = nth(3n, frec);
  if (((body === null) || (!(tail(body) === null)))) {
    return null;
  } else {
    const b0 = head(body);
    if (((pairp(b0) === null) || (symbolp(head(b0)) === null))) {
      return null;
    } else {
      const bh = al_str(head(b0));
      const arity = nth(1n, frec);
      const params = nth(2n, frec);
      if ((al_equal(bh, "vec") ||
        al_equal(bh, "__xa_raw_f64_struct") ||
        al_equal(bh, "__xa_raw_i64_struct") ||
        al_equal(bh, "vec-ref") ||
        al_equal(bh, "__xa_raw_f64_ref") ||
        al_equal(bh, "__xa_raw_i64_ref"))) {
        return al_bool((xaAstExceedsDepthP(body, 200n) === null));
      } else if ((al_equal(arity, 1n) &&
        pairp(params) &&
        symbolp(head(params)) &&
        (al_truthy(xaO2AdtAccBodyP(b0, al_str(head(params)), null)) ||
          al_truthy(xaO2PredBodyP(b0, al_str(head(params)), null))))) {
        return al_bool((xaAstExceedsDepthP(body, 200n) === null));
      } else {
        return null;
      }
    }
  }
}

/**
 * Build a compact stub function table for parallel `-O2` rewrite workers (keeping inlineable ctor/acc/pred bodies,
 * stripping all other AST bodies to `(list 0)` so IPC never ships the full module AST to every worker).
 */
function xaO2RwBuildStubs(names, funs, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if ((frec === null)) {
      return xaO2RwBuildStubs(tail(names), funs, acc);
    } else {
      const stub = (
        al_truthy(xaO2RwKeepFrecP(frec))
          ? frec
          : [head(frec), nth(1n, frec), null, ((nth(3n, frec) === null) ? null : [0n])]
      );
      return xaO2RwBuildStubs(tail(names), funs, xaSbPut(fn, stub, acc));
    }
  }
}

/** Precompute single-return status (`1` vs `2`) for every `noalloc0` function so parallel CSE never needs callee AST bodies. */
function xaO2PrecomputeNoallocRetcnts(names, noalloc0, funs, globs, retcnts) {
  if ((names === null)) {
    return retcnts;
  } else {
    const fn = head(names);
    if ((al_truthy(xaSbHasP(fn, noalloc0)) && (xaSbGetVal(fn, retcnts) === null))) {
      const v = (al_truthy(xaO2FunctionSingleRetP(fn, funs, globs, retcnts)) ? 1n : 2n);
      return xaO2PrecomputeNoallocRetcnts(tail(names), noalloc0, funs, globs, xaSbPut(fn, v, retcnts));
    } else {
      return xaO2PrecomputeNoallocRetcnts(tail(names), noalloc0, funs, globs, retcnts);
    }
  }
}

/** Partition functions into depth-safe `(fn frec mres)` items (<=200) for parallel `-O2` rewriting and `deep` names for sequential fallback. */
function xaO2RwCollectItems(names, funs, mresTbl, safe, deep) {
  if ((names === null)) {
    return cons(reverse(safe), reverse(deep));
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const body = ((frec === null) ? null : nth(3n, frec));
    if (((frec === null) || (body === null))) {
      return xaO2RwCollectItems(tail(names), funs, mresTbl, safe, deep);
    } else if (al_truthy(xaAstExceedsDepthP(body, 200n))) {
      return xaO2RwCollectItems(tail(names), funs, mresTbl, safe, cons(fn, deep));
    } else {
      return xaO2RwCollectItems(tail(names), funs, mresTbl, cons([fn, frec, xaSbGetVal(fn, mresTbl)], safe), deep);
    }
  }
}

/**
 * Worker running `-O2` AST rewrites over one chunk of `(fn frec mres)` items using compact `stub-funs` and computing
 * updated `mres` in parallel; returns `(fn nfrec nmres)` or `(deep . fn)` for >200-deep rewritten bodies.
 */
function xaO2RwChunkLoop(items, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, acc) {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    const fn = nth(0n, it);
    const frec = nth(1n, it);
    const mhit = nth(2n, it);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const ft0 = ((typtbl === null) ? null : head(typtbl));
    const fhit = xaSbGetVal(fn, ft0);
    const ptypes = ((fhit === null) ? null : head(fhit));
    const mset = nth(2n, ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body)));
    const allowbig = xaO2RawI64CtorBodyP(fn, body, typtbl);
    const tenv0 = xaTypEnvBindParams(params, ptypes, null);
    const sfenv0 = xaO2SfenvInitParams(params, ptypes, allowbig, mset, null);
    const ctxinfo = [
      fn,
      stubs,
      tfn,
      typtbl,
      totaltbl0,
      noalloc0,
      fncaps,
      globs,
      hasraw,
      retcnts,
      xaO2FnUniqNames(fn, params, body, utbl)
    ];
    const pseed = xaO2BshadNames(params, xaSymSetAddList(params, fseed));
    const rw = xaO2RwFixptPseed(body, pseed, stubs, mset, globs, ctxinfo, tenv0, sfenv0, 0n, null);
    const nbody = head(rw);
    const fchg = tail(rw);
    const nacc = (
      al_truthy(fchg)
        ? (
          al_truthy(xaAstExceedsDepthP(nbody, 200n))
            ? cons(cons(sym("deep"), fn), acc)
            : (() => {
              const nfrec = [nth(0n, frec), nth(1n, frec), params, nbody];
              const nmres = xaAnalyzeFnBodyWith(params, nbody);
              return cons([fn, nfrec, nmres], acc);
            })()
        )
        : acc
    );
    return xaO2RwChunkLoop(tail(items), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, nacc);
  }
}

/** `pmap-vec` worker entry rewriting one slice of functions under `-O2`. */
function xaO2RwChunkWorker(task) {
  return xaO2RwChunkLoop(nth(0n, task), nth(1n, task), nth(2n, task), nth(3n, task), nth(4n, task), nth(5n, task), nth(6n, task), nth(7n, task), nth(8n, task), nth(9n, task), nth(10n, task), nth(11n, task), null);
}

/** Split a name list into `k` contiguous slices for parallel `-O2` AST rewriting. */
function xaO2SplitNamesLoop(names, remk, q, r, acc) {
  if ((remk <= 0n)) {
    return reverse(acc);
  } else {
    const sz = al_wrap((q + ((r > 0n) ? 1n : 0n)));
    const sp = xaTakeDrop(names, sz, null);
    return xaO2SplitNamesLoop(tail(sp), al_wrap((remk - 1n)), q, ((r > 0n) ? al_wrap((r - 1n)) : 0n), cons(head(sp), acc));
  }
}

/** Build a vector of parallel worker tasks from split `(fn frec mres)` chunks and compact `stub-funs`. */
function xaO2MkRwTasksLoop(chunks, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, acc) {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaO2MkRwTasksLoop(tail(chunks), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, cons(
      [head(chunks), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl],
      acc
    ));
  }
}

/** Apply one worker's `(fn nfrec nmres)` updates onto `funs` and `mres`, collecting `(deep . fn)` names for sequential fallback. */
function xaO2ApplyRwUpdatesMres(upds, funs, mres, chg, deep) {
  if ((upds === null)) {
    return [funs, chg, deep, mres];
  } else {
    const u = head(upds);
    if (al_eq(head(u), sym("deep"))) {
      return xaO2ApplyRwUpdatesMres(tail(upds), funs, mres, true, cons(tail(u), deep));
    } else {
      const fn = nth(0n, u);
      const nfrec = nth(1n, u);
      const wmr = nth(2n, u);
      const nmres = ((mres === null) ? null : xaSbPut(fn, wmr, mres));
      return xaO2ApplyRwUpdatesMres(tail(upds), xaSbPut(fn, nfrec, funs), nmres, true, deep);
    }
  }
}

/** Merge all parallel `-O2` worker update lists into `funs` and `mres` in deterministic chunk order. */
function xaO2MergeRwVecMres(resVec, idx, n, funs, mres, chg, deep) {
  if ((idx >= n)) {
    return [funs, chg, reverse(deep), mres];
  } else {
    const pr = xaO2ApplyRwUpdatesMres(al_at(resVec, idx), funs, mres, chg, deep);
    return xaO2MergeRwVecMres(resVec, al_wrap((idx + 1n)), n, nth(0n, pr), nth(3n, pr), nth(1n, pr), nth(2n, pr));
  }
}

/**
 * Run `-O2` AST rewrites across all functions (parallelizing via `pmap-vec` with compact `stub-funs` and 4/8/16 workers
 * for non-sandbox modules with >=160 defs), reusing and updating `mres-tbl` and returning `(list funs chg mres1)`.
 * The two paths are not interchangeable: the sequential loop lets later functions see earlier rewritten bodies (e.g.
 * generated constructors/accessors), while workers see the original stubs, so moving this threshold changes `-O2` code.
 */
function xaO2RwDefunsParMres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mresTbl, sb, utbl) {
  const n = xaListLen(names);
  if (((sb === null) && (n >= 160n))) {
    const pr = xaO2RwCollectItems(names, funs, mresTbl, null, null);
    const safe = head(pr);
    const deep0 = tail(pr);
    const ns = xaListLen(safe);
    if ((ns < 80n)) {
      return xaO2RwDefunsLoopMres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mresTbl, null, utbl);
    } else {
      const stubs = xaO2RwBuildStubs(names, funs, null);
      const retcnts1 = (
        (noalloc0 === null)
          ? retcnts
          : xaO2PrecomputeNoallocRetcnts(names, noalloc0, funs, globs, retcnts)
      );
      const nw = ((ns >= 640n) ? 16n : ((ns >= 320n) ? 8n : 4n));
      const chunks = xaO2SplitNamesLoop(safe, nw, al_wrap(al_div(ns, nw)), al_mod(ns, nw), null);
      const tasks = xaO2MkRwTasksLoop(chunks, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, utbl, null);
      const resVec = pmapVec(xaO2RwChunkWorker, tasks);
      const mr = xaO2MergeRwVecMres(resVec, 0n, al_len(resVec), funs, mresTbl, null, null);
      const funs1 = nth(0n, mr);
      const chg1 = nth(1n, mr);
      const deep = xaAppendFast(deep0, nth(2n, mr));
      const mres1 = nth(3n, mr);
      if ((deep === null)) {
        return [funs1, chg1, mres1];
      } else {
        return xaO2RwDefunsLoopMres(deep, funs1, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, mres1, chg1, utbl);
      }
    }
  } else {
    return xaO2RwDefunsLoopMres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mresTbl, null, utbl);
  }
}

/**
 * Top-level `-O2` AST optimization driver reusing precomputed `mres0` (also after a stripping pass that left the function
 * table and order untouched), optionally skipping redundant generic pre-check when callers already ran
 * `xa-o2-precheck-types-with`, and returning `(list mod2 rwchg mres1)`.
 */
function xaO2TransformModMresOpts(mod0, mres0, skipGchk) {
  const tt0 = xaCmodTyptbl(mod0);
  const st0 = ((tt0 === null) ? null : head(tail(tt0)));
  const notc = al_bool((!(xaNthSafe(6n, xaCmodCflags(mod0)) === null)));
  const hasgen0 = al_or(
    xaCmodStrictTypesP(mod0),
    () => (
      (!(st0 === null))
        ? al_or(
          xaSbHasP(" ?has_gen", st0),
          () => al_or(
            (
              al_truthy(xaSbHasP(" ?has_ho_strong", st0))
                ? (al_bool((!al_truthy(xaTypTableEmptyP(tt0)))) || al_bool((xaCmodSandboxP(mod0) === null)))
                : null
            ),
            () => (al_truthy(xaSbHasP(" ?has_ho", st0)) ? al_bool((!al_truthy(xaTypTableEmptyP(tt0)))) : null)
          )
        )
        : null
    )
  );
  const _gchk = (
    ((skipGchk === null) &&
      (notc === null) &&
      al_truthy(hasgen0) &&
      (xaSbHasP(" ?o2_transformed", st0) === null))
      ? xaInferTypesModOpts(xaInferFixparamsWith(mod0, mres0), true, null)
      : null
  );
  const mod = xaStripLetAnnMod(mod0);
  const names = xaCmodXcmfunord(mod);
  const funs0 = xaCmodXcmfuns(mod);
  const sb = xaCmodSandboxP(mod);
  const mr0 = (
    ((!(mres0 === null)) &&
      (al_eq(mod, mod0) || (al_eq(funs0, xaCmodXcmfuns(mod0)) && al_eq(names, xaCmodXcmfunord(mod0)))))
      ? mres0
      : xaO2MresBuild(names, funs0, null)
  );
  const fseed = xaO2BshadFns(names, null);
  const totaltbl0 = xaO2ComputeTotaltblWith(mod, mr0);
  const rwTotal = (
    al_truthy(notc)
      ? (() => {
        const tt = xaCmodTyptbl(mod);
        return xaO2TotalGuardFree(names, totaltbl0, ((tt === null) ? null : head(tt)), null);
      })()
      : totaltbl0
  );
  const hasraw = xaO2ModHasRawStructP(mod);
  const sr0 = xaO2NoallocSeedWith(names, funs0, hasraw, mr0, null, null);
  const noalloc0 = xaO2NoallocFixpt(tail(sr0), funs0, head(sr0), hasraw);
  const rwr = xaO2RwDefunsParMres(names, funs0, xaCmodXcmglobs(mod), fseed, xaCmodTraceFn(mod), (al_truthy(notc) ? null : xaCmodTyptbl(mod)), rwTotal, noalloc0, xaCmodFncaps(mod), hasraw, xaNthSafe(5n, xaCmodCflags(mod)), mr0, sb, xaCmodUtbl(mod));
  const nfuns = nth(0n, rwr);
  const rwchg = nth(1n, rwr);
  const mres1 = nth(2n, rwr);
  const v = tail(tail(tail(mod)));
  const mod1a = (al_truthy(rwchg) ? xaCmodWithV(mod, mapPut(v, 0n, nfuns)) : mod);
  const tt1 = xaCmodTyptbl(mod1a);
  const st1 = ((tt1 === null) ? null : head(tail(tt1)));
  const mod1 = (
    ((!(st1 === null)) && al_truthy(hasgen0))
      ? xaCmodSetTyptbl(mod1a, [head(tt1), xaSbPut(" ?o2_transformed", true, st1)])
      : mod1a
  );
  const lintbl = xaO2ComputeLintblMres(mod1, al_bool((rwchg === null)), noalloc0, totaltbl0, fseed, hasraw, mres1);
  const mod2 = xaCmodSetLintbl(
    xaCmodSetO2(
      mod1,
      [true, null, xaCmodTyptbl(mod1), xaCmodCflags(mod1), xaCmodRetguard(mod1), xaCmodExtra(mod1)]
    ),
    lintbl
  );
  return [mod2, rwchg, mres1];
}

/** Linear string membership test used when querying FBIP linear-ownership parameter lists. */
/** @param {string} s @param {XaCompAnaStrList} xs @returns {boolean} */
function xaO2StrInListP(s, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaO2StrInListP(s, tail(xs));
  }
}

/** Queries whether a function parameter is certified for FBIP in-place HAMT map updates in `lintbl`. */
function xaO2ParamMlinP(fname, pname, mod) {
  const mtbl = xaLintblMap(xaCmodLintbl(mod));
  if ((mtbl === null)) {
    return null;
  } else {
    const hit = xaSbGetVal(fname, mtbl);
    if ((hit === null)) {
      return null;
    } else {
      return xaO2StrInListP(pname, hit);
    }
  }
}

/** Queries whether a function parameter is certified for FBIP in-place destructive `reverse` in `lintbl`. */
function xaO2ParamRlinP(fname, pname, mod) {
  const rtbl = xaLintblRev(xaCmodLintbl(mod));
  if ((rtbl === null)) {
    return null;
  } else {
    const hit = xaSbGetVal(fname, rtbl);
    if ((hit === null)) {
      return null;
    } else {
      return xaO2StrInListP(pname, hit);
    }
  }
}

/** Enforces static `--caps` permission for a builtin during `-O2` precheck to match `-O1` codegen rejections. */
function xaO2PreCapGuard(hname, cspec) {
  if ((cspec === null)) {
    return true;
  } else {
    const rc = xaOpRequiredCap(hname);
    if (((!(rc === null)) && (xaCapAllowedP(rc, tail(cspec)) === null))) {
      throw new Error(("Capability error in codegen: " + (hname + (" requires capability " + rc))));
    } else {
      return true;
    }
  }
}

/** `xa-o2-pre-cap-guard` for a direct builtin call, using its call-site capability (`xa-op-call-required-cap`). */
function xaO2PreCallCapGuard(hname, args, cspec) {
  if ((cspec === null)) {
    return true;
  } else {
    const rc = xaOpCallRequiredCap(hname, args);
    if (((!(rc === null)) && (xaCapAllowedP(rc, tail(cspec)) === null))) {
      throw new Error(("Capability error in codegen: " + (hname + (" requires capability " + rc))));
    } else {
      return true;
    }
  }
}

/** Validates `let`/`let*` binding lists are proper lists of 2-element `(sym expr)` pairs during `-O2` precheck. */
function xaO2PreLetBndsOkP(bnds) {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    return null;
  } else {
    const b = head(bnds);
    if ((pairp(b) &&
      al_truthy(xaProperListP(b)) &&
      symbolp(head(b)) &&
      pairp(tail(b)) &&
      (tail(tail(b)) === null))) {
      return xaO2PreLetBndsOkP(tail(bnds));
    } else {
      return null;
    }
  }
}

/** Queues `let*` RHSs and body with sequentially extended lexical scope for `-O2` precheck. */
function xaO2PrePushLetstar(bnds, body, lex, stk) {
  if ((bnds === null)) {
    return xaPushExprsWith(lex, stk, body);
  } else {
    const b = head(bnds);
    const s1 = cons(cons(nth(1n, b), lex), stk);
    return xaO2PrePushLetstar(tail(bnds), body, xaAvlPut(al_str(head(b)), true, lex), s1);
  }
}

/** Validates `cond` clauses and queues expressions up to the first unconditional catch-all (`t`/`else`/`otherwise`). */
function xaO2PrePushCond(cls, lex, funs, globs, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null))) {
      throw new Error("Malformed cond clause");
    } else {
      const tst = head(cl);
      const iscatch = (
        (al_equal(tst, true) && (xaSbHasP("t", lex) === null))
          ? true
          : (
            (al_equal(tst, sym("else")) || al_equal(tst, sym("otherwise")))
              ? xaO2TfCondKwP(tst, lex, funs, globs)
              : null
          )
      );
      if (al_truthy(iscatch)) {
        return xaPushExprsWith(lex, stk, tail(cl));
      } else {
        return xaO2PrePushCond(tail(cls), lex, funs, globs, xaPushExprsWith(lex, stk, cl));
      }
    }
  }
}

/** Validates `case` clauses and queues bodies up to the first default arm (`else`/`t`) during `-O2` precheck. */
function xaO2PrePushCase(cls, lex, stk) {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (xaProperListP(cl) === null))) {
      throw new Error("Malformed case clause");
    } else {
      const s1 = xaPushExprsWith(lex, stk, tail(cl));
      if (al_truthy(xaCaseIsDefHeadP(head(cl)))) {
        return s1;
      } else {
        return xaO2PrePushCase(tail(cls), lex, s1);
      }
    }
  }
}

/** Whitelist of compiler-synthesized internal range/paren/subtag helpers accepted by `-O2` precheck at fixed arities. */
function xaO2PreSpecialCallP(hn, argc) {
  return (
    (al_equal(hn, "xa-std-lparen") && al_equal(argc, 0n)) ||
    (
      (al_equal(hn, "xa-std-rparen") && al_equal(argc, 0n)) ||
      (
        (al_equal(hn, "__xa_plain_vec_p") && al_equal(argc, 1n)) ||
        (
          (al_equal(hn, "__xa_raw_f64_struct_p") && al_equal(argc, 3n)) ||
          (
            (al_equal(hn, "__xa_raw_i64_struct_p") && al_equal(argc, 3n)) ||
            (
              (al_equal(hn, "__xa_str_range_to_sym") && al_equal(argc, 3n)) ||
              (
                (al_equal(hn, "__xa_str_range_to_str") && al_equal(argc, 3n)) ||
                (
                  (al_equal(hn, "__xa_slice_chk") && al_equal(argc, 3n)) ||
                  (
                    (al_equal(hn, "__xa_map_get_str_range") && al_equal(argc, 4n)) ||
                    (al_equal(hn, "__xa_str_range_eq") && al_equal(argc, 4n))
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

/** Validates call arity (<=1030 args), capability permission, and binding existence for `-O2` == `-O1` error parity. */
function xaO2PreCheckCall(hn, args, argc, lex, rem, funs, globs, cspec, intop) {
  if ((al_equal(hn, "__xa_par_vec") ||
    al_equal(hn, "__xa_par_ref") ||
    al_equal(hn, "__xa_par_run") ||
    al_equal(hn, "__xa_future") ||
    al_equal(hn, "__xa_ffi_cb"))) {
    const _ac = (al_equal(hn, "__xa_par_vec") ? true : (al_equal(hn, "__xa_par_ref") ? xaArityCheck(hn, cons(2n, 2n), argc) : (al_equal(hn, "__xa_ffi_cb") ? (() => {
      xaO2PreCapGuard(hn, cspec);
      return xaArityCheck(hn, cons(3n, 3n), argc);
    })() : xaArityCheck(hn, cons(1n, 1n), argc))));
    return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
  } else if ((!(xaSbHasP(hn, lex) === null))) {
    return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
  } else if (al_truthy(xaO2PreSpecialCallP(hn, argc))) {
    return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
  } else {
    const fhit = xaSbGet(hn, funs);
    if ((al_bool((fhit === null)) === null)) {
      const frec = tail(fhit);
      const ar = nth(1n, frec);
      const _ac = ((ar < 0n) ? true : xaArityCheck(hn, cons(ar, ar), argc));
      if ((argc > 1030n)) {
        throw new Error("Too many call arguments (max 1030)");
      } else {
        return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
      }
    } else {
      const bn = xaBiName(hn);
      const binfo = xaBuiltinInfo(bn);
      if ((al_bool((binfo === null)) === null)) {
        const _cg = xaO2PreCallCapGuard(bn, args, cspec);
        const _ac = xaArityCheck(bn, xaBuiltinArityRange(bn, head(binfo)), argc);
        return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
      } else if ((al_equal(hn, "t") || al_equal(hn, "nil"))) {
        return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
      } else {
        throw new Error(("Unbound variable: " + hn));
      }
    }
  }
}

/**
 * Single-pass explicit-stack validator matching every `-O1` compile-time rejection before `-O2` DCE/folding
 * can erase dead errors.
 */
function xaO2PreLoop(stk, funs, globs, cspec, intop) {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const lex = tail(top);
    if (((expr === null) || numberp(expr) || stringp(expr) || al_eq(expr, true))) {
      return xaO2PreLoop(rem, funs, globs, cspec, intop);
    } else if (symbolp(expr)) {
      const nm = al_str(expr);
      if ((al_truthy(xaSbHasP(nm, lex)) ||
        al_equal(nm, "t") ||
        al_equal(nm, "nil") ||
        al_truthy(xaSbHasP(nm, funs)))) {
        return xaO2PreLoop(rem, funs, globs, cspec, intop);
      } else {
        const bn = xaBiName(nm);
        if ((!(xaBuiltinInfo(bn) === null))) {
          const _cg = xaO2PreCapGuard(bn, cspec);
          return xaO2PreLoop(rem, funs, globs, cspec, intop);
        } else {
          throw new Error(("Unbound variable: " + nm));
        }
      }
    } else if ((pairp(expr) === null)) {
      return xaO2PreLoop(rem, funs, globs, cspec, intop);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      const argc = xaChkPlen(args, 0n);
      if ((argc < 0n)) {
        throw new Error("Malformed form: improper list");
      } else if ((symbolp(hd) === null)) {
        return xaO2PreLoop(xaPushExprsWith(lex, rem, expr), funs, globs, cspec, intop);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            if ((!(argc === 1n))) {
              throw new Error("Malformed quote form");
            } else {
              return xaO2PreLoop(rem, funs, globs, cspec, intop);
            }
          }
          case sym("if"):
          {
            if (((argc < 2n) || (argc > 3n))) {
              throw new Error("Malformed if form");
            } else {
              return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
            }
          }
          case sym("let"):
          {
            if (((argc < 1n) || (xaO2PreLetBndsOkP(head(args)) === null))) {
              throw new Error("Malformed let form");
            } else {
              const bnds = head(args);
              const s1 = xaPushLetRhss(bnds, lex, rem);
              const nlex = xaSymSetAddList(xaO2LetBndNames(bnds, null), lex);
              return xaO2PreLoop(xaPushExprsWith(nlex, s1, tail(args)), funs, globs, cspec, intop);
            }
          }
          case sym("let*"):
          {
            if (((argc < 1n) || (xaO2PreLetBndsOkP(head(args)) === null))) {
              throw new Error("Malformed let* form");
            } else {
              return xaO2PreLoop(xaO2PrePushLetstar(head(args), tail(args), lex, rem), funs, globs, cspec, intop);
            }
          }
          case sym("mv-let"):
          {
            if (((argc < 2n) || (xaProperListP(head(args)) === null))) {
              throw new Error("Malformed mv-let form");
            } else {
              const _idok = xaPureIdChk(head(args));
              const pns = xaPureParamNames(head(args), null);
              const nlex = xaSymSetAddList(pns, lex);
              return xaO2PreLoop(cons(cons(nth(1n, args), lex), xaPushExprsWith(nlex, rem, tail(tail(args)))), funs, globs, cspec, intop);
            }
          }
          case sym("lambda"):
          {
            if (((argc < 1n) || (xaProperListP(head(args)) === null))) {
              throw new Error("Malformed lambda form");
            } else if ((xaListLen(head(args)) > 1030n)) {
              throw new Error("Too many function parameters (max 1030)");
            } else {
              const _idok = xaPureIdChk(head(args));
              const lh = xaParseLambdaHdr(args);
              const pns = nth(1n, lh);
              const lbody = nth(4n, lh);
              const _lmc = (
                al_truthy(intop)
                  ? xaAnalyzeFnBodyWith(xaAppendFast(pns, xaAvlKeysStk([lex], null)), lbody)
                  : null
              );
              if ((al_truthy(intop) && (al_bool((head(_lmc) === null)) === null))) {
                throw new Error("Pure error: TAG_CELL mutable closure box is not supported");
              } else {
                const nlex = xaSymSetAddList(pns, lex);
                return xaO2PreLoop(xaPushExprsWith(nlex, rem, lbody), funs, globs, cspec, intop);
              }
            }
          }
          case sym("case"):
          {
            if ((argc < 1n)) {
              throw new Error("Malformed case form");
            } else {
              return xaO2PreLoop(xaO2PrePushCase(tail(args), lex, cons(cons(head(args), lex), rem)), funs, globs, cspec, intop);
            }
          }
          case sym("cond"):
          {
            return xaO2PreLoop(xaO2PrePushCond(args, lex, funs, globs, rem), funs, globs, cspec, intop);
          }
          case sym("setq"):
          {
            throw new Error("Pure error: Alien is strictly pure; setq is not supported");
          }
          case sym("while"):
          {
            throw new Error("Pure error: Alien is strictly pure; while is not supported");
          }
          case sym("defvar"):
          {
            throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
          }
          case sym("return-val"):
          {
            return xaO2PreLoop((pairp(args) ? cons(cons(head(args), lex), rem) : rem), funs, globs, cspec, intop);
          }
          case sym("progn"):
          case sym("and"):
          case sym("or"):
          case sym("values"):
          case sym("with-arena"):
          case sym("catch-return"):
          {
            return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                return xaO2PreLoop(rem, funs, globs, cspec, intop);
              } else if (al_equal(hn, "__xa_contract_fail")) {
                return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
              } else if (al_equal(hn, "__xa_contract_nonnegative")) {
                const _ac = xaArityCheck(">=", cons(2n, 2n), argc);
                return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
              } else if ((al_equal(hn, "__xa_raw_f64_struct") || al_equal(hn, "__xa_raw_i64_struct"))) {
                if ((argc < 1n)) {
                  throw new Error(("Malformed " + hn));
                } else {
                  return xaO2PreLoop(xaPushExprsWith(lex, rem, tail(args)), funs, globs, cspec, intop);
                }
              } else if ((al_equal(hn, "__xa_raw_f64_ref") || al_equal(hn, "__xa_raw_i64_ref"))) {
                if ((!(argc === 2n))) {
                  throw new Error(("Malformed " + hn));
                } else {
                  return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
                }
              } else if (al_equal(hn, "__xa_plain_vec_p")) {
                if ((!(argc === 1n))) {
                  throw new Error("Malformed __xa_plain_vec_p");
                } else {
                  return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
                }
              } else if ((al_equal(hn, "__xa_raw_f64_struct_p") || al_equal(hn, "__xa_raw_i64_struct_p"))) {
                if ((!(argc === 3n))) {
                  throw new Error(("Malformed " + hn));
                } else {
                  return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
                }
              } else if (al_equal(hn, "__xa_lam_ret")) {
                if (((!(argc === 1n)) || (stringp(head(args)) === null))) {
                  throw new Error("Malformed __xa_lam_ret");
                } else {
                  return xaO2PreLoop(rem, funs, globs, cspec, intop);
                }
              } else if (al_equal(hn, "__xa_setq")) {
                if (((!(argc === 2n)) || (symbolp(head(args)) === null))) {
                  throw new Error("Malformed __xa_setq form");
                } else {
                  const vnm = al_str(head(args));
                  if ((xaSbHasP(vnm, lex) === null)) {
                    throw new Error(("Pure error: __xa_setq requires unboxed local slot: " + vnm));
                  } else {
                    return xaO2PreLoop(cons(cons(nth(1n, args), lex), rem), funs, globs, cspec, intop);
                  }
                }
              } else if (al_equal(hn, "__xa_uniq")) {
                if (((argc < 2n) || (argc > 3n))) {
                  throw new Error("Malformed __xa_uniq form");
                } else {
                  return xaO2PreLoop(cons(cons(nth(1n, args), lex), rem), funs, globs, cspec, intop);
                }
              } else if (al_equal(hn, "__xa_while")) {
                if ((argc < 1n)) {
                  throw new Error("Malformed __xa_while form");
                } else {
                  return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop);
                }
              } else {
                return xaO2PreCheckCall(hn, args, argc, lex, rem, funs, globs, cspec, intop);
              }
            } else {
              return xaO2PreCheckCall(hn, args, argc, lex, rem, funs, globs, cspec, intop);
            }
          }
        }
      }
    }
  }
}

/**
 * Validates parameter counts (<=1030), form shapes, `TAG_CELL` bans, and bodies for all module functions in
 * `-O2` precheck, reusing precomputed `mres-tbl` entries when available.
 */
function xaO2PreCheckDefunsWith(names, funs, globs, cspec, mresTbl) {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if ((frec === null)) {
      return xaO2PreCheckDefunsWith(tail(names), funs, globs, cspec, mresTbl);
    } else {
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      if ((body === null)) {
        return xaO2PreCheckDefunsWith(tail(names), funs, globs, cspec, mresTbl);
      } else if ((xaListLen(params) > 1030n)) {
        throw new Error("Too many function parameters (max 1030)");
      } else if (((xaProperListP(params) === null) ||
        (xaO2ScAllSymsP(params) === null) ||
        (xaProperListP(body) === null))) {
        throw new Error(("Malformed defun form: " + fn));
      } else {
        const mhit = xaSbGetVal(fn, mresTbl);
        const mc = ((!(mhit === null)) ? mhit : xaAnalyzeFnBodyWith(params, body));
        if ((al_bool((head(mc) === null)) === null)) {
          throw new Error("Pure error: TAG_CELL mutable closure box is not supported");
        } else {
          const lex0 = xaSymSetAddList(params, null);
          const _ok = xaO2PreLoop(xaPushExprsWith(lex0, null, body), funs, globs, cspec, null);
          return xaO2PreCheckDefunsWith(tail(names), funs, globs, cspec, mresTbl);
        }
      }
    }
  }
}

/** Seed -O2 pre-check function table with (extern-c ...) declarations so FFI calls validate arity cleanly. */
function xaO2PreSeedFfiExterns(exts, funs) {
  if ((exts === null)) {
    return funs;
  } else {
    const d = head(exts);
    const anm = xaFfiExtAlienName(d);
    const ar = xaFfiListLen(xaFfiExtParams(d));
    return xaO2PreSeedFfiExterns(tail(exts), xaSbPut(anm, [null, ar], funs));
  }
}

/** Entry point running `-O1`-equivalent compile-time validation reusing precomputed `mres-tbl`. */
function xaO2PrecheckModWith(mod, mresTbl) {
  const gord = xaCmodXcmglobord(mod);
  if ((!(gord === null))) {
    throw new Error(("Pure error: mutable globals are not supported: " + tail(head(gord))));
  } else {
    const ffi = xaCmodFfi(mod);
    const exts = (pairp(ffi) ? head(ffi) : null);
    const funs = xaO2PreSeedFfiExterns(exts, xaCmodXcmfuns(mod));
    const globs = xaCmodXcmglobs(mod);
    const cspec = xaCmodCaps(mod);
    const _ok1 = xaO2PreCheckDefunsWith(xaCmodXcmfunord(mod), funs, globs, cspec, mresTbl);
    const _ok2 = xaO2PreLoop(xaPushExprsWith(null, null, xaCmodXcmtops(mod)), funs, globs, cspec, true);
    return mod;
  }
}

/**
 * Verifies a function has unique non-reserved parameter names and 1–4 `f64`-typed parameters for `$f64` ABI
 * eligibility.
 */
function xaO2F64abiCountF64(params, ptypes, seen, nf64) {
  if ((params === null)) {
    return (al_bool((nf64 >= 1n)) && al_bool((nf64 <= 4n)));
  } else {
    const p = al_str(head(params));
    if ((al_equal(p, "nil") || al_equal(p, "t") || (!(xaSbHasP(p, seen) === null)))) {
      return null;
    } else {
      const pt = ((ptypes === null) ? 0n : head(ptypes));
      const rpt = ((ptypes === null) ? null : tail(ptypes));
      if (al_equal(pt, "f64")) {
        if ((nf64 >= 4n)) {
          return null;
        } else {
          return xaO2F64abiCountF64(tail(params), rpt, xaAvlPut(p, true, seen), (nf64 + 1n));
        }
      } else {
        return xaO2F64abiCountF64(tail(params), rpt, xaAvlPut(p, true, seen), nf64);
      }
    }
  }
}

/** Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters. */
function xaO2F64abiBindParams(params, ptypes, kenv, tenv) {
  if ((params === null)) {
    return cons(kenv, tenv);
  } else {
    const p = al_str(head(params));
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    return xaO2F64abiBindParams(tail(params), rpt, xaAvlPut(p, (al_equal(pt, "f64") ? sym("f64") : sym("gpr")), kenv), xaAvlPut(p, pt, tenv));
  }
}

/** Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`. */
function xaO2F64abiStRawF64Nf(st, stypes) {
  if (al_truthy(xaTypStypesGenericP(st, stypes))) {
    return 0n;
  } else {
    const rec = xaTypStypesRec(st, stypes);
    if ((rec === null)) {
      return 0n;
    } else {
      const nf = head(rec);
      if (((nf >= 1n) && (nf <= 6n) && al_truthy(xaTypAllF64FieldsP(tail(rec))))) {
        return nf;
      } else {
        return 0n;
      }
    }
  }
}

/**
 * Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
 * for inline `$f64` lowering.
 */
function xaO2F64abiRawAccFnInfo(hn, funs, ftypes, stypes) {
  const frec = xaSbGetVal(hn, funs);
  if ((frec === null)) {
    return null;
  } else {
    const ps = nth(2n, frec);
    const bd = nth(3n, frec);
    if ((pairp(ps) && (tail(ps) === null) && pairp(bd) && (tail(bd) === null))) {
      const b0 = head(bd);
      if ((pairp(b0) && symbolp(head(b0)) && al_equal(xaListLen(tail(b0)), 2n))) {
        const bh = al_str(head(b0));
        const ba0 = nth(1n, b0);
        const ci = nth(2n, b0);
        if ((al_equal(bh, "__xa_raw_f64_ref") &&
          symbolp(ba0) &&
          al_equal(al_str(ba0), al_str(head(ps))) &&
          numberp(ci) &&
          (ci >= 1n) &&
          (ci <= 6n))) {
          const fthit = xaSbGetVal(hn, ftypes);
          const pt = ((fthit === null) ? 0n : head(fthit));
          if ((stringp(pt) && (xaO2F64abiStRawF64Nf(pt, stypes) >= ci))) {
            return cons(pt, ci);
          } else {
            return null;
          }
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
}

/** Infers an expression's gradual type during `$f64` dual-entry ABI verification. */
function xaO2F64abiExprTyp(expr, tenv, ftypes, stypes, funs, fn) {
  return xaTypEval(expr, tenv, null, [fn, ftypes, stypes, null, sym("sound"), funs]);
}

/** Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking. */
function xaO2F64abiFixexprP(expr, kenv, tenv, ftypes, stypes, funs, fn) {
  if ((numberp(expr) && al_truthy(xaFixnumFits(expr)))) {
    return true;
  } else if (symbolp(expr)) {
    const nm = al_str(expr);
    return (al_equal(tail(xaAvlGet(nm, kenv)), sym("gpr")) && al_equal(tail(xaAvlGet(nm, tenv)), 1n));
  } else {
    return al_equal(xaO2F64abiExprTyp(expr, tenv, ftypes, stypes, funs, fn), 1n);
  }
}

/** Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type. */
function xaO2F64abiGprArgOkP(arg, pt, kenv, tenv, ftypes, stypes, funs, fn) {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else if (al_equal(pt, 1n)) {
    return xaO2F64abiFixexprP(arg, kenv, tenv, ftypes, stypes, funs, fn);
  } else {
    const at = xaO2F64abiExprTyp(arg, tenv, ftypes, stypes, funs, fn);
    if (al_equal(pt, "vec")) {
      return (
        al_equal(at, "vec")
          ? true
          : (al_truthy(xaTypIsStructP(at)) ? al_bool((!(xaTypStypesRec(at, stypes) === null))) : null)
      );
    } else if (al_equal(pt, "list")) {
      return (
        al_equal(at, "list") ||
        (
          al_equal(at, "pair") ||
          (
            al_bool((arg === null)) ||
            (
              pairp(arg) &&
              (
                symbolp(head(arg)) &&
                (al_equal(al_str(head(arg)), "quote") && al_bool((nth(1n, arg) === null)))
              )
            )
          )
        )
      );
    } else {
      return al_equal(at, pt);
    }
  }
}

/** Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion. */
function xaO2F64abiPushExprs(xs, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2F64abiPushExprs(tail(xs), cons(head(xs), stk));
  }
}

/** Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules. */
function xaO2F64abiAllF64Loop(stk, kenv, tenv, ftypes, stypes, funs, fn, curset) {
  if ((stk === null)) {
    return true;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      if (al_eq(tail(xaAvlGet(al_str(expr), kenv)), sym("f64"))) {
        return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = al_str(head(expr));
      const args = tail(expr);
      const argc = xaListLen(args);
      if ((!(xaSbHasP(hn, kenv) === null))) {
        return null;
      } else if ((al_equal(hn, "progn") || al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "cond"))) {
        if (al_equal(xaO2F64abiExprTyp(expr, tenv, ftypes, stypes, funs, fn), "f64")) {
          return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else {
          return null;
        }
      } else if ((al_equal(hn, "if") && al_equal(argc, 3n))) {
        return xaO2F64abiAllF64Loop(xaO2F64abiPushExprs(tail(args), rem), kenv, tenv, ftypes, stypes, funs, fn, curset);
      } else {
        const frec = xaSbGetVal(hn, funs);
        if ((!(frec === null))) {
          if ((al_equal(argc, nth(1n, frec)) &&
            (al_truthy(xaSbHasP(hn, curset)) ||
              (!(xaO2F64abiRawAccFnInfo(hn, funs, ftypes, stypes) === null))))) {
            return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
          } else {
            return null;
          }
        } else if (((argc >= 2n) &&
          (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/")))) {
          return xaO2F64abiAllF64Loop(xaO2F64abiPushExprs(args, rem), kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else if (((al_equal(argc, 1n) && (al_equal(hn, "f64") || al_equal(hn, "f64sqrt"))) ||
          (al_equal(argc, 2n) &&
            (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*") || al_equal(hn, "f64/"))) ||
          (al_equal(argc, 2n) &&
            al_equal(hn, "__xa_raw_f64_ref") &&
            numberp(nth(1n, args)) &&
            (nth(1n, args) >= 1n) &&
            (nth(1n, args) <= xaO2F64abiStRawF64Nf(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), stypes))) ||
          (al_equal(argc, 2n) &&
            (al_equal(hn, "f64-vec-ref") || al_equal(hn, "at")) &&
            al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec")))) {
          return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else {
          return null;
        }
      }
    }
  }
}

/** Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules. */
function xaO2F64abiAllF64P(args, kenv, tenv, ftypes, stypes, funs, fn, curset) {
  return xaO2F64abiAllF64Loop(args, kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/**
 * Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
 * allocation-free in `$f64` bodies.
 */
function xaO2F64abiNonrawVecP(at, stypes, hasraw) {
  if (al_equal(at, "vec")) {
    return al_bool((hasraw === null));
  } else if ((stringp(at) && al_truthy(xaTypIsStructP(at)))) {
    if (al_truthy(xaTypStypesGenericP(at, stypes))) {
      return true;
    } else {
      const rec = xaTypStypesRec(at, stypes);
      if ((rec === null)) {
        return null;
      } else {
        const nf = head(rec);
        if ((nf < 0n)) {
          return true;
        } else {
          return al_bool((!((nf >= 1n) &&
            (nf <= 6n) &&
            (al_truthy(xaTypAllF64FieldsP(tail(rec))) || al_truthy(xaTypAllI64FieldsP(tail(rec)))))));
        }
      }
    }
  } else {
    return null;
  }
}

/** Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules. */
function xaO2F64abiIsF64ExprP(expr, kenv, tenv, ftypes, stypes, funs, fn, curset) {
  return xaO2F64abiAllF64Loop([expr], kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/** Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants. */
function xaO2F64abiGprBiP(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw) {
  if (al_equal(argc, 1n)) {
    return xaStrIn(
      hn,
      "fx-",
      "not",
      "null",
      "car",
      "cdr",
      "pairp",
      "symbolp",
      "stringp",
      "numberp",
      "vecp",
      "__xa_plain_vec_p",
      "mapp",
      "slicep",
      "f64p",
      "i64-vecp",
      "f64-vecp",
      "f32-vecp",
      "i32-vecp",
      "u8-vecp",
      "string-length",
      "vec-len",
      "f64-vec-len",
      "i64-vec-len",
      "f32-vec-len",
      "i32-vec-len",
      "u8-vec-len",
      "u8-vec-sum",
      "slice-len",
      "len"
    );
  } else if (al_equal(argc, 2n)) {
    return al_or(
      xaStrIn(
        hn,
        "fx+",
        "fx-",
        "fx*",
        "fx/",
        "fxmod",
        "fxand",
        "fxor",
        "fxxor",
        "fxshl",
        "fxshr",
        "fx<",
        "fx>",
        "fx<=",
        "fx>=",
        "fx=",
        "eq",
        "u8-vec-ref",
        "i32-vec-ref",
        "char-code-at",
        "byte"
      ),
      () => al_or(
        (
          al_equal(hn, "vec-ref")
            ? (() => {
              const at = xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn);
              return xaO2F64abiNonrawVecP(at, stypes, hasraw);
            })()
            : null
        ),
        () => (
          al_equal(hn, "at")
            ? (() => {
              const at = xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn);
              return al_or(
                xaStrIn(at, "u8-vec", "i32-vec", "str", "slice", "list", "pair"),
                () => xaO2F64abiNonrawVecP(at, stypes, hasraw)
              );
            })()
            : null
        )
      )
    );
  } else {
    return (al_equal(argc, 3n) && al_equal(hn, "u8-vec-find"));
  }
}

/** Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack. */
function xaO2F64abiPushAll(xs, dem, tail_2, kenv, tenv, stk) {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2F64abiPushAll(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), dem, tail_2, kenv, tenv], stk));
  }
}

/** Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form. */
function xaO2F64abiPushSeq(xs, dem, tail_2, kenv, tenv, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), dem, tail_2, kenv, tenv], stk);
  } else {
    return xaO2F64abiPushSeq(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), sym("stmt"), null, kenv, tenv], stk));
  }
}

/** Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests. */
function xaO2F64abiPushAndor(xs, dem, kenv, tenv, stk) {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), dem, null, kenv, tenv], stk);
  } else {
    return xaO2F64abiPushAndor(tail(xs), dem, kenv, tenv, cons([head(xs), sym("cond"), null, kenv, tenv], stk));
  }
}

/** Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`. */
function xaO2F64abiPushCond(cls, dem, tail_2, kenv, tenv, stk, hasdef) {
  if ((cls === null)) {
    if ((al_eq(dem, sym("f64")) && (hasdef === null))) {
      return null;
    } else {
      return cons(true, stk);
    }
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const isdef = xaCondIsDefaultP(head(cl), xaAvlGet("t", kenv));
      const s1 = xaO2F64abiPushSeq(tail(cl), dem, tail_2, kenv, tenv, stk);
      const s2 = (al_truthy(isdef) ? s1 : cons([head(cl), sym("cond"), null, kenv, tenv], s1));
      return xaO2F64abiPushCond(tail(cls), dem, tail_2, kenv, tenv, s2, (al_truthy(hasdef) ? hasdef : (al_truthy(isdef) ? al_bool((tail(cls) === null)) : null)));
    }
  }
}

/**
 * Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
 * ABI checking.
 */
function xaO2F64abiBindLet(bnds, okv, otenv, ckv, ctenv, stk, ftypes, stypes, funs, fn, curset) {
  if ((bnds === null)) {
    return [ckv, ctenv, stk];
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) ||
      (symbolp(head(b)) === null) ||
      (pairp(tail(b)) === null) ||
      (!(tail(tail(b)) === null)))) {
      return null;
    } else {
      const vnm = al_str(head(b));
      if ((al_equal(vnm, "nil") || al_equal(vnm, "t"))) {
        return null;
      } else {
        const rhs = nth(1n, b);
        const isf = xaO2F64abiIsF64ExprP(rhs, okv, otenv, ftypes, stypes, funs, fn, curset);
        const rdem = (al_truthy(isf) ? sym("f64") : sym("gpr"));
        const rt = (al_truthy(isf) ? "f64" : xaO2F64abiExprTyp(rhs, otenv, ftypes, stypes, funs, fn));
        return xaO2F64abiBindLet(tail(bnds), okv, otenv, xaAvlPut(vnm, rdem, ckv), xaAvlPut(vnm, rt, ctenv), cons([rhs, rdem, null, okv, otenv], stk), ftypes, stypes, funs, fn, curset);
      }
    }
  }
}

/** Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs. */
function xaO2F64abiBindLetstar(bnds, ckv, ctenv, stk, ftypes, stypes, funs, fn, curset) {
  if ((bnds === null)) {
    return [ckv, ctenv, stk];
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) ||
      (symbolp(head(b)) === null) ||
      (pairp(tail(b)) === null) ||
      (!(tail(tail(b)) === null)))) {
      return null;
    } else {
      const vnm = al_str(head(b));
      if ((al_equal(vnm, "nil") || al_equal(vnm, "t"))) {
        return null;
      } else {
        const rhs = nth(1n, b);
        const isf = xaO2F64abiIsF64ExprP(rhs, ckv, ctenv, ftypes, stypes, funs, fn, curset);
        const rdem = (al_truthy(isf) ? sym("f64") : sym("gpr"));
        const rt = (al_truthy(isf) ? "f64" : xaO2F64abiExprTyp(rhs, ctenv, ftypes, stypes, funs, fn));
        return xaO2F64abiBindLetstar(tail(bnds), xaAvlPut(vnm, rdem, ckv), xaAvlPut(vnm, rt, ctenv), cons([rhs, rdem, null, ckv, ctenv], stk), ftypes, stypes, funs, fn, curset);
      }
    }
  }
}

/** Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter. */
function xaO2F64abiPushCallArgs(args, ptypes, kenv, tenv, stk, ftypes, stypes, funs, fn) {
  if ((args === null)) {
    return cons(true, stk);
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_equal(pt, "f64")) {
      return xaO2F64abiPushCallArgs(tail(args), rpt, kenv, tenv, cons([head(args), sym("f64"), null, kenv, tenv], stk), ftypes, stypes, funs, fn);
    } else if (al_truthy(xaO2F64abiGprArgOkP(head(args), pt, kenv, tenv, ftypes, stypes, funs, fn))) {
      return xaO2F64abiPushCallArgs(tail(args), rpt, kenv, tenv, cons([head(args), sym("gpr"), null, kenv, tenv], stk), ftypes, stypes, funs, fn);
    } else {
      return null;
    }
  }
}

/**
 * Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
 * dual-entry calling convention.
 */
function xaO2F64abiBodyLoop(stk, fn, arity, ftypes, stypes, funs, curset, hasraw) {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const dem = nth(1n, it);
    const tail_2 = nth(2n, it);
    const kenv = nth(3n, it);
    const tenv = nth(4n, it);
    if (((expr === null) || al_eq(expr, true))) {
      if (al_eq(dem, sym("f64"))) {
        return null;
      } else {
        return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
      }
    } else if (numberp(expr)) {
      if (((!(al_eq(dem, sym("f64")))) && al_truthy(xaFixnumFits(expr)))) {
        return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
      } else {
        return null;
      }
    } else if (symbolp(expr)) {
      const nm = al_str(expr);
      const khit = xaAvlGet(nm, kenv);
      if ((khit === null)) {
        if (((!(al_eq(dem, sym("f64")))) && (al_equal(nm, "t") || al_equal(nm, "nil")))) {
          return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
        } else {
          return null;
        }
      } else {
        const kd = tail(khit);
        if (al_eq(kd, sym("f64"))) {
          if ((al_eq(dem, sym("f64")) || al_eq(dem, sym("stmt")))) {
            return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return null;
          }
        } else if (al_eq(dem, sym("f64"))) {
          return null;
        } else {
          return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = al_str(head(expr));
      const args = tail(expr);
      const argc = xaListLen(args);
      if (al_equal(hn, "quote")) {
        if (al_eq(dem, sym("f64"))) {
          return null;
        } else {
          const qv = head(args);
          if (((qv === null) || symbolp(qv) || (numberp(qv) && al_truthy(xaFixnumFits(qv))))) {
            return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return null;
          }
        }
      } else if (al_equal(hn, "if")) {
        if ((al_eq(dem, sym("f64")) && (!(al_equal(argc, 3n))))) {
          return null;
        } else if (((argc < 2n) || (argc > 3n))) {
          return null;
        } else {
          const s1 = (al_equal(argc, 3n) ? cons([nth(2n, args), dem, tail_2, kenv, tenv], rem) : rem);
          const s2 = cons([nth(1n, args), dem, tail_2, kenv, tenv], s1);
          const s3 = cons([head(args), sym("cond"), null, kenv, tenv], s2);
          return xaO2F64abiBodyLoop(s3, fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if (al_equal(hn, "progn")) {
        if ((args === null)) {
          if (al_eq(dem, sym("f64"))) {
            return null;
          } else {
            return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        } else {
          return xaO2F64abiBodyLoop(xaO2F64abiPushSeq(args, dem, tail_2, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
        if (al_eq(dem, sym("f64"))) {
          return null;
        } else {
          const ad = (al_eq(dem, sym("stmt")) ? sym("cond") : dem);
          return xaO2F64abiBodyLoop(xaO2F64abiPushAndor(args, ad, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if (al_equal(hn, "cond")) {
        const cr = xaO2F64abiPushCond(args, dem, tail_2, kenv, tenv, rem, null);
        if ((cr === null)) {
          return null;
        } else {
          return xaO2F64abiBodyLoop(tail(cr), fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if (al_equal(hn, "let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const lr = xaO2F64abiBindLet(head(args), kenv, tenv, kenv, tenv, rem, ftypes, stypes, funs, fn, curset);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2F64abiBodyLoop(xaO2F64abiPushSeq(tail(args), dem, tail_2, nth(0n, lr), nth(1n, lr), nth(2n, lr)), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        }
      } else if (al_equal(hn, "let*")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const lr = xaO2F64abiBindLetstar(head(args), kenv, tenv, rem, ftypes, stypes, funs, fn, curset);
          if ((lr === null)) {
            return null;
          } else {
            return xaO2F64abiBodyLoop(xaO2F64abiPushSeq(tail(args), dem, tail_2, nth(0n, lr), nth(1n, lr), nth(2n, lr)), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        }
      } else if ((!(xaSbHasP(hn, kenv) === null))) {
        return null;
      } else {
        const cfrec = xaSbGetVal(hn, funs);
        if ((!(cfrec === null))) {
          if ((!(al_equal(argc, nth(1n, cfrec))))) {
            return null;
          } else if ((al_truthy(xaSbHasP(hn, curset)) && (al_eq(dem, sym("f64")) || al_eq(dem, sym("stmt"))))) {
            const cfhit = xaSbGetVal(hn, ftypes);
            const cpt = ((cfhit === null) ? null : head(cfhit));
            const pr = xaO2F64abiPushCallArgs(args, cpt, kenv, tenv, rem, ftypes, stypes, funs, fn);
            if ((pr === null)) {
              return null;
            } else {
              return xaO2F64abiBodyLoop(tail(pr), fn, arity, ftypes, stypes, funs, curset, hasraw);
            }
          } else {
            const rai = xaO2F64abiRawAccFnInfo(hn, funs, ftypes, stypes);
            if ((al_eq(dem, sym("f64")) &&
              (!(rai === null)) &&
              al_truthy(xaO2F64abiGprArgOkP(head(args), head(rai), kenv, tenv, ftypes, stypes, funs, fn)))) {
              return xaO2F64abiBodyLoop(cons([head(args), sym("gpr"), null, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
            } else {
              return null;
            }
          }
        } else if (al_eq(dem, sym("f64"))) {
          if ((al_equal(argc, 1n) && al_equal(hn, "f64sqrt"))) {
            return xaO2F64abiBodyLoop(cons([head(args), sym("f64"), null, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else if ((al_equal(argc, 1n) && al_equal(hn, "f64"))) {
            if (al_truthy(xaO2F64abiIsF64ExprP(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset))) {
              return xaO2F64abiBodyLoop(cons([head(args), sym("f64"), null, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
            } else if (al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn))) {
              return xaO2F64abiBodyLoop(cons([head(args), sym("gpr"), null, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
            } else {
              return null;
            }
          } else if ((al_equal(argc, 2n) &&
            (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*") || al_equal(hn, "f64/")))) {
            return xaO2F64abiBodyLoop(cons(
              [head(args), sym("f64"), null, kenv, tenv],
              cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
            ), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else if (((argc >= 2n) &&
            (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/")))) {
            if ((al_equal(argc, 2n) || al_equal(hn, "+") || al_equal(hn, "*"))) {
              return xaO2F64abiBodyLoop(xaO2F64abiPushAll(args, sym("f64"), null, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
            } else {
              return null;
            }
          } else if ((al_equal(argc, 2n) && al_equal(hn, "__xa_raw_f64_ref"))) {
            const ci = nth(1n, args);
            if ((numberp(ci) && (ci >= 1n) && (ci <= 6n))) {
              const at = xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn);
              if ((stringp(at) && (xaO2F64abiStRawF64Nf(at, stypes) >= ci))) {
                return xaO2F64abiBodyLoop(cons([head(args), sym("gpr"), null, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
              } else {
                return null;
              }
            } else {
              return null;
            }
          } else if ((al_equal(argc, 2n) &&
            (al_equal(hn, "f64-vec-ref") ||
              (al_equal(hn, "at") &&
                al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))) &&
            al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec") &&
            al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
            return xaO2F64abiBodyLoop(cons(
              [head(args), sym("gpr"), null, kenv, tenv],
              cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
            ), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return null;
          }
        } else if ((al_equal(argc, 2n) && (al_equal(hn, "f64<") || al_equal(hn, "f64>") || al_equal(hn, "f64=")))) {
          return xaO2F64abiBodyLoop(cons(
            [head(args), sym("f64"), null, kenv, tenv],
            cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
          ), fn, arity, ftypes, stypes, funs, curset, hasraw);
        } else if ((al_equal(argc, 2n) && (al_equal(hn, "<") || al_equal(hn, ">") || al_equal(hn, "=")))) {
          if ((al_truthy(xaO2F64abiIsF64ExprP(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) &&
            al_truthy(xaO2F64abiIsF64ExprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn, curset)))) {
            return xaO2F64abiBodyLoop(cons(
              [head(args), sym("f64"), null, kenv, tenv],
              cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
            ), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else if ((al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
            al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
            return xaO2F64abiBodyLoop(cons(
              [head(args), sym("gpr"), null, kenv, tenv],
              cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
            ), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return null;
          }
        } else if ((al_equal(argc, 2n) && (al_equal(hn, "<=") || al_equal(hn, ">=")))) {
          if ((al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
            al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
            return xaO2F64abiBodyLoop(cons(
              [head(args), sym("gpr"), null, kenv, tenv],
              cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
            ), fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return null;
          }
        } else if (al_truthy(xaO2F64abiGprBiP(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw))) {
          return xaO2F64abiBodyLoop(xaO2F64abiPushAll(args, sym("gpr"), null, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw);
        } else {
          return null;
        }
      }
    }
  }
}

/** Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`. */
function xaO2F64abiFnOkP(fn, ftypes, stypes, funs, curset, hasraw) {
  const frec = xaSbGetVal(fn, funs);
  const arity = nth(1n, frec);
  const params = nth(2n, frec);
  const body = nth(3n, frec);
  const fhit = xaSbGetVal(fn, ftypes);
  const ptypes = ((fhit === null) ? null : head(fhit));
  const ep = xaO2F64abiBindParams(params, ptypes, null, null);
  return xaO2F64abiBodyLoop(xaO2F64abiPushSeq(body, sym("f64"), true, head(ep), tail(ep), null), fn, arity, ftypes, stypes, funs, curset, hasraw);
}

/**
 * Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
 * `$f64` ABI fixpoint.
 */
function xaO2F64abiSeed(names, funs, ftypes, cands, candlist) {
  if ((names === null)) {
    return cons(cands, candlist);
  } else {
    const fn = head(names);
    if (al_equal(al_len(fn), 0n)) {
      return xaO2F64abiSeed(tail(names), funs, ftypes, cands, candlist);
    } else {
      const frec = xaSbGetVal(fn, funs);
      const arity = nth(1n, frec);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const fhit = xaSbGetVal(fn, ftypes);
      if ((al_equal(head(frec), 0n) ||
        (body === null) ||
        (arity < 1n) ||
        (arity > 6n) ||
        (fhit === null) ||
        (!(al_equal(tail(fhit), "f64"))))) {
        return xaO2F64abiSeed(tail(names), funs, ftypes, cands, candlist);
      } else if ((xaO2F64abiCountF64(params, head(fhit), null, 0n) === null)) {
        return xaO2F64abiSeed(tail(names), funs, ftypes, cands, candlist);
      } else {
        const mres = xaAnalyzeFnBodyWith(params, body);
        if (((head(mres) === null) && (nth(1n, mres) === null) && (nth(2n, mres) === null))) {
          return xaO2F64abiSeed(tail(names), funs, ftypes, xaSbPut(fn, true, cands), cons(fn, candlist));
        } else {
          return xaO2F64abiSeed(tail(names), funs, ftypes, cands, candlist);
        }
      }
    }
  }
}

/** Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set. */
function xaO2F64abiFixptStep(todo, ftypes, stypes, funs, curset, hasraw, nextset, nextlist, changed) {
  if ((todo === null)) {
    if (al_truthy(changed)) {
      return xaO2F64abiFixpt(nextlist, ftypes, stypes, funs, nextset, hasraw);
    } else {
      return curset;
    }
  } else {
    const fn = head(todo);
    if (al_truthy(xaO2F64abiFnOkP(fn, ftypes, stypes, funs, curset, hasraw))) {
      return xaO2F64abiFixptStep(tail(todo), ftypes, stypes, funs, curset, hasraw, xaSbPut(fn, true, nextset), cons(fn, nextlist), changed);
    } else {
      return xaO2F64abiFixptStep(tail(todo), ftypes, stypes, funs, curset, hasraw, nextset, nextlist, true);
    }
  }
}

/** Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points. */
function xaO2F64abiFixpt(candlist, ftypes, stypes, funs, curset, hasraw) {
  if ((candlist === null)) {
    return null;
  } else {
    return xaO2F64abiFixptStep(candlist, ftypes, stypes, funs, curset, hasraw, null, null, null);
  }
}

/**
 * Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
 * contracts/retguard) and stores it in `lintbl` slot 7.
 */
function xaO2AttachF64abi(mod) {
  if (((xaCmodO2P(mod) === null) ||
    (!(al_equal(al_len(xaCmodXcmobjpfx(mod)), 0n))) ||
    (!(xaCmodXcmprof(mod) === null)) ||
    al_truthy(xaCmodSandboxP(mod)) ||
    al_truthy((() => {
      const tfn = xaCmodTraceFn(mod);
      if ((tfn === null)) {
        return null;
      } else {
        return al_bool((al_len(tfn) > 0n));
      }
    })()) ||
    al_truthy(xaCmodContractsP(mod)) ||
    (!(xaCmodRetguard(mod) === null)))) {
    return mod;
  } else {
    const tt = xaCmodTyptbl(mod);
    const ft = ((tt === null) ? null : head(tt));
    const st = ((tt === null) ? null : head(tail(tt)));
    const hasraw = xaO2ModHasRawStructP(mod);
    const sr = xaO2F64abiSeed(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), ft, null, null);
    const f64t = xaO2F64abiFixpt(tail(sr), ft, st, xaCmodXcmfuns(mod), head(sr), hasraw);
    if ((f64t === null)) {
      return mod;
    } else {
      const lt = xaCmodLintbl(mod);
      const nlt = [
        xaLintblCons(lt),
        xaLintblVec(lt),
        xaLintblMap(lt),
        xaLintblRev(lt),
        xaLintblNoalloc(lt),
        xaLintblTotal(lt),
        xaLintblBce(lt),
        f64t
      ];
      return xaCmodSetLintbl(mod, nlt);
    }
  }
}

/** Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis. */
function xaO2MvLastExpr(xs) {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaO2MvLastExpr(tail(xs));
  }
}

/** Recognizes an unshadowed `t` catch-all test in a `cond` clause. */
function xaCondIsDefaultP(test, shadowT) {
  return (al_equal(test, true) && al_bool((shadowT === null)));
}

/** Recognizes an `else` or `t` default arm head in a `case` form. */
function xaCaseIsDefHeadP(hd) {
  if ((symbolp(hd) === null)) {
    return null;
  } else {
    const nm = al_str(hd);
    return (al_equal(nm, "else") || al_equal(nm, "t"));
  }
}

/**
 * Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
 * `t` default.
 */
function xaO2MvPushCond(cls, curfn, depth, shad, stk) {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const nstk = cons([xaO2MvLastExpr(tail(cl)), curfn, depth, shad], stk);
      if ((tail(cls) === null)) {
        if (al_truthy(xaCondIsDefaultP(head(cl), xaAvlGet("t", shad)))) {
          return cons(true, nstk);
        } else {
          return null;
        }
      } else {
        return xaO2MvPushCond(tail(cls), curfn, depth, shad, nstk);
      }
    }
  }
}

/** Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists. */
function xaO2MvPushCase(cls, hasdef, curfn, depth, shad, stk) {
  if ((cls === null)) {
    if (al_truthy(hasdef)) {
      return cons(true, stk);
    } else {
      return null;
    }
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const isdef = (al_truthy(hasdef) ? hasdef : xaCaseIsDefHeadP(head(cl)));
      const nstk = cons([xaO2MvLastExpr(tail(cl)), curfn, depth, shad], stk);
      return xaO2MvPushCase(tail(cls), isdef, curfn, depth, shad, nstk);
    }
  }
}

/**
 * Single-value return inference for undeclared callees: true when every tail
 * leaf of the (transitively inlined) body yields exactly one value. Forms that
 * may return several values (funcall, apply, nonlocal returns, ...) and
 * unknown shapes fail closed.
 * Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
 */
function xaO2SingleRetOpaqueP(hn) {
  const bn = xaBiName(hn);
  return (
    al_equal(bn, "funcall") ||
    (al_equal(bn, "apply") || (al_equal(bn, "catch-return") || al_equal(bn, "return-val")))
  );
}

/**
 * Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
 * declared arity or transitive body inspection with cycle guard.
 */
function xaO2SingleRetCallTarget(hn, checkArity, argc, stk, seen, tables) {
  const frec = xaSbGetVal(hn, head(tables));
  const declared = xaSbGetVal(hn, nth(2n, tables));
  if ((frec === null)) {
    return (
      (!(al_truthy(xaSbHasP(stringDowncase(hn), nth(1n, tables)))))
        ? (al_truthy(xaBuiltinInfo(xaBiName(hn))) ? xaO2SingleRetLoop(stk, seen, tables) : null)
        : null
    );
  } else if ((!(declared === null))) {
    if (al_equal(declared, 1n)) {
      return xaO2SingleRetLoop(stk, seen, tables);
    } else {
      return null;
    }
  } else if ((!(xaSbHasP(hn, seen) === null))) {
    return xaO2SingleRetLoop(stk, seen, tables);
  } else if ((((checkArity === null) || al_equal(argc, nth(1n, frec))) && pairp(nth(3n, frec)))) {
    return xaO2SingleRetLoop(cons([xaO2MvLastExpr(nth(3n, frec)), hn, 0n, xaSymSetAddList(nth(2n, frec), null)], stk), xaAvlPut(hn, true, seen), tables);
  } else {
    return null;
  }
}

/**
 * Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
 * body inspection with cycle guard.
 */
function xaO2SingleRetCall(hn, args, stk, seen, tables) {
  return xaO2SingleRetCallTarget(hn, true, xaListLen(args), stk, seen, tables);
}

/** Check every operand that short-circuit evaluation may return. */
function xaO2SingleRetPush(args, curfn, shad, stk) {
  if ((args === null)) {
    return stk;
  } else {
    return xaO2SingleRetPush(tail(args), curfn, shad, cons([head(args), curfn, 0n, shad], stk));
  }
}

/**
 * Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
 * (failing closed on opaque ops).
 */
function xaO2SingleRetLoop(stk, seen, tables) {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    const expr = head(item);
    const curfn = nth(1n, item);
    const shad = nth(3n, item);
    if ((pairp(expr) === null)) {
      return xaO2SingleRetLoop(rem, seen, tables);
    } else if ((symbolp(head(expr)) === null)) {
      return null;
    } else {
      const hn = al_str(head(expr));
      const bn = xaBiName(hn);
      const args = tail(expr);
      if ((!(xaSbHasP(hn, shad) === null))) {
        return null;
      } else if ((al_equal(hn, "quote") || al_equal(hn, "lambda"))) {
        return xaO2SingleRetLoop(rem, seen, tables);
      } else if (al_equal(hn, "values")) {
        if (al_equal(xaListLen(args), 1n)) {
          return xaO2SingleRetLoop(rem, seen, tables);
        } else {
          return null;
        }
      } else if (al_equal(hn, "__xa_uniq")) {
        if (pairp(tail(args))) {
          return xaO2SingleRetLoop(cons([nth(1n, args), curfn, 0n, shad], rem), seen, tables);
        } else {
          return null;
        }
      } else if (((al_equal(bn, "funcall") || al_equal(bn, "apply")) && (xaSbHasP(hn, head(tables)) === null))) {
        if ((pairp(args) && symbolp(head(args)) && (!(head(args) === null)) && (!(al_eq(head(args), true))))) {
          const tnm = al_str(head(args));
          const ta = xaBiAliasP(tnm);
          const tb = (al_truthy(ta) ? xaBiName(tnm) : tnm);
          if ((al_equal(tb, "funcall") || al_equal(tb, "apply"))) {
            return null;
          } else if (((!al_truthy(ta)) && (!(xaSbHasP(tb, shad) === null)))) {
            return null;
          } else if (al_truthy(ta)) {
            if ((!(xaBuiltinInfo(tb) === null))) {
              return xaO2SingleRetLoop(rem, seen, tables);
            } else {
              return null;
            }
          } else if (al_truthy(xaSbHasP(tb, head(tables)))) {
            return xaO2SingleRetCallTarget(tb, null, 0n, rem, seen, tables);
          } else if (((!(al_truthy(xaSbHasP(stringDowncase(tb), nth(1n, tables))))) &&
            (!(xaBuiltinInfo(tb) === null)))) {
            return xaO2SingleRetLoop(rem, seen, tables);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else if ((al_truthy(xaO2SingleRetOpaqueP(hn)) && (xaSbHasP(hn, head(tables)) === null))) {
        return null;
      } else if (al_equal(hn, "if")) {
        if ((pairp(tail(args)) === null)) {
          return null;
        } else {
          const s1 = (pairp(tail(tail(args))) ? cons([nth(2n, args), curfn, 0n, shad], rem) : rem);
          const s2 = cons([nth(1n, args), curfn, 0n, shad], s1);
          return xaO2SingleRetLoop(s2, seen, tables);
        }
      } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
        return xaO2SingleRetLoop(xaO2SingleRetPush(args, curfn, shad, rem), seen, tables);
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        if ((pairp(args) === null)) {
          return xaO2SingleRetLoop(rem, seen, tables);
        } else {
          return xaO2SingleRetLoop(cons([xaO2MvLastExpr(args), curfn, 0n, shad], rem), seen, tables);
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const nshad = xaSymSetAddList(xaO2LetBndNames(head(args), null), shad);
          return xaO2SingleRetLoop(cons([xaO2MvLastExpr(tail(args)), curfn, 0n, nshad], rem), seen, tables);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
          return null;
        } else {
          const nshad = xaSymSetAddList(head(args), shad);
          return xaO2SingleRetLoop(cons([xaO2MvLastExpr(tail(tail(args))), curfn, 0n, nshad], rem), seen, tables);
        }
      } else if (al_equal(hn, "cond")) {
        const res = xaO2MvPushCond(args, curfn, 0n, shad, rem);
        if ((res === null)) {
          return null;
        } else {
          return xaO2SingleRetLoop(tail(res), seen, tables);
        }
      } else if (al_equal(hn, "case")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const res = xaO2MvPushCase(tail(args), null, curfn, 0n, shad, rem);
          if ((res === null)) {
            return null;
          } else {
            return xaO2SingleRetLoop(tail(res), seen, tables);
          }
        }
      } else if (al_equal(hn, "->>")) {
        if ((pairp(args) === null)) {
          return null;
        } else if ((tail(args) === null)) {
          return xaO2SingleRetLoop(cons([head(args), curfn, 0n, shad], rem), seen, tables);
        } else {
          const ls = xaO2MvLastExpr(tail(args));
          if (symbolp(ls)) {
            const lhn = al_str(ls);
            if (((!(xaSbHasP(lhn, shad) === null)) ||
              (al_truthy(xaO2SingleRetOpaqueP(lhn)) && (xaSbHasP(lhn, head(tables)) === null)))) {
              return null;
            } else {
              return xaO2SingleRetCallTarget(lhn, null, 0n, rem, seen, tables);
            }
          } else if ((pairp(ls) && symbolp(head(ls)))) {
            const lhn = al_str(head(ls));
            if (((!(xaSbHasP(lhn, shad) === null)) ||
              (al_truthy(xaO2SingleRetOpaqueP(lhn)) && (xaSbHasP(lhn, head(tables)) === null)))) {
              return null;
            } else {
              return xaO2SingleRetCallTarget(lhn, null, 0n, rem, seen, tables);
            }
          } else {
            return null;
          }
        }
      } else {
        return xaO2SingleRetCall(hn, args, rem, seen, tables);
      }
    }
  }
}

/** Proves a direct call can replace its primary value with a scalar temporary without losing secondary values. */
function xaO2FunctionSingleRetP(callee, funs, globs, retcnts) {
  const declared = xaSbGetVal(callee, retcnts);
  const frec = xaSbGetVal(callee, funs);
  if (al_equal(declared, 1n)) {
    return true;
  } else if ((!(declared === null))) {
    return null;
  } else if (((frec === null) || (pairp(nth(3n, frec)) === null))) {
    return null;
  } else {
    return xaO2SingleRetLoop([[xaO2MvLastExpr(nth(3n, frec)), callee, 0n, xaSymSetAddList(nth(2n, frec), null)]], xaAvlPut(callee, true, null), [funs, globs, retcnts]);
  }
}

