// [Alien pure view (ts) | 98 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}

/** Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide. */
export function xaO2SraUsedLoop(stk: unknown, acc: unknown): unknown {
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
export function xaO2SraUsedInit(exprs: unknown, bnds: unknown, kept: unknown): unknown {
  return xaO2SraUsedLoop([exprs, bnds, kept], null);
}

/** Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals. */
export function xaO2SraFreshSym(ctr: unknown, used: unknown, eshad: unknown, funs: unknown, globs: unknown): unknown {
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
export function xaO2SraMkSyms(elems: unknown, ctr: unknown, used: unknown, eshad: unknown, funs: unknown, globs: unknown, syms_acc: unknown, rev_bnds: unknown): unknown {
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
export function xaO2RwInferTyp(expr: unknown, tenv: unknown, mset: unknown, ctxinfo: unknown): unknown {
  const typtbl = nth(3n, ctxinfo);
  const ftypes = ((typtbl === null) ? null : head(typtbl));
  const stypes = ((typtbl === null) ? null : head(tail(typtbl)));
  return xaTypInferVal(expr, tenv, [nth(0n, ctxinfo), ftypes, stypes, mset, sym("sound"), nth(1n, ctxinfo)]);
}

/**
 * Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
 * SRA eliminates its tag check.
 */
export function xaO2SraAllTypP(es: unknown, want: unknown, tenv: unknown, mset: unknown, ctxinfo: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if (al_equal(xaO2RwInferTyp(head(es), tenv, mset, ctxinfo), want)) {
    return xaO2SraAllTypP(tail(es), want, tenv, mset, ctxinfo);
  } else {
    return null;
  }
}

/** Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA. */
export function xaO2SraTagConstP(e: unknown): unknown {
  return (al_bool((!(xaO2EqSymQ(e) === null))) || symbolp(e));
}

/**
 * Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
 * returns its layout spec.
 */
export function xaO2SraRhsSpec(rhs: unknown, shad: unknown, rhsTenv: unknown, mset: unknown, ctxinfo: unknown): unknown {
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
export function xaO2SraValidReadP(kind: unknown, minidx: unknown, n: unknown, elemsOrCnt: unknown, hn: unknown, args: unknown, argc: unknown): unknown {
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
export function xaO2SraPushCheck(es: unknown, imm: unknown, op: unknown, inLam: unknown, stk: unknown): unknown {
  if ((es === null)) {
    return stk;
  } else {
    return xaO2SraPushCheck(tail(es), imm, op, inLam, cons([head(es), imm, op, inLam], stk));
  }
}

/** Queues all `cond` test and body expressions onto the SRA non-escape check stack. */
export function xaO2SraPushCondChk(cls: unknown, imm: unknown, op: unknown, inLam: unknown, stk: unknown): unknown {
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
export function xaO2SraPushCaseChk(cls: unknown, imm: unknown, op: unknown, inLam: unknown, stk: unknown): unknown {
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
export function xaO2SraLetstarChk(bnds: unknown, body: unknown, imm: unknown, op: unknown, inLam: unknown, stk: unknown): unknown {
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
export function xaO2SraCheckLoop(stk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown): unknown {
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
export function xaO2SraReplVal(hn: unknown, args: unknown, kind: unknown, nlen: unknown, syms: unknown): unknown {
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
export function xaO2SraRwList(xs: unknown, imm: unknown, op: unknown, kstk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown, syms: unknown): unknown {
  if ((xs === null)) {
    return xaO2SraRwCont(null, kstk, vname, kind, minidx, nlen, syms);
  } else {
    return xaO2SraRwEval(head(xs), imm, op, cons([0n, null, tail(xs), imm, op], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA rewriter processing `case` clause bodies. */
export function xaO2SraRwClauses(cls: unknown, imm: unknown, op: unknown, kstk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown, syms: unknown): unknown {
  if ((cls === null)) {
    return xaO2SraRwCont(null, kstk, vname, kind, minidx, nlen, syms);
  } else {
    const cl0 = head(cls);
    return xaO2SraRwList(tail(cl0), imm, op, cons([4n, null, tail(cls), head(cl0), imm, op], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body. */
export function xaO2SraRwLetstar(bnds: unknown, body: unknown, imm: unknown, op: unknown, kstk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown, syms: unknown): unknown {
  if ((bnds === null)) {
    return xaO2SraRwList(body, imm, op, cons([1n, [sym("let*"), null]], kstk), vname, kind, minidx, nlen, syms);
  } else {
    const b0 = head(bnds);
    return xaO2SraRwEval(nth(1n, b0), imm, op, cons([2n, sym("let*"), null, tail(bnds), body, head(b0), imm, op, true], kstk), vname, kind, minidx, nlen, syms);
  }
}

/** Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`. */
export function xaO2SraRwEval(expr: unknown, imm: unknown, op: unknown, kstk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown, syms: unknown): unknown {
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
export function xaO2SraRwCont(val: unknown, kstk: unknown, vname: unknown, kind: unknown, minidx: unknown, nlen: unknown, syms: unknown): unknown {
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
export function xaO2TrySra(vname: unknown, rhs: unknown, scope: unknown, allb: unknown, kept: unknown, mset: unknown, globs: unknown, rhsShad: unknown, bodyShad: unknown, rhsTenv: unknown, ctxinfo: unknown): unknown {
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
export function xaO2RwStrictFixnumP(expr: unknown, sfenv: unknown, shad: unknown, tenv: unknown, mset: unknown, ctxinfo: unknown): unknown {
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
export function xaO2RwElemTypesLoop(xs: unknown, tenv: unknown, mset: unknown, ctxinfo: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaO2RwElemTypesLoop(tail(xs), tenv, mset, ctxinfo, cons(xaO2RwInferTyp(head(xs), tenv, mset, ctxinfo), acc));
  }
}

/** Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil. */
export function xaO2RwVecElemTypes(rhs: unknown, shad: unknown, tenv: unknown, mset: unknown, ctxinfo: unknown): unknown {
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
export function xaO2RwBindLetCvenv(rbnds: unknown, allb: unknown, oshad: unknown, otenv: unknown, ocv: unknown, mset: unknown, ctxinfo: unknown, acc: unknown): unknown {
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
export function xaO2RwBindLetTenv(rbnds: unknown, otenv: unknown, mset: unknown, ctxinfo: unknown, acc: unknown): unknown {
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
export function xaO2RwBindLetSfenv(rbnds: unknown, allb: unknown, oshad: unknown, otenv: unknown, osf: unknown, mset: unknown, ctxinfo: unknown, acc: unknown): unknown {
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
export function xaO2SimplifyLetLoop(bnds: unknown, allb: unknown, idx: unknown, body: unknown, mset: unknown, globs: unknown, shad: unknown, bshad: unknown, otenv: unknown, osf: unknown, ctxinfo: unknown, kept: unknown): unknown {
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
export function xaO2SimplifyLetstarLoop(rbnds: unknown, renvs: unknown, curbody: unknown, kept: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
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
export function xaO2SimplifyLetWith(hd: unknown, bnds: unknown, rbnds: unknown, renvs: unknown, body: unknown, mset: unknown, globs: unknown, shad: unknown, otenv: unknown, osf: unknown, ctxinfo: unknown): unknown {
  if (al_equal(al_str(hd), "let*")) {
    return xaO2SimplifyLetstarLoop(rbnds, renvs, body, null, mset, globs, ctxinfo);
  } else {
    const bshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
    return xaO2SimplifyLetLoop(bnds, bnds, 0n, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, null);
  }
}

/** Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion. */
export function xaO2RwList(xs: unknown, shad: unknown, tenv: unknown, sfenv: unknown, cvenv: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
  if ((xs === null)) {
    return xaO2RwCont(null, kstk, mset, globs, ctxinfo);
  } else {
    return xaO2RwEval(head(xs), shad, tenv, sfenv, cvenv, cons([0n, null, tail(xs), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums. */
export function xaO2RwClauses(cls: unknown, shad: unknown, tenv: unknown, sfenv: unknown, cvenv: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
  if ((cls === null)) {
    return xaO2RwCont(null, kstk, mset, globs, ctxinfo);
  } else {
    const cl0 = head(cls);
    return xaO2RwList(tail(cl0), shad, tenv, sfenv, cvenv, cons([4n, null, tail(cls), head(cl0), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`. */
export function xaO2RwLet(hd: unknown, args: unknown, shad: unknown, tenv: unknown, sfenv: unknown, cvenv: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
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
export function xaO2RwCond(hd: unknown, args: unknown, shad: unknown, tenv: unknown, sfenv: unknown, cvenv: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
  if ((args === null)) {
    return xaO2RwCont([hd], kstk, mset, globs, ctxinfo);
  } else {
    return xaO2RwList(head(args), shad, tenv, sfenv, cvenv, cons([3n, null, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo);
  }
}

/** Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification. */
export function xaO2RwEval(expr: unknown, shad: unknown, tenv: unknown, sfenv: unknown, cvenv: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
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
export function xaO2RwCont(val: unknown, kstk: unknown, mset: unknown, globs: unknown, ctxinfo: unknown): unknown {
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
export function xaO2CtorParamIdx(s: unknown, params: unknown, idx: unknown): unknown {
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
export function xaO2CtorSubstEval(expr: unknown, params: unknown, args: unknown, kstk: unknown): unknown {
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
export function xaO2CtorSubstList(xs: unknown, kstk: unknown, params: unknown, args: unknown): unknown {
  if ((xs === null)) {
    return xaO2CtorSubstCont(null, kstk, params, args);
  } else {
    return xaO2CtorSubstEval(head(xs), params, args, cons([null, tail(xs)], kstk));
  }
}

/** Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists. */
export function xaO2CtorSubstCont(val: unknown, kstk: unknown, params: unknown, args: unknown): unknown {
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
export function xaO2QuotedSymP(e: unknown): unknown {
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
export function xaO2VarCall1P(e: unknown, fnm: unknown, pname: unknown): unknown {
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
export function xaO2VecRef0P(e: unknown, pname: unknown): unknown {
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
export function xaO2CtorDirectElemsP(xs: unknown, params: unknown, idx: unknown): unknown {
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
export function xaO2CtorArgMatchP(arg: unknown, pt: unknown, tenv: unknown, mset: unknown, curfn: unknown, ftypes: unknown, stypes: unknown, funs: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else {
    const atyp = xaTypEval(arg, tenv, null, [curfn, ftypes, stypes, mset, sym("sound"), funs]);
    return al_equal(atyp, pt);
  }
}

/** Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check. */
export function xaO2CtorArgsOkP(args: unknown, ptypes: unknown, tenv: unknown, mset: unknown, curfn: unknown, ftypes: unknown, stypes: unknown, funs: unknown): unknown {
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
export function xaO2CtorAllSymsUnshadP(names: unknown, shad: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if (al_truthy(xaO2ShadowedP(head(names), shad))) {
    return null;
  } else {
    return xaO2CtorAllSymsUnshadP(tail(names), shad);
  }
}

/** Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion. */
export function xaO2CtorSymsUnshadTenvP(names: unknown, shad: unknown, tenv: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if ((al_truthy(xaO2ShadowedP(head(names), shad)) || (!(xaSbHasP(head(names), tenv) === null)))) {
    return null;
  } else {
    return xaO2CtorSymsUnshadTenvP(tail(names), shad, tenv);
  }
}

/** Ensures none of the callee's own parameter names shadow the primitive ops used in its body. */
export function xaO2CtorNoParamCollideP(names: unknown, params: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if ((!(xaO2CtorParamIdx(stringToSymbol(head(names)), params, 0n) === null))) {
    return null;
  } else {
    return xaO2CtorNoParamCollideP(tail(names), params);
  }
}

/** Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site. */
export function xaO2CtorBodyHygienicP(b0: unknown, params: unknown, ops: unknown, shad: unknown, tenv: unknown): unknown {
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
export function xaO2PredTailMatchP(e: unknown, pname: unknown, numonly: unknown): unknown {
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
export function xaO2AdtAccBodyP(b0: unknown, pname: unknown, shad: unknown): unknown {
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
export function xaO2PredBodyP(b0: unknown, pname: unknown, shad: unknown): unknown {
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
export function xaO2CtorLocalImmutSymP(a: unknown, tenv: unknown, mset: unknown): unknown {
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
export function xaO2CtorRetOkP(hn: unknown, bh: unknown, b0: unknown, params: unknown, ptypes: unknown, rtype: unknown, ftypes: unknown, stypes: unknown, funs: unknown): unknown {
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
export function xaO2CtorFieldProvenP(arg: unknown, idx: unknown, rtype: unknown, shad: unknown, tenv: unknown, cvenv: unknown, mset: unknown, curfn: unknown, ftypes: unknown, stypes: unknown, funs: unknown): unknown {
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
export function xaO2TryExpandCtorCall(hn: unknown, args: unknown, shad: unknown, ctxinfo: unknown, tenv: unknown, cvenv: unknown, mset: unknown): unknown {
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
export function xaO2RwFixptPseed(body: unknown, pseed: unknown, funs: unknown, mset: unknown, globs: unknown, ctxinfo: unknown, tenv0: unknown, sfenv0: unknown, iter: unknown, chg: unknown): unknown {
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
export function xaO2RwDefunsLoopMres(names: unknown, funs: unknown, globs: unknown, fseed: unknown, tfn: unknown, typtbl: unknown, totaltbl0: unknown, noalloc0: unknown, fncaps: unknown, hasraw: unknown, retcnts: unknown, mresTbl: unknown, chg: unknown, utbl: unknown): unknown {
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
export function xaO2IsCdrOfP(expr: unknown, vname: unknown): unknown {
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

/** Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters. */
export function xaO2F64abiBindParams(params: unknown, ptypes: unknown, kenv: unknown, tenv: unknown): unknown {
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
export function xaO2F64abiStRawF64Nf(st: unknown, stypes: unknown): unknown {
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
export function xaO2F64abiRawAccFnInfo(hn: unknown, funs: unknown, ftypes: unknown, stypes: unknown): unknown {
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
export function xaO2F64abiExprTyp(expr: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown): unknown {
  return xaTypEval(expr, tenv, null, [fn, ftypes, stypes, null, sym("sound"), funs]);
}

/** Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking. */
export function xaO2F64abiFixexprP(expr: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown): unknown {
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
export function xaO2F64abiGprArgOkP(arg: unknown, pt: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown): unknown {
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
export function xaO2F64abiPushExprs(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2F64abiPushExprs(tail(xs), cons(head(xs), stk));
  }
}

/** Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules. */
export function xaO2F64abiAllF64Loop(stk: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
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
            al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec")) ||
          (al_equal(argc, 2n) &&
            al_truthy(xaWordF64loadP(hn)) &&
            al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "str")))) {
          return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else {
          return null;
        }
      }
    }
  }
}

/** Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules. */
export function xaO2F64abiAllF64P(args: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
  return xaO2F64abiAllF64Loop(args, kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/**
 * Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
 * allocation-free in `$f64` bodies.
 */
export function xaO2F64abiNonrawVecP(at: unknown, stypes: unknown, hasraw: unknown): unknown {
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
export function xaO2F64abiIsF64ExprP(expr: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
  return xaO2F64abiAllF64Loop([expr], kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/** Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants. */
export function xaO2F64abiGprBiP(hn: unknown, args: unknown, argc: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, hasraw: unknown): unknown {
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
      xaWordPure2P(hn),
      () => al_or(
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
      )
    );
  } else {
    return (al_equal(argc, 3n) && al_equal(hn, "u8-vec-find"));
  }
}

/** Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack. */
export function xaO2F64abiPushAll(xs: unknown, dem: unknown, tail_2: unknown, kenv: unknown, tenv: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaO2F64abiPushAll(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), dem, tail_2, kenv, tenv], stk));
  }
}

/** Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form. */
export function xaO2F64abiPushSeq(xs: unknown, dem: unknown, tail_2: unknown, kenv: unknown, tenv: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), dem, tail_2, kenv, tenv], stk);
  } else {
    return xaO2F64abiPushSeq(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), sym("stmt"), null, kenv, tenv], stk));
  }
}

/** Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests. */
export function xaO2F64abiPushAndor(xs: unknown, dem: unknown, kenv: unknown, tenv: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), dem, null, kenv, tenv], stk);
  } else {
    return xaO2F64abiPushAndor(tail(xs), dem, kenv, tenv, cons([head(xs), sym("cond"), null, kenv, tenv], stk));
  }
}

/** Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`. */
export function xaO2F64abiPushCond(cls: unknown, dem: unknown, tail_2: unknown, kenv: unknown, tenv: unknown, stk: unknown, hasdef: unknown): unknown {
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
export function xaO2F64abiBindLet(bnds: unknown, okv: unknown, otenv: unknown, ckv: unknown, ctenv: unknown, stk: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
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
export function xaO2F64abiBindLetstar(bnds: unknown, ckv: unknown, ctenv: unknown, stk: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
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
export function xaO2F64abiPushCallArgs(args: unknown, ptypes: unknown, kenv: unknown, tenv: unknown, stk: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown): unknown {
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
 * Dispatches `-O2` `$f64` ABI call-step handling when the callee demands `f64` (no funs entry): recognizes
 * `f64sqrt`/`f64`/`f64[+-* /]`/polymorphic arith/`__xa_raw_f64_ref`/`f64-vec-ref`/`at` on `f64-vec`. Returns
 * `(_ . nstk)` to continue, or nil to fail.
 */
export function xaO2F64abiStepCallF64(hn: unknown, args: unknown, argc: unknown, rem: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown): unknown {
  if ((al_equal(argc, 1n) && al_equal(hn, "f64sqrt"))) {
    return cons(sym("ok"), cons([head(args), sym("f64"), null, kenv, tenv], rem));
  } else if ((al_equal(argc, 1n) && al_equal(hn, "f64"))) {
    if (al_truthy(xaO2F64abiIsF64ExprP(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset))) {
      return cons(sym("ok"), cons([head(args), sym("f64"), null, kenv, tenv], rem));
    } else if (al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn))) {
      return cons(sym("ok"), cons([head(args), sym("gpr"), null, kenv, tenv], rem));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*") || al_equal(hn, "f64/")))) {
    return cons(
      sym("ok"),
      cons(
        [head(args), sym("f64"), null, kenv, tenv],
        cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
      )
    );
  } else if (((argc >= 2n) &&
    (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/")))) {
    if ((al_equal(argc, 2n) || al_equal(hn, "+") || al_equal(hn, "*"))) {
      return cons(sym("ok"), xaO2F64abiPushAll(args, sym("f64"), null, kenv, tenv, rem));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "__xa_raw_f64_ref"))) {
    const ci = nth(1n, args);
    if ((numberp(ci) && (ci >= 1n) && (ci <= 6n))) {
      const at = xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn);
      if ((stringp(at) && (xaO2F64abiStRawF64Nf(at, stypes) >= ci))) {
        return cons(sym("ok"), cons([head(args), sym("gpr"), null, kenv, tenv], rem));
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
    return cons(
      sym("ok"),
      cons(
        [head(args), sym("gpr"), null, kenv, tenv],
        cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
      )
    );
  } else if ((al_equal(argc, 2n) &&
    al_truthy(xaWordF64loadP(hn)) &&
    al_equal(xaO2F64abiExprTyp(head(args), tenv, ftypes, stypes, funs, fn), "str") &&
    al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
    return cons(
      sym("ok"),
      cons(
        [head(args), sym("gpr"), null, kenv, tenv],
        cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
      )
    );
  } else {
    return null;
  }
}

/**
 * Dispatches `-O2` `$f64` ABI call-step handling when the callee has no funs entry and the demand is not
 * `f64`: covers polymorphic numeric/boolean comparisons and non-allocating GPR builtins. Returns
 * `(_ . nstk)` to continue, or nil to fail.
 */
export function xaO2F64abiStepCallGpr(hn: unknown, args: unknown, argc: unknown, rem: unknown, kenv: unknown, tenv: unknown, ftypes: unknown, stypes: unknown, funs: unknown, fn: unknown, curset: unknown, hasraw: unknown): unknown {
  if ((al_equal(argc, 2n) && (al_equal(hn, "f64<") || al_equal(hn, "f64>") || al_equal(hn, "f64=")))) {
    return cons(
      sym("ok"),
      cons(
        [head(args), sym("f64"), null, kenv, tenv],
        cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
      )
    );
  } else if ((al_equal(argc, 2n) && (al_equal(hn, "<") || al_equal(hn, ">") || al_equal(hn, "=")))) {
    if ((al_truthy(xaO2F64abiIsF64ExprP(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) &&
      al_truthy(xaO2F64abiIsF64ExprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn, curset)))) {
      return cons(
        sym("ok"),
        cons(
          [head(args), sym("f64"), null, kenv, tenv],
          cons([nth(1n, args), sym("f64"), null, kenv, tenv], rem)
        )
      );
    } else if ((al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
      al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
      return cons(
        sym("ok"),
        cons(
          [head(args), sym("gpr"), null, kenv, tenv],
          cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
        )
      );
    } else {
      return null;
    }
  } else if ((al_equal(argc, 2n) && (al_equal(hn, "<=") || al_equal(hn, ">=")))) {
    if ((al_truthy(xaO2F64abiFixexprP(head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
      al_truthy(xaO2F64abiFixexprP(nth(1n, args), kenv, tenv, ftypes, stypes, funs, fn)))) {
      return cons(
        sym("ok"),
        cons(
          [head(args), sym("gpr"), null, kenv, tenv],
          cons([nth(1n, args), sym("gpr"), null, kenv, tenv], rem)
        )
      );
    } else {
      return null;
    }
  } else if (al_truthy(xaO2F64abiGprBiP(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw))) {
    return cons(sym("ok"), xaO2F64abiPushAll(args, sym("gpr"), null, kenv, tenv, rem));
  } else {
    return null;
  }
}

/**
 * Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
 * dual-entry calling convention.
 */
export function xaO2F64abiBodyLoop(stk: unknown, fn: unknown, arity: unknown, ftypes: unknown, stypes: unknown, funs: unknown, curset: unknown, hasraw: unknown): unknown {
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
          const sr = xaO2F64abiStepCallF64(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
          if ((sr === null)) {
            return null;
          } else {
            return xaO2F64abiBodyLoop(tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        } else {
          const sr = xaO2F64abiStepCallGpr(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset, hasraw);
          if ((sr === null)) {
            return null;
          } else {
            return xaO2F64abiBodyLoop(tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        }
      }
    }
  }
}

/** Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`. */
export function xaO2F64abiFnOkP(fn: unknown, ftypes: unknown, stypes: unknown, funs: unknown, curset: unknown, hasraw: unknown): unknown {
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
export function xaO2F64abiSeed(names: unknown, funs: unknown, ftypes: unknown, cands: unknown, candlist: unknown): unknown {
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
export function xaO2F64abiFixptStep(todo: unknown, ftypes: unknown, stypes: unknown, funs: unknown, curset: unknown, hasraw: unknown, nextset: unknown, nextlist: unknown, changed: unknown): unknown {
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
export function xaO2F64abiFixpt(candlist: unknown, ftypes: unknown, stypes: unknown, funs: unknown, curset: unknown, hasraw: unknown): unknown {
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
export function xaO2AttachF64abi(mod: unknown): unknown {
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
export function xaO2MvLastExpr(xs: unknown): unknown {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaO2MvLastExpr(tail(xs));
  }
}

/** Recognizes an unshadowed `t` catch-all test in a `cond` clause. */
export function xaCondIsDefaultP(test: unknown, shadowT: unknown): unknown {
  return (al_equal(test, true) && al_bool((shadowT === null)));
}

/** Recognizes an `else` or `t` default arm head in a `case` form. */
export function xaCaseIsDefHeadP(hd: unknown): unknown {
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
export function xaO2MvPushCond(cls: unknown, curfn: unknown, depth: unknown, shad: unknown, stk: unknown): unknown {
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
export function xaO2MvPushCase(cls: unknown, hasdef: unknown, curfn: unknown, depth: unknown, shad: unknown, stk: unknown): unknown {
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
export function xaO2SingleRetOpaqueP(hn: unknown): unknown {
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
export function xaO2SingleRetCallTarget(hn: unknown, checkArity: unknown, argc: unknown, stk: unknown, seen: unknown, tables: unknown): unknown {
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
export function xaO2SingleRetCall(hn: unknown, args: unknown, stk: unknown, seen: unknown, tables: unknown): unknown {
  return xaO2SingleRetCallTarget(hn, true, xaListLen(args), stk, seen, tables);
}

/** Check every operand that short-circuit evaluation may return. */
export function xaO2SingleRetPush(args: unknown, curfn: unknown, shad: unknown, stk: unknown): unknown {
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
export function xaO2SingleRetLoop(stk: unknown, seen: unknown, tables: unknown): unknown {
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
export function xaO2FunctionSingleRetP(callee: unknown, funs: unknown, globs: unknown, retcnts: unknown): unknown {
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

