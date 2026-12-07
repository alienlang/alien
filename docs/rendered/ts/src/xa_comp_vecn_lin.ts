// [Alien pure view (ts) | 81 fns, 0 structs | 0 effectful]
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}

/** Identifies the compound slot; atomic counts and type parameter terms are unchanged. */
export function xaVlinP(x: unknown): unknown {
  return (pairp(x) && al_equal(head(x), "lin"));
}

/** Gives every variable an identity independent of its diagnostic spelling. */
export function xaVlinKey(v: unknown): unknown {
  if (al_truthy(xaVecnLenVarP(v))) {
    const k = xaGtypUvKey(nth(1n, v));
    return ((numberp(k) ? "un:" : "us:") + al_str(k));
  } else if (al_truthy(xaVecnLenRigidP(v))) {
    return ("r:" + xaStdFormatSexp(nth(1n, v)));
  } else {
    return ("s:" + v);
  }
}

/** Expands a valid slot into its constant and coefficient list for bounded arithmetic. */
export function xaVlinParts(x: unknown): unknown {
  if (al_truthy(xaVlinP(x))) {
    return tail(x);
  } else if (al_truthy(xaVecnIntLitP(x))) {
    return [x, null];
  } else if ((stringp(x) || al_truthy(xaVecnLenVarP(x)) || al_truthy(xaVecnLenRigidP(x)))) {
    return [0n, [cons(x, 1n)]];
  } else {
    return null;
  }
}

/** Checks signed bounds without negating an arbitrary input first. */
export function xaVlinInBoundP(x: unknown, lim: unknown): unknown {
  return (al_truthy(xaVecnIntLitP(x)) ? (al_bool((x >= (0n - lim))) && al_bool((x <= lim))) : null);
}

/**
 * Adds signed coefficients by identity and drops zero terms immediately; `vk` is `v`'s identity key, computed once
 * per insertion by the caller rather than on every step of the sorted walk.
 */
export function xaVlinInsert(v: unknown, vk: unknown, c: unknown, ts: unknown, acc: unknown): unknown {
  if (al_equal(c, 0n)) {
    return cons(true, xaAppendFast(reverse(acc), ts));
  } else if ((ts === null)) {
    return cons(true, reverse(cons(cons(v, c), acc)));
  } else {
    const e = head(ts);
    const ek = xaVlinKey(head(e));
    if (al_truthy(xaRecStrLt(vk, ek))) {
      return cons(true, xaAppendFast(reverse(cons(cons(v, c), acc)), ts));
    } else if (al_truthy(xaRecStrLt(ek, vk))) {
      return xaVlinInsert(v, vk, c, tail(ts), cons(e, acc));
    } else {
      const n = (c + tail(e));
      if ((xaVlinInBoundP(n, 1073741824n) === null)) {
        return null;
      } else if (al_equal(n, 0n)) {
        return cons(true, xaAppendFast(reverse(acc), tail(ts)));
      } else {
        return cons(true, xaAppendFast(reverse(cons(cons(v, n), acc)), tail(ts)));
      }
    }
  }
}

/** Merges a bounded list of terms; a tagged result distinguishes cancellation from overflow. */
export function xaVlinInsertAll(xs: unknown, ts: unknown): unknown {
  if ((xs === null)) {
    return cons(true, ts);
  } else {
    const v = head(head(xs));
    const c = tail(head(xs));
    const r = (al_truthy(xaVlinInBoundP(c, 1073741824n)) ? xaVlinInsert(v, xaVlinKey(v), c, ts, null) : null);
    if ((r === null)) {
      return null;
    } else {
      return xaVlinInsertAll(tail(xs), tail(r));
    }
  }
}

/** Checks the canonical coefficient budget after cancellations have been folded. */
export function xaVlinCoeffsInBoundP(ts: unknown, lim: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if (al_truthy(xaVlinInBoundP(tail(head(ts)), lim))) {
    return xaVlinCoeffsInBoundP(tail(ts), lim);
  } else {
    return null;
  }
}

/** Collapses a canonical coefficient list to an atomic slot whenever possible. */
export function xaVlinCollapse(c: unknown, ts: unknown): unknown {
  if ((ts === null)) {
    return c;
  } else if ((al_equal(c, 0n) && (tail(ts) === null) && al_equal(tail(head(ts)), 1n))) {
    return head(head(ts));
  } else {
    return ["lin", c, ts];
  }
}

/** Canonicalizes a sum, widening rather than returning an over-budget inferred slot. */
export function xaVlinPack(c: unknown, terms: unknown): unknown {
  if ((al_truthy(xaVlinInBoundP(c, 1048576n)) && (xaListLen(terms) <= 16n))) {
    const r = xaVlinInsertAll(terms, null);
    if ((al_truthy(r) && al_truthy(xaVlinCoeffsInBoundP(tail(r), 1048576n)))) {
      return xaVlinCollapse(c, tail(r));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scales already bounded work terms; no unchecked wide multiplication can reach the compiler. */
export function xaVlinScaleTerms(ts: unknown, k: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return cons(true, reverse(acc));
  } else {
    const n = (k * tail(head(ts)));
    if (al_truthy(xaVlinInBoundP(n, 1073741824n))) {
      return xaVlinScaleTerms(tail(ts), k, (al_equal(n, 0n) ? acc : cons(cons(head(head(ts)), n), acc)));
    } else {
      return null;
    }
  }
}

/** Combines work forms before imposing the final canonical scale limit. */
export function xaVlinWorkAdd(a: unknown, b: unknown): unknown {
  if ((al_truthy(a) && al_truthy(b))) {
    const c = (head(a) + head(b));
    const r = xaVlinInsertAll(nth(1n, b), nth(1n, a));
    if ((al_truthy(r) && al_truthy(xaVlinInBoundP(c, 1073741824n)) && (xaListLen(tail(r)) <= 16n))) {
      return [c, tail(r)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scales a work form within the intermediate limit, not the final declaration limit. */
export function xaVlinWorkScale(a: unknown, k: unknown): unknown {
  if ((al_truthy(a) && al_truthy(xaVlinInBoundP(k, 1073741824n)))) {
    const c = (head(a) * k);
    const r = xaVlinScaleTerms(nth(1n, a), k, null);
    if ((al_truthy(r) && al_truthy(xaVlinInBoundP(c, 1073741824n)))) {
      return [c, tail(r)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Reifies a work result only when it is small enough to remain a static slot. */
export function xaVlinWorkSlot(w: unknown): unknown {
  if ((al_truthy(w) &&
    al_truthy(xaVlinInBoundP(head(w), 1048576n)) &&
    al_truthy(xaVlinCoeffsInBoundP(nth(1n, w), 1048576n)))) {
    return xaVlinCollapse(head(w), nth(1n, w));
  } else {
    return null;
  }
}

/** Computes a bounded affine sum for length inference. */
export function xaVlinAdd(a: unknown, b: unknown): unknown {
  return xaVlinWorkSlot(xaVlinWorkAdd(xaVlinParts(a), xaVlinParts(b)));
}

/** Computes a bounded affine difference for inference and entailment. */
export function xaVlinSub(a: unknown, b: unknown): unknown {
  return xaVlinWorkSlot(xaVlinWorkAdd(xaVlinParts(a), xaVlinWorkScale(xaVlinParts(b), -1n)));
}

/** Computes a bounded affine multiple for length inference. */
export function xaVlinScale(a: unknown, k: unknown): unknown {
  return xaVlinWorkSlot(xaVlinWorkScale(xaVlinParts(a), k));
}

/** C7 keeps budget failures identical across the parser and canonicalizer. */
export function xaVlinBudgetError(expr: unknown): unknown {
  throw new Error(("Type error: length " + (xaStdFormatSexp(expr) + " exceeds the length budget")));
}

/** Names a negative literal or folded constant in a C1 diagnostic. */
export function xaVlinNegativeError(n: unknown): unknown {
  throw new Error(("Type error: length " + (al_str(n) + " is negative")));
}

/** Scans operand nodes and source variable names, even variables that later cancel. */
export function xaVlinScan(pending: unknown, count: unknown, names: unknown, expr: unknown, signed: unknown): unknown {
  if ((pending === null)) {
    const ks = xaAvlKeysStk([names], null);
    if ((xaListLen(ks) > 8n)) {
      return xaVlinBudgetError(expr);
    } else {
      return ks;
    }
  } else if (((count >= 32n) || (tail(head(pending)) > 8n))) {
    return xaVlinBudgetError(expr);
  } else {
    const node = head(head(pending));
    const depth = tail(head(pending));
    const r = tail(pending);
    const nm = xaVecnLenSymName(node);
    if ((pairp(node) && al_truthy(xaProperListP(node)))) {
      return xaVlinScan(xaVlinPushNodes(tail(node), (depth + 1n), r), (count + 1n), names, expr, signed);
    } else if ((al_truthy(xaVecnIntLitP(node)) && (!al_truthy(signed)) && (node < 0n))) {
      return xaVlinNegativeError(node);
    } else {
      return xaVlinScan(r, (count + 1n), (al_truthy(nm) ? xaAvlPut(nm, true, names) : names), expr, signed);
    }
  }
}

/** Adds the operands of one application to the bounded parser worklist. */
export function xaVlinPushNodes(xs: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaVlinPushNodes(tail(xs), depth, cons(cons(head(xs), depth), acc));
  }
}

/** Normalizes a subexpression while preserving the larger intermediate limit. */
export function xaVlinParseWork(x: unknown, expr: unknown, signed: unknown): unknown {
  const nm = xaVecnLenSymName(x);
  if (al_truthy(xaVlinInBoundP(x, 1048576n))) {
    return [x, null];
  } else if (al_truthy(xaVecnIntLitP(x))) {
    return xaVlinBudgetError(expr);
  } else if (al_truthy(nm)) {
    return [0n, [cons(nm, 1n)]];
  } else if ((pairp(x) && al_truthy(xaProperListP(x)))) {
    return xaVlinParseOp(x, expr, signed);
  } else {
    throw new Error(("Type error: " + (xaStdFormatSexp(x) + " is not a length operator; lengths use +, - and * by an integer literal")));
  }
}

/** Reduces a variadic sum after syntactic arity has been checked. */
export function xaVlinParseSum(xs: unknown, w: unknown, expr: unknown, signed: unknown): unknown {
  if (((xs === null) || (w === null))) {
    return w;
  } else {
    return xaVlinParseSum(tail(xs), xaVlinWorkAdd(w, xaVlinParseWork(head(xs), expr, signed)), expr, signed);
  }
}

/** Enforces the only three operations permitted in a vector length expression. */
export function xaVlinParseOp(x: unknown, expr: unknown, signed: unknown): unknown {
  const op = al_str(head(x));
  const xs = tail(x);
  const n = xaListLen(xs);
  if (al_equal(op, "+")) {
    if (((n >= 2n) && (n <= 8n))) {
      return xaVlinParseSum(xs, [0n, null], expr, signed);
    } else {
      return xaVlinBudgetError(expr);
    }
  } else if (al_equal(op, "-")) {
    if (al_equal(n, 2n)) {
      return xaVlinWorkAdd(xaVlinParseWork(head(xs), expr, signed), xaVlinWorkScale(xaVlinParseWork(nth(1n, xs), expr, signed), -1n));
    } else {
      return xaVlinBudgetError(expr);
    }
  } else if (al_equal(op, "*")) {
    if ((!(al_equal(n, 2n)))) {
      return xaVlinBudgetError(expr);
    } else if (al_truthy(xaVlinInBoundP(head(xs), 1048576n))) {
      return xaVlinWorkScale(xaVlinParseWork(nth(1n, xs), expr, signed), head(xs));
    } else if (al_truthy(xaVlinInBoundP(nth(1n, xs), 1048576n))) {
      return xaVlinWorkScale(xaVlinParseWork(head(xs), expr, signed), nth(1n, xs));
    } else if ((al_truthy(xaVecnIntLitP(head(xs))) || al_truthy(xaVecnIntLitP(nth(1n, xs))))) {
      return xaVlinBudgetError(expr);
    } else {
      throw new Error(("Type error: nonlinear length " + (xaStdFormatSexp(x) + ": a length may multiply a variable only by a non-negative integer literal")));
    }
  } else {
    throw new Error(("Type error: " + (op + " is not a length operator; lengths use +, - and * by an integer literal")));
  }
}

/** Parses a declaration and retains its original variables for declaration and role checks. */
export function xaVlinParseData(expr: unknown, signed: unknown): unknown {
  const names = xaVlinScan([cons(expr, 1n)], 0n, null, expr, signed);
  const slot = xaVlinWorkSlot(xaVlinParseWork(expr, expr, signed));
  if ((slot === null)) {
    return xaVlinBudgetError(expr);
  } else if (((!al_truthy(signed)) && numberp(slot) && (slot < 0n))) {
    return xaVlinNegativeError(slot);
  } else {
    return [slot, names];
  }
}

/** Normalizes a surface length with the declaration grammar and work budget. */
export function xaVlinParse(expr: unknown): unknown {
  return head(xaVlinParseData(expr, null));
}

/** Prints the stable name of a term; flexible ids without a source name stay anonymous. */
export function xaVlinName(v: unknown): unknown {
  if (stringp(v)) {
    return v;
  } else if ((al_truthy(xaVecnLenRigidP(v)) && stringp(nth(1n, v)))) {
    return nth(1n, v);
  } else {
    return "_";
  }
}

/** Builds a sum of at most eight operands per node via right-associated chunks of seven. */
export function xaVlinSumTail(xs: unknown, n: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(n, 0n)) {
    return reverse(cons(xaVlinSumTree(xs), acc));
  } else {
    return xaVlinSumTail(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Gives zero and singleton sums their atomic spelling. */
export function xaVlinSumTree(xs: unknown): unknown {
  if ((xs === null)) {
    return 0n;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else if ((xaListLen(xs) <= 8n)) {
    return cons(sym("+"), xs);
  } else {
    return cons(sym("+"), xaVlinSumTail(xs, 7n, null));
  }
}

/** Generates one of the signed, positive or negated-negative term lists. */
export function xaVlinPrintTerms(ts: unknown, sign: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else {
    const it = head(ts);
    const c = tail(it);
    const v = stringToSymbol(xaVlinName(head(it)));
    const k = (al_equal(sign, -1n) ? (0n - c) : c);
    return xaVlinPrintTerms(tail(ts), sign, ((al_equal(sign, 0n) || (k > 0n)) ? cons((al_equal(k, 1n) ? v : [sym("*"), k, v]), acc) : acc));
  }
}

/** Separates negative terms so all surface literals and multipliers stay non-negative. */
export function xaVlinUserTree(x: unknown): unknown {
  const w = xaVlinParts(x);
  const c = head(w);
  const ts = nth(1n, w);
  const ps = xaVlinPrintTerms(ts, 1n, ((c > 0n) ? [c] : null));
  const ns = xaVlinPrintTerms(ts, -1n, ((c < 0n) ? [(0n - c)] : null));
  if ((ns === null)) {
    return xaVlinSumTree(ps);
  } else {
    return [sym("-"), xaVlinSumTree(ps), xaVlinSumTree(ns)];
  }
}

/** Produces parser-valid diagnostic and XIF text without exposing the descriptor format. */
export function xaVlinFmtUser(x: unknown): unknown {
  return xaStdFormatSexp(xaVlinUserTree(x));
}

/** Encodes a canonical slot using the uppercase prefix unreachable by lowercase names. */
export function xaVlinDescSuffix(x: unknown): unknown {
  const c = nth(1n, x);
  const ts = nth(2n, x);
  const xs = xaVlinPrintTerms(ts, 0n, (al_equal(c, 0n) ? null : [c]));
  return ("#L:" + xaStdFormatSexp(xaVlinSumTree(xs)));
}

/** Detects the compound encoding without confusing it with a bar-quoted length name. */
export function xaVlinDescSuffixP(s: unknown): unknown {
  return (stringp(s) ? ((al_len(s) >= 3n) ? stringEqAt(s, 0n, "#L:") : null) : null);
}

/** Reads only a compound descriptor's suffix, never source text supplied by a user. */
export function xaVlinDescParse(s: unknown): unknown {
  if (al_truthy(xaVlinDescSuffixP(s))) {
    return head(xaVlinParseData(head(xaStdParseLisp(al_sub(s, 3n, al_len(s)))), true));
  } else {
    return null;
  }
}

/** Recognizes a sum whose constant and every coefficient are non-negative. */
export function xaVlinWorkNonnegP(w: unknown): unknown {
  return (al_truthy(w) ? ((head(w) >= 0n) ? xaVlinTermsNonnegP(nth(1n, w)) : null) : null);
}

/** Tests positivity over length variables, all of which denote non-negative integers. */
export function xaVlinTermsNonnegP(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if ((tail(head(ts)) > 0n)) {
    return xaVlinTermsNonnegP(tail(ts));
  } else {
    return null;
  }
}

/** Tests a length for non-negativity without any other signature hypothesis. */
export function xaVlinNonnegSynP(x: unknown): unknown {
  return xaVlinWorkNonnegP(xaVlinParts(x));
}

/** Uses one signature fact at a time, avoiding optimistic combinations of inequalities. */
export function xaVlinNonnegFacts(w: unknown, fs: unknown): unknown {
  if ((fs === null)) {
    return null;
  } else if (al_truthy(xaVlinWorkNonnegP(xaVlinWorkAdd(w, xaVlinWorkScale(xaVlinParts(head(fs)), -1n))))) {
    return true;
  } else {
    return xaVlinNonnegFacts(w, tail(fs));
  }
}

/** Entails non-negativity from the orthant or one already established signature fact. */
export function xaVlinNonnegP(x: unknown, facts: unknown): unknown {
  const w = xaVlinParts(x);
  return al_or(xaVlinWorkNonnegP(w), () => xaVlinNonnegFacts(w, facts));
}

/** Rejects a compound length anywhere inside a record field before record metadata is normalized. */
export function xaVlinCheckRecordFields(pending: unknown): unknown {
  if ((pending === null)) {
    return true;
  } else {
    const x = head(pending);
    const r = tail(pending);
    const p = xaVecnParse(x);
    if ((al_truthy(p) && pairp(nth(2n, p)))) {
      throw new Error(("Type error: record field length " + (xaStdFormatSexp(nth(2n, p)) + " must be a length variable or a literal")));
    } else if (pairp(x)) {
      return xaVlinCheckRecordFields(cons(head(x), cons(tail(x), r)));
    } else {
      return xaVlinCheckRecordFields(r);
    }
  }
}

/** Validates every source variable, including one cancelled by canonicalization. */
export function xaVlinCheckNames(ns: unknown, typ: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if (al_truthy(xaVecnLenDeclaredP(head(ns), stbl, isstypes, tpset, allow_alltp))) {
    return xaVlinCheckNames(tail(ns), typ, stbl, isstypes, tpset, allow_alltp);
  } else {
    throw new Error(("Type error: undeclared length parameter " + (head(ns) + (" in " + xaStdFormatSexp(typ)))));
  }
}

/** Encodes the normalized surface length with the old encodings for atomic results. */
export function xaVlinNormLen(expr: unknown, typ: unknown, stbl: unknown, isstypes: unknown, tpset: unknown, allow_alltp: unknown): unknown {
  const parsed = xaVlinParseData(expr, null);
  const x = head(parsed);
  const _ = xaVlinCheckNames(nth(1n, parsed), typ, stbl, isstypes, tpset, allow_alltp);
  if (al_truthy(xaVlinP(x))) {
    return xaVlinDescSuffix(x);
  } else if (stringp(x)) {
    return xaVecnSymSuffix(x);
  } else {
    return x;
  }
}

/** Pushes all names of a compound length into the existing type-parameter role scan. */
export function xaVlinRoleItems(names: unknown, rem: unknown): unknown {
  if ((names === null)) {
    return rem;
  } else {
    return xaVlinRoleItems(tail(names), cons(cons(stringToSymbol(head(names)), true), rem));
  }
}

/** Converts a canonical surface name to the enclosing unifier's rigid or flexible identity. */
export function xaVlinRawName(nm: unknown, rawt: unknown, tmap: unknown, st0: unknown): unknown {
  const hit = xaAvlGet(nm, tmap);
  if (al_truthy(hit)) {
    return tail(hit);
  } else if (al_truthy(xaSbHasP(nm, xaSbGetVal(" ?all_tparams", st0)))) {
    return ["tp", nm];
  } else {
    throw new Error(("Type error: undeclared length parameter " + (nm + (" in " + xaStdFormatSexp(rawt)))));
  }
}

/** Maps each declared coefficient onto a unifier term before sorting by identity again. */
export function xaVlinRawTerms(ts: unknown, rawt: unknown, tmap: unknown, st0: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return acc;
  } else {
    const it = head(ts);
    return xaVlinRawTerms(tail(ts), rawt, tmap, st0, cons(cons(xaVlinRawName(head(it), rawt, tmap, st0), tail(it)), acc));
  }
}

/** Normalizes a raw length in the generic checker and looks up all its source names. */
export function xaVlinRawLen(expr: unknown, rawt: unknown, tmap: unknown, st0: unknown): unknown {
  const parsed = xaVlinParseData(expr, null);
  const x = head(parsed);
  if (al_truthy(xaVlinP(x))) {
    return xaVlinPack(nth(1n, x), xaVlinRawTerms(nth(2n, x), rawt, tmap, st0, null));
  } else if (stringp(x)) {
    return xaVlinRawName(x, rawt, tmap, st0);
  } else {
    return x;
  }
}

/** Recovers a compound slot from a normalized vector kind, looking through nullability. */
export function xaVlinPtypeLin(pt: unknown): unknown {
  return xaVlinDescParse(xaVecnDescSuffix((al_truthy(xaVecnPtypeOptP(pt)) ? al_sub(pt, 4n, al_len(pt)) : pt)));
}

/** Recognizes normalized unions, including nullable unions represented as a pair. */
export function xaVlinPtypeUnionP(pt: unknown): unknown {
  return al_or(xaAirLTyOrP(pt), () => xaAirLTyOptP(pt));
}

/** Collects normalized compound members from a type with runtime union dispatch. */
export function xaVlinUnionSlots(members: unknown, acc: unknown): unknown {
  if ((members === null)) {
    return reverse(acc);
  } else {
    const x = xaVlinPtypeLin(head(members));
    return xaVlinUnionSlots(tail(members), (al_truthy(x) ? cons(x, acc) : acc));
  }
}

/** Lists all vector lengths directly guarded by a normalized parameter or return type. */
export function xaVlinPtypeSlots(pt: unknown): unknown {
  const x = xaVlinPtypeLin(pt);
  if (al_truthy(x)) {
    return [x];
  } else if (al_truthy(xaVlinPtypeUnionP(pt))) {
    return xaVlinUnionSlots(tail(xaAirLTyFlatten(pt)), null);
  } else {
    return null;
  }
}

/** Marks union occurrences as conditional so they cannot anchor an unrelated comparison. */
export function xaVlinUnionOccs(slots: unknown, p: unknown, acc: unknown): unknown {
  if ((slots === null)) {
    return acc;
  } else {
    return xaVlinUnionOccs(tail(slots), p, cons([p, head(slots), true, sym("union")], acc));
  }
}

/** Validates all variables before dead function elimination, with the declared type in diagnostics. */
export function xaVlinChkAnchored(slots: unknown, tbl: unknown, raw: unknown): unknown {
  if ((slots === null)) {
    return true;
  } else {
    const _ = xaVlinChkAnchorNames(nth(2n, head(slots)), tbl, raw);
    return xaVlinChkAnchored(tail(slots), tbl, raw);
  }
}

/** Verifies each variable in one signature length has a guaranteed-present anchor. */
export function xaVlinChkAnchorNames(terms: unknown, tbl: unknown, raw: unknown): unknown {
  if ((terms === null)) {
    return true;
  } else {
    const v = head(head(terms));
    if (al_truthy(xaAvlGet(v, tbl))) {
      return xaVlinChkAnchorNames(tail(terms), tbl, raw);
    } else {
      throw new Error(("Type error: length parameter " + (v + (" in " + (xaStdFormatSexp(raw) + (" has no guaranteed-present anchor; give some non-nullable parameter the length " + v))))));
    }
  }
}

/** Walks the parameter list with raw syntax for any missing-anchor diagnostic. */
export function xaVlinChkParamAnchors(pts: unknown, rawpts: unknown, tbl: unknown): unknown {
  if ((pts === null)) {
    return true;
  } else {
    const _ = xaVlinChkAnchored(xaVlinPtypeSlots(head(pts)), tbl, (al_truthy(rawpts) ? head(rawpts) : head(pts)));
    return xaVlinChkParamAnchors(tail(pts), (al_truthy(rawpts) ? tail(rawpts) : null), tbl);
  }
}

/** Checks the complete declared signature even if a private function is never called. */
export function xaVlinCheckSignature(params: unknown, pts: unknown, rtype: unknown, rawpts: unknown, rawret: unknown): unknown {
  const rl = xaVlinPtypeSlots(rtype);
  if ((al_truthy(rl) || al_truthy(xaVlinParamsP(pts)))) {
    const rp = xaAirLCmodRevParamTypes(params, pts, null, null);
    const tbl = xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(head(rp), tail(rp), null));
    const _ = xaVlinChkParamAnchors(pts, rawpts, tbl);
    const rn = xaVecnPtypeSym(rtype);
    if (al_truthy(rn)) {
      return xaVlinChkAnchorNames([cons(rn, 1n)], tbl, rawret);
    } else {
      return xaVlinChkAnchored(rl, tbl, rawret);
    }
  } else {
    return true;
  }
}

/** Distinguishes direct record fields from nested reads that cannot introduce an anchor. */
export function xaVlinDirectP(exp: unknown, param: unknown): unknown {
  return (
    al_equal(exp, param) ||
    (pairp(exp) && (al_eq(head(exp), sym("__xa_b_map-get")) && al_equal(nth(1n, exp), param)))
  );
}

/** Collects the leftmost guaranteed atomic anchor for each name. */
export function xaVlinAtomicAnchors(occs: unknown, p: unknown, tbl: unknown): unknown {
  if ((occs === null)) {
    return tbl;
  } else {
    const o = head(occs);
    const v = nth(1n, o);
    const e = nth(0n, o);
    return xaVlinAtomicAnchors(tail(occs), p, (
      (stringp(v) &&
        (nth(2n, o) === null) &&
        al_truthy(xaVlinDirectP(e, p)) &&
        (xaAvlGet(v, tbl) === null))
        ? xaAvlPut(v, [[sym("__xa_b_len"), e], null, null], tbl)
        : tbl
    ));
  }
}

/** Counts occurrences in the other parameters, excluding the potential self-anchor. */
export function xaVlinMentionedP(v: unknown, occs: unknown): unknown {
  if ((occs === null)) {
    return null;
  } else {
    const x = nth(1n, head(occs));
    return (
      al_equal(v, x)
        ? true
        : al_or(
          (al_truthy(xaVlinP(x)) ? assoc(v, nth(2n, x)) : null),
          () => xaVlinMentionedP(v, tail(occs))
        )
    );
  }
}

/** Installs a self-anchor only for a sole positive multiple of a single name. */
export function xaVlinSelfAnchor(o: unknown, os: unknown, tbl: unknown): unknown {
  const x = nth(1n, o);
  const ts = (al_truthy(xaVlinP(x)) ? nth(2n, x) : null);
  if ((pairp(ts) &&
    (tail(ts) === null) &&
    (nth(2n, o) === null) &&
    (tail(head(ts)) > 0n) &&
    (xaAvlGet(head(head(ts)), tbl) === null) &&
    (xaVlinMentionedP(head(head(ts)), os) === null))) {
    const v = head(head(ts));
    const k = tail(head(ts));
    const c = nth(1n, x);
    const p = nth(0n, o);
    const n = [sym("__xa_b_len"), p];
    const d = [sym("__xa_b_fx-"), n, c];
    const g = [sym("__xa_b_fx>="), n, c];
    const test = (al_equal(k, 1n) ? g : [sym("and"), g, [sym("__xa_b_fx="), [sym("__xa_b_fxmod"), d, k], 0n]]);
    const value = (al_equal(k, 1n) ? d : [sym("__xa_b_fx/"), d, k]);
    return xaAvlPut(v, [value, p, test], tbl);
  } else {
    return tbl;
  }
}

/** Scans the full signature for required atomic anchors before considering self-anchors. */
export function xaVlinAnchorAtoms(params: unknown, pts: unknown, tbl: unknown): unknown {
  if (((params === null) || (pts === null))) {
    return tbl;
  } else {
    return xaVlinAnchorAtoms(tail(params), tail(pts), xaVlinAtomicAnchors(xaVecnOccsOf(head(params), head(pts)), head(params), tbl));
  }
}

/** Looks for self-anchors in source order and excludes every other signature occurrence. */
export function xaVlinAnchorSelves(os: unknown, before: unknown, tbl: unknown): unknown {
  if ((os === null)) {
    return tbl;
  } else {
    const o = head(os);
    const tbl1 = (
      al_truthy(xaVlinP(nth(1n, o)))
        ? xaVlinSelfAnchor(o, xaAppendFast(before, tail(os)), tbl)
        : tbl
    );
    return xaVlinAnchorSelves(tail(os), cons(o, before), tbl1);
  }
}

/** Maps each established length name to (value, self-anchor parameter, prerequisite guard). */
export function xaVlinAnchorMap(params: unknown, pts: unknown, os: unknown): unknown {
  return xaVlinAnchorSelves(os, null, xaVlinAnchorAtoms(params, pts, null));
}

/** Reports C3 rather than letting any nullable or missing parameter fabricate a length. */
export function xaVlinAnchorValue(v: unknown, tbl: unknown, x: unknown): unknown {
  const entry = xaAvlGet(v, tbl);
  if (al_truthy(entry)) {
    return nth(1n, entry);
  } else {
    throw new Error(("Type error: length parameter " + (v + (" in " + (xaVlinFmtUser(x) + (" has no guaranteed-present anchor; give some non-nullable parameter the length " + v))))));
  }
}

/** Expands each product with exact integer arithmetic, never wrapping fixnum multiplication. */
export function xaVlinGuardTerms(ts: unknown, tbl: unknown, x: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else {
    const it = head(ts);
    const v = xaVlinAnchorValue(head(it), tbl, x);
    const k = tail(it);
    return xaVlinGuardTerms(tail(ts), tbl, x, cons((al_equal(k, 1n) ? v : [sym("__xa_b_*"), k, v]), acc));
  }
}

/** Builds binary exact addition so the lowering can recognize every runtime relation. */
export function xaVlinGuardSum(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaVlinGuardSum(tail(xs), (al_equal(acc, 0n) ? head(xs) : [sym("__xa_b_+"), acc, head(xs)]));
  }
}

/** Substitutes the established anchors into a canonical runtime length relation. */
export function xaVlinGuardExpr(x: unknown, tbl: unknown): unknown {
  const w = xaVlinParts(x);
  return xaVlinGuardSum(xaVlinGuardTerms(nth(1n, w), tbl, x, null), head(w));
}

/** Finds the prerequisite of a self-anchor, if this occurrence introduced one. */
export function xaVlinSelfGuard(o: unknown, tbl: unknown): unknown {
  const x = nth(1n, o);
  const ts = (al_truthy(xaVlinP(x)) ? nth(2n, x) : null);
  const ent = ((al_truthy(ts) && (tail(ts) === null)) ? xaAvlGet(head(head(ts)), tbl) : null);
  if ((al_truthy(ent) && al_equal(nth(2n, ent), nth(0n, o)))) {
    return nth(3n, ent);
  } else {
    return null;
  }
}

/** Keeps bounds comparisons behind their vector kind and any nullable presence check. */
export function xaVlinParamRelation(o: unknown, tbl: unknown): unknown {
  const p = nth(0n, o);
  const x = nth(1n, o);
  const e = xaVlinGuardExpr(x, tbl);
  const eqg = [sym("__xa_b_="), [sym("__xa_b_len"), p], e];
  const g = (al_truthy(nth(2n, o)) ? [sym("or"), [sym("__xa_b_null"), p], eqg] : eqg);
  if (al_truthy(xaVlinNonnegSynP(x))) {
    return g;
  } else {
    return [sym("and"), [sym("__xa_b_>="), e, 0n], g];
  }
}

/** Adds return-only non-negativity after validating that all its variables are anchored. */
export function xaVlinReturnPre(x: unknown, tbl: unknown): unknown {
  if ((x === null)) {
    return null;
  } else {
    const e = xaVlinGuardExpr(x, tbl);
    if (al_truthy(xaVlinNonnegSynP(x))) {
      return null;
    } else {
      return [sym("__xa_b_>="), e, 0n];
    }
  }
}

/** Accumulates the two phases separately so source parameter order cannot affect anchors. */
export function xaVlinParamGuards(os: unknown, tbl: unknown, as: unknown, rs: unknown): unknown {
  if ((os === null)) {
    return cons(reverse(as), reverse(rs));
  } else {
    const o = head(os);
    const x = nth(1n, o);
    const s = xaVlinSelfGuard(o, tbl);
    if (al_truthy(s)) {
      return xaVlinParamGuards(tail(os), tbl, cons(s, as), rs);
    } else if (al_eq(xaNthSafe(3n, o), sym("union"))) {
      return xaVlinParamGuards(tail(os), tbl, as, rs);
    } else if (al_truthy(xaVlinP(x))) {
      return xaVlinParamGuards(tail(os), tbl, as, cons(xaVlinParamRelation(o, tbl), rs));
    } else {
      return xaVlinParamGuards(tail(os), tbl, as, rs);
    }
  }
}

/** Wraps a phase's checks around the body without evaluating it on failure. */
export function xaVlinWrapCheck(gs: unknown, body: unknown): unknown {
  const g = xaVecnConjList(gs);
  if ((g === null)) {
    return body;
  } else {
    return [[sym("if"), g, xaAirLCmodBodyExpr(body), [sym("__xa_b_error"), "Runtime type error\n"]]];
  }
}

/** Tests whether any normalized parameter type carries a compound length. */
export function xaVlinParamsP(pts: unknown): unknown {
  return (al_truthy(pts) ? al_or(xaVlinPtypeSlots(head(pts)), () => xaVlinParamsP(tail(pts))) : null);
}

/** Guards a union alternative's kind before reading a vector length for that alternative. */
export function xaVlinUnionGuards(p: unknown, ms: unknown, tbl: unknown, captures: unknown, cmod: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const m = head(ms);
    const x = xaVlinPtypeLin(m);
    const g = xaAirLCmodMemberGuardExpr(p, m, cmod);
    if ((g === null)) {
      return [true];
    } else {
      const e = ((x === null) ? null : (al_truthy(captures) ? tail(xaAvlGet(xaVlinDescSuffix(x), captures)) : xaVlinGuardExpr(x, tbl)));
      const h = ((e === null) ? g : [sym("and"), g, [sym("__xa_b_="), [sym("__xa_b_len"), p], e]]);
      return xaVlinUnionGuards(p, tail(ms), tbl, captures, cmod, cons(h, acc));
    }
  }
}

/** Retains nullable short-circuiting and the normal union member order. */
export function xaVlinUnionGuard(p: unknown, pt: unknown, tbl: unknown, captures: unknown, cmod: unknown): unknown {
  const fl = xaAirLTyFlatten(pt);
  const gs = xaVlinUnionGuards(p, tail(fl), tbl, captures, cmod, null);
  return cons(sym("or"), (al_truthy(head(fl)) ? cons([sym("__xa_b_null"), p], gs) : gs));
}

/** Builds the entry checks for compound lengths nested in guarded union alternatives. */
export function xaVlinUnionParamGuards(ps: unknown, pts: unknown, tbl: unknown, cmod: unknown, acc: unknown): unknown {
  if (((ps === null) || (pts === null))) {
    return reverse(acc);
  } else {
    const pt = head(pts);
    const xs = (al_truthy(xaVlinPtypeUnionP(pt)) ? xaVlinPtypeSlots(pt) : null);
    return xaVlinUnionParamGuards(tail(ps), tail(pts), tbl, cmod, (
      al_truthy(xs)
        ? cons(
          xaVlinUnionGuard(head(ps), pt, tbl, null, cmod),
          xaAppendFast(reverse(xaVlinReturnPres(xs, tbl, null)), acc)
        )
        : acc
    ));
  }
}

/** Builds a non-negative precondition for each required return length. */
export function xaVlinReturnPres(xs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const g = xaVlinReturnPre(head(xs), tbl);
    return xaVlinReturnPres(tail(xs), tbl, (al_truthy(g) ? cons(g, acc) : acc));
  }
}

/** Wraps a whole mixed signature in kind, anchor and relational checks, in that order. */
export function xaVlinWrapParamGuards(rparams: unknown, rptypes: unknown, body: unknown, cmod: unknown, rtype: unknown): unknown {
  const rl = xaVlinPtypeSlots(rtype);
  if ((!(al_truthy(rl) || al_truthy(xaVlinParamsP(rptypes))))) {
    return xaAirLCmodWrapParamGuardsRev(rparams, rptypes, body, cmod);
  } else {
    const ps = reverse(rparams);
    const pts = reverse(rptypes);
    const os = xaVecnPrefixOccs(rparams, rptypes, null);
    const tbl = xaVlinAnchorMap(ps, pts, os);
    const phases = xaVlinParamGuards(os, tbl, null, null);
    const unions = xaVlinUnionParamGuards(ps, pts, tbl, cmod, null);
    const relations = xaAppendFast(tail(phases), xaAppendFast(unions, xaVlinReturnPres(rl, tbl, null)));
    return xaAirLCmodWrapParamGuardsRev(
      rparams,
      rptypes,
      xaVlinWrapCheck(head(phases), xaVlinWrapCheck(relations, body)),
      cmod
    );
  }
}

/** Snapshots the expected lengths once before any union-returning body can rebind its arguments. */
export function xaVlinUnionCaptures(xs: unknown, tbl: unknown, gid: unknown, bindings: unknown, captures: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(bindings), captures);
  } else {
    const x = head(xs);
    const key = xaVlinDescSuffix(x);
    const sym_2 = stringToSymbol(("__xa_vlin_expected_" + al_str(gid)));
    return xaVlinUnionCaptures(tail(xs), tbl, (gid + 1n), cons([sym_2, xaVlinGuardExpr(x, tbl)], bindings), xaAvlPut(key, sym_2, captures));
  }
}

/** Enforces a compound length on the chosen return alternative, keeping the value single-evaluated. */
export function xaVlinWrapRetUnion(body: unknown, rtype: unknown, params: unknown, pts: unknown, cmod: unknown): unknown {
  const xs = (al_truthy(xaVlinPtypeUnionP(rtype)) ? xaVlinPtypeSlots(rtype) : null);
  if ((xs === null)) {
    return body;
  } else {
    const rp = xaAirLCmodRevParamTypes(params, pts, null, null);
    const tbl = xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(head(rp), tail(rp), null));
    const lns = xaVlinUnionCaptures(xs, tbl, 0n, null, null);
    const guard = xaVlinUnionGuard(sym("__air_ret"), rtype, tbl, tail(lns), cmod);
    return [
      [
        sym("let"),
        head(lns),
        [
          sym("let"),
          [[sym("__air_ret"), xaAirLCmodBodyExpr(body)]],
          [sym("if"), guard, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
        ]
      ]
    ];
  }
}

/** Finds the expected return length even when its atomic name was introduced by a self-anchor. */
export function xaVlinRetExpected(rtype: unknown, params: unknown, pts: unknown): unknown {
  const rl = xaVlinPtypeLin(rtype);
  const rn = xaVecnPtypeSym(rtype);
  if ((al_truthy(rl) || (al_truthy(rn) && al_truthy(xaVlinParamsP(pts))))) {
    const rp = xaAirLCmodRevParamTypes(params, pts, null, null);
    const tbl = xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(head(rp), tail(rp), null));
    const ent = (al_truthy(rn) ? xaAvlGet(rn, tbl) : null);
    if (al_truthy(rl)) {
      return xaVlinGuardExpr(rl, tbl);
    } else if (al_truthy(ent)) {
      return nth(1n, ent);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Captures the expected return length before the body could rebind an input parameter. */
export function xaVlinWrapRetExpected(body: unknown, rtype: unknown, expected: unknown): unknown {
  const pt = (al_truthy(xaVecnPtypeOptP(rtype)) ? al_sub(rtype, 4n, al_len(rtype)) : rtype);
  const kind = xaTypVecnKind(pt);
  const kguard = (
    al_equal(kind, "vec")
      ? [sym("__xa_plain_vec_p"), sym("__air_ret")]
      : [stringToSymbol(("__xa_b_" + (kind + "p"))), sym("__air_ret")]
  );
  const g0 = [
    sym("and"),
    kguard,
    [sym("__xa_b_="), [sym("__xa_b_len"), sym("__air_ret")], sym("__xa_vlin_expected")]
  ];
  const g = (
    al_truthy(xaVecnPtypeOptP(rtype))
      ? [sym("or"), [sym("__xa_b_null"), sym("__air_ret")], g0]
      : g0
  );
  return [
    [
      sym("let"),
      [[sym("__xa_vlin_expected"), expected]],
      [
        sym("let"),
        [[sym("__air_ret"), xaAirLCmodBodyExpr(body)]],
        [sym("if"), g, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
      ]
    ]
  ];
}

