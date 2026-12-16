// [Alien pure view (ts) | 56 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Surface parse node cap per linear length expression (Wave-T21 Section 4.2). */
export function xanT21cMaxNodes(): unknown {
  return 32n;
}

/** Surface parse nesting depth cap per linear length expression. */
export function xanT21cMaxDepth(): unknown {
  return 8n;
}

/** Distinct length variable cap per linear length expression. */
export function xanT21cMaxVars(): unknown {
  return 8n;
}

/** Surface literal and final canonical coefficient bound ([-1048576, 1048576]). */
export function xanT21cMaxLit(): unknown {
  return 1048576n;
}

/** Intermediate exact arithmetic work bound ([-2^30, 2^30]). */
export function xanT21cMaxWork(): unknown {
  return 1073741824n;
}

/** True when a type-position length expression is a compound list rather than an atom. */
export function xanT21cLinShapeP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        al_truthy(xanProperListP(x))
          ? (symbolp(head(x)) && (al_bool((!(head(x) === null))) && al_bool((!(al_eq(head(x), true))))))
          : null
      )
      : null
  );
}

/** Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation. */
export function xanT21cC10(ctx: unknown, reason: unknown): unknown {
  return cons(null, ("Unmodelled length obligation in " + ctx + ": " + reason));
}

/** Test whether an exact integer lies within the symmetric bound [-lim, lim]. */
// local
function xanT21cInBoundP(v: unknown, lim: unknown): unknown {
  return (al_bool((v >= (0n - lim))) && al_bool((v <= lim)));
}

/** Compare two symbols by their lowercased string names for canonical term ordering. */
// local
function xanT21cSymLtP(a: unknown, b: unknown): unknown {
  const sa = stringDowncase(al_str(a));
  const sb = stringDowncase(al_str(b));
  return xanStrLtLoop(sa, sb, 0n, al_len(sa), al_len(sb));
}

/** Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds. */
// local
function xanT21cMergeTerms(as: unknown, bs: unknown, acc: unknown): unknown {
  if (((as === null) && (bs === null))) {
    return cons(true, reverse(acc));
  } else if ((as === null)) {
    return cons(true, xanRevAppend(acc, bs));
  } else if ((bs === null)) {
    return cons(true, xanRevAppend(acc, as));
  } else {
    const a = head(as);
    const b = head(bs);
    const va = head(a);
    const vb = head(b);
    if (al_eq(va, vb)) {
      const c = (tail(a) + tail(b));
      if ((!(al_truthy(xanT21cInBoundP(c, xanT21cMaxWork()))))) {
        return cons(null, "budget");
      } else {
        return xanT21cMergeTerms(tail(as), tail(bs), ((c === 0n) ? acc : cons(cons(va, c), acc)));
      }
    } else if (al_truthy(xanT21cSymLtP(va, vb))) {
      return xanT21cMergeTerms(tail(as), bs, cons(a, acc));
    } else {
      return xanT21cMergeTerms(as, tail(bs), cons(b, acc));
    }
  }
}

/** Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds. */
// local
function xanT21cScaleTerms(ts: unknown, k: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return cons(true, reverse(acc));
  } else if ((k === 0n)) {
    return cons(true, null);
  } else {
    const c = (tail(head(ts)) * k);
    if ((!(al_truthy(xanT21cInBoundP(c, xanT21cMaxWork()))))) {
      return cons(null, "budget");
    } else {
      return xanT21cScaleTerms(tail(ts), k, cons(cons(head(head(ts)), c), acc));
    }
  }
}

/** Negate every coefficient in a term list, checking intermediate bounds. */
// local
function xanT21cNegTerms(ts: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return cons(true, reverse(acc));
  } else {
    const c = (0n - tail(head(ts)));
    if ((!(al_truthy(xanT21cInBoundP(c, xanT21cMaxWork()))))) {
      return cons(null, "budget");
    } else {
      return xanT21cNegTerms(tail(ts), cons(cons(head(head(ts)), c), acc));
    }
  }
}

/** Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps. */
// local
function xanT21cLinAdd(l1: unknown, l2: unknown): unknown {
  const c0 = (head(l1) + head(l2));
  if ((!(al_truthy(xanT21cInBoundP(c0, xanT21cMaxWork()))))) {
    return cons(null, "budget");
  } else {
    return xanLetOk(
      (ts(xanT21cMergeTerms(tail(l1), tail(l2), null)))(),
      ((xanProperListLen(ts) > xanT21cMaxVars()) ? cons(null, "budget") : cons(true, cons(c0, ts)))
    );
  }
}

/** Subtract canonical linear form l2 from l1 within intermediate work and variable caps. */
// local
function xanT21cLinSub(l1: unknown, l2: unknown): unknown {
  const c0 = (0n - head(l2));
  if ((!(al_truthy(xanT21cInBoundP(c0, xanT21cMaxWork()))))) {
    return cons(null, "budget");
  } else {
    return xanLetOk((nts(xanT21cNegTerms(tail(l2), null)))(), xanT21cLinAdd(l1, cons(c0, nts)));
  }
}

/** Scale a canonical linear form by non-negative integer k within intermediate work bounds. */
// local
function xanT21cLinScale(l: unknown, k: unknown): unknown {
  const c0 = (head(l) * k);
  if ((!(al_truthy(xanT21cInBoundP(c0, xanT21cMaxWork()))))) {
    return cons(null, "budget");
  } else {
    return xanLetOk((ts(xanT21cScaleTerms(tail(l), k, null)))(), cons(true, cons(c0, ts)));
  }
}

/** Verify final canonical constant and every coefficient lie in [-1048576, 1048576]. */
// local
function xanT21cCanonBoundsOkP(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if ((!(al_truthy(xanT21cInBoundP(tail(head(ts)), xanT21cMaxLit()))))) {
    return null;
  } else {
    return xanT21cCanonBoundsOkP(tail(ts));
  }
}

/** Parse a list of + operands and accumulate their canonical sum and AST node count. */
// local
function xanT21cParseSum(args: unknown, tpSet: unknown, depth: unknown, nodes: unknown, acc: unknown, root: unknown): unknown {
  if ((args === null)) {
    return cons(true, cons(acc, nodes));
  } else {
    return xanLetOk(
      (r(xanT21cParseRec(head(args), tpSet, depth, nodes, root)))(),
      (() => {
        const sr = xanT21cLinAdd(acc, head(r));
        if ((head(sr) === null)) {
          return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
        } else {
          return xanT21cParseSum(tail(args), tpSet, depth, tail(r), tail(sr), root);
        }
      })()
    );
  }
}

/** Parse a (* a b) length expression: one operand must be a non-negative literal in budget. */
// local
function xanT21cParseMul(a: unknown, b: unknown, tpSet: unknown, depth: unknown, nodes: unknown, root: unknown): unknown {
  const aLit = (numberp(a) && al_bool((!f64p(a))));
  const bLit = (numberp(b) && al_bool((!f64p(b))));
  if (((!al_truthy(aLit)) && (!al_truthy(bLit)))) {
    return cons(
      null,
      ("Type error: nonlinear length " + al_str(root) + ": a length may multiply a variable only by a non-negative integer literal")
    );
  } else if ((al_truthy(aLit) && (a < 0n))) {
    return cons(
      null,
      ("Type error: nonlinear length " + al_str(root) + ": a length may multiply a variable only by a non-negative integer literal")
    );
  } else if ((al_truthy(bLit) && (b < 0n))) {
    return cons(
      null,
      ("Type error: nonlinear length " + al_str(root) + ": a length may multiply a variable only by a non-negative integer literal")
    );
  } else if (((al_truthy(aLit) && (a > xanT21cMaxLit())) || (al_truthy(bLit) && (b > xanT21cMaxLit())))) {
    return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
  } else if (al_truthy(aLit)) {
    return xanLetOk(
      (r(xanT21cParseRec(b, tpSet, depth, al_wrap((nodes + 1n)), root)))(),
      (() => {
        const sr = xanT21cLinScale(head(r), a);
        if ((head(sr) === null)) {
          return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
        } else {
          return cons(true, cons(tail(sr), tail(r)));
        }
      })()
    );
  } else {
    return xanLetOk(
      (r(xanT21cParseRec(a, tpSet, depth, al_wrap((nodes + 1n)), root)))(),
      (() => {
        const sr = xanT21cLinScale(head(r), b);
        if ((head(sr) === null)) {
          return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
        } else {
          return cons(true, cons(tail(sr), tail(r)));
        }
      })()
    );
  }
}

/** Recursively parse and fold one length expression under node and depth budgets. */
// local
function xanT21cParseRec(e: unknown, tpSet: unknown, depth: unknown, nodes: unknown, root: unknown): unknown {
  const n1 = al_wrap((nodes + 1n));
  if (((depth > xanT21cMaxDepth()) || (n1 > xanT21cMaxNodes()))) {
    return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
  } else if (f64p(e)) {
    return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
  } else if (numberp(e)) {
    if ((e < 0n)) {
      return cons(null, ("Type error: length " + al_str(e) + " is negative"));
    } else if ((e > xanT21cMaxLit())) {
      return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
    } else {
      return cons(true, cons(cons(e, null), n1));
    }
  } else if (al_truthy(xanNameSymP(e))) {
    if (((!(tpSet === null)) && tpSet.has(e))) {
      return cons(true, cons(cons(0n, [cons(e, 1n)]), n1));
    } else {
      return cons(null, ("Type error: undeclared length parameter " + al_str(e)));
    }
  } else if ((!(pairp(e) &&
    al_truthy(xanProperListP(e)) &&
    symbolp(head(e)) &&
    (!(head(e) === null)) &&
    (!(al_eq(head(e), true)))))) {
    return cons(null, ("Type error: invalid length expression " + al_str(e)));
  } else {
    const op = head(e);
    const args = tail(e);
    const argc = xanProperListLen(args);
    const d1 = al_wrap((depth + 1n));
    if (al_eq(op, sym("+"))) {
      if (((argc < 2n) || (argc > 8n))) {
        return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
      } else {
        return xanT21cParseSum(args, tpSet, d1, n1, cons(0n, null), root);
      }
    } else if (al_eq(op, sym("-"))) {
      if ((!(argc === 2n))) {
        return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
      } else {
        return xanLetOk(
          (r1(xanT21cParseRec(nth(0n, args), tpSet, d1, n1, root)))(r2(xanT21cParseRec(nth(1n, args), tpSet, d1, tail(r1), root))),
          (() => {
            const sr = xanT21cLinSub(head(r1), head(r2));
            if ((head(sr) === null)) {
              return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
            } else {
              return cons(true, cons(tail(sr), tail(r2)));
            }
          })()
        );
      }
    } else if (al_eq(op, sym("*"))) {
      if ((!(argc === 2n))) {
        return cons(null, ("Type error: length " + al_str(root) + " exceeds the length budget"));
      } else {
        return xanT21cParseMul(nth(0n, args), nth(1n, args), tpSet, d1, n1, root);
      }
    } else {
      return cons(
        null,
        ("Type error: " + al_str(op) + " is not a length operator; lengths use +, - and * by an integer literal")
      );
    }
  }
}

/** Parse and canonicalize a surface length expression, checking final bounds and negative constants. */
export function xanT21cParseLin(expr: unknown, tpSet: unknown): unknown {
  return xanLetOk(
    (r(xanT21cParseRec(expr, tpSet, 0n, 0n, expr)))(),
    (() => {
      const lin = head(r);
      const c0 = head(lin);
      const ts = tail(lin);
      if (((!(al_truthy(xanT21cInBoundP(c0, xanT21cMaxLit())))) ||
        (!al_truthy(xanT21cCanonBoundsOkP(ts))) ||
        (xanProperListLen(ts) > xanT21cMaxVars()))) {
        return cons(null, ("Type error: length " + al_str(expr) + " exceeds the length budget"));
      } else if (((ts === null) && (c0 < 0n))) {
        return cons(null, ("Type error: length " + al_str(expr) + " is negative"));
      } else {
        return cons(true, lin);
      }
    })()
  );
}

/** True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p). */
export function xanT21cLinSlotP(x: unknown, tpSet: unknown): unknown {
  return (al_truthy(xanT21cLinShapeP(x)) ? al_bool((!(head(xanT21cParseLin(x, tpSet)) === null))) : null);
}

/** Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length. */
export function xanT21cDiagnoseBadVecLen(ty: unknown, tpSet: unknown): unknown {
  const ix = xanT12TylenIndex(ty);
  if ((ix === null)) {
    return null;
  } else if ((al_truthy(xanT21cLinShapeP(ix)) ||
    (numberp(ix) && (!f64p(ix)) && ((ix < 0n) || (ix > xanT21cMaxLit()))))) {
    const r = xanT21cParseLin(ix, tpSet);
    if ((head(r) === null)) {
      return tail(r);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound). */
export function xanT21cTypeLenVars(ty: unknown, tpSet: unknown, acc: unknown): unknown {
  const ix = xanT12TylenIndex(ty);
  if ((ix === null)) {
    return acc;
  } else if ((al_truthy(xanNameSymP(ix)) && (!(tpSet === null)) && tpSet.has(ix))) {
    if (al_truthy(member(ix, acc))) {
      return acc;
    } else {
      return cons(ix, acc);
    }
  } else if (al_truthy(xanT21cLinShapeP(ix))) {
    const r = xanT21cParseLin(ix, tpSet);
    if ((head(r) === null)) {
      return acc;
    } else {
      return xanT21cCollectTermVars(tail(tail(r)), acc);
    }
  } else {
    return acc;
  }
}

/** Push variable names from a canonical linear term list onto acc without duplicates. */
// local
function xanT21cCollectTermVars(ts: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return acc;
  } else {
    const v = head(head(ts));
    return xanT21cCollectTermVars(tail(ts), (al_truthy(member(v, acc)) ? acc : cons(v, acc)));
  }
}

/** True when any parameter or return type carries a compound length expression. */
export function xanT21cSigHasCompoundP(types: unknown, retTy: unknown): unknown {
  if (pairp(types)) {
    if (al_truthy(xanT21cLinShapeP(xanT12TylenIndex(head(types))))) {
      return true;
    } else {
      return xanT21cSigHasCompoundP(tail(types), retTy);
    }
  } else {
    return xanT21cLinShapeP(xanT12TylenIndex(retTy));
  }
}

/** True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0). */
// local
function xanT21cNonnegSynP(lin: unknown): unknown {
  return ((head(lin) >= 0n) ? xanT21cCoeffsNonnegP(tail(lin)) : null);
}

/** Check that every coefficient in a canonical term list is non-negative. */
// local
function xanT21cCoeffsNonnegP(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if ((tail(head(ts)) < 0n)) {
    return null;
  } else {
    return xanT21cCoeffsNonnegP(tail(ts));
  }
}

/** Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr. */
// local
function xanT21cPosTermExpr(c: unknown, aexpr: unknown): unknown {
  if ((c === 1n)) {
    return aexpr;
  } else {
    return [sym("*"), c, aexpr];
  }
}

/** Partition canonical terms into positive and negated-negative Alien arithmetic operand lists. */
// local
function xanT21cSplitExprTerms(ts: unknown, amap: unknown, pos: unknown, neg: unknown): unknown {
  if ((ts === null)) {
    return cons(reverse(pos), reverse(neg));
  } else {
    const v = head(head(ts));
    const c = tail(head(ts));
    const ae = al_at((amap.get(v) ?? null), 2n);
    if ((c > 0n)) {
      return xanT21cSplitExprTerms(tail(ts), amap, cons(xanT21cPosTermExpr(c, ae), pos), neg);
    } else {
      return xanT21cSplitExprTerms(tail(ts), amap, pos, cons(xanT21cPosTermExpr((0n - c), ae), neg));
    }
  }
}

/** Fold a non-empty list of Alien terms into binary + expressions. */
// local
function xanT21cFoldPlus(xs: unknown): unknown {
  if ((xs === null)) {
    return 0n;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return [sym("+"), head(xs), xanT21cFoldPlus(tail(xs))];
  }
}

/** Instantiate a canonical linear length expression over the parameter anchor map as an Alien term. */
// local
function xanT21cSubstLin(lin: unknown, amap: unknown): unknown {
  const c0 = head(lin);
  const sp = xanT21cSplitExprTerms(tail(lin), amap, null, null);
  const pos0 = head(sp);
  const neg0 = tail(sp);
  const pos = ((c0 > 0n) ? cons(c0, pos0) : pos0);
  const neg = ((c0 < 0n) ? cons((0n - c0), neg0) : neg0);
  if (((pos === null) && (neg === null))) {
    return 0n;
  } else if ((neg === null)) {
    return xanT21cFoldPlus(pos);
  } else if ((pos === null)) {
    return [sym("-"), 0n, xanT21cFoldPlus(neg)];
  } else {
    return [sym("-"), xanT21cFoldPlus(pos), xanT21cFoldPlus(neg)];
  }
}

/** Parse every parameter's length slot into entries (vec pname fam op lin is-compound). */
// local
function xanT21cCollectParamLens(names: unknown, types: unknown, tpSet: unknown, acc: unknown): unknown {
  if (((names === null) || (types === null))) {
    return cons(true, reverse(acc));
  } else {
    const ty = head(types);
    const ix = xanT12TylenIndex(ty);
    if ((ix === null)) {
      return xanT21cCollectParamLens(tail(names), tail(types), tpSet, acc);
    } else {
      return xanLetOk(
        (lin(xanT21cParseLin(ix, tpSet)))(),
        (() => {
          const fam = xanUnbangTypeStr(head(ty));
          const op = xanT12TylenOp(ty);
          return xanT21cCollectParamLens(tail(names), tail(types), tpSet, cons([head(names), fam, op, lin, xanT21cLinShapeP(ix)], acc));
        })()
      );
    }
  }
}

/** Count how many parameter length entries mention variable v. */
// local
function xanT21cCountVarParams(pents: unknown, v: unknown, n: unknown): unknown {
  if ((pents === null)) {
    return n;
  } else {
    const hasV = al_bool((!(assoc(v, tail(al_at(head(pents), 3n))) === null)));
    return xanT21cCountVarParams(tail(pents), v, (al_truthy(hasV) ? al_wrap((n + 1n)) : n));
  }
}

/** Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families. */
// local
function xanT21cFindAtomicAnchor(pents: unknown, v: unknown, wantModelled: unknown): unknown {
  if ((pents === null)) {
    return null;
  } else {
    const e = head(pents);
    const op = al_at(e, 2n);
    const lin = al_at(e, 3n);
    const ts = tail(lin);
    const isAtom = (
      al_bool((head(lin) === 0n)) &&
      (
        pairp(ts) &&
        (al_bool((tail(ts) === null)) && (al_eq(head(head(ts)), v) && al_bool((tail(head(ts)) === 1n))))
      )
    );
    if ((al_truthy(isAtom) && ((!al_truthy(wantModelled)) || (!(op === null))))) {
      return e;
    } else {
      return xanT21cFindAtomicAnchor(tail(pents), v, wantModelled);
    }
  }
}

/** Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param. */
// local
function xanT21cFindSelfAnchor(pents: unknown, v: unknown): unknown {
  if ((!(xanT21cCountVarParams(pents, v, 0n) === 1n))) {
    return null;
  } else {
    return xanT21cFindSelfAnchorLoop(pents, v);
  }
}

/** Scan parameter entries for the unique single-variable linear entry mentioning v. */
// local
function xanT21cFindSelfAnchorLoop(pents: unknown, v: unknown): unknown {
  if ((pents === null)) {
    return null;
  } else {
    const e = head(pents);
    const ts = tail(al_at(e, 3n));
    if ((pairp(ts) && (tail(ts) === null) && al_eq(head(head(ts)), v) && (tail(head(ts)) > 0n))) {
      return e;
    } else {
      return xanT21cFindSelfAnchorLoop(tail(pents), v);
    }
  }
}

/** Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10. */
// local
function xanT21cResolveOneAnchor(v: unknown, pents: unknown, ctx: unknown): unknown {
  const modAt = xanT21cFindAtomicAnchor(pents, v, true);
  if ((!(modAt === null))) {
    return cons(true, cons([sym("atomic"), al_at(modAt, 0n), [al_at(modAt, 2n), al_at(modAt, 0n)]], null));
  } else {
    const fltAt = xanT21cFindAtomicAnchor(pents, v, null);
    if ((!(fltAt === null))) {
      return cons(true, cons([sym("float"), al_at(fltAt, 0n), null], null));
    } else {
      const sa = xanT21cFindSelfAnchor(pents, v);
      if ((sa === null)) {
        return xanT21cC10(ctx, ("length variable " + al_str(v) + " has no modelled anchor parameter"));
      } else {
        const pname = al_at(sa, 0n);
        const op = al_at(sa, 2n);
        const lin = al_at(sa, 3n);
        const c0 = head(lin);
        const k = tail(head(tail(lin)));
        if ((k > 1n)) {
          return xanT21cC10(ctx, ("self-anchor for " + al_str(v) + " requires divisibility by " + al_str(k)));
        } else if ((op === null)) {
          return xanT21cC10(ctx, ("self-anchor for " + al_str(v) + " depends on an unmodelled float lane"));
        } else {
          const lt = [op, pname];
          const aexpr = ((c0 === 0n) ? lt : ((c0 > 0n) ? [sym("-"), lt, c0] : [sym("+"), lt, (0n - c0)]));
          const req = ((c0 > 0n) ? [[sym(">="), lt, c0]] : null);
          return cons(true, cons([sym("self"), pname, aexpr], req));
        }
      }
    }
  }
}

/** Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs. */
// local
function xanT21cBuildAnchors(lvs: unknown, pents: unknown, ctx: unknown, amap: unknown, reqs: unknown): unknown {
  if ((lvs === null)) {
    return cons(true, cons(amap, reverse(reqs)));
  } else {
    return xanLetOk(
      (r(xanT21cResolveOneAnchor(head(lvs), pents, ctx)))(),
      xanT21cBuildAnchors(tail(lvs), pents, ctx, mapPut(amap, head(lvs), head(r)), xanRevAppend(tail(r), reqs))
    );
  }
}

/** Verify no variable in a canonical term list relies on an unmodelled float-lane anchor. */
// local
function xanT21cCheckNoFloatAnchor(ts: unknown, amap: unknown, ctx: unknown): unknown {
  if ((ts === null)) {
    return cons(true, null);
  } else {
    const v = head(head(ts));
    const a = (amap.get(v) ?? null);
    if (((a === null) || al_eq(al_at(a, 0n), sym("float")))) {
      return xanT21cC10(ctx, ("length variable " + al_str(v) + " depends on an unmodelled float-lane anchor"));
    } else {
      return xanT21cCheckNoFloatAnchor(tail(ts), amap, ctx);
    }
  }
}

/** True when parameter entry e is already used as the atomic or self anchor for its sole variable. */
// local
function xanT21cIsAnchorParamP(e: unknown, amap: unknown): unknown {
  const ts = tail(al_at(e, 3n));
  const v = ((pairp(ts) && (tail(ts) === null)) ? head(head(ts)) : null);
  const a = ((v === null) ? null : (amap.get(v) ?? null));
  return (al_bool((!(a === null))) && al_eq(al_at(a, 1n), al_at(e, 0n)));
}

/** Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes. */
// local
function xanT21cEmitParamFacts(pents: unknown, amap: unknown, ctx: unknown, acc: unknown): unknown {
  if ((pents === null)) {
    return cons(true, reverse(acc));
  } else {
    const e = head(pents);
    const pname = al_at(e, 0n);
    const fam = al_at(e, 1n);
    const op = al_at(e, 2n);
    const lin = al_at(e, 3n);
    const isCmp = al_at(e, 4n);
    if ((op === null)) {
      if (al_truthy(isCmp)) {
        return xanT21cC10(ctx, ("compound length on unmodelled float lane " + fam));
      } else {
        return xanT21cEmitParamFacts(tail(pents), amap, ctx, acc);
      }
    } else if (((tail(lin) === null) && (!al_truthy(isCmp)))) {
      return xanT21cEmitParamFacts(tail(pents), amap, ctx, acc);
    } else {
      return xanLetOk(
        (_f(xanT21cCheckNoFloatAnchor(tail(lin), amap, ctx)))(),
        (() => {
          const expr = xanT21cSubstLin(lin, amap);
          const acc1 = (al_truthy(xanT21cIsAnchorParamP(e, amap)) ? acc : cons([sym("="), [op, pname], expr], acc));
          const acc2 = (
            (al_truthy(xanT21cNonnegSynP(lin)) || al_truthy(xanT21cIsAnchorParamP(e, amap)))
              ? acc1
              : cons([sym(">="), expr, 0n], acc1)
          );
          return xanT21cEmitParamFacts(tail(pents), amap, ctx, acc2);
        })()
      );
    }
  }
}

/** Emit implicit return length obligation and any return-only L >= 0 entry guard. */
// local
function xanT21cEmitRetFacts(retTy: unknown, tpSet: unknown, amap: unknown, ctx: unknown): unknown {
  const ix = xanT12TylenIndex(retTy);
  if ((ix === null)) {
    return cons(true, cons(null, null));
  } else {
    return xanLetOk(
      (lin(xanT21cParseLin(ix, tpSet)))(),
      (() => {
        const fam = xanUnbangTypeStr(head(retTy));
        const op = xanT12TylenOp(retTy);
        const isCmp = xanT21cLinShapeP(ix);
        if ((op === null)) {
          return xanT21cC10(ctx, ("return length on unmodelled float lane " + fam));
        } else if (((tail(lin) === null) && (!al_truthy(isCmp)))) {
          return cons(true, cons(null, null));
        } else {
          return xanLetOk(
            (_f(xanT21cCheckNoFloatAnchor(tail(lin), amap, ctx)))(),
            (() => {
              const expr = xanT21cSubstLin(lin, amap);
              const req = (al_truthy(xanT21cNonnegSynP(lin)) ? null : [[sym(">="), expr, 0n]]);
              const ens = [[sym("="), [op, sym("result")], expr]];
              return cons(true, cons(req, ens));
            })()
          );
        }
      })()
    );
  }
}

/** Whole-signature Pillar C length-fact builder called when a signature has any compound length. */
export function xanT21cVlenSigFacts(names: unknown, types: unknown, retTy: unknown, tps: unknown, tpSet: unknown, ctx: unknown): unknown {
  const allTys = ((retTy === null) ? types : append(types, [retTy]));
  const bad = ((tps === null) ? null : xanT12VlenTvarConflict(allTys, tps, tpSet));
  if ((!(bad === null))) {
    return cons(
      null,
      ("Type parameter '" + al_str(bad) + "' of " + ctx + " is used as both a vector length index and an element type")
    );
  } else {
    return xanLetOk(
      (pents(xanT21cCollectParamLens(names, types, tpSet, null)))(),
      (() => {
        const lvs = xanT12LenTvars(allTys, tpSet, null);
        return xanLetOk(
          (ar(xanT21cBuildAnchors(lvs, pents, ctx, new Map(), null)))(
            preqs(xanT21cEmitParamFacts(pents, head(ar), ctx, null)),
            rres(xanT21cEmitRetFacts(retTy, tpSet, head(ar), ctx))
          ),
          cons(true, cons(xanAppendFast(tail(ar), xanAppendFast(preqs, head(rres))), tail(rres)))
        );
      })()
    );
  }
}

/** True when op is one of the six Wave-T21 Pillar C vector builtins. */
export function xanT21cVecxOpP(op: unknown): unknown {
  return (
    al_eq(op, sym("vec-append")) ||
    (
      al_eq(op, sym("vec-push")) ||
      (
        al_eq(op, sym("vec-sub")) ||
        (al_eq(op, sym("vec-take")) || (al_eq(op, sym("vec-drop")) || al_eq(op, sym("vec-tail"))))
      )
    )
  );
}

/**
 * Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
 * Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
 * the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
 */
// local
function xanT21cVecFam(vid: unknown, k: unknown, st: unknown, expK: unknown, op: unknown, checkEmpty: unknown): unknown {
  if (al_eq(k, sym("i64vec"))) {
    return cons(true, [sym("i64vec"), xanI64vecCap(), sym("i64vec"), sym("int"), null, st]);
  } else if (al_eq(k, sym("i32vec"))) {
    return cons(true, [sym("i32vec"), xanI32vecCap(), sym("i32vec"), sym("int"), null, st]);
  } else if (al_eq(k, sym("u8vec"))) {
    return cons(true, [sym("u8vec"), xanU8vecCap(), sym("u8vec"), sym("int"), null, st]);
  } else if (al_eq(k, sym("f32vec"))) {
    return cons(true, [sym("f32vec"), xanF32vecCap(), sym("f32vec"), sym("float"), null, st]);
  } else if (al_eq(k, sym("f64vec"))) {
    return xanT21cC10(al_str(op), "f64-vec is an unmodelled float lane");
  } else if ((pairp(k) && al_eq(head(k), sym("vec")))) {
    return cons(true, [sym("vec"), 33554432n, k, tail(k), xanT18RefContainerElemRef(k), st]);
  } else if ((al_truthy(xanTupleKindP(k)) && pairp(tail(k)) && al_truthy(xanAllKindsEqualP(tail(k))))) {
    const ek = head(tail(k));
    return cons(true, [sym("vec"), 33554432n, cons(sym("vec"), ek), ek, null, st]);
  } else if ((al_eq(k, sym("vec")) && pairp(expK) && al_eq(head(expK), sym("vec")))) {
    if (al_truthy(checkEmpty)) {
      const lr = xanStVlen(st, vid);
      const pr = xanVcProveLe(
        tail(lr),
        xanLinVar(head(lr)),
        (al_str(op) + " requires empty vec to promote unparameterized vec")
      );
      if (al_truthy(head(pr))) {
        return cons(true, [sym("vec"), 33554432n, expK, tail(expK), xanT18RefContainerElemRef(expK), tail(pr)]);
      } else {
        return cons(null, (al_str(op) + " cannot promote non-empty unparameterized vec to " + al_str(expK)));
      }
    } else {
      return cons(true, [sym("vec"), 33554432n, expK, tail(expK), xanT18RefContainerElemRef(expK), st]);
    }
  } else {
    return cons(null, (al_str(op) + " requires a modelled vector family, got " + al_str(k)));
  }
}

/** Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`. */
// local
function xanT21cCheckUnparamEmptyRes(op: unknown, vk: unknown, expK: unknown, st: unknown, resLenLin: unknown): unknown {
  if (al_eq(vk, sym("vec"))) {
    const pr = xanVcProveLe(st, resLenLin, (al_str(op) + " requires empty result to promote unparameterized vec"));
    if (al_truthy(head(pr))) {
      return pr;
    } else {
      return cons(null, (al_str(op) + " cannot promote non-empty unparameterized vec to " + al_str(expK)));
    }
  } else {
    return cons(true, st);
  }
}

/** Intern the vector length of vid, pinning fixed tuple lengths when needed. */
// local
function xanT21cVlenOf(st: unknown, vid: unknown, k: unknown): unknown {
  return xanStVlen((al_truthy(xanTupleKindP(k)) ? xanStAssumeTupleLen(st, vid, k) : st), vid);
}

/** Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law. */
// local
function xanT21cAppendOne(aId: unknown, bId: unknown, ka: unknown, kb: unknown, st: unknown, expK: unknown): unknown {
  return xanLetOk(
    (fa(xanT21cVecFam(aId, ka, st, expK, sym("vec-append"), true)))(fb(xanT21cVecFam(bId, kb, al_at(fa, 5n), expK, sym("vec-append"), true))),
    ((!(al_eq(al_at(fa, 0n), al_at(fb, 0n)))) ? cons(
      null,
      ("vec-append family mismatch: " + al_str(al_at(fa, 0n)) + " vs " + al_str(al_at(fb, 0n)))
    ) : ((al_eq(al_at(fa, 0n), sym("vec")) && (!(al_equal(al_at(fa, 2n), al_at(fb, 2n))))) ? cons(
      null,
      ("vec-append element type mismatch: " + al_str(al_at(fa, 3n)) + " vs " + al_str(al_at(fb, 3n)))
    ) : (() => {
      const cap = al_at(fa, 1n);
      const rk = al_at(fa, 2n);
      const la = xanT21cVlenOf(al_at(fb, 5n), aId, ka);
      const lb = xanT21cVlenOf(tail(la), bId, kb);
      const sumLe = xanLinAdd(xanLinAdd(xanLinVar(head(la)), xanLinVar(head(lb))), xanLinConst((0n - cap)));
      return xanLetOk(
        (r1(xanVcProveLe(tail(lb), sumLe, ("vec-append result length <= max-len (" + al_str(cap) + ")"))))(),
        (() => {
          const ar = xanStApp(r1, ("vapp:" + al_str(al_at(fa, 0n))), cons(sym("vapp"), al_at(fa, 0n)), [aId, bId], rk);
          const nid = head(ar);
          const nlr = xanStVlen(tail(ar), nid);
          const s2 = xanStAddEqInt(
            tail(nlr),
            xanLinSub(xanLinVar(head(nlr)), xanLinAdd(xanLinVar(head(la)), xanLinVar(head(lb))))
          );
          return cons(true, [nid, rk, s2]);
        })()
      );
    })()))
  );
}

/** True when a symbolic kind is an exact or fixnum integer ('int or 'exint). */
// local
function xanT21cIntKP(k: unknown): unknown {
  return (al_eq(k, sym("int")) || al_eq(k, sym("exint")));
}

/** Prove element conversion / range obligation for (vec-push v x) across all modelled families. */
// local
function xanT21cPushElemVc(st: unknown, fam: unknown, ek: unknown, refK: unknown, xId: unknown, xk: unknown, genv: unknown): unknown {
  if (al_eq(fam, sym("i64vec"))) {
    if ((!al_truthy(xanT21cIntKP(xk)))) {
      return cons(null, ("vec-push i64-vec element must be int, got " + al_str(xk)));
    } else {
      return xanVcProveRange(st, xId, xanI64RawMin(), xanI64RawMax(), "vec-push i64-vec element i64");
    }
  } else if (al_eq(fam, sym("i32vec"))) {
    if ((!al_truthy(xanT21cIntKP(xk)))) {
      return cons(null, ("vec-push i32-vec element must be int, got " + al_str(xk)));
    } else {
      return xanVcProveRange(st, xId, xanI32Min(), xanI32Max(), "vec-push i32-vec element i32");
    }
  } else if (al_eq(fam, sym("u8vec"))) {
    if ((!al_truthy(xanT21cIntKP(xk)))) {
      return cons(null, ("vec-push u8-vec element must be int, got " + al_str(xk)));
    } else {
      return xanVcProveRange(st, xId, 0n, 255n, "vec-push u8-vec element u8");
    }
  } else if (al_eq(fam, sym("f32vec"))) {
    if ((al_eq(xk, sym("float")) || al_truthy(xanT21cIntKP(xk)))) {
      return cons(true, st);
    } else {
      return cons(null, ("vec-push f32-vec element must be float or int, got " + al_str(xk)));
    }
  } else if ((!(refK === null))) {
    return xanT18ProveElemRef(refK, xId, xk, st, genv, "vec-push element");
  } else if ((!(al_truthy(xanKindGuardCompatP(xk, ek, true))))) {
    return cons(null, ("vec-push element type mismatch: expected " + al_str(ek) + ", got " + al_str(xk)));
  } else if ((al_truthy(xanT21cIntKP(xk)) &&
    (al_eq(ek, sym("int")) || al_truthy(xanKindOptOrUnionHasIntP(ek))))) {
    return xanVcProveRange(st, xId, xanFxMin(), xanFxMax(), "vec-push i64 fix61");
  } else {
    return cons(true, st);
  }
}

/** Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1. */
// local
function xanT21cPushOne(vId: unknown, xId: unknown, vk: unknown, xk: unknown, st: unknown, expK: unknown, genv: unknown): unknown {
  return xanLetOk(
    (fv(xanT21cVecFam(vId, vk, st, expK, sym("vec-push"), true)))(),
    (() => {
      const fam = al_at(fv, 0n);
      const cap = al_at(fv, 1n);
      const rk = al_at(fv, 2n);
      const ek = al_at(fv, 3n);
      const refK = al_at(fv, 4n);
      const lv = xanT21cVlenOf(al_at(fv, 5n), vId, vk);
      const szLe = xanLinAdd(xanLinVar(head(lv)), xanLinConst((1n - cap)));
      return xanLetOk(
        (r1(xanVcProveLe(tail(lv), szLe, ("vec-push result length <= max-len (" + al_str(cap) + ")"))))(r2(xanT21cPushElemVc(r1, fam, ek, refK, xId, xk, genv))),
        (() => {
          const r2b = (al_eq(fam, sym("vec")) ? xanT18MarkUtdElem(r2, xId, xk) : r2);
          const ar = xanStApp(r2b, ("vpush:" + al_str(fam)), cons(sym("vpush"), fam), [vId, xId], rk);
          const nid = head(ar);
          const nlr = xanStVlen(tail(ar), nid);
          const s3 = xanStAddEqInt(
            tail(nlr),
            xanLinSub(xanLinVar(head(nlr)), xanLinAdd(xanLinVar(head(lv)), xanLinConst(1n)))
          );
          return cons(true, [nid, rk, s3]);
        })()
      );
    })()
  );
}

/** Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo. */
// local
function xanT21cSubOne(vId: unknown, loId: unknown, hiId: unknown, vk: unknown, lok: unknown, hik: unknown, st: unknown, expK: unknown): unknown {
  return xanLetOk(
    (fv(xanT21cVecFam(vId, vk, st, expK, sym("vec-sub"), null)))(),
    (
      (!(al_truthy(xanT21cIntKP(lok)) && al_truthy(xanT21cIntKP(hik))))
        ? cons(null, ("vec-sub requires int bounds, got " + al_str(lok) + " and " + al_str(hik)))
        : (() => {
          const fam = al_at(fv, 0n);
          const rk = al_at(fv, 2n);
          const lv = xanT21cVlenOf(al_at(fv, 5n), vId, vk);
          const lid = head(lv);
          const resLen = xanLinDiff(hiId, loId);
          return xanLetOk(
            (r1(xanVcProveLe(tail(lv), xanLinVarC(loId, -1n), "vec-sub lo >= 0")))(
              r2(xanVcProveLe(r1, xanLinDiff(loId, hiId), "vec-sub lo <= hi")),
              r3(xanVcProveLe(r2, xanLinDiff(hiId, lid), "vec-sub hi <= len")),
              r4(xanT21cCheckUnparamEmptyRes(sym("vec-sub"), vk, expK, r3, resLen))
            ),
            (() => {
              const ar = xanStApp(r4, ("vsub:" + al_str(fam)), cons(sym("vsub"), fam), [vId, loId, hiId], rk);
              const nid = head(ar);
              const nlr = xanStVlen(tail(ar), nid);
              const s4 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), resLen));
              return cons(true, [nid, rk, s4]);
            })()
          );
        })()
    )
  );
}

/** Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law. */
// local
function xanT21cTakedropOne(op: unknown, vId: unknown, kId: unknown, vk: unknown, kk: unknown, st: unknown, expK: unknown): unknown {
  return xanLetOk(
    (fv(xanT21cVecFam(vId, vk, st, expK, op, null)))(),
    (
      (!al_truthy(xanT21cIntKP(kk)))
        ? cons(null, (al_str(op) + " requires int count, got " + al_str(kk)))
        : (() => {
          const fam = al_at(fv, 0n);
          const rk = al_at(fv, 2n);
          const lv = xanT21cVlenOf(al_at(fv, 5n), vId, vk);
          const lid = head(lv);
          const lenRhs = (al_eq(op, sym("vec-take")) ? xanLinVar(kId) : xanLinDiff(lid, kId));
          return xanLetOk(
            (r1(xanVcProveLe(tail(lv), xanLinVarC(kId, -1n), (al_str(op) + " k >= 0"))))(
              r2(xanVcProveLe(r1, xanLinDiff(kId, lid), (al_str(op) + " k <= len"))),
              r3(xanT21cCheckUnparamEmptyRes(op, vk, expK, r2, lenRhs))
            ),
            (() => {
              const ar = xanStApp(r3, (al_str(op) + ":" + al_str(fam)), cons(op, fam), [vId, kId], rk);
              const nid = head(ar);
              const nlr = xanStVlen(tail(ar), nid);
              const s3 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), lenRhs));
              return cons(true, [nid, rk, s3]);
            })()
          );
        })()
    )
  );
}

/** Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1. */
// local
function xanT21cTailOne(vId: unknown, vk: unknown, st: unknown, expK: unknown): unknown {
  return xanLetOk(
    (fv(xanT21cVecFam(vId, vk, st, expK, sym("vec-tail"), null)))(),
    (() => {
      const fam = al_at(fv, 0n);
      const rk = al_at(fv, 2n);
      const lv = xanT21cVlenOf(al_at(fv, 5n), vId, vk);
      const lid = head(lv);
      const resLen = xanLinAdd(xanLinVar(lid), xanLinConst(-1n));
      return xanLetOk(
        (r1(xanVcProveLe(tail(lv), xanLinAdd(xanLinVarC(lid, -1n), xanLinConst(1n)), "vec-tail len >= 1")))(r2(xanT21cCheckUnparamEmptyRes(sym("vec-tail"), vk, expK, r1, resLen))),
        (() => {
          const ar = xanStApp(r2, ("vtail:" + al_str(fam)), cons(sym("vtail"), fam), [vId], rk);
          const nid = head(ar);
          const nlr = xanStVlen(tail(ar), nid);
          const s2 = xanStAddEqInt(tail(nlr), xanLinSub(xanLinVar(head(nlr)), resLen));
          return cons(true, [nid, rk, s2]);
        })()
      );
    })()
  );
}

/** Evaluate one Pillar C vector builtin across all argument branches. */
// local
function xanT21cEvalBrs(op: unknown, brs: unknown, expK: unknown, genv: unknown, acc: unknown): unknown {
  if ((brs === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(brs);
    const ids = al_at(b, 0n);
    const ks = al_at(b, 1n);
    const st = al_at(b, 2n);
    const res = (al_eq(op, sym("vec-append")) ? xanT21cAppendOne(nth(0n, ids), nth(1n, ids), nth(0n, ks), nth(1n, ks), st, expK) : (al_eq(op, sym("vec-push")) ? xanT21cPushOne(nth(0n, ids), nth(1n, ids), nth(0n, ks), nth(1n, ks), st, expK, genv) : (al_eq(op, sym("vec-sub")) ? xanT21cSubOne(nth(0n, ids), nth(1n, ids), nth(2n, ids), nth(0n, ks), nth(1n, ks), nth(2n, ks), st, expK) : ((al_eq(op, sym("vec-take")) || al_eq(op, sym("vec-drop"))) ? xanT21cTakedropOne(op, nth(0n, ids), nth(1n, ids), nth(0n, ks), nth(1n, ks), st, expK) : xanT21cTailOne(nth(0n, ids), nth(0n, ks), st, expK)))));
    if ((head(res) === null)) {
      return res;
    } else {
      return xanT21cEvalBrs(op, tail(brs), expK, genv, cons(tail(res), acc));
    }
  }
}

/** Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail. */
export function xanT21cEvalVecx(hd: unknown, args: unknown, alen: unknown, env: unknown, st: unknown, genv: unknown, expK: unknown): unknown {
  const vecExp = ((pairp(expK) && al_eq(head(expK), sym("vec"))) ? expK : null);
  if (al_eq(hd, sym("vec-append"))) {
    if ((!(alen === 2n))) {
      return cons(null, "vec-append requires 2 args");
    } else {
      return xanLetOk(
        (ar(xanVcEvalArgsTyped(args, [vecExp, vecExp], env, st, genv)))(),
        xanT21cEvalBrs(hd, ar, expK, genv, null)
      );
    }
  } else if (al_eq(hd, sym("vec-push"))) {
    if ((!(alen === 2n))) {
      return cons(null, "vec-push requires 2 args");
    } else {
      const refK = ((vecExp === null) ? null : xanT18RefContainerElemRef(vecExp));
      const elemExp = ((!(refK === null)) ? xanT12RefKBase(refK) : ((!(vecExp === null)) ? tail(vecExp) : null));
      return xanLetOk(
        (ar(xanVcEvalArgsTyped(args, [vecExp, elemExp], env, st, genv)))(),
        xanT21cEvalBrs(hd, ar, expK, genv, null)
      );
    }
  } else if (al_eq(hd, sym("vec-sub"))) {
    if ((!(alen === 3n))) {
      return cons(null, "vec-sub requires 3 args");
    } else {
      return xanLetOk(
        (ar(xanVcEvalArgsTyped(args, [vecExp, sym("int"), sym("int")], env, st, genv)))(),
        xanT21cEvalBrs(hd, ar, expK, genv, null)
      );
    }
  } else if ((al_eq(hd, sym("vec-take")) || al_eq(hd, sym("vec-drop")))) {
    if ((!(alen === 2n))) {
      return cons(null, (al_str(hd) + " requires 2 args"));
    } else {
      return xanLetOk(
        (ar(xanVcEvalArgsTyped(args, [vecExp, sym("int")], env, st, genv)))(),
        xanT21cEvalBrs(hd, ar, expK, genv, null)
      );
    }
  } else if (al_eq(hd, sym("vec-tail"))) {
    if ((!(alen === 1n))) {
      return cons(null, "vec-tail requires 1 arg");
    } else {
      return xanLetOk(
        (ar(xanVcEvalArgsTyped(args, [vecExp], env, st, genv)))(),
        xanT21cEvalBrs(hd, ar, expK, genv, null)
      );
    }
  } else {
    return cons(null, ("Unsupported vector op: " + al_str(hd)));
  }
}

